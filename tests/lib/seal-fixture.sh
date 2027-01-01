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

# seal_leftover [--older] <plan> <suffix> [<line>…] -> the path of `<copy less .log><suffix>`, a file an older version left
# beside the log; --older names it as 2.8.0 named its copy, `<home>/<record>.<sum of the log's path>`, not by this one's name.
seal_leftover() {  # [--older] <plan> <suffix> [<line>…]
  local f o=""
  [ "${1:-}" != --older ] || { o=1; shift; }
  f="$(_seal_copy "$1" $o)" && f="${f%.log}$2" && mkdir -p "${f%/*}" || return 1
  shift 2
  if [ "$#" -gt 0 ]; then printf '%s\n' "$@" > "$f"; else : > "$f"; fi && printf '%s\n' "$f"
}

# seal_screen_yes <root> -> the person's yes to `permission-screen: off`, planted by the library's own writer: beside it an
# `off` in the settings is in force, and without it the screen is on.
seal_screen_yes() (
  set +e +u
  unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
  . "${BIONIC_SCRIPTS_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)}/payload/scripts/lib/seal.sh" && seal_screen_put "$1"
)

_seal_copy() {  # <plan> [1] -> the path of the run's log in the home; with 1, the path 2.8.0 gave it
  (
    set +e +u
    unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
    lib="${BIONIC_SCRIPTS_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." 2>/dev/null && pwd -P)}/payload/scripts/lib"
    . "$lib/reader.sh" && . "$lib/log.sh" && _log_copy_place "$(reader_log "$1")" || exit 1
    [ -n "${2:-}" ] || { printf '%s' "$_LC_COPY"; exit 0; }
    h=5381; for ((i = 0; i < ${#_LC_LOG}; i++)); do printf -v c '%d' "'${_LC_LOG:i:1}"; h=$(( (h * 33 + c) % 4294967296 )); done
    r="${_LC_LOG%/*}"; printf '%s' "$_LC_HOME/${r##*/}.$h.log"
  ) 2>/dev/null
}
