BEGIN TRANSACTION;
CREATE TABLE IF NOT EXISTS "customers" (
	"customer_id"	INTEGER,
	"signup_date"	TEXT NOT NULL,
	"region"	TEXT NOT NULL,
	"acquisition_channel"	TEXT NOT NULL,
	"company_size"	TEXT,
	PRIMARY KEY("customer_id"),
	CHECK("acquisition_channel" IN ('Organic', 'Paid Search', 'Paid Social', 'Referral', 'Partner'))
);
CREATE TABLE IF NOT EXISTS "payments" (
	"payment_id"	INTEGER,
	"subscription_id"	INTEGER NOT NULL,
	"payment_date"	TEXT NOT NULL,
	"amount"	NUMERIC NOT NULL,
	"payment_status"	TEXT NOT NULL,
	"payment_type"	TEXT NOT NULL,
	PRIMARY KEY("payment_id"),
	FOREIGN KEY("subscription_id") REFERENCES "subscriptions"("subscription_id"),
	CHECK("payment_status" IN ('Succeeded', 'Failed', 'Refunded')),
	CHECK("payment_type" IN ('Subscription', 'Refund')),
	CHECK("amount" >= 0)
);
CREATE TABLE IF NOT EXISTS "plans" (
	"plan_id"	INTEGER,
	"plan_name"	TEXT NOT NULL UNIQUE,
	"monthly_price"	NUMERIC NOT NULL,
	"annual_price"	NUMERIC NOT NULL,
	PRIMARY KEY("plan_id"),
	CHECK("monthly_price" >= 0),
	CHECK("annual_price" >= 0)
);
CREATE TABLE IF NOT EXISTS "subscription_events" (
	"event_id"	INTEGER,
	"subscription_id"	INTEGER NOT NULL,
	"event_date"	TEXT NOT NULL,
	"event_type"	TEXT NOT NULL,
	"old_plan_id"	INTEGER,
	"new_plan_id"	INTEGER,
	"old_contract_price"	NUMERIC,
	"new_contract_price"	NUMERIC,
	"effective_date"	TEXT,
	"old_billing_cycle"	TEXT,
	"new_billing_cycle"	TEXT,
	"old_contract_price_cents"	INTEGER,
	"new_contract_price_cents"	INTEGER,
	PRIMARY KEY("event_id"),
	FOREIGN KEY("new_plan_id") REFERENCES "plans"("plan_id"),
	FOREIGN KEY("old_plan_id") REFERENCES "plans"("plan_id"),
	FOREIGN KEY("subscription_id") REFERENCES "subscriptions"("subscription_id"),
	CHECK("event_type" IN ('Activated', 'Upgraded', 'Downgraded', 'Canceled', 'Reactivated', 'Price Changed')),
	CHECK("old_contract_price" IS NULL OR "old_contract_price" >= 0),
	CHECK("new_contract_price" IS NULL OR "new_contract_price" >= 0)
);
CREATE TABLE IF NOT EXISTS "subscriptions" (
	"subscription_id"	INTEGER,
	"customer_id"	INTEGER NOT NULL,
	"plan_id"	INTEGER NOT NULL,
	"start_date"	TEXT NOT NULL,
	"end_date"	TEXT,
	"billing_cycle"	TEXT NOT NULL,
	"contract_price"	NUMERIC NOT NULL,
	"contract_price_cents"	INTEGER,
	PRIMARY KEY("subscription_id"),
	FOREIGN KEY("customer_id") REFERENCES "customers"("customer_id"),
	FOREIGN KEY("plan_id") REFERENCES "plans"("plan_id"),
	CHECK("billing_cycle" IN ('Monthly', 'Annual')),
	CHECK("contract_price" >= 0),
	CHECK("end_date" IS NULL OR "end_date" >= "start_date")
);
INSERT INTO "customers" VALUES (1001,'2026-01-05','Northeast','Organic','Small');
INSERT INTO "customers" VALUES (1002,'2026-01-10','West','Paid Search','Medium');
INSERT INTO "customers" VALUES (1003,'2026-02-01','South','Referral','Small');
INSERT INTO "payments" VALUES (9001,501,'2026-01-05',29,'Succeeded','Subscription');
INSERT INTO "payments" VALUES (9002,502,'2026-01-10',790,'Succeeded','Subscription');
INSERT INTO "payments" VALUES (9003,501,'2026-02-05',29,'Succeeded','Subscription');
INSERT INTO "payments" VALUES (9004,503,'2026-02-01',79,'Succeeded','Subscription');
INSERT INTO "payments" VALUES (9005,501,'2026-03-05',29,'Succeeded','Subscription');
INSERT INTO "payments" VALUES (9006,503,'2026-03-01',79,'Succeeded','Subscription');
INSERT INTO "plans" VALUES (1,'Basic',29,290);
INSERT INTO "plans" VALUES (2,'Pro',79,790);
INSERT INTO "plans" VALUES (3,'Business',199,1990);
INSERT INTO "subscription_events" VALUES (7001,501,'2026-01-05','Activated',NULL,1,NULL,29,'2026-01-05',NULL,'Monthly',NULL,2900);
INSERT INTO "subscription_events" VALUES (7002,502,'2026-01-10','Activated',NULL,2,NULL,790,'2026-01-10',NULL,'Annual',NULL,79000);
INSERT INTO "subscription_events" VALUES (7003,503,'2026-02-01','Activated',NULL,2,NULL,79,'2026-02-01',NULL,'Monthly',NULL,7900);
INSERT INTO "subscription_events" VALUES (7004,501,'2026-04-05','Upgraded',1,2,29,79,'2026-04-05','Monthly','Monthly',2900,7900);
INSERT INTO "subscription_events" VALUES (7005,503,'2026-03-15','Canceled',2,NULL,79,NULL,'2026-03-15','Monthly',NULL,7900,NULL);
INSERT INTO "subscriptions" VALUES (501,1001,1,'2026-01-05',NULL,'Monthly',29,2900);
INSERT INTO "subscriptions" VALUES (502,1002,2,'2026-01-10',NULL,'Annual',790,79000);
INSERT INTO "subscriptions" VALUES (503,1003,2,'2026-02-01','2026-04-01','Monthly',79,7900);
COMMIT;
