#!/bin/bash
# hooks/bash-walls.sh — one process on PreToolUse|Bash, registered once in hooks/hooks.json
# with matcher `Bash`. It reads the payload and the command, runs the wall functions of
# payload/scripts/lib/walls.sh, and payload/scripts/lib/fold.sh composes what they say:
#
#     any block is a block · all reasons print · blocks before advisories
#
# The walls are independent (none reads state another writes in one event), so the order
# below decides only how a composed refusal reads. Every one always runs.
#
# The payload and the command are read before the library: the repair matcher under the
# loader stub needs the command, or a broken install would refuse the commands that mend it.
#
# FAIL-CLOSED. A library that cannot load refuses every command but the four repairs, in
# every project: protect-main guards a push everywhere, wave or no wave, and shares this
# process. `BIONIC_LIB_WANT` is therefore only what the closed walls need, plus fold.sh and
# walls.sh, which this hook is made of. A library only an advisory wall needs is sourced by
# that wall (`wall_libs`, walls.sh), which steps aside naming the file.
#
# The engagement guard is asked once, below the fail-closed arm (the predicate lives in the
# library) and below the seal's comparison, which refuses a changed run either way.
#
# [WALL: tests/bash-walls.test.sh]

set -uo pipefail

command -v jq >/dev/null 2>&1 || exit 0

# Read in the shell, its trailing line ends cut as `$(cat)` would cut them.
IFS= read -r -d '' BIONIC_INPUT || :
BIONIC_INPUT="${BIONIC_INPUT%"${BIONIC_INPUT##*[!$'\n']}"}"
[ -n "$BIONIC_INPUT" ] || exit 0
# `// empty`: an absent field is the empty string, which is no repair command and no push.
COMMAND=$(printf '%s' "$BIONIC_INPUT" | jq -r '.tool_input.command // empty' 2>/dev/null)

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
  # The four commands that mend an install that cannot load pass, each matched whole, so a
  # chained command is refused; no variable widens them, since a turn can set one itself.
  _bw_root="$(cd "$(dirname "$0")/.." 2>/dev/null && pwd -P)" || _bw_root="$(dirname "$0")/.."
  case "$COMMAND" in
    "claude plugin update bionic@bionic"|"claude plugin install bionic@bionic"|\
    "bash $_bw_root/scripts/doctor.sh"|"bash $_bw_root/scripts/setup.sh") exit 0 ;;
  esac
  loader_fail_closed "bash-walls"
fi
# shellcheck source=/dev/null
. "$BIONIC_LIB/context.sh"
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

# The eight context values, once, for every wall: one call cannot attribute one command to
# two roots. It adopts BIONIC_INPUT read above, since stdin is spent.
bionic_context 2>/dev/null || exit 0

# The plan this session is bound to, read once (lib/run.sh `session_plan`). For a session
# not engaged the binding record's home is resolved here, so later readers inherit it.
[ "$BIONIC_ENGAGED" = 1 ] || { _run_seal && seal_binding_warm "$BIONIC_ROOT"; } >/dev/null 2>&1 || :
BIONIC_BOUND_PLAN="$(session_plan "$BIONIC_ROOT" "$BIONIC_SID" 2>/dev/null)" || BIONIC_BOUND_PLAN=""

# bw_open_asks — a refusal that asks the person for a waiver or a ruling comes back as one
# `<key> TAB <title> TAB <reply>` line each in BIONIC_WALL_OWED; the wall writes nothing,
# so this opens each on the person's ledger (lib/owed.sh), idempotent per key. The ledger
# is the bound plan's, or `OWED_PLAN` from a caller driving a stand-in session. A plan
# verb's dry commit (`planverb-*`) opens nothing; the real commit does. `owed_unheard` says
# when the opened asks reach the person only here.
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

# THE SEAL, FIRST. A commit of a bound run is compared with its seal before the engagement
# test and any costly read: past its ten seconds the hook admits the commit, so a changed run
# is refused here or not at all. On a change only the seal's wall is folded, unless the commit
# lands in a writer's own tree off the working branch (`wall_seal_tree_free`). A commit in
# another repository, or of a run with no seal, is not compared.
BIONIC_SEAL_LINE=""; BIONIC_SEAL_PLAN=""; BIONIC_SEAL_LOG=""; SEAL_LINE=""; SEAL_LOG=""
# A merge moves the branch of its tree, so under a change a merge on the working branch, or
# one the wall cannot place, is refused in the seal's words; a writer's merge in its own tree
# is free. The text screen only spares the argv reader; the reader decides.
case "$COMMAND" in
  *[Gg][Ii][Tt]*merge|*[Gg][Ii][Tt]*merge[!A-Za-z0-9_-]*)
    if [ -n "$BIONIC_BOUND_PLAN" ] && ! plan_unreadable "$BIONIC_BOUND_PLAN" >/dev/null \
       && git_argv_has_sub "$COMMAND" merge && _run_seal; then
      seal_verify "$BIONIC_BOUND_PLAN" >/dev/null 2>&1
      case "$SEAL_LINE" in changed*|busy)
        _EG_GIT_SUB=merge; { eg_commit_outside_root || wall_seal_tree_free "$BIONIC_BOUND_PLAN"; } && SEAL_LINE=""
        _EG_GIT_SUB=""; _EG_COMMITS=0; _EG_COMMIT_NC=0 ;;
      esac
    fi ;;
esac
case "$SEAL_LINE|$COMMAND" in
  changed*|busy\|*) ;;
  *commit*)
    # An unreadable plan is no change: the gate refuses it in its own words.
    if [ -n "$BIONIC_BOUND_PLAN" ] && ! plan_unreadable "$BIONIC_BOUND_PLAN" >/dev/null \
       && git_argv_has_sub "$COMMAND" commit && ! eg_commit_outside_root && _run_seal; then
      seal_verify "$BIONIC_BOUND_PLAN" >/dev/null 2>&1 || ! wall_seal_tree_free "$BIONIC_BOUND_PLAN" || SEAL_LINE=""
    fi ;;
esac
case "$SEAL_LINE" in
  changed*|busy)
    BIONIC_SEAL_LINE="$SEAL_LINE"; BIONIC_SEAL_PLAN="$BIONIC_BOUND_PLAN"; BIONIC_SEAL_LOG="$SEAL_LOG"
    EVENT=$(bionic_jq .hook_event_name); [ -n "$EVENT" ] || EVENT="PreToolUse"
    bionic_fold "$EVENT" wall_run_seal; _bw_rc=$?
    bw_open_asks
    exit $_bw_rc ;;
esac

# THE SEAL'S HOME (`<common git dir>/bionic-seal/`) is the tool's alone, for every session,
# so this sits before the engagement exit. A command whose effects (lib/cmd-class.sh
# `cmd_effects`) write or delete there, or delete a directory holding it, is refused, each
# path resolved where it lies (lib/grant.sh). What cannot be read is left to the next
# commit's compare. The screen (`.git` or the home's name in the command, its strip or the
# cwd) means a miss costs no fork. The words are lib/write-gate.sh's.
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

# THE ENGAGEMENT GUARD, once for all walls. Every unreadable state reads as not engaged: a
# session that never invoked the skill never consented. A bound session is judged as engaged.
bionic_judged || exit 0
BIONIC_ENGAGED=1

# An absent event field reads as the one event this hook is registered on, so a hand-run
# payload still reaches the walls.
EVENT=$(bionic_jq .hook_event_name)
[ -n "$EVENT" ] || EVENT="PreToolUse"

# ONE COMMIT, ONE FOLD (lib/proof.sh `proof_hold_begin`). For a commit the wall opens the
# hold for its process tree, so every ask reads one fold of the bound run's log; it is
# removed when the wall exits. A wall inside a command that already holds reads that hold.
# Opened only where lib/proof.sh is already loaded.
case "$COMMAND" in
  *commit*)
    if declare -F proof_hold_begin >/dev/null 2>&1 && proof_hold_begin; then trap 'proof_hold_end' EXIT; fi ;;
esac

# THE MEMORY STORE'S TWO FACTS for `wall_memory_store`: the store root and the command's
# write targets. The screen is the word `memory` in the command, its strip or the cwd; a
# miss costs no fork. cmd-class.sh is loaded by `wall_libs`, not BIONIC_LIB_WANT, so a
# missing one steps this wall aside.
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

# THE DECLARED DEBTS `land` WROTE, for the evidence gate, which from Step 6 holds a commit
# while a debt is open: the open debts of the bound plan's landing record, as lib/proof.sh
# `proof_debts_read` prints them. Only for a call holding a commit, and never for one that
# lands in another repository, is refused unplaced, or moves where the reader cannot follow:
# those read no plan.
BIONIC_DEBTS_PLAN=""; BIONIC_DEBTS_ORIGIN=""; BIONIC_DEBTS_OPEN=""; BIONIC_READINGS=""
case "$COMMAND" in
  *commit*)
    if ! eg_commit_outside_root && [ -z "$_EG_JUR_UNPLACED" ] && [ "$_EG_CWD_SRC" != moving ]; then
      BIONIC_DEBTS_PLAN="$(session_plan "$BIONIC_ROOT" "$BIONIC_SID" 2>/dev/null)" || BIONIC_DEBTS_PLAN=""
      # The bound plan is the plan judged.
      BIONIC_DEBTS_ORIGIN="$BIONIC_DEBTS_PLAN"
      # The readings' derived results (lib/proof.sh `proof_readings_derived`), for a gate
      # that reads no record; only from the step the gate reads them at. The hook's clock is
      # 10 s, past which the walls fail open.
      if [ -n "$BIONIC_DEBTS_PLAN" ] && declare -F proof_readings_derived >/dev/null 2>&1 && eg_plan_reads_readings "$BIONIC_DEBTS_PLAN"; then
        BIONIC_READINGS="$(proof_readings_derived "$BIONIC_DEBTS_PLAN" "$BIONIC_ROOT" 2>/dev/null)" || BIONIC_READINGS=""
      fi
      if [ -n "$BIONIC_DEBTS_PLAN" ] && declare -F proof_debt_record >/dev/null 2>&1 \
         && _bw_rec="$(proof_debt_record "$BIONIC_DEBTS_PLAN" "$BIONIC_ROOT")"; then
        BIONIC_DEBTS_OPEN="$(proof_debts_read "$_bw_rec")"
      fi
    fi ;;
esac

# THE WRITER'S UNREAD RULINGS, for `wall_ruling_unread`. A pushed ruling is seen, not
# necessarily obeyed, so no commit lands against one unread. For a writer's call (its
# `agent_id` joined to a roster name) holding a `git commit` segment, each ruling of that
# name not yet shown is read and marked shown (`ruling_take_unread`): the refusal is the
# reading, so the retry passes. roster.sh is loaded on demand; without it nothing is gathered.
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

# wall_ruling_unread — a writer's commit with a ruling unread is refused, carrying it. The
# words and the decision are lib/roster.sh `ruling_unread_refusal`'s.
wall_ruling_unread() {  # <event> -> 0 nothing · 2 block
  declare -F ruling_unread_refusal >/dev/null 2>&1 || return 0
  ruling_unread_refusal "$BIONIC_RULINGS_WRITER" "$BIONIC_RULINGS_UNREAD"
}

# _bw_runs_ack — 0 when one expanded segment (one argv, words joined by GIT_ARGV_US) runs
# `session-poker.sh ruling-ack`, read as `_wall_poker_contract_verb` reads it. The segment is
# never expanded again, or a `bash -c` string's inner segments would count twice.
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

# THE FACTS OF AN ACKNOWLEDGEMENT, for `wall_ruling_ack`. Only the writer a ruling is
# addressed to has read it, and the verb cannot see its caller: so this reads the ruling's
# writer (`ruling_fold`), the caller's roster name from `agent_id` (empty for the main
# thread), and how many acknowledgements the call runs; one is admitted. An id no ruling
# carries gathers nothing; the verb refuses it.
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
      # The whole-call match found one, so an unmatched segment still counts as that one.
      [ "$BIONIC_ACK_COUNT" -ge 1 ] || BIONIC_ACK_COUNT=1
    fi ;;
esac

# wall_ruling_ack — an acknowledgement from anyone but the ruling's writer, or in a call
# holding two, is refused naming the writer; the ruling stays unread. The words and the
# decision are lib/roster.sh `ruling_ack_refusal`'s.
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
  wall_ruling_unread \
  wall_ruling_ack
_bw_rc=$?

bw_open_asks
exit $_bw_rc
