# tests/lib/bound-marker.sh — the one bound-marker fixture builder
#     . "$(dirname "$0")/lib/resolve-roots.sh"      # first, so BIONIC_SCRIPTS_DIR is set
#     . "$(dirname "$0")/lib/bound-marker.sh"
# The one builder of the two-line marker (`plan=<value>\nengaged_at=<iso>\n`, mode 600) that `bind_plan` writes in production.
# bound_marker <root> <sid> <plan|none> -> binds through the real `bind_plan`: `plan` is an absolute path that `open_runs "$root"`
# lists at the call, or the literal `none`. Then the bound run is sealed as found when no seal stands for it (`seal_fixture
# --found`): a binding vouches for neither plan nor log.
# Fallback: a plan that is no longer an open run is written verbatim in the same two-line shape, since `bind_plan` validates open-run
# membership only at the instant of the write. Fixture-only.
bound_marker() {
  local root="$1" sid="$2" plan="$3" path stamp
  if ! bind_plan "$root" "$sid" "$plan"; then
    path=$(engaged_marker_path "$root" "$sid") || return 1
    bound_marker_unrecord "$root" "$sid"
    mkdir -p "$(dirname "$path")"
    stamp=$(date -u +%Y-%m-%dT%H:%M:%SZ 2>/dev/null) || stamp="2026-09-04T00:00:00Z"
    printf 'plan=%s\nengaged_at=%s\n' "$plan" "$stamp" > "$path"
    chmod 600 "$path" || return
  fi
  [ "$plan" = none ] || seal_fixture --found "$plan"
}

# unbound_marker <root> <sid> [empty|none|nofield] -> the three shapes that are not a binding: an empty marker, `plan=none`,
# and a marker with no `plan=` line; all written directly, as `bind_plan` has no equivalent for two of them.
unbound_marker() {
  local root="$1" sid="$2" shape="${3:-empty}" f
  f="$root/.bionic/tmp/engaged-$sid.state"
  bound_marker_unrecord "$root" "$sid"
  mkdir -p "$(dirname "$f")"
  case "$shape" in
    none)    printf 'plan=none\nengaged_at=2026-09-04T00:00:00Z\n' > "$f" ;;
    nofield) printf 'engaged_at=2026-09-04T00:00:00Z\n' > "$f" ;;
    *)       : > "$f" ;;
  esac
  chmod 600 "$f"
}

# bound_marker_unrecord <root> <sid> -> the session's binding record beside the seal removed: `session_plan` believes that
# record over the marker, so both direct writes above drop it first.
bound_marker_unrecord() {
  { _run_seal && seal_binding_drop "$1" "$2"; } >/dev/null 2>&1 || :
}

# watch_rested <repo> <sid> -> the session's watch record, resting because the run waits on the person:
# with it a bound session's dispatch meets no watch wall.
watch_rested() {
  mkdir -p "$1/.bionic/tmp"
  printf 'state=resting\nwhy=person\nat=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$1/.bionic/tmp/watch-$2.state"
}

declare -F seal_fixture >/dev/null 2>&1 || . "${BASH_SOURCE[0]%/*}/seal-fixture.sh"
if ! type -t bind_plan >/dev/null 2>&1; then
  . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/run.sh"
  . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/binding.sh"
fi
