#!/usr/bin/env bash
# Usage: ./deploy/export_from_railway.sh https://your-app.up.railway.app
# Saves the live game data (tasks, presets, roles) to wheel_backup.json
set -euo pipefail
URL="${1%/}"
curl -fsS "$URL/api/state/" -o wheel_backup.json
python3 -c "import json;s=json.load(open('wheel_backup.json'))['state'];print('Roles:',list(s['rolesData'].keys()));print('Bank tasks:',len(s['bankTasks']),'| Wheel tasks:',len(s['wheelTasks']),'| Presets:',len(s['presets']))"
echo "Saved wheel_backup.json - keep a copy somewhere safe."
