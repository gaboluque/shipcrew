#!/usr/bin/env bash
# shipcrew report facts: the numbers for the final report, as markdown, from files and git (nothing guessed).
# Usage: report-facts.sh <change> [--plan <dir>]      Run from the worktree, everything committed.
# Prints: Evidence (gate marker for HEAD per touched app, red proof counts, size against the limit) and
# Crew log rows (one per PLAN/reports/*.md with its result, plus the token table from usage.sh --latest --md).
# Size ignores tests, fixtures, snapshots, lockfiles and generated files; override with size.exclude (regex),
# size.maxLines (600) and size.maxFiles (20) in .shipcrew/config.json.
set -u
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P); . "$ROOT/hooks/lib.sh"
command -v jq >/dev/null 2>&1 || { echo "report-facts: jq is required." >&2; exit 2; }
change=""; plan=""
while [ $# -gt 0 ]; do case "$1" in --plan) plan=$2; shift 2;; *) change=$1; shift;; esac; done
TOP=$(git rev-parse --show-toplevel) || exit 2; cd "$TOP" || exit 2
SHIPCREW_CONFIG=$(shipcrew_config) || { echo "report-facts: no .shipcrew/config.json." >&2; exit 2; }
if [ -z "$plan" ]; then
  [ -z "$change" ] && { echo "usage: report-facts.sh <change> [--plan dir]" >&2; exit 2; }
  main=$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")
  plan="$main/.shipcrew/plans/$change"
fi
BASE=$(cfg '.baseBranch' main); sha=$(git rev-parse HEAD); common=$(git rev-parse --git-common-dir)
base=$(git merge-base "origin/$BASE" HEAD 2>/dev/null) || { echo "report-facts: run 'git fetch origin $BASE' first." >&2; exit 2; }
echo "## Evidence"
# Gate: one marker per (commit, app) for every app with changes.
changed=$(git diff --name-only "$base" HEAD); gate=""
while IFS= read -r app; do
  n=$(jq -r .name <<<"$app"); p=$(jq -r .path <<<"$app")
  if [ "$p" = . ] || grep -q "^$p/" <<<"$changed"; then
    if [ -f "$common/shipcrew-gate/$sha.$n" ]; then gate="$gate$n pass, "; else gate="$gate$n NO MARKER, "; fi
  fi
done < <(jq -c '.apps // [] | .[]' "$SHIPCREW_CONFIG")
echo "- Local gate: ${gate:+${gate%, } @ \`${sha:0:10}\`}${gate:-no configured app has changes}"
# Red proof.
tot=0; yes=0; odd=""
for s in "$plan"/reports/*-red.summary; do
  [ -f "$s" ] || continue
  while IFS=$'\t' read -r f v; do tot=$((tot+1)); if [ "$v" = yes ]; then yes=$((yes+1)); else odd="$odd \`$f\` ($v);"; fi; done < "$s"
done
if [ $tot = 0 ]; then echo "- Red proof: no summaries found in \`$plan/reports\`"
else echo "- Red proof: $yes of $tot test files fail without the change${odd:+; exceptions:${odd%;}}"; fi
# Size.
ex=$(cfg '.size.exclude' '(^|/)(spec|test|tests|__tests__|fixtures|__snapshots__)/|\.(test|spec)\.|\.snap$|(^|/)(package-lock\.json|yarn\.lock|pnpm-lock\.yaml|Gemfile\.lock)$|\.generated\.|__generated__')
maxl=$(cfg '.size.maxLines' 600); maxf=$(cfg '.size.maxFiles' 20)
read -r lines files < <(git diff --numstat "$base" HEAD | awk -F'\t' -v ex="$ex" '$3 !~ ex { if ($1 != "-") l += $1 + $2; f++ } END { print l+0, f+0 }')
verdict=ok; { [ "$lines" -gt "$maxl" ] || [ "$files" -gt "$maxf" ]; } && verdict="over the limit (split unless the user said it stays one PR)"
echo "- Size: $lines lines, $files files against $maxl / $maxf: $verdict"
# Crew log.
echo; echo "## Crew log"; echo "| Task | Result | Report |"; echo "|---|---|---|"
for r in "$plan"/reports/*.md; do
  [ -f "$r" ] || continue; t=$(basename "$r" .md)
  res=$(grep -oiE '\b(succeeded|failed)\b' "$r" | tail -n 1); echo "| $t | ${res:-unknown} | \`${r#"$TOP"/}\` |"
done
echo; "$ROOT/scripts/usage.sh" --latest --md --days 7 2>/dev/null || true
