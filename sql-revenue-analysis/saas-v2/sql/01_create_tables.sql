--开启 SQLite 的外键约束检查
PRAGMA foreign_keys = ON;


--customers 客户主表
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS customers (
    customer_id INTEGER PRIMARY KEY,

    signup_date TEXT NOT NULL
        CHECK (
            signup_date GLOB
            '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
        ),

    region TEXT NOT NULL
        CHECK (
            region IN (
                'Northeast',
                'Midwest',
                'South',
                'West'
            )
        ),

    acquisition_channel TEXT NOT NULL
        CHECK (
            acquisition_channel IN (
                'Organic',
                'Paid Search',
                'Paid Social',
                'Referral',
                'Partner'
            )
        ),

    company_size TEXT
);



--plans 套餐选项
CREATE TABLE IF NOT EXISTS plans (
    plan_id INTEGER PRIMARY KEY,
    plan_name TEXT NOT NULL UNIQUE,
    monthly_price NUMERIC NOT NULL,
    annual_price NUMERIC NOT NULL,

    CHECK (monthly_price >= 0),
    CHECK (annual_price >= 0)
);


--subscriptions 客户订阅合同
CREATE TABLE IF NOT EXISTS subscriptions (
    subscription_id INTEGER PRIMARY KEY,
    customer_id INTEGER NOT NULL,
    plan_id INTEGER NOT NULL,

    start_date TEXT NOT NULL,
    end_date TEXT,

    billing_cycle TEXT NOT NULL,
    contract_price NUMERIC NOT NULL,

    FOREIGN KEY (customer_id)
        REFERENCES customers(customer_id),

    FOREIGN KEY (plan_id)
        REFERENCES plans(plan_id),

    CHECK (billing_cycle IN ('Monthly', 'Annual')),
    CHECK (contract_price >= 0),
    CHECK (end_date IS NULL OR end_date >= start_date)
);


--subscription_events 订阅事件记录
CREATE TABLE IF NOT EXISTS subscription_events (
    event_id INTEGER PRIMARY KEY,
    subscription_id INTEGER NOT NULL,

    event_date TEXT NOT NULL,
    event_type TEXT NOT NULL,

    old_plan_id INTEGER,
    new_plan_id INTEGER,

    old_contract_price NUMERIC,
    new_contract_price NUMERIC,

    FOREIGN KEY (subscription_id)
        REFERENCES subscriptions(subscription_id),

    FOREIGN KEY (old_plan_id)
        REFERENCES plans(plan_id),

    FOREIGN KEY (new_plan_id)
        REFERENCES plans(plan_id),

    CHECK (
        event_type IN (
            'Activated',
            'Upgraded',
            'Downgraded',
            'Canceled',
            'Reactivated',
            'Price Changed'
        )
    ),

    CHECK (
        old_contract_price IS NULL
        OR old_contract_price >= 0
    ),

    CHECK (
        new_contract_price IS NULL
        OR new_contract_price >= 0
    )
);


--payments 支付情况
CREATE TABLE IF NOT EXISTS payments (
    payment_id INTEGER PRIMARY KEY,
    subscription_id INTEGER NOT NULL,

    payment_date TEXT NOT NULL,
    amount NUMERIC NOT NULL,

    payment_status TEXT NOT NULL,
    payment_type TEXT NOT NULL,

    FOREIGN KEY (subscription_id)
        REFERENCES subscriptions(subscription_id),

    CHECK (
        payment_status IN (
            'Succeeded',
            'Failed',
            'Refunded'
        )
    ),

    CHECK (
        payment_type IN (
            'Subscription',
            'Refund'
        )
    ),

    CHECK (amount >= 0)
);
