# tests/lib/run-log.sh — the one name a test uses for a run's log.
#     . "$(dirname "$0")/lib/resolve-roots.sh"      # first, so BIONIC_SCRIPTS_DIR is set
#     . "$(dirname "$0")/lib/run-log.sh"
#     log="$(run_log "$plan")"
# run_log <plan> -> prints the file a reader reads <plan>'s run log from, and returns 0: the log in the tool's home
#   (lib/log.sh `log_home`, which writes the home's record of it) while one stands or while no file stands at the
#   address, else the address (lib/reader.sh `reader_log`): a published or a 2.8.0 run, or a project with no home.
#   Returns 1 with nothing printed when <plan> is not one reader_log reads (no argument, or a file outside plans/ and
#   incidents/). It creates no log: it names a path, which may not exist yet; naming the home's, it makes the record's
#   folder, where the run's other files go.
# The plan file must exist first: the record's name comes from the plan's place, and a plan that is not there yet has no
# place to read.
# The library runs in a subshell under neither `-e` nor `-u`, with GIT_DIR and its kin unset, so a caller's exported
# repository never changes the answer.
run_log() {  # <plan> -> the log's file; 1 and nothing for no plan
  [ -n "${1:-}" ] || return 1
  (
    set +e +u
    unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
    lib="${BIONIC_SCRIPTS_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." 2>/dev/null && pwd -P)}/payload/scripts/lib"
    . "$lib/reader.sh" 2>/dev/null && . "$lib/log.sh" 2>/dev/null || exit 1
    out="$(reader_log "$1" 2>/dev/null)" || exit 1
    [ -n "$out" ] || exit 1
    if log_file "$out" && [ "$_LOG_FILE" = "$out" ]; then :; else h="$(log_home "$1" 2>/dev/null)" && mkdir -p "${out%/*}" && out="$h"; fi
    printf '%s\n' "$out"
  )
}
# run_address <plan> -> the record's address of <plan>'s log (lib/reader.sh `reader_log`); 1 and nothing for no plan.
# Which to use: a writer is handed the address and finds the log itself, and so is anything that names the record's
# folder (`${addr%/*}`); only a reader that wants the log's bytes, or a test writing them by hand, asks run_log.
run_address() {
  [ -n "${1:-}" ] || return 1
  ( unset GIT_DIR GIT_COMMON_DIR; . "${BIONIC_SCRIPTS_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)}/payload/scripts/lib/reader.sh" 2>/dev/null \
    && reader_log "$1" 2>/dev/null )
}
