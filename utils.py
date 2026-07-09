from __future__ import annotations

import re
from pathlib import Path

import pandas as pd


def clean_column_name(name: str) -> str:
    name = str(name).strip().lower()
    name = re.sub(r"[^a-z0-9]+", "_", name)
    return name.strip("_")


def normalize_columns(df: pd.DataFrame) -> pd.DataFrame:
    out = df.copy()
    out.columns = [clean_column_name(c) for c in out.columns]
    return out


def month_start(value) -> pd.Timestamp:
    return pd.to_datetime(value).to_period("M").to_timestamp()


def ensure_export_dir(path: str | Path) -> Path:
    p = Path(path)
    p.mkdir(parents=True, exist_ok=True)
    return p


def safe_div(numerator, denominator):
    if denominator is None or denominator == 0:
        return None
    return numerator / denominator
