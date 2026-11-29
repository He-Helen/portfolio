
-- ============================================================
-- 16_historical_subscription_state.sql
-- Phase 2.8.2 | Historical Subscription State
-- Monthly snapshot: 2025-01 through 2026-10
-- ============================================================

DROP VIEW IF EXISTS vw_subscription_monthly_state;

CREATE VIEW vw_subscription_monthly_state AS
WITH RECURSIVE months(month_start) AS (
    SELECT date('2025-01-01')

    UNION ALL

    SELECT date(month_start, '+1 month')
    FROM months
    WHERE month_start < date('2026-10-01')
),

snapshots AS (
    SELECT
        m.month_start,
        date(m.month_start, '+1 month', '-1 day') AS month_end,
        s.subscription_id,
        s.customer_id,
        s.plan_id AS initial_plan_id,
        s.billing_cycle AS initial_billing_cycle,
        s.contract_price_cents AS initial_price_cents,
        s.start_date,
        s.end_date
    FROM months m
    JOIN subscriptions s
      ON date(s.start_date)
         <= date(m.month_start, '+1 month', '-1 day')
     AND (
          s.end_date IS NULL
          OR date(s.end_date)
             >= date(m.month_start, '+1 month', '-1 day')
     )
),

state_lookup AS (
    SELECT
        x.*,

        COALESCE(
            (
                SELECT e.new_plan_id
                FROM subscription_events e
                WHERE e.subscription_id = x.subscription_id
                  AND e.new_plan_id IS NOT NULL
                  AND date(e.effective_date) <= x.month_end
                ORDER BY date(e.effective_date) DESC,
                         e.event_id DESC
                LIMIT 1
            ),
            x.initial_plan_id
        ) AS current_plan_id,

        COALESCE(
            (
                SELECT e.new_billing_cycle
                FROM subscription_events e
                WHERE e.subscription_id = x.subscription_id
                  AND e.new_billing_cycle IS NOT NULL
                  AND date(e.effective_date) <= x.month_end
                ORDER BY date(e.effective_date) DESC,
                         e.event_id DESC
                LIMIT 1
            ),
            x.initial_billing_cycle
        ) AS current_billing_cycle,

        COALESCE(
            (
                SELECT e.new_contract_price_cents
                FROM subscription_events e
                WHERE e.subscription_id = x.subscription_id
                  AND e.new_contract_price_cents IS NOT NULL
                  AND date(e.effective_date) <= x.month_end
                ORDER BY date(e.effective_date) DESC,
                         e.event_id DESC
                LIMIT 1
            ),
            x.initial_price_cents
        ) AS current_contract_price_cents

    FROM snapshots x
)

SELECT
    strftime('%Y-%m', month_start) AS revenue_month,
    month_end,
    subscription_id,
    customer_id,
    start_date,
    end_date,
    current_plan_id AS plan_id,
    current_billing_cycle AS billing_cycle,
    current_contract_price_cents AS contract_price_cents,

    CASE
        WHEN current_billing_cycle = 'Annual'
        THEN current_contract_price_cents / 12.0
        WHEN current_billing_cycle = 'Monthly'
        THEN current_contract_price_cents * 1.0
        ELSE NULL
    END AS mrr_cents

FROM state_lookup;

-- 16.1 Monthly active subscription counts
SELECT
    revenue_month,
    COUNT(*) AS active_subscriptions,
    COUNT(DISTINCT customer_id) AS active_customers
FROM vw_subscription_monthly_state
GROUP BY revenue_month
ORDER BY revenue_month;

-- 16.2 Contract state sample
SELECT
    revenue_month,
    subscription_id,
    customer_id,
    plan_id,
    billing_cycle,
    ROUND(contract_price_cents / 100.0, 2)
        AS contract_price,
    ROUND(mrr_cents / 100.0, 2) AS mrr
FROM vw_subscription_monthly_state
ORDER BY subscription_id, revenue_month
LIMIT 50;

-- 16.3 Invalid monthly states
-- Expected: zero
SELECT
    COUNT(*) AS invalid_state_count
FROM vw_subscription_monthly_state
WHERE mrr_cents IS NULL
   OR mrr_cents <= 0
   OR billing_cycle NOT IN ('Monthly', 'Annual');

-- 16.4 Duplicate subscription-month combinations
-- Expected: zero rows
SELECT
    revenue_month,
    subscription_id,
    COUNT(*) AS duplicate_count
FROM vw_subscription_monthly_state
GROUP BY revenue_month, subscription_id
HAVING COUNT(*) > 1;
