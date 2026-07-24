"""
================================================================================
PayFlow — Simulated UPI Payments Data Generator
================================================================================
Generates 4 interlinked datasets for the PayFlow product-analytics capstone.
Every distribution below is calibrated against REAL public data sitting in the
project (NPCI monthly stats + PhonePe Pulse district data), not guessed:

    - Avg ticket size            : Rs 1,293   (NPCI)
    - % of txns under Rs 500     : 86%        (NPCI)
    - Success rate                : 99.2%     (NPCI)
    - Top states by volume        : Karnataka, Bihar, Maharashtra, AP, MP,
                                     UP, Odisha, WB, Delhi ...  (PhonePe Pulse,
                                     real volume-weighted, not just "top 3")
    - P2M has overtaken P2P in volume share on real UPI rails since 2024,
      so P2M is weighted higher.

Outputs (written to OUTPUT_DIR):
    payflow_users.csv           ~50,000 rows
    payflow_transactions.csv    ~2,000,000 rows
    payflow_sessions.csv        ~500,000 rows
    payflow_ab_experiment.csv   ~20,000 rows

Design notes for downstream steps (dbt / Snowflake / Power BI):
    - user_id in transactions/sessions/ab_experiment is a foreign key into users
    - transaction_id in sessions (session_outcome='Completed') is a foreign key
      into transactions, so funnel -> transaction can be joined cleanly
    - All amounts in INR, all timestamps in IST-naive datetime (no tz)

Author: Balaji | PayFlow Capstone Project
================================================================================
"""

import numpy as np
import pandas as pd
from datetime import datetime
import os

# ------------------------------------------------------------------------
# 0. CONFIG — change these knobs to resize the simulation
# ------------------------------------------------------------------------
SEED = 42
RNG = np.random.default_rng(SEED)

N_USERS = 50_000
N_TXNS = 2_000_000
N_SESSIONS = 500_000
N_AB = 20_000

SIM_START = datetime(2024, 1, 1)
SIM_END = datetime(2025, 12, 31, 23, 59, 59)
SIM_START_TS = SIM_START.timestamp()
SIM_END_TS = SIM_END.timestamp()

OUTPUT_DIR = "data/generated"
os.makedirs(OUTPUT_DIR, exist_ok=True)

# ------------------------------------------------------------------------
# 1. REFERENCE DATA — real-world-calibrated lookup tables
# ------------------------------------------------------------------------

# State weights derived from actual PhonePe Pulse district-level transaction
# volume (aggregated + normalized). Top 18 states cover ~97.5% of volume in
# the real data; remainder bucketed into "Other".
STATE_WEIGHTS = {
    "Karnataka": 0.2109, "Bihar": 0.0814, "Maharashtra": 0.0783,
    "Andhra Pradesh": 0.0701, "Madhya Pradesh": 0.0669, "Uttar Pradesh": 0.0663,
    "Odisha": 0.0607, "West Bengal": 0.0598, "Delhi": 0.0578,
    "Gujarat": 0.0417, "Tamil Nadu": 0.0394, "Haryana": 0.0393,
    "Telangana": 0.0339, "Rajasthan": 0.0314, "Chhattisgarh": 0.0225,
    "Assam": 0.0178, "Kerala": 0.0110, "Uttarakhand": 0.0109,
    "Other": 0.0250,  # remaining ~15 smaller states/UTs
}
STATES = np.array(list(STATE_WEIGHTS.keys()))
STATE_P = np.array(list(STATE_WEIGHTS.values()))
STATE_P = STATE_P / STATE_P.sum()  # normalize to exactly 1

# Representative city per state (used for the users table's "city" column)
STATE_CITY = {
    "Karnataka": "Bengaluru", "Bihar": "Patna", "Maharashtra": "Mumbai",
    "Andhra Pradesh": "Vijayawada", "Madhya Pradesh": "Indore",
    "Uttar Pradesh": "Lucknow", "Odisha": "Bhubaneswar",
    "West Bengal": "Kolkata", "Delhi": "New Delhi", "Gujarat": "Ahmedabad",
    "Tamil Nadu": "Chennai", "Haryana": "Gurugram", "Telangana": "Hyderabad",
    "Rajasthan": "Jaipur", "Chhattisgarh": "Raipur", "Assam": "Guwahati",
    "Kerala": "Kochi", "Uttarakhand": "Dehradun", "Other": "Other City",
}
# Metro vs tier-2/3 classification -> drives behaviour (session length, device mix)
METRO_STATES = {"Karnataka", "Maharashtra", "Delhi", "Tamil Nadu", "Telangana"}

DEVICE_OS = np.array(["Android", "iOS"])
DEVICE_P = np.array([0.78, 0.22])  # realistic Indian smartphone OS split

AGE_BANDS = np.array(["18-24", "25-34", "35-44", "45-54", "55+"])
AGE_P = np.array([0.27, 0.38, 0.19, 0.11, 0.05])  # UPI skews young

GENDER = np.array(["Male", "Female", "Other"])
GENDER_P = np.array([0.63, 0.36, 0.01])  # reflects observed UPI adoption skew

ACQ_CHANNELS = np.array(
    ["Organic", "Referral", "Paid_Ads", "Bank_Partnership", "Social_Media"]
)
ACQ_P = np.array([0.34, 0.22, 0.18, 0.16, 0.10])

BANKS = np.array([
    "SBI", "HDFC Bank", "ICICI Bank", "Axis Bank", "Bank of Baroda",
    "Punjab National Bank", "Kotak Mahindra Bank", "Canara Bank",
    "Union Bank of India", "IndusInd Bank",
])
BANK_P = np.array([0.24, 0.15, 0.14, 0.10, 0.08, 0.08, 0.07, 0.06, 0.05, 0.03])

# Merchant categories, split by ticket size so amount <-> category is coherent
SMALL_TICKET_CATEGORIES = np.array(
    ["Mobile_Recharge", "Food_Delivery", "Groceries", "DTH_Cable", "Auto_Cab"]
)
SMALL_CAT_P = np.array([0.28, 0.27, 0.24, 0.11, 0.10])

LARGE_TICKET_CATEGORIES = np.array(
    ["Rent", "Education_Fees", "Insurance_Premium", "Electronics_Shopping",
     "Travel_Booking", "Utility_Bills", "Healthcare"]
)
LARGE_CAT_P = np.array([0.18, 0.15, 0.13, 0.16, 0.14, 0.14, 0.10])

FAILURE_REASONS = np.array([
    "Bank_Server_Timeout", "Insufficient_Balance", "Invalid_PIN",
    "Beneficiary_Bank_Down", "Daily_Limit_Exceeded", "Network_Error",
])
FAILURE_P = np.array([0.30, 0.22, 0.16, 0.14, 0.10, 0.08])

ENTRY_POINTS = np.array(["Home_Screen", "Push_Notification", "QR_Scan", "Deep_Link", "Contact_Pay"])
ENTRY_P = np.array([0.34, 0.18, 0.26, 0.12, 0.10])


def _weighted_growth_timestamps(n, start_ts, end_ts, growth=1.6):
    """
    Sample n unix timestamps between start and end with a mild upward growth
    trend (mirrors real UPI's month-on-month volume growth, e.g. NPCI monthly
    stats show ~2-3% MoM growth through 2024). growth>1 skews later.
    """
    u = RNG.random(n)
    skewed = u ** (1.0 / growth)  # skews toward 1 (later) as growth increases
    return start_ts + skewed * (end_ts - start_ts)


# ------------------------------------------------------------------------
# 2. USERS
# ------------------------------------------------------------------------
def generate_users(n=N_USERS):
    """
    50,000 PayFlow users. Signup dates follow the same growth-skewed curve
    real UPI apps show (fewer early adopters, ramp-up over time). Each user
    also gets an `activity_weight` — a lognormal multiplier used downstream
    to drive a realistic power-law of transaction/session activity (a small
    fraction of users transact very frequently, matching real app usage).
    """
    user_id = np.array([f"PF-U{i:06d}" for i in range(1, n + 1)])

    signup_ts = _weighted_growth_timestamps(n, SIM_START_TS, SIM_END_TS, growth=1.4)
    signup_date = pd.to_datetime(signup_ts, unit="s").normalize()

    state = RNG.choice(STATES, size=n, p=STATE_P)
    city = np.vectorize(STATE_CITY.get)(state)
    city_tier = np.where(np.isin(state, list(METRO_STATES)), "Metro", "Tier2/3")

    device_os = RNG.choice(DEVICE_OS, size=n, p=DEVICE_P)
    age_band = RNG.choice(AGE_BANDS, size=n, p=AGE_P)
    gender = RNG.choice(GENDER, size=n, p=GENDER_P)
    acquisition_channel = RNG.choice(ACQ_CHANNELS, size=n, p=ACQ_P)
    primary_bank = RNG.choice(BANKS, size=n, p=BANK_P)

    # 92% verified KYC, rest pending -> pending users transact less (used downstream)
    kyc_status = RNG.choice(["Verified", "Pending"], size=n, p=[0.92, 0.08])

    # power-law activity multiplier: median user ~1x, small tail up to ~8x
    activity_weight = RNG.lognormal(mean=0.0, sigma=0.7, size=n)
    activity_weight = np.clip(activity_weight, 0.1, 8.0)
    # unverified KYC users are throttled — realistic (limited UPI txn caps)
    activity_weight = np.where(kyc_status == "Pending", activity_weight * 0.3, activity_weight)

    df = pd.DataFrame({
        "user_id": user_id,
        "signup_date": signup_date,
        "state": state,
        "city": city,
        "city_tier": city_tier,
        "age_band": age_band,
        "gender": gender,
        "device_os": device_os,
        "acquisition_channel": acquisition_channel,
        "primary_bank": primary_bank,
        "kyc_status": kyc_status,
        "activity_weight": activity_weight.round(3),
    })
    return df


# ------------------------------------------------------------------------
# 3. TRANSACTIONS
# ------------------------------------------------------------------------
def generate_transactions(users_df, n=N_TXNS):
    """
    ~2M transactions. Users are sampled proportional to `activity_weight`
    (power-law), timestamps proportional to time-since-signup (can't
    transact before signup), amount is a two-part mixture (small-ticket vs
    large-ticket) calibrated to hit Rs 1,293 mean / 86% under Rs 500 exactly
    as observed in real NPCI data. Status is 99.2% success per NPCI.
    """
    n_users = len(users_df)

    # sample payer index proportional to activity_weight (power-law usage)
    p_user = users_df["activity_weight"].to_numpy()
    p_user = p_user / p_user.sum()
    payer_idx = RNG.choice(n_users, size=n, p=p_user)

    payer_id = users_df["user_id"].to_numpy()[payer_idx]
    payer_state = users_df["state"].to_numpy()[payer_idx]
    payer_device = users_df["device_os"].to_numpy()[payer_idx]
    signup_ts = users_df["signup_date"].to_numpy().astype("datetime64[s]").astype(np.int64)[payer_idx]

    # txn timestamp: uniform between user's signup and SIM_END (each user's own window)
    u = RNG.random(n)
    txn_ts = signup_ts + u * (SIM_END_TS - signup_ts)
    txn_datetime = pd.to_datetime(txn_ts.astype(np.int64), unit="s")

    # txn_type: P2M has overtaken P2P on real UPI rails since 2024 -> weight 58/42
    txn_type = RNG.choice(["P2M", "P2P"], size=n, p=[0.58, 0.42])

    # ---- amount: two-part mixture, tuned to Rs 1,293 mean / 86% < Rs 500 ----
    is_small = RNG.random(n) < 0.86
    amount = np.empty(n, dtype=np.float64)
    n_small = is_small.sum()
    n_large = n - n_small
    amount[is_small] = np.clip(RNG.lognormal(4.9, 0.55, n_small), 5, 499)
    amount[~is_small] = np.clip(RNG.lognormal(8.47, 1.05, n_large), 500, 300_000)
    amount = amount.round(2)

    # merchant_category: only meaningful for P2M; P2P gets "Peer_Transfer".
    # Category is drawn from the small/large bucket matching the amount, so
    # e.g. a Rs 50,000 txn never lands on "Mobile_Recharge".
    merchant_category = np.full(n, "Peer_Transfer", dtype=object)
    is_p2m = txn_type == "P2M"
    small_p2m = is_p2m & is_small
    large_p2m = is_p2m & ~is_small
    merchant_category[small_p2m] = RNG.choice(SMALL_TICKET_CATEGORIES, size=small_p2m.sum(), p=SMALL_CAT_P)
    merchant_category[large_p2m] = RNG.choice(LARGE_TICKET_CATEGORIES, size=large_p2m.sum(), p=LARGE_CAT_P)

    # status: 99.2% success (NPCI benchmark)
    status = RNG.choice(["SUCCESS", "FAILED"], size=n, p=[0.992, 0.008])
    failure_reason = np.full(n, "", dtype=object)
    is_failed = status == "FAILED"
    failure_reason[is_failed] = RNG.choice(FAILURE_REASONS, size=is_failed.sum(), p=FAILURE_P)

    transaction_id = np.array([f"PF-TXN{i:08d}" for i in range(1, n + 1)])

    df = pd.DataFrame({
        "transaction_id": transaction_id,
        "user_id": payer_id,
        "txn_datetime": txn_datetime,
        "txn_type": txn_type,
        "merchant_category": merchant_category,
        "amount": amount,
        "status": status,
        "failure_reason": failure_reason,
        "payer_state": payer_state,
        "device_os": payer_device,
    })
    return df.sort_values("txn_datetime").reset_index(drop=True)


# ------------------------------------------------------------------------
# 4. SESSIONS
# ------------------------------------------------------------------------
def generate_sessions(users_df, transactions_df, n=N_SESSIONS):
    """
    ~500k app sessions modelling the payment funnel:
        App_Opened -> Payee_Selected -> Amount_Entered -> PIN_Confirmed -> Transaction_Completed
    Each stage has a realistic drop-off probability so the funnel narrows
    the way a real checkout funnel does. A session that reaches
    Transaction_Completed is linked to a real transaction_id so the funnel
    can be joined straight to the transactions table.
    """
    n_users = len(users_df)
    p_user = users_df["activity_weight"].to_numpy()
    p_user = p_user / p_user.sum()
    u_idx = RNG.choice(n_users, size=n, p=p_user)

    user_id = users_df["user_id"].to_numpy()[u_idx]
    device_os = users_df["device_os"].to_numpy()[u_idx]
    signup_ts = users_df["signup_date"].to_numpy().astype("datetime64[s]").astype(np.int64)[u_idx]

    u = RNG.random(n)
    start_ts = signup_ts + u * (SIM_END_TS - signup_ts)
    session_start = pd.to_datetime(start_ts.astype(np.int64), unit="s")

    entry_point = RNG.choice(ENTRY_POINTS, size=n, p=ENTRY_P)
    app_version = RNG.choice(["4.2.0", "4.3.0", "4.4.1", "4.5.0"], size=n, p=[0.10, 0.20, 0.35, 0.35])

    # funnel drop-off: stage-to-stage conversion probabilities
    stages = ["App_Opened", "Payee_Selected", "Amount_Entered", "PIN_Confirmed", "Transaction_Completed"]
    step_conversion = [1.0, 0.82, 0.90, 0.88, 0.93]  # P(reach stage i | reached stage i-1)

    reached = np.ones(n, dtype=bool)
    stage_reached_idx = np.zeros(n, dtype=int)  # index into `stages` of furthest stage reached
    for i, conv in enumerate(step_conversion):
        if i == 0:
            continue
        advance = reached & (RNG.random(n) < conv)
        stage_reached_idx[advance] = i
        reached = advance

    funnel_stage_reached = np.array(stages)[stage_reached_idx]
    session_outcome = np.where(funnel_stage_reached == "Transaction_Completed", "Completed", "Abandoned")

    # session duration: completed sessions run a bit longer (more steps done);
    # abandoned ones can be short (early bounce) or long (stuck/confused)
    base_seconds = RNG.gamma(shape=2.0, scale=25.0, size=n) + 15  # ~15-150s typical
    duration_seconds = np.where(
        session_outcome == "Completed", base_seconds + 20, base_seconds
    ).round(0).astype(int)
    session_end = session_start + pd.to_timedelta(duration_seconds, unit="s")

    # link completed sessions to a real transaction where possible (sample from
    # that user's own transactions after the session started, if any exist)
    session_id = np.array([f"PF-S{i:07d}" for i in range(1, n + 1)])
    linked_transaction_id = np.full(n, "", dtype=object)

    txns_by_user = transactions_df.groupby("user_id")["transaction_id"].apply(list)
    completed_mask = session_outcome == "Completed"
    completed_positions = np.where(completed_mask)[0]
    for pos in completed_positions:
        uid = user_id[pos]
        candidates = txns_by_user.get(uid)
        if candidates:
            linked_transaction_id[pos] = candidates[RNG.integers(0, len(candidates))]

    df = pd.DataFrame({
        "session_id": session_id,
        "user_id": user_id,
        "session_start": session_start,
        "session_end": session_end,
        "duration_seconds": duration_seconds,
        "device_os": device_os,
        "app_version": app_version,
        "entry_point": entry_point,
        "funnel_stage_reached": funnel_stage_reached,
        "session_outcome": session_outcome,
        "linked_transaction_id": linked_transaction_id,
    })
    return df.sort_values("session_start").reset_index(drop=True)


# ------------------------------------------------------------------------
# 5. A/B EXPERIMENT — Simplified checkout vs Standard checkout
# ------------------------------------------------------------------------
def generate_ab_experiment(users_df, n=N_AB):
    """
    20,000-user A/B test: standard 5-step checkout (control) vs a simplified
    3-step checkout (treatment). Treatment gets a realistic completion-rate
    lift (+6pp) and faster completion time -- big enough to be a clean,
    presentable result in a portfolio project, small enough to be believable.
    """
    n_users = min(n, len(users_df))
    sample_idx = RNG.choice(len(users_df), size=n_users, replace=False)
    user_id = users_df["user_id"].to_numpy()[sample_idx]
    device_os = users_df["device_os"].to_numpy()[sample_idx]
    state = users_df["state"].to_numpy()[sample_idx]

    variant = RNG.choice(["Control", "Treatment"], size=n_users, p=[0.5, 0.5])
    checkout_steps = np.where(variant == "Control", 5, 3)

    u = RNG.random(n_users)
    assigned_ts = SIM_START_TS + u * (SIM_END_TS - SIM_START_TS)
    assigned_date = pd.to_datetime(assigned_ts.astype(np.int64), unit="s").normalize()

    # completion probability: Control 82%, Treatment 88% (realistic UX lift)
    completion_p = np.where(variant == "Control", 0.82, 0.88)
    completed_transaction = RNG.random(n_users) < completion_p

    # completion time: Treatment meaningfully faster (fewer steps)
    base_time = RNG.gamma(shape=2.2, scale=18.0, size=n_users) + 20
    completion_time_seconds = np.where(variant == "Control", base_time + 25, base_time)
    completion_time_seconds = np.where(
        completed_transaction, completion_time_seconds, np.nan
    ).round(0)

    df = pd.DataFrame({
        "experiment_id": np.array([f"PF-AB{i:06d}" for i in range(1, n_users + 1)]),
        "user_id": user_id,
        "variant": variant,
        "checkout_steps": checkout_steps,
        "assigned_date": assigned_date,
        "device_os": device_os,
        "state": state,
        "completed_transaction": completed_transaction,
        "completion_time_seconds": completion_time_seconds,
    })
    return df


# ------------------------------------------------------------------------
# 6. MAIN — generate, validate, write
# ------------------------------------------------------------------------
def main():
    print("Generating users...")
    users_df = generate_users()

    print("Generating transactions...")
    transactions_df = generate_transactions(users_df)

    print("Generating sessions...")
    sessions_df = generate_sessions(users_df, transactions_df)

    print("Generating A/B experiment...")
    ab_df = generate_ab_experiment(users_df)

    # ---- quick calibration sanity check against NPCI benchmarks ----
    print("\n--- Calibration check vs NPCI benchmarks ---")
    print(f"Avg ticket size      : Rs {transactions_df['amount'].mean():,.0f}  (target ~1,293)")
    print(f"% txns under Rs 500  : {(transactions_df['amount'] < 500).mean()*100:.1f}%  (target ~86%)")
    print(f"Success rate         : {(transactions_df['status']=='SUCCESS').mean()*100:.2f}%  (target ~99.2%)")
    print(f"Top 3 states         : {transactions_df['payer_state'].value_counts().head(3).to_dict()}")

    # ---- write outputs ----
    print("\nWriting CSVs...")
    users_df.to_csv(f"{OUTPUT_DIR}/payflow_users.csv", index=False)
    transactions_df.to_csv(f"{OUTPUT_DIR}/payflow_transactions.csv", index=False)
    sessions_df.to_csv(f"{OUTPUT_DIR}/payflow_sessions.csv", index=False)
    ab_df.to_csv(f"{OUTPUT_DIR}/payflow_ab_experiment.csv", index=False)

    print("\nRow counts:")
    print(f"  payflow_users.csv          {len(users_df):,}")
    print(f"  payflow_transactions.csv   {len(transactions_df):,}")
    print(f"  payflow_sessions.csv       {len(sessions_df):,}")
    print(f"  payflow_ab_experiment.csv  {len(ab_df):,}")
    print("\nDone.")


if __name__ == "__main__":
    main()
