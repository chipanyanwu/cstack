#!/bin/bash
# Runs every tests/test-*.sh; exits non-zero if any fails.
# Each file ends with a "<n> passed, <m> failed" line; the totals sum them.
here=$(cd "$(dirname "$0")" && pwd -P)
fail=0
ran=0
passed=0
failed=0
out=$(mktemp "${TMPDIR:-/tmp}/cstack-run.XXXXXX") || exit 2
trap 'rm -f "$out"' EXIT
for t in "$here"/test-*.sh; do
  [ -f "$t" ] || continue
  ran=$((ran + 1))
  echo "== ${t##*/}"
  if bash "$t" > "$out" 2>&1; then rc=0; else rc=1; fi
  cat "$out"
  counts=$(sed -n 's/.*[^0-9]\([0-9][0-9]*\) passed, \([0-9][0-9]*\) failed$/\1 \2/p; s/^\([0-9][0-9]*\) passed, \([0-9][0-9]*\) failed$/\1 \2/p' "$out" | tail -n 1)
  if [ -n "$counts" ]; then
    passed=$((passed + ${counts% *}))
    failed=$((failed + ${counts#* }))
  fi
  if [ "$rc" -ne 0 ]; then
    echo "FAILED: ${t##*/}"
    fail=$((fail + 1))
  fi
done
echo "$ran test files, $fail failed; $((passed + failed)) assertions, $failed failed"
[ "$ran" -gt 0 ] && [ "$fail" -eq 0 ]
