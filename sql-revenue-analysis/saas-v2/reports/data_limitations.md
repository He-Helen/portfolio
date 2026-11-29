# Data Limitations & Analytical Assumptions

## Purpose and Scope

This document defines the analytical boundaries and metric conventions of the SaaS Revenue & Customer Analytics project. It accompanies the SQL analytical layer, Power BI dashboard and [Business Insights & Recommendations](business_insights.md). The project uses synthetic data to demonstrate analytical engineering, validation and business intelligence rather than estimate real-world SaaS performance.

## Part A — Data Limitations

### A1. Synthetic data and external validity

| Dataset              |                               Records |
|----------------------|--------------------------------------:|
| Customers            |                                 5,000 |
| Plans                |                                     4 |
| Subscriptions        |                                 6,500 |
| Subscription events  |                                12,000 |
| Payments             |                                45,000 |
| Total source records |                                68,504 |
| Observation window   | January 2025–October 2026 (22 months) |

The dataset represents acquisition, cancellation, reactivation, plan changes, recurring revenue expansion and contraction, and payment outcomes. It does not reproduce the full heterogeneity, competitive dynamics, macroeconomic shocks, seasonality or behavioral uncertainty of production data. Findings are illustrative and should not be generalized to the SaaS industry.

### A2. Structural bias from data generation

The simulated business exhibits continuous MRR growth, zero month-end customer churn from July through October 2026, 100% customer retention during those months, and an ending active population of 5,000 customers. Mature cohorts commonly recover to 100% point-in-time retention by month 5.

These patterns are influenced by the synthetic cancellation and reactivation schedules and finite customer population. They are not evidence that real customers typically reactivate within five months, that zero churn is sustainable, or that recurring revenue will continue growing at the observed rate. The absence of late-period churn should not be treated as a successful intervention outcome.

### A3. Missing cost and profitability information

| Missing information                | Affected analyses                       |
|------------------------------------|-----------------------------------------|
| Marketing and acquisition spending | CAC, marketing ROI                      |
| Sales labor and commissions        | Sales efficiency, acquisition economics |
| Delivery and infrastructure costs  | Gross margin                            |
| Customer support costs             | Account profitability                   |
| Comprehensive cost and margin data | Profit-based LTV, LTV/CAC               |
| Invoice and receivables balances   | DSO, receivables recovery               |

Higher revenue does not necessarily imply higher profitability. Historical revenue-based customer value is distinct from predicted lifetime contribution margin. Budget allocation and account prioritization require additional cost and risk information.

### A4. Missing product usage and customer behavior data

The dataset does not include login frequency, feature adoption, engagement, satisfaction, support interactions or cancellation reasons. It can identify accounts with declining or discontinued MRR but cannot reliably determine the causes. Budget constraints, product dissatisfaction and changing requirements remain hypotheses requiring additional evidence.

### A5. Payment failures and permanent revenue losses

Payment metrics are calculated at the payment-record level, not the unique invoice or customer level. Complete invoice identifiers, retry linkages and recovery histories are unavailable. Consequently, the 2,645 failed payment records cannot be interpreted as 2,645 permanently unpaid invoices or 2,645 churned customers. Recovery rates and involuntary churn require additional linked data.

### A6. Finite observation window and incomplete cohort follow-up

The 22-month observation period limits long-term lifecycle and seasonality analysis. Later cohorts have fewer observable lifecycle months. For example, a September 2026 cohort can be observed through M1 in October, but not M2. Unobserved periods are represented as blank, not zero retention. This incomplete follow-up is a right-censoring consideration for time-to-event analyses.

The first observed positive-MRR month is treated as cohort entry; if pre-window subscription history were missing, true acquisition dates could differ. The opening month is treated as the initial observed baseline rather than evidence about unobserved historical movements.

### A7. Descriptive analysis and causal inference

The project uses descriptive KPI analysis, revenue movement decomposition, segmentation and cohort analysis. These methods identify patterns and associations but do not establish causality. For example, higher Referral ARPA may reflect plan mix, tenure or customer characteristics rather than the acquisition channel itself. Proposed interventions should be evaluated using randomized experiments or appropriate quasi-experimental methods and additional data.

## Part B — Analytical Assumptions and Metric Definitions

### B1. Monthly analytical grain and active status

Recurring revenue and subscription status are evaluated using month-end snapshots. A customer is active when aggregate customer MRR is positive at month-end. Customer-level movement analysis compares consecutive monthly states and therefore measures net changes rather than every intra-month event. A cancellation and reversal within the same month may not appear as month-end churn.

### B2. MRR normalization

Monthly recurring revenue represents the monthly equivalent of the effective subscription contract price.

- Monthly billing: `Subscription MRR = Monthly Contract Price`
- Annual billing: `Subscription MRR = Annual Contract Price / 12`
- Customer MRR: sum of applicable subscription MRR for that customer and month.
- Ending MRR: sum of customer MRR at the reporting month-end.

Historical calculations use the contract price effective in the corresponding month rather than the current plan list price. Annual cash receipts are not recognized as a single month’s MRR. MRR is an operational subscription metric, not an accounting revenue recognition schedule.

### B3. ARR and ARPA

`ARR = Ending MRR × 12`

`ARPA = Ending MRR / Active Customers`

ARR is an annualized run rate, not a forecast or guaranteed future revenue. ARPA uses distinct active customer accounts rather than subscription counts. Ratios with zero denominators are undefined and should return blank.

### B4. Customer-level MRR movement classification

| Movement     | Classification rule                                         |
|--------------|-------------------------------------------------------------|
| New          | First observed positive customer MRR                        |
| Expansion    | Positive opening and ending MRR, with an increase           |
| Contraction  | Positive opening and ending MRR, with a decrease            |
| Churn        | Positive opening MRR and zero ending MRR                    |
| Reactivation | Previously active, zero opening MRR and positive ending MRR |
| Unchanged    | Equal positive opening and ending MRR                       |

The bridge identity is:

``` text
Ending MRR = Starting MRR
           + New MRR + Reactivation MRR + Expansion MRR
           - Contraction MRR - Churn MRR

Net New MRR = Ending MRR - Starting MRR
MRR Growth Rate = Net New MRR / Starting MRR
```

Contraction and churn are positive loss magnitudes in reporting measures and are subtracted in reconciliation. The first observed month uses a zero opening baseline and classifies initial positive MRR as New for the BI bridge. Growth and retention ratios are undefined when their opening denominators are zero. Display rounding can produce minor apparent differences; reconciliation uses underlying values.

### B5. Customer versus subscription grain

A customer may have multiple subscription records. Cancellation of one subscription is not necessarily customer churn if another subscription maintains positive customer MRR. Reactivation is defined by the return of positive customer MRR and may occur through a new subscription identifier rather than an explicit reactivation event on the original subscription. Customer and subscription counts must remain distinct.

### B6. Gross and net revenue retention

``` text
GRR = (Starting MRR - Churn MRR - Contraction MRR) / Starting MRR
NRR = (Starting MRR - Churn MRR - Contraction MRR + Expansion MRR) / Starting MRR
Revenue Churn Rate = Churn MRR / Starting MRR
```

GRR and NRR measure the opening active customer population. New and reactivated customers who were inactive at the beginning of the month are excluded. GRR excludes expansion and cannot exceed 100% under these definitions; NRR can exceed 100%. Revenue churn excludes contraction, which is separately represented in GRR. Zero opening MRR produces blank retention ratios.

### B7. Customer retention and churn

``` text
Customer Retention Rate = Retained Customers / Starting Customers
Customer Churn Rate = Churned Customers / Starting Customers
```

Retained customers have positive MRR at both opening and closing snapshots. Churned customers have positive opening MRR and zero ending MRR. New and reactivated customers are not members of the opening population. These two rates are complementary when the opening population is nonzero and classifications are exhaustive.

### B8. Cohort definition and point-in-time retention

Cohort entry is the first observed month with positive customer MRR, not signup date or first successful payment date. Month index is the number of calendar months elapsed since cohort entry.

`Cohort Retention at M(t) = Active Original Cohort Customers at M(t) / Original Cohort Size`

The denominator remains fixed for each cohort. Reactivated customers may return to the numerator, so retention can increase but cannot exceed 100%. M0 is 100% by construction. Unobserved future months remain blank. This is not continuous retention or a survival probability; continuous retention would require a separate definition and event-history analysis.

### B9. Payment metrics

``` text
Payment Success Rate = Successful Payment Records / Total Payment Records
Payment Failure Rate = Failed Payment Records / Total Payment Records
Collected Revenue = Sum of Amounts for Successful Payment Records
Average Successful Payment = Collected Revenue / Successful Payment Records
```

Failed payment amounts are excluded from collected revenue. The denominator includes all payment records, including other statuses if present. Collected revenue is a payment-based operational measure, not accrual-basis recognized revenue or net cash flow after all refunds, processing fees and adjustments. Payment success and customer retention measure different processes.

### B10. Time aggregation and report filter behavior

| Metric                                               | Type  | Appropriate aggregation                                   |
|------------------------------------------------------|-------|-----------------------------------------------------------|
| Ending MRR                                           | Stock | Last selected reporting month                             |
| ARR                                                  | Stock | Annualize last selected month’s MRR                       |
| Active customers / subscriptions                     | Stock | Last selected reporting month                             |
| New, expansion, contraction, churn, reactivation MRR | Flow  | Sum monthly movements for the applicable period           |
| Collected revenue                                    | Flow  | Sum payment amounts over the period                       |
| Payment count                                        | Flow  | Sum records over the period                               |
| Payment success rate                                 | Ratio | Recalculate from aggregate counts                         |
| Monthly retention rates                              | Ratio | Calculate using the applicable month’s opening population |

Monthly MRR stocks must not be summed and labeled ending MRR. Monthly retention rates must not be summed or simply averaged and labeled multi-period retention. A true multi-period retention measure requires a fixed opening population and an explicitly defined ending state; pooled monthly ratios answer a different question.

The Reporting Month slicer controls snapshot KPIs and selected-month breakdowns. Historical trend visuals intentionally retain the full observation window to provide context. This interaction design should be documented so users do not interpret the full-history charts as filtered monthly totals.

### B11. Data model and dimension filtering boundaries

The BI layer separates dimensions from facts with distinct analytical grains: customer-month revenue movements, subscription-month state, individual payment records and customer-cohort observation months. Shared dimensions support consistent filtering without direct fact-to-fact joins that could multiply records.

Customer attributes support customer revenue, subscription, payment and cohort segmentation. Plan filtering is primarily applicable to subscription-level MRR. Applying a customer’s current plan to historical customer revenue, payments or retention could misattribute historical activity, especially when plans change or customers hold multiple subscriptions. Such analyses require explicit historical attribution rules.

Region, acquisition channel and company size are treated as fixed customer attributes. Slowly Changing Dimensions are not implemented, so historical changes in these attributes are not represented. Cohort entry month and observation month have different meanings and must not be conflated when applying date filters.

## Validation and Interpretation Boundary

The project uses SQL validation and dashboard reconciliation to check metric consistency, including the MRR bridge, payment totals and retention calculations. Passing these checks establishes internal consistency under the implemented definitions; it does not establish external validity, causal effects or production readiness. The business recommendations should be interpreted within these limitations.
