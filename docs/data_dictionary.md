# Olist E-Commerce Data Warehouse — Data Dictionary

## 1. Project Overview

### Purpose

The Olist Data Warehouse transforms raw Brazilian e-commerce data into structured, reliable information for reporting and business analysis.

The warehouse follows a three-layer architecture:

- **Bronze:** Stores raw source data with minimal transformation.
- **Silver:** Cleans, standardises and prepares data for analysis.
- **Gold:** Organises business data into dimensions and fact tables for reporting.

### Database Architecture

The project uses one SQL Server database named `olist_dwh`, with four schemas:

| Schema | Purpose |
|---|---|
| `bronze` | Stores raw source data. |
| `silver` | Stores cleaned and standardised data. |
| `gold` | Stores analytical dimensions and facts. |
| `etl` | Stores pipeline execution and data-loading audit information. |

## 2. Bronze Layer

### Purpose

The Bronze layer is the raw data storage layer.

It receives the nine original Olist CSV datasets. Source values are stored as `NVARCHAR` to preserve the incoming data before cleaning and type conversion.

The Bronze tables also include metadata columns:

| Column | Purpose |
|---|---|
| `dwh_load_ts` | Records when the data was loaded into the warehouse. |
| `dwh_source_file` | Identifies the source CSV file. |
| `dwh_batch_id` | Identifies the ETL batch responsible for the load. |

### Bronze Tables

| Table | Source file | Description | Loaded rows |
|---|---|---|---:|
| `bronze.orders` | `olist_orders_dataset.csv` | Contains customer order records, order status and order-related timestamps. | 99,441 |
| `bronze.customers` | `olist_customers_dataset.csv` | Contains customer identifiers and customer location information. | 99,441 |
| `bronze.order_items` | `olist_order_items_dataset.csv` | Contains individual products purchased within each order, including seller, price and freight information. | 112,650 |
| `bronze.order_payments` | `olist_order_payments_dataset.csv` | Contains payment details associated with orders, including payment type, installments and payment value. | 103,886 |
| `bronze.order_reviews` | `olist_order_reviews_dataset.csv` | Contains customer reviews, review scores and review-related timestamps. | 99,224 |
| `bronze.products` | `olist_products_dataset.csv` | Contains product identifiers, category information and product attributes. | 32,951 |
| `bronze.sellers` | `olist_sellers_dataset.csv` | Contains seller identifiers and seller location information. | 3,095 |
| `bronze.geolocation` | `olist_geolocation_dataset.csv` | Contains Brazilian ZIP-code prefix location data, including coordinates and city/state information. | 1,000,163 |
| `bronze.category_translation` | `product_category_name_translation.csv` | Maps Portuguese product category names to English translations. | 71 |

**Note:** Row counts represent the recorded Bronze load results for the project. They describe the loaded dataset, not necessarily the number of unique business entities.
## 3. Silver Layer

### Purpose

The Silver layer contains cleaned, standardised and structured data derived from the Bronze layer.

The transformation process prepares the source data for analytical use by applying data type conversions, standardising text values, handling missing values, removing duplicates and correcting data quality issues.

### Silver Tables

| Table | Description | Loaded rows |
|---|---|---:|
| `silver.orders` | Contains cleaned order records, order status and converted order timestamps. | 99,441 |
| `silver.customers` | Contains customer identifiers and standardised customer location details. Maintains both `customer_id` and `customer_unique_id`. | 99,441 |
| `silver.order_items` | Contains cleaned order item records, product and seller identifiers, prices and freight values. | 112,650 |
| `silver.order_payments` | Contains standardised payment records, payment types, installments and payment values. | 103,886 |
| `silver.order_reviews` | Contains cleaned review records. Duplicate review IDs are handled by retaining the selected latest review record. | 98,410 |
| `silver.products` | Contains cleaned product records, corrected source column naming and standardised product attributes. | 32,951 |
| `silver.sellers` | Contains seller identifiers and standardised seller location information. | 3,095 |
| `silver.geolocation` | Contains geolocation records aggregated to one row per ZIP-code prefix. | 19,015 |
| `silver.category_translation` | Contains Portuguese product category names and their English translations, including the two additional category mappings used in the project. | 73 |

### Key Transformation Rules

| Area | Transformation applied |
|---|---|
| Data types | Converts raw text values into appropriate types such as `DATE`, `DATETIME2`, `DECIMAL`, `INT` and `TINYINT`. |
| Text standardisation | Uses trimming and NULL handling to clean text values. |
| Customer identifiers | Preserves `customer_id` as the order-level customer identifier and `customer_unique_id` as the identifier for the actual customer across orders. |
| Review duplicates | Uses duplicate handling to retain one selected record per `review_id`. |
| Geolocation | Aggregates multiple source records into one record per ZIP-code prefix. |
| Product columns | Corrects misspelled source column names during transformation. |
| Product categories | Translates Portuguese category names into English and handles missing categories. |
| Missing values | Retains appropriate NULL values where source information is unavailable rather than inventing values. |
| Invalid product data | Retains affected product records with missing attributes where appropriate and records data quality issues in the ETL error log. |
| Payment types | Standardises the `not_defined` payment type for downstream Unknown-member handling. |

### Silver Data Quality Notes

- The customer table contains 99,441 order-level customer records and 96,096 distinct `customer_unique_id` values.
- The review table contains 98,410 unique review IDs after duplicate handling.
- The geolocation table contains 19,015 ZIP-code prefix records after aggregation.
- The product table retains 32,951 records. Some product attributes remain NULL because the source data is incomplete.
- The category translation table contains 73 mappings, including two additional category mappings.

## 4. Gold Layer

### Purpose

The Gold layer is the analytical layer of the Olist Data Warehouse.

It uses a **star schema** — a data model where central fact tables connect to surrounding dimension tables.

- **Dimension tables:** Describe business entities such as customers, products, sellers and dates.
- **Fact tables:** Store measurable business events such as sales, payments and reviews.
- **Surrogate keys:** Warehouse-generated identifiers used to connect fact records to dimension records.

All seven dimension tables include an Unknown member with surrogate key `-1`. This allows fact records to retain valid dimension references when descriptive information is unavailable.

### 4.1 Dimension Tables

| Table | Primary key | Description |
|---|---|---|
| `gold.dim_customer` | `customer_key` | Stores customer information, including customer business identifier and location. Supports SCD Type 2 historical records. |
| `gold.dim_product` | `product_key` | Stores product identifiers, Portuguese and English category names, product weight and number of product photos. |
| `gold.dim_seller` | `seller_key` | Stores seller identifiers and seller location information, including its geography reference. |
| `gold.dim_geography` | `geography_key` | Stores geographic information by ZIP-code prefix, including city, state and coordinates. |
| `gold.dim_date` | `date_key` | Provides calendar attributes such as full date, year, quarter, month, day name and weekend indicator. |
| `gold.dim_order_status` | `order_status_key` | Stores order statuses and an indicator identifying completed orders. |
| `gold.dim_payment_type` | `payment_type_key` | Stores standardised payment type descriptions. |

### Customer Dimension — SCD Type 2

`gold.dim_customer` uses **Slowly Changing Dimension Type 2 (SCD Type 2)** — a technique for keeping historical versions of dimension records instead of simply overwriting previous values.

Important columns:

| Column | Description |
|---|---|
| `customer_key` | Warehouse-generated customer version identifier. |
| `customer_unique_id` | Business identifier used to recognise the same customer across orders. |
| `geography_key` | Reference to the customer's geography record. |
| `valid_from` | Date from which the customer version is valid. |
| `valid_to` | Date until which the customer version is valid. |
| `is_current` | Indicates whether the record is the current customer version. |

The source dataset does not provide customer change timestamps. The project therefore uses `order_purchase_ts` as the basis for deriving customer version dates.

The initial customer dimension load creates historical versions from the available source records. The current implementation includes an initial-load guard and does not yet implement a complete incremental SCD Type 2 update process.

### 4.2 Fact Tables

| Table | Primary key | Grain — one row represents | Description |
|---|---|---|---|
| `gold.fact_sales` | `sales_key` | One order item | Stores sales price, freight value, total item value and delivery-related measures. |
| `gold.fact_payments` | `payment_key` | One payment line per order | Stores payment type, installment count and payment value. |
| `gold.fact_reviews` | `review_key` | One review | Stores review score and references to the related order, customer and review date. |

### Fact Table Measures

**`gold.fact_sales`**

| Column | Description |
|---|---|
| `price` | Price of the purchased item. |
| `freight_value` | Freight charge associated with the item. |
| `total_item_value` | Item price plus freight value. |
| `days_to_deliver` | Number of days between purchase and delivery, where available. |
| `delivery_delay_days` | Delivery delay measure, where available. |
| `is_late` | Indicates whether the delivery was late; can be NULL when delivery outcome is unknown. |

**`gold.fact_payments`**

| Column | Description |
|---|---|
| `payment_installments` | Number of payment installments. |
| `payment_value` | Monetary value of the payment line. |

**`gold.fact_reviews`**

| Column | Description |
|---|---|
| `review_score` | Customer review score. |

### 4.3 Gold Layer Loaded Row Counts

The following counts were recorded after the successful warehouse load:

| Table | Loaded rows |
|---|---:|
| `gold.dim_customer` | 96,210 |
| `gold.dim_product` | 32,952 |
| `gold.dim_seller` | 3,096 |
| `gold.dim_geography` | 19,016 |
| `gold.dim_date` | 1,462 |
| `gold.dim_order_status` | 9 |
| `gold.dim_payment_type` | 5 |
| `gold.fact_sales` | 112,650 |
| `gold.fact_payments` | 103,886 |
| `gold.fact_reviews` | 98,410 |

**Note:** Dimension row counts include the Unknown member. The customer count also includes historical customer versions created by the SCD Type 2 process.

## 5. ETL Audit Layer

### Purpose

The ETL audit layer records information about warehouse pipeline execution.

It provides visibility into:
- When a master ETL batch starts and finishes.
- Whether a batch completed successfully or failed.
- How many rows were loaded into each target table.
- Which data quality issues were identified during processing.

The audit layer contains three tables.

### 5.1 `etl.batch_log`

**Purpose:** Records the execution status and timing of each master package batch.

| Column | Description |
|---|---|
| `batch_id` | Unique identifier for each ETL batch. |
| `package_name` | Name of the SSIS package being executed. |
| `batch_status` | Current batch status, such as RUNNING, SUCCESS or FAILED. |
| `batch_start_ts` | Timestamp when the batch starts. |
| `batch_end_ts` | Timestamp when the batch finishes. |
| `error_message` | Error details when a batch fails, where available. |

### 5.2 `etl.load_log`

**Purpose:** Records the outcome and row counts of individual table loads.

| Column | Description |
|---|---|
| `load_log_id` | Unique identifier for each load audit record. |
| `batch_id` | Identifies the ETL batch associated with the load. |
| `package_name` | Name of the SSIS package performing the load. |
| `source_file` | Source file associated with the load. |
| `target_table` | Destination table receiving the data. |
| `rows_written` | Number of rows written to the target table. |
| `load_status` | Status of the individual table load. |
| `load_start_ts` | Start timestamp of the load, where recorded. |
| `load_end_ts` | Completion timestamp of the load. |
| `error_message` | Error details associated with the load, where available. |

### 5.3 `etl.error_rows`

**Purpose:** Stores records or error details associated with data quality and transformation issues.

| Column | Description |
|---|---|
| `error_id` | Unique identifier for each logged error. |
| `batch_id` | Associated ETL batch identifier, where available. |
| `package_name` | SSIS package associated with the error, where available. |
| `source_table` | Source table in which the issue was identified. |
| `source_file` | Source file associated with the error, where available. |
| `record_key` | Identifier of the affected source record, where available. |
| `error_column` | Column associated with the issue, where available. |
| `error_reason` | Description of the data quality or transformation issue. |
| `error_type` | Classification of the error, where available. |
| `raw_record` | Original record information, where captured. |
| `error_ts` | Timestamp when the error was logged. |

### 5.4 Audit Process

The master SSIS package coordinates the execution of the warehouse pipeline.

The audit process follows this sequence:

1. `00_master.dtsx` creates a new batch record in `etl.batch_log`.
2. The generated `batch_id` is passed to the child SSIS packages.
3. Each pipeline layer records its table load results in `etl.load_log`.
4. Data quality and transformation issues can be recorded in `etl.error_rows`.
5. When the master package completes successfully, its batch status is updated to SUCCESS.

The intended failure-handling process updates the batch status to FAILED and records error details. This failure path must be validated through a deliberate failure test before it is described as fully verified.

## 6. Key Design Decisions and Assumptions

| Area | Design decision | Reason |
|---|---|---|
| Database architecture | Use one database, `olist_dwh`, with Bronze, Silver, Gold and ETL schemas. | Keeps the warehouse layers organised within one SQL Server database. |
| Bronze data types | Store raw source values as `NVARCHAR`. | Preserves incoming source values before transformation and type conversion. |
| Customer identification | Use `customer_unique_id` as the customer business identifier. | A customer can have different `customer_id` values across orders. |
| Geolocation | Aggregate source geolocation records by ZIP-code prefix. | The source contains multiple location records for the same ZIP-code prefix. |
| Review duplicates | Retain one selected record per `review_id`. | Prevents duplicate reviews from affecting analytical results. |
| Missing product attributes | Retain affected product records with NULL attributes where appropriate and log data quality issues. | Avoids discarding products simply because some source attributes are missing. |
| Unknown dimension members | Insert a dimension member with surrogate key `-1` in every Gold dimension. | Provides a consistent reference when descriptive information is unavailable. |
| Customer history | Use SCD Type 2 customer records. | Preserves historical customer versions available from the source data. |
| Customer version dates | Use order purchase timestamps as the basis for customer version dates. | The source does not provide dedicated customer change timestamps. |
| Fact table design | Separate sales, payments and reviews into three fact tables. | Each fact table represents a different business event and grain. |
| Payment date | Use the order purchase timestamp for the payment fact date key. | The source payment dataset does not provide a dedicated payment timestamp. |
| Revenue definition | Calculate sales revenue using `SUM(fact_sales.price)`. | Keeps item sales revenue separate from freight charges. |
| Delivery analysis | Exclude records with unknown delivery outcomes from late-delivery calculations. | Prevents NULL delivery outcomes from being incorrectly classified. |
| Audit logging | Use batch-level and table-level audit records. | Makes pipeline execution and loading results traceable. |

### Important Implementation Assumptions

1. Customer version dates are derived from order purchase timestamps because customer change timestamps are unavailable.
2. Payment reporting uses the order purchase date because a separate payment timestamp is unavailable.
3. Sales revenue is based on item price and excludes freight unless a specific analysis explicitly includes freight.
4. Historical error records are retained in the ETL error table for audit purposes.
5. The current customer SCD Type 2 implementation supports the initial historical load but is not yet a complete incremental change-processing solution.

