# <Project name>: project brief

_Prepared by the scout on <date> for <audience>. Status: draft for discussion. `?` marks anything not confirmed._

## In short
<3 to 5 sentences a busy reader can stop at: the problem, who has it, what we propose, how we will know it worked, the main risk, and the size of the effort.>

## The problem and who has it
<Who is affected, what they do today, what it costs them or us. Numbers where we have them (how many people, how often), with the source. No jargon.>

## The big picture
<A small plain diagram (boxes and arrows, or a short numbered flow) of the pieces involved and where the problem sits. Then three short lists. **Already have:** what exists that does part of this, and how far it gets. **Where it really starts:** the root cause, and whether the obvious fix would only patch the symptom. **How the pieces match:** reuse as is, change at the source, genuinely missing. Technical pointers in brackets only where a decision depends on them.>

## Current state
<What already exists that this builds on, what is missing, and anything surprising, in plain words and in the flow of the story. Close precedents: the nearest thing we already built and how it went. Limits of any outside service we rely on, with the link to its docs. Only where a decision hangs on a technical fact, add the pointer in brackets, for example "(`path:line`)" or "(#PR)". No other code references.>

## Proposal
<What changes for the user, in plain words, as a short story or list. Then what stays the same. No class, table or endpoint names.>

## How we will know it worked
| What we measure | Today | Target | How we will read it | When |
|---|---|---|---|---|
| <one user or business outcome> | <number, or "not tracked yet: needs <event>"> | <number> | <report, event, query> | <window after launch> |

**What we need to start tracking before launch:** <events or reports that don't exist yet, or "nothing, all exists">.
**If nothing can be measured:** <why, and what we will look at instead>.

## What must not get worse
| Guardrail | Today | Limit that means "bad" | Who watches |
|---|---|---|---|

Who and what data is affected (sensitive data yes or no), how we release it (all at once, behind a switch, gradually), and who can turn it off.

## Risks
| Risk | How likely | How bad | What we do about it |
|---|---|---|---|
| <plain-language risk> | low / medium / high | low / medium / high | <mitigation or "accept: reason"> |

Include what could go wrong for users, for the business and for delivery (dependencies, unknowns, people).

## Options we considered
| Option | What it is | Reuses | Fixes | Gains | Gives up | Size |
|---|---|---|---|---|---|---|
| **A (recommended)** | | <what we already have> | cause / symptom | | | S / M / L |
| B (simplest) | | | | | | |
| C (most robust) | | | | | | |
| Do nothing | | | | | | |

**Why A:** <two sentences>. **What would change our mind:** <one line>.

## Scope
**In:** <list> · **Out, on purpose:** <list> · **Later:** <list>

## Effort, rollout and dependencies
- **Size:** <S / M / L, with a rough range and how confident we are, and why>
- **Phases:** <what ships first, what next; what a useful first release is>
- **Depends on:** <other teams, vendors, data, approvals, decisions>

## Decisions we need from the product team
1. <the decision, the options, our recommendation in a clause>
