
-- ============================================================
-- 11 | Phase 2.4 Cohort Retention Analysis
-- 11 | 第二阶段：客户同期群留存分析
-- ============================================================
-- Purpose / 目的
-- Analyze customer retention by acquisition cohort.
-- 按首次订阅月份分析客户留存表现。
--
-- Metrics / 核心指标
-- 1. Monthly Cohort Retention
-- 2. Retention Rate Matrix
-- 3. Retained Customer Counts
-- 4. Cohort Churn Rate
-- 5. Latest Cohort Retention
-- 6. Data Quality Validation
--
-- Business Rules / 业务规则
-- 1. Cohort month = customer's earliest subscription start month.
--    Cohort 月份 = 客户首次订阅月份。
--
-- 2. Active = subscription started and not yet canceled.
--    活跃 = 订阅已开始且尚未取消。
--
-- 3. Cancellation effective_date is the activity cutoff.
--    取消事件的 effective_date 是活跃状态截止日期。
--
-- 4. Month 0 represents the acquisition month.
--    Month 0 表示客户首次订阅月份。
--
-- 5. Future unobserved months remain NULL, not zero.
--    尚未观察到的月份使用 NULL，不记为零。
--
-- All statements are read-only.
-- 所有语句均为只读查询。
-- ============================================================


-- ============================================================
-- 2.4.1 | Monthly Cohort Retention
-- 2.4.1 | 月度同期群留存率
-- ============================================================
-- Expected / 预期：
-- January cohort: 2 customers, 100% retention through May.
-- February cohort: 1 customer, 0% retention from March.
-- Total: 9 rows.
-- 一月 Cohort 2 人持续留存；二月 Cohort 1 人在三月流失。
-- 共返回 9 行。

WITH RECURSIVE
months AS (
    SELECT
        '2026-01' AS month,
        DATE('2026-01-01', '+1 month', '-1 day') AS month_end

    UNION ALL

    SELECT
        STRFTIME('%Y-%m', DATE(month || '-01', '+1 month')),
        DATE(month || '-01', '+2 months', '-1 day')
    FROM months
    WHERE month < '2026-05'
),

first_subscription AS (
    SELECT
        customer_id,
        MIN(start_date) AS first_start_date,
        STRFTIME('%Y-%m', MIN(start_date)) AS cohort_month
    FROM subscriptions
    GROUP BY customer_id
),

cancellation_dates AS (
    SELECT
        subscription_id,
        MIN(effective_date) AS cancellation_date
    FROM subscription_events
    WHERE LOWER(TRIM(event_type)) = 'canceled'
    GROUP BY subscription_id
),

customer_activity AS (
    SELECT
        f.customer_id,
        f.cohort_month,
        m.month,

        (
            CAST(SUBSTR(m.month, 1, 4) AS INTEGER) * 12
            + CAST(SUBSTR(m.month, 6, 2) AS INTEGER)
            - CAST(SUBSTR(f.cohort_month, 1, 4) AS INTEGER) * 12
            - CAST(SUBSTR(f.cohort_month, 6, 2) AS INTEGER)
        ) AS months_since_acquisition,

        CASE
            WHEN EXISTS (
                SELECT 1
                FROM subscriptions AS s
                LEFT JOIN cancellation_dates AS c
                    ON s.subscription_id = c.subscription_id
                WHERE s.customer_id = f.customer_id
                  AND s.start_date <= m.month_end
                  AND (
                      s.end_date IS NULL
                      OR s.end_date > m.month_end
                  )
                  AND (
                      c.cancellation_date IS NULL
                      OR c.cancellation_date > m.month_end
                  )
            )
            THEN 1 ELSE 0
        END AS is_active

    FROM first_subscription AS f
    JOIN months AS m
        ON m.month >= f.cohort_month
),

cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(*) AS cohort_size
    FROM first_subscription
    GROUP BY cohort_month
),

monthly_retention AS (
    SELECT
        cohort_month,
        month,
        months_since_acquisition,
        SUM(is_active) AS retained_customers
    FROM customer_activity
    GROUP BY
        cohort_month,
        month,
        months_since_acquisition
)

SELECT
    r.cohort_month,
    r.month,
    r.months_since_acquisition AS cohort_age,
    s.cohort_size,
    r.retained_customers,
    ROUND(
        100.0 * r.retained_customers
        / NULLIF(s.cohort_size, 0),
        2
    ) AS retention_rate_pct

FROM monthly_retention AS r
JOIN cohort_sizes AS s
    ON r.cohort_month = s.cohort_month

ORDER BY
    r.cohort_month,
    r.months_since_acquisition;


-- ============================================================
-- 2.4.2 | Cohort Retention Rate Matrix
-- 2.4.2 | 同期群留存率矩阵
-- ============================================================
-- Expected / 预期：
-- 2026-01: 100, 100, 100, 100, 100
-- 2026-02: 100,   0,   0,   0, NULL
--
-- Pivot monthly retention into a cohort heatmap structure.
-- 将月度留存率转换为适合热力图展示的宽表。

WITH RECURSIVE
months AS (
    SELECT '2026-01' AS month
    UNION ALL
    SELECT STRFTIME('%Y-%m', DATE(month || '-01', '+1 month'))
    FROM months
    WHERE month < '2026-05'
),

first_subscription AS (
    SELECT
        customer_id,
        STRFTIME('%Y-%m', MIN(start_date)) AS cohort_month
    FROM subscriptions
    GROUP BY customer_id
),

cancellations AS (
    SELECT
        subscription_id,
        MIN(effective_date) AS cancellation_date
    FROM subscription_events
    WHERE LOWER(TRIM(event_type)) = 'canceled'
    GROUP BY subscription_id
),

activity AS (
    SELECT
        f.customer_id,
        f.cohort_month,
        m.month,

        (
            CAST(SUBSTR(m.month, 1, 4) AS INTEGER) * 12
            + CAST(SUBSTR(m.month, 6, 2) AS INTEGER)
            - CAST(SUBSTR(f.cohort_month, 1, 4) AS INTEGER) * 12
            - CAST(SUBSTR(f.cohort_month, 6, 2) AS INTEGER)
        ) AS cohort_age,

        CASE WHEN EXISTS (
            SELECT 1
            FROM subscriptions AS s
            LEFT JOIN cancellations AS c
                ON s.subscription_id = c.subscription_id
            WHERE s.customer_id = f.customer_id
              AND s.start_date <= DATE(m.month || '-01', '+1 month', '-1 day')
              AND (
                  s.end_date IS NULL
                  OR s.end_date > DATE(m.month || '-01', '+1 month', '-1 day')
              )
              AND (
                  c.cancellation_date IS NULL
                  OR c.cancellation_date > DATE(m.month || '-01', '+1 month', '-1 day')
              )
        ) THEN 1 ELSE 0 END AS is_active

    FROM first_subscription AS f
    JOIN months AS m
        ON m.month >= f.cohort_month
),

retention AS (
    SELECT
        cohort_month,
        cohort_age,
        ROUND(
            100.0 * SUM(is_active) / COUNT(*),
            2
        ) AS retention_rate_pct
    FROM activity
    GROUP BY cohort_month, cohort_age
)

SELECT
    cohort_month,
    MAX(CASE WHEN cohort_age = 0
        THEN retention_rate_pct END) AS month_0,
    MAX(CASE WHEN cohort_age = 1
        THEN retention_rate_pct END) AS month_1,
    MAX(CASE WHEN cohort_age = 2
        THEN retention_rate_pct END) AS month_2,
    MAX(CASE WHEN cohort_age = 3
        THEN retention_rate_pct END) AS month_3,
    MAX(CASE WHEN cohort_age = 4
        THEN retention_rate_pct END) AS month_4

FROM retention
GROUP BY cohort_month
ORDER BY cohort_month;


-- ============================================================
-- 2.4.3 | Cohort Retained Customer Counts
-- 2.4.3 | 同期群留存客户人数矩阵
-- ============================================================
-- Expected / 预期：
-- January: cohort_size=2, counts 2,2,2,2,2.
-- February: cohort_size=1, counts 1,0,0,0,NULL.
--
-- Count customers instead of calculating percentages.
-- 展示留存人数，而非百分比。

WITH RECURSIVE
months AS (
    SELECT '2026-01' AS month
    UNION ALL
    SELECT STRFTIME('%Y-%m', DATE(month || '-01', '+1 month'))
    FROM months
    WHERE month < '2026-05'
),

first_subscription AS (
    SELECT
        customer_id,
        STRFTIME('%Y-%m', MIN(start_date)) AS cohort_month
    FROM subscriptions
    GROUP BY customer_id
),

cancellations AS (
    SELECT
        subscription_id,
        MIN(effective_date) AS cancellation_date
    FROM subscription_events
    WHERE LOWER(TRIM(event_type)) = 'canceled'
    GROUP BY subscription_id
),

activity AS (
    SELECT
        f.customer_id,
        f.cohort_month,

        (
            CAST(SUBSTR(m.month, 1, 4) AS INTEGER) * 12
            + CAST(SUBSTR(m.month, 6, 2) AS INTEGER)
            - CAST(SUBSTR(f.cohort_month, 1, 4) AS INTEGER) * 12
            - CAST(SUBSTR(f.cohort_month, 6, 2) AS INTEGER)
        ) AS cohort_age,

        CASE WHEN EXISTS (
            SELECT 1
            FROM subscriptions AS s
            LEFT JOIN cancellations AS c
                ON s.subscription_id = c.subscription_id
            WHERE s.customer_id = f.customer_id
              AND s.start_date <= DATE(m.month || '-01', '+1 month', '-1 day')
              AND (
                  s.end_date IS NULL
                  OR s.end_date > DATE(m.month || '-01', '+1 month', '-1 day')
              )
              AND (
                  c.cancellation_date IS NULL
                  OR c.cancellation_date > DATE(m.month || '-01', '+1 month', '-1 day')
              )
        ) THEN 1 ELSE 0 END AS is_active

    FROM first_subscription AS f
    JOIN months AS m
        ON m.month >= f.cohort_month
),

counts AS (
    SELECT
        cohort_month,
        cohort_age,
        SUM(is_active) AS retained_customers
    FROM activity
    GROUP BY cohort_month, cohort_age
),

sizes AS (
    SELECT
        cohort_month,
        COUNT(*) AS cohort_size
    FROM first_subscription
    GROUP BY cohort_month
)

SELECT
    c.cohort_month,
    s.cohort_size,

    MAX(CASE WHEN cohort_age = 0
        THEN retained_customers END) AS month_0,
    MAX(CASE WHEN cohort_age = 1
        THEN retained_customers END) AS month_1,
    MAX(CASE WHEN cohort_age = 2
        THEN retained_customers END) AS month_2,
    MAX(CASE WHEN cohort_age = 3
        THEN retained_customers END) AS month_3,
    MAX(CASE WHEN cohort_age = 4
        THEN retained_customers END) AS month_4

FROM counts AS c
JOIN sizes AS s
    ON c.cohort_month = s.cohort_month
GROUP BY c.cohort_month, s.cohort_size
ORDER BY c.cohort_month;


-- ============================================================
-- 2.4.4 | Cohort Churn Rate
-- 2.4.4 | 同期群客户流失率
-- ============================================================
-- Expected / 预期：
-- January cohort: 0% churn after acquisition.
-- February cohort: 100% churn in March.
-- Acquisition month: NULL.
--
-- Churn = Active at previous month-end but inactive
--         at current month-end.
-- 流失 = 上月末活跃，本月末不再活跃。
--
-- Denominator = previous month active customers.
-- 分母 = 上月末活跃客户数。

WITH RECURSIVE
months AS (
    SELECT '2026-01' AS month
    UNION ALL
    SELECT STRFTIME('%Y-%m', DATE(month || '-01', '+1 month'))
    FROM months
    WHERE month < '2026-05'
),

first_subscription AS (
    SELECT
        customer_id,
        STRFTIME('%Y-%m', MIN(start_date)) AS cohort_month
    FROM subscriptions
    GROUP BY customer_id
),

cancellations AS (
    SELECT
        subscription_id,
        MIN(effective_date) AS cancellation_date
    FROM subscription_events
    WHERE LOWER(TRIM(event_type)) = 'canceled'
    GROUP BY subscription_id
),

activity AS (
    SELECT
        f.customer_id,
        f.cohort_month,
        m.month,

        CASE WHEN EXISTS (
            SELECT 1
            FROM subscriptions AS s
            LEFT JOIN cancellations AS c
                ON s.subscription_id = c.subscription_id
            WHERE s.customer_id = f.customer_id
              AND s.start_date <= DATE(m.month || '-01', '+1 month', '-1 day')
              AND (
                  s.end_date IS NULL
                  OR s.end_date > DATE(m.month || '-01', '+1 month', '-1 day')
              )
              AND (
                  c.cancellation_date IS NULL
                  OR c.cancellation_date > DATE(m.month || '-01', '+1 month', '-1 day')
              )
        ) THEN 1 ELSE 0 END AS is_active

    FROM first_subscription AS f
    JOIN months AS m
        ON m.month >= f.cohort_month
),

status AS (
    SELECT
        *,
        LAG(is_active) OVER (
            PARTITION BY customer_id
            ORDER BY month
        ) AS previous_active
    FROM activity
),

monthly AS (
    SELECT
        cohort_month,
        month,

        SUM(COALESCE(previous_active, 0))
            AS beginning_customers,

        SUM(
            CASE
                WHEN previous_active = 1 AND is_active = 0
                THEN 1 ELSE 0
            END
        ) AS churned_customers

    FROM status
    GROUP BY cohort_month, month
)

SELECT
    cohort_month,
    month,
    beginning_customers,
    churned_customers,

    CASE
        WHEN month = cohort_month THEN NULL
        WHEN beginning_customers > 0 THEN
            ROUND(
                100.0 * churned_customers / beginning_customers,
                2
            )
        ELSE NULL
    END AS cohort_churn_rate_pct

FROM monthly
ORDER BY cohort_month, month;


-- ============================================================
-- 2.4.5 | Latest Cohort Retention Summary
-- 2.4.5 | 最新月份同期群留存概览
-- ============================================================
-- Expected / 预期：
-- January: 2 customers, 2 active, 100%.
-- February: 1 customer, 0 active, 0%.
--
-- Evaluate each cohort as of May 31, 2026.
-- 以 2026-05-31 为观察截止日。

WITH
first_subscription AS (
    SELECT
        customer_id,
        STRFTIME('%Y-%m', MIN(start_date)) AS cohort_month
    FROM subscriptions
    GROUP BY customer_id
),

cancellations AS (
    SELECT
        subscription_id,
        MIN(effective_date) AS cancellation_date
    FROM subscription_events
    WHERE LOWER(TRIM(event_type)) = 'canceled'
    GROUP BY subscription_id
),

activity AS (
    SELECT
        f.customer_id,
        f.cohort_month,

        CASE WHEN EXISTS (
            SELECT 1
            FROM subscriptions AS s
            LEFT JOIN cancellations AS c
                ON s.subscription_id = c.subscription_id
            WHERE s.customer_id = f.customer_id
              AND s.start_date <= '2026-05-31'
              AND (
                  s.end_date IS NULL
                  OR s.end_date > '2026-05-31'
              )
              AND (
                  c.cancellation_date IS NULL
                  OR c.cancellation_date > '2026-05-31'
              )
        ) THEN 1 ELSE 0 END AS latest_active

    FROM first_subscription AS f
    WHERE f.cohort_month <= '2026-05'
)

SELECT
    cohort_month,
    COUNT(*) AS cohort_size,
    SUM(latest_active) AS latest_active_customers,
    COUNT(*) - SUM(latest_active) AS inactive_customers,

    ROUND(
        100.0 * SUM(latest_active) / COUNT(*),
        2
    ) AS latest_retention_rate_pct

FROM activity
GROUP BY cohort_month
ORDER BY cohort_month;


-- ============================================================
-- 2.4.6 | Cohort Data Quality Validation
-- 2.4.6 | 同期群数据质量验证
-- ============================================================
-- Expected / 预期：
-- total_subscriptions = 3
-- cohort_customers = 3
-- invalid_start_dates = 0
-- invalid_cancellation_dates = 0
-- fk_violations = 0
-- validation_status = PASS
--
-- Read-only checks / 只读检查。

WITH
subscription_check AS (
    SELECT
        COUNT(*) AS total_subscriptions,
        SUM(
            CASE
                WHEN start_date IS NULL
                  OR DATE(start_date) IS NULL
                THEN 1 ELSE 0
            END
        ) AS invalid_start_dates
    FROM subscriptions
),

cohort_check AS (
    SELECT
        COUNT(DISTINCT customer_id) AS cohort_customers
    FROM subscriptions
    WHERE start_date IS NOT NULL
      AND DATE(start_date) IS NOT NULL
),

event_check AS (
    SELECT
        SUM(
            CASE
                WHEN LOWER(TRIM(event_type)) = 'canceled'
                 AND (
                     effective_date IS NULL
                     OR DATE(effective_date) IS NULL
                 )
                THEN 1 ELSE 0
            END
        ) AS invalid_cancellation_dates
    FROM subscription_events
),

foreign_key_check AS (
    SELECT COUNT(*) AS fk_violations
    FROM pragma_foreign_key_check
)

SELECT
    s.total_subscriptions,
    c.cohort_customers,
    s.invalid_start_dates,

    COALESCE(e.invalid_cancellation_dates, 0)
        AS invalid_cancellation_dates,

    f.fk_violations,

    CASE
        WHEN s.invalid_start_dates = 0
         AND COALESCE(e.invalid_cancellation_dates, 0) = 0
         AND f.fk_violations = 0
         AND c.cohort_customers = 3
        THEN 'PASS'
        ELSE 'REVIEW'
    END AS validation_status

FROM subscription_check AS s
CROSS JOIN cohort_check AS c
CROSS JOIN event_check AS e
CROSS JOIN foreign_key_check AS f;

-- ============================================================
-- End of 11_cohort_retention.sql
-- Phase 2.4 Complete
-- ============================================================
