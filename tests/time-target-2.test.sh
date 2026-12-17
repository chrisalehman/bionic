#!/bin/bash
# tests/time-target-2.test.sh — the poker's verbs and the close, the timed commands of payload/scripts/lib/ceilings.sh
# SC_CEILING the speed tool starts on the plain copy with no hook's payload, over the long generated log, each within its
# target in tests/lib/time.target (tests/time-target.test.sh times the other keys):
#   §TIME     each of this suite's keys' least wall of up to TT_RUNS runs over `fixture_run 100 11700` within its target
# The least of several runs is the figure, because a run is slowed by the machine and never sped up by it; the runs stop at
# the first one within the target, which leaves the verdict the least of all of them would give.
# FIXTURE FIDELITY: every figure is the speed tool's own run of the command on copies of a 100-row run the generator writes
# with each event's own writer (tests/lib/fixture-run.sh), as tests/time-target.test.sh times its keys.
# ANTI-VACUITY: the copy's log is proved 11,701 lines long, each key's row reads a least= the tool printed, and the suite
# proves it timed at least one key; the judge itself is proved red on planted tables and a planted fold by the first suite.
# Usage: bash tests/time-target-2.test.sh

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/time-target.prelude.sh"

FL="$(fl_copy 11700)"

section "TIME — each timed command over the 11,701-line log within its bound"
# fails-when: a key's least wall over the long log passes its target (T-<key>, t1); a key of the table this suite should time
# goes untimed, as when the split reads a list (T meta, its count).
tt_time_part 2

echo "time-target-2.test.sh: ${SECONDS}s from its start, the copy's build included"

finish
