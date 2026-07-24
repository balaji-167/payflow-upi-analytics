-- One row per user: signup attributes, aggregated transaction and
-- session behaviour, and both ML model outputs. This is the table the
-- Segments & Churn dashboard page and most of the Excel churn analysis
-- are built on.
with txn as (
    select * from {{ ref('stg_payflow__transactions') }}
),
sessions as (
    select * from {{ ref('stg_payflow__sessions') }}
),
users as (
    select * from {{ ref('stg_payflow__users') }}
),
churn as (
    select * from {{ ref('stg_payflow__churn_scores') }}
),
segments as (
    select * from {{ ref('stg_payflow__user_segments') }}
),
txn_metrics as (
    select
        user_id,
        count(*)                                                as total_txn_count,
        count(case when is_success then 1 end)                 as success_txn_count,
        count(case when not is_success then 1 end)             as failed_txn_count,
        round(sum(case when is_success then amount end), 2)    as total_gmv,
        count(case when txn_type = 'P2P' then 1 end)          as p2p_count,
        count(case when txn_type = 'P2M' then 1 end)          as p2m_count,
        min(txn_date)                                          as first_txn_date,
        max(txn_date)                                          as last_txn_date,
        datediff('day', max(txn_date), current_date())        as recency_days,
        round(
            count(case when not is_success then 1 end)
            / nullif(count(*), 0) * 100, 2
        )                                                      as failure_rate_pct
    from txn
    group by user_id
),
session_metrics as (
    select
        user_id,
        count(*)                                               as total_sessions,
        count(case when is_completed then 1 end)              as completed_sessions,
        round(
            count(case when is_completed then 1 end)
            / nullif(count(*), 0) * 100, 2
        )                                                      as session_completion_rate,
        round(avg(duration_seconds), 2)                       as avg_session_duration_secs
    from sessions
    group by user_id
)
-- Users who signed up but never transacted (5,706 of 50,000) come
-- through with null churn and segment values, since the models had no
-- behaviour to score. Excluded via a page filter in the dashboard and
-- disclosed there rather than silently dropped.
select
    u.user_id,
    u.signup_date,
    u.tenure_days,
    u.state,
    u.city_tier,
    u.age_band,
    u.gender,
    u.device_os,
    u.acquisition_channel,
    u.primary_bank,
    u.kyc_status,
    coalesce(t.total_txn_count, 0)        as total_txn_count,
    coalesce(t.success_txn_count, 0)      as success_txn_count,
    coalesce(t.failed_txn_count, 0)       as failed_txn_count,
    coalesce(t.total_gmv, 0)              as total_gmv,
    coalesce(t.p2p_count, 0)              as p2p_count,
    coalesce(t.p2m_count, 0)              as p2m_count,
    t.first_txn_date,
    t.last_txn_date,
    t.recency_days,
    t.failure_rate_pct,
    coalesce(s.total_sessions, 0)         as total_sessions,
    coalesce(s.completed_sessions, 0)     as completed_sessions,
    s.session_completion_rate,
    s.avg_session_duration_secs,
    c.is_churned,
    c.churn_probability,
    sg.cluster,
    sg.segment_name
from users u
left join txn_metrics t     on u.user_id = t.user_id
left join session_metrics s on u.user_id = s.user_id
left join churn c           on u.user_id = c.user_id
left join segments sg       on u.user_id = sg.user_id
