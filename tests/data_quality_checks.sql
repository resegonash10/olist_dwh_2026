/*
    Olist Data Warehouse
    Data Quality Test 1
    Requirement: Bronze row counts must match source CSV row counts.

    Expected result: 0 rows.
*/

SELECT
    source_table,
    expected_rows,
    actual_rows
FROM
(
    SELECT
        'bronze.customers' AS source_table,
        CAST(99441 AS BIGINT) AS expected_rows,
        COUNT_BIG(*) AS actual_rows
    FROM bronze.customers

    UNION ALL

    SELECT
        'bronze.geolocation',
        1000163,
        COUNT_BIG(*)
    FROM bronze.geolocation

    UNION ALL

    SELECT
        'bronze.order_items',
        112650,
        COUNT_BIG(*)
    FROM bronze.order_items

    UNION ALL

    SELECT
        'bronze.order_payments',
        103886,
        COUNT_BIG(*)
    FROM bronze.order_payments

    UNION ALL

    SELECT
        'bronze.order_reviews',
        99224,
        COUNT_BIG(*)
    FROM bronze.order_reviews

    UNION ALL

    SELECT
        'bronze.orders',
        99441,
        COUNT_BIG(*)
    FROM bronze.orders

    UNION ALL

    SELECT
        'bronze.products',
        32951,
        COUNT_BIG(*)
    FROM bronze.products

    UNION ALL

    SELECT
        'bronze.sellers',
        3095,
        COUNT_BIG(*)
    FROM bronze.sellers

    UNION ALL

    SELECT
        'bronze.product_category_name_translation',
        71,
        COUNT_BIG(*)
    FROM bronze.product_category_name_translation
) AS row_counts
WHERE expected_rows <> actual_rows;

/*
    Data Quality Test 2
    Requirement: No duplicate review IDs in Silver.
    Expected result: 0 rows.
*/

SELECT
    review_id,
    COUNT(*) AS duplicate_count
FROM silver.order_reviews
GROUP BY review_id
HAVING COUNT(*) > 1;

/*
    Data Quality Test 3
    Requirement: One row per ZIP prefix in Silver geolocation.
    Expected result: 0 rows.
*/

SELECT
    geolocation_zip_code_prefix,
    COUNT(*) AS duplicate_count
FROM silver.geolocation
GROUP BY geolocation_zip_code_prefix
HAVING COUNT(*) > 1;

/*
    Data Quality Test 4
    Requirement: No NULL business keys in dimensions.
    Expected result: 0 rows.
*/

SELECT 'dim_customer' AS dimension_table, COUNT(*) AS invalid_rows
FROM gold.dim_customer
WHERE customer_unique_id IS NULL

UNION ALL

SELECT 'dim_product', COUNT(*)
FROM gold.dim_product
WHERE product_id IS NULL

UNION ALL

SELECT 'dim_seller', COUNT(*)
FROM gold.dim_seller
WHERE seller_id IS NULL

UNION ALL

SELECT 'dim_geography', COUNT(*)
FROM gold.dim_geography
WHERE zip_code_prefix IS NULL

UNION ALL

SELECT 'dim_date', COUNT(*)
FROM gold.dim_date
WHERE full_date IS NULL

UNION ALL

SELECT 'dim_order_status', COUNT(*)
FROM gold.dim_order_status
WHERE order_status IS NULL

UNION ALL

SELECT 'dim_payment_type', COUNT(*)
FROM gold.dim_payment_type
WHERE payment_type IS NULL;

SELECT 'dim_date', COUNT(*)
FROM gold.dim_date
WHERE full_date IS NULL
  AND date_key <> -1

/*
    Data Quality Test 5
    Requirement: Surrogate keys must be unique in every dimension.
    Expected result: 0 rows.
*/

SELECT 'dim_customer' AS dimension_table,
       CAST(customer_key AS BIGINT) AS duplicate_key,
       COUNT(*) AS duplicate_count
FROM gold.dim_customer
GROUP BY customer_key
HAVING COUNT(*) > 1

UNION ALL

SELECT 'dim_product',
       CAST(product_key AS BIGINT),
       COUNT(*)
FROM gold.dim_product
GROUP BY product_key
HAVING COUNT(*) > 1

UNION ALL

SELECT 'dim_seller',
       CAST(seller_key AS BIGINT),
       COUNT(*)
FROM gold.dim_seller
GROUP BY seller_key
HAVING COUNT(*) > 1

UNION ALL

SELECT 'dim_geography',
       CAST(geography_key AS BIGINT),
       COUNT(*)
FROM gold.dim_geography
GROUP BY geography_key
HAVING COUNT(*) > 1

UNION ALL

SELECT 'dim_date',
       CAST(date_key AS BIGINT),
       COUNT(*)
FROM gold.dim_date
GROUP BY date_key
HAVING COUNT(*) > 1

UNION ALL

SELECT 'dim_order_status',
       CAST(order_status_key AS BIGINT),
       COUNT(*)
FROM gold.dim_order_status
GROUP BY order_status_key
HAVING COUNT(*) > 1

UNION ALL

SELECT 'dim_payment_type',
       CAST(payment_type_key AS BIGINT),
       COUNT(*)
FROM gold.dim_payment_type
GROUP BY payment_type_key
HAVING COUNT(*) > 1;

/*
    Data Quality Test 6
    Requirement: No orphan foreign keys in Gold fact tables.
    Expected result: 0 rows.
*/

SELECT 'fact_sales.customer_key' AS failed_check,
       COUNT(*) AS orphan_rows
FROM gold.fact_sales f
LEFT JOIN gold.dim_customer d
    ON f.customer_key = d.customer_key
WHERE d.customer_key IS NULL

UNION ALL

SELECT 'fact_sales.product_key', COUNT(*)
FROM gold.fact_sales f
LEFT JOIN gold.dim_product d
    ON f.product_key = d.product_key
WHERE d.product_key IS NULL

UNION ALL

SELECT 'fact_sales.seller_key', COUNT(*)
FROM gold.fact_sales f
LEFT JOIN gold.dim_seller d
    ON f.seller_key = d.seller_key
WHERE d.seller_key IS NULL

UNION ALL

SELECT 'fact_sales.date_key', COUNT(*)
FROM gold.fact_sales f
LEFT JOIN gold.dim_date d
    ON f.date_key = d.date_key
WHERE d.date_key IS NULL

UNION ALL

SELECT 'fact_sales.order_status_key', COUNT(*)
FROM gold.fact_sales f
LEFT JOIN gold.dim_order_status d
    ON f.order_status_key = d.order_status_key
WHERE d.order_status_key IS NULL

UNION ALL

SELECT 'fact_payments.customer_key', COUNT(*)
FROM gold.fact_payments f
LEFT JOIN gold.dim_customer d
    ON f.customer_key = d.customer_key
WHERE d.customer_key IS NULL

UNION ALL

SELECT 'fact_payments.payment_type_key', COUNT(*)
FROM gold.fact_payments f
LEFT JOIN gold.dim_payment_type d
    ON f.payment_type_key = d.payment_type_key
WHERE d.payment_type_key IS NULL

UNION ALL

SELECT 'fact_payments.date_key', COUNT(*)
FROM gold.fact_payments f
LEFT JOIN gold.dim_date d
    ON f.date_key = d.date_key
WHERE d.date_key IS NULL

UNION ALL

SELECT 'fact_payments.customer_key', COUNT(*)
FROM gold.fact_reviews f
LEFT JOIN gold.dim_customer d
    ON f.customer_key = d.customer_key
WHERE d.customer_key IS NULL

UNION ALL

SELECT 'fact_reviews.date_key', COUNT(*)
FROM gold.fact_reviews f
LEFT JOIN gold.dim_date d
    ON f.date_key = d.date_key
WHERE d.date_key IS NULL;

/*
    Data Quality Test 7
    Requirement: Gold sales revenue must match Silver order item prices.
    Expected result: 0 rows.
*/

SELECT
    'Sales revenue mismatch' AS test_name,
    s.silver_total,
    g.gold_total,
    g.gold_total - s.silver_total AS difference
FROM
(
    SELECT SUM(price) AS silver_total
    FROM silver.order_items
) s
CROSS JOIN
(
    SELECT SUM(price) AS gold_total
    FROM gold.fact_sales
) g
WHERE ABS(g.gold_total - s.silver_total) > 0.01;

/*
    Data Quality Test 8
    Requirement: Gold payment total must match Silver payment total.
    Expected result: 0 rows.
*/

SELECT
    'Payment value mismatch' AS test_name,
    s.silver_total,
    g.gold_total,
    g.gold_total - s.silver_total AS difference
FROM
(
    SELECT SUM(payment_value) AS silver_total
    FROM silver.order_payments
) s
CROSS JOIN
(
    SELECT SUM(payment_value) AS gold_total
    FROM gold.fact_payments
) g
WHERE ABS(g.gold_total - s.silver_total) > 0.01;

/*
    Data Quality Test 9
    Requirement: Exactly one current record per customer_unique_id.
    Expected result: 0 rows.
*/

SELECT
    customer_unique_id,
    COUNT(*) AS current_record_count
FROM gold.dim_customer
WHERE is_current = 1
GROUP BY customer_unique_id
HAVING COUNT(*) <> 1;

/*
    Data Quality Test 10
    Requirement: No negative prices or freight values in Silver.
    Expected result: 0 rows.
*/

SELECT
    order_id,
    order_item_id,
    price,
    freight_value
FROM silver.order_items
WHERE price < 0
   OR freight_value < 0;