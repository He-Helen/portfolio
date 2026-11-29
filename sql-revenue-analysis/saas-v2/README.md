# SaaS Revenue & Customer Analytics

An end-to-end SQL and Power BI analytics project that reconstructs historical subscription revenue, reconciles monthly revenue movements, and translates customer and payment data into business decision support.

**Stack:** SQLite · SQL · Power BI · DAX · Power Query  
**Dataset:** Synthetic SaaS operational records | January 2025–October 2026 | USD

## Executive dashboard

![Executive overview](assets/01_executive_overview.png)

[Dashboard PDF](report/saas_analytics_dashboard.pdf) · [Power BI file](report/saas_analytics_dashboard.pbix) · [Business insights](report/business_insights.md) · [Limitations and metric definitions](report/data_limitations.md)

## Key findings

| Metric | October 2026 |
|---|---:|
| Ending MRR | $595,321.00 |
| Annualized ARR | $7,143,852.00 |
| Active customers | 5,000 |
| ARPA | $119.06 |
| MRR growth (MoM) | 4.24% |
| GRR | 98.13% |
| NRR | 104.24% |
| Customer retention | 100.00% |
| Collected revenue | $713,916.00 |
| Payment success rate | 94.50% |

- MRR grew from $18,792.83 to $595,321 across 22 months, reflecting both customer growth and higher average recurring revenue per account.
- October expansion of $34,917.67 was partially offset by $10,695.83 in contraction; net MRR growth was $24,221.83 before display rounding. No new or reactivated customer MRR was recorded that month.
- Customer retention of 100% coexisted with GRR below 100%: active customers can reduce spending without leaving. Expansion lifted NRR above 100%.
- Early cohort retention weakened in months 1–3 and subsequently recovered. Point-in-time retention includes reactivated customers; the regular recovery is influenced by the synthetic generation design.
- Enterprise contributed $292,721 (49.17%) of October MRR. Referral had higher ARPA than Paid Search despite identical active customer counts; acquisition profitability cannot be determined without costs.
- Across the observation window, 42,355 of 45,000 payment records succeeded (94.12%), collecting $8,975,116. Failed attempts are not necessarily permanently unpaid invoices.

## Business objectives

1. Monitor recurring revenue scale and growth.
2. Explain revenue changes through acquisition, reactivation, expansion, contraction and churn.
3. Distinguish customer retention from revenue retention and identify lifecycle risk.
4. Compare customer segments and subscription plans.
5. Monitor payment outcomes independently of recurring revenue.

## Dataset

| Source entity | Records | Grain |
|---|---:|---|
| Customers | 5,000 | Customer |
| Plans | 4 | Plan |
| Subscriptions | 6,500 | Subscription |
| Subscription events | 12,000 | Event |
| Payments | 45,000 | Payment record |
| Total | 68,504 | Mixed source entities |

The data are simulated, not confidential production records. See [data limitations](report/data_limitations.md).

## Analytical architecture

```mermaid
flowchart TD
 A[Operational tables] --> B[Historical subscription-month states]
 B --> C[Customer-month MRR and movement classification]
 C --> D[Revenue bridge and retention metrics]
 C --> E[Customer cohort analysis]
 A --> F[Payment fact]
 B --> G[BI facts and dimensions]
 D --> G
 E --> G
 F --> G
 G --> H[SQL validation and CSV exports]
 H --> I[Power BI semantic model and DAX]
 I --> J[Interactive reports and business recommendations]
```

The analytical model separates customer-month, subscription-month, payment-record and customer-cohort observation grains. Shared dimensions provide consistent filtering without joining fact tables directly. Historical plan attribution comes from effective subscription state rather than the current plan.

![Power BI model](assets/05_power_bi_model.png)

## Dashboard pages

### 1. Executive Overview

MRR, ARR, active customers, ARPA, retention and historical growth drivers. The reporting-month selector controls snapshot KPIs while designated trend visuals retain historical context.

### 2. Revenue & Payment Analysis

![Revenue and payments](assets/02_revenue_payment.png)

Monthly revenue bridge, churn and contraction, payment success and collected revenue.

### 3. Customer Retention & Cohort Analysis

![Retention and cohorts](assets/03_retention_cohort.png)

Customer and revenue retention trends, plus a cohort matrix aligned by months since first positive MRR.

### 4. Customer & Segment Analysis

![Customer segmentation](assets/04_customer_segmentation.png)

Plan, region, acquisition channel and company-size comparisons. A field parameter switches the customer segment table between customer dimensions.

## Metric conventions

| Metric | Definition |
|---|---|
| MRR | Sum of effective monthly-equivalent subscription prices at month-end |
| ARR | Ending MRR × 12; annualized run rate, not recognized annual revenue |
| ARPA | Ending MRR / active customers |
| Net New MRR | New + Reactivation + Expansion − Contraction − Churn |
| GRR | (Opening MRR − Contraction − Churn) / Opening MRR |
| NRR | (Opening MRR + Expansion − Contraction − Churn) / Opening MRR |
| Customer retention | Opening customers still active / opening customers |
| Cohort retention | Original cohort members active at observation month / original cohort size |
| Payment success | Successful payment records / all payment records |
| Collected revenue | Sum of successful payment amounts |

MRR is a snapshot stock, not additive across months. Payment amounts and movement flows are additive over the selected period. Retention ratios require an explicit time context. Zero denominators and unobserved cohort periods remain blank. See [full definitions](report/data_limitations.md).

## Technical implementation

- SQLite relational tables, views, CTEs, joins, aggregations and window-based analytical logic.
- Historical subscription state and annual-to-monthly contract normalization.
- Customer-level movement classification using consecutive monthly states.
- BI-ready dimensions and facts, with SQL benchmark outputs.
- DAX measures for month-end snapshots, movement flows, ratios and segment shares; filter-context control and dynamic field parameters.
- Separate validation of analytical grain, revenue reconciliation, retention and payment totals.

## Validation

The project uses SQL benchmarks to check Power BI outputs. October MRR reconciles to $595,321.00 and the full-period payment totals reconcile to 45,000 records and $8,975,116 collected. Independent display rounding may introduce a one-cent apparent difference in the bridge. See [validation summary](docs/validation_summary.md) and [SQL validation script](sql/23_bi_final_validation.sql).

## Repository structure

```text
saas-v2/
├── README.md
├── data/                 # SQLite database and BI exports
├── sql/                  # Existing build, analytics and validation scripts
├── report/               # PBIX, PDF, findings and limitations
├── docs/                 # Dictionary, model, reproduction and validation
└── assets/               # Dashboard and model screenshots
```

## Reproduce the analysis

Open the supplied SQLite database in DB Browser for SQLite. Inspect the existing source tables and analytical views, run the BI validation queries, and export the nine BI views if regeneration is needed. Open the PBIX in Power BI Desktop, update CSV source paths to the local export directory and refresh. See the [reproduction guide](docs/reproduction_guide.md), [data dictionary](docs/data_dictionary.md) and [model documentation](docs/data_model.md).

## Recommendations and limitations

Prioritize investigation of contraction and early lifecycle inactivity; test account expansion and payment recovery workflows. Collect acquisition costs, service costs, product usage and linked invoice/retry data before estimating profitability, intervention impact or payment recovery. The dataset is synthetic and late-period zero churn and mature cohort recovery are structural patterns, not evidence of real-world business success. See the [full business report](report/business_insights.md).

## Future improvements

- Parameterized refresh and automated data quality tests.
- Invoice-level retry and recovery tracking.
- Cost-aware customer economics and controlled intervention evaluation.
- More realistic stochastic customer lifecycle simulation.

This project demonstrates analytical implementation and decision support, not a deployed production system or realized commercial impact.
