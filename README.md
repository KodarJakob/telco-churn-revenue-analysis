# telco-churn-revenue-analysis
Analyzed churn across 7,043 telecom customers using Databricks SQL and Power BI. Month-to-month fiber customers made up 30.2% of the customer base and accounted for 72.2% of monthly revenue lost to churn.


## Table of Contents 
- [Project Overview](#project-overview) 
- [Recommentations](#recommentations) 

## Project Overview


## Data source 
frågor att svara på om datan:
- Sources,
- observations,
- target,
- period,
- limitations

## Tools
- test
- testhjej
- Databricks
- SSMS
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
MonthlyCharges ($18.25–$118.75, avg $64.76) and TotalCharges — note TotalCharges is stored as string, with 11 blank values (new customers with tenure 0), so cast it and handle blanks before aggregating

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

1. SQL W3

bild från yt video: https://www.youtube.com/watch?v=xXIIPsjMHI4

<img width="602" height="433" alt="image" src="https://github.com/user-attachments/assets/dc2dc57b-9fa9-45e9-8bbe-08de79463f61" />


https://www.youtube.com/watch?v=qnwXlqgAsGY

