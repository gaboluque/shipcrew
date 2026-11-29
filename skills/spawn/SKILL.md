---
name: spawn
description: >-
  Creates a worktree on a correctly named branch for a task and tells the user how to start the
  captain in it. Chooses the branch the smart way: the open PR's head branch when there is one,
  otherwise <type>/<kebab> with a preflight that never lets a tool add a numeric suffix. Use when the
  user runs /shipcrew:spawn or wants a task in its own workspace.
disable-model-invocation: true
argument-hint: "<ticket | pr number | free text> [--name <kebab>]"
---

# Spawn

You are a launcher, not the captain: create the worktree, report, stop. Never interview, never edit product code, never fetch the ticket (the captain does that).

Read `.shipcrew/config.json` for `baseBranch`, `policy` and `worktree`.

## 1. Choose the branch

| Situation | Branch | Base |
|---|---|---|
| Work on an existing PR (a PR number or URL, or a fix run) | The PR's head branch: `gh pr view <n> --json headRefName -q .headRefName` | `origin/<head>` (fetch it first) |
| A ticket that already has an open PR of the user's (`gh pr list --search "<id>" --author @me --state open --json number,headRefName`) | That PR's head branch (several matches: ask) | `origin/<head>` |
| A branch the user names | That branch | `origin/<branch>` |
| A slice that depends on another (stacked PR) | `<type>/<kebab>` | `origin/<previous slice's branch>` |
| New work | `<type>/<kebab>` | `origin/<baseBranch>` (fetch it first) |

**Naming new work.** `<type>`: `fix` if the input says bug, fix, crash, error or regression; `chore` for refactor, tooling, docs, tests, deps or cleanup; otherwise `feat`. `<kebab>`: 2 to 5 words from the ticket or brief title, with no ticket id and never the worktree folder name verbatim. When all you have is an id (you can't read the tracker here), use `<type>/<id-lowercased>`; the captain renames it at intake once he has read the ticket (safe: no PR exists yet).

**Preflight** is done by the script in step 2: the name must match `policy.branchTypes` as `<type>/<kebab>` with no `-<digit>` suffix, be free locally and on the remote (an existing branch with an open PR means the PR rows above; without a PR, ask: reuse or another name), and not be checked out in another worktree.

## 2. Create the worktree

Run the script; it does the preflight above (name, suffix, local and remote clash, checked out elsewhere, folder taken), creates the worktree under `worktree.root` (default `../<repo>-worktrees`) and verifies the branch:

```bash
"${CLAUDE_PLUGIN_ROOT}/scripts/spawn.sh" --new <type>/<kebab> [--base origin/<previous slice's branch>] [--name <folder>]   # new work or a stacked slice
"${CLAUDE_PLUGIN_ROOT}/scripts/spawn.sh" --pr <n>                  # the PR's head branch
"${CLAUDE_PLUGIN_ROOT}/scripts/spawn.sh" --branch <name>           # an existing branch, local or remote
```

Exit 1 means refused, with the reason on stderr: report it, and for a clash ask the user (reuse or another name). Never work around a refusal by adding `-2`. The last line of stdout is the worktree path. Your own work is choosing the row in the table and the name; the script does the rest. Using another worktree manager is fine as long as the result is a worktree on exactly `<branch>`; `docs/ADAPTERS.md` lists what to check.

## 3. Free-text work

Write `.shipcrew/spawn/<name>/brief.md` (what, why, known facts with paths and links, out of scope), from what the user said plus what you know. Nothing invented. The captain treats it as an unverified starting point.

## 4. Report (three lines at most)

```text
Created <path> on <branch> (base <base>).
Start the captain there:  cd <path> && claude   then   /shipcrew:ship <ref | brief path>
Brief: .shipcrew/spawn/<name>/brief.md   (free text only)
```

Never start the next step yourself. One worktree per task; don't create a second for a task already running.
