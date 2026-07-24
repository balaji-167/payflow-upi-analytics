-- Same comma cleanup as the monthly stats, plus a stray non-breaking
-- space (chr 160) found in the source file.

with source as (
    select * from {{ source('raw_competitor', 'upi_india_historical') }}
),
cleaned as (
    select
        month,
        banks_live_on_upi,
        cast(trim(replace(volume_mn_raw, chr(160), '')) as float) as volume_mn,
        value_cr
    from source
)
select * from cleaned
