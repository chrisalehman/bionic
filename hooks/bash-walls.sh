#!/bin/bash
# hooks/bash-walls.sh — one process on PreToolUse|Bash. It runs the wall functions of
# payload/scripts/lib/walls.sh, and payload/scripts/lib/fold.sh composes what they say:
#
#     any block is a block · all reasons print · blocks before advisories
#
# The walls are independent: their order decides only how a refusal reads.
# FAIL-CLOSED: without the library every command but the four repairs is refused, since
# protect-main guards a push in every project. Nothing to read refuses an engaged session only. `BIONIC_LIB_WANT` is what the closed walls need; a
# library only an advisory wall needs is loaded by that wall (`wall_libs`).

set -uo pipefail

# Read in the shell, trailing line ends cut as `$(cat)` would.
IFS= read -r -d '' BIONIC_INPUT || :
BIONIC_INPUT="${BIONIC_INPUT%"${BIONIC_INPUT##*[!$'\n']}"}"

bw_read() {
  BW_NOTHING=""; [ -n "$BIONIC_INPUT" ] || BW_NOTHING=1
  COMMAND=$(printf '%s' "$BIONIC_INPUT" | jq -r '.tool_input.command // empty' 2>/dev/null) || BW_NOTHING=1
}

# ---------- the library ----------
BIONIC_LIB_WANT="context.sh fold.sh git-argv.sh refuse.sh root.sh run.sh session.sh units.sh walls.sh"
# Find the library through lib/loader.sh beside this hook; payload/scripts/lib/loader.sh says how.
_bl_dir="$(dirname "$0")"; _bl_l="$_bl_dir/../scripts/lib/loader.sh"; [ -r "$_bl_l" ] || _bl_l="$_bl_dir/../payload/scripts/lib/loader.sh"
# shellcheck source=/dev/null
if [ -r "$_bl_l" ]; then . "$_bl_l"; bionic_load; else
  BIONIC_LIB=""; BIONIC_LIB_MISSING="${BIONIC_LIB_WANT%% *}"; BIONIC_LIB_CANDS="$_bl_dir/../scripts/lib, $_bl_dir/../payload/scripts/lib"
  loader_fail_open() { echo "$1: library $BIONIC_LIB_MISSING not found at $BIONIC_LIB_CANDS — hook stepping aside; run /bionic:doctor" >&2; exit 0; }
  loader_fail_closed() { set -- "$1"; [ "${#1}" -le 25 ] || set -- "${1:0:24}…"; echo "bionic: load refused — $1 cannot load the bionic library (run /bionic:doctor)" >&2; exit 2; }
fi
if [ -n "$BIONIC_LIB_MISSING" ]; then
  bw_read
  # No input or no jq: no repair can be read, nor engagement.
  [ -n "$BIONIC_INPUT" ] && command -v jq >/dev/null 2>&1 || exit 0
  # The four repairs pass only as whole strings, so a chained command is refused.
  _bw_root="$(cd "$(dirname "$0")/.." 2>/dev/null && pwd -P)" || _bw_root="$(dirname "$0")/.."
  case "$COMMAND" in
    "claude plugin update bionic@bionic"|"claude plugin install bionic@bionic"|\
    "bash $_bw_root/scripts/doctor.sh"|"bash $_bw_root/scripts/setup.sh") exit 0 ;;
  esac
  loader_fail_closed "bash-walls"
fi
# shellcheck source=/dev/null
. "$BIONIC_LIB/context.sh"

bw_body() {
bw_read
# shellcheck source=/dev/null
. "$BIONIC_LIB/git-argv.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/refuse.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/root.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/run.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/session.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/units.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/fold.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/walls.sh"

[ -z "$BW_NOTHING" ] || { bionic_nothing_to_read bash-walls; exit $?; }

# Adopts BIONIC_INPUT, since stdin is spent.
bionic_context 2>/dev/null || exit 0

# The bound plan, read once; an unengaged session resolves the binding home here.
[ "$BIONIC_ENGAGED" = 1 ] || { _run_seal && seal_binding_warm "$BIONIC_ROOT"; } >/dev/null 2>&1 || :
BIONIC_BOUND_PLAN="$(session_plan "$BIONIC_ROOT" "$BIONIC_SID" 2>/dev/null)" || BIONIC_BOUND_PLAN=""

# bw_open_asks — opens each `<key> TAB <title> TAB <reply>` ask in BIONIC_WALL_OWED on the
# person's ledger (lib/owed.sh), once per key; a plan verb's dry commit opens none.
bw_open_asks() {
  [ -n "$BIONIC_WALL_OWED" ] || return 0
  case "$BIONIC_SID" in planverb-*) return 0 ;; esac
  bionic_need owed.sh owed_open || return 0
  while IFS=$'\t' read -r _bw_key _bw_title _bw_reply; do
    [ -n "$_bw_key" ] || continue
    OWED_ROOT="$BIONIC_ROOT" OWED_SID="$BIONIC_SID" OWED_PLAN="${OWED_PLAN:-}" owed_open "$_bw_key" "$_bw_title" "$_bw_reply" >/dev/null 2>&1
  done <<< "$BIONIC_WALL_OWED"
  owed_unheard >&2 || :
}

# THE SEAL'S HOME (`<common git dir>/bionic-seal/`) is the tool's alone, for every session:
# a command whose effects (`cmd_effects`) write or delete there is refused, each path
# resolved where it lies (lib/grant.sh). A screen on `.git` or the home's name spares a fork.
BIONIC_SEAL_HIT=""; BIONIC_SEAL_HOME=""; _bw_sh=0
case "$COMMAND$BIONIC_CWD" in *.git*|*bionic-seal*) _bw_sh=1 ;; esac
if [ "$_bw_sh" = 0 ]; then
  _wall_screen "$COMMAND"
  case "$_WALL_STRIPPED" in *.git*|*bionic-seal*) _bw_sh=1 ;; esac
fi
if [ "$_bw_sh" = 1 ] && _run_seal && seal_binding_warm "$BIONIC_ROOT" 2>/dev/null \
   && wall_libs seal-home cmd-class.sh grant.sh write-gate.sh; then
  BIONIC_SEAL_HOME="$_SB_COMMON/$SEAL_HOME_NAME"
  while IFS=$'\t' read -r _bw_k _bw_p; do
    case "$_bw_k" in W|D) write_gate_in_seal_home "$BIONIC_SEAL_HOME" "$_bw_k" "$_bw_p" && { BIONIC_SEAL_HIT="$_bw_p"; break; } ;; esac
  done <<< "$(grant_resolve_lines "$(cmd_effects "$COMMAND" "$BIONIC_CWD")")"
fi
if [ -n "$BIONIC_SEAL_HIT" ]; then
  EVENT=$(bionic_jq .hook_event_name); [ -n "$EVENT" ] || EVENT="PreToolUse"
  bionic_fold "$EVENT" wall_seal_home; exit $?
fi

# THE ENGAGEMENT GUARD, once for all walls: the unreadable reads as not engaged.
bionic_judged || exit 0
BIONIC_ENGAGED=1

# No event reads as this hook's own.
EVENT=$(bionic_jq .hook_event_name)
[ -n "$EVENT" ] || EVENT="PreToolUse"

# ONE COMMIT, ONE FOLD: for a commit, the hold (`proof_hold_begin`) lets every ask in this
# process tree read one fold of the run's log. Opened only where lib/proof.sh is loaded.
case "$COMMAND" in
  *commit*)
    if declare -F proof_hold_begin >/dev/null 2>&1 && proof_hold_begin; then trap 'proof_hold_end' EXIT; _proof_facts_libsum; fi ;;
esac

# THE MEMORY STORE'S TWO FACTS for `wall_memory_store`, screened on the word `memory`.
BIONIC_MEM_PROJECTS=""; BIONIC_WRITE_TARGETS=""; _bw_mem=0
case "$COMMAND$BIONIC_CWD" in *memory*) _bw_mem=1 ;; esac
if [ "$_bw_mem" = 0 ]; then
  _wall_screen "$COMMAND"
  case "$_WALL_STRIPPED" in *memory*) _bw_mem=1 ;; esac
fi
if [ "$_bw_mem" = 1 ] && wall_libs memory-store cmd-class.sh; then
  BIONIC_WRITE_TARGETS=$(cmd_write_targets "$COMMAND" "$BIONIC_CWD")
  _bw_ch="${BIONIC_CLAUDE_HOME:-${CLAUDE_CONFIG_DIR:-${HOME:-}/.claude}}"
  case "$_bw_ch" in
    '~'|'~/'*)             _bw_ch="${HOME:-}${_bw_ch#\~}" ;;
    '$HOME'|'$HOME/'*)     _bw_ch="${HOME:-}${_bw_ch#\$HOME}" ;;
    '${HOME}'|'${HOME}/'*) _bw_ch="${HOME:-}${_bw_ch#\$\{HOME\}}" ;;
  esac
  case "$_bw_ch" in */) _bw_ch="${_bw_ch%/}" ;; esac
  BIONIC_MEM_PROJECTS="$_bw_ch/projects"
fi

# THE STASH a dispatched agent's call reaches, for `wall_stash`, screened on the word so an ordinary call starts no
# program. Every call is read, a commit or not; no roster is asked, so an agent without a row is judged too.
BIONIC_STASH_RUN=""; _bw_st=0
case "$COMMAND" in *stash*) _bw_st=1 ;; esac
if [ "$_bw_st" = 0 ]; then
  _wall_screen "$COMMAND"
  case "$_WALL_STRIPPED" in *stash*) _bw_st=1 ;; esac
fi
if [ "$_bw_st" = 1 ] && [ -n "$(bionic_jq .agent_id)" ]; then
  BIONIC_STASH_RUN="$(_wall_stash_run "$COMMAND")" || BIONIC_STASH_RUN=""
fi

# THE DECLARED DEBTS `land` WROTE, for the evidence gate, which from Step 6 holds a commit
# while a debt is open (`proof_debts_read`). Only for a commit placed in this repository.
BIONIC_DEBTS_PLAN=""; BIONIC_DEBTS_ORIGIN=""; BIONIC_DEBTS_OPEN=""; BIONIC_READINGS=""; BIONIC_UNJUDGED=""
case "$COMMAND" in
  *commit*)
    if ! eg_commit_outside_root && [ -z "$_EG_JUR_UNPLACED" ] && [ "$_EG_CWD_SRC" != moving ]; then
      BIONIC_DEBTS_PLAN="$(session_plan "$BIONIC_ROOT" "$BIONIC_SID" 2>/dev/null)" || BIONIC_DEBTS_PLAN=""
      BIONIC_DEBTS_ORIGIN="$BIONIC_DEBTS_PLAN"
      # The readings' results, which the gate cannot read itself; only from their step.
      if [ -n "$BIONIC_DEBTS_PLAN" ] && declare -F proof_readings_derived >/dev/null 2>&1 && eg_plan_reads_readings "$BIONIC_DEBTS_PLAN"; then
        BIONIC_READINGS="$(proof_readings_derived "$BIONIC_DEBTS_PLAN" "$BIONIC_ROOT" 2>/dev/null)" || BIONIC_READINGS=""
      fi
      if [ -n "$BIONIC_DEBTS_PLAN" ] && declare -F proof_debt_record >/dev/null 2>&1 \
         && _bw_rec="$(proof_debt_record "$BIONIC_DEBTS_PLAN" "$BIONIC_ROOT")"; then
        BIONIC_DEBTS_OPEN="$(proof_debts_read "$_bw_rec" "$BIONIC_DEBTS_PLAN")"
      fi
      if [ -n "$BIONIC_DEBTS_PLAN" ] && bionic_need line.sh line_unjudged; then
        BIONIC_UNJUDGED="$(line_unjudged "$BIONIC_DEBTS_PLAN" "$_EG_CWD")"
      fi
    fi ;;
esac

# THE WRITER'S UNREAD RULINGS, for `wall_ruling_unread`: a writer's commit reads and marks
# shown each ruling of its name not yet shown (`ruling_take_unread`), so the refusal is the
# reading and the retry passes.
BIONIC_RULINGS_UNREAD=""; BIONIC_RULINGS_WRITER=""
case "$COMMAND" in
  *commit*)
    _bw_aid="$(bionic_jq .agent_id)"
    if [ -n "$_bw_aid" ] && git_argv_has_sub "$COMMAND" commit && bionic_need roster.sh ruling_take_unread \
      && bionic_need fields.sh line_value; then
      _bw_roster="$(roster_path "$BIONIC_ROOT" "$BIONIC_SID")"
      if _bw_row="$(roster_row_for_id "$_bw_roster" "$_bw_aid")"; then
        BIONIC_RULINGS_WRITER="$(line_value "$_bw_row" name)"
        BIONIC_RULINGS_UNREAD="$(ruling_take_unread "$_bw_roster" "$BIONIC_RULINGS_WRITER" commit)"
      fi
    fi ;;
esac

# wall_ruling_unread — a writer's commit with a ruling unread is refused, carrying it.
wall_ruling_unread() {  # <event> -> 0 nothing · 2 block
  declare -F ruling_unread_refusal >/dev/null 2>&1 || return 0
  ruling_unread_refusal "$BIONIC_RULINGS_WRITER" "$BIONIC_RULINGS_UNREAD"
}

# _bw_runs_ack — 0 when one expanded segment runs `session-poker.sh ruling-ack`. Never
# expanded again, or a `bash -c` string's segments would count twice.
_bw_runs_ack() {  # <segment> -> 0 runs the verb · 1 does not
  local _oldifs="$IFS" _hadf=0
  _git_argv_skip "$1"
  [ -n "$GIT_ARGV_REST" ] || return 1
  case "$-" in *f*) _hadf=1 ;; esac
  set -f; IFS="$GIT_ARGV_US"
  # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
  set -- $GIT_ARGV_REST
  IFS="$_oldifs"; [ "$_hadf" -eq 1 ] || set +f
  [ $# -gt 0 ] || return 1
  cmd_word_fold "${1##*/}"
  case "$CMD_WORD_FOLDED" in
    bash|sh|zsh|dash|ksh|.|source)
      shift
      while [ $# -gt 0 ]; do case "$1" in -*) shift ;; *) break ;; esac; done ;;
  esac
  [ "${1##*/}" = session-poker.sh ] && [ "${2:-}" = ruling-ack ]
}

# THE FACTS OF AN ACKNOWLEDGEMENT, for `wall_ruling_ack`: the ruling's writer, the caller's
# roster name from `agent_id`, and how many acknowledgements the call runs. Only the writer
# a ruling is addressed to has read it.
BIONIC_ACK_ID=""; BIONIC_ACK_WRITER=""; BIONIC_ACK_CALLER=""; BIONIC_ACK_AGENT=""; BIONIC_ACK_COUNT=0
case "$COMMAND" in
  *ruling-ack*)
    if _wall_poker_contract_verb "$COMMAND" ruling-ack && bionic_need roster.sh ruling_fold && bionic_need fields.sh line_value; then
      BIONIC_ACK_ID="${_WALL_POKER_ARGS%%"$GIT_ARGV_US"*}"
      _bw_roster="$(roster_path "$BIONIC_ROOT" "$BIONIC_SID")"
      if [ -n "$BIONIC_ACK_ID" ]; then
        BIONIC_ACK_WRITER="$(ruling_fold "$_bw_roster" | awk -F"$RULING_US" -v id="$BIONIC_ACK_ID" '$1 == id { print $2; exit }')"
      fi
      BIONIC_ACK_AGENT="$(bionic_jq .agent_id)"
      if [ -n "$BIONIC_ACK_AGENT" ] && _bw_row="$(roster_row_for_id "$_bw_roster" "$BIONIC_ACK_AGENT")"; then
        BIONIC_ACK_CALLER="$(line_value "$_bw_row" name)"
      fi
      while IFS= read -r _bw_l; do
        [ -z "$_bw_l" ] || ! _bw_runs_ack "$_bw_l" || BIONIC_ACK_COUNT=$((BIONIC_ACK_COUNT + 1))
      done <<< "$(git_argv_expand "$COMMAND")"
      [ "$BIONIC_ACK_COUNT" -ge 1 ] || BIONIC_ACK_COUNT=1
    fi ;;
esac

# wall_ruling_ack — an acknowledgement from anyone but the ruling's writer, or one of two in
# a call, is refused; the ruling stays unread.
wall_ruling_ack() {  # <event> -> 0 nothing · 2 block
  declare -F ruling_ack_refusal >/dev/null 2>&1 || return 0
  ruling_ack_refusal "$BIONIC_ACK_ID" "$BIONIC_ACK_WRITER" "$BIONIC_ACK_CALLER" "$BIONIC_ACK_AGENT" "$BIONIC_ACK_COUNT"
}

bionic_fold "$EVENT" \
  wall_protect_main \
  wall_protect_database \
  wall_evidence_gate \
  wall_farm_out_reminder \
  wall_background_suite_guard \
  wall_memory_store \
  wall_stash \
  wall_ruling_unread \
  wall_ruling_ack \
  wall_commit_unjudged
_bw_rc=$?
# The admit hooks/execution-recorder.sh reads.
if [ "$_bw_rc" = 0 ]; then
  case "$COMMAND" in
    *commit*) _bw_re='"tool_use_id"[[:space:]]*:[[:space:]]*"([A-Za-z0-9_-]+)"'; _bw_d="$BIONIC_ROOT/.bionic/tmp"
      if [[ $BIONIC_INPUT =~ $_bw_re ]] && [ ! -L "$BIONIC_ROOT/.bionic" ] && [ -d "$_bw_d" ] && [ ! -L "$_bw_d" ]; then
        printf '%s\n' "${BASH_REMATCH[1]}" >> "$_bw_d/admit-$BIONIC_SID.state" 2>/dev/null
      fi ;;
  esac
fi
bionic_deadline_passed "$_bw_rc"

bw_open_asks
exit $_bw_rc
}

# A killed body leaves its hold.
bw_late_record() {
  local plan _bw_d
  _bionic_late_count && printf 'n=%s\n' "$((${_BIONIC_LATE_N:-0} + 1))" > "$_BIONIC_LATE_F"
  if bionic_need proof.sh proof_hold_end; then
    for _bw_d in "${TMPDIR:-/tmp}/bionic-held-$$".*; do [ ! -d "$_bw_d" ] || BIONIC_HELD="$_bw_d" proof_hold_end; done
  fi
  bionic_context 2>/dev/null && bionic_need line.sh line_hand_event || return 0
  plan="$(session_plan "$BIONIC_ROOT" "$BIONIC_SID" 2>/dev/null)" && [ -n "$plan" ] || return 0
  line_hand_event "$plan" wall-late "the wall ran out of time before it judged" "deadline=$BIONIC_DEADLINE_SECS"
}

# THE DEADLINE, armed before the read.
bionic_deadline_group wall bw_body bw_late_record command command "run the command again"
exit $?
