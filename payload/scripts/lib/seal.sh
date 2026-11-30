#!/bin/bash
# payload/scripts/lib/seal.sh — the seal: the record that vouches for a run's plan and log, kept where the project's
# own tools do not reach. It holds what was last vouched for (the plan's digest, the log's length and digest), never
# what was last seen; whether the run changed is worked out at each check, so a plan written back reads clean again.
#
#   seal_verify <plan>   prints one line and exits by it:
#         clean                                0  the plan and the log are what was vouched, or the tool's since
#         changed what=<plan|log> how=<how>    1  they are not
#         none                                 2  no seal stands for this plan
#         nohome                               3  the plan is in no git repository, so it has no seal
#         busy                                 75 the lock could not be had; nothing was read
#       <how> is `gone` or `changed` for the plan, and `gone`, `changed`, `shortened` or `added` (a line after the
#       whole vouched log that is not the tool's) for the log. SEAL_LINE holds the line and SEAL_LOG the seal's log. A
#       clean check moves the vouched length over the tool's lines and closes the run's open `seal:changed` ask.
#
#   seal_write [--vouch plan|run] <plan> <log>   under the lock. A run with no seal, or one of an earlier shape, is
#       sealed as it stands; `--vouch run` (the person's word) vouches for the run as it stands, `--vouch plan` (the
#       write hook's) for the plan alone when a note holds its bytes; with neither a standing seal is left. Exits: 0
#       written or left; 1 the plan is gone; 2 nothing sealed; 64 out of shape; 75 no lock. SEAL_WAS is `none` (the
#       cue to log the sealing as found), `stood` or `nohome`.
#
#   seal_tag <line>      SEAL_TAGGED, the line with its tag; rc 1 when the home has no key and none can be made.
#   seal_plan_of <log>   SEAL_OF, the plan of the seal naming that log, so a line to a run whose plan is gone is
#       still tagged.
#   seal_stands <plan>   takes no lock: a seal is replaced whole by one mv.
#   seal_vouched <plan>  under the lock, prints the log as vouched and the tool's lines after it whose tag holds; a
#       line written by hand is left out. 0 printed; 1 the vouched bytes no longer stand; 2 no seal; 3 no home; 75.
#   seal_owe_plan <plan> <cksum>  a note that a tool the write hook's before-arm admitted is about to write the plan
#       to bytes of that `cksum`: a check before the after-arm's seal reads those bytes as owed, and no others.
#
# The tag: each line the appender writes to a sealed run carries `seal=<nonce>.<crc>` before its `at=`, the nonce
# lib/root.sh's `bionic_id`, <crc> the `cksum` of the home's key and the line with `seal=<nonce>`, written in the
# line's own write. A line past the vouched length is the tool's when its tag holds and no earlier line carries it, so
# a copied line is caught. The key is `<home>/key`, owner-readable; whoever reads it can forge: a trail, not a lock.
#
# A note is `<seal file>.owed.<id>`, one line `plan|<cksum>`, made whole by one mv; the after-arm's seal pays it, a
# note no seal paid within a minute is dropped, and every note goes with the seal.
#
# The home is `<common git dir>/bionic-seal/` (lib/root.sh `git_common_dir` from the plan's directory), the same from
# every linked worktree and outside every tree. One file a run, `<plan basename>.<cksum of the plan path>.seal`:
#
#   seal/v2
#   plan=<canonical plan path>
#   plan_sum=<cksum of the plan as vouched: crc length>
#   log=<log path, its directory resolved>
#   log_len=<bytes vouched>                      0 for a log absent at the sealing
#   log_sum=<cksum crc of those bytes>
#
# A seal out of that shape, or naming another plan, is no seal. The lock is lib/slots.sh's `_slots_lock` over the
# home, held for the milliseconds of a check or a write; an append takes none. The plan path is canonical: its
# directory resolved with `pwd -P` while it exists, as the bind function stores it. Sourcing prints nothing; bash 3.2.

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

seal_tag() {  # <line> -> SEAL_TAGGED; the home of the last seal placed in this shell
  local head n crc
  SEAL_TAGGED=""
  case "${1:-}" in *'|at='*) ;; *) return 1 ;; esac
  _seal_key && bionic_id || return 1
  head="${1%|at=*}"; n="$BIONIC_ID"
  crc="$(printf '%s\n%s|seal=%s|at=%s\n' "$_SEAL_KEY" "$head" "$n" "${1##*|at=}" | cksum)"
  SEAL_TAGGED="$head|seal=$n.${crc%% *}|at=${1##*|at=}"
}

# _seal_tail <log len> -> the lines past the vouched length, up to <log len>, judged: _SEAL_OK holds each one whose
# tag holds, _SEAL_ASKED is 1 when the run's `seal:changed` ask is open at the log's end; rc 0 when every line holds.
# Three programs whatever the count: one read of the log, one `cksum` of every tag's text, one removal.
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

# _seal_check — the run against the seal just read: _SEAL_LINE, rc 0 clean, rc 1 changed. _SEAL_GROWN is the log's
# `<len> <crc>` when it is clean and longer than vouched.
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

# _seal_owed <cksum> — 0 when a note standing for the seal just read holds the plan's digest as it is now; the note is
# added to _SEAL_PAID. No note, no fork.
_seal_owed() {
  local used
  set -- "$1" "$_SEAL_FILE".owed.*
  [ -f "$2" ] || return 1
  used="$(LC_ALL=C awk -v w="plan|$1" '$0 "" == w { print FILENAME; exit }' "${@:2}" 2>/dev/null)"
  [ -n "$used" ] || return 1
  _SEAL_PAID="$_SEAL_PAID$used
"
}

seal_owe_plan() {  # <plan> <cksum: crc length> -> 0 the note left, 1 not, 2 no home, 64 out of shape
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
  # The note's own name is final, never a scratch one, so it carries an id (lib/root.sh `bionic_id`) and not a create.
  { bionic_id && printf 'plan|%s\n' "$1" >| "$tmp" && mv -f "$tmp" "$_SEAL_FILE.owed.$BIONIC_ID"; } 2>/dev/null || { rm -f "$tmp"; return 1; }
}

# _seal_settle [all] — after a seal is written, under the lock: the notes it paid go, every note with `all` (the
# person's word covers the run as it stands), and any note no seal paid in a minute.
_seal_settle() {
  local f
  set -- "$1" "$_SEAL_FILE".owed.*
  [ -f "$2" ] || return 0
  if [ "$1" = all ]; then shift; rm -f "$@"; return 0; fi
  while IFS= read -r f; do [ -z "$f" ] || rm -f "$f"; done <<< "$_SEAL_PAID"
  find "$_SEAL_HOME" -maxdepth 1 -name "${_SEAL_FILE##*/}.owed.*" -mmin +1 -exec rm -f {} + 2>/dev/null
}

seal_verify() {  # <plan> -> one line: clean | changed what= how= | none | nohome | busy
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
  # An open ask keeps its lines unvouched until it is closed, so the check that closes it is the one that reads it.
  [ -z "$_SEAL_GROWN" ] || [ -n "$_SEAL_ASKED" ] || _seal_put "$_S_PLAN_SUM" "$_S_LOG" "${_SEAL_GROWN%% *}" "${_SEAL_GROWN##* }" || :
  _seal_unlock
  [ "$rc" -ne 0 ] || [ -z "$_SEAL_ASKED" ] || ! bionic_need owed.sh owed_close \
    || OWED_PLAN="$_SEAL_PLAN" OWED_ROOT="${_SEAL_PLAN%/.bionic/docs/*}" owed_close seal:changed "the run matches its seal again" >/dev/null 2>&1
  SEAL_LINE="$_SEAL_LINE" SEAL_LOG="$_S_LOG"
  printf '%s\n' "$_SEAL_LINE"
  return "$rc"
}

seal_write() {  # [--vouch plan|run] <plan> <log> -> 0 written or left, 1 a gone plan, 2 nothing sealed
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
    # Only bytes a note holds are vouched, and the note is paid with its seal: left standing, it would read those
    # bytes as the tool's again once a later write had moved the plan on.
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

seal_stands() {  # <plan> -> 0 a seal stands, 1 none, 2 no home
  [ -n "${1:-}" ] || return 64
  _seal_place "$1" || return 2
  _seal_read "$_SEAL_FILE" || return 1
}

seal_vouched() {  # <plan> -> the log as vouched for and the tool's lines after it, on stdout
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

# ─── The binding: which plan a session is bound to, kept in the seal's home ───
#
# The engaged file in the project's state folder is where any tool can remove or rewrite it, so the binding is also
# recorded here, and lib/run.sh `session_plan` believes this record over that file. lib/binding.sh `bind_plan` is its
# one writer, `none` included. A session with no record is answered from its engaged file.
#
#   seal_binding_put  <root> <sid> <plan|none>  0 written · 1 not written · 2 no home · 64 out of shape
#   seal_binding_get  <root> <sid>              the plan or `none` on stdout, 0; 1 when no record stands
#   seal_binding_drop <root> <sid>              0 removed or none stood · 1 not removed · 2 no home
#   seal_binding_warm <root>                    resolves the root's home once, in the caller's shell
#
# One file a session and state folder, `<home>/<sid>.<cksum of the state folder, crc-length>.binding`:
#
#   binding/v1
#   session=<sid>
#   state=<the root's .bionic, symlinks resolved>
#   plan=<canonical plan path | none>
#
# Keyed by the resolved state folder, not the root's spelling: a writer's tree links its `.bionic` to the main
# checkout's, so every linked tree reads one record, and a dispatched agent carrying its parent's session id is
# answered on its parent's run. A record out of shape, or naming another session or state folder, is no record.
# No lock: each record has one writer at a time and is moved into place whole. `git_common_dir` is a fork, so the
# last root's answer is kept in _SB_ROOT/_SB_COMMON/_SB_STATE/_SB_SUM, filled by `seal_binding_warm` in the caller.

seal_binding_warm() {  # <root> -> 0 when the root has a home; the cache filled in this shell
  local root="${1:-}" c s sum=""
  [ -n "$root" ] || return 1
  # Only a found home that still stands is kept: a root asked before its repository exists is asked again.
  [ "${_SB_ROOT:-}" = "$root" ] && [ -n "${_SB_COMMON:-}" ] && [ -d "$_SB_COMMON" ] && return 0
  # The root's walk asked git for this directory's common one already (lib/root.sh `_bionic_root_start`).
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

seal_binding_put() {  # <root> <sid> <plan|none>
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

seal_binding_get() {  # <root> <sid>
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

seal_binding_drop() {  # <root> <sid>
  _seal_binding_place "${1:-}" "${2:-}" || return 2
  [ -e "$_SB_FILE" ] || [ -L "$_SB_FILE" ] || return 0
  rm -f "$_SB_FILE" 2>/dev/null
}
