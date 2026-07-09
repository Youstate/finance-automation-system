/*
================================================================================
 Automated Finance & Accounting Database
 Target dialect: PostgreSQL 14+
 Purpose:
   - Convert the automated finance workbook into a relational SQL database.
   - Data-entry tables feed automatic allocation, double-entry GL, statements,
     cash flow, inventory, invoicing, forecast, KPIs, dashboard, approvals,
     and monthly close controls.

 How to use:
   1) Run this script in PostgreSQL.
   2) Insert/import master data: departments, customers, suppliers, products.
   3) Import data inputs: raw bank transactions, invoices, bills, payroll,
      inventory movements, fixed assets, debt, budgets, forecast assumptions.
   4) Query the views:
        finance.v_general_ledger
        finance.v_income_statement_monthly
        finance.v_balance_sheet_monthly
        finance.v_cash_flow_monthly
        finance.v_kpi_dashboard_monthly
        finance.v_forecast_income_statement_monthly
        finance.v_department_health_monthly

 Notes:
   - This script intentionally uses views for financial statements. That keeps
     reports automatically refreshed whenever inputs change.
   - For production, connect the input tables to your ERP/accounting app,
     payment processor, POS, bank feed, inventory system, or custom forms.
================================================================================
*/

BEGIN;

DROP SCHEMA IF EXISTS finance CASCADE;
CREATE SCHEMA finance;
SET search_path = finance, public;

-- =============================================================================
-- 00. Shared functions
-- =============================================================================

CREATE OR REPLACE FUNCTION finance.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$;

-- =============================================================================
-- 01. Core master data
-- =============================================================================

CREATE TABLE finance.organizations (
    organization_id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    legal_name           TEXT NOT NULL,
    trading_name         TEXT,
    tax_registration_no  TEXT,
    base_currency        CHAR(3) NOT NULL DEFAULT 'USD',
    fiscal_year_start_month SMALLINT NOT NULL DEFAULT 1 CHECK (fiscal_year_start_month BETWEEN 1 AND 12),
    created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_organizations_updated_at
BEFORE UPDATE ON finance.organizations
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

INSERT INTO finance.organizations (legal_name, trading_name, base_currency)
VALUES ('Default Company', 'Default Company', 'USD');

CREATE TABLE finance.departments (
    department_id    BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    department_code  TEXT NOT NULL UNIQUE,
    department_name  TEXT NOT NULL,
    department_head  TEXT,
    parent_department_id BIGINT REFERENCES finance.departments(department_id),
    is_active        BOOLEAN NOT NULL DEFAULT TRUE,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_departments_updated_at
BEFORE UPDATE ON finance.departments
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

INSERT INTO finance.departments (department_code, department_name, department_head) VALUES
('ADMIN', 'Administration', NULL),
('SALES', 'Sales', NULL),
('MKT', 'Marketing', NULL),
('OPS', 'Operations', NULL),
('FIN', 'Finance', NULL),
('HR', 'Human Resources', NULL),
('IT', 'Information Technology', NULL);

CREATE TABLE finance.cost_centers (
    cost_center_id    BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cost_center_code  TEXT NOT NULL UNIQUE,
    cost_center_name  TEXT NOT NULL,
    department_id     BIGINT REFERENCES finance.departments(department_id),
    is_active         BOOLEAN NOT NULL DEFAULT TRUE,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_cost_centers_updated_at
BEFORE UPDATE ON finance.cost_centers
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

CREATE TABLE finance.projects (
    project_id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_code    TEXT NOT NULL UNIQUE,
    project_name    TEXT NOT NULL,
    department_id   BIGINT REFERENCES finance.departments(department_id),
    start_date      DATE,
    end_date        DATE,
    status          TEXT NOT NULL DEFAULT 'ACTIVE'
                    CHECK (status IN ('PLANNED','ACTIVE','ON_HOLD','COMPLETED','CANCELLED')),
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_projects_updated_at
BEFORE UPDATE ON finance.projects
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

CREATE TABLE finance.fiscal_periods (
    period_id     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    fiscal_year   INT NOT NULL,
    period_no     SMALLINT NOT NULL CHECK (period_no BETWEEN 1 AND 12),
    period_start  DATE NOT NULL,
    period_end    DATE NOT NULL,
    is_closed     BOOLEAN NOT NULL DEFAULT FALSE,
    closed_at     TIMESTAMPTZ,
    UNIQUE (fiscal_year, period_no),
    CHECK (period_end >= period_start)
);

INSERT INTO finance.fiscal_periods (fiscal_year, period_no, period_start, period_end)
SELECT
    EXTRACT(YEAR FROM d)::INT AS fiscal_year,
    EXTRACT(MONTH FROM d)::SMALLINT AS period_no,
    d::DATE AS period_start,
    (d + INTERVAL '1 month - 1 day')::DATE AS period_end
FROM generate_series(DATE '2024-01-01', DATE '2032-12-01', INTERVAL '1 month') AS g(d);

CREATE OR REPLACE FUNCTION finance.period_id_for_date(p_date DATE)
RETURNS BIGINT
LANGUAGE sql
STABLE
AS $$
    SELECT period_id
    FROM finance.fiscal_periods
    WHERE p_date BETWEEN period_start AND period_end
    LIMIT 1;
$$;

CREATE TABLE finance.currencies (
    currency_code CHAR(3) PRIMARY KEY,
    currency_name TEXT NOT NULL,
    symbol        TEXT
);

INSERT INTO finance.currencies (currency_code, currency_name, symbol) VALUES
('USD','US Dollar','$'),
('EUR','Euro','€'),
('GBP','British Pound','£'),
('AED','UAE Dirham','د.إ');

CREATE TABLE finance.exchange_rates (
    rate_id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    rate_date           DATE NOT NULL,
    from_currency       CHAR(3) NOT NULL REFERENCES finance.currencies(currency_code),
    to_currency         CHAR(3) NOT NULL REFERENCES finance.currencies(currency_code),
    exchange_rate       NUMERIC(18,8) NOT NULL CHECK (exchange_rate > 0),
    source              TEXT,
    UNIQUE (rate_date, from_currency, to_currency)
);

-- =============================================================================
-- 02. Chart of accounts and allocation rules
-- =============================================================================

CREATE TABLE finance.chart_of_accounts (
    account_id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    account_code        TEXT NOT NULL UNIQUE,
    account_name        TEXT NOT NULL,
    account_type        TEXT NOT NULL CHECK (account_type IN (
                            'Asset','Liability','Equity','Revenue','COGS','Expense'
                         )),
    normal_balance      TEXT NOT NULL CHECK (normal_balance IN ('Debit','Credit')),
    statement_line      TEXT NOT NULL,
    cash_flow_category  TEXT NOT NULL DEFAULT 'Unclassified'
                         CHECK (cash_flow_category IN (
                            'Operating','Investing','Financing','NonCash','Unclassified'
                         )),
    parent_account_id   BIGINT REFERENCES finance.chart_of_accounts(account_id),
    is_bank_account     BOOLEAN NOT NULL DEFAULT FALSE,
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_chart_of_accounts_updated_at
BEFORE UPDATE ON finance.chart_of_accounts
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

INSERT INTO finance.chart_of_accounts
(account_code, account_name, account_type, normal_balance, statement_line, cash_flow_category, is_bank_account)
VALUES
('1000','Cash on Hand','Asset','Debit','Cash and Cash Equivalents','Operating', TRUE),
('1010','Main Bank Account','Asset','Debit','Cash and Cash Equivalents','Operating', TRUE),
('1020','Savings Bank Account','Asset','Debit','Cash and Cash Equivalents','Operating', TRUE),
('1100','Accounts Receivable','Asset','Debit','Accounts Receivable','Operating', FALSE),
('1200','Inventory','Asset','Debit','Inventory','Operating', FALSE),
('1300','Prepaid Expenses','Asset','Debit','Prepaids and Other Current Assets','Operating', FALSE),
('1400','Input VAT / Recoverable Tax','Asset','Debit','Tax Receivable','Operating', FALSE),
('1500','Property, Plant and Equipment','Asset','Debit','Fixed Assets','Investing', FALSE),
('1509','Accumulated Depreciation','Asset','Credit','Accumulated Depreciation','NonCash', FALSE),

('2000','Accounts Payable','Liability','Credit','Accounts Payable','Operating', FALSE),
('2100','Credit Card Payable','Liability','Credit','Credit Cards and Short-term Payables','Operating', FALSE),
('2200','Output VAT / Sales Tax Payable','Liability','Credit','Tax Payable','Operating', FALSE),
('2210','Payroll Tax and Deductions Payable','Liability','Credit','Payroll Liabilities','Operating', FALSE),
('2300','Deferred Revenue','Liability','Credit','Deferred Revenue','Operating', FALSE),
('2500','Loans Payable','Liability','Credit','Debt','Financing', FALSE),

('3000','Share Capital','Equity','Credit','Share Capital','Financing', FALSE),
('3100','Retained Earnings','Equity','Credit','Retained Earnings','NonCash', FALSE),
('3200','Owner Drawings / Dividends','Equity','Debit','Distributions','Financing', FALSE),

('4000','Product Sales Revenue','Revenue','Credit','Revenue','Operating', FALSE),
('4100','Service Revenue','Revenue','Credit','Revenue','Operating', FALSE),
('4200','Other Income','Revenue','Credit','Other Income','Operating', FALSE),

('5000','Cost of Goods Sold','COGS','Debit','Cost of Goods Sold','Operating', FALSE),

('6000','Advertising and Marketing','Expense','Debit','Advertising and Marketing','Operating', FALSE),
('6010','Software and Subscriptions','Expense','Debit','Software and Subscriptions','Operating', FALSE),
('6020','Office Supplies','Expense','Debit','Office and Administrative','Operating', FALSE),
('6030','Rent Expense','Expense','Debit','Rent','Operating', FALSE),
('6040','Utilities Expense','Expense','Debit','Utilities','Operating', FALSE),
('6050','Travel and Entertainment','Expense','Debit','Travel and Entertainment','Operating', FALSE),
('6060','Professional Fees','Expense','Debit','Professional Fees','Operating', FALSE),
('6070','Bank Charges and Payment Fees','Expense','Debit','Bank Fees','Operating', FALSE),
('6100','Salaries and Wages','Expense','Debit','Payroll','Operating', FALSE),
('6110','Employer Payroll Taxes and Benefits','Expense','Debit','Payroll Taxes and Benefits','Operating', FALSE),
('6200','Bad Debt Expense','Expense','Debit','Bad Debt','Operating', FALSE),
('6500','Depreciation Expense','Expense','Debit','Depreciation','NonCash', FALSE),
('7000','Interest Expense','Expense','Debit','Interest','Financing', FALSE),
('8000','Income Tax Expense','Expense','Debit','Income Tax','Operating', FALSE),
('9999','Suspense / Needs Review','Expense','Debit','Unclassified / Needs Review','Unclassified', FALSE);

CREATE TABLE finance.bank_accounts (
    bank_account_id        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    bank_name              TEXT NOT NULL,
    account_name           TEXT NOT NULL,
    account_number_masked  TEXT,
    currency_code          CHAR(3) NOT NULL DEFAULT 'USD' REFERENCES finance.currencies(currency_code),
    gl_account_id          BIGINT NOT NULL REFERENCES finance.chart_of_accounts(account_id),
    is_active              BOOLEAN NOT NULL DEFAULT TRUE,
    created_at             TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at             TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_bank_accounts_updated_at
BEFORE UPDATE ON finance.bank_accounts
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

INSERT INTO finance.bank_accounts (bank_name, account_name, account_number_masked, currency_code, gl_account_id)
SELECT 'Default Bank', 'Main Operating Account', '****0000', 'USD', account_id
FROM finance.chart_of_accounts
WHERE account_code = '1010';

CREATE TABLE finance.tax_rates (
    tax_rate_id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tax_code         TEXT NOT NULL UNIQUE,
    tax_name         TEXT NOT NULL,
    rate_pct         NUMERIC(7,4) NOT NULL CHECK (rate_pct >= 0),
    tax_type         TEXT NOT NULL CHECK (tax_type IN ('SALES','PURCHASE','WITHHOLDING','PAYROLL','OTHER')),
    is_recoverable   BOOLEAN NOT NULL DEFAULT FALSE,
    is_active        BOOLEAN NOT NULL DEFAULT TRUE,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_tax_rates_updated_at
BEFORE UPDATE ON finance.tax_rates
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

INSERT INTO finance.tax_rates (tax_code, tax_name, rate_pct, tax_type, is_recoverable) VALUES
('NO_TAX','No Tax',0,'OTHER',FALSE),
('VAT_19_SALES','VAT 19% Sales',19,'SALES',FALSE),
('VAT_19_PURCHASE','VAT 19% Purchase',19,'PURCHASE',TRUE);

CREATE TABLE finance.allocation_rules (
    allocation_rule_id     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    rule_name              TEXT NOT NULL,
    rule_priority          INT NOT NULL DEFAULT 100,
    transaction_direction  TEXT NOT NULL DEFAULT 'ANY'
                            CHECK (transaction_direction IN ('INFLOW','OUTFLOW','ANY')),
    keyword_pattern        TEXT,
    counterparty_pattern   TEXT,
    min_abs_amount         NUMERIC(18,2),
    max_abs_amount         NUMERIC(18,2),
    default_department_id  BIGINT REFERENCES finance.departments(department_id),
    default_cost_center_id BIGINT REFERENCES finance.cost_centers(cost_center_id),
    default_project_id     BIGINT REFERENCES finance.projects(project_id),
    mapped_account_id      BIGINT NOT NULL REFERENCES finance.chart_of_accounts(account_id),
    cash_flow_category     TEXT NOT NULL DEFAULT 'Operating'
                            CHECK (cash_flow_category IN (
                                'Operating','Investing','Financing','NonCash','Unclassified'
                            )),
    tax_rate_id            BIGINT REFERENCES finance.tax_rates(tax_rate_id),
    confidence_score       NUMERIC(5,2) NOT NULL DEFAULT 80 CHECK (confidence_score BETWEEN 0 AND 100),
    requires_review        BOOLEAN NOT NULL DEFAULT FALSE,
    is_active              BOOLEAN NOT NULL DEFAULT TRUE,
    created_at             TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at             TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (max_abs_amount IS NULL OR min_abs_amount IS NULL OR max_abs_amount >= min_abs_amount)
);

CREATE TRIGGER trg_allocation_rules_updated_at
BEFORE UPDATE ON finance.allocation_rules
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

INSERT INTO finance.allocation_rules
(rule_name, rule_priority, transaction_direction, keyword_pattern, counterparty_pattern,
 default_department_id, mapped_account_id, cash_flow_category, confidence_score, requires_review)
SELECT 'Stripe / Card Sales', 10, 'INFLOW', 'stripe', NULL,
       (SELECT department_id FROM finance.departments WHERE department_code='SALES'),
       (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='4000'),
       'Operating', 95, FALSE
UNION ALL
SELECT 'POS / Cash Register Sales', 11, 'INFLOW', 'pos', NULL,
       (SELECT department_id FROM finance.departments WHERE department_code='SALES'),
       (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='4000'),
       'Operating', 90, FALSE
UNION ALL
SELECT 'Service Revenue', 12, 'INFLOW', 'service', NULL,
       (SELECT department_id FROM finance.departments WHERE department_code='SALES'),
       (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='4100'),
       'Operating', 85, FALSE
UNION ALL
SELECT 'Advertising Spend - Meta', 20, 'OUTFLOW', 'facebook', NULL,
       (SELECT department_id FROM finance.departments WHERE department_code='MKT'),
       (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='6000'),
       'Operating', 95, FALSE
UNION ALL
SELECT 'Advertising Spend - Google', 21, 'OUTFLOW', 'google ads', NULL,
       (SELECT department_id FROM finance.departments WHERE department_code='MKT'),
       (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='6000'),
       'Operating', 95, FALSE
UNION ALL
SELECT 'Software Subscriptions', 30, 'OUTFLOW', 'subscription', NULL,
       (SELECT department_id FROM finance.departments WHERE department_code='IT'),
       (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='6010'),
       'Operating', 85, FALSE
UNION ALL
SELECT 'Rent', 40, 'OUTFLOW', 'rent', NULL,
       (SELECT department_id FROM finance.departments WHERE department_code='ADMIN'),
       (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='6030'),
       'Operating', 90, FALSE
UNION ALL
SELECT 'Utilities', 41, 'OUTFLOW', 'utility', NULL,
       (SELECT department_id FROM finance.departments WHERE department_code='ADMIN'),
       (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='6040'),
       'Operating', 90, FALSE
UNION ALL
SELECT 'Payroll', 50, 'OUTFLOW', 'payroll', NULL,
       (SELECT department_id FROM finance.departments WHERE department_code='HR'),
       (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='6100'),
       'Operating', 90, FALSE
UNION ALL
SELECT 'Bank Fees', 60, 'OUTFLOW', 'bank fee', NULL,
       (SELECT department_id FROM finance.departments WHERE department_code='FIN'),
       (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='6070'),
       'Operating', 90, FALSE
UNION ALL
SELECT 'Inventory Purchase', 70, 'OUTFLOW', 'inventory', NULL,
       (SELECT department_id FROM finance.departments WHERE department_code='OPS'),
       (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='1200'),
       'Operating', 85, TRUE;

-- =============================================================================
-- 03. Counterparties, products, and operational master data
-- =============================================================================

CREATE TABLE finance.customers (
    customer_id        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    customer_code      TEXT UNIQUE,
    customer_name      TEXT NOT NULL,
    email              TEXT,
    phone              TEXT,
    billing_address    TEXT,
    tax_registration_no TEXT,
    payment_terms_days INT NOT NULL DEFAULT 30 CHECK (payment_terms_days >= 0),
    credit_limit       NUMERIC(18,2) DEFAULT 0,
    status             TEXT NOT NULL DEFAULT 'ACTIVE'
                       CHECK (status IN ('ACTIVE','ON_HOLD','INACTIVE')),
    created_at         TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_customers_updated_at
BEFORE UPDATE ON finance.customers
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

CREATE TABLE finance.suppliers (
    supplier_id        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    supplier_code      TEXT UNIQUE,
    supplier_name      TEXT NOT NULL,
    email              TEXT,
    phone              TEXT,
    billing_address    TEXT,
    tax_registration_no TEXT,
    payment_terms_days INT NOT NULL DEFAULT 30 CHECK (payment_terms_days >= 0),
    status             TEXT NOT NULL DEFAULT 'ACTIVE'
                       CHECK (status IN ('ACTIVE','ON_HOLD','INACTIVE')),
    created_at         TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_suppliers_updated_at
BEFORE UPDATE ON finance.suppliers
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

CREATE TABLE finance.employees (
    employee_id       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    employee_code     TEXT UNIQUE,
    full_name         TEXT NOT NULL,
    department_id     BIGINT REFERENCES finance.departments(department_id),
    job_title         TEXT,
    start_date        DATE,
    end_date          DATE,
    employment_status TEXT NOT NULL DEFAULT 'ACTIVE'
                      CHECK (employment_status IN ('ACTIVE','ON_LEAVE','TERMINATED')),
    created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_employees_updated_at
BEFORE UPDATE ON finance.employees
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

CREATE TABLE finance.products (
    product_id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sku                 TEXT NOT NULL UNIQUE,
    product_name        TEXT NOT NULL,
    product_category    TEXT,
    product_type        TEXT NOT NULL DEFAULT 'INVENTORY'
                        CHECK (product_type IN ('INVENTORY','SERVICE','NON_STOCK')),
    unit_of_measure     TEXT NOT NULL DEFAULT 'Unit',
    standard_cost       NUMERIC(18,4) NOT NULL DEFAULT 0 CHECK (standard_cost >= 0),
    list_price          NUMERIC(18,4) NOT NULL DEFAULT 0 CHECK (list_price >= 0),
    reorder_point       NUMERIC(18,4) NOT NULL DEFAULT 0,
    reorder_quantity    NUMERIC(18,4) NOT NULL DEFAULT 0,
    revenue_account_id  BIGINT REFERENCES finance.chart_of_accounts(account_id),
    cogs_account_id     BIGINT REFERENCES finance.chart_of_accounts(account_id),
    inventory_account_id BIGINT REFERENCES finance.chart_of_accounts(account_id),
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_products_updated_at
BEFORE UPDATE ON finance.products
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

CREATE TABLE finance.warehouses (
    warehouse_id    BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    warehouse_code  TEXT NOT NULL UNIQUE,
    warehouse_name  TEXT NOT NULL,
    location        TEXT,
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_warehouses_updated_at
BEFORE UPDATE ON finance.warehouses
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

INSERT INTO finance.warehouses (warehouse_code, warehouse_name, location)
VALUES ('MAIN', 'Main Warehouse', NULL);

-- =============================================================================
-- 04. Raw bank transaction input and automatic allocation
-- =============================================================================

CREATE TABLE finance.raw_bank_transactions (
    raw_transaction_id     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    bank_account_id        BIGINT NOT NULL REFERENCES finance.bank_accounts(bank_account_id),
    transaction_date       DATE NOT NULL,
    value_date             DATE,
    description            TEXT NOT NULL,
    counterparty_name      TEXT,
    reference_no           TEXT,
    amount                 NUMERIC(18,2) NOT NULL CHECK (amount <> 0),
    currency_code          CHAR(3) NOT NULL DEFAULT 'USD' REFERENCES finance.currencies(currency_code),
    source_file            TEXT,
    source_row_no          INT,
    external_transaction_id TEXT,
    manually_mapped_account_id BIGINT REFERENCES finance.chart_of_accounts(account_id),
    manually_mapped_department_id BIGINT REFERENCES finance.departments(department_id),
    manually_mapped_cost_center_id BIGINT REFERENCES finance.cost_centers(cost_center_id),
    manually_mapped_project_id BIGINT REFERENCES finance.projects(project_id),
    linked_source_type     TEXT CHECK (linked_source_type IS NULL OR linked_source_type IN (
                                'INVOICE_PAYMENT','BILL_PAYMENT','PAYROLL','LOAN_PAYMENT',
                                'MANUAL_JOURNAL','OTHER'
                             )),
    linked_source_id       BIGINT,
    is_posted_to_gl        BOOLEAN NOT NULL DEFAULT TRUE,
    review_status          TEXT NOT NULL DEFAULT 'UNREVIEWED'
                           CHECK (review_status IN ('UNREVIEWED','APPROVED','REJECTED','IGNORED')),
    notes                  TEXT,
    created_at             TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at             TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (bank_account_id, external_transaction_id)
);

CREATE TRIGGER trg_raw_bank_transactions_updated_at
BEFORE UPDATE ON finance.raw_bank_transactions
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

CREATE INDEX idx_raw_bank_transactions_date ON finance.raw_bank_transactions(transaction_date);
CREATE INDEX idx_raw_bank_transactions_amount ON finance.raw_bank_transactions(amount);
CREATE INDEX idx_raw_bank_transactions_review ON finance.raw_bank_transactions(review_status);

CREATE VIEW finance.v_bank_transaction_auto_allocation AS
SELECT
    r.raw_transaction_id,
    r.bank_account_id,
    b.gl_account_id AS bank_gl_account_id,
    r.transaction_date,
    finance.period_id_for_date(r.transaction_date) AS period_id,
    r.description,
    r.counterparty_name,
    r.reference_no,
    r.amount,
    CASE WHEN r.amount > 0 THEN 'INFLOW' ELSE 'OUTFLOW' END AS transaction_direction,
    COALESCE(r.manually_mapped_account_id, ar.mapped_account_id,
             (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='9999')) AS mapped_account_id,
    COALESCE(r.manually_mapped_department_id, ar.default_department_id) AS mapped_department_id,
    COALESCE(r.manually_mapped_cost_center_id, ar.default_cost_center_id) AS mapped_cost_center_id,
    COALESCE(r.manually_mapped_project_id, ar.default_project_id) AS mapped_project_id,
    COALESCE(ar.cash_flow_category, 'Unclassified') AS cash_flow_category,
    ar.allocation_rule_id,
    ar.rule_name AS allocation_rule_name,
    COALESCE(ar.confidence_score, 0) AS confidence_score,
    CASE
        WHEN r.manually_mapped_account_id IS NOT NULL THEN FALSE
        WHEN ar.allocation_rule_id IS NULL THEN TRUE
        ELSE ar.requires_review
    END AS needs_review,
    r.review_status,
    r.is_posted_to_gl
FROM finance.raw_bank_transactions r
JOIN finance.bank_accounts b
  ON b.bank_account_id = r.bank_account_id
LEFT JOIN LATERAL (
    SELECT arx.*
    FROM finance.allocation_rules arx
    WHERE arx.is_active = TRUE
      AND (
            arx.transaction_direction = 'ANY'
            OR (arx.transaction_direction = 'INFLOW' AND r.amount > 0)
            OR (arx.transaction_direction = 'OUTFLOW' AND r.amount < 0)
          )
      AND (arx.keyword_pattern IS NULL
           OR r.description ILIKE '%' || arx.keyword_pattern || '%')
      AND (arx.counterparty_pattern IS NULL
           OR COALESCE(r.counterparty_name,'') ILIKE '%' || arx.counterparty_pattern || '%')
      AND (arx.min_abs_amount IS NULL OR ABS(r.amount) >= arx.min_abs_amount)
      AND (arx.max_abs_amount IS NULL OR ABS(r.amount) <= arx.max_abs_amount)
    ORDER BY arx.rule_priority ASC, arx.confidence_score DESC, arx.allocation_rule_id ASC
    LIMIT 1
) ar ON TRUE;

-- =============================================================================
-- 05. Manual journal entries
-- =============================================================================

CREATE TABLE finance.journal_entries (
    journal_entry_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    journal_no       TEXT UNIQUE,
    entry_date       DATE NOT NULL,
    period_id        BIGINT REFERENCES finance.fiscal_periods(period_id),
    description      TEXT NOT NULL,
    source_module    TEXT NOT NULL DEFAULT 'MANUAL',
    status           TEXT NOT NULL DEFAULT 'DRAFT'
                     CHECK (status IN ('DRAFT','POSTED','VOID')),
    prepared_by      TEXT,
    reviewed_by      TEXT,
    approved_by      TEXT,
    posted_at        TIMESTAMPTZ,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_journal_entries_updated_at
BEFORE UPDATE ON finance.journal_entries
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

CREATE TABLE finance.journal_lines (
    journal_line_id   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    journal_entry_id  BIGINT NOT NULL REFERENCES finance.journal_entries(journal_entry_id) ON DELETE CASCADE,
    line_no           INT NOT NULL,
    account_id        BIGINT NOT NULL REFERENCES finance.chart_of_accounts(account_id),
    department_id     BIGINT REFERENCES finance.departments(department_id),
    cost_center_id    BIGINT REFERENCES finance.cost_centers(cost_center_id),
    project_id        BIGINT REFERENCES finance.projects(project_id),
    debit             NUMERIC(18,2) NOT NULL DEFAULT 0 CHECK (debit >= 0),
    credit            NUMERIC(18,2) NOT NULL DEFAULT 0 CHECK (credit >= 0),
    memo              TEXT,
    cash_flow_category TEXT NOT NULL DEFAULT 'Unclassified'
                       CHECK (cash_flow_category IN (
                            'Operating','Investing','Financing','NonCash','Unclassified'
                       )),
    UNIQUE (journal_entry_id, line_no),
    CHECK ((debit > 0 AND credit = 0) OR (credit > 0 AND debit = 0))
);

CREATE VIEW finance.v_journal_entry_balance_check AS
SELECT
    je.journal_entry_id,
    je.journal_no,
    je.entry_date,
    je.status,
    ROUND(SUM(jl.debit), 2) AS total_debit,
    ROUND(SUM(jl.credit), 2) AS total_credit,
    ROUND(SUM(jl.debit) - SUM(jl.credit), 2) AS difference,
    CASE WHEN ROUND(SUM(jl.debit) - SUM(jl.credit), 2) = 0 THEN TRUE ELSE FALSE END AS is_balanced
FROM finance.journal_entries je
JOIN finance.journal_lines jl ON jl.journal_entry_id = je.journal_entry_id
GROUP BY je.journal_entry_id, je.journal_no, je.entry_date, je.status;

-- =============================================================================
-- 06. Invoice module
-- =============================================================================

CREATE TABLE finance.invoice_templates (
    invoice_template_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    template_name       TEXT NOT NULL UNIQUE,
    logo_url            TEXT,
    payment_instructions TEXT,
    footer_note         TEXT,
    terms_and_conditions TEXT,
    style_config        JSONB NOT NULL DEFAULT '{}'::JSONB,
    is_default          BOOLEAN NOT NULL DEFAULT FALSE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_invoice_templates_updated_at
BEFORE UPDATE ON finance.invoice_templates
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

INSERT INTO finance.invoice_templates
(template_name, payment_instructions, footer_note, terms_and_conditions, style_config, is_default)
VALUES
('Default Invoice Template',
 'Please pay by bank transfer using the invoice number as reference.',
 'Thank you for your business.',
 'Payment is due according to the payment terms stated on the invoice.',
 '{"primary_color":"#1f4e79","font":"Arial","show_tax_summary":true}'::JSONB,
 TRUE);

CREATE TABLE finance.invoices (
    invoice_id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    invoice_no          TEXT NOT NULL UNIQUE,
    customer_id         BIGINT NOT NULL REFERENCES finance.customers(customer_id),
    invoice_template_id BIGINT REFERENCES finance.invoice_templates(invoice_template_id),
    invoice_date        DATE NOT NULL,
    due_date            DATE NOT NULL,
    department_id       BIGINT REFERENCES finance.departments(department_id),
    cost_center_id      BIGINT REFERENCES finance.cost_centers(cost_center_id),
    project_id          BIGINT REFERENCES finance.projects(project_id),
    currency_code       CHAR(3) NOT NULL DEFAULT 'USD' REFERENCES finance.currencies(currency_code),
    exchange_rate_to_base NUMERIC(18,8) NOT NULL DEFAULT 1 CHECK (exchange_rate_to_base > 0),
    status              TEXT NOT NULL DEFAULT 'DRAFT'
                        CHECK (status IN ('DRAFT','ISSUED','PARTIALLY_PAID','PAID','VOID','WRITTEN_OFF')),
    notes               TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (due_date >= invoice_date)
);

CREATE TRIGGER trg_invoices_updated_at
BEFORE UPDATE ON finance.invoices
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

CREATE INDEX idx_invoices_customer_date ON finance.invoices(customer_id, invoice_date);
CREATE INDEX idx_invoices_status ON finance.invoices(status);

CREATE TABLE finance.invoice_lines (
    invoice_line_id     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    invoice_id          BIGINT NOT NULL REFERENCES finance.invoices(invoice_id) ON DELETE CASCADE,
    line_no             INT NOT NULL,
    product_id          BIGINT REFERENCES finance.products(product_id),
    description         TEXT NOT NULL,
    quantity            NUMERIC(18,4) NOT NULL DEFAULT 1 CHECK (quantity > 0),
    unit_price          NUMERIC(18,4) NOT NULL CHECK (unit_price >= 0),
    discount_pct        NUMERIC(7,4) NOT NULL DEFAULT 0 CHECK (discount_pct BETWEEN 0 AND 100),
    tax_rate_id         BIGINT REFERENCES finance.tax_rates(tax_rate_id),
    tax_rate_pct        NUMERIC(7,4) NOT NULL DEFAULT 0 CHECK (tax_rate_pct >= 0),
    revenue_account_id  BIGINT REFERENCES finance.chart_of_accounts(account_id),
    department_id       BIGINT REFERENCES finance.departments(department_id),
    cost_center_id      BIGINT REFERENCES finance.cost_centers(cost_center_id),
    project_id          BIGINT REFERENCES finance.projects(project_id),
    line_net_amount     NUMERIC(18,2) GENERATED ALWAYS AS
                        (ROUND(quantity * unit_price * (1 - discount_pct / 100.0), 2)) STORED,
    tax_amount          NUMERIC(18,2) GENERATED ALWAYS AS
                        (ROUND(quantity * unit_price * (1 - discount_pct / 100.0) * tax_rate_pct / 100.0, 2)) STORED,
    line_total_amount   NUMERIC(18,2) GENERATED ALWAYS AS
                        (ROUND(quantity * unit_price * (1 - discount_pct / 100.0) * (1 + tax_rate_pct / 100.0), 2)) STORED,
    UNIQUE (invoice_id, line_no)
);

CREATE TABLE finance.invoice_payments (
    invoice_payment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    invoice_id         BIGINT NOT NULL REFERENCES finance.invoices(invoice_id) ON DELETE CASCADE,
    payment_date       DATE NOT NULL,
    bank_account_id    BIGINT NOT NULL REFERENCES finance.bank_accounts(bank_account_id),
    amount             NUMERIC(18,2) NOT NULL CHECK (amount > 0),
    reference_no       TEXT,
    notes              TEXT,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE VIEW finance.v_invoice_totals AS
WITH line_totals AS (
    SELECT
        invoice_id,
        SUM(line_net_amount) AS subtotal_amount,
        SUM(tax_amount) AS tax_amount,
        SUM(line_total_amount) AS total_amount
    FROM finance.invoice_lines
    GROUP BY invoice_id
),
payment_totals AS (
    SELECT
        invoice_id,
        SUM(amount) AS paid_amount
    FROM finance.invoice_payments
    GROUP BY invoice_id
)
SELECT
    i.invoice_id,
    i.invoice_no,
    i.customer_id,
    c.customer_name,
    i.invoice_date,
    i.due_date,
    i.status,
    i.currency_code,
    i.exchange_rate_to_base,
    COALESCE(lt.subtotal_amount, 0) AS subtotal_amount,
    COALESCE(lt.tax_amount, 0) AS tax_amount,
    COALESCE(lt.total_amount, 0) AS total_amount,
    COALESCE(pt.paid_amount, 0) AS paid_amount,
    COALESCE(lt.total_amount, 0) - COALESCE(pt.paid_amount, 0) AS outstanding_amount,
    CASE
        WHEN i.status IN ('VOID','WRITTEN_OFF') THEN 'CLOSED'
        WHEN COALESCE(lt.total_amount,0) - COALESCE(pt.paid_amount,0) <= 0 THEN 'PAID'
        WHEN CURRENT_DATE > i.due_date THEN 'OVERDUE'
        ELSE 'OPEN'
    END AS collection_status
FROM finance.invoices i
JOIN finance.customers c ON c.customer_id = i.customer_id
LEFT JOIN line_totals lt ON lt.invoice_id = i.invoice_id
LEFT JOIN payment_totals pt ON pt.invoice_id = i.invoice_id;

CREATE VIEW finance.v_invoice_print_data AS
SELECT
    i.invoice_id,
    i.invoice_no,
    i.invoice_date,
    i.due_date,
    c.customer_name,
    c.email AS customer_email,
    c.billing_address,
    c.tax_registration_no AS customer_tax_no,
    t.template_name,
    t.logo_url,
    t.payment_instructions,
    t.footer_note,
    t.terms_and_conditions,
    t.style_config,
    it.subtotal_amount,
    it.tax_amount,
    it.total_amount,
    it.paid_amount,
    it.outstanding_amount,
    it.collection_status
FROM finance.invoices i
JOIN finance.customers c ON c.customer_id = i.customer_id
LEFT JOIN finance.invoice_templates t ON t.invoice_template_id = i.invoice_template_id
JOIN finance.v_invoice_totals it ON it.invoice_id = i.invoice_id;

-- =============================================================================
-- 07. Bills / expenses / procurement
-- =============================================================================

CREATE TABLE finance.bills (
    bill_id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    bill_no             TEXT NOT NULL UNIQUE,
    supplier_id         BIGINT NOT NULL REFERENCES finance.suppliers(supplier_id),
    bill_date           DATE NOT NULL,
    due_date            DATE NOT NULL,
    department_id       BIGINT REFERENCES finance.departments(department_id),
    cost_center_id      BIGINT REFERENCES finance.cost_centers(cost_center_id),
    project_id          BIGINT REFERENCES finance.projects(project_id),
    currency_code       CHAR(3) NOT NULL DEFAULT 'USD' REFERENCES finance.currencies(currency_code),
    exchange_rate_to_base NUMERIC(18,8) NOT NULL DEFAULT 1 CHECK (exchange_rate_to_base > 0),
    status              TEXT NOT NULL DEFAULT 'DRAFT'
                        CHECK (status IN ('DRAFT','RECEIVED','APPROVED','PARTIALLY_PAID','PAID','VOID')),
    notes               TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (due_date >= bill_date)
);

CREATE TRIGGER trg_bills_updated_at
BEFORE UPDATE ON finance.bills
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

CREATE INDEX idx_bills_supplier_date ON finance.bills(supplier_id, bill_date);
CREATE INDEX idx_bills_status ON finance.bills(status);

CREATE TABLE finance.bill_lines (
    bill_line_id        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    bill_id             BIGINT NOT NULL REFERENCES finance.bills(bill_id) ON DELETE CASCADE,
    line_no             INT NOT NULL,
    product_id          BIGINT REFERENCES finance.products(product_id),
    description         TEXT NOT NULL,
    quantity            NUMERIC(18,4) NOT NULL DEFAULT 1 CHECK (quantity > 0),
    unit_cost           NUMERIC(18,4) NOT NULL CHECK (unit_cost >= 0),
    discount_pct        NUMERIC(7,4) NOT NULL DEFAULT 0 CHECK (discount_pct BETWEEN 0 AND 100),
    tax_rate_id         BIGINT REFERENCES finance.tax_rates(tax_rate_id),
    tax_rate_pct        NUMERIC(7,4) NOT NULL DEFAULT 0 CHECK (tax_rate_pct >= 0),
    expense_account_id  BIGINT REFERENCES finance.chart_of_accounts(account_id),
    department_id       BIGINT REFERENCES finance.departments(department_id),
    cost_center_id      BIGINT REFERENCES finance.cost_centers(cost_center_id),
    project_id          BIGINT REFERENCES finance.projects(project_id),
    line_net_amount     NUMERIC(18,2) GENERATED ALWAYS AS
                        (ROUND(quantity * unit_cost * (1 - discount_pct / 100.0), 2)) STORED,
    tax_amount          NUMERIC(18,2) GENERATED ALWAYS AS
                        (ROUND(quantity * unit_cost * (1 - discount_pct / 100.0) * tax_rate_pct / 100.0, 2)) STORED,
    line_total_amount   NUMERIC(18,2) GENERATED ALWAYS AS
                        (ROUND(quantity * unit_cost * (1 - discount_pct / 100.0) * (1 + tax_rate_pct / 100.0), 2)) STORED,
    UNIQUE (bill_id, line_no)
);

CREATE TABLE finance.bill_payments (
    bill_payment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    bill_id         BIGINT NOT NULL REFERENCES finance.bills(bill_id) ON DELETE CASCADE,
    payment_date    DATE NOT NULL,
    bank_account_id BIGINT NOT NULL REFERENCES finance.bank_accounts(bank_account_id),
    amount          NUMERIC(18,2) NOT NULL CHECK (amount > 0),
    reference_no    TEXT,
    notes           TEXT,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE VIEW finance.v_bill_totals AS
WITH line_totals AS (
    SELECT
        bill_id,
        SUM(line_net_amount) AS subtotal_amount,
        SUM(tax_amount) AS tax_amount,
        SUM(line_total_amount) AS total_amount
    FROM finance.bill_lines
    GROUP BY bill_id
),
payment_totals AS (
    SELECT
        bill_id,
        SUM(amount) AS paid_amount
    FROM finance.bill_payments
    GROUP BY bill_id
)
SELECT
    b.bill_id,
    b.bill_no,
    b.supplier_id,
    s.supplier_name,
    b.bill_date,
    b.due_date,
    b.status,
    b.currency_code,
    b.exchange_rate_to_base,
    COALESCE(lt.subtotal_amount, 0) AS subtotal_amount,
    COALESCE(lt.tax_amount, 0) AS tax_amount,
    COALESCE(lt.total_amount, 0) AS total_amount,
    COALESCE(pt.paid_amount, 0) AS paid_amount,
    COALESCE(lt.total_amount, 0) - COALESCE(pt.paid_amount, 0) AS outstanding_amount,
    CASE
        WHEN b.status = 'VOID' THEN 'CLOSED'
        WHEN COALESCE(lt.total_amount,0) - COALESCE(pt.paid_amount,0) <= 0 THEN 'PAID'
        WHEN CURRENT_DATE > b.due_date THEN 'OVERDUE'
        ELSE 'OPEN'
    END AS payable_status
FROM finance.bills b
JOIN finance.suppliers s ON s.supplier_id = b.supplier_id
LEFT JOIN line_totals lt ON lt.bill_id = b.bill_id
LEFT JOIN payment_totals pt ON pt.bill_id = b.bill_id;

-- =============================================================================
-- 08. Inventory
-- =============================================================================

CREATE TABLE finance.inventory_transactions (
    inventory_transaction_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    transaction_date         DATE NOT NULL,
    warehouse_id             BIGINT NOT NULL REFERENCES finance.warehouses(warehouse_id),
    product_id               BIGINT NOT NULL REFERENCES finance.products(product_id),
    transaction_type         TEXT NOT NULL CHECK (transaction_type IN (
                                'OPENING','PURCHASE_RECEIPT','SALE_ISSUE',
                                'TRANSFER_IN','TRANSFER_OUT','ADJUSTMENT_IN',
                                'ADJUSTMENT_OUT','WRITE_OFF'
                             )),
    quantity                 NUMERIC(18,4) NOT NULL CHECK (quantity <> 0),
    unit_cost                NUMERIC(18,4) NOT NULL DEFAULT 0 CHECK (unit_cost >= 0),
    reference_type           TEXT,
    reference_id             BIGINT,
    notes                    TEXT,
    created_at               TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_inventory_product_date ON finance.inventory_transactions(product_id, transaction_date);
CREATE INDEX idx_inventory_warehouse_product ON finance.inventory_transactions(warehouse_id, product_id);

CREATE VIEW finance.v_inventory_on_hand AS
SELECT
    w.warehouse_id,
    w.warehouse_code,
    w.warehouse_name,
    p.product_id,
    p.sku,
    p.product_name,
    p.product_category,
    SUM(it.quantity) AS quantity_on_hand,
    SUM(it.quantity * it.unit_cost) AS inventory_value_at_transaction_cost,
    CASE
        WHEN SUM(it.quantity) = 0 THEN 0
        ELSE ROUND(SUM(it.quantity * it.unit_cost) / NULLIF(SUM(it.quantity), 0), 4)
    END AS average_unit_cost,
    p.reorder_point,
    p.reorder_quantity,
    CASE
        WHEN SUM(it.quantity) <= p.reorder_point THEN TRUE ELSE FALSE
    END AS needs_reorder
FROM finance.inventory_transactions it
JOIN finance.products p ON p.product_id = it.product_id
JOIN finance.warehouses w ON w.warehouse_id = it.warehouse_id
GROUP BY w.warehouse_id, w.warehouse_code, w.warehouse_name, p.product_id, p.sku,
         p.product_name, p.product_category, p.reorder_point, p.reorder_quantity;

CREATE VIEW finance.v_inventory_reorder_alerts AS
SELECT *
FROM finance.v_inventory_on_hand
WHERE needs_reorder = TRUE;

-- =============================================================================
-- 09. Payroll
-- =============================================================================

CREATE TABLE finance.payroll_runs (
    payroll_run_id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    payroll_period_start DATE NOT NULL,
    payroll_period_end   DATE NOT NULL,
    payment_date         DATE NOT NULL,
    payment_bank_account_id BIGINT REFERENCES finance.bank_accounts(bank_account_id),
    status               TEXT NOT NULL DEFAULT 'DRAFT'
                         CHECK (status IN ('DRAFT','APPROVED','POSTED','PAID','VOID')),
    notes                TEXT,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (payroll_period_end >= payroll_period_start)
);

CREATE TRIGGER trg_payroll_runs_updated_at
BEFORE UPDATE ON finance.payroll_runs
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

CREATE TABLE finance.payroll_lines (
    payroll_line_id       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    payroll_run_id        BIGINT NOT NULL REFERENCES finance.payroll_runs(payroll_run_id) ON DELETE CASCADE,
    employee_id           BIGINT NOT NULL REFERENCES finance.employees(employee_id),
    department_id         BIGINT REFERENCES finance.departments(department_id),
    gross_pay             NUMERIC(18,2) NOT NULL DEFAULT 0 CHECK (gross_pay >= 0),
    employer_tax_benefits NUMERIC(18,2) NOT NULL DEFAULT 0 CHECK (employer_tax_benefits >= 0),
    employee_tax_withheld NUMERIC(18,2) NOT NULL DEFAULT 0 CHECK (employee_tax_withheld >= 0),
    other_deductions      NUMERIC(18,2) NOT NULL DEFAULT 0 CHECK (other_deductions >= 0),
    net_pay               NUMERIC(18,2) GENERATED ALWAYS AS
                          (ROUND(gross_pay - employee_tax_withheld - other_deductions, 2)) STORED,
    notes                 TEXT
);

-- =============================================================================
-- 10. Fixed assets and depreciation
-- =============================================================================

CREATE TABLE finance.fixed_assets (
    fixed_asset_id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    asset_code          TEXT NOT NULL UNIQUE,
    asset_name          TEXT NOT NULL,
    asset_category      TEXT,
    purchase_date       DATE NOT NULL,
    in_service_date     DATE NOT NULL,
    cost_amount         NUMERIC(18,2) NOT NULL CHECK (cost_amount >= 0),
    salvage_value       NUMERIC(18,2) NOT NULL DEFAULT 0 CHECK (salvage_value >= 0),
    useful_life_months  INT NOT NULL CHECK (useful_life_months > 0),
    asset_account_id    BIGINT REFERENCES finance.chart_of_accounts(account_id),
    accumulated_depreciation_account_id BIGINT REFERENCES finance.chart_of_accounts(account_id),
    depreciation_expense_account_id BIGINT REFERENCES finance.chart_of_accounts(account_id),
    department_id       BIGINT REFERENCES finance.departments(department_id),
    cost_center_id      BIGINT REFERENCES finance.cost_centers(cost_center_id),
    disposal_date       DATE,
    disposal_amount     NUMERIC(18,2),
    status              TEXT NOT NULL DEFAULT 'ACTIVE'
                        CHECK (status IN ('ACTIVE','DISPOSED','FULLY_DEPRECIATED')),
    monthly_dep_amount  NUMERIC(18,2) GENERATED ALWAYS AS
                        (ROUND((cost_amount - salvage_value) / useful_life_months, 2)) STORED,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (in_service_date >= purchase_date),
    CHECK (salvage_value <= cost_amount)
);

CREATE TRIGGER trg_fixed_assets_updated_at
BEFORE UPDATE ON finance.fixed_assets
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

CREATE VIEW finance.v_fixed_asset_depreciation_schedule AS
SELECT
    fa.fixed_asset_id,
    fa.asset_code,
    fa.asset_name,
    gs.depreciation_month::DATE AS depreciation_month,
    finance.period_id_for_date(gs.depreciation_month::DATE) AS period_id,
    fa.department_id,
    fa.cost_center_id,
    COALESCE(fa.depreciation_expense_account_id,
             (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='6500')) AS depreciation_expense_account_id,
    COALESCE(fa.accumulated_depreciation_account_id,
             (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='1509')) AS accumulated_depreciation_account_id,
    fa.monthly_dep_amount AS depreciation_amount
FROM finance.fixed_assets fa
CROSS JOIN LATERAL generate_series(
    DATE_TRUNC('month', fa.in_service_date)::DATE,
    DATE_TRUNC(
        'month',
        LEAST(
            COALESCE(fa.disposal_date, CURRENT_DATE),
            (fa.in_service_date + ((fa.useful_life_months - 1)::TEXT || ' months')::INTERVAL)::DATE
        )
    )::DATE,
    INTERVAL '1 month'
) AS gs(depreciation_month)
WHERE fa.status IN ('ACTIVE','DISPOSED','FULLY_DEPRECIATED');

-- =============================================================================
-- 11. Debt
-- =============================================================================

CREATE TABLE finance.loans (
    loan_id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    loan_name           TEXT NOT NULL,
    lender_name         TEXT NOT NULL,
    start_date          DATE NOT NULL,
    maturity_date       DATE,
    original_principal  NUMERIC(18,2) NOT NULL CHECK (original_principal >= 0),
    interest_rate_annual_pct NUMERIC(9,5) NOT NULL DEFAULT 0 CHECK (interest_rate_annual_pct >= 0),
    liability_account_id BIGINT REFERENCES finance.chart_of_accounts(account_id),
    bank_account_id      BIGINT REFERENCES finance.bank_accounts(bank_account_id),
    status              TEXT NOT NULL DEFAULT 'ACTIVE'
                        CHECK (status IN ('ACTIVE','CLOSED','DEFAULTED')),
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_loans_updated_at
BEFORE UPDATE ON finance.loans
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

CREATE TABLE finance.loan_payments (
    loan_payment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    loan_id         BIGINT NOT NULL REFERENCES finance.loans(loan_id) ON DELETE CASCADE,
    payment_date    DATE NOT NULL,
    bank_account_id BIGINT NOT NULL REFERENCES finance.bank_accounts(bank_account_id),
    principal_paid  NUMERIC(18,2) NOT NULL DEFAULT 0 CHECK (principal_paid >= 0),
    interest_paid   NUMERIC(18,2) NOT NULL DEFAULT 0 CHECK (interest_paid >= 0),
    fees_paid       NUMERIC(18,2) NOT NULL DEFAULT 0 CHECK (fees_paid >= 0),
    reference_no    TEXT,
    notes           TEXT,
    total_paid      NUMERIC(18,2) GENERATED ALWAYS AS
                    (ROUND(principal_paid + interest_paid + fees_paid, 2)) STORED,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (principal_paid + interest_paid + fees_paid > 0)
);

CREATE VIEW finance.v_loan_balances AS
SELECT
    l.loan_id,
    l.loan_name,
    l.lender_name,
    l.original_principal,
    COALESCE(SUM(lp.principal_paid), 0) AS principal_paid_to_date,
    l.original_principal - COALESCE(SUM(lp.principal_paid), 0) AS principal_outstanding,
    COALESCE(SUM(lp.interest_paid), 0) AS interest_paid_to_date,
    l.status
FROM finance.loans l
LEFT JOIN finance.loan_payments lp ON lp.loan_id = l.loan_id
GROUP BY l.loan_id, l.loan_name, l.lender_name, l.original_principal, l.status;

-- =============================================================================
-- 12. Tax, budget, forecast, approvals, and close checklist
-- =============================================================================

CREATE TABLE finance.tax_filings (
    tax_filing_id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tax_type           TEXT NOT NULL,
    filing_period_start DATE NOT NULL,
    filing_period_end   DATE NOT NULL,
    due_date            DATE NOT NULL,
    filed_date          DATE,
    tax_payable_amount  NUMERIC(18,2) NOT NULL DEFAULT 0,
    tax_paid_amount     NUMERIC(18,2) NOT NULL DEFAULT 0,
    status              TEXT NOT NULL DEFAULT 'OPEN'
                        CHECK (status IN ('OPEN','FILED','PAID','OVERDUE','CLOSED')),
    notes               TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (filing_period_end >= filing_period_start)
);

CREATE TRIGGER trg_tax_filings_updated_at
BEFORE UPDATE ON finance.tax_filings
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

CREATE TABLE finance.budget_lines (
    budget_line_id  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    scenario_name   TEXT NOT NULL DEFAULT 'Budget',
    fiscal_year     INT NOT NULL,
    period_no       SMALLINT NOT NULL CHECK (period_no BETWEEN 1 AND 12),
    account_id      BIGINT NOT NULL REFERENCES finance.chart_of_accounts(account_id),
    department_id   BIGINT REFERENCES finance.departments(department_id),
    cost_center_id  BIGINT REFERENCES finance.cost_centers(cost_center_id),
    project_id      BIGINT REFERENCES finance.projects(project_id),
    amount          NUMERIC(18,2) NOT NULL,
    notes           TEXT,
    UNIQUE (scenario_name, fiscal_year, period_no, account_id, department_id, cost_center_id, project_id)
);

CREATE TABLE finance.forecast_scenarios (
    forecast_scenario_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    scenario_name        TEXT NOT NULL UNIQUE,
    scenario_description TEXT,
    forecast_months      INT NOT NULL DEFAULT 24 CHECK (forecast_months BETWEEN 1 AND 120),
    monthly_revenue_growth_pct NUMERIC(9,5) NOT NULL DEFAULT 0,
    gross_margin_pct     NUMERIC(9,5) NOT NULL DEFAULT 50 CHECK (gross_margin_pct BETWEEN -100 AND 100),
    monthly_opex_growth_pct NUMERIC(9,5) NOT NULL DEFAULT 0,
    monthly_capex_amount NUMERIC(18,2) NOT NULL DEFAULT 0,
    monthly_debt_payment NUMERIC(18,2) NOT NULL DEFAULT 0,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_forecast_scenarios_updated_at
BEFORE UPDATE ON finance.forecast_scenarios
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

INSERT INTO finance.forecast_scenarios
(scenario_name, scenario_description, forecast_months, monthly_revenue_growth_pct, gross_margin_pct, monthly_opex_growth_pct, monthly_capex_amount, monthly_debt_payment)
VALUES
('Base Case', 'Default 24-month forecast scenario', 24, 2.00000, 55.00000, 1.00000, 0, 0),
('Conservative', 'Lower growth and tighter margin scenario', 24, 0.50000, 45.00000, 0.50000, 0, 0),
('Growth Case', 'Accelerated growth scenario', 24, 5.00000, 60.00000, 2.00000, 0, 0);

CREATE TABLE finance.approval_policies (
    approval_policy_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    policy_name        TEXT NOT NULL UNIQUE,
    document_type      TEXT NOT NULL CHECK (document_type IN (
                            'BILL','EXPENSE','INVOICE','JOURNAL','PAYROLL','PURCHASE_ORDER','OTHER'
                         )),
    min_amount         NUMERIC(18,2) NOT NULL DEFAULT 0,
    max_amount         NUMERIC(18,2),
    department_id      BIGINT REFERENCES finance.departments(department_id),
    required_approver_role TEXT NOT NULL,
    approval_sla_hours INT NOT NULL DEFAULT 24 CHECK (approval_sla_hours > 0),
    is_active          BOOLEAN NOT NULL DEFAULT TRUE,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (max_amount IS NULL OR max_amount >= min_amount)
);

CREATE TRIGGER trg_approval_policies_updated_at
BEFORE UPDATE ON finance.approval_policies
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

INSERT INTO finance.approval_policies
(policy_name, document_type, min_amount, max_amount, department_id, required_approver_role, approval_sla_hours)
VALUES
('Department Manager Approval - Bills <= 5K', 'BILL', 0, 5000, NULL, 'Department Manager', 24),
('Finance Head Approval - Bills 5K to 25K', 'BILL', 5000.01, 25000, NULL, 'Head of Finance', 24),
('CEO Approval - Bills > 25K', 'BILL', 25000.01, NULL, NULL, 'CEO', 48),
('Finance Review - Journal Entries', 'JOURNAL', 0, NULL, NULL, 'Finance Controller', 24),
('HR and Finance Approval - Payroll', 'PAYROLL', 0, NULL, NULL, 'HR + Finance', 24);

CREATE TABLE finance.approval_requests (
    approval_request_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    document_type       TEXT NOT NULL,
    document_id         BIGINT NOT NULL,
    requested_by        TEXT,
    requested_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    current_approver_role TEXT,
    status              TEXT NOT NULL DEFAULT 'PENDING'
                        CHECK (status IN ('PENDING','APPROVED','REJECTED','CANCELLED')),
    approved_by         TEXT,
    approved_at         TIMESTAMPTZ,
    rejection_reason    TEXT,
    sla_due_at          TIMESTAMPTZ,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_approval_requests_updated_at
BEFORE UPDATE ON finance.approval_requests
FOR EACH ROW EXECUTE FUNCTION finance.set_updated_at();

CREATE TABLE finance.monthly_close_tasks (
    monthly_close_task_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    task_order            INT NOT NULL,
    task_name             TEXT NOT NULL,
    task_description      TEXT,
    owner_role            TEXT NOT NULL,
    sla_business_days     INT NOT NULL DEFAULT 1 CHECK (sla_business_days > 0),
    evidence_required     TEXT,
    is_active             BOOLEAN NOT NULL DEFAULT TRUE
);

INSERT INTO finance.monthly_close_tasks
(task_order, task_name, task_description, owner_role, sla_business_days, evidence_required)
VALUES
(10,'Import bank transactions','Load all bank feeds and payment processor activity for the period.','Accountant',1,'Bank import log'),
(20,'Review auto allocations','Approve or correct transactions flagged as low confidence or needs review.','Accountant',1,'Allocation exception report'),
(30,'Post invoices and revenue','Confirm all issued invoices and revenue cut-off.','AR Accountant',1,'Invoice aging and revenue listing'),
(40,'Post bills and expenses','Confirm supplier bills, accruals, and department coding.','AP Accountant',2,'AP aging and expense listing'),
(50,'Inventory reconciliation','Reconcile inventory quantities and valuation to warehouse records.','Operations + Finance',2,'Inventory valuation report'),
(60,'Payroll reconciliation','Confirm payroll, taxes, deductions, and payments.','HR + Finance',1,'Payroll summary'),
(70,'Fixed asset depreciation','Post monthly depreciation and asset changes.','Accountant',1,'Depreciation schedule'),
(80,'Debt reconciliation','Reconcile loan balances, principal, interest, and covenant notes.','Finance Manager',1,'Debt roll-forward'),
(90,'Tax review','Validate VAT/sales tax and income tax accruals.','Tax/Finance Manager',2,'Tax reconciliation'),
(100,'Financial statement review','Review IS, BS, CF, KPIs, and dashboard.','Head of Finance',2,'Signed management accounts'),
(110,'Executive approval','Final review and management sign-off.','CEO/CFO',2,'Approval record');

-- =============================================================================
-- 13. General ledger view: automatic double-entry engine
-- =============================================================================

CREATE VIEW finance.v_general_ledger AS

-- Manual journals
SELECT
    'MANUAL_JOURNAL'::TEXT AS source_module,
    je.journal_entry_id AS source_id,
    jl.journal_line_id AS source_line_id,
    je.entry_date,
    COALESCE(je.period_id, finance.period_id_for_date(je.entry_date)) AS period_id,
    jl.department_id,
    jl.cost_center_id,
    jl.project_id,
    jl.account_id,
    jl.debit,
    jl.credit,
    jl.memo,
    jl.cash_flow_category,
    je.created_at
FROM finance.journal_entries je
JOIN finance.journal_lines jl ON jl.journal_entry_id = je.journal_entry_id
WHERE je.status = 'POSTED'

UNION ALL

-- Auto-allocated bank transaction: bank/cash side
SELECT
    'BANK_AUTO'::TEXT AS source_module,
    a.raw_transaction_id AS source_id,
    a.raw_transaction_id * 10 + 1 AS source_line_id,
    a.transaction_date AS entry_date,
    a.period_id,
    a.mapped_department_id AS department_id,
    a.mapped_cost_center_id AS cost_center_id,
    a.mapped_project_id AS project_id,
    a.bank_gl_account_id AS account_id,
    CASE WHEN a.amount > 0 THEN ABS(a.amount) ELSE 0 END AS debit,
    CASE WHEN a.amount < 0 THEN ABS(a.amount) ELSE 0 END AS credit,
    'Bank side: ' || a.description AS memo,
    a.cash_flow_category,
    NOW() AS created_at
FROM finance.v_bank_transaction_auto_allocation a
WHERE a.is_posted_to_gl = TRUE
  AND a.review_status <> 'IGNORED'

UNION ALL

-- Auto-allocated bank transaction: revenue/expense/other side
SELECT
    'BANK_AUTO'::TEXT AS source_module,
    a.raw_transaction_id AS source_id,
    a.raw_transaction_id * 10 + 2 AS source_line_id,
    a.transaction_date AS entry_date,
    a.period_id,
    a.mapped_department_id AS department_id,
    a.mapped_cost_center_id AS cost_center_id,
    a.mapped_project_id AS project_id,
    a.mapped_account_id AS account_id,
    CASE WHEN a.amount < 0 THEN ABS(a.amount) ELSE 0 END AS debit,
    CASE WHEN a.amount > 0 THEN ABS(a.amount) ELSE 0 END AS credit,
    'Allocated side: ' || COALESCE(a.allocation_rule_name, 'Needs Review') || ' - ' || a.description AS memo,
    a.cash_flow_category,
    NOW() AS created_at
FROM finance.v_bank_transaction_auto_allocation a
WHERE a.is_posted_to_gl = TRUE
  AND a.review_status <> 'IGNORED'

UNION ALL

-- Invoice AR debit
SELECT
    'INVOICE'::TEXT AS source_module,
    i.invoice_id AS source_id,
    i.invoice_id * 100 + 1 AS source_line_id,
    i.invoice_date AS entry_date,
    finance.period_id_for_date(i.invoice_date) AS period_id,
    i.department_id,
    i.cost_center_id,
    i.project_id,
    (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='1100') AS account_id,
    vt.total_amount AS debit,
    0::NUMERIC(18,2) AS credit,
    'Invoice AR: ' || i.invoice_no AS memo,
    'Operating'::TEXT AS cash_flow_category,
    i.created_at
FROM finance.invoices i
JOIN finance.v_invoice_totals vt ON vt.invoice_id = i.invoice_id
WHERE i.status IN ('ISSUED','PARTIALLY_PAID','PAID','WRITTEN_OFF')

UNION ALL

-- Invoice revenue credits
SELECT
    'INVOICE'::TEXT AS source_module,
    i.invoice_id AS source_id,
    il.invoice_line_id AS source_line_id,
    i.invoice_date AS entry_date,
    finance.period_id_for_date(i.invoice_date) AS period_id,
    COALESCE(il.department_id, i.department_id) AS department_id,
    COALESCE(il.cost_center_id, i.cost_center_id) AS cost_center_id,
    COALESCE(il.project_id, i.project_id) AS project_id,
    COALESCE(il.revenue_account_id, p.revenue_account_id,
             (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='4000')) AS account_id,
    0::NUMERIC(18,2) AS debit,
    il.line_net_amount AS credit,
    'Invoice revenue: ' || i.invoice_no || ' - ' || il.description AS memo,
    'Operating'::TEXT AS cash_flow_category,
    i.created_at
FROM finance.invoices i
JOIN finance.invoice_lines il ON il.invoice_id = i.invoice_id
LEFT JOIN finance.products p ON p.product_id = il.product_id
WHERE i.status IN ('ISSUED','PARTIALLY_PAID','PAID','WRITTEN_OFF')

UNION ALL

-- Invoice output tax credits
SELECT
    'INVOICE_TAX'::TEXT AS source_module,
    i.invoice_id AS source_id,
    il.invoice_line_id AS source_line_id,
    i.invoice_date AS entry_date,
    finance.period_id_for_date(i.invoice_date) AS period_id,
    COALESCE(il.department_id, i.department_id) AS department_id,
    COALESCE(il.cost_center_id, i.cost_center_id) AS cost_center_id,
    COALESCE(il.project_id, i.project_id) AS project_id,
    (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='2200') AS account_id,
    0::NUMERIC(18,2) AS debit,
    il.tax_amount AS credit,
    'Invoice output tax: ' || i.invoice_no AS memo,
    'Operating'::TEXT AS cash_flow_category,
    i.created_at
FROM finance.invoices i
JOIN finance.invoice_lines il ON il.invoice_id = i.invoice_id
WHERE i.status IN ('ISSUED','PARTIALLY_PAID','PAID','WRITTEN_OFF')
  AND il.tax_amount <> 0

UNION ALL

-- Customer payment: debit bank
SELECT
    'INVOICE_PAYMENT'::TEXT AS source_module,
    ip.invoice_payment_id AS source_id,
    ip.invoice_payment_id * 10 + 1 AS source_line_id,
    ip.payment_date AS entry_date,
    finance.period_id_for_date(ip.payment_date) AS period_id,
    i.department_id,
    i.cost_center_id,
    i.project_id,
    ba.gl_account_id AS account_id,
    ip.amount AS debit,
    0::NUMERIC(18,2) AS credit,
    'Customer payment received for invoice ' || i.invoice_no AS memo,
    'Operating'::TEXT AS cash_flow_category,
    ip.created_at
FROM finance.invoice_payments ip
JOIN finance.invoices i ON i.invoice_id = ip.invoice_id
JOIN finance.bank_accounts ba ON ba.bank_account_id = ip.bank_account_id

UNION ALL

-- Customer payment: credit AR
SELECT
    'INVOICE_PAYMENT'::TEXT AS source_module,
    ip.invoice_payment_id AS source_id,
    ip.invoice_payment_id * 10 + 2 AS source_line_id,
    ip.payment_date AS entry_date,
    finance.period_id_for_date(ip.payment_date) AS period_id,
    i.department_id,
    i.cost_center_id,
    i.project_id,
    (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='1100') AS account_id,
    0::NUMERIC(18,2) AS debit,
    ip.amount AS credit,
    'Customer payment applied to AR for invoice ' || i.invoice_no AS memo,
    'Operating'::TEXT AS cash_flow_category,
    ip.created_at
FROM finance.invoice_payments ip
JOIN finance.invoices i ON i.invoice_id = ip.invoice_id

UNION ALL

-- Bill AP credit
SELECT
    'BILL'::TEXT AS source_module,
    b.bill_id AS source_id,
    b.bill_id * 100 + 1 AS source_line_id,
    b.bill_date AS entry_date,
    finance.period_id_for_date(b.bill_date) AS period_id,
    b.department_id,
    b.cost_center_id,
    b.project_id,
    (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='2000') AS account_id,
    0::NUMERIC(18,2) AS debit,
    vt.total_amount AS credit,
    'Bill AP: ' || b.bill_no AS memo,
    'Operating'::TEXT AS cash_flow_category,
    b.created_at
FROM finance.bills b
JOIN finance.v_bill_totals vt ON vt.bill_id = b.bill_id
WHERE b.status IN ('RECEIVED','APPROVED','PARTIALLY_PAID','PAID')

UNION ALL

-- Bill expense / asset debit
SELECT
    'BILL'::TEXT AS source_module,
    b.bill_id AS source_id,
    bl.bill_line_id AS source_line_id,
    b.bill_date AS entry_date,
    finance.period_id_for_date(b.bill_date) AS period_id,
    COALESCE(bl.department_id, b.department_id) AS department_id,
    COALESCE(bl.cost_center_id, b.cost_center_id) AS cost_center_id,
    COALESCE(bl.project_id, b.project_id) AS project_id,
    COALESCE(bl.expense_account_id, p.inventory_account_id,
             (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='9999')) AS account_id,
    bl.line_net_amount AS debit,
    0::NUMERIC(18,2) AS credit,
    'Bill expense/asset: ' || b.bill_no || ' - ' || bl.description AS memo,
    'Operating'::TEXT AS cash_flow_category,
    b.created_at
FROM finance.bills b
JOIN finance.bill_lines bl ON bl.bill_id = b.bill_id
LEFT JOIN finance.products p ON p.product_id = bl.product_id
WHERE b.status IN ('RECEIVED','APPROVED','PARTIALLY_PAID','PAID')

UNION ALL

-- Bill input tax debit
SELECT
    'BILL_TAX'::TEXT AS source_module,
    b.bill_id AS source_id,
    bl.bill_line_id AS source_line_id,
    b.bill_date AS entry_date,
    finance.period_id_for_date(b.bill_date) AS period_id,
    COALESCE(bl.department_id, b.department_id) AS department_id,
    COALESCE(bl.cost_center_id, b.cost_center_id) AS cost_center_id,
    COALESCE(bl.project_id, b.project_id) AS project_id,
    (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='1400') AS account_id,
    bl.tax_amount AS debit,
    0::NUMERIC(18,2) AS credit,
    'Bill input tax: ' || b.bill_no AS memo,
    'Operating'::TEXT AS cash_flow_category,
    b.created_at
FROM finance.bills b
JOIN finance.bill_lines bl ON bl.bill_id = b.bill_id
WHERE b.status IN ('RECEIVED','APPROVED','PARTIALLY_PAID','PAID')
  AND bl.tax_amount <> 0

UNION ALL

-- Supplier payment: debit AP
SELECT
    'BILL_PAYMENT'::TEXT AS source_module,
    bp.bill_payment_id AS source_id,
    bp.bill_payment_id * 10 + 1 AS source_line_id,
    bp.payment_date AS entry_date,
    finance.period_id_for_date(bp.payment_date) AS period_id,
    b.department_id,
    b.cost_center_id,
    b.project_id,
    (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='2000') AS account_id,
    bp.amount AS debit,
    0::NUMERIC(18,2) AS credit,
    'Supplier payment applied to AP for bill ' || b.bill_no AS memo,
    'Operating'::TEXT AS cash_flow_category,
    bp.created_at
FROM finance.bill_payments bp
JOIN finance.bills b ON b.bill_id = bp.bill_id

UNION ALL

-- Supplier payment: credit bank
SELECT
    'BILL_PAYMENT'::TEXT AS source_module,
    bp.bill_payment_id AS source_id,
    bp.bill_payment_id * 10 + 2 AS source_line_id,
    bp.payment_date AS entry_date,
    finance.period_id_for_date(bp.payment_date) AS period_id,
    b.department_id,
    b.cost_center_id,
    b.project_id,
    ba.gl_account_id AS account_id,
    0::NUMERIC(18,2) AS debit,
    bp.amount AS credit,
    'Supplier payment made for bill ' || b.bill_no AS memo,
    'Operating'::TEXT AS cash_flow_category,
    bp.created_at
FROM finance.bill_payments bp
JOIN finance.bills b ON b.bill_id = bp.bill_id
JOIN finance.bank_accounts ba ON ba.bank_account_id = bp.bank_account_id

UNION ALL

-- Payroll salary expense
SELECT
    'PAYROLL'::TEXT AS source_module,
    pr.payroll_run_id AS source_id,
    pl.payroll_line_id * 10 + 1 AS source_line_id,
    pr.payment_date AS entry_date,
    finance.period_id_for_date(pr.payment_date) AS period_id,
    COALESCE(pl.department_id, e.department_id) AS department_id,
    NULL::BIGINT AS cost_center_id,
    NULL::BIGINT AS project_id,
    (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='6100') AS account_id,
    pl.gross_pay AS debit,
    0::NUMERIC(18,2) AS credit,
    'Payroll gross pay: ' || e.full_name AS memo,
    'Operating'::TEXT AS cash_flow_category,
    pr.created_at
FROM finance.payroll_runs pr
JOIN finance.payroll_lines pl ON pl.payroll_run_id = pr.payroll_run_id
JOIN finance.employees e ON e.employee_id = pl.employee_id
WHERE pr.status IN ('POSTED','PAID')

UNION ALL

-- Payroll employer taxes and benefits expense
SELECT
    'PAYROLL'::TEXT AS source_module,
    pr.payroll_run_id AS source_id,
    pl.payroll_line_id * 10 + 2 AS source_line_id,
    pr.payment_date AS entry_date,
    finance.period_id_for_date(pr.payment_date) AS period_id,
    COALESCE(pl.department_id, e.department_id) AS department_id,
    NULL::BIGINT AS cost_center_id,
    NULL::BIGINT AS project_id,
    (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='6110') AS account_id,
    pl.employer_tax_benefits AS debit,
    0::NUMERIC(18,2) AS credit,
    'Payroll employer tax/benefits: ' || e.full_name AS memo,
    'Operating'::TEXT AS cash_flow_category,
    pr.created_at
FROM finance.payroll_runs pr
JOIN finance.payroll_lines pl ON pl.payroll_run_id = pr.payroll_run_id
JOIN finance.employees e ON e.employee_id = pl.employee_id
WHERE pr.status IN ('POSTED','PAID')
  AND pl.employer_tax_benefits <> 0

UNION ALL

-- Payroll net payment credit bank
SELECT
    'PAYROLL'::TEXT AS source_module,
    pr.payroll_run_id AS source_id,
    pl.payroll_line_id * 10 + 3 AS source_line_id,
    pr.payment_date AS entry_date,
    finance.period_id_for_date(pr.payment_date) AS period_id,
    COALESCE(pl.department_id, e.department_id) AS department_id,
    NULL::BIGINT AS cost_center_id,
    NULL::BIGINT AS project_id,
    ba.gl_account_id AS account_id,
    0::NUMERIC(18,2) AS debit,
    pl.net_pay AS credit,
    'Payroll net pay: ' || e.full_name AS memo,
    'Operating'::TEXT AS cash_flow_category,
    pr.created_at
FROM finance.payroll_runs pr
JOIN finance.payroll_lines pl ON pl.payroll_run_id = pr.payroll_run_id
JOIN finance.employees e ON e.employee_id = pl.employee_id
JOIN finance.bank_accounts ba ON ba.bank_account_id = pr.payment_bank_account_id
WHERE pr.status IN ('POSTED','PAID')

UNION ALL

-- Payroll tax/deduction liability credit
SELECT
    'PAYROLL'::TEXT AS source_module,
    pr.payroll_run_id AS source_id,
    pl.payroll_line_id * 10 + 4 AS source_line_id,
    pr.payment_date AS entry_date,
    finance.period_id_for_date(pr.payment_date) AS period_id,
    COALESCE(pl.department_id, e.department_id) AS department_id,
    NULL::BIGINT AS cost_center_id,
    NULL::BIGINT AS project_id,
    (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='2210') AS account_id,
    0::NUMERIC(18,2) AS debit,
    (pl.employee_tax_withheld + pl.other_deductions + pl.employer_tax_benefits) AS credit,
    'Payroll taxes/deductions payable: ' || e.full_name AS memo,
    'Operating'::TEXT AS cash_flow_category,
    pr.created_at
FROM finance.payroll_runs pr
JOIN finance.payroll_lines pl ON pl.payroll_run_id = pr.payroll_run_id
JOIN finance.employees e ON e.employee_id = pl.employee_id
WHERE pr.status IN ('POSTED','PAID')
  AND (pl.employee_tax_withheld + pl.other_deductions + pl.employer_tax_benefits) <> 0

UNION ALL

-- Fixed asset depreciation: debit depreciation expense
SELECT
    'DEPRECIATION'::TEXT AS source_module,
    ds.fixed_asset_id AS source_id,
    ds.fixed_asset_id * 100000 + EXTRACT(YEAR FROM ds.depreciation_month)::BIGINT * 100 + EXTRACT(MONTH FROM ds.depreciation_month)::BIGINT AS source_line_id,
    ds.depreciation_month AS entry_date,
    ds.period_id,
    ds.department_id,
    ds.cost_center_id,
    NULL::BIGINT AS project_id,
    ds.depreciation_expense_account_id AS account_id,
    ds.depreciation_amount AS debit,
    0::NUMERIC(18,2) AS credit,
    'Monthly depreciation: ' || ds.asset_name AS memo,
    'NonCash'::TEXT AS cash_flow_category,
    NOW() AS created_at
FROM finance.v_fixed_asset_depreciation_schedule ds
WHERE ds.depreciation_amount <> 0

UNION ALL

-- Fixed asset depreciation: credit accumulated depreciation
SELECT
    'DEPRECIATION'::TEXT AS source_module,
    ds.fixed_asset_id AS source_id,
    ds.fixed_asset_id * 100000 + EXTRACT(YEAR FROM ds.depreciation_month)::BIGINT * 100 + EXTRACT(MONTH FROM ds.depreciation_month)::BIGINT + 1 AS source_line_id,
    ds.depreciation_month AS entry_date,
    ds.period_id,
    ds.department_id,
    ds.cost_center_id,
    NULL::BIGINT AS project_id,
    ds.accumulated_depreciation_account_id AS account_id,
    0::NUMERIC(18,2) AS debit,
    ds.depreciation_amount AS credit,
    'Accumulated depreciation: ' || ds.asset_name AS memo,
    'NonCash'::TEXT AS cash_flow_category,
    NOW() AS created_at
FROM finance.v_fixed_asset_depreciation_schedule ds
WHERE ds.depreciation_amount <> 0

UNION ALL

-- Loan payment: debit principal liability
SELECT
    'LOAN_PAYMENT'::TEXT AS source_module,
    lp.loan_payment_id AS source_id,
    lp.loan_payment_id * 10 + 1 AS source_line_id,
    lp.payment_date AS entry_date,
    finance.period_id_for_date(lp.payment_date) AS period_id,
    NULL::BIGINT AS department_id,
    NULL::BIGINT AS cost_center_id,
    NULL::BIGINT AS project_id,
    COALESCE(l.liability_account_id,
             (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='2500')) AS account_id,
    lp.principal_paid AS debit,
    0::NUMERIC(18,2) AS credit,
    'Loan principal payment: ' || l.loan_name AS memo,
    'Financing'::TEXT AS cash_flow_category,
    lp.created_at
FROM finance.loan_payments lp
JOIN finance.loans l ON l.loan_id = lp.loan_id
WHERE lp.principal_paid <> 0

UNION ALL

-- Loan payment: debit interest expense
SELECT
    'LOAN_PAYMENT'::TEXT AS source_module,
    lp.loan_payment_id AS source_id,
    lp.loan_payment_id * 10 + 2 AS source_line_id,
    lp.payment_date AS entry_date,
    finance.period_id_for_date(lp.payment_date) AS period_id,
    NULL::BIGINT AS department_id,
    NULL::BIGINT AS cost_center_id,
    NULL::BIGINT AS project_id,
    (SELECT account_id FROM finance.chart_of_accounts WHERE account_code='7000') AS account_id,
    lp.interest_paid + lp.fees_paid AS debit,
    0::NUMERIC(18,2) AS credit,
    'Loan interest/fees: ' || l.loan_name AS memo,
    'Financing'::TEXT AS cash_flow_category,
    lp.created_at
FROM finance.loan_payments lp
JOIN finance.loans l ON l.loan_id = lp.loan_id
WHERE (lp.interest_paid + lp.fees_paid) <> 0

UNION ALL

-- Loan payment: credit bank
SELECT
    'LOAN_PAYMENT'::TEXT AS source_module,
    lp.loan_payment_id AS source_id,
    lp.loan_payment_id * 10 + 3 AS source_line_id,
    lp.payment_date AS entry_date,
    finance.period_id_for_date(lp.payment_date) AS period_id,
    NULL::BIGINT AS department_id,
    NULL::BIGINT AS cost_center_id,
    NULL::BIGINT AS project_id,
    ba.gl_account_id AS account_id,
    0::NUMERIC(18,2) AS debit,
    lp.total_paid AS credit,
    'Loan payment from bank: ' || l.loan_name AS memo,
    'Financing'::TEXT AS cash_flow_category,
    lp.created_at
FROM finance.loan_payments lp
JOIN finance.loans l ON l.loan_id = lp.loan_id
JOIN finance.bank_accounts ba ON ba.bank_account_id = lp.bank_account_id;

-- =============================================================================
-- 14. Financial statement views
-- =============================================================================

CREATE VIEW finance.v_trial_balance_monthly AS
SELECT
    fp.period_id,
    fp.fiscal_year,
    fp.period_no,
    fp.period_start,
    fp.period_end,
    coa.account_id,
    coa.account_code,
    coa.account_name,
    coa.account_type,
    coa.statement_line,
    SUM(gl.debit) AS period_debit,
    SUM(gl.credit) AS period_credit,
    SUM(gl.debit - gl.credit) AS debit_minus_credit,
    SUM(gl.credit - gl.debit) AS credit_minus_debit
FROM finance.fiscal_periods fp
JOIN finance.v_general_ledger gl ON gl.period_id = fp.period_id
JOIN finance.chart_of_accounts coa ON coa.account_id = gl.account_id
GROUP BY fp.period_id, fp.fiscal_year, fp.period_no, fp.period_start, fp.period_end,
         coa.account_id, coa.account_code, coa.account_name, coa.account_type, coa.statement_line;

CREATE VIEW finance.v_income_statement_monthly AS
SELECT
    fp.period_id,
    fp.fiscal_year,
    fp.period_no,
    fp.period_start,
    fp.period_end,
    ROUND(COALESCE(SUM(CASE WHEN coa.account_type='Revenue' THEN gl.credit - gl.debit END), 0), 2) AS revenue,
    ROUND(COALESCE(SUM(CASE WHEN coa.account_type='COGS' THEN gl.debit - gl.credit END), 0), 2) AS cogs,
    ROUND(
        COALESCE(SUM(CASE WHEN coa.account_type='Revenue' THEN gl.credit - gl.debit END), 0)
        - COALESCE(SUM(CASE WHEN coa.account_type='COGS' THEN gl.debit - gl.credit END), 0), 2
    ) AS gross_profit,
    ROUND(COALESCE(SUM(CASE WHEN coa.account_code IN ('6100','6110') THEN gl.debit - gl.credit END), 0), 2) AS payroll_expense,
    ROUND(COALESCE(SUM(CASE
        WHEN coa.account_type='Expense'
         AND coa.account_code NOT IN ('6100','6110','6500','7000','8000')
        THEN gl.debit - gl.credit END), 0), 2) AS operating_expenses_excl_payroll,
    ROUND(COALESCE(SUM(CASE WHEN coa.account_code='6500' THEN gl.debit - gl.credit END), 0), 2) AS depreciation,
    ROUND(COALESCE(SUM(CASE WHEN coa.account_code='7000' THEN gl.debit - gl.credit END), 0), 2) AS interest_expense,
    ROUND(COALESCE(SUM(CASE WHEN coa.account_code='8000' THEN gl.debit - gl.credit END), 0), 2) AS income_tax_expense,
    ROUND(
        COALESCE(SUM(CASE WHEN coa.account_type='Revenue' THEN gl.credit - gl.debit END), 0)
        - COALESCE(SUM(CASE WHEN coa.account_type='COGS' THEN gl.debit - gl.credit END), 0)
        - COALESCE(SUM(CASE WHEN coa.account_type='Expense' THEN gl.debit - gl.credit END), 0), 2
    ) AS net_income
FROM finance.fiscal_periods fp
LEFT JOIN finance.v_general_ledger gl ON gl.period_id = fp.period_id
LEFT JOIN finance.chart_of_accounts coa ON coa.account_id = gl.account_id
GROUP BY fp.period_id, fp.fiscal_year, fp.period_no, fp.period_start, fp.period_end;

CREATE VIEW finance.v_balance_sheet_monthly AS
WITH cumulative AS (
    SELECT
        fp.period_id,
        fp.fiscal_year,
        fp.period_no,
        fp.period_start,
        fp.period_end,
        coa.account_id,
        coa.account_code,
        coa.account_type,
        SUM(gl.debit - gl.credit) AS debit_balance,
        SUM(gl.credit - gl.debit) AS credit_balance
    FROM finance.fiscal_periods fp
    LEFT JOIN finance.v_general_ledger gl ON gl.entry_date <= fp.period_end
    LEFT JOIN finance.chart_of_accounts coa ON coa.account_id = gl.account_id
    GROUP BY fp.period_id, fp.fiscal_year, fp.period_no, fp.period_start, fp.period_end,
             coa.account_id, coa.account_code, coa.account_type
)
SELECT
    period_id,
    fiscal_year,
    period_no,
    period_start,
    period_end,
    ROUND(COALESCE(SUM(CASE WHEN account_code IN ('1000','1010','1020') THEN debit_balance END),0),2) AS cash_and_bank,
    ROUND(COALESCE(SUM(CASE WHEN account_code='1100' THEN debit_balance END),0),2) AS accounts_receivable,
    ROUND(COALESCE(SUM(CASE WHEN account_code='1200' THEN debit_balance END),0),2) AS inventory,
    ROUND(COALESCE(SUM(CASE WHEN account_code IN ('1300','1400') THEN debit_balance END),0),2) AS other_current_assets,
    ROUND(COALESCE(SUM(CASE WHEN account_type='Asset' THEN debit_balance END),0),2) AS total_assets,

    ROUND(COALESCE(SUM(CASE WHEN account_code='2000' THEN credit_balance END),0),2) AS accounts_payable,
    ROUND(COALESCE(SUM(CASE WHEN account_code IN ('2100','2200','2210','2300') THEN credit_balance END),0),2) AS other_current_liabilities,
    ROUND(COALESCE(SUM(CASE WHEN account_code='2500' THEN credit_balance END),0),2) AS debt,
    ROUND(COALESCE(SUM(CASE WHEN account_type='Liability' THEN credit_balance END),0),2) AS total_liabilities,

    ROUND(COALESCE(SUM(CASE WHEN account_type='Equity' THEN credit_balance END),0),2) AS contributed_equity_and_reserves,
    ROUND(COALESCE(SUM(CASE WHEN account_type='Revenue' THEN credit_balance END),0)
        - COALESCE(SUM(CASE WHEN account_type IN ('COGS','Expense') THEN debit_balance END),0),2) AS retained_earnings_from_profit_loss,
    ROUND(COALESCE(SUM(CASE WHEN account_type='Equity' THEN credit_balance END),0)
        + COALESCE(SUM(CASE WHEN account_type='Revenue' THEN credit_balance END),0)
        - COALESCE(SUM(CASE WHEN account_type IN ('COGS','Expense') THEN debit_balance END),0),2) AS total_equity,

    ROUND(
        COALESCE(SUM(CASE WHEN account_type='Asset' THEN debit_balance END),0)
        - (
            COALESCE(SUM(CASE WHEN account_type='Liability' THEN credit_balance END),0)
            + COALESCE(SUM(CASE WHEN account_type='Equity' THEN credit_balance END),0)
            + COALESCE(SUM(CASE WHEN account_type='Revenue' THEN credit_balance END),0)
            - COALESCE(SUM(CASE WHEN account_type IN ('COGS','Expense') THEN debit_balance END),0)
          ), 2
    ) AS balance_check_difference
FROM cumulative
GROUP BY period_id, fiscal_year, period_no, period_start, period_end;

CREATE VIEW finance.v_cash_flow_monthly AS
WITH cash_lines AS (
    SELECT
        gl.entry_date,
        gl.period_id,
        gl.cash_flow_category,
        SUM(gl.debit - gl.credit) AS cash_change
    FROM finance.v_general_ledger gl
    JOIN finance.bank_accounts ba ON ba.gl_account_id = gl.account_id
    GROUP BY gl.entry_date, gl.period_id, gl.cash_flow_category
)
SELECT
    fp.period_id,
    fp.fiscal_year,
    fp.period_no,
    fp.period_start,
    fp.period_end,
    ROUND(COALESCE(SUM(CASE WHEN cl.entry_date < fp.period_start THEN cl.cash_change END),0),2) AS opening_cash,
    ROUND(COALESCE(SUM(CASE WHEN cl.period_id = fp.period_id AND cl.cash_flow_category='Operating' THEN cl.cash_change END),0),2) AS operating_cash_flow,
    ROUND(COALESCE(SUM(CASE WHEN cl.period_id = fp.period_id AND cl.cash_flow_category='Investing' THEN cl.cash_change END),0),2) AS investing_cash_flow,
    ROUND(COALESCE(SUM(CASE WHEN cl.period_id = fp.period_id AND cl.cash_flow_category='Financing' THEN cl.cash_change END),0),2) AS financing_cash_flow,
    ROUND(COALESCE(SUM(CASE WHEN cl.period_id = fp.period_id THEN cl.cash_change END),0),2) AS net_cash_change,
    ROUND(COALESCE(SUM(CASE WHEN cl.entry_date <= fp.period_end THEN cl.cash_change END),0),2) AS ending_cash
FROM finance.fiscal_periods fp
LEFT JOIN cash_lines cl ON cl.entry_date <= fp.period_end
GROUP BY fp.period_id, fp.fiscal_year, fp.period_no, fp.period_start, fp.period_end;

CREATE VIEW finance.v_accounts_receivable_aging AS
SELECT
    it.customer_id,
    it.customer_name,
    it.invoice_id,
    it.invoice_no,
    it.invoice_date,
    it.due_date,
    it.total_amount,
    it.paid_amount,
    it.outstanding_amount,
    GREATEST(CURRENT_DATE - it.due_date, 0) AS days_overdue,
    CASE
        WHEN it.outstanding_amount <= 0 THEN 'Paid'
        WHEN CURRENT_DATE <= it.due_date THEN 'Current'
        WHEN CURRENT_DATE - it.due_date BETWEEN 1 AND 30 THEN '1-30'
        WHEN CURRENT_DATE - it.due_date BETWEEN 31 AND 60 THEN '31-60'
        WHEN CURRENT_DATE - it.due_date BETWEEN 61 AND 90 THEN '61-90'
        ELSE '90+'
    END AS aging_bucket
FROM finance.v_invoice_totals it
WHERE it.outstanding_amount > 0
  AND it.status NOT IN ('VOID','WRITTEN_OFF');

CREATE VIEW finance.v_accounts_payable_aging AS
SELECT
    bt.supplier_id,
    bt.supplier_name,
    bt.bill_id,
    bt.bill_no,
    bt.bill_date,
    bt.due_date,
    bt.total_amount,
    bt.paid_amount,
    bt.outstanding_amount,
    GREATEST(CURRENT_DATE - bt.due_date, 0) AS days_overdue,
    CASE
        WHEN bt.outstanding_amount <= 0 THEN 'Paid'
        WHEN CURRENT_DATE <= bt.due_date THEN 'Current'
        WHEN CURRENT_DATE - bt.due_date BETWEEN 1 AND 30 THEN '1-30'
        WHEN CURRENT_DATE - bt.due_date BETWEEN 31 AND 60 THEN '31-60'
        WHEN CURRENT_DATE - bt.due_date BETWEEN 61 AND 90 THEN '61-90'
        ELSE '90+'
    END AS aging_bucket
FROM finance.v_bill_totals bt
WHERE bt.outstanding_amount > 0
  AND bt.status <> 'VOID';

-- =============================================================================
-- 15. Forecast, budget-vs-actual, KPI, and dashboard views
-- =============================================================================

CREATE VIEW finance.v_forecast_income_statement_monthly AS
WITH latest_actual AS (
    SELECT *
    FROM finance.v_income_statement_monthly
    WHERE revenue <> 0 OR cogs <> 0 OR operating_expenses_excl_payroll <> 0 OR payroll_expense <> 0
    ORDER BY period_start DESC
    LIMIT 1
),
months AS (
    SELECT
        fs.forecast_scenario_id,
        fs.scenario_name,
        fs.forecast_months,
        fs.monthly_revenue_growth_pct,
        fs.gross_margin_pct,
        fs.monthly_opex_growth_pct,
        fs.monthly_capex_amount,
        fs.monthly_debt_payment,
        generate_series(1, fs.forecast_months) AS month_no
    FROM finance.forecast_scenarios fs
)
SELECT
    m.forecast_scenario_id,
    m.scenario_name,
    m.month_no,
    (DATE_TRUNC('month', COALESCE(la.period_start, CURRENT_DATE)) + (m.month_no || ' months')::INTERVAL)::DATE AS forecast_month,
    ROUND(COALESCE(la.revenue,0) * POWER(1 + m.monthly_revenue_growth_pct / 100.0, m.month_no), 2) AS forecast_revenue,
    ROUND((COALESCE(la.revenue,0) * POWER(1 + m.monthly_revenue_growth_pct / 100.0, m.month_no)) * (1 - m.gross_margin_pct / 100.0), 2) AS forecast_cogs,
    ROUND((COALESCE(la.revenue,0) * POWER(1 + m.monthly_revenue_growth_pct / 100.0, m.month_no)) * (m.gross_margin_pct / 100.0), 2) AS forecast_gross_profit,
    ROUND((COALESCE(la.operating_expenses_excl_payroll,0) + COALESCE(la.payroll_expense,0)) * POWER(1 + m.monthly_opex_growth_pct / 100.0, m.month_no), 2) AS forecast_opex,
    ROUND(
        (COALESCE(la.revenue,0) * POWER(1 + m.monthly_revenue_growth_pct / 100.0, m.month_no)) * (m.gross_margin_pct / 100.0)
        - ((COALESCE(la.operating_expenses_excl_payroll,0) + COALESCE(la.payroll_expense,0)) * POWER(1 + m.monthly_opex_growth_pct / 100.0, m.month_no))
        - m.monthly_capex_amount
        - m.monthly_debt_payment, 2
    ) AS forecast_net_cash_after_capex_debt
FROM months m
LEFT JOIN latest_actual la ON TRUE;

CREATE VIEW finance.v_budget_vs_actual_monthly AS
SELECT
    bl.scenario_name,
    fp.period_id,
    fp.fiscal_year,
    fp.period_no,
    fp.period_start,
    fp.period_end,
    coa.account_id,
    coa.account_code,
    coa.account_name,
    coa.account_type,
    bl.department_id,
    d.department_name,
    ROUND(SUM(bl.amount), 2) AS budget_amount,
    ROUND(COALESCE(SUM(
        CASE
            WHEN coa.account_type IN ('Revenue','Liability','Equity')
                THEN gl.credit - gl.debit
            ELSE gl.debit - gl.credit
        END
    ),0),2) AS actual_amount,
    ROUND(COALESCE(SUM(
        CASE
            WHEN coa.account_type IN ('Revenue','Liability','Equity')
                THEN gl.credit - gl.debit
            ELSE gl.debit - gl.credit
        END
    ),0) - SUM(bl.amount),2) AS variance_amount,
    CASE
        WHEN SUM(bl.amount) = 0 THEN NULL
        ELSE ROUND((COALESCE(SUM(
            CASE
                WHEN coa.account_type IN ('Revenue','Liability','Equity')
                    THEN gl.credit - gl.debit
                ELSE gl.debit - gl.credit
            END
        ),0) - SUM(bl.amount)) / NULLIF(SUM(bl.amount),0) * 100, 2)
    END AS variance_pct
FROM finance.budget_lines bl
JOIN finance.fiscal_periods fp ON fp.fiscal_year = bl.fiscal_year AND fp.period_no = bl.period_no
JOIN finance.chart_of_accounts coa ON coa.account_id = bl.account_id
LEFT JOIN finance.departments d ON d.department_id = bl.department_id
LEFT JOIN finance.v_general_ledger gl
       ON gl.period_id = fp.period_id
      AND gl.account_id = bl.account_id
      AND (bl.department_id IS NULL OR gl.department_id = bl.department_id)
      AND (bl.cost_center_id IS NULL OR gl.cost_center_id = bl.cost_center_id)
      AND (bl.project_id IS NULL OR gl.project_id = bl.project_id)
GROUP BY bl.scenario_name, fp.period_id, fp.fiscal_year, fp.period_no, fp.period_start,
         fp.period_end, coa.account_id, coa.account_code, coa.account_name, coa.account_type,
         bl.department_id, d.department_name;

CREATE VIEW finance.v_kpi_dashboard_monthly AS
SELECT
    isx.period_id,
    isx.fiscal_year,
    isx.period_no,
    isx.period_start,
    isx.period_end,
    isx.revenue,
    isx.cogs,
    isx.gross_profit,
    isx.payroll_expense,
    isx.operating_expenses_excl_payroll,
    isx.depreciation,
    isx.interest_expense,
    isx.income_tax_expense,
    isx.net_income,
    bs.cash_and_bank,
    bs.accounts_receivable,
    bs.inventory,
    bs.total_assets,
    bs.accounts_payable,
    bs.total_liabilities,
    bs.debt,
    bs.total_equity,
    cf.operating_cash_flow,
    cf.investing_cash_flow,
    cf.financing_cash_flow,
    cf.net_cash_change,
    cf.ending_cash,

    CASE WHEN isx.revenue = 0 THEN NULL ELSE ROUND(isx.gross_profit / NULLIF(isx.revenue,0) * 100, 2) END AS gross_margin_pct,
    CASE WHEN isx.revenue = 0 THEN NULL ELSE ROUND(isx.net_income / NULLIF(isx.revenue,0) * 100, 2) END AS net_margin_pct,
    CASE
        WHEN LAG(isx.revenue) OVER (ORDER BY isx.period_start) = 0 THEN NULL
        ELSE ROUND((isx.revenue - LAG(isx.revenue) OVER (ORDER BY isx.period_start))
              / NULLIF(LAG(isx.revenue) OVER (ORDER BY isx.period_start),0) * 100, 2)
    END AS revenue_growth_pct,
    CASE
        WHEN (bs.accounts_payable + bs.other_current_liabilities) = 0 THEN NULL
        ELSE ROUND((bs.cash_and_bank + bs.accounts_receivable + bs.inventory + bs.other_current_assets)
             / NULLIF((bs.accounts_payable + bs.other_current_liabilities),0), 2)
    END AS current_ratio,
    CASE
        WHEN (bs.accounts_payable + bs.other_current_liabilities) = 0 THEN NULL
        ELSE ROUND((bs.cash_and_bank + bs.accounts_receivable + bs.other_current_assets)
             / NULLIF((bs.accounts_payable + bs.other_current_liabilities),0), 2)
    END AS quick_ratio,
    CASE WHEN bs.total_equity = 0 THEN NULL ELSE ROUND(bs.debt / NULLIF(bs.total_equity,0), 2) END AS debt_to_equity,
    CASE WHEN isx.revenue = 0 THEN NULL ELSE ROUND(bs.accounts_receivable / NULLIF(isx.revenue / 30.0,0), 1) END AS dso_days,
    CASE WHEN isx.cogs = 0 THEN NULL ELSE ROUND(bs.accounts_payable / NULLIF(isx.cogs / 30.0,0), 1) END AS dpo_days,
    CASE WHEN bs.inventory = 0 THEN NULL ELSE ROUND(isx.cogs / NULLIF(bs.inventory,0), 2) END AS inventory_turnover,
    CASE
        WHEN cf.operating_cash_flow < 0 THEN ROUND(cf.ending_cash / NULLIF(ABS(cf.operating_cash_flow),0), 1)
        ELSE NULL
    END AS cash_runway_months,
    CASE
        WHEN bs.balance_check_difference <> 0 THEN 'Balance Sheet Out of Balance'
        WHEN cf.ending_cash < 0 THEN 'Critical Cash Position'
        WHEN isx.net_income < 0 AND cf.operating_cash_flow < 0 THEN 'Profitability and Cash Risk'
        WHEN isx.net_income < 0 THEN 'Profitability Risk'
        WHEN cf.operating_cash_flow < 0 THEN 'Cash Flow Risk'
        ELSE 'Healthy'
    END AS overall_health_status
FROM finance.v_income_statement_monthly isx
JOIN finance.v_balance_sheet_monthly bs ON bs.period_id = isx.period_id
JOIN finance.v_cash_flow_monthly cf ON cf.period_id = isx.period_id;

CREATE VIEW finance.v_department_health_monthly AS
SELECT
    fp.period_id,
    fp.fiscal_year,
    fp.period_no,
    fp.period_start,
    fp.period_end,
    d.department_id,
    d.department_code,
    d.department_name,
    ROUND(COALESCE(SUM(CASE WHEN coa.account_type='Revenue' THEN gl.credit - gl.debit END),0),2) AS revenue,
    ROUND(COALESCE(SUM(CASE WHEN coa.account_type='COGS' THEN gl.debit - gl.credit END),0),2) AS cogs,
    ROUND(COALESCE(SUM(CASE WHEN coa.account_type='Expense' THEN gl.debit - gl.credit END),0),2) AS expenses,
    ROUND(COALESCE(SUM(CASE WHEN coa.account_type='Revenue' THEN gl.credit - gl.debit END),0)
        - COALESCE(SUM(CASE WHEN coa.account_type IN ('COGS','Expense') THEN gl.debit - gl.credit END),0),2) AS contribution_profit,
    CASE
        WHEN COALESCE(SUM(CASE WHEN coa.account_type='Revenue' THEN gl.credit - gl.debit END),0) = 0 THEN NULL
        ELSE ROUND((
            COALESCE(SUM(CASE WHEN coa.account_type='Revenue' THEN gl.credit - gl.debit END),0)
            - COALESCE(SUM(CASE WHEN coa.account_type IN ('COGS','Expense') THEN gl.debit - gl.credit END),0)
        ) / NULLIF(COALESCE(SUM(CASE WHEN coa.account_type='Revenue' THEN gl.credit - gl.debit END),0),0) * 100, 2)
    END AS contribution_margin_pct,
    CASE
        WHEN COALESCE(SUM(CASE WHEN coa.account_type='Revenue' THEN gl.credit - gl.debit END),0) = 0
         AND COALESCE(SUM(CASE WHEN coa.account_type='Expense' THEN gl.debit - gl.credit END),0) > 0
            THEN 'Cost Center'
        WHEN (
            COALESCE(SUM(CASE WHEN coa.account_type='Revenue' THEN gl.credit - gl.debit END),0)
            - COALESCE(SUM(CASE WHEN coa.account_type IN ('COGS','Expense') THEN gl.debit - gl.credit END),0)
        ) < 0 THEN 'Needs Review'
        ELSE 'Healthy'
    END AS department_health_status
FROM finance.fiscal_periods fp
CROSS JOIN finance.departments d
LEFT JOIN finance.v_general_ledger gl ON gl.period_id = fp.period_id AND gl.department_id = d.department_id
LEFT JOIN finance.chart_of_accounts coa ON coa.account_id = gl.account_id
GROUP BY fp.period_id, fp.fiscal_year, fp.period_no, fp.period_start, fp.period_end,
         d.department_id, d.department_code, d.department_name;

CREATE VIEW finance.v_executive_dashboard_latest AS
SELECT *
FROM finance.v_kpi_dashboard_monthly
WHERE period_start <= DATE_TRUNC('month', CURRENT_DATE)::DATE
ORDER BY period_start DESC
LIMIT 1;

-- =============================================================================
-- 16. Control, review, and exception views
-- =============================================================================

CREATE VIEW finance.v_allocation_exceptions AS
SELECT
    raw_transaction_id,
    transaction_date,
    description,
    counterparty_name,
    amount,
    transaction_direction,
    mapped_account_id,
    allocation_rule_name,
    confidence_score,
    needs_review,
    review_status
FROM finance.v_bank_transaction_auto_allocation
WHERE needs_review = TRUE
   OR confidence_score < 70
   OR review_status = 'UNREVIEWED';

CREATE VIEW finance.v_period_close_status AS
SELECT
    fp.period_id,
    fp.fiscal_year,
    fp.period_no,
    fp.period_start,
    fp.period_end,
    fp.is_closed,
    COUNT(mct.monthly_close_task_id) AS active_close_tasks,
    SUM(mct.sla_business_days) AS expected_close_business_days,
    CASE
        WHEN fp.is_closed THEN 'Closed'
        WHEN fp.period_end >= CURRENT_DATE THEN 'Open Current/Future Period'
        ELSE 'Close Required'
    END AS close_status
FROM finance.fiscal_periods fp
CROSS JOIN finance.monthly_close_tasks mct
WHERE mct.is_active = TRUE
GROUP BY fp.period_id, fp.fiscal_year, fp.period_no, fp.period_start, fp.period_end, fp.is_closed;

CREATE VIEW finance.v_data_quality_checks AS
SELECT 'Unbalanced posted manual journals' AS check_name,
       COUNT(*)::BIGINT AS issue_count
FROM finance.v_journal_entry_balance_check
WHERE status='POSTED' AND is_balanced = FALSE

UNION ALL
SELECT 'Bank transactions requiring review' AS check_name,
       COUNT(*)::BIGINT AS issue_count
FROM finance.v_allocation_exceptions

UNION ALL
SELECT 'Invoices overdue' AS check_name,
       COUNT(*)::BIGINT AS issue_count
FROM finance.v_accounts_receivable_aging
WHERE aging_bucket <> 'Current'

UNION ALL
SELECT 'Bills overdue' AS check_name,
       COUNT(*)::BIGINT AS issue_count
FROM finance.v_accounts_payable_aging
WHERE aging_bucket <> 'Current'

UNION ALL
SELECT 'Inventory below reorder point' AS check_name,
       COUNT(*)::BIGINT AS issue_count
FROM finance.v_inventory_reorder_alerts

UNION ALL
SELECT 'Balance sheet imbalance periods' AS check_name,
       COUNT(*)::BIGINT AS issue_count
FROM finance.v_balance_sheet_monthly
WHERE balance_check_difference <> 0;

-- =============================================================================
-- 17. Performance indexes
-- =============================================================================

CREATE INDEX idx_journal_entries_date_status ON finance.journal_entries(entry_date, status);
CREATE INDEX idx_journal_lines_account ON finance.journal_lines(account_id);
CREATE INDEX idx_invoice_lines_invoice ON finance.invoice_lines(invoice_id);
CREATE INDEX idx_invoice_payments_invoice ON finance.invoice_payments(invoice_id);
CREATE INDEX idx_bill_lines_bill ON finance.bill_lines(bill_id);
CREATE INDEX idx_bill_payments_bill ON finance.bill_payments(bill_id);
CREATE INDEX idx_payroll_lines_run ON finance.payroll_lines(payroll_run_id);
CREATE INDEX idx_fixed_assets_status ON finance.fixed_assets(status);
CREATE INDEX idx_loan_payments_loan ON finance.loan_payments(loan_id);

COMMIT;

/*
================================================================================
 Recommended starter queries
================================================================================

-- 1. Latest executive dashboard
SELECT * FROM finance.v_executive_dashboard_latest;

-- 2. Full monthly income statement
SELECT * FROM finance.v_income_statement_monthly
WHERE period_start BETWEEN DATE '2026-01-01' AND DATE '2026-12-31'
ORDER BY period_start;

-- 3. Balance sheet
SELECT * FROM finance.v_balance_sheet_monthly
WHERE period_start BETWEEN DATE '2026-01-01' AND DATE '2026-12-31'
ORDER BY period_start;

-- 4. Cash flow statement
SELECT * FROM finance.v_cash_flow_monthly
WHERE period_start BETWEEN DATE '2026-01-01' AND DATE '2026-12-31'
ORDER BY period_start;

-- 5. Transactions that need accountant review
SELECT * FROM finance.v_allocation_exceptions
ORDER BY transaction_date DESC;

-- 6. Department health
SELECT * FROM finance.v_department_health_monthly
WHERE period_start = DATE_TRUNC('month', CURRENT_DATE)::DATE
ORDER BY department_name;

-- 7. AR and AP aging
SELECT * FROM finance.v_accounts_receivable_aging ORDER BY days_overdue DESC;
SELECT * FROM finance.v_accounts_payable_aging ORDER BY days_overdue DESC;

-- 8. Forecast
SELECT * FROM finance.v_forecast_income_statement_monthly
ORDER BY scenario_name, forecast_month;

================================================================================
*/
