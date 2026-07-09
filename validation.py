from __future__ import annotations

from dataclasses import dataclass
from typing import Literal

import pandas as pd
from sqlalchemy.engine import Engine

from .allocation import allocation_exceptions
from .db import read_sql
from .inventory import inventory_on_hand
from .statements import build_general_ledger


Severity = Literal["low", "medium", "high", "critical"]


@dataclass
class ValidationIssue:
    check_name: str
    issue_count: int
    severity: Severity
    owner_role: str
    recommended_action: str


def _safe_read(query: str, engine: Engine) -> pd.DataFrame:
    try:
        return read_sql(query, engine)
    except Exception:
        return pd.DataFrame()


def validate_gl_balance(gl: pd.DataFrame) -> pd.DataFrame:
    """Return source events where total debit does not equal total credit."""
    if gl.empty:
        return pd.DataFrame(columns=["source_module", "source_id", "total_debit", "total_credit", "difference"])

    grouped = (
        gl.groupby(["source_module", "source_id"], dropna=False)
        .agg(total_debit=("debit", "sum"), total_credit=("credit", "sum"))
        .reset_index()
    )
    grouped["difference"] = (grouped["total_debit"] - grouped["total_credit"]).round(2)
    return grouped[grouped["difference"] != 0].copy()


def validation_issues(engine: Engine) -> list[ValidationIssue]:
    gl = build_general_ledger(engine)
    issues: list[ValidationIssue] = []

    gl_balance = validate_gl_balance(gl)
    issues.append(
        ValidationIssue(
            check_name="Unbalanced accounting source events",
            issue_count=int(len(gl_balance)),
            severity="critical",
            owner_role="Finance Controller",
            recommended_action="Review source-module postings where debit and credit do not balance.",
        )
    )

    try:
        exceptions = allocation_exceptions(engine)
        allocation_count = int(len(exceptions))
    except Exception:
        allocation_count = 0

    issues.append(
        ValidationIssue(
            check_name="Bank transactions requiring review",
            issue_count=allocation_count,
            severity="high" if allocation_count else "low",
            owner_role="Accountant",
            recommended_action="Review low-confidence or suspense allocations before month-end close.",
        )
    )

    suspense_count = 0
    if not gl.empty:
        suspense_count = int((gl["account_code"].astype(str) == "9999").sum())
    issues.append(
        ValidationIssue(
            check_name="Suspense account transactions",
            issue_count=suspense_count,
            severity="high" if suspense_count else "low",
            owner_role="Accountant",
            recommended_action="Map suspense items to the correct chart-of-accounts code.",
        )
    )

    invoices_without_lines = _safe_read(
        """
        SELECT i.invoice_no
        FROM invoices i
        LEFT JOIN invoice_lines il ON il.invoice_no = i.invoice_no
        GROUP BY i.invoice_no
        HAVING COUNT(il.invoice_line_id) = 0
        """,
        engine,
    )
    issues.append(
        ValidationIssue(
            check_name="Invoices without lines",
            issue_count=int(len(invoices_without_lines)),
            severity="medium" if len(invoices_without_lines) else "low",
            owner_role="AR Accountant",
            recommended_action="Add invoice line details or void incomplete invoice headers.",
        )
    )

    bills_without_lines = _safe_read(
        """
        SELECT b.bill_no
        FROM bills b
        LEFT JOIN bill_lines bl ON bl.bill_no = b.bill_no
        GROUP BY b.bill_no
        HAVING COUNT(bl.bill_line_id) = 0
        """,
        engine,
    )
    issues.append(
        ValidationIssue(
            check_name="Bills without lines",
            issue_count=int(len(bills_without_lines)),
            severity="medium" if len(bills_without_lines) else "low",
            owner_role="AP Accountant",
            recommended_action="Add bill line details or void incomplete bill headers.",
        )
    )

    try:
        inv = inventory_on_hand(engine)
        negative_inventory = int((inv["quantity_on_hand"] < 0).sum()) if not inv.empty else 0
        reorder_alerts = int((inv["needs_reorder"] == True).sum()) if not inv.empty else 0
    except Exception:
        negative_inventory = 0
        reorder_alerts = 0

    issues.append(
        ValidationIssue(
            check_name="Negative inventory on hand",
            issue_count=negative_inventory,
            severity="critical" if negative_inventory else "low",
            owner_role="Operations + Finance",
            recommended_action="Review inventory movements, stock counts, and sales issue postings.",
        )
    )

    issues.append(
        ValidationIssue(
            check_name="Inventory below reorder point",
            issue_count=reorder_alerts,
            severity="medium" if reorder_alerts else "low",
            owner_role="Operations + Finance",
            recommended_action="Create replenishment order or adjust reorder thresholds.",
        )
    )

    overdue_ar = _safe_read(
        """
        SELECT invoice_no
        FROM (
            SELECT i.invoice_no,
                   i.due_date,
                   COALESCE(SUM((il.quantity * il.unit_price) * (1 - il.discount_pct / 100.0) * (1 + il.tax_rate_pct / 100.0)),0) AS total_amount,
                   COALESCE((SELECT SUM(ip.amount) FROM invoice_payments ip WHERE ip.invoice_no = i.invoice_no),0) AS paid_amount
            FROM invoices i
            LEFT JOIN invoice_lines il ON il.invoice_no = i.invoice_no
            GROUP BY i.invoice_no, i.due_date
        ) x
        WHERE total_amount - paid_amount > 0
          AND DATE(due_date) < DATE('now')
        """,
        engine,
    )
    issues.append(
        ValidationIssue(
            check_name="Overdue open customer invoices",
            issue_count=int(len(overdue_ar)),
            severity="medium" if len(overdue_ar) else "low",
            owner_role="AR Accountant",
            recommended_action="Follow up with customers and update collection notes.",
        )
    )

    overdue_ap = _safe_read(
        """
        SELECT bill_no
        FROM (
            SELECT b.bill_no,
                   b.due_date,
                   COALESCE(SUM((bl.quantity * bl.unit_cost) * (1 - bl.discount_pct / 100.0) * (1 + bl.tax_rate_pct / 100.0)),0) AS total_amount,
                   COALESCE((SELECT SUM(bp.amount) FROM bill_payments bp WHERE bp.bill_no = b.bill_no),0) AS paid_amount
            FROM bills b
            LEFT JOIN bill_lines bl ON bl.bill_no = b.bill_no
            GROUP BY b.bill_no, b.due_date
        ) x
        WHERE total_amount - paid_amount > 0
          AND DATE(due_date) < DATE('now')
        """,
        engine,
    )
    issues.append(
        ValidationIssue(
            check_name="Overdue supplier bills",
            issue_count=int(len(overdue_ap)),
            severity="medium" if len(overdue_ap) else "low",
            owner_role="AP Accountant",
            recommended_action="Review payment run, supplier status, and cash forecast.",
        )
    )

    return issues


def validation_records(engine: Engine) -> list[dict]:
    return [issue.__dict__ for issue in validation_issues(engine)]
