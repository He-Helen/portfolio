
-- ============================================================
-- 08 | Revenue Retention Analysis
-- 08 | 收入留存分析
-- ============================================================
-- Purpose / 目的:
-- Measure recurring revenue retained from existing customers.
-- 衡量现有客户群的经常性收入留存情况。
--
-- GRR: Gross Revenue Retention
--      总收入留存率，不包含扩张收入。
--
-- NRR: Net Revenue Retention
--      净收入留存率，包含扩张收入。
--
-- Formula / 公式:
-- GRR = (Beginning MRR - Contraction - Churn)
--       / Beginning MRR * 100
--
-- NRR = (Beginning MRR + Expansion
--        - Contraction - Churn)
--       / Beginning MRR * 100
--
-- Note / 注意:
-- If Beginning MRR = 0, return NULL.
-- 月初 MRR 为零时，留存率不可计算，返回 NULL。
-- ============================================================

CREATE VIEW IF NOT EXISTS v_revenue_retention AS

SELECT
    month,
    beginning_mrr,
    expansion_mrr,
    contraction_mrr,
    churned_mrr,

    -- GRR / 总收入留存率
    CASE
        WHEN beginning_mrr > 0 THEN
            ROUND(
                (
                    beginning_mrr
                    - contraction_mrr
                    - churned_mrr
                ) * 100.0 / beginning_mrr,
                2
            )
    END AS grr_pct,

    -- NRR / 净收入留存率
    CASE
        WHEN beginning_mrr > 0 THEN
            ROUND(
                (
                    beginning_mrr
                    + expansion_mrr
                    - contraction_mrr
                    - churned_mrr
                ) * 100.0 / beginning_mrr,
                2
            )
    END AS nrr_pct

FROM v_mrr_bridge;

-- ============================================================
-- Validation / 结果验证
-- ============================================================

SELECT *
FROM v_revenue_retention
ORDER BY month;

-- Business Rule Check / 业务规则验证
-- GRR should not exceed 100%.
-- GRR 理论上不应超过 100%。

SELECT *
FROM v_revenue_retention
WHERE grr_pct > 100;
