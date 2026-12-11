#!/usr/bin/env bash
# shipcrew lessons: print only the ACTIVE lessons for a role, compactly (title, rule, when it applies).
# Usage: lessons.sh <role> [<role>...]     Roles: shared, captain, implementer, reviewer, tester, triager, monitor, scout.
# `shared` is always included. Enforced, promoted and retired entries are skipped (hooks enforce them),
# so agents read a few lines instead of whole files. Missing lesson files are ignored.
set -u
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
[ $# -ge 1 ] || { echo "usage: lessons.sh <role> [<role>...]" >&2; exit 2; }
dirs=("$ROOT/lessons")
top=$(git rev-parse --show-toplevel 2>/dev/null) && [ -d "$top/.shipcrew/lessons" ] && dirs=("$top/.shipcrew/lessons" "${dirs[@]}")
roles=(shared "$@")
seen=" "; n=0
for r in "${roles[@]}"; do
  case "$seen" in *" $r "*) continue;; esac; seen="$seen$r "
  for d in "${dirs[@]}"; do
    f="$d/$r.md"; [ -f "$f" ] || continue
    out=$(awk '
      function flush() { if (title != "" && status ~ /^active/) { print title; if (rule != "") print rule; if (when != "") print when; print "" } title = ""; rule = ""; when = ""; status = "" }
      /^### / { flush(); title = $0; next }
      /^- Rule:/ { rule = $0 }
      /^- Applies when:/ { when = $0 }
      /^- Status:/ { s = $0; sub(/^- Status: */, "", s); status = s }
      END { flush() }' "$f")
    [ -n "$out" ] && { printf '## %s\n%s\n' "$r" "$out"; n=$((n+1)); }
    break   # a project-level file replaces the plugin default of the same name
  done
done
[ "$n" -eq 0 ] && echo "No active lessons."
exit 0
