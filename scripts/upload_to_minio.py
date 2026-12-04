
import os
import json
import boto3

from pathlib import Path
from dotenv import load_dotenv


PROJECT_ROOT = Path(__file__).resolve().parents[1]
IN_DOCKER = Path("/.dockerenv").exists()

if not IN_DOCKER:
    load_dotenv(PROJECT_ROOT / ".env")


MINIO_ENDPOINT = os.getenv(
    "MINIO_ENDPOINT",
    "http://minio:9000" if IN_DOCKER else "http://localhost:9000"
)

s3_client = boto3.client(
    "s3",
    endpoint_url=MINIO_ENDPOINT,
    aws_access_key_id=os.environ["MINIO_ROOT_USER"],
    aws_secret_access_key=os.environ["MINIO_ROOT_PASSWORD"],
    region_name="us-east-1"
)

data_folder = (
    Path("/opt/airflow/data/raw")
    if IN_DOCKER
    else PROJECT_ROOT / "data" / "raw"
)

bucket_name = "amazon-raw-data"

allowed_categories = {
    "wireless headphones",
    "laptops",
    "mechanical keyboards",
    "computer monitors",
    "smartphones"
}


# Get existing MinIO objects
existing_keys = set()

paginator = s3_client.get_paginator("list_objects_v2")

for page in paginator.paginate(
    Bucket=bucket_name,
    Prefix="raw/"
):
    for obj in page.get("Contents", []):
        existing_keys.add(obj["Key"])


json_files = sorted(data_folder.glob("amazon_*.json"))

uploaded = 0
skipped = 0

for file_path in json_files:

    with open(file_path, encoding="utf-8") as file:
        data = json.load(file)

    category = data.get("category")

    if category not in allowed_categories:
        print(f"IGNORED: {file_path.name}")
        skipped += 1
        continue

    key = f"raw/{file_path.name}"

    if key in existing_keys:
        print(f"ALREADY EXISTS: {file_path.name}")
        skipped += 1
        continue

    s3_client.upload_file(
        str(file_path),
        bucket_name,
        key
    )

    print(f"UPLOADED: {file_path.name}")
    uploaded += 1


print("\nMINIO UPLOAD SUMMARY")
print("Uploaded:", uploaded)
print("Skipped:", skipped)
print("Bucket:", bucket_name)
