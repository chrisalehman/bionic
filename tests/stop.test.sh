#!/bin/bash
# Tests for hooks/stop.sh: one process at turn end, and at the stop of an agent.
# The four verdicts keep their own suites (context-spend, landing-gate, patrol-duties-gate, patrol-revive) and
# tests/fold.test.sh drives the composition mechanism with stubs; this file owns the composition of the REAL four in the
# real process: what a turn end looks like when more than one of them has something to say.
# §1 goes red against first-block-wins, and against two verdicts in two processes on two wires.
# Every fixture is a real tree with a real roster, plan and stamp, no stubs; nothing sleeps: staleness is a backdated mtime.
# Usage: bash tests/stop.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/own-pid.sh"
. "$(dirname "$0")/lib/duty-read.sh"

HOOK="${BIONIC_STOP_UNDER_TEST:-${BIONIC_HOOKS_DIR}/stop.sh}"

command -v jq >/dev/null 2>&1 || { echo "stop: jq absent — suite cannot run"; exit 1; }

# Not vacuous: "silent, exit 0" is also what a missing hook produces once the shell's 127 is discarded.
[ -f "$HOOK" ] || { echo "stop: no hook at $HOOK — suite refuses to run"; exit 1; }
bash -n "$HOOK" || { echo "stop: $HOOK does not parse — suite refuses to run"; exit 1; }

SID="aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
AID="a-worker-0123456789abcdef"

# The gate is fixture data at BIONIC_GATE_DIR: 8 cores, 30% used, load 1.0, one run on record at 0.1 core, room for every
# row a fixture here makes ready, so no width below is this host's load.
STOP_GATE="$(cd "$(mktemp -d)" && pwd -P)/gate"
mkdir -p "$STOP_GATE/requests" "$STOP_GATE/cost"
printf '5:0.1:30:1000\n' > "$STOP_GATE/cost/fixture.test.sh"
export BIONIC_GATE_DIR="$STOP_GATE"
export BIONIC_PROBE_CORES=8 BIONIC_PROBE_USED_PCT=30 BIONIC_PROBE_BUSY_CORES=1.0

. "$(dirname "$0")/lib/landed-cost.sh" || { echo "stop: cannot load lib/landed-cost.sh — suite refuses to run"; exit 1; }
. "$(dirname "$0")/lib/plan-fixture.sh" || { echo "stop: cannot load lib/plan-fixture.sh — suite refuses to run"; exit 1; }

# Resolved with `pwd -P`: mktemp answers under /var, a symlink to /private/var, and verdicts print the physical path.
mkfix() {
  local d
  d=$(cd "$(mktemp -d)" && pwd -P)
  mkdir -p "$d/.bionic/tmp" "$d/.bionic/docs/plans"
  printf -- '---\ncanonical_sdlc_version: 14\n---\n\n## SDLC State\n\ncurrent: 4\n\n- Step 4\n' \
    > "$d/.bionic/docs/plans/wave-01.plan.md"
  sp_at15 "$d/.bionic/docs/plans/wave-01.plan.md"
# Bound: an empty marker beside an open plan is the unbound state, whose verdict returns before reading the stamp §1 needs.
  bound_marker "$d" "$SID" "$d/.bionic/docs/plans/wave-01.plan.md"
  printf '%s' "$d"
}

# Built through tests/lib/roster-row.sh, so a schema change the sweep stopped producing cannot pass here.
unmet_row() {  # <project>
  {
    roster_header
    roster_row_fixture status=identified session="$SID" name=w1-row agent_id="$AID" \
      deliverable=.bionic/docs/record/never.md launched_at=2026-09-01T00:00:00Z \
      tool_use_id=toolu_X
  } > "$1/.bionic/tmp/roster-$SID.state"
}

usage_tx() {  # <file>
  local t_old t_now
  t_old="$(date -u -v-10000S +%Y-%m-%dT%H:%M:%SZ 2>/dev/null \
           || date -u -d '-10000 seconds' +%Y-%m-%dT%H:%M:%SZ)"
  t_now="$(date -u -v-1S +%Y-%m-%dT%H:%M:%SZ 2>/dev/null \
           || date -u -d '-1 seconds' +%Y-%m-%dT%H:%M:%SZ)"
  { jq -nc --arg t "$t_old" '{type:"assistant",timestamp:$t,message:{role:"assistant",content:[{type:"text",text:"working"}]}}'
    jq -nc --arg t "$t_now" '{type:"user",timestamp:$t,message:{role:"user",content:"carry on"}}'
    jq -nc --arg t "$t_now" '{type:"assistant",timestamp:$t,message:{model:"claude-opus-5",usage:{input_tokens:1000,cache_creation_input_tokens:0,cache_read_input_tokens:0}}}'
  } > "$1"
}

STOP_OUT=""
STOP_ERR=""
STOP_RC=0
STOP_ERRFILE="$(mktemp)"

# CLAUDE_PROJECT_DIR is blanked, since it is rung 1 of the cwd ladder and would outrank the fixture's `.cwd`; HOME is the
# fixture's so context-spend's audit stream never reaches the real ~/.claude.
fire() {  # <project> <event> <stop_hook_active> [extra JSON object]
  local d="$1" ev="${2:-Stop}" sha="${3:-false}" extra="${4:-}"
  [ -n "$extra" ] || extra='{}' 
  local home t payload
  home=$(cd "$(mktemp -d)" && pwd -P)
  t=$(mktemp); usage_tx "$t"
  payload=$(jq -nc --arg c "$d" --arg t "$t" --arg s "$SID" --arg e "$ev" \
                   --argjson a "$sha" --argjson x "$extra" \
    '{session_id:$s,transcript_path:$t,cwd:$c,hook_event_name:$e,stop_hook_active:$a,background_tasks:[]} + $x')
  STOP_D="$d"; STOP_SID="$SID"
  STOP_OUT=$(env HOME="$home" CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$SID" \
    BIONIC_PROBE_FREE_MB=8192 BIONIC_PROBE_LOAD_1M=1.0 BIONIC_PROBE_FREE_PCT=80 \
    bash "$HOOK" <<< "$payload" 2>"$STOP_ERRFILE")
  STOP_RC=$?
  STOP_ERR=$(cat "$STOP_ERRFILE" 2>/dev/null)
}

STOP_D=""; STOP_SID="$SID"
verdict_of() { duty_channel "$STOP_OUT"; }
reason_of() { duty_reason "$STOP_OUT" "$(duty_path "$STOP_D" "$STOP_SID")"; }
headline_of() { reason_of | /usr/bin/grep -m1 '^bionic: ' || true; }

refusal_lines() {
  printf '%s\n' "$STOP_ERR" | /usr/bin/grep -c '^bionic: ' || true
}

require_helpers roster_header roster_row_fixture mkfix unmet_row usage_tx fire reason_of \
                refusal_lines verdict_of duty_ctx duty_path headline_of

section "1: a bound session's landing refusal at the turn end is one duty"

D=$(mkfix); unmet_row "$D"
fire "$D"

expect_nonempty "1a: the turn end is refused — something was rendered" "$STOP_OUT$STOP_ERR"
expect_contains "1b: the LANDING reason is in the composed verdict" \
  "LANDING CONTRACT UNMET" "$(reason_of)"
expect_eq "1e: it is ONE duty, and the person's stream carries no refusal line" \
  "duty|0" "$(verdict_of)|$(refusal_lines)"

section "2: an unbound session's refusal at the turn end is one duty, and a bystander's turn end says nothing"

D=$(mkfix); unmet_row "$D"; unbound_marker "$D" "$SID" empty
fire "$D"
expect_eq "2a: a lone landing refusal at the turn end is the orchestrator's duty: exit 0, the duty's shape" \
  "0|duty" "$STOP_RC|$(verdict_of)"
expect_eq "2c: exactly one refusal, its one line opening the reason" "1" "$(reason_of | /usr/bin/grep -c '^bionic: ')"
expect_eq "2e2: …and the person's stream carries no refusal line" "0" "$(refusal_lines)"
rm -f "$D/.bionic/tmp/engaged-$SID.state"; fire "$D"
expect_eq "2f: …and the same fixture with no engagement marker: a bystander's turn end exits 0, saying nothing" "0||" "$STOP_RC|$STOP_OUT|$STOP_ERR"

section "7: the real tick's turn, judged by the wall's own ready set (REQ-10 AC-10.2; D5; wave-20 Δ7)"

# The wall judges by count; this section runs the real poker into a fixture wave and feeds the wall what came back,
# because a synthesized line cannot see a tick that stopped printing it.
S7_POKER="${BIONIC_HOOKS_DIR}/session-poker.sh"
expect_true "7a: the poker is where this section expects it" test -f "$S7_POKER"

# A wave fixture the tick will fill: writers=2, one pending task, an empty roster, at `current: 4` (a fill before approval is withheld).
s7_fixture() {  # -> project dir on stdout
  local d
  d=$(cd "$(mktemp -d)" && pwd -P)
  mkdir -p "$d/.bionic/tmp" "$d/.bionic/docs/plans/epic-99-fixture"
  { printf -- '---\ngoverning-skill: superpowers:writing-plans\n'
    printf 'parallel-budget: writers=2 suites=2 worktrees=8 test_jobs=8 source=user\n'
    printf -- '---\n\n# fixture plan\n\n## SDLC State\n\ncurrent: 4\napproved-by: fixture 2026-10-04T00:00Z "approved"\n\n- Step 4: in progress\n\n'
    printf '## Tasks\n\n'
    printf '| id | step | kind | task | agent | deps | size | serves | Files | status |\n'
    printf '|---|---|---|---|---|---|---|---|---|---|\n'
    printf '| T13 | 4 | build | fixture task | implementor | — | 15m | REQ-x | a.sh | pending |\n'
  } > "$d/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
  sp_at15 "$d/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
# Bound to the plan the tick fills from: the stop wall charges only a bound session's own ledger.
  bound_marker "$d" "$SID" "$d/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
  printf '# bionic session roster — schema roster-state/v1 — machine-local, safe to delete\n' \
    > "$d/.bionic/tmp/roster-$SID.state"
  printf '%s' "$d"
}

S7_D="$(s7_fixture)"
S7_TICK="$( cd "$S7_D" && env CLAUDE_CODE_SESSION_ID="$SID" BIONIC_PROBE_FREE_MB=8192 \
            BIONIC_PROBE_LOAD_1M=1.0 bash "$S7_POKER" tick 2>/dev/null )"
expect_contains "7b: the fixture wave really does fill — the tick printed the line" \
  "poker: FILL T13" "$S7_TICK"
expect_contains "7c: …and the decision line carries the band, which is what D5 added" \
  "decision=FILL" "$S7_TICK"

s7_transcript() {  # <file> <tick output> [extra assistant tool_use name]
  local f="$1" out="$2"
  { jq -nc --arg t "continue the fixture wave: bash /abs/hooks/session-poker.sh tick" \
      '{type:"user",isMeta:true,isSidechain:false,userType:"external",timestamp:"2026-09-19T00:00:00Z",message:{role:"user",content:$t}}'
    jq -nc '{type:"assistant",isSidechain:false,timestamp:"2026-09-19T00:00:01Z",
             message:{role:"assistant",content:[{type:"tool_use",id:"toolu_la",name:"ListAgents",input:{}}]}}'
    jq -nc '{type:"assistant",isSidechain:false,timestamp:"2026-09-19T00:00:02Z",
             message:{role:"assistant",content:[{type:"tool_use",id:"toolu_tl",name:"TaskList",input:{}}]}}'
    jq -nc --arg t "$out" '{type:"user",isSidechain:false,timestamp:"2026-09-19T00:00:03Z",
             message:{role:"user",content:[{type:"tool_result",tool_use_id:"toolu_x",content:$t}]}}'
    shift 2
    local n
    for n in "$@"; do
      jq -nc --arg n "$n" '{type:"assistant",isSidechain:false,timestamp:"2026-09-19T00:00:04Z",
               message:{role:"assistant",content:[{type:"tool_use",id:"toolu_ag",name:"Agent",
                        input:{name:$n,description:"task",subagent_type:"bionic:implementor",prompt:("Task " + $n)}}]}}'
    done
  } > "$f"
}

s7_fire() {  # <project> <transcript> — a plain Stop over that transcript
  fire "$1" Stop "${S7_ACTIVE:-false}" "$(jq -nc --arg t "$2" '{transcript_path:$t}')"
}

require_helpers s7_fixture s7_transcript s7_fire

S7_TX="$(mktemp)"
s7_transcript "$S7_TX" "$S7_TICK"
s7_fire "$S7_D" "$S7_TX"
expect_contains "7d: an undispatched ready row refuses the real tick's turn" \
  "ready with room:" "$(reason_of)"
expect_contains "7e: …naming the task the tick asked for" "T13" "$(reason_of)"
expect_eq "7h: the refusal is the agent's: the window is handed the fixed line alone, exit 0, nothing on the person's stream" \
  "$DUTY_LINE|0|" "$(duty_ctx "$STOP_OUT")|$STOP_RC|$STOP_ERR"
S7_ACTIVE=true; s7_fire "$S7_D" "$S7_TX"; S7_ACTIVE=false
expect_eq "7i: …and it binds once: the next end of that turn, stop_hook_active true, passes in silence" "0||" \
  "$STOP_RC|$STOP_OUT|$STOP_ERR"

# The paired positive: a dispatch is two facts on disk the wall reads, the launch's roster row and the plan row ledgered
# `active`; the Agent call's words are not read.
S7_TX2="$(mktemp)"
s7_transcript "$S7_TX2" "$S7_TICK" "T13"
roster_row_fixture status=intended session="$SID" name=T13 agent_id=aT130000000000001 deliverable= \
  >> "$S7_D/.bionic/tmp/roster-$SID.state"
sed -i.bak 's/| a.sh | pending |$/| a.sh | active |/' "$S7_D/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
s7_fire "$S7_D" "$S7_TX2"
expect_absent "7f: …and a turn that dispatched the named task is not refused for the fill" \
  "ready with room:" "$(reason_of)$STOP_ERR"
expect_absent "7g: …nor for the retired printed-FILL arm" "Patrol fill unanswered" "$(reason_of)$STOP_ERR"

section "8: an amended Files: is the one the landing reads (wave-20 T9, REQ-4, AC-4.1)"

S8_POKER="$(dirname "$HOOK")/session-poker.sh"
s8_project() {
  local d
  d=$(mkfix)
  git -C "$d" init -q 2>/dev/null
  git -C "$d" symbolic-ref HEAD refs/heads/main
  printf '.bionic/\n.worktrees/\n' > "$d/.gitignore"; echo base > "$d/base.txt"
  git -C "$d" add .gitignore base.txt; git -C "$d" commit -qm base
  printf '%s' "$d"
}
s8_fixture() {  # -> a git project, on main, with a delivered row whose tree touched undeclared/two.sh
  local d wt
  d=$(s8_project)
  wt="$d/.worktrees/s8-writer"
  git -C "$d" worktree add -q "$wt" -b wt/s8-writer >/dev/null 2>&1
  mkdir -p "$wt/declared" "$wt/undeclared"
  echo one > "$wt/declared/one.sh"; echo two > "$wt/undeclared/two.sh"
  git -C "$wt" add -A; git -C "$wt" commit -qm work
  {
    roster_header
    roster_row_fixture status=identified session="$SID" name=s8-writer agent_id="$AID" \
      deliverable=.bionic/docs/record/s8.md launched_at=2026-09-01T00:00:00Z \
      subagent_type=bionic:implementor files=declared/ \
      tool_use_id=toolu_S8
  } > "$d/.bionic/tmp/roster-$SID.state"
  mkdir -p "$d/.bionic/docs/record"; echo done > "$d/.bionic/docs/record/s8.md"
  printf '%s' "$d"
}

D=$(s8_fixture)
fire "$D"
expect_eq "8a: the control — a tree touching a file outside Files: refuses the stop, a duty" "duty" "$(verdict_of)"
expect_contains "8b: …naming the file" "undeclared/two.sh" "$STOP_ERR$(reason_of)"

# 8b2: the printed amend is pasteable from a plugin root whose path holds a space: parsed as a pasting shell parses it,
# the script is one argument.
S8_SP="$(cd "$(mktemp -d)" && pwd -P)/my plugin"
mkdir -p "$S8_SP/hooks" "$S8_SP/scripts/lib"
cp "$(dirname "$HOOK")"/*.sh "$S8_SP/hooks/"
S8_LIB="$(dirname "$HOOK")/../payload/scripts/lib"
[ -d "$S8_LIB" ] || S8_LIB="$(dirname "$HOOK")/../scripts/lib"
cp "$S8_LIB"/*.sh "$S8_SP/scripts/lib/"
S8_HOOK_SAVED="$HOOK"; HOOK="$S8_SP/hooks/stop.sh"
D=$(s8_fixture)
fire "$D"
HOOK="$S8_HOOK_SAVED"
S8_FIXLINE="$(printf '%s\n' "$STOP_ERR$(reason_of)" | /usr/bin/grep -m1 'session-poker.sh.* amend ' | sed 's/^[[:space:]]*//')"
expect_contains "8b2 precondition: the refusal from the spaced root prints its amend line" "my plugin" "$S8_FIXLINE"
eval "set -- $S8_FIXLINE"
expect_eq "8b2: critic I2 the pasted line's script is one argument, under the spaced root" \
  "bash|$S8_SP/hooks/session-poker.sh|amend" "$1|$2|$3"
set --

D=$(s8_fixture)
S8_AMEND=$( cd "$D" && CLAUDE_CODE_SESSION_ID="$SID" bash "$S8_POKER" amend s8-writer \
  --files+ undeclared/two.sh --reason 'the fix needs two.sh' 2>&1 ); S8_RC=$?
expect_eq "8c: amend --files+ on the writer's row exits 0" "0" "$S8_RC"
fire "$D"
expect_absent "8d: AC-4.1 after the amend the same diff is inside Files: — no landing refusal" \
  "LANDING DIFF OUTSIDE" "$STOP_ERR$(reason_of)"
expect_eq "8e: …and the stop is admitted" "0|" "$STOP_RC|$(verdict_of)"

# 8f: a Files: path in quotes is recorded without them; the control carries the quotes and refuses the same diff.
s8f_fixture() {  # <files= value> -> a project whose delivered tree touched only lib/a.sh
  local d wt
  d=$(s8_project)
  wt="$d/.worktrees/s8f-writer"
  git -C "$d" worktree add -q "$wt" -b wt/s8f-writer >/dev/null 2>&1
  mkdir -p "$wt/lib"; echo one > "$wt/lib/a.sh"
  git -C "$wt" add -A; git -C "$wt" commit -qm work
  {
    roster_header
    roster_row_fixture status=identified session="$SID" name=s8f-writer agent_id="$AID" \
      deliverable=.bionic/docs/record/s8f.md launched_at=2026-09-01T00:00:00Z \
      subagent_type=bionic:implementor files="$1" \
      tool_use_id=toolu_S8F
  } > "$d/.bionic/tmp/roster-$SID.state"
  mkdir -p "$d/.bionic/docs/record"; echo done > "$d/.bionic/docs/record/s8f.md"
  printf '%s' "$d"
}
S8F_FILES=$(bash -c '. "$1" || exit 9; brief_field "$(brief_contract "$2")" files' _ \
  "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/brief.sh" 'Files: "lib/a.sh"')
expect_eq "8f precondition: the reader records Files: \"lib/a.sh\" as lib/a.sh" "lib/a.sh" "$S8F_FILES"
D=$(s8f_fixture '"lib/a.sh"')
fire "$D"
expect_eq "8f0: the control — the quoted value the reader used to record refuses the diff" "duty" "$(verdict_of)"
expect_contains "8f0: …naming lib/a.sh" "lib/a.sh" "$STOP_ERR$(reason_of)"
D=$(s8f_fixture "$S8F_FILES")
fire "$D"
expect_absent "8f: the stop wall counts lib/a.sh inside a contract declared as \"lib/a.sh\"" \
  "LANDING DIFF OUTSIDE" "$STOP_ERR$(reason_of)"
expect_eq "8f: …and the stop is admitted" "0|" "$STOP_RC|$(verdict_of)"

# 8g: a correction's tree stands on the merged integration branch, which holds someone else's side.txt the working
# branch lacks; the landing counts the tree's change from the base its tree event recorded.
s8g_fixture() {  # <base recorded: yes or empty> -> a project whose writer's tree, made on B, touched declared/one.sh
  local d wt p l b
  d=$(s8_project); p="$d/.bionic/docs/plans/wave-01.plan.md"
  git -C "$d" checkout -q -b merged; echo side > "$d/side.txt"; git -C "$d" add side.txt; git -C "$d" commit -qm other
  b=$(git -C "$d" rev-parse HEAD); git -C "$d" checkout -q main
  wt="$d/.worktrees/s8g-writer"
  git -C "$d" worktree add -q "$wt" -b wt/s8g-writer "$b" >/dev/null 2>&1
  mkdir -p "$wt/declared"; echo one > "$wt/declared/one.sh"; git -C "$wt" add -A; git -C "$wt" commit -qm work
  printf '\n## Tasks\n\n| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n| T9 | 8 | correction | a fix. One line. | — | 10 | R | declared/ | — |\n' >> "$p"
  l=$(run_log "$p"); printf 'run/v1|ev=tree|row=T9|path=.worktrees/s8g-writer|branch=wt/s8g-writer|base=%s|by=s8g-writer|at=2026-10-04T01:00:00Z\n' "${1:+$b}" >> "$l"
  seal_fixture "$p" "$l"
  { roster_header
    roster_row_fixture status=identified session="$SID" name=s8g-writer agent_id="$AID" deliverable=.bionic/docs/record/s8g.md \
      launched_at=2026-09-01T00:00:00Z subagent_type=bionic:implementor files=declared/ tool_use_id=toolu_S8G
  } > "$d/.bionic/tmp/roster-$SID.state"
  mkdir -p "$d/.bionic/docs/record"; echo done > "$d/.bionic/docs/record/s8g.md"
  printf '%s' "$d"
}
fire "$(s8g_fixture)"
expect_eq "8g0: the control — with no base recorded, the diff from the working branch counts side.txt, refused" "duty|yes" \
  "$(verdict_of)|$(printf '%s' "$STOP_ERR$(reason_of)" | /usr/bin/grep -q 'LANDING DIFF OUTSIDE.*side.txt' && echo yes)"
fire "$(s8g_fixture yes)"
expect_eq "8g: AC-16.1 a correction's tree counted from its recorded base: only declared/one.sh, and the stop is admitted" "0|" \
  "$STOP_RC|$(verdict_of)"

section "9: the fill refusal's headline names only the rows the turn left out (wave-20 T11b; review R4; wave-36 T32)"

# writer_at_work <project> <plan> -> a writer at work for the run: with none at work a first writer needs no room.
writer_at_work() {
  roster_row_fixture session="$SID" name=wrt-1 agent_id=awrt1 launched_at="$(date -u +%Y-%m-%dT%H:%M:%SZ)" duration="4 hours" \
    subagent_type=bionic:implementor deliverable= plan="$2" >> "$1/.bionic/tmp/roster-$SID.state"
}
# A launched row stays in the ready set until ledgered `active`, so the refusal subtracts the turn's launches by dispatch name.
s9_fixture() {  # [<row>] [<working branch>] -> project dir; a page at 15 with T13, T14 and <row> pending, writers=8
  local d
  d=$(cd "$(mktemp -d)" && pwd -P)
  mkdir -p "$d/.bionic/tmp" "$d/.bionic/docs/plans/epic-99-fixture"
  ( cd "$d" && git init -q . 2>/dev/null && { [ -z "${2:-}" ] || git symbolic-ref HEAD "refs/heads/$2"; } )
  { printf -- '---\ngoverning-skill: superpowers:writing-plans\n'
    printf 'parallel-budget: writers=8 suites=2 worktrees=8 test_jobs=8 source=user\n'
    [ -z "${2:-}" ] || printf 'working-branch: %s\n' "$2"
    printf -- '---\n\n# fixture plan\n\n## SDLC State\n\ncurrent: 4\napproved-by: fixture 2026-10-04T00:00Z "approved"\n\n- Step 4: in progress\n\n'
    printf '## Tasks\n\n'
    printf '| id | step | kind | task | agent | deps | size | serves | Files | status | worktree |\n'
    printf '|---|---|---|---|---|---|---|---|---|---|---|\n'
    printf '| T13 | 4 | build | first task | implementor | — | 15m | REQ-x | a.sh | pending | — |\n'
    printf '| T14 | 4 | build | second task | implementor | — | 15m | REQ-x | b.sh | pending | — |\n'
    [ -z "${1:-}" ] || printf '%s\n' "$1"
  } > "$d/.bionic/docs/plans/epic-99-fixture/wave-09-fixture.plan.md"
  sp_at15 "$d/.bionic/docs/plans/epic-99-fixture/wave-09-fixture.plan.md"
  bound_marker "$d" "$SID" "$d/.bionic/docs/plans/epic-99-fixture/wave-09-fixture.plan.md"
  roster_header > "$d/.bionic/tmp/roster-$SID.state"
  landed_cost 0.1 "$d"
  printf '%s' "$d"
}
s9_transcript() {  # <file> [agent name]...
  local f="$1"; shift
  { jq -nc '{type:"user",uuid:"u-s9",isSidechain:false,timestamp:"2026-09-19T00:00:00Z",message:{role:"user",content:"dispatch what is ready"}}'
    local n
    for n in "$@"; do
      jq -nc --arg n "$n" '{type:"assistant",isSidechain:false,timestamp:"2026-09-19T00:00:04Z",
               message:{role:"assistant",content:[{type:"tool_use",id:("toolu_" + $n),name:"Agent",
                        input:{name:$n,description:"task",subagent_type:"bionic:implementor",prompt:("Task " + $n)}}]}}'
    done
  } > "$f"
}
s9_headline() { headline_of; }
stop_led() { /usr/bin/grep '^run/v1|ev=stop|' "$(run_log "${1%/record/*}/plans/epic-99-fixture/${1##*/}.plan.md")" 2>/dev/null; }  # <record dir> -> its run's stop events
require_helpers s9_fixture s9_transcript s9_headline stop_led

export BIONIC_NOW_EPOCH=1700000000

S9_D="$(s9_fixture)"
roster_row_fixture status=intended session="$SID" name=w9-T13 agent_id=aw9T130000000001 deliverable= \
  >> "$S9_D/.bionic/tmp/roster-$SID.state"
S9_TX="$(mktemp)"; s9_transcript "$S9_TX" w9-T13
jq -nc '{type:"assistant",isSidechain:false,agentId:null,timestamp:"2026-09-19T00:00:05Z",
  message:{role:"assistant",content:[{type:"tool_use",id:"toolu_s9up",name:"TaskUpdate",input:{taskId:"1",status:"in_progress"}}]}}' >> "$S9_TX"
s7_fire "$S9_D" "$S9_TX"
expect_contains "9a: the turn that launched one of two ready rows is refused for the fill" \
  "ready with room:" "$(reason_of)"
expect_contains "9b: T11b the headline names the row left out, alone (wave-36 T32: the count went with the paragraph)" \
  "ready with room: T14 (" "$(s9_headline)"
expect_contains "9c: …and names the row that was not launched" "ready with room: T14" "$(s9_headline)"
expect_contains "9d: …as the reason does" "T14" "$(reason_of)"
# The hook's own path is taken out first: a checkout path holding the row id would match.
expect_absent "9e: T11b the row this turn launched is never named as missed, pending or not" \
  "T13" "$(s9_headline)$(reason_of | sed -E 's#[^ ]*session-poker\.sh##g')"
S9_LED="$(stop_led "$S9_D/.bionic/docs/record/wave-09-fixture")"
expect_contains "9f: …and the stop event names the row launched and the one left idle" "|launched=w9-T13|idle=T14|" "$S9_LED"

S9_D0="$(s9_fixture)"
S9_TX0="$(mktemp)"; s9_transcript "$S9_TX0"
s7_fire "$S9_D0" "$S9_TX0"
expect_contains "9h: a turn that launched nothing names both ready rows" "ready with room: T13 T14 (" "$(s9_headline)"
expect_eq "9u: the hook's output is one Stop context holding the fixed line, no decision, exit 0, nothing for the person" \
  "Stop|$DUTY_LINE|hookSpecificOutput|0|" \
  "$(printf '%s' "$STOP_OUT" | jq -r '[.hookSpecificOutput.hookEventName, .hookSpecificOutput.additionalContext, (keys | join(","))] | join("|")' 2>/dev/null)|$STOP_RC|$STOP_ERR"
expect_true "9v: …the fixed line keeps to 61 columns, so the window's line under the platform's label keeps to 80" \
  test "$(printf '%s' "$(duty_ctx "$STOP_OUT")" | LC_ALL=en_US.UTF-8 wc -m | tr -d ' ')" -le 61
S9_DUTY="$(cd "$S9_D0" && env CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$SID" bash "$S7_POKER" duty 2>&1)"; S9_DUTY_RC=$?
expect_eq "9w: session-poker.sh duty prints the whole refusal the hook kept, exit 0" "0|$(cat "$(duty_path "$S9_D0" "$SID")")" "$S9_DUTY_RC|$S9_DUTY"
expect_contains "9x: …its headline" "bionic: stop refused — ready with room: T13 T14 (dispatch, or make each wait)" "$S9_DUTY"
expect_contains "9y: …and the dispatch line" "dispatch T13,T14, or make each wait by one of four forms:" "$S9_DUTY"
expect_absent "9z: …which the window is never handed" "dispatch T13,T14" "$STOP_OUT$STOP_ERR"
S9_NONE="$(cd "$S9_D0" && env CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="a-session-never-refused-0000" bash "$S7_POKER" duty 2>&1)"
expect_eq "9w2: a session the hook never refused has no duty, and the verb says so" \
  "poker: no duty — the turn-end hook has named none in this session" "$S9_NONE"

S9_LED0="$(stop_led "$S9_D0/.bionic/docs/record/wave-09-fixture")"
expect_contains "9p: a turn that launched nothing leaves both ready rows idle" "|launched=|idle=T13,T14|" "$S9_LED0"

S9_D8="$(s9_fixture)"
S9_P8="$S9_D8/.bionic/docs/plans/epic-99-fixture/wave-09-fixture.plan.md"
for _s9_i in 101 102 103 104 105 106; do
  printf '| T%s | 4 | build | more | — | 15m | REQ-x | x%s.sh | — |\n' "$_s9_i" "$_s9_i" >> "$S9_P8"
done
S9_TX8="$(mktemp)"; s9_transcript "$S9_TX8"
BIONIC_PROBE_CORES=16 s7_fire "$S9_D8" "$S9_TX8"
expect_eq "9j: eight ready rows still refuse through the duty, not a refuse-call error" "duty" \
  "$(verdict_of)"
expect_true "9l: …and keeps to 100 columns" test "$(printf '%s' "$(s9_headline)" | LC_ALL=en_US.UTF-8 wc -m | tr -d ' ')" -le 100
expect_contains "9m: …while the reason names every row" "T106" "$(reason_of)"

# 8.0 busy cores of 8 is over the gate's width at any share below 100 (92 x 8 / 100 less the reserve of 1 = 6.36): the
# wall owes no row, and no ready row is idle while no slot is free.
S9_DG="$(s9_fixture)"; writer_at_work "$S9_DG" "$S9_DG/.bionic/docs/plans/epic-99-fixture/wave-09-fixture.plan.md"
S9_TXG="$(mktemp)"; s9_transcript "$S9_TXG"
BIONIC_PROBE_BUSY_CORES=8.0 s7_fire "$S9_DG" "$S9_TXG"
S9_LEDG="$(stop_led "$S9_DG/.bionic/docs/record/wave-09-fixture")"
expect_contains "9q: with no room at the gate no ready row is idle (9p, the same fixture with room, names both)" "|idle=|" "$S9_LEDG"
expect_absent "9s: …and the wall refuses no fill" "ready with room:" "$(reason_of)"
# st_reads <project> <transcript> <age of a kept figure, or -> -> what the wall names, and how often the turn's end measured
st_reads() {
  local b; b="$(mktemp -d)"; [ "$3" = - ] || echo "1 $((BIONIC_NOW_EPOCH - $3)) $((BIONIC_NOW_EPOCH - $3))" > "$b/busy"
  printf '#!/bin/bash\necho Darwin\n' > "$b/uname"; : > "$b/n"
  printf '%s\n' '#!/bin/bash' "echo x >> '$b/n'; printf ' cpu\n us sy id\n 1 1 98\n 10  0 90\n'" > "$b/iostat"; chmod +x "$b"/*
  BIONIC_PROBE_BUSY_CORES= BIONIC_BUSY_DIR="$b" PATH="$b:$PATH" s7_fire "$1" "$2"
  printf '%s %s' "$(reason_of | grep -o 'ready with room: T13 T14' | head -1)" "$(grep -c . "$b/n")"
}
S9_N="$(st_reads "$S9_DG" "$S9_TXG" 10)|$(st_reads "$S9_DG" "$S9_TXG" -)"
sed -i '' -E '/^\| T1[34] /s/—/approval:D3/' "$S9_DG/.bionic/docs/plans/epic-99-fixture/wave-09-fixture.plan.md"
expect_eq "9g: rows ready beside a writer: a figure ten seconds old names them with nothing measured, and with none kept one is; with no row ready nothing is measured" \
  "ready with room: T13 T14 0|ready with room: T13 T14 1| 0" "$S9_N|$(st_reads "$S9_DG" "$S9_TXG" -)"
unset BIONIC_NOW_EPOCH

section "PERSON: a refusal only the person can act on reaches the person, alone and beside a duty at the same turn end"
if [ "$(id -u)" -ne 0 ]; then
  PS_LINE="bionic: stop refused — the bound plan cannot be read (restore read access to the plan)"
  D=$(mkfix); chmod 000 "$D/.bionic/docs/plans/wave-01.plan.md"; fire "$D"; chmod 644 "$D/.bionic/docs/plans/wave-01.plan.md"
  expect_eq "PERSON1 the unreadable plan alone: a block, its line on the person's stream" "block|$PS_LINE" \
    "$(verdict_of)|$(printf '%s\n' "$STOP_ERR" | /usr/bin/grep -m1 '^bionic: ')"
  expect_contains "PERSON1b …the model's reason names the plan" "cannot be read: $D/.bionic/docs/plans/wave-01.plan.md" "$(reason_of)"
  D=$(mkfix); unmet_row "$D"; chmod 000 "$D/.bionic/docs/plans/wave-01.plan.md"; fire "$D"; chmod 644 "$D/.bionic/docs/plans/wave-01.plan.md"
  expect_eq "PERSON2 beside the landing duty at the same turn end: still a block, its line the person's" "block|$PS_LINE" \
    "$(verdict_of)|$(printf '%s\n' "$STOP_ERR" | /usr/bin/grep -m1 '^bionic: ')"
  expect_eq "PERSON2a …the one refusal line on the person's stream" "1" "$(refusal_lines)"
  expect_contains "PERSON2b …while the duty still binds: its line rides the model's reason" \
    "bionic: stop refused — a dispatched agent's contract is unmet (write the named artifacts)" "$(reason_of)"
  expect_contains "PERSON2c …with its detail" "LANDING CONTRACT UNMET" "$(reason_of)"
  D=$(mkfix); unmet_row "$D"; fire "$D"
  expect_eq "PERSON3 the same fixture with the plan readable: the landing refusal is a duty" "duty" "$(verdict_of)"
else
  printf 'SKIPPED: the unreadable-plan case needs a non-root uid (root reads mode 000)\n' >&2
fi

section "GAP: one width fact and one refusal — the wall asks the gate as the tick does, and names every unanswered row once (wave-36 T32; D13, AC-7.1)"

# The wall's room is the gate's answer to the tick's own question. The reading is pinned for tick and wall alike: 8 cores
# at share 92 less a reserve of one core is 6.36 cores of room; a busy 6.0 leaves room for one writer, 8.0 for none.
gap_fixture() {  # -> project dir; a page at 15 with three pending writer rows T13 T14 T15 reading their kind's default, an empty roster
  local d
  d=$(cd "$(mktemp -d)" && pwd -P)
  mkdir -p "$d/.bionic/tmp" "$d/.bionic/docs/plans/epic-99-fixture"
  ( cd "$d" && git init -q . 2>/dev/null )
  { printf -- '---\ngoverning-skill: superpowers:writing-plans\ncanonical_sdlc_version: 14\n---\n\n# fixture plan\n\n'
    printf '## SDLC State\n\ncurrent: 4\napproved-by: fixture 2026-10-04T00:00Z "approved"\n\n'
    printf -- '- Step 4: opened\n  worktree: .worktrees/37-fixture\n  base-sha: abc1234\n  branch: wave/37-fixture\n\n'
    printf '## Tasks\n\n'
    printf '| id | step | kind | task | agent | deps | size | serves | Files | status | reads |\n'
    printf '|---|---|---|---|---|---|---|---|---|---|---|\n'
    printf '| T13 | 4 | build | first | implementor | — | 15m | REQ-x | a.sh | pending |  |\n'
    printf '| T14 | 4 | build | second | implementor | — | 15m | REQ-x | b.sh | pending |  |\n'
    printf '| T15 | 4 | build | third | implementor | — | 15m | REQ-x | c.sh | pending |  |\n'
  } > "$d/.bionic/docs/plans/epic-99-fixture/wave-37-fixture.plan.md"
  sp_at15 "$d/.bionic/docs/plans/epic-99-fixture/wave-37-fixture.plan.md"
  bound_marker "$d" "$SID" "$d/.bionic/docs/plans/epic-99-fixture/wave-37-fixture.plan.md"
  roster_header > "$d/.bionic/tmp/roster-$SID.state"
  landed_cost 0.3 "$d"
  printf '%s' "$d"
}
gap_tick() {  # <project> <busy cores> -> the real tick's output on that reading
  local home
  home=$(cd "$(mktemp -d)" && pwd -P)
  ( cd "$1" && env HOME="$home" CLAUDE_CONFIG_DIR="" CLAUDE_CODE_SESSION_ID="$SID" \
      BIONIC_PROBE_FREE_MB=8192 BIONIC_PROBE_LOAD_1M=1.0 \
      BIONIC_PROBE_BUSY_CORES="$2" \
      bash "$S7_POKER" tick 2>/dev/null )
}
gap_led() { stop_led "$1/.bionic/docs/record/wave-37-fixture"; }
require_helpers gap_fixture gap_tick gap_led s7_transcript s7_fire s9_headline

GAP_D1="$(gap_fixture)"; writer_at_work "$GAP_D1" "$GAP_D1/.bionic/docs/plans/epic-99-fixture/wave-37-fixture.plan.md"
GAP_T1="$(gap_tick "$GAP_D1" 8.0)"
GAP_X1="$(mktemp)"; s7_transcript "$GAP_X1" "$GAP_T1"
BIONIC_PROBE_BUSY_CORES=8.0 s7_fire "$GAP_D1" "$GAP_X1"
expect_contains "GAP1b meta: the wall read the turn — its stop event is there" "run/v1|ev=stop|" "$(gap_led "$GAP_D1" | tail -1)"
expect_contains "GAP1c …with no slot free, so no ready row is idle (GAP2b names three)" "|idle=|" "$(gap_led "$GAP_D1" | tail -1)"
expect_eq "GAP1d the tick's no-room turn passes at stop" "" "$(verdict_of)"

GAP_D2="$(gap_fixture)"
GAP_T2="$(gap_tick "$GAP_D2" 6.0)"
expect_contains "GAP2a precondition: the tick on this reading offers exactly one row" \
  "poker: FILL T13" "$GAP_T2"
expect_absent "GAP2a2 …and only one" "poker: FILL T13 T14" "$GAP_T2"
GAP_X2="$(mktemp)"; s7_transcript "$GAP_X2" "$GAP_T2"
BIONIC_PROBE_BUSY_CORES=6.0 s7_fire "$GAP_D2" "$GAP_X2"
expect_contains "GAP2b meta: the wall found a slot free on the same reading, so the three ready rows are idle" "|idle=T13,T14,T15|" "$(gap_led "$GAP_D2" | tail -1)"
expect_eq "GAP2c the turn is refused, a duty" "duty" "$(verdict_of)"
GAP_LINE="$(s9_headline)"
expect_true "GAP2e …under 100 columns" \
  test "$(printf '%s' "$GAP_LINE" | LC_ALL=en_US.UTF-8 wc -m | tr -d ' ')" -lt 100
expect_contains "GAP2f the model's copy names all three rows, comma-joined, in one dispatch line" \
  "dispatch T13,T14,T15, or make each wait by one of four forms:" "$(reason_of)"
expect_eq "GAP2g …and is the line, a blank, that dispatch line and the four forms, nothing else" "7" \
  "$(reason_of | awk 'END { print NR }')"
expect_contains "GAP2h meta: the reason is the refusal's" "ready with room: T13 T14 T15" "$(reason_of)"
expect_absent "GAP2i …and the six-line paragraph is gone" "Fillable gap" "$(reason_of)"
expect_contains "GAP2j the tick that offered one row names the two behind the gap" \
  "behind the gap: T14 T15" "$GAP_T2"
expect_absent "GAP2k …and the tick names no decline" "decline" "$GAP_T2"

expect_contains "GAP3a precondition: the reason holds the ruling form, an edit of the deps cell" \
  "a read of a ruling: edit ID's deps cell in the plan to add approval:DN" "$(reason_of)"
GAP_P2="$GAP_D2/.bionic/docs/plans/epic-99-fixture/wave-37-fixture.plan.md"
sed -i '' -E '/^\| T1[345] \|/s/^(\| T1[345] \| 4 \| build \| [a-z]+ \|) — \|/\1 approval:D3 |/' "$GAP_P2"
expect_contains "GAP3c …on every row the edit names" "| approval:D3 | 15m |" "$(grep -F '| T15 |' "$GAP_P2")"
GAP_X3="$(mktemp)"
jq -nc '{type:"user",uuid:"u-gap3",isSidechain:false,timestamp:"2026-09-19T00:01:00Z",message:{role:"user",content:"carry on"}}' > "$GAP_X3"
BIONIC_PROBE_BUSY_CORES=6.0 s7_fire "$GAP_D2" "$GAP_X3"
expect_contains "GAP3d meta: the wall read the next turn, its ledger line is that turn's" "|turn=u-gap3|" "$(gap_led "$GAP_D2" | tail -1)"
expect_contains "GAP3e …and no ready row idle" "|idle=|" "$(gap_led "$GAP_D2" | tail -1)"
expect_eq "GAP3f the rows wait on the ruling: the turn passes" "" \
  "$(verdict_of)"

# A test that waits with none running has waited longer than any ran, so the gate gives no room beside an agent; with none at
# work the tick still offers a row. The holder is this suite's own shell, never a sleep (shell-lint's clock census).
GAP4_GATE="$(cd "$(mktemp -d)" && pwd -P)/gate"; mkdir -p "$GAP4_GATE/requests" "$GAP4_GATE/cost"
GAP4_HOLDER=$$
cp "$STOP_GATE/cost/landed" "$GAP4_GATE/cost/landed"
GAP4_START="$(bash -c '. "$1/payload/scripts/lib/slots.sh" && _slots_since "$2"' _ "$BIONIC_SCRIPTS_DIR" "$GAP4_HOLDER")"
printf 'key=a.test.sh\nkind=landing\nwho=%s:wx-T1\ntree=/\nasked=1000\nholder=%s:%s\n' \
  "$SID" "$GAP4_HOLDER" "$GAP4_START" > "$GAP4_GATE/requests/1"
GAP_D4="$(gap_fixture)"
GAP_T4="$(BIONIC_GATE_DIR="$GAP4_GATE" gap_tick "$GAP_D4" 1.0)"
expect_eq "GAP4-pre the request is still open after the tick: its holder lives, nothing ended it" "open" \
  "$(grep -q '^ended=' "$GAP4_GATE/requests/1" 2>/dev/null && echo ended || { [ -s "$GAP4_GATE/requests/1" ] && echo open; })"
GAP4_LINE="$(printf '%s\n' "$GAP_T4" | grep -F 'poker: gate ' | head -n 1)"
expect_nonempty "GAP4a precondition: the tick printed its gate line" "$GAP4_LINE"
expect_contains "GAP4b …which counts the one waiting request and gives no room: it waits and none runs" \
  "waiting=1 room=no" "$GAP4_LINE"
expect_contains "GAP4c …and with no agent at work the tick offers FILL all the same" "poker: FILL T13" "$GAP_T4"
# bash runs a here-string's command substitution under a builtin's temporary IFS, so `IFS=<tab> read … <<< "$(gate_state)"`
# has no space in IFS; the padded start ps prints must still match the record, or a live holder reads as dead.
GAP4_TAB="$( . "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/gate.sh" && export BIONIC_GATE_DIR="$GAP4_GATE" \
  && IFS='	' read -r GAP4_TL <<< "$(gate_state)" && printf '%s' "$GAP4_TL" )"
expect_contains "GAP4d a gate read under a tab IFS counts the request waiting: its holder lives" "waiting=1" "$GAP4_TAB"
expect_eq "GAP4e …and leaves it open" "open" \
  "$(grep -q '^ended=' "$GAP4_GATE/requests/1" 2>/dev/null && echo ended || { [ -s "$GAP4_GATE/requests/1" ] && echo open; })"

section "LOAD: over the line with no room, the tick only holds: no writer is stopped, no row returned, none offered, an admitted run kept"

# The load is limited at the door: the gate offers no row and admits no run while the room is closed. A writer's session
# is never stopped for it, so its row stays active and its admitted run is its own.
load_fixture() {  # <active rows> -> project dir; the first <n> of T13 T14 T15 active and rostered
  local d p n=0 id
  d="$(gap_fixture)"; p="$d/.bionic/docs/plans/epic-99-fixture/wave-37-fixture.plan.md"
  for id in T13 T14 T15; do
    n=$((n + 1)); [ "$n" -le "$1" ] || break
    bash -c '. "$1/log.sh" && RUN_LOG="$2" log_append dispatch "row=$3" "name=wl-$3" brief=b sum=s' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$(run_log "$p")" "$id"
    roster_row_fixture session="$SID" name="wl-$id" agent_id="a-wl-$id" launched_at="2026-11-01T00:0${n}:00Z" \
      subagent_type=bionic:senior-implementor deliverable="never-$id.md" plan="$p" >> "$d/.bionic/tmp/roster-$SID.state"
  done
  printf '%s' "$d"
}
# Each holder is a disposable process in a group of its own.
LOAD_GATE="$(cd "$(mktemp -d)" && pwd -P)/gate"; mkdir -p "$LOAD_GATE/requests" "$LOAD_GATE/cost"
load_holder() { ( set -m; tail -f /dev/null </dev/null >/dev/null 2>&1 & printf '%s' "$!" ); }
LOAD_HP="$(load_holder)"; LOAD_HA="$(load_holder)"
load_req() {  # <id> <agent> <holder pid> [<admitted line>]
  printf 'key=b.test.sh\nkind=work\nwho=%s:%s\ntree=/\nasked=1000\nholder=%s:%s\n%s' "$SID" "$2" "$3" \
    "$(bash -c '. "$1/payload/scripts/lib/slots.sh" && _slots_since "$2"' _ "$BIONIC_SCRIPTS_DIR" "$3")" "${4:-}" > "$LOAD_GATE/requests/$1"
}
load_req 1 wl-T14 "$LOAD_HA" 'admitted=1000
promise=0:1.61:60
'
load_req 2 wl-T14 "$LOAD_HP"
LOAD_D="$(load_fixture 2)"; BIONIC_GATE_DIR="$LOAD_GATE" landed_cost 0.1 "$LOAD_D"
LOAD_P="$LOAD_D/.bionic/docs/plans/epic-99-fixture/wave-37-fixture.plan.md"
load_rows() {  # -> the status of T13 T14 T15 on one line
  bash -c '. "$1/units.sh" && units_rows "$2"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$LOAD_P" \
    | awk -F'\t' '$1 ~ /^T1[345]$/ { s = s $1 "=" $10 " " } END { print s }'
}
load_orders() { cat "$LOAD_D/.bionic/tmp/stop-orders-$SID.state" 2>/dev/null | awk 'index($0, "|target=") { n++ } END { print n + 0 }'; }
load_asks() {  # -> the two requests, each open or ended
  local i; for i in 1 2; do grep -q '^ended=' "$LOAD_GATE/requests/$i" && printf 'ended ' || printf 'open '; done
}
LOAD_T="$(BIONIC_GATE_DIR="$LOAD_GATE" gap_tick "$LOAD_D" 14)"
expect_regex "LO1 meta: the gate line states the cores in use, over the machine's, and no room" 'cores=8 busy=14 .*free=0 .*room=no' "$(printf '%s\n' "$LOAD_T" | grep '^poker: gate ')"
expect_eq "LO1a AC-26.1 no writer is stood down for it" "0" "$(printf '%s\n' "$LOAD_T" | grep -c 'STANDDOWN')"
expect_eq "LO1b …no stop order is written" "0" "$(load_orders)"
expect_eq "LO1c …no row returns to pending: the two writers' rows are active, the third still pending" "T13=active T14=active T15=pending " "$(load_rows)"
expect_eq "LO1d …no writer is offered" "0" "$(printf '%s\n' "$LOAD_T" | grep -c '^poker: FILL ')"
expect_eq "LO1e …and neither ask of the writer, waiting or admitted, is ended" "open open " "$(load_asks)"
LOAD_T2="$(BIONIC_GATE_DIR="$LOAD_GATE" gap_tick "$LOAD_D" 14)"
expect_contains "LO2 meta: a second tick over the same facts prints them unchanged, its first having moved nothing" "poker: unchanged since" "$LOAD_T2"
expect_eq "LO2a AC-26.1 the second tick, the admitted run still open, says no STANDDOWN of any kind" "0" "$(printf '%s\n' "$LOAD_T2" | grep -c 'STANDDOWN')"
expect_eq "LO2b …writes no order" "0" "$(load_orders)"
expect_eq "LO2c …returns no row" "T13=active T14=active T15=pending " "$(load_rows)"
expect_eq "LO2d …and offers none" "0" "$(printf '%s\n' "$LOAD_T2" | grep -c '^poker: FILL ')"
# The readers above find what they look for: the room open offers the third row, and an order is read where one is written.
LOAD_T3="$(BIONIC_GATE_DIR="$LOAD_GATE" gap_tick "$LOAD_D" 1)"
expect_contains "LO2e the same fixture at an open room offers the pending row" " T15" "$(printf '%s\n' "$LOAD_T3" | grep '^poker: FILL ')"
( cd "$LOAD_D" && CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/stop-orders.sh" order wl-T14 --by patrol >/dev/null 2>&1 )
expect_eq "LO2f …and the order reader counts the order a patrol writes" "1" "$(load_orders)"
kill "$LOAD_HP" "$LOAD_HA" 2>/dev/null
# The code and the pages, read off the working tree.
lo3_find() { grep -rIl -e "$1" "$BIONIC_HOOKS_DIR" "$BIONIC_SCRIPTS_DIR/payload" 2>/dev/null; }
LO3_PAGE="$(grep -F 'The kinds, the person' "$BIONIC_SKILLS_DIR/canonical-sdlc/dispatch.md")"
expect_contains "LO3 meta: the search finds a name that stands, the tick's scheduler" "poker/tick.sh" "$(lo3_find tick_schedule)"
expect_eq "LO3 AC-26.2 no file holds the stand-down for the load, its hold test, its name or its words" "" \
  "$(lo3_find tick_load_standdown)$(lo3_find tick_load_held)$(lo3_find SD_LOAD_NAME)$(lo3_find 'stood down for the load')"
expect_contains "LO3c meta: the dispatch page lists the kinds, STANDDOWN, BREAK, then RETURNED" "STANDDOWN, BREAK, RETURNED," "$LO3_PAGE"
expect_absent "LO3d …and lists no kind LOAD" " LOAD," "$LO3_PAGE"

section "UB: unbound means no run — two plans, two sessions, the real Stop per session (wave-23-fixit-1810, REQ-1, AC-1.1/AC-1.2)"

# The fallback is announced, never acted on: B is unbound and p1 is the newest open plan, the state in which a gate acting
# on the fallback would charge B with A's row on every turn end.
UB_SID_A="aaaaaaaa-1111-4111-8111-aaaaaaaaaaaa"
UB_SID_B="bbbbbbbb-2222-4222-8222-bbbbbbbbbbbb"
ub_world() {  # -> the root on stdout; p1 newest, p2 older
  local d
  d=$(cd "$(mktemp -d)" && pwd -P)
  mkdir -p "$d/.bionic/tmp" "$d/.bionic/docs/plans/epic-99-ub"
  { printf -- '---\ngoverning-skill: superpowers:writing-plans\n'
    printf 'parallel-budget: writers=8 suites=2 worktrees=8 test_jobs=8 source=user\n'
    printf -- '---\n\n# p1\n\n## SDLC State\n\ncurrent: 4\napproved-by: fixture 2026-10-04T00:00Z "approved"\n\n- Step 4: in progress\n\n'
    printf '## Tasks\n\n'
    printf '| id | step | kind | task | agent | deps | size | serves | Files | status | worktree |\n'
    printf '|---|---|---|---|---|---|---|---|---|---|---|\n'
    printf '| T4 | 4 | build | the merge in flight | implementor | — | 15m | REQ-x | a.sh | landed | — |\n'
    printf '| T5 | 4 | build | the next row | implementor | T4 | 15m | REQ-x | b.sh | pending | — |\n'
  } > "$d/.bionic/docs/plans/epic-99-ub/p1.plan.md"
  { printf -- '---\ngoverning-skill: superpowers:writing-plans\n---\n\n# p2\n\n'
    printf '## SDLC State\n\ncurrent: 2\n\n- Step 2: designing\n'
  } > "$d/.bionic/docs/plans/epic-99-ub/p2.plan.md"
  sp_at15 "$d/.bionic/docs/plans/epic-99-ub/p1.plan.md"; sp_at15 "$d/.bionic/docs/plans/epic-99-ub/p2.plan.md"
  touch -t 202601010000 "$d/.bionic/docs/plans/epic-99-ub/p2.plan.md"
  bound_marker "$d" "$UB_SID_A" "$d/.bionic/docs/plans/epic-99-ub/p1.plan.md"
  unbound_marker "$d" "$UB_SID_B" none
  roster_header > "$d/.bionic/tmp/roster-$UB_SID_A.state"
  roster_header > "$d/.bionic/tmp/roster-$UB_SID_B.state"
  printf '%s' "$d"
}
ub_fire() {  # <root> <sid> — an ordinary turn that dispatched nothing, ended by a real Stop
  local home tx payload
  home=$(cd "$(mktemp -d)" && pwd -P)
  tx=$(mktemp)
  jq -nc '{type:"user",uuid:"u-ub",isSidechain:false,timestamp:"2026-10-02T19:40:00Z",message:{role:"user",content:"scope wave 21"}}' > "$tx"
  payload=$(jq -nc --arg c "$1" --arg t "$tx" --arg s "$2" \
    '{session_id:$s,transcript_path:$t,cwd:$c,hook_event_name:"Stop",stop_hook_active:false,background_tasks:[]}')
  STOP_D="$1"; STOP_SID="$2"
  STOP_OUT=$(env HOME="$home" CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$2" \
    BIONIC_PROBE_FREE_MB=8192 BIONIC_PROBE_LOAD_1M=1.0 BIONIC_PROBE_FREE_PCT=80 \
    bash "$HOOK" <<< "$payload" 2>"$STOP_ERRFILE")
  STOP_RC=$?
  STOP_ERR=$(cat "$STOP_ERRFILE" 2>/dev/null)
}
require_helpers ub_world ub_fire

export BIONIC_NOW_EPOCH=1700000000

UB_D="$(ub_world)"
UB_P1="$UB_D/.bionic/docs/plans/epic-99-ub/p1.plan.md"
expect_eq "UB0: premise — p1 is the newest open run, so it is B's fallback" \
  "fallback $UB_P1" \
  "$(bash -c '. "$1/payload/scripts/lib/run.sh" && session_run "$2" "$3"' _ "$BIONIC_SCRIPTS_DIR" "$UB_D" "$UB_SID_B")"

ub_fire "$UB_D" "$UB_SID_B"
expect_status "UB1: B (plan=none) ends its turn — exit 0" "0" "$STOP_RC"
expect_empty "UB1b: …with no block on stdout" "$STOP_OUT"
expect_absent "UB1c: …and is never told about p1's rows" "ready with room" "$STOP_ERR"
expect_absent "UB1d: …nor names T5 anywhere" "T5" "$STOP_OUT$STOP_ERR"

ub_fire "$UB_D" "$UB_SID_A"
expect_eq "UB2: A (bound to p1) is refused — the fill duty" "duty" \
  "$(verdict_of)"
expect_contains "UB2b: …naming T5 as not launched" "ready with room: T5" "$(headline_of)"
unset BIONIC_NOW_EPOCH

section "WAIT: a row waits by a dependency, a read of a ruling or an order; the refusal names the three, and a waiting row is not ready, so the turn ends"

# A wait is a fact of the plan, never a reason in prose. Each wait has a control beside it, the same fixture with the
# wait removed, which is refused.
wait_fixture() {  # <extra ## SDLC State lines, or ""> <row>... -> project dir; a reads table, bound, an empty roster
  local d extra="$1" r
  shift
  d=$(cd "$(mktemp -d)" && pwd -P)
  mkdir -p "$d/.bionic/tmp" "$d/.bionic/docs/plans/epic-99-fixture"
  ( cd "$d" && git init -q . 2>/dev/null )
  { printf -- '---\ngoverning-skill: superpowers:writing-plans\n---\n\n# fixture plan\n\n'
    printf '## SDLC State\n\ncurrent: 4\napproved-by: fixture 2026-10-04T00:00Z "approved"\n'
    [ -z "$extra" ] || printf '%s\n' "$extra"
    printf '\n- Step 4: in progress\n\n## Tasks\n\n'
    printf '| id | step | kind | task | agent | deps | size | serves | Files | status | reads |\n'
    printf '|---|---|---|---|---|---|---|---|---|---|---|\n'
    for r in "$@"; do printf '%s\n' "$r"; done
  } > "$d/.bionic/docs/plans/epic-99-fixture/wave-09-wait.plan.md"
  bound_marker "$d" "$SID" "$d/.bionic/docs/plans/epic-99-fixture/wave-09-wait.plan.md"
  roster_header > "$d/.bionic/tmp/roster-$SID.state"
  printf '%s' "$d"
}
wait_fire() {  # <project> -> the real Stop on an ordinary turn that dispatched nothing
  local tx
  tx="$(mktemp)"
  jq -nc '{type:"user",uuid:"u-wait",isSidechain:false,timestamp:"2026-10-20T00:00:00Z",message:{role:"user",content:"carry on"}}' > "$tx"
  s7_fire "$1" "$tx"
}
wait15() {  # <events, one a line, or ""> <row>... -> the project
  local d p l ev="$1" e n=0; shift; d="$(wait_fixture "")"; p="$d/.bionic/docs/plans/epic-99-fixture/wave-09-wait.plan.md"
  sp_at15 "$p" && printf '%s\n' "$@" >> "$p" || return 1
  l="$(run_log "$p")"
  while IFS= read -r e; do [ -z "$e" ] || printf 'run/v1|ev=%s|at=2026-10-20T00:%02d:00Z\n' "$e" "$((n += 1))"; done <<< "$ev" \
    >> "$l"
  seal_fixture "$p" "$l"
  printf '%s' "$d"
}
wait_led() { stop_led "$1/.bionic/docs/record/wave-09-wait"; }
wait_decision() { verdict_of; }
require_helpers wait_fixture wait15 wait_fire wait_led wait_decision s7_fire reason_of sp_at15

WT_READY='| T13 | 4 | build | ready | — | 15m | REQ-x | a.sh | — |'
WT_D3='| T13 | 4 | build | reads a ruling | approval:D3 | 15m | REQ-x | a.sh | — |'
WT_RULED='| T13 | 4 | build | reads a ruling | implementor | — | 15m | REQ-x | a.sh | pending | approval:plan, approval:D3 |'
WT_REC='.bionic/docs/record/wave-09-wait/T12-held.md'

W_D1="$(wait15 "" "$WT_READY")"
wait_fire "$W_D1"
expect_eq "WAIT1 a ready row with room and nothing launched is refused" "duty" "$(wait_decision)"
W_R="$(reason_of)"
expect_contains "WAIT1b the refusal names the first form, a dependency: an edit adding the row's id to the deps cell" "a dependency: edit ID's deps cell in the plan to add RID" "$W_R"
expect_contains "WAIT1d the second, a read of a ruling, the same edit adding the decision" "a read of a ruling: edit ID's deps cell in the plan to add approval:DN" "$W_R"
expect_contains "WAIT1f the third, an order" "an order: bash " "$W_R"
expect_contains "WAIT1g …the order verb, on the user's word" "order, on the user's word" "$W_R"
expect_absent "WAIT1h …and no decline anywhere in the refusal" "decline" "$W_R$STOP_ERR"
expect_contains "WAIT1i the refusal's line names the row and the fix" "ready with room: T13 (dispatch, or make each wait)" "$(headline_of)"

W_D2="$(wait15 "" "$WT_D3")"
wait_fire "$W_D2"
expect_contains "WAIT2 meta: the wall read the turn, its stop event is there" "run/v1|ev=stop|" "$(wait_led "$W_D2" | tail -1)"
expect_contains "WAIT2b …and the row reading the unruled D3 is not ready, so not idle" "|idle=|" "$(wait_led "$W_D2" | tail -1)"
expect_eq "WAIT2c the turn ends: no refusal" "" "$(wait_decision)"
W_D2R="$(wait15 "" "$WT_D3")"; bash -c '. "$1/proof.sh" && proof_approval_event "$2" D3 by=fixture said=go' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$W_D2R/.bionic/docs/plans/epic-99-fixture/wave-09-wait.plan.md"
wait_fire "$W_D2R"
expect_eq "WAIT2d the control: D3 ruled, the same row is ready and refused" "duty" "$(wait_decision)"
expect_contains "WAIT2e …naming it" "ready with room: T13" "$(headline_of)"

WT_T12="| T12 | 4 | build | the open row | — | 15m | REQ-x | $WT_REC, z.sh | — |"
WT_T13='| T13 | 4 | build | waits on T12 | T12 | 15m | REQ-x | a.sh | — |'
W_D3="$(wait15 'dispatch|row=T12|name=w9-T12' "$WT_T12" "$WT_T13")"
wait_fire "$W_D3"
expect_contains "WAIT3 meta: the wall read the turn" "run/v1|ev=stop|" "$(wait_led "$W_D3" | tail -1)"
expect_contains "WAIT3b …and the row waiting on the open T12 is not ready, so not idle" "|idle=|" "$(wait_led "$W_D3" | tail -1)"
expect_eq "WAIT3c the turn ends: no refusal" "" "$(wait_decision)"
W_D3L="$(wait15 'dispatch|row=T12|name=w9-T12
published|row=T12' "$WT_T12" "$WT_T13")"
wait_fire "$W_D3L"
expect_eq "WAIT3d the control: T12 landed, T13 is ready and refused" "duty" "$(wait_decision)"
expect_contains "WAIT3e …naming it" "ready with room: T13" "$(headline_of)"

W_D4="$(wait15 'order|act=given|said=hold the fleet while I read' "$WT_READY")"
wait_fire "$W_D4"
expect_contains "WAIT4 meta: the wall read the turn" "run/v1|ev=stop|" "$(wait_led "$W_D4" | tail -1)"
expect_contains "WAIT4b …and under the open order no row is ready, so none idle" "|idle=|" "$(wait_led "$W_D4" | tail -1)"
expect_eq "WAIT4c the turn ends: no refusal" "" "$(wait_decision)"
W_D4L="$(wait15 'order|act=given|said=hold the fleet while I read
order|act=lifted|said=hold the fleet while I read' "$WT_READY")"
wait_fire "$W_D4L"
expect_eq "WAIT4d the control: the order lifted, the row is ready and refused" "duty" "$(wait_decision)"
expect_contains "WAIT4e …naming it" "ready with room: T13" "$(headline_of)"

section "HOLD-NAMED: the refusal names holding a row on purpose, ext:NAME, among the ways to wait (AC-29.5)"
# fails-when: the refusal lists the other ways and leaves the hold out.
H_D="$(wait15 "" "$WT_READY")"; wait_fire "$H_D"
expect_contains "HN-1 the refusal names the hold and its edit" \
  "a hold on purpose: edit ID's deps cell in the plan to add ext:NAME (NAME: what it waits for)" "$(reason_of)"
H_S="$(wait15 "" "$WT_READY")"; echo done > "$H_S/l.md"
roster_row_fixture status=intended session="$SID" name=w-sd agent_id= deliverable="$H_S/l.md" >> "$H_S/.bionic/tmp/roster-$SID.state"
( cd "$H_S" && CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/stop-orders.sh" order w-sd --by patrol >/dev/null 2>&1 )
wait_fire "$H_S"
expect_contains "HN-2 beside a stand-down too" "or a hold on purpose (add ext:NAME to it)" "$(reason_of)"

section "GONE: no verb records a wait in prose: decline is an unknown verb, and nothing writes a decline or a lapse"

# A run's old fill ledger keeps its decline and lapse lines, which the hand-holds count still reads as history; every other
# hit of the three shapes in shipped code is a writer or a reader of the reply form.
GONE_POKER="${BIONIC_HOOKS_DIR}/session-poker.sh"
GONE_HITS="$(/usr/bin/grep -rlE 'state=decline|state=lapsed|fill-declined' "$BIONIC_HOOKS_DIR" "$BIONIC_SCRIPTS_DIR/payload/scripts" 2>/dev/null \
  | sed "s#^$BIONIC_SCRIPTS_DIR/##" | sort -u)"
expect_contains "GONE1 the grep reads the shipped tree: the hand-holds reader is found" "hooks/poker/line.sh" "$GONE_HITS"
expect_eq "GONE1b …and is the only hit" "hooks/poker/line.sh" "$GONE_HITS"

GONE_OUT="$(cd "$(mktemp -d)" && env CLAUDE_CODE_SESSION_ID="$SID" bash "$GONE_POKER" decline T1 'why they wait' 2>&1)"
GONE_RC=$?
expect_eq "GONE2 the decline verb exits as any unknown verb does" "2" "$GONE_RC"
expect_contains "GONE2b …and says it is unknown" "unknown verb: decline" "$GONE_OUT"

section "LOG: the wall reads the run's step, approval and order from its facts, as the tick does, so a fact the log alone holds moves the ready-with-room verdict"

log_fixture() {  # <log line>... -> the project
  local d p l; d="$(s9_fixture)"; p="$d/.bionic/docs/plans/epic-99-fixture/wave-09-fixture.plan.md"; l="$(run_log "$p")"
  mkdir -p "${l%/*}"; printf '%s\n' "$@" > "$l"
  seal_fixture "$p" "$l"
  printf '%s' "$d"
}
LOG_FACTS=('run/v1|ev=step|n=4|at=2026-11-01T00:00:01Z' 'run/v1|ev=approval|key=step3|by=me|at=2026-11-01T00:00:02Z')
LOG_TX="$(mktemp)"; s9_transcript "$LOG_TX"
LOG_D1="$(log_fixture "${LOG_FACTS[@]}")"
s7_fire "$LOG_D1" "$LOG_TX"
expect_contains "LOG1 the approval the log alone holds readies both rows: the turn is refused" "ready with room: T13 T14 (" "$(s9_headline)"
LOG_D2="$(log_fixture "${LOG_FACTS[@]}" 'run/v1|ev=order|act=given|said=hold the run|at=2026-11-01T00:00:03Z')"
s7_fire "$LOG_D2" "$LOG_TX"
expect_contains "LOG2 meta: under the order the wall read the turn and found no ready row idle" "|current=4|launched=|idle=|" \
  "$(stop_led "$LOG_D2/.bionic/docs/record/wave-09-fixture" | tail -1)"
expect_eq "LOG3 …so the turn ends: the order the log alone holds stands" "" "$(verdict_of)"
LOG_P1="$LOG_D1/.bionic/docs/plans/epic-99-fixture/wave-09-fixture.plan.md"; LOG_L1="$(run_log "$LOG_P1")"
printf 'run/v1|ev=cancel|of=approval|key=step3|at=2026-11-01T00:00:03Z\n' >> "$LOG_L1"
seal_fixture "$LOG_P1" "$LOG_L1"
s7_fire "$LOG_D1" "$LOG_TX"
expect_eq "LOG4 a cancel the log appends after LOG1's approval leaves no row ready: the turn ends unrefused" "|" \
  "$(verdict_of)|$(s9_headline)"

section "OWN-PUBLISH: a ready integrate row is the orchestrator's: no turn is stopped to ask a writer for it, and a build row beside it is still asked for"
# fails-when: the fill counts the integrate row a wanted writer, so the turn that launched the one build row is refused, or
# the quiet covers a build row, so a turn that launched nothing is not refused for T16.
# T15 is ready once the build rows have landed and the tick's digest holds the facts covered; a docs-only build row holds no head, so T15 does not wait on it.
op_fixture() {  # -> the project
  local d p l
  d="$(s9_fixture '| T15 | 4 | integrate | merge | — | — | 15m | REQ-x | .bionic/docs/record/wave-09-fixture/T15.md | pending | — |
| T16 | 4 | build | free | implementor | — | 15m | REQ-x | .bionic/docs/record/wave-09-fixture/T16.md | pending | — |')"
  p="$d/.bionic/docs/plans/epic-99-fixture/wave-09-fixture.plan.md"; l="$(run_log "$p")"
  sed -i.bak 's/^governing-skill: .*/&\nregression: no/' "$p" && rm -f "$p.bak"
  printf '%s\n' "${LOG_FACTS[@]}" 'run/v1|ev=published|row=T13|commit=c1|by=w|at=2026-11-01T00:00:04Z' \
    'run/v1|ev=published|row=T14|commit=c2|by=w|at=2026-11-01T00:00:05Z' > "$l"
  seal_fixture "$p" "$l"
  printf 'at=2099-01-01T00:00:00Z\nfacts_state=covered\n' > "$d/.bionic/tmp/tick-digest-$SID.state"
  printf '%s' "$d"
}
OP_D="$(op_fixture)"
roster_row_fixture status=intended session="$SID" name=w9-T16 agent_id=aw9T160000000001 deliverable= >> "$OP_D/.bionic/tmp/roster-$SID.state"
OP_TX="$(mktemp)"; s9_transcript "$OP_TX" w9-T16
s7_fire "$OP_D" "$OP_TX"
OP_LED="$(stop_led "$OP_D/.bionic/docs/record/wave-09-fixture")"
expect_contains "OP-1 the integrate row is ready and not launched, beside the build row launched" "|launched=w9-T16|idle=T15|" "$OP_LED"
expect_absent "OP-3 …so the turn is not refused for the fill" "ready with room:" "$(reason_of)$STOP_ERR"
OP_D0="$(op_fixture)"; OP_TX0="$(mktemp)"; s9_transcript "$OP_TX0"
s7_fire "$OP_D0" "$OP_TX0"
expect_contains "OP-4 with the build row not launched it is asked for, alone" "ready with room: T16 (" "$(s9_headline)"
expect_absent "OP-5 …the integrate row named in neither the headline nor the reason" "T15" "$(s9_headline)$(reason_of | sed -E 's#[^ ]*session-poker\.sh##g')"

section "ONE: a turn's end is one begin line, written before its first check, and one stop event with the seconds of each check, the reader's answer at 15; a log it cannot write changes nothing the hook says"
# fails-when: the begin line is written after the first check's read of the log (ONE5d), or a check's seconds go
# unwritten (ONE5a). An `awk` first on PATH counts the begin lines standing at the log's first fold.

one_fixture() {  # -> project, its page at 15
  local d p; d="$(wait_fixture "" "$WT_RULED")"; p="$d/.bionic/docs/plans/epic-99-fixture/wave-09-wait.plan.md"
  sp_at15 "$p"; printf '%s' "$d"
}
one_stop() {  # <project> <turn uuid>
  local tx; tx="$(mktemp)"
  jq -nc --arg u "$2" '{type:"user",uuid:$u,isSidechain:false,timestamp:"2026-10-20T00:00:00Z",message:{role:"user",content:"carry on"}}' > "$tx"
  s7_fire "$1" "$tx"
}
one_turn() { bash "$BIONIC_SCRIPTS_DIR/payload/scripts/reader.sh" "$1/.bionic/docs/plans/epic-99-fixture/wave-09-wait.plan.md" stop 2>/dev/null | /usr/bin/grep '^turn='; }
one_ev() { stop_led "$1/.bionic/docs/record/wave-09-wait" | tail -1 | log_untag; }
one_begun() { /usr/bin/grep '^run/v1|ev=begin|' "$1" | log_untag; }  # <log>
ONE_SECS="$(printf '%s:[0-9]+[.][0-9]+,' stop_fill_ledger stop_context_spend stop_landing_gate stop_patrol_duties stop_patrol_revive)"; ONE_SECS="${ONE_SECS%,}"
require_helpers one_fixture one_stop one_turn one_ev one_begun wait_fixture wait15 s7_fire sp_at15

ONE_SEAM="$(cd "$(mktemp -d)" && pwd -P)"; export ONE_SEEN="$ONE_SEAM/seen" ONE_LOG
printf '#!/bin/bash\ncase "$*" in *"rf_ids(ids)"*) [ -e "$ONE_SEEN" ] || /usr/bin/grep -c "|ev=begin|" "$ONE_LOG" > "$ONE_SEEN" ;; esac\nexec /usr/bin/awk "$@"\n' \
  > "$ONE_SEAM/awk"; chmod +x "$ONE_SEAM/awk"
ONE_F="$(one_fixture)"; ONE_LOG="$(run_log "$ONE_F/.bionic/docs/plans/epic-99-fixture/wave-09-wait.plan.md")"
one_stop "$ONE_F" u-one-before   # the first append takes the log into the tool's home, a read of its own
PATH="$ONE_SEAM:$PATH" one_stop "$ONE_F" u-one-after
expect_eq "ONE4 at 15 the turn just ended is the reader's stop" "turn=u-one-after" "$(one_turn "$ONE_F")"
expect_contains "ONE5 …written to the run's log as its stop event" "|turn=u-one-after|" "$(one_ev "$ONE_F")"
expect_regex "ONE5a …the recorder's fields in their order and the appender's instant last" \
  "^run/v1\|ev=stop\|session=$SID\|turn=u-one-after\|current=4\|launched=\|idle=[^|]*\|secs=$ONE_SECS\|at=[0-9-]+T[0-9:]+Z$" \
  "$(one_ev "$ONE_F")"
expect_regex "ONE5c …and one begin line, naming the same turn" "^run/v1\|ev=begin\|what=stop\|session=$SID\|turn=u-one-after\|at=[0-9-]+T[0-9:]+Z$" \
  "$(one_begun "$ONE_LOG" | /usr/bin/grep -v '|turn=u-one-before|')"
expect_eq "ONE5d …which stood, with the turn before's, when the first check read the run's log" 2 "$(cat "$ONE_SEEN" 2>/dev/null)"
expect_false "ONE5b …and to no fill ledger" test -e "$ONE_F/.bionic/docs/record/wave-09-wait/fill-ledger.log"

ONE_W="$(wait15 "" "$WT_D3")"
one_stop "$ONE_W" u-one-w
expect_eq "ONE6 the control: a writable log, exit 0 and silent" "0||" "$STOP_RC|$STOP_OUT|$STOP_ERR"
expect_contains "ONE6b …and the turn's end is recorded" "|turn=u-one-w|" "$(one_ev "$ONE_W")"
ONE_R="$(wait15 "" "$WT_D3")"; ONE_RL="$(run_log "$ONE_R/.bionic/docs/plans/epic-99-fixture/wave-09-wait.plan.md")"; chmod a-w "$ONE_RL"
one_stop "$ONE_R" u-one-r
expect_eq "ONE7 a log that cannot be written: the same exit 0 and silence" "0||" "$STOP_RC|$STOP_OUT|$STOP_ERR"
expect_eq "ONE7b …and nothing is recorded (ONE5c and ONE6b read the same lines)" "" "$(one_ev "$ONE_R")$(one_begun "$ONE_RL")"
chmod u+w "$ONE_RL"
ONE_P="$(wait15 "" "$WT_D3")"; rm -rf "$ONE_P/.git"
ONE_PB="$(cd "$ONE_P" && find . -type f | sort)"
one_stop "$ONE_P" u-one-p
expect_eq "ONE8 a plain directory: the same exit 0 and silence" "0||" "$STOP_RC|$STOP_OUT|$STOP_ERR"
expect_eq "ONE8b …and no file is written in it (ONE6b reads the checkout's event)" "$ONE_PB" "$(cd "$ONE_P" && find . -type f | sort)"

section "READS: one fold a turn end, at 4 or 40 rows landed"
rd() {  # <landed> -> `<log sums> <facts_state asks> <whole reads of the log>`
  local d n=0 h p l; d=$(cd "$(mktemp -d)" && pwd -P); p=$d/.bionic/docs/plans/w.plan.md
  mkdir -p "${p%/*}" $d/.bionic/tmp; git -C $d init -qb w; git -C $d commit -qm b --allow-empty; h=$(git -C $d rev-parse w)
  { printf -- '---\nrigor: double\nscale: wave\nbase-sha: %s\nworking-branch: w\n---\ncurrent: 5\napproved-by: f\n## Tasks\n| id | step | kind | task | deps | status |\n' $h
    while [ $((n += 1)) -le $1 ]; do echo "| T$n | 4 | build | r | - | landed |"; done
    echo '| T91 | 6 | review | r · questions: evidence | - | pending |'; echo '| T92 | 7 | doc | r | T91 | pending |'; } > $p
  sp_at15 $p; l=$(run_log $p); echo "run/v1|ev=proof|kind=review|head=$h|question=evidence|result=pass|at=2026-10-04T01:00:00Z" >> $l
  seal_fixture $p $l; bound_marker $d $SID $p; BIONIC_COUNT=$d/c s7_fire $d $S9_TX0; echo $(grep -c '^sum _proof_f' $d/c) $(grep -c '^facts f' $d/c) $(grep -Ec '^bytes (reader_events|reader_q_log) ' $d/c)
}
RD_4=$(rd 4)
expect_eq "READS1 as many sums, asks and reads of the log at 40 rows as 4" "$RD_4" "$(rd 40)"
expect_true "READS2 …at most two sums and one facts ask ($RD_4)" /bin/bash -c 'case "$1" in [012]" 1 "*) ;; *) exit 1 ;; esac' _ "$RD_4"
RD_L=${RD_4##* }
expect_true "READS2b …and the counter records the turn end's whole reads of the log, one or two ($RD_L)" /bin/bash -c 'case "$1" in [12]) ;; *) exit 1 ;; esac' _ "$RD_L"

section "SESS: a long session list is cheap — the step reading prefixes 1,000 sessions in processor time that grows with the list, not its cube"
# A substitution over the list took 53 s of one processor on the system bash (3.2) at 1,000 lines; the limit is processor time, not a
# clock, so a loaded machine cannot fail the linear reading and the cubic one is killed whatever the load.
# fails-when: the order and sessions lines are prefixed by a pattern substitution over the whole list.
sess_world() {  # <n> -> a git repository holding a run at 15 whose log has <n> distinct bind events; prints its plan's path
  local d p l; d=$(cd "$(mktemp -d)" && pwd -P); p=$d/docs/plans/epic-x/sess.plan.md
  mkdir -p "${p%/*}"; git -C "$d" init -qb w
  printf -- '---\ncanonical_sdlc_version: 15\n---\n\n# sess\n' > "$p"; l="$(run_log "$p")"; mkdir -p "${l%/*}"
  { printf 'run/v1|ev=step|n=4|at=2026-10-04T00:01:00Z\n'
    awk -v n="$1" 'BEGIN { for (i = 1; i <= n; i++) printf "run/v1|ev=bind|session=long-%05d|by=engage|at=2026-10-02T00:00:00Z\n", i }'; } > "$l"
  seal_fixture "$p" "$l"; printf '%s' "$p"
}
sess_read() {  # <plan> <seconds of processor time> -> "<sessions lines>|<order answer>" of one step reading in a child shell under that limit
  ( ulimit -t "$2"; TMPDIR="$(mktemp -d)" bash -c '. "$1/lib/proof.sh" && proof_step_held "$2" >/dev/null || exit 3
    printf "%s|%s" "$(printf "%s\n" "$_PROOF_PLACE_SESSIONS" | /usr/bin/grep -c "|ev=bind|")" "$_PROOF_PLACE_ORDER"' _ "${BIONIC_SCRIPTS_DIR}/payload/scripts" "$1" 2>/dev/null )
}
SESS_P="$(sess_world 1000)"
SESS_OUT="$(sess_read "$SESS_P" 10)"; SESS_RC=$?
expect_eq "SESS1 control: the reading holds all 1,000 sessions lines, and the run's order answer beside them" "1000|order=none" "$SESS_OUT"
expect_eq "SESS2 …within 10 s of processor time (a kill reads 137 or 152)" "0" "$SESS_RC"

section "GUARD: the stop guard's words, its roster writes and the agent guard's check are the stop library's, each called in a shell of its own"

GL="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"
gcall() { bash -c '. "$1/refuse.sh" && . "$1/roster.sh" && . "$1/context.sh" && . "$1/stop.sh" || exit 9; shift; "$@"' _ "$GL" "$@"; }
GD="$(mktemp -d "${TMPDIR:-/tmp}/stop-guard-lib.XXXXXX")"
expect_eq "GD1 each key says the guard's fact and fix" "$(printf '%s\n' \
  'the stop guard did not finish in 7 s (stop again)' 'this stop names no target (name the agent to stop)' \
  'this stop carries no transcript path (run /bionic:doctor)' 'the state directory is a symlink (remove that symlink)' \
  'the stop could not be recorded (make the roster writable)' 'this target is on no roster row of this session (name a rostered agent or id)' \
  'that name has more than one live row (name the full agent id)' 'that alias is not accepted for this agent (use the agent'"'"'s own name)' \
  'the session roster carries no id for it (stop it yourself or order it)')" \
  "$(gcall eval 'for k in deadline no-target no-transcript state-link unrecorded no-row ambiguous alias no-id; do stop_guard_say "$k" /h 7 || echo "rc=$?"; printf "%s (%s)\n" "$SG_FACT" "$SG_FIX"; done')"
expect_eq "GD2 an unknown key says nothing and returns 2" "2||" "$(gcall eval 'stop_guard_say nosuch /h; printf "%s|%s|%s" "$?" "$SG_FACT" "$SG_DETAIL"')"
expect_eq "GD3 a frame key's detail is the reason, then the look and the order" "Target 'victim' is on no roster row of this session and wears no agent-address or
background-bash-task-id shape, so this gate cannot tell which Agent-tool dispatch,
if any, it names (REQ-5, D8).
A stop is irreversible, and a wave is active.

This gate took its own look at the target. To read the whole evidence tier yourself:

Fix: bash /h/stop-check.sh victim
     (pass each contracted deliverable path as a further argument)

If a human ordered this stop, it executes — record the order and stop again:
     bash /h/stop-orders.sh order victim
A stop the human performs themselves does not reach this gate at all." "$(gcall eval 'stop_guard_say no-row /h victim; printf "%s" "$SG_DETAIL"')"
GD_ERR="$(gcall stop_guard_refuse no-target /h "" 2>&1 | head -1)"; GD_RC="$(gcall stop_guard_refuse no-target /h "" 2>/dev/null; echo $?)"
expect_eq "GD4 a refusal exits 2, its first line the guard's" "2|bionic: stop refused — this stop names no target (name the agent to stop)" "$GD_RC|$GD_ERR"
gcall stop_guard_unrostered_write "$GD/roster.state" s1 ghost "seen on the panel"; GD_RC=$?
expect_eq "GD5 an unrostered stop is written as a closed row under the roster's header, mode 600" \
  "0|600|# bionic session roster — schema roster-state/v1 — machine-local, safe to delete|roster-state/v1|status=closed|session=s1|name=ghost|agent_id=|launched_at=T|subagent_type=|model=|deliverable=|source=|duration=|progress=|claims=|cadence=|absent=|waiver=|reason=seen on the panel|tool_use_id=|plan=none" \
  "$GD_RC|$(stat -f %Lp "$GD/roster.state")|$(head -1 "$GD/roster.state")|$(tail -1 "$GD/roster.state" | sed 's/launched_at=[^|]*/launched_at=T/')"
printf '%s\n' 'roster-state/v1|status=identified|name=w|agent_id=aw-1|reason=old|tool_use_id=tu1' > "$GD/r2.state"
gcall stop_guard_reason_write "$GD/r2.state" aw-1 "unmet: deliverable missing; progress fresh"; GD_RC=$?
expect_eq "GD6 an alive stop's verdict is the agent's latest row again, reason= before tool_use_id=" \
  "0|roster-state/v1|status=identified|name=w|agent_id=aw-1|reason=unmet: deliverable missing; progress fresh|tool_use_id=tu1" "$GD_RC|$(tail -1 "$GD/r2.state")"
mkdir -p "$GD/p/.bionic/tmp"; : > "$GD/p/.bionic/tmp/roster-s1.state"
expect_eq "GD7 an agent's stop is armed when the session is engaged and its roster is there, and not without it" "0 1" \
  "$(GDP="$GD/p" gcall eval 'BIONIC_ROOT="$GDP" BIONIC_SID=s1 BIONIC_ENGAGED=1; stop_agent_armed; a=$?; rm "$GDP/.bionic/tmp/roster-s1.state"; stop_agent_armed; echo "$a $?"')"
printf '#!/bin/bash\necho "sweeper: $1"\necho "landing-verdict/v1|name=$2|detail=$CLAUDE_CODE_SESSION_ID $(pwd -P)"\necho "landing-verdict/v1|name=other"\n' > "$GD/sweeper.sh"
expect_eq "GD8 the verdict read is the first verdict line of the call scoped to the name, asked in the root under the session" \
  "landing-verdict/v1|name=w|detail=s1 $(cd "$GD/p" && pwd -P)" "$(gcall stop_verdict_line "$GD/p" s1 "$GD/sweeper.sh" w)"
GD_FN="$(gcall eval 'declare -f stop_guard stop_guard_unrostered_write stop_guard_reason_write $(compgen -A function _sg_)')"
expect_contains "GD9 the guard's functions are read whole" "stop_guard_refuse no-target" "$GD_FN"
expect_eq "GD9 …and none makes a temp file" "" "$(printf '%s\n' "$GD_FN" | grep -E 'mktemp|[.]tmp[.][$][$]')"
rm -rf "$GD"

section "EVENTS: the orchestrator's stop of an agent and an agent's own stop are answered here, each by its event's payload"

tworld() {  # -> TH (home), TW (repo), TTR (transcript), TSUB (subagents)
  TH=$(cd "$(mktemp -d)" && pwd -P); TW="$TH/repo"; TTR="$TH/.claude/projects/p/$SID.jsonl"; TSUB="${TTR%.jsonl}/subagents"
  mkdir -p "$TW/.bionic/tmp" "$TW/.bionic/docs/record" "$TSUB"; : > "$TTR"
  git -C "$TW" init -q; git -C "$TW" commit -q --allow-empty -m seed
  : > "$TW/.bionic/tmp/engaged-$SID.state"
}
trow() {  # <name> <agent-id> [key=value]...
  local f="$TW/.bionic/tmp/roster-$SID.state"; [ -f "$f" ] || roster_header > "$f"
  roster_row_fixture session="$SID" name="$1" agent_id="$2" launched_at=2026-08-05T00:00:00Z "${@:3}" >> "$f"
}
tlog() {  # <agent-id> [touch -t stamp] — the agent's working log, written now or backdated
  printf '{"type":"assistant","message":{"content":[{"type":"text","text":"working"}]}}\n' >> "$TSUB/agent-$1.jsonl"
  [ -z "${2:-}" ] || touch -t "$2" "$TSUB/agent-$1.jsonl"
}
ago() { date -v-"$1"S +%Y%m%d%H%M.%S 2>/dev/null || date -d "$1 seconds ago" +%Y%m%d%H%M.%S; }
tdrive() {
  ( cd "$TW" && exec env CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$SID" bash "${2:-$HOOK}" ) <<< "$1" >/dev/null 2>"$STOP_ERRFILE"; T_RC=$?
  T_ERR=$(cat "$STOP_ERRFILE"); T_LINE=$(printf '%s\n' "$T_ERR" | head -1); T_VERR=""
  [ "$T_RC" = 0 ] || T_VERR=$(cd "$TW" && env CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$SID" BIONIC_WALL_VERBOSE=1 bash "${2:-$HOOK}" <<< "$1" 2>&1 >/dev/null)
}
tpay() {  # <task_id> [tool] -> the PreToolUse payload of that tool, over the current world
  jq -nc --arg s "$SID" --arg t "$TTR" --arg c "$TW" --arg k "$1" --arg n "${2:-TaskStop}" \
    '{session_id:$s,transcript_path:$t,cwd:$c,hook_event_name:"PreToolUse",tool_name:$n,
      tool_input:{task_id:$k,command:"ls -la && git status",file_path:"/tmp/x"},tool_use_id:"toolu_T"}'
}
tstop() { tdrive "$(tpay "$1")" "${2:-}"; }

tworld; trow quiet-reviewer aquiet-reviewer-deadbeefdeadbeef; tlog aquiet-reviewer-deadbeefdeadbeef
T_TMP=$(ls -A "$TW/.bionic/tmp")
for t in Read Bash Agent; do
  tdrive "$(tpay quiet-reviewer "$t")"
  expect_eq "EV1 $t's PreToolUse is no stop: exit 0, silent, and the state directory as it was" "0||$T_TMP" "$T_RC|$T_ERR|$(ls -A "$TW/.bionic/tmp")"
done
tstop ghost-name
expect_eq "EV1 …while TaskStop's, over the same world, is judged: a name on no roster row is refused" \
  "2|bionic: stop refused — this target is on no roster row of this session (name a rostered agent or id)" "$T_RC|$T_LINE"
EVA="$(cd "$(mktemp -d)" && pwd -P)"; cp "$HOOK" "$EVA/stop.sh"
tdrive "$(tpay quiet-reviewer Bash)" "$EVA/stop.sh"
expect_eq "EV2 the hook alone, with no library: another tool still passes, since relevance comes first" "0|" "$T_RC|$T_ERR"
tdrive "$(tpay quiet-reviewer)" "$EVA/stop.sh"
expect_eq "EV2 …and TaskStop is refused every time, re-entry or none, for want of the library" \
  "2|bionic: load refused — stop cannot load the bionic library (run /bionic:doctor)" "$T_RC|$T_ERR"

tdrive 'not json at all'
expect_eq "EV3 a payload that is not JSON, in an engaged session, is refused as nothing to read" "2|1" \
  "$T_RC|$(printf '%s' "$T_ERR" | grep -c 'nothing to read')"

tstop b66vjp0ok
expect_eq "BID1 a harness-spelled id with no row passes through, and says so" "0|1" "$T_RC|$(printf '%s' "$T_ERR" | grep -c PASSTHROUGH)"
tstop xq7mkd2wx; T_A=$T_RC
printf '%s\n' '{"type":"user","toolUseResult":{"stdout":"","backgroundTaskId":"xq7mkd2wx"}}' >> "$TTR"
tstop xq7mkd2wx
expect_eq "BID2 an off-shape id is refused until the transcript records it, and passes through once it does" "2|0|1" "$T_A|$T_RC|$(printf '%s' "$T_ERR" | grep -c PASSTHROUGH)"
tstop xq7mkd2
expect_status "BID2 …and a prefix of a recorded id is another id: refused" 2 "$T_RC"
trow bootstrap1 abootstrap1-8888888888888888; tlog abootstrap1-8888888888888888
tstop bootstrap1
expect_eq "BID3 a rostered name in the shell-id shape is guarded: the look's line, not the passthrough" "0|STOP ALLOWED|0" \
  "$T_RC|$(printf '%s' "$T_ERR" | grep -o 'STOP ALLOWED' | head -1)|$(printf '%s' "$T_ERR" | grep -c PASSTHROUGH)"
printf '%s\n' '{"toolUseResult":{"backgroundTaskId":"bootstrap1"}}' >> "$TTR"
tstop bootstrap1
expect_eq "BID3 …even when the transcript records that string as a shell's id" "0|STOP ALLOWED|0" \
  "$T_RC|$(printf '%s' "$T_ERR" | grep -o 'STOP ALLOWED' | head -1)|$(printf '%s' "$T_ERR" | grep -c PASSTHROUGH)"
T_A=""; for k in backlog-census b66vjp0okz tvivnv41s; do tstop "$k"; T_A="$T_A$T_RC"; done
expect_eq "BID4 an unrostered name and a ten-character run are refused; the old t-spelling of nine passes" "220" "$T_A"

tworld
trow worker aworker-7777777777777777; tlog aworker-7777777777777777 202601010000
T_TMP=$(ls -A "$TW/.bionic/tmp"); tstop worker
expect_eq "LOOK1 a rostered idle target with no record anywhere is permitted, the look on stderr, nothing written" \
  "0|STOP PERMITTED|0|$T_TMP" "$T_RC|$(printf '%s' "$T_ERR" | grep -o 'STOP PERMITTED' | head -1)|$(printf '%s' "$T_ERR" | grep -c 'No observation')|$(ls -A "$TW/.bionic/tmp")"
printf 'stage 1\n' > "$TW/.bionic/tmp/busy.progress"
trow busy abusy-1212121212121212 progress=.bionic/tmp/busy.progress deliverable=.bionic/docs/record/busy.md cadence="300 seconds"
tlog abusy-1212121212121212; tstop busy
expect_status "LOOK2 alive inside its cadence with its deliverable absent: allowed" 0 "$T_RC"
expect_contains "LOOK2 fact 1, the working log's path" "agent-abusy-1212121212121212.jsonl" "$T_ERR"
expect_regex "LOOK2 fact 2, its age against the cadence the row declared" 'last write:.*inside the declared cadence of 300s' "$T_ERR"
expect_regex "LOOK2 fact 3, the progress artifact's state" 'progress: +present' "$T_ERR"
expect_contains "LOOK2 fact 4, the deliverable not written" ".bionic/docs/record/busy.md" "$T_ERR"
expect_contains "LOOK2 …and the row records the verdict as reason=" "reason=" "$(grep 'agent_id=abusy-' "$TW/.bionic/tmp/roster-$SID.state" | tail -1)"
trow busy2 abusy-1313131313131313 deliverable=.bionic/docs/record/busy2.md cadence="1 second"; tlog abusy-1313131313131313 "$(ago 60)"
tstop busy2
expect_eq "LOOK2 control: a minute of quiet against a one-second cadence is idle" "0|is idle:" "$T_RC|$(printf '%s' "$T_ERR" | grep -o 'is idle:' | head -1)"
trow quiet aquiet-2121212121212121 deliverable=.bionic/docs/record/quiet.md cadence="5 min"; tlog aquiet-2121212121212121 "$(ago 900)"
tstop quiet
expect_eq "LOOK3 (a) idle beyond its cadence: permitted, the look on stderr" "0|is idle:" "$T_RC|$(printf '%s' "$T_ERR" | grep -o 'is idle:' | head -1)"
printf 'the artifact\n' > "$TW/.bionic/docs/record/delivered.md"; touch -t 202601010000 "$TW/.bionic/docs/record/delivered.md"
trow delivered-one adelivered-2222222222222222 deliverable=.bionic/docs/record/delivered.md cadence="5 min"; tlog adelivered-2222222222222222
tstop delivered-one
expect_eq "LOOK3 (b) alive but delivered, the artifact older than the launch: permitted, and the look says so" "0|is delivered:" "$T_RC|$(printf '%s' "$T_ERR" | grep -o 'is delivered:' | head -1)"
printf 'the artifact\n' > "$TW/.bionic/docs/record/landed.md"
trow landed-one alanded-2323232323232323 deliverable=.bionic/docs/record/landed.md; tlog alanded-2323232323232323
tstop landed-one
expect_eq "LOOK3 (c) a landed row is discharged before any look, in silence" "0|" "$T_RC|$T_ERR"
: > "$TW/.bionic/docs/record/empty.md"
trow empty-one aempty-2424242424242424 deliverable=.bionic/docs/record/empty.md cadence="5 min"; tlog aempty-2424242424242424
tstop empty-one
expect_eq "LOOK3 (d) a zero-byte artifact leaves the contract undelivered: the alive verdict, allowed" "0|STOP ALLOWED" "$T_RC|$(printf '%s' "$T_ERR" | grep -o 'STOP ALLOWED' | head -1)"
printf 'stage 1\n' > "$TW/.bionic/tmp/long.progress"
trow long-call alongcall-2525252525252525 progress=.bionic/tmp/long.progress deliverable=.bionic/docs/record/long.md cadence="5 min"
tlog alongcall-2525252525252525 202601010000; tstop long-call
expect_eq "LOOK3 (e) a silent log and a moving progress artifact is alive, the channel named" "0|STOP ALLOWED" \
  "$T_RC|$(printf '%s' "$T_ERR" | grep -o 'STOP ALLOWED' | head -1)"
expect_regex "LOOK3 (e) …the progress line read" 'progress: +present' "$T_ERR"
touch -t 202601010000 "$TW/.bionic/tmp/long.progress"; tstop long-call
expect_eq "LOOK3 (e) control: both channels quiet past the cadence is idle" "0|is idle:" "$T_RC|$(printf '%s' "$T_ERR" | grep -o 'is idle:' | head -1)"

trow blocked "" status=intended; tstop blocked
FIXLINE=$(printf '%s\n' "$T_VERR" | sed -n 's/^Fix: //p')
expect_eq "FIX a target the roster holds no id for is refused, and its Fix line names stop-check.sh" "2|1" "$T_RC|$(printf '%s' "$FIXLINE" | grep -c 'stop-check.sh')"
T_OUT=$(cd "$(mktemp -d)" && HOME="$TH" bash -c "$FIXLINE" 2>&1); T_A=$?
expect_eq "FIX …and runs from a non-repo cwd with no usage error" "ran|0" "$([ -n "$FIXLINE" ] && [ "$T_A" -ne 126 ] && [ "$T_A" -ne 127 ] && echo ran)|$(printf '%s' "$T_OUT" | grep -c 'Usage:')"

tworld; trow victim avictim-ffffffffffffffff
printf '{"type":"assistant","message":{"content":[{"type":"text","text":"CANARY_LOG_BODY"}]}}\n' > "$TSUB/agent-avictim-ffffffffffffffff.jsonl"
tstop victim
expect_eq "HOSTILE the look names the target and quotes nothing of its working log" "0|1|0" \
  "$T_RC|$(printf '%s' "$T_ERR" | grep -c "'victim'")|$(printf '%s' "$T_ERR" | grep -c CANARY_LOG_BODY)"
mv "$TW/.bionic/tmp" "$TH/outside"; ln -s "$TH/outside" "$TW/.bionic/tmp"; tstop victim
expect_eq "HOSTILE a linked state directory refuses the stop" "2|bionic: stop refused — the state directory is a symlink (remove that symlink)" "$T_RC|$T_LINE"
tworld; mv "$TW/.bionic/tmp/engaged-$SID.state" "$TH/"; trow victim avictim-1818181818181818; mv "$TH/engaged-$SID.state" "$TW/.bionic/tmp/"
mv "$TW/.bionic/tmp/roster-$SID.state" "$TH/planted"; ln -s "$TH/planted" "$TW/.bionic/tmp/roster-$SID.state"; tlog avictim-1818181818181818
tstop victim
expect_eq "HOSTILE a linked roster is not read through: refused, the id never claimed" "2|1" "$T_RC|$(printf '%s' "$T_VERR" | grep -c 'no agent id')"
if [ "$(id -u)" -ne 0 ]; then
  tworld; trow victim2 avictim2-1919191919191919 status=identified; tlog avictim2-1919191919191919
  chmod 000 "$TW/.bionic/tmp/roster-$SID.state"; tstop victim2; chmod 644 "$TW/.bionic/tmp/roster-$SID.state"
  expect_eq "HOSTILE an unreadable roster is refused as a linked one is, and never waved through" "2|1|0" \
    "$T_RC|$(printf '%s' "$T_VERR" | grep -c 'no agent id')|$(printf '%s' "$T_ERR" | grep -c PASSTHROUGH)"
else
  printf 'SKIPPED: the unreadable-roster case needs a non-root uid (root reads mode 000)\n' >&2
fi

# The world is a teammate row whose deliverable is missing, which an armed stop refuses; each fact is then taken away.
aworld() { D=$(mkfix); unmet_row "$D"; sed -i.bak 's/|tool_use_id=/|teammate_id=w1-row@session-aaaaaaaa|tool_use_id=/' "$D/.bionic/tmp/roster-$SID.state"; rm -f "$D/.bionic/tmp/roster-$SID.state.bak"; }
AG='{"agent_id":"'"$AID"'","agent_type":"w1-row"}'
aworld; fire "$D" SubagentStop false "$AG"
expect_eq "AGENT armed: an agent's own stop with its contract unmet is refused" \
  "2|bionic: stop refused — a dispatched agent's contract is unmet (write the named artifacts)" "$STOP_RC|$(printf '%s\n' "$STOP_ERR" | head -1)"
for f in main-thread foreign-roster unengaged roster-link tmp-link bionic-link; do
  aworld; T=$D/.bionic/tmp; ag="$AG"
  case "$f" in
    main-thread)    ag='{"agent_type":"w1-row"}' ;;
    foreign-roster) mv "$T/roster-$SID.state" "$T/roster-1f4a7c02-3bd9-4e15-8a66-90c1de77b204.state" ;;
    unengaged)      rm "$T/engaged-$SID.state" ;;
    roster-link)    mv "$T/roster-$SID.state" "$D/r"; ln -s "$D/r" "$T/roster-$SID.state" ;;
    tmp-link)       mv "$T" "$D/t"; ln -s "$D/t" "$T" ;;
    bionic-link)    mv "$D/.bionic" "$D/b"; ln -s "$D/b" "$D/.bionic" ;;
  esac
  fire "$D" SubagentStop false "$ag"
  expect_eq "AGENT $f: the same stop is not this tool's to judge, exit 0 and silent" "0|" "$STOP_RC|$STOP_OUT$STOP_ERR"
done

section "RUNNING: a tick of this session is running: its record is judged by the one alive rule, and a second tick exits at once"

RN_POKER="${BIONIC_HOOKS_DIR}/session-poker.sh"
RN_HOME="$(cd "$(mktemp -d)" && pwd -P)"
rn_since() { local s; s="$(LC_ALL=C TZ=UTC0 ps -o lstart= -p "$1" 2>/dev/null)"; set -- $s; printf '%s' "$*"; }
sleep 3600 & RN_LIVE=$!
RN_REC="$(own_pid $RN_LIVE)"
trap 'own_end -TERM "$RN_REC"' EXIT
( exit 0 ) & RN_DEAD=$!; wait "$RN_DEAD" 2>/dev/null
RN_LIVE_START="$(rn_since "$RN_LIVE")"
expect_nonempty "RUN0 meta: the live fixture process has a start to record" "$RN_LIVE_START"
rn_record() {  # <project> <pid> <start>
  printf 'pid=%s\nstart=%s\n' "$2" "$3" > "$1/.bionic/tmp/tick-run-$SID.state"
}
rn_world() { D=$(mkfix); { roster_header; } > "$D/.bionic/tmp/roster-$SID.state"; }

rn_tick() { RN_OUT="$(cd "$D" && env HOME="$RN_HOME" PATH="$D/stub:$PATH" CLAUDE_CODE_SESSION_ID="$SID" bash "$RN_POKER" tick "$@" 2>"$D/tick.err")"; RN_RC=$?; }
rn_world; rn_record "$D" "$RN_LIVE" "$RN_LIVE_START"; rn_tick
expect_eq "RUN4 a second tick of the session exits at once, 0, in one line" "0|1" \
  "$RN_RC|$(printf '%s\n' "$RN_OUT" | /usr/bin/grep -c .)"
expect_contains "RUN4b …naming the running tick by its pid" "poker: TICK-RUNNING — pid $RN_LIVE" "$RN_OUT"
expect_eq "RUN4d …nor the running tick's record" "pid=$RN_LIVE|start=$RN_LIVE_START" \
  "$(tr '\n' '|' < "$D/.bionic/tmp/tick-run-$SID.state" | sed 's/|$//')"
rn_tick --watch
expect_eq "RUN4e the watch pass over a running tick is quiet (WATCH_RC_QUIET)" "0" "$RN_RC"

rn_stub() {
  mkdir -p "$D/stub"
  cat > "$D/stub/git" <<'STUB'
#!/bin/bash
r="$RN_REC"
if [ -f "$r" ]; then
  p="$(sed -n 's/^pid=//p' "$r")"; s="$(LC_ALL=C TZ=UTC0 ps -o lstart= -p "$p" 2>/dev/null)"; set -- $s
  { printf 'pid=%s\n' "$p"; printf 'start=%s\n' "$(sed -n 's/^start=//p' "$r")"; printf 'ps=%s\n' "$*"; } > "$r.seen"
fi
exec /usr/bin/git "$@"
STUB
  chmod +x "$D/stub/git"
}
rn_world; rn_stub; export RN_REC="$D/.bionic/tmp/tick-run-$SID.state"; rn_tick
expect_contains "RUN5 meta: with no record the tick runs whole to its decision line" "|decision=" "$RN_OUT"
expect_nonempty "RUN5c meta: the stub git ran while the record was on disk" "$(cat "$RN_REC.seen" 2>/dev/null)"
RN_SEEN_START="$(sed -n 's/^start=//p' "$RN_REC.seen" 2>/dev/null)"
expect_eq "RUN5d …and the record named a live process at its recorded start" "$RN_SEEN_START" \
  "$(sed -n 's/^ps=//p' "$RN_REC.seen" 2>/dev/null)"
expect_nonempty "RUN5e …a start, not an empty one" "$RN_SEEN_START"
expect_false "RUN5f the tick's record is removed when it ends" test -e "$RN_REC"
rn_world; rn_stub; RN_REC="$D/.bionic/tmp/tick-run-$SID.state"; rn_record "$D" "$RN_DEAD" "$RN_LIVE_START"; rn_tick
expect_contains "RUN6 a dead record does not stop the tick: it runs whole" "|decision=" "$RN_OUT"
expect_ne "RUN6b …taking the record over while it runs" "$RN_DEAD" "$(sed -n 's/^pid=//p' "$RN_REC.seen" 2>/dev/null)"
expect_nonempty "RUN6c meta: …read off the record the stub saw" "$(sed -n 's/^pid=//p' "$RN_REC.seen" 2>/dev/null)"
expect_eq "RUN6c2 …a live process at its recorded start" "$(sed -n 's/^start=//p' "$RN_REC.seen" 2>/dev/null)" \
  "$(sed -n 's/^ps=//p' "$RN_REC.seen" 2>/dev/null)"
expect_false "RUN6d …and removing it when it ends" test -e "$RN_REC"
unset RN_REC
{ kill "$RN_LIVE"; wait "$RN_LIVE"; } 2>/dev/null; trap - EXIT

section "LATE: a turn end out of time writes its stop event with the check it was running and each check's seconds, and says nothing to the person"
# fails-when: a late end writes no stop event, or two, or not the check it was in (LA-1, LA-4); the late end prints anything
# or is refused (LA-2); a turn end judged in time is written late (LA-3); an agent's late stop writes a turn's end, or
# no line of its own, or one in time writes any (LA-5).
# A `tail` first on PATH holds 5 s when asked for 400 lines, the context-spend duty's read of the transcript (the ledger
# reads another count), so the deadline, lowered to 3 s, fires inside that duty. The world is a repository, since the
# run's log is read and written through its git home.
LA_SEAM="$(cd "$(mktemp -d)" && pwd -P)"
printf '#!/bin/bash\n[ "${2:-}" != 400 ] || /bin/sleep 5\nexec /usr/bin/tail "$@"\n' > "$LA_SEAM/tail"; chmod +x "$LA_SEAM/tail"
la_log() { /usr/bin/grep -hE "$2" "$(run_log "$1/.bionic/docs/plans/wave-01.plan.md")" 2>/dev/null | log_untag; }  # <project> <ERE>
la_ends() { la_log "$1" '[|]ev=(begin|stop)[|]' | sed -E 's/^run\/v1\|ev=([a-z]*)\|.*/\1/' | paste -sd' ' -; }
D=$(mkfix); git -C "$D" init -q
PATH="$LA_SEAM:$PATH" BIONIC_DEADLINE_S=3 fire "$D"
expect_eq "LA-1 the late turn end writes one begin line and one stop event" "begin stop" "$(la_ends "$D")"
expect_regex "LA-1a …naming the check it was running when the deadline fired, with the seconds of the one before and its own so far" \
  '\|secs=stop_fill_ledger:[0-9]+[.][0-9]+,stop_context_spend:[1-9][0-9]*\|late=stop_context_spend\|at=' "$(la_log "$D" '[|]ev=stop[|]')"
expect_eq "LA-2 the turn ends, exit 0, nothing for the person on either stream" "0||" "$STOP_RC|$STOP_OUT|$STOP_ERR"
D=$(mkfix); git -C "$D" init -q
fire "$D"
expect_eq "LA-3 the same turn end in time writes the two lines, and neither is late" "0|begin stop|" "$STOP_RC|$(la_ends "$D")|$(la_log "$D" '[|]late=')"
printf '#!/bin/bash\ncase "$*" in *"rf_ids(ids)"*|*mode=landing*) /bin/sleep 5 ;; esac\nexec /usr/bin/awk "$@"\n' > "$LA_SEAM/awk"; chmod +x "$LA_SEAM/awk"
# The seam holds the first check's fold of the log, and the agent's sweep; the turn before took the log into the tool's home.
D=$(mkfix); git -C "$D" init -q; fire "$D"
PATH="$LA_SEAM:$PATH" BIONIC_DEADLINE_S=3 fire "$D"
expect_regex "LA-4 a turn end that never leaves its first check has its begin line, and its stop event names that check" \
  '^begin stop begin stop run.*\|secs=stop_fill_ledger:[1-9][0-9]*\|late=stop_fill_ledger\|at=' "$(la_ends "$D") $(la_log "$D" '[|]ev=stop[|]' | tail -1)"
D=$(mkfix); git -C "$D" init -q; fire "$D"; unmet_row "$D"
PATH="$LA_SEAM:$PATH" BIONIC_DEADLINE_S=3 fire "$D" SubagentStop false "{\"agent_id\":\"$AID\"}"
expect_eq "LA-5 an agent's stop out of time is one line of its own, silent, and no end of a turn" "0|||1|begin stop" \
  "$STOP_RC|$STOP_OUT|$STOP_ERR|$(la_log "$D" '[|]ev=hand[|]what=agent-stop-unjudged[|]' | /usr/bin/grep -c .)|$(la_ends "$D")"
D=$(mkfix); git -C "$D" init -q; unmet_row "$D"
fire "$D" SubagentStop false "{\"agent_id\":\"$AID\"}"
expect_eq "LA-5b …and in time it writes neither" "|" "$(la_log "$D" 'agent-stop-unjudged')|$(la_ends "$D")"

section "CHAT-LINES: the advice at a turn's end is gone from the chat and the next tick prints it once; no act orders the person told what runs, no alert asks for the approval of an unwritten step, and a long run's turn ends in time (AC-20.1)"
# fails-when: a turn end prints its advice again (CL-1, CL-2), or the session's next tick does not say it, says it twice, or a
# watcher's pass takes it first (CL-1a, CL-2a); the busy machine's act orders the person told what runs (CL-3); the alert that
# nothing is asked is raised with the step's document unwritten, or never (CL-4), or over a settled step (CL-4a to CL-4d),
# or names another act than the put's answer asks (CL-4e to CL-4g), or an answer or the digest holds a moved one (CL-4h to 4j); a turn end on a long run prints, or ends before its
# stop event (CL-5).
cl_said() { printf '%s\n' "$RN_OUT" "$(cat "$D/tick.err")" | /usr/bin/grep -c -e "$1" || true; }
cl_plan=.bionic/docs/plans/wave-01.plan.md
D=$(mkfix); unbound_marker "$D" "$SID" empty; fire "$D"; rn_tick
expect_eq "CL-1 an unbound session's turn end is silent, and the tick says it" "0|||1" "$STOP_RC|$STOP_OUT|$STOP_ERR|$(cl_said 'session unbound')"
D=$(mkfix); cl_l="$(run_log "$D/$cl_plan")"; printf 'run/v1|ev=step|n=9|state=delivered|at=2026-10-04T01:00:00Z\n' >> "$cl_l"; seal_fixture "$D/$cl_plan" "$cl_l"; fire "$D"; rn_tick
expect_eq "CL-1a a closed plan's turn end is silent, and the tick says it" "0|||1" "$STOP_RC|$STOP_OUT|$STOP_ERR|$(cl_said 'bound plan closed')"
rn_world; ( exit 0 ) & CL_DEAD=$!; wait "$CL_DEAD" 2>/dev/null
printf 'state=watching\npid=%s\nstart=Thu Jan  1 00:00:00 2026\n' "$CL_DEAD" > "$D/.bionic/tmp/watch-$SID.state"; fire "$D"; rn_tick
cl_1="$(cl_said "^poker: NOTE .*watcher (pid $CL_DEAD) died")"; rn_tick
expect_eq "CL-2 a dead watcher: the turn end is silent, the next tick says it, the one after does not" "0|||1|0" \
  "$STOP_RC|$STOP_OUT|$STOP_ERR|$cl_1|$(cl_said ' died without a word')"
for cl_at in main "no branch"; do
  D=$(s8f_fixture lib/); [ "$cl_at" = main ] || git -C "$D" checkout -q --detach
  fire "$D"; rn_tick --watch; rn_tick; cl_1="$(cl_said "^poker: NOTE landing check of s8f-writer: .*$cl_at")"; rn_tick
  expect_eq "CL-2a a tree with no declared base, the checkout on $cl_at: the turn end is silent, the next tick says it, the one after does not" "0|||1|0" \
    "$STOP_RC|$STOP_OUT|$STOP_ERR|$cl_1|$(cl_said 'landing check of')"
done
cl_busy() { bash -c '. "$1/poker/tick.sh"; bionic_need() { :; }; clean() { printf %s "$1"; }; follow_hold() { return 1; }
  follow_ensure() { FOLLOW_KIND=whole FOLLOW_WAITS=0123456789 FOLLOW_BUSY="a render"; return 1; }; tick_owe() { printf "%s|" "$@"; }
  SCHED_PLAN="$1/stop.sh"; tick_follow' _ "$BIONIC_HOOKS_DIR"; }
expect_eq "CL-3 a busy machine's act says what waits, and orders nobody told" \
  "BUSY|01234567|the whole run waits for a quiet machine|BUSY 01234567 — the whole run waits for a quiet machine: a render|0123456789|" "$(cl_busy)"
# A run at <step> with no open row and no ask. `pass` writes that step's document to pass its own check, `bare` one its
# check refuses, `empty` a plan passing with no task, `-` no document. The put runs after the tick on the same plan, so
# the two are held to one answer; `objected` puts it first, the stand-in model objecting. No put reaches a real model.
CL_MODEL="$RN_HOME/model"; mkdir -p "$CL_MODEL"
cat > "$CL_MODEL/claude" <<'STUB'
#!/bin/sh
cat >/dev/null; echo asked >> "$CL_ASKED"
printf '{"type":"result","result":"{\\"ok\\": %s, \\"reason\\": \\"%s\\"}","total_cost_usd":0}\n' "${CL_OK:-true}" "${CL_REASON:-r}"
STUB
chmod +x "$CL_MODEL/claude"
cl_put() {  # <step> <ok> -> CL_OUT, what the put of $D's run answers, `+model` when it asked one
  local v="step$1"; [ "$1" != 3 ] || v=plan
  rm -f "$D/asked"
  CL_OUT="$(cd "$D" && env HOME="$RN_HOME" PATH="$CL_MODEL:$D/stub:$PATH" CL_ASKED="$D/asked" CL_OK="$2" CLAUDE_CODE_SESSION_ID="$SID" bash "$RN_POKER" put "$v" 2>&1)"
  CL_RAW="$CL_OUT"
  case $'\n'"$CL_OUT" in *$'\n''question: '*) CL_OUT=asked ;; *'REFUSED — '*'fails a check'*) CL_OUT=refused ;; *'settled, so nothing was asked'*) CL_OUT=settled ;; esac
  [ ! -s "$D/asked" ] || CL_OUT="$CL_OUT+model"
}
cl_at_step() {  # <step> <pass|bare|-> [approved|edited|objected] [<header lines>] [<goal>] -> the alerts raised, and the put's answer
  D=$(mkfix); [ "$1" != 2 ] || { git -C "$D" init -q && git -C "$D" commit -q --allow-empty -m f; }; mkdir -p "$D/.bionic/docs/plans/e" "$D/.bionic/docs/specs/e"; local p="$D/.bionic/docs/plans/e/w.plan.md" doc l n
  printf -- '---\ncanonical_sdlc_version: 14\n%b---\n\n%b## SDLC State\n\ncurrent: %s\n' \
    "${4-architecture: exempt\narchitecture-reason: one small change\nfix-forecast: 0\n}" "${5-## Goal\n\nThe run does one thing.\n\n}" "$1" > "$p"
  doc="$p"
  case "$1:$2" in
    1:*) [ "$2" = - ] || doc="$D/.bionic/docs/specs/e/w.requirements.md" ;;
    2:*) [ "$2" = - ] || doc="$D/.bionic/docs/specs/e/w.spec.md" ;;
    3:-) ;;
    3:*) [ "$2" = bare ] || plan_fixture_criteria >> "$p"
      printf '\n## Tasks\n\n| id | step | kind | task | deps | size | serves | Files |\n|---|---|---|---|---|---|---|---|\n' >> "$p"
      [ "$2" = empty ] || printf '| T1 | 4 | build | a row | — | 15 | REQ-1 | a.sh |\n\n## T1 — a row\n\n%s\n' "$PLAN_FIXTURE_REUSE" >> "$p" ;;
  esac
  case "$1:$2" in 1:pass) plan_fixture_requirements "$doc" ;; 2:pass) plan_fixture_spec "$doc" ;; [12]:bare) printf '# d\n' > "$doc" ;; esac
  sp_at15 "$p"; l="$(run_log "$p")"
  [ -z "${3:-}" ] || [ "$3" = objected ] || printf 'run/v1|ev=approval|key=step%s|by=fixture|said=approved|%s=%s|at=2026-10-04T00:30:00Z\n' \
    "$1" "$([ "$doc" = "$p" ] && echo sum || echo doc)" "$(cksum < "$doc")" >> "$l"
  [ "${3:-}" != edited ] || printf '\nA line written after the approval.\n' >> "$doc"
  seal_fixture "$p" "$l"; bound_marker "$D" "$SID" "$p"; roster_header > "$D/.bionic/tmp/roster-$SID.state"
  [ "${3:-}" != objected ] || cl_put "$1" false
  rn_tick; n="$(cl_said '^poker: STUCK — ')"; cl_put "$1" true
  printf '%s %s' "$n" "$CL_OUT"
}
cl_n1() { local r; r="$(cl_at_step "$@")"; printf '%s' "${r%% *}"; }
expect_eq "CL-4 the alert that nothing is asked waits for the step's document: the requirements, the design, the plan's tasks" "0 1|0 1|0 1" \
  "$(cl_n1 1 -) $(cl_n1 1 pass)|$(cl_n1 2 -) $(cl_n1 2 pass)|$(cl_n1 3 -) $(cl_n1 3 pass)"
cl_call='architecture: exempt\narchitecture-reason: one small change\n'
cl_goal='## Goal\n\nThe run does one thing.\n\n'
expect_eq "CL-4a at the first step the alert is raised unless the step is settled: no architecture call, no goal, whole, approved, changed since approval" \
  "1 refused|1 refused|1 asked|0 settled|1 asked" \
  "$(cl_at_step 0 - '' '' "$cl_goal")|$(cl_at_step 0 - '' "$cl_call" '')|$(cl_at_step 0 -)|$(cl_at_step 0 - approved)|$(cl_at_step 0 - edited)"
expect_eq "CL-4b the same at the requirements: refused, whole, approved, changed since approval" \
  "1 refused|1 asked|0 settled|1 asked" \
  "$(cl_at_step 1 bare)|$(cl_at_step 1 pass)|$(cl_at_step 1 pass approved)|$(cl_at_step 1 pass edited)"
expect_eq "CL-4c at the design: refused, whole and never checked, approved, changed since approval, objected to" \
  "1 refused|1 asked+model|0 settled|1 asked+model|1 refused" \
  "$(cl_at_step 2 bare)|$(cl_at_step 2 pass)|$(cl_at_step 2 pass approved)|$(cl_at_step 2 pass edited)|$(cl_at_step 2 pass objected)"
expect_eq "CL-4d at the plan: refused, whole, approved, and no task yet, which the put takes and the alert waits out" \
  "1 refused|1 asked|0 settled|0 asked" \
  "$(cl_at_step 3 bare)|$(cl_at_step 3 pass)|$(cl_at_step 3 pass approved)|$(cl_at_step 3 empty)"
cl_named() {  # <cl_at_step's arguments> -> CL_ACT, the alert's act; CL_FAULTS, the put's
  cl_at_step "$@" >/dev/null
  CL_ACT="$(printf '%s\n' "$RN_OUT" | sed -n 's/^poker: STUCK — .*of the person: //p')"
  CL_FAULTS="$(printf '%s\n' "$CL_RAW" | sed -n 's/^  //p')"
}
cl_fix() { printf "clear the step's fault: %s" "${CL_FAULTS%%$'\n'*}"; }
cl_acts=""
for cl_s in '0 -' '1 pass' '2 pass' '3 pass'; do cl_named $cl_s; cl_acts="$cl_acts$CL_ACT|"; done
cl_p="put the step's facts to the person|"
expect_eq "CL-4e a document the put takes: the alert names the put at each step" "$cl_p$cl_p$cl_p$cl_p" "$cl_acts"
for cl_s in 0 1 2 3; do
  if [ "$cl_s" = 0 ]; then cl_named 0 - '' '' "$cl_goal"; else cl_named "$cl_s" bare; fi
  expect_nonempty "CL-4f step $cl_s: the put prints a fault" "$CL_FAULTS"
  expect_eq "CL-4f …which the alert names to clear, and no put" "$(cl_fix)" "$CL_ACT"
  [ "$cl_s" != 0 ] || expect_contains "CL-4f …the first alone, where the put prints two" $'\n' "$CL_FAULTS"
done
# A model's reason is unbounded; its fault names the act last.
cl_long="$(printf 'it already does this job, %.0s' {1..20})"; cl_long="${cl_long%, }"
CL_REASON="$cl_long" cl_named 2 pass objected
expect_contains "CL-4g a long objection: the alert names it whole, to the act after the reason" "$cl_long). Change the design, or keep it:" "$CL_ACT"
# `a` is step 1's first fault, raised by cl_at_step's tick; `b` another, `p` a document the put takes; `!` answers.
cl_walk() {  # <ops> -> the alert of each tick: a, b or p by its act, `held` answered, `=` unchanged
  local o f="$D/.bionic/docs/specs/e/w.requirements.md" out=""
  for o in $1; do
    if [ "$o" = '!' ]; then (cd "$D" && HOME="$RN_HOME" CLAUDE_CODE_SESSION_ID="$SID" bash "$RN_POKER" answer STUCK approval:plan --why seen >/dev/null 2>&1); continue; fi
    plan_fixture_requirements "$f"; [ "$o" != a ] || echo '# d' > "$f"; [ "$o" != b ] || sed -i.bak '/^provenance/d' "$f"
    rn_tick; out="$out $(printf '%s\n' "$RN_OUT" | sed -n -e 's/^poker: STUCK .*to the person$/p/p' -e 's/^poker: STUCK .* Goal section$/a/p' \
      -e 's/^poker: STUCK .*fault: REQ-1: .*/b/p' -e 's/^poker: ANSWERED .*/held/p' -e 's/^poker: unchanged .*/=/p' | tr -d '\n')"
  done
  printf '%s' "${out# }"
}
cl_at_step 1 bare >/dev/null
expect_eq "CL-4h an answer covers one act: a later fault and the put are raised" "held b held p held =" "$(cl_walk '! a b ! b p ! p a')"
cl_at_step 1 bare >/dev/null
expect_eq "CL-4i a moved act is printed once; nothing moved is unchanged" "= b = p =" "$(cl_walk 'a b b p p')"
expect_eq "CL-4j a wake is keyed on the step and the act" "step1:put the step's facts to the person" \
  "$(awk -F'\t' '$1 == "STUCK" { print $4 }' "$D/.bionic/tmp/watch-$SID.owed")"
. "$(dirname "$0")/lib/fixture-run.sh"
D=$(s8_project); CL_P="$(fixture_run "$D" 40 3600 7)"; bound_marker "$D" "$SID" "$CL_P"; CL_L="$(run_log "$CL_P")"; cl_n="$(awk 'END { print NR }' "$CL_L")"
fire "$D"
expect_eq "CL-5 a turn end on a run of $cl_n lines: exit 0, no line, its stop event written and not late" "0|||1|0" \
  "$STOP_RC|$STOP_OUT|$STOP_ERR|$(tail -n +$((cl_n + 1)) "$CL_L" | /usr/bin/grep -c '|ev=stop|')|$(tail -n +$((cl_n + 1)) "$CL_L" | /usr/bin/grep -c '|late=')"

finish
