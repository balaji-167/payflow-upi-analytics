-- PayFlow: Snowflake environment setup
-- Run this first. Creates the warehouse, database, RAW schema, the CSV
-- file format every load in this project uses, and the internal stage
-- that files are uploaded to before loading.

CREATE WAREHOUSE IF NOT EXISTS PAYFLOW_WH
  WAREHOUSE_SIZE = 'XSMALL'
  AUTO_SUSPEND = 60          -- suspends after 60s idle to keep cost near zero
  AUTO_RESUME = TRUE
  INITIALLY_SUSPENDED = TRUE;

CREATE DATABASE IF NOT EXISTS PAYFLOW;
CREATE SCHEMA IF NOT EXISTS PAYFLOW.RAW;

USE WAREHOUSE PAYFLOW_WH;
USE DATABASE PAYFLOW;
USE SCHEMA RAW;

CREATE OR REPLACE FILE FORMAT PAYFLOW.RAW.CSV_STANDARD
  TYPE = 'CSV'
  FIELD_DELIMITER = ','
  SKIP_HEADER = 1
  FIELD_OPTIONALLY_ENCLOSED_BY = '"'
  NULL_IF = ('', 'NULL', 'null')
  EMPTY_FIELD_AS_NULL = TRUE
  TRIM_SPACE = TRUE;

CREATE OR REPLACE STAGE PAYFLOW.RAW.PAYFLOW_STAGE
  FILE_FORMAT = PAYFLOW.RAW.CSV_STANDARD;
