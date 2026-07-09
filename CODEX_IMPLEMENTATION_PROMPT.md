# Paste-ready prompt for Codex

You are working in the `finance_automation_python` repository.

## Objective

Productionize this automated finance/accounting system so that a business can input raw finance data and automatically generate:

1. Revenue and expense allocation
2. Double-entry general ledger
3. Income statement
4. Balance sheet
5. Cash flow statement
6. AR and AP aging
7. Inventory valuation and reorder alerts
8. Forecasts
9. Invoice HTML output
10. Executive KPI dashboard
11. Department health dashboard
12. Accountant exception reports
13. Management-pack Excel export

## Current repository

The project already contains:

- `src/finance_automation/config.py`
- `src/finance_automation/db.py`
- `src/finance_automation/schema.py`
- `src/finance_automation/etl.py`
- `src/finance_automation/allocation.py`
- `src/finance_automation/statements.py`
- `src/finance_automation/inventory.py`
- `src/finance_automation/kpis.py`
- `src/finance_automation/forecasting.py`
- `src/finance_automation/invoices.py`
- `src/finance_automation/exports.py`
- `src/finance_automation/sample_data.py`
- `src/finance_automation/dashboard_app.py`
- `src/finance_automation/cli.py`
- `tests/test_engine.py`

Read `AGENTS.md` before making changes.

## Must keep working

These commands must pass:

```bash
python -m compileall src
python -m pytest tests -q
python -m finance_automation.cli demo
python -m finance_automation.cli allocate
python -m finance_automation.cli statements --month 2026-07
python -m finance_automation.cli dashboard-export --month 2026-07
python -m finance_automation.cli invoice-html INV-0001
```

## Implementation tasks

### Task 1 — Strengthen GL logic

Improve `src/finance_automation/statements.py` so the general ledger includes:

- bank auto-allocation entries
- invoice issuance entries:
  - debit AR
  - credit revenue
  - credit output tax if applicable
- invoice payment entries:
  - debit bank
  - credit AR
- bill entries:
  - debit expense or inventory/asset
  - debit recoverable tax if applicable
  - credit AP
- bill payment entries:
  - debit AP
  - credit bank
- payroll entries:
  - debit gross pay expense
  - debit employer tax/benefits
  - credit bank for net pay
  - credit payroll liabilities
- loan payment entries:
  - debit loan principal liability
  - debit interest/fees expense
  - credit bank
- fixed asset depreciation:
  - debit depreciation expense
  - credit accumulated depreciation

Add a balancing check function:

```python
def validate_gl_balance(gl: pd.DataFrame) -> pd.DataFrame:
    ...
```

It should return source events where debit != credit.

### Task 2 — Add validation layer

Create `src/finance_automation/validation.py`.

Include validations for:

- missing account codes
- invalid account types
- unbalanced source events
- invoices without lines
- bills without lines
- negative inventory on hand
- raw bank transactions without allocation
- stale unpaid invoices
- stale unpaid bills
- suspense account transactions

Expose CLI command:

```bash
python -m finance_automation.cli validate
```

### Task 3 — Improve management pack

Improve `exports.py` so the management pack contains:

- Dashboard KPI
- Income Statement
- Balance Sheet
- Cash Flow
- Monthly Income Statement
- Trial Balance
- Department Health
- AR Aging
- AP Aging
- Inventory
- Reorder Alerts
- Allocation Exceptions
- Validation Exceptions
- Forecast
- GL Detail

Add formatting with freeze panes, currency columns, percent columns, filters, and reasonable column widths.

### Task 4 — Add configuration-driven allocation

Allow allocation rules to include:

- keyword pattern
- counterparty pattern
- amount range
- department
- account
- cash flow category
- confidence score
- review required flag

Maintain precedence:

1. manual mapping
2. highest-priority matching allocation rule
3. suspense account `9999`

### Task 5 — Add API layer

Create an optional FastAPI app under:

```text
src/finance_automation/api_app.py
```

Endpoints:

- `GET /health`
- `POST /demo`
- `POST /allocate`
- `GET /statements/income-statement?month=YYYY-MM`
- `GET /statements/balance-sheet?month=YYYY-MM`
- `GET /statements/cash-flow?month=YYYY-MM`
- `GET /dashboard/kpis?month=YYYY-MM`
- `GET /validation`
- `POST /exports/management-pack?month=YYYY-MM`

Add `fastapi` and `uvicorn` to requirements if needed.

### Task 6 — Tests

Add tests for:

- allocation priority
- suspense fallback
- GL balance validation
- invoice GL entries
- bill GL entries
- dashboard KPI calculation
- management pack export exists
- invoice HTML export exists

## Done criteria

The repo is done when:

1. Demo workflow runs end-to-end.
2. All tests pass.
3. Financial events balance by source.
4. Unknown transactions are flagged for review.
5. The management pack exports successfully.
6. Invoice HTML is generated successfully.
7. The dashboard can load from demo data.
8. README is updated with all commands.
