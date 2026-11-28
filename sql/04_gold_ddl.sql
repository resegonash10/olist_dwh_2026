/*
    File: 04_gold_ddl.sql
    Project: olist_dwh_2026
    Purpose: Create the Gold star schema for the Olist warehouse.

    Rubric alignment:
      - 7 dimensions and 3 fact tables
      - Declared fact grains
      - Surrogate keys on dimensions
      - -1 Unknown row in every dimension
      - Customer dimension supports SCD Type 2
      - Date dimension covers 2016-01-01 through 2019-12-31
      - Primary and foreign key constraints

    Re-runnable behaviour:
      - Tables are created only when missing.
      - Existing tables and data are not dropped or truncated.
      - Unknown rows and date rows are inserted only when missing.

    Run after:
      00_create_database.sql
      01_create_schemas.sql
      02_bronze_ddl.sql
      03_silver_ddl.sql
*/

USE olist_dwh;
GO

IF SCHEMA_ID('gold') IS NULL
    EXEC('CREATE SCHEMA gold');
GO

/* ============================================================
   1. DIMENSION TABLES
   ============================================================ */

IF OBJECT_ID('gold.dim_geography', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_geography
    (
        geography_key INT IDENTITY(1,1) NOT NULL,
        zip_code_prefix CHAR(5) NOT NULL,
        city VARCHAR(100) NOT NULL,
        state VARCHAR(10) NOT NULL,
        latitude DECIMAL(10,7) NULL,
        longitude DECIMAL(10,7) NULL,
        CONSTRAINT pk_dim_geography PRIMARY KEY (geography_key)
    );
END;
GO

IF OBJECT_ID('gold.dim_date', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_date
    (
        date_key INT NOT NULL,
        full_date DATE NOT NULL,
        [year] INT NOT NULL,
        [quarter] INT NOT NULL,
        [month] INT NOT NULL,
        month_name VARCHAR(20) NOT NULL,
        day_of_week INT NOT NULL,
        day_name VARCHAR(20) NOT NULL,
        is_weekend BIT NOT NULL,
        CONSTRAINT pk_dim_date PRIMARY KEY (date_key),
        CONSTRAINT uq_dim_date_full_date UNIQUE (full_date)
    );
END;
GO

IF OBJECT_ID('gold.dim_order_status', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_order_status
    (
        order_status_key INT IDENTITY(1,1) NOT NULL,
        order_status VARCHAR(30) NOT NULL,
        is_completed BIT NOT NULL,
        CONSTRAINT pk_dim_order_status PRIMARY KEY (order_status_key)
    );
END;
GO

IF OBJECT_ID('gold.dim_payment_type', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_payment_type
    (
        payment_type_key INT IDENTITY(1,1) NOT NULL,
        payment_type VARCHAR(50) NOT NULL,
        CONSTRAINT pk_dim_payment_type PRIMARY KEY (payment_type_key)
    );
END;
GO

IF OBJECT_ID('gold.dim_product', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_product
    (
        product_key INT IDENTITY(1,1) NOT NULL,
        product_id VARCHAR(50) NOT NULL,
        category_pt VARCHAR(100) NULL,
        category_en VARCHAR(100) NULL,
        weight_g INT NULL,
        photos_qty INT NULL,
        CONSTRAINT pk_dim_product PRIMARY KEY (product_key)
    );
END;
GO

IF OBJECT_ID('gold.dim_seller', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_seller
    (
        seller_key INT IDENTITY(1,1) NOT NULL,
        seller_id VARCHAR(50) NOT NULL,
        geography_key INT NOT NULL,
        city VARCHAR(100) NOT NULL,
        state VARCHAR(10) NOT NULL,
        CONSTRAINT pk_dim_seller PRIMARY KEY (seller_key),
        CONSTRAINT fk_dim_seller_dim_geography
            FOREIGN KEY (geography_key)
            REFERENCES gold.dim_geography (geography_key)
    );
END;
GO

IF OBJECT_ID('gold.dim_customer', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_customer
    (
        customer_key INT IDENTITY(1,1) NOT NULL,
        customer_unique_id VARCHAR(50) NOT NULL,
        geography_key INT NOT NULL,
        city VARCHAR(100) NOT NULL,
        state VARCHAR(10) NOT NULL,
        valid_from DATE NOT NULL,
        valid_to DATE NOT NULL,
        is_current BIT NOT NULL,
        CONSTRAINT pk_dim_customer PRIMARY KEY (customer_key),
        CONSTRAINT fk_dim_customer_dim_geography
            FOREIGN KEY (geography_key)
            REFERENCES gold.dim_geography (geography_key)
    );
END;
GO

/* ============================================================
   2. FACT TABLES
   ============================================================ */

/* Grain: one row per order item. */
IF OBJECT_ID('gold.fact_sales', 'U') IS NULL
BEGIN
    CREATE TABLE gold.fact_sales
    (
        sales_key BIGINT IDENTITY(1,1) NOT NULL,
        order_id VARCHAR(50) NOT NULL,
        order_item_id INT NOT NULL,
        date_key INT NOT NULL,
        customer_key INT NOT NULL,
        product_key INT NOT NULL,
        seller_key INT NOT NULL,
        order_status_key INT NOT NULL,
        price DECIMAL(10,2) NOT NULL,
        freight_value DECIMAL(10,2) NOT NULL,
        total_item_value DECIMAL(10,2) NOT NULL,
        days_to_deliver INT NULL,
        delivery_delay_days INT NULL,
        is_late BIT NULL,
        CONSTRAINT pk_fact_sales PRIMARY KEY (sales_key),
        CONSTRAINT fk_fact_sales_dim_date
            FOREIGN KEY (date_key) REFERENCES gold.dim_date (date_key),
        CONSTRAINT fk_fact_sales_dim_customer
            FOREIGN KEY (customer_key) REFERENCES gold.dim_customer (customer_key),
        CONSTRAINT fk_fact_sales_dim_product
            FOREIGN KEY (product_key) REFERENCES gold.dim_product (product_key),
        CONSTRAINT fk_fact_sales_dim_seller
            FOREIGN KEY (seller_key) REFERENCES gold.dim_seller (seller_key),
        CONSTRAINT fk_fact_sales_dim_order_status
            FOREIGN KEY (order_status_key) REFERENCES gold.dim_order_status (order_status_key)
    );
END;
GO

/* Grain: one row per payment line per order. */
IF OBJECT_ID('gold.fact_payments', 'U') IS NULL
BEGIN
    CREATE TABLE gold.fact_payments
    (
        payment_key BIGINT IDENTITY(1,1) NOT NULL,
        order_id VARCHAR(50) NOT NULL,
        payment_sequential INT NOT NULL,
        date_key INT NOT NULL,
        customer_key INT NOT NULL,
        payment_type_key INT NOT NULL,
        payment_installments INT NULL,
        payment_value DECIMAL(10,2) NOT NULL,
        CONSTRAINT pk_fact_payments PRIMARY KEY (payment_key),
        CONSTRAINT fk_fact_payments_dim_date
            FOREIGN KEY (date_key) REFERENCES gold.dim_date (date_key),
        CONSTRAINT fk_fact_payments_dim_customer
            FOREIGN KEY (customer_key) REFERENCES gold.dim_customer (customer_key),
        CONSTRAINT fk_fact_payments_dim_payment_type
            FOREIGN KEY (payment_type_key) REFERENCES gold.dim_payment_type (payment_type_key)
    );
END;
GO

/* Grain: one row per review. */
IF OBJECT_ID('gold.fact_reviews', 'U') IS NULL
BEGIN
    CREATE TABLE gold.fact_reviews
    (
        review_key BIGINT IDENTITY(1,1) NOT NULL,
        review_id VARCHAR(50) NOT NULL,
        order_id VARCHAR(50) NOT NULL,
        date_key INT NOT NULL,
        customer_key INT NOT NULL,
        review_score TINYINT NOT NULL,
        CONSTRAINT pk_fact_reviews PRIMARY KEY (review_key),
        CONSTRAINT fk_fact_reviews_dim_date
            FOREIGN KEY (date_key) REFERENCES gold.dim_date (date_key),
        CONSTRAINT fk_fact_reviews_dim_customer
            FOREIGN KEY (customer_key) REFERENCES gold.dim_customer (customer_key)
    );
END;
GO

/* ============================================================
   3. UNKNOWN ROWS
   Insert the -1 row only if it is not already present.
   ============================================================ */

IF NOT EXISTS (SELECT 1 FROM gold.dim_geography WHERE geography_key = -1)
BEGIN
    SET IDENTITY_INSERT gold.dim_geography ON;
    INSERT INTO gold.dim_geography
        (geography_key, zip_code_prefix, city, state, latitude, longitude)
    VALUES
        (-1, '00000', 'Unknown', 'Unknown', NULL, NULL);
    SET IDENTITY_INSERT gold.dim_geography OFF;
END;
GO

IF NOT EXISTS (SELECT 1 FROM gold.dim_date WHERE date_key = -1)
BEGIN
    INSERT INTO gold.dim_date
        (date_key, full_date, [year], [quarter], [month],
         month_name, day_of_week, day_name, is_weekend)
    VALUES
        (-1, '19000101', 1900, 1, 1, 'Unknown', 0, 'Unknown', 0);
END;
GO

IF NOT EXISTS (SELECT 1 FROM gold.dim_order_status WHERE order_status_key = -1)
BEGIN
    SET IDENTITY_INSERT gold.dim_order_status ON;
    INSERT INTO gold.dim_order_status
        (order_status_key, order_status, is_completed)
    VALUES (-1, 'Unknown', 0);
    SET IDENTITY_INSERT gold.dim_order_status OFF;
END;
GO

IF NOT EXISTS (SELECT 1 FROM gold.dim_payment_type WHERE payment_type_key = -1)
BEGIN
    SET IDENTITY_INSERT gold.dim_payment_type ON;
    INSERT INTO gold.dim_payment_type
        (payment_type_key, payment_type)
    VALUES (-1, 'Unknown');
    SET IDENTITY_INSERT gold.dim_payment_type OFF;
END;
GO

IF NOT EXISTS (SELECT 1 FROM gold.dim_product WHERE product_key = -1)
BEGIN
    SET IDENTITY_INSERT gold.dim_product ON;
    INSERT INTO gold.dim_product
        (product_key, product_id, category_pt, category_en, weight_g, photos_qty)
    VALUES (-1, 'UNKNOWN', 'Unknown', 'Unknown', NULL, NULL);
    SET IDENTITY_INSERT gold.dim_product OFF;
END;
GO

IF NOT EXISTS (SELECT 1 FROM gold.dim_seller WHERE seller_key = -1)
BEGIN
    SET IDENTITY_INSERT gold.dim_seller ON;
    INSERT INTO gold.dim_seller
        (seller_key, seller_id, geography_key, city, state)
    VALUES (-1, 'UNKNOWN', -1, 'Unknown', 'Unknown');
    SET IDENTITY_INSERT gold.dim_seller OFF;
END;
GO

IF NOT EXISTS (SELECT 1 FROM gold.dim_customer WHERE customer_key = -1)
BEGIN
    SET IDENTITY_INSERT gold.dim_customer ON;
    INSERT INTO gold.dim_customer
        (customer_key, customer_unique_id, geography_key, city, state,
         valid_from, valid_to, is_current)
    VALUES
        (-1, 'UNKNOWN', -1, 'Unknown', 'Unknown',
         '19000101', '99991231', 1);
    SET IDENTITY_INSERT gold.dim_customer OFF;
END;
GO

/* ============================================================
   4. DATE DIMENSION
   Generate the required calendar range from 2016-01-01 to
   2019-12-31. Insert missing dates only.
   ============================================================ */

SET LANGUAGE English;
SET DATEFIRST 1;
GO

;WITH calendar_dates AS
(
    SELECT CONVERT(DATE, '20160101', 112) AS full_date

    UNION ALL

    SELECT DATEADD(DAY, 1, full_date)
    FROM calendar_dates
    WHERE full_date < CONVERT(DATE, '20191231', 112)
)
INSERT INTO gold.dim_date
(
    date_key,
    full_date,
    [year],
    [quarter],
    [month],
    month_name,
    day_of_week,
    day_name,
    is_weekend
)
SELECT
    CONVERT(INT, CONVERT(CHAR(8), c.full_date, 112)),
    c.full_date,
    YEAR(c.full_date),
    DATEPART(QUARTER, c.full_date),
    MONTH(c.full_date),
    DATENAME(MONTH, c.full_date),
    DATEPART(WEEKDAY, c.full_date),
    DATENAME(WEEKDAY, c.full_date),
    CASE WHEN DATEPART(WEEKDAY, c.full_date) IN (6, 7)
         THEN 1 ELSE 0 END
FROM calendar_dates c
WHERE NOT EXISTS
(
    SELECT 1
    FROM gold.dim_date d
    WHERE d.date_key =
        CONVERT(INT, CONVERT(CHAR(8), c.full_date, 112))
)
OPTION (MAXRECURSION 0);
GO

/*
    Dimension business-key uniqueness is managed by the dimension
    load process. dim_customer intentionally allows multiple versions
    of customer_unique_id because it is an SCD Type 2 dimension.

    Fact tables intentionally keep order_id as a degenerate dimension.
    Do not add payment_value to fact_sales.
*/
