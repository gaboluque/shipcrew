# Interview guide

Used by the captain in phase 1. The goal is a ticket nobody has to guess at. You ask, the user decides.

## Method

1. **Read first.** Start from `ticket-source.md`. If it is a scout brief (`.shipcrew/scouting/*.md`), its findings are already researched: spot-check the claims that carry a code pointer, then ask only its decisions and open questions. For a big or unfamiliar area, dispatch a `scout` (read-only, mid-tier) instead of researching in this session. If the ticket or its linked page links a design (Figma or similar), fetch it yourself before the first question (use the design tool named in config, or the one available), list the frames and annotations in scope, and note anything the ticket needs that the design doesn't show. Never ask the user to find the link. Send read-only subagents to answer what the code can answer (where is X, what does Y return, does a helper exist). Never ask the user something you can look up.
2. **One question at a time.** Plain words, numbered, one decision each; at most two lines of context, then the question. If the user says they don't understand it, ask it again shorter. Offer options when they exist, mark your recommendation, and say why in one clause. Number the question.
3. **Problem, then success and safety, then technology.** Settle the business problem and the outcome before any question about tools, libraries or architecture. Then define success and safety (below) before any design question. Don't let a technical option into the conversation until the "why", the success signals and the guardrails are agreed.
4. **Walk the decision tree.** Resolve a branch before moving to the next one. Stop at 15 questions and list what's left under **Open questions** in `ticket.md`.
5. **Don't restate** the ticket or recap what you checked.

## What to settle

- **Problem and outcome:** who is affected, what changes for them.
- **Success, after release (ask before design):** what one or two measurable things tell us in a week or a month that this worked? For each: today's number (or that none exists and we must add it), the target, where we read it (an analytics event, a count query, a dashboard) and the time window. Challenge vague answers ("better", "faster") until they are a number. If nothing can be measured, record why and what we will look at instead. Look up in the code or analytics what already exists before asking.
- **Safety (ask before design):** what must not get worse (error rate, latency, cost, support volume, data accuracy) and the limit that counts as bad; who and what data is exposed; how it rolls out (all at once, behind a flag, gradual) and who watches; who can turn it off and how. Ask for the worst realistic failure and what it would cost the user.
- **Simplest design that meets it:** name the simplest approach that satisfies the criteria, and why anything bigger is needed. If the user or the code points to a bigger one, ask what requirement forces it.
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

## Design interview (any change a user sees)

Ask for a design first: image, mockup, annotated screenshot, or a detailed description. Then settle, using the code to answer what it can:

1. Every new or changed screen and component, and which existing components to reuse.
2. States the design doesn't show: loading, empty, error, success, disabled, partial data.
3. Exact copy, including errors and empty states. Placeholder text isn't final until the user says so.
4. Responsive behavior and accessibility basics (focus, labels, contrast, keyboard).
5. Analytics events, if the team tracks them.

The design interview has no question cap and must finish before G1.
