# Continuing a feature

For "continue X", or when the core invoked orchestrate after a compaction. Do the steps in
order; `<wt>` is X's feature worktree, `<pid>` what `cstack-session-pid` prints now.

## 1. Sweep finished features

Run cstack:build's first step (`${CLAUDE_PLUGIN_ROOT}/skills/build/SKILL.md`, "First step"): for
each feature `cstack-state --list` prints, a MERGED PR gets gate's post-merge sweep and an
`event dropped done` line the dropped-feature sweep; relay each report verbatim.

## 2. Find X

`cstack-state --list` gives X's branch and worktree; read `cstack-state X show`. The spec folder
is `specs/X/` inside the worktree, or the repo's own location.

If X has no state dir:
- `gh pr view X --json state` is MERGED: say "X merged and was swept", and stop.
- An untracked draft is at the spec folder path in the session's checkout (`specs/X/SPEC.md` or
  the repo's location): resume `cstack:make-spec` at its gate (restatement and approval), and stop.
- Otherwise say so and list the features `cstack-state --list` prints. A feature of another repo
  is found only from a session started in that repo.

If X's state has `event dropped done`, or its PR is MERGED: report what step 1's sweep left (or
retried), and build nothing.

## 3. Before the plan is approved

No `event plan-approved done`: nothing starts. Re-enter at the step the files show:
- `event feature` but no SPEC.md in `<wt>`'s spec folder, no draft SPEC.md in the session's checkout's spec
  folder and no `spec-approved`: the refactor route; re-enter cstack:build's refactor setup
  ("Re-entry").
- No `event spec-approved done`: `cstack:make-spec`, past `event feature` (it resumes at setup and
  skips the name check).
- Otherwise: `cstack:make-plan`, at the plan not yet approved.

## 4. Clear a stale merge

If `git -C <wt> rev-parse -q --verify MERGE_HEAD` succeeds:
1. Find the task (or `r<n>`) whose worker branch tip (`git rev-parse <branch>`, branch from its
   last `running` line) equals MERGE_HEAD. None: ask the user, and never abort that merge.
2. Its last `running` pid must be this session's or dead (step 5's test; a live other session is
   asked about first), and this session's task list must have no live gate agent (after a
   compaction a live gate's notice is still coming: leave it alone).
3. Then ask gate to abort the stale merge, and commit the pending spec edits
   (`git -C <wt> status --short`). If the abort refuses, stop the feature and tell the user in one
   line that `<wt>` has an open merge plus unstaged edits to <files>. Never stash.
4. Remember that task: step 5 re-gates it.

## 5. The `running`-line rule

For each task and `r<n>` whose last state line is `running`, take the pid on its last `running`
line (the second form, or the first if the spawn never returned):

- **This session's pid:** it stays `running`, no question (a compaction; its notice or gate is
  handled as usual). Exception: a first-form line with no second whose task no live agent in this
  session's task list has: the spawn failed before its result was written; append
  `abandoned <id> - <branch>`.
- **Another live pid** (`ps -p N -o comm=` shows `claude`): leave it and ask the user one
  question: "X's task T is held by session pid N; is it still working?" On "no", treat it as
  dead, here and in step 4.
- **A dead pid**, in this order:
  1. `git log --merges --grep "^merge <id>$" --format=%H origin/HEAD..X` finds gate's merge: the
     session ended between gate's commit and the `merged` line; append `merged <id> <sha>`.
  2. It is step 4's aborted task: append a new `running` line that copies its last second-form
     line (agent id, worktree, branches) with `pid <pid>`, and ask gate to merge it.
  3. Otherwise append `abandoned <id> <worktree> <branches>`, with `wip <tip>` when the branch on
     its last `running` line exists and `! git merge-base --is-ancestor <tip> X`. No wip
     otherwise (ready-tasks still finds an earlier one).

Worktree locks aren't evidence either way; don't check them.

## 6. Resume at the first missing stage

In this order: `spec-approved`, `plan-approved`, every task merged (run ready-tasks and start what
it lists), then per milestone every verify-stage `r<n>` merged (a `merged r<n>` line from a small fix counts) (an abandoned one first, by a fresh
fixer from its wip) and `verified <milestone>`, then `review`, every review `r<n>` merged and
`review-fixed`, `user-tried`, then the PR from `gh pr view X --json state`: none yet means open it
on the user's say-so; OPEN means watch CI; MERGED means the post-merge sweep; CLOSED means ask the
user. Each stage is in reference.md (Stages). Then carry on under SKILL.md's rules.
