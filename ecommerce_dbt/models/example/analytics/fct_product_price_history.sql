
{{ config(materialized='table') }}

WITH normalized_products AS (

    SELECT
        asin,
        product_title,

        CASE
            WHEN asin = 'B0CZPHPJLN'
                THEN 'wireless headphones'
            ELSE category
        END AS category,

        currency,
        product_price,
        original_price,
        loaded_at::date AS snapshot_date,
        loaded_at AS snapshot_at,
        source_file

    FROM {{ ref('stg_products') }}

    WHERE asin IS NOT NULL
      AND product_price IS NOT NULL
      AND loaded_at IS NOT NULL
),

ranked_snapshots AS (

    SELECT
        *,

        ROW_NUMBER() OVER (
            PARTITION BY asin, snapshot_date
            ORDER BY snapshot_at DESC, source_file DESC
        ) AS row_num

    FROM normalized_products
),

daily_snapshots AS (

    SELECT
        asin,
        product_title,
        category,
        currency,
        product_price,
        original_price,
        snapshot_date,
        snapshot_at,
        source_file

    FROM ranked_snapshots
    WHERE row_num = 1
),

price_changes AS (

    SELECT
        *,

        LAG(product_price) OVER (
            PARTITION BY asin
            ORDER BY snapshot_date, snapshot_at
        ) AS previous_price

    FROM daily_snapshots
)

SELECT
    *,

    product_price - previous_price
        AS price_change,

    ROUND(
        (
            (product_price - previous_price)
            / NULLIF(previous_price, 0)
        ) * 100,
        2
    ) AS price_change_pct

FROM price_changes
