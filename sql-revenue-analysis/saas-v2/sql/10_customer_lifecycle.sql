
-- ============================================================
-- SaaS Revenue & Retention Analytics | Phase 2.3
-- Customer Lifecycle Analytics
-- 客户生命周期分析
--
-- Database: saas_analytics.db
-- SQL Dialect: SQLite
-- Status: Validated on sample data
-- Mode: READ-ONLY
--
-- Business Rules / 业务口径:
-- 1. Customer-level metrics use DISTINCT customer_id.
-- 2. Cancellation effective_date determines churn timing.
-- 3. Month-end active status excludes canceled customers.
-- 4. Beginning customers = prior month-end active customers.
-- 5. Churn and retention denominators use beginning customers.
-- 6. No reactivation is present in the current test dataset.
-- 7. NULL rates indicate an undefined denominator.
--
-- Test Period: 2026-01 through 2026-05
-- ============================================================


-- ============================================================
-- Step 2.3.1 | Customer & Subscription Inventory
-- 客户及订阅基础盘点
-- Expected: 3 customers, 3 subscriptions
-- ============================================================

SELECT
    (SELECT COUNT(*) FROM customers)
        AS total_customers,
    (SELECT COUNT(*) FROM subscriptions)
        AS total_subscriptions,
    (SELECT COUNT(DISTINCT customer_id)
     FROM subscriptions)
        AS customers_with_subscriptions;


-- ============================================================
-- Step 2.3.2 | Monthly Active Subscriptions
-- 月末活跃订阅及客户
--
-- Cancellation effective_date overrides stored end_date.
-- 取消事件生效日优先于订阅表中的结束日期。
--
-- Expected active customers:
-- Jan=2, Feb=3, Mar=2, Apr=2, May=2
-- ============================================================

WITH RECURSIVE months(month_start) AS (
    SELECT DATE('2026-01-01')
    UNION ALL
    SELECT DATE(month_start, '+1 month')
    FROM months
    WHERE month_start < '2026-05-01'
),
month_ends AS (
    SELECT
        STRFTIME('%Y-%m', month_start) AS month,
        DATE(month_start, '+1 month', '-1 day')
            AS month_end
    FROM months
),
cancellations AS (
    SELECT
        subscription_id,
        MIN(DATE(effective_date)) AS cancellation_date
    FROM subscription_events
    WHERE LOWER(TRIM(event_type)) = 'canceled'
    GROUP BY subscription_id
),
active_subscriptions AS (
    SELECT
        m.month,
        m.month_end,
        s.subscription_id,
        s.customer_id
    FROM month_ends AS m
    JOIN subscriptions AS s
        ON DATE(s.start_date) <= m.month_end
    LEFT JOIN cancellations AS c
        ON s.subscription_id = c.subscription_id
    WHERE
        (s.end_date IS NULL
         OR DATE(s.end_date) > m.month_end)
        AND
        (c.cancellation_date IS NULL
         OR c.cancellation_date > m.month_end)
)
SELECT
    m.month,
    m.month_end,
    COUNT(a.subscription_id) AS active_subscriptions,
    COUNT(DISTINCT a.customer_id) AS active_customers
FROM month_ends AS m
LEFT JOIN active_subscriptions AS a
    ON m.month = a.month
GROUP BY m.month, m.month_end
ORDER BY m.month;


-- ============================================================
-- Step 2.3.3 | Customer Churn & Churn Rate
-- 客户流失人数及流失率
--
-- Churn = beginning-active customers no longer active
--         at month-end.
--
-- Churn Rate = Churned / Beginning Active * 100
--
-- Expected:
-- Mar churned=1, churn_rate=33.33%
-- Jan churn_rate=NULL
-- ============================================================

WITH RECURSIVE months(month_start) AS (
    SELECT DATE('2026-01-01')
    UNION ALL
    SELECT DATE(month_start, '+1 month')
    FROM months
    WHERE month_start < '2026-05-01'
),
month_ends AS (
    SELECT
        STRFTIME('%Y-%m', month_start) AS month,
        DATE(month_start, '-1 day') AS beginning_date,
        DATE(month_start, '+1 month', '-1 day')
            AS ending_date
    FROM months
),
cancellations AS (
    SELECT
        subscription_id,
        MIN(DATE(effective_date)) AS cancellation_date
    FROM subscription_events
    WHERE LOWER(TRIM(event_type)) = 'canceled'
    GROUP BY subscription_id
),
customer_status AS (
    SELECT
        m.month,
        s.customer_id,
        MAX(CASE
            WHEN DATE(s.start_date) <= m.beginning_date
             AND (s.end_date IS NULL
                  OR DATE(s.end_date) > m.beginning_date)
             AND (c.cancellation_date IS NULL
                  OR c.cancellation_date > m.beginning_date)
            THEN 1 ELSE 0
        END) AS beginning_active,
        MAX(CASE
            WHEN DATE(s.start_date) <= m.ending_date
             AND (s.end_date IS NULL
                  OR DATE(s.end_date) > m.ending_date)
             AND (c.cancellation_date IS NULL
                  OR c.cancellation_date > m.ending_date)
            THEN 1 ELSE 0
        END) AS ending_active
    FROM month_ends AS m
    CROSS JOIN subscriptions AS s
    LEFT JOIN cancellations AS c
        ON s.subscription_id = c.subscription_id
    GROUP BY m.month, s.customer_id
),
monthly AS (
    SELECT
        month,
        SUM(beginning_active) AS beginning_customers,
        SUM(CASE
            WHEN beginning_active = 1
             AND ending_active = 0
            THEN 1 ELSE 0
        END) AS churned_customers
    FROM customer_status
    GROUP BY month
)
SELECT
    month,
    beginning_customers,
    churned_customers,
    CASE
        WHEN beginning_customers > 0
        THEN ROUND(
            100.0 * churned_customers
            / beginning_customers, 2
        )
        ELSE NULL
    END AS customer_churn_rate_pct
FROM monthly
ORDER BY month;


-- ============================================================
-- Step 2.3.4 | New Customer Acquisition
-- 新客户获取及环比增长
--
-- New Customer = first subscription start month
-- Acquisition Growth = (Current - Previous) / Previous * 100
--
-- Expected:
-- New customers: 2, 1, 0, 0, 0
-- Feb growth=-50%; Mar growth=-100%
-- ============================================================

WITH RECURSIVE months(month_start) AS (
    SELECT DATE('2026-01-01')
    UNION ALL
    SELECT DATE(month_start, '+1 month')
    FROM months
    WHERE month_start < '2026-05-01'
),
first_subscription AS (
    SELECT
        customer_id,
        MIN(DATE(start_date)) AS first_start_date
    FROM subscriptions
    GROUP BY customer_id
),
monthly_new AS (
    SELECT
        STRFTIME('%Y-%m', m.month_start) AS month,
        COUNT(f.customer_id) AS new_customers
    FROM months AS m
    LEFT JOIN first_subscription AS f
        ON STRFTIME('%Y-%m', f.first_start_date)
         = STRFTIME('%Y-%m', m.month_start)
    GROUP BY m.month_start
),
growth AS (
    SELECT
        month,
        new_customers,
        LAG(new_customers) OVER (
            ORDER BY month
        ) AS previous_new_customers
    FROM monthly_new
)
SELECT
    month,
    new_customers,
    previous_new_customers,
    CASE
        WHEN previous_new_customers > 0
        THEN ROUND(
            100.0 *
            (new_customers - previous_new_customers)
            / previous_new_customers, 2
        )
        ELSE NULL
    END AS acquisition_growth_pct
FROM growth
ORDER BY month;


-- ============================================================
-- Step 2.3.5 | Net Customer Growth
-- 客户净增长
--
-- Net Growth = New Customers - Churned Customers
--
-- Expected: 2, 1, -1, 0, 0
-- ============================================================

WITH RECURSIVE months(month_start) AS (
    SELECT DATE('2026-01-01')
    UNION ALL
    SELECT DATE(month_start, '+1 month')
    FROM months
    WHERE month_start < '2026-05-01'
),
periods AS (
    SELECT
        STRFTIME('%Y-%m', month_start) AS month,
        DATE(month_start, '-1 day') AS beginning_date,
        DATE(month_start, '+1 month', '-1 day')
            AS ending_date
    FROM months
),
cancellations AS (
    SELECT
        subscription_id,
        MIN(DATE(effective_date)) AS cancellation_date
    FROM subscription_events
    WHERE LOWER(TRIM(event_type)) = 'canceled'
    GROUP BY subscription_id
),
customer_dates AS (
    SELECT
        customer_id,
        MIN(DATE(start_date)) AS first_start_date
    FROM subscriptions
    GROUP BY customer_id
),
status AS (
    SELECT
        p.month,
        s.customer_id,
        MAX(CASE
            WHEN DATE(s.start_date) <= p.beginning_date
             AND (s.end_date IS NULL
                  OR DATE(s.end_date) > p.beginning_date)
             AND (c.cancellation_date IS NULL
                  OR c.cancellation_date > p.beginning_date)
            THEN 1 ELSE 0
        END) AS beginning_active,
        MAX(CASE
            WHEN DATE(s.start_date) <= p.ending_date
             AND (s.end_date IS NULL
                  OR DATE(s.end_date) > p.ending_date)
             AND (c.cancellation_date IS NULL
                  OR c.cancellation_date > p.ending_date)
            THEN 1 ELSE 0
        END) AS ending_active
    FROM periods AS p
    CROSS JOIN subscriptions AS s
    LEFT JOIN cancellations AS c
        ON s.subscription_id = c.subscription_id
    GROUP BY p.month, s.customer_id
)
SELECT
    st.month,
    SUM(CASE
        WHEN STRFTIME('%Y-%m', d.first_start_date) = st.month
        THEN 1 ELSE 0
    END) AS new_customers,
    SUM(CASE
        WHEN st.beginning_active = 1
         AND st.ending_active = 0
        THEN 1 ELSE 0
    END) AS churned_customers,
    SUM(CASE
        WHEN STRFTIME('%Y-%m', d.first_start_date) = st.month
        THEN 1 ELSE 0
    END)
    -
    SUM(CASE
        WHEN st.beginning_active = 1
         AND st.ending_active = 0
        THEN 1 ELSE 0
    END) AS net_customer_growth
FROM status AS st
JOIN customer_dates AS d
    ON st.customer_id = d.customer_id
GROUP BY st.month
ORDER BY st.month;


-- ============================================================
-- Step 2.3.6 | Customer Retention Rate
-- 客户留存率
--
-- Retained = Active at beginning AND active at ending
-- Retention = Retained / Beginning Customers * 100
--
-- Expected:
-- Jan=NULL, Feb=100%, Mar=66.67%,
-- Apr=100%, May=100%
-- ============================================================

WITH RECURSIVE months(month_start) AS (
    SELECT DATE('2026-01-01')
    UNION ALL
    SELECT DATE(month_start, '+1 month')
    FROM months
    WHERE month_start < '2026-05-01'
),
periods AS (
    SELECT
        STRFTIME('%Y-%m', month_start) AS month,
        DATE(month_start, '-1 day') AS beginning_date,
        DATE(month_start, '+1 month', '-1 day')
            AS ending_date
    FROM months
),
cancellations AS (
    SELECT
        subscription_id,
        MIN(DATE(effective_date)) AS cancellation_date
    FROM subscription_events
    WHERE LOWER(TRIM(event_type)) = 'canceled'
    GROUP BY subscription_id
),
status AS (
    SELECT
        p.month,
        s.customer_id,
        MAX(CASE
            WHEN DATE(s.start_date) <= p.beginning_date
             AND (s.end_date IS NULL
                  OR DATE(s.end_date) > p.beginning_date)
             AND (c.cancellation_date IS NULL
                  OR c.cancellation_date > p.beginning_date)
            THEN 1 ELSE 0
        END) AS beginning_active,
        MAX(CASE
            WHEN DATE(s.start_date) <= p.ending_date
             AND (s.end_date IS NULL
                  OR DATE(s.end_date) > p.ending_date)
             AND (c.cancellation_date IS NULL
                  OR c.cancellation_date > p.ending_date)
            THEN 1 ELSE 0
        END) AS ending_active
    FROM periods AS p
    CROSS JOIN subscriptions AS s
    LEFT JOIN cancellations AS c
        ON s.subscription_id = c.subscription_id
    GROUP BY p.month, s.customer_id
),
monthly AS (
    SELECT
        month,
        SUM(beginning_active) AS beginning_customers,
        SUM(CASE
            WHEN beginning_active = 1
             AND ending_active = 1
            THEN 1 ELSE 0
        END) AS retained_customers
    FROM status
    GROUP BY month
)
SELECT
    month,
    beginning_customers,
    retained_customers,
    CASE
        WHEN beginning_customers > 0
        THEN ROUND(
            100.0 * retained_customers
            / beginning_customers, 2
        )
        ELSE NULL
    END AS customer_retention_rate_pct
FROM monthly
ORDER BY month;


-- ============================================================
-- Step 2.3.7 | Customer Lifecycle Reconciliation
-- 客户生命周期数量核对
--
-- Ending = Beginning + New + Returning - Churned
--
-- Returning customers are previously acquired customers
-- inactive at the beginning but active at the ending.
--
-- Expected: 5 rows, all PASS
-- ============================================================

WITH RECURSIVE months(month_start) AS (
    SELECT DATE('2026-01-01')
    UNION ALL
    SELECT DATE(month_start, '+1 month')
    FROM months
    WHERE month_start < '2026-05-01'
),
periods AS (
    SELECT
        STRFTIME('%Y-%m', month_start) AS month,
        DATE(month_start, '-1 day') AS beginning_date,
        DATE(month_start, '+1 month', '-1 day')
            AS ending_date
    FROM months
),
cancellations AS (
    SELECT
        subscription_id,
        MIN(DATE(effective_date)) AS cancellation_date
    FROM subscription_events
    WHERE LOWER(TRIM(event_type)) = 'canceled'
    GROUP BY subscription_id
),
first_subscription AS (
    SELECT
        customer_id,
        MIN(DATE(start_date)) AS first_start_date
    FROM subscriptions
    GROUP BY customer_id
),
customer_status AS (
    SELECT
        p.month,
        s.customer_id,
        MAX(CASE
            WHEN DATE(s.start_date) <= p.beginning_date
             AND (s.end_date IS NULL
                  OR DATE(s.end_date) > p.beginning_date)
             AND (c.cancellation_date IS NULL
                  OR c.cancellation_date > p.beginning_date)
            THEN 1 ELSE 0
        END) AS beginning_active,
        MAX(CASE
            WHEN DATE(s.start_date) <= p.ending_date
             AND (s.end_date IS NULL
                  OR DATE(s.end_date) > p.ending_date)
             AND (c.cancellation_date IS NULL
                  OR c.cancellation_date > p.ending_date)
            THEN 1 ELSE 0
        END) AS ending_active
    FROM periods AS p
    CROSS JOIN subscriptions AS s
    LEFT JOIN cancellations AS c
        ON s.subscription_id = c.subscription_id
    GROUP BY p.month, s.customer_id
),
monthly AS (
    SELECT
        st.month,
        SUM(st.beginning_active) AS beginning_customers,
        SUM(CASE
            WHEN STRFTIME('%Y-%m', f.first_start_date) = st.month
             AND st.ending_active = 1
            THEN 1 ELSE 0
        END) AS new_customers,
        SUM(CASE
            WHEN st.beginning_active = 0
             AND st.ending_active = 1
             AND STRFTIME('%Y-%m', f.first_start_date) < st.month
            THEN 1 ELSE 0
        END) AS returning_customers,
        SUM(CASE
            WHEN st.beginning_active = 1
             AND st.ending_active = 0
            THEN 1 ELSE 0
        END) AS churned_customers,
        SUM(st.ending_active) AS ending_customers
    FROM customer_status AS st
    JOIN first_subscription AS f
        ON st.customer_id = f.customer_id
    GROUP BY st.month
)
SELECT
    month,
    beginning_customers,
    new_customers,
    returning_customers,
    churned_customers,
    ending_customers,
    beginning_customers
        + new_customers
        + returning_customers
        - churned_customers
        AS calculated_ending_customers,
    CASE
        WHEN ending_customers =
             beginning_customers
             + new_customers
             + returning_customers
             - churned_customers
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status
FROM monthly
ORDER BY month;


-- ============================================================
-- Phase 2.3 | Validation Summary
--
-- Sample data results:
-- Total Customers: 3
-- Total Subscriptions: 3
-- May Ending Active Customers: 2
-- March Churned Customers: 1
-- March Churn Rate: 33.33%
-- March Retention Rate: 66.67%
-- Reconciliation: 5/5 PASS
--
-- Limitations:
-- 1. Small synthetic dataset (3 customers).
-- 2. Reactivation scenarios are not fully tested.
-- 3. Same-month acquisition and cancellation need
--    additional event-level reconciliation tests.
-- 4. Contract changes and MRR movements are handled
--    separately in the revenue analysis.
--
-- Phase 2.3 completed for current test scenarios.
-- ============================================================
