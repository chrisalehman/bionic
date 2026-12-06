#!/bin/bash
# Tests for the watcher's pass: `session-poker.sh tick --watch`, one pass of the tick with no model. It runs the tick once,
# then says one thing by its exit code: quiet (nothing in the tick's print asks for an act) or wake (an act is owed), in
# which case stdout is exactly one line of at most 120 characters. The codes, the ceiling and the interval's bounds are
# named once in payload/scripts/lib/patrol.sh, and this suite reads them from there.
# Fixture fidelity: every world is built with the session-poker suite's builders (tests/session-poker.prelude.sh); the
# pass is the shipped hooks/session-poker.sh, never a copy. §ONLY-PERSON's turn end alone runs from a payload copy, whose
# table differs from the shipped one in the turn end's limit only.
# Anti-vacuity: every quiet pass's empty stdout sits beside a wake on the same extractor in the same world, and every
# "tick ran" claim reads the tick's own count line (BIONIC_COUNT).
# Usage: bash tests/watch.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/regression-fixture.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/swept-marker.sh"
. "$(dirname "$0")/lib/live-answer.sh"
. "$(dirname "$0")/lib/own-pid.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
. "$(dirname "$0")/lib/wait.sh"

POKER="${W2_POKER_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-poker.sh}"
. "$(dirname "$0")/session-poker.prelude.sh"

WP_LIB="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"
# The names are read from their one home: a suite that typed 2 and 120 would pass against a library that had moved them.
wp_const() { bash -c '. "$1/patrol.sh" >/dev/null 2>&1 && eval "printf %s \"\${$2:-}\""' _ "$WP_LIB" "$1"; }
WP_QUIET="$(wp_const WATCH_RC_QUIET)"; WP_WAKE="$(wp_const WATCH_RC_WAKE)"; WP_REST="$(wp_const WATCH_RC_REST)"
WP_MAX="$(wp_const WATCH_LINE_MAX)"; WP_IV_DEF="$(wp_const WATCH_INTERVAL_DEFAULT)"; WP_IV_MAX="$(wp_const WATCH_INTERVAL_MAX)"

wp_gone() { ! kill -0 "$1" 2>/dev/null; }  # <pid>
# wp_pass <repo> -> WP_OUT (stdout), WP_ERR (stderr), WP_RC: one pass, under the poke watchdog's bound.
wp_pass() {
  local repo="$1" p
  [ "${POKE_UNBOUND:-0}" = 1 ] || poke_bind "$repo"
  : > "$TMPROOT/wp.count"
  ( cd "$repo" && exec env CLAUDE_CODE_SESSION_ID="$SID" BIONIC_COUNT="${BIONIC_COUNT:-$TMPROOT/wp.count}" bash "$POKER" tick --watch ) \
    > "$TMPROOT/wp.out" 2> "$TMPROOT/wp.err" &
  p=$!
  wait_for "$POKE_BOUND" wp_gone "$p" || kill -9 "$p" 2>/dev/null
  wait "$p" 2>/dev/null; WP_RC=$?
  WP_OUT="$(cat "$TMPROOT/wp.out")"; WP_ERR="$(cat "$TMPROOT/wp.err")"
}
wp_ran() { grep -c '^tick ' "${1:-$TMPROOT/wp.count}" 2>/dev/null; }  # [<count file>] -> the ticks a pass ran
wp_lines() { [ -n "$1" ] || { printf '0'; return; }; printf '%s\n' "$1" | awk 'END { print NR }'; }
wp_bare() { printf '%s\n' "$1" | grep -c '^[0-9][0-9]*$' | tr -d ' '; }
wp_len() { printf '%s' "$1" | LC_ALL=C awk '{ n += length($0) } END { print n + 0 }'; }
wp_owed() {  # <repo> <fn> [args] -> the person's ledger, read through lib/owed.sh
  local repo="$1"; shift
  ( cd "$repo" && CLAUDE_CODE_SESSION_ID="$SID" bash -c '. "$1/owed.sh" && shift && "$@"' _ "$WP_LIB" "$@" ) 2>/dev/null
}
gate_of() { printf '%s/.bionic/tmp/gate-%s.state' "$1" "$SID"; }
gate_line() {  # <asker> <category> <head>
  printf 'gate/v1|at=2026-10-11T00:00:00Z|session=%s|asker=%s|category=%s|head=%s\n' "$SID" "$1" "$2" "$3"
}

WP_CFG="$(fake_config_dir wp-config)"
mkdir -p "$WP_CFG/bionic"; printf '80\n' > "$WP_CFG/bionic/share"
export CLAUDE_CONFIG_DIR="$WP_CFG"
WP_TR="$WP_CFG/projects/-fixture-project/$SID.jsonl"

wp_quiet_world() {  # <label> -> repo
  local r; r="$(make_repo "$1")"; new_roster "$r"; bound_ago "$r"
  add_row "$r" name=busy deliverable="$r/never-written.md" duration="4 hours" launched_at="$(iso_ago 60)"
  printf '%s' "$r"
}
# wp_stuck_world <label> -> repo: an open run at step 4, every row landed, no roster row, no ask; the head has no
# whole run, and structure was read one code commit back while the other reviews were read at the head.
wp_stuck_world() {
  local r b c1 c2 p q
  r="$(make_repo "$1")"; ( cd "$r" && git commit -q --allow-empty -m init ); b="$(git -C "$r" rev-parse HEAD)"
  p="$(s42_plan "$r" 4 "  base-sha: ${b:0:8}
  branch: wave/01-fixture")"; git -C "$r" checkout -q -b wave/01-fixture
  s42_builds_landed "$p"; printf 'run/v1|ev=published|row=T5|at=2026-10-04T00:40:00Z\n' >> "$(plan_fixture_log "$p")"
  seal_fixture "$p" "$(plan_fixture_log "$p")"
  c1="$(s57_commit "$r" lib/a.sh C1)"; c2="$(s57_commit "$r" lib/a.sh C2)"
  for q in "evidence $c2 piece" "adversarial $c2 piece" "adversarial $c2 whole" "structure $c1 piece" "structure $c1 whole"; do
    set -- $q
    sp_fact "$p" "$(bash -c '. "$1/proof.sh" && proof_line review "$3" 2026-10-04T12:00:00Z "record/wave-01-fixture/$2.md" "$2" w-read pass "$4"' \
      _ "$WP_LIB" "$1" "$2" "$3")"
  done
  new_roster "$r"; bound_ago "$r"; printf '%s' "$r"
}

expect_eq "precondition: the library names the wake code" "2" "$WP_WAKE"
expect_regex "precondition: …and the line's ceiling, the default interval and the ceiling on it" \
  '^[0-9]+ [0-9]+ [0-9]+ [0-9]+ [0-9]+$' "$WP_QUIET $WP_REST $WP_MAX $WP_IV_DEF $WP_IV_MAX"

section "§QUIET: three passes over an unchanged run exit quiet, each runs its tick, and none writes the session's marks (AC-9.1, the hermetic half)"
plant_answer "$WP_TR" fresh "busy:running"
RQ="$(wp_quiet_world wp-quiet)"; WQ_M="$(digest_of "$RQ") $RQ/.bionic/tmp/line-told-$SID.state"
for f in $WQ_M; do echo planted > "$f"; done
for n in 1 2 3; do
  wp_pass "$RQ"
  expect_eq "Q$n pass $n exits quiet, prints nothing, and ran its tick" "$WP_QUIET||1" "$WP_RC|$WP_OUT|$(wp_ran)"
done
expect_eq "Q4 the session's digest and told file are byte for byte as planted" "planted planted" "$(cat $WQ_M | xargs)"
gate_line lead leaves-the-machine "git push origin wave/99-q" >> "$(gate_of "$RQ")"
wp_pass "$RQ"
expect_eq "Q5 the same world with a request denied: the pass wakes" "$WP_WAKE" "$WP_RC"
expect_nonempty "Q5.a …and stdout carries its line" "$WP_OUT"

section "§WAKE: a ready row with room, an agent that reported and an agent quiet past its cadence each wake (AC-9.2)"
RF="$(make_repo wp-fill)"; new_roster "$RF"; bound_ago "$RF"
WK_P="$(sp_plan_at_step "$RF" 4 \
  "| T1 | 4 | build | landed | implementor | — | 15m | REQ-x | a.sh | landed |" \
  "| T3 | 4 | build | ordinary, ready | implementor | T1 | 15m | REQ-x | c.sh | pending |")"
wp_pass "$RF"
WK_FILL="$WP_OUT"
expect_eq "W1 a ready row with room: the pass exits with the wake code" "$WP_WAKE" "$WP_RC"
expect_contains "W1.a …its line names the row" "T3" "$WK_FILL"
expect_contains "W1.b …and the act, as an instruction" "dispatch" "$WK_FILL"
wp_pass "$RF"
expect_eq "W1.c the next pass over the same fill, its digest unchanged, wakes again: the row is still owed" \
  "$WP_WAKE" "$WP_RC"
expect_regex "W1.d …naming the row" '^bionic watch: FILL T3 ' "$WP_OUT"
WK_G="$(plan_fixture_log "$WK_P")"; poke "$RF" tick
printf 'run/v1|ev=%s\n' 'returned|row=T7' 'published|row=T6|kind=queue' >> "$WK_G"; seal_fixture "$WK_P" "$WK_G"
wk_told() { BIONIC_WATCH_KEYS=1 wp_pass "$RF"; sed -n 2p <<< "$WP_OUT" >> "$TMPROOT/wk.keys"; grep -cE "$1" <<< "$WP_OUT"; }
wk_rk() { tr ' ' '\n' < "$TMPROOT/wk.keys" | grep -E '^(RETURNED:T7|LANDED:T6)' | sort | uniq -c | awk '{ print $1, $2 }' | paste -sd' ' -; }
: > "$TMPROOT/wk.keys"
WK_T="$(wk_told 'RETURNED:T7(@[^ ]*)? LANDED:T6')$(wk_told 'RETURNED:T7(@[^ ]*)? LANDED:T6')"; poke "$RF" tick
WK_T="$WK_T|$(grep -c '^poker: \(RETURNED T7\|LANDED T6\)' <<< "$OUT")|$(wk_told RETURNED:T7)$(wk_told LANDED:T6)"
PF_A="$(wk_rk)"
printf 'run/v1|ev=ready|row=T7\n' >> "$WK_G"; seal_fixture "$WK_P" "$WK_G"
expect_eq "W1.e a return is named by every pass until its row says ready; a landing until the orchestrator's tick tells it" \
  "11|2|10|0" "$WK_T|$(wk_told RETURNED:T7)"
WK_W="$TMPROOT/wk-tree"; git init -q "$WK_W"; wk_c() { git -C "$WK_W" commit -q --allow-empty -m x; }; wk_c
echo w > "$RF/p7"; add_row "$RF" name=w7 agent_id=aw7 status=intended row=T7 progress="$RF/p7" launched_at="$(iso_ago 1800)"
printf 'run/v1|ev=ready|row=T7|commit=%s|tree=%s\nrun/v1|ev=returned|row=T7|at=%s\n' "$(git -C "$WK_W" rev-parse HEAD)" "$WK_W" \
  "$(iso_ago 60)" >> "$WK_G"; seal_fixture "$WK_P" "$WK_G"; touch "$RF/p7"; : > "$TMPROOT/wk.keys"; WK_T="$(wk_told RETURNED:T7)"; wk_c
PF_B="$(wk_rk)"
expect_eq "W1.e2 …returned again: owed while its tree stands as queued, its writer still writing after; once the tree moved, not" \
  "10" "$WK_T$(wk_told RETURNED:T7)"
expect_regex "P-FACTS1 a return over four passes composes one key, its fact a safe token; a landing with no fact, the bare key" \
  '^2 LANDED:T6 4 RETURNED:T7@[0-9]+-[0-9]+$' "$PF_A"
expect_regex "P-FACTS2 a second return of the same row composes one key…" '^1 RETURNED:T7@[0-9]+-[0-9]+$' "$PF_B"
expect_true "P-FACTS2.a …not the first return's" test "${PF_B#* }" != "${PF_A##* }"
wk_us() { printf 'start-unchecked/v1|event=start|agent_id=a1|role=r\n' >> "$(roster_of "$RF")"; }
wk_panels() { local s; for s in fresh stale none; do plant_answer "$WP_TR" $s busy:running; wk_told NOTIFY:a1; done | tr -d '\n'; }
wk_us; WK_T="$(wk_panels)"; poke "$RF" tick; WK_T="$WK_T|$(wk_told NOTIFY:a1)"
printf '{"session_id":"%s","cwd":"%s","hook_event_name":"SubagentStop","agent_id":"a1"}' "$SID" "$RF" | (cd "$RF" && CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/stop.sh") &>/dev/null
WK_T="$WK_T|$(wk_panels)"; wk_us; BIONIC_WATCH_KEYS=1 wp_pass "$RF"
(cd "$RF" && CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/stop-orders.sh" stopped a1) &>/dev/null
expect_eq "W1.f …an unchecked start until its stop is recorded, any panel; anew on restart, its wake naming its end" \
  "111|1|000|2|0" "$WK_T|$(grep -c 'NOTIFY:a1\|stopped <its' <<< "$WP_OUT")|$(wk_told NOTIFY:a1)"; plant_answer "$WP_TR" fresh busy:running

# A writer's record is the first thing it writes, so the tick stands it down only once its row has landed; a read-only
# role has no landing and is stood down on its record.
wk_msg() {
  jq -nc --arg b "<teammate-message teammate_id=\"$1\" color=\"blue\" summary=\"r\">
report
</teammate-message>" '{type:"user",timestamp:"2026-09-05T00:50:10.000Z",message:{role:"user",content:$b}}'
}
wk_reported() {  # <label> [subagent_type] -> repo; w-1 reported, on the panel, its row not landed
  local r p; r="$(make_repo "$1")"; new_roster "$r"; bound_ago "$r"
  p="$(wave_plan_at "$r" "epic-99-fixture/wave-41.plan.md" "writers=1 suites=2 worktrees=8 test_jobs=8 source=user" \
    "| R1 | 4 | build | ready row | implementor | — | 15m | REQ-x | r1.sh | pending |")"
  bind_marker "$r" "$p"
  echo "done" > "$r/w1-report.md"; backdate "$r/w1-report.md" 300
  add_row "$r" name=w-1 agent_id=aw1-41414141414141 deliverable="$r/w1-report.md" ${2:+subagent_type="$2"} \
    duration="4 hours" launched_at="$(iso_ago 600)" "$(said "$r" w-1)"
  printf '%s' "$r"
}
wk_orders() { cat "$1/.bionic/tmp/stop-orders-$SID.state" 2>/dev/null; }
plant_answer "$TMPROOT/wk.panel" fresh "w-1:idle"
{ head -1 "$TMPROOT/wk.panel"; wk_msg w-1; tail -n +2 "$TMPROOT/wk.panel"; } > "$WP_TR"
RS="$(wk_reported wp-reported)"
wp_pass "$RS"
expect_eq "W2-0 a writer whose record is on disk and whose row has not landed: no stand-down wakes the pass" \
  "" "$(printf '%s' "$WP_OUT" | grep -E 'STANDDOWN|met:')"
expect_absent "W2-0a …and no stop order is written for it" "|target=w-1" "$(wk_orders "$RS")"
bash -c '. "$1/roster.sh" && roster_mark_landed "$2" w-1 "$3" 2026-09-05T00:51:00Z' _ "$WP_LIB" "$(roster_of "$RS")" \
  "$(printf 'a%.0s' $(seq 1 40))"
wp_pass "$RS"
WK_SD="$WP_OUT"
expect_eq "W2 the same writer once its row has landed: the pass wakes" "$WP_WAKE" "$WP_RC"
expect_contains "W2.a …its line names the agent" "STANDDOWN w-1" "$WK_SD"
expect_contains "W2.b …and the act" "TaskStop" "$WK_SD"
expect_contains "W2.c …and the stop order is written" "|target=w-1" "$(wk_orders "$RS")"
wp_pass "$RS"
expect_eq "W2.c2 …and the next pass, the order standing, names it again and writes no second" "$WK_SD|1" "$WP_OUT|$(wk_orders "$RS" | grep -c '|target=w-1$')"
RR="$(wk_reported wp-reported-ro bionic:researcher)"
wp_pass "$RR"
WK_RO="$WP_OUT"
expect_contains "W2.d a read-only agent has no landing: its record on disk stands it down" "STANDDOWN w-1" "$WK_RO"

RN="$(make_repo wp-cadence)"; new_roster "$RN"; bound_ago "$RN"
wave_plan_at "$RN" 'epic-99-fixture/wave-01-fixture.plan.md' "-" \
  "| T1 | 4 | build | the writer's row | implementor | — | 60 | REQ-x | a.sh | active |" > /dev/null
printf 'working\n' > "$RN/progress-w1.md"; backdate "$RN/progress-w1.md" 3000
add_row "$RN" name=w1 agent_id=aquiet-one-bbbbbbbbbbbbbbbb deliverable="$RN/absent-w1.md" \
  duration="4 hours" launched_at="$(iso_ago 3600)" progress="$RN/progress-w1.md" cadence="5 minutes"
plant_answer "$WP_TR" fresh "w1:running"
wp_pass "$RN"
WK_NT="$WP_OUT"
expect_eq "W3 an agent quiet past its cadence: the pass wakes" "$WP_WAKE" "$WP_RC"
expect_contains "W3.a …its line names the agent" "w1" "$WK_NT"
expect_contains "W3.b …says why" "cadence" "$WK_NT"
expect_contains "W3.c …and the act" "ListAgents" "$WK_NT"
( cd "$RN" && CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/stop-orders.sh" order w1 --by patrol ) >/dev/null 2>&1
wk_load() { wp_pass "$RN"; grep -c 'LOAD w1' <<< "$WP_OUT"; }
WK_T="$(wk_load)"; poke "$RN" tick; WK_T="$WK_T$(wk_load)"; plant_answer "$WP_TR" fresh "busy:running"
expect_eq "W3.d a patrol order stands and w1 is on the panel: every pass names LOAD, the session's tick between; off it, none" "11|0" "$WK_T|$(wk_load)"

RI="$(wp_quiet_world wp-interval)"
plant_answer "$WP_TR" fresh "busy:running"
poke "$RI" interval --watch
expect_eq "W4 no watch-interval configured: the watch interval is the default" "0|$WP_IV_DEF" "$RC|$OUT"
printf 'watch-interval: 20m\n' > "$RI/.bionic/config.yaml"
poke "$RI" interval --watch
expect_eq "W4.a twenty minutes is taken" "0|1200" "$RC|$OUT"
expect_eq "W4.a2 …printed as the one bare number the watch takes" "1" "$(wp_bare "$OUT")"
printf 'watch-interval: 21m\n' > "$RI/.bionic/config.yaml"
poke "$RI" interval --watch
expect_eq "W4.b twenty-one minutes is refused (exit 2)" "2" "$RC"
expect_eq "W4.c …and no period is printed for the watch to take: no line of it is a bare number" "0" "$(wp_bare "$OUT")"
expect_contains "W4.d …the refusal names the ceiling" "20m" "$OUT"
printf 'watch-interval: soon\n' > "$RI/.bionic/config.yaml"
poke "$RI" interval --watch
expect_eq "W4.e a malformed interval is refused (exit 2)" "2" "$RC"
poke "$RI" interval
expect_eq "W4.f the Patrol's own interval is untouched by the watch key" "0|1200" "$RC|$OUT"
rm -f "$RI/.bionic/config.yaml"
wp_pass "$RI"; wp_pass "$RI"
expect_eq "W5 precondition: the quiet world, settled, is quiet with no interval set" "$WP_QUIET|" "$WP_RC|$WP_OUT"
printf 'watch-interval: 30m\n' > "$RI/.bionic/config.yaml"
wp_pass "$RI"
WK_IV="$WP_OUT"
expect_eq "W5.a the same world with watch-interval: 30m wakes rather than taking it" "$WP_WAKE" "$WP_RC"
expect_contains "W5.b …its line names the key" "watch-interval" "$WK_IV"
expect_contains "W5.c …and the ceiling to set it under" "20m" "$WK_IV"
rm -f "$RI/.bionic/config.yaml"
# fails-when: the stuck run's QUIET only says its line and owes nothing, so the pass is quiet.
RSK="$(wp_stuck_world wp-stuck)"; WK_SH="$(git -C "$RSK" rev-parse HEAD)"
poke "$RSK" tick
expect_regex "W-STUCK0 precondition: the stuck world decides QUIET, no row open" '[|]decision=QUIET[|]total=0[|]open=0' \
  "$(printf '%s\n' "$OUT" | grep '^poker-tick/v')"
BIONIC_WATCH_KEYS=1 wp_pass "$RSK"
expect_eq "W-STUCK the pass over a run nothing but the person can move wakes" "$WP_WAKE" "$WP_RC"
expect_regex "W-STUCK.a …its line names the regression and the review left uncovered, and the act" \
  '^bionic watch: STUCK regression structure - only you can move it: run the regression' "$(sed -n 1p <<< "$WP_OUT")"
expect_eq "W-STUCK.b …keyed on the head and that list alone: the reviews read at the head are not in it" \
  "STUCK:regression,structure@${WK_SH:0:12}" "$(sed -n 2p <<< "$WP_OUT")"

# P-KINDS: every kind the composer orders is an act, and composes one line naming it; a hold owes nothing. The kinds are read
# from the composer's own order string, so a kind added to it is judged here.
WK_ORDER="$(sed -n 's/.*split("\(GATE [^"]*\)", order.*/\1/p' "$WP_LIB/patrol.sh")"
expect_regex "P-KINDS0 precondition: the composer's order string reads, from GATE to DELIVERED" '^GATE .* DELIVERED$' "$WK_ORDER"
wk_kind() {  # <kind> -> the line the composer makes over that kind owed alone, its act `do-<kind>`
  local l="$TMPROOT/wk-kind.list"; : > "$l"
  bash -c '. "$1/patrol.sh" && watch_owe "$2" "$3" subj "do-$3" && watch_wake_line "$2" 2' _ "$WP_LIB" "$l" "$1" 2>/dev/null
}
WK_BAD=""; WK_N=0
for wk in $WK_ORDER; do
  WK_N=$((WK_N + 1)); WK_L="$(wk_kind "$wk")"
  [ "$(printf '%s\n' "$WK_L" | awk 'END { print NR }')" = 1 ] && case "$WK_L" in "bionic watch: $wk subj - do-$wk") ;; *) false ;; esac || WK_BAD="$WK_BAD $wk"
done
expect_eq "P-KINDS1 each of the composer's $WK_N kinds, owed alone, composes one line naming it and its act" "" "$WK_BAD"
WK_SITES="$(/usr/bin/grep -E '(watch_owe|tick_owe) ' "$BIONIC_HOOKS_DIR/poker/tick.sh" | /usr/bin/grep -c 'MERGED')"
WK_HOLD="$(/usr/bin/grep -E '(watch_owe|tick_owe) ' "$BIONIC_HOOKS_DIR/poker/tick.sh" | /usr/bin/grep -c 'rows out')"
expect_eq "P-KINDS2 the tick's owing sites include the MERGED close that held, and none for rows out: a writer at work is a hold (its pass, quiet: pr-route-2 MO-2)" \
  "1|0" "$WK_SITES|$WK_HOLD"
WK_PAGE="$(grep -F 'The kinds, the person' "$BIONIC_SKILLS_DIR/canonical-sdlc/dispatch.md" | sed 's/^.*The kinds, the person/The kinds, the person/; s/\. .*$//')"
WK_KINDS=", ${WK_PAGE#*first: }"
WK_MISS=""; for wk in $WK_ORDER FAILED RENEW; do case "$WK_KINDS," in *", $wk,"*) ;; *) WK_MISS="$WK_MISS $wk" ;; esac; done
expect_eq "P-KINDS3 the dispatch page lists every kind that wakes, the composer's and the loop's FAILED and RENEW" "" "$WK_MISS"
expect_eq "P-KINDS3.a …and RECONCILE, which no longer wakes, is not among them" "0" "$(printf '%s' "$WK_PAGE" | /usr/bin/grep -c RECONCILE)"
expect_regex "P-KINDS3.b …the extractor found the sentence" '^The kinds, the person.s first: GATE, ' "$WK_PAGE"

section "§PROMPT: the wake text over each wake fixture is one line of at most 120 characters (AC-9.3)"
for wk in FILL SD NT IV; do
  eval "wk_text=\"\$WK_$wk\""
  expect_nonempty "P-$wk precondition: the $wk fixture woke with text" "$wk_text"
  expect_eq "P-$wk.a …one line" "1" "$(wp_lines "$wk_text")"
  expect_true "P-$wk.b …of at most $WP_MAX characters ($(wp_len "$wk_text")): $wk_text" \
    test "$(wp_len "$wk_text")" -le "$WP_MAX"
done
wp_line() { bash -c '. "$1/patrol.sh" >/dev/null 2>&1 && watch_wake_line "$2"' _ "$WP_LIB" "$1"; }
WP_LONG="$(printf 'agent-%.0s' $(seq 1 34))"
printf '%s\t%s\t%s\n' FILL 'T3 T4 T5' 'ready with room' STANDDOWN "$WP_LONG" 'met: TaskStop it' NOTIFY 'wé1' 'quiet' \
  GATE leaves-the-machine 'put it to the person' NOT-LANDED T2 'its landing waits' > "$TMPROOT/all.owed"
WP_ALL="$(wp_line "$TMPROOT/all.owed")"
expect_nonempty "P1 precondition: a list holding every kind composes a line" "$WP_ALL"
expect_eq "P1.a …one line" "1" "$(wp_lines "$WP_ALL")"
expect_true "P1.b …inside the ceiling ($(wp_len "$WP_ALL")): $WP_ALL" test "$(wp_len "$WP_ALL")" -le "$WP_MAX"
expect_eq "P1.c …plain printable ASCII" "" "$(printf '%s' "$WP_ALL" | LC_ALL=C tr -d '\040-\176')"
expect_regex "P1.d …the person's act first: the gate" '^bionic watch: GATE ' "$WP_ALL"
expect_contains "P1.e …and the other kinds named after it" "also" "$WP_ALL"
printf 'FILL\tT5 T11\tready\nFILL\tT11\tready\n' > "$TMPROOT/fill.owed"; : > "$TMPROOT/none.owed"
expect_eq "P2 a row owed twice is named once" "bionic watch: FILL T5 T11 - ready" "$(wp_line "$TMPROOT/fill.owed")"
printf 'LANDED\tT2\tmark its task completed\n' > "$TMPROOT/landed.owed"
expect_regex "P2.b a landing that readies nothing composes its own line" '^bionic watch: LANDED T2 ' "$(wp_line "$TMPROOT/landed.owed")"
expect_eq "P3 an empty list composes no line" "" "$(wp_line "$TMPROOT/none.owed")"
wk_hold_ok() {  # <label> <wake text> <repo>
  expect_contains "P4-$1 the met wake offers the hold verb" "hold" "$2"
  poke "$3" hold w-1 "kept up on purpose"
  expect_eq "P4-$1.a …and hold, run in its world, accepts the row (exit 0)" "0|held — w-1" "$RC|$(printf '%s' "$OUT" | grep -o 'held — w-1' | head -1)"
}
wk_hold_ok SD "$WK_SD" "$RS"; wk_hold_ok RO "$WK_RO" "$RR"

section "§GATE: a denied reserved request wakes the pass with the gate act, and its ask is open on the register (AC-12.3)"
plant_answer "$WP_TR" fresh "busy:running"
RG="$(wp_quiet_world wp-gate)"
wp_pass "$RG"; wp_pass "$RG"
expect_eq "G0 precondition: the world is quiet before the request" "$WP_QUIET" "$WP_RC"
gate_line busy leaves-the-machine "git push origin wave/99-fx" >> "$(gate_of "$RG")"
wp_pass "$RG"
WK_GATE="$WP_OUT"
expect_eq "G1 a denied reserved request: the pass exits with the wake code" "$WP_WAKE" "$WP_RC"
expect_regex "G1.a …its line is the gate act, naming the category" '^bionic watch: GATE leaves-the-machine' "$WK_GATE"
expect_contains "G1.b …and that it goes to the person" "person" "$WK_GATE"
expect_eq "G1.c …one line" "1" "$(wp_lines "$WK_GATE")"
expect_true "G1.d …of at most $WP_MAX characters ($(wp_len "$WK_GATE"))" test "$(wp_len "$WK_GATE")" -le "$WP_MAX"
expect_contains "G2 …and the request's ask is open on the person's register" "gate:" "$(wp_owed "$RG" owed_list | cut -f1)"
wp_pass "$RG"
expect_eq "G3 the next pass, the ask unsent (no channel), wakes again for the same request" "$WP_WAKE|$WK_GATE" "$WP_RC|$WP_OUT"
expect_contains "G3.b …while the ask stays open" "gate:" "$(wp_owed "$RG" owed_list | cut -f1)"
( cd "$RG" && CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/session-sweeper.sh" ack busy --by human --reason abandoned ) >/dev/null 2>&1
wp_pass "$RG"
expect_eq "G4 its asker acked: the request no longer stands, no wake, and its ask is closed" "no|" \
  "$([ "$WP_RC" = "$WP_WAKE" ] && echo yes || echo no)|$(wp_owed "$RG" owed_list | cut -f1 | grep gate:)"

wp_person_world() {  # <label>
  WP_R="$(make_repo "$1")"; new_roster "$WP_R"; bound_ago "$WP_R"
  WP_PLAN="$(sp_plan_at_step "$WP_R" 3 "| T1 | 4 | build | a row | implementor | — | 15m | REQ-x | a.sh | pending |")"
  bind_marker "$WP_R" "$WP_PLAN"
}
wp_ask() {  # <repo> <plan> <owed.sh fn> [args] -> an act on the run's own register, as the card and the verbs write it
  local repo="$1" plan="$2"; shift 2
  ( cd "$repo" && CLAUDE_CODE_SESSION_ID="$SID" OWED_ROOT="$repo" OWED_PLAN="$plan" \
      bash -c '. "$1/owed.sh" && shift && "$@"' _ "$WP_LIB" "$@" ) >/dev/null 2>&1
}
# wp_why <repo> -> the fact the tick says keeps the run off the rest, or `rest`: one plain tick, its watch facts read
wp_why() {
  rm -f "$TMPROOT/wp.facts"
  ( cd "$1" && exec env CLAUDE_CODE_SESSION_ID="$SID" BIONIC_WATCH_FACTS="$TMPROOT/wp.facts" bash "$POKER" tick ) \
    >/dev/null 2>&1
  sed -n 's/^watch-facts\/v[0-9]*|.*rest=\([a-z]*\).*$/\1/p' "$TMPROOT/wp.facts" 2>/dev/null | head -1 | grep -q '^yes$' \
    && { printf 'rest'; return; }
  sed -n 's/^.*|why=\([^|]*\).*$/\1/p' "$TMPROOT/wp.facts" 2>/dev/null | head -1
}
WP_SH="$(printf 'b%.0s' $(seq 40))"
wp_pr_line() { printf 'run/v1|ev=published|part=pr|url=https://host.invalid/o/r/pull/7|branch=wave/01-fixture|commit=%s|base=main|at=2026-11-18T00:00:00Z\n' "$WP_SH"; }

section "§ONLY-PERSON: with no row, nothing ready, no run, no pull request and every open ask the person's, the pass returns the rest code (AC-10.1, the hermetic half)"
wp_person_world wp-person
RP="$WP_R"; PP="$WP_PLAN"
wp_pass "$RP"
expect_eq "OP0 the person's world with no ask open is quiet, not a rest: nothing has put anything to the person" \
  "$WP_QUIET|" "$WP_RC|$WP_OUT"
expect_eq "OP0.a …and the tick's facts name that" "no-ask" "$(wp_why "$RP")"
wp_ask "$RP" "$PP" owed_open approve:step3 "approval: step3" "the plan is put to you"
wp_pass "$RP"
expect_eq "OP1 the plan's approval put to the person and nothing else open: the pass exits with the rest code" "$WP_REST" "$WP_RC"
expect_eq "OP1.a …and prints nothing on stdout" "" "$WP_OUT"
expect_eq "OP1.b …the tick ran behind it" "1" "$(wp_ran)"
wp_pass "$RP"
expect_eq "OP2 the next pass over the same resting state, its print unchanged, rests again" "$WP_REST|" "$WP_RC|$WP_OUT"
expect_eq "OP2.a …and the tick's facts say rest" "rest" "$(wp_why "$RP")"
wp_ask "$RP" "$PP" owed_open waive:Q1 "waiver: Q1" "review Q1 is waived"
wp_ask "$RP" "$PP" owed_answer waive:Q1 no
wp_pass "$RP"
expect_ne "OP3 one ask more, answered so it waits on its review's run: the pass does not rest" "$WP_REST" "$WP_RC"
expect_eq "OP3.a …the tick's facts name the ask on an event" "ask-on-event" "$(wp_why "$RP")"
wp_ask "$RP" "$PP" owed_close waive:Q1 "the review passed"
wp_pass "$RP"
expect_eq "OP3.b …and with that ask closed the same world rests again" "$WP_REST" "$WP_RC"
wp_pr_line >> "$(plan_fixture_log "$PP")"
seal_fixture "$PP" "$(plan_fixture_log "$PP")"
wp_pass "$RP"
expect_ne "OP4 the same world with its pull request published: the pass does not rest" "$WP_REST" "$WP_RC"
expect_eq "OP4.a …the tick's facts name the pull request" "pull-request" "$(wp_why "$RP")"

wp_person_world wp-unread
RU="$WP_R"; PU="$WP_PLAN"
wp_ask "$RU" "$PU" owed_open approve:step3 "approval: step3" "the plan is put to you"
wp_pass "$RU"
expect_eq "OP5 precondition: the readable world with the approval put rests" "$WP_REST" "$WP_RC"
chmod 000 "$PU"
wp_pass "$RU"
WK_PU="$WP_OUT"
expect_eq "OP6 the bound plan made unreadable: the pass wakes" "$WP_WAKE" "$WP_RC"
expect_regex "OP6.a …its line names the plan and the person" '^bionic watch: PLAN unreadable - .*person' "$WK_PU"
expect_eq "OP6.b …one line" "1" "$(wp_lines "$WK_PU")"
expect_true "OP6.c …of at most $WP_MAX characters ($(wp_len "$WK_PU"))" test "$(wp_len "$WK_PU")" -le "$WP_MAX"
wp_pass "$RU"
expect_eq "OP7 the next pass over the same unreadable plan wakes again: the fact holds" "$WP_WAKE|$WK_PU" "$WP_RC|$WP_OUT"
expect_eq "OP7.a …the tick's facts name the plan" "plan-unreadable" "$(wp_why "$RU")"
chmod 644 "$PU"; wp_pass "$RU"
expect_eq "OP8 …readable again: the pass rests" "$WP_REST|" "$WP_RC|$WP_OUT"

section "§ON-YOU: with no row open, the run not delivered and an ask open on the person, the tick says ON-YOU with the ask and its age (AC-20.1)"
wp_tick() { ( cd "$1" && exec env CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER" tick ) 2>/dev/null; }
wp_decision() { printf '%s\n' "$1" | sed -n 's/^poker-tick\/v[0-9]*|.*|decision=\([^|]*\)|.*$/\1/p' | tail -1; }
wp_person_world wp-on-you
RY="$WP_R"; PY="$WP_PLAN"
WY0="$(wp_tick "$RY")"
expect_eq "OY0 precondition: the person's world with no ask open decides QUIET (the extractor reads the tick's own line)" \
  "QUIET" "$(wp_decision "$WY0")"
BIONIC_NOW_EPOCH="$(( $(date -u +%s) - 720 ))" wp_ask "$RY" "$PY" owed_open approve:step3 "approval: step3" "the plan is put to you"
WY1="$(wp_tick "$RY")"
expect_eq "OY1 the plan's approval open on the person: the decision line reads ON-YOU" "ON-YOU" "$(wp_decision "$WY1")"
expect_regex "OY1.a …above it one ON-YOU line naming the ask and how long it has been open" \
  '^poker: ON-YOU — .*approve:step3 open 12m [0-9]+s' "$(printf '%s\n' "$WY1" | grep '^poker: ON-YOU ')"
expect_absent "OY1.b …and no QUIET line beside it" "poker: QUIET" "$WY1"
expect_eq "OY1.c …the tick's last line is its decision line" "yes" \
  "$(printf '%s\n' "$WY1" | tail -1 | grep -q '^poker-tick/v1|' && echo yes)"
expect_eq "OY2 the watch facts read the same answer: rest" "rest" "$(wp_why "$RY")"
WY3="$(wp_tick "$RY")"
expect_regex "OY3 the next tick over the same facts is the unchanged line, its band ON-YOU" \
  '^poker: unchanged since .* — decision=ON-YOU$' "$(printf '%s\n' "$WY3" | tail -1)"
wp_ask "$RY" "$PY" owed_close approve:step3 "approved"
WY4="$(wp_tick "$RY")"
expect_eq "OY4 the ask closed: the band falls back to QUIET" "QUIET" "$(wp_decision "$WY4")"

section "§UNCHANGED-KEPT: of two passes over an unchanged run with no pull request open, the second runs no tick (AC-1.9)"
# fails-when: a pass keeps its look only while a pull request is open, so every pass over a run that nothing out holds
# runs the whole tick; a kept pass loses the rest code; a kept look outlives a change the tick reads (a denied request,
# an ask put); or a look is kept while a row is out, whose cadence and duration the tick's clock reads.
wk_pass() {  # <repo> <stem> <n> -> one pass with the look file <stem>.look; counts in <stem>.count.<n>
  : > "$TMPROOT/$2.count.$3"
  BIONIC_WATCH_LOOK="$TMPROOT/$2.look" BIONIC_COUNT="$TMPROOT/$2.count.$3" wp_pass "$1"
  WK_TABLE="$(awk '$1 == "table" { n++ } END { print n + 0 }' "$TMPROOT/$2.count.$3")"
  WK_TICK="$([ "$(wp_ran "$TMPROOT/$2.count.$3")" = 0 ] && echo none || echo ran)"
}
wp_person_world wk-none; RK="$WP_R"; PK="$WP_PLAN"; : > "$TMPROOT/wk.look"
wk_pass "$RK" wk 1
expect_eq "UK1 the first pass over the person's world with no ask runs the tick and is quiet (the table read: $WK_TABLE)" \
  "$WP_QUIET|ran|yes" "$WP_RC|$WK_TICK|$([ "$WK_TABLE" -gt 0 ] && echo yes)"
wk_pass "$RK" wk 2
expect_eq "UK2 the second pass over the unchanged run runs no tick: the table unread" \
  "$WP_QUIET||none|0" "$WP_RC|$WP_OUT|$WK_TICK|$WK_TABLE"
gate_line lead leaves-the-machine "git push origin wave/99-q" >> "$(gate_of "$RK")"
wk_pass "$RK" wk 3
expect_eq "UK3 a request denied since: the next pass runs the tick and wakes" "$WP_WAKE|ran" "$WP_RC|$WK_TICK"
wp_person_world wk-rest; RK="$WP_R"; PK="$WP_PLAN"; : > "$TMPROOT/wkr.look"
wk_pass "$RK" wkr 1
wp_ask "$RK" "$PK" owed_open approve:step3 "approval: step3" "the plan is put to you"
wk_pass "$RK" wkr 2
expect_eq "UK4 the plan's approval put since the kept look: the pass runs the tick and rests" "$WP_REST|ran" "$WP_RC|$WK_TICK"
wk_pass "$RK" wkr 3
expect_eq "UK5 the next pass over the resting run, no channel declared, runs no tick and rests" "$WP_REST||none" \
  "$WP_RC|$WP_OUT|$WK_TICK"
plant_answer "$WP_TR" fresh "busy:running"
RK="$(wp_quiet_world wk-row)"; : > "$TMPROOT/wkw.look"
wk_pass "$RK" wkw 1; WK_R1="$WP_RC|$WK_TICK"
wk_pass "$RK" wkw 2
expect_eq "UK6 with a row out, two passes over the unchanged run each run the tick: the clock reads the row" \
  "$WP_QUIET|ran $WP_QUIET|ran" "$WK_R1 $WP_RC|$WK_TICK"

section "§STAYS: an active row with nothing changing, and no row but a detached run, never rest (AC-10.4, the pass's half)"
wp_person_world wp-stays-row
RA="$WP_R"
wp_ask "$RA" "$WP_PLAN" owed_open approve:step3 "approval: step3" "the plan is put to you"
wp_pass "$RA"
expect_eq "ST0 precondition: the world with no row rests" "$WP_REST" "$WP_RC"
add_row "$RA" name=busy deliverable="$RA/never-written.md" duration="4 hours" launched_at="$(iso_ago 60)"
plant_answer "$WP_TR" fresh "busy:running"
WP_ST=""
for n in 1 2 3 4 5 6 7 8 9 10; do wp_pass "$RA"; WP_ST="$WP_ST$WP_RC "; done
expect_eq "ST1 one active row and nothing changing: ten passes, none rests and none wakes after the first" \
  "$(printf '%s ' $WP_QUIET $WP_QUIET $WP_QUIET $WP_QUIET $WP_QUIET $WP_QUIET $WP_QUIET $WP_QUIET $WP_QUIET)" \
  "${WP_ST#* }"
expect_ne "ST1.a …nor the first" "$WP_REST" "${WP_ST%% *}"
expect_eq "ST1.b …the tick's facts name the open row" "open-row" "$(wp_why "$RA")"

wp_person_world wp-stays-run
RD="$WP_R"
wp_ask "$RD" "$WP_PLAN" owed_open approve:step3 "approval: step3" "the plan is put to you"
mkdir -p "$TMPROOT/shim" "$RD/.bionic/tmp/runs"
WP_RUNLOG="$RD/.bionic/tmp/runs/regression@bbbbbbbb.log"; : > "$WP_RUNLOG"
printf 'sleep 600\n' > "$TMPROOT/shim/booked.sh"
bash "$TMPROOT/shim/booked.sh" --run-log "$WP_RUNLOG" >/dev/null 2>&1 &
WP_RUNPID=$!
roster_row_fixture status=run session="$SID" name=regression@bbbbbbbb agent_id= launched_at="$(iso_ago 60)" \
  subagent_type=bionic:test-runner model= waiver="a whole run the tick started, not an agent: its log and its proof are its record" \
  suites_allowed=run.sh suites_source=DECLARED tool_use_id= plan="$WP_PLAN" \
  run_log="$WP_RUNLOG" run_pid="$WP_RUNPID" run_started_at="$(iso_ago 60)" >> "$(roster_of "$RD")"
WP_ST=""
for n in 1 2 3 4 5 6 7 8 9 10; do wp_pass "$RD"; WP_ST="$WP_ST$WP_RC "; done
expect_eq "ST2 no row but a live detached run: ten passes, none rests" "" \
  "$(printf '%s\n' $WP_ST | grep -x "$WP_REST")"
expect_eq "ST2.a …each pass ran: ten codes read" "10" "$(printf '%s\n' $WP_ST | grep -c .)"
expect_eq "ST2.b …the tick's facts name the detached run" "detached-run" "$(wp_why "$RD")"
kill "$WP_RUNPID" 2>/dev/null; wait "$WP_RUNPID" 2>/dev/null
printf '0\n' > "$WP_RUNLOG.rc"
wp_pass "$RD"
expect_eq "ST3 …and once the run has ended the same world rests" "$WP_REST" "$WP_RC"

# The hook is the shipped hooks/watch.sh run as the platform runs it: the event's JSON on stdin, the session's id in that
# JSON alone, the project as its cwd. Each world sets `watch-interval: 1s`; a pass is seen by its tick's count line.
WH_HOOK="${BIONIC_HOOKS_DIR}/watch.sh"
WP_LIFE="$(wp_const WATCH_LIFE_MAX)"
WH_BOUND=60
wh_rec() { printf '%s/.bionic/tmp/watch-%s.state' "$1" "$SID"; }
wh_field() { sed -n "s/^$2=//p" "$(wh_rec "$1")" 2>/dev/null | head -1; }
wh_fast() { printf 'watch-interval: 1s\n' > "$1/.bionic/config.yaml"; }
# wh_start <repo> [event] [env assignment...] -> WH_PID: the hook, started as the platform starts it
wh_start() {
  local repo="$1" ev="${2:-Stop}"; shift 2 2>/dev/null || shift $#
  jq -nc --arg s "$SID" --arg c "$repo" --arg e "$ev" \
    '{session_id:$s,cwd:$c,hook_event_name:$e} + if $e == "SessionStart" then {source:"startup"}
      elif $e == "StopFailure" then {error:"server_error"} else {stop_hook_active:false} end' \
    > "$TMPROOT/wh.in"
  ( cd "$repo" && exec env -u CLAUDE_CODE_SESSION_ID BIONIC_COUNT="$TMPROOT/wh.count" "$@" bash "$WH_HOOK" < "$TMPROOT/wh.in" ) \
    > "$TMPROOT/wh.out" 2> "$TMPROOT/wh.err" &
  WH_PID=$!; WH_ALL+="$(own_pid $WH_PID) "
}
# A watcher left running writes its record in the nearest folder still there once its world goes, so worlds go after
# wh_reap. A number freed as its watcher ends can go to any process: wh_live counts a record while its pid is still the
# watcher's process.
wh_live() { local r; for r in ${WH_ALL:-}; do [ "$(own_pid "${r%%:*}")" = "$r" ] && printf ' %s' "$r"; done; }
wh_reap() {
  local r; for r in $(wh_live); do own_end -TERM "$r"; wait "${r%%:*}" 2>/dev/null; done
  pkill -f "watch-witness.sh .* $(cd "$TMPROOT" && pwd -P)/" 2>/dev/null
}
trap 'wh_reap; cleanup' EXIT
# wh_wait [seconds] -> WH_RC (the hook is ended if it outruns the bound), WH_OUT, WH_ERR
wh_wait() {
  wait_for "${1:-$WH_BOUND}" wp_gone "$WH_PID" || kill "$WH_PID" 2>/dev/null
  wait "$WH_PID" 2>/dev/null; WH_RC=$?
  WH_OUT="$(cat "$TMPROOT/wh.out")"; WH_ERR="$(cat "$TMPROOT/wh.err")"
}
wh_kill() { kill "$WH_PID" 2>/dev/null; wait "$WH_PID" 2>/dev/null; }
# wh_passes <repo> <n> -> WH_SEEN: how many of <n> passes ran their tick while the hook stayed up.
wh_passes() {
  local n="$2" k i c
  WH_SEEN=0
  for k in $(seq 1 "$n"); do
    c="$(wp_ran "$TMPROOT/wh.count")"; i=0
    while [ "$(wp_ran "$TMPROOT/wh.count")" = "$c" ] && [ "$i" -lt $(( WH_BOUND * 10 )) ]; do sleep 0.1; i=$((i + 1)); done
    [ "$(wp_ran "$TMPROOT/wh.count")" != "$c" ] && kill -0 "$WH_PID" 2>/dev/null || return 0
    WH_SEEN=$((WH_SEEN + 1))
  done
}
wh_rests() { wp_gone "$WH_PID" || pgrep -P "$WH_PID" -fx "sleep $1" >/dev/null; }
# wh_up <repo> <n> [interval s, 1] -> WH_SEEN, WH_UP, WH_OUT, WH_ERR: <n> passes, then the watcher up in its interval's sleep
wh_up() {
  wh_passes "$1" "$2"; WH_UP=""
  wait_for "$WH_BOUND" wh_rests "${3:-1}" && kill -0 "$WH_PID" 2>/dev/null && WH_UP=up
  WH_OUT="$(cat "$TMPROOT/wh.out")"; WH_ERR="$(cat "$TMPROOT/wh.err")"
}

section "§HOOK: the watcher is registered on a turn's end or death, a session's start and an agent's end, as a hook that can wake, for one day"
expect_regex "H0 precondition: the library names the watch's day" '^[0-9]+$' "$WP_LIFE"
for ev in Stop StopFailure SessionStart SubagentStop; do
  WH_REG="$(jq -c --arg e "$ev" '[.hooks[$e][]?.hooks[]? | select(.command | test("/hooks/watch\\.sh$"))]' \
    "${BIONIC_HOOKS_DIR}/hooks.json" 2>/dev/null)"
  expect_eq "H0.$ev hooks.json registers hooks/watch.sh on $ev, once" "1" "$(printf '%s' "$WH_REG" | jq 'length' 2>/dev/null)"
  expect_eq "H0.$ev.a …as a hook that can wake (asyncRewake)" "true" "$(printf '%s' "$WH_REG" | jq -r '.[0].asyncRewake' 2>/dev/null)"
  expect_eq "H0.$ev.b …with the watch's day as its time limit" "$WP_LIFE" "$(printf '%s' "$WH_REG" | jq -r '.[0].timeout' 2>/dev/null)"
done
plant_answer "$WP_TR" fresh "busy:running"
RHF="$(wp_quiet_world wh-fail)"; wh_fast "$RHF"; printf 'state=resting\nwhy=woke\n' > "$(wh_rec "$RHF")"
wh_start "$RHF" StopFailure; wh_up "$RHF" 1
expect_eq "H1 a dead turn's payload over a resting record: the watcher passes and stays" "1|up" "$WH_SEEN|$WH_UP"
expect_eq "H1.a …the record watching, its pid" "watching|$WH_PID" "$(wh_field "$RHF" state)|$(wh_field "$RHF" pid)"
wh_kill

section "§HOOK-WAKE: a pass that wakes ends the watcher with the wake code and the pass's line on stderr, and nothing else"
wh_fill() {  # <label> -> a fixture run whose one ready row wakes the watcher
  local r; r="$(make_repo "$1")"; new_roster "$r"; bound_ago "$r"; wh_fast "$r"
  sp_plan_at_step "$r" 4 "| T1 | 4 | build | landed | implementor | — | 15m | REQ-x | a.sh | landed |" \
    "| T3 | 4 | build | ordinary, ready | implementor | T1 | 15m | REQ-x | c.sh | pending |" > /dev/null
  poke_bind "$r"; printf '%s' "$r"
}
RHW="$(wh_fill wh-fill)"
wh_start "$RHW" Stop; wh_wait
expect_eq "HW1 a ready row with room: the hook exits with the wake code" "$WP_WAKE" "$WH_RC"
expect_eq "HW1.a …its stderr is one line" "1" "$(wp_lines "$WH_ERR")"
expect_regex "HW1.b …the pass's own wake line, naming the row and the act" '^bionic watch: FILL T3 - .*dispatch' "$WH_ERR"
expect_eq "HW1.c …and stdout is empty" "" "$WH_OUT"
expect_eq "HW1.d the watch record says resting, because the wake ended it and the turn's end starts the next" \
  "resting|woke" "$(wh_field "$RHW" state)|$(wh_field "$RHW" why)"

section "§OWED: the same owed key wakes again at a gap from its last wake on the record, doubled per wake; a new key at once; no wake inside two seconds, nor from one the record does not name"
# fails-when: the gap kept by the watcher, not the record, so the next watcher wakes at once (OW2); the key told once,
# so it never wakes again (OW3); the gap not doubled (OW4); a new key held to the gap (OW6); the floor removed (OW7);
# the gap keyed on the lead or the cut (OW9-OW11); an act no pass names kept (OW12, OW13); a turn's end not read, so a
# woken key past its gap wakes again (OW14.a). Only a turn's end takes a wake, so a dead turn's watcher drives the gap.
wh_end() { printf '%s/.bionic/tmp/watch-%s.ended' "$1" "$SID"; }
ow_at() {  # <seconds ago> -> the record's last wake moved back, and the last turn's end with it: the clocks owed reads
  local a d e
  a="$(wh_field "$RHW" owed_at)"; d=$(( a - $(date +%s) + $1 ))
  sed "s/^owed_at=.*/owed_at=$(( a - d ))/" "$(wh_rec "$RHW")" > "$TMPROOT/ow.rec" && cat "$TMPROOT/ow.rec" > "$(wh_rec "$RHW")"
  e="$(cat "$(wh_end "$RHW")" 2>/dev/null)"; [ -z "$e" ] || printf '%s\n' "$(( e - d ))" > "$(wh_end "$RHW")"
}
ow_quiet() {  # <label> [event] -> a watcher inside the gap: its pass ran, and it is up and silent
  wh_start "$RHW" "${2:-StopFailure}"; wh_up "$RHW" 1 60
  expect_eq "$1: one pass, the watcher up, silent" "1|up|" "$WH_SEEN|$WH_UP|$WH_OUT$WH_ERR"; wh_kill
}
ow_n() { printf '%s|%s|%s' "$WH_RC" "$(wh_field "$RHW" owed)" "$(wh_field "$RHW" owed_n)"; }
expect_eq "OW1 the wake writes the owed key and its count" "$WP_WAKE|FILL:T3|1" "$(ow_n)"
expect_regex "OW1.a …and the epoch of the wake" '^[0-9]+$' "$(wh_field "$RHW" owed_at)"
printf 'watch-interval: 1m\n' > "$RHW/.bionic/config.yaml"
ow_quiet "OW2 the next watcher inside one interval"
ow_at 61; wh_start "$RHW" StopFailure; wh_wait
expect_eq "OW3 past one interval the same key wakes again, its count two" "$WP_WAKE|FILL:T3|2" "$(ow_n)"
ow_at 61; ow_quiet "OW4 past one interval but not two"
ow_at 121; wh_start "$RHW" StopFailure; wh_wait
expect_eq "OW5 past two intervals it wakes, its count three" "$WP_WAKE|FILL:T3|3" "$(ow_n)"
ow_at 0; gate_line lead leaves-the-machine "git push origin wave/99-o" >> "$(gate_of "$RHW")"
wh_start "$RHW" Stop; wh_wait
expect_regex "OW6 inside the gap a new key wakes at once, its count one, keyed by the request" \
  "^$WP_WAKE[|]GATE:leaves-the-machine@[0-9]+-[0-9]+[|]1\$" "$(ow_n)"
ow_at 7200; wh_start "$RHW" StopFailure; wh_wait
expect_regex "OW14 a dead turn's wake past its gap is sent again" "^$WP_WAKE[|]GATE:[^|]*[|]2\$" "$(ow_n)"
OW_E="$(date +%s)"; ow_at 7200; ow_quiet "OW14.a a turn's end after the wake takes it: past any gap, it wakes nothing" Stop
expect_true "OW14.b …that watcher stamped the turn's end" test "$(cat "$(wh_end "$RHW")" 2>/dev/null)" -ge "$OW_E"
ow_seq() {  # <print>... -> watch_owed's rc over its wake keys, one watcher, interval 600
  rm -rf "$TMPROOT/owl"; mkdir -p "$TMPROOT/owl/.bionic/tmp"
  BIONIC_WATCH_KEYS=1 bash -c 'for l in root alive patrol; do . "$0/$l.sh"; done; R="$1"; shift; watch_claim "$R" o $$ >/dev/null
    for x; do [ "$x" != END ] || { watch_turn_end "$R" o $(( $(date +%s) + 1 )); continue; }; printf "%b\n" "$x" >"$R/p"; watch_owed "$R" o $$ "$(watch_wake_line "$R/p" | sed 1d)" 600; printf %s $?; done' "$WP_LIB" "$TMPROOT/owl" "$@"
}
OW_A='RETURNED\tT12345\tSendMessage its writer the reason and the log; it fixes and says ready again'; OW_B="$OW_A\nFILL\tT7"
OW_S="$(ow_seq "$OW_A" "$OW_A" "$OW_B" "$OW_B T8" "$OW_A" "$OW_B")"
expect_eq "OW9 the lead wakes, holds in its gap, and a new act behind it wakes at once" "010" "${OW_S:0:3}"
expect_eq "OW9.a …a row past the cut is new" "0" "${OW_S:3:1}"
expect_eq "OW10 …the lead alone again, in its gap, does not wake" "1" "${OW_S:4:1}"
expect_eq "OW11 …an act no longer named is settled: owed again, it wakes at once" "0" "${OW_S:5:1}"
expect_eq "OW12 a pass naming nothing settles every act: the same act wakes at once" "010" "$(ow_seq "$OW_A" "" "$OW_A")"
expect_eq "OW14.c a taken return holds; the row's second return wakes, and so does the first's again once settled" "0100" \
  "$(ow_seq "$OW_A\tc1" END "$OW_A\tc1" "$OW_A\tc2" "$OW_A\tc1")"
OW_H="$TMPROOT/ow/hooks"; mkdir -p "$OW_H"; ln -s "$WP_LIB/.." "$OW_H/../scripts"; ln -s "$WH_HOOK" "$OW_H/watch.sh"
# The stub pass: OW_LOG logs a pass that hangs; OW_REC gives the record to another pid.
cat > "$OW_H/session-poker.sh" <<'EOF'
#!/bin/bash
[ "$1" = tick ] || { echo 1; exit 0; }
[ -z "${BIONIC_COUNT:-}" ] || echo 'tick stub' >> "$BIONIC_COUNT"
[ -z "${OW_LOG:-}" ] || { echo x >> "$OW_LOG"; sleep 30; exit 0; }
[ -z "${OW_REC:-}" ] || printf 'state=watching\npid=1\n' > "$OW_REC"
[ -z "${OW_Q:-}" ] || exit 0
printf 'bionic watch: FILL T3 - x\nFILL:T3\n'; exit 2
EOF
ow_ms() { perl -MTime::HiRes=time -e 'printf "%d", time * 1000'; }
RFL="$(make_repo wh-floor)"; OW_T="$(ow_ms)"
WH_HOOK="$OW_H/watch.sh" wh_start "$RFL" Stop; wh_wait; OW_T=$(( $(ow_ms) - OW_T ))
expect_eq "OW7 a watcher whose pass wakes at once (a stub pass) exits with the wake code" "$WP_WAKE" "$WH_RC"
expect_true "OW7.a …no sooner than two seconds after it started ($OW_T ms)" test "$OW_T" -ge 2000
WH_HOOK="$OW_H/watch.sh" wh_start "$RFL" Stop OW_REC="$(wh_rec "$RFL")"; wh_wait
expect_eq "OW8 the same wake, the record naming another watcher: exit 0, silent" "0|" "$WH_RC|$WH_OUT$WH_ERR"
printf 'state=resting\nowed=FILL:T3\nowed_at=%s\nowed_n=1\n' "$(date +%s)" > "$(wh_rec "$RFL")"; OW_O="$(wh_field "$RFL" owed)"
WH_HOOK="$OW_H/watch.sh" wh_start "$RFL" Stop OW_Q=1; wh_up "$RFL" 1
expect_eq "OW13 the watcher's quiet pass settles the record's act" "FILL:T3|1|up|" "$OW_O|$WH_SEEN|$WH_UP|$(wh_field "$RFL" owed)"; wh_kill

section "§HUNG: a pass past its limit is ended and counted, and the watcher goes on; a signal rests it killed"
RHG="$(make_repo wh-hung)"; WH_HUNG="$TMPROOT/hung.log"
WH_HOOK="$OW_H/watch.sh" wh_start "$RHG" Stop BIONIC_WATCH_PASS_LIMIT=1 OW_LOG="$WH_HUNG"
hg_n() { cat "$WH_HUNG" 2>/dev/null | wc -l | tr -d ' '; }
hg_until() { local i=0; until [ "$(hg_n)" -ge "$1" ] || [ "$i" -ge "$2" ]; do sleep 0.1; i=$((i + 1)); done; }
hg_until 1 600; hg_until 2 35
expect_eq "HG1 a pass hung, the limit and interval 1 s: a second pass inside 3.5 s, one failure" \
  "2|1" "$(hg_n)|$(wh_field "$RHG" fails)"
wh_kill
expect_eq "HG2 …a signal ends the watcher: the record rests, killed" "resting|killed" "$(wh_field "$RHG" state)|$(wh_field "$RHG" why)"

section "§HOOK-QUIET: over an unchanged run the watcher passes again and again and says nothing (AC-9.1, the suite's half)"
plant_answer "$WP_TR" fresh "busy:running"
RHQ="$(wp_quiet_world wh-quiet)"; wh_fast "$RHQ"
wh_start "$RHQ" SessionStart
wh_up "$RHQ" 3
expect_eq "HQ1 three passes while the watcher stays up" "3" "$WH_SEEN"
expect_eq "HQ1.a …it is still running, waiting out its interval" "up" "$WH_UP"
expect_eq "HQ1.b …and it said nothing on either stream" "|" "$WH_OUT|$WH_ERR"
expect_eq "HQ2 the watch record says watching, naming the watcher's own process" \
  "watching|$WH_PID" "$(wh_field "$RHQ" state)|$(wh_field "$RHQ" pid)"
expect_eq "HQ2.a …and the start the one alive rule reads it by" \
  "$(_slots_since "$WH_PID")" "$(wh_field "$RHQ" start)"
WH_FIRST="$WH_PID"
wh_start "$RHQ" Stop; wh_wait 20
expect_eq "HQ3 a second watcher while the first watches ends at once, quietly" "0|" "$WH_RC|$WH_OUT$WH_ERR"
expect_eq "HQ3.a …and the record still names the first" "watching|$WH_FIRST" "$(wh_field "$RHQ" state)|$(wh_field "$RHQ" pid)"
WH_PID="$WH_FIRST"; wh_kill
gate_line lead leaves-the-machine "git push origin wave/99-q" >> "$(gate_of "$RHQ")"
wh_start "$RHQ" Stop; wh_wait
expect_eq "HQ4 the same world with a request denied: the watcher wakes" "$WP_WAKE" "$WH_RC"
expect_regex "HQ4.a …with the gate's line on stderr" '^bionic watch: GATE ' "$WH_ERR"

section "§HOOK-LOOK: the watcher keeps one file for what its passes read, for as long as it runs"
# fails-when: the watcher names no file for its passes' look, so each pass over an open request runs the whole tick; or
# the file outlives the watcher, so a killed watcher leaves a file in the temporary folder for every day of the watch.
# wl_files -> the look files in the watcher's own temporary folder
wl_files() { find "$TMPROOT/wl-tmp" -maxdepth 1 -name 'bionic-watch-look.*' 2>/dev/null | wc -l | tr -d ' '; }
mkdir -p "$TMPROOT/wl-tmp"
plant_answer "$WP_TR" fresh "busy:running"
RHL="$(wp_quiet_world wh-look)"; wh_fast "$RHL"
wh_start "$RHL" Stop TMPDIR="$TMPROOT/wl-tmp"
wh_passes "$RHL" 2
expect_eq "HK1 the watcher is running, two passes made, and it holds one look file" "2|1" "$WH_SEEN|$(wl_files)"
wh_kill
expect_eq "HK2 …the watcher ended, and the file went with it" "0" "$(wl_files)"

section "§NO-REST: on a wait on the person whose ask was never sent, the watcher stays up, its record says it waits on the person, and the ask is sent (AC-19.4)"
wp_person_world wh-person
RHP="$WP_R"; wh_fast "$RHP"
# The watcher's curl is a stub that keeps its arguments.
mkdir -p "$TMPROOT/nr-bin"; printf '#!/bin/bash\nprintf "%%s\\n" "$*" >> "%s"\n' "$TMPROOT/nr.calls" > "$TMPROOT/nr-bin/curl"
chmod +x "$TMPROOT/nr-bin/curl"
printf 'topic-from=cron.env:BIONIC_NTFY_TOPIC\n' > "$WP_CFG/bionic/notify"; printf 'BIONIC_NTFY_TOPIC=nr-topic\n' > "$WP_CFG/cron.env"
wp_ask "$RHP" "$WP_PLAN" owed_open approve:step3 "approval: step3" "the plan is put to you"
expect_eq "HP0 precondition: the plan's approval is the one open ask, never sent" "approve:step3" "$(wp_owed "$RHP" owed_unsent)"
wh_start "$RHP" Stop PATH="$TMPROOT/nr-bin:$PATH"; wh_up "$RHP" 2
expect_eq "HP1 two passes over the wait, and the watcher is still up, silent" "2|up||" "$WH_SEEN|$WH_UP|$WH_OUT|$WH_ERR"
expect_eq "HP1.a …its record says it watches, waiting on the person" "watching|$WH_PID|person" \
  "$(wh_field "$RHP" state)|$(wh_field "$RHP" pid)|$(wh_field "$RHP" wait)"
expect_contains "HP1.b …and the pass sent the ask, with no turn" "the plan is put to you" "$(cat "$TMPROOT/nr.calls" 2>/dev/null)"
expect_eq "HP1.c …so nothing is unsent" "" "$(wp_owed "$RHP" owed_unsent)"
gate_line lead leaves-the-machine "git push origin wave/99-p" >> "$(gate_of "$RHP")"
wh_wait
expect_eq "HP2 a request denied while it waits: the watcher wakes" "$WP_WAKE" "$WH_RC"
expect_regex "HP2.a …its line on stderr" '^bionic watch: GATE ' "$WH_ERR"
PATH="$TMPROOT/nr-bin:$PATH" wp_pass "$RHP"
expect_eq "HP3 …and once its ask is sent, the next pass owes no GATE: it rests" "$WP_REST|" "$WP_RC|$WP_OUT"

section "§WITNESS: a wake no watcher claims in the limit is sent once, naming the run and the act; a claim sends nothing; a killed watcher is sent once; an act a turn took and left owed is sent once"
# fails-when: no witness (WN1), a send each check (WN1), a claim not read (WN2), a watcher killed unsaid not read (WN3).
wn_ended() { ! pgrep -f "watch-witness.sh .* $SID $1 " >/dev/null; }  # <watcher pid>
wn_n() { wait_for "$WH_BOUND" wn_ended "$2"; grep -c "$1" "$TMPROOT/nr.calls"; }  # <pattern> <watcher pid> -> its sends
wn_looked() { grep -qx "check watch_witness $1" "$TMPROOT/wh.count"; }  # <watcher pid>
wn_go() { wh_start "$RWN" "${2:-Stop}" PATH="$TMPROOT/nr-bin:$PATH" BIONIC_WATCH_WITNESS_LIMIT="${1:-2}"; }
RWN="$(wh_fill wn-alone)"; : > "$TMPROOT/nr.calls"; wn_go; wh_wait
expect_eq "WN1 a wake no watcher claims: one send, naming the run and the act, still one once its witness has ended" \
  "$WP_WAKE|1" "$WH_RC|$(wn_n 'wave-01-fixture.*FILL T3' "$WH_PID")"
: > "$TMPROOT/nr.calls"; wn_go 20 StopFailure; wh_wait; WN_FIRST="$WH_PID"; printf 'watch-interval: 1m\n' > "$RWN/.bionic/config.yaml"
wait_for "$WH_BOUND" wn_looked "$WN_FIRST" && WN_L=looked; wn_go; wh_passes "$RWN" 1
expect_eq "WN2 a watcher claims inside the limit, after the witness first looked: no send" "looked|1|0" \
  "${WN_L:-}|$WH_SEEN|$(wn_n wave-01-fixture "$WN_FIRST")"
kill -9 "$WH_PID"; wait "$WH_PID" 2>/dev/null
expect_eq "WN3 …and once that watcher is killed, one send: the loop is gone" "1" "$(wn_n 'loop is gone' "$WH_PID")"
RWO="$(wh_fill wn-once)"; wo_go() { wh_start "$RWO" Stop PATH="$TMPROOT/nr-bin:$PATH"; }; wo_go; wh_wait; WO_RC="$WH_RC"
WO_A="$(wh_field "$RWO" owed_at)"; sed "s/^owed_at=.*/owed_at=$(( WO_A - 7200 ))/" "$(wh_rec "$RWO")" > "$TMPROOT/wo.rec"
cat "$TMPROOT/wo.rec" > "$(wh_rec "$RWO")"; : > "$TMPROOT/nr.calls"; wo_go; wh_up "$RWO" 3
expect_eq "W-ONCE an act a turn took, owed two hours past its wake: three passes, the watcher up and silent, one send" \
  "$WP_WAKE|3|up||1" "$WO_RC|$WH_SEEN|$WH_UP|$WH_OUT$WH_ERR|$(grep -c 'FILL T3.*still owed' "$TMPROOT/nr.calls")"
expect_eq "W-ONCE.a …the record marks it phoned" "FILL:T3|1" "$(wh_field "$RWO" owed)|$(wh_field "$RWO" owed_phoned)"
wh_kill
rm -f "$WP_CFG/bionic/notify" "$WP_CFG/cron.env"

section "§ONLY-PERSON (the stop line): the turn-end hook says once, in one line, that the watch waits on the person and sends until they reply (AC-10.2)"
# These rows judge the line, not the deadline: the turn end runs from a copy of the payload whose table
# (scripts/lib/ceilings.sh) gives it a limit no row here reaches, so a loaded machine cannot refuse it at the shipped
# deadline while a row waits on the watcher's first pass. hook-timeout.test.sh §TURN-END drives the shipped deadline.
WS_PLUG="$TMPROOT/ws-plug"
mkdir -p "$WS_PLUG" && cp -RL "$BIONIC_SCRIPTS_DIR/payload/." "$WS_PLUG/" 2>/dev/null
sed -i.bak '/^SC_LIMIT=/s/stop=[0-9]*/stop=900/' "$WS_PLUG/scripts/lib/ceilings.sh"
WS_HOOK="$WS_PLUG/hooks/stop.sh"
expect_eq "OPL0 precondition: the turn end's copy holds it 897 s past its start (the copy's table proved)" "897" \
  "$(/bin/bash -c '. "$1" && sc_deadline stop && printf "%s" "$SC_S"' _ "$WS_PLUG/scripts/lib/ceilings.sh")"
WS_LINE_WANT="bionic watch: waiting on you - it sends again until you reply"
printf 'topic-from=cron.env:BIONIC_NTFY_TOPIC\n' > "$WP_CFG/bionic/notify"
# ws_tx <repo> <prompt time> -> a transcript of one person's prompt, kept outside the repo as the platform keeps it
ws_tx() {
  jq -nc --arg t "$2" '{type:"user",uuid:"u-ws",isSidechain:false,userType:"external",timestamp:$t,
    message:{role:"user",content:"over to you"}}' > "$TMPROOT/ws-tx-${1##*/}.jsonl"
  printf '%s' "$TMPROOT/ws-tx-${1##*/}.jsonl"
}
# ws_stop <repo> <transcript> [env...] -> WS_OUT WS_ERR WS_RC: the turn-end hook; WS_BG the running agents (JSON),
# WS_ACTIVE the platform's stop_hook_active
ws_stop() {
  local repo="$1" tx="$2"; shift 2
  jq -nc --arg s "$SID" --arg c "$repo" --arg t "$tx" --argjson bg "${WS_BG:-[]}" --argjson a "${WS_ACTIVE:-false}" \
    '{session_id:$s,transcript_path:$t,cwd:$c,hook_event_name:"Stop",stop_hook_active:$a,background_tasks:$bg}' > "$TMPROOT/ws.in"
  ( cd "$repo" && exec env CLAUDE_PROJECT_DIR= CLAUDE_CODE_SESSION_ID="$SID" BIONIC_PROBE_FREE_MB=8192 BIONIC_PROBE_LOAD_1M=1.0 \
      BIONIC_PROBE_FREE_PCT=80 BIONIC_PROBE_SWAP_PCT=0 "$@" bash "$WS_HOOK" < "$TMPROOT/ws.in" ) > "$TMPROOT/ws.out" 2> "$TMPROOT/ws.err"
  WS_RC=$?; WS_OUT="$(cat "$TMPROOT/ws.out")"; WS_ERR="$(cat "$TMPROOT/ws.err")"
}
ws_line() { printf '%s' "$WS_OUT" | jq -r '.systemMessage // ""' 2>/dev/null; }
# ws_rest <repo> <why> <at> [digest] -> the watch record resting, and the digest the resting pass left
ws_rest() {
  printf 'state=resting\nwhy=%s\nat=%s\n' "$2" "$3" > "$(wh_rec "$1")"
  [ -z "${4:-}" ] || printf 'tick-digest/v1\ndigest=%s\nat=%s\n' "$4" "$3" > "$1/.bionic/tmp/tick-digest-$SID.state"
}
# ws_wait <repo> <pid> <at> [digest] -> the watch record naming <pid> watching, waiting on the person since <at>
ws_wait() {
  printf 'state=watching\npid=%s\nwait=person\nat=%s\n' "$2" "$3" > "$(wh_rec "$1")"
  [ -z "${4:-}" ] || printf 'tick-digest/v1\ndigest=%s\nat=%s\n' "$4" "$3" > "$1/.bionic/tmp/tick-digest-$SID.state"
}
ws_iso() { date -u -v-"$1"S +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "-$1 seconds" +%Y-%m-%dT%H:%M:%SZ; }
# ws_claimed <repo>: wait for wh_start's watcher to claim, as an earlier turn end's has in a live session
ws_claimed() { local i=0; while [ ! -f "$(wh_rec "$1")" ] && [ "$i" -lt 100 ]; do sleep 0.1; i=$((i + 1)); done; }
ws_watching() {  # <repo> <pid> <claimed seconds ago> -> the record naming a live watcher
  printf 'state=watching\npid=%s\nstart=%s\nat=%s\n' "$2" "$(_slots_since "$2")" \
    "$(ws_iso "$3")" > "$(wh_rec "$1")"
}
# ws_late_wait <repo> <digest> <seconds>: a watcher claims now and waits on the person <seconds> later, in the background
ws_late_wait() {
  sleep 3600 & WS_LATE=$!; ws_watching "$1" "$WS_LATE" 0
  ( sleep "$3"; ws_wait "$1" "$WS_LATE" "$(ws_iso 0)" "$2" ) & WS_LATE_REST=$!  # clock-wait: the case is a write after the hook started
}
ws_late_done() { wait "$WS_LATE_REST" 2>/dev/null; kill "$WS_LATE" 2>/dev/null; wait "$WS_LATE" 2>/dev/null; }
require_helpers ws_tx ws_stop ws_line ws_rest ws_wait ws_iso ws_claimed ws_watching ws_late_wait ws_late_done

wp_person_world ws-race
RWS="$WP_R"; wh_fast "$RWS"
wp_ask "$RWS" "$WP_PLAN" owed_open approve:release "approval: release" "the release card is put to you"
WS_TX="$(ws_tx "$RWS" "$(ws_iso 120)")"
wh_start "$RWS" Stop; ws_claimed "$RWS"; ws_stop "$RWS" "$WS_TX" BIONIC_STOP_WATCH_WAIT=60; wh_up "$RWS" 1
expect_eq "OPL1 precondition: the watcher this turn end started stays up, waiting on the person" "up|watching|person" \
  "$WH_UP|$(wh_field "$RWS" state)|$(wh_field "$RWS" wait)"
expect_eq "OPL1.a the turn end that leaves the run waiting on the person says the line, once, on the quiet channel" \
  "$WS_LINE_WANT|0|" "$(ws_line)|$WS_RC|$WS_ERR"
expect_eq "OPL1.b …one systemMessage and nothing else: no turn, no error look" "systemMessage" \
  "$(printf '%s' "$WS_OUT" | jq -r 'keys | join(",")' 2>/dev/null)"
expect_true "OPL1.c …the line keeps to 66 columns, so the window's line under the platform's label keeps to 80" \
  test "$(printf '%s' "$(ws_line)" | LC_ALL=en_US.UTF-8 wc -m | tr -d ' ')" -le 66
expect_contains "OPL1.d …and it names what ends the wait" "until you reply" "$(ws_line)"
WS_FIRST="$WH_PID"; wh_start "$RWS" Stop; ws_stop "$RWS" "$WS_TX" BIONIC_STOP_WATCH_WAIT=60; wh_wait
expect_eq "OPL2 the next turn end over the same wait: its watcher ends, the first still waiting" "0|$WS_FIRST|person" \
  "$WH_RC|$(wh_field "$RWS" pid)|$(wh_field "$RWS" wait)"
expect_eq "OPL2.a …and the line is not said a second time" "" "$(ws_line)$WS_ERR"
WH_PID="$WS_FIRST"; wh_kill
wp_person_world ws-nowait
RWN="$WP_R"
WN_TX="$(ws_tx "$RWN" "$(ws_iso 120)")"
sleep 3600 & WS_LATE=$!; ws_watching "$RWN" "$WS_LATE" 0
ws_stop "$RWN" "$WN_TX" BIONIC_STOP_WATCH_WAIT=0; ws_wait "$RWN" "$WS_LATE" "$(ws_iso 0)" n1
kill "$WS_LATE" 2>/dev/null; wait "$WS_LATE" 2>/dev/null
expect_eq "OPL3 with no wait the watcher still waits on the person" "watching|person" \
  "$(wh_field "$RWN" state)|$(wh_field "$RWN" wait)"
expect_eq "OPL3.a …but the hook read the record before the wait, and said nothing" "" "$(ws_line)"
ws_late_wait "$RWN" n2 4; ws_stop "$RWN" "$WN_TX" BIONIC_STOP_WATCH_WAIT=12; ws_late_done
expect_eq "OPL3.b with a wait the hook reads the wait the watcher writes after it started, and says the line" \
  "$WS_LINE_WANT|0|" "$(ws_line)|$WS_RC|$WS_ERR"

wp_person_world ws-rule
RWR="$WP_R"
WR_TX="$(ws_tx "$RWR" "$(ws_iso 120)")"
sleep 3600 & WS_LIVE=$!
ws_wait "$RWR" "$WS_LIVE" "$(ws_iso 5)" d1; ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_eq "OPL4 a wait on the person since this turn's prompt: the line" "$WS_LINE_WANT" "$(ws_line)"
ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_eq "OPL4.a …the same digest at the next turn end: nothing" "" "$(ws_line)"
ws_wait "$RWR" "$WS_LIVE" "$(ws_iso 4)" d2; ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_eq "OPL4.b a wait over a changed run: said again" "$WS_LINE_WANT" "$(ws_line)"
ws_wait "$RWR" "$WS_LIVE" "$(ws_iso 4)" d2b; WS_ACTIVE=true ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_eq "OPL4.c the end of a turn a duty continued leaves the run on the person: said there too" \
  "$WS_LINE_WANT|0|" "$(ws_line)|$WS_RC|$WS_ERR"
ws_rest "$RWR" woke "$(ws_iso 3)" d3; ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_eq "OPL5 a rest for a wake is not the person's: nothing" "" "$(ws_line)"
ws_wait "$RWR" "$WS_LIVE" "$(ws_iso 600)" d4; ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_eq "OPL6 a wait older than this turn's prompt is the person's return: nothing" "" "$(ws_line)"
( exit 0 ) & WS_DEAD=$!; wait "$WS_DEAD"
ws_wait "$RWR" "$WS_DEAD" "$(ws_iso 2)" d4b; ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_eq "OPL6.a a wait whose watcher is gone sends nothing more: nothing" "" "$(ws_line)"
ws_watching "$RWR" "$WS_LIVE" 2
ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_eq "OPL7 a watcher still watching: nothing" "" "$(ws_line)"
ws_watching "$RWR" "$WS_LIVE" 60
WS_T0=$(date +%s); ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=12; WS_T1=$(date +%s)
expect_eq "OPL7.a a watcher an earlier turn end started, still watching: nothing" "" "$(ws_line)"
expect_true "OPL7.b …and the hook does not wait out its bound for it" test $((WS_T1 - WS_T0)) -lt 8
ws_wait "$RWR" "$WS_LIVE" "$(ws_iso 2)" d6; rm -f "$WP_CFG/bionic/notify"; ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_regex "OPL9 no channel is declared: the line promises no send, and says so" \
  '^bionic watch: waiting on you - none — no channel is declared' "$(ws_line)"
expect_true "OPL9.b …and it keeps to the watch's own line maximum" \
  test "$(printf '%s' "$(ws_line)" | LC_ALL=en_US.UTF-8 wc -m | tr -d ' ')" -le "$WP_MAX"
printf 'topic-from=cron.env:BIONIC_NTFY_TOPIC\n' > "$WP_CFG/bionic/notify"
ws_wait "$RWR" "$WS_LIVE" "$(ws_iso 2)" d7; ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0 BIONIC_NOTIFY=off
expect_regex "OPL9.a a channel with sends off: the line says sends are silenced" \
  '^bionic watch: waiting on you - off — sends are silenced' "$(ws_line)"
rm -f "$WP_CFG/bionic/notify"
ws_wait "$RWR" "$WS_LIVE" "$(ws_iso 2)" d5
add_row "$RWR" name=busy agent_id=abusy-1111111111111111 deliverable="$RWR/never-written.md" duration="4 hours" launched_at="$(iso_ago 60)"
WS_BG='[{"id":"abusy-1111111111111111","status":"running"}]' ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_eq "OPL8 a roster row open: nothing rests, and nothing is said" "" "$(ws_line)"
expect_eq "OPL8.a …because the row is open, not because a wall refused the turn" "0||" \
  "$WS_RC|$WS_OUT|$(head -1 "$RWR/.bionic/tmp/duty-$SID.state" 2>/dev/null)"
kill "$WS_LIVE" 2>/dev/null; wait "$WS_LIVE" 2>/dev/null

section "§LATE: a fill owed at a late turn end is named by the next pass's wake (AC-7.3)"
# fails-when: the pass skips its duties after an unjudged turn end.
RL="$(make_repo wp-late)"; new_roster "$RL"; bound_ago "$RL"
LT_P="$(sp_plan_at_step "$RL" 4 "| T1 | 4 | build | landed | implementor | — | 15m | REQ-x | a.sh | landed |" \
  "| T3 | 4 | build | ordinary, ready | implementor | T1 | 15m | REQ-x | c.sh | pending |")"
LT_SLOW="$TMPROOT/lt-slow"; mkdir -p "$LT_SLOW"; poke_bind "$RL"
printf '#!/bin/bash\nsleep 0.25\nexec %s "$@"\n' "$(command -v awk)" > "$LT_SLOW/awk"; chmod +x "$LT_SLOW/awk"
WS_HOOK="$BIONIC_HOOKS_DIR/stop.sh" ws_stop "$RL" "$(ws_tx "$RL" "$(ws_iso 120)")" PATH="$LT_SLOW:$PATH" BIONIC_DEADLINE_S=1
expect_eq "LT1 precondition: the turn end, slowed past 1 s, ended silent with its hand line" "0|||1" \
  "$WS_RC|$WS_OUT|$WS_ERR|$(grep -c 'what=turn-end-unjudged' "$(plan_fixture_log "$LT_P")")"
wp_pass "$RL"
expect_regex "LT2 the next pass wakes, naming the fill" "^$WP_WAKE\|bionic watch: FILL T3 " "$WP_RC|$WP_OUT"

section "§HOOK-STAYS: with an agent or a detached run out and nothing changing, ten passes leave the watcher running (AC-10.4, the suite's half)"
wp_person_world wh-stays-row
RHA="$WP_R"; wh_fast "$RHA"
wp_ask "$RHA" "$WP_PLAN" owed_open approve:step3 "approval: step3" "the plan is put to you"
add_row "$RHA" name=busy deliverable="$RHA/never-written.md" duration="4 hours" launched_at="$(iso_ago 60)"
plant_answer "$WP_TR" fresh "busy:running"
poke "$RHA" tick >/dev/null
wh_start "$RHA" Stop
wh_up "$RHA" 10
expect_eq "HS1 one active row: ten passes, the watcher up through all of them" "10" "$WH_SEEN"
expect_eq "HS1.a …still running after the tenth, silent" "up||" "$WH_UP|$WH_OUT|$WH_ERR"
wh_kill
wp_person_world wh-stays-run
RHD="$WP_R"; wh_fast "$RHD"
wp_ask "$RHD" "$WP_PLAN" owed_open approve:step3 "approval: step3" "the plan is put to you"
WH_RUNLOG="$RHD/.bionic/tmp/runs/regression@cccccccc.log"; mkdir -p "${WH_RUNLOG%/*}"; : > "$WH_RUNLOG"
bash "$TMPROOT/shim/booked.sh" --run-log "$WH_RUNLOG" >/dev/null 2>&1 &
WH_RUNPID=$!
roster_row_fixture status=run session="$SID" name=regression@cccccccc agent_id= launched_at="$(iso_ago 60)" \
  subagent_type=bionic:test-runner model= waiver="a whole run the tick started, not an agent: its log and its proof are its record" \
  suites_allowed=run.sh suites_source=DECLARED tool_use_id= plan="$WP_PLAN" \
  run_log="$WH_RUNLOG" run_pid="$WH_RUNPID" run_started_at="$(iso_ago 60)" >> "$(roster_of "$RHD")"
poke "$RHD" tick >/dev/null
wh_start "$RHD" Stop
wh_up "$RHD" 10
expect_eq "HS2 no row but a live detached run: ten passes, the watcher up through all of them" "10" "$WH_SEEN"
expect_eq "HS2.a …still running after the tenth, silent" "up||" "$WH_UP|$WH_OUT|$WH_ERR"
wh_kill
kill "$WH_RUNPID" 2>/dev/null; wait "$WH_RUNPID" 2>/dev/null; printf '0\n' > "$WH_RUNLOG.rc"
wh_start "$RHD" Stop; wh_up "$RHD" 1
expect_eq "HS2.b …and once the run has ended the next watcher waits on the person" "up|watching|person" \
  "$WH_UP|$(wh_field "$RHD" state)|$(wh_field "$RHD" wait)"
wh_kill

section "§HOOK-REFUSED: a pass the tick refuses is counted and the watcher goes on, waking on the third in a row; a session bionic never engaged gets no watcher"
RHR="$(make_repo wh-refused)"; wh_fast "$RHR"; ln -s /dev/null "$(roster_of "$RHR")"
wh_start "$RHR" SessionStart
wh_i=0; until [ -n "$(wh_field "$RHR" fails)" ] || [ "$wh_i" -ge 600 ]; do sleep 0.1; wh_i=$((wh_i + 1)); done
expect_eq "HR1 the roster a link, so the tick refuses: the watcher stays up, one failure counted" \
  "up|watching|1" "$(kill -0 "$WH_PID" 2>/dev/null && echo up)|$(wh_field "$RHR" state)|$(wh_field "$RHR" fails)"
wh_wait
expect_regex "HR1.a …the third wakes FAILED, with the first error line" \
  "^$WP_WAKE[|]bionic watch: FAILED - the pass failed 3 times: [^ ].*$" "$WH_RC|$WH_ERR"
expect_eq "HR1.b …the record rests, woken, three counted" "resting|woke|3" "$(wh_field "$RHR" state)|$(wh_field "$RHR" why)|$(wh_field "$RHR" fails)"
rm -f "$(wh_rec "$RHR")"; unengage "$RHR"
wh_start "$RHR" SessionStart; wh_wait
expect_eq "HR2 the same project, the session not engaged: the watcher exits 0, silent" "0|" "$WH_RC|$WH_OUT$WH_ERR"
expect_false "HR2.a …and leaves no watch record" test -e "$(wh_rec "$RHR")"
engage "$RHR"
printf '{}' > "$TMPROOT/wh.in"
( cd "$RHR" && exec env -u CLAUDE_CODE_SESSION_ID bash "$WH_HOOK" < "$TMPROOT/wh.in" ) > "$TMPROOT/wh.out" 2> "$TMPROOT/wh.err"
expect_eq "HR3 an input that names no session: exit 0, silent, no record" "0||no" \
  "$?|$(cat "$TMPROOT/wh.out" "$TMPROOT/wh.err")|$([ -e "$(wh_rec "$RHR")" ] && echo yes || echo no)"

section "§HOOK-DAY: near its day's end a watcher with an agent out wakes once so the turn's end replaces it; with none it rests"
RHL="$(wp_quiet_world wh-day)"; wh_fast "$RHL"
plant_answer "$WP_TR" fresh "busy:running"
poke "$RHL" tick >/dev/null
wh_start "$RHL" Stop BIONIC_WATCH_DEADLINE=3; wh_wait
expect_eq "HL1 an open row and the day nearly spent: the watcher exits with the wake code" "$WP_WAKE" "$WH_RC"
expect_regex "HL1.a …its one line says to end the turn so a new watch starts" '^bionic watch: RENEW .*turn' "$WH_ERR"
expect_eq "HL1.b …one line, inside the ceiling" "1|yes" "$(wp_lines "$WH_ERR")|$([ "$(wp_len "$WH_ERR")" -le "$WP_MAX" ] && echo yes)"
expect_eq "HL1.c …its record says resting, woken" "resting|woke" "$(wh_field "$RHL" state)|$(wh_field "$RHL" why)"
wp_person_world wh-day-none
RHN="$WP_R"; wh_fast "$RHN"
wh_start "$RHN" Stop BIONIC_WATCH_DEADLINE=3; wh_wait
expect_eq "HL2 no agent out and the day nearly spent: the watcher exits 0, silent" "0|" "$WH_RC|$WH_OUT$WH_ERR"
expect_eq "HL2.a …its record says resting, at its limit" "resting|limit" "$(wh_field "$RHN" state)|$(wh_field "$RHN" why)"
wp_ask "$RHN" "$WP_PLAN" owed_open approve:step3 "approval: step3" "the plan is put to you"
wh_start "$RHN" Stop BIONIC_WATCH_DEADLINE=3; wh_wait
expect_eq "HL3 waiting on the person with the day nearly spent: the watcher wakes once, to be renewed" "$WP_WAKE" "$WH_RC"
expect_regex "HL3.a …its line says so and to end the turn" '^bionic watch: RENEW - .*waiting on you.*turn' "$WH_ERR"

section "§HOOK-CLEARED: a watcher whose conversation was cleared ends silently; the new conversation's start brings its own"
RHC="$(wp_quiet_world wh-cleared)"; wh_fast "$RHC"
plant_answer "$WP_TR" fresh "busy:running"
poke "$RHC" tick >/dev/null
sleep 600 & WH_CLI=$!
WH_CLI_START="$(_slots_since "$WH_CLI")"
mkdir -p "$WP_CFG/sessions"
wh_cli() { jq -nc --argjson p "$WH_CLI" --arg s "$1" --arg st "$WH_CLI_START" --arg c "$RHC" \
  '{pid:$p,sessionId:$s,procStart:$st,cwd:$c}' > "$WP_CFG/sessions/$WH_CLI.json"; }
wh_cli "$SID"
wh_start "$RHC" Stop
wh_passes "$RHC" 2
expect_eq "HC0 precondition: the CLI's file names this conversation, and the watcher passes" "2" "$WH_SEEN"
wh_cli "a-new-conversation-0000"
wh_wait 20
expect_eq "HC1 the CLI's file now names another conversation: the watcher exits 0, silent" "0|" "$WH_RC|$WH_OUT$WH_ERR"
expect_eq "HC1.a …its record says resting, cleared" "resting|cleared" "$(wh_field "$RHC" state)|$(wh_field "$RHC" why)"
kill "$WH_CLI" 2>/dev/null; wait "$WH_CLI" 2>/dev/null; rm -f "$WP_CFG/sessions/$WH_CLI.json"

section "§ONCE: a wake is said once a gap for its cause, however often the print moves; a panel older than a dispatch judges nothing of it"
RO="$(make_repo wh-once)"; new_roster "$RO"; bound_ago "$RO"; wh_fast "$RO"
wave_plan_at "$RO" 'epic-99-fixture/wave-01-fixture.plan.md' "-" \
  "| T1 | 4 | build | the writer's row | implementor | — | 60 | REQ-x | a.sh | active |" > /dev/null
printf 'working\n' > "$RO/progress-w1.md"; backdate "$RO/progress-w1.md" 3000
add_row "$RO" name=w1 agent_id=aonce-one-bbbbbbbbbbbbbbbb deliverable="$RO/absent-w1.md" \
  duration="4 hours" launched_at="$(iso_ago 3600)" progress="$RO/progress-w1.md" cadence="5 minutes"
plant_answer "$WP_TR" fresh "w1:running"
poke_bind "$RO"
wh_start "$RO" Stop; wh_wait
wo_said() { printf '%s|%s' "$WH_RC" "$(printf '%s' "$WH_ERR" | grep -o "$1")"; }
expect_eq "ON1 a row quiet past its cadence wakes the watcher, naming it" "$WP_WAKE|NOTIFY w1 - quiet past its cadence" \
  "$(wo_said 'NOTIFY w1 - quiet past its cadence')"
add_row "$RO" name=w2 deliverable="$RO/never-written.md" duration="4 hours" launched_at="$(iso_ago 60)"
plant_answer "$WP_TR" fresh "w1:running" "w2:running"
printf 'watch-interval: 1m\n' > "$RO/.bionic/config.yaml"
wh_start "$RO" Stop; wh_up "$RO" 1 60
expect_eq "ON2 the next turn end's watcher, its pass run over a print another row moved, does not say the same cause inside its gap" \
  "1|up|" "$WH_SEEN|$WH_UP|$WH_ERR"
wh_kill
RG2="$(make_repo wh-once-gone)"; new_roster "$RG2"; bound_ago "$RG2"
plant_answer "$TMPROOT/once.panel" fresh "busy:running"
sed -e "s/2026-09-05T00:50:00.000Z/$(iso_ago 620)/; s/2026-09-05T00:51:00.000Z/$(iso_ago 610)/; s/2026-09-05T00:52:23.349Z/$(iso_ago 600)/" \
  "$TMPROOT/once.panel" > "$WP_TR"
jq -nc --arg ts "$(iso_ago 60)" '{type:"assistant",timestamp:$ts,message:{role:"assistant",content:[{type:"tool_use",id:"toolu_once",name:"Agent",input:{}}]}}' >> "$WP_TR"
add_row "$RG2" name=old agent_id=aonce-old-cccccccccccccccc deliverable="$RG2/never-old.md" duration="4 hours" launched_at="$(iso_ago 3600)"
add_row "$RG2" name=new agent_id=aonce-new-dddddddddddddddd deliverable="$RG2/never-new.md" duration="4 hours" launched_at="$(iso_ago 60)"
poke "$RG2" tick
expect_eq "ON5 a row dispatched before the panel and absent from it is GONE" "old" \
  "$(printf '%s\n' "$OUT" | sed -n 's/^poker: GONE \([^ ]*\) .*/\1/p' | tr '\n' ' ' | sed 's/ $//')"
expect_regex "ON5.a …and the one dispatched after it is counted open, not absent" '[|]open=1([|]|$)' "$(printf '%s\n' "$OUT" | grep '^poker-tick/v')"
RU="$(make_repo wp-due)"; ( cd "$RU" && git commit -q --allow-empty -m init )
PU="$(s42_plan "$RU" 4 "  branch: wave/01-fixture")"; git -C "$RU" branch -q wave/01-fixture HEAD
awk '{ print } /^\| T5 \| 5 \| verify/ { print "| T11 | 4 | test | the whole run after T1 and T2 · point | T1, T2 | 30 | REQ-1 | — | — | — | — |" }' \
  "$PU" > "$PU.tmp" && mv "$PU.tmp" "$PU"
s42_builds_landed "$PU"; new_roster "$RU"; bound_ago "$RU"
wp_pass "$RU"
expect_eq "ON6 AC-1.2 a point due wakes the pass, its line leading with the row" "$WP_WAKE|yes" \
  "$WP_RC|$(printf '%s\n' "$WP_OUT" | /usr/bin/grep -q '^bionic watch: DUE T11 - start it: ' && echo yes)"
# P-DUE: a whole run already started and in flight is a writer at work, not an act owed: the pass names no DUE while it runs.
mkdir -p "$TMPROOT/shim" "$RU/.bionic/tmp/runs"
PD_H8="$(git -C "$RU" rev-parse --short=8 wave/01-fixture)"; PD_LOG="$RU/.bionic/tmp/runs/regression@$PD_H8.log"; : > "$PD_LOG"
printf 'sleep 600\n' > "$TMPROOT/shim/booked.sh"
bash "$TMPROOT/shim/booked.sh" --run-log "$PD_LOG" >/dev/null 2>&1 &
PD_PID=$!
roster_row_fixture status=run session="$SID" name="regression@$PD_H8" agent_id= launched_at="$(iso_ago 60)" \
  subagent_type=bionic:test-runner model= waiver="a whole run the tick started, not an agent: its log and its proof are its record" \
  suites_allowed=run.sh suites_source=DECLARED tool_use_id= plan="$PU" \
  run_log="$PD_LOG" run_pid="$PD_PID" run_started_at="$(iso_ago 60)" >> "$(roster_of "$RU")"
wp_pass "$RU"
expect_eq "P-DUE the run in flight: the pass names no DUE, and the tick names the run RUNNING" "no|yes" \
  "$(printf '%s\n' "$WP_OUT" | /usr/bin/grep -q 'DUE T11' && echo yes || echo no)|$(cd "$RU" && CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER" tick 2>/dev/null | /usr/bin/grep -q '^poker: RUNNING regression@' && echo yes || echo no)"
kill "$PD_PID" 2>/dev/null; wait "$PD_PID" 2>/dev/null; printf '0\n' > "$PD_LOG.rc"
wp_pass "$RU"
expect_eq "P-DUE.a …the run ended with no proof written, the same world names DUE again" "$WP_WAKE|yes" \
  "$WP_RC|$(printf '%s\n' "$WP_OUT" | /usr/bin/grep -q '^bionic watch: DUE T11 - start it: ' && echo yes)"
# fails-when: the STUCK key carries the pass's time, so the same facts wake the next watcher inside its gap.
RSO="$(wp_stuck_world wh-once-stuck)"; wh_fast "$RSO"; SO_H="$(git -C "$RSO" rev-parse HEAD)"
wh_start "$RSO" Stop; wh_wait
expect_eq "ON-STUCK0 precondition: the stuck run wakes the watcher, its owed key the head and the list" \
  "$WP_WAKE|STUCK:regression,structure@${SO_H:0:12}" "$WH_RC|$(wh_field "$RSO" owed)"
printf 'watch-interval: 1m\n' > "$RSO/.bionic/config.yaml"
wh_start "$RSO" Stop; wh_up "$RSO" 1 60
expect_eq "ON-STUCK a second pass over the same facts inside the gap is quiet: the watcher up and silent" "1|up|" \
  "$WH_SEEN|$WH_UP|$WH_ERR"
wh_kill
s57_commit "$RSO" lib/a.sh C3 >/dev/null; SO_H="$(git -C "$RSO" rev-parse HEAD)"
wh_start "$RSO" Stop; wh_wait
expect_regex "ON-STUCK.a the head moved: the next pass wakes at once, keyed on the new head" \
  "^$WP_WAKE[|]bionic watch: STUCK regression .*[|]STUCK:regression,[a-z,]*structure@${SO_H:0:12}\$" \
  "$WH_RC|$WH_ERR|$(wh_field "$RSO" owed)"

section "§WIDTH: room, rows waiting and none ready wake from the second pass; width --why quiets it until a row lands"
RWD="$(make_repo wp-width)"; new_roster "$RWD"
wd_plan() { s47_plan "$RWD" 8 "| T1 | 4 | build | a | implementor | — | 10 | REQ-x | payload/a.sh | active | |" \
  "| T2 | 4 | build | b | implementor | T1 | 10 | REQ-x | payload/a2.sh | pending | |" \
  "| T3 | 4 | test | a run · point | implementor | T1 | 5 | REQ-x | t.md | pending | |" \
  "| T4 | 4 | build | c | implementor | T3 | 5 | REQ-x | payload/b.sh | pending | |" \
  "| T5 | 4 | build | d | implementor | T2 | 5 | REQ-x | payload/c.sh | pending | |" \
  "| T6 | 4 | build | e | implementor | — | 5 | REQ-x | payload/e.sh | active | |"; }
wd() { BIONIC_PROBE_FREE_MB=8192 BIONIC_PROBE_LOAD_1M=1.0 wp_pass "$RWD"; printf '%s' "$WP_OUT" | /usr/bin/grep WIDTH; }
WD_L="bionic watch: WIDTH T2 T3 T4 T5 - split, reorder or width --why: chain T1>T2>T5 (25 min); on a run: T4; split: T2"
# A row the log holds active has, in life, an entry on the landing line holding it present (carrier `-`): the tick owes no GONE for it.
wd_carry() {  # <plan> <log> <row>... -> each row queued on the landing line, present
  local plan="$1" log="$2" r; shift 2
  for r in "$@"; do
    printf 'run/v1|ev=ready|row=%s|name=%s|commit=%s|branch=wt/01-%s|tree=/x/%s|suites=none|debt=-|carrier=-|at=2026-10-04T09:00:00Z\n' \
      "$r" "$r" "$(printf 'c%.0s' $(seq 40))" "$r" "$r" >> "$log"
  done
  seal_fixture "$plan" "$log"
}
WD_P="$(wd_plan)"; WD_G="$RWD/.bionic/docs/record/wave-01-fixture/run.log"; wd_carry "$WD_P" "$WD_G" T1 T6
printf 'state=resting\nwhy=woke\n' > "$(wh_rec "$RWD")"
expect_eq "WD1 the first pass with room composes no WIDTH, and counts it" "|1" "$(wd)|$(wh_field "$RWD" room_n)"
expect_eq "WD2 the second composes it" "$WD_L" "$(wd)"
poke "$RWD" width --why 'T1 holds them'
expect_eq "WD3 width --why writes its key" "0|1" "$RC|$(/usr/bin/grep -c '|ev=width|key=.*|why=T1 holds them|' "$WD_G")"
expect_eq "WD4 answered: no WIDTH" "" "$(wd)"
printf 'run/v1|ev=published|row=T6|at=%s\n' "$(date -u +%FT%TZ)" >> "$WD_G"; seal_fixture "$WD_P" "$WD_G"
expect_eq "WD5 a landing: the next two passes ask again" "|$WD_L" "$(wd)|$(wd)"
# A `live:head` review's wait names the head only a pass holds; record-only builds leave it that wait.
RW2="$(make_repo wp-width2)"; new_roster "$RW2"; ( cd "$RW2" && git commit -q --allow-empty -m init && git branch -q wave/01-fixture )
WD2_H="$(git -C "$RW2" rev-parse HEAD)"; WD2_R=".bionic/docs/record/wave-01-fixture"
wd2_plan() { s47_plan "$RW2" 8 "| T1 | 4 | build | a | implementor | — | 10 | REQ-x | $WD2_R/a.md | active | |" \
  "| T2 | 4 | build | b | implementor | T1 | 10 | REQ-x | $WD2_R/b.md | pending | |" \
  "| T3 | 4 | test | a run · point | implementor | T1 | 5 | REQ-x | $WD2_R/t.md | pending | |" \
  "| T4 | 4 | build | c | implementor | T3 | 5 | REQ-x | $WD2_R/c.md | pending | |" \
  "| T5 | 4 | build | d | implementor | T2 | 5 | REQ-x | $WD2_R/d.md | pending | |" \
  "| T6 | 4 | build | e | implementor | — | 5 | REQ-x | $WD2_R/e.md | active | |" \
  "| T7 | 4 | review | the read | auditor | — | 5 | REQ-x | $WD2_R/ev.md | pending | live:head |" \
  "| T8 | 4 | build | code | implementor | — | 5 | REQ-x | payload/z.sh | landed | |"; }
WD2_P="$(wd2_plan)"
sed -i.bak 's/^governing-skill: .*$/&\nworking-branch: wave\/01-fixture/' "$WD2_P" && rm -f "$WD2_P.bak"
WD2_G="$RW2/$WD2_R/run.log"
sp_fact "$WD2_P" "proved: kind=review head=$WD2_H at=2026-10-04T10:01:00Z evidence=record/wave-01-fixture/ev.md reader=w-aud result=pass scope=piece"
printf 'state=resting\nwhy=woke\n' > "$(wh_rec "$RW2")"
wd2() { BIONIC_PROBE_FREE_MB=${WD_MB:-8192} BIONIC_PROBE_LOAD_1M=${WD_LD:-1.0} wp_pass "$RW2"; printf '%s' "$WP_OUT" | /usr/bin/grep WIDTH; }
wd2_waits() { bash -c '. "$1/units.sh" && units_waiting "$2" 4' _ "$WP_LIB" "$WD2_P" | /usr/bin/grep '^T7'; }
wd2_wkey() { sed -n 's/^run\/v1|ev=width|key=\([^|]*\)|.*/\1/p' "$WD2_G" | tail -1; }
wd2_rkey() { sed -n 's/^run\/v1|ev=room|.*|key=\([^|]*\)|at=.*/\1/p' "$WD2_G" | tail -1; }
expect_eq "WD6 precondition: the review row's wait names the head the pass holds, and the verb's own read does not" "differ" \
  "$(a="$(wd2_waits)"; b="$(UNITS_LIVE_HEAD="$WD2_H" wd2_waits)"; [ -n "$a" ] && [ -n "$b" ] && [ "$a" != "$b" ] && echo differ || echo "same: $a / $b")"
WD2_L="bionic watch: WIDTH T2 T3 T4 T5 - split, reorder or width --why: chain T1>T2>T5 (25 min); on a run: T4; split: none"
wd_carry "$WD2_P" "$WD2_G" T1 T6
printf 'state=resting\nwhy=woke\n' > "$(wh_rec "$RW2")"
expect_eq "WD6.a the second pass over the fixture names WIDTH, and the room event carries its key" "|$WD2_L" "$(wd2)|$(wd2)"
expect_regex "WD6.b …the key is a cksum pair" '^[0-9]+-[0-9]+$' "$(wd2_rkey)"
poke "$RW2" width --why 'T1 holds them'
expect_eq "WD6.c width --why answers at the key the pass wrote, not one it computed apart" "0|$(wd2_rkey)" "$RC|$(wd2_wkey)"
expect_eq "WD6.d the next two passes over the same facts name no WIDTH" "|" "$(wd2)|$(wd2)"
wd2_answer() { poke "$RW2" width --why "$1"; expect_eq "$2 …answered at the key the pass wrote" "0|$(wd2_rkey)" "$RC|$(wd2_wkey)"; }
printf 'run/v1|ev=published|row=T6|at=%s\n' "$(date -u +%FT%TZ)" >> "$WD2_G"; seal_fixture "$WD2_P" "$WD2_G"
expect_eq "WD7 a landing: WIDTH is named again from the second pass" "|$WD2_L" "$(wd2)|$(wd2)"
wd2_answer "after the landing" "WD7.a"
expect_eq "WD7.b …and quiet again" "|" "$(wd2)|$(wd2)"
awk '{ print } /^\| T5 \|/ { print "| T9 | 4 | build | f | implementor | T5 | 5 | REQ-x | '"$WD2_R"'/f.md | pending | |" }' "$WD2_P" > "$WD2_P.tmp" && mv "$WD2_P.tmp" "$WD2_P"
seal_fixture "$WD2_P" "$WD2_G"
expect_regex "WD7.c a row waiting that was not: WIDTH is named again" '^bionic watch: WIDTH T2 T3 T4 T5 T9 ' "$(wd2; wd2)"
wd2_answer "after the new row" "WD7.d"
expect_eq "WD7.e …and quiet again" "|" "$(wd2)|$(wd2)"
wd8() { expect_eq "$1 alone moved: no WIDTH, the answer stands" "|$(wd2_wkey)" "$(wd2)$(wd2)|$(wd2_rkey)"; }
WD_MB=4096; wd8 "WD8 the room"; WD_LD=2.0; wd8 "WD8.a the load"
sed -i.bak '/^| T5 /s/T2/T4/' "$WD2_P" && rm "$WD2_P.bak"; seal_fixture "$WD2_P" "$WD2_G"
expect_regex "WD9 a waiting row's wait moved, no row added or landed: WIDTH is named again" '^bionic watch: WIDTH T2 T3 T4 T5 T9 ' "$(wd2; wd2)"

RW3="$(make_repo wp-width3)"; new_roster "$RW3"
wd3_plan() { s47_plan "$RW3" 8 "| T1 | 4 | build | a | implementor | — | 10 | REQ-x | payload/a.sh | active | |" \
  "| T2 | 4 | build | b | implementor | approval:D3 | 10 | REQ-x | payload/b.sh | pending | |" \
  "| T3 | 4 | build | c | implementor | approval:D4 | 5 | REQ-x | payload/c.sh | pending | |" "$@"; }
wd3() { BIONIC_PROBE_FREE_MB=8192 BIONIC_PROBE_LOAD_1M=1.0 wp_pass "$RW3"; printf '%s' "$WP_OUT" | /usr/bin/grep WIDTH; }
wd3_waits() { bash -c '. "$1/units.sh" && units_waiting "$2" 4' _ "$WP_LIB" "$WD3_P" | cut -f1,2 | tr '\t\n' ' |'; }
wd3_room() { sed -n 's/^run\/v1|ev=room|.*|waiting=\([0-9]*\)|.*/\1/p' "$WD3_G" | tail -1; }
WD3_P="$(wd3_plan)"; WD3_G="$RW3/.bionic/docs/record/wave-01-fixture/run.log"; wd_carry "$WD3_P" "$WD3_G" T1
printf 'state=resting\nwhy=woke\n' > "$(wh_rec "$RW3")"
expect_eq "WD-PERSON precondition: the rows wait on their approvals, and nothing else" "T2 approval:D3|T3 approval:D4|" "$(wd3_waits)"
expect_eq "WD-PERSON room, none ready, every waiting row on the person: no WIDTH in two passes" "|" "$(wd3)|$(wd3)"
expect_eq "WD-PERSON.a …and the room event keeps both waiting rows" "2" "$(wd3_room)"
printf '%s\n' "| T4 | 4 | build | d | implementor | T1 | 5 | REQ-x | payload/d.sh | pending | |" >> "$WD3_P"; seal_fixture "$WD3_P" "$WD3_G"
printf 'state=resting\nwhy=woke\n' > "$(wh_rec "$RW3")"
expect_regex "WD-MIXED one row waits on another row: WIDTH is asked and names it alone" 'WIDTH T4 - split, reorder' "$(wd3; wd3)"

section "§CLEAN: a watcher a row left running ends before its world is removed, and the temp folder holds no project directory"
RZ="$(wp_quiet_world wh-clean)"; wh_fast "$RZ"; plant_answer "$WP_TR" fresh "busy:running"
wh_start "$RZ" Stop; wh_passes "$RZ" 2
expect_eq "CL1 the watcher left running passes in its own world: two ran there" "2" "$WH_SEEN"
expect_contains "CL1.a …it is running, read by the liveness reader CL2 reads" " $WH_PID:" "$(wh_live)"
expect_true "CL1.b …and its world holds the project directory CL3 looks for" test -d "$RZ/.bionic/tmp"
wh_reap; rm -rf "$RZ"
expect_eq "CL2 …and once the worlds go, no watcher this suite started is still running" "" "$(wh_live)"
expect_false "CL3 …the folder that held its world holds no project directory" test -e "$TMPROOT/.bionic"
# The `rm` shim removes the world when the tick drops its print buffer, the step before the digest write, so the removal
# lands there every time with no sleep to win a race.
mkdir -p "$TMPROOT/clshim" "$TMPROOT/cl-hold"
printf '#!/bin/bash\nfor a; do case "$a" in *bionic-poker-tick.*.floor) [ -z "${CL_GONE:-}" ] || /bin/rm -rf "$CL_GONE" ;; esac; done\nexec /bin/rm "$@"\n' \
  > "$TMPROOT/clshim/rm"; chmod +x "$TMPROOT/clshim/rm"
RT="$(make_repo cl-hold/world)"
expect_true "CL5 the world the tick runs in holds its project directory" test -d "$RT/.bionic"
CL_GONE="$RT" PATH="$TMPROOT/clshim:$PATH" poke "$RT" tick
expect_regex "CL5.a …the tick decided there" '^poker-tick/v1[|]' "$(printf '%s\n' "$OUT" | grep '^poker-tick/v')"
expect_false "CL5.b …and the world was removed during its pass" test -e "$RT"
expect_false "CL6 …and the tick made no project directory in the folder that held it" test -e "$TMPROOT/cl-hold/.bionic"
expect_false "CL4 …nor does the temp folder the suite ran under (${TMPROOT%/*})" test -e "${TMPROOT%/*}/.bionic"

finish
