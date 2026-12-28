#!/bin/bash
# payload/scripts/lib/context.sh — the one context preamble of every hook. bionic_context sets eight values:
#   BIONIC_INPUT     the payload, read from stdin once; a value a hook already set is adopted (`+x`, not `-n`)
#   BIONIC_CWD       $CLAUDE_PROJECT_DIR when it lies in a project, else the payload's `.cwd`, else `pwd`
#   BIONIC_ROOT      project_root "$BIONIC_CWD"
#   BIONIC_SID       the session id, empty unless it is [A-Za-z0-9_-]+
#   BIONIC_ENGAGED   0 or 1
#   BIONIC_RUN_WORD  bound-open | bound-closed | bound-unreadable | fallback | none, or `unset` unless the
#                    caller set BIONIC_CONTEXT_WANT_RUN=1
#   BIONIC_RUN_PLAN  the plan the verdict names, else empty
#   BIONIC_WORKTREE  the linked worktree the root was mapped from, else empty
# It returns 1 when the session cannot be identified (no root, no id, a bad id), else 0; callers spell
# `bionic_context || exit 0`. Engagement and the verdict are values, never exits, because each caller acts on
# them its own way. Silent when sourced; loads its own libraries; no dirname or basename, so it loads on a
# machine without coreutils.
#
# [WALL: tests/context.test.sh]

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need root.sh project_root
bionic_need session.sh session_id
bionic_need run.sh session_run

# bionic_jq <path> -> that field of BIONIC_INPUT, or empty (`// empty`, jq's errors dropped). The roster's
# fields come from one jq that bionic_context runs in the hook's own shell, since a fill inside `$( )` dies
# with it; a cache that failed its sentinel is never read, so every read falls back to a fork.
# `.tool_input.command` is not in the roster: it carries newlines.
_BIONIC_JQ_STATE=""
_BIONIC_JQ_END="__bionic_jq_end__"

# s() is `<expr> // empty`; the three bare entries are spelled as their callers ask them.
_bionic_jq_fill() {
  local _out _rest _line
  _BIONIC_JQ_STATE=bad
  [ -n "${BIONIC_INPUT:-}" ] || return 1
  _out=$(printf '%s' "$BIONIC_INPUT" | jq -r '
    def s(f): (try f catch null) as $v
      | if ($v == null or $v == false) then "" else ($v | tostring) end;
    s(.cwd),
    s(.session_id),
    s(.hook_event_name),
    s(.tool_name),
    s(.agent_type),
    s(.agent_id),
    s(.transcript_path),
    s(.stop_hook_active),
    ((try (.tool_input.run_in_background) catch null) | tostring),
    (if (try (has("background_tasks")) catch false) then "yes" else "" end),
    ((try ([.background_tasks[]?.id // empty] | join("|")) catch "") | tostring),
    s(.tool_input.timeout),
    "'"$_BIONIC_JQ_END"'"
  ' 2>/dev/null) || return 1

# Split by expansion, which stays in this shell and opens no file.
  _rest="$_out"
  _BIONIC_JQ_CWD="${_rest%%$'\n'*}"       ; _rest="${_rest#*$'\n'}"
  _BIONIC_JQ_SID="${_rest%%$'\n'*}"       ; _rest="${_rest#*$'\n'}"
  _BIONIC_JQ_EVENT="${_rest%%$'\n'*}"     ; _rest="${_rest#*$'\n'}"
  _BIONIC_JQ_TOOL="${_rest%%$'\n'*}"      ; _rest="${_rest#*$'\n'}"
  _BIONIC_JQ_AGENTTYPE="${_rest%%$'\n'*}" ; _rest="${_rest#*$'\n'}"
  _BIONIC_JQ_AGENTID="${_rest%%$'\n'*}"   ; _rest="${_rest#*$'\n'}"
  _BIONIC_JQ_TRANSCR="${_rest%%$'\n'*}"   ; _rest="${_rest#*$'\n'}"
  _BIONIC_JQ_STOPACT="${_rest%%$'\n'*}"   ; _rest="${_rest#*$'\n'}"
  _BIONIC_JQ_BG="${_rest%%$'\n'*}"        ; _rest="${_rest#*$'\n'}"
  _BIONIC_JQ_HASBT="${_rest%%$'\n'*}"     ; _rest="${_rest#*$'\n'}"
  _BIONIC_JQ_BTIDS="${_rest%%$'\n'*}"     ; _rest="${_rest#*$'\n'}"
  _BIONIC_JQ_TIMEOUT="${_rest%%$'\n'*}"  ; _rest="${_rest#*$'\n'}"
  _line="${_rest%%$'\n'*}"

# Twelve values then the sentinel, or a value carried a newline and the cache is not read.
  [ "$_line" = "$_BIONIC_JQ_END" ] || return 1
  _BIONIC_JQ_STATE=ok
}

bionic_jq() {
  if [ "${_BIONIC_JQ_STATE:-}" = ok ]; then
    case "$1" in
      .cwd)             printf '%s' "$_BIONIC_JQ_CWD" ; return 0 ;;
      .session_id)      printf '%s' "$_BIONIC_JQ_SID" ; return 0 ;;
      .hook_event_name) printf '%s' "$_BIONIC_JQ_EVENT" ; return 0 ;;
      .tool_name)       printf '%s' "$_BIONIC_JQ_TOOL" ; return 0 ;;
      .agent_type)      printf '%s' "$_BIONIC_JQ_AGENTTYPE" ; return 0 ;;
      .agent_id)        printf '%s' "$_BIONIC_JQ_AGENTID" ; return 0 ;;
      .transcript_path) printf '%s' "$_BIONIC_JQ_TRANSCR" ; return 0 ;;
      .stop_hook_active) printf '%s' "$_BIONIC_JQ_STOPACT" ; return 0 ;;
      '.tool_input.run_in_background|tostring')
                        printf '%s' "$_BIONIC_JQ_BG" ; return 0 ;;
      'if has("background_tasks") then "yes" else empty end')
                        printf '%s' "$_BIONIC_JQ_HASBT" ; return 0 ;;
      '[.background_tasks[]?.id // empty] | join("|")')
                        printf '%s' "$_BIONIC_JQ_BTIDS" ; return 0 ;;
      .tool_input.timeout) printf '%s' "$_BIONIC_JQ_TIMEOUT" ; return 0 ;;
    esac
  fi
  printf '%s' "${BIONIC_INPUT:-}" | jq -r "$1 // empty" 2>/dev/null
}

# bionic_context -> sets the eight values; rc 1 when the session is not identified, else 0. Silent either way: a
# bystander session must not learn that bionic is installed. BIONIC_CWD is set before the root can fail, and
# BIONIC_SID is blanked before the guard returns.
bionic_context() {
  local _pcwd _sid _verdict _cands _last _root=""

  if [ -z "${BIONIC_INPUT+x}" ]; then
    if [ -t 0 ]; then
      # A terminal on stdin holds no payload, and `cat` would wait for one.
      BIONIC_INPUT=""
    else
      BIONIC_INPUT="$(cat)"
    fi
  fi

  _bionic_jq_fill || :

  # 2. Rung 1 asks for a project: a session launched outside one would otherwise find no engagement there
  # and silence every wall. The root is the `chosen` line of the walk it already made.
  BIONIC_CWD=""
  if [ -n "${CLAUDE_PROJECT_DIR:-}" ] && [ -d "${CLAUDE_PROJECT_DIR:-}" ]; then
    # Called, not substituted, so the walk's BIONIC_WORKTREE stays in this shell.
    _bionic_walk "$CLAUDE_PROJECT_DIR"
    _cands="${_BIONIC_ROOT_REPORT%$'\n'}"
    _last="${_cands##*$'\n'}"
    case "$_last" in
      *$'\t'*) [ "${_last#*$'\t'}" = "chosen" ] && _root="${_last%%$'\t'*}" ;;
    esac
    [ -n "$_root" ] && BIONIC_CWD="$CLAUDE_PROJECT_DIR"
  fi
  if [ -z "$BIONIC_CWD" ]; then
    _root=""
    _pcwd="$(bionic_jq .cwd)"
    if [ -n "$_pcwd" ] && [ -d "$_pcwd" ]; then
      BIONIC_CWD="$_pcwd"
    else
      BIONIC_CWD="$(pwd)"
    fi
  fi

  # 3. The root. project_root returns 0 whatever it finds; an empty answer is the test.
  if [ -n "$_root" ]; then
    BIONIC_ROOT="$_root"
  else
    _bionic_walk "$BIONIC_CWD"
    BIONIC_ROOT="$_BIONIC_ROOT_ANSWER"
  fi
  [ -n "$BIONIC_ROOT" ] || return 1

  # 4. The id, past the one guard. session-start alone wants lib/session.sh's divergence line on stderr.
  _sid="$(session_id "$(bionic_jq .session_id)")" || _sid=""
  # One line, read as the rule itself by tests/background-suite-guard.test.sh.
  case "$_sid" in ''|*[!A-Za-z0-9_-]*) BIONIC_SID=""; return 1 ;; esac
  BIONIC_SID="$_sid"

  if engaged_session "$BIONIC_ROOT" "$BIONIC_SID"; then
    BIONIC_ENGAGED=1
  else
    BIONIC_ENGAGED=0
  fi

  # 5b. The binding's home costs a git fork; resolved here once, every later session_plan or session_run reads it.
  if [ "$BIONIC_ENGAGED" = 1 ] || [ "${BIONIC_CONTEXT_WANT_RUN:-0}" = 1 ]; then
    { _run_seal && seal_binding_warm "$BIONIC_ROOT"; } >/dev/null 2>&1 || :
  fi

  # 6. The run verdict, only when asked: it reads every plan. session_run's 1 and 2 are still identified
  # sessions. `unset` lies outside the verdict words, so no reader takes it for `none`.
  if [ "${BIONIC_CONTEXT_WANT_RUN:-0}" = 1 ]; then
    _verdict="$(session_run "$BIONIC_ROOT" "$BIONIC_SID" 2>/dev/null)" || :
    BIONIC_RUN_WORD="${_verdict%% *}"
    case "$_verdict" in
      *\ *) BIONIC_RUN_PLAN="${_verdict#* }" ;;
      *)    BIONIC_RUN_PLAN="" ;;
    esac
  else
    BIONIC_RUN_WORD="unset"
    BIONIC_RUN_PLAN=""
  fi

  return 0
}

# _bionic_walk <dir> -> lib/root.sh's walk of <dir>; the last directory's walk is kept and copied back, since the
# engaged test and bionic_context walk the same directory and each walk forks git.
_bionic_walk() {
  if [ "$1" = "${_BIONIC_WALK_DIR-}" ]; then
    _BIONIC_ROOT_REPORT="$_BIONIC_WALK_REPORT"; _BIONIC_ROOT_ANSWER="$_BIONIC_WALK_ANSWER"
    BIONIC_WORKTREE="$_BIONIC_WALK_WT"; _BIONIC_ROOT_GIT="$_BIONIC_WALK_GIT"
    return 0
  fi
  project_root "$1" >/dev/null 2>&1
  _BIONIC_WALK_DIR="$1"; _BIONIC_WALK_REPORT="$_BIONIC_ROOT_REPORT"; _BIONIC_WALK_ANSWER="$_BIONIC_ROOT_ANSWER"
  _BIONIC_WALK_WT="${BIONIC_WORKTREE:-}"; _BIONIC_WALK_GIT="${_BIONIC_ROOT_GIT:-}"
}

# bionic_engaged_raw -> 0 when the session named by CLAUDE_CODE_SESSION_ID, else by the raw payload, is engaged in
# the first of CLAUDE_PROJECT_DIR, the payload's cwd and $PWD that lies in a project. Reads with builtins and a file
# test alone, so it answers with no jq and with a payload that is not JSON.
bionic_engaged_raw() {
  local _sid="${CLAUDE_CODE_SESSION_ID:-}" _d _cwd="" _seen=$'\n' _re='"session_id"[[:space:]]*:[[:space:]]*"([A-Za-z0-9_-]+)"'
  [ -n "$_sid" ] || { [[ ${BIONIC_INPUT:-} =~ $_re ]] && _sid="${BASH_REMATCH[1]}"; }
  _re='"cwd"[[:space:]]*:[[:space:]]*"([^"]+)"'
  [[ ${BIONIC_INPUT:-} =~ $_re ]] && _cwd="${BASH_REMATCH[1]}"
  for _d in "${CLAUDE_PROJECT_DIR:-}" "$_cwd" "$PWD"; do
    [ -n "$_d" ] && [ -d "$_d" ] || continue
    case "$_seen" in *$'\n'"$_d"$'\n'*) continue ;; esac; _seen="$_seen$_d"$'\n'
    _bionic_walk "$_d"
    case "$_BIONIC_ROOT_REPORT" in *$'\t'chosen$'\n') break ;; esac
  done
  engaged_session "${_BIONIC_ROOT_ANSWER:-}" "$_sid"
}

# bionic_nothing_to_read <hook> -> 0 when the session is not engaged; else names what the hook could not read (jq
# first, then no input, then input that is not JSON) in one refusal and exits 2.
bionic_nothing_to_read() {
  local _what="its input is not JSON" _fix="run /bionic:doctor"
  bionic_engaged_raw || return 0
  bionic_need refuse.sh refuse || exit 2
  [ -n "${BIONIC_INPUT:-}" ] || _what="it was given no input"
  command -v jq >/dev/null 2>&1 || { _what="jq is not installed"; _fix="install jq"; }
  refuse exit2 "$1" "nothing to read: $_what" "$_fix" ""
}

# bionic_judged -> 0 when the session engaged or its binding holds it to the BIONIC_BOUND_PLAN its caller read: a bound
# session stays judged whatever became of its engaged file, which BIONIC_ENGAGED alone still reports.
bionic_judged() { [ "${BIONIC_ENGAGED:-0}" = 1 ] || [ -n "${BIONIC_BOUND_PLAN:-}" ]; }

# THE DEADLINE: a wall answers before the host's limit (lib/ceilings.sh less the margin; BIONIC_DEADLINE_S only lowers
# it); the close's own ask arms nothing. A trap runs under the interrupted command's redirections, so handlers write to
# fds 76 and 77. An EXIT trap set after arming calls bionic_deadline_stop.
BIONIC_DEADLINE_LIVE=0; BIONIC_DEADLINE_PID=""; BIONIC_DEADLINE_SECS=""; _BIONIC_DEADLINE_RUN=()
_bionic_deadline_hit() {
  [ "$BIONIC_DEADLINE_LIVE" = 1 ] || return 0
  BIONIC_DEADLINE_LIVE=0
  "${_BIONIC_DEADLINE_RUN[@]}" >&76 2>&77
}
_bionic_deadline_close() {
  local sid="" re='"session_id"[[:space:]]*:[[:space:]]*"([^"]*)"'
  if [ "${_BIONIC_JQ_STATE:-}" = ok ]; then sid="$_BIONIC_JQ_SID"
  elif [[ ${BIONIC_INPUT:-} =~ $re ]]; then sid="${BASH_REMATCH[1]}"
  fi
  [[ "$sid" =~ ^closeout-(preflight-|check-)?[0-9]+-[0-9]+-[0-9]+$ ]]
}
_bionic_deadline_secs() {
  local s
  unset -f sc_deadline
  bionic_need ceilings.sh sc_deadline && sc_deadline "${1:-}" || return 1
  s="$SC_S"
  case "${BIONIC_DEADLINE_S:-}" in
    ''|*[!0-9]*) ;;
    *) [ "$BIONIC_DEADLINE_S" -lt 1 ] || [ "$BIONIC_DEADLINE_S" -ge "$s" ] || s="$BIONIC_DEADLINE_S" ;;
  esac
  BIONIC_DEADLINE_SECS="$s"
}
_bionic_deadline_sleeper() {
  ( trap 'kill "$_bd_sp" 2>/dev/null; exit 0' TERM
    sleep "$BIONIC_DEADLINE_SECS" & _bd_sp=$!
    wait "$_bd_sp" && kill -ALRM $$ 2>/dev/null
  ) >/dev/null 2>&1 </dev/null 76>&- 77>&- &
  BIONIC_DEADLINE_PID=$!
  disown "$BIONIC_DEADLINE_PID" 2>/dev/null || :
}
bionic_deadline_arm() {  # <key> <handler> [args...] -> 1, nothing armed, when the table names no limit for <key>
  [ -n "${2:-}" ] || return 1
  ! _bionic_deadline_close || return 1
  _bionic_deadline_secs "${1:-}" || return 1
  shift
  _BIONIC_DEADLINE_RUN=("$@")
  exec 76>&1 77>&2
  trap _bionic_deadline_hit ALRM
  trap bionic_deadline_stop EXIT
  BIONIC_DEADLINE_LIVE=1
  _bionic_deadline_sleeper
  return 0
}

# A wall's body runs as a group in a process substitution, killed on TERM; this shell alone reads its stdout and prints
# one answer: the body's, or the deny at exit 0 if late before the body passed it.
_BIONIC_DEADLINE_AT=""; _BIONIC_DEADLINE_PARENT=""; _BIONIC_DEADLINE_STEPS=""
_bionic_late_count() {
  local d="${CLAUDE_PROJECT_DIR:-$PWD}" line=""
  _BIONIC_LATE_F=""
  [[ ${CLAUDE_CODE_SESSION_ID:-} =~ ^[A-Za-z0-9_-]+$ ]] && [ -d "$d/.bionic/tmp" ] || return 1
  _BIONIC_LATE_F="$d/.bionic/tmp/wall-late-$CLAUDE_CODE_SESSION_ID.state"
  [ ! -r "$_BIONIC_LATE_F" ] || read -r line < "$_BIONIC_LATE_F" || :
  _BIONIC_LATE_N="${line#n=}"
}
# bionic_deadline_step <name> — a body names each read as it starts it, on the pipe its answer takes, so that a late wall
# can say what took the time. Never called in `$( )`, whose stdout is another pipe.
bionic_deadline_step() { [ -z "$_BIONIC_DEADLINE_PARENT" ] || printf '\036%s %s\037' "$SECONDS" "$1"; }
_bionic_deadline_child() { set +m; trap - TERM; "$@"; }
_bionic_deadline_recorder() { set +m; trap - EXIT; "$_BIONIC_DEADLINE_REC" </dev/null >/dev/null 2>&1 76>&- 77>&-; }
bionic_deadline_group() {  # <key> <body> <recorder> <verb> <thing> <fix> -> the body's exit
  local body="$2" rc part more=" Outside bionic, only a read that took the whole limit meets this."
  if _bionic_deadline_close || ! _bionic_deadline_secs "${1:-}" || ! bionic_need suite.sh bionic_job; then "$body"; return; fi
  _bionic_late_count || :
  [ "${_BIONIC_LATE_N:-0}" -lt 2 ] || more="$more This is the third refusal for time in a row. Run /bionic:doctor, which says whether this machine is slow; to go ahead by hand, declare it: bash ${BIONIC_LIB%/scripts/lib}/hooks/session-poker.sh bypass '<what was done>' --why '<reason>'."
  _BIONIC_DEADLINE_SAY=("$4" "$5" "$6" "$more"); _BIONIC_DEADLINE_STEPS=""; _BIONIC_DEADLINE_ANS=""
  _BIONIC_DEADLINE_REC="$3"; _BIONIC_DEADLINE_AT=""; _BIONIC_DEADLINE_PARENT="$$"; _BIONIC_DEADLINE_RC=1
  exec 76>&1 77>&2
  trap _bionic_deadline_late ALRM
  trap bionic_deadline_stop EXIT
  BIONIC_DEADLINE_LIVE=1
  _bionic_deadline_sleeper
  exec 75< <( trap - ALRM EXIT; BIONIC_DEADLINE_LIVE=0; BIONIC_DEADLINE_PID=""; exec 76>&- 77>&-; b="" k=""
    trap 'k=1; [ -z "$b" ] || kill -KILL -"$b"; exit 0' TERM
    bionic_job _bionic_deadline_child "$body"; b=$BIONIC_JOB_PID
    [ -z "$k" ] || kill -KILL -"$b"
    wait "$b"; printf '\037%s\n' "$?" )
  _BIONIC_DEADLINE_BODY=$!
  while IFS= read -r -d $'\037' part <&75 || ! _BIONIC_DEADLINE_ANS+="$part"; do
    _BIONIC_DEADLINE_ANS+="${part%%$'\036'*}"
    case "$part" in
      *$'\036'*) _BIONIC_DEADLINE_STEPS+="${part#*$'\036'}"$'\n' ;;
      *) read -r _BIONIC_DEADLINE_RC <&75; break ;;
    esac
  done
  _BIONIC_DEADLINE_AT=passed
  IFS= read -r -d '' rc <&75
  bionic_deadline_stop
  exec 75<&-
  printf '%s' "$_BIONIC_DEADLINE_ANS"
  [ ! -s "$_BIONIC_LATE_F" ] || : > "$_BIONIC_LATE_F"
  return "$_BIONIC_DEADLINE_RC"
}
bionic_deadline_passed() { [ -z "$_BIONIC_DEADLINE_PARENT" ] || printf '\037%s\n' "$1"; }
_bionic_deadline_late() {
  [ "$BIONIC_DEADLINE_LIVE" = 1 ] || return 0
  BIONIC_DEADLINE_LIVE=0
  kill -TERM "$_BIONIC_DEADLINE_BODY" 2>/dev/null
  if [ "$_BIONIC_DEADLINE_AT" = passed ]; then printf '%s' "$_BIONIC_DEADLINE_ANS" >&76; exit "$_BIONIC_DEADLINE_RC"; fi
  if [ -z "${BIONIC_DEADLINE_SOFT:-}" ]; then
    _bionic_deadline_words "${_BIONIC_DEADLINE_SAY[@]}"
    printf '%s\n' "$_BIONIC_DEADLINE_OUT" >&76
    printf '%s\n' "$_BIONIC_DEADLINE_ERR" >&77
  fi
  if [ -n "$_BIONIC_DEADLINE_REC" ]; then
    bionic_job _bionic_deadline_recorder
  fi
  exit 0
}
_bionic_deadline_words() {  # <verb> <thing> <fix> [<more>] -> _BIONIC_DEADLINE_ERR and _OUT
  local j at="" now="$SECONDS" in="" long="" m=0
  while IFS= read -r j; do
    [ -n "$j" ] || continue
    [ -z "$in" ] || [ "$((${j%% *} - at))" -le "$m" ] || { m=$((${j%% *} - at)); long="$in"; }
    at="${j%% *}"; in="${j#* }"
  done <<< "$_BIONIC_DEADLINE_STEPS"
  _BIONIC_DEADLINE_ERR="bionic: $1 late — the wall ran out of time before it judged ($3)

The wall had not judged this $2 ${BIONIC_DEADLINE_SECS} s after it began, and the host would have let it through
unjudged. Nothing was done.
${in:+When time ran out it was in $in, for $((now - at)) s.${long:+ The longest read it had finished: $long, $m s.}
}
Fix: $3.${4:-}"
  j="${_BIONIC_DEADLINE_ERR//\\/\\\\}"; j="${j//\"/\\\"}"; j="${j//$'\n'/\\n}"; j="${j//$'\t'/\\t}"
  _BIONIC_DEADLINE_OUT='{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"'"$j"'"}}'
}
bionic_deadline_disarm() { BIONIC_DEADLINE_LIVE=0; }
bionic_deadline_stop() {
  BIONIC_DEADLINE_LIVE=0
  [ -z "$BIONIC_DEADLINE_PID" ] || kill "$BIONIC_DEADLINE_PID" 2>/dev/null
  BIONIC_DEADLINE_PID=""
  return 0
}
bionic_deadline_refuse() {  # <verb> <the thing judged> <fix> -> exits 2, a wall's handler
  bionic_need refuse.sh refuse || exit 2
  _bionic_deadline_words "$@"
  refuse exit2 "$1" "the wall ran out of time before it judged" "$3" "${_BIONIC_DEADLINE_ERR#*$'\n\n'}"
}
