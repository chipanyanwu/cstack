# Orchestrate reference

Read the section you need. `<wt>` is the feature worktree, `<spec>` the spec folder, `<pid>` what
`cstack-session-pid` prints.

## State lines

All through `cstack-state <feature> append <line>`, never edited. For each task id (or `r<n>`)
the last `running`, `merged` or `abandoned` line wins; no line means not started. State writes
need no commit: the state is outside every worktree.

| Line | Written |
|---|---|
| `running <id> [writes <prefixes>] [findings <n,...>] pid <pid>` | before spawning; `writes` and `findings` only on `r<n>` |
| `running <id> <agent-id> <agent-worktree> <branch>,worktree-agent-<agent-id> pid <pid>` | from the spawn's result |
| `merged <id> <sha>` | when gate reports pass (the sha is gate's merge commit), or for a small fix you committed yourself in `<wt>` (SKILL.md rule 4a; id `r<n>`, the sha your commit) |
| `abandoned <id> <worktree> <branches> [wip <sha>]` | no attempt is running: BLOCKED (with its wip), stopped as moot (its row removed in the same edit), a failed spawn (worktree `-`), a turn-limit stop that can't be resumed, or a session that ended with it running |
| `event <name> done` | `feature <branch> <worktree>`, `spec-approved`, `plan-approved`, `verified <milestone>`, `review <file>`, `review-fixed`, `user-tried`, `dropped`, and each `user:<what>` or `deploy:<PR>` the table names, when the user confirms |
| `later L<n> <text>` / `later-done L<n>` | a parked request outside the feature, and its close |
| `replan <what> <why>` | every table edit after approval; `replan none <id>` closes an impact that needs no change |
| `impact <id> <what>` | copied from a non-`none` `Plan impact:` line as soon as the report arrives |

- Whether an abandoned task runs again is up to the table: still there, it is ready once its
  `after` entries are satisfied; removed by a replan, it isn't.
- A retry's wip is the newest `wip` on any of the task's `abandoned` lines; ready-tasks prints it.
- ready-tasks ignores `r<n>` ids except to hold a running one's `writes`, so read `r<n>` status
  from `cstack-state <feature> show`.
- `r<n>`: n is one more than the highest `r` id in the state.

## Branches and bases

- First attempt: branch `cstack/<feature>/<id>` from the feature branch's tip
  (`git -C <wt> rev-parse <feature>`).
- Every later attempt: `cstack/<feature>/<id>-<n>`, n = 1 + the task's `abandoned` lines, from the
  wip sha if there is one, else the feature tip. ready-tasks prints this branch and wip.
- `r<n>` fixer branches likewise: `cstack/<feature>/r<n>`, then `r<n>-<n>`.
- A worker or fixer that reports "branch exists": append `abandoned` for that attempt, re-brief
  with the next n.

## Briefs

Every brief names the files and line ranges to read and what done looks like, and asks for a
short reply; anything long goes in a file whose path the reply gives.

A brief asks for no more checking than the task's `verify`: no "run it twice", no wider suite,
no extra browser run. The full suites run in CI. A worker that wrote browser tests runs that
one file, once, as its `verify` says.

**Worker** (`cstack:worker`):
- Feature `<feature>`, feature branch `<feature>`, task `<id>`: its row of the table, and the
  SPEC.md scenarios it covers (`### S<n>` sections by line range).
- Base: `<sha>`. Branch: `<branch>` (from the ready line).
- Writes: the row's `writes`. Owned by other unfinished tasks: the `writes` of every task not
  merged (running or not started), except this one.
- Read: the plan's section for this task and the code-map entries for its writes (line ranges).
- Done: the row's `verify` passes; commit on the branch; reply in the worker's format.
- UI task whose spec or brief links a mockup or board: before PASS, screenshot the running screen
  next to the board (the project's verify skill or any screenshot tool), fix the differences, and
  give the screenshot path in the report.

**Continuation** (a ready line with `wip <sha>`, or an abandoned task with no wip): the worker
brief, plus: "create a new branch `<branch>` from `<wip sha>`, merge `<feature>` into it, then
finish the task. The last commit is work in progress from an earlier attempt that stopped because
<needs>." With no wip, the base is the feature tip and the merge is dropped. For every
`abandoned` worktree of the task that still exists (`test -d`), add: "the old worktree at `<path>`
may hold uncommitted work; read `git -C <path> status --short` and `git -C <path> diff`, and the
untracked files it lists; compare with the wip first (an earlier worktree's edits may already be
in it), and carry over what fits."

**Fixer after a failed gate** (`cstack:fixer`): gate's failures (first error of each), the task's
worktree and branch (from its second `running` line), its write-set; no new state line.

Fixer briefs (both kinds) never ask for a browser run: the check is lint, types and the unit
tests for the files the fix touched. A finding in a browser test is fixed and left to CI, or to
the gate's merge checks if the plan names them.

**Fixer `r<n>`** (review findings, a NOT VERIFIED scenario, a CI failure, a merge-fix; a trial-feedback part uses the same steps with `cstack:worker` and the part as its task): append
`running r<n> writes <prefixes> findings <n,...> pid <pid>` first (check the write-set covers no
spec folder or `features/` file), then the brief: the findings verbatim (or the scenario and what
the verifier saw, or the CI job's first error), base (the feature tip, or the newest wip of its
`abandoned` lines for a continuation, with the merge and old-worktree lines as above), branch
`cstack/<feature>/r<n>`, write-set, files to read. A merge-fix names what to merge:
"merge origin/<feature> and fix" or "merge origin/HEAD and fix". Collect all findings of a pass first, fix
the small ones yourself (SKILL.md rule 4a), then send one fixer per area (UI, API, core, tests,
or the repo's areas) in one batch; disjoint write-sets run together. Then the second `running`
line, and gate merges it like a task.

**Gate** (`cstack:gate`): feature, `<wt>`, and the request:
- `merge <id>`: the task branch and its agent worktree, the checks (gate's fast default unless
  the plan names merge checks), and "the PR is open" once it is.
- `abort a stale merge`, `pre-push sweep`, `open the PR` (title and body), `push`, `watch CI`,
  `post-merge sweep`, `dropped-feature sweep`. Say whether a merge-origin `r<n>` is running.

**Verifier** (`cstack:verifier`): feature, milestone, its scenarios (ids and SPEC.md line
ranges), `<wt>`, the verify skill (`.claude/skills/verify-<app>/`).

**Reviewer** (`cstack:reviewer`): feature, `<spec>`, the diff range `origin/HEAD...<feature>`,
report file `review.md`. After a mid-build spec change, a later review names only the delta:
the diff range `<last reviewed sha>...<feature>` (and a new report file name).

## Replanning

Who decides: SKILL.md rule 5. Every table edit is committed, gets a `replan` line, and the next
ready-tasks run validates it.

| Detour | What happens |
|---|---|
| A worker needs a file another *unfinished* task owns, or something that task hasn't built yet (BLOCKED) | Append `abandoned <id> <worktree> <branches> wip <sha>` and add the edge on the owning task. **If the owner depends (directly or not) on the blocked task** (the edge would make a cycle): a needed file moves from the owner's write-set to the blocked task's, and the task is ready again at once; something the owner builds splits the blocked task: the first part is what the owner needs from it, continued by a fresh worker from the wip, with an `abandoned <new-id> <worktree> <branches> wip <sha>` line appended for it; the rest becomes a new task after the owner. |
| A worker needed another file outside its write-set | Nothing; it wrote it and listed it. |
| A task turns out too big | Split it into new ids. |
| A merged task changed an interface differently than planned | Update the briefs of dependent tasks not yet started; message the running ones. |
| New work inside the spec's scope | A new task with its edges. |
| The user asks for a change mid-build, or something breaks a scenario as written | Amend the spec first, with the user's OK (commit it). Replan only the changed scenarios' tasks and their dependents; the rest keeps running. Message running tasks the change touches with the amended scenario; if their work is moot, TaskStop them, append `abandoned`, and remove their rows in the same edit. |
| A milestone is added or dropped | Show the user a short diff of the plan for approval. |

## Stages

**Milestone verification,** when every task of the milestone is merged. It is light: the verifier
drives only that milestone's scenarios; the full adversarial review comes once, before the PR.
1. Spawn the verifier. If the project has no verify skill and no task creates one, the tests are
   the check: append `event verified <milestone> done` and say so.
2. NOT VERIFIED: collect every NOT VERIFIED scenario of the run, fix the small ones yourself
   (rule 4a), and send one fixer `r<n>` per area for the rest; after the merges, the verifier
   drives those scenarios again. A verify-stage `r<n>` that was abandoned is continued from its wip by a fresh
   fixer before the verifier runs again.
3. INCONCLUSIVE ("needs the user"): ask the user to check it or accept it.
4. On VERIFIED (or once the user accepts what isn't): set `verified-at: <commit the verifier
   named>` in each feature file it reported VERIFIED, commit those files (rule 4), then append
   `event verified <milestone> done`.

**Review,** once every milestone is verified and just before the PR: one reviewer for the whole PR.
It runs once. When the spec changes mid-build, re-verify only the changed scenarios and review
only the delta since the last review (the reviewer brief names that diff range), not the whole
cycle again. When its reply
arrives, append `event review review.md done` and read the findings
(`$(cstack-state <feature> path)/review.md`). Proven findings are collected, small ones fixed by you (rule 4a), the rest go to
fixers as `r<n>` runs, one per area, sent together. Inference findings don't block; list them in the report. After every fix is merged,
the verifier drives the scenarios they touched again; when those pass, append
`event review-fixed done` (at once if nothing was proven).

**End-of-run report:** what's done; action items (pick, evidence, risk); scenarios needing the
user; every open `later` line; the path to try it from (`<wt>`; git won't check the feature
branch out twice). When the user says the trial is over, append `event user-tried done`.

**The PR,** on the user's say-so: commit pending spec edits; gate's pre-push sweep; write the
Handoff into `<spec>/todo.md` (outcome, open `later` lines, gate's leftovers) and commit it; gate
pushes and runs `gh pr create`. No line records the PR: `gh pr view <feature> --json number,state`
is the truth.

**CI,** once the PR is open: gate watches it and reports at the first failed job, listing what
is still pending. Start the fixer at once; when gate has merged and pushed it, ask gate to watch
the new run. Each failure, and `mergeable` CONFLICTING, goes to a
fixer `r<n>` (CONFLICTING: "merge origin/HEAD and fix"), merged by gate, which then pushes. A
push rejected because the remote moved: gate merges `origin/<feature>` itself; if that conflicts
or fails, commit pending spec edits and run a "merge origin/<feature> and fix" `r<n>`. While one is
running, a further rejection is only reported. If a merge refuses because an unstaged spec edit
would be overwritten (no MERGE_HEAD), commit the spec edits and ask again. A conflict in the spec
folder or `features/` other than `verified-at` lines: ask the user in one line.

**MERGED** (`gh pr view` state, alone): gate's post-merge sweep; relay its report verbatim.
**CLOSED** unmerged: ask the user what to do; sweep nothing until they answer.

**Dropped** (the user drops the feature, before or after a PR): TaskStop every running task and
`r<n>` and append their `abandoned` lines; append `event dropped done`; gate's dropped-feature
sweep; relay its report verbatim.

**A stuck merge:** if gate reports that a `merge --abort` refused (only after a forbidden write),
tell the user in one line that `<wt>` has an open merge plus unstaged edits to <files>, and stop
that feature until they have dealt with it.
