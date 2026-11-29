#Part 1 — 创建数据库与表结构
import sqlite3
import random
import calendar
from pathlib import Path
from datetime import date, timedelta

R = random.Random(20261110)

BASE = Path(__file__).resolve().parent
DATA = BASE / "data"
DATA.mkdir(exist_ok=True)

DB = DATA / "saas_analytics_extended.db"

# Safety: never overwrite an existing database.
if DB.exists():
    raise FileExistsError(
        f"{DB} already exists. Rename or move it before regenerating."
    )

conn = sqlite3.connect(DB)
conn.execute("PRAGMA foreign_keys = ON")

conn.executescript("""
CREATE TABLE customers (
    customer_id INTEGER PRIMARY KEY,
    signup_date TEXT NOT NULL,
    region TEXT NOT NULL,
    acquisition_channel TEXT NOT NULL,
    company_size TEXT
);

CREATE TABLE plans (
    plan_id INTEGER PRIMARY KEY,
    plan_name TEXT NOT NULL UNIQUE,
    monthly_price NUMERIC NOT NULL,
    annual_price NUMERIC NOT NULL
);

CREATE TABLE subscriptions (
    subscription_id INTEGER PRIMARY KEY,
    customer_id INTEGER NOT NULL REFERENCES customers(customer_id),
    plan_id INTEGER NOT NULL REFERENCES plans(plan_id),
    start_date TEXT NOT NULL,
    end_date TEXT,
    billing_cycle TEXT NOT NULL,
    contract_price NUMERIC NOT NULL,
    contract_price_cents INTEGER
);

CREATE TABLE subscription_events (
    event_id INTEGER PRIMARY KEY,
    subscription_id INTEGER NOT NULL
        REFERENCES subscriptions(subscription_id),
    event_date TEXT NOT NULL,
    event_type TEXT NOT NULL,
    old_plan_id INTEGER REFERENCES plans(plan_id),
    new_plan_id INTEGER REFERENCES plans(plan_id),
    old_contract_price NUMERIC,
    new_contract_price NUMERIC,
    effective_date TEXT,
    old_billing_cycle TEXT,
    new_billing_cycle TEXT,
    old_contract_price_cents INTEGER,
    new_contract_price_cents INTEGER
);

CREATE TABLE payments (
    payment_id INTEGER PRIMARY KEY,
    subscription_id INTEGER NOT NULL
        REFERENCES subscriptions(subscription_id),
    payment_date TEXT NOT NULL,
    amount NUMERIC NOT NULL,
    payment_status TEXT NOT NULL,
    payment_type TEXT NOT NULL
);
""")

plans = {
    1: (2900, 29000),
    2: (7900, 79000),
    3: (14900, 149000),
    4: (29900, 299000)
}

names = ["Starter", "Growth", "Business", "Enterprise"]

for pid, (monthly, annual) in plans.items():
    conn.execute(
        "INSERT INTO plans VALUES (?, ?, ?, ?)",
        (pid, names[pid - 1], monthly / 100, annual / 100)
    )

def monthdate(i):
    return date(2025 + i // 12, i % 12 + 1, 1)

def addmonth(d, n):
    y = d.year + (d.month - 1 + n) // 12
    m = (d.month - 1 + n) % 12 + 1
    day = min(d.day, calendar.monthrange(y, m)[1])
    return date(y, m, day)

def price(plan_id, cycle):
    return plans[plan_id][0 if cycle == "Monthly" else 1]

def add_event(sid, when, event_type, old_plan,
              new_plan, old_cycle, new_cycle):
    old = price(old_plan, old_cycle) if old_plan and old_cycle else None
    new = price(new_plan, new_cycle) if new_plan and new_cycle else None

    events.append((
        sid, when.isoformat(), event_type,
        old_plan, new_plan,
        old / 100 if old is not None else None,
        new / 100 if new is not None else None,
        when.isoformat(),
        old_cycle, new_cycle, old, new
    ))



#Part 2 — 生成 5,000 客户、6,500 订阅及 12,000 事件
customers = []
subs = []
events = []
by_sub = {}

for i in range(5000):
    cid = 10001 + i

    # First 1,500 customers have a churn/reactivation scenario.
    max_m = 15 if i < 1500 else 21
    signup = monthdate(R.randrange(max_m))
    signup += timedelta(days=R.randrange(25))

    customers.append((
        cid,
        signup.isoformat(),
        R.choice(["Northeast", "South", "Midwest", "West"]),
        R.choice([
            "Organic", "Paid Search", "Referral",
            "Partner", "Outbound"
        ]),
        R.choice(["Small", "Medium", "Large"])
    ))

    sid = 20001 + i
    plan = R.choices([1, 2, 3, 4], [40, 35, 20, 5])[0]
    cycle = R.choices(
        ["Monthly", "Annual"], [65, 35]
    )[0]

    end = (
        addmonth(signup, R.randint(1, 3))
        if i < 1500 else None
    )

    cents = price(plan, cycle)

    subs.append((
        sid, cid, plan, signup.isoformat(),
        end.isoformat() if end else None,
        cycle, cents / 100, cents
    ))

    by_sub[sid] = (signup, end, plan, cycle)
    add_event(sid, signup, "Activated",
              None, plan, None, cycle)

    if end:
        add_event(sid, end, "Canceled",
                  plan, None, cycle, None)

    if i < 1500:
        start2 = addmonth(end, R.randint(1, 2))
        sid2 = 25001 + i

        p2 = R.choices([1, 2, 3, 4], [35, 35, 25, 5])[0]
        cy2 = R.choice([
            "Monthly", "Monthly", "Annual", "Annual"
        ])
        value = price(p2, cy2)

        subs.append((
            sid2, cid, p2, start2.isoformat(),
            None, cy2, value / 100, value
        ))

        by_sub[sid2] = (start2, None, p2, cy2)

        add_event(sid2, start2, "Activated",
                  None, p2, None, cy2)

# Exactly 4,000 contract changes.
eligible = [
    s[0] for s in subs
    if s[4] is None
]

for sid in R.sample(eligible, 4000):
    start, end, p, cy = by_sub[sid]
    latest = date(2026, 10, 25)

    when = start + timedelta(
        days=R.randint(10, max(10, (latest - start).days))
    )

    if R.random() < 0.25:
        newp = p
        newcy = (
            "Annual" if cy == "Monthly" else "Monthly"
        )
        event_type = "Billing_Cycle_Changed"
    else:
        newp = R.choice([x for x in plans if x != p])
        newcy = cy

        old_mrr = price(p, cy) / (
            12 if cy == "Annual" else 1
        )
        new_mrr = price(newp, newcy) / (
            12 if newcy == "Annual" else 1
        )

        event_type = (
            "Upgraded" if new_mrr > old_mrr
            else "Downgraded"
        )

    add_event(
        sid, when, event_type,
        p, newp, cy, newcy
    )

conn.executemany(
    "INSERT INTO customers VALUES (?, ?, ?, ?, ?)",
    customers
)

conn.executemany(
    "INSERT INTO subscriptions VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
    subs
)

conn.executemany("""
    INSERT INTO subscription_events (
        subscription_id, event_date, event_type,
        old_plan_id, new_plan_id,
        old_contract_price, new_contract_price,
        effective_date,
        old_billing_cycle, new_billing_cycle,
        old_contract_price_cents, new_contract_price_cents
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
""", events)

print("Customers:", len(customers))
print("Subscriptions:", len(subs))
print("Events:", len(events))



#Part 3 — 生成 45,000 笔付款交易

changes = {}

for row in events:
    sid, when, typ, op, np, old, new, eff, oc, nc, oldc, newc = row

    if typ in (
        "Upgraded", "Downgraded", "Billing_Cycle_Changed"
    ):
        changes[sid] = (
            date.fromisoformat(eff), np, nc
        )

payments = []
cutoff = date(2026, 10, 31)

for sid, (start, end, p, cy) in by_sub.items():
    segments = [(start, p, cy)]

    if sid in changes:
        segments.append(changes[sid])

    for j, (seg_start, sp, sc) in enumerate(segments):
        if j + 1 < len(segments):
            seg_end = segments[j + 1][0]
        else:
            seg_end = end or cutoff + timedelta(days=1)

        k = 0

        while True:
            interval = 1 if sc == "Monthly" else 12
            due = addmonth(seg_start, k * interval)

            if due >= seg_end or due > cutoff:
                break

            amount = price(sp, sc) / 100
            status = (
                "Succeeded" if R.random() < 0.94
                else "Failed"
            )

            payments.append((
                sid, due.isoformat(),
                amount, status, "Charge"
            ))

            k += 1

# Add retries and refunds to reach exactly 45,000 transactions.
needed = 45000 - len(payments)

if needed < 0:
    raise ValueError("Generated more than 45,000 billing attempts.")

refund_n = min(200, needed // 5)
retry_n = needed - refund_n

failed = [
    x for x in payments
    if x[3] == "Failed"
    and date.fromisoformat(x[1]) <= cutoff - timedelta(days=2)
]

successful = [
    x for x in payments
    if x[3] == "Succeeded"
    and date.fromisoformat(x[1]) <= cutoff - timedelta(days=3)
]

if len(failed) < retry_n or len(successful) < refund_n:
    raise ValueError("Insufficient transactions for retries/refunds.")

for sid, dt, amount, _, _ in R.sample(failed, retry_n):
    retry_date = date.fromisoformat(dt) + timedelta(days=2)

    payments.append((
        sid, retry_date.isoformat(),
        amount, "Succeeded", "Retry"
    ))

for sid, dt, amount, _, _ in R.sample(successful, refund_n):
    refund_date = date.fromisoformat(dt) + timedelta(days=3)

    payments.append((
        sid, refund_date.isoformat(),
        -amount, "Succeeded", "Refund"
    ))

R.shuffle(payments)

conn.executemany("""
    INSERT INTO payments (
        subscription_id, payment_date,
        amount, payment_status, payment_type
    )
    VALUES (?, ?, ?, ?, ?)
""", payments)

print("Payments:", len(payments))



#Part 4 — 数据验收与保存

expected = {
    "customers": 5000,
    "plans": 4,
    "subscriptions": 6500,
    "subscription_events": 12000,
    "payments": 45000
}

for table, target in expected.items():
    actual = conn.execute(
        f"SELECT COUNT(*) FROM {table}"
    ).fetchone()[0]

    assert actual == target, (
        f"{table}: expected {target}, got {actual}"
    )
    print(f"PASS | {table}: {actual:,}")

fk_errors = conn.execute(
    "PRAGMA foreign_key_check"
).fetchall()

integrity = conn.execute(
    "PRAGMA integrity_check"
).fetchone()[0]

assert not fk_errors, f"Foreign key errors: {fk_errors}"
assert integrity == "ok", integrity

conn.commit()
conn.close()

print()
print("DATABASE GENERATED SUCCESSFULLY")
print("Total records:", sum(expected.values()))
print("Database path:", DB)
