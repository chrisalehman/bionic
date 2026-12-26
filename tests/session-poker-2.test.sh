#!/bin/bash
# Tests for hooks/session-poker.sh — shard 2 of 4: Sections 36 through 55.
# The design, hermetic posture and clock discipline are in tests/session-poker.test.sh's header; the sandbox and shared fixture builders are tests/session-poker.prelude.sh. Section 49 reads the repository Section 48 builds.
# Usage: bash tests/session-poker-2.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/regression-fixture.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/swept-marker.sh"
. "$(dirname "$0")/lib/live-answer.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"

# The seam, as tests/session-poker.test.sh offers it, for red evidence against a mutated copy: W2_POKER_UNDER_TEST=/tmp/mutant.sh bash tests/session-poker-2.test.sh
POKER="${W2_POKER_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-poker.sh}"
. "$(dirname "$0")/session-poker.prelude.sh"

section "Section 36: no timed prompt — its verbs answer unknown, and no product line asks for a timed job"
# The watcher is the clock (hooks/watch.sh): nothing the hooks or scripts print asks anyone to create, list or delete a timed job; the positive reads the same files for the watcher's own verb.
R36="$(make_repo s36)"
for s36_verb in arm disarm prompt; do
  poke "$R36" "$s36_verb"
  expect_eq "36a-$s36_verb answers as no verb (exit 2)" "2" "$RC"
  expect_contains "36b-$s36_verb …naming itself unknown" "unknown verb: $s36_verb" "$OUT"
done
S36_PAT='Cron(Create|Delete|List)|bionic-patrol session=|re-arm the Patrol|session-poker\.sh (arm|disarm|prompt)\b'
S36_DIRS=("$BIONIC_HOOKS_DIR" "$BIONIC_SCRIPTS_DIR/payload/scripts")
expect_nonempty "36c the search reads the product: the watch pass is found" \
  "$(/usr/bin/grep -rlE 'tick --watch' "${S36_DIRS[@]}")"
expect_eq "36d …and no product line names a timed job or its verbs" "" \
  "$(/usr/bin/grep -rnE "$S36_PAT" "${S36_DIRS[@]}")"

section "GONE-VERBS: a changed run is not held — accept and abandon answer unknown, and no product line holds it"
# fails-when: `accept) poker_verb_accept ;;` is left in hooks/session-poker.sh, or a hold of the changed run survives in hooks/ or payload/scripts/; `first`, the put-first verb, answers as any verb the script lacks and no line names its writer or reader.
RGV="$(make_repo sgv)"
for gv_verb in accept abandon first; do
  poke "$RGV" "$gv_verb" "I accept the run"
  expect_eq "GV-1 $gv_verb answers as no verb (exit 2)" "2" "$RC"
  expect_contains "GV-2 $gv_verb …naming itself unknown" "unknown verb: $gv_verb" "$OUT"
done
GV_PAT='poker_verb_(accept|abandon)|line_first_put|_line_first|wall_run_seal|wall_seal_(held|words|tree_free)|_wg_seal|_line_seal_held|CARD_SEAL|seal_word_(open|said)'
expect_nonempty "GV-3 the search reads the product: the approve verb is found" \
  "$(/usr/bin/grep -rlE 'poker_verb_(approve|accept)' "${S36_DIRS[@]}")"
expect_eq "GV-4 …and no product line names the hold or its verbs" "" "$(/usr/bin/grep -rnE "$GV_PAT" "${S36_DIRS[@]}")"
# The seal's own record still reads its ask until the record itself goes; no other line opens or names it.
expect_eq "GV-5 …and none outside the seal's record names its ask" "" \
  "$(/usr/bin/grep -rn --exclude=seal.sh 'seal:changed' "${S36_DIRS[@]}")"


section "§REOPEN: a run ended and reopened reads as it did before, and neither asks (AC-10.4)"
# fails-when: end asks or waits on a message, or moves something reopen does not bring back; reopen leaves the run read
# ended by the reader or by the keys file every call reads; or reopen of a run not ended writes anything.
RRO="$(make_repo reopen)"; git -C "$RRO" commit -q --allow-empty -m init; ROP="$(s34_plan "$RRO" 4)"; ROL="$(run_log "$ROP")"
ro_step() { bash "$BIONIC_SCRIPTS_DIR/payload/scripts/reader.sh" "$ROP" step | paste -sd' ' -; }
ro_keys() { bash -c '. "$1/payload/scripts/lib/loader.sh" && bionic_need run.sh _run_keys && _run_keys "$2" && printf "%s" "$KEYS_STATE"' _ "$BIONIC_SCRIPTS_DIR" "$ROP"; }
RO_BEFORE="$(ro_step)"; RO_SUM="$(cksum < "$ROL")"
poke "$RRO" reopen
expect_eq "RO-0 precondition: the run reads open, and reopen of a run not ended is refused (exit 1), its log unchanged" \
  "yes|1|$RO_SUM" "$(case "$RO_BEFORE" in (*state=open*) echo yes ;; esac)|$RC|$(cksum < "$ROL")"
poke "$RRO" end
expect_eq "RO-1 end ends the run at once (exit 0), one abandon event, read abandoned by the reader and the keys file, its undo printed" \
  "0|1|yes|abandoned|1" "$RC|$(/usr/bin/grep -c '|ev=abandon|' "$ROL")|$(case "$(ro_step)" in (*state=abandoned*) echo yes ;; esac)|$(ro_keys)|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'undo: bash .*session-poker.sh reopen')"
poke "$RRO" reopen
expect_eq "RO-2 reopen (exit 0) reads the run as it did before the end, by the reader and the keys file, its undo printed" \
  "0|$RO_BEFORE|open|1" "$RC|$(ro_step)|$(ro_keys)|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'undo: bash .*session-poker.sh end')"
poke "$RRO" end; RO_E="$RC"; poke "$RRO" reopen
expect_eq "RO-3 a second end and reopen read the same: two ends, each cancelled, and the run open" "0|0|2|2|$RO_BEFORE" \
  "$RO_E|$RC|$(/usr/bin/grep -c '|ev=abandon|' "$ROL")|$(/usr/bin/grep -c '|ev=cancel|of=abandon|' "$ROL")|$(ro_step)"
ro_ask() { bash -c '. "$1/payload/scripts/lib/loader.sh" && bionic_need acts.sh acts_ask && acts_ask "bash hooks/session-poker.sh $2" >/dev/null; echo $?' _ "$BIONIC_SCRIPTS_DIR" "$1"; }
expect_eq "RO-4 the table of acts asks before a raise of the live spend (0) and asks nothing of end and reopen (1)" "0|1|1" "$(ro_ask 'approve raise live-spend --to 5')|$(ro_ask end)|$(ro_ask reopen)"

section "Section 37: the release fills once its waits are met, at any step; task-add keeps author text byte for byte"
R37A="$(make_repo s37-held)"; new_roster "$R37A"
sp_plan_at_step "$R37A" 5 \
  "| T1 | 4 | build | landed | implementor | — | 15m | REQ-x | a.sh | landed |" \
  "| T2 | 5 | verify | the live bed, landed | implementor | T1 | 15m | REQ-x | — | landed |" \
  "| T3 | 7 | doc | Release 1.8.7 | implementor | T2 | 15m | REQ-x | CHANGELOG.md | pending |" > /dev/null
poke_pressure "$R37A" 8192 1.0 tick
expect_contains "37a at current: 5 the release row at 15, its waits met, is filled: no step holds it" \
  "poker: FILL T3" "$OUT"

R37C="$(make_repo s37-at-step)"; new_roster "$R37C"
sp_plan_at_step "$R37C" 7 \
  "| T1 | 4 | build | landed | implementor | — | 15m | REQ-x | a.sh | landed |" \
  "| T2 | 5 | verify | the live bed, landed | implementor | T1 | 15m | REQ-x | — | landed |" \
  "| T3 | 7 | doc | Release 1.8.7 | implementor | T2 | 15m | REQ-x | CHANGELOG.md | pending |" > /dev/null
poke_pressure "$R37C" 8192 1.0 tick
expect_contains "37c at current: 7 the release row is filled" "poker: FILL T3" "$OUT"

# A row is added by an edit and task-add records its birth, writing no plan; a short row is refused with the line the verb would accept.
S37_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
R37D="$(make_repo s37-task-add)"; ( cd "$R37D" && git commit -q --allow-empty -m init )
P37D="$(s34_plan "$R37D" 5)"
L37D="$(run_log "$P37D")"; s37() { cmp -s "$TMPROOT/s42-before" "$P37D" && echo same; }
ta_add "$R37D" T7 7 doc 'Keep C:\new\table, a\|b, $5. The release keeps its text as typed.' bionic:implementor 'T5' 30 REQ-5 '—'
expect_eq "37d task-add of a Step-7 doc row edited in at current: 5 is accepted (exit 0)" "0" "$RC"
expect_eq "37f …the plan's sum the same across it, no line of its own written, its birth one born event in the run's log" "same|0|1" \
  "$(s37)|$(/usr/bin/grep -c '^- T7: ' "$P37D")|$(/usr/bin/grep -c '|ev=born|row=T7|' "$L37D")"
poke "$R37D" task-add T9; expect_eq "37g a row the plan does not hold is refused in its own words, nothing born" "1|holds no row T9|0" "$RC|$(printf '%s' "$OUT" | /usr/bin/grep -o 'holds no row T9')|$(/usr/bin/grep -c '|ev=born|row=T9|' "$L37D")"
ta_add "$R37D" T8 5 verify 'Verify the fixture. The floor runs once.' bionic:test-runner — 30 REQ-5 '—'
expect_eq "37h a verify row whose Files name no record is short: refused with the line it would accept, the plan the same, nothing born" "1|is short|same|0" \
  "$RC|$(printf '%s' "$OUT" | /usr/bin/grep -o 'is short')|$(s37)|$(/usr/bin/grep -c '|ev=born|row=T8|' "$L37D")"
S37_LINE="$(printf '%s\n' "$OUT" | /usr/bin/grep '^| T8 |')"; ta_put "$P37D" "$S37_LINE"; poke "$R37D" task-add T8
expect_eq "37i its own printed line pasted in, the verb accepts it with no further edit" "0|T8.md|1" "$RC|$(printf '%s' "$S37_LINE" | /usr/bin/grep -o 'T8\.md' | head -1)|$(/usr/bin/grep -c '|ev=born|row=T8|' "$L37D")"
cp "$P37D" "$TMPROOT/s42-before"; poke "$R37D" task-add T7 --drop --why 'the person no longer wants it'
expect_eq "37j --drop of a pending row is accepted with no question, the plan the same, its one drop event holding the why given" "0|0|same|1" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'Ask them')|$(s37)|$(/usr/bin/grep -c '|ev=drop|row=T7|why=the person no longer wants it|' "$L37D")"
S37_D=""; for a in T1 T2 T9 T5; do poke "$R37D" task-add "$a" --drop --why 'not owed'; S37_D="$S37_D$RC"; done
expect_eq "37k a landed row, a row in flight and a row the plan lacks are refused; a pending row is dropped" "1110|1" "$S37_D|$(/usr/bin/grep -c '|ev=drop|row=T5|' "$L37D")"
POKE_BOUND="$S37_BOUND_WAS"


section "Section 38: the tick names an ext:-held row — poker: HELD <id> ext:<slug> (wave-21 T4; REQ-3, AC-3.3; D3, ADR-037 decision 2)"
# A row waiting on the world is declared once, in its deps cell, as `ext:<slug>`; the tick adds one `poker: HELD <id> ext:<slug>` line per held row, after the rung line and before the FILL line, so the hold reaches the only actor who can lift it.
s38_line_no() { printf '%s\n' "$OUT" | awk -v p="$1" 'index($0, p) == 1 { print NR; f = 1; exit } END { if (!f) print 0 }'; }

R38A="$(make_repo s38-held)"; new_roster "$R38A"
sp_plan_at_step "$R38A" 4 \
  "| T1 | 4 | build | landed | implementor | — | 15m | REQ-x | a.sh | landed |" \
  "| T2 | 4 | build | waits on CI | implementor | T1, ext:ci-ce9520e | 15m | REQ-x | b.sh | pending |" \
  "| T3 | 4 | build | ordinary, ready | implementor | T1 | 15m | REQ-x | c.sh | pending |" > /dev/null
poke_pressure "$R38A" 8192 1.0 tick
expect_contains "38a AC-3.3 the ext:-held row prints its HELD line" "poker: HELD T2 ext:ci-ce9520e" "$OUT"
expect_contains "38b …the ready row is filled" "poker: FILL T3" "$OUT"
expect_absent "38c …and the held row is not on the FILL line" "T2" "$(printf '%s\n' "$OUT" | /usr/bin/grep '^poker: FILL')"
S38_RUNG="$(s38_line_no 'poker: gate share=')"; S38_HELD="$(s38_line_no 'poker: HELD ')"; S38_FILL="$(s38_line_no 'poker: FILL ')"
expect_true "38d …and the HELD line sits after the gate line and before the FILL line (gate=$S38_RUNG held=$S38_HELD fill=$S38_FILL)" \
  test "$S38_RUNG" -gt 0 -a "$S38_HELD" -gt "$S38_RUNG" -a "$S38_FILL" -gt "$S38_HELD"

R38E="$(make_repo s38-held-only)"; new_roster "$R38E"
sp_plan_at_step "$R38E" 4 \
  "| T1 | 4 | build | landed | implementor | — | 15m | REQ-x | a.sh | landed |" \
  "| T2 | 4 | build | waits on a rig and CI | implementor | ext:rig-2, T1, ext:ci-9 | 15m | REQ-x | b.sh | pending |" > /dev/null
poke_pressure "$R38E" 8192 1.0 tick
expect_contains "38e a row with two tokens prints one HELD line naming both, in cell order" "poker: HELD T2 ext:rig-2 ext:ci-9" "$OUT"
expect_absent "38f …no FILL line is printed" "poker: FILL" "$OUT"
expect_absent "38g …and the no-FILL line names no step hold for it" "Held for their step" "$(printf '%s\n' "$OUT" | /usr/bin/grep '^poker: no FILL')"

R38H="$(make_repo s38-cleared)"; new_roster "$R38H"
sp_plan_at_step "$R38H" 4 \
  "| T1 | 4 | build | landed | implementor | — | 15m | REQ-x | a.sh | landed |" \
  "| T2 | 4 | build | CI went green | implementor | T1 | 15m | REQ-x | b.sh | pending |" \
  "| T3 | 4 | build | ordinary, ready | implementor | T1 | 15m | REQ-x | c.sh | pending |" > /dev/null
poke_pressure "$R38H" 8192 1.0 tick
expect_contains "38h with the token removed the row is filled again" "poker: FILL T2 T3" "$OUT"
expect_absent "38i …and no HELD line is printed" "poker: HELD" "$OUT"

section "Section 39: the tick lints the ledger — poker: LEDGER <id> <finding> (wave-21 T5; REQ-4, AC-4.2; D4, ADR-037 decision 3)"
# `units_findings` names every ledger defect and the tick prints each as `poker: LEDGER <id> <kind> [<value>]`, after the HELD lines and before the FILL line.
R39A="$(make_repo s39-ledger)"; new_roster "$R39A"
mkrow name=w-T2 agent_id=a-w-T2 >> "$(roster_of "$R39A")"
P39A="$(sp_plan_at_step "$R39A" 4 \
  "| T1 | 4 | build | landed, no line | implementor | — | 15m | REQ-x | a.sh | landed |" \
  "| T2 | 4 | build | active, launched | w-T2 | — | 15m | REQ-x | b.sh | active |" \
  "| T3 | 4 | build | active, agent names no roster row | implementor | — | 15m | REQ-x | c.sh | active |" \
  "| T4 | 4 | build | active, another name no roster row carries | w-T4 | — | 15m | REQ-x | d.sh | active |" \
  "| T6 | 4 | build | waits on CI | implementor | T1, ext:ci-6 | 15m | REQ-x | f.sh | pending |" \
  "| T7 | 4 | build | ordinary, ready | implementor | T1 | 15m | REQ-x | g.sh | pending |")"
poke_pressure "$R39A" 8192 1.0 tick
expect_absent "39a AC-4.2 a landed row with no line, which the reader answers landed, ticks no LEDGER line" "poker: LEDGER T1" "$OUT"
expect_contains "39b …an active row whose agent is not on the roster ticks a launch line, naming the cell" \
  "poker: LEDGER T3 launch implementor" "$OUT"
expect_contains "39c …and a second such row a line of its own, naming its launch's name" "poker: LEDGER T4 launch w-T4" "$OUT"
expect_absent "39d …the launched active row is not a finding" "poker: LEDGER T2" "$OUT"
expect_eq "39f …exactly two LEDGER lines" "2" "$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^poker: LEDGER ')"
S39_HELD="$(s38_line_no 'poker: HELD ')"; S39_LEDGER="$(s38_line_no 'poker: LEDGER ')"; S39_FILL="$(s38_line_no 'poker: FILL ')"
expect_true "39g …and the LEDGER lines sit after the HELD line and before the FILL line (held=$S39_HELD ledger=$S39_LEDGER fill=$S39_FILL)" \
  test "$S39_HELD" -gt 0 -a "$S39_LEDGER" -gt "$S39_HELD" -a "$S39_FILL" -gt "$S39_LEDGER"
expect_contains "39h …and the fill is unchanged by the lint" "poker: FILL T7" "$OUT"

mkrow name=w-T3 agent_id=a-w-T3 >> "$(roster_of "$R39A")"
printf 'run/v1|ev=%s|at=2026-10-04T00:3%s:00Z\n' 'dispatch|row=T3|name=w-T3' 0 'cancel|of=dispatch|row=T4|name=w-T4' 1 >> "$(run_log "$P39A")"
seal_fixture "$P39A" "$(run_log "$P39A")"
poke_pressure "$R39A" 8192 1.0 tick
expect_contains "39i the repaired ledger's tick still reaches its fill" "poker: FILL " "$OUT"
expect_absent "39j a repaired ledger ticks no LEDGER line" "poker: LEDGER" "$OUT"

# An empty roster launches nobody: an agent-named active row there is a launch finding, not an evidence one (no roster file is its own REFUSED/QUIET answer, §13).
R39K="$(make_repo s39-empty-roster)"; new_roster "$R39K"
sp_plan_at_step "$R39K" 4 \
  "| T1 | 4 | build | active, agent-named, nobody launched | w-T1 | — | 15m | REQ-x | a.sh | active |" \
  "| T2 | 4 | build | ordinary, ready | implementor | — | 15m | REQ-x | b.sh | pending |" > /dev/null
poke_pressure "$R39K" 8192 1.0 tick
expect_contains "39k an empty roster: the agent-named active row ticks a launch line" \
  "poker: LEDGER T1 launch w-T1" "$OUT"

section "Section 40: HELD and LEDGER print in EVERY tick state — no roster, no room, over the share, no budget (wave-21 T13; REQ-3 AC-3.3, REQ-4 AC-4.1/AC-4.2; wave-28 T13)"
# Three states never reach the fill branch: the first tick (no roster file), HOLD or EMERGENCY under pressure, and a plan with no `parallel-budget`. The commit gate reads the ledger in every one, so each case expects each HELD and LEDGER line exactly once.
s40_count() { printf '%s\n' "$OUT" | /usr/bin/grep -c "^$1" 2>/dev/null; }
# The share is fixture data: the gate reads it from ${CLAUDE_CONFIG_DIR:-$HOME/.claude}/bionic/share (lib/gate.sh `gate_share`) and "a 90% load is over the share" holds only below 90, so the section runs under a config dir of its own holding share 80.
S40_CFG="$(fake_config_dir s40)"; mkdir -p "$S40_CFG/bionic"; printf '80\n' > "$S40_CFG/bionic/share"
export CLAUDE_CONFIG_DIR="$S40_CFG"

R40A="$(make_repo s40-no-roster)"
poke "$R40A" arm
P40A="$(sp_plan_at_step "$R40A" 4 \
  "| T1 | 4 | build | launched under a name no roster row carries | w-T9 | — | 15m | REQ-x | a.sh | active |" \
  "| T2 | 4 | build | waits on CI | implementor | ext:ci-40a | 15m | REQ-x | b.sh | pending |" \
  "| T3 | 4 | build | active, agent-named, no line | w-T3 | — | 15m | REQ-x | c.sh | active |")"
poke_pressure "$R40A" 8192 1.0 tick
expect_contains "40a AC-3.3 the first tick prints the ext:-held row's HELD line" "poker: HELD T2 ext:ci-40a" "$OUT"
expect_absent "40a2 AC-4.2 …and the row launched under a name no roster row carries ticks no LEDGER line, as the gate reads it" "poker: LEDGER T1" "$OUT"
expect_absent "40a3 AC-4.1 …nor does the other launched row" "poker: LEDGER T3" "$OUT"
s40_find() { bash -c '. "$1/units.sh" && units_findings "$2" "$3"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$P40A" "$1"; }
expect_eq "40a3b …the gate's reading of the same world admits both rows, and with a roster naming neither it names each launch" \
  "|launch T1 w-T9 launch T3 w-T3" "$(s40_find '')|$(new_roster "$R40A"; s40_find "$(roster_of "$R40A")" | paste -sd' ' -; rm -f "$(roster_of "$R40A")")"
expect_eq "40a4 …each HELD line once" "1" "$(s40_count 'poker: HELD ')"
expect_eq "40a5 …and no LEDGER line" "0" "$(s40_count 'poker: LEDGER ')"
S40_RUNG="$(s38_line_no 'poker: gate share=')"; S40_HELD="$(s38_line_no 'poker: HELD ')"; S40_QUIET="$(s38_line_no 'poker: QUIET')"
expect_true "40a6 …after the gate line and before the QUIET line (gate=$S40_RUNG held=$S40_HELD quiet=$S40_QUIET)" \
  test "$S40_RUNG" -gt 0 -a "$S40_HELD" -gt "$S40_RUNG" -a "$S40_QUIET" -gt "$S40_HELD"

R40B="$(make_repo s40-hold)"; new_roster "$R40B"
sp_plan_at_step "$R40B" 4 \
  "| T1 | 4 | build | launched under a name no roster row carries | w-T9 | — | 15m | REQ-x | a.sh | active |" \
  "| T2 | 4 | build | waits on CI | implementor | ext:ci-40b | 15m | REQ-x | b.sh | pending |" \
  "| T3 | 4 | build | ordinary, ready | implementor | — | 15m | REQ-x | c.sh | pending |" > /dev/null
add_row "$R40B" name=res-40b agent_id=ares40b subagent_type=bionic:researcher plan="$R40B/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
BIONIC_PROBE_BUSY_CORES_5M=7.0 poke "$R40B" tick
expect_absent "40b precondition: …and fills nothing" "poker: FILL" "$OUT"
expect_contains "40b AC-3.3 with no room the ext:-held row prints its HELD line" "poker: HELD T2 ext:ci-40b" "$OUT"
expect_contains "40b2 AC-4.2 …and the row launched under a name no roster row carries ticks a LEDGER line" "poker: LEDGER T1 launch w-T9" "$OUT"
expect_eq "40b3 …HELD once" "1" "$(s40_count 'poker: HELD ')"
expect_eq "40b4 …LEDGER once" "1" "$(s40_count 'poker: LEDGER ')"
S40_RUNG="$(s38_line_no 'poker: gate share=')"; S40_HELD="$(s38_line_no 'poker: HELD ')"
S40_LEDGER="$(s38_line_no 'poker: LEDGER ')"; S40_HOLD="$(s38_line_no 'poker: no FILL — the gate')"
expect_true "40b5 …after the gate line and before the no-room line (gate=$S40_RUNG held=$S40_HELD ledger=$S40_LEDGER noroom=$S40_HOLD)" \
  test "$S40_RUNG" -gt 0 -a "$S40_HELD" -gt "$S40_RUNG" -a "$S40_LEDGER" -gt "$S40_HELD" -a "$S40_HOLD" -gt "$S40_LEDGER"
poke_pressure "$R40B" 8192 1.0 tick
expect_contains "40b6 …the same plan on a healthy machine fills the ready row" "poker: FILL T3" "$OUT"
expect_eq "40b7 …and still prints HELD once, not once per arm" "1" "$(s40_count 'poker: HELD ')"
expect_eq "40b8 …and LEDGER once" "1" "$(s40_count 'poker: LEDGER ')"

R40C="$(make_repo s40-emergency)"; new_roster "$R40C"
sp_plan_at_step "$R40C" 4 \
  "| T1 | 4 | build | launched under a name no roster row carries | w-T9 | — | 15m | REQ-x | a.sh | active |" \
  "| T2 | 4 | build | waits on CI | implementor | ext:ci-40c | 15m | REQ-x | b.sh | pending |" > /dev/null
BIONIC_PROBE_USED_PCT=90 poke "$R40C" tick
expect_contains "40c precondition: the tick is over the share" "poker: over share — used=90% admitted: none" "$OUT"
expect_contains "40c AC-3.3 over the share the ext:-held row prints its HELD line" "poker: HELD T2 ext:ci-40c" "$OUT"
expect_contains "40c2 AC-4.2 …and the row launched under a name no roster row carries ticks a LEDGER line" "poker: LEDGER T1 launch w-T9" "$OUT"
expect_eq "40c3 …HELD once" "1" "$(s40_count 'poker: HELD ')"
expect_eq "40c4 …LEDGER once" "1" "$(s40_count 'poker: LEDGER ')"

R40D="$(make_repo s40-no-budget)"; new_roster "$R40D"
P40D="$(sp_plan_at_step "$R40D" 4 \
  "| T1 | 4 | build | launched under a name no roster row carries | w-T9 | — | 15m | REQ-x | a.sh | active |" \
  "| T2 | 4 | build | waits on CI | implementor | ext:ci-40d | 15m | REQ-x | b.sh | pending |")"
/usr/bin/grep -v '^parallel-budget:' "$P40D" > "$P40D.new" && mv "$P40D.new" "$P40D"
poke_pressure "$R40D" 8192 1.0 tick
expect_absent "40d precondition: the tick names no budget key on a plan with no line" "parallel-budget" "$OUT"
expect_contains "40d AC-3.3 with no budget the ext:-held row prints its HELD line" "poker: HELD T2 ext:ci-40d" "$OUT"
expect_contains "40d2 AC-4.2 …and the row launched under a name no roster row carries ticks a LEDGER line" "poker: LEDGER T1 launch w-T9" "$OUT"
expect_eq "40d3 …HELD once" "1" "$(s40_count 'poker: HELD ')"
expect_eq "40d4 …LEDGER once" "1" "$(s40_count 'poker: LEDGER ')"

# DISARM, the terminal tick: no other case ticks DISARM over a plan with a hold and a finding, so deleting that arm's report left every suite green.
R40E="$(make_repo s40-disarm)"; new_roster "$R40E"
bound_ago "$R40E"
P40E="$(sp_plan_at_step "$R40E" 9 \
  "| T1 | 4 | build | launched under a name no roster row carries | w-T9 | — | 15m | REQ-x | a.sh | active |" \
  "| T2 | 4 | build | waits on CI | implementor | ext:ci-40e | 15m | REQ-x | b.sh | pending |")"
L40E="$(run_log "$P40E")"
printf 'run/v1|ev=step|n=9|delivered=bionic 9.9.9; report: record/fixture/close-out.md|at=2026-10-04T00:30:00Z\n' >> "$L40E"; seal_fixture "$P40E" "$L40E"
poke_pressure "$R40E" 8192 1.0 tick
expect_contains "40e precondition: the run's step 9 records the delivery" \
  "|ev=step|n=9|delivered=bionic 9.9.9" "$(cat "$L40E")"
expect_contains "40e precondition: …and the tick decides DISARM" "decision=DISARM" "$OUT"
expect_contains "40e AC-3.3 the DISARM tick prints the ext:-held row's HELD line" "poker: HELD T2 ext:ci-40e" "$OUT"
expect_contains "40e2 AC-4.2 …and the row launched under a name no roster row carries ticks a LEDGER line" "poker: LEDGER T1 launch w-T9" "$OUT"
expect_eq "40e3 …HELD once" "1" "$(s40_count 'poker: HELD ')"
expect_eq "40e4 …LEDGER once" "1" "$(s40_count 'poker: LEDGER ')"
S40_RUNG="$(s38_line_no 'poker: gate share=')"; S40_HELD="$(s38_line_no 'poker: HELD ')"
S40_LEDGER="$(s38_line_no 'poker: LEDGER ')"; S40_DISARM="$(s38_line_no 'poker: DISARM')"
expect_true "40e5 …after the gate line and before the DISARM line (gate=$S40_RUNG held=$S40_HELD ledger=$S40_LEDGER disarm=$S40_DISARM)" \
  test "$S40_RUNG" -gt 0 -a "$S40_HELD" -gt "$S40_RUNG" -a "$S40_LEDGER" -gt "$S40_HELD" -a "$S40_DISARM" -gt "$S40_LEDGER"
expect_contains "40f the section read its own share, never the machine's (the gate line names 80)" "poker: gate share=80" "$OUT"
unset CLAUDE_CONFIG_DIR
section "SHARE — the verb prints the reserve and sets it (REQ-6, AC-6.2)"
# One config dir on a planted 8-core world; the verb reads and writes the files the gate reads.
SS_CFG="$(fake_config_dir sshare)"
ss_verb() { ( cd "$TMPROOT" && CLAUDE_CONFIG_DIR="$SS_CFG" bash "$POKER" share "$@" 2>&1 ); }
expect_eq "SS.1 share prints the share, the default reserve, the cores and the room" \
  "share=92 reserve=1 cores=8 room=6.36" "$(ss_verb)"
ss_verb reserve=2 >/dev/null
expect_eq "SS.2 reserve=2 writes 2 and the next print reads it (room 5.36)" \
  "2|share=92 reserve=2 cores=8 room=5.36" "$(sed -n 1p "$SS_CFG/bionic/reserve")|$(ss_verb)"
ss_verb reserve=9 >/dev/null; SS_RC=$?
expect_eq "SS.3 reserve=9 on 8 cores exits 2 and leaves the file as it was" \
  "2|2" "$SS_RC|$(sed -n 1p "$SS_CFG/bionic/reserve")"
ss_res() { printf '%s\n' "$1" > "$SS_CFG/bionic/reserve"; ss_verb reserve="$1" >/dev/null; echo "$?|$(ss_verb | sed -n 's/.* reserve=\([^ ]*\) .*/\1/p')"; }
expect_eq "SS.4 the verb and gate_reserve (its print) judge a reserve alike: ten characters refused by both (2, read 1), 2.5 taken by both" \
  "2|1 0|2.5" "$(ss_res 0000000002) $(ss_res 2.5)"
section "Section 41: the quiet Patrol, tick side — band, hold, digest (wave-24 T7; REQ-4 AC-4.2–4.6, 4.9; D1, D4; ADR-041)"
# The prompt asked for a `fill-declined:` line on every tick, the band ignored STANDDOWN, and the tick wrote a fresh stop order for the same finished agent every tick. The fix: a hold that stands while its fingerprint does, a digest that makes an unchanged tick one line, and a prompt that asks only for what the tick printed.
# Fixtures are synthesized in the suite's sandbox: roster rows through `roster_row`, the panel through tests/lib/live-answer.sh's corpus, the completion message in the envelope §30b plants. The hold and stand-down are written by the real verbs; §41c's Stop drive is the shipped hooks/stop.sh.

S41_CFG="$(fake_config_dir s41-quiet)"
# The share is fixture data: 41h drives a 90% reading and the gate's default is 92, so the section pins 80 as §40 does.
mkdir -p "$S41_CFG/bionic"; printf '80\n' > "$S41_CFG/bionic/share"
export CLAUDE_CONFIG_DIR="$S41_CFG"
S41_TR="$S41_CFG/projects/-fixture-project/$SID.jsonl"
orders_of() { printf '%s/.bionic/tmp/stop-orders-%s.state' "$1" "${2:-$SID}"; }
s41_msg() {
  jq -nc --arg b "<teammate-message teammate_id=\"$1\" color=\"blue\" summary=\"r\">
report
</teammate-message>" '{type:"user",timestamp:"2026-09-05T00:50:10.000Z",message:{role:"user",content:$b}}'
}
s41_transcript() {
  local n="$1" i tmp="$TMPROOT/s41.panel"; shift
  plant_answer "$tmp" fresh "$@"
  { head -1 "$tmp"; i=0; while [ "$i" -lt "$n" ]; do s41_msg w-1; i=$((i + 1)); done; tail -n +2 "$tmp"; } > "$S41_TR"
}
# A writer is done when its row has landed, not when its record is on disk: the tick stands a writer down only once the roster carries its landing's mark.
S41_LIB="$BIONIC_SCRIPTS_DIR/payload/scripts/lib"
s41_world() {
  local r; r="$(make_repo "$1")"; new_roster "$r"; bound_ago "$r"
  local p; p="$(wave_plan_at "$r" "epic-99-fixture/wave-41.plan.md" \
    "writers=1 suites=2 worktrees=8 test_jobs=8 source=user" \
    "| R1 | 4 | build | ready row | implementor | — | 15m | REQ-x | r1.sh | pending |")"
  bind_marker "$r" "$p"
  echo "done" > "$r/w1-report.md"; backdate "$r/w1-report.md" 300
  add_row "$r" name=w-1 agent_id=aw1-41414141414141 deliverable="$r/w1-report.md" \
    duration="4 hours" launched_at="$(iso_ago 600)" "$(said "$r" w-1)"
  bash -c '. "$1/roster.sh" && roster_mark_landed "$2" w-1 "$3" 2026-09-05T00:51:00Z' _ "$S41_LIB" \
    "$(roster_of "$r")" "$(printf 'a%.0s' $(seq 1 40))"
  printf '%s' "$r"
}
s41_landed() {
  bash -c '. "$1/roster.sh" && roster_landed "$2" w-1' _ "$S41_LIB" "$(roster_of "$1")" 2>/dev/null
}
s41_count() {
  printf '%s\n' "$1" | grep -cF -- "$2" | tr -d ' '
}

R41B="$(s41_world s41-band)"
s41_transcript 1 "w-1:idle"
poke "$R41B" tick
S41B_OUT="$OUT"
expect_contains "41b precondition: the writer's row carries its landing's mark" \
  "$(printf 'a%.0s' $(seq 1 40))" "$(s41_landed "$R41B")"
expect_contains "41b precondition: the MET row on the panel is stood down" "poker: STANDDOWN w-1" "$S41B_OUT"
expect_contains "41b AC-4.2 …and the slot it frees is filled in the same tick: the decision is FILL" "decision=FILL" "$S41B_OUT"
expect_absent "41b2 …never QUIET beside a STANDDOWN line" "decision=QUIET" "$S41B_OUT"
expect_contains "41b3 …and the order is written" "target=w-1" "$(cat "$(orders_of "$R41B")" 2>/dev/null)"
expect_contains "41b4 AC-4.12 …and the STANDDOWN line names the standing answer" "answer STANDDOWN w-1 --why" "$S41B_OUT"

S41_STOP="${BIONIC_HOOKS_DIR}/stop.sh"
s41_turn() {
  local tr="$1/s41-turn.jsonl"
  {
    [ -z "${3:-}" ] || jq -nc --arg t "$3" '{type:"system",subtype:"stop_hook_summary",timestamp:$t}'
    jq -nc --arg t "continue the run" '{type:"user",isMeta:true,isSidechain:false,userType:"external",message:{role:"user",content:$t}}'
    jq -nc --arg c "bash $POKER tick" '{type:"assistant",isSidechain:false,message:{role:"assistant",content:[{type:"tool_use",id:"toolu_01S41TICK",name:"Bash",input:{command:$c}}]}}'
    jq -nc --arg o "$2" '{type:"user",isSidechain:false,message:{role:"user",content:[{type:"tool_result",tool_use_id:"toolu_01S41TICK",content:$o}]}}'
    jq -nc '{type:"assistant",isSidechain:false,message:{role:"assistant",content:[{type:"tool_use",id:"toolu_01S41TL",name:"TaskList",input:{}}]}}'
    jq -nc '{type:"assistant",isSidechain:false,message:{role:"assistant",content:[{type:"text",text:"Continuing."}]}}'
  } > "$tr"
  printf '%s' "$tr"
}
s41_stop() {
  S41_STOP_D="$1"
  S41_STOP_OUT="$(jq -nc --arg t "$2" --arg c "$1" --arg s "$SID" \
      '{session_id:$s,transcript_path:$t,cwd:$c,hook_event_name:"Stop",stop_hook_active:false}' \
    | env CLAUDE_CODE_SESSION_ID="$SID" bash "$S41_STOP" 2>/dev/null)"
}
s41_refused() { duty_channel "$S41_STOP_OUT"; }
s41_reason() { duty_reason "$S41_STOP_OUT" "$(duty_path "$S41_STOP_D" "$SID")"; }
s41_stop "$R41B" "$(s41_turn "$R41B" "$S41B_OUT")"
expect_contains "41b5 the CONTROL: the real stop wall refuses an unanswered stand-down on this drive" \
  "stand-down unanswered" "$(s41_reason)"

# A bare `<reason>` pasted as printed is a redirect from a file named `reason`, so both lines print it as one quoted placeholder.
s41_hold_argv() {
  local l
  l="$(printf '%s\n' "$1" | /usr/bin/grep -o "bash [^ ]*session-poker.sh answer STANDDOWN [A-Za-z0-9_.-]* --why 'why it stays up'" | head -1)"
  [ -n "$l" ] || return 0
  eval "set -- $l"
  printf '%s|%s|%s' "$#" "$5" "$7"
}
S41B_WALL="$(s41_reason)"
expect_eq "41b6 critic I4 the tick's STANDDOWN line pastes as one answer of w-1 with a quoted reason" \
  "7|w-1|why it stays up" "$(s41_hold_argv "$S41B_OUT")"
expect_eq "41b7 …and the stop wall's refusal prints the same command for the same row" \
  "7|w-1|why it stays up" "$(s41_hold_argv "$S41B_WALL")"
s41_stop "$R41B" "$(s41_turn "$R41B" "$S41B_OUT" 2099-01-01T00:00:00.000Z)"
# The ordered w-1 holds no slot, so with writers=1 and R1 ready the one duty left is R1's fill.
S41B8_WHY="$(s41_reason)"
expect_contains "41b8 a stand-down ordered before the previous turn ended is not owed: the turn end owes the fill of R1" \
  "ready with room: R1 (dispatch, or make each wait)" "$S41B8_WHY"
expect_absent "41b8b …and names no stand-down" "stand-down unanswered" "$S41B8_WHY"

R41H="$(s41_world s41-hold)"
s41_transcript 1 "w-1:idle"
poke "$R41H" tick; poke "$R41H" answer STANDDOWN w-1 --why "addendum"
expect_eq "41c the stand-down answered exits 0" "0" "$RC"
S41H_ROW="$(grep -F '|name=w-1|' "$(roster_of "$R41H")" | tail -1)"
expect_regex "41c2 …and appends the row with held=<at> <reason> fp=<launch>:<mtime>:<count>" \
  '\|held=[0-9TZ:-]+ addendum fp=[0-9TZ:-]+:[0-9]+:1\|' "$S41H_ROW"
poke "$R41H" tick
S41H_T1="$OUT"
poke "$R41H" tick
S41H_T2="$OUT"
expect_eq "41c3 two ticks print exactly one answered note" "1" \
  "$(s41_count "$S41H_T1
$S41H_T2" "poker: ANSWERED STANDDOWN w-1 — ")"
expect_contains "41c4 …which carries the reason" "— addendum" "$S41H_T1"
expect_absent "41c5 …and neither tick stands it down" "poker: STANDDOWN" "$S41H_T1$S41H_T2"
expect_eq "41c6 …nor writes it an order past the one the stand-down wrote" "1" "$(/usr/bin/grep -c 'target=w-1' "$(orders_of "$R41H")" 2>/dev/null)"
s41_stop "$R41H" "$(s41_turn "$R41H" "$S41H_T1")"
expect_eq "41c7 AC-4.3 the real stop wall ends the held tick's turn with no decline text" "" \
  "$(s41_refused)"
poke "$R41H" extend w-1 "more work"
expect_absent "41c8 the copy a successor row takes drops held=" "held=" \
  "$(grep -F '|name=w-1|' "$(roster_of "$R41H")" | tail -1)"
expect_contains "41c9 …while the row it copied from carried it" "held=" "$S41H_ROW"
poke "$R41H" answer STANDDOWN w-nobody --why "x"
expect_eq "41c10 answer refuses a name no stand-down names (exit 1)" "1" "$RC"
poke "$R41H" answer STANDDOWN w-1 --why "   "
expect_eq "41c11 C3 answer with a blank reason is the usage error (exit 2)" "2" "$RC"
poke "$R41H" answer STANDDOWN w-1 --why "
"
expect_eq "41c12 C3 …and so is one of tabs and line breaks" "2" "$RC"

s41_fp_case() {
  local R; R="$(s41_world "s41-fp-$1")"
  s41_transcript 1 "w-1:idle"
  poke "$R" tick; poke "$R" answer STANDDOWN w-1 --why "idle on purpose"
  poke "$R" tick
  expect_contains "41d-$1 precondition: answered before the change" "poker: ANSWERED STANDDOWN w-1 — " "$OUT"
  eval "$2"
  poke "$R" tick
  expect_contains "41d-$1 AC-4.4 after the change the row is stood down again" "poker: STANDDOWN w-1" "$OUT"
  expect_contains "41d-$1 …and the order returns" "target=w-1" "$(cat "$(orders_of "$R")" 2>/dev/null)"
}
# The launch moves while the held= string is carried verbatim, so only the comparison can see it.
s41_fp_case launch 'grep -F "|name=w-1|" "$(roster_of "$R")" | tail -1 | sed "s/|launched_at=[^|]*|/|launched_at=$(iso_ago 500)|/" >> "$(roster_of "$R")"'
s41_fp_case mtime 'backdate "$R/w1-report.md" 200'
s41_fp_case message 's41_transcript 2 "w-1:idle"'

R41DC="$(s41_world s41-decline)"
s41_transcript 1 "w-1:idle"
poke "$R41DC" tick
expect_contains "41dc precondition: the tick stands w-1 down" "poker: STANDDOWN w-1" "$OUT"
S41DC_TR="$(s41_turn "$R41DC" "$OUT")"
jq -nc '{type:"assistant",isSidechain:false,message:{role:"assistant",content:[{type:"text",text:"standdown-declined: w-1 is kept for a second pass"}]}}' >> "$S41DC_TR"
s41_stop "$R41DC" "$S41DC_TR"
S41DC_WHY="$(s41_reason)"
expect_contains "41dc2 the decline answers the stand-down: the turn end owes the fill of R1" \
  "ready with room: R1 (dispatch, or make each wait)" "$S41DC_WHY"
expect_absent "41dc2b …and names no stand-down" "stand-down unanswered" "$S41DC_WHY"
add_row "$R41DC" name=busy2 deliverable="$R41DC/never-written-2.md" duration="4 hours" launched_at="$(iso_ago 60)"
s41_transcript 1 "w-1:idle" "busy2:running"
poke "$R41DC" tick
expect_absent "41dc3 precondition: the tick prints in full" "unchanged since" "$OUT"
expect_contains "41dc3 AC-4.6 the next tick reads the decline as the stand-down's answer" "poker: ANSWERED STANDDOWN w-1 — " "$OUT"
expect_absent "41dc4 …and does not stand w-1 down again" "poker: STANDDOWN" "$OUT"
s41_stop "$R41DC" "$(s41_turn "$R41DC" "$OUT")"
expect_eq "41dc5 AC-4.6 the second turn, same agent and no decline text, is not refused" "" \
  "$(s41_refused)"
s41_transcript 2 "w-1:idle" "busy2:running"
poke "$R41DC" tick
expect_contains "41dc6 a new message from w-1 voids the decline: the tick stands it down" "poker: STANDDOWN w-1" "$OUT"
s41_stop "$R41DC" "$(s41_turn "$R41DC" "$OUT")"
expect_contains "41dc7 …and that turn, with no answer, is refused" "stand-down unanswered" \
  "$(s41_reason)"

R41I="$(s41_world s41-hold-idle)"
s41_transcript 1 "w-1:idle"
poke "$R41I" tick; poke "$R41I" answer STANDDOWN w-1 --why "auditor kept for a second pass"
poke "$R41I" tick
S41I_T1="$OUT"
rm -f "$(digest_of "$R41I")"
poke "$R41I" tick
expect_contains "41e precondition: the answered row prints its note" "poker: ANSWERED STANDDOWN w-1 — " "$S41I_T1$OUT"
expect_absent "41e AC-4.5 two ticks over a held idle row draw no NOTIFY" "NOTIFY" "$S41I_T1$OUT"

R41D="$(make_repo s41-digest)"; new_roster "$R41D"; bound_ago "$R41D"
add_row "$R41D" name=busy deliverable="$R41D/never-written.md" duration="4 hours" \
  launched_at="$(iso_ago 60)"
plant_answer "$S41_TR" fresh "busy:running"
poke "$R41D" tick
S41D_T1="$OUT"
expect_contains "41f2 the first tick prints its decision" "decision=QUIET" "$S41D_T1"
expect_contains "41f3 …and, QUIET with a row open, prints WAITING (wave-26 T15; D16)" "poker: WAITING" "$S41D_T1"
expect_contains "41f3b …and owes no task-list duty" "duty=none" "$(cat "$(digest_of "$R41D")" 2>/dev/null)"
poke "$R41D" tick
expect_eq "41f4 AC-4.9 with no plan to report on, the second tick's stdout is exactly one line" "1" \
  "$(printf '%s\n' "$OUT" | wc -l | tr -d ' ')"
expect_regex "41f5 …and the last line is the unchanged line" \
  "^poker: unchanged since [0-9TZ:-]+ — decision=QUIET$" "$(printf '%s\n' "$OUT" | tail -1)"
expect_contains "41f6 …and the duty is none" "duty=none" "$(cat "$(digest_of "$R41D")" 2>/dev/null)"
add_row "$R41D" name=busy2 deliverable="$R41D/never-written-2.md" duration="4 hours" \
  launched_at="$(iso_ago 60)"
poke "$R41D" tick
expect_absent "41f7 a new row is a change: the full tick prints" "unchanged since" "$OUT"
expect_contains "41f8 …with its decision line" "decision=" "$OUT"

R41X="$(make_repo s41-emergency)"; new_roster "$R41X"; bound_ago "$R41X"
add_row "$R41X" name=suite-writer deliverable="$R41X/never-written.md" duration="4 hours" \
  claims="bash tests/run.sh" launched_at="$(iso_ago 60)"
plant_answer "$S41_TR" fresh "suite-writer:running"
BIONIC_PROBE_USED_PCT=90 poke "$R41X" tick
expect_contains "41h precondition: the first tick over the share names what holds the memory" "poker: over share" "$OUT"
BIONIC_PROBE_USED_PCT=90 poke "$R41X" tick
expect_contains "41h2 the second tick over the same facts still prints in full" "poker: over share" "$OUT"
expect_absent "41h3 …never as unchanged" "unchanged since" "$OUT"

# A break the follower names is news: the line it prints moves the digest once, and the tick after it is quiet again.
R41B="$(make_repo s41-break)"; new_roster "$R41B"; bound_ago "$R41B"
P41B="$(sp_plan_at_step "$R41B" 4 "| T1 | 4 | build | landed | implementor | — | 15m | REQ-x | a.sh | landed |" \
  "| T3 | 4 | build | ordinary, ready | implementor | T1 | 15m | REQ-x | c.sh | pending |")"
L41B="$(plan_fixture_log "$P41B")"; B41A="$(printf 'b%.0s' $(seq 40))"; B41B="$(printf 'c%.0s' $(seq 40))"
poke "$R41B" tick; poke "$R41B" tick
expect_contains "41i precondition: a tick over the same facts is the unchanged line" "unchanged since" "$OUT"
printf 'run/v1|ev=break|merge=%s|rows=T1|test=b.test.sh|head=%s|log=-\n' "$B41A" "$B41A" >> "$L41B"; seal_fixture "$P41B" "$L41B"
poke "$R41B" tick
expect_contains "41i2 AC-3.3 a new break is news: the tick prints it" "poker: BREAK b.test.sh red since T1 ${B41A:0:12}" "$OUT"
expect_absent "41i3 …and not as unchanged" "unchanged since" "$OUT"
poke "$R41B" tick
expect_contains "41i4 the break told, the next tick over it is the unchanged line" "unchanged since" "$OUT"
printf 'run/v1|ev=break|merge=%s|rows=T3|test=d.test.sh|head=%s|log=-\n' "$B41B" "$B41B" >> "$L41B"; seal_fixture "$P41B" "$L41B"
poke "$R41B" tick
expect_contains "41i5 a break of another file at another merge is news again" "poker: BREAK d.test.sh red since T3 ${B41B:0:12}" "$OUT"
expect_absent "41i6 …and not as unchanged" "unchanged since" "$OUT"
unset CLAUDE_CONFIG_DIR

section "§BORN-BREAK: a fix is born of a break by the unit's name as its break event wrote it (AC-3.2)"
# fails-when: a break event backs no born row, so a red the follower named is fixed only after a proof-add by hand (BB-1,
# BB-2); a refusal leaves out the units the breaks on record name (BB-3).
BB_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
RBB="$(make_repo born-break)"; ( cd "$RBB" && git commit -q --allow-empty -m init ); BB_C1="$(git -C "$RBB" rev-parse HEAD)"
BB_C2="$(git -C "$RBB" commit-tree "$(git -C "$RBB" rev-parse "${BB_C1}^{tree}")" -p "$BB_C1" -m second)"
git -C "$RBB" update-ref refs/heads/wave/01-fixture "$BB_C2"
PBB="$(s42_plan "$RBB" 4 $'  worktree: .worktrees/01-fixture\n  base-sha: abc1234\n  branch: wave/01-fixture\n  working-branch: wave/01-fixture')"
awk '{ print } /^rigor: / { print "fix-cap: 8" }' "$PBB" > "$PBB.n" && mv "$PBB.n" "$PBB"
( cd "$RBB" && git add -f "$PBB" && git commit -qm plan ) >/dev/null 2>&1; BB_LOG="$(run_log "$PBB")"; mkdir -p "${BB_LOG%/*}"
printf 'run/v1|ev=break|merge=%s|rows=T2|test=tests/run.sh|head=%s|log=-|at=2026-11-04T10:00:00Z\n' "$BB_C1" "$BB_C2" >> "$BB_LOG"
printf 'run/v1|ev=break|merge=-|rows=-|test=c.test.sh|why=none|said=no earlier whole run passed it|head=%s|log=-|at=2026-11-04T10:00:01Z\n' "$BB_C2" >> "$BB_LOG"
seal_fixture "$PBB" "$BB_LOG"
bb_add() { ta_add "$RBB" "$1" 4 build 'fix the red. The red suite turns green.' bionic:implementor '—' 30 REQ-5 "lib/$1.sh" --born "regression:$2"; }
bb_add T6 tests/run.sh
expect_eq "BB-1 a break naming the whole command backs a born row by that name: exit 0, the born event reading the break's merge" "0|1" \
  "$RC|$(/usr/bin/grep -c "|ev=born|row=T6|reason=regression tests/run.sh|finding=break@${BB_C1:0:12}|" "$BB_LOG")"
bb_add T7 c.test.sh
expect_eq "BB-2 a break that names no merge backs one by the file's name, reading its red version" "0|1" \
  "$RC|$(/usr/bin/grep -c "|ev=born|row=T7|reason=regression c.test.sh|finding=break@${BB_C2:0:12}|" "$BB_LOG")"
bb_add T8 greet
expect_eq "BB-3 a name no break holds is refused, nothing born, and the refusal names the units the breaks on record name" "1|0|1" \
  "$RC|$(/usr/bin/grep -c '|ev=born|row=T8|' "$BB_LOG")|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'the breaks on record name tests/run.sh, c.test.sh')"
[ "$RC" = 1 ] || printf '      the verb said: %s\n' "$OUT"
POKE_BOUND="$BB_BOUND_WAS"

section "§NAMES-ACT: the tick's no-FILL lines name what the page or the log holds and the verb that writes it"
# A run at 15 holds its approval in its log and its plan under the docs root, never in a state section, which the write hook refuses.
# fails-when: a line names a state section, or names no verb.
export CLAUDE_CONFIG_DIR="$SP_CONFIG_DIR"
RNA="$(make_repo names-act)"; new_roster "$RNA"
SP_APPROVED_LINE="" sp_plan_at_step "$RNA" 4 "| T1 | 4 | build | the first | implementor | — | 30 | REQ-1 | a.sh | pending |" >/dev/null
poke "$RNA" tick; NA_FILL="$(printf '%s\n' "$OUT" | /usr/bin/grep '^poker: no FILL')"
expect_contains "NA-1 a page at 15 whose log holds no approval: the line names the approve verb" "session-poker.sh approve plan" "$NA_FILL"
expect_absent "NA-1b …and no state section" "SDLC State" "$NA_FILL"
RNB="$(make_repo names-none)"; new_roster "$RNB"; poke "$RNB" tick
NA_NONE="$(printf '%s\n' "$OUT" | /usr/bin/grep -E '^poker: (note: no FILL|QUIET)')"
expect_contains "NA-2 a root with no run's plan: the FILL line and the QUIET line each name the bind verb" "2" "$(printf '%s\n' "$NA_NONE" | /usr/bin/grep -c 'bind <plan>')"
expect_absent "NA-2b …and no state section" "SDLC State" "$NA_NONE"

section "§NEXT-ACT: a refused drop, a drop whose folder stands and an absent release check each name a command (AC-29.7)"
# fails-when: any of the three prints names no command, or a named command does not do what it is named for.
NX="$(make_repo next-act)"; git -C "$NX" commit -q --allow-empty -m init; new_roster "$NX"
printf 'release-check: true\n' > "$NX/.bionic/config.yaml"
git -C "$NX" worktree add -q -b wt/T2 "$NX/.worktrees/01-T2" >/dev/null 2>&1; NX_T="$(cd "$NX/.worktrees/01-T2" && pwd -P)"
git -C "$NX" branch wave/01-fixture
# T2's cell reads pending before the page takes its shape at 15, so the launch and the tree that hold it stand in the log alone.
NXP="$(s34_page "$NX" 4 "  worktree: .worktrees/01-fixture
  base-sha: $(git -C "$NX" rev-parse --short HEAD)
  branch: wave/01-fixture")"
sed 's/| 01-T2 | abc1234 | active |/| — | — | pending |/' "$NXP" > "$NXP.t" && mv "$NXP.t" "$NXP"
sp_at15 "$NXP"; bound_marker "$NX" "$SID" "$NXP" >/dev/null 2>&1; NXL="$(run_log "$NXP")"
printf 'run/v1|ev=%s|at=2026-10-04T00:3%s:00Z\n' "tree|row=T2|path=$NX_T|branch=wt/T2|base=abc1234" 0 'dispatch|row=T2|name=w-T2' 1 >> "$NXL"
seal_fixture "$NXP" "$NXL"
mkrow name=w-T2 agent_id=a-w-T2 launched_at=2026-10-19T00:00:00Z >> "$(roster_of "$NX")"
NX_DROP="task-add T2 --drop"
nx_cmd() { printf '%s\n' "$OUT" | /usr/bin/grep -o "bash [^ ]*/$1 [^,]*" | head -1; }
poke "$NX" task-add T2 --drop --why 'not owed'
NX_STOP="$(nx_cmd stop-orders.sh)"
expect_eq "NX-1 a row a writer holds is not dropped: the refusal names the stop, the command that records it and the drop again" \
  "1|bash $BIONIC_HOOKS_DIR/stop-orders.sh stopped w-T2|1|1" \
  "$RC|$NX_STOP|$(printf '%s' "$OUT" | /usr/bin/grep -c 'Stop w-T2')|$(printf '%s' "$OUT" | /usr/bin/grep -c "session-poker.sh $NX_DROP --why")"
NX_CFG="$NX-cfg"; NX_TR="$NX_CFG/projects/$(bash -c '. "$1/detect.sh" >/dev/null 2>&1; project_slug "$2"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$NX")"
mkdir -p "$NX_TR"
{ jq -nc '{type:"assistant",timestamp:"2026-10-20T00:00:00Z",message:{role:"assistant",content:[{type:"tool_use",id:"toolu_nx",name:"TaskStop",input:{task_id:"w-T2"}}]}}'
  jq -nc '{type:"user",timestamp:"2026-10-20T00:00:00Z",message:{role:"user",content:[{type:"tool_result",tool_use_id:"toolu_nx",content:"done"}]}}'
} > "$NX_TR/$SID.jsonl"
NX_OUT="$( cd "$NX" && CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_CONFIG_DIR="$NX_CFG" bash -c "$NX_STOP" 2>&1 )"; NX_RC=$?
expect_eq "NX-2 the named command, run after the stop, takes the launch back (exit 0)" "0|1" \
  "$NX_RC|$(printf '%s' "$NX_OUT" | /usr/bin/grep -c 'row T2 is pending again')"
[ "$NX_RC" = 0 ] || printf '      it said: %s\n' "$NX_OUT"
poke "$NX" task-add T2 --drop --why 'not owed'
NX_RM="$(printf '%s\n' "$OUT" | /usr/bin/grep -o "bash [^ ]*/spawn-worktree.sh remove [^,]*" | head -1)"
expect_eq "NX-3 the drop is then accepted, and names the folder that stands and the command that removes it and keeps its branch" \
  "0|1|bash $BIONIC_SCRIPTS_DIR/payload/scripts/spawn-worktree.sh remove $NX_T|1" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c "its folder $NX_T stands")|$NX_RM|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'keeping its branch')"
( cd "$NX" && CLAUDE_CODE_SESSION_ID="$SID" bash -c "$NX_RM" >/dev/null 2>&1 ); NX_RC=$?
expect_eq "NX-4 that command removes the folder and keeps the branch" "0|gone|1" \
  "$NX_RC|$([ -d "$NX_T" ] && echo stands || echo gone)|$(git -C "$NX" branch --list wt/T2 | /usr/bin/grep -c wt/T2)"
poke "$NX" task-add T2 --drop --why 'not owed'
expect_eq "NX-5 with the folder gone the drop says nothing of one" "0|0" "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'its folder')"
poke "$NX" current 8
expect_eq "NX-6 an absent release check is printed with the command that settles it" "1|1|1" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c "$(printf '^check\tabsent')")|$(printf '%s\n' "$OUT" | /usr/bin/grep -c "run: bash $BIONIC_HOOKS_DIR/session-poker.sh release-check")"

finish
