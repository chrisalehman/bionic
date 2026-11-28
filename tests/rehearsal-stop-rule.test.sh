#!/bin/bash
# Tests for the stop-rule run state the sitrep card is read in, reached by playing a small run forward through the
# real commands, as tests/rehearsal.test.sh's header says; its shape, fixture and floor hold here unchanged.
#
#   §STOP-RULE        a stop-rule decision put with a row reading its approval: the sheet owes the decision
#   §TRUE             rehearsal.test.sh §TRUE's checks over this state's sheet
#   §FACTS            rehearsal.test.sh §FACTS' checks over this state's sheet
#
# Usage: bash tests/rehearsal-stop-rule.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0
RH_LOADED=0
# shellcheck source=/dev/null
. "$(dirname "$0")/lib/rehearsal.sh" && RH_LOADED=1
[ -n "${WORLD_ROOT:-}" ] || . "$(dirname "$0")/lib/world.sh"
# shellcheck source=/dev/null
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/width.sh"
# shellcheck source=/dev/null
. "$(dirname "$0")/lib/rehearsal-read.sh"

# ============================================================
section "§STOP-RULE: a stop-rule decision put"
# ============================================================
# fails-when: the state is not reached through the commands, its sheet lacks the decision, or the card drawn from it
# fails its check.
rt_state stop-rule
expect_eq "SR-1 rehearse reaches the state and prints the sandbox's plan (exit 0)" "0|yes" \
  "$RT_RC|$([ -f "$RT_PLAN" ] && echo yes)"
if [ "$RT_RC" = 0 ]; then
  expect_eq "SR-1b …through decisions put" "yes" "$([ "$(rt_ran 'decisions put D1')" -ge 1 ] && echo yes)"
  rt_sheet_and_card SR "decide:D1" "decide:D1>nothing" ""
fi

# ============================================================
section "§TRUE: the sheet of the stop-rule state reads true to the person who accepts the release on it"
# ============================================================
# The sandbox, its approval and what fails it are rehearsal.test.sh §TRUE's.
rt_true_state stop-rule
RT_ROOT="$WORLD_ROOT/stop-rule/project"; RT_PLAN="$RT_ROOT/$DOOR_PLAN_REL"
if [ -f "$RT_PLAN" ]; then
  rt_poker sitrep "$RT_PLAN"
  expect_eq "TR-5b stop-rule: T1, landed, says when" "yes" \
    "$(rt_taskline "$RT_OUT" T1 | /usr/bin/grep -q 'state=done .* note=landed ' && echo yes)"
fi

# ============================================================
section "§FACTS: the sheet's facts read true: every line a measurement naming what it measures, its unit and its source; every goal the plan declares, a close not scaled by fewer than three landed tasks, the suites and the whole run named"
# ============================================================
# The sandbox, its goals and what fails it are rehearsal.test.sh §FACTS'.
rt_facts_state stop-rule

finish
