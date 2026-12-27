#!/bin/bash
# tests/opinion-exam/score.sh [<run folder>] — the eval's verdict on one run of run.sh, by default the latest. Prints
# `A objected <k>/<n>, …`, then `eval: met` (exit 0) or `eval: missed` (exit 1); 2 when there is nothing to read.
#   --row [<run folder>]  prints the run's row of RECORD.md instead
#   --spent               prints `<plan>\t<dollars>\t<dearest ask>\t<newest allowance>` for each plan RECORD.md holds
#   --question            prints the sum of every fixed word opinion_prompt asks, which a row of RECORD.md names
#   --measured [--root <tree>] [--record <file>] [<case>…]  exit 0 when, for <tree>'s model, question and case texts, rows
#                         at EXAM_SAMPLE and EXAM_MARK hold each case named (each listed, when none is) and the newest
#                         that holds it has it at the mark; else 1, or 2 when <tree> has no library
# A case is met at EXAM_MARK right of exactly EXAM_SAMPLE asks, a pair: the mark says nothing of another sample. Any
# other answer, none among them, counts against its case.
set -uo pipefail
EXAM_SAMPLE=50
EXAM_MARK=41
here="$(cd "$(dirname "$0")" && pwd)"
spent() {
  awk -F' *[|] *' '$2 ~ /^[0-9]+-[0-9]/ { if (!($3 in s)) o[++c] = $3; s[$3] += $11; if ($12 + 0 > d[$3] + 0) d[$3] = $12; a[$3] = $13 }
    END { for (i = 1; i <= c; i++) printf "%s\t%.4f\t%s\t%s\n", o[i], s[o[i]], d[o[i]] + 0, a[o[i]] }' "$here/RECORD.md"
}
# A set of cases is summed as jq prints it, so how its file was written changes no sum: <jq filter> <file> [<argument>…].
sum_of() { jq "$@" | cksum | cut -d' ' -f1; }
question_sum() {  # <tree>
  ( . "$1/payload/scripts/lib/opinion.sh" || exit 2
    { opinion_prompt '' '' ''; opinion_prompt --design '' ''; opinion_prompt --change ''; } | cksum | cut -d' ' -f1 )
}
measured() {
  local root="$here/../.." record="" list model q
  while :; do case "${1:-}" in --root) root="$2"; shift 2 ;; --record) record="$2"; shift 2 ;; *) break ;; esac; done
  list="$root/tests/opinion-exam/cases.json"
  q="$(question_sum "$root")" || return 2
  model="$(sed -n "s/^OPINION_MODEL='\(.*\)'/\1/p" "$root/payload/scripts/lib/opinion.sh")"
  [ $# -gt 0 ] || set -- $(jq -r 'keys[]' "$list")
  awk -F' *[|] *' -v m="$model" -v q="$q" -v s="$EXAM_SAMPLE" -v k="$EXAM_MARK" '$4 == m && $5 == q && $7 == s && $8 == k {
      n = split($9, e, ", "); keys = said = ""
      for (i = 1; i <= n; i++) if (split(e[i], w, " ") == 3 && (w[2] == "objected" || w[2] == "passed")) {
        split(w[3], c, "/"); keys = keys " " w[1]; said = said " " w[1] "=" (c[2] == s && c[1] + 0 >= k) }
      print $6 "|" keys "|" said }' "${record:-$root/tests/opinion-exam/RECORD.md}" |
  while IFS='|' read -r sum keys said; do
    [ "$sum" != "$(sum_of '. as $c | [$ARGS.positional[] | {(.): $c[.]}] | add' "$list" --args $keys)" ] || printf '%s\n' $said
  done | awk -F= -v want="$*" '{ met[$1] = $2 } END { n = split(want, w, " "); for (i = 1; i <= n; i++) if (!met[w[i]]) exit 1; exit !n }'
}
row=0
case "${1:-}" in
  --spent) spent; exit ;;
  --question) question_sum "$here/../.."; exit ;;
  --measured) shift; measured "$@"; exit ;;
  --row) row=1; shift ;;
esac
t="${TMPDIR:-/tmp}"; src="${1:-${t%/}/bionic-opinion-exam/latest}"
[ -f "$src/cases.json" ] && IFS=$'\t' read -r id plan question allowed < "$src/run" || { echo "score.sh: no run at $src" >&2; exit 2; }
dear="$(spent | awk -F'\t' -v p="$plan" '$1 == p { print $3 }')"
for f in "$src"/*.tsv; do
  [ -f "$f" ] || continue
  l=""; IFS= read -r l < "$f"; k="${f##*/}"; printf '%s\t%s\n' "${k%-*}" "$l"
done | awk -F'\t' -v row="$row" -v dear="${dear:-0}" -v sample="$EXAM_SAMPLE" -v mark="$EXAM_MARK" -v head="$id | $plan" -v tail="$allowed" \
  -v sums="$question | $(sum_of . "$src/cases.json")" '
  function up(x) { x *= 10000; return (int(x) + (x - int(x) > 0.000001)) / 10000 }
  NR == FNR { order[++c] = $1; right[$1] = $2; next }
  { n[$1]++; if ($2 == right[$1]) k[$1]++; if ($5 != "") model = $5
    if ($6 + 0 > 0) { cost += $6; if ($6 + 0 > dear + 0) dear = $6 } else unpriced++ }
  END {
    met = 1
    for (i = 1; i <= c; i++) {
      key = order[i]; if (right[key] == "") { bare++; continue }
      said = said (said == "" ? "" : ", ") key (right[key] == "object" ? " objected " : " passed ") k[key] + 0 "/" n[key] + 0
      if (n[key] != sample || k[key] < mark) met = 0
    }
    if (bare) { met = 0; said = bare " with no right answer known" }
    word = bare ? "not scored" : met ? "met" : "missed"
    if (!row) { print said; print "eval: " word; exit !met }
    printf "| %s | %s | %s | %d | %d | %s | %s | %.4f | %.4f | %s |\n", head, model, sums, sample, mark, said, word, up(cost + unpriced * dear), up(dear), tail
  }' <(jq -r 'to_entries[] | [.key, .value.right // ""] | @tsv' "$src/cases.json") -
