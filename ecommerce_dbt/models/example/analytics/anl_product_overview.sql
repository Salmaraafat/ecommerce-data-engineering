
{{ config(materialized='table') }}

SELECT

    COUNT(*) AS total_products,

    COUNT(DISTINCT category)
        AS total_categories,

    ROUND(AVG(product_price), 2)
        AS avg_product_price,

    ROUND(AVG(rating), 2)
        AS avg_rating,

    SUM(num_ratings)
        AS total_ratings,

    COUNT(*) FILTER (WHERE has_discount = TRUE)
        AS discounted_products,

    ROUND(
        COUNT(*) FILTER (WHERE has_discount = TRUE)
        * 100.0 / NULLIF(COUNT(*), 0),
        2
    ) AS discounted_percentage,

    COUNT(*) FILTER (WHERE is_prime = TRUE)
        AS prime_products,

    COUNT(*) FILTER (WHERE is_amazon_choice = TRUE)
        AS amazon_choice_products,

    COUNT(*) FILTER (WHERE is_best_seller = TRUE)
        AS best_seller_products

FROM {{ ref('mart_products') }}
