from __future__ import annotations

from pathlib import Path
from typing import Any

import pandas as pd
from sqlalchemy import create_engine, text
from sqlalchemy.engine import Engine

from .config import settings


def get_engine(database_url: str | None = None) -> Engine:
    """Create a SQLAlchemy engine."""
    url = database_url or settings.database_url
    connect_args: dict[str, Any] = {}
    if url.startswith("sqlite"):
        connect_args = {"check_same_thread": False}
    return create_engine(url, future=True, connect_args=connect_args)


def execute_sql(sql: str, engine: Engine | None = None) -> None:
    engine = engine or get_engine()
    with engine.begin() as conn:
        for statement in [s.strip() for s in sql.split(";") if s.strip()]:
            conn.execute(text(statement))


def read_table(table_name: str, engine: Engine | None = None, schema: str | None = None) -> pd.DataFrame:
    engine = engine or get_engine()
    return pd.read_sql_table(table_name, engine, schema=schema)


def read_sql(query: str, engine: Engine | None = None, params: dict[str, Any] | None = None) -> pd.DataFrame:
    engine = engine or get_engine()
    return pd.read_sql_query(text(query), engine, params=params or {})


def write_df(
    df: pd.DataFrame,
    table_name: str,
    engine: Engine | None = None,
    if_exists: str = "append",
    schema: str | None = None,
) -> None:
    engine = engine or get_engine()
    df.to_sql(table_name, engine, if_exists=if_exists, index=False, schema=schema)


def table_exists(table_name: str, engine: Engine | None = None) -> bool:
    engine = engine or get_engine()
    with engine.begin() as conn:
        dialect = engine.dialect.name
        if dialect == "sqlite":
            q = text("SELECT name FROM sqlite_master WHERE type='table' AND name=:table")
        else:
            q = text(
                "SELECT table_name AS name FROM information_schema.tables "
                "WHERE table_schema IN ('public','finance') AND table_name=:table"
            )
        return conn.execute(q, {"table": table_name}).first() is not None


def load_sql_file(path: str | Path, engine: Engine | None = None) -> None:
    sql = Path(path).read_text(encoding="utf-8")
    execute_sql(sql, engine=engine)
