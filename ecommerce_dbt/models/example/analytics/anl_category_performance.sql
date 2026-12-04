
{{ config(materialized='table') }}

SELECT
    category,

    COUNT(*) AS total_products,

    COUNT(*) FILTER (WHERE has_discount = TRUE)
        AS discounted_products,

    ROUND(AVG(product_price), 2)
        AS avg_product_price,

    ROUND(AVG(rating), 2)
        AS avg_rating,

    ROUND(AVG(discount_percentage), 2)
        AS avg_discount_percentage

FROM {{ ref('mart_products') }}

GROUP BY category
ORDER BY total_products DESC
