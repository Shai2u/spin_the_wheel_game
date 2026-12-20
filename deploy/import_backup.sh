#!/usr/bin/env bash
# Usage: ./deploy/import_backup.sh wheel_backup.json [http://localhost:8088]
# Loads a backup made by export_from_railway.sh into the running home-server app.
set -euo pipefail
FILE="$1"; URL="${2:-http://localhost:8088}"
python3 -c "import json,sys;print(json.dumps(json.load(open(sys.argv[1]))['state']))" "$FILE" \
  | curl -fsS -X POST -H 'Content-Type: application/json' --data-binary @- "$URL/api/state/" > /dev/null
curl -fsS "$URL/api/state/" | python3 -c "import json,sys;s=json.load(sys.stdin)['state'];print('Now on server - roles:',list(s['rolesData'].keys()),'| presets:',len(s['presets']))"
