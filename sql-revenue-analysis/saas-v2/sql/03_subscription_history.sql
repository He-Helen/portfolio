-- Inspect subscription lifecycle events 按日期排列的订阅周期

SELECT
    e.event_id,
    e.subscription_id,
    e.event_date,
    e.event_type,
    e.old_plan_id,
    e.new_plan_id,
    e.old_contract_price,
    e.new_contract_price
FROM subscription_events AS e
ORDER BY
    e.subscription_id,
    e.event_date,
    e.event_id;


-- Retrieve latest plan-changing event 最新plan变化

WITH ranked_events AS (
    SELECT
        subscription_id,
        event_date,
        event_type,
        new_plan_id,
        new_contract_price,

        ROW_NUMBER() OVER (
            PARTITION BY subscription_id
            ORDER BY event_date DESC, event_id DESC
        ) AS rn

    FROM subscription_events
    WHERE event_type IN (
        'Activated',
        'Upgraded',
        'Downgraded',
        'Reactivated',
        'Price Changed'
    )
)

SELECT
    r.subscription_id,
    r.event_date,
    r.event_type,
    p.plan_name,
    r.new_contract_price
FROM ranked_events AS r
LEFT JOIN plans AS p
    ON r.new_plan_id = p.plan_id
WHERE r.rn = 1
ORDER BY r.subscription_id;


-- Reconstruct subscription state as of a date 按照日期检索订阅

WITH ranked_events AS (
    SELECT
        subscription_id,
        event_date,
        new_plan_id,
        new_contract_price,

        ROW_NUMBER() OVER (
            PARTITION BY subscription_id
            ORDER BY event_date DESC, event_id DESC
        ) AS rn

    FROM subscription_events

    WHERE event_date <= '2026-03-31'
      AND event_type IN (
          'Activated',
          'Upgraded',
          'Downgraded',
          'Reactivated',
          'Price Changed'
      )
)

SELECT
    s.subscription_id,
    c.customer_id,
    p.plan_name,
    r.new_contract_price,
    s.billing_cycle
FROM subscriptions AS s
JOIN customers AS c
    ON s.customer_id = c.customer_id
JOIN ranked_events AS r
    ON s.subscription_id = r.subscription_id
   AND r.rn = 1
JOIN plans AS p
    ON r.new_plan_id = p.plan_id
WHERE s.start_date <= '2026-03-31'
  AND (
      s.end_date IS NULL
      OR s.end_date > '2026-03-31'
  )
ORDER BY s.subscription_id;
