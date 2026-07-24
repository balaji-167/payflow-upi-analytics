-- Cleans the users table and derives tenure_days from signup date.

with source as (
    select * from {{ source('raw', 'users') }}
),
renamed as (
    select
        user_id,
        cast(signup_date as date)       as signup_date,
        state,
        city,
        city_tier,
        age_band,
        gender,
        device_os,
        acquisition_channel,
        primary_bank,
        kyc_status,
        cast(activity_weight as float)  as activity_weight,
        datediff('day', signup_date, current_date()) as tenure_days
    from source
    where user_id is not null
)
select * from renamed
