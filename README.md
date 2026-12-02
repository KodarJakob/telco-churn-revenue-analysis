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
| Fiber optic × tenure of 0–12 months | 69.9% churn among 923 customers | Suggests investigating the early customer experience for fiber subscribers. |

## Data source 
frågor att svara på om datan:
- Sources
https://github.com/IBM/telco-customer-churn-on-icp4d/blob/master/data/Telco-Customer-Churn.csv?utm_source=chatgpt.com
- Observations
- Target
- Period
- Limitations

## Tools
- SQL
- Databricks
- Power BI

## About data
### Size & outcome
7,043 customers, 21 columns
26.5% have churned (1,869 customers)

### Identity: 
customerID (unique key like "7590-VHVEG")

### Demographics: 
gender (Male/Female), SeniorCitizen (0/1 flag), Partner, Dependents (Yes/No)

### Tenure: 
months with the company, 0–72, avg 32.4

### Services: 
PhoneService, MultipleLines, InternetService (DSL / Fiber optic / No), plus add-ons (OnlineSecurity, OnlineBackup, DeviceProtection, TechSupport, StreamingTV, StreamingMovies), these show "Yes", "No" and "No internet service" when there's no internet

### Account: 
Contract (Month-to-month / One year / Two year), PaperlessBilling, PaymentMethod (4 types)

### Charges: 
MonthlyCharges ($18.25–$118.75, avg $64.76) and TotalCharges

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
Budget was to small and i hade to take away outlieyers 

## References 

