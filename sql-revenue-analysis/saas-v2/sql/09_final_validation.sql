-- ============================================================
-- 09 | Phase 1 Final Validation
-- 09 | 第一阶段最终验证
-- ============================================================
-- Purpose / 目的
-- Validate subscription events, MRR reconciliation, and retention.
-- 检查订阅事件完整性、MRR 桥接平衡和收入留存率。
--
-- Run after scripts 01–08 have set up the database and views.
-- 在 01–08 已建立数据库表和分析视图后执行。
--
-- All statements are read-only.
-- 本文件中的语句均为只读查询。
-- ============================================================

-- 1. Event Completeness / 事件完整性
-- Expected for the current seed data: 6 total, 6 unique, 0 missing.
-- 当前测试数据预期为 6 条事件、6 个唯一 ID、0 个缺失日期。
SELECT
    COUNT(*) AS total_events,
    COUNT(DISTINCT event_id) AS unique_events,
    COUNT(CASE
        WHEN effective_date IS NULL OR TRIM(effective_date) = ''
        THEN 1
    END) AS missing_dates
FROM subscription_events;

-- 2. Foreign Key Integrity / 外键完整性
-- Expected: zero rows.
-- 预期返回零行。
PRAGMA foreign_key_check;

-- 3. MRR Bridge Reconciliation / MRR 桥接平衡
-- Ending MRR should equal Beginning MRR + Net MRR Change.
-- 期末 MRR 应等于期初 MRR 加上当月 MRR 净变化。
-- Expected: zero rows with a discrepancy greater than one cent.
-- 预期无差额超过 1 美分的记录。
SELECT
    month,
    beginning_mrr,
    net_mrr_change,
    ending_mrr,
    ROUND(beginning_mrr + net_mrr_change - ending_mrr, 2)
        AS reconciliation_difference
FROM v_mrr_bridge
WHERE ROUND(ABS(beginning_mrr + net_mrr_change - ending_mrr), 2) > 0.01
ORDER BY month;

-- 4. Revenue Retention Rules / 收入留存率规则
-- With positive beginning MRR, GRR must be 0–100% and NRR must be >= 0%.
-- 期初 MRR 大于零时，GRR 应介于 0% 和 100%，NRR 应大于等于 0%。
-- With zero beginning MRR, both rates should be NULL.
-- 期初 MRR 为零时，两项留存率都应为 NULL。
-- Expected: zero rows / 预期返回零行。
SELECT
    month,
    beginning_mrr,
    grr_pct,
    nrr_pct
FROM v_revenue_retention
WHERE (
    beginning_mrr > 0
    AND (
        grr_pct IS NULL
        OR nrr_pct IS NULL
        OR grr_pct < 0
        OR grr_pct > 100
        OR nrr_pct < 0
    )
) OR (
    beginning_mrr = 0
    AND (grr_pct IS NOT NULL OR nrr_pct IS NOT NULL)
)
ORDER BY month;

-- 5. Monthly MRR Summary / 月度 MRR 汇总
-- Expected: five rows for January through May 2026.
-- 当前测试数据预期返回 2026 年 1–5 月的五行结果。
SELECT *
FROM v_mrr_bridge
ORDER BY month;

-- 6. Monthly Retention Summary / 月度留存率汇总
-- Expected: January rates are NULL. May GRR and NRR are both 90.91%.
-- 预期 1 月两项留存率均为 NULL，5 月两项均为 90.91%。
SELECT *
FROM v_revenue_retention
ORDER BY month;