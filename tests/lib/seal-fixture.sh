# tests/lib/seal-fixture.sh — the call a test makes after it writes a run by hand, so the product's seal still matches.
#     . "$(dirname "$0")/lib/resolve-roots.sh"      # first, so BIONIC_SCRIPTS_DIR is set
#     . "$(dirname "$0")/lib/seal-fixture.sh"
#     seal_fixture "$plan"
# seal_fixture [--found] <plan> [<log>] -> seals <plan> and its run's log as they stand, through the product's own
#   `seal_write --vouch run`. <log> defaults to the log lib/reader.sh `reader_log` joins to the plan. Call it after the
#   last hand write of a step, never after a write the test means the product to catch.
#   `--found` is for a fixture that writes neither file (it binds a session): plain `seal_write`, which only checks a
#   run that already has a seal.
# Prints nothing and returns 0 whatever the library answers, so a `set -e` caller is unchanged. The library runs in a
# subshell under neither `-e` nor `-u`, with GIT_DIR and its kin unset, so the seal lands in the repository holding
# the plan and the test's own namespace (`project_root`) is never overwritten.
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
    . "$lib/seal.sh" || exit 0
    if [ -z "$log" ]; then
      . "$lib/reader.sh" && log="$(reader_log "$plan")" || exit 0
    fi
    if [ -n "$found" ]; then seal_write "$plan" "$log"; else seal_write --vouch run "$plan" "$log"; fi
  ) >/dev/null 2>&1 || :
  return 0
}
