# SaaS Revenue & Customer Analytics — Business Insights & Recommendations

## Executive Summary

This report examines a synthetic SaaS subscription business over 22 months, from January 2025 through October 2026. It integrates recurring revenue, customer lifecycle, segmentation and payment performance using SQL-derived metrics and a Power BI dashboard. All findings describe the simulated dataset, not an actual company.

| KPI                  |   October 2026 |
|----------------------|---------------:|
| Ending MRR           |   \$595,321.00 |
| ARR                  | \$7,143,852.00 |
| Active customers     |          5,000 |
| ARPA                 |       \$119.06 |
| MRR growth (MoM)     |          4.24% |
| GRR                  |         98.13% |
| NRR                  |        104.24% |
| Payment success rate |         94.50% |

The principal findings are that both customer acquisition and monetization contributed to recurring revenue growth; existing-customer expansion drove the final month’s net growth; contraction remained a material source of revenue leakage; and early customer lifecycle stages exhibited weaker point-in-time retention. Payment collections and recurring revenue followed different monthly patterns. These observations motivate further investigation rather than establish causal relationships.

## 1. Recurring Revenue Growth and Business Scalability

| Metric           | January 2025 | October 2026 | Growth (approx.) |
|------------------|-------------:|-------------:|-----------------:|
| MRR              |  \$18,792.83 | \$595,321.00 |         3,067.8% |
| ARR              |    \$225,514 |  \$7,143,852 |         3,067.8% |
| Active customers |          245 |        5,000 |         1,940.8% |
| ARPA             |      \$76.71 |     \$119.06 |            55.2% |

### Observed findings

MRR increased throughout the observation window, reaching approximately 31.7 times its initial level. Active customers increased approximately 20.4 times, while average recurring revenue per account also increased substantially.

The identity `MRR = Active Customers × ARPA` provides a useful framework for interpreting these changes. Growth reflects both a larger active customer base and higher average monetization, rather than customer volume alone.

### Business interpretation

Potential contributors to higher ARPA include plan upgrades, changes in contract prices, a greater proportion of higher-value customers, and changes in customer mix caused by churn and reactivation. The aggregate metrics do not isolate the individual contributions of these mechanisms.

### Recommendations

- Monitor customer growth and ARPA growth separately alongside total MRR.
- Track plan upgrades, contract changes and Expansion MRR to investigate monetization opportunities.
- Develop a growth strategy combining customer acquisition with existing-account development.
- Use a customer-level revenue decomposition to distinguish within-account changes from changes in customer composition.

## 2. MRR Growth Drivers and Revenue Leakage

### October 2026 MRR bridge

| Movement         |       Amount |
|------------------|-------------:|
| Starting MRR     | \$571,099.17 |
| New MRR          |       \$0.00 |
| Reactivation MRR |       \$0.00 |
| Expansion MRR    | +\$34,917.67 |
| Contraction MRR  | −\$10,695.83 |
| Churn MRR        |       \$0.00 |
| Net New MRR      | +\$24,221.83 |
| Ending MRR       | \$595,321.00 |

Amounts are independently rounded for display; the underlying bridge reconciles before display rounding.

### Observed findings

October MRR increased 4.24% month over month. All net growth came from existing-customer revenue changes, with no new or reactivated customer MRR. Contraction offset approximately 30.6% of gross expansion, leaving approximately 69.4% as net growth.

### Business interpretation

Positive aggregate growth can conceal declining revenue from individual accounts. Customers may remain subscribed while reducing their contractual spending. Budget constraints, insufficient product utilization, pricing sensitivity and plan-to-need mismatch are plausible explanations, but none can be established from the available data.

### Scenario analysis

Assuming all other MRR movements remain unchanged, reducing October contraction by 20% would produce the following illustrative outcome:

| Metric                                   |     Baseline |     Scenario |
|------------------------------------------|-------------:|-------------:|
| Contraction MRR                          |  \$10,695.83 |   \$8,556.66 |
| Additional retained MRR                  |            — |   \$2,139.17 |
| Ending MRR                               | \$595,321.00 | \$597,460.17 |
| MRR growth (MoM)                         |        4.24% |        4.62% |
| Incremental annualized recurring revenue |            — |  \$25,670.00 |

The scenario is a mechanical sensitivity calculation, not a forecast or an estimate of achievable intervention impact. It excludes implementation costs and assumes no offsetting behavioral changes. Annualized incremental revenue is a run-rate measure, not guaranteed cash receipts.

### Recommendations

Identify accounts with material contraction, segment them by prior plan, account size, tenure and contract value, and investigate downgrade reasons. Evaluate targeted interventions against a comparison group using contraction, GRR and incremental contribution margin when cost data become available.

## 3. Customer Retention versus Revenue Retention

| Metric             | October 2026 |
|--------------------|-------------:|
| Customer retention |      100.00% |
| Customer churn     |        0.00% |
| GRR                |       98.13% |
| NRR                |      104.24% |

### Observed findings

All opening active customers remained active at month-end, but 1.87% of opening recurring revenue was lost through contraction. Expansion more than offset that loss, resulting in NRR above 100%. NRR remained above 100% from March through October 2026.

| Metric             | Business question                                                    |
|--------------------|----------------------------------------------------------------------|
| Customer retention | Are opening customers still active?                                  |
| GRR                | How much opening recurring revenue is retained before expansion?     |
| NRR                | How does opening-customer revenue change after expansion and losses? |

### Business interpretation and recommendations

High customer retention does not guarantee full revenue retention. High NRR can also conceal losses within individual accounts. Monitor all three metrics jointly. Investigate downgrade behavior in segments with strong customer retention but weaker GRR; assess expansion opportunities where GRR is strong but NRR is comparatively low.

The late-period zero-churn pattern is a structural feature of the synthetic data and must not be interpreted as evidence of sustainable real-world retention performance.

## 4. Customer Lifecycle and Cohort Retention

Cohorts are defined by the first observed month with positive customer MRR. Retention measures the share of the original cohort with positive MRR in each subsequent observed month, including reactivated customers.

| Cohort  |   M0 |     M1 |     M2 |     M3 |     M4 |   M5 |
|---------|-----:|-------:|-------:|-------:|-------:|-----:|
| 2025-01 | 100% | 88.16% | 77.14% | 79.59% | 93.06% | 100% |
| 2025-02 | 100% | 86.64% | 79.45% | 85.27% | 96.23% | 100% |
| 2025-03 | 100% | 87.22% | 77.82% | 80.08% | 95.11% | 100% |
| 2025-04 | 100% | 87.16% | 84.82% | 86.77% | 94.16% | 100% |
| 2025-05 | 100% | 86.21% | 80.08% | 82.38% | 93.49% | 100% |
| 2025-06 | 100% | 87.98% | 84.12% | 79.40% | 90.56% | 100% |

### Observed findings and interpretation

Early lifecycle months, particularly months 1–3, exhibit weaker retention. Retention subsequently recovers, with mature cohorts commonly reaching 100% by month 5. This recovery is possible because the metric is point-in-time retention, not uninterrupted survival. Its regularity is influenced by the synthetic generation design.

Potential real-world explanations for early inactivity include incomplete onboarding, limited product adoption and changing subscription needs. Product usage and customer feedback would be required to test these hypotheses.

### Recommendations

| Lifecycle stage | Proposed intervention                         | Evaluation metric              |
|-----------------|-----------------------------------------------|--------------------------------|
| M0              | Onboarding and first-value milestones         | Activation rate                |
| M1              | Early engagement monitoring                   | M1 retention, product adoption |
| M2–M3           | Targeted churn prevention and support         | M2–M3 retention, GRR           |
| M4–M5           | Test win-back campaigns for inactive accounts | Incremental reactivation rate  |

Use randomized experiments or credible comparison groups to evaluate interventions. The simulated recovery pattern does not establish an optimal campaign schedule.

## 5. Subscription Plan and Customer Segmentation

The dashboard supports plan, region, acquisition channel and company-size analysis, including a dynamic field parameter for customer-level segmentation.

### 5.1 Subscription plan mix

Enterprise contributes the largest October MRR, followed by Business, Growth and Starter. Higher-priced plans therefore represent a substantial portion of recurring revenue. This may create exposure to downgrades or cancellations among high-value accounts, although plan-level concentration alone does not establish individual-account concentration.

Compare plan-level customer counts, recurring revenue per account, upgrade and downgrade rates, and retention. Assess profitability only after incorporating delivery and support costs. Exact plan-level amounts are omitted because only chart estimates were available for this report.

### 5.2 Acquisition channel performance

| Channel     | Active customers |          MRR | MRR share |     ARPA |     NRR |
|-------------|-----------------:|-------------:|----------:|---------:|--------:|
| Outbound    |            1,016 | \$122,887.33 |    20.64% | \$120.95 | 104.91% |
| Referral    |              997 | \$121,784.50 |    20.46% | \$122.15 | 104.17% |
| Organic     |            1,001 | \$120,758.83 |    20.28% | \$120.64 | 104.77% |
| Partner     |              989 | \$116,670.50 |    19.60% | \$117.97 | 104.34% |
| Paid Search |              997 | \$113,219.83 |    19.02% | \$113.56 | 102.94% |

Outbound leads in MRR, active customers and NRR; Referral leads in ARPA. Paid Search has the lowest MRR, ARPA and NRR among the five channels. Referral and Paid Search have identical active customer counts, yet Referral generates \$8,564.67 more MRR (approximately 7.56% relative to Paid Search), reflecting a difference in average account revenue.

Investigate plan mix, tenure, customer characteristics and channel-specific retention. Collect acquisition costs to calculate CAC, LTV/CAC and CAC payback periods before recommending budget reallocations. Revenue differences alone do not establish channel ROI or causal channel effectiveness.

### 5.3 Customer size performance

| Company size | Active customers |          MRR |     ARPA |     NRR |
|--------------|-----------------:|-------------:|---------:|--------:|
| Small        |            1,605 | \$190,763.67 | \$118.86 | 103.05% |
| Medium       |            1,702 | \$205,467.50 | \$120.72 | 105.08% |
| Large        |            1,693 | \$199,089.83 | \$117.60 | 104.53% |

Medium-sized accounts lead in MRR, ARPA and NRR. Large accounts do not generate the highest average recurring revenue. Company size alone is therefore an incomplete prioritization criterion in this dataset.

Develop account tiers using recurring revenue, expansion potential, service costs and churn risk rather than company size alone. Validate segment differences after controlling for plan mix and tenure.

### 5.4 Regional performance

Midwest has the highest October MRR, but the regional distribution is relatively balanced. The available charts do not establish a meaningful regional market advantage. Compare customer counts, acquisition costs, plan mix and growth rates before prioritizing geographic expansion. Exact regional amounts are omitted pending verification.

## 6. Payment Operations and Cash Collection

| KPI                        | Full observation period | October 2026 |
|----------------------------|------------------------:|-------------:|
| Payment records            |                  45,000 |        3,470 |
| Successful payments        |                  42,355 |        3,279 |
| Failed payments            |                   2,645 |          191 |
| Payment success rate       |                  94.12% |       94.50% |
| Payment failure rate       |                   5.88% |        5.50% |
| Collected revenue          |             \$8,975,116 |    \$713,916 |
| Average successful payment |                \$211.90 |     \$217.72 |

### Observed findings

October payment success was approximately 0.38 percentage points above the full-period rate. Nevertheless, failed payment records remain an operational issue. October collected revenue declined relative to September while MRR continued increasing.

### Business interpretation

MRR is a normalized recurring revenue stock, whereas collected revenue is a flow of successful payment amounts. Annual billing, payment timing and failures may cause collections to diverge from MRR. The available data do not establish which factor caused the October decline. Failed payment attempts may subsequently be recovered and should not automatically be classified as permanent losses or customer churn.

### Recommendations

Monitor failure reasons, implement or evaluate automated retries and payment-method reminders, and track outstanding invoices. With invoice identifiers and linked retry histories, measure payment recovery rates, outstanding receivables and involuntary churn. Evaluate interventions using recovered amounts and incremental costs, not payment success alone.

## 7. Strategic Recommendations and Action Priorities

| Priority | Workstream             | Proposed action                                                | Primary measures               |
|----------|------------------------|----------------------------------------------------------------|--------------------------------|
| P1       | Revenue leakage        | Investigate contraction and test downgrade-prevention measures | Contraction MRR, GRR           |
| P1       | Early lifecycle        | Improve onboarding and test early retention interventions      | M1–M3 retention                |
| P2       | Account expansion      | Identify appropriate upgrade and cross-sell opportunities      | Expansion MRR, ARPA, NRR       |
| P2       | Payment operations     | Investigate failures and evaluate recovery workflows           | Payment success, recovery rate |
| P3       | Acquisition efficiency | Collect cost data and compare channel economics                | CAC, LTV/CAC, payback          |
| P3       | Account prioritization | Segment accounts by value, risk and service economics          | Segment NRR, ARPA, margin      |

These priorities are analyst-proposed starting points based on descriptive findings, not a validated cost-benefit ranking. Implementation should begin with data collection, baseline measurement and hypothesis testing, followed by controlled evaluation and ongoing monitoring.

## Conclusion

The project demonstrates an end-to-end analytical workflow connecting subscription records, historical revenue states, customer movements, payment transactions and interactive BI reporting. Its business value lies in distinguishing growth drivers from revenue leakage, identifying lifecycle and segment differences, and translating descriptive evidence into testable actions. All conclusions remain subject to the synthetic-data constraints and metric definitions documented in [Data Limitations & Assumptions](data_limitations.md).
