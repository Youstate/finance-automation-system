FROM python:3.11-slim

WORKDIR /app

ENV PYTHONDONTWRITEBYTECODE=1
ENV PYTHONUNBUFFERED=1
ENV DATABASE_URL=sqlite:////app/data/finance_automation.db
ENV EXPORT_DIR=/app/exports
ENV CORS_ALLOW_ORIGINS=http://localhost:5173,http://127.0.0.1:5173,http://localhost:4173,http://127.0.0.1:4173

COPY requirements.txt pyproject.toml ./
RUN pip install --no-cache-dir --upgrade pip \
    && pip install --no-cache-dir -r requirements.txt \
    && pip install --no-cache-dir -e .

COPY . .

RUN mkdir -p /app/data /app/exports
RUN python -m compileall src

EXPOSE 8000

CMD ["uvicorn", "finance_automation.api_app:app", "--host", "0.0.0.0", "--port", "8000"]
