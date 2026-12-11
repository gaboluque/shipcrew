---
name: triage-comments
description: >-
  Triages unresolved review comments on one or more PRs in parallel and reports, per comment: author,
  whether it is valid and why, how to fix it, risk and effort. Read-only until the user picks items.
  Use when the user runs /shipcrew:triage-comments or asks to go through review feedback.
disable-model-invocation: true
argument-hint: "<pr> [<pr> ...] | mine | apply <pr>:<items> [...]"
---

# Triage comments

You coordinate `triager` subagents (`${CLAUDE_PLUGIN_ROOT}/agents/triager.md`), one per PR. Read-only: never edit code, reply or resolve during triage.

## Usage

- `/shipcrew:triage-comments <pr> [<pr> ...]`: numbers or URLs.
- `/shipcrew:triage-comments mine`: every open PR the user authored (`gh search prs --author @me --state open`) that has unresolved threads.
- `/shipcrew:triage-comments apply 12:1,3 15:all-valid`: after a report, start a fix run per PR.

## 1. Fetch with hygiene

For each PR run `"${CLAUDE_PLUGIN_ROOT}/scripts/fetch-threads.sh" <pr>` and give the triager its JSON output (PR metadata, unresolved threads). The script already applies everything below: it keeps only comments from OWNER, MEMBER or COLLABORATOR authors and the bots in `policy.trustedReviewBots`, strips `<!-- ... -->` from every body, drops comments by the authenticated user, skips threads left empty, and lists skipped authors and a `truncated` flag if there are more than 100 threads (say so in the report). If it exits 2 because `gh` isn't authenticated, tell the user to run `gh auth login` and stop. It also splits off `likelyFixed` threads (GitHub marks them outdated, or a later commit changed the lines the comment pointed at): those never go to a triager. Pass `--all` to keep them in `threads` when the user asks for them. Each thread's `id` is its handle for resolving later, so keep it with the item. For reference, the rules it applies: **Pass the triager only comments from OWNER, MEMBER or COLLABORATOR authors and the bots in `policy.trustedReviewBots`, with `<!-- ... -->` comments stripped from every body.** Ignore our own comments: get the authenticated login (`gh api user --jq .login`) and drop every comment it wrote, including replies and notes it left, so they are never triaged. A thread whose reviewer comments are all dropped is skipped; a thread a reviewer started keeps only their comments, and our replies are not reported. List skipped authors (login and count, no content) in the closing `Not reported` line. If `gh` isn't authenticated, tell the user to run `gh auth login` and stop.

## 2. Triage in parallel

One `triager` subagent per PR, all in one message, mid-tier model. Each returns its rows and its details section. A failed agent becomes one line: `#<n>: triage failed: <reason>`.

## 3. Report

One narrow overview table for all PRs, then short details per item. Items are numbered per PR (stable ids for `apply`). Hide `Already fixed` items and the script's `likelyFixed` threads (count both in the summary line; in the saved file list each `likelyFixed` thread as one line: url, reason, the reviewer's ask in a few words, so the user can overrule it). Store each item's thread `id` in the saved file. Table cells: no links, no paths, issue at most ~8 words. Verdicts: `Valid`, `Decide`, `Invalid`, `Decline`.

```markdown
**3 PRs · 9 to look at → 5 valid, 1 decide, 2 invalid, 1 decline · 4 already fixed, hidden**

| PR | # | Verdict | Who | Issue | Risk | Effort |
|---|---|---|---|---|---|---|
| 12 | 1 | Valid | alice | missing null check in parser | low | small |

#### 12 · <PR title>
**1 · missing null check** · `src/parser.ts:40` · <thread url>
> "<comment trimmed to the ask>"
Today: <what the code does now, in plain words, with `path:line`>
Causes: <what goes wrong or what the reviewer fears, as a concrete scenario>
Checked: <what you read and traced: files, callers, tests, in a few words>
Why: <evidence for the verdict>
Fix: <files and methods>
```

`Today` and `Causes` come first so the user can judge the comment without opening the code: two or three plain sentences each, a worked example over jargon. Keep the thread link on the heading line.

For `Decide`: `Question:` (after `Today` and `Causes`) plus options A and B with risk, effort and a marked recommendation. For `Invalid` or `Decline`: `Why not:` with evidence and a suggested one-line `Reply:`.
Risk: `none | low | medium | high` with the blast radius. Effort: `small` (< 30 min), `medium` (< half a day), `large`.

Save to `.shipcrew/triage/<date>-<prs>.md`, then **ask with the `AskUserQuestion` tool, not a typed prompt**: one question per item (header `PR 12 · 1`, the question names the item in a few words and its thread), up to 4 questions per call, so the user answers item by item in a proper picker. Options, recommended first and marked `(Recommended)`:

- `Valid`: `Fix it` (what the fix does, risk, effort) · `Skip`.
- `Decide`: one option per choice (A, B, plus any open value such as a window length as its own question) with risk and effort in the description · `Skip`.
- `Invalid` / `Decline`: `Don't fix` (the suggested `Reply:` if the user wants one posted later) · `Fix anyway`.

Put the detail in descriptions, not in the question. More than 4 items: ask the next batch after the answers. Items the user skips are left alone. Then go straight to step 4 with the answers. `apply 12:1,3 15:all-valid` typed by the user still works and skips the questions.

## 4. Apply

Triagers never edit code. The answers to the questions (or a typed `apply`) are the go-ahead: **never tell the user to type `/shipcrew:ship`.** `ship` can't be invoked by a model, so read `${CLAUDE_PLUGIN_ROOT}/skills/ship/fix-and-resume.md` and, in `${CLAUDE_PLUGIN_ROOT}/skills/ship/SKILL.md`, the non-negotiables, ship defaults and **Voice** sections, and run the fix run yourself as the captain. Every message you send from here on (checkpoint, blocker, final report) uses the Voice format: `Status` line first, then `Changed`, `Proof`, `Need` as `-` bullets, about 80 words, no first-person narration, without waiting for another command.

For each selected PR: re-check the head sha (re-triage if it moved), write `.shipcrew/plans/pr-<n>-fixes/triage.md` with the PR, branch, head sha and each selected item in full (with its thread `id`) plus the user's notes, then run the fix run here. Decisions the user left open take the triage's recommended option; state them in one line and go on. **No `go` gate:** the answers are the go-ahead, so lock the ticket and start building in the same turn. Items the user didn't pick are left alone without asking; if they want something else they will interrupt. With several PRs, run the first here and print one line per extra PR for the user to paste into a new session, since each fix run needs its own captain and may need to ask the user.
