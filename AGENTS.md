# AGENTS.md — Finance Automation Coding Agent Instructions

## Project mission

Build and maintain a production-grade automated finance and accounting system that converts simple data inputs into:

- Automatic revenue and expense classification
- Double-entry general ledger
- Income statement
- Balance sheet
- Cash flow statement
- AR/AP aging
- Inventory valuation and reorder alerts
- Invoice rendering
- Forecasting
- Department health and executive dashboard KPIs

The system currently supports a SQLite demo mode and is designed to connect to PostgreSQL for production.

## Accounting correctness rules

1. Preserve double-entry accounting logic.
2. Every posted accounting event must balance:
   - total debit = total credit.
3. Do not classify transactions directly to financial statements without mapping through the chart of accounts.
4. Keep the chart of accounts as the source of truth for:
   - account type
   - normal balance
   - statement line
   - cash flow category
5. Unknown or low-confidence transactions must go to suspense/account review, not silently to expenses.
6. AR, AP, inventory, payroll, fixed assets, debt, and tax should remain separate operational subledgers.
7. Statements and dashboards should be generated from the GL or database views, not hand-maintained totals.

## Primary commands

Run these before and after meaningful changes:

```bash
python -m compileall src
python -m pytest tests -q
python -m finance_automation.cli demo
python -m finance_automation.cli allocate
python -m finance_automation.cli statements --month 2026-07
python -m finance_automation.cli dashboard-export --month 2026-07
python -m finance_automation.cli invoice-html INV-0001
```

## Preferred implementation order

1. Keep current demo workflow passing.
2. Strengthen data validation.
3. Improve subledger-to-GL generation.
4. Add PostgreSQL integration tests if a test database is available.
5. Add period-close controls.
6. Add more dashboard and KPI exports.
7. Add API endpoints only after the accounting engine is stable.

## Code style

- Use clear names; prioritize auditability over cleverness.
- Add docstrings to business-critical functions.
- Keep calculations deterministic.
- Do not swallow exceptions silently in financial calculations.
- Add tests for any accounting logic change.
- Use Pandas for transformation logic and SQLAlchemy for database access.
- Avoid hardcoding company-specific names except demo/sample data.

## Files of interest

- `src/finance_automation/schema.py` — SQLite operational schema
- `src/finance_automation/allocation.py` — auto-classification engine
- `src/finance_automation/statements.py` — GL and financial statements
- `src/finance_automation/kpis.py` — executive and department health KPIs
- `src/finance_automation/forecasting.py` — forecast model
- `src/finance_automation/invoices.py` — invoice HTML generator
- `src/finance_automation/dashboard_app.py` — Streamlit dashboard
- `src/finance_automation/cli.py` — CLI commands

## Do not do

- Do not remove the SQLite demo path.
- Do not break the CLI commands.
- Do not replace the accounting model with a single spreadsheet-style flat table.
- Do not create financial statements directly from raw bank transactions without GL logic.
- Do not invent tax rules for a specific jurisdiction unless explicitly configured.
