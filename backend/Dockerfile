FROM python:3.12-slim AS base
WORKDIR /app
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
RUN useradd --create-home --uid 1000 sarathy && mkdir -p /data && chown -R sarathy:sarathy /app /data
USER sarathy
EXPOSE 8000

FROM base AS test
USER root
RUN pip install --no-cache-dir pytest==9.2.0
USER sarathy
CMD ["python", "-m", "pytest", "-q"]

FROM base AS runtime
CMD ["sh", "ops/start.sh"]
