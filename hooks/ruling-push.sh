#!/bin/bash
# hooks/ruling-push.sh — PostToolUse, every tool: a writer's pending ruling rides its next tool result
# as additionalContext headed `bionic ruling`, claimed once across concurrent calls, and is shown only
# once printed. Always exits 0: a ruling not shown is still held by the commit wall and `ready`. On the
# orchestrator's own call, an owed list newer than its last hand-over is handed over (`watch.sh --hand`),
# since a turn an agent's end starts carries no prompt. While neither is due it forks nothing; without
# CLAUDE_CODE_SESSION_ID or CLAUDE_PROJECT_DIR the payload's ids stand in.
#
# [WALL: tests/inbox.test.sh, tests/watch-hook.test.sh §HAND]

_rp_sid="${CLAUDE_CODE_SESSION_ID:-}"
_rp_root="${CLAUDE_PROJECT_DIR:-}"
_rp_owed() { local f="$_rp_root/.bionic/tmp/watch-$_rp_sid"; [ -s "$f.owed" ] && [ "$f.owed" -nt "$f.handed" ]; }
if [ -n "$_rp_sid" ] && [ -n "$_rp_root" ]; then
  [ -e "$_rp_root/.bionic/tmp/ruling-pending-${_rp_sid}.state" ] || _rp_owed || exit 0
fi

command -v jq >/dev/null 2>&1 || exit 0
_rp_lib="${0%/*}/../scripts/lib"
[ -r "$_rp_lib/roster.sh" ] || _rp_lib="${0%/*}/../payload/scripts/lib"
[ -r "$_rp_lib/roster.sh" ] || exit 0
# shellcheck source=/dev/null
. "$_rp_lib/roster.sh" 2>/dev/null || exit 0

_rp_in="$(cat)"
IFS="$RULING_US" read -r _rp_aid _rp_call _rp_psid _rp_cwd <<RP_PAYLOAD
$(printf '%s' "$_rp_in" | jq -r '[.agent_id // "", .tool_use_id // "", .session_id // "", .cwd // ""] | join("\u001f")' 2>/dev/null)
RP_PAYLOAD
[ -n "$_rp_sid" ] || _rp_sid="${_rp_psid:-}"
# The orchestrator's own call carries no agent_id. It runs after every tool, so it starts no program to find the root.
if [ -z "${_rp_aid:-}" ]; then
  _rp_root="${_rp_root:-${_rp_cwd:-}}"
  ! _rp_owed || printf '%s' "$_rp_in" | bash "${0%/*}/watch.sh" --hand
  exit 0
fi
if [ -z "$_rp_root" ] && [ -n "${_rp_cwd:-}" ]; then
  bionic_need root.sh project_root 2>/dev/null && _rp_root="$(project_root "$_rp_cwd" 2>/dev/null)"
fi
{ [ -n "$_rp_sid" ] && [ -n "$_rp_root" ]; } || exit 0
_rp_roster="$(roster_path "$_rp_root" "$_rp_sid")"
_rp_flag="$(ruling_pending_flag "$_rp_roster")" || exit 0
[ -e "$_rp_flag" ] || exit 0

_rp_name=""
if _rp_row="$(roster_row_for_id "$_rp_roster" "$_rp_aid")" && bionic_need fields.sh line_value 2>/dev/null; then
  _rp_name="$(line_value "$_rp_row" name)"
fi
# A call with no tool_use_id claims by this process's pid; with none, nothing is pushed.
if [ -z "$_rp_call" ]; then
  { bionic_need root.sh bionic_id && bionic_id; } 2>/dev/null || exit 0
  _rp_call="pid$BIONIC_ID"
fi
# A ruling already shown is never pushed.
_rp_ctx=""; _rp_ids=""
while IFS="$RULING_US" read -r _rp_id _rp_w _rp_rec _rp_p _rp_c _rp_s _rp_b _rp_t; do
  [ -n "$_rp_id" ] && [ -z "$_rp_p" ] && [ -z "$_rp_s" ] || continue
  [ -n "$_rp_name" ] && [ "$_rp_w" = "$_rp_name" ] || continue
  ruling_push_claim "$_rp_roster" "$_rp_id" "$_rp_w" "$_rp_call" || continue
  _rp_ids="$_rp_ids $_rp_id"
  _rp_ctx="${_rp_ctx:+$_rp_ctx
}$(ruling_render "$_rp_id" "$_rp_t")"
done <<RP_FOLD
$(ruling_fold "$_rp_roster")
RP_FOLD
# The flag stays up while any writer's ruling is still pending.
ruling_flag_settle "$_rp_roster"
[ -n "$_rp_ctx" ] || exit 0
_rp_out="$(jq -nc --arg c "$_rp_ctx" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $c}}' 2>/dev/null)" \
  && [ -n "$_rp_out" ] || exit 0
printf '%s\n' "$_rp_out" 2>/dev/null || exit 0
_rp_now="$(date +%s)"
for _rp_id in $_rp_ids; do
  ruling_stamp "$_rp_roster" "$_rp_id" "$_rp_name" "shown=$_rp_now" "shown-by=push"
done
exit 0
