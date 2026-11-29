-- ============================================================================
-- 12_customer_segmentation.sql
-- SaaS Analytics V2 | Phase 2.5: Customer Segmentation & Revenue Analysis
-- SQLite | Read-only | As-of date: 2026-05-31
-- Revenue definition: successfully collected payments (not contracted MRR).
-- ============================================================================

-- 1. Customer value segmentation: payment counts and collected revenue.
WITH customer_revenue AS (
    SELECT c.customer_id, c.region, c.acquisition_channel, c.company_size,
           COUNT(p.payment_id) AS successful_payments,
           ROUND(COALESCE(SUM(p.amount), 0), 2) AS total_collected_revenue
    FROM customers c
    LEFT JOIN subscriptions s ON s.customer_id = c.customer_id
    LEFT JOIN payments p ON p.subscription_id = s.subscription_id
        AND LOWER(TRIM(p.payment_status)) = 'succeeded'
    GROUP BY c.customer_id, c.region, c.acquisition_channel, c.company_size
)
SELECT *,
       CASE WHEN total_collected_revenue >= 500 THEN 'High Value'
            WHEN total_collected_revenue >= 100 THEN 'Medium Value'
            ELSE 'Low Value' END AS customer_value_segment
FROM customer_revenue
ORDER BY total_collected_revenue DESC, customer_id;

-- 2. Revenue contribution by customer value segment.
WITH customer_revenue AS (
    SELECT c.customer_id, COALESCE(SUM(p.amount), 0) AS revenue
    FROM customers c
    LEFT JOIN subscriptions s ON s.customer_id = c.customer_id
    LEFT JOIN payments p ON p.subscription_id = s.subscription_id
        AND LOWER(TRIM(p.payment_status)) = 'succeeded'
    GROUP BY c.customer_id
), segmented AS (
    SELECT customer_id, revenue,
           CASE WHEN revenue >= 500 THEN 'High Value'
                WHEN revenue >= 100 THEN 'Medium Value'
                ELSE 'Low Value' END AS value_segment
    FROM customer_revenue
), segment_summary AS (
    SELECT value_segment, COUNT(*) AS customer_count,
           ROUND(SUM(revenue), 2) AS segment_revenue
    FROM segmented GROUP BY value_segment
)
SELECT value_segment, customer_count, segment_revenue,
       ROUND(100.0 * segment_revenue /
             NULLIF(SUM(segment_revenue) OVER (), 0), 2) AS revenue_share_pct
FROM segment_summary
ORDER BY segment_revenue DESC;

-- 3. Billing cycle segmentation: counts and collected revenue.
-- Payments are attributed to the billing_cycle currently recorded on the subscription.
WITH billing_summary AS (
    SELECT s.billing_cycle,
           COUNT(DISTINCT s.subscription_id) AS subscription_count,
           COUNT(DISTINCT s.customer_id) AS customer_count,
           COUNT(p.payment_id) AS successful_payments,
           ROUND(COALESCE(SUM(p.amount), 0), 2) AS collected_revenue
    FROM subscriptions s
    LEFT JOIN payments p ON p.subscription_id = s.subscription_id
        AND LOWER(TRIM(p.payment_status)) = 'succeeded'
    GROUP BY s.billing_cycle
)
SELECT *,
       ROUND(100.0 * collected_revenue /
             NULLIF(SUM(collected_revenue) OVER (), 0), 2) AS revenue_share_pct
FROM billing_summary
ORDER BY collected_revenue DESC;

-- 4. Customer activity status and collected revenue as of 2026-05-31.
-- Active: at least one subscription whose start_date <= cutoff and
-- whose end_date is null or on/after cutoff.
-- Revenue is cumulative through cutoff, not just revenue from active subscriptions.
WITH params AS (SELECT '2026-05-31' AS as_of_date),
customer_status AS (
    SELECT c.customer_id,
           CASE WHEN EXISTS (
               SELECT 1 FROM subscriptions s CROSS JOIN params x
               WHERE s.customer_id = c.customer_id
                 AND s.start_date <= x.as_of_date
                 AND (s.end_date IS NULL OR s.end_date >= x.as_of_date)
           ) THEN 'Active' ELSE 'Inactive' END AS customer_status
    FROM customers c
), customer_revenue AS (
    SELECT c.customer_id, COALESCE(SUM(p.amount), 0) AS collected_revenue
    FROM customers c
    LEFT JOIN subscriptions s ON s.customer_id = c.customer_id
    LEFT JOIN payments p ON p.subscription_id = s.subscription_id
        AND LOWER(TRIM(p.payment_status)) = 'succeeded'
        AND p.payment_date <= (SELECT as_of_date FROM params)
    GROUP BY c.customer_id
)
SELECT cs.customer_status, COUNT(*) AS customer_count,
       ROUND(SUM(cr.collected_revenue), 2) AS collected_revenue,
       ROUND(AVG(cr.collected_revenue), 2) AS avg_revenue_per_customer
FROM customer_status cs
JOIN customer_revenue cr ON cr.customer_id = cs.customer_id
GROUP BY cs.customer_status
ORDER BY collected_revenue DESC;

-- 5. Revenue concentration / cumulative contribution (Pareto-style).
WITH customer_revenue AS (
    SELECT c.customer_id, COALESCE(SUM(p.amount), 0) AS collected_revenue
    FROM customers c
    LEFT JOIN subscriptions s ON s.customer_id = c.customer_id
    LEFT JOIN payments p ON p.subscription_id = s.subscription_id
        AND LOWER(TRIM(p.payment_status)) = 'succeeded'
    GROUP BY c.customer_id
), ranked AS (
    SELECT customer_id, collected_revenue,
           ROW_NUMBER() OVER (ORDER BY collected_revenue DESC, customer_id) AS revenue_rank,
           SUM(collected_revenue) OVER (
               ORDER BY collected_revenue DESC, customer_id
               ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
           ) AS cumulative_revenue,
           SUM(collected_revenue) OVER () AS total_revenue
    FROM customer_revenue
)
SELECT customer_id, revenue_rank, ROUND(collected_revenue, 2) AS collected_revenue,
       ROUND(100.0 * collected_revenue / NULLIF(total_revenue, 0), 2) AS revenue_share_pct,
       ROUND(100.0 * cumulative_revenue / NULLIF(total_revenue, 0), 2)
           AS cumulative_revenue_share_pct
FROM ranked
ORDER BY revenue_rank;

-- 6. Reconciliation: payment ledger vs customer-level revenue, and orphan payments.
WITH successful_payments AS (
    SELECT payment_id, subscription_id, amount
    FROM payments
    WHERE LOWER(TRIM(payment_status)) = 'succeeded'
), payment_totals AS (
    SELECT COUNT(*) AS successful_payment_count,
           COALESCE(SUM(amount), 0) AS payment_total
    FROM successful_payments
), customer_totals AS (
    SELECT COALESCE(SUM(customer_revenue), 0) AS customer_revenue_total
    FROM (
        SELECT c.customer_id, COALESCE(SUM(p.amount), 0) AS customer_revenue
        FROM customers c
        LEFT JOIN subscriptions s ON s.customer_id = c.customer_id
        LEFT JOIN successful_payments p ON p.subscription_id = s.subscription_id
        GROUP BY c.customer_id
    ) customer_rollup
), orphan_payments AS (
    SELECT COUNT(*) AS orphan_payment_count
    FROM successful_payments p
    LEFT JOIN subscriptions s ON s.subscription_id = p.subscription_id
    LEFT JOIN customers c ON c.customer_id = s.customer_id
    WHERE c.customer_id IS NULL
)
SELECT pt.successful_payment_count,
       ROUND(pt.payment_total, 2) AS payment_total,
       ROUND(ct.customer_revenue_total, 2) AS customer_revenue_total,
       op.orphan_payment_count,
       ROUND(pt.payment_total - ct.customer_revenue_total, 2) AS reconciliation_difference,
       CASE WHEN pt.successful_payment_count > 0
                 AND ABS(pt.payment_total - ct.customer_revenue_total) < 0.005
                 AND op.orphan_payment_count = 0
            THEN 'PASS' ELSE 'REVIEW' END AS validation_status
FROM payment_totals pt
CROSS JOIN customer_totals ct
CROSS JOIN orphan_payments op;
