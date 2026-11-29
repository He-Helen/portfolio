# Validation Summary

## Benchmarks

| Check | Expected result |
|---|---:|
| Month dimension | 22 rows |
| Customer dimension | 5,000 rows |
| Plan dimension | 4 rows |
| Customer MRR fact | 63,835 rows |
| Subscription monthly fact | 62,335 rows |
| Payment fact | 45,000 rows |
| Customer cohort fact | 64,572 rows |
| Cohort aggregate | 252 rows |
| Monthly KPI summary | 22 rows |
| October ending MRR | $595,321.00 |
| October opening MRR | $571,099.17 |
| October GRR / NRR | 98.13% / 104.24% |
| Full-period successful / failed payments | 42,355 / 2,645 |
| Full-period collected revenue | $8,975,116 |

## Release checks

Run the read-only checks in `../sql/23_bi_final_validation.sql`. Verify uniqueness at each declared grain, dimension key coverage, revenue bridge reconciliation before display rounding, cohort M0 retention of 100%, valid retention bounds, and payment reconciliation. Compare Power BI outputs to SQL under identical filters. Opening-month retention should be blank because opening MRR and customer counts are zero.

The benchmark row counts are based on the supplied BI CSV exports. The project author previously reported successful SQL and Power BI validation; the local database and PBIX have not been independently rerun here. Retain actual release test results and screenshots with the project.
