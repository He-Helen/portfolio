
-- ============================================================
-- 18_mrr_bridge.sql
-- Phase 2.8.4 | Customer-level MRR Bridge
-- Depends on: 17_historical_mrr.sql
-- ============================================================

-- 18.1 Customer first-ever MRR month
DROP VIEW IF EXISTS vw_customer_first_mrr;

CREATE VIEW vw_customer_first_mrr AS
SELECT
    customer_id,
    MIN(revenue_month) AS first_mrr_month
FROM vw_customer_mrr
GROUP BY customer_id;

-- 18.2 Customer MRR movements
DROP VIEW IF EXISTS vw_customer_mrr_movements;

CREATE VIEW vw_customer_mrr_movements AS
WITH RECURSIVE months(month_start) AS (
    SELECT date('2025-02-01')

    UNION ALL

    SELECT date(month_start, '+1 month')
    FROM months
    WHERE month_start < date('2026-10-01')
),

month_pairs AS (
    SELECT
        strftime('%Y-%m', month_start) AS revenue_month,
        strftime(
            '%Y-%m',
            date(month_start, '-1 month')
        ) AS previous_month
    FROM months
),

customer_months AS (
    SELECT
        mp.revenue_month,
        mp.previous_month,
        c.customer_id
    FROM month_pairs mp
    CROSS JOIN customers c
),

amounts AS (
    SELECT
        cm.revenue_month,
        cm.customer_id,
        COALESCE(prev.customer_mrr_cents, 0)
            AS starting_mrr_cents,
        COALESCE(curr.customer_mrr_cents, 0)
            AS ending_mrr_cents,
        first_mrr.first_mrr_month
    FROM customer_months cm
    LEFT JOIN vw_customer_mrr prev
      ON prev.customer_id = cm.customer_id
     AND prev.revenue_month = cm.previous_month
    LEFT JOIN vw_customer_mrr curr
      ON curr.customer_id = cm.customer_id
     AND curr.revenue_month = cm.revenue_month
    LEFT JOIN vw_customer_first_mrr first_mrr
      ON first_mrr.customer_id = cm.customer_id
),

classified AS (
    SELECT
        revenue_month,
        customer_id,
        starting_mrr_cents,
        ending_mrr_cents,

        CASE
            WHEN starting_mrr_cents = 0
             AND ending_mrr_cents > 0
             AND first_mrr_month = revenue_month
            THEN 'New'

            WHEN starting_mrr_cents = 0
             AND ending_mrr_cents > 0
             AND first_mrr_month < revenue_month
            THEN 'Reactivation'

            WHEN starting_mrr_cents > 0
             AND ending_mrr_cents = 0
            THEN 'Churn'

            WHEN starting_mrr_cents > 0
             AND ending_mrr_cents > starting_mrr_cents
            THEN 'Expansion'

            WHEN starting_mrr_cents > 0
             AND ending_mrr_cents < starting_mrr_cents
            THEN 'Contraction'

            WHEN starting_mrr_cents > 0
             AND ending_mrr_cents = starting_mrr_cents
            THEN 'Unchanged'

            ELSE 'Inactive'
        END AS movement_type

    FROM amounts
)

SELECT
    revenue_month,
    customer_id,
    starting_mrr_cents,
    ending_mrr_cents,
    movement_type,
    ending_mrr_cents - starting_mrr_cents
        AS mrr_change_cents
FROM classified
WHERE starting_mrr_cents > 0
   OR ending_mrr_cents > 0;

-- 18.3 Monthly MRR Bridge
DROP VIEW IF EXISTS vw_monthly_mrr_bridge;

CREATE VIEW vw_monthly_mrr_bridge AS
WITH movement_summary AS (
    SELECT
        revenue_month,

        SUM(starting_mrr_cents)
            AS starting_mrr_cents,

        SUM(ending_mrr_cents)
            AS ending_mrr_cents,

        SUM(CASE WHEN movement_type = 'New'
                 THEN mrr_change_cents ELSE 0 END)
            AS new_mrr_cents,

        SUM(CASE WHEN movement_type = 'Reactivation'
                 THEN mrr_change_cents ELSE 0 END)
            AS reactivation_mrr_cents,

        SUM(CASE WHEN movement_type = 'Expansion'
                 THEN mrr_change_cents ELSE 0 END)
            AS expansion_mrr_cents,

        SUM(CASE WHEN movement_type = 'Contraction'
                 THEN -mrr_change_cents ELSE 0 END)
            AS contraction_mrr_cents,

        SUM(CASE WHEN movement_type = 'Churn'
                 THEN -mrr_change_cents ELSE 0 END)
            AS churn_mrr_cents

    FROM vw_customer_mrr_movements
    GROUP BY revenue_month
)

SELECT
    revenue_month,
    ROUND(starting_mrr_cents / 100.0, 2) AS starting_mrr,
    ROUND(new_mrr_cents / 100.0, 2) AS new_mrr,
    ROUND(reactivation_mrr_cents / 100.0, 2)
        AS reactivation_mrr,
    ROUND(expansion_mrr_cents / 100.0, 2)
        AS expansion_mrr,
    ROUND(contraction_mrr_cents / 100.0, 2)
        AS contraction_mrr,
    ROUND(churn_mrr_cents / 100.0, 2) AS churn_mrr,
    ROUND(ending_mrr_cents / 100.0, 2) AS ending_mrr,

    ROUND(
        (
            starting_mrr_cents
            + new_mrr_cents
            + reactivation_mrr_cents
            + expansion_mrr_cents
            - contraction_mrr_cents
            - churn_mrr_cents
            - ending_mrr_cents
        ) / 100.0,
        2
    ) AS reconciliation_difference

FROM movement_summary;

-- 18.4 Monthly MRR Bridge results
SELECT *
FROM vw_monthly_mrr_bridge
ORDER BY revenue_month;

-- 18.5 Movement counts
SELECT
    revenue_month,
    movement_type,
    COUNT(*) AS customer_count,
    ROUND(SUM(mrr_change_cents) / 100.0, 2)
        AS net_mrr_change
FROM vw_customer_mrr_movements
GROUP BY revenue_month, movement_type
ORDER BY revenue_month, movement_type;

-- 18.6 Bridge reconciliation
-- Expected: zero rows
SELECT *
FROM vw_monthly_mrr_bridge
WHERE ABS(reconciliation_difference) > 0.01;
