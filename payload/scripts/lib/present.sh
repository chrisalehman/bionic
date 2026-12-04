#!/bin/bash
# payload/scripts/lib/present.sh — a run's present, kept beside its log and folded forward.
#   present_at <plan>                    -> 0 with PRESENT_FILE the kept state, fresh; 2 unreadable
#   present_facts [<plan> [-]]           -> its standing facts as reader_facts prints them; `-` their index
#   present_ask <plan> <function> [args] -> lib/proof.sh `_proof_ask`'s contract over the kept state
# The state, `<.bionic>/tmp/present/<record name>.state`: `present/v1|<offset>|<layout>`, the log's line ending at the
# offset, the step, abandoned and approvals index, the ask lines, a \036 line, the facts. It is fresh while the log is
# that long and that line its edge; grown, only the bytes from the edge on are read and the new lines folded over the
# kept facts, which the fold reads as it reads the lines that made them; else it is rebuilt from reader_events. A run
# is one fact per log and head and a stop only the latest, so the state follows rows, suites and asks, not lines.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need reader.sh reader_facts
bionic_need log.sh _log_bytes
bionic_need root.sh bionic_new

PRESENT_IDS="run=log,head,key,tree,landing,request, stop="
PRESENT_FILE=""; PRESENT_FACTS=""; PRESENT_ASKS=""; _PRESENT_IX=""; _PRESENT_LAY=""

present_at() {
  local plan="${1:-}" log st h="" off="" edge="" new i1="" i2="" i3="|" a="" f=""
  PRESENT_FILE=""
  [ -f "$plan" ] && log="$(reader_log "$plan")" || return 2
  st="${log%/run.log}"; h="${st%/record/*}"; st="${h%/*}/tmp/present/${st##*/}.state"
  [ -n "$_PRESENT_LAY" ] || { h="$(declare -f reader_facts)"; _PRESENT_LAY="${#h}.${#READER_IDENTITY}.${#PRESENT_IDS}"; }
  # Read line by line: a `%%` cut of a long text costs time that grows with it.
  [ ! -f "$st" ] || { IFS= read -r h; IFS= read -r edge; IFS= read -r i1; IFS= read -r i2; IFS= read -r i3
    IFS= read -r -d $'\036' a; IFS= read -r _; IFS= read -r -d '' f || :; } < "$st"
  case "$h" in "present/v1|"*"|$_PRESENT_LAY") off="${h#present/v1|}"; off="${off%%|*}" ;; esac
  case "$off" in ''|*[!0-9]*) off="" ;; *)
    _log_bytes "$edge"; [ "$off" = 0 ] && h=0 || h=$((_LB + 1))
    new="$(tail -c "+$((off - h + 1))" "$log" 2>/dev/null; printf x)"; new="${new%x}"
    _log_bytes "$new"; [ -z "${BIONIC_COUNT:-}" ] || printf 'bytes present_at %s\n' "$_LB" 2>/dev/null >>"$BIONIC_COUNT" || :
    [ "$off" = 0 ] || case "$new" in "$edge"$'\n'*) new="${new#"$edge"$'\n'}" ;; *) off="" ;; esac ;;
  esac
  if [ -z "$off" ]; then
    new="$(set -o pipefail; reader_events "$plan" && printf x)" || return 2
    new="${new%x}"; off=0 i1="" i2="" i3="|" a="" f=""
  fi
  case "$new" in *$'\n'|'') ;; *$'\n'*) new="${new%$'\n'*}"$'\n' ;; *) new="" ;; esac
  PRESENT_FACTS="$f"; PRESENT_ASKS="$a"; _PRESENT_IX="$i1"$'\n'"$i2"$'\n'"$i3"
  [ -n "$new" ] || { PRESENT_FILE="$st"; return 0; }
  _log_bytes "$new"; off=$((off + _LB)); h="${new%$'\n'}"; h="${h:${#h}>8000?${#h}-8000:0}"
  _present_fold "$plan" "$st" "$off|$_PRESENT_LAY"$'\n'"${h##*$'\n'}" "$f" "$a" "$new" || return 2
}

_present_fold() {  # <plan> <state> <offset|layout, edge> <kept facts> <kept asks> <new lines> -> the state written; 2 not
  local a="$5" f ix="" f2 f3 kf="$4" nw="$6"
  case "$6" in *'|ev=ask'*) f="$(printf '%s' "$6" | grep -E '\|ev=ask(\||$)')" && a="$a$f"$'\n' ;; esac
  [ -d "${2%/*}" ] || mkdir -p "${2%/*}" 2>/dev/null
  bionic_new "$2" || { PRESENT_FACTS=""; return 2; }
  f="$( set -o pipefail; reader_events() { printf '%s%s' "$kf" "$nw"; }
    READER_IDENTITY="$READER_IDENTITY $PRESENT_IDS" reader_facts "$1" "$BIONIC_NEW.hot" k && printf x )" || { rm -f "$BIONIC_NEW" "$BIONIC_NEW.hot"; return 2; }
  { read -r _; IFS= read -r ix; IFS= read -r f2; IFS= read -r f3; } < "$BIONIC_NEW.hot"
  printf 'present/v1|%s\n%s\n%s\n%s\036\n%s' "$3" "$ix" "$f2"$'\n'"$f3" "$a" "${f%x}" > "$BIONIC_NEW" && mv -f "$BIONIC_NEW" "$2" && PRESENT_FILE="$2"
  rm -f "$BIONIC_NEW" "$BIONIC_NEW.hot"
  PRESENT_FACTS="${f%x}"; PRESENT_ASKS="$a"; _PRESENT_IX="$ix"$'\n'"$f2"$'\n'"$f3"
}

present_facts() {
  [ -z "${1:-}" ] || present_at "$1" || return 2
  if [ "${2:-}" = - ]; then printf 'hot/v1\n%s\n' "$_PRESENT_IX"; else printf '%s' "$PRESENT_FACTS"; fi
}

present_ask() {
  local plan="${1:-}" f; shift
  present_at "$plan" || return 2
  case "$1" in
    reader_q_step) _reader_hot_take "$_PRESENT_IX"; reader_v_step "$2"; printf '%s\n' "$READER_STEP"; return 0 ;;
    reader_q_approved) _reader_hot_take "$_PRESENT_IX"; reader_v_approved "$2" "${3:-}"; return ;;
  esac
  declare -F _present_rounds >/dev/null || { f="$(declare -f reader_ask_rounds)"; eval "_present_rounds${f#reader_ask_rounds}"; }
  ( reader_facts() { present_facts "" "${2:-}"; }
    reader_ask_rounds() { if [ "${1:-}" = - ]; then _present_rounds -; else printf '%s' "$PRESENT_ASKS" | _present_rounds -; fi; }
    "$@" )
}
