#!/usr/bin/env bash
# shipcrew red proof: shows new or changed tests fail WITHOUT the change. Checks out the base commit in a
# throwaway detached worktree, copies only the given test files in, runs each one, and reports yes/no.
# Usage: redproof.sh --task <name> --base <sha> --app <path> --run '<cmd with {files}>' [--plan <dir>] [--link <path>]... <test file>...
#   test files are relative to the app path; --link symlinks a path (e.g. node_modules) from the app into the scratch copy.
#   --plan defaults to .shipcrew/plans/<change>; writes <plan>/reports/<task>-red.txt and <task>-red.summary.
# Per file: "yes" (fails; looks like an assertion), "suspect" (fails, but looks like a load or setup error), "no" (passes: not proof).
# Exit 0 when every file is "yes", else 1. Run from the worktree with the change committed or in place.
set -u
task=""; base=""; app="."; run=""; plan=""; links=(); files=()
while [ $# -gt 0 ]; do
  case "$1" in
    --task) task=$2; shift 2;; --base) base=$2; shift 2;; --app) app=$2; shift 2;;
    --run) run=$2; shift 2;; --plan) plan=$2; shift 2;; --link) links+=("$2"); shift 2;;
    -*) echo "redproof: unknown option $1" >&2; exit 2;; *) files+=("$1"); shift;;
  esac
done
[ -z "$task" ] || [ -z "$base" ] || [ -z "$run" ] || [ ${#files[@]} -eq 0 ] && { echo "redproof: need --task, --base, --run and test files." >&2; exit 2; }
WT=$(git rev-parse --show-toplevel) || exit 2
git rev-parse --verify -q "$base^{commit}" >/dev/null || { echo "redproof: base '$base' not found." >&2; exit 2; }
[ -z "$plan" ] && { echo "redproof: pass --plan <dir> (the run's PLAN folder)." >&2; exit 2; }
mkdir -p "$plan/reports"
scratch=$(mktemp -d); trap 'git -C "$WT" worktree remove --force "$scratch/base" >/dev/null 2>&1; rm -rf "$scratch"' EXIT
git -C "$WT" worktree add -q --detach "$scratch/base" "$base" || exit 2
for f in "${files[@]}"; do
  [ -f "$WT/$app/$f" ] || { echo "redproof: $app/$f not found in the worktree." >&2; exit 2; }
  mkdir -p "$(dirname "$scratch/base/$app/$f")"; cp "$WT/$app/$f" "$scratch/base/$app/$f"
done
for l in "${links[@]+"${links[@]}"}"; do ln -sfn "$WT/$app/$l" "$scratch/base/$app/$l"; done
out="$plan/reports/$task-red.txt"; sum="$plan/reports/$task-red.summary"; : > "$out"; : > "$sum"; bad=0
for f in "${files[@]}"; do
  cmd="${run//\{files\}/$(printf '%q' "$f")}"
  log=$(cd "$scratch/base/$app" && bash -c "$cmd" 2>&1); rc=$?
  if [ $rc = 0 ]; then verdict=no; bad=1
  elif grep -qiE 'cannot find module|LoadError|SyntaxError|NameError|uninitialized constant|ModuleNotFound|ImportError|command not found|No such file or directory|ECONNREFUSED' <<<"$log"; then verdict=suspect; bad=1
  else verdict=yes; fi
  printf '%s\t%s\n' "$f" "$verdict" >> "$sum"
  { echo "== $f: fails without the change: $verdict (exit $rc)"; tail -n "${RED_TAIL:-25}" <<<"$log"; echo; } >> "$out"
  echo "$verdict  $f"
done
echo "red proof: $(grep -c 'yes$' "$sum") of ${#files[@]} fail without the change. Output: $out"
exit $bad
