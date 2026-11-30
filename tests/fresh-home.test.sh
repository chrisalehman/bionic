#!/bin/bash
# FRESH HOME — the pristine-install suite.
# Every other suite drives one script against a fixture for that script's branches. This one asks the whole-product
# question: empty $HOME → `setup.sh --all` all-yes → `doctor.sh` → assert against a MANIFEST of files, not a report's
# own summary → `remove.sh --all` all-yes → assert the manifest is gone. A report that says "present" is the thing under
# test, so the evidence is bytes on the fixture filesystem (`cmp` of the ccstatusline layout, a file test of the
# notebooklm SKILL.md, jq reads of settings.json); doctor's rows are a second question, "does the report agree".
# `~/.claude/CLAUDE.md` is the user's own file: setup offers one thing for it, bionic's principles between markers, on a
# yes; the manifest asserts it holds exactly that block, and Group 5 asserts remove takes it back to no file.
# Hermetic: `$HOME` is a fixture and PATH is REPLACED (not prefixed) by a bin dir built here, so no real brew, npm, uv or
# claude is reachable. No root the payload reads is overridden: HOME is set and every default hangs off it, so the
# product's own path resolution is under test, not this suite's env block.
# The shims are package managers, not seams: `brew`, `npm`, `uv`, `npx` and `claude` are faked and STATEFUL (a
# `brew install ripgrep` puts an `rg` on PATH, `claude plugin install` writes the registry `plugin list` renders), so a
# "doctor reports it present" assertion is not vacuous. Everything in the payload runs as shipped.
# The package→binary map is read from the dependency table, never restated; a row of a new KIND (a github-skill, a
# marketplace plugin) needs a new arm in the shim block, the one place this suite is extended by hand.
# Every negative has a positive on the same extractor and fixture. The manifest carries the rc item (the `claude()`
# shell function setup's roster writes).
# The fixture $HOME starts empty (asserted), then exactly one file is planted: a `.zshrc` of three lines that are not
# bionic's, because an rc item cannot be measured with no rc and a zsh user has one before bionic.
# No `printf | grep -q` (tests/assert-helper-race.test.sh): containment is bash `[[ == * ]]`, grep runs on files only.
# Usage: bash tests/fresh-home.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO="${BIONIC_SCRIPTS_DIR}"
PAYLOAD="${REPO}/payload"
SETUP_SH="${PAYLOAD}/scripts/setup.sh"
DOCTOR_SH="${PAYLOAD}/scripts/doctor.sh"
REMOVE_SH="${PAYLOAD}/scripts/remove.sh"
LIB_DIR="${PAYLOAD}/scripts/lib"
CCSTATUSLINE_SHIPPED="${PAYLOAD}/ccstatusline/settings.json"

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

# HARD REQUIREMENTS, NOT ASSERTIONS: a machine without these would report a missing tool as a product defect. Same
# guard shape as tests/rc-item.test.sh, which needs zsh to ask the shell's own parser about the rc.
command -v jq  >/dev/null 2>&1 || { echo "fresh-home.test.sh: jq is required"; exit 1; }
command -v zsh >/dev/null 2>&1 || { echo "fresh-home.test.sh: zsh is required — the rc rows run the shell's parser"; exit 1; }

HOME_FIX="$TMP/home"
BIN="$TMP/bin"
SHIMSRC="$TMP/shimsrc"
STATE="$TMP/state"          # outside the fixture HOME
CALLS="$TMP/calls.log"
TMPDIR_FIX="$TMP/tmpdir"
mkdir -p "$BIN" "$SHIMSRC" "$STATE" "$TMPDIR_FIX"

# The bin dir: PATH is REPLACED by it, so this list is the complete set of programs the payload can reach. `sleep`
# because `detect_bounded` degrades without it; `readlink` because writers resolve a symlinked target before staging.
for real in bash sh env cat grep sed awk mkdir rm cp mv chmod stat readlink ls tr head tail sort uniq wc \
            jq mktemp find xargs shasum uname date touch diff cmp printf true false sleep dirname; do
  p="$(command -v "$real" 2>/dev/null)" && ln -sf "$p" "${BIN}/${real}" 2>/dev/null
done

# ─── The package→binary map, read from the dependency table: one `<install-target> <probe-name>` line per row.
PKG_MAP="$TMP/pkg-map"
build_pkg_map() {
  : > "$PKG_MAP"
  local n mech target
  while IFS= read -r n; do
    [ -n "$n" ] || continue
    mech="$(dep_query dep_field "$n" mechanism)"
    case "$mech" in http*) continue ;; esac
    target="${mech#*:}"
    printf '%s %s\n' "$target" "$n" >> "$PKG_MAP"
  done <<< "$( { dep_query dep_names_class basic; dep_query dep_names_class extra; } )"
}

dep_query() {
  env -i HOME="$HOME_FIX" PATH="$BIN" \
    bash -c '. "$1"; shift; "$@"' _ "${LIB_DIR}/deps.sh" "$@" 2>/dev/null
}

# ─── The fake-binary factory: `_mkfake <install-target>` materialises the binary a target installs, `_rmfake` removes
# it. A target with a hand-written shim in $BIONIC_TEST_SHIMSRC gets that; the rest get a recorder answering `--version`.
cat > "${BIN}/_mkfake" <<'MKFAKE'
#!/bin/bash
target="${1:-}"; [ -n "$target" ] || exit 1
name="$(awk -v t="$target" '$1 == t { print $2; exit }' "$BIONIC_TEST_PKG_MAP")"
[ -n "$name" ] || name="$target"
if [ -f "${BIONIC_TEST_SHIMSRC}/${name}" ]; then
  cp "${BIONIC_TEST_SHIMSRC}/${name}" "${BIONIC_TEST_BIN}/${name}"
else
  { printf '#!/bin/bash\n'
    printf 'echo "%s $*" >> "$BIONIC_TEST_CALLS"\n' "$name"
    printf 'case "${1:-}" in --version|-V|-v|version) echo "%s 9.9.9" ;; esac\n' "$name"
    printf 'exit 0\n'
  } > "${BIONIC_TEST_BIN}/${name}"
fi
chmod +x "${BIONIC_TEST_BIN}/${name}"
exit 0
MKFAKE
chmod +x "${BIN}/_mkfake"

cat > "${BIN}/_rmfake" <<'RMFAKE'
#!/bin/bash
target="${1:-}"; [ -n "$target" ] || exit 1
name="$(awk -v t="$target" '$1 == t { print $2; exit }' "$BIONIC_TEST_PKG_MAP")"
[ -n "$name" ] || name="$target"
rm -f "${BIONIC_TEST_BIN}/${name}"
exit 0
RMFAKE
chmod +x "${BIN}/_rmfake"

# ─── uv: installed by brew and the mechanism the notebooklm extra installs through, so the fake knows `tool install`.
cat > "${SHIMSRC}/uv" <<'UVSHIM'
#!/bin/bash
echo "uv $*" >> "$BIONIC_TEST_CALLS"
case "${1:-}" in
  --version|version) echo "uv 9.9.9"; exit 0 ;;
  tool)
    case "${2:-}" in
      install)   _mkfake "${3:-}"; exit $? ;;
      uninstall) _rmfake "${3:-}"; exit $? ;;
    esac
    exit 1 ;;
  sync)
    # The `uv-project` kind (epic-18 T3's excalidraw-renderer row; VENV task,
    # AC-17, epic-20 wave-bionic-1.4.0): the argv is `uv sync --project <dir>`,
    # and what makes the row PRESENT is a real venv, because `_dep_check_uv_project`
    # is a filesystem test, not a call back into this binary. A recorder that only
    # logged the call would leave the row permanently absent no matter how many
    # times it "installed".
    #
    # WHERE THE VENV LANDS IS `$UV_PROJECT_ENVIRONMENT`, NOT `<dir>/.venv` (AC-17).
    # Real `uv sync` honours that env var when set, writing the venv there instead
    # of the project-relative default — that is the whole mechanism `deps.sh` now
    # relies on to keep the venv off the plugin's own (version-numbered, moving)
    # tree. This shim records the value it was called with so the RED test can see
    # whether `deps.sh` ever set it, and refuses to fall back to `<dir>/.venv` —
    # a fallback here would let a suite pass while the real export never happened.
    echo "UV_PROJECT_ENVIRONMENT=${UV_PROJECT_ENVIRONMENT:-<unset>}" >> "$BIONIC_TEST_CALLS"
    proj=""; prev=""
    for a in "$@"; do
      [ "$prev" = "--project" ] && proj="$a"
      prev="$a"
    done
    [ -n "$proj" ] || exit 0
    [ -f "${proj}/uv.lock" ] || exit 1
    if [ -n "${UV_PROJECT_ENVIRONMENT:-}" ]; then
      mkdir -p "${UV_PROJECT_ENVIRONMENT}/bin"
      printf '#!/bin/bash\nexit 0\n' > "${UV_PROJECT_ENVIRONMENT}/bin/python"
      chmod +x "${UV_PROJECT_ENVIRONMENT}/bin/python"
      printf 'version = 9.9.9\n' > "${UV_PROJECT_ENVIRONMENT}/pyvenv.cfg"
    fi
    exit 0 ;;
esac
exit 0
UVSHIM
chmod +x "${SHIMSRC}/uv"


# ─── notebooklm: `notebooklm skill install` writes `~/.claude/skills/notebooklm/SKILL.md`, and this shim really writes it
# into the fixture HOME, so "the SKILL.md is there" measures whether setup ran the command.
cat > "${SHIMSRC}/notebooklm" <<'NBSHIM'
#!/bin/bash
echo "notebooklm $*" >> "$BIONIC_TEST_CALLS"
case "${1:-}" in
  --version|version) echo "notebooklm 9.9.9"; exit 0 ;;
  skill)
    case "${2:-}" in
      install)
        d="${HOME}/.claude/skills/notebooklm"
        mkdir -p "$d" || exit 1
        { printf -- '---\n'
          printf 'name: notebooklm\n'
          printf 'description: NotebookLM client — written by the notebooklm CLI shim.\n'
          printf -- '---\n'
        } > "${d}/SKILL.md" || exit 1
        echo "installed the notebooklm skill into ${d}"
        exit 0 ;;
    esac
    exit 1 ;;
esac
exit 0
NBSHIM
chmod +x "${SHIMSRC}/notebooklm"

cat > "${BIN}/brew" <<'BREWSHIM'
#!/bin/bash
echo "brew $*" >> "$BIONIC_TEST_CALLS"
case "${1:-}" in
  install)
    for a in "$@"; do
      case "$a" in install|--cask|--quiet|-*) continue ;; esac
      _mkfake "$a"
    done
    exit 0 ;;
  outdated) exit 0 ;;
esac
exit 0
BREWSHIM
chmod +x "${BIN}/brew"

# ─── npm: stateful, because `_dep_check_npm_global` reads `npm list -g`'s exit code as the presence answer.
cat > "${BIN}/npm" <<'NPMSHIM'
#!/bin/bash
echo "npm $*" >> "$BIONIC_TEST_CALLS"
S="${BIONIC_TEST_STATE}/npm-global"
[ -f "$S" ] || : > "$S"
sub="${1:-}"; shift 2>/dev/null || true
pkgs=""
for a in "$@"; do
  case "$a" in -*) continue ;; esac
  pkgs="${pkgs}${a}"$'\n'
done
case "$sub" in
  list)
    p="${pkgs%%$'\n'*}"
    [ -n "$p" ] || exit 0
    if grep -qxF -- "$p" "$S"; then
      echo "/fixture/lib"
      echo "└── ${p}@1.0.0"
      exit 0
    fi
    exit 1 ;;
  install)
    while IFS= read -r p; do
      [ -n "$p" ] || continue
      grep -qxF -- "$p" "$S" || printf '%s\n' "$p" >> "$S"
    done <<< "$pkgs"
    exit 0 ;;
  uninstall)
    while IFS= read -r p; do
      [ -n "$p" ] || continue
      grep -vxF -- "$p" "$S" > "${S}.t" 2>/dev/null
      mv "${S}.t" "$S"
    done <<< "$pkgs"
    exit 0 ;;
  outdated) exit 0 ;;
esac
exit 0
NPMSHIM
chmod +x "${BIN}/npm"

# ─── pnpm: a plain recorder. `pnpm store path` prints nothing, so the `motion` row renders `–` and Group 4 expects
# `unknown` for that one row.
{ printf '#!/bin/bash\n'
  printf 'echo "pnpm $*" >> "$BIONIC_TEST_CALLS"\n'
  printf 'exit 0\n'
} > "${BIN}/pnpm"
chmod +x "${BIN}/pnpm"

# ─── npx: `playwright-chromium`'s probe is a filesystem marker under the browser cache, so this shim writes it.
cat > "${BIN}/npx" <<'NPXSHIM'
#!/bin/bash
echo "npx $*" >> "$BIONIC_TEST_CALLS"
for a in "$@"; do
  if [ "$a" = "chromium" ]; then
    d="${BIONIC_PLAYWRIGHT_CACHE:?}/chromium-1187"
    mkdir -p "$d" && : > "${d}/INSTALLATION_COMPLETE"
  fi
done
exit 0
NPXSHIM
chmod +x "${BIN}/npx"

# ─── claude: the stateful CLI fake. $BIONIC_TEST_STATE/plugins holds one `<id> <enabled>` line per plugin,
# $BIONIC_TEST_STATE/mcp one server per line; ~/.claude/plugins/installed_plugins.json is inside HOME because that is
# where `_dep_installed_json` looks. Installing bionic brings its declared `core` dependencies, at versions satisfying
# the table's own constraints.
cat > "${BIN}/claude" <<'CLAUDESHIM'
#!/bin/bash
echo "claude $*" >> "$BIONIC_TEST_CALLS"
STATE_FILE="${BIONIC_TEST_STATE}/plugins"
MCP_FILE="${BIONIC_TEST_STATE}/mcp"
REG="${HOME}/.claude/plugins/installed_plugins.json"
[ -f "$STATE_FILE" ] || : > "$STATE_FILE"
[ -f "$MCP_FILE" ] || : > "$MCP_FILE"

_reg_init() {
  mkdir -p "${REG%/*}"
  [ -f "$REG" ] || printf '%s\n' '{"version":2,"plugins":{}}' > "$REG"
}
_dep_version_for() {
  case "${1:-}" in
    superpowers)  echo "6.3.0" ;;
    agent-skills) echo "0.6.0" ;;
    *)            echo "1.0.0" ;;
  esac
}
_reg_add() {  # <id>
  local id="$1" name="${1%%@*}" ver path tmp
  ver="$(_dep_version_for "$name")"
  path="${BIONIC_TEST_STATE}/installed/${name}"
  mkdir -p "$path"
  _reg_init
  tmp="${REG}.tmp"
  jq --arg k "$id" --arg v "$ver" --arg p "$path" \
    '.plugins[$k] = [{"scope":"user","installPath":$p,"version":$v}]' "$REG" > "$tmp" && mv "$tmp" "$REG"
}
_reg_del() {  # <id>
  local id="$1" tmp
  _reg_init
  tmp="${REG}.tmp"
  jq --arg k "$id" 'del(.plugins[$k])' "$REG" > "$tmp" && mv "$tmp" "$REG"
}
_state_add() {  # <id>
  grep -q "^$1 " "$STATE_FILE" 2>/dev/null || printf '%s true\n' "$1" >> "$STATE_FILE"
}
_state_del() {  # <id>
  grep -v "^$1 " "$STATE_FILE" > "${STATE_FILE}.t" 2>/dev/null
  mv "${STATE_FILE}.t" "$STATE_FILE"
}
_install_one() {  # <id>
  _state_add "$1"; _reg_add "$1"
}
# Whatever is installed and is not bionic, once bionic is gone: the CLI's own
# notion of an orphaned auto-installed dependency.
_orphans() {
  grep -q '^bionic@' "$STATE_FILE" 2>/dev/null && return 0
  awk '{ print $1 }' "$STATE_FILE"
}

case "${1:-}" in
  plugin|plugins)
    case "${2:-}" in
      list)
        case " $* " in
          *" --json "*)
            sep=""; printf '['
            while read -r id en; do
              [ -n "$id" ] || continue
              printf '%s{"id":"%s","version":"1.0.0","scope":"user","enabled":%s}' "$sep" "$id" "$en"
              sep=","
            done < "$STATE_FILE"
            printf ']\n'
            ;;
          *)
            # THE STATE THIS SHIM COULD NOT REPORT until 1.4.4's fixit: a plugin the CLI
            # KNOWS and refuses to LOAD. `enabled` and `failed to load` are different
            # answers to different questions, and setup's load-state arm reads the second.
            # A machine is put into it by naming the id in ${BIONIC_TEST_STATE}/load-broken;
            # the block printed is the one epic-17 W5 F12 measured, character for character
            # (tests/fixtures/plugin-list-dep-broken.txt carries the same text).
            broken=""
            [ -f "${BIONIC_TEST_STATE}/load-broken" ] && read -r broken < "${BIONIC_TEST_STATE}/load-broken"
            printf 'Installed plugins:\n\n'
            while read -r id en; do
              [ -n "$id" ] || continue
              if [ -n "$broken" ] && [ "$id" = "$broken" ]; then
                printf '  ❯ %s\n    Version: 1.0.0\n    Scope: user\n    Status: ✘ failed to load\n    Error: Dependency "superpowers@bionic" is not installed — run `claude plugin install superpowers@bionic`, …\n\n' "$id"
                continue
              fi
              if [ "$en" = "true" ]; then st='✔ enabled'; else st='✘ not enabled'; fi
              printf '  ❯ %s\n    Version: 1.0.0\n    Scope: user\n    Status: %s\n\n' "$id" "$st"
            done < "$STATE_FILE"
            ;;
        esac
        exit 0 ;;
      install)
        id=""
        for a in "$@"; do case "$a" in *@*) id="$a"; break ;; esac; done
        [ -n "$id" ] || exit 1
        _install_one "$id"
        case "$id" in
          bionic@*)
            mk="${id#*@}"
            _install_one "superpowers@${mk}"
            _install_one "agent-skills@${mk}"
            ;;
        esac
        exit 0 ;;
      uninstall)
        id=""
        for a in "$@"; do case "$a" in *@*) id="$a"; break ;; esac; done
        [ -n "$id" ] || exit 1
        grep -q "^${id} " "$STATE_FILE" 2>/dev/null || exit 1
        _state_del "$id"; _reg_del "$id"
        exit 0 ;;
      enable)
        id=""
        for a in "$@"; do case "$a" in *@*) id="$a"; break ;; esac; done
        [ -n "$id" ] || exit 1
        awk -v id="$id" '{ if ($1 == id) print $1, "true"; else print }' "$STATE_FILE" > "${STATE_FILE}.t" \
          && mv "${STATE_FILE}.t" "$STATE_FILE"
        exit 0 ;;
      prune)
        case " $* " in
          *" --dry-run "*) _orphans; exit 0 ;;
        esac
        for id in $(_orphans); do _state_del "$id"; _reg_del "$id"; done
        exit 0 ;;
    esac
    exit 1 ;;
  mcp)
    case "${2:-}" in
      get)
        [ -n "${3:-}" ] || exit 1
        grep -qxF -- "$3" "$MCP_FILE" && exit 0
        exit 1 ;;
      add)
        [ -n "${3:-}" ] || exit 1
        grep -qxF -- "$3" "$MCP_FILE" || printf '%s\n' "$3" >> "$MCP_FILE"
        exit 0 ;;
      remove)
        [ -n "${3:-}" ] || exit 1
        grep -vxF -- "$3" "$MCP_FILE" > "${MCP_FILE}.t" 2>/dev/null
        mv "${MCP_FILE}.t" "$MCP_FILE"
        exit 0 ;;
    esac
    exit 0 ;;
esac
exit 0
CLAUDESHIM
chmod +x "${BIN}/claude"


fresh_home() {
  rm -rf "$HOME_FIX" "$STATE" "$TMPDIR_FIX"
  mkdir -p "$HOME_FIX" "$STATE" "$TMPDIR_FIX"
  : > "$CALLS"
}

# One env block for all three scripts; it overrides no root. `CLAUDE_PLUGIN_ROOT` and its BIONIC_ twin name the real
# payload. `SHELL` is set and `BIONIC_SHELL_RC` is not: pointing the door at a fixture path would test this block, not
# the resolution a real machine performs, and `env -i` makes `/bin/zsh` resolve `$HOME_FIX/.zshrc`.
run_payload() {  # <script> [args...] — stdin carries the answers
  local script="$1"; shift
  env -i \
    HOME="$HOME_FIX" \
    PATH="$BIN" \
    SHELL=/bin/zsh \
    TMPDIR="$TMPDIR_FIX" \
    BIONIC_TEST_CALLS="$CALLS" \
    BIONIC_TEST_STATE="$STATE" \
    BIONIC_TEST_BIN="$BIN" \
    BIONIC_TEST_SHIMSRC="$SHIMSRC" \
    BIONIC_TEST_PKG_MAP="$PKG_MAP" \
    BIONIC_PLUGIN_ROOT="${FH_PAYLOAD:-$PAYLOAD}" \
    CLAUDE_PLUGIN_ROOT="${FH_PAYLOAD:-$PAYLOAD}" \
    BIONIC_PLAYWRIGHT_CACHE="${HOME_FIX}/.cache/ms-playwright" \
    BIONIC_PNPM_STORE="${FH_PNPM_STORE:-}" \
    BIONIC_DOCTOR_PROBE_SECONDS=15 \
    bash "$script" "$@" 2>&1
}

YES="$(for _ in $(seq 1 80); do printf 'y\n'; done)"

RC_FILE_FIX="${HOME_FIX}/.zshrc"

# --- The verdict glyphs, read from doctor.sh. awk and sed are never asked to compare them: macOS awk compares multibyte
# glyphs byte-blind, which would make Group 4's rows vacuous.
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
DOCTOR_OK_GLYPH="$(const_from "$DOCTOR_SH" DOCTOR_OK)"   || DOCTOR_OK_GLYPH=""
DOCTOR_NIL_GLYPH="$(const_from "$DOCTOR_SH" DOCTOR_NIL)" || DOCTOR_NIL_GLYPH=""

# --- The rc item's extractors, reused from tests/rc-item.test.sh without variation; the marker literals are read from
# env.sh, never restated.
env_sh() {  # <function> [args...] — one env.sh call against the fixture machine
  env -i HOME="$HOME_FIX" PATH="$BIN" SHELL=/bin/zsh \
    bash -c '. "$1"; shift; "$@"' _ "${LIB_DIR}/env.sh" "$@" 2>/dev/null
}
env_sh_var() {  # <name> — the value of one variable env.sh defines
  env -i HOME="$HOME_FIX" PATH="$BIN" SHELL=/bin/zsh \
    bash -c '. "$1"; n="$2"; printf "%s" "${!n}"' _ "${LIB_DIR}/env.sh" "$1" 2>/dev/null
}
RC_START_LIT="$(env_sh_var RC_START)"
RC_END_LIT="$(env_sh_var RC_END)"
RC_PROXY_LINE="$(env_sh rc_default claude-proxy)"

# The lines BETWEEN bionic's markers, in order: a proxy line outside them is not bionic's.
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

count_lines_equal() {  # <file> <literal>
  local file="$1" want="$2" line n=0
  [ -f "$file" ] || { printf '0'; return 0; }
  while IFS= read -r line || [ -n "$line" ]; do
    [ "$line" = "$want" ] && n=$((n + 1))
  done < "$file"
  printf '%s' "$n"
}

# Does the SHELL agree the file is still a shell script — `ok`, or the parser's complaint. The real zsh, outside the
# fixture PATH.
zsh_syntax_rc() {  # <file>
  local out
  if out="$(zsh -n "$1" 2>&1)"; then printf 'ok'; else printf '%s' "${out:-nonzero}"; fi
}

plant_rc() {  # <file>
  cat > "$1" <<'RC'
# a line that was here before bionic
export EDITOR=vim
alias ll='ls -la'
RC
}


section "Group 1: preconditions"

expect_true "payload/scripts/setup.sh exists"  test -f "$SETUP_SH"
expect_true "payload/scripts/doctor.sh exists" test -f "$DOCTOR_SH"
expect_true "payload/scripts/remove.sh exists" test -f "$REMOVE_SH"
expect_true "the shipped ccstatusline layout exists" test -f "$CCSTATUSLINE_SHIPPED"

fresh_home
build_pkg_map
expect_true "the package→binary map was built from the dependency table" test -s "$PKG_MAP"
expect_eq "the map resolves brew:ripgrep to the name doctor probes" "rg" \
  "$(awk '$1 == "ripgrep" { print $2 }' "$PKG_MAP")"
expect_eq "the map resolves uv:notebooklm-py to the name doctor probes" "notebooklm" \
  "$(awk '$1 == "notebooklm-py" { print $2 }' "$PKG_MAP")"

expect_eq "the fixture HOME starts empty" "" \
  "$(find "$HOME_FIX" -mindepth 1 2>/dev/null)"

plant_rc "$RC_FILE_FIX"
cp "$RC_FILE_FIX" "$TMP/rc-planted.zshrc"
expect_eq "the planted shell rc is the only thing in the fixture HOME" \
  "$RC_FILE_FIX" "$(find "$HOME_FIX" -mindepth 1 2>/dev/null)"

expect_ne "env.sh names a start marker" "" "$RC_START_LIT"
expect_ne "env.sh names an end marker"  "" "$RC_END_LIT"
expect_ne "env.sh names a body for the claude-proxy item" "" "$RC_PROXY_LINE"

# The verdict glyphs, read from doctor.sh and proven present and different: an `env_row_state` whose three cases held
# one string would answer `yes` to every row.
expect_ne "doctor.sh's OK verdict glyph was read out of the script"  "" "$DOCTOR_OK_GLYPH"
expect_ne "doctor.sh's NIL verdict glyph was read out of the script" "" "$DOCTOR_NIL_GLYPH"
expect_ne "the OK and NIL verdict glyphs are different characters" \
  "$DOCTOR_OK_GLYPH" "$DOCTOR_NIL_GLYPH"

printf '%s\n' 'if [ 1 = 1 ]' > "$TMP/broken.zshrc"
expect_eq "zsh -n calls the planted rc well-formed" "ok" \
  "$(zsh_syntax_rc "$TMP/rc-planted.zshrc")"
expect_ne "zsh -n calls a deliberately broken rc broken" "ok" \
  "$(zsh_syntax_rc "$TMP/broken.zshrc")"

RC_BLOCK_BEFORE="$(rc_block_lines "$RC_FILE_FIX")"
RC_STARTS_BEFORE="$(count_lines_equal "$RC_FILE_FIX" "$RC_START_LIT")"


section "Group 2: setup --all on a pristine machine"

SETUP_OUT="$TMP/setup.txt"
printf '%s' "$YES" | run_payload "$SETUP_SH" --all > "$SETUP_OUT" 2>&1
SETUP_RC=$?

expect_eq "setup exits 0" "0" "$SETUP_RC"

expect_match "the plugin install reached the CLI" \
  '*plugin install bionic@bionic*' "$(cat "$CALLS")"
expect_match "the substrate install reached brew" '*brew install*' "$(cat "$CALLS")"


finish
