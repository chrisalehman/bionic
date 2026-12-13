W="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)" && . "$W/walk.env" || return 1
[ -d "$BIONIC_WALK_REPO/payload" ] || { echo "walk: no payload in $BIONIC_WALK_REPO" >&2; return 1; }
mkdir -p "$W/cap" "$W/tmp" "$W/bhome" || return 1
unset ${!GIT_@}
. "$BIONIC_WALK_REPO/tests/lib/identity.sh" && git_reads_no_machine || return 1
GIT_ENV=()
for v in ${!GIT_@}; do GIT_ENV+=("$v=${!v}"); done
WALK_PATH="$W/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
NESTED_ENV=(HOME="$BIONIC_WALK_HOME" USER="$(id -un)" LOGNAME="$(id -un)" SHELL=/bin/bash TERM=xterm-256color LANG=en_US.UTF-8
  PATH="$WALK_PATH" TMPDIR="$W/tmp/" BIONIC_WALK_DIR="$W" CLAUDE_CONFIG_DIR="$BIONIC_WALK_CONFIG"
  CLAUDE_ENV_FILE="$W/drv/bash-env.sh" DISABLE_AUTOUPDATER=1 CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1
  CLAUDE_CODE_DISABLE_OFFICIAL_MARKETPLACE_AUTOINSTALL=1 DISABLE_TELEMETRY=1 DISABLE_ERROR_REPORTING=1 "${GIT_ENV[@]}")
NESTED_FLAGS=(--model haiku --strict-mcp-config --settings "$W/settings.json" --plugin-dir "$BIONIC_WALK_REPO/payload")
for p in "$W"/plugins/*; do [ ! -d "$p" ] || NESTED_FLAGS+=(--plugin-dir "$p"); done
