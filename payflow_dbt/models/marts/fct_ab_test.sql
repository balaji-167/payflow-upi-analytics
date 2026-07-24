-- A/B experiment summary: completion rate per variant and the lift of
-- the 3-step checkout over the 5-step control. Significance testing
-- lives in the Excel workbook, not here.

with ab as (
    select * from {{ ref('stg_payflow__ab_experiment') }}
),
summary as (
    select
        variant,
        variant_label,
        checkout_steps,
        count(*)                                                as total_users,
        count(case when completed_transaction then 1 end)      as completed_users,
        round(100.0 *
            count(case when completed_transaction then 1 end)
            / nullif(count(*), 0), 2)                          as completion_rate_pct,
        round(avg(
            case when completed_transaction
            then completion_time_seconds end), 2)              as avg_completion_secs,
        round(avg(
            case when not completed_transaction
            then completion_time_seconds end), 2)              as avg_abandon_secs
    from ab
    group by variant, variant_label, checkout_steps
)
select
    variant,
    variant_label,
    checkout_steps,
    total_users,
    completed_users,
    completion_rate_pct,
    avg_completion_secs,
    completion_rate_pct - first_value(completion_rate_pct)
        over (order by checkout_steps desc)                    as lift_vs_control_pct
from summary
order by checkout_steps desc
