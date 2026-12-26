#!/bin/sh
# Diagnostics for USB Ethernet support. Safe to run at any time; this script
# does not modify modules, links, addresses, or routes.
set -u

PACKAGE_DIR="${PACKAGE_DIR:-$(CDPATH= cd "$(dirname "$0")" && pwd)}"
MODULE_DIR="$PACKAGE_DIR/modules"
SYS_CLASS_NET="${SYS_CLASS_NET:-/sys/class/net}"

. "$PACKAGE_DIR/detect-usb-ethernet.sh"

module_state() {
  name="$1"
  if grep -q "^$name " /proc/modules 2>/dev/null; then
    awk -v m="$name" '$1 == m { print "loaded refcount=" $3 " deps=" $4 }' /proc/modules
  else
    echo "not loaded"
  fi
}

echo "PACKAGE=$PACKAGE_DIR"
echo "KERNEL=$(uname -r)"
echo "KERNEL_BUILD=$(cat /proc/sys/kernel/version 2>/dev/null || true)"
echo
echo "MODULES"
if [ -f "$PACKAGE_DIR/modules.manifest" ]; then
  while read -r mod expected rel; do
    case "$mod" in ''|\#*) continue ;; esac
    file="$PACKAGE_DIR/$rel"
    if [ -f "$file" ]; then
      actual="$(sha256sum "$file" | awk '{print $1}')"
      if [ "$actual" = "$expected" ]; then
        echo "$mod hash=OK"
      else
        echo "$mod hash=MISMATCH expected=$expected actual=$actual"
      fi
    else
      echo "$mod hash=missing"
    fi
    printf '%s state=' "$mod"
    module_state "$mod"
  done < "$PACKAGE_DIR/modules.manifest"
else
  echo "modules.manifest missing"
fi

echo
echo "DETECTED_USB_ETHERNET_INTERFACES"
detected=0
for n in $(usb_net_ifaces); do
  detected=1
  usb_net_iface_info "$n"
done
[ "$detected" -eq 1 ] || echo "none"

echo
echo "USB_BINDINGS"
for dev in /sys/bus/usb/devices/*; do
  [ -r "$dev/idVendor" ] || continue
  [ -r "$dev/idProduct" ] || continue
  vendor="$(cat "$dev/idVendor" 2>/dev/null || true)"
  product="$(cat "$dev/idProduct" 2>/dev/null || true)"
  desc_file="$dev/product"
  desc=""
  [ -r "$desc_file" ] && desc="$(cat "$desc_file" 2>/dev/null || true)"
  printf 'device=%s id=%s:%s product=%s\n' "$(basename "$dev")" "$vendor" "$product" "$desc"
  for intf in "$dev":*; do
    [ -d "$intf" ] || continue
    number="$(cat "$intf/bInterfaceNumber" 2>/dev/null || echo unknown)"
    class="$(cat "$intf/bInterfaceClass" 2>/dev/null || echo unknown)"
    subclass="$(cat "$intf/bInterfaceSubClass" 2>/dev/null || echo unknown)"
    protocol="$(cat "$intf/bInterfaceProtocol" 2>/dev/null || echo unknown)"
    if [ -L "$intf/driver" ]; then
      driver="$(basename "$(readlink "$intf/driver")")"
    else
      driver="unbound"
    fi
    printf '  %s bInterfaceNumber=%s bInterfaceClass=%s bInterfaceSubClass=%s bInterfaceProtocol=%s driver=%s\n' \
      "$(basename "$intf")" "$number" "$class" "$subclass" "$protocol" "$driver"
  done
done

echo
echo "USB_ETHERNET_LINKS"
for n in $(usb_net_ifaces); do
  echo "--- $n"
  ip link show dev "$n" 2>&1 || true
  printf 'carrier='; cat "$SYS_CLASS_NET/$n/carrier" 2>/dev/null || true
  printf 'operstate='; cat "$SYS_CLASS_NET/$n/operstate" 2>/dev/null || true
  for f in rx_packets tx_packets rx_bytes tx_bytes rx_errors tx_errors rx_dropped tx_dropped; do
    printf '%s=' "$f"
    cat "$SYS_CLASS_NET/$n/statistics/$f" 2>/dev/null || true
  done
done

echo
echo "STATE"
if [ -d "$PACKAGE_DIR/state" ]; then
  for f in "$PACKAGE_DIR/state"/*; do
    [ -f "$f" ] || continue
    case "${f##*/}" in
      *.pid|*.active|usb.*|usb_if|wifi.*) printf '%s=' "${f##*/}"; cat "$f" 2>/dev/null || true ;;
    esac
  done
fi

echo
echo "ADDRESSES"
ip addr 2>&1 || true
echo
echo "ROUTES"
ip route 2>&1 || true
echo
echo "RECENT_KERNEL_MESSAGES"
dmesg 2>/dev/null | grep -E 'cdc_ncm|cdc_ether|rndis_host|cdc_eem|usbnet|r8152|ax88179|asix|smsc|dm9601|sr9700|sr9800|mcs7830|lan78xx|ch9200|usb[0-9]|eth[0-9]' | tail -n 80 || true
