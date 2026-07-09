from finance_automation.allocation import allocate_transactions
from finance_automation.db import get_engine
from finance_automation.exports import export_management_pack
from finance_automation.invoices import render_invoice_html
from finance_automation.sample_data import seed_demo_data
from finance_automation.statements import build_general_ledger, income_statement

engine = get_engine("sqlite:///finance_automation_demo.db")

seed_demo_data(engine)
allocate_transactions(engine)

gl = build_general_ledger(engine)
print(income_statement(gl, month="2026-07"))

pack = export_management_pack(engine, month="2026-07", output_path="exports/demo_management_pack.xlsx")
invoice = render_invoice_html(engine, "INV-0001")

print(f"Management pack: {pack}")
print(f"Invoice: {invoice}")
