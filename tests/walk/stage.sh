#!/bin/bash
# stage.sh <empty folder> — copies the walk kit into it, reading only the files beside it in tests/walk/.
set -uo pipefail
command -v python3 >/dev/null 2>&1 || { echo "stage.sh: python3 is missing, so the python project cannot be tested; nothing is staged" >&2; exit 1; }
here="$(cd "$(dirname "$0")" && pwd -P)" || exit 1
dest="${1:-}"
[ -d "$dest" ] || { echo "usage: stage.sh <an existing empty folder>" >&2; exit 2; }
[ -z "$(ls -A "$dest")" ] || { echo "stage.sh: $dest is not empty; nothing is staged" >&2; exit 2; }
for f in sh-project py-project cases.md walk.env; do cp -R "$here/$f" "$dest/" || exit 1; done
echo "staged the walk kit into $dest, read from $here alone"
