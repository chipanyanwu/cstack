---
name: build
description: "Route a request into the cstack flow: a question, a small change, a bug, an investigation, a refactor, a feature (spec, then plan, then build), or continuing one. Use whenever the user asks to build, add or change a feature, redesign or restyle something, fix a bug, refactor, investigate, measure or profile, or continue a spec in specs/."
---

# Build

**You route each request to the right amount of process, then run that route.**

State the route in one line before acting. One word from the user overrides it. Each request in
a message is routed separately.

cstack builds only in the repo the session started in. If `git rev-parse --show-toplevel` fails,
answer any request below except a question or an investigation with one line: start claude in
the repo and ask again.

## First step on a feature or continue route

Before the route runs, sweep finished features:

1. `cstack-state --list` prints one line per live feature: `<name>`, `<branch>`, `<worktree>`,
   tab-separated. None: skip this step.
2. For each, `gh pr view <branch> --json state`. "no pull requests found" means no PR yet; any
   other `gh` error: say so in one line and go on.
3. **MERGED:** ask `cstack:gate` for the post-merge sweep of that feature (feature name, feature
   worktree, the request). **Its state has an `event dropped done` line**
   (`cstack-state <name> show`): ask for the dropped-feature sweep.
4. Relay each sweep report to the user verbatim (open `later` lines, and anything left with its
   reason), then handle the current request.

## Routes

| Request | Route |
|---|---|
| Question | spawn `cstack:scout` (it answers in the how or why format) |
| Confusion | re-explain more simply (`cstack:bro`) |
| Small change (one area, a few files, nothing new to try) | do it directly and show the check |
| Bug | reproduce, fix, show the reproduction now passes |
| Investigate, perf, find | `cstack:scout` with an open-ended brief ending in the stop-file line (below) |
| Refactor with no visible change | the refactor route (below): plan, no spec; the existing tests are the check |
| Feature: new visible behavior (incl. redesign, restyle, polish), several areas, schema, real-world side effects | invoke `cstack:make-spec`; on approval it runs `cstack:make-plan`, which invokes `cstack:orchestrate` |
| "Continue X" | invoke `cstack:orchestrate`, then follow `${CLAUDE_PLUGIN_ROOT}/skills/orchestrate/continuing.md` |
| Unclear | ask one question |

The open-ended brief ends with: "Stop at 60 turns. Write what you found, what you ruled out and
the next experiment to <file>, and reply with its path." During a feature, <file> is
`notes/<name>.md` in its state dir, written with `cstack-state <feature> write notes/<name>.md`.

Rules:
- A small change or bug fix that grows (more areas, a schema, something new to try, something a
  user would notice beyond the fix) stops and is re-routed.
- A request made mid-build that changes the feature goes to `cstack:orchestrate` as a replan. A
  request outside it is parked: `cstack-state <feature> append later L<n> <request>` (n = one
  more than the highest `L` in the state), and not started.
- A repo's own CLAUDE.md overrides this flow, except that the spec folder lives on the feature
  branch and cstack's state lives in `cstack-state`.

## The refactor route

No spec. You create the feature branch, worktree and state, then make-plan writes the plan.

**Name.** Short, kebab-case: no `/`, no spaces, no leading `-`. Refuse it, and propose
`<name>-2`, if any of these holds:
- a local branch (`git rev-parse -q --verify refs/heads/<name>`) or a remote one
  (`git ls-remote --exit-code --heads origin <name>`)
- any PR: `gh pr list --head <name> --state all --json number` is not `[]`. If `gh` exits
  non-zero, stop with its error; never read that as "no PR".
- a state dir (`test -d "$(cstack-state <name> path)"`) or the worktree path below
- the name is `cstack` or starts with `cstack/` (task branches live under `cstack/`). If the repo
  has a branch named `cstack`, say so in one line and stop until the user renames it.

**Create**, in this order (all from the session's checkout; `<main>` is the first path
`git worktree list` prints):
1. `git fetch`. If `git rev-parse -q --verify origin/HEAD` fails, `git remote set-head origin -a`.
2. `git worktree add --no-track -b <name> <main>/.claude/worktrees/<name> origin/HEAD`.
3. `cstack-state <name> init`, then
   `cstack-state <name> append event feature <name> <main>/.claude/worktrees/<name> done`.
4. **Setup:** copy into the worktree every file of `<main>` that matches `.worktreeinclude` and is
   gitignored (`git -C <main> ls-files --others --ignored --exclude-from=.worktreeinclude |
   git -C <main> check-ignore --stdin` lists them), at the same relative paths. Then
   run the repo's dependency install in the worktree, as its CLAUDE.md or lockfile says
   (`run_in_background`).
5. `cstack-state <name> append event spec-approved done` (on this route it marks setup done).

**Re-entry** (`cstack:orchestrate`'s continuation sends you here when the state has
`event feature` but no SPEC.md and no `spec-approved`): skip the name check and steps 1-3, and
resume at setup.

**Spec folder:** `<worktree>/specs/<name>/`, unless the repo's CLAUDE.md or a README in its spec
directory names another location or layout; then use the repo's path and file names.

**Plan:** invoke `cstack:make-plan` with the feature name, the worktree and the spec folder, and
say there is no SPEC.md (coverage is skipped; each row's `verify` names the existing tests).

**Last step,** once the user approves the plan: if `cstack-state <name> show` has no
`event plan-approved done`, commit plan.md
(`git -C <worktree> add <file> && git -C <worktree> commit -m <msg> -- <file>`), append
`event plan-approved done`, then invoke `cstack:orchestrate`. If make-plan already did this, it
has invoked orchestrate; don't repeat it.
