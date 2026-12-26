#!/bin/sh
# USB Ethernet interface detection helpers.
#
# This file is both a sourceable library and a small command. Detection is
# based on sysfs topology (is the network interface backed by a USB device?),
# never on a USB vendor/product allowlist.

SYS_CLASS_NET="${SYS_CLASS_NET:-/sys/class/net}"

usb_net_device_path() {
  face="$1"
  [ -e "$SYS_CLASS_NET/$face/device" ] || return 1
  readlink -f "$SYS_CLASS_NET/$face/device" 2>/dev/null || return 1
}

usb_net_usb_device_dir() {
  face="$1"
  q="$(usb_net_device_path "$face")" || return 1
  i=0
  while [ "$i" -lt 8 ]; do
    if [ -r "$q/idVendor" ] && [ -r "$q/idProduct" ]; then
      printf '%s\n' "$q"
      return 0
    fi
    parent="$(dirname "$q")"
    [ "$parent" = "$q" ] && return 1
    q="$parent"
    i=$((i + 1))
  done
  return 1
}

usb_net_is_usb_interface() {
  face="$1"
  path="$(usb_net_device_path "$face")" || return 1
  [ -n "$path" ] || return 1
  case "$path" in
    */usb[0-9]*) ;;
    *) return 1 ;;
  esac
  usb_net_usb_device_dir "$face" >/dev/null 2>&1
}

usb_net_ifaces() {
  for d in "$SYS_CLASS_NET"/*; do
    [ -e "$d" ] || continue
    n="${d##*/}"
    [ "$n" = "lo" ] && continue
    usb_net_is_usb_interface "$n" || continue
    printf '%s\n' "$n"
  done
}

# Print the preferred USB Ethernet interface: the first one with link carrier,
# otherwise the first USB-backed network interface. Returns 1 if none exists.
detect_usb_ethernet_iface() {
  first=""
  for n in $(usb_net_ifaces); do
    [ -n "$first" ] || first="$n"
    carrier="$(cat "$SYS_CLASS_NET/$n/carrier" 2>/dev/null || true)"
    if [ "$carrier" = "1" ]; then
      printf '%s\n' "$n"
      return 0
    fi
  done
  [ -n "$first" ] || return 1
  printf '%s\n' "$first"
}

usb_net_iface_driver() {
  face="$1"
  drv="$(readlink -f "$SYS_CLASS_NET/$face/device/driver" 2>/dev/null || true)"
  [ -n "$drv" ] || { echo unknown; return 0; }
  echo "${drv##*/}"
}

usb_net_iface_usb_ids() {
  face="$1"
  usbdir="$(usb_net_usb_device_dir "$face" 2>/dev/null || true)"
  if [ -n "$usbdir" ] && [ -r "$usbdir/idVendor" ] && [ -r "$usbdir/idProduct" ]; then
    printf '%s:%s\n' "$(cat "$usbdir/idVendor" 2>/dev/null)" "$(cat "$usbdir/idProduct" 2>/dev/null)"
  else
    printf 'unknown\n'
  fi
}

usb_net_iface_info() {
  face="$1"
  usbdir="$(usb_net_usb_device_dir "$face" 2>/dev/null || true)"
  product="unknown"
  if [ -n "$usbdir" ] && [ -r "$usbdir/product" ]; then
    product="$(cat "$usbdir/product" 2>/dev/null || true)"
  fi
  printf 'interface=%s usb_id=%s driver=%s carrier=%s operstate=%s product=%s\n' \
    "$face" \
    "$(usb_net_iface_usb_ids "$face")" \
    "$(usb_net_iface_driver "$face")" \
    "$(cat "$SYS_CLASS_NET/$face/carrier" 2>/dev/null || echo unknown)" \
    "$(cat "$SYS_CLASS_NET/$face/operstate" 2>/dev/null || echo unknown)" \
    "$product"
}

if [ "${0##*/}" = "detect-usb-ethernet.sh" ]; then
  case "${1:-}" in
    --all)
      usb_net_ifaces
      ;;
    --info)
      for n in $(usb_net_ifaces); do
        usb_net_iface_info "$n"
      done
      ;;
    -h|--help)
      echo "Usage: $0 [--all|--info]"
      echo "With no arguments, prints the preferred USB Ethernet interface."
      ;;
    *)
      iface="$(detect_usb_ethernet_iface)" || exit 1
      printf '%s\n' "$iface"
      ;;
  esac
fi
