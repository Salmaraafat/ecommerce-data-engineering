
{{ config(materialized='table') }}

SELECT DISTINCT
    MD5(category) AS category_key,
    category AS category_name

FROM {{ ref('mart_products') }}

WHERE category IS NOT NULL
