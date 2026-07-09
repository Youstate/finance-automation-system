# Finance Automation Architecture

## Layers

```text
Inputs
  ├─ Bank transactions
  ├─ Invoices
  ├─ Bills
  ├─ Payroll
  ├─ Inventory movements
  ├─ Fixed assets
  ├─ Debt
  └─ Budgets / forecast assumptions

Classification
  ├─ Manual mapping
  ├─ Allocation rules
  └─ Suspense fallback

Subledgers
  ├─ AR
  ├─ AP
  ├─ Inventory
  ├─ Payroll
  ├─ Fixed assets
  └─ Debt

General Ledger
  ├─ Double-entry lines
  ├─ Account mapping
  ├─ Department/cost center/project mapping
  └─ Source event balancing

Reports
  ├─ Income Statement
  ├─ Balance Sheet
  ├─ Cash Flow
  ├─ Trial Balance
  ├─ AR/AP Aging
  ├─ Inventory
  ├─ Forecast
  ├─ KPIs
  └─ Management Pack
```

## Core principle

Raw data is never the final report source. The system first classifies inputs, creates balanced accounting events, maps them to the chart of accounts, and only then generates statements.

## Operating modes

### SQLite demo mode

Used for local validation, demos, and small businesses.

```env
DATABASE_URL=sqlite:///finance_automation.db
```

### PostgreSQL production mode

Used when the generated SQL database has been deployed.

```env
DATABASE_URL=postgresql+psycopg2://user:password@localhost:5432/finance_db
```

## Extensibility points

- Add integrations in `etl.py`
- Add allocation logic in `allocation.py`
- Add subledger posting logic in `statements.py`
- Add controls in `validation.py`
- Add BI outputs in `exports.py`
- Add web/API interfaces in `api_app.py`
