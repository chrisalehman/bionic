#!/bin/bash
# tests/pr-route-2.test.sh — the pull request route, part 2: the release's tag, a correction's landing and the wall. The
# fixture and the helpers every part calls are tests/pr-route.prelude.sh's; its fidelity is stated in
# tests/pr-route.test.sh's header.
#   §TAG      the close of a merged, approved run leaves the release's tag on the remote at the merge commit and the
#             run delivered; with no approval of the plan's version in the log the close is held and no tag is made; with
#             no release named, or the merge not seen, no tag is made; a tag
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
#   §WALL    release and correction are the orchestrator's: the Bash wall reads each as a verb a writer may not call.

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/pr-route.prelude.sh"

# The release's tag is `v` and the release the plan's header names.
TG_TAG="v${DOOR_VERSION}"
prr_tag_there() { git -C "$B" rev-parse --verify -q "refs/tags/$TG_TAG^{commit}" 2>/dev/null; }
prr_tag_here() { git -C "$R" rev-parse --verify -q "refs/tags/$TG_TAG^{commit}" 2>/dev/null; }

section "§TAG: the close tags the merge once the release is approved, and never moves a tag (AC-21.1, AC-21.2)"
# fails-when: the close of a merged, approved run leaves the remote with no tag, or one at a commit other than the
# merge's; makes a tag with no release approval in the log, or one that names another version or none, or with no
# release named, or the merge not seen; answers an approval missing or of another version as none, so the close goes
# on untagged (TG-1, TG-1b, TG-1c); release leaves a standing approval that names no version as it is (TG-6b); moves a
# tag that stands elsewhere, here or on the remote, or says nothing of it; a refused push leaves a tag made, the run
# closed, or no ask open; or the close made again after the push can be made does not tag and deliver.
# §MERGE's world; the refused push is a pre-receive hook on the bare remote.
prr_tag() {  # <commit> [--check] -> DOOR_OUT, DOOR_RC: line_tag_merge's line and answer over the case
  door_run "$R" env PATH="$RH_GHPATH" bash -c '. "$1/line.sh" && line_tag_merge "$2" "$3" "$4" ${5:-}' _ "$PRR_LIB" "$P" "$R" "$1" "${2:-}"
}
tg_unversioned() {  # <head> -> the release approved at it as an older release recorded it, naming no version
  bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_approval_event "$2" release by=fixture "head=$3" said=approved' _ "$PRR_LIB" "$P" "$1"
}
prr_tag_refuse() {  # -> the bare remote refuses every tag pushed to it
  printf '#!/bin/sh\nwhile read o n ref; do case "$ref" in refs/tags/*) echo "tags are protected" >&2; exit 1;; esac; done\n' > "$B/hooks/pre-receive" \
    && chmod +x "$B/hooks/pre-receive"
}

prr_case8 taglib
TG_A="$(prr_main)"; TG_B="$(prr_head)"
prr_tag "$TG_A"
expect_eq "TG-1 AC-21.2 no release approval in the log: no tag is made, here or on the remote, and the answer is refused, naming the release command" \
  "refused|2|||yes" \
  "$(printf '%s' "$DOOR_OUT" | cut -f1)|$DOOR_RC|$(prr_tag_here)|$(prr_tag_there)|$(printf '%s' "$DOOR_OUT" | /usr/bin/grep -qF "holds no release approval, so $TG_TAG is not made; the person approves the release of $DOOR_VERSION by: session-poker.sh release $DOOR_VERSION" && echo yes)"
prr_approve "$TG_B" 1.2.3; prr_tag "$TG_A"
expect_eq "TG-1b an approval of another version: refused, naming it, and no tag is made" "refused|2|||yes" \
  "$(printf '%s' "$DOOR_OUT" | cut -f1)|$DOOR_RC|$(prr_tag_here)|$(prr_tag_there)|$(printf '%s' "$DOOR_OUT" | /usr/bin/grep -qF 'the release approval names 1.2.3' && echo yes)"
tg_unversioned "$TG_B"; prr_tag "$TG_A"
expect_eq "TG-1c an approval an older release wrote, naming no version, fails closed: refused, and no tag is made" "refused|2|||yes" \
  "$(printf '%s' "$DOOR_OUT" | cut -f1)|$DOOR_RC|$(prr_tag_here)|$(prr_tag_there)|$(printf '%s' "$DOOR_OUT" | /usr/bin/grep -qF 'the release approval names no version' && echo yes)"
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

prr_case8 tagver
rh_prove "$P" "$(prr_head)"; tg_unversioned "$(prr_head)"; prr_publish
expect_eq "TG-6b release over an approval naming no version records the person's yes again, naming the version, so the close can tag it" \
  "0|1" "$DOOR_RC|$(/usr/bin/grep -c "|ev=approval|key=release|.*|version=$DOOR_VERSION|" "$L" | tr -d ' ')"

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
  awk '{ print } /^\| T3 \| 8 \| integrate/ { print "| T9 | 8 | correction | a correction | — | 10 | REQ-1 | payload/scripts/lib/english.sh | — |" }' \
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
prr_code; tl_ev published "commit=$(prr_head)|kind=git|"; prr_approve "$(prr_head)"; prr_owed; prr_publish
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
# request waits behind it: the carry outlives any wait a clock would have set. The machine under that gate is planted
# quiet: a gate on the host's reading waits while the host is busy, as it is whenever this file runs beside others.
world_machine 8 8192 30 1.0
CL_SW="$BIONIC_SCRIPTS_DIR/payload/scripts/spawn-worktree.sh"
cl_world() {  # <name> <merge|squash|side|open> -> the world, the first request merged the named way (open: not), T9 in its plan
  prr_watch_world "$1"
  [ "$2" != side ] || prr_side "$1"
  case "$2" in squash) prr_gh pr merge 1 --squash ;; merge|side) prr_gh pr merge 1 --merge ;; esac
  git -C "$R" fetch --quiet origin
  awk '{ print } /^\| T3 \| 8 \| integrate/ { print "| T9 | 8 | correction | a correction. One line more after the merge. · complexity: standard | — | 10 | REQ-1 | payload/scripts/lib/english.sh, tests/correction-row.test.sh, CHANGELOG.md | — |" }' \
    "$P" > "$P.n" && mv "$P.n" "$P"
  printf '\n## T9 — a correction\n\ncause: the person asked for one line more after the merge · belongs: payload/scripts/lib/english.sh · removed by: the row\n' | plan_fixture_add "$P"
  seal_fixture "$P" "$L"
  RH_ROOT="$R" RH_PLAN="$P" RH_REC="$R/.bionic/docs/record/wave-x" RH_PLUGIN="$BIONIC_SCRIPTS_DIR/payload" RH_DIR="${R%/project}/rh" RH_STATE="$1"
  RH_LOG="$RH_DIR/rehearsal.log"; mkdir -p "$RH_DIR/logs"
  CL_T="$R/.worktrees/wave-x-T9"; CL_W0="$(prr_head)"
}
cl_start() { door_run "$R" env PATH="$RH_GHPATH" bash "$DOOR_POKER" start T9; CL_START="$DOOR_RC"; }
cl_code() {  # -> the correction's code and its suite, committed in its tree
  printf 'rehearsal_landed() { return 0; }\n# corrected\n' >> "$CL_T/payload/scripts/lib/english.sh"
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
# cl_free -> the gate freed once a landing's request waits in the gate, <state>.full.waited then holding that line, or
# once the row's check is gone without one.
cl_free() {
  local f="$WORLD_ROOT/$RH_STATE.full" p="" w
  { read -r p < "$RH_REC/line/T9.check.log.pid"; } 2>/dev/null
  while [ -n "$p" ] && kill -0 "$p" 2>/dev/null; do
    w="$(cl_gate gate_list 2>/dev/null | awk '$2 == "waiting" && $3 == "kind=landing" { print; exit }')"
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
  "0|$(prr_origin)|1|yes|payload/scripts/lib/english.sh tests/correction-row.test.sh" "$CL_START|$(git -C "$R" rev-parse "wt/wave-x-T9~1")|$(cl_landed)"
expect_eq "CL-1a …said with the gate full: the full request held the gate, and the landing asked no room behind it and landed" "yes||0" \
  "$([ -s "$WORLD_ROOT/clmerge.full" ] && echo yes)|$([ -s "$WORLD_ROOT/clmerge.full.waited" ] && echo yes)|$CL_RC"
[ "$CL_RC" = 0 ] || printf '%s\n' "$CL_OUT" | tail -4 | sed 's/^/    | /'
prr_publish
expect_eq "CL-1b AC-16.2 a correction of code is refused by publish while the release approval stands at the head before it" \
  "1|1" "$DOOR_RC|$(prr_pr_events)"
prr_approve "$(prr_head)"; prr_owed; prr_publish
expect_eq "CL-1c …and once approved at its head, publish opens the run's next request" "0|https://example.invalid/pull/2" \
  "$DOOR_RC|$(bash "$PRR_READER" "$P" pr | sed -n 's/^url=//p')"
cl_world clside side; cl_start; cl_code; cl_ready
expect_eq "CL-2 AC-16.1 merged past another person's commit: the correction lands, and the working branch takes the merged commit with it" \
  "0|1|yes|payload/scripts/lib/english.sh side-clside.txt tests/correction-row.test.sh" "$CL_START|$(cl_landed)"
cl_world clsquash squash; cl_start; cl_code; cl_ready
expect_eq "CL-3 AC-16.1 merged by a squash: the tree's base holds the merged tree over the working head, and the correction lands with no conflict" \
  "0|yes|1|yes|payload/scripts/lib/english.sh tests/correction-row.test.sh" \
  "$CL_START|$(git -C "$R" merge-base --is-ancestor "$CL_W0" "wt/wave-x-T9~1" && [ "$(git -C "$R" rev-parse "wt/wave-x-T9~1^{tree}")" = "$(git -C "$R" rev-parse "$(prr_origin)^{tree}")" ] && echo yes)|$(cl_landed)"
[ "$CL_RC" = 0 ] || printf '%s\n' "$CL_OUT" | tail -4 | sed 's/^/    | /'
# The fixture's release is not prepared (no entry, the manifest at the last version), so the landing's release check
# refuses an entry of its own; the entry-only correction lands here as its published event at its commit.
cl_world clentry merge
awk '!d && /^## [0-9]/ { print "## 99.0.0 — 2026-12-15"; print ""; print "One line more."; print ""; d = 1 } { print }' "$R/CHANGELOG.md" > "$R/c.n" \
  && mv "$R/c.n" "$R/CHANGELOG.md" && git -C "$R" commit --quiet -am "the entry's line"
printf 'run/v1|ev=published|row=T9|commit=%s|kind=git|at=2026-10-05T12:00:00Z\n' "$(prr_head)" >> "$L"; seal_fixture "$P" "$L"
cl_appr() { /usr/bin/grep -c '|ev=approval|key=release|' "$L" | tr -d ' '; }
CL_A0="$(cl_appr)"; door_run "$R" bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$DOOR_POKER" correction; CL_CR="$DOOR_RC"; prr_publish
expect_eq "CL-4 AC-16.2 a correction of the entry alone: recorded, then released with no new approval at its head, as the next request" \
  "0|0|$CL_A0|https://example.invalid/pull/2" "$CL_CR|$DOOR_RC|$(cl_appr)|$(bash "$PRR_READER" "$P" pr | sed -n 's/^url=//p')"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -4 | sed 's/^/    | /'
expect_eq "CL-5 each request the world's gate admitted read the planted machine, never the host's load" "1.0" \
  "$(sed -n 's/^load=//p' "$BIONIC_GATE_DIR"/requests/[0-9]* 2>/dev/null | sort -u | paste -sd' ' -)"
# A caller that set the world's root and named no store is still given the world's: the child's home is scratch, so a store
# under it would be the machine's own.
CL_PS="$WORLD_ROOT/preset"; mkdir -p "$CL_PS/home" && CL_PS="$(cd "$CL_PS" && pwd -P)"
CL_PO="$(env -u BIONIC_GATE_DIR -u CLAUDE_CONFIG_DIR HOME="$CL_PS/home" WORLD_ROOT="$CL_PS" /bin/bash -c \
  '. "$1/tests/lib/resolve-roots.sh" && . "$1/tests/pr-route.prelude.sh" && . "$PRR_LIB/gate.sh" && id="$(gate_ask whole preset-key)" \
   && printf "%s|%s\n" "$(gate_dir)" "$([ -e "$(gate_dir)/requests/$id" ] && echo yes)"; gate_end "$id" 0 2>/dev/null' \
  "$BIONIC_SCRIPTS_DIR/tests/pr-route-2.test.sh" "$BIONIC_SCRIPTS_DIR" 2>&1 | tail -1)"
expect_eq "CL-5a a whole ask under a root the caller set before the prelude lands in a store under that root, never the home's" \
  "$CL_PS/gate|yes|no" "$CL_PO|$([ -e "$CL_PS/home/.claude/bionic/gate" ] && echo yes || echo no)"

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

section "§WALL: release and correction are the orchestrator's verbs"
# fails-when: the Bash wall's reader of the verbs a writer may not call does not read release as one, or reads a verb
# the writer may call (rulings) as one.
WL() { bash -c '. "$1/git-argv.sh" && . "$1/walls.sh" && _wall_poker_contract_verb "$2"; r=$?; printf "%s|%s" "$r" "$_WALL_POKER_VERB"' \
  _ "$PRR_LIB" "$1" 2>/dev/null; }
expect_eq "WL-0 the reader answers a listed verb, amend, as one" "0|amend" "$(WL 'bash hooks/session-poker.sh amend w-T1 --reason x')"
expect_eq "WL-1 the wall reads 'bash hooks/session-poker.sh release 9.9.9', a verb the table of acts asks, as one only the orchestrator calls" "0|release" \
  "$(WL 'bash hooks/session-poker.sh release 9.9.9')"
expect_eq "WL-2 …and reads a writer's own read, rulings, as none" "1|" "$(WL 'bash hooks/session-poker.sh rulings w-T1')"
expect_eq "WL-3 …and reads standing, which opens the person's ask, as one" "0|standing" "$(WL 'bash hooks/session-poker.sh standing give approval:x')"
expect_eq "WL-4 …and reads correction, which records the person's request past the release approval, as one" "0|correction" \
  "$(WL 'bash hooks/session-poker.sh correction')"

finish
