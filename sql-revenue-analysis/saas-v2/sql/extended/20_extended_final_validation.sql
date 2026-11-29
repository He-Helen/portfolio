
-- ============================================================
-- 20_extended_final_validation.sql
-- Phase 2.8.6 | Final Analytical Validation
-- Depends on: SQL files 15-19
-- ============================================================

-- 20.1 Required views
WITH required_views(view_name) AS (
    VALUES
        ('vw_subscription_monthly_state'),
        ('vw_subscription_mrr'),
        ('vw_customer_mrr'),
        ('vw_monthly_mrr'),
        ('vw_customer_first_mrr'),
        ('vw_customer_mrr_movements'),
        ('vw_monthly_mrr_bridge'),
        ('vw_monthly_revenue_retention')
)
SELECT
    r.view_name,
    CASE
        WHEN m.name IS NOT NULL THEN 'PASS'
        ELSE 'FAIL'
    END AS status
FROM required_views r
LEFT JOIN sqlite_master m
  ON m.name = r.view_name
 AND m.type = 'view'
ORDER BY r.view_name;

-- 20.2 Monthly MRR Bridge reconciliation
-- Expected: all PASS
SELECT
    revenue_month,
    starting_mrr,
    new_mrr,
    reactivation_mrr,
    expansion_mrr,
    contraction_mrr,
    churn_mrr,
    ending_mrr,
    reconciliation_difference,
    CASE
        WHEN ABS(reconciliation_difference) <= 0.01
        THEN 'PASS'
        ELSE 'FAIL'
    END AS status
FROM vw_monthly_mrr_bridge
ORDER BY revenue_month;

-- 20.3 Bridge vs monthly MRR
-- Expected: all PASS
SELECT
    b.revenue_month,
    b.ending_mrr AS bridge_ending_mrr,
    m.total_mrr AS reported_mrr,
    ROUND(b.ending_mrr - m.total_mrr, 2)
        AS difference,
    CASE
        WHEN ABS(b.ending_mrr - m.total_mrr) <= 0.01
        THEN 'PASS'
        ELSE 'FAIL'
    END AS status
FROM vw_monthly_mrr_bridge b
JOIN vw_monthly_mrr m
  ON b.revenue_month = m.revenue_month
ORDER BY b.revenue_month;

-- 20.4 Invalid or duplicate monthly states
WITH checks AS (
    SELECT
        'Invalid MRR' AS check_name,
        COUNT(*) AS issue_count
    FROM vw_subscription_monthly_state
    WHERE mrr_cents IS NULL OR mrr_cents <= 0

    UNION ALL

    SELECT
        'Duplicate Subscription Month',
        COUNT(*)
    FROM (
        SELECT revenue_month, subscription_id
        FROM vw_subscription_monthly_state
        GROUP BY revenue_month, subscription_id
        HAVING COUNT(*) > 1
    )

    UNION ALL

    SELECT
        'Invalid GRR/NRR',
        COUNT(*)
    FROM vw_monthly_revenue_retention
    WHERE grr_pct < 0
       OR grr_pct > 100
       OR nrr_pct < 0
)
SELECT
    check_name,
    issue_count,
    CASE
        WHEN issue_count = 0 THEN 'PASS'
        ELSE 'FAIL'
    END AS status
FROM checks;

-- 20.5 Monthly coverage
SELECT
    MIN(revenue_month) AS first_month,
    MAX(revenue_month) AS last_month,
    COUNT(*) AS months_with_active_customers
FROM vw_monthly_mrr;

-- 20.6 Final business KPI summary
SELECT
    m.revenue_month,
    m.active_customers,
    m.active_subscriptions,
    m.total_mrr,
    m.annualized_arr,
    m.arpa,
    r.grr_pct,
    r.nrr_pct,
    r.customer_retention_pct
FROM vw_monthly_mrr m
LEFT JOIN vw_monthly_revenue_retention r
  ON m.revenue_month = r.revenue_month
ORDER BY m.revenue_month;

-- 20.7 Overall record count
SELECT
    (SELECT COUNT(*) FROM customers) AS customers,
    (SELECT COUNT(*) FROM plans) AS plans,
    (SELECT COUNT(*) FROM subscriptions) AS subscriptions,
    (SELECT COUNT(*) FROM subscription_events) AS events,
    (SELECT COUNT(*) FROM payments) AS payments,
    (
        (SELECT COUNT(*) FROM customers) +
        (SELECT COUNT(*) FROM plans) +
        (SELECT COUNT(*) FROM subscriptions) +
        (SELECT COUNT(*) FROM subscription_events) +
        (SELECT COUNT(*) FROM payments)
    ) AS total_records;

-- 20.8 Final SQLite integrity check
PRAGMA integrity_check;
