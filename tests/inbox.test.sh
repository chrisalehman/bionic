#!/bin/bash
# tests/inbox.test.sh — a ruling reaches the writer it is for.
# `session-poker.sh rule <writer> '<text>' <facts>` records an `ev=ruling` line; hooks/ruling-push.sh pushes it once as
# `additionalContext` headed `bionic ruling`. The writer's commit and `ready` refuse while it is unread, print it and
# mark it shown; `ruling-ack <id>` also marks it shown.
# SECTIONS. §PUSH: the push carries the ruling once, on one call, whichever of several
# concurrent calls completes first; the orchestrator's own calls carry nothing and consume nothing.
# §STATE: `rulings` reads unread, pushed=, shown= off the roster. §SCOPE: another
# writer's call carries nothing; a closed or unknown row is refused at once with the reason.
# §GUARD: the commit and `ready`, refused with the ruling unread and passing once shown.
# §SHAPE: a call missing a fact is refused naming it, nothing written; stamps and adoptions need none.
# §DOOR: a call asks the second opinion once and records its answer before the call; a grant asks nothing.
# §OBJECTED: an objected call is not written; kept over the objection, it is written without asking again.
# Hermetic: one world (tests/lib/world.sh), its own roster, clock and gate store; no real ~/.claude is touched. Every
# empty readback sits beside a positive on the same extractor, and (g0) proves the world admits a commit at all.
# Usage: bash tests/inbox.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"


command -v jq >/dev/null 2>&1 || { echo "inbox: jq absent — suite cannot run"; exit 1; }

POKER="$BIONIC_HOOKS_DIR/session-poker.sh"
PUSH="$BIONIC_HOOKS_DIR/ruling-push.sh"
WALLS="$BIONIC_HOOKS_DIR/bash-walls.sh"
HOOKS_JSON="$BIONIC_HOOKS_DIR/hooks.json"
SPAWN="$BIONIC_SCRIPTS_DIR/payload/scripts/spawn-worktree.sh"

export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0

. "$(dirname "$0")/lib/world.sh"
. "$(dirname "$0")/lib/carry.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/roster.sh"
. "$(dirname "$0")/lib/roster-row.sh"

export BIONIC_PLUGINS_DIR="$WORLD_ROOT/no-plugins"
mkdir -p "$BIONIC_PLUGINS_DIR"
export CLAUDE_CONFIG_DIR="$WORLD_ROOT/home"
mkdir -p "$CLAUDE_CONFIG_DIR/bionic"; printf '80\n' > "$CLAUDE_CONFIG_DIR/bionic/share"
export CLAUDE_CODE_SESSION_ID="$WORLD_SID" BIONIC_GATE_POLL=0.1 BIONIC_LINE_POLL=0.2
world_machine 8 8192 40 0.5
world_clock 1000
world_cost a.test.sh 5 0.5 5; world_cost b.test.sh 5 0.5 5

IN_SID="$WORLD_SID"
iso_now() { date -u +%Y-%m-%dT%H:%M:%SZ; }

# A world whose plan the commit gate admits, with wx-T3's row closed (acked in the sweeper ledger after its launch).
in_world() {  # -> the world root
  local r p
  r="$(world_repo)" || return 1
  [ -n "$r" ] && [ "$(git -C "$r" rev-parse --show-toplevel 2>/dev/null)" = "$r" ] || return 1
  p="$r/.bionic/docs/plans/epic-x/wave-x.plan.md"
  awk -v b="$(git -C "$r" rev-parse main)" '{ print } /^working-branch: / { print "base-sha: " b }' "$p" > "$p.n" && mv "$p.n" "$p" || return 1
  seal_fixture "$p"
  for t in T1 T2; do
    printf '%s|row=%s\n' \
      "$(roster_row_fixture status=intended session="$WORLD_SID" name="wx-$t" agent_id="b00$t" plan="$p")" "$t" \
      >> "$r/.bionic/tmp/roster-$WORLD_SID.state"
  done
  roster_row_fixture status=identified session="$WORLD_SID" name=wx-T3 agent_id=a00T3 plan="$p" \
    >> "$r/.bionic/tmp/roster-$WORLD_SID.state"
  printf 'sweeper-ledger/v1|event=ack|name=wx-T3|at=%s\n' "$(iso_now)" \
    >> "$r/.bionic/tmp/sweeper-$WORLD_SID.state"
  printf '%s' "$r"
}
in_roster() { printf '%s/.bionic/tmp/roster-%s.state' "$1" "$WORLD_SID"; }

in_poker() {  # <root> <verb> [args...]
  local r="$1"; shift
  IN_OUT="$( cd "$r" && CLAUDE_CODE_SESSION_ID="$IN_SID" bash "$POKER" "$@" 2>&1 )"; IN_RC=$?
}
# A ruling with every fact; §SHAPE drives the facts one at a time.
in_rule() { in_poker "$1" rule "${@:2}" --cause 'a writer asked' --belongs 'its row' --adds 5; }
# A claude that answers: it prints the reply file and adds a line to the count file per ask.
OP_DIR="$WORLD_ROOT/opinion"
mkdir -p "$OP_DIR" && printf '#!/bin/sh\necho ask >> "${0%%/*}/count"; cat "${0%%/*}/reply"\n' > "$OP_DIR/claude" && chmod +x "$OP_DIR/claude"
op_reply() { printf '{"result": "%s"}\n' "$1" > "$OP_DIR/reply"; : > "$OP_DIR/count"; }  # <the reply's JSON, quotes escaped>
op_count() { /usr/bin/grep -c . "$OP_DIR/count"; }
in_ask() { PATH="$OP_DIR:$PATH" in_poker "$@"; }
in_rid() { printf '%s\n' "$1" | sed -n 's/^poker: ruling \([^ ]*\) recorded for .*/\1/p' | head -1; }
in_state() {  # <root> <writer> <id>
  ( cd "$1" && CLAUDE_CODE_SESSION_ID="$IN_SID" bash "$POKER" rulings "$2" 2>&1 ) | /usr/bin/grep -F "ruling $3 " | head -1
}

in_payload() {  # <root> <agent_id|-> <tool_use_id>
  jq -nc --arg s "$IN_SID" --arg c "$1" --arg a "$2" --arg u "$3" \
    '{session_id:$s, cwd:$c, hook_event_name:"PostToolUse", tool_name:"Read",
      tool_input:{file_path:"/dev/null"}, tool_response:{}, tool_use_id:$u}
     + (if $a == "-" then {} else {agent_id:$a, agent_type:"bionic:implementor"} end)'
}
in_push() {  # <root> <agent_id|-> <tool_use_id> -> IN_OUT (stdout), IN_RC
  local p
  p="$(in_payload "$1" "$2" "$3")"
  IN_OUT="$( env CLAUDE_PROJECT_DIR="$1" CLAUDE_CODE_SESSION_ID="$IN_SID" bash "$PUSH" 2>/dev/null <<< "$p" )"; IN_RC=$?
}
in_ctx() { printf '%s' "$1" | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null; }

in_walls() {  # <root> <agent_id> <command>
  local p
  p="$(jq -nc --arg s "$IN_SID" --arg c "$1" --arg a "$2" --arg k "$3" \
    '{session_id:$s, cwd:$c, hook_event_name:"PreToolUse", tool_name:"Bash",
      tool_input:{command:$k}, tool_use_id:"toolu_inbox_walls", agent_id:$a, agent_type:"bionic:implementor"}')"
  IN_OUT="$( printf '%s' "$p" | env CLAUDE_PROJECT_DIR="" bash "$WALLS" 2>&1 )"; IN_RC=$?
}

in_log() { run_log "$1/.bionic/docs/plans/epic-x/wave-x.plan.md"; }   # <root> -> the world's run log
in_ready() {  # <root> <row> -> IN_OUT (both streams), IN_RC: ready from the row's tree, and the line's carry of it
  IN_OUT="$( cd "$1/.worktrees/$2" && CLAUDE_CODE_SESSION_ID="$IN_SID" carry_call "$(carry_log "$(run_address "$1/.bionic/docs/plans/epic-x/wave-x.plan.md")")" 1200 bash "$SPAWN" ready )"; IN_RC=$?
}

W="$(in_world)"
[ -n "$W" ] && [ -d "$W/.worktrees/T1" ] || { echo "inbox: the world could not be built — suite refuses to run"; exit 1; }
ROSTER="$(in_roster "$W")"

section "§PUSH: a ruling rides the writer's next tool result, exactly once (AC-1.1)"

expect_contains "(p0) hooks.json registers ruling-push.sh on PostToolUse for every tool (matcher *)" \
  "ruling-push.sh" \
  "$(jq -r '.hooks.PostToolUse[]? | select(.matcher == "*") | .hooks[]?.command' "$HOOKS_JSON" 2>/dev/null)"

in_rule "$W" wx-T1 'use tabs, not commas, in the ledger'
expect_eq "(p1) rule records a ruling for a live writer (exit 0)" "0" "$IN_RC"
P_ID="$(in_rid "$IN_OUT")"
expect_nonempty "(p1) …and prints its id" "$P_ID"

in_push "$W" - toolu_main_1
expect_eq "(p2) the orchestrator's own call: the hook exits 0" "0" "$IN_RC"
P_MAIN="$(in_ctx "$IN_OUT")"
in_push "$W" b00T1 toolu_p_1
P_CTX1="$(in_ctx "$IN_OUT")"
expect_eq "(p3) the writer's call: the hook exits 0" "0" "$IN_RC"
expect_contains "(p3) …with the acknowledgement call" "hooks/session-poker.sh ruling-ack $P_ID" "$P_CTX1"
expect_eq "(p3) …on the PostToolUse channel" "PostToolUse" \
  "$(printf '%s' "$IN_OUT" | jq -r '.hookSpecificOutput.hookEventName // empty' 2>/dev/null)"
expect_eq "(p2) the orchestrator's call before it carried nothing and consumed nothing" "" "$P_MAIN"
in_push "$W" b00T1 toolu_p_2
P_CTX2="$(in_ctx "$IN_OUT")"
expect_eq "(p4) the writer's next call exits 0" "0" "$IN_RC"
expect_eq "(p4) …and carries none: the ruling was shown once" "" "$P_CTX2"
expect_eq "(p4) across both calls the ruling appears exactly once" "1" \
  "$(printf '%s\n%s\n' "$P_CTX1" "$P_CTX2" | /usr/bin/grep -c "bionic ruling $P_ID ")"

in_rule "$W" wx-T1 'stop after the parser lands'
P_ID2="$(in_rid "$IN_OUT")"
expect_nonempty "(p5) a second ruling is recorded" "$P_ID2"
for i in 1 2 3 4 5 6; do
  ( in_payload "$W" b00T1 "toolu_par_$i" | env CLAUDE_PROJECT_DIR="$W" bash "$PUSH" > "$WORLD_ROOT/par.$i" 2>/dev/null ) &
done
wait
P_PAR="$(cat "$WORLD_ROOT"/par.* 2>/dev/null | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null)"
expect_contains "(p5) six concurrent calls: the ruling rides one of them" "bionic ruling $P_ID2 " "$P_PAR"

section "§STATE: the roster records delivery; the orchestrator reads it without asking (AC-1.2)"

in_rule "$W" wx-T2 'rebase onto the wave head first'
S_ID="$(in_rid "$IN_OUT")"
expect_nonempty "(s0) a ruling for wx-T2 is recorded" "$S_ID"
S_LINE0="$(in_state "$W" wx-T2 "$S_ID")"
expect_contains "(s1) before any push, rulings reads it unread" "unread" "$S_LINE0"
expect_absent "(s1) …and not shown" "shown=" "$S_LINE0"
in_push "$W" b00T2 toolu_s_1
expect_contains "(s2) pushed: the push carried it" "bionic ruling $S_ID " "$(in_ctx "$IN_OUT")"
S_LINE1="$(in_state "$W" wx-T2 "$S_ID")"
expect_regex "(s2) …rulings reads pushed=<epoch>" "pushed=[0-9]+" "$S_LINE1"
expect_contains "(s2) …and still unread: a push is seen, not acknowledged" "unread" "$S_LINE1"
( cd "$W/.worktrees/T2" && bash "$POKER" ruling-ack "$S_ID" ) >/dev/null 2>&1
S_ACK_RC=$?
expect_eq "(s3) the writer acknowledges from its own tree (exit 0)" "0" "$S_ACK_RC"
S_LINE2="$(in_state "$W" wx-T2 "$S_ID")"
expect_regex "(s3) …rulings reads shown=<epoch>" "shown=[0-9]+" "$S_LINE2"
expect_absent "(s3) …and no longer unread" "unread" "$S_LINE2"
REC="$(in_log "$W")"
expect_eq "(s4) the ruling, its push and its showing are events of the run, named by row" "3" \
  "$(/usr/bin/grep -c "^run/v1|ev=ruling|id=${S_ID}|row=T2|writer=wx-T2|" "$REC")"
expect_false "(s4) …and no roster carries it" /usr/bin/grep -q "id=${S_ID}|" "$ROSTER"
in_poker "$W" ruling-ack r-no-such-ruling
expect_eq "(s5) ruling-ack of an id no ruling carries is refused (exit 2)" "2" "$IN_RC"

section "§SCOPE: only the named writer sees it; a closed row is refused at once (AC-1.3)"

in_rule "$W" wx-T1 'only wx-T1 reads this'
C_ID="$(in_rid "$IN_OUT")"
expect_nonempty "(c0) a ruling for wx-T1 is recorded" "$C_ID"
in_push "$W" b00T2 toolu_c_b
C_B="$(in_ctx "$IN_OUT")"
in_push "$W" a-nested-delegate toolu_c_z
C_Z="$(in_ctx "$IN_OUT")"
in_push "$W" b00T1 toolu_c_a
C_A="$(in_ctx "$IN_OUT")"
expect_contains "(c1) wx-T1's call carries it" "bionic ruling $C_ID " "$C_A"
expect_absent "(c1) …the second live writer's call did not" "bionic ruling $C_ID " "$C_B"
expect_absent "(c1) …nor an unrostered agent's (a writer's own delegate)" "bionic ruling $C_ID " "$C_Z"

in_rule "$W" wx-T3 'too late for this one'
expect_eq "(c2) a ruling for a closed row is refused (exit 2)" "2" "$IN_RC"
expect_contains "(c2) …naming the row" "wx-T3" "$IN_OUT"
expect_contains "(c2) …and why" "closed" "$IN_OUT"
expect_true "(c2) the run holds ruling events for the live writer" /usr/bin/grep -q "^run/v1|ev=ruling|.*|writer=wx-T1|" "$REC"
expect_false "(c2) …and none for the closed row" /usr/bin/grep -q "^run/v1|ev=ruling|.*|writer=wx-T3|" "$REC"
in_rule "$W" wx-T9 'nobody'
expect_eq "(c3) a ruling for a name no row carries is refused (exit 2)" "2" "$IN_RC"
expect_contains "(c3) …naming it" "wx-T9" "$IN_OUT"
in_rule "$W" wx-T1 '   '
expect_eq "(c4) a call with no text is refused (exit 2)" "2" "$IN_RC"
expect_contains "(c4) …as no decision" "bionic: call refused — no decision" "$IN_OUT"

section "§ACK: a ruling acknowledged before its push is never pushed; the flag follows (T31)"

FLAG="$W/.bionic/tmp/ruling-pending-$WORLD_SID.state"
in_rule "$W" wx-T1 'acknowledged before any push'
K_ID1="$(in_rid "$IN_OUT")"
in_rule "$W" wx-T2 'acknowledged too'
K_ID2="$(in_rid "$IN_OUT")"
expect_nonempty "(k0) two rulings are recorded, one per writer" "$K_ID1$K_ID2"
expect_true "(k1) the pending flag is up once they are recorded" test -e "$FLAG"
( cd "$W/.worktrees/T1" && bash "$POKER" ruling-ack "$K_ID1" ) >/dev/null 2>&1
expect_true "(k2) wx-T1's acknowledged; wx-T2's is not: the flag stays up" test -e "$FLAG"
( cd "$W/.worktrees/T2" && bash "$POKER" ruling-ack "$K_ID2" ) >/dev/null 2>&1
expect_false "(k3) both acknowledged, none unread for any writer: the flag is down" test -e "$FLAG"
in_push "$W" b00T1 toolu_k_1
K_CTX="$(in_ctx "$IN_OUT")"
expect_eq "(k4) wx-T1's next call exits 0" "0" "$IN_RC"
expect_absent "(k4) …and carries no acknowledged ruling" "bionic ruling $K_ID1 " "$K_CTX"
expect_absent "(k4) …the push claimed nothing for it" "pushed=" "$(in_state "$W" wx-T1 "$K_ID1")"
expect_false "(k4) …and the flag is still down" test -e "$FLAG"
in_rule "$W" wx-T1 'a fresh one rides the next call'
K_ID3="$(in_rid "$IN_OUT")"
in_push "$W" b00T1 toolu_k_2
expect_contains "(k5) control: a fresh ruling, the same call shape, is carried" "bionic ruling $K_ID3 " "$(in_ctx "$IN_OUT")"
expect_false "(k5) …and once it is pushed the flag is down" test -e "$FLAG"
( cd "$W/.worktrees/T1" && bash "$POKER" ruling-ack "$K_ID3" ) >/dev/null 2>&1

section "§OPEN-GUARD: no ready while a place the writer left open has neither a fix nor a ruling (AC-2.2)"
# fails-when: ready queues the row with a place of its record's `## Open` unanswered, a ruled mark naming an id the run's
# log lacks reads answered, or the refusal names none of the places. §GUARD's (g8) lands T1 over the answered record.
OG_REC="$W/.bionic/docs/record/wave-x/T1.md"
og_unread() { in_poker "$W" rulings wx-T1; printf '%s\n' "$IN_OUT" | sed -n 's/.*ruling \([^ ]*\) wx-T1 recorded=[0-9]* \(pushed=[0-9]* \)\{0,1\}unread —.*/\1/p'; }
OG_UNREAD="$(og_unread)"
expect_nonempty "(og0) §PUSH left a ruling for wx-T1 pushed and unread, which ready would refuse first" "$OG_UNREAD"
for OG_ID in $OG_UNREAD; do ( cd "$W/.worktrees/T1" && bash "$POKER" ruling-ack "$OG_ID" ) >/dev/null 2>&1; done
expect_eq "(og0) …each acknowledged, none stands unread, read by the same extractor" "" "$(og_unread)"
printf '# T1\n\n## Assumptions\n\n- A-T1.1 — kept.\n\n## Open\n\n- lib/a.sh:12 the empty list is not handled\n- lib/b.sh:3 the second caller is\n  not checked\n- fixed: lib/c.sh:9 the tab split\n\n## Reuse\n\n- lib/d.sh:4 a reuse line, no place\n' > "$OG_REC"
in_ready "$W" T1
OG_OUT1="$IN_OUT"
expect_eq "(og1) wx-T1's ready with two places open is refused (exit 2)" "2" "$IN_RC"
expect_contains "(og1) …saying why" "REFUSED reason=open-place row=T1" "$OG_OUT1"
expect_contains "(og1) …naming the first place" "lib/a.sh:12 the empty list is not handled" "$OG_OUT1"
expect_contains "(og1) …and the second, its carried line joined" "lib/b.sh:3 the second caller is not checked" "$OG_OUT1"
expect_absent "(og1) …and not the place marked fixed" "lib/c.sh:9" "$OG_OUT1"
expect_absent "(og1) …nor an item of another heading" "lib/d.sh:4" "$OG_OUT1"
expect_eq "(og1) …and nothing entered the line: the log holds no ready of T1" "0" "$(/usr/bin/grep -c '^run/v1|ev=ready|row=T1|' "$REC")"
sed -i.bak -e 's/^- lib\/a\.sh:12 /- ruled r-no-such-ruling: lib\/a.sh:12 /' -e 's/^- lib\/b\.sh:3 /- fixed: lib\/b.sh:3 /' "$OG_REC"
in_ready "$W" T1
OG_OUT2="$IN_OUT"
expect_eq "(og2) a place marked ruled by an id the run's log lacks still refuses (exit 2)" "2" "$IN_RC"
expect_contains "(og2) …naming that place and the id it lacks" \
  "ruled r-no-such-ruling: lib/a.sh:12 the empty list is not handled — no ruling r-no-such-ruling is in the run's log" "$OG_OUT2"
expect_absent "(og2) …and not the place since marked fixed" "lib/b.sh:3" "$OG_OUT2"
in_rule "$W" wx-T1 'the empty list is the caller'"'"'s to handle'
OG_ID="$(in_rid "$IN_OUT")"
expect_nonempty "(og3) a ruling for wx-T1 answers the place" "$OG_ID"
( cd "$W/.worktrees/T1" && bash "$POKER" ruling-ack "$OG_ID" ) >/dev/null 2>&1
og_open() { bash -c '. "$1" && line_open_places "$2" T1' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/line.sh" "$W/.bionic/docs/plans/epic-x/wave-x.plan.md" 2>&1; }
expect_contains "(og3) the reader the refusal reads lists the place while its mark names the missing id" \
  "ruled r-no-such-ruling: lib/a.sh:12" "$(og_open)"
sed -i.bak "s/^- ruled r-no-such-ruling: /- ruled $OG_ID: /" "$OG_REC"
expect_eq "(og3) …and once marked with the ruling's id, lists none" "" "$(og_open)"

section "§GUARD: no commit and no ready against an unread ruling (AC-1.4)"

in_walls "$W" b00T2 'git commit -m "T2: work"'
expect_eq "(g0) control: wx-T2, nothing unread, commits (exit 0)" "0" "$IN_RC"
[ "$IN_RC" = 0 ] || printf '      the walls said: %s\n' "$IN_OUT" | head -6

in_rule "$W" wx-T1 'rename the flag before you commit'
G_ID="$(in_rid "$IN_OUT")"
expect_nonempty "(g1) a ruling for wx-T1 is recorded" "$G_ID"
in_push "$W" b00T1 toolu_g_1
expect_contains "(g1) …and pushed (seen, not acknowledged)" "bionic ruling $G_ID " "$(in_ctx "$IN_OUT")"
in_walls "$W" b00T1 'ls -la'
expect_eq "(g2) a call that is no commit is not held (exit 0)" "0" "$IN_RC"
in_walls "$W" b00T1 'git add -A && git commit -m "T1: work"'
G_OUT1="$IN_OUT"
expect_eq "(g3) wx-T1's commit with the ruling unread is refused (exit 2)" "2" "$IN_RC"
expect_contains "(g3) …and the acknowledgement call" "ruling-ack $G_ID" "$G_OUT1"
expect_regex "(g4) the refusal marked it shown" "shown=[0-9]+" "$(in_state "$W" wx-T1 "$G_ID")"
in_walls "$W" b00T1 'git add -A && git commit -m "T1: work"'
expect_eq "(g5) the same commit once shown passes (exit 0)" "0" "$IN_RC"

in_rule "$W" wx-T1 'land only after the rename'
R_ID="$(in_rid "$IN_OUT")"
expect_nonempty "(g6) a ruling for wx-T1 is recorded" "$R_ID"
in_ready "$W" T1
G_OUT6="$IN_OUT"
expect_eq "(g6) wx-T1's ready with the ruling unread is refused (exit 2)" "2" "$IN_RC"
expect_contains "(g6) …saying why" "REFUSED reason=ruling-unread" "$IN_OUT"
expect_contains "(g6) …carrying the ruling" "land only after the rename" "$IN_OUT"
expect_eq "(g6) …and nothing entered the line: the log holds no ready of T1" "0" "$(/usr/bin/grep -c '^run/v1|ev=ready|row=T1|' "$REC")"
expect_regex "(g7) the refusal marked it shown" "shown=[0-9]+" "$(in_state "$W" wx-T1 "$R_ID")"
in_ready "$W" T1
expect_eq "(g8) the same ready once shown lands (exit 0)" "0" "$IN_RC"
expect_contains "(g8) …LANDED" "LANDED T1 " "$IN_OUT"
expect_contains "(og4) AC-2.2 …over a record whose open places are each fixed or ruled by a ruling the log holds" "- ruled $OG_ID: lib/a.sh:12" "$(cat "$OG_REC")"
expect_contains "(g8) …and its ready entered the line, read by the extractor (g6) reads" "1" "$(/usr/bin/grep -c '^run/v1|ev=ready|row=T1|' "$REC")"

section "§WORDS: the ruling walls' refusals, said by the library the wall calls"

# Each refusal's wording and its decision, folded as the wall folds them, in a shell holding only the fold and roster.
in_say() {  # <function> [args...]
  IN_OUT="$(bash -c 'L="$1"; shift; . "$L/fold.sh" && . "$L/roster.sh" || exit 9; A=("$@"); _w() { "${A[@]}"; }
    bionic_fold PreToolUse _w' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$@" 2>&1)"; IN_RC=$?
}
in_say ruling_unread_refusal wx-T1 "$(ruling_render r-w1 'rename the flag')"
expect_eq "(w1) a writer's commit with a ruling unread is refused (exit 2)" "2" "$IN_RC"
expect_contains "(w1) …saying so, and carrying the ruling to the writer" "an orchestrator ruling for you is unread" "$IN_OUT"
expect_contains "(w1) …and the ruling itself" "wx-T1, shown now:"$'\n'"bionic ruling r-w1 " "$IN_OUT"
in_say ruling_unread_refusal wx-T1 ""
expect_eq "(w2) with nothing unread it is admitted, silent" "0 " "$IN_RC $IN_OUT"
in_say ruling_ack_refusal r-w3 wx-T1 wx-T1 b00T1 1
expect_eq "(w3) a call holding one acknowledgement, from its writer, is admitted, silent" "0 " "$IN_RC $IN_OUT"
in_say ruling_ack_refusal r-w3 wx-T1 wx-T1 b00T1 2
expect_eq "(w4) a call holding two acknowledgements, from the writer, is refused (exit 2)" "2" "$IN_RC"
expect_contains "(w4) …saying it is one a call, and how many it ran" "one acknowledgement a call" "$IN_OUT"
expect_contains "(w4) …counting them" "this call runs 2 acknowledgements" "$IN_OUT"
in_say ruling_ack_refusal r-w3 wx-T1 "" "" 1
expect_eq "(w5) one from the main thread is refused (exit 2)" "2" "$IN_RC"
expect_contains "(w5) …naming the writer it needs" "ruling r-w3 is addressed to wx-T1, not to the main thread." "$IN_OUT"
in_say ruling_ack_refusal r-w3 wx-T1 wx-T2 b00T2 1
expect_contains "(w6) one from another writer is refused, naming both" "2 bionic: ruling-ack refused — this ruling is wx-T1's to ack" "$IN_RC $IN_OUT"
expect_contains "(w6) …the other by its roster name" "addressed to wx-T1, not to wx-T2." "$IN_OUT"
in_say ruling_ack_refusal r-w3 wx-T1 "" a-nested-delegate 1
expect_contains "(w7) one from an agent no row names is refused as that" "not to an agent no roster row names." "$IN_OUT"
in_say ruling_ack_refusal r-no-such-ruling "" "" "" 1
expect_eq "(w8) an id no ruling carries has no writer, and the verb refuses it, not the wall" "0 " "$IN_RC $IN_OUT"

section "§SHAPE: a new call states its cause and where the thing belongs, and carries no verdict (AC-8.2)"

# fails-when: a call missing a fact is written (sh2-sh7, sh11); --removes or --fences is still taken (sh8); a stamp
# or an adopted line is refused (sh9, sh10); a line past the door writes a ruling or a call's cause= (sh12). A call that
# names no task is written with no minutes, or with minutes that are no whole number (sh13-sh15, so7); a row whose size
# cell states none has its own call written (ta3).
in_bytes() { cksum < "$1"; }
in_ack() { ( cd "$1" && CLAUDE_CODE_SESSION_ID="$IN_SID" bash "$POKER" ruling-ack "$2" ) >/dev/null 2>&1; }
sh_door() {  # -> `<file> <function>[ cause]` per line of hooks/ and payload/scripts/ handing a line to _ruling_log
  find -L "$BIONIC_HOOKS_DIR" "$BIONIC_SCRIPTS_DIR/payload/scripts" -name '*.sh' -type f -exec awk '
    FNR == 1 { fn = "" }
    match($0, /^[ \t]*[A-Za-z_][A-Za-z0-9_]*\(\)/) { fn = substr($0, RSTART, RLENGTH); gsub(/[ \t()]/, "", fn) }
    index($0, "_ruling_log \"") { f = FILENAME; sub(/.*\//, "", f); print f, fn (index($0, "cause=") ? " cause" : "") }' {} + | sort
}
expect_eq "(sh12) PASS §SHAPE only _ruling_put and ruling_call hand a line to _ruling_log, and only the call a cause=" \
  "roster.sh _ruling_put|roster.sh ruling_call cause" "$(sh_door | paste -sd'|' -)"

SH_N="$(/usr/bin/grep -c . "$REC")"
in_poker "$W" rule wx-T2 'split the ledger on tabs' --cause 'it splits on commas' --belongs 'lib/ledger.sh' --adds 20
SH_ID1="$(in_rid "$IN_OUT")"
expect_eq "(sh1) rule with its cause and where it belongs is recorded (exit 0)" "0" "$IN_RC"
SH_L1="$(/usr/bin/grep "^run/v1|ev=ruling|id=${SH_ID1}|.*|recorded=" "$REC")"
expect_eq "(sh1) …two events of the run, the opinion and the call" "2 1" "$(( $(/usr/bin/grep -c . "$REC") - SH_N )) $(printf '%s\n' "$SH_L1" | /usr/bin/grep -c .)"
expect_contains "(sh1) …holding its facts, made by the verb" "|cause=it splits on commas|belongs=lib/ledger.sh|" "$SH_L1"
expect_contains "(sh1) …and by=rule, the decision as its text" "|by=rule|text=split the ledger on tabs|" "$SH_L1"
expect_contains "(sh1) …and the minutes it adds, stated, beside where it belongs" "|belongs=lib/ledger.sh|adds=20|opinion=o" "$SH_L1"
expect_absent "(sh1) PASS §SHAPE a call line holds no kind=" "kind=" "$SH_L1"
in_poker "$W" rule wx-T2 'keep the old split' --cause $'the comma\nreader' --belongs b --adds 0
SH_ID2="$(in_rid "$IN_OUT")"
expect_contains "(sh1) a line break in a fact is folded" "|cause=the comma reader|belongs=b|" \
  "$(/usr/bin/grep "^run/v1|ev=ruling|id=${SH_ID2}|.*|recorded=" "$REC")"

IN_CALL=(rule wx-T2 'a call missing a fact' --adds 5)
in_refused() {  # <tag> <words> <args after IN_CALL...>
  local tag="$1" want="$2" lb rb; shift 2
  lb="$(in_bytes "$REC")"; rb="$(in_bytes "$ROSTER")"
  in_poker "$W" "${IN_CALL[@]}" "$@"
  expect_eq "($tag) refused (exit 2)" "2" "$IN_RC"
  expect_contains "($tag) …saying $want" "$want" "$IN_OUT"
  expect_eq "($tag) …the log and the roster unchanged" "$lb|$rb" "$(in_bytes "$REC")|$(in_bytes "$ROSTER")"
}
in_refused sh2 "bionic: call refused — no cause" --belongs b
expect_absent "(sh2) …and no fact it was given" "no belongs" "$IN_OUT"
in_refused sh3 "bionic: call refused — no belongs" --cause c
expect_absent "(sh3) …and no fact it was given" "no cause" "$IN_OUT"
IN_CALL=(rule wx-T2 --adds 5)
in_refused sh4 "bionic: call refused — no decision" --cause c --belongs b
IN_CALL=(rule wx-T2 'a call missing a fact' --adds 5)
in_refused sh6 "bionic: call refused — no cause" --cause '   ' --belongs b
in_refused sh7 "bionic: call refused — no cause" --belongs b --files+ lib/shape.sh
SH_ROW="$(roster_row_for_id "$ROSTER" b00T2)"
expect_nonempty "(sh7) the row the walls read is read" "$SH_ROW"
expect_absent "(sh7) …and the refused call's grant widened nothing" "lib/shape.sh" "$SH_ROW"
in_refused sh8 "unknown argument for rule: --removes" --cause c --belongs b --removes
expect_contains "(sh8) PASS §SHAPE --removes is refused as an unknown flag" "unknown argument for rule: --removes" "$IN_OUT"
in_refused sh8b "unknown argument for rule: --fences" --cause c --belongs b --fences l
IN_CALL=(rule wx-T2 'a call missing a fact')
in_refused sh13 "bionic: call refused — no minutes it adds" --cause c --belongs b
expect_absent "(sh13) …and no fact it was given" "no cause" "$IN_OUT"
in_refused sh14 "bionic: call refused — soon is no whole number of minutes" --cause c --belongs b --adds soon
in_refused sh15 "rule --adds takes a value." --cause c --belongs b --adds

in_ack "$W" "$SH_ID1"
SH_S="$(/usr/bin/grep "^run/v1|ev=ruling|id=${SH_ID1}|.*|shown=" "$REC")"
expect_contains "(sh9) the acknowledgement's stamp is written" "|shown-by=ack|" "$SH_S"
expect_absent "(sh9) …with no cause=" "cause=" "$SH_S"
in_ack "$W" "$SH_ID2"
SH_PRED="$WORLD_ROOT/roster-predecessor.state"
printf 'ruling/v1|id=r-shape-adopt|writer=wx-T2|recorded=1|text=an older roster held it\n' > "$SH_PRED"
( cd "$W" && ruling_adopt "$SH_PRED" "$ROSTER" wx-T2 ) >/dev/null 2>&1
SH_A="$(/usr/bin/grep "^run/v1|ev=ruling|id=r-shape-adopt|" "$REC")"
expect_contains "(sh10) a predecessor's ruling is adopted into the run" "|recorded=1|text=an older roster held it|" "$SH_A"
expect_absent "(sh10) …with no cause=" "cause=" "$SH_A"
in_ack "$W" r-shape-adopt
expect_regex "(sh10) …and is read, so later sections start with none unread" "shown=[0-9]+" "$(in_state "$W" wx-T2 r-shape-adopt)"

SH_RB="$(in_bytes "$REC")"
SH_R="$( cd "$W" && ruling_record "$ROSTER" wx-T2 'no facts at all' 2>&1 )"; SH_RC=$?
expect_eq "(sh11) ruling_record with no facts: 2, the log unchanged" "2|$SH_RB" "$SH_RC|$(in_bytes "$REC")"
expect_contains "(sh11) …naming the cause it lacks" "bionic: call refused — no cause" "$SH_R"

# fails-when: an own call missing a fact is written (so2-so4, ta2); --removes is still taken (so6); one with every fact
# writes no call beside its round or its birth (so1, ta1), or a writer's rulings read it (so5).
in_poker "$W" decisions put D1 'the split' --holds none --options 2
expect_eq "(so0) precondition: D1 is put on the run (exit 0)" "0" "$IN_RC"
IN_CALL=(decisions rule D1 --own 'tabs' --adds 7)
in_refused so2 "bionic: call refused — no cause" --belongs b
in_refused so3 "bionic: call refused — no belongs" --cause c
in_refused so6 "decisions rule takes the decision's number" --cause c --belongs b --removes
IN_CALL=(decisions rule D1 --own 'tabs')
in_refused so7 "bionic: call refused — no minutes it adds" --cause c --belongs b
IN_CALL=(decisions rule D1 --own 'tabs' --adds 7)
IN_CALL=(decisions rule D1 --own '' --adds 7)
in_refused so4 "bionic: call refused — no decision" --cause c --belongs b
IN_CALL=(decisions rule D1 --own 'tabs' --adds 7)
SH_N="$(/usr/bin/grep -c . "$REC")"; SO_F="$( cd "$W" && ruling_fold "$ROSTER" )"
in_poker "$W" "${IN_CALL[@]}" --cause c --belongs b
SO_NEW="$(tail -n "+$((SH_N + 1))" "$REC")"; SO_L="$(/usr/bin/grep '^run/v1|ev=ruling|' <<< "$SO_NEW")"
expect_eq "(so1) decisions rule --own with every fact: its round and one call (exit 0)" "0 1 1" \
  "$IN_RC $(/usr/bin/grep -c '^run/v1|ev=decision|.*|d=D1|verb=ruled|' <<< "$SO_NEW") $(/usr/bin/grep -c . <<< "$SO_L")"
expect_regex "(so1) …no writer's, by its id, holding its facts" "\|id=r[0-9][^|]*\|row=\|writer=-\|d=D1\|recorded=[0-9]+\|cause=c\|belongs=b\|adds=7\|opinion=o" "$SO_L"
expect_contains "(so1) …by=decision, the rule as its text" "|by=decision|text=tabs|" "$SO_L"
expect_absent "(so1) …and no kind=" "kind=" "$SO_L"
expect_nonempty "(so5) the writers' rulings are read" "$SO_F"
expect_eq "(so5) …the own one none of them" "$SO_F" "$( cd "$W" && ruling_fold "$ROSTER" )"

TW="$(world_repo)"; TP="$TW/.bionic/docs/plans/epic-x/wave-x.plan.md"; TREC="$(run_log "$TP")"
awk '{ print } /^working-branch: / { print "fix-cap: 3" }' "$TP" > "$TP.n" && mv "$TP.n" "$TP"
ta_row() {  # <id> [<size>] -> the row, born own, of size 10 or <size>, and its section opening on what is decided
  awk -v r="| $1 | 4 | build | Fix it. The defect is gone. · born: own | — | ${2:-10} | REQ-1 | T1.txt | — |" \
    '{ print } /^\| T2 \|/ { print r }' "$TP" > "$TP.n" && mv "$TP.n" "$TP" &&
    printf '\n## %s — Fix it\n\nRead the ledger by tabs. The comma reader goes.\n\ncause: -\nchanges: none\n' "$1" >> "$TP"
}
ta_try() {  # <id> <cause> [<claude dir>] -> task-add <id> --born own; TA_ADDS the events it wrote but unborn
  local n
  awk -v c="cause: $2" -v h="## $1 " 'index($0, "## ") == 1 { on = index($0, h) == 1 } on && /^cause: / { $0 = c } { print }' \
    "$TP" > "$TP.n" && mv "$TP.n" "$TP"
  n="$(/usr/bin/grep -c . "$TREC")"; TA_PB="$(in_bytes "$TP")"
  PATH="${3:+$3:}$PATH" in_poker "$TW" task-add "$1" --born own
  TA_NEW="$(tail -n "+$((n + 1))" "$TREC")"
  TA_ADDS="$(printf '%s\n' "$TA_NEW" | /usr/bin/grep -v '|ev=unborn|' | sed 's/^run\/v1|ev=\([a-z]*\)|.*/\1/' | paste -sd' ' -)"
}
ta_row T9
ta_try T9 'c · removed by: r'
expect_eq "(ta2) task-add --born own with no belongs is refused by the door (exit 2), nothing written" "2||$TA_PB" "$IN_RC|$TA_ADDS|$(in_bytes "$TP")"
expect_contains "(ta2) …naming it" "bionic: call refused — no belongs" "$IN_OUT"
ta_try T9 'c · removed by: r · belongs: b'
TA_L="$(printf '%s\n' "$TA_NEW" | /usr/bin/grep '^run/v1|ev=ruling|')"
expect_eq "(ta1) with every fact: one call and born (exit 0)" "0|opinion ruling born" "$IN_RC|$TA_ADDS"
expect_regex "(ta1) …no writer's, by its id, holding its facts" "\|id=r[0-9][^|]*\|row=T9\|writer=-\|recorded=[0-9]+\|cause=c\|belongs=b\|adds=10\|opinion=o" "$TA_L"
expect_contains "(ta1) …by=task-add, the section's first sentence as its text" "|by=task-add|text=Read the ledger by tabs.|" "$TA_L"
ta_row T11 '—'
ta_try T11 'c · removed by: r · belongs: b'
expect_eq "(ta3) a row whose size cell states no minutes: its own call is refused (exit 1), nothing written, the plan unchanged" "1||$TA_PB" "$IN_RC|$TA_ADDS|$(in_bytes "$TP")"
expect_contains "(ta3) …naming the cell" "T11's size cell states no minutes" "$IN_OUT"
expect_contains "(ta3b) …and the way back: the cell given its minutes, the same call run again" "Fix: write its minutes in that cell, then run it again: bash" "$IN_OUT"

section "§DOOR: a call asks the second opinion once and records the answer before the call; a grant asks nothing (AC-8.1)"

# fails-when: rule records its call without asking, or before the opinion's line (d1); a grant asks or carries a cause
# (d3); no answer is recorded unflagged or unsaid (d4); a refused grant after a recorded call is unsaid or written (d5).
in_new() { tail -n "+$(( $1 + 1 ))" "$REC"; }  # <lines before> -> the run's lines written since
op_reply '{\"ok\": true}'
DR_N="$(/usr/bin/grep -c . "$REC")"
in_ask "$W" rule wx-T2 'read the ledger by tabs' --cause 'the reader splits on commas' --belongs 'lib/ledger.sh' --adds 5
DR_ID="$(in_rid "$IN_OUT")"; DR_NEW="$(in_new "$DR_N")"
expect_eq "(d1) a call the opinion passes is recorded (exit 0)" "0" "$IN_RC"
expect_eq "(d1) PASS §DOOR rule appends ev=opinion before its ev=ruling" "opinion ruling" \
  "$(printf '%s\n' "$DR_NEW" | sed 's/^run\/v1|ev=\([a-z]*\)|.*/\1/' | paste -sd' ' -)"
expect_eq "(d1) …asking once" "1" "$(op_count)"
DR_O="$(printf '%s\n' "$DR_NEW" | /usr/bin/grep '^run/v1|ev=opinion|')"
DR_OID="$(printf '%s\n' "$DR_O" | sed -n 's/^run\/v1|ev=opinion|id=\(o[0-9][^|]*\)|.*/\1/p')"
expect_nonempty "(d2) the opinion's line carries its id" "$DR_OID"
expect_regex "(d2) …the facts' sum, the answer, the model and the seconds" \
  "\|sum=[0-9]+\|answer=pass\|reason=\|model=[^|]+\|secs=[0-9]+\|at=" "$DR_O"
expect_contains "(d2) the call names that opinion and its answer" \
  "|id=$DR_ID|row=T2|writer=wx-T2|recorded=" "$(printf '%s\n' "$DR_NEW" | /usr/bin/grep '^run/v1|ev=ruling|')"
expect_contains "(d2) …in the order of the call line" \
  "|cause=the reader splits on commas|belongs=lib/ledger.sh|adds=5|opinion=$DR_OID|answer=pass|by=rule|text=read the ledger by tabs|" \
  "$(printf '%s\n' "$DR_NEW" | /usr/bin/grep '^run/v1|ev=ruling|')"
in_ack "$W" "$DR_ID"

op_reply '{\"ok\": true}'
DR_N="$(/usr/bin/grep -c . "$REC")"
in_ask "$W" rule wx-T2 --files+ lib/door.sh
DR_GID="$(in_rid "$IN_OUT")"; DR_G="$(in_new "$DR_N")"
expect_eq "(d3) a grant with no text is recorded (exit 0)" "0" "$IN_RC"
expect_eq "(d3) …asking nothing" "0" "$(op_count)"
expect_eq "(d3) …one line, the grant, in the tool's words" \
  "1 |files=lib/door.sh|by=grant|text=granted: files lib/door.sh|" \
  "$(printf '%s\n' "$DR_G" | /usr/bin/grep -c .) $(printf '%s\n' "$DR_G" | /usr/bin/grep -o '|files=.*|text=[^|]*|')"
expect_absent "(d3) …holding no cause=" "cause=" "$DR_G"
in_ack "$W" "$DR_GID"

op_reply '{\"ok\": true}'
DR_N="$(/usr/bin/grep -c . "$REC")"
in_ask "$W" rule wx-T2 'keep the door path' --cause 'the reader splits' --belongs 'lib/ledger.sh' --adds 5 --files+ lib/door.sh
DR_AID="$(in_rid "$IN_OUT")"
expect_eq "(d5) a call whose grant amend refuses, the call recorded first, exits 2" "2" "$IN_RC"
expect_nonempty "(d5) …the call's id printed" "$DR_AID"
expect_contains "(d5) …the refusal naming the recorded call" "so it is not written (the call $DR_AID is recorded):" "$IN_OUT"
expect_contains "(d5) …and the grant-only command" "session-poker.sh rule wx-T2 --files+ lib/door.sh" "$IN_OUT"
expect_eq "(d5) …one ruling line written, the call, and no grant" "rule" \
  "$(in_new "$DR_N" | /usr/bin/grep "^run/v1|ev=ruling|id=r" | sed -n 's/.*|by=\([a-z]*\)|.*/\1/p' | paste -sd' ' -)"
expect_contains "(d5) …the call on record by its id" "|id=$DR_AID|row=T2|writer=wx-T2|" "$(in_new "$DR_N" | /usr/bin/grep '^run/v1|ev=ruling|')"
in_ack "$W" "$DR_AID"

DR_N="$(/usr/bin/grep -c . "$REC")"
in_poker "$W" rule wx-T2 'name the reader once' --cause 'two readers' --belongs 'lib/ledger.sh' --adds 5
DR_NID="$(in_rid "$IN_OUT")"
expect_eq "(d4) with no answer, the call is still recorded (exit 0)" "0" "$IN_RC"
expect_contains "(d4) …answer=none on the call" "|opinion=o" "$(in_new "$DR_N" | /usr/bin/grep '^run/v1|ev=ruling|')"
expect_contains "(d4) …answer=none on the call, the answer read" "|answer=none|by=rule|" "$(in_new "$DR_N" | /usr/bin/grep '^run/v1|ev=ruling|')"
expect_eq "(d4) …and the first line printed names it" \
  "bionic: the second opinion gave no answer (claude exited 1); the call is recorded unchallenged and the card lists it" \
  "$(printf '%s\n' "$IN_OUT" | head -1)"
in_ack "$W" "$DR_NID"

# fails-when: decisions rule --own or task-add --born own records its call without asking, or its round or its birth
# before the call (d6, d7).
dr_kinds() { printf '%s\n' "$1" | sed -nE 's/^run\/v1\|ev=(opinion|ruling|decision|born)\|.*/\1/p' | paste -sd' ' -; }
in_poker "$W" decisions put D2 'the door' --holds none --options 2
op_reply '{\"ok\": true}'
DR_N="$(/usr/bin/grep -c . "$REC")"
in_ask "$W" decisions rule D2 --own 'one door' --cause 'two writers' --belongs 'lib/roster.sh' --adds 5
DR_NEW="$(in_new "$DR_N")"
expect_eq "(d6) PASS §DOOR decisions rule --own appends ev=opinion before its ev=ruling, then its round (exit 0)" \
  "0|opinion ruling decision|1" "$IN_RC|$(dr_kinds "$DR_NEW")|$(op_count)"
expect_contains "(d6) …the call by=decision, answered pass" "|answer=pass|by=decision|text=one door|" \
  "$(printf '%s\n' "$DR_NEW" | /usr/bin/grep '^run/v1|ev=ruling|')"
op_reply '{\"ok\": true}'
ta_row T8; ta_try T8 'two writers · belongs: lib/roster.sh' "$OP_DIR"
expect_eq "(d7) PASS §DOOR task-add --born own appends ev=opinion before its ev=ruling, then its birth (exit 0)" \
  "0|opinion ruling born|1" "$IN_RC|$(dr_kinds "$TA_NEW")|$(op_count)"

section "§OBJECTED: an objected call is not written; kept over the objection, it is written and not asked again (AC-8.3)"

# fails-when: an objected call is written (ob1); --kept asks again (ob2); --kept with no objection on record writes (ob3).
op_reply '{\"ok\": false, \"reason\": \"x\"}'
OB_N="$(/usr/bin/grep -c . "$REC")"
in_ask "$W" rule wx-T2 'wrap the comma reader' --cause 'the reader splits on commas' --belongs 'lib/ledger.sh' --adds 5
OB_NEW="$(in_new "$OB_N")"
expect_eq "(ob1) an objected call exits 1" "1" "$IN_RC"
expect_eq "(ob1) …one opinion line, the objection, and no call" "1 0" \
  "$(printf '%s\n' "$OB_NEW" | /usr/bin/grep -c '^run/v1|ev=opinion|.*|answer=object|reason=x|') $(printf '%s\n' "$OB_NEW" | /usr/bin/grep -c '^run/v1|ev=ruling|')"
expect_contains "(ob1) …the reason printed" "bionic: the second opinion objects — x" "$IN_OUT"
expect_contains "(ob1) …and both ways on" \
  "change the call and run again, or keep it with --kept '<why the design it names does not fit>'" "$IN_OUT"
OB_OID="$(printf '%s\n' "$OB_NEW" | sed -n 's/^run\/v1|ev=opinion|id=\(o[0-9][^|]*\)|.*/\1/p')"
in_ask "$W" rule wx-T2 'wrap the comma reader' --cause 'the reader splits on commas' --belongs 'lib/ledger.sh' --adds 5 --kept 'y'
OB_ID="$(in_rid "$IN_OUT")"; OB_NEW="$(in_new "$OB_N")"
expect_eq "(ob2) the same call kept over it is recorded (exit 0)" "0" "$IN_RC"
expect_eq "(ob2) …one call line" "1" "$(printf '%s\n' "$OB_NEW" | /usr/bin/grep -c '^run/v1|ev=ruling|')"
expect_contains "(ob2) …naming the objection it is kept over, and why" \
  "|opinion=$OB_OID|answer=object|kept=over-objection|fallback=y|by=rule|" "$(printf '%s\n' "$OB_NEW" | /usr/bin/grep '^run/v1|ev=ruling|')"
expect_eq "(ob2) PASS §OBJECTED --kept asks no second time" "1" "$(op_count)"
in_ack "$W" "$OB_ID"
OB_LB="$(in_bytes "$REC")"; OB_RB="$(in_bytes "$ROSTER")"
in_ask "$W" rule wx-T2 'never objected to' --cause 'the reader splits on commas' --belongs 'lib/ledger.sh' --adds 5 --kept 'y'
expect_eq "(ob3) --kept with no objection to these facts on record is refused (exit 2)" "2" "$IN_RC"
expect_contains "(ob3) …saying so" "bionic: --kept needs an objection to these facts; none is recorded" "$IN_OUT"
expect_eq "(ob3) …nothing written, nothing asked" "$OB_LB|$OB_RB|1" "$(in_bytes "$REC")|$(in_bytes "$ROSTER")|$(op_count)"

# fails-when: an objected own call writes its round or births its row (ob4, ob5); --kept is not taken by the own call (ob4).
in_poker "$W" decisions put D3 'the objected' --holds none --options 2
op_reply '{\"ok\": false, \"reason\": \"x\"}'
OB_N="$(/usr/bin/grep -c . "$REC")"
in_ask "$W" decisions rule D3 --own 'two doors' --cause 'two writers' --belongs 'lib/roster.sh' --adds 5
expect_eq "(ob4) an objected decisions rule --own exits 1, its opinion alone written" "1|opinion" "$IN_RC|$(dr_kinds "$(in_new "$OB_N")")"
in_ask "$W" decisions rule D3 --own 'two doors' --cause 'two writers' --belongs 'lib/roster.sh' --adds 5 --kept 'y'
expect_eq "(ob4) …kept over it, its call and round written, not asked again (exit 0)" "0|opinion ruling decision|1" \
  "$IN_RC|$(dr_kinds "$(in_new "$OB_N")")|$(op_count)"
op_reply '{\"ok\": false, \"reason\": \"x\"}'
ta_row T7; ta_try T7 'one writer · belongs: lib/roster.sh' "$OP_DIR"
expect_eq "(ob5) an objected task-add --born own exits 1, its opinion alone written, the plan unchanged" "1|opinion|$TA_PB" \
  "$IN_RC|$TA_ADDS|$(in_bytes "$TP")"

section "§DIAGNOSIS-FACTS: a diagnosis is a call that names its question and why the last attempt missed, and the second opinion reads both"
# fails-when: a diagnosis with no question, a question no reading has, or no missed is written (dg1-dg3); another call
# takes a diagnosis's facts (dg4); a diagnosis is written with no opinion asked, its question or missed dropped from its
# line, or the opinion asked without what was missed (dg5, dg6).
DG_PLAN="$W/.bionic/docs/plans/epic-x/wave-x.plan.md"
DG_OP="$WORLD_ROOT/opinion-args"
mkdir -p "$DG_OP" && printf '#!/bin/sh\nprintf "%%s\\n" "$@" > "${0%%/*}/args"; echo ask >> "%s/count"; cat "%s/reply"\n' "$OP_DIR" "$OP_DIR" > "$DG_OP/claude" \
  && chmod +x "$DG_OP/claude"
dg_call() { ( cd "$W" && PATH="$DG_OP:$PATH" ruling_call "$DG_PLAN" - 'one error path for the writers' cause='each writer drops its error' belongs=lib/f.sh adds=20 "$@" ) 2>&1; }
dg_refused() {  # <tag> <words> <facts...>
  local tag="$1" want="$2" lb out rc; shift 2
  lb="$(in_bytes "$REC")"; op_reply '{\"ok\": true}'
  out="$(dg_call "$@")"; rc=$?
  expect_eq "($tag) refused (exit 2), nothing asked, the log unchanged" "2|0|$lb" "$rc|$(op_count)|$(in_bytes "$REC")"
  expect_contains "($tag) …saying $want" "$want" "$out"
}
dg_refused dg1 "bionic: call refused — a diagnosis names its question: evidence, adversarial or structure" missed='each fix read one writer' by=diagnosis
dg_refused dg2 "bionic: call refused — a diagnosis names its question: evidence, adversarial or structure" question=speed missed='each fix read one writer' by=diagnosis
dg_refused dg3 "bionic: call refused — no missed: why the last attempt missed the cause" question=adversarial by=diagnosis
dg_refused dg4 "bionic: call refused — question and missed are a diagnosis's facts" missed='each fix read one writer' by=rule
op_reply '{\"ok\": true}'
DG_N="$(/usr/bin/grep -c . "$REC")"
DG_OUT="$(dg_call question=adversarial missed='each fix read one writer' by=diagnosis)"; DG_RC=$?
DG_NEW="$(in_new "$DG_N")"
expect_eq "(dg5) a diagnosis with every fact is written (exit 0): the opinion asked once, its line before the call's" "0|1|opinion ruling" \
  "$DG_RC|$(op_count)|$(printf '%s\n' "$DG_NEW" | sed 's/^run\/v1|ev=\([a-z]*\)|.*/\1/' | paste -sd' ' -)"
expect_contains "(dg5) …the call holding its question and what was missed, by=diagnosis" \
  "|writer=-|question=adversarial|recorded=" "$(printf '%s\n' "$DG_NEW" | /usr/bin/grep '^run/v1|ev=ruling|')"
expect_contains "(dg5) …what was missed beside where it belongs" "|belongs=lib/f.sh|missed=each fix read one writer|adds=20|" \
  "$(printf '%s\n' "$DG_NEW" | /usr/bin/grep '^run/v1|ev=ruling|')"
expect_contains "(dg6) the opinion is asked the cause with why the last attempt missed it" \
  '--cause \"each writer drops its error; the last attempt missed it: each fix read one writer\"' "$(cat "$DG_OP/args" 2>/dev/null)"

section "§ROOT: one plugin root in every ruling's acknowledgement call (wave-34 T4; debt ruling-plugin-root)"

in_root() { printf '%s\n' "$1" | sed -n 's/.*acknowledge with: bash \(.*\)\/hooks\/session-poker\.sh ruling-ack .*/\1/p' | head -1; }
RT_WANT="$(cd "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/../.." && pwd -P)"
expect_nonempty "(rt0) precondition: the push's ruling names a root" "$(in_root "$P_CTX1")"
expect_eq "(rt1) the push names the plugin that holds lib/roster.sh" "$RT_WANT" "$(in_root "$P_CTX1")"
expect_eq "(rt2) the commit wall's refusal names the same root" "$RT_WANT" "$(in_root "$G_OUT1")"
expect_eq "(rt3) ready's refusal names the same root" "$RT_WANT" "$(in_root "$G_OUT6")"

section "§ONE: a call holding exactly one acknowledgement is admitted, whatever else it runs; one holding two is refused (AC-15.1)"

in_rule "$W" wx-T2 'first ruling for the call tests'
O_ID1="$(in_rid "$IN_OUT")"
in_rule "$W" wx-T2 'second ruling for the call tests'
O_ID2="$(in_rid "$IN_OUT")"
expect_nonempty "(o0) two rulings for wx-T2 are recorded" "$O_ID1$O_ID2"
in_walls "$W" b00T2 "cd $W || exit 1; bash $POKER ruling-ack $O_ID1"
expect_eq "(o1) AC-15.1 the writer's ack behind a cd guard is admitted (exit 0)" "0" "$IN_RC"
in_walls "$W" b00T2 "bash $POKER ruling-ack $O_ID1 && git status --porcelain"
expect_eq "(o2) AC-15.1 …joined to another command (exit 0)" "0" "$IN_RC"
in_walls "$W" b00T2 "bash $POKER ruling-ack $O_ID1 2>&1 | tail -5"
expect_eq "(o3) AC-15.1 …piped into tail (exit 0)" "0" "$IN_RC"
in_walls "$W" b00T2 "bash -c 'cd $W; bash $POKER ruling-ack $O_ID1'"
expect_eq "(o4) AC-15.1 …inside a bash -c string, counted once (exit 0)" "0" "$IN_RC"
in_walls "$W" b00T2 "bash $POKER ruling-ack $O_ID1; bash $POKER ruling-ack $O_ID2"
expect_eq "(o5) AC-15.1 two acknowledgements in one call are refused (exit 2)" "2" "$IN_RC"
expect_contains "(o5) …saying it is one a call" "one acknowledgement a call" "$IN_OUT"
in_walls "$W" b00T2 "bash -c 'bash $POKER ruling-ack $O_ID1; bash $POKER ruling-ack $O_ID2'"
expect_eq "(o6) AC-15.1 …two inside a bash -c string too (exit 2)" "2" "$IN_RC"
in_walls "$W" b00T1 "cd $W || exit 1; bash $POKER ruling-ack $O_ID1"
expect_eq "(o7) one acknowledgement is still checked as before: another writer's is refused (exit 2)" "2" "$IN_RC"
expect_contains "(o7) …naming the writer it needs" "addressed to wx-T2, not to wx-T1." "$IN_OUT"
in_poker "$W" ruling-ack "$O_ID1"; in_poker "$W" ruling-ack "$O_ID2"
expect_regex "(o8) …and both are read, so the sections below start from none unread of these" "shown=[0-9]+" "$(in_state "$W" wx-T2 "$O_ID2")"

section "§CLEAR: a ruling crosses a /clear in both orders, and one a roster held still reaches its writer (AC-12.1, AC-12.2)"

# A new session bound to the same plan runs `adopt`, which carries the writer's row to its own roster; both the old (A)
# and the adopting (B) session are driven.
. "${BIONIC_SCRIPTS_DIR}/tests/lib/bound-marker.sh"
in_rule "$W" wx-T2 'carried across the clear'
X_ID="$(in_rid "$IN_OUT")"
expect_nonempty "(x0) the cleared session records a ruling for wx-T2" "$X_ID"
printf 'ruling/v1|id=r-legacy-1|writer=wx-T2|recorded=1|text=a ruling the roster held\n' >> "$ROSTER"
SID_A="$WORLD_SID" SID_B="22222222-3333-4444-8555-666666666666"
bind_record_session "$W/.bionic/docs/plans/epic-x/wave-x.plan.md" "$SID_A" engage
bound_marker "$W" "$SID_B" "$W/.bionic/docs/plans/epic-x/wave-x.plan.md"
IN_SID="$SID_B"; in_poker "$W" adopt
expect_contains "(x1) the adopting session adopts wx-T2" "wx-T2 (implementor) from session $SID_A" "$IN_OUT"
in_push "$W" a00T2 toolu_x_1
X_CTX="$(in_ctx "$IN_OUT")"
expect_contains "(x2) AC-12.1 the adopted writer's next tool result carries the ruling made before the clear" "bionic ruling $X_ID " "$X_CTX"
expect_contains "(x3) …and the one the old roster held" "bionic ruling r-legacy-1 " "$X_CTX"
( cd "$W/.worktrees/T2" && CLAUDE_CODE_SESSION_ID="$SID_B" bash "$POKER" ruling-ack "$X_ID" ) >/dev/null 2>&1
expect_eq "(x4) AC-12.1 the writer acknowledges it under the adopting session (exit 0)" "0" "$?"
expect_regex "(x5) AC-12.1 the adopting session lists it, shown" "shown=[0-9]+ by=ack" "$(in_state "$W" wx-T2 "$X_ID")"
expect_contains "(x5) …and lists the old roster's, unread" "unread" "$(in_state "$W" wx-T2 r-legacy-1)"

FLAG_A="$W/.bionic/tmp/ruling-pending-$SID_A.state"
IN_SID="$SID_A"; in_push "$W" b00T2 toolu_y_0
expect_false "(y0) a call under the old session's key settles its flag: nothing it reads is pending" test -e "$FLAG_A"
IN_SID="$SID_B"; in_rule "$W" wx-T2 'recorded after the clear'
Y_ID="$(in_rid "$IN_OUT")"
expect_nonempty "(y0) the adopting session records a ruling for wx-T2" "$Y_ID"
expect_true "(y0) …which raises the old session's flag too" test -e "$FLAG_A"
IN_SID="$SID_A"
in_push "$W" b00T2 toolu_y_1
expect_contains "(y1) AC-12.2 it rides the writer's next tool result under the old session's key" "bionic ruling $Y_ID " "$(in_ctx "$IN_OUT")"
in_walls "$W" b00T2 'git commit -m "T2: work"'
expect_eq "(y2) AC-12.2 the writer's commit with it pushed and not shown is refused (exit 2)" "2" "$IN_RC"
expect_contains "(y2) …carrying it" "ruling-ack $Y_ID" "$IN_OUT"
in_walls "$W" b00T2 'git commit -m "T2: work"'
expect_eq "(y3) …and passes once shown (exit 0)" "0" "$IN_RC"
IN_SID="$SID_B"; in_rule "$W" wx-T2 'land after the clear'
Z_ID="$(in_rid "$IN_OUT")"; IN_SID="$SID_A"
in_ready "$W" T2
expect_eq "(y4) AC-12.2 the writer's ready with the adopting session's ruling unread is refused (exit 2)" "2" "$IN_RC"
expect_contains "(y4) …carrying it" "bionic ruling $Z_ID " "$IN_OUT"
in_ready "$W" T2
expect_contains "(y5) …and lands once shown" "LANDED T2 " "$IN_OUT"
expect_eq "(y6) of the four rulings, the rosters carry only the one planted there" "ruling/v1|id=r-legacy-1|" \
  "$(cat "$W"/.bionic/tmp/roster-*.state | /usr/bin/grep -o -F -e "ruling/v1|id=r-legacy-1|" -e "id=$X_ID|" -e "id=$Y_ID|" -e "id=$Z_ID|")"
expect_eq "(y6) …the run's log holds each" "3" "$(/usr/bin/grep -c -E "^run/v1\|ev=ruling\|id=($X_ID|$Y_ID|$Z_ID)\|row=T2\|writer=wx-T2\|recorded=" "$REC")"

section "§GRANT: one rule call grants a file and a suite; a successor of the row is born holding both (AC-24.1, AC-24.2)"

# fails-when: a second command is needed for the grant, or the successor's brief, the contract its row is born from, lacks either.
printf '%s|row=T1\n' "$(roster_row_fixture status=identified session="$WORLD_SID" name=gx-T1 agent_id=g00T1 \
  plan="$W/.bionic/docs/plans/epic-x/wave-x.plan.md" files=T1.txt suites_allowed=a.test.sh suites_source=declared)" >> "$ROSTER"
in_walls "$W" g00T1 'bash tests/b.test.sh'
expect_eq "(gr0) control: gx-T1's run of b.test.sh, outside its suites, is refused (exit 2)" "2" "$IN_RC"
GR_N="$(/usr/bin/grep -c . "$REC")"
in_poker "$W" rule gx-T1 --files+ lib/x.sh --suites+ b.test.sh
GR_ID="$(in_rid "$IN_OUT")"
expect_eq "(gr1) AC-24.1 one rule call carrying a file and a suite is recorded (exit 0)" "0" "$IN_RC"
expect_eq "(ln2) the grant's last line is the one line the wall lets through to its writer" \
  "bionic ruling $GR_ID for gx-T1: read it with session-poker.sh rulings gx-T1" "$(printf '%s\n' "$IN_OUT" | tail -1)"
expect_nonempty "(gr1) …with an id" "$GR_ID"
expect_eq "(gr1) …and writes one event to the run: the grant" "1 files=lib/x.sh|suites=b.test.sh|by=grant" \
  "$(( $(/usr/bin/grep -c . "$REC") - GR_N )) $(tail -1 "$REC" | sed -n "s/^run\/v1|ev=ruling|id=$GR_ID|row=T1|.*|\(files=[^|]*|suites=[^|]*|by=[^|]*\)|.*/\1/p")"
in_walls "$W" g00T1 'bash tests/b.test.sh'
expect_eq "(gr2) AC-24.1 the writer's next run of the granted suite is admitted (exit 0)" "0" "$IN_RC"
GR_ROW="$(roster_row_for_id "$ROSTER" g00T1)"
expect_eq "(gr3) AC-24.1 the row the walls read for the writer holds the granted file beside its own" "T1.txt,lib/x.sh" \
  "$(printf '%s' "$GR_ROW" | tr '|' '\n' | sed -n 's/^files=//p')"
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/brief.sh"
in_poker "$W" brief T1 gx-T1-r2
GS_C="$(brief_contract "$(cat "$W/.bionic/docs/record/wave-x/briefs/gx-T1-r2.md" 2>/dev/null)")"
expect_eq "(gs1) AC-24.2 the successor's brief renders (exit 0)" "0" "$IN_RC"
expect_eq "(gs2) AC-24.2 the contract it is born with holds its row's file and the granted one" "T1.txt,lib/x.sh" "$(brief_field "$GS_C" files)"
expect_eq "(gs3) AC-24.2 …and the granted suite, where the row's cell named none" "b.test.sh" "$(brief_field "$GS_C" suites)"

section "§LINE: rule ends on the one line the dispatch wall lets through to the writer"
# fails-when: a recorded call's output ends on anything but its fixed line, naming its id and writer (ln1); a refused one
# prints it (ln1.b).
op_reply '{\"ok\": true}'
in_ask "$W" rule gx-T1 'merge the wave head before ready' --cause 'a row landed on its files' --belongs 'its row' --adds 5
LN_ID="$(in_rid "$IN_OUT")"
expect_nonempty "(ln1) the call is recorded under an id" "$LN_ID"
expect_eq "(ln1) …and its last line is the fixed ruling line" \
  "bionic ruling $LN_ID for gx-T1: read it with session-poker.sh rulings gx-T1" "$(printf '%s\n' "$IN_OUT" | tail -1)"
in_ask "$W" rule gx-T1 'no cause given' --belongs 'its row' --adds 5
expect_eq "(ln1.b) a refused call prints no ruling line" "2|0" "$IN_RC|$(printf '%s\n' "$IN_OUT" | /usr/bin/grep -c '^bionic ruling ' || true)"
in_ack "$W" "$LN_ID"

finish
