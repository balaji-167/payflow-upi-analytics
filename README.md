# PayFlow: UPI Payments Analytics

A simulated UPI payments app, built to answer three product questions: where users drop off, who churns and why, and whether a shorter checkout converts better.

50,000 users and 2 million transactions, generated in Python and calibrated against real NPCI benchmarks, modelled through Snowflake and dbt, reported in Power BI with a supporting Excel workbook for the statistics.

**Stack:** Python, Snowflake, dbt, SQL, Power BI, Excel

---

## The Dashboard

Four pages, each answering one question. Screenshots below; the `.pbix` itself is available on request (77 MB, too large to commit here).

### Executive Overview

![Executive overview](dashboard/screenshots/01-executive-overview.png)

₹255.7 Cr in GMV across 1.98M successful transactions, at a 99.21% success rate and a ₹1,289 average ticket. Monthly GMV compounded at roughly 20% for two years with no single breakout month. The curve looks like it bends, but that's the linear axis, not a change in the business. Ticket size and success rate stayed flat throughout, so **growth came from more users transacting, not bigger or riskier payments**.

### Funnel and A/B test

![Funnel and A/B test](dashboard/screenshots/02-funnel-ab-test.png)

Six in ten sessions end in a payment. **The biggest leak is the very first step: 18% of sessions end at app open, nearly double any later stage.** The three checkout steps together lose 29%, which is what the simplified flow targets.

Cutting checkout from five steps to three lifted completion from 82.1% to 88.2%, a 6.1 point gain, and cut average completion time by 25 seconds across 20,000 users. At current volume that's roughly **₹3.4 crore in additional monthly GMV**.

### Segments and Churn

![Segments and churn](dashboard/screenshots/03-segments-churn.png)

Churn concentrates in the smallest segment. Disengaged/At-Risk is only 3,556 users, about 7% of the base, but churns at 32.3%. That makes it cheap to run a retention campaign against.

The more useful finding is what sits behind it. At-Risk users aren't low value by nature: they averaged ₹15,458 in GMV while active. What separates them is 43 days since their last transaction, against 3.8 days for Power Users. **Churn here is a recency problem, not a value problem.**

Cooling-Off Veterans sit at 24.6 days and 23.5% churn, which is the early-warning band. **Intervening there reaches 14,448 users who are still salvageable, rather than chasing 3,556 who have mostly already gone.**

### Competitor Benchmark

![Competitor benchmark](dashboard/screenshots/04-competitor-benchmark.png)

PayFlow's synthetic state distribution tracks real PhonePe Pulse data to an average of 0.13 percentage points across 33 states. Karnataka comes in at 20.26% against 20.57%, Maharashtra at 7.71% against 7.64%. **The data is calibrated against reality, not invented.**

**The market it models is a duopoly.** PhonePe and Google Pay hold about 80% of volume between them, leaving Paytm and everyone else to split the rest.

---

## Statistical Analysis

The dashboard shows the A/B result. The Excel workbook proves it: a two-proportion z-test on the 20,000 experiment users returns z = 12.17 and p < 0.001, with a 95% confidence interval on the lift of 5.14% to 7.11%. The interval never crosses zero, so the effect is real, not noise.

The workbook also breaks churn down four ways. Overall churn is 12.69%. Acquisition channel, city tier and device OS all come back flat near that base rate. KYC status doesn't: **users stuck on Pending churn at 36.3% against 10.6% for Verified**. Three dimensions showing no signal is what makes the fourth convincing.

**The practical read: the retention lever is verification, not acquisition spend.**

---

## How it's built

`src/generate_data.py` generates the users, transactions, sessions and A/B assignments, calibrated to NPCI's published averages: ₹1,293 average ticket, 86% of transactions under ₹500, 99.2% success rate.

Snowflake holds the raw layer in two schemas, one for the simulated app data and one for real published market data, kept apart on purpose.

dbt handles the transformation: twelve staging models clean and type each raw table, five marts carry the business logic the dashboard reads from.

![dbt dependency graph](snowflake/screenshots/dbt-dag-diagram.svg)

This is what the dependency structure above looks like when it actually ran in Snowflake, with every model built and passing.

![dbt DAG from Snowflake Workspaces](snowflake/screenshots/dbt-dag-screenshot.png)

Two models run in scikit-learn. Churn prediction uses logistic regression with `class_weight='balanced'`, scoring ROC-AUC 0.871 and 82% recall on churned users. Accuracy is misleading under class imbalance here, and catching churners matters more than overall accuracy.

Segmentation uses K-means with four clusters. The silhouette score technically peaked at three, but four separated a distinct cooling-off group that turned out to carry the retention story. That was a judgment call, documented as one rather than hidden.

Power BI reads the marts in Import mode. Excel carries the significance testing and the RFM model.

---

## Repo Structure

```
data/
  competitors/     Real NPCI and PhonePe Pulse data, committed in full
  samples/         1,000-row samples of the generated datasets
  outputs/         Churn scores and segment assignments (ML model output)
src/               Data generator, churn model, K-means segmentation
snowflake/         Environment setup and raw table DDL, run 01 to 03 in order
  copy_into/       Load scripts for the raw tables
  analysis/        Verification queries used while building
  screenshots/     dbt dependency graph (vector diagram, not a UI screenshot)
payflow_dbt/       The dbt project
  models/
    marts/         Business logic the dashboard reads
    staging/       Cleaned, typed versions of each raw table
      competitor/  Staging for the real market data
  ml_tables_setup.sql
dashboard/         Screenshots (the .pbix is available on request)
excel/             Statistical workbook
```

Build order: `snowflake/01` through `03` and `payflow_dbt/ml_tables_setup.sql`, then `snowflake/copy_into`, then `dbt run`, then Power BI connects to the marts.

---

## Data Sources

Two layers, kept in separate Snowflake schemas on purpose.

**Real market data.** NPCI publishes monthly UPI transaction statistics and app-level volumes at npci.org.in, and that's where the market share and monthly volume figures come from. The district-level state distribution comes from PhonePe Pulse at phonepe.com/pulse, PhonePe's public data portal. Both committed in full under `data/competitors/`, since they're small and they're the benchmark everything else is measured against.

**Simulated app data.** Users, transactions, sessions and A/B assignments are generated in Python. Nothing here is scraped or borrowed from a real company's internal data. Calibrated to the NPCI averages above and the PhonePe Pulse state distribution.

The full generated datasets aren't committed: transactions is 185 MB, past GitHub's 100 MB limit, and sessions is 62 MB. Both are reproducible by running `src/generate_data.py`, which regenerates all four CSVs at the same row counts and calibration. What's here instead: 1,000-row samples of each, plus the real competitor data in full.

---

## Three things I got wrong and fixed

**The funnel rendered upside down.** My first version showed more completed transactions than app opens, which is impossible. The model was counting sessions that ended at each stage rather than sessions that reached it. The five buckets summed to exactly 500,000, which confirmed it. Fixed with a reverse-order window sum.

**I dropped a retention cohort analysis rather than fake it.** My first attempt at D1/D7/D30 retention showed close to 100% 30-day retention across every cohort, which no real product hits. It traced back to the synthetic data not having realistic individual-level decay built in. Rather than ship a curve I couldn't defend, I cut it.

**Two versions of the competitor market share existed.** One measures share of the top three apps only, the other measures share of all UPI apps. The top-three version inflates every player by dropping about 6% of the market. The all-apps version, with an explicit "others" bucket, is the one used throughout.

---

## Known Limitations

The data is synthetic. It's calibrated to real market structure, but it doesn't capture individual-level retention decay, which is why there's no retention curve in the dashboard.

5,706 users signed up but never transacted, so the models have no behaviour to score them on. They're excluded from the churn and segment analysis and disclosed on the dashboard rather than quietly dropped.

---

## Author

Balaji Reddy. [github.com/balaji-167](https://github.com/balaji-167)
