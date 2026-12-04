
FROM apache/airflow:3.3.2-python3.13

USER airflow

RUN python -m venv /home/airflow/dbt_venv \
    && /home/airflow/dbt_venv/bin/pip install --no-cache-dir \
        dbt-core==1.12.7 \
        dbt-postgres==1.11.0

RUN /home/airflow/dbt_venv/bin/pip install --no-cache-dir \
    requests \
    boto3 \
    psycopg2-binary \
    python-dotenv
