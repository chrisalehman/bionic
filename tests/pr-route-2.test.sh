#!/bin/bash
# tests/pr-route-2.test.sh — the pull request route, part 2: the watcher's passes after the merge, the release's tag
# and the wall. The fixture and the helpers both parts call are tests/pr-route.prelude.sh's; its fidelity is stated in
# tests/pr-route.test.sh's header.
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
#   §TAG      the close of a merged, approved run leaves the release's tag on the remote at the merge commit and the
#             run delivered; with no approval in the log, no release named, or the merge not seen, no tag is made; a tag
#             that stands elsewhere is left and said and is never moved; a push the remote refuses holds the close with
#             the person's ask, leaves no tag made, and the close made again once the push can be delivers.
#   §TAG-LAST with a correction row open, or a follow-up request open, the close by hand and from the tick holds and tags
#             nothing, and a dropped correction holds nothing; once the follow-up merged, the tag goes on its merge
#             commit, not on a later tip of the integration branch.
#   §CORRECTION-LAND a correction's tree, made by start once the first request merged by a merge commit, a squash or past
#             another person's commit, lands onto the working branch through ready; born before the merge, its tree is
#             refused; publish holds a code correction until the release approval stands at its head, and sends one of the
#             entry alone on the person's recorded request.
#   §CARRY-END the wait for a queued landing stands while its check runs and answers its carry; a check that ended with
#             no carry is answered at once as uncarried, naming its log.
#   §WALL    publish and correction are the orchestrator's: the Bash wall reads each as a verb a writer may not call.
# Usage: bash tests/pr-route-2.test.sh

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

section "§TAG: the close tags the merge once the release is approved, and never moves a tag (AC-21.1, AC-21.2)"
# fails-when: the close of a merged, approved run leaves the remote with no tag, or one at a commit other than the
# merge's; makes a tag with no release approval in the log, no release named, or the merge not seen; moves a tag that
# stands elsewhere, here or on the remote, or says nothing of it; a refused push leaves a tag made, the run closed, or no
# ask open; or the close made again after the push can be made does not tag and deliver.
# §MERGE's world, the tag `v` plus the release the plan's header names; the refused push is a pre-receive hook on the bare remote.
TG_TAG="v${DOOR_VERSION}"
prr_tag_there() { git -C "$B" rev-parse --verify -q "refs/tags/$TG_TAG^{commit}" 2>/dev/null; }
prr_tag_here() { git -C "$R" rev-parse --verify -q "refs/tags/$TG_TAG^{commit}" 2>/dev/null; }
prr_tag() {  # <commit> [--check] -> DOOR_OUT, DOOR_RC: line_tag_merge's line and answer over the case
  door_run "$R" env PATH="$RH_GHPATH" bash -c '. "$1/line.sh" && line_tag_merge "$2" "$3" "$4" ${5:-}' _ "$PRR_LIB" "$P" "$R" "$1" "${2:-}"
}
prr_tag_refuse() {  # -> the bare remote refuses every tag pushed to it
  printf '#!/bin/sh\nwhile read o n ref; do case "$ref" in refs/tags/*) echo "tags are protected" >&2; exit 1;; esac; done\n' > "$B/hooks/pre-receive" \
    && chmod +x "$B/hooks/pre-receive"
}

prr_case8 taglib
TG_A="$(prr_main)"; TG_B="$(prr_head)"
prr_tag "$TG_A"
expect_eq "TG-1 AC-21.2 no release approval in the log: no tag is made, here or on the remote, and the answer is none" "none|1||" \
  "$(printf '%s' "$DOOR_OUT" | cut -f1)|$DOOR_RC|$(prr_tag_here)|$(prr_tag_there)"
prr_approve "$TG_B"
cp "$P" "$P.keep"; sed '/^release:/d' "$P.keep" > "$P"
prr_tag "$TG_A"
expect_eq "TG-2 AC-21.2 approved, the plan naming no release: no tag is made" "none|1||" \
  "$(printf '%s' "$DOOR_OUT" | cut -f1)|$DOOR_RC|$(prr_tag_here)|$(prr_tag_there)"
mv "$P.keep" "$P"
prr_tag "$TG_A" --check
expect_eq "TG-3 --check: the tag would be made at the commit, and none is" "would|0||" \
  "$(printf '%s' "$DOOR_OUT" | cut -f1)|$DOOR_RC|$(prr_tag_here)|$(prr_tag_there)"
prr_tag "$TG_A"
expect_eq "TG-4 AC-21.1 approved, the release named: the tag is made at the commit and pushed" "tagged|0|$TG_A|$TG_A" \
  "$(printf '%s' "$DOOR_OUT" | cut -f1)|$DOOR_RC|$(prr_tag_here)|$(prr_tag_there)"
prr_tag "$TG_A"
expect_eq "TG-5 the call made again: the tag stands at the commit, and nothing is made" "stands|0|$TG_A|$TG_A" \
  "$(printf '%s' "$DOOR_OUT" | cut -f1)|$DOOR_RC|$(prr_tag_here)|$(prr_tag_there)"
prr_tag "$TG_B"
expect_eq "TG-6 AC-21.2 a commit other than the tag's: the tag is left and said, and stands where it was, here and there" "left|1|$TG_A|$TG_A|yes" \
  "$(printf '%s' "$DOOR_OUT" | cut -f1)|$DOOR_RC|$(prr_tag_here)|$(prr_tag_there)|$(printf '%s' "$DOOR_OUT" | /usr/bin/grep -q "$TG_TAG stands here at ${TG_A:0:12}" && echo yes)"

prr_case8 tagelse
prr_approve "$(prr_head)"; TG_A="$(prr_main)"
git -C "$R" push --quiet origin "$(prr_head):refs/tags/$TG_TAG"
prr_tag "$TG_A"
expect_eq "TG-7 AC-21.2 a tag of the name stands on the remote at another commit: left and said, none made here, the remote's where it was" \
  "left|1||$(prr_head)|yes" \
  "$(printf '%s' "$DOOR_OUT" | cut -f1)|$DOOR_RC|$(prr_tag_here)|$(prr_tag_there)|$(printf '%s' "$DOOR_OUT" | /usr/bin/grep -q "stands on origin at $(prr_head | cut -c1-12)" && echo yes)"

prr_case8 tagfail
prr_approve "$(prr_head)"; TG_A="$(prr_main)"; prr_tag_refuse
prr_tag "$TG_A"
expect_eq "TG-8 a push the remote refuses: the answer is failed, naming the push, and no tag stands here or there" "failed|2|yes||" \
  "$(printf '%s' "$DOOR_OUT" | cut -f1)|$DOOR_RC|$(printf '%s' "$DOOR_OUT" | /usr/bin/grep -q 'push of .* failed: .*tags are protected' && echo yes)|$(prr_tag_here)|$(prr_tag_there)"

prr_watch_world tag
prr_pass
expect_eq "TG-9 AC-21.2 the request open, the merge not seen: the pass is quiet and no tag is made, here or there" "$PRR_QUIET||" \
  "$PASS_RC|$(prr_tag_here)|$(prr_tag_there)"
prr_close run
expect_eq "TG-9b …close-out's run typed by hand holds the same way (exit 0), and makes no tag" "0|1||" \
  "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | grep -c 'the tail runs once the merge is seen$')|$(prr_tag_here)|$(prr_tag_there)"
prr_gh pr merge 1 --squash; TG_TIP="$(prr_bare_main)"
prr_pass
expect_eq "TG-10 AC-21.1 merged and approved: the pass closes the run, and the remote holds the release's tag at the merge commit" \
  "$PRR_WAKE|n=9 state=delivered|$TG_TIP" "$PASS_RC|$(prr_log_step)|$(prr_tag_there)"
expect_eq "TG-10b …the tag is also made in the project, and the account says it was pushed" "$TG_TIP|yes" \
  "$(prr_tag_here)|$(prr_close_out | /usr/bin/grep -q "^tag: $TG_TAG at the merge commit ${TG_TIP:0:12}, pushed to origin" && echo yes)"

prr_watch_world tagdrive
git -C "$R" push --quiet origin "$(prr_head):refs/tags/$TG_TAG"; TG_OLD="$(prr_head)"
prr_gh pr merge 1 --squash
prr_pass
TG_TIP="$(prr_bare_main)"
# The close's own fetch follows a tag into what it downloads, so the project may hold the remote's tag; neither may stand at the merge commit.
expect_eq "TG-11 AC-21.2 a tag of the name stands elsewhere on the remote: the run is closed, the tag left where it was and none made at the merge" \
  "n=9 state=delivered|$TG_OLD|yes" \
  "$(prr_log_step)|$(prr_tag_there)|$([ "$(prr_tag_here)" != "$TG_TIP" ] && echo yes)"
expect_eq "TG-11b …and the account says it was left" "yes" \
  "$(prr_close_out | /usr/bin/grep -qE "^tag: $TG_TAG stands (here|on origin) at ${TG_OLD:0:12}.*left as it is" && echo yes)"

prr_watch_world tagpush
prr_tag_refuse
prr_gh pr merge 1 --squash; TG_TIP="$(prr_bare_main)"
prr_pass
expect_eq "TG-12 a push the remote refuses: the pass wakes saying close-out held, nothing landed, the run still at step 8, no tag made" \
  "$PRR_WAKE|yes|0|n=8 state=open||" \
  "$PASS_RC|$(printf '%s\n' "$PASS_OUT" | /usr/bin/grep -q '^bionic watch: MERGED - close-out held (exit [0-9]*): ' && echo yes)|$(prr_landed)|$(prr_log_step)|$(prr_tag_here)|$(prr_tag_there)"
expect_eq "TG-12b …the person's ask is open, naming the push" "yes" \
  "$(prr_ask hold:merge | /usr/bin/grep -q 'push of .* failed' && echo yes)"
rm -f "$B/hooks/pre-receive"
prr_pass
expect_eq "TG-13 the push can be made: the next pass closes the run and the remote holds the tag at the merge commit" \
  "n=9 state=delivered|$TG_TIP" "$(prr_log_step)|$(prr_tag_there)"

section "§TAG-LAST: the close tags the merge of the release's last pull request, and nothing while it is open (AC-16.3)"
# fails-when: the close, by hand or from the tick, tags or delivers while a correction row stands open or the follow-up
# request is open; a dropped correction holds it; or it tags the integration branch's tip, someone else's change past
# the follow-up's merge, instead of that merge commit.
# FIXTURE FIDELITY: §TAG's watched world; the correction is a step-8 row of the plan, landed by its published event at
# a code commit approved and published after the first request merged, both merged by a merge commit, so the working
# head is on main and the tip reached.
tl_row() {  # -> the plan holds T9, a correction row, open
  awk '{ print } /^\| T3 \| 8 \| integrate/ { print "| T9 | 8 | correction | a correction | — | 10 | REQ-1 | payload/scripts/lib/said.sh | — |" }' \
    "$P" > "$P.n" && mv "$P.n" "$P" && seal_fixture "$P" "$L"
}
tl_ev() { printf 'run/v1|ev=%s|row=T9|%sat=2026-10-05T12:00:00Z\n' "$1" "${2:-}" >> "$L"; seal_fixture "$P" "$L"; }   # <event> [<field>=<value>|]
prr_watch_world tagdrop
prr_gh pr merge 1 --merge; tl_row; tl_ev drop "why=not needed|"
prr_close check
expect_eq "TL-D AC-16.3 a dropped correction holds nothing: the merge is read and the tag would be made" "yes|yes" \
  "$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -q '^merge: .* reachable from origin/main' && echo yes)|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -q '^tag: run would tag' && echo yes)"
prr_watch_world taglast
prr_gh pr merge 1 --merge; TL_M1="$(prr_bare_main)"; tl_row
prr_close run
expect_eq "TL-C AC-16.3 the first request merged and a correction open: the close holds naming T9, tags nothing and delivers nothing" \
  "1|yes|||n=8 state=open" \
  "$(printf '%s\n' "$DOOR_OUT" | grep -c 'the correction row T9 stands open.* the tail runs once the merge is seen$')|$(prr_ask hold:merge | /usr/bin/grep -q 'a correction row stands open' && echo yes)|$(prr_tag_here)|$(prr_tag_there)|$(prr_log_step)"
prr_pass
expect_eq "TL-Cb …and the tick's close reads the same hold: no tag, the run open at step 8" "yes|||n=8 state=open" \
  "$(prr_close_out | grep -q 'the correction row T9 stands open' && echo yes)|$(prr_tag_here)|$(prr_tag_there)|$(prr_log_step)"
prr_code; tl_ev published "commit=$(prr_head)|kind=git|"; prr_approve "$(prr_head)"; prr_publish; prr_owed
prr_gh pr view 2 --json state --jq .state
expect_eq "TL-0 precondition: the follow-up is the run's request, open on the host" "https://example.invalid/pull/2|OPEN" \
  "$(bash "$PRR_READER" "$P" pr | sed -n 's/^url=//p')|$DOOR_OUT"
prr_close run
expect_eq "TL-1 AC-16.3 the first request merged and the follow-up open: the close holds and no tag is made, here or there" "1||" \
  "$(printf '%s\n' "$DOOR_OUT" | grep -c 'the tail runs once the merge is seen$')|$(prr_tag_here)|$(prr_tag_there)"
prr_gh pr merge 2 --merge; TL_M2="$(prr_bare_main)"; prr_side taglast
prr_close run
expect_eq "TL-2 AC-16.3 the follow-up merged, then someone else's change: the tag stands on the remote at the follow-up's merge commit" \
  "$TL_M2|yes" "$(prr_tag_there)|$([ "$TL_M2" != "$TL_M1" ] && [ "$(prr_bare_main)" != "$TL_M2" ] && echo yes)"
[ "$(prr_tag_there)" = "$TL_M2" ] || printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -E '^(merge|tag|close-out)' | sed 's/^/    | /'

section "§CORRECTION-LAND: a correction's tree lands onto the working branch whether its request merged by a merge commit, by a squash, or past another person's commit (AC-16.1)"
# fails-when: start makes no tree once the first request merged, or one off the working head; ready refuses a correction
# row at step 8 once the merge is read, or lets one land before it; the landing conflicts after a squash, or leaves the
# correction off the working branch; publish sends a code correction out before the release approval stands at its
# head, or holds an entry-only one the person's recorded request covers; or the wait for a landing that waited on a full
# gate gives up before its check ends.
# FIXTURE FIDELITY: §TAG-LAST's watched world; the correction row is born by start, its writer's launch is the roster row
# the dispatch wall writes, its commit is made in its tree, and it lands through ready and the line's carry. The host's
# merge is the stand-in's; the other person's commit is pushed from a clone of the bare remote before the merge. A busy
# machine is the world's gate held full by an admitted whole request when ready is said, freed once the landing's own
# request waits behind it: the carry outlives any wait a clock would have set.
CL_SW="$BIONIC_SCRIPTS_DIR/payload/scripts/spawn-worktree.sh"
cl_world() {  # <name> <merge|squash|side|open> -> the world, the first request merged the named way (open: not), T9 in its plan
  prr_watch_world "$1"
  [ "$2" != side ] || prr_side "$1"
  case "$2" in squash) prr_gh pr merge 1 --squash ;; merge|side) prr_gh pr merge 1 --merge ;; esac
  git -C "$R" fetch --quiet origin
  awk '{ print } /^\| T3 \| 8 \| integrate/ { print "| T9 | 8 | correction | a correction. One line more after the merge. · complexity: standard | — | 10 | REQ-1 | payload/scripts/lib/said.sh, tests/correction-row.test.sh, CHANGELOG.md | — |" }' \
    "$P" > "$P.n" && mv "$P.n" "$P"
  printf '\n## T9 — a correction\n\ncause: the person asked for one line more after the merge · belongs: payload/scripts/lib/said.sh · removed by: the row\n' >> "$P"
  seal_fixture "$P" "$L"
  RH_ROOT="$R" RH_PLAN="$P" RH_REC="$R/.bionic/docs/record/wave-x" RH_PLUGIN="$BIONIC_SCRIPTS_DIR/payload" RH_DIR="${R%/project}/rh" RH_STATE="$1"
  RH_LOG="$RH_DIR/rehearsal.log"; mkdir -p "$RH_DIR/logs"
  CL_T="$R/.worktrees/wave-x-T9"; CL_W0="$(prr_head)"
}
cl_start() { door_run "$R" env PATH="$RH_GHPATH" bash "$DOOR_POKER" start T9; CL_START="$DOOR_RC"; }
cl_code() {  # -> the correction's code and its suite, committed in its tree
  printf 'rehearsal_landed() { return 0; }\n# corrected\n' >> "$CL_T/payload/scripts/lib/said.sh"
  printf '#!/bin/bash\n. "$(dirname "$0")/lib/assert.sh"\nsection "the correction holds"\nexpect_eq "one is one" 1 1\nfinish\n' > "$CL_T/tests/correction-row.test.sh"
  git -C "$CL_T" add -A && git -C "$CL_T" commit --quiet -m "the correction"; CL_C="$(git -C "$CL_T" rev-parse HEAD)"
}
cl_gate() { bash -c '. "$1/gate.sh" && shift && "$@"' _ "$PRR_LIB" "$@"; }   # <gate verb> [<arg>...] in the world's gate
# cl_full -> the world's gate full: an admitted whole request, its holder a process of its own that ends it once
# <state>.free stands or the suite is gone.
cl_full() {
  local f="$WORLD_ROOT/$RH_STATE.full"
  rm -f "$f" "$f.free" "$f.waited"
  bash -c '. "$1/gate.sh" && id="$(gate_ask whole cl-full)" && printf "%s\n" "$id" > "$2" || exit 1
    while [ ! -e "$2.free" ] && kill -0 "$3" 2>/dev/null; do sleep 0.1; done; gate_end "$id" 0' _ "$PRR_LIB" "$f" "$$" >/dev/null 2>&1 &
  while [ ! -s "$f" ] && kill -0 "$!" 2>/dev/null; do sleep 0.1; done
}
# cl_free -> the gate freed once the row's check waits behind the full gate, by its own record (`check` state=waiting
# on=whole in the run's log) or by a landing's request waiting in the gate; <state>.full.waited then holds that line.
# Freed too once the check is gone without either.
cl_free() {
  local f="$WORLD_ROOT/$RH_STATE.full" p="" w
  { read -r p < "$RH_REC/line/T9.check.log.pid"; } 2>/dev/null
  while [ -n "$p" ] && kill -0 "$p" 2>/dev/null; do
    w="$(awk 'index($0, "|ev=check|") && index($0, "|state=waiting|") && index($0, "|row=T9|") && index($0, "|on=whole|") { print; exit }' "$L" 2>/dev/null)"
    [ -n "$w" ] || w="$(cl_gate gate_list 2>/dev/null | awk '$2 == "waiting" && $3 == "kind=landing" { print; exit }')"
    [ -z "$w" ] || { printf '%s\n' "$w" > "$f.waited"; break; }
    sleep 0.1
  done
  : > "$f.free"
}
cl_ready() {  # [full] -> CL_OUT CL_RC: the tree's ready, and its carry once queued; full: said with the world's gate full
  local from; from="$(carry_at "$RH_REC/line")"
  _rh_launch T9 T9 >/dev/null 2>&1
  [ "${1:-}" != full ] || cl_full
  door_run "$CL_T" env PATH="$RH_GHPATH" bash "$CL_SW" ready
  local freer=""
  if [ "${1:-}" = full ]; then cl_free & freer="$!"; fi
  carry_answer "$RH_REC/line" T9 "$from" "$DOOR_OUT" "$DOOR_RC"; CL_OUT="$DOOR_OUT"$'\n'"$CARRY_OUT"; CL_RC="$CARRY_RC"
  [ -z "$freer" ] || wait "$freer" 2>/dev/null
}
cl_landed() {  # -> `<landed line>|<the working branch holds the correction>|<the paths it moved by>`
  printf '%s|%s|%s' "$(printf '%s\n' "$CL_OUT" | /usr/bin/grep -c '^LANDED T9 ')" \
    "$(git -C "$R" merge-base --is-ancestor "$CL_C" "$(prr_head)" 2>/dev/null && echo yes)" "$(git -C "$R" diff --name-only "$CL_W0" "$(prr_head)" | paste -sd' ' -)"
}
cl_world clopen open; cl_start
door_run "$R" bash "$CL_SW" create "$CL_W0" wt/wave-x-T9 --for T9; cl_code; cl_ready
expect_eq "CL-0 AC-16.1 a correction row born before the merge: start makes no tree, and the tree made by hand is refused as past the judgment" \
  "1|yes|0" "$CL_START|$(printf '%s\n' "$CL_OUT" | /usr/bin/grep -q 'past-judgment' && echo yes)|$(cl_landed | cut -d'|' -f1)"
cl_world clmerge merge; cl_start; cl_code; cl_ready full
expect_eq "CL-1 AC-16.1 merged by a merge commit: the tree stands on the merge, and the correction lands onto the working branch alone" \
  "0|$(prr_origin)|1|yes|payload/scripts/lib/said.sh tests/correction-row.test.sh" "$CL_START|$(git -C "$R" rev-parse "wt/wave-x-T9~1")|$(cl_landed)"
expect_eq "CL-1a …said with the gate full: the landing's request waited behind it, and the wait for it ended on its carry" "yes|0" \
  "$([ -s "$WORLD_ROOT/clmerge.full.waited" ] && echo yes)|$CL_RC"
[ "$CL_RC" = 0 ] || printf '%s\n' "$CL_OUT" | tail -4 | sed 's/^/    | /'
prr_publish
expect_eq "CL-1b AC-16.2 a correction of code is refused by publish while the release approval stands at the head before it" \
  "1|1" "$DOOR_RC|$(prr_pr_events)"
prr_approve "$(prr_head)"; prr_owed; prr_publish
expect_eq "CL-1c …and once approved at its head, publish opens the run's next request" "0|https://example.invalid/pull/2" \
  "$DOOR_RC|$(bash "$PRR_READER" "$P" pr | sed -n 's/^url=//p')"
cl_world clside side; cl_start; cl_code; cl_ready
expect_eq "CL-2 AC-16.1 merged past another person's commit: the correction lands, and the working branch takes the merged commit with it" \
  "0|1|yes|payload/scripts/lib/said.sh side-clside.txt tests/correction-row.test.sh" "$CL_START|$(cl_landed)"
cl_world clsquash squash; cl_start; cl_code; cl_ready
expect_eq "CL-3 AC-16.1 merged by a squash: the tree's base holds the merged tree over the working head, and the correction lands with no conflict" \
  "0|yes|1|yes|payload/scripts/lib/said.sh tests/correction-row.test.sh" \
  "$CL_START|$(git -C "$R" merge-base --is-ancestor "$CL_W0" "wt/wave-x-T9~1" && [ "$(git -C "$R" rev-parse "wt/wave-x-T9~1^{tree}")" = "$(git -C "$R" rev-parse "$(prr_origin)^{tree}")" ] && echo yes)|$(cl_landed)"
[ "$CL_RC" = 0 ] || printf '%s\n' "$CL_OUT" | tail -4 | sed 's/^/    | /'
# The fixture's release is not prepared (no entry, the manifest at the last version), so the landing's release check
# refuses an entry of its own; the entry-only correction lands here as its published event at its commit.
cl_world clentry merge
awk '!d && /^## [0-9]/ { print "## 99.0.0 — 2026-12-15"; print ""; print "One line more."; print ""; d = 1 } { print }' "$R/CHANGELOG.md" > "$R/c.n" \
  && mv "$R/c.n" "$R/CHANGELOG.md" && git -C "$R" commit --quiet -am "the entry's line"
printf 'run/v1|ev=published|row=T9|commit=%s|kind=git|at=2026-10-05T12:00:00Z\n' "$(prr_head)" >> "$L"; seal_fixture "$P" "$L"
prr_publish; CL_P0="$DOOR_RC"
CL_CFG="${R%/project}/config" CL_FX="$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move"
CL_PJ="$CL_CFG/projects/$(bash -c '. "$1/detect.sh" >/dev/null 2>&1; project_slug "$2"' _ "$PRR_LIB" "$R")"
mkdir -p "$CL_PJ" && cat "$CL_FX/frame.jsonl" > "$CL_PJ/$WORLD_SID.jsonl"
jq -c --arg t "Add the line to the entry." --arg s "$WORLD_SID" '.message.content = $t | .sessionId = $s | .timestamp = "2026-12-01T10:00:00.000Z"' \
  "$CL_FX/typed.jsonl" >> "$CL_PJ/$WORLD_SID.jsonl"
[ -f "$R/.bionic/tmp/loaded-$WORLD_SID.state" ] || printf 'started=2026-12-01T09:00:00Z\ncwd=%s\n' "$R" > "$R/.bionic/tmp/loaded-$WORLD_SID.state"
door_run "$R" env CLAUDE_CONFIG_DIR="$CL_CFG" bash "$DOOR_POKER" correction; CL_CR="$DOOR_RC"; prr_publish
expect_eq "CL-4 AC-16.2 a correction of the entry alone: refused by publish until the person's request is recorded, then sent on it with no approval at its head, as the next request" \
  "1|0|0|https://example.invalid/pull/2" "$CL_P0|$CL_CR|$DOOR_RC|$(bash "$PRR_READER" "$P" pr | sed -n 's/^url=//p')"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -4 | sed 's/^/    | /'

section "§CARRY-END: the wait for a queued landing ends on its check's own end, and a check that ended with no carry is said"
# fails-when: the wait returns while the check still runs and has not said carried; or a check that ended with no carried
# line leaves the wait running, or is read as a landing, or is answered with no word naming its log.
# FIXTURE FIDELITY: SYNTHESIZED — a line directory holding a check log and its `.pid`, as detach_start writes them; the
# check is a process of the suite's own that appends its carry before it ends, or one that ends with none.
CE_D="$WORLD_ROOT/carry-end"; mkdir -p "$CE_D"
printf 'carry T9 c0ffee\n' > "$CE_D/T9.check.log"; mkfifo "$CE_D/go.fifo"
( read -r _ < "$CE_D/go.fifo"; printf 'LANDED T9 c0ffee\ncarried T9 rc=0\n' >> "$CE_D/T9.check.log" ) &
CE_P="$!"; printf '%s\n' "$CE_P" > "$CE_D/T9.check.log.pid"
( carry_answer "$CE_D" T9 "" "QUEUED T9 c0ffee — carried" 0; printf '%s|%s' "$CARRY_RC" "$CARRY_OUT" > "$CE_D/answer" ) &
CE_W="$!"
CE_EARLY="$(kill -0 "$CE_W" 2>/dev/null && [ ! -e "$CE_D/answer" ] && echo waiting)"
printf 'go\n' > "$CE_D/go.fifo"; wait "$CE_W"
expect_eq "CE-1 a check still running: the wait stands until it says carried, then answers its carry" "waiting|0|LANDED T9 c0ffee" \
  "$CE_EARLY|$(cat "$CE_D/answer")"
printf 'carry T9 c0ffee\n' > "$CE_D/T9.check.log"
bash -c 'exit 0' & CE_P="$!"; wait "$CE_P"; printf '%s\n' "$CE_P" > "$CE_D/T9.check.log.pid"
carry_answer "$CE_D" T9 "" "QUEUED T9 c0ffee — carried" 0; CE_RC=$?
expect_eq "CE-2 a check that ended with no carry: the wait answers at once, uncarried, naming its log" \
  "1|uncarried|UNCARRIED T9 — its check ended with no carry; its words are in $CE_D/T9.check.log" "$CE_RC|$CARRY_RC|$CARRY_OUT"

section "§WALL: publish and correction are the orchestrator's verbs"
# fails-when: the Bash wall's reader of the verbs a writer may not call does not read publish as one, or reads a verb
# the writer may call (rulings) as one.
WL() { bash -c '. "$1/git-argv.sh" && . "$1/walls.sh" && _wall_poker_contract_verb "$2"; r=$?; printf "%s|%s" "$r" "$_WALL_POKER_VERB"' \
  _ "$PRR_LIB" "$1" 2>/dev/null; }
expect_eq "WL-0 the reader answers a listed verb, amend, as one" "0|amend" "$(WL 'bash hooks/session-poker.sh amend w-T1 --reason x')"
expect_eq "WL-1 the wall reads 'bash hooks/session-poker.sh publish' as a verb only the orchestrator calls" "0|publish" \
  "$(WL 'bash hooks/session-poker.sh publish')"
expect_eq "WL-2 …and reads a writer's own read, rulings, as none" "1|" "$(WL 'bash hooks/session-poker.sh rulings w-T1')"
expect_eq "WL-3 …and reads standing, which opens the person's ask, as one" "0|standing" "$(WL 'bash hooks/session-poker.sh standing give approval:x')"
expect_eq "WL-4 …and reads correction, which records the person's request past the release approval, as one" "0|correction" \
  "$(WL 'bash hooks/session-poker.sh correction')"

finish
