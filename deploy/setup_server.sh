#!/usr/bin/env bash
# One-time setup on the Ubuntu home server. Run from inside the cloned repo:
#   cd ~/apps/spin_the_wheel_game && bash deploy/setup_server.sh
set -euo pipefail
APP_DIR="$(pwd)"
DATA_DIR="$HOME/apps/wheel-data"
USER_NAME="$(whoami)"
PORT=8088

sudo apt-get update -y
sudo apt-get install -y python3-venv python3-pip git curl

mkdir -p "$DATA_DIR"
python3 -m venv .venv
.venv/bin/pip install --upgrade pip
.venv/bin/pip install -r requirements.txt

# Settings file (kept out of git by .gitignore)
if [ ! -f .env ]; then
  cat > .env <<ENV
SECRET_KEY=$(python3 -c 'import secrets;print(secrets.token_urlsafe(50))')
DEBUG=False
ALLOWED_HOSTS=localhost,127.0.0.1,ubuntulab.local,ubuntulab,$(hostname -I | awk '{print $1}')
DB_PATH=$DATA_DIR/db.sqlite3
ENV
fi

set -a; . ./.env; set +a
.venv/bin/python manage.py migrate --noinput
.venv/bin/python manage.py collectstatic --noinput

# Service: starts on boot, restarts if it crashes
sudo tee /etc/systemd/system/wheelgame.service > /dev/null <<UNIT
[Unit]
Description=Spin the Wheel game
After=network-online.target

[Service]
User=$USER_NAME
WorkingDirectory=$APP_DIR
EnvironmentFile=$APP_DIR/.env
ExecStart=$APP_DIR/.venv/bin/gunicorn backend.wsgi --bind 0.0.0.0:$PORT --workers 2
Restart=always

[Install]
WantedBy=multi-user.target
UNIT

# Auto-update: every 5 min, pull GitHub main and restart only if code changed
sudo tee /etc/systemd/system/wheelgame-update.service > /dev/null <<UNIT
[Unit]
Description=Pull latest Spin the Wheel code from GitHub

[Service]
Type=oneshot
User=$USER_NAME
WorkingDirectory=$APP_DIR
ExecStart=$APP_DIR/deploy/update.sh
UNIT
sudo tee /etc/systemd/system/wheelgame-update.timer > /dev/null <<UNIT
[Unit]
Description=Check GitHub for Spin the Wheel updates every 5 minutes

[Timer]
OnBootSec=2min
OnUnitActiveSec=5min

[Install]
WantedBy=timers.target
UNIT

# Let the update job restart the game without a password prompt
echo "$USER_NAME ALL=(root) NOPASSWD: /bin/systemctl restart wheelgame, /usr/bin/systemctl restart wheelgame" \
  | sudo tee /etc/sudoers.d/wheelgame > /dev/null
sudo chmod 440 /etc/sudoers.d/wheelgame

# Nightly database backup at 03:30, keeps 14 days
( crontab -l 2>/dev/null | grep -v wheel-data/backups ; \
  echo "30 3 * * * mkdir -p $DATA_DIR/backups && sqlite3 $DATA_DIR/db.sqlite3 \".backup $DATA_DIR/backups/db-\$(date +\\%F).sqlite3\" && find $DATA_DIR/backups -mtime +14 -delete" ) | crontab -
sudo apt-get install -y sqlite3

# Allow the game port on the home network if the firewall is on
if sudo ufw status | grep -q "Status: active"; then sudo ufw allow from 192.168.0.0/16 to any port $PORT proto tcp; fi

chmod +x deploy/*.sh
sudo systemctl daemon-reload
sudo systemctl enable --now wheelgame wheelgame-update.timer
sleep 2
curl -fsS http://localhost:$PORT/api/health/ && echo
echo "Done. Play at http://ubuntulab.local:$PORT or http://$(hostname -I | awk '{print $1}'):$PORT"
