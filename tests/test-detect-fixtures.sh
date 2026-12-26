#!/bin/sh
# Exercise detect-usb-ethernet.sh with a fake sysfs tree (no hardware needed).
set -u

ROOT_DIR="${1:-$(CDPATH= cd "$(dirname "$0")/.." && pwd)}"
SCRIPT="$ROOT_DIR/package/detect-usb-ethernet.sh"
TMP="$(mktemp -d 2>/dev/null || mktemp -d -t k1c-detect.XXXXXX)" || exit 1
trap 'rm -rf "$TMP"' 0 1 2 3 15

SYS="$TMP/sys/class/net"
DEVS="$TMP/devices"
mkdir -p "$SYS/lo" "$SYS/wlan0" "$TMP/bus/usb/drivers/cdc_ncm" \
  "$DEVS/pci0000:00/0000:00:14.0" \
  "$DEVS/pci0000:00/usb1/1-1/1-1.2/1-1.2:2.0" \
  "$DEVS/pci0000:00/usb1/1-1/1-1.3/1-1.3:2.0"

# Detect whether symlinks are real (some Windows shells copy instead).
if ! ln -s "$DEVS/pci0000:00/0000:00:14.0" "$TMP/probe-link" 2>/dev/null || [ ! -L "$TMP/probe-link" ]; then
  echo "SKIP: test environment cannot create symlinks" >&2
  exit 0
fi
rm -f "$TMP/probe-link"

mkdir -p "$SYS/wlan0"
ln -s "$DEVS/pci0000:00/0000:00:14.0" "$SYS/wlan0/device"

mkdir -p "$SYS/eth0"
ln -s "$DEVS/pci0000:00/0000:00:14.0" "$SYS/eth0/device"

make_usb_iface() {
  iface="$1"
  usbdev="$DEVS/pci0000:00/usb1/1-1/$2"
  intf="$usbdev/$2:2.0"
  mkdir -p "$SYS/$iface" "$intf"
  printf '0bda\n' > "$usbdev/idVendor"
  printf '8156\n' > "$usbdev/idProduct"
  printf 'Test USB Ethernet\n' > "$usbdev/product"
  ln -s "$intf" "$SYS/$iface/device"
  ln -s "$TMP/bus/usb/drivers/cdc_ncm" "$intf/driver"
  printf '%s\n' "$3" > "$SYS/$iface/carrier"
  printf 'up\n' > "$SYS/$iface/operstate"
}

make_usb_iface usb0 1-1.2 1
make_usb_iface usb1 1-1.3 0
printf '1\n' > "$SYS/wlan0/carrier"

run_detect() {
  SYS_CLASS_NET="$SYS" sh "$SCRIPT" "$@"
}

failed=0
expect_eq() {
  label="$1"; expected="$2"; actual="$3"
  if [ "$expected" != "$actual" ]; then
    echo "FAIL: $label: expected '$expected', got '$actual'" >&2
    failed=1
  fi
}

expect_eq "preferred with carrier" "usb0" "$(run_detect)"
expect_eq "all detected" "usb0
usb1" "$(run_detect --all)"
info="$(run_detect --info)"
case "$info" in
  *"interface=usb0 usb_id=0bda:8156 driver=cdc_ncm carrier=1"*"product=Test USB Ethernet"*) ;;
  *) echo "FAIL: --info output unexpected: $info" >&2; failed=1 ;;
esac
case "$info" in
  *"wlan0"*|*"eth0"*|*"lo "*) echo "FAIL: non-USB interface in --info: $info" >&2; failed=1 ;;
esac

# Carrier preference: usb1 has carrier, usb0 does not.
printf '0\n' > "$SYS/usb0/carrier"
printf '1\n' > "$SYS/usb1/carrier"
expect_eq "carrier preferred over name order" "usb1" "$(run_detect)"

# No carrier: fall back to first USB interface in sorted order.
printf '0\n' > "$SYS/usb1/carrier"
expect_eq "fallback prefers first" "usb0" "$(run_detect)"

# Non-USB interface alone must not be detected.
rm -f "$SYS/usb0/device" "$SYS/usb1/device"
if run_detect >/dev/null 2>&1; then
  echo "FAIL: detection succeeded with no USB interfaces" >&2
  failed=1
fi
if run_detect --all | grep -qE 'wlan0|eth0|lo'; then
  echo "FAIL: non-USB interface detected" >&2
  failed=1
fi

exit "$failed"
