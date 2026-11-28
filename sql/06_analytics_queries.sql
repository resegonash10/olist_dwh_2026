/*
    File: 06_analytics_queries.sql
    Project: olist_dwh_2026
    Purpose: Answer the eight required business questions using Gold only.

    Important definitions used in these queries:
      - Sales revenue = SUM(fact_sales.price); freight is excluded.
      - Order counts use COUNT(DISTINCT order_id).
      - Late-delivery analysis excludes orders with NULL is_late
        (normally undelivered/cancelled orders).
      - Seller review attribution uses distinct (order_id, seller_key)
        pairs so an order review is not multiplied by item rows.
      - Customer repeat rate uses customer_unique_id, not customer_id.

    Run after the Gold dimensions and facts have been loaded.
*/

USE olist_dwh;
GO

/* ============================================================
   Q1. Monthly revenue and order count trend (2017–2018)
   ============================================================ */

SELECT
    d.[year],
    d.[month],
    d.month_name,
    SUM(fs.price) AS monthly_revenue,
    COUNT(DISTINCT fs.order_id) AS order_count
FROM gold.fact_sales fs
INNER JOIN gold.dim_date d
    ON fs.date_key = d.date_key
WHERE d.[year] IN (2017, 2018)
GROUP BY
    d.[year],
    d.[month],
    d.month_name
ORDER BY
    d.[year],
    d.[month];
GO

/* ============================================================
   Q2. Top 10 product categories (English) by revenue
   ============================================================ */

SELECT TOP (10)
    COALESCE(NULLIF(LTRIM(RTRIM(p.category_en)), ''), 'Unknown')
        AS product_category_english,
    SUM(fs.price) AS total_revenue,
    COUNT(DISTINCT fs.order_id) AS order_count,
    COUNT_BIG(*) AS order_item_count
FROM gold.fact_sales fs
INNER JOIN gold.dim_product p
    ON fs.product_key = p.product_key
GROUP BY
    COALESCE(NULLIF(LTRIM(RTRIM(p.category_en)), ''), 'Unknown')
ORDER BY
    total_revenue DESC;
GO

/* ============================================================
   Q3. Top 10 sellers by revenue and their average review score

   Reviews are order-level. Build distinct order/seller pairs first
   to avoid multiplying each review by the seller's item count.
   ============================================================ */

;WITH seller_order_pairs AS
(
    SELECT DISTINCT
        order_id,
        seller_key
    FROM gold.fact_sales
),
seller_reviews AS
(
    SELECT
        sop.seller_key,
        AVG(CAST(fr.review_score AS DECIMAL(5,2))) AS average_review_score,
        COUNT(DISTINCT fr.review_id) AS review_count
    FROM seller_order_pairs sop
    INNER JOIN gold.fact_reviews fr
        ON sop.order_id = fr.order_id
    GROUP BY sop.seller_key
),
seller_revenue AS
(
    SELECT
        seller_key,
        SUM(price) AS total_revenue,
        COUNT(DISTINCT order_id) AS order_count
    FROM gold.fact_sales
    GROUP BY seller_key
)
SELECT TOP (10)
    s.seller_id,
    s.city AS seller_city,
    s.state AS seller_state,
    sr.total_revenue,
    sr.order_count,
    rv.average_review_score,
    COALESCE(rv.review_count, 0) AS review_count
FROM seller_revenue sr
INNER JOIN gold.dim_seller s
    ON sr.seller_key = s.seller_key
LEFT JOIN seller_reviews rv
    ON sr.seller_key = rv.seller_key
WHERE sr.seller_key <> -1
ORDER BY sr.total_revenue DESC;
GO

/* ============================================================
   Q4. Percentage of delivered orders delivered late, by customer state
   ============================================================ */

;WITH order_delivery AS
(
    SELECT
        order_id,
        customer_key,
        MAX(CAST(is_late AS INT)) AS is_late
    FROM gold.fact_sales
    WHERE is_late IS NOT NULL
    GROUP BY order_id, customer_key
)
SELECT
    dc.state AS customer_state,
    COUNT_BIG(*) AS delivered_order_count,
    SUM(CASE WHEN od.is_late = 1 THEN 1 ELSE 0 END)
        AS late_order_count,
    CAST(
        100.0 * SUM(CASE WHEN od.is_late = 1 THEN 1 ELSE 0 END)
        / NULLIF(COUNT_BIG(*), 0)
        AS DECIMAL(6,2)
    ) AS late_delivery_percentage
FROM order_delivery od
INNER JOIN gold.dim_customer dc
    ON od.customer_key = dc.customer_key
WHERE od.customer_key <> -1
GROUP BY dc.state
ORDER BY late_delivery_percentage DESC;
GO

/* ============================================================
   Q5. Average delivery days by seller state → customer state
       (top 10 routes)

   First reduce item rows to one row per order/seller/customer route.
   ============================================================ */

;WITH order_routes AS
(
    SELECT
        order_id,
        seller_key,
        customer_key,
        MAX(days_to_deliver) AS days_to_deliver
    FROM gold.fact_sales
    WHERE days_to_deliver IS NOT NULL
    GROUP BY
        order_id,
        seller_key,
        customer_key
)
SELECT TOP (10)
    ds.state AS seller_state,
    dc.state AS customer_state,
    COUNT_BIG(*) AS delivered_order_count,
    CAST(AVG(CAST(r.days_to_deliver AS DECIMAL(10,2)))
         AS DECIMAL(10,2)) AS average_delivery_days
FROM order_routes r
INNER JOIN gold.dim_seller ds
    ON r.seller_key = ds.seller_key
INNER JOIN gold.dim_customer dc
    ON r.customer_key = dc.customer_key
WHERE r.seller_key <> -1
  AND r.customer_key <> -1
GROUP BY
    ds.state,
    dc.state
ORDER BY
    average_delivery_days DESC;
GO

/* ============================================================
   Q6. Payment type mix by revenue and average installments
   ============================================================ */

;WITH payment_type_summary AS
(
    SELECT
        dpt.payment_type,
        SUM(fp.payment_value) AS payment_revenue,
        AVG(CAST(fp.payment_installments AS DECIMAL(10,2)))
            AS average_installments,
        COUNT_BIG(*) AS payment_line_count
    FROM gold.fact_payments fp
    INNER JOIN gold.dim_payment_type dpt
        ON fp.payment_type_key = dpt.payment_type_key
    GROUP BY dpt.payment_type
)
SELECT
    payment_type,
    payment_revenue,
    CAST(
        100.0 * payment_revenue
        / NULLIF(SUM(payment_revenue) OVER (), 0)
        AS DECIMAL(6,2)
    ) AS revenue_mix_percentage,
    CAST(average_installments AS DECIMAL(10,2))
        AS average_installments,
    payment_line_count
FROM payment_type_summary
ORDER BY payment_revenue DESC;
GO

/* ============================================================
   Q7. Repeat customer rate
       Repeat customer = customer_unique_id with more than one order.
   ============================================================ */

;WITH customer_orders AS
(
    SELECT
        dc.customer_unique_id,
        COUNT(DISTINCT fs.order_id) AS order_count
    FROM gold.fact_sales fs
    INNER JOIN gold.dim_customer dc
        ON fs.customer_key = dc.customer_key
    WHERE fs.customer_key <> -1
    GROUP BY dc.customer_unique_id
),
customer_summary AS
(
    SELECT
        COUNT_BIG(*) AS total_customers,
        SUM(CASE WHEN order_count > 1 THEN 1 ELSE 0 END)
            AS repeat_customers
    FROM customer_orders
)
SELECT
    total_customers,
    repeat_customers,
    total_customers - repeat_customers AS one_order_customers,
    CAST(
        100.0 * repeat_customers
        / NULLIF(total_customers, 0)
        AS DECIMAL(6,2)
    ) AS repeat_customer_rate_percentage
FROM customer_summary;
GO

/* ============================================================
   Q8. Does late delivery hurt review scores?
       Compare average review score for late vs on-time orders.

   Reduce fact_sales to one delivery flag per order before joining
   reviews. This prevents item rows from multiplying review rows.
   ============================================================ */

;WITH order_delivery AS
(
    SELECT
        order_id,
        MAX(CAST(is_late AS INT)) AS is_late
    FROM gold.fact_sales
    WHERE is_late IS NOT NULL
    GROUP BY order_id
)
SELECT
    CASE
        WHEN od.is_late = 1 THEN 'Late'
        ELSE 'On time'
    END AS delivery_group,
    COUNT_BIG(*) AS review_count,
    CAST(AVG(CAST(fr.review_score AS DECIMAL(5,2)))
         AS DECIMAL(5,2)) AS average_review_score
FROM gold.fact_reviews fr
INNER JOIN order_delivery od
    ON fr.order_id = od.order_id
GROUP BY od.is_late
ORDER BY od.is_late;
GO