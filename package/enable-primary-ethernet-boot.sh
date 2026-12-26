#!/bin/sh
# Install the boot hook and start the watcher without reinstalling the package.
set -u

PACKAGE_DIR="${PACKAGE_DIR:-$(CDPATH= cd "$(dirname "$0")" && pwd)}"
BOOT_HOOK="${BOOT_HOOK:-/etc/init.d/S46usb_ethernet_primary}"
SOURCE_HOOK="$PACKAGE_DIR/S46usb_ethernet_primary"

[ -f "$SOURCE_HOOK" ] || {
  echo "missing boot hook source: $SOURCE_HOOK" >&2
  exit 1
}

if [ -e "$BOOT_HOOK" ] || [ -L "$BOOT_HOOK" ]; then
  echo "boot hook already present: $BOOT_HOOK"
else
  cp "$SOURCE_HOOK" "$BOOT_HOOK" || exit 1
  chmod 755 "$BOOT_HOOK" || exit 1
  echo "installed $BOOT_HOOK"
fi

"$BOOT_HOOK" start || exit 1
echo "enabled $BOOT_HOOK"
