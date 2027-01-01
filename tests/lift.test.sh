#!/bin/bash
# tests/lift.test.sh — the person's yes opens one refused act, once, at the head it was refused at (lib/acts.sh, A LIFT).
# Each exit a refusal leaves by is asked by an act it refuses: the poker's `die`, the command gate's fold, the write gate
# and the tree command's `_wt_refuse`. No case has a host: the release a lift opens ends at a remote the fixture lacks.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/release-approval.prelude.sh"

LF_N=0
lf_hook() {  # <hook> <tool> <tool input> [<agent>] -> RC, OUT of the hook on that call, as the lead's or as an agent's
  LF_N=$((LF_N + 1))
  OUT="$(jq -n --arg s "$SID" --arg d "$RFC" --arg t "$2" --argjson i "$3" --arg u "tu-$LF_N" --arg a "${4:-}" '{session_id:$s, cwd:$d,
    hook_event_name:"PreToolUse", tool_name:$t, tool_input:$i, tool_use_id:$u} + if $a == "" then {} else {agent_id:$a} end' \
    | CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/$1" 2>&1)"; RC=$?
}
lf_gate() { lf_hook bash-walls.sh Bash "$(jq -n --arg c "$1" '{command:$c}')" "${2:-}"; }  # <command> [<agent>]
lf_key() { printf '%s\n' "$1" | sed -n "s/^.*to lift this once, on the person.s yes at .* lift \([^ ]*\)$/\1/p" | tail -1; }  # <output> -> the key its lift line names
lf_events() { /usr/bin/grep "|act=$1|" "${2:-$FC_LOG}" | /usr/bin/grep -oE 'ev=hand[|]what=lift|ev=lifted' | paste -sd' ' -; }  # <key> [<log>]
lf_lift() { poke "$RFC" lift "$1"; }
lf_yes() { LF_K="$(lf_key "$OUT")"; lf_lift "$LF_K"; }
lf_bad() { fc_line review "$FC_R" "2026-10-12T1$2:00:00Z" "record/wave-x/$1.md" "$1" w-read fail piece >> "$FC_LOG"; }  # <question> <hour> -> it failed at the head
# lf_once <what> <exit once opened> <what it prints then> <act>... -> the act refused with its lift line, lifted, through once
# and refused again; LF_K the key
lf_once() {
  local w="$1" want="$2" says="$3" first second; shift 3
  "$@"; first="$RC"; LF_K="$(lf_key "$OUT")"
  expect_nonempty "$w: refused (exit $first), and the refusal ends with its lift line" "$LF_K"
  expect_eq "$w: …and no lift stands before the person's yes" "" "$(lf_events "$LF_K")"
  lf_lift "$LF_K"; "$@"; second="$RC"
  expect_contains "$w: …lifted, it goes through" "$says" "$OUT"
  "$@"
  expect_eq "$w: …once: the act's exits, the same key asked again, and one lift with one use in the log" \
    "$want|$first|$LF_K|ev=hand|what=lift ev=lifted" "$second|$RC|$(lf_key "$OUT")|$(lf_events "$LF_K")"
}
lf_unproven() {  # -> the release approved at a head no whole run proves
  fc_plan "$(fc_floor "$FC_B")
$(fc_reads "$FC_C")
run/v1|ev=approval|key=release|head=$FC_R|by=me|said=ship|at=2026-10-12T14:00:00Z"
}

section "§VERB: a verb's refusal is lifted once, on the person's yes at Claude Code's prompt, at one head"
# fails-when: `die` reads no lift or prints no line (V1, V2); a lift opens a second act (V1); a
# refusal no word can supply, or one past which another act would run, prints one (V4); an agent's lift is taken (V5); the
# facts or the lifted proof leave the lift out (V2, V6); a check spends one (V7); the prompt hides what was refused (V8); one
# nobody was asked about, or whose refusal is not kept as said, is taken (V9); a yes to
# one refusal opens another (V7, V10); or the pull request calls a lifted review plain (V11).
lf_unproven
lf_once "V1 release of a version not proven" 4 "no remote named origin" fc_release
LF_V1="$LF_K"
printf 'a run by hand\n' > "$FC_REC/hand.log"
lf_proof() { poke "$RFC" proof-add regression record/wave-x/hand.log; }
lf_once "V2 proof-add of a log no run recorded" 0 "kind=regression head=$FC_R evidence=record/wave-x/hand.log" lf_proof
fc_release
expect_contains "V2 …and the proof stands: the release it was missing goes on" "no remote named origin" "$OUT"
expect_contains "V2 …its event saying which refusal was lifted" "|lift=$LF_K|" "$(/usr/bin/grep 'ev=proof|kind=regression|' "$FC_LOG" | tail -1)"
fc_page
expect_contains "V6 the release's facts count the lifts" "lift · 2" "$FC_OUT"
expect_contains "V6 …and list each with the act and the refusal they said yes to" "$LF_V1 · yes at Claude Code's prompt to: Let this through once? bionic refused: release 1.0.0 REFUSED — " "$(cat "$FC_REC/hand-acts.md")"
poke "$RFC" release
expect_eq "V4 a malformed call is refused with no lift line, its usage printed" "2||yes" "$RC|$(lf_key "$OUT")|$(fc_has "$OUT" 'release takes the version')"
poke "$RFC" release 9.9
expect_eq "V4 …and so is a version not the plan's" "1||yes" "$RC|$(lf_key "$OUT")|$(fc_has "$OUT" 'release 9.9 is not the plan')"
OUT="$( cd "$RFC" && CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER" lift commit.V5 2>&1 )"; RC=$?
expect_eq "V5 a lift the lead did not type is refused, writes nothing and names no lift" "1||" "$RC|$(lf_events commit.V5)|$(lf_key "$OUT")"
expect_contains "V5 …saying whose word it is" "only a command the lead typed records the person's word" "$OUT"
lf_unproven; fc_release; LF_K="$(lf_key "$OUT")"; LF_T="$(printf '%s\n' "$OUT" | sed -n 's/^poker: \(REFUSED .*\)/\1/p')"
TYPED_THEN="sed -i '' '/question=Let this through once/d' '$FC_LOG'" lf_lift "$LF_K"
expect_eq "V9 a yes the prompt never asked for lifts nothing" "1||yes" "$RC|$(lf_events "$LF_K")|$(fc_has "$OUT" 'prompt did not show the person this lift')"
lf_gate "bash $POKER lift $LF_K"
expect_contains "V8 the prompt shows the act and the refusal whole, and says what a yes and a no do" \
  "Let this through once? bionic refused: release 1.0.0"$'\n'"$LF_T"$'\n'" It runs once if you approve, and stays refused if you decline." "$(jq -r .hookSpecificOutput.permissionDecisionReason <<< "$OUT")"
lf_gate "bash $POKER lift $LF_K" a-1
expect_eq "V8 …and an agent's is refused, asking nobody" "2|" "$RC|$(fc_has "$OUT" '"permissionDecision": "ask"')"
expect_eq "V8 a long refusal is cut, with the count of lines left out" "(cut here; lines not shown: 500)" \
  "$(fc_lib '. "$1/acts.sh"; _lift_shown "$(seq 1001 1900)"; tail -1 <<< "$_LIFT_T"')"
printf . >> "$RFC/.bionic/tmp/lift-$SID.$LF_K.said.state"; lf_lift "$LF_K"
expect_eq "V9 …nor does one whose kept refusal is not the one said" "1||yes" "$RC|$(lf_events "$LF_K")|$(fc_has "$OUT" 'prompt did not show the person this lift')"

lf_unproven; poke "$RFC" current 7; lf_yes; poke "$RFC" current 8
expect_eq "V7 a yes to the step to 7 opens no step to 8, and stays unspent" "1|yes|ev=hand|what=lift" \
  "$RC|$(fc_has "$OUT" 'REFUSED — current: 8')|$(lf_events "$LF_K")"
poke "$RFC" current 7 --check
expect_eq "V7 a check of a lifted act spends no lift: the act's own call does" "ev=hand|what=lift, then ev=hand|what=lift ev=lifted" \
  "$(lf_events "$LF_K"), then $(poke "$RFC" current 7; lf_events "$LF_K")"

fc_plan "$FC_GOOD"; lf_bad evidence 5; fc_release; lf_yes; lf_bad structure 6; fc_release
expect_eq "V10 a yes to one failing review passes no other, and stays unspent" "1|yes|ev=hand|what=lift" \
  "$RC|$(fc_has "$OUT" 'structure (')|$(lf_events "$LF_K")"

fc_plan "$FC_GOOD" 's/|question=evidence|.*result=pass/&|lift=k/'; poke "$RFC" pr-facts
expect_contains "V11 the pull request says a review stands on a lift" "- evidence: pass by w-read, record/wave-x/evidence.md, past a refusal the person lifted" "$OUT"

section "§GATE: a command's refusal is lifted once; what Claude Code's prompt guards still goes to it"
# fails-when: the fold reads no lift (G1, G2), or a lift lets a merge or an unread command run unasked (G3, G4).
fc_plan "$FC_GOOD" "" fc_owed_now
lf_once "G1 the lead's commit past a step" 0 "lifted once," lf_gate 'git commit --allow-empty -m x'
lf_once "G2 an unknown verb" 0 "lifted once," lf_gate "bash $POKER nosuch"
lf_once "G3 a merge" 0 '"permissionDecision": "ask"' lf_gate 'gh pr merge 1'
lf_once "G4 a command not read whole" 0 '"permissionDecision": "ask"' lf_gate 'git push $X'

section "§WRITE: a yes opens one broken rule of a write, not the next"
# fails-when: `write_gate_refuse` reads no lift, spends none, or ends the check.
lf_write() { lf_hook canonical-sdlc-governing-skill.sh Write "$(jq -n --arg p "$PFC" --arg c "$(sed "$1" "$PFC")" '{file_path:$p, content:$c}')"; }
lf_once "W1 a plan with no flags" 0 "lifted once," lf_write 's/: wave$/: task/'
for w in " the-first-section-is-not-Goal" "s/build$/z/;s/double$/z/ that-rigor-is-not-single-or-double"; do
  lf_write "${w% *}"; lf_yes; lf_write "${w% *}"; k="$(lf_key "$OUT")"
  expect_eq "W2 a second" "2|write.${w#* }" "$RC|${k%.*}"
done

section "§STANDS: a lift opens its own act alone: at its head, in its repository, run and session, while the log holds it"
# fails-when: lib/acts.sh `lift_stands` takes the file for the lift (ST-3), the log's lack of an answer for a yes (ST-1, ST-1b, ST-4),
# another head's, act's, session's, run's or repository's lift for this one (ST-2, ST-5 to ST-7), or a torn file for a whole one (ST-8).
fc_plan "$FC_GOOD" "" fc_owed_now
st_act() { lf_gate 'git commit --allow-empty -m x'; printf '%s' "$RC"; }
st_act >/dev/null; lf_yes
ST_F="$RFC/.bionic/tmp/lift-$SID.$LF_K.state"; cp "$ST_F" "$TMPROOT/st.f"; cp "$FC_LOG" "$TMPROOT/st.log"
st_back() { chmod 644 "$ST_F" "$FC_LOG" 2>/dev/null; rm -rf "$ST_F"; cp "$TMPROOT/st.f" "$ST_F"; cp "$TMPROOT/st.log" "$FC_LOG"; fc_reset; }
# st_lib <session> <plan> [<act>] -> yes when the lift of that commit stands there
ST_T="$RFC/.bionic/tmp/lift-$SID.$LF_K.said.state"; ST_A="$(cut -d$'\035' -f1 "$ST_T" | head -1)"; ST_W="$(sed $'1s/.*\035//' "$ST_T")"; ST_Y="${LF_K#commit.}"; ST_Y="${ST_Y%.*}"
st_lib() { ( cd "$RFC" && BIONIC_SID="$1" bash -c '. "$1/loader.sh"; . "$1/acts.sh"; lift_stands "$2" "$3" "$4" commit "$5" && echo yes' _ "$FC_LIB" "$2" "${3:-$ST_A}" "$ST_W" "${ST_Y//-/ }" ) 2>/dev/null; }
expect_eq "ST-0 the lift stands where it was given" yes "$(st_lib "$SID" "$PFC")"
rm -f "$FC_LOG"; ST="$(st_act)"; lf_write ""; ST="$ST$RC"; lf_gate "bash $POKER nosuch"; ST="$ST$RC"; fc_release; [ "$RC" = 0 ] || ST="$ST:release refused"
expect_eq "ST-1 a run with a plan and no log: a commit, a write, a command and a verb are each refused, the lift's file standing" "222:release refused" "$ST"; st_back
( cd "$RFC" && git commit -q --allow-empty -m later ); ST="$(st_act)"; git -C "$RFC" rev-parse HEAD > "$ST_F"
expect_eq "ST-2 at another head it is refused, and with that head written in the file too" 22 "$ST$(st_act)"; st_back
/usr/bin/grep -v '|what=lift|' "$TMPROOT/st.log" > "$FC_LOG"; expect_eq "ST-3 the file with no event of this run's log is no lift" 2 "$(st_act)"; st_back
chmod 000 "$FC_LOG"; expect_eq "ST-4 a log that cannot be read is no lift" 2 "$(st_act)"; st_back
expect_eq "ST-5 it opens no other act the same rule refuses" "" "$(st_lib "$SID" "$PFC" "$ST_A y")"
cp "$ST_F" "$RFC/.bionic/tmp/lift-other.$LF_K.state"
expect_eq "ST-6 in another session it is no lift, even beside a file of that session's name" "" "$(st_lib other "$PFC")"
ST_P="${PFC%/*}/wave-z.plan.md"; cp "$PFC" "$ST_P"; ST_L="$(run_log "$ST_P")"; rm -f "$ST_L"
expect_eq "ST-1b …and a run that never had a log holds no lift" "" "$(st_lib "$SID" "$ST_P")"
/usr/bin/grep -v '|what=lift|' "$TMPROOT/st.log" > "$ST_L"
expect_eq "ST-7 in another run of the repository it is no lift" "" "$(st_lib "$SID" "$ST_P")"
git clone -q "$RFC" "$TMPROOT/st-r"; git -C "$TMPROOT/st-r" branch -q -f "$(git -C "$RFC" branch --show-current)" "$(cat "$ST_F")" 2>/dev/null
mkdir -p "$TMPROOT/st-r/.bionic/docs/plans" "$TMPROOT/st-r/.bionic/tmp"; cp "$PFC" "$TMPROOT/st-r/.bionic/docs/plans/"; cp "$ST_F" "$TMPROOT/st-r/.bionic/tmp/"
ST_P="$TMPROOT/st-r/.bionic/docs/plans/${PFC##*/}"; ST_L="$(run_log "$ST_P")"; mkdir -p "${ST_L%/*}"; /usr/bin/grep -v '|what=lift|' "$TMPROOT/st.log" > "$ST_L"
expect_eq "ST-7 …nor in another repository, at the same head" "" "$(st_lib "$SID" "$ST_P")"
/usr/bin/grep '|what=lift|' "$TMPROOT/st.log" >> "$ST_L"
expect_eq "ST-7 …where the event itself would make it one, so the log is what holds it" yes "$(st_lib "$SID" "$ST_P")"
: > "$ST_F"; ST="$(st_act)"; st_back; chmod 000 "$ST_F"; ST="$ST$(st_act)"; st_back; rm -f "$ST_F"; ST="$ST$(st_act)"
expect_eq "ST-8 a file empty, unreadable or gone is no lift" 222 "$ST"; st_back
expect_eq "ST-9 …and after all of these the lift is unspent: the act goes through, once" "02|ev=hand|what=lift ev=lifted" "$(st_act)$(st_act)|$(lf_events "$LF_K")"
lf_low() { : $((LF_N++)); OUT="$(BIONIC_PROBE_DISK_FREE_KB=$LF_N BIONIC_PROBE_TREE_KB=999 fc_in "$FC_LIB/../spawn-worktree.sh" create HEAD d .. 2>&1)"; RC=$?; }
lf_once "ST-10 a full disk, read afresh" 2 parent-traversal lf_low
expect_eq "ST-11 a run's age" 672233992-3 "$(fc_lib '. "$1/acts.sh"; _lift_sum "$(printf "\035x (for 3m 2s)")"')"

section "§LAND: a landing past judgment is lifted once"
# fails-when: `_wt_refuse` reads no lift, or the landing's caller stops at the refusal a lift opened.
. "$(dirname "$0")/landing-line.prelude.sh"
ll_carrier_env
LF_R="$(ll_rworld)"; LF_LOG="$(ll_log "$LF_R")"
printf 'run/v1|ev=step|n=%s|at=2026-10-20T00:0%s:00Z\n' 5 1 6 2 7 3 8 4 >> "$LF_LOG"; seal_fixture "$(ll_plan "$LF_R")" "$LF_LOG"
ll_verb "$LF_R" T1; LF_K="$(lf_key "$LL_OUT")"
expect_eq "L1 a landing at step 8 is refused past-judgment (exit 2), its last line naming the lift" "2|yes|worktree.past-judgment" \
  "$LL_RC|$(fc_has "$LL_OUT" 'REFUSED reason=past-judgment')|${LF_K%.*}"
( cd "$LF_R" && bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$BIONIC_HOOKS_DIR/session-poker.sh" lift "$LF_K" ) >/dev/null 2>&1
ll_verb "$LF_R" T1
expect_eq "L1 …lifted, the row lands, one lift with one use in the log" "0|yes|ev=hand|what=lift ev=lifted" "$LL_RC|$(fc_has "$LL_OUT" 'LANDED T1 ')|$(lf_events "$LF_K" "$LF_LOG")"
ll_verb "$LF_R" T2
expect_eq "L2 …and the next landing, at the head it moved to, is refused" "2|worktree.past-judgment" "$LL_RC|$(k="$(lf_key "$LL_OUT")"; echo "${k%.*}")"

finish
