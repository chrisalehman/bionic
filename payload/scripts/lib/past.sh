#!/bin/bash
# payload/scripts/lib/past.sh — the one reader of what a run took, open or past. Sourced; bash 3.2.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need time.sh iso_epoch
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
  iso_epoch "$(printf '%s\n' "$f" | awk -F'|' -v e="$e" "$_LINE_FIELDS_AWK"'line_ev() == e { t = line_kv("at") } END { print t }')" || exit 2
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

# <plan> <kind,…> [awk options] <program over e, the event, and t, its epoch, setting s> -> s, nothing when never set; 2 unread
_past_secs() (
  set -o pipefail
  log="$(reader_log "$1")" || exit 2
  reader_kinds "$log" "${@:2:$#-2}" "$_TIME_ISO_AWK"'{ e = line_ev(); t = iso2epoch(line_kv("at")) } t < 0 { next } '"${!#}"'
    END { if (s != "") print s }' || exit 2
)

# <plan> -> the seconds the newest landing from the queue was checked, from its own commit's candidate
past_landing_secs() {
  _past_secs "$1" candidate,published '{ c = line_kv("commit") }
    e == "candidate" { from[c] = t; next }
    line_kv("kind") == "queue" && c in from { s = t - from[c] }'
}

# <plan> [<instant>] -> the log of the newest whole run; with an instant, of the follower's newest green one by then; 2 unread
past_whole() (
  set -o pipefail
  rec="$(reader_record "$1")" || exit 2
  l="$(reader_q_log "$1" --ev "$_READER_WHOLE_EV,proof" | awk -F'|' -v t="${2:-}" "$_READER_AWK$_READER_WHOLE_AWK"'
    !whole_result() { next }
    t != "" && (ev() == "proof" || line_kv("result") != "green" || line_kv("at") > t) { next }
    { n = 1; l = line_kv(ev() == "proof" ? "evidence" : "log") }
    END { if (n && l == "") exit 1; print l }')" || exit 2
  case "$l" in ''|/*) ;; *) l="${rec%/record/*}/$l" ;; esac
  printf '%s' "$l"
)

# <a whole run's log> -> `<its seconds> <its files' seconds>` off its last `Wall:` line; 1 when it holds none
past_wall() {
  awk '/^Wall: [0-9]+s/ { w = $2; k = $0; sub(/s.*/, "", w); sub(/.* work /, "", k); sub(/s.*/, "", k); l = w " " k }
    END { if (l == "") exit 1; print l }' "$1" 2>/dev/null
}

# <plan> -> the seconds the newest whole run took, nothing with none; 2 unread, or its log holds no time
past_whole_secs() {
  local l
  l="$(past_whole "$1")" || return 2
  [ -n "$l" ] || return 0
  l="$(past_wall "$l")" || return 2
  printf '%s\n' "${l%% *}"
}

# <plan> <question> -> the seconds of the question's newest read, its reader's dispatch to the first proof of it since: a
# later proof by one agent would count its idle hours.
past_read_secs() {
  _past_secs "$1" dispatch,proof -v q="$2" '
    e == "dispatch" { of[line_kv("row")] = of[line_kv("name")] = ++k; from[k] = t; next }
    line_kv("kind") == "review" && line_kv("question") == q && (d = of[line_kv("reader")]) in from { s = t - from[d]; delete from[d] }'
}
