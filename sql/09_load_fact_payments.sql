USE olist_dwh;
GO

/*
    GOLD FACT PAYMENTS LOAD

    Grain: One row per order payment line.
    Business key: order_id + payment_sequential.
    Expected rows: 103,886.

    Date assumption:
    The payment source has no payment timestamp.
    Use the associated order_purchase_timestamp.

    Unknown payment types:
    not_defined maps to payment_type_key = -1.

    Reload strategy:
    TRUNCATE and reload.
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY

    BEGIN TRANSACTION;

    -- 1. Clear the fact table for a full reload.
    TRUNCATE TABLE gold.fact_payments;

    -- 2. Insert payment records.
    INSERT INTO gold.fact_payments
    (
        order_id,
        payment_sequential,
        date_key,
        customer_key,
        payment_type_key,
        payment_installments,
        payment_value
    )
    SELECT
        CAST(op.order_id AS VARCHAR(50)),
        op.payment_sequential,

        COALESCE(d.date_key, -1),
        COALESCE(cu.customer_key, -1),

        CASE
            WHEN LOWER(LTRIM(RTRIM(op.payment_type))) = 'not_defined'
                THEN -1
            ELSE COALESCE(pt.payment_type_key, -1)
        END,

        op.payment_installments,
        op.payment_value

    FROM silver.order_payments AS op

    INNER JOIN silver.orders AS o
        ON op.order_id = o.order_id

    INNER JOIN silver.customers AS sc
        ON o.customer_id = sc.customer_id

    LEFT JOIN gold.dim_date AS d
        ON CAST(o.order_purchase_timestamp AS DATE) = d.full_date

    LEFT JOIN gold.dim_customer AS cu
        ON sc.customer_unique_id = cu.customer_unique_id
        AND CAST(o.order_purchase_timestamp AS DATE)
            BETWEEN cu.valid_from AND cu.valid_to
        AND cu.customer_key <> -1

    LEFT JOIN gold.dim_payment_type AS pt
        ON LOWER(LTRIM(RTRIM(op.payment_type))) =
           LOWER(LTRIM(RTRIM(pt.payment_type)))
        AND pt.payment_type_key <> -1
        AND LOWER(LTRIM(RTRIM(op.payment_type))) <> 'not_defined';

    -- 3. Capture the inserted row count.
    DECLARE @InsertedRows INT = @@ROWCOUNT;

    -- 4. Confirm the expected number of payment records.
    IF @InsertedRows <> 103886
    BEGIN
        THROW 50002,
            'Fact payments row count does not match expected 103886 rows.',
            1;
    END;

    COMMIT TRANSACTION;

    SELECT
        @InsertedRows AS inserted_fact_payment_rows,
        'SUCCESS' AS load_status;

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;
GO
