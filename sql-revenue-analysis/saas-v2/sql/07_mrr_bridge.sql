
-- ============================================================
-- 07 | Monthly MRR Bridge
-- 07 | 月度 MRR 收入桥接分析
-- ============================================================
-- Purpose / 目的:
-- Reconcile beginning MRR and ending MRR.
-- 计算月初 MRR、月末 MRR，并解释收入变动来源。
--
-- Formula / 公式:
-- Ending MRR = Beginning MRR + Net MRR Change
--
-- Beginning MRR = Ending MRR - Net MRR Change
--
-- Assumption / 假设:
-- Opening MRR is zero before the first event month.
-- 假设首个事件月份之前的初始 MRR 为零。
-- ============================================================

CREATE VIEW IF NOT EXISTS v_mrr_bridge AS

WITH monthly AS (
    SELECT
        month,
        new_mrr,
        expansion_mrr,
        contraction_mrr,
        churned_mrr,
        net_mrr_change,

        -- Cumulative MRR / 累计月末 MRR
        SUM(net_mrr_change) OVER (
            ORDER BY month
            ROWS BETWEEN UNBOUNDED PRECEDING
                     AND CURRENT ROW
        ) AS ending_mrr

    FROM v_monthly_mrr_movement
)

SELECT
    month,

    -- Beginning MRR / 月初 MRR
    ROUND(
        ending_mrr - net_mrr_change, 2
    ) AS beginning_mrr,

    new_mrr,
    expansion_mrr,
    contraction_mrr,
    churned_mrr,
    net_mrr_change,

    -- Ending MRR / 月末 MRR
    ROUND(ending_mrr, 2) AS ending_mrr

FROM monthly;

-- ============================================================
-- Validation / 结果验证
-- ============================================================

SELECT *
FROM v_mrr_bridge
ORDER BY month;

-- Reconciliation Check / 收入桥接核对
-- Expected result: zero rows
-- 预期结果：返回零行，表示所有月份平衡。

SELECT *
FROM v_mrr_bridge
WHERE ABS(
    beginning_mrr + net_mrr_change - ending_mrr
) > 0.01;
