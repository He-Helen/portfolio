# Data Dictionary

## Source entities

Customers (customer identity and segment attributes); plans (pricing); subscriptions (contract and lifecycle); subscription_events (effective changes); payments (payment outcomes). Source schema can be inspected in SQLite using `PRAGMA table_info(table_name);`.

## BI exports

Amounts are USD unless the field ends in `_cents`; percentage fields in SQL exports use percentage points (e.g. 98.13), while DAX percentage measures generally use decimal ratios. Flags are 0/1. Dates use ISO strings.

### bi_dim_customer

Grain: One customer. Rows: 5,000.

| Field | Meaning / representation |
|---|---|
| `customer_id` | Customer id |
| `signup_date` | Signup date |
| `signup_month` | Signup month |
| `region` | Region |
| `acquisition_channel` | Acquisition channel |
| `company_size` | Company size |

### bi_dim_month

Grain: One reporting month. Rows: 22.

| Field | Meaning / representation |
|---|---|
| `revenue_month` | Reporting month (YYYY-MM) |
| `month_start` | Month start |
| `month_end` | Month end |
| `year` | Year |
| `month_number` | Month number |
| `quarter` | Quarter |
| `month_sort_key` | Month sort key |

### bi_dim_plan

Grain: One plan. Rows: 4.

| Field | Meaning / representation |
|---|---|
| `plan_id` | Plan id |
| `plan_name` | Plan name |
| `monthly_price` | Monthly price (USD) |
| `annual_price` | Annual price (USD) |
| `annual_normalized_mrr` | Annual list price divided by 12 |
| `annual_discount_pct` | Discount versus 12 monthly list prices, ×100 |

### bi_fact_cohort_retention

Grain: One cohort and observable lifecycle month. Rows: 252.

| Field | Meaning / representation |
|---|---|
| `cohort_month` | First observed positive-MRR month |
| `observation_month` | Observed calendar month |
| `month_index` | Months elapsed since cohort entry |
| `cohort_size` | Cohort size |
| `retained_customers` | Retained customers |
| `retention_pct` | Active original cohort members divided by cohort size, ×100 |

### bi_fact_customer_cohort

Grain: One customer and observable lifecycle month. Rows: 64,572.

| Field | Meaning / representation |
|---|---|
| `customer_id` | Customer id |
| `cohort_month` | First observed positive-MRR month |
| `observation_month` | Observed calendar month |
| `month_index` | Months elapsed since cohort entry |
| `cohort_customer_flag` | Cohort customer flag (0/1 indicator) |
| `retained_customer_flag` | Retained customer flag (0/1 indicator) |
| `customer_mrr` | Customer mrr (USD) |

### bi_fact_customer_mrr

Grain: One customer and reporting month with a movement or active state. Rows: 63,835.

| Field | Meaning / representation |
|---|---|
| `revenue_month` | Reporting month (YYYY-MM) |
| `customer_id` | Customer id |
| `starting_mrr_cents` | Starting mrr cents (cents) |
| `ending_mrr_cents` | Ending mrr cents (cents) |
| `mrr_change_cents` | Mrr change cents (cents) |
| `starting_mrr` | Starting mrr (USD) |
| `ending_mrr` | Ending mrr (USD) |
| `mrr_change` | Mrr change (USD) |
| `movement_type` | Customer-level MRR movement category |
| `starting_customer_flag` | Starting customer flag (0/1 indicator) |
| `ending_customer_flag` | Ending customer flag (0/1 indicator) |
| `retained_customer_flag` | Retained customer flag (0/1 indicator) |
| `churned_customer_flag` | Churned customer flag (0/1 indicator) |
| `new_customer_flag` | New customer flag (0/1 indicator) |
| `reactivated_customer_flag` | Reactivated customer flag (0/1 indicator) |
| `new_mrr` | New mrr (USD) |
| `reactivation_mrr` | Reactivation mrr (USD) |
| `churn_mrr` | Churn mrr (USD) |
| `contraction_mrr` | Contraction mrr (USD) |
| `expansion_mrr` | Expansion mrr (USD) |

### bi_fact_payment

Grain: One payment record. Rows: 45,000.

| Field | Meaning / representation |
|---|---|
| `payment_id` | Payment id |
| `subscription_id` | Subscription id |
| `customer_id` | Customer id |
| `payment_date` | Payment date |
| `revenue_month` | Reporting month (YYYY-MM) |
| `payment_amount` | Recorded payment amount |
| `payment_status` | Payment status |
| `payment_type` | Payment type |
| `payment_count_flag` | Payment count flag (0/1 indicator) |
| `successful_payment_flag` | Successful payment flag (0/1 indicator) |
| `failed_payment_flag` | Failed payment flag (0/1 indicator) |
| `collected_revenue` | Successful payment amount; otherwise zero |

### bi_fact_subscription_monthly

Grain: One subscription and reporting month. Rows: 62,335.

| Field | Meaning / representation |
|---|---|
| `revenue_month` | Reporting month (YYYY-MM) |
| `month_end` | Month end |
| `subscription_id` | Subscription id |
| `customer_id` | Customer id |
| `plan_id` | Plan id |
| `start_date` | Start date |
| `end_date` | End date |
| `billing_cycle` | Billing cycle |
| `contract_price_cents` | Contract price cents (cents) |
| `contract_price` | Effective contract amount for its billing cycle |
| `mrr_cents` | Mrr cents (cents) |
| `subscription_mrr` | Subscription mrr (USD) |
| `active_subscription_flag` | Active subscription flag (0/1 indicator) |

### bi_monthly_kpi_summary

Grain: One reporting month. Rows: 22.

| Field | Meaning / representation |
|---|---|
| `revenue_month` | Reporting month (YYYY-MM) |
| `active_customers` | Active customers |
| `active_subscriptions` | Active subscriptions |
| `total_mrr` | Month-end recurring revenue |
| `annualized_arr` | Ending MRR ×12 |
| `arpa` | Ending MRR per active account |
| `starting_mrr` | Starting mrr (USD) |
| `new_mrr` | New mrr (USD) |
| `reactivation_mrr` | Reactivation mrr (USD) |
| `expansion_mrr` | Expansion mrr (USD) |
| `contraction_mrr` | Contraction mrr (USD) |
| `churn_mrr` | Churn mrr (USD) |
| `starting_customers` | Starting customers |
| `retained_customers` | Retained customers |
| `churned_customers` | Churned customers |
| `customer_churn_pct` | Customer churn pct (percentage points) |
| `grr_pct` | Grr pct (percentage points) |
| `nrr_pct` | Nrr pct (percentage points) |
| `customer_retention_pct` | Customer retention pct (percentage points) |

See [metric conventions](../report/data_limitations.md) for calculation and interpretation details.
