#!/bin/sh
set -u

PACKAGE_DIR="${PACKAGE_DIR:-$(CDPATH= cd "$(dirname "$0")" && pwd)}"
LOG_FILE="${LOG_FILE:-$PACKAGE_DIR/usb-ethernet.log}"
STATE_DIR="${STATE_DIR:-$PACKAGE_DIR/state}"

. "$PACKAGE_DIR/detect-usb-ethernet.sh"

log() {
  printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" | tee -a "$LOG_FILE"
}

module_loaded() {
  grep -q "^$1 " /proc/modules 2>/dev/null
}

module_refcount() {
  awk -v m="$1" '$1 == m { print $3 }' /proc/modules 2>/dev/null
}

stop_dhcp_client() {
  file="$STATE_DIR/udhcpc-usb.pid"
  [ -s "$file" ] || return 0
  pid="$(cat "$file")"
  if kill -0 "$pid" >/dev/null 2>&1; then
    log "stopping package-owned DHCP client pid=$pid"
    kill "$pid" >/dev/null 2>&1 || true
  fi
  rm -f "$file"
}

unload_if_safe() {
  name="$1"
  if ! module_loaded "$name"; then
    log "module not loaded: $name"
    return 0
  fi
  refs="$(module_refcount "$name")"
  if [ "${refs:-1}" != "0" ]; then
    log "leaving module loaded because refcount is $refs: $name"
    return 0
  fi
  log "unloading module: $name"
  rmmod "$name" >> "$LOG_FILE" 2>&1 || log "rmmod failed for $name; module left loaded"
}

log "stop requested"
stop_dhcp_client

found_iface=0
for face in $(usb_net_ifaces); do
  found_iface=1
  log "bringing $face down"
  ip link set dev "$face" down >> "$LOG_FILE" 2>&1 || log "failed to bring $face down"
done
[ "$found_iface" -eq 1 ] || log "no USB Ethernet interface present"

if [ -f "$PACKAGE_DIR/modules.manifest" ]; then
  names="$(awk '!/^[[:space:]]*($|#)/ { print $1 }' "$PACKAGE_DIR/modules.manifest" | awk '{ a[NR]=$0 } END { for (i=NR; i>=1; i--) print a[i] }')"
  for name in $names; do
    unload_if_safe "$name"
  done
fi

log "complete: no forced removal used"
