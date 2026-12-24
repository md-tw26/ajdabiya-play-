#!/bin/bash
# Starts the AjdabiyaPlay server on this computer (macOS and Linux).
# The first time it prepares everything by itself (needs the internet).
set -e
cd "$(dirname "$0")/backend"
export PYTHONUTF8=1

if [ ! -x .venv/bin/python ]; then
  command -v python3 >/dev/null || { echo "Install Python 3.11 or newer first: https://www.python.org/downloads/"; exit 1; }
  python3 -c 'import sys; sys.exit(sys.version_info < (3, 11))' || { echo "Python 3.11 or newer is needed: https://www.python.org/downloads/"; exit 1; }
  echo "Preparing the server for the first time. This takes a few minutes..."
  python3 -m venv .venv
fi

if ! cmp -s requirements-dev.txt .venv/installed-dev.txt || ! cmp -s requirements.txt .venv/installed.txt; then
  echo "Installing the packages..."
  .venv/bin/python -m pip install --disable-pip-version-check --quiet -r requirements-dev.txt
  cp requirements-dev.txt .venv/installed-dev.txt
  cp requirements.txt .venv/installed.txt
fi

[ -f .env ] || cp .env.example .env
echo "Starting the server..."
exec .venv/bin/python manage.py dev "$@"
