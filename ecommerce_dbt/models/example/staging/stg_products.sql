
{{ config(materialized='view') }}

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
    discount_percentage

FROM {{ source('ecommerce', 'products') }}

WHERE asin IS NOT NULL
