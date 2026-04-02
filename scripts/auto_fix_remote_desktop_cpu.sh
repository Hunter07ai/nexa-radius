#!/usr/bin/env bash
set -euo pipefail

LOG_DIR="/home/prakash/.openclaw/logs"
LOG_FILE="$LOG_DIR/auto_fix_remote_desktop.log"
CHAT_ID="595581258"
THRESHOLD=90

mkdir -p "$LOG_DIR"

# Find the user-session daemon PID (not the root --system one)
PID=$(pgrep -u prakash -f '^/usr/libexec/gnome-remote-desktop-daemon$' | head -n1 || true)

if [[ -z "${PID:-}" ]]; then
  exit 0
fi

# Read CPU% twice to avoid transient spikes
CPU1=$(ps -p "$PID" -o %cpu= | awk '{printf("%.0f", $1)}')
sleep 5
CPU2=$(ps -p "$PID" -o %cpu= | awk '{printf("%.0f", $1)}' 2>/dev/null || echo 0)

if (( CPU1 < THRESHOLD || CPU2 < THRESHOLD )); then
  exit 0
fi

STAMP=$(date '+%Y-%m-%d %H:%M:%S %Z')
echo "[$STAMP] High CPU detected for gnome-remote-desktop-daemon PID=$PID (CPU1=${CPU1}%, CPU2=${CPU2}%). Restarting..." >> "$LOG_FILE"

# Kill stuck daemon; GNOME user service will respawn it
kill -9 "$PID" || true
sleep 2
NEW_PID=$(pgrep -u prakash -f '^/usr/libexec/gnome-remote-desktop-daemon$' | head -n1 || true)
NEW_CPU=0
if [[ -n "${NEW_PID:-}" ]]; then
  NEW_CPU=$(ps -p "$NEW_PID" -o %cpu= | awk '{printf("%.0f", $1)}' 2>/dev/null || echo 0)
fi

echo "[$STAMP] Restart done. New PID=${NEW_PID:-none}, CPU=${NEW_CPU}%" >> "$LOG_FILE"

# Notify Hunter on Telegram via OpenClaw CLI
/usr/bin/openclaw message send \
  --channel telegram \
  --target "$CHAT_ID" \
  --message "⚠️ Auto-fix: gnome-remote-desktop CPU spike detected (${CPU1}%/${CPU2}%). I restarted it. New PID: ${NEW_PID:-none}, CPU: ${NEW_CPU}% at ${STAMP}." \
  >> "$LOG_FILE" 2>&1 || true
