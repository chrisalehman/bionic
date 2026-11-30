#!/bin/bash
# hooks/stop-check.sh — the observation, run by hand before stopping a subagent:
#
#   bash <plugin-root>/hooks/stop-check.sh <agent-name-or-id> [deliverable-path ...] [--progress <path>] [--claims <pattern>]
#
# Prints the agent's evidence tier: working-log recency, last message, repo activity, each
# contracted deliverable, and the progress artifact and claimed process when named. It decides
# nothing. Only a successful run prints the machine line, last; hooks/execution-recorder.sh reads
# it, so a usage error or an unresolved target (exit 1) leaves nothing a stop could spend.
# Registered on no channel.
# [WALL: tests/stop-check.test.sh]

set -uo pipefail

# The usage names the copy that ran; CLAUDE_PLUGIN_ROOT is unset outside a plugin context.
HOOK_DIR="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"
[ -n "$HOOK_DIR" ] || HOOK_DIR="$(dirname "$0")"

MAX_MESSAGE_CHARS=600

usage() {  # [reason]
  [ -n "${1:-}" ] && echo "$1" >&2
  echo "Usage: bash ${HOOK_DIR}/stop-check.sh <agent-name-or-id> [deliverable-path ...] [--progress <path>]" >&2
  echo "" >&2
  echo "Prints one subagent's evidence tier. Decides nothing." >&2
  exit 1
}

# The target comes first. An unknown `-` token is a usage error, never a deliverable, so a typo
# such as `--progres` cannot drop a channel. One --progress path and one --claims pattern at most,
# and an empty value is a missing one. No arrays: an empty array under `set -u` crashes bash 3.2.
case "${1:-}" in
  "") usage ;;
  -*) usage "The target comes first: '$1' is an option, not an agent." ;;
esac
TARGET="$1"; shift

PROGRESS_PATH=""
PROGRESS_NAMED=0
CLAIMS_PATTERN=""
CLAIMS_NAMED=0
ARGN=$#
while [ "$ARGN" -gt 0 ]; do
  arg="$1"; shift; ARGN=$((ARGN - 1))
  case "$arg" in
    --progress)
      [ "$PROGRESS_NAMED" -eq 0 ] || usage "Only one --progress path may be named; got a second."
      [ "$ARGN" -gt 0 ] || usage "--progress needs a path."
      [ -n "$1" ] || usage "--progress needs a path."
      PROGRESS_PATH="$1"; shift; ARGN=$((ARGN - 1)); PROGRESS_NAMED=1 ;;
    --claims)
      [ "$CLAIMS_NAMED" -eq 0 ] || usage "Only one --claims pattern may be named; got a second."
      [ "$ARGN" -gt 0 ] || usage "--claims needs a pattern."
      [ -n "$1" ] || usage "--claims needs a pattern."
      CLAIMS_PATTERN="$1"; shift; ARGN=$((ARGN - 1)); CLAIMS_NAMED=1 ;;
    -*)
      usage "Unknown option: $arg" ;;
    *)
      set -- "$@" "$arg" ;;
  esac
done

# A target is a name, an agent id or `name@team`, compared literally, never as a pattern.
# [WALL: tests/stop-check.test.sh]
# The same projects directory the stop guard and hooks/preflight-probe.sh read.
PROJECTS="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects"
TARGET_BASE="${TARGET%@*}"
[ -n "$TARGET_BASE" ] || TARGET_BASE="$TARGET"

# The target resolves against this session's roster (observe_roster_walk), never a scan of the
# metadata files, which outlive agents. Fails open: a report that dies with its subject is worthless.
BIONIC_LIB_WANT="roots.sh root.sh session.sh agents.sh observe.sh"
# Find the library through lib/loader.sh beside this hook; payload/scripts/lib/loader.sh says how.
_bl_dir="$(dirname "$0")"; _bl_l="$_bl_dir/../scripts/lib/loader.sh"; [ -r "$_bl_l" ] || _bl_l="$_bl_dir/../payload/scripts/lib/loader.sh"
# shellcheck source=/dev/null
if [ -r "$_bl_l" ]; then . "$_bl_l"; bionic_load; else
  BIONIC_LIB=""; BIONIC_LIB_MISSING="${BIONIC_LIB_WANT%% *}"; BIONIC_LIB_CANDS="$_bl_dir/../scripts/lib, $_bl_dir/../payload/scripts/lib"
  loader_fail_open() { echo "$1: library $BIONIC_LIB_MISSING not found at $BIONIC_LIB_CANDS — hook stepping aside; run /bionic:doctor" >&2; exit 0; }
  loader_fail_closed() { set -- "$1"; [ "${#1}" -le 25 ] || set -- "${1:0:24}…"; echo "bionic: load refused — $1 cannot load the bionic library (run /bionic:doctor)" >&2; exit 2; }
fi
if [ -n "$BIONIC_LIB_MISSING" ]; then loader_fail_open "stop-check"; fi
# shellcheck source=/dev/null
. "$BIONIC_LIB/roots.sh"
. "$BIONIC_LIB/root.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/session.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/agents.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/observe.sh"

CWD="$(pwd)"
# The root maps a worktree onto its main repository; the slugs carry the cwd too, since the harness
# names a project directory after the path the session started in.
REPO_ROOT=$(project_root "$CWD")
SLUGS="$(slugify "$CWD")"
if [ -n "$REPO_ROOT" ] && [ "$REPO_ROOT" != "$CWD" ]; then
  SLUGS="${SLUGS}
$(slugify "$REPO_ROOT")"
fi

# A contracted path resolves against the project or the docs root (observe_abs_path). A path that
# climbs out with `..` is reported like any other: the landing gate judges it, not this command.
PROJECT_DIR="${REPO_ROOT:-$CWD}"
DOCS_ROOT="$(docs_root "$PROJECT_DIR")"

# This command has no payload, so the session key is the one the harness exports; without it the
# roster cannot be read and the look says so.
OWN_SESSION_ID=$(session_id "" 2>/dev/null) || OWN_SESSION_ID=""

# The transcript is <projects>/<slug>/<session-id>.jsonl; a keyed walk covers a worktree cwd filed
# under another slug.
own_transcript() {  # -> the transcript file of THIS session, or nothing
  local slug d
  [ -n "$OWN_SESSION_ID" ] || return 1
  while IFS= read -r slug; do
    [ -n "$slug" ] || continue
    if [ -f "$PROJECTS/$slug/$OWN_SESSION_ID.jsonl" ]; then
      printf '%s\n' "$PROJECTS/$slug/$OWN_SESSION_ID.jsonl"; return 0
    fi
  done <<< "$SLUGS"
  for d in "$PROJECTS"/*/"$OWN_SESSION_ID.jsonl"; do
    [ -f "$d" ] && { printf '%s\n' "$d"; return 0; }
  done
  return 1
}
OWN_TRANSCRIPT=$(own_transcript) || OWN_TRANSCRIPT=""

# The look is observe_agent (lib/observe.sh), the same one the stop guard decides from.
OBSERVE_ROOT="$PROJECT_DIR"
OBSERVE_SESSION="$OWN_SESSION_ID"
OBSERVE_TRANSCRIPT="$OWN_TRANSCRIPT"
OBSERVE_DOCS_ROOT="$DOCS_ROOT"
OBSERVE_ROSTER=""
if [ -n "$REPO_ROOT" ] && [ -n "$OWN_SESSION_ID" ]; then
  OBSERVE_ROSTER="$(roster_path "$REPO_ROOT" "$OWN_SESSION_ID")"
fi
# Empty is "not named", a different fact from "named and absent".
OBSERVE_PROGRESS_ARG=""
[ "$PROGRESS_NAMED" -eq 1 ] && OBSERVE_PROGRESS_ARG="$PROGRESS_PATH"
OBSERVE_CLAIMS_ARG=""
[ "$CLAIMS_NAMED" -eq 1 ] && OBSERVE_CLAIMS_ARG="$CLAIMS_PATTERN"

echo "OBSERVATION — target as typed: ${TARGET}"

observe_agent "$TARGET" "$@"

if [ "$OBS_OK" -ne 1 ]; then
  echo "Resolved:      live, but no agent id — this session's roster carries no \`confirmed\` or"
  echo "               \`identified\` row with an agent id for '${OBS_NAME:-$TARGET_BASE}'."
  echo ""
  echo "A working log is filed under an agent's id, and a dispatch records that id on its"
  echo "roster row when the agent starts. Without it there is no evidence tier to print."
  echo "This command decides nothing."
  exit 1
fi

echo "Resolved:      ${OBS_ID}"
echo "               name: ${OBS_NAME} · type: ${OBS_TYPE} · model: ${OBS_MODEL}"
echo "               task: ${OBS_DESC}"
echo "Session:       ${OBS_SESSION}"
echo "Classification: OURS — ${OBS_OURS_BECAUSE}."
echo "Contract (roster):  deliverables=$(line_field "$OBS_ROW" deliverable || true)  progress=$(line_field "$OBS_ROW" progress || true)"
if [ -n "$OBS_ADOPTED_FROM" ]; then
  echo "Note:          adopted from ${OBS_ADOPTED_FROM}; its working log was found under session ${OBS_SESSION} (the newest copy of it anywhere in this project — D8)."
fi
echo ""

# ---------- evidence 1: the working log (§2.2 — unfakeable, written by working) ----------
echo "Working log:   ${OBS_LOG}"
if [ -f "$OBS_LOG" ]; then
  echo "  last write:  $(fmt_epoch "$OBS_LOG_MTIME")  (age $(fmt_age "$OBS_LOG_AGE"))"
  echo "  size:        ${OBS_LOG_SIZE} bytes"
  LAST_MSG=$(tail -400 "$OBS_LOG" 2>/dev/null \
    | jq -R -r 'fromjson? | select(.type=="assistant")
                | ((.message.content // []) | map(select(.type=="text").text) | join(" "))
                | select(length > 0)' 2>/dev/null \
    | tail -1)
  if [ -n "$LAST_MSG" ]; then
    echo "  last message: ${LAST_MSG:0:$MAX_MESSAGE_CHARS}"
  else
    echo "  last message: (none yet — no assistant text in the last 400 lines)"
  fi
else
  echo "  last write:  (no working log on disk yet)"
fi
echo ""

# ---------- evidence 2: repo activity ----------
echo "Repo activity:"
if [ -n "$REPO_ROOT" ]; then
  echo "  root:        ${REPO_ROOT}"
  echo "  HEAD:        $(git -C "$REPO_ROOT" log -1 --format='%h %s' 2>/dev/null)"
  echo "  uncommitted: $(git -C "$REPO_ROOT" status --porcelain 2>/dev/null | grep -c .) path(s)"
else
  echo "  (cwd is not inside a git repository — no repo evidence available)"
fi
echo ""

# ---------- evidence 3: the contracted deliverables (§2.2 — meaning from the contract) ----------
#
# The states are observe_agent's; the size and age are display only.
echo "Deliverables:"
if [ -n "$OBS_DELIV_MISMATCH" ]; then
  echo "  (note: the roster recorded a different deliverable set: ${OBS_DELIV_MISMATCH} — not judged)"
fi
if [ -z "$OBS_DELIVERABLES" ]; then
  echo "  (none named on the command line — pass each contracted path as an argument)"
else
  OLDIFS="$IFS"; IFS=','; set -f; set -- $OBS_DELIVERABLES; set +f; IFS="$OLDIFS"
  for pair in "$@"; do
    dstate="${pair%%:*}"; d="${pair#*:}"
    dp="$(observe_abs_path "$d")"
    case "$dstate" in
      present)
        echo "  ${d} — PRESENT, $(file_size "$dp") bytes, last write $(fmt_epoch "$(file_mtime "$dp" || echo 0)") (age $(fmt_age $((OBS_NOW - $(file_mtime "$dp" || echo 0)))))" ;;
      empty)
        echo "  ${d} — PRESENT but EMPTY, 0 bytes" ;;
      dir)
        echo "  ${d} — PRESENT as a directory, $(find "$dp" -type f 2>/dev/null | grep -c .) file(s)" ;;
      *)
        echo "  ${d} — ABSENT" ;;
    esac
  done
fi

# ---------- evidence 4: the progress artifact (D-6 — the task's own byproducts) ----------
#
# A long command silences the working log, so the work's own byproducts tell a healthy run from a
# wedged one. Printed only when the contract named a path.
if [ "$OBS_PROGRESS_NAMED" -eq 1 ]; then
  echo ""
  echo "-- progress artifact (D-6) --"
  if [ -n "$OBS_PROGRESS_MISMATCH" ]; then
    echo "  (note: the roster recorded a different progress path: ${OBS_PROGRESS_MISMATCH} — not judged)"
  fi
  if [ "$OBS_PROGRESS_STATE" = "present" ]; then
    echo "progress: ${OBS_PROGRESS}  last-write $(fmt_epoch "$OBS_PROGRESS_MTIME") ($(fmt_age "$OBS_PROGRESS_AGE") ago)  size $(file_size "$OBS_PROGRESS_ABS")B"
  else
    echo "progress: ${OBS_PROGRESS}  ABSENT"
  fi
  # The declared cadence qualifies the age above; observe_class compares them, never this command.
  if [ -n "$OBS_CADENCE" ]; then
    echo "cadence:  ${OBS_CADENCE}  (declared in the dispatch contract)"
  fi
fi

# Does a process matching the claimed pattern exist now. Presence only, never health.
if [ "$OBS_CLAIMS_NAMED" -eq 1 ]; then
  echo ""
  echo "-- claimed process (P2) --"
  echo "claims:   pattern='${OBS_CLAIMS}'  source=${OBS_CLAIMS_SOURCE}"
  if observe_claims_live "$OBS_CLAIMS"; then
    echo "live:     yes — a process matching this pattern exists right now"
  else
    echo "live:     no — no process matching this pattern was found"
  fi
  echo "This is an existence check only. It decides nothing."
fi

echo ""
echo "This command decides nothing. It prints evidence; the judgment is yours."

# The machine line, rendered by the library from the facts observe_agent computed.
observe_machine_line
exit 0
