#!/bin/bash
# Tests for hooks/background-suite-guard.sh — THE BUDGET ARM
#
# `hooks/dispatch-preflight.sh` records the budget on the roster row at launch (`suites_allowed=`, the set the brief
# declares; tests/dispatch-preflight.test.sh §S27 owns that half). This file owns the other half: inside a dispatched
# agent, a suite invocation outside that set is refused, `tests/run.sh` is refused unless the row carries it, and
# `FARM_OUT_ALLOW=1` widens neither.
#
# §WRAP owns the booking wrap: an allowed suite command, on any thread, comes back rewritten into
# payload/scripts/booked.sh, and the wrapped command behaves as the unwrapped one does when run the way the harness
# runs a Bash call.
#
# The backgrounded-suite refusal belongs to tests/cmd-class.test.sh §C4; asserted here is the one interaction between
# them: which arm speaks when both apply.
#
# HERMETIC: payloads are crafted and piped into the hook; repos are throwaway git inits in a mktemp'd sandbox, with
# HOME / CLAUDE_CONFIG_DIR / BIONIC_PLUGINS_DIR pointed inside it so the loader cannot reach the installed plugin.
#
# FIXTURE FIDELITY (.claude/rules/test-harness.md):
#   * the PreToolUse|Bash envelope is the shape tests/cmd-class.test.sh pins plus the top-level `agent_id` of an agent
#     context; the id's value is the transcript form (`a<name>-<16 hex>`), which the hook only compares to the row.
#   * roster rows come from tests/lib/roster-row.sh, which delegates to the production writer
#     (payload/scripts/lib/roster.sh), so a field the writer stopped emitting fails loudly.
#   * the agent's first row is the dispatch wall's shape, `agent_id=` empty, with the id written by
#     hooks/execution-recorder.sh's start arm (`dispatched`); only a successor row (ARM 2's confirmation, an amend)
#     is planted carrying the id.
#   * session ids and plan text are synthesized.
#
# Usage: bash tests/background-suite-guard.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/roster-row.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
PAYLOAD_HOOKS="$REPO_ROOT/payload/hooks"
# A run of this suite may itself be inside a booked command; §WRAP measures an unbooked caller.
unset BIONIC_SLOT_HELD BIONIC_SLOT_PLACE BIONIC_SLOT_QUIET
# The seam is hooks/bash-walls.sh: this wall is `wall_background_suite_guard` in payload/scripts/lib/walls.sh, which
# asks the agent-context and armed-session partition first. A wrapper around the compound would silence the other
# walls on every main-thread call.
GUARD="$PAYLOAD_HOOKS/bash-walls.sh"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/bg-suite-guard-test.XXXXXX")" && pwd -P)"
cleanup() { rm -rf "$SANDBOX"; }
trap cleanup EXIT

SID="4e2b9a17-55c8-4d0e-9b31-7f6a2c4e18d9"
ACTOR="as13writer-4c9f1e07ab32d650"
OTHER="as13other-1122334455667788"

FAKE_HOME="$SANDBOX/home"
mkdir -p "$FAKE_HOME/.claude/projects/-sandbox"
: > "$FAKE_HOME/.claude/projects/-sandbox/$SID.jsonl"

# fixtures

# mk_repo <name> — an ENGAGED, ARMED repo with an empty roster (header only).
mk_repo() {
  local repo="$SANDBOX/$1/repo"
  mkdir -p "$repo/.bionic/tmp"
  git -C "$repo" init -q 2>/dev/null
  git -C "$repo" config user.email t@example.com
  git -C "$repo" config user.name "T"
  echo seed > "$repo/README.md"
# The project has the runner's door (it fires only where tests/run.sh says --only): the same runner as
# tests/bash-walls.test.sh's bw_door, committed with the seed.
  mkdir -p "$repo/tests"; printf '#!/bin/bash\n# usage: tests/run.sh [--only <suite>.test.sh ...]\ncase "${1:-}" in --only) shift ;; esac\n' > "$repo/tests/run.sh"
  git -C "$repo" add README.md tests/run.sh
  git -C "$repo" commit -qm seed 2>/dev/null
  : > "$repo/.bionic/tmp/engaged-$SID.state"
  roster_header > "$repo/.bionic/tmp/roster-$SID.state"
  chmod 600 "$repo/.bionic/tmp/roster-$SID.state"
  printf '%s' "$repo"
}

# add_row <repo> <key=value>... — one more row on that repo's roster, through the writer.
add_row() {
  local repo="$1"; shift
  roster_row_fixture "session=$SID" "$@" >> "$repo/.bionic/tmp/roster-$SID.state"
}

# dispatched <repo> <agent id> <key=value>... — the launch row as the dispatch wall writes it (`status=intended`,
# `agent_id=` empty), then the agent's own start through hooks/execution-recorder.sh's SubagentStart arm, the only way
# the id reaches the roster. A later row carrying the id (ARM 2's confirmation, an amend) is `add_row`'s.
REC="$PAYLOAD_HOOKS/execution-recorder.sh"
BSG_TYPE="bionic:senior-implementor"
BSG_TUID=0
# The start joins only a launch inside the window it can follow, so the launch row carries the moment the dispatch
# wall would have stamped. `launched` writes the row alone and `started` drives the start alone.
launched() {  # <repo> <key=value>... — the launch row the dispatch wall writes, nothing else
  local repo="$1"; shift
  BSG_TUID=$((BSG_TUID + 1))
  add_row "$repo" status=intended agent_id= "subagent_type=$BSG_TYPE" "tool_use_id=toolu_01bsgdisp$BSG_TUID" \
    "launched_at=$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$@"
}
dispatched() {
  local repo="$1" aid="$2"; shift 2
  launched "$repo" "$@"
  started "$repo" "$aid"
}
started() {  # <repo> <agent id> [agent type] — the agent's own start, through the recorder
  local repo="$1" aid="$2"
  jq -n --arg s "$SID" --arg c "$repo" --arg a "$aid" --arg t "${3:-$BSG_TYPE}" \
    '{session_id:$s, transcript_path:"/irrelevant.jsonl", cwd:$c,
      prompt_id:"95b0701b-7814-42ca-a26f-58123e667f9a",
      agent_id:$a, agent_type:$t, hook_event_name:"SubagentStart"}' \
    | env HOME="$FAKE_HOME" CLAUDE_CONFIG_DIR="$FAKE_HOME/.claude" \
        BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" CLAUDE_CODE_SESSION_ID="$SID" \
        CLAUDE_PROJECT_DIR= bash "$REC" >/dev/null 2>&1
}

# `agent_type` travels with `agent_id`: a dispatched agent's payload carries both, and hooks/farm-out-reminder.sh
# leaves on a non-empty `agent_type`; without it every suite command below would draw a farm-out deny beside this
# wall's verdict.
# A fixed, huge `timeout` on every payload: the repair arm between ARM 1 and ARM 2 rewrites any suite call whose
# timeout is absent or below the harness maximum, and this suite tests ARM 1 and ARM 2 only (tests/bash-walls.test.sh
# §14 proves the repair). 86400000 (24h) is above any ceiling here.
mk_payload() {  # <cwd> <command> [agent_id] [run_in_background:true|false|omit]
  local bg="${4:-omit}"
  jq -n --arg s "$SID" --arg c "$1" --arg cmd "$2" --arg a "${3:-}" --arg bg "$bg" \
    '{session_id:$s, transcript_path:"/irrelevant.jsonl", cwd:$c,
      permission_mode:"bypassPermissions",
      hook_event_name:"PreToolUse", tool_name:"Bash",
      tool_input:({command:$cmd, timeout: 86400000}
                  + (if $bg == "omit" then {} else {run_in_background: ($bg == "true")} end)),
      tool_use_id:"toolu_01s13budget"}
     + (if $a == "" then {} else {agent_id:$a, agent_type:"test-runner"} end)'
}

OUT=""; ERR=""; ST=0
EXTRA_ENV=""
# The wrap is taken off stdout into its own variables: an allowed suite command comes back rewritten into the booking
# shim, stdout carrying one object whose only content is `updatedInput`, neither a verdict nor an advisory. The split
# takes only that shape (hookSpecificOutput holding the event name and an updatedInput whose command runs booked.sh);
# any other stdout stays in `$OUT` whole. §WRAP reads `$WRAP` (the rewritten command) and `$WRAP_INPUT` (the whole
# rewritten tool_input). No command is rewritten to name its agent, so a budgeted agent's non-suite call leaves stdout
# empty.
WRAP=""; WRAP_INPUT=""
run_hook() {  # <payload> <hook> [args...]
  local payload="$1"; shift
  local _sid; _sid=$(printf '%s' "$payload" | jq -r '.session_id // ""' 2>/dev/null) || _sid=""
  # shellcheck disable=SC2086  # EXTRA_ENV is this file's own space-free assignments
  OUT=$(printf '%s' "$payload" | env HOME="$FAKE_HOME" CLAUDE_CONFIG_DIR="$FAKE_HOME/.claude" \
          BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" CLAUDE_CODE_SESSION_ID="$_sid" \
          CLAUDE_PROJECT_DIR= $EXTRA_ENV bash "$@" 2>"$SANDBOX/.err")
  ST=$?
  ERR=$(cat "$SANDBOX/.err")
  WRAP=""; WRAP_INPUT=""
  if [ -n "$OUT" ] && printf '%s' "$OUT" | jq -e '(.hookSpecificOutput | keys) == ["hookEventName","updatedInput"]
        and (.hookSpecificOutput.updatedInput.command | test("/scripts/booked\\.sh"))' >/dev/null 2>&1; then
    WRAP_INPUT=$(printf '%s' "$OUT" | jq -c '.hookSpecificOutput.updatedInput')
    WRAP=$(printf '%s' "$WRAP_INPUT" | jq -r '.command')
    OUT=""
  fi
  return 0
}

# Through the guard, as hooks/hooks.json registers the pair: every cell is driven this way unless it is about the
# guard being absent.
VERR=""
guarded() {  # <repo> <command> [agent_id] [bg]
  # Two drives of the same call: the user stream is one line (`bionic: <verb> refused — <fact> (<fix>)`), and what
  # this suite reads (the suite asked for, the recorded set, BUDGET, the standing ruling) is `detail`, which reaches a
  # reader only under BIONIC_WALL_VERBOSE=1; so `$ERR` is asserted for the line and `$VERR` for the detail.
  run_hook "$(mk_payload "$1" "$2" "${3-$ACTOR}" "${4:-omit}")" "$GUARD"
  local _st="$ST" _out="$OUT" _err="$ERR" _saved="$EXTRA_ENV"
  VERR=""
  # The second drive runs only when the first refused, so an allowed command is never run twice.
  if [ "$_st" -ne 0 ]; then
    EXTRA_ENV="$EXTRA_ENV BIONIC_WALL_VERBOSE=1"
    run_hook "$(mk_payload "$1" "$2" "${3-$ACTOR}" "${4:-omit}")" "$GUARD"
    VERR="$ERR"
  fi
  EXTRA_ENV="$_saved"; ST="$_st"; OUT="$_out"; ERR="$_err"
}

section "B1 — a stated budget: on it passes, off it refuses"
R1=$(mk_repo b1)
dispatched "$R1" "$ACTOR" name=w-b1 "suites_allowed=alpha.test.sh beta.test.sh" \
  suites_source=derived files=payload/scripts/lib/widget.sh

guarded "$R1" 'tests/run.sh --only alpha.test.sh'
expect_eq "B1a a suite ON the budget is allowed" "0" "$ST"
expect_empty "B1a …silently" "$OUT$ERR"
expect_contains "B1a2 …booked: its rewrite is the wrap, which the readers below read (B1g2's positive)" "booked.sh" "$WRAP"

guarded "$R1" 'tests/run.sh --only beta.test.sh 2>&1 | tee /tmp/b.log'
expect_eq "B1b …and so is the other one, tee'd as a real brief would run it" "0" "$ST"
expect_empty "B1b …silently" "$OUT$ERR"

guarded "$R1" 'tests/run.sh --only gamma.test.sh'
expect_eq "B1c a suite OFF the budget is REFUSED" "2" "$ST"
expect_contains "B1c …naming the suite that was asked for" "gamma.test.sh" "$VERR"
expect_contains "B1c …naming the set that was recorded" "alpha.test.sh beta.test.sh" "$VERR"
# ADR-002: this arm is an instrument budget, not a safety wall, and the refusal says so.
expect_contains "B1c …and calling itself a BUDGET, not a wall" "BUDGET" "$VERR"
expect_empty "B1c …with nothing on stdout" "$OUT"

# Every spelling the classifier recognises reaches this arm, or the budget is bypassable by retyping the command.
for sp in 'sudo bash tests/gamma.test.sh' '( bash tests/gamma.test.sh )' \
          './tests/gamma.test.sh' 'tests/gamma.test.sh' \
          'cd /tmp && bash tests/gamma.test.sh' 'PIN=/tmp/p bash tests/gamma.test.sh'; do
  guarded "$R1" "$sp"
  expect_eq "B1d off-budget through [$sp] is REFUSED" "2" "$ST"
done

# A chain is refused for its off-budget member, even when the first member is allowed.
guarded "$R1" 'tests/run.sh --only alpha.test.sh && tests/run.sh --only gamma.test.sh'
expect_eq "B1e a chain carrying one off-budget suite is REFUSED" "2" "$ST"
expect_contains "B1e …naming the member that was off it" "gamma.test.sh" "$VERR"

# NEGATIVE CONTROL: prose naming an off-budget suite is not an invocation.
guarded "$R1" 'echo "next up: bash tests/gamma.test.sh"'
expect_eq "B1f prose naming an off-budget suite is allowed" "0" "$ST"
expect_empty "B1f …silently" "$OUT$ERR"

guarded "$R1" 'git status --short'
expect_eq "B1g a non-suite command is allowed" "0" "$ST"
expect_empty "B1g …silently" "$OUT$ERR"
# NO CARRY, IN BYPASS MODE EITHER: the call comes back as typed, and what it
# starts asks the gate as the agent its tree names; the main thread's same command alike, by the same reader.
expect_eq "B1g2 …and comes back as typed in bypass mode: no rewrite, no wrap (B1a2 is the positive)" "" "$WRAP$OUT"
run_hook "$(mk_payload "$R1" 'git status --short' "")" "$GUARD"
expect_eq "B1g3 the main thread's git status is allowed" "0" "$ST"
expect_empty "B1g3 …and comes back as typed: the gate's who is main (B1a2 is the positive)" "$WRAP$OUT"

# Suite-class and fileless: `pytest` runs a suite and names no file the row could speak about, so a runner form the
# brief did not declare is refused with the same budget refusal a suite file draws. R1's row declares no runs.
guarded "$R1" 'pytest'
expect_eq "B1h a suite-class runner form outside the row's set is REFUSED" "2" "$ST"
expect_contains "B1h …naming the run that was asked for" "pytest" "$VERR"
expect_contains "B1h …and calling itself a BUDGET, not a wall" "BUDGET" "$VERR"
expect_empty "B1h …with nothing on stdout" "$OUT"

section "B2 — tests/run.sh is refused unless the row carries it"
guarded "$R1" 'bash tests/run.sh'
expect_eq "B2a the full tree is REFUSED against a narrow budget" "2" "$ST"
expect_contains "B2a …naming the full tree" "tests/run.sh" "$VERR"
expect_contains "B2a …calling itself a BUDGET" "BUDGET" "$VERR"

R2=$(mk_repo b2)
dispatched "$R2" "$ACTOR" name=w-b2 suites_allowed=run.sh suites_source=declared files=
guarded "$R2" 'bash tests/run.sh'
expect_eq "B2b the Step-5 runner, whose row carries run.sh, is allowed" "0" "$ST"
expect_empty "B2b …silently" "$OUT$ERR"
# …and that row is not a licence for everything else.
guarded "$R2" 'tests/run.sh --only alpha.test.sh'
expect_eq "B2c …but its row does not license a suite it does not name" "2" "$ST"

section "B4 — the three states of suites_allowed, and no row at all"
# `none` is a declared empty set (the `Suites: none` waiver); an empty value is a budget stated and empty; an absent
# key is a row written before the wall; no row is an agent whose id never reached the roster. The last three record no
# set, and a suite command from an agent with no recorded set is refused, naming why: admitted, it would run
# unbudgeted and stamp `?`.

R4A=$(mk_repo b4a)
dispatched "$R4A" "$ACTOR" name=w-b4a suites_allowed=none suites_source=declared files=
guarded "$R4A" 'tests/run.sh --only alpha.test.sh'
expect_eq "B4a a Suites: none row refuses every named suite" "2" "$ST"
expect_contains "B4a …saying the brief declared none" "Suites: none" "$VERR"
guarded "$R4A" 'bash tests/run.sh'
expect_eq "B4a …and the full tree with it" "2" "$ST"

R4B=$(mk_repo b4b)
dispatched "$R4B" "$ACTOR" name=w-b4b suites_allowed= suites_source=derived files=x/y.sh
guarded "$R4B" 'tests/run.sh --only alpha.test.sh'
expect_eq "B4b an EMPTY budget refuses a named suite" "2" "$ST"
expect_contains "B4b …with the verb that records one, for this row" "amend w-b4b --suites+ alpha.test.sh" "$VERR"
expect_empty "B4b …and nothing staged to run it" "$WRAP"
guarded "$R4B" 'bash tests/run.sh'
expect_eq "B4b …and the full tree too" "2" "$ST"

R4C=$(mk_repo b4c)
dispatched "$R4C" "$ACTOR" name=w-b4c          # a pre-wall row: no key at all
guarded "$R4C" 'tests/run.sh --only alpha.test.sh'
expect_eq "B4c a row from before the wall refuses a named suite" "2" "$ST"
guarded "$R4C" 'bash tests/run.sh'
expect_eq "B4c …and the full tree" "2" "$ST"
expect_contains "B4c …saying no set was recorded" "no set was recorded" "$VERR"
# Non-vacuity: the row is on the roster under this agent's id, so B4c reads the absent key and not a row the hook
# failed to find.
expect_contains "B4c non-vacuity: the row is on the roster under this agent's id" \
  "agent_id=$ACTOR" "$(cat "$R4C/.bionic/tmp/roster-$SID.state")"
expect_absent "B4c …and it carries no suites_allowed key" \
  "suites_allowed=" "$(cat "$R4C/.bionic/tmp/roster-$SID.state")"

R4D=$(mk_repo b4d)                                   # no row for this agent at all
dispatched "$R4D" "$OTHER" name=someone-else suites_allowed=alpha.test.sh suites_source=declared files=
guarded "$R4D" 'tests/run.sh --only alpha.test.sh'
expect_eq "B4d no row for this agent refuses a named suite" "2" "$ST"
# The claim is that another agent's row is never this agent's: the remedy line names this agent by its own id, and
# never the one row on the roster, which is someone else's.
B4D_FIX=$(printf '%s\n' "$VERR" | grep -F 'widen it: ' | head -1)
expect_contains "B4d …and the remedy records a set for this agent, by its own id" "amend $ACTOR --suites+ alpha.test.sh" "$B4D_FIX"
expect_absent "B4d …never the other agent's row, whose set is not its budget" "someone-else" "$B4D_FIX"
guarded "$R4D" 'bash tests/run.sh'
expect_eq "B4d …and still refuses the full tree" "2" "$ST"
# A NAME THE HOOK CANNOT EXPAND, from an agent with no set: refused for the missing set.
guarded "$R4D" 'for s in alpha beta; do s=gamma; tests/run.sh --only "$s.test.sh"; done'
expect_eq "B4d a suite named by a variable is refused too" "2" "$ST"
expect_empty "B4d …with nothing staged to run it" "$WRAP"
# Non-vacuity: the other agent's row is on this roster and binds it.
guarded "$R4D" 'tests/run.sh --only alpha.test.sh' "$OTHER"
expect_eq "B4d control: the other agent's own budgeted suite is admitted" "0" "$ST"
guarded "$R4D" 'tests/run.sh --only gamma.test.sh' "$OTHER"
expect_eq "B4d control: …and its off-budget suite refused by its own set" "2" "$ST"
expect_contains "B4d control: …the set its start joined" "alpha.test.sh" "$VERR"

# B4e — an agent its start could not place is not refused for life. A type that is not a bionic: role is never joined
# at its start, so until its launch call returns it has no row. The refusal says why and prints an `amend` line for
# the agent's id; the orchestrator runs it exactly as printed, and the suite then runs.
# fails-when: the reason is missing; the printed line does not run; it runs and the suite is still
# refused; the set it records reaches past the suite it named.
R4E=$(mk_repo b4e)
BSG_TYPE_WAS="$BSG_TYPE"; BSG_TYPE=test-runner
launched "$R4E" name=w-b4e suites_allowed=alpha.test.sh suites_source=declared files=
started "$R4E" "$ACTOR"
BSG_TYPE="$BSG_TYPE_WAS"
expect_absent "B4e precondition: the start of a test-runner joined no row (no row carries the id)" \
  "agent_id=$ACTOR" "$(cat "$R4E/.bionic/tmp/roster-$SID.state")"
expect_contains "B4e precondition: …while its launch row is there" "|name=w-b4e|" "$(cat "$R4E/.bionic/tmp/roster-$SID.state")"
guarded "$R4E" 'tests/run.sh --only alpha.test.sh'
expect_eq "B4e1 the unplaced agent's suite is refused" "2" "$ST"
B4E_FIX=$(printf '%s\n' "$VERR" | grep -F 'widen it: ' | head -1)
B4E_CMD="${B4E_FIX#*widen it: }"; B4E_CMD="${B4E_CMD% (main runs it)}"
expect_contains "B4e4 …printing the amend line for its id" "session-poker.sh amend $ACTOR --suites+ alpha.test.sh --reason" "$B4E_CMD"
mkdir -p "$FAKE_HOME/.claude/projects/-sandbox/$SID/subagents"
: > "$FAKE_HOME/.claude/projects/-sandbox/$SID/subagents/agent-$ACTOR.jsonl"
# With no remedy line there is nothing to run and `bash -c ""` exits 0, which would pass on the defect pinned: no line
# is a failure.
if [ -n "$B4E_FIX" ]; then
  B4E_OUT=$( cd "$R4E" && env HOME="$FAKE_HOME" CLAUDE_CONFIG_DIR="$FAKE_HOME/.claude" \
    BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= \
    bash -c "$B4E_CMD" 2>&1 ); B4E_RC=$?
else
  B4E_OUT=""; B4E_RC="no remedy line was printed"
fi
expect_eq "B4e5 the printed line, run as printed by the orchestrator, exits 0" "0" "$B4E_RC"
expect_contains "B4e6 …saying it recorded the set for that id" "poker: amended — $ACTOR" "$B4E_OUT"
guarded "$R4E" 'tests/run.sh --only alpha.test.sh'
expect_eq "B4e7 …and the suite it named now runs" "0" "$ST"
expect_nonempty "B4e8 …wrapped in the booking shim" "$WRAP"
guarded "$R4E" 'tests/run.sh --only gamma.test.sh'
expect_eq "B4e9 a suite it did not name is still refused" "2" "$ST"
expect_contains "B4e10 …against the set it recorded" "alpha.test.sh" "$VERR"
expect_contains "B4e11 …and its remedy names the same id" "amend $ACTOR --suites+ gamma.test.sh" "$VERR"

section "B5c — a successor row carrying re_executes= admits the run (T6, AC-5.3)"
# The remedy the refusal names is `amend --reexec+`, which appends a successor row with `re_executes=`. The positive
# and its refused control sit together: a pin on the admit alone would also pass a wall that admitted everything.
R5C=$(mk_repo b5c)
dispatched "$R5C" "$ACTOR" name=w-b5c suites_allowed=alpha.test.sh \
  suites_source=declared files=
guarded "$R5C" "npx jest --testPathPatterns 'x'"
expect_eq "B5c before the widen, the run is refused" "2" "$ST"
add_row "$R5C" name=w-b5c "agent_id=$ACTOR" status=confirmed suites_allowed=alpha.test.sh \
  suites_source=declared files= "re_executes=\`npx jest --testPathPatterns 'x'\`"
guarded "$R5C" "npx jest --testPathPatterns 'x'"
expect_eq "B5c after the successor row, the declared run is admitted" "0" "$ST"
guarded "$R5C" 'npx jest'
expect_eq "B5c …and an undeclared run is still refused" "2" "$ST"

section "B5d — a declared run is read as the typed one is: a leading cd or VAR= still matches"
# Each declaration sits on its own row so a pass cannot come from the bare spelling beside it.
R5D=$(mk_repo b5d)
dispatched "$R5D" "$ACTOR" name=w-b5d suites_allowed=none suites_source=declared files= \
  're_executes=`cd /abs/tree && yarn test a.test.js`'
guarded "$R5D" 'cd /abs/tree && yarn test a.test.js'
expect_eq "B5d a declared leading cd is matched when typed" "0" "$ST"
guarded "$R5D" 'yarn test b.test.js'
expect_eq "B5d …and a run no brief declared is still refused" "2" "$ST"
R5E=$(mk_repo b5e)
dispatched "$R5E" "$ACTOR" name=w-b5e suites_allowed=none suites_source=declared files= \
  're_executes=`CI=true yarn test a.test.js`'
guarded "$R5E" 'CI=true yarn test a.test.js'
expect_eq "B5d a declared VAR= prefix is matched when typed" "0" "$ST"
R5F=$(mk_repo b5f)
dispatched "$R5F" "$ACTOR" name=w-b5f suites_allowed=none suites_source=declared files= \
  're_executes=`yarn test a.test.js`'
guarded "$R5F" 'cd /treeB && yarn test a.test.js'
expect_eq "B5d a bare declaration admits the run typed after a cd" "0" "$ST"
guarded "$R5F" 'CI=true yarn test a.test.js 2>&1 | tee log'
expect_eq "B5d …and typed with a VAR= prefix and a tee" "0" "$ST"

section "B6 — scope: the arm is the AGENT's, and the session must be engaged"
# A main-thread payload has no top-level agent_id; the orchestrator's own thread is hooks/farm-out-reminder.sh's, which
# denies a main-thread suite command in the same process and streams. So the assertion is that this wall said nothing
# by its own words, not that nobody did.
run_hook "$(mk_payload "$R1" 'bash tests/gamma.test.sh' "")" "$GUARD"
expect_eq "B6a a MAIN-THREAD payload leaves the budget arm silent" "0" "$ST"
expect_absent "B6a …with no budget refusal in it" "budget" "$ERR"
expect_absent "B6a …and no backgrounded-suite refusal either" "never read" "$ERR"
# Positive control: the same command from an agent context refuses, so B6a is the partition and not a dud fixture.
guarded "$R1" 'tests/run.sh --only gamma.test.sh'
expect_eq "B6a control: the same command from an agent context REFUSES" "2" "$ST"

# The same payload backgrounded: the predicate is inside the function, so the main thread is silent.
run_hook "$(mk_payload "$R1" 'bash tests/gamma.test.sh' "" true)" "$GUARD"
expect_eq "B6b …and a MAIN-THREAD backgrounded suite is silent too" "0" "$ST"
guarded "$R1" 'tests/run.sh --only gamma.test.sh' "$ACTOR" true
expect_eq "B6b control: backgrounded from an agent context, REFUSED" "2" "$ST"

# UNENGAGED: bionic's walls bind only a session that invoked canonical-sdlc.
rm -f "$R1/.bionic/tmp/engaged-$SID.state"
guarded "$R1" 'tests/run.sh --only gamma.test.sh'
expect_eq "B6c an unengaged session is silent even off-budget (through the guard)" "0" "$ST"
run_hook "$(mk_payload "$R1" 'bash tests/gamma.test.sh' "$ACTOR")" "$GUARD"
expect_eq "B6c …and with an agent context as well" "0" "$ST"
expect_empty "B6c …silently" "$OUT$ERR"
: > "$R1/.bionic/tmp/engaged-$SID.state"
guarded "$R1" 'tests/run.sh --only gamma.test.sh'
expect_eq "B6c control: with the marker back, it REFUSES again" "2" "$ST"

# UNARMED (no roster): the guard in front never runs the wall, so nothing is refused, and
# the wall driven straight has no row to read and takes the no-statement path.
R6=$(mk_repo b6)
rm -f "$R6/.bionic/tmp/roster-$SID.state"
guarded "$R6" 'tests/run.sh --only gamma.test.sh'
expect_eq "B6d an unarmed session is silent (the guard in front never runs the wall)" "0" "$ST"

section "B8 — the arm is scoped to THIS repo, and a mode that runs nothing spends nothing"
# Three false refusals to avoid: a bare basename would judge any `.test.sh` on the machine against this row's budget,
# and refuse `--dry-run` (which runs nothing) as it refuses a forty-minute run.

guarded "$R1" 'bash tests/run.sh --dry-run'
expect_eq "B8a the runner's --dry-run mode is ALLOWED against a narrow budget" "0" "$ST"
expect_empty "B8a …silently" "$OUT$ERR"

# CONTROL: the same command without the flag is the full tree, and still refused.
guarded "$R1" 'bash tests/run.sh'
expect_eq "B8b control: without the flag the full tree is still REFUSED" "2" "$ST"

# A SUITE FILE THAT IS NOT THIS REPO'S is not this row's business either.
guarded "$R1" 'bash /tmp/scratch-probe/probe2.test.sh'
expect_eq "B8c an off-budget basename OUTSIDE the repo is allowed" "0" "$ST"
expect_empty "B8c …silently" "$OUT$ERR"
guarded "$R1" 'bash /some/other/tree/tests/run.sh'
expect_eq "B8d …and so is a full tree that is not this one" "0" "$ST"
guarded "$R1" '/bin/bash /private/tmp/scratch/replay/run.sh'
expect_eq "B8d2 a script merely NAMED run.sh is not the full tree, and is allowed (T24)" "0" "$ST"
expect_empty "B8d2 …silently" "$OUT$ERR"

# CONTROL: the same basename inside the repo is refused, so B8c is scoping and not silence.
guarded "$R1" 'tests/run.sh --only probe2.test.sh'
expect_eq "B8e control: the same basename INSIDE the repo is REFUSED" "2" "$ST"

# The split is guarded: `bash tests/*.test.sh` names the literal `*.test.sh`, and the loop reading the targets runs
# with `set -f`, so the hook process's cwd cannot expand the word. The cwd below holds `alpha.test.sh` and
# `beta.test.sh`, exactly this row's budget: unguarded, the word would expand into two allowed names and pass.
BSG_GLOBDIR="$SANDBOX/globcwd"
mkdir -p "$BSG_GLOBDIR"
: > "$BSG_GLOBDIR/alpha.test.sh"
: > "$BSG_GLOBDIR/beta.test.sh"
guarded_from() {  # <cwd for the hook process> <repo> <command>
  local _dir="$1" _payload
  _payload=$(mk_payload "$2" "$3" "$ACTOR" omit)
  OUT=$(cd "$_dir" && printf '%s' "$_payload" | env HOME="$FAKE_HOME" \
          CLAUDE_CONFIG_DIR="$FAKE_HOME/.claude" BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" \
          CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= \
          bash "$GUARD" 2>"$SANDBOX/.err")
  ST=$?
  ERR=$(cat "$SANDBOX/.err")
  # The same call again with the knob, for the arms that read `detail`.
  VERR=$(cd "$_dir" && printf '%s' "$_payload" | env HOME="$FAKE_HOME" \
          CLAUDE_CONFIG_DIR="$FAKE_HOME/.claude" BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" \
          CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= BIONIC_WALL_VERBOSE=1 \
          bash "$GUARD" 2>&1 >/dev/null)
  return 0
}
guarded_from "$BSG_GLOBDIR" "$R1" 'bash tests/*.test.sh'
expect_eq "B8f a glob target is REFUSED by its literal name" "2" "$ST"
expect_contains "B8f …naming the unexpanded word, not the files beside the hook" "*.test.sh" "$VERR"

section "B9 — a suite named by a shell VARIABLE is a different refusal (C-5, A-35c)"
# THE DEFECT. A hook reads the command text BEFORE the shell expands it. A writer looping
# A hook reads the command text before the shell expands it, so a loop over suites all on the budget once drew
# `BLOCKED: $s.test.sh is not on this agent's suite budget.`, a headline false in the case that produces it. The
# refusal stays; its sentence must not claim the suite is off a budget the hook never checked it against.

# A literal loop is not this state: `for s in alpha beta` resolves into the two suites it names before the arm
# compares, so an on-budget loop passes and one with an off-budget word draws the ordinary refusal naming it. The
# unexpanded refusal is kept for a body that reassigns the variable (B9a).
guarded "$R1" 'for s in alpha beta; do tests/run.sh --only "$s.test.sh"; done'
expect_eq "B9a0 a loop over a literal list of on-budget suites is ALLOWED" "0" "$ST"
expect_empty "B9a0 …silently" "$OUT$ERR"
guarded "$R1" 'for s in alpha gamma; do tests/run.sh --only "$s.test.sh"; done'
expect_eq "B9a1 the same loop naming an off-budget suite is REFUSED" "2" "$ST"
expect_contains "B9a1 …naming the off-budget suite, resolved" "gamma.test.sh" "$VERR"
expect_absent "B9a1 …not as an unexpanded name" "unexpanded name" "$ERR"

guarded "$R1" 'for s in alpha beta; do s=gamma; tests/run.sh --only "$s.test.sh"; done'
expect_eq "B9a a variable-named suite is still REFUSED" "2" "$ST"
expect_contains "B9a …saying the name could not be resolved at hook time" \
  "unexpanded name; allowed: alpha.test.sh" "$ERR"
# The sentence and its line shape are the ones tests/bash-walls.test.sh 15b5b pins on the same reassigning fixture:
# one wording, owned by walls.sh's unexpanded arm.

# THE BRACE FORM AND A COMMAND SUBSTITUTION ARE THE SAME STATE.
guarded "$R1" 'tests/run.sh --only "${s}.test.sh"'
expect_eq "B9b the brace spelling reads the same way" "2" "$ST"
expect_contains "B9b …with the same refusal" \
  "unexpanded name; allowed: alpha.test.sh" "$ERR"
guarded "$R1" 'tests/run.sh --only `suite_name`.test.sh'
expect_eq "B9c a command substitution reads the same way" "2" "$ST"
expect_contains "B9c …with the same refusal" \
  "unexpanded name; allowed: alpha.test.sh" "$ERR"

# Control: the literal spelling the refusal asks for is allowed.
guarded "$R1" 'tests/run.sh --only alpha.test.sh'
expect_eq "B9e control: the literal spelling of an on-budget suite passes" "0" "$ST"
expect_empty "B9e …silently" "$OUT$ERR"

# Both labels end at the colon and the values align on the padding: a space before the colon reads as a typo.
guarded "$R1" 'tests/run.sh --only gamma.test.sh'
expect_eq "B9f control: an ordinary off-budget suite still refuses" "2" "$ST"
expect_contains "B9f …and its label carries no space before the colon" "You asked for:" "$VERR"
expect_absent "B9f …the stray space is gone" "You asked for :" "$ERR"

section "B12 — a shell-backgrounded suite is caught like a tool-backgrounded one (D8, REQ-6)"
# Backgrounding by shell syntax: each of these six forms backgrounds the suite with the Bash tool's `run_in_background`
# flag left unset (the CLI omits the key, as `guarded`'s default bg arg "omit" does). ARM 1 fires regardless of
# budget, so R1's off-budget row is reused.
for sp in 'bash tests/run.sh &' \
          'nohup bash tests/run.sh &' \
          'while :; do bash tests/run.sh; done &' \
          '( bash tests/run.sh ) &' \
          'bash tests/run.sh > /tmp/bg-x.log 2>&1 &' \
          'bash tests/run.sh & disown'; do
  guarded "$R1" "$sp"
  expect_eq "B12a shell-backgrounded [$sp] is REFUSED" "2" "$ST"
done

# setsid alone (no trailing &) is caught too: cmd_class classifies it `suite` (tests/cmd-class.test.sh C1/C9) and
# ARM 1 refuses it.
guarded "$R1" 'setsid bash tests/run.sh'
expect_eq "B12b setsid (no &) is REFUSED" "2" "$ST"

# The foreground forms are untouched; alpha.test.sh is on R1's budget, so a false refusal here can only be ARM 1.
guarded "$R1" 'tests/run.sh --only alpha.test.sh'
expect_eq "B12c a plain foreground suite is ALLOWED" "0" "$ST"
expect_empty "B12c …silently" "$OUT$ERR"

guarded "$R1" 'tests/run.sh --only alpha.test.sh > /tmp/bg-log 2>&1; echo rc=$?'
expect_eq "B12d a redirected foreground suite (2>&1, no trailing &) is ALLOWED" "0" "$ST"
expect_empty "B12d …silently" "$OUT$ERR"

guarded "$R1" 'tests/run.sh --only alpha.test.sh && echo done'
expect_eq "B12e a suite followed by && is ALLOWED" "0" "$ST"
expect_empty "B12e …silently" "$OUT$ERR"

guarded "$R1" 'tests/run.sh --only alpha.test.sh --note "a & b"'
expect_eq "B12f a & INSIDE QUOTES is not read as backgrounding" "0" "$ST"
expect_empty "B12f …silently" "$OUT$ERR"

# Main-thread calls (no agent_id) are unchanged by this arm, whose engagement-guard predicate returns 0 in silence for
# them; the refusal that reaches the user is the sibling arm's, hooks/farm-out-reminder.sh, in the same compound
# (hooks/bash-walls.sh).
guarded "$R1" 'bash tests/run.sh &' ""

section "B-CLASS — a browser run is wrapped with its class, and refused backgrounded"
guarded "$R1" 'npx playwright test e2e/x.spec.ts'
expect_eq "BC1 a foreground browser run is ALLOWED" "0" "$ST"
expect_contains "BC1 …wrapped by the shim" "booked.sh" "$WRAP"
expect_contains "BC1 …carrying its class" "--class browser" "$WRAP"
expect_contains "BC1 …keyed by the command itself" "--suites npx_playwright_test_e2e_x.spec.ts -- " "$WRAP"
guarded "$R1" 'cd /tmp/x || exit 1; npx playwright test e2e/a.spec.ts'
expect_contains "BC3 a leading cd is not part of the key" "--suites npx_playwright_test_e2e_a.spec.ts -- " "$WRAP"
guarded "$R1" 'cd /tmp/y && npx playwright test e2e/a.spec.ts'
expect_contains "BC3 …and another tree running the one command keys the same word" "--suites npx_playwright_test_e2e_a.spec.ts -- " "$WRAP"
guarded "$R1" 'cd /tmp/y && npx next build'
expect_contains "BC3 …and a different heavy command from one tree keys its own word" "--suites npx_next_build -- " "$WRAP"
guarded "$R1" 'npx playwright test e2e/x.spec.ts &'
expect_eq "BC2 a backgrounded browser run is REFUSED" "2" "$ST"

section "B-EXPECT — a suite segment opening on BIONIC_EXPECT=red is wrapped as a run meant to fail"
# The word is a leading assignment of the suite segment itself, read by the command reader: the wrap then hands the
# shim `--expect red`, and the suite is named as it is without the word.
guarded "$R1" 'BIONIC_EXPECT=red tests/run.sh --only alpha.test.sh'
expect_eq "BE1 a declared run of a suite on the budget is ALLOWED" "0" "$ST"
expect_contains "BE1 …wrapped with the declaration" "--expect red" "$WRAP"
expect_contains "BE1 …and its suite named as without it" "--suites alpha.test.sh " "$WRAP"
guarded "$R1" "cd $R1 || exit 1; LOG=/tmp/be.log; set -o pipefail; BIONIC_EXPECT=red tests/run.sh --only alpha.test.sh 2>&1 | tee \"\$LOG\"; rc=\$?; echo \"rc=\$rc\" >> \"\$LOG\"; exit \$rc"
expect_contains "BE2 the doctrine's suite line with the word is wrapped with the declaration" "--expect red" "$WRAP"
expect_contains "BE2 …and names its suite" "--suites alpha.test.sh " "$WRAP"
guarded "$R1" 'tests/run.sh --only alpha.test.sh'
expect_contains "BE3 control: the same suite with no word is wrapped" "--suites alpha.test.sh " "$WRAP"
expect_absent "BE3 …and declares nothing" "--expect" "$WRAP"
guarded "$R1" 'echo "BIONIC_EXPECT=red" && tests/run.sh --only alpha.test.sh'
expect_contains "BE4 the word inside quotes on another segment: wrapped" "--suites alpha.test.sh " "$WRAP"
expect_absent "BE4 …and declares nothing" "--expect" "$WRAP"
guarded "$R1" 'BIONIC_EXPECT=red tests/run.sh --only alpha.test.sh && tests/run.sh --only beta.test.sh'
expect_contains "BE5 the word on one suite of two sharing one exit: wrapped" "booked.sh" "$WRAP"
expect_absent "BE5 …and declares nothing, since one code cannot invert for both" "--expect" "$WRAP"
guarded "$R1" 'LOG="a b" BIONIC_EXPECT=red tests/run.sh --only alpha.test.sh'
expect_contains "BE6 the word behind a quoted assignment is read" "--expect red" "$WRAP"

section "B-THREAD — a heavy run on the orchestrator's thread leaves it, as a suite does"
# The farm-out wall refuses a browser or compile run wherever it refuses a suite, and books nothing:
# the gate's store stays empty because no wrap is staged beside a refusal.
BT_GATE="$SANDBOX/bt-gate"
EXTRA_ENV="BIONIC_GATE_DIR=$BT_GATE"
for BT_CMD in 'npx playwright test e2e/x.spec.ts' 'npx next build'; do
  guarded "$R1" "$BT_CMD" ""
  expect_contains "BT1 on the main thread '$BT_CMD' is DENIED" '"permissionDecision":"deny"' "$OUT"
  expect_contains "BT1 …with the farm-out words" "belongs in a subagent" "$ERR"
  expect_empty "BT1 …booked into no shim" "$WRAP"
  expect_eq "BT1 …and the gate's store holds no request" "0" "$(ls "$BT_GATE/requests" 2>/dev/null | wc -l | tr -d ' ')"
done
guarded "$R1" 'bash tests/run.sh' ""
expect_contains "BT1 control: a suite on the main thread is denied the same way" '"permissionDecision":"deny"' "$OUT"
BT_SHORT="$(mk_payload "$R1" 'npx playwright test e2e/x.spec.ts' "" | jq -c '.tool_input.timeout = 60000')"
run_hook "$BT_SHORT" "$GUARD"
expect_empty "BT2 a SHORT browser run is not denied, as a short suite is not" "$OUT$ERR"
rm -f "$R1/.bionic/tmp/engaged-$SID.state"
guarded "$R1" 'npx playwright test e2e/x.spec.ts' ""
expect_eq "BT3 with no run engaged the same command passes" "0" "$ST"
expect_empty "BT3 …untouched" "$OUT$ERR$WRAP"
: > "$R1/.bionic/tmp/engaged-$SID.state"
EXTRA_ENV=""

finish
