-- Churn model output. Casts the label to boolean to match the
-- flag columns used elsewhere.

with source as (
    select * from {{ source('raw_ml', 'churn_scores') }}
)
select
    user_id,
    cast(churned as boolean)         as is_churned,
    cast(churn_probability as float) as churn_probability
from source
where user_id is not null
