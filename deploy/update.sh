#!/usr/bin/env bash
# Pulls the current branch from GitHub; if anything changed, installs deps, migrates and restarts.
set -euo pipefail
cd "$(dirname "$0")/.."
BRANCH="$(git rev-parse --abbrev-ref HEAD)"   # follows whichever branch is checked out
git fetch -q origin "$BRANCH"
if [ "$(git rev-parse HEAD)" = "$(git rev-parse "origin/$BRANCH")" ]; then exit 0; fi
cp "$(grep ^DB_PATH .env | cut -d= -f2)" "$(grep ^DB_PATH .env | cut -d= -f2).before-update" 2>/dev/null || true
git merge -q --ff-only "origin/$BRANCH"
set -a; . ./.env; set +a
.venv/bin/pip install -q -r requirements.txt
.venv/bin/python manage.py migrate --noinput
.venv/bin/python manage.py collectstatic --noinput > /dev/null
sudo systemctl restart wheelgame
echo "Updated to $(git rev-parse --short HEAD)"
