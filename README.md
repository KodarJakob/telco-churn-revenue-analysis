# Telco Customer Churn and Revenue Impact
**Which customer groups should a telecom provider investigate first to reduce churn-related revenue loss?**

I analyzed 7,043 customers using SQL in Databricks and built a Power BI report to connect customer churn with its revenue impact. The project follows the data from a raw customer table through cleaning, validation, segment analysis and a focused investigation of contract type and internet service.

**Month-to-month fiber customers represented 30.2% of the customer base and 72.2% of monthly charges associated with churn.** I selected this group for deeper investigation because it combines substantial revenue exposure with a specific service and contract that a retention team could address.

## Table of Contents 
- [Project Overview](#project-overview) 
- [Recommentations](#recommentations) 

## Key findings

| Finding | Result | Business interpretation |
| --- | --- | --- |
| Overall customer churn | 1,869 of 7,043 customers, or 26.5% | Establishes the baseline for segment comparisons. |
| Monthly charges associated with churn | $139,130.85, or 30.5% of all monthly charges in the snapshot | Customers who left accounted for a larger share of charges than of customers. |
| Month-to-month × fiber optic | 2,128 customers, 54.6% churn and $100,482 in monthly charges associated with churn | A concentrated group for retention investigation. |
| Month-to-month × no dependents | 3,086 customers, 45.2% churn and approximately $102,533 in monthly charges associated with churn | Ranked first by this revenue measure in the broader pairwise comparison. |
| Fiber optic × tenure of 0-12 months | 69.9% churn among 923 customers | Suggests investigating the early customer experience for fiber subscribers. |

## Why investigate month-to-month fiber customers?
I first examined individual segments, then combined contract type with internet service. To challenge that initial focus, I extended the SQL analysis to all pairs of nine segment dimensions, excluding payment method × payment mode because payment mode is derived from payment method. This produces 35 variable pairs.

Month-to-month customers without dependents had the largest revenue exposure. However, month-to-month fiber customers accounted for almost the same amount with **958 fewer customers.** Hence, with the industry in mind the Fiber and contract type also provide a concrete basis for testing a service or contract offer as that is areas where the company can make a change (whitch they can not do with customers without dependents).

This supports investigating the group. The expected benefit and cost of retaining customers still need to be measured through a controlled test.


## Data source and scope

The project uses the IBM Telco Customer Churn CSV, with **7,043 customer records and 21 original columns**. Each record describes one customer, including a churn label, services, account details and charges.

[View the source dataset in IBM's repository](https://github.com/IBM/telco-customer-churn-on-icp4d/blob/master/data/Telco-Customer-Churn.csv)

| Data category | Examples |
| --- | --- |
| Customer identifier | customerID |
| Demographics and household | Gender, senior citizen, partner, dependents |
| Customer tenure | Months with the company, ranging from 0 to 72 |
| Services | Internet service, phone service and service add-ons |
| Account | Contract type, paperless billing and payment method |
| Charges and outcome | MonthlyCharges, TotalCharges and Churn |

The analysis uses a single snapshot. The supplied CSV contains no calendar dates or customer event history, so a dated reporting period and month-by-month trends cannot be reconstructed.

<details>
<summary>Data columns</summary>

### Size & outcome
7,043 customers, 21 columns
26.5% have churned (1,869 customers)

### Identity: 
customerID (unique key like "7590-VHVEG")

### Demographics: 
gender (Male/Female), SeniorCitizen (0/1 flag), Partner, Dependents (Yes/No)

### Tenure: 
months with the company, 0-72, avg 32.4

### Services: 
PhoneService, MultipleLines, InternetService (DSL/Fiber optic/No), plus add-ons (OnlineSecurity, OnlineBackup, DeviceProtection, TechSupport, StreamingTV, StreamingMovies), these show "No internet service" when there's no internet

### Account: 
Contract (Month-to-month/One year/Two year), PaperlessBilling, PaymentMethod (4 types)

### Charges: 
MonthlyCharges ($18.25-$118.75, avg $64.76) and TotalCharges, note TotalCharges is stored as string, with 11 blank values (new customers with tenure 0), so cast it and handle blanks before aggregating

</details>

## Metric definitions

- **Churn rate** is the number of customers labeled as churned divided by the number of customers in the selected group.
- **Monthly charges associated with churn**, named `lost_monthly_revenue` in the SQL and displayed as monthly revenue lost in the report, is the sum of `MonthlyCharges` for customers labeled as churned. It measures the recurring charge value represented by those customers.
- **Share of revenue loss** divides a group's monthly charges associated with churn by the company-wide total of $139,130.85.
- **Share of customer base** divides the group's customer count by 7,043.

The revenue measure is a snapshot-based indicator of exposure. A time-based *Monthly Recurring Revenue* (MRR) churn or retention calculation would additionally require opening recurring revenue and dated customer activity.

Customer groups overlap across different segment dimensions and variable pairs. Compare individual groups independently. Summing every row of the segment or pairwise tables would count customers multiple times.

## Tools and workflow

| Tool | Use in this project |
| --- | --- |
| Databricks SQL | Data profiling, transformations, aggregate tables and reconciliation queries |
| Power BI and DAX | Interactive reporting, cards, percentages and customer comparisons |
| GitHub | Source notebooks and report screenshots |

Using **Medallion architecture**: The pipeline follows Bronze → Silver → Gold → Power BI.

### Data Modelling

A star schema was considered but not implemented for this project.
The dataset is a single snapshot with one row per customer and
contains all the information needed for the analysis.

Since the project focuses on a specific business problem and does
not involve historical data or multiple data sources, keeping
the data in one table was a simpler and more practical solution.

## Cleaning and validation
The *Bronze-to-Silver* notebook cleans and prepares the raw customer data for further analysis. 
Worth mentioning is that the data was pretty clean to begin with.

### Data cleaning:
- Converted TotalCharges from text to a numeric data type.
- Found 11 customers with missing TotalCharges and zero months of tenure. These values were set to 0.
- Split payment method into payment type and an automatic payment indicator.
- Converted binary values to booleans.
- Renamed columns using snake_case for consistency.

### Data validation:
- Compared row counts, churn counts and charge totals before and after the transformation.
- Checked for missing values.

All 7,043 customer records were retained, and no outliers were removed.

# LÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄGG IN LÄNK TILL BRONZE TO SILVER NOTE BOOK HÄÄÄÄÄÄR


## Gold tables

The Gold layer contains four tables created for customer churn analysis and Power BI reporting.

| Table | Description |
| --- | --- |
| `gold_customer_churn` | One row per customer, including tenure groups and service indicators. |
| `gold_churn_by_segment` | Customer counts, churn rates and revenue loss by individual segment. |
| `gold_churn_combo_contract_internet` | Churn rates and revenue loss by combinations of contract type and internet service. |
| `gold_churn_by_segment_pair` | Churn rates and revenue loss across 35 different pairs of customer variables. |

All Gold tables use `CREATE OR REPLACE TABLE`, making it easy to rebuild them from the underlying data.

Validation queries were used to check that customer counts, churn counts and charge totals match the Silver layer. Additional checks ensured that each segment dimension includes all customers without double counting.

# LÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄGG IN LÄNK TILL Silver TO GOLD NOTE BOOK HÄÄÄÄÄÄR



## SQL example

This query shows how the contract and internet-service investigation connects group size, churn rate and revenue exposure.

# NÅGON SQL QUERY HÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄR

## Power BI report

### Overview

Provides an overview of total customers, churn rate, monthly revenue lost and average monthly charges. A segment selector allows users to compare different customer groups and customers who churned versus those who stayed.

# BIIIIIIIIIIIIILLLLLDDD HÄÄÄÄÄÄÄÄR

### Segment insights

Compares customer segments based on churn rate, monthly revenue lost and the number of churned customers. The tenure chart shows how long churned customers had been with the company.
# BIIIIIIIIIIIIILLLLLDDD HÄÄÄÄÄÄÄÄR

### Contract and internet-service investigation

Compares all nine combinations of contract type and internet service to identify customer groups with high churn rates and revenue loss.

The report highlights month-to-month fiber optic customers, showing their share of the total customer base and monthly revenue lost to churn.

# BIIIIIIIIIIIIILLLLLDDD HÄÄÄÄÄÄÄÄR

## Recommendations

Based on the findings, the company should prioritize investigating churn among month-to-month fiber optic customers.

A potential next step would be to test a retention offer that encourages these customers to switch to longer-term contracts. An A/B test could be used to evaluate whether the offer reduces churn compared to a control group.

The results should be evaluated based on customer retention, retained revenue, campaign costs and profitability.

Customer feedback could also help determine whether customers are leaving due to pricing, service quality or other factors.

## Limitations and additional data

- **Correlation vs. causation:** The analysis identifies patterns associated with churn but does not explain why customers leave.
- **Historical data:** The dataset contains a single snapshot, making it impossible to analyze churn trends over time.
- **Customer feedback:** Cancellation reasons, customer satisfaction and support interactions could provide a better understanding of why customers leave.
- **Retention costs:** Campaign costs, discounts and profit margins are not available, making it difficult to evaluate the profitability of retention offers.
- **Revenue history:** Customer signup dates, cancellation dates and historical monthly revenue would enable cohort analysis and MRR churn calculations.
- **Market conditions:** Competitor pricing, offers and geographical information could provide additional context.

## Reproducing the analysis

1. Download the IBM Telco Customer Churn dataset linked above.
2. Load the CSV into Databricks as `telco_customer_churn.ibm_data.customer_churn`. Keep `TotalCharges` as text during ingestion.
3. Import and run `notebooks/01_bronze_to_silver.py` to clean and transform the raw data. Although exported as a Python file, the notebook uses SQL through `%sql`.
4. Import and run `notebooks/02_silver_to_gold.sql` to create the analytical tables.
5. Review the validation queries to verify data quality and consistency.
6. Connect Power BI to the Gold tables using your Databricks connection and credentials.

The source notebooks contain the data transformations, validation checks and analytical SQL queries. The screenshots above showcase the final Power BI report.

## Author

**Jakob Hasselqvist Haglund**














## About data
### Size & outcome
7,043 customers, 21 columns
26.5% have churned (1,869 customers)

### Identity: 
customerID (unique key like "7590-VHVEG")

### Demographics: 
gender (Male/Female), SeniorCitizen (0/1 flag), Partner, Dependents (Yes/No)

### Tenure: 
months with the company, 0-72, avg 32.4

### Services: 
PhoneService, MultipleLines, InternetService (DSL/Fiber optic/No), plus add-ons (OnlineSecurity, OnlineBackup, DeviceProtection, TechSupport, StreamingTV, StreamingMovies), these show "Yes", "No" and "No internet service" when there's no internet

### Account: 
Contract (Month-to-month/One year/Two year), PaperlessBilling, PaymentMethod (4 types)

### Charges: 
MonthlyCharges ($18.25-$118.75, avg $64.76) and TotalCharges

## Data cleaning
Project


## Data Analysis



Include some interesting code:

```sql
SELECT * from TEST
```

## Result

The analysis results are summarized as following:

## Recommentations
Data to gather:
- geografiskt område eller vilken konkurrent kunden gick till behöver du uppgifter om plats respektive ny leverantör. Detsamma gäller bransch och företagsstorlek.
- För att skilja en frivillig uppsägning från exempelvis en misslyckad betalning behöver du uppsägningsorsaker eller betalningshistorik.
- daterade kunduppgifter från före uppsägningen och en senare period där du kan kontrollera utfallet. Då kan man förutspå vilka kunder som kommer att lämna. Denna rapport kan bara beskriva observerat kundtapp.

Rekommendation idag är att fokusera på kundgrupp... för att behålla den kundgruppen kan man ge erbjudanden och testa vidare med en A och B jämförelse.



## Limitations 
The data is only during one month with no dates bind to the customer (with that tyop of data you can do better conclustions

Budget was to small and i hade to take away outlieyers 

## References 

