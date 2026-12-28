#!/bin/bash
# tests/opinion-exam/figure.sh <plan> <run.log> — a figure, not a gate: asks the second opinion once for each text ruling the
# log holds (an ev=ruling line with text= and no cause=, files= or suites=), the text as what was decided and its cause
# and place as not recorded, since those calls predate them. Prints `wave <n>: <asked> calls asked, <m> objected, <k>
# no answer`; exit 2 when the log cannot be read. Asks the live model through run.sh, so it spends from <plan>'s live-spend:
# and its cost is in RECORD.md; run.sh's own exit when it stops.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
plan="${1:-}"; log="${2:-}"
[ -r "$log" ] || { echo "usage: figure.sh <plan> <run.log>" >&2; exit 2; }
w="$(basename "$(dirname "$log")")"
case "$w" in wave-[0-9]*) w="${w#wave-}"; w="wave ${w%%-*}" ;; esac
t="${TMPDIR:-/tmp}"; root="${t%/}/bionic-opinion-exam/figure"
mkdir -p "$root" || exit 2
cases="$root/cases-$$.json"
awk '/\|ev=ruling\|/ && /\|text=/ && !/\|(cause|files|suites)=/ {
  s = $0; sub(/^.*\|text=/, "", s); sub(/\|at=[^|]*$/, "", s); print s }' "$log" \
  | jq -Rn '[inputs] | to_entries | map({key: "call\(.key + 1)",
      value: {ask: "call", cause: "not recorded", decided: .value, belongs: "not recorded"}}) | from_entries' > "$cases" || exit 2
asked="$(jq 'length' "$cases")"
m=0; k=0
if [ "$asked" -gt 0 ]; then
  OPINION_EXAM_ROOT="$root" bash "$here/run.sh" "$plan" 1 "$cases" > /dev/null || exit $?
  for f in "$root/latest"/*.tsv; do
    IFS=$'\t' read -r a _ < "$f"
    case "$a" in object) m=$((m + 1)) ;; pass) ;; *) k=$((k + 1)) ;; esac
  done
fi
rm -f "$cases"
echo "$w: $asked calls asked, $m objected, $k no answer"
