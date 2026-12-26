#!/bin/sh
# Ensure public repo files do not contain local paths, usernames, or secrets.
set -u

ROOT_DIR="${1:-$(CDPATH= cd "$(dirname "$0")/.." && pwd)}"
failed=0

# Deliberately broad strings that should never be published.
for pattern in 'Pat Woodward' 'creality_2023' '192\.168\.1\.(160|120|119)' 'k1c-work' 'AppData\\Local\\Temp|AppData/Local/Temp'; do
  hits="$(grep -rnEI "$pattern" "$ROOT_DIR" \
      --exclude-dir=.git --exclude='*.ko' --exclude='*.tar.gz' --exclude='*.zip' \
      --exclude='test-privacy.sh' 2>/dev/null || true)"
  if [ -n "$hits" ]; then
    echo "privacy check failed for pattern: $pattern" >&2
    echo "$hits" | head -n 20 >&2
    failed=1
  fi
done

# No Cura/temp development paths or obvious private keys.
if grep -rnEI 'BEGIN (RSA |OPENSSH |EC )?PRIVATE KEY' "$ROOT_DIR" --exclude-dir=.git --exclude='*.ko' >/dev/null 2>&1; then
  echo "private key material found in repo" >&2
  failed=1
fi

exit "$failed"
