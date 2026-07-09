# Paste this into Codex for final cloud deployment

You are working in my integrated finance automation repository.

Goal: deploy the app so users can sign in through a public URL.

Repository structure:

- backend: FastAPI finance automation API
- frontend: React/Vite finance dashboard
- docker-compose.yml at root

The app already runs locally with:

Backend:
cd backend
pip install -r requirements.txt
pip install -e .
python -m finance_automation.cli demo
python -m finance_automation.cli allocate
uvicorn finance_automation.api_app:app --reload --host 0.0.0.0 --port 8000

Frontend:
cd frontend
npm install
npm run dev

Demo login:
admin@company.com
admin123

Your tasks:

1. Run backend tests and fix any issues.
2. Run frontend build and fix any issues.
3. Confirm frontend connects to backend with VITE_USE_MOCKS=false.
4. Add production deployment files for the platform I choose.
5. Replace demo auth with production-safe authentication or clearly mark it as demo-only.
6. Prepare final deployment instructions.

Do not remove local SQLite demo mode.
Do not remove mock mode from frontend.
Do not break Docker Compose.
