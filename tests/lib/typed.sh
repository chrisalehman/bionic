#!/bin/bash
# tests/lib/typed.sh <session-poker.sh|spawn-worktree.sh> [<argument>...] — a command as the lead types it: the real gate
# judges it, then it runs, here and with this environment. A command that records no word of the person's skips the gate.
# TYPED_THEN is run between the two, for a fault that comes after the gate.
p="$1"; shift
r="$(cd "$(dirname "$0")/../.." && pwd -P)"
. "$r/payload/scripts/lib/loader.sh"; . "$r/payload/scripts/lib/acts.sh"
if [ -n "${CLAUDE_CODE_SESSION_ID:-}" ] && acts_worded "${p##*/}" "$@"; then
  c="bash $p"; q="'"; e="'\\''"; for a in "$@"; do c="$c '${a//$q/$e}'"; done
  g="${p%/*}/bash-walls.sh"; [ -f "$g" ] || g="$r/hooks/bash-walls.sh"
  jq -n --arg s "$CLAUDE_CODE_SESSION_ID" --arg d "$PWD" --arg c "$c" --arg u "toolu_typed$$" \
    '{session_id:$s, cwd:$d, hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:$c}, tool_use_id:$u}' \
    | bash "$g" >/dev/null || exit
  eval "${TYPED_THEN:-}"
fi
exec "$BASH" "$p" "$@"
