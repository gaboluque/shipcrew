# Interview guide

Used by the captain in phase 1. The goal is a ticket nobody has to guess at. You ask, the user decides.

## Method

1. **Scout first, then grill.** Start from `ticket-source.md`. Before the first question, dispatch a `scout` (read-only, mid-tier) with the ticket text and repo path(s) to bring back everything the interview needs: the code, baselines, risks, third-party limits, and three alternative approaches. Skip it only when the source is already a scout brief (`.shipcrew/scouting/*.md`) or the user says to skip; then spot-check the claims that carry a code pointer. Save the brief to `PLAN/scout-brief.md`. The scout answers what can be looked up; you grill the user only on what it could not settle: decisions, open questions and anything it flagged unknown. If the ticket or its linked page links a design (Figma or similar), fetch it yourself before the first question (use the design tool named in config, or the one available), list the frames and annotations in scope, and note anything the ticket needs that the design doesn't show. Never ask the user to find the link. Send read-only subagents to answer what the code can answer (where is X, what does Y return, does a helper exist). Never ask the user something you can look up.
2. **One question at a time.** Plain words, numbered, one decision each; at most two lines of context, then the question. If the user says they don't understand it, ask it again shorter. Offer options when they exist, mark your recommendation, and say why in one clause. Number the question.
3. **Problem, then success and safety, then technology.** Settle the business problem and the outcome before any question about tools, libraries or architecture. Then define success and safety (below) before any design question. Don't let a technical option into the conversation until the "why", the success signals and the guardrails are agreed.
4. **Walk the decision tree.** Resolve a branch before moving to the next one. Stop at 15 questions and list what's left under **Open questions** in `ticket.md`.
5. **Don't restate** the ticket or recap what you checked.

## What to settle

- **Problem and outcome:** who is affected, what changes for them.
- **Success, after release (ask before design):** what one or two measurable things tell us in a week or a month that this worked? For each: today's number (or that none exists and we must add it), the target, where we read it (an analytics event, a count query, a dashboard) and the time window. Challenge vague answers ("better", "faster") until they are a number. If nothing can be measured, record why and what we will look at instead. Look up in the code or analytics what already exists before asking.
- **Safety (ask before design):** what must not get worse (error rate, latency, cost, support volume, data accuracy) and the limit that counts as bad; who and what data is exposed; how it rolls out (all at once, behind a flag, gradual) and who watches; who can turn it off and how. Ask for the worst realistic failure and what it would cost the user.
- **Three approaches, then the pick:** see below. Not asked as an open question: you present them.
- **Trade-offs of important decisions:** for each decision that is hard to undo or that the user chose between options, record what we gain, what we give up, and why (goes in the ticket's **Approach** trade-offs line).
- **Security, reliability and running cost, from the start:** who may do this and what data it touches; what happens when a dependency is slow or down; what it costs to run (queries, third-party calls, jobs, storage) at the expected volume and at 10x. Ask once; don't leave it to review.
- **Acceptance criteria:** each one observable and testable.
- **Out of scope:** what the user explicitly doesn't want.
- **States next to the happy path:** empty, expired, repeated, already-done, retry, partial failure, and every case a new rule implies.
- **Interfaces:** when two apps or services are touched, the request and response shapes, status codes and error cases, agreed before anyone builds.
- **Data:** migrations, backfills (reversible? in batches? who approves?), anything that touches sensitive data.
- **Rollback and flags:** can the change be reverted alone? Does it need a flag, and off by default?
- **Monitoring and recovery:** where would this fail in production, what event would show it before customers complain, who gets it, and how do we recover and restore data?
- **Failure scenarios to test:** for each acceptance criterion, the failure to prove (dependency down, retry, partial write, bad input, rollback), not only the success path. They become tests in the ticket's test strategy.
- **Plain-language summary:** end by restating the decision to the user in two or three sentences a non-technical stakeholder would follow (problem, what we're doing, what could go wrong, how we'd know). It goes at the top of `ticket.md`.
- **Ownership:** which implementer owns which part. If the work touches a part of the codebase no implementer owns, stop and ask.

## Three approaches (every ticket, before it is locked)

Once success, safety and the requirements are settled, present exactly three alternatives, built from the scout brief and the answers. Never lock a ticket on a single approach, and never pick for the user.

Goal: no rebuilding what we already have, and no patching what should be fixed at the root. Before the options, show the user the scout's **big picture** in a few lines: the pieces involved, where the problem actually starts, and what already exists that does part of the job. Every option must then say what existing code it **reuses** and whether it fixes the **cause or the symptom**. A new helper, table or service needs the reason the existing one doesn't fit. A symptom fix is allowed only when labeled a patch, with what it leaves broken and when the root fix would come. Verify the scout's "already have" and "root cause" claims against the code yourself before you present them.

1. **Simplest:** the least that meets every acceptance criterion. If a bigger option is offered, say which requirement forces it.
2. **Most robust:** the one that holds up best at 10x volume, under failure and over time, even if it costs more.
3. **A third, genuinely different idea** (a different boundary, reuse or buy, a phased route), not a variation of the first two.

Show them side by side in one table, in plain words: the idea in one line, what we gain, what it reuses, cause or symptom, what we gain, what we give up, rough size (S, M, L), risk and how it rolls back. Mark your recommendation and why in one clause. Then ask the user to pick one, or combine, with `AskUserQuestion`. If the tradeoff is truly open and the ticket is complex, offer prototypes first (`optional-phases.md`, 1b). If only one approach is really possible, still list the other two and say why they fail. The pick, and the two rejected options with reasons, go in the ticket's **Approach** section.

## Design interview (any change a user sees)

Ask for a design first: image, mockup, annotated screenshot, or a detailed description. Then settle, using the code to answer what it can:

1. Every new or changed screen and component, and which existing components to reuse.
2. States the design doesn't show: loading, empty, error, success, disabled, partial data.
3. Exact copy, including errors and empty states. Placeholder text isn't final until the user says so.
4. Responsive behavior and accessibility basics (focus, labels, contrast, keyboard).
5. Analytics events, if the team tracks them.

The design interview has no question cap and must finish before G1.
