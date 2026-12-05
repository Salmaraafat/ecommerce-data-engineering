# Amazon E-Commerce Data Engineering Pipeline

An end-to-end data engineering project that extracts Amazon product data, stores it, transforms it, and delivers interactive analytics dashboards.

## Dashboard Preview

![Amazon E-Commerce Analytics Dashboard](screenshots/dashboard.png)

## Pipeline Architecture

```text
Amazon API
    ↓
Python Extraction
    ↓
MinIO (Raw Storage)
    ↓
PostgreSQL
    ↓
dbt (Transformation)
    ↓
Metabase (Visualization)

Apache Airflow orchestrates
the entire pipeline.
```

## Technologies Used

- **Python:** Data Extraction
- **Apache Airflow:** Workflow Orchestration
- **MinIO:** Object Storage
- **PostgreSQL:** Database
- **dbt:** Data Transformation
- **Docker:** Containerization
- **Metabase:** Data Visualization

## Key Analytics

- Products by Category
- Average Product Price and Rating
- Discount Performance
- Top-Rated Products
- Prime and Best Seller Products

## Project Structure

- `airflow/` – Airflow DAGs and configuration
- `scripts/` – Extraction and loading scripts
- `ecommerce_dbt/` – dbt models
- `sql/` – PostgreSQL scripts

## Run the Project

```bash
docker compose up -d
```

## Author

**Salma Raafat**

[GitHub Profile](https://github.com/Salmaraafat)
