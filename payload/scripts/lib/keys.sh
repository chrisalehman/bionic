#!/bin/bash
# keys.sh — the run's step and state beside its log, `<copy>.keys`, so the per-call checks read them with no
# program. The log is the truth: the file is mended from each fold and moves with a key event under the home's lock.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac

# A key is admitted only when run_open, which every tool call reaches, reads it (bash 3.2, ADR-001).
KEYS_LIST="step state"

_KEYS_FILE=""; _KEYS_HOME=""; _KEYS_SEEN=""; KEYS_STEP=""; KEYS_STATE=""

# keys_at <log> -> _KEYS_FILE, _KEYS_HOME; 1 when the home holds no log of it, so a dropped run leaves no file.
keys_at() {
  _KEYS_FILE="" _KEYS_HOME=""
  [ -n "${1:-}" ] && bionic_need log.sh _log_copy_place && _log_copy_place "$1" 2>/dev/null && [ -f "$_LC_COPY" ] || return 1
  _KEYS_HOME="$_LC_HOME" _KEYS_FILE="${_LC_COPY%.log}.keys"
}

# keys_read <file> -> 0 with KEYS_STEP, KEYS_STATE when whole, else 1; its bytes in _KEYS_SEEN for keys_mend.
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

# keys_split <reader's step answer> -> KEYS_STEP, KEYS_STATE; 1 with no state.
keys_split() {
  bionic_need fields.sh line_field_v || return 1
  line_field_v KEYS_STEP "${1:-}" n
  line_field_v KEYS_STATE "${1:-}" state && [ -n "$KEYS_STATE" ]
}

# keys_write <step> <state> -> the file, renamed in whole, under the caller's lock. A run with no log keeps none.
keys_write() {
  case "${2:-}" in
    open|delivered|abandoned) ;;
    *) rm -f "$_KEYS_FILE"; return 0 ;;
  esac
  bionic_need root.sh bionic_new && bionic_new "$_KEYS_HOME/.keys" || return 1
  printf 'step=%s\nstate=%s\n' "$1" "$2" >| "$BIONIC_NEW" && mv -f "$BIONIC_NEW" "$_KEYS_FILE" || { rm -f "$BIONIC_NEW"; return 1; }
}

# The home's lock, the one log_copy_drop takes.
keys_lock() {
  [ -n "$_KEYS_HOME" ] || return 1
  [ -d "$_KEYS_HOME" ] || mkdir -p "$_KEYS_HOME" 2>/dev/null || return 1
  bionic_need slots.sh _slots_lock && _slots_lock "$_KEYS_HOME"
}
keys_unlock() { [ -z "$_KEYS_HOME" ] || rm -rf "$_KEYS_HOME/.reap"; }

# keys_mend <step> <state> -> the file made to say the fold's values. A file changed since the read before the fold
# holds a newer key event's keys, so it stands.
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

# keys_apply <lines put> -> the file moved by their key events, by the reader's rule; an abandon stands for good. A file
# not whole is dropped, to be made again from the log. The caller holds the lock.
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
