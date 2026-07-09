# START HERE — Finance Automation Final Integrated Package

This is the integrated version of your finance automation system.

It includes:

```text
backend/   FastAPI + Python accounting automation engine
frontend/  React + TypeScript web dashboard with sign-in
```

## Demo sign-in

```text
Email:    admin@company.com
Password: admin123
```

## What this package does

After running it, you get a web app with:

- Sign-in page
- Executive dashboard
- Income statement
- Balance sheet
- Cash flow
- Transaction allocation review
- Invoices and AR/AP aging
- Inventory and reorder alerts
- Forecast
- Department health
- Validation controls
- Management-pack export

---

# Option A — Easiest developer run

Open two terminals.

## Terminal 1 — Backend

```bash
cd backend
python -m venv .venv
```

Windows:

```bash
.venv\Scripts\activate
```

Mac/Linux:

```bash
source .venv/bin/activate
```

Install and run:

```bash
pip install -r requirements.txt
pip install -e .
python -m finance_automation.cli demo
python -m finance_automation.cli allocate
uvicorn finance_automation.api_app:app --reload --host 0.0.0.0 --port 8000
```

Backend opens at:

```text
http://localhost:8000/docs
```

## Terminal 2 — Frontend

```bash
cd frontend
npm install
copy .env.example .env
npm run dev
```

If you are on Mac/Linux, use:

```bash
cp .env.example .env
```

Frontend opens at:

```text
http://localhost:5173
```

Sign in with:

```text
admin@company.com
admin123
```

---

# Option B — Docker run

From the main folder:

```bash
docker compose up --build
```

Open:

```text
http://localhost:5173
```

---

# Important

This package is ready to run locally or give to Codex/developer.

It is not yet deployed to a public cloud domain. To make it publicly accessible with real users, deploy it to:

- Render / Railway / Fly.io / AWS / Azure / GCP for backend
- Vercel / Netlify / Cloudflare Pages / AWS S3+CloudFront for frontend
- PostgreSQL database for production data

For production, replace the demo sign-in with real authentication.
