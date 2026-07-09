from __future__ import annotations

from sqlalchemy.engine import Engine

from .db import execute_sql


SQLITE_SCHEMA = """
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS departments (
    department_id INTEGER PRIMARY KEY AUTOINCREMENT,
    department_code TEXT NOT NULL UNIQUE,
    department_name TEXT NOT NULL,
    department_head TEXT,
    is_active INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS cost_centers (
    cost_center_id INTEGER PRIMARY KEY AUTOINCREMENT,
    cost_center_code TEXT NOT NULL UNIQUE,
    cost_center_name TEXT NOT NULL,
    department_id INTEGER,
    is_active INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS chart_of_accounts (
    account_id INTEGER PRIMARY KEY AUTOINCREMENT,
    account_code TEXT NOT NULL UNIQUE,
    account_name TEXT NOT NULL,
    account_type TEXT NOT NULL,
    normal_balance TEXT NOT NULL,
    statement_line TEXT NOT NULL,
    cash_flow_category TEXT NOT NULL DEFAULT 'Operating',
    is_bank_account INTEGER NOT NULL DEFAULT 0,
    is_active INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS allocation_rules (
    allocation_rule_id INTEGER PRIMARY KEY AUTOINCREMENT,
    rule_name TEXT NOT NULL,
    rule_priority INTEGER NOT NULL DEFAULT 100,
    transaction_direction TEXT NOT NULL DEFAULT 'ANY',
    keyword_pattern TEXT,
    counterparty_pattern TEXT,
    min_abs_amount REAL,
    max_abs_amount REAL,
    mapped_account_code TEXT NOT NULL,
    default_department_code TEXT,
    cash_flow_category TEXT NOT NULL DEFAULT 'Operating',
    confidence_score REAL NOT NULL DEFAULT 80,
    requires_review INTEGER NOT NULL DEFAULT 0,
    is_active INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS bank_accounts (
    bank_account_id INTEGER PRIMARY KEY AUTOINCREMENT,
    bank_name TEXT NOT NULL,
    account_name TEXT NOT NULL,
    currency_code TEXT NOT NULL DEFAULT 'USD',
    gl_account_code TEXT NOT NULL,
    is_active INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS raw_bank_transactions (
    raw_transaction_id INTEGER PRIMARY KEY AUTOINCREMENT,
    bank_account_id INTEGER NOT NULL,
    transaction_date TEXT NOT NULL,
    value_date TEXT,
    description TEXT NOT NULL,
    counterparty_name TEXT,
    reference_no TEXT,
    amount REAL NOT NULL,
    currency_code TEXT NOT NULL DEFAULT 'USD',
    source_file TEXT,
    source_row_no INTEGER,
    external_transaction_id TEXT,
    manually_mapped_account_code TEXT,
    manually_mapped_department_code TEXT,
    review_status TEXT NOT NULL DEFAULT 'UNREVIEWED',
    notes TEXT
);

CREATE TABLE IF NOT EXISTS allocated_transactions (
    allocated_transaction_id INTEGER PRIMARY KEY AUTOINCREMENT,
    raw_transaction_id INTEGER NOT NULL UNIQUE,
    transaction_date TEXT NOT NULL,
    description TEXT NOT NULL,
    counterparty_name TEXT,
    reference_no TEXT,
    amount REAL NOT NULL,
    transaction_direction TEXT NOT NULL,
    bank_account_code TEXT NOT NULL,
    mapped_account_code TEXT NOT NULL,
    mapped_department_code TEXT,
    cash_flow_category TEXT NOT NULL,
    allocation_rule_name TEXT,
    confidence_score REAL NOT NULL,
    needs_review INTEGER NOT NULL DEFAULT 0,
    review_status TEXT NOT NULL DEFAULT 'UNREVIEWED'
);

CREATE TABLE IF NOT EXISTS customers (
    customer_id INTEGER PRIMARY KEY AUTOINCREMENT,
    customer_code TEXT UNIQUE,
    customer_name TEXT NOT NULL,
    email TEXT,
    phone TEXT,
    billing_address TEXT,
    tax_registration_no TEXT,
    payment_terms_days INTEGER NOT NULL DEFAULT 30
);

CREATE TABLE IF NOT EXISTS suppliers (
    supplier_id INTEGER PRIMARY KEY AUTOINCREMENT,
    supplier_code TEXT UNIQUE,
    supplier_name TEXT NOT NULL,
    email TEXT,
    phone TEXT,
    billing_address TEXT,
    tax_registration_no TEXT,
    payment_terms_days INTEGER NOT NULL DEFAULT 30
);

CREATE TABLE IF NOT EXISTS products (
    product_id INTEGER PRIMARY KEY AUTOINCREMENT,
    sku TEXT NOT NULL UNIQUE,
    product_name TEXT NOT NULL,
    product_category TEXT,
    product_type TEXT NOT NULL DEFAULT 'INVENTORY',
    unit_of_measure TEXT NOT NULL DEFAULT 'Unit',
    standard_cost REAL NOT NULL DEFAULT 0,
    list_price REAL NOT NULL DEFAULT 0,
    reorder_point REAL NOT NULL DEFAULT 0,
    reorder_quantity REAL NOT NULL DEFAULT 0,
    revenue_account_code TEXT DEFAULT '4000',
    cogs_account_code TEXT DEFAULT '5000',
    inventory_account_code TEXT DEFAULT '1200',
    is_active INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS invoices (
    invoice_id INTEGER PRIMARY KEY AUTOINCREMENT,
    invoice_no TEXT NOT NULL UNIQUE,
    customer_code TEXT NOT NULL,
    invoice_date TEXT NOT NULL,
    due_date TEXT NOT NULL,
    department_code TEXT,
    currency_code TEXT NOT NULL DEFAULT 'USD',
    status TEXT NOT NULL DEFAULT 'ISSUED',
    notes TEXT
);

CREATE TABLE IF NOT EXISTS invoice_lines (
    invoice_line_id INTEGER PRIMARY KEY AUTOINCREMENT,
    invoice_no TEXT NOT NULL,
    line_no INTEGER NOT NULL,
    sku TEXT,
    description TEXT NOT NULL,
    quantity REAL NOT NULL DEFAULT 1,
    unit_price REAL NOT NULL,
    discount_pct REAL NOT NULL DEFAULT 0,
    tax_rate_pct REAL NOT NULL DEFAULT 0,
    revenue_account_code TEXT DEFAULT '4000',
    department_code TEXT
);

CREATE TABLE IF NOT EXISTS invoice_payments (
    invoice_payment_id INTEGER PRIMARY KEY AUTOINCREMENT,
    invoice_no TEXT NOT NULL,
    payment_date TEXT NOT NULL,
    bank_account_id INTEGER NOT NULL,
    amount REAL NOT NULL,
    reference_no TEXT
);

CREATE TABLE IF NOT EXISTS bills (
    bill_id INTEGER PRIMARY KEY AUTOINCREMENT,
    bill_no TEXT NOT NULL UNIQUE,
    supplier_code TEXT NOT NULL,
    bill_date TEXT NOT NULL,
    due_date TEXT NOT NULL,
    department_code TEXT,
    currency_code TEXT NOT NULL DEFAULT 'USD',
    status TEXT NOT NULL DEFAULT 'APPROVED',
    notes TEXT
);

CREATE TABLE IF NOT EXISTS bill_lines (
    bill_line_id INTEGER PRIMARY KEY AUTOINCREMENT,
    bill_no TEXT NOT NULL,
    line_no INTEGER NOT NULL,
    sku TEXT,
    description TEXT NOT NULL,
    quantity REAL NOT NULL DEFAULT 1,
    unit_cost REAL NOT NULL,
    discount_pct REAL NOT NULL DEFAULT 0,
    tax_rate_pct REAL NOT NULL DEFAULT 0,
    expense_account_code TEXT DEFAULT '9999',
    department_code TEXT
);

CREATE TABLE IF NOT EXISTS bill_payments (
    bill_payment_id INTEGER PRIMARY KEY AUTOINCREMENT,
    bill_no TEXT NOT NULL,
    payment_date TEXT NOT NULL,
    bank_account_id INTEGER NOT NULL,
    amount REAL NOT NULL,
    reference_no TEXT
);

CREATE TABLE IF NOT EXISTS inventory_transactions (
    inventory_transaction_id INTEGER PRIMARY KEY AUTOINCREMENT,
    transaction_date TEXT NOT NULL,
    warehouse_code TEXT NOT NULL DEFAULT 'MAIN',
    sku TEXT NOT NULL,
    transaction_type TEXT NOT NULL,
    quantity REAL NOT NULL,
    unit_cost REAL NOT NULL DEFAULT 0,
    reference_type TEXT,
    reference_no TEXT,
    notes TEXT
);

CREATE TABLE IF NOT EXISTS payroll_lines (
    payroll_line_id INTEGER PRIMARY KEY AUTOINCREMENT,
    payment_date TEXT NOT NULL,
    employee_code TEXT,
    employee_name TEXT NOT NULL,
    department_code TEXT,
    gross_pay REAL NOT NULL DEFAULT 0,
    employer_tax_benefits REAL NOT NULL DEFAULT 0,
    employee_tax_withheld REAL NOT NULL DEFAULT 0,
    other_deductions REAL NOT NULL DEFAULT 0,
    bank_account_id INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS fixed_assets (
    fixed_asset_id INTEGER PRIMARY KEY AUTOINCREMENT,
    asset_code TEXT NOT NULL UNIQUE,
    asset_name TEXT NOT NULL,
    purchase_date TEXT NOT NULL,
    in_service_date TEXT NOT NULL,
    cost_amount REAL NOT NULL,
    salvage_value REAL NOT NULL DEFAULT 0,
    useful_life_months INTEGER NOT NULL,
    department_code TEXT,
    status TEXT NOT NULL DEFAULT 'ACTIVE'
);

CREATE TABLE IF NOT EXISTS loans (
    loan_id INTEGER PRIMARY KEY AUTOINCREMENT,
    loan_name TEXT NOT NULL,
    lender_name TEXT NOT NULL,
    start_date TEXT NOT NULL,
    original_principal REAL NOT NULL,
    interest_rate_annual_pct REAL NOT NULL DEFAULT 0,
    liability_account_code TEXT DEFAULT '2500',
    status TEXT NOT NULL DEFAULT 'ACTIVE'
);

CREATE TABLE IF NOT EXISTS loan_payments (
    loan_payment_id INTEGER PRIMARY KEY AUTOINCREMENT,
    loan_name TEXT NOT NULL,
    payment_date TEXT NOT NULL,
    bank_account_id INTEGER NOT NULL,
    principal_paid REAL NOT NULL DEFAULT 0,
    interest_paid REAL NOT NULL DEFAULT 0,
    fees_paid REAL NOT NULL DEFAULT 0,
    reference_no TEXT
);
"""


STARTER_DATA = """
INSERT OR IGNORE INTO departments (department_code, department_name) VALUES
('ADMIN','Administration'),
('SALES','Sales'),
('MKT','Marketing'),
('OPS','Operations'),
('FIN','Finance'),
('HR','Human Resources'),
('IT','Information Technology');

INSERT OR IGNORE INTO chart_of_accounts
(account_code, account_name, account_type, normal_balance, statement_line, cash_flow_category, is_bank_account)
VALUES
('1000','Cash on Hand','Asset','Debit','Cash and Cash Equivalents','Operating',1),
('1010','Main Bank Account','Asset','Debit','Cash and Cash Equivalents','Operating',1),
('1100','Accounts Receivable','Asset','Debit','Accounts Receivable','Operating',0),
('1200','Inventory','Asset','Debit','Inventory','Operating',0),
('1300','Prepaid Expenses','Asset','Debit','Prepaids','Operating',0),
('1400','Recoverable Tax','Asset','Debit','Tax Receivable','Operating',0),
('1500','Fixed Assets','Asset','Debit','Fixed Assets','Investing',0),
('1509','Accumulated Depreciation','Asset','Credit','Accumulated Depreciation','NonCash',0),
('2000','Accounts Payable','Liability','Credit','Accounts Payable','Operating',0),
('2200','Sales Tax Payable','Liability','Credit','Tax Payable','Operating',0),
('2210','Payroll Liabilities','Liability','Credit','Payroll Liabilities','Operating',0),
('2500','Loans Payable','Liability','Credit','Debt','Financing',0),
('3000','Share Capital','Equity','Credit','Share Capital','Financing',0),
('3100','Retained Earnings','Equity','Credit','Retained Earnings','NonCash',0),
('4000','Product Sales Revenue','Revenue','Credit','Revenue','Operating',0),
('4100','Service Revenue','Revenue','Credit','Revenue','Operating',0),
('4200','Other Income','Revenue','Credit','Other Income','Operating',0),
('5000','Cost of Goods Sold','COGS','Debit','Cost of Goods Sold','Operating',0),
('6000','Advertising and Marketing','Expense','Debit','Advertising and Marketing','Operating',0),
('6010','Software and Subscriptions','Expense','Debit','Software and Subscriptions','Operating',0),
('6020','Office Supplies','Expense','Debit','Office and Administrative','Operating',0),
('6030','Rent Expense','Expense','Debit','Rent','Operating',0),
('6040','Utilities Expense','Expense','Debit','Utilities','Operating',0),
('6050','Travel and Entertainment','Expense','Debit','Travel and Entertainment','Operating',0),
('6060','Professional Fees','Expense','Debit','Professional Fees','Operating',0),
('6070','Bank Charges and Payment Fees','Expense','Debit','Bank Fees','Operating',0),
('6100','Salaries and Wages','Expense','Debit','Payroll','Operating',0),
('6110','Employer Payroll Taxes and Benefits','Expense','Debit','Payroll Taxes and Benefits','Operating',0),
('6500','Depreciation Expense','Expense','Debit','Depreciation','NonCash',0),
('7000','Interest Expense','Expense','Debit','Interest','Financing',0),
('8000','Income Tax Expense','Expense','Debit','Income Tax','Operating',0),
('9999','Suspense / Needs Review','Expense','Debit','Unclassified / Needs Review','Unclassified',0);

INSERT OR IGNORE INTO bank_accounts (bank_account_id, bank_name, account_name, currency_code, gl_account_code)
VALUES (1, 'Default Bank', 'Main Operating Account', 'USD', '1010');

INSERT OR IGNORE INTO allocation_rules
(rule_name, rule_priority, transaction_direction, keyword_pattern, mapped_account_code, default_department_code, cash_flow_category, confidence_score, requires_review)
VALUES
('Card / Payment Processor Sales',10,'INFLOW','stripe','4000','SALES','Operating',95,0),
('POS Sales',11,'INFLOW','pos','4000','SALES','Operating',90,0),
('Service Revenue',12,'INFLOW','service','4100','SALES','Operating',85,0),
('Marketing - Meta',20,'OUTFLOW','facebook','6000','MKT','Operating',95,0),
('Marketing - Google Ads',21,'OUTFLOW','google ads','6000','MKT','Operating',95,0),
('Software Subscription',30,'OUTFLOW','subscription','6010','IT','Operating',85,0),
('Rent',40,'OUTFLOW','rent','6030','ADMIN','Operating',90,0),
('Utilities',41,'OUTFLOW','utility','6040','ADMIN','Operating',90,0),
('Payroll',50,'OUTFLOW','payroll','6100','HR','Operating',90,0),
('Bank Fees',60,'OUTFLOW','bank fee','6070','FIN','Operating',90,0),
('Inventory Purchase',70,'OUTFLOW','inventory','1200','OPS','Operating',80,1);
"""


def init_sqlite_database(engine: Engine) -> None:
    """Create SQLite-compatible operational tables and starter data."""
    execute_sql(SQLITE_SCHEMA, engine=engine)
    execute_sql(STARTER_DATA, engine=engine)
