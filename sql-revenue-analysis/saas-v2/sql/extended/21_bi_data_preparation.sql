-- ============================================================
-- 21_bi_data_preparation.sql
-- Phase 3.1: Business Intelligence Data Preparation
-- ============================================================
-- Purpose:
-- 1. Validate business reasonableness of the extended dataset
-- 2. Review compatibility of existing analytical views
-- 3. Prepare dashboard-ready fact and dimension views
-- 4. Support Power BI data modeling and visualization
--
-- Database: saas_analytics.db
-- Analysis Period: 2025-01 to 2026-10
-- ============================================================

PRAGMA foreign_keys = ON;

-- ============================================================
-- 21.1A Monthly Customer Churn Check
-- 检查月度客户流失及留存情况
-- ============================================================

SELECT
    revenue_month,
    starting_customers,
    retained_customers,

    starting_customers - retained_customers
        AS churned_customers,

    ROUND(
        100.0 * (starting_customers - retained_customers)
        / NULLIF(starting_customers, 0),
        2
    ) AS customer_churn_pct,

    customer_retention_pct,
    churn_mrr,
    grr_pct,
    nrr_pct

FROM vw_monthly_revenue_retention

ORDER BY revenue_month;

-- ============================================================
-- 21.1B Subscription Event Schema Inspection
-- 检查订阅事件表结构
-- ============================================================

PRAGMA table_info(subscription_events);

-- Inspect the latest subscription events
-- 检查最近发生的订阅事件

SELECT *
FROM subscription_events
ORDER BY effective_date DESC
LIMIT 15;

-- ============================================================
-- 21.1C Customer and Subscription Distribution
-- 检查每位客户的历史订阅数量
-- ============================================================

WITH customer_subscription_counts AS (
    SELECT
        c.customer_id,
        COUNT(s.subscription_id) AS subscription_count

    FROM customers c

    LEFT JOIN subscriptions s
        ON c.customer_id = s.customer_id

    GROUP BY c.customer_id
)

SELECT
    subscription_count,
    COUNT(*) AS customer_count,

    ROUND(
        100.0 * COUNT(*)
        / (SELECT COUNT(*) FROM customers),
        2
    ) AS customer_share_pct

FROM customer_subscription_counts

GROUP BY subscription_count
ORDER BY subscription_count;

-- ============================================================
-- 21.1D Latest Monthly Business Snapshot
-- 检查最新月度业务指标
-- ============================================================

SELECT *
FROM vw_monthly_mrr
ORDER BY revenue_month DESC
LIMIT 6;

-- ============================================================
-- 21.2A Existing Analytical Views Inventory
-- 获取数据库中所有分析视图
-- ============================================================

SELECT
    name AS view_name

FROM sqlite_master

WHERE type = 'view'

ORDER BY name;

-- ============================================================
-- 21.2B Legacy Date Filter Detection
-- 检查是否仍然存在旧版固定日期
-- ============================================================

SELECT
    name AS view_name,
    sql AS view_definition

FROM sqlite_master

WHERE type = 'view'

AND (
       sql LIKE '%2026-05%'
    OR sql LIKE '%2026-01%'
    OR sql LIKE '%2026-06%'
)

ORDER BY name;

-- Historical customer-level MRR
PRAGMA table_info(vw_customer_mrr);

-- Historical subscription state
PRAGMA table_info(vw_subscription_monthly_state);

-- Customer-level MRR movements
PRAGMA table_info(vw_customer_mrr_movements);

-- Monthly revenue bridge
PRAGMA table_info(vw_monthly_mrr_bridge);

-- Customer dimension
PRAGMA table_info(customers);

-- ============================================================
-- 21.3A Monthly Subscription Event Distribution
-- 检查每月订阅事件分布
-- ============================================================

SELECT
    STRFTIME(
        '%Y-%m',
        COALESCE(effective_date, event_date)
    ) AS event_month,

    event_type,
    COUNT(*) AS event_count

FROM subscription_events

GROUP BY
    event_month,
    event_type

ORDER BY
    event_month,
    event_type;


-- ============================================================
-- 21.3B Cancellation and Reactivation Distribution
-- 检查取消及重新激活事件
-- ============================================================

SELECT
    STRFTIME(
        '%Y-%m',
        COALESCE(effective_date, event_date)
    ) AS event_month,

    SUM(
        CASE WHEN event_type = 'Canceled'
             THEN 1 ELSE 0 END
    ) AS cancellation_events,

    SUM(
        CASE WHEN event_type = 'Reactivated'
             THEN 1 ELSE 0 END
    ) AS reactivation_events

FROM subscription_events

GROUP BY event_month
ORDER BY event_month;


-- ============================================================
-- 21.3C Customer MRR Movement Types
-- 检查收入变动分类
-- ============================================================

SELECT
    movement_type,
    COUNT(*) AS record_count,

    ROUND(
        SUM(mrr_change_cents) / 100.0,
        2
    ) AS total_mrr_change

FROM vw_customer_mrr_movements

GROUP BY movement_type
ORDER BY movement_type;


-- Plan dimension schema
PRAGMA table_info(plans);

-- Payment fact schema
PRAGMA table_info(payments);