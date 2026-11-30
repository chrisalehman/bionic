#!/bin/bash
# The clean run state, reached by playing a small run forward through the real commands.
#
#   §CLEAN            mid-build, nothing owed: the sheet says so
#   §TRUE             the person accepting the release reads a pace taken in minutes, a close that is not
#                     weeks out, a held task naming what it waits on, and a card head with no invented wave
#   §FACTS            three goals declared, met, not met and not measured; a close at 1× under three landings;
#                     the suites and the whole run named
#   §SEALED           after every verb and landing the run's log is the tool's copy, and its gate reads no change
#   §GATE             a rehearsed world whose own gate is full stops at its landing's WAITING
#   §WORLDS           a world is built once a run, read-only, and each asker's copy reads as the build does
# Usage: bash tests/rehearsal.test.sh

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

section "§CLEAN: mid-build, nothing owed"
# fails-when: the state is not reached through the commands, its sheet shows an ask, or its card fails its check.
rt_state clean
expect_eq "CL-1 rehearse reaches the state and prints the sandbox's plan (exit 0)" "0|yes" \
  "$RT_RC|$([ -f "$RT_PLAN" ] && echo yes)"
if [ "$RT_RC" = 0 ]; then
  expect_eq "CL-1b …through the build row's ready, the release row launched" "yes|yes" \
    "$([ "$(rt_ran 'spawn-worktree.sh ready')" -ge 1 ] && echo yes)|$([ "$(rt_ran 'dispatch event')" -ge 2 ] && echo yes)"
  rt_sheet_and_card CL "" "" ""
fi


section "§TRUE: the sheet of the clean state reads true to the person who accepts the release on it"
# The plan is approved when the rehearsal starts, as a person approves it just before the build.
# fails-when: the plan carries an approval from weeks before, so the pace reads hundreds of hours; a held task says it is building; the head names a wave the plan lacks.
rt_true_state clean

section "§FACTS: the sheet's facts read true: every line a measurement naming what it measures, its unit and its source; every goal the plan declares, a close not scaled by fewer than three landed tasks, the suites and the whole run named"
# The plan declares three goals measured by records: one written passing, one failing, one never written.
# fails-when: a measured line names no measure, unit and source; a goal reads another status; a landed task scales the close; a failed review counts twice; a note counts reads it leaves out.
rt_facts_state clean

section "§SEALED: every verb and landing of the rehearsed run leaves its log the tool's copy, and its gate reads no change"
# fails-when: a writer of the run's log, a verb or a landing, writes a line outside the appender, so the log is not its copy.
SE="$RT_DIR/copies"; SE_GATE() { jq -n --arg s "$WORLD_SID" --arg c "$RT_ROOT" '{session_id:$s, cwd:$c, hook_event_name:"PreToolUse",
  tool_name:"Bash", tool_input:{command:"git commit -m x"}}' | (cd "$RT_ROOT" && CLAUDE_CODE_SESSION_ID="$WORLD_SID" CLAUDE_PROJECT_DIR= \
  bash "$RT_ROOT/hooks/bash-walls.sh" 2>&1 >/dev/null) | head -1; }
expect_eq "SE-1 the build row's landing left the run's log its copy" "the build row says ready|same" "$(/usr/bin/grep '^the build row says ready|' "$SE")"
expect_eq "SE-2 …and no command of the run left it anything but its copy or with none" "" "$(/usr/bin/grep -v '|same$' "$SE" | /usr/bin/grep -v '|none$')"
expect_eq "SE-3 a commit through the sandbox's gate is not refused for a change" "" "$(SE_GATE | /usr/bin/grep 'outside the tool\|is gone')"
SE_L="$RT_ROOT/.bionic/docs/record/wave-x/run.log"; printf 'run/v1|ev=step|n=9|at=z\n' >> "$SE_L"; SE_G="$(SE_GATE)"
expect_eq "SE-3b …nor once a line is added by hand, which its read moves aside" "|0|1" \
  "$(printf '%s' "$SE_G" | /usr/bin/grep 'outside the tool\|is gone')|$(/usr/bin/grep -c '|n=9|at=z' "$SE_L")|$(/usr/bin/grep -c '|n=9|at=z' "$SE_L.hand" 2>/dev/null)"

section "§GATE: a rehearsed world whose own gate is full stops at the build row's landing"
# fails-when: the rehearsal takes a queued row as a landing, or its world's gate ignores its own config.
mkdir -p "$WORLD_ROOT/full/config/bionic" && printf '1\n' > "$WORLD_ROOT/full/config/bionic/share"
GA_RC=0; ( RH_WITHIN=5 rehearse single-verify "$WORLD_ROOT/full" ) > /dev/null 2> "$WORLD_ROOT/full.err" || GA_RC=$?
expect_eq "GA-1 a share of 1% under 30% used admits nothing: rehearse stops (exit 1)" "1" "$GA_RC"
expect_contains "GA-1b …at the build row's ready, whose carry never ended, read from its line, not its exit" "the build row says ready did not land: UNCARRIED T1 " "$(cat "$WORLD_ROOT/full.err")"

section "§WORLDS: a world is built once a run, read-only, and each asker's copy reads as the build does"
# fails-when: world_relocate leaves out the worktree repair, so the copy's tree is the store's; a worktree whose folder is gone stops the copy; world_get's lock is dropped, so two askers build one name twice; a failed build is built again; the runner hands its suites no store or cannot remove it.
. "$(dirname "$0")/lib/worlds.sh"
WD_COUNT="$WORLD_ROOT/wd-built"; export WD_COUNT
wd_slow() { printf 'x\n' >> "$WD_COUNT"; sleep 1; git init -q "$1/r"; }
wd_fail() { printf 'x\n' >> "$WD_COUNT"; echo "no world today"; return 3; }
wd_door() { door_world "$1/door" > /dev/null && door_piece "$1/door" T1 > /dev/null; }
wd_read() { bash -c '. "$1/worktree.sh" && . "$1/reader.sh" || exit 9; worktree_checkout_of "$2/door" wt/T1; echo " rc=$?"
  reader_q_status "$2/door/$3" T1' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$1" "$DOOR_PLAN_REL" 2>&1 | sed "s|$1|<W>|g"; }
wd_store() { WD_S="$WORLD_ROOT/wd-store-$1"; mkdir -p "$WD_S" && printf '%s\n' "${2:-$(cd "$BIONIC_SCRIPTS_DIR" && pwd -P)}" > "$WD_S/tree"; : > "$WD_COUNT"; }
wd_built() { wc -l < "$WD_COUNT" | tr -d ' '; }

wd_store lock
( BIONIC_TEST_WORLDS="$WD_S" world_get slow wd_slow > "$WORLD_ROOT/wd-a" 2>&1 ) & WD_P=$!
( BIONIC_TEST_WORLDS="$WD_S" world_get slow wd_slow > "$WORLD_ROOT/wd-b" 2>&1 ) & WD_Q=$!
wait "$WD_P"; WD_PR=$?; wait "$WD_Q"; WD_QR=$?
WD_A="$(cat "$WORLD_ROOT/wd-a")" WD_B="$(cat "$WORLD_ROOT/wd-b")"
expect_eq "WO-1 two askers at once each get a world (exit 0) and the builder ran once" "0|0|1" "$WD_PR|$WD_QR|$(wd_built)"
expect_eq "WO-1b …one ready in the store, and two copies of its repository at two paths" "1|yes|yes|yes" \
  "$(ls "$WD_S"/slow.*/ready 2>/dev/null | wc -l | tr -d ' ')|$([ -d "$WD_A/r/.git" ] && echo yes)|$([ -d "$WD_B/r/.git" ] && echo yes)|$([ "$WD_A" != "$WD_B" ] && echo yes)"
expect_eq "WO-2 the built world is read-only and the copy is writable" "no|yes" \
  "$( (: > "$(echo "$WD_S"/slow.*/world)/r/x") 2>/dev/null && echo yes || echo no)|$( (: > "$WD_A/r/x") 2>/dev/null && echo yes || echo no)"

wd_store door
WD_C="$(BIONIC_TEST_WORLDS="$WD_S" world_get door-piece wd_door 2> "$WORLD_ROOT/wd-door.err")"; WD_CR=$?
WD_FRESH="$(wd_read "$(echo "$WD_S"/door-piece.*/world)")"
expect_eq "WO-3 the door world with a row's tree is built and copied (exit 0)" "0" "$WD_CR"
expect_contains "WO-3b the build reads its row's tree at its own root, on the row's branch" "<W>/door/.worktrees/T1 rc=0" "$WD_FRESH"
expect_contains "WO-3c …and the row's status from its log" "branch=wt/T1" "$WD_FRESH"
expect_eq "WO-3d the copy reads the same through the same reader, its own root for the build's" "$WD_FRESH" "$(wd_read "$WD_C")"
wd_gone() { wd_door "$1" && rm -rf "$1/door/.worktrees/T1"; }
WD_G="$(BIONIC_TEST_WORLDS="$WD_S" world_get gone wd_gone 2>&1)"; WD_GR=$?
expect_eq "WO-3e a world holding a row tree git lists with its folder gone is copied (exit 0) and reads as its build" \
  "0|$(wd_read "$(echo "$WD_S"/gone.*/world)")" "$WD_GR|$(wd_read "$WD_G")"

wd_store fail
WD_F1="$(BIONIC_TEST_WORLDS="$WD_S" world_get broken wd_fail 2>&1)"; WD_F1R=$?
WD_F2="$(BIONIC_TEST_WORLDS="$WD_S" world_get broken wd_fail 2>&1)"; WD_F2R=$?
expect_eq "WO-4 a failed build fails both askers (exit 1) and is built once" "1|1|1" "$WD_F1R|$WD_F2R|$(wd_built)"
expect_contains "WO-4b …the second asker prints the first build's line" "world_get: broken failed rc=3 log=" "$WD_F2"
expect_contains "WO-4c …and its log" "no world today" "$WD_F2"

wd_store other /elsewhere
WD_H1="$(unset BIONIC_TEST_WORLDS; world_get slow wd_slow)"; WD_H2="$(BIONIC_TEST_WORLDS="$WD_S" world_get slow wd_slow)"
expect_eq "WO-5 by hand, and under a store of another tree, each asker builds its own" "2|yes|yes|0" \
  "$(wd_built)|$([ -d "$WD_H1/r/.git" ] && echo yes)|$([ -d "$WD_H2/r/.git" ] && echo yes)|$(ls "$WD_S" | /usr/bin/grep -c '^slow\.')"

WD_W="$WORLD_ROOT/wd-tree"
mkdir -p "$WD_W/tests/lib" "$WD_W/payload/scripts/lib"
cp "$BIONIC_SCRIPTS_DIR/tests/run.sh" "$WD_W/tests/"
for f in resolve-roots assert world worlds maker-stop; do cp "$BIONIC_SCRIPTS_DIR/tests/lib/$f.sh" "$WD_W/tests/lib/"; done
# No gate library: a tree without it runs its suites unasked, so the nested run waits on no machine gate.
for f in "$BIONIC_SCRIPTS_DIR"/payload/scripts/lib/*.sh; do [ "${f##*/}" = gate.sh ] || cp "$f" "$WD_W/payload/scripts/lib/"; done
for n in 1 2; do cat > "$WD_W/tests/c$n.test.sh" <<SUITE
#!/bin/bash
. "\$(dirname "\$0")/lib/resolve-roots.sh"; . "\$(dirname "\$0")/lib/assert.sh"; . "\$(dirname "\$0")/lib/worlds.sh"
wb() { printf 'x\n' >> "$WD_COUNT"; sleep 1; git init -q "\$1/r"; }
w="\$(world_get cw wb)"
printf '%s\n' "\$BIONIC_TEST_WORLDS" > "$WD_W/store-$n"
ls "\$BIONIC_TEST_WORLDS"/cw.*/ready > "$WD_W/ready-$n" 2>&1
expect_eq "c$n has its copy" yes "\$([ -d "\$w/r/.git" ] && echo yes)"
finish
SUITE
done
: > "$WD_COUNT"
WD_OUT="$(cd "$WD_W" && env -u BIONIC_TEST_WORLDS -u BIONIC_GATE_ADMIT bash tests/run.sh --only c1.test.sh c2.test.sh 2>&1)"; WD_RR=$?
expect_eq "WO-6 a run over two consumers is green, and its world was built once" "0|1" "$WD_RR|$(wd_built)"
expect_eq "WO-6b …each consumer found one ready in the run's store" "1|1" \
  "$(/usr/bin/grep -c '/ready$' "$WD_W/ready-1" 2>/dev/null)|$(/usr/bin/grep -c '/ready$' "$WD_W/ready-2" 2>/dev/null)"
WD_RS="$(cat "$WD_W/store-1" 2>/dev/null)"
expect_nonempty "WO-6c the run named its store to its suites" "$WD_RS"
expect_eq "WO-6d …and removed it, read-only world and all, when it ended" "gone" "$([ -n "$WD_RS" ] && [ ! -e "$WD_RS" ] && echo gone)"
[ "$WD_RR" = 0 ] || printf '%s\n' "$WD_OUT" | tail -20 | sed 's/^/    | /'

finish
