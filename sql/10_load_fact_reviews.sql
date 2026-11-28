USE olist_dwh;
GO

/*
    GOLD FACT REVIEWS LOAD

    Grain: One row per review.
    Business key: review_id.
    Expected rows: 98,410.

    Date lookup:
    review_creation_date -> dim_date.

    Customer lookup:
    order_purchase_timestamp -> SCD Type 2 dim_customer.

    Reload strategy:
    TRUNCATE and reload.
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY

    BEGIN TRANSACTION;

    -- 1. Clear the existing fact table.
    TRUNCATE TABLE gold.fact_reviews;

    -- 2. Load review records with dimension keys.
    INSERT INTO gold.fact_reviews
    (
        review_id,
        order_id,
        date_key,
        customer_key,
        review_score
    )
    SELECT
        CAST(r.review_id AS VARCHAR(50)),
        CAST(r.order_id AS VARCHAR(50)),

        COALESCE(d.date_key, -1),
        COALESCE(cu.customer_key, -1),

        r.review_score

    FROM silver.order_reviews AS r

    INNER JOIN silver.orders AS o
        ON r.order_id = o.order_id

    INNER JOIN silver.customers AS sc
        ON o.customer_id = sc.customer_id

    LEFT JOIN gold.dim_date AS d
        ON CAST(r.review_creation_date AS DATE) = d.full_date

    LEFT JOIN gold.dim_customer AS cu
        ON sc.customer_unique_id = cu.customer_unique_id
        AND CAST(o.order_purchase_timestamp AS DATE)
            BETWEEN cu.valid_from AND cu.valid_to
        AND cu.customer_key <> -1;

    -- 3. Capture inserted row count.
    DECLARE @InsertedRows INT = @@ROWCOUNT;

    -- 4. Confirm expected number of reviews.
    IF @InsertedRows <> 98410
    BEGIN
        THROW 50003,
            'Fact reviews row count does not match expected 98410 rows.',
            1;
    END;

    COMMIT TRANSACTION;

    SELECT
        @InsertedRows AS inserted_fact_review_rows,
        'SUCCESS' AS load_status;

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;
GO


