# tests/lib/swept-marker.sh — extracts the one `landing-swept/v1` writer for fixtures
#     . "$(dirname "$0")/lib/resolve-roots.sh"      # first, so BIONIC_HOOKS_DIR is set
#     . "$(dirname "$0")/lib/swept-marker.sh"
# Extracted, not sourced: `swept_marker_write` sits at column zero in payload/scripts/lib/stop.sh beside `SWEPT_SCHEMA`;
# sourcing that file would pull in the verdict functions and their dependencies, and a loader's out-of-tree fallback
# answers with what last landed, not this worktree's tree. So the function's source is cut out with `awk` and `eval`ed.
# swept_marker_write <roster file> <at> <session> <name> <agent id> <state> -> the real function, a real call.
# BIONIC_SWEPT_SOURCE overrides the file it reads, for the suite that drives a reformatted copy.

BIONIC_SWEPT_SOURCE="${BIONIC_SWEPT_SOURCE:-${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/stop.sh}"
if ! declare -p SWEPT_SCHEMA >/dev/null 2>&1; then
  eval "$(grep -m1 '^SWEPT_SCHEMA=' "${BIONIC_SWEPT_SOURCE}")"
fi
if ! type -t swept_marker_write >/dev/null 2>&1; then
  eval "$(awk '/^swept_marker_write\(\)/,/^\}/' "${BIONIC_SWEPT_SOURCE}")"
fi

# The extraction is checked: both `eval`s match column-0 source text (`^SWEPT_SCHEMA=`, `^swept_marker_write()`), and an
# indented function or moved constant would make each `eval ""`, a silent no-op.
if ! declare -p SWEPT_SCHEMA >/dev/null 2>&1; then
  echo "tests/lib/swept-marker.sh: no '^SWEPT_SCHEMA=' line in ${BIONIC_SWEPT_SOURCE} — the constant could not be extracted (the file was reformatted, or the name moved)." >&2
  exit 1
fi
require_helpers swept_marker_write
