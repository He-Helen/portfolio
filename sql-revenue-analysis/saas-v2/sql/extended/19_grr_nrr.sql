
-- ============================================================
-- 19_grr_nrr.sql
-- Phase 2.8.5 | Gross and Net Revenue Retention
-- Depends on: 18_mrr_bridge.sql
-- ============================================================

-- 19.1 Monthly revenue retention
DROP VIEW IF EXISTS vw_monthly_revenue_retention;

CREATE VIEW vw_monthly_revenue_retention AS
WITH retention_components AS (
    SELECT
        revenue_month,

        SUM(starting_mrr_cents)
            AS starting_mrr_cents,

        SUM(
            CASE WHEN movement_type = 'Churn'
                 THEN starting_mrr_cents ELSE 0 END
        ) AS churn_mrr_cents,

        SUM(
            CASE WHEN movement_type = 'Contraction'
                 THEN -mrr_change_cents ELSE 0 END
        ) AS contraction_mrr_cents,

        SUM(
            CASE WHEN movement_type = 'Expansion'
                 THEN mrr_change_cents ELSE 0 END
        ) AS expansion_mrr_cents,

        SUM(
            CASE WHEN starting_mrr_cents > 0
                 THEN 1 ELSE 0 END
        ) AS starting_customers,

        SUM(
            CASE WHEN starting_mrr_cents > 0
                   AND ending_mrr_cents > 0
                 THEN 1 ELSE 0 END
        ) AS retained_customers

    FROM vw_customer_mrr_movements
    GROUP BY revenue_month
)

SELECT
    revenue_month,

    starting_customers,
    retained_customers,

    ROUND(starting_mrr_cents / 100.0, 2)
        AS starting_mrr,

    ROUND(churn_mrr_cents / 100.0, 2)
        AS churn_mrr,

    ROUND(contraction_mrr_cents / 100.0, 2)
        AS contraction_mrr,

    ROUND(expansion_mrr_cents / 100.0, 2)
        AS expansion_mrr,

    ROUND(
        100.0 * (
            starting_mrr_cents
            - churn_mrr_cents
            - contraction_mrr_cents
        ) / NULLIF(starting_mrr_cents, 0),
        2
    ) AS grr_pct,

    ROUND(
        100.0 * (
            starting_mrr_cents
            - churn_mrr_cents
            - contraction_mrr_cents
            + expansion_mrr_cents
        ) / NULLIF(starting_mrr_cents, 0),
        2
    ) AS nrr_pct,

    ROUND(
        100.0 * retained_customers
        / NULLIF(starting_customers, 0),
        2
    ) AS customer_retention_pct

FROM retention_components;

-- 19.2 Monthly GRR and NRR
SELECT *
FROM vw_monthly_revenue_retention
ORDER BY revenue_month;

-- 19.3 GRR / NRR trend summary
SELECT
    revenue_month,
    grr_pct,
    nrr_pct,
    customer_retention_pct,
    CASE
        WHEN nrr_pct >= 100 THEN 'Existing revenue maintained/grown'
        WHEN nrr_pct < 100 THEN 'Existing revenue declined'
        ELSE 'N/A'
    END AS retention_interpretation
FROM vw_monthly_revenue_retention
ORDER BY revenue_month;

-- 19.4 Retention by region
-- Region is taken from the customer master table.
SELECT
    m.revenue_month,
    c.region,

    ROUND(
        SUM(m.starting_mrr_cents) / 100.0, 2
    ) AS starting_mrr,

    ROUND(
        100.0 * SUM(
            CASE
                WHEN m.starting_mrr_cents > 0
                THEN MIN(
                    m.starting_mrr_cents,
                    m.ending_mrr_cents
                )
                ELSE 0
            END
        ) / NULLIF(SUM(m.starting_mrr_cents), 0),
        2
    ) AS grr_pct,

    ROUND(
        100.0 * SUM(
            CASE
                WHEN m.starting_mrr_cents > 0
                THEN m.ending_mrr_cents
                ELSE 0
            END
        ) / NULLIF(SUM(m.starting_mrr_cents), 0),
        2
    ) AS nrr_pct

FROM vw_customer_mrr_movements m
JOIN customers c ON m.customer_id = c.customer_id
GROUP BY m.revenue_month, c.region
HAVING SUM(m.starting_mrr_cents) > 0
ORDER BY m.revenue_month, c.region;

-- 19.5 Retention validation
-- Expected: zero rows
SELECT *
FROM vw_monthly_revenue_retention
WHERE grr_pct < 0
   OR grr_pct > 100
   OR nrr_pct < 0
   OR customer_retention_pct < 0
   OR customer_retention_pct > 100;
