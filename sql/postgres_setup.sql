

-- E-COMMERCE DATA ENGINEERING PROJECT
-- COMPLETE POSTGRESQL IMPLEMENTATION


BEGIN;


-- 1. CREATE SCHEMAS


CREATE SCHEMA IF NOT EXISTS clean;
CREATE SCHEMA IF NOT EXISTS analytics;



-- 2. CREATE PRODUCTS_RAW TABLE

CREATE TABLE IF NOT EXISTS public.products_raw (
    asin TEXT,
    product_title TEXT,
    product_price TEXT,
    original_price TEXT,
    currency TEXT,
    rating TEXT,
    num_ratings TEXT,
    num_offers TEXT,
    sales_volume TEXT,
    availability TEXT,
    delivery TEXT,
    amazon_choice BOOLEAN,
    best_seller BOOLEAN,
    is_prime BOOLEAN,
    has_variations BOOLEAN,
    climate_friendly BOOLEAN,
    product_badge TEXT,
    product_byline TEXT,
    product_photo TEXT,
    product_url TEXT,
    minimum_offer_price TEXT,
    unit_count TEXT,
    unit_price TEXT,
    book_format TEXT,
    book_formats TEXT,
    coupon_text TEXT,
    source_file TEXT,
    loaded_at TIMESTAMP
);

-- Refresh staging data from the raw JSON table
TRUNCATE TABLE public.products_raw;



-- 3. EXTRACT PRODUCTS FROM RAW JSON


INSERT INTO public.products_raw (
    asin,
    product_title,
    product_price,
    original_price,
    currency,
    rating,
    num_ratings,
    num_offers,
    sales_volume,
    delivery,
    amazon_choice,
    best_seller,
    is_prime,
    has_variations,
    climate_friendly,
    product_byline,
    product_photo,
    product_url,
    minimum_offer_price,
    unit_count,
    source_file,
    loaded_at
)
SELECT
    p->>'asin',
    p->>'product_title',
    p->>'product_price',
    p->>'product_original_price',
    p->>'currency',
    p->>'product_star_rating',
    p->>'product_num_ratings',
    p->>'product_num_offers',
    p->>'sales_volume',
    p->>'delivery',
    (p->>'is_amazon_choice')::BOOLEAN,
    (p->>'is_best_seller')::BOOLEAN,
    (p->>'is_prime')::BOOLEAN,
    (p->>'has_variations')::BOOLEAN,
    (p->>'climate_pledge_friendly')::BOOLEAN,
    p->>'product_byline',
    p->>'product_photo',
    p->>'product_url',
    p->>'product_minimum_offer_price',
    p->>'unit_count',
    r.source_file,
    r.loaded_at

FROM public.amazon_raw_data r

CROSS JOIN LATERAL jsonb_array_elements(
    COALESCE(
        r.raw_data::JSONB #> '{data,products}',
        r.raw_data::JSONB -> 'products'
    )
) AS p;



-- 4. ADD CATEGORY TO PRODUCTS_RAW


ALTER TABLE public.products_raw
ADD COLUMN IF NOT EXISTS category TEXT;

UPDATE public.products_raw p

SET category = COALESCE(
    r.raw_data::JSONB ->> 'category',
    r.raw_data::JSONB #>> '{data,category}',
    INITCAP(
        REGEXP_REPLACE(
            r.source_file,
            '^amazon_|_raw.*$',
            '',
            'i'
        )
    )
)

FROM public.amazon_raw_data r

WHERE p.source_file = r.source_file
AND p.category IS NULL;



-- 5. PRODUCTS CLEAN VIEW


CREATE OR REPLACE VIEW clean.products AS

SELECT
    asin,
    TRIM(product_title) AS product_title,
    category,
    currency,

    NULLIF(
        REGEXP_REPLACE(
            COALESCE(product_price, ''),
            '[^0-9.]',
            '',
            'g'
        ),
        ''
    )::NUMERIC(12,2) AS product_price,

    NULLIF(
        REGEXP_REPLACE(
            COALESCE(original_price, ''),
            '[^0-9.]',
            '',
            'g'
        ),
        ''
    )::NUMERIC(12,2) AS original_price,

    NULLIF(
        REGEXP_REPLACE(
            COALESCE(rating, ''),
            '[^0-9.]',
            '',
            'g'
        ),
        ''
    )::NUMERIC(3,2) AS rating,

    NULLIF(
        REGEXP_REPLACE(
            COALESCE(num_ratings, ''),
            '[^0-9]',
            '',
            'g'
        ),
        ''
    )::INTEGER AS num_ratings,

    NULLIF(
        REGEXP_REPLACE(
            COALESCE(num_offers, ''),
            '[^0-9]',
            '',
            'g'
        ),
        ''
    )::INTEGER AS num_offers,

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

    CASE
        WHEN NULLIF(
            REGEXP_REPLACE(
                COALESCE(original_price, ''),
                '[^0-9.]',
                '',
                'g'
            ),
            ''
        )::NUMERIC > 0

        THEN ROUND(
            (
                1 -
                NULLIF(
                    REGEXP_REPLACE(
                        COALESCE(product_price, ''),
                        '[^0-9.]',
                        '',
                        'g'
                    ),
                    ''
                )::NUMERIC
                /
                NULLIF(
                    REGEXP_REPLACE(
                        COALESCE(original_price, ''),
                        '[^0-9.]',
                        '',
                        'g'
                    ),
                    ''
                )::NUMERIC
            ) * 100,
            2
        )

        ELSE NULL
    END AS discount_percentage

FROM public.products_raw

WHERE asin IS NOT NULL;



-- 6. DIMENSION: CATEGORIES


CREATE TABLE IF NOT EXISTS analytics.dim_categories (
    category_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    category_name TEXT UNIQUE NOT NULL
);

INSERT INTO analytics.dim_categories (category_name)

SELECT DISTINCT
    COALESCE(category, 'Uncategorized')

FROM clean.products

ON CONFLICT (category_name) DO NOTHING;



-- 7. DIMENSION: PRODUCTS


CREATE TABLE IF NOT EXISTS analytics.dim_products (
    product_key INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    asin TEXT UNIQUE NOT NULL,
    product_title TEXT,
    category_id INTEGER REFERENCES analytics.dim_categories(category_id),
    currency TEXT,
    product_byline TEXT,
    product_url TEXT,
    product_photo TEXT,
    amazon_choice BOOLEAN,
    best_seller BOOLEAN,
    is_prime BOOLEAN,
    climate_friendly BOOLEAN
);

-- DISTINCT ON prevents duplicate ASIN conflicts

INSERT INTO analytics.dim_products (
    asin,
    product_title,
    category_id,
    currency,
    product_byline,
    product_url,
    product_photo,
    amazon_choice,
    best_seller,
    is_prime,
    climate_friendly
)

SELECT DISTINCT ON (p.asin)
    p.asin,
    p.product_title,
    c.category_id,
    p.currency,
    p.product_byline,
    p.product_url,
    p.product_photo,
    p.amazon_choice,
    p.best_seller,
    p.is_prime,
    p.climate_friendly

FROM clean.products p

LEFT JOIN analytics.dim_categories c
    ON c.category_name = COALESCE(p.category, 'Uncategorized')

WHERE p.asin IS NOT NULL

ORDER BY
    p.asin,
    p.loaded_at DESC NULLS LAST,
    p.source_file DESC

ON CONFLICT (asin) DO UPDATE SET
    product_title = EXCLUDED.product_title,
    category_id = EXCLUDED.category_id,
    currency = EXCLUDED.currency,
    product_byline = EXCLUDED.product_byline,
    product_url = EXCLUDED.product_url,
    product_photo = EXCLUDED.product_photo,
    amazon_choice = EXCLUDED.amazon_choice,
    best_seller = EXCLUDED.best_seller,
    is_prime = EXCLUDED.is_prime,
    climate_friendly = EXCLUDED.climate_friendly;



-- 8. FACT TABLE: PRODUCT METRICS


CREATE TABLE IF NOT EXISTS analytics.fact_product_metrics (
    metric_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_key INTEGER REFERENCES analytics.dim_products(product_key),
    snapshot_at TIMESTAMP,
    product_price NUMERIC(12,2),
    original_price NUMERIC(12,2),
    rating NUMERIC(3,2),
    num_ratings INTEGER,
    num_offers INTEGER,
    discount_percentage NUMERIC(8,2),
    sales_volume TEXT,
    availability TEXT,
    is_prime BOOLEAN,
    best_seller BOOLEAN,
    amazon_choice BOOLEAN
);

TRUNCATE TABLE analytics.fact_product_metrics RESTART IDENTITY;

INSERT INTO analytics.fact_product_metrics (
    product_key,
    snapshot_at,
    product_price,
    original_price,
    rating,
    num_ratings,
    num_offers,
    discount_percentage,
    sales_volume,
    availability,
    is_prime,
    best_seller,
    amazon_choice
)

SELECT
    d.product_key,
    p.loaded_at,
    p.product_price,
    p.original_price,
    p.rating,
    p.num_ratings,
    p.num_offers,
    p.discount_percentage,
    p.sales_volume,
    p.availability,
    p.is_prime,
    p.best_seller,
    p.amazon_choice

FROM clean.products p

JOIN analytics.dim_products d
    ON d.asin = p.asin;



-- 9. DATA MART: MART PRODUCTS

CREATE OR REPLACE VIEW analytics.mart_products AS

SELECT
    d.product_key,
    d.asin,
    d.product_title,
    c.category_name,
    d.currency,
    d.product_byline,

    f.product_price,
    f.original_price,
    f.rating,
    f.num_ratings,
    f.num_offers,
    f.discount_percentage,
    f.sales_volume,
    f.is_prime,
    f.best_seller,
    f.amazon_choice,
    f.snapshot_at

FROM analytics.dim_products d

LEFT JOIN analytics.dim_categories c
    ON d.category_id = c.category_id

LEFT JOIN analytics.fact_product_metrics f
    ON d.product_key = f.product_key;



-- 10. ANALYTICS: PRODUCT OVERVIEW


CREATE OR REPLACE VIEW analytics.anl_product_overview AS

SELECT
    category_name,
    COUNT(*) AS total_products,
    ROUND(AVG(product_price), 2) AS avg_price,
    ROUND(AVG(rating), 2) AS avg_rating,
    SUM(num_ratings) AS total_ratings,

    COUNT(*) FILTER (
        WHERE is_prime = TRUE
    ) AS prime_products,

    COUNT(*) FILTER (
        WHERE best_seller = TRUE
    ) AS best_sellers

FROM analytics.mart_products

GROUP BY category_name;



-- 11. ANALYTICS: PRICE ANALYSIS


CREATE OR REPLACE VIEW analytics.anl_price_analysis AS

SELECT
    category_name,
    currency,
    COUNT(*) AS product_count,
    ROUND(MIN(product_price), 2) AS min_price,
    ROUND(MAX(product_price), 2) AS max_price,
    ROUND(AVG(product_price), 2) AS avg_price,
    ROUND(AVG(discount_percentage), 2) AS avg_discount

FROM analytics.mart_products

GROUP BY category_name, currency;



-- 12. ANALYTICS: PRODUCT RANKINGS


CREATE OR REPLACE VIEW analytics.anl_product_rankings AS

SELECT
    asin,
    product_title,
    category_name,
    rating,
    num_ratings,
    product_price,

    DENSE_RANK() OVER (
        PARTITION BY category_name
        ORDER BY
            rating DESC NULLS LAST,
            num_ratings DESC NULLS LAST
    ) AS product_rank

FROM analytics.mart_products;



-- 13. ANALYTICS: RATING ANALYSIS


CREATE OR REPLACE VIEW analytics.anl_rating_analysis AS

SELECT
    category_name,
    rating,
    COUNT(*) AS product_count,
    SUM(num_ratings) AS total_customer_ratings,
    ROUND(AVG(num_ratings), 2) AS avg_customer_ratings

FROM analytics.mart_products

GROUP BY category_name, rating;



-- 14. DBT INITIAL MODEL


CREATE OR REPLACE VIEW analytics.my_first_dbt_model AS

SELECT
    asin,
    product_title,
    category_name,
    product_price,
    rating

FROM analytics.mart_products;



-- 15. INDEXES


CREATE INDEX IF NOT EXISTS idx_products_raw_asin
ON public.products_raw(asin);

CREATE INDEX IF NOT EXISTS idx_dim_products_asin
ON analytics.dim_products(asin);

CREATE INDEX IF NOT EXISTS idx_fact_product_key
ON analytics.fact_product_metrics(product_key);

CREATE INDEX IF NOT EXISTS idx_dim_categories_name
ON analytics.dim_categories(category_name);



-- 16. COMMIT


COMMIT;



-- 17. FINAL VALIDATION


SELECT 'products_raw' AS table_name, COUNT(*) AS total_rows
FROM public.products_raw

UNION ALL

SELECT 'clean.products', COUNT(*)
FROM clean.products

UNION ALL

SELECT 'dim_categories', COUNT(*)
FROM analytics.dim_categories

UNION ALL

SELECT 'dim_products', COUNT(*)
FROM analytics.dim_products

UNION ALL

SELECT 'fact_product_metrics', COUNT(*)
FROM analytics.fact_product_metrics

UNION ALL

SELECT 'mart_products', COUNT(*)
FROM analytics.mart_products;




SELECT *
FROM analytics.anl_product_overview;

SELECT *
FROM analytics.anl_price_analysis;

SELECT *
FROM analytics.anl_product_rankings
ORDER BY product_rank
LIMIT 10;

SELECT *
FROM analytics.anl_rating_analysis;
