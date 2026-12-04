
{{ config(materialized='table') }}

SELECT
    asin AS product_key,
    asin,
    product_title,
    MD5(category) AS category_key,
    product_url,
    product_photo,
    product_badge,
    product_byline,
    source_file,
    loaded_at

FROM {{ ref('mart_products') }}
