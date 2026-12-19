# Optional phases

Read the section when the run reaches that phase. `progress.sh skip` any you don't run.

## 1b. Prototype the approaches (when it pays off)

Read `prototype.mode` from `.shipcrew/config.json`: `off` skips this phase (recommend one approach and go to the lock), `ask` (the default when unset) asks as below, `auto` skips the question and prototypes complex tickets. `prototype.options` (default 3, max 3) caps the approaches. The user asking for prototypes, or for none, in the interview overrides the setting for this run.

For a **complex or open-ended** ticket (a new boundary or data model, several plausible designs, a performance or scale question, a refactor with more than one shape), or when the user asks to see options, sketch 2 or 3 approaches with real code before locking. Skip it, without asking, when there is one obvious approach.

1. Use the three approaches from the interview (simplest, most robust, third), one line each. **Ask first** with the `AskUserQuestion` tool: `Prototype these approaches?` with the approaches named in the description, options `Yes, prototype them` and `No, go with <recommended>`, the one you recommend first and marked `(Recommended)`. If the user declines, record the recommended approach and go to the lock.
2. Make one scratch worktree per option from the base commit (`git worktree add ../<repo>-proto-<option> <base>`), and dispatch one `prototyper` per option **in one message, in parallel**. Spec: option, ticket path, scratch path, the scale you assume.
3. Compare in `PLAN/prototypes/compare.md`: a table of the options against scale, cleanliness and fit with existing patterns, performance, failure modes and operability, readability, risk and rollback, effort, each filled from the reports and measurements (not from the idea alone), then your recommendation and why. Say which cons surprised you.
4. Remove the scratch worktrees and branches. Keep the patches and reports. Nothing is committed or pushed.
5. Carry the comparison into G1: show it as a short table, recommend one, and let the user pick or combine. Record the winner and the rejected options (with the reason) in the ticket's **Approach** section. A prototype is a reference, never the implementation: the implementer rebuilds the chosen approach test-first.

## 7. Bot review rounds (optional)

If `review.botRounds` > 0: for each round, wait for the bot with a background `gh` poll (up to 15 min; never a polling subagent), triage its comments yourself (L-style: valid, invalid, needs decision; decide on needs-decision items and record why), have the owner apply the valid ones, push, re-request. Exactly that many rounds, then report what is still open.

## 9. Test on staging (optional)

Only if the user says it's deployed. Run `/shipcrew:tester <change>` (or dispatch the `tester` subagent) with the ticket, a synthetic test account and the environment. Route failed steps to their owners (cap 3).

## 10. Monitor (optional)

After merge and deploy, run `/shipcrew:monitor <change>`. On `watch` or `bad`, quote the ticket's **Rollback** section and let the user decide: revert, flip the flag, or a fix run. Never fix on your own.
