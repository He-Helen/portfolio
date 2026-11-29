 -- ============================================================
-- 22_bi_dashboard_views.sql
-- Phase 3.1: Power BI Analytical Data Layer
-- Source: Synthetic SaaS database | Currency: USD
-- Analysis period: 2025-01 to 2026-10
-- ============================================================
PRAGMA foreign_keys = ON;

-- 22.1 Month Dimension / 月度维度
DROP VIEW IF EXISTS bi_dim_month;
CREATE VIEW bi_dim_month AS
WITH RECURSIVE calendar AS (
    SELECT DATE('2025-01-01') AS month_start
    UNION ALL
    SELECT DATE(month_start, '+1 month') FROM calendar
    WHERE month_start < DATE('2026-10-01')
)
SELECT STRFTIME('%Y-%m', month_start) AS revenue_month,
       month_start,
       DATE(month_start, '+1 month', '-1 day') AS month_end,
       CAST(STRFTIME('%Y', month_start) AS INTEGER) AS year,
       CAST(STRFTIME('%m', month_start) AS INTEGER) AS month_number,
       'Q' || ((CAST(STRFTIME('%m', month_start) AS INTEGER)-1)/3+1) AS quarter,
       CAST(STRFTIME('%Y%m', month_start) AS INTEGER) AS month_sort_key
FROM calendar;
-- Validation: 22 rows
SELECT * FROM bi_dim_month ORDER BY month_start;

-- 22.2 Customer Dimension / 客户维度
DROP VIEW IF EXISTS bi_dim_customer;
CREATE VIEW bi_dim_customer AS
SELECT customer_id, signup_date,
       STRFTIME('%Y-%m', signup_date) AS signup_month,
       region, acquisition_channel,
       COALESCE(company_size, 'Unknown') AS company_size
FROM customers;
-- Validation: 5000 / 5000
SELECT COUNT(*) AS total_rows, COUNT(DISTINCT customer_id) AS unique_customers
FROM bi_dim_customer;

-- 22.3 Plan Dimension / 套餐维度
DROP VIEW IF EXISTS bi_dim_plan;
CREATE VIEW bi_dim_plan AS
SELECT plan_id, plan_name, monthly_price, annual_price,
       annual_price / 12.0 AS annual_normalized_mrr,
       ROUND(100.0*(1-annual_price/NULLIF(monthly_price*12.0,0)),2) AS annual_discount_pct
FROM plans;
-- Validation: 4 rows
SELECT * FROM bi_dim_plan ORDER BY plan_id;

-- 22.4 Customer Monthly MRR Fact / 客户月度收入事实表
-- Grain: customer_id x revenue_month
DROP VIEW IF EXISTS bi_fact_customer_mrr;
CREATE VIEW bi_fact_customer_mrr AS
WITH complete_movements AS (
    SELECT revenue_month, customer_id, starting_mrr_cents,
           ending_mrr_cents, movement_type, mrr_change_cents
    FROM vw_customer_mrr_movements
    UNION ALL
    -- Restore opening-month customers absent from movement history.
    SELECT m.revenue_month, m.customer_id, 0,
           m.customer_mrr_cents, 'New', m.customer_mrr_cents
    FROM vw_customer_mrr m
    WHERE m.revenue_month = '2025-01' AND m.customer_mrr_cents > 0
      AND NOT EXISTS (
          SELECT 1 FROM vw_customer_mrr_movements v
          WHERE v.revenue_month = m.revenue_month AND v.customer_id = m.customer_id
      )
)
SELECT revenue_month, customer_id, starting_mrr_cents, ending_mrr_cents,
       mrr_change_cents, starting_mrr_cents/100.0 AS starting_mrr,
       ending_mrr_cents/100.0 AS ending_mrr, mrr_change_cents/100.0 AS mrr_change,
       movement_type,
       CASE WHEN starting_mrr_cents > 0 THEN 1 ELSE 0 END AS starting_customer_flag,
       CASE WHEN ending_mrr_cents > 0 THEN 1 ELSE 0 END AS ending_customer_flag,
       CASE WHEN starting_mrr_cents > 0 AND ending_mrr_cents > 0 THEN 1 ELSE 0 END AS retained_customer_flag,
       CASE WHEN starting_mrr_cents > 0 AND ending_mrr_cents = 0 THEN 1 ELSE 0 END AS churned_customer_flag,
       CASE WHEN movement_type = 'New' THEN 1 ELSE 0 END AS new_customer_flag,
       CASE WHEN movement_type = 'Reactivation' THEN 1 ELSE 0 END AS reactivated_customer_flag,
       CASE WHEN movement_type = 'New' THEN ending_mrr_cents/100.0 ELSE 0 END AS new_mrr,
       CASE WHEN movement_type = 'Reactivation' THEN ending_mrr_cents/100.0 ELSE 0 END AS reactivation_mrr,
       CASE WHEN movement_type = 'Churn' THEN -mrr_change_cents/100.0 ELSE 0 END AS churn_mrr,
       CASE WHEN movement_type = 'Contraction' THEN -mrr_change_cents/100.0 ELSE 0 END AS contraction_mrr,
       CASE WHEN movement_type = 'Expansion' THEN mrr_change_cents/100.0 ELSE 0 END AS expansion_mrr
FROM complete_movements;
-- 22.4A Opening and closing month validation
SELECT revenue_month, SUM(starting_customer_flag) AS starting_customers,
       SUM(ending_customer_flag) AS ending_customers, SUM(new_customer_flag) AS new_customers,
       ROUND(SUM(starting_mrr),2) AS starting_mrr, ROUND(SUM(ending_mrr),2) AS ending_mrr,
       ROUND(SUM(new_mrr),2) AS new_mrr
FROM bi_fact_customer_mrr WHERE revenue_month IN ('2025-01','2026-10')
GROUP BY revenue_month ORDER BY revenue_month;
-- 22.4B Movement distribution: New = 5000
SELECT movement_type, COUNT(*) AS record_count, ROUND(SUM(mrr_change),2) AS total_mrr_change
FROM bi_fact_customer_mrr GROUP BY movement_type ORDER BY movement_type;
-- 22.4C Grain validation: zero rows
SELECT revenue_month, customer_id, COUNT(*) AS duplicate_count
FROM bi_fact_customer_mrr GROUP BY revenue_month, customer_id HAVING COUNT(*) > 1;

-- 22.5 Subscription Monthly Fact / 订阅月度事实表
DROP VIEW IF EXISTS bi_fact_subscription_monthly;
CREATE VIEW bi_fact_subscription_monthly AS
SELECT revenue_month, month_end, subscription_id, customer_id, plan_id,
       start_date, end_date, billing_cycle, contract_price_cents,
       contract_price_cents/100.0 AS contract_price, mrr_cents,
       mrr_cents/100.0 AS subscription_mrr,
       CASE WHEN mrr_cents > 0 THEN 1 ELSE 0 END AS active_subscription_flag
FROM vw_subscription_monthly_state;
SELECT revenue_month, SUM(active_subscription_flag) AS active_subscriptions,
       ROUND(SUM(subscription_mrr),2) AS total_mrr
FROM bi_fact_subscription_monthly GROUP BY revenue_month ORDER BY revenue_month;

-- 22.6 Monthly KPI Benchmark / 月度指标对账基准
-- Opening-month bridge is absent in source; explicitly restore it.
DROP VIEW IF EXISTS bi_monthly_kpi_summary;
CREATE VIEW bi_monthly_kpi_summary AS
SELECT m.*,
       CASE WHEN m.revenue_month='2025-01' THEN 0 ELSE b.starting_mrr END AS starting_mrr,
       CASE WHEN m.revenue_month='2025-01' THEN (SELECT ROUND(SUM(customer_mrr_cents)/100.0,2) FROM vw_customer_mrr WHERE revenue_month='2025-01') ELSE b.new_mrr END AS new_mrr,
       CASE WHEN m.revenue_month='2025-01' THEN 0 ELSE b.reactivation_mrr END AS reactivation_mrr,
       CASE WHEN m.revenue_month='2025-01' THEN 0 ELSE b.expansion_mrr END AS expansion_mrr,
       CASE WHEN m.revenue_month='2025-01' THEN 0 ELSE b.contraction_mrr END AS contraction_mrr,
       CASE WHEN m.revenue_month='2025-01' THEN 0 ELSE b.churn_mrr END AS churn_mrr,
       CASE WHEN m.revenue_month='2025-01' THEN 0 ELSE r.starting_customers END AS starting_customers,
       CASE WHEN m.revenue_month='2025-01' THEN 0 ELSE r.retained_customers END AS retained_customers,
       CASE WHEN m.revenue_month='2025-01' THEN 0 ELSE r.starting_customers-r.retained_customers END AS churned_customers,
       ROUND(100.0*(r.starting_customers-r.retained_customers)/NULLIF(r.starting_customers,0),2) AS customer_churn_pct,
       r.grr_pct, r.nrr_pct, r.customer_retention_pct
FROM vw_monthly_mrr m
LEFT JOIN vw_monthly_mrr_bridge b ON m.revenue_month=b.revenue_month
LEFT JOIN vw_monthly_revenue_retention r ON m.revenue_month=r.revenue_month;
SELECT * FROM bi_monthly_kpi_summary ORDER BY revenue_month;

-- 22.7 Cohort Retention Benchmark / 队列留存汇总
-- Cohort = first observed positive MRR; point-in-time retention.
DROP VIEW IF EXISTS bi_fact_cohort_retention;
CREATE VIEW bi_fact_cohort_retention AS
WITH first_paid_month AS (
    SELECT customer_id, MIN(revenue_month) AS cohort_month
    FROM vw_customer_mrr WHERE customer_mrr_cents > 0 GROUP BY customer_id
), cohort_sizes AS (
    SELECT cohort_month, COUNT(*) AS cohort_size FROM first_paid_month GROUP BY cohort_month
), cohort_calendar AS (
    SELECT c.cohort_month, d.revenue_month AS observation_month, c.cohort_size,
           (CAST(SUBSTR(d.revenue_month,1,4) AS INTEGER)-CAST(SUBSTR(c.cohort_month,1,4) AS INTEGER))*12
           +CAST(SUBSTR(d.revenue_month,6,2) AS INTEGER)-CAST(SUBSTR(c.cohort_month,6,2) AS INTEGER) AS month_index
    FROM cohort_sizes c CROSS JOIN bi_dim_month d WHERE d.revenue_month >= c.cohort_month
), monthly_retention AS (
    SELECT f.cohort_month, m.revenue_month AS observation_month, COUNT(DISTINCT m.customer_id) AS retained_customers
    FROM first_paid_month f JOIN vw_customer_mrr m ON f.customer_id=m.customer_id
    WHERE m.customer_mrr_cents > 0 GROUP BY f.cohort_month,m.revenue_month
)
SELECT c.cohort_month,c.observation_month,c.month_index,c.cohort_size,
       COALESCE(r.retained_customers,0) AS retained_customers,
       ROUND(100.0*COALESCE(r.retained_customers,0)/NULLIF(c.cohort_size,0),2) AS retention_pct
FROM cohort_calendar c LEFT JOIN monthly_retention r
ON c.cohort_month=r.cohort_month AND c.observation_month=r.observation_month;
-- 22.7A Full cohort output
SELECT * FROM bi_fact_cohort_retention ORDER BY cohort_month,month_index;
-- 22.7B Month zero: all 100%
SELECT * FROM bi_fact_cohort_retention WHERE month_index=0 ORDER BY cohort_month;
-- 22.7C Bounds: zero rows
SELECT * FROM bi_fact_cohort_retention WHERE retention_pct < 0 OR retention_pct > 100 OR retained_customers > cohort_size;

-- 22.8 Payment Fact / 支付事实表
-- 22.8A Inspect statuses and types before interpreting cash collection.
SELECT payment_status,payment_type,COUNT(*) AS payment_count,ROUND(SUM(amount),2) AS total_amount
FROM payments GROUP BY payment_status,payment_type ORDER BY payment_status,payment_type;
-- 22.8B Create fact; historical plan attribution intentionally omitted.
DROP VIEW IF EXISTS bi_fact_payment;
CREATE VIEW bi_fact_payment AS
SELECT p.payment_id,p.subscription_id,s.customer_id,p.payment_date,
       STRFTIME('%Y-%m',p.payment_date) AS revenue_month,
       p.amount AS payment_amount,p.payment_status,p.payment_type,
       1 AS payment_count_flag,
       CASE WHEN LOWER(TRIM(p.payment_status))='succeeded' THEN 1 ELSE 0 END AS successful_payment_flag,
       CASE WHEN LOWER(TRIM(p.payment_status))='failed' THEN 1 ELSE 0 END AS failed_payment_flag,
       CASE WHEN LOWER(TRIM(p.payment_status))='succeeded' THEN p.amount ELSE 0 END AS collected_revenue
FROM payments p JOIN subscriptions s ON p.subscription_id=s.subscription_id;
-- 22.8C Counts: 45000 / 45000
SELECT COUNT(*) AS payment_records,COUNT(DISTINCT payment_id) AS unique_payments,
       SUM(successful_payment_flag) AS successful_payments,SUM(failed_payment_flag) AS failed_payments,
       ROUND(SUM(collected_revenue),2) AS total_collected_revenue FROM bi_fact_payment;
-- 22.8D Reconciliation: PASS
WITH source_total AS (
    SELECT COUNT(*) AS source_count,SUM(CASE WHEN LOWER(TRIM(payment_status))='succeeded' THEN amount ELSE 0 END) AS source_revenue FROM payments
), fact_total AS (
    SELECT COUNT(*) AS fact_count,SUM(collected_revenue) AS fact_revenue FROM bi_fact_payment
)
SELECT s.source_count,f.fact_count,ROUND(s.source_revenue,2) AS source_revenue,
       ROUND(f.fact_revenue,2) AS fact_revenue,ROUND(s.source_revenue-f.fact_revenue,2) AS revenue_difference,
       CASE WHEN s.source_count=f.fact_count AND ABS(s.source_revenue-f.fact_revenue)<=0.01 THEN 'PASS' ELSE 'FAIL' END AS validation_status
FROM source_total s CROSS JOIN fact_total f;

-- 22.9 Customer-level Cohort Fact / 客户级留存事实表
DROP VIEW IF EXISTS bi_fact_customer_cohort;
CREATE VIEW bi_fact_customer_cohort AS
WITH first_paid_month AS (
    SELECT customer_id,MIN(revenue_month) AS cohort_month FROM vw_customer_mrr
    WHERE customer_mrr_cents>0 GROUP BY customer_id
), customer_calendar AS (
    SELECT f.customer_id,f.cohort_month,d.revenue_month AS observation_month,
           (CAST(SUBSTR(d.revenue_month,1,4) AS INTEGER)-CAST(SUBSTR(f.cohort_month,1,4) AS INTEGER))*12
           +CAST(SUBSTR(d.revenue_month,6,2) AS INTEGER)-CAST(SUBSTR(f.cohort_month,6,2) AS INTEGER) AS month_index
    FROM first_paid_month f CROSS JOIN bi_dim_month d WHERE d.revenue_month>=f.cohort_month
)
SELECT c.customer_id,c.cohort_month,c.observation_month,c.month_index,
       1 AS cohort_customer_flag,
       CASE WHEN COALESCE(m.customer_mrr_cents,0)>0 THEN 1 ELSE 0 END AS retained_customer_flag,
       COALESCE(m.customer_mrr_cents,0)/100.0 AS customer_mrr
FROM customer_calendar c LEFT JOIN vw_customer_mrr m
ON c.customer_id=m.customer_id AND c.observation_month=m.revenue_month;
-- 22.9A Month zero: all 100%
SELECT cohort_month,SUM(cohort_customer_flag) AS cohort_size,SUM(retained_customer_flag) AS retained_customers,
       ROUND(100.0*SUM(retained_customer_flag)/NULLIF(SUM(cohort_customer_flag),0),2) AS retention_pct
FROM bi_fact_customer_cohort WHERE month_index=0 GROUP BY cohort_month ORDER BY cohort_month;
-- 22.9B Grain: zero rows
SELECT customer_id,observation_month,COUNT(*) AS duplicate_count
FROM bi_fact_customer_cohort GROUP BY customer_id,observation_month HAVING COUNT(*)>1;

-- 22.10 BI View Inventory / BI 对象清单
-- Expected: 9 views
SELECT name AS view_name,type AS object_type FROM sqlite_master
WHERE type='view' AND name GLOB 'bi_*' ORDER BY name;
