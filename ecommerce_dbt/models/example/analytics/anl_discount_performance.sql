
{{ config(materialized='table') }}

SELECT
    COUNT(*) AS total_products,

    COUNT(*) FILTER (WHERE has_discount = TRUE)
        AS discounted_products,

    COUNT(*) FILTER (WHERE has_discount = FALSE)
        AS non_discounted_products,

    ROUND(
        COUNT(*) FILTER (WHERE has_discount = TRUE) * 100.0
        / NULLIF(COUNT(*), 0),
        2
    ) AS discounted_percentage,

    ROUND(
        AVG(
            CASE
                WHEN has_discount = TRUE
                THEN discount_percentage
            END
        ),
        2
    ) AS avg_discount_percentage

FROM {{ ref('mart_products') }}
