# Analytical Data Model

The SQL layer reconstructs effective subscription-month state and aggregates it to customer-month MRR. Movement classification compares opening and closing customer MRR. Payment records remain separate from recurring revenue. Cohort membership is based on first observed positive MRR.

## Intended Power BI relationships

| Dimension | Fact | Join key |
|---|---|---|
| Dim_Month | Fact_Customer_MRR | revenue_month |
| Dim_Month | Fact_Subscription_Monthly | revenue_month |
| Dim_Month | Fact_Payment | revenue_month |
| Dim_Customer | Fact_Customer_MRR | customer_id |
| Dim_Customer | Fact_Subscription_Monthly | customer_id |
| Dim_Customer | Fact_Payment | customer_id |
| Dim_Customer | Fact_Customer_Cohort | customer_id |
| Dim_Plan | Fact_Subscription_Monthly | plan_id |

Use one-to-many relationships and single-direction filtering from dimension to fact. Confirm actual relationship names and cohort time relationship in the PBIX model screenshot. Cohort month and observation month are distinct roles; a reporting-month filter must not inadvertently erase lifecycle history. Do not add an ambiguous second active time path.

Plan filters are supported by subscription-grain measures, not automatically by customer-level retention or payment measures. The two SQL aggregate benchmarks are for reconciliation rather than fact-to-fact relationships.

## DAX design

Snapshot measures use the latest month in the applicable filter context; flow measures aggregate across selected months. Plan share removes the plan filter from its denominator while retaining other applicable filters. Customer segment shares must remove the relevant segment filter without discarding unrelated context. Retention uses opening customer/revenue denominators, not arithmetic averages of displayed percentages.

The report deliberately distinguishes reporting-month snapshots from historical trend visuals. See the model screenshot and PBIX for implemented relationships and interaction settings.
