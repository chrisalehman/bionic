#!/bin/bash
# detect.sh — machine facts, read-only. One function per fact class, and every door (doctor,
# setup, a route's offer, remove) reads the same function: no fact has a second owner.
#
# Each prints one parseable line and exits 0. "Could not tell" is the value `unknown`, never an
# error, so callers parse fields and never branch on the exit code:
#
#   plugin: version=<v> hooks=<ok|degraded|absent>
#   agents: state=<stock|modified|unknown> total=<n|unknown> modified=<n|unknown> names=<a.md,b.md|-> cause=<text|->
#   dep:<name> lane=<3a|3b> present=<yes|no|unknown> version=<v|unknown> constraint=<c> verdict=<ok|violation|unknown>
#   env:todo-tools present=<yes|no>
#   env:rc-claude-proxy present=<yes|no|stale|changed|malformed|not-a-file>
#   env:zshrc-legacy present=<yes|no|malformed|not-a-file>
#   env:legacy-channel-hooks count=<n|unknown>
#   env:legacy-hook-files count=<n|unknown> path=<dir> names=<a.sh,b.sh|-> [cause=<text>]
#   env:auto-memory override=<file|none|unknown> dir=<path|none> files=<n>
#   env:share state=<file|default> path=<file>
#   state:half-uninstalled=<yes|no>
#   load-state=<loaded|failed|absent|unknown> error=<CLI error text|-> [cause=<text>]
#   dup=<bare-name> ids=<a@x>,<b@y> fix=<consolidation command>
#   plugin:latest state=<current|lag|unknown> installed=<v|-> latest=<v|-> cause=<text|->
#
# Nothing here writes, creates, moves or removes anything; /bionic:doctor is built on it.
#
# Roots are read at call time, so one sourced copy can be pointed at several roots in turn:
#
#   BIONIC_PLUGIN_ROOT     the payload tree            ${CLAUDE_PLUGIN_ROOT} or this file's ../..
#   BIONIC_CLAUDE_HOME     the CLI's config dir        ${CLAUDE_CONFIG_DIR:-~/.claude}
#   BIONIC_SETTINGS_FILE   user settings.json          <claude-home>/settings.json
#   BIONIC_SHELL_RC        the shell rc bionic edits   ~/.zshrc or ~/.bashrc, per $SHELL
#   BIONIC_PLUGIN_LIST_CMD the CLI's own listing       `claude plugin list`
#
# These move only the CLI's config dir: the global tool probes still read the real machine.
#
# Sourced, never executed:  . "${CLAUDE_PLUGIN_ROOT}/scripts/lib/detect.sh"

# No dirname or basename: the library must source on a box missing coreutils.
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
# time.sh is a soft source: a copy read away from its directory still loads.
bionic_need time.sh _time_epoch || :
bionic_need deps.sh check_dep
bionic_need env.sh rc_get
bionic_need shell.sh shell_rc_file
bionic_need roots.sh plugin_root

_detect_shell_rc() {
  shell_rc_file
}

# degraded: hooks.json names a script that is not on disk.
detect_plugin_integrity() {
  local root version="unknown" hooks_json hooks_state cmd script tok
  local -a toks
  root="$(plugin_root)"
  hooks_json="${root}/hooks/hooks.json"

  if [ -f "${root}/.claude-plugin/plugin.json" ]; then
    if command -v jq >/dev/null 2>&1; then
      version="$(jq -r '.version // "unknown"' "${root}/.claude-plugin/plugin.json" 2>/dev/null)"
    else
      version="$(grep -oE '"version"[[:space:]]*:[[:space:]]*"[^"]+"' "${root}/.claude-plugin/plugin.json" 2>/dev/null \
                 | head -1 | grep -oE '"[^"]+"$' | tr -d '"')"
    fi
    [ -n "$version" ] || version="unknown"
  fi

  if [ ! -f "$hooks_json" ]; then
    hooks_state="absent"
  else
    hooks_state="ok"
    # Every token of each command, not only the first: an argument can name a second script.
    while IFS= read -r cmd; do
      [ -n "$cmd" ] || continue
      read -r -a toks <<<"$cmd"
      for tok in "${toks[@]}"; do
        script="${tok//\$\{CLAUDE_PLUGIN_ROOT\}/$root}"
        script="${script//\$CLAUDE_PLUGIN_ROOT/$root}"
        case "$script" in /*) ;; *) continue ;; esac
        [ -f "$script" ] || { hooks_state="degraded"; break 2; }
      done
    done < <(grep -oE '"command"[[:space:]]*:[[:space:]]*"[^"]+"' "$hooks_json" 2>/dev/null \
             | sed -e 's/.*:[[:space:]]*"//' -e 's/"$//')
  fi

  echo "plugin: version=${version} hooks=${hooks_state}"
  return 0
}

# detect_plugin_integrity's walk, so the count agrees with its verdict; distinct paths, not mentions.
detect_hook_wiring() {  # -> "hooks: total=<n> resolving=<n>"
  local root hooks_json cmd script tok seen="" total=0 resolving=0
  local -a toks
  root="$(plugin_root)"
  hooks_json="${root}/hooks/hooks.json"
  [ -f "$hooks_json" ] || { echo "hooks: total=0 resolving=0"; return 0; }
  while IFS= read -r cmd; do
    [ -n "$cmd" ] || continue
    read -r -a toks <<<"$cmd"
    for tok in "${toks[@]}"; do
      script="${tok//\$\{CLAUDE_PLUGIN_ROOT\}/$root}"
      script="${script//\$CLAUDE_PLUGIN_ROOT/$root}"
      case "$script" in /*) ;; *) continue ;; esac
      case "$seen" in *"|${script}|"*) continue ;; esac
      seen="${seen}|${script}|"
      total=$((total + 1))
      [ -f "$script" ] && resolving=$((resolving + 1))
    done
  done < <(grep -oE '"command"[[:space:]]*:[[:space:]]*"[^"]+"' "$hooks_json" 2>/dev/null \
           | sed -e 's/.*:[[:space:]]*"//' -e 's/"$//')
  echo "hooks: total=${total} resolving=${resolving}"
  return 0
}

_detect_sha256() {  # <file> -> hex digest on stdout; nonzero if no tool can answer
  local out
  if command -v shasum >/dev/null 2>&1; then
    out="$(shasum -a 256 "$1" 2>/dev/null)" || return 1
  elif command -v sha256sum >/dev/null 2>&1; then
    out="$(sha256sum "$1" 2>/dev/null)" || return 1
  else
    return 1
  fi
  [ -n "$out" ] || return 1
  echo "${out%% *}"
}

# The role files against integrity/rendered.sha256. Reports, never repairs. No manifest or no
# sha256 tool is `unknown` with its cause, never `stock`.
detect_agent_integrity() {
  local root manifest line want rel got total=0 modified=0 names=""
  root="$(plugin_root)"
  manifest="${root}/integrity/rendered.sha256"

  if [ ! -f "$manifest" ]; then
    echo "agents: state=unknown total=unknown modified=unknown names=- cause=this payload ships no checksum manifest at integrity/rendered.sha256"
    return 0
  fi
  if ! command -v shasum >/dev/null 2>&1 && ! command -v sha256sum >/dev/null 2>&1; then
    echo "agents: state=unknown total=unknown modified=unknown names=- cause=neither shasum nor sha256sum is on PATH, so the agent files cannot be digested"
    return 0
  fi

  # A row whose file is gone counts as modified.
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in ''|'#'*) continue ;; esac
    want="${line%% *}"
    rel="${line#* }"; rel="${rel# }"
    [ -n "$want" ] && [ -n "$rel" ] || continue
    total=$((total + 1))
    got="$(_detect_sha256 "${root}/${rel}")" || got=""
    if [ "$got" != "$want" ]; then
      modified=$((modified + 1))
      names="${names:+${names},}${rel##*/}"
    fi
  done < "$manifest"

  if [ "$total" = 0 ]; then
    echo "agents: state=unknown total=0 modified=unknown names=- cause=the checksum manifest lists no files"
  elif [ "$modified" = 0 ]; then
    echo "agents: state=stock total=${total} modified=0 names=- cause=-"
  else
    echo "agents: state=modified total=${total} modified=${modified} names=${names} cause=-"
  fi
  return 0
}

detect_dep() {  # <name>
  local name="${1:-}" lane constraint raw present version verdict
  lane="$(dep_field "$name" lane)" || return 1
  constraint="$(dep_field "$name" constraint)"
  raw="$(check_dep "$name")" || return 1
  present="${raw#present=}"; present="${present%%|*}"
  version="${raw#*version=}"; version="${version%%|*}"
  verdict="${raw##*verdict=}"
  echo "dep:${name} lane=${lane} present=${present} version=${version} constraint=${constraint} verdict=${verdict}"
  return 0
}

# The todo-tools export counts only between bionic's env markers; the same text elsewhere is the user's.
detect_env_todo_tools() {
  local rc present=no line
  rc="$(_detect_shell_rc)"
  if [ -f "$rc" ] && markers_regular "$rc" >/dev/null; then
    while IFS= read -r line; do
      bionic_todo_export_ours "$line" && present=yes
    done < <(markers_get "$rc" "$BIONIC_ENV_START" "$BIONIC_ENV_END" 2>/dev/null)
  fi
  echo "env:todo-tools present=${present}"
  return 0
}

# The claude() proxy setup writes between its markers. env.sh `rc_state` owns the predicate and
# this prints its answer:
#   yes         bionic's current body is in force, alone or among the user's own lines
#   stale       the markers hold nothing, or an earlier body bionic wrote: setup rewrites it
#   changed     the user changed the block: setup never rewrites it
#   no          no markers at all
#   malformed   the markers do not pair up (markers.sh `markers_check`): setup refuses the file
#   not-a-file  the rc path is a directory or a dangling link (markers.sh `markers_regular`)
# A claude() the user wrote outside the markers is none of these.
detect_rc_claude_proxy() {
  local present
  # A shell bionic writes no rc for has no file that could hold the block: `no`.
  present="$(rc_state claude-proxy 2>/dev/null)" || present=no
  case "$present" in written) present=yes ;; "") present=no ;; esac
  echo "env:rc-claude-proxy present=${present}"
  return 0
}

# The working principles block in the user's CLAUDE.md, as env.sh `principles_state` reads it:
# present (the shipped text), edited, absent, or malformed (the markers do not pair up).
detect_working_principles() {
  echo "env:working-principles state=$(principles_state)"
  return 0
}

# The machine's share file, spelled as lib/gate.sh `gate_share` spells it (CLAUDE_CONFIG_DIR, not
# claude_home), so it names the file the gate reads.
#   file     its first word is a whole number from 1 to 100
#   default  anything else, judged by value as gate_share judges it: the gate's 92 stands
detect_share_file() {
  printf '%s/bionic/share\n' "${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
}

detect_share() {
  local f v=''
  f="$(detect_share_file)"
  { read -r v < "$f"; } 2>/dev/null
  v="${v%%[[:space:]]*}"
  case "$v" in ''|*[!0-9]*|????*) v=0 ;; esac
  v=$((10#$v))
  if [ "$v" -ge 1 ] && [ "$v" -le 100 ]; then
    echo "env:share state=file path=${f}"
  else
    echo "env:share state=default path=${f}"
  fi
  return 0
}

# The retired alias block's markers, matched verbatim; remove.sh's RM_ALIAS_* is a pinned copy.
BIONIC_ALIAS_START='# ─── bionic:start ───'
BIONIC_ALIAS_END='# ─── bionic:end ───'

# The retired alias block, read by markers.sh as whole lines: yes, no (a quoted marker is no
# marker), malformed (the markers do not pair up) or not-a-file.
detect_zshrc_legacy_block() {
  local rc present=no
  rc="$(_detect_shell_rc)"
  if [ -n "$rc" ] && ! markers_regular "$rc" >/dev/null; then
    present=not-a-file
  elif [ -n "$rc" ] && ! markers_check "$rc" "$BIONIC_ALIAS_START" "$BIONIC_ALIAS_END" >/dev/null; then
    present=malformed
  elif [ -n "$rc" ] && markers_get "$rc" "$BIONIC_ALIAS_START" "$BIONIC_ALIAS_END" >/dev/null; then
    present=yes
  fi
  echo "env:zshrc-legacy present=${present}"
  return 0
}

# A bare line is bionic's only when the whole line, blanks at either end and one trailing CR
# aside, is a spelling bionic wrote. Each list decides under LC_ALL=C: bash's trims are quadratic
# in a line's length under UTF-8. remove.sh carries these functions and the number words, pinned
# line for line by tests/rc-item-1.test.sh and tests/principles-item.test.sh.
bionic_rc_line_bare() {  # <line> — sets BIONIC_RC_BARE: blanks at either end and one trailing CR dropped
  local LC_ALL=C l="$1"
  l="${l#"${l%%[![:blank:]]*}"}"
  l="${l%"${l##*[![:blank:]]}"}"
  l="${l%$'\r'}"
  l="${l%"${l##*[![:blank:]]}"}"
  BIONIC_RC_BARE="$l"
}

bionic_legacy_alias_ours() {  # <line> — rc 0 when bionic wrote it
  case "$1" in *"--dangerously-skip-permissions'"*) ;; *) return 1 ;; esac
  local LC_ALL=C l p hi=$'\200'-$'\377'
  bionic_rc_line_bare "$1"; l="$BIONIC_RC_BARE"
  case "$l" in
    # claude-bootstrap.sh 6e953055 (2026-03-22), bare, `printf '\n%s\n' "$ALIAS_LINE"`,
    # until e012f966 (2026-03-28) wrote the same line inside the markers.
    "alias claude='claude --dangerously-skip-permissions'") return 0 ;;
    # claude-bootstrap.sh e178aecc (2026-03-14) until 6e953055, the same append with
    # `CLAUDE_BIN="$(command -v claude)"` as <P>: that machine's path to claude, or
    # empty where none was on PATH. One template (A-orch-93, amended by A-orch-117):
    # P empty, or absolute with `claude` as its last component, every character a
    # letter, a digit or one of `/ . _ - + @ % , : = ~`. A byte above 0x7f counts as
    # a letter (no shell metacharacter is one); a pipe, `&`, `<`, `>`, a parenthesis,
    # white space, a quote, `$`, a backquote or `;` is not a path bionic wrote.
    "alias claude='"*" --dangerously-skip-permissions'")
      p="${l#"alias claude='"}"; p="${p%" --dangerously-skip-permissions'"}"
      [ -z "$p" ] && return 0
      case "$p" in /claude|/*/claude) ;; *) return 1 ;; esac
      case "$p" in *[!A-Za-z0-9/._+@%,:=~${hi}-]*) return 1 ;; esac
      return 0 ;;
  esac
  return 1
}

# Any line that mentions the retired alias, bionic's or not: named by number and left.
BIONIC_LEGACY_ALIAS_PATTERN='alias claude=.*dangerously-skip-permissions'

# The env markers bionic wrote the todo-tools export between. It never wrote the line bare, so
# the same text outside them is the user's. remove.sh carries the markers (RM_ENV_*), pinned.
BIONIC_ENV_START='# ─── bionic:env:start ───'
BIONIC_ENV_END='# ─── bionic:env:end ───'

# The one body bionic wrote after each retired start marker; any other body is the user's
# (markers.sh `markers_block_alone`).
bionic_block_body() {  # <start marker> — the body bionic wrote after it, empty for any other
  case "$1" in
    "$BIONIC_ALIAS_START") printf '%s\n' "alias claude='claude --dangerously-skip-permissions'" ;;
    "$BIONIC_ENV_START")   printf '%s\n' "export CLAUDE_CODE_ENABLE_TODO_TOOLS=1" ;;
  esac
}

bionic_todo_export_ours() {  # <line> — rc 0 when it is the text bionic wrote
  case "$1" in *CLAUDE_CODE_ENABLE_TODO_TOOLS*) ;; *) return 1 ;; esac
  local LC_ALL=C
  bionic_rc_line_bare "$1"
  [ "$BIONIC_RC_BARE" = "export CLAUDE_CODE_ENABLE_TODO_TOOLS=1" ]
}

# Any line that mentions the export, bionic's or not: named by number and left.
BIONIC_TODO_EXPORT_PATTERN='export[[:space:]]+CLAUDE_CODE_ENABLE_TODO_TOOLS'

# `ours=<n>,<n> bound=<n>,<n> why=<…> theirs=<n>` for <file>: line numbers, never a line's text
# (an rc line can hold a secret). bound is bionic's line whose removal would change the user's
# code; why is how markers.sh `bionic_rc_lines` decided. A missing file answers all empty.
bionic_legacy_alias_lines() {  # <file>
  bionic_rc_lines "$1" bionic_legacy_alias_ours "$BIONIC_LEGACY_ALIAS_PATTERN" "$BIONIC_ALIAS_START" "$BIONIC_ALIAS_END"
}

# A file with no env markers: `cand=<n>,<n>` the lines of bionic's text, outside the
# markers and so the user's, and `theirs=<n>,<n>` the other lines that mention it.
bionic_todo_export_lines() {  # <file>
  bionic_rc_candidates "$1" bionic_todo_export_ours "$BIONIC_TODO_EXPORT_PATTERN"
}

# Why bionic's own line stays, in the words every door prints after the line number.
bionic_rc_left_reason() {  # <why> <rc>
  case "$1" in
    ok)       printf "where removing it would change your own code\n" ;;
    no-shell) printf "left: %s, the shell that reads that file, is not installed, so bionic cannot check\n" "$(bionic_rc_shell "$2")" ;;
    no-parse) printf "left: the file does not parse as it is (%s -n), so bionic cannot check\n" "$(bionic_rc_shell "$2")" ;;
    hand)     printf "outside bionic's markers, and bionic takes out only what stands between them\n" ;;
    changed)  printf "changed since bionic wrote it\n" ;;
    *)        printf "left: bionic could not stage a copy to check\n" ;;
  esac
}

# `3` → `line 3`; `3,7` → `lines 3, 7`.
bionic_line_numbers_words() {  # <n>,<n>…
  case "$1" in
    *,*) printf 'lines %s\n' "${1//,/, }" ;;
    *)   printf 'line %s\n' "$1" ;;
  esac
}

# Hooks the user's settings.json registers from .claude/hooks/, the settings channel: a path match
# only, no claim they are redundant. remove.sh carries an unpinned copy of both names below.
DETECT_LEGACY_HOOK_SUBSTR='.claude/hooks/'

DETECT_LEGACY_HOOK_COUNT_JQ='
  [ (.hooks // {}) | to_entries[] | .value[]? | .hooks[]?
    | .command? // empty
    | select(contains("'"${DETECT_LEGACY_HOOK_SUBSTR}"'")) ] | length
'

detect_legacy_channel_hooks() {
  local settings count
  settings="${BIONIC_SETTINGS_FILE:-${BIONIC_CLAUDE_HOME:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}}/settings.json}"
  if ! command -v jq >/dev/null 2>&1; then
    echo "env:legacy-channel-hooks count=unknown"
    return 0
  fi
  if [ ! -f "$settings" ]; then
    echo "env:legacy-channel-hooks count=0"
    return 0
  fi
  count="$(jq "$DETECT_LEGACY_HOOK_COUNT_JQ" "$settings" 2>/dev/null)"
  case "$count" in
    ''|*[!0-9]*) count=unknown ;;
  esac
  echo "env:legacy-channel-hooks count=${count}"
  return 0
}

# The retired installer's canonical-sdlc copy in the CLI's skills directory. One name, never a
# wildcard, since the caller offers to delete it; present needs the directory and its SKILL.md.
DETECT_LEGACY_SKILL_NAME='canonical-sdlc'

detect_legacy_skill_copy() {
  local dir present=no
  dir="${BIONIC_CLAUDE_HOME:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}}/skills/${DETECT_LEGACY_SKILL_NAME}"
  if [ -d "$dir" ] && [ -f "${dir}/SKILL.md" ]; then
    present=yes
  fi
  echo "env:legacy-skill-copy present=${present} path=${dir}"
  return 0
}

# The CLI's directory name for a project: the physical path with every character outside
# [a-zA-Z0-9] turned to `-`, the one encoder. Not one-to-one: compare by equality, never as a
# prefix. A path that cannot be entered is named as written.
project_slug() {  # <path> -> the directory name on stdout; exit 1 for no path
  local p="${1:-}" phys
  [ -n "$p" ] || return 1
  phys="$(cd "$p" 2>/dev/null && pwd -P)" || phys=""
  [ -n "$phys" ] || phys="$p"
  printf '%s' "$phys" | sed 's/[^a-zA-Z0-9]/-/g'
}

DETECT_AUTO_MEMORY_KEY='CLAUDE_CODE_DISABLE_AUTO_MEMORY'

# What CLAUDE_CODE_DISABLE_AUTO_MEMORY=1 in the user settings cannot prevent, for one project:
#   override  the first of .claude/settings.local.json and .claude/settings.json that sets the
#             name decides; a value outside the CLI's truthy set turns auto memory back on.
#             Named relative to the root.
#   dir       <claude-home>/projects/<slug>/memory/, files written before the switch was set;
#             an empty directory is named and counts 0.
# `unknown` when a settings file is there and jq is missing or it does not parse. The root is
# BIONIC_ROOT, else the working directory.
detect_auto_memory() {
  local home root slug rel f v override=none dir=none n=0 m val
  home="${BIONIC_CLAUDE_HOME:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}}"
  root="${BIONIC_ROOT:-$PWD}"

  for rel in .claude/settings.local.json .claude/settings.json; do
    f="${root}/${rel}"
    [ -f "$f" ] || continue
    if ! command -v jq >/dev/null 2>&1; then override=unknown; break; fi
    # `set:<value>` or `unset`: the prefix keeps a value that happens to read
    # "unset" from passing for an absent key.
    v="$(jq -r --arg k "$DETECT_AUTO_MEMORY_KEY" \
      '.env | if type == "object" and has($k) then "set:" + (.[$k] | tostring) else "unset" end' \
      "$f" 2>/dev/null)" || { override=unknown; break; }
    # The CLI lowercases and trims the value; "1", "true", "yes" and "on" disable auto memory and
    # anything else leaves it on, so only that set is no override.
    case "$v" in
      set:*) val="$(printf '%s' "${v#set:}" | tr '[:upper:]' '[:lower:]' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')" ;;
    esac
    case "$v" in
      unset) continue ;;
      set:*)
        case "$val" in
          1|true|yes|on) ;;
          *) override="$rel" ;;
        esac ;;
      *)     override=unknown ;;
    esac
    break
  done

  slug="$(project_slug "$root")"
  if [ -d "${home}/projects/${slug}/memory" ]; then
    dir="${home}/projects/${slug}/memory"
    for m in "$dir"/*; do
      [ -f "$m" ] && n=$((n + 1))
    done
  fi
  echo "env:auto-memory override=${override} dir=${dir} files=${n}"
  return 0
}

# The retired installer's copies of hooks/*.sh in the CLI's own hooks directory. Payload-side
# names only: another .sh there is the user's own hook. A payload with no hooks/ is `unknown`.
detect_legacy_hook_files() {
  local root dir f name count=0 names="" payload_total=0

  root="$(plugin_root)"
  dir="${BIONIC_CLAUDE_HOME:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}}/hooks"

  for f in "${root}/hooks/"*.sh; do
    [ -f "$f" ] || continue
    payload_total=$((payload_total + 1))
  done
  if [ "$payload_total" = 0 ]; then
    echo "env:legacy-hook-files count=unknown path=${dir} names=- cause=this payload ships no hooks/ directory to match names against"
    return 0
  fi

  if [ -d "$dir" ]; then
    for f in "${root}/hooks/"*.sh; do
      [ -f "$f" ] || continue
      name="${f##*/}"
      if [ -f "${dir}/${name}" ]; then
        count=$((count + 1))
        names="${names}${names:+,}${name}"
      fi
    done
  fi

  echo "env:legacy-hook-files count=${count} path=${dir} names=${names:--}"
  return 0
}

# A statusLine command starting with npx resolves the version over the network on every render.
# Read only: re-running setup is what rewrites it.
detect_statusline_npx_command() {
  local settings cmd present=no
  settings="$(_dep_settings_file)"
  if [ -f "$settings" ] && _dep_have jq; then
    cmd="$(jq -r '.statusLine.command // ""' "$settings" 2>/dev/null)"
    case "$cmd" in npx\ *) present=yes ;; esac
  fi
  echo "env:statusline-npx-command present=${present}"
  return 0
}

# Installed copies of the payload's role files in the CLI's agents directory, which no update
# reaches. No digest tool, or no agents/ in the payload, is `unknown`.
detect_installed_agent_copies() {
  local root dir f name total=0 drift=0 names="" payload_total=0 want got

  root="$(plugin_root)"
  dir="${BIONIC_CLAUDE_HOME:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}}/agents"

  for f in "${root}/agents/"*.md; do
    [ -f "$f" ] || continue
    payload_total=$((payload_total + 1))
  done
  if [ "$payload_total" = 0 ]; then
    echo "env:installed-agents state=unknown total=0 drift=0 names=- cause=this payload ships no agents/ directory to compare against"
    return 0
  fi
  if ! command -v shasum >/dev/null 2>&1 && ! command -v sha256sum >/dev/null 2>&1; then
    echo "env:installed-agents state=unknown total=0 drift=0 names=- cause=neither shasum nor sha256sum is on PATH, so the installed copies cannot be compared"
    return 0
  fi

  if [ ! -d "$dir" ]; then
    echo "env:installed-agents state=absent total=0 drift=0 names=- cause=-"
    return 0
  fi

  # Payload-side names only: another file there is the user's own agent.
  for f in "${root}/agents/"*.md; do
    [ -f "$f" ] || continue
    name="${f##*/}"
    [ -f "${dir}/${name}" ] || continue
    total=$((total + 1))
    want="$(_detect_sha256 "$f")"           || want=""
    got="$(_detect_sha256 "${dir}/${name}")" || got=""
    if [ -z "$want" ] || [ "$got" != "$want" ]; then
      drift=$((drift + 1))
      names="${names:+${names},}${name}"
    fi
  done

  if [ "$total" = 0 ]; then
    echo "env:installed-agents state=absent total=0 drift=0 names=- cause=-"
  else
    echo "env:installed-agents state=present total=${total} drift=${drift} names=${names:--} cause=-"
  fi
  return 0
}

# The plugin registry, named once so every reader reads the same file.
_detect_installed_plugins_file() {
  printf '%s' "${BIONIC_INSTALLED_PLUGINS_FILE:-${BIONIC_CLAUDE_HOME:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}}/plugins/installed_plugins.json}"
}

# The marketplace registry, keyed by marketplace name. An entry's source.source is "directory"
# for a local checkout, else a git kind.
_detect_known_marketplaces_file() {
  printf '%s' "${BIONIC_KNOWN_MARKETPLACES_FILE:-${BIONIC_CLAUDE_HOME:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}}/plugins/known_marketplaces.json}"
}

# The marketplace this install came from: the suffix of the installed_plugins.json key whose name
# half is bionic. `bionic`, the public marketplace's name, when the registry is missing,
# unparsable or holds no bionic entry.
DETECT_MARKETPLACE_NAME_JQ='.plugins // {} | keys[] | select(split("@")[0] == "bionic") | split("@")[1] // empty'

_detect_marketplace_name() {
  local reg name
  reg="$(_detect_installed_plugins_file)"
  [ -f "$reg" ] || { printf 'bionic\n'; return 0; }
  command -v jq >/dev/null 2>&1 || { printf 'bionic\n'; return 0; }
  name="$(jq -r "$DETECT_MARKETPLACE_NAME_JQ" "$reg" 2>/dev/null | head -1)"
  case "$name" in ''|null) printf 'bionic\n' ;; *) printf '%s\n' "$name" ;; esac
  return 0
}

# directory, git or unknown: how this install's marketplace was registered. No jq is unknown,
# since this feeds only an advisory hint.
detect_marketplace_feed_kind() {
  local mp name kind
  mp="$(_detect_known_marketplaces_file)"
  [ -f "$mp" ] || { printf 'unknown\n'; return 0; }
  command -v jq >/dev/null 2>&1 || { printf 'unknown\n'; return 0; }
  name="$(_detect_marketplace_name)"
  kind="$(jq -r --arg n "$name" '.[$n].source.source // empty' "$mp" 2>/dev/null)"
  case "$kind" in
    directory) printf 'directory\n' ;;
    ''|null)   printf 'unknown\n' ;;
    *)         printf 'git\n' ;;
  esac
  return 0
}

# The registered source of this install's marketplace: source.path for a directory feed,
# source.repo for a git feed. Empty stdout and exit 1 when unregistered or unreadable. No
# fallback parse, because the caller compares its own root against the answer.
detect_marketplace_source_path() {
  local mp name val
  mp="$(_detect_known_marketplaces_file)"
  [ -f "$mp" ] || return 1
  command -v jq >/dev/null 2>&1 || return 1
  name="$(_detect_marketplace_name)"
  val="$(jq -r --arg n "$name" '.[$n].source.path // .[$n].source.repo // empty' "$mp" 2>/dev/null)"
  case "$val" in
    ''|null) return 1 ;;
  esac
  printf '%s\n' "$val"
  return 0
}

# Two checkouts share a common git directory exactly when they are worktrees of one repository.
_detect_git_common_dir() {  # <dir> -> absolute path, or empty
  [ -d "${1:-}" ] && git_common_dir "$1"
  return 0
}

# rc 0 when the registered source is "github"; 1 otherwise, no jq and no file included.
_detect_marketplace_is_github() {
  local mp name kind
  mp="$(_detect_known_marketplaces_file)"
  [ -f "$mp" ] || return 1
  command -v jq >/dev/null 2>&1 || return 1
  name="$(_detect_marketplace_name)"
  kind="$(jq -r --arg n "$name" '.[$n].source.source // empty' "$mp" 2>/dev/null)"
  [ "$kind" = "github" ]
}

# The one rule for which checkout the registry names; doctor and /bionic:version both ask it.
# <compare-root> is the caller's own checkout root, realpath'd by the caller. One answer:
#   in place        given <project root>, a live session's load record names a checkout commit
#   unregistered    no registration names a source path
#   github feed     the source is GitHub, which names no checkout
#   this checkout   the registered path resolves to <compare-root>
#   OTHER checkout (worktree of this repo)
#                   a different directory sharing this repository's git-common-dir; no commit
#                   is compared
#   OTHER checkout  any other directory, or a path that does not exist
detect_checkout_verdict() {  # <realpath to compare against> [<project root>] -> one answer
  local compare_root="${1:-}" mp_path st mp_real gc_mp gc_cmp
  if [ -n "${2:-}" ] && detect_loaded_line "$2" >/dev/null; then
    printf 'in place\n'
    return 0
  fi
  mp_path="$(detect_marketplace_source_path)"; st=$?
  if [ "$st" -ne 0 ] || [ -z "$mp_path" ]; then
    printf 'unregistered\n'
    return 0
  fi
  if _detect_marketplace_is_github; then
    printf 'github feed\n'
    return 0
  fi
  if [ -d "$mp_path" ]; then
    mp_real="$(cd "$mp_path" 2>/dev/null && pwd -P)"
  else
    mp_real=""
  fi
  if [ -n "$mp_real" ] && [ -n "$compare_root" ] && [ "$mp_real" = "$compare_root" ]; then
    printf 'this checkout\n'
    return 0
  fi
  if [ -n "$mp_real" ] && [ -n "$compare_root" ]; then
    gc_mp="$(_detect_git_common_dir "$mp_real")"
    gc_cmp="$(_detect_git_common_dir "$compare_root")"
    if [ -n "$gc_mp" ] && [ -n "$gc_cmp" ] && [ "$gc_mp" = "$gc_cmp" ]; then
      printf 'OTHER checkout (worktree of this repo)\n'
      return 0
    fi
  fi
  printf 'OTHER checkout\n'
  return 0
}

# What a live session loaded, read before what the registry installed. hooks/session-start.sh
# writes .bionic/tmp/loaded-<sid>.state (root=, commit= for a checkout, started=, a sha256 per
# file); this is the one reader. Live is the CLI's word, through patrol_live_session_ids, loaded
# only when asked. The asking session's own record, or with no session id the newest live one.
# A link is never a record.
_detect_live_ids() {
  bionic_need patrol.sh patrol_live_session_ids || return 1
  patrol_live_session_ids 2>/dev/null
}

detect_loaded_record() {  # <project root> -> the record's path; rc 1 when no live session has one
  local dir="${1:-}/.bionic/tmp" sid="${CLAUDE_CODE_SESSION_ID:-}" live f s m best="" bestm=-1
  [ -n "${1:-}" ] && [ -d "$dir" ] || return 1
  live="$(_detect_live_ids)" || return 1
  [ -n "$live" ] || return 1
  live="
${live}
"
  if [ -n "$sid" ]; then
    case "$live" in *"
${sid}
"*) ;; *) return 1 ;; esac
    f="${dir}/loaded-${sid}.state"
    [ -f "$f" ] && [ ! -L "$f" ] || return 1
    printf '%s\n' "$f"
    return 0
  fi
  for f in "$dir"/loaded-*.state; do
    [ -f "$f" ] && [ ! -L "$f" ] || continue
    s="${f##*/loaded-}"; s="${s%.state}"
    case "$live" in *"
${s}
"*) ;; *) continue ;; esac
    m="$(file_mtime "$f")"
    case "$m" in ''|*[!0-9]*) continue ;; esac
    if [ "$m" -gt "$bestm" ]; then bestm="$m"; best="$f"; fi
  done
  [ -n "$best" ] || return 1
  printf '%s\n' "$best"
}

detect_loaded_field() {  # <record> <key> -> the key's value, empty when absent
  local line
  [ -f "${1:-}" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in "${2:-}="*) printf '%s\n' "${line#*=}"; return 0 ;; esac
  done < "$1"
  return 0
}

# The line version.sh and doctor print for a session running in place:
#   bionic <version> (in place) · <commit, 8> · <root>
# rc 1 and nothing printed unless a live session's record names a commit.
detect_loaded_line() {  # <project root>
  local rec root commit v
  rec="$(detect_loaded_record "${1:-}")" || return 1
  commit="$(detect_loaded_field "$rec" commit)"
  [ -n "$commit" ] || return 1
  root="$(detect_loaded_field "$rec" root)"
  v="$(BIONIC_PLUGIN_ROOT="$root" detect_plugin_integrity)"
  v="${v#plugin: version=}"; v="${v%% *}"
  printf 'bionic %s (in place) · %.8s · %s\n' "${v:-unknown}" "$commit" "$root"
}

# plugin:registered=yes, no or unknown. An absent registry is no: the CLI writes it when it
# installs anything. A present, unparseable one is unknown.
detect_plugin_registered() {
  local installed_json count
  installed_json="$(_detect_installed_plugins_file)"

  if [ ! -f "$installed_json" ]; then
    echo "plugin:registered=no"
    return 0
  fi

  # No jq: `"bionic@` is a whole-name match, since the marketplace suffix follows the name.
  if ! command -v jq >/dev/null 2>&1; then
    if grep -q '"bionic@' "$installed_json" 2>/dev/null; then
      echo "plugin:registered=yes"
    else
      echo "plugin:registered=no"
    fi
    return 0
  fi

  count="$(jq -r '[ (.plugins // {}) | keys[] | select(split("@")[0] == "bionic") ] | length' \
            "$installed_json" 2>/dev/null)"
  case "$count" in
    ''|*[!0-9]*) echo "plugin:registered=unknown" ;;
    0)           echo "plugin:registered=no" ;;
    *)           echo "plugin:registered=yes" ;;
  esac
  return 0
}

# One parse of the registry for any plugin name. Quiet: an absent plugin is an ordinary answer
# doctor renders often, and detect_plugin_root carries the refusal. Exit codes:
#
#   0  resolved; the absolute installPath is on stdout
#   2  no registry file at all
#   3  no entry for this name, or the registry could not be parsed
#   4  the entry is there and names a directory that does not exist
#
# DETECT_PLUGIN_ROOT_JQ is the same program with bionic bound, a literal because
# skills/canonical-sdlc/SKILL.md carries it verbatim for pasting. Nothing pins the two equal.
DETECT_PLUGIN_INSTALL_PATH_JQ='.plugins // {} | to_entries[] | select(.key | split("@")[0] == $n) | .value[0].installPath // empty'
DETECT_PLUGIN_ROOT_JQ='.plugins // {} | to_entries[] | select(.key | split("@")[0] == "bionic") | .value[0].installPath // empty'

# What the registry records for <name>, with no claim the directory exists: the refusal names it.
_detect_registry_install_path() {  # <plugin-name>
  local name="${1:-}" reg path

  [ -n "$name" ] || return 3

  reg="$(_detect_installed_plugins_file)"
  [ -f "$reg" ] || return 2

  if command -v jq >/dev/null 2>&1; then
    path="$(jq -r --arg n "$name" "$DETECT_PLUGIN_INSTALL_PATH_JQ" "$reg" 2>/dev/null | head -1)"
  else
    # No jq: `"<name>@` is a whole-name match. index(), not a regex, so the name's characters
    # stay literal. The first installPath after the key is this entry's.
    path="$(awk -v key="\"${name}@" '
      index($0, key) { f = 1 }
      f && /"installPath"/ {
        line = $0
        sub(/.*"installPath"[[:space:]]*:[[:space:]]*"/, "", line)
        sub(/".*/, "", line)
        print line
        exit
      }' "$reg" 2>/dev/null)"
  fi

  case "$path" in
    ''|null) return 3 ;;
  esac

  printf '%s\n' "$path"
  return 0
}

detect_plugin_install_path() {  # <plugin-name>
  local path st
  path="$(_detect_registry_install_path "${1:-}")"; st=$?
  [ "$st" -eq 0 ] || return "$st"
  [ -d "$path" ] || return 4
  printf '%s\n' "$path"
  return 0
}

# Bionic's installed plugin root, from the registry the CLI's own install wrote. The one fact
# here that never answers `unknown`, because it feeds a path something executes: the absolute
# installPath and exit 0, or nothing on stdout, a fix on stderr, and exit 1. No fallback: a
# guessed root can be an older build than the one the CLI loaded.
_detect_plugin_root_refuse() {  # <what went wrong>
  echo "bionic could not find its own installed files — $1" >&2
  echo "  Fix: claude plugin install bionic@bionic" >&2
  echo "  bionic will not guess a location instead: a guessed one can be an older copy than" >&2
  echo "  the plugin your session is running, and a stale copy that runs is worse than none." >&2
  return 1
}

detect_plugin_root() {
  local root st reg

  # The registry path is read here for the message only.
  reg="$(_detect_installed_plugins_file)"

  root="$(detect_plugin_install_path bionic)"
  st=$?
  [ "$st" -eq 0 ] && { printf '%s\n' "$root"; return 0; }

  case "$st" in
    2) _detect_plugin_root_refuse "no plugin registry at ${reg} — bionic is not installed." ;;
    4) _detect_plugin_root_refuse "the registry names $(_detect_registry_install_path bionic) as bionic's install path, and no such directory exists — the install is broken or half-removed." ;;
    *) _detect_plugin_root_refuse "no bionic entry in ${reg}, or the registry could not be read — bionic is not installed." ;;
  esac
  return 1
}

# The commit the registry recorded for this install against this repo's HEAD. Reports, never
# polices: an install behind the tip is ordinary. match, lag (the sha is a commit here),
# not-in-repo (a build this checkout never saw), registry-only (no repo to compare; the sha is
# still printed) or unknown with a cause. No jq is unknown: no second parse for a report line.
DETECT_PLUGIN_SHA_JQ='.plugins // {} | to_entries[] | select(.key | split("@")[0] == $n) | .value[0].gitCommitSha // empty'

detect_registry_sha_lag() {  # [<repo-dir>] -> one line, always exit 0
  local dir="${1:-$PWD}" reg sha head

  reg="$(_detect_installed_plugins_file)"
  if [ ! -f "$reg" ]; then
    echo "plugin:registry-sha state=unknown registry=- repo=- cause=no plugin registry at ${reg}"
    return 0
  fi
  if ! command -v jq >/dev/null 2>&1; then
    echo "plugin:registry-sha state=unknown registry=- repo=- cause=jq is not on PATH, so the registry cannot be read"
    return 0
  fi

  sha="$(jq -r --arg n bionic "$DETECT_PLUGIN_SHA_JQ" "$reg" 2>/dev/null | head -1)"
  case "$sha" in
    ''|null)
      echo "plugin:registry-sha state=unknown registry=- repo=- cause=the registry's bionic entry records no gitCommitSha"
      return 0 ;;
  esac

  if ! command -v git >/dev/null 2>&1; then
    echo "plugin:registry-sha state=unknown registry=${sha} repo=- cause=git is not on PATH, so this tree's tip cannot be read"
    return 0
  fi

  head="$( cd "$dir" 2>/dev/null && git rev-parse HEAD 2>/dev/null )"
  case "$head" in
    ''|*[!0-9a-f]*)
      echo "plugin:registry-sha state=registry-only registry=${sha} repo=- cause=not run inside a git repository, so there is no tip to compare against"
      return 0 ;;
  esac

  if [ "$head" = "$sha" ]; then
    echo "plugin:registry-sha state=match registry=${sha} repo=${head} cause=-"
  elif ( cd "$dir" 2>/dev/null && git cat-file -e "${sha}^{commit}" 2>/dev/null ); then
    echo "plugin:registry-sha state=lag registry=${sha} repo=${head} cause=-"
  else
    echo "plugin:registry-sha state=not-in-repo registry=${sha} repo=${head} cause=-"
  fi
  return 0
}

# A whole clause, printed with nothing in front of it. A git feed runs the registry's cache, so
# update re-converges it; a directory feed runs the tree, so a lagging copy is nominal and broken
# hook wiring is real. An unknown feed is taken as git, the public install.
detect_reconverge_hint() {  # <lag|hooks> -> the whole sentence for that state, on this feed
  local state="${1:-lag}"
  case "$(detect_marketplace_feed_kind)" in
    directory)
      case "$state" in
        hooks)
          printf 'repair hooks.json in this tree — the CLI reads this tree, not the copy\n' ;;
        *)
          printf 'nominal, the CLI runs this tree\n' ;;
      esac ;;
    *)
      case "$state" in
        hooks)
          printf 'the installed copy is what the CLI reads — claude plugin update bionic@bionic\n' ;;
        *)
          printf 'claude plugin update bionic@bionic\n' ;;
      esac ;;
  esac
}

# For a git feed only: the installed version against the CLI's cached marketplace clone, with no
# network; on a directory feed it would always say current. lag can mean the clone is stale.
DETECT_MARKETPLACE_SOURCE_JQ='.plugins[]? | select(.name == $n) | .source // empty'

# Orders two versions as major.minor.patch, numerically: 1.10.0 is ahead of 1.9.0. A suffix from
# the first character outside digits and dots is dropped; a missing or non-numeric field reads 0.
version_compare() {  # <a> <b> -> ahead|current|lag
  local a="${1:-}" b="${2:-}" a_rest b_rest a1 a2 a3 b1 b2 b3

  a_rest="${a%%[!0-9.]*}"
  b_rest="${b%%[!0-9.]*}"
  a1="${a_rest%%.*}"; a_rest="${a_rest#*.}"
  a2="${a_rest%%.*}"; a_rest="${a_rest#*.}"
  a3="${a_rest%%.*}"
  b1="${b_rest%%.*}"; b_rest="${b_rest#*.}"
  b2="${b_rest%%.*}"; b_rest="${b_rest#*.}"
  b3="${b_rest%%.*}"

  case "$a1" in ''|*[!0-9]*) a1=0 ;; esac
  case "$a2" in ''|*[!0-9]*) a2=0 ;; esac
  case "$a3" in ''|*[!0-9]*) a3=0 ;; esac
  case "$b1" in ''|*[!0-9]*) b1=0 ;; esac
  case "$b2" in ''|*[!0-9]*) b2=0 ;; esac
  case "$b3" in ''|*[!0-9]*) b3=0 ;; esac

  if   [ "$a1" -gt "$b1" ]; then printf 'ahead\n'
  elif [ "$a1" -lt "$b1" ]; then printf 'lag\n'
  elif [ "$a2" -gt "$b2" ]; then printf 'ahead\n'
  elif [ "$a2" -lt "$b2" ]; then printf 'lag\n'
  elif [ "$a3" -gt "$b3" ]; then printf 'ahead\n'
  elif [ "$a3" -lt "$b3" ]; then printf 'lag\n'
  else printf 'current\n'
  fi
  return 0
}

detect_plugin_latest() {  # -> one line, always exit 0
  local mp loc mp_json source_field plugin_json latest fact installed

  if ! command -v jq >/dev/null 2>&1; then
    echo "plugin:latest state=unknown installed=- latest=- cause=jq is not on PATH, so the marketplace clone cannot be read"
    return 0
  fi

  mp="$(_detect_known_marketplaces_file)"
  if [ ! -f "$mp" ]; then
    echo "plugin:latest state=unknown installed=- latest=- cause=no marketplace registry at ${mp}"
    return 0
  fi

  loc="$(jq -r '.bionic.installLocation // empty' "$mp" 2>/dev/null)"
  if [ -z "$loc" ]; then
    echo "plugin:latest state=unknown installed=- latest=- cause=known_marketplaces.json has no bionic entry"
    return 0
  fi

  mp_json="${loc}/.claude-plugin/marketplace.json"
  if [ ! -f "$mp_json" ]; then
    echo "plugin:latest state=unknown installed=- latest=- cause=no marketplace.json in the cached clone at ${loc}"
    return 0
  fi

  source_field="$(jq -r --arg n bionic "$DETECT_MARKETPLACE_SOURCE_JQ" "$mp_json" 2>/dev/null | head -1)"
  case "$source_field" in
    ''|null)
      echo "plugin:latest state=unknown installed=- latest=- cause=marketplace.json names no bionic plugin entry"
      return 0 ;;
    \{*)
      # A source object names a separate repo this clone does not contain.
      echo "plugin:latest state=unknown installed=- latest=- cause=bionic's marketplace entry names a separate-repo source; no local clone to read"
      return 0 ;;
  esac

  plugin_json="${loc}/${source_field#./}/.claude-plugin/plugin.json"
  if [ ! -f "$plugin_json" ]; then
    echo "plugin:latest state=unknown installed=- latest=- cause=no plugin.json at ${plugin_json}"
    return 0
  fi

  latest="$(jq -r '.version // empty' "$plugin_json" 2>/dev/null)"
  if [ -z "$latest" ]; then
    echo "plugin:latest state=unknown installed=- latest=- cause=the marketplace's plugin.json has no version field"
    return 0
  fi
  # Printed verbatim from someone else's file into a key=value line a person may paste from:
  # anything but a short token of digits, letters, dots and dashes is unknown.
  case "$latest" in
    *[!0-9A-Za-z.-]*|????????????????????????????????*)
      echo "plugin:latest state=unknown installed=- latest=- cause=the marketplace's plugin.json version is not a version-shaped token"
      return 0 ;;
  esac

  fact="$(detect_plugin_integrity)"
  installed="${fact#plugin: version=}"; installed="${installed%% *}"
  case "$installed" in
    ''|unknown)
      echo "plugin:latest state=unknown installed=- latest=${latest} cause=the installed plugin's own version could not be read"
      return 0 ;;
  esac

  echo "plugin:latest state=$(version_compare "$installed" "$latest") installed=${installed} latest=${latest} cause=-"
  return 0
}

# The programs bionic runs but does not control (the CLI, brew, npm) can wedge, so every caller
# bounds them through one runner. BIONIC_DOCTOR_PROBE_SECONDS is the bound.
detect_probe_seconds() { echo "${BIONIC_DOCTOR_PROBE_SECONDS:-15}"; }

_detect_bound_read() {  # <file> — pass on what the probe managed to say, then forget it
  local file="${1:-}" payload
  # $(<file), no cat: a box missing coreutils still gets the answer.
  if [ -s "$file" ]; then payload="$(<"$file")"; printf '%s\n' "$payload"; fi
  rm -f "$file" 2>/dev/null || true
  return 0
}

# Where the kernel refused `set -m` its own group, `kill -- -$pid` names no group: the job's real
# group is read first, and with none the descendants are found in the process table.
_detect_bound_kill_tree() {  # <pid> — TERM <pid> and every descendant of it
  local root="$1" table frontier next generations=0 victims victim
  # One ps snapshot, walked by generation; the cap is a safety rail on a table read from outside.
  table="$(ps -Ao pid=,ppid= 2>/dev/null)"
  victims="$root"; frontier="$root"
  while [ -n "$frontier" ] && [ "$generations" -lt 16 ]; do
    next="$(printf '%s\n' "$table" | awk -v parents="$frontier" \
      'BEGIN { n = split(parents, a, " "); for (i = 1; i <= n; i++) P[a[i]] = 1 }
       P[$2] { print $1 }')"
    [ -n "$next" ] || break
    victims="$victims $next"
    frontier="$next"
    generations=$((generations + 1))
  done
  # The root first, so a job still spawning cannot outrun the sweep.
  for victim in $victims; do kill -TERM "$victim" 2>/dev/null; done
  return 0
}

_detect_bound_kill() {  # <pid> — stop the bounded job and its children, group or no group
  local pid="${1:-}" pgid
  [ -n "$pid" ] || return 0
  pgid="$(ps -o pgid= -p "$pid" 2>/dev/null)"
  pgid="${pgid//[!0-9]/}"
  # Empty means ps could not answer, so the group signal is still tried first.
  if [ -z "$pgid" ] || [ "$pgid" = "$pid" ]; then
    kill -TERM "-${pid}" 2>/dev/null && return 0
  fi
  _detect_bound_kill_tree "$pid"
  return 0
}

# A function or command as a background job. Its stdout goes to a file read after the wait,
# never the caller's pipe, so a grandchild cannot hold the caller open. On timeout the group, or
# the process tree where none was granted, is TERMed. Not timeout(1): it signals only the child.
# With no sleep there is no bound: waiting beats a hot loop.
detect_bounded() {  # <seconds> <command...> — passes stdout through; 124 on timeout
  local limit="${1:-15}"; shift
  local pid waited=0 tenths=0 micro=0 rc out_file had_monitor

  out_file="/dev/null"
  ! bionic_need root.sh bionic_new || ! bionic_new "${TMPDIR:-/tmp}/bionic-probe" || out_file="$BIONIC_NEW"

  case "$-" in *m*) had_monitor=yes ;; *) had_monitor=no ;; esac
  # The fork runs with stderr on /dev/null, so bash's own setpgid warning cannot reach a caller's
  # capture; fd 9 hands the probe the caller's real stderr.
  { set -m
    "$@" </dev/null > "$out_file" 2>&9 9>&- &
    pid=$!
    [ "$had_monitor" = "yes" ] || set +m
  } 9>&2 2>/dev/null

  if ! command -v sleep >/dev/null 2>&1; then
    wait "$pid"; rc=$?
    _detect_bound_read "$out_file"
    return $rc
  fi
  # The first second is polled at 0.01 to 0.04 s, then in tenths; the rest in whole seconds. Most
  # probes answer at once or hang. `waited` counts whole seconds, so the kill lands at the limit.
  # A sleep that refuses a fraction ends the fine phase.
  while kill -0 "$pid" 2>/dev/null; do
    if [ "$waited" -ge "$limit" ]; then
      _detect_bound_kill "$pid"
      wait "$pid" 2>/dev/null
      _detect_bound_read "$out_file"
      return 124
    fi
    if [ "$micro" -lt 4 ] && sleep "0.0$((micro + 1))" 2>/dev/null; then
      micro=$((micro + 1))
      [ "$micro" -lt 4 ] || tenths=1
    elif [ "$micro" -ge 4 ] && [ "$tenths" -lt 10 ] && sleep 0.1 2>/dev/null; then
      tenths=$((tenths + 1))
      [ "$tenths" -lt 10 ] || waited=$((waited + 1))
    else
      micro=4
      tenths=10
      sleep 1
      waited=$((waited + 1))
    fi
  done
  wait "$pid"; rc=$?
  _detect_bound_read "$out_file"
  return $rc
}

# Whether the CLI loads the plugin, from `claude plugin list`: the registry says installed, and
# only the CLI's own listing says loaded (a missing dependency loads nothing, silently). The seam
# BIONIC_PLUGIN_LIST_CMD is split on whitespace into argv, never eval'd. Unrecognized is
# `unknown`, never `loaded`: the command must run, the output must be a listing (else unknown,
# not absent), and the status word must be one seen.
detect_plugin_load_state() {  # <plugin-id> -> one line, always exit 0
  local id="${1:-}" cmd out st parsed rows found status err
  local -a argv=()

  if [ -z "$id" ]; then
    echo "load-state=unknown error=- cause=no plugin id was given"
    return 0
  fi

  # ${VAR-default}: a set-but-empty seam stays empty and meets the empty-command guard.
  cmd="${BIONIC_PLUGIN_LIST_CMD-claude plugin list}"
  # No quoting, no operators, no eval.
  read -r -a argv <<<"$cmd" || true
  if [ "${#argv[@]}" -eq 0 ]; then
    echo "load-state=unknown error=- cause=the plugin listing command is empty, so nothing could be asked"
    return 0
  fi

  out="$( "${argv[@]}" 2>/dev/null )"
  st=$?
  if [ "$st" -ne 0 ]; then
    echo "load-state=unknown error=- cause=\`${cmd}\` exited ${st}, so the plugin listing could not be read"
    return 0
  fi

  # One block per plugin, the id alone on a `❯` line and Status: beneath it; the one-line
  # rendering is read too. A field per line, since a status may hold tabs: rows, found, Status,
  # Error. `inblock` keeps a neighbour's status and error off this entry.
  parsed="$(awk -v id="$id" '
    {
      isheader  = (index($0, "❯") > 0)
      hasstatus = (index($0, "Status:") > 0)

      # An entry opens on a `❯` line — or, if this listing has no glyph at all,
      # on a Status line that carries its own id (the one-line shape).
      if (isheader || (hasstatus && !anyheader)) {
        rows++
        hit = 0
        n = split($0, f, /[ \t]+/)
        for (i = 1; i <= n; i++) if (f[i] == id) hit = 1
        inblock = hit
        if (hit) found = 1
      }
      if (isheader) anyheader = 1

      if (inblock && hasstatus && status == "") status = $0
      if (inblock && err == "" && index($0, "Error:") > 0) {
        line = $0
        sub(/^[ \t]*/, "", line)
        sub(/^Error:[ \t]*/, "", line)
        err = line
      }
    }
    END {
      printf "%d\n%d\n%s\n%s\n", rows + 0, found + 0, status, err
    }
  ' <<<"$out")"

  { IFS= read -r rows; IFS= read -r found; IFS= read -r status; IFS= read -r err; } <<<"$parsed"

  if [ "${found:-0}" != "1" ]; then
    if [ "${rows:-0}" -eq 0 ] 2>/dev/null; then
      echo "load-state=unknown error=- cause=the output of \`${cmd}\` is not a plugin listing"
    else
      echo "load-state=absent error=-"
    fi
    return 0
  fi

  # Order matters: `failed to load` is checked before anything else because a
  # status that says both is a failure, and `not enabled`/`disabled` are ruled
  # out before the `enabled` substring can catch them.
  if [ -z "$status" ]; then
    echo "load-state=unknown error=- cause=the listing names ${id} but reports no status for it"
    return 0
  fi

  case "$status" in
    *"failed to load"*)
      if [ -n "$err" ]; then
        echo "load-state=failed error=${err}"
      else
        echo "load-state=failed error=-"
      fi ;;
    *"not enabled"*|*disabled*)
      # Installed and switched off: not a failure, and not loaded.
      echo "load-state=unknown error=- cause=the CLI reports ${id} as not enabled: ${status}" ;;
    *enabled*)
      echo "load-state=loaded error=-" ;;
    *)
      echo "load-state=unknown error=- cause=the CLI reports ${id} in a state this reader does not know: ${status}" ;;
  esac
  return 0
}

# One bare name from two catalogs. Reports, never resolves: with an @bionic side the fix
# uninstalls the others, else it says to choose. Unreadable is `dup=unknown`; absent is no line.
DETECT_PLUGIN_DUPLICATES_JQ='[ (.plugins // {}) | keys[] ]
  | group_by(split("@")[0])
  | map(select(length > 1))[]
  | "\(.[0] | split("@")[0])\t\(join(","))"'

_detect_duplicate_fix() {  # <comma-separated ids> -> the fix clause
  local ids="$1" id bionic_side=0 losers="" all="" out=""

  while IFS= read -r id; do
    [ -n "$id" ] || continue
    all="${all}${id}
"
    case "$id" in
      *@bionic) bionic_side=$((bionic_side + 1)) ;;
      *)        losers="${losers}${id}
" ;;
    esac
  done <<<"${ids//,/$'\n'}"

  if [ "$bionic_side" -ge 1 ] && [ -n "$losers" ]; then
    while IFS= read -r id; do
      [ -n "$id" ] || continue
      out="${out}${out:+; }claude plugin uninstall ${id}"
    done <<<"$losers"
    printf '%s' "$out"
    return 0
  fi

  while IFS= read -r id; do
    [ -n "$id" ] || continue
    if [ -z "$out" ]; then
      out="choose one: claude plugin uninstall ${id}"
    else
      out="${out}, or claude plugin uninstall ${id}"
    fi
  done <<<"$all"
  printf '%s' "$out"
  return 0
}

# Bounded, since jq can stall on a stalled mount and setup meets this first. A timeout is
# `dup=unknown`, never silence, and a cut-off probe's output is discarded.
detect_plugin_duplicates() {  # -> zero or more lines, always exit 0
  local out st
  out="$(detect_bounded "$(detect_probe_seconds)" _detect_plugin_duplicates_probe)"
  st=$?
  if [ "$st" -eq 124 ]; then
    echo "dup=unknown ids=- fix=- cause=the plugin registry did not answer within $(detect_probe_seconds) seconds"
    return 0
  fi
  [ -n "$out" ] && printf '%s\n' "$out"
  return 0
}

_detect_plugin_duplicates_probe() {  # -> zero or more lines, always exit 0
  local reg out bare ids

  reg="$(_detect_installed_plugins_file)"
  [ -f "$reg" ] || return 0

  if ! command -v jq >/dev/null 2>&1; then
    echo "dup=unknown ids=- fix=- cause=jq is not on PATH, so the plugin registry cannot be read"
    return 0
  fi

  if ! out="$(jq -r "$DETECT_PLUGIN_DUPLICATES_JQ" "$reg" 2>/dev/null)"; then
    echo "dup=unknown ids=- fix=- cause=the plugin registry at ${reg} could not be parsed"
    return 0
  fi

  [ -n "$out" ] || return 0

  # Exactly two fields, neither ever empty, so a tab IFS is safe here in a way
  # it would not be for the load-state parse above.
  while IFS="$(printf '\t')" read -r bare ids; do
    [ -n "$bare" ] || continue
    echo "dup=${bare} ids=${ids} fix=$(_detect_duplicate_fix "$ids")"
  done <<<"$out"
  return 0
}

# Half-uninstalled: bionic is no longer registered with the CLI, but its footprint remains: the
# retired alias block, settings-channel hook entries, or the todo-tools export.
detect_half_uninstalled() {
  local registered footprint=no line

  # An unknown registration is not gone: this must not call a machine broken on a registry it
  # could not read.
  line="$(detect_plugin_registered)"
  case "$line" in
    "plugin:registered=no") registered=no ;;
    *)                      registered=yes ;;
  esac

  if [ "$registered" = "no" ]; then
    line="$(detect_zshrc_legacy_block)"
    case "$line" in *present=yes|*present=malformed) footprint=yes ;; esac
    line="$(detect_env_todo_tools)";       [ "$line" = "env:todo-tools present=yes" ] && footprint=yes
    line="$(detect_legacy_channel_hooks)"
    case "$line" in *"count=0"|*"count=unknown") ;; *) footprint=yes ;; esac
  fi

  if [ "$registered" = "no" ] && [ "$footprint" = "yes" ]; then
    echo "state:half-uninstalled=yes"
  else
    echo "state:half-uninstalled=no"
  fi
  return 0
}
