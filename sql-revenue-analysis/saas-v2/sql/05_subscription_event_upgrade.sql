-- Phase 1 - Step 1.4.5
-- Subscription event history enhancement
-- Purpose:
-- Track effective dates, billing cycle changes,
-- and historical contract prices in integer cents.
--
-- Migration: run once on the original schema.
-- Requires a database backup before execution.

PRAGMA table_info(subscription_events);


ALTER TABLE subscription_events
ADD COLUMN effective_date TEXT;

ALTER TABLE subscription_events
ADD COLUMN old_billing_cycle TEXT;

ALTER TABLE subscription_events
ADD COLUMN new_billing_cycle TEXT;

ALTER TABLE subscription_events
ADD COLUMN old_contract_price_cents INTEGER;

ALTER TABLE subscription_events
ADD COLUMN new_contract_price_cents INTEGER;



UPDATE subscription_events
SET effective_date = event_date
WHERE effective_date IS NULL;



UPDATE subscription_events
SET
    old_contract_price_cents =
        CASE
            WHEN old_contract_price IS NOT NULL
            THEN CAST(ROUND(old_contract_price * 100, 0) AS INTEGER)
            ELSE NULL
        END,

    new_contract_price_cents =
        CASE
            WHEN new_contract_price IS NOT NULL
            THEN CAST(ROUND(new_contract_price * 100, 0) AS INTEGER)
            ELSE NULL
        END;



UPDATE subscription_events
SET
    old_billing_cycle =
        CASE
            WHEN old_plan_id IS NOT NULL
            THEN (
                SELECT s.billing_cycle
                FROM subscriptions AS s
                WHERE s.subscription_id =
                      subscription_events.subscription_id
            )
            ELSE NULL
        END,

    new_billing_cycle =
        CASE
            WHEN new_plan_id IS NOT NULL
            THEN (
                SELECT s.billing_cycle
                FROM subscriptions AS s
                WHERE s.subscription_id =
                      subscription_events.subscription_id
            )
            ELSE NULL
        END;




SELECT
    event_id,
    subscription_id,
    event_type,
    event_date,
    effective_date,
    old_billing_cycle,
    new_billing_cycle,
    old_contract_price_cents,
    new_contract_price_cents
FROM subscription_events
ORDER BY subscription_id, effective_date, event_id;



SELECT
    COUNT(*) AS missing_effective_dates
FROM subscription_events
WHERE effective_date IS NULL;
