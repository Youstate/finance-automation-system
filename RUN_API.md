# Run the Backend API

## Windows / Mac / Linux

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

Install:

```bash
pip install -r requirements.txt
pip install -e .
```

Start API:

```bash
uvicorn finance_automation.api_app:app --reload --host 0.0.0.0 --port 8000
```

Open:

```text
http://localhost:8000/docs
```

Demo login:

```text
admin@company.com
admin123
```
