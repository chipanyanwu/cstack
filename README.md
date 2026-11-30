# cstack

An agentic workflow for Claude Code, packaged as a plugin. This repository is both the marketplace and the plugin.

## Install

```
/plugin marketplace add chipanyanwu/cstack
/plugin install cstack@cstack
```

A project can offer it to collaborators by listing it in its committed `.claude/settings.json` (`extraKnownMarketplaces` and `enabledPlugins`). Each collaborator still runs the install once they trust the folder.

After installing, run `cstack-doctor`. If you have your own agents in `~/.claude/agents/` with the same names as cstack's (scout, worker, fixer, gate, reviewer, verifier), it lists them, along with any line of `~/.claude/CLAUDE.md` that spawns them. Retire them: a bare name wins over `cstack:<name>` in practice. `cstack-doctor --fix` moves them to `~/.claude/agents/.cstack-retired/` (nothing is deleted); it never edits your CLAUDE.md.

## Updates

Third-party marketplaces don't auto-update by default. Turn auto-update on in `/plugin` (Marketplaces), or update by hand, then run `/reload-plugins`.

## What it does

- **Routing.** A SessionStart hook injects a short core (about 500 tokens) that routes each request: features, bug fixes and refactors go to the `cstack:build` skill; questions and investigations go to `cstack:scout`. After a compaction it adds a reminder to re-read the feature's state, and a PreCompact hook says what the summary must keep.
- **Features.** Spec (`make-spec`), plan (`make-plan`), then a build run by `orchestrate`: workers implement tasks in parallel worktrees, gate merges and runs checks, reviewer reviews, fixer fixes, verifier checks the result.
- **Agents:** `cstack:scout`, `worker`, `fixer`, `gate`, `reviewer`, `verifier`. A repository overrides one by adding `.claude/agents/<name>.md`.
- **Other skills:** teach, bro, sharpen, reframe, unslop, benchmark-checklist, recall, correct, reflect.
- **Scripts** in `bin/` (`cstack-state`, `cstack-ready-tasks`, `cstack-verify-stale`, `cstack-session-pid`, `cstack-doctor`) keep per-feature state outside the tracked tree.

## Requirements

cstack builds only inside a git repository with a GitHub remote: it uses `gh` for pull requests and CI, and `origin/HEAD` as the base branch.

## Permissions

Add these to your allow list so the scripts run without prompts:

```
Bash(cstack-session-pid)
Bash(cstack-state *)
```

## Credits

The skills teach, bro, sharpen, reframe, unslop and benchmark-checklist are copied from pstack by Lauren Tan, and recall, correct and reflect are adapted from it, under the MIT license (see LICENSE).

## License

MIT. See LICENSE.
