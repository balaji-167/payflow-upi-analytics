-- Cleans sessions and adds an is_completed flag.
-- Feeds fct_funnel.

with source as (
    select * from {{ source('raw', 'sessions') }}
),
renamed as (
    select
        session_id,
        user_id,
        cast(session_start as timestamp_ntz)  as session_start,
        cast(session_end as timestamp_ntz)    as session_end,
        cast(duration_seconds as integer)     as duration_seconds,
        device_os,
        app_version,
        entry_point,
        funnel_stage_reached,
        session_outcome,
        case when session_outcome = 'Completed' then true else false end as is_completed,
        nullif(linked_transaction_id, '')     as linked_transaction_id
    from source
    where session_id is not null
)
select * from renamed
