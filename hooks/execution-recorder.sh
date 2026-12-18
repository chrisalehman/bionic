#!/bin/bash
# hooks/execution-recorder.sh — records what actually ran. One script, three registrations:
#   PostToolUse|Bash  — a commit no wall admitted is named in the run's log, and a call that ran closes its asker's
#                       questions (lib/acts.sh).
#   PostToolUse|Agent — ARM 2, the roster: a spawned dispatch's `intended` row is appended again as `confirmed`.
#   SubagentStart     — ARM 3, the identification: the agent's transcript-form id is joined onto its row as
#                       `identified`, and the dispatch terms and a reader's checks are pushed to it.
# PostToolUse, since only then has the tool run. It never blocks: every failure exits 0 having recorded nothing, so a
# row left `intended` says the dispatch never spawned. Inert unless the session is engaged.
# [WALL: tests/execution-recorder.test.sh]

set -uo pipefail

ROSTER_VERSION="v1"

BIONIC_INPUT=$(cat)
_jq() { printf '%s' "$BIONIC_INPUT" | jq -r "$1 // empty" 2>/dev/null; }

TOOL_NAME=$(_jq '.tool_name')
# SubagentStart carries no tool_name; its event is read only past the two hot paths, which pay nothing for it.
IS_START=""
case "$TOOL_NAME" in
  Bash|Agent) : ;;
  *) [ "$(_jq '.hook_event_name')" = "SubagentStart" ] || exit 0; IS_START=1 ;;
esac
# hooks/hooks.json registers SubagentStart once bare (the terms, the joins, every roster write) and once per reading
# question, the question its one argument; on any other event the argument means no work.
START_QUESTION="${1-}"
[ -z "$START_QUESTION" ] || [ -n "$IS_START" ] || exit 0

# A roster value is folded by lib/fields.sh `line_field_clean`, as the dispatch wall folds its own:
# a `|` forges a field and a newline a row.

# Registered on every Bash call and every dispatch: the cheap tests come before anything costly.

if [ -n "$IS_START" ]; then
  # `agent_id` keys the row: the transcript form, the string ARM 2 records from `tool_response.agentId` and the
  # landing sweep reads in `background_tasks[].id`. `agent_type` is the subagent TYPE for a plain dispatch and the
  # NAME for a named teammate, the only field that identifies one.
  START_TYPE=$(_jq '.agent_type')
  START_ID=$(_jq '.agent_id')
  [ -n "$START_ID" ] || exit 0
elif [ "$TOOL_NAME" = "Bash" ]; then
  # The screen starts no program.
  REC_ASKED=""
  for _ra in "${0%/*}/../scripts/lib/acts.sh" "${0%/*}/../payload/scripts/lib/acts.sh"; do
    # shellcheck source=/dev/null
    [ -r "$_ra" ] && . "$_ra" && break
  done
  ! declare -F acts_screen >/dev/null 2>&1 || ! acts_screen "$BIONIC_INPUT" || REC_ASKED=1
  case "$BIONIC_INPUT" in *commit*) : ;; *) [ -n "$REC_ASKED" ] || exit 0 ;; esac
else
  # An async launch returns `tool_response.agentId`; a teammate spawn returns `tool_response.agent_id`.
  AGENT_ID=$(_jq '.tool_response.agentId // .tool_response.agent_id')
  TOOL_USE_ID=$(_jq '.tool_use_id')
  # The dispatch name arrives only here, beside the id; an unnamed dispatch keeps the launch row's name.
  DISPATCH_NAME=$(_jq '.tool_input.name')
  # The platform's own word for the branch it took decides the id's namespace, never the id's shape.
  DISPATCH_STATUS=$(_jq '.tool_response.status')
  TEAMMATE_ID=$(_jq '.tool_response.teammate_id // .tool_response.agent_id')
  [ -n "$AGENT_ID" ] && [ -n "$TOOL_USE_ID" ] || exit 0
fi

# Fail open: a roster row is advisory or repeatable, and a refusing hook would hold every session hostage.
BIONIC_LIB_WANT="context.sh root.sh run.sh session.sh resources.sh roster.sh"
# Find the library through lib/loader.sh beside this hook; payload/scripts/lib/loader.sh says how.
_bl_dir="$(dirname "$0")"; _bl_l="$_bl_dir/../scripts/lib/loader.sh"; [ -r "$_bl_l" ] || _bl_l="$_bl_dir/../payload/scripts/lib/loader.sh"
# shellcheck source=/dev/null
if [ -r "$_bl_l" ]; then . "$_bl_l"; bionic_load; else
  BIONIC_LIB=""; BIONIC_LIB_MISSING="${BIONIC_LIB_WANT%% *}"; BIONIC_LIB_CANDS="$_bl_dir/../scripts/lib, $_bl_dir/../payload/scripts/lib"
  loader_fail_open() { echo "$1: library $BIONIC_LIB_MISSING not found at $BIONIC_LIB_CANDS — hook stepping aside; run /bionic:doctor" >&2; exit 0; }
  loader_fail_closed() { set -- "$1"; [ "${#1}" -le 25 ] || set -- "${1:0:24}…"; echo "bionic: load refused — $1 cannot load the bionic library (run /bionic:doctor)" >&2; exit 2; }
fi
if [ -n "$BIONIC_LIB_MISSING" ]; then loader_fail_open "execution-recorder"; fi
# shellcheck source=/dev/null
. "$BIONIC_LIB/context.sh"
bionic_engaged_raw || exit 0
# shellcheck source=/dev/null
. "$BIONIC_LIB/root.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/run.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/session.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/resources.sh"
# Fields are read by key, never by place: `line_field` in the shell, `line_kv_of` in awk (lib/fields.sh).
bionic_need fields.sh line_field_v
# roster.sh is wanted but sourced lazily by `roster_sh_load`, only on the start paths that need it, so a Bash call or
# a confirmation does not parse it.
roster_sh_load() {
  [ -n "${_ROSTER_SH_LOADED:-}" ] && return 0
  _ROSTER_SH_LOADED=1
# shellcheck source=/dev/null
. "$BIONIC_LIB/roster.sh"
}

# `bionic_context` maps a linked worktree onto its main repository's `.bionic` (lib/root.sh `project_root`), so the
# writer and the readers share one roster, and shape-checks the session key before it names a file.
bionic_context 2>/dev/null || exit 0
[ -d "$BIONIC_ROOT" ] || exit 0

# A session that never invoked canonical-sdlc sees nothing from this hook (`engaged_session`, lib/run.sh).
[ "$BIONIC_ENGAGED" = 1 ] || exit 0

if [ -z "$IS_START" ] && [ "$TOOL_NAME" = "Bash" ]; then
  _re='"tool_use_id"[[:space:]]*:[[:space:]]*"([A-Za-z0-9_-]+)"'; _a="$BIONIC_ROOT/.bionic/tmp/admit-$BIONIC_SID.state"
  [[ $BIONIC_INPUT =~ $_re ]] && _id="${BASH_REMATCH[1]}" && [ ! -L "$BIONIC_ROOT/.bionic" ] && [ ! -L "${_a%/*}" ] || exit 0
  if [ -n "$REC_ASKED" ] && OWED_ROOT="$BIONIC_ROOT" OWED_SID="$BIONIC_SID" acts_asked_open; then
    _by="$(_jq '.agent_id')"
    OWED_ROOT="$BIONIC_ROOT" OWED_SID="$BIONIC_SID" acts_record_past "${_by:+agent $_by}" "" ran >/dev/null 2>&1 || :
  fi
  case "$BIONIC_INPUT" in *commit*) : ;; *) exit 0 ;; esac
  if [ -f "$_a" ]; then while IFS= read -r _l; do [ "$_l" != "$_id" ] || exit 0; done < "$_a"; fi
  COMMAND=$(_jq '.tool_input.command')
  bionic_need git-argv.sh git_argv_has_sub && git_argv_has_sub "$COMMAND" commit && bionic_need walls.sh _eg_git_cwd || exit 0
  _eg_git_cwd commit
  _head=$(git -C "$_EG_CWD" rev-parse --verify -q HEAD 2>/dev/null) && _plan=$(session_plan "$BIONIC_ROOT" "$BIONIC_SID" 2>/dev/null) \
    && [ -n "$_plan" ] && bionic_need line.sh line_hand_event || exit 0
  line_hand_event "$_plan" commit-unjudged "no wall admitted the call that made it" "commit=$_head" "tool_use_id=$_id" >/dev/null 2>&1
  exit 0
fi

# Engagement, not a run, scopes this hook, as it does the dispatch wall: a dispatch precedes its plan at Step 0, and a
# landing verdict owed on an agent is owed after the run closes.


# A hostile repo controls its .bionic/: a symlink at any level is refused, never followed. Not recording only makes
# the later stop refuse.
STATE_DIR="$BIONIC_ROOT/.bionic/tmp"
ROSTER_FILE="$STATE_DIR/roster-${BIONIC_SID}.state"
[ -L "$BIONIC_ROOT/.bionic" ] && exit 0
[ -L "$STATE_DIR" ] && exit 0

# A resume carries an id this session's roster already holds, beside a fresh `launched_at`; the earliest is kept, so a
# deliverable written before the resume does not read stale. With `last`, the latest: after `extend`, which appends a
# fresh row for the same id, the contract at an ack is the extend's. Keyed by id, never by name: a name dispatched
# twice is two agents.
launch_for_agent() {  # <agent-id> [last] -> the earliest (or last) launched_at for that id this session, or empty
  local aid="$1" line found="" lf
  [ -n "$aid" ] || return 0
  [ -f "$ROSTER_FILE" ] || return 0
  while IFS= read -r line; do
    case "$line" in '#'*|'') continue ;; esac
    case "$line" in "roster-state/${ROSTER_VERSION}|"*) : ;; *) continue ;; esac
    # An in-shell superset match first, so the exact `line_field` reads run only on the few rows that can match.
    case "$line" in
      *"|agent_id=$aid"|*"|agent_id=$aid|"*) : ;;
      *) continue ;;
    esac
    [ "$(line_field "$line" agent_id)" = "$aid" ] || continue
    [ "$(line_field "$line" session)" = "$BIONIC_SID" ] || continue
    lf=$(line_field "$line" launched_at)
    [ -n "$lf" ] || continue
    found="$lf"
    [ "${2:-}" = last ] || break
  done < "$ROSTER_FILE"
  printf '%s' "$found"
  return 0
}

# An `amend <id>` for an agent no start placed writes a `status=unplaced` row. The row that places the agent later is
# the id's last, the one the budget wall reads, so it also takes the unplaced row's `suites_allowed=` and
# `re_executes=`: the union, its own first, `none` read as no suite.
unplaced_carry() {  # <the placing row> <agent id> -> that row, carrying the id's amended set
  local _uc_up
  [ -n "$2" ] && [ -f "$ROSTER_FILE" ] || { printf '%s' "$1"; return 0; }
  _uc_up=$(awk -v id="$2" -v sid="$BIONIC_SID" -v pre="roster-state/${ROSTER_VERSION}|" "$_LINE_FIELDS_AWK"'
    index($0, pre) == 1 && line_kv_of($0, "agent_id") == id && line_kv_of($0, "session") == sid && line_kv_of($0, "status") == "unplaced" { row = $0 }
    END { if (row != "") print row }' "$ROSTER_FILE" 2>/dev/null)
  [ -n "$_uc_up" ] || { printf '%s' "$1"; return 0; }
  printf '%s' "$1" | UC_SA="$(line_field "$_uc_up" suites_allowed)" UC_RX="$(line_field "$_uc_up" re_executes)" awk '
    function suites(own,   n, i, a, out, seen) {
      n = split(own " " ENVIRON["UC_SA"], a, /[ ,]+/)
      for (i = 1; i <= n; i++) if (a[i] != "" && a[i] != "none" && !(a[i] in seen)) { seen[a[i]] = 1; out = out (out == "" ? "" : " ") a[i] }
      return out
    }
    function runs(own,   n, i, k, a, out, seen, src) {
      src[1] = own; src[2] = ENVIRON["UC_RX"]
      for (k = 1; k <= 2; k++) {
        n = split(src[k], a, "`")
        for (i = 2; i <= n; i += 2) if (a[i] != "" && !(a[i] in seen)) { seen[a[i]] = 1; out = out (out == "" ? "" : " ") "`" a[i] "`" }
      }
      return out
    }
    BEGIN { RS = "|"; ORS = ""; sseen = 0; rseen = 0 }
    {
      f = $0
      if (!sseen && f ~ /^suites_allowed=/) { sseen = 1; v = suites(substr(f, 16)); if (v != "") f = "suites_allowed=" v }
      if (!rseen && f ~ /^re_executes=/)    { rseen = 1; v = runs(substr(f, 13));   if (v != "") f = "re_executes=" v }
      printf "%s%s", (NR > 1 ? "|" : ""), f
    }
    END {
      if (!sseen) { v = suites(""); if (v != "") printf "|suites_allowed=%s", v }
      if (!rseen) { v = runs("");   if (v != "") printf "|re_executes=%s", v }
    }'
}

START_CONTEXT_DIR=$(cd "$BIONIC_LIB/../../context" 2>/dev/null && pwd) \
  || START_CONTEXT_DIR="$BIONIC_LIB/../../context"
# start_pushed: the context files a question set's registrations push, by name without `.md`, in the deal's order:
# `checks-<q>` per question, then `severity` beside every question; with `on-disk`, only files the plugin has. Both
# placing writes ask it, since either can be the id's last row; `proof-add review` reads `severity` off `pushed=`.
start_pushed() {  # <questions, comma-joined> [on-disk] -> the names, comma-joined; nothing for none
  local _sp_n _sp_q _sp_out=""
  [ -z "$1" ] || bionic_need proof.sh proof_question_ok || return 0
  for _sp_q in ${1:+$PROOF_QUESTIONS severity}; do
    case "$_sp_q" in
      severity) _sp_n=severity ;;
      *)        case ",$1," in *",$_sp_q,"*) _sp_n="checks-$_sp_q" ;; *) continue ;; esac ;;
    esac
    [ "${2-}" != on-disk ] || [ -r "$START_CONTEXT_DIR/$_sp_n.md" ] || continue
    _sp_out="${_sp_out:+$_sp_out,}$_sp_n"
  done
  printf '%s' "$_sp_out"
}
# The one writer of `pushed=`, substituted or appended: every reader takes a key's first match.
pushed_onto() {  # <a placing row> -> that row, carrying `pushed=`
  local _po_pu
  _po_pu=$(start_pushed "$(line_field "$1" questions)" on-disk)
  [ -n "$_po_pu" ] || { printf '%s' "$1"; return 0; }
  printf '%s' "$1" | awk -v pu="$_po_pu" '
    BEGIN { RS = "|"; ORS = ""; seen = 0 }
    {
      f = $0
      if (f ~ /^pushed=/) { f = "pushed=" pu; seen = 1 }
      printf "%s%s", (NR > 1 ? "|" : ""), f
    }
    END { if (!seen) printf "|pushed=%s", pu }'
}

# ARM 2 — the roster (PostToolUse|Agent). The launch wrote an `intended` row keyed by `tool_use_id`; this event carries
# that key and the spawned agent's id. An async launch returns the transcript form, which every by-id wall matches. A
# teammate spawn returns the addressing form (`name@session-…`), which no later payload carries: it goes in
# `teammate_id=` and `agent_id=` stays empty until ARM 3 brings the transcript form, since a wrong-namespace id would
# turn the foreign-session wall's "unknown" into "wrong".
# Completion is an append, never a rewrite: the dispatch wall appends without a lock, so a read-modify-write here would
# drop a row appended meanwhile. Readers take the last row for a `tool_use_id`. Every field is copied from the row on
# disk or read from this payload. A dispatch with no `intended` row is never confirmed.
if [ "$TOOL_NAME" = "Agent" ]; then
  [ -f "$ROSTER_FILE" ] || exit 0
  [ -L "$ROSTER_FILE" ] && exit 0

  ROW=""
  while IFS= read -r line; do
    case "$line" in '#'*|'') continue ;; esac
    case "$line" in "roster-state/${ROSTER_VERSION}|"*) : ;; *) continue ;; esac
    # A superset prefilter, quoted, matching mid-row and end-of-row; the exact `line_field` checks decide. Three
    # line_field calls on every row would outlast the 10 s timeout on a long roster.
    case "$line" in
      *"|tool_use_id=$TOOL_USE_ID"|*"|tool_use_id=$TOOL_USE_ID|"*) : ;;
      *) continue ;;
    esac
    [ "$(line_field "$line" tool_use_id)" = "$TOOL_USE_ID" ] || continue
    [ "$(line_field "$line" session)" = "$BIONIC_SID" ] || continue
    # The launch's last state decides: `intended`, the admitted launch line; `launching`, a wall the host cut off
    # after it recorded the launch; `refused`, a launch the wall refused, which nothing confirms.
    case "$(line_field "$line" status)" in intended|launching) ROW="$line" ;; refused) ROW="" ;; esac
  done < "$ROSTER_FILE"
  [ -n "$ROW" ] || exit 0
  # A cut-off wall wrote no launch line, so the call's return writes it from the recorded row, as the wall would have.
  case "$ROW" in
    *"|status=launching|"*)
      ROW="${ROW/|status=launching|/|status=intended|}"
      printf '%s\n' "$ROW" >> "$ROSTER_FILE" 2>/dev/null || exit 0 ;;
  esac

  AGENT_ID=$(line_field_clean "$AGENT_ID" 200)
  [ -n "$AGENT_ID" ] || exit 0

  ROW_AGENT_ID="$AGENT_ID"
  ROW_TEAMMATE_ID=""
  if [ "$DISPATCH_STATUS" = "teammate_spawned" ]; then
    ROW_TEAMMATE_ID=$(line_field_clean "$TEAMMATE_ID" 200)
    [ -n "$ROW_TEAMMATE_ID" ] || exit 0
    ROW_AGENT_ID=""
  fi

  # A resume's completion keeps the id's first launch (launch_for_agent); teammate mode has no id yet.
  PRIOR_LAUNCH=""
  [ -n "$ROW_AGENT_ID" ] && PRIOR_LAUNCH=$(launch_for_agent "$ROW_AGENT_ID")

  # Only the confirmed fields change; every other field stays as the brief put it. `teammate_id` is substituted or
  # appended, and written only in teammate mode: its presence names the namespace.
  ROW_NAME=$(line_field_clean "$DISPATCH_NAME" 200)

  COMPLETED=$(printf '%s' "$ROW" | awk -v id="$ROW_AGENT_ID" -v tid="$ROW_TEAMMATE_ID" -v pl="$PRIOR_LAUNCH" -v nm="$ROW_NAME" '
    BEGIN { RS = "|"; ORS = ""; seen = 0 }
    {
      f = $0
      if (f ~ /^status=/)   f = "status=confirmed"
      if (f ~ /^agent_id=/) f = "agent_id=" id
      if (nm != "" && f ~ /^name=/) f = "name=" nm
      if (tid != "" && f ~ /^teammate_id=/) { f = "teammate_id=" tid; seen = 1 }
      if (pl != "" && f ~ /^launched_at=/) f = "launched_at=" pl
      printf "%s%s", (NR > 1 ? "|" : ""), f
    }
    END { if (tid != "" && !seen) printf "|teammate_id=%s", tid }')
  # The amended set (`unplaced_carry`) and what the start pushed ride the placing row.
  [ -n "$ROW_AGENT_ID" ] && COMPLETED=$(unplaced_carry "$COMPLETED" "$ROW_AGENT_ID")
  COMPLETED=$(pushed_onto "$COMPLETED")
  printf '%s\n' "$COMPLETED" >> "$ROSTER_FILE" 2>/dev/null || exit 0

  # No bound on the roster: a row is a contract (the progress path, cadence and claim the stop's look reads), and
  # evicting a live agent's row would permit its stop. The prefilter keeps the cost linear.
  exit 0
fi

# ARM 3 — the identification (SubagentStart). The transcript-form id first appears here. The join is by that id,
# within this session's roster and re-checked against `session=`. An `intended` row has no id until ARM 2 completes
# it, so a plain dispatch whose call has not returned is joined by its type, and a teammate, whose confirmed row has
# no id, by its name; lib/roster.sh `roster_row_for_id` holds the rule for the rows after. The latest row for an id
# speaks for it. A start on no row of ours writes nothing. Every field is copied forward: the sweeper reads the
# whole contract off a name's latest row.
if [ -n "$IS_START" ]; then
  bionic_need time.sh _time_epoch
  # The push. A `bionic:*` agent_type is owed payload/context/survival.md as `additionalContext`, decided before any
  # join so delivery never needs a row; a teammate, whose agent_type is its name, is owed it by its joined row's
  # `subagent_type=`, and it is printed at most once. A reader's row gets the files `start_pushed` names. A missing
  # file logs one stderr line; the hook never fails.
  # The harness hands a hook's additionalContext whole only up to 10,000 characters, so it is one string per file and
  # one registration per string (hooks/hooks.json): the bare one pushes survival.md and alone writes to the roster;
  # each question registration (`$START_QUESTION`) pushes its file when the row carries its question, and writes
  # nothing. They run in any order, at once; each string names itself on line one. A string over
  # BIONIC_START_PUSH_MAX, counted in UTF-16 code units as the harness counts, is replaced by one line naming the file.
  BIONIC_START_PUSH_MAX=9500
  push_string() {  # <the file the string came from> [<the string pushed in its place when over>] — the string on stdin; prints one line
    local _ps_json _ps_n
    _ps_json=$(jq -Rsc --argjson max "$BIONIC_START_PUSH_MAX" '
      ([explode[] | if . > 65535 then 2 else 1 end] | add // 0) as $n
      | if $n <= $max then {hookSpecificOutput:{hookEventName:"SubagentStart",additionalContext:.}}
        else {over:$n} end' 2>/dev/null) || return 1
    case "$_ps_json" in
      '{"over":'*)
        _ps_n="${_ps_json#\{\"over\":}"; _ps_n="${_ps_n%\}}"
        if [ -n "${2:-}" ]; then
          echo "execution-recorder: the start push of $1 is $_ps_n characters, over BIONIC_START_PUSH_MAX=$BIONIC_START_PUSH_MAX — pushed the shorter form instead" >&2
          printf '%s\n' "$2" | push_string "$1"
          return
        fi
        echo "execution-recorder: the start push of $1 is $_ps_n characters, over BIONIC_START_PUSH_MAX=$BIONIC_START_PUSH_MAX — pushed one line naming the file instead" >&2
        jq -nc --arg p "$1" \
          '{hookSpecificOutput:{hookEventName:"SubagentStart",additionalContext:("Read this file before anything else: " + $p)}}' \
          2>/dev/null ;;
      *) printf '%s\n' "$_ps_json" ;;
    esac
  }
  deliver_context() {  # <name> <its naming line> <what it is, for the log>
    local _dc_f="$START_CONTEXT_DIR/$1.md"
    if [ ! -r "$_dc_f" ]; then
      echo "execution-recorder: $3 not found at $_dc_f — nothing pushed for $1" >&2
      return 0
    fi
    { printf '%s\n' "$2"; cat "$_dc_f"; } | push_string "$_dc_f"
  }
  # The joins, one copy each, asked by the terms registration (which writes) and a question registration (which reads),
  # so one start is never placed on two rows.
  name_join_row() {  # <name> -> the last intended|confirmed row of this session carrying that name
    local _nj_line _nj_row=""
    while IFS= read -r _nj_line; do
      case "$_nj_line" in '#'*|'') continue ;; esac
      case "$_nj_line" in "roster-state/${ROSTER_VERSION}|"*) : ;; *) continue ;; esac
      case "$_nj_line" in
        *"|name=$1"|*"|name=$1|"*) : ;;
        *) continue ;;
      esac
      [ "$(line_field "$_nj_line" name)" = "$1" ] || continue
      case "$(line_field "$_nj_line" status)" in intended|confirmed) : ;; *) continue ;; esac
      [ "$(line_field "$_nj_line" session)" = "$BIONIC_SID" ] || continue
      _nj_row="$_nj_line"
    done < "$ROSTER_FILE"
    [ -z "$_nj_row" ] || printf '%s\n' "$_nj_row"
  }
  # A launch is a type-join candidate only when a start can still be its agent's: this plan's (`plan=` as the dispatch
  # wall stamps it, empty reads `none`), not acked since its launch (`_roster_discharged`), its stamp readable.
  # The window picks a group: the candidates launched within START_JOIN_WINDOW_S, or all when none is, since a
  # foreground start follows its launch by however long the permission prompt stood. A group of one is joined; several
  # cannot be told apart, so none is, and the call's return places each by `tool_use_id`. A stamp later than now reads
  # as now. Left open (operational-rules.md): a start whose dispatch wrote no launch row, beside one dead launch, is
  # joined to it.
  START_JOIN_WINDOW_S=300
  # One clock per start: its registrations run as separate processes, and each reading its own `date` at the window's
  # edge could place the start on one launch and push another's checks. The first writes its reading to
  # `start-clock-<session>.<agent id>.state`, linked into place whole; the rest read it. A reading more than
  # START_CLOCK_SHARE_S from the reader's clock is another start's and is replaced; BIONIC_NOW_EPOCH pins it. The files
  # are lib/patrol.sh's `start-clock` class; each new one sweeps this session's files older than START_CLOCK_KEEP_S, and
  # a placed start removes its own.
  START_CLOCK_SHARE_S=10
  START_CLOCK_KEEP_S=30
  start_clock_path() {  # -> this start's clock file, or nothing when its id cannot name one
    case "$START_ID" in ''|*[!A-Za-z0-9._@-]*) return 1 ;; esac
    printf '%s/start-clock-%s.%s.state' "$STATE_DIR" "$BIONIC_SID" "$START_ID"
  }
  start_clock_sweep() {  # this session's clock files no start judging now can share are removed
    local _cs_f _cs_r
    for _cs_f in "$STATE_DIR/start-clock-${BIONIC_SID}".*.state; do
      { [ -f "$_cs_f" ] && [ ! -L "$_cs_f" ]; } || continue
      _cs_r=$(head -c 20 "$_cs_f" 2>/dev/null | tr -d '\n')
      case "$_cs_r" in
        ''|*[!0-9]*|0?*|?????????????*) rm -f "$_cs_f"; continue ;;
      esac
      [ "$((START_NOW - _cs_r))" -le "$START_CLOCK_KEEP_S" ] && [ "$((_cs_r - START_NOW))" -le "$START_CLOCK_KEEP_S" ] \
        || rm -f "$_cs_f"
    done
    return 0
  }
  START_NOW=""
  clock_share() {  # <a reading> -> 0 when it is this start's: within START_CLOCK_SHARE_S of START_NOW
    case "$1" in ''|*[!0-9]*) return 1 ;; esac
    [ "$((START_NOW - $1))" -le "$START_CLOCK_SHARE_S" ] && [ "$(($1 - START_NOW))" -le "$START_CLOCK_SHARE_S" ]
  }
  start_clock() {  # -> START_NOW, epoch seconds: one reading per start, shared by its registrations
    [ -z "$START_NOW" ] || return 0
    local _sc_f _sc_was _sc_tmp
    START_NOW=$(time_now)
    _sc_f=$(start_clock_path) || return 0
    { [ -d "$STATE_DIR" ] && [ ! -L "$STATE_DIR" ] && [ ! -L "$_sc_f" ]; } || return 0
    _sc_was=$(head -c 20 "$_sc_f" 2>/dev/null | tr -d '\n')
    if clock_share "$_sc_was"; then START_NOW="$_sc_was"; return 0; fi
    _sc_tmp=$(mktemp "$STATE_DIR/.start-clock.XXXXXX" 2>/dev/null) || return 0
    printf '%s\n' "$START_NOW" > "$_sc_tmp"
    if ln "$_sc_tmp" "$_sc_f" 2>/dev/null; then
      rm -f "$_sc_tmp"
      start_clock_sweep
      return 0
    fi
    _sc_was=$(head -c 20 "$_sc_f" 2>/dev/null | tr -d '\n')
    if clock_share "$_sc_was"; then START_NOW="$_sc_was"; rm -f "$_sc_tmp"; return 0; fi
    mv -f "$_sc_tmp" "$_sc_f" 2>/dev/null || rm -f "$_sc_tmp"
    return 0
  }
  type_join_candidates() {  # <subagent type> -> the candidate count, then each candidate's row
    local _tj_plan _tj_nowiso _tj_from _tj_ledger="$STATE_DIR/sweeper-${BIONIC_SID}.state"
    roster_sh_load
    _tj_plan=$(line_field_clean "$(session_plan "$BIONIC_ROOT" "$BIONIC_SID" 2>/dev/null)" 400)
    [ -n "$_tj_plan" ] || _tj_plan="none"
    start_clock
    _tj_nowiso=$(epoch_iso "$START_NOW")
    _tj_from=$(epoch_iso "$((START_NOW - START_JOIN_WINDOW_S))")
    { [ -f "$_tj_ledger" ] && [ ! -L "$_tj_ledger" ] && [ -r "$_tj_ledger" ]; } || _tj_ledger=""
    TJ_LEDGER="$_tj_ledger" \
    awk -v sid="$BIONIC_SID" -v ty="$1" -v plan="$_tj_plan" -v from="$_tj_from" -v now="$_tj_nowiso" \
        -v me="$START_ID" -v pre="roster-state/${ROSTER_VERSION}|" "$_ROSTER_OPEN_AWK"'
      BEGIN { _roster_acks(ENVIRON["TJ_LEDGER"], ACK) }
      index($0, "start-claim/v1|") == 1 {
        if (_roster_kv($0, "session") != sid) next
        cu = _roster_kv($0, "launch")
        if (cu != "" && !(cu in claimer)) claimer[cu] = _roster_kv($0, "claimed_by")
        next
      }
      index($0, pre) == 1 {
        if (_roster_kv($0, "session") != sid) next
        u = _roster_kv($0, "tool_use_id"); if (u == "") next
        if (!(u in last)) order[++n] = u
        last[u] = $0
        if (_roster_kv($0, "agent_id") != "" || _roster_kv($0, "teammate_id") != "") claimed[u] = 1
      }
      END {
        c = 0; o = 0; mine = ""
        for (i = 1; i <= n; i++) {
          u = order[i]
          if (u in claimed) continue
          st = _roster_kv(last[u], "status")
          if (st != "intended" && st != "confirmed") continue
          if (_roster_kv(last[u], "subagent_type") != ty) continue
          p = _roster_kv(last[u], "plan"); if (p == "") p = "none"
          if (p != plan) continue
          nm = _roster_kv(last[u], "name"); if (nm == "") nm = "(unnamed)"
          at = _roster_occupied_at(last[u])
          if ((nm in ACK) && _roster_discharged(at, ACK[nm])) continue
          if (!_roster_stamp_ok(at)) continue
          if (u in claimer) {
            if (claimer[u] == me) { mine = last[u] }
            continue
          }
          if (_roster_stamp_ok(now) && at "" > now "") at = now
          if (_roster_stamp_ok(from) && at "" >= from "") { pick[++c] = last[u]; continue }
          late[++o] = last[u]
        }
        if (mine != "") { print "1 mine"; print mine; exit }
        if (c == 0) { c = o; for (i = 1; i <= o; i++) pick[i] = late[i] }
        print c
        for (i = 1; i <= c; i++) print pick[i]
      }' "$ROSTER_FILE" 2>/dev/null
  }
  # A launch is claimed by one O_APPEND `start-claim/v1` line, since two starts judging at once could join one launch:
  # the first claim in file order holds, and the claimer judges again, so the loser judges without it. Only the terms
  # registration claims; a question registration reads the claims. A claim is never released.
  launch_claim() {  # <tool_use_id> -> one claim line for this start's agent id, appended to the roster
    case "$1" in ''|*'|'*) return 0 ;; esac
    printf 'start-claim/v1|at=%s|session=%s|launch=%s|claimed_by=%s\n' \
      "$(iso_now)" "$BIONIC_SID" "$1" "$START_ID" >> "$ROSTER_FILE" 2>/dev/null
    return 0
  }
  type_join_pick() {  # <subagent type> -> what type_join_candidates prints, a group of one claimed first
    local _tp_out _tp_n _tp_u _tp_i=0
    start_clock
    while :; do
      _tp_out=$(type_join_candidates "$1")
      _tp_n="${_tp_out%%$'\n'*}"
      case "$_tp_n" in
        "1 mine") _tp_out="1${_tp_out#1 mine}"; break ;;
        1) : ;;
        *) break ;;
      esac
      _tp_u=$(line_field "${_tp_out#*$'\n'}" tool_use_id)
      _tp_i=$((_tp_i + 1))
      if [ -z "$_tp_u" ] || [ "$_tp_i" -gt 16 ]; then _tp_out=0; break; fi
      launch_claim "$_tp_u"
    done
    printf '%s\n' "$_tp_out"
  }
  # When a start cannot be placed and its candidates carry different `questions=`, no checks file is pushed, so the
  # terms registration appends one `start-unchecked/v1` line; `session-poker.sh tick` prints it once.
  unchecked_start_record() {  # <the candidate rows, one per line>
    local _us_l _us_sets _us_names=""
    _us_sets=$(while IFS= read -r _us_l; do [ -n "$_us_l" ] && printf '%s\n' "$(line_field "$_us_l" questions)"; done <<< "$1" | sort -u)
    [ "$(printf '%s\n' "$_us_sets" | grep -c '')" -gt 1 ] || return 0
    while IFS= read -r _us_l; do
      [ -n "$_us_l" ] || continue
      _us_l=$(line_field "$_us_l" name); [ -n "$_us_l" ] || _us_l="(unnamed)"
      _us_names="${_us_names:+$_us_names,}${_us_l//,/ }"
    done <<< "$1"
    printf 'start-unchecked/v1|event=start|at=%s|session=%s|agent_id=%s|role=%s|candidates=%s\n' \
      "$(iso_now)" "$BIONIC_SID" "$START_ID" "$START_TYPE" "$_us_names" \
      >> "$ROSTER_FILE" 2>/dev/null
    return 0
  }

  # A question registration reads the agent's row and pushes its one file or nothing. The row: the last of this session
  # carrying the agent's id, whatever its status (after the join, the `identified` row; on a resumed copy, what the
  # first start was pushed); else the joins the terms registration is about to make, through the same functions.
  # When several unplaceable candidates carry the same `questions=`, that set is pushed; when they differ, nothing is,
  # and stderr names them.
  if [ -n "$START_QUESTION" ]; then
    case "$START_QUESTION" in
      severity) START_NAME=severity; START_LINE="bionic severity scale"; START_WHAT="severity scale" ;;
      *) bionic_need proof.sh proof_question_ok && proof_question_ok "$START_QUESTION" || exit 0
         START_NAME="checks-$START_QUESTION"; START_LINE="bionic checks: $START_QUESTION"; START_WHAT="checks file" ;;
    esac
    [ -f "$ROSTER_FILE" ] && [ ! -L "$ROSTER_FILE" ] || exit 0
    START_ID=$(line_field_clean "$START_ID" 200)
    START_TYPE=$(line_field_clean "$START_TYPE" 200)
    [ -n "$START_ID" ] || exit 0
    roster_sh_load
    Q_ROW=$(awk -v id="$START_ID" -v sid="$BIONIC_SID" -v pre="roster-state/${ROSTER_VERSION}|" "$_ROSTER_OPEN_AWK"'
      index($0, pre) == 1 && _roster_kv($0, "agent_id") == id && _roster_kv($0, "session") == sid { row = $0 }
      END { if (row != "") print row }' "$ROSTER_FILE" 2>/dev/null)
    [ -n "$Q_ROW" ] || [ -z "$START_TYPE" ] || Q_ROW=$(name_join_row "$START_TYPE")
    Q_SET=""
    if [ -n "$Q_ROW" ]; then
      Q_SET=$(line_field "$Q_ROW" questions)
    else
      case "$START_TYPE" in
        bionic:*)
          # It claims nothing: the launch its own id claimed is its answer, one another claimed is no candidate.
          Q_PICK=$(type_join_candidates "$START_TYPE")
          case "${Q_PICK%%$'\n'*}" in "1 mine") Q_PICK="1${Q_PICK#1 mine}" ;; esac
          Q_N="${Q_PICK%%$'\n'*}"
          if [ "${Q_N:-0}" -ge 1 ] 2>/dev/null; then
            Q_CANDS="${Q_PICK#*$'\n'}"
            Q_SETS=$(while IFS= read -r _q_l; do printf '%s\n' "$(line_field "$_q_l" questions)"; done <<< "$Q_CANDS" | sort -u)
            if [ "$(printf '%s\n' "$Q_SETS" | grep -c '')" = 1 ]; then
              Q_SET="$Q_SETS"
            else
              Q_ANY=$(while IFS= read -r _q_l; do start_pushed "$_q_l"; printf ','; done <<< "$Q_SETS")
              case ",$Q_ANY," in
                *",$START_NAME,"*)
                  Q_NAMES=$(while IFS= read -r _q_l; do printf ' %s=%s' "$(line_field "$_q_l" name)" "$(line_field "$_q_l" questions)"; done <<< "$Q_CANDS")
                  echo "execution-recorder: agent $START_ID cannot be placed on one of the $Q_N launches of $START_TYPE, and they carry different questions= (name=questions:$Q_NAMES) — $START_NAME.md not pushed" >&2 ;;
              esac
            fi
          fi
          ;;
      esac
    fi
    case ",$(start_pushed "$Q_SET")," in *",$START_NAME,"*) deliver_context "$START_NAME" "$START_LINE" "$START_WHAT" ;; esac
    exit 0
  fi

  # A start the `agent_type` test marks bionic is owed the terms (`TERMS_OWED`): the joins deliver them once a row is
  # found, and the EXIT trap delivers them to a start that leaves before any is.
  TERMS_DELIVERED=""
  TERMS_OWED=""
  # The terms close with one line naming the agent's scratch directory, made here: `<scratch home>/<session>/<roster
  # name>/` (the agent id with no row). The home is judged before the mkdir, so no link is followed, and after it, for
  # its owner. A name that is no path segment, a home not ours, or a directory not made is logged and the line left out.
  TERMS_NAME=""
  scratch_line() {  # -> the scratch line, its directory made; nothing when it cannot be
    local _sl_leaf="${TERMS_NAME:-$(line_field_clean "$START_ID" 200)}" _sl_dir
    bionic_need roots.sh scratch_home
    scratch_home "$BIONIC_SID"
    _sl_dir="$SCRATCH_SESSION/$_sl_leaf"
    case "$_sl_leaf" in
      ''|.|..|*/*)
        echo "execution-recorder: [$_sl_leaf] is not one directory name — no scratch directory pushed to agent $START_ID" >&2
        return 0 ;;
    esac
    if [ -L "$_sl_dir" ] || ! { [ ! -e "$SCRATCH_HOME" ] && [ ! -L "$SCRATCH_HOME" ] || scratch_home_ours; } \
       || ! mkdir -p "$_sl_dir" 2>/dev/null || [ ! -d "$_sl_dir" ] || ! scratch_home_ours; then
      echo "execution-recorder: scratch directory $_sl_dir could not be made — the scratch line is left out" >&2
      return 0
    fi
    printf 'Your scratch directory is %s/ — nothing outside it is yours to write as scratch.\n' "$_sl_dir"
  }
  # The run's standing instructions ride every start, whatever its type, after the terms when it is owed them; over
  # the cap, the reader's question replaces them.
  START_IN=""; START_IN_Q=""
  start_instructions() {
    local _si_plan _si_l
    _si_plan=$(session_run "$BIONIC_ROOT" "$BIONIC_SID" 2>/dev/null) || return 0
    case "$_si_plan" in 'bound-open '*) _si_plan="${_si_plan#bound-open }" ;; *) return 0 ;; esac
    bionic_need reader.sh reader_instruct_lines && _si_l=$(reader_instruct_lines "$_si_plan" 2>/dev/null) || return 0
    [ -n "$_si_l" ] || return 0
    START_IN="Standing instructions the person gave in this run, in their words; each binds you until they lift it:
$_si_l"
    START_IN_Q="Standing instructions the person gave in this run bind you, and they are over this push's size: read them before anything else with bash ${BIONIC_LIB%/lib}/reader.sh $_si_plan instructions"
  }
  deliver_terms() {
    local _dt_f="$START_CONTEXT_DIR/survival.md" _dt_line _dt_t
    if [ ! -r "$_dt_f" ]; then
      echo "execution-recorder: survival terms not found at $_dt_f — printing nothing" >&2
      return 0
    fi
    _dt_line=$(scratch_line)
    _dt_t="$(<"$_dt_f")${_dt_line:+
$_dt_line}"
    printf '%s\n%s' "$_dt_t" "${START_IN:+$START_IN
}" | push_string "$_dt_f" "${START_IN:+$_dt_t
$START_IN_Q}" && TERMS_DELIVERED=1
  }
  deliver_instructions() {
    [ -n "$START_IN" ] || return 0
    printf '%s\n' "$START_IN" | push_string "the run's standing instructions" "$START_IN_Q" && TERMS_DELIVERED=1
  }
  case "$(line_field_clean "$START_TYPE" 200)" in
    bionic:*) TERMS_OWED=1 ;;
  esac
  start_instructions
  trap '[ -z "$TERMS_DELIVERED" ] && if [ -n "$TERMS_OWED" ]; then deliver_terms; else deliver_instructions; fi' EXIT

  [ -f "$ROSTER_FILE" ] || exit 0
  [ -L "$ROSTER_FILE" ] && exit 0

  # Folded before it is compared, so the needle is the value that was written.
  START_ID=$(line_field_clean "$START_ID" 200)
  [ -n "$START_ID" ] || exit 0

  # A second start of one id in one session is a resumed copy: a `/clear` loses the agent table, and a resume brings a
  # second process up against the first's contract. It is recorded, not refused: a SubagentStart hook cannot block
  # (exit 2 only shows stderr to the user), so `session-poker.sh tick` names it, and the dispatch wall's name-in-flight
  # arm is the door that closes. The id's last row says `identified` or `duplicate-start`, and its name is open by
  # `roster_open_names`, the one close predicate (an ack after the latest launch closes it). A closed name is being
  # reused, which is allowed. The predicate is asked only when that last row says the id started.
  DUP_PRIOR=$(awk -F'|' -v id="$START_ID" -v sid="$BIONIC_SID" "$_LINE_FIELDS_AWK"'
    /^roster-state\/v1\|/ {
      if (line_kv_of($0, "agent_id") != id) next
      if (line_kv_of($0, "session") != sid) next
      # The last row of the id, whatever its status: a resume writes a fresh intended/confirmed cycle first, a
      # duplicate start does not.
      row = $0; st = line_kv_of($0, "status")
      next
    }
    # Only `intended` or `confirmed` is a fresh cycle; `identified` and `duplicate-start` are starts.
    END { if (row != "" && (st == "identified" || st == "duplicate-start")) print row }
  ' "$ROSTER_FILE" 2>/dev/null) || DUP_PRIOR=""
  DUP_PRIOR_BEFORE="$DUP_PRIOR"
  [ -n "$DUP_PRIOR" ] && roster_sh_load
  if [ -n "$DUP_PRIOR" ]; then
    case "$DUP_PRIOR" in *"|name="*) DUP_NAME="${DUP_PRIOR#*|name=}"; DUP_NAME="${DUP_NAME%%|*}" ;; *) DUP_NAME="" ;; esac
    [ -n "$DUP_NAME" ] || DUP_NAME="(unnamed)"
    DUP_NAME="${DUP_NAME//$'\t'/ }"
    grep -qxF -- "$DUP_NAME" <<< "$(roster_open_names "$ROSTER_FILE" "$STATE_DIR/sweeper-${BIONIC_SID}.state" "$BIONIC_SID")" || DUP_PRIOR=""
  fi
  # A duplicate reading whose name the ack has closed is a restart after the ack: it is identified again below, with a
  # fresh `restarted_at=`, or the name would read closed forever.
  RESTART_AFTER_ACK=""
  [ -n "$DUP_PRIOR_BEFORE" ] && [ -z "$DUP_PRIOR" ] && RESTART_AFTER_ACK=1
  if [ -n "$DUP_PRIOR" ]; then
    # Every field carried forward; only `status=` moves, to a value the status-filtered readers skip. The budget arm
    # reads the id's last row whatever its status, so this copy carries the contract to the successor.
    printf '%s\n' "$DUP_PRIOR" | awk '
      BEGIN { RS = "|"; ORS = "" }
      { f = $0; sub(/\n$/, "", f)
        if (f ~ /^status=/) f = "status=duplicate-start"
        printf "%s%s", (NR > 1 ? "|" : ""), f }
      END { printf "\n" }' >> "$ROSTER_FILE" 2>/dev/null
    # The copy's terms name the first start's scratch directory.
    TERMS_NAME=$(line_field "$DUP_PRIOR" name)
    exit 0
  fi

  ROW=""
  while IFS= read -r line; do
    case "$line" in '#'*|'') continue ;; esac
    case "$line" in "roster-state/${ROSTER_VERSION}|"*) : ;; *) continue ;; esac
    case "$line" in
      *"|agent_id=$START_ID"|*"|agent_id=$START_ID|"*) : ;;
      *) continue ;;
    esac
    [ "$(line_field "$line" agent_id)" = "$START_ID" ] || continue
    case "$(line_field "$line" status)" in intended|confirmed) : ;; *) continue ;; esac
    [ "$(line_field "$line" session)" = "$BIONIC_SID" ] || continue
    ROW="$line"
  done < "$ROSTER_FILE"

  # The name join, when the id join found nothing, which for a teammate is every time. A row is still `intended`, with
  # no `teammate_id=`, at a teammate's first start, so the join cannot be scoped to teammate rows. The residual: a
  # teammate named after a subagent type (`general-purpose`) is the same string as that type on this payload;
  # tests/execution-recorder.test.sh Section 10 holds it. One name dispatched twice is two rows, and the later wins.
  START_TYPE=$(line_field_clean "$START_TYPE" 200)
  if [ -z "$ROW" ] && [ -n "$START_TYPE" ]; then
    ROW=$(name_join_row "$START_TYPE")
  fi
  # The type join, when neither found a row: a plain dispatch's row has no id until its call returns, and a foreground
  # call returns when the agent has finished, so the budget arm would find no row for the id. The row's
  # `subagent_type=` matches this start's `agent_type`. Only a bionic role, since `general-purpose` is the type a
  # teammate could also be named. Several candidates are left to ARM 2's `tool_use_id` join, with one stderr line.
  if [ -z "$ROW" ] && [ -z "${RESTART_AFTER_ACK:-}" ]; then
    case "$START_TYPE" in
      bionic:*)
        TYPE_PICK=$(type_join_pick "$START_TYPE")
        case "${TYPE_PICK%%$'\n'*}" in
          1) ROW="${TYPE_PICK#*$'\n'}" ;;
          0|'') : ;;
          *) echo "execution-recorder: ${TYPE_PICK%%$'\n'*} launches of $START_TYPE on this session roster have no id and the start names none of them; agent $START_ID is left to the return of its launch call" >&2
             unchecked_start_record "${TYPE_PICK#*$'\n'}" ;;
        esac
        ;;
    esac
  fi
  # A restart after an ack copies the id's latest started row, `DUP_PRIOR_BEFORE`: the joins take `intended|confirmed`
  # only, and an `amend` or `extend` successor is an `identified` row, so a joined copy would carry the first contract.
  # Placed after both joins, so the id join cannot overwrite it. The joined row's `teammate_id` is kept when the source
  # has none, or `stop-orders.sh standdown` would address the transcript id.
  if [ -n "${RESTART_AFTER_ACK:-}" ] && [ -n "$DUP_PRIOR_BEFORE" ]; then
    RA_TID=$(line_field "$ROW" teammate_id)
    ROW="$DUP_PRIOR_BEFORE"
    case "$ROW" in *"|teammate_id="*) : ;; *) [ -n "$RA_TID" ] && ROW="$ROW|teammate_id=$RA_TID" ;; esac
  fi
  [ -n "$ROW" ] || exit 0
  ROW=$(unplaced_carry "$ROW" "$START_ID")

  # A teammate is owed the terms by its joined row's type.
  case "$(line_field "$ROW" subagent_type)" in
    bionic:*) TERMS_OWED=1 ;;
  esac
  TERMS_NAME=$(line_field "$ROW" name)
  [ -n "$TERMS_OWED" ] && [ -z "$TERMS_DELIVERED" ] && deliver_terms
  TERMS_AT=""
  [ -n "$TERMS_DELIVERED" ] && TERMS_AT=$(iso_now)

  PRIOR_LAUNCH=$(launch_for_agent "$START_ID")

  # A restart after an ack takes the latest, since an extend may have relaunched the contract.
  if [ -n "${RESTART_AFTER_ACK:-}" ]; then
    LATEST_LAUNCH=$(launch_for_agent "$START_ID" last)
    [ -n "$LATEST_LAUNCH" ] && PRIOR_LAUNCH="$LATEST_LAUNCH"
  fi

  # A restart after an ack holds a slot by its own `restarted_at=`, which `roster_open_names` reads and no contract
  # reader does: `launched_at` is the clock the sweeper dates the deliverable against, so it keeps the contract's.
  RESTARTED_AT=""
  [ -n "${RESTART_AFTER_ACK:-}" ] && RESTARTED_AT=$(iso_now)

  # `agent_id`, `restarted_at` and `terms-delivered` are substituted or appended, since readers take a key's first
  # match; `restarted_at` only on a restart. `pushed=` is written by `pushed_onto`.
  IDENTIFIED=$(printf '%s' "$ROW" | awk -v id="$START_ID" -v pl="$PRIOR_LAUNCH" -v ra="$RESTARTED_AT" -v td="$TERMS_AT" '
    BEGIN { RS = "|"; ORS = ""; seen = 0; rseen = 0; tseen = 0 }
    {
      f = $0
      if (f ~ /^status=/)   f = "status=identified"
      if (td != "" && f ~ /^terms-delivered=/) { f = "terms-delivered=" td; tseen = 1 }
      if (f ~ /^agent_id=/) { f = "agent_id=" id; seen = 1 }
      if (pl != "" && f ~ /^launched_at=/) f = "launched_at=" pl
      if (ra != "" && f ~ /^restarted_at=/) { f = "restarted_at=" ra; rseen = 1 }
      printf "%s%s", (NR > 1 ? "|" : ""), f
    }
    END { if (!seen) printf "|agent_id=%s", id
          if (ra != "" && !rseen) printf "|restarted_at=%s", ra
          if (td != "" && !tseen) printf "|terms-delivered=%s", td }')
  IDENTIFIED=$(pushed_onto "$IDENTIFIED")
  printf '%s\n' "$IDENTIFIED" >> "$ROSTER_FILE" 2>/dev/null
  # Placed: its question registrations read the row, so the clock file is done.
  START_CLOCK_F=$(start_clock_path) && [ ! -L "$START_CLOCK_F" ] && rm -f "$START_CLOCK_F"

  exit 0
fi

exit 0
