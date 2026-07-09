from __future__ import annotations

from pathlib import Path
from typing import Optional

import typer
from rich.console import Console
from rich.table import Table

from .allocation import allocate_transactions, allocation_exceptions
from .config import settings
from .db import get_engine
from .etl import import_csv, import_excel_workbook
from .exports import export_management_pack
from .forecasting import forecast_income_statement
from .invoices import render_invoice_html
from .sample_data import seed_demo_data
from .schema import init_sqlite_database
from .statements import (
    balance_sheet,
    build_general_ledger,
    cash_flow,
    income_statement,
    income_statement_monthly,
    trial_balance,
)

app = typer.Typer(help="Automated finance/accounting system CLI.")
console = Console()


def print_df(df, title: str, max_rows: int = 20) -> None:
    console.rule(title)
    if df is None or df.empty:
        console.print("[yellow]No data.[/yellow]")
        return

    display = df.head(max_rows)
    table = Table(show_header=True, header_style="bold blue")
    for col in display.columns:
        table.add_column(str(col))
    for _, row in display.iterrows():
        table.add_row(*[str(row[col]) for col in display.columns])
    console.print(table)
    if len(df) > max_rows:
        console.print(f"[dim]Showing {max_rows} of {len(df)} rows.[/dim]")


@app.command("init-db")
def init_db() -> None:
    """Create local operational tables."""
    engine = get_engine()
    if not settings.is_sqlite:
        console.print("[yellow]This init-db command creates SQLite-compatible operational tables.")
        console.print("For PostgreSQL production, run the generated PostgreSQL SQL file first.[/yellow]")
    init_sqlite_database(engine)
    console.print("[green]Database initialized.[/green]")


@app.command("demo")
def demo() -> None:
    """Create demo data in the configured database."""
    engine = get_engine()
    seed_demo_data(engine)
    console.print("[green]Demo data created.[/green]")


@app.command("import-excel")
def import_excel(path: Path, replace: bool = False) -> None:
    """Import finance workbook sheets into matching database tables."""
    engine = get_engine()
    result = import_excel_workbook(path, engine=engine, if_exists="replace" if replace else "append")
    if not result:
        console.print("[yellow]No recognized sheets were imported.[/yellow]")
    else:
        console.print("[green]Imported sheets:[/green]")
        for table, rows in result.items():
            console.print(f"  - {table}: {rows} rows")


@app.command("import-csv")
def import_csv_command(path: Path, table: str, replace: bool = False) -> None:
    """Import one CSV into a target table."""
    engine = get_engine()
    count = import_csv(path, table, engine=engine, if_exists="replace" if replace else "append")
    console.print(f"[green]Imported {count} rows into {table}.[/green]")


@app.command("allocate")
def allocate() -> None:
    """Auto-classify revenue and expense transactions."""
    engine = get_engine()
    out = allocate_transactions(engine)
    print_df(out, "Allocated Transactions")
    exceptions = allocation_exceptions(engine)
    console.print(f"[yellow]Allocation exceptions requiring accountant review: {len(exceptions)}[/yellow]")


@app.command("statements")
def statements(month: Optional[str] = typer.Option(None, help="Month in YYYY-MM format.")) -> None:
    """Generate income statement, balance sheet, cash flow, and trial balance."""
    engine = get_engine()
    gl = build_general_ledger(engine)
    print_df(income_statement(gl, month=month), "Income Statement")
    print_df(balance_sheet(gl, as_of_month=month), "Balance Sheet")
    print_df(cash_flow(gl, month=month), "Cash Flow")
    print_df(trial_balance(gl), "Trial Balance")


@app.command("monthly-is")
def monthly_is() -> None:
    """Show monthly income statement trend."""
    engine = get_engine()
    gl = build_general_ledger(engine)
    print_df(income_statement_monthly(gl), "Monthly Income Statement", max_rows=60)


@app.command("forecast")
def forecast(
    months: int = typer.Option(24, help="Forecast horizon in months."),
    revenue_growth: float = typer.Option(2.0, help="Monthly revenue growth percentage."),
    gross_margin: float = typer.Option(55.0, help="Gross margin percentage."),
    opex_growth: float = typer.Option(1.0, help="Monthly opex growth percentage."),
    capex: float = typer.Option(0.0, help="Monthly capex amount."),
    debt_payment: float = typer.Option(0.0, help="Monthly debt payment amount."),
) -> None:
    """Generate a driver-based forecast from latest actuals."""
    engine = get_engine()
    gl = build_general_ledger(engine)
    fc = forecast_income_statement(
        gl,
        months=months,
        monthly_revenue_growth_pct=revenue_growth,
        gross_margin_pct=gross_margin,
        monthly_opex_growth_pct=opex_growth,
        monthly_capex_amount=capex,
        monthly_debt_payment=debt_payment,
    )
    print_df(fc, "Forecast", max_rows=months)


@app.command("dashboard-export")
def dashboard_export(month: Optional[str] = typer.Option(None, help="Month in YYYY-MM format.")) -> None:
    """Export an Excel management pack for executives/accountants."""
    engine = get_engine()
    path = export_management_pack(engine, month=month)
    console.print(f"[green]Exported management pack:[/green] {path}")


@app.command("invoice-html")
def invoice_html(invoice_no: str) -> None:
    """Generate a printable HTML invoice."""
    engine = get_engine()
    path = render_invoice_html(engine, invoice_no)
    console.print(f"[green]Invoice generated:[/green] {path}")


if __name__ == "__main__":
    app()
