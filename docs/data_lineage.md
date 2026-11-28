# Olist E-Commerce Data Warehouse — End-to-End Data Lineage

## 1. Overview

This document describes how data moves through the Olist E-Commerce Data Warehouse, from the original CSV source files through the Bronze, Silver and Gold layers.

The project uses SQL Server Integration Services (SSIS) to orchestrate data ingestion and transformation.

**Target database:** `olist_dwh`

**Schemas:**

- `bronze` — raw source data
- `silver` — cleaned and standardised data
- `gold` — analytical dimensions and fact tables
- `etl` — pipeline execution and load auditing

## 2. End-to-End Data Flow

The warehouse follows a three-layer Medallion Architecture.

```mermaid
flowchart TD
    A["9 Olist CSV Source Files"] --> B["Bronze Layer"]
    B --> C["Silver Layer"]
    C --> D["Gold Layer"]
    D --> E["Business Analytics"]

    B --> F["ETL Audit"]
    C --> F
    D --> F

    F --> G["etl.batch_log"]
    F --> H["etl.load_log"]
    F --> I["etl.error_rows"]
```

### Layer Responsibilities

| Layer | Purpose |
|---|---|
| Source | Original Olist CSV datasets. |
| Bronze | Stores raw source values with ingestion metadata. |
| Silver | Cleans, standardises and deduplicates source data. |
| Gold | Stores business-oriented dimensions and fact tables in a star schema. |
| ETL | Records batch execution, table loads and data quality errors. |

## 3. Source-to-Bronze Mapping

The nine original Olist CSV files are loaded into the Bronze schema.

| Source CSV file | Bronze destination table |
|---|---|
| `olist_customers_dataset.csv` | `bronze.customers` |
| `olist_geolocation_dataset.csv` | `bronze.geolocation` |
| `olist_order_items_dataset.csv` | `bronze.order_items` |
| `olist_order_payments_dataset.csv` | `bronze.order_payments` |
| `olist_order_reviews_dataset.csv` | `bronze.order_reviews` |
| `olist_orders_dataset.csv` | `bronze.orders` |
| `olist_products_dataset.csv` | `bronze.products` |
| `olist_sellers_dataset.csv` | `bronze.sellers` |
| `product_category_name_translation.csv` | `bronze.product_category_name_translation` |

## 4. Bronze Layer

### 4.1 Purpose

The Bronze layer is the raw data ingestion layer.

Its purpose is to preserve source values before cleaning and transformation.

**SSIS package:** `01_bronze_load.dtsx`

### 4.2 Table Structure

Source columns are stored as `NVARCHAR` to preserve incoming values.

Each Bronze table includes the following metadata columns:

| Column | Data type | Purpose |
|---|---|---|
| `dwh_load_ts` | DATETIME2 | Records the data load timestamp. |
| `dwh_source_file` | NVARCHAR(260) | Identifies the source CSV file. |
| `dwh_batch_id` | INT | Identifies the ingestion batch. |

### 4.3 SSIS Data Flow

The Bronze ingestion process follows these steps:

1. Execute SQL Task — truncates existing Bronze tables before a full reload.
2. Flat File Source — reads the source CSV file.
3. Derived Column — adds ingestion metadata.
4. OLE DB Destination — inserts records into the corresponding Bronze table.

Separate Data Flow Tasks handle the nine source files.

### 4.4 Source File Configuration

The Flat File Connection Managers use:

- Code page: `65001` (UTF-8)
- Text qualifier: double quotation mark (`"`)
- Column delimiter: comma
- Header row: enabled

UTF-8 supports special characters found in the source data, including Portuguese characters.

### 4.5 Bronze Load Audit

The table `etl.load_log` records:

- Batch ID
- SSIS package name
- Source file
- Target table
- Number of rows written
- Load status
- Load start and end timestamps
- Error messages

The initial Bronze load was recorded retrospectively after successful ingestion. Subsequent master package executions record the layer load results against their batch IDs.

### 4.6 Bronze Validation

Validation included:

- Checking that all nine Bronze tables contained loaded records.
- Comparing source file record counts against Bronze table counts.
- Checking ingestion metadata.
- Confirming successful source-to-target load audit records.

## 5. Silver Layer

### 5.1 Purpose

The Silver layer contains cleaned and standardised data derived from Bronze.

**SSIS package:** `02_silver_transform.dtsx`

Transformations include:

- Converting raw text values into appropriate SQL data types.
- Trimming and standardising text values.
- Handling missing values.
- Removing duplicate review records.
- Aggregating geolocation records by ZIP-code prefix.
- Correcting product column naming issues.
- Translating product categories into English.
- Logging relevant data quality issues.

### 5.2 Bronze-to-Silver Mapping

| Bronze source | Silver destination | Main transformation |
|---|---|---|
| `bronze.customers` | `silver.customers` | Standardises customer fields and preserves both customer identifiers. |
| `bronze.geolocation` | `silver.geolocation` | Aggregates multiple records into one record per ZIP-code prefix. |
| `bronze.order_items` | `silver.order_items` | Converts item identifiers and monetary fields into appropriate data types. |
| `bronze.order_payments` | `silver.order_payments` | Standardises payment types and converts payment measures. |
| `bronze.order_reviews` | `silver.order_reviews` | Handles duplicate review IDs and retains the selected latest record. |
| `bronze.orders` | `silver.orders` | Converts order timestamps and standardises order information. |
| `bronze.products` | `silver.products` | Corrects column naming and standardises product attributes. |
| `bronze.sellers` | `silver.sellers` | Standardises seller identifiers and location information. |
| `bronze.product_category_name_translation` | `silver.category_translation` | Standardises category translations and includes two additional mappings. |

### 5.3 Silver Validation Results

| Silver table | Loaded rows |
|---|---:|
| `silver.customers` | 99,441 |
| `silver.geolocation` | 19,015 |
| `silver.order_items` | 112,650 |
| `silver.order_payments` | 103,886 |
| `silver.order_reviews` | 98,410 |
| `silver.orders` | 99,441 |
| `silver.products` | 32,951 |
| `silver.sellers` | 3,095 |
| `silver.category_translation` | 73 |

### 5.4 Important Data Quality Decisions

**Customer identifiers**

`customer_id` identifies the customer record associated with an order, while `customer_unique_id` identifies the customer across multiple orders.

The Silver customer table contains 99,441 records and 96,096 distinct customer identifiers based on `customer_unique_id`.

**Geolocation**

The source contains multiple records for the same ZIP-code prefix. Silver aggregates these into 19,015 ZIP-code prefix records.

**Reviews**

Duplicate review IDs are handled so that Silver contains 98,410 unique review records.

**Products**

Some product attributes are missing in the source. Affected product records are retained with NULL attributes where appropriate, and data quality issues are recorded.

## 6. Gold Layer

### 6.1 Purpose

The Gold layer organises the cleaned Silver data into a star schema for business reporting and analytical queries.

It contains seven dimension tables and three fact tables.

### 6.2 Dimension Tables

| Gold dimension | Main Silver source | Purpose |
|---|---|---|
| `gold.dim_customer` | `silver.customers`, `silver.geolocation` | Customer identifiers, location and historical customer versions. |
| `gold.dim_product` | `silver.products`, `silver.category_translation` | Product information and translated categories. |
| `gold.dim_seller` | `silver.sellers`, `silver.geolocation` | Seller information and location. |
| `gold.dim_geography` | `silver.geolocation` | Geographic information by ZIP-code prefix. |
| `gold.dim_date` | Dates derived from Silver order and review timestamps | Calendar attributes for analytical reporting. |
| `gold.dim_order_status` | `silver.orders` | Standardised order statuses. |
| `gold.dim_payment_type` | `silver.order_payments` | Standardised payment types. |

All seven dimensions include an Unknown member with surrogate key `-1`.

The customer dimension uses SCD Type 2 to preserve historical versions. Customer version dates are derived using order purchase timestamps because the source does not provide dedicated customer change timestamps.

### 6.3 Fact Tables

| Gold fact | Main Silver sources | Grain |
|---|---|---|
| `gold.fact_sales` | `silver.order_items`, `silver.orders`, `silver.customers`, `silver.products`, `silver.sellers` | One row per order item. |
| `gold.fact_payments` | `silver.order_payments`, `silver.orders`, `silver.customers` | One row per payment line per order. |
| `gold.fact_reviews` | `silver.order_reviews`, `silver.orders`, `silver.customers` | One row per review. |

The fact tables reference the relevant Gold dimensions through surrogate keys.

### 6.4 Fact Table Measures

| Fact table | Measures |
|---|---|
| `gold.fact_sales` | Item price, freight value, total item value and delivery measures. |
| `gold.fact_payments` | Payment value and payment installments. |
| `gold.fact_reviews` | Review score. |

The payment fact uses the order purchase timestamp for its date key because a dedicated payment timestamp is unavailable in the source.

## 7. Gold Data Consumption

The Gold layer is designed to support business analysis through SQL queries and reporting tools.

The project includes eight analytical SQL queries covering:

1. Monthly revenue and order trends.
2. Top product categories by revenue.
3. Seller revenue and average review scores.
4. Late-delivery percentage by customer state.
5. Slowest seller-state to customer-state delivery routes.
6. Payment type revenue mix.
7. Repeat customer rate.
8. Review scores by late and on-time delivery.

The analytical queries use Gold tables rather than querying the raw Bronze layer.

## 8. ETL Audit Lineage

The ETL schema provides traceability across pipeline execution.

| Audit table | Purpose |
|---|---|
| `etl.batch_log` | Tracks master batch execution, status, start time, end time and error details. |
| `etl.load_log` | Tracks individual table loads, row counts and load status. |
| `etl.error_rows` | Stores data quality and transformation error details. |

### 8.1 Master Package Execution

The master package is:

`00_master.dtsx`

It coordinates the successful execution sequence:

1. Start Master Batch.
2. Execute `01_bronze_load.dtsx`.
3. Execute `02_silver_transform.dtsx`.
4. Execute `03_gold_dimensions.dtsx`.
5. Execute `04_gold_facts.dtsx`.
6. End Master Batch.

The generated batch ID is passed to the child packages so that their audit records can be associated with the master execution.

### 8.2 Verified Execution

A successful end-to-end master package execution was recorded with:

| Audit detail | Result |
|---|---|
| Batch ID | 4 |
| Batch status | SUCCESS |
| Table-level audit records | 28 |
| Bronze audit records | 9 |
| Silver audit records | 9 |
| Gold dimension audit records | 7 |
| Gold fact audit records | 3 |

The 28 successful table-level audit records are associated with batch ID 4.

### 8.3 Failure Handling

The design includes a failure-handling path intended to mark a batch as FAILED and record error details.

This behaviour must be validated through a deliberate failure test before it can be described as fully verified.

## 9. Key Data Lineage Decisions

| Area | Decision |
|---|---|
| Database | One database, `olist_dwh`, containing four schemas. |
| Bronze loading | Full reload of raw source tables. |
| Silver processing | Clean, standardise and deduplicate source records. |
| Customer business key | Use `customer_unique_id` to identify customers across orders. |
| Customer history | Use SCD Type 2 with order purchase timestamps as the available version-date basis. |
| Geography | Aggregate geolocation data by ZIP-code prefix. |
| Gold modelling | Use seven dimensions and three fact tables. |
| Unknown values | Use surrogate key `-1` for Unknown dimension members. |
| Payment date | Use the order purchase timestamp as the payment date reference. |
| Audit | Associate table-level load results with master batch IDs. |

## 10. Phase Outcome

The Olist data warehouse implements an end-to-end pipeline from nine original CSV source files through Bronze ingestion, Silver transformation and Gold dimensional modelling.

The master SSIS package successfully orchestrates all four child package stages, and the latest recorded successful execution includes 28 table-level audit records associated with batch ID 4.

The Gold layer provides a structured foundation for the eight analytical SQL queries included in the project.

Formal re-run acceptance testing and deliberate failure-path validation remain separate verification activities.
