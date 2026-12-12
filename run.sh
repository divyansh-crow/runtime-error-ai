#!/usr/bin/env bash
# macOS / Linux. Needs Python 3.11 or newer.
set -e
cd "$(dirname "$0")/backend"
[ -x .venv/bin/python ] || python3 -m venv .venv
.venv/bin/python -m pip install --disable-pip-version-check -q -r requirements.txt
[ -f .env ] || cp .env.example .env
echo "RuntimeHospitals: open http://localhost:8000 in Chrome or Edge"
exec .venv/bin/python -m uvicorn main:app --host 127.0.0.1 --port 8000
