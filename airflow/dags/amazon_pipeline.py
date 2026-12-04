
from datetime import timedelta
import pendulum

from airflow.sdk import DAG
from airflow.providers.standard.operators.bash import BashOperator


# Paths inside Docker
PYTHON = "/home/airflow/dbt_venv/bin/python"
DBT = "/home/airflow/dbt_venv/bin/dbt"

SCRIPTS = "/opt/airflow/scripts"
DBT_PROJECT = "/opt/dbt_project"
DBT_PROFILES = "/opt/airflow"


default_args = {
    "owner": "ecommerce",
    "retries": 1,
    "retry_delay": timedelta(minutes=5),
}


with DAG(
    dag_id="amazon_ecommerce_pipeline",

    description="Complete Amazon E-commerce Data Pipeline",

    start_date=pendulum.datetime(
        2026, 11, 24,
        tz="Africa/Cairo"
    ),

    # Every day at 8 AM Cairo time
    schedule="0 8 * * *",

    catchup=False,
    max_active_runs=1,

    default_args=default_args,

    tags=["amazon", "minio", "postgres", "dbt"],

) as dag:


    # 1. Extract from Amazon API
    extract_amazon = BashOperator(
        task_id="extract_amazon",

        bash_command=(
            f"{PYTHON} "
            f"{SCRIPTS}/extract_products.py"
        ),
        do_xcom_push=False,
    )


    # 2. Upload JSON files to MinIO
    upload_to_minio = BashOperator(
        task_id="upload_to_minio",

        bash_command=(
            f"{PYTHON} "
            f"{SCRIPTS}/upload_to_minio.py"
        ),
    )


    # 3. Load new MinIO files into PostgreSQL
    load_minio_to_postgres = BashOperator(
        task_id="load_minio_to_postgres",

        bash_command=(
            f"{PYTHON} "
            f"{SCRIPTS}/load_minio_to_postgres.py "
            "--apply"
        ),
    )


    # 4. Run dbt models
    dbt_run = BashOperator(
        task_id="dbt_run",

        bash_command=(
            f"cd {DBT_PROJECT} && "
            f"{DBT} run "
            f"--project-dir {DBT_PROJECT} "
            f"--profiles-dir {DBT_PROFILES} "
            "--target postgres"
        ),
    )


    # 5. Run dbt tests
    dbt_test = BashOperator(
        task_id="dbt_test",

        bash_command=(
            f"cd {DBT_PROJECT} && "
            f"{DBT} test "
            f"--project-dir {DBT_PROJECT} "
            f"--profiles-dir {DBT_PROFILES} "
            "--target postgres"
        ),
    )


    # Pipeline execution order
    (
        extract_amazon
        >> upload_to_minio
        >> load_minio_to_postgres
        >> dbt_run
        >> dbt_test
    )
