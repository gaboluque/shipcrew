#!/usr/bin/env bash
# shipcrew resolve-threads: resolve review threads on one PR, by thread id (the `id` fetch-threads.sh returns).
# Each id is checked first: it must be a thread of this PR in this repo, or it is refused. Already-resolved
# threads are reported, not touched. It never posts a reply.
# Usage: resolve-threads.sh <pr number | url> <thread id>... [--dry-run]
# Output (JSON): {pr, resolved:[id], alreadyResolved:[id], refused:[{id,reason}], failed:[{id,reason}], dryRun}
# Exit: 0 when nothing was refused or failed, 1 otherwise, 2 on a usage or auth error.
set -u
command -v jq >/dev/null 2>&1 || { echo "resolve-threads: jq is required." >&2; exit 2; }
command -v gh >/dev/null 2>&1 || { echo "resolve-threads: gh is required." >&2; exit 2; }
pr=""; dry=false; ids=()
while [ $# -gt 0 ]; do case "$1" in
  --dry-run) dry=true; shift;;
  *) if [ -z "$pr" ]; then pr=$1; else ids+=("$1"); fi; shift;; esac; done
[ -n "$pr" ] && [ ${#ids[@]} -gt 0 ] || { echo "usage: resolve-threads.sh <pr> <thread id>... [--dry-run]" >&2; exit 2; }
num=${pr##*/}; [[ "$num" =~ ^[0-9]+$ ]] || { echo "resolve-threads: bad PR '$pr'." >&2; exit 2; }
repo=$(gh repo view --json nameWithOwner -q .nameWithOwner 2>/dev/null) || { echo "resolve-threads: gh is not authenticated or this is not a GitHub repo." >&2; exit 2; }

resolved=(); already=(); refused=(); failed=()
j() { jq -nc --arg id "$1" --arg r "$2" '{id:$id,reason:$r}'; }
for id in "${ids[@]}"; do
  info=$(gh api graphql -f id="$id" -f query='
    query($id:ID!){node(id:$id){__typename ... on PullRequestReviewThread{isResolved pullRequest{number repository{nameWithOwner}}}}}' 2>/dev/null) \
    || { failed+=("$(j "$id" "lookup failed")"); continue; }
  kind=$(jq -r '.data.node.__typename // ""' <<<"$info")
  if [ "$kind" != PullRequestReviewThread ]; then refused+=("$(j "$id" "not a review thread")"); continue; fi
  if [ "$(jq -r '.data.node.pullRequest.number' <<<"$info")" != "$num" ] || [ "$(jq -r '.data.node.pullRequest.repository.nameWithOwner' <<<"$info")" != "$repo" ]; then
    refused+=("$(j "$id" "belongs to another PR or repo")"); continue
  fi
  if [ "$(jq -r '.data.node.isResolved' <<<"$info")" = true ]; then already+=("$id"); continue; fi
  if [ $dry = true ]; then resolved+=("$id"); continue; fi
  if gh api graphql -f id="$id" -f query='mutation($id:ID!){resolveReviewThread(input:{threadId:$id}){thread{isResolved}}}' >/dev/null 2>&1
  then resolved+=("$id"); else failed+=("$(j "$id" "resolve call failed (permissions?)")"); fi
done
arr() { if [ $# -eq 0 ]; then echo '[]'; else printf '%s\n' "$@" | jq -R . | jq -s .; fi; }
objs() { if [ $# -eq 0 ]; then echo '[]'; else printf '%s\n' "$@" | jq -s .; fi; }
jq -n --argjson pr "$num" --argjson dry $dry --argjson res "$(arr ${resolved[@]+"${resolved[@]}"})" --argjson al "$(arr ${already[@]+"${already[@]}"})" \
  --argjson rf "$(objs ${refused[@]+"${refused[@]}"})" --argjson fl "$(objs ${failed[@]+"${failed[@]}"})" \
  '{pr:$pr, resolved:$res, alreadyResolved:$al, refused:$rf, failed:$fl, dryRun:$dry}'
[ ${#refused[@]} -eq 0 ] && [ ${#failed[@]} -eq 0 ]
