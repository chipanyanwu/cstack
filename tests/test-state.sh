#!/bin/bash
. "$(dirname "$0")/lib.sh"
echo "cstack-state"
S=$BIN/cstack-state
R=$TMP_ROOT/repo
new_repo "$R"
cd "$R" || exit 1
common=$(git rev-parse --path-format=absolute --git-common-dir)

# init / path
"$S" feat init; rc_is "init" 0 $?
eq "path" "$common/cstack/feat" "$("$S" feat path)"
[ -f "$common/cstack/feat/state" ] && ok || bad "init creates the state file"
eq "show empty" "" "$("$S" feat show)"

# append keeps quotes and $ intact
line='later L1 fix "the $HOME thing" and '"'"'$(rm -rf x)'"'"' `echo hi` \n done'
"$S" feat append "$line"; rc_is "append" 0 $?
eq "append keeps quotes and \$" "$line" "$("$S" feat show)"
"$S" feat append running t1 pid 123
eq "append joins args" "running t1 pid 123" "$("$S" feat show | tail -n 1)"
"$S" feat init
eq "init keeps an existing state" 2 "$("$S" feat show | wc -l | tr -d ' ')"
"$S" feat append "$(printf 'a\nb')" 2>/dev/null; rc_nonzero "append rejects a newline" $?
"$S" feat append 2>/dev/null; rc_nonzero "append needs a line" $?
"$S" nope append x 2>/dev/null; rc_nonzero "append without init fails" $?
"$S" nope show 2>/dev/null; rc_nonzero "show without init fails" $?
"$S" ../x init 2>/dev/null; rc_nonzero "rejects a name with /" $?
"$S" -x init 2>/dev/null; rc_nonzero "rejects a name starting with -" $?

# write
printf 'finding 1\n$x "q"\n' | "$S" feat write review.md; rc_is "write" 0 $?
eq "write content" "$(printf 'finding 1\n$x "q"')" "$(cat "$common/cstack/feat/review.md")"
echo n | "$S" feat write notes/scout.md; rc_is "write into a subdir" 0 $?
eq "write subdir content" "n" "$(cat "$common/cstack/feat/notes/scout.md")"
echo x | "$S" feat write state 2>/dev/null; rc_nonzero "write refuses the state file" $?
echo x | "$S" feat write ../evil 2>/dev/null; rc_nonzero "write refuses .." $?
echo x | "$S" feat write /tmp/evil 2>/dev/null; rc_nonzero "write refuses an absolute path" $?
eq "state unchanged by refused writes" 2 "$("$S" feat show | wc -l | tr -d ' ')"

# --list and --status from a worktree resolve to the same common dir
git worktree add -q -b feat "$R/.claude/worktrees/feat" 2>/dev/null
"$S" feat append "event feature feat $R/.claude/worktrees/feat done"
"$S" feat append "running t2 pid 1"
"$S" feat append "running t2 agent1 /wt cstack/feat/t2 pid 1"
"$S" feat append "running t3 pid 1"
"$S" feat append "merged t3 abc123"
"$S" feat append "abandoned t1 /wt cstack/feat/t1"
"$S" feat append "running r1 writes bin/ findings 2,5 pid 1"
"$S" feat append "event plan-approved done"
"$S" other init
"$S" other append "event spec-approved done"
"$S" "sp ace" init 2>/dev/null; rc_nonzero "rejects a name with a space" $?
cd "$R/.claude/worktrees/feat" || exit 1
eq "path from a worktree" "$common/cstack/feat" "$("$S" feat path)"
eq "--list" "$(printf 'feat\tfeat\t%s' "$R/.claude/worktrees/feat")" "$("$S" --list)"
eq "--status" "cstack state: feat, 2 running, worktree $R/.claude/worktrees/feat" "$("$S" --status)"
cd "$R" || exit 1

# a worktree path with a space
"$S" sp init
"$S" sp append "event feature sp /a b/c done"
eq "--list keeps a worktree with a space" "$(printf 'sp\tsp\t/a b/c')" "$("$S" --list | grep '^sp')"
eq "--status with nothing running" "cstack state: sp, 0 running, worktree /a b/c" "$("$S" --status | grep ' sp,')"

# delete
"$S" feat delete; rc_is "delete" 0 $?
[ -e "$common/cstack/feat" ] && bad "delete removes the dir" || ok
"$S" feat delete; rc_is "delete of a missing feature succeeds" 0 $?
"$S" feat show 2>/dev/null; rc_nonzero "show after delete fails" $?

# a repo with no state at all
R2=$TMP_ROOT/repo2
new_repo "$R2"
cd "$R2" || exit 1
eq "--status with no state prints nothing" "" "$("$S" --status)"
eq "--list with no state prints nothing" "" "$("$S" --list)"

# outside a repo
O=$TMP_ROOT/outside
mkdir -p "$O"
cd "$O" || exit 1
for args in "feat init" "feat show" "feat append x" "feat write f" "feat path" "feat delete" "--list"; do
  err=$("$S" $args 2>&1 </dev/null); rc=$?
  rc_nonzero "outside a repo: $args" $rc
  contains "outside a repo: $args says so" "not a git repository" "$err"
done
out=$("$S" --status 2>&1); rc=$?
rc_is "outside a repo: --status exits 0" 0 $rc
eq "outside a repo: --status prints nothing" "" "$out"

finish
