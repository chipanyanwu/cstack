# Shared helpers for tests/test-*.sh (sourced, not run).
BIN=$(cd "$(dirname "${BASH_SOURCE[0]}")/../bin" && pwd -P)
TESTS_FAILED=0
TESTS_PASSED=0
TMP_ROOT=$(mktemp -d "${TMPDIR:-/tmp}/cstack-test.XXXXXX")
TMP_ROOT=$(cd "$TMP_ROOT" && pwd -P)
trap 'rm -rf "$TMP_ROOT"' EXIT
# Never let git find a repo above the temp dirs, and never touch the real ~/.claude.
export GIT_CEILING_DIRECTORIES=$TMP_ROOT
export HOME=$TMP_ROOT/home
mkdir -p "$HOME"
export GIT_CONFIG_NOSYSTEM=1
git config --global user.email test@example.com
git config --global user.name test
git config --global init.defaultBranch main

ok() { TESTS_PASSED=$((TESTS_PASSED + 1)); }
bad() { TESTS_FAILED=$((TESTS_FAILED + 1)); echo "  FAIL: $1"; }
eq() { # eq <name> <expected> <actual>
  if [ "$2" = "$3" ]; then ok; else bad "$1"; printf '    expected: %s\n    actual:   %s\n' "$2" "$3"; fi
}
contains() { # contains <name> <needle> <haystack>
  case $3 in *"$2"*) ok ;; *) bad "$1"; printf '    missing: %s\n    in:      %s\n' "$2" "$3" ;; esac
}
rc_is() { # rc_is <name> <expected-rc> <actual-rc>
  if [ "$2" = "$3" ]; then ok; else bad "$1 (rc $3, expected $2)"; fi
}
rc_nonzero() { if [ "$2" -ne 0 ]; then ok; else bad "$1 (rc 0, expected non-zero)"; fi; }
finish() {
  echo "  $TESTS_PASSED passed, $TESTS_FAILED failed"
  [ "$TESTS_FAILED" -eq 0 ]
}
new_repo() { # new_repo <dir>: a repo with one commit
  mkdir -p "$1" && git -C "$1" init -q && git -C "$1" commit -q --allow-empty -m init
}
