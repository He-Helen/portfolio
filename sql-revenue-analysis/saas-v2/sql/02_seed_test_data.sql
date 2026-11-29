
PRAGMA foreign_keys = ON;

-- insert plan 插入套餐信息
INSERT INTO plans (
    plan_id,
    plan_name,
    monthly_price,
    annual_price
)
VALUES
    (1, 'Basic', 29, 290),
    (2, 'Pro', 79, 790),
    (3, 'Business', 199, 1990);


-- insert customer 插入客户信息
INSERT INTO customers (
    customer_id,
    signup_date,
    region,
    acquisition_channel,
    company_size
)
VALUES
    (1001, '2026-01-05', 'Northeast', 'Organic', 'Small'),
    (1002, '2026-01-10', 'West', 'Paid Search', 'Medium'),
    (1003, '2026-02-01', 'South', 'Referral', 'Small');


-- insert subscription 插入订阅合同
INSERT INTO subscriptions (
    subscription_id,
    customer_id,
    plan_id,
    start_date,
    end_date,
    billing_cycle,
    contract_price
)
VALUES
    (501, 1001, 1, '2026-01-05', NULL, 'Monthly', 29),
    (502, 1002, 2, '2026-01-10', NULL, 'Annual', 790),
    (503, 1003, 2, '2026-02-01', '2026-04-01', 'Monthly', 79);


-- insert payment records 支付记录

INSERT INTO payments (
    payment_id,
    subscription_id,
    payment_date,
    amount,
    payment_status,
    payment_type
)
VALUES
    (9001, 501, '2026-01-05', 29, 'Succeeded', 'Subscription'),
    (9002, 502, '2026-01-10', 790, 'Succeeded', 'Subscription'),
    (9003, 501, '2026-02-05', 29, 'Succeeded', 'Subscription'),
    (9004, 503, '2026-02-01', 79, 'Succeeded', 'Subscription'),
    (9005, 501, '2026-03-05', 29, 'Succeeded', 'Subscription'),
    (9006, 503, '2026-03-01', 79, 'Succeeded', 'Subscription');


-- insert subscription event 插入订阅事件

INSERT INTO subscription_events (
    event_id,
    subscription_id,
    event_date,
    event_type,
    old_plan_id,
    new_plan_id,
    old_contract_price,
    new_contract_price
)
VALUES
    (7001, 501, '2026-01-05', 'Activated', NULL, 1, NULL, 29),
    (7002, 502, '2026-01-10', 'Activated', NULL, 2, NULL, 790),
    (7003, 503, '2026-02-01', 'Activated', NULL, 2, NULL, 79),
    (7004, 501, '2026-04-05', 'Upgraded', 1, 2, 29, 79),
    (7005, 503, '2026-03-15', 'Canceled', 2, NULL, 79, NULL);
