# Feature file format

One file per feature at `.claude/skills/verify-<app>/features/<feature>.md`. `cstack-verify-stale` reads the two field lines; the verifier drives the journeys. Every command is literal and runnable from the verify skill's folder.

```markdown
# Order list

A signed-in user sees their orders, newest first, and can open one.

sources: src/api/orders/, src/ui/OrderList.tsx, src/ui/order-list/
verified-at: none

## How to get to it (user POV)

- Choose `Orders` in the top navigation.
- Open `/orders` directly.

## Journeys

### S1 Orders appear newest first

Preconditions: launched and doctor passed; `node scripts/control.mjs seed orders-3` ran.

- **Open the list.** Choose `Orders`. Run `node scripts/control.mjs click --role link --name "Orders"`. A table named `Orders` shows 3 rows.
- **Order.** Read the first row. Run `node scripts/control.mjs text --role row --index 1`. It contains the newest seeded date.
- **Proof.** Run `node scripts/control.mjs screenshot --path <evidence>/S1-list.png`. The screenshot shows the app header and the 3 rows.

## Gotchas

- The list loads after a spinner; wait for the `Orders` table, not a fixed sleep.
```

Rules:
- `sources:` one line, comma-separated repo-relative paths or git pathspecs: the code whose change should send this feature back to the verifier. `verified-at:` one line: `none` until the orchestrator sets it to the commit a VERIFIED report names. A file with no usable `verified-at` or no `sources:` line is always stale.
- Journey headings are `### <id> <title>`: the SPEC.md scenario id (`S1`) when a cstack plan wrote the file, otherwise `J1`, `J2`, ...
- Each step pairs the user's action with the exact control command and the observable result. The last step captures proof into `<evidence>`, the directory the run was given.
- A missing precondition is a failed journey, recorded in `Gotchas`. Never weaken a journey to make it pass.
- Only the planner and the orchestrator edit these files. Workers, fixers and the verifier report the need instead.
