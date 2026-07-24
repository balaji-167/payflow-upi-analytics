-- Smaller UPI apps. Context only, not a headline metric.

with source as (
    select * from {{ source('raw_competitor', 'npci_challenger_apps') }}
)
select
    year, month, month_num,
    navi_vol_mn, cred_vol_mn, supermoney_vol_mn, bhim_vol_mn,
    note, source
from source
