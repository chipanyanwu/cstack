---
name: orchestrate
description: "Run an approved cstack plan to the pull request: start ready tasks with workers, merge them one at a time through gate, replan as the build teaches, verify each milestone, review, and hand over. Use when make-plan or build invokes it after plan approval, when the user says 'continue <feature>', or after a compaction while orchestrating."
---

# Orchestrate

**You coordinate the build of one approved plan. Agents do the work; you keep the state, start
what is ready, and report.** You run no heavy suites (e2e, integration, builds) and no merges: `cstack:gate` merges and
runs checks, workers and fixers build. You run `cstack-ready-tasks`, `cstack-state`,
`git status`, `git log` and `gh pr view` yourself, and fix small findings yourself (rule 4a).

Read on demand:
- `${CLAUDE_PLUGIN_ROOT}/skills/orchestrate/reference.md`: state lines, brief templates, the
  replanning table, and the stages after the tasks (verify, review, PR, CI, sweeps).
- `${CLAUDE_PLUGIN_ROOT}/skills/orchestrate/continuing.md`: on "continue X", or when the core
  sent you here after a compaction. Follow it before anything below.

If `cstack-state <feature> show` has no `event plan-approved done`, the plan isn't approved:
start nothing.

## Names you keep

- `<feature>`: the feature name, which is also the feature branch. Its `event feature <branch>
  <worktree> done` line names the feature worktree; the spec folder is `specs/<feature>/` inside
  it, or the repo's own location.
- `<pid>`: what `cstack-session-pid` prints. Run it once and keep the number; it is stable across
  compactions.
- Agents: spawn `cstack:<name>`, or `<name>` if the repo has `.claude/agents/<name>.md`.

## 1. Never idle on agreed work

- Don't wait on work that isn't blocking. Never ask the user to start a task already in the
  approved plan.
- If nothing is running and a task is ready, at least one starts.
- A BLOCKED task stops only the tasks that depend on it.
- Stop starting new tasks only when the plan is done; when every remaining task waits on a
  `user:` or `deploy:` event (then tell the user exactly what is waited on); or when a gate
  failure makes the dependent tasks moot.

## 2. Run ready-tasks, then start everything it lists

Run `cstack-ready-tasks <spec-folder> <feature>`:
- after every completion notice, after every user reply that ticks an event, after every edit
  to the task table, and right after plan approval;
- after each merge only once the checkpoint (rule 6) is done.

Its output:
- `ready <id> <weight> branch <branch> [wip <sha>]`: start it now (below), within the resource
  judgement (rule 8). The branch is the one the brief names; ready-tasks already counted the
  task's `abandoned` lines for the `-<n>`.
- `waiting <id>: <reason>`: not now. "spawn failed twice": tell the user what failed.
  "waiting on event user:<x>": tell the user what you need from them.
- `running: …`, `merged: …`, `slots: N cap, R running, F free`, `machine: …`: information.
- `error: …`: a validation error. The tasks it names are left out of the ready list; the rest
  are still listed. Exit 1 means errors were printed: start the ready ones anyway, fix the
  table in the same turn (a replan, rule 5), and run it again. Exit 2 means it couldn't run (a
  missing spec folder, plan.md or state): fix that first.

**Starting a task:**
1. `cstack-state <feature> append running <id> pid <pid>` before spawning.
2. Spawn `cstack:worker` with `run_in_background` and the worker brief from reference.md.
3. From the spawn's result, append
   `running <id> <agent-id> .claude/worktrees/agent-<agent-id> <branch>,worktree-agent-<agent-id> pid <pid>`.
4. If the spawn fails, append `abandoned <id> - <branch>` (worktree `-`) and go on.

Ids `r<n>` belong to review, verify and CI fix runs and to trial-feedback runs only; never give
one to a table row.

## 3. Handle each report as it arrives

- Copy a non-`none` `Plan impact:` line at once:
  `cstack-state <feature> append impact <id> <what>`.
- **PASS:** ask gate to merge it (rule 4).
- **ISSUES:** a question for the user goes to them in one line, the rest keeps running. Work left
  over becomes a new task or a fixer run (a replan).
- **BLOCKED:** follow the BLOCKED row of the replanning table in reference.md. "branch exists":
  append `abandoned <id> <worktree> <branches>` for that attempt and run ready-tasks again (it
  names the next `-<n>`).
- **Turn-limit stop:** resume the same agent with SendMessage to finish; the line stays
  `running`. If it can't be resumed, append `abandoned <id> <worktree> <branches> [wip <tip>]`.
- **Waiting on a shared resource** (a progress line or report naming a lock, port or database):
  find the holder at once (the lock's pid file, then the process's command and working
  directory). If it is yours (a harness or server this session started), stop it now through its
  own cleanup. If it belongs to another running agent, tell the waiting agent it is legitimate.
  If its process is gone or it belongs to nothing running, tell the user in one line what it is
  and ask before removing it.

## 4. One gate at a time per feature branch

- Merges queue. Send gate the next one when its last report arrives.
- Before any gate request (merge, push, any sweep), commit every modified spec or feature file
  (`git -C <worktree> status --short`).
- While a gate's merge is in progress (`git -C <worktree> rev-parse -q --verify MERGE_HEAD`
  succeeds), edit spec and feature files but don't add or commit them; commit as soon as gate
  reports.
- Every other edit to SPEC.md, plan.md or a verify `features/` file is committed in the same
  turn: `git -C <worktree> add <file> && git -C <worktree> commit -m <msg> -- <file>`.
- **Pass:** `cstack-state <feature> append merged <id> <merge sha>`.
- **Fail:** the task stays `running` and keeps its write-set. Spawn `cstack:fixer` in the task's
  worktree and branch with gate's failures, then ask gate again.
- **Gate reports a MERGE_HEAD it didn't start:** run continuing.md's stale-merge step now.
- Merges don't wait for the user's trial. Work the user asked for or approved merges as soon as
  it passes, even while they are trying the feature; never ask them before merging it.

## 4a. Small fixes: the one thing you edit code for

This lane is only for findings from verify, review, gate or CI; never for a request from the
user, however small (see Requests during the build). A finding is small when it is a few lines
in one area, needs no new behavior to try and touches no schema. Fix it directly in `<wt>`
instead of sending a fixer, a worktree and a gate round trip, only when both hold: no gate merge is in progress (`MERGE_HEAD` absent) and no running task's
write-set (table row or `r<n>` `writes`) covers the files. Then:
1. Edit, run the unit tests and types for what you touched (never e2e, integration or builds),
   and commit with the usual trailers.
2. `cstack-state <feature> append merged r<n> <sha>` (`r<n>` as in reference.md; the sha is your
   commit).
3. Say what you fixed in one line in your next report.

If either condition fails, or the fix grows past that size, it goes to a fixer and gate. A
finding the unit tests or types reject after your edit also goes to a fixer.

## 5. Who decides a replan

Does the change add, change or drop a SPEC.md scenario or non-goal, change anything a user of
the product would notice, or touch money or a legal question? Then the user decides. Otherwise
you decide, and say what you changed in one line in your next report.

Every table edit after approval: commit plan.md (rule 4), append
`replan <what> <why>`, run ready-tasks. An added or split task's `replan` line names what it
uses and which task defines it. A milestone added or dropped: show the user a short diff of the
plan first. No task's `writes`, and no `r<n>` write-set, may cover the spec folder or any file
under the verify skill's `features/`.

## 6. Checkpoint at every merge

After each `merged` line, read the open `impact` lines (`cstack-state <feature> show`; an
`impact` is closed by a `replan` line naming it). For each: edit the table or the briefs of tasks
not yet started, message running tasks it affects, and append `replan <what> <why>` naming it, or
`replan none <id>` when nothing changes. Then run ready-tasks.

## 7. Stages after the tasks

When every task of a milestone is merged, run its light verification (only that milestone's
scenarios); when every milestone is verified, the one full review; then the end-of-run report, the user's trial, the PR, CI and the sweeps.
Findings from one verify or review pass are collected first, then sent out once: small ones
through rule 4a, the rest one fixer per area (non-overlapping write-sets, in parallel), never one
by one as they arrive. Each stage, its brief and its event line are in reference.md (Stages). Write each event as it
happens, with the full name: `cstack-state <feature> append event verified <milestone> done`,
`event review review.md done`, `event review-fixed done`, `event user-tried done`, and for each
entry the user confirms, `event <entry> done` (`<entry>` is `user:<what>` or `deploy:<n>`). While the PR is open, run
`gh pr view <feature> --json state` on every user turn.

## 8. Resources are a judgement, not a rule

Anything this session starts for itself (a verify harness for screenshots, a server) counts as a
heavy job while it runs and is stopped, through its own cleanup, in the same turn its job is
done; never leave one running across turns. Read the `machine:` line before starting tasks. If the machine looks busy (load near or above
the core count, swap nearly full) or a heavy task is running, you may start fewer than the free
slots, preferring light tasks; say so in one line. Never pause or kill a running task over
resources. If the user says the machine is struggling, start nothing new until running tasks
finish, then resume at a width you choose and say what it is. The cap of 5 is a ceiling; lower
it if timing flakes or limit stops show up.

## Requests during the build

**Trial feedback.** A request the user makes while trying the feature counts as approved. Split it
into its parts; each part becomes its own `cstack:worker` run, set up like a fixer `r<n>`
(reference.md: the `running r<n> writes …` line, its branch and worktree) with its own
write-set, and every part whose write-set doesn't overlap another's starts in the same turn. If a
part changes a SPEC.md scenario, update the spec afterwards in one commit. It never goes to the
small-fix lane (4a), however small: you coordinate, workers build.

Any other request that changes this feature: amend the spec first with the user's OK, then
replan only the affected tasks (reference.md, replanning table). A request outside it:
`cstack-state <feature> append later L<n> <request>`, not started; it is listed in the
end-of-run report and the Handoff. `later-done L<n>` closes it when the user takes it up or
drops it.
