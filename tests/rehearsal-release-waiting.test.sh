#!/bin/bash
# The release-waiting run state, as rehearsal.test.sh's header says.
#   §RELEASE-WAITING  the release approval card rendered and waiting on its reply: the sheet
#                     owes what the card put
#   §TRUE             rehearsal.test.sh §TRUE's checks over this state's sheet
#   §FACTS            rehearsal.test.sh §FACTS' checks over this state's sheet; and
#                     a held task naming every read it waits on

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

section "§RELEASE-WAITING: the release approval card rendered and waiting on its reply"
# fails-when: the state is not reached through the commands, its sheet lacks the release approval, or its card fails its check.
rt_state release-waiting
expect_eq "RW-1 rehearse reaches the state and prints the sandbox's plan (exit 0)" "0|yes" \
  "$RT_RC|$([ -f "$RT_PLAN" ] && echo yes)"
if [ "$RT_RC" = 0 ]; then
  expect_eq "RW-1b …through the door's landing, the regression run and the release approval card's own verb" \
    "yes|yes|yes" "$([ "$(rt_ran 'spawn-worktree.sh land')" -ge 1 ] && echo yes)|$([ "$(rt_ran 'regression-run')" -ge 1 ] && echo yes)|$([ "$(rt_ran 'release-approval')" -ge 1 ] && echo yes)"
  # The release landed past the whole run with its check passing, so it moved no code and no merge is asked.
  rt_sheet_and_card RW "approve:release decide:goal:asks" "approve:release>8/4 decide:goal:asks>nothing" ""
fi

section "§TRUE: the sheet of the release-waiting state reads true to the person who accepts the release on it"
rt_true_state release-waiting

section "§FACTS: the sheet's facts read true: every line a measurement naming what it measures, its unit and its source; every goal the plan declares, a close not scaled by fewer than three landed tasks, the suites and the whole run named"
rt_facts_state release-waiting
RT_ROOT="$WORLD_ROOT/release-waiting/project"; RT_PLAN="$RT_ROOT/$DOOR_PLAN_REL"
if [ -f "$RT_PLAN" ]; then
  rt_poker sitrep "$RT_PLAN"
  expect_eq "FA-6 release-waiting: the merge row names what it waits on, in words: its step, the reviews and the release's approval" \
    "note=waits on step 8, the reviews and your approval of the release" \
    "$(rt_taskline "$RT_OUT" T4 | /usr/bin/grep -o 'note=.*$')"
  RT_F="$(bash -c '. "$1/proof.sh" && proof_last "$2" regression' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$RT_PLAN" 2>/dev/null)"
  RT_H="$(bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_branch_head "$2" "$3"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$RT_PLAN" "$RT_ROOT" 2>/dev/null)"
  RT_N="$(git -C "$RT_ROOT" rev-list --first-parent --count "$RT_F..$RT_H" 2>/dev/null)"
  expect_eq "FA-6b precondition: the release text landed past the whole run, so the working head is not the run's" "yes|yes" "$([ -n "$RT_F" ] && [ -n "$RT_H" ] && [ "$RT_F" != "$RT_H" ] && echo yes)|$([ "${RT_N:-0}" -gt 0 ] && echo yes)"
  RT_L="landings"; [ "${RT_N:-}" != 1 ] || RT_L="landing"
  expect_eq "FA-6c …and moved no code, so the whole run the regression row ran reads green at its head, the landings since counted" "green at ${RT_F:0:8}, ${RT_N:-?} $RT_L since moved no code" "$(rt_m "$RT_OUT" tests.whole-run)"
fi

finish
