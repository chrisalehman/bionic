#!/bin/bash
# tests/execution-recorder.test.sh — hooks/execution-recorder.sh, one script with two PostToolUse arms: Bash (the
# observation arm) and Agent (the roster arm, which completes the `intended` row a dispatch wrote at launch with the
# spawned agent's full id). Hermetic: every payload is crafted and piped into the script; nothing touches the
# installed hooks or writes outside a mktemp'd sandbox.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/swept-marker.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"

HERE="${BIONIC_HOOKS_DIR}"
REC="$HERE/execution-recorder.sh"

# `cd … && pwd` normalizes the path: $TMPDIR carries a trailing slash on macOS that would slugify differently.
SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/exec-recorder-test.XXXXXX")" && pwd)"
trap 'rm -rf "$SANDBOX"' EXIT


# fixtures. The payload builders derive from payloads captured live on CLI 2.1.222 (PostToolUse|Agent: the background
# dispatch this repo uses; the synchronous shape differs only in its response and is the `status: completed` row).
# Session ids, agent ids, plan text, repo contents and the forgery rows' stdout bodies are synthesized.

SID_A="6c85684c-9588-45a0-bd26-e8c46956c94f"
SID_B="11111111-2222-3333-4444-555555555555"

mk_agent_post() {  # <sid> <transcript> <cwd> <name> <agentId> <tool_use_id>
  jq -n --arg s "$1" --arg t "$2" --arg c "$3" --arg n "$4" --arg a "$5" --arg u "$6" \
    '{session_id:$s, transcript_path:$t, cwd:$c,
      prompt_id:"33f36a9c-ad3b-4bb4-afbd-325a18e62a9e",
      permission_mode:"bypassPermissions", effort:{level:"high"},
      hook_event_name:"PostToolUse", tool_name:"Agent",
      tool_input:{description:"a dispatch", prompt:"go",
                  subagent_type:"implementor", run_in_background:true, name:$n},
      tool_response:{isAsync:true, status:"async_launched", agentId:$a,
                     description:"a dispatch", resolvedModel:"claude-sonnet-5",
                     prompt:"go", outputFile:"/tmp/tasks/\($a).output",
                     canReadOutputFile:true},
      tool_use_id:$u, duration_ms:6}'
}

REC_OUT=""; REC_ERR=""; REC_ST=0
# The environment agrees with the payload, for the reason tests/landing-gate.test.sh's run_gate gives.
run_rec() {  # <payload-json>
  local _sid; _sid=$(printf '%s' "$1" | jq -r '.session_id // ""' 2>/dev/null) || _sid=""
  REC_OUT=$(printf '%s' "$1" | env CLAUDE_CODE_SESSION_ID="$_sid" bash "$REC" 2>"$SANDBOX/.err"); REC_ST=$?
  return 0
}

# make_world <name> <active-wave:yes|no> — echoes "<repo>|<transcript>|<subagents>|<config-dir>"
make_world() {
  local name="$1" wave="$2"
  local home="$SANDBOX/$name/home" repo="$SANDBOX/$name/repo"
  local proj="$home/.claude/projects/p-$name"
  mkdir -p "$repo" "$proj/$SID_A/subagents" "$proj/$SID_B/subagents"
  : > "$proj/$SID_A.jsonl"
  : > "$proj/$SID_B.jsonl"
  git -C "$repo" init -q 2>/dev/null
  echo seed > "$repo/README.md"
  git -C "$repo" add README.md
  git -C "$repo" commit -qm seed 2>/dev/null
  if [ "$wave" = "yes" ]; then
    mkdir -p "$repo/.bionic/tmp"
    : > "$repo/.bionic/tmp/engaged-$SID_A.state"
    : > "$repo/.bionic/tmp/engaged-$SID_B.state"
    plan_fixture "$repo/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md" wave >/dev/null
  fi
  printf '%s|%s|%s|%s\n' "$repo" "$proj/$SID_A.jsonl" "$proj/$SID_A/subagents" "$home/.claude"
}

STATE_REL=".bionic/tmp/stop-check.state"

section "Section 6: the roster arm — intended → confirmed (AC-1, confirmation half)"

TUID="toolu_01QhBXwHyZfMQNmS571fqmg8"
NEW_AID="a26bd30bf8616411b"

# The intended row exactly as hooks/dispatch-preflight.sh writes it (roster-state/v1).
seed_roster() {  # <repo> <sid> <name> <tool_use_id>
  local repo="$1" sid="$2" name="$3" tuid="$4"
  mkdir -p "$repo/.bionic/tmp"
  {
    roster_header
    roster_row_fixture status=intended session="$sid" name="$name" agent_id= \
      launched_at=2026-08-05T12:00:00Z model= deliverable=.bionic/docs/record/w99.txt \
      duration='~25 minutes.' progress=.bionic/tmp/w99.progress tool_use_id="$tuid"
  } > "$repo/.bionic/tmp/roster-${sid}.state"
}

IFS='|' read -r R_REPO R_TR R_SUB R_CFG <<< "$(make_world roster yes)"
seed_roster "$R_REPO" "$SID_A" "w99-impl" "$TUID"
ROSTER="$R_REPO/.bionic/tmp/roster-${SID_A}.state"

run_rec "$(mk_agent_post "$SID_A" "$R_TR" "$R_REPO" "w99-impl" "$NEW_AID" "$TUID")"
CONFIRMED=$(grep 'status=confirmed' "$ROSTER" 2>/dev/null)
expect_contains "the row flips to confirmed" "status=confirmed" "$CONFIRMED"
expect_contains "the row gains the full agent id from the tool response" \
  "agent_id=$NEW_AID" "$CONFIRMED"
expect_contains "the completed row still names the agent" "name=w99-impl" "$CONFIRMED"
expect_contains "the completed row keeps the launch timestamp" \
  "launched_at=2026-08-05T12:00:00Z" "$CONFIRMED"
expect_contains "the completed row keeps the contract state the brief carried" \
  "deliverable=.bionic/docs/record/w99.txt" "$CONFIRMED"
expect_contains "the completed row keeps the correlation key" "tool_use_id=$TUID" "$CONFIRMED"
# The async shape carries no addressing id, so the completed row gains no `teammate_id` field.

# The name comes off the dispatch itself: `tool_input.name` is the one place the harness spells it, beside the agent
# id, and `agent_type` carries the subagent type, never the name.
IFS='|' read -r RN_REPO RN_TR RN_SUB RN_CFG <<< "$(make_world rostername yes)"
seed_roster "$RN_REPO" "$SID_A" "stale-name" "$TUID"
RN_ROSTER="$RN_REPO/.bionic/tmp/roster-${SID_A}.state"
run_rec "$(mk_agent_post "$SID_A" "$RN_TR" "$RN_REPO" "dispatch-name" "$NEW_AID" "$TUID")"
RN_CONFIRMED=$(grep 'status=confirmed' "$RN_ROSTER" 2>/dev/null)
expect_contains "the confirmed row takes its name from tool_input.name" \
  "|name=dispatch-name|" "$RN_CONFIRMED"
expect_contains "…beside the agent id from the same payload" \
  "agent_id=$NEW_AID" "$RN_CONFIRMED"

# An unnamed dispatch has no `tool_input.name`: the launch row's own empty name must survive an empty read.
IFS='|' read -r RU_REPO RU_TR RU_SUB RU_CFG <<< "$(make_world rosterunnamed yes)"
seed_roster "$RU_REPO" "$SID_A" "" "$TUID"
RU_ROSTER="$RU_REPO/.bionic/tmp/roster-${SID_A}.state"
run_rec "$(jq -n --arg s "$SID_A" --arg t "$RU_TR" --arg c "$RU_REPO" --arg u "$TUID" \
  --arg a "$NEW_AID" \
  '{session_id:$s, transcript_path:$t, cwd:$c, permission_mode:"bypassPermissions",
    effort:{level:"high"}, hook_event_name:"PostToolUse", tool_name:"Agent",
    tool_input:{description:"a dispatch", prompt:"go", subagent_type:"implementor",
                run_in_background:true},
    tool_response:{isAsync:true, status:"async_launched", agentId:$a,
                   description:"a dispatch", resolvedModel:"claude-sonnet-5"},
    tool_use_id:$u, duration_ms:6}')"
expect_contains "…and is confirmed by its id, with the name left empty" \
  "|name=|" "$(grep 'status=confirmed' "$RU_ROSTER" 2>/dev/null)"
expect_contains "…which is the row the landing sweep joins on" \
  "agent_id=$NEW_AID" "$(grep 'status=confirmed' "$RU_ROSTER" 2>/dev/null)"

# The synchronous dispatch shape: a different tool_response, the same agentId key.
IFS='|' read -r RS_REPO RS_TR RS_SUB RS_CFG <<< "$(make_world rostersync yes)"
seed_roster "$RS_REPO" "$SID_A" "sync-child" "$TUID"
run_rec "$(jq -n --arg s "$SID_A" --arg t "$RS_TR" --arg c "$RS_REPO" --arg u "$TUID" \
  '{session_id:$s, transcript_path:$t, cwd:$c, permission_mode:"bypassPermissions",
    effort:{level:"high"}, hook_event_name:"PostToolUse", tool_name:"Agent",
    tool_input:{description:"probe child", prompt:"go", subagent_type:"general-purpose",
                run_in_background:false},
    tool_response:{status:"completed", prompt:"go", agentId:"a6bc0caf11962bbb6",
                   agentType:"general-purpose", content:[{type:"text",text:"DONE"}],
                   resolvedModel:"claude-sonnet-5", totalDurationMs:4791},
    tool_use_id:$u, duration_ms:4795}')"
expect_contains "a synchronous dispatch confirms the same way (capture D shape)" \
  "agent_id=a6bc0caf11962bbb6" "$(grep 'status=confirmed' "$RS_REPO/.bionic/tmp/roster-${SID_A}.state")"

# A launch is one event in the run's log and the dispatch wall writes it (lib/roster.sh `roster_dispatch_event`); the
# recorder appends no second dispatch line. The plan's bytes stand across the confirmation.
# er_dispatch_event <repo> <sid> <row line> — the wall's dispatch event, written as `roster_dispatch_event` does, from
# the source checkout's library; BIONIC_ROOT is the fixture repo.
er_dispatch_event() {
  local lib="$BIONIC_SCRIPTS_DIR/payload/scripts/lib"
  ( . "$lib/fields.sh"; eval "$(sed -n '/^roster_dispatch_event() {/,/^}/p' "$lib/roster.sh")"
    BIONIC_ROOT="$1" BIONIC_SID="$2" _RULING_LIB_DIR="$lib"; roster_dispatch_event "$3" )
}
er_dispatch_count() { grep -c '^run/v1|ev=dispatch|' "$(run_log "$1/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md")" 2>/dev/null; }
IFS='|' read -r RD_REPO RD_TR RD_SUB RD_CFG <<< "$(make_world rosterdispatch yes)"
RD_PLAN="$(plan_fixture "$RD_REPO/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md" wave \
  "| T1 | 4 | build | the build | — | — | — | 30 | REQ-1 | .bionic/docs/record/wave-01-test/T1.md | — | — | pending |")"
printf 'plan=%s\n' "$RD_PLAN" > "$RD_REPO/.bionic/tmp/engaged-$SID_A.state"
RD_BRIEF=.bionic/docs/record/wave-01-test/briefs/w99-T1.md
mkdir -p "$RD_REPO/${RD_BRIEF%/*}"; printf 'the brief\n' > "$RD_REPO/$RD_BRIEF"
{ roster_header; roster_row_fixture status=intended session="$SID_A" name=w99-T1 agent_id= row=T1 \
    brief="$RD_BRIEF" brief_sum=5e1f tool_use_id="$TUID"; } > "$RD_REPO/.bionic/tmp/roster-${SID_A}.state"
er_dispatch_event "$RD_REPO" "$SID_A" "status=intended|row=T1|name=w99-T1|brief=$RD_BRIEF|brief_sum=5e1f|tool_use_id=$TUID|plan=$RD_PLAN"
RD_SUM="$(shasum < "$RD_PLAN")"
RD_BEFORE="$(er_dispatch_count "$RD_REPO")"
run_rec "$(mk_agent_post "$SID_A" "$RD_TR" "$RD_REPO" "w99-T1" "$NEW_AID" "$TUID")"
expect_eq "the wall wrote one dispatch event, and the recorder confirming the launch appends no second" "1 1" \
  "$RD_BEFORE $(er_dispatch_count "$RD_REPO")"
expect_contains "…and the launch is confirmed, by the id off the dispatch payload" "agent_id=$NEW_AID" \
  "$(grep 'status=confirmed' "$RD_REPO/.bionic/tmp/roster-${SID_A}.state")"
expect_eq "…and the plan is not written" "$RD_SUM" "$(shasum < "$RD_PLAN")"

# The cut-off wall: a wall the host cut off after it recorded the launch leaves a `launching` row and its dispatch
# event, no intended line. The recorder writes the intended line first, then confirms, and appends no dispatch event.
IFS='|' read -r RK_REPO RK_TR RK_SUB RK_CFG <<< "$(make_world rostercutoff yes)"
RK_PLAN="$(plan_fixture "$RK_REPO/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md" wave \
  "| T1 | 4 | build | the build | — | — | — | 30 | REQ-1 | .bionic/docs/record/wave-01-test/T1.md | — | — | pending |")"
printf 'plan=%s\n' "$RK_PLAN" > "$RK_REPO/.bionic/tmp/engaged-$SID_A.state"
RK_BRIEF=.bionic/docs/record/wave-01-test/briefs/w99-T1.md
mkdir -p "$RK_REPO/${RK_BRIEF%/*}"; printf 'the brief\n' > "$RK_REPO/$RK_BRIEF"
{ roster_header; roster_row_fixture status=launching session="$SID_A" name=w99-T1 agent_id= row=T1 \
    brief="$RK_BRIEF" brief_sum=5e1f tool_use_id="$TUID"; } > "$RK_REPO/.bionic/tmp/roster-${SID_A}.state"
er_dispatch_event "$RK_REPO" "$SID_A" "status=launching|row=T1|name=w99-T1|brief=$RK_BRIEF|brief_sum=5e1f|tool_use_id=$TUID|plan=$RK_PLAN"
run_rec "$(mk_agent_post "$SID_A" "$RK_TR" "$RK_REPO" "w99-T1" "$NEW_AID" "$TUID")"
RK_ROSTER="$RK_REPO/.bionic/tmp/roster-${SID_A}.state"
expect_contains "a launching row with no intended line is confirmed: the recorder writes the intended line first" \
  "|status=intended|" "$(cat "$RK_ROSTER")"
expect_contains "…then confirms it, by the id off the dispatch payload" "agent_id=$NEW_AID" \
  "$(grep 'status=confirmed' "$RK_ROSTER")"
RK_LOG="$(grep '^run/v1|ev=dispatch|' "$(run_log "$RK_PLAN")" | tail -1)"
expect_eq "the wall's one dispatch event names the row, the agent, the brief's path and its sum" "T1 w99-T1 $RK_BRIEF 5e1f" \
  "$(for k in row name brief sum; do printf '%s\n' "$RK_LOG" | tr '|' '\n' | sed -n "s/^$k=//p"; done | tr '\n' ' ' | sed 's/ $//')"
expect_eq "…and the recorder confirming it appended no second dispatch event" "1" "$(er_dispatch_count "$RK_REPO")"

# ---------- the TEAMMATE payload shape ----------
# Transcribed field for field from a PostToolUse|Agent payload captured live on CLI 2.1.226 with
# CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1; only the session id, transcript, cwd, name and tool_use_id are re-pointed.
# The payload spells the id `agent_id` where the recorder looked for `agentId`, and the two ids differ: this one is
# the addressing form `probemate@session-3b51bef0`, later payloads carry the transcript form in top-level `agent_id`.
# The addressing id lands in its own field and `agent_id=` stays empty, so a confirmed row never carries a
# wrong-namespace id.
mk_agent_post_teammate() {  # <sid> <transcript> <cwd> <name> <addressing-id> <tool_use_id>
  jq -n --arg s "$1" --arg t "$2" --arg c "$3" --arg n "$4" --arg a "$5" --arg u "$6" \
    '{session_id:$s, transcript_path:$t, cwd:$c,
      prompt_id:"95b0701b-7814-42ca-a26f-58123e667f9a",
      permission_mode:"bypassPermissions", effort:{level:"high"},
      hook_event_name:"PostToolUse", tool_name:"Agent",
      tool_input:{description:"Run marker echo command",
                  prompt:"run the bash command echo MARKER_TM_R5 then reply DONE",
                  subagent_type:"general-purpose", run_in_background:true, name:$n},
      tool_response:{status:"teammate_spawned",
                     prompt:"run the bash command echo MARKER_TM_R5 then reply DONE",
                     teammate_id:$a, agent_id:$a, agent_type:"general-purpose",
                     model:"claude-opus-5", name:$n, color:"blue",
                     tmux_session_name:"in-process", tmux_window_name:"in-process",
                     tmux_pane_id:"in-process", team_name:"session-3b51bef0",
                     is_splitpane:false, plan_mode_required:false},
      tool_use_id:$u, duration_ms:9}'
}

IFS='|' read -r RT_REPO RT_TR RT_SUB RT_CFG <<< "$(make_world rosterteam yes)"
seed_roster "$RT_REPO" "$SID_A" "probemate" "$TUID"
RT_ROSTER="$RT_REPO/.bionic/tmp/roster-${SID_A}.state"
TEAM_ID="probemate@session-3b51bef0"

run_rec "$(mk_agent_post_teammate "$SID_A" "$RT_TR" "$RT_REPO" "probemate" "$TEAM_ID" "$TUID")"
RT_CONFIRMED=$(grep 'status=confirmed' "$RT_ROSTER" 2>/dev/null)
expect_contains "the teammate payload completes the row to confirmed" \
  "status=confirmed" "$RT_CONFIRMED"
expect_contains "the addressing id is recorded in its own teammate_id field" \
  "teammate_id=$TEAM_ID" "$RT_CONFIRMED"
# The `@` needs saying: an over-eager sanitizer would truncate the id at the separator that makes it addressable.
expect_contains "the addressing form survives the sanitizer intact" \
  "@session-3b51bef0" "$RT_CONFIRMED"
expect_contains "agent_id stays EMPTY — a confirmed row never carries a wrong-namespace id" \
  "|agent_id=|" "$RT_CONFIRMED"
expect_contains "the completed teammate row still names the agent" "name=probemate" "$RT_CONFIRMED"
expect_contains "the completed teammate row keeps the contract state" \
  "deliverable=.bionic/docs/record/w99.txt" "$RT_CONFIRMED"
expect_contains "the completed teammate row keeps the correlation key" \
  "tool_use_id=$TUID" "$RT_CONFIRMED"

# A row never confirmed is left as is: that absence is the signal, nothing is fabricated in its place.
IFS='|' read -r RN_REPO RN_TR RN_SUB RN_CFG <<< "$(make_world rosternone yes)"
seed_roster "$RN_REPO" "$SID_A" "never-born" "$TUID"
RN_ROSTER="$RN_REPO/.bionic/tmp/roster-${SID_A}.state"

run_rec "$(mk_agent_post "$SID_A" "$RN_TR" "$RN_REPO" "other" "$NEW_AID" "toolu_SOMEOTHERCALL")"

run_rec "$(jq -n --arg s "$SID_A" --arg t "$RN_TR" --arg c "$RN_REPO" --arg u "$TUID" \
  '{session_id:$s, transcript_path:$t, cwd:$c, hook_event_name:"PostToolUse",
    tool_name:"Agent", tool_input:{description:"d", prompt:"go"},
    tool_response:{status:"error", error:"spawn failed"}, tool_use_id:$u}')"

# The roster is per-session: another session's confirmation never completes this session's row.
run_rec "$(mk_agent_post "$SID_B" "$RN_TR" "$RN_REPO" "never-born" "$NEW_AID" "$TUID")"

IFS='|' read -r RX_REPO RX_TR RX_SUB RX_CFG <<< "$(make_world rosterabsent yes)"
run_rec "$(mk_agent_post "$SID_A" "$RX_TR" "$RX_REPO" "orphan" "$NEW_AID" "$TUID")"

section "Section 7: hostile repo (AC-8, TDD §8, checklist A2/A3)"

# Every level of the write path is replanted (predictable temp names and symlink-following writes were an arbitrary
# file overwrite). The control world comes first: each assertion here is an absence, and an absence over a drive that
# resolved nothing is silence; it has to record, or none of the refusals mean anything.
#
# The state directory and the roster file are the two levels this script still writes. A repo that points `.bionic/tmp`
# at a directory outside itself must not have a confirmation row appended there.
IFS='|' read -r S2_REPO S2_TR S2_SUB S2_CFG <<< "$(make_world sec2 yes)"
OUTSIDE_DIR="$SANDBOX/sec2-outside-dir"
mkdir -p "$OUTSIDE_DIR"
seed_roster "$SANDBOX/sec2-seed" "$SID_A" "w99-impl" "$TUID"
cp "$SANDBOX/sec2-seed/.bionic/tmp/roster-${SID_A}.state" "$OUTSIDE_DIR/roster-${SID_A}.state"
: > "$OUTSIDE_DIR/engaged-$SID_A.state"
OUTSIDE_BEFORE="$(cat "$OUTSIDE_DIR/roster-${SID_A}.state")"
rm -rf "$S2_REPO/.bionic/tmp"
ln -s "$OUTSIDE_DIR" "$S2_REPO/.bionic/tmp"
run_rec "$(mk_agent_post "$SID_A" "$S2_TR" "$S2_REPO" "w99-impl" "$NEW_AID" "$TUID")"
expect_eq "a symlinked state DIRECTORY is not written through — the roster outside keeps its bytes" \
  "$OUTSIDE_BEFORE" "$(cat "$OUTSIDE_DIR/roster-${SID_A}.state" 2>/dev/null)"
expect_status "…and the arm still exits 0 rather than failing loudly" "0" "$REC_ST"

# A symlinked roster is never appended through.
# The file outside is a plausible roster: the victim is seeded with the very `intended` row this payload confirms, so
# "not appended through" is a claim about the guard, not the join.
IFS='|' read -r S3_REPO S3_TR S3_SUB S3_CFG <<< "$(make_world sec3 yes)"
mkdir -p "$S3_REPO/.bionic/tmp" "$SANDBOX/sec3-victim-seed"
seed_roster "$SANDBOX/sec3-victim-seed" "$SID_A" "w99-impl" "$TUID"
ROSTER_VICTIM="$SANDBOX/sec3-victim-seed/.bionic/tmp/roster-${SID_A}.state"
ROSTER_VICTIM_BEFORE="$(cat "$ROSTER_VICTIM")"
ln -s "$ROSTER_VICTIM" "$S3_REPO/.bionic/tmp/roster-${SID_A}.state"
run_rec "$(mk_agent_post "$SID_A" "$S3_TR" "$S3_REPO" "w99-impl" "$NEW_AID" "$TUID")"
expect_eq "a symlinked ROSTER is not appended through — the file outside keeps its bytes" \
  "$ROSTER_VICTIM_BEFORE" "$(cat "$ROSTER_VICTIM" 2>/dev/null)"
expect_absent "…so no confirmation row reaches it" "status=confirmed" "$(cat "$ROSTER_VICTIM" 2>/dev/null)"
expect_status "…and the roster arm still exits 0 rather than failing loudly" "0" "$REC_ST"

# The control: the same payload against a real roster file writes the row.
IFS='|' read -r S3OK_REPO S3OK_TR S3OK_SUB S3OK_CFG <<< "$(make_world sec3ok yes)"
seed_roster "$S3OK_REPO" "$SID_A" "w99-impl" "$TUID"
run_rec "$(mk_agent_post "$SID_A" "$S3OK_TR" "$S3OK_REPO" "w99-impl" "$NEW_AID" "$TUID")"
expect_contains "the control: a REAL roster does get the confirmation row appended" \
  "status=confirmed" "$(cat "$S3OK_REPO/.bionic/tmp/roster-${SID_A}.state" 2>/dev/null)"


section "Section 8: it never blocks, whatever happens (PostToolUse invariant)"
# PostToolUse cannot block, so every path must exit 0.


# Malformed payloads must be inert, not fatal: the exit status IS the invariant.
for bad_payload in \
  '{}' \
  '{"tool_name":"Bash"}' \
  '{"tool_name":"Bash","tool_response":"error: command failed"}' \
  '{"tool_name":"Agent","tool_response":{}}' \
  'not json at all'
do
  run_rec "$bad_payload"
  expect_status "a malformed payload is inert, not fatal: $bad_payload" "0" "$REC_ST"
  expect_empty "…and it blocks nothing on stdout either: $bad_payload" "$REC_OUT"
done

section "Section 9: six-axis review remediations (S-1 sanitizer parity, S-2 log existence, P roster bound)"
# The writer, hooks/dispatch-preflight.sh's sanitize(), translates `\n\r\t|` and control characters out of every
# value; a newline would split one record across two physical lines, so parity with the writer is the fix.

IFS='|' read -r S1_REPO S1_TR S1_SUB S1_CFG <<< "$(make_world sanparity yes)"
seed_roster "$S1_REPO" "$SID_A" "w99-impl" "$TUID"
S1_ROSTER="$S1_REPO/.bionic/tmp/roster-${SID_A}.state"
# No pipe of its own: the schema-shaped tail comes from the real row's remaining fields.
S1_EVIL="aevil-3333333333333333
${ROSTER_ROW_SCHEMA}"
run_rec "$(mk_agent_post "$SID_A" "$S1_TR" "$S1_REPO" "w99-impl" "$S1_EVIL" "$TUID")"
expect_contains "…the id is normalized into the row instead, as the writer would" \
  "agent_id=aevil-3333333333333333 ${ROSTER_ROW_SCHEMA}|" "$(cat "$S1_ROSTER" 2>/dev/null)"


# P (performance). This arm rescans the whole roster on every dispatch; the cost was 9260 ms at 3000 rows against the
# 10 s hook timeout. The fix is the prefilter, not a cap: a cap evicted by recency and disarmed the staleness wall for
# live agents. Pinned here: the ledger is never truncated, and the scan stays cheap.
#
# Haystacks stay row-scoped: `expect_contains` is `printf | grep -qF` under pipefail, and on a multi-megabyte haystack
# grep exits first and printf takes SIGPIPE, a false FAIL.
IFS='|' read -r PR_REPO PR_TR PR_SUB PR_CFG <<< "$(make_world rosterbound yes)"
seed_roster "$PR_REPO" "$SID_A" "w99-impl" "$TUID"
PR_ROSTER="$PR_REPO/.bionic/tmp/roster-${SID_A}.state"
# A second, still running agent whose brief declared a progress path: the oldest row after the seed.
roster_row_fixture status=intended session="$SID_A" name=live-one agent_id= \
  launched_at=2026-08-05T12:00:00Z model= progress=.bionic/tmp/live-one.progress \
  cadence='~6m.' tool_use_id=toolu_LIVEONE >> "$PR_ROSTER"
{
  _i=0
  while [ "$_i" -lt 3000 ]; do
    roster_row_fixture status=confirmed session="$SID_A" name="old-$_i" \
      agent_id="aold-$_i" launched_at=2026-08-05T00:00:00Z tool_use_id="toolu_OLD$_i"
    _i=$((_i + 1))
  done
} >> "$PR_ROSTER"
PR_BEFORE=$(grep -c "^${ROSTER_ROW_SCHEMA}|" "$PR_ROSTER" 2>/dev/null || echo 0)

# Whole seconds, deliberately: `date +%s` is on every platform, and the budget separates 0.1 s from 9.3 s.
PR_T0=$(date -u +%s)
run_rec "$(mk_agent_post "$SID_A" "$PR_TR" "$PR_REPO" "w99-impl" "$NEW_AID" "$TUID")"
PR_ELAPSED=$(( $(date -u +%s) - PR_T0 ))
if [ "$PR_ELAPSED" -lt 5 ]; then
  :
else
  no "one completion against a 3000-row roster stays inside the hook timeout" \
     "took ${PR_ELAPSED}s — the per-row prefilter is not doing its job"
fi

expect_eq "the ledger is NOT truncated: the completion is a pure append" \
  "$((PR_BEFORE + 1))" "$(grep -c "^${ROSTER_ROW_SCHEMA}|" "$PR_ROSTER" 2>/dev/null || echo 0)"
expect_contains "the row this event confirmed is appended" \
  "agent_id=$NEW_AID" "$(grep 'status=confirmed|.*name=w99-impl|' "$PR_ROSTER" 2>/dev/null)"
PR_LIVE=$(grep 'name=live-one|' "$PR_ROSTER" 2>/dev/null)
# A roster under the bound is append-only: the intended row stays where the launch put it.


section "§INSTRUCTIONS: a standing instruction rides every agent's start, bionic or not, and resume prints the same line; a lift on the person's words drops it (REQ-6 AC-6.2, AC-6.4)"
# fails-when: the instruction lines go only to a bionic:* start; resume prints none, or another line than the push; a
# lifted one is still pushed; a lift on words nobody typed drops one; over the push's size the instructions are pushed
# whole or the terms cut, in place of the reader's question.
. "$(dirname "$0")/lib/bound-marker.sh"
IFS='|' read -r IN_REPO IN_TR IN_SUB IN_CFG <<< "$(make_world instruct yes)"
IN_PLAN="$IN_REPO/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md"
bound_marker "$IN_REPO" "$SID_A" "$IN_PLAN" >/dev/null 2>&1
IN_TX="$IN_CFG/projects/$(bash -c '. "$1/detect.sh" >/dev/null 2>&1; project_slug "$2"' _ "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib" "$IN_REPO")/$SID_A.jsonl"
mkdir -p "${IN_TX%/*}"; cat "${BIONIC_SCRIPTS_DIR}/tests/fixtures/transcript-move/frame.jsonl" > "$IN_TX"
printf 'root=%s\nstarted=2026-10-14T00:00:00Z\ncwd=%s\n' "${HERE%/*}" "$IN_REPO" > "$IN_REPO/.bionic/tmp/loaded-$SID_A.state"
IN_M=0  # each typed message its own id, as the CLI gives one: an act's door tells a used message by it
in_typed() { IN_M=$((IN_M + 1)); jq -c --arg t "$1" --arg u "$(printf 'e0000000-0000-4000-8000-%012d' "$IN_M")" '.message.content = $t | .uuid = $u' "${BIONIC_SCRIPTS_DIR}/tests/fixtures/transcript-move/typed.jsonl" >> "$IN_TX"; }
in_poke() { IN_OUT="$(cd "$IN_REPO" && env CLAUDE_CONFIG_DIR="$IN_CFG" CLAUDE_CODE_SESSION_ID="$SID_A" CLAUDE_PROJECT_DIR= bash "$HERE/session-poker.sh" "$@" 2>&1)"; IN_RC=$?; }
IN_N=0
in_start() {  # <agent_type> -> the additionalContext the start is pushed
  IN_N=$((IN_N + 1))
  jq -n --arg s "$SID_A" --arg c "$IN_REPO" --arg t "$1" --arg a "a-instruct-$IN_N" \
    '{session_id:$s, transcript_path:"/irrelevant.jsonl", cwd:$c, agent_id:$a, agent_type:$t, hook_event_name:"SubagentStart"}' \
    | ( cd "$IN_REPO" && env CLAUDE_CONFIG_DIR="$IN_CFG" CLAUDE_CODE_SESSION_ID="$SID_A" CLAUDE_PROJECT_DIR= bash "$REC" 2>/dev/null ) \
    | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null
}
IN_HF="$IN_REPO/.bionic/handoffs/handoff.md"; mkdir -p "${IN_HF%/*}"
printf 'bionic-handoff/v1\nresume point: Step 4, the build in flight\nwritten: 2026-10-06 2:00 PM PDT\nplan: %s\nworking branch: wave/01-test\n' \
  "${IN_PLAN#"$IN_REPO"/}" > "$IN_HF"
in_resume() { in_poke resume "$IN_HF"; printf '%s\n' "$IN_OUT" | /usr/bin/grep '^instruction'; }
IN_W1='push as the named account only'; IN_W2='keep each reply under ten lines'
in_typed "$IN_W1"; in_poke instruct
expect_eq "IN-0a words with no \"instruction:\" before them give nothing (exit 1), and the question quotes them" "1|1" \
  "$IN_RC|$(printf '%s\n' "$IN_OUT" | /usr/bin/grep -c "Ask them: Record \"$IN_W1\" as a standing instruction")"
in_typed "instruction: $IN_W1"; in_poke instruct; IN_G="$IN_RC"; in_typed "instruction: $IN_W2"; in_poke instruct
expect_eq "IN-0 precondition: I1 and I2 are given, each on the person's latest message (exit 0 and 0)" "0|0" "$IN_G|$IN_RC"
IN_L1="instruction: I1 — $IN_W1"; IN_L2="instruction: I2 — $IN_W2"
IN_RS="$(in_start bionic:researcher)"
expect_contains "IN-1 a bionic:researcher start is pushed the survival terms…" "SURVIVAL-BEGIN" "$IN_RS"
expect_eq "IN-1b …and the I1 line, once" "1" "$(printf '%s\n' "$IN_RS" | /usr/bin/grep -cxF -- "$IN_L1")"
IN_GP="$(in_start general-purpose)"
expect_eq "IN-2 a general-purpose start is pushed the I1 line too" "1" "$(printf '%s\n' "$IN_GP" | /usr/bin/grep -cxF -- "$IN_L1")"
expect_absent "IN-2b …with no survival terms, which stay bionic:*'s (IN-1 read the terms through the same reader)" "SURVIVAL-BEGIN" "$IN_GP"
IN_RL="$(in_resume)"
expect_eq "IN-3 resume prints the instruction lines the push carries, in order" "$IN_L1
$IN_L2" "$IN_RL"
in_typed 'lift I1'; in_poke instruct lift I1
expect_eq "IN-4 instruct lift I1 on the person's latest message exits 0" "0" "$IN_RC"
IN_RS="$(in_start bionic:researcher)"; IN_GP="$(in_start general-purpose)"; IN_RL="$(in_resume)"
expect_eq "IN-4b …and the next pushes and resume lack I1 and still carry I2" "0|1|0|1|$IN_L2" \
  "$(printf '%s\n' "$IN_RS" | /usr/bin/grep -cxF -- "$IN_L1")|$(printf '%s\n' "$IN_RS" | /usr/bin/grep -cxF -- "$IN_L2")|$(printf '%s\n' "$IN_GP" | /usr/bin/grep -cxF -- "$IN_L1")|$(printf '%s\n' "$IN_GP" | /usr/bin/grep -cxF -- "$IN_L2")|$IN_RL"
in_poke instruct lift I2 'words nobody typed'
IN_GP="$(in_start general-purpose)"
expect_eq "IN-5 a lift passed words is the usage error (exit 2), and I2 is still pushed" "2|1" \
  "$IN_RC|$(printf '%s\n' "$IN_GP" | /usr/bin/grep -cxF -- "$IN_L2")"
IN_W3="the long rule:$(printf ' every word of this stays as typed%.0s' $(seq 1 120))"
in_typed "instruction: $IN_W3"; in_poke instruct
IN_RS="$(in_start bionic:researcher)"
expect_eq "IN-6 past the push's size (I3 given, exit 0), the start keeps the terms and names the reader's question in place of the lines" "0|1|1|0" \
  "$IN_RC|$(printf '%s\n' "$IN_RS" | /usr/bin/grep -c 'SURVIVAL-BEGIN')|$(printf '%s\n' "$IN_RS" | /usr/bin/grep -c 'reader.sh .* instructions')|$(printf '%s\n' "$IN_RS" | /usr/bin/grep -c 'the long rule: every word')"

section "§SCRATCH-HOME: a scratch directory lies under the temporary folder, outside every .bionic/"
IFS='|' read -r R _ <<< "$(make_world sh yes)"; L="$SANDBOX/l"; mkdir -p "$L/x"; ln -s x "$L/bionic-scratch-$UID"
sh_go() {  # <tmpdir> <name> -> the scratch line
  roster_row_fixture session="$SID_A" name="$2" agent_id="a$2" subagent_type=bionic:researcher >> "$R/.bionic/tmp/roster-$SID_A.state"
  jq -n --arg s "$SID_A" --arg a "a$2" '{session_id:$s,agent_id:$a,agent_type:"bionic:researcher",hook_event_name:"SubagentStart"}' \
    | ( cd "$R" && TMPDIR="$1" CLAUDE_CODE_SESSION_ID="$SID_A" bash "$REC" 2>"$SANDBOX/e" ) | jq -r .hookSpecificOutput.additionalContext | /usr/bin/grep -o "is .*/ "
}
D="$(sh_go "$SANDBOX/t" n)"; D="${D#is }"; D="${D% }"
expect_eq "SH-1 the line names an existing directory under TMPDIR, no .bionic/" "$SANDBOX/t/bionic-scratch-$UID/$SID_A/n/|1" "$D|$([ -d "$D" ] && echo 1)"
expect_eq "SH-2 a symlinked scratch home leaves the line out and logs it" "|1" "$(sh_go "$L" m)|$(/usr/bin/grep -c 'could not be made' "$SANDBOX/e")"

finish
