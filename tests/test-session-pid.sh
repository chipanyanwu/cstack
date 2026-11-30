#!/bin/bash
. "$(dirname "$0")/lib.sh"
echo "cstack-session-pid"

# Run it from a shell, as the Bash tool does: it prints that shell's parent, which is
# this test script. No $(...) and a trailing ":" so neither layer forks or execs away.
run() { bash -c '"$1"; :' _ "$BIN/cstack-session-pid" > "$TMP_ROOT/out"; }
run; rc=$?
out=$(cat "$TMP_ROOT/out")
rc_is "exits 0" 0 $rc
eq "prints the parent of the calling shell" "$$" "$out"
case $out in ''|*[!0-9]*) bad "output is a number: $out" ;; *) ok ;; esac
run; eq "stable across calls" "$out" "$(cat "$TMP_ROOT/out")"

finish
