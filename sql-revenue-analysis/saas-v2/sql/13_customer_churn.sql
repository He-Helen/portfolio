-- ============================================================
-- 13_customer_churn.sql
-- Phase 2.6 | Customer Churn & Cohort Retention
-- SQLite | Read-only analytics
-- Analysis window: 2026-01-01 through 2026-05-31
-- Definition: active at month end if start_date <= month_end
--             and (end_date IS NULL OR end_date > month_end).
-- An end_date is treated as the first inactive date.
-- ============================================================

-- 2.6.1 Customer status as of 2026-05-31
WITH customer_status AS (
    SELECT c.customer_id, c.signup_date, c.region,
           c.acquisition_channel,
           CASE WHEN EXISTS (
               SELECT 1 FROM subscriptions s
               WHERE s.customer_id = c.customer_id
                 AND date(s.start_date) <= date('2026-05-31')
                 AND (s.end_date IS NULL OR date(s.end_date) > date('2026-05-31'))
           ) THEN 'Active' ELSE 'Inactive' END AS customer_status
    FROM customers c
)
SELECT customer_id, signup_date, region, acquisition_channel, customer_status
FROM customer_status ORDER BY customer_id;

-- 2.6.2 Monthly churned customers (active at previous month end,
--       inactive at current month end)
WITH months(month_start) AS (
    VALUES ('2026-01-01'), ('2026-02-01'), ('2026-03-01'),
           ('2026-04-01'), ('2026-05-01')
), status AS (
    SELECT m.month_start, c.customer_id,
           CASE WHEN EXISTS (
               SELECT 1 FROM subscriptions s
               WHERE s.customer_id = c.customer_id
                 AND date(s.start_date) <= date(m.month_start, '-1 day')
                 AND (s.end_date IS NULL OR date(s.end_date) > date(m.month_start, '-1 day'))
           ) THEN 1 ELSE 0 END AS previous_active,
           CASE WHEN EXISTS (
               SELECT 1 FROM subscriptions s
               WHERE s.customer_id = c.customer_id
                 AND date(s.start_date) <= date(m.month_start, '+1 month', '-1 day')
                 AND (s.end_date IS NULL OR date(s.end_date) > date(m.month_start, '+1 month', '-1 day'))
           ) THEN 1 ELSE 0 END AS active_at_month_end
    FROM months m CROSS JOIN customers c
)
SELECT substr(month_start, 1, 7) AS month,
       SUM(CASE WHEN previous_active = 1 AND active_at_month_end = 0
                THEN 1 ELSE 0 END) AS churned_customers
FROM status GROUP BY month_start ORDER BY month_start;

-- 2.6.3 Monthly churn rate (previous month-end active base)
WITH months(month_start) AS (
    VALUES ('2026-01-01'), ('2026-02-01'), ('2026-03-01'),
           ('2026-04-01'), ('2026-05-01')
), status AS (
    SELECT m.month_start, c.customer_id,
           CASE WHEN EXISTS (
               SELECT 1 FROM subscriptions s
               WHERE s.customer_id = c.customer_id
                 AND date(s.start_date) <= date(m.month_start, '-1 day')
                 AND (s.end_date IS NULL OR date(s.end_date) > date(m.month_start, '-1 day'))
           ) THEN 1 ELSE 0 END AS previous_active,
           CASE WHEN EXISTS (
               SELECT 1 FROM subscriptions s
               WHERE s.customer_id = c.customer_id
                 AND date(s.start_date) <= date(m.month_start, '+1 month', '-1 day')
                 AND (s.end_date IS NULL OR date(s.end_date) > date(m.month_start, '+1 month', '-1 day'))
           ) THEN 1 ELSE 0 END AS active_at_month_end
    FROM months m CROSS JOIN customers c
), monthly_summary AS (
    SELECT month_start,
           SUM(previous_active) AS starting_customers,
           SUM(CASE WHEN previous_active = 1 AND active_at_month_end = 0
                    THEN 1 ELSE 0 END) AS churned_customers
    FROM status GROUP BY month_start
)
SELECT substr(month_start, 1, 7) AS month, starting_customers,
       churned_customers,
       ROUND(100.0 * churned_customers / NULLIF(starting_customers, 0), 2)
           AS churn_rate_pct
FROM monthly_summary ORDER BY month_start;

-- 2.6.4 First-subscription cohort retention at each month end
-- M0 means active at the end of the acquisition month.
-- Customers who begin and end before that month-end are not M0 retained.
WITH months(month_start) AS (
    VALUES ('2026-01-01'), ('2026-02-01'), ('2026-03-01'),
           ('2026-04-01'), ('2026-05-01')
), first_subscription AS (
    SELECT customer_id,
           date(MIN(date(start_date)), 'start of month') AS cohort_month
    FROM subscriptions
    WHERE start_date IS NOT NULL
    GROUP BY customer_id
), cohort_grid AS (
    SELECT f.customer_id, f.cohort_month, m.month_start,
           (CAST(strftime('%Y', m.month_start) AS INTEGER)
            - CAST(strftime('%Y', f.cohort_month) AS INTEGER)) * 12
           + CAST(strftime('%m', m.month_start) AS INTEGER)
           - CAST(strftime('%m', f.cohort_month) AS INTEGER) AS month_number,
           CASE WHEN EXISTS (
               SELECT 1 FROM subscriptions s
               WHERE s.customer_id = f.customer_id
                 AND date(s.start_date) <= date(m.month_start, '+1 month', '-1 day')
                 AND (s.end_date IS NULL OR date(s.end_date) > date(m.month_start, '+1 month', '-1 day'))
           ) THEN 1 ELSE 0 END AS retained
    FROM first_subscription f JOIN months m
      ON m.month_start >= f.cohort_month
    WHERE f.cohort_month BETWEEN date('2026-01-01') AND date('2026-05-01')
), cohort_sizes AS (
    SELECT cohort_month, COUNT(*) AS cohort_size
    FROM first_subscription
    WHERE cohort_month BETWEEN date('2026-01-01') AND date('2026-05-01')
    GROUP BY cohort_month
)
SELECT substr(g.cohort_month, 1, 7) AS cohort_month,
       g.month_number, z.cohort_size,
       SUM(g.retained) AS retained_customers,
       ROUND(100.0 * SUM(g.retained) / NULLIF(z.cohort_size, 0), 2)
           AS retention_rate_pct
FROM cohort_grid g JOIN cohort_sizes z ON g.cohort_month = z.cohort_month
GROUP BY g.cohort_month, g.month_number, z.cohort_size
ORDER BY g.cohort_month, g.month_number;

-- 2.6.5 Regional inactivity among customers who have subscribed
WITH subscribed_customers AS (
    SELECT c.customer_id, c.region,
           CASE WHEN EXISTS (
               SELECT 1 FROM subscriptions s
               WHERE s.customer_id = c.customer_id
                 AND date(s.start_date) <= date('2026-05-31')
                 AND (s.end_date IS NULL OR date(s.end_date) > date('2026-05-31'))
           ) THEN 1 ELSE 0 END AS is_active
    FROM customers c
    WHERE EXISTS (
        SELECT 1 FROM subscriptions s
        WHERE s.customer_id = c.customer_id
          AND date(s.start_date) <= date('2026-05-31')
    )
)
SELECT region,
       COUNT(*) AS total_subscribed_customers,
       SUM(is_active) AS active_customers,
       COUNT(*) - SUM(is_active) AS inactive_customers,
       ROUND(100.0 * (COUNT(*) - SUM(is_active)) / NULLIF(COUNT(*), 0), 2)
           AS inactive_rate_pct
FROM subscribed_customers
GROUP BY region ORDER BY inactive_rate_pct DESC, region;

-- 2.6.6 Data validation
-- Note: This checks referential integrity, date ordering and count consistency;
-- it does not validate all possible billing or event-history anomalies.
WITH data_checks AS (
    SELECT
      (SELECT COUNT(*) FROM subscriptions s LEFT JOIN customers c
         ON s.customer_id = c.customer_id WHERE c.customer_id IS NULL)
           AS orphan_subscriptions,
      (SELECT COUNT(*) FROM subscriptions
         WHERE start_date IS NULL OR date(start_date) IS NULL
            OR (end_date IS NOT NULL AND
                (date(end_date) IS NULL OR date(end_date) < date(start_date))))
           AS invalid_subscription_dates,
      (SELECT COUNT(*) FROM subscriptions s
         WHERE date(s.start_date) <= date('2026-05-31')
           AND (s.end_date IS NULL OR date(s.end_date) > date('2026-05-31')))
           AS active_subscriptions,
      (SELECT COUNT(*) FROM customers c WHERE EXISTS (
          SELECT 1 FROM subscriptions s
          WHERE s.customer_id = c.customer_id
            AND date(s.start_date) <= date('2026-05-31')
            AND (s.end_date IS NULL OR date(s.end_date) > date('2026-05-31'))
      )) AS active_customers,
      (SELECT COUNT(*) FROM customers) AS total_customers
)
SELECT *, total_customers - active_customers AS inactive_customers,
       CASE WHEN orphan_subscriptions = 0
                 AND invalid_subscription_dates = 0
                 AND active_customers <= active_subscriptions
                 AND active_customers <= total_customers
            THEN 'PASS' ELSE 'REVIEW' END AS validation_status
FROM data_checks;
