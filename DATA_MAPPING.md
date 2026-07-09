# Data Mapping Guide

## Raw bank transaction columns

| Column | Required | Description |
|---|---:|---|
| `bank_account_id` | Yes | Bank account key |
| `transaction_date` | Yes | Bank posting date |
| `description` | Yes | Bank transaction narrative |
| `counterparty_name` | No | Merchant, customer, supplier, processor |
| `reference_no` | No | Bank/payment reference |
| `amount` | Yes | Positive for inflow, negative for outflow |
| `currency_code` | No | Defaults to USD |
| `manually_mapped_account_code` | No | Overrides allocation rules |
| `manually_mapped_department_code` | No | Overrides rule department |

## Allocation rule columns

| Column | Purpose |
|---|---|
| `rule_name` | Human-readable rule |
| `rule_priority` | Lower number wins |
| `transaction_direction` | `INFLOW`, `OUTFLOW`, or `ANY` |
| `keyword_pattern` | Match against description |
| `counterparty_pattern` | Match against counterparty |
| `min_abs_amount` | Minimum absolute amount |
| `max_abs_amount` | Maximum absolute amount |
| `mapped_account_code` | Chart of accounts code |
| `default_department_code` | Department assignment |
| `cash_flow_category` | Operating, Investing, Financing, NonCash, Unclassified |
| `confidence_score` | 0–100 |
| `requires_review` | 1 if accountant review is required |

## Allocation precedence

1. Manual mapping
2. Active allocation rule by priority and confidence
3. Suspense account `9999`

## Required chart of accounts columns

| Column | Purpose |
|---|---|
| `account_code` | Unique account code |
| `account_name` | Account name |
| `account_type` | Asset, Liability, Equity, Revenue, COGS, Expense |
| `normal_balance` | Debit or Credit |
| `statement_line` | Financial statement grouping |
| `cash_flow_category` | Operating, Investing, Financing, NonCash, Unclassified |
