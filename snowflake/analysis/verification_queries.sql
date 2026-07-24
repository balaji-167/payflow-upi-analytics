-- ============================================================
-- PayFlow — Verification & sanity-check queries
-- These are not dbt models — they're the ad-hoc SELECT statements
-- run throughout the build to confirm data loaded correctly, catch
-- bugs, and verify the numbers behind each dashboard page before
-- trusting them. Organised here by what they check.
-- ============================================================


-- ---------------------------------------------------------------
-- 1. ROW COUNTS — confirm every raw table loaded fully
-- ---------------------------------------------------------------
SELECT 'users' AS table_name, COUNT(*) AS row_count FROM PAYFLOW.RAW.USERS
UNION ALL
SELECT 'ab_experiment',  COUNT(*) FROM PAYFLOW.RAW.AB_EXPERIMENT
UNION ALL
SELECT 'transactions',   COUNT(*) FROM PAYFLOW.RAW.TRANSACTIONS
UNION ALL
SELECT 'sessions',       COUNT(*) FROM PAYFLOW.RAW.SESSIONS;
-- Expect: users 50,000 | ab_experiment 20,000 | transactions 2,000,000 | sessions 500,000


-- ---------------------------------------------------------------
-- 2. LOAD HISTORY — trace a COPY INTO if a row count looks wrong
-- ---------------------------------------------------------------
SELECT *
FROM TABLE(PAYFLOW.INFORMATION_SCHEMA.COPY_HISTORY(
    TABLE_NAME => 'PAYFLOW.RAW.TRANSACTIONS',
    START_TIME => DATEADD(HOUR, -6, CURRENT_TIMESTAMP())
))
ORDER BY LAST_LOAD_TIME DESC;

-- Confirm files actually landed on the stage before blaming COPY INTO
LIST @PAYFLOW.RAW.PAYFLOW_STAGE;


-- ---------------------------------------------------------------
-- 3. SPOT-CHECK LOADED DATA — not just counts, actual values
-- ---------------------------------------------------------------
SELECT * FROM PAYFLOW.RAW.USERS LIMIT 5;
SELECT * FROM PAYFLOW.RAW.AB_EXPERIMENT LIMIT 5;

SELECT
    variant, checkout_steps, COUNT(*) AS n,
    AVG(CASE WHEN completed_transaction THEN 1.0 ELSE 0 END) AS completion_rate
FROM PAYFLOW.RAW.AB_EXPERIMENT
GROUP BY variant, checkout_steps;
-- Expect roughly: Control/5-step ~82% completion, Treatment/3-step ~88% completion


-- ---------------------------------------------------------------
-- 4. CALIBRATION CHECK — do the raw numbers match the real NPCI targets?
-- ---------------------------------------------------------------
SELECT
    ROUND(AVG(amount), 2) AS avg_ticket_size,                                              -- target: ~1293
    ROUND(100.0 * SUM(CASE WHEN amount < 500 THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_under_500,  -- target: ~86%
    ROUND(100.0 * SUM(CASE WHEN status = 'SUCCESS' THEN 1 ELSE 0 END) / COUNT(*), 2) AS success_rate_pct -- target: ~99.2%
FROM PAYFLOW.RAW.TRANSACTIONS;


-- ---------------------------------------------------------------
-- 5. FUNNEL SANITY CHECK — this is what caught the upside-down funnel bug
-- ---------------------------------------------------------------
SELECT
    funnel_stage_reached, COUNT(*) AS n,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_sessions
FROM PAYFLOW.RAW.SESSIONS
GROUP BY funnel_stage_reached
ORDER BY n DESC;
-- If Transaction_Completed's count exceeds App_Opened's, the funnel
-- model is counting drop-off buckets instead of cumulative reach —
-- see fct_funnel.sql for the corrected reverse-window-sum logic.


-- ---------------------------------------------------------------
-- 6. K-MEANS CLUSTER PROFILING — cluster numbers are arbitrary output;
--    this is how each cluster got its human-readable segment name
-- ---------------------------------------------------------------
SELECT
    cluster,
    COUNT(*)                              AS user_count,
    ROUND(AVG(recency_days), 1)           AS avg_recency_days,
    ROUND(AVG(frequency_txn_count), 1)    AS avg_txn_count,
    ROUND(AVG(monetary_total), 0)         AS avg_total_spend
FROM PAYFLOW.DBT_DEV_STAGING.STG_PAYFLOW__USER_SEGMENTS
GROUP BY cluster
ORDER BY cluster;

SELECT
    segment_name,
    COUNT(*)                                    AS user_count,
    ROUND(AVG(churn_probability), 3)            AS avg_churn_prob,
    ROUND(100.0 * SUM(CASE WHEN is_churned THEN 1 ELSE 0 END) / COUNT(*), 1) AS churn_rate_pct,
    ROUND(AVG(total_gmv), 0)                    AS avg_gmv
FROM PAYFLOW.DBT_DEV_MARTS.FCT_USER_METRICS
GROUP BY segment_name
ORDER BY churn_rate_pct DESC;


-- ---------------------------------------------------------------
-- 7. MARKET BENCHMARK SPOT-CHECKS
-- ---------------------------------------------------------------
SELECT * FROM PAYFLOW.DBT_DEV_MARTS.FCT_MARKET_BENCHMARK
ORDER BY real_volume_share_pct DESC
LIMIT 15;

-- The "Other" row is PayFlow-only (no real-world match) — expected,
-- from the full outer join in fct_market_benchmark.sql
SELECT * FROM PAYFLOW.DBT_DEV_MARTS.FCT_MARKET_BENCHMARK
WHERE state = 'Other';


-- ---------------------------------------------------------------
-- 8. FINAL PRE-DASHBOARD GO/NO-GO CHECK
--    Run this complete block once before connecting Power BI.
-- ---------------------------------------------------------------

-- 8a. All mart tables exist with expected row counts
SELECT 'fct_transactions'       AS model, COUNT(*) AS row_count FROM PAYFLOW.DBT_DEV_MARTS.FCT_TRANSACTIONS
UNION ALL
SELECT 'fct_user_metrics',      COUNT(*) FROM PAYFLOW.DBT_DEV_MARTS.FCT_USER_METRICS
UNION ALL
SELECT 'fct_funnel',            COUNT(*) FROM PAYFLOW.DBT_DEV_MARTS.FCT_FUNNEL
UNION ALL
SELECT 'fct_ab_test',           COUNT(*) FROM PAYFLOW.DBT_DEV_MARTS.FCT_AB_TEST
UNION ALL
SELECT 'fct_market_benchmark',  COUNT(*) FROM PAYFLOW.DBT_DEV_MARTS.FCT_MARKET_BENCHMARK;
-- Expect: 2,000,000 | 50,000 | 5 | 2 | ~34 (33 states + "Other")

-- 8b. No unexpected nulls in join keys (would silently break Power BI relationships)
SELECT
    (SELECT COUNT(*) FROM PAYFLOW.DBT_DEV_MARTS.FCT_TRANSACTIONS WHERE user_id IS NULL) AS null_user_id_in_txns,
    (SELECT COUNT(*) FROM PAYFLOW.DBT_DEV_MARTS.FCT_USER_METRICS WHERE user_id IS NULL) AS null_user_id_in_users,
    (SELECT COUNT(DISTINCT user_id) FROM PAYFLOW.DBT_DEV_MARTS.FCT_USER_METRICS)        AS distinct_users;
-- Expect: 0, 0, 50,000

-- 8c. Calibration still holds against the real-world NPCI targets
SELECT
    ROUND(AVG(amount), 2) AS avg_ticket_size,
    ROUND(100.0 * SUM(CASE WHEN amount < 500 THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_under_500,
    ROUND(100.0 * SUM(CASE WHEN is_success THEN 1 ELSE 0 END) / COUNT(*), 2)   AS success_rate_pct
FROM PAYFLOW.DBT_DEV_MARTS.FCT_TRANSACTIONS;
-- Expect: ~1289, ~86.01, ~99.21

-- 8d. A/B test still shows the expected lift
SELECT variant_label, completion_rate_pct, lift_vs_control_pct
FROM PAYFLOW.DBT_DEV_MARTS.FCT_AB_TEST;
-- Expect: Standard ~82.07 (baseline), Simplified ~88.19 (+6.12 lift)

-- 8e. Warehouse auto-suspend is on (cost control while building in Power BI)
SHOW WAREHOUSES LIKE 'PAYFLOW_WH';
-- Check the auto_suspend column shows 60
