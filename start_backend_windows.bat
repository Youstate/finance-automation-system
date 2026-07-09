@echo off
cd backend
if not exist .venv (
  python -m venv .venv
)
call .venv\Scripts\activate
pip install -r requirements.txt
pip install -e .
python -m finance_automation.cli demo
python -m finance_automation.cli allocate
uvicorn finance_automation.api_app:app --reload --host 0.0.0.0 --port 8000
pause
