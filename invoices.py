from __future__ import annotations

from pathlib import Path

import pandas as pd
from jinja2 import Template
from sqlalchemy.engine import Engine

from .config import settings
from .db import read_sql


INVOICE_TEMPLATE = """
<!doctype html>
<html>
<head>
<meta charset="utf-8">
<title>Invoice {{ invoice.invoice_no }}</title>
<style>
body { font-family: Arial, sans-serif; margin: 40px; color: #222; }
.header { display: flex; justify-content: space-between; border-bottom: 3px solid #1f4e79; padding-bottom: 16px; }
h1 { color: #1f4e79; margin: 0; }
.meta { text-align: right; }
.section { margin-top: 24px; }
table { width: 100%; border-collapse: collapse; margin-top: 16px; }
th { background: #1f4e79; color: white; text-align: left; padding: 10px; }
td { border-bottom: 1px solid #ddd; padding: 10px; }
.total-box { float: right; width: 360px; margin-top: 20px; }
.total-row { display: flex; justify-content: space-between; padding: 8px 0; }
.grand-total { font-weight: bold; font-size: 1.2em; border-top: 2px solid #1f4e79; }
.footer { margin-top: 80px; color: #555; font-size: 0.9em; }
</style>
</head>
<body>
<div class="header">
  <div>
    <h1>INVOICE</h1>
    <p><strong>Your Company Name</strong><br>
    Finance Department<br>
    finance@example.com</p>
  </div>
  <div class="meta">
    <p><strong>Invoice No:</strong> {{ invoice.invoice_no }}<br>
    <strong>Invoice Date:</strong> {{ invoice.invoice_date }}<br>
    <strong>Due Date:</strong> {{ invoice.due_date }}<br>
    <strong>Status:</strong> {{ invoice.status }}</p>
  </div>
</div>

<div class="section">
  <strong>Bill To:</strong><br>
  {{ customer.customer_name }}<br>
  {{ customer.billing_address or "" }}<br>
  {{ customer.email or "" }}
</div>

<table>
  <thead>
    <tr>
      <th>#</th>
      <th>Description</th>
      <th>Qty</th>
      <th>Unit Price</th>
      <th>Discount %</th>
      <th>Tax %</th>
      <th>Total</th>
    </tr>
  </thead>
  <tbody>
  {% for line in lines %}
    <tr>
      <td>{{ line.line_no }}</td>
      <td>{{ line.description }}</td>
      <td>{{ "%.2f"|format(line.quantity) }}</td>
      <td>{{ "%.2f"|format(line.unit_price) }}</td>
      <td>{{ "%.2f"|format(line.discount_pct) }}</td>
      <td>{{ "%.2f"|format(line.tax_rate_pct) }}</td>
      <td>{{ "%.2f"|format(line.line_total) }}</td>
    </tr>
  {% endfor %}
  </tbody>
</table>

<div class="total-box">
  <div class="total-row"><span>Subtotal</span><span>{{ "%.2f"|format(totals.subtotal) }}</span></div>
  <div class="total-row"><span>Tax</span><span>{{ "%.2f"|format(totals.tax) }}</span></div>
  <div class="total-row grand-total"><span>Total</span><span>{{ "%.2f"|format(totals.total) }}</span></div>
  <div class="total-row"><span>Paid</span><span>{{ "%.2f"|format(totals.paid) }}</span></div>
  <div class="total-row"><span>Outstanding</span><span>{{ "%.2f"|format(totals.outstanding) }}</span></div>
</div>

<div style="clear: both;"></div>

<div class="footer">
  <p><strong>Payment Instructions:</strong> Please pay by bank transfer using the invoice number as reference.</p>
  <p>Thank you for your business.</p>
</div>
</body>
</html>
"""


def invoice_data(engine: Engine, invoice_no: str) -> dict:
    invoice_df = read_sql("SELECT * FROM invoices WHERE invoice_no = :invoice_no", engine, {"invoice_no": invoice_no})
    if invoice_df.empty:
        raise ValueError(f"Invoice not found: {invoice_no}")

    invoice = invoice_df.iloc[0].to_dict()
    customer_df = read_sql(
        "SELECT * FROM customers WHERE customer_code = :customer_code",
        engine,
        {"customer_code": invoice["customer_code"]},
    )
    customer = customer_df.iloc[0].to_dict() if not customer_df.empty else {"customer_name": invoice["customer_code"]}

    lines = read_sql(
        """
        SELECT *,
               ROUND((quantity * unit_price) * (1 - discount_pct / 100.0), 2) AS line_net,
               ROUND((quantity * unit_price) * (1 - discount_pct / 100.0) * tax_rate_pct / 100.0, 2) AS line_tax,
               ROUND((quantity * unit_price) * (1 - discount_pct / 100.0) * (1 + tax_rate_pct / 100.0), 2) AS line_total
        FROM invoice_lines
        WHERE invoice_no = :invoice_no
        ORDER BY line_no
        """,
        engine,
        {"invoice_no": invoice_no},
    )
    payments = read_sql(
        "SELECT COALESCE(SUM(amount), 0) AS paid FROM invoice_payments WHERE invoice_no = :invoice_no",
        engine,
        {"invoice_no": invoice_no},
    )

    subtotal = float(lines["line_net"].sum()) if not lines.empty else 0.0
    tax = float(lines["line_tax"].sum()) if not lines.empty else 0.0
    total = float(lines["line_total"].sum()) if not lines.empty else 0.0
    paid = float(payments.iloc[0]["paid"]) if not payments.empty else 0.0

    return {
        "invoice": invoice,
        "customer": customer,
        "lines": lines.to_dict("records"),
        "totals": {
            "subtotal": subtotal,
            "tax": tax,
            "total": total,
            "paid": paid,
            "outstanding": total - paid,
        },
    }


def render_invoice_html(engine: Engine, invoice_no: str, output_dir: str | Path | None = None) -> Path:
    data = invoice_data(engine, invoice_no)
    template = Template(INVOICE_TEMPLATE)
    html = template.render(**data)

    output_dir = Path(output_dir or settings.export_dir / "invoices")
    output_dir.mkdir(parents=True, exist_ok=True)
    path = output_dir / f"{invoice_no}.html"
    path.write_text(html, encoding="utf-8")
    return path
