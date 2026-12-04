#!/bin/bash
# Tests for hooks/stop-check.sh, the observation: a producer the orchestrator runs by hand before stopping an agent.
# Its contract is resolve the target, print the evidence tier, decide nothing; no verdict word ever appears in its output.
# Hermetic: every run is in a mktemp'd sandbox with its own HOME and git repo.
# Usage: bash tests/stop-check.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
. "$(dirname "$0")/lib/live-answer.sh"
. "$(dirname "$0")/lib/wait.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/swept-marker.sh"
# The one bound-marker builder.
. "$(dirname "$0")/lib/bound-marker.sh"

CHECK="${BIONIC_HOOKS_DIR}/stop-check.sh"
WRITER="${BIONIC_HOOKS_DIR}/dispatch-preflight.sh"

# `cd … && pwd` normalizes the path: a trailing-slash $TMPDIR would slugify differently from the cwd the script sees.
SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/stop-check-test.XXXXXX")" && pwd)"
trap 'rm -rf "$SANDBOX"' EXIT

expect_absent_ci() {  # <label> <needle> <haystack> — case-insensitive absence
  expect_absent "$1" "$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')" \
    "$(printf '%s' "$3" | tr '[:upper:]' '[:lower:]')"
}

# Fixture fidelity: the directory layout, meta.json field set, agent-id shapes and JSONL working-log shape are copies of
# captured and live-read forms; only the message text, the deliverable files and the git history are synthesized.

slugify() { printf '%s' "$1" | sed 's/[^a-zA-Z0-9]/-/g'; }

make_world() {
  local name="$1"
  local home="$SANDBOX/$name/home" repo="$SANDBOX/$name/repo"
  mkdir -p "$home" "$repo"
  git -C "$repo" init -q 2>/dev/null
  git -C "${repo:?}" config user.email t@example.com
  git -C "${repo:?}" config user.name "T"
  echo "seed" > "$repo/README.md"
  git -C "$repo" add README.md
  git -C "$repo" commit -qm "seed commit" 2>/dev/null
  printf '%s|%s|%s\n' "$home" "$repo" "$(slugify "$repo")"
}

# A target resolves against the newest recorded ListAgents answer in the observing session's transcript, so every world
# needs a prompt, the assistant's ListAgents call and the harness's answer, in that order (the order is what makes it fresh).
# The body is composed by tests/lib/live-answer.sh from the committed corpus of real answers.
LIVE_ANSWER_TYPE="bionic:senior-implementor"

la_body() {
  live_answer_body "$@"
}

plant_live() {
  local tr="$1" freshness="$2"; shift 2
  local body; body=$(la_body "$@")
  {
    jq -nc --arg ts "2026-09-05T00:50:00.000Z" \
      '{type:"user",timestamp:$ts,message:{role:"user",content:"go"}}'
    jq -nc --arg ts "2026-09-05T00:51:00.000Z" \
      '{type:"assistant",timestamp:$ts,message:{role:"assistant",content:[{type:"tool_use",id:"toolu_01FIXTURELISTAGENTS",name:"ListAgents",input:{}}]}}'
    jq -nc --arg ts "2026-09-05T00:52:23.349Z" --arg b "$body" \
      '{type:"user",timestamp:$ts,message:{role:"user",content:[{type:"tool_result",tool_use_id:"toolu_01FIXTURELISTAGENTS",content:$b}]}}'
    if [ "$freshness" = "stale" ]; then
      jq -nc --arg ts "2026-09-05T00:53:00.000Z" \
        '{type:"user",timestamp:$ts,message:{role:"user",content:"a later turn"}}'
    fi
  } > "$tr"
  return 0
}

add_live() {
  local home="$1" slug="$2" sid="$3"; shift 3
  local f="$home/.claude/projects/$slug/$sid.names" names=() n
  mkdir -p "$home/.claude/projects/$slug"
  for n in "$@"; do printf '%s\n' "$n" >> "$f"; done
  while IFS= read -r n; do [ -n "$n" ] && names+=("$n"); done < "$f"
  plant_live "$home/.claude/projects/$slug/$sid.jsonl" fresh "${names[@]}"
  return 0
}

# `MK_AGENT_ROW=no` plants everything except the roster row. Plants the working log and metadata, a line in the session's
# live set and a roster row carrying the agent id; the first session a world plants under is its primary one.
make_agent() {
  local home="$1" slug="$2" sid="$3" aid="$4" aname="$5" text="$6" extra="${7:-}"
  local dir="$home/.claude/projects/$slug/$sid/subagents"
  local repo="${home%/home}/repo"
  mkdir -p "$dir"
  [ -f "$home/.fixture-sid" ] || printf '%s\n' "$sid" > "$home/.fixture-sid"
  add_live "$home" "$slug" "$sid" "$aname"
  if [ "${MK_AGENT_ROW:-yes}" = "yes" ]; then
    mkdir -p "$repo/.bionic/tmp"
    local rf="$repo/.bionic/tmp/roster-$sid.state"
    [ -f "$rf" ] || roster_header > "$rf"
    roster_row_fixture status=identified session="$sid" name="$aname" agent_id="$aid" \
      launched_at=2026-08-05T00:00:00Z teammate_id= adopted_from= >> "$rf"
  fi
  if [ -n "$extra" ]; then
    printf '{"agentType":"general-purpose","description":"a test agent","name":"%s","toolUseId":"toolu_01TEST","spawnDepth":0,%s}\n' \
      "$aname" "$extra" > "$dir/agent-$aid.meta.json"
  else
    printf '{"agentType":"general-purpose","description":"a test agent","name":"%s","toolUseId":"toolu_01TEST","spawnDepth":0}\n' \
      "$aname" > "$dir/agent-$aid.meta.json"
  fi
  {
    printf '{"type":"user","message":{"content":[{"type":"text","text":"go"}]}}\n'
    printf '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Read","input":{}}]}}\n'
    printf '{"type":"assistant","message":{"content":[{"type":"text","text":%s}]}}\n' "$(printf '%s' "$text" | jq -Rs .)"
  } > "$dir/agent-$aid.jsonl"
  printf '%s\n' "$dir"
}

# CLAUDE_CONFIG_DIR is redirected beside HOME: the observation reads it first, and an exported real one would be read.
# The session key is the world's primary session, pinned so an unpinned test cannot read the running session's live set.
run_check() {
  local home="$1" repo="$2"; shift 2
  local sid; sid=$(cat "$home/.fixture-sid" 2>/dev/null) || sid=""
  ( cd "$repo" && HOME="$home" CLAUDE_CONFIG_DIR="$home/.claude" CLAUDE_CODE_SESSION_ID="$sid" \
      bash "$CHECK" "$@" 2>&1 )
}

# run_check_as <own-session-id> ... runs with CLAUDE_CODE_SESSION_ID set; run_check_nosid has no session key, so it refuses.
run_check_nosid() {
  local home="$1" repo="$2"; shift 2
  ( cd "$repo" && HOME="$home" CLAUDE_CONFIG_DIR="$home/.claude" \
      env -u CLAUDE_CODE_SESSION_ID bash "$CHECK" "$@" 2>&1 )
}

# The claims reader's own look (lib/observe.sh observe_claims_live): the pattern in the process table. A forked marker
# shows its argv only once it has exec'd, so a run that reads before that finds nothing; the suite waits for the exec.
claims_see() {
  if command -v pgrep >/dev/null 2>&1; then pgrep -f -- "$1" >/dev/null 2>&1; else ps -eo command 2>/dev/null | /usr/bin/grep -qF -- "$1"; fi
}

run_check_as() {
  local sid="$1" home="$2" repo="$3"; shift 3
  ( cd "$repo" && HOME="$home" CLAUDE_CONFIG_DIR="$home/.claude" CLAUDE_CODE_SESSION_ID="$sid" \
      bash "$CHECK" "$@" 2>&1 )
}

section "Section 1: target resolution against on-disk metadata (AC-3)"

IFS='|' read -r H1 R1 S1 <<< "$(make_world w1)"
make_agent "$H1" "$S1" "11111111-1111-1111-1111-111111111111" \
  "aw1r-task-4-3-3202dd476c0b4a5e" "w1r-task-4-3" \
  "I already completed this review — resending now." \
  '"model":"opus","taskKind":"in_process_teammate","teamName":"session-11111111","customAgentType":"senior-implementor"' >/dev/null

OUT=$(run_check "$H1" "$R1" "w1r-task-4-3"); ST=$?
expect_status "resolving by name exits 0" 0 "$ST"
expect_contains "resolves a target typed as a NAME to its agent id" "aw1r-task-4-3-3202dd476c0b4a5e" "$OUT"

OUT=$(run_check "$H1" "$R1" "aw1r-task-4-3-3202dd476c0b4a5e"); ST=$?
expect_status "resolving by agent id exits 0" 0 "$ST"
expect_contains "resolves a target typed as an AGENT ID" "aw1r-task-4-3-3202dd476c0b4a5e" "$OUT"

OUT=$(run_check "$H1" "$R1" "w1r-task-4-3@session-11111111"); ST=$?
expect_status "resolving by name@team exits 0" 0 "$ST"
expect_contains "resolves a target typed as name@team" "aw1r-task-4-3-3202dd476c0b4a5e" "$OUT"

OUT=$(run_check "$H1" "$R1" "no-such-agent"); ST=$?
expect_status "unresolvable target exits 1" 1 "$ST"

make_agent "$H1" "$S1" "11111111-1111-1111-1111-111111111111" \
  "a567bd5c6d1e03d67" "w1r-task-4-3" "older run" >/dev/null
OUT=$(run_check "$H1" "$R1" "w1r-task-4-3"); ST=$?
expect_status "a second live entry of one name no longer blocks the observation" 0 "$ST"
expect_contains "…it resolves to the id the ROSTER carries" "a567bd5c6d1e03d67" "$OUT"
expect_absent_ci "…and nothing is called ambiguous" "ambiguous" "$OUT"

# A typed agent id records the observation for the row it names, never the last row of its name.
IFS='|' read -r H1C R1C S1C <<< "$(make_world w1c)"
AIDA="atypedid-1111111111111111"
AIDB="atypedid-2222222222222222"
make_agent "$H1C" "$S1C" "11111111-1111-1111-1111-111111111111" \
  "$AIDA" "typedid" "the id-A twin" >/dev/null
make_agent "$H1C" "$S1C" "11111111-1111-1111-1111-111111111111" \
  "$AIDB" "typedid" "the id-B twin" >/dev/null

OUT=$(run_check "$H1C" "$R1C" "$AIDA"); ST=$?
M=$(printf '%s\n' "$OUT" | grep '^stop-check-observation/')
expect_status "an id typed for the FIRST twin: still resolves" 0 "$ST"
expect_contains "…and the machine line records ITS OWN id" "target=$AIDA" "$M"
expect_absent "…never the id of the twin nobody typed" "$AIDB" "$M"

OUT=$(run_check "$H1C" "$R1C" "$AIDB"); ST=$?
M=$(printf '%s\n' "$OUT" | grep '^stop-check-observation/')
expect_status "…and typed for the SECOND twin: also resolves" 0 "$ST"
expect_contains "…records ITS OWN id, not the roster's last row" "target=$AIDB" "$M"
expect_absent "…never the first twin's id" "$AIDA" "$M"

IFS='|' read -r H1D R1D S1D <<< "$(make_world w1d)"
AIDSOLO="asoloagent-3333333333333333"
make_agent "$H1D" "$S1D" "11111111-1111-1111-1111-111111111111" \
  "$AIDSOLO" "soloagent" "the only row" >/dev/null
OUT=$(run_check "$H1D" "$R1D" "soloagent"); ST=$?
M=$(printf '%s\n' "$OUT" | grep '^stop-check-observation/')
expect_status "a bare name on a single-row roster: unchanged" 0 "$ST"
expect_contains "…still records that row's id" "target=$AIDSOLO" "$M"

make_agent "$H1" "$S1" "33333333-3333-3333-3333-333333333333" \
  "adeparted-4444444444444444" "departed" "finished long ago" >/dev/null
OUT=$(run_check "$H1" "$R1" "departed"); ST=$?
expect_status "an agent on disk with no roster row exits 1" 1 "$ST"
expect_contains "…and says which fact is missing" "no agent id" "$OUT"
expect_absent_ci "…and never asks for a ListAgents call" "ListAgents" "$OUT"

section "Section 2: the evidence tier is printed (AC-3)"

IFS='|' read -r H2 R2 S2 <<< "$(make_world w2)"
DIR2=$(make_agent "$H2" "$S2" "33333333-3333-3333-3333-333333333333" \
  "aquiet-reviewer-deadbeefdeadbeef" "quiet-reviewer" \
  "I already completed this review — resending now.")
echo "the deliverable body, with substance" > "$R2/report.md"

OUT=$(run_check "$H2" "$R2" "quiet-reviewer" "report.md" "missing-report.md")

expect_contains "last message from the agent printed" "I already completed this review" "$OUT"

expect_contains "repo activity printed" "seed commit" "$OUT"

section "Section 4: no seam — the default projects root is derived, not injected"

IFS='|' read -r H4 R4 S4 <<< "$(make_world w4)"
make_agent "$H4" "$(slugify "$SANDBOX/some-other-project")" \
  "44444444-4444-4444-4444-444444444444" "aforeign-1234567890abcdef" "foreign" "hi" >/dev/null
OUT=$(run_check "$H4" "$R4" "foreign"); ST=$?
expect_status "an agent found only outside this project still resolves" 0 "$ST"

IFS='|' read -r H4B R4B S4B <<< "$(make_world w4b)"
make_agent "$H4B" "$S4B" "55555555-5555-5555-5555-555555555555" \
  "alocal-1234567890abcdef" "local" "hi" >/dev/null
OUT=$(run_check "$H4B" "$R4B" "local"); ST=$?
expect_status "an agent under this project's slug resolves" 0 "$ST"
expect_contains "…and its transcript was found under this project's own slug" \
  "$S4B/55555555-5555-5555-5555-555555555555/subagents" "$OUT"

section "Section 5: usage and hostile inputs"

OUT=$(run_check "$H1" "$R1"); ST=$?
expect_status "no target argument exits 1" 1 "$ST"

OUT=$(run_check "$H2" "$R2" '*'); ST=$?
expect_status "a glob target does not resolve" 1 "$ST"

OUT=$( cd "$SANDBOX" && HOME="$H2" CLAUDE_CONFIG_DIR="$H2/.claude" \
       CLAUDE_CODE_SESSION_ID="$(cat "$H2/.fixture-sid")" bash "$CHECK" "quiet-reviewer" 2>&1 ); ST=$?
expect_status "runs from a non-repo cwd without crashing" 1 "$ST"
expect_contains "…resolving the target against the live set all the same" \
  "OBSERVATION — target as typed: quiet-reviewer" "$OUT"
expect_contains "…and naming the fact a cwd outside the repo cannot supply" "no agent id" "$OUT"

section "Section 6: the progress artifact — D-6's evidence level below the agent"

IFS='|' read -r H6 R6 S6 <<< "$(make_world w6)"
make_agent "$H6" "$S6" "66666666-6666-6666-6666-666666666666" \
  "along-runner-66666666666666aa" "long-runner" "running the suite" >/dev/null

PROG_DIR="$R6/.bionic/tmp"
mkdir -p "$PROG_DIR"
PROG="$PROG_DIR/w6.progress"
printf 'step 1 done\n' > "$PROG"

OUT6_FRESH=$(run_check "$H6" "$R6" "long-runner" --progress "$PROG")
OUT6_MISS=$(run_check "$H6" "$R6" "long-runner" --progress "$PROG_DIR/never-written.progress"); ST=$?
expect_status "a missing progress artifact is not an error" 0 "$ST"

# A contracted path is resolved by the evidence gate's rule: `record/`-led under the docs root, a bare relative path
# against the project root, an absolute one as it stands. Each arm has a paired negative.
mkdir -p "$R6/.bionic/docs/record/epic-17-w6"
DOCS_PROG="$R6/.bionic/docs/record/epic-17-w6/w6.progress"
printf 'step 1 done\n' > "$DOCS_PROG"

OUT6_REC=$(run_check "$H6" "$R6" "long-runner" --progress "record/epic-17-w6/w6.progress")
expect_contains "…and the machine line says present, not absent" "progress_state=present" "$OUT6_REC"
expect_contains "…and the path is reported as the contract spelled it" \
  "progress=record/epic-17-w6/w6.progress" "$OUT6_REC"

rm -f "$DOCS_PROG"
OUT6_REC_GONE=$(run_check "$H6" "$R6" "long-runner" --progress "record/epic-17-w6/w6.progress")
expect_contains "…machine line agrees" "progress_state=absent" "$OUT6_REC_GONE"

mkdir -p "$R6/record/epic-17-w6"
printf 'the appeasement copy\n' > "$R6/record/epic-17-w6/w6.progress"
OUT6_REC_REPO=$(run_check "$H6" "$R6" "long-runner" --progress "record/epic-17-w6/w6.progress")
expect_regex "a repo-root copy does not answer for a record/-led path" \
  '^progress: record/epic-17-w6/w6\.progress  ABSENT' "$OUT6_REC_REPO"
rm -rf "$R6/record"
printf 'step 1 done\n' > "$DOCS_PROG"

printf 'plain\n' > "$R6/plain.progress"
OUT6_PLAIN=$(run_check "$H6" "$R6" "long-runner" --progress "plain.progress")
expect_regex "a bare relative progress path still resolves against the project root" \
  '^progress: plain\.progress  last-write' "$OUT6_PLAIN"
rm -f "$R6/plain.progress"
OUT6_PLAIN_GONE=$(run_check "$H6" "$R6" "long-runner" --progress "plain.progress")
expect_regex "…paired negative: removed, it reads ABSENT" \
  '^progress: plain\.progress  ABSENT' "$OUT6_PLAIN_GONE"

expect_regex "an absolute progress path is untouched by the rule" \
  '^progress: .*w6\.progress  last-write' \
  "$(run_check "$H6" "$R6" "long-runner" --progress "$PROG")"

OUT6_DEL=$(run_check "$H6" "$R6" "long-runner" "record/epic-17-w6/w6.progress")
expect_contains "…and the machine line names it present, as contracted" \
  "present:record/epic-17-w6/w6.progress" "$OUT6_DEL"
rm -f "$DOCS_PROG"
OUT6_DEL_GONE=$(run_check "$H6" "$R6" "long-runner" "record/epic-17-w6/w6.progress")
expect_regex "…paired negative: removed, the deliverable reads ABSENT" \
  'record/epic-17-w6/w6\.progress — ABSENT' "$OUT6_DEL_GONE"

OUT6_TWO=$(run_check "$H6" "$R6" "long-runner" --progress "$PROG" --progress "$PROG"); ST=$?
expect_status "a second --progress flag exits 1" 1 "$ST"

OUT6_BARE=$(run_check "$H6" "$R6" "long-runner" --progress); ST=$?
expect_status "--progress with no path exits 1" 1 "$ST"

OUT6_EMPTY=$(run_check "$H6" "$R6" "long-runner" --progress ""); ST=$?
expect_status "--progress with an empty path exits 1" 1 "$ST"

echo "the deliverable body" > "$R6/report.md"
OUT6_BOTH=$(run_check "$H6" "$R6" "long-runner" "report.md" --progress "$PROG")
expect_regex "a deliverable named alongside --progress is still reported" \
  'report\.md — PRESENT' "$OUT6_BOTH"
expect_absent_ci "the flag itself is never reported as a deliverable" "  --progress —" "$OUT6_BOTH"
expect_absent_ci "the flag's value is never reported as a deliverable" "w6.progress — " "$OUT6_BOTH"

OUT6_LEAD=$(run_check "$H6" "$R6" --progress "$PROG" "long-runner"); ST=$?
expect_status "--progress BEFORE the target exits 1" 1 "$ST"

OUT6_LEAD_STDOUT=$( cd "$R6" && HOME="$H6" CLAUDE_CONFIG_DIR="$H6/.claude" \
  bash "$CHECK" --progress "$PROG" "long-runner" 2>/dev/null )
expect_eq "a usage error writes nothing to stdout" "" "$OUT6_LEAD_STDOUT"

OUT6_TYPO=$(run_check "$H6" "$R6" "long-runner" --progres "$PROG"); ST=$?
expect_status "a mistyped flag exits 1 instead of becoming a deliverable" 1 "$ST"
expect_absent_ci "a mistyped flag is never reported as a deliverable" "--progres —" "$OUT6_TYPO"

OUT6_EQ=$(run_check "$H6" "$R6" "long-runner" "--progress=$PROG"); ST=$?
expect_status "--progress=<path> exits 1 (one spelling, the one the recorder reads)" 1 "$ST"

OUT6_HELP=$(run_check "$H6" "$R6" --help); ST=$?
expect_status "--help exits 1" 1 "$ST"

OUT6_TRAIL=$(run_check "$H6" "$R6" "long-runner" --progress "$PROG" -x); ST=$?
expect_status "an unknown flag after a valid --progress pair exits 1" 1 "$ST"

section "Section 7: the machine line — printed on success, on nothing else"
# hooks/execution-recorder.sh reads this line and nothing else, so every path that shows the operator no evidence tier
# must print no line.

IFS='|' read -r H7 R7 S7 <<< "$(make_world w7)"
S7DIR=$(make_agent "$H7" "$S7" "77777777-7777-7777-7777-777777777777" \
  "amachine-7777777777777777" "machine" "working")
PROG7="$R7/.bionic/tmp/w7.progress"
mkdir -p "$R7/.bionic/tmp"; printf 'stage 1\n' > "$PROG7"
printf 'a report\n' > "$R7/report7.md"

MLINE_OF() { printf '%s\n' "$1" | grep '^stop-check-observation/' ; }

OUT7=$(run_check "$H7" "$R7" "machine"); ST=$?
expect_status "a successful observation exits 0" 0 "$ST"
M7=$(MLINE_OF "$OUT7")
expect_regex "a successful run prints ONE versioned machine line" \
  '^stop-check-observation/v1\|' "$M7"
expect_contains "the machine line names the RESOLVED target" \
  "target=amachine-7777777777777777" "$M7"
expect_contains "the machine line names the target AS TYPED" "typed=machine" "$M7"
expect_contains "the machine line names the working log it read" \
  "log=$S7DIR/agent-amachine-7777777777777777.jsonl" "$M7"
expect_regex "the machine line carries the activity level (mtime)" 'mtime=[0-9]+' "$M7"
expect_regex "the machine line carries the activity level (size)" 'size=[0-9]+' "$M7"
expect_contains "with no --progress the progress state is 'unnamed', not blank" \
  "progress_state=unnamed" "$M7"

OUT7_SIZE=$(printf '%s\n' "$OUT7" | grep -E '^  size:' | grep -oE '[0-9]+' | head -1)
expect_eq "the size printed for the reader is the size carried for the machine" \
  "$OUT7_SIZE" "$(printf '%s' "$M7" | tr '|' '\n' | grep '^size=' | cut -d= -f2)"

OUT7B=$(run_check "$H7" "$R7" "machine" report7.md nosuch.md --progress "$PROG7")
M7B=$(MLINE_OF "$OUT7B")
expect_contains "each deliverable's state is carried, present" "present:report7.md" "$M7B"
expect_contains "each deliverable's state is carried, absent" "absent:nosuch.md" "$M7B"
expect_contains "a named-and-present progress artifact is 'present'" "progress_state=present" "$M7B"
expect_regex "a present progress artifact carries its mtime" 'progress_mtime=[0-9]+' "$M7B"
OUT7C=$(run_check "$H7" "$R7" "machine" --progress "$R7/.bionic/tmp/never-written")
expect_contains "a named-but-missing progress artifact is 'absent', not 'unnamed'" \
  "progress_state=absent" "$(MLINE_OF "$OUT7C")"

check_no_line() {
  local label="$1"; shift
  local out st
  out=$(run_check "$H7" "$R7" "$@"); st=$?
  if [ "$st" -eq 0 ]; then
    no "$label — and the run itself failed" "expected a non-zero exit, got 0"
  elif [ -z "$(MLINE_OF "$out")" ]; then
    ok "$label"
  else
    no "$label" "printed: $(MLINE_OF "$out")"
  fi
}
check_no_line "no arguments at all prints no machine line" ""
check_no_line "a leading flag prints no machine line" --progress "$PROG7" machine
check_no_line "a mistyped flag prints no machine line" machine --progres "$PROG7"
check_no_line "the =-joined spelling prints no machine line" machine "--progress=$PROG7"
check_no_line "an unknown flag prints no machine line" machine --unknown
check_no_line "a second --progress prints no machine line" \
  machine --progress "$PROG7" --progress "$PROG7"
check_no_line "a --progress with no value prints no machine line" machine --progress
check_no_line "an UNRESOLVED target prints no machine line" no-such-agent

MK_AGENT_ROW=no make_agent "$H7" "$S7" "77777777-7777-7777-7777-777777777777" \
  "atwin-1111111111111111" "twin" "working" >/dev/null
MK_AGENT_ROW=no make_agent "$H7" "$S7" "77777777-7777-7777-7777-777777777777" \
  "atwin-2222222222222222" "twin" "working" >/dev/null
check_no_line "a target with no id on the register prints no machine line" twin

make_agent "$H7" "$S7" "77777777-7777-7777-7777-777777777777" \
  "apipe-3333333333333333" "apipe-3333333333333333" "working" >/dev/null
OUT7D=$(run_check "$H7" "$R7" "apipe-3333333333333333" 'rep|ort.md')
M7D=$(MLINE_OF "$OUT7D")
expect_absent_ci "a deliverable path carrying a pipe does not forge a field" \
  "rep|ort" "$M7D"

section "Section 8: roster classification, contract-from-roster, P2 claims (task 4/5, AC-6)"
# The roster rows are hand-built; this suite's job is the reader.

IFS='|' read -r H8 R8 S8 <<< "$(make_world w8)"
OWN8="88888888-0000-0000-0000-000000000001"
FOREIGN8="88888888-0000-0000-0000-000000000002"
DEAD8="88888888-0000-0000-0000-000000000003"
mkdir -p "$R8/.bionic/tmp"

make_agent "$H8" "$S8" "$OWN8" "aours-1111111111111111" "ours-target" "working away" >/dev/null
echo "the deliverable body" > "$R8/deliv-a.md"
echo "progress line" > "$R8/prog-a.progress"
{
  roster_header
  roster_row_fixture status=confirmed session="$OWN8" name=ours-target \
    agent_id=aours-1111111111111111 launched_at=2026-08-05T00:00:00Z \
    deliverable="$R8/deliv-a.md" duration='~10 minutes' progress="$R8/prog-a.progress" \
    tool_use_id=toolu_A
} > "$R8/.bionic/tmp/roster-${OWN8}.state"

OUT8A=$(run_check_as "$OWN8" "$H8" "$R8" "ours-target")
M8A=$(printf '%s\n' "$OUT8A" | grep '^stop-check-observation/')
expect_contains "OURS: machine line carries classification=ours" "classification=ours" "$M8A"
expect_contains "OURS: machine line carries deliverable_source=roster" "deliverable_source=roster" "$M8A"
expect_contains "OURS: machine line carries progress_source=roster" "progress_source=roster" "$M8A"

echo "another deliverable" > "$R8/deliv-b.md"
echo "another progress" > "$R8/prog-b.progress"
OUT8B=$(run_check_as "$OWN8" "$H8" "$R8" "ours-target" "$R8/deliv-b.md" --progress "$R8/prog-b.progress")
M8B=$(printf '%s\n' "$OUT8B" | grep '^stop-check-observation/')
expect_contains "OURS+override: machine line carries deliverable_source=args" "deliverable_source=args" "$M8B"
expect_contains "OURS+override: machine line carries progress_source=args" "progress_source=args" "$M8B"

make_agent "$H8" "$S8" "$FOREIGN8" "aforeign8-2222222222222222" "foreign-target" "hi" >/dev/null
OUT8C=$(run_check_as "$OWN8" "$H8" "$R8" "foreign-target"); ST=$?
expect_status "another session's agent does not resolve here: exits 1" 1 "$ST"
expect_contains "…and says what was actually looked at: this session's register" \
  "no agent id" "$OUT8C"
expect_absent_ci "…and prints no machine line, so the recorder has nothing to copy" \
  "stop-check-observation/" "$OUT8C"

make_agent "$H8" "$S8" "$DEAD8" "adead8-3333333333333333" "dead-target" "old run" >/dev/null
rm -f "$H8/.claude/projects/$S8/$DEAD8.jsonl"
OUT8D=$(run_check_as "$OWN8" "$H8" "$R8" "dead-target"); ST=$?
expect_status "a dead session's agent does not resolve either: exits 1" 1 "$ST"
expect_contains "…for the same stated reason" "no agent id" "$OUT8D"

OUT8E=$(run_check_nosid "$H8" "$R8" "ours-target"); ST=$?
expect_status "with no session key of its own the observation exits 1" 1 "$ST"
expect_contains "…naming the fact, which is that there is no register to read" \
  "no agent id" "$OUT8E"
expect_absent_ci "…and never a tool call (T22, AC-4.4)" "ListAgents" "$OUT8E"
expect_absent_ci "…and printing no machine line" "stop-check-observation/" "$OUT8E"

MARKER="$H8/claims-marker-w8"
ln -sf "$(command -v sleep)" "$MARKER"
"$MARKER" 30 &
CLAIM_PID=$!
wait_for 10 claims_see "$MARKER"
OUT8F=$(run_check_as "$OWN8" "$H8" "$R8" "ours-target" --claims "$MARKER")
expect_contains "P2: a live matching process reports live: yes" "live:     yes" "$OUT8F"
kill "$CLAIM_PID" 2>/dev/null
wait "$CLAIM_PID" 2>/dev/null

OUT8G=$(run_check_as "$OWN8" "$H8" "$R8" "ours-target" --claims "$MARKER")
expect_contains "P2: after the process exits, live: no" "live:     no" "$OUT8G"

# Not hermetic to this script, on purpose: the row is produced by the real start gate over a real brief, so a field the
# writer cannot emit cannot pass here.
make_agent "$H8" "$S8" "$OWN8" "aours-4444444444444444" "ours-claims" "working" >/dev/null
MARKER2="$H8/claims-marker-w8-roster"
ln -sf "$(command -v sleep)" "$MARKER2"
"$MARKER2" 30 &
CLAIM_PID2=$!
wait_for 10 claims_see "$MARKER2"

plan_fixture "$R8/.bionic/docs/plans/epic-99/wave-01.plan.md" wave > /dev/null
printf 'version=v1\nsession_id=%s\n' "$OWN8" > "$R8/.bionic/tmp/preflight-${OWN8}.state"
printf 'state=resting\nwhy=person\nat=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$R8/.bionic/tmp/watch-${OWN8}.state"
bound_marker "$R8" "$OWN8" "$R8/.bionic/docs/plans/epic-99/wave-01.plan.md"

echo "progress line" > "$R8/prog-g.progress"
BRIEF_G="Canonical-sdlc Step 4, task 4/12 of epic-99 wave-01; build · double · wave.
Expected artifact: $R8/deliv-a.md
Expected duration: ~30 minutes.
Progress artifact: $R8/prog-g.progress
Cadence: ~6m.
Subprocess claim: \`$MARKER2\` → $H8/claims-out.log
Suites: tests/widget.test.sh"
# The planted lineage is closed with an ack in the sweeper's ledger stamped after the row's `launched_at=`, because
# `roster_open_names` ignores MET markers; a dispatch cannot reuse a name whose row is still open.
mkdir -p "$R8/.bionic/tmp"
{
  printf '# bionic session sweeper ledger — schema sweeper-ledger/v1 — machine-local, safe to delete\n'
  printf 'sweeper-ledger/v1|event=ack|at=2026-08-05T01:00:00Z|epoch=1754355600|pid=999999|session=%s|name=ours-claims\n' \
    "$OWN8"
} > "$R8/.bionic/tmp/sweeper-${OWN8}.state"
jq -n --arg s "$OWN8" --arg c "$R8" --arg p "$BRIEF_G" \
  '{session_id:$s, transcript_path:"/irrelevant.jsonl", cwd:$c,
    hook_event_name:"PreToolUse", tool_name:"Agent",
    tool_input:{description:"the claimed-process case", subagent_type:"implementor",
                prompt:$p, name:"ours-claims", model:"opus", run_in_background:true},
    tool_use_id:"toolu_01W8G"}' \
  | ( cd "$R8" && HOME="$H8" CLAUDE_CONFIG_DIR="$H8/.claude" \
        CLAUDE_CODE_SESSION_ID="$OWN8" bash "$WRITER" >/dev/null 2>&1 )

W8G_ROW=$(grep -v '^#' "$R8/.bionic/tmp/roster-${OWN8}.state" 2>/dev/null | grep 'name=ours-claims' | tail -1)
expect_contains "the real start gate journalled the dispatch this case reads" \
  "name=ours-claims" "$W8G_ROW"
expect_contains "…and the row it wrote carries the claimed pattern the brief declared" \
  "claims=$MARKER2" "$W8G_ROW"
expect_contains "…and the progress path its own line declares" "progress=$R8/prog-g.progress|" "$W8G_ROW"
expect_contains "…and the cadence declared beside the progress path, to its full stop" "cadence=~6m|" "$W8G_ROW"

OUT8H=$(run_check_as "$OWN8" "$H8" "$R8" "ours-claims")
expect_contains "P2 roster-sourced: a live matching process reports live: yes" "live:     yes" "$OUT8H"
kill "$CLAIM_PID2" 2>/dev/null
wait "$CLAIM_PID2" 2>/dev/null

OUT8J=$(run_check "$H8" "$R8" "ours-target" --claims); ST=$?
expect_status "--claims with no pattern exits 1" 1 "$ST"

OUT8K=$(run_check "$H8" "$R8" "ours-target" --claims "$MARKER" --claims "$MARKER"); ST=$?
expect_status "a second --claims exits 1" 1 "$ST"

section "Section 9: what is OURS is what the harness names (S6, AC-9/AC-10)"
# Three live-operation defects, each driven on the harness's own ListAgents answer, never on the metadata's filing:
# D1 false OURS, D2 false FOREIGN, D3 false LIVE.

IFS='|' read -r H9 R9 S9 <<< "$(make_world w9)"
OWN9="99999999-0000-0000-0000-000000000001"
OTHER9="99999999-0000-0000-0000-000000000002"
mkdir -p "$R9/.bionic/tmp"
echo "our progress" > "$R9/prog-9.progress"

{
  roster_header
  roster_row_fixture status=intended session="$OWN9" name=walker agent_id= \
    launched_at=2026-08-05T00:00:00Z subagent_type=researcher model= \
    progress="$R9/prog-9.progress" absent=deliverable tool_use_id=toolu_W
} > "$R9/.bionic/tmp/roster-${OWN9}.state"
MK_AGENT_ROW=no make_agent "$H9" "$S9" "$OTHER9" "acorpse-1111111111111111" "walker" "three days ago" >/dev/null
make_agent "$H9" "$S9" "$OWN9" "asibling-2222222222222222" "sibling" "stopped a while back" >/dev/null

OUT9A=$(run_check_as "$OWN9" "$H9" "$R9" "walker"); ST=$?
expect_status "D1: a corpse answering to a rostered name does not resolve" 1 "$ST"
expect_absent_ci "D1: …and no machine line carries it into the durable record" \
  "stop-check-observation/" "$OUT9A"
expect_absent_ci "D1: the display never hands it THIS session's contracted progress path" \
  "prog-9.progress" "$OUT9A"

OUT9B=$(run_check_as "$OWN9" "$H9" "$R9" "sibling")
M9B=$(printf '%s\n' "$OUT9B" | grep '^stop-check-observation/')
expect_contains "D2: this session's own live agent resolves OURS" "|classification=ours|" "$M9B"

make_agent "$H9" "$S9" "$OWN9" "aconfirmed-3333333333333333" "elsewhere" "hi" >/dev/null
roster_row_fixture status=confirmed session="$OWN9" name=elsewhere \
  agent_id=aconfirmed-3333333333333333 launched_at=2026-08-05T00:00:00Z \
  progress="$R9/prog-9.progress" tool_use_id=toolu_C \
  >> "$R9/.bionic/tmp/roster-${OWN9}.state"
OUT9C=$(run_check_as "$OWN9" "$H9" "$R9" "elsewhere")
M9C=$(printf '%s\n' "$OUT9C" | grep '^stop-check-observation/')
expect_contains "a live target with a CONFIRMED row resolves OURS" "Classification: OURS" "$OUT9C"
expect_contains "…and its contract is sourced from that row" "progress_source=roster" "$M9C"

MK_AGENT_ROW=no make_agent "$H9" "$S9" "$OTHER9" "astranger-5555555555555555" "stranger" "hi" >/dev/null
if [ -f "$H9/.claude/projects/$S9/$OTHER9/subagents/agent-astranger-5555555555555555.jsonl" ] \
   && [ -f "$H9/.claude/projects/$S9/$OTHER9.jsonl" ]; then
  ok "D3: the fixture really does leave every on-disk record in place"
else
  no "D3: the fixture really does leave every on-disk record in place"
fi
OUT9D=$(run_check_as "$OWN9" "$H9" "$R9" "stranger"); ST=$?
expect_status "D3: records on disk are not evidence that an agent is running" 1 "$ST"
expect_absent_ci "D3: the retired token 'foreign-live' is gone" "foreign-live" "$OUT9D"
expect_absent_ci "D3: …and so is the verdict that replaced it" "FOREIGN" "$OUT9D"

finish
