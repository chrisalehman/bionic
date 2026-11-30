# tests/lib/seal-fixture.sh — the call a test makes after it writes a run's log by hand, so the tool's copy holds it.
#     . "$(dirname "$0")/lib/resolve-roots.sh"      # first, so BIONIC_SCRIPTS_DIR is set
#     . "$(dirname "$0")/lib/seal-fixture.sh"
#     seal_fixture "$plan"
# seal_fixture [--found] <plan> [<log>] -> makes the copy of <plan>'s log as it stands, through the product's own
#   `log_copy_take`. <log> defaults to the log lib/reader.sh `reader_log` joins to the plan. Call it after the last
#   hand write of a step, never after a write the test means the product to catch. `--found` makes one only where
#   none stands. A log not written yet gets no copy.
# Prints nothing and returns 0 whatever the library answers. The library runs in a subshell under neither `-e` nor `-u`,
# with GIT_DIR and its kin unset, so the copy lands in the repository holding the plan.
seal_fixture() {  # [--found] <plan> [<log>]
  local found=""
  if [ "${1:-}" = --found ]; then found=1; shift; fi
  [ -n "${1:-}" ] || return 0
  (
    set +e +u
    unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
    lib="${BIONIC_SCRIPTS_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." 2>/dev/null && pwd -P)}/payload/scripts/lib"
    plan="$1" log="${2:-}"
    [ -f "$plan" ] || exit 0
    . "$lib/log.sh" || exit 0
    if [ -z "$log" ]; then
      . "$lib/reader.sh" && log="$(reader_log "$plan")" || exit 0
    fi
    [ -f "$log" ] && _log_copy_place "$log" || exit 0
    [ -z "$found" ] || [ ! -f "$_LC_COPY" ] || exit 0
    log_copy_take "$plan" "$log"
  ) >/dev/null 2>&1 || :
  return 0
}
