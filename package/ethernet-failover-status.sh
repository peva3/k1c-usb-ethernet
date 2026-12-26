#!/bin/sh
set -u

PACKAGE_DIR="${PACKAGE_DIR:-$(CDPATH= cd "$(dirname "$0")" && pwd)}"
STATE_DIR="${STATE_DIR:-$PACKAGE_DIR/state}"
WIFI_IF="${WIFI_IF:-wlan0}"

. "$PACKAGE_DIR/detect-usb-ethernet.sh"

USB_IF=""
if [ -r "$STATE_DIR/usb_if" ]; then
  USB_IF="$(sed -n '1p' "$STATE_DIR/usb_if" 2>/dev/null || true)"
fi
if [ -z "$USB_IF" ]; then
  USB_IF="$(detect_usb_ethernet_iface 2>/dev/null || true)"
fi

echo "PACKAGE=$PACKAGE_DIR"
echo "POLICY_ROUTING=unavailable_on_this_kernel"
echo "POLICY_ROUTING_PROBE=$(ip rule show 2>&1 | head -n 1)"
echo "ROUTING_MODE=route_metrics_with_same_subnet_limitation"
echo "USB_METRIC=50"
echo "WIFI_FALLBACK_METRIC=300"
echo
echo "STATE"
for f in wifi.ip wifi.gateway wifi.metric usb_if usb.ip usb.router usb.metric usb.prefix ethernet.active udhcpc-usb.pid usb-monitor.pid primary-watch.pid; do
  if [ -f "$STATE_DIR/$f" ]; then
    printf '%s=' "$f"
    cat "$STATE_DIR/$f"
  else
    echo "$f=missing"
  fi
done
echo
echo "LINKS"
ip -brief addr show "$WIFI_IF" 2>&1 || true
if [ -n "$USB_IF" ]; then
  echo "USB_INTERFACE=$USB_IF"
  ip -brief addr show "$USB_IF" 2>&1 || true
  if [ -d "/sys/class/net/$USB_IF" ]; then
    printf 'usb_carrier='; cat "/sys/class/net/$USB_IF/carrier" 2>/dev/null || true
  fi
else
  echo "USB_INTERFACE=none"
fi
echo
echo "ROUTES"
ip route 2>&1 || true
echo
echo "DNS"
cat /etc/resolv.conf 2>/dev/null || true
echo
echo "ROUTE_GET"
ip route get 8.8.8.8 2>&1 || true
if [ -s "$STATE_DIR/usb.ip" ]; then
  usb_ip="$(cat "$STATE_DIR/usb.ip")"
  ip route get 8.8.8.8 from "$usb_ip" 2>&1 || true
  if [ -s "$STATE_DIR/usb.router" ]; then
    usb_gw="$(cat "$STATE_DIR/usb.router")"
    ip route get "$usb_gw" 2>&1 || true
    ip route get "$usb_gw" from "$usb_ip" 2>&1 || true
  fi
fi
if [ -s "$STATE_DIR/wifi.ip" ]; then
  ip route get 8.8.8.8 from "$(cat "$STATE_DIR/wifi.ip")" 2>&1 || true
fi
echo
"$PACKAGE_DIR/status-usb-ethernet.sh"
