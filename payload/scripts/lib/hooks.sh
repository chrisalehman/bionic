#!/bin/bash
# hooks.sh — the legacy managed-hook channel's strip: it deletes the user settings.json managed-hook
# entries whose command names the pre-plugin `~/.claude/hooks/` directory, and nothing else. The count
# is detect.sh's (read-only); remove.sh keeps its own copy for its standalone door.
#
# Sourced, never executed:  . "${CLAUDE_PLUGIN_ROOT}/scripts/lib/hooks.sh"

# deps.sh's symlink resolver, copied because this file is sourced alone. Without readlink the write
# lands on the link's path and replaces the link with a regular file.
bionic_link_target() {  # <path> — the final target of a symlink chain, else <path>
  local p="${1:-}" link dir n=0
  while [ -L "$p" ] && [ "$n" -lt 40 ]; do
    link="$(readlink "$p" 2>/dev/null)" || break
    [ -n "$link" ] || break
    case "$link" in
      /*) p="$link" ;;
      *)  dir="${p%/*}"; [ "$dir" = "$p" ] && dir="."; p="${dir}/${link}" ;;
    esac
    n=$((n + 1))
  done
  printf '%s\n' "$p"
}

# The substring that puts an entry on the legacy channel; detect.sh and remove.sh spell the same one.
BIONIC_LEGACY_HOOK_SUBSTR='.claude/hooks/'

# The same program as remove.sh's RM_LEGACY_HOOK_STRIP_JQ. It filters inside each matcher group, since
# a group can hold a foreign hook, then drops groups and a `hooks` object left empty.
BIONIC_LEGACY_HOOK_STRIP_JQ='
  if (.hooks | type) != "object" then .
  else
      .hooks |= with_entries(
        .value |= ( map( .hooks |= map(select(((.command? // "") | contains("'"${BIONIC_LEGACY_HOOK_SUBSTR}"'")) | not)) )
                    | map(select((.hooks | length) > 0)) )
      )
    | .hooks |= with_entries(select((.value | length) > 0))
    | if (.hooks | length) == 0 then del(.hooks) else . end
  end
'

# hooks_strip_legacy_channel <settings-file> -> 0 when rewritten; nonzero leaves the file as found and
# no tmp behind. Never prompts: consent is the caller's. The symlink's target keeps its own mode (often
# 0600, holding tokens): the stale tmp is removed, and umask and chmod both act before the mv.
hooks_strip_legacy_channel() {  # <settings-file>
  local settings="${1:-}"
  local tmp mode
  [ -n "$settings" ] || return 1
  [ -f "$settings" ] || return 1
  command -v jq >/dev/null 2>&1 || return 1

  settings="$(bionic_link_target "$settings")"
  tmp="${settings}.bionic.tmp"
  mode="$(stat -L -f '%Lp' "$settings" 2>/dev/null || stat -L -c '%a' "$settings" 2>/dev/null)"
  [ -e "$settings" ] || mode=""
  rm -f "$tmp"
  if (umask 077; jq "$BIONIC_LEGACY_HOOK_STRIP_JQ" "$settings" > "$tmp") \
     && { [ -z "$mode" ] || chmod "$mode" "$tmp"; } \
     && mv "$tmp" "$settings"; then
    return 0
  fi
  rm -f "$tmp"
  return 1
}
