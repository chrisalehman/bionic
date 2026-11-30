#!/bin/bash
# version.sh — the one-line answer to "what am I running"; `/bionic:version` shows its output verbatim.
# Every field is read from detect.sh, never derived here:
#   bionic <version> (installed) · <sha or unknown> · <install path> · <this checkout | OTHER checkout | github feed | unregistered>
# or, when a live session in this project runs a checkout in place:
#   bionic <version> (in place) · <commit> · <root>
# <sha>: the registry's gitCommitSha, or HEAD on a lagging directory feed; `unknown` when the registry has none.
# Exit 0, a diagnosis and never a mutation; 2 when the payload is incomplete. Executed, never sourced.

set -uo pipefail

# No `dirname`: a script that needs coreutils to find itself dies on the broken machine it reports on.
_version_self_dir() {
  local self="${BASH_SOURCE[0]}"
  case "$self" in */*) echo "${self%/*}" ;; *) echo "." ;; esac
}
VERSION_LIB="$(cd "$(_version_self_dir)" && pwd -P)/lib"

if [ ! -f "${VERSION_LIB}/detect.sh" ]; then
  echo "version.sh: cannot find ${VERSION_LIB}/detect.sh — the payload looks incomplete." >&2
  echo "            reinstall with: claude plugin install bionic@bionic" >&2
  exit 2
fi
# shellcheck source=/dev/null
. "${VERSION_LIB}/detect.sh"
# root.sh for `project_root`: the load record lives under the project's .bionic/tmp.
# shellcheck source=/dev/null
. "${VERSION_LIB}/root.sh" 2>/dev/null || :

# This checkout's root, three levels up from this file's own lib (never from an env override: the question is
# where this file lives).
VERSION_REPO_ROOT="$(cd "${VERSION_LIB}/../../.." && pwd -P)"

# A session run in place answers with its load record's line, and the registry is not asked.
VERSION_PROJECT_ROOT=""
if declare -F project_root >/dev/null 2>&1; then VERSION_PROJECT_ROOT="$(project_root "$PWD" 2>/dev/null)"; fi
if [ -n "$VERSION_PROJECT_ROOT" ] \
   && [ "$(detect_checkout_verdict "$VERSION_REPO_ROOT" "$VERSION_PROJECT_ROOT")" = "in place" ]; then
  detect_loaded_line "$VERSION_PROJECT_ROOT"
  exit 0
fi

PLUGIN_FACT="$(detect_plugin_integrity)"
PLUGIN_VERSION="${PLUGIN_FACT#plugin: version=}"; PLUGIN_VERSION="${PLUGIN_VERSION%% *}"

FEED_KIND="$(detect_marketplace_feed_kind)"

# The tree the registry names, not the cwd: the sha comparison only means something against the installed tree.
VERSION_INSTALL_PATH="$(detect_plugin_install_path bionic 2>/dev/null)" || VERSION_INSTALL_PATH=""
if [ -z "$VERSION_INSTALL_PATH" ] || ! is_repo "$VERSION_INSTALL_PATH"; then
  _version_root_alt="$(plugin_root)"
  if is_repo "$_version_root_alt"; then VERSION_INSTALL_PATH="$_version_root_alt"; fi
  [ -n "$VERSION_INSTALL_PATH" ] || VERSION_INSTALL_PATH="$_version_root_alt"
fi

REG_SHA_FACT="$(detect_registry_sha_lag "$VERSION_INSTALL_PATH")"
REG_SHA_STATE="${REG_SHA_FACT#*state=}"; REG_SHA_STATE="${REG_SHA_STATE%% *}"
REG_SHA_REG="${REG_SHA_FACT#*registry=}"; REG_SHA_REG="${REG_SHA_REG%% *}"
REG_SHA_REPO="${REG_SHA_FACT#*repo=}";    REG_SHA_REPO="${REG_SHA_REPO%% *}"

_version_sha8() { printf '%.8s' "${1:-}"; }
case "$REG_SHA_STATE" in
  match)       SHA_OR_FEED="$(_version_sha8 "$REG_SHA_REG")" ;;
  lag)
    if [ "$FEED_KIND" = "directory" ]; then
      SHA_OR_FEED="$(_version_sha8 "$REG_SHA_REPO")"
    else
      SHA_OR_FEED="$(_version_sha8 "$REG_SHA_REG")"
    fi ;;
  not-in-repo|registry-only) SHA_OR_FEED="$(_version_sha8 "$REG_SHA_REG")" ;;
  *)           SHA_OR_FEED="unknown" ;;
esac
[ -n "$SHA_OR_FEED" ] || SHA_OR_FEED="unknown"

# The marketplace's own path wins when there is one: it is where a directory-feed install runs from.
MP_SOURCE_PATH="$(detect_marketplace_source_path)"; MP_SOURCE_STATE=$?
if [ "$MP_SOURCE_STATE" -eq 0 ] && [ -n "$MP_SOURCE_PATH" ]; then
  INSTALL_PATH_FIELD="$MP_SOURCE_PATH"
else
  INSTALL_PATH_FIELD="${VERSION_INSTALL_PATH:-unknown}"
fi

CHECKOUT_VERDICT="$(detect_checkout_verdict "$VERSION_REPO_ROOT")"

printf 'bionic %s (installed) · %s · %s · %s\n' \
  "$PLUGIN_VERSION" "$SHA_OR_FEED" "$INSTALL_PATH_FIELD" "$CHECKOUT_VERDICT"
exit 0
