/*==============================================================
  Project: Olist E-Commerce Data Warehouse
  Script: 07_etl_error_rows_ddl.sql
  Purpose: Create ETL error handling table
  Schema: etl
==============================================================*/

USE olist_dwh;
GO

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

PRINT 'ETL error handling table creation check completed.';
GO