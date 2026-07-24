-- Compares PayFlow's simulated state-by-state transaction share against
-- real PhonePe Pulse data aggregated to state level. This is the check
-- on whether the synthetic data is credible. The dashboard reports the
-- average absolute gap across states, which comes out around 0.13
-- percentage points.
--
-- The full outer join keeps states that appear on only one side, with
-- nulls on the other. The "Other" row is PayFlow-only.
with payflow_state as (
    select
        payer_state                                          as state,
        count(*)                                             as payflow_txn_count,
        round(100.0 * count(*) / sum(count(*)) over (), 2)   as payflow_volume_share_pct
    from {{ ref('fct_transactions') }}
    where is_success
    group by payer_state
),
real_state as (
    select
        state,
        sum(transaction_volume)                                     as real_txn_volume,
        round(100.0 * sum(transaction_volume)
            / sum(sum(transaction_volume)) over (), 2)              as real_volume_share_pct
    from {{ ref('stg_competitor__phonepe_pulse_district') }}
    group by state
)
select
    coalesce(p.state, r.state)              as state,
    p.payflow_txn_count,
    p.payflow_volume_share_pct,
    r.real_txn_volume,
    r.real_volume_share_pct,
    round(abs(coalesce(p.payflow_volume_share_pct, 0)
        - coalesce(r.real_volume_share_pct, 0)), 2)  as abs_diff_pct_pts
from payflow_state p
full outer join real_state r on p.state = r.state
order by r.real_volume_share_pct desc nulls last
