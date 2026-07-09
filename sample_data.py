from __future__ import annotations

import pandas as pd
from sqlalchemy.engine import Engine

from .db import execute_sql, write_df
from .schema import init_sqlite_database


def seed_demo_data(engine: Engine) -> None:
    """Seed a complete demo dataset while preserving table schemas."""
    init_sqlite_database(engine)

    # Clear only transaction/demo master tables. Keep chart of accounts, departments,
    # bank accounts, and allocation rules created by init_sqlite_database.
    execute_sql(
        """
        DELETE FROM allocated_transactions;
        DELETE FROM raw_bank_transactions;
        DELETE FROM customers;
        DELETE FROM suppliers;
        DELETE FROM products;
        DELETE FROM invoices;
        DELETE FROM invoice_lines;
        DELETE FROM invoice_payments;
        DELETE FROM bills;
        DELETE FROM bill_lines;
        DELETE FROM bill_payments;
        DELETE FROM inventory_transactions;
        DELETE FROM payroll_lines;
        DELETE FROM fixed_assets;
        DELETE FROM loans;
        DELETE FROM loan_payments;
        """,
        engine=engine,
    )

    customers = pd.DataFrame(
        [
            {
                "customer_code": "CUST-001",
                "customer_name": "Alpha Trading",
                "email": "accounts@alpha.example",
                "billing_address": "Business District",
                "payment_terms_days": 30,
            },
            {
                "customer_code": "CUST-002",
                "customer_name": "Beta Services",
                "email": "finance@beta.example",
                "billing_address": "Main Street",
                "payment_terms_days": 15,
            },
        ]
    )
    suppliers = pd.DataFrame(
        [
            {"supplier_code": "SUP-001", "supplier_name": "Meta Ads", "payment_terms_days": 0},
            {"supplier_code": "SUP-002", "supplier_name": "Office Landlord", "payment_terms_days": 0},
            {"supplier_code": "SUP-003", "supplier_name": "Software Vendor", "payment_terms_days": 0},
        ]
    )
    products = pd.DataFrame(
        [
            {
                "sku": "SKU-001",
                "product_name": "Product A",
                "product_category": "Core",
                "product_type": "INVENTORY",
                "standard_cost": 30,
                "list_price": 100,
                "reorder_point": 20,
                "reorder_quantity": 100,
            },
            {
                "sku": "SERV-001",
                "product_name": "Consulting Service",
                "product_category": "Services",
                "product_type": "SERVICE",
                "standard_cost": 0,
                "list_price": 500,
                "reorder_point": 0,
                "reorder_quantity": 0,
                "revenue_account_code": "4100",
            },
        ]
    )
    raw_bank_transactions = pd.DataFrame(
        [
            {
                "bank_account_id": 1,
                "transaction_date": "2026-07-01",
                "description": "Stripe payout July sales",
                "counterparty_name": "Stripe",
                "reference_no": "ST-001",
                "amount": 15000,
                "currency_code": "USD",
            },
            {
                "bank_account_id": 1,
                "transaction_date": "2026-07-02",
                "description": "Google Ads campaign spend",
                "counterparty_name": "Google",
                "reference_no": "GA-001",
                "amount": -1800,
                "currency_code": "USD",
            },
            {
                "bank_account_id": 1,
                "transaction_date": "2026-07-03",
                "description": "Office rent July",
                "counterparty_name": "Office Landlord",
                "reference_no": "RENT-001",
                "amount": -2500,
                "currency_code": "USD",
            },
            {
                "bank_account_id": 1,
                "transaction_date": "2026-07-04",
                "description": "Software subscription CRM",
                "counterparty_name": "SaaS Vendor",
                "reference_no": "SUB-001",
                "amount": -450,
                "currency_code": "USD",
            },
            {
                "bank_account_id": 1,
                "transaction_date": "2026-07-05",
                "description": "Payroll July",
                "counterparty_name": "Payroll Provider",
                "reference_no": "PAY-001",
                "amount": -5200,
                "currency_code": "USD",
            },
        ]
    )
    invoices = pd.DataFrame(
        [
            {
                "invoice_no": "INV-0001",
                "customer_code": "CUST-001",
                "invoice_date": "2026-07-01",
                "due_date": "2026-07-31",
                "department_code": "SALES",
                "currency_code": "USD",
                "status": "ISSUED",
            }
        ]
    )
    invoice_lines = pd.DataFrame(
        [
            {
                "invoice_no": "INV-0001",
                "line_no": 1,
                "sku": "SKU-001",
                "description": "Product A",
                "quantity": 50,
                "unit_price": 100,
                "discount_pct": 0,
                "tax_rate_pct": 0,
                "revenue_account_code": "4000",
                "department_code": "SALES",
            },
            {
                "invoice_no": "INV-0001",
                "line_no": 2,
                "sku": "SERV-001",
                "description": "Consulting Service",
                "quantity": 10,
                "unit_price": 500,
                "discount_pct": 0,
                "tax_rate_pct": 0,
                "revenue_account_code": "4100",
                "department_code": "SALES",
            },
        ]
    )
    inventory_tx = pd.DataFrame(
        [
            {
                "transaction_date": "2026-07-01",
                "warehouse_code": "MAIN",
                "sku": "SKU-001",
                "transaction_type": "OPENING",
                "quantity": 75,
                "unit_cost": 30,
            },
            {
                "transaction_date": "2026-07-02",
                "warehouse_code": "MAIN",
                "sku": "SKU-001",
                "transaction_type": "SALE_ISSUE",
                "quantity": -50,
                "unit_cost": 30,
                "reference_type": "INVOICE",
                "reference_no": "INV-0001",
            },
        ]
    )

    write_df(customers, "customers", engine, if_exists="append")
    write_df(suppliers, "suppliers", engine, if_exists="append")
    write_df(products, "products", engine, if_exists="append")
    write_df(raw_bank_transactions, "raw_bank_transactions", engine, if_exists="append")
    write_df(invoices, "invoices", engine, if_exists="append")
    write_df(invoice_lines, "invoice_lines", engine, if_exists="append")
    write_df(inventory_tx, "inventory_transactions", engine, if_exists="append")
