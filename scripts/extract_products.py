
import os
import json
import requests

from pathlib import Path
from datetime import datetime, timezone
from dotenv import load_dotenv


# Project configuration
PROJECT_ROOT = Path(__file__).resolve().parents[1]
IN_DOCKER = Path("/.dockerenv").exists()

if not IN_DOCKER:
    load_dotenv(PROJECT_ROOT / ".env")

api_key = os.getenv("AMAZON_API_KEY")

if not api_key:
    raise ValueError("AMAZON_API_KEY is missing")


url = "https://api.openwebninja.com/realtime-amazon-data/search"

headers = {
    "x-api-key": api_key,
    "Accept": "application/json"
}

categories = [
    "wireless headphones",
    "laptops",
    "mechanical keyboards",
    "computer monitors",
    "smartphones"
]

# Shared folder between Windows and Airflow
output_folder = (
    Path("/opt/airflow/data/raw")
    if IN_DOCKER
    else PROJECT_ROOT / "data" / "raw"
)

output_folder.mkdir(parents=True, exist_ok=True)


for category in categories:

    print(f"\nExtracting: {category}")

    params = {
        "query": category,
        "page": 1,
        "country": "US"
    }

    response = requests.get(
        url,
        headers=headers,
        params=params,
        timeout=60
    )

    response.raise_for_status()

    data = response.json()

    if data.get("status") != "OK":
        raise ValueError(f"API failed: {category}")

    products = data.get("data", {}).get("products", [])

    if not products:
        raise ValueError(f"No products returned: {category}")

    now = datetime.now(timezone.utc)

    extraction_data = {
        "category": category,
        "extracted_at": now.isoformat(),
        "products_count": len(products),
        "products": products
    }

    timestamp = now.strftime("%Y%m%d_%H%M%S_%f")

    safe_category = category.replace(" ", "_")

    output_file = (
        output_folder /
        f"amazon_{safe_category}_{timestamp}.json"
    )

    with open(output_file, "w", encoding="utf-8") as file:
        json.dump(
            extraction_data,
            file,
            indent=4,
            ensure_ascii=False
        )

    print(f"Retrieved: {len(products)}")
    print(f"Saved: {output_file}")


print("\nAmazon extraction completed!")
