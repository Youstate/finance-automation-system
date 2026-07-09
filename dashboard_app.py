from __future__ import annotations

import pandas as pd
import plotly.express as px
import streamlit as st

from finance_automation.db import get_engine
from finance_automation.inventory import inventory_on_hand, reorder_alerts
from finance_automation.kpis import dashboard_kpis, department_health
from finance_automation.statements import (
    ap_aging,
    ar_aging,
    balance_sheet,
    build_general_ledger,
    cash_flow,
    income_statement_monthly,
    trial_balance,
)

st.set_page_config(page_title="Finance Automation Dashboard", layout="wide")

st.title("Automated Finance & Accounting Dashboard")

engine = get_engine()
gl = build_general_ledger(engine)

if gl.empty:
    st.warning("No general ledger data available. Run init-db, import/demo, then allocate.")
    st.stop()

months = sorted(gl["period"].dropna().unique())
selected_month = st.sidebar.selectbox("Period", months, index=len(months) - 1 if months else 0)

kpi = dashboard_kpis(gl, month=selected_month)
col1, col2, col3, col4, col5 = st.columns(5)
col1.metric("Revenue", f"{kpi.get('revenue', 0):,.2f}")
col2.metric("Gross Profit", f"{kpi.get('gross_profit', 0):,.2f}")
col3.metric("Net Income", f"{kpi.get('net_income', 0):,.2f}")
gm = kpi.get("gross_margin_pct")
col4.metric("Gross Margin", "N/A" if gm is None else f"{gm:.2f}%")
col5.metric("Health", kpi.get("overall_health_status", "N/A"))

st.subheader("Monthly Income Statement Trend")
monthly_is = income_statement_monthly(gl)
if not monthly_is.empty:
    fig = px.line(monthly_is, x="period", y=["revenue", "gross_profit", "net_income"], markers=True)
    st.plotly_chart(fig, use_container_width=True)
    st.dataframe(monthly_is, use_container_width=True)

left, right = st.columns(2)

with left:
    st.subheader("Balance Sheet")
    st.dataframe(balance_sheet(gl, as_of_month=selected_month), use_container_width=True)

    st.subheader("AR Aging")
    st.dataframe(ar_aging(engine), use_container_width=True)

    st.subheader("Inventory")
    st.dataframe(inventory_on_hand(engine), use_container_width=True)

with right:
    st.subheader("Cash Flow")
    st.dataframe(cash_flow(gl, month=selected_month), use_container_width=True)

    st.subheader("AP Aging")
    st.dataframe(ap_aging(engine), use_container_width=True)

    st.subheader("Reorder Alerts")
    st.dataframe(reorder_alerts(engine), use_container_width=True)

st.subheader("Department Health")
st.dataframe(department_health(gl, month=selected_month), use_container_width=True)

st.subheader("Trial Balance")
st.dataframe(trial_balance(gl), use_container_width=True)
