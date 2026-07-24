-- Removes 3 duplicate rows from the source file. This is the real-world
-- benchmark PayFlow's state distribution is checked against.

with source as (
    select * from {{ source('raw_competitor', 'phonepe_pulse_district') }}
),
deduped as (
    select distinct state, district, transaction_volume, transaction_amount
    from source
)
select * from deduped
