#!/usr/bin/env bash
# 2026-06-14  Start the beat-analysis sidecar.
#
# Assumes a virtual environment exists in ./venv.
# To set up:
#   python3 -m venv venv
#   source venv/bin/activate
#   pip install -r requirements.txt

cd "$(dirname "$0")" || exit 1

if [[ -f venv/bin/activate ]]; then
    source venv/bin/activate
fi

uvicorn app:app --host "${HOST:-127.0.0.1}" --port "${PORT:-8000}" --reload
