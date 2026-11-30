# Feature setup

Creates a feature's branch, worktree and state. make-spec runs it on spec approval; cstack:build runs it on the refactor route (no spec: skip step 4). `<name>` has passed the name check (make-spec's, or cstack:build's on the refactor route); `<top>` is `git rev-parse --show-toplevel` of the session's checkout; `<main>` is the main checkout (the first `worktree` line of `git worktree list --porcelain`); `<wt>` is `<main>/.cstack/worktrees/<name>`.

**Re-entry:** if `cstack-state <name> show` already has an `event feature` line, skip the name check and steps 1-3, do step 4 if `<wt>` has no committed SPEC.md (`git -C <wt> cat-file -e HEAD:<spec-folder>/SPEC.md` fails; make-spec route only): move the draft if it is still in `<top>`, then commit `<wt>`'s SPEC.md. Then resume at step 5.

1. `git fetch origin`. If `git rev-parse -q --verify origin/HEAD` fails, run `git remote set-head origin -a` first.
2. Ignore `.cstack/` locally (tracked files untouched), then add the worktree:
   ```
   ex="$(git -C <main> rev-parse --path-format=absolute --git-common-dir)/info/exclude"
   mkdir -p "$(dirname "$ex")" && { grep -qxF '.cstack/' "$ex" 2>/dev/null || echo '.cstack/' >> "$ex"; }
   git worktree add --no-track -b <name> <wt> origin/HEAD
   ```
3. Right away, before anything that can fail:
   - `cstack-state <name> init`
   - `cstack-state <name> append "event feature <name> <wt> done"`
4. Move the draft (`<top>/<spec-folder>/SPEC.md`) to the same repo-relative path inside `<wt>` (skip the move if `<top>` has no draft and `<wt>` already has it), then
   `git -C <wt> add <spec-folder>/SPEC.md && git -C <wt> commit -m "spec: <name>" -- <spec-folder>/SPEC.md`
5. Copy the files that match `.worktreeinclude` and are gitignored (skip if there is no `.worktreeinclude`), from `<top>`:
   ```
   git -C <top> ls-files -z --others --ignored --exclude-from=.worktreeinclude | git -C <top> check-ignore -z --stdin | rsync -a --from0 --files-from=- <top>/ <wt>/
   ```
6. Install dependencies in `<wt>` with the repo's own command (its CLAUDE.md or README, else the lockfile's tool, e.g. `pnpm install --frozen-lockfile`). If it fails, report the first error and stop; "continue <name>" resumes at step 5.
7. `cstack-state <name> append "event spec-approved done"` (on both routes).
