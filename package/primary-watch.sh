#!/bin/sh
# Boot/hotplug watcher for USB Ethernet-primary mode.
#
# Loads the module manifest at start (so later hot-plugged adapters can bind),
# then starts Ethernet-primary mode whenever a USB Ethernet interface exists
# with link carrier and no route monitor is running. Runs from S46 at boot and
# persists for the uptime of the printer.
set -u

PACKAGE_DIR="${PACKAGE_DIR:-$(CDPATH= cd "$(dirname "$0")" && pwd)}"
STATE_DIR="${STATE_DIR:-$PACKAGE_DIR/state}"
LOG_FILE="${LOG_FILE:-$PACKAGE_DIR/primary-ethernet.log}"
WATCH_INTERVAL="${WATCH_INTERVAL:-5}"
WATCH_CARRIER_WAIT="${WATCH_CARRIER_WAIT:-6}"
PID_FILE="$STATE_DIR/primary-watch.pid"

. "$PACKAGE_DIR/detect-usb-ethernet.sh"

mkdir -p "$STATE_DIR"

log() {
  printf '%s watch[%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$$" "$*" >> "$LOG_FILE"
}

monitor_alive() {
  [ -s "$STATE_DIR/usb-monitor.pid" ] || return 1
  pid="$(cat "$STATE_DIR/usb-monitor.pid" 2>/dev/null || true)"
  case "$pid" in ''|*[!0-9]*) return 1 ;; esac
  kill -0 "$pid" >/dev/null 2>&1 || return 1
  cmd="$(tr '\000' ' ' < "/proc/$pid/cmdline" 2>/dev/null || true)"
  case "$cmd" in *"$PACKAGE_DIR/usb-route-monitor.sh"*) return 0 ;; esac
  return 1
}

if [ -s "$PID_FILE" ]; then
  oldpid="$(cat "$PID_FILE" 2>/dev/null || true)"
  case "$oldpid" in
    ''|*[!0-9]*) ;;
    *)
      if [ "$oldpid" != "$$" ] && kill -0 "$oldpid" >/dev/null 2>&1; then
        cmd="$(tr '\000' ' ' < "/proc/$oldpid/cmdline" 2>/dev/null || true)"
        case "$cmd" in
          *"$PACKAGE_DIR/primary-watch.sh"*)
            log "watcher already running pid=$oldpid; exiting pid=$$"
            exit 0
            ;;
        esac
      fi
      ;;
  esac
fi

printf '%s\n' "$$" > "$PID_FILE"
log "watcher started package=$PACKAGE_DIR"

cleanup() {
  cur="$(cat "$PID_FILE" 2>/dev/null || true)"
  [ "$cur" = "$$" ] && rm -f "$PID_FILE"
  log "watcher exiting pid=$$"
}
trap 'cleanup; exit 0' TERM INT

# Load all modules immediately, even if no adapter is plugged in yet.
"$PACKAGE_DIR/start-usb-ethernet.sh" --load-only >> "$LOG_FILE" 2>&1
log "initial module load rc=$?"

while :; do
  if ! monitor_alive; then
    iface="$(detect_usb_ethernet_iface 2>/dev/null || true)"
    if [ -n "$iface" ]; then
      # A freshly registered interface starts administratively down, so its
      # carrier reads 0 until we bring it up. Bring it up and give the PHY a
      # few seconds to establish link before starting DHCP/routing.
      ip link set dev "$iface" up >/dev/null 2>&1 || true
      carrier="$(cat "/sys/class/net/$iface/carrier" 2>/dev/null || echo 0)"
      c=0
      while [ "$carrier" != "1" ] && [ "$c" -lt "$WATCH_CARRIER_WAIT" ]; do
        sleep 1
        c=$((c + 1))
        carrier="$(cat "/sys/class/net/$iface/carrier" 2>/dev/null || echo 0)"
      done
      if [ "$carrier" = "1" ]; then
        log "interface=$iface carrier=1 and no active monitor; starting primary mode"
        # start-primary-ethernet.sh writes its own log lines to LOG_FILE.
        "$PACKAGE_DIR/start-primary-ethernet.sh" >/dev/null 2>&1
        log "start-primary rc=$?"
      fi
    fi
  fi
  sleep "$WATCH_INTERVAL"
done
