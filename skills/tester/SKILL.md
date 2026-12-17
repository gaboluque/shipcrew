---
name: tester
description: >-
  After a change is deployed to a non-production environment, exercises it end to end with a synthetic
  account and reports pass or fail per acceptance criterion. Use when the user runs /shipcrew:tester or
  the captain reaches the staging test phase.
disable-model-invocation: true
argument-hint: "<change> [<environment, e.g. staging>]"
---

# Tester

Dispatch the `tester` agent (`${CLAUDE_PLUGIN_ROOT}/agents/tester.md`). Non-production only: never run against production, never use a real person's account.

1. Read `.shipcrew/plans/<change>/ticket.md` (acceptance criteria, interfaces, UI design) and `PLAN/reports/test-plan.md` if it exists. No change given: use the only plan in `.shipcrew/plans/`, or ask which.
2. Settle the **environment** (the argument, or `testing.environment` in the config; if neither, ask once) and confirm it is not production. Settle the **synthetic account**: the one the user gives, or ask once for permission to create one with a snippet they run.
3. Check the deployed build contains the change (branch and sha, or the release). If not deployed yet, report `blocked` with what to retry.
4. Dispatch the agent with the ticket, environment and account. State changes (creating, updating or deleting records) need the user's yes, once per run.
5. Report the agent's `succeeded`, `failed` or `blocked` and the step table; for each failed step name the criterion and, if the plan routes it, the owner. Save to `PLAN/reports/tester.md`. Never fix: failures go back to the user, or to a fix run if they ask.

**No sensitive data in output:** report ids, statuses and fragments only; tokens come from environment variables and are never printed.
