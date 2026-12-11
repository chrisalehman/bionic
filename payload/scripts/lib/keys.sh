#!/bin/bash
# payload/scripts/lib/keys.sh — the run's two keys, kept beside its log so the checks that run on every tool call answer
# whether the run is open with the shell's own `read` and no program: `<copy>.keys`, where <copy> is the home's log less
# `.log` (lib/log.sh `_log_copy_place`), whole as
#
#     step=<n, a sub-step letter kept, or nothing when no step stands>
#     state=open|delivered|abandoned
#
# The log stays the only truth: a missing or unreadable file is made again from it, a file that disagrees with it is
# rewritten by the next command that folds it (`keys_mend`), and a key event's line and the file change under the home's
# lock (lib/log.sh `_log_put`, `keys_apply`). A run with no log (`unlogged`) has no file, so its first line cannot leave
# a stale one. Every write is a temporary file and a rename, under the lock lib/slots.sh `_slots_lock` takes on the home.
#
# A key is admitted only when a check that runs on every tool call reads it: lib/run.sh `run_open`, reached by the Write
# wall, the permission answer and the dispatch wall. tests/run-keys.test.sh sets KEYS_LIST against what it reads.
#
# bash 3.2 (ADR-001).

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac

KEYS_LIST="step state"

_KEYS_FILE=""; _KEYS_HOME=""; _KEYS_SEEN=""; KEYS_STEP=""; KEYS_STATE=""

# keys_at <log> -> _KEYS_FILE and _KEYS_HOME for the run whose log it is; 1 when its log is not in the home. The file
# stands only beside the home's log: a run closed and dropped, or one whose log is still at its address, keeps none, so
# nothing is left in the home once its log is gone from it, and its state is read from the log.
keys_at() {
  _KEYS_FILE="" _KEYS_HOME=""
  [ -n "${1:-}" ] && bionic_need log.sh _log_copy_place && _log_copy_place "$1" 2>/dev/null && [ -f "$_LC_COPY" ] || return 1
  _KEYS_HOME="$_LC_HOME" _KEYS_FILE="${_LC_COPY%.log}.keys"
}

# keys_read <file> -> 0 with KEYS_STEP and KEYS_STATE when the file is whole; 1 when missing, unreadable or out of
# shape. Its bytes as read are kept in _KEYS_SEEN either way ("" for none), for `keys_mend` to compare against.
keys_read() {
  local c="" s t
  KEYS_STEP="" KEYS_STATE="" _KEYS_SEEN=""
  [ -z "${BIONIC_COUNT:-}" ] || printf 'keys keys_read\n' 2>/dev/null >>"$BIONIC_COUNT" || :
  [ -f "${1:-}" ] || return 1
  { IFS= read -r -d '' c < "$1"; } 2>/dev/null
  _KEYS_SEEN="$c"
  case "$c" in "step="*$'\n'"state="*$'\n') ;; *) return 1 ;; esac
  s="${c#step=}"; s="${s%%$'\n'*}"; t="${c#*$'\n'state=}"; t="${t%$'\n'}"
  case "$t" in open|delivered|abandoned) ;; *) return 1 ;; esac
  case "${s%[ab]}" in *[!0-9]*) return 1 ;; esac
  KEYS_STEP="$s" KEYS_STATE="$t"
}

# keys_split <step answer> -> KEYS_STEP and KEYS_STATE from the reader's step answer (`n=<n>` when one stands, its own
# fields, `state=<state>`), as lib/proof.sh `proof_step_held` and lib/reader.sh `reader_v_step` give it; 1 with no state.
keys_split() {
  bionic_need fields.sh line_field_v || return 1
  line_field_v KEYS_STEP "${1:-}" n
  line_field_v KEYS_STATE "${1:-}" state && [ -n "$KEYS_STATE" ]
}

# keys_write <step> <state> -> _KEYS_FILE holds them, whole, through a temporary file and a rename; a run with no log
# has no file. The caller holds the lock.
keys_write() {
  case "${2:-}" in
    open|delivered|abandoned) ;;
    *) rm -f "$_KEYS_FILE"; return 0 ;;
  esac
  bionic_need root.sh bionic_new && bionic_new "$_KEYS_HOME/.keys" || return 1
  printf 'step=%s\nstate=%s\n' "$1" "$2" >| "$BIONIC_NEW" && mv -f "$BIONIC_NEW" "$_KEYS_FILE" || { rm -f "$BIONIC_NEW"; return 1; }
}

# keys_lock / keys_unlock -> the home's lock (lib/slots.sh), the one lib/log.sh `log_copy_drop` takes; 1 not had.
keys_lock() {
  [ -n "$_KEYS_HOME" ] || return 1
  [ -d "$_KEYS_HOME" ] || mkdir -p "$_KEYS_HOME" 2>/dev/null || return 1
  bionic_need slots.sh _slots_lock && _slots_lock "$_KEYS_HOME"
}
keys_unlock() { [ -z "$_KEYS_HOME" ] || rm -rf "$_KEYS_HOME/.reap"; }

# keys_mend <step> <state> -> the file at _KEYS_FILE made to say the fold's step and state when it says otherwise. A
# file that changed since `keys_read` took _KEYS_SEEN was written by a key event after the fold read the log, so it
# stands. Taken before the fold, that read is what keeps a slower fold from writing over a newer line's keys.
keys_mend() {
  local seen="$_KEYS_SEEN"
  [ -n "$_KEYS_FILE" ] || return 0
  case "${2:-}" in open|delivered|abandoned) ;; *) [ -e "$_KEYS_FILE" ] || return 0 ;; esac
  keys_read "$_KEYS_FILE" && [ "$KEYS_STEP" = "${1:-}" ] && [ "$KEYS_STATE" = "${2:-}" ] && return 0
  keys_lock || return 1
  keys_read "$_KEYS_FILE"
  [ "$_KEYS_SEEN" != "$seen" ] || keys_write "${1:-}" "${2:-}"
  keys_unlock
  _KEYS_SEEN="$seen"
}

# keys_apply <lines put> -> the file moved by the key events among the lines, in their order: a step sets the step and,
# unless the run was abandoned, the state by the reader's own rule; an abandon abandons for good. A file not whole
# before is dropped, for the next read to make again from the log. The caller holds the lock and has appended the lines.
keys_apply() {
  local READER_STEP _READER_HOT_STEP _READER_HOT_GONE _READER_HOT_KEYS n s
  if ! keys_read "$_KEYS_FILE" || ! bionic_need reader.sh _reader_hot_walk; then rm -f "$_KEYS_FILE"; return 0; fi
  n="$KEYS_STEP" s="$KEYS_STATE"
  _reader_hot_walk "${1:-}"
  [ "$s" != abandoned ] || _READER_HOT_GONE=1
  if [ -n "$_READER_HOT_STEP" ]; then
    reader_v_step "" && keys_split "$READER_STEP" || { rm -f "$_KEYS_FILE"; return 0; }
    n="$KEYS_STEP" s="$KEYS_STATE"
  elif [ -n "$_READER_HOT_GONE" ]; then
    s=abandoned
  fi
  keys_write "$n" "$s"
}
