#!/bin/sh
# Run all repository tests from any working directory.
set -u

TESTS_DIR="$(CDPATH= cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(CDPATH= cd "$TESTS_DIR/.." && pwd)"

fail=0
for test_script in \
  "$TESTS_DIR/test-shell-syntax.sh" \
  "$TESTS_DIR/test-integrity.sh" \
  "$TESTS_DIR/test-generic.sh" \
  "$TESTS_DIR/test-privacy.sh" \
  "$TESTS_DIR/test-detect-fixtures.sh"
do
  echo "== $(basename "$test_script") =="
  if sh "$test_script" "$ROOT_DIR"; then
    echo "PASS $(basename "$test_script")"
  else
    echo "FAIL $(basename "$test_script")"
    fail=1
  fi
done

if [ "$fail" -eq 0 ]; then
  echo "All tests passed."
else
  echo "Some tests FAILED." >&2
fi
exit "$fail"
