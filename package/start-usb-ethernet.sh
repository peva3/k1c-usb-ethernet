#!/bin/sh
# Verify and load the modules listed in modules.manifest, then wait for any
# USB-backed network interface to appear. No USB vendor/product IDs are
# checked: any interface bound by a loaded driver is accepted.
set -u

PACKAGE_DIR="${PACKAGE_DIR:-$(CDPATH= cd "$(dirname "$0")" && pwd)}"
MODULE_MANIFEST="$PACKAGE_DIR/modules.manifest"
LOG_FILE="${LOG_FILE:-$PACKAGE_DIR/usb-ethernet.log}"
EXPECTED_KERNEL="${EXPECTED_KERNEL:-4.4.94}"
ADAPTER_WAIT_SECONDS="${ADAPTER_WAIT_SECONDS:-20}"

. "$PACKAGE_DIR/detect-usb-ethernet.sh"

log() {
  printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" >> "$LOG_FILE"
}

fail() {
  log "ERROR: $*"
  echo "start-usb-ethernet: ERROR: $*" >&2
  exit 1
}

usage() {
  cat <<EOF
Usage: $0 [--up] [--load-only]

Verifies and loads all modules in modules.manifest. By default this waits for
a USB Ethernet interface and leaves its link state unchanged. Use --up to bring
the detected interface up. Use --load-only to load modules without waiting for
an adapter (for example from a boot-time hotplug watcher).
EOF
}

bring_up=0
load_only=0
case "${1:-}" in
  "") ;;
  --up) bring_up=1 ;;
  --load-only) load_only=1 ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac

hash_file() {
  sha256sum "$1" | awk '{print $1}'
}

verify_hash() {
  file="$1"
  expected="$2"
  [ -f "$file" ] || fail "missing module $file"
  actual="$(hash_file "$file")"
  [ "$actual" = "$expected" ] || fail "hash mismatch for $file: got $actual expected $expected"
  log "hash ok: $(basename "$file") $actual"
}

module_loaded() {
  grep -q "^$1 " /proc/modules 2>/dev/null
}

load_module() {
  name="$1"
  file="$2"
  if module_loaded "$name"; then
    log "module already loaded: $name"
    return 0
  fi
  log "loading module: $name ($(basename "$file"))"
  insmod "$file" >> "$LOG_FILE" 2>&1 || return 1
}

verify_manifest() {
  [ -f "$MODULE_MANIFEST" ] || fail "missing module manifest: $MODULE_MANIFEST"
  while read -r name expected rel; do
    case "$name" in ''|\#*) continue ;; esac
    [ -n "$expected" ] && [ -n "$rel" ] || fail "invalid modules.manifest line: $name $expected $rel"
    verify_hash "$PACKAGE_DIR/$rel" "$expected"
  done < "$MODULE_MANIFEST"
}

load_manifest() {
  while read -r name expected rel; do
    case "$name" in ''|\#*) continue ;; esac
    load_module "$name" "$PACKAGE_DIR/$rel" || fail "insmod failed for $name ($rel); see $LOG_FILE"
  done < "$MODULE_MANIFEST"
}

wait_for_interface() {
  i=0
  while [ "$i" -lt "$ADAPTER_WAIT_SECONDS" ]; do
    iface="$(detect_usb_ethernet_iface 2>/dev/null || true)"
    if [ -n "$iface" ]; then
      log "USB Ethernet interface detected: $(usb_net_iface_info "$iface")"
      USB_IFACE="$iface"
      return 0
    fi
    sleep 1
    i=$((i + 1))
  done
  return 1
}

log "start requested: args=$* package=$PACKAGE_DIR"
[ "$(uname -r)" = "$EXPECTED_KERNEL" ] || fail "kernel mismatch: running $(uname -r), expected $EXPECTED_KERNEL"
verify_manifest
load_manifest

if [ "$load_only" -eq 1 ]; then
  log "module load complete (load-only)"
  echo "USB Ethernet modules loaded"
  exit 0
fi

log "waiting up to ${ADAPTER_WAIT_SECONDS}s for a USB Ethernet interface"
wait_for_interface || fail "no USB Ethernet interface appeared within ${ADAPTER_WAIT_SECONDS}s after loading modules"

if [ "$bring_up" -eq 1 ]; then
  log "bringing $USB_IFACE up by explicit request"
  ip link set dev "$USB_IFACE" up >> "$LOG_FILE" 2>&1 || fail "failed to bring $USB_IFACE up"
else
  log "$USB_IFACE present; leaving link state unchanged because --up was not provided"
fi

log "complete: interface=$USB_IFACE"
echo "USB Ethernet interface: $USB_IFACE"
