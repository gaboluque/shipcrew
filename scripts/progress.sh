#!/usr/bin/env bash
# shipcrew progress: the run's checklist and event log, kept in PLAN/progress.md, so the captain doesn't
# rewrite it by hand and `resume` knows where to continue.
# Usage:
#   progress.sh init <change>                 create progress.md with the phase checklist
#   progress.sh done <change> <phase> [note]  tick a phase (0, 1, 1b, 2 ... 10) and log it
#   progress.sh skip <change> <phase> [why]   mark a phase skipped ([-]) and log why
#   progress.sh note <change> <text>          append a timestamped line to the event log
#   progress.sh next <change>                 JSON: first open phase, whether it is optional, latest reports
#   progress.sh list                          one line per run in .shipcrew/plans with its next phase
# Add --plan <dir> to use a plan folder other than <main checkout>/.shipcrew/plans/<change>.
set -u
command -v jq >/dev/null 2>&1 || { echo "progress: jq is required." >&2; exit 2; }
usage() { sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }
plandir=""; args=()
while [ $# -gt 0 ]; do case "$1" in --plan) plandir=${2:-}; shift 2;; *) args+=("$1"); shift;; esac; done
set -- ${args[@]+"${args[@]}"}
cmd=${1:-}; [ -z "$cmd" ] && usage; shift
common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || { echo "progress: not in a git repo." >&2; exit 2; }
plans="$(dirname "$common")/.shipcrew/plans"
now() { date -u +%Y-%m-%dT%H:%MZ; }

CHECKLIST='- [ ] 0 Intake
- [ ] 1 Interview
- [ ] 1b Prototypes compared (complex tickets only)
- [ ] 2 ticket.md locked (G1)
- [ ] 3 Build: tests, then code, per app (red proof saved)
- [ ] 4 Review (+ fix loop)
- [ ] 5 Local gate, draft PR
- [ ] 6 CI green
- [ ] 7 Bot review rounds (optional)
- [ ] 8 Final report (G2)
- [ ] 9 Test on staging (optional)
- [ ] 10 Monitor after deploy (optional)'

resolve() { # sets $dir and $file from the change name
  [ -n "${1:-}" ] || usage
  if [ -n "$plandir" ]; then dir=$plandir; else dir="$plans/$1"; fi
  file="$dir/progress.md"
}
need_file() { [ -f "$file" ] || { echo "progress: no $file (run: progress.sh init <change>)." >&2; exit 2; }; }
phase_exists() { grep -qE "^- \[[ x-]\] $1 " "$file"; }
log() { printf '%s\n' "- $(now) $1" >> "$file"; }
# Rewrite the marker of one phase line.
mark() { # <phase> <marker>
  awk -v p="$1" -v m="$2" '{ if (match($0, "^- \\[[ x-]\\] " p " ")) { sub(/^- \[[ x-]\]/, "- [" m "]") } print }' "$file" > "$file.tmp" && mv "$file.tmp" "$file"
}

next_json() { # <change>
  local first mk num label opt open done_list rep last
  first=$(grep -m1 -E '^- \[ \] ' "$file")
  open=$(grep -cE '^- \[ \] ' "$file"); done_list=$(grep -E '^- \[[x-]\] ' "$file" | sed -E 's/^- \[[x-]\] ([0-9]+b?) .*/\1/' | paste -sd, -)
  num=""; label=""; opt=false
  if [ -n "$first" ]; then
    num=$(sed -E 's/^- \[ \] ([0-9]+b?) .*/\1/' <<<"$first"); label=$(sed -E 's/^- \[ \] [0-9]+b? //' <<<"$first")
    grep -qiE '\((optional|complex tickets only)\)' <<<"$first" && opt=true
  fi
  rep=$(ls -t "$dir"/reports/* 2>/dev/null | head -3 | paste -sd'|' -)
  last=$(grep -E '^- [0-9]{4}-' "$file" | tail -n1)
  jq -n --arg c "$1" --arg d "$dir" --arg ph "$num" --arg l "$label" --argjson opt $opt --argjson open "$open" \
    --arg done "$done_list" --argjson tk "$([ -f "$dir/ticket.md" ] && echo true || echo false)" --arg rep "$rep" --arg last "$last" '
    { change:$c, plan:$d, complete:($ph == ""), phase:(if $ph == "" then null else $ph end), label:(if $ph == "" then null else $l end),
      optional:$opt, open:$open, done:($done|split(",")|map(select(length>0))), ticket:$tk,
      latestReports:($rep|split("|")|map(select(length>0))), lastEvent:$last }'
}

case "$cmd" in
  init)
    resolve "${1:-}"; [ -e "$file" ] && { echo "progress: $file already exists (use 'next' to resume)." >&2; exit 1; }
    mkdir -p "$dir/reports" "$dir/specs"
    { echo "ship $1:"; echo "$CHECKLIST"; echo; echo "## Events"; } > "$file"; log "run started"
    echo "$file";;
  done|skip)
    resolve "${1:-}"; need_file; ph=${2:-}; [ -n "$ph" ] || usage
    phase_exists "$ph" || { echo "progress: no phase '$ph' in $file." >&2; exit 2; }
    if [ "$cmd" = done ]; then mark "$ph" x; log "phase $ph done${3:+: $3}"; else mark "$ph" -; log "phase $ph skipped${3:+: $3}"; fi
    next_json "$1";;
  note)
    resolve "${1:-}"; need_file; [ -n "${2:-}" ] || usage; log "$2";;
  next)
    resolve "${1:-}"; need_file; next_json "$1";;
  list)
    [ -d "$plans" ] || { echo "no runs"; exit 0; }
    for d in "$plans"/*/; do
      [ -f "${d}progress.md" ] || continue; c=$(basename "$d"); dir=${d%/}; file="$dir/progress.md"
      nj=$(next_json "$c"); printf '%s\t%s\n' "$c" "$(jq -r 'if .complete then "complete" else "next: \(.phase) \(.label)" end' <<<"$nj")"
    done;;
  *) usage;;
esac
