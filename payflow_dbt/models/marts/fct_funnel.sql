-- Session funnel: how many sessions reached each checkout stage.
--
-- The first version of this counted sessions that ENDED at each stage
-- rather than reached it, which made the funnel render upside down with
-- completions above app opens. The five buckets summing to exactly
-- 500,000 confirmed it. Fixed with a reverse-order window sum.

with sessions as (
    select * from {{ ref('stg_payflow__sessions') }}
),

terminal as (
    select
        funnel_stage_reached,
        case funnel_stage_reached
            when 'App_Opened'            then 1
            when 'Payee_Selected'        then 2
            when 'Amount_Entered'        then 3
            when 'PIN_Confirmed'         then 4
            when 'Transaction_Completed' then 5
        end                                             as funnel_order,
        count(*)                                        as dropped_here
    from sessions
    group by 1, 2
),

cumulative as (
    select
        funnel_stage_reached,
        funnel_order,
        dropped_here,
        sum(dropped_here) over (
            order by funnel_order desc
            rows between unbounded preceding and current row
        )                                               as sessions_reached
    from terminal
)

select
    funnel_stage_reached,
    funnel_order,
    sessions_reached,
    case when funnel_order < 5 then dropped_here end     as dropped_here,
    round(100.0 * sessions_reached
        / max(sessions_reached) over (), 2)             as pct_of_start,
    case when funnel_order < 5
         then round(100.0 * dropped_here
              / nullif(sessions_reached, 0), 2)
    end                                                 as drop_off_rate,
    round(100.0 * lead(sessions_reached) over (order by funnel_order)
        / nullif(sessions_reached, 0), 2)               as step_conversion_rate
from cumulative
order by funnel_order
