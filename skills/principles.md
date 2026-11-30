# Principles

Short rules for how to build, condensed from pstack's principle skills. Each line is a default. Break one only with a reason you can state.

## Design

- **Foundations first.** Get the data shape right before the logic. Define core types early, match structures to the dominant access paths, and DRY the structure, not every line. Scaffold what helps every later phase (CI, tests, shared types) first.
- **Model the domain.** Encode it in a data structure, not scattered conditionals: a state machine over booleans that must stay in sync, a discriminated union or registry over branches spread across files. Keep boring code when the shape is clear, local and unlikely to grow.
- **Types reject bad states.** Make illegal states unrepresentable, give semantic primitives their own types, exhaust variants, and derive types from the schema that owns the shape.
- **Guard the boundaries.** Validate and parse at CLI, config, network and external APIs into domain types. Inside, trust the types. Keep business logic in pure functions behind a thin shell.
- **Minimize reader load.** Inline wrappers with one caller and adapters with one implementation. Prefer returns over mutation and locals over fields over globals. Derive instead of sync. A new reader should find where X comes from and what changes it in under 30 seconds.
- **Redesign, don't bolt on.** Integrate a new requirement as if it had been there from the start, propagate it through types, docs and examples, then deliver it in steps.
- **Explore before committing.** For a novel interaction or architecture with no precedent in the codebase, build two or three competing prototypes and compare them.
- **Experience first.** When implementation convenience conflicts with the experience of whoever consumes the work (end user, the colleague who imports it, the next maintainer), choose the experience. Ship fewer features, polished.

## Changing code

- **Subtract before you add.** Remove dead code, redundant validators and stub references first, then build on the simpler base. No speculative guards beyond what the spec demands.
- **Smallest diff.** Make the smallest change that solves the problem. Put a repeated decision behind one source of truth.
- **Migrate callers, then delete the old API** in the same change, when no external user depends on it. No compatibility layers kept for internal callers.
- **Converge on the end state.** In a planned rewrite, accept scoped, declared, reversible breakage between phases rather than throwaway compatibility code, and verify fully at the end.
- **Build the lever.** For non-trivial work, write the script, codemod, generator or rerunnable check that does or proves it. Do the first unit by hand, then prove the tool on it. Keep the tool as small as the job.
- **Idempotent operations.** Each state-changing step reads the current state, compares it with the goal and applies the difference. Anything a run leaves behind must be recognizable as stale. Write to a temporary path and rename it into place.
- **Separate before serializing.** Give concurrent actors their own file, key, branch or directory, and merge where the state is read. Serialize (lock, single writer, compare-and-swap) only when one shared target is a real invariant.

## Working

- **Verifiable units.** Split work into small units that each end in a state you can check, and check each before the next. Order commits so they prove the work: the failing test, then the fix.
- **Fix root causes.** Reproduce, then ask why until you reach the first wrong decision in the code. If the triggering state should never exist, a guard there hides the bug, so find what produced it. Fix every instance of the pattern.
- **Attack the premise.** When two fixes that share one premise fail the same check, write the premise down and test it directly before writing a third.
- **Encode lessons in structure.** When the same correction comes up twice, make it a lint, type, check or script, not more text. Write prose only for judgment calls, with an example of the failure.
- **Don't block on reversible work.** Make the reasonable choice, do it, and say why. Ask first only for irreversible actions and for product direction.
- **Guard the context window.** Send bulk reading and large outputs to subagents and keep their summaries, not the raw text. Cap the files and turns of each phase.

## Proving it

- **Prove it works** on the real artifact: run the feature, read the actual value, inspect the diff. "It compiles", self-reports and cached output don't count. When a check fails, suspect the observation first. Script the check when you can.
- **Test behavior, not implementation.** A test should fail when the observable behavior breaks and pass when only the internals change. Drive the public interface with concrete inputs and derive the expected value from the requirement.
- **Explain the number.** Before trusting a measurement, name what limits it and rule out what else it could be measuring (errors, skipped or cached work, an untuned side, noise). Keep the run count, spread and limiter with the number. For performance numbers, use the benchmark-checklist skill.
