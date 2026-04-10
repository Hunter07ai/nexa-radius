#!/usr/bin/env bash
set -euo pipefail

# Cacti device-add template wrapper
#
# Purpose:
# - list useful IDs before onboarding devices
# - add one device using Cacti's official CLI
# - serve as a template for bulk import later
#
# Usage examples:
#   export CACTI_PATH=/var/www/html/cacti
#   ./scripts/cacti-add-device-template.sh list
#
#   export CACTI_PATH=/var/www/html/cacti
#   export DESCRIPTION="Core Router 1"
#   export IP="192.168.1.1"
#   export TEMPLATE_ID=5
#   export SNMP_VERSION=2
#   export COMMUNITY="public"
#   ./scripts/cacti-add-device-template.sh add
#
# Optional env vars:
#   PHP_BIN=php
#   POLLER_ID=1
#   SITE_ID=1
#   AVAIL=pingsnmp
#   PING_METHOD=icmp
#   PING_PORT=
#   PING_TIMEOUT=500
#   PING_RETRIES=2
#   SNMP_PORT=161
#   SNMP_TIMEOUT=500
#   USERNAME=...      # SNMPv3 only
#   PASSWORD=...      # SNMPv3 only
#   AUTHPROTO=...     # SNMPv3 only
#   PRIVPASS=...      # SNMPv3 only
#   PRIVPROTO=...     # SNMPv3 only
#   CONTEXT=...       # SNMPv3 only

PHP_BIN="${PHP_BIN:-php}"
CACTI_PATH="${CACTI_PATH:-/var/www/html/cacti}"
CLI_DIR="$CACTI_PATH/cli"
ADD_DEVICE="$CLI_DIR/add_device.php"

DESCRIPTION="${DESCRIPTION:-}"
IP="${IP:-}"
TEMPLATE_ID="${TEMPLATE_ID:-0}"
SNMP_VERSION="${SNMP_VERSION:-2}"
COMMUNITY="${COMMUNITY:-public}"
SNMP_PORT="${SNMP_PORT:-161}"
SNMP_TIMEOUT="${SNMP_TIMEOUT:-500}"
AVAIL="${AVAIL:-pingsnmp}"
PING_METHOD="${PING_METHOD:-icmp}"
PING_PORT="${PING_PORT:-}"
PING_TIMEOUT="${PING_TIMEOUT:-500}"
PING_RETRIES="${PING_RETRIES:-2}"
POLLER_ID="${POLLER_ID:-}"
SITE_ID="${SITE_ID:-}"
USERNAME="${USERNAME:-}"
PASSWORD="${PASSWORD:-}"
AUTHPROTO="${AUTHPROTO:-}"
PRIVPASS="${PRIVPASS:-}"
PRIVPROTO="${PRIVPROTO:-}"
CONTEXT="${CONTEXT:-}"

cmd="${1:-help}"

require_file() {
  if [[ ! -f "$1" ]]; then
    echo "Missing required file: $1" >&2
    exit 1
  fi
}

run_php() {
  "$PHP_BIN" -q "$@"
}

list_info() {
  require_file "$ADD_DEVICE"
  echo "== Host Templates =="
  run_php "$ADD_DEVICE" --list-host-templates || true
  echo
  echo "== SNMP Communities =="
  run_php "$ADD_DEVICE" --list-communities || true
  echo
  echo "Tip: keep the template ID you want. Common examples are Generic SNMP-enabled Host, Cisco Router, Linux host, etc."
}

add_device() {
  require_file "$ADD_DEVICE"

  if [[ -z "$DESCRIPTION" || -z "$IP" ]]; then
    echo "DESCRIPTION and IP are required" >&2
    exit 1
  fi

  args=(
    "$ADD_DEVICE"
    "--description=$DESCRIPTION"
    "--ip=$IP"
    "--template=$TEMPLATE_ID"
    "--avail=$AVAIL"
    "--ping_method=$PING_METHOD"
    "--ping_timeout=$PING_TIMEOUT"
    "--ping_retries=$PING_RETRIES"
    "--version=$SNMP_VERSION"
    "--port=$SNMP_PORT"
    "--timeout=$SNMP_TIMEOUT"
  )

  if [[ -n "$PING_PORT" ]]; then
    args+=("--ping_port=$PING_PORT")
  fi

  if [[ -n "$POLLER_ID" ]]; then
    args+=("--poller=$POLLER_ID")
  fi

  if [[ -n "$SITE_ID" ]]; then
    args+=("--site=$SITE_ID")
  fi

  if [[ "$SNMP_VERSION" == "3" ]]; then
    [[ -n "$USERNAME" ]] && args+=("--username=$USERNAME")
    [[ -n "$PASSWORD" ]] && args+=("--password=$PASSWORD")
    [[ -n "$AUTHPROTO" ]] && args+=("--authproto=$AUTHPROTO")
    [[ -n "$PRIVPASS" ]] && args+=("--privpass=$PRIVPASS")
    [[ -n "$PRIVPROTO" ]] && args+=("--privproto=$PRIVPROTO")
    [[ -n "$CONTEXT" ]] && args+=("--context=$CONTEXT")
  else
    args+=("--community=$COMMUNITY")
  fi

  echo "Adding device to Cacti..."
  run_php "${args[@]}"
  echo
  echo "Next normal step: create graphs with cli/add_graphs.php and optionally place them in a tree with cli/add_tree.php"
}

show_help() {
  cat <<'EOF'
Cacti add-device template wrapper

Commands:
  list   Show host template IDs and community info
  add    Add one device using env vars
  help   Show this help

Minimal example:
  export CACTI_PATH=/var/www/html/cacti
  export DESCRIPTION="Access Switch 1"
  export IP="10.0.0.2"
  export TEMPLATE_ID=1
  export SNMP_VERSION=2
  export COMMUNITY="public"
  ./scripts/cacti-add-device-template.sh add
EOF
}

case "$cmd" in
  list) list_info ;;
  add) add_device ;;
  help|--help|-h) show_help ;;
  *)
    echo "Unknown command: $cmd" >&2
    show_help
    exit 1
    ;;
esac
