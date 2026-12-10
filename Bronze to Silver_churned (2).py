# Databricks notebook source
# MAGIC %md
# MAGIC # About data:
# MAGIC
# MAGIC ### Size & outcome
# MAGIC 7,043 customers, 21 columns
# MAGIC 26.5% have churned (1,869 customers)
# MAGIC
# MAGIC ### Identity: 
# MAGIC customerID (unique key like "7590-VHVEG")
# MAGIC
# MAGIC ### Demographics: 
# MAGIC gender (Male/Female), SeniorCitizen (0/1 flag), Partner, Dependents (Yes/No)
# MAGIC
# MAGIC ### Tenure: 
# MAGIC months with the company, 0–72, avg 32.4
# MAGIC
# MAGIC ### Services: 
# MAGIC PhoneService, MultipleLines, InternetService (DSL / Fiber optic / No), plus add-ons (OnlineSecurity, OnlineBackup, DeviceProtection, TechSupport, StreamingTV, StreamingMovies), these show "No internet service" when there's no internet
# MAGIC
# MAGIC ### Account: 
# MAGIC Contract (Month-to-month / One year / Two year), PaperlessBilling, PaymentMethod (4 types)
# MAGIC
# MAGIC ### Charges: 
# MAGIC MonthlyCharges ($18.25–$118.75, avg $64.76) and TotalCharges — note TotalCharges is stored as string, with 11 blank values (new customers with tenure 0), so cast it and handle blanks before aggregating

# COMMAND ----------

# MAGIC %sql
# MAGIC Select * from telco_customer_churn.ibm_data.customer_churn limit 5

# COMMAND ----------

# DBTITLE 1,Bronze → Silver: customer_churn
# MAGIC %md
# MAGIC # Bronze → Silver: customer_churn
# MAGIC
# MAGIC Cleans the bronze table `telco_customer_churn.ibm_data.customer_churn` (IBM Telco customer churn dataset, one row per customer) and writes it to the silver table `telco_customer_churn.silver.silver_customer_churn`. The whole pipeline is written in SQL, the transform and write are a single `CREATE OR REPLACE TABLE ... AS SELECT`.
# MAGIC
# MAGIC The bronze data is already fairly clean, so the silver layer focuses on **conformance** rather than repair:
# MAGIC
# MAGIC | # | Change | Why |
# MAGIC | --- | --- | --- |
# MAGIC | 1 | `TotalCharges` string → `double` (cast) | Stored as text in bronze, unusable for math/aggregation |
# MAGIC | 2 | Blank `TotalCharges` → `0.0` | The 11 blank rows are brand-new customers (`tenure = 0`) with nothing billed yet |
# MAGIC | 3 | `PaymentMethod` split into `payment_method` + `automatic_payment` | The bronze value mixes the instrument with whether it is automatic (e.g. "Bank transfer (automatic)") |
# MAGIC | 4 | `SeniorCitizen` 0/1, `Partner`, `Dependents`, `PhoneService`, `PaperlessBilling`, `Churn` → booleans | Consistent, typed binary flags |
# MAGIC | 5 | Column names → `snake_case` | Naming convention for the silver layer |

# COMMAND ----------

# DBTITLE 1,1. Load bronze & data quality checks
# MAGIC %md
# MAGIC ## 1. Load bronze & data quality checks
# MAGIC
# MAGIC Read the bronze table and profile the known weak spots before transforming:
# MAGIC
# MAGIC * `TotalCharges` is a **string** — are there blank values, and do they line up with `tenure = 0`?
# MAGIC * `PaymentMethod` — how many distinct values, and how do the "(automatic)" variants distribute?

# COMMAND ----------

# DBTITLE 1,1. Bronze data quality profile
# MAGIC %sql
# MAGIC -- One-row profile of the data quality issues we care about
# MAGIC SELECT
# MAGIC     COUNT(*) AS total_rows,
# MAGIC     COUNT(DISTINCT customerID) AS distinct_customer_ids,
# MAGIC     SUM(CASE 
# MAGIC             WHEN TRIM(COALESCE(TotalCharges, '')) = ''
# MAGIC             THEN 1 ELSE 0 
# MAGIC         END
# MAGIC     ) AS blank_total_charges,
# MAGIC     SUM(CASE 
# MAGIC             WHEN TRIM(COALESCE(TotalCharges, '')) = ''  
# MAGIC             AND tenure = 0 
# MAGIC             THEN 1 ELSE 0 
# MAGIC         END
# MAGIC     ) AS blank_and_tenure_zero,
# MAGIC     COUNT(DISTINCT PaymentMethod) AS distinct_payment_methods
# MAGIC FROM telco_customer_churn.ibm_data.customer_churn

# COMMAND ----------

# MAGIC %sql
# MAGIC select distinct paymentMethod from telco_customer_churn.ibm_data.customer_churn

# COMMAND ----------

# DBTITLE 1,1. Bronze PaymentMethod distribution
# MAGIC %sql
# MAGIC -- Distribution of PaymentMethod, the "(automatic)" suffix is what we will split out
# MAGIC SELECT
# MAGIC     PaymentMethod,
# MAGIC     COUNT(*) AS n,
# MAGIC     ROUND(100 * AVG(CASE WHEN Churn = 'Yes' THEN 1.0 ELSE 0.0 END), 1) AS churn_pct
# MAGIC FROM telco_customer_churn.ibm_data.customer_churn
# MAGIC GROUP BY PaymentMethod
# MAGIC ORDER BY n DESC

# COMMAND ----------

# DBTITLE 1,2. Transformations
# MAGIC %md
# MAGIC ## 2. Transformations (bronze → silver)
# MAGIC
# MAGIC All changes are type/naming conformance, no rows are dropped or filtered:
# MAGIC
# MAGIC 1. **`total_charges`**: cast `TotalCharges` (string) to `double`; blank values become `0.0` because they only occur for customers with `tenure = 0` (nothing billed yet).
# MAGIC 2. **`payment_method` + `automatic_payment`**: strip the `(automatic)` suffix from `PaymentMethod` to get the clean instrument name, and store whether the payment is automatic as a separate boolean.
# MAGIC 3. **Booleans**: `SeniorCitizen` (0/1) and the `Yes`/`No` columns become real booleans (`senior_citizen`, `has_partner`, `has_dependents`, `has_phone_service`, `paperless_billing`, `churned`).
# MAGIC 4. **`snake_case`** names throughout; `tenure` → `tenure_months`, `Contract` → `contract_type` for clarity.
# MAGIC 5. Categorical columns keep their raw values (including `No phone service` / `No internet service`), because those states are implied by `has_phone_service` / `internet_service` but are kept explicit here to preserve information.
# MAGIC
# MAGIC The transformation and write are a single `CREATE OR REPLACE TABLE ... AS SELECT` — no rows are dropped or filtered, and re-running the notebook simply rebuilds the silver table from the current bronze data.

# COMMAND ----------

# DBTITLE 1,2. Transformations: CREATE OR REPLACE TABLE AS SELECT
# MAGIC %sql
# MAGIC -- Idempotent schema creation (first run only)
# MAGIC CREATE SCHEMA IF NOT EXISTS telco_customer_churn.silver;
# MAGIC
# MAGIC -- Transform + write in one statement: rebuilds the silver table from current bronze on every run
# MAGIC CREATE OR REPLACE TABLE telco_customer_churn.silver.silver_customer_churn AS
# MAGIC SELECT
# MAGIC     customerID                                               AS customer_id,
# MAGIC     gender,
# MAGIC     (SeniorCitizen = 1)                                      AS senior_citizen,
# MAGIC     (Partner = 'Yes')                                         AS has_partner,
# MAGIC     (Dependents = 'Yes')                                     AS has_dependents,
# MAGIC     tenure                                                   AS tenure_months,
# MAGIC     (PhoneService = 'Yes')                                   AS has_phone_service,
# MAGIC     MultipleLines                                            AS multiple_lines,
# MAGIC     InternetService                                          AS internet_service,
# MAGIC     OnlineSecurity                                           AS online_security,
# MAGIC     OnlineBackup                                             AS online_backup,
# MAGIC     DeviceProtection                                         AS device_protection,
# MAGIC     TechSupport                                              AS tech_support,
# MAGIC     StreamingTV                                              AS streaming_tv,
# MAGIC     StreamingMovies                                          AS streaming_movies,
# MAGIC     Contract                                                 AS contract_type,
# MAGIC     (PaperlessBilling = 'Yes')                               AS paperless_billing,
# MAGIC     regexp_replace(PaymentMethod, '\\s*\\(automatic\\)', '') AS payment_method,
# MAGIC     (PaymentMethod LIKE '%(automatic)')                      AS automatic_payment,
# MAGIC     MonthlyCharges                                           AS monthly_charges,
# MAGIC     CASE WHEN TRIM(COALESCE(TotalCharges, '')) = ''
# MAGIC          THEN 0.0
# MAGIC          ELSE CAST(TotalCharges AS DOUBLE)
# MAGIC     END                                                      AS total_charges,
# MAGIC     (Churn = 'Yes')                                          AS churned
# MAGIC FROM telco_customer_churn.ibm_data.customer_churn;
# MAGIC
# MAGIC -- Quick look at the result
# MAGIC SELECT * FROM telco_customer_churn.silver.silver_customer_churn LIMIT 5;

# COMMAND ----------

# DBTITLE 1,3. Document the silver table
# MAGIC %md
# MAGIC ## 3. Write the silver table
# MAGIC
# MAGIC The `silver` schema and the table itself are created by the `CREATE SCHEMA IF NOT EXISTS` / `CREATE OR REPLACE TABLE` statements in section 2, so the notebook is re-runnable and always reflects the current bronze data.
# MAGIC
# MAGIC This section adds a `COMMENT ON TABLE` describing the lineage and transformations, so the silver table is self-documenting in Unity Catalog.

# COMMAND ----------

# DBTITLE 1,3. Document the silver table
# MAGIC %sql
# MAGIC COMMENT ON TABLE telco_customer_churn.silver.silver_customer_churn IS
# MAGIC 'Silver layer of the IBM telco customer churn dataset, derived from telco_customer_churn.ibm_data.customer_churn.
# MAGIC Changes: TotalCharges cast to double (blank values for tenure-0 customers set to 0.0); PaymentMethod split into
# MAGIC payment_method + automatic_payment; SeniorCitizen/Yes-No flags converted to booleans; column names standardized to snake_case.';
# MAGIC
# MAGIC DESCRIBE TABLE EXTENDED telco_customer_churn.silver.silver_customer_churn;

# COMMAND ----------

# DBTITLE 1,4. Validate silver against bronze
# MAGIC %md
# MAGIC ## 4. Validate silver against bronze
# MAGIC
# MAGIC Cross-checks computed by querying both tables directly:
# MAGIC
# MAGIC * Row counts and churned counts must match exactly
# MAGIC * `SUM(monthly_charges)` and `SUM(total_charges)` must match (blanks → `0.0` must not change totals)
# MAGIC * No NULLs in key columns; `payment_method` / `automatic_payment` must produce exactly 4 combinations

# COMMAND ----------

# DBTITLE 1,4. Bronze vs silver comparison
# MAGIC %sql
# MAGIC -- Bronze vs silver: rows, churned counts, and charge sums must all match
# MAGIC SELECT
# MAGIC     (SELECT COUNT(*) FROM telco_customer_churn.ibm_data.customer_churn)                                AS bronze_rows,
# MAGIC     (SELECT COUNT(*) FROM telco_customer_churn.silver.silver_customer_churn)                           AS silver_rows,
# MAGIC     (SELECT COUNT(*) FROM telco_customer_churn.ibm_data.customer_churn WHERE Churn = 'Yes')             AS bronze_churned,
# MAGIC     (SELECT COUNT(*) FROM telco_customer_churn.silver.silver_customer_churn WHERE churned)              AS silver_churned,
# MAGIC     (SELECT ROUND(SUM(MonthlyCharges), 2) FROM telco_customer_churn.ibm_data.customer_churn)            AS bronze_monthly_sum,
# MAGIC     (SELECT ROUND(SUM(monthly_charges), 2) FROM telco_customer_churn.silver.silver_customer_churn)     AS silver_monthly_sum,
# MAGIC     (SELECT ROUND(SUM(CAST(NULLIF(TRIM(TotalCharges), '') AS DOUBLE)), 2)
# MAGIC        FROM telco_customer_churn.ibm_data.customer_churn)                                               AS bronze_total_sum,
# MAGIC     (SELECT ROUND(SUM(total_charges), 2) FROM telco_customer_churn.silver.silver_customer_churn)        AS silver_total_sum;

# COMMAND ----------

# DBTITLE 1,4. Silver null & combination checks
# MAGIC %sql
# MAGIC -- Silver hygiene: no NULLs in key columns, payment split yields exactly 4 combinations
# MAGIC SELECT
# MAGIC     COUNT_IF(customer_id IS NULL)                                  AS null_customer_ids,
# MAGIC     COUNT_IF(total_charges IS NULL)                                AS null_total_charges,
# MAGIC     COUNT_IF(payment_method IS NULL OR automatic_payment IS NULL)  AS null_payment_fields,
# MAGIC     COUNT(DISTINCT payment_method, automatic_payment)             AS payment_combinations
# MAGIC FROM telco_customer_churn.silver.silver_customer_churn;

# COMMAND ----------

# DBTITLE 1,4. Silver payment split
# MAGIC %sql
# MAGIC -- The split payment columns, with churn rate per combination
# MAGIC SELECT
# MAGIC     payment_method,
# MAGIC     automatic_payment,
# MAGIC     COUNT(*)                                                          AS n,
# MAGIC     ROUND(100 * AVG(CASE WHEN churned THEN 1.0 ELSE 0.0 END), 1)     AS churn_pct
# MAGIC FROM telco_customer_churn.silver.silver_customer_churn
# MAGIC GROUP BY payment_method, automatic_payment
# MAGIC ORDER BY n DESC;