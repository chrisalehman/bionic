#!/bin/bash
# payload/scripts/lib/past.sh — the one reader of what a run took, open or past. Sourced; bash 3.2.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need time.sh epoch_iso
bionic_need reader.sh reader_kinds
bionic_need plan-read.sh plan_row_minutes

PAST_NONE="the plan's own estimate: no closed run is on record"

# <plan> [delivered] -> the epoch of its end, by delivery or by hand, or of its delivery alone; 2 unread
past_end() (
  set -o pipefail
  # The reader says whether the run is closed; it is handed these events alone, since every past run is asked.
  log="$(reader_log "$1")" && l="$(reader_kinds "$log" step,abandon,cancel '{ print }')" || exit 2
  reader_events() { printf '%s\n' "$l"; }
  f="$(reader_facts "$1")" || exit 2
  _reader_hot "$f"; reader_v_step "$1"
  case "$READER_STEP:${2:-}" in *state=delivered:*) e=step ;; *state=abandoned:) e=abandon ;; *) exit 0 ;; esac
  awk -F'|' -v e="$e" "$_LINE_FIELDS_AWK$_TIME_ISO_AWK"'line_ev() == e { t = iso2epoch(line_kv("at")) }
    END { if (t == "" || t < 0) exit 1; printf "%d\n", t }' <<< "$f" || exit 2
)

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
past_tasks() (
  set -o pipefail
  log="$(reader_log "$1")" && { m="$(plan_row_minutes "$1")" || [ $? = 1 ]; } || exit 2
  PAST_MINUTES="$m" reader_kinds "$log" dispatch,cancel,published "$_TIME_ISO_AWK"'
    BEGIN { n = split(ENVIRON["PAST_MINUTES"], l, "\n"); for (i = 1; i <= n; i++) { split(l[i], c, "\t"); planned[c[1]] = c[2] } }
    { e = line_ev(); r = line_kv("row"); t = iso2epoch(line_kv("at")) }
    !(r in planned) || (r in landed) || t < 0 { next }
    e == "dispatch" { agent[r] = line_kv("name"); if (!(r in from)) from[r] = t; next }
    e == "cancel" && (line_kv("of") != "dispatch" || line_kv("name") != agent[r]) { next }
    r in from { real[r] += t - from[r]; delete from[r] }
    e == "published" { landed[r] = 1; if (r in real) printf "%s\t%d\t%.2f\n", r, planned[r], real[r] / 60 }' || exit 2
)
