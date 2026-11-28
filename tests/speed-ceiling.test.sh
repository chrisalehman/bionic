#!/bin/bash
# tests/speed-ceiling.test.sh — THE TIMING FIXTURE, BUILT IN A FRESH CLONE, AND THE PROGRAMS EACH COMMAND STARTS ON IT
#
# FIXTURE FIDELITY: SYNTHESIZED by the timing protocol itself (tests/lib/speed.sh build), one build for both sections.
# ANTI-VACUITY: FC-0 proves the sandbox's refusal and CEIL-0 the counter before any row reads them.
#
# Usage: bash tests/speed-ceiling.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

TMPROOT="$(mktemp -d)" && TMPROOT="$(cd "$TMPROOT" && pwd -P)" || exit 1
trap 'chmod -R u+rwX "$TMPROOT" 2>/dev/null; rm -rf "$TMPROOT"' EXIT

section "§FRESH-CLONE: the timing protocol builds its fixture in a fresh clone and reads nothing outside it"
# fails-when: the generator or the protocol reads a file of the source checkout, the main checkout or ~/.claude, which
# the sandbox the clone's build runs under refuses. The clone comes from a bundle, so it shares no object store.
FC_DIR="$TMPROOT/fresh"; mkdir -p "$FC_DIR"
FC_SRC="$(cd "$BIONIC_SCRIPTS_DIR" && pwd -P)"
FC_MAIN="$(cd "$(git -C "$FC_SRC" rev-parse --git-common-dir)/.." && pwd -P)"
fc_profile() {  # -> the sandbox profile: every read of the source, the main checkout and ~/.claude refused
  printf '(version 1)(allow default)(deny file-read* (subpath "%s") (subpath "%s") (subpath "%s"))' \
    "$FC_SRC" "$FC_MAIN" "$(cd "$HOME" && pwd -P)/.claude"
}
fc_refused() { /usr/bin/grep -h -i -e 'operation not permitted' -e 'permission denied' "$@" 2>/dev/null | head -3; }   # <file>… -> refused reads
case "$FC_DIR/" in "$FC_SRC"/*|"$FC_MAIN"/*) echo "§FRESH-CLONE: the scratch folder $FC_DIR lies inside the checkout" ;; esac
git -C "$FC_SRC" bundle create -q "$FC_DIR/head.bundle" HEAD 2>/dev/null \
  && git clone -q "$FC_DIR/head.bundle" "$FC_DIR/clone" 2>/dev/null || echo "§FRESH-CLONE: the head was not cloned"
sandbox-exec -p "$(fc_profile)" cat "$FC_SRC/tests/speed-ceiling.test.sh" > /dev/null 2> "$FC_DIR/probe-src.err"; FC_PS=$?
sandbox-exec -p "$(fc_profile)" cat "$FC_DIR/clone/tests/speed-ceiling.test.sh" > /dev/null 2> "$FC_DIR/probe-clone.err"; FC_PC=$?
expect_eq "FC-0 the sandbox refuses a read of the source and admits one of the clone (the wall proved)" "1 0" "$FC_PS $FC_PC"
expect_nonempty "FC-0 …and the refused read is told as refused (the extractor proved)" "$(fc_refused "$FC_DIR/probe-src.err")"
( cd "$FC_DIR/clone" && exec env -u BIONIC_SCRIPTS_DIR -u BIONIC_HOOKS_DIR SPEED_DIR="$FC_DIR/speed" \
    sandbox-exec -p "$(fc_profile)" bash tests/lib/speed.sh build ) > "$FC_DIR/build.out" 2> "$FC_DIR/build.err"
FC_RC=$?
expect_eq "FC-1 speed.sh build exits 0 in the clone under the sandbox" 0 "$FC_RC"
[ "$FC_RC" -eq 0 ] || { echo "--- build.err (last lines)"; tail -n 20 "$FC_DIR/build.err"; }
FC_LOG="$(find "$FC_DIR/speed" -path '*/.bionic/docs/record/*/run.log' 2>/dev/null | head -1)"
expect_nonempty "FC-2 the build left a run's log in its copy" "$FC_LOG"
expect_eq "FC-3 the log the build wrote holds no line its reader faults" "0" \
  "$(LC_ALL=C awk '!/^run\/v1\|ev=[a-z]+(\|[a-z][a-z0-9_-]*=[^|]*)*\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$/ { n++ } END { print n + 0 }' "${FC_LOG:-/dev/null}")"
expect_eq "FC-4 no read the build made was refused" "" "$(fc_refused "$FC_DIR/build.out" "$FC_DIR/build.err")"

section "§CEILING: each command and each hook with a limit starts no more programs on the fixture than its line"
# fails-when: a start is added to the path of a command or a hook. A line is its count here (payload/scripts/lib/ceilings.sh),
# lowered by the row that removes starts; the design's: 300, 500 for resume, 40 for the kept pass, a hook's limit less 3 s at 60 ms a start.
. "$FC_DIR/clone/payload/scripts/lib/ceilings.sh"   # SC_CEILING: the table the doctor reads too, as the committed head holds it
expect_nonempty "CEIL-0 the table was read from the clone (the table proved)" "${SC_CEILING:-}"
sc_n() { sed -n '1s/^starts=\([0-9]*\) .*/\1/p'; }   # a count's print -> its starts
expect_eq "CEIL-0 a \$(cat …) and both sides of a pipeline are counted (the counter proved)" 3 \
  "$(cd "$FC_DIR/clone" && . tests/lib/speed.sh && sp_traced "$FC_DIR/speed/plain" probe /dev/null bash -c 'x=$(cat /dev/null); cat /dev/null | cat' | sc_n)"
for SC_C in $SC_CEILING; do
  SC_L="$(cd "$FC_DIR/clone" && SPEED_DIR="$FC_DIR/speed" bash tests/lib/speed.sh count "${SC_C%=*}" 2>&1 | sc_n)"
  expect_eq "CEIL-1 ${SC_C%=*} starts at most ${SC_C#*=} programs (${SC_L:-none counted})" 1 "$([ "${SC_L:-x}" -le "${SC_C#*=}" ] 2>/dev/null && echo 1 || echo 0)"
done

finish
