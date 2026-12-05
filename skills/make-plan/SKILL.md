---
name: make-plan
description: "Turn an approved spec (or a refactor) into plan.md: a code map, one design, and the task table cstack-ready-tasks schedules from, grouped into milestones. Runs right after make-spec's approval, or from cstack:build on the refactor route; on approval it invokes cstack:orchestrate."
---

# Make plan

**You map the code, settle one design with the user, and write plan.md with a task table that `cstack-ready-tasks --check` accepts. On approval you commit it and start cstack:orchestrate.**

Before writing anything, read `${CLAUDE_PLUGIN_ROOT}/skills/principles.md`.

## Where

`cstack-state <name> show` has the line `event feature <branch> <wt> done`. All reading and writing happens in `<wt>`, never the session's checkout. The spec folder is `specs/<name>/` in `<wt>` (or the repo's location, as make-spec chose). No SPEC.md there means the refactor route: no scenarios, and the existing tests are the check.

## 1. Code map

Spawn cstack:scout (two or three in parallel for a wide spec, split by area) on `<wt>`: for each scenario, the files that implement it or must change, the hub files (schema, manifests, shared types, barrel exports, config), the existing tests and the commands that run them, all as `path:line`. Each writes its map to `$(cstack-state <name> path)/codemap-<n>.md` and replies with the path.

## 2. Design

One design by default. Sketch a second, a paragraph long, only when the code map shows a structural fork (where data lives, where a module boundary falls, sync versus background). Prototype only a question that needs code, in a scratch directory outside the repo. Iterate the design with the user in the conversation.

## 3. plan.md

Write `<spec-folder>/plan.md` with:
- `Design:` one line, either `one design` or `two designs: <the fork>, chose <which> because <why>`.
- `## Code map`: the short version, with paths.
- `## Design`: types, interfaces, data flow; prose and diagrams as needed.
- `## Milestones`: `M1`, `M2`, ..., each with the scenarios it delivers. Each milestone ends in something the verifier can drive.
- `## Tasks`: exactly one fenced block holding the table, nothing else in the block:

````
```
id | milestone | scenarios | after | writes | weight | verify
---|---|---|---|---|---|---
t1 | M1 | - | - | src/types/order.ts, package.json | light | pnpm lint && pnpm tsc --noEmit
t2 | M1 | S1, S2 | t1 | src/api/orders/ | light | pnpm lint && pnpm tsc --noEmit && pnpm test src/api/orders
t3 | M1 | S3 | t1, user:S3 | src/ui/OrderList.tsx, src/ui/order-list/, e2e/order-list.spec.ts | heavy | pnpm lint && pnpm tsc --noEmit && pnpm test src/ui/order-list && pnpm exec playwright test e2e/order-list.spec.ts
t4 | M2 | S4 | t2, deploy:12 | src/jobs/ | light | pnpm lint && pnpm tsc --noEmit && pnpm test src/jobs
```
````

Table rules:
- `id`: letters, digits, `.`, `_`, `-`, starting with a letter or digit; unique. Never `r<n>` (reserved for fixer and trial-feedback runs). Use `t1`, `t2`, ...
- `milestone`: a milestone name from the list above.
- `scenarios`: SPEC.md ids (`S1, S3`), or `-`. Every `### S<n>` in SPEC.md must appear in some row's `scenarios` or as a `user:S<n>` in some `after`.
- `after`: comma-separated task ids, `user:<what>` and `deploy:<PR>` events written in full (`user:S3`, `user:recheck-toasts`, `deploy:12`), or `-`. A scenario checked by the user gets `user:S<n>`. Add an edge whenever a task uses something another task changes (a type, endpoint, schema, exported name), not only when write-sets overlap.
- `writes`: comma-separated repo-relative path prefixes from the code map (a directory ends in `/`), no prose, no spaces inside a path. Two write-sets overlap when one is a plain prefix of the other; overlapping tasks need an edge between them or must be one task. No prefix may cover the spec folder or anything under `.claude/skills/verify-*/features/`.
- `weight`: `heavy` if the task's own check runs a build, e2e or browser tests, a database or the app; otherwise `light`.
- `verify`: the command or check that proves the task, never empty. No `|` in any cell. It is lint, types and the unit tests for what the task touches, nothing wider: the full suites run in CI. A task that writes browser (e2e) tests also runs the test file it wrote, once, by its path; tests that were written but never run are usually broken. No other task's check runs browser tests, a wider suite, or anything twice.
- Hub files get their own early task that the others come after, instead of several tasks touching them.

## 4. Verification

If the feature has visible behavior and the project has a drivable surface (a UI, CLI, API or app an agent can run):
- No `.claude/skills/verify-*/` yet: add a `## Services` section to plan.md (each outside service the app talks to, marked `fake`, `local`, `non-prod` or `never`; the user approves it with the plan) and an early heavy task whose brief tells the worker to follow `${CLAUDE_PLUGIN_ROOT}/skills/create-verification/SKILL.md` (give its absolute path). Its `writes` are `.claude/skills/verify-<app>/SKILL.md, .claude/skills/verify-<app>/services.md, .claude/skills/verify-<app>/scripts/`, never `features/`.
- This feature has no feature file yet: write `.claude/skills/verify-<app>/features/<name>.md` yourself, in the format of `${CLAUDE_PLUGIN_ROOT}/skills/create-verification/feature-file.md`, with one journey per scenario the verifier checks, `sources:` set to the write-set prefixes that implement them, and `verified-at: none`. The builder never writes its own proof.

No drivable surface: no verify skill; the tests are the check.

## 5. Check

Run `cstack-ready-tasks --check <wt>/<spec-folder>`. Fix every `error:` line and run it again until it exits 0. Then check by judgement:
- No reversed dependencies: a task that uses a name (type, endpoint, table, export) comes after the task that defines it.
- If the graph is essentially a chain, the plan says so in one line instead of looking parallel.

## 6. Gate

Teach the plan inline: the design, then the milestones, then how the tasks fan out, in plain words (cstack:teach's style, no scouts needed). Revise with the user until they approve plan.md as written.

## 7. On approval

1. Commit plan.md and any feature file you wrote: `git -C <wt> add <files> && git -C <wt> commit -m "plan: <name>" -- <files>`.
2. `cstack-state <name> append "event plan-approved done"`
3. Invoke cstack:orchestrate for `<name>`.
