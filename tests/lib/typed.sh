#!/bin/bash
# tests/lib/typed.sh <session-poker.sh|spawn-worktree.sh> [<argument>...] — a command as the lead types it: the real gate
# judges it, then it runs, here and with this environment. A command that records no word of the person's skips the gate.
# TYPED_THEN is run between the two, for a fault that comes after the gate. The person's call on a cause is written by
# the hook after a call that ran, so that one command is followed by it, and leaves the command's own exit.
p="$1"; shift
r="$(cd "$(dirname "$0")/../.." && pwd -P)"
. "$r/payload/scripts/lib/loader.sh"; . "$r/payload/scripts/lib/acts.sh"
if [ -n "${CLAUDE_CODE_SESSION_ID:-}" ] && acts_worded "$@"; then
  c="bash $p"; q="'"; e="'\\''"; for a in "$@"; do c="$c '${a//$q/$e}'"; done
  g="${p%/*}/bash-walls.sh"; [ -f "$g" ] || g="$r/hooks/bash-walls.sh"
  j="$(jq -n --arg s "$CLAUDE_CODE_SESSION_ID" --arg d "$PWD" --arg c "$c" --arg u "toolu_typed$$" \
    '{session_id:$s, cwd:$d, hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:$c}, tool_use_id:$u}')"
  bash "$g" >/dev/null <<< "$j" || exit
  eval "${TYPED_THEN:-}"
  case " $* " in ' finding-move '*' --starter person '*) "$BASH" "$p" "$@" || exit
    bash "${g%/*}/execution-recorder.sh" >/dev/null <<< "${j/PreToolUse/PostToolUse}"; exit 0 ;; esac
fi
exec "$BASH" "$p" "$@"
