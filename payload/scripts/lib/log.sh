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
# THE SEAL (lib/seal.sh). A line for a sealed run's log carries its `seal_tag`, made before the write. An
# open run found with no seal of this version is sealed first, with one `hand` line `what=seal`, except
# under a dry call (BIONIC_DRY_STEP); a log no plan names takes its line untagged.
#
# bash 3.2 (ADR-001).

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need line.sh line_event
bionic_need worktree.sh _wt_proofs_put
bionic_need seal.sh seal_write

LOG_TYPES=" ready candidate verdict published returned stalled standing admitted void run walk step approval"
LOG_TYPES="${LOG_TYPES} proof finding waiver decision order bind handoff dispatch tree born ask stop debt abandon cancel hand drop ruling batch drain "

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

LOG_SEALED_WHY="no seal of this version stood for this open run, so it was sealed as it was found"

_log_put() {  # <log> <line> -> 0 appended, 1 not; inside the seal when the log is a run's
  local rc _PROOF_OWN="" _LOG_PUT_TEXT="$2"
  ! declare -F _proof_own_pre >/dev/null || _proof_own_pre "$@"
  _log_put_line "$@"; rc=$?
  _log_moved
  [ "$rc" -ne 0 ] || [ -z "$_PROOF_OWN" ] || _proof_own_post "$1" "$_LOG_PUT_TEXT"
  return "$rc"
}
_log_put_line() {
  local log plan
  log="$(_seal_canon "$1")"
  # A run whose plan is gone is still the seal's: its log is the one the seal names.
  if _log_plan "$log"; then plan="$_LOG_PLAN"; elif seal_plan_of "$log"; then plan="$SEAL_OF"; else _wt_proofs_put "$1" "$2"; return; fi
  seal_stands "$plan"
  case "$?" in
    0) ;;
    1) if [ -n "${BIONIC_DRY_STEP:-}" ] || ! _log_open "$plan"; then _wt_proofs_put "$1" "$2"; return; fi
       seal_write "$plan" "$log"
       if [ "$SEAL_WAS" = none ] && [ "$(_seal_canon "$(line_log "$plan" 2>/dev/null)")" = "$log" ]; then
         line_hand_event "$plan" seal "$LOG_SEALED_WHY" >/dev/null 2>&1
       fi ;;
    *) _wt_proofs_put "$1" "$2"; return ;;
  esac
  seal_tag "$2" && _LOG_PUT_TEXT="$SEAL_TAGGED"
  _wt_proofs_put "$1" "$_LOG_PUT_TEXT"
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
