
-- ============================================================
-- 17_historical_mrr.sql
-- Phase 2.8.3 | Historical MRR
-- Depends on: 16_historical_subscription_state.sql
-- ============================================================

-- 17.1 Subscription-level MRR
DROP VIEW IF EXISTS vw_subscription_mrr;

CREATE VIEW vw_subscription_mrr AS
SELECT
    revenue_month,
    month_end,
    subscription_id,
    customer_id,
    plan_id,
    billing_cycle,
    ROUND(mrr_cents / 100.0, 2) AS subscription_mrr
FROM vw_subscription_monthly_state;

-- 17.2 Customer-level MRR
DROP VIEW IF EXISTS vw_customer_mrr;

CREATE VIEW vw_customer_mrr AS
SELECT
    revenue_month,
    customer_id,
    COUNT(*) AS active_subscriptions,
    SUM(mrr_cents) AS customer_mrr_cents
FROM vw_subscription_monthly_state
GROUP BY revenue_month, customer_id;

-- 17.3 Monthly company-level MRR
DROP VIEW IF EXISTS vw_monthly_mrr;

CREATE VIEW vw_monthly_mrr AS
SELECT
    revenue_month,
    COUNT(*) AS active_customers,
    SUM(active_subscriptions) AS active_subscriptions,
    ROUND(SUM(customer_mrr_cents) / 100.0, 2)
        AS total_mrr,
    ROUND(SUM(customer_mrr_cents) * 12.0 / 100.0, 2)
        AS annualized_arr,
    ROUND(
        SUM(customer_mrr_cents) / COUNT(*) / 100.0,
        2
    ) AS arpa
FROM vw_customer_mrr
GROUP BY revenue_month;

-- 17.4 Monthly MRR trend
SELECT *
FROM vw_monthly_mrr
ORDER BY revenue_month;

-- 17.5 MRR by plan
SELECT
    s.revenue_month,
    p.plan_name,
    COUNT(*) AS active_subscriptions,
    COUNT(DISTINCT s.customer_id) AS active_customers,
    ROUND(SUM(s.mrr_cents) / 100.0, 2) AS plan_mrr
FROM vw_subscription_monthly_state s
JOIN plans p ON s.plan_id = p.plan_id
GROUP BY s.revenue_month, p.plan_name
ORDER BY s.revenue_month, p.plan_name;

-- 17.6 MRR by billing cycle
SELECT
    revenue_month,
    billing_cycle,
    COUNT(*) AS active_subscriptions,
    ROUND(SUM(mrr_cents) / 100.0, 2) AS total_mrr
FROM vw_subscription_monthly_state
GROUP BY revenue_month, billing_cycle
ORDER BY revenue_month, billing_cycle;

-- 17.7 Top 20 customers by October MRR
SELECT
    c.customer_id,
    c.region,
    c.acquisition_channel,
    ROUND(m.customer_mrr_cents / 100.0, 2) AS mrr
FROM vw_customer_mrr m
JOIN customers c ON m.customer_id = c.customer_id
WHERE m.revenue_month = '2026-10'
ORDER BY m.customer_mrr_cents DESC
LIMIT 20;

-- 17.8 Monthly MRR reconciliation
-- Expected: zero differences
SELECT
    s.revenue_month,
    ROUND(SUM(s.mrr_cents) / 100.0, 2)
        AS subscription_total_mrr,
    m.total_mrr AS reported_monthly_mrr,
    ROUND(
        SUM(s.mrr_cents) / 100.0 - m.total_mrr,
        2
    ) AS difference
FROM vw_subscription_monthly_state s
JOIN vw_monthly_mrr m
  ON s.revenue_month = m.revenue_month
GROUP BY s.revenue_month, m.total_mrr
ORDER BY s.revenue_month;
