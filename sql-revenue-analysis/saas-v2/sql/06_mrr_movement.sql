
-- ============================================================
-- 06 | Monthly MRR Movement Analysis
-- 06 | 月度经常性收入变动分析
-- ============================================================
-- Purpose / 目的:
-- Track monthly MRR changes by subscription events.
-- 根据订阅事件计算每月 MRR 的增加、减少和流失。
--
-- Metrics / 指标:
-- New MRR         : 新增订阅收入
-- Expansion MRR   : 现有订阅扩张收入
-- Contraction MRR : 现有订阅收缩收入
-- Churned MRR     : 取消订阅损失收入
-- Net MRR Change  : MRR 净变化
--
-- Notes / 注意:
-- Monthly contracts: price_cents / 100
-- Annual contracts : price_cents / 1200
-- Keep precision before final aggregation.
-- 汇总前保留计算精度，最后统一四舍五入。
-- ============================================================

CREATE VIEW IF NOT EXISTS v_monthly_mrr_movement AS

WITH event_mrr AS (
    SELECT
        event_id,
        subscription_id,
        substr(effective_date, 1, 7) AS month,
        event_type,

        -- Old MRR / 事件发生前的月度收入
        CASE
            WHEN old_billing_cycle = 'Monthly'
                THEN old_contract_price_cents / 100.0
            WHEN old_billing_cycle = 'Annual'
                THEN old_contract_price_cents / 1200.0
            ELSE 0
        END AS old_mrr,

        -- New MRR / 事件发生后的月度收入
        CASE
            WHEN new_billing_cycle = 'Monthly'
                THEN new_contract_price_cents / 100.0
            WHEN new_billing_cycle = 'Annual'
                THEN new_contract_price_cents / 1200.0
            ELSE 0
        END AS new_mrr

    FROM subscription_events
),

movement AS (
    SELECT
        month,
        event_type,

        -- MRR change / 单次事件的 MRR 变化
        new_mrr - old_mrr AS delta_mrr

    FROM event_mrr
)

SELECT
    month,

    -- New MRR / 新增 MRR
    ROUND(SUM(CASE
        WHEN event_type IN ('Activated', 'Reactivated')
        THEN delta_mrr ELSE 0
    END), 2) AS new_mrr,

    -- Expansion MRR / 扩张 MRR
    ROUND(SUM(CASE
        WHEN event_type NOT IN (
            'Activated', 'Reactivated', 'Canceled'
        )
        AND delta_mrr > 0
        THEN delta_mrr ELSE 0
    END), 2) AS expansion_mrr,

    -- Contraction MRR / 收缩 MRR
    ROUND(SUM(CASE
        WHEN event_type NOT IN (
            'Activated', 'Reactivated', 'Canceled'
        )
        AND delta_mrr < 0
        THEN -delta_mrr ELSE 0
    END), 2) AS contraction_mrr,

    -- Churned MRR / 流失 MRR
    ROUND(SUM(CASE
        WHEN event_type = 'Canceled'
        THEN -delta_mrr ELSE 0
    END), 2) AS churned_mrr,

    -- Net MRR Change / MRR 净变化
    ROUND(SUM(delta_mrr), 2) AS net_mrr_change

FROM movement
GROUP BY month;

-- ============================================================
-- Validation / 结果验证
-- Read-only query / 只读查询
-- ============================================================

SELECT *
FROM v_monthly_mrr_movement
ORDER BY month;
