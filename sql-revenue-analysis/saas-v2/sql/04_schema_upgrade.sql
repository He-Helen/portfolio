
-- Phase 1 - Step 1.4.4C
-- Add integer-cent pricing to subscriptions
-- Run once after backing up the database

-- 1. Add the new column 新增金额字段
ALTER TABLE subscriptions
ADD COLUMN contract_price_cents INTEGER;

-- 2. Convert USD into cents 美元换成美分
UPDATE subscriptions
SET contract_price_cents =
    CAST(ROUND(contract_price * 100, 0) AS INTEGER);

-- 3. Validate the conversion 手动检查
SELECT
    subscription_id,
    contract_price AS price_usd,
    contract_price_cents AS price_cents,
    contract_price_cents / 100.0 AS converted_back_usd
FROM subscriptions
ORDER BY subscription_id;

-- 4. Check for mismatches 自动检查
SELECT COUNT(*) AS mismatch_count
FROM subscriptions
WHERE contract_price_cents IS NULL
   OR contract_price_cents !=
      CAST(ROUND(contract_price * 100, 0) AS INTEGER);
