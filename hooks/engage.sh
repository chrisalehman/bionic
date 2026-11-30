#!/bin/bash
# ENGAGE: the one act that puts a session inside bionic. Every other bionic hook asks
# `engaged_session` first, so nothing applies until the canonical-sdlc skill is invoked.
#
# Two paths, registered twice in hooks/hooks.json:
#   PreToolUse / tool_name "Skill" / tool_input.skill   the model-invoked path
#   UserPromptExpansion / command_name                  the typed slash command, which is
#                                                       no Skill call and no plain prompt
# The name is accepted qualified or bare, with or without the leading slash.
#
# Every doubt resolves to NOT engaging: the marker this writes is the one artifact whose
# presence opens the walls, so a wrong engagement binds a session that never consented.
#
# Exit 0 on every hook path: a trigger that refused the skill would block the front door.
# The typed verb `engage.sh --root <dir>` exits 2 on its own misuse. To the model it says,
# at most once, one `hookSpecificOutput.additionalContext` object on stdout: why the count
# rule declined a run another live session holds, and the resume command for a handoff.
#
# [WALL: tests/engage.test.sh]

set -u

command -v jq >/dev/null 2>&1 || exit 0

# ---------- THE VERB: `engage.sh --root <dir>` ----------
#
# Engages <dir> itself: never walked up to an enclosing `.bionic`, never overridden by
# CLAUDE_PROJECT_DIR, the marker under `<dir>/.bionic/tmp`. hooks.json passes no argument,
# so `--root` comes only from a typed command, which is the consent; no payload is read and
# the session id is the environment's.
#
# Misuse exits 2 with one line: no operand, an operand that is not a directory, no session
# id. Past that the verb takes the hook's own path and prints its one line only when the
# marker is there.
ROOT_ARG=""
ROOT_MODE=0
if [ "${1:-}" = "--root" ]; then
  ROOT_MODE=1
  if [ $# -ne 2 ] || [ -z "${2:-}" ]; then
    echo "engage: usage: engage.sh --root <dir> — engages <dir> for this session (CLAUDE_CODE_SESSION_ID)" >&2
    exit 2
  fi
  ROOT_ARG="$(cd "$2" 2>/dev/null && pwd -P)" || ROOT_ARG=""
  if [ -z "$ROOT_ARG" ] || [ ! -d "$ROOT_ARG" ]; then
    echo "engage: --root $2 is not a directory — nothing engaged" >&2
    exit 2
  fi
  if [ -z "${CLAUDE_CODE_SESSION_ID:-}" ]; then
    echo "engage: --root needs this session's id in CLAUDE_CODE_SESSION_ID — nothing engaged" >&2
    exit 2
  fi
  INPUT=""
else
  INPUT=$(cat)
fi

_jq() { printf '%s' "$INPUT" | jq -r "$1 // empty" 2>/dev/null; }

# ---------- IS THIS THE TRIGGER? ----------
#
# Asked before anything is read or written: this runs on every Skill call and command
# expansion on the machine, and for all but one name must do nothing.
if [ "$ROOT_MODE" -eq 0 ]; then
  NAME=""
  case "$(_jq '.hook_event_name')" in
    PreToolUse)
      [ "$(_jq '.tool_name')" = "Skill" ] || exit 0
      NAME=$(_jq '.tool_input.skill')
      ;;
    UserPromptExpansion)
      NAME=$(_jq '.command_name')
      ;;
    *) exit 0 ;;
  esac

  # Exactly `(bionic:)?canonical-sdlc`, plus an optional leading slash.
  case "${NAME#/}" in
    canonical-sdlc|bionic:canonical-sdlc) ;;
    *) exit 0 ;;
  esac
fi

if [ "$ROOT_MODE" -eq 1 ]; then
  CWD="$ROOT_ARG"
else
  CWD="${CLAUDE_PROJECT_DIR:-}"
  if [ -z "$CWD" ]; then
    CWD=$(_jq '.cwd')
  fi
fi
[ -n "$CWD" ] && [ -d "$CWD" ] || exit 0

# ---------- the library ----------
#
# Fail open: a missed engagement leaves the session as it was; a refused invocation is a
# broken front door.
BIONIC_LIB_WANT="root.sh run.sh session.sh binding.sh patrol.sh"
# Find the library through lib/loader.sh beside this hook; payload/scripts/lib/loader.sh says how.
_bl_dir="$(dirname "$0")"; _bl_l="$_bl_dir/../scripts/lib/loader.sh"; [ -r "$_bl_l" ] || _bl_l="$_bl_dir/../payload/scripts/lib/loader.sh"
# shellcheck source=/dev/null
if [ -r "$_bl_l" ]; then . "$_bl_l"; bionic_load; else
  BIONIC_LIB=""; BIONIC_LIB_MISSING="${BIONIC_LIB_WANT%% *}"; BIONIC_LIB_CANDS="$_bl_dir/../scripts/lib, $_bl_dir/../payload/scripts/lib"
  loader_fail_open() { echo "$1: library $BIONIC_LIB_MISSING not found at $BIONIC_LIB_CANDS — hook stepping aside; run /bionic:doctor" >&2; exit 0; }
  loader_fail_closed() { set -- "$1"; [ "${#1}" -le 25 ] || set -- "${1:0:24}…"; echo "bionic: load refused — $1 cannot load the bionic library (run /bionic:doctor)" >&2; exit 2; }
fi
if [ -n "$BIONIC_LIB_MISSING" ]; then loader_fail_open "engage"; fi
# shellcheck source=/dev/null
. "$BIONIC_LIB/root.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/run.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/session.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/binding.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/patrol.sh"   # patrol_live_session_ids, the liveness the sweeper reads

# ---------- ROOT, SESSION ID, MARKER PATH ----------
#
# The env session id is primary, the payload a witness: the marker name must be the one
# every other hook builds from its own `session_id`. `engaged_marker_path` owns the shape
# rule. Under `--root` the root is the directory named, never the walk's answer.
if [ "$ROOT_MODE" -eq 1 ]; then
  REPO="$ROOT_ARG"
else
  REPO=$(project_root "$CWD")
fi
[ -n "$REPO" ] && [ -d "$REPO" ] || exit 0

SID=$(session_id "$(_jq '.session_id')" 2>/dev/null) || SID=""
[ -n "$SID" ] || exit 0

MARKER=$(engaged_marker_path "$REPO" "$SID") || exit 0

# ---------- THE TREE ----------
#
# Created here, or a first run in a fresh project would engage with nowhere to put the
# marker. `.gitignore` = `*` goes with it: `.bionic/` is machine-local. A symlinked
# `.bionic` is refused, not followed, or the engagement would land where the link points.
BDIR="$REPO/.bionic"
[ -L "$BDIR" ] && exit 0

FRESH=no
[ -d "$BDIR" ] || FRESH=yes

mkdir -p "$BDIR/tmp" 2>/dev/null || {
  echo "engage: cannot create $BDIR/tmp — this session stays unengaged" >&2
  exit 0
}
if [ "$FRESH" = "yes" ] && [ ! -e "$BDIR/.gitignore" ]; then
  printf '*\n' > "$BDIR/.gitignore" 2>/dev/null || :
fi

# An existing .bionic/tmp that is not a real writable directory is reported and let go:
# refusing the invocation is not the repair.
TMP="$BDIR/tmp"
if [ -L "$TMP" ] || [ ! -d "$TMP" ] || [ ! -w "$TMP" ]; then
  echo "engage: $TMP is not a writable directory — this session stays unengaged" >&2
  exit 0
fi

# ---------- THE MARKER ----------
#
# A symlink at the marker path is refused before it is followed, so a hostile repo cannot
# have this write clobber a file outside the tree.
[ -L "$MARKER" ] && exit 0

# The plan is a field, not a precondition: a marker written before any plan exists is the
# normal opening state.
#
#   a marker or binding for this session exists -> keep its binding, open or closed; a
#                                                  binding is ended by hand, never moved
#                                                  onto another session's run
#   no marker yet (first engagement)            -> exactly one live run: bind to it, unless
#                                                  a live session holds it; else `none`
#
# Several live runs bind nothing: session-start lists them and the operator chooses with
# `session-poker.sh bind <plan>`. `session_plan` only reads the field, so a bound session
# walks no tree. `payload/scripts/lib/binding.sh` is the single writer; this hook only
# decides which plan, and every path exits 0.
BOUND=0
ENGAGE_HELD_BY=""; ENGAGE_HELD_PLAN=""
if PLAN=$(session_plan "$REPO" "$SID" 2>/dev/null); then
  BOUND=1
elif [ -e "$MARKER" ] || session_binding "$REPO" "$SID" >/dev/null 2>&1; then
  # A marker or a binding beside the seal that names no plan is a binding too, kept as
  # `none` and never re-derived: re-deriving is how a run changes hands, as when a holder
  # dies or clears and a bystander's next invocation would find the run unheld. A later
  # binding is made by hand or by the governing skill's bind-on-first-write.
  PLAN="none"
else
  PLAN="none"
  # Live runs, not merely open ones: an open but quiet run is not being worked.
  RUNS=$(live_runs "$REPO" 2>/dev/null) || RUNS=""
  if [ -n "$RUNS" ] && [ "$(printf '%s\n' "$RUNS" | wc -l | tr -d ' ')" = "1" ]; then
    PLAN="$RUNS"
    # THE HELD RUN. Before the guess is written, the other sessions' markers are asked
    # whether one names this plan (`bind_holders`); a holder that is live keeps it, and
    # this session is written `none` and told below how to bind by hand. Live is the
    # sweeper's word (`patrol_live_session_ids`, lib/patrol.sh), asked only when a holder
    # exists. This declines a guess, never a hand bind, which goes straight to `bind_plan`.
    if bind_holders "$REPO" "$SID" "$PLAN"; then
      ENGAGE_LIVE=$(patrol_live_session_ids 2>/dev/null) || ENGAGE_LIVE=""
      while IFS= read -r _h; do
        [ -n "$_h" ] || continue
        # Newline-delimited containment, so an id that is a prefix of a live one is no match.
        case "
$ENGAGE_LIVE
" in
          *"
$_h
"*) ENGAGE_HELD_BY="$_h"; ENGAGE_HELD_PLAN="$PLAN"; PLAN="none"; break ;;
        esac
      done <<< "$BIND_HOLDERS"
    fi
  fi
fi

# One statement: write the binding; a refusal for a session already bound stands; a refusal
# for an unbound one (a run closing between the walk and the writer's own check) falls to
# `none`, so the session is never left with no marker. `engage` names the act in the run's
# bind event. One line, because tests/cross-gate-agreement.test.sh §B2 mutates this call
# site and a second `bind_plan` line would leave the mutation unreached.
bind_plan "$REPO" "$SID" "$PLAN" engage || [ "$BOUND" = 1 ] || bind_plan "$REPO" "$SID" none || :

# ---------- TELL THE MODEL WHY IT IS UNBOUND ----------
#
# Only when THE HELD RUN declined a binding and the marker says so. stdout's
# `additionalContext`, since stderr on a zero exit reaches only a debug log. The second line
# is `run_unbound_advisory`'s sentence, as every gate says it.
ENGAGE_CTX=""
if [ -n "$ENGAGE_HELD_BY" ] && [ "$(session_plan "$REPO" "$SID" 2>/dev/null || echo none)" = "none" ]; then
  ENGAGE_CTX="bionic: this session was left unbound — the root's one live run is bound to live session $ENGAGE_HELD_BY; bind to it only if this session is joining that run.
$(run_unbound_advisory "$ENGAGE_HELD_PLAN")"
fi

# ---------- THE RESUME COMMAND, WHOLE ----------
#
# Nothing a session sees after a /clear carries the plugin root, and a resume run through a
# variable reads to the farm-out wall as a suite. So when the invocation's argument is a
# handoff file, the one command is said here, whole: `bash <this hooks folder, absolute>/
# session-poker.sh resume <the file, absolute>`, each word quoted when the shell would split
# or expand it.
#
# The argument is `tool_input.args` on PreToolUse and `command_args` on UserPromptExpansion,
# the whole text trimmed. A handoff is what hooks/session-start.sh reads as one: a regular
# file, not a symlink, first line `bionic-handoff/v1`; a relative path reads against the
# root. Any doubt says nothing.
_engage_word() {  # <text> -> the text as one shell word
  case "$1" in
    *[!A-Za-z0-9_./:@%+=,-]*) printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")" ;;
    *) printf '%s' "$1" ;;
  esac
}
if [ "$ROOT_MODE" -eq 0 ]; then
  ENGAGE_ARG=""
  case "$(_jq '.hook_event_name')" in
    PreToolUse)          ENGAGE_ARG=$(_jq '.tool_input.args') ;;
    UserPromptExpansion) ENGAGE_ARG=$(_jq '.command_args') ;;
  esac
  case "$ENGAGE_ARG" in *[[:cntrl:]]*) ENGAGE_ARG="" ;; esac
  ENGAGE_ARG="${ENGAGE_ARG#"${ENGAGE_ARG%%[![:space:]]*}"}"
  ENGAGE_ARG="${ENGAGE_ARG%"${ENGAGE_ARG##*[![:space:]]}"}"
  case "$ENGAGE_ARG" in
    '') ENGAGE_FILE="" ;;
    /*) ENGAGE_FILE="$ENGAGE_ARG" ;;
    *)  ENGAGE_FILE="$REPO/${ENGAGE_ARG#./}" ;;
  esac
  ENGAGE_POKER="$(cd "$(dirname "$0")" 2>/dev/null && pwd)/session-poker.sh" || ENGAGE_POKER=""
  if [ -n "$ENGAGE_FILE" ] && bionic_need handoff.sh handoff_is_one && handoff_is_one "$ENGAGE_FILE" no-link \
     && [ -n "$ENGAGE_POKER" ] && [ -f "$ENGAGE_POKER" ]; then
    ENGAGE_CTX="${ENGAGE_CTX:+$ENGAGE_CTX
}bionic: resume this run with this one command, as written: bash $(_engage_word "$ENGAGE_POKER") resume $(_engage_word "$ENGAGE_FILE")"
  fi
fi

# One object, whatever is said.
if [ -n "$ENGAGE_CTX" ]; then
  ENGAGE_EVENT=$(_jq '.hook_event_name')
  if [ "$ROOT_MODE" -eq 1 ]; then
    # The verb has no event to answer on: its reader is whoever typed it, on stderr.
    printf '%s\n' "$ENGAGE_CTX" >&2
  else
    jq -nc --arg e "$ENGAGE_EVENT" --arg c "$ENGAGE_CTX" \
      '{hookSpecificOutput:{hookEventName:$e,additionalContext:$c}}' 2>/dev/null || :
  fi
fi

# The verb says what it engaged, only when the marker is there.
if [ "$ROOT_MODE" -eq 1 ] && [ -f "$MARKER" ] && [ ! -L "$MARKER" ]; then
  printf 'engage: engaged %s for session %s\n' "$REPO" "$SID"
fi

exit 0
