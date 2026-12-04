
{{ config(materialized='table') }}

WITH ranked_products AS (

    SELECT
        asin,
        product_title,
        category,

        product_price,
        original_price,
        discount_percentage,

        rating,
        num_ratings,

        rating_category,

        product_url,
        product_photo,

        ROW_NUMBER() OVER (
            ORDER BY
                rating DESC,
                num_ratings DESC
        ) AS product_rank

    FROM {{ ref('mart_products') }}

    WHERE
        has_valid_price = TRUE
        AND has_valid_rating = TRUE

)

SELECT *
FROM ranked_products
WHERE product_rank <= 10
ORDER BY product_rank
