-- PayFlow: tables holding the output of the two ML models, so their
-- predictions can be joined into the dbt marts alongside the raw data.
-- Models live in src/train_churn_model.py and src/kmeans_segmentation.py.

USE WAREHOUSE PAYFLOW_WH;
USE DATABASE PAYFLOW;
USE SCHEMA RAW;

CREATE OR REPLACE TABLE PAYFLOW.RAW.CHURN_SCORES (
    user_id             VARCHAR,
    churned             INTEGER,   -- actual label, used to validate the model
    churn_probability   FLOAT      -- predicted probability
);

CREATE OR REPLACE TABLE PAYFLOW.RAW.USER_SEGMENTS (
    user_id                 VARCHAR,
    cluster                 INTEGER,   -- raw K-means cluster number, 0-3
    recency_days            FLOAT,
    frequency_txn_count     FLOAT,
    monetary_total          FLOAT,
    monetary_avg            FLOAT,
    tenure_days             INTEGER,
    failure_rate            FLOAT,
    session_count           FLOAT,
    completed_session_rate  FLOAT,
    avg_session_duration    FLOAT,
    churned                 INTEGER
);
