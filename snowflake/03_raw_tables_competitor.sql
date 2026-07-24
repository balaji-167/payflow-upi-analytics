-- PayFlow: real NPCI and PhonePe Pulse market data.
-- Kept in its own schema so the published market data never mixes with
-- the simulated app data in PAYFLOW.RAW.

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE PAYFLOW_WH;
USE DATABASE PAYFLOW;

CREATE SCHEMA IF NOT EXISTS PAYFLOW.RAW_COMPETITOR;
USE SCHEMA RAW_COMPETITOR;

CREATE OR REPLACE FILE FORMAT PAYFLOW.RAW_COMPETITOR.CSV_STANDARD
  TYPE = 'CSV'
  FIELD_DELIMITER = ','
  SKIP_HEADER = 1
  FIELD_OPTIONALLY_ENCLOSED_BY = '"'
  NULL_IF = ('', 'NULL', 'null')
  EMPTY_FIELD_AS_NULL = TRUE
  TRIM_SPACE = TRUE;

CREATE OR REPLACE STAGE PAYFLOW.RAW_COMPETITOR.COMPETITOR_STAGE
  FILE_FORMAT = PAYFLOW.RAW_COMPETITOR.CSV_STANDARD;

-- Monthly UPI volumes. volume_mn_raw loads as text because the source
-- has quoted thousands separators like "12,203.02". Cleaned in staging.
CREATE OR REPLACE TABLE NPCI_UPI_MONTHLY_STATS (
    month                     VARCHAR,
    volume_mn_raw             VARCHAR,
    avg_daily_volume_mn       FLOAT
);

-- Long-run UPI growth, 2016 to 2021.
CREATE OR REPLACE TABLE UPI_INDIA_HISTORICAL (
    month                     DATE,
    banks_live_on_upi         INTEGER,
    volume_mn_raw             VARCHAR,
    value_cr                  FLOAT
);

-- Smaller UPI apps. Context only, not used in any headline metric.
CREATE OR REPLACE TABLE NPCI_CHALLENGER_APPS (
    year                      INTEGER,
    month                     VARCHAR,
    month_num                 INTEGER,
    navi_vol_mn               FLOAT,
    cred_vol_mn               FLOAT,
    supermoney_vol_mn         FLOAT,
    bhim_vol_mn               FLOAT,
    note                      VARCHAR,
    source                    VARCHAR
);

-- Market share among the top 3 apps only. The denominator excludes
-- every other UPI app, which inflates each player's share. Kept for
-- comparison but not used as the source of truth. See the table below.
CREATE OR REPLACE TABLE NPCI_TOP3_MARKET_SHARE (
    year                          INTEGER,
    month                         VARCHAR,
    month_num                     INTEGER,
    phonepe_vol_mn                FLOAT,
    googlepay_vol_mn              FLOAT,
    paytm_vol_mn                  FLOAT,
    top3_total_vol_mn             FLOAT,
    phonepe_share_of_top3_pct     FLOAT,
    googlepay_share_of_top3_pct   FLOAT,
    paytm_share_of_top3_pct       FLOAT,
    source                        VARCHAR
);

-- True share of all UPI apps, including an "others" bucket, so the
-- percentages actually sum to 100. This is the source of truth used
-- in the dashboard and Excel workbook.
CREATE OR REPLACE TABLE NPCI_TOP3_MARKET_SHARE_VERIFIED (
    year                       INTEGER,
    month                      VARCHAR,
    phonepe_vol_mn             FLOAT,
    googlepay_vol_mn           FLOAT,
    paytm_vol_mn               FLOAT,
    total_all_apps_vol_mn      FLOAT,
    phonepe_true_share_pct     FLOAT,
    googlepay_true_share_pct   FLOAT,
    paytm_true_share_pct       FLOAT,
    others_true_share_pct      FLOAT,
    source                     VARCHAR
);

-- District-level real transaction data. This is the benchmark
-- PayFlow's synthetic state distribution is checked against.
-- Contains 3 exact duplicate rows, removed in staging.
CREATE OR REPLACE TABLE PHONEPE_PULSE_DISTRICT (
    state                  VARCHAR,
    district               VARCHAR,
    transaction_volume     INTEGER,
    transaction_amount     FLOAT
);
