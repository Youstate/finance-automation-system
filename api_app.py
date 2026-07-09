from __future__ import annotations

import os
from pathlib import Path
from typing import Any

import pandas as pd
from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

from .allocation import allocate_transactions, allocation_exceptions
from .config import settings
from .db import get_engine, read_sql
from .exports import export_management_pack
from .forecasting import forecast_income_statement
from .inventory import inventory_on_hand, reorder_alerts
from .sample_data import seed_demo_data
from .schema import init_sqlite_database
from .statements import (
    ap_aging,
    ar_aging,
    balance_sheet,
    build_general_ledger,
    cash_flow,
    income_statement,
    income_statement_monthly,
    trial_balance,
)
from .validation import validation_records


app = FastAPI(
    title="Finance Automation API",
    version="1.0.0",
    description="Backend API for automated accounting, statements, dashboards, validation, and exports.",
)

allowed_origins = os.getenv(
    "CORS_ALLOW_ORIGINS",
    "http://localhost:5173,http://127.0.0.1:5173,http://localhost:4173,http://127.0.0.1:4173",
).split(",")

app.add_middleware(
    CORSMiddleware,
    allow_origins=[origin.strip() for origin in allowed_origins if origin.strip()],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


class LoginRequest(BaseModel):
    email: str
    password: str


def engine():
    db = get_engine()
    init_sqlite_database(db)
    return db


def records(df: pd.DataFrame) -> list[dict[str, Any]]:
    if df is None or df.empty:
        return []
    cleaned = df.copy()
    cleaned = cleaned.replace({pd.NA: None})
    cleaned = cleaned.where(pd.notnull(cleaned), None)
    for col in cleaned.columns:
        if pd.api.types.is_datetime64_any_dtype(cleaned[col]):
            cleaned[col] = cleaned[col].dt.strftime("%Y-%m-%d")
    return cleaned.to_dict("records")


def one(df: pd.DataFrame) -> dict[str, Any]:
    recs = records(df)
    return recs[0] if recs else {}


@app.get("/health")
def health() -> dict[str, Any]:
    return {"status": "ok", "service": "finance-automation-api", "database_url": settings.database_url}


@app.post("/auth/login")
def login(payload: LoginRequest) -> dict[str, Any]:
    demo_email = os.getenv("DEMO_LOGIN_EMAIL", "admin@company.com")
    demo_password = os.getenv("DEMO_LOGIN_PASSWORD", "admin123")

    if payload.email == demo_email and payload.password == demo_password:
        return {
            "access_token": "demo-token",
            "token_type": "bearer",
            "user": {
                "email": demo_email,
                "name": "Finance Admin",
                "role": "CEO/CFO",
            },
        }

    raise HTTPException(status_code=401, detail="Invalid email or password")


@app.post("/demo")
def demo() -> dict[str, Any]:
    db = engine()
    seed_demo_data(db)
    allocate_transactions(db)
    return {"status": "demo seeded and allocated"}


@app.post("/allocate")
def allocate() -> dict[str, Any]:
    db = engine()
    out = allocate_transactions(db)
    return {"status": "allocated", "count": int(len(out))}


@app.get("/statements/income-statement")
def get_income_statement(month: str = Query(..., pattern=r"^\d{4}-\d{2}$")) -> list[dict[str, Any]]:
    gl = build_general_ledger(engine())
    return records(income_statement(gl, month=month))


@app.get("/statements/balance-sheet")
def get_balance_sheet(month: str = Query(..., pattern=r"^\d{4}-\d{2}$")) -> list[dict[str, Any]]:
    gl = build_general_ledger(engine())
    return records(balance_sheet(gl, as_of_month=month))


@app.get("/statements/cash-flow")
def get_cash_flow(month: str = Query(..., pattern=r"^\d{4}-\d{2}$")) -> list[dict[str, Any]]:
    gl = build_general_ledger(engine())
    return records(cash_flow(gl, month=month))


@app.get("/statements/monthly-income-statement")
def get_monthly_income_statement() -> list[dict[str, Any]]:
    gl = build_general_ledger(engine())
    return records(income_statement_monthly(gl))


@app.get("/statements/trial-balance")
def get_trial_balance() -> list[dict[str, Any]]:
    gl = build_general_ledger(engine())
    return records(trial_balance(gl))


@app.get("/dashboard/kpis")
def get_dashboard_kpis(month: str = Query(..., pattern=r"^\d{4}-\d{2}$")) -> dict[str, Any]:
    from .kpis import dashboard_kpis

    gl = build_general_ledger(engine())
    return dashboard_kpis(gl, month=month)


@app.get("/dashboard/department-health")
def get_department_health(month: str = Query(..., pattern=r"^\d{4}-\d{2}$")) -> list[dict[str, Any]]:
    from .kpis import department_health

    gl = build_general_ledger(engine())
    return records(department_health(gl, month=month))


@app.get("/transactions/allocated")
def get_allocated_transactions() -> list[dict[str, Any]]:
    db = engine()
    try:
        df = read_sql("SELECT * FROM allocated_transactions ORDER BY transaction_date DESC", db)
    except Exception:
        df = allocate_transactions(db)
    if df.empty:
        df = allocate_transactions(db)
    return records(df)


@app.get("/transactions/exceptions")
def get_transaction_exceptions() -> list[dict[str, Any]]:
    db = engine()
    try:
        df = allocation_exceptions(db)
    except Exception:
        allocate_transactions(db)
        df = allocation_exceptions(db)
    return records(df)


@app.get("/ar-aging")
def get_ar_aging() -> list[dict[str, Any]]:
    return records(ar_aging(engine()))


@app.get("/ap-aging")
def get_ap_aging() -> list[dict[str, Any]]:
    return records(ap_aging(engine()))


@app.get("/inventory")
def get_inventory() -> list[dict[str, Any]]:
    return records(inventory_on_hand(engine()))


@app.get("/inventory/reorder-alerts")
def get_reorder_alerts() -> list[dict[str, Any]]:
    return records(reorder_alerts(engine()))


@app.get("/forecast")
def get_forecast(months: int = Query(24, ge=1, le=120)) -> list[dict[str, Any]]:
    gl = build_general_ledger(engine())
    return records(forecast_income_statement(gl, months=months))


@app.get("/validation")
def get_validation() -> list[dict[str, Any]]:
    return validation_records(engine())


@app.get("/invoices")
def get_invoices() -> list[dict[str, Any]]:
    db = engine()
    df = read_sql(
        """
        SELECT
            i.invoice_no,
            i.customer_code,
            COALESCE(c.customer_name, i.customer_code) AS customer_name,
            i.invoice_date,
            i.due_date,
            COALESCE(SUM((il.quantity * il.unit_price) * (1 - il.discount_pct / 100.0) * (1 + il.tax_rate_pct / 100.0)),0) AS total_amount,
            COALESCE((SELECT SUM(ip.amount) FROM invoice_payments ip WHERE ip.invoice_no = i.invoice_no),0) AS paid_amount,
            COALESCE(SUM((il.quantity * il.unit_price) * (1 - il.discount_pct / 100.0) * (1 + il.tax_rate_pct / 100.0)),0)
              - COALESCE((SELECT SUM(ip.amount) FROM invoice_payments ip WHERE ip.invoice_no = i.invoice_no),0) AS outstanding_amount,
            i.status
        FROM invoices i
        LEFT JOIN customers c ON c.customer_code = i.customer_code
        LEFT JOIN invoice_lines il ON il.invoice_no = i.invoice_no
        GROUP BY i.invoice_no, i.customer_code, c.customer_name, i.invoice_date, i.due_date, i.status
        ORDER BY i.invoice_date DESC
        """,
        db,
    )
    return records(df)


@app.post("/exports/management-pack")
def post_management_pack(month: str = Query(..., pattern=r"^\d{4}-\d{2}$")) -> dict[str, Any]:
    db = engine()
    path = export_management_pack(db, month=month)
    return {"status": "exported", "path": str(path)}


@app.get("/debug/general-ledger")
def get_general_ledger() -> list[dict[str, Any]]:
    gl = build_general_ledger(engine())
    return records(gl)
