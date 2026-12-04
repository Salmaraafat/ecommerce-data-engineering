
{{ config(materialized='view') }}

WITH ranked_products AS (

    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY asin
            ORDER BY loaded_at DESC NULLS LAST
        ) AS row_num

    FROM {{ ref('stg_products') }}

),

products AS (

    SELECT *
    FROM ranked_products
    WHERE row_num = 1

),

final AS (

    SELECT
        asin,
        product_title,
        category,
        currency,
        product_price,
        original_price,
        rating,
        num_ratings,
        num_offers,
        sales_volume,
        availability,
        delivery,
        amazon_choice,
        best_seller,
        is_prime,
        has_variations,
        climate_friendly,
        product_badge,
        product_byline,
        product_photo,
        product_url,
        minimum_offer_price,
        unit_count,
        unit_price,
        book_format,
        book_formats,
        coupon_text,
        source_file,
        loaded_at,

        -- Discount amount
        CASE
            WHEN original_price > product_price
            THEN ROUND(original_price - product_price, 2)
            ELSE 0
        END AS discount_amount,

        -- Discount percentage
        CASE
            WHEN original_price > product_price
            THEN ROUND(
                (original_price - product_price)
                / NULLIF(original_price, 0) * 100,
                2
            )
            ELSE 0
        END AS discount_percentage,

        -- Discount flag
        CASE
            WHEN original_price > product_price
            THEN TRUE
            ELSE FALSE
        END AS has_discount,

        -- Data quality flags
        CASE
            WHEN product_price > 0 THEN TRUE
            ELSE FALSE
        END AS has_valid_price,

        CASE
            WHEN rating BETWEEN 0 AND 5 THEN TRUE
            ELSE FALSE
        END AS has_valid_rating

    FROM products

)

SELECT *
FROM final

