-- One row per transaction, joined to the user attributes the dashboard
-- slices by.

with stg as (
    select * from {{ ref('stg_payflow__transactions') }}
),
users as (
    select user_id, city_tier, acquisition_channel, kyc_status
    from {{ ref('stg_payflow__users') }}
)
select
    t.transaction_id,
    t.user_id,
    t.txn_datetime,
    t.txn_date,
    date_trunc('month', t.txn_date)     as txn_month,
    t.txn_type,
    t.merchant_category,
    t.amount,
    t.is_success,
    t.failure_reason,
    t.payer_state,
    t.device_os,
    u.city_tier,
    u.acquisition_channel,
    u.kyc_status
from stg t
left join users u on t.user_id = u.user_id
