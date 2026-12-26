#!/bin/sh
# Ensure runtime scripts stay generic: no USB-ID allowlists or usb0 assumptions.
set -u

ROOT_DIR="${1:-$(CDPATH= cd "$(dirname "$0")/.." && pwd)}"
failed=0

check_absent() {
  pattern="$1"
  shift
  for f in "$@"; do
    [ -f "$f" ] || continue
    if grep -nE "$pattern" "$f" >/dev/null 2>&1; then
      echo "forbidden generic-runtime pattern '$pattern' in $f:" >&2
      grep -nE "$pattern" "$f" >&2 || true
      failed=1
    fi
  done
}

# Runtime scripts and boot hook only (not docs, tests, or module binaries).
FILES="$ROOT_DIR/package/S46usb_ethernet_primary"
for f in "$ROOT_DIR"/package/*.sh; do
  [ -f "$f" ] && FILES="$FILES $f"
done

# No adapter ID allowlists.
check_absent '0bda:8156|0b95:1790|0bda|0b95' $FILES
# No hardcoded interface name.
check_absent '\busb0\b' $FILES
# Interface naming must come from detection/state.
check_absent 'USB_IF="?usb[0-9]' $FILES

# Required generic components must exist.
for f in detect-usb-ethernet.sh primary-watch.sh start-usb-ethernet.sh \
         primary-routing-lib.sh usb-route-monitor.sh usb-udhcpc-script.sh \
         enable-primary-ethernet-boot.sh disable-primary-ethernet-boot.sh; do
  [ -f "$ROOT_DIR/package/$f" ] || { echo "missing package/$f" >&2; failed=1; }
done

# modules.manifest drives loading; scripts must not hardcode insmod targets.
if grep -nE 'insmod[[:space:]]+[^$]*(mii|usbnet|cdc_ncm)' "$ROOT_DIR/package/start-usb-ethernet.sh" >/dev/null 2>&1; then
  echo "start-usb-ethernet.sh hardcodes module names instead of modules.manifest" >&2
  failed=1
fi

# Optional community scripts must not use old usb0-* names.
for old in usb0-route-monitor.sh usb0-udhcpc-script.sh; do
  [ -e "$ROOT_DIR/package/$old" ] && { echo "legacy file still present: $old" >&2; failed=1; }
done

exit "$failed"
