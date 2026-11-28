# Olist E-Commerce Data Warehouse

## Project Overview

This project builds an end-to-end data warehouse for the Brazilian Olist e-commerce dataset using Microsoft SQL Server, SQL Server Integration Services (SSIS), and T-SQL.

The objective is to transform raw e-commerce CSV files into clean, structured, and analytics-ready data using a Medallion Architecture:

- **Bronze:** Stores raw source data with load metadata.
- **Silver:** Cleans, standardises, and transforms the raw data.
- **Gold:** Organises the transformed data into a dimensional model for business reporting and analysis.

The pipeline is orchestrated through a master SSIS package that executes the Bronze, Silver, and Gold loading processes sequentially.

## Technology Stack

| Technology | Purpose |
|---|---|
| Microsoft SQL Server | Data warehouse database |
| SQL Server Management Studio (SSMS) | Database development and validation |
| SQL Server Integration Services (SSIS) | ETL and pipeline orchestration |
| T-SQL | Database objects, transformations, and analytics |
| Visual Studio | SSIS package development |
| Git and GitHub | Version control and project documentation |
| draw.io | Architecture and process diagrams |

## Project Architecture

The warehouse follows a three-layer Medallion Architecture:

```mermaid
flowchart TD
    A[Olist CSV Source Files] --> B[Bronze Layer]
    B --> C[Silver Layer]
    C --> D[Gold Layer]
    D --> E[Business Analytics]

    F[SSIS Master Package] -. Orchestrates .-> B
    F -. Orchestrates .-> C
    F -. Orchestrates .-> D

    G[ETL Audit Tables] --- F
```

## Database Structure

The project uses one SQL Server database:

`olist_dwh`

It contains four schemas:

| Schema | Responsibility |
|---|---|
| `bronze` | Raw source data |
| `silver` | Cleaned and standardised data |
| `gold` | Dimensional model and fact tables |
| `etl` | Batch execution and load auditing |

## Gold Layer — Dimensional Model

The Gold layer contains a star schema designed to support business reporting and analytical queries.

It consists of **7 dimension tables** and **3 fact tables**.

### Dimension Tables

| Dimension | Purpose |
|---|---|
| `gold.dim_customer` | Customer information and historical customer versions |
| `gold.dim_product` | Product details and product categories |
| `gold.dim_seller` | Seller information |
| `gold.dim_geography` | Geographic information based on ZIP code prefixes |
| `gold.dim_date` | Calendar attributes for date-based analysis |
| `gold.dim_order_status` | Order status descriptions |
| `gold.dim_payment_type` | Payment method descriptions |

### Fact Tables and Grain

Grain → the level of detail represented by one row in a fact table.

| Fact Table | Grain |
|---|---|
| `gold.fact_sales` | One row per order item |
| `gold.fact_payments` | One row per payment line (`order_id` and `payment_sequential`) |
| `gold.fact_reviews` | One row per review |

Keeping sales and payments in separate fact tables prevents payment records from multiplying sales values when an order contains multiple items and payments.

### Star Schema Relationships

```mermaid
flowchart TD
    CUSTOMER[dim_customer] --> SALES[fact_sales]
    PRODUCT[dim_product] --> SALES
    SELLER[dim_seller] --> SALES
    GEOGRAPHY[dim_geography] --> SELLER
    DATE[dim_date] --> SALES
    STATUS[dim_order_status] --> SALES

    CUSTOMER --> PAYMENTS[fact_payments]
    DATE --> PAYMENTS
    PAYMENT_TYPE[dim_payment_type] --> PAYMENTS

    CUSTOMER --> REVIEWS[fact_reviews]
    DATE --> REVIEWS
```

### Key Design Decisions

- **Surrogate keys:** Dimension tables use warehouse-generated keys to identify dimension records.
- **Unknown records:** Each dimension contains an Unknown record with a surrogate key of `-1`. This allows fact records to retain referential integrity when a matching dimension record is unavailable.
- **Customer history:** `gold.dim_customer` uses Slowly Changing Dimension Type 2 (SCD Type 2) to retain historical customer versions.
- **Customer business key:** `customer_unique_id` identifies the customer across multiple orders, while `customer_id` identifies the customer record associated with an order.
- **Fact separation:** Sales, payments, and reviews are stored separately because they have different levels of detail.

**SCD Type 2 implementation note:** The current customer dimension supports historical versions in the initial load. Its existing load process is not yet a complete incremental SCD Type 2 update process for future source changes.

## SSIS ETL Orchestration

The ETL pipeline is orchestrated through the master SSIS package:

`ssis/olist_dwh/00_master.dtsx`

The master package executes the child packages in sequence:

| Package | Responsibility |
|---|---|
| `00_master.dtsx` | Controls the complete warehouse loading process |
| `01_bronze_load.dtsx` | Loads the nine source CSV files into Bronze |
| `02_silver_transform.dtsx` | Cleans and transforms Bronze data into Silver |
| `03_gold_dimensions.dtsx` | Loads the seven Gold dimension tables |
| `04_gold_facts.dtsx` | Loads the three Gold fact tables |

### Execution Flow

```mermaid
flowchart TD
    A[Start Master Batch] --> B[01 Bronze Load]
    B --> C[02 Silver Transform]
    C --> D[03 Gold Dimensions]
    D --> E[04 Gold Facts]
    E --> F[End Master Batch]
    F --> G[Batch Status: SUCCESS]

    B -. Failure .-> H[Batch Status: FAILED]
    C -. Failure .-> H
    D -. Failure .-> H
    E -. Failure .-> H
```

The master package passes a batch ID to its child packages so that their audit records can be associated with the same warehouse execution.

### ETL Audit Logging

The `etl` schema contains three audit tables:

| Table | Purpose |
|---|---|
| `etl.batch_log` | Records each master package execution, its status, start time, end time, and error message |
| `etl.load_log` | Records table-level load results, including batch ID, target table, rows written, and load status |
| `etl.error_rows` | Stores records identified as having data-quality or conversion errors |

### Execution Validation

The master package has completed a successful end-to-end execution.

The verified execution for `batch_id = 4` recorded:

- 9 Bronze table loads.
- 9 Silver table loads.
- 7 Gold dimension loads.
- 3 Gold fact loads.
- 28 table-level audit records with `SUCCESS` status.

The successful execution demonstrates that the master package can orchestrate the complete Bronze-to-Gold pipeline.

**Testing note:** A formal repeated-run acceptance test and a controlled failure-path test are still separate validation activities.

## Data Quality and Regression Testing

The project includes a SQL-based data quality test suite:

`tests/data_quality_checks.sql`

The suite contains **10 validation tests** covering:

1. Bronze row counts against the source CSV baselines.
2. Duplicate review IDs in Silver.
3. Duplicate geolocation ZIP code prefixes in Silver.
4. Missing business keys in Gold dimensions.
5. Duplicate surrogate keys across Gold dimensions.
6. Orphan foreign keys in Gold fact tables.
7. Sales revenue reconciliation between Silver and Gold.
8. Payment value reconciliation between Silver and Gold.
9. Customer SCD Type 2 current-record validation.
10. Negative product prices and freight values in Silver.

All 10 tests have been executed successfully, returning zero discrepancy rows.

## Business Analytics

The project includes eight analytical SQL queries in:

`sql/06_analytics_queries.sql`

All analytical queries use the Gold layer.

| Query | Business Question |
|---|---|
| Q1 | How do monthly revenue and order volumes change over time? |
| Q2 | Which product categories generate the highest revenue? |
| Q3 | Which sellers generate the highest revenue, and what are their average review scores? |
| Q4 | Which customer states experience the highest late-delivery rates? |
| Q5 | Which seller-to-customer state routes have the longest average delivery times? |
| Q6 | What is the revenue contribution of each payment type? |
| Q7 | What percentage of customers place repeat orders? |
| Q8 | How do customer review scores compare between late and on-time deliveries? |

### Selected Business Findings

- **Revenue:** November 2017 recorded the highest monthly revenue in 2017, at R$1,010,271.37.
- **Product categories:** Health and beauty was the highest-revenue category, generating R$1,258,681.34.
- **Payment methods:** Credit cards accounted for approximately 78.34% of recorded payment value.
- **Delivery performance:** Alagoas (AL) had the highest late-delivery percentage among customer states in the analysis.
- **Customer retention:** The repeat-customer rate was approximately 3.05% among customers represented in the sales fact table.
- **Customer experience:** Average review scores were 4.30 for on-time deliveries and 2.57 for late deliveries.

These findings describe patterns in the dataset. They should not be interpreted as proof that one factor directly caused another.

## Repository Structure

```text
olist_dwh_2026/
│
├── docs/
│   ├── architecture.drawio
│   ├── architecture.png
│   ├── star_schema.drawio
│   ├── star_schema.png
│   ├── ssis_flow.drawio
│   ├── ssis_flow.png
│   ├── data_dictionary.md
│   └── data_lineage.md
│
├── sql/
│   ├── 00_create_database.sql
│   ├── 01_create_schemas.sql
│   ├── 02_bronze_ddl.sql
│   ├── 03_silver_ddl.sql
│   ├── 04_gold_ddl.sql
│   ├── 05_etl_audit_ddl.sql
│   ├── 06_analytics_queries.sql
│   ├── 06_bronze_validation.sql
│   ├── 07_etl_error_rows_ddl.sql
│   ├── 08_load_fact_sales.sql
│   ├── 09_load_fact_payments.sql
│   └── 10_load_fact_reviews.sql
│
├── ssis/
│   ├── .gitignore
│   └── olist_dwh/
│       ├── 00_master.dtsx
│       ├── 01_bronze_load.dtsx
│       ├── 02_silver_transform.dtsx
│       ├── 03_gold_dimensions.dtsx
│       ├── 04_gold_facts.dtsx
│       ├── ssis_olist_dwh.dtproj
│       ├── Project.params
│       └── Connection Manager files
│
├── tests/
│   └── data_quality_checks.sql
│
├── .gitignore
└── README.md
```

## Project Documentation

The `docs/` directory contains the supporting project documentation:

| Document | Description |
|---|---|
| `data_dictionary.md` | Describes the Bronze, Silver, Gold, and ETL audit tables |
| `data_lineage.md` | Documents how source data moves through the warehouse |
| Architecture diagram | Shows the high-level warehouse architecture |
| Star schema diagram | Shows Gold dimensions, facts, and relationships |
| SSIS flow diagram | Shows the master package execution sequence |

The `.drawio` files are editable diagram source files, while the `.png` files provide image previews.
## How to Run the Project

### Prerequisites

The following software is required:

- Microsoft SQL Server.
- SQL Server Management Studio (SSMS).
- Visual Studio with the SQL Server Integration Services Projects extension.
- Git.

### Step 1 — Clone the Repository

Open Git Bash and run:

```bash
git clone https://github.com/resegonash10/olist_dwh_2026.git
cd olist_dwh_2026
```

### Step 2 — Prepare the Source Data

Download the Olist Brazilian E-Commerce dataset and place the nine CSV files in the project's `data/` directory.

The raw CSV files are excluded from GitHub through `.gitignore` because they are source data files.

### Step 3 — Create the Database

Open SQL Server Management Studio and execute the SQL scripts in the following order:

1. `sql/00_create_database.sql`
2. `sql/01_create_schemas.sql`
3. `sql/02_bronze_ddl.sql`
4. `sql/03_silver_ddl.sql`
5. `sql/04_gold_ddl.sql`
6. `sql/05_etl_audit_ddl.sql`

These scripts create the database, schemas, warehouse tables, and ETL audit objects.

### Step 4 — Configure and Run SSIS

1. Open the SSIS project in Visual Studio.
2. Confirm that the connection managers point to the correct SQL Server instance and database.
3. Confirm that the source CSV connection paths point to the local `data/` directory.
4. Set `00_master.dtsx` as the startup package.
5. Execute the master package.

The master package runs the Bronze, Silver, and Gold loading processes in sequence.

### Step 5 — Validate the Warehouse

Open `tests/data_quality_checks.sql` in SSMS and execute the test suite.

Review the results to confirm that all 10 data quality checks return zero discrepancy rows.

### Step 6 — Run the Analytics Queries

Execute `sql/06_analytics_queries.sql` in SSMS to answer the eight business questions using the Gold layer.

## Challenges and Lessons Learned

Building the warehouse involved several data-quality and modelling challenges.

### Data Quality Challenges

- **Customer identifiers:** The source contains both `customer_id` and `customer_unique_id`. The latter was used as the customer business key because one customer can be associated with multiple order-specific customer records.
- **Geolocation duplicates:** Multiple geolocation records can exist for the same ZIP code prefix. These were aggregated to create one Silver record per ZIP prefix.
- **Review duplicates:** Duplicate review IDs required a deduplication rule to retain the selected review record.
- **Product data:** Missing product attributes and invalid numeric values required validation and error logging.
- **Text encoding:** UTF-8 encoding was used to preserve Portuguese characters in source data.
- **Incomplete deliveries:** Orders without delivery timestamps were retained, with unavailable delivery measures left NULL.

### Modelling Lessons

- Fact table grain must be defined before designing relationships.
- Sales and payments should be modelled separately to prevent incorrect aggregation caused by one-to-many joins.
- Surrogate keys provide consistent warehouse relationships.
- Unknown dimension records help preserve fact-table referential integrity.
- SCD Type 2 allows historical customer versions to be represented in the dimensional model.

### ETL and Orchestration Lessons

- SSIS precedence constraints control the order in which package tasks execute.
- Passing a batch ID between packages connects individual table loads to one master execution.
- Audit tables provide visibility into execution status and the number of rows loaded.
- Data quality tests help identify problems before analytical results are trusted.

### Current Implementation Limitations

- The customer SCD Type 2 process supports historical versions in the initial load but is not yet a complete incremental change-detection and update process.
- Payment records do not contain a separate payment timestamp in the source model used here. The order purchase timestamp is used for payment date analysis.

- Formal repeated-run acceptance testing and controlled failure-path testing remain to be completed.

## Project Status

The project has successfully completed an end-to-end Bronze, Silver, and Gold pipeline execution.

The following have been verified:

- All nine Bronze source tables loaded.
- All nine Silver tables transformed.
- Seven Gold dimensions and three Gold fact tables loaded.
- Twenty-eight successful table-level audit records recorded for batch 4.
- All 10 required data quality tests passed.

The remaining validation activities are:

- Execute the master package twice consecutively and confirm that the warehouse row counts remain stable.
- Verify that both executions are recorded correctly in `etl.batch_log`.
- Perform a controlled failure test and verify failure logging.