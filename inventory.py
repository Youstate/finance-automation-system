from __future__ import annotations

import pandas as pd
from sqlalchemy.engine import Engine

from .db import read_sql


def inventory_on_hand(engine: Engine) -> pd.DataFrame:
    try:
        tx = read_sql("SELECT * FROM inventory_transactions", engine)
        products = read_sql("SELECT * FROM products", engine)
    except Exception:
        return pd.DataFrame()

    if tx.empty:
        return pd.DataFrame()

    tx["inventory_value"] = tx["quantity"] * tx["unit_cost"]
    grouped = (
        tx.groupby(["warehouse_code", "sku"], as_index=False)
        .agg(quantity_on_hand=("quantity", "sum"), inventory_value=("inventory_value", "sum"))
    )
    grouped["average_unit_cost"] = grouped["inventory_value"] / grouped["quantity_on_hand"].replace(0, pd.NA)
    out = grouped.merge(
        products[["sku", "product_name", "product_category", "reorder_point", "reorder_quantity"]],
        on="sku",
        how="left",
    )
    out["needs_reorder"] = out["quantity_on_hand"] <= out["reorder_point"].fillna(0)
    return out.sort_values(["needs_reorder", "sku"], ascending=[False, True])


def reorder_alerts(engine: Engine) -> pd.DataFrame:
    inv = inventory_on_hand(engine)
    if inv.empty:
        return inv
    return inv[inv["needs_reorder"] == True].copy()
