# Changelog

All notable changes to this project are documented here. The format follows [Keep a Changelog](https://keepachangelog.com/), and the project uses semantic versioning.

## [0.3.30] - 2026-12-19

### Changed

- `/shipcrew:ship` now runs the `scout` first, on every ticket, to bring back the code, baselines, risks and alternatives, then grills the user only on what the scout could not settle. The brief is saved to `PLAN/scout-brief.md`.
- Every ticket presents **three approaches** before it is locked: the simplest, the most robust, and a genuinely different third, side by side with gains, costs, size, risk and rollback, with a recommendation. The user picks (or combines); the choice and the two rejected options go in the ticket's **Approach** section. Prototypes, when used, sketch these three.
- The scout now draws **the big picture** first: the pieces involved and how they connect, what already exists that does part of the job, where the problem really starts (root cause, and whether the obvious fix would only patch a symptom), and how the pieces match. It is a new section in `templates/scout-brief.md`. Every option states what existing code it reuses and whether it fixes the cause or the symptom; a symptom fix must be labeled a patch. The captain verifies those claims against the code before presenting. The reviewer flags rebuilds and patches against the ticket's Approach.

## [0.3.29] - 2026-12-17

### Added

- `/shipcrew:tester <change> [env]`: runs the existing `tester` agent on demand. It checks the environment is not production, settles a synthetic account, confirms the build is deployed, and reports pass or fail per acceptance criterion to `PLAN/reports/tester.md`. Previously the tester was reachable only through the captain.

## [0.3.28] - 2026-12-11

### Added

- **`scout`** agent and `/shipcrew:scout`: a read-only researcher that studies the code, reads baselines for the metrics to track, weighs risks (users, business, delivery) and alternatives, checks third-party docs, and writes a plain-language project brief for the product team (`templates/scout-brief.md`): what and why, success metrics, guardrails, risks, options with a recommendation, scope, size and decisions needed. It reads as one document with no appendices: technical pointers appear in brackets only where a decision depends on them. Briefs are saved to `.shipcrew/scouting/`.
- `/shipcrew:ship <brief path>` starts from a scout brief and asks only its open questions; the captain can also dispatch a scout during the interview for a big or unfamiliar area.
- `lessons/scout.md` and the `scout` role in `lessons.sh`.

## [0.3.27] - 2026-12-11

### Added

- **Success and safety** is defined before any design. The interview settles what "worked" means after release (measurable signals with baseline, target, where read and when) and what must not get worse (guardrails, exposure, rollout, kill switch). It is a new section in `ticket.md`, shown at G1 and in the final report.
- The reviewer checks that each success signal and guardrail can be read after release; the implementer adds the events the ticket names; `/shipcrew:monitor` reads the signals and guardrails and reports success as `on track`, `missed` or `too early`.

## [0.3.26] - 2026-12-11

### Fixed

- A fix run started from `/shipcrew:triage-comments` skipped the Voice format, so its messages came back as prose. The triage skill now points at `fix-and-resume.md` and the Voice section (the old "Fix run" section name was stale after 0.3.25).

## [0.3.25] - 2026-12-11

### Added

- `scripts/lessons.sh <role>`: prints only the active lessons for a role, shared ones first, so agents no longer read whole lesson files and skip the enforced ones.
- `reviewerModel` in `scripts/tier.sh` output (haiku, sonnet, opus, opus by tier), overridable with `models.reviewer` in config.
- Prompt-size budgets in `scripts/selftest.sh` for the ship, review, brief and agent files.

### Changed

- `skills/ship/SKILL.md` is about 24% smaller: examples, optional phases (prototypes, bot rounds, staging, monitor) and fix/resume moved to linked files read only when needed.
- `skills/review/SKILL.md` keeps the passes; lenses, scale and operability questions and the mutation check moved to `lenses.md`, read for `standard` and `full` only. Duplicated operability text removed; lens subagents only on `full`.
- Agents and the worker brief call `lessons.sh`; the repeated Voice paragraphs now live once in the worker brief.

## [0.3.24] - 2026-12-11

### Added

- `/shipcrew:improve-reviewer`: mines teammates' real PR reviews into reports and merges the checks the team enforces into the project's own `.shipcrew/review/` files. Repo, reviewers, skipped paths and target folder come from `review.improve` in the project config, so the plugin carries no project-specific content. Ships `scripts/fetch-reviews.py` (any GitHub repo).

## [0.3.23] - 2026-12-11

### Added

- Review context step: linked ticket, stacked and sibling PRs, cross-repo consumers, fetched text treated as data, unreachable sources reported as coverage gaps. Closes the gap with Circle's `sunny-code-review`, so shipcrew's reviewer can stand alone.

## [0.3.22] - 2026-12-11

### Added

- Hold push: the captain writes `shipcrew-hold-push` in the git common dir when the user says "no push until I review"; the guard and the pre-push hook refuse every push until it is removed.
- `policy.maxPrBodyLines` (default off): the guard denies `gh pr create` and `gh pr edit` with a longer body.
- Reviewers ask five operability questions (recover, troubleshoot, restore, deploy, detect) and report only those a change weakens.
- Intake interview and ticket: problem before technology, simplest design, trade-offs, security/reliability/running cost, monitoring and recovery, failure scenarios to test, and a plain stakeholder summary.

### Changed

- Captain: propose the PR split before building; explain in plain words when the user doesn't understand.
- Triager: every question to the user opens with a one-line summary of the comment.

## [0.3.21] - 2026-12-01

### Changed

- Reviewer: every verdict, approvals included, opens with a plain "why it works" line and glosses any language or framework idiom it relies on.
- Captain: questions are plain, numbered, one decision each; a rewritten shorter question when the user says they don't understand.
- Guard: block messages print the bypass. `SHIPCREW_SKIP_GUARD=1` now also works written in front of the command (the hook never saw it before). New `SHIPCREW_NO_TICKET=1` for `requireTicketInTitle`. The pre-push branch message covers deliberate cherry-pick branches (`exemptBranchPattern`).
- `gate.sh`: a failure made only of missing-module type errors outside the changed files is reported as environment noise; pre-push allows it and CI decides.
- Captain: no polling subagents (deckhands are lookups only); when it can't run a user-typed skill it prints the exact line to type.
- `review.standardsFile` accepts a string or a list of paths; the reviewer and triager read all of them. The "why it works" line is required on every tier and verdict.
- `selftest.sh`: 102 checks.

## [0.3.20] - 2026-11-29

### Added

- `scripts/tier.sh`: review tier and risk level from the diff, not size alone: critical paths, risky added lines, sensitive-data names, code without tests, tests removed, several apps, files that keep getting fixed. Any high signal means `full`. New optional `risk` config (`paths`, `content`, `sensitive`, `noDefaults`).
- `scripts/progress.sh`: owns `progress.md` (`init`, `done`, `skip`, `note`, `next`, `list`), so the captain stops rewriting it and `resume` is one call.
- `scripts/ci.sh`: waits for PR checks with no token cost and prints one JSON result; on red it saves the tail of each failed job's log and counts attempts for the retry cap.
- `scripts/resolve-threads.sh`: resolves review threads by id after checking each belongs to the PR; never replies.
- All new scripts covered by `scripts/selftest.sh` (now 95 checks).
- `fetch-threads.sh` splits off `likelyFixed` threads (GitHub outdated, or the commented lines changed in a later commit) so the triager skips them; `--all` keeps them.

### Fixed

- `report-facts.sh` size exclusion: `awk -v` stripped the backslashes in the regex, so a path like `special/` counted as a test file.

## [0.3.19] - 2026-11-29

### Added

- `scripts/preflight.sh`: intake branch checks as JSON (name, suffix, protected, main checkout, clean tree, remote, open PR, fetch).
- `scripts/spawn.sh`: creates the worktree for `--new`, `--pr` or `--branch` with every name and clash check; `/shipcrew:spawn` now calls it.
- `scripts/redproof.sh`: runs new tests against the base commit in a throwaway worktree and records yes, suspect or no per file.
- `scripts/report-facts.sh`: gate marker, red-proof counts, size against the limit, crew log rows and tokens for the final report. New optional `size` config.
- `scripts/fetch-threads.sh`: unresolved review threads with the trust rules applied (trusted authors and bots, HTML comments stripped, own comments dropped).
- `usage.sh --latest --md` for a markdown token table of the current run.
- All of the above covered by `scripts/selftest.sh` (62 checks).

## [0.3.18] - 2026-11-27

### Added

- `policy.exemptBranchPattern`: branches matching the regex skip the pre-push branch-name and gate checks.
- Review reports open with a plain "Why it works" line.
- Intake fetches a linked Figma design and lists what is in scope before the first question.

### Changed

- The brevity and plain-language rules now cover PR bodies, tickets and reports, not only chat.

## [0.3.17] - 2026-11-27

### Added

- `prototype` setting in `.shipcrew/config.json`: `mode` is `ask` (default), `auto` or `off`, and `options` caps the approaches (max 3). Documented in `docs/CONFIGURATION.md`.

## [0.3.16] - 2026-11-27

### Added

- `prototyper` agent and ship phase 1b: for complex or open-ended tickets the captain sketches 2 or 3 approaches as throwaway code, one scratch worktree each, in parallel. It compares them on scale, cleanliness, performance, failure modes, readability, risk and effort using what the sketches showed, recommends one, and the user picks at G1. The winner is rebuilt test-first by the implementer; prototypes are never committed. The captain asks first whether to prototype (with the question picker). The ticket gains an `Approach` section.

## [0.3.15] - 2026-11-27

### Changed

- Triager is critical both ways: it restates the claim, reads callers and tests, traces a concrete scenario, hunts for counter-evidence and checks the suggested fix. No default verdict: `Valid` needs a traced failure, `Invalid` needs disproof, otherwise `Decide`. Items show a `Checked:` line.

## [0.3.14] - 2026-11-27

### Added

- Reviewer: a "right change?" pass before line-by-line, lenses for boundaries and coupling, failure modes and operability, hidden cost, meaningful tests and readability, and non-blocking scale questions (thousands of calls a day or a second, 10x growth), reported as `Question`.

### Changed

- Review reports say why, name up to 2 good decisions, and suggest a lint rule, doc or lesson for repeated comments.

## [0.3.13] - 2026-11-27

### Changed

- Fix runs started from `triage-comments` skip the `go` gate: the picked answers start the build, and unpicked items are not asked about again.

## [0.3.12] - 2026-11-27

### Changed

- `triage-comments` asks what to do per item with the question picker (fix, option A or B, skip) instead of a typed `apply` prompt.

## [0.3.11] - 2026-11-27

### Changed

- Removed the prefixed `/shipcrew:shipcrew` entry; the standby instructions moved to `docs/STANDBY.md`.

## [0.3.10] - 2026-11-27

### Added

- `/shipcrew`: loads the captain's context (config, rules, lessons, active runs) without starting a ship run. Instructions in `docs/STANDBY.md`, invoked by a user-level `~/.claude/commands/shipcrew.md`, because plugin commands are always prefixed.

## [0.3.9] - 2026-11-27

### Changed

- `triage-comments apply` runs the fix run itself instead of asking the user to type `/shipcrew:ship fix <pr>`.

## [0.3.8] - 2026-11-27

### Changed

- Triage items now explain what the code does today and what that causes, before the verdict reasoning.

## [0.3.7] - 2026-11-27

### Changed

- `triage-comments` ignores the user's own comments (replies and notes), so only other people's feedback is triaged.

## [0.3.6] - 2026-11-26

### Added

- Gate lock: one gate at a time per repo across worktrees (`gate.lock`, `gate.lockTimeout`).
- Per-app `env` (with a `{slug}` worktree placeholder) and `setup`, so each worktree can use its own test database or port.
- Per-app `teardown`, run after the checks (pass or fail), to remove what `setup` created.

## [0.3.5] - 2026-11-26

### Changed

- Report blocks with nothing to say are omitted instead of saying "Nothing".

## [0.3.4] - 2026-11-26

### Changed

- Report blocks are separated by a blank line, and `Changed`, `Proof` and `Need` hold their content as bullets.

## [0.3.3] - 2026-11-26

### Changed

- Report lines carry a fixed emoji for fast scanning: ✅/⏳/🙋/⛔/❌ by state on `Status`, 📝 `Changed`, 🧪 `Proof`, 👉 `Need`.

## [0.3.2] - 2026-11-26

### Changed

- Report voice: checkpoint messages use four labelled lines (`Status`, `Changed`, `Proof`, `Need`), about 80 words, overflow to a file, failures keep full detail in a linked file. The final report template opens with the same four lines.

## [0.3.1] - 2026-11-26

### Changed

- Draft PR bodies now follow the repo's own pull request template (searched in `.github/`, the repo root and `docs/`, app folder first) with headings verbatim, and a short fallback template when none exists. Rules live in `templates/pr-body.md`.

## [0.3.0] - 2026-11-25

### Added

- `scripts/usage.sh`: tokens per session, captain and subagent (by type), from local transcripts. `/shipcrew:retro` reports cost outliers; the final report's crew log gains a tokens column.

### Changed

- `implementer` is limited to `Read, Write, Edit, Bash, Grep, Glob`, so it no longer carries every connected MCP server's tool descriptions.
- `gate.sh` prints one line per passing check and only the tail of a failing one, with the full log on disk.
- CI and bot-review waits use a background command, not a polling subagent.

## [0.2.0] - 2026-11-25

### Added

- `/shipcrew:retro`: reads recent conversations of the project, clusters corrections and feedback, compares them with existing lessons and hooks, and proposes fixes (applied only on approval). Backed by `scripts/transcripts.sh`.

## [0.1.2] - 2026-11-25

### Added

- "Voice" rules for the captain and agents (result first, say it once, one question, 6-line cap) with a before/after example, and starter lesson L-shared-007.

## [0.1.1] - 2026-11-25

### Fixed

- Hook command and skill commands now quote `${CLAUDE_PLUGIN_ROOT}`, so installs under a path with spaces (for example `Application Support`) no longer fail with "Permission denied".

## [0.1.0] - Unreleased

### Added

- Plugin with skills `init`, `ship`, `spawn`, `review`, `triage-comments`, `monitor`, `lesson`.
- Agents: `implementer`, `reviewer`, `triager`, `tester`, `monitor`.
- Guardrails: PreToolUse guard, git `commit-msg` and `pre-push` hooks, and `scripts/gate.sh` with per-commit gate markers.
- Config-driven policy (`.shipcrew/config.json`) with examples for a generic repo, a Node monorepo and a Rails app in containers.
- Lessons system with `enforced`, `promoted` and `retired` statuses and a monthly prune.
- Docs: quickstart, workflow, configuration, customizing, adapters, threat model.
- `scripts/selftest.sh` and `scripts/scan-private.sh`.
