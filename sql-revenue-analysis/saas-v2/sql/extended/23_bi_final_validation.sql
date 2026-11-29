
-- ============================================================
-- 23_bi_final_validation.sql
-- Phase 3.2: Final SQL Validation & Power BI Export Preparation
-- 最终数据质量验证与 Power BI 导出准备
--
-- Project: SaaS Subscription Revenue & Customer Analytics
-- Database: SQLite
-- Data Source: Synthetic SaaS Database
-- Currency: USD
-- Analysis Period: 2025-01 to 2026-10
--
-- Prerequisite / 前置文件:
-- 22_bi_dashboard_views.sql
--
-- Purpose / 文件目标:
-- 1. Validate BI dimensions and fact tables
-- 2. Reconcile MRR, customer movements and payments
-- 3. Validate retention metrics and cohort calculations
-- 4. Prepare validated datasets for Power BI
--
-- Note:
-- This script contains read-only validation queries.
-- 本文件仅执行只读验证，不修改原始数据或分析视图。
-- ============================================================

PRAGMA foreign_keys = ON;


-- ============================================================
-- 23.1 BI Object Inventory & Row Counts
-- BI 对象清单及记录数检查
-- ============================================================

-- ------------------------------------------------------------
-- 23.1A BI View Inventory
-- 检查全部 BI Views 是否存在
-- Expected: 9 views
-- ------------------------------------------------------------

SELECT
    name AS object_name,
    type AS object_type
FROM sqlite_master
WHERE type = 'view'
  AND name GLOB 'bi_*'
ORDER BY name;


-- ------------------------------------------------------------
-- 23.1B BI Dataset Row Counts
-- 检查各维度表、事实表及汇总表的记录数
-- ------------------------------------------------------------

SELECT
    'bi_dim_month' AS dataset,
    COUNT(*) AS row_count
FROM bi_dim_month

UNION ALL

SELECT
    'bi_dim_customer',
    COUNT(*)
FROM bi_dim_customer

UNION ALL

SELECT
    'bi_dim_plan',
    COUNT(*)
FROM bi_dim_plan

UNION ALL

SELECT
    'bi_fact_customer_mrr',
    COUNT(*)
FROM bi_fact_customer_mrr

UNION ALL

SELECT
    'bi_fact_subscription_monthly',
    COUNT(*)
FROM bi_fact_subscription_monthly

UNION ALL

SELECT
    'bi_monthly_kpi_summary',
    COUNT(*)
FROM bi_monthly_kpi_summary

UNION ALL

SELECT
    'bi_fact_cohort_retention',
    COUNT(*)
FROM bi_fact_cohort_retention

UNION ALL

SELECT
    'bi_fact_payment',
    COUNT(*)
FROM bi_fact_payment

UNION ALL

SELECT
    'bi_fact_customer_cohort',
    COUNT(*)
FROM bi_fact_customer_cohort;


-- ------------------------------------------------------------
-- 23.1C Analysis Period Validation
-- 检查分析时间范围
-- Expected: 2025-01 / 2026-10 / 22
-- ------------------------------------------------------------

SELECT
    MIN(revenue_month) AS first_month,
    MAX(revenue_month) AS last_month,
    COUNT(DISTINCT revenue_month) AS total_months
FROM bi_dim_month;


-- ============================================================
-- 23.2 Primary Key & Grain Validation
-- 主键唯一性及事实表粒度检查
-- ============================================================

-- ------------------------------------------------------------
-- 23.2A Dimension Key Validation
-- 维度表主键唯一性检查
-- Expected: all PASS
-- ------------------------------------------------------------

SELECT
    'Month Dimension' AS dataset,
    COUNT(*) AS total_rows,
    COUNT(DISTINCT revenue_month) AS unique_keys,
    COUNT(*) - COUNT(DISTINCT revenue_month)
        AS key_violations,
    CASE
        WHEN COUNT(*) = COUNT(DISTINCT revenue_month)
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status
FROM bi_dim_month

UNION ALL

SELECT
    'Customer Dimension',
    COUNT(*),
    COUNT(DISTINCT customer_id),
    COUNT(*) - COUNT(DISTINCT customer_id),
    CASE
        WHEN COUNT(*) = COUNT(DISTINCT customer_id)
        THEN 'PASS'
        ELSE 'FAIL'
    END
FROM bi_dim_customer

UNION ALL

SELECT
    'Plan Dimension',
    COUNT(*),
    COUNT(DISTINCT plan_id),
    COUNT(*) - COUNT(DISTINCT plan_id),
    CASE
        WHEN COUNT(*) = COUNT(DISTINCT plan_id)
        THEN 'PASS'
        ELSE 'FAIL'
    END
FROM bi_dim_plan;


-- ------------------------------------------------------------
-- 23.2B Fact Table Grain Validation
-- 检查各事实表是否存在重复粒度
--
-- Customer MRR: customer_id + revenue_month
-- Subscription Monthly: subscription_id + revenue_month
-- Payment: payment_id
-- Customer Cohort: customer_id + observation_month
-- Cohort Benchmark: cohort_month + observation_month
-- Monthly KPI: revenue_month
--
-- Expected: all duplicate_groups = 0
-- ------------------------------------------------------------

SELECT
    'Customer MRR Fact' AS dataset,
    COUNT(*) AS duplicate_groups
FROM (
    SELECT revenue_month, customer_id
    FROM bi_fact_customer_mrr
    GROUP BY revenue_month, customer_id
    HAVING COUNT(*) > 1
)

UNION ALL

SELECT
    'Subscription Monthly Fact',
    COUNT(*)
FROM (
    SELECT revenue_month, subscription_id
    FROM bi_fact_subscription_monthly
    GROUP BY revenue_month, subscription_id
    HAVING COUNT(*) > 1
)

UNION ALL

SELECT
    'Payment Fact',
    COUNT(*)
FROM (
    SELECT payment_id
    FROM bi_fact_payment
    GROUP BY payment_id
    HAVING COUNT(*) > 1
)

UNION ALL

SELECT
    'Customer Cohort Fact',
    COUNT(*)
FROM (
    SELECT customer_id, observation_month
    FROM bi_fact_customer_cohort
    GROUP BY customer_id, observation_month
    HAVING COUNT(*) > 1
)

UNION ALL

SELECT
    'Cohort Benchmark',
    COUNT(*)
FROM (
    SELECT cohort_month, observation_month
    FROM bi_fact_cohort_retention
    GROUP BY cohort_month, observation_month
    HAVING COUNT(*) > 1
)

UNION ALL

SELECT
    'Monthly KPI Summary',
    COUNT(*)
FROM (
    SELECT revenue_month
    FROM bi_monthly_kpi_summary
    GROUP BY revenue_month
    HAVING COUNT(*) > 1
);


-- ------------------------------------------------------------
-- 23.2C Null Key Validation
-- 检查关键关联字段是否存在 NULL
-- Expected: all zero
-- ------------------------------------------------------------

SELECT
    'Customer MRR Fact' AS dataset,
    COUNT(*) AS null_key_rows
FROM bi_fact_customer_mrr
WHERE customer_id IS NULL
   OR revenue_month IS NULL

UNION ALL

SELECT
    'Subscription Monthly Fact',
    COUNT(*)
FROM bi_fact_subscription_monthly
WHERE subscription_id IS NULL
   OR customer_id IS NULL
   OR plan_id IS NULL
   OR revenue_month IS NULL

UNION ALL

SELECT
    'Payment Fact',
    COUNT(*)
FROM bi_fact_payment
WHERE payment_id IS NULL
   OR subscription_id IS NULL
   OR customer_id IS NULL
   OR revenue_month IS NULL

UNION ALL

SELECT
    'Customer Cohort Fact',
    COUNT(*)
FROM bi_fact_customer_cohort
WHERE customer_id IS NULL
   OR cohort_month IS NULL
   OR observation_month IS NULL

UNION ALL

SELECT
    'Cohort Benchmark',
    COUNT(*)
FROM bi_fact_cohort_retention
WHERE cohort_month IS NULL
   OR observation_month IS NULL

UNION ALL

SELECT
    'Monthly KPI Summary',
    COUNT(*)
FROM bi_monthly_kpi_summary
WHERE revenue_month IS NULL;


-- ============================================================
-- 23.3 Dimension-Fact Referential Integrity
-- 维度表与事实表引用完整性检查
-- ============================================================

-- ------------------------------------------------------------
-- 23.3A Customer Key Integrity
-- 检查事实表中是否存在无法匹配的客户
-- Expected: all orphan_rows = 0
-- ------------------------------------------------------------

SELECT
    'Customer MRR Fact' AS dataset,
    COUNT(*) AS orphan_rows
FROM bi_fact_customer_mrr f
LEFT JOIN bi_dim_customer d
    ON f.customer_id = d.customer_id
WHERE d.customer_id IS NULL

UNION ALL

SELECT
    'Subscription Monthly Fact',
    COUNT(*)
FROM bi_fact_subscription_monthly f
LEFT JOIN bi_dim_customer d
    ON f.customer_id = d.customer_id
WHERE d.customer_id IS NULL

UNION ALL

SELECT
    'Payment Fact',
    COUNT(*)
FROM bi_fact_payment f
LEFT JOIN bi_dim_customer d
    ON f.customer_id = d.customer_id
WHERE d.customer_id IS NULL

UNION ALL

SELECT
    'Customer Cohort Fact',
    COUNT(*)
FROM bi_fact_customer_cohort f
LEFT JOIN bi_dim_customer d
    ON f.customer_id = d.customer_id
WHERE d.customer_id IS NULL;


-- ------------------------------------------------------------
-- 23.3B Month Key Integrity
-- 检查事实表日期能否匹配月度维度
-- Expected: all zero
-- ------------------------------------------------------------

SELECT
    'Customer MRR Fact' AS dataset,
    COUNT(*) AS orphan_months
FROM bi_fact_customer_mrr f
LEFT JOIN bi_dim_month d
    ON f.revenue_month = d.revenue_month
WHERE d.revenue_month IS NULL

UNION ALL

SELECT
    'Subscription Monthly Fact',
    COUNT(*)
FROM bi_fact_subscription_monthly f
LEFT JOIN bi_dim_month d
    ON f.revenue_month = d.revenue_month
WHERE d.revenue_month IS NULL

UNION ALL

SELECT
    'Payment Fact',
    COUNT(*)
FROM bi_fact_payment f
LEFT JOIN bi_dim_month d
    ON f.revenue_month = d.revenue_month
WHERE d.revenue_month IS NULL

UNION ALL

SELECT
    'Customer Cohort Fact - Observation Month',
    COUNT(*)
FROM bi_fact_customer_cohort f
LEFT JOIN bi_dim_month d
    ON f.observation_month = d.revenue_month
WHERE d.revenue_month IS NULL

UNION ALL

SELECT
    'Customer Cohort Fact - Cohort Month',
    COUNT(*)
FROM bi_fact_customer_cohort f
LEFT JOIN bi_dim_month d
    ON f.cohort_month = d.revenue_month
WHERE d.revenue_month IS NULL

UNION ALL

SELECT
    'Cohort Benchmark - Observation Month',
    COUNT(*)
FROM bi_fact_cohort_retention f
LEFT JOIN bi_dim_month d
    ON f.observation_month = d.revenue_month
WHERE d.revenue_month IS NULL

UNION ALL

SELECT
    'Cohort Benchmark - Cohort Month',
    COUNT(*)
FROM bi_fact_cohort_retention f
LEFT JOIN bi_dim_month d
    ON f.cohort_month = d.revenue_month
WHERE d.revenue_month IS NULL

UNION ALL

SELECT
    'Monthly KPI Summary',
    COUNT(*)
FROM bi_monthly_kpi_summary f
LEFT JOIN bi_dim_month d
    ON f.revenue_month = d.revenue_month
WHERE d.revenue_month IS NULL;


-- ------------------------------------------------------------
-- 23.3C Plan Key Integrity
-- 检查订阅月度事实表中的套餐关联
-- Expected: 0 / PASS
-- ------------------------------------------------------------

SELECT
    COUNT(*) AS orphan_plan_rows,
    CASE
        WHEN COUNT(*) = 0 THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status
FROM bi_fact_subscription_monthly f
LEFT JOIN bi_dim_plan d
    ON f.plan_id = d.plan_id
WHERE d.plan_id IS NULL;


-- ------------------------------------------------------------
-- 23.3D Payment Subscription Integrity
-- 检查支付记录与原始订阅表的关联
-- Expected: 0 / PASS
-- ------------------------------------------------------------

SELECT
    COUNT(*) AS orphan_payment_rows,
    CASE
        WHEN COUNT(*) = 0 THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status
FROM bi_fact_payment f
LEFT JOIN subscriptions s
    ON f.subscription_id = s.subscription_id
WHERE s.subscription_id IS NULL;


-- ============================================================
-- 23.4 Monthly MRR Cross-view Reconciliation
-- 月度 MRR 跨视图对账
-- ============================================================

-- ------------------------------------------------------------
-- 23.4A Customer MRR vs Subscription MRR vs MRR Bridge
-- 分别从客户层、订阅层及 MRR Bridge 汇总
--
-- Expected:
-- 22 rows
-- All differences within $0.01
-- All PASS
-- ------------------------------------------------------------
-- ============================================================
-- 23.4A Customer MRR vs Subscription MRR vs BI KPI
-- 客户层、订阅层及 BI KPI 月度 MRR 对账
-- Expected: 22 rows, all PASS
-- ============================================================

WITH customer_mrr AS (
    SELECT
        revenue_month,
        SUM(customer_mrr_cents) / 100.0 AS mrr
    FROM vw_customer_mrr
    GROUP BY revenue_month
),

subscription_mrr AS (
    SELECT
        revenue_month,
        SUM(mrr_cents) / 100.0 AS mrr
    FROM vw_subscription_monthly_state
    GROUP BY revenue_month
),

bi_customer_mrr AS (
    SELECT
        revenue_month,
        SUM(ending_mrr) AS mrr
    FROM bi_fact_customer_mrr
    GROUP BY revenue_month
)

SELECT
    d.revenue_month,

    ROUND(c.mrr, 2) AS customer_mrr,
    ROUND(s.mrr, 2) AS subscription_mrr,
    ROUND(f.mrr, 2) AS bi_customer_mrr,
    ROUND(b.total_mrr, 2) AS bi_kpi_mrr,

    ROUND(c.mrr - s.mrr, 2)
        AS customer_subscription_difference,

    ROUND(c.mrr - f.mrr, 2)
        AS customer_bi_difference,

    ROUND(c.mrr - b.total_mrr, 2)
        AS customer_kpi_difference,

    CASE
        WHEN c.mrr IS NOT NULL
         AND s.mrr IS NOT NULL
         AND f.mrr IS NOT NULL
         AND b.total_mrr IS NOT NULL
         AND ABS(c.mrr - s.mrr) < 0.011
         AND ABS(c.mrr - f.mrr) < 0.011
         AND ABS(c.mrr - b.total_mrr) < 0.011
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM bi_dim_month d

LEFT JOIN customer_mrr c
    ON d.revenue_month = c.revenue_month

LEFT JOIN subscription_mrr s
    ON d.revenue_month = s.revenue_month

LEFT JOIN bi_customer_mrr f
    ON d.revenue_month = f.revenue_month

LEFT JOIN bi_monthly_kpi_summary b
    ON d.revenue_month = b.revenue_month

ORDER BY d.revenue_month;


-- ------------------------------------------------------------
-- 23.4B Monthly MRR Bridge Reconciliation
-- 检查每个月 MRR 变动公式
--
-- Ending MRR =
-- Starting MRR + New + Reactivation + Expansion
-- - Contraction - Churn
--
-- ABS() standardizes loss movements to positive magnitudes.
-- ABS() 将流失及收缩统一为正数损失金额。
--
-- Expected: all PASS
-- ------------------------------------------------------------
-- ============================================================
-- 23.4B Monthly MRR Bridge Reconciliation
-- 月度 MRR 收入变动对账
-- Expected: 22 rows, all PASS
-- ============================================================

WITH monthly_bridge AS (
    SELECT
        revenue_month,
        starting_mrr,
        new_mrr,
        reactivation_mrr,
        expansion_mrr,
        ABS(contraction_mrr) AS contraction_mrr,
        ABS(churn_mrr) AS churn_mrr,
        total_mrr AS reported_ending_mrr,

        starting_mrr
        + new_mrr
        + reactivation_mrr
        + expansion_mrr
        - ABS(contraction_mrr)
        - ABS(churn_mrr) AS calculated_ending_mrr

    FROM bi_monthly_kpi_summary
)

SELECT
    revenue_month,
    ROUND(starting_mrr, 2) AS starting_mrr,
    ROUND(new_mrr, 2) AS new_mrr,
    ROUND(reactivation_mrr, 2) AS reactivation_mrr,
    ROUND(expansion_mrr, 2) AS expansion_mrr,
    ROUND(contraction_mrr, 2) AS contraction_mrr,
    ROUND(churn_mrr, 2) AS churn_mrr,

    ROUND(calculated_ending_mrr, 2)
        AS calculated_ending_mrr,

    ROUND(reported_ending_mrr, 2)
        AS reported_ending_mrr,

    ROUND(
        calculated_ending_mrr - reported_ending_mrr,
        2
    ) AS reconciliation_difference,

    CASE
        WHEN ABS(
            calculated_ending_mrr - reported_ending_mrr
        ) < 0.05
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM monthly_bridge
ORDER BY revenue_month;


-- ------------------------------------------------------------
-- 23.4C MRR Month-to-Month Continuity
-- 月度 MRR 连续性验证
-- Expected: 22 rows, all PASS
-- ------------------------------------------------------------

WITH monthly_continuity AS (
    SELECT
        revenue_month,
        starting_mrr,
        total_mrr AS ending_mrr,

        LAG(total_mrr) OVER (
            ORDER BY revenue_month
        ) AS previous_ending_mrr,

        LAG(revenue_month) OVER (
            ORDER BY revenue_month
        ) AS previous_month

    FROM bi_monthly_kpi_summary
)

SELECT
    revenue_month,
    previous_month,

    ROUND(previous_ending_mrr, 2)
        AS previous_ending_mrr,

    ROUND(starting_mrr, 2)
        AS current_starting_mrr,

    ROUND(
        starting_mrr - previous_ending_mrr,
        2
    ) AS difference,

    CASE
        WHEN revenue_month = '2025-01'
         AND previous_ending_mrr IS NULL
         AND ABS(starting_mrr) < 0.011
        THEN 'PASS'

        WHEN previous_month = STRFTIME(
            '%Y-%m',
            DATE(revenue_month || '-01', '-1 month')
        )
         AND ABS(
             starting_mrr - previous_ending_mrr
         ) < 0.011
        THEN 'PASS'

        ELSE 'FAIL'
    END AS validation_status

FROM monthly_continuity
ORDER BY revenue_month;


-- ------------------------------------------------------------
-- 23.4D Lifetime MRR Movement Reconciliation
-- 整个分析周期的 MRR Bridge 对账
--
-- Expected:
-- New: 396438.17
-- Reactivation: 125559.83
-- Expansion: 279541.33
-- Contraction: 87983.33
-- Churn: 118235.00
-- Ending MRR: 595321.00
-- ------------------------------------------------------------

WITH movement_totals AS (
    SELECT
        SUM(
            CASE WHEN movement_type = 'New'
                 THEN ending_mrr ELSE 0 END
        ) AS total_new_mrr,

        SUM(
            CASE WHEN movement_type = 'Reactivation'
                 THEN ending_mrr ELSE 0 END
        ) AS total_reactivation_mrr,

        SUM(
            CASE WHEN movement_type = 'Expansion'
                 THEN ending_mrr - starting_mrr
                 ELSE 0 END
        ) AS total_expansion_mrr,

        SUM(
            CASE WHEN movement_type = 'Contraction'
                 THEN starting_mrr - ending_mrr
                 ELSE 0 END
        ) AS total_contraction_mrr,

        SUM(
            CASE WHEN movement_type = 'Churn'
                 THEN starting_mrr ELSE 0 END
        ) AS total_churn_mrr

    FROM bi_fact_customer_mrr
),

latest_mrr AS (
    SELECT
        SUM(ending_mrr) AS ending_mrr
    FROM bi_fact_customer_mrr
    WHERE revenue_month = (
        SELECT MAX(revenue_month)
        FROM bi_dim_month
    )
)

SELECT
    ROUND(m.total_new_mrr, 2) AS total_new_mrr,
    ROUND(m.total_reactivation_mrr, 2)
        AS total_reactivation_mrr,
    ROUND(m.total_expansion_mrr, 2)
        AS total_expansion_mrr,
    ROUND(m.total_contraction_mrr, 2)
        AS total_contraction_mrr,
    ROUND(m.total_churn_mrr, 2)
        AS total_churn_mrr,

    ROUND(
        m.total_new_mrr
        + m.total_reactivation_mrr
        + m.total_expansion_mrr
        - m.total_contraction_mrr
        - m.total_churn_mrr,
        2
    ) AS calculated_ending_mrr,

    ROUND(l.ending_mrr, 2) AS actual_ending_mrr,

    ROUND(
        m.total_new_mrr
        + m.total_reactivation_mrr
        + m.total_expansion_mrr
        - m.total_contraction_mrr
        - m.total_churn_mrr
        - l.ending_mrr,
        2
    ) AS difference,

    CASE
        WHEN ABS(
            m.total_new_mrr
            + m.total_reactivation_mrr
            + m.total_expansion_mrr
            - m.total_contraction_mrr
            - m.total_churn_mrr
            - l.ending_mrr
        ) < 0.011
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM movement_totals m
CROSS JOIN latest_mrr l;


-- ============================================================
-- 23.5 Monthly Customer Movement Reconciliation
-- 月度客户生命周期变动对账
-- ============================================================

-- ------------------------------------------------------------
-- 23.5A Customer Movement Bridge
--
-- Ending Customers =
-- Starting Customers + New + Reactivated - Churned
--
-- Expected: 22 rows, all PASS
-- ------------------------------------------------------------

WITH customer_movements AS (
    SELECT
        revenue_month,

        SUM(starting_customer_flag)
            AS starting_customers,

        SUM(ending_customer_flag)
            AS ending_customers,

        SUM(
            CASE WHEN movement_type = 'New'
                 THEN 1 ELSE 0 END
        ) AS new_customers,

        SUM(
            CASE WHEN movement_type = 'Reactivation'
                 THEN 1 ELSE 0 END
        ) AS reactivated_customers,

        SUM(
            CASE WHEN movement_type = 'Churn'
                 THEN 1 ELSE 0 END
        ) AS churned_customers

    FROM bi_fact_customer_mrr
    GROUP BY revenue_month
)

SELECT
    revenue_month,
    starting_customers,
    new_customers,
    reactivated_customers,
    churned_customers,

    starting_customers
        + new_customers
        + reactivated_customers
        - churned_customers
        AS calculated_ending_customers,

    ending_customers,

    starting_customers
        + new_customers
        + reactivated_customers
        - churned_customers
        - ending_customers
        AS reconciliation_difference,

    CASE
        WHEN starting_customers
             + new_customers
             + reactivated_customers
             - churned_customers
             = ending_customers
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM customer_movements
ORDER BY revenue_month;


-- ------------------------------------------------------------
-- 23.5B Customer Churn & Retention Validation
--
-- Customer Churn Rate =
-- Churned Customers / Starting Customers
--
-- Customer Retention Rate =
-- Retained Starting Customers / Starting Customers
--
-- New and reactivated customers are excluded from the
-- starting-customer retention denominator.
--
-- Expected:
-- First month: NULL rates
-- Other months: churn + retention = 100%
-- ------------------------------------------------------------

WITH customer_retention AS (
    SELECT
        revenue_month,

        SUM(starting_customer_flag)
            AS starting_customers,

        SUM(
            CASE
                WHEN starting_customer_flag = 1
                 AND ending_customer_flag = 1
                THEN 1 ELSE 0
            END
        ) AS retained_customers,

        SUM(
            CASE
                WHEN starting_customer_flag = 1
                 AND ending_customer_flag = 0
                THEN 1 ELSE 0
            END
        ) AS churned_customers

    FROM bi_fact_customer_mrr
    GROUP BY revenue_month
)

SELECT
    revenue_month,
    starting_customers,
    retained_customers,
    churned_customers,

    ROUND(
        100.0 * churned_customers
        / NULLIF(starting_customers, 0),
        2
    ) AS churn_rate_pct,

    ROUND(
        100.0 * retained_customers
        / NULLIF(starting_customers, 0),
        2
    ) AS retention_rate_pct,

    CASE
        WHEN retained_customers + churned_customers
             = starting_customers
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM customer_retention
ORDER BY revenue_month;


-- ------------------------------------------------------------
-- 23.5C Lifetime Customer Movement Summary
-- 全生命周期客户变动汇总
--
-- Expected:
-- New = 5000
-- Reactivation = 1500
-- Churn = 1500
-- Ending Customers = 5000
-- ------------------------------------------------------------

WITH lifetime_movements AS (
    SELECT
        SUM(
            CASE WHEN movement_type = 'New'
                 THEN 1 ELSE 0 END
        ) AS new_customers,

        SUM(
            CASE WHEN movement_type = 'Reactivation'
                 THEN 1 ELSE 0 END
        ) AS reactivation_events,

        SUM(
            CASE WHEN movement_type = 'Churn'
                 THEN 1 ELSE 0 END
        ) AS churn_events

    FROM bi_fact_customer_mrr
),

latest_customers AS (
    SELECT
        SUM(ending_customer_flag) AS active_customers
    FROM bi_fact_customer_mrr
    WHERE revenue_month = (
        SELECT MAX(revenue_month)
        FROM bi_dim_month
    )
)

SELECT
    m.new_customers,
    m.reactivation_events,
    m.churn_events,

    m.new_customers
        + m.reactivation_events
        - m.churn_events
        AS calculated_ending_customers,

    l.active_customers AS actual_ending_customers,

    CASE
        WHEN m.new_customers
             + m.reactivation_events
             - m.churn_events
             = l.active_customers
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM lifetime_movements m
CROSS JOIN latest_customers l;


-- ============================================================
-- 23.6 GRR / NRR / ARPU Validation
-- 核心 SaaS 指标重新计算与合理性检查
-- ============================================================

-- ------------------------------------------------------------
-- 23.6A Independent SaaS KPI Calculation
-- 从客户月度事实表重新计算 SaaS KPI
--
-- GRR excludes expansion, new and reactivation MRR.
-- NRR includes expansion from starting customers only.
-- ARPU = Ending MRR / Ending Active Customers.
--
-- GRR / NRR are monthly metrics, not annual metrics.
-- ------------------------------------------------------------

WITH monthly_metrics AS (
    SELECT
        revenue_month,

        SUM(starting_mrr) AS starting_mrr,
        SUM(ending_mrr) AS ending_mrr,

        SUM(ending_customer_flag)
            AS active_customers,

        SUM(
            CASE
                WHEN movement_type = 'Expansion'
                THEN ending_mrr - starting_mrr
                ELSE 0
            END
        ) AS expansion_mrr,

        SUM(
            CASE
                WHEN movement_type = 'Contraction'
                THEN starting_mrr - ending_mrr
                ELSE 0
            END
        ) AS contraction_mrr,

        SUM(
            CASE
                WHEN movement_type = 'Churn'
                THEN starting_mrr
                ELSE 0
            END
        ) AS churn_mrr

    FROM bi_fact_customer_mrr
    GROUP BY revenue_month
)

SELECT
    revenue_month,
    active_customers,

    ROUND(starting_mrr, 2) AS starting_mrr,
    ROUND(ending_mrr, 2) AS ending_mrr,
    ROUND(ending_mrr * 12, 2) AS arr,

    ROUND(
        ending_mrr
        / NULLIF(active_customers, 0),
        2
    ) AS arpu,

    ROUND(
        100.0 * (
            starting_mrr
            - contraction_mrr
            - churn_mrr
        ) / NULLIF(starting_mrr, 0),
        2
    ) AS grr_pct,

    ROUND(
        100.0 * (
            starting_mrr
            + expansion_mrr
            - contraction_mrr
            - churn_mrr
        ) / NULLIF(starting_mrr, 0),
        2
    ) AS nrr_pct,

    ROUND(
        100.0 * (ending_mrr - starting_mrr)
        / NULLIF(starting_mrr, 0),
        2
    ) AS mrr_growth_pct

FROM monthly_metrics
ORDER BY revenue_month;


-- ------------------------------------------------------------
-- 23.6B KPI Bounds & Logical Validation
-- 指标合理性检查
--
-- GRR: 0% to 100%
-- NRR: >= GRR; can exceed 100%
-- ARPU: non-negative
--
-- Expected: zero rows
-- ------------------------------------------------------------

WITH monthly_metrics AS (
    SELECT
        revenue_month,
        SUM(starting_mrr) AS starting_mrr,
        SUM(ending_mrr) AS ending_mrr,
        SUM(ending_customer_flag) AS active_customers,

        SUM(
            CASE WHEN movement_type = 'Expansion'
                 THEN ending_mrr - starting_mrr
                 ELSE 0 END
        ) AS expansion_mrr,

        SUM(
            CASE WHEN movement_type = 'Contraction'
                 THEN starting_mrr - ending_mrr
                 ELSE 0 END
        ) AS contraction_mrr,

        SUM(
            CASE WHEN movement_type = 'Churn'
                 THEN starting_mrr
                 ELSE 0 END
        ) AS churn_mrr

    FROM bi_fact_customer_mrr
    GROUP BY revenue_month
),

kpi AS (
    SELECT
        revenue_month,

        100.0 * (
            starting_mrr - contraction_mrr - churn_mrr
        ) / NULLIF(starting_mrr, 0) AS grr_pct,

        100.0 * (
            starting_mrr + expansion_mrr
            - contraction_mrr - churn_mrr
        ) / NULLIF(starting_mrr, 0) AS nrr_pct,

        ending_mrr
        / NULLIF(active_customers, 0) AS arpu

    FROM monthly_metrics
)

SELECT *
FROM kpi
WHERE grr_pct < -0.000001
   OR grr_pct > 100.000001
   OR nrr_pct < grr_pct - 0.000001
   OR nrr_pct < -0.000001
   OR arpu < 0;


-- ------------------------------------------------------------
-- 23.6C Latest Month KPI Benchmark
-- 提取最后一个月的 KPI 汇总
--
-- Expected:
-- MRR = 595321.00
-- ARR = 7143852.00
-- Active Customers = 5000
-- ARPU = 119.06
-- GRR = 98.13%
-- NRR = 104.24%
-- ------------------------------------------------------------

SELECT *
FROM bi_monthly_kpi_summary
WHERE revenue_month = (
    SELECT MAX(revenue_month)
    FROM bi_dim_month
);


-- ============================================================
-- 23.7 Payment & Refund Reconciliation
-- 支付、重试及退款对账
-- ============================================================

-- ------------------------------------------------------------
-- 23.7A Payment Status and Type Distribution
-- 支付状态与交易类型分布
-- Expected: 4 groups
-- ------------------------------------------------------------

SELECT
    payment_status,
    payment_type,
    COUNT(*) AS payment_records,
    ROUND(SUM(payment_amount), 2) AS total_amount
FROM bi_fact_payment
GROUP BY payment_status, payment_type
ORDER BY payment_status, payment_type;


-- ------------------------------------------------------------
-- 23.7B Payment KPI Benchmark
--
-- Gross Cash Collected:
-- Successful Charge + Successful Retry
--
-- Net Cash Collected:
-- Gross Cash Collected - Successful Refunds
--
-- Payment Attempt Success Rate:
-- Successful Charge/Retry attempts
-- divided by all Charge/Retry attempts
--
-- Refunds are excluded from the success-rate denominator.
-- Retries are treated as separate payment attempts.
-- ------------------------------------------------------------

WITH payment_metrics AS (
    SELECT
        COUNT(*) AS total_payment_records,

        SUM(
            CASE
                WHEN LOWER(TRIM(payment_status)) = 'succeeded'
                 AND LOWER(TRIM(payment_type)) = 'charge'
                THEN 1 ELSE 0
            END
        ) AS successful_charges,

        SUM(
            CASE
                WHEN LOWER(TRIM(payment_status)) = 'succeeded'
                 AND LOWER(TRIM(payment_type)) = 'retry'
                THEN 1 ELSE 0
            END
        ) AS successful_retries,

        SUM(
            CASE
                WHEN LOWER(TRIM(payment_status)) = 'failed'
                 AND LOWER(TRIM(payment_type))
                     IN ('charge', 'retry')
                THEN 1 ELSE 0
            END
        ) AS failed_attempts,

        SUM(
            CASE
                WHEN LOWER(TRIM(payment_type))
                     IN ('charge', 'retry')
                THEN 1 ELSE 0
            END
        ) AS total_payment_attempts,

        SUM(
            CASE
                WHEN LOWER(TRIM(payment_status)) = 'succeeded'
                 AND LOWER(TRIM(payment_type)) = 'refund'
                THEN 1 ELSE 0
            END
        ) AS successful_refunds,

        SUM(
            CASE
                WHEN LOWER(TRIM(payment_status)) = 'succeeded'
                 AND LOWER(TRIM(payment_type))
                     IN ('charge', 'retry')
                THEN payment_amount
                ELSE 0
            END
        ) AS gross_cash_collected,

        SUM(
            CASE
                WHEN LOWER(TRIM(payment_status)) = 'succeeded'
                 AND LOWER(TRIM(payment_type)) = 'refund'
                THEN -payment_amount
                ELSE 0
            END
        ) AS refund_amount,

        SUM(collected_revenue) AS net_cash_collected

    FROM bi_fact_payment
)

SELECT
    total_payment_records,
    successful_charges,
    successful_retries,
    failed_attempts,
    total_payment_attempts,
    successful_refunds,

    ROUND(gross_cash_collected, 2)
        AS gross_cash_collected,

    ROUND(refund_amount, 2)
        AS refund_amount,

    ROUND(net_cash_collected, 2)
        AS net_cash_collected,

    ROUND(
        100.0 * (
            successful_charges + successful_retries
        ) / NULLIF(total_payment_attempts, 0),
        2
    ) AS payment_attempt_success_rate_pct,

    ROUND(
        100.0 * refund_amount
        / NULLIF(gross_cash_collected, 0),
        2
    ) AS refund_amount_rate_pct,

    CASE
        WHEN ABS(
            gross_cash_collected
            - refund_amount
            - net_cash_collected
        ) < 0.011
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM payment_metrics;


-- ------------------------------------------------------------
-- 23.7C Source Payment vs BI Payment Reconciliation
-- 原始支付表与 BI 支付事实表对账
--
-- Expected:
-- 45000 / 45000
-- 8975116.00 / 8975116.00
-- Difference = 0
-- ------------------------------------------------------------

WITH source_payment AS (
    SELECT
        COUNT(*) AS source_records,

        SUM(
            CASE
                WHEN LOWER(TRIM(payment_status)) = 'succeeded'
                THEN amount
                ELSE 0
            END
        ) AS source_net_cash

    FROM payments
),

fact_payment AS (
    SELECT
        COUNT(*) AS fact_records,
        SUM(collected_revenue) AS fact_net_cash
    FROM bi_fact_payment
)

SELECT
    s.source_records,
    f.fact_records,

    ROUND(s.source_net_cash, 2)
        AS source_net_cash,

    ROUND(f.fact_net_cash, 2)
        AS fact_net_cash,

    ROUND(
        s.source_net_cash - f.fact_net_cash,
        2
    ) AS cash_difference,

    CASE
        WHEN s.source_records = f.fact_records
         AND ABS(
             s.source_net_cash - f.fact_net_cash
         ) < 0.011
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM source_payment s
CROSS JOIN fact_payment f;


-- ------------------------------------------------------------
-- 23.7D Payment Sign & Classification Validation
-- 检查支付、退款金额方向及状态分类
--
-- Charge / Retry: positive amount
-- Refund: negative amount
--
-- Expected: zero rows
-- ------------------------------------------------------------

SELECT
    payment_id,
    payment_date,
    payment_status,
    payment_type,
    payment_amount,
    collected_revenue

FROM bi_fact_payment

WHERE (
    LOWER(TRIM(payment_type)) IN ('charge', 'retry')
    AND payment_amount <= 0
)

OR (
    LOWER(TRIM(payment_type)) = 'refund'
    AND payment_amount >= 0
)

OR (
    LOWER(TRIM(payment_status)) = 'failed'
    AND collected_revenue <> 0
)

OR (
    LOWER(TRIM(payment_status)) = 'succeeded'
    AND ABS(collected_revenue - payment_amount) > 0.01
)

OR payment_amount IS NULL
OR collected_revenue IS NULL
OR payment_status IS NULL
OR payment_type IS NULL

OR LOWER(TRIM(payment_type))
    NOT IN ('charge', 'retry', 'refund')

OR LOWER(TRIM(payment_status))
    NOT IN ('succeeded', 'failed');


-- ============================================================
-- 23.8 Customer Cohort Cross-view Validation
-- 客户级留存与汇总 Cohort 对账
-- ============================================================

-- ------------------------------------------------------------
-- 23.8A Cohort Coverage Validation
--
-- Cohort definition:
-- First month with positive customer MRR.
--
-- Retention definition:
-- Active customer MRR > 0 in the observation month.
--
-- Reactivated customers can return to retained status.
-- This is active retention, not continuous retention.
--
-- Expected:
-- 5000 unique customers
-- 21 cohorts
-- ------------------------------------------------------------

SELECT
    COUNT(*) AS cohort_fact_rows,

    COUNT(DISTINCT customer_id)
        AS unique_customers,

    COUNT(DISTINCT cohort_month)
        AS total_cohorts,

    MIN(cohort_month) AS first_cohort,

    MAX(cohort_month) AS latest_cohort,

    MAX(observation_month)
        AS latest_observation_month

FROM bi_fact_customer_cohort;


-- ------------------------------------------------------------
-- 23.8B Customer-level vs Aggregate Cohort Reconciliation
-- 客户级事实表重新汇总，与 Cohort Benchmark 比较
--
-- Expected: zero rows
-- Only discrepancies are returned.
-- ------------------------------------------------------------

WITH customer_cohort AS (
    SELECT
        cohort_month,
        observation_month,
        month_index,

        SUM(cohort_customer_flag)
            AS cohort_size,

        SUM(retained_customer_flag)
            AS retained_customers,

        ROUND(
            100.0 * SUM(retained_customer_flag)
            / NULLIF(SUM(cohort_customer_flag), 0),
            2
        ) AS retention_pct

    FROM bi_fact_customer_cohort

    GROUP BY
        cohort_month,
        observation_month,
        month_index
),

all_keys AS (
    SELECT cohort_month, observation_month
    FROM customer_cohort

    UNION

    SELECT cohort_month, observation_month
    FROM bi_fact_cohort_retention
)

SELECT
    k.cohort_month,
    k.observation_month,

    c.month_index AS fact_month_index,
    b.month_index AS benchmark_month_index,

    c.cohort_size AS fact_cohort_size,
    b.cohort_size AS benchmark_cohort_size,

    c.retained_customers AS fact_retained_customers,
    b.retained_customers AS benchmark_retained_customers,

    c.retention_pct AS fact_retention_pct,
    b.retention_pct AS benchmark_retention_pct

FROM all_keys k

LEFT JOIN customer_cohort c
    ON k.cohort_month = c.cohort_month
   AND k.observation_month = c.observation_month

LEFT JOIN bi_fact_cohort_retention b
    ON k.cohort_month = b.cohort_month
   AND k.observation_month = b.observation_month

WHERE c.cohort_month IS NULL
   OR b.cohort_month IS NULL
   OR c.month_index <> b.month_index
   OR c.cohort_size <> b.cohort_size
   OR c.retained_customers <> b.retained_customers
   OR ABS(c.retention_pct - b.retention_pct) > 0.01

ORDER BY k.cohort_month, k.observation_month;


-- ------------------------------------------------------------
-- 23.8C Month Zero Retention Validation
-- 检查所有 Cohort 在 M0 是否为 100%
-- Expected: 21 rows, all PASS
-- ------------------------------------------------------------

SELECT
    cohort_month,

    SUM(cohort_customer_flag) AS cohort_size,

    SUM(retained_customer_flag)
        AS retained_customers,

    ROUND(
        100.0 * SUM(retained_customer_flag)
        / NULLIF(SUM(cohort_customer_flag), 0),
        2
    ) AS retention_pct,

    CASE
        WHEN SUM(cohort_customer_flag)
             = SUM(retained_customer_flag)
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM bi_fact_customer_cohort
WHERE month_index = 0

GROUP BY cohort_month
ORDER BY cohort_month;


-- ------------------------------------------------------------
-- 23.8D Cohort Bounds & Observation Window Validation
-- 检查留存范围及观察窗口
-- Expected: zero rows
-- ------------------------------------------------------------

SELECT *
FROM bi_fact_cohort_retention

WHERE retention_pct IS NULL
   OR retention_pct < 0
   OR retention_pct > 100
   OR cohort_size <= 0
   OR retained_customers < 0
   OR retained_customers > cohort_size
   OR month_index < 0
   OR observation_month < cohort_month
   OR observation_month > (
       SELECT MAX(revenue_month)
       FROM bi_dim_month
   );


-- ------------------------------------------------------------
-- 23.8E Cohort Calendar Completeness
-- 检查每个 Cohort 是否覆盖完整观察窗口
--
-- Example:
-- 2025-01 cohort should have 22 observation months.
-- 2026-09 cohort should have 2 observation months.
--
-- Expected: all PASS
-- ------------------------------------------------------------

WITH expected_calendar AS (
    SELECT
        c.cohort_month,
        COUNT(*) AS expected_months

    FROM (
        SELECT DISTINCT cohort_month
        FROM bi_fact_customer_cohort
    ) c

    CROSS JOIN bi_dim_month d

    WHERE d.revenue_month >= c.cohort_month

    GROUP BY c.cohort_month
),

actual_calendar AS (
    SELECT
        cohort_month,

        COUNT(DISTINCT observation_month)
            AS actual_months,

        MIN(month_index) AS first_month_index,

        MAX(month_index) AS last_month_index

    FROM bi_fact_cohort_retention
    GROUP BY cohort_month
)

SELECT
    e.cohort_month,
    e.expected_months,
    a.actual_months,
    a.first_month_index,
    a.last_month_index,

    CASE
        WHEN e.expected_months = a.actual_months
         AND a.first_month_index = 0
         AND a.last_month_index = e.expected_months - 1
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM expected_calendar e

LEFT JOIN actual_calendar a
    ON e.cohort_month = a.cohort_month

ORDER BY e.cohort_month;


-- ------------------------------------------------------------
-- 23.8F Customer Cohort Expected Row Count
-- 根据 Cohort 人数与观察月份计算理论事实表记录数
-- Expected: difference = 0 / PASS
-- ------------------------------------------------------------

WITH expected_rows AS (
    SELECT
        SUM(cohort_size) AS expected_fact_rows
    FROM bi_fact_cohort_retention
),

actual_rows AS (
    SELECT
        COUNT(*) AS actual_fact_rows
    FROM bi_fact_customer_cohort
)

SELECT
    e.expected_fact_rows,
    a.actual_fact_rows,

    e.expected_fact_rows - a.actual_fact_rows
        AS row_difference,

    CASE
        WHEN e.expected_fact_rows = a.actual_fact_rows
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM expected_rows e
CROSS JOIN actual_rows a;


-- ============================================================
-- 23.9 Final QA Summary
-- 最终核心质量检查汇总
--
-- This section checks key portfolio benchmarks.
-- It supplements rather than replaces Sections 23.1-23.8.
-- 本节汇总核心基准，不替代前面的详细验证。
-- ============================================================

-- ------------------------------------------------------------
-- 23.9A Consolidated QA Checklist
-- 核心指标集中验证
-- Expected: all PASS
-- ------------------------------------------------------------

WITH qa_results AS (

    SELECT
        1 AS check_id,
        'BI View Count' AS validation_check,
        COUNT(*) AS actual_value,
        9 AS expected_value,
        0 AS tolerance
    FROM sqlite_master
    WHERE type = 'view'
      AND name GLOB 'bi_*'

    UNION ALL

    SELECT
        2,
        'Analysis Months',
        COUNT(*),
        22,
        0
    FROM bi_dim_month

    UNION ALL

    SELECT
        3,
        'Customer Count',
        COUNT(DISTINCT customer_id),
        5000,
        0
    FROM bi_dim_customer

    UNION ALL

    SELECT
        4,
        'Plan Count',
        COUNT(DISTINCT plan_id),
        4,
        0
    FROM bi_dim_plan

    UNION ALL

    SELECT
        5,
        'Customer MRR Fact Rows',
        COUNT(*),
        63835,
        0
    FROM bi_fact_customer_mrr

    UNION ALL

    SELECT
        6,
        'Payment Fact Rows',
        COUNT(*),
        45000,
        0
    FROM bi_fact_payment

    UNION ALL

    SELECT
        7,
        'Unique Payment IDs',
        COUNT(DISTINCT payment_id),
        45000,
        0
    FROM bi_fact_payment

    UNION ALL

    SELECT
        8,
        'Net Cash Collected',
        ROUND(SUM(collected_revenue), 2),
        8975116.00,
        0.01
    FROM bi_fact_payment

    UNION ALL

    SELECT
        9,
        'Ending Active Customers',
        SUM(ending_customer_flag),
        5000,
        0
    FROM bi_fact_customer_mrr
    WHERE revenue_month = '2026-10'

    UNION ALL

    SELECT
        10,
        'Ending MRR',
        ROUND(SUM(ending_mrr), 2),
        595321.00,
        0.01
    FROM bi_fact_customer_mrr
    WHERE revenue_month = '2026-10'

    UNION ALL

    SELECT
        11,
        'Ending ARR',
        ROUND(SUM(ending_mrr) * 12, 2),
        7143852.00,
        0.01
    FROM bi_fact_customer_mrr
    WHERE revenue_month = '2026-10'

    UNION ALL

    SELECT
        12,
        'Ending ARPU',
        ROUND(
            SUM(ending_mrr)
            / NULLIF(SUM(ending_customer_flag), 0),
            2
        ),
        119.06,
        0.01
    FROM bi_fact_customer_mrr
    WHERE revenue_month = '2026-10'

    UNION ALL

    SELECT
        13,
        'Cohort Groups',
        COUNT(DISTINCT cohort_month),
        21,
        0
    FROM bi_fact_cohort_retention

    UNION ALL

    SELECT
        14,
        'Cohort Benchmark Rows',
        COUNT(*),
        252,
        0
    FROM bi_fact_cohort_retention

    UNION ALL

    SELECT
        15,
        'Cohort Customer Coverage',
        COUNT(DISTINCT customer_id),
        5000,
        0
    FROM bi_fact_customer_cohort

    UNION ALL

    SELECT
        16,
        'Customer MRR Duplicate Groups',
        COUNT(*),
        0,
        0
    FROM (
        SELECT revenue_month, customer_id
        FROM bi_fact_customer_mrr
        GROUP BY revenue_month, customer_id
        HAVING COUNT(*) > 1
    )

    UNION ALL

    SELECT
        17,
        'Customer Cohort Duplicate Groups',
        COUNT(*),
        0,
        0
    FROM (
        SELECT customer_id, observation_month
        FROM bi_fact_customer_cohort
        GROUP BY customer_id, observation_month
        HAVING COUNT(*) > 1
    )

    UNION ALL

    SELECT
        18,
        'Cohort Month Zero Violations',
        COUNT(*),
        0,
        0
    FROM bi_fact_cohort_retention
    WHERE month_index = 0
      AND (
          retention_pct IS NULL
          OR ABS(retention_pct - 100.0) > 0.01
      )

    UNION ALL

    SELECT
        19,
        'October GRR',
        ROUND(
            100.0 * SUM(
                CASE
                    WHEN starting_mrr > 0
                    THEN MIN(starting_mrr, ending_mrr)
                    ELSE 0
                END
            ) / NULLIF(SUM(starting_mrr), 0),
            2
        ),
        98.13,
        0.01
    FROM bi_fact_customer_mrr
    WHERE revenue_month = '2026-10'

    UNION ALL

    SELECT
        20,
        'October NRR',
        ROUND(
            100.0 * SUM(
                CASE
                    WHEN starting_mrr > 0
                    THEN ending_mrr
                    ELSE 0
                END
            ) / NULLIF(SUM(starting_mrr), 0),
            2
        ),
        104.24,
        0.01
    FROM bi_fact_customer_mrr
    WHERE revenue_month = '2026-10'

    UNION ALL

    SELECT
        21,
        'October Customer Churn Rate',
        ROUND(
            100.0 * SUM(
                CASE WHEN movement_type = 'Churn'
                     THEN 1 ELSE 0 END
            ) / NULLIF(SUM(starting_customer_flag), 0),
            2
        ),
        0.00,
        0.01
    FROM bi_fact_customer_mrr
    WHERE revenue_month = '2026-10'
)

SELECT
    check_id,
    validation_check,
    actual_value,
    expected_value,

    ROUND(
        actual_value - expected_value,
        4
    ) AS difference,

    CASE
        WHEN actual_value IS NOT NULL
         AND ABS(actual_value - expected_value)
             <= tolerance + 0.000001
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM qa_results
ORDER BY check_id;


-- ------------------------------------------------------------
-- 23.9B Database Foreign Key Check
-- SQLite 原始数据库外键完整性检查
-- Expected: zero rows
-- ------------------------------------------------------------

PRAGMA foreign_key_check;


-- ------------------------------------------------------------
-- 23.9C Database Integrity Check
-- SQLite 数据库结构完整性检查
-- Expected: ok
-- ------------------------------------------------------------

PRAGMA integrity_check;


-- ============================================================
-- 23.10 Power BI Export Preparation
-- Power BI 数据导出准备
--
-- Export only after validation has passed.
-- Execute each SELECT separately and export its result as CSV.
-- Include column headers and use UTF-8 encoding.
--
-- 完成验证后，逐个执行以下查询并导出 CSV。
-- ============================================================

-- ------------------------------------------------------------
-- 23.10A Month Dimension
-- Export: bi_dim_month.csv
-- ------------------------------------------------------------

SELECT *
FROM bi_dim_month
ORDER BY month_start;


-- ------------------------------------------------------------
-- 23.10B Customer Dimension
-- Export: bi_dim_customer.csv
-- ------------------------------------------------------------

SELECT *
FROM bi_dim_customer
ORDER BY customer_id;


-- ------------------------------------------------------------
-- 23.10C Plan Dimension
-- Export: bi_dim_plan.csv
-- ------------------------------------------------------------

SELECT *
FROM bi_dim_plan
ORDER BY plan_id;


-- ------------------------------------------------------------
-- 23.10D Customer MRR Fact
-- Export: bi_fact_customer_mrr.csv
-- ------------------------------------------------------------

SELECT *
FROM bi_fact_customer_mrr
ORDER BY revenue_month, customer_id;


-- ------------------------------------------------------------
-- 23.10E Subscription Monthly Fact
-- Export: bi_fact_subscription_monthly.csv
-- ------------------------------------------------------------

SELECT *
FROM bi_fact_subscription_monthly
ORDER BY revenue_month, subscription_id;


-- ------------------------------------------------------------
-- 23.10F Payment Fact
-- Export: bi_fact_payment.csv
-- ------------------------------------------------------------

SELECT *
FROM bi_fact_payment
ORDER BY payment_date, payment_id;


-- ------------------------------------------------------------
-- 23.10G Customer Cohort Fact
-- Export: bi_fact_customer_cohort.csv
-- ------------------------------------------------------------

SELECT *
FROM bi_fact_customer_cohort
ORDER BY cohort_month, observation_month, customer_id;


-- ------------------------------------------------------------
-- 23.10H Cohort Benchmark
-- Export: bi_fact_cohort_retention.csv
--
-- Use as a SQL benchmark for Power BI QA.
-- Do not connect directly to customer-level fact tables.
-- ------------------------------------------------------------

SELECT *
FROM bi_fact_cohort_retention
ORDER BY cohort_month, month_index;


-- ------------------------------------------------------------
-- 23.10I Monthly KPI Benchmark
-- Export: bi_monthly_kpi_summary.csv
--
-- Use as a SQL benchmark for DAX validation.
-- Do not aggregate snapshot MRR across multiple months.
-- ------------------------------------------------------------

SELECT *
FROM bi_monthly_kpi_summary
ORDER BY revenue_month;

-- ============================================================
-- 23.11A Opening Month Boundary Validation
-- 首月边界完整性验证
-- Expected: all PASS
-- ============================================================

WITH opening_month AS (
    SELECT MIN(revenue_month) AS revenue_month
    FROM bi_dim_month
),

opening_fact AS (
    SELECT
        COUNT(*) AS fact_rows,
        SUM(starting_mrr) AS starting_mrr,
        SUM(ending_mrr) AS ending_mrr,
        SUM(new_mrr) AS new_mrr,
        SUM(starting_customer_flag) AS starting_customers,
        SUM(ending_customer_flag) AS ending_customers,
        SUM(new_customer_flag) AS new_customers,
        SUM(reactivated_customer_flag)
            AS reactivated_customers,
        SUM(churned_customer_flag)
            AS churned_customers,
        SUM(expansion_mrr) AS expansion_mrr,
        SUM(contraction_mrr) AS contraction_mrr

    FROM bi_fact_customer_mrr

    WHERE revenue_month = (
        SELECT revenue_month FROM opening_month
    )
),

opening_kpi AS (
    SELECT *
    FROM bi_monthly_kpi_summary
    WHERE revenue_month = (
        SELECT revenue_month FROM opening_month
    )
)

SELECT
    'Opening Month Exists' AS validation_check,
    f.fact_rows AS actual_value,
    245 AS expected_value,
    CASE WHEN f.fact_rows = 245
         THEN 'PASS' ELSE 'FAIL'
    END AS validation_status
FROM opening_fact f

UNION ALL

SELECT
    'Opening Starting MRR',
    starting_mrr,
    0,
    CASE WHEN ABS(starting_mrr) < 0.011
         THEN 'PASS' ELSE 'FAIL'
    END
FROM opening_fact

UNION ALL

SELECT
    'Opening New MRR = Ending MRR',
    ROUND(new_mrr, 2),
    ROUND(ending_mrr, 2),
    CASE WHEN ABS(new_mrr - ending_mrr) < 0.011
         THEN 'PASS' ELSE 'FAIL'
    END
FROM opening_fact

UNION ALL

SELECT
    'Opening Starting Customers',
    starting_customers,
    0,
    CASE WHEN starting_customers = 0
         THEN 'PASS' ELSE 'FAIL'
    END
FROM opening_fact

UNION ALL

SELECT
    'Opening New Customers = Ending Customers',
    new_customers,
    ending_customers,
    CASE WHEN new_customers = ending_customers
         THEN 'PASS' ELSE 'FAIL'
    END
FROM opening_fact

UNION ALL

SELECT
    'Opening Other Customer Movements',
    reactivated_customers + churned_customers,
    0,
    CASE
        WHEN reactivated_customers = 0
         AND churned_customers = 0
        THEN 'PASS' ELSE 'FAIL'
    END
FROM opening_fact

UNION ALL

SELECT
    'Opening Expansion and Contraction',
    ROUND(expansion_mrr + contraction_mrr, 2),
    0,
    CASE
        WHEN ABS(expansion_mrr) < 0.011
         AND ABS(contraction_mrr) < 0.011
        THEN 'PASS' ELSE 'FAIL'
    END
FROM opening_fact

UNION ALL

SELECT
    'Opening Fact vs KPI MRR',
    ROUND(f.ending_mrr, 2),
    ROUND(k.total_mrr, 2),
    CASE
        WHEN ABS(f.ending_mrr - k.total_mrr) < 0.011
        THEN 'PASS' ELSE 'FAIL'
    END
FROM opening_fact f
CROSS JOIN opening_kpi k;

-- ============================================================
-- 23.11B Closing Month Boundary Validation
-- 最后一个月的收入及客户边界验证
-- Expected: all PASS
-- ============================================================

WITH closing_fact AS (
    SELECT
        SUM(ending_mrr) AS ending_mrr,
        SUM(ending_customer_flag) AS active_customers
    FROM bi_fact_customer_mrr
    WHERE revenue_month = (
        SELECT MAX(revenue_month)
        FROM bi_dim_month
    )
),

closing_kpi AS (
    SELECT *
    FROM bi_monthly_kpi_summary
    WHERE revenue_month = (
        SELECT MAX(revenue_month)
        FROM bi_dim_month
    )
)

SELECT
    'Closing MRR' AS validation_check,
    ROUND(f.ending_mrr, 2) AS actual_value,
    k.total_mrr AS expected_value,
    CASE
        WHEN ABS(f.ending_mrr - k.total_mrr) < 0.011
        THEN 'PASS' ELSE 'FAIL'
    END AS validation_status
FROM closing_fact f
CROSS JOIN closing_kpi k

UNION ALL

SELECT
    'Closing Active Customers',
    f.active_customers,
    k.active_customers,
    CASE
        WHEN f.active_customers = k.active_customers
        THEN 'PASS' ELSE 'FAIL'
    END
FROM closing_fact f
CROSS JOIN closing_kpi k

UNION ALL

SELECT
    'Closing ARR',
    ROUND(f.ending_mrr * 12, 2),
    k.annualized_arr,
    CASE
        WHEN ABS(
            f.ending_mrr * 12 - k.annualized_arr
        ) < 0.011
        THEN 'PASS' ELSE 'FAIL'
    END
FROM closing_fact f
CROSS JOIN closing_kpi k

UNION ALL

SELECT
    'Closing ARPU',
    ROUND(
        f.ending_mrr / NULLIF(f.active_customers, 0),
        2
    ),
    k.arpa,
    CASE
        WHEN ABS(
            ROUND(
                f.ending_mrr
                / NULLIF(f.active_customers, 0),
                2
            ) - k.arpa
        ) < 0.011
        THEN 'PASS' ELSE 'FAIL'
    END
FROM closing_fact f
CROSS JOIN closing_kpi k;

-- ============================================================
-- 23.11C Analysis Period Boundary Validation
-- 分析时间窗口边界验证
-- Expected: all violations = 0
-- ============================================================

WITH boundaries AS (
    SELECT
        MIN(revenue_month) AS first_month,
        MAX(revenue_month) AS last_month
    FROM bi_dim_month
),

all_fact_months AS (
    SELECT
        'Customer MRR Fact' AS dataset,
        revenue_month AS fact_month
    FROM bi_fact_customer_mrr

    UNION ALL

    SELECT
        'Subscription Monthly Fact',
        revenue_month
    FROM bi_fact_subscription_monthly

    UNION ALL

    SELECT
        'Payment Fact',
        revenue_month
    FROM bi_fact_payment

    UNION ALL

    SELECT
        'Customer Cohort - Observation Month',
        observation_month
    FROM bi_fact_customer_cohort

    UNION ALL

    SELECT
        'Customer Cohort - Cohort Month',
        cohort_month
    FROM bi_fact_customer_cohort

    UNION ALL

    SELECT
        'Cohort Benchmark - Observation Month',
        observation_month
    FROM bi_fact_cohort_retention

    UNION ALL

    SELECT
        'Cohort Benchmark - Cohort Month',
        cohort_month
    FROM bi_fact_cohort_retention

    UNION ALL

    SELECT
        'Monthly KPI Summary',
        revenue_month
    FROM bi_monthly_kpi_summary
)

SELECT
    f.dataset,
    MIN(f.fact_month) AS first_observed_month,
    MAX(f.fact_month) AS last_observed_month,

    SUM(
        CASE
            WHEN f.fact_month IS NULL
              OR f.fact_month < b.first_month
              OR f.fact_month > b.last_month
            THEN 1 ELSE 0
        END
    ) AS boundary_violations,

    CASE
        WHEN SUM(
            CASE
                WHEN f.fact_month IS NULL
                  OR f.fact_month < b.first_month
                  OR f.fact_month > b.last_month
                THEN 1 ELSE 0
            END
        ) = 0
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM all_fact_months f
CROSS JOIN boundaries b

GROUP BY f.dataset
ORDER BY f.dataset;

-- ============================================================
-- 23.11D Undefined KPI Boundary Validation
-- 首月未定义指标及分母验证
-- Expected: 22 rows, all PASS
-- ============================================================

SELECT
    revenue_month,
    starting_mrr,
    starting_customers,
    grr_pct,
    nrr_pct,
    customer_churn_pct,
    customer_retention_pct,

    CASE
        WHEN starting_mrr = 0
         AND grr_pct IS NULL
         AND nrr_pct IS NULL
        THEN 'PASS'

        WHEN starting_mrr > 0
         AND grr_pct IS NOT NULL
         AND nrr_pct IS NOT NULL
         AND grr_pct BETWEEN 0 AND 100
         AND nrr_pct >= grr_pct
        THEN 'PASS'

        ELSE 'FAIL'
    END AS revenue_retention_status,

    CASE
        WHEN starting_customers = 0
         AND customer_churn_pct IS NULL
         AND customer_retention_pct IS NULL
        THEN 'PASS'

        WHEN starting_customers > 0
         AND customer_churn_pct BETWEEN 0 AND 100
         AND customer_retention_pct BETWEEN 0 AND 100
         AND ABS(
             customer_churn_pct
             + customer_retention_pct
             - 100.0
         ) < 0.02
        THEN 'PASS'

        ELSE 'FAIL'
    END AS customer_retention_status

FROM bi_monthly_kpi_summary
ORDER BY revenue_month;

-- ============================================================
-- 23.11E Cohort Observation Boundary Validation
-- Cohort 留存观察窗口边界验证
-- Expected: zero rows
-- ============================================================

WITH cohort_records AS (
    SELECT
        'Customer Cohort Fact' AS dataset,
        customer_id,
        cohort_month,
        observation_month,
        month_index
    FROM bi_fact_customer_cohort

    UNION ALL

    SELECT
        'Cohort Benchmark',
        NULL AS customer_id,
        cohort_month,
        observation_month,
        month_index
    FROM bi_fact_cohort_retention
),

validated_records AS (
    SELECT
        *,

        (
            CAST(SUBSTR(observation_month, 1, 4) AS INTEGER)
            - CAST(SUBSTR(cohort_month, 1, 4) AS INTEGER)
        ) * 12
        + CAST(SUBSTR(observation_month, 6, 2) AS INTEGER)
        - CAST(SUBSTR(cohort_month, 6, 2) AS INTEGER)
        AS expected_month_index

    FROM cohort_records
)

SELECT *
FROM validated_records

WHERE cohort_month IS NULL
   OR observation_month IS NULL
   OR month_index IS NULL
   OR month_index < 0
   OR observation_month < cohort_month
   OR observation_month > (
       SELECT MAX(revenue_month)
       FROM bi_dim_month
   )
   OR month_index <> expected_month_index

ORDER BY cohort_month, observation_month;

-- ============================================================
-- END OF FILE
-- Phase 3.2: Final SQL Validation & Export Preparation
--
-- Completion criteria:
-- 1. All required BI views exist.
-- 2. No duplicate or null keys.
-- 3. No unmatched dimension keys.
-- 4. MRR and customer movements reconcile.
-- 5. Revenue retention metrics are logically valid.
-- 6. Payments and refunds reconcile.
-- 7. Customer-level and aggregate cohorts reconcile.
-- 8. All core QA benchmarks pass.
-- 9. Validated CSV datasets are ready for Power BI.
--
-- Next Phase:
-- Phase 3.3 - Power BI Data Import & Star Schema Modeling
-- ============================================================
