# shellcheck shell=bash
# tests/lib/landed-cost.sh — a landed task's cost in the scratch gate. Sourced, not run.
# With none kept, a writer's cost is unknown and counts as half the room free, so the tick offers two writers at the most.
# landed_cost <cores> <plan or repo> -> one landed task that cost <cores>, of <plan>, or of an earlier run in <repo>. It is
# added to $BIONIC_GATE_DIR's list, which must be set: the real one is never written.
landed_cost() {
  local p="$2"
  [ -n "${BIONIC_GATE_DIR:-}" ] || { echo "landed_cost: BIONIC_GATE_DIR is not set" >&2; return 1; }
  if [ -d "$p" ]; then p="$(cd "$p" && pwd -P)/.bionic/docs/plans/earlier.plan.md"
  else p="$(cd "${p%/*}" && pwd -P)/${p##*/}"; fi
  mkdir -p "$BIONIC_GATE_DIR/cost" && printf '%s 60 1000 T0 %s\n' "$1" "$p" >> "$BIONIC_GATE_DIR/cost/landed"
}
