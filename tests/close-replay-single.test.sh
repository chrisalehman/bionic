#!/bin/bash
# Tests for a run rehearsed at rigor: single to the Verify gate (tests/lib/rehearsal.sh `rehearse single-verify`);
# the log readers it calls are tests/close-replay.prelude.sh's.
#
#   §SINGLE   `rehearse single-verify` stands at step 5, its criterion discharged by the walk under the critic's review

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/close-replay.prelude.sh"

section "§SINGLE: the single-rigor run reaches the Verify gate, its criterion discharged by the walk"
# fails-when: the single-rigor state does not build, is not rigor: single at current: 5 with the build's criterion
# discharged by the walk under the critic's verdict, or the evidence review is registered on another row than the critic's.
SG_DIR=""; SG_RC=0; SG_PLAN=""
if [ "$CR_LOADED" = 1 ]; then
  # planted busy (load 14 on 8 cores): a rehearsed landing's verdict never turns on the load
  SG_DIR="$(BIONIC_PROBE_CORES=8 BIONIC_PROBE_BUSY_CORES=14 BIONIC_PROBE_BUSY_CORES_5M=14 \
    world_get rh-single-verify rh_world single-verify 2> "$WORLD_ROOT/single-verify.err")/single-verify" && SG_PLAN="$(cat "$SG_DIR/plan")" || SG_RC=1
else
  SG_RC=127
fi
expect_eq "SG-1 the single-rigor rehearsal reaches its state (rehearse exit 0, its plan printed)" "0|yes" \
  "$SG_RC|$([ -n "$SG_PLAN" ] && [ -f "$SG_PLAN" ] && echo yes)"
if [ "$SG_RC" = 0 ] && [ -f "$SG_PLAN" ]; then
  expect_eq "SG-2 the plan is the single-rigor fixture's: its frontmatter says rigor: single" "single" \
    "$(awk '/^---$/ { n++; next } n == 1 && /^rigor:/ { sub(/^rigor:[[:space:]]*/, ""); print }' "$SG_PLAN")"
  expect_eq "SG-3 the run stands at the Verify gate: step 5 in its log, and its page at 15 holds no state section" "n=5|15|no" \
    "$(bash "$BIONIC_SCRIPTS_DIR/payload/scripts/reader.sh" "$SG_PLAN" step | head -1)|$(sed -n 's/^canonical_sdlc_version: //p' "$SG_PLAN")|$(/usr/bin/grep -q '^## SDLC State' "$SG_PLAN" && echo yes || echo no)"
  SG_CELL="$(bash -c '. "$1/payload/scripts/lib/reader.sh" && reader_cells "$2" "$3"' _ "$BIONIC_SCRIPTS_DIR" "$SG_PLAN" \
    "$(git -C "$SG_DIR/project" rev-parse --verify -q "refs/heads/$DOOR_BRANCH")" | awk -F'\037' '$1 == "AC-1.1" { print $2 "|" $3 "|" $5 "|" $6 }')"
  expect_eq "SG-4 the build's criterion reads discharged by the walk's proof, its verdict the critic's evidence review at the head" \
    "discharged|proof|record/wave-x/walk.md|CONFIRMED" "$SG_CELL"
  SG_NAMES="$(cr_names < "$SG_DIR/rehearsal.log" | cut -d'|' -f2-)"
  SG_WANT='spawn-worktree.sh ready|session-poker.sh proof-add review|session-poker.sh proof-add walk|session-poker.sh current'
  expect_eq "SG-5 the log names the verbs that brought it there, and none asked for a whole run or recorded one by hand" \
    "$SG_WANT|0" "$(printf '%s\n' "$SG_NAMES" | cr_held "$SG_WANT")|$(printf '%s\n' "$SG_NAMES" | /usr/bin/grep -cE 'session-poker\.sh (regression-run|proof-add regression)' || :)"
  SG_HEAD="$(git -C "$SG_DIR/project" rev-parse --verify -q "refs/heads/$DOOR_BRANCH")"
  SG_FOLLOW="$(bash -c '. "$1/payload/scripts/lib/loader.sh" && bionic_need line.sh line_record && bionic_need reader.sh reader_kinds \
    && reader_kinds "$(line_record "$2")" follow -v h="$3" "$4"' _ "$BIONIC_SCRIPTS_DIR" "$SG_PLAN" "$SG_HEAD" \
    'line_kv("head") == h { print line_kv("result") "|" line_kv("log") }')"
  expect_eq "SG-5b the regression proof at the head is the follower's own: its green at that version and the proof citing its log" \
    "green|record/wave-x/follow-$SG_HEAD.log|record/wave-x/follow-$SG_HEAD.log" \
    "$SG_FOLLOW|$(cr_proofs "$SG_PLAN" | sed -n "s/^proved: kind=regression head=$SG_HEAD .* evidence=\([^ ]*\) .*/\1/p" | tail -1)"
  SG_READER="$(cr_proofs "$SG_PLAN" | sed -n 's/^proved: kind=review .* question=evidence reader=\([^ ]*\) .*/\1/p' | tail -1)"
  expect_eq "SG-7 the evidence question was read by the critic: its proof line names a reader whose roster row is bionic:critic, dealt evidence" \
    "w-evidence-whole|bionic:critic|evidence" \
    "$SG_READER|$(/usr/bin/grep -h "|name=${SG_READER:-none}|" "$SG_DIR"/project/.bionic/tmp/roster-*.state 2>/dev/null | tail -1 | tr '|' '\n' | sed -n 's/^subagent_type=//p;s/^questions=//p' | paste -sd'|' -)"
else
  printf '    the single-rigor rehearsal stopped; rehearse said:\n'
  sed 's/^/    | /' "$WORLD_ROOT/single-verify.err" 2>/dev/null | cut -c1-400 | tail -12
fi

finish
