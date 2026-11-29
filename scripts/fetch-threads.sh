#!/usr/bin/env bash
# shipcrew fetch-threads: unresolved review threads of one PR, with the trust rules applied, as JSON.
# Keeps only comments from OWNER, MEMBER or COLLABORATOR authors and the bots in policy.trustedReviewBots,
# strips <!-- ... --> from every body, drops comments by the authenticated user, and skips threads left empty.
# Usage: fetch-threads.sh <pr number | url> [--from-file <raw graphql json>]   (the file form is for tests)
# Output: {pr:{number,title,url,headRefName,headRefOid}, threads:[{id,path,line,isOutdated,url,comments:[{author,assoc,body}]}],
#          skipped:{<login>:<count>}, ownDropped:<n>}
set -u
command -v jq >/dev/null 2>&1 || { echo "fetch-threads: jq is required." >&2; exit 2; }
pr=""; from=""
while [ $# -gt 0 ]; do case "$1" in --from-file) from=$2; shift 2;; *) pr=$1; shift;; esac; done
[ -z "$pr" ] && [ -z "$from" ] && { echo "usage: fetch-threads.sh <pr> [--from-file f]" >&2; exit 2; }
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P); . "$ROOT/hooks/lib.sh"
bots='[]'; if SHIPCREW_CONFIG=$(shipcrew_config 2>/dev/null); then bots=$(jq -c '.policy.trustedReviewBots // []' "$SHIPCREW_CONFIG"); fi
if [ -n "$from" ]; then raw=$(cat "$from"); me=${FETCH_THREADS_ME:-}
else
  command -v gh >/dev/null 2>&1 || { echo "fetch-threads: gh is required." >&2; exit 2; }
  me=$(gh api user --jq .login 2>/dev/null) || { echo "fetch-threads: gh is not authenticated. Run: gh auth login" >&2; exit 2; }
  num=${pr##*/}; [[ "$num" =~ ^[0-9]+$ ]] || { echo "fetch-threads: bad PR '$pr'." >&2; exit 2; }
  repo=$(gh repo view --json nameWithOwner -q .nameWithOwner) || exit 2
  raw=$(gh api graphql -F owner="${repo%/*}" -F name="${repo#*/}" -F num="$num" -f query='
    query($owner:String!,$name:String!,$num:Int!){repository(owner:$owner,name:$name){pullRequest(number:$num){
      number title url headRefName headRefOid
      reviewThreads(first:100){pageInfo{hasNextPage} nodes{id isResolved isOutdated path line
        comments(first:50){nodes{url body author{login} authorAssociation}}}}}}}') || { echo "fetch-threads: graphql call failed." >&2; exit 2; }
fi
jq --arg me "$me" --argjson bots "$bots" '
  def norm: ascii_downcase | sub("\\[bot\\]$";"");
  def clean: gsub("<!--[\\s\\S]*?-->";"");
  def trusted: (.authorAssociation|IN("OWNER","MEMBER","COLLABORATOR")) or ((.author.login // "")|norm|IN($bots[]|norm));
  def own: $me != "" and ((.author.login // "")|norm) == ($me|norm);
  (.data.repository.pullRequest) as $p
  | [ $p.reviewThreads.nodes[] | select(.isResolved|not) ] as $threads
  | [ $threads[] | .comments.nodes[] ] as $all
  | { pr: ($p | {number,title,url,headRefName,headRefOid}),
      threads: [ $threads[] | . as $t
        | ($t.comments.nodes | map(select((own|not) and trusted) | {author:(.author.login // "ghost"), assoc:.authorAssociation, url, body:(.body|clean)})) as $cs
        | select(($cs|length) > 0)
        | {id:$t.id, path:$t.path, line:$t.line, isOutdated:$t.isOutdated, url:$cs[0].url, comments:$cs} ],
      skipped: ($all | map(select((own|not) and (trusted|not))) | group_by(.author.login // "ghost") | map({key:(.[0].author.login // "ghost"), value:length}) | from_entries),
      ownDropped: ($all | map(select(own)) | length),
      truncated: ($p.reviewThreads.pageInfo.hasNextPage // false) }' <<<"$raw"
