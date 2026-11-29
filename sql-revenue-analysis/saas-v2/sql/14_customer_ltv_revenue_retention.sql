-- ============================================================
-- 14 | Phase 2.7 Customer LTV & Revenue Retention
-- 14 | 第二阶段 2.7：客户价值与收入留存分析
-- ============================================================
-- Database / 数据库: SQLite (DB Browser for SQLite)
-- As-of date / 截止日期: 2026-05-31
-- Purpose / 目的: Analyze collected revenue, realized customer value,
-- observed lifetime, customer-level MRR movements, GRR and NRR.
-- 分析实际回款、已实现客户价值、观察期、MRR 变动及收入留存率。
--
-- IMPORTANT / 重要说明:
-- * Collected revenue is cash received from Succeeded payments, NOT MRR.
--   实际回款不是 MRR；年付金额不能直接算作当月 MRR。
-- * Realized value is historical collected revenue, NOT forecast LTV.
--   已实现价值为历史累计回款，不是预测的客户终身价值。
-- * Contract MRR uses subscriptions' CURRENT stored billing cycle/price.
--   合同 MRR 采用 subscriptions 当前存储的计费周期与价格。
--   Historical changes in subscription_events are NOT reconstructed here.
--   本文件不还原 subscription_events 中的历史价格/周期变化。
-- * Subscription end_date is exclusive: [start_date, end_date).
--   订阅结束日期当天视为不再生效。
-- * Jan 2026 is an opening baseline; no Dec 2025 comparison exists.
--   2026 年 1 月是基准月，不计算其收入变动或 GRR/NRR。
-- * All monetary math keeps full precision until display rounding.
--   金额仅在最终展示时四舍五入。
-- * Only TEMP views are created; permanent tables are unchanged.
--   仅建立连接级临时视图，不修改永久数据表。
-- * Run SETUP once per DB Browser connection, then run each SELECT
--   independently. 先运行公共基础视图，再分别执行各个分析 SELECT。
-- ============================================================

-- ============================================================
-- SETUP | Shared temporary analysis views
-- 公共基础层 | 每个数据库连接运行一次
-- ============================================================
DROP VIEW IF EXISTS temp.v_p27_mrr_movement;
DROP VIEW IF EXISTS temp.v_p27_customer_month_mrr;
DROP VIEW IF EXISTS temp.v_p27_customer_revenue;

CREATE TEMP VIEW v_p27_customer_revenue AS
SELECT
    c.customer_id,
    c.signup_date,
    c.region,
    c.acquisition_channel,
    c.company_size,
    COUNT(DISTINCT p.payment_id) AS successful_payments,
    COALESCE(SUM(p.amount), 0) AS collected_revenue,
    MIN(p.payment_date) AS first_payment_date,
    MAX(p.payment_date) AS last_payment_date
FROM customers AS c
LEFT JOIN subscriptions AS s
    ON s.customer_id = c.customer_id
LEFT JOIN payments AS p
    ON p.subscription_id = s.subscription_id
   AND LOWER(TRIM(p.payment_status)) = 'succeeded'
   AND DATE(p.payment_date) <= DATE('2026-05-31')
WHERE DATE(c.signup_date) <= DATE('2026-05-31')
GROUP BY c.customer_id, c.signup_date, c.region,
         c.acquisition_channel, c.company_size;

CREATE TEMP VIEW v_p27_customer_month_mrr AS
WITH RECURSIVE months(month_start) AS (
    SELECT DATE('2026-01-01')
    UNION ALL
    SELECT DATE(month_start, '+1 month')
    FROM months
    WHERE month_start < DATE('2026-05-01')
),
subscription_mrr AS (
    SELECT
        customer_id,
        DATE(start_date) AS start_date,
        DATE(end_date) AS end_date,
        CASE
            WHEN LOWER(TRIM(billing_cycle)) = 'monthly'
                THEN contract_price_cents / 100.0
            WHEN LOWER(TRIM(billing_cycle)) = 'annual'
                THEN contract_price_cents / 1200.0
            ELSE NULL
        END AS normalized_mrr
    FROM subscriptions
)
SELECT
    m.month_start,
    c.customer_id,
    COALESCE(SUM(sm.normalized_mrr), 0) AS customer_mrr
FROM months AS m
CROSS JOIN customers AS c
LEFT JOIN subscription_mrr AS sm
    ON sm.customer_id = c.customer_id
   AND sm.start_date < DATE(m.month_start, '+1 month')
   AND (sm.end_date IS NULL
        OR sm.end_date > DATE(m.month_start, '+1 month', '-1 day'))
GROUP BY m.month_start, c.customer_id;

CREATE TEMP VIEW v_p27_mrr_movement AS
WITH compared AS (
    SELECT
        month_start,
        customer_id,
        customer_mrr AS current_mrr,
        LAG(customer_mrr) OVER (
            PARTITION BY customer_id ORDER BY month_start
        ) AS previous_mrr
    FROM v_p27_customer_month_mrr
)
SELECT
    month_start,
    customer_id,
    previous_mrr,
    current_mrr,
    CASE
        WHEN previous_mrr IS NULL THEN 'Baseline'
        WHEN previous_mrr = 0 AND current_mrr > 0 THEN 'New'
        WHEN previous_mrr > 0 AND current_mrr = 0 THEN 'Churned'
        WHEN current_mrr > previous_mrr THEN 'Expansion'
        WHEN current_mrr < previous_mrr THEN 'Contraction'
        ELSE 'Unchanged'
    END AS movement_type
FROM compared;

-- ============================================================
-- 2.7.1 | Customer Revenue Summary / 客户累计回款汇总
-- Expected / 预期: 1002=$790, 1003=$158, 1001=$87; 6 payments.
-- ============================================================
SELECT
    customer_id, region, acquisition_channel, company_size,
    successful_payments,
    ROUND(collected_revenue, 2) AS total_collected_revenue,
    first_payment_date, last_payment_date
FROM v_p27_customer_revenue
ORDER BY collected_revenue DESC, customer_id;

-- ============================================================
-- 2.7.2 | Realized Customer Value / 已实现客户价值
-- Value tiers are illustrative, not industry-standard thresholds.
-- 分层阈值仅用于项目演示，并非行业标准。
-- Expected / 预期: High=1002, Medium=1003, Low=1001.
-- ============================================================
SELECT
    customer_id, region, acquisition_channel, successful_payments,
    ROUND(collected_revenue, 2) AS realized_customer_value,
    CASE
        WHEN collected_revenue >= 500 THEN 'High Value'
        WHEN collected_revenue >= 100 THEN 'Medium Value'
        ELSE 'Low Value'
    END AS value_segment,
    ROUND(100.0 * collected_revenue /
          NULLIF(SUM(collected_revenue) OVER (), 0), 2)
        AS revenue_share_pct
FROM v_p27_customer_revenue
ORDER BY collected_revenue DESC, customer_id;

-- ============================================================
-- 2.7.3A | Observed Customer Lifetime / 客户已观察月数
-- Calendar months from signup through May, inclusive.
-- 从注册月到 5 月，按日历月包含首尾月份。
-- Expected / 预期: 1002=5, 1003=4, 1001=5 months.
-- ============================================================
WITH lifetime AS (
    SELECT *,
        (CAST(STRFTIME('%Y', '2026-05-31') AS INTEGER)
         - CAST(STRFTIME('%Y', signup_date) AS INTEGER)) * 12
        + CAST(STRFTIME('%m', '2026-05-31') AS INTEGER)
        - CAST(STRFTIME('%m', signup_date) AS INTEGER) + 1
        AS observed_months
    FROM v_p27_customer_revenue
)
SELECT
    customer_id, signup_date, region, observed_months,
    ROUND(collected_revenue, 2) AS realized_customer_value,
    ROUND(collected_revenue / NULLIF(observed_months, 0), 2)
        AS avg_monthly_collected_revenue
FROM lifetime
ORDER BY collected_revenue DESC, customer_id;

-- ============================================================
-- 2.7.3B | Cumulative Revenue per Customer / 累计人均回款
-- This is NOT monthly ARPU. 这不是月度 ARPU。
-- Expected / 预期: 3 customers, $1035 total, $345/customer.
-- ============================================================
SELECT
    COUNT(*) AS total_customers,
    ROUND(SUM(collected_revenue), 2) AS total_collected_revenue,
    ROUND(AVG(collected_revenue), 2) AS cumulative_revenue_per_customer
FROM v_p27_customer_revenue;

-- ============================================================
-- 2.7.4A | Subscription Contract Inspection / 订阅合同检查
-- Expected / 预期: 501 monthly $29; 502 annual $790;
-- 503 monthly $79 ending 2026-04-01.
-- ============================================================
SELECT
    subscription_id, customer_id, plan_id, start_date, end_date,
    billing_cycle, contract_price, contract_price_cents
FROM subscriptions
ORDER BY customer_id, start_date;

-- ============================================================
-- 2.7.4B | Monthly Collected Revenue / 月度实际回款
-- Cash collection trend, NOT MRR or NRR.
-- 实际收款趋势，不是 MRR 或 NRR。
-- ============================================================
WITH monthly AS (
    SELECT
        STRFTIME('%Y-%m', p.payment_date) AS revenue_month,
        COUNT(DISTINCT p.payment_id) AS successful_payments,
        COUNT(DISTINCT s.customer_id) AS paying_customers,
        SUM(p.amount) AS collected_revenue
    FROM payments AS p
    JOIN subscriptions AS s
        ON s.subscription_id = p.subscription_id
    WHERE LOWER(TRIM(p.payment_status)) = 'succeeded'
      AND DATE(p.payment_date) <= DATE('2026-05-31')
    GROUP BY STRFTIME('%Y-%m', p.payment_date)
),
trend AS (
    SELECT *, LAG(collected_revenue) OVER (ORDER BY revenue_month)
        AS previous_month_revenue
    FROM monthly
)
SELECT
    revenue_month, successful_payments, paying_customers,
    ROUND(collected_revenue, 2) AS collected_revenue,
    ROUND(collected_revenue / NULLIF(paying_customers, 0), 2)
        AS revenue_per_paying_customer,
    ROUND(100.0 * (collected_revenue - previous_month_revenue)
          / NULLIF(previous_month_revenue, 0), 2)
        AS mom_revenue_growth_pct
FROM trend
ORDER BY revenue_month;

-- ============================================================
-- 2.7.4E | Monthly MRR Snapshot / 月末 MRR 快照
-- Expected / 预期: 94.83, 173.83, 173.83, 94.83, 94.83.
-- ============================================================
SELECT
    STRFTIME('%Y-%m', month_start) AS month,
    SUM(CASE WHEN customer_mrr > 0 THEN 1 ELSE 0 END)
        AS active_customers,
    ROUND(SUM(customer_mrr), 2) AS total_mrr
FROM v_p27_customer_month_mrr
GROUP BY month_start
ORDER BY month_start;

-- ============================================================
-- 2.7.4F.1 | Monthly Customer MRR / 客户月度 MRR
-- Expected / 预期: 15 rows (3 customers x 5 months).
-- ============================================================
SELECT
    STRFTIME('%Y-%m', month_start) AS month,
    customer_id,
    ROUND(customer_mrr, 2) AS customer_mrr
FROM v_p27_customer_month_mrr
ORDER BY month_start, customer_id;

-- ============================================================
-- 2.7.4F.2 | Customer MRR Movement / 客户 MRR 变动分类
-- New means zero-to-positive MRR; reactivations not distinguished.
-- New 表示 MRR 从 0 变正；未单独区分重新激活。
-- ============================================================
SELECT
    STRFTIME('%Y-%m', month_start) AS month,
    customer_id,
    ROUND(previous_mrr, 2) AS previous_mrr,
    ROUND(current_mrr, 2) AS current_mrr,
    movement_type,
    CASE WHEN previous_mrr IS NULL THEN NULL
         ELSE ROUND(current_mrr - previous_mrr, 2)
    END AS mrr_change
FROM v_p27_mrr_movement
ORDER BY month_start, customer_id;

-- ============================================================
-- 2.7.4F.3 | Monthly MRR Bridge / 月度 MRR 桥接表
-- January is Baseline: starting_mrr and movements are NULL.
-- 1 月是基准月：期初及变动项不适用，显示 NULL。
-- Expected / 预期: Feb New=79; Apr Churned=79.
-- ============================================================
WITH bridge AS (
    SELECT
        month_start,
        SUM(previous_mrr) AS starting_mrr,
        SUM(CASE WHEN movement_type = 'New'
                 THEN current_mrr ELSE 0 END) AS new_mrr,
        SUM(CASE WHEN movement_type = 'Churned'
                 THEN previous_mrr ELSE 0 END) AS churned_mrr,
        SUM(CASE WHEN movement_type = 'Expansion'
                 THEN current_mrr - previous_mrr ELSE 0 END)
            AS expansion_mrr,
        SUM(CASE WHEN movement_type = 'Contraction'
                 THEN previous_mrr - current_mrr ELSE 0 END)
            AS contraction_mrr,
        SUM(current_mrr) AS ending_mrr
    FROM v_p27_mrr_movement
    GROUP BY month_start
)
SELECT
    STRFTIME('%Y-%m', month_start) AS month,
    ROUND(starting_mrr, 2) AS starting_mrr,
    CASE WHEN starting_mrr IS NULL THEN NULL
         ELSE ROUND(new_mrr, 2) END AS new_mrr,
    CASE WHEN starting_mrr IS NULL THEN NULL
         ELSE ROUND(churned_mrr, 2) END AS churned_mrr,
    CASE WHEN starting_mrr IS NULL THEN NULL
         ELSE ROUND(expansion_mrr, 2) END AS expansion_mrr,
    CASE WHEN starting_mrr IS NULL THEN NULL
         ELSE ROUND(contraction_mrr, 2) END AS contraction_mrr,
    ROUND(ending_mrr, 2) AS ending_mrr
FROM bridge
ORDER BY month_start;

-- ============================================================
-- 2.7.4F.4 | GRR & NRR / 毛收入留存率与净收入留存率
-- Exclude new customers from numerator; retain opening cohort only.
-- 新客户收入不进入留存率分子。
-- Expected / 预期: Jan NULL; Feb/Mar/May 100%; Apr 54.55%.
-- ============================================================
WITH monthly AS (
    SELECT
        month_start,
        SUM(previous_mrr) AS starting_mrr,
        SUM(CASE WHEN movement_type = 'Churned'
                 THEN previous_mrr ELSE 0 END) AS churned_mrr,
        SUM(CASE WHEN movement_type = 'Contraction'
                 THEN previous_mrr - current_mrr ELSE 0 END)
            AS contraction_mrr,
        SUM(CASE WHEN movement_type = 'Expansion'
                 THEN current_mrr - previous_mrr ELSE 0 END)
            AS expansion_mrr
    FROM v_p27_mrr_movement
    GROUP BY month_start
)
SELECT
    STRFTIME('%Y-%m', month_start) AS month,
    ROUND(starting_mrr, 2) AS starting_mrr,
    ROUND(100.0 * (starting_mrr - churned_mrr - contraction_mrr)
          / NULLIF(starting_mrr, 0), 2) AS grr_pct,
    ROUND(100.0 * (starting_mrr - churned_mrr - contraction_mrr
                   + expansion_mrr)
          / NULLIF(starting_mrr, 0), 2) AS nrr_pct
FROM monthly
ORDER BY month_start;

-- ============================================================
-- 2.7.4F.5 | MRR Bridge Reconciliation / 桥接平衡验证
-- Baseline discrepancy is NULL (not $94.83).
-- 基准月差额显示 NULL，而不是 $94.83。
-- Expected / 预期: Jan BASELINE; Feb-May PASS with $0 difference.
-- ============================================================
WITH monthly AS (
    SELECT
        month_start,
        SUM(previous_mrr) AS starting_mrr,
        SUM(current_mrr) AS ending_mrr,
        SUM(CASE WHEN movement_type = 'New'
                 THEN current_mrr ELSE 0 END) AS new_mrr,
        SUM(CASE WHEN movement_type = 'Churned'
                 THEN previous_mrr ELSE 0 END) AS churned_mrr,
        SUM(CASE WHEN movement_type = 'Expansion'
                 THEN current_mrr - previous_mrr ELSE 0 END)
            AS expansion_mrr,
        SUM(CASE WHEN movement_type = 'Contraction'
                 THEN previous_mrr - current_mrr ELSE 0 END)
            AS contraction_mrr
    FROM v_p27_mrr_movement
    GROUP BY month_start
),
reconciled AS (
    SELECT *,
        ending_mrr - (starting_mrr + new_mrr + expansion_mrr
                      - churned_mrr - contraction_mrr)
            AS difference
    FROM monthly
)
SELECT
    STRFTIME('%Y-%m', month_start) AS month,
    ROUND(difference, 2) AS reconciliation_difference,
    CASE
        WHEN starting_mrr IS NULL THEN 'BASELINE'
        WHEN ABS(difference) < 0.005 THEN 'PASS'
        ELSE 'REVIEW'
    END AS validation_status
FROM reconciled
ORDER BY month_start;

-- ============================================================
-- 2.7.4F.6 | MRR Data Quality / MRR 数据质量检查
-- Checks duplicate keys, null/negative MRR, invalid contracts,
-- and contract dollars-vs-cents consistency.
-- 检查重复键、空值/负值、异常合同、元/分金额不一致。
-- Expected / 预期: 15 rows, all issue counts zero, PASS.
-- ============================================================
WITH checks AS (
    SELECT
        (SELECT COUNT(*) FROM v_p27_customer_month_mrr)
            AS total_rows,
        (SELECT COUNT(*) FROM (
            SELECT month_start, customer_id
            FROM v_p27_customer_month_mrr
            GROUP BY month_start, customer_id
            HAVING COUNT(*) > 1
        )) AS duplicate_keys,
        (SELECT COUNT(*) FROM v_p27_customer_month_mrr
         WHERE customer_mrr < 0) AS negative_mrr_rows,
        (SELECT COUNT(*) FROM v_p27_customer_month_mrr
         WHERE customer_mrr IS NULL) AS null_mrr_rows,
        (SELECT COUNT(*) FROM subscriptions
         WHERE billing_cycle IS NULL
            OR LOWER(TRIM(billing_cycle)) NOT IN ('monthly', 'annual')
            OR contract_price IS NULL OR contract_price < 0
            OR contract_price_cents IS NULL OR contract_price_cents < 0
            OR ABS(contract_price * 100.0 - contract_price_cents) > 0.005
            OR DATE(start_date) IS NULL
            OR (end_date IS NOT NULL AND
                (DATE(end_date) IS NULL OR DATE(end_date) < DATE(start_date)))
        ) AS invalid_subscriptions,
        (SELECT COUNT(*) FROM pragma_foreign_key_check)
            AS foreign_key_violations
)
SELECT *,
    CASE WHEN total_rows = 15
          AND duplicate_keys = 0
          AND negative_mrr_rows = 0
          AND null_mrr_rows = 0
          AND invalid_subscriptions = 0
          AND foreign_key_violations = 0
         THEN 'PASS' ELSE 'REVIEW' END AS validation_status
FROM checks;

-- ============================================================
-- 2.7.5 | Revenue Concentration / 收入集中度
-- Expected / 预期: 1002 76.33%; 1003 15.27%; 1001 8.41%.
-- ============================================================
WITH ranked AS (
    SELECT
        customer_id,
        collected_revenue,
        ROW_NUMBER() OVER (
            ORDER BY collected_revenue DESC, customer_id
        ) AS revenue_rank,
        SUM(collected_revenue) OVER (
            ORDER BY collected_revenue DESC, customer_id
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS cumulative_revenue,
        SUM(collected_revenue) OVER () AS total_revenue
    FROM v_p27_customer_revenue
)
SELECT
    customer_id, revenue_rank,
    ROUND(collected_revenue, 2) AS collected_revenue,
    ROUND(100.0 * collected_revenue / NULLIF(total_revenue, 0), 2)
        AS revenue_share_pct,
    ROUND(100.0 * cumulative_revenue / NULLIF(total_revenue, 0), 2)
        AS cumulative_revenue_share_pct
FROM ranked
ORDER BY revenue_rank;

-- ============================================================
-- 2.7.6 | Payment Reconciliation / 支付收入最终对账
-- Avoid false PASS when the filter accidentally matches zero rows.
-- 防止支付筛选错误导致 0=0 的假阳性 PASS。
-- Expected / 预期: 6 payments, 3 customers, $1035, no orphans,
-- no duplicate IDs, difference $0, PASS.
-- ============================================================
WITH payment_totals AS (
    SELECT
        COUNT(*) AS successful_payment_count,
        COALESCE(SUM(amount), 0) AS payment_total
    FROM payments
    WHERE LOWER(TRIM(payment_status)) = 'succeeded'
      AND DATE(payment_date) <= DATE('2026-05-31')
),
customer_totals AS (
    SELECT
        COUNT(*) AS customer_count,
        COALESCE(SUM(collected_revenue), 0) AS customer_revenue_total
    FROM v_p27_customer_revenue
),
orphans AS (
    SELECT COUNT(*) AS orphan_payment_count
    FROM payments AS p
    LEFT JOIN subscriptions AS s
        ON s.subscription_id = p.subscription_id
    LEFT JOIN customers AS c
        ON c.customer_id = s.customer_id
    WHERE LOWER(TRIM(p.payment_status)) = 'succeeded'
      AND DATE(p.payment_date) <= DATE('2026-05-31')
      AND (s.subscription_id IS NULL OR c.customer_id IS NULL)
),
duplicates AS (
    SELECT COUNT(*) AS duplicate_payment_id_groups
    FROM (
        SELECT payment_id FROM payments
        GROUP BY payment_id HAVING COUNT(*) > 1
    )
)
SELECT
    pt.successful_payment_count,
    ct.customer_count,
    ROUND(pt.payment_total, 2) AS payment_total,
    ROUND(ct.customer_revenue_total, 2) AS customer_revenue_total,
    o.orphan_payment_count,
    d.duplicate_payment_id_groups,
    ROUND(pt.payment_total - ct.customer_revenue_total, 2)
        AS reconciliation_difference,
    CASE
        WHEN pt.successful_payment_count > 0
         AND pt.payment_total > 0
         AND ABS(pt.payment_total - ct.customer_revenue_total) < 0.005
         AND o.orphan_payment_count = 0
         AND d.duplicate_payment_id_groups = 0
        THEN 'PASS' ELSE 'REVIEW'
    END AS validation_status
FROM payment_totals AS pt
CROSS JOIN customer_totals AS ct
CROSS JOIN orphans AS o
CROSS JOIN duplicates AS d;

-- ============================================================
-- 2.7.4F.7 | Final May KPI Snapshot / 5 月最终 KPI
-- Expected / 预期: 3 customers, 2 active, MRR $94.83,
-- annualized ARR $1138, ARPA $47.42.
-- ARR is an annualized run rate, NOT annual cash collections.
-- ARR 为年化运行率，不是实际年度回款。
-- ============================================================
WITH summary AS (
    SELECT
        month_start,
        COUNT(*) AS total_customers,
        SUM(CASE WHEN customer_mrr > 0 THEN 1 ELSE 0 END)
            AS active_customers,
        SUM(customer_mrr) AS total_mrr
    FROM v_p27_customer_month_mrr
    GROUP BY month_start
)
SELECT
    STRFTIME('%Y-%m', month_start) AS month,
    total_customers,
    active_customers,
    ROUND(total_mrr, 2) AS ending_mrr,
    ROUND(total_mrr * 12, 2) AS annualized_arr,
    ROUND(total_mrr / NULLIF(active_customers, 0), 2) AS arpa
FROM summary
WHERE month_start = DATE('2026-05-01');

-- ============================================================
-- End / 文件结束 | Phase 2.7
-- ============================================================
