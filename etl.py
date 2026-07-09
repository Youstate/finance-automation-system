from __future__ import annotations

from pathlib import Path

import pandas as pd
from rich.console import Console
from sqlalchemy.engine import Engine

from .db import write_df
from .utils import normalize_columns

console = Console()


SHEET_TO_TABLE = {
    "chart of accounts": "chart_of_accounts",
    "coa": "chart_of_accounts",
    "allocation rules": "allocation_rules",
    "transactions input": "raw_bank_transactions",
    "bank transactions": "raw_bank_transactions",
    "sales input": "invoices",
    "expense input": "bills",
    "customers": "customers",
    "suppliers": "suppliers",
    "products": "products",
    "inventory": "inventory_transactions",
    "payroll": "payroll_lines",
    "fixed assets": "fixed_assets",
    "debt": "loans",
    "invoice log": "invoices",
}


COLUMN_ALIASES = {
    "date": "transaction_date",
    "transaction date": "transaction_date",
    "bank date": "transaction_date",
    "memo": "description",
    "narration": "description",
    "details": "description",
    "merchant": "counterparty_name",
    "supplier": "counterparty_name",
    "customer": "counterparty_name",
    "value": "amount",
    "debit_credit_amount": "amount",
    "bank account": "bank_account_id",
    "bank_account": "bank_account_id",
    "account": "manually_mapped_account_code",
    "department": "manually_mapped_department_code",
    "invoice number": "invoice_no",
    "bill number": "bill_no",
}


def normalize_aliases(df: pd.DataFrame) -> pd.DataFrame:
    df = normalize_columns(df)
    alias_map = {k.replace(" ", "_"): v for k, v in COLUMN_ALIASES.items()}
    rename = {}
    for col in df.columns:
        if col in alias_map:
            rename[col] = alias_map[col]
    return df.rename(columns=rename)


def import_excel_workbook(path: str | Path, engine: Engine, if_exists: str = "append") -> dict[str, int]:
    """Import known sheets from the finance workbook into operational tables."""
    path = Path(path)
    if not path.exists():
        raise FileNotFoundError(path)

    excel = pd.ExcelFile(path)
    imported: dict[str, int] = {}

    for sheet in excel.sheet_names:
        target = SHEET_TO_TABLE.get(sheet.strip().lower())
        if not target:
            continue

        df = pd.read_excel(path, sheet_name=sheet)
        df = normalize_aliases(df)
        df = df.dropna(how="all")
        if df.empty:
            continue

        if target == "raw_bank_transactions" and "bank_account_id" not in df.columns:
            df["bank_account_id"] = 1

        if target == "raw_bank_transactions" and "currency_code" not in df.columns:
            df["currency_code"] = "USD"

        write_df(df, target, engine=engine, if_exists=if_exists)
        imported[target] = imported.get(target, 0) + len(df)

    return imported


def import_csv(path: str | Path, table_name: str, engine: Engine, if_exists: str = "append") -> int:
    path = Path(path)
    df = pd.read_csv(path)
    df = normalize_aliases(df)
    write_df(df, table_name, engine=engine, if_exists=if_exists)
    return len(df)
