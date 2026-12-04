
{{ config(materialized='table') }}

SELECT
    rating_category,

    COUNT(*) AS total_products,

    ROUND(AVG(rating), 2)
        AS avg_rating,

    ROUND(AVG(num_ratings), 0)
        AS avg_num_ratings,

    SUM(num_ratings)
        AS total_ratings,

    COUNT(*) FILTER (WHERE has_discount = TRUE)
        AS discounted_products

FROM {{ ref('mart_products') }}

WHERE has_valid_rating = TRUE

GROUP BY rating_category

ORDER BY avg_rating DESC
