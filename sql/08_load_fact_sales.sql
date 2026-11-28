USE olist_dwh;
GO

/*
    GOLD FACT SALES LOAD

    Grain: One row per order item.
    Expected rows: 112,650.

    Dimension lookups:
      - dim_date
      - dim_customer (SCD Type 2)
      - dim_product
      - dim_seller
      - dim_order_status

    Reload strategy:
      TRUNCATE and reload.
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY

    BEGIN TRANSACTION;

    -- 1. Clear the existing fact table for a full reload.
    TRUNCATE TABLE gold.fact_sales;

    -- 2. Load sales records with dimension surrogate keys.
    INSERT INTO gold.fact_sales
    (
        order_id,
        order_item_id,
        date_key,
        customer_key,
        product_key,
        seller_key,
        order_status_key,
        price,
        freight_value,
        total_item_value,
        days_to_deliver,
        delivery_delay_days,
        is_late
    )
    SELECT
        CAST(oi.order_id AS VARCHAR(50)),
        oi.order_item_id,

        COALESCE(d.date_key, -1),
        COALESCE(cu.customer_key, -1),
        COALESCE(p.product_key, -1),
        COALESCE(s.seller_key, -1),
        COALESCE(os.order_status_key, -1),

        oi.price,
        oi.freight_value,
        oi.total_item_value,

        -- Days between purchase and customer delivery.
        CASE
            WHEN o.order_delivered_customer_date IS NOT NULL
             AND o.order_purchase_timestamp IS NOT NULL
            THEN DATEDIFF(
                DAY,
                o.order_purchase_timestamp,
                o.order_delivered_customer_date
            )
            ELSE NULL
        END,

        -- Difference between actual and estimated delivery.
        CASE
            WHEN o.order_delivered_customer_date IS NOT NULL
             AND o.order_estimated_delivery_date IS NOT NULL
            THEN DATEDIFF(
                DAY,
                o.order_estimated_delivery_date,
                o.order_delivered_customer_date
            )
            ELSE NULL
        END,

        -- Late means actual delivery happened after estimate.
        CASE
            WHEN o.order_delivered_customer_date IS NULL
              OR o.order_estimated_delivery_date IS NULL
            THEN NULL
            WHEN o.order_delivered_customer_date >
                 o.order_estimated_delivery_date
            THEN 1
            ELSE 0
        END

    FROM silver.order_items AS oi

    INNER JOIN silver.orders AS o
        ON oi.order_id = o.order_id

    INNER JOIN silver.customers AS sc
        ON o.customer_id = sc.customer_id

    LEFT JOIN gold.dim_date AS d
        ON CAST(o.order_purchase_timestamp AS DATE) = d.full_date

    LEFT JOIN gold.dim_customer AS cu
        ON sc.customer_unique_id = cu.customer_unique_id
        AND CAST(o.order_purchase_timestamp AS DATE)
            BETWEEN cu.valid_from AND cu.valid_to
        AND cu.customer_key <> -1

    LEFT JOIN gold.dim_product AS p
        ON oi.product_id = p.product_id
        AND p.product_key <> -1

    LEFT JOIN gold.dim_seller AS s
        ON oi.seller_id = s.seller_id
        AND s.seller_key <> -1

    LEFT JOIN gold.dim_order_status AS os
        ON o.order_status = os.order_status
        AND os.order_status_key <> -1;

    -- 3. Record inserted row count for checking.
    DECLARE @InsertedRows INT = @@ROWCOUNT;

    -- 4. Confirm expected source row count.
    IF @InsertedRows <> 112650
    BEGIN
        THROW 50001,
            'Fact sales row count does not match the expected 112650 rows.',
            1;
    END;

    COMMIT TRANSACTION;

    SELECT
        @InsertedRows AS inserted_fact_sales_rows,
        'SUCCESS' AS load_status;

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;
GO

