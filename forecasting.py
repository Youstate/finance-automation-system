from __future__ import annotations

import pandas as pd

from .statements import income_statement_monthly


def forecast_income_statement(
    gl: pd.DataFrame,
    months: int = 24,
    monthly_revenue_growth_pct: float = 2.0,
    gross_margin_pct: float = 55.0,
    monthly_opex_growth_pct: float = 1.0,
    monthly_capex_amount: float = 0.0,
    monthly_debt_payment: float = 0.0,
) -> pd.DataFrame:
    """Create a simple driver-based forecast from the latest actual month."""
    actual = income_statement_monthly(gl)
    if actual.empty:
        start = pd.Timestamp.today().to_period("M").to_timestamp()
        base_revenue = base_opex = 0.0
    else:
        latest = actual.sort_values("period").tail(1).iloc[0]
        start = pd.to_datetime(latest["period"])
        base_revenue = float(latest["revenue"])
        base_opex = float(latest["expenses"])

    rows = []
    for month_no in range(1, months + 1):
        forecast_month = start + pd.DateOffset(months=month_no)
        revenue = base_revenue * ((1 + monthly_revenue_growth_pct / 100) ** month_no)
        cogs = revenue * (1 - gross_margin_pct / 100)
        gross_profit = revenue - cogs
        opex = base_opex * ((1 + monthly_opex_growth_pct / 100) ** month_no)
        net_income = gross_profit - opex
        net_cash_after_capex_debt = net_income - monthly_capex_amount - monthly_debt_payment

        rows.append(
            {
                "forecast_month": forecast_month.date().isoformat(),
                "month_no": month_no,
                "forecast_revenue": round(revenue, 2),
                "forecast_cogs": round(cogs, 2),
                "forecast_gross_profit": round(gross_profit, 2),
                "forecast_opex": round(opex, 2),
                "forecast_net_income": round(net_income, 2),
                "forecast_capex": round(monthly_capex_amount, 2),
                "forecast_debt_payment": round(monthly_debt_payment, 2),
                "forecast_net_cash_after_capex_debt": round(net_cash_after_capex_debt, 2),
            }
        )
    return pd.DataFrame(rows)
