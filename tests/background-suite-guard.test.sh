#!/bin/bash
# tests/background-suite-guard.test.sh — the suite wall in hooks/bash-walls.sh: inside a dispatched agent any test
# file runs through the door, a call of `tests/run.sh` naming no file is refused to every agent, a bare suite file is
# sent to the door, and an admitted suite command comes back wrapped in payload/scripts/booked.sh.
# HOME, CLAUDE_CONFIG_DIR and BIONIC_PLUGINS_DIR point into the sandbox so the loader cannot reach the installed plugin.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/roster-row.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
PAYLOAD_HOOKS="$REPO_ROOT/payload/hooks"
# This run may itself be booked; the wrap cells measure an unbooked caller.
unset BIONIC_SLOT_HELD BIONIC_SLOT_PLACE BIONIC_SLOT_QUIET
# The wall runs inside hooks/bash-walls.sh, behind its agent and armed-session partition.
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


# mk_repo <name> — an engaged, armed repo with an empty roster.
mk_repo() {
  local repo="$SANDBOX/$1/repo"
  mkdir -p "$repo/.bionic/tmp"
  git -C "$repo" init -q 2>/dev/null
  echo seed > "$repo/README.md"
# The door fires only where tests/run.sh takes --only.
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

# dispatched <repo> <agent id> <key=value>... — the launch row with `agent_id=` empty, then the agent's start through
# hooks/execution-recorder.sh, the only way the id reaches the roster.
REC="$PAYLOAD_HOOKS/execution-recorder.sh"
BSG_TYPE="bionic:senior-implementor"
BSG_TUID=0
# The start joins only a launch inside its window, so the row carries the dispatch wall's moment.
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

# `agent_type` rides with `agent_id`, or farm-out-reminder denies beside this wall; the 24h timeout keeps the timeout
# repair arm out of these cells.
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
# An allowed suite command's stdout is one `updatedInput` object, split into $WRAP (its command) and $WRAP_INPUT; any
# other stdout stays in $OUT.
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

VERR=""
guarded() {  # <repo> <command> [agent_id] [bg]
  # The detail reaches a reader only under BIONIC_WALL_VERBOSE=1: $ERR holds the line, $VERR the detail.
  run_hook "$(mk_payload "$1" "$2" "${3-$ACTOR}" "${4:-omit}")" "$GUARD"
  local _st="$ST" _out="$OUT" _err="$ERR" _saved="$EXTRA_ENV"
  VERR=""
  # Only a refused call is driven again.
  if [ "$_st" -ne 0 ]; then
    EXTRA_ENV="$EXTRA_ENV BIONIC_WALL_VERBOSE=1"
    run_hook "$(mk_payload "$1" "$2" "${3-$ACTOR}" "${4:-omit}")" "$GUARD"
    VERR="$ERR"
  fi
  EXTRA_ENV="$_saved"; ST="$_st"; OUT="$_out"; ERR="$_err"
}

section "ANY-ONE — an agent runs any one file through the door; a call naming no file is refused to every agent"
# fails-when: the wall still reads a list (a file the row never named, or an agent with no row, is refused), or the
# refusal of the whole suite went with it (an agent whose row names no file runs it).
R1=$(mk_repo any)
dispatched "$R1" "$ACTOR" name=w-any files=payload/scripts/lib/widget.sh
guarded "$R1" 'tests/run.sh --only gamma.test.sh'
expect_eq "ANY1 AC-5.2 a file the row never named runs" "0" "$ST"
expect_contains "ANY1 …wrapped by the shim, keyed by its file" "--suites gamma.test.sh " "$WRAP"
expect_contains "ANY1 …under the row's name" "--agent w-any " "$WRAP"
guarded "$R1" 'tests/run.sh --only alpha.test.sh beta.test.sh 2>&1 | tee /tmp/b.log'
expect_eq "ANY2 several files in one call run, tee'd as a brief runs them" "0" "$ST"
expect_contains "ANY2 …wrapped" "booked.sh" "$WRAP"
guarded "$R1" 'for s in alpha gamma; do tests/run.sh --only "$s.test.sh"; done'
expect_eq "ANY3 a loop over files runs" "0" "$ST"
expect_contains "ANY3 …wrapped" "booked.sh" "$WRAP"
guarded "$R1" 'pytest'
expect_eq "ANY4 a runner form runs" "0" "$ST"
expect_contains "ANY4 …wrapped" "booked.sh" "$WRAP"
guarded "$R1" 'tests/run.sh --only gamma.test.sh' "$OTHER"
expect_eq "ANY5 an agent no roster row names runs a file" "0" "$ST"
expect_contains "ANY5 …wrapped under its own id" "--agent $OTHER " "$WRAP"

ANY_LINE="bionic: suite-run refused — the follower runs the whole suite (tests/run.sh --only <file>)"
for sp in 'bash tests/run.sh' 'tests/run.sh' './tests/run.sh' "cd $R1 && tests/run.sh 2>&1 | tee /tmp/w.log"; do
  guarded "$R1" "$sp"
  expect_eq "ANY6 AC-5.3 [$sp], naming no file, is refused" "2" "$ST"
  expect_eq "ANY6 …its line saying the follower runs it" "$ANY_LINE" "${ERR%%$'\n'*}"
  expect_empty "ANY6 …with nothing staged to run it" "$WRAP"
done
R1W=$(mk_repo any-whole)
dispatched "$R1W" "$ACTOR" name=w-whole files=
guarded "$R1W" 'bash tests/run.sh'
expect_eq "ANY7 an agent whose row names no file is refused the whole suite too" "2|$ANY_LINE" "$ST|${ERR%%$'\n'*}"
guarded "$R1W" 'tests/run.sh --only gamma.test.sh'
expect_eq "ANY7 …and runs one file" "0" "$ST"

for sp in 'bash tests/gamma.test.sh' 'sudo bash tests/gamma.test.sh' '( bash tests/gamma.test.sh )' './tests/gamma.test.sh' \
          'PIN=/tmp/p bash tests/gamma.test.sh'; do
  guarded "$R1" "$sp"
  expect_eq "ANY8 a bare file [$sp] is sent to the door" "2" "$ST"
  expect_contains "ANY8 …by its name" "use tests/run.sh --only gamma.test.sh" "$ERR"
done
guarded "$R1" 'echo "next up: bash tests/gamma.test.sh"'
expect_eq "ANY9 prose naming a file is no run" "0" "$ST"
expect_empty "ANY9 …and comes back as typed" "$OUT$ERR$WRAP"

section "B6 — scope: the arm is the AGENT's, and the session must be engaged"
# farm-out-reminder speaks for the main thread, so B6 asserts only that this wall's own words are absent.
run_hook "$(mk_payload "$R1" 'bash tests/gamma.test.sh' "")" "$GUARD"
expect_eq "B6a a MAIN-THREAD payload leaves the door silent" "0" "$ST"
expect_absent "B6a …with no door refusal in it" "use tests/run.sh --only" "$ERR"
expect_absent "B6a …and no backgrounded-suite refusal either" "never read" "$ERR"
guarded "$R1" 'bash tests/gamma.test.sh'
expect_eq "B6a control: the same command from an agent context REFUSES" "2" "$ST"
expect_contains "B6a control: …by the door's words" "use tests/run.sh --only" "$ERR"

run_hook "$(mk_payload "$R1" 'bash tests/gamma.test.sh' "" true)" "$GUARD"
expect_eq "B6b …and a MAIN-THREAD backgrounded suite is silent too" "0" "$ST"
guarded "$R1" 'tests/run.sh --only gamma.test.sh' "$ACTOR" true
expect_eq "B6b control: backgrounded from an agent context, REFUSED" "2" "$ST"

rm -f "$R1/.bionic/tmp/engaged-$SID.state"
guarded "$R1" 'bash tests/run.sh'
expect_eq "B6c an unengaged session is silent even for the whole suite (through the guard)" "0" "$ST"
run_hook "$(mk_payload "$R1" 'bash tests/gamma.test.sh' "$ACTOR")" "$GUARD"
expect_eq "B6c …and for a bare file as well" "0" "$ST"
expect_empty "B6c …silently" "$OUT$ERR"
: > "$R1/.bionic/tmp/engaged-$SID.state"
guarded "$R1" 'bash tests/run.sh'
expect_eq "B6c control: with the marker back, it REFUSES again" "2" "$ST"

R6=$(mk_repo b6)
rm -f "$R6/.bionic/tmp/roster-$SID.state"
guarded "$R6" 'bash tests/run.sh'
expect_eq "B6d an unarmed session is silent (the guard in front never runs the wall)" "0" "$ST"

section "B8 — the arm is scoped to THIS repo, and a mode that runs nothing spends nothing"

guarded "$R1" 'bash tests/run.sh --dry-run'
expect_eq "B8a the runner's --dry-run mode, which runs nothing, is ALLOWED" "0" "$ST"
expect_empty "B8a …silently" "$OUT$ERR"

guarded "$R1" 'bash tests/run.sh'
expect_eq "B8b control: without the flag the full tree is still REFUSED" "2" "$ST"

guarded "$R1" 'bash /tmp/scratch-probe/probe2.test.sh'
expect_eq "B8c a bare suite file OUTSIDE the repo is allowed" "0" "$ST"
expect_empty "B8c …silently" "$OUT$ERR"
guarded "$R1" 'bash /some/other/tree/tests/run.sh'
expect_eq "B8d …and so is a full tree that is not this one" "0" "$ST"
guarded "$R1" '/bin/bash /private/tmp/scratch/replay/run.sh'
expect_eq "B8d2 a script merely NAMED run.sh is not the full tree, and is allowed (T24)" "0" "$ST"
expect_empty "B8d2 …silently" "$OUT$ERR"

guarded "$R1" 'bash tests/probe2.test.sh'
expect_eq "B8e control: the same bare file INSIDE the repo is REFUSED" "2" "$ST"

# The cwd holds alpha.test.sh and beta.test.sh: an unguarded `*.test.sh` would expand in the hook's cwd.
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
  VERR=$(cd "$_dir" && printf '%s' "$_payload" | env HOME="$FAKE_HOME" \
          CLAUDE_CONFIG_DIR="$FAKE_HOME/.claude" BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" \
          CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= BIONIC_WALL_VERBOSE=1 \
          bash "$GUARD" 2>&1 >/dev/null)
  return 0
}
guarded_from "$BSG_GLOBDIR" "$R1" 'bash tests/*.test.sh'
expect_eq "B8f a glob target is REFUSED by its literal name" "2" "$ST"
expect_contains "B8f …naming the unexpanded word, not the files beside the hook" "*.test.sh" "$VERR"

section "B12 — a shell-backgrounded suite is caught like a tool-backgrounded one (D8, REQ-6)"
# The Bash tool's `run_in_background` key is omitted; ARM 1 fires on any suite, so R1 is reused.
for sp in 'bash tests/run.sh &' \
          'nohup bash tests/run.sh &' \
          'while :; do bash tests/run.sh; done &' \
          '( bash tests/run.sh ) &' \
          'bash tests/run.sh > /tmp/bg-x.log 2>&1 &' \
          'bash tests/run.sh & disown'; do
  guarded "$R1" "$sp"
  expect_eq "B12a shell-backgrounded [$sp] is REFUSED" "2" "$ST"
done

guarded "$R1" 'setsid bash tests/run.sh'
expect_eq "B12b setsid (no &) is REFUSED" "2" "$ST"

# A foreground call through the door is admitted, so a refusal here could only be ARM 1's.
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
guarded "$R1" 'BIONIC_EXPECT=red tests/run.sh --only alpha.test.sh'
expect_eq "BE1 a run meant to fail, through the door, is ALLOWED" "0" "$ST"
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

section "B-MARK — a reviewer's run is marked for the settled head; a writer's, the whole suite and a typed mark are not"
# fails-when: no mark rides a reviewer's suite or run; a writer's run, or a refused call, files one; or a mark typed into
# the command passes the wall.
MK_GATE="$SANDBOX/mk-gate"; EXTRA_ENV="BIONIC_GATE_DIR=$MK_GATE"
mk_marks() { find "$MK_GATE/marks" -type f 2>/dev/null | wc -l | tr -d ' '; }
mk_nonce() { printf '%s' "$WRAP" | sed -nE 's/^BIONIC_GATE_MARK=([0-9a-f]{24}) bash .*/\1/p'; }
RMK=$(mk_repo mk); MK_CRITIC="as13critic-0a1b2c3d4e5f6071"; MK_WRITER="as13writer-8a9b0c1d2e3f4051"
BSG_TYPE="bionic:critic" dispatched "$RMK" "$MK_CRITIC" name=critic-T28 files=
guarded "$RMK" 'tests/run.sh --only alpha.test.sh' "$MK_CRITIC"
MK_N="$(mk_nonce)"
expect_eq "MK1 AC-18.1 a reviewer's suite is allowed and wrapped, a 24-hex mark before the wrap" "0|24" "$ST|${#MK_N}"
expect_eq "MK1b …the mark filed in the gate's store, naming the reviewer's row" "agent=critic-T28" "$(grep '^agent=' "$MK_GATE/marks/$MK_N" 2>/dev/null)"
guarded "$RMK" "npx jest --testPathPatterns 'x'" "$MK_CRITIC"
expect_eq "MK2 AC-18.1 …and so is its run, by a second mark" "0|24|2" "$ST|$(mk_nonce | awk '{ print length($0) }')|$(mk_marks)"
guarded "$RMK" 'bash tests/run.sh' "$MK_CRITIC"
expect_eq "MK3 the whole suite is refused to the reviewer, and files no mark" "2|2" "$ST|$(mk_marks)"
guarded "$RMK" "BIONIC_GATE_MARK=$MK_N tests/run.sh --only alpha.test.sh" "$MK_CRITIC"
expect_eq "MK4 a mark typed into the command is refused" "2|2" "$ST|$(mk_marks)"
expect_contains "MK4b …saying the mark is the wall's to write" "BIONIC_GATE_MARK is the suite wall's to write" "$VERR"
dispatched "$RMK" "$MK_WRITER" name=implementor-T1 files=lib/a.sh
guarded "$RMK" 'tests/run.sh --only alpha.test.sh' "$MK_WRITER"
expect_eq "MK5 AC-18.2 a writer's run of the same suite is allowed and wrapped (the positive)" "0|yes" \
  "$ST|$(printf '%s' "$WRAP" | grep -q 'booked\.sh' && echo yes)"
expect_eq "MK5b …and carries no mark, and files none" "|2" "$(mk_nonce)|$(mk_marks)"
EXTRA_ENV=""

section "DECLARED — a project's declared test command is a suite, and a lock program in front is taken off"
# fails-when: the declared command, bare or behind lockf or flock, runs unwrapped and asks the gate nothing; bionic's
# runner behind lockf is not read as a suite; another command of the project is wrapped; or a project that declares
# nothing reads the command as a suite.
RDD=$(mk_repo declared)
printf 'test-command: node scripts/run-tests.mjs\ntest-files: tests/*.test.mjs\n' > "$RDD/.bionic/config.yaml"
dispatched "$RDD" "$ACTOR" name=w-decl files=scripts/a.mjs
DD_BIN="$SANDBOX/dd-bin"; DD_LOCK="$SANDBOX/dd.lock"; DD_RUN='node scripts/run-tests.mjs second tests/a.test.mjs'
mkdir -p "$DD_BIN"
for dd_p in node lockf flock; do printf '#!/bin/sh\nexit 0\n' > "$DD_BIN/$dd_p"; chmod +x "$DD_BIN/$dd_p"; done
# dd_requests <store name> <wrapped command> -> how many requests running it files in that store, on an idle machine.
dd_requests() {
  local gd="$SANDBOX/dd-gate-$1"
  shift
  ( cd "$RDD" && env -u BIONIC_GATE_ADMIT -u BIONIC_GATE_AGENT PATH="$DD_BIN:$PATH" HOME="$FAKE_HOME" \
      CLAUDE_CODE_SESSION_ID="$SID" BIONIC_GATE_DIR="$gd" BIONIC_GATE_POLL=0.1 BIONIC_PROBE_CORES=8 \
      BIONIC_PROBE_TOTAL_MB=8192 BIONIC_PROBE_USED_PCT=10 BIONIC_PROBE_FREE_PCT=90 BIONIC_PROBE_FREE_MB=7372 \
      BIONIC_PROBE_BUSY_CORES=0 BIONIC_PROBE_BUSY_CORES_5M=0 BIONIC_PROBE_LOAD_1M=0 BIONIC_PROBE_SWAP_PCT=0 \
      BIONIC_PRESSURE_RING="$gd.ring" bash -c "$1" ) >/dev/null 2>&1
  find "$gd/requests" -type f -name '[0-9]*' 2>/dev/null | wc -l | tr -d ' '
}
DD_N=0
for dd_c in "$DD_RUN" "lockf -k -t 5 $DD_LOCK $DD_RUN" "flock -w 5 $DD_LOCK $DD_RUN" "flock -w 5 $DD_LOCK -c '$DD_RUN'"; do
  guarded "$RDD" "$dd_c"
  expect_eq "DD1 the declared command [$dd_c] runs" "0" "$ST"
  expect_contains "DD1 …wrapped by the shim" "booked.sh" "$WRAP"
  DD_N=$((DD_N + 1))
  expect_eq "DD1 …and the wrap, run, files one request with the gate" "1" "$(dd_requests "$DD_N" "$WRAP")"
done
guarded "$RDD" 'node scripts/other.mjs'
expect_eq "DD2 another node command of the same project runs" "0" "$ST"
expect_empty "DD2 …as typed, asking the gate nothing" "$OUT$ERR$WRAP"
RDN=$(mk_repo undeclared)
dispatched "$RDN" "$ACTOR" name=w-undecl files=scripts/a.mjs
guarded "$RDN" 'tests/run.sh --only gamma.test.sh'
expect_contains "DD3 in a project that declares nothing bionic's runner is wrapped" "--suites gamma.test.sh " "$WRAP"
guarded "$RDN" "$DD_RUN"
expect_eq "DD3 …and the same node command runs as typed" "0|" "$ST|$OUT$ERR$WRAP"
guarded "$RDN" "lockf -k $DD_LOCK tests/run.sh --only gamma.test.sh"
expect_contains "DD4 bionic's runner behind lockf reads as a suite and is wrapped" "--suites gamma.test.sh " "$WRAP"
guarded "$RDN" "lockf -t 5 $DD_LOCK bash tests/run.sh"
expect_eq "DD4 …and naming no file behind lockf is refused as the whole suite" "2|$ANY_LINE" "$ST|${ERR%%$'\n'*}"

section "CHECKS — a typecheck, a lint and a command the project names are load, at one test run's share"
# fails-when: one of them runs unwrapped, a test suite the project names is wrapped as a check, or an unmeasured check is
# promised the free room.
printf 'heavy-commands: node scripts/gen.mjs, npm test\n' > "$RDN/.bionic/config.yaml"
ck_class() {  # <command> -> the class its wrap carries, suite for a wrap with none, else none and what was said
  guarded "$RDN" "$1"
  case "$WRAP" in *' --class '*) WRAP="${WRAP#* --class }"; echo "${WRAP%% *}" ;; *booked.sh*) echo suite ;; *) echo "none$OUT$ERR" ;; esac
}
for ck_c in 'tsc --noEmit' 'npx tsc --noEmit' 'next lint' 'npm run typecheck' 'yarn lint' 'npx eslint .' 'cargo clippy' 'node scripts/gen.mjs --all'; do
  expect_eq "CK1 [$ck_c] is load" "check" "$(ck_class "$ck_c")"
done
for ck_c in 'npm test' 'tsc --noEmit && npm test' "bash -c 'tsc --noEmit; npm test'"; do
  expect_eq "CK2 [$ck_c] stays a suite" "suite" "$(ck_class "$ck_c")"
done
for ck_c in 'node scripts/other.mjs' 'tsc --version' 'npm run format'; do
  expect_eq "CK3 [$ck_c] is none" "none" "$(ck_class "$ck_c")"
done
guarded "$RDN" 'node scripts/gen.mjs'
dd_requests ck "$WRAP" > /dev/null
expect_eq "CK4 an unmeasured check is promised one test run's cores, not the room" "promise=0:1.61:0" \
  "$(grep -h '^promise=' "$SANDBOX"/dd-gate-ck/requests/[0-9]*)"
guarded "$R1" 'tsc --noEmit' ""
expect_contains "CK5 on the main thread a check is DENIED" '"permissionDecision":"deny"' "$OUT"
run_hook "$(mk_payload "$R1" 'tsc --noEmit' "" | jq -c '.tool_input.timeout = 60000')" "$GUARD"
expect_contains "CK5 …and with a short timeout it passes, booked" "--class check" "$ST$WRAP"

section "ONE-CALL-WORDS — every page a writer reads puts several suites in one call"
# fails-when: a source block, a role page or the delivered context page tells a writer one suite a call.
OC_FORM='tests/run.sh --only a.test.sh b.test.sh'
OC_OLD_RE='one call each|once per call|one suite a call'
for oc_f in agents-src/blocks/dispatch-rules.md agents-src/blocks/survival.md agents/*.md payload/context/survival.md; do
  oc_body="$(cat "$REPO_ROOT/$oc_f")"
  expect_contains "OC1 $oc_f puts several suites in one call" "$OC_FORM" "$oc_body"
  expect_no_regex "OC1 …and says one suite a call nowhere" "$OC_OLD_RE" "$oc_body"
done

finish
