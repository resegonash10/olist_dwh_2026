/*==============================================================
  Project: Olist E-Commerce Data Warehouse
  Script: 03_silver_ddl.sql
  Purpose: Create Silver layer tables
  Layer: Silver - Cleansed and Standardised Data
==============================================================*/

USE olist_dwh;
GO

/*==============================================================
  1. CUSTOMERS
==============================================================*/

IF OBJECT_ID('silver.customers', 'U') IS NULL
BEGIN
    CREATE TABLE silver.customers
    (
        customer_id NVARCHAR(50),
        customer_unique_id NVARCHAR(50),
        customer_zip_code_prefix CHAR(5),
        customer_city NVARCHAR(100),
        customer_state NVARCHAR(10),

        dwh_load_ts DATETIME2 NOT NULL
            DEFAULT SYSDATETIME()
    );
END;
GO

/*==============================================================
  2. ORDERS
==============================================================*/

IF OBJECT_ID('silver.orders', 'U') IS NULL
BEGIN
    CREATE TABLE silver.orders
    (
        order_id NVARCHAR(50),
        customer_id NVARCHAR(50),
        order_status NVARCHAR(30),
        order_purchase_timestamp DATETIME2,
        order_approved_at DATETIME2,
        order_delivered_carrier_date DATETIME2,
        order_delivered_customer_date DATETIME2,
        order_estimated_delivery_date DATETIME2,
        is_delivered BIT,

        dwh_load_ts DATETIME2 NOT NULL
            DEFAULT SYSDATETIME()
    );
END;
GO

/*==============================================================
  3. ORDER ITEMS
==============================================================*/

IF OBJECT_ID('silver.order_items', 'U') IS NULL
BEGIN
    CREATE TABLE silver.order_items
    (
        order_id NVARCHAR(50),
        order_item_id INT,
        product_id NVARCHAR(50),
        seller_id NVARCHAR(50),
        shipping_limit_date DATETIME2,
        price DECIMAL(10,2),
        freight_value DECIMAL(10,2),
        total_item_value DECIMAL(10,2),

        dwh_load_ts DATETIME2 NOT NULL
            DEFAULT SYSDATETIME()
    );
END;
GO

/*==============================================================
  4. ORDER PAYMENTS
==============================================================*/

IF OBJECT_ID('silver.order_payments', 'U') IS NULL
BEGIN
    CREATE TABLE silver.order_payments
    (
        order_id NVARCHAR(50),
        payment_sequential INT,
        payment_type NVARCHAR(50),
        payment_installments INT,
        payment_value DECIMAL(10,2),

        dwh_load_ts DATETIME2 NOT NULL
            DEFAULT SYSDATETIME()
    );
END;
GO

/*==============================================================
  5. ORDER REVIEWS
==============================================================*/

IF OBJECT_ID('silver.order_reviews', 'U') IS NULL
BEGIN
    CREATE TABLE silver.order_reviews
    (
        review_id NVARCHAR(50),
        order_id NVARCHAR(50),
        review_score TINYINT,
        review_comment_title NVARCHAR(MAX),
        review_comment_message NVARCHAR(MAX),
        review_creation_date DATETIME2,
        review_answer_timestamp DATETIME2,

        dwh_load_ts DATETIME2 NOT NULL
            DEFAULT SYSDATETIME()
    );
END;
GO

/*==============================================================
  6. PRODUCTS
==============================================================*/

IF OBJECT_ID('silver.products', 'U') IS NULL
BEGIN
    CREATE TABLE silver.products
    (
        product_id NVARCHAR(50),
        product_category_name NVARCHAR(100),
        product_category_name_english NVARCHAR(100),
        product_name_length INT,
        product_description_length INT,
        product_photos_qty INT,
        product_weight_g DECIMAL(10,2),
        product_length_cm DECIMAL(10,2),
        product_height_cm DECIMAL(10,2),
        product_width_cm DECIMAL(10,2),

        dwh_load_ts DATETIME2 NOT NULL
            DEFAULT SYSDATETIME()
    );
END;
GO

/*==============================================================
  7. SELLERS
==============================================================*/

IF OBJECT_ID('silver.sellers', 'U') IS NULL
BEGIN
    CREATE TABLE silver.sellers
    (
        seller_id NVARCHAR(50),
        seller_zip_code_prefix CHAR(5),
        seller_city NVARCHAR(100),
        seller_state NVARCHAR(10),

        dwh_load_ts DATETIME2 NOT NULL
            DEFAULT SYSDATETIME()
    );
END;
GO

/*==============================================================
  8. GEOLOCATION
  One row per ZIP prefix
==============================================================*/

IF OBJECT_ID('silver.geolocation', 'U') IS NULL
BEGIN
    CREATE TABLE silver.geolocation
    (
        geolocation_zip_code_prefix CHAR(5) NOT NULL,
        geolocation_lat DECIMAL(10,7),
        geolocation_lng DECIMAL(10,7),
        geolocation_city NVARCHAR(100),
        geolocation_state NVARCHAR(10),

        dwh_load_ts DATETIME2 NOT NULL
            DEFAULT SYSDATETIME(),

        CONSTRAINT PK_silver_geolocation
            PRIMARY KEY (geolocation_zip_code_prefix)
    );
END;
GO

/*==============================================================
  9. CATEGORY TRANSLATION
==============================================================*/

IF OBJECT_ID('silver.category_translation', 'U') IS NULL
BEGIN
    CREATE TABLE silver.category_translation
    (
        product_category_name NVARCHAR(100),
        product_category_name_english NVARCHAR(100),

        dwh_load_ts DATETIME2 NOT NULL
            DEFAULT SYSDATETIME()
    );
END;
GO

PRINT 'Silver table creation checks completed.';
GO