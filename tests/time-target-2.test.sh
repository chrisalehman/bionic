#!/bin/bash
# tests/time-target-2.test.sh — the keys tt_part gives part 2:
#   §TIME     each key's least wall over the 11,701-line copy within its target
# FIXTURE FIDELITY: as tests/time-target.test.sh's.
# ANTI-VACUITY: the copy's length and a key count are read; the judge's planted reds are the first suite's.
# timed

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/time-target.prelude.sh"

FL="$(fl_copy 11700)"

section "TIME — each timed command over the 11,701-line log within its bound"
# fails-when: a key's least wall passes its target (T-<key>, t1); a key goes untimed (T meta, its count).
tt_time_part 2

finish
