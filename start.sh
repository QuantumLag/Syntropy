#!/bin/sh
# Runs Syntropy on macOS or Linux: ./start.sh
set -e
cd "$(dirname "$0")"
[ -x .venv/bin/python ] || python3 -m venv .venv
if ! cmp -s requirements.txt .venv/installed.txt; then
    .venv/bin/python -m pip install -q -r requirements.txt
    cp requirements.txt .venv/installed.txt
fi
.venv/bin/python tools/web_app.py unpack
echo "Open http://localhost:8000"
exec .venv/bin/python -m uvicorn app.main:app --host 0.0.0.0 --port 8000 --no-server-header
