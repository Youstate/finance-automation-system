from __future__ import annotations

import numpy as np
import pandas as pd
from sqlalchemy.engine import Engine

from .db import read_sql
from .utils import month_start


def _safe_read(query: str, engine: Engine) -> pd.DataFrame:
    try:
        return read_sql(query, engine)
    except Exception:
        return pd.DataFrame()


def _account_lookup(engine: Engine) -> pd.DataFrame:
    coa = read_sql("SELECT * FROM chart_of_accounts", engine)
    required = {"account_code", "account_name", "account_type", "normal_balance", "statement_line", "cash_flow_category"}
    missing = required - set(coa.columns)
    if missing:
        raise ValueError(f"chart_of_accounts missing columns: {missing}")
    return coa


def build_general_ledger(engine: Engine) -> pd.DataFrame:
    """Build a double-entry general ledger from allocated transactions and subledgers."""
    coa = _account_lookup(engine)
    gl_rows: list[dict] = []

    allocated = _safe_read("SELECT * FROM allocated_transactions", engine)
    if not allocated.empty:
        for _, r in allocated.iterrows():
            amount = float(r["amount"])
            abs_amount = abs(amount)
            transaction_date = pd.to_datetime(r["transaction_date"]).date().isoformat()
            period = month_start(transaction_date).date().isoformat()

            # Bank side.
            gl_rows.append(
                {
                    "source_module": "BANK_AUTO",
                    "source_id": r["raw_transaction_id"],
                    "entry_date": transaction_date,
                    "period": period,
                    "account_code": r["bank_account_code"],
                    "department_code": r.get("mapped_department_code"),
                    "debit": abs_amount if amount > 0 else 0.0,
                    "credit": abs_amount if amount < 0 else 0.0,
                    "memo": f"Bank side: {r['description']}",
                    "cash_flow_category": r.get("cash_flow_category", "Operating"),
                }
            )

            # Allocation side.
            gl_rows.append(
                {
                    "source_module": "BANK_AUTO",
                    "source_id": r["raw_transaction_id"],
                    "entry_date": transaction_date,
                    "period": period,
                    "account_code": r["mapped_account_code"],
                    "department_code": r.get("mapped_department_code"),
                    "debit": abs_amount if amount < 0 else 0.0,
                    "credit": abs_amount if amount > 0 else 0.0,
                    "memo": f"Allocated side: {r.get('allocation_rule_name')} - {r['description']}",
                    "cash_flow_category": r.get("cash_flow_category", "Operating"),
                }
            )

    gl = pd.DataFrame(gl_rows)
    if gl.empty:
        return pd.DataFrame(
            columns=[
                "source_module",
                "source_id",
                "entry_date",
                "period",
                "account_code",
                "department_code",
                "debit",
                "credit",
                "memo",
                "cash_flow_category",
                "account_name",
                "account_type",
                "statement_line",
            ]
        )

    gl = gl.merge(
        coa[["account_code", "account_name", "account_type", "statement_line"]],
        on="account_code",
        how="left",
    )
    gl["net_debit"] = gl["debit"] - gl["credit"]
    gl["net_credit"] = gl["credit"] - gl["debit"]
    return gl


def income_statement(gl: pd.DataFrame, month: str | None = None) -> pd.DataFrame:
    if gl.empty:
        return pd.DataFrame()

    data = gl.copy()
    if month:
        target_period = pd.to_datetime(month).to_period("M").to_timestamp().date().isoformat()
        data = data[data["period"] == target_period]

    revenue = data.loc[data["account_type"] == "Revenue", "credit"].sum() - data.loc[data["account_type"] == "Revenue", "debit"].sum()
    cogs = data.loc[data["account_type"] == "COGS", "debit"].sum() - data.loc[data["account_type"] == "COGS", "credit"].sum()
    expenses = data.loc[data["account_type"] == "Expense", "debit"].sum() - data.loc[data["account_type"] == "Expense", "credit"].sum()
    gross_profit = revenue - cogs
    net_income = gross_profit - expenses

    rows = [
        ("Revenue", revenue),
        ("Cost of Goods Sold", -cogs),
        ("Gross Profit", gross_profit),
        ("Operating / Other Expenses", -expenses),
        ("Net Income", net_income),
    ]
    return pd.DataFrame(rows, columns=["line_item", "amount"])


def income_statement_monthly(gl: pd.DataFrame) -> pd.DataFrame:
    if gl.empty:
        return pd.DataFrame()

    grouped = []
    for period, data in gl.groupby("period"):
        revenue = data.loc[data["account_type"] == "Revenue", "credit"].sum() - data.loc[data["account_type"] == "Revenue", "debit"].sum()
        cogs = data.loc[data["account_type"] == "COGS", "debit"].sum() - data.loc[data["account_type"] == "COGS", "credit"].sum()
        expense = data.loc[data["account_type"] == "Expense", "debit"].sum() - data.loc[data["account_type"] == "Expense", "credit"].sum()
        gross_profit = revenue - cogs
        net_income = gross_profit - expense
        grouped.append(
            {
                "period": period,
                "revenue": round(revenue, 2),
                "cogs": round(cogs, 2),
                "gross_profit": round(gross_profit, 2),
                "expenses": round(expense, 2),
                "net_income": round(net_income, 2),
            }
        )
    return pd.DataFrame(grouped).sort_values("period")


def balance_sheet(gl: pd.DataFrame, as_of_month: str | None = None) -> pd.DataFrame:
    if gl.empty:
        return pd.DataFrame()

    data = gl.copy()
    if as_of_month:
        as_of_period = pd.to_datetime(as_of_month).to_period("M").to_timestamp()
        data = data[pd.to_datetime(data["period"]) <= as_of_period]

    assets = data.loc[data["account_type"] == "Asset", "debit"].sum() - data.loc[data["account_type"] == "Asset", "credit"].sum()
    liabilities = data.loc[data["account_type"] == "Liability", "credit"].sum() - data.loc[data["account_type"] == "Liability", "debit"].sum()
    equity = data.loc[data["account_type"] == "Equity", "credit"].sum() - data.loc[data["account_type"] == "Equity", "debit"].sum()
    retained = (
        data.loc[data["account_type"] == "Revenue", "credit"].sum()
        - data.loc[data["account_type"] == "Revenue", "debit"].sum()
        - data.loc[data["account_type"].isin(["COGS", "Expense"]), "debit"].sum()
        + data.loc[data["account_type"].isin(["COGS", "Expense"]), "credit"].sum()
    )
    total_equity = equity + retained
    balance_check = assets - liabilities - total_equity

    rows = [
        ("Assets", assets),
        ("Liabilities", liabilities),
        ("Equity", equity),
        ("Retained Earnings / Current Profit", retained),
        ("Total Equity", total_equity),
        ("Balance Check Difference", balance_check),
    ]
    return pd.DataFrame(rows, columns=["line_item", "amount"])


def cash_flow(gl: pd.DataFrame, month: str | None = None) -> pd.DataFrame:
    if gl.empty:
        return pd.DataFrame()

    cash_accounts = set(
        gl.loc[
            gl["account_name"].str.contains("bank|cash", case=False, na=False)
            | gl["statement_line"].str.contains("cash", case=False, na=False),
            "account_code",
        ]
    )
    data = gl[gl["account_code"].isin(cash_accounts)].copy()

    if month:
        target_period = pd.to_datetime(month).to_period("M").to_timestamp().date().isoformat()
        data = data[data["period"] == target_period]

    data["cash_change"] = data["debit"] - data["credit"]
    grouped = data.groupby("cash_flow_category")["cash_change"].sum().reset_index()
    if grouped.empty:
        grouped = pd.DataFrame(columns=["cash_flow_category", "cash_change"])

    total = pd.DataFrame([{"cash_flow_category": "Net Cash Change", "cash_change": grouped["cash_change"].sum() if not grouped.empty else 0}])
    return pd.concat([grouped, total], ignore_index=True)


def trial_balance(gl: pd.DataFrame) -> pd.DataFrame:
    if gl.empty:
        return pd.DataFrame()
    tb = gl.groupby(["account_code", "account_name", "account_type"], as_index=False)[["debit", "credit"]].sum()
    tb["difference"] = tb["debit"] - tb["credit"]
    return tb.sort_values("account_code")


def ar_aging(engine: Engine) -> pd.DataFrame:
    invoices = _safe_read(
        """
        SELECT i.invoice_no, i.customer_code, i.invoice_date, i.due_date, i.status,
               COALESCE(SUM((il.quantity * il.unit_price) * (1 - il.discount_pct / 100.0) * (1 + il.tax_rate_pct / 100.0)),0) AS total_amount
        FROM invoices i
        LEFT JOIN invoice_lines il ON il.invoice_no = i.invoice_no
        GROUP BY i.invoice_no, i.customer_code, i.invoice_date, i.due_date, i.status
        """,
        engine,
    )
    payments = _safe_read("SELECT invoice_no, SUM(amount) AS paid_amount FROM invoice_payments GROUP BY invoice_no", engine)
    if invoices.empty:
        return pd.DataFrame()
    out = invoices.merge(payments, on="invoice_no", how="left")
    out["paid_amount"] = out["paid_amount"].fillna(0)
    out["outstanding_amount"] = out["total_amount"] - out["paid_amount"]
    out["due_date"] = pd.to_datetime(out["due_date"])
    out["days_overdue"] = (pd.Timestamp.today().normalize() - out["due_date"]).dt.days.clip(lower=0)
    out["aging_bucket"] = pd.cut(
        out["days_overdue"],
        bins=[-1, 0, 30, 60, 90, np.inf],
        labels=["Current", "1-30", "31-60", "61-90", "90+"],
    )
    return out[out["outstanding_amount"] > 0].sort_values("days_overdue", ascending=False)


def ap_aging(engine: Engine) -> pd.DataFrame:
    bills = _safe_read(
        """
        SELECT b.bill_no, b.supplier_code, b.bill_date, b.due_date, b.status,
               COALESCE(SUM((bl.quantity * bl.unit_cost) * (1 - bl.discount_pct / 100.0) * (1 + bl.tax_rate_pct / 100.0)),0) AS total_amount
        FROM bills b
        LEFT JOIN bill_lines bl ON bl.bill_no = b.bill_no
        GROUP BY b.bill_no, b.supplier_code, b.bill_date, b.due_date, b.status
        """,
        engine,
    )
    payments = _safe_read("SELECT bill_no, SUM(amount) AS paid_amount FROM bill_payments GROUP BY bill_no", engine)
    if bills.empty:
        return pd.DataFrame()
    out = bills.merge(payments, on="bill_no", how="left")
    out["paid_amount"] = out["paid_amount"].fillna(0)
    out["outstanding_amount"] = out["total_amount"] - out["paid_amount"]
    out["due_date"] = pd.to_datetime(out["due_date"])
    out["days_overdue"] = (pd.Timestamp.today().normalize() - out["due_date"]).dt.days.clip(lower=0)
    out["aging_bucket"] = pd.cut(
        out["days_overdue"],
        bins=[-1, 0, 30, 60, 90, np.inf],
        labels=["Current", "1-30", "31-60", "61-90", "90+"],
    )
    return out[out["outstanding_amount"] > 0].sort_values("days_overdue", ascending=False)
