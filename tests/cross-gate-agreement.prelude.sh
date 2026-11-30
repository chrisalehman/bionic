# tests/cross-gate-agreement.prelude.sh — THE HALF OF THE CROSS-GATE AGREEMENT SUITE BOTH PARTS SHARE
#
# Sourced by tests/cross-gate-agreement-1.test.sh and -2.test.sh after resolve-roots.sh, plan-fixture.sh and
# assert.sh; not a suite. It sits beside the parts, not under tests/lib/, so the reads index follows it from each
# part's `source` line in one hop. The two parts split the sections at a boundary (part 1 §A1 through §BP, part 2 §CG
# through §WIDTH) to stay under the suite bar; a fixture one section builds and a later one reads stays in one part.
#
# The per-script suites each drive ONE component against its own contract, so all stay green while four
# byte-identical copies of active-wave detection drift apart. This suite asks all the parties the SAME question of
# the SAME fixture and compares the answers; it adds no per-component assertions.
#
# Hermetic: throwaway git repos under a mktemp'd sandbox, HOME and CLAUDE_CONFIG_DIR redirected into it. The two
# roots differ on purpose: `$CLAUDE_CONFIG_DIR` is NOT `$HOME/.claude`, because "where Claude Code stores session and
# project metadata" is computed at three sites and equal roots hide any disagreement between them. Metadata fixtures
# are planted under $CLAUDE_CONFIG_DIR; §C case 5 plants under $HOME/.claude and proves it is NOT seen.
#

# The detail is on for the whole suite: a wall's user stream is one line, and every fact cross-checked between hooks
# (a resolved path, a derived step, a roster id, a main checkout) travels in `detail`, which `BIONIC_WALL_VERBOSE=1`
# asks for.
export BIONIC_WALL_VERBOSE=1
# A helper is found beside this file, wherever the suite that sources it stands; one that does not load stops the suite.
CG_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
for CG_HELPER in bound-marker plan-fixture live-answer roster-row swept-marker duty-read; do
  [ -r "$CG_HERE/lib/$CG_HELPER.sh" ] && . "$CG_HERE/lib/$CG_HELPER.sh" \
    || { echo "cross-gate-agreement.prelude.sh: cannot load $CG_HERE/lib/$CG_HELPER.sh" >&2; exit 1; }
done
[ -r "$CG_HERE/lib/maker-stop.sh" ] && . "$CG_HERE/lib/maker-stop.sh" \
  || { echo "cross-gate-agreement.prelude.sh: cannot load $CG_HERE/lib/maker-stop.sh" >&2; exit 1; }

REPO_ROOT="${BIONIC_SCRIPTS_DIR}"

# The four parties, overridable so the suite can be driven against a MUTATED COPY of any one without touching the
# shipped file, e.g. `W1R_PARTY_DP=/tmp/mutant.sh bash tests/cross-gate-agreement-1.test.sh`.
PARTY_DP="${W1R_PARTY_DP:-$BIONIC_HOOKS_DIR/dispatch-preflight.sh}"
# The stop gate is hooks/stop.sh, which answers the orchestrator's stop of an agent by its event.
PARTY_SG="${W1R_PARTY_SG:-$BIONIC_HOOKS_DIR/stop.sh}"
PARTY_ER="${W1R_PARTY_ER:-$BIONIC_HOOKS_DIR/execution-recorder.sh}"

PROBE="$BIONIC_HOOKS_DIR/preflight-probe.sh"
OBSERVE="$BIONIC_HOOKS_DIR/stop-check.sh"
SWEEPER="$BIONIC_HOOKS_DIR/session-sweeper.sh"
# The landing gate is a fifth party. `stop_landing_gate` lives in payload/scripts/lib/stop.sh and runs from
# hooks/stop.sh: $PARTY_LG is the process a fixture DRIVES, $PARTY_LG_SRC the file a mutation or extraction READS,
# since a mutation of the sweep is a library edit.
PARTY_LG="${W1R_PARTY_LG:-$BIONIC_HOOKS_DIR/stop.sh}"
PARTY_LG_SRC="${W1R_PARTY_LG_SRC:-${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/stop.sh}"

# `cd ""` succeeds where it stands, so a mktemp that failed would name the suite's own directory as the sandbox, and
# the cleanup below would remove it: the sandbox is made, or the suite stops here.
SANDBOX="$(d="$(mktemp -d "${TMPDIR:-/tmp}/w1r-agreement.XXXXXX")" && cd "$d" && pwd -P)" \
  || { echo "cross-gate-agreement.prelude.sh: no sandbox under ${TMPDIR:-/tmp}" >&2; exit 1; }
BG_PIDS=""
cleanup() {
  local p
  for p in $BG_PIDS; do kill -9 "$p" 2>/dev/null; done
  rm -rf "$SANDBOX"
}
trap cleanup EXIT
export HOME="$SANDBOX/home"
export CLAUDE_CONFIG_DIR="$SANDBOX/cfg"     # NOT $HOME/.claude — see the header
mkdir -p "$CLAUDE_CONFIG_DIR" "$HOME/.claude"
# The share is fixture data: the gate reads it from ${CLAUDE_CONFIG_DIR:-$HOME/.claude}/bionic/share, and §ROOM's
# widths and the CG-ledger hold's precondition are written against 80, so a suite planting none would read this
# machine's. The pinned dir is CLAUDE_CONFIG_DIR, not HOME.
mkdir -p "$CLAUDE_CONFIG_DIR/bionic"
printf '80\n' > "$CLAUDE_CONFIG_DIR/bionic/share"
# The gate is fixture data: 8 cores, 30% used, a load of 1.0, every command promised one core, so a width is the
# fixture's cap, its ready rows or the gate's room, never this host's load. §ROOM and CG-budget plant their own.
export BIONIC_PROBE_CORES=8 BIONIC_PROBE_USED_PCT=30 BIONIC_PROBE_BUSY_CORES=1.0 BIONIC_PROBE_BUSY_CORES_5M=1.0
export BIONIC_GATE_DIR="$SANDBOX/gate"
mkdir -p "$BIONIC_GATE_DIR/requests" "$BIONIC_GATE_DIR/cost"
printf '5:0.1:30:1000\n' > "$BIONIC_GATE_DIR/cost/fixture.test.sh"
# hooks/stop-check.sh reads CLAUDE_CODE_SESSION_ID to find the session transcript; this suite runs inside a real
# session, so it is unset here and pinned per call, or an unpinned call would read THAT session's live set.
unset CLAUDE_CODE_SESSION_ID

SID_A="6c85684c-9588-45a0-bd26-e8c46956c94f"
SID_B="1f4a7c02-3bd9-4e15-8a66-90c1de77b204"
# The landing gate's active-wave party (§A1/§A2) plants its own one-row roster; a dedicated session id keeps it off
# roster-$SID_A.state, which verdict_er re-seeds on every call.
SID_LG="2ae9d613-4c07-4b8a-9f51-7d02ac86be40"

# payloads
#
# The PreToolUse envelope is faithful, field for field, to a verbatim capture; session ids, agent ids and plan text
# are SYNTHESIZED. The Agent tool_input carries a name and a contract-bearing brief, so the fixture is the ordinary
# dispatch ("passes in silence" means the attestation raised nothing); the absent-field warning is driven in
# tests/dispatch-preflight.test.sh.

mk_agent_payload() {  # <sid> <cwd>
  jq -n --arg s "$1" --arg c "$2" \
    '{session_id:$s, transcript_path:"/irrelevant.jsonl", cwd:$c,
      prompt_id:"f3cd7d62-305d-47ed-9eaf-46fb12d4f4ed",
      permission_mode:"bypassPermissions", effort:{level:"high"},
      hook_event_name:"PreToolUse", tool_name:"Agent",
      tool_input:{description:"a dispatch", subagent_type:"implementor", name:"w99-impl",
                  prompt:"Expected artifact: .bionic/docs/record/w99.txt\nExpected duration: ~25 minutes.\nProgress artifact: .bionic/tmp/w99.progress\nSuites: tests/widget.test.sh"},
      tool_use_id:"toolu_018jyjgop7KMxP6yKtoAWWtB"}'
}

mk_stop_payload() {  # <sid> <transcript> <cwd> <task_id>
  jq -n --arg s "$1" --arg t "$2" --arg c "$3" --arg k "$4" \
    '{session_id:$s, transcript_path:$t, cwd:$c,
      prompt_id:"f3cd7d62-305d-47ed-9eaf-46fb12d4f4ed",
      permission_mode:"bypassPermissions", effort:{level:"high"},
      hook_event_name:"PreToolUse", tool_name:"TaskStop",
      tool_input:{task_id:$k}, tool_use_id:"toolu_018jyjgop7KMxP6yKtoAWWtB"}'
}

# The recorder's event, faithful to a capture of an orchestrator-invoked PostToolUse|Bash (no top-level agent_id).
# The stdout carried is whatever the real hooks/stop-check.sh printed, never synthesized here.
mk_bash_post() {  # <sid> <transcript> <cwd> <command> <stdout>
  jq -n --arg s "$1" --arg t "$2" --arg c "$3" --arg m "$4" --arg o "$5" \
    '{session_id:$s, transcript_path:$t, cwd:$c,
      prompt_id:"598cabc5-2776-479c-abcf-52c540a1c60e",
      permission_mode:"bypassPermissions", effort:{level:"high"},
      hook_event_name:"PostToolUse", tool_name:"Bash",
      tool_input:{command:$m, description:"observe"},
      tool_response:{stdout:$o, stderr:"", interrupted:false,
                     isImage:false, noOutputExpected:false},
      tool_use_id:"toolu_01HQV9JAFdKC15TLMDKt2QgF", duration_ms:117}'
}

# Faithful to a capture of a background dispatch, the mode this repo uses: tool_response carries `agentId`,
# tool_input carries `name`.
mk_agent_post() {  # <sid> <transcript> <cwd> <tool_use_id> [name] [agentId]
  jq -n --arg s "$1" --arg t "$2" --arg c "$3" --arg u "$4" \
    --arg n "${5:-battery}" --arg a "${6:-a26bd30bf8616411b}" \
    '{session_id:$s, transcript_path:$t, cwd:$c,
      prompt_id:"33f36a9c-ad3b-4bb4-afbd-325a18e62a9e",
      permission_mode:"bypassPermissions", effort:{level:"high"},
      hook_event_name:"PostToolUse", tool_name:"Agent",
      tool_input:{description:"a dispatch", prompt:"go", subagent_type:"implementor",
                  run_in_background:true, name:$n},
      tool_response:{isAsync:true, status:"async_launched", agentId:$a,
                     description:"a dispatch", resolvedModel:"claude-sonnet-5",
                     prompt:"go", outputFile:("/tmp/tasks/" + $a + ".output"),
                     canReadOutputFile:true},
      tool_use_id:$u, duration_ms:6}'
}

# The landing sweep's event, faithful to the eleven-key Stop envelope; the ids passed are the LIVE set, and every
# roster row whose agent_id is absent from it has landed and is judged.
mk_stopsweep_payload() {  # <cwd> <sid> <stop_hook_active true|false> [live-agent-id...]
  local c="$1" s="$2" h="$3"; shift 3
  local live
  live=$(printf '%s\n' "$@" | jq -R 'select(length > 0)' | jq -s \
    'map({id:., type:"subagent", status:"running", description:"a live dispatch",
          agent_type:"general-purpose"})')
  jq -n --arg c "$c" --arg s "$s" --argjson h "$h" --argjson bg "$live" \
    '{session_id:$s, transcript_path:("/tmp/transcripts/" + $s + ".jsonl"), cwd:$c,
      prompt_id:"e30e6fb0-3868-467c-b092-ca03e55b4cd5",
      permission_mode:"bypassPermissions", effort:{level:"high"},
      hook_event_name:"Stop", stop_hook_active:$h,
      last_assistant_message:"The background probe agent completed and returned PONG.",
      background_tasks:$bg, session_crons:[]}'
}

# The session roster, in the shape its writer writes it. Producer and stop gate both read this file, so it is planted
# from ONE helper: a fixture written twice is two shapes.
cg_roster_row() {  # <repo> <sid> <name> <agent-id> [progress] [status]
  local repo="$1" sid="$2" name="$3" aid="$4" prog="${5:-}" status="${6:-confirmed}"
  local f="$repo/.bionic/tmp/roster-$sid.state"
  mkdir -p "$repo/.bionic/tmp"
  [ -f "$f" ] || roster_header > "$f"
  roster_row_fixture \
    status="$status" session="$sid" name="$name" agent_id="$aid" \
    launched_at=2026-08-05T00:00:00Z progress="$prog" >> "$f"
  return 0
}

# The recorded ListAgents answer, the live set: both stop scripts resolve a target against the newest one in a
# session's transcript. Its body is copied from tests/live-agents.test.sh's byte-verbatim captures, accumulated in a
# sidecar so a second call ADDS a teammate. The recorder updates a row and does not append one (`intended →
# confirmed → identified` is one row), so a fixture appending a second row of the same name would split the contract
# from the agent id.
roster_identify() {  # <repo> <sid> <name> <agent-id>
  local f="$1/.bionic/tmp/roster-$2.state" prev
  prev=$(grep -F "|name=$3|" "$f" 2>/dev/null | tail -1) || prev=""
  if [ -n "$prev" ]; then
    # Forward-copied, not rewritten: the earlier row stays on the file as the real writers leave it, and only the two
    # fields the identification owns are replaced.
    printf '%s\n' "$prev" \
      | sed -e 's/|status=[^|]*|/|status=identified|/' -e "s/|agent_id=[^|]*|/|agent_id=$4|/" >> "$f"
    return 0
  fi
  cg_roster_row "$1" "$2" "$3" "$4" "" "identified"
}

# The answer body is built by tests/lib/live-answer.sh from the committed corpus with only this suite's names,
# statuses and type substituted, so the recognition anchor is the one the harness writes. `LIVE_ANSWER_TYPE` is the
# type every row carries; a bare name is `running`, `name:idle` the teammate that finished its turn and was never
# stopped.
LIVE_ANSWER_TYPE="bionic:implementor"

cg_live() {  # <transcript> <name[:status]>...
  local tr="$1"; shift
  local f="${tr%.jsonl}.names" names=() n body
  mkdir -p "$(dirname "$tr")"
  for n in "$@"; do printf '%s\n' "$n" >> "$f"; done
  while IFS= read -r n; do [ -n "$n" ] && names+=("$n"); done < "$f"
  body="$(live_answer_body ${names[@]+"${names[@]}"})"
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

# THE SHARED QUESTION
# All the parties compute the same thing from a repo (resolve the docs root, select the newest plan two levels deep
# under plans/ and incidents/, read the fence-aware `## SDLC State` section through the CR-translating normalizer,
# take its `current:` value) and then USE it differently, so the comparable observable is the predicate each can
# answer: "does this repo present a plan whose `current:` names a valid step?"
#
#   dispatch-preflight  refuse (exit 2, no attestation planted)  <=> yes
#   stop gate           refuse (exit 2, target unresolvable)     <=> yes
#
# The evidence gate is no party: it reads a run's step from its log. Out of the battery: `current: T<n>` (section A3
# pins it) and the evidence gate's misplaced-plan sweep, a gate-specific rule, which is why fixture plans are named
# `*.md`, not `*.plan.md`.

verdict_dp() {  # <repo> -> yes|no|other:<detail>
  local out st
  out=$(mk_agent_payload "$SID_A" "$1" | bash "$PARTY_DP" 2>&1); st=$?
  case "$st" in
    0) if [ -z "$out" ]; then echo no; else echo "other:pass-with-output"; fi ;;
    2) echo yes ;;
    *) echo "other:exit-$st" ;;
  esac
}

verdict_sg() {  # <repo> -> yes|no|other:<detail>
  local out st
  out=$(mk_stop_payload "$SID_A" "$SANDBOX/t.jsonl" "$1" "no-such-agent" \
        | bash "$PARTY_SG" 2>&1); st=$?
  case "$st" in
    0) if [ -z "$out" ]; then echo no; else echo "other:pass-with-output"; fi ;;
    2) echo yes ;;
    *) echo "other:exit-$st" ;;
  esac
}

# The recorder holds the FOURTH copy of active-wave detection. Its observable is the roster: with a wave active it
# completes an `intended` row on execution confirmation, and outside one it is inert. The row is re-seeded on every
# call.
verdict_er() {  # <repo> -> yes|no|other:<detail>
  # Two statements: `local repo="$1" roster="$repo/…"` expands every word before assigning any, so `$roster` would
  # use the caller's `repo`.
  local repo="$1" out st roster
  roster="$repo/.bionic/tmp/roster-$SID_A.state"
  mkdir -p "$repo/.bionic/tmp"
  {
    roster_header
    roster_row_fixture status=intended session="$SID_A" name=battery agent_id= \
      launched_at=2026-08-05T00:00:00Z model= tool_use_id=toolu_BATTERY
  } > "$roster"
  out=$(mk_agent_post "$SID_A" "$SANDBOX/t.jsonl" "$repo" "toolu_BATTERY" | bash "$PARTY_ER" 2>&1); st=$?
  if [ "$st" -ne 0 ]; then echo "other:exit-$st"; return; fi
  if [ -n "$out" ]; then echo "other:output"; return; fi
  if grep -q 'status=confirmed' "$roster" 2>/dev/null; then echo yes; else echo no; fi
}

# The landing gate holds a FIFTH copy of active-wave detection. Its observable is a Stop over a roster carrying ONE
# unmet contract that has LANDED (agent_id absent from background_tasks): with a wave active the gate reads UNMET and
# refuses on the duty channel (tests/lib/duty-read.sh), with none it says nothing. A MUTATED copy (§A2) must sit
# beside a sweeper, which $MUTDIR carries. The roster is re-seeded per call under $SID_LG, which also clears the
# sweep's idempotency marker.
verdict_lg() {  # <repo> -> yes|no|other:<detail>
  # Two statements, not one, as in verdict_er above.
  local repo="$1" out st roster
  roster="$repo/.bionic/tmp/roster-$SID_LG.state"
  mkdir -p "$repo/.bionic/tmp"
  {
    roster_header
    roster_row_fixture status=confirmed session="$SID_LG" name=lg-probe \
      agent_id=alg-probe-0001 launched_at=2026-08-05T00:00:00Z \
      deliverable=.bionic/docs/record/never-lg.md tool_use_id=toolu_LGPROBE
  } > "$roster"
  out=$(mk_stopsweep_payload "$repo" "$SID_LG" false | bash "$PARTY_LG" 2>/dev/null); st=$?
  case "$st" in
    0) if [ "$(duty_channel "$out")" != duty ]; then echo no
       elif duty_reason "$out" "$(duty_path "$repo" "$SID_LG")" | grep -qF "a dispatched agent's contract is unmet"; then echo yes
       else echo "other:duty-no-detail"; fi ;;
    *) echo "other:exit-$st" ;;
  esac
}

# fixtures

# The fixture plan is an approved one: the dispatch wall refuses every non-read-only type against a plan with no
# `approved-by:`; a body that states its own `approved-by:` keeps it.
write_plan() {  # <path> <state-body>
  mkdir -p "$(dirname "$1")"
  {
    printf -- '---\n'
    printf 'governing-skill: canonical-sdlc\ncanonical_sdlc_version: 14\n'
    printf 'intent: build\nrigor: double\nscale: wave\n'
    printf -- '---\n\n# Fixture plan\n\n## SDLC State\n\nintegration-branch: main\n'
    printf '%s\n' "$2"
    case "$2" in *approved-by:*) ;; *) printf 'approved-by: dana 2026-09-07T19:05Z "approved"\n' ;; esac
    printf '\n- Step 3: prior evidence\n'
  } > "$1" || return
  seal_fixture "$1"
}

# A live wave is watched: the dispatch wall refuses a dispatch no watch stands behind. Written under the MAIN
# repository always, since the records share the roster's pinned root (§N.3).
arm_patrol() {  # <repo> <session-id>...
  local repo="$1"; shift
  mkdir -p "$repo/.bionic/tmp"
  local sid
  for sid in "$@"; do
    # A watch that rested on purpose, which the dispatch wall admits as it admits a live one.
    printf 'state=resting\nwhy=person\nat=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$repo/.bionic/tmp/watch-$sid.state"
    # …and an engaged session: every gate asks `engaged_session` first, so without the marker each answers silence
    # and the suite is green over nothing. A marker already there is kept: a binding written before is the session's.
    [ -f "$repo/.bionic/tmp/engaged-$sid.state" ] || : > "$repo/.bionic/tmp/engaged-$sid.state"
  done
}

# ENGAGEMENT: every party asks whether the session invoked the canonical-sdlc skill before it asks whether a run is
# open, so the fixture clears that question for each session key a party is driven under, or the battery would agree
# vacuously.
engage_sids() {  # <repo> <sid>...
  local r="$1"; shift
  mkdir -p "$r/.bionic/tmp"
  local s
  # Engaged and unbound: a binding record left beside the seal would be believed over the empty marker.
  for s in "$@"; do { ! declare -F bound_marker_unrecord >/dev/null || bound_marker_unrecord "$r" "$s"; }; : > "$r/.bionic/tmp/engaged-$s.state"; done
}

# write_live_plan <plan path> <step> — the page a run at 15 holds at <step>, approved, then BIND the repo's three
# fixture sessions to it: new_repo engages them unbound, and an unbound session's newest-plan fallback is announced
# and never acted on, so a section about a wave in flight writes its plan through here. The repo is the path up to
# `.bionic/`.
write_live_plan() {
  plan_fixture --current "$2" "$1" wave >/dev/null
  local _r="${1%%/.bionic/*}" _s
  for _s in "$SID_A" "$SID_B" "$SID_LG"; do bound_marker "$_r" "$_s" "$1"; done
}

new_repo() {  # <name> -> path
  local r="$SANDBOX/fx/$1/repo"
  mkdir -p "$r/.bionic/tmp"
  git -C "$r" init -q 2>/dev/null
  # Nothing is written until git agrees the repository is the one just made: a path inside another repository would
  # carry these markers to it.
  [ -n "$1" ] && [ -d "$r" ] && [ "$(git -C "$r" rev-parse --show-toplevel 2>/dev/null)" = "$(cd "$r" && pwd -P)" ] \
    || maker_stop new_repo "no repository of its own at '$r'"
  arm_patrol "$r" "$SID_A" "$SID_B" "$SID_LG"
  engage_sids "$r" "$SID_A" "$SID_B" "$SID_LG"
  printf '%s' "$r"
}

# name|expected-answer|expected-current
FIXTURES='
baseline-active|yes|4
no-plan-dir|no|-
no-sdlc-state|no|-
docs-root-double-quoted|yes|4
docs-root-single-quoted|yes|4
docs-root-absolute|yes|4
docs-root-duplicate-lines|yes|4
docs-root-indented|yes|4
docs-root-trailing-space|yes|4
plan-crlf|yes|4
plan-cr-only|yes|4
current-indented|yes|4
current-duplicate-lines|yes|4
current-fenced-only|no|-
newest-plan-wins|yes|8b
marker-less-newest-loses|yes|open-at-14
fenced-only-newest-loses|yes|open-at-14
only-marker-less-files|no|-
nested-two-deep|yes|4
nested-three-deep|no|-
incidents-dir|yes|4
current-8b|yes|8b
current-placeholder|no|-
'

build_fixture() {  # <name> -> repo path
  local name="$1" repo
  repo=$(new_repo "$name") || return 1
  case "$name" in
    baseline-active)
      write_plan "$repo/.bionic/docs/plans/epic-99/wave-01.md" "current: 4" ;;
    no-plan-dir)
      mkdir -p "$repo/.bionic/docs" ;;
    no-sdlc-state)
      mkdir -p "$repo/.bionic/docs/plans/epic-99"
      printf -- '---\ncanonical_sdlc_version: 14\n---\n\n# Notes\n\ncurrent: 4\n' \
        > "$repo/.bionic/docs/plans/epic-99/wave-01.md" ;;

    # --- the docs-root parser edges: the override points at the only directory holding a plan, so a mis-parse flips
    # the answer ---
    docs-root-double-quoted)
      printf 'docs-root: "custom-docs"\n' > "$repo/.bionic/config.yaml"
      write_plan "$repo/custom-docs/plans/epic-99/wave-01.md" "current: 4" ;;
    docs-root-single-quoted)
      printf "docs-root: 'other-docs'\n" > "$repo/.bionic/config.yaml"
      write_plan "$repo/other-docs/plans/epic-99/wave-01.md" "current: 4" ;;
    docs-root-absolute)
      # An ABSOLUTE override is used as-is; treating it as repo-relative yields
      # "$repo/$abs", which does not exist, and the answer flips to no.
      mkdir -p "$SANDBOX/fx/$name/elsewhere"
      printf 'docs-root: %s\n' "$SANDBOX/fx/$name/elsewhere" > "$repo/.bionic/config.yaml"
      write_plan "$SANDBOX/fx/$name/elsewhere/plans/epic-99/wave-01.md" "current: 4" ;;
    docs-root-duplicate-lines)
      # FIRST directive wins (head -1). The second names a real but planless
      # directory, so last-wins flips the answer.
      { printf 'docs-root: live-docs\n'; printf 'docs-root: dead-docs\n'; } \
        > "$repo/.bionic/config.yaml"
      mkdir -p "$repo/dead-docs/plans"
      write_plan "$repo/live-docs/plans/epic-99/wave-01.md" "current: 4" ;;
    docs-root-indented)
      printf '  docs-root: indented-docs\n' > "$repo/.bionic/config.yaml"
      write_plan "$repo/indented-docs/plans/epic-99/wave-01.md" "current: 4" ;;
    docs-root-trailing-space)
      printf 'docs-root: trail-docs   \n' > "$repo/.bionic/config.yaml"
      write_plan "$repo/trail-docs/plans/epic-99/wave-01.md" "current: 4" ;;

    # --- line endings: CRLF is common, CR-only is the fail-dangerous one ---
    plan-crlf)
      write_plan "$repo/.bionic/docs/plans/epic-99/wave-01.md" "current: 4"
      awk '{ printf "%s\r\n", $0 }' "$repo/.bionic/docs/plans/epic-99/wave-01.md" \
        > "$repo/.bionic/docs/plans/epic-99/wave-01.md.x"
      mv "$repo/.bionic/docs/plans/epic-99/wave-01.md.x" \
         "$repo/.bionic/docs/plans/epic-99/wave-01.md" ;;
    plan-cr-only)
      # `tr -d '\r'` collapses this to ONE line and every line-anchored match
      # misses — the silently-inert-wall shape from .claude/rules/hook-authoring.md.
      write_plan "$repo/.bionic/docs/plans/epic-99/wave-01.md" "current: 4"
      tr '\n' '\r' < "$repo/.bionic/docs/plans/epic-99/wave-01.md" \
        > "$repo/.bionic/docs/plans/epic-99/wave-01.md.x"
      mv "$repo/.bionic/docs/plans/epic-99/wave-01.md.x" \
         "$repo/.bionic/docs/plans/epic-99/wave-01.md" ;;

    # --- the `current:` directive's own edges ---
    current-indented)
      write_plan "$repo/.bionic/docs/plans/epic-99/wave-01.md" "   current :  4" ;;
    current-duplicate-lines)
      write_plan "$repo/.bionic/docs/plans/epic-99/wave-01.md" \
        "$(printf 'current: 4\ncurrent: notastep')" ;;
    current-fenced-only)
      # The ONLY `## SDLC State` in the file is inside a fenced example. A
      # fence-blind parser reads it and reports an active wave on a plan that
      # documents the schema rather than running it.
      mkdir -p "$repo/.bionic/docs/plans/epic-99"
      {
        printf -- '---\ncanonical_sdlc_version: 14\nscale: wave\n---\n\n# Schema doc\n\n'
        printf 'The section looks like this:\n\n```\n## SDLC State\n\ncurrent: 4\n```\n'
      } > "$repo/.bionic/docs/plans/epic-99/wave-01.md" ;;
    newest-plan-wins)
      # NEWEST among CANDIDATE PLANS wins: both files are real plans, so the DERIVED VALUE discriminates (oldest-wins
      # reports 4, not 8b).
      write_plan "$repo/.bionic/docs/plans/epic-99/a-older.md" "current: 4"
      touch -t 202001010000 "$repo/.bionic/docs/plans/epic-99/a-older.md"
      write_plan "$repo/.bionic/docs/plans/epic-99/b-newer.md" "current: 8b"
      touch -t 203001010000 "$repo/.bionic/docs/plans/epic-99/b-newer.md" ;;
    marker-less-newest-loses)
      # THE OFF-SWITCH: a stray marker-less *.md newest under plans/ beside a real plan; selecting the stray would read
      # `current:` empty and every wall would pass silently. The real plan must win.
      write_plan "$repo/.bionic/docs/plans/epic-99/session.plan.md" "current: 4"
      touch -t 202001010000 "$repo/.bionic/docs/plans/epic-99/session.plan.md"
      printf -- '---\ncanonical_sdlc_version: 14\n---\n\n# Continuation\n\ncurrent: 4\n' \
        > "$repo/.bionic/docs/plans/epic-99/continuation.md"
      touch -t 203001010000 "$repo/.bionic/docs/plans/epic-99/continuation.md" ;;
    fenced-only-newest-loses)
      # The newest file DOES contain `## SDLC State`, inside a fenced example: the candidate filter must be
      # fence-aware like the read it feeds.
      write_plan "$repo/.bionic/docs/plans/epic-99/session.plan.md" "current: 4"
      touch -t 202001010000 "$repo/.bionic/docs/plans/epic-99/session.plan.md"
      {
        printf -- '---\ncanonical_sdlc_version: 14\n---\n\n# Schema notes\n\n'
        printf 'The section looks like this:\n\n```\n## SDLC State\n\ncurrent: 4\n```\n'
      } > "$repo/.bionic/docs/plans/epic-99/schema-notes.md"
      touch -t 203001010000 "$repo/.bionic/docs/plans/epic-99/schema-notes.md" ;;
    only-marker-less-files)
      # THE PRESERVED AMBIGUITY: a plans tree holding no valid plan reads as "no wave" and passes SILENTLY, the
      # ratified fail direction.
      mkdir -p "$repo/.bionic/docs/plans/epic-99"
      printf -- '---\ncanonical_sdlc_version: 14\n---\n\n# Continuation\n' \
        > "$repo/.bionic/docs/plans/epic-99/continuation.md"
      printf '# Scratch\n\ncurrent: 4\n' \
        > "$repo/.bionic/docs/plans/epic-99/scratch.md" ;;
    nested-two-deep)
      write_plan "$repo/.bionic/docs/plans/epic-99/wave-01.md" "current: 4" ;;
    nested-three-deep)
      # DEPTH 3 IS OUT OF THE BOUND for the whole fleet: the bound is the bionic layout's own depth
      # (plans/<epic>/<wave>.plan.md), and anything deeper is notes. All five parties read the library, so all five
      # must agree it is not a run.
      write_plan "$repo/.bionic/docs/plans/epic-99/sub/wave-01.md" "current: 4" ;;
    incidents-dir)
      write_plan "$repo/.bionic/docs/incidents/inc-01/incident.md" "current: 4" ;;
    current-8b)
      write_plan "$repo/.bionic/docs/plans/epic-99/wave-01.md" "current: 8b" ;;
    current-placeholder)
      # A plan that exists but names no step is not a run in progress.
      write_plan "$repo/.bionic/docs/plans/epic-99/wave-01.md" "current: pending" ;;
    *) echo "UNKNOWN FIXTURE $name" >&2; exit 9 ;;
  esac
  printf '%s' "$repo"
}

echo "building fixture repos..."
while IFS='|' read -r name want cur; do
  [ -n "$name" ] || continue
  build_fixture "$name" >/dev/null || { echo "cross-gate-agreement.prelude.sh: the $name fixture was not made" >&2; exit 1; }
done <<EOF
$(printf '%s' "$FIXTURES")
EOF

# A mutant needs the library beside it: every hook loads its libraries through the loader idiom whose first
# candidate is `$(dirname "$0")/../scripts/lib`, and a copy alone in a temp directory falls to the HEALING candidates
# (the installed plugin) and fails OPEN, so a mutation arm would measure the step-aside. `plant_hook_tree` builds the
# shipped shape around a mutant.
plant_hook_tree() {  # <tree root> -> echoes <tree root>/hooks
  local root="$1" src="$BIONIC_HOOKS_DIR/../payload/scripts/lib"
  [ -d "$src" ] || src="$BIONIC_HOOKS_DIR/../scripts/lib"
  mkdir -p "$root/hooks" "$root/scripts/lib"
  cp "$src"/*.sh "$root/scripts/lib/" 2>/dev/null || true
  printf '%s' "$root/hooks"
}

# run_battery assert — one assertion per fixture: the four engagement-scoped parties answer
# the same on every plan shape, since none of them reads the plan.
run_battery() {
  local name want cur repo a b d e
  while IFS='|' read -r name want cur; do
    [ -n "$name" ] || continue
    repo="$SANDBOX/fx/$name/repo"
    a=$(verdict_dp "$repo"); b=$(verdict_sg "$repo"); d=$(verdict_er "$repo"); e=$(verdict_lg "$repo")
    # Every fixture is engaged, so each party answers yes on all of them.
    if [ "$a|$b|$d|$e" = "yes|yes|yes|yes" ]; then
      ok "the four engagement-scoped parties agree on '$name'"
    else
      no "the four engagement-scoped parties agree on '$name'" \
         "dispatch-preflight=$a stop=$b execution-recorder=$d landing-gate=$e"
    fi
  done <<EOF
$(printf '%s' "$FIXTURES")
EOF
  return 0
}


# HOISTED: defined in a section of part 1, called by a section of part 2.

# from §A2: RUN_LIB, FILL_LIB
RUN_LIB="$BIONIC_HOOKS_DIR/../payload/scripts/lib/run.sh"
[ -r "$RUN_LIB" ] || RUN_LIB="$BIONIC_HOOKS_DIR/../scripts/lib/run.sh"
# fill.sh's `current:` reader, which the poker's `_sched_plan_current_field` delegates to; §CG sources it beside the
# extraction, as the shipped poker does.
FILL_LIB="$BIONIC_HOOKS_DIR/../payload/scripts/lib/fill.sh"
[ -r "$FILL_LIB" ] || FILL_LIB="$BIONIC_HOOKS_DIR/../scripts/lib/fill.sh"

# from §Section P (the Patrol stamp): PARTY_PK
PARTY_PK="${W1R_PARTY_PK:-$BIONIC_HOOKS_DIR/session-poker.sh}"

