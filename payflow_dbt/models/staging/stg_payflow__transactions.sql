-- Cleans transactions and adds an is_success flag derived from status.

with source as (
    select * from {{ source('raw', 'transactions') }}
),
renamed as (
    select
        transaction_id,
        user_id,
        cast(txn_datetime as timestamp_ntz)  as txn_datetime,
        date(txn_datetime)                   as txn_date,
        txn_type,
        merchant_category,
        cast(amount as float)                as amount,
        status,
        case when status = 'SUCCESS' then true else false end as is_success,
        nullif(failure_reason, '')           as failure_reason,
        payer_state,
        device_os
    from source
    where transaction_id is not null
)
select * from renamed
