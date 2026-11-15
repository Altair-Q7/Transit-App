#!/bin/sh
set -eu
alembic upgrade head
if [ "${ENABLE_DEMO_ACCOUNTS:-false}" = "true" ]; then
  python -m app.cli.seed_demo
fi
exec uvicorn app.main:app --host 0.0.0.0 --port "${PORT:-8000}" --proxy-headers --forwarded-allow-ips="${FORWARDED_ALLOW_IPS:-127.0.0.1}"
