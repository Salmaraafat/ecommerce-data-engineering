{{ config(materialized='table') }}

WITH categorized AS (

    SELECT
        category,
        asin,
        product_price,
        original_price,

        CASE
            WHEN product_price < 50 THEN 'Budget'
            WHEN product_price < 150 THEN 'Low-Mid'
            WHEN product_price < 400 THEN 'Mid-Range'
            ELSE 'Premium'
        END AS price_segment

    FROM {{ ref('mart_products') }}

    WHERE has_valid_price = TRUE

)

SELECT
    category,
    price_segment,

    COUNT(*) AS total_products,

    ROUND(AVG(product_price), 2)
        AS avg_price,

    ROUND(MIN(product_price), 2)
        AS min_price,

    ROUND(MAX(product_price), 2)
        AS max_price,

    ROUND(AVG(original_price), 2)
        AS avg_original_price

FROM categorized

GROUP BY
    category,
    price_segment

ORDER BY
    category,
    avg_price