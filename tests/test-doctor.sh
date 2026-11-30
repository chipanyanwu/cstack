#!/bin/bash
. "$(dirname "$0")/lib.sh"
echo "cstack-doctor"
# A fake plugin dir: bin/cstack-doctor next to agents/.
P=$TMP_ROOT/plugin
mkdir -p "$P/bin" "$P/agents"
cp "$BIN/cstack-doctor" "$P/bin/"
for n in scout worker fixer gate reviewer verifier; do echo "---" > "$P/agents/$n.md"; done
D=$P/bin/cstack-doctor
A=$HOME/.claude/agents

# clean machine: no ~/.claude at all
out=$("$D" --hook); rc=$?
rc_is "hook clean exits 0" 0 $rc
eq "hook clean prints nothing" "" "$out"
"$D" >/dev/null; rc_is "report clean exits 0" 0 $?
"$D" --fix >/dev/null; rc_is "fix clean exits 0" 0 $?

# user agents: two clash, orchestrator doesn't
mkdir -p "$A"
echo mine-worker > "$A/worker.md"
echo mine-gate > "$A/gate.md"
echo orch > "$A/orchestrator.md"
cat > "$HOME/.claude/CLAUDE.md" <<'MD'
# Notes
- Spawn agents by name: `worker` implements one task, `gate` merges.
- Review findings go to `fixer`, one per area.
- Always spawn cstack:worker here.
- The gate on the fence is green.
- Use the orchestrator.
MD

out=$("$D" --hook); rc=$?
rc_is "hook with clashes exits 0" 0 $rc
eq "hook line" 'cstack: `~/.claude/agents/{gate,worker}.md` clash with cstack'"'"'s agents; ask me to retire them (`cstack-doctor --fix`). Until they are retired, always spawn the `cstack:` name.' "$out"
eq "hook prints one line" 1 "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"

out=$("$D"); rc=$?
rc_nonzero "report exits non-zero while a clash remains" $rc
contains "report names worker" "clash: $A/worker.md" "$out"
contains "report names gate" "clash: $A/gate.md" "$out"
case $out in *orchestrator*) bad "orchestrator is not a clash" ;; *) ok ;; esac
contains "report CLAUDE.md:2 (spawn line)" "$HOME/.claude/CLAUDE.md:2:" "$out"
contains "report CLAUDE.md:3 (backticked fixer)" "$HOME/.claude/CLAUDE.md:3:" "$out"
case $out in *"CLAUDE.md:4:"*) bad "cstack:worker is not a bare name" ;; *) ok ;; esac
case $out in *"CLAUDE.md:5:"*) bad "plain prose 'gate' is not a spawn line" ;; *) ok ;; esac
case $out in *"CLAUDE.md:6:"*) bad "orchestrator line not reported" ;; *) ok ;; esac
[ -f "$A/worker.md" ] && ok || bad "report moves nothing"

# --fix with one file already retired: refuses to overwrite it
mkdir -p "$A/.cstack-retired"
echo old-gate > "$A/.cstack-retired/gate.md"
cp "$HOME/.claude/CLAUDE.md" "$TMP_ROOT/claude.before"
out=$("$D" --fix); rc=$?
rc_nonzero "fix exits non-zero while a clash remains" $rc
eq "worker moved" "mine-worker" "$(cat "$A/.cstack-retired/worker.md" 2>/dev/null)"
[ -e "$A/worker.md" ] && bad "worker.md gone from agents" || ok
eq "gate left in place" "mine-gate" "$(cat "$A/gate.md")"
eq "retired gate not overwritten" "old-gate" "$(cat "$A/.cstack-retired/gate.md")"
contains "fix reports the refusal" "not moved: $A/gate.md" "$out"
eq "orchestrator untouched" "orch" "$(cat "$A/orchestrator.md")"
cmp -s "$HOME/.claude/CLAUDE.md" "$TMP_ROOT/claude.before" && ok || bad "fix never edits CLAUDE.md"
eq "hook names the remaining clash" 'cstack: `~/.claude/agents/gate.md` clash with cstack'"'"'s agents; ask me to retire them (`cstack-doctor --fix`). Until they are retired, always spawn the `cstack:` name.' "$("$D" --hook)"

# clear the refusal, fix again: clean
rm "$A/.cstack-retired/gate.md"
"$D" --fix >/dev/null; rc_is "fix exits 0 once all are moved" 0 $?
eq "gate moved" "mine-gate" "$(cat "$A/.cstack-retired/gate.md")"
"$D" >/dev/null; rc_is "report exits 0 after fix" 0 $?
eq "hook prints nothing after fix" "" "$("$D" --hook)"

# a symlinked agent counts as a clash
ln -s /nonexistent "$A/scout.md"
"$D" >/dev/null; rc_nonzero "a dangling symlink is a clash" $?

"$D" --bogus 2>/dev/null; rc_is "unknown flag exits 2" 2 $?

finish
