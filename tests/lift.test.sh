#!/bin/bash
# tests/lift.test.sh — the person's word opens one refused act, once, at the head it was refused at (lib/acts.sh, A LIFT).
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
lf_key() { printf '%s\n' "$1" | sed -n "s/.* lift \([^ ]*\) --why '<their words>'.*/\1/p" | tail -1; }  # <output> -> the key its lift line names
lf_events() { /usr/bin/grep "|act=$1|" "${2:-$FC_LOG}" | /usr/bin/grep -oE 'ev=hand[|]what=lift|ev=lifted' | paste -sd' ' -; }  # <key> [<log>]
lf_lift() { poke "$RFC" lift "$1" --why "let it go"; }
# lf_once <what> <exit once opened> <what it prints then> <act>... -> the act refused with its lift line, lifted, through once
# and refused again; LF_K the key
lf_once() {
  local w="$1" want="$2" says="$3" first second; shift 3
  "$@"; first="$RC"; LF_K="$(lf_key "$OUT")"
  expect_nonempty "$w: refused (exit $first), and the refusal ends with its lift line" "$LF_K"
  expect_eq "$w: …and no lift stands before the person's word" "" "$(lf_events "$LF_K")"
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

section "§VERB: a verb's refusal is lifted once, on the lead's typed word, at one head"
# fails-when: `die` reads no lift or prints no line (V1, V2); a lift opens a second act or another head (V1, V3); a
# refusal no word can supply prints one (V4); an agent's lift is taken (V5); or the facts leave the lift out (V6).
lf_unproven
lf_once "V1 release of a version not proven" 4 "no remote named origin" fc_release
LF_V1="$LF_K"
printf 'a run by hand\n' > "$FC_REC/hand.log"
lf_proof() { poke "$RFC" proof-add regression record/wave-x/hand.log; }
lf_once "V2 proof-add of a log no run recorded" 0 "kind=regression head=$FC_R evidence=record/wave-x/hand.log" lf_proof
fc_release
expect_contains "V2 …and the proof stands: the release it was missing goes on" "no remote named origin" "$OUT"
fc_page
expect_contains "V6 the release's facts count the lifts" "lift · 2" "$FC_OUT"
expect_contains "V6 …and list each with its key and the person's words" "$LF_V1 · let it go" "$(cat "$FC_REC/hand-acts.md")"
lf_unproven; fc_release; LF_K="$(lf_key "$OUT")"; lf_lift "$LF_K"
( cd "$RFC" && git commit -q --allow-empty -m 'a later head' ); fc_release
expect_eq "V3 a lift at one head opens nothing at the next: refused, under that head's key" "1|$(git -C "$RFC" rev-parse --short=8 HEAD)" "$RC|$(lf_key "$OUT" | sed 's/.*@//')"
fc_reset
poke "$RFC" release
expect_eq "V4 a malformed call is refused with no lift line, its usage printed" "2||yes" "$RC|$(lf_key "$OUT")|$(fc_has "$OUT" 'release takes the version')"
OUT="$( cd "$RFC" && CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER" lift V5@1 --why 'my own word' 2>&1 )"; RC=$?
expect_eq "V5 a lift the lead did not type is refused, writes nothing and names no lift" "1||" "$RC|$(lf_events V5@1)|$(lf_key "$OUT")"
expect_contains "V5 …saying whose word it is" "only a command the lead typed records the person's word" "$OUT"

section "§GATE: a command's refusal is lifted once; what Claude Code's prompt guards still goes to it"
# fails-when: the fold reads no lift (G1, G2), or a lift lets a merge or an unread command run unasked (G3, G4).
fc_plan "$FC_GOOD" "" fc_owed_now
lf_once "G1 the lead's commit past a step" 0 "lifted once, on the person's word" lf_gate 'git commit --allow-empty -m x'
lf_once "G2 an unknown verb" 0 "lifted once, on the person's word" lf_gate "bash $POKER nosuch"
lf_once "G3 a merge" 0 '"permissionDecision": "ask"' lf_gate 'gh pr merge 1'
lf_once "G4 a command not read whole" 0 '"permissionDecision": "ask"' lf_gate 'git push $X'

section "§WRITE: a write the gate refuses is lifted once"
# fails-when: `write_gate_refuse` reads no lift, or spends none.
lf_write() { lf_hook canonical-sdlc-governing-skill.sh Write "$(jq -n --arg p "$RFC/.bionic/docs/plans/wave-y.plan.md" '{file_path:$p, content:"---\ngoverning-skill: canonical-sdlc\ncanonical_sdlc_version: 3\n---\n# plan\n"}')"; }
lf_once "W1 a plan at a version no longer read" 0 "lifted once, on the person's word" lf_write

section "§LAND: a landing past judgment is lifted once"
# fails-when: `_wt_refuse` reads no lift, or the landing's caller stops at the refusal a lift opened.
. "$(dirname "$0")/landing-line.prelude.sh"
ll_carrier_env
LF_R="$(ll_rworld)"; LF_LOG="$(ll_log "$LF_R")"
printf 'run/v1|ev=step|n=%s|at=2026-10-20T00:0%s:00Z\n' 5 1 6 2 7 3 8 4 >> "$LF_LOG"; seal_fixture "$(ll_plan "$LF_R")" "$LF_LOG"
ll_verb "$LF_R" T1; LF_K="$(lf_key "$LL_OUT")"
expect_eq "L1 a landing at step 8 is refused past-judgment (exit 2), its last line naming the lift" "2|yes|past-judgment@$(git -C "$LF_R" rev-parse --short=8 wave/x)" \
  "$LL_RC|$(fc_has "$LL_OUT" 'REFUSED reason=past-judgment')|$LF_K"
( cd "$LF_R" && bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$BIONIC_HOOKS_DIR/session-poker.sh" lift "$LF_K" --why "let it go" ) >/dev/null 2>&1
ll_verb "$LF_R" T1
expect_eq "L1 …lifted, the row lands, one lift with one use in the log" "0|yes|ev=hand|what=lift ev=lifted" "$LL_RC|$(fc_has "$LL_OUT" 'LANDED T1 ')|$(lf_events "$LF_K" "$LF_LOG")"
ll_verb "$LF_R" T2
expect_eq "L2 …and the next landing, at the head it moved to, is refused under that head's key" "2|past-judgment@$(git -C "$LF_R" rev-parse --short=8 wave/x)" "$LL_RC|$(lf_key "$LL_OUT")"

finish
