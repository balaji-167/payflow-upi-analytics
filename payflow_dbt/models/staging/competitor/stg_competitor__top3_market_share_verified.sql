-- True share of all UPI apps, including an others bucket. This is the
-- version the dashboard and Excel workbook use.

with source as (
    select * from {{ source('raw_competitor', 'npci_top3_market_share_verified') }}
)
select
    year, month,
    phonepe_vol_mn, googlepay_vol_mn, paytm_vol_mn, total_all_apps_vol_mn,
    phonepe_true_share_pct, googlepay_true_share_pct, paytm_true_share_pct, others_true_share_pct,
    'true share of all UPI apps -- use this as source of truth' as note
from source
