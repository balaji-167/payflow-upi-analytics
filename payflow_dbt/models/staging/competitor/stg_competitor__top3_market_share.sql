-- Share of the top 3 apps only. Kept for comparison but not used in
-- reporting -- see the verified model for the correct denominator.

with source as (
    select * from {{ source('raw_competitor', 'npci_top3_market_share') }}
)
select
    year, month, month_num,
    phonepe_vol_mn, googlepay_vol_mn, paytm_vol_mn, top3_total_vol_mn,
    phonepe_share_of_top3_pct, googlepay_share_of_top3_pct, paytm_share_of_top3_pct,
    'share of top 3 only, not all apps' as caveat
from source
