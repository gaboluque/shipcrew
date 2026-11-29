#!/usr/bin/env bash
# shipcrew spawn: creates a worktree on a correctly named branch. Never lets a tool add a numeric suffix.
# Usage: spawn.sh --new <type>/<kebab> [--base <ref>] [--name <folder>]   new work (default base origin/<baseBranch>)
#        spawn.sh --pr <number>                                            the PR's head branch
#        spawn.sh --branch <name>                                          an existing branch, local or remote
# Prints the worktree path on the last line. Exit 0 created, 1 refused (reason on stderr), 2 setup problem.
set -u
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
. "$ROOT/hooks/lib.sh"
command -v jq >/dev/null 2>&1 || { echo "spawn: jq is required." >&2; exit 2; }
common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || { echo "spawn: not in a git repo." >&2; exit 2; }
main=$(dirname "$common"); cd "$main" || exit 2
SHIPCREW_CONFIG=$(shipcrew_config) || { echo "spawn: no .shipcrew/config.json (run /shipcrew:init)." >&2; exit 2; }
BASE=$(cfg '.baseBranch' main); TYPES=$(shipcrew_types)
mode=""; arg=""; base=""; name=""
while [ $# -gt 0 ]; do
  case "$1" in
    --new|--pr|--branch) mode=${1#--}; arg=${2:-}; shift 2;;
    --base) base=${2:-}; shift 2;;
    --name) name=${2:-}; shift 2;;
    *) echo "spawn: unknown option $1" >&2; exit 2;;
  esac
done
[ -z "$mode" ] || [ -z "$arg" ] && { echo "spawn: need --new <type>/<kebab>, --pr <n> or --branch <name>." >&2; exit 2; }
refuse() { echo "spawn: $*" >&2; exit 1; }

check_name() { # a branch name we would create
  [[ "$1" =~ $(shipcrew_branch_re) ]] || refuse "'$1' must be <type>/<kebab> with type one of: ${TYPES//|/, }."
  [ "$(cfg '.policy.forbidNumericSuffix' true)" = true ] && [[ "$1" =~ -[0-9]+$ ]] && refuse "'$1' ends in -<digit>; pick a name without a numeric suffix."
}
have_local()  { git show-ref --verify --quiet "refs/heads/$1"; }
have_remote() { [ -n "$(git ls-remote --heads origin "$1" 2>/dev/null)" ]; }
checked_out() { git worktree list --porcelain | grep -qx "branch refs/heads/$1"; }

case "$mode" in
  pr)
    command -v gh >/dev/null 2>&1 || refuse "gh is required for --pr."
    branch=$(gh pr view "$arg" --json headRefName -q .headRefName 2>/dev/null) && [ -n "$branch" ] || refuse "could not read PR $arg (gh auth login?)."
    existing=1;;
  branch) branch=$arg; existing=1;;
  new) branch=$arg; existing=0; check_name "$branch";;
  *) echo "spawn: bad mode" >&2; exit 2;;
esac
checked_out "$branch" && refuse "'$branch' is already checked out in another worktree ($(git worktree list --porcelain | awk -v b="refs/heads/$branch" '/^worktree /{p=$2} $0=="branch " b {print p}')). Reuse it or pick another name."

if [ $existing = 0 ]; then
  have_local "$branch" && refuse "'$branch' exists locally. Reuse it with --branch, or pick another name (never add -2)."
  have_remote "$branch" && refuse "'$branch' exists on the remote. Use --branch to continue it, or pick another name (never add -2)."
fi

root=$(cfg '.worktree.root' "../$(basename "$main")-worktrees"); root=${root/#\~/$HOME}
case "$root" in /*) ;; *) root="$main/$root";; esac
mkdir -p "$root" || exit 2; root=$(cd "$root" && pwd -P)
[ -z "$name" ] && name=${branch#*/}
path="$root/$name"
[ -e "$path" ] && refuse "$path already exists. Pass --name <folder> to use another folder."

if [ $existing = 1 ]; then
  git fetch -q origin "$branch" 2>/dev/null
  if have_remote "$branch"; then git worktree add -q --track -b "$branch" "$path" "origin/$branch" 2>/dev/null || { have_local "$branch" && git worktree add -q "$path" "$branch"; }
  elif have_local "$branch"; then git worktree add -q "$path" "$branch"
  else refuse "branch '$branch' not found locally or on the remote."; fi
else
  [ -z "$base" ] && base="origin/$BASE"
  git fetch -q origin "${base#origin/}" 2>/dev/null
  git rev-parse --verify -q "$base^{commit}" >/dev/null || refuse "base '$base' not found."
  git worktree add -q "$path" -b "$branch" "$base" || exit 2
fi
got=$(git -C "$path" branch --show-current 2>/dev/null)
[ "$got" = "$branch" ] || refuse "created $path but it is on '$got', not '$branch'. Fix before continuing."
echo "Created $path on $branch${base:+ (base $base)}."
echo "$path"
