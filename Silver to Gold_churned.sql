-- Databricks notebook source
-- DBTITLE 1,About the gold layer
-- MAGIC %md
-- MAGIC # Silver → Gold for insights
-- MAGIC
-- MAGIC Builds the **gold layer** of the IBM telco customer churn pipeline on top of `telco_customer_churn.silver.silver_customer_churn`.
-- MAGIC
-- MAGIC Silver made the data *conform* (types, names, values). Gold makes it *consumption-ready* for analysts and dashboards in Power BI:
-- MAGIC
-- MAGIC A star schema was considered but not implemented for this project. The dataset is a single snapshot with one row per customer and contains all the information needed for the analysis.

-- COMMAND ----------

-- DBTITLE 1,1. Silver profile
-- What silver looks like before enrichment
SELECT
    COUNT(*)                                             AS total_rows,
    COUNT(DISTINCT customer_id)                          AS distinct_customers,
    ROUND(100 * AVG(CASE WHEN churned THEN 1.0 ELSE 0.0 END), 1) AS churn_rate_pct,
    MIN(tenure_months)                                   AS min_tenure_months,
    MAX(tenure_months)                                   AS max_tenure_months,
    SUM(CASE WHEN internet_service = 'No' THEN 1 ELSE 0 END)  AS customers_without_internet,
    SUM(CASE WHEN tenure_months = 0 THEN 1 ELSE 0 END)        AS brand_new_customers
FROM telco_customer_churn.silver.silver_customer_churn

-- COMMAND ----------

-- DBTITLE 1,1. Enriched customer profile
-- MAGIC %md
-- MAGIC ## 1. `gold_customer_churn`
-- MAGIC
-- MAGIC To be able to generate insight the some columns needed to be modified:
-- MAGIC
-- MAGIC | Column | Logic | Why |
-- MAGIC | --- | --- | --- |
-- MAGIC | `tenure_band` | 0–12 / 13–24 / 25–48 / 49–72 months | Raw tenure is awkward to bucket in a dashboard; bands are the natural reporting cut |
-- MAGIC | `has_internet` | `internet_service <> 'No'` | "Internet customer or not" is the cut that matters; DSL vs fiber stays in `internet_service` |
-- MAGIC | `add_on_count` | number of `Yes` across the six add-on services | Six semi-redundant Yes/No columns collapse into one engagement signal |
-- MAGIC | `avg_monthly_charge` | `total_charges / tenure_months` | Gives a understanding of how profitable each customer is |

-- COMMAND ----------

-- DBTITLE 1,1. Build gold_customer_churn
-- Creating goald schema (first run only)
CREATE SCHEMA IF NOT EXISTS telco_customer_churn.gold;

-- Creating gold table
CREATE OR REPLACE TABLE telco_customer_churn.gold.gold_customer_churn AS
SELECT
    s.*,
    CASE
        WHEN s.tenure_months <= 12 THEN '0-12'
        WHEN s.tenure_months <= 24 THEN '13-24'
        WHEN s.tenure_months <= 48 THEN '25-48'
        ELSE '49-72'
    END AS tenure_band,
    (s.internet_service <> 'No') AS has_internet,
      (CASE WHEN s.online_security = 'Yes' THEN 1 ELSE 0 END)
    + (CASE WHEN s.online_backup = 'Yes' THEN 1 ELSE 0 END)
    + (CASE WHEN s.device_protection = 'Yes' THEN 1 ELSE 0 END)
    + (CASE WHEN s.tech_support = 'Yes' THEN 1 ELSE 0 END)
    + (CASE WHEN s.streaming_tv = 'Yes' THEN 1 ELSE 0 END)
    + (CASE WHEN s.streaming_movies = 'Yes' THEN 1 ELSE 0 END) AS add_on_count,
    CASE
        WHEN s.tenure_months > 0 THEN ROUND(s.total_charges / s.tenure_months, 2)
        ELSE NULL
    END AS avg_monthly_charge
FROM telco_customer_churn.silver.silver_customer_churn AS s;

SELECT * FROM telco_customer_churn.gold.gold_customer_churn limit 5;

-- COMMAND ----------

-- DBTITLE 1,2. Segment aggregates
-- MAGIC %md
-- MAGIC ## 2. `gold_churn_by_segment`
-- MAGIC
-- MAGIC A great way to get insigts is by segmenting the table. As this part quickly became complicated I took help from AI.

-- COMMAND ----------

-- DBTITLE 1,2. Build gold_churn_by_segment
-- Creating gold segemnt  table
CREATE OR REPLACE TABLE telco_customer_churn.gold.gold_churn_by_segment AS
WITH per_customer AS (
    SELECT * FROM telco_customer_churn.gold.gold_customer_churn
),
segmented AS (
    -- Long format: stack every dimension into segment_type / segment_value
    SELECT 'contract' AS segment_type, 
        contract_type AS segment_value, 
        churned, 
        monthly_charges, 
        tenure_months 
    FROM per_customer
    UNION ALL 
    SELECT 'payment_method', 
        payment_method, 
        churned, 
        monthly_charges, 
        tenure_months 
    FROM per_customer
    UNION ALL 
    SELECT 'payment_mode', 
        CASE 
            WHEN automatic_payment THEN 'Automatic' ELSE 'Manual' 
        END, 
        churned, 
        monthly_charges, 
        tenure_months 
    FROM per_customer
    UNION ALL 
    SELECT 'internet_service', 
        internet_service, 
        churned, 
        monthly_charges, 
        tenure_months 
    FROM per_customer
    UNION ALL 
    SELECT 'tenure_band', 
        tenure_band, 
        churned, 
        monthly_charges, 
        tenure_months
    FROM per_customer
    UNION ALL 
    SELECT 'gender', 
        gender, churned, 
        monthly_charges, 
        tenure_months 
    FROM per_customer
    UNION ALL 
    SELECT 'senior_citizen', 
        CASE 
            WHEN senior_citizen THEN 'Senior citizen' ELSE 'Not senior' 
        END, 
        churned, 
        monthly_charges, 
        tenure_months 
    FROM per_customer
    UNION ALL 
    SELECT 'partner', 
        CASE
            WHEN has_partner THEN 'Has partner' ELSE 'No partner' 
        END, 
        churned, 
        monthly_charges, 
        tenure_months 
    FROM per_customer
    UNION ALL 
    SELECT 'dependents', 
        CASE 
            WHEN has_dependents THEN 'Has dependents' ELSE 'No dependents' 
        END, 
        churned, 
        monthly_charges, 
        tenure_months 
    FROM per_customer
),
aggregated AS (
    SELECT
        segment_type,
        segment_value,
        COUNT(*)                                                         AS customer_count,
        ROUND(AVG(tenure_months), 1)                                     AS avg_tenure_months,
        ROUND(AVG(monthly_charges), 2)                                   AS avg_monthly_charges,
        ROUND(SUM(monthly_charges), 2)                                   AS total_monthly_revenue,
        SUM(CASE WHEN churned THEN 1 ELSE 0 END)                          AS churned_count,
        ROUND(100 * AVG(CASE WHEN churned THEN 1.0 ELSE 0.0 END), 1)     AS churn_rate_pct,
        ROUND(SUM(CASE WHEN churned THEN monthly_charges ELSE 0.0 END), 2) AS lost_monthly_revenue
    FROM segmented
    GROUP BY segment_type, segment_value
),
totals AS (
    SELECT
        COUNT(*) AS all_customers,
        ROUND(SUM(CASE WHEN churned THEN monthly_charges ELSE 0.0 END), 2) AS all_lost_revenue
    FROM per_customer
)
SELECT
    a.segment_type,
    a.segment_value,
    a.customer_count,
    ROUND(100.0 * a.customer_count / t.all_customers, 1)       AS pct_of_customer_base,
    a.churned_count,
    a.churn_rate_pct,
    a.avg_tenure_months,
    a.avg_monthly_charges,
    a.total_monthly_revenue,
    a.lost_monthly_revenue,
    ROUND(100.0 * a.lost_monthly_revenue / t.all_lost_revenue, 1) AS pct_of_lost_monthly_revenue
FROM aggregated AS a
CROSS JOIN totals AS t
ORDER BY segment_type, churn_rate_pct DESC;

SELECT DISTINCT * FROM telco_customer_churn.gold.gold_churn_by_segment-- LIMIT 5

-- COMMAND ----------

-- DBTITLE 1,3. Validation
-- MAGIC %md
-- MAGIC ## 3. Validation: gold vs silver

-- COMMAND ----------

-- DBTITLE 1,3. Gold vs silver totals
-- Validation
SELECT
    (SELECT COUNT(*) FROM telco_customer_churn.silver.silver_customer_churn)                              AS silver_rows,
    (SELECT COUNT(*) FROM telco_customer_churn.gold.gold_customer_churn)                                 AS gold_rows,
    (SELECT COUNT(*) FROM telco_customer_churn.silver.silver_customer_churn WHERE churned)                AS silver_churned,
    (SELECT COUNT(*) FROM telco_customer_churn.gold.gold_customer_churn WHERE churned)                   AS gold_churned,
    (SELECT ROUND(SUM(monthly_charges), 1) FROM telco_customer_churn.silver.silver_customer_churn)      AS silver_monthly_revenue,
    (SELECT ROUND(SUM(monthly_charges), 1) FROM telco_customer_churn.gold.gold_customer_churn)           AS gold_monthly_revenue,
    (SELECT COUNT(*) FROM telco_customer_churn.gold.gold_customer_churn
     WHERE avg_monthly_charge IS NULL AND tenure_months > 0)                                            AS bad_avg_monthly_charge

-- COMMAND ----------

-- DBTITLE 1,4. Insight: churn drivers
-- MAGIC %md
-- MAGIC ## 4. Insight: churn drivers
-- MAGIC
-- MAGIC Which segments actually churn? Ranked by churn rate (filter out where customer_count >= 100).

-- COMMAND ----------

-- DBTITLE 1,4. Churn drivers ranked
-- Churn drivers
SELECT
    segment_type,
    segment_value,
    customer_count,
    churn_rate_pct,
    avg_tenure_months,
    avg_monthly_charges
FROM telco_customer_churn.gold.gold_churn_by_segment
WHERE customer_count >= 100
ORDER BY churn_rate_pct DESC
LIMIT 15

-- COMMAND ----------

-- DBTITLE 1,4. Takeaway: churn drivers
-- MAGIC %md
-- MAGIC Churn concentrates in customers with **weak commitment and short tenure**:
-- MAGIC
-- MAGIC * **Tenure 0–12 months: 47.4% churn**: nearly half of all new customers leave within a year; by 25–48 months churn has halved to 20.4%.
-- MAGIC * **Electronic check: 45.3% churn**, the worst payment method, customers on automatic payment modes churn at 16.0%.
-- MAGIC * **Month-to-month contracts: 42.7% churn**: versus 11.3% on one-year and 2.8% on two-year contracts
-- MAGIC * **Fiber optic: 41.9% churn**

-- COMMAND ----------

-- DBTITLE 1,5. Insight: revenue impact
-- MAGIC %md
-- MAGIC ## 5. Insight: revenue impact of churn
-- MAGIC
-- MAGIC Segments ranked by monthly revenue lost, with each segments share of all lost revenue company-wide.

-- COMMAND ----------

-- DBTITLE 1,5. Revenue impact ranked
-- Revenue impact
SELECT
    segment_type,
    segment_value,
    customer_count,
    churn_rate_pct,
    lost_monthly_revenue,
    pct_of_lost_monthly_revenue
FROM telco_customer_churn.gold.gold_churn_by_segment
WHERE customer_count >= 100
ORDER BY lost_monthly_revenue DESC
LIMIT 15

-- COMMAND ----------

-- DBTITLE 1,5. Takeaway: revenue impact
-- MAGIC %md
-- MAGIC **Takeaway.** Churn rate and lost revenue tell the same story here but the revenue lost shows how concentrated it is:

-- COMMAND ----------

-- DBTITLE 1,8. All segment-pair combos intro
-- MAGIC %md
-- MAGIC ## 6. Insight: comparing **all** segment combinations
-- MAGIC
-- MAGIC This table generalizes: **every combination of values from any two different segment types**.
-- MAGIC
-- MAGIC This script I also use AI as it became quite complicated.

-- COMMAND ----------

-- DBTITLE 1,8. Build gold_churn_by_segment_pair
-- Generic pairwise combo table: one row per (segment_value_1 x segment_value_2) combination
-- across all pairs of different segment types. Same stacking logic as gold_churn_by_segment.
CREATE OR REPLACE TABLE telco_customer_churn.gold.gold_churn_by_segment_pair AS
WITH segmented AS (
    SELECT customer_id, 'contract' AS segment_type, contract_type AS segment_value, churned, monthly_charges
    FROM telco_customer_churn.gold.gold_customer_churn
    UNION ALL
    SELECT customer_id, 'payment_method', payment_method, churned, monthly_charges FROM telco_customer_churn.gold.gold_customer_churn
    UNION ALL
    SELECT customer_id, 'payment_mode', CASE WHEN automatic_payment THEN 'Automatic' ELSE 'Manual' END, churned, monthly_charges FROM telco_customer_churn.gold.gold_customer_churn
    UNION ALL
    SELECT customer_id, 'internet_service', internet_service, churned, monthly_charges FROM telco_customer_churn.gold.gold_customer_churn
    UNION ALL
    SELECT customer_id, 'tenure_band', tenure_band, churned, monthly_charges FROM telco_customer_churn.gold.gold_customer_churn
    UNION ALL
    SELECT customer_id, 'gender', gender, churned, monthly_charges FROM telco_customer_churn.gold.gold_customer_churn
    UNION ALL
    SELECT customer_id, 'senior_citizen', CASE WHEN senior_citizen THEN 'Senior citizen' ELSE 'Not senior' END, churned, monthly_charges FROM telco_customer_churn.gold.gold_customer_churn
    UNION ALL
    SELECT customer_id, 'partner', CASE WHEN has_partner THEN 'Has partner' ELSE 'No partner' END, churned, monthly_charges FROM telco_customer_churn.gold.gold_customer_churn
    UNION ALL
    SELECT customer_id, 'dependents', CASE WHEN has_dependents THEN 'Has dependents' ELSE 'No dependents' END, churned, monthly_charges FROM telco_customer_churn.gold.gold_customer_churn
),
pairs AS (
    SELECT
        a.segment_type AS segment_type_1, a.segment_value AS segment_value_1,
        b.segment_type AS segment_type_2, b.segment_value AS segment_value_2,
        a.churned, a.monthly_charges
    FROM segmented a
    JOIN segmented b
      ON a.customer_id = b.customer_id
     AND a.segment_type < b.segment_type
    -- payment_mode is derived from payment_method: that pair adds no information
    WHERE NOT (a.segment_type = 'payment_method' AND b.segment_type = 'payment_mode')
),
totals AS (
    -- Company-wide lost monthly revenue: the honest denominator (each customer counted once)
    SELECT SUM(CASE WHEN churned THEN monthly_charges ELSE 0.0 END) AS all_lost_revenue
    FROM telco_customer_churn.gold.gold_customer_churn
)
SELECT
    segment_type_1,
    segment_value_1,
    segment_type_2,
    segment_value_2,
    COUNT(*)                                                          AS customer_count,
    SUM(CASE WHEN churned THEN 1 ELSE 0 END)                         AS churned_count,
    ROUND(100 * AVG(CASE WHEN churned THEN 1.0 ELSE 0.0 END), 1)     AS churn_rate_pct,
    ROUND(AVG(monthly_charges), 2)                                    AS avg_monthly_charges,
    ROUND(SUM(CASE WHEN churned THEN monthly_charges ELSE 0 END), 2) AS lost_monthly_revenue,
    -- Share of company-wide lost monthly revenue (not of this table's total, which double-counts)
    ROUND(100 * SUM(CASE WHEN p.churned THEN p.monthly_charges ELSE 0 END)
          / t.all_lost_revenue, 1)                                    AS pct_of_lost_monthly_revenue
FROM pairs AS p
CROSS JOIN totals AS t
GROUP BY 1, 2, 3, 4, t.all_lost_revenue;

-- COMMAND ----------

-- DBTITLE 1,8. Riskiest combos ranked
-- Riskiest combinations: ranked by churn rate (>= 100 customers to stay decision-relevant)
SELECT
    segment_type_1, segment_value_1, segment_type_2, segment_value_2,
    customer_count, churn_rate_pct, avg_monthly_charges,
    lost_monthly_revenue, pct_of_lost_monthly_revenue
FROM telco_customer_churn.gold.gold_churn_by_segment_pair
WHERE customer_count >= 100
ORDER BY churn_rate_pct DESC, lost_monthly_revenue DESC
LIMIT 12

-- COMMAND ----------

-- DBTITLE 1,8. Costliest combos ranked
-- Costliest combinations: ranked by monthly revenue lost (>= 100 customers)
SELECT
    segment_type_1, segment_value_1, segment_type_2, segment_value_2,
    customer_count, churn_rate_pct, avg_monthly_charges,
    lost_monthly_revenue, pct_of_lost_monthly_revenue
FROM telco_customer_churn.gold.gold_churn_by_segment_pair
WHERE customer_count >= 100
ORDER BY lost_monthly_revenue DESC
LIMIT 12

-- COMMAND ----------

-- DBTITLE 1,8. Takeaway: all pairs
-- MAGIC %md
-- MAGIC **AI helped takeaway.** All 245 combinations are now comparable in one table. Two different "worsts" emerge depending on the question:
-- MAGIC
-- MAGIC * **Riskiest combos (churn rate):** newness compounds with everything: **fiber × 0–12 month tenure churns at 69.9%** (645 of 923), senior citizen × 0–12 at 67.8%, electronic check × 0–12 at 62.0%. Month-to-month × fiber is "only" 54.6% but on a much larger pool (2,128).
-- MAGIC * **Costliest combos (lost revenue):** cost needs a *big pool* as well as a high rate: **month-to-month × no-dependents is actually #1 at $102,533/month** (3,086 customers at 45.2%), narrowly ahead of month-to-month × fiber ($100,482/month at 54.6%) and no-dependents × fiber ($96,265/month).
-- MAGIC * Note the pattern in the cost ranking: large "neutral" segments (no dependents, not senior, manual payment) pair with the real drivers to top the list: because they multiply the driver's exposure, not because they drive churn themselves.
-- MAGIC
-- MAGIC Validation: each of the 35 type pairs sums back to 7,043 customers, 1,869 churned and $139,130.85 lost per month.

-- COMMAND ----------

-- DBTITLE 1,7. Combo cost intro
-- MAGIC %md
-- MAGIC ## 7. Contract_type × internet_service combination in deeepth insight
-- MAGIC
-- MAGIC

-- COMMAND ----------

-- DBTITLE 1,7. Build gold_churn_combo_contract_internet
CREATE OR REPLACE TABLE telco_customer_churn.gold.gold_churn_combo_contract_internet AS
SELECT
    contract_type,
    internet_service,
    COUNT(*)                                                         AS customer_count,
    SUM(CASE WHEN churned THEN 1 ELSE 0 END)                        AS churned_count,
    ROUND(100 * AVG(CASE WHEN churned THEN 1.0 ELSE 0.0 END), 1)    AS churn_rate_pct,
    ROUND(AVG(monthly_charges), 2)                                   AS avg_monthly_charges,
    ROUND(SUM(CASE WHEN churned THEN monthly_charges ELSE 0 END), 2) AS lost_monthly_revenue,
    ROUND(100 * SUM(CASE WHEN churned THEN monthly_charges ELSE 0 END)
          / SUM(SUM(CASE WHEN churned THEN monthly_charges ELSE 0 END)) OVER (), 1) AS pct_of_lost_monthly_revenue
FROM telco_customer_churn.gold.gold_customer_churn
GROUP BY contract_type, internet_service;

SELECT * FROM telco_customer_churn.gold.gold_churn_combo_contract_internet

-- COMMAND ----------

-- DBTITLE 1,7. Combos ranked by cost
-- Combos ranked by monthly revenue lost
SELECT
    contract_type,
    internet_service,
    customer_count,
    churned_count,
    churn_rate_pct,
    avg_monthly_charges,
    lost_monthly_revenue,
    pct_of_lost_monthly_revenue
FROM telco_customer_churn.gold.gold_churn_combo_contract_internet
ORDER BY lost_monthly_revenue DESC

-- COMMAND ----------

-- DBTITLE 1,Summary
-- MAGIC %md
-- MAGIC ## Summary: what the gold layer says
-- MAGIC
-- MAGIC The 26.5% overall churn rate hides a very concentrated problem:
-- MAGIC
-- MAGIC 1. **Who churns:** new (0–12 month), month-to-month, fiber, electronic-check customers: each around 42–47%.
-- MAGIC 2. **What it costs:** month-to-month contracts alone carry 86.9% of the ~$139K/month lost revenue.
-- MAGIC 3. **Where to act:** the month-to-month × fiber overlap (54.6% churn) is the priority: highest rate, highest monthly charges, no contractual lock-in.
-- MAGIC
-- MAGIC The gold tables `gold_customer_churn` (customer grain), `gold_churn_by_segment` (segment grain), `gold_churn_combo_contract_internet` (contract × internet) and `gold_churn_by_segment_pair` (all 245 two-segment combinations) are now the single source a dashboard or a churn classifier would build on.
