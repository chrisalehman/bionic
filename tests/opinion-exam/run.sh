#!/bin/bash
# tests/opinion-exam/run.sh <plan> [<n> [<cases.json>]] — asks opinion_ask, from this tree's library, n times for each
# case, score.sh's sample when no n is given: once round the cases, then again, four asks open at a time. A design and a
# change are asked in the code of their commit, less this folder, which holds the answers. Each answer line is saved as
# <case>-<i>.tsv in a new folder under ${OPINION_EXAM_ROOT:-$TMPDIR/bionic-opinion-exam}, and `latest` there points at it.
# Asks the live model: a suite runs this file only over a stand-in.
# THE CEILING is the live-spend: of the plan as approved, or as the person raised it; with none nothing is asked, exit 2.
# It holds over every run of the plan, so the run's row in RECORD.md is written again as each ask starts and ends, and a
# killed run is still counted. An ask starts only when the plan's rows and one more at the dearest price seen fit; one
# still open, or that told no cost, counts at that price, and with no price seen one ask goes alone. Exit 1 when it stops.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; tree="$here/../.."; record="$here/RECORD.md"
die() { echo "run.sh: $1" >&2; exit 2; }
plan="${1:-}"; n="${2:-$(sed -n 's/^EXAM_SAMPLE=//p' "$here/score.sh")}"; cases="${3:-$here/cases.json}"
case "$n" in *[!0-9]* | 0) plan="" ;; esac
[ -f "$plan" ] || die "usage: run.sh <plan> [<n> [<cases.json>]]"
. "$tree/payload/scripts/lib/opinion.sh" && bionic_need plan-read.sh allowance_value || die "the library did not load"
allowed="$(allowance_value "$plan" live-spend)"
case "$allowed" in *" approved" | *" raised") ;; *) die "the approved plan states no live-spend:, so nothing is asked" ;; esac
jq -e 'length > 0 and all(.[]; .ask | IN("call", "design", "change"))' "$cases" > /dev/null || die "a case of $cases names no kind of ask"
mkdir "$record.lock" 2>/dev/null || die "another run holds $record.lock; remove it when none is running"
trap 'rm -rf "$record.lock" "${code:-}"' EXIT
code="$(mktemp -d)" || die "no temporary folder"
for at in $(jq -r '.[] | .at // .commit // empty' "$cases" | sort -u); do
  mkdir "$code/$at" && git -C "$tree" archive "$at" | tar -xf - -C "$code/$at" && rm -rf "$code/$at/tests/opinion-exam" || die "no code at $at"
done
name="${plan##*/}"; name="${name%.plan.md}"; id="$(date -u +%Y-%m-%dT%H%M%SZ)-$$"
t="${TMPDIR:-/tmp}"; root="${OPINION_EXAM_ROOT:-${t%/}/bionic-opinion-exam}"; dir="$root/$id"
mkdir -p "$dir" && cp "$cases" "$dir/cases.json" && ln -sfn "$dir" "$root/latest" \
  && printf '%s\t%s\t%s\t%s\n' "$id" "$name" "$(bash "$here/score.sh" --question)" "$allowed" > "$dir/run" \
  && mkfifo "$code/ended" && exec 3<> "$code/ended" || die "cannot make a folder under $root"

fact() { jq -r --arg k "$1" --arg f "$2" '.[$k][$f] // ""' "$dir/cases.json"; }
ask() {  # <case> -> opinion_ask's line for the case's kind of ask
  case "$(fact "$1" ask)" in
    design) opinion_ask --design "$code/$(fact "$1" at)" "$(fact "$1" design)" "$(fact "$1" requirements)" ;;
    change) opinion_ask --change "$code/$(fact "$1" commit)" "$(git -C "$tree" show --no-color --no-ext-diff "$(fact "$1" commit)")" ;;
    *) opinion_ask "$(fact "$1" cause)" "$(fact "$1" decided)" "$(fact "$1" belongs)" ;;
  esac
}
note() {  # the run's row, in place of the one it wrote before
  { grep -vF "| $id |" "$record"; bash "$here/score.sh" --row "$dir"; } > "$record.lock/new" && mv "$record.lock/new" "$record" || die "cannot write $record"
}
fits() {  # 0 when one more ask stays within the ceiling
  bash "$here/score.sh" --spent | awk -F'\t' -v p="$name" -v most="${allowed% *}" -v made="$made" '
    $1 == p { s = $2; d = $3 } END { exit !(d > 0 ? s + d <= most + 0.000001 : !made && s + 0 < most + 0) }'
}
ended() { read -r _ <&3; open=$((open - 1)); note; }

open=0; made=0; stopped=""
while read -r c i <&4; do
  until [ "$open" -lt 4 ] && fits; do
    [ "$open" -gt 0 ] || { stopped=1; break 2; }
    ended
  done
  : > "$dir/$c-$i.tsv"; open=$((open + 1)); made=$((made + 1)); note
  { ask "$c" > "$dir/$c-$i.new"; mv "$dir/$c-$i.new" "$dir/$c-$i.tsv"; echo >&3; } &
done 4< <(for i in $(seq 1 "$n"); do jq -r --arg i "$i" 'keys_unsorted[] + " " + $i' "$cases"; done)
while [ "$open" -gt 0 ]; do ended; done
echo "run.sh: $made asks in $dir"
[ -z "$stopped" ] || { bash "$here/score.sh" --spent | awk -F'\t' -v p="$name" '$1 == p { s = $2; d = $3 }
  END { printf "run.sh: stopped at the live-spend: of %s: %s dollars spent, %s\n", p, s + 0, (d > 0 ? "the dearest ask " d : "and no ask told its cost") }' >&2; exit 1; }
