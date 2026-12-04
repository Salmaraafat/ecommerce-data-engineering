
{{ config(materialized='table') }}

SELECT
    asin AS product_key,
    MD5(category) AS category_key,

    product_price,
    original_price,
    currency,

    discount_amount,
    discount_percentage,
    has_discount,

    rating,
    num_ratings,
    num_offers,
    sales_volume,

    minimum_offer_price,
    unit_price,

    is_amazon_choice,
    is_best_seller,
    is_prime,
    has_variations,
    climate_friendly,

    has_valid_price,
    has_valid_rating,

    rating_category,
    mart_created_at

FROM {{ ref('mart_products') }}
