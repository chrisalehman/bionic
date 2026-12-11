# tests/lib/seal-fixture.sh — the call a test makes after it writes a run's log by hand (through run_log): the run's keys
# file beside its log in the home is dropped, so the next read takes the step and state from the log as written.
# seal_fixture [--found] <plan> [<log>] -> 0 whatever the library answers; it copies nothing into the home.
seal_fixture() {  # [--found] <plan> [<log>]
  local c
  [ "${1:-}" != --found ] || shift
  [ -f "${1:-}" ] || return 0
  c="$(_seal_copy "$1")" && rm -f "${c%.log}.keys"
  return 0
}

# seal_leftover <plan> <suffix> [<line>…] -> the path of `<copy less .log><suffix>`, a file an older version left beside the log
seal_leftover() {  # <plan> <suffix> [<line>…]
  local f
  f="$(_seal_copy "$1")" && f="${f%.log}$2" && mkdir -p "${f%/*}" || return 1
  shift 2
  if [ "$#" -gt 0 ]; then printf '%s\n' "$@" > "$f"; else : > "$f"; fi && printf '%s\n' "$f"
}

_seal_copy() {  # <plan> -> the path of the run's log in the home
  (
    set +e +u
    unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
    lib="${BIONIC_SCRIPTS_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." 2>/dev/null && pwd -P)}/payload/scripts/lib"
    . "$lib/reader.sh" && . "$lib/log.sh" && _log_copy_place "$(reader_log "$1")" && printf '%s' "$_LC_COPY"
  ) 2>/dev/null
}
