# Paste-ready Codex prompt for frontend

You are working in the `finance_automation_frontend` repository.

## Objective

Improve and productionize the React/TypeScript frontend for the Automated Finance & Accounting system.

## Must preserve

- Vite + React + TypeScript structure
- Mock-data mode using `VITE_USE_MOCKS=true`
- API mode using `VITE_API_BASE_URL`
- Dashboard, statements, transactions, invoices, inventory, forecast, departments, controls, reports, settings pages
- Centralized API client in `src/lib/api.ts`
- Centralized formatting in `src/lib/format.ts`

## Required commands

```bash
npm install
npm run typecheck
npm run build
```

## Next implementation tasks

1. Add authentication shell:
   - login screen
   - role-based menu visibility
   - roles: CEO, CFO, Accountant, Department Head, AR/AP, Operations
2. Add edit/approve actions:
   - approve allocation
   - remap account
   - remap department
   - mark issue resolved
3. Add better charts:
   - cash runway
   - AR aging buckets
   - AP aging buckets
   - department margin chart
   - inventory valuation by category
4. Add invoice preview modal:
   - fetch HTML invoice
   - print/download action
5. Add management pack export status:
   - request export
   - poll job status if backend supports it
6. Add tests:
   - page render tests
   - API mock tests
   - formatting tests
7. Add production security:
   - JWT bearer token handling
   - 401/403 handling
   - logout
