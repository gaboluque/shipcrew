#!/usr/bin/env bash
# shipcrew tier: how deep to review a diff and how risky it is, from the diff itself (not size alone).
# Usage: tier.sh [--delta <sha>] [--base <ref>]      Run from the worktree, everything committed.
# Signals: critical paths (auth, money, migrations, secrets, infra), risky added lines (destructive SQL,
# skipped authorization, unsafe html or exec, raw SQL, new env vars), sensitive-data names, production code
# without tests, tests removed, several apps touched, files that keep getting fixed, plus size.
# A `high` signal forces the `full` tier. Otherwise the score sets a floor: 2 lite, 4 standard, 6 full;
# the tier is the larger of that floor and the size tier (tiny < 40, lite < 200, standard < 600, full above).
# Output (JSON): {tier, reviewerModel, risk, size:{lines,files,tier,limitExceeded}, score, signals:[{name,level,points,evidence}], base}
# `risk` is high with any high signal, medium with any medium signal or a score of 2 or more, else low.
# Config (.shipcrew/config.json, all optional): risk.paths and risk.content (lists of {name, level, pattern}, added to
# the defaults), risk.sensitive (regex that replaces the default sensitive-name list), risk.noDefaults (true drops the
# built-in path and content rules), models.reviewer ({tiny,lite,standard,full: model name} overrides reviewerModel;
# defaults haiku, sonnet, opus, opus), size.exclude, size.maxLines, size.maxFiles.
set -u
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P); . "$ROOT/hooks/lib.sh"
command -v jq >/dev/null 2>&1 || { echo "tier: jq is required." >&2; exit 2; }
delta=""; baseref=""
while [ $# -gt 0 ]; do case "$1" in --delta) delta=${2:-}; shift 2;; --base) baseref=${2:-}; shift 2;; *) echo "usage: tier.sh [--delta sha] [--base ref]" >&2; exit 2;; esac; done
TOP=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "tier: not in a git repo." >&2; exit 2; }
cd "$TOP" || exit 2
SHIPCREW_CONFIG=$(shipcrew_config 2>/dev/null) || SHIPCREW_CONFIG=/dev/null
BASE=$(cfg '.baseBranch' main)
if [ -n "$delta" ]; then base=$(git rev-parse --verify -q "$delta^{commit}") || { echo "tier: unknown commit '$delta'." >&2; exit 2; }
else
  base=$(git merge-base "${baseref:-origin/$BASE}" HEAD 2>/dev/null) || { echo "tier: run 'git fetch origin $BASE' first." >&2; exit 2; }
fi
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT

ex=$(shipcrew_size_exclude)
testre='(^|/)(spec|test|tests|__tests__)/|\.(test|spec)\.|_test\.|_spec\.'
maxl=$(cfg '.size.maxLines' 600); maxf=$(cfg '.size.maxFiles' 20)

# Changed files: size counts everything not excluded; production files are the non-test, non-excluded ones.
git diff --numstat --no-renames "$base" HEAD > "$T/numstat"
# Regexes go through the environment: awk -v would strip the backslashes.
export EX="$ex" TE="$testre"
read -r lines files < <(awk -F'\t' 'BEGIN { ex = ENVIRON["EX"] } $3 !~ ex { if ($1 != "-") l += $1 + $2; f++ } END { print l+0, f+0 }' "$T/numstat")
awk -F'\t' 'BEGIN { ex = ENVIRON["EX"]; te = ENVIRON["TE"] } $3 !~ ex && $3 !~ te {print $3}' "$T/numstat" > "$T/prod"
awk -F'\t' 'BEGIN { te = ENVIRON["TE"] } $3 ~ te {print $3}' "$T/numstat" > "$T/tests"
read -r tadd tdel < <(awk -F'\t' 'BEGIN { te = ENVIRON["TE"] } $3 ~ te && $1 != "-" { a += $1; d += $2 } END { print a+0, d+0 }' "$T/numstat")
read -r pdel < <(awk -F'\t' 'BEGIN { ex = ENVIRON["EX"]; te = ENVIRON["TE"] } $3 !~ ex && $3 !~ te && $2 != "-" { d += $2 } END { print d+0 }' "$T/numstat")

# Added lines of production files, as "<path><TAB><line>".
git diff -U0 --no-color --no-renames "$base" HEAD | awk 'BEGIN { ex = ENVIRON["EX"]; te = ENVIRON["TE"] }
  /^\+\+\+ b\// { f = substr($0, 7); skip = (f ~ ex || f ~ te); next }
  /^\+\+\+ / { skip = 1; next }
  /^\+/ && !skip { printf "%s\t%s\n", f, substr($0, 2) }' > "$T/added"

: > "$T/signals"
sig() { jq -nc --arg n "$1" --arg l "$2" --argjson p "$3" --arg e "$4" '{name:$n,level:$l,points:$p,evidence:$e}' >> "$T/signals"; }
pts() { case "$1" in high) echo 5;; medium) echo 2;; *) echo 1;; esac; }
wb() { printf '(^|[^[:alnum:]_])(%s)([^[:alnum:]_]|$)' "$1"; }

# Rule tables: level|name|regex. Paths match production file names; content matches added production lines.
nodef=$(cfg '.risk.noDefaults' false)
: > "$T/rules.path"; : > "$T/rules.content"
if [ "$nodef" != true ]; then
cat >> "$T/rules.path" <<'RULES'
high|auth|(^|/)(auth|authn|authz|authentication|authorization|permissions?|policies|policy|sessions?|oauth|sso|jwt|devise|pundit|cancan|abilit(y|ies))([/._-]|$)
high|money|(^|/)(payments?|billing|invoices?|stripe|checkout|refunds?|charges?|subscriptions?|ledger|pricing|wallet|payouts?)([/._-]|$)
high|migration|(^|/)(migrations?|migrate)/|(^|/)(schema\.(rb|sql|prisma)|structure\.sql)$|\.sql$
high|secrets|(^|/)(secrets?|credentials?|crypto|encryption|kms)([/._-]|$)|(^|/)\.env
high|infra|(^|/)(\.github/workflows|terraform|infra|k8s|helm)/|(^|/)(Dockerfile|docker-compose[^/]*)$
medium|contract|(openapi|swagger)[^/]*\.(ya?ml|json)$|\.proto$|\.graphql$
medium|routes|(^|/)routes?(/|\.|$)
medium|jobs|(^|/)(jobs?|workers?|webhooks?|cron|queues?)([/._-]|$)
medium|dependencies|(^|/)(package\.json|Gemfile|go\.mod|requirements\.txt|pyproject\.toml|Cargo\.toml)$
medium|config|(^|/)(config|settings|feature[_-]?flags?)/
RULES
{
  echo "high|destructive-data|$(wb 'DROP (TABLE|COLUMN|DATABASE|INDEX)|TRUNCATE|DELETE FROM|remove_column|drop_table|rename_column|change_column|destroy_all|delete_all|update_all')"
  echo "high|authorization-skipped|$(wb 'skip_before_action|skip_authorization|skip_authentication|skip_forgery_protection|verify_authenticity_token|csrf_exempt')"
  echo "medium|unsafe-output-or-exec|$(wb 'eval|instance_eval|html_safe|dangerouslySetInnerHTML|innerHTML|execSync|child_process|Open3|constantize')"
  echo "medium|raw-sql|$(wb 'find_by_sql|exec_query|executeRaw|queryRaw|\.execute\(|\.query\(')"
  echo "medium|env-or-flag|(ENV\[|process\.env\.|feature_flag|FeatureFlag|flipper)"
} >> "$T/rules.content"
fi
jq -r '(.risk.paths // [])[] | "\(.level // "medium")|\(.name)|\(.pattern)"' "$SHIPCREW_CONFIG" 2>/dev/null >> "$T/rules.path"
jq -r '(.risk.content // [])[] | "\(.level // "medium")|\(.name)|\(.pattern)"' "$SHIPCREW_CONFIG" 2>/dev/null >> "$T/rules.content"

while IFS='|' read -r level name re; do
  [ -n "$re" ] || continue
  hit=$(grep -iE -- "$re" "$T/prod" 2>/dev/null | head -3 | paste -sd, -)
  [ -n "$hit" ] && sig "path:$name" "$level" "$(pts "$level")" "$hit"
done < "$T/rules.path"
while IFS='|' read -r level name re; do
  [ -n "$re" ] || continue
  hit=$(grep -iE -- "$re" "$T/added" 2>/dev/null | cut -f1 | sort -u | head -3 | paste -sd, -)
  [ -n "$hit" ] && sig "code:$name" "$level" "$(pts "$level")" "$hit"
done < "$T/rules.content"

sens=$(cfg '.risk.sensitive' "$(wb 'ssn|social_security|date_of_birth|dob|passport_number|card_number|cvv|iban|private_key')")
hit=$( { grep -iE -- "$sens" "$T/added" | cut -f1; grep -iE -- "$sens" "$T/prod"; } 2>/dev/null | sort -u | head -3 | paste -sd, -)
[ -n "$hit" ] && sig "sensitive-data" high 5 "$hit"

# Shape of the change.
nprod=$(wc -l < "$T/prod" | tr -d ' '); ntest=$(wc -l < "$T/tests" | tr -d ' ')
[ "$nprod" -gt 0 ] && [ "$ntest" = 0 ] && sig "no-tests" medium 2 "$nprod production files, no test file changed"
[ "$tdel" -gt 20 ] && [ "$tdel" -gt "$tadd" ] && sig "tests-removed" medium 2 "tests: +$tadd -$tdel"
[ "$pdel" -gt 200 ] && sig "large-removal" low 1 "$pdel production lines deleted"
napps=0; appnames=""
while IFS= read -r app; do
  p=$(jq -r .path <<<"$app"); n=$(jq -r .name <<<"$app")
  if [ "$p" = . ] || grep -q "^$p/" "$T/prod"; then napps=$((napps+1)); appnames="$appnames$n,"; fi
done < <(jq -c '.apps // [] | .[]' "$SHIPCREW_CONFIG" 2>/dev/null)
[ "$napps" -ge 3 ] && sig "apps-touched" medium 2 "${appnames%,}"
[ "$napps" = 2 ] && sig "apps-touched" low 1 "${appnames%,}"
# Files that keep getting fixed (history before the base), at most 25 files checked.
churn=""; nch=0
while IFS= read -r f; do
  c=$(git log --since=180.days -i -E --grep='^(fix|hotfix|revert)' --format=%h "$base" -- "$f" 2>/dev/null | wc -l | tr -d ' ')
  [ "$c" -ge 4 ] && { churn="$churn$f ($c fixes),"; nch=$((nch+1)); }
done < <(head -25 "$T/prod")
[ "$nch" -gt 0 ] && { cp=1; [ "$nch" -ge 2 ] && cp=2; sig "fix-churn" low "$cp" "${churn%,}"; }

# Size tier and the final answer.
st=tiny; [ "$lines" -ge 40 ] && st=lite; [ "$lines" -ge 200 ] && st=standard; [ "$lines" -ge 600 ] && st=full
mt=$(jq -c '.models.reviewer // {}' "$SHIPCREW_CONFIG" 2>/dev/null); [ -n "$mt" ] || mt='{}'
jq -s --argjson mt "$mt" --arg st "$st" --argjson lines "$lines" --argjson files "$files" --argjson maxl "$maxl" --argjson maxf "$maxf" --arg base "$base" '
  def rank: {tiny:0,lite:1,standard:2,full:3}[.];
  def name: ["tiny","lite","standard","full"][.];
  (map(.points) | add // 0) as $score
  | (any(.[]; .level == "high")) as $high
  | (if $score >= 6 then "full" elif $score >= 4 then "standard" elif $score >= 2 then "lite" else "tiny" end) as $floor
  | ([ ($st|rank), ($floor|rank), (if $high then 3 else 0 end) ] | max | name) as $tier
  | ({tiny:"haiku",lite:"sonnet",standard:"opus",full:"opus"} + $mt)[$tier] as $model
  | { tier: $tier,
      reviewerModel: $model,
      risk: (if $high then "high" elif (any(.[]; .level == "medium") or $score >= 2) then "medium" else "low" end),
      size: { lines: $lines, files: $files, tier: $st, limitExceeded: ($lines > $maxl or $files > $maxf) },
      score: $score,
      signals: (sort_by(-.points)),
      base: $base }' "$T/signals"
