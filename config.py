from __future__ import annotations

import os
from dataclasses import dataclass
from pathlib import Path

from dotenv import load_dotenv


load_dotenv()


@dataclass(frozen=True)
class Settings:
    database_url: str = os.getenv("DATABASE_URL", "sqlite:///finance_automation.db")
    base_currency: str = os.getenv("BASE_CURRENCY", "USD")
    export_dir: Path = Path(os.getenv("EXPORT_DIR", "exports"))

    @property
    def is_sqlite(self) -> bool:
        return self.database_url.startswith("sqlite")


settings = Settings()
settings.export_dir.mkdir(parents=True, exist_ok=True)
