#!/bin/sh
# Syntax-check all shell scripts with the POSIX shell parser.
set -u

ROOT_DIR="${1:-$(CDPATH= cd "$(dirname "$0")/.." && pwd)}"
failed=0

for f in "$ROOT_DIR/install.sh" "$ROOT_DIR"/package/*.sh "$ROOT_DIR"/package/S46usb_ethernet_primary; do
  [ -f "$f" ] || continue
  if sh -n "$f"; then
    :
  else
    echo "syntax error: $f" >&2
    failed=1
  fi
done

for f in "$ROOT_DIR"/tests/*.sh; do
  [ -f "$f" ] || continue
  if sh -n "$f"; then
    :
  else
    echo "syntax error: $f" >&2
    failed=1
  fi
done

# Cura/Windows editors can leave CRLF line endings, which break BusyBox sh.
for f in "$ROOT_DIR/install.sh" "$ROOT_DIR"/package/*.sh "$ROOT_DIR"/package/S46usb_ethernet_primary; do
  [ -f "$f" ] || continue
  if awk '/\r$/ { found=1 } END { exit found ? 0 : 1 }' "$f"; then
    echo "CRLF line endings found: $f" >&2
    failed=1
  fi
done

exit "$failed"
