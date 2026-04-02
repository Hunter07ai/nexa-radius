#!/usr/bin/env bash
set -uo pipefail

PI_HOST="103.186.196.158"
PI_USER="pi"
PI_PASS="kush1234"
TARGET_CHAT="595581258"
CHANNEL="telegram"
STAMP=$(date '+%Y-%m-%d %H:%M:%S %Z')

SSH_CMD="sshpass -p '$PI_PASS' ssh -p 22 -o StrictHostKeyChecking=no -o ConnectTimeout=15 $PI_USER@$PI_HOST"

REPORT=$(sshpass -p "$PI_PASS" ssh -p 22 -o StrictHostKeyChecking=no -o ConnectTimeout=15 "$PI_USER@$PI_HOST" '
  echo "🏠 Home Pi Health Report";
  echo "Time: $(date "+%Y-%m-%d %H:%M:%S %Z")";
  echo "Host: $(hostname)";
  echo "IP: $(hostname -I | awk "{print \$1}")";
  echo "";
  echo "=== Uptime & Load ===";
  uptime;
  echo "";
  echo "=== Memory ===";
  free -h;
  echo "";
  echo "=== Disk (/) ===";
  df -h /;
  echo "";
  echo "=== CPU Temp ===";
  (vcgencmd measure_temp 2>/dev/null || echo "temp check unavailable");
  echo "";
  echo "=== Top CPU Process ===";
  ps -eo comm,%cpu,%mem --sort=-%cpu | head -n 6;
' 2>&1)

if [[ $? -eq 0 ]]; then
  /usr/bin/openclaw message send \
    --channel "$CHANNEL" \
    --target "$TARGET_CHAT" \
    --message "$REPORT"
else
  /usr/bin/openclaw message send \
    --channel "$CHANNEL" \
    --target "$TARGET_CHAT" \
    --message "⚠️ Home Pi health check failed at $STAMP. Could not connect to $PI_HOST."
fi
