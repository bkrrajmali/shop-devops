#!/usr/bin/env bash
set -e
cd "$(dirname "$0")/services"
[ -d .venv ] || python3 -m venv .venv
.venv/bin/pip install -q -r orders/requirements.txt -r requirements-dev.txt
for s in products orders payments; do (cd "$s" && ../.venv/bin/python -m pytest -q); done
