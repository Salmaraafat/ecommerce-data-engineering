import os
import json
import hashlib
import argparse

import boto3
import psycopg2

from pathlib import Path
from dotenv import load_dotenv
from psycopg2 import sql


# =====================================================
# 1. CONFIGURATION
# =====================================================

IN_DOCKER = Path("/.dockerenv").exists()

if not IN_DOCKER:
    load_dotenv(Path(__file__).resolve().parent.parent / ".env")

MINIO_ENDPOINT = (
    "http://minio:9000"
    if IN_DOCKER
    else "http://localhost:9000"
)

POSTGRES_HOST = (
    "host.docker.internal"
    if IN_DOCKER
    else "localhost"
)

BUCKET = "amazon-raw-data"
PREFIX = "raw/"

ALLOWED_CATEGORIES = {
    "wireless headphones",
    "laptops",
    "mechanical keyboards",
    "computer monitors",
    "smartphones",
}


# =====================================================
# 2. JSON FIELD MAPPING
# =====================================================

FIELD_MAPPING = {
    "asin": "asin",
    "product_title": "product_title",
    "product_price": "product_price",
    "product_original_price": "original_price",
    "currency": "currency",
    "product_star_rating": "rating",
    "product_num_ratings": "num_ratings",
    "product_num_offers": "num_offers",
    "sales_volume": "sales_volume",
    "availability": "availability",
    "delivery": "delivery",
    "is_amazon_choice": "amazon_choice",
    "is_best_seller": "best_seller",
    "is_prime": "is_prime",
    "has_variations": "has_variations",
    "climate_pledge_friendly": "climate_friendly",
    "product_badge": "product_badge",
    "product_byline": "product_byline",
    "product_photo": "product_photo",
    "product_url": "product_url",
    "product_minimum_offer_price": "minimum_offer_price",
    "unit_count": "unit_count",
    "unit_price": "unit_price",
    "book_format": "book_format",
    "book_formats": "book_formats",
    "coupon_text": "coupon_text",
}

BOOLEAN_COLUMNS = {
    "amazon_choice",
    "best_seller",
    "is_prime",
    "has_variations",
    "climate_friendly",
}

PRODUCT_COLUMNS = list(FIELD_MAPPING.values())

INSERT_COLUMNS = PRODUCT_COLUMNS + [
    "source_file",
    "category",
    "loaded_at",
]


# =====================================================
# 3. HELPER FUNCTIONS
# =====================================================

def convert_value(value, column):

    if value is None:
        return None

    if column in BOOLEAN_COLUMNS:

        if isinstance(value, bool):
            return value

        if str(value).lower() in ("true", "1", "yes"):
            return True

        if str(value).lower() in ("false", "0", "no"):
            return False

        return None

    if isinstance(value, (dict, list)):
        return json.dumps(value, ensure_ascii=False)

    return str(value)


def get_minio_client():

    return boto3.client(
        "s3",
        endpoint_url=MINIO_ENDPOINT,
        aws_access_key_id=os.environ["MINIO_ROOT_USER"],
        aws_secret_access_key=os.environ["MINIO_ROOT_PASSWORD"],
        region_name="us-east-1",
    )


def get_postgres_connection():

    return psycopg2.connect(
        host=POSTGRES_HOST,
        port=os.getenv("POSTGRES_PORT", "5432"),
        dbname=os.getenv("POSTGRES_DB", "ecommerce_db"),
        user=os.getenv("POSTGRES_USER", "postgres"),
        password=os.environ["POSTGRES_PASSWORD"],
    )


# =====================================================
# 4. MAIN LOADER
# =====================================================

def main(apply_changes=False):

    print("\n===================================")
    print("MINIO TO POSTGRESQL LOADER")
    print("===================================")

    print(
        "Mode:",
        "APPLY" if apply_changes else "DRY RUN"
    )

    s3 = get_minio_client()
    conn = get_postgres_connection()

    loaded_files = 0
    skipped_files = 0
    registered_files = 0
    inserted_products = 0

    try:

        with conn.cursor() as cur:

            # Prevent simultaneous loader executions
            cur.execute(
                "SELECT pg_advisory_xact_lock(82420601)"
            )

            paginator = s3.get_paginator(
                "list_objects_v2"
            )

            for page in paginator.paginate(
                Bucket=BUCKET,
                Prefix=PREFIX
            ):

                for obj in page.get("Contents", []):

                    key = obj["Key"]
                    filename = Path(key).name

                    if not filename.endswith(".json"):
                        continue

                    print(f"\nChecking: {filename}")

                    # Download JSON from MinIO
                    response = s3.get_object(
                        Bucket=BUCKET,
                        Key=key
                    )

                    raw_bytes = response["Body"].read()

                    raw_text = raw_bytes.decode("utf-8")

                    # File fingerprint
                    file_hash = hashlib.sha256(
                        raw_bytes
                    ).hexdigest()

                    data = json.loads(raw_text)

                    if not isinstance(data, dict):
                        raise ValueError(
                            f"Invalid JSON structure: {filename}"
                        )

                    category = data.get("category")
                    products = data.get("products")

                    # Exclude old and unsupported files
                    if category not in ALLOWED_CATEGORIES:
                        print(
                            f"IGNORED: Unsupported category "
                            f"({category})"
                        )
                        continue

                    if not isinstance(products, list) or not products:
                        raise ValueError(
                            f"No products found: {filename}"
                        )

                    if any(
                        not isinstance(p, dict) or not p.get("asin")
                        for p in products
                    ):
                        raise ValueError(
                            f"Invalid product or missing ASIN: {filename}"
                        )

                    # Check ingestion registry
                    cur.execute(
                        """
                        SELECT 1
                        FROM public.ingestion_file_log
                        WHERE bucket = %s
                          AND object_key = %s
                          AND content_sha256 = %s
                        """,
                        (BUCKET, key, file_hash)
                    )

                    if cur.fetchone():

                        print("SKIPPED: File already processed")

                        skipped_files += 1
                        continue

                    # Check legacy records
                    cur.execute(
                        """
                        SELECT COUNT(*)
                        FROM public.amazon_raw_data
                        WHERE source_file = %s
                        """,
                        (filename,)
                    )

                    raw_count = cur.fetchone()[0]

                    cur.execute(
                        """
                        SELECT COUNT(*)
                        FROM public.products_raw
                        WHERE source_file = %s
                        """,
                        (filename,)
                    )

                    product_count = cur.fetchone()[0]

                    # Existing files from previous ingestion
                    if (
                        raw_count == 1
                        and product_count == len(products)
                    ):

                        print(
                            "ALREADY LOADED: Registering existing file"
                        )

                        if apply_changes:

                            cur.execute(
                                """
                                INSERT INTO public.ingestion_file_log (
                                    bucket,
                                    object_key,
                                    content_sha256,
                                    category,
                                    product_count
                                )
                                VALUES (%s, %s, %s, %s, %s)
                                ON CONFLICT DO NOTHING
                                """,
                                (
                                    BUCKET,
                                    key,
                                    file_hash,
                                    category,
                                    len(products)
                                )
                            )

                        registered_files += 1
                        continue

                    # Partial or inconsistent previous ingestion
                    if raw_count != 0 or product_count != 0:

                        raise ValueError(
                            f"Inconsistent existing data for {filename}. "
                            f"Raw rows={raw_count}, "
                            f"Product rows={product_count}"
                        )

                    print(
                        f"NEW FILE: {len(products)} products"
                    )

                    if not apply_changes:

                        loaded_files += 1
                        inserted_products += len(products)
                        continue

                    # Save complete raw JSON
                    cur.execute(
                        """
                        INSERT INTO public.amazon_raw_data (
                            raw_data,
                            source_file,
                            loaded_at
                        )
                        VALUES (%s, %s, NOW())
                        """,
                        (raw_text, filename)
                    )

                    # Map products to PostgreSQL columns
                    rows = []

                    for product in products:

                        mapped = {
                            target: convert_value(
                                product.get(source),
                                target
                            )
                            for source, target
                            in FIELD_MAPPING.items()
                        }

                        mapped["source_file"] = filename
                        mapped["category"] = category

                        rows.append(
                            tuple(
                                mapped.get(column)
                                for column in PRODUCT_COLUMNS
                            )
                            + (filename, category)
                        )

                    # Insert products
                    insert_query = sql.SQL(
                        """
                        INSERT INTO public.products_raw ({})
                        VALUES ({}, NOW())
                        """
                    ).format(
                        sql.SQL(", ").join(
                            sql.Identifier(column)
                            for column in INSERT_COLUMNS
                        ),
                        sql.SQL(", ").join(
                            sql.Placeholder()
                            for _ in range(len(INSERT_COLUMNS) - 1)
                        )
                    )

                    cur.executemany(
                        insert_query,
                        rows
                    )

                    # Register successfully loaded file
                    cur.execute(
                        """
                        INSERT INTO public.ingestion_file_log (
                            bucket,
                            object_key,
                            content_sha256,
                            category,
                            product_count
                        )
                        VALUES (%s, %s, %s, %s, %s)
                        """,
                        (
                            BUCKET,
                            key,
                            file_hash,
                            category,
                            len(products)
                        )
                    )

                    loaded_files += 1
                    inserted_products += len(products)

        # Commit or rollback
        if apply_changes:
            conn.commit()
        else:
            conn.rollback()

        print("\n===================================")
        print("LOADER SUMMARY")
        print("===================================")

        print("Already processed:", skipped_files)
        print("Previously loaded files registered:", registered_files)
        print("New files:", loaded_files)
        print("Products inserted / to insert:", inserted_products)

        print(
            "Status:",
            "SUCCESS"
        )

        if not apply_changes:
            print("\nDRY RUN: No database changes were committed.")

    except Exception:

        conn.rollback()

        print("\nLOADER FAILED. Transaction rolled back.")

        raise

    finally:

        conn.close()


# =====================================================
# 5. ENTRY POINT
# =====================================================

if __name__ == "__main__":

    parser = argparse.ArgumentParser()

    parser.add_argument(
        "--apply",
        action="store_true",
        help="Actually insert data into PostgreSQL"
    )

    args = parser.parse_args()

    main(apply_changes=args.apply)