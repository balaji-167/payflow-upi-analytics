-- PayFlow: raw tables for the simulated app data.
-- Column names and types confirmed against the generated CSVs.

USE WAREHOUSE PAYFLOW_WH;
USE DATABASE PAYFLOW;
USE SCHEMA RAW;

CREATE OR REPLACE TABLE PAYFLOW.RAW.USERS (
    user_id               VARCHAR,
    signup_date           DATE,
    state                 VARCHAR,
    city                  VARCHAR,
    city_tier             VARCHAR,
    age_band              VARCHAR,
    gender                VARCHAR,
    device_os             VARCHAR,
    acquisition_channel   VARCHAR,
    primary_bank          VARCHAR,
    kyc_status            VARCHAR,
    activity_weight       FLOAT
);

CREATE OR REPLACE TABLE PAYFLOW.RAW.AB_EXPERIMENT (
    experiment_id           VARCHAR,
    user_id                 VARCHAR,
    variant                 VARCHAR,   -- Control or Treatment
    checkout_steps          INTEGER,   -- 5 for Control, 3 for Treatment
    assigned_date           DATE,
    device_os               VARCHAR,
    state                   VARCHAR,
    completed_transaction   BOOLEAN,
    completion_time_seconds FLOAT
);

-- One row per transaction attempt. failure_reason is only populated
-- when status = 'FAILED'.
CREATE OR REPLACE TABLE PAYFLOW.RAW.TRANSACTIONS (
    transaction_id      VARCHAR,
    user_id             VARCHAR,
    txn_datetime        TIMESTAMP_NTZ,
    txn_type            VARCHAR,   -- P2P or P2M
    merchant_category   VARCHAR,
    amount              FLOAT,
    status              VARCHAR,   -- SUCCESS or FAILED
    failure_reason      VARCHAR,
    payer_state         VARCHAR,
    device_os           VARCHAR
);

-- One row per app session. funnel_stage_reached records how far the
-- user got: App_Opened, Payee_Selected, Amount_Entered, PIN_Confirmed,
-- Transaction_Completed. linked_transaction_id is null if abandoned.
CREATE OR REPLACE TABLE PAYFLOW.RAW.SESSIONS (
    session_id              VARCHAR,
    user_id                 VARCHAR,
    session_start           TIMESTAMP_NTZ,
    session_end             TIMESTAMP_NTZ,
    duration_seconds        INTEGER,
    device_os               VARCHAR,
    app_version             VARCHAR,
    entry_point             VARCHAR,
    funnel_stage_reached    VARCHAR,
    session_outcome         VARCHAR,   -- Completed or Abandoned
    linked_transaction_id   VARCHAR
);
