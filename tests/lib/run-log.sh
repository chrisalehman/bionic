# tests/lib/run-log.sh — the one name a test uses for a run's log.
#     . "$(dirname "$0")/lib/resolve-roots.sh"      # first, so BIONIC_SCRIPTS_DIR is set
#     . "$(dirname "$0")/lib/run-log.sh"
#     log="$(run_log "$plan")"
# run_log <plan> -> prints the address of <plan>'s run log, as lib/reader.sh `reader_log` names it, and returns 0;
#   returns 1 with nothing printed when <plan> is not one reader_log reads (no argument, or a file outside plans/ and
#   incidents/). It creates nothing: it names a path, which may not exist yet.
# The plan file must exist first: the record's name comes from the plan's place, and a plan that is not there yet has no
# place to read. A suite writes its log by this address and a hand write is sealed after by `seal_fixture`.
# Today the address is the record's run.log; when the log becomes one file in the tool's home, this helper alone changes
# to name that file, and the suites that call it follow.
# The library runs in a subshell under neither `-e` nor `-u`, with GIT_DIR and its kin unset as `seal_fixture` does, so
# a caller's exported repository never changes the answer.
run_log() {  # <plan> -> the log's address; 1 and nothing for no plan
  [ -n "${1:-}" ] || return 1
  (
    set +e +u
    unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
    lib="${BIONIC_SCRIPTS_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." 2>/dev/null && pwd -P)}/payload/scripts/lib"
    . "$lib/reader.sh" 2>/dev/null || exit 1
    out="$(reader_log "$1" 2>/dev/null)" || exit 1
    [ -n "$out" ] || exit 1
    printf '%s\n' "$out"
  )
}
