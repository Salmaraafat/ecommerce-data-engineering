
{{ config(materialized='table') }}

SELECT
    asin,
    product_title,

    -- Product category from source file
    CASE
        WHEN LOWER(source_file) LIKE '%computer_monitors%'
            THEN 'Computer Monitors'
        WHEN LOWER(source_file) LIKE '%wireless_headphones%'
            THEN 'Wireless Headphones'
        WHEN LOWER(source_file) LIKE '%headphones%'
            THEN 'Headphones'
        WHEN LOWER(source_file) LIKE '%mechanical_keyboards%'
            THEN 'Mechanical Keyboards'
        WHEN LOWER(source_file) LIKE '%smartphones%'
            THEN 'Smartphones'
        WHEN LOWER(source_file) LIKE '%laptops%'
            THEN 'Laptops'
        ELSE 'Other'
    END AS category,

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

    amazon_choice AS is_amazon_choice,
best_seller AS is_best_seller,
is_prime,
has_variations,
climate_friendly,

    availability,
    delivery,

    minimum_offer_price,
    unit_count,
    unit_price,

    book_format,
    book_formats,
    coupon_text,

    has_valid_price,
    has_valid_rating,

    product_badge,
    product_byline,
    product_url,
    product_photo,

    source_file,
    loaded_at,

    CASE
        WHEN rating >= 4.5 THEN 'Excellent'
        WHEN rating >= 4.0 THEN 'Good'
        WHEN rating >= 3.0 THEN 'Average'
        WHEN rating IS NOT NULL THEN 'Poor'
        ELSE 'Not Rated'
    END AS rating_category,

    CURRENT_TIMESTAMP AS mart_created_at

FROM (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY asin
               ORDER BY loaded_at DESC, source_file DESC
           ) AS rn
    FROM {{ ref('int_products') }}
    WHERE product_price IS NOT NULL
) AS ranked_products

WHERE rn = 1
