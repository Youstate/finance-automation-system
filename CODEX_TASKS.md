# Codex Task Backlog

## Phase 1 — Stabilize accounting core

- [ ] Add `validate_gl_balance`
- [ ] Extend GL to include invoices
- [ ] Extend GL to include bills
- [ ] Extend GL to include payroll
- [ ] Extend GL to include debt
- [ ] Extend GL to include fixed asset depreciation
- [ ] Add statement tests

## Phase 2 — Improve controls

- [ ] Add `validation.py`
- [ ] Add CLI command `validate`
- [ ] Add suspense account exception report
- [ ] Add missing-account validation
- [ ] Add invoice-without-lines validation
- [ ] Add bill-without-lines validation
- [ ] Add negative inventory validation
- [ ] Add overdue AR/AP validations

## Phase 3 — Strengthen exports

- [ ] Add validation exceptions to management pack
- [ ] Add GL detail sheet
- [ ] Format currency columns
- [ ] Format percentage columns
- [ ] Add freeze panes
- [ ] Add filters
- [ ] Autosize columns

## Phase 4 — API and dashboard

- [ ] Add FastAPI app
- [ ] Add health endpoint
- [ ] Add allocation endpoint
- [ ] Add statements endpoints
- [ ] Add KPI endpoint
- [ ] Add export endpoint
- [ ] Add Streamlit data-quality tab

## Phase 5 — Production readiness

- [ ] Add Dockerfile
- [ ] Add docker-compose with PostgreSQL
- [ ] Add GitHub Actions CI
- [ ] Add pre-commit config
- [ ] Add logging
- [ ] Add environment variable validation
- [ ] Add PostgreSQL test path
