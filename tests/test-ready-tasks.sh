#!/usr/bin/env bash
# Tests for bin/cstack-ready-tasks, in temp git repos, with a stub cstack-state.
set -u

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)
RT="$root/bin/cstack-ready-tasks"
PATH="$here/fixtures/ready-tasks/bin:$PATH"
export PATH

work=$(mktemp -d "${TMPDIR:-/tmp}/test-ready-tasks.XXXXXX")
trap 'rm -rf "$work"' EXIT
export CSTACK_STUB_DIR="$work/state"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

pass=0; fail=0; current=
t() { current=$1; }
ok() { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); echo "FAIL [$current] $1"; echo "--- output:"; echo "$OUT" | sed 's/^/    /'; }

# expect_line <regex>: some output line matches (grep -E, anchored by caller)
expect() { if echo "$OUT" | grep -Eq -- "$1"; then ok; else bad "expected line matching: $1"; fi; }
expect_not() { if echo "$OUT" | grep -Eq -- "$1"; then bad "unexpected line matching: $1"; else ok; fi; }
expect_rc() { if [ "$RC" -eq "$1" ]; then ok; else bad "expected exit $1, got $RC"; fi; }

n=0
# new_repo: repo with branch feat, spec folder specs/feat, SPEC.md with S1..S3,
# and a state file holding the event feature line.
new_repo() {
  n=$((n + 1))
  R="$work/repo$n"
  mkdir -p "$R"
  git -C "$R" init -q
  git -C "$R" checkout -q -b main
  echo base > "$R/README"
  git -C "$R" add README && git -C "$R" commit -qm base
  git -C "$R" checkout -q -b feat
  mkdir -p "$R/specs/feat"
  printf '# Spec\n\n### S1 First\n\n### S2 Second\n\nprose ### S9 not a heading\n### S3 Third\n' > "$R/specs/feat/SPEC.md"
  SPEC="$R/specs/feat"
  mkdir -p "$CSTACK_STUB_DIR/feat"
  STATE="$CSTACK_STUB_DIR/feat/state"
  echo "event feature feat $R done" > "$STATE"
}

# plan: rows on stdin, one per line, written inside the fenced table.
plan() {
  {
    echo "# Plan"
    echo
    echo '```'
    echo 'id | milestone | scenarios | after | writes | weight | verify'
    echo '---|---|---|---|---|---|---'
    cat
    echo '```'
  } > "$SPEC/plan.md"
}

state() { echo "$*" >> "$STATE"; }

run() { OUT=$("$RT" "$SPEC" feat 2>&1); RC=$?; }
check() { OUT=$("$RT" --check "$SPEC" 2>&1); RC=$?; }

# merge_task <id>: commit on a task branch, gate-style --no-ff merge into feat; prints the sha.
merge_task() {
  git -C "$R" checkout -q -b "cstack/feat/$1" feat
  echo "$1" > "$R/$1.txt"
  git -C "$R" add "$1.txt" && git -C "$R" commit -qm "$1"
  git -C "$R" checkout -q feat
  git -C "$R" merge -q --no-ff -m "merge $1" "cstack/feat/$1"
  git -C "$R" rev-parse HEAD
}

# ---------------------------------------------------------------------------
t "basic: no state lines"
new_repo
plan <<'EOF'
t1 | m1 | S1 | - | src/a/ | light | unit tests
t2 | m1 | S2 | t1 | src/b/ | heavy | e2e
t3 | m1 | S3 | | docs/ | light | lint
EOF
run
expect_rc 0
expect '^ready t1 light branch cstack/feat/t1$'
expect '^ready t3 light branch cstack/feat/t3$'
expect '^waiting t2: after t1 \(not merged\)$'
expect '^slots: 5 cap, 0 running, 5 free$'
expect '^machine: load [0-9.?]+/[0-9?]+ cores, swap .* used, heavy running 0$'
expect '^running: none$'
expect_not '^error'

t "merged is read from git via the sha line"
sha=$(merge_task t1)
state "running t1 pid 123"
state "running t1 agent-1 .claude/worktrees/agent-1 cstack/feat/t1,worktree-agent-1 pid 123"
state "merged t1 $sha"
git -C "$R" branch -q -D cstack/feat/t1   # task branches are deleted after cleanup
run
expect_rc 0
expect '^ready t2 heavy branch cstack/feat/t2$'
expect '^merged: t1$'
expect_not '^waiting t2'

t "merged sha not in the feature branch is an error"
new_repo
plan <<'EOF'
t1 | m1 | S1,S2,S3 | - | src/ | light | unit
t2 | m1 | - | t1 | lib/ | light | unit
EOF
git -C "$R" checkout -q -b elsewhere main
echo x > "$R/x" && git -C "$R" add x && git -C "$R" commit -qm x
other=$(git -C "$R" rev-parse HEAD)
git -C "$R" checkout -q feat
state "merged t1 $other"
run
expect_rc 1
expect "^error: merged line for t1: sha $other is not in the feature branch$"
expect '^waiting t1: validation error'
expect '^waiting t2: after t1 \(not merged\)$'

t "last state line wins"
new_repo
plan <<'EOF'
t1 | m1 | S1,S2,S3 | - | src/ | light | unit
EOF
sha=$(merge_task t1)
state "running t1 pid 1"
state "abandoned t1 wt1 b1 wip deadbeef"
state "running t1 pid 2"
state "merged t1 $sha"
state "later L1 something else"
state "replan add t9 because"
state "impact t1 renamed foo"
state "later-done L1"
run
expect_rc 0
expect '^ready: none$'
expect '^done: every task in the table is merged$'

t "running tasks take slots; the cap is 5"
new_repo
plan <<'EOF'
t1 | m1 | S1 | - | a/ | heavy | e2e
t2 | m1 | S2 | - | b/ | light | unit
t3 | m1 | S3 | - | c/ | light | unit
t4 | m1 | - | - | d/ | light | unit
t5 | m1 | - | - | e/ | light | unit
t6 | m1 | - | - | f/ | light | unit
t7 | m1 | - | - | g/ | light | unit
EOF
state "running t1 pid 1"
state "running t1 agent-a .claude/worktrees/agent-a cstack/feat/t1,worktree-agent-a pid 1"
state "running r1 writes z/ findings 2,5 pid 1"
run
expect_rc 0
expect '^slots: 5 cap, 2 running, 3 free$'
expect '^ready t2 '
expect '^ready t3 '
expect '^ready t4 '
expect_not '^ready t5'
expect '^waiting t5: slot \(no free slot\)$'
expect '^waiting t6: slot'
expect '^waiting t7: slot'
expect_not '^ready t1'
expect_not 'r1:'
expect '^running: t1 r1$'
expect 'heavy running 1$'

t "slots never go below zero"
new_repo
plan <<'EOF'
t1 | m1 | S1,S2,S3 | - | a/ | light | unit
EOF
for i in 1 2 3 4 5 6; do state "running r$i writes q$i/ pid 1"; done
run
expect '^slots: 5 cap, 6 running, 0 free$'
expect '^waiting t1: slot'

t "overlap by path prefix needs an edge"
new_repo
plan <<'EOF'
t1 | m1 | S1 | - | src/ | light | unit
t2 | m1 | S2 | - | src/api/handler.ts | light | unit
t3 | m1 | S3 | - | srcx/, docs/a | light | unit
t4 | m1 | - | - | docs/ab.md | light | unit
EOF
run
expect_rc 1
expect '^error: t1 and t2: write-sets overlap \(src/ vs src/api/handler.ts\)'
expect '^error: t3 and t4: write-sets overlap \(docs/a vs docs/ab.md\)'
expect '^waiting t1: validation error'
expect '^waiting t2: validation error'
expect_not 'error: t1 and t3'
check
expect_rc 1
expect '^error: t1 and t2: write-sets overlap'

t "overlap ordered by a transitive edge is fine"
plan <<'EOF'
t1 | m1 | S1 | - | src/ | light | unit
t2 | m1 | S2 | t1 | lib/ | light | unit
t3 | m1 | S3 | t2 | src/api/ | light | unit
EOF
check
expect_rc 0
expect '^ok: 3 tasks, 3 scenarios$'

t "a running r<n> holds its write-set"
new_repo
plan <<'EOF'
t1 | m1 | S1 | - | lib/x/ | light | unit
t2 | m1 | S2,S3 | - | app/ | light | unit
EOF
state "running r1 writes lib/,tools/ findings 2 pid 9"
state "running r1 agent-r .claude/worktrees/agent-r cstack/feat/r1,worktree-agent-r pid 9"
run
expect '^waiting t1: write-set overlaps running r1 \(lib/x/ vs lib/\)$'
expect '^ready t2 '
t "a running r<n> writes list with spaces holds every path"
new_repo
plan <<'EOF2'
t1 | m1 | S1 | - | src/z/a.ts | light | unit
t2 | m1 | S2 | - | src/d/b.ts | light | unit
t3 | m1 | S3 | - | app/ | light | unit
EOF2
state "running r1 writes src/z/, src/d/ findings 1 pid 1"
run
expect '^waiting t1: write-set overlaps running r1 \(src/z/a.ts vs src/z/\)$'
expect '^waiting t2: write-set overlaps running r1 \(src/d/b.ts vs src/d/\)$'
expect '^ready t3 '

t "a merged or abandoned r<n> holds nothing"
state "merged r1 0000000"
run
expect '^ready t1 '
expect_not 'merged line for r1'
expect_rc 0

t "a running table task holds its table write-set"
new_repo
plan <<'EOF'
t1 | m1 | S1 | - | lib/ | light | unit
t2 | m1 | S2,S3 | t1 | lib/x | light | unit
EOF
state "abandoned t1 wt b"
state "running t1 pid 1"
run
expect '^waiting t2: after t1 \(not merged\); write-set overlaps running t1 \(lib/x vs lib/\)$'

t "after: user and deploy events"
new_repo
plan <<'EOF'
t1 | m1 | S1,S2 | user:recheck-toasts, deploy:5 | a/ | light | unit
t2 | m1 | - | user:S3 | b/ | light | unit
EOF
run
expect_rc 0
expect '^waiting t1: waiting on event user:recheck-toasts, deploy:5$'
expect '^waiting t2: waiting on event user:S3$'
expect_not 'S3 is covered by no row'
state "event user:recheck-toasts done"
state "event deploy:5"
run
expect '^waiting t1: waiting on event deploy:5$'
state "event deploy:5 done"
state "event user:S3 done"
run
expect '^ready t1 '
expect '^ready t2 '

t "blocked then resumed: wip and the next branch number"
new_repo
plan <<'EOF'
t1 | m1 | S1 | t3 | a/ | light | unit
t3 | m1 | S2,S3 | - | b/ | light | unit
EOF
state "running t1 pid 1"
state "running t1 agent-1 .claude/worktrees/agent-1 cstack/feat/t1,worktree-agent-1 pid 1"
state "abandoned t1 .claude/worktrees/agent-1 cstack/feat/t1,worktree-agent-1 wip abc1234"
run
expect '^waiting t1: after t3 \(not merged\)$'
expect '^ready t3 light branch cstack/feat/t3$'
sha=$(merge_task t3)
state "merged t3 $sha"
run
expect '^ready t1 light branch cstack/feat/t1-2 wip abc1234$'

t "a retry uses the newest wip on any abandoned line"
new_repo
plan <<'EOF'
t1 | m1 | S1,S2,S3 | - | a/ | light | unit
EOF
state "abandoned t1 wt1 cstack/feat/t1,worktree-agent-1 wip 1111111"
state "abandoned t1 wt2 cstack/feat/t1-2,worktree-agent-2 wip 2222222"
state "running t1 pid 5"
state "abandoned t1 wt3 cstack/feat/t1-3,worktree-agent-3"
run
expect '^ready t1 light branch cstack/feat/t1-4 wip 2222222$'

t "abandoned with no wip anywhere"
new_repo
plan <<'EOF'
t1 | m1 | S1,S2,S3 | - | a/ | light | unit
EOF
state "abandoned t1 wt1 cstack/feat/t1,worktree-agent-1"
run
expect '^ready t1 light branch cstack/feat/t1-2$'

t "spawn failed twice"
new_repo
plan <<'EOF'
t1 | m1 | S1 | - | a/ | light | unit
t2 | m1 | S2,S3 | - | b/ | light | unit
EOF
state "running t1 pid 1"
state "abandoned t1 -"
state "running t1 pid 1"
state "abandoned t1 none"
state "running t2 pid 1"
state "abandoned t2 -"
state "running t2 pid 1"
state "running t2 agent-2 .claude/worktrees/agent-2 cstack/feat/t2-2,worktree-agent-2 pid 1"
state "abandoned t2 .claude/worktrees/agent-2 cstack/feat/t2-2,worktree-agent-2"
state "running t2 pid 1"
state "abandoned t2 -"
run
expect '^waiting t1: spawn failed twice$'
expect '^ready t2 light branch cstack/feat/t2-4$'

t "r<n> as a table id is rejected"
new_repo
plan <<'EOF'
r1 | m1 | S1,S2,S3 | - | a/ | light | unit
EOF
check
expect_rc 1
expect '^error: task id r1 is reserved'

t "validation errors name their rows; the rest still run"
new_repo
plan <<'EOF'
t1 | m1 | S1 | - | all the ui files | light | unit
t2 | m1 | S2 | t99 | b/ | light | unit
t3 | m1 | S4 | - | c/ | light | unit
t4 | m1 | S2 | - | d/ | light |
t5 | m1 | - | t6 | e/ | light | unit
t6 | m1 | - | t7 | f/ | light | unit
t7 | m1 | - | t5 | g/ | light | unit
t8 | m1 | - | t7 | h/ | light | unit
t9 | m1 | - | - | specs/ | light | unit
t10 | m1 | - | - | .claude/skills/verify-app/features/x.md | light | unit
t11 | m1 | - | - | .claude/skills/verify-app/scripts/ | medium | unit
t12 | m1 | - | - | .claude/skills/ | light | unit
t13 | m1 | - | - | ok/ | light | unit
t14 | m1 | - | - | /abs/path | light | unit
t15 | m1 | - | - | ../up | light | unit
t16 | m1 | - | - |
EOF
check
expect_rc 1
expect '^error: t1: writes "all the ui files" is not a path$'
expect '^error: t2: after names t99, which is not in the table$'
expect '^error: t3: scenario S4 is not in SPEC.md$'
expect '^error: t4: empty verify$'
expect '^error: cycle in after: t5 t6 t7$'
expect_not 'cycle in after:.*t8'
expect '^error: t9: writes specs/ covers the spec folder'
expect '^error: t10: writes .claude/skills/verify-app/features/x.md covers verify skill features/'
expect '^error: t11: weight must be heavy or light'
expect_not 'error: t11: writes'
expect '^error: t12: writes .claude/skills/ covers verify skill features/'
expect '^error: scenario S3 is covered by no row'
expect '^error: t14: writes "/abs/path" is not a repo-relative'
expect '^error: t15: writes "../up" is not a repo-relative'
expect '^error: plan.md line [0-9]+: expected 7 columns, found 5$'
run
expect_rc 1
expect '^ready t13 light branch cstack/feat/t13$'
expect '^waiting t8: after t7 \(not merged\)$'
for id in t1 t2 t3 t4 t5 t6 t7 t9 t10 t11 t12 t14 t15; do
  expect "^waiting $id: validation error"
done
expect '^error: scenario S3 is covered by no row'

t "duplicate ids"
new_repo
plan <<'EOF'
t1 | m1 | S1,S2,S3 | - | a/ | light | unit
t1 | m1 | - | - | b/ | light | unit
EOF
check
expect '^error: task id t1 appears twice$'

t "no SPEC.md skips coverage (refactor route)"
new_repo
rm "$SPEC/SPEC.md"
plan <<'EOF'
t1 | m1 | - | - | a/ | light | unit
t2 | m1 | S42 | t1 | b/ | light | unit
EOF
check
expect_rc 0
expect '^ok: 2 tasks, 0 scenarios$'

t "no task table, no plan, bad args"
new_repo
echo "no table here" > "$SPEC/plan.md"
check
expect_rc 2
expect 'no task table'
OUT=$("$RT" "$SPEC" 2>&1); RC=$?
expect_rc 2
expect '^usage:'
rm "$SPEC/plan.md"
check
expect_rc 2
expect 'no plan.md'

t "table outside a fence is ignored; prose fences are skipped"
new_repo
cat > "$SPEC/plan.md" <<'EOF'
# Plan
id | milestone | scenarios | after | writes | weight | verify
x1 | m1 | S1 | - | a/ | light | unit

```
some diagram
```

```
| id | milestone | scenarios | after | writes | weight | verify |
|----|-----------|-----------|-------|--------|--------|--------|
| t1 | m1 | S1,S2,S3 | - | ./a/ | light | unit |
```
EOF
run
expect_rc 0
expect '^ready t1 light branch cstack/feat/t1$'
expect_not 'x1'

t "missing event feature line falls back to the feature name"
new_repo
plan <<'EOF'
t1 | m1 | S1,S2,S3 | - | a/ | light | unit
t2 | m1 | - | t1 | b/ | light | unit
EOF
sha=$(merge_task t1)
: > "$STATE"
state "merged t1 $sha"
run
expect '^error: no event feature line in the state; using branch feat$'
expect '^ready t2 '

t "state that cannot be read stops the run"
new_repo
plan <<'EOF'
t1 | m1 | S1,S2,S3 | - | a/ | light | unit
EOF
OUT=$("$RT" "$SPEC" nosuch 2>&1); RC=$?
expect_rc 2
expect 'cstack-state nosuch show failed'

t "runs from outside the repo with the real cstack-state"
new_repo
plan <<'EOF2'
t1 | m1 | S1,S2,S3 | - | a/ | light | unit
EOF2
realbin="$work/realbin"
mkdir -p "$realbin"
ln -s "$root/bin/cstack-state" "$realbin/cstack-state"
(cd "$R" && PATH="$realbin:$PATH" cstack-state feat init && PATH="$realbin:$PATH" cstack-state feat append "event feature feat $R done") >/dev/null
outside="$work/outside"
mkdir -p "$outside"
OUT=$(cd "$outside" && GIT_CEILING_DIRECTORIES="$work" PATH="$realbin:$PATH" "$RT" "$SPEC" feat 2>&1); RC=$?
expect_rc 0
expect '^ready t1 '

echo "test-ready-tasks: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
