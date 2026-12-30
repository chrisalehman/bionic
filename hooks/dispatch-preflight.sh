#!/bin/bash
# hooks/dispatch-preflight.sh — PreToolUse|Agent|SendMessage: records a launch, then judges it, and records a message
# to a writer as its ruling. No root, session key or engagement passes silently; an engaged call with nothing to read is refused.
# A brief or state fault is a `deny` on stdout, exit 0; any other refusal is exit 2. All else is on stderr.

set -uo pipefail

# The hook's own directory, where its siblings ship; CLAUDE_PLUGIN_ROOT is unset in a checkout.
HOOK_DIR="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"
[ -n "$HOOK_DIR" ] || HOOK_DIR="$(dirname "$0")"

PREFLIGHT_CMD="bash ${HOOK_DIR}/preflight-probe.sh"

# --admitted-before-approval: prints, one a line, what the approval arm admits: each read-only role, `kind:<k>`.
DP_ADMITTED_ONLY=""; [ "${1:-}" = "--admitted-before-approval" ] && DP_ADMITTED_ONLY=1
DP_PREAPPROVAL_KINDS="prototype"
if [ -n "$DP_ADMITTED_ONLY" ]; then BIONIC_INPUT=""; else BIONIC_INPUT=$(cat); fi
_jq() { printf '%s' "$BIONIC_INPUT" | jq -r "$1 // empty" 2>/dev/null; }

DP_NOTHING=""; [ -n "$BIONIC_INPUT$DP_ADMITTED_ONLY" ] || DP_NOTHING=1
TOOL_NAME=$(_jq '.tool_name') || DP_NOTHING=1
case "$TOOL_NAME" in Agent) ;; SendMessage)
  IFS=$'\037' read -r -d '' DP_MSG_FROM DP_MSG_TO DP_MSG_BODY < <(printf '%s' "$BIONIC_INPUT" | jq -j '[.agent_id,
    .tool_input.to, (.tool_input.message | strings)] | map(. // "" | tostring) | join("\u001f")' 2>/dev/null)
  DP_MSG_TO="${DP_MSG_TO%% \[*}"
  [ -z "$DP_MSG_FROM" ] && [ -n "$DP_MSG_TO" ] && [ -n "$DP_MSG_BODY" ] || exit 0 ;;
  *) [ -n "$DP_ADMITTED_ONLY$DP_NOTHING" ] || exit 0 ;;
esac


# Fail closed: a wall that cannot read its library cannot say a dispatch is safe.
BIONIC_LIB_WANT="context.sh fold.sh refuse.sh root.sh run.sh session.sh patrol.sh roster.sh units.sh brief.sh dispatch.sh"
# Find the library through lib/loader.sh beside this hook; payload/scripts/lib/loader.sh says how.
_bl_dir="$(dirname "$0")"; _bl_l="$_bl_dir/../scripts/lib/loader.sh"; [ -r "$_bl_l" ] || _bl_l="$_bl_dir/../payload/scripts/lib/loader.sh"
# shellcheck source=/dev/null
if [ -r "$_bl_l" ]; then . "$_bl_l"; bionic_load; else
  BIONIC_LIB=""; BIONIC_LIB_MISSING="${BIONIC_LIB_WANT%% *}"; BIONIC_LIB_CANDS="$_bl_dir/../scripts/lib, $_bl_dir/../payload/scripts/lib"
  loader_fail_open() { echo "$1: library $BIONIC_LIB_MISSING not found at $BIONIC_LIB_CANDS — hook stepping aside; run /bionic:doctor" >&2; exit 0; }
  loader_fail_closed() { set -- "$1"; [ "${#1}" -le 25 ] || set -- "${1:0:24}…"; echo "bionic: load refused — $1 cannot load the bionic library (run /bionic:doctor)" >&2; exit 2; }
fi
if [ -n "$BIONIC_LIB_MISSING" ]; then [ -z "$DP_NOTHING" ] || exit 0; loader_fail_closed "dispatch-preflight"; fi
# shellcheck source=/dev/null
. "$BIONIC_LIB/context.sh"
[ -n "$DP_ADMITTED_ONLY" ] || bionic_engaged_raw || exit 0
# shellcheck source=/dev/null
. "$BIONIC_LIB/refuse.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/dispatch.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/root.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/run.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/session.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/patrol.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/roster.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/units.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/brief.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/fold.sh"
[ -z "$DP_NOTHING" ] || { bionic_nothing_to_read dispatch-preflight; exit $?; }
# Optional: one missing leaves the arms that do not read it as they are.
bionic_need owed.sh owed_open
bionic_need scale.sh scale_patrol
bionic_need fields.sh line_field_v
bionic_need time.sh _time_epoch

if [ -n "$DP_ADMITTED_ONLY" ]; then
  for _dp_a in $ROLE_READONLY_SET; do printf '%s\n' "$_dp_a"; done
  for _dp_a in $DP_PREAPPROVAL_KINDS; do printf 'kind:%s\n' "$_dp_a"; done
  exit 0
fi

BIONIC_CONTEXT_WANT_RUN=1

# The root maps a linked worktree onto its main repository, so the probe writes where this wall reads. A missing
# or malformed session key passes: whose dispatch it is cannot be proved.
bionic_context 2>/dev/null || exit 0
[ -d "$BIONIC_ROOT" ] || exit 0


[ "$BIONIC_ENGAGED" = 1 ] || exit 0

# The made stops of this session's transcript, which the owner reads: a writer stopped by a plain TaskStop holds no slot.
dp_stops() { bionic_need agents.sh live_stops && live_stops "$(bionic_jq .transcript_path)"; }

# == A MESSAGE TO A WRITER IS ITS RULING, unjudged (a second opinion outruns this hook). A writer whose turn has ended
# reads it as its next turn, so it is stamped read; a working one reads a message only at its turn's end, so its
# ruling stays unread for the push. `rule` stays for design calls and widening Files or Suites.
dp_message() {
  local d="$BIONIC_ROOT/.bionic/tmp" to="$DP_MSG_TO" b="$DP_MSG_BODY" f hit id
  f="$d/roster-${BIONIC_SID}.state"
  [ "$BIONIC_RUN_WORD" = bound-open ] && [ -f "$f" ] && [ ! -L "$f" ] || return 0
  hit="$(/usr/bin/grep -m1 -F -e "|name=${to}|" -e "|agent_id=${to}|" "$f" 2>/dev/null)" || return 0
  case "$hit" in *"|name=${to}|"*) ;; *) hit="$(roster_row_for_id "$f" "$to")" || return 0
    to="${hit#*|name=}"; to="${to%%|*}" ;; esac
  # Asked by role: a message binds any agent that may write, whatever its task takes of the machine.
  ! role_is_readonly "$(line_field "$hit" subagent_type)" || return 0
  case $'\n'"$(roster_slot_holders "$f" "$d/sweeper-${BIONIC_SID}.state" "$BIONIC_SID" \
    "$d/stop-orders-${BIONIC_SID}.state" "$(dp_stops)")" in *$'\n'"$to"$'\t'hold*|*$'\n'"$to"$'\t'held*) ;; *) return 0 ;; esac
  case "$b" in
    *$'\n'*) ;;
    "UNMET $to "?*) return 0 ;;
    "LANDED "*) [[ $b =~ ^LANDED\ [^[:space:]]+\ [0-9a-f]{40} ]] && bionic_need line.sh line_quick_words \
      && case "${b#"${BASH_REMATCH[0]}"}" in ''|" — $(line_quick_words "${BIONIC_RUN_PLAN:-}")") return 0 ;; esac ;;
    "RETURNED "*) _ruling_run "$f" "$to"; [ -n "$_RULING_ROW" ] && [[ $b == "RETURNED $_RULING_ROW "?*" "?* ]] && return 0 ;;
    "bionic ruling r"*) id="${b#bionic ruling }"; id="${id%% *}"
      [[ $id =~ ^r[0-9]+-[^[:space:]]+$ ]] && [ "$b" = "bionic ruling $id for $to: read it with session-poker.sh rulings $to" ] \
        && return 0 ;;
  esac
  ! roster_landed "$f" "$to" >/dev/null || return 0
  bionic_need fill.sh fill_plan_approved && fill_plan_approved "$BIONIC_RUN_PLAN" || return 0
  ruling_message "$f" "$to" "$b" >/dev/null
  return 0
}
[ "$TOOL_NAME" != SendMessage ] || { dp_message; exit; }

# THE DEADLINE (lib/context.sh).
dp_deadline_hit() {
  [ -z "$DP_RECORDED" ] || { DP_ADMITTED=1; [ -n "$PLAN" ] && bionic_need line.sh line_hand_event && line_hand_event "$PLAN" \
    dispatch-unjudged "the wall ran out of time before it judged" "deadline=$BIONIC_DEADLINE_SECS"; exit 0; }
  dispatch_refuse deny deadline "$BIONIC_DEADLINE_SECS" "${ROSTER_FILE:-}"
}
DP_RECORDED=""; DP_ADMITTED=""
# A recorded launch refused (exit 0 with its deny, or 2) appends its row as `refused` and takes its event back.
# Any other exit is the host's cut (143: bash 3.2 hands an untrapped signal's exit trap 0) or a fault, and the
# `launching` row stays for the recorder.
dp_deadline_stop() {
  local rc=$?
  bionic_deadline_stop
  if [ -n "$DP_RECORDED" ] && [ -z "$DP_ADMITTED" ] && { [ "$rc" -eq 0 ] || [ "$rc" -eq 2 ]; }; then
    { printf '%s\n' "${ROW/|status=launching|/|status=refused|}" >> "$ROSTER_FILE"; } 2>/dev/null
    roster_dispatch_event "$ROW" cancel
  fi
  return 0
}
bionic_deadline_arm dispatch dp_deadline_hit
trap dp_deadline_stop EXIT
trap 'exit 143' TERM HUP INT

# The run scopes only the plan-bound arms. An unbound session's `fallback` plan is somebody else's run: it is
# announced, never read, and a writer launched there is refused below.
DP_UNBOUND_PLAN=""
PLAN="$BIONIC_RUN_PLAN"
case "$BIONIC_RUN_WORD" in
  bound-open) : ;;
  fallback)
    run_unbound_advisory "$PLAN" >&2
    DP_UNBOUND_PLAN="$PLAN"
    PLAN=""
    ;;
  bound-closed)
    echo "dispatch-preflight: bound plan closed — $PLAN; this session has no open run" >&2
    PLAN=""
    ;;
  bound-unreadable)
    echo "dispatch-preflight: bound plan unreadable — $PLAN" >&2
    DP_PLAN_UNREADABLE="$PLAN"
    PLAN=""
    ;;
  none|*)
    PLAN=""
    ;;
esac
[ -n "$PLAN" ] && [ -f "$PLAN" ] || PLAN=""


STATE_FILE="$BIONIC_ROOT/.bionic/tmp/preflight-${BIONIC_SID}.state"

# attested -> 0 when this session's attestation is a regular file, no link on its path, keyed to this session.
# No version= is read: refusing an unknown one would block every session after a schema change.
attested() {
  [ ! -L "$BIONIC_ROOT/.bionic" ] && [ ! -L "$BIONIC_ROOT/.bionic/tmp" ] \
    && [ ! -L "$STATE_FILE" ] && [ -f "$STATE_FILE" ] || return 1
  local sid
  sid=$(grep -m1 '^session_id=' "$STATE_FILE" 2>/dev/null | cut -d= -f2-)
  [ -n "$sid" ] && [ "$sid" = "$BIONIC_SID" ]
}

# == THE FINDINGS POOL
# Every arm below records its fault with `dispatch_finding` and carries on; the attestation refuses alone.

if [ -n "${DP_PLAN_UNREADABLE:-}" ]; then
  dispatch_finding plan-unreadable "$DP_PLAN_UNREADABLE"
fi

# == THE COMBINED PREFLIGHT
# An absent attestation is no evidence either way, so the probe runs; only its refusal blocks.
dp_probe() {
  ! attested || return 0
  PROBE_SCRIPT="${HOOK_DIR}/preflight-probe.sh"
  [ -f "$PROBE_SCRIPT" ] || PROBE_SCRIPT="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/hooks/preflight-probe.sh"

  if [ ! -f "$PROBE_SCRIPT" ]; then
    dispatch_refuse exit2 attest-none "$PREFLIGHT_CMD"
  fi

  PROBE_OUT=$(cd "$BIONIC_ROOT" 2>/dev/null && CLAUDE_CODE_SESSION_ID="$BIONIC_SID" \
                bash "$PROBE_SCRIPT" 2>&1)
  PROBE_ST=$?

  if [ "$PROBE_ST" -ne 0 ] || ! attested; then
    dispatch_refuse exit2 attest-failed "$PROBE_OUT" "$PREFLIGHT_CMD"
  fi

  printf 'dispatch-preflight: no this-session attestation was present; the environment check was run automatically and passed (%s)\n' \
    "$STATE_FILE" >&2
}

# == THE RECORD, BEFORE ANY JUDGMENT
# The row is appended as `launching` with the run's `dispatch` event before any arm judges. An admitted launch
# appends it as `intended`, a refused one as `refused`; a wall the host cuts off leaves it to the recorder.
IFS=$'\037' read -r DP_SUBAGENT DP_ROW_NAME _dp_model _dp_tuid <<< "$(printf '%s' "$BIONIC_INPUT" | jq -r \
  '[.tool_input.subagent_type, .tool_input.name, .tool_input.model, .tool_use_id] | map(. // "" | tostring | gsub("[\n\u001f]"; " ")) | join("\u001f")' 2>/dev/null)"
dp_clean() {  # <value> <max chars> -> the value as sanitize stores it
  local LC_ALL=C
  case "$1" in *[[:cntrl:]\|]*|*'  '*|' '*|*' ') sanitize "$1" "$2"; return ;; esac
  [ "${#1}" -le "$2" ] || { sanitize "$1" "$2"; return; }
  printf '%s' "$1"
}
# The contract is the brief file the prompt's first line names, else the prompt; a named file that cannot be
# read is no contract. Every arm reads its fields from DP_CONTRACT.
DP_PROMPT=$(_jq '.tool_input.prompt')
DP_BRIEF_SRC="$DP_PROMPT"
DP_BRIEF_PATH=""; DP_BRIEF_STATE=""
if declare -F brief_file_read >/dev/null 2>&1; then
  DP_BRIEF_PATH="$(brief_named "$DP_PROMPT")" || DP_BRIEF_PATH=""
  if [ -n "$DP_BRIEF_PATH" ]; then
    brief_file_read "$BIONIC_ROOT" "$DP_BRIEF_PATH"
    DP_BRIEF_STATE="$BRIEF_FILE_STATE"
    DP_BRIEF_SRC="$BRIEF_FILE_TEXT"
  fi
else
  DP_BRIEF_STATE=unreadable
fi
DP_CONTRACT="$(brief_contract "$DP_BRIEF_SRC")"
# A `Kind: prototype` brief is admitted before approval and confined below.
DP_PROTOTYPE=""
_dp_kind="$(brief_field "$DP_CONTRACT" kind | tr '[:upper:]' '[:lower:]')"
case " $DP_PREAPPROVAL_KINDS " in *" ${_dp_kind:-none} "*) DP_PROTOTYPE=1 ;; esac
DP_ROW="$(brief_field "$DP_CONTRACT" row)"
DP_AGENT_ID=$(bionic_jq .agent_id)
# is_agent_context: a top-level `agent_id`. Not `agent_type`, which a main session started with `--agent` has.
is_agent_context() { [ -n "$DP_AGENT_ID" ]; }
STATE_DIR="$BIONIC_ROOT/.bionic/tmp"
ROSTER_VERSION="$ROSTER_SCHEMA_VERSION"
ROSTER_PREFIX="roster-"
ROSTER_SUFFIX=".state"
ROSTER_FILE="$STATE_DIR/${ROSTER_PREFIX}${BIONIC_SID}${ROSTER_SUFFIX}"
ACK_LEDGER_FILE="$STATE_DIR/sweeper-${BIONIC_SID}.state"

AGENT_NAME=$(dp_clean "$DP_ROW_NAME" 200)
SUBAGENT_TYPE=$(dp_clean "$DP_SUBAGENT" 200)
AGENT_MODEL=$(dp_clean "$_dp_model" 200)
# The model is journalled `<model>-<effort>`, the effort from the role file; a call naming no model takes the
# role file's `model:` too. Only a plain word is taken from the file.
_role="${SUBAGENT_TYPE#bionic:}"
_rolefile=""
case "$_role" in
  ''|*[!A-Za-z0-9_-]*) ;;
  *) if [ -f "$HOOK_DIR/../agents/${_role}.md" ]; then _rolefile="$HOOK_DIR/../agents/${_role}.md"; fi ;;
esac
if [ -n "$_rolefile" ]; then
  _rf_key() {  # <key> — the first frontmatter block's value for <key>, one plain word or empty
    _v=$(/usr/bin/awk -v k="$1:" 'NR == 1 && /^---$/ { fm = 1; next } fm && /^---$/ { exit }
                fm && index($0, k) == 1 { sub(/^[a-z]+:[ \t]*/, ""); print; exit }' "$_rolefile" 2>/dev/null | tr -d '\r')
    case "$_v" in ''|*[!A-Za-z0-9._-]*) _v="" ;; esac
    printf '%s' "$_v"
  }
  _effort=$(_rf_key effort)
  case "$_effort" in *[!A-Za-z0-9]*) _effort="" ;; esac
  if [ -n "$AGENT_MODEL" ]; then
    [ -z "$_effort" ] || AGENT_MODEL="${AGENT_MODEL}-${_effort}"
  else
    _rfm=$(_rf_key model)
    if [ -n "$_rfm" ] && [ -n "$_effort" ]; then AGENT_MODEL="${_rfm}-${_effort}"
    elif [ -n "$_rfm" ]; then AGENT_MODEL="$_rfm"
    else AGENT_MODEL="$_effort"
    fi
  fi
fi
TOOL_USE_ID=$(dp_clean "$_dp_tuid" 200)
C_DELIVERABLE=$(dp_clean "$(brief_field "$DP_CONTRACT" deliverable)" 300)
C_DURATION=$(dp_clean "$(brief_field "$DP_CONTRACT" duration)" 80)
C_PROGRESS=$(dp_clean "$(brief_field "$DP_CONTRACT" progress)" 300)
C_CADENCE=$(dp_clean "$(brief_field "$DP_CONTRACT" cadence)" 80)
C_CLAIMS=$(dp_clean "$(brief_field "$DP_CONTRACT" claims)" 300)
C_WAIVER=$(dp_clean "$(brief_field "$DP_CONTRACT" waiver)" 300)
# `none` waives nothing: it gives no reason.
case "$(printf '%s' "$C_WAIVER" | tr '[:upper:]' '[:lower:]')" in none|none.) C_WAIVER="" ;; esac
C_DONE=$(dp_clean "$(brief_field "$DP_CONTRACT" done)" 300)   # the Done marker; on the row only when declared
C_FILES=$(brief_field "$DP_CONTRACT" files)
# A Files entry that is a render unit's template adds its rendered output and the manifest, which the render
# rewrites; said on the model's channel.
dp_rendered_twins() {  # <render.sh> <files, comma-joined> <root> -> one `<template>|<output>` per twin not in files, then `|<manifest>`
  units_render_units "$1" 2>/dev/null | awk -F'\t' -v files="$2" -v root="$3" '
    function norm(t) { sub(/^[[:space:]]+/, "", t); sub(/[[:space:]]+$/, "", t); if (root != "" && index(t, root "/") == 1) t = substr(t, length(root) + 2); sub(/^\.\//, "", t); return t }
    BEGIN { n = split(files, f, ","); for (i = 1; i <= n; i++) { f[i] = norm(f[i]); have[f[i]] = 1 } }
    $1 == "unit" { src[++nu] = $2; dst[nu] = $3; next }
    $1 == "manifest" { manifest = $2; next }
    END {
      for (i = 1; i <= n; i++) {
        t = f[i]
        if (t !~ /\.md\.tmpl$/ || index(t, "/") == 0) continue
        d = t; sub(/\/[^\/]*$/, "", d); nm = substr(t, length(d) + 2); sub(/\.md\.tmpl$/, "", nm)
        for (k = 1; k <= nu; k++) if (src[k] == d) {
          any = 1; o = dst[k] "/" nm ".md"
          if (!(o in have)) { print t "|" o; have[o] = 1 }
        }
      }
      if (any && manifest != "" && !(manifest in have)) print "|" manifest
    }'
}
DP_TWINS_SAID=""
if [ -n "$C_FILES" ] && [ -f "$BIONIC_ROOT/agents-src/render.sh" ]; then
  while IFS='|' read -r _tw_tmpl _tw_out; do
    [ -n "$_tw_out" ] || continue
    C_FILES="${C_FILES},${_tw_out}"
    if [ -n "$_tw_tmpl" ]; then _tw_line="rendered: ${_tw_tmpl} renders ${_tw_out}, added to this row's Files"
    else _tw_line="rendered: agents-src/render.sh rewrites ${_tw_out} with any template, added to this row's Files"
    fi
    DP_TWINS_SAID="${DP_TWINS_SAID:+$DP_TWINS_SAID
}${_tw_line}"
  done <<DP_TWINS_EOF
$(dp_rendered_twins "$BIONIC_ROOT/agents-src/render.sh" "$C_FILES" "$BIONIC_ROOT")
DP_TWINS_EOF
fi
C_SOURCE=""
if [ -n "$C_DELIVERABLE" ]; then
  C_SOURCE="declared"
fi

# `model` and the liveness fields are not on the list: their absence is the ordinary case.
ABSENT=""
add_absent() { ABSENT="${ABSENT:+$ABSENT,}$1"; }
[ -n "$AGENT_NAME" ]    || add_absent name
[ -n "$C_DELIVERABLE" ] || add_absent deliverable
[ -n "$C_PROGRESS" ]    || add_absent progress
# An auditor's or critic's questions ride the row, for execution-recorder.sh to push at start.
DP_QUESTIONS=""
case "$DP_SUBAGENT" in
  bionic:auditor|bionic:critic) DP_QUESTIONS="$(brief_field "$DP_CONTRACT" questions)" ;;
esac
# `Lands-red:` and `Red-evidence:` come as a pair or not at all: `land` honours a red suite only with both.
DP_LANDS_RED="$(brief_field "$DP_CONTRACT" lands_red)"; DP_RED_EVIDENCE="$(brief_field "$DP_CONTRACT" red_evidence)"
[ -n "$DP_LANDS_RED" ] && [ -n "$DP_RED_EVIDENCE" ] || { DP_LANDS_RED=""; DP_RED_EVIDENCE=""; }
DP_BRIEF_REL=""; DP_BRIEF_SUM=""
[ -n "$DP_PROTOTYPE" ] || [ "$DP_BRIEF_STATE" != ok ] || { DP_BRIEF_REL="$BRIEF_FILE_REL"; DP_BRIEF_SUM="$BRIEF_FILE_SUM"; }
# A plan path is operator-chosen, so it is sanitized like every field.
ROSTER_PLAN=$(dp_clean "$(session_plan "$BIONIC_ROOT" "$BIONIC_SID")" 400)
[ -n "$ROSTER_PLAN" ] || ROSTER_PLAN="none"
# The row's shape is `roster_row`'s, which `adopt` calls too; `files=` is always named, even empty.
ROW=$(roster_row \
  status=launching \
  "session=${BIONIC_SID}" \
  "name=${AGENT_NAME}" \
  agent_id= \
  "launched_at=$(iso_now)" \
  "subagent_type=${SUBAGENT_TYPE}" \
  "model=${AGENT_MODEL}" \
  "deliverable=${C_DELIVERABLE}" \
  "source=${C_SOURCE}" \
  "duration=${C_DURATION}" \
  "progress=${C_PROGRESS}" \
  "claims=${C_CLAIMS}" \
  "cadence=${C_CADENCE}" \
  "absent=${ABSENT}" \
  "waiver=${C_WAIVER}" \
  "files=${C_FILES}" \
  ${C_DONE:+"done=${C_DONE}"} \
  "tool_use_id=${TOOL_USE_ID}" \
  "plan=${ROSTER_PLAN}" \
  ${DP_QUESTIONS:+"questions=${DP_QUESTIONS}"} \
  ${DP_LANDS_RED:+"lands_red=${DP_LANDS_RED}"} \
  ${DP_RED_EVIDENCE:+"red_evidence=${DP_RED_EVIDENCE}"} \
  ${DP_ROW:+"row=${DP_ROW}"} \
  ${DP_BRIEF_REL:+"brief=${DP_BRIEF_REL}"} \
  ${DP_BRIEF_SUM:+"brief_sum=${DP_BRIEF_SUM}"}) || ROW=""
# A name in flight and a row another open writer holds are read before the record, which they leave unwritten.
# DP_MINE_AWK: `mine(id)`, 1 when the name `nm` is row <id>'s: the id or `<prefix>-<id>`, a `-r<n>` suffix off.
DP_MINE_AWK='
    function mine(id,   b, l) {
      b = nm
      if (match(b, /-r[0-9]+$/)) b = substr(b, 1, RSTART - 1)
      if (b == id) return 1
      l = length(id)
      return (length(b) > l + 1 && substr(b, length(b) - l) == "-" id)
    }'
# dp_row_reader: sets DP_NAME_ROWS (the rows the name matches), DP_NAME_ROW (the first), DP_BOUND_ROW (`Row:`,
# else the name's) and DP_BOUND_REC (its `units_rows` record). A name matching several rows with no `Row:`
# binds nothing and is refused. A prototype binds none.
dp_row_reader() {
  local rows=""
  DP_NAME_ROWS=""; DP_NAME_ROW=""; DP_NAME_AMBIG=""; DP_BOUND_REC=""
  if [ -n "$DP_PROTOTYPE" ]; then DP_BOUND_ROW=""; return 0; fi
  if [ -n "$PLAN" ] && { [ -n "$DP_ROW_NAME" ] || [ -n "$DP_ROW" ]; }; then
    rows="$(units_rows "$PLAN" 2>/dev/null)"
  fi
  if [ -n "$rows" ] && [ -n "$DP_ROW_NAME" ]; then
    DP_NAME_ROWS="$(printf '%s\n' "$rows" | awk -F'\t' -v nm="$DP_ROW_NAME" "$DP_MINE_AWK"' $1 != "" && mine($1) { print $1 }')"
    DP_NAME_ROW="${DP_NAME_ROWS%%$'\n'*}"
    case "$DP_NAME_ROWS" in *$'\n'*) DP_NAME_AMBIG=1 ;; esac
  fi
  DP_BOUND_ROW="${DP_ROW:-$DP_NAME_ROW}"
  [ -z "$DP_BOUND_ROW" ] || [ -z "$rows" ] \
    || DP_BOUND_REC="$(printf '%s\n' "$rows" | awk -F'\t' -v id="$DP_BOUND_ROW" '$1 != "" && $1 == id { print; exit }')"
  if [ -z "$DP_ROW" ] && [ -n "$DP_NAME_AMBIG" ]; then
    DP_BOUND_ROW=""; DP_BOUND_REC=""
    DP_NAME_AMBIG_SAY=1
  fi
}
dp_row_reader
DP_INFLIGHT=""
if [ -n "$AGENT_NAME" ] && [ -f "$ROSTER_FILE" ] && [ ! -L "$ROSTER_FILE" ]; then
  # The one close predicate, acks applied, as the budget asks it.
  if /usr/bin/grep -qxF -- "$AGENT_NAME" <<< "$(roster_open_names "$ROSTER_FILE" "$ACK_LEDGER_FILE")"; then
    DP_INFLIGHT=$(/usr/bin/awk -v want="$AGENT_NAME" -v rpfx="roster-state/${ROSTER_VERSION}|" "$_LINE_FIELDS_AWK"'
      index($0, rpfx) == 1 && line_kv_of($0, "name") == want {
        st = line_kv_of($0, "status")
        if (st == "intended" || st == "confirmed" || st == "identified") last = st
      }
      END { print (last != "" ? last : "open") }
    ' "$ROSTER_FILE" 2>/dev/null) || DP_INFLIGHT="open"
  fi
fi
# == THE ROW'S LIVE WRITER KEEPS ITS TREE
# The re-mark below would hand a running writer's tree to a second one. So a writer bound to a row asks who
# holds it: its landing writer, the tree's marker, then every session's roster (`fill_roster_holds`). An open
# holder that is not this name in this session refuses the dispatch, and the marker does not move.
dp_tree_of() {  # <cell or path> -> the linked tree it names, absolute, or nothing
  local t="${1:-}"
  case "$t" in ''|—|-) return 0 ;; /*) ;; *) t="$BIONIC_ROOT/$t" ;; esac
  [ -f "$t/.git" ] && printf '%s' "$t"
}
dp_live_writer() {  # sets DP_BOUND_TREE (the row's tree, or empty), DP_LIVE_WRITER (an open writer, or empty) and DP_LIVE_SID (its session)
  local open t m hold h_name h_sid h_row
  DP_BOUND_TREE="$(dp_tree_of "$(units_field "$DP_BOUND_REC" worktree)")"; DP_LIVE_WRITER=""; DP_LIVE_SID=""
  open="$(roster_open_names "$ROSTER_FILE" "$ACK_LEDGER_FILE" | /usr/bin/grep -vxF -- "$AGENT_NAME")"
  if [ -n "$open" ]; then
    bionic_need line.sh line_row_writer
    if declare -F line_row_writer >/dev/null 2>&1 \
       && line_row_writer "$ROSTER_FILE" "$PLAN" "$DP_BOUND_ROW" "$(units_field "$DP_BOUND_REC" agent)" \
       && /usr/bin/grep -qxF -- "$LINE_WRITER" <<< "$open"; then
      DP_LIVE_WRITER="$LINE_WRITER"; DP_LIVE_SID="$BIONIC_SID"
      t="$(workspace_for_name "$BIONIC_ROOT" "$BIONIC_SID" "$LINE_WRITER" 2>/dev/null)" && t="$(dp_tree_of "$t")" \
        && [ -n "$t" ] && DP_BOUND_TREE="$t"
      return 0
    fi
    if [ -n "$DP_BOUND_TREE" ] && declare -F worktree_marker >/dev/null 2>&1 \
       && m="$(worktree_marker "$DP_BOUND_TREE")" && /usr/bin/grep -qxF -- "$m" <<< "$open"; then
      DP_LIVE_WRITER="$m"; DP_LIVE_SID="$BIONIC_SID"
      return 0
    fi
  fi
  bionic_need fill.sh fill_roster_holds || return 0
  # Every holder is asked: this name in this session is skipped, and another may stand behind it. Kept: the start asks
  # over the same rosters below.
  fill_plan_holds "$PLAN" keep
  hold="$(fill_plan_holds "$PLAN" | while IFS=$'\t' read -r h_sid h_name h_row _; do
            [ -n "$h_sid" ] || continue
            [ "$h_sid" = "$BIONIC_SID" ] && [ "$h_name" = "$AGENT_NAME" ] && continue
            fill_row_launched "$DP_BOUND_ROW" "$h_row" && { printf '%s\t%s\n' "$h_sid" "$h_name"; break; }
          done)"
  [ -n "$hold" ] || return 0
  DP_LIVE_SID="${hold%%$'\t'*}"; DP_LIVE_WRITER="${hold#*$'\t'}"
  t="$(workspace_for_name "$BIONIC_ROOT" "$DP_LIVE_SID" "$DP_LIVE_WRITER" 2>/dev/null)" && t="$(dp_tree_of "$t")" \
    && [ -n "$t" ] && DP_BOUND_TREE="$t"
  return 0
}
DP_BOUND_TREE=""; DP_LIVE_WRITER=""; DP_LIVE_SID=""
if [ -n "$PLAN" ] && [ -n "$DP_BOUND_REC" ] && [ -n "$AGENT_NAME" ] && ! role_is_readonly "$DP_SUBAGENT"; then
  dp_live_writer
fi
if ! is_agent_context && [ -z "$DP_INFLIGHT$DP_LIVE_WRITER" ]; then
  [ ! -L "$ROSTER_FILE" ] || dispatch_refuse deny roster-link "$ROSTER_FILE"
  [ -n "$ROW" ] || dispatch_refuse deny row-unbuilt "$ROSTER_FILE"
  if [ ! -e "$ROSTER_FILE" ]; then
    # Two launches racing here may both write the header; readers skip comment lines.
    { roster_header >> "$ROSTER_FILE"; } 2>/dev/null && chmod 600 "$ROSTER_FILE" 2>/dev/null
  fi
  # One O_APPEND write under a pipe buffer is not interleaved, so no lock.
  DP_WERR=$( { printf '%s\n' "$ROW" >> "$ROSTER_FILE"; } 2>&1 ) \
    || dispatch_refuse deny roster-unwritable "$ROSTER_FILE" "${DP_WERR##*: }" "$STATE_DIR"
  DP_RECORDED=1
  roster_dispatch_event "$ROW"
fi
dp_probe


# ============================================================== THE WATCH WALL
# Is anything watching? A fleet nobody waits on dies quiet.

# A scale with no Patrol owes no watch; with no plan or profile the wall runs.
DP_SCALE=""; DP_PATROL=""
if [ -n "$PLAN" ] && declare -F scale_patrol >/dev/null 2>&1; then
  DP_SCALE="$(plan_frontmatter_get "$PLAN" scale 2>/dev/null)"
  DP_PATROL="$(scale_patrol "$PLAN" 2>/dev/null)" || DP_PATROL=""
fi

# A live or resting watcher admits. The engaging turn has no record yet and is admitted with a note.
if [ "$DP_PATROL" != no ]; then
  DP_ENGAGED_AT=""
  DP_MARK="$(engaged_marker_path "$BIONIC_ROOT" "$BIONIC_SID" 2>/dev/null)" || DP_MARK=""
  if [ -n "$DP_MARK" ] && [ -f "$DP_MARK" ] && [ ! -L "$DP_MARK" ]; then
    DP_ENGAGED_AT="$(sed -n 's/^engaged_at=//p' "$DP_MARK" 2>/dev/null | head -1 | tr -d '\r')"
  fi
  watch_mend "$BIONIC_ROOT" "$BIONIC_SID" || :
  DP_WATCH="$(watch_verdict "$BIONIC_ROOT" "$BIONIC_SID" "$DP_ENGAGED_AT" "$(bionic_jq .transcript_path)")"
  case "$DP_WATCH" in
    never)
      dispatch_finding watch-never "$HOOK_DIR" "$BIONIC_ROOT" ;;
    stopped\ *)
      dispatch_finding watch-stopped "${DP_WATCH#stopped }" "$(watch_record_path "$BIONIC_ROOT" "$BIONIC_SID")" ;;
    unstarted)
      echo "dispatch-preflight: no watch record yet — this session engaged in this turn, and this turn's end starts the first watch." >&2 ;;
  esac
fi

# == THE APPROVAL CHECKPOINT
# Before `approved-by:` only the read-only set dispatches; any other type, empty or unknown, is a writer. Inert
# without a plan. An unbound session in a root with an open run has approved nothing.
# `bionic:reviewer` is retired and refused before the approval arm would read it as a writer; a bare `reviewer`
# may be a project's own agent.
case "$DP_SUBAGENT" in
  bionic:reviewer)
    dispatch_finding reviewer-retired "$DP_SUBAGENT" ;;
esac
# Folded in this shell for every read below: a subshell's fold is lost with it.
[ -z "$PLAN" ] || ! bionic_need proof.sh proof_facts_at || proof_facts_at "$PLAN" 2>/dev/null || :
if ! role_is_readonly "$DP_SUBAGENT" && [ -z "$DP_PROTOTYPE" ] && [ -n "$PLAN" ]; then
  # The run's held place, through lib/fill.sh, so the tick and this wall agree. An approval this hook cannot read
  # is no approval.
  # Loaded once, for this arm and the hold below; a step the facts do not give is read alone.
  ! bionic_need fill.sh fill_plan_approved || { fill_facts_load "$PLAN" build && [ -n "$_FILL_CURRENT_VALUE" ]; } 2>/dev/null || fill_current_forget
  DP_APPROVED=""; DP_CURRENT=""
  if ! declare -F fill_plan_approved >/dev/null 2>&1; then
    DP_APPROVED=unreadable
  elif fill_plan_approved "$PLAN"; then
    DP_APPROVED=yes
  elif fill_place_unread "$PLAN"; then
    DP_APPROVED=place
  fi
  [ "$DP_APPROVED" = unreadable ] || DP_CURRENT="$_FILL_CURRENT_VALUE"
  if [ "$DP_APPROVED" = place ]; then
    dispatch_finding facts-unread "$DP_SUBAGENT" "$PLAN"
  fi
  if [ "$DP_APPROVED" = unreadable ]; then
    dispatch_finding fill-missing "$DP_SUBAGENT" "$PLAN" "${BIONIC_LIB:-}" "$ROLE_READONLY_SET"
  elif [ -z "$DP_APPROVED" ]; then
    dispatch_finding unapproved "$DP_SUBAGENT" "$PLAN" "$DP_CURRENT" "$ROLE_READONLY_SET" "$HOOK_DIR"
  fi
fi
if ! role_is_readonly "$DP_SUBAGENT" && [ -n "$DP_UNBOUND_PLAN" ]; then
  dispatch_finding unbound "$DP_SUBAGENT" "$(run_unbound_advisory "$DP_UNBOUND_PLAN")" "$ROLE_READONLY_SET"
fi

# == A ROW THAT READS AN APPROVAL WAITS FOR IT
# A row waiting on `approval:<name>`, or held by an open decision, is refused, whatever the role, until it stands.
DP_ASKED=""
[ -z "${DP_NAME_AMBIG_SAY:-}" ] || dispatch_finding name-ambiguous "$DP_ROW_NAME" "$DP_NAME_ROWS" "$PLAN"
if [ -n "$PLAN" ] && [ -n "$DP_BOUND_REC" ]; then
  # Waits that could not be read are not known to be none: refused.
  DP_APPROVAL_WAITS=""; DP_AW_NAMES=""; DP_AW_RC=2
  if declare -F units_approval_names >/dev/null 2>&1 && bionic_need owed.sh owed_held_by; then
    DP_AW_RC=0; DP_AW_NAMES="$(units_approval_names "$PLAN" "$DP_BOUND_ROW" </dev/null && owed_held_by "$PLAN" </dev/null)" || DP_AW_RC=$?
  fi
  if [ "$DP_AW_RC" -ne 0 ]; then
    dispatch_finding waits-unread "$DP_BOUND_ROW" "$DP_ROW_NAME" "$PLAN"
  else
    DP_APPROVAL_WAITS=$(printf '%s\n' "$DP_AW_NAMES" | awk -v id="$DP_BOUND_ROW" 'NF == 2 { $0 = $1 == id ? $2 : "" } $0 != "" && $0 != "plan" && !s[$0]++ { print id "\t" $0 }')
  fi
  if [ -n "$DP_APPROVAL_WAITS" ]; then
    # Taken with its exit; a reader that fails refuses and never falls back to the plan's text.
    bionic_need proof.sh proof_approved
    while IFS=$'\t' read -r DP_AW_ID DP_AW_NAME; do
      [ -n "$DP_AW_NAME" ] || continue
      DP_AW_RC=2
      if declare -F proof_approved >/dev/null 2>&1; then
        DP_AW_RC=0; proof_approved "$PLAN" "$DP_AW_NAME" </dev/null || DP_AW_RC=$?
      fi
      [ "$DP_AW_RC" -eq 0 ] && continue
      if [ "$DP_AW_RC" -ne 1 ]; then
        dispatch_finding approval-unread "$DP_AW_ID" "$DP_AW_NAME" "$DP_ROW_NAME" "$PLAN"
        continue
      fi
      dispatch_say approval-waits "$DP_AW_ID" "$DP_AW_NAME" "$DP_ROW_NAME" "$PLAN" "$HOOK_DIR"
      if declare -F owed_open >/dev/null 2>&1 && bionic_need owed.sh owed_approval_answers; then
        OWED_ROOT="$BIONIC_ROOT" OWED_SID="$BIONIC_SID" owed_open --answers "$(owed_approval_answers "$DP_AW_NAME")" "approve:${DP_AW_NAME}" "approval: ${DP_AW_NAME}" \
          "${DISPATCH_FACT} (${DISPATCH_FIX})" >/dev/null 2>&1 || :
      fi
      DP_AW_RC=0; proof_approved "$PLAN" "$DP_AW_NAME" </dev/null || DP_AW_RC=$?
      [ "$DP_AW_RC" -eq 0 ] && continue
      dispatch_finding approval-waits "$DP_AW_ID" "$DP_AW_NAME" "$DP_ROW_NAME" "$PLAN" "$HOOK_DIR"
      DP_AW_SAID="$(OWED_ROOT="$BIONIC_ROOT" OWED_SID="$BIONIC_SID" owed_said "approve:${DP_AW_NAME}" 2>/dev/null)" || DP_AW_SAID=""
      [ -z "$DP_AW_SAID" ] || DP_ASKED="${DP_ASKED}${DP_AW_SAID}
"
    done <<DP_AW
$DP_APPROVAL_WAITS
DP_AW
  fi
fi

# == ONE LEVEL OF DELEGATION
# Only the orchestrator dispatches writers; from inside an agent, only a read-only role.
if is_agent_context && ! role_is_readonly "$DP_SUBAGENT"; then
  dispatch_finding nested-writer "$DP_SUBAGENT" "$DP_AGENT_ID" "" "$(bionic_jq .agent_type)" \
    "$ROLE_READONLY_SET"
fi

# == THE LEASE WALL AND THE BUDGET WALL
# An agent context passes both: a writer works in its tree.

# The roster hangs off the main checkout, so a main-thread dispatch from inside a leased tree is refused. A tree
# that is its own project, or whose main repository cannot be resolved, passes.
if ! is_agent_context && git_tree_lease "$BIONIC_CWD" "$BIONIC_ROOT"; then
  dispatch_finding worktree "$BIONIC_CWD" "$BIONIC_LEASE_TOP" "$BIONIC_LEASE_MAIN"
fi

# A whole run due or running has the machine to itself, so it refuses every role, and an agent's own dispatch too. Else a
# task that takes room, or a role that writes where there is no task, needs what `start` asks for: a place in the batch and,
# beside another writer, room on the machine.
DP_ROOM=1
! bionic_need fill.sh fill_takes_room || fill_takes_room "$PLAN" "$DP_BOUND_ROW" "$DP_SUBAGENT" || DP_ROOM=0
if [ -n "$PLAN" ] && bionic_need follow.sh follow_hold && follow_hold "$PLAN"; then
  dispatch_finding whole-run "$(follow_hold_said "$PLAN")" "$HOOK_DIR"
elif [ -n "$PLAN" ] && ! is_agent_context && [ "$DP_ROOM" = 1 ] && bionic_need fill.sh fill_start_free \
     && ! fill_start_free "$PLAN" "$DP_BOUND_ROW" "$ROSTER_FILE" "$BIONIC_SID" "$(bionic_jq .transcript_path)"; then
  dispatch_finding "start-$FILL_WHY" "$FILL_SAID"
fi

# A cap on open writers: a person's `parallel-budget:` line, else the scale's cell (`fill_cap`); no plan, none.
PARALLEL_BUDGET=""
[ -n "$PLAN" ] && PARALLEL_BUDGET="$(plan_budget_line "$PLAN")"
bionic_need fill.sh fill_cap
DP_BUDGET_WRITERS=""
if [ -n "$PLAN" ]; then
  if declare -F fill_cap >/dev/null 2>&1; then DP_BUDGET_WRITERS="$(fill_cap "$PLAN")"
  else DP_BUDGET_WRITERS="$(budget_cap "$PLAN")"; DP_BUDGET_WRITERS="${DP_BUDGET_WRITERS#writers=}"; fi
fi
DP_BUDGET_SOURCE=person
[ -n "$DP_BUDGET_WRITERS" ] && [ -z "$(budget_cap "$PLAN")" ] && DP_BUDGET_SOURCE=scale

if [ -n "$DP_BUDGET_WRITERS" ]; then
  # The owner is given no panel: a writer holds its slot until it is ordered, stopped or acked, idle or not.
  DP_ORDERS_FILE="$STATE_DIR/stop-orders-${BIONIC_SID}.state"; DP_STOPS="$(dp_stops)"
  BUDGET_OPEN_NAMES="$(roster_slot_writers "$ROSTER_FILE" "$ACK_LEDGER_FILE" "$BIONIC_SID" "$DP_ORDERS_FILE" "$DP_STOPS")"
  BUDGET_OPEN=0
  if [ -n "$BUDGET_OPEN_NAMES" ]; then _dp_nl="${BUDGET_OPEN_NAMES//[!$'\n']/}"; BUDGET_OPEN=$(( ${#_dp_nl} + 1 )); fi
  if [ $(( BUDGET_OPEN + DP_ROOM )) -gt "$DP_BUDGET_WRITERS" ]; then
    # Each holding writer as `<name>\t<row or ->\t<holds|held>`, its row the last one its live rows name.
    DP_HOLDERS="$(roster_slot_holders "$ROSTER_FILE" "$ACK_LEDGER_FILE" "$BIONIC_SID" "$DP_ORDERS_FILE" "$DP_STOPS")"
    DP_HOLDERS="$(DP_BH_F="$ROSTER_FILE" DP_BH_W="$BUDGET_OPEN_NAMES" DP_BH_H="$DP_HOLDERS" /usr/bin/awk \
      -v sid="$BIONIC_SID" -v rpfx="roster-state/${ROSTER_VERSION}|" "$_ROSTER_OPEN_AWK"'
      BEGIN {
        n = split(ENVIRON["DP_BH_W"], w, "\n"); for (i = 1; i <= n; i++) if (w[i] != "") want[w[i]] = 1
        f = ENVIRON["DP_BH_F"]
        while ((getline line < f) > 0) {
          if (index(line, rpfx) != 1 || !_roster_live(_roster_kv(line, "status"))) continue
          rs = _roster_kv(line, "session"); if (sid != "" && rs != "" && rs != sid) continue
          k = _roster_kv(line, "name"); if (k == "") k = "(unnamed)"
          gsub(/\t/, " ", k); r = _roster_kv(line, "row")
          if ((k in want) && r != "") row[k] = r
        }
        close(f)
        n = split(ENVIRON["DP_BH_H"], h, "\n")
        for (i = 1; i <= n; i++) if (split(h[i], q, "\t") >= 2 && (q[1] in want))
          printf "%s\t%s\t%s\n", q[1], ((q[1] in row) ? row[q[1]] : "-"), q[2]
      }' </dev/null 2>/dev/null)"
    dispatch_finding budget "$DP_BUDGET_WRITERS" "$BUDGET_OPEN" "$(( BUDGET_OPEN + DP_ROOM ))" "$DP_HOLDERS" \
      "$(refuse_shell_word "${HOOK_DIR}/session-sweeper.sh")" "$PARALLEL_BUDGET" "$PLAN" "$DP_BUDGET_SOURCE" "$DP_SCALE" \
      "$HOOK_DIR"
  fi
fi

warn() { printf 'dispatch-preflight: WARN %s\n' "$1" >&2; }

# prune_stale_rosters: removes every other dead session's roster, so a stale fleet cannot answer as this one's.
prune_stale_rosters() {
  local f base sid
  declare -F alive_session >/dev/null 2>&1 || return 0
  for f in "$STATE_DIR"/"$ROSTER_PREFIX"*"$ROSTER_SUFFIX"; do
    [ -e "$f" ] || continue
    base="${f##*/}"
    sid="${base#"$ROSTER_PREFIX"}"
    sid="${sid%"$ROSTER_SUFFIX"}"
    [ "$sid" = "$BIONIC_SID" ] && continue
    alive_session "$sid" || rm -f "$f" 2>/dev/null
  done
}


# == THE NAME-IN-FLIGHT ARM
# One name, one agent, per session: everything downstream keys on the name.
[ -z "$DP_INFLIGHT" ] || dispatch_finding in-flight "$AGENT_NAME" "$DP_INFLIGHT"


# == THE POOL IS SPENT BELOW
# One refusal names every fault, since reading one never depends on another. It goes on `deny`, whose reason
# reaches the model verbatim. The environment's sites stay on exit 2, whose detail reaches the person.

# == THE CONTAINMENT WALL
# The sweeper stats and walks a deliverable, so one outside the root is refused while its author can fix it.
# The existing prefix is resolved physically, since git reports the root with links resolved.
resolve_in_repo() {  # <path> -> absolute, `.`/`..` folded, existing prefix physical
  local p="$1" out head rest phys
  case "$p" in
    /*) path_normal "$p" ;;
    *)  path_normal "$BIONIC_ROOT/$p" ;;
  esac
  out="$PATH_NORMAL"

  head="$out"; rest=""
  while [ -n "$head" ] && [ ! -d "$head" ]; do
    rest="${head##*/}${rest:+/$rest}"
    head="${head%/*}"
  done
  if [ -n "$head" ]; then
    phys=$(cd "$head" 2>/dev/null && pwd -P)
  else
    phys="/"
  fi
  [ -n "$phys" ] || { printf '%s' "$out"; return; }
  case "$phys" in
    /) printf '%s' "/$rest" ;;
    *) printf '%s' "${phys}${rest:+/$rest}" ;;
  esac
}

if [ -n "$C_DELIVERABLE" ]; then
  D_ABS=$(resolve_in_repo "$C_DELIVERABLE")
  case "$D_ABS" in
    "$BIONIC_ROOT"/*) : ;;
    *) dispatch_finding deliverable-outside "$C_DELIVERABLE" "$D_ABS" "$BIONIC_ROOT"
      ;;
  esac
fi

# == THE PROTOTYPE'S CONFINEMENT
# A prototype ships nothing only while it writes where nothing ships: it owns no `Row:`, its `Throwaway tree:` is
# a linked worktree marked for it, and each `Files:` path is untracked, under the docs root's record/ or the tree.
dp_prototype_confine() {
  local rec_root="$BIONIC_ROOT/.bionic/docs/record" dr tree_line tree="" mark="" files p abs rel why seen=""
  local refused=""
  [ -z "$DP_ROW" ] || dispatch_finding proto-row "$DP_ROW"
  tree_line="$(brief_field "$DP_CONTRACT" tree)"
  if [ -n "$tree_line" ]; then
    tree="$(resolve_in_repo "$tree_line")"
    bionic_need worktree.sh worktree_marker
    [ -f "$tree/.git" ] && declare -F worktree_marker >/dev/null 2>&1 && mark="$(worktree_marker "$tree")" || mark=""
    if [ -z "$AGENT_NAME" ] || [ "$mark" != "$AGENT_NAME" ]; then
      if [ ! -f "$tree/.git" ]; then seen=none; elif [ -n "$mark" ]; then seen=marked; else seen=unmarked; fi
      dispatch_finding proto-tree "$AGENT_NAME" "$tree_line" "$tree" "$seen" "$mark" "$BIONIC_LIB/../spawn-worktree.sh"
    fi
  fi
  if declare -F docs_root >/dev/null 2>&1; then
    dr="$(docs_root "$BIONIC_ROOT" 2>/dev/null)"; [ -n "$dr" ] && rec_root="$dr/record"
  fi
  rec_root="$(resolve_in_repo "$rec_root")"
  files="$(brief_field "$DP_CONTRACT" files)"
  # Each refused path goes to the words with why, as `tracked` or `outside`, one `<path>TAB<why>` a line.
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    abs="$(resolve_in_repo "$p")"; why=""
    case "$abs" in "$BIONIC_ROOT"/*) rel="${abs#"$BIONIC_ROOT"/}" ;; *) rel="" ;; esac
    if [ -n "$rel" ] && [ -n "$(git -C "$BIONIC_ROOT" ls-tree -r --name-only --full-tree HEAD -- "$rel" 2>/dev/null | head -1)" ]; then
      why=tracked
    else
      case "$abs" in
        "$rec_root"/*) : ;;
        *) case "$abs" in "${tree:-/nonexistent-tree}"/*) : ;; *) why=outside ;; esac ;;
      esac
    fi
    [ -n "$why" ] || continue
    refused="${refused}${p}	${why}
"
  done <<DP_PF
$(printf '%s' "$files" | tr ',' '\n')
DP_PF
  [ -z "$refused" ] || dispatch_finding proto-path "$files" "$rec_root" "$tree" "$refused"
}
[ -z "$DP_PROTOTYPE" ] || dp_prototype_confine

# == THE ABSENT-DELIVERABLE WALL
# Every downstream check stats the deliverable, so a brief naming none is refused unless the brief waives it.
if [ -z "$C_DELIVERABLE" ] && [ -z "$C_WAIVER" ]; then
  dispatch_finding no-deliverable
fi
# A line that is there and unread is quoted, never called absent.
if bionic_need observe.sh parse_seconds && ! parse_seconds "$C_DURATION" >/dev/null; then
  _un_re=$'\nduration_unread=([^\n]*)'; [[ $'\n'"$DP_CONTRACT" =~ $_un_re ]]
  dispatch_finding duration "${C_DURATION:-${BASH_REMATCH[1]-}}"
fi
_un_re=$'\nfiles_unread=([^\n]*)'
[[ $'\n'"$DP_CONTRACT" =~ $_un_re ]] && dispatch_finding files-unread "${BASH_REMATCH[1]}"


# == THE ROW: refused when Row: names no plan row or contradicts the name's row.
_lo_ids=""
[ -n "$PLAN" ] && [ -f "$PLAN" ] && _lo_ids="$(units_rows "$PLAN" 2>/dev/null | awk -F'\t' '$1 != "" { print $1 }')"
# Read in the shell: a quitting `grep -q` on a pipe can kill its writer with SIGPIPE.
_lo_known=""
case $'\n'"$_lo_ids"$'\n' in *$'\n'"$DP_ROW"$'\n'*) _lo_known=1 ;; esac
if [ -n "$DP_ROW" ] && [ -n "$_lo_ids" ] && [ -z "$_lo_known" ]; then
  dispatch_finding row-unknown "$DP_ROW" "$PLAN"
fi
_lo_agrees=""
case $'\n'"$DP_NAME_ROWS"$'\n' in *$'\n'"$DP_ROW"$'\n'*) _lo_agrees=1 ;; esac
if [ -n "$DP_ROW" ] && [ -n "$_lo_known" ] && [ -n "$DP_NAME_ROWS" ] && [ -z "$_lo_agrees" ]; then
  dispatch_finding row-mismatch "$DP_ROW" "$DP_NAME_ROW" "$DP_ROW_NAME" "$PLAN"
fi

if [ -n "$DP_LIVE_WRITER" ]; then
  dispatch_finding live-writer "$DP_BOUND_ROW" "$DP_LIVE_WRITER" "$DP_LIVE_SID" "$AGENT_NAME" "$DP_BOUND_TREE" "$BIONIC_SID"
fi

# == THE BRIEF FILE'S CHECK
# A bound row or a named brief file is held to the file: named, rendered for this row and name, its sum the one
# its mark records, no orchestrator slot left. The fix is the render. Last, so a fault no render fixes is first.
if [ -z "$DP_PROTOTYPE" ] && { [ -n "$DP_BRIEF_PATH" ] || [ -n "$DP_BOUND_REC" ] || [ "$DP_BRIEF_STATE" = unreadable ]; }; then
  _bf_key=""
  if [ "$DP_BRIEF_STATE" = unreadable ]; then
    _bf_key=brief-unreadable
  elif [ -z "$DP_BRIEF_PATH" ]; then
    _bf_key=brief-unnamed
  else
    case "$DP_BRIEF_STATE" in
      outside|absent|unrendered|unsummed|unsummable|edited) _bf_key="brief-$DP_BRIEF_STATE" ;;
      ok)
        if [ "$BRIEF_FILE_NAME" != "$DP_ROW_NAME" ]; then
          _bf_key=brief-other-name
        elif [ -n "$DP_BOUND_ROW" ] && [ "$BRIEF_FILE_ROW" != "$DP_BOUND_ROW" ]; then
          _bf_key=brief-other-row
        elif case "${BRIEF_FILE_TEXT%%$'\n## The row'*}" in *'<ORCHESTRATOR:'*) true ;; *) false ;; esac; then
          _bf_key=brief-slot
        fi ;;
    esac
  fi
  if [ -n "$_bf_key" ]; then
    dispatch_finding "$_bf_key" "$DP_ROW_NAME" "$DP_BOUND_ROW" "$DP_BRIEF_PATH" "$HOOK_DIR" \
      "${BRIEF_FILE_ROW:-}" "${BRIEF_FILE_NAME:-}"
  else
    units_field_v _bf_kind "$DP_BOUND_REC" kind
    _bf_re=$'\nreuse=([^\n]*)'; [[ $'\n'"$DP_CONTRACT" =~ $_bf_re ]]
    units_reuse_ok "$_bf_kind" "${BASH_REMATCH[1]-}" || dispatch_finding no-reuse "$DP_BOUND_ROW" "$UNITS_REUSE_FORMS"
  fi
fi

# == THE ONE REFUSAL, FOR EVERY FAULT
if [ -n "${DP_ASKED:-}" ]; then
  if [ "$_DISPATCH_N" -eq 1 ]; then _DISPATCH_FIRST_DETAIL="${_DISPATCH_FIRST_DETAIL}

${DP_ASKED%$'\n'}"; else _DISPATCH_LINES="${_DISPATCH_LINES}${DP_ASKED}"; fi
fi
dispatch_refuse_findings

# == WHAT AN ADMITTED DISPATCH IS TOLD
# The twins its Files gained are said by `dp_tell_admitted` only once the launch is admitted.
dp_tell_admitted() {
  local _dp_adv
  [ -n "$DP_TWINS_SAID" ] || return 0
  _dp_adv=$(_fold_emit_context PreToolUse "brief advisory (the dispatch is allowed; nothing was refused):
$DP_TWINS_SAID")
  if [ -n "$_dp_adv" ]; then
    printf '%s\n' "$_dp_adv"
  else
    while IFS= read -r _dp_adv; do
      [ -n "$_dp_adv" ] && warn "$_dp_adv"
    done <<ADV_EOF
$DP_TWINS_SAID
ADV_EOF
  fi
  return 0
}

# == THE LEDGER STOPS AT DEPTH ONE
# Only a read-only role launched from inside an agent reaches this exit, and it is admitted with no roster row.
if is_agent_context; then
  # Admitted here, so the deadline is disarmed: no refusal can follow it.
  bionic_deadline_disarm; DP_ADMITTED=1
  dp_tell_admitted
  printf '%s\n' "bionic: dispatch admitted without a roster row — a read-only role launched from inside an agent; the ledger stays at depth one" >&2
  exit 0
fi

prune_stale_rosters
# Keeps this roster's agents live to every reader after a clear re-keys the conversation.
declare -F alive_note >/dev/null 2>&1 && alive_note "$BIONIC_SID" >/dev/null 2>&1

# Two rows on one deliverable are never refused, but the second landing verdict cannot tell them apart, so the
# owner is named. Read before the append, so the new row does not answer for itself.
owning_row_for() {  # <deliverable path> -> the owning row's name, or ""
  [ -n "$1" ] && [ -f "$ROSTER_FILE" ] || return 0
  awk -F'|' -v want="$1" '
    /^#/ || /^roster-state\/[^|]*\|status=(launching|refused)\|/ { next }
    {
      name = ""; deliv = ""
      for (i = 1; i <= NF; i++) {
        if ($i ~ /^name=/)        name  = substr($i, 6)
        else if ($i ~ /^deliverable=/) deliv = substr($i, 13)
      }
      if (deliv == "") next
      n = split(deliv, parts, ",")
      for (j = 1; j <= n; j++) {
        p = parts[j]; gsub(/^ +| +$/, "", p)
        if (p != "" && p == want) { print name; exit }
      }
    }
  ' "$ROSTER_FILE" 2>/dev/null
}

CONTENDED_OWNER=""
CONTENDED_PATH=""
if [ -n "$C_DELIVERABLE" ]; then
  _old_ifs="$IFS"; IFS=','; set -f
  # shellcheck disable=SC2086
  set -- $C_DELIVERABLE
  set +f; IFS="$_old_ifs"
  for _d in "$@"; do
    _d="${_d# }"; _d="${_d% }"
    [ -n "$_d" ] || continue
    CONTENDED_OWNER=$(owning_row_for "$_d")
    if [ -n "$CONTENDED_OWNER" ]; then CONTENDED_PATH="$_d"; break; fi
  done
fi

# Admitted: the deadline is disarmed, and the row is appended again as `intended`, for the recorder to confirm.
bionic_deadline_disarm
DP_WERR=$( { printf '%s\n' "${ROW/|status=launching|/|status=intended|}" >> "$ROSTER_FILE"; } 2>&1 ) \
  || dispatch_refuse deny roster-unwritable "$ROSTER_FILE" "${DP_WERR##*: }" "$STATE_DIR"
DP_ADMITTED=1


# A row dispatched again into its recorded tree re-marks it for this name before the agent exists, so its first
# suite asks as itself. A failed mark is said, not refused.
[ -z "$DP_BOUND_TREE" ] \
  || bash "$BIONIC_LIB/../spawn-worktree.sh" mark "$DP_BOUND_TREE" --for "$AGENT_NAME" >/dev/null 2>&1 \
  || warn "the tree ${DP_BOUND_TREE} still names its last writer: spawn-worktree.sh mark --for ${AGENT_NAME} failed"

dp_tell_admitted

# The roster carries the launch; what follows is only ever said.
if [ -n "$ABSENT" ]; then
  warn "roster row for \"${AGENT_NAME:-(unnamed)}\" records absent brief field(s): ${ABSENT//,/, }"
fi
if [ -n "$C_WAIVER" ]; then
  warn "the absent-deliverable wall was waived by the brief: ${C_WAIVER}"
fi
if [ -n "$CONTENDED_OWNER" ]; then
  warn "the deliverable ${CONTENDED_PATH} is already owned by an open roster row: \"${CONTENDED_OWNER}\" — two rows on one artifact make the second landing verdict unfalsifiable"
fi

exit 0
