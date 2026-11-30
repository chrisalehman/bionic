# tests/lib/regression-fixture.sh — THE ONE FLOOR-LOG FIXTURE.
#     . "$(dirname "$0")/lib/resolve-roots.sh"      # first, so BIONIC_SCRIPTS_DIR is set
#     . "$(dirname "$0")/lib/regression-fixture.sh"
# regression_fixture [--pre <lines>] <plan> <log> <head> <dirty> <rc> -> writes <log> in the floor's one grammar: <lines> if given,
# `head=<head> dirty=<dirty>`, stdin as the body, `rc=<rc>`; then appends the run line through the product's writer (lib/line.sh
# `line_event <plan> run`), so a run line and its log cannot drift apart. rc 1 when either write fails. A fixture testing a
# refusal of the floor's grammar stays hand-written.
regression_fixture() {
  local pre="" plan log head dirty rc
  if [ "${1:-}" = --pre ]; then pre="$2"; shift 2; fi
  plan="$1" log="$2" head="$3" dirty="$4" rc="$5"
  mkdir -p "${log%/*}" || return 1
  { [ -z "$pre" ] || printf '%s\n' "$pre"
    printf 'head=%s dirty=%s\n' "$head" "$dirty"
    cat
    printf 'rc=%s\n' "$rc"; } > "$log" || return 1
  bash -c '
    . "$1/payload/scripts/lib/line.sh" >/dev/null 2>&1 && . "$1/payload/scripts/lib/detect.sh" >/dev/null 2>&1 || exit 1
    rec="$(line_record "$2")" || exit 1
    docs="${rec%/record/*}"
    real="$(cd "${3%/*}" && pwd -P)/${3##*/}" || exit 1
    sha="$(_detect_sha256 "$real")" || exit 1
    line_event "$2" run "log=${real#"$docs"/}" "head=$4" "dirty=$5" "rc=$6" "sha256=$sha"' \
    _ "$BIONIC_SCRIPTS_DIR" "$plan" "$log" "$head" "$dirty" "$rc"
}
