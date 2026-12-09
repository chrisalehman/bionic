# tests/lib/seal-fixture.sh — the call a test makes after it writes a run's log by hand (through run_log): the run's kept
# answers beside its log in the home are dropped, so the next read folds the log as written, a same-size rewrite too.
# seal_fixture [--found] <plan> [<log>] -> 0 whatever the library answers; it copies nothing into the home.
seal_fixture() {  # [--found] <plan> [<log>]
  [ "${1:-}" != --found ] || shift
  [ -f "${1:-}" ] || return 0
  (
    set +e +u
    unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
    lib="${BIONIC_SCRIPTS_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." 2>/dev/null && pwd -P)}/payload/scripts/lib"
    . "$lib/reader.sh" && . "$lib/log.sh" && _log_copy_place "$(reader_log "$1")" && rm -f "${_LC_COPY%.log}.present"
  ) >/dev/null 2>&1 || :
  return 0
}
