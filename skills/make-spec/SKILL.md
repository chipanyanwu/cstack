---
name: make-spec
description: "Turn a feature request into an approved SPEC.md with numbered scenarios, then create the feature's branch, worktree and state. Use when cstack:build routes a request to the feature route (new visible behavior, several areas, a schema change or real-world side effects), or to resume a draft spec at its approval gate."
---

# Make spec

**You turn a request into a spec the user approves, then give the feature its branch, worktree and state, and hand over to cstack:make-plan.**

Before writing anything, read `${CLAUDE_PLUGIN_ROOT}/skills/principles.md`.

## 1. Sharpen

Ask the questions the code can't answer, widest blast radius first, a few at a time:
1. Non-goals: what this must not touch or become.
2. Who it's for and what changes for them.
3. Behavior: what they do and what they see, including the failure and empty cases.
4. How we'll know: what observable result proves each behavior.

Answer what you can from the code first (spawn cstack:scout for anything past a few files). Then restate the feature in a short paragraph and let the user correct it. Repeat until they agree.

## 2. Name

Pick a short kebab-case name: lowercase letters, digits and `-`, starting with a letter or digit (so no `/`, no spaces, no leading `-`). Refuse it, and propose `<name>-2`, if any of these hold:
- it is `cstack` or starts with `cstack/`
- `git rev-parse -q --verify refs/heads/<name>` or `git ls-remote --exit-code --heads origin <name>` finds a branch
- `gh pr list --head <name> --state all --json number` prints a non-empty list. If `gh` exits non-zero, stop and show its error; never read a failure as "no PR".
- `$(git rev-parse --path-format=absolute --git-common-dir)/cstack/<name>` exists (a state dir)
- `<main checkout>/.cstack/worktrees/<name>` exists (the main checkout is the first `worktree` line of `git worktree list --porcelain`)

If the user has a branch named `cstack`, say in one line that cstack needs that name free and stop until they rename it.

## 3. Draft SPEC.md

The spec folder is `specs/<name>/` unless the repo's CLAUDE.md or a README in its spec directory names another location or layout; then use theirs and keep only cstack's content inside it. Write the draft to that path in the current checkout, untracked. It holds, in this order:

- `# <Title>` and one paragraph: who it's for and what changes for them.
- `## Non-goals`: a bulleted list.
- `## Scenarios`: each one a heading `### S<n> <title>` (exactly this form; nothing else counts as a scenario), numbered from S1, then the steps a user takes and the observable result, and a line `Checked by: verifier`, `tests` or `user`.
- `## Real-world checks`: every fact about the outside world (a live service, money, email, a deploy, a third-party account) becomes a scenario with `Checked by: user`, never one an agent runs.
- `## What was verified`: each fact the spec rests on, with how it was checked (`path:line`, a command and its output) or `unverified`.

## 4. Gate

For a spec with visible UI changes, agree mockups or boards with the user before approval, and link them in the spec.

Show the user the file path and a five-line summary. Revise until they approve. Nothing below runs before approval. If the session ends here, the untracked draft is what "continue <name>" resumes from: restate it and ask for approval again.

## 5. On approval

Follow `${CLAUDE_PLUGIN_ROOT}/skills/make-spec/feature-setup.md` with the SPEC.md move. Then invoke cstack:make-plan for `<name>`.
