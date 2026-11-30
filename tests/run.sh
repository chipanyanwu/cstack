#!/bin/bash
# Runs every tests/test-*.sh; exits non-zero if any fails.
here=$(cd "$(dirname "$0")" && pwd -P)
fail=0
ran=0
for t in "$here"/test-*.sh; do
  [ -f "$t" ] || continue
  ran=$((ran + 1))
  echo "== ${t##*/}"
  if bash "$t"; then :; else
    echo "FAILED: ${t##*/}"
    fail=$((fail + 1))
  fi
done
echo "$ran test files, $fail failed"
[ "$ran" -gt 0 ] && [ "$fail" -eq 0 ]
