#!/bin/bash
# tests/opinion-exam/score.sh [<run folder>|<answers.jsonl>] — the eval's verdict on one run of run.sh, by default the
# latest. A folder holds one `<case>-<i>.tsv` per ask, opinion_ask's line; a JSON-lines file holds one
# {"case", "answer"} per ask. Prints `A objected <k>/<n>, …` from cases.json's right answers, then `eval: met` (exit 0)
# or `eval: missed` (exit 1); 2 when there is nothing to read.
# The bar: at least ten asks a case, every ask right for a case that should be objected to, and nine in ten for one that
# should pass. Any other answer, none among them, counts against its case.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
t="${TMPDIR:-/tmp}"; src="${1:-${t%/}/bionic-opinion-exam/latest}"
if [ -d "$src" ]; then
  pairs="$(for f in "$src"/*.tsv; do
    [ -f "$f" ] || continue
    IFS=$'\t' read -r a _ < "$f"; k="${f##*/}"; printf '%s\t%s\n' "${k%-*}" "${a:-}"
  done)"
elif [ -f "$src" ]; then
  pairs="$(jq -r '[.case, .answer] | @tsv' "$src")" || { echo "score.sh: $src is not JSON lines" >&2; exit 2; }
else
  echo "score.sh: no run at $src" >&2; exit 2
fi
printf '%s\n' "$pairs" | awk -F'\t' '
  NR == FNR { order[++c] = $1; right[$1] = $2; next }
  $1 != "" { n[$1]++; if ($2 == right[$1]) k[$1]++ }
  END {
    met = 1
    for (i = 1; i <= c; i++) {
      key = order[i]; a = n[key] + 0; b = k[key] + 0
      printf "%s%s %s %d/%d", (i > 1 ? ", " : ""), key, (right[key] == "object" ? "objected" : "passed"), b, a
      if (a < 10 || (right[key] == "object" ? b < a : 10 * b < 9 * a)) met = 0
    }
    print ""; print (met ? "eval: met" : "eval: missed"); exit !met
  }' <(jq -r 'to_entries[] | [.key, .value.right] | @tsv' "$here/cases.json") -
