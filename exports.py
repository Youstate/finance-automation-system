from __future__ import annotations

from pathlib import Path

import pandas as pd
from sqlalchemy.engine import Engine

from .allocation import allocation_exceptions
from .config import settings
from .forecasting import forecast_income_statement
from .inventory import inventory_on_hand, reorder_alerts
from .kpis import dashboard_kpis, department_health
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


def export_management_pack(engine: Engine, month: str | None = None, output_path: str | Path | None = None) -> Path:
    gl = build_general_ledger(engine)
    output_path = Path(output_path or settings.export_dir / f"management_pack_{month or 'latest'}.xlsx")
    output_path.parent.mkdir(parents=True, exist_ok=True)

    kpi = pd.DataFrame([dashboard_kpis(gl, month=month)])
    with pd.ExcelWriter(output_path, engine="openpyxl") as writer:
        kpi.to_excel(writer, sheet_name="Dashboard KPI", index=False)
        income_statement(gl, month=month).to_excel(writer, sheet_name="Income Statement", index=False)
        balance_sheet(gl, as_of_month=month).to_excel(writer, sheet_name="Balance Sheet", index=False)
        cash_flow(gl, month=month).to_excel(writer, sheet_name="Cash Flow", index=False)
        income_statement_monthly(gl).to_excel(writer, sheet_name="Monthly IS", index=False)
        trial_balance(gl).to_excel(writer, sheet_name="Trial Balance", index=False)
        department_health(gl, month=month).to_excel(writer, sheet_name="Department Health", index=False)
        ar_aging(engine).to_excel(writer, sheet_name="AR Aging", index=False)
        ap_aging(engine).to_excel(writer, sheet_name="AP Aging", index=False)
        inventory_on_hand(engine).to_excel(writer, sheet_name="Inventory", index=False)
        reorder_alerts(engine).to_excel(writer, sheet_name="Reorder Alerts", index=False)
        allocation_exceptions(engine).to_excel(writer, sheet_name="Allocation Exceptions", index=False)
        forecast_income_statement(gl).to_excel(writer, sheet_name="Forecast", index=False)
    return output_path
