
/*==============================================================
  Project: Olist E-Commerce Data Warehouse
  Script: 05_etl_audit_ddl.sql
  Purpose: Create ETL batch, load and error audit tables
  Database: olist_dwh
  Schema: etl
==============================================================*/

USE olist_dwh;
GO

/*==============================================================
  1. BATCH LOG
  Purpose: Tracks each complete ETL package execution
==============================================================*/

IF OBJECT_ID('etl.batch_log', 'U') IS NULL
BEGIN
    CREATE TABLE etl.batch_log
    (
        batch_id INT IDENTITY(1,1) PRIMARY KEY,

        package_name NVARCHAR(200) NOT NULL,

        batch_status NVARCHAR(30) NOT NULL
            CONSTRAINT DF_batch_log_batch_status
            DEFAULT 'RUNNING',

        batch_start_ts DATETIME2 NOT NULL
            CONSTRAINT DF_batch_log_start_ts
            DEFAULT SYSDATETIME(),

        batch_end_ts DATETIME2 NULL,

        error_message NVARCHAR(MAX) NULL
    );
END;
GO

/*==============================================================
  2. LOAD LOG
  Purpose: Tracks individual source-to-target data loads
==============================================================*/

IF OBJECT_ID('etl.load_log', 'U') IS NULL
BEGIN
    CREATE TABLE etl.load_log
    (
        load_log_id INT IDENTITY(1,1) PRIMARY KEY,

        batch_id INT NOT NULL,

        package_name NVARCHAR(200) NOT NULL,

        source_file NVARCHAR(260) NOT NULL,

        target_table NVARCHAR(200) NOT NULL,

        rows_written BIGINT NOT NULL
            CONSTRAINT DF_load_log_rows_written
            DEFAULT 0,

        load_status NVARCHAR(30) NOT NULL,

        load_start_ts DATETIME2 NULL,

        load_end_ts DATETIME2 NOT NULL
            CONSTRAINT DF_load_log_load_end_ts
            DEFAULT SYSDATETIME(),

        error_message NVARCHAR(MAX) NULL
    );
END;
GO

/*==============================================================
  3. ERROR ROWS
  Purpose: Stores rejected or flagged source records
==============================================================*/

IF OBJECT_ID('etl.error_rows', 'U') IS NULL
BEGIN
    CREATE TABLE etl.error_rows
    (
        error_id BIGINT IDENTITY(1,1) PRIMARY KEY,

        batch_id INT NULL,

        package_name NVARCHAR(200) NULL,

        source_table NVARCHAR(200) NOT NULL,

        source_file NVARCHAR(260) NULL,

        record_key NVARCHAR(260) NULL,

        error_column NVARCHAR(200) NULL,

        error_reason NVARCHAR(1000) NOT NULL,

        error_type NVARCHAR(100) NULL,

        raw_record NVARCHAR(MAX) NULL,

        error_ts DATETIME2 NOT NULL
            CONSTRAINT DF_error_rows_error_ts
            DEFAULT SYSDATETIME()
    );
END;
GO

/*==============================================================
  4. COMPLETION MESSAGE
==============================================================*/

PRINT 'ETL audit table creation checks completed.';
PRINT 'Tables: etl.batch_log, etl.load_log, etl.error_rows';
GO
