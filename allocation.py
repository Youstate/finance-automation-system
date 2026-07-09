from __future__ import annotations

import pandas as pd
from sqlalchemy.engine import Engine

from .db import read_sql, write_df


def _contains(value: object, pattern: object) -> bool:
    if pattern is None or pd.isna(pattern) or str(pattern).strip() == "":
        return True
    if value is None or pd.isna(value):
        return False
    return str(pattern).lower() in str(value).lower()


def load_inputs(engine: Engine) -> tuple[pd.DataFrame, pd.DataFrame, pd.DataFrame]:
    transactions = read_sql("SELECT * FROM raw_bank_transactions", engine)
    rules = read_sql("SELECT * FROM allocation_rules WHERE is_active = 1 ORDER BY rule_priority ASC, confidence_score DESC", engine)
    bank_accounts = read_sql("SELECT * FROM bank_accounts", engine)
    return transactions, rules, bank_accounts


def allocate_transactions(engine: Engine, replace: bool = True) -> pd.DataFrame:
    """Classify bank transactions using manual mapping first, then allocation rules."""
    tx, rules, bank_accounts = load_inputs(engine)
    if tx.empty:
        return pd.DataFrame()

    bank_lookup = bank_accounts.set_index("bank_account_id")["gl_account_code"].to_dict()
    allocated_rows = []

    for _, row in tx.iterrows():
        amount = float(row["amount"])
        direction = "INFLOW" if amount > 0 else "OUTFLOW"

        manual_account = row.get("manually_mapped_account_code")
        manual_dept = row.get("manually_mapped_department_code")

        match = None
        if pd.isna(manual_account) or str(manual_account).strip() == "":
            for _, rule in rules.iterrows():
                rule_direction = rule.get("transaction_direction", "ANY")
                if rule_direction not in ("ANY", direction):
                    continue

                min_abs = rule.get("min_abs_amount")
                max_abs = rule.get("max_abs_amount")
                if not pd.isna(min_abs) and abs(amount) < float(min_abs):
                    continue
                if not pd.isna(max_abs) and abs(amount) > float(max_abs):
                    continue

                desc_ok = _contains(row.get("description"), rule.get("keyword_pattern"))
                counterparty_ok = _contains(row.get("counterparty_name"), rule.get("counterparty_pattern"))
                if desc_ok and counterparty_ok:
                    match = rule
                    break

        if manual_account and not pd.isna(manual_account):
            mapped_account = str(manual_account)
            mapped_department = None if pd.isna(manual_dept) else manual_dept
            rule_name = "Manual Mapping"
            confidence = 100.0
            needs_review = 0
            cash_flow_category = "Operating"
        elif match is not None:
            mapped_account = match["mapped_account_code"]
            mapped_department = match.get("default_department_code")
            rule_name = match["rule_name"]
            confidence = float(match.get("confidence_score", 80))
            needs_review = int(match.get("requires_review", 0))
            cash_flow_category = match.get("cash_flow_category", "Operating")
        else:
            mapped_account = "9999"
            mapped_department = None
            rule_name = "No Rule Matched"
            confidence = 0.0
            needs_review = 1
            cash_flow_category = "Unclassified"

        bank_gl = bank_lookup.get(int(row["bank_account_id"]), "1010")

        allocated_rows.append(
            {
                "raw_transaction_id": int(row["raw_transaction_id"]),
                "transaction_date": row["transaction_date"],
                "description": row["description"],
                "counterparty_name": row.get("counterparty_name"),
                "reference_no": row.get("reference_no"),
                "amount": amount,
                "transaction_direction": direction,
                "bank_account_code": bank_gl,
                "mapped_account_code": mapped_account,
                "mapped_department_code": mapped_department,
                "cash_flow_category": cash_flow_category,
                "allocation_rule_name": rule_name,
                "confidence_score": confidence,
                "needs_review": needs_review,
                "review_status": row.get("review_status", "UNREVIEWED"),
            }
        )

    out = pd.DataFrame(allocated_rows)
    write_df(out, "allocated_transactions", engine=engine, if_exists="replace" if replace else "append")
    return out


def allocation_exceptions(engine: Engine) -> pd.DataFrame:
    return read_sql(
        """
        SELECT *
        FROM allocated_transactions
        WHERE needs_review = 1 OR confidence_score < 70 OR review_status = 'UNREVIEWED'
        ORDER BY transaction_date DESC
        """,
        engine,
    )
