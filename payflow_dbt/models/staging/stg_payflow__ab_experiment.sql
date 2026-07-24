-- Cleans the A/B experiment table and adds a readable variant label.

with source as (
    select * from {{ source('raw', 'ab_experiment') }}
),
renamed as (
    select
        experiment_id,
        user_id,
        variant,
        cast(checkout_steps as integer)              as checkout_steps,
        cast(assigned_date as date)                  as assigned_date,
        device_os,
        state,
        cast(completed_transaction as boolean)       as completed_transaction,
        cast(completion_time_seconds as float)       as completion_time_seconds,
        case
            when variant = 'Treatment' then 'Simplified (3-step)'
            when variant = 'Control'   then 'Standard (5-step)'
        end                                          as variant_label
    from source
    where experiment_id is not null
)
select * from renamed
