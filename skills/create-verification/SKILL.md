---
name: create-verification
description: "Create the project's verify skill (.claude/skills/verify-<app>/): how to launch an isolated instance of the app, check it is safe, drive it the way a user does, capture evidence and clean up, which the cstack verifier uses at each milestone. Use when a cstack plan has a verify-setup task, or when the user asks for a scripted way to drive and check their app."
---

# Create verification

**You write `.claude/skills/verify-<app>/`, the recipe the verifier agent follows cold to launch, check, drive and clean up an isolated instance of the app. Then you prove it by running it once.**

No drivable surface (a library, pure config): stop. That project is checked by its tests and gets no verify skill.

Inside a cstack task, your write-set is the skill's `SKILL.md`, `services.md` and `scripts/`. Never write under `features/`; the planner writes feature files. Used on its own, you also seed `features/` (step 4).

## 1. Learn the app from the repo

Answer from the code; ask the user only what you can't observe.
- **Surface:** what a user touches (web UI, CLI, API, desktop). Pick the primary one.
- **Run:** the repo's own dev command, its ports, env vars, migrations, seed data, auth.
- **Drive:** existing harnesses first (Playwright, test helpers, curl-able endpoints), then a generic one (browser automation for web, a PTY or tmux session for a CLI, HTTP for a service).
- **Isolate:** how a second instance gets its own port, data dir or database and profile, apart from the dev setup.

If the checkout doesn't build or start, fix that or report it precisely first.

## 2. services.md

A table of every outside service the app talks to: `service | used for | mode | how`, where mode is `fake`, `local`, `non-prod` or `never`. In a cstack task, copy the table the approved plan holds. On your own, the user approves it before you go on. Use only isolation that already exists: a service with no fake yet is `never` until a separate spec builds one, and its scenarios are checked by the user.

## 3. SKILL.md and scripts/control.mjs

`scripts/control.mjs` (executable, `node scripts/control.mjs <command>`) starts with `launch`, `doctor`, `seed`, `screenshot` and `cleanup`, plus the drive commands the app needs. Every command prints what it did and exits non-zero on failure.

`SKILL.md` has frontmatter `name: verify-<app>` and a `description` naming the app, its surface and "use to verify behavior in an isolated instance". Then these sections, each with this repo's real commands, no placeholders:

- **Shared paths:** a line that starts with `shared-paths: ` (a leading `- ` is fine) followed by comma-separated repo-relative paths: the code whose change makes every feature stale (app shell, routing, auth, the control script itself: `.claude/skills/verify-<app>/scripts/`).
- **Stale features:** this text, with `<app>` filled in:
  > Run from the feature worktree: `cstack-verify-stale <feature-worktree>/.claude/skills/verify-<app> --head <commit>`, where `<commit>` is the commit you are verifying. It prints `stale features/<f>.md: <reason>` or `fresh features/<f>.md (verified-at <sha>)` per feature file, then `stale <n> of <m>`. A file is stale when `git diff <verified-at> <commit>` (committed changes only) touches its `sources:` or any `shared-paths:` path, or when it has no usable `verified-at:` or no `sources:` line. It reads `sources:` and `verified-at:` from each `features/*.md` (not README.md), and `shared-paths:` from `features/README.md` and this SKILL.md. Exit 2 means it could not run: report its error and drive every feature file. Drive every stale file's journeys; of the brief's own feature file, drive only the milestone's scenarios.
- **Launch:** the exact command, on a free port and a fresh data dir or throwaway database, reaching a usable state (migrations and seed done), and the line or check that means ready. Never the dev setup's ports or data.
- **Doctor:** a read-only check that the instance is ours, up, on the expected build, and that no production key or URL from services.md is present in its environment or config. On any of those, it refuses with a non-zero exit.
- **Drive:** the harness, with stable handles from this repo (ARIA roles and names, data attributes, route paths, prompt strings). Point to `features/` for journeys; their format is `${CLAUDE_PLUGIN_ROOT}/skills/create-verification/feature-file.md`.
- **Evidence:** screenshots, transcripts, response bodies, side effects (rows written, files created) for each step that proves something. Under cstack it goes only to `$(cstack-state <feature> path)/evidence/<milestone>/`; otherwise to a directory outside the repo the run names. Exercise the real user path, never test-only setters.
- **Cleanup:** stop and remove only what this run started (record pids, ports, dirs at launch). Never kill by process name. Evidence survives cleanup.
- **Shared locks:** if `launch` takes a lock the repo shares between worktrees (a heavy-run lock, a port, a test database), the instance must not hold it while idle: it runs its own cleanup after about 10 minutes with no command (each command resets the timer), so a forgotten instance frees the lock. A lock records its holder (pid, command, working directory, start time), and whatever waits on it prints the holder and how long it has waited, at the start and every few minutes. A holder whose process is gone is stale: the waiter says so and takes the lock.

## 4. Seed features (only when not in a cstack task)

Write `features/README.md` (an index, plus any `shared-paths:` line) and one file for each of the top three to five user-facing features, in the format of `feature-file.md` next to this skill, with `verified-at: none`.

## 5. Prove it

Run the skill once end to end: launch, doctor, drive one journey (in a cstack task with no feature files yet, one smoke step such as a screenshot of the first screen), capture evidence, clean up. Confirm the evidence still exists and nothing you started is still running. Fix what fails, running cleanup after every failed attempt. A skill never run is a draft. Commit the skill's files.
