# tests/rc-item.prelude.sh — the half of the rc-item suite every part shares.
# Sourced by rc-item-1 and rc-item-2 (lib/anchors.sh follows the `source` line); not a suite.
# Holds the shared fixture and each part-1 helper a part-2 section calls.
# Owns: the `claude()` shell proxy as a setup-managed item (rc block, env.sh, setup.sh, doctor.sh, remove.sh's strip).
# Why a shell function: the launch flag must reach the `claude` a person types, and only their rc can do that.
# Every negative sits beside a positive on the same extractor and fixture.
# No awk equality on the box-drawing marker glyphs (locale-dependent): bash `[ = ]` or `case`.
# Hermetic: each arm builds its own $HOME under $TMP; `claude` is a stub on PATH.

REPO="${BIONIC_SCRIPTS_DIR}"
ENV_SH="${REPO}/payload/scripts/lib/env.sh"
DETECT_SH="${REPO}/payload/scripts/lib/detect.sh"
SETUP_SH="${REPO}/payload/scripts/setup.sh"
DOCTOR_SH="${REPO}/payload/scripts/doctor.sh"
REMOVE_SH="${REPO}/payload/scripts/remove.sh"

# expect_same_bytes and expect_diff_bytes are defined in each part, above this file's source.

TMP="$(mktemp -d)" && [ -n "$TMP" ] && [ -d "$TMP" ] || { echo "rc-item.prelude.sh: no temporary folder" >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT

command -v zsh >/dev/null 2>&1 || { echo "${0##*/}: zsh is required — the readback arm runs the rc"; exit 1; }
command -v jq  >/dev/null 2>&1 || { echo "${0##*/}: jq is required"; exit 1; }

# The literals under test, pinned to the payload below.
RC_START_LIT='# ─── bionic:rc:start ───'
RC_END_LIT='# ─── bionic:rc:end ───'
# `PROXY_LINE` has no trailing newline; `PROXY_CALL` is its one line naming the call.
PROXY_LINE="$(printf '%s\n' 'claude() {' \
  '  local r; r="$(git rev-parse --show-toplevel 2>/dev/null)" || r=""' \
  "  if [ -n \"\$r\" ] && grep -Eqs '\"name\" *: *\"bionic\"' \"\$r/payload/.claude-plugin/plugin.json\"" \
  '  then set -- --plugin-dir "$r/payload" "$@"; fi' \
  '  command claude --allow-dangerously-skip-permissions "$@"' \
  '}')"
PROXY_CALL='  command claude --allow-dangerously-skip-permissions "$@"'
PROXY_N="$(printf '%s\n' "$PROXY_LINE" | wc -l | tr -d ' ')"   # the function's line count
# The function line bionic wrote through 1.18.0, alone or under the unalias line: both are `rc_earlier` bodies, so a block holding either is stale, never changed.
PROXY_LINE_118='claude() { command claude --allow-dangerously-skip-permissions "$@"; }'
# The block's first line clears an alias named `claude`, which would expand into the function's definition line.
PROXY_UNALIAS='unalias claude 2>/dev/null || true'
PROXY_BODY="$(printf '%s\n%s' "$PROXY_UNALIAS" "$PROXY_LINE")"
DOCTOR_ROW_LABEL='claude() shell proxy'

mkdir -p "$TMP/bin"
cat > "$TMP/bin/claude" <<'STUB'
#!/bin/bash
case "$*" in
  "plugin list --json") echo '[]' ;;
  *) exit 0 ;;
esac
STUB
chmod +x "$TMP/bin/claude"

# No network: a `git` stub serves any github.com clone from a local repository and passes every other call to the real git.
REAL_GIT="$(command -v git)"
[ -x "$REAL_GIT" ] || { echo "${0##*/}: git is required"; exit 1; }
FIXTURE_SKILL="$TMP/fixture-skill"
mkdir -p "$FIXTURE_SKILL"
printf -- '---\nname: fixture-skill\ndescription: a local stand-in for a cloned skill\n---\n' > "$FIXTURE_SKILL/SKILL.md"
"$REAL_GIT" -C "$FIXTURE_SKILL" init -q \
  && "$REAL_GIT" -C "$FIXTURE_SKILL" add SKILL.md \
  && "$REAL_GIT" -C "$FIXTURE_SKILL" -c user.name=fixture -c user.email=fixture@invalid commit -q -m fixture \
  || { echo "${0##*/}: the local skill fixture could not be built — suite refuses to run"; exit 1; }
cat > "$TMP/bin/git" <<STUB
#!/bin/bash
if [ "\${1:-}" = clone ]; then
  args=()
  for a in "\$@"; do
    case "\$a" in https://github.com/*|git@github.com:*) a="file://$FIXTURE_SKILL" ;; esac
    args+=("\$a")
  done
  exec "$REAL_GIT" "\${args[@]}"
fi
exec "$REAL_GIT" "\$@"
STUB
chmod +x "$TMP/bin/git"

plant_rc() {  # <file>
  cat > "$1" <<'RC'
# a line that was here before bionic
export EDITOR=vim
alias ll='ls -la'
RC
}

# The stale-block fixture: markers around an older payload's proxy text, non-bionic lines above and below.
STALE_LINE='claude() { command claude --dangerously-skip-permissions "$@"; }'
plant_stale_rc() {  # <file>
  {
    printf '%s\n' '# a line that was here before bionic'
    printf '%s\n' 'export EDITOR=vim'
    printf '%s\n' "$RC_START_LIT"
    printf '%s\n' "$STALE_LINE"
    printf '%s\n' "$RC_END_LIT"
    printf '%s\n' "alias ll='ls -la'"
    printf '%s\n' 'export PAGER=less'
  } > "$1"
}

# A counter dies with the command-substitution subshell, so every sandbox would be one directory; `mktemp -d` keeps no state.
new_sandbox() {  # -> prints a fresh $HOME with a planted .zshrc
  local sb
  sb="$(mktemp -d "$TMP/home-XXXXXX")"
  mkdir -p "$sb/.claude"
  plant_rc "$sb/.zshrc"
  printf '%s' "$sb"
}

new_stale_sandbox() {  # -> a fresh $HOME whose .zshrc already holds a stale block
  local sb
  sb="$(new_sandbox)"
  plant_stale_rc "$sb/.zshrc"
  printf '%s' "$sb"
}

# The lines between bionic's markers, in order.
rc_block_lines() {  # <file>
  local file="$1" line inside=0 out=""
  [ -f "$file" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    if [ "$line" = "$RC_START_LIT" ]; then inside=1; continue; fi
    if [ "$line" = "$RC_END_LIT" ];   then inside=0; continue; fi
    [ "$inside" = "1" ] && out="${out}${line}"$'\n'
  done < "$file"
  printf '%s' "$out"
}

# Every line not between the markers, in order.
rc_nonblock_lines() {  # <file>
  local file="$1" line inside=0 out=""
  [ -f "$file" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    if [ "$line" = "$RC_START_LIT" ]; then inside=1; continue; fi
    if [ "$line" = "$RC_END_LIT" ];   then inside=0; continue; fi
    [ "$inside" = "0" ] && out="${out}${line}"$'\n'
  done < "$file"
  printf '%s' "$out"
}

# Whether the SHELL parses the file: a broken rc locks a user out of their login shell.
zsh_syntax_rc() {  # <file>
  local out
  if out="$(zsh -n "$1" 2>&1)"; then printf 'ok'; else printf '%s' "${out:-nonzero}"; fi
}

count_lines_equal() {  # <file> <literal>
  local file="$1" want="$2" line n=0
  [ -f "$file" ] || { printf '0'; return 0; }
  while IFS= read -r line || [ -n "$line" ]; do
    [ "$line" = "$want" ] && n=$((n + 1))
  done < "$file"
  printf '%s' "$n"
}

# A single-quoted shell constant, in pure bash (box-drawing glyphs).
const_from() {  # <file> <name>
  local file="$1" name="$2" line v
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      "${name}='"*)
        v="${line#${name}=\'}"; v="${v%\'}"
        printf '%s' "$v"; return 0 ;;
    esac
  done < "$file"
  return 1
}

report_row() {  # <report text> <label>
  local line
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in *"$2"*) printf '%s' "$line"; return 0 ;; esac
  done <<< "$1"
  return 0
}

# What the SHELL resolves the name to from that HOME's own rc.
type_claude() {  # <sandbox>
  HOME="$1" ZDOTDIR="$1" SHELL=/bin/zsh PATH="$TMP/bin:$PATH" \
    zsh -ic 'type claude' 2>&1
}

setup_run() {  # <sandbox> <answer>
  local sb="$1" answer="$2"
  printf '%s\n' "$answer" | HOME="$sb" ZDOTDIR="$sb" SHELL=/bin/zsh \
    PATH="$TMP/bin:$PATH" BIONIC_CLAUDE_HOME="$sb/.claude" \
    bash "$SETUP_SH" --only claude-proxy 2>&1
}

doctor_run() {  # <sandbox>
  HOME="$1" ZDOTDIR="$1" SHELL=/bin/zsh \
    PATH="$TMP/bin:$PATH" BIONIC_CLAUDE_HOME="$1/.claude" \
    BIONIC_DOCTOR_PROBE_SECONDS=15 \
    bash "$DOCTOR_SH" </dev/null 2>&1
}

remove_run() {  # <sandbox> <answer> [script]
  local sb="$1" answer="$2" script="${3:-$REMOVE_SH}"
  printf '%s\n' "$answer" | HOME="$sb" ZDOTDIR="$sb" SHELL=/bin/zsh \
    PATH="$TMP/bin:$PATH" BIONIC_CLAUDE_HOME="$sb/.claude" \
    bash "$script" --only claude-proxy 2>&1
}

env_run() {  # <sandbox> <shell-path> -- <function> [args...]
  local sb="$1" shell_path="$2"; shift 2
  [ "${1:-}" = "--" ] && shift
  HOME="$sb" SHELL="$shell_path" PATH="$TMP/bin:$PATH" \
    BIONIC_CLAUDE_HOME="$sb/.claude" \
    bash -c '
      set -uo pipefail
      . "$1" || exit 90
      shift
      "$@"
    ' _ "$ENV_SH" "$@"
}

env_eval() {  # <sandbox> <shell-path> <snippet>
  HOME="$1" SHELL="$2" PATH="$TMP/bin:$PATH" BIONIC_CLAUDE_HOME="$1/.claude" \
    bash -c '
      set -uo pipefail
      . "$1" || exit 90
      eval "$2"
    ' _ "$ENV_SH" "$3"
}


detect_run() {  # <sandbox>
  HOME="$1" SHELL=/bin/zsh PATH="$TMP/bin:$PATH" BIONIC_CLAUDE_HOME="$1/.claude" \
    bash -c '. "$1" && detect_rc_claude_proxy' _ "$DETECT_SH" 2>&1
}

mkdir -p "$TMP/standalone"
cp "$REMOVE_SH" "$TMP/standalone/remove.sh"

t40_env() {  # <sandbox> <snippet> — env.sh sourced against the sandbox, then <snippet>
  HOME="$1" ZDOTDIR="$1" SHELL=/bin/zsh PATH="$TMP/bin:$PATH" \
    CLAUDE_CONFIG_DIR="$1/.claude" BIONIC_CLAUDE_HOME="$1/.claude" \
    bash -c '. "$1" || exit 90; eval "$2"' _ "$ENV_SH" "$2" 2>&1
}

ALIAS_START="$(const_from "$REMOVE_SH" RM_ALIAS_START)"; ALIAS_END="$(const_from "$REMOVE_SH" RM_ALIAS_END)"
ENVB_START="$(const_from "$REMOVE_SH" RM_ENV_START)";    ENVB_END="$(const_from "$REMOVE_SH" RM_ENV_END)"

T51_PATH="$TMP/bin:/usr/bin:/bin"
command -v jq >/dev/null 2>&1 && T51_PATH="${T51_PATH}:$(dirname "$(command -v jq)")"

# A page item of its own: each `--all` sandbox carries the pre-plugin skill copy `legacy-skill-copy` offers, so the page prints.
t51_page_item() { mkdir -p "$1/.claude/skills/canonical-sdlc"; printf -- '---\nname: canonical-sdlc\n---\n' > "$1/.claude/skills/canonical-sdlc/SKILL.md"; }

T55_EXACT="alias claude='claude --dangerously-skip-permissions'"

fn_text() {  # <file> <name> — the function's lines, `name() {` through the first `}` alone
  local line inside=0 defs=0 text=""
  while IFS= read -r line || [ -n "$line" ]; do
    if [ "$inside" = "0" ]; then case "$line" in "$2() {"*) inside=1; defs=$((defs + 1)) ;; *) continue ;; esac; fi
    [ "$defs" = "1" ] && text="${text}${line}"$'\n'
    [ "$line" = "}" ] && inside=0
  done < "$1"
  if [ "$defs" -gt 1 ]; then printf 'fn_text: %s is defined %s times in %s\n' "$2" "$defs" "$1"; return 0; fi
  printf '%s' "$text"
  return 0
}

T66_ALIAS="$T55_EXACT"
T66_TODO='export CLAUDE_CODE_ENABLE_TODO_TOOLS=1'
T66_SHELL=/bin/bash
T66_PATH="$T51_PATH"
t66_env() {  # <sandbox> <command...> — t51_env with this section's SHELL and PATH
  local sb="$1"; shift
  mkdir -p "$sb/.tmp"
  env -i HOME="$sb" ZDOTDIR="$sb" CLAUDE_CONFIG_DIR="$sb/.claude" BIONIC_CLAUDE_HOME="$sb/.claude" \
    SHELL="$T66_SHELL" PATH="$T66_PATH" TMPDIR="$sb/.tmp" TERM=dumb BIONIC_DOCTOR_PROBE_SECONDS=15 "$@"
}
t66_rc() { case "$T66_SHELL" in */zsh) printf '%s' "$1/.zshrc" ;; *) printf '%s' "$1/.bashrc" ;; esac; }

t66_door() {  # <sandbox> <door> <answer> [item]
  local item="${4:-legacy-alias}"
  case "$2" in
    setup-only)    printf '%s\n' "$3" | t66_env "$1" bash "$SETUP_SH" --only "$item" 2>&1 ;;
    setup-all)     printf '%s\n' "$3" | t66_env "$1" bash "$SETUP_SH" --all 2>&1 ;;
    rm-payload)    printf '%s\n' "$3" | t66_env "$1" bash "$REMOVE_SH" --only "$item" 2>&1 ;;
    rm-standalone) printf '%s\n' "$3" | t66_env "$1" bash "$TMP/standalone/remove.sh" --only "$item" 2>&1 ;;
    rm-all)        printf '%s\n' "$3" | t66_env "$1" bash "$REMOVE_SH" --all 2>&1 ;;
    doctor)        t66_env "$1" bash "$DOCTOR_SH" </dev/null 2>&1 ;;
  esac
}

t66_pageblock() { printf '%s\n' "$RC_START_LIT" "$PROXY_UNALIAS" "$PROXY_LINE" "$RC_END_LIT"; }
