# Reproduction Guide

## Requirements

DB Browser for SQLite or compatible SQLite client; Power BI Desktop on Windows; the supplied synthetic database, CSV exports and PBIX. No live service credentials are required for the documented CSV workflow.

## Route A: Review the existing report

Read the dashboard PDF or screenshots without installing software. To interact with the report, open the PBIX in Power BI Desktop. Imported data may be available before refresh.

## Route B: Refresh from the supplied database

1. Download or clone the repository and retain the directory structure.
2. Make a working copy of `data/saas_analytics.db`. Open it in DB Browser.
3. Run `PRAGMA integrity_check;` and inspect source tables and existing views. Expect `ok` and the five source entities.
4. If BI views already exist, run `sql/23_bi_final_validation.sql` first. If they need rebuilding, confirm the prerequisite analytical views exist, then run the existing preparation script and `sql/22_bi_dashboard_views.sql`, followed by script 23. Do not run reset or seed scripts on the supplied database merely to refresh the report.
5. Inspect every validation result against the script's stated expectations. Save database changes if views were rebuilt.
6. Export each of the nine `bi_` views to CSV with headers, using UTF-8 and comma delimiters. Preserve identifiers, numeric precision and ISO date strings. Use the exact view name plus `.csv`. Store exports in the project's BI export directory.
7. Open the PBIX. In Power BI Desktop select Transform data > Data source settings > Change Source where available, or edit the Source step of each query. Point to the local CSV files. Close & Apply and Refresh.
8. Check types, relationships, month sorting and the October 2026 benchmarks in the validation summary. Test a different reporting month and the segment selector. Save a copy.

## Rebuilding from an empty database

Use the original schema, generation and analytical scripts in their actual dependency order. A complete from-scratch run has not been independently tested for this release; the supplied database is the supported starting point. Review destructive scripts before execution. Document any seed, software version and generation parameters if rebuilding the dataset.
