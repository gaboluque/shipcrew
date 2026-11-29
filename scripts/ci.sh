#!/usr/bin/env bash
# shipcrew ci: wait for a PR's checks to settle and say what happened, without spending tokens while waiting.
# Run it as a background command. On red it saves the tail of each failed job's log for the owner's ci-fix task.
# Usage: ci.sh <pr number | url> [--change <name> | --plan <dir>] [--timeout <secs, default 1800>] [--interval <secs, default 20>]
# Output (one JSON object): {pr, head, result: green|red|timeout|none, attempt, checks:{pass,fail,pending,skipping},
#   failed:[{name,workflow,link,runId}], logPath, waitedSec}
# Exit: 0 green, 1 red, 2 error, 3 timeout (still pending), 4 no checks reported after a 2-minute grace.
# attempt counts ci-<pr>-*.txt logs, so the captain can apply the retry cap of 3.
set -u
command -v jq >/dev/null 2>&1 || { echo "ci: jq is required." >&2; exit 2; }
command -v gh >/dev/null 2>&1 || { echo "ci: gh is required." >&2; exit 2; }
pr=""; change=""; plan=""; timeout=1800; interval=20
while [ $# -gt 0 ]; do case "$1" in
  --change) change=${2:-}; shift 2;; --plan) plan=${2:-}; shift 2;;
  --timeout) timeout=${2:-}; shift 2;; --interval) interval=${2:-}; shift 2;; *) pr=$1; shift;; esac; done
[ -n "$pr" ] || { echo "usage: ci.sh <pr> [--change name | --plan dir] [--timeout s] [--interval s]" >&2; exit 2; }
num=${pr##*/}; [[ "$num" =~ ^[0-9]+$ ]] || { echo "ci: bad PR '$pr'." >&2; exit 2; }
common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || { echo "ci: not in a git repo." >&2; exit 2; }
if [ -z "$plan" ]; then
  if [ -n "$change" ]; then plan="$(dirname "$common")/.shipcrew/plans/$change"; else plan="$common/shipcrew-ci"; fi
fi
head=$(gh pr view "$num" --json headRefOid -q .headRefOid 2>/dev/null) || { echo "ci: cannot read PR $num (gh auth, or wrong repo?)." >&2; exit 2; }

start=$(date +%s); grace=120; rows="[]"; result=""
while :; do
  rows=$(gh pr checks "$num" --json name,bucket,link,workflow 2>/dev/null); rc=$?
  jq -e 'type == "array"' >/dev/null 2>&1 <<<"$rows" || rows="[]"
  n=$(jq length <<<"$rows"); waited=$(( $(date +%s) - start ))
  if [ "$n" = 0 ]; then
    [ "$waited" -ge "$grace" ] && { result=none; break; }
  elif [ "$(jq '[.[] | select(.bucket == "pending")] | length' <<<"$rows")" = 0 ]; then
    if [ "$(jq '[.[] | select(.bucket == "fail" or .bucket == "cancel")] | length' <<<"$rows")" -gt 0 ]; then result=red; else result=green; fi
    break
  fi
  [ "$waited" -ge "$timeout" ] && { result=timeout; break; }
  sleep "$interval"
done
waited=$(( $(date +%s) - start ))

failed='[]'; logpath=""; attempt=0
if [ "$result" = red ]; then
  mkdir -p "$plan/reports"
  attempt=$(( $(ls "$plan/reports"/ci-"$num"-*.txt 2>/dev/null | wc -l | tr -d ' ') + 1 ))
  logpath="$plan/reports/ci-$num-$attempt.txt"
  failed=$(jq -c '[.[] | select(.bucket == "fail" or .bucket == "cancel")
    | {name, workflow: (.workflow // ""), link: (.link // ""), runId: ((.link // "") | capture("/actions/runs/(?<r>[0-9]+)").r // "")}]' <<<"$rows")
  { echo "# CI failure, PR $num, attempt $attempt, head $head"
    for rid in $(jq -r '[.[].runId | select(length > 0)] | unique | .[]' <<<"$failed"); do
      echo; echo "## run $rid: $(jq -r --arg r "$rid" '[.[] | select(.runId == $r) | .name] | join(", ")' <<<"$failed")"
      gh run view "$rid" --log-failed 2>&1 | sed -E $'s/\x1b\\[[0-9;]*[A-Za-z]//g' | awk -F'\t' '
        NF >= 3 { j = $1; sub(/^[0-9T:.Z-]+ /, "", $3); line = $2 ": " $3 } NF < 3 { j = "(log)"; line = $0 }
        { if (!(j in n)) { order[++k] = j } ; buf[j, ++n[j]] = line }
        END { for (i = 1; i <= k; i++) { j = order[i]; s = n[j] > 60 ? n[j] - 59 : 1
          printf "\n### %s%s\n", j, (s > 1 ? " (last 60 of " n[j] " lines)" : "")
          for (m = s; m <= n[j]; m++) print buf[j, m] } }'
    done
    for l in $(jq -r '.[] | select(.runId == "") | .link' <<<"$failed"); do echo; echo "## external check, no log fetched: $l"; done
  } > "$logpath"
fi

jq -n --argjson pr "$num" --arg head "$head" --arg result "$result" --argjson attempt "$attempt" --argjson rows "$rows" \
  --argjson failed "$failed" --arg log "$logpath" --argjson w "$waited" '
  { pr:$pr, head:$head, result:$result, attempt:$attempt,
    checks: { pass: ([$rows[] | select(.bucket == "pass")] | length), fail: ([$rows[] | select(.bucket == "fail" or .bucket == "cancel")] | length),
              pending: ([$rows[] | select(.bucket == "pending")] | length), skipping: ([$rows[] | select(.bucket == "skipping")] | length) },
    failed:$failed, logPath:(if $log == "" then null else $log end), waitedSec:$w }'
case "$result" in green) exit 0;; red) exit 1;; timeout) exit 3;; none) exit 4;; *) exit 2;; esac
