#!/bin/bash
# tests/pr-route-3.test.sh — the pull request route, part 3: the watcher's passes after the request is out: the close held
# for a writer at work, the look a pass keeps over an unchanged run, and a draft's wait. The fixture and the helpers
# every part calls are tests/pr-route.prelude.sh's; its fidelity is stated in tests/pr-route.test.sh's header.
#
#   §MERGE-OUT with the merge seen and the close row's writer live, the pass runs no close and wakes nobody (a writer at
#             work is a hold), its account naming the row out; the writer gone, the next pass closes the run and leaves the
#             writer's continuation as written.
#   §MERGE-LOOK a pass over an unchanged run with the request open runs no tick and asks the host alone, and the pass
#             after the merge still reads the run as merged; a change to what the tick reads, a writer out, or a
#             request closed unmerged runs the tick; over a fresh state folder, a file the tick writes in its own
#             first pass moves nothing, so the first quiet pass keeps its look.
#   §DRAFT    a draft's pass is quiet as an open request's, the close's wait names the draft and `gh pr ready`, and
#             once the person marks it ready and it merges the next pass closes the run.
# Usage: bash tests/pr-route-3.test.sh

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/pr-route.prelude.sh"

section "§MERGE-OUT: with the merge seen and a close row's writer live, the pass runs no close and, a writer being at work, wakes nobody (AC-8.1, AC-17.1)"
# fails-when: the pass that sees the merge runs the close while the close row's writer is live (the integrate row lands,
# the run reads delivered, or close-out's account is written); that pass wakes, or its account names no row; the
# next pass over the same facts wakes; or, the writer gone, the close writes into the continuation the close
# row's writer wrote.
# §MERGE's world plus the close row, its writer a roster row launched a minute ago with four hours to run.
# Every pass reads a machine with room: over the gate's share the tick stands the newest live writer down for load, which would decide what this section checks.
MO_ROOM=(BIONIC_PROBE_CORES=8 BIONIC_PROBE_TOTAL_MB=16384 BIONIC_PROBE_USED_PCT=30 BIONIC_PROBE_FREE_PCT=70 BIONIC_PROBE_FREE_MB=11468
  BIONIC_PROBE_BUSY_CORES=1.0 BIONIC_PROBE_BUSY_CORES_5M=1.0 BIONIC_PROBE_LOAD_1M=1.0 BIONIC_PROBE_SWAP_PCT=0)
prr_watch_world mergeout
awk '{ print } /^\| T3 \|/ { print "| T4 | 9 | close | the close | T3 | 10 | REQ-1 | .bionic/docs/record/wave-x/continuation.md | — |" }' "$P" > "$P.n" \
  && mv "$P.n" "$P"
printf 'run/v1|ev=dispatch|row=T4|name=w-T4|at=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$L"
seal_fixture "$P" "$L"
MO_AT="$(t=$(( $(date +%s) - 60 )); date -u -r "$t" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "@$t" +%Y-%m-%dT%H:%M:%SZ)"
roster_row_fixture session="$WORLD_SID" name=w-T4 row=T4 agent_id=aw-T4-1111111111111111 launched_at="$MO_AT" duration="4 hours" \
  plan="$P" deliverable="$R/.bionic/docs/record/wave-x/T4.md" >> "$R/.bionic/tmp/roster-$WORLD_SID.state"
prr_pass "${MO_ROOM[@]}"
expect_eq "MO-0 precondition: the request open and the writer out, the pass quiet, nothing landed" "$PRR_QUIET|0" "$PASS_RC|$(prr_landed)"
prr_gh pr merge 1 --squash
prr_pass "${MO_ROOM[@]}"
expect_eq "MO-1 AC-8.1 merged with the close row's writer live: the pass runs no close — nothing landed, the run at step 8, no word of close-out in its account" \
  "0|n=8 state=open|no" "$(prr_landed)|$(prr_log_step)|$(prr_close_out | /usr/bin/grep -qE '^merge: |close-out refused' && echo yes || echo no)"
expect_eq "MO-2 AC-17.1 …that pass wakes nobody: a writer at work is a hold, and its pass is quiet" "$PRR_QUIET|" "$PASS_RC|$PASS_OUT"
expect_eq "MO-2c …and the account the pass keeps names the row and its writer" "yes|yes" \
  "$(prr_close_out | /usr/bin/grep -q '^rows out: T4 ' && echo yes)|$(prr_close_out | /usr/bin/grep -q '^  T4: w-T4 open on roster ' && echo yes)"
prr_pass "${MO_ROOM[@]}"
expect_eq "MO-3 …the next pass over the same facts is quiet too, and still lands nothing" "$PRR_QUIET||0" "$PASS_RC|$PASS_OUT|$(prr_landed)"
printf '# continuation — the close row'"'"'s\n' > "$R/.bionic/docs/record/wave-x/continuation.md"
MO_CK="$(cksum < "$R/.bionic/docs/record/wave-x/continuation.md")"
: > "$R/.bionic/tmp/roster-$WORLD_SID.state"
prr_pass "${MO_ROOM[@]}"
expect_eq "MO-4 the writer gone: the next pass closes the run, the integrate row landed and the run delivered" "$PRR_WAKE|1|n=9 state=delivered" \
  "$PASS_RC|$(prr_landed)|$(prr_log_step)"
expect_eq "MO-5 …and the continuation the close row's writer wrote stands as written" "$MO_CK" \
  "$(cksum < "$R/.bionic/docs/record/wave-x/continuation.md")"

section "§MERGE-LOOK: a pass over an unchanged run with the request open asks the host alone, and the merge is still read (AC-5.2)"
# fails-when: the pass after the host merges the request reads the run as open; the pass over an unchanged run runs the
# tick again (the gate's judging passes are counted: none); a pass over an unchanged run makes no fetch, so the merge
# is not reached; an input the tick reads moves and the pass does not run the tick (a denied request is not told); or
# the request closed unmerged is not told to the person, and the pass after it does not rest; or, with a writer out on
# the roster, a pass over an unchanged run runs no tick, so what the tick's clock reads of the row is never read.
# A file the tick writes in its first pass over a fresh state folder (the digest) that the token does not leave out keeps no
# look at the first quiet pass, so the pass after it pays a whole tick again.
prr_look_pass() {  # <world file stem> <n> -> PASS_OUT PASS_RC, and the pass's counts in <stem>.count.<n>
  : > "$WORLD_ROOT/$1.count.$2"
  prr_pass BIONIC_WATCH_LOOK="$WORLD_ROOT/$1.look" BIONIC_COUNT="$WORLD_ROOT/$1.count.$2"
}
prr_look_n() { awk -v k="$3" '$1 == k { n++ } END { print n + 0 }' "$WORLD_ROOT/$1.count.$2"; }   # <stem> <n> <kind>
prr_look_warm() {  # <stem> -> two passes over the world, the look file made first, each quiet
  : > "$WORLD_ROOT/$1.look"
  prr_look_pass "$1" 1; LK_R1="$PASS_RC"; prr_look_pass "$1" 2; LK_R2="$PASS_RC"
}
prr_watch_world lookmerge
prr_look_warm lookmerge
expect_eq "LK-0 precondition: two passes over the open request are quiet, and the tick judged in each (gate counted)" \
  "$PRR_QUIET $PRR_QUIET|yes" "$LK_R1 $LK_R2|$([ "$(prr_look_n lookmerge 1 gate)" -gt 0 ] && [ "$(prr_look_n lookmerge 2 gate)" -gt 0 ] && echo yes)"
LK_FETCH="$(prr_origin)"
rm -f "$R/.git/FETCH_HEAD"
prr_look_pass lookmerge 3
expect_eq "LK-1 the third pass over the unchanged run is quiet and prints nothing" "$PRR_QUIET|" "$PASS_RC|$PASS_OUT"
expect_eq "LK-1b …runs no tick: nothing judged, no status pass, no facts answer" "0 0 0" \
  "$(prr_look_n lookmerge 3 gate) $(prr_look_n lookmerge 3 status) $(prr_look_n lookmerge 3 facts)"
expect_eq "LK-1c …and still asks the host: the integration branch fetched, origin/main where it was" "yes|$LK_FETCH" \
  "$([ -f "$R/.git/FETCH_HEAD" ] && echo yes)|$(prr_origin)"
prr_gh pr merge 1 --squash; LK_TIP="$(prr_bare_main)"
prr_look_pass lookmerge 4
expect_eq "LK-2 merged on the host: the very next pass wakes, naming the delivered run" "$PRR_WAKE|yes" \
  "$PASS_RC|$(printf '%s\n' "$PASS_OUT" | /usr/bin/grep -q '^bionic watch: DELIVERED - ' && echo yes)"
expect_contains "LK-2b …the log holds the integrate row's landing as merged, at the host's merge commit" \
  "|ev=published|row=T3|commit=$LK_TIP|kind=close|by=close-out|why=merged|" "$(cat "$L")"
expect_eq "LK-2c …and the run reads delivered" "n=9 state=delivered" "$(prr_log_step)"

prr_watch_world lookgate
prr_look_warm lookgate
prr_look_pass lookgate 3
expect_eq "LK-3 precondition: the third pass over the unchanged run judges nothing" "$PRR_QUIET|0" "$PASS_RC|$(prr_look_n lookgate 3 gate)"
printf 'gate/v1|at=2026-10-11T00:00:00Z|session=%s|asker=lead|category=leaves-the-machine|head=git push origin wave/99-p\n' \
  "$WORLD_SID" >> "$R/.bionic/tmp/gate-$WORLD_SID.state"
prr_look_pass lookgate 4
expect_eq "LK-4 a request denied since the last pass: the pass runs the tick, and wakes with the gate's line" "$PRR_WAKE|yes|yes" \
  "$PASS_RC|$(printf '%s\n' "$PASS_OUT" | /usr/bin/grep -q '^bionic watch: GATE ' && echo yes)|$([ "$(prr_look_n lookgate 4 gate)" -gt 0 ] && echo yes)"

prr_watch_world lookclosed
prr_look_warm lookclosed
prr_gh pr close "$PRR_URL1"
prr_look_pass lookclosed 3
expect_eq "LK-5 the request closed on the host: the pass over the unchanged run is quiet, and opens the person's ask" "$PRR_QUIET||yes" \
  "$PASS_RC|$PASS_OUT|$([ -n "$(prr_ask pr-closed:wave:01-x)" ] && echo yes)"
LK_SEEN="$(prr_origin)"
prr_side lookclosed
prr_look_pass lookclosed 4
expect_eq "LK-6 …the next pass rests, the run waiting only on the person, and makes no fetch" "$PRR_REST|$LK_SEEN" "$PASS_RC|$(prr_origin)"

prr_watch_world lookrow
LK_AT="$(t=$(( $(date +%s) - 60 )); date -u -r "$t" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "@$t" +%Y-%m-%dT%H:%M:%SZ)"
roster_row_fixture session="$WORLD_SID" name=busy agent_id=abusy-1111111111111111 launched_at="$LK_AT" duration="4 hours" \
  deliverable="$R/never-written.md" >> "$R/.bionic/tmp/roster-$WORLD_SID.state"
prr_look_warm lookrow
prr_look_pass lookrow 3
expect_eq "LK-7 a writer out on the roster: three quiet passes over the unchanged run, and the third still judges (its tick ran)" \
  "$PRR_QUIET $PRR_QUIET $PRR_QUIET|yes" "$LK_R1 $LK_R2 $PASS_RC|$([ "$(prr_look_n lookrow 3 gate)" -gt 0 ] && echo yes)"

prr_watch_world lookfresh
git -C "$R" fetch --quiet origin
printf 'run/v1|ev=standing|head=%s|suite=a.test.sh|lines=3|log=/rec/line/T1-a-%s.log|at=2026-10-06T10:00:00Z\n' \
  "$(prr_head)" "$(prr_head | cut -c1-12)" >> "$L"
seal_fixture "$P" "$L"
LK_FR_BEFORE="$(ls "$R/.bionic/tmp" | /usr/bin/grep -c '^tick-digest-')"
: > "$WORLD_ROOT/lookfresh.look"
prr_look_pass lookfresh 1
LK_FR1="$PASS_RC|$([ "$(prr_look_n lookfresh 1 gate)" -gt 0 ] && echo yes)|$LK_FR_BEFORE>$(ls "$R/.bionic/tmp" | /usr/bin/grep -c '^tick-digest-')"
expect_eq "LK-8a precondition: the first pass is quiet, its tick judged, and it wrote no digest" \
  "$PRR_QUIET|yes|0>0" "$LK_FR1"
prr_look_pass lookfresh 2
expect_eq "LK-8 a fresh state folder: the pass after the first quiet pass is quiet, and judges nothing, runs no status pass and no facts answer" \
  "$PRR_QUIET|0 0 0" "$PASS_RC|$(prr_look_n lookfresh 2 gate) $(prr_look_n lookfresh 2 status) $(prr_look_n lookfresh 2 facts)"
printf 'run/v1|ev=standing|head=%s|suite=b.test.sh|lines=2|log=/rec/line/T1-b-%s.log|at=2026-10-06T11:00:00Z\n' \
  "$(prr_head)" "$(prr_head | cut -c1-12)" >> "$L"
prr_look_pass lookfresh 2b
expect_eq "LK-8b …a line appended to the log after the tick's own: the next pass judges" yes "$([ "$(prr_look_n lookfresh 2b gate)" -gt 0 ] && echo yes)"
prr_gh pr merge 1 --squash
prr_look_pass lookfresh 3
expect_eq "LK-9 …and the pass after the merge reads the run as merged: it wakes, naming the merge" "$PRR_WAKE|yes" \
  "$PASS_RC|$(printf '%s\n' "$PASS_OUT" | /usr/bin/grep -q '^bionic watch: DELIVERED - merged' && echo yes)"

section "§DRAFT: a draft waits as any open request does, the wait naming it and the person's act, and the run closes once it merges (AC-17.3)"
# fails-when: the draft is read as closed or merged, so the pass rests on the person's ask or the run closes; the wait
# does not name the draft and that marking it ready is the person's (gh pr ready); or, once it is marked ready and
# merged, the next pass does not close the run.
# FIXTURE FIDELITY: §WAIT's world, `pr-draft: true` set before the publish; the stand-in takes no merge of a draft, as the host takes none.
prr_case8 draftwait
printf 'pr-draft: true\n' >> "$R/.bionic/config.yaml"
: > "$R/.bionic/tmp/roster-$WORLD_SID.state"
prr_approve "$(prr_head)"; prr_publish; prr_owed
prr_gh pr view 1 --json state,isDraft --jq '.state + " " + (.isDraft | tostring)'; DW_ST="$DOOR_OUT"
prr_gh pr merge 1 --merge
expect_eq "DW-0 precondition: the run's request is open on the stand-in as a draft, and the stand-in takes no merge of it" \
  "OPEN true|1" "$DW_ST|$DOOR_RC"
prr_pass
expect_eq "DW-1 the draft open: the pass is quiet and prints nothing, as over any open request" "$PRR_QUIET|" "$PASS_RC|$PASS_OUT"
prr_close check
expect_eq "DW-2 the wait names the draft and the person's act that ends it" "yes" \
  "$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep '^merge: WOULD REFUSE' | /usr/bin/grep -F "$PRR_URL1 is a draft" | /usr/bin/grep -qF "gh pr ready $PRR_URL1" && echo yes)"
expect_eq "DW-2b …and lands nothing: the run still at step 8" "0|n=8 state=open" "$(prr_landed)|$(prr_log_step)"
prr_gh pr ready 1; prr_gh pr merge 1 --merge
prr_pass
expect_eq "DW-3 marked ready and merged: the next pass wakes naming the delivered run, and the run reads delivered" \
  "$PRR_WAKE|yes|n=9 state=delivered" \
  "$PASS_RC|$(printf '%s\n' "$PASS_OUT" | /usr/bin/grep -q '^bionic watch: DELIVERED - ' && echo yes)|$(prr_log_step)"

finish
