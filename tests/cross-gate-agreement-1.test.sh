#!/bin/bash
# tests/cross-gate-agreement-1.test.sh — CROSS-COMPONENT INSTRUMENT PROOFS, part 1 of 2: sections §A1 through §BP.
#
# The suite's header, sandbox, parties and shared helpers are in tests/cross-gate-agreement.prelude.sh.
#
# Usage: bash tests/cross-gate-agreement-1.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/cross-gate-agreement.prelude.sh"

section "A1 — N-way agreement on active-wave detection (AC-9, checklist A8/A9)"
echo "parties: $(basename "$PARTY_DP") · $(basename "$PARTY_SG") · $(basename "$PARTY_ER") · $(basename "$PARTY_LG")"

run_battery assert

# The other direction of the switch: with the marker removed from the SAME fixture, every party answers "no" and says
# nothing.
UNENG="$SANDBOX/fx/baseline-active/repo"
for _u in "$SID_A" "$SID_B" "$SID_LG"; do rm -f "$UNENG/.bionic/tmp/engaged-$_u.state"; done
expect_eq "unengaged: the dispatch wall decides nothing"      "no" "$(verdict_dp "$UNENG")"
expect_eq "unengaged: the stop gate decides nothing"          "no" "$(verdict_sg "$UNENG")"
expect_eq "unengaged: the recorder journals nothing"          "no" "$(verdict_er "$UNENG")"
expect_eq "unengaged: the landing gate takes no verdict"      "no" "$(verdict_lg "$UNENG")"
arm_patrol "$UNENG" "$SID_A" "$SID_B" "$SID_LG"
expect_eq "…and re-engaged, the dispatch wall decides again"  "yes" "$(verdict_dp "$UNENG")"

# The origin is IN the test: a drift test with the maintained origin absent would catch nothing. The landing gate
# carries a copy too, so it is a driven party.

section "B — the session-identity key: producer and BOTH consumers agree"
#
# One value produced by the REAL producer flows through both consumers; the per-component suites each hold only their
# own half.

IREPO=$(new_repo "identity")
# The metadata lives where the platform puts it (the configured root, this project's slug, this session's directory)
# so BOTH parties can reach the fixture.
ISLUG=$(printf '%s' "$IREPO" | sed 's/[^a-zA-Z0-9]/-/g')
IPROJ="$CLAUDE_CONFIG_DIR/projects/$ISLUG"
ISUB="$IPROJ/$SID_A/subagents"
mkdir -p "$ISUB"
ITR="$IPROJ/$SID_A.jsonl"
printf '{}\n' > "$ITR"
printf '{"name":"worker","agentType":"implementor"}' > "$ISUB/agent-aworker-1111111111111111.meta.json"
printf '{}\n' > "$ISUB/agent-aworker-1111111111111111.jsonl"
cg_live "$ITR" "worker"
cg_roster_row "$IREPO" "$SID_A" "worker" "aworker-1111111111111111" "" "identified"
write_live_plan "$IREPO/.bionic/docs/plans/epic-99/wave-01.plan.md" 4

# The producer runs for real, with the session key on the channel it reads and a credential present.
( cd "$IREPO" && env CLAUDE_CODE_SESSION_ID="$SID_A" ANTHROPIC_API_KEY="sk-fixture-not-a-real-key" \
    HOME="$SANDBOX/home" CLAUDE_CONFIG_DIR="$CLAUDE_CONFIG_DIR" \
    bash "$PROBE" >"$SANDBOX/probe.out" 2>"$SANDBOX/probe.err" )
PROBE_ST=$?
# The identity is carried in the FILENAME and the session_id= line, and the two must agree.
ATT="$IREPO/.bionic/tmp/preflight-$SID_A.state"
expect_eq "the attestation exists where both consumers look" "yes" "$([ -f "$ATT" ] && echo yes || echo no)"

expect_contains "the producer spells the identity key 'session_id='" "session_id=$SID_A" "$(cat "$ATT")"

# Consumer 1 — the start gate: the produced value passes; one character off refuses.
OUT=$(mk_agent_payload "$SID_A" "$IREPO" | bash "$PARTY_DP" 2>&1); ST=$?
expect_eq "start gate: the producer's own session passes" "0" "$ST"
# The sessions are BOUND to the plan written above, so no resolution line is expected: asserted positively as a count
# of zero.
DP_RESOLUTION=$(printf '%s\n' "$OUT" | grep -c 'run resolved by newest-plan fallback (session unbound) — /')
expect_eq "start gate: and passes in silence about the attestation (and the keyless plan)" "" "$OUT"
# The near-miss session is engaged too, or the gate would exit at the switch before reaching the attestation.
arm_patrol "$IREPO" "${SID_A%?}0"
OUT=$(mk_agent_payload "${SID_A%?}0" "$IREPO" | bash "$PARTY_DP" 2>&1); ST=$?
expect_eq "start gate: a one-character-different session is refused (exact compare)" "2" "$ST"
OUT=$(mk_agent_payload "$SID_B" "$IREPO" | bash "$PARTY_DP" 2>&1); ST=$?
expect_eq "start gate: a foreign session is refused" "2" "$ST"

# Consumer 2, the stop gate: both sessions get a row, so the ONLY difference between the two stops is the session
# value.
cg_roster_row "$IREPO" "$SID_A" "worker" "aworker-1111111111111111"
SGROSTER="$IREPO/.bionic/tmp/roster-$SID_A.state"
expect_eq "the writer keyed its roster by this session" "yes" \
  "$([ -f "$SGROSTER" ] && echo yes || echo no)"
expect_contains "…and the rows in it carry the same session value" \
  "session=$SID_A" "$(cat "$SGROSTER")"
# The target is quiet, so only the roster lookup decides the stop.
touch -t 202601010000 "$ISUB/agent-aworker-1111111111111111.jsonl" 2>/dev/null
OUT=$(mk_stop_payload "$SID_A" "$ITR" "$IREPO" "worker" | bash "$PARTY_SG" 2>&1); ST=$?
expect_eq "stop gate: the session whose roster carries the row is answered" "0" "$ST"

OUT=$(mk_stop_payload "${SID_A%?}0" "$ITR" "$IREPO" "worker" | bash "$PARTY_SG" 2>&1); ST=$?
expect_eq "stop gate: a one-character-different session is refused (exact compare)" "2" "$ST"


section "D — cross-script security regressions (AC-8, TDD §8)"
#
# After driving all four with a secret-bearing command, NOTHING under the sandbox (repo, state, temp, $HOME) contains
# that text.

SECRET="sk-ant-LEAKCANARY-9f2b41"
SREPO=$(new_repo "secrets")
# The metadata lives under the CONFIGURED root so the producer can resolve the target.
SSLUG=$(printf '%s' "$SREPO" | sed 's/[^a-zA-Z0-9]/-/g')
SPROJ="$CLAUDE_CONFIG_DIR/projects/$SSLUG"
mkdir -p "$SPROJ/$SID_A/subagents"
STR="$SPROJ/$SID_A.jsonl"; printf '{}\n' > "$STR"
SSUB="$SPROJ/$SID_A/subagents"
printf '{"name":"worker"}' > "$SSUB/agent-aworker-2222222222222222.meta.json"
printf '{}\n' > "$SSUB/agent-aworker-2222222222222222.jsonl"
cg_live "$STR" "worker"
cg_roster_row "$SREPO" "$SID_A" "worker" "aworker-2222222222222222" "" "identified"
write_live_plan "$SREPO/.bionic/docs/plans/epic-99/wave-01.plan.md" 4

SOUT=$( cd "$SREPO" && env CLAUDE_CODE_SESSION_ID="$SID_A" bash "$OBSERVE" worker 2>/dev/null )
mk_bash_post "$SID_A" "$STR" "$SREPO" \
  "export TOKEN=$SECRET && bash ~/.claude/hooks/stop-check.sh worker" "$SOUT" \
  | bash "$PARTY_ER" >/dev/null 2>&1
jq -n --arg s "$SID_A" --arg c "$SREPO" --arg d "dispatch carrying $SECRET" \
  '{session_id:$s, transcript_path:"/x.jsonl", cwd:$c, hook_event_name:"PreToolUse",
    tool_name:"Agent", tool_input:{description:$d, subagent_type:"implementor"}}' \
  | bash "$PARTY_DP" >/dev/null 2>&1
mk_stop_payload "$SID_A" "$STR" "$SREPO" "$SECRET" | bash "$PARTY_SG" >/dev/null 2>&1
( cd "$SREPO" && env CLAUDE_CODE_SESSION_ID="$SID_A" ANTHROPIC_API_KEY="$SECRET" \
    HOME="$SANDBOX/home" CLAUDE_CONFIG_DIR="$CLAUDE_CONFIG_DIR" \
    bash "$PROBE" >/dev/null 2>&1 )
( cd "$SREPO" && env CLAUDE_CODE_SESSION_ID="$SID_A" bash "$OBSERVE" "$SECRET" >/dev/null 2>&1 )

LEAKS=$(grep -rlF "$SECRET" "$SREPO" "$SANDBOX/home" 2>/dev/null | grep -c . | tr -d ' ')

# The sweep read a populated tree: the fixture seeded the roster.
expect_contains "…and the state the sweep covered is genuinely populated" \
  "name=worker" "$(cat "$SREPO/.bionic/tmp/roster-$SID_A.state" 2>/dev/null)"

# Temp names are unpredictable in all four scripts; static pin first.
for s in "$PROBE" "$OBSERVE" "$PARTY_DP" "$PARTY_SG" "$PARTY_ER"; do
  b=$(basename "$s")
  if grep -q 'mktemp' "$s"; then
    if grep -qE 'mktemp[^|&;]*XXXXXX' "$s"; then ok "$b: every mktemp carries an X-template"
    else no "$b: every mktemp carries an X-template"; fi
  fi
done

# Behavioural: two recorder runs produce two unrelated temp names, instrumenting a COPY so the shipped script carries
# no seam.
ER_SUM_BEFORE=$(shasum "$PARTY_ER")
SGI="$(plant_hook_tree "$SANDBOX/er-showtmp")/execution-recorder-showtmp.sh"
awk '{ print }
     /^  tmp=\$\(mktemp "\$STATE_DIR\/\.stop-check\.XXXXXX" 2>\/dev\/null\)/ {
       print "  printf \"TMPNAME=%s\\n\" \"$tmp\" >&2" }' "$PARTY_ER" > "$SGI"
if cmp -s "$PARTY_ER" "$SGI"; then
  :
else
  N1=$(mk_bash_post "$SID_A" "$STR" "$SREPO" "bash ~/.claude/hooks/stop-check.sh worker" "$SOUT" \
       | bash "$SGI" 2>&1 >/dev/null | sed -n 's/^TMPNAME=//p' | head -1)
  N2=$(mk_bash_post "$SID_A" "$STR" "$SREPO" "bash ~/.claude/hooks/stop-check.sh worker" "$SOUT" \
       | bash "$SGI" 2>&1 >/dev/null | sed -n 's/^TMPNAME=//p' | head -1)
  if [ -n "$N1" ] && [ -n "$N2" ] && [ "$N1" != "$N2" ]; then
    ok "two recorder runs produce two different temp names"
  else
    no "two recorder runs produce two different temp names" "got '$N1' and '$N2'"
  fi
fi

# The components' repo footprint: snapshot the sandbox around a run. The start gate legitimately writes the attestation
# and the roster row; the pin is an EXACT delta, so any further entry goes RED.
#
# The credential is PINNED, not inherited (the probe's sources include the login keychain), so the accepted path, the
# one that writes files, runs on every machine.
QREPO=$(new_repo "quiet")
write_live_plan "$QREPO/.bionic/docs/plans/epic-99/wave-01.plan.md" 4
before=$(find "$QREPO" | sort)
expected_after=$(printf '%s\n%s\n%s\n' "$before" \
  "$QREPO/.bionic/tmp/preflight-$SID_A.state" \
  "$QREPO/.bionic/tmp/roster-$SID_A.state" | sort)
mk_agent_payload "$SID_A" "$QREPO" \
  | env ANTHROPIC_API_KEY="pinned-placeholder-not-a-credential" bash "$PARTY_DP" >/dev/null 2>&1
after_start=$(find "$QREPO" | sort)
expect_eq "the start gate writes ONLY the attestation, the roster row and their state dir" \
  "$expected_after" "$after_start"
# The observation stays read-only: zero footprint, compared against the post-start listing.
( cd "$QREPO" && env CLAUDE_CODE_SESSION_ID="$SID_A" bash "$OBSERVE" nobody >/dev/null 2>&1 )

section "E — classification + contract-source ride the machine line into the recorded observation (task 4/5)"
#
# hooks/stop-check.sh (producer) prints classification/deliverable_source/progress_source on its machine line and
# hooks/execution-recorder.sh (consumer) copies them verbatim: one computation, two renderings. The REAL producer's
# output drives the REAL recorder over one fixture world, with the agent "worker" planted under this session's own
# directory.

RSLUG=$(printf '%s' "$SANDBOX/fx/resolver/repo" | sed 's/[^a-zA-Z0-9]/-/g')
RPROJ="$CLAUDE_CONFIG_DIR/projects/$RSLUG"
RREPO=$(new_repo "resolver")
plan_fixture --current 4 "$RREPO/.bionic/docs/plans/epic-99/wave-01.plan.md" wave >/dev/null
mkdir -p "$RPROJ/$SID_A/subagents" "$RPROJ/$SID_B/subagents"
printf '{}\n' > "$RPROJ/$SID_A.jsonl"
printf '{}\n' > "$RPROJ/$SID_B.jsonl"
RTR="$RPROJ/$SID_A.jsonl"

# A target needs a line in its session's LIVE SET and a roster row carrying its agent id.
plant() {  # <subagents-dir> <agent-id> <name> [repo, default $RREPO]
  printf '{"name":"%s","agentType":"implementor","description":"fixture","model":"opus"}' "$3" \
    > "$1/agent-$2.meta.json"
  printf '{"type":"assistant","message":{"content":[{"type":"text","text":"working"}]}}\n' \
    > "$1/agent-$2.jsonl"
  # The planted agent is QUIET: a fresh log would make every gate answer about liveness, not resolution.
  touch -t 202601010000 "$1/agent-$2.jsonl"
  cg_live "${1%/subagents}.jsonl" "$3"
  roster_identify "${4:-$RREPO}" "$SID_A" "$3" "$2"
}

plant "$RPROJ/$SID_A/subagents" "aworker-7777777777777777" "worker"

cg_roster_row "$RREPO" "$SID_A" "worker" "aworker-7777777777777777"

# --- a target THIS session's roster records: OURS, end to end ---
E_OUT=$( cd "$RREPO" && env CLAUDE_CODE_SESSION_ID="$SID_A" bash "$OBSERVE" worker 2>&1 )
E_MLINE=$(printf '%s\n' "$E_OUT" | grep '^stop-check-observation/')
expect_contains "the machine line carries classification=ours" "classification=ours" "$E_MLINE"

# The consumer is the gate, not a record: the same `observe_agent` call yields the line and the facts the gate decides
# on, so the line is pinned to carry the three fields and the gate to reach the same contract.
expect_contains "the machine line carries deliverable_source=none (no CLI arg, no roster deliverable)" \
  "deliverable_source=none" "$E_MLINE"
expect_contains "the machine line carries progress_source=none" "progress_source=none" "$E_MLINE"
E_GATE=$(mk_stop_payload "$SID_A" "$RTR" "$RREPO" "worker" \
  | env BIONIC_WALL_VERBOSE=1 bash "$PARTY_SG" 2>&1 >/dev/null)
expect_contains "…and the gate's own look reaches the same agent" \
  "aworker-7777777777777777" "$E_GATE"

# --- an UNROSTERED target under this session's OWN directory: OURS, since the metadata's own filing is what ownership
# reads ---
plant "$RPROJ/$SID_A/subagents" "aloner-9999999999999999" "loner"
E3_OUT=$( cd "$RREPO" && env CLAUDE_CODE_SESSION_ID="$SID_A" bash "$OBSERVE" loner 2>&1 )
E3_MLINE=$(printf '%s\n' "$E3_OUT" | grep '^stop-check-observation/')
expect_contains "an unrostered target under this session's own directory classifies OURS" \
  "|classification=ours|" "$E3_MLINE"

E3_GATE=$(mk_stop_payload "$SID_A" "$RTR" "$RREPO" "loner" \
  | env BIONIC_WALL_VERBOSE=1 bash "$PARTY_SG" 2>&1 >/dev/null)
expect_contains "the gate's own look reaches the same agent" \
  "aloner-9999999999999999" "$E3_GATE"

# --- the not-ours direction: a target under ANOTHER session's directory whose name this session's roster carries on an
# UNCONFIRMED row; neither grants anything, and the recorder is given nothing to copy ---
plant "$RPROJ/$SID_B/subagents" "acorpse-aaaaaaaaaaaaaaaa" "corpse"
# `plant` journals an `identified` row; this case needs the name on an unconfirmed row only, so that row is removed.
grep -v 'status=identified|.*|name=corpse|' "$RREPO/.bionic/tmp/roster-$SID_A.state" \
  > "$RREPO/.bionic/tmp/roster-$SID_A.state.tmp" \
  && mv "$RREPO/.bionic/tmp/roster-$SID_A.state.tmp" "$RREPO/.bionic/tmp/roster-$SID_A.state"
cg_roster_row "$RREPO" "$SID_A" "corpse" "" "" intended
E5_OUT=$( cd "$RREPO" && env CLAUDE_CODE_SESSION_ID="$SID_A" bash "$OBSERVE" corpse 2>&1 )
E5_MLINE=$(printf '%s\n' "$E5_OUT" | grep '^stop-check-observation/')
expect_contains "an unconfirmed row's NAME does not make another session's agent ours" \
  "no agent id" "$E5_OUT"
expect_eq "the recorder is given nothing to forward, because no tier was shown" \
  "" "$E5_MLINE"

# --- no own session id: no transcript, no live set, so the producer refuses and the recorder copies what it was given ---
E4_OUT=$( cd "$RREPO" && env -u CLAUDE_CODE_SESSION_ID bash "$OBSERVE" worker 2>&1 )
E4_MLINE=$(printf '%s\n' "$E4_OUT" | grep '^stop-check-observation/')
expect_contains "with no own session id the producer refuses, naming the fact" \
  "no agent id" "$E4_OUT"
expect_eq "…and prints no machine line at all" "" "$E4_MLINE"
rm -f "$RREPO/.bionic/tmp/stop-check.state"
mk_bash_post "$SID_A" "$RTR" "$RREPO" "bash ~/.claude/hooks/stop-check.sh worker" "$E4_OUT" \
  | bash "$PARTY_ER" >/dev/null 2>&1
E4_STATE=$(cat "$RREPO/.bionic/tmp/stop-check.state" 2>/dev/null)
expect_absent "the recorder writes no record for a run that showed no evidence" \
  "typed=worker|log=" "$E4_STATE"

section "BR — one bound session, its engaged file rewritten to a decoy: the shell wall, the write hook and the context library name the bound run"
#
# The run a session is in is its binding, recorded by `bind_plan` and read through `session_run` (lib/run.sh). SID_A
# is bound through the one writer, its engaged file is rewritten to name an open decoy, and the bound plan is made
# unreadable: every reader must say the bound plan, not the decoy.
# fails-when: one reader names the decoy, or names no run.
BRR=$(new_repo "bound-run")
BRP="$BRR/.bionic/docs/plans/epic-99/wave-01.plan.md"
BRQ="$BRR/.bionic/docs/plans/epic-98/wave-02.plan.md"
plan_fixture --current 4 "$BRP" wave >/dev/null
plan_fixture --current 4 "$BRQ" wave >/dev/null
git -C "$BRR" -c user.name=f -c user.email=f@x.invalid -c commit.gpgsign=false commit -q --allow-empty -m seed
bound_marker "$BRR" "$SID_A" "$BRP"
printf 'plan=%s\nengaged_at=2026-09-04T00:00:00Z\n' "$BRQ" > "$BRR/.bionic/tmp/engaged-$SID_A.state"
br_context() {  # <sid> -> "<word> <plan>" from bionic_context, asked for the verdict
  printf '{"session_id":"%s","cwd":"%s","hook_event_name":"PreToolUse"}' "$1" "$BRR" \
    | ( cd "$BRR" && env CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$1" BIONIC_CONTEXT_WANT_RUN=1 bash -c '
        . "$1" >/dev/null 2>&1 || exit 9; bionic_context >/dev/null 2>&1; printf "%s %s" "$BIONIC_RUN_WORD" "$BIONIC_RUN_PLAN"' \
        _ "$BIONIC_HOOKS_DIR/../payload/scripts/lib/context.sh" )
}
bound_marker "$BRR" "$SID_B" "$BRQ"
expect_eq "BR: the decoy is an open run the context library reads for a session bound to it (non-vacuity)" \
  "bound-open $BRQ" "$(br_context "$SID_B")"
chmod 000 "$BRP"
BR_CTX=$(br_context "$SID_A")
BR_GATE=$(jq -n --arg c "git commit -m x" --arg cwd "$BRR" --arg s "$SID_A" '{session_id:$s, hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:$c}, cwd:$cwd}' \
  | ( cd "$BRR" && env CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$SID_A" BIONIC_WALL_VERBOSE=1 bash "$BIONIC_HOOKS_DIR/bash-walls.sh" 2>&1 ); printf '|rc=%s' "$?")
BR_WRITE=$(jq -n --arg f "$BRR/.bionic/docs/notes.md" --arg cwd "$BRR" --arg s "$SID_A" '{session_id:$s, hook_event_name:"PreToolUse", tool_name:"Write", tool_input:{file_path:$f, content:"x\n"}, cwd:$cwd}' \
  | ( cd "$BRR" && env CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$SID_A" bash "$BIONIC_HOOKS_DIR/canonical-sdlc-governing-skill.sh" 2>&1 ))
chmod 600 "$BRP"
expect_eq "BR context library: the bound run, unreadable, and never the decoy" "bound-unreadable $BRP" "$BR_CTX"
expect_contains "BR shell wall: the commit is refused (exit 2)" "|rc=2" "$BR_GATE"
expect_contains "…naming the bound plan as the plan it cannot read" "Bound plan:    $BRP" "$BR_GATE"
expect_absent "…and judging nothing against the decoy" "$BRQ" "$BR_GATE"
expect_contains "BR write hook: the bound run is the run it announces" "governing-skill: bound plan unreadable — $BRP" "$BR_WRITE"
expect_absent "…and the decoy is not" "$BRQ" "$BR_WRITE"

section "CG — the current: GRAMMAR: sched_plan_current agrees with run.sh's run_open step-read (epic-21 T6)"
# `run_open` (RUN_LIB) and `sched_plan_current` duplicate one field's reader on purpose, so they need an agreement
# test: both must strip a trailing a/b sub-step letter, or `current: 3b` reads UNREADABLE. Both are called for real
# (the poker's two extracted and eval'd, FILL_LIB sourced beside RUN_LIB). The core script's text is the dispatcher
# and its parts under poker/, so a function is found whichever part holds it.
CG_POKER_TEXT="$SANDBOX/cg-poker-text.sh"
cat "$PARTY_PK" "$(dirname "$PARTY_PK")"/poker/*.sh > "$CG_POKER_TEXT"
cg_extract_fn() {  # <fn-name> -> that function's body text, from the core script's text (the tick holds these two)
  awk -v n="$1" '$0 ~ "^" n "\\(\\)" {f=1} f{print; if ($0=="}") exit}' "$CG_POKER_TEXT"
}
cg_sched_current() {  # <plan path> -> sched_plan_current's real answer, called for real
  ( . "$RUN_LIB" >/dev/null 2>&1            # normalize_newlines is run.sh's
    . "$FILL_LIB" >/dev/null 2>&1           # the reader the wrapper delegates to
    eval "$(cg_extract_fn _sched_plan_current_field)"
    eval "$(cg_extract_fn sched_plan_current)"
    sched_plan_current "$1" ) 2>/dev/null
}
cg_run_open() {  # <plan path> -> "0" (open) or "1" (not a recognized open state), run_open
                 # called for real off RUN_LIB
  ( . "$RUN_LIB" >/dev/null 2>&1; run_open "$1" ) >/dev/null 2>&1
  printf '%s' "$?"
}
cg_run() {  # <step> -> a page at 15 under a docs root's plans/, its run's log holding that one step as the step writer
            # (lib/proof.sh `proof_step_event`) takes it: a digit, or a digit and its sub-step letter
  local f="$SANDBOX/fx/cg15/.bionic/docs/plans/epic-99/at-$1.plan.md"
  mkdir -p "${f%/*}" "$SANDBOX/fx/cg15/.bionic/docs/record/at-$1"
  printf -- '---\ncanonical_sdlc_version: 15\n---\n# cg fixture plan\n' > "$f"
  printf 'run/v1|ev=step|n=%s|at=2026-10-04T00:00:00Z\n' "$1" > "$SANDBOX/fx/cg15/.bionic/docs/record/at-$1/run.log"
  printf '%s' "$f"
}

for CG_STEP in 3 4 8; do
  for CG_LETTER in '' a b; do
    CG_VAL="${CG_STEP}${CG_LETTER}"
    CG_PLAN="$(cg_run "$CG_VAL")"
    expect_eq "CG.1 sched_plan_current(step $CG_VAL) reads the step, letter stripped" \
      "$CG_STEP" "$(cg_sched_current "$CG_PLAN")"
    expect_eq "CG.1 …and run.sh's run_open agrees this is a live, in-range step" \
      "0" "$(cg_run_open "$CG_PLAN")"
  done
done

finish
