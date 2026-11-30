#!/bin/bash
# deps.sh — the dependency table: one row per thing bionic depends on, and what is true of it by declaration.
# plugin.json's `dependencies` renders the `core` rows; marketplace.json's url-sourced entries render the native rows
# bionic's own catalog serves. Machine facts are detect.sh's: `check_dep` returns raw fields, `detect_dep` formats.
#
# `class` is WHEN bionic installs a row:
#   core         the plugin dependencies bionic declares and the CLI installs.
#   basic        substrate: asked once at setup, never removed (bionic ensured it; it does not own it).
#   when-needed  one question the first time a route needs it; setup never asks. No row is one today.
#   extra        offered once at setup, default No. A route may still name it; lib/jit.sh offers it again at use.
# `kind` is HOW it installs, and what `install_dep` and `check_dep` dispatch on; `install_dep` refuses every
# `native` row, whose one installer is the CLI. `consumer` is the repo-relative doctrine file that uses the row, or
# `substrate` or `extra`.
#
# `install_dep` and `remove_dep` are the only mutating entry points, and neither mutates before an explicit answer on
# stdin. `remove_dep` acts only on what bionic can prove it installed: a native plugin registered under the row's own
# catalog, or a row the install record names. Every path comes from a variable with a live default, so a suite can
# point the library at a fixture tree.
#
# Sourced, never executed:  . "${CLAUDE_PLUGIN_ROOT}/scripts/lib/deps.sh"

# Roots are read at call time: a caller may source once and probe several.

_dep_claude_home()      { claude_home; }
_dep_settings_file()    { echo "${BIONIC_SETTINGS_FILE:-$(_dep_claude_home)/settings.json}"; }
_dep_installed_json()   { echo "${BIONIC_INSTALLED_PLUGINS_FILE:-$(_dep_claude_home)/plugins/installed_plugins.json}"; }

# The bootstrap takes no dirname or basename: it must load on a half-broken machine.
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need roots.sh plugin_root
# time.sh is a soft source: a copy of this file read away from its directory still loads.
bionic_need time.sh _time_epoch || :

_dep_ccstatusline_config_source() { echo "$(plugin_root)/ccstatusline/settings.json"; }
_dep_ccstatusline_config_target() { echo "${BIONIC_CCSTATUSLINE_CONFIG:-$HOME/.config/ccstatusline/settings.json}"; }
_dep_ccstatusline_config_dir() {
  local t; t="$(_dep_ccstatusline_config_target)"
  echo "${t%/*}"
}

# A layout at another schema version is installed: ccstatusline rewrites `.version` in place when it first renders.
# Without jq the files are compared byte for byte.
_dep_ccstatusline_layout_match() {  # <shipped> <installed>
  local a b
  [ -f "${1:-}" ] && [ -f "${2:-}" ] || return 1
  _dep_have jq || { diff -q "$1" "$2" >/dev/null 2>&1; return; }
  a="$(jq -S 'del(.version)' "$1" 2>/dev/null)" || return 1
  b="$(jq -S 'del(.version)' "$2" 2>/dev/null)" || return 1
  [ -n "$a" ] && [ "$a" = "$b" ]
}

_dep_known_marketplaces() { echo "${BIONIC_KNOWN_MARKETPLACES_FILE:-$(_dep_claude_home)/plugins/known_marketplaces.json}"; }
_dep_skills_dir()       { echo "$(_dep_claude_home)/skills"; }
_dep_playwright_cache() {
  if [ -n "${BIONIC_PLAYWRIGHT_CACHE:-}" ]; then echo "$BIONIC_PLAYWRIGHT_CACHE"; return; fi
  case "$(uname -s 2>/dev/null || echo Darwin)" in
    Linux) echo "$HOME/.cache/ms-playwright" ;;
    *)     echo "$HOME/Library/Caches/ms-playwright" ;;
  esac
}

# The excalidraw skill's uv project: where `pyproject.toml` and `uv.lock` are read. Empty when no plugin root
# resolves, which the probe reports as unknown, never as no.
_dep_excalidraw_refs() {
  if [ -n "${BIONIC_EXCALIDRAW_REFS:-}" ]; then echo "$BIONIC_EXCALIDRAW_REFS"; return; fi
  local root; root="$(plugin_root)"
  [ -n "$root" ] || { echo ""; return; }
  echo "${root}/skills/excalidraw-diagram/references"
}

# The venv's own path, under the XDG data dir: a plugin upgrade moves the project, never the venv.
_dep_excalidraw_venv_dir() {
  echo "${XDG_DATA_HOME:-$HOME/.local/share}/bionic/excalidraw-venv"
}

# The `uv.lock` hash the venv was synced against, beside the venv: `uv sync` owns everything inside it.
_dep_excalidraw_lock_hash_file() { echo "$(_dep_excalidraw_venv_dir).lock.sha256"; }

# sha256 by shasum (macOS) or sha256sum; this file does not source detect.sh. Empty when neither is on PATH, so a
# comparison can only mismatch.
_dep_sha256() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" 2>/dev/null | awk '{print $1}'
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" 2>/dev/null | awk '{print $1}'
  fi
}

# The permission mode setup offers to write, and the one value remove resets. A variable: remove.sh's standalone door
# keeps a copy.
BIONIC_DEFAULT_PERMISSION_MODE="auto"

BIONIC_PERMISSION_MODE_RC_NOTE='Remote Control sessions override this (Manual / Accept edits / Plan only).'

# Fields, in order:
#   name              what `check_dep` and `dep_field` key on and doctor prints: a command, a package or an MCP server.
#   class             core | basic | when-needed | extra
#   consumer          a repo-relative doctrine path that resolves, or `substrate` / `extra`.
#   mechanism         `scheme:target` (brew, brew-cask, npm, uv, pnpm, npx, github); a bare https git URL for a native
#                     row bionic's catalog serves; `marketplace:<catalog>#<repo>` for one another catalog serves.
#   constraint        a semver range, or `any`: declared unpinned.
#   kind              the `_dep_check_*` / `_dep_install_*` pair; `native` means the harness installs it.
#   removal_behavior  native-uninstall-offer | remove-on-consent | keep-shared
# A native entry's commit sha is not a column: marketplace.json states that supply-chain pin; `constraint` is the
# version claim doctor judges.

BIONIC_DEP_TABLE="$(cat <<'TABLE'
superpowers|core|skills/canonical-sdlc/SKILL.md|https://github.com/obra/superpowers.git|^6.3.0|native|native-uninstall-offer
agent-skills|core|skills/canonical-sdlc/SKILL.md|https://github.com/addyosmani/agent-skills.git|^0.6.0|native|native-uninstall-offer
git|basic|substrate|brew:git|any|brew-dep|keep-shared
node|basic|substrate|brew:node|any|brew-dep|keep-shared
pnpm|basic|substrate|brew:pnpm|any|brew-dep|keep-shared
gh|basic|substrate|brew:gh|any|brew-dep|keep-shared
jq|basic|substrate|brew:jq|any|brew-dep|keep-shared
rg|basic|substrate|brew:ripgrep|any|brew-dep|keep-shared
uv|basic|substrate|brew:uv|any|brew-dep|keep-shared
docker|basic|substrate|brew:docker|any|brew-dep|keep-shared
aws|basic|substrate|brew:awscli|any|brew-dep|keep-shared
perl|basic|substrate|brew:perl|any|brew-dep|keep-shared
impeccable|extra|skills/canonical-sdlc/SKILL.md|https://github.com/pbakaus/impeccable.git|^4.1.0|native|native-uninstall-offer
excalidraw-renderer|extra|payload/skills/excalidraw-diagram/SKILL.md|uv:sync|any|uv-project|remove-on-consent
@playwright/cli|extra|skills/browser-verify/SKILL.md|npm:@playwright/cli|any|npm-global|remove-on-consent
chrome-devtools|extra|skills/browser-verify/SKILL.md|npm:chrome-devtools-mcp@latest|any|mcp-server|remove-on-consent
playwright-chromium|extra|payload/skills/excalidraw-diagram/SKILL.md|npx:playwright@latest|any|playwright-browser|remove-on-consent
motion|extra|extra|pnpm:motion|any|pnpm-store|remove-on-consent
ccstatusline|extra|extra|npm:ccstatusline|any|statusline|remove-on-consent
notebooklm|extra|extra|uv:notebooklm-py|any|uv-tool|remove-on-consent
context7|extra|extra|npm:@upstash/context7-mcp@latest|any|mcp-server|remove-on-consent
@pencil.dev/cli|extra|extra|npm:@pencil.dev/cli|any|npm-global|remove-on-consent
humanizer|extra|extra|github:blader/humanizer|any|github-skill|remove-on-consent
document-skills|extra|extra|marketplace:anthropic-agent-skills#anthropics/skills|any|native|native-uninstall-offer
example-skills|extra|extra|marketplace:anthropic-agent-skills#anthropics/skills|any|native|native-uninstall-offer
TABLE
)"

# `uv:sync` names an operation on the plugin's own project, not a package: `_dep_locator_target` yields `sync`, the
# subcommand the argv runs, and `_dep_excalidraw_refs` gives the directory.

dep_names() { printf '%s\n' "$BIONIC_DEP_TABLE" | while IFS='|' read -r n _; do [ -n "$n" ] && echo "$n"; done; }

dep_names_class() {  # <core|basic|when-needed|extra>
  local want="${1:-}"
  printf '%s\n' "$BIONIC_DEP_TABLE" | while IFS='|' read -r n class _; do
    [ -n "$n" ] && [ "$class" = "$want" ] && echo "$n"
  done
  return 0
}

dep_names_kind() {  # <native|brew-dep|npm-global|…>
  local want="${1:-}"
  printf '%s\n' "$BIONIC_DEP_TABLE" | while IFS='|' read -r n _ _ _ _ kind _; do
    [ -n "$n" ] && [ "$kind" = "$want" ] && echo "$n"
  done
  return 0
}

dep_row() {  # <name> — the whole row, verbatim. Non-zero if there is no such row.
  local want="${1:-}" line
  while IFS= read -r line; do
    case "$line" in "${want}|"*) echo "$line"; return 0 ;; esac
  done <<< "$BIONIC_DEP_TABLE"
  return 1
}

dep_field() {  # <name> <field>
  local name="${1:-}" field="${2:-}" row
  local f_name f_class f_consumer f_mech f_con f_kind f_rem
  row="$(dep_row "$name")" || { echo "deps.sh: no such dependency: ${name}" >&2; return 1; }
  IFS='|' read -r f_name f_class f_consumer f_mech f_con f_kind f_rem <<< "$row"
  case "$field" in
    name)                printf '%s\n' "$f_name" ;;
    class)               printf '%s\n' "$f_class" ;;
    consumer)            printf '%s\n' "$f_consumer" ;;
    mechanism|source_url)          printf '%s\n' "$f_mech" ;;
    constraint)          printf '%s\n' "$f_con" ;;
    kind|install_fn_or_check)      printf '%s\n' "$f_kind" ;;
    removal_behavior)    printf '%s\n' "$f_rem" ;;
    # Derived, never stored; detect.sh's fact line is its one reader.
    lane)
      if [ "$f_class" = "core" ]; then printf '3a\n'
      elif [ "$f_kind" != "native" ]; then printf '3b\n'
      else printf 'none\n'; fi ;;
    *) echo "deps.sh: no such field: ${field}" >&2; return 1 ;;
  esac
}

# A `marketplace:` mechanism names the catalog; any other native row is bionic's. Non-zero for a row that is not
# native, never a default, so no brew row claims a catalog.
dep_marketplace() {  # <name> -> the catalog the CLI installs this row from
  local name="${1:-}" mech target
  [ "$(dep_field "$name" kind 2>/dev/null)" = "native" ] || return 1
  mech="$(dep_field "$name" mechanism)" || return 1
  case "$mech" in
    marketplace:*) target="${mech#marketplace:}"; printf '%s\n' "${target%%#*}" ;;
    *)             printf '%s\n' "${BIONIC_DEP_MARKETPLACE:-bionic}" ;;
  esac
}

# The repo spec `claude plugin marketplace add` takes for a row of another catalog. Non-zero for bionic's own rows:
# that catalog is registered before any of this runs.
dep_marketplace_source() {  # <name>
  local name="${1:-}" mech target
  mech="$(dep_field "$name" mechanism 2>/dev/null)" || return 1
  case "$mech" in
    marketplace:*)
      target="${mech#marketplace:}"
      case "$target" in *#*) printf '%s\n' "${target#*#}" ;; *) return 1 ;; esac ;;
    *) return 1 ;;
  esac
}

# The one composition of bionic's id; doctor.sh and setup.sh read it. `BIONIC_PLUGIN_ID` names the whole id,
# `BIONIC_DEP_MARKETPLACE` the catalog; an empty value falls back as an unset one does.
dep_plugin_id() {  # -> the <name>@<catalog> id this machine knows bionic by
  echo "${BIONIC_PLUGIN_ID:-bionic@${BIONIC_DEP_MARKETPLACE:-bionic}}"
}

# A missing core dependency is the CLI's to repair. Re-running bionic's install re-resolves every declared dependency
# and registers it as bionic's (`"auto": true`), the shape remove's teardown reads; installing the dependency directly
# registers it as the user's, and `claude plugin update` repairs nothing.
dep_core_repair_route() {  # -> the command that re-resolves bionic's declared dependencies
  echo "claude plugin install $(dep_plugin_id)"
}

# Enough semver for the ranges the table declares: a range shape it does not know is `unknown`, never satisfied.

_dep_semver_cmp() {  # <a> <b> -> echoes -1 | 0 | 1  (prerelease tags ignored)
  local a="${1%%-*}" b="${2%%-*}" i av bv
  local -a A B
  IFS='.' read -r -a A <<< "$a"
  IFS='.' read -r -a B <<< "$b"
  for i in 0 1 2; do
    av="${A[i]:-0}"; bv="${B[i]:-0}"
    av="${av//[!0-9]/}"; bv="${bv//[!0-9]/}"
    av="${av:-0}"; bv="${bv:-0}"
    if [ "$av" -lt "$bv" ]; then echo -1; return 0; fi
    if [ "$av" -gt "$bv" ]; then echo 1; return 0; fi
  done
  echo 0
}

_dep_is_semver() { [[ "${1:-}" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?([-+].*)?$ ]]; }

dep_constraint_verdict() {  # <constraint> <version> -> ok | violation | unknown
  local c="${1:-}" v="${2:-}" base cmp upper
  # `any` first: an unpinned range is never violated, even by an unreadable version.
  [ "$c" = "any" ] && { echo ok; return 0; }
  { [ -z "$v" ] || [ "$v" = "unknown" ]; } && { echo unknown; return 0; }
  _dep_is_semver "$v" || { echo unknown; return 0; }

  case "$c" in
    '^'*)
      base="${c#^}"; _dep_is_semver "$base" || { echo unknown; return 0; }
      [ "$(_dep_semver_cmp "$v" "$base")" = "-1" ] && { echo violation; return 0; }
      # npm's caret fixes the leftmost non-zero component: ^0.6.0 admits 0.6.x only.
      # Declared apart from the assignments: in `local a=.. b=$a`, b does not see a.
      local maj min rest
      maj="${base%%.*}"; rest="${base#*.}"; min="${rest%%.*}"
      if [ "${maj//[!0-9]/}" = "0" ]; then upper="0.$((${min//[!0-9]/} + 1)).0"
      else upper="$((${maj//[!0-9]/} + 1)).0.0"; fi
      [ "$(_dep_semver_cmp "$v" "$upper")" = "-1" ] && echo ok || echo violation
      ;;
    '~'*)
      base="${c#\~}"; _dep_is_semver "$base" || { echo unknown; return 0; }
      [ "$(_dep_semver_cmp "$v" "$base")" = "-1" ] && { echo violation; return 0; }
      local tmaj tmin trest
      tmaj="${base%%.*}"; trest="${base#*.}"; tmin="${trest%%.*}"
      upper="${tmaj}.$((${tmin//[!0-9]/} + 1)).0"
      [ "$(_dep_semver_cmp "$v" "$upper")" = "-1" ] && echo ok || echo violation
      ;;
    '>='*)
      base="${c#>=}"; _dep_is_semver "$base" || { echo unknown; return 0; }
      cmp="$(_dep_semver_cmp "$v" "$base")"
      [ "$cmp" = "-1" ] && echo violation || echo ok
      ;;
    *)
      if _dep_is_semver "$c"; then
        [ "$(_dep_semver_cmp "$v" "$c")" = "0" ] && echo ok || echo violation
      else
        echo unknown
      fi
      ;;
  esac
  return 0
}

_dep_locator_target() {  # brew:ripgrep -> ripgrep ; https://... -> unchanged
  local loc="${1:-}"
  case "$loc" in
    http://*|https://*) printf '%s\n' "$loc" ;;
    *:*)                printf '%s\n' "${loc#*:}" ;;
    *)                  printf '%s\n' "$loc" ;;
  esac
}

# An npm target without its `@version`: the install takes the pinned form, a recorded command must be executable.
# A leading `@` is a scope and stays.
_dep_pkg_unversioned() {  # ccstatusline@2.2.29 -> ccstatusline ; @scope/x@1 -> @scope/x
  local pkg="${1:-}" lead="" rest="${1:-}"
  case "$pkg" in @*) lead="@"; rest="${pkg#@}" ;; esac
  printf '%s%s\n' "$lead" "${rest%%@*}"
}

# Split on commas under `set -f`: unquoted, `set -- $names` globs against the caller's $PWD and can delete the
# owner's own file.
_dep_rm_named_files() {  # <dir> <comma-separated-names> -> echoes the count actually removed
  local dir="${1:-}" names="${2:-}" name removed=0 ifs_save noglob_was_on=no
  ifs_save="$IFS"
  # `set -f` is restored to the caller's state, not turned off.
  case $- in *f*) noglob_was_on=yes ;; esac
  set -f
  IFS=','
  # shellcheck disable=SC2086  # the split IS the point, on a list this script's own library built
  set -- $names
  IFS="$ifs_save"
  [ "$noglob_was_on" = yes ] || set +f
  for name in "$@"; do
    [ -n "$name" ] || continue
    [ -f "${dir}/${name}" ] || continue
    rm -f "${dir}/${name}" 2>/dev/null && removed=$((removed + 1))
  done
  echo "$removed"
}

_dep_have() { command -v "${1:-}" >/dev/null 2>&1; }

# The first semver-looking token of a `--version` line, whatever surrounds it.
_dep_version_from_probe() {  # <argv...>
  local out
  out="$("$@" 2>/dev/null | head -3)" || true
  [ -n "$out" ] || { echo unknown; return 0; }
  local tok
  tok="$(printf '%s\n' "$out" | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -1)"
  echo "${tok:-unknown}"
}

# The version an `npx <pkg>@latest` row runs: the newest package.json under npm's `_npx` cache. A read of the disk
# only, since doctor is offline; no entry is `unknown`.
dep_npx_version() {  # <package-name> -> the cached version, or `unknown`
  local pkg="${1:-}" root newest="" pj ver
  [ -n "$pkg" ] || { echo unknown; return 0; }
  # `@latest` and friends are part of the install request, never of the path.
  case "$pkg" in
    @*/*) pkg="${pkg%@*}" ;;   # a scoped name keeps its leading @
    *@*)  pkg="${pkg%@*}" ;;
  esac
  root="${BIONIC_NPX_CACHE:-$HOME/.npm/_npx}"
  [ -d "$root" ] || { echo unknown; return 0; }
  for pj in "$root"/*/node_modules/"$pkg"/package.json; do
    [ -f "$pj" ] || continue
    if [ -z "$newest" ] || [ "$pj" -nt "$newest" ]; then newest="$pj"; fi
  done
  [ -n "$newest" ] || { echo unknown; return 0; }
  if _dep_have jq; then
    ver="$(jq -r '.version // ""' "$newest" 2>/dev/null)"
  else
    ver="$(grep -oE '"version"[[:space:]]*:[[:space:]]*"[^"]+"' "$newest" 2>/dev/null \
           | head -1 | grep -oE '"[^"]+"$' | tr -d '"')"
  fi
  echo "${ver:-unknown}"
}

# Each probe prints `<present>|<version>`, present yes | no | unknown. A probe answers "is it in the state setup
# leaves it in", never "is it registered"; `unknown` only where no presence surface can be read, since `no` there is
# a confident wrong answer.

_dep_check_native() {  # native kind: the harness's own install registry
  local name="$1" file ver
  file="$(_dep_installed_json)"
  _dep_have jq || { echo "unknown|unknown"; return 0; }
  [ -f "$file" ] || { echo "no|unknown"; return 0; }
  # Matched on the name half of `name@catalog`, so a re-pointed catalog still matches.
  ver="$(jq -r --arg n "$name" '
      [ (.plugins // {}) | to_entries[]
        | select((.key | split("@")[0]) == $n)
        | .value[0].version // "unknown" ] | first // "absent"' "$file" 2>/dev/null)"
  case "$ver" in
    absent|null|"") echo "no|unknown" ;;
    *)              echo "yes|${ver}" ;;
  esac
}

_dep_check_brew_dep() {  # presence is the binary on PATH, exactly as bootstrap checks it
  local name="$1"
  if _dep_have "$name"; then echo "yes|$(_dep_version_from_probe "$name" --version)"; else echo "no|unknown"; fi
}
_dep_check_brew_cask() { _dep_check_brew_dep "$@"; }

# The CLI on PATH; for notebooklm also the SKILL.md `notebooklm skill install` writes, which the binary does not prove.
_dep_check_uv_tool() {
  local name="$1" raw present version
  raw="$(_dep_check_brew_dep "$name")"
  present="${raw%%|*}"; version="${raw##*|}"
  if [ "$name" = "notebooklm" ] && [ "$present" = "yes" ]; then
    [ -f "$(_dep_claude_home)/skills/notebooklm/SKILL.md" ] || present=no
  fi
  printf '%s|%s\n' "$present" "$version"
}

_dep_check_npm_global() {  # the PACKAGE is the probe target, not a binary name
  local name="$1" pkg out
  pkg="$(_dep_locator_target "$(dep_field "$name" source_url)")"
  _dep_have npm || { echo "unknown|unknown"; return 0; }
  out="$(npm list -g --depth=0 "$pkg" 2>/dev/null)" || { echo "no|unknown"; return 0; }
  local ver
  ver="$(printf '%s\n' "$out" | grep -oE "@[0-9]+\.[0-9]+\.[0-9]+" | tail -1)"
  ver="${ver#@}"
  echo "yes|${ver:-unknown}"
}

_dep_check_mcp_server() {
  local name="$1"
  _dep_have claude || { echo "unknown|unknown"; return 0; }
  if claude mcp get "$name" >/dev/null 2>&1; then echo "yes|unknown"; else echo "no|unknown"; fi
}

# The store's index.db names each cached `<name>@<version>`: present when the name begins an entry (at a string's
# start or after a byte no package name holds, so `framer-motion` is not motion), matched literally; the newest
# version rides along. `unknown` only when pnpm or the store cannot be found.
_dep_check_pnpm_store() {
  local name="$1" store idx ver ere
  _dep_have pnpm || { echo "unknown|unknown"; return 0; }
  store="${BIONIC_PNPM_STORE:-$(pnpm store path 2>/dev/null)}"
  idx="${store}/index.db"
  [ -n "$store" ] && [ -f "$idx" ] || { echo "unknown|unknown"; return 0; }
  ere="$(printf '%s' "$name" | sed 's/[][\.*^$+?(){}|]/\\&/g')"
  ver="$(/usr/bin/strings "$idx" 2>/dev/null \
         | LC_ALL=C /usr/bin/grep -oE "(^|[^A-Za-z0-9@/_.-])${ere}@[0-9][0-9A-Za-z.+-]*" \
         | sed 's/.*@//' | sort -V | tail -1)"
  if [ -n "$ver" ]; then echo "yes|${ver}"; else echo "no|unknown"; fi
}

# A filesystem probe, never a `--dry-run`: doctor is offline. It proves some completed chromium build exists, not a
# project's pinned one.
_dep_check_playwright_browser() {
  local cache marker
  cache="$(_dep_playwright_cache)"
  [ -d "$cache" ] || { echo "no|unknown"; return 0; }
  for marker in "$cache"/chromium-*/INSTALLATION_COMPLETE; do
    [ -f "$marker" ] || continue
    local dir="${marker%/INSTALLATION_COMPLETE}"
    echo "yes|${dir##*chromium-}"
    return 0
  done
  echo "no|unknown"
}

# The venv `uv sync` leaves, at its own path; `refs` is read only for the shipped `uv.lock`. The version is the
# playwright the sync pinned. `unknown` when no plugin root locates the project. `stale` when the hash recorded beside
# the venv differs from the shipped lock's, so setup re-syncs rather than offering an install; no hash file or no
# shipped lock reads `yes`.
_dep_check_uv_project() {
  local refs venv ver shipped_lock hash_file current_hash stored_hash
  refs="$(_dep_excalidraw_refs)"
  [ -n "$refs" ] || { echo "unknown|unknown"; return 0; }
  venv="$(_dep_excalidraw_venv_dir)"
  [ -x "${venv}/bin/python" ] || { echo "no|unknown"; return 0; }
  ver="$(cat "${venv}"/lib/python*/site-packages/playwright-*.dist-info/METADATA 2>/dev/null \
         | /usr/bin/grep -m1 '^Version:' | sed 's/^Version:[[:space:]]*//' | tr -d '[:space:]')"
  ver="${ver:-unknown}"

  shipped_lock="${refs}/uv.lock"
  hash_file="$(_dep_excalidraw_lock_hash_file)"
  if [ -f "$shipped_lock" ] && [ -f "$hash_file" ]; then
    current_hash="$(_dep_sha256 "$shipped_lock")"
    stored_hash="$(cat "$hash_file" 2>/dev/null)"
    if [ -n "$current_hash" ] && [ "$current_hash" != "$stored_hash" ]; then
      echo "stale|${ver}"
      return 0
    fi
  fi
  echo "yes|${ver}"
}

# Present when SKILL.md is readable, not when a directory of the name exists: an interrupted clone leaves one. A
# cloned skill has no version to read.
_dep_check_github_skill() {
  local name="$1"
  if [ -f "$(_dep_skills_dir)/${name}/SKILL.md" ]; then echo "yes|unknown"; else echo "no|unknown"; fi
}

# `yes` only when all three hold: the npm binary installed, a recorded command naming ccstatusline that is not the
# `npx ` form (it resolves the registry on every render), and the layout in place. Otherwise the second field names
# the missing parts, plus-joined. An npm that cannot be read is not a missing binary.
_dep_check_statusline() {
  local name="${1:-ccstatusline}" settings cmd bin missing=""
  local cmd_ok=no cfg_ok=no bin_ok=yes
  settings="$(_dep_settings_file)"
  _dep_have jq || { echo "unknown|unknown"; return 0; }
  if [ -f "$settings" ]; then
    cmd="$(jq -r '.statusLine?.command? // "" | tostring' "$settings" 2>/dev/null)"
    case "$cmd" in
      "npx "*)        cmd_ok=no ;;
      *ccstatusline*) cmd_ok=yes ;;
    esac
  fi
  _dep_ccstatusline_layout_match "$(_dep_ccstatusline_config_source)" "$(_dep_ccstatusline_config_target)" \
    && cfg_ok=yes
  bin="$(_dep_check_npm_global "$name")"
  [ "${bin%%|*}" = "no" ] && bin_ok=no

  [ "$bin_ok" = "yes" ] || missing="binary"
  [ "$cmd_ok" = "yes" ] || missing="${missing:+${missing}+}command"
  [ "$cfg_ok" = "yes" ] || missing="${missing:+${missing}+}config"
  if [ -z "$missing" ]; then echo "yes|ok"; else echo "no|${missing}-missing"; fi
}

check_dep() {  # <name> -> present=<yes|no|unknown>|version=<v|unknown>|verdict=<ok|violation|unknown>
  local name="${1:-}" mech constraint raw present version verdict
  mech="$(dep_field "$name" install_fn_or_check)" || return 1
  constraint="$(dep_field "$name" constraint)"

  case "$mech" in
    native)             raw="$(_dep_check_native "$name")" ;;
    brew-dep)           raw="$(_dep_check_brew_dep "$name")" ;;
    brew-cask)          raw="$(_dep_check_brew_cask "$name")" ;;
    npm-global)         raw="$(_dep_check_npm_global "$name")" ;;
    uv-tool)            raw="$(_dep_check_uv_tool "$name")" ;;
    pnpm-store)         raw="$(_dep_check_pnpm_store "$name")" ;;
    mcp-server)         raw="$(_dep_check_mcp_server "$name")" ;;
    playwright-browser) raw="$(_dep_check_playwright_browser "$name")" ;;
    uv-project)         raw="$(_dep_check_uv_project "$name")" ;;
    github-skill)       raw="$(_dep_check_github_skill "$name")" ;;
    statusline)         raw="$(_dep_check_statusline "$name")" ;;
    *)                  raw="unknown|unknown" ;;
  esac

  present="${raw%%|*}"; version="${raw##*|}"

  # Nothing installed, nothing to judge: `unknown`, not `ok`.
  if [ "$present" != "yes" ]; then
    verdict=unknown
  else
    verdict="$(dep_constraint_verdict "$constraint" "$version")"
  fi
  echo "present=${present}|version=${version}|verdict=${verdict}"
}

# The caller sets `BIONIC_DEP_INDENT` to its own block's depth.
_dep_indent() { printf '%s' "${BIONIC_DEP_INDENT:-  }"; }

_dep_consent() {  # <prompt> -> 0 yes, 1 an explicit no, 2 EOF (nobody there to ask)
  local prompt="$1" answer=""
  # `setup --all` and `remove --all` have printed this item and taken one `y`. Each script zeroes both names before
  # it asks anything, so the only writer of a 1 is its own `--all`.
  if [ "${SETUP_ALL:-0}" = "1" ] || [ "${RM_ALL:-0}" = "1" ]; then return 0; fi
  printf '%s [y/N] ' "$prompt"
  IFS= read -r answer || { echo ""; return 2; }
  echo ""
  case "$answer" in y|Y|yes|YES|Yes) return 0 ;; *) return 1 ;; esac
}

# EOF is not a decline: nobody was there to answer.
_dep_not_asked() {  # <name> — <name> stays absent, not asked
  printf '%snot asked — %s stays absent.\n' "$(_dep_indent)" "$1"
}

_dep_not_asked_left() {  # <name> — <name> left in place, not asked
  printf '%snot asked — %s left in place.\n' "$(_dep_indent)" "$1"
}

# The install record: what `remove_dep` acts on, since a package looks the same whoever installed it. One line per
# install, appended by `install_dep` after its command exits 0, never on a decline:
#
#   <row name>  <kind>  <ISO-UTC>  <bionic version>      (tab-separated)
#
# A name's newest line is the one read; only `dep_record_drop` rewrites the file. A native plugin gets no line: the
# CLI's registry proves it. Keyed by `CLAUDE_CONFIG_DIR` like the other user-level stores, not `claude_home`.
dep_record_file() { printf '%s/bionic/installed\n' "${CLAUDE_CONFIG_DIR:-$HOME/.claude}"; }

# Read without jq, so the record is written on a machine that has none.
_dep_bionic_version() {
  local v
  v="$(grep -oE '"version"[[:space:]]*:[[:space:]]*"[^"]+"' "$(plugin_root)/.claude-plugin/plugin.json" 2>/dev/null \
       | head -1 | grep -oE '"[^"]+"$' | tr -d '"')"
  printf '%s\n' "${v:-unknown}"
}

dep_record_add() {  # <name> — one line, appended in a single write
  local name="${1:-}" file kind
  [ -n "$name" ] || return 1
  kind="$(dep_field "$name" kind)" || return 1
  file="$(dep_record_file)"
  mkdir -p "${file%/*}" 2>/dev/null || return 1
  printf '%s\t%s\t%s\t%s\n' "$name" "$kind" "$(iso_now)" "$(_dep_bionic_version)" \
    >> "$file" 2>/dev/null
}

# The kind on <name>'s newest line; status 1, and nothing printed, when no line names it.
dep_record_kind() {  # <name>
  local want="${1:-}" file n k rest found=""
  file="$(dep_record_file)"
  [ -n "$want" ] && [ -f "$file" ] || return 1
  while IFS=$'\t' read -r n k rest || [ -n "$n" ]; do
    [ "$n" = "$want" ] && [ -n "$k" ] && found="$k"
  done < "$file"
  [ -n "$found" ] || return 1
  printf '%s\n' "$found"
}

# Each recorded name once, as its newest line, in the order those lines were
# written: `<name>\t<kind>\t<at>\t<version>`. What doctor prints.
dep_record_rows() {
  local file i j n
  local -a names=() lines=()
  file="$(dep_record_file)"
  [ -f "$file" ] || return 0
  while IFS= read -r n || [ -n "$n" ]; do
    [ -n "${n%%$'\t'*}" ] || continue
    names+=("${n%%$'\t'*}"); lines+=("$n")
  done < "$file"
  for ((i = 0; i < ${#lines[@]}; i++)); do
    for ((j = i + 1; j < ${#lines[@]}; j++)); do
      [ "${names[$j]}" = "${names[$i]}" ] && continue 2
    done
    printf '%s\n' "${lines[$i]}"
  done
}

# Every line for <name> taken out, the rest kept in order; through a temp file
# beside the record and a rename, so a reader never sees half a file.
dep_record_drop() {  # <name>
  local want="${1:-}" file tmp line
  file="$(dep_record_file)"
  [ -n "$want" ] || return 1
  [ -f "$file" ] || return 0
  tmp="$(mktemp "${file}.XXXXXX")" || return 1
  while IFS= read -r line || [ -n "$line" ]; do
    [ "${line%%$'\t'*}" = "$want" ] || printf '%s\n' "$line"
  done < "$file" > "$tmp" && mv "$tmp" "$file" && return 0
  rm -f "$tmp"
  return 1
}

# The argv a mechanism runs: printed before the question and run after it, from the same source.
_dep_install_argv() {  # <name> — one token per line
  local name="$1" mech target
  mech="$(dep_field "$name" install_fn_or_check)" || return 1
  target="$(_dep_locator_target "$(dep_field "$name" source_url)")"
  case "$mech" in
    brew-dep)           printf '%s\n' brew install "$target" --quiet ;;
    brew-cask)          printf '%s\n' brew install --cask "$target" --quiet ;;
    npm-global)         printf '%s\n' npm install -g "$target" --silent ;;
    uv-tool)            printf '%s\n' uv tool install "$target" --quiet ;;
    pnpm-store)         printf '%s\n' pnpm store add "${target}@latest" ;;
    mcp-server)         printf '%s\n' claude mcp add "$name" -s user -- npx -y "$target" ;;
    playwright-browser) printf '%s\n' npx --yes "$target" install chromium ;;
    # `--project`, not a `cd`: install_dep execs an argv. No project directory, no argv.
    uv-project)
      local refs; refs="$(_dep_excalidraw_refs)"
      [ -n "$refs" ] || return 1
      printf '%s\n' uv "$target" --project "$refs" ;;
    # One clone into the destination, so the plan printed is the command run.
    github-skill)       printf '%s\n' git clone --depth 1 "https://github.com/${target}.git" "$(_dep_skills_dir)/${name}" ;;
    statusline)         return 1 ;;  # not an argv — see _dep_install_statusline
    *)                  return 1 ;;
  esac
}

# Writers publish onto a symlink chain's final target, so a file a dotfiles repo links survives as a link (`mv` onto
# the link would replace it). No realpath or `readlink -f` (absent on macOS): one hop at a time, a relative target read
# against the link's directory, at most 40. Without readlink the path is returned as given. hooks.sh and remove.sh
# carry the same body, since each is sourced alone.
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

# The one jq writer, for settings.json and the plugin registry: through a temp file and a rename, onto the link's
# target. The target's mode (`stat -L`, BSD or GNU) is set on the temp under `umask 077` before the `mv`, so the
# rewrite is never wider than the file it replaces; a stale temp is removed, since `>` keeps its mode. With no `stat`
# the write still lands, which is why the guard is `-z … ||` inside one `&&` chain.
_dep_settings_write_jq() {  # <settings-file> <jq-program> [jq-arg...]
  local settings="${1:-}" program="${2:-}"
  shift 2 || return 1
  local tmp mode
  settings="$(bionic_link_target "$settings")"
  tmp="${settings}.bionic.tmp"
  mode="$(stat -L -f '%Lp' "$settings" 2>/dev/null || stat -L -c '%a' "$settings" 2>/dev/null)"
  [ -e "$settings" ] || mode=""
  rm -f "$tmp"
  if (umask 077; jq "$@" "$program" "$settings" > "$tmp") \
     && { [ -z "$mode" ] || chmod "$mode" "$tmp"; } \
     && mv "$tmp" "$settings"; then
    return 0
  fi
  rm -f "$tmp"
  return 1
}

# The permission allow-list block bionic no longer writes; setup and remove each offer to strip it, consented. The
# sentinels are the old spelling verbatim. remove.sh's standalone door carries its own copy of both and the program.
BIONIC_PERMISSION_BLOCK_BEGIN_PREFIX='Bash(: bionic-profile-begin version='
BIONIC_PERMISSION_BLOCK_END='Bash(: bionic-profile-end)'

# Removes the block, inclusive, and the containers the old apply created and left empty; rules outside it stay.
BIONIC_PERMISSION_BLOCK_STRIP_JQ='
  if (.permissions | type) != "object" then .
  elif (.permissions.allow | type) != "array" then .
  else
    .permissions.allow as $a
    | ($a | map(type == "string" and startswith("'"${BIONIC_PERMISSION_BLOCK_BEGIN_PREFIX}"'")) | index(true)) as $b
    | ($a | map(. == "'"${BIONIC_PERMISSION_BLOCK_END}"'") | index(true)) as $e
    | if $b == null or $e == null or $e < $b then .
      else .permissions.allow = ($a[0:$b] + $a[$e+1:]) end
  end
  | if (.permissions | type) == "object"
       and (.permissions.allow | type) == "array"
       and (.permissions.allow | length) == 0
    then del(.permissions.allow) else . end
  | if (.permissions | type) == "object" and (.permissions | length) == 0
    then del(.permissions) else . end
'

# Read textually, so it answers without jq; the strip refuses without jq.
bionic_has_permission_block() {  # [settings-file]
  local settings="${1:-$(_dep_settings_file)}"
  [ -f "$settings" ] || return 1
  grep -qF "$BIONIC_PERMISSION_BLOCK_BEGIN_PREFIX" "$settings" 2>/dev/null
}

# No consent here: it removes only bionic's block, and the caller owns the question. No block, no write.
bionic_strip_permission_block() {  # [settings-file]
  local settings="${1:-$(_dep_settings_file)}"
  bionic_has_permission_block "$settings" || return 0
  _dep_have jq || return 1
  _dep_settings_write_jq "$settings" "$BIONIC_PERMISSION_BLOCK_STRIP_JQ"
}

# Installs ccstatusline with npm and records its bare name as `.statusLine.command`, merged so the object's other keys
# stay, so a render execs it with no registry lookup; then copies the shipped layout unless it already matches. The
# locator is unpinned: the layout match ignores `.version`.
_dep_install_statusline() {
  local settings pkg cmd source target
  settings="$(_dep_settings_file)"
  pkg="$(_dep_locator_target "$(dep_field ccstatusline source_url)")"
  cmd="$(_dep_pkg_unversioned "$pkg")"
  _dep_have jq  || { echo "$(_dep_indent)jq is not installed — cannot edit ${settings}" >&2; return 1; }
  _dep_have npm || { echo "$(_dep_indent)npm is not installed — cannot install ${pkg}" >&2; return 1; }
  npm install -g "$pkg" --silent || { echo "$(_dep_indent)npm install -g ${pkg} failed" >&2; return 1; }
  # Not under `umask 077`: a file that does not exist yet has no mode the user chose.
  [ -f "$settings" ] || echo '{}' > "$settings"
  _dep_settings_write_jq "$settings" \
    '.statusLine = ((.statusLine // {}) + {"type": "command", "command": $c})' \
    --arg c "$cmd" || return 1

  source="$(_dep_ccstatusline_config_source)"
  target="$(_dep_ccstatusline_config_target)"
  if [ ! -f "$source" ]; then
    echo "$(_dep_indent)shipped ccstatusline layout missing at ${source} — the statusline command is set but its config was not copied." >&2
    return 1
  fi
  _dep_ccstatusline_layout_match "$source" "$target" && return 0
  mkdir -p "$(_dep_ccstatusline_config_dir)" && cp "$source" "$target"
}

install_dep() {  # <name>
  local name="${1:-}" kind plan line
  local -a argv=()
  kind="$(dep_field "$name" kind)" || return 1

  if [ "$kind" = "native" ]; then
    echo "deps.sh: ${name} is installed by the plugin harness; there is no second installer." >&2
    return 1
  fi

  if [ "$(dep_field "$name" install_fn_or_check)" = "statusline" ]; then
    # One question covers both halves, so a differing layout already there is named in the plan.
    local cfg_source cfg_target cfg_note=""
    cfg_source="$(_dep_ccstatusline_config_source)"
    cfg_target="$(_dep_ccstatusline_config_target)"
    if [ -f "$cfg_target" ] && ! _dep_ccstatusline_layout_match "$cfg_source" "$cfg_target"; then
      cfg_note=" (a config file already there differs from the shipped layout and would be overwritten)"
    fi
    # Under a pin the package installed and the command recorded differ; the plan names each.
    local sl_pkg; sl_pkg="$(_dep_locator_target "$(dep_field "$name" source_url)")"
    plan="npm install -g ${sl_pkg}, record '$(_dep_pkg_unversioned "$sl_pkg")' as the statusline in $(_dep_settings_file), and copy ${cfg_source} to ${cfg_target}${cfg_note}"
  else
    while IFS= read -r line; do argv+=("$line"); done < <(_dep_install_argv "$name") || true
    [ "${#argv[@]}" -gt 0 ] || { echo "deps.sh: no install mechanism for ${name}" >&2; return 1; }
    # Joined with a space whatever IFS the caller left.
    plan="$(printf '%s ' "${argv[@]}")"; plan="${plan% }"
    # notebooklm's second half is named in the plan, never run behind it.
    [ "$name" = "notebooklm" ] && plan="${plan} && notebooklm skill install"
  fi

  # Under --all the page has already named this item.
  [ "${SETUP_ALL:-0}" = "1" ] || [ "${RM_ALL:-0}" = "1" ] || \
    echo "$(_dep_indent)${name} — not installed; bionic would run: ${plan}"
  _dep_consent "$(_dep_indent)Install ${name} now?"
  case $? in
    0) ;;
    2) _dep_not_asked "$name"; return 2 ;;
    *) echo "$(_dep_indent)declined — ${name} stays absent."; return 1 ;;
  esac

  # The mechanism's output goes to the log, stderr stays: one line per item, and a failure keeps its reason.
  local quiet_log="${BIONIC_INSTALL_LOG:-${TMPDIR:-/tmp}/bionic-install.log}"
  # `uv sync` takes the venv path from `UV_PROJECT_ENVIRONMENT`, exported here: the argv's subshell cannot.
  [ "$(dep_field "$name" install_fn_or_check)" = "uv-project" ] && \
    export UV_PROJECT_ENVIRONMENT="$(_dep_excalidraw_venv_dir)"
  if [ "${#argv[@]}" -gt 0 ]; then
    if "${argv[@]}" >>"$quiet_log" 2>&1; then
      if [ "$name" = "notebooklm" ]; then
        notebooklm skill install >>"$quiet_log" 2>&1 || {
          echo "$(_dep_indent)installed, but 'notebooklm skill install' failed." >&2
          return 1
        }
      fi
      if [ "$(dep_field "$name" install_fn_or_check)" = "uv-project" ]; then
        # The hash the next probe compares. No readable lock or hash tool, no hash file.
        local _xr_refs _xr_hash
        _xr_refs="$(_dep_excalidraw_refs)"
        if [ -n "$_xr_refs" ] && [ -f "${_xr_refs}/uv.lock" ]; then
          _xr_hash="$(_dep_sha256 "${_xr_refs}/uv.lock")"
          if [ -n "$_xr_hash" ]; then
            mkdir -p "$(dirname "$(_dep_excalidraw_lock_hash_file)")" 2>/dev/null
            printf '%s\n' "$_xr_hash" > "$(_dep_excalidraw_lock_hash_file)"
          fi
        fi
      fi
      _dep_record_installed "$name"
      [ "${SETUP_ALL:-0}" = "1" ] || echo "$(_dep_indent)installed."
      return 0
    fi
  else
    _dep_install_statusline && {
      _dep_record_installed "$name"
      [ "${SETUP_ALL:-0}" = "1" ] || echo "$(_dep_indent)installed."
      return 0
    }
  fi
  return 1
}

# A record that cannot be written leaves the install: remove will name the tool rather than remove it.
_dep_record_installed() {  # <name>
  dep_record_add "$1" && return 0
  echo "$(_dep_indent)${1} is installed, but $(dep_record_file) could not be written, so remove will name it rather than remove it." >&2
  return 0
}

# The catalog is registered, read from the CLI's list, never from a re-add's error text. No jq or no file is
# non-zero, so the add is tried: an extra add is a no-op, a missing one an install that cannot resolve.
_dep_marketplace_known() {  # <catalog>
  local catalog="${1:-}" file
  [ -n "$catalog" ] || return 1
  _dep_have jq || return 1
  file="$(_dep_known_marketplaces)"
  [ -f "$file" ] || return 1
  [ "$(jq -r --arg n "$catalog" 'has($n)' "$file" 2>/dev/null)" = "true" ]
}

# A native row the registry lost while its cache stayed is restored, not installed: nothing is fetched and no plugin
# file is written, only the registry's line.

_dep_plugin_cache_dir() {  # <name> -> the cache directory for this row
  local name="${1:-}" marketplace
  [ -n "$name" ] || return 1
  marketplace="$(dep_marketplace "$name" 2>/dev/null)" || return 1
  [ -n "$marketplace" ] || return 1
  printf '%s/plugins/cache/%s/%s\n' "$(_dep_claude_home)" "$marketplace" "$name"
}

# A build directory's name is its version. A cache holds several (an update keeps the old build; installing bionic
# leaves unregistered sha directories), so the build whose plugin.json declares its own directory name wins, and the
# newest only when none does: commit-pinned catalogs ship no plugin.json there.
dep_cached_build() {  # <name> -> the cached build a restore should name
  local name="${1:-}" dir entry newest="" manifest declared
  dir="$(_dep_plugin_cache_dir "$name")" || return 1
  [ -d "$dir" ] || return 1
  while IFS= read -r entry; do
    [ -n "$entry" ] || continue
    [ -d "${dir}/${entry}" ] || continue
    [ -n "$newest" ] || newest="${dir}/${entry}"
    manifest="${dir}/${entry}/.claude-plugin/plugin.json"
    [ -f "$manifest" ] || continue
    _dep_have jq || continue
    declared="$(jq -r '.version // empty' "$manifest" 2>/dev/null)"
    if [ -n "$declared" ] && [ "$declared" = "$entry" ]; then
      printf '%s/%s\n' "$dir" "$entry"
      return 0
    fi
  done <<< "$(ls -1t "$dir" 2>/dev/null)"
  [ -n "$newest" ] || return 1
  printf '%s\n' "$newest"
  return 0
}

# True when no registry key holds the row under its own catalog and the cache still holds a build. A name under
# another catalog, or an unreadable registry, is not restorable.
dep_registry_row_restorable() {  # <name>
  local name="${1:-}"
  [ -n "$name" ] || return 1
  [ "$(dep_field "$name" kind 2>/dev/null)" = "native" ] || return 1
  [ "$(_dep_native_registry_state "$name")" = "absent" ] || return 1
  dep_cached_build "$name" >/dev/null 2>&1
}

# The commit the catalog's own clone (`installLocation` in known_marketplaces.json) pins for <name>; nothing when
# unregistered, unpinned or unreadable, and nothing is invented.
dep_marketplace_sha() {  # <name> -> the pinned commit, or nothing
  local name="${1:-}" marketplace file loc manifest
  [ -n "$name" ] || return 1
  _dep_have jq || return 1
  marketplace="$(dep_marketplace "$name" 2>/dev/null)" || return 1
  file="$(_dep_known_marketplaces)"
  [ -f "$file" ] || return 1
  loc="$(jq -r --arg n "$marketplace" '.[$n].installLocation // empty' "$file" 2>/dev/null)"
  [ -n "$loc" ] || return 1
  manifest="${loc}/.claude-plugin/marketplace.json"
  [ -f "$manifest" ] || return 1
  jq -r --arg n "$name" \
    '(.plugins // []) | map(select(.name == $n)) | (.[0].source.sha // empty)' \
    "$manifest" 2>/dev/null | head -1
}

# One consented restore: the registry entry, and `enabledPlugins` unless already true, since the two stores disagree
# freely.
restore_plugin_row() {  # <name>
  local name="${1:-}" marketplace id build version sha reg settings now
  [ -n "$name" ] || { echo "deps.sh: restore_plugin_row needs a plugin name" >&2; return 1; }
  _dep_have jq || {
    echo "$(_dep_indent)jq is not on PATH, so bionic cannot read or write the list of installed plugins."
    return 1
  }
  marketplace="$(dep_marketplace "$name" 2>/dev/null)" || marketplace=""
  [ -n "$marketplace" ] || marketplace="${BIONIC_DEP_MARKETPLACE:-bionic}"
  id="${name}@${marketplace}"
  build="$(dep_cached_build "$name")" || {
    echo "$(_dep_indent)${name}: no files are left in the plugin cache, so there is no record to restore."
    return 1
  }
  version="${build##*/}"

  if [ "${SETUP_ALL:-0}" != "1" ]; then
    echo "$(_dep_indent)${name} — the plugin's files are still on disk at ${build}, and only its entry in the list of installed plugins is missing; bionic would write that entry back and download nothing."
  fi
  _dep_consent "$(_dep_indent)Restore ${name}'s entry now?"
  case $? in
    0) ;;
    2) _dep_not_asked "$name"; return 2 ;;
    *) echo "$(_dep_indent)declined — ${name} stays unregistered."; return 1 ;;
  esac

  reg="$(_dep_installed_json)"
  mkdir -p "${reg%/*}" 2>/dev/null || true
  [ -f "$reg" ] || printf '%s\n' '{"version":2,"plugins":{}}' > "$reg"
  now="$(date -u +%Y-%m-%dT%H:%M:%S.000Z)"
  sha="$(dep_marketplace_sha "$name" 2>/dev/null)" || sha=""

  # The registry's shape: version 2, each key an array of entries; `gitCommitSha` omitted when nothing is pinned.
  if ! _dep_settings_write_jq "$reg" \
      '.plugins = ((.plugins // {}) | .[$k] = [ {"scope":"user","installPath":$p,"version":$v,"installedAt":$t,"lastUpdated":$t} + (if $s == "" then {} else {"gitCommitSha":$s} end) ])' \
      --arg k "$id" --arg p "$build" --arg v "$version" --arg t "$now" --arg s "$sha"; then
    echo "$(_dep_indent)${name}: the entry could not be written to ${reg}."
    return 1
  fi

  settings="$(_dep_settings_file)"
  [ -f "$settings" ] || echo '{}' > "$settings"
  if [ "$(jq -r --arg k "$id" '.enabledPlugins[$k] // empty' "$settings" 2>/dev/null)" != "true" ]; then
    if ! _dep_settings_write_jq "$settings" \
        '.enabledPlugins = ((.enabledPlugins // {}) | .[$k] = true)' --arg k "$id"; then
      echo "$(_dep_indent)${name}: the entry was restored, but it could not be switched on in ${settings}."
      return 1
    fi
  fi

  echo "$(_dep_indent)${name} ${version} — entry restored from the plugin cache; nothing was downloaded."
  [ "${SETUP_ALL:-0}" = "1" ] || echo "$(_dep_indent)Takes effect after /reload-plugins or a new session."
  SETUP_PLUGIN_CHANGED=yes
  return 0
}

# The installer for native rows: a sibling of install_dep that shares only its consent gate, because the CLI installs.
# The plan is printed before the question and run after it; `--yes` stops the CLI asking again. A plugin installed
# mid-run loads after /reload-plugins, which the last line says. Callers: setup's first step and `jit_offer`.
install_plugin_native() {  # <name>
  local name="${1:-}" marketplace id source add_first=no
  [ -n "$name" ] || { echo "deps.sh: install_plugin_native needs a plugin name" >&2; return 1; }
  # A lost registry row is restored first, before the CLI check: the restore needs no CLI.
  if dep_registry_row_restorable "$name"; then
    restore_plugin_row "$name"
    return $?
  fi
  # Guarded before the plan: an offer whose yes cannot be honoured is not shown.
  _dep_have claude || {
    echo "$(_dep_indent)the Claude Code CLI is not on PATH — bionic cannot install a plugin without it."
    return 1
  }
  # The row's catalog; bionic's for no row (setup's first step installs bionic itself).
  marketplace="$(dep_marketplace "$name" 2>/dev/null)" || marketplace=""
  [ -n "$marketplace" ] || marketplace="${BIONIC_DEP_MARKETPLACE:-bionic}"
  id="${name}@${marketplace}"

  # An unregistered catalog is added in the same plan, under the same one question.
  source="$(dep_marketplace_source "$name" 2>/dev/null)" || source=""
  if [ -n "$source" ] && ! _dep_marketplace_known "$marketplace"; then add_first=yes; fi

  if [ "${SETUP_ALL:-0}" != "1" ]; then
    if [ "$add_first" = "yes" ]; then
      echo "$(_dep_indent)${name} — not installed; bionic would run: claude plugin marketplace add ${source} && claude plugin install ${id} --scope user --yes"
    else
      echo "$(_dep_indent)${name} — not installed; bionic would run: claude plugin install ${id} --scope user --yes"
    fi
  fi
  _dep_consent "$(_dep_indent)Install ${name} now?"
  case $? in
    0) ;;
    2) _dep_not_asked "$name"; return 2 ;;
    *) echo "$(_dep_indent)declined — ${name} stays absent."; return 1 ;;
  esac

  # The add's exit is not the verdict (a registered catalog fails it); the install is.
  local quiet_log="${BIONIC_INSTALL_LOG:-${TMPDIR:-/tmp}/bionic-install.log}"
  if [ "$add_first" = "yes" ]; then
    claude plugin marketplace add "$source" >>"$quiet_log" 2>&1 || true
  fi

  if claude plugin install "$id" --scope user --yes >>"$quiet_log" 2>&1; then
    [ "${SETUP_ALL:-0}" = "1" ] || echo "$(_dep_indent)Takes effect after /reload-plugins or a new session."
    SETUP_PLUGIN_CHANGED=yes
    return 0
  fi
  return 1
}

# The counterpart of install_plugin_native. The caller has established presence with `check_dep`.
remove_plugin_native() {  # <name>
  local name="${1:-}" marketplace id
  [ -n "$name" ] || { echo "deps.sh: remove_plugin_native needs a plugin name" >&2; return 1; }
  _dep_have claude || {
    echo "$(_dep_indent)the Claude Code CLI is not on PATH — bionic cannot uninstall a plugin without it."
    return 1
  }
  marketplace="$(dep_marketplace "$name" 2>/dev/null)" || marketplace=""
  [ -n "$marketplace" ] || marketplace="${BIONIC_DEP_MARKETPLACE:-bionic}"
  id="${name}@${marketplace}"

  echo "$(_dep_indent)${name}: bionic would run: claude plugin uninstall ${id} --yes"
  _dep_consent "$(_dep_indent)Remove ${name} now?"
  case $? in
    0) ;;
    2) _dep_not_asked_left "$name"; return 2 ;;
    *) echo "$(_dep_indent)declined — ${name} left in place."; return 1 ;;
  esac

  claude plugin uninstall "$id" --yes || return 1
  return 0
}

# `ours` is `<name>@<the row's own catalog>`; `other` the name under another catalog, the user's own; `absent` no such
# name; `unknown` a registry that cannot be read (no jq).
_dep_native_registry_state() {  # <name> -> ours|other|absent|unknown
  local name="${1:-}" id file out marketplace
  [ -n "$name" ] || { echo unknown; return 0; }
  marketplace="$(dep_marketplace "$name" 2>/dev/null)" || marketplace=""
  [ -n "$marketplace" ] || marketplace="${BIONIC_DEP_MARKETPLACE:-bionic}"
  id="${name}@${marketplace}"
  _dep_have jq || { echo unknown; return 0; }
  file="$(_dep_installed_json)"
  [ -f "$file" ] || { echo absent; return 0; }
  out="$(jq -r --arg n "$name" --arg k "$id" '
      (.plugins // {}) as $p
      | if ($p | has($k)) then "ours"
        elif ([ $p | keys[] | select((split("@")[0]) == $n) ] | length) > 0 then "other"
        else "absent" end' "$file" 2>/dev/null)" || out=""
  case "$out" in ours|other|absent) echo "$out" ;; *) echo unknown ;; esac
}

# The command that removes a `remove-on-consent` row, one line for a person to run; never executed. It names the
# directory an install created and nothing above it; a shared cache names its tool's own command.
_dep_remove_plan() {  # <name> -> the plan, one line
  local name="$1" target
  target="$(_dep_locator_target "$(dep_field "$name" source_url)")"
  case "$(dep_field "$name" install_fn_or_check)" in
    npm-global)         echo "npm uninstall -g ${target}" ;;
    uv-tool)
      if [ "$name" = "notebooklm" ]; then
        echo "uv tool uninstall ${target} && rm -rf $(_dep_claude_home)/skills/notebooklm"
      else
        echo "uv tool uninstall ${target}"
      fi ;;
    mcp-server)         echo "claude mcp remove ${name} -s user" ;;
    github-skill)       echo "rm -rf $(_dep_skills_dir)/${name}" ;;
    # `ms-playwright` holds every project's browsers, so it is never named whole.
    playwright-browser)
      echo "npx --yes playwright@latest uninstall — its cache is shared with your other projects, so nothing here removes it whole" ;;
    uv-project)         echo "rm -rf $(_dep_excalidraw_venv_dir) $(_dep_excalidraw_lock_hash_file)" ;;
    # A content-addressed store others hard-link from: prune removes only what nothing references.
    pnpm-store)
      echo "pnpm store prune — the store is shared with your other projects, so this removes only the packages none of them references" ;;
    # A `.statusLine` naming the user's own renderer is theirs.
    statusline)
      echo "npm uninstall -g ${target}, clear .statusLine from $(_dep_settings_file) only if it still names ccstatusline, and remove $(_dep_ccstatusline_config_dir)" ;;
    *)
      echo "deps.sh: no removal plan for ${name}" >&2
      return 1 ;;
  esac
}

# <text> with each word that begins `$HOME/` written `~/…`; the tilde starts the word, so zsh and bash still run it.
_dep_home_form() {  # <text>
  local tl=' ~/' out
  case "${HOME:-}" in ""|/) printf '%s' "$1"; return 0 ;; esac
  out=" ${1}"
  out="${out// "$HOME"\//$tl}"
  printf '%s' "${out# }"
}

# A teardown asks whether anything of bionic's is here, not whether it is healthy, so a stricter probe cannot make a
# machine read clean: a command naming ccstatusline, the layout directory, or the package.
_dep_statusline_leftovers() {  # <name> -> 0 when this machine carries statusline state bionic wrote
  local name="${1:-ccstatusline}" settings cmd
  settings="$(_dep_settings_file)"
  if [ -f "$settings" ] && _dep_have jq; then
    cmd="$(jq -r '.statusLine?.command? // "" | tostring' "$settings" 2>/dev/null)"
    # The name, not the key: a `.statusLine` naming the user's own renderer survives.
    case "$cmd" in *ccstatusline*) return 0 ;; esac
  fi
  [ -d "$(_dep_ccstatusline_config_dir)" ] && return 0
  case "$(_dep_check_npm_global "$name")" in "yes|"*) return 0 ;; esac
  return 1
}

# The status line by its leftovers; the venv by its directory alone, since a stale venv is still on disk (`unknown`
# when no home locates it); every other row by `check_dep`.
dep_teardown_state() {  # <name> -> yes | no | unknown
  local name="${1:-}" raw
  case "$(dep_field "$name" install_fn_or_check)" in
    statusline)
      if _dep_statusline_leftovers "$name"; then echo "yes"; else echo "no"; fi
      return 0 ;;
    uv-project)
      if [ -z "${XDG_DATA_HOME:-${HOME:-}}" ]; then echo "unknown"
      elif [ -d "$(_dep_excalidraw_venv_dir)" ]; then echo "yes"
      else echo "no"; fi
      return 0 ;;
  esac
  raw="$(check_dep "$name")" || return 1
  raw="${raw#present=}"
  echo "${raw%%|*}"
}

# 0 when `remove_dep` names this row and leaves it: a `remove-on-consent` row the record does not name, or a shared
# cache. remove.sh asks it too, so its page, item and summary agree with `remove_dep`.
dep_named_only() {  # <name>
  [ "$(dep_field "${1:-}" removal_behavior)" = "remove-on-consent" ] || return 1
  dep_record_kind "${1:-}" >/dev/null || return 0
  _dep_shared_cache "${1:-}"
}

# The kinds in a cache every project shares, recorded and never acted on: the table's kind or the recorded one.
_dep_shared_cache() {  # <name>
  case "$(dep_field "${1:-}" kind 2>/dev/null)" in playwright-browser|pnpm-store) return 0 ;; esac
  case "$(dep_record_kind "${1:-}" 2>/dev/null)" in playwright-browser|pnpm-store) return 0 ;; esac
  return 1
}

# `rm -rf`, refused for nothing, /, $HOME and a `.bionic` tree. remove.sh's `_rm_purge_dir` keeps the same list; this
# library stays sourceable without it.
_dep_rm_owned() {  # <path>
  case "${1:-}" in
    ""|/|"$HOME"|"$HOME/"|*/.bionic|*/.bionic/*) return 1 ;;
  esac
  rm -rf "$1"
}

# The removal per kind, for a recorded row after a yes: the plan `_dep_remove_plan` printed. A shared cache has no arm.
_dep_remove_act() {  # <name>
  local name="$1" target settings
  target="$(_dep_locator_target "$(dep_field "$name" source_url)")"
  case "$(dep_field "$name" kind)" in
    npm-global)   npm uninstall -g "$target" ;;
    # notebooklm's skill directory goes only once the tool did.
    uv-tool)
      uv tool uninstall "$target" || return 1
      [ "$name" = "notebooklm" ] || return 0
      _dep_rm_owned "$(_dep_claude_home)/skills/notebooklm" ;;
    mcp-server)   claude mcp remove "$name" -s user ;;
    github-skill) _dep_rm_owned "$(_dep_skills_dir)/${name}" ;;
    uv-project)
      _dep_rm_owned "$(_dep_excalidraw_venv_dir)" && rm -f "$(_dep_excalidraw_lock_hash_file)" ;;
    # The package best-effort, `.statusLine` only if it names ccstatusline, the layout directory last.
    statusline)
      _dep_have npm && npm uninstall -g "$target" >/dev/null 2>&1
      settings="$(_dep_settings_file)"
      if [ -f "$settings" ]; then
        _dep_have jq || return 1
        _dep_settings_write_jq "$settings" \
          'if ((.statusLine?.command? // "") | tostring | test("ccstatusline")) then del(.statusLine) else . end' \
          || return 1
      fi
      _dep_rm_owned "$(_dep_ccstatusline_config_dir)" ;;
    *) return 1 ;;
  esac
}

# A row the record names: the plan, one question, the act, and the record's line
# taken out only once the act exited 0. Nobody there to answer is not a yes, and
# not a decline either; it is left in place and counted outstanding (status 1).
_dep_remove_recorded() {  # <name> <plan>
  local name="$1"
  echo "$(_dep_indent)${name}: bionic's install record says bionic installed it; bionic would run: $(_dep_home_form "$2")"
  _dep_consent "$(_dep_indent)Remove ${name} now?"
  case $? in
    0) ;;
    2) _dep_not_asked_left "$name"; return 1 ;;
    *) echo "$(_dep_indent)declined — ${name} left in place."; return 1 ;;
  esac
  if ! _dep_remove_act "$name"; then
    echo "$(_dep_indent)the removal failed — ${name} is still installed and still on the install record."
    return 1
  fi
  dep_record_drop "$name" || \
    echo "$(_dep_indent)${name} is removed, but its line could not be taken off $(dep_record_file)." >&2
  echo "$(_dep_indent)removed."
  return 0
}

# What happens to this dependency on a teardown. Exits:
#   0  the row's policy carried out: removed, or kept with the reason told
#   2  left in place by policy, nothing asked or declined: another catalog's plugin, or a row named with the command
#      to remove it by hand
#   1  not done: declined, nobody there to answer, or a mechanism that failed or could not be read
# remove.sh counts 0 and 2 as settled, 1 as outstanding.
remove_dep() {  # <name>
  local name="${1:-}" behavior plan
  behavior="$(dep_field "$name" removal_behavior)" || return 1

  case "$behavior" in
    keep-shared)
      # `keep-shared` is the table's word; the terminal gets the decision and its reason.
      echo "$(_dep_indent)${name}: kept — shared with other tools, bionic never removes it."
      return 0
      ;;
    native-uninstall-offer)
      # A core row is a declared dependency: removing bionic removes it, so nothing is asked. Any other native row
      # nothing else removes, so it is offered, by the id the registry holds.
      if [ "$(dep_field "$name" class)" = "core" ]; then
        echo "$(_dep_indent)${name}: bionic declares this plugin, so removing bionic removes it too."
        return 0
      fi
      case "$(_dep_native_registry_state "$name")" in
        ours)
          remove_plugin_native "$name"; return $? ;;
        other)
          echo "$(_dep_indent)${name}: installed from another catalog — bionic did not install it and leaves it alone."
          return 2 ;;
        absent)
          echo "$(_dep_indent)${name}: bionic did not install this plugin, so there is nothing here to remove."
          return 2 ;;
        *)
          echo "$(_dep_indent)${name}: the list of installed plugins could not be read, so ${name} is left in place."
          return 1 ;;
      esac
      ;;
  esac

  # A `remove-on-consent` row is acted on only when the install record names it and it is in no shared cache; any
  # other is named with the command to remove it by hand, and nothing is asked or run.
  plan="$(_dep_remove_plan "$name")" || return 1
  if dep_record_kind "$name" >/dev/null; then
    if _dep_shared_cache "$name"; then
      echo "$(_dep_indent)${name}: bionic installed it, but it lives in a cache your other projects share, so it is left in place."
      echo "$(_dep_indent)  remove it by hand with: $(_dep_home_form "$plan")"
      return 2
    fi
    _dep_remove_recorded "$name" "$plan"
    return $?
  fi
  echo "$(_dep_indent)${name}: present — bionic has no record that it installed it, so it is left in place."
  echo "$(_dep_indent)  remove it by hand with: $(_dep_home_form "$plan")"
  return 2
}
