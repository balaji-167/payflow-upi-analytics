-- Strips thousands separators from the volume column and casts to float.

with source as (
    select * from {{ source('raw_competitor', 'npci_upi_monthly_stats') }}
),
cleaned as (
    select
        month                                          as month_label,
        cast(replace(volume_mn_raw, ',', '') as float)  as volume_mn,
        cast(avg_daily_volume_mn as float)              as avg_daily_volume_mn
    from source
)
select * from cleaned
