#!/bin/bash
# payload/scripts/lib/past.sh — the one reader of what a run took, open or past. Sourced; bash 3.2.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need time.sh iso_epoch
bionic_need reader.sh reader_kinds
bionic_need plan-read.sh plan_row_minutes

PAST_NONE="the plan's own estimate: no closed run is on record"

_past_events() (
  set -o pipefail
  log="$(reader_log "$1")" && reader_kinds "$log" "$2" "${@:3:$#-3}" "$_TIME_ISO_AWK${!#}" || exit 2
)

# <plan> [delivered] -> the epoch of its delivery, else, unless that alone is asked, of its end by hand; 2 unread
past_end() {
  _past_events "$1" step,abandon,cancel -v only="${2:-}" '
    { e = line_ev(); t = iso2epoch(line_kv("at")) }
    e == "step" { done = line_kv("n") == "9" && line_kv("delivered") != "no" ? t : "" }
    e == "abandon" { gone = t }
    e == "cancel" && line_kv("of") == "abandon" { gone = "" }
    END { if (done == "" && only == "") done = gone; if (done != "" && done >= 0) print done }'
}

# <root> -> `<plan> TAB <end>` per closed run, by end; with none, PAST_NONE alone
past_runs() {
  local log plan end out
  bionic_need roots.sh docs_root || return 2
  out="$(for log in "$(docs_root "$1")"/record/*/run.log; do
    [ -f "$log" ] && plan="$(_reader_plan_of "$log" 2>/dev/null)" && end="$(past_end "$plan")" && [ -n "$end" ] || continue
    printf '%s\t%s\n' "$plan" "$end"
  done | sort -t$'\t' -k2,2n)"
  printf '%s\n' "${out:-$PAST_NONE}"
}

# <plan> -> `<task> TAB <planned> TAB <real>` minutes per landed task, real its dispatch spans to its first landing; 2 unread.
# A cancel ends a span unless its agent was replaced.
past_tasks() {
  local m
  m="$(plan_row_minutes "$1")" || [ $? = 1 ] || return 2
  PAST_MINUTES="$m" _past_events "$1" dispatch,cancel,published '
    BEGIN { n = split(ENVIRON["PAST_MINUTES"], l, "\n"); for (i = 1; i <= n; i++) { split(l[i], c, "\t"); planned[c[1]] = c[2] } }
    { e = line_ev(); r = line_kv("row"); t = iso2epoch(line_kv("at")) }
    !(r in planned) || (r in landed) || t < 0 { next }
    e == "dispatch" { agent[r] = line_kv("name"); if (!(r in from)) from[r] = t; next }
    e == "cancel" && (line_kv("of") != "dispatch" || line_kv("name") != agent[r]) { next }
    r in from { real[r] += t - from[r]; delete from[r] }
    e == "published" { landed[r] = 1; if (r in real) printf "%s\t%d\t%.2f\n", r, planned[r], real[r] / 60 }'
}
