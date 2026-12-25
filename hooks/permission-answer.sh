#!/bin/bash
# hooks/permission-answer.sh — on PermissionRequest (timeout 10), answers the platform's permission question for an
# engaged session: ONE decision object, allow or deny with a message, from lib/grant.sh over the facts collected here
# (grant.sh reads nothing itself). Unattended, the stock dialog would halt the asker.
#
# Silent (exit 0, the stock dialog shows) when: not engaged, `permission-answers: false` (only that literal), the tool
# asks the human (AskUserQuestion, ExitPlanMode), a parsed question's `permission_mode` is not exactly
# `bypassPermissions` or `auto`, or lib/acts.sh reads an act that asks, a lead's or unread text. The lead's one act that
# a standing permission it names covers is allowed.
# A failure before engagement is known is silent too: bionic claims no authority it
# cannot establish, and the loader's exit 2 is not honoured on this event, so the dialog shows.
# After that, a trap makes every exit an answer: a failure is a denial that names it, never an allow, never empty
# stdout. This fail direction differs from every other hook's.
# Never prints `updatedPermissions`, `updatedInput` or `interrupt`: an answer changes no trust setting, and a denial
# does not stop the asker.
#
# [WALL: tests/permission-answer.test.sh]

set -uo pipefail

command -v jq >/dev/null 2>&1 || exit 0

BIONIC_INPUT=$(cat) || exit 0

BIONIC_LIB_WANT="acts.sh cmd-class.sh context.sh git-argv.sh grant.sh root.sh roots.sh roster.sh run.sh session.sh worktree.sh"
# Find the library through lib/loader.sh beside this hook; payload/scripts/lib/loader.sh says how.
_bl_dir="$(dirname "$0")"; _bl_l="$_bl_dir/../scripts/lib/loader.sh"; [ -r "$_bl_l" ] || _bl_l="$_bl_dir/../payload/scripts/lib/loader.sh"
# shellcheck source=/dev/null
if [ -r "$_bl_l" ]; then . "$_bl_l"; bionic_load; else
  BIONIC_LIB=""; BIONIC_LIB_MISSING="${BIONIC_LIB_WANT%% *}"; BIONIC_LIB_CANDS="$_bl_dir/../scripts/lib, $_bl_dir/../payload/scripts/lib"
  loader_fail_open() { echo "$1: library $BIONIC_LIB_MISSING not found at $BIONIC_LIB_CANDS — hook stepping aside; run /bionic:doctor" >&2; exit 0; }
  loader_fail_closed() { set -- "$1"; [ "${#1}" -le 25 ] || set -- "${1:0:24}…"; echo "bionic: load refused — $1 cannot load the bionic library (run /bionic:doctor)" >&2; exit 2; }
fi
if [ -n "$BIONIC_LIB_MISSING" ]; then loader_fail_closed "permission-answer"; fi
# shellcheck source=/dev/null
. "$BIONIC_LIB/context.sh"
bionic_engaged_raw || exit 0
# shellcheck source=/dev/null
. "$BIONIC_LIB/root.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/roots.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/run.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/session.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/roster.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/worktree.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/cmd-class.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/git-argv.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/grant.sh"
bionic_need time.sh _time_epoch

# Whether the lead is bound to an open run decides its class.
BIONIC_CONTEXT_WANT_RUN=1
bionic_context 2>/dev/null || exit 0
[ "$BIONIC_ENGAGED" = 1 ] || exit 0

if [ "$(config_value "$BIONIC_ROOT" permission-answers true 2>/dev/null)" = "false" ]; then
  exit 0
fi

PA_TAB=$'\t'
PA_NL=$'\n'

# _pa_field <jq path> -> the payload's string at that path, or nothing.
_pa_field() {
  printf '%s' "$BIONIC_INPUT" | jq -r "$1 | if type == \"string\" then . else empty end" 2>/dev/null
}

# One read: whether the mode is one bionic answers in, and the tool. A payload that is not a JSON object stays
# unparsed, a fault answered after the trap.
PA_PARSED=0
PA_TOOL=""
PA_MODE_OURS=""
PA_Q0="$(printf '%s' "$BIONIC_INPUT" | jq -r 'if type == "object" then
  "\(.permission_mode == "bypassPermissions" or .permission_mode == "auto")\t\(.tool_name | if type == "string" then . else "" end)"
  else empty end' 2>/dev/null)" || PA_Q0=""
if [ -n "$PA_Q0" ]; then
  PA_PARSED=1
  PA_MODE_OURS="${PA_Q0%%"$PA_TAB"*}"
  PA_TOOL="${PA_Q0#*"$PA_TAB"}"
fi

case "$PA_TOOL" in
  AskUserQuestion|ExitPlanMode) exit 0 ;;
esac

# Any other mode is one where the user chose to be asked: their dialog shows.
if [ "$PA_PARSED" = 1 ] && [ "$PA_MODE_OURS" != true ]; then
  exit 0
fi

if [ "$PA_TOOL" = Bash ]; then
  # shellcheck source=/dev/null
  . "$BIONIC_LIB/acts.sh"
  PA_ASKED="$(printf '%s' "$BIONIC_INPUT" | jq -r '.tool_input.command | if type == "string" then . else empty end' 2>/dev/null)"
  [ -z "$PA_ASKED" ] || ! { acts_ask "$PA_ASKED" || [ -n "$ACTS_LEAD$ACTS_UNREAD" ]; } || exit 0
fi

case "$PA_TOOL" in Write|Edit)
  bionic_need acts.sh acts_ask_write && acts_ask_write "$PA_TOOL" "$(_pa_field .tool_input.file_path)" && exit 0 ;;
esac

# _pa_clean <text> [<max chars>] -> the text cut to <max> (default 2000), with `|`, CR and LF as spaces. The cut
# comes first: bash 3.2's `${v//x/y}` is quadratic, and a long command would outlast the 10 s timeout.
_pa_clean() {
  local v="${1-}"
  v="${v:0:${2:-2000}}"
  v="${v//|/ }"
  v="${v//$'\r'/ }"
  v="${v//$PA_NL/ }"
  printf '%s' "$v"
}

# _pa_emit <allow|deny> [<message>] — the one print, to fd 3 (the platform's stdout).
_pa_emit() {
  local out
  out="$(grant_answer_json "$@")"
  PA_ANSWERED=1
  printf '%s\n' "$out" >&3 2>/dev/null || printf '%s\n' "$out"
}

# _pa_log <decision> <reason> — the answer line, through lib/root.sh's appender:
# `<ISO-UTC>|<sid>|<asker>|<tool>|<decision>|<reason>|<first 120 chars of the command or path>`.
_pa_log() {
  log_answer "$BIONIC_ROOT" "$(iso_now)|$(_pa_clean "$BIONIC_SID")|$(_pa_clean "$PA_ASKER")|$(_pa_clean "${PA_TOOL:-unknown}")|$1|$(_pa_clean "$2")|$(_pa_clean "$PA_HEAD" 120)"
}

# The permission is the person's own yes, read by the gate's own reader. Whatever fails here is silent: they are asked.
if [ -n "${ACTS_PERMIT:-}" ]; then
  PA_ASKER=lead; PA_HEAD="$PA_ASKED"
  [ "$(printf '%s' "$BIONIC_INPUT" | jq -r '(.agent_id // "") == ""' 2>/dev/null)" = true ] \
    && _pa_log allow "$ACTS_PERMIT covers ${ACTS_ASKS//"$PA_TAB"/ on }" 2>/dev/null && _pa_emit allow
  exit 0
fi

# _pa_finish <allow|deny-fix|deny-reserved> <reason> [<message>] — log, answer, exit 0. An allow that cannot be
# logged becomes a denial.
_pa_finish() {
  local d="$1" r="$2" m="${3-}"
  if ! _pa_log "$d" "$r" 2>/dev/null && [ "$d" = allow ]; then
    grant_unlogged_words "$(answers_path "$BIONIC_ROOT" 2>/dev/null || printf 'no HOME')"
    d=deny-fix
    r="$GRANT_FAIL_REASON"
    m="$GRANT_FAIL_MESSAGE"
  fi
  _pa_emit "$d" "$m"
  exit 0
}

# _pa_fail <key> [<arg>...] (grant_fail_words) — a failure after engagement: a denial that names it.
_pa_fail() {
  grant_fail_words "$@"
  _pa_finish deny-fix "$GRANT_FAIL_REASON" "$GRANT_FAIL_MESSAGE"
}

# An exit that printed no decision prints the failure's denial and still exits 0, so the platform reads it.
_pa_on_exit() {
  local rc=$?
  [ "$PA_ANSWERED" = 1 ] && return 0
  trap - EXIT
  _pa_fail stopped "$rc" "$PA_STAGE"
}

# The trap is armed only after every function it calls is defined. Fd 1 goes nowhere, so the decision on fd 3 is the
# only thing the platform reads.
PA_ANSWERED=0
PA_STAGE="starting"
PA_ASKER="lead"
PA_AGENT=""
PA_HEAD=""
exec 3>&1 >/dev/null
trap '_pa_on_exit' EXIT
trap 'exit 143' TERM INT HUP

PA_STAGE="reading the question"
[ "$PA_PARSED" = 1 ] || _pa_fail not-object
[ -n "$PA_TOOL" ] || _pa_fail no-tool
PA_AGENT="$(_pa_field .agent_id)"
PA_SCRATCH="$(_pa_field .scratchpad_dir)"
PA_CWD="$(_pa_field .cwd)"
PA_CMD=""
PA_PATH=""
case "$PA_TOOL" in
  Bash) PA_CMD="$(_pa_field .tool_input.command)"; PA_HEAD="$PA_CMD" ;;
  Write|Edit|MultiEdit|Read) PA_PATH="$(_pa_field .tool_input.file_path)"; PA_HEAD="$PA_PATH" ;;
  NotebookEdit) PA_PATH="$(_pa_field .tool_input.notebook_path)"; PA_HEAD="$PA_PATH" ;;
  *) PA_HEAD="$(printf '%s' "$BIONIC_INPUT" | jq -c '.tool_input // {}' 2>/dev/null)" ;;
esac
[ -n "$PA_AGENT" ] && PA_ASKER="agent $PA_AGENT"

# Who asked: the payload's agent_id, read through this session's roster (the payload's session id is the lead's for
# every asker); no agent_id is the lead.
bionic_need fields.sh line_field_v

PA_STAGE="finding who asked"
PA_NAME=""
PA_ROW=""
if [ -n "$PA_AGENT" ]; then
  PA_ROSTER="$(roster_path "$BIONIC_ROOT" "$BIONIC_SID")"
  if [ -L "$PA_ROSTER" ]; then
    _pa_fail roster-symlink
  elif [ ! -e "$PA_ROSTER" ]; then
    _pa_fail roster-absent "$PA_AGENT"
  elif [ ! -r "$PA_ROSTER" ]; then
    _pa_fail roster-unread "$PA_AGENT"
  fi
  PA_ROW="$(roster_row_for_id "$PA_ROSTER" "$PA_AGENT")" \
    || _pa_fail roster-no-row "$PA_AGENT"
  PA_NAME="$(line_field "$PA_ROW" name)"
  # A row with an empty name= is a reader, labelled by its id: a tree is recorded only for a name.
  [ -z "$PA_NAME" ] || PA_ASKER="$PA_NAME"
fi

PA_STAGE="deciding the class of the asker"
PA_OWN=""
PA_BOUND=0
[ "$BIONIC_RUN_WORD" = bound-open ] && PA_BOUND=1
if [ -z "$PA_AGENT" ]; then
  case "$BIONIC_RUN_WORD" in
    bound-open) PA_CLASS=lead ;;
    bound-unreadable) _pa_fail run-unreadable "$BIONIC_RUN_PLAN" ;;
    *) PA_CLASS=unbound ;;
  esac
elif [ -z "$PA_NAME" ]; then
  PA_CLASS=reader
else
  PA_OWN="$(workspace_for_name "$BIONIC_ROOT" "$BIONIC_SID" "$PA_NAME")"
  case "$?" in
    0) PA_CLASS=writer ;;
    1) PA_CLASS=reader; PA_OWN="" ;;
    *) _pa_fail workspace-unread ;;
  esac
fi

# Each root is resolved before the grant sees it; one that does not resolve is dropped (a grant only narrows). The
# main root only ever narrows, so failing to resolve it is a failure.
PA_STAGE="collecting the roots of the asker"
PA_MAIN="$(grant_resolve "$BIONIC_ROOT")" \
  || _pa_fail main-root "$BIONIC_ROOT"
PA_FACTS=("main=$PA_MAIN")
_pa_root() {  # <key> <path> — the fact, resolved, or nothing
  local r
  [ -n "${2:-}" ] || return 0
  r="$(grant_resolve "$2")" || return 0
  PA_FACTS[${#PA_FACTS[@]}]="$1=$r"
}

_pa_record_dir() {  # <plan> -> the run's record directory
  local b="${1##*/}"
  b="${b%.md}"; b="${b%.plan}"
  printf '%s/record/%s' "$(docs_root "$BIONIC_ROOT")" "$b"
}

_pa_root scratch "$PA_SCRATCH"
scratch_home "$BIONIC_SID"
scratch_home_ours && _pa_root session "$SCRATCH_SESSION"
case "$PA_CLASS" in
  lead)
    PA_PLAN="$BIONIC_RUN_PLAN"
    PA_WB="$(plan_frontmatter_get "$PA_PLAN" working-branch)"
    if [ -n "$PA_WB" ]; then
      PA_CO="$(worktree_checkout_of "$BIONIC_ROOT" "$PA_WB" 2>/dev/null)" && _pa_root checkout "$PA_CO"
    fi
    PA_TREES="$(workspaces_of_session "$BIONIC_ROOT" "$BIONIC_SID")"
    case "$?" in
      0) while IFS= read -r PA_T; do _pa_root tree "$PA_T"; done <<< "$PA_TREES" ;;
      1) : ;;
      *) _pa_fail workspace-unread ;;
    esac
    _pa_root record "$(_pa_record_dir "$PA_PLAN")"
    _pa_root plan "$PA_PLAN"
    for PA_K in spec requirements; do
      PA_V="$(plan_frontmatter_get "$PA_PLAN" "$PA_K")"
      case "$PA_V" in
        '') ;;
        /*) _pa_root plan "$PA_V" ;;
        *) _pa_root plan "$(docs_root "$BIONIC_ROOT")/$PA_V" ;;
      esac
    done
    ;;
  writer)
    _pa_root own "$PA_OWN"
    [ "$PA_BOUND" = 1 ] && _pa_root record "$(_pa_record_dir "$BIONIC_RUN_PLAN")"
    ;;
  reader)
    # The record directory bounds the report; a report that names a directory is handed nothing.
    [ "$PA_BOUND" = 1 ] && _pa_root record "$(_pa_record_dir "$BIONIC_RUN_PLAN")"
    PA_REPORT="$(line_field "$PA_ROW" deliverable)"
    case "$PA_REPORT" in
      ''|/*) ;;
      *) PA_REPORT="$BIONIC_ROOT/$PA_REPORT" ;;
    esac
    if [ -n "$PA_REPORT" ] && PA_REPORT_R="$(grant_resolve "$PA_REPORT")" && [ ! -d "$PA_REPORT_R" ]; then
      PA_FACTS[${#PA_FACTS[@]}]="report=$PA_REPORT_R"
    fi
    ;;
esac
grant_roots "$PA_CLASS" "${PA_FACTS[@]}" 2>/dev/null \
  || _pa_fail roots $?

# What the action does. Bash: the command reader's `reads` mode (W, D, R, RR and ? lines), every path resolved in one
# process (`grant_resolve_lines`); an unresolved path keeps its mark and reads as outside every root. Past
# PA_EFFECTS_MAX lines nothing is resolved and the answer is a denial: resolving costs a fork a symlink, and a hook
# killed at its 10 s timeout leaves the stock dialog. 200 symlinked effects take about 2.5 s under load. The file
# tools: one W for the path, resolved. Read: no effect. Any other tool: unknown.
PA_EFFECTS_MAX=200
_pa_bytes() {  # <text> -> its length in bytes
  local LC_ALL=C
  printf '%s' "${#1}"
}

# _pa_more_than <lines> <n> — rc 0 when the text holds more than <n> lines, reading at most n+1 with no fork. Not by
# `${v#*<newline>}`, which bash 3.2 makes quadratic.
_pa_more_than() {
  local line n=0
  while IFS= read -r line; do
    n=$((n + 1))
    [ "$n" -gt "$2" ] && return 0
  done <<< "$1"
  return 1
}

PA_STAGE="reading what the action does"
PA_BIG=0
PA_MANY=0
PA_RAW=""
PA_EFFECTS=""
PA_RESOLVED_PATH=""
case "$PA_TOOL" in
  Bash)
    if [ -z "$PA_CMD" ]; then
      PA_EFFECTS="?${PA_TAB}the question names no command${PA_TAB}$PA_TOOL"
    elif [ "$(_pa_bytes "$PA_CMD")" -gt 65536 ]; then
      PA_BIG=1
      PA_EFFECTS="?${PA_TAB}command too large to read${PA_TAB}$(_pa_clean "$PA_CMD" 200)"
    else
      PA_RAW="$(cmd_effects "$PA_CMD" "$PA_CWD" reads 2>/dev/null)" \
        || _pa_fail reader $?
      if [ -n "$PA_RAW" ] && _pa_more_than "$PA_RAW" "$PA_EFFECTS_MAX"; then
        PA_MANY=1
        PA_N="$(printf '%s\n' "$PA_RAW" | awk 'END { print NR }')"
        PA_EFFECTS="?${PA_TAB}too many targets to read: $PA_N, past the $PA_EFFECTS_MAX bionic reads${PA_TAB}$(_pa_clean "$PA_CMD" 200)"
      else
        PA_EFFECTS="$(grant_resolve_lines "$PA_RAW")"
      fi
    fi
    ;;
  Write|Edit|MultiEdit|NotebookEdit)
    if [ -z "$PA_PATH" ]; then
      PA_EFFECTS="?${PA_TAB}the tool names no file${PA_TAB}$PA_TOOL"
    else
      PA_RESOLVED_PATH="$(grant_resolve "$PA_PATH")"
      PA_EFFECTS="W${PA_TAB}$PA_RESOLVED_PATH"
    fi
    ;;
  Read)
    if [ -z "$PA_PATH" ]; then
      PA_EFFECTS="?${PA_TAB}the tool names no file${PA_TAB}$PA_TOOL"
    else
      PA_RESOLVED_PATH="$(grant_resolve "$PA_PATH")"
    fi
    ;;
  *) PA_EFFECTS="?${PA_TAB}bionic cannot read what this tool does${PA_TAB}$PA_TOOL" ;;
esac

# The reserved table is asked about the place as well as the spelling: a path typed and resolved, and for Bash every
# path line the reader printed, with the home directory as a fact (a recursive read of it reaches every credential
# store). Either matching is the category. Past PA_EFFECTS_MAX the command is denied anyway.
PA_STAGE="checking the reserved table"
PA_CAT=""
if [ "$PA_BIG" = 0 ]; then
  case "$PA_TOOL" in
    Bash)
      PA_CAT="$(grant_reserved Bash "$PA_CMD")" || _pa_fail reserved $?
      if [ -z "$PA_CAT" ] && [ "$PA_MANY" = 0 ] && [ -n "$PA_RAW" ]; then
        PA_HOME=""
        case "$PA_NL$PA_RAW" in
          *"${PA_NL}RR$PA_TAB"*)
            [ -z "${HOME:-}" ] || PA_HOME="$(grant_resolve "$HOME")" || PA_HOME="" ;;
        esac
        PA_CAT="$(grant_reserved_effects "$PA_HOME" "$PA_RAW$PA_NL$PA_EFFECTS")" \
          || _pa_fail reserved-effects $?
      fi
      ;;
    Write|Edit|MultiEdit|NotebookEdit|Read)
      PA_CAT="$(grant_reserved "$PA_TOOL" "$PA_PATH")" || _pa_fail reserved $?
      if [ -z "$PA_CAT" ] && [ -n "$PA_RESOLVED_PATH" ] && [ "$PA_RESOLVED_PATH" != "$PA_PATH" ]; then
        PA_CAT="$(grant_reserved "$PA_TOOL" "${PA_RESOLVED_PATH#\?"$PA_TAB"}")" \
          || _pa_fail reserved $?
      fi
      ;;
  esac
fi

PA_STAGE="deciding"
PA_VERDICT="$(grant_decide "$PA_CLASS" "$GRANT_WRITE_ROOTS" "$GRANT_DELETE_ROOTS" "$PA_EFFECTS" "$PA_CAT" "$GRANT_MAIN_ROOT" 2>/dev/null)" \
  || _pa_fail decide $?

# _pa_gate <category> — the gate request for the lead: one line per distinct request
# (same asker, category and head), appended to .bionic/tmp/gate-<lead sid>.state. A symlink at
# any level of that path is refused, never followed.
_pa_gate() {
  local f="$BIONIC_ROOT/.bionic/tmp/gate-$BIONIC_SID.state" head key
  { [ ! -L "$BIONIC_ROOT/.bionic" ] && [ ! -L "$BIONIC_ROOT/.bionic/tmp" ] && [ ! -L "$f" ]; } || return 1
  [ ! -e "$f" ] || [ -f "$f" ] || return 1
  head="$(_pa_clean "$PA_HEAD" 120)"
  key="|session=$(_pa_clean "$BIONIC_SID")|asker=$(_pa_clean "$PA_ASKER")|category=$1|head=$head"
  if [ -f "$f" ] && PA_GATE_KEY="$key" awk '
      BEGIN { k = ENVIRON["PA_GATE_KEY"]; m = length(k) }
      { n = length($0); if (n >= m && substr($0, n - m + 1) == k) { found = 1; exit } }
      END { exit !found }' "$f" 2>/dev/null; then
    return 0
  fi
  printf 'gate/v1|at=%s%s\n' "$(iso_now)" "$key" >> "$f" 2>/dev/null
}

PA_STAGE="answering"
PA_KIND="${PA_VERDICT%%"$PA_TAB"*}"
PA_REST="${PA_VERDICT#*"$PA_TAB"}"
case "$PA_KIND" in
  allow)
    case "$PA_NL$PA_EFFECTS" in
      *"${PA_NL}W$PA_TAB"*|*"${PA_NL}D$PA_TAB"*) _pa_finish allow "every effect is inside the workspace" ;;
      *) _pa_finish allow "no effect: nothing is written or deleted" ;;
    esac
    ;;
  deny-fix)
    grant_deny_words deny-fix "$PA_REST"
    _pa_finish deny-fix "$GRANT_DENY_REASON" "$GRANT_DENY_MESSAGE"
    ;;
  deny-reserved)
    grant_deny_words deny-reserved "$PA_REST"
    PA_GATED=""
    _pa_gate "$GRANT_DENY_CATEGORY" || PA_GATED=" (the gate request could not be recorded: the gate file was refused)"
    _pa_finish deny-reserved "$GRANT_DENY_CATEGORY: $GRANT_DENY_REASON$PA_GATED" "$GRANT_DENY_MESSAGE"
    ;;
  *)
    _pa_fail no-verdict
    ;;
esac
