#!/bin/bash
# payload/scripts/lib/log.sh — the one appender of a run's log.
#
#   log_append <event type> <key>=<value>…   appends to the file RUN_LOG names:
#       run/v1|ev=<event type>|<key>=<value>|…|at=<UTC seconds>
#
# Fields are read by name, never by place. `ev=` and `at=` are set here, so a caller's field named either
# is refused, as is a value holding `|` or a line break. LOG_AT, in `at=`'s shape, overrides the clock for
# the asks library, whose ask instants honour a suite's fixed clock; every other event keeps this clock.
# LOG_TYPES is the closed list of event types; a type outside it is refused.
#
# EXITS. 0 appended; 2 refused with the file untouched; 1 the write failed. The write is one write(2) of a
# private copy (`_wt_proofs_put`), so two writers' lines never interleave.
#
# THE COPY. A line to a run's log goes first to the tool's copy in the home (lib/seal.sh), then to the log; a
# line is the tool's when the copy holds it. `log_mend` makes the log the copy's again where its readers start. A
# run's first line makes its copy; an open run found with none is copied as found, with one `hand` line `what=copy`,
# except under a dry call (BIONIC_DRY_STEP); a log no plan names takes its line alone.
#
# THE EDGE. A read compares the log with its copy only from the last line it found the same (`<copy>.edge`), so a
# command's check costs the lines added since, not the run. The whole comparison runs at a rebuild of the kept state
# (lib/present.sh) and at the session's start (`log_mend_all`): a rewrite of the same size before the edge is found
# there, not by the next command.
#
# bash 3.2 (ADR-001).

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need line.sh line_event
bionic_need worktree.sh _wt_proofs_put
bionic_need seal.sh _seal_canon
bionic_need slots.sh _slots_lock

LOG_TYPES=" ready candidate verdict published returned stalled standing admitted void run walk step approval"
LOG_TYPES="${LOG_TYPES} proof finding waiver decision order bind handoff dispatch tree born unborn ask stop debt abandon cancel hand drop ruling batch drain carry trigger instruct width room "

log_append() {  # <event type> <key>=<value>… -> 0 appended, 2 refused, 1 not written
  local ev="${1:-}" f k line at="${LOG_AT:-}"
  case "$ev" in ''|*[!a-z]*) return 2 ;; esac
  case "$at" in '') at="$(_line_now)" ;; [0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]T[0-2][0-9]:[0-5][0-9]:[0-5][0-9]Z) ;; *) return 2 ;; esac
  case "$LOG_TYPES" in *" $ev "*) ;; *) return 2 ;; esac
  [ -n "${RUN_LOG:-}" ] || return 2
  shift
  line="run/v1|ev=${ev}"
  for f in "$@"; do
    k="${f%%=*}"
    [ "$k" != "$f" ] || return 2
    case "$k" in ''|ev|at|*[!a-z0-9_-]*|[!a-z]*) return 2 ;; esac
    case "$f" in *'|'*|*$'\n'*|*$'\r'*) return 2 ;; esac
    line="${line}|${f}"
  done
  mkdir -p "${RUN_LOG%/*}" 2>/dev/null || return 1
  _log_put "$RUN_LOG" "${line}|at=${at}" || return 1
}

LOG_COPY_WHY="no copy of this open run's log stood, so one was made from the log as found"
LOG_MEND_WHY="the log was not the tool's copy, so it was made the copy again"

_log_put() {  # <log> <line> -> 0 appended, 1 not; to the copy first when the log is a run's
  local rc _PROOF_OWN="" _LOG_PUT_TEXT="$2"
  ! declare -F _proof_own_pre >/dev/null || _proof_own_pre "$@"
  _log_put_line "$@"; rc=$?
  _log_moved
  [ "$rc" -ne 0 ] || [ -z "$_PROOF_OWN" ] || _proof_own_post "$1" "$_LOG_PUT_TEXT"
  return "$rc"
}
_log_put_line() {
  local log copy
  _log_copy_place "$1" || { _wt_proofs_put "$1" "$2"; return; }
  log="$_LC_LOG" copy="$_LC_COPY"
  if [ ! -f "$copy" ]; then
    [ -z "${BIONIC_DRY_STEP:-}" ] && _log_plan "$log" || { _wt_proofs_put "$1" "$2"; return; }
    if [ ! -s "$log" ]; then
      log_copy_take "$_LOG_PLAN" "$log" || { _wt_proofs_put "$1" "$2"; return; }
    elif _log_open "$_LOG_PLAN" && log_copy_take "$_LOG_PLAN" "$log"; then
      [ "$(_seal_canon "$(line_log "$_LOG_PLAN" 2>/dev/null)")" != "$log" ] \
        || line_hand_event "$_LOG_PLAN" copy "$LOG_COPY_WHY" >/dev/null 2>&1
    else
      _wt_proofs_put "$1" "$2"; return
    fi
  fi
  _log_copy_put "$copy" "$1" "$2"
}

# _log_copy_place <log> -> _LC_LOG the log resolved, _LC_HOME, _LC_COPY `<home>/<record name>.<sum of the log's
# path>.log` with its record `.copy` beside it; 1 when the log has no home. Placed with builtins alone, since every
# read asks it: the home is the `.git` directory nearest above the log, and git is asked only past a `.git` file.
_log_copy_place() {
  local d i h=5381 c r
  [ "${_LC_ASKED:-}" != "$1" ] || [ -z "${_LC_COPY:-}" ] || return 0
  _LC_COPY="" _LC_LOG="$(_seal_canon "$1")"; d="${_LC_LOG%/*}"
  while [ -n "$d" ] && [ ! -e "$d/.git" ]; do d="${d%/*}"; done
  if [ -n "$d" ] && [ -d "$d/.git" ] && [ -z "${GIT_DIR:-}${GIT_COMMON_DIR:-}" ]; then _LC_HOME="$d/.git"
  else _LC_HOME="$(git_common_dir "${_LC_LOG%/*}")" || return 1; fi
  for ((i = 0; i < ${#_LC_LOG}; i++)); do printf -v c '%d' "'${_LC_LOG:i:1}"; h=$(( (h * 33 + c) % 4294967296 )); done
  r="${_LC_LOG%/*}"
  _LC_HOME="$_LC_HOME/$SEAL_HOME_NAME"; _LC_COPY="$_LC_HOME/${r##*/}.$h.log" _LC_ASKED="$1"
}

# log_copy_take <plan> <log> -> 0 the copy made from the log as it stands, empty for no log, with its record
# `copy/v1`, `plan=`, `log=`; 1 not.
log_copy_take() {
  local plan="$1" log copy
  _log_copy_place "$2" || return 1
  log="$_LC_LOG" copy="$_LC_COPY"
  mkdir -p "$_LC_HOME" 2>/dev/null && bionic_need root.sh bionic_new || return 1
  plan="$(_seal_canon "$plan")"
  rm -f "$copy.edge"
  bionic_new "$_LC_HOME/.new" && printf 'copy/v1\nplan=%s\nlog=%s\n' "$plan" "$log" >| "$BIONIC_NEW" \
    && mv -f "$BIONIC_NEW" "${copy%.log}.copy" || { rm -f "$BIONIC_NEW"; return 1; }
  bionic_new "$_LC_HOME/.new" && { [ ! -f "$log" ] || cat "$log"; } >| "$BIONIC_NEW" && mv -f "$BIONIC_NEW" "$copy" || { rm -f "$BIONIC_NEW"; return 1; }
}

# _log_copy_put <copy> <log> <line> -> the line to the copy, then the log, while its writer's token `<copy>.w.<pid>`
# holds a byte, which a mend waits on; a mend holding the home's lock is waited for first. 1 when the copy could not
# take it. Only a subshell asks its pid of a program.
_log_copy_put() {
  local tok n=0 rc p="$$"
  [ "${BASH_SUBSHELL:-0}" = 0 ] || { bionic_need root.sh bionic_id && bionic_id && p="${BIONIC_ID%%.*}"; } || return 1
  tok="$1.w.$p"
  while { printf 'w\n' > "$tok"; } 2>/dev/null; do
    [ -d "${1%/*}/.reap" ] && [ "$n" -lt 100 ] && _slots_alive "$(_slots_pid_of "${1%/*}/.reap")" || break
    : > "$tok"; n=$((n + 1)); sleep 0.02
  done
  [ -s "$tok" ] || return 1
  # One write a line: a builtin printf's buffer holds 1024 bytes and cat's 64 KB; past that, the one-write appender.
  _log_bytes "$3"
  if [ "$_LB" -lt 1000 ]; then { printf '%s\n' "$3" >> "$1"; } 2>/dev/null
  elif [ "$_LB" -lt 65000 ]; then cat <<< "$3" 2>/dev/null >> "$1"
  else _wt_proofs_put "$1" "$3"; fi || { : > "$tok"; return 1; }
  _wt_proofs_put "$2" "$3"; rc=$?
  : > "$tok"
  return "$rc"
}
_log_bytes() { local LC_ALL=C; _LB="${#1}"; }  # <text> -> _LB, its length in bytes

# _log_same <copy> <log> -> 0 when both hold the same bytes, the copy's edge then kept at its last line; 1 not. Read
# whole with builtins; a NUL in either reads as a difference, since the read stops there.
_log_same() {
  local a b
  [ -f "$1" ] && [ -f "$2" ] || return 1
  ! IFS= read -r -d '' a < "$1" && ! IFS= read -r -d '' b < "$2" || return 1
  [ -z "${BIONIC_COUNT:-}" ] || { _log_bytes "$a$b"; printf 'bytes _log_same %s\n' "$_LB"; } 2>/dev/null >>"$BIONIC_COUNT" || :
  [ "$a" = "$b" ] || return 1
  _log_edge_of "$a" 0; { printf '%s\n' "$_LE" >| "$1.edge"; } 2>/dev/null || :
}

# _log_edge <log> <copy> -> 0 both hold the same bytes from the kept edge to their ends, the edge moved to their last
# line, LOG_EDGE_TEXT the log's bytes from LOG_EDGE_AT; 1 they differ there; 2 no edge is kept, or none stands where it
# points. `<copy>.edge` holds one line, the byte offset where the last line found the same starts; one `tail` reads
# both files from it. The shell drops a NUL from what it reads, so a NUL added past the edge waits for a whole check.
_log_edge() {
  local q t a b h1="==> $1 <==" h2=$'\n'"==> $2 <=="$'\n'
  LOG_EDGE_TEXT="" LOG_EDGE_AT=""
  { IFS= read -r q < "$2.edge"; } 2>/dev/null || return 2
  case "$q" in ''|*[!0-9]*) return 2 ;; esac
  { t="$(tail -c "+$((q + 1))" "$1" "$2"; printf x)"; } 2>/dev/null; t="${t%x}"
  case "$t" in "$h1"$'\n'*"$h2"*) ;; *) return 1 ;; esac
  t="${t#"$h1"$'\n'}"; a="${t%"$h2"*}"; b="${t##*"$h2"}"
  [ -z "${BIONIC_COUNT:-}" ] || { _log_bytes "$a$b"; printf 'bytes _log_edge %s\n' "$_LB"; } 2>/dev/null >>"$BIONIC_COUNT" || :
  [ -n "$b" ] || return 2
  [ "$a" = "$b" ] || return 1
  _log_edge_of "$a" "$q"
  [ "$_LE" = "$q" ] || { printf '%s\n' "$_LE" >| "$2.edge"; } 2>/dev/null || :
  LOG_EDGE_TEXT="$a" LOG_EDGE_AT="$q"
}
_log_edge_of() {  # <text> <its offset in the file> -> _LE, the offset where the text's last line starts
  local LC_ALL=C b="${1%$'\n'}" c
  c="${b%$'\n'*}"
  if [ "$c" = "$b" ]; then _LE="$2"; else _LE=$(($2 + ${#c} + 1)); fi
}
_log_from() { local LC_ALL=C; _LF="${1:$2}"; }  # <text> <bytes> -> _LF, the text past its first <bytes> bytes

log_count_bytes() {
  local t
  [ -n "${BIONIC_COUNT:-}" ] || return 0
  IFS= read -r -d '' t < "$2" 2>/dev/null
  { _log_bytes "$t"; printf 'bytes %s %s\n' "$1" "$_LB"; } 2>/dev/null >>"$BIONIC_COUNT" || :
}

# log_mend <log> -> 0, LOG_READ the file its reader reads. Compared with its copy from the kept edge (`_log_edge`), or
# whole when no edge is kept or LOG_WHOLE is set. A log that is not its copy byte for byte is made the copy again under
# the home's lock once no appender is in flight: its lines the copy lacks go to `<log>.hand` and one
# `what=log-mend added=<n> missing=<n>` hand line is written. While it cannot be mended LOG_READ is the copy.
log_mend() {
  local log copy tmp="" plan="" n=0 t live="" out="" l src=/dev/null rc=2
  LOG_READ="$1" LOG_EDGE_TEXT="" LOG_EDGE_AT=""
  _log_copy_place "$1" 2>/dev/null && [ -f "$_LC_COPY" ] || return 0
  log="$_LC_LOG" copy="$_LC_COPY"
  { [ -s "$copy" ] || [ -e "$log" ]; } || return 0
  [ -n "${LOG_WHOLE:-}" ] || { _log_edge "$log" "$copy"; rc=$?; }
  case "$rc" in 0) return 0 ;; 2) ! _log_same "$copy" "$log" || return 0 ;; esac
  LOG_READ="$copy"; [ ! -f "$log" ] || src="$log"
  _slots_lock "$_LC_HOME" || return 0
  while :; do
    live=""
    for t in "$copy".w.*; do
      [ -e "$t" ] || continue
      if ! _slots_alive "${t##*.w.}"; then rm -f "$t"; elif [ -s "$t" ]; then live=1; fi
    done
    [ -n "$live" ] && [ "$n" -lt 100 ] || break
    n=$((n + 1)); sleep 0.02
  done
  if [ -z "$live" ] && bionic_need root.sh bionic_new && bionic_new "$log.mend"; then
    tmp="$BIONIC_NEW"
    out="$(LC_ALL=C awk -v hand="$log.hand" '
      FNR == NR { c[$0]++; next }
      { last = $0 }
      $0 == "" { next }
      c[$0] > 0 { c[$0]--; next }
      { h[++nh] = $0 }
      END {
        for (k in c) { m += c[k]; if (nh && h[nh] == last && c[k] > 0 && index(k, last) == 1) cut = 1 }
        if (cut) nh--
        for (i = 1; i <= nh; i++) print h[i] >> hand
        print nh + 0, m + 0 }' "$copy" "$src")" \
      && cat "$copy" >| "$tmp" && mv -f "$tmp" "$log" && LOG_READ="$log" || { rm -f "$tmp"; out=""; }
  fi
  rm -rf "$_LC_HOME/.reap"
  case "$out" in ''|'0 0') return 0 ;; esac
  while IFS= read -r l; do case "$l" in plan=*) plan="${l#plan=}" ;; esac; done < "${copy%.log}.copy"
  l="$LOG_READ"
  [ -z "$plan" ] || line_hand_event "$plan" log-mend "$LOG_MEND_WHY" "added=${out% *}" "missing=${out#* }" >/dev/null 2>&1
  LOG_READ="$l"
}

# log_copy_of <plan> -> 0 when a copy's record names the plan, LOG_COPY_LOG its log and LOG_COPY_REC the record;
# 1 none, 2 no home.
log_copy_of() {
  local p c f l lp ll
  LOG_COPY_LOG="" LOG_COPY_REC=""
  [ -n "${1:-}" ] || return 1
  p="$(_seal_canon "$1")"; c="$(git_common_dir "${p%/*}")" || return 2
  for f in "$c/$SEAL_HOME_NAME"/*.copy; do
    [ -f "$f" ] || continue
    lp="" ll=""
    while IFS= read -r l; do case "$l" in plan=*) lp="${l#plan=}" ;; log=*) ll="${l#log=}" ;; esac; done < "$f"
    [ "$lp" = "$p" ] && [ -n "$ll" ] || continue
    LOG_COPY_LOG="$ll" LOG_COPY_REC="$f"; return 0
  done
  return 1
}

# log_copy_drop <plan> -> 0 the run's copy and record, and the plan's approved text, removed or none stood; 2 no home;
# 75 the home's lock not had.
log_copy_drop() {
  local rc=0 a
  log_copy_of "${1:-}" || { rc=$?; [ "$rc" -ne 2 ] || return 2; }
  _seal_place "$1" || return 2
  a="${_SEAL_FILE%.seal}.approved"
  [ -n "$LOG_COPY_REC" ] || [ -e "$a" ] || return 0
  _slots_lock "$_SEAL_HOME" || return 75
  [ -z "$LOG_COPY_REC" ] || rm -f "$LOG_COPY_REC" "${LOG_COPY_REC%.copy}.log" "${LOG_COPY_REC%.copy}".log.w.* "${LOG_COPY_REC%.copy}.log.edge"
  rm -f "$a"; rm -rf "$_SEAL_HOME/.reap"
}

# log_mend_all <dir> -> 0; every log whose copy the home of <dir>'s repository holds is compared with it whole and
# mended (`log_mend` under LOG_WHOLE), as a session's start asks.
log_mend_all() {
  local c f l k
  c="$(git_common_dir "${1:-.}")" || return 0
  for f in "$c/$SEAL_HOME_NAME"/*.copy; do
    [ -f "$f" ] || continue
    k=""; while IFS= read -r l; do case "$l" in log=*) k="${l#log=}" ;; esac; done < "$f"
    [ -z "$k" ] || LOG_WHOLE=1 log_mend "$k"
  done
  return 0
}

# _log_moved -> inside a held command (lib/proof.sh `_proof_facts_held`) every key line is removed, so the next
# ask sums the log again. Counted (`append`) when BIONIC_COUNT names a file.
_log_moved() {
  [ -z "${BIONIC_COUNT:-}" ] || printf 'append _log_put\n' 2>/dev/null >>"$BIONIC_COUNT" || :
  # A hold is trusted exactly as lib/proof.sh `_proof_held_dir` trusts it: this user's directory, no link,
  # writable by neither group nor other, named by a live pid.
  local d="${BIONIC_HELD:-}" pid
  case "$d" in */bionic-held-*) ;; *) return 0 ;; esac
  [ -d "$d" ] && [ ! -L "$d" ] && [ -O "$d" ] || return 0
  pid="${d##*/bionic-held-}"; pid="${pid%%.*}"
  case "$pid" in ''|*[!0-9]*) return 0 ;; esac
  kill -0 "$pid" 2>/dev/null || return 0
  [ -n "$(find "$d" -prune -type d ! -perm -020 ! -perm -002 2>/dev/null)" ] || return 0
  set -- "$d"/key-*
  [ ! -e "$1" ] || rm -f "$@" 2>/dev/null
  return 0
}

# _log_plan <canonical log> -> _LOG_PLAN, the plan whose log `<docs>/record/<name>/run.log` is, at each place
# the run walk admits one and confirmed by the reader's own join; rc 1 when none is.
_log_plan() {
  local log="$1" rec name docs c
  _LOG_PLAN=""
  case "$log" in */record/*/run.log) ;; *) return 1 ;; esac
  rec="${log%/run.log}"; name="${rec##*/}"; docs="${rec%/record/*}"
  for c in "$docs/plans/$name.plan.md" "$docs/plans/"*"/$name.plan.md" "$docs/plans/$name/epic.plan.md" \
           "$docs/incidents/$name.plan.md" "$docs/incidents/"*"/$name.plan.md" "$docs/incidents/$name/epic.plan.md"; do
    [ -f "$c" ] || continue
    _log_reader || return 1
    [ "$(reader_log "$c" 2>/dev/null)" = "$log" ] || continue
    _LOG_PLAN="$c"; return 0
  done
  return 1
}

_log_reader() { bionic_need reader.sh reader_main; }  # -> 0 once lib/reader.sh, beside this file, is loaded

# _log_open <plan> -> 0 when a fresh fold reads the run open at a step 0 to 9 (lib/run.sh `run_open`'s rule).
_log_open() {
  local place n
  place="$(reader_main "$1" step 2>/dev/null)" || return 1
  case "$place" in *state=open*) ;; *) return 1 ;; esac
  n=""; case "$place" in n=*) n="${place%%$'\n'*}"; n="${n#n=}" ;; esac
  n="${n%[ab]}"
  case "$n" in ''|*[!0-9]*) return 1 ;; esac
  [ "$((10#$n))" -le 9 ]
}
