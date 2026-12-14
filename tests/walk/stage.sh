#!/bin/bash
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd -P)" && repo="$(cd "$here/../.." && pwd -P)" || exit 1
dest="${1:-}"
[ -d "$dest" ] || { echo "usage: stage.sh <an existing empty folder>" >&2; exit 2; }
[ -z "$(ls -A "$dest")" ] || { echo "stage.sh: $dest is not empty; nothing is staged" >&2; exit 2; }
no() { echo "stage.sh: $1; nothing is staged" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || no "python3 is missing, so the python project cannot be tested"
bin="$(type -P claude)" || no "claude is missing from PATH, so no session can start"
man="$repo/payload/.claude-plugin/plugin.json"; idx="$HOME/.claude/plugins/installed_plugins.json"
deps="$(jq -r '.dependencies[]? | "\(.name)@\(.marketplace)"' "$man" 2>/dev/null)" || no "cannot read the plugin manifest $man"
src=""
for d in $deps; do
  p="$(jq -r --arg k "$d" '.plugins[$k][0].installPath // empty' "$idx" 2>/dev/null)"
  [ -n "$p" ] && [ -d "$p" ] || no "the dependency $d is not installed in $idx"
  src="$src$d $p
"
done
cp -R "$here/." "$dest/" && rm "$dest/stage.sh" && mkdir "$dest/plugins" || exit 1
printf '%s' "$src" | while read -r d p; do cp -R "$p" "$dest/plugins/${d%@*}" || exit 1; done || exit 1
cfg="$(sed -n 's/^BIONIC_WALK_CONFIG=//p' "$here/walk.env")"
{ sed '/^BIONIC_WALK_CONFIG=/d' "$here/walk.env"
  printf 'BIONIC_WALK_%s=%q\n' CONFIG "${cfg/#\~/$HOME}" HOME "$HOME" REPO "$repo" CLAUDE "$bin"; } > "$dest/walk.env" || exit 1
echo "staged the walk kit into $dest from $here"
