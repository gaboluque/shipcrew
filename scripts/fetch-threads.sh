#!/usr/bin/env bash
# shipcrew fetch-threads: unresolved review threads of one PR, with the trust rules applied, as JSON.
# Keeps only comments from OWNER, MEMBER or COLLABORATOR authors and the bots in policy.trustedReviewBots,
# strips <!-- ... --> from every body, drops comments by the authenticated user, and skips threads left empty.
# Threads whose code has already changed are moved out of `threads` into `likelyFixed`, so nobody spends a
# verification on them: GitHub marks the thread outdated, or the lines the comment pointed at were changed by a
# later commit (checked with git when both commits are in the local repo). `--all` keeps them in `threads`, each
# tagged with `likelyFixed: <reason>`. The reason is evidence, not proof; the triage report lists them so the user can overrule.
# Usage: fetch-threads.sh <pr number | url> [--all] [--from-file <raw graphql json>]   (the file form is for tests)
# Output: {pr:{number,title,url,headRefName,headRefOid}, threads:[{id,path,line,isOutdated,url,comments:[{author,assoc,body}]}],
#          likelyFixed:[{id,path,line,url,author,reason,ask}], skipped:{<login>:<count>}, ownDropped:<n>, truncated}
set -u
command -v jq >/dev/null 2>&1 || { echo "fetch-threads: jq is required." >&2; exit 2; }
pr=""; from=""; keepall=false
while [ $# -gt 0 ]; do case "$1" in --from-file) from=$2; shift 2;; --all) keepall=true; shift;; *) pr=$1; shift;; esac; done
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
        comments(first:50){nodes{url body author{login} authorAssociation originalLine originalCommit{oid}}}}}}}}') || { echo "fetch-threads: graphql call failed." >&2; exit 2; }
fi
res=$(jq --arg me "$me" --argjson bots "$bots" '
  def norm: ascii_downcase | sub("\\[bot\\]$";"");
  def clean: gsub("<!--[\\s\\S]*?-->";"");
  def trusted: (.authorAssociation|IN("OWNER","MEMBER","COLLABORATOR")) or ((.author.login // "")|norm|IN($bots[]|norm));
  def own: $me != "" and ((.author.login // "")|norm) == ($me|norm);
  (.data.repository.pullRequest) as $p
  | [ $p.reviewThreads.nodes[] | select(.isResolved|not) ] as $threads
  | [ $threads[] | .comments.nodes[] ] as $all
  | { pr: ($p | {number,title,url,headRefName,headRefOid}),
      threads: [ $threads[] | . as $t
        | ($t.comments.nodes | map(select((own|not) and trusted) | {author:(.author.login // "ghost"), assoc:.authorAssociation, url, body:(.body|clean), oc:(.originalCommit.oid // null), ol:(.originalLine // null)})) as $cs
        | select(($cs|length) > 0)
        | {id:$t.id, path:$t.path, line:$t.line, isOutdated:$t.isOutdated, url:$cs[0].url, oc:$cs[0].oc, ol:($cs[0].ol // $t.line), comments:$cs} ],
      skipped: ($all | map(select((own|not) and (trusted|not))) | group_by(.author.login // "ghost") | map({key:(.[0].author.login // "ghost"), value:length}) | from_entries),
      ownDropped: ($all | map(select(own)) | length),
      truncated: ($p.reviewThreads.pageInfo.hasNextPage // false) }' <<<"$raw") || exit 2

# Which threads already look fixed, and why.
head=$(jq -r '.pr.headRefOid // ""' <<<"$res"); map='{}'
while IFS= read -r t; do
  id=$(jq -r .id <<<"$t"); reason=""
  if [ "$(jq -r .isOutdated <<<"$t")" = true ]; then reason="GitHub marks it outdated: the code it pointed at changed"
  else
    oc=$(jq -r '.oc // ""' <<<"$t"); ol=$(jq -r '.ol // ""' <<<"$t"); path=$(jq -r '.path // ""' <<<"$t")
    if [ -n "$oc" ] && [ -n "$ol" ] && [ -n "$path" ] && [ -n "$head" ] \
       && git cat-file -e "$oc^{commit}" 2>/dev/null && git cat-file -e "$head^{commit}" 2>/dev/null \
       && git cat-file -e "$oc:$path" 2>/dev/null && git cat-file -e "$head:$path" 2>/dev/null; then
      hit=$(git diff -U0 --no-color "$oc" "$head" -- "$path" | awk -v ol="$ol" '
        /^@@ / { split($2, o, ","); a = substr(o[1], 2) + 0; b = (o[2] == "" ? 1 : o[2] + 0); if (b > 0 && ol >= a && ol < a + b) { print "y"; exit } }')
      [ "$hit" = y ] && reason="the lines it pointed at were changed after the comment (${oc:0:7}..${head:0:7})"
    fi
  fi
  [ -n "$reason" ] && map=$(jq -c --arg id "$id" --arg r "$reason" '. + {($id): $r}' <<<"$map")
done < <(jq -c '.threads[] | {id,isOutdated,oc,ol,path}' <<<"$res")

jq --argjson m "$map" --argjson all $keepall '
  def tidy: del(.oc, .ol, (.comments[]? | .oc, .ol));
  . as $r
  | .likelyFixed = (if $all then [] else [ $r.threads[] | select($m[.id]) | {id, path, line, url, author: .comments[0].author, reason: $m[.id], ask: (.comments[0].body | gsub("\\s+"; " ") | .[0:160])} ] end)
  | .threads = [ $r.threads[] | (if $m[.id] then .likelyFixed = $m[.id] else . end) | select($all or ($m[.id] | not)) | tidy ]' <<<"$res"
