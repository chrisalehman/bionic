#!/bin/bash
# The failed-review run state, and the delivered one it goes on to.
#   §FAILED-REVIEW    the build landed, a whole review registered failing and close-out refused at
#                     Step 8: the sheet owes the waiver and the held merge
#   §TRUE             the sheet's reading is true of this state
#   §FACTS            the sheet's facts hold over this state;
#                     a review counted once by its latest result; and the added tasks counted by cause
#   §DELIVERED        the run goes on from that state through its fix, the confirming reads, the release and the close

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0
RH_LOADED=0
# shellcheck source=/dev/null
. "$(dirname "$0")/lib/rehearsal.sh" && RH_LOADED=1
[ -n "${WORLD_ROOT:-}" ] || . "$(dirname "$0")/lib/world.sh"
# shellcheck source=/dev/null
. "$(dirname "$0")/lib/rehearsal-read.sh"

section "§FAILED-REVIEW: the build landed, a whole review failed, close-out refused at Step 8"
# fails-when: the state is not reached through the commands, or its sheet lacks the waiver or the held merge.
rt_state failed-review
expect_eq "FR-1 rehearse reaches the state and prints the sandbox's plan (exit 0)" "0|yes" \
  "$RT_RC|$([ -f "$RT_PLAN" ] && echo yes)"
if [ "$RT_RC" = 0 ]; then
  expect_eq "FR-1b …through the door's landing, a failing review registered by its verb, close-out refused, and the release approval at the release head with no merge without a whole run (the landing past the pass moved no code)" \
    "yes|yes|yes|yes|0" "$([ "$(rt_ran 'spawn-worktree.sh land')" -ge 1 ] && echo yes)|$([ "$(rt_ran 'proof-add review')" -ge 1 ] && echo yes)|$([ "$(rt_ran 'close-out.sh')" -ge 1 ] && echo yes)|$([ "$(rt_approved_head release)" = "$(git -C "$RT_ROOT" rev-parse "refs/heads/$DOOR_BRANCH")" ] && echo yes)|$(rt_approved_head merge-unproved | /usr/bin/grep -c .)"
  expect_eq "FR-1c …going on from a copy of the release-waiting state, its release approval read once" "1|1" \
    "$(rt_ran '# rehearse failed-review: goes on from a copy of release-waiting')|$(rt_ran '(the release approval, ')"
  rt_sheet FR "decide:goal:asks hold:merge waive:structure" "decide:goal:asks>nothing hold:merge>8/4 waive:structure>8/4"
fi

section "§TRUE: the sheet of the failed-review state reads true to the person who accepts the release on it"
rt_true_state failed-review

section "§FACTS: the sheet's facts read true: every line a measurement naming what it measures, its unit and its source; every goal the plan declares, a close not scaled by fewer than three landed tasks, the suites and the whole run named"
rt_facts_state failed-review
RT_ROOT="$RT_DIR/project"; RT_PLAN="$RT_ROOT/$DOOR_PLAN_REL"
if [ -f "$RT_PLAN" ]; then
  rt_poker sitrep "$RT_PLAN"
  expect_eq "FA-5 failed-review: the structure review of the whole passed, then failed: it counts once, failed, beside the two that pass" \
    "2|2 passed, 1 failed, 0 running" \
    "$(printf '%s\n' "$RT_OUT" | /usr/bin/grep -c '^review: question=structure scope=whole ')|$(rt_m "$RT_OUT" reviews)"
  # Five rows added past the approval, one of each cause, through the writers the verbs call.
  FA_B="$(rt_m "$RT_OUT" work.by-cause)"
  fa_n() { printf '%s\n' "$1" | sed -n 's/^\([0-9][0-9]*\) task.*/\1/p'; }
  FA_P="$(fa_n "$(rt_m "$RT_OUT" work.planned)")"; FA_A="$(fa_n "$(rt_m "$RT_OUT" work.added)")"
  FA_ROW="$(/usr/bin/grep -m 1 '^| T[0-9][0-9]* | ' "$RT_PLAN")"
  awk -v r="$FA_ROW" '{ print } $0 == r { for (i = 91; i <= 95; i++) { x = r; sub(/^\| T[0-9]+ \|/, "| T" i " |", x); print x } }' "$RT_PLAN" > "$RT_PLAN.n" \
    && mv "$RT_PLAN.n" "$RT_PLAN"
  fa_put() { bash -c '. "$1/run.sh" && . "$1/proof.sh" && . "$1/units.sh" && "$3" "$2" "${@:4}"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$RT_PLAN" "$@"; }
  fa_put units_born_event T91 'review S2 on' record/x.md#1; fa_put units_born_event T92 'regression a.test.sh' run@0123456789ab
  fa_put units_born_event T93 'regression b.test.sh' break@0123456789ab; fa_put units_born_event T95 own
  fa_put proof_approval_event step3 by=fixture said=approved via=amend added=T94
  rt_poker sitrep "$RT_PLAN"
  # The line before, each cause one more and the tasks now five more.
  FA_W="$(printf '%s\n' "$FA_B" | awk '{ n = split("0 5 1 1 1 1 1", d, " "); k = 0; o = ""
    for (i = 1; i <= NF; i++) { w = $i; if (w ~ /^[0-9]+$/ && k < n) w += d[++k]; o = o (i > 1 ? " " : "") w } print o }')"
  expect_eq "FA-6 failed-review: the sheet states the tasks planned, the tasks now and the added by cause, equal to its planned and added counts" \
    "yes|yes" "$([[ "$FA_B" == "$FA_P planned, $((FA_P + FA_A)) now; added: "* ]] && echo yes)|$(printf '%s\n' "$FA_B" | awk -v a="$FA_A" '{ for (i = 5; i <= NF; i++) if ($i ~ /^[0-9]+$/) s += $i } END { if (NR && s == a) print "yes" }')"
  expect_eq "FA-7 failed-review: five rows added past the approval, one of each cause: the tasks now five more and each cause one more" \
    "yes|$FA_W" "$([ -n "$FA_B" ] && echo yes)|$(rt_m "$RT_OUT" work.by-cause)"
fi

section "§DELIVERED: the failed review's fix lands and is read, and the run is released, merged and closed"
# fails-when: the fix is briefed, landed, read again or released otherwise than the tool asks, so the replay stops.
rt_state delivered
expect_eq "DL-1 rehearse reaches delivered from a copy of the failed-review state: its log says so, and the request is merged" "0|delivered|MERGED" \
  "$RT_RC|$(bash "$BIONIC_SCRIPTS_DIR/payload/scripts/reader.sh" "$RT_PLAN" step 2>/dev/null | sed -n 's/^state=//p')|$(cut -d'|' -f2 "$RT_DIR/bin/gh.prs" 2>/dev/null)"

finish
