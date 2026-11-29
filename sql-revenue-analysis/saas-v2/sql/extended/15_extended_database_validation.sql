
-- ============================================================
-- 15_extended_database_validation.sql
-- Phase 2.8.1 | Extended Database Validation
-- Target: saas_analytics_extended.db
-- ============================================================

-- 15.1 Database identity
PRAGMA database_list;

-- 15.2 Row counts
SELECT 'customers' AS table_name, COUNT(*) AS row_count
FROM customers
UNION ALL
SELECT 'plans', COUNT(*) FROM plans
UNION ALL
SELECT 'subscriptions', COUNT(*) FROM subscriptions
UNION ALL
SELECT 'subscription_events', COUNT(*) FROM subscription_events
UNION ALL
SELECT 'payments', COUNT(*) FROM payments;

-- 15.3 Expected row counts
WITH actual AS (
    SELECT 'customers' AS table_name, COUNT(*) AS actual_rows FROM customers
    UNION ALL SELECT 'plans', COUNT(*) FROM plans
    UNION ALL SELECT 'subscriptions', COUNT(*) FROM subscriptions
    UNION ALL SELECT 'subscription_events', COUNT(*) FROM subscription_events
    UNION ALL SELECT 'payments', COUNT(*) FROM payments
),
expected AS (
    SELECT 'customers' AS table_name, 5000 AS expected_rows
    UNION ALL SELECT 'plans', 4
    UNION ALL SELECT 'subscriptions', 6500
    UNION ALL SELECT 'subscription_events', 12000
    UNION ALL SELECT 'payments', 45000
)
SELECT
    a.table_name,
    a.actual_rows,
    e.expected_rows,
    CASE
        WHEN a.actual_rows = e.expected_rows THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status
FROM actual a
JOIN expected e USING (table_name)
ORDER BY a.table_name;

-- 15.4 Duplicate primary keys
SELECT 'customers' AS table_name,
       COUNT(*) - COUNT(DISTINCT customer_id) AS duplicate_count
FROM customers
UNION ALL
SELECT 'plans', COUNT(*) - COUNT(DISTINCT plan_id)
FROM plans
UNION ALL
SELECT 'subscriptions', COUNT(*) - COUNT(DISTINCT subscription_id)
FROM subscriptions
UNION ALL
SELECT 'subscription_events', COUNT(*) - COUNT(DISTINCT event_id)
FROM subscription_events
UNION ALL
SELECT 'payments', COUNT(*) - COUNT(DISTINCT payment_id)
FROM payments;

-- 15.5 Foreign key integrity
-- Expected: zero returned rows
PRAGMA foreign_key_check;

-- 15.6 Database integrity
-- Expected: ok
PRAGMA integrity_check;

-- 15.7 Contract amount integrity
SELECT
    COUNT(*) AS total_subscriptions,
    SUM(
        CASE
            WHEN contract_price_cents IS NULL
              OR contract_price_cents <= 0
              OR ABS(contract_price * 100 - contract_price_cents) > 0.01
            THEN 1 ELSE 0
        END
    ) AS invalid_contract_amounts
FROM subscriptions;

-- 15.8 Date ranges
SELECT 'customers' AS source,
       MIN(signup_date) AS first_date,
       MAX(signup_date) AS last_date
FROM customers
UNION ALL
SELECT 'subscriptions', MIN(start_date), MAX(start_date)
FROM subscriptions
UNION ALL
SELECT 'subscription_events', MIN(event_date), MAX(event_date)
FROM subscription_events
UNION ALL
SELECT 'payments', MIN(payment_date), MAX(payment_date)
FROM payments;

-- 15.9 Event type distribution
SELECT
    event_type,
    COUNT(*) AS event_count,
    COUNT(DISTINCT subscription_id) AS affected_subscriptions
FROM subscription_events
GROUP BY event_type
ORDER BY event_count DESC;

-- 15.10 Payment type and status
SELECT
    payment_type,
    payment_status,
    COUNT(*) AS transaction_count,
    ROUND(SUM(amount), 2) AS total_amount
FROM payments
GROUP BY payment_type, payment_status
ORDER BY payment_type, payment_status;

-- 15.11 Total record count
SELECT
    (SELECT COUNT(*) FROM customers) +
    (SELECT COUNT(*) FROM plans) +
    (SELECT COUNT(*) FROM subscriptions) +
    (SELECT COUNT(*) FROM subscription_events) +
    (SELECT COUNT(*) FROM payments) AS total_records;
