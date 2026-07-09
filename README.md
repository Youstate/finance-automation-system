
# Automated Finance & Accounting Python System

This Python project operationalizes the finance workbook and PostgreSQL SQL design.

It provides:

- Data import from Excel/CSV
- Automatic revenue and expense allocation
- Double-entry journal generation
- Income statement, balance sheet, and cash flow outputs
- AR/AP aging
- Inventory valuation and reorder alerts
- Forecasting
- KPI and department-health dashboard outputs
- HTML invoice generation
- Optional Streamlit dashboard
- SQLite demo mode and PostgreSQL production mode

## Recommended stack

- Python 3.10+
- PostgreSQL 14+ for production
- SQLite for quick local testing/demo
- Pandas for financial calculations
- SQLAlchemy for database connection
- Streamlit for dashboard UI

## Setup

```bash
cd finance_automation_python
python -m venv .venv
source .venv/bin/activate   # Windows: .venv\Scripts\activate
pip install -r requirements.txt
```

Copy the environment file:

```bash
cp .env.example .env
```

For quick local testing, use:

```env
DATABASE_URL=sqlite:///finance_automation.db
```

For production PostgreSQL, use:

```env
DATABASE_URL=postgresql+psycopg2://user:password@localhost:5432/finance_db
```

## Quick demo

```bash
python -m finance_automation.cli demo
python -m finance_automation.cli allocate
python -m finance_automation.cli statements --month 2026-07
python -m finance_automation.cli forecast --months 24
python -m finance_automation.cli dashboard-export --month 2026-07
```

## Import from the workbook

```bash
python -m finance_automation.cli init-db
python -m finance_automation.cli import-excel "/path/to/Automated_Finance_Accounting_Workbook.xlsx"
python -m finance_automation.cli allocate
python -m finance_automation.cli statements --month 2026-07
```

The importer is flexible and attempts to normalize sheet names and column names. If your workbook column names are different, update `src/finance_automation/etl.py`.

## Run dashboard

```bash
streamlit run src/finance_automation/dashboard_app.py
```

## Generate invoice HTML

```bash
python -m finance_automation.cli invoice-html --invoice-no INV-0001
```

The generated file will be saved in `exports/invoices`.

## Core commands

| Command | Purpose |
|---|---|
| `init-db` | Create local operational tables |
| `demo` | Create sample company data |
| `import-excel` | Import workbook sheets |
| `allocate` | Auto-classify bank transactions |
| `statements` | Generate financial statements |
| `forecast` | Generate forecast from actuals |
| `dashboard-export` | Export KPI dashboard tables to Excel |
| `invoice-html` | Generate printable HTML invoice |

## Production notes

1. Keep the chart of accounts clean. The allocation and reporting engine depends on account type and statement line.
2. Review low-confidence allocations before month-end close.
3. Use departments, cost centers, and projects consistently.
4. Use the PostgreSQL SQL script for production-grade database views and controls.
5. This Python system is intentionally modular so your developer can connect it to bank feeds, POS, ERP, CRM, payment gateways, and BI tools.

## Suggested automation flow

1. Import bank feed, invoices, bills, payroll, inventory.
2. Run allocation.
3. Review allocation exceptions.
4. Generate statements.
5. Generate dashboard and KPI packs.
6. Close period.
7. Refresh forecast.
