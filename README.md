# PayFlow: UPI Payments Analytics

A simulated UPI payments app built end to end, from generating the data to modelling it in Snowflake to reporting it in Power BI, in order to answer three product questions: where users drop off, who churns and why, and whether a shorter checkout converts better.

50,000 users and 2 million transactions, generated in Python and calibrated against real NPCI benchmarks, transformed through Snowflake and dbt, reported in Power BI with a supporting Excel workbook for the statistics.

---

## Project Overview

Most payments analytics projects stop at a sales chart. This one was built to work the way a product team actually works: start with a question the business would pay to have answered, build the data pipeline that can answer it, run the test, and then say what should change.

The project covers the full path. Python generates a realistic dataset. Snowflake stores it. dbt transforms it into clean, reusable business tables. Power BI reports it across four pages. Excel carries the statistical testing that proves the headline result is real. Two machine learning models sit alongside, one predicting churn and one grouping users into segments.

Every number below comes from that pipeline. Where something did not work, it is written down rather than removed.

---

## Business Problem

A payments app makes money when a user completes a transaction and then comes back and does it again. Both halves fail quietly.

Users abandon the app before paying, and the product team usually does not know at which step. Users stop coming back, and the business finds out weeks later when the numbers flatten. Meanwhile any proposed fix, such as shortening the checkout, is argued about on opinion because nobody has tested it.

This project was built to replace all three of those guesses with measured answers.

---

## Questions This Project Answers

1. Where in the user journey are sessions being lost, and which step costs the most?
2. Which users churn, what actually separates them from users who stay, and can churn be predicted early enough to act on it?
3. Does a shorter checkout genuinely convert better, and is the difference large enough to be real rather than chance?

---

## Tools and Technologies

| Tool | Purpose |
| :--- | :--- |
| Python | Data generation, churn model, customer segmentation |
| Snowflake | Cloud data warehouse holding the raw layer |
| dbt | Transformation layer, staging and business logic models |
| SQL | Cleaning, typing, joins and business logic inside dbt |
| Power BI | Four page interactive dashboard |
| Excel | Significance testing and RFM model |
| scikit-learn | Logistic regression for churn, K means for segmentation |

---

## Skills Demonstrated

* Data generation calibrated to published market benchmarks
* Cloud data warehousing and schema design
* Analytics engineering with dbt, staging and marts
* SQL transformation and window function logic
* A/B test design and significance testing
* Predictive modeling and customer segmentation
* Dashboard design and reporting
* Business insight generation

---

## Understanding the Data

### Why the data is simulated, and why that is stated openly

Real payments data belongs to real companies and is never public. So the transaction data here is generated, not scraped or borrowed. What makes it usable rather than made up is calibration: the generator is tuned to match figures that NPCI publishes publicly, including a ₹1,293 average ticket, 86% of transactions under ₹500, and a 99.2% success rate. The state level spread is tuned to PhonePe Pulse, PhonePe's public data portal.

That distinction is kept visible everywhere in the project. Two separate Snowflake schemas hold the two kinds of data, one for the simulated app and one for real published market data, and they are deliberately never mixed.

### Plain language glossary

| Term | What it means in simple words |
| :--- | :--- |
| UPI | India's instant payment system, used by apps like PhonePe and Google Pay |
| NPCI | The organisation that runs UPI and publishes official monthly transaction data |
| GMV | Gross Merchandise Value. The total money moved through the app |
| Average ticket | What a typical single transaction is worth |
| Funnel | The steps a user passes through from opening the app to paying. Each step loses some people |
| Churn | A user who stopped transacting and has not come back |
| Recency | How many days it has been since a user last transacted |
| A/B test | Showing two versions of something to two random groups to see which performs better |
| Statistical significance | The check that decides whether a difference is real or just luck |
| p value | The chance the result happened by accident. Below 0.001 means it almost certainly did not |
| Confidence interval | The realistic range the true result sits inside |
| ROC AUC and recall | Scores that measure how well the churn model finds users who actually churned |
| K means | A method that groups users into clusters based on how similarly they behave |
| dbt | A tool that turns raw warehouse tables into clean, tested, reusable business tables |
| Staging and marts | Staging cleans each raw table. Marts hold the business logic the dashboard reads |

### The two data layers

**Real market data.** Monthly UPI transaction statistics and app level volumes from NPCI, plus district and state level distribution from PhonePe Pulse. Both are committed in full, since they are small and they are the benchmark everything else is measured against.

**Simulated app data.** Users, transactions, sessions and A/B assignments generated in Python. The full generated files are not committed, because transactions alone runs to 185 MB against GitHub's 100 MB limit and sessions runs to 62 MB. What is committed instead is a 1,000 row sample of each, and the generator script that reproduces all four files at the same row counts and calibration.

---

## Step by Step Process

### Step 1: Data Generation, Loading and Cleaning

* Built a Python generator producing users, transactions, sessions and A/B test assignments, with the distributions tuned to NPCI's published averages rather than chosen arbitrarily.
* Loaded the raw output into Snowflake across two schemas, keeping simulated app data and real market data physically separate so that no chart can accidentally mix the two.
* Built twelve dbt staging models, one for each raw table, handling cleaning and correct typing before any business logic touches the data.
* Built five dbt marts carrying the business logic the dashboard reads from, so that a metric is defined once and every page inherits the same definition.

**Why this matters to the business.** Separating staging from marts is what stops two dashboard pages disagreeing about the same number. When the definition of a successful transaction lives in one model instead of inside four different visuals, changing it means changing it once.

![dbt dependency graph running in Snowflake](snowflake/screenshots/dbt-dag-screenshot.png)

### Step 2: Exploratory Data Analysis

* Tracked GMV and transaction volume monthly to establish the growth shape.
* Measured success rate and average ticket over the same period to check whether growth was coming from more users or from larger and riskier payments.
* Built the session funnel to see how many sessions survive each step from app open to completed payment.
* Profiled users by recency, frequency and value to see whether churn concentrated anywhere.

**What came out of it.** Monthly GMV compounded at roughly 20% across two years with no single breakout month. The curve looks like it bends upward, but that is the linear axis rather than a change in the business. Ticket size and success rate stayed flat throughout, which means growth came from more users transacting, not from bigger or riskier payments. That is the healthier of the two ways to grow.

### Step 3: Statistical and Predictive Analysis

* Ran a two proportion z test in Excel on the 20,000 users in the checkout experiment to test whether the shorter flow genuinely converted better.
* Broke overall churn down across four dimensions, acquisition channel, city tier, device operating system and KYC status, to find what actually predicts it.
* Trained a logistic regression churn model in scikit learn with balanced class weights, because the classes are heavily imbalanced and plain accuracy would look impressive while missing the churners.
* Ran K means segmentation to group users by behaviour rather than by assumption.

**Results.**

| Test | Result |
| :--- | :--- |
| Checkout A/B test | Completion rose from 82.1% to 88.2%, a gain of 6.1 points, with average completion time cut by 25 seconds |
| Significance | z = 12.17, p below 0.001, with a 95% confidence interval on the lift of 5.14% to 7.11%. The interval never crosses zero, so the effect is real and not noise |
| Overall churn | 12.69% |
| Churn by channel, city tier, device | All three come back flat near the base rate, meaning none of them predicts churn |
| Churn by KYC status | Users stuck on Pending churn at 36.3% against 10.6% for Verified |
| Churn model | ROC AUC of 0.871 with 82% recall on churned users |
| Segmentation | Four clusters, chosen over the technically optimal three |

Two of those results deserve a note.

The KYC finding is convincing precisely because the other three dimensions showed nothing. Three flat results and one sharp one is a real signal. Four sharp results usually means something is wrong with the data.

The segmentation cluster count was a judgment call. The silhouette score technically peaked at three clusters, but four separated out a distinct cooling off group that turned out to carry the entire retention story. That call is documented here rather than hidden, because the reason for the choice matters more than the score.

### Step 4: Business Insight Generation

* The largest single leak is not where anyone expects. 18% of sessions end at app open, nearly double any later stage. The three checkout steps together lose 29%, which is what the simplified flow was built to address.
* Churn is a recency problem, not a value problem. At risk users are not low value by nature. They averaged ₹15,458 in GMV while they were active. What separates them is 43 days since their last transaction, against 3.8 days for power users.
* The right group to intervene on is not the worst group. Disengaged and at risk users churn at 32.3%, but there are only 3,556 of them and most have already gone. Cooling Off Veterans sit at 24.6 days and 23.5% churn, and there are 14,448 of them. That is the early warning band, and it is where a retention campaign actually has something to save.
* The retention lever is verification, not acquisition spend. Users stuck on Pending KYC churn at more than three times the verified rate, and that is a fixable product problem rather than a marketing budget problem.
* The market being modelled is a duopoly. PhonePe and Google Pay hold roughly 80% of volume between them, leaving everyone else to split the remainder.

---

## Dashboards

Four pages, each answering one question. The `.pbix` file is available on request, since at 77 MB it is too large to commit here.

### Executive Overview

₹255.7 Cr in GMV across 1.98M successful transactions, at a 99.21% success rate and a ₹1,289 average ticket, with the monthly growth trend and the flat ticket and success lines that explain where the growth came from.

![Executive overview](dashboard/screenshots/01-executive-overview.png)

### Funnel and A/B Test

The full session funnel with the drop at each stage, alongside the checkout experiment result. Six in ten sessions end in a payment. At current volume, the 6.1 point completion lift is worth roughly ₹3.4 crore in additional monthly GMV.

![Funnel and A/B test](dashboard/screenshots/02-funnel-ab-test.png)

### Segments and Churn

Segment sizes, churn rate by segment, average GMV and days since last transaction side by side. Putting value and recency next to each other is what makes the recency finding visible.

![Segments and churn](dashboard/screenshots/03-segments-churn.png)

### Competitor Benchmark

The generated state distribution against real PhonePe Pulse data across 33 states, matching to an average of 0.13 percentage points. Karnataka comes in at 20.26% against a real 20.57%, Maharashtra at 7.71% against 7.64%. This page exists to prove the data is calibrated against reality rather than invented.

![Competitor benchmark](dashboard/screenshots/04-competitor-benchmark.png)

---

## Business Recommendations

1. **Fix the app open drop before touching checkout again.** It is the single largest loss in the funnel at 18% of sessions, and it is the cheapest to investigate because it involves load time, login and first screen rather than payment logic.
2. **Ship the three step checkout.** The test result is statistically solid and the confidence interval keeps the gain above five points at its worst case, which makes this a low risk change worth roughly ₹3.4 crore in monthly GMV.
3. **Target Cooling Off Veterans, not the already churned.** Intervening at the 24 day mark reaches 14,448 recoverable users, against 3,556 who have largely already left. A nudge sent at day 20 is worth more than a win back offer sent at day 45.
4. **Treat pending KYC as a retention issue, not a compliance queue.** A 36.3% churn rate against 10.6% for verified users means every day a verification sits pending is a retention cost, and clearing that backlog is cheaper than acquiring replacements.
5. **Use the churn model for triage rather than for reporting.** At 82% recall it is built to catch churners rather than to look accurate, so its correct use is generating a weekly list of users to contact.

---

## How It Is Built

`src/generate_data.py` generates users, transactions, sessions and A/B assignments to the NPCI calibration described above.

Snowflake holds the raw layer in two schemas, one for simulated app data and one for real published market data.

dbt handles transformation, with twelve staging models cleaning and typing each raw table, and five marts carrying the business logic.

Two models run in scikit learn: logistic regression for churn prediction with balanced class weights, and K means for segmentation.

Power BI reads the marts in Import mode. Excel carries the significance testing and the RFM model.

**Build order:** run `snowflake/01` through `03` and `payflow_dbt/ml_tables_setup.sql`, then `snowflake/copy_into`, then `dbt run`, then connect Power BI to the marts.

---

## Repository Structure

```text
payflow-upi-analytics/
│
├── src/              Data generator, churn model, K means segmentation
├── snowflake/        Environment setup, raw table DDL, load scripts, analysis queries
├── payflow_dbt/      dbt project: staging models, marts, ML table setup
├── data/
│   ├── competitors/  Real NPCI and PhonePe Pulse data, committed in full
│   ├── samples/      1,000 row samples of the generated datasets
│   └── outputs/      Churn scores and segment assignments from the models
├── dashboard/        Dashboard screenshots
├── excel/            Statistical workbook
└── README.md
```

---

## Three Things I Got Wrong and Fixed

**The funnel rendered upside down.** My first version showed more completed transactions than app opens, which is impossible. The model was counting sessions that ended at each stage rather than sessions that reached it. The five buckets summing to exactly 500,000 is what confirmed it. Fixed with a reverse order window sum.

**I dropped a retention cohort analysis rather than fake it.** My first attempt at D1, D7 and D30 retention showed close to 100% thirty day retention across every cohort, which no real product achieves. It traced back to the generated data not having realistic individual level decay built into it. Rather than ship a curve I could not defend, I cut it.

**Two versions of competitor market share existed.** One measures share of the top three apps only, the other measures share of all UPI apps. The top three version inflates every player by dropping about 6% of the market. The all apps version, with an explicit others bucket, is the one used throughout.

---

## Known Limitations

The data is simulated. It is calibrated to real market structure, but it does not capture individual level retention decay, which is why there is no retention curve in the dashboard.

5,706 users signed up but never transacted, so the models have no behaviour to score them on. They are excluded from the churn and segment analysis and disclosed on the dashboard rather than quietly dropped.

---

## About the Author

**Balaji Reddy**
[LinkedIn](https://linkedin.com/in/balajireddy16) | [GitHub](https://github.com/balaji-167)
