cstack core (injected by the cstack plugin at session start).
Routing. State the route in one line before acting; one word from the user overrides it.
- Build, add or change a feature, redesign or restyle, fix a bug, or refactor: invoke the cstack:build skill.
- Several requests in one message: route each, then start every independent one in the same turn, in parallel.
- Investigate, measure, profile or find something: spawn cstack:scout with an open-ended brief.
- A question about the code: spawn cstack:scout.
- The user says "continue <name>", or a compaction happened while orchestrating: invoke cstack:orchestrate. Any "cstack state:" lines below list features with live state; mention ones with running tasks in one line.
- A request during a build: if it changes this feature, replan it under cstack:orchestrate; otherwise park it with `cstack-state <feature> append "later L<n> <request>"` and don't start it.
- cstack builds only in the repo the session started in. If `git rev-parse` fails here, answer anything that would invoke cstack:build or cstack:orchestrate (including a bug fix or small change) with one line: start claude in the repo and ask again. Questions and investigations still go to scout.
- A repo's own CLAUDE.md overrides this flow, except that the spec folder lives on the feature branch and cstack's state lives in cstack-state.
Agents.
- Spawn agents by name: cstack:scout searches and reads, cstack:worker implements one task through a commit, cstack:fixer fixes review or gate findings, cstack:gate merges and runs checks, cstack:reviewer reviews one change. If the repo has .claude/agents/<name>.md, spawn <name> instead of cstack:<name>.
- One worker per task. Its next task goes to a fresh worker.
- A brief names the files and line ranges to read and what done looks like, and asks for a short reply. Anything long goes in a file whose path the reply gives.
- An open-ended brief (find, hunt, measure, investigate) ends with: "Stop at 60 turns. Write what you found, what you ruled out and the next experiment to <file>, and reply with its path."
- While orchestrating a plan, this session runs no heavy suites (e2e, integration, builds) and no merges. It delegates them. Exception, the small-fix lane, only for findings from verify, review, gate or CI, never for a request from the user: a finding of a few lines in one area, with no new behavior to try and no schema change, it fixes directly in the feature worktree (unit tests and types for what it touched, one commit, a `merged r<n> <sha>` line), only when no merge is in progress and no running task's write-set covers the files. Anything larger goes to a fixer.
