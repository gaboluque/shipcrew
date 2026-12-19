# Ticket: <title>

## Source
- Tracker: <name> · Id: <ID> · URL: <url>
- Fetched: <date> (raw copy in `PLAN/ticket-source.md`)
- References (always with URLs): <design, docs, related PRs, error tracker issues>

## Summary for stakeholders
<2 or 3 plain sentences: the problem, what we're doing, what could go wrong, how we'd know. No jargon.>

## Context
<Why this matters, who is affected, 2 to 5 lines. Plain language: what is going on and what needs to happen. No class or method names.>

## Success and safety
Settled in the interview before any design. `/shipcrew:monitor` reads it after release.

**Success** (what "it worked" means once it is live)

| Signal | Baseline today | Target | Where we read it | When |
|---|---|---|---|---|
| <one measurable user or business outcome> | <number, or "none: add it"> | <number> | <analytics event, query returning counts, dashboard> | <window after deploy> |

Or: `No measurable signal: <why, and what we look at instead>`.

**Safety** (what must not get worse, and how we limit the damage)
- Guardrails: <metrics or behaviors that must not move (error rate, latency, cost, support volume)>, each with the limit that means "bad".
- Exposed: <who is affected, what data is touched, sensitive data yes or no>
- Rollout: <all at once | behind flag `<name>`, default off | gradual: steps and who watches>
- Kill switch and owner: <how it is turned off, who decides>. The how lives in Rollback.

## Acceptance criteria
1. <observable, testable>
2. <...>

## Out of scope
- <explicitly not doing>

## Approach
Big picture: <where the problem really starts, what already exists that does part of it>

Three approaches were presented; the user picked one.

| | Simplest | Most robust | Third |
|---|---|---|---|
| Idea | <one line> | <one line> | <one line> |
| Reuses · fixes cause or symptom | <existing code · cause/symptom> | <...> | <...> |
| Gain / give up | <...> | <...> | <...> |
| Size · risk · rollback | <S/M/L · ... · ...> | <...> | <...> |

- Chosen: <option and why, picked by the user> · Rejected: <the other two: reason each>
- Trade-offs: <what we gain, what we give up, for each important decision>
- Security, reliability, running cost: <one line each; cost at expected volume and 10x>

## Test strategy
- <layer per criterion: unit, request or integration, component, end to end>
- Failure scenarios tested: <per criterion: dependency down, retry, partial write, bad input, rollback>
- Dev/staging test plan: <yes | no>
- Scale check for query-shape changes: <yes | no>

## Interfaces (when more than one app or service is touched)
- <endpoint or event, request, response, status codes, error cases. Agreed before building.>

## UI design (when a user sees a change)
- <design link or description, states, copy, accessibility notes>

## Routing
- <app or area> → <implementer owns it>. Order: <provider before consumer>.

## Monitoring
Failure points only. Each is tagged `feature:<change>`, uses ids only, and has one test.

| Point | Reason | Level |
|---|---|---|
| <file or flow> | <why it can fail> | error / warning |

Or: `No monitoring needed: <reason>`.

## Rollback
- Revert path: <revert the PR | turn off flag `<name>` | other>. Is reverting alone safe?
- Migration or backfill: <none | reversible how | not reversible, and who approves it>. Backfills run in batches and are reviewed by a human before they run.
- Recovery: <how we restore data and service if it goes wrong, and who does it>
- Trigger: a `bad` (or persistent `watch`) monitor verdict means this section is executed, and the user decides.
- Feature flag: <none, with the reason | name, default off>

## Ship defaults
- Push when CI is green · resolve fixed threads · no replies · no bot re-review on fix rounds
- Overrides from the user: <none | reply | no push | no commit>

## Decisions taken
- <filled during the run>

## Open questions
- <left after the interview, if any>

## Run
- Branch: <type>/<kebab> · Worktree: <path> · Plan: `.shipcrew/plans/<change>/`
