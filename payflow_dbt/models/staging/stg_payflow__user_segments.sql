-- K-means output. Cluster numbers come out arbitrary, so each one is
-- mapped to a name based on its behaviour profile (recency, frequency,
-- spend, churn rate).

with source as (
    select * from {{ source('raw_ml', 'user_segments') }}
)
select
    user_id,
    cluster,
    case cluster
        when 0 then 'Power Users'
        when 1 then 'Cooling-Off Veterans'
        when 2 then 'Core Regulars'
        when 3 then 'Disengaged/At-Risk'
    end as segment_name,
    recency_days,
    frequency_txn_count,
    monetary_total,
    monetary_avg,
    tenure_days,
    failure_rate,
    session_count,
    completed_session_rate,
    avg_session_duration
from source
where user_id is not null
