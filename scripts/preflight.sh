#!/usr/bin/env bash
# shipcrew intake preflight: the mechanical checks the captain runs before touching a ticket.
# Prints one JSON object; exit 0 when ok, 1 when something blocks. Run from the worktree.
# Fields: branch, ok, problems[], renameable (no remote branch and no open PR, so a local rename is safe),
#         hasRemote, hasPR (null when gh is missing), dirty, fetched, base.
set -u
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
. "$ROOT/hooks/lib.sh"
command -v jq >/dev/null 2>&1 || { echo "preflight: jq is required." >&2; exit 2; }
TOP=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "preflight: not in a git repo." >&2; exit 2; }
cd "$TOP" || exit 2
SHIPCREW_CONFIG=$(shipcrew_config) || { echo "preflight: no .shipcrew/config.json (run /shipcrew:init)." >&2; exit 2; }
BASE=$(cfg '.baseBranch' main); TYPES=$(shipcrew_types)
branch=$(git branch --show-current); problems=()

if [ -z "$branch" ]; then problems+=("detached HEAD: check out a branch")
else
  [[ "$branch" =~ $(shipcrew_branch_re) ]] || problems+=("name '$branch' must be <type>/<kebab> with type one of: ${TYPES//|/, }")
  [ "$(cfg '.policy.forbidNumericSuffix' true)" = true ] && [[ "$branch" =~ -[0-9]+$ ]] && problems+=("name '$branch' ends in -<digit> (a tool's duplicate suffix)")
  shipcrew_is_protected_branch "$branch" && problems+=("'$branch' is a protected branch")
fi
[ "$(git rev-parse --absolute-git-dir)" = "$(git rev-parse --path-format=absolute --git-common-dir)" ] && problems+=("this is the main checkout, not a worktree")

hasRemote=false; [ -n "$branch" ] && [ -n "$(git ls-remote --heads origin "$branch" 2>/dev/null)" ] && hasRemote=true
hasPR=null
if [ -n "$branch" ] && command -v gh >/dev/null 2>&1; then
  n=$(gh pr list --head "$branch" --state open --json number -q length 2>/dev/null) && { [ "${n:-0}" -gt 0 ] && hasPR=true || hasPR=false; }
fi
dirty=false; [ -n "$(git status --porcelain --untracked-files=no)" ] && dirty=true
[ $dirty = true ] && problems+=("working tree has uncommitted changes")
fetched=false; git fetch -q origin "$BASE" 2>/dev/null && fetched=true
[ $fetched = false ] && problems+=("could not fetch origin/$BASE")
renameable=false; [ $hasRemote = false ] && [ "$hasPR" = false ] && renameable=true

ok=true; [ ${#problems[@]} -gt 0 ] && ok=false
printf '%s\n' "${problems[@]+"${problems[@]}"}" | jq -R -s --arg b "$branch" --arg base "$BASE" \
  --argjson ok $ok --argjson rn $renameable --argjson hr $hasRemote --argjson pr $hasPR --argjson d $dirty --argjson f $fetched '
  {branch:$b, ok:$ok, problems:(split("\n")|map(select(length>0))), renameable:$rn, hasRemote:$hr, hasPR:$pr, dirty:$d, fetched:$f, base:$base}'
[ $ok = true ]
