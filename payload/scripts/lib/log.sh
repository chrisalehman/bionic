#!/bin/bash
# payload/scripts/lib/log.sh — the one appender of a run's log.
#
#   log_append <event type> <key>=<value>…   appends to the file RUN_LOG names:
#       run/v1|ev=<event type>|<key>=<value>|…|at=<UTC seconds>
#
# Fields are read by name. `ev=` and `at=` are set here: a caller's field named either, a value holding `|` or a line
# break, or a type outside LOG_TYPES is refused; another control byte becomes a space; LOG_AT overrides the clock.
#
# EXITS. 0 appended; 2 refused with the file untouched; 1 the write failed. One write(2) a line: no interleaving.
#
# A run's log is one file in the tool's home (lib/seal.sh), published to its address by `log_publish`. An open run
# found with its log at the address alone takes it in once, with a `hand` line `what=copy` (not under BIONIC_DRY_STEP);
# a log no plan names, or with no home, is appended at the address. A copy so taken is read only while the log it was
# taken from holds nothing it lacks (`log_file`); the tool mends neither file.
#
# bash 3.2 (ADR-001).

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need line.sh line_event
bionic_need worktree.sh _wt_proofs_put
bionic_need seal.sh _seal_canon
bionic_need slots.sh _slots_lock

LOG_TYPES=" ready candidate verdict published returned stalled standing admitted void run walk step approval"
LOG_TYPES="${LOG_TYPES} proof finding waiver decision order bind handoff dispatch tree born unborn ask stop debt abandon cancel hand drop ruling trigger instruct width room overrun check raise held opinion "

# In a variable: bash 3.2 reads 0x01 and 0x7F in a pattern as quoting.
_LOG_CTL=$'\001\002\003\004\005\006\007\010\011\013\014\016\017\020\021\022\023\024\025\026\027\030\031\032\033\034\035\036\037\177'

log_append() {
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
    f="${f//[$_LOG_CTL]/ }"
    line="${line}|${f}"
  done
  mkdir -p "${RUN_LOG%/*}" 2>/dev/null || return 1
  _log_put "$RUN_LOG" "${line}|at=${at}" || return 1
}

LOG_COPY_WHY="no copy of this open run's log stood, so one was made from the log as found"

# _log_put <log> <lines> -> 0 appended, 1 not. A step or abandon moves the keys file with it, locked.
_log_put() {
  local rc
  case "$2" in
    *"|ev=step|"*|*"|ev=abandon|"*) ;;
    *) _log_put_line "$@"; rc=$?; _log_moved; return "$rc" ;;
  esac
  if ! bionic_need keys.sh keys_at || ! keys_at "$1"; then
    _log_put_line "$@"; rc=$?
  elif keys_lock; then
    _log_put_line "$@"; rc=$?
    [ "$rc" -ne 0 ] || keys_apply "$2"
    keys_unlock
  else
    _log_put_line "$@"; rc=$?
    rm -f "$_KEYS_FILE"
  fi
  _log_moved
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
  _log_copy_put "$copy" "$2"
}

# _log_copy_place <log> -> _LC_LOG, _LC_HOME, _LC_COPY `<home>/<record>.<its folder in the project, %-escaped>.log` (a
# moved project keeps it); 1 no home. Builtins, a fixed count: git only past a `.git` file.
_log_copy_place() {
  local d r p=%
  [ "${_LC_ASKED:-}" != "$1" ] || [ -z "${_LC_COPY:-}" ] || return 0
  _LC_COPY="" _LC_LOG="$(_seal_canon "$1")"; d="${_LC_LOG%/*}"
  while [ -n "$d" ] && [ ! -e "$d/.git" ]; do d="${d%/*}"; done
  if [ -n "$d" ] && [ -d "$d/.git" ] && [ -z "${GIT_DIR:-}${GIT_COMMON_DIR:-}" ]; then _LC_HOME="$d/.git"
  else _LC_HOME="$(git_common_dir "${_LC_LOG%/*}")" || return 1; fi
  r="${_LC_LOG#"$d"/}"; r="${r%/*}"; p="${r//$p/%25}"
  _LC_HOME="$_LC_HOME/$SEAL_HOME_NAME"; _LC_COPY="$_LC_HOME/${r##*/}.${p//\//%2F}.log" _LC_ASKED="$1"
}

# log_copy_take <plan> <log> -> 0 the home's log made from the log as it stands, with its record; 1 not.
log_copy_take() {
  _log_copy_place "$2" && _log_copy_record "$1" || return 1
  bionic_new "$_LC_HOME/.new" && { [ ! -f "$_LC_LOG" ] || cat "$_LC_LOG"; } >| "$BIONIC_NEW" && mv -f "$BIONIC_NEW" "$_LC_COPY" || { rm -f "$BIONIC_NEW"; return 1; }
}
_log_copy_record() {  # <plan> -> the record of the log placed last written
  local plan
  mkdir -p "$_LC_HOME" 2>/dev/null && bionic_need root.sh bionic_new || return 1
  plan="$(_seal_canon "$1")"; rm -f "${_LC_COPY%.log}.keys"
  bionic_new "$_LC_HOME/.new" && printf 'copy/v1\nplan=%s\nlog=%s\n' "$plan" "$_LC_LOG" >| "$BIONIC_NEW" \
    && mv -f "$BIONIC_NEW" "${_LC_COPY%.log}.copy" || { rm -f "$BIONIC_NEW"; return 1; }
}

# log_home <plan> -> the run's log in the home, its record written when none stands; 1 no home.
log_home() {
  local log
  _log_reader && log="$(reader_log "${1:-}" 2>/dev/null)" && _log_copy_place "$log" || return 1
  [ -f "${_LC_COPY%.log}.copy" ] || _log_copy_record "$1" || return 1
  printf '%s\n' "$_LC_COPY"
}

# log_publish <plan> -> the home's log moved whole onto its address; 0 also with none, 1 the move failed.
log_publish() {
  local log
  _log_reader && log="$(reader_log "${1:-}" 2>/dev/null)" && _log_copy_place "$log" && [ -f "$_LC_COPY" ] || return 0
  mkdir -p "${_LC_LOG%/*}" 2>/dev/null && bionic_need root.sh bionic_new && bionic_new "$_LC_LOG" || return 1
  cat "$_LC_COPY" >| "$BIONIC_NEW" && mv -f "$BIONIC_NEW" "$_LC_LOG" || { rm -f "$BIONIC_NEW"; return 1; }
}

# log_file <log> -> _LOG_FILE, the file its lines are in: the home's while one stands, else the log; 0 when it stands,
# 3 with LOG_STALE when the copy was taken in from the log at its address and that log holds what the copy lacks.
log_file() {
  _LOG_FILE="$1" LOG_STALE=""
  if _log_copy_place "$1" 2>/dev/null && [ -f "$_LC_COPY" ]; then
    _LOG_FILE="$_LC_COPY"
    [ ! -f "$_LC_LOG" ] || ! _log_stale "$_LC_LOG" "$_LC_COPY" || return 3
  fi
  [ -f "$_LOG_FILE" ]
}

# _log_stale <log> <copy> -> 0 with LOG_STALE when <copy> was taken in from <log> (`_log_taken`) and <log> is longer, or
# newer and not the copy's first bytes: a copy only grows from what it took, so either is a line it never read.
_log_stale() {
  local a b
  _log_taken "$2" || return 1
  a="$(wc -c < "$1" 2>/dev/null)" b="$(wc -c < "$2" 2>/dev/null)"; a="${a//[!0-9]/}" b="${b//[!0-9]/}"
  if [ "${a:-0}" -le "${b:-0}" ]; then
    [ "$1" -nt "$2" ] || return 1
    ! head -c "${a:-0}" "$2" 2>/dev/null | cmp -s - "$1" || return 1
  fi
  LOG_STALE="the run's log at $1 holds lines its copy $2 lacks (it is longer, or newer and not where the copy starts), so nothing is read from the copy; neither is mended: put the lines the copy lacks into it, or move the log at its address aside, then ask again"
}
_log_taken() { grep -qF '|ev=hand|what=copy|' "$1" 2>/dev/null; }  # <copy> -> 0 when it was taken in from its address

# log_moved_say <plan> -> one line, once a run: where its log was and where it is, when its copy was taken in from the log
# at its address; 1, nothing said, for a log made in the home or one said already (`<copy record>.moved`).
log_moved_say() {
  local log m
  _log_reader && log="$(reader_log "${1:-}" 2>/dev/null)" && _log_copy_place "$log" && [ -f "$_LC_COPY" ] || return 1
  m="${_LC_COPY%.log}.moved"
  [ ! -e "$m" ] && _log_taken "$_LC_COPY" && : > "$m" 2>/dev/null || return 1
  printf "log: moved — this run's log was %s and is %s; the address is written again when the run ends\n" "$_LC_LOG" "$_LC_COPY"
}

# _log_copy_put <copy> <line> -> 1 when the line was not appended: one write by printf (1 KB), cat (64 KB) or past that
# the one-write appender.
_log_copy_put() {
  _log_bytes "$2"
  if [ "$_LB" -lt 1000 ]; then { printf '%s\n' "$2" >> "$1"; } 2>/dev/null
  elif [ "$_LB" -lt 65000 ]; then cat <<< "$2" 2>/dev/null >> "$1"
  else _wt_proofs_put "$1" "$2"; fi
}
_log_bytes() { local LC_ALL=C; _LB="${#1}"; }  # <text> -> _LB

log_newer() { [ -n "$(find "$1" -newer "$2" 2>/dev/null)" ]; }

log_count_bytes() {
  local t
  [ -n "${BIONIC_COUNT:-}" ] || return 0
  IFS= read -r -d '' t < "$2" 2>/dev/null
  { _log_bytes "$t"; printf 'bytes %s %s\n' "$1" "$_LB"; } 2>/dev/null >>"$BIONIC_COUNT" || :
}

# log_copy_of <plan> -> 0 and LOG_COPY_LOG, LOG_COPY_REC: the record at the plan's log's name, else one naming the
# plan; 1 none, 2 no home.
log_copy_of() {
  local p c f l lp ll
  LOG_COPY_LOG="" LOG_COPY_REC=""
  [ -n "${1:-}" ] || return 1
  p="$(_seal_canon "$1")"; c="$(git_common_dir "${p%/*}")" || return 2
  _log_reader && ll="$(reader_log "$p" 2>/dev/null)" && _log_copy_place "$ll" && [ -f "${_LC_COPY%.log}.copy" ] \
    && { LOG_COPY_LOG="$_LC_LOG" LOG_COPY_REC="${_LC_COPY%.log}.copy"; return 0; }
  for f in "$c/$SEAL_HOME_NAME"/*.copy; do
    [ -f "$f" ] || continue
    lp="" ll=""
    while IFS= read -r l; do case "$l" in plan=*) lp="${l#plan=}" ;; log=*) ll="${l#log=}" ;; esac; done < "$f"
    [ "$lp" = "$p" ] && [ -n "$ll" ] || continue
    LOG_COPY_LOG="$ll" LOG_COPY_REC="$f"; return 0
  done
  return 1
}

# log_copy_drop <plan> -> 0 the plan's records, any version's, gone with their files and the approved text; 2 no home;
# 75 the lock not had.
log_copy_drop() {
  local rc=0 a
  log_copy_of "${1:-}" || { rc=$?; [ "$rc" -ne 2 ] || return 2; }
  _seal_place "$1" || return 2
  a="${_SEAL_FILE%.seal}.approved"
  [ -n "$LOG_COPY_REC" ] || [ -e "$a" ] || return 0
  _slots_lock "$_SEAL_HOME" || return 75
  while [ -n "$LOG_COPY_REC" ]; do
    rm -f "${LOG_COPY_REC%.copy}".*; [ ! -e "$LOG_COPY_REC" ] || break
    log_copy_of "$1" || LOG_COPY_REC=""
  done
  rm -f "$a"; rm -rf "$_SEAL_HOME/.reap"
}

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

# _log_plan <canonical log> -> _LOG_PLAN, the plan reader_log joins it to, at a place the run walk admits; 1 none.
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

_log_reader() { bionic_need reader.sh reader_main; }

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
