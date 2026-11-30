#!/bin/bash
# Tests for hooks/dispatch-preflight.sh — THE START GATE. One shard of four, in two parts: part 1 of 2, S10h … §AC-E1.3.
#
# Shared fixtures: tests/dispatch-preflight-4.prelude.sh.
#
# Usage: bash tests/run.sh --only dispatch-preflight-4a.test.sh


set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/dispatch-preflight.prelude.sh"

. "$(dirname "$0")/dispatch-preflight-4.prelude.sh"

section "S10h — a symlinked roster path is never written through, and the dispatch is refused (§8; wave-28 T70)"
# A hostile repo controls its own .bionic/ contents; it must gain neither an arbitrary-file append nor a silent
# admission.

REPO=$(make_repo r10h yes)
write_attestation "$REPO" "$SID_A"
# DECOY_ROSTER: hoisted to tests/dispatch-preflight-4.prelude.sh.
ln -s "$DECOY_ROSTER" "$(roster_path "$REPO" "$SID_A")"
run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
expect_eq "a symlinked roster path REFUSES the dispatch" "deny" "$GATE_VERDICT"
expect_contains "…the detail names the link" "roster-${SID_A}.state" "$GATE_VERR"
expect_status "the symlink target is not appended to" "untouched" "$(cat "$DECOY_ROSTER")"

section "AC-E1.3/E1.5 — every refusal this gate makes is one line, in the shape"

# fails-when: a refusal reaches the user as more than one line, or in any shape but
# `bionic: <verb> refused — <fact> (<fix ≤ 40 cols>)`.


expect_eq "E1.3 the gate refused in this run (not counting over air)" "yes" \
  "$([ "${DP_E1_SEEN:-0}" -ge 1 ] && echo yes || echo no)"
expect_eq "E1.3 every refusal matched the criterion's shape" "" "${DP_E1_BAD_SHAPE:-}"
expect_eq "E1.3 every refusal was exactly one line" "" "${DP_E1_BAD_LINES:-}"
expect_eq "E1.3 every refusal fitted the 100-column budget" "" "${DP_E1_BAD_COLS:-}"
expect_eq "E1.3 the only refusals with no rendered line are the uncovered live-agents site" \
  "" "${DP_E1_UNNAMED:-}"

REPO=$(make_repo re13b yes)
write_attestation "$REPO" "$SID_A"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "Your task: build it.
Expected duration: ~15 minutes.
Suites: tests/widget.test.sh" "w-e13b")"

# The assertion reads the first `bionic: ` line: the stream can carry an advisory above the verdict.
expect_contains "E1.5 …and BIONIC_WALL_VERBOSE=1 puts it back" \
  "Then retry the dispatch" "$GATE_VERR"


finish
