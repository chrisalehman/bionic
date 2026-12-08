#!/bin/bash
# tests/opinion-exam/run.sh <n> [<cases.json>] — asks opinion_ask, from this tree's library, n times for each case,
# four asks at a time. Each answer line is saved as <case>-<i>.tsv in a new folder under
# ${OPINION_EXAM_ROOT:-$TMPDIR/bionic-opinion-exam}, and `latest` there is pointed at it. Asks the live model: no suite
# runs this file.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
n="${1:-}"; cases="${2:-$here/cases.json}"
case "$n" in '' | *[!0-9]* | 0) echo "usage: run.sh <n> [<cases.json>]" >&2; exit 2 ;; esac
t="${TMPDIR:-/tmp}"; root="${OPINION_EXAM_ROOT:-${t%/}/bionic-opinion-exam}"
dir="$root/$(date +%s)"
mkdir -p "$root" && { mkdir "$dir" 2>/dev/null || { dir="$dir-$$" && mkdir "$dir"; }; } \
  || { echo "run.sh: cannot make a folder under $root" >&2; exit 2; }
export OPINION_LIB="$here/../../payload/scripts/lib/opinion.sh" OPINION_CASES="$cases" OPINION_DIR="$dir"
# ask_one <case> <i>: one ask, its line kept whatever it answered, so one ask's none never stops the run.
ask_one() {
  . "$OPINION_LIB" || return 0
  fact() { jq -r --arg k "$1" --arg f "$2" '.[$k][$f]' "$OPINION_CASES"; }
  opinion_ask "$(fact "$1" cause)" "$(fact "$1" decided)" "$(fact "$1" belongs)" > "$OPINION_DIR/$1-$2.tsv"
  return 0
}
export -f ask_one
jq -r 'keys_unsorted[]' "$cases" | while read -r c; do seq 1 "$n" | sed "s/^/$c /"; done \
  | xargs -P 4 -n 2 bash -c 'ask_one "$@"' _
ln -sfn "$dir" "$root/latest"
echo "run.sh: $(ls "$dir" | wc -l | tr -d ' ') asks in $dir"
