#!/usr/bin/env bash
# Tests for bin/cstack-verify-stale, in temp git repos.
set -u

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)
VS="$root/bin/cstack-verify-stale"

work=$(mktemp -d "${TMPDIR:-/tmp}/test-verify-stale.XXXXXX")
trap 'rm -rf "$work"' EXIT
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

pass=0; fail=0; current=
t() { current=$1; }
ok() { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); echo "FAIL [$current] $1"; echo "--- output:"; echo "$OUT" | sed 's/^/    /'; }
expect() { if echo "$OUT" | grep -Eq -- "$1"; then ok; else bad "expected line matching: $1"; fi; }
expect_not() { if echo "$OUT" | grep -Eq -- "$1"; then bad "unexpected line matching: $1"; else ok; fi; }
expect_rc() { if [ "$RC" -eq "$1" ]; then ok; else bad "expected exit $1, got $RC"; fi; }

commit() { git -C "$R" add -A && git -C "$R" commit -qm "$1"; git -C "$R" rev-parse HEAD; }
edit() { mkdir -p "$(dirname "$R/$1")"; echo "$2" >> "$R/$1"; }

n=0
# new_repo: a repo with src/, a verify skill with three features, all verified at BASE.
new_repo() {
  n=$((n + 1))
  R="$work/repo$n"
  mkdir -p "$R"
  git -C "$R" init -q
  edit src/editor/view.ts a
  edit src/editor/model.ts a
  edit src/search/index.ts a
  edit src/other.ts a
  edit package.json '{}'
  edit docs/readme.md a
  BASE=$(commit base)
  SK="$R/.claude/skills/verify-app"
  mkdir -p "$SK/features"
  printf '# Verify app\n\nshared-paths: `package.json`, src/lib/\n' > "$SK/SKILL.md"
  printf '# Features\n\n- editor.md\n- search.md\n' > "$SK/features/README.md"
  printf '# Editor\n\nsources: src/editor/\nverified-at: %s\n' "$BASE" > "$SK/features/editor.md"
  printf '# Search\n\n- **sources:** `src/search/index.ts`, `src/search/query.ts`\n- **verified-at:** %s\n' "$BASE" > "$SK/features/search.md"
  printf -- '---\nsources: src/other.ts docs/\nverified-at: %s\n---\n# Other\n' "$BASE" > "$SK/features/other.md"
  commit "verify skill" >/dev/null
}

run() { OUT=$("$VS" "$@" 2>&1); RC=$?; }

# ---------------------------------------------------------------------------
t "nothing changed: all fresh"
new_repo
run "$SK"
expect_rc 0
expect "^fresh features/editor.md \(verified-at $BASE\)$"
expect '^fresh features/search.md '
expect '^fresh features/other.md '
expect '^stale 0 of 3$'
expect_not 'README'

t "the skill dir defaults to the one verify skill in the repo"
OUT=$(cd "$R/src" && "$VS" 2>&1); RC=$?
expect_rc 0
expect '^stale 0 of 3$'

t "a change under a source path marks only that feature"
edit src/editor/view.ts b
commit "edit editor" >/dev/null
run "$SK"
expect "^stale features/editor.md: sources changed since $BASE: src/editor/view.ts$"
expect '^fresh features/search.md '
expect '^fresh features/other.md '
expect '^stale 1 of 3$'

t "list-marker and backtick forms, and file sources"
edit src/search/query.ts new
commit "add query" >/dev/null
run "$SK"
expect "^stale features/search.md: sources changed since $BASE: src/search/query.ts$"
expect '^fresh features/other.md '

t "a shared-paths change marks everything"
new_repo
edit package.json '{"x":1}'
commit "deps" >/dev/null
run "$SK"
expect "^stale features/editor.md: shared path changed since $BASE: package.json$"
expect '^stale features/search.md: shared path changed'
expect '^stale features/other.md: shared path changed'
expect '^stale 3 of 3$'

t "a shared path prefix (directory) counts too"
new_repo
edit src/lib/util.ts x
commit "lib" >/dev/null
run "$SK"
expect '^stale 3 of 3$'

t "shared-paths in features/README.md are read too"
new_repo
printf '# Features\nshared-paths: docs/\n' > "$SK/features/README.md"
commit "readme" >/dev/null
edit docs/guide.md x
commit "docs" >/dev/null
run "$SK"
expect '^stale features/editor.md: shared path changed since .*: docs/guide.md$'

t "re-verified at a later commit is fresh again"
new_repo
edit src/editor/model.ts b
NEW=$(commit "edit model")
run "$SK"
expect '^stale features/editor.md'
sed -i.bak "s/^verified-at: .*/verified-at: $NEW/" "$SK/features/editor.md" && rm "$SK/features/editor.md.bak"
commit "bump verified-at" >/dev/null
run "$SK"
expect "^fresh features/editor.md \(verified-at $NEW\)$"

t "the diff covers both sides of a merge (either verified-at sha)"
new_repo
git -C "$R" checkout -q -b side
edit src/editor/view.ts side
SIDE=$(commit side)
git -C "$R" checkout -q -
edit src/editor/model.ts main
commit main >/dev/null
git -C "$R" merge -q --no-edit side
sed -i.bak "s/^verified-at: .*/verified-at: $SIDE/" "$SK/features/editor.md" && rm "$SK/features/editor.md.bak"
commit "verified on side" >/dev/null
run "$SK"
expect "^stale features/editor.md: sources changed since $SIDE: src/editor/model.ts$"

t "missing or bad verified-at, missing sources"
new_repo
printf '# New\nsources: src/new/\n' > "$SK/features/new.md"
printf '# Pending\nsources: src/new/\nverified-at: none\n' > "$SK/features/pending.md"
printf '# Bad\nsources: src/\nverified-at: 0123456789abcdef0123\n' > "$SK/features/bad.md"
printf '# Nosrc\nverified-at: %s\n' "$BASE" > "$SK/features/nosrc.md"
commit "more" >/dev/null
run "$SK"
expect '^stale features/new.md: never verified'
expect '^stale features/pending.md: never verified'
expect '^stale features/bad.md: verified-at 0123456789abcdef0123 is not a commit'
expect '^stale features/nosrc.md: no sources: line$'
expect '^stale 4 of 7$'

t "uncommitted edits are not counted; --head picks the commit"
new_repo
edit src/editor/view.ts dirty
run "$SK"
expect '^fresh features/editor.md'
git -C "$R" stash -q
git -C "$R" checkout -q -b later
edit src/other.ts b
commit later >/dev/null
git -C "$R" checkout -q -
run "$SK" --head later
expect '^stale features/other.md: sources changed'
run "$SK"
expect '^fresh features/other.md'

t "a feature file change alone does not mark it stale"
new_repo
echo "more notes" >> "$SK/features/editor.md"
commit notes >/dev/null
run "$SK"
expect '^fresh features/editor.md'

t "errors: no skill, several skills, bad head, not a repo"
new_repo
run "$SK" --head nosuchref
expect_rc 2
expect 'not a commit: nosuchref'
mkdir -p "$R/.claude/skills/verify-two/features"
OUT=$(cd "$R" && "$VS" 2>&1); RC=$?
expect_rc 2
expect 'several verify skills'
rm -rf "$R/.claude"
OUT=$(cd "$R" && "$VS" 2>&1); RC=$?
expect_rc 2
expect 'no verify skill'
mkdir -p "$work/norepo/features"
run "$work/norepo"
expect_rc 2
expect 'not inside a git repository'
run "$SK" extra
expect_rc 2

echo "test-verify-stale: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
