#!/bin/bash
# payload/scripts/lib/seal.sh — the seal: what was last vouched for of a run's plan and log, never what was last seen,
# kept where the project's tools do not reach, so a plan written back reads clean again. Bash 3.2.
#
# The home is `<common git dir>/bionic-seal/`, the same from every worktree. One file a run,
# `<plan basename>.<cksum of the plan path>.seal`; out of this shape, or naming another plan, it is no seal:
#
#   seal/v2
#   plan=<canonical plan path>
#   plan_sum=<cksum of the plan as vouched: crc length>
#   log=<log path, its directory resolved>
#   log_len=<bytes vouched>                      0 for a log absent at the sealing
#   log_sum=<cksum crc of those bytes>
#
# The tag: each line appended to a sealed run carries `seal=<nonce>.<crc>` before `at=`, <crc> the `cksum` of the
# home's key and the line with `seal=<nonce>`. A line past the vouched length is the tool's when its tag holds and no
# earlier line carries it. Whoever reads `<home>/key` can forge: a trail, not a lock.
#
# A note is `<seal file>.owed.<id>`, one line `plan|<cksum>`; the after-arm's seal pays it, and one unpaid for a minute
# is dropped. The lock is lib/slots.sh `_slots_lock` over the home, for a check or a write; an append takes none.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need root.sh git_common_dir
bionic_need slots.sh _slots_lock

SEAL_HOME_NAME=bionic-seal
_SEAL_EMPTY=4294967295   # POSIX cksum's crc of no bytes: the digest of a log sealed absent or empty

_seal_canon() {  # <path> -> absolute, its directory symlink-resolved when that directory exists
  local p="$1" d
  case "$p" in /*) ;; *) p="$PWD/$p" ;; esac
  d="${p%/*}"
  if [ -n "$d" ] && [ -d "$d" ] && ! _bionic_root_phys "$d"; then
    d="$(cd "$d" 2>/dev/null && pwd -P)" || d="${p%/*}"
  fi
  printf '%s/%s' "${d%/}" "${p##*/}"
}

_seal_place() {  # <plan> -> _SEAL_PLAN, _SEAL_HOME, _SEAL_FILE; rc 1 when the plan has no home
  local c sum
  _SEAL_PLAN="$(_seal_canon "$1")"
  c="$(git_common_dir "${_SEAL_PLAN%/*}")" || return 1
  _SEAL_HOME="$c/$SEAL_HOME_NAME"
  sum="$(printf '%s' "$_SEAL_PLAN" | cksum)"
  _SEAL_FILE="$_SEAL_HOME/${_SEAL_PLAN##*/}.${sum// /-}.seal"
}

_seal_lock() { _slots_lock "$_SEAL_HOME"; }
_seal_unlock() { rm -rf "$_SEAL_HOME/.reap"; }

_seal_read() {  # <seal file> -> the _S_* fields; rc 1 when it is absent, out of shape, or another plan's
  local l head=""
  _S_PLAN="" _S_PLAN_SUM="" _S_LOG="" _S_LOG_LEN="" _S_LOG_SUM=""
  [ -f "$1" ] || return 1
  while IFS= read -r l; do
    case "$l" in
      seal/v2)    head=1 ;;
      plan=*)     _S_PLAN="${l#plan=}" ;;
      plan_sum=*) _S_PLAN_SUM="${l#plan_sum=}" ;;
      log=*)      _S_LOG="${l#log=}" ;;
      log_len=*)  _S_LOG_LEN="${l#log_len=}" ;;
      log_sum=*)  _S_LOG_SUM="${l#log_sum=}" ;;
    esac
  done < "$1"
  [ -n "$head" ] && [ "$_S_PLAN" = "$_SEAL_PLAN" ] && [ -n "$_S_LOG" ] || return 1
  case "$_S_LOG_LEN" in ''|*[!0-9]*) return 1 ;; esac
}

_seal_put() {  # <plan sum> <log> <log len> <log crc> -> the seal written whole by one mv; rc 2 when it cannot be
  local tmp
  bionic_need root.sh bionic_new && bionic_new "$_SEAL_HOME/.new" || return 2
  tmp="$BIONIC_NEW"
  if ! printf 'seal/v2\nplan=%s\nplan_sum=%s\nlog=%s\nlog_len=%s\nlog_sum=%s\n' "$_SEAL_PLAN" "$@" >| "$tmp" 2>/dev/null \
     || ! mv -f "$tmp" "$_SEAL_FILE" 2>/dev/null; then
    rm -f "$tmp"; return 2
  fi
}

_seal_key() {  # -> _SEAL_KEY, the home's key, made when there is none; rc 1 when it can be neither read nor made
  local k=""
  [ "${_SEAL_KEY_HOME:-}" != "$_SEAL_HOME" ] || [ -z "${_SEAL_KEY:-}" ] || return 0
  { IFS= read -r k < "$_SEAL_HOME/key"; } 2>/dev/null
  if [ -z "$k" ]; then
    k="$(od -An -N16 -tx1 /dev/urandom 2>/dev/null)"; k="${k//[!0-9a-f]/}"
    [ -n "$k" ] && bionic_need root.sh bionic_new || return 1
    # Made aside and linked in, so of two makers one key stands and both read it.
    ( umask 077 && bionic_new "$_SEAL_HOME/.new" && printf '%s\n' "$k" >| "$BIONIC_NEW" && ln "$BIONIC_NEW" "$_SEAL_HOME/key"
      rm -f "$BIONIC_NEW" ) 2>/dev/null
    k=""; { IFS= read -r k < "$_SEAL_HOME/key"; } 2>/dev/null
    [ -n "$k" ] || return 1
  fi
  _SEAL_KEY="$k" _SEAL_KEY_HOME="$_SEAL_HOME"
}

seal_tag() {  # <line> -> SEAL_TAGGED; rc 1 when no key can be read or made
  local head n crc
  SEAL_TAGGED=""
  case "${1:-}" in *'|at='*) ;; *) return 1 ;; esac
  _seal_key && bionic_id || return 1
  head="${1%|at=*}"; n="$BIONIC_ID"
  crc="$(printf '%s\n%s|seal=%s|at=%s\n' "$_SEAL_KEY" "$head" "$n" "${1##*|at=}" | cksum)"
  SEAL_TAGGED="$head|seal=$n.${crc%% *}|at=${1##*|at=}"
}

# _seal_tail <log len> -> rc 0 when every line past the vouched length holds its tag; _SEAL_OK the lines that do,
# _SEAL_ASKED 1 when the run's `seal:changed` ask is open. Three programs whatever the count.
_seal_tail() {
  local to="$1" d k n c b i=0 bad="" want="" got g
  _SEAL_OK="" _SEAL_ASKED=""
  _seal_key && bionic_need root.sh bionic_new || return 1
  d="$(umask 077 && bionic_new "${TMPDIR:-/tmp}/bionic-seal" dir && printf '%s' "$BIONIC_NEW")" || return 1
  set --
  while IFS= read -r k; do
    case "$k" in
      A) _SEAL_ASKED=1 ;;
      T\ *) IFS= read -r b || break; i=$((i + 1)); n="${k#T }"; c="${n#* }"; n="${n% *}"
            printf '%s\n%s\n' "$_SEAL_KEY" "$b" > "$d/$i" || bad=1
            set -- "$@" "$d/$i"; want="$want$c "; _SEAL_T[$i]="${b/"|seal=$n|"/|seal=$n.$c|}" ;;
      *) bad=1 ;;
    esac
  done < <(LC_ALL=C awk -v from="$_S_LOG_LEN" -v to="$to" '
    { s = off; off += length($0) + 1 }
    s >= to { exit }
    { t = ""; if (match($0, /\|seal=[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+\|/)) t = substr($0, RSTART + 6, RLENGTH - 7)
      if (index($0, "|ev=ask|key=seal:changed|")) { if (index($0, "|reply=")) a = 0; else if (index($0, "|title=")) a = 1 } }
    s < from { if (s + length($0) > from) print "B"; if (t != "") seen[t] = 1; next }
    t == "" || (t in seen) || off > to { print "B"; if (t != "") seen[t] = 1; next }
    { seen[t] = 1; n = t; sub(/\.[0-9]+$/, "", n); b = $0; sub(/\|seal=[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+\|/, "|seal=" n "|", b)
      print "T " n " " substr(t, length(n) + 2); print b }
    END { if (a) print "A" }' "$_S_LOG" 2>/dev/null)
  got=""; [ "$#" -eq 0 ] || got="$(cksum "$@" 2>/dev/null)"
  rm -rf "$d"
  i=0
  [ "$#" -eq 0 ] || while read -r g _; do
    i=$((i + 1)); c="${want%% *}"; want="${want#* }"
    if [ "$g" = "$c" ]; then _SEAL_OK="$_SEAL_OK${_SEAL_T[$i]}"$'\n'; else bad=1; fi
  done <<< "$got"
  [ "$i" -eq "$#" ] && [ -z "$bad" ]
}

# _seal_check -> _SEAL_LINE; rc 0 clean, 1 changed. _SEAL_GROWN `<len> <crc>` when clean and longer than vouched.
_seal_check() {
  local cur len crc pre
  _SEAL_LINE=clean _SEAL_PAID="" _SEAL_GROWN="" _SEAL_ASKED=""
  if [ ! -f "$_S_PLAN" ]; then _SEAL_LINE="changed what=plan how=gone"; return 1; fi
  cur="$(cksum < "$_S_PLAN")"
  if [ "$cur" != "$_S_PLAN_SUM" ] && ! _seal_owed "$cur"; then _SEAL_LINE="changed what=plan how=changed"; return 1; fi
  if [ -f "$_S_LOG" ]; then
    cur="$(cksum < "$_S_LOG")"; crc="${cur%% *}"; len="${cur##* }"
  elif [ "$_S_LOG_LEN" -gt 0 ]; then
    _SEAL_LINE="changed what=log how=gone"; return 1
  else
    return 0
  fi
  if [ "$len" -lt "$_S_LOG_LEN" ]; then _SEAL_LINE="changed what=log how=shortened"; return 1; fi
  if [ "$len" -eq "$_S_LOG_LEN" ]; then
    [ "$crc" = "$_S_LOG_SUM" ] || { _SEAL_LINE="changed what=log how=changed"; return 1; }
    return 0
  fi
  pre="$_SEAL_EMPTY"
  [ "$_S_LOG_LEN" -eq 0 ] || pre="$(head -c "$_S_LOG_LEN" < "$_S_LOG" | cksum)"
  if [ "${pre%% *}" != "$_S_LOG_SUM" ]; then _SEAL_LINE="changed what=log how=changed"; return 1; fi
  _seal_tail "$len" || { _SEAL_LINE="changed what=log how=added"; return 1; }
  _SEAL_GROWN="$len $crc"
}

# _seal_owed <cksum> -> 0 when a standing note holds that digest, the note added to _SEAL_PAID. No note, no fork.
_seal_owed() {
  local used
  set -- "$1" "$_SEAL_FILE".owed.*
  [ -f "$2" ] || return 1
  used="$(LC_ALL=C awk -v w="plan|$1" '$0 "" == w { print FILENAME; exit }' "${@:2}" 2>/dev/null)"
  [ -n "$used" ] || return 1
  _SEAL_PAID="$_SEAL_PAID$used
"
}

# seal_owe_plan <plan> <cksum: crc length> -> 0 a note left that a tool the write hook admitted will write the plan to
# those bytes, which a check then reads as owed; 1 not left, 2 no home, 64 out of shape.
seal_owe_plan() {
  [ -n "${1:-}" ] || return 64
  case "${2:-}" in [0-9]*' '[0-9]*) ;; *) return 64 ;; esac
  case "$2" in *[!0-9\ ]*|*' '*' '*) return 64 ;; esac
  _seal_place "$1" && mkdir -p "$_SEAL_HOME" 2>/dev/null || return 2
  _seal_note "$2"
}

_seal_note() {  # <cksum> -> a plan note beside _SEAL_FILE, made whole by one mv
  local tmp
  bionic_need root.sh bionic_new && bionic_new "$_SEAL_HOME/.new" || return 1
  tmp="$BIONIC_NEW"
  # The note's name is final, so it carries an id, not a create.
  { bionic_id && printf 'plan|%s\n' "$1" >| "$tmp" && mv -f "$tmp" "$_SEAL_FILE.owed.$BIONIC_ID"; } 2>/dev/null || { rm -f "$tmp"; return 1; }
}

# _seal_settle [all] -> under the lock, the paid notes removed, every note with `all`, and any unpaid for a minute.
_seal_settle() {
  local f
  set -- "$1" "$_SEAL_FILE".owed.*
  [ -f "$2" ] || return 0
  if [ "$1" = all ]; then shift; rm -f "$@"; return 0; fi
  while IFS= read -r f; do [ -z "$f" ] || rm -f "$f"; done <<< "$_SEAL_PAID"
  find "$_SEAL_HOME" -maxdepth 1 -name "${_SEAL_FILE##*/}.owed.*" -mmin +1 -exec rm -f {} + 2>/dev/null
}

# seal_verify <plan> -> one line, also SEAL_LINE, SEAL_LOG the seal's log: clean 0 (the vouched length moves over the
# tool's lines and the open `seal:changed` ask closes) · changed what=<plan|log> how=<how> 1 · none 2 · nohome 3 ·
# busy 75. <how>: gone or changed for the plan; gone, changed, shortened or added for the log.
seal_verify() {
  local rc
  SEAL_LINE="" SEAL_LOG=""
  [ -n "${1:-}" ] || return 64
  _seal_place "$1" || { SEAL_LINE=nohome; printf 'nohome\n'; return 3; }
  [ -f "$_SEAL_FILE" ] || { SEAL_LINE=none; printf 'none\n'; return 2; }
  _seal_lock || { SEAL_LINE=busy; printf 'busy\n'; return 75; }
  if ! _seal_read "$_SEAL_FILE"; then
    _seal_unlock; SEAL_LINE=none; printf 'none\n'; return 2
  fi
  _seal_check; rc=$?
  # An open ask keeps its lines unvouched, so the check that closes it reads them.
  [ -z "$_SEAL_GROWN" ] || [ -n "$_SEAL_ASKED" ] || _seal_put "$_S_PLAN_SUM" "$_S_LOG" "${_SEAL_GROWN%% *}" "${_SEAL_GROWN##* }" || :
  _seal_unlock
  [ "$rc" -ne 0 ] || [ -z "$_SEAL_ASKED" ] || ! bionic_need owed.sh owed_close \
    || OWED_PLAN="$_SEAL_PLAN" OWED_ROOT="${_SEAL_PLAN%/.bionic/docs/*}" owed_close seal:changed "the run matches its seal again" >/dev/null 2>&1
  SEAL_LINE="$_SEAL_LINE" SEAL_LOG="$_S_LOG"
  printf '%s\n' "$_SEAL_LINE"
  return "$rc"
}

# seal_write [--vouch plan|run] <plan> <log> -> 0 written or left, 1 plan gone, 2 nothing sealed, 64, 75 no lock. A run
# with no seal is sealed as it stands; `--vouch run` (the person's word) vouches the run, `--vouch plan` (the write
# hook) the plan when a note holds its bytes; neither leaves a standing seal. SEAL_WAS: none, stood or nohome.
seal_write() {
  local vouch="" plan log psum lsum llen lpath
  if [ "${1:-}" = --vouch ]; then
    [ "$#" -ge 2 ] || return 64
    vouch="$2"; shift 2
  fi
  case "$vouch" in ''|plan|run) ;; *) return 64 ;; esac
  plan="${1:-}"; log="${2:-}"
  [ -n "$plan" ] && [ -n "$log" ] || return 64
  case "$plan$log" in *$'\n'*) return 64 ;; esac
  SEAL_WAS="" _SEAL_PAID=""
  if ! _seal_place "$plan" || ! mkdir -p "$_SEAL_HOME" 2>/dev/null; then SEAL_WAS=nohome; return 2; fi
  _seal_lock || return 75
  if _seal_read "$_SEAL_FILE"; then
    SEAL_WAS=stood
    [ -n "$vouch" ] || { _seal_unlock; return 0; }
    [ -f "$_SEAL_PLAN" ] || { _seal_unlock; return 1; }
  else
    SEAL_WAS=none; vouch=run
    [ -f "$_SEAL_PLAN" ] || { _seal_unlock; return 2; }
  fi
  psum="$(cksum < "$_SEAL_PLAN")"
  if [ "$vouch" = plan ]; then
    # Only noted bytes are vouched, and the note is paid: left, it would read them as the tool's again later.
    _seal_owed "$psum" || psum="$_S_PLAN_SUM"
    lpath="$_S_LOG" llen="$_S_LOG_LEN" lsum="$_S_LOG_SUM"
  else
    lpath="$(_seal_canon "$log")"; llen=0; lsum="$_SEAL_EMPTY"
    if [ -f "$lpath" ]; then lsum="$(cksum < "$lpath")"; llen="${lsum##* }"; lsum="${lsum%% *}"; fi
  fi
  _seal_key || :
  _seal_put "$psum" "$lpath" "$llen" "$lsum" || { _seal_unlock; return 2; }
  _seal_settle "$([ "$vouch" = run ] && echo all)"
  _seal_unlock
}

seal_plan_of() {  # <canonical log> -> SEAL_OF; rc 1 when no seal in the log's home names it
  local c f l
  SEAL_OF=""
  c="$(git_common_dir "${1%/*}")" || return 1
  for f in "$c/$SEAL_HOME_NAME"/*.seal; do
    [ -f "$f" ] || continue
    while IFS= read -r l; do
      case "$l" in plan=*) SEAL_OF="${l#plan=}" ;; log=*) [ "${l#log=}" != "$1" ] || return 0; break ;; esac
    done < "$f"
  done
  SEAL_OF=""; return 1
}

seal_remove() {  # <plan> -> 0 removed or none stood, 2 no home, 75 the lock not had
  [ -n "${1:-}" ] || return 64
  _seal_place "$1" || return 2
  [ -f "$_SEAL_FILE" ] || return 0
  _seal_lock || return 75
  rm -f "$_SEAL_FILE" "$_SEAL_FILE".owed.*
  _seal_unlock
}

seal_stands() {  # <plan> -> 0 stands, 1 none, 2 no home; no lock, since a seal moves in whole
  [ -n "${1:-}" ] || return 64
  _seal_place "$1" || return 2
  _seal_read "$_SEAL_FILE" || return 1
}

seal_vouched() {  # <plan> -> the vouched log and the tool's tagged lines after it; 1 vouched bytes gone, 2, 3, 75
  local len pre
  [ -n "${1:-}" ] || return 64
  _seal_place "$1" || return 3
  [ -f "$_SEAL_FILE" ] || return 2
  _seal_lock || return 75
  _seal_read "$_SEAL_FILE" || { _seal_unlock; return 2; }
  len="$_S_LOG_LEN" pre="$_SEAL_EMPTY 0"
  [ "$len" -eq 0 ] || pre="$(head -c "$len" < "$_S_LOG" 2>/dev/null | cksum)"
  if [ "$pre" != "$_S_LOG_SUM $len" ]; then _seal_unlock; return 1; fi
  [ "$len" -eq 0 ] || head -c "$len" < "$_S_LOG"
  pre="$(wc -c < "$_S_LOG" 2>/dev/null)"; pre="${pre//[!0-9]/}"
  [ "${pre:-0}" -le "$len" ] || { _seal_tail "$pre"; printf '%s' "$_SEAL_OK"; }
  _seal_unlock
}

# ─── The binding: a session's plan, kept in the seal's home ───
#
# Any tool can rewrite the engaged file, so lib/run.sh `session_plan` believes this record over it; lib/binding.sh
# `bind_plan` is its one writer. One file a session and state folder, `<home>/<sid>.<cksum of the folder>.binding`:
#
#   binding/v1
#   session=<sid>
#   state=<the root's .bionic, symlinks resolved>
#   plan=<canonical plan path | none>
#
# Keyed by the resolved state folder, so every linked tree, and an agent carrying its parent's session id, reads one
# record. Out of shape, or another session's or folder's, it is no record. No lock: one writer, moved in whole.

seal_binding_warm() {  # <root> -> 0 when it has a home; _SB_* keep the answer in the caller's shell, as git forks
  local root="${1:-}" c s sum=""
  [ -n "$root" ] || return 1
  # Only a home that still stands is kept.
  [ "${_SB_ROOT:-}" = "$root" ] && [ -n "${_SB_COMMON:-}" ] && [ -d "$_SB_COMMON" ] && return 0
  # lib/root.sh `_bionic_root_start` may have asked git already.
  case "${_BIONIC_ROOT_GIT:-}" in "$root"$'\035'?*) c="${_BIONIC_ROOT_GIT#*$'\035'}"; [ -d "$c" ] || c="" ;; *) c="" ;; esac
  [ -n "$c" ] || c="$(git_common_dir "$root")" || c=""
  s="$(cd "$root/.bionic" 2>/dev/null && pwd -P)" \
    || s="$(cd "$root" 2>/dev/null && pwd -P)/.bionic" || s="$root/.bionic"
  [ -z "$c" ] || sum="$(printf '%s' "$s" | cksum)"
  _SB_ROOT="$root" _SB_COMMON="$c" _SB_STATE="$s" _SB_SUM="${sum// /-}"
  [ -n "$c" ]
}

_seal_binding_place() {  # <root> <sid> -> _SB_FILE (and the warm cache); 1 no home, 64 a sid out of shape
  case "${2:-}" in ''|unknown|*[!A-Za-z0-9_-]*) return 64 ;; esac
  seal_binding_warm "$1" || return 1
  _SB_FILE="$_SB_COMMON/$SEAL_HOME_NAME/$2.$_SB_SUM.binding"
}

seal_binding_put() {  # <root> <sid> <plan|none> -> 0 written, 1 not, 2 no home, 64 out of shape
  local value="${3:-}" tmp rc=0
  case "$value" in ''|*$'\n'*|*$'\r'*) return 64 ;; none|/*) ;; *) return 64 ;; esac
  _seal_binding_place "$1" "${2:-}" || { rc=$?; [ "$rc" -eq 64 ] && return 64; return 2; }
  mkdir -p "${_SB_FILE%/*}" 2>/dev/null || return 1
  bionic_need root.sh bionic_new && bionic_new "${_SB_FILE%/*}/.new" || return 1
  tmp="$BIONIC_NEW"
  if ! printf 'binding/v1\nsession=%s\nstate=%s\nplan=%s\n' "$2" "$_SB_STATE" "$value" >| "$tmp" 2>/dev/null \
     || ! mv -f "$tmp" "$_SB_FILE" 2>/dev/null; then
    rm -f "$tmp" 2>/dev/null; return 1
  fi
}

seal_binding_get() {  # <root> <sid> -> the plan or `none`, 0; 1 when no record stands
  local l head="" ses="" st="" plan="" have=""
  _seal_binding_place "${1:-}" "${2:-}" || return 1
  [ -f "$_SB_FILE" ] && [ ! -L "$_SB_FILE" ] || return 1
  while IFS= read -r l || [ -n "$l" ]; do
    case "$l" in
      binding/v1) head=1 ;;
      session=*)  ses="${l#session=}" ;;
      state=*)    st="${l#state=}" ;;
      plan=*)     plan="${l#plan=}"; have=1 ;;
    esac
  done < "$_SB_FILE"
  [ -n "$head" ] && [ -n "$have" ] && [ "$ses" = "$2" ] && [ "$st" = "$_SB_STATE" ] || return 1
  case "$plan" in none|/*) ;; *) return 1 ;; esac
  case "$plan" in *$'\r'*) return 1 ;; esac
  printf '%s\n' "$plan"
}

seal_binding_drop() {  # <root> <sid> -> 0 removed or none stood, 1 not removed, 2 no home
  _seal_binding_place "${1:-}" "${2:-}" || return 2
  [ -e "$_SB_FILE" ] || [ -L "$_SB_FILE" ] || return 0
  rm -f "$_SB_FILE" 2>/dev/null
}
