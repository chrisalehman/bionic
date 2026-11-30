#!/bin/bash
# payload/scripts/lib/env.sh — the one home of bionic's environment settings: the names bionic puts in the CLI's
# settings.json `env` (the file the CLI itself reads, so it reaches every session however started), the shell rc
# item and the working-principles item. env_get reads the file and env_live this process: a value written reaches
# only a process started afterwards, so both are reported. Writes go through deps.sh's _dep_settings_write_jq,
# which keeps the file's mode. Sourced.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac

bionic_need deps.sh _dep_settings_write_jq

bionic_need markers.sh markers_set

# Setup writes, remove deletes and doctor reports this list. remove.sh carries a copy as RM_ENV_KEYS, held equal
# by tests/env.test.sh.
ENV_KEYS="CLAUDE_CODE_ENABLE_TODO_TOOLS BASH_MAX_TIMEOUT_MS CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS CLAUDE_CODE_DISABLE_AUTO_MEMORY"

# The value of each name: the native task tools are gated behind TODO_TOOLS; thirty minutes is above bionic's
# longest command; AGENT_TEAMS opens the channel a dispatched agent reports through; auto memory is text that
# reaches every session with no review, which a project's own settings can still turn back on.
env_default() {  # <key> — prints the value, exit 1 if the key is not bionic's
  case "${1:-}" in
    CLAUDE_CODE_ENABLE_TODO_TOOLS)        echo "1" ;;
    BASH_MAX_TIMEOUT_MS)                  echo "1800000" ;;
    CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS) echo "1" ;;
    CLAUDE_CODE_DISABLE_AUTO_MEMORY)      echo "1" ;;
    *)                                    return 1 ;;
  esac
  return 0
}

# Named literals, since remove.sh's standalone door carries copies. `(.env // {})`: a machine that never ran
# setup has no `env`, and `+` on null fails.
ENV_SET_JQ='.env = ((.env // {}) + {($k): $v})'
# An emptied `env` goes too: an `"env": {}` reads as a bionic setting nobody can find.
ENV_UNSET_JQ='if has("env") then (.env |= del(.[$k])) | (if (.env | length) == 0 then del(.env) else . end) else . end'

# The one shape a name can take both as a shell variable and a jq argument: a typo never becomes an eval.
_env_valid_key() {  # <key>
  case "${1:-}" in
    [A-Za-z_]*) ;;
    *) return 1 ;;
  esac
  case "${1}" in
    *[!A-Za-z0-9_]*) return 1 ;;
  esac
  return 0
}

# env_get <key> -> the file's value; rc 1 when the name, the file or jq is absent.
env_get() {
  local key="${1:-}" settings value
  _env_valid_key "$key" || return 1
  command -v jq >/dev/null 2>&1 || return 1
  settings="$(_dep_settings_file)"
  [ -f "$settings" ] || return 1
  value="$(jq -r --arg k "$key" '.env[$k] // empty' "$settings" 2>/dev/null)" || return 1
  [ -n "$value" ] || return 1
  printf '%s\n' "$value"
  return 0
}

# Adds one name to whatever `env` holds: it is the user's too.
env_set() {  # <key> <value>
  local key="${1:-}" value="${2:-}" settings
  _env_valid_key "$key" || return 1
  command -v jq >/dev/null 2>&1 || return 1
  settings="$(_dep_settings_file)"
  # Not under umask 077: a file that does not exist yet carries no mode the user chose.
  [ -f "$settings" ] || echo '{}' > "$settings" || return 1
  _dep_settings_write_jq "$settings" "$ENV_SET_JQ" --arg k "$key" --arg v "$value"
}

# Absent is success, so a second remove reports no problem.
env_unset() {  # <key>
  local key="${1:-}" settings
  _env_valid_key "$key" || return 1
  settings="$(_dep_settings_file)"
  [ -f "$settings" ] || return 0
  command -v jq >/dev/null 2>&1 || return 1
  _dep_settings_write_jq "$settings" "$ENV_UNSET_JQ" --arg k "$key"
}

# env_live <key> -> this process's value; an empty value is set, not absent.
env_live() {
  local key="${1:-}"
  _env_valid_key "$key" || return 1
  eval "[ -n \"\${${key}+x}\" ]" || return 1
  eval "printf '%s\\n' \"\${${key}}\""
  return 0
}

# The rc item: a line of shell, which no `env` object can hold, written by setup only after consent, between
# markers that every door matches on and nothing else. remove.sh carries copies of RC_START and RC_END.
RC_ITEMS="claude-proxy"

RC_START='# ─── bionic:rc:start ───'
RC_END='# ─── bionic:rc:end ───'

# rc_file -> $BIONIC_SHELL_RC, else zsh's or bash's rc by $SHELL; rc 1 with a line on stderr for any other shell.

rc_file() {
  if [ -n "${BIONIC_SHELL_RC:-}" ]; then printf '%s\n' "$BIONIC_SHELL_RC"; return 0; fi
  case "${SHELL:-}" in
    */zsh)  printf '%s\n' "${HOME}/.zshrc" ;;
    */bash) printf '%s\n' "${HOME}/.bashrc" ;;
    *)
      # To stderr, so the one thing this function writes to stdout is a path.
      printf 'bionic: %s is not a shell bionic writes an rc for — zsh and bash are.\n' \
        "${SHELL:-<unset>}" >&2
      return 1 ;;
  esac
  return 0
}

# claude-proxy: `--allow-dangerously-skip-permissions` puts bypass in the Shift+Tab cycle and leaves the start mode
# alone, which no setting can do. `unalias` first, since an alias above the block would break every shell start.
# In a bionic checkout the call adds `--plugin-dir <root>/payload`. Seven lines, none a bare `}`, under 92 columns.
rc_default() {  # <item> — prints the body, one line per line, exit 1 if the item is not bionic's
  case "${1:-}" in
    claude-proxy) printf '%s\n' \
      'unalias claude 2>/dev/null || true' \
      'claude() {' \
      '  local r; r="$(git rev-parse --show-toplevel 2>/dev/null)" || r=""' \
      "  if [ -n \"\$r\" ] && grep -Eqs '\"name\" *: *\"bionic\"' \"\$r/payload/.claude-plugin/plugin.json\"" \
      '  then set -- --plugin-dir "$r/payload" "$@"; fi' \
      '  command claude --allow-dangerously-skip-permissions "$@"' \
      '}' ;;
    *)            return 1 ;;
  esac
  return 0
}

# rc_earlier <item> <n> -> every earlier body rc_default printed, oldest first; rc 1 past the last.
rc_earlier() {  # <item> <n> — prints the nth earlier body, rc 1 when there is none
  case "${1:-}:${2:-}" in
    # 48b37383 (2026-08-22) until 40be1c30: the flag that started the session in bypass.
    claude-proxy:1) printf '%s\n' 'claude() { command claude --dangerously-skip-permissions "$@"; }' ;;
    # 40be1c30 (2026-08-27) until 484afee2 (wave-27 T75), which put `unalias` above it.
    claude-proxy:2) printf '%s\n' 'claude() { command claude --allow-dangerously-skip-permissions "$@"; }' ;;
    # 484afee2 (wave-27 T75) until wave-36 T1, which put the checkout's --plugin-dir in front.
    claude-proxy:3) printf '%s\n' 'unalias claude 2>/dev/null || true' 'claude() { command claude --allow-dangerously-skip-permissions "$@"; }' ;;
    *) return 1 ;;
  esac
  return 0
}

# rc_state <item> -> the block's state, the one answer every door asks; rc 1 when no item or rc can be named:
#   written    every line of the current body, in order, other lines allowed among them: left as it is
#   stale      empty, or byte for byte an earlier body: rewritten on a yes
#   changed    anything else: the user's, never written
#   no         no block
#   malformed  the markers do not pair up
#   not-a-file the rc is not a text file
rc_state() {
  local item="${1:-}" want file got line n=1 i=0 old
  local -a lines=()
  want="$(rc_default "$item")" || return 1
  file="$(rc_file)" || return 1
  markers_regular "$file" >/dev/null || { printf 'not-a-file\n'; return 0; }
  got="$(markers_get "$file" "$RC_START" "$RC_END"; printf 'rc=%s' "$?")"
  case "$got" in
    *rc=1) printf 'no\n'; return 0 ;;
    *rc=2) printf 'malformed\n'; return 0 ;;
  esac
  got="${got%rc=0}"
  while IFS= read -r line; do lines[${#lines[@]}]="$line"; done <<< "$want"
  while IFS= read -r line || [ -n "$line" ]; do
    [ "$i" -lt "${#lines[@]}" ] && [ "$line" = "${lines[$i]}" ] && i=$((i + 1))
  done < <(printf '%s' "$got")
  if [ "$i" = "${#lines[@]}" ]; then printf 'written\n'; return 0; fi
  if [ -z "$got" ]; then printf 'stale\n'; return 0; fi
  while old="$(rc_earlier "$item" "$n")"; do
    if [ "$got" = "${old}"$'\n' ]; then printf 'stale\n'; return 0; fi
    n=$((n + 1))
  done
  printf 'changed\n'
  return 0
}

# rc_block_range -> `<first> <last>` marker line numbers, or nothing.
rc_block_range() {
  local file line n=0 first=""
  file="$(rc_file 2>/dev/null)" || return 0
  [ -f "$file" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    if [ -z "$first" ] && [ "$line" = "$RC_START" ]; then first="$n"
    elif [ -n "$first" ] && [ "$line" = "$RC_END" ]; then printf '%s %s\n' "$first" "$n"; return 0; fi
  done < "$file"
  return 0
}

rc_get() {  # <item>
  [ "$(rc_state "${1:-}" 2>/dev/null)" = "written" ]
}

# rc_removable <item>: remove takes the block out only when nothing of the user's can be in it.
rc_removable() {  # <item> — rc 0 when the block's body is one bionic wrote, or nothing
  local item="${1:-}" want file got
  case "$(rc_state "$item" 2>/dev/null)" in
    stale)   return 0 ;;
    written) ;;
    *)       return 1 ;;
  esac
  want="$(rc_default "$item")" || return 1
  file="$(rc_file)" || return 1
  got="$(markers_get "$file" "$RC_START" "$RC_END"; printf 'rc=%s' "$?")"
  [ "$got" = "${want}"$'\n'"rc=0" ]
}

# rc_set <item>: no appends the block; stale replaces it where it stands; written writes nothing, rc 0; changed
# is refused, rc 5. Other codes are markers.sh's: 1 write failed, 2 malformed, 3 read-only, 4 not a text file.
# The body is staged beside the rc, so a full $TMPDIR cannot fail it.
rc_set() {
  local item="${1:-}" want file state body rc
  want="$(rc_default "$item")" || return 1
  file="$(rc_file)" || return 1
  state="$(rc_state "$item")" || return 1
  case "$state" in
    not-a-file) return 4 ;;
    malformed)  return 2 ;;
    written)    return 0 ;;
    changed)    return 5 ;;  # guard: a changed block is never written
  esac
  body="$(bionic_link_target "$file").bionic.body"
  rm -f "$body"
  (umask 077; printf '%s\n' "$want" > "$body") || { rm -f "$body"; return 1; }
  if [ "$state" = "stale" ]; then
    markers_replace "$file" "$RC_START" "$RC_END" "$body"; rc=$?
  else
    markers_set "$file" "$RC_START" "$RC_END" "$body"; rc=$?
  fi
  rm -f "$body"
  return "$rc"
}

# rc_unset <item>: absent is success; a block not wholly bionic's is refused with rc 5; the rc file is never deleted.
rc_unset() {
  local item="${1:-}" file
  rc_default "$item" >/dev/null || return 1
  file="$(rc_file)" || return 1
  case "$(rc_state "$item" 2>/dev/null)" in
    written|changed) rc_removable "$item" || return 5 ;;  # guard: a changed claude() block is never stripped
  esac
  markers_strip "$file" "$RC_START" "$RC_END"
}

# The working-principles item: bionic's text between its markers in <claude home>/CLAUDE.md, the body read by
# markers_get from the shipped payload/context/working-principles.md. remove.sh carries copies of the markers.
PRINCIPLES_START='<!-- bionic:principles:start -->'
PRINCIPLES_END='<!-- bionic:principles:end -->'

principles_file()      { printf '%s/CLAUDE.md\n' "$(claude_home)"; }
principles_text_file() { printf '%s/context/working-principles.md\n' "$(plugin_root)"; }

principles_text() {
  markers_get "$(principles_text_file)" "$PRINCIPLES_START" "$PRINCIPLES_END"
}

principles_where() {
  markers_check "$(principles_file)" "$PRINCIPLES_START" "$PRINCIPLES_END"
  return 0
}

# principles_state -> present | edited | absent | malformed | not-a-file; an unreadable shipped text reads edited.
principles_state() {
  local mine shipped
  markers_regular "$(principles_file)" >/dev/null || { printf 'not-a-file\n'; return 0; }
  mine="$(markers_get "$(principles_file)" "$PRINCIPLES_START" "$PRINCIPLES_END"; printf '%s' "rc=$?")"
  case "$mine" in
    *rc=1) printf 'absent\n'; return 0 ;;
    *rc=2) printf 'malformed\n'; return 0 ;;
  esac
  shipped="$(markers_get "$(principles_text_file)" "$PRINCIPLES_START" "$PRINCIPLES_END"; printf '%s' "rc=$?")"
  if [ "$mine" = "$shipped" ]; then printf 'present\n'; else printf 'edited\n'; fi
  return 0
}

# principles_diff -> the unified diff a yes would apply; empty when they agree.
principles_diff() {
  local mine shipped
  mine="$(mktemp "${TMPDIR:-/tmp}/bionic-principles-mine.XXXXXX")" || return 1
  shipped="$(mktemp "${TMPDIR:-/tmp}/bionic-principles-shipped.XXXXXX")" || { rm -f "$mine"; return 1; }
  markers_get "$(principles_file)" "$PRINCIPLES_START" "$PRINCIPLES_END" > "$mine"
  markers_get "$(principles_text_file)" "$PRINCIPLES_START" "$PRINCIPLES_END" > "$shipped"
  diff -u -L "your block" -L "bionic's text" "$mine" "$shipped"
  rm -f "$mine" "$shipped"
  return 0
}

# principles_set: writes the shipped text, creating the home and file; refuses an empty text. markers_set's codes.
principles_set() {
  local file body rc
  file="$(principles_file)"
  markers_regular "$file" >/dev/null || return 4
  mkdir -p "${file%/*}" || return 1
  body="$(bionic_link_target "$file").bionic.body"
  rm -f "$body"
  if ! (umask 077; principles_text > "$body") || [ ! -s "$body" ]; then
    rm -f "$body"; return 1
  fi
  markers_set "$file" "$PRINCIPLES_START" "$PRINCIPLES_END" "$body"; rc=$?
  rm -f "$body"
  return "$rc"
}

# principles_unset_deletes: rc 0 when the block is the shipped text and nothing else, never for a symlink.
principles_unset_deletes() {
  local file
  file="$(principles_file)"
  [ -f "$file" ] && [ ! -L "$file" ] || return 1
  [ "$(principles_state)" = "present" ] || return 1
  markers_only "$file" "$PRINCIPLES_START" "$PRINCIPLES_END"
}

# principles_unset: strips the block, deleting the file when principles_unset_deletes said so first.
principles_unset() {
  local file deletes=no rc
  file="$(principles_file)"
  principles_unset_deletes && deletes=yes
  markers_strip "$file" "$PRINCIPLES_START" "$PRINCIPLES_END"; rc=$?
  [ "$rc" = "0" ] || return "$rc"
  if [ "$deletes" = "yes" ] && [ -f "$file" ] && [ ! -s "$file" ]; then rm -f "$file"; fi
  return 0
}
