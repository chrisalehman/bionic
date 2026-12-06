#!/bin/bash
# payload/scripts/lib/present.sh — a run's facts and landing lines (a row's first `carry` since its batch) kept beside
# the tool's copy of its log, `<copy>.present`, behind the seal's wall, so every caller trusts it: fresh while the copy
# is the kept offset long, the kept edge line there and the fold's text its key; grown, the bytes past that edge are
# folded in; else rebuilt from the log. With no copy it is kept in this shell (`-`); PRESENT_STATE names another.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need reader.sh reader_facts
bionic_need log.sh _log_bytes
bionic_need root.sh bionic_new
bionic_need fields.sh line_value
bionic_need time.sh iso_epoch

PRESENT_IDS="run=log,head,key,tree,landing,request, stop="
PRESENT_LANDING="ready candidate verdict returned published stalled standing drain hand settled admitted void batch walk run proof waiver finding stop room carry"
_PRESENT_LAND_AWK='
  function set(r, a) { if (!(r in at)) { at[r] = a; o[sq[r] = ++q] = r } }
  function clr(r) { if (r in at) { delete o[sq[r]]; delete at[r]; delete sq[r] } }
  BEGIN { n = split(t, w, " "); for (i = 1; i <= n; i++) keep[w[i]] = 1
    n = split(c, w, "|"); for (i = 1; i <= n; i++) { j = index(w[i], " "); set(substr(w[i], j + 1), substr(w[i], 1, j - 1)) } }
  { e = line_kv("ev") } !(e in keep) { next }
  { r = line_kv("row"); a = line_kv("at") }
  e == "carry" && (r in at) && a >= at[r] { next }
  (e == "carry" || e == "candidate") && iso2epoch(a) >= 0 { set(r, a) }
  e == "batch" { n = split(line_kv("rows"), w, ","); for (i = 1; i <= n; i++) clr(w[i]) }
  e == "returned" || e == "published" { clr(r) }
  { print }
  END { for (i = 1; i <= q; i++) if (i in o) s = s (s == "" ? "" : "|") at[o[i]] " " o[i]; printf "\036%s", s }'
PRESENT_FILE=""; PRESENT_FACTS=""; PRESENT_ASKS=""; PRESENT_FINDINGS=""; PRESENT_INHERITED=""; PRESENT_STANDING=""; PRESENT_KEY=""; PRESENT_WHOLE=""
PRESENT_LINES=""; _PRESENT_CARRY=""; _PRESENT_IX=""; _PRESENT_CODE=""; _PRESENT_ST=""; _PRESENT_LOGP=""; _PRESENT_HEAD=""; _PRESENT_EDGE=""

# present_at <plan>, present_log <log> -> 0 with the state loaded in this shell (PRESENT_FACTS, PRESENT_LINES, _PRESENT_IX,
# PRESENT_<ASKS|FINDINGS|INHERITED|STANDING>), PRESENT_KEY naming it, PRESENT_FILE its file and PRESENT_WHOLE 1
# when the log was read whole for it; 2 no run's log or a failed fold.
present_at() {
  local log
  [ -f "${1:-}" ] && log="$(reader_log "$1")" || return 2
  present_log "$log"
}
present_log() {
  local log="$1" st=- src h="" off="" edge="" new i1="" i2="" i3="|" a="" fi="" in="" f="" ld="" c="" ln="" k="" sd=""
  PRESENT_FILE=""; PRESENT_KEY=""; PRESENT_WHOLE=""
  log_mend "$log"; src="$LOG_READ"
  ! _log_copy_place "$log" 2>/dev/null || [ ! -f "$_LC_COPY" ] || { src="$_LC_COPY"; st="${_LC_COPY%.log}.present"; }
  st="${PRESENT_STATE:-$st}"
  [ -n "$_PRESENT_CODE" ] || { h="$(declare -f _present_fold reader_facts)" && [ -n "$h" ] || return 2
    for k in "$READER_IDENTITY" "$PRESENT_IDS" "$PRESENT_LANDING" "$_PRESENT_LAND_AWK" "$_LINE_FIELDS_AWK" "$_TIME_ISO_AWK"; do
      h="$h${#k}:$k"; done; _PRESENT_CODE="${#h}:$h"; k=""; }
  h=""
  # The state this shell loaded last stands while the file leads with its head and edge.
  if [ "$st" = - ]; then [ "$_PRESENT_ST" != - ] || [ "$_PRESENT_LOGP" != "$log" ] || { h="$_PRESENT_HEAD"; edge="$_PRESENT_EDGE"; ld=1; }
  elif [ -f "$st" ] && { IFS= read -r h; IFS= read -r edge; } < "$st"; then
    if [ "$_PRESENT_ST" = "$st" ] && [ "$_PRESENT_LOGP" = "$log" ] && [ "$h" = "$_PRESENT_HEAD" ] && [ "$edge" = "$_PRESENT_EDGE" ]; then ld=1
    else case "$h" in "present/v2|"*"|${#_PRESENT_CODE}") { IFS= read -r h; IFS= read -r edge; IFS= read -r -d '' k; IFS= read -r i1; IFS= read -r i2; IFS= read -r i3
      IFS= read -r -d $'\036' a; IFS= read -r _; IFS= read -r -d $'\036' fi; IFS= read -r _
      IFS= read -r -d $'\036' in; IFS= read -r _; IFS= read -r -d $'\036' sd; IFS= read -r _; IFS= read -r c; IFS= read -r -d $'\036' ln; IFS= read -r _
      IFS= read -r -d '' f || :; } < "$st"
      # the file's own bytes: every section read, and the 17 delimiters the writer puts between them
      [ -z "${BIONIC_COUNT:-}" ] || { _log_bytes "$h$edge$k$i1$i2$i3$a$fi$in$sd$c$ln$f"; printf 'bytes present_load %s\n' $((_LB + 17)); } 2>/dev/null >>"$BIONIC_COUNT" || : ;; esac; fi
  fi
  if [ -n "$ld" ]; then f="$PRESENT_FACTS" a="$PRESENT_ASKS" fi="$PRESENT_FINDINGS" in="$PRESENT_INHERITED" sd="$PRESENT_STANDING" c="$_PRESENT_CARRY" ln="$PRESENT_LINES"
    i1="${_PRESENT_IX%%$'\n'*}"; i3="${_PRESENT_IX#*$'\n'}"; i2="${i3%%$'\n'*}"; i3="${i3#*$'\n'}"; fi
  case "$h" in "present/v2|"*"|${#_PRESENT_CODE}") [ -z "$ld" ] && [ "$k" != "$_PRESENT_CODE" ] || { off="${h#present/v2|}"; off="${off%%|*}"; } ;; esac
  case "$off" in ''|*[!0-9]*) off="" ;; *)
    _log_bytes "$edge"; [ "$off" = 0 ] && h=0 || h=$((_LB + 1)); h=$((off - h))
    if [ -n "$LOG_EDGE_AT" ] && [ "$h" -ge "$LOG_EDGE_AT" ]; then _log_from "$LOG_EDGE_TEXT" $((h - LOG_EDGE_AT)); new="$_LF"
    else new="$(tail -c "+$((h + 1))" "$src" 2>/dev/null; printf x)"; new="${new%x}"; fi
    _log_bytes "$new"; [ -z "${BIONIC_COUNT:-}" ] || printf 'bytes present_at %s\n' "$_LB" 2>/dev/null >>"$BIONIC_COUNT" || :
    [ "$off" = 0 ] || case "$new" in "$edge"$'\n'*) new="${new#"$edge"$'\n'}" ;; *) off="" ;; esac ;;
  esac
  if [ -z "$off" ]; then
    new="$(set -o pipefail; LOG_WHOLE=1 reader_lines "$log" reader_events && printf x)" || return 2
    new="${new%x}"; off=0 i1="" i2="" i3="|" a="" fi="" in="" sd="" f="" c="" ln="" PRESENT_WHOLE=1
  fi
  case "$new" in *$'\n'|'') ;; *$'\n'*) new="${new%$'\n'*}"$'\n' ;; *) new="" ;; esac
  PRESENT_FACTS="$f"; PRESENT_ASKS="$a"; PRESENT_FINDINGS="$fi"; PRESENT_INHERITED="$in"; PRESENT_STANDING="$sd"; _PRESENT_IX="$i1"$'\n'"$i2"$'\n'"$i3"
  PRESENT_LINES="$ln"; _PRESENT_CARRY="$c"
  if [ -z "$new" ]; then
    _PRESENT_ST="$st" _PRESENT_LOGP="$log" _PRESENT_HEAD="present/v2|$off|${#_PRESENT_CODE}" _PRESENT_EDGE="$edge"
    PRESENT_KEY="$st $off"; [ "$st" = - ] || PRESENT_FILE="$st"; return 0
  fi
  _log_bytes "$new"; off=$((off + _LB)); h="${new%$'\n'}"; h="${h:${#h}>8000?${#h}-8000:0}"
  _PRESENT_ST=""
  _present_fold "$log" "$st" "present/v2|$off|${#_PRESENT_CODE}" "${h##*$'\n'}" "$new" || return 2
  _PRESENT_ST="$st" _PRESENT_LOGP="$log"; PRESENT_KEY="$st $off"
}

# _present_fold <log> <state or -> <head> <edge> <new lines> -> the loaded state with the new lines folded in, kept.
_present_fold() {
  local a="$PRESENT_ASKS" fi="$PRESENT_FINDINGS" in="$PRESENT_INHERITED" sd="$PRESENT_STANDING" kf="$PRESENT_FACTS" nw="$5" f ix="" f2 f3 l s="$2"
  case "$5" in *'|ev=ask'*|*'|ev=finding|'*|*'|ev=proof|kind=inherited|'*|*'|key=standing.'*|*'|by=standing.'*)
    f="$(printf '%s' "$5" | awk -F'|' '/\|ev=ask(\||$)/ { print "a" $0 } $2 == "ev=finding" && NF > 2 { print "f" $0 }
      $2 == "ev=proof" && $3 == "kind=inherited" && NF > 3 { print "i" $0 }
      index($0, "|key=standing.") || index($0, "|by=standing.") { print "s" $0 }')" || return 2
    while IFS= read -r l; do case "$l" in a*) a="$a${l#a}"$'\n' ;; f*) fi="$fi${l#f}"$'\n' ;; i*) in="$in${l#i}"$'\n' ;; s*) sd="$sd${l#s}"$'\n' ;; esac; done <<< "$f" ;;
  esac
  f="$(printf '%s' "$5" | awk -F'|' -v t="$PRESENT_LANDING" -v c="$_PRESENT_CARRY" "$_LINE_FIELDS_AWK$_TIME_ISO_AWK$_PRESENT_LAND_AWK" && printf x)" || return 2
  f="${f%x}"; l="${f%$'\036'*}"; _PRESENT_CARRY="${f:$((${#l} + 1))}"; PRESENT_LINES="$PRESENT_LINES$l"
  [ "$s" != - ] || s="${TMPDIR:-/tmp}/bionic-present"
  bionic_new "$s" || { PRESENT_FACTS=""; return 2; }
  f="$( set -o pipefail; reader_events() { printf '%s%s' "$kf" "$nw"; }
    READER_IDENTITY="$READER_IDENTITY $PRESENT_IDS" reader_facts "$1" "$BIONIC_NEW.hot" k && printf x )" || { rm -f "$BIONIC_NEW" "$BIONIC_NEW.hot"; return 2; }
  { read -r _; IFS= read -r ix; IFS= read -r f2; IFS= read -r f3; } < "$BIONIC_NEW.hot"
  PRESENT_FACTS="${f%x}"; PRESENT_ASKS="$a"; PRESENT_FINDINGS="$fi"; PRESENT_INHERITED="$in"; PRESENT_STANDING="$sd"; _PRESENT_IX="$ix"$'\n'"$f2"$'\n'"$f3"
  _PRESENT_HEAD="$3" _PRESENT_EDGE="$4"
  if [ "$2" != - ]; then
    printf '%s\n%s\n%s\000%s\n%s\n%s\036\n%s\036\n%s\036\n%s\036\n%s\n%s\036\n%s' "$3" "$4" "$_PRESENT_CODE" "$ix" "$f2"$'\n'"$f3" "$a" "$fi" "$in" "$sd" "$_PRESENT_CARRY" \
      "$PRESENT_LINES" "$PRESENT_FACTS" > "$BIONIC_NEW" \
      && mv -f "$BIONIC_NEW" "$2" && PRESENT_FILE="$2"
  fi
  rm -f "$BIONIC_NEW" "$BIONIC_NEW.hot"
}

present_facts() {
  [ -z "${1:-}" ] || present_at "$1" || return 2
  if [ "${2:-}" = - ]; then printf 'hot/v1\n%s\n' "$_PRESENT_IX"; else printf '%s' "$PRESENT_FACTS"; fi
}

present_ask() {
  local plan="${1:-}"; shift
  present_at "$plan" || return 2
  present_answer "$@"
}
# present_answer <function> [args] -> present_ask's answer over the state this shell loaded last
present_answer() {
  local f
  case "$1" in
    reader_q_step) _reader_hot_take "$_PRESENT_IX"; reader_v_step "$2"; printf '%s\n' "$READER_STEP"; return 0 ;;
    reader_q_approved) _reader_hot_take "$_PRESENT_IX"; reader_v_approved "$2" "${3:-}"; return ;;
  esac
  declare -F _present_rounds >/dev/null || { f="$(declare -f reader_ask_rounds)"; eval "_present_rounds${f#reader_ask_rounds}"; }
  ( reader_facts() { present_facts "" "${2:-}"; }
    reader_ask_rounds() { if [ "${1:-}" = - ]; then _present_rounds -; else printf '%s' "$PRESENT_ASKS" | _present_rounds -; fi; }
    "$@" )
}
