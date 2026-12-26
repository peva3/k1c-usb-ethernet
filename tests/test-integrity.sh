#!/bin/sh
# Verify package checksums, module hashes, and manifest consistency.
set -eu

ROOT_DIR="${1:-$(CDPATH= cd "$(dirname "$0")/.." && pwd)}"
PKG="$ROOT_DIR/package"

cd "$PKG"

sha256sum -c SHA256SUMS
sha256sum -c module-hashes.sha256

# Every SHA256SUMS entry must exist and no package file (except SHA256SUMS)
# may be missing from the checksum list.
for f in $(find . -type f ! -name SHA256SUMS -print | sed 's#^\./##' | LC_ALL=C sort); do
  grep -F "  $f" SHA256SUMS >/dev/null || {
    echo "missing from SHA256SUMS: $f" >&2
    exit 1
  }
done

# modules.manifest must list the same modules/hashes as module-hashes.sha256.
expected_manifest="$(awk '{n=$2; sub(/^modules\//,"",n); sub(/\.ko$/,"",n); print n, $1, $2}' module-hashes.sha256 | LC_ALL=C sort)"
actual_manifest="$(awk 'NF && $1 !~ /^#/ {print $1, $2, $3}' modules.manifest | LC_ALL=C sort)"
[ "$expected_manifest" = "$actual_manifest" ] || {
  echo "modules.manifest does not match module-hashes.sha256" >&2
  echo "expected:" >&2; echo "$expected_manifest" >&2
  echo "actual:" >&2; echo "$actual_manifest" >&2
  exit 1
}

for rel in mii usbnet cdc_ncm; do
  [ -f "modules/$rel.ko" ] || { echo "missing module: modules/$rel.ko" >&2; exit 1; }
done

# install.sh must mention every package script it needs to make executable.
for f in "$PKG"/*.sh; do
  base="$(basename "$f")"
  grep -F "\$dest/$base" "$ROOT_DIR/install.sh" >/dev/null || {
    echo "install.sh does not chmod/install $base" >&2
    exit 1
  }
done
