from __future__ import annotations

import pandas as pd

from .statements import balance_sheet, cash_flow, income_statement_monthly


def dashboard_kpis(gl: pd.DataFrame, month: str | None = None) -> dict:
    if gl.empty:
        return {
            "revenue": 0,
            "gross_profit": 0,
            "net_income": 0,
            "gross_margin_pct": None,
            "net_margin_pct": None,
            "net_cash_change": 0,
            "overall_health_status": "No Data",
        }

    monthly = income_statement_monthly(gl)
    if month:
        period = pd.to_datetime(month).to_period("M").to_timestamp().date().isoformat()
        row = monthly[monthly["period"] == period]
    else:
        row = monthly.tail(1)

    if row.empty:
        return {"overall_health_status": "No Data"}

    row = row.iloc[0].to_dict()
    revenue = float(row.get("revenue", 0))
    gross_profit = float(row.get("gross_profit", 0))
    net_income = float(row.get("net_income", 0))

    cf = cash_flow(gl, month=month)
    net_cash = 0.0
    if not cf.empty:
        ncc = cf.loc[cf["cash_flow_category"] == "Net Cash Change", "cash_change"]
        if not ncc.empty:
            net_cash = float(ncc.iloc[0])

    gross_margin = None if revenue == 0 else gross_profit / revenue * 100
    net_margin = None if revenue == 0 else net_income / revenue * 100

    if net_income < 0 and net_cash < 0:
        health = "Profitability and Cash Risk"
    elif net_cash < 0:
        health = "Cash Flow Risk"
    elif net_income < 0:
        health = "Profitability Risk"
    else:
        health = "Healthy"

    return {
        "period": row.get("period"),
        "revenue": round(revenue, 2),
        "gross_profit": round(gross_profit, 2),
        "net_income": round(net_income, 2),
        "gross_margin_pct": None if gross_margin is None else round(gross_margin, 2),
        "net_margin_pct": None if net_margin is None else round(net_margin, 2),
        "net_cash_change": round(net_cash, 2),
        "overall_health_status": health,
    }


def department_health(gl: pd.DataFrame, month: str | None = None) -> pd.DataFrame:
    if gl.empty or "department_code" not in gl.columns:
        return pd.DataFrame()

    data = gl.copy()
    if month:
        period = pd.to_datetime(month).to_period("M").to_timestamp().date().isoformat()
        data = data[data["period"] == period]

    rows = []
    for department, grp in data.groupby("department_code", dropna=False):
        revenue = grp.loc[grp["account_type"] == "Revenue", "credit"].sum() - grp.loc[grp["account_type"] == "Revenue", "debit"].sum()
        cogs = grp.loc[grp["account_type"] == "COGS", "debit"].sum() - grp.loc[grp["account_type"] == "COGS", "credit"].sum()
        expenses = grp.loc[grp["account_type"] == "Expense", "debit"].sum() - grp.loc[grp["account_type"] == "Expense", "credit"].sum()
        contribution = revenue - cogs - expenses
        margin = None if revenue == 0 else contribution / revenue * 100

        if revenue == 0 and expenses > 0:
            status = "Cost Center"
        elif contribution < 0:
            status = "Needs Review"
        else:
            status = "Healthy"

        rows.append(
            {
                "department_code": department if pd.notna(department) else "UNASSIGNED",
                "revenue": round(revenue, 2),
                "cogs": round(cogs, 2),
                "expenses": round(expenses, 2),
                "contribution_profit": round(contribution, 2),
                "contribution_margin_pct": None if margin is None else round(margin, 2),
                "department_health_status": status,
            }
        )

    return pd.DataFrame(rows).sort_values("department_code")
