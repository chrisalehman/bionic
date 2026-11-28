#!/bin/bash
# Tests for the failed-review run state the sitrep card is read in, reached by playing a small run forward through the
# real commands, as tests/rehearsal.test.sh's header says; its shape, fixture and floor hold here unchanged.
#
#   §FAILED-REVIEW    the build landed, a whole review registered failing and close-out refused at
#                     Step 8: the sheet owes the waiver and the held merge
#   §TRUE             rehearsal.test.sh §TRUE's checks over this state's sheet
#   §FACTS            rehearsal.test.sh §FACTS' checks over this state's sheet; and
#                     a review counted once by its latest result
#
# Usage: bash tests/rehearsal-failed-review.test.sh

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
section "§FAILED-REVIEW: the build landed, a whole review failed, close-out refused at Step 8"
# ============================================================
# fails-when: the state is not reached through the commands, its sheet lacks the waiver or the held merge, or the
# card drawn from it fails its check.
rt_state failed-review
expect_eq "FR-1 rehearse reaches the state and prints the sandbox's plan (exit 0)" "0|yes" \
  "$RT_RC|$([ -f "$RT_PLAN" ] && echo yes)"
if [ "$RT_RC" = 0 ]; then
  expect_eq "FR-1b …through the door's landing, a failing review registered by its verb, close-out refused, and the reply's release approval at the release head with no merge without a whole run (the landing past the pass moved no code)" \
    "yes|yes|yes|yes|0" "$([ "$(rt_ran 'spawn-worktree.sh land')" -ge 1 ] && echo yes)|$([ "$(rt_ran 'proof-add review')" -ge 1 ] && echo yes)|$([ "$(rt_ran 'close-out.sh')" -ge 1 ] && echo yes)|$([ "$(rt_approved_head release)" = "$(git -C "$RT_ROOT" rev-parse "refs/heads/$DOOR_BRANCH")" ] && echo yes)|$(rt_approved_head merge-unproved | /usr/bin/grep -c .)"
  # The goal the rehearsal writes as not met owes its decision from the first tick that reads it, holding nothing.
  rt_sheet_and_card FR "decide:goal:asks hold:merge waive:structure" "decide:goal:asks>nothing hold:merge>8/4 waive:structure>8/4" waive:structure
fi

# ============================================================
section "§TRUE: the sheet of the failed-review state reads true to the person who accepts the release on it"
# ============================================================
# The sandbox, its approval and what fails it are rehearsal.test.sh §TRUE's.
rt_true_state failed-review

# ============================================================
section "§FACTS: the sheet's facts read true: every line a measurement naming what it measures, its unit and its source; every goal the plan declares, a close not scaled by fewer than three landed tasks, the suites and the whole run named"
# ============================================================
# The sandbox, its goals and what fails it are rehearsal.test.sh §FACTS'.
rt_facts_state failed-review
RT_ROOT="$WORLD_ROOT/failed-review/project"; RT_PLAN="$RT_ROOT/$DOOR_PLAN_REL"
if [ -f "$RT_PLAN" ]; then
  rt_poker sitrep "$RT_PLAN"
  expect_eq "FA-5 failed-review: the structure review of the whole passed, then failed: it counts once, failed, beside the two that pass" \
    "2|2 passed, 1 failed, 0 running" \
    "$(printf '%s\n' "$RT_OUT" | /usr/bin/grep -c '^review: question=structure scope=whole ')|$(rt_m "$RT_OUT" reviews)"
fi

finish
