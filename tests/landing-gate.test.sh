#!/bin/bash
# Tests for hooks/landing-gate.sh — THE LANDING SWEEP. The gate runs on `Stop`, never SubagentStop (a subagent-context event
# is dispatched under the SUBAGENT's id, which a skill-frontmatter registration keyed by SESSION id never sees). Every roster
# row whose `agent_id` is absent from the payload's `background_tasks[]` has landed and is verdicted exactly once, ever.
# Hermetic: crafted payloads, throwaway `git init` repos. The sweeper is REAL wherever there is one (a stubbed verdict would
# leave the production seam unverified); it is the gate's own SIBLING, so Section 6 gets an absent or erroring one by running
# a COPY of the gate beside a different sibling.
# Usage: bash tests/landing-gate.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/own-pid.sh"
. "$(dirname "$0")/lib/swept-marker.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/duty-read.sh"
. "$(dirname "$0")/lib/run-log.sh"

HOOKS_DIR="${BIONIC_HOOKS_DIR}"

# $GATE is what a fixture DRIVES (hooks/stop.sh, registered on Stop and SubagentStop; the sweep is `stop_landing_gate` in
# lib/stop.sh); $GATE_SRC is what a mutation or a text assertion READS.
GATE="$HOOKS_DIR/stop.sh"
GATE_SRC="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/stop.sh"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/landing-gate-test.XXXXXX")" && pwd)"
BG_PIDS=""
cleanup() {
  own_end $BG_PIDS
  chmod -R u+rwX "$SANDBOX" 2>/dev/null
  rm -rf "$SANDBOX"
}
trap cleanup EXIT

# ── The shipped layout around every mutant: hooks/ beside scripts/lib/, or a mutant run from `$SANDBOX/<name>/` loads the
# INSTALLED plugin, fails OPEN and marks nothing, which makes Section 4i's "nothing marked" arm vacuous, not red. The ANCHOR
# derives the gate's own `BIONIC_LIB_WANT` and refuses to proceed unless every basename arrived.
MUTANT_LIB="$SANDBOX/scripts/lib"
mkdir -p "$MUTANT_LIB"

# plant_tree <name> -> an isolated shipped layout at $SANDBOX/<name>: hooks/stop.sh unmutated, scripts/lib/*.sh its OWN copy
# of the library (a mutation IS a library edit). The sweeper is not planted: Section 6 drives its three ways of being missing.
plant_tree() {  # <name> -> the tree root
  local d="$SANDBOX/$1"
  mkdir -p "$d/hooks" "$d/scripts/lib"
  cp "$MUTANT_LIB"/*.sh "$d/scripts/lib/" 2>/dev/null
  cp "$GATE" "$d/hooks/stop.sh"
  printf '%s' "$d"
}
for _lg_libdir in "$HOOKS_DIR/../scripts/lib" "$HOOKS_DIR/../payload/scripts/lib"; do
  if [ -d "$_lg_libdir" ]; then cp "$_lg_libdir"/*.sh "$MUTANT_LIB/" 2>/dev/null; break; fi
done
_lg_want=$(sed -n 's/^BIONIC_LIB_WANT="\(.*\)"$/\1/p' "$GATE" | head -1)
_lg_absent=""
for _lg_b in $_lg_want; do
  [ -r "$MUTANT_LIB/$_lg_b" ] || _lg_absent="$_lg_absent $_lg_b"
done
expect_eq "every library the gate declares travels with its mutant copies" "" \
  "$(printf '%s' "${_lg_absent# }")"

# Fixture fidelity: the Stop envelope, the `background_tasks[]` row shape, the transcript-form agent ids and the roster-state/v1
# rows are verbatim from a live capture and hooks/dispatch-preflight.sh's writer; session ids, plan text and paths are synthesized.
# expect_gt/expect_lt are local, built on the framework's ok/no.

SID="3b51bef0-d7bd-447a-bc65-8916c4b25353"
SID_B="7c2d1a04-55e8-4f31-9a70-1b8c3d0e6f22"

AID_A="a8e3d9b517abc6bf7"
AID_B="ab9751b8c5191a4e5"

bg_tasks() {  # <agent-id>...
  local first=1 id
  printf '['
  for id in "$@"; do
    [ -n "$id" ] || continue
    [ "$first" -eq 1 ] || printf ','
    first=0
    printf '{"id":"%s","type":"subagent","status":"running","description":"a live dispatch","agent_type":"general-purpose"}' "$id"
  done
  printf ']'
}

stop_payload() {  # <cwd> <session_id> <stop_hook_active> [live-agent-id...]
  local cwd="$1" sid="$2" active="$3"; shift 3
  cat <<JSON
{
  "session_id": "$sid",
  "transcript_path": "/tmp/transcripts/$sid.jsonl",
  "cwd": "$cwd",
  "prompt_id": "e30e6fb0-3868-467c-b092-ca03e55b4cd5",
  "permission_mode": "bypassPermissions",
  "effort": { "level": "high" },
  "hook_event_name": "Stop",
  "stop_hook_active": $active,
  "last_assistant_message": "The background probe agent completed and returned PONG.",
  "background_tasks": $(bg_tasks "$@"),
  "session_crons": []
}
JSON
}

# THE LANDING EVENT FOR A TEAMMATE: the verbatim SubagentStop key set; it reaches the gate through hooks/stop.sh's SubagentStop entry.
substop_payload() {  # <cwd> <session_id> <agent_id> <agent_type> <stop_hook_active> [live-bg-json]
  local cwd="$1" sid="$2" aid="$3" atype="$4" active="$5" bg="${6:-[]}"
  cat <<JSON
{
  "session_id": "$sid",
  "transcript_path": "/tmp/transcripts/$sid.jsonl",
  "agent_transcript_path": "/tmp/transcripts/$sid/subagents/agent-$aid.jsonl",
  "cwd": "$cwd",
  "prompt_id": "e30e6fb0-3868-467c-b092-ca03e55b4cd5",
  "permission_mode": "bypassPermissions",
  "effort": { "level": "high" },
  "agent_id": "$aid",
  "agent_type": "$atype",
  "hook_event_name": "SubagentStop",
  "stop_hook_active": $active,
  "last_assistant_message": "Both steps completed.",
  "background_tasks": $bg,
  "session_crons": []
}
JSON
}

iso_ago() {  # <seconds ago> -> UTC ISO-8601, the launched_at shape
  date -u -v-"$1"S +%Y-%m-%dT%H:%M:%SZ 2>/dev/null \
    || date -u -d "-$1 seconds" +%Y-%m-%dT%H:%M:%SZ
}

mkrow() {  # <key=value>...
  local status=confirmed session="$SID" name=agent agent_id="$AID_A" launched_at=""
  local subagent_type=implementor model=opus deliverable="" duration="" progress=""
  local claims="" cadence="" waiver="" tool_use_id=toolu_x source=declared teammate_id="" kv
  local files="" has_files=0
  for kv in "$@"; do
    case "$kv" in
      source=*)      source="${kv#*=}" ;;
      teammate_id=*) teammate_id="${kv#*=}" ;;
      status=*)      status="${kv#*=}" ;;
      session=*)     session="${kv#*=}" ;;
      name=*)        name="${kv#*=}" ;;
      agent_id=*)    agent_id="${kv#*=}" ;;
      launched_at=*) launched_at="${kv#*=}" ;;
      deliverable=*) deliverable="${kv#*=}" ;;
      duration=*)    duration="${kv#*=}" ;;
      progress=*)    progress="${kv#*=}" ;;
      claims=*)      claims="${kv#*=}" ;;
      cadence=*)     cadence="${kv#*=}" ;;
      waiver=*)      waiver="${kv#*=}" ;;
      tool_use_id=*) tool_use_id="${kv#*=}" ;;
      # present-if-passed, like the real writer's instrument fields.
      files=*)       files="${kv#*=}"; has_files=1 ;;
      *) printf 'mkrow: unknown key %s\n' "$kv" >&2; return 1 ;;
    esac
  done
  [ -n "$launched_at" ] || launched_at="$(iso_ago 60)"
  local _mkrow_args
  _mkrow_args=( status="$status" session="$session" name="$name" agent_id="$agent_id"
                launched_at="$launched_at" subagent_type="$subagent_type" model="$model"
                deliverable="$deliverable" source="$source" duration="$duration"
                progress="$progress" claims="$claims" cadence="$cadence" waiver="$waiver"
                tool_use_id="$tool_use_id" )
  if [ "$has_files" -eq 1 ]; then _mkrow_args+=( files="$files" ); fi
  if [ -n "$teammate_id" ]; then _mkrow_args+=( teammate_id="$teammate_id" ); fi
  roster_row_fixture "${_mkrow_args[@]}"
}

roster_of() { printf '%s/.bionic/tmp/roster-%s.state' "$1" "${2:-$SID}"; }

new_roster() {  # <repo> [sid]
  roster_header > "$(roster_of "$1" "${2:-$SID}")"
  # The roster and the engagement marker travel together: the gate asks `engaged_session` before it looks for a roster. Bound
  # to the wave's plan when it is an open run, since an unbound marker's fallback is announced and never acted on.
  local _lg_plan="$1/.bionic/docs/plans/epic-16-landing-contract/wave-01-landing-contract.plan.md"
  if ! { [ -f "$_lg_plan" ] && bind_plan "$1" "${2:-$SID}" "$_lg_plan" 2>/dev/null; }; then
    : > "$1/.bionic/tmp/engaged-${2:-$SID}.state"
  fi
}

add_row() {  # <repo> <key=value>...
  local repo="$1"; shift
  mkrow "$@" >> "$(roster_of "$repo" "$SID")"
}

swept_lines() {  # <repo> -> the marker lines, one per verdicted row
  /usr/bin/grep "^${SWEPT_SCHEMA}|" "$(roster_of "$1")" 2>/dev/null
}

plan_active() {  # <repo>
  local d="$1/.bionic/docs" w=wave-01-landing-contract
  mkdir -p "$d/plans/epic-16-landing-contract" "$d/record/$w"
  printf -- '---\ngoverning-skill: superpowers:writing-plans\nsdlc-step: 4\ncanonical_sdlc_version: 15\nintegration-branch: main\n---\n\n# Wave 01 — landing contract\n' \
    > "$d/plans/epic-16-landing-contract/$w.plan.md"
  printf 'run/v1|ev=step|n=4|at=2026-10-04T00:00:00Z\n' > "$(run_log "$d/plans/epic-16-landing-contract/$w.plan.md")"
}

make_repo() {  # <label> -> repo path
  local r="$SANDBOX/$1"
  mkdir -p "$r/.bionic/tmp"
  ( cd "$r" && git init -q . 2>/dev/null )
  printf '%s' "$r"
}

# The standard fixture: an active wave, a roster, and nothing delivered.
make_wave_repo() {  # <label> -> repo path
  local r
  r="$(make_repo "$1")"
  plan_active "$r"
  new_roster "$r"
  printf '%s' "$r"
}

deliver() {  # <repo> <relative path> — a real artifact, written now (after launched_at)
  local p="$1/$2"
  mkdir -p "$(dirname "$p")"
  printf 'the report\n' > "$p"
}

export GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_SYSTEM=/dev/null
export GIT_CONFIG_NOSYSTEM=1
export GIT_TERMINAL_PROMPT=0

# Sets OUT_STDOUT / OUT_STDERR / RC; bounded, since a hung gate would wedge `bash tests/run.sh`. The environment agrees with
# the payload (the hook takes its session id from lib/session.sh, env primary); a payload with no key exports an empty one.
GATE_VERBOSE=1
run_gate() {  # <gate path> <payload json>
  local gate="$1" json="$2"
  local _sid; _sid=$(printf '%s' "$json" | jq -r '.session_id // ""' 2>/dev/null) || _sid=""
  printf '%s' "$json" > "$SANDBOX/payload.json"
  # The gate BLOCKS ONCE, so the one drive carries BIONIC_WALL_VERBOSE=1 by default to read `detail`; AC-E1.3 sets GATE_VERBOSE=0.
  ( exec env CLAUDE_CODE_SESSION_ID="$_sid" \
      ${GATE_VERBOSE:+BIONIC_WALL_VERBOSE=$GATE_VERBOSE} bash "$gate" < "$SANDBOX/payload.json" ) \
    > "$SANDBOX/gate.out" 2> "$SANDBOX/gate.err" &
  local pid=$!
  BG_PIDS="$BG_PIDS $(own_pid $pid)"
  local waited=0
  while kill -0 "$pid" 2>/dev/null && [ "$waited" -lt 200 ]; do
    sleep 0.1; waited=$((waited + 1))
  done
  if kill -0 "$pid" 2>/dev/null; then
    kill -9 "$pid" 2>/dev/null
    RC=124 # clock-wait: the bound is the watchdog on a gate that must return, not a wait for an event
  else
    wait "$pid"; RC=$?
  fi
  OUT_STDOUT="$(cat "$SANDBOX/gate.out")"
  # hooks/stop.sh runs four verdicts in one process: the siblings' advisories are removed so "…silently" means the SWEEP said nothing.
  OUT_STDERR="$(/usr/bin/grep -v -e '^context-spend: ' -e '^patrol-duties-gate: ' \
                                 -e '^patrol-revive: ' "$SANDBOX/gate.err" || true)"
}

# The Stop sweep's refusal is a duty (exit 0); `lg_verdict` tells a pass from a quiet refusal: pass, duty, exit2.
lg_verdict() {
  case "$RC|$(duty_ctx "$OUT_STDOUT")" in
    2\|*) printf 'exit2' ;; "0|$DUTY_LINE") printf 'duty' ;; 0\|) [ -n "$OUT_STDOUT" ] && printf 'rc=0 %s' "$OUT_STDOUT" || printf 'pass' ;; *) printf 'rc=%s' "$RC" ;;
  esac
}

section "Section 1: a LANDED row with an unmet contract refuses the turn's end"

R1="$(make_wave_repo r1)"
add_row "$R1" name=w1-s5 agent_id="$AID_A" deliverable=.bionic/docs/record/never.md \
  launched_at="$(iso_ago 600)"

run_gate "$GATE" "$(stop_payload "$R1" "$SID" false)"
expect_eq "1a: a landed UNMET contract refuses the stop, the orchestrator's duty" "duty" "$(lg_verdict)"
expect_contains "1a: the whole refusal is kept for the duty verb, the row and what it lacks" \
  "LANDING CONTRACT UNMET — w1-s5: missing=" "$(cat "$(duty_path "$R1" "$SID")")"

run_gate "$GATE" "$(stop_payload "$R1" "$SID" false)"
expect_eq "1b: the SAME row is not verdicted twice — the second Stop passes" "pass" "$(lg_verdict)"
expect_empty "1b: …and on stderr" "$OUT_STDERR"
expect_contains "1b: …naming the agent id it closed" "agent_id=$AID_A" "$(swept_lines "$R1")"
expect_contains "1b: …and the state it recorded" "state=UNMET" "$(swept_lines "$R1")"

R1B="$(make_wave_repo r1b)"
add_row "$R1B" name=w1-s5 agent_id="$AID_A" deliverable=.bionic/docs/record/never.md \
  launched_at="$(iso_ago 600)"
run_gate "$GATE" "$(stop_payload "$R1B" "$SID" true)"
expect_eq "1c: stop_hook_active true passes the same unmet contract" "pass" "$(lg_verdict)"
expect_empty "1c: …silently" "$OUT_STDERR"

section "Section 2: a landed row that DID deliver is closed, silently"

R2="$(make_wave_repo r2)"
add_row "$R2" name=met-row agent_id="$AID_A" deliverable=.bionic/docs/record/landed.md \
  launched_at="$(iso_ago 600)"
deliver "$R2" .bionic/docs/record/landed.md

run_gate "$GATE" "$(stop_payload "$R2" "$SID" false)"
expect_eq "2a: a landed MET contract passes" "pass" "$(lg_verdict)"
expect_empty "2a: …silently — a met contract is not news" "$OUT_STDERR"
expect_contains "2a: …recording the state the verb computed" "state=MET" "$(swept_lines "$R2")"

section "TURN-END: every agent stop the gate lets end writes one turn-end line"

te_lines() { /usr/bin/grep '^turn-end/v1|' "$(roster_of "$1")" 2>/dev/null; }  # <repo>
te_shape() { te_lines "$1" | sed 's/^\(turn-end\/v1|at=\)[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z|/\1ISO|/'; }
te_row() {  # <repo> <name> [key=value...]
  local r="$1" n="$2"; shift 2
  add_row "$r" name="$n" agent_id="$AID_A" teammate_id="$n@session-3b51bef0" launched_at="$(iso_ago 600)" "$@"
}
te_stop() { run_gate "$GATE" "$(substop_payload "$1" "$SID" "$AID_A" "$2" "${3:-false}")"; }  # <repo> <name> [active]

RTE="$(make_wave_repo rte)"
te_row "$RTE" te-met deliverable=.bionic/docs/record/te-met.md
deliver "$RTE" .bionic/docs/record/te-met.md
te_stop "$RTE" te-met
expect_eq "TE-1: a MET teammate's stop passes and writes one line, every field" \
  "pass|turn-end/v1|at=ISO|session=$SID|name=te-met|agent_id=$AID_A|state=MET" "$(lg_verdict)|$(te_shape "$RTE")"
te_stop "$RTE" te-met
expect_eq "TE-2: its second stop writes a second line, and no second marker" "2|MET|1" \
  "$(te_lines "$RTE" | /usr/bin/grep -c .)|$(te_lines "$RTE" | tail -1 | sed 's/.*|state=//')|$(swept_lines "$RTE" | /usr/bin/grep -c .)"

RTE3="$(make_wave_repo rte3)"
te_row "$RTE3" te-unmet deliverable=.bionic/docs/record/never.md
te_stop "$RTE3" te-unmet
expect_eq "TE-3: a stop the gate refuses writes no line" "exit2|0" "$(lg_verdict)|$(te_lines "$RTE3" | /usr/bin/grep -c .)"
te_stop "$RTE3" te-unmet true
expect_eq "TE-3: …and the stop it lets end next writes state=UNMET" "pass|1|state=UNMET" \
  "$(lg_verdict)|$(te_lines "$RTE3" | /usr/bin/grep -c .)|$(te_lines "$RTE3" | sed 's/.*|//')"

RTE4="$(make_wave_repo rte4)"
printf 'working\n' > "$RTE4/te-notes.progress.md"
te_row "$RTE4" te-notes deliverable=.bionic/docs/record/never.md progress=te-notes.progress.md cadence="5 minutes"
te_stop "$RTE4" te-notes
expect_eq "TE-4: fresh notes are no life at the agent's own stop: UNMET, refused" "exit2|state=UNMET" \
  "$(lg_verdict)|$(swept_lines "$RTE4" | sed 's/.*|//')"
te_stop "$RTE4" te-notes true
expect_eq "TE-4: …and its turn-end line says UNMET" "state=UNMET" "$(te_lines "$RTE4" | sed 's/.*|//')"

RTE5="$(make_wave_repo rte5)"
te_row "$RTE5" te-none
te_stop "$RTE5" te-none
expect_eq "TE-5: a row that declares nothing writes state=NONE" \
  "pass|turn-end/v1|at=ISO|session=$SID|name=te-none|agent_id=$AID_A|state=NONE" "$(lg_verdict)|$(te_shape "$RTE5")"

# A background agent, whose row names no teammate: its own stop records its end and judges nothing; the orchestrator's stop judges.
# fails-when: its stop writes no line, a marker or a refusal; an end after a resume is left unjudged, or refuses the
# orchestrator a second time; an end nobody judged stills fresh notes.
bg_seen() { printf '%s|%s|%s' "$(lg_verdict)" "$(te_lines "$1" | sed 's/.*|//' | xargs)" "$(swept_lines "$1" | sed 's/.*|//' | xargs)"; }  # -> the stop's answer, the ends' states, the marks'
bg_back() { tail -n 1 <<< "$(/usr/bin/grep '^roster-state/' "$(roster_of "$1")")" | sed 's/|status=[^|]*/|status=duplicate-start/' >> "$(roster_of "$1")"; }
bg_sweep() { run_gate "$GATE" "$(stop_payload "$1" "$SID" false)"; }
RBG="$(make_wave_repo rbg)"; add_row "$RBG" name=bg agent_id="$AID_A" launched_at="$(iso_ago 600)" deliverable=.bionic/docs/record/bg.md
te_stop "$RBG" general-purpose; BG_L="$(bg_seen "$RBG")"; bg_sweep "$RBG"
expect_eq "TE-6: a background agent's stop passes and writes its end, judged by nobody; the orchestrator's stop judges it and refuses (its stop / the orchestrator's)" \
  "pass|state=UNJUDGED| / duty|state=UNJUDGED|state=UNMET" "$BG_L / $(bg_seen "$RBG")"
bg_back "$RBG"; bg_sweep "$RBG"; BG_L="$(bg_seen "$RBG")"; te_stop "$RBG" general-purpose; bg_sweep "$RBG"; BG_L="$BG_L / $(bg_seen "$RBG")"; bg_sweep "$RBG"
expect_eq "TE-7: sent back, it is judged at no stop until it ends again; that end is written and judged once, and refuses nothing more" \
  "pass|state=UNJUDGED|state=UNMET / pass|state=UNJUDGED state=UNJUDGED|state=UNMET state=UNMET / pass|state=UNJUDGED state=UNJUDGED|state=UNMET state=UNMET" "$BG_L / $(bg_seen "$RBG")"
RBN="$(make_wave_repo rbn)"; add_row "$RBN" name=bn agent_id="$AID_A" launched_at="$(iso_ago 600)"; te_stop "$RBN" general-purpose
expect_eq "TE-8: one that declares nothing writes its end too, as a teammate does" "pass|state=NONE|" "$(bg_seen "$RBN")"
RBF="$(make_wave_repo rbf)"; echo note > "$RBF/bf.md"
add_row "$RBF" name=bf agent_id="$AID_A" launched_at="$(iso_ago 600)" deliverable=.bionic/docs/record/bf.md progress=bf.md cadence="5 minutes"
te_stop "$RBF" general-purpose; bg_sweep "$RBF"
expect_eq "TE-9: one that rests with fresh notes is no contract unmet: the orchestrator's stop passes and marks it live" "pass|state=UNJUDGED|state=STILL-LIVE" "$(bg_seen "$RBF")"

# fails-when: a met, ended row stays open, or closes before its tree lands or its turn ends.
RCL="$(make_wave_repo rcl)"; CLR="$(roster_of "$RCL")"; CLD=.bionic/docs/record/c.md
cl_open() { roster_open_names "$CLR" "$RCL/.bionic/tmp/sweeper-$SID.state" | xargs; }
for n in researcher implementor test-runner; do
  roster_row_fixture session="$SID" name="$n" agent_id="a-$n" teammate_id=t launched_at="$(iso_ago 600)" subagent_type="bionic:$n" deliverable="$CLD" >> "$CLR"
done
deliver "$RCL" "$CLD"; te_stop "$RCL" researcher; te_stop "$RCL" implementor
expect_eq "CL-1: two end, met: a tree not landed, an agent at work stay open" "implementor test-runner" "$(cl_open)"
sed -n '/=implementor/s/confirmed/duplicate-start/p' "$CLR" >> "$CLR"
roster_mark_landed "$CLR" implementor "$(printf 'c%.0s' {1..40})" "$(iso_ago 0)"
run_gate "$GATE" "$(stop_payload "$RCL" "$SID" false)"; CL_W="$(cl_open)"
te_stop "$RCL" implementor; te_stop "$RCL" implementor
expect_eq "CL-2: back at work as it lands: open till it ends; a second opens nothing" "implementor test-runner|test-runner" "$CL_W|$(cl_open)"
# fails-when: a row closes with a question unread, or a reading not registered, the record rewritten to it alone; or an edit
# below a registered reading, a second question's record or an older scope's proof holds it open.
cl_read() {  # <record> <question> <range> [<head registered>] [<scope>]
  printf 'reviewed: %s\nquestion: %s\nresult: pass\nfindings: 0\n' "$3" "$2" > "$RCL/.bionic/docs/record/$1"
  printf 'run/v1|ev=proof|kind=review|head=%s|evidence=record/%s|question=%s|result=pass|scope=%s|at=%s\n' "${4:-${3#*..}}" "$1" "$2" "${5:-whole}" "$(iso_ago 60)" \
    >> "$(run_log "$RCL/.bionic/docs/plans/epic-16-landing-contract/wave-01-landing-contract.plan.md")"
  te_stop "$RCL" critic; cl_open
}
roster_row_fixture session="$SID" name=critic agent_id=a-c teammate_id=t launched_at="$(iso_ago 600)" subagent_type=bionic:critic \
  questions=adversarial,structure deliverable=.bionic/docs/record/a.md >> "$CLR"
expect_eq "CL-3: a critic of two questions: open at one registered, at a later one not; closed once both are" \
  "test-runner critic|test-runner critic|test-runner" \
  "$(cl_read a.md adversarial a1..b2)|$(cl_read a.md adversarial b2..c3 b2 piece >/dev/null; cl_read s.md structure a1..c3)|$(cl_read a.md adversarial b2..c3)"

section "Section 3: STILL-LIVE by the payload — a running agent is skipped, not judged"

R3="$(make_wave_repo r3)"
add_row "$R3" name=live-row agent_id="$AID_A" deliverable=.bionic/docs/record/never.md \
  launched_at="$(iso_ago 600)"

run_gate "$GATE" "$(stop_payload "$R3" "$SID" false "$AID_A")"
expect_eq "3a: a row still in background_tasks passes" "pass" "$(lg_verdict)"
expect_empty "3a: …silently" "$OUT_STDERR"

run_gate "$GATE" "$(stop_payload "$R3" "$SID" false)"
expect_eq "3b: once it drops out of background_tasks it is judged, and refuses" "duty" "$(lg_verdict)"

R3C="$(make_wave_repo r3c)"
add_row "$R3C" name=landed-one agent_id="$AID_A" deliverable=.bionic/docs/record/never.md \
  launched_at="$(iso_ago 600)" tool_use_id=toolu_ONE
add_row "$R3C" name=flying-one agent_id="$AID_B" deliverable=.bionic/docs/record/never2.md \
  launched_at="$(iso_ago 600)" tool_use_id=toolu_TWO
run_gate "$GATE" "$(stop_payload "$R3C" "$SID" false "$AID_B")"
expect_eq "3c: one landed and one live — the landed one refuses" "duty" "$(lg_verdict)"

section "Section 4: relevance and ambiguity — every way out is silent"

R4="$(make_wave_repo r4)"
add_row "$R4" name=w1-s5 agent_id="$AID_A" deliverable=.bionic/docs/record/never.md \
  launched_at="$(iso_ago 600)"

# A SubagentStop whose id belongs to a SUBAGENT row is not this arm's business: async dispatches are the Stop-sweep's,
# teammates the SubagentStop arm's, and verdicting here would STEAL the refusal that reaches the orchestrator.
run_gate "$GATE" "$(substop_payload "$R4" "$SID" "$AID_A" general-purpose false)"
expect_eq "4a: a SubagentStop over a SUBAGENT row belongs to the sweep — pass" "pass" "$(lg_verdict)"
expect_empty "4a: …silently" "$OUT_STDERR"

run_gate "$GATE" "$(stop_payload "" "$SID" false)"
expect_eq "4b: no cwd — the repo is unresolvable, pass" "pass" "$(lg_verdict)"

run_gate "$GATE" "$(stop_payload "$SANDBOX/not-a-repo" "$SID" false)"
expect_eq "4c: a cwd outside any repo passes" "pass" "$(lg_verdict)"

run_gate "$GATE" "$(stop_payload "$R4" "" false)"
expect_eq "4d: no session key — no roster to scope to, pass" "pass" "$(lg_verdict)"

run_gate "$GATE" "$(stop_payload "$R4" "$SID_B" false)"
expect_eq "4e: another session's Stop reads that session's (absent) roster, pass" "pass" "$(lg_verdict)"

run_gate "$GATE" "not json at all"

R4B="$(make_repo r4b)"
plan_active "$R4B"
run_gate "$GATE" "$(stop_payload "$R4B" "$SID" false)"
expect_eq "4g: no roster file at all passes" "pass" "$(lg_verdict)"

# The unjoinable row: `agent_id=` is empty until execution-recorder.sh completes the launch row, so it cannot be placed
# on either side of the landed/live line and is not judged.
R4C="$(make_wave_repo r4c)"
add_row "$R4C" name=never-spawned agent_id= status=intended \
  deliverable=.bionic/docs/record/never.md launched_at="$(iso_ago 600)"
run_gate "$GATE" "$(stop_payload "$R4C" "$SID" false)"

# The monotone sequence itself: `intended` (agent_id empty) then `identified` (filled) for the SAME contract, as two roster
# rows, subagent-shaped; 4h drove an all-empty row and 8c two filled duplicates, neither the transition.
R4I="$(make_wave_repo r4i)"
add_row "$R4I" name=w4-t2mono status=intended agent_id= \
  deliverable=.bionic/docs/record/never-mono.md tool_use_id=toolu_MONO \
  launched_at="$(iso_ago 600)"
add_row "$R4I" name=w4-t2mono status=identified agent_id="$AID_A" \
  deliverable=.bionic/docs/record/never-mono.md tool_use_id=toolu_MONO \
  launched_at="$(iso_ago 600)"
run_gate "$GATE" "$(stop_payload "$R4I" "$SID" false)"
expect_eq "4i: intended-then-identified — the LATER row's agent_id places it, and it refuses on its own contract" "duty" "$(lg_verdict)"
expect_contains "4i: …and the marker keys on the row that actually carries an id" \
  "agent_id=$AID_A" "$(swept_lines "$R4I")"

# The discriminating half: a copy of the gate with the monotone guard INVERTED (`aid == ""`) drops a genuinely UNMET
# contract silently. The mutant sits beside a real sweeper.
MONODIR="$(plant_tree hooks-mono-mutant)"
cp "$HOOKS_DIR/session-sweeper.sh" "$MONODIR/hooks/session-sweeper.sh"
# The awk rewrites ONE line of the shipped gate, declared through `anchor`; its pattern is a whole-line ERE.
anchor insert payload/scripts/lib/stop.sh '    if (aid != "") agent[name] = aid'
awk '{
       if ($0 == "    if (aid != \"\") agent[name] = aid") {
         print "    if (aid == \"\") agent[name] = aid"
         next
       }
       print
     }' "$GATE_SRC" > "$MONODIR/scripts/lib/stop.sh"

R4I_MUT="$(make_wave_repo r4i-mut)"
add_row "$R4I_MUT" name=w4-t2mono status=intended agent_id= \
  deliverable=.bionic/docs/record/never-mono.md tool_use_id=toolu_MONO \
  launched_at="$(iso_ago 600)"
add_row "$R4I_MUT" name=w4-t2mono status=identified agent_id="$AID_A" \
  deliverable=.bionic/docs/record/never-mono.md tool_use_id=toolu_MONO \
  launched_at="$(iso_ago 600)"
run_gate "$MONODIR/hooks/stop.sh" "$(stop_payload "$R4I_MUT" "$SID" false)"
expect_eq "4i-mut: with the guard inverted, the SAME genuinely-UNMET contract passes silently" "pass" "$(lg_verdict)"

section "Section 6: fail-open — every way the verdict can fail to answer"

R6="$(make_wave_repo r6)"
add_row "$R6" name=w1-s5 agent_id="$AID_A" deliverable=.bionic/docs/record/never.md \
  launched_at="$(iso_ago 600)"

NOSWEEP="$(plant_tree hooks-nosweeper)"
run_gate "$NOSWEEP/hooks/stop.sh" "$(stop_payload "$R6" "$SID" false)"
expect_eq "6a: the sweeper script is absent — pass, do not block on a verdict we cannot take" "pass" "$(lg_verdict)"

BADSWEEP="$(plant_tree hooks-badsweeper)"
printf '#!/bin/bash\nexit 7\n' > "$BADSWEEP/hooks/session-sweeper.sh"
chmod +x "$BADSWEEP/hooks/session-sweeper.sh"
run_gate "$BADSWEEP/hooks/stop.sh" "$(stop_payload "$R6" "$SID" false)"
expect_eq "6b: the sweeper errors — pass" "pass" "$(lg_verdict)"

QUIETSWEEP="$(plant_tree hooks-quietsweeper)"
printf '#!/bin/bash\nexit 1\n' > "$QUIETSWEEP/hooks/session-sweeper.sh"
chmod +x "$QUIETSWEEP/hooks/session-sweeper.sh"
run_gate "$QUIETSWEEP/hooks/stop.sh" "$(stop_payload "$R6" "$SID" false)"

# A symlinked roster makes the verdict verb REFUSE (exit 2): the gate's fail-open path; it must never turn a refusal into a
# block, and it refuses to WRITE through the link too.
R6B="$(make_repo r6b)"
plan_active "$R6B"
REAL_ROSTER="$SANDBOX/elsewhere-roster.state"
roster_header > "$REAL_ROSTER"
mkrow name=w1-s5 agent_id="$AID_A" deliverable=.bionic/docs/record/never.md \
  launched_at="$(iso_ago 600)" >> "$REAL_ROSTER"
ln -s "$REAL_ROSTER" "$(roster_of "$R6B")"
run_gate "$GATE" "$(stop_payload "$R6B" "$SID" false)"
expect_eq "6d: a symlinked roster — the gate passes, never blocks" "pass" "$(lg_verdict)"

section "Section 7: the join is by agent id — an UNNAMED dispatch is judged like any other"

# `name` is optional at dispatch, so `name=` can be empty; the join that decides landed-vs-live is the AGENT ID, which every
# dispatch has.
R7="$(make_wave_repo r7)"
add_row "$R7" name= agent_id="$AID_A" deliverable=.bionic/docs/record/never.md \
  launched_at="$(iso_ago 600)"
run_gate "$GATE" "$(stop_payload "$R7" "$SID" false)"
expect_eq "7a: an unnamed dispatch still refuses on its own contract" "duty" "$(lg_verdict)"
expect_contains "7a: …and the marker keys on the id, which is what it actually has" \
  "agent_id=$AID_A" "$(swept_lines "$R7")"

R7B="$(make_wave_repo r7b)"
add_row "$R7B" name= agent_id="$AID_A" deliverable=.bionic/docs/record/never.md \
  launched_at="$(iso_ago 600)"
run_gate "$GATE" "$(stop_payload "$R7B" "$SID" false "$AID_A")"
expect_eq "7b: …and is skipped while its id is still in background_tasks" "pass" "$(lg_verdict)"

section "Section 8: the states the sweep must never refuse"

R8="$(make_wave_repo r8)"
# A genuine waiver row names NO artifact.
add_row "$R8" name=waived-row agent_id="$AID_A" waiver="exploratory probe" \
  launched_at="$(iso_ago 600)" tool_use_id=toolu_WAIVED
run_gate "$GATE" "$(stop_payload "$R8" "$SID" false)"

# Still-live by the ROW's own claim: the verdict verb owns that judgment.
R8B="$(make_wave_repo r8b)"
MARKER="$SANDBOX/bionic-landing-gate-marker-91744.sh"
printf '#!/bin/bash\nsleep 60\n' > "$MARKER"
chmod +x "$MARKER"
"$MARKER" & MARKER_PID=$!
MARKER_REC="$(own_pid $MARKER_PID)"; BG_PIDS="$BG_PIDS $MARKER_REC"
add_row "$R8B" name=claimed-row agent_id="$AID_A" deliverable=.bionic/docs/record/never.md \
  claims="$MARKER" launched_at="$(iso_ago 600)"
run_gate "$GATE" "$(stop_payload "$R8B" "$SID" false)"
expect_eq "8b: a STILL-LIVE row passes" "pass" "$(lg_verdict)"
expect_empty "8b: …silently" "$OUT_STDERR"
own_end "$MARKER_REC"

# Ambiguous: two contracts share one name, so no reader can tell whose artifact is whose.
R8C="$(make_wave_repo r8c)"
deliver "$R8C" .bionic/docs/record/first.md
add_row "$R8C" name=dup agent_id="$AID_A" deliverable=.bionic/docs/record/first.md \
  tool_use_id=toolu_01FIRST launched_at="$(iso_ago 900)"
add_row "$R8C" name=dup agent_id="$AID_A" deliverable=.bionic/docs/record/second.md \
  tool_use_id=toolu_01SECOND launched_at="$(iso_ago 600)"
run_gate "$GATE" "$(stop_payload "$R8C" "$SID" false)"
expect_eq "8c: an ambiguous name refuses nobody" "pass" "$(lg_verdict)"
expect_empty "8c: …silently, naming no artifact that may not be its job" "$OUT_STDERR"

R8D="$(make_wave_repo r8d)"
lg_ref() { add_row "$R8D" name=ref-one deliverable=.bionic/docs/record/never.md duration="1 minute" launched_at="$(iso_ago 600)" "$@"; }
lg_ref status=launching tool_use_id=toolu_R1; lg_ref status=refused tool_use_id=toolu_R1
run_gate "$GATE" "$(stop_payload "$R8D" "$SID" false)"
expect_eq "8d: a dispatch refused at its brief, past its deadline: the turn ends naming and marking nothing" "pass||" \
  "$(lg_verdict)|$OUT_STDERR|$(swept_lines "$R8D")"
lg_ref tool_use_id=toolu_R2; run_gate "$GATE" "$(stop_payload "$R8D" "$SID" false)"
expect_eq "8d: …its redispatch landed unmet is refused and marked" "duty|1" "$(lg_verdict)|$(swept_lines "$R8D" | /usr/bin/grep -c 'name=ref-one')"

section "Section 9: an ACKED row is closed for every reader (epic-16 w2 S3, R2)"

SWEEPER_BIN="$(cd "$(dirname "$GATE")" && pwd)/session-sweeper.sh"
ack_row() {  # <repo> <name>
  ( cd "$1" && CLAUDE_CODE_SESSION_ID="$SID" bash "$SWEEPER_BIN" ack "$2" ) >/dev/null 2>&1
  return 0
}

R9="$(make_wave_repo r9)"
add_row "$R9" name=w2-s3 agent_id="$AID_A" deliverable=.bionic/docs/record/never.md \
  launched_at="$(iso_ago 600)"
run_gate "$GATE" "$(stop_payload "$R9" "$SID" false)"
expect_eq "9a: precondition — an unacked UNMET contract refuses" "duty" "$(lg_verdict)"

R9B="$(make_wave_repo r9b)"
add_row "$R9B" name=w2-s3 agent_id="$AID_A" deliverable=.bionic/docs/record/never.md \
  launched_at="$(iso_ago 600)"
ack_row "$R9B" w2-s3
run_gate "$GATE" "$(stop_payload "$R9B" "$SID" false)"
expect_eq "9b: once acked, the same sweep passes" "pass" "$(lg_verdict)"
expect_empty "9c: …silently — the orchestrator already accounted for it" "$OUT_STDERR"

# A sibling that logs each start of the judging program and runs it: a count, which load cannot move.
CNT="$(plant_tree hooks-counting)"
printf '#!/bin/bash\necho "$*" >>"%s"\nexec bash "%s" "$@"\n' "$CNT/asked" "$SWEEPER_BIN" >"$CNT/hooks/session-sweeper.sh"
asked() { sed -n 's/^verdict //p' "$CNT/asked" | xargs; }
turn() { : >"$CNT/asked"; run_gate "$CNT/hooks/stop.sh" "$(stop_payload "$R9S" "$SID" false)"; }
failed() { swept_marker_write "$(roster_of "$1")" "$(iso_ago 500)" "$SID" "$2" "a-$2" UNMET; }
shut() {  # <repo> <name>: an ack old enough for a later launch to follow it
  local l="$1/.bionic/tmp/sweeper-$SID.state"
  ack_row "$@"; sed "s/|at=[^|]*/|at=$(iso_ago 300)/" "$l" >"$l.t" && mv "$l.t" "$l"
}

R9S="$(make_wave_repo r9s)"
te_row "$R9S" gone agent_id=a-gone deliverable=never.md; failed "$R9S" gone
add_row "$R9S" name=mute deliverable=never.md launched_at="$(iso_ago 600)"; shut "$R9S" mute
turn; S1="$(asked)"; shut "$R9S" gone; turn; S2="$(asked)"
for s in launching refused; do add_row "$R9S" name=gone status=$s agent_id= deliverable=never.md; done
turn; S3="$(asked)"; te_row "$R9S" gone agent_id=a-gone deliverable=never.md launched_at="$(iso_ago 30)"; turn
expect_eq "9d: judged while open; not once closed or refused a launch; again once launched" "gone|||gone" "$S1|$S2|$S3|$(asked)"

R9L="$(make_wave_repo r9l)"
for n in new again open; do te_row "$R9L" $n agent_id=a-$n deliverable=never.md; done
te_row "$R9L" idle agent_id=a-idle
failed "$R9L" again; failed "$R9L" open
for n in new again idle; do shut "$R9L" $n; done
: >"$CNT/asked"
for n in new again idle open; do run_gate "$CNT/hooks/stop.sh" "$(substop_payload "$R9L" "$SID" a-$n $n false)"; done
expect_eq "9e: at its own stop a closed agent is neither judged nor marked ended" \
  "open|open" "$(asked)|$(te_lines "$R9L" | sed 's/.*|name=\([^|]*\)|.*/\1/' | xargs)"

section "Section 11: the payload session key is shape-checked before it becomes a path"

# `roster-${SID}.state` interpolates the payload's session id into a path the sweep WRITES to, so a key carrying path
# separators leaves the guarded directory entirely.
R11="$(make_wave_repo r11)"
mkdir -p "$R11/.bionic/tmp/roster-x" "$R11/planted"
SID_TRAVERSAL='x/../../../planted/evil'
PLANTED="$R11/planted/evil.state"
roster_header > "$PLANTED"
mkrow name=w1-s5 session="$SID_TRAVERSAL" agent_id="$AID_A" \
  deliverable=.bionic/docs/record/never.md launched_at="$(iso_ago 600)" >> "$PLANTED"
run_gate "$GATE" "$(stop_payload "$R11" "$SID_TRAVERSAL" false)"
expect_eq "11b: a session key carrying path separators is not a session key — pass" "pass" "$(lg_verdict)"
expect_absent "11d: …and no marker is written into it" "landing-swept" "$(cat "$PLANTED")"

finish

