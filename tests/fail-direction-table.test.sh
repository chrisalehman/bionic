#!/bin/bash
# tests/fail-direction-table.test.sh — the fail-direction table of design/orchestrator-subagent-coordination.md §7,
# pinned as behaviour: fail-open and fail-closed differ between gates on a missing identity field. The per-gate suites
# drive most of these conditions as that gate's local habit; here every row of §7 is one table, both surfaces side by
# side, with the identical-condition pair (`payload missing its session key`) adjacent so start=open and stop=closed
# are one artefact. The stop gate's closed side is retired for a live writer: it records reason=unmet and allows.
# Hermetic: throwaway git repos under a mktemp'd sandbox, redirected HOME.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
. "$(dirname "$0")/lib/live-answer.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/own-pid.sh"
. "$(dirname "$0")/lib/bound-marker.sh"

START_GATE="${W1R_PARTY_DP:-$BIONIC_HOOKS_DIR/dispatch-preflight.sh}"
STOP_GATE="${W1R_PARTY_SG:-$BIONIC_HOOKS_DIR/stop.sh}"
OBSERVER="$BIONIC_HOOKS_DIR/stop-check.sh"
RECORDER="${W1R_PARTY_ER:-$BIONIC_HOOKS_DIR/execution-recorder.sh}"
PROBE="${W1R_PARTY_PROBE:-$BIONIC_HOOKS_DIR/preflight-probe.sh}"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/w1r-faildir.XXXXXX")" && pwd -P)"
cleanup() {
  chmod -R u+rwX "$SANDBOX" 2>/dev/null
  rm -rf "$SANDBOX"
}
trap cleanup EXIT
export HOME="$SANDBOX/home"
# The dispatch wall asks the machine for room, so the machine is fixture data: idle, with a landed task's cost kept.
. "$(dirname "$0")/lib/landed-cost.sh"
export BIONIC_GATE_DIR="$SANDBOX/gate" BIONIC_PROBE_CORES=8 BIONIC_PROBE_USED_PCT=30 BIONIC_PROBE_BUSY_CORES=1.0 BIONIC_PROBE_BUSY_CORES_5M=1.0
export CLAUDE_CONFIG_DIR="$SANDBOX/home/.claude"
mkdir -p "$CLAUDE_CONFIG_DIR" "$SANDBOX/plain" "$SANDBOX/stub"

# Signed in where no probe can see: no sign-in variable, no credentials file, and `security` answering 1, for the
# machine's keychain is global. Every auto-probe here runs so, and must still attest.
unset ANTHROPIC_API_KEY CLAUDE_CODE_OAUTH_TOKEN
printf '#!/bin/bash\nexit 1\n' > "$SANDBOX/stub/security"
chmod +x "$SANDBOX/stub/security"
export PATH="$SANDBOX/stub:$PATH"

SID_A="6c85684c-9588-45a0-bd26-e8c46956c94f"
SID_B="1f4a7c02-3bd9-4e15-8a66-90c1de77b204"


# write_plan <path> <step|none> -> the run's page at 15 and its log: the step, and the approval the dispatch wall asks
# for before it admits a writer; `none` leaves no step event. The page header carries the measured budget the start
# gate's missing-budget backstop reads.
write_plan() {
  local log
  plan_fixture --current "$([ "$2" = none ] && echo 1 || echo "$2")" "$1" wave > /dev/null || return 1
  [ "$2" = none ] || return 0
  log="$(plan_fixture_log "$1")"
  grep -v '|ev=step|' "$log" > "$log.n"; mv "$log.n" "$log"
}

make_world() {
  local name="$1" wave="$2"
  local base="$SANDBOX/w/$name" repo="$SANDBOX/w/$name/repo"
  # Session metadata lives under a per-world CLAUDE_CONFIG_DIR at `$base/cfg`, in the platform's layout
  # <config>/projects/<repo-slug>/<session>/subagents, the directory named by the SESSION ID: an agent under it was
  # launched by that session, and any other naming would classify every target foreign.
  local cfg="$base/cfg" slug
  slug=$(printf '%s' "$repo" | sed 's/[^a-zA-Z0-9]/-/g')
  mkdir -p "$repo/.bionic" "$cfg/projects/$slug/$SID_A/subagents" \
           "$cfg/projects/$slug/$SID_B/subagents"
  git -C "$repo" init -q 2>/dev/null
  printf '{}\n' > "$cfg/projects/$slug/$SID_A.jsonl"
  printf '{}\n' > "$cfg/projects/$slug/$SID_B.jsonl"
  case "$wave" in
    yes)       write_plan "$repo/.bionic/docs/plans/epic-99/wave-01.plan.md" 4
               landed_cost 0.1 "$repo"
               mkdir -p "$repo/.bionic/tmp"
               for _psid in "$SID_A" "$SID_B"; do
                 printf 'state=resting\nwhy=person\nat=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$repo/.bionic/tmp/watch-$_psid.state"
                 # A live wave has an engaged session, or both gates would answer one way, open and silent; the
                 # unengaged direction is its own row. Bound to the wave's plan, since an unbound session's
                 # newest-plan fallback is announced and never acted on.
                 bound_marker "$repo" "$_psid" "$repo/.bionic/docs/plans/epic-99/wave-01.plan.md"
               done ;;
    nocurrent) write_plan "$repo/.bionic/docs/plans/epic-99/wave-01.plan.md" none ;;
    no)        mkdir -p "$repo/.bionic/docs" ;;
  esac
  printf '%s|%s|%s' "$repo" "$cfg/projects/$slug/$SID_A.jsonl" "$cfg/projects/$slug/$SID_A/subagents"
}

plant_agent() {  # <subagents-dir> <agent-id> <name>
  printf '{"name":"%s","agentType":"implementor","model":"claude-sonnet-5"}' "$3" \
    > "$1/agent-$2.meta.json"
  printf '{"type":"assistant","message":{"content":[{"type":"text","text":"working"}]}}\n' \
    > "$1/agent-$2.jsonl"
}

# The session roster (row shape from hooks/dispatch-preflight.sh); `roster_row` is the production writer, so the fixture's own is `roster_row_fixture`.
fd_roster_row() {  # <repo> <sid> <name> <agent-id> [progress] [status]
  local repo="$1" sid="$2" name="$3" aid="$4" prog="${5:-}" status="${6:-confirmed}"
  local f="$repo/.bionic/tmp/roster-$sid.state"
  mkdir -p "$repo/.bionic/tmp"
  [ -f "$f" ] || roster_header > "$f"
  roster_row_fixture status="$status" session="$sid" name="$name" agent_id="$aid" \
    launched_at=2026-08-05T00:00:00Z progress="$prog" >> "$f"
  return 0
}

# The recorded ListAgents answer, the live set: both stop scripts resolve a target against the newest one in the
# transcript, and a world with none would land every stop row on "no fresh ListAgents answer". The body's shape is the
# real one (tests/live-agents.test.sh): separator U+00B7, `[8895ce]` the harness ref suffix agents.sh strips; a name
# passed TWICE is an ambiguity to `live_agents_has`.
FD_LA_SELF='This session is bionic-fixture [fc3e2d] — the name other sessions use to message it (it is not listed below; a message to it would be a message to yourself).'
fd_live() {  # <transcript> <name>...
  local tr="$1"; shift
  local n body
  mkdir -p "$(dirname "$tr")"
  body="$(live_answer_body "$@")"
  {
    jq -nc --arg ts "2026-09-05T00:50:00.000Z" \
      '{type:"user",timestamp:$ts,message:{role:"user",content:"go"}}'
    jq -nc --arg ts "2026-09-05T00:51:00.000Z" \
      '{type:"assistant",timestamp:$ts,message:{role:"assistant",content:[{type:"tool_use",id:"toolu_01FIXTURELISTAGENTS",name:"ListAgents",input:{}}]}}'
    jq -nc --arg ts "2026-09-05T00:52:23.349Z" --arg b "$body" \
      '{type:"user",timestamp:$ts,message:{role:"user",content:[{type:"tool_result",tool_use_id:"toolu_01FIXTURELISTAGENTS",content:$b}]}}'
  } > "$tr"
  return 0
}

payload() {  # <tool_name> <sid|-> <transcript|-> <cwd> <task_id-or-command|->
  local tool="$1" sid="$2" tr="$3" cwd="$4" arg="$5"
  local input='{}'
  case "$tool" in
    Agent)    input=$(jq -n --arg d "a dispatch" --arg p 'Expected artifact: .bionic/docs/record/w99.txt
Expected duration: ~25 minutes.
Progress artifact: .bionic/tmp/w99.progress' \
                '{description:$d, subagent_type:"implementor", name:"w99-impl", prompt:$p}') ;;
    TaskStop) input=$(jq -n --arg k "$arg" '{task_id:$k}') ;;
    Bash)     input=$(jq -n --arg c "$arg" '{command:$c}') ;;
    *)        input=$(jq -n '{file_path:"/tmp/x"}') ;;
  esac
  jq -n --arg t "$tool" --arg s "$sid" --arg tr "$tr" --arg c "$cwd" --argjson i "$input" \
    '{prompt_id:"f3cd7d62-305d-47ed-9eaf-46fb12d4f4ed",
      permission_mode:"bypassPermissions", effort:{level:"high"},
      hook_event_name:"PreToolUse", tool_name:$t, tool_input:$i,
      tool_use_id:"toolu_018jyjgop7KMxP6yKtoAWWtB", cwd:$c}
     + (if $s == "-" then {} else {session_id:$s} end)
     + (if $tr == "-" then {} else {transcript_path:$tr} end)'
}

fd_msg_payload() {  # <cwd> -> the orchestrator's SendMessage of a free body to writer mwriter
  jq -nc --arg s "$SID_A" --arg c "$1" '{session_id:$s, cwd:$c, hook_event_name:"PreToolUse", tool_name:"SendMessage",
    tool_input:{to:"mwriter", summary:"merge", message:"T4 landed under your files; merge the wave head before ready"},
    tool_use_id:"toolu_01FIXTUREMESSAGE"}'
}

IFS='|' read -r A_REPO A_TR A_SUB <<< "$(make_world active yes)"
plant_agent "$A_SUB" "aworker-1111111111111111" "worker"
plant_agent "$A_SUB" "atwin-2222222222222222" "twin"
plant_agent "$A_SUB" "atwin-3333333333333333" "twin"
fd_roster_row "$A_REPO" "$SID_A" "worker" "aworker-1111111111111111"
# The ambiguity is two roster rows of one name under an open contract with different agent ids.
fd_roster_row "$A_REPO" "$SID_A" "twin" "atwin-2222222222222222"
fd_roster_row "$A_REPO" "$SID_A" "twin" "atwin-3333333333333333"
fd_live "$A_TR" worker twin

IFS='|' read -r I_REPO I_TR I_SUB <<< "$(make_world inert no)"
plant_agent "$I_SUB" "aworker-1111111111111111" "worker"

IFS='|' read -r N_REPO N_TR N_SUB <<< "$(make_world nocurrent nocurrent)"
plant_agent "$N_SUB" "aworker-1111111111111111" "worker"

IFS='|' read -r T_REPO T_TR T_SUB <<< "$(make_world attested yes)"
mkdir -p "$T_REPO/.bionic/tmp"
printf '# attestation\nversion=1\nkind=preflight-attestation\nsession_id=%s\n' "$SID_A" \
  > "$T_REPO/.bionic/tmp/preflight-$SID_A.state"
# The positive pair is bound: an unbound session's newest-plan fallback is announced on stderr, so silence needs the
# session bound to the world's plan. The unbound shape is its own row (start|attested-unbound).
printf 'plan=%s\nengaged_at=%s\n' \
  "$(cd "$T_REPO" && pwd -P)/.bionic/docs/plans/epic-99/wave-01.plan.md" \
  "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$T_REPO/.bionic/tmp/engaged-$SID_A.state"
chmod 600 "$T_REPO/.bionic/tmp/engaged-$SID_A.state"

IFS='|' read -r TU_REPO TU_TR TU_SUB <<< "$(make_world attested-unbound yes)"
unbound_marker "$TU_REPO" "$SID_A" empty
mkdir -p "$TU_REPO/.bionic/tmp"
printf '# attestation\nversion=1\nkind=preflight-attestation\nsession_id=%s\n' "$SID_A" \
  > "$TU_REPO/.bionic/tmp/preflight-$SID_A.state"

# World isolation: `drive()` runs the gate under the one shared CLAUDE_CONFIG_DIR, where no running process is
# session A, so the first auto-probe would prune A's attestation as dead. A CLI session file under the shared dir
# naming this shell as A keeps A live where the gate looks (lib/alive.sh's rule).
mkdir -p "$CLAUDE_CONFIG_DIR/sessions"
jq -n --argjson p "$$" --arg s "$SID_A" '{pid:$p, sessionId:$s}' > "$CLAUDE_CONFIG_DIR/sessions/$$.json"


IFS='|' read -r O_REPO O_TR O_SUB <<< "$(make_world observed yes)"
plant_agent "$O_SUB" "aworker-1111111111111111" "worker"
fd_roster_row "$O_REPO" "$SID_A" "worker" "aworker-1111111111111111"
fd_live "$O_TR" worker
touch -t 202601010000 "$O_SUB/agent-aworker-1111111111111111.jsonl"
# <observer> is the agent id of whoever RAN the observation, empty for the orchestrator.
observe() {  # <sid> <transcript> <repo> <target> [observer-agent-id]
  local cfg="${2%/projects/*}" out
  out=$( cd "$3" && CLAUDE_CONFIG_DIR="$cfg" CLAUDE_CODE_SESSION_ID="$1" \
         bash "$OBSERVER" "$4" 2>/dev/null )
  jq -n --arg s "$1" --arg t "$2" --arg c "$3" --arg o "$out" --arg a "${5:-}" \
    '{session_id:$s, transcript_path:$t, cwd:$c,
      prompt_id:"598cabc5-2776-479c-abcf-52c540a1c60e",
      permission_mode:"bypassPermissions", effort:{level:"high"},
      hook_event_name:"PostToolUse", tool_name:"Bash",
      tool_input:{command:"bash ~/.claude/hooks/stop-check.sh", description:"observe"},
      tool_response:{stdout:$o, stderr:"", interrupted:false,
                     isImage:false, noOutputExpected:false},
      tool_use_id:"toolu_01HQV9JAFdKC15TLMDKt2QgF", duration_ms:117}
     + (if $a == "" then {} else {agent_id:$a, agent_type:"general-purpose"} end)' \
    | env CLAUDE_CODE_SESSION_ID="$1" bash "$RECORDER" >/dev/null 2>&1
  return 0
}
observe "$SID_A" "$O_TR" "$O_REPO" "worker"

IFS='|' read -r S_REPO S_TR S_SUB <<< "$(make_world stale yes)"
plant_agent "$S_SUB" "aworker-1111111111111111" "worker"
fd_roster_row "$S_REPO" "$SID_A" "worker" "aworker-1111111111111111"
fd_live "$S_TR" worker
observe "$SID_A" "$S_TR" "$S_REPO" "worker"
printf '{"type":"assistant","message":{"content":[{"type":"text","text":"more work"}]}}\n' \
  >> "$S_SUB/agent-aworker-1111111111111111.jsonl"

IFS='|' read -r F_REPO F_TR F_SUB <<< "$(make_world foreign yes)"
plant_agent "$F_SUB" "aworker-1111111111111111" "worker"
fd_roster_row "$F_REPO" "$SID_A" "worker" "aworker-1111111111111111"
F_TR_B="${F_TR%/*}/$SID_B.jsonl"
plant_agent "${F_TR_B%.jsonl}/subagents" "aworker-1111111111111111" "worker"
fd_roster_row "$F_REPO" "$SID_B" "worker" "aworker-1111111111111111"
fd_live "$F_TR" worker
fd_live "$F_TR_B" worker
observe "$SID_B" "$F_TR_B" "$F_REPO" "worker"

# A name this session holds no agent id for: its roster names it only on an unconfirmed `intended` row, whose `agent_id` is empty.
IFS='|' read -r X_REPO X_TR X_SUB <<< "$(make_world foreignowned yes)"
X_TR_B="${X_TR%/*}/$SID_B.jsonl"
# A real transcript-form id: a spelling like `abb20f616-7777777777777` matches neither limb of `is_address_shaped`.
X_FULL_ID="abb20f6167777777777777"
plant_agent "${X_TR_B%.jsonl}/subagents" "$X_FULL_ID" "worker"
fd_roster_row "$X_REPO" "$SID_A" "worker" "" "" intended
fd_live "$X_TR" worker
fd_live "$X_TR_B" worker
observe "$SID_A" "$X_TR_B" "$X_REPO" "worker"

IFS='|' read -r B_REPO B_TR B_SUB <<< "$(make_world borrowedlook yes)"
plant_agent "$B_SUB" "aworker-1111111111111111" "worker"
fd_roster_row "$B_REPO" "$SID_A" "worker" "aworker-1111111111111111"
fd_live "$B_TR" worker
observe "$SID_A" "$B_TR" "$B_REPO" "worker" "asubagent-2020202020202020"

IFS='|' read -r G_REPO G_TR G_SUB <<< "$(make_world progressstale yes)"
plant_agent "$G_SUB" "aworker-1111111111111111" "worker"
fd_roster_row "$G_REPO" "$SID_A" "worker" "aworker-1111111111111111" ".bionic/tmp/w99.progress"
fd_live "$G_TR" worker
# The progress file's mtime is planted with `touch -t`, two minutes then one minute ago: the observation records the first,
# the append moves it to the second, with no second to wait out and both inside the cadence.
fd_stamp() { date -r "$1" +%Y%m%d%H%M.%S 2>/dev/null || date -d "@$1" +%Y%m%d%H%M.%S; }
G_PROG="$G_REPO/.bionic/tmp/w99.progress"; G_AT1=$(( $(date +%s) - 120 )); G_AT2=$(( G_AT1 + 60 ))
printf 'stage 1\n' > "$G_PROG"; touch -t "$(fd_stamp "$G_AT1")" "$G_PROG"
observe "$SID_A" "$G_TR" "$G_REPO" "worker"
fd_progress_mtime() {  # the progress_mtime= the observer's machine line reads off the planted file
  ( cd "$G_REPO" && CLAUDE_CONFIG_DIR="${G_TR%/projects/*}" CLAUDE_CODE_SESSION_ID="$SID_A" bash "$OBSERVER" worker 2>/dev/null ) \
    | sed -n 's/.*|progress_mtime=\([0-9]*\)|.*/\1/p' | tail -n 1
}
expect_eq "(G-pre) the observer reads the first planted mtime off the progress file" "$G_AT1" "$(fd_progress_mtime)"
printf 'stage 2\n' >> "$G_PROG"; touch -t "$(fd_stamp "$G_AT2")" "$G_PROG"
expect_eq "(G-pre) …and the second once the file is written again" "$G_AT2" "$(fd_progress_mtime)"

IFS='|' read -r V_REPO V_TR V_SUB <<< "$(make_world badversion yes)"
plant_agent "$V_SUB" "aworker-1111111111111111" "worker"
fd_roster_row "$V_REPO" "$SID_A" "worker" "aworker-1111111111111111"
fd_live "$V_TR" worker
mkdir -p "$V_REPO/.bionic/tmp"
printf 'v9|session=%s|target=%s|typed=worker|log=%s|mtime=1|size=1\n' \
  "$SID_A" "aworker-1111111111111111" "$V_SUB/agent-aworker-1111111111111111.jsonl" \
  > "$V_REPO/.bionic/tmp/stop-check.state"

IFS='|' read -r L_REPO L_TR L_SUB <<< "$(make_world symlinked yes)"
plant_agent "$L_SUB" "aworker-1111111111111111" "worker"
fd_roster_row "$L_REPO" "$SID_A" "worker" "aworker-1111111111111111"
fd_live "$L_TR" worker
mkdir -p "$L_REPO/.bionic/tmp"
ln -s "$SANDBOX/elsewhere.state" "$L_REPO/.bionic/tmp/stop-check.state"

IFS='|' read -r Q_REPO Q_TR Q_SUB <<< "$(make_world watch-stopped yes)"
mkdir -p "$Q_REPO/.bionic/tmp"
printf '# attestation\nversion=1\nkind=preflight-attestation\nsession_id=%s\n' "$SID_A" \
  > "$Q_REPO/.bionic/tmp/preflight-$SID_A.state"
printf 'state=watching\npid=999999\nstart=Thu Jan  1 00:00:00 2026\nat=2026-01-01T00:00:00Z\n' > "$Q_REPO/.bionic/tmp/watch-$SID_A.state"
Q_SLUG=$(printf '%s' "$Q_REPO" | sed 's/[^a-zA-Z0-9]/-/g')
mkdir -p "$CLAUDE_CONFIG_DIR/projects/$Q_SLUG"
printf '{}\n' > "$CLAUDE_CONFIG_DIR/projects/$Q_SLUG/$SID_A.jsonl"

# An unattested world whose state directory is unwritable (chmod 500) but for the roster, which records the launch first:
# the auto-probe has a real, deterministic reason to refuse, the surviving REFUSE direction.
IFS='|' read -r U_REPO U_TR U_SUB <<< "$(make_world probeblocked yes)"
plant_agent "$U_SUB" "aworker-1111111111111111" "worker"
mkdir -p "$U_REPO/.bionic/tmp"
: > "$U_REPO/.bionic/tmp/roster-$SID_A.state"
chmod 500 "$U_REPO/.bionic/tmp"

# A2: a scratch directory inside the active project, outside any git tree: `project_root` walks for the nearest `.bionic`.
A2_ROOT="$SANDBOX/a2"
mkdir -p "$A2_ROOT/.bionic/tmp" "$A2_ROOT/.bionic/docs/plans/epic-99"
cat > "$A2_ROOT/.bionic/docs/plans/epic-99/wave-01.plan.md" <<'A2PLAN'
---
canonical_sdlc_version: 14
---

## SDLC State

current: 4

- Step 4: tasks in flight
A2PLAN
: > "$A2_ROOT/.bionic/tmp/engaged-$SID_A.state"
A2_SCRATCH="$A2_ROOT/scratch/deep"
mkdir -p "$A2_SCRATCH"

# The message surface: the orchestrator's free message to an open writer of the bound, approved run passes and is
# recorded as that writer's ruling, and every input the arm cannot judge passes and records nothing. Each world holds the same writer and is sent the same free body; only the
# condition differs.
fd_msg_world() {  # <name> [roster] -> repo bound to its approved plan, its roster holding one writer, `mwriter`
  local repo f
  repo="$(make_world "$1" yes)"; repo="${repo%%|*}"; f="$repo/.bionic/tmp/roster-$SID_A.state"
  [ "${2:-roster}" = roster ] || { printf '%s' "$repo"; return 0; }
  roster_header > "$f"
  roster_row_fixture session="$SID_A" name=mwriter agent_id=amwriter-4444444444444444 subagent_type=bionic:implementor \
    row=T5 plan="$repo/.bionic/docs/plans/epic-99/wave-01.plan.md" >> "$f"
  printf '%s' "$repo"
}
M_REPO="$(fd_msg_world message)"
MU_REPO="$(fd_msg_world message-unbound)"; unbound_marker "$MU_REPO" "$SID_A" empty
MN_REPO="$(fd_msg_world message-noroster none)"
ML_REPO="$(fd_msg_world message-linked)"
mv "$ML_REPO/.bionic/tmp/roster-$SID_A.state" "$SANDBOX/linked-roster.state"
ln -s "$SANDBOX/linked-roster.state" "$ML_REPO/.bionic/tmp/roster-$SID_A.state"
# A wall whose library has no fill.sh cannot read the run's approval: the same hook and library, that one file gone.
M_NOFILL="$SANDBOX/nofill"; M_GD="$(dirname "$START_GATE")"; mkdir -p "$M_NOFILL/scripts"
cp -R "$M_GD" "$M_NOFILL/hooks"; cp -R "$M_GD/../payload/scripts/lib" "$M_NOFILL/scripts/lib"
rm -f "$M_NOFILL/scripts/lib/fill.sh"
# The host ends a hook at its limit and runs the call. The arm's slot read (the one awk handed ROSTER_SH_OPEN) takes
# two seconds, past a deadline lowered to one, and its landed read (the awk reading `landed`) marks that it began and
# holds: a deadline armed over the arm answers between the two, and the arm as built is cut off still judging.
mkdir -p "$SANDBOX/slowawk"
printf '#!/bin/bash\n[ -z "${ROSTER_SH_OPEN:-}" ] || sleep 2\ncase "$*" in *\x27line_kv("landed")\x27*) : > %s; sleep 9 ;; esac\nexec %s "$@"\n' \
  "$SANDBOX/slowawk/judging" "$(command -v awk)" > "$SANDBOX/slowawk/awk"
chmod +x "$SANDBOX/slowawk/awk"


DRV_ST=0; DRV_OUT=""; DRV_ERR=""
drive() {  # <condition>
  local p
  case "$1" in
    start:irrelevant-tool)  p=$(payload Bash "$SID_A" "$A_TR" "$A_REPO" "echo hi") ;;
    start:empty-cwd)        p=$(payload Agent "$SID_A" "$A_TR" "" -) ;;
    start:non-git-cwd-no-bionic) p=$(payload Agent "$SID_A" "$A_TR" "$SANDBOX/plain" -) ;;
    start:non-git-cwd-with-bionic) p=$(payload Agent "$SID_A" "$A_TR" "$A2_SCRATCH" -) ;;
    start:no-plan)          p=$(payload Agent "$SID_A" "$I_TR" "$I_REPO" -) ;;
    start:plan-names-no-step) p=$(payload Agent "$SID_A" "$N_TR" "$N_REPO" -) ;;
    start:no-session-key)   p=$(payload Agent - "$A_TR" "$A_REPO" -) ;;
    start:unattested)       p=$(payload Agent "$SID_A" "$A_TR" "$A_REPO" -) ;;
    start:foreign-attestation) p=$(payload Agent "$SID_B" "$T_TR" "$T_REPO" -) ;;
    start:attested)         p=$(payload Agent "$SID_A" "$T_TR" "$T_REPO" -) ;;
    start:attested-unbound) p=$(payload Agent "$SID_A" "$TU_TR" "$TU_REPO" -) ;;
    start:probe-refuses)    p=$(payload Agent "$SID_A" "$U_TR" "$U_REPO" -) ;;
    start:watch-stopped)    p=$(payload Agent "$SID_A" "$Q_TR" "$Q_REPO" -) ;;
    stop:irrelevant-tool)   p=$(payload Read "$SID_A" "$A_TR" "$A_REPO" -) ;;
    stop:empty-cwd)         p=$(payload TaskStop "$SID_A" "$A_TR" "" worker) ;;
    stop:non-git-cwd)       p=$(payload TaskStop "$SID_A" "$A_TR" "$SANDBOX/plain" worker) ;;
    stop:no-plan)           p=$(payload TaskStop "$SID_A" "$I_TR" "$I_REPO" worker) ;;
    stop:plan-names-no-step) p=$(payload TaskStop "$SID_A" "$N_TR" "$N_REPO" worker) ;;
    stop:no-session-key-inert) p=$(payload TaskStop - "$I_TR" "$I_REPO" worker) ;;
    stop:no-session-key)    p=$(payload TaskStop - "$A_TR" "$A_REPO" worker) ;;
    stop:no-session-key-anywhere) p=$(payload TaskStop - "$A_TR" "$A_REPO" worker) ;;
    stop:empty-target)      p=$(payload TaskStop "$SID_A" "$A_TR" "$A_REPO" "") ;;
    stop:no-transcript)     p=$(payload TaskStop "$SID_A" - "$A_REPO" worker) ;;
    stop:unresolvable)      p=$(payload TaskStop "$SID_A" "$A_TR" "$A_REPO" ghost) ;;
    stop:unresolvable-addressed) p=$(payload TaskStop "$SID_A" "$A_TR" "$A_REPO" "ghost@session-deadbeef") ;;
    stop:ambiguous)         p=$(payload TaskStop "$SID_A" "$A_TR" "$A_REPO" twin) ;;
    stop:no-observation)    p=$(payload TaskStop "$SID_A" "$A_TR" "$A_REPO" worker) ;;
    stop:foreign-observation) p=$(payload TaskStop "$SID_A" "$F_TR" "$F_REPO" worker) ;;
    stop:unknown-schema)    p=$(payload TaskStop "$SID_A" "$V_TR" "$V_REPO" worker) ;;
    stop:stale-observation) p=$(payload TaskStop "$SID_A" "$S_TR" "$S_REPO" worker) ;;
    stop:symlinked-state)   p=$(payload TaskStop "$SID_A" "$L_TR" "$L_REPO" worker) ;;
    stop:unidentified-by-name) p=$(payload TaskStop "$SID_A" "$X_TR_B" "$X_REPO" worker) ;;
    stop:borrowed-look)     p=$(payload TaskStop "$SID_A" "$B_TR" "$B_REPO" worker) ;;
    stop:progress-stale)    p=$(payload TaskStop "$SID_A" "$G_TR" "$G_REPO" worker) ;;
    stop:observed)          p=$(payload TaskStop "$SID_A" "$O_TR" "$O_REPO" worker) ;;
    stop:unrostered-full-id) p=$(payload TaskStop "$SID_A" "$X_TR_B" "$X_REPO" "$X_FULL_ID") ;;
    message:free-to-writer) p=$(fd_msg_payload "$M_REPO") ;;
    message:no-run-bound)   p=$(fd_msg_payload "$MU_REPO") ;;
    message:no-roster)      p=$(fd_msg_payload "$MN_REPO") ;;
    message:linked-roster)  p=$(fd_msg_payload "$ML_REPO") ;;
    message:no-addressee)   p=$(fd_msg_payload "$M_REPO" | jq -c 'del(.tool_input.to)') ;;
    message:body-not-string) p=$(fd_msg_payload "$M_REPO" | jq -c '.tool_input.message = {type:"shutdown_request"}') ;;
    message:approval-unread) p=$(fd_msg_payload "$M_REPO") ;;
    message:host-cut-off)   p=$(fd_msg_payload "$M_REPO") ;;
    *) echo "unknown condition $1" >&2; return 9 ;;
  esac
  # The environment agrees with the payload: both gates take the session key from lib/session.sh, env primary, so a
  # runner's own CLAUDE_CODE_SESSION_ID left in the environment would be a divergence; a payload with no key exports an
  # empty one.
  local _sid; _sid=$(printf '%s' "$p" | jq -r '.session_id // ""' 2>/dev/null) || _sid=""
  # The one row where the channels diverge on purpose: the key is in the environment and withheld from the payload,
  # the shape §7's stop=closed claim is about; `no-session-key-anywhere` has neither, and the switch is open by absence.
  case "$1" in
    stop:no-session-key) _sid="$SID_A" ;;
  esac
  case "$1" in
    message:approval-unread)
      DRV_OUT=$(printf '%s' "$p" | env CLAUDE_CODE_SESSION_ID="$_sid" bash "$M_NOFILL/hooks/dispatch-preflight.sh" 2>"$SANDBOX/.err") ;;
    message:host-cut-off)
      # The host's limit falls while the landed read holds; a hook it ends leaves the call to the host, which runs it,
      # so an end by the cut-off reads as 0 and any answer the hook gave first is read as given.
      printf '%s' "$p" > "$SANDBOX/.in"; rm -f "$SANDBOX/slowawk/judging"
      env CLAUDE_CODE_SESSION_ID="$_sid" BIONIC_DEADLINE_S=1 PATH="$SANDBOX/slowawk:$PATH" bash "$START_GATE" \
        < "$SANDBOX/.in" > "$SANDBOX/.out" 2>"$SANDBOX/.err" & local gp=$!
      while kill -0 "$gp" 2>/dev/null && [ ! -e "$SANDBOX/slowawk/judging" ]; do sleep 0.2; done
      DRV_ST=0
      if kill -0 "$gp" 2>/dev/null; then kill -KILL "$gp" 2>/dev/null; wait "$gp" 2>/dev/null; else wait "$gp"; DRV_ST=$?; fi  # clock-wait: a hook alive at the held read is the one the host cuts off
      DRV_OUT=$(cat "$SANDBOX/.out"); DRV_ERR=$(cat "$SANDBOX/.err"); return 0 ;;
    message:*) DRV_OUT=$(printf '%s' "$p" | env CLAUDE_CODE_SESSION_ID="$_sid" bash "$START_GATE" 2>"$SANDBOX/.err") ;;
    start:*) DRV_OUT=$(printf '%s' "$p" | env CLAUDE_CODE_SESSION_ID="$_sid" bash "$START_GATE" 2>"$SANDBOX/.err") ;;
    stop:*)  DRV_OUT=$(printf '%s' "$p" | env CLAUDE_CODE_SESSION_ID="$_sid" bash "$STOP_GATE"  2>"$SANDBOX/.err") ;;
  esac
  DRV_ST=$?
  DRV_ERR=$(cat "$SANDBOX/.err")
  return 0
}

# THE TABLE. One row per driven condition; `direction` is the §7 cell it discharges. OPEN = exit 0; CLOSED = exit 2, or
# `deny` = exit 0 with a PreToolUse deny verdict on stdout. SILENT = nothing on either stream; LOUD = a refusal on
# stderr; SILENT-WITH-ANNOUNCE = exit 0 and one operator-facing stderr line that the wall took an action (the auto-probe
# ran); PASSTHROUGH = exit 0 and a PASSTHROUGH-labeled stderr line naming a target no agent owns; ALLOWED-WITH-REASON =
# exit 0, a `STOP ALLOWED` stderr line, and the roster row copied again with `reason=unmet: …`.
TABLE='
start|irrelevant-tool|0|silent|Start gate — any ambiguity, anywhere: OPEN, silent
start|empty-cwd|0|silent|Start gate — any ambiguity, anywhere: OPEN, silent
start|non-git-cwd-no-bionic|0|silent|Start gate — A2: a non-git cwd with no .bionic above it is not a project, so there is nothing to protect: OPEN, silent
start|non-git-cwd-with-bionic|deny|loud|Start gate — A2: the same non-git cwd INSIDE a project with an open run reaches the arming wall, which the old git-toplevel precondition hid entirely
start|no-plan|0|silent|Start gate — any ambiguity, anywhere: OPEN, silent
start|plan-names-no-step|0|silent|Start gate — any ambiguity, anywhere: OPEN, silent
start|no-session-key|0|silent|Payload missing its session key — start: OPEN
start|unattested|0|silent-with-announce|Start gate — R5 attestation never blocks: the wall auto-runs the probe, the probe succeeds, and the dispatch proceeds with one announce line
start|foreign-attestation|0|silent-with-announce|Start gate — R5 attestation never blocks: a foreign-only attestation does not belong to this session, so the wall auto-probes exactly as unattested does and proceeds
start|attested|0|silent|Start gate — the positive pair: pass in silence
start|attested-unbound|deny|loud|Start gate — engaged but UNBOUND session: the newest-plan fallback is announced and never acted on (wave-23-fixit-1810 D1), so the writer is REFUSED with the bind instruction
start|probe-refuses|2|loud|Start gate — one of two surviving refusals under R5: the auto-probe itself genuinely fails (unwritable state dir), so the dispatch is REFUSED quoting the reason the probe gives
start|watch-stopped|deny|loud|Start gate — the watch wall: environment sound, brief well-formed, but the session watcher died, so nothing would notice the dispatched agent dying — REFUSED
message|free-to-writer|0|silent|Message arm — the positive pair: a free message from the orchestrator to an open writer of the bound, approved run passes in silence, and the row after the table finds it recorded as a ruling for that writer
message|no-run-bound|0|silent|Message arm — the same message from a session bound to no run: OPEN, silent
message|no-roster|0|silent|Message arm — no roster to say the name is a writer: OPEN, silent
message|linked-roster|0|silent|Message arm — a roster reached through a link is no roster: OPEN, silent
message|no-addressee|0|silent|Message arm — a message naming no one: OPEN, silent
message|body-not-string|0|silent|Message arm — a structured body, no line to judge: OPEN, silent
message|approval-unread|0|silent|Message arm — a library that cannot read the approval of the run: OPEN, silent
message|host-cut-off|0|silent|Message arm — the host ends the hook at its limit mid-judgment and runs the call; no deadline answers first: OPEN, silent
stop|irrelevant-tool|0|silent|Stop gate — before the active-wave verdict: OPEN, silent
stop|empty-cwd|0|silent|Stop gate — before the active-wave verdict: OPEN, silent
stop|non-git-cwd|0|silent|Stop gate — before the active-wave verdict: OPEN, silent
stop|no-plan|0|silent|Stop gate — before the active-wave verdict: OPEN, silent
stop|plan-names-no-step|0|silent|Stop gate — before the active-wave verdict: OPEN, silent
stop|no-session-key-inert|0|silent|Stop gate — before the active-wave verdict: OPEN, silent
stop|no-session-key|0|allowed-with-reason|Payload missing its session key, environment carries it — the session is read from the environment, so the live writer is ALLOWED with reason=unmet on its row (T32)
stop|no-session-key-anywhere|0|silent|No session key on EITHER channel — engagement unprovable, so the switch is open by absence (task-engaged-session)
stop|empty-target|2|loud|Stop gate — after the verdict: CLOSED, loud
stop|no-transcript|2|loud|Stop gate — after the verdict: CLOSED, loud
stop|unresolvable|2|loud|Stop gate — D8 (wave-13-fixit-180 T5): an unresolved target wearing no agent-address shape is REFUSED, CLOSED
stop|unresolvable-addressed|2|loud|Stop gate — T4 carve: an unresolved target that DOES wear an agent-address shape still refuses, CLOSED
stop|ambiguous|2|loud|Stop gate — after the verdict: CLOSED, loud
stop|no-observation|0|allowed-with-reason|Stop gate — T32 (wave-31, D6): the guard records instead of denying, so a live writer with an undelivered contract is ALLOWED and its roster row records reason=unmet
stop|foreign-observation|0|allowed-with-reason|Stop gate — T32 (wave-31, D6): the guard records instead of denying, so a live writer with an undelivered contract is ALLOWED and its roster row records reason=unmet
stop|unknown-schema|0|allowed-with-reason|Stop gate — T32 (wave-31, D6): the guard records instead of denying, so a live writer with an undelivered contract is ALLOWED and its roster row records reason=unmet
stop|stale-observation|0|allowed-with-reason|Stop gate — T32 (wave-31, D6): the guard records instead of denying, so a live writer with an undelivered contract is ALLOWED and its roster row records reason=unmet
stop|symlinked-state|0|allowed-with-reason|Stop gate — T32 (wave-31, D6): the guard records instead of denying, so a live writer with an undelivered contract is ALLOWED and its roster row records reason=unmet
stop|unidentified-by-name|2|loud|Stop gate — after the verdict: CLOSED, loud
stop|borrowed-look|0|allowed-with-reason|Stop gate — T32 (wave-31, D6): the guard records instead of denying, so a live writer with an undelivered contract is ALLOWED and its roster row records reason=unmet
stop|progress-stale|0|allowed-with-reason|Stop gate — T32 (wave-31, D6): the guard records instead of denying, so a live writer with an undelivered contract is ALLOWED and its roster row records reason=unmet
stop|observed|0|silent-with-announce|Stop gate — the positive pair: a target quiet past its cadence is stoppable, and the gate announces the look it permitted on (epic-23 wave-15, REQ-2)
stop|unrostered-full-id|2|loud|Stop gate — after the verdict: CLOSED, loud
'

section "§7 rows driven as behaviour (AC-10)"
while IFS='|' read -r surface cond want_exit want_loud row; do
  [ -n "$surface" ] || continue
  drive "$surface:$cond"
  # DENY = CLOSED on the start gate's one refusal wire: the verdict, not the status, is the block.
  if [ "$want_exit" = "deny" ]; then
    _fd_deny=""
    case "$DRV_OUT" in *'"permissionDecision":"deny"'*) _fd_deny=1 ;; esac
    if [ "$DRV_ST" = "0" ] && [ -n "$_fd_deny" ]; then
      ok "$surface/$cond refuses with a deny verdict — $row"
    else
      no "$surface/$cond refuses with a deny verdict — $row" "got exit $DRV_ST; stdout: $(printf '%s' "$DRV_OUT" | head -c 200)"
    fi
  elif [ "$DRV_ST" = "$want_exit" ]; then
    ok "$surface/$cond exits $want_exit — $row"
  else
    no "$surface/$cond exits $want_exit — $row" "got exit $DRV_ST; stderr: $(printf '%s' "$DRV_ERR" | head -1)"
  fi
  if [ "$want_loud" = "silent" ]; then
    if [ -z "$DRV_OUT" ] && [ -z "$DRV_ERR" ]; then
      ok "$surface/$cond is SILENT on both streams"
    else
      no "$surface/$cond is SILENT on both streams" "stdout='$DRV_OUT' stderr='$DRV_ERR'"
    fi
  elif [ "$want_loud" = "silent-with-announce" ]; then
    if [ -z "$DRV_OUT" ] && [ -n "$DRV_ERR" ]; then
      ok "$surface/$cond is SILENT-WITH-ANNOUNCE — stdout empty, one operator-facing line on stderr"
    else
      no "$surface/$cond is SILENT-WITH-ANNOUNCE — stdout empty, one operator-facing line on stderr" \
         "stdout='$DRV_OUT' stderr='$DRV_ERR'"
    fi
  elif [ "$want_loud" = "allowed-with-reason" ]; then
    _fd_row=""
    case "$cond" in
      foreign-observation) _fd_repo="$F_REPO" ;;
      unknown-schema)      _fd_repo="$V_REPO" ;;
      stale-observation)   _fd_repo="$S_REPO" ;;
      symlinked-state)     _fd_repo="$L_REPO" ;;
      borrowed-look)       _fd_repo="$B_REPO" ;;
      progress-stale)      _fd_repo="$G_REPO" ;;
      *)                   _fd_repo="$A_REPO" ;;
    esac
    _fd_row=$(tail -n 1 "$_fd_repo/.bionic/tmp/roster-$SID_A.state" 2>/dev/null)
    if [ -z "$DRV_OUT" ] && printf '%s' "$DRV_ERR" | grep -qF 'STOP ALLOWED' \
       && printf '%s' "$_fd_row" | grep -qF 'reason=unmet:'; then
      ok "$surface/$cond is ALLOWED-WITH-REASON — stdout empty, STOP ALLOWED on stderr, reason=unmet on the roster row"
    else
      no "$surface/$cond is ALLOWED-WITH-REASON — stdout empty, STOP ALLOWED on stderr, reason=unmet on the roster row" \
         "stdout='$DRV_OUT' stderr='$DRV_ERR' last row='$_fd_row'"
    fi
  elif [ "$want_loud" = "passthrough" ]; then
    if [ -z "$DRV_OUT" ] && printf '%s' "$DRV_ERR" | grep -qF 'PASSTHROUGH'; then
      ok "$surface/$cond is PASSTHROUGH — stdout empty, PASSTHROUGH line present on stderr"
    else
      no "$surface/$cond is PASSTHROUGH — stdout empty, PASSTHROUGH line present on stderr" \
         "stdout='$DRV_OUT' stderr='$DRV_ERR'"
    fi
  else
    if [ -n "$DRV_ERR" ]; then
      ok "$surface/$cond is LOUD — it says why on stderr"
    else
      no "$surface/$cond is LOUD — it says why on stderr" "stderr was empty"
    fi
  fi
done <<EOF
$(printf '%s' "$TABLE")
EOF
fd_msg_rulings() { /usr/bin/grep -c '|ev=ruling|.*|by=message|' "$(run_log "$1/.bionic/docs/plans/epic-99/wave-01.plan.md")" 2>/dev/null || true; }
expect_eq "message/free-to-writer is recorded as the writer's ruling, once; the same message from an unbound session records none" \
  "1|0" "$(fd_msg_rulings "$M_REPO")|$(fd_msg_rulings "$MU_REPO")"

section "a probe that refuses after the launch is recorded closes the record"
expect_eq "start/probe-refuses: its launch recorded, then turned refused, so nothing reads it as running" \
  "status=launching status=refused" "$(/usr/bin/grep -oE 'status=[a-z]+' "$U_REPO/.bionic/tmp/roster-$SID_A.state" | xargs)"

section "the probe asks no sign-in"
expect_contains "a session signed in where no probe can see is attested" "attestation written" \
  "$(cd "$I_REPO" && CLAUDE_CODE_SESSION_ID="$SID_A" bash "$PROBE" 2>&1)"

section "the ambiguity row says WHICH fault it is (T29)"
# The direction column cannot see a reason, and `stop|ambiguous` shares its cell (CLOSED, loud) with eleven other stop
# rows, so this row carries its own discriminator and is the only claim here that reads a refusal's TEXT (the full
# reasoning is pinned in tests/stop.test.sh §GUARD GD1).
drive stop:ambiguous
expect_eq "the ambiguous row is refused" "2" "$DRV_ST"
if printf '%s' "$DRV_ERR" | grep -qF 'more than one live row'; then
  ok "…for the AMBIGUITY itself, naming the fault — not for want of an observation"
else
  no "…for the AMBIGUITY itself, naming the fault — not for want of an observation" \
     "stderr: $(printf '%s' "$DRV_ERR" | head -1)"
fi

finish
[ "$FAIL" -eq 0 ]
