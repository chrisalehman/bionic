#!/bin/bash
# ENGAGE: the one act that puts a session inside bionic. Every other hook asks
# `engaged_session` first, so nothing applies until the canonical-sdlc skill is invoked,
# by the Skill tool (PreToolUse) or typed (UserPromptExpansion, no Skill call).
#
# Every doubt resolves to not engaging: the marker opens the walls. Exit 0 on every hook
# path, so the skill is never refused; `--root` exits 2 on its own misuse. The model is told,
# in one `additionalContext` object, why a held run was declined and how to resume a handoff.
#
# [WALL: tests/engage.test.sh]

set -u

command -v jq >/dev/null 2>&1 || exit 0

# ---------- THE VERB: `engage.sh --root <dir>` ----------
#
# Engages <dir> itself, never a walked-up or CLAUDE_PROJECT_DIR root. hooks.json passes no
# argument, so the typed command is the consent. Misuse (no operand, no directory, no
# session id) exits 2 with one line.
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
# Asked before anything is read or written: this runs on every Skill call on the machine.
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
# Fail open: a missed engagement leaves the session as it was.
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
# The env session id is primary, so the marker is named as every other hook names it.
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
# Created here, with `.gitignore` = `*` (`.bionic/` is machine-local), or a fresh project
# has nowhere for the marker. A symlinked `.bionic` is refused, not followed.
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

# An unusable .bionic/tmp is reported and let go.
TMP="$BDIR/tmp"
if [ -L "$TMP" ] || [ ! -d "$TMP" ] || [ ! -w "$TMP" ]; then
  echo "engage: $TMP is not a writable directory — this session stays unengaged" >&2
  exit 0
fi

# ---------- THE MARKER ----------
#
# A symlink at the marker path is refused, so a hostile repo cannot redirect the write.
[ -L "$MARKER" ] && exit 0

# Which plan to bind; a marker before any plan exists is the normal opening state.
#
#   this session already has a marker or binding -> keep it, open or closed
#   first engagement -> the one live run, unless a live session holds it; else `none`
#
# Several live runs bind nothing; the operator chooses with `session-poker.sh bind`.
# lib/binding.sh is the single writer.
BOUND=0
ENGAGE_HELD_BY=""; ENGAGE_HELD_PLAN=""
if PLAN=$(session_plan "$REPO" "$SID" 2>/dev/null); then
  BOUND=1
elif [ -e "$MARKER" ] || session_binding "$REPO" "$SID" >/dev/null 2>&1; then
  # A binding to none is kept, never re-derived: re-deriving is how a run changes hands
  # when its holder dies or clears.
  PLAN="none"
else
  PLAN="none"
  # Live runs, not merely open ones.
  RUNS=$(live_runs "$REPO" 2>/dev/null) || RUNS=""
  if [ -n "$RUNS" ] && [ "$(printf '%s\n' "$RUNS" | wc -l | tr -d ' ')" = "1" ]; then
    PLAN="$RUNS"
    # THE HELD RUN: a live holder (`bind_holders`, `patrol_live_session_ids`) keeps it,
    # and this session is told below how to bind by hand.
    if bind_holders "$REPO" "$SID" "$PLAN"; then
      ENGAGE_LIVE=$(patrol_live_session_ids 2>/dev/null) || ENGAGE_LIVE=""
      while IFS= read -r _h; do
        [ -n "$_h" ] || continue
        # Newline-delimited, so a prefix of a live id is no match.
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

# A refusal for a bound session stands; for an unbound one (a run closing mid-check) it
# falls to `none`, so a marker is always left.
bind_plan "$REPO" "$SID" "$PLAN" engage || [ "$BOUND" = 1 ] || bind_plan "$REPO" "$SID" none || :

# ---------- TELL THE MODEL WHY IT IS UNBOUND ----------
#
# On stdout, since stderr on a zero exit reaches only a debug log.
ENGAGE_CTX=""
if [ -n "$ENGAGE_HELD_BY" ] && [ "$(session_plan "$REPO" "$SID" 2>/dev/null || echo none)" = "none" ]; then
  ENGAGE_CTX="bionic: this session was left unbound — the root's one live run is bound to live session $ENGAGE_HELD_BY; bind to it only if this session is joining that run.
$(run_unbound_advisory "$ENGAGE_HELD_PLAN")"
fi

# ---------- THE RESUME COMMAND, WHOLE ----------
#
# After a /clear nothing carries the plugin root, and a resume through a variable reads to
# the farm-out wall as a suite. So for a handoff argument (`tool_input.args` or
# `command_args`, trimmed; a regular file whose first line is `bionic-handoff/v1`) the
# command is said whole, each word quoted as the shell needs.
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
  ENGAGE_FILE=""; [ -z "$ENGAGE_ARG" ] || ENGAGE_FILE="$(docs_path "$REPO" "$ENGAGE_ARG")"
  ENGAGE_POKER="$(cd "$(dirname "$0")" 2>/dev/null && pwd)/session-poker.sh" || ENGAGE_POKER=""
  if [ -n "$ENGAGE_FILE" ] && bionic_need handoff.sh handoff_is_one && handoff_is_one "$ENGAGE_FILE" no-link \
     && [ -n "$ENGAGE_POKER" ] && [ -f "$ENGAGE_POKER" ]; then
    ENGAGE_CTX="${ENGAGE_CTX:+$ENGAGE_CTX
}bionic: resume this run with this one command, as written: bash $(_engage_word "$ENGAGE_POKER") resume $(_engage_word "$ENGAGE_FILE")"
  fi
fi

# ---------- THE RETIRED SETTING, TOLD ONCE ----------
#
# `docs-root:` no longer moves the working files, and a project that still sets it carries on under .bionic/docs. It
# is told once, at its first engagement: where its old files are, what is unfinished or deferred there, and one
# command that copies them over and never overwrites. Nothing in the old folder is written. The mark lives in .bionic,
# not its tmp, which a close wipes. A run's log may stand only in the tool's home, keyed by the record's place, so the
# command puts that log at the copied record's address, where the reader takes it in.
ENGAGE_TOLD="$BDIR/docs-root-told"
if [ -f "$MARKER" ] && [ ! -e "$ENGAGE_TOLD" ] && [ ! -L "$ENGAGE_TOLD" ] \
   && ENGAGE_OLD=$(docs_root_retired "$REPO"); then
  ENGAGE_NEW="$(docs_root "$REPO")"
  ENGAGE_NOTE="bionic: tell the person this once, with any command whole.
bionic: .bionic/config.yaml still sets docs-root:, but docs-root: no longer applies: this project's working files are now always under $ENGAGE_NEW, and runs start there. The old folder, $ENGAGE_OLD, is left as it is."
  if [ ! -d "$ENGAGE_OLD" ] || ! ENGAGE_OLD_P="$(cd "$ENGAGE_OLD" 2>/dev/null && pwd -P)"; then
    ENGAGE_NOTE="$ENGAGE_NOTE
bionic: $ENGAGE_OLD does not exist, so there is nothing to bring over."
  else
    ENGAGE_RUNS="" ENGAGE_DIRS="" ENGAGE_LOGS="" ENGAGE_IDEAS=""
    bionic_need log.sh log_file && bionic_need reader.sh reader_log || :
    while IFS= read -r -d '' _p; do
      run_open "$_p" || continue
      ENGAGE_RUNS="${ENGAGE_RUNS:+$ENGAGE_RUNS; }$_p (step $KEYS_STEP)"
      _a="$(reader_log "$_p" 2>/dev/null)" && log_file "$_a" && [ "$_LOG_FILE" != "$_a" ] || continue
      case "$_a" in "$ENGAGE_OLD_P"/*) _a="$ENGAGE_NEW/${_a#"$ENGAGE_OLD_P"/}" ;; *) continue ;; esac
      ENGAGE_DIRS="$ENGAGE_DIRS $(_engage_word "${_a%/*}")"
      ENGAGE_LOGS="$ENGAGE_LOGS cp -n $(_engage_word "$_LOG_FILE") $(_engage_word "$_a");"
    done < <(_run_candidates "$ENGAGE_OLD_P" 2>/dev/null)
    while IFS= read -r _p; do
      [ -n "$_p" ] && ENGAGE_IDEAS="${ENGAGE_IDEAS:+$ENGAGE_IDEAS; }$_p"
    done < <(find "$ENGAGE_OLD_P/ideas" -type f ! -name '.*' 2>/dev/null | LC_ALL=C sort)
    ENGAGE_SRCS=""
    for _d in specs plans adrs incidents spikes record ideas; do
      [ -d "$ENGAGE_OLD_P/$_d" ] && ENGAGE_SRCS="$ENGAGE_SRCS $(_engage_word "$ENGAGE_OLD_P/$_d")"
    done
    ENGAGE_NOTE="$ENGAGE_NOTE
bionic: unfinished there: ${ENGAGE_RUNS:-none}.
bionic: deferred work there: ${ENGAGE_IDEAS:-none}."
    if [ -n "$ENGAGE_SRCS" ]; then
      ENGAGE_NOTE="$ENGAGE_NOTE
bionic: to bring it over, run this one command; it copies and never overwrites a file already there: mkdir -p $(_engage_word "$ENGAGE_NEW")$ENGAGE_DIRS;$ENGAGE_LOGS cp -Rn$ENGAGE_SRCS $(_engage_word "$ENGAGE_NEW/")"
    fi
  fi
  ENGAGE_NOTE="$ENGAGE_NOTE
bionic: once it is over, the docs-root: line can be deleted from .bionic/config.yaml. This is said once for this project."
  ENGAGE_CTX="${ENGAGE_CTX:+$ENGAGE_CTX
}$ENGAGE_NOTE"
  printf '%s\n' "$ENGAGE_OLD" > "$ENGAGE_TOLD" 2>/dev/null || :
fi

# One object.
if [ -n "$ENGAGE_CTX" ]; then
  ENGAGE_EVENT=$(_jq '.hook_event_name')
  if [ "$ROOT_MODE" -eq 1 ]; then
    # The verb answers whoever typed it, on stderr.
    printf '%s\n' "$ENGAGE_CTX" >&2
  else
    jq -nc --arg e "$ENGAGE_EVENT" --arg c "$ENGAGE_CTX" \
      '{hookSpecificOutput:{hookEventName:$e,additionalContext:$c}}' 2>/dev/null || :
  fi
fi

if [ "$ROOT_MODE" -eq 1 ] && [ -f "$MARKER" ] && [ ! -L "$MARKER" ]; then
  printf 'engage: engaged %s for session %s\n' "$REPO" "$SID"
fi

exit 0
