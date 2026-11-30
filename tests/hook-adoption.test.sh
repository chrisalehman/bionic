#!/bin/bash
# tests/hook-adoption.test.sh — ADOPT: every hook on the library spine, always-on. Under test is a convention held across
# eighteen files the CLI invokes independently. Three claims:
#   1. The stub is one text: every hook carries the stub `bionic_loader_pin` prints byte for byte, directly under a
#      `BIONIC_LIB_WANT=` line naming exactly what it sources.
#   2. The facts have one owner: no hook restates how to resolve a project root, a session id or an active run.
#   3. The predicate actually gates: a hook could call `active_run` and ignore the answer, so every run-scoped hook is
#      DRIVEN over real fixtures: no `.bionic` (silent), a `.bionic` with a CLOSED plan (silent), the same with the plan
#      OPEN (not silent). The third is the anti-vacuity control: a hook that exits 0 at line 1 passes the first two.
# Fail direction follows the cost of the mistake: two hooks are walls over an irreversible action (protect-main and the
# evidence gate) and refuse when they cannot load, permitting exactly four repair commands by whole-string match; every
# other hook prints one line and steps aside (§6). Direction is not reach (§6b): protect-main is armed in every project,
# the evidence gate is run-scoped, so a fail-closed wall must know whether it is armed from an on-disk fact before it
# refuses. Hermetic: HOME and BIONIC_PLUGINS_DIR point into one `mktemp -d`.
# Usage: bash tests/hook-adoption.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"

HOOKS="$BIONIC_HOOKS_DIR"
REPO="$BIONIC_SCRIPTS_DIR"
RUNNER="$REPO/tests/run.sh"
LOADER_LIB="$REPO/payload/scripts/lib/loader.sh"

SANDBOX=$(mktemp -d "${TMPDIR:-/tmp}/bionic-adopt.XXXXXX") || exit 1
trap 'rm -rf "$SANDBOX"' EXIT


# ── THE ROSTER OF ADOPTED HOOKS: name | fail class (closed|open) | run-scoped (yes|no).
# protect-main and protect-database guard damage in every project the session ENGAGED bionic in, so they never consult the
# run; everything else is governance and says nothing outside a run. engage.sh is the `yes` that is not a gate (it writes
# the marker either way; tests/engage.test.sh owns that). The third column is the run predicate, read only where a hook
# reads the plan for DATA; landing-gate, execution-recorder and an agent's stop are the roster lifecycle, which begins
# before a plan exists, so their rows say `no`.
# The five PreToolUse|Bash walls are one row (hooks/bash-walls.sh). Its class is `closed`, the union: protect-main's
# unconditional arm is the stricter. Its scope is `no`: protect-main guards a push with or without a plan, the evidence
# gate exits on a closed run, so the process cannot be silent on one; each wall's scoping is driven in its own suite.
ADOPTED='
bash-walls|closed|no
dispatch-preflight|closed|yes
canonical-sdlc-governing-skill|closed|yes
stop|closed|no
execution-recorder|open|no
preflight-probe|open|no
stop-orders|open|no
session-sweeper|open|no
stop-check|open|no
engage|open|no
permission-answer|closed|yes
'

BLOCK="$SANDBOX/canonical-stub.txt"
( . "$LOADER_LIB" && bionic_loader_pin ) > "$BLOCK" 2>"$SANDBOX/.pinerr"
NSTUB=$(wc -l < "$BLOCK" | tr -d ' ')

# extract_block <file> -> the stub's count of lines directly under the hook's WANT line
extract_block() {
  awk -v n="$NSTUB" 'f && c < n { print; c++ } /^BIONIC_LIB_WANT=/ && !f { f = 1 }' "$1"
}
# want_line <file> -> the hook's WANT line
want_line() {
  /usr/bin/grep -m1 '^BIONIC_LIB_WANT=' "$1"
}
expect_contains "the stub is printed, and it sources the loader" '. "$_bl_l"; bionic_load' "$(cat "$BLOCK")"

section "1 — one stub, byte for byte, under a WANT line that matches what is sourced"

while IFS='|' read -r name _; do
  [ -n "$name" ] || continue
  f="$HOOKS/$name.sh"
  if [ ! -f "$f" ]; then no "$name.sh exists" "$f"; continue; fi

  expect_eq "$name carries the loader's stub byte for byte, directly under its WANT line" \
    "$(cat "$BLOCK")" "$(extract_block "$f")"

  wl=$(want_line "$f")
  case "$wl" in
    BIONIC_LIB_WANT=\"*\") ok "$name declares BIONIC_LIB_WANT" ;;
    *) no "$name declares BIONIC_LIB_WANT" "read: [$wl]" ;;
  esac

  # Every wanted basename is sourced out of $BIONIC_LIB and nothing unwanted is: the loader never checked one.
  wants=$(printf '%s' "$wl" | sed -e 's/^BIONIC_LIB_WANT="//' -e 's/"$//')
  sourced=$(grep -oE '^\. "\$BIONIC_LIB/[a-z.-]+\.sh"' "$f" | sed -E 's|^\. "\$BIONIC_LIB/||; s|"$||' | sort | tr '\n' ' ' | sed 's/ $//')
  expect_eq "$name sources exactly the libraries it wants" \
    "$(printf '%s' "$wants" | tr ' ' '\n' | sort | tr '\n' ' ' | sed 's/ $//')" "$sourced"
done <<EOF
$ADOPTED
EOF

REC_WANT="$(want_line "$HOOKS/execution-recorder.sh")"
expect_contains "execution-recorder wants roster.sh, the close predicate's library (T20)" \
  " roster.sh" " ${REC_WANT#BIONIC_LIB_WANT=\"}"

section "2 — one root: no hook restates the walk"
STRAGGLERS=$(grep -ln '^resolve_project_root()' "$HOOKS"/*.sh 2>/dev/null | xargs -n1 basename 2>/dev/null | sort | tr '\n' ' ' | sed 's/ $//')
expect_eq "no hook still defines a private resolve_project_root (POKER landed the poker on the spine)" \
  "" "$STRAGGLERS"

# Each hook gets its root from something shared; a hook restating the walk is caught by tests/cross-gate-agreement.test.sh
# §CTX. ONE LINE: the membership test is a `case` glob on `" $name "`.
CTX_CALLERS=" bash-walls canonical-sdlc-governing-skill dispatch-preflight execution-recorder permission-answer session-start stop "
while IFS='|' read -r name class scoped; do
  [ -n "$name" ] || continue
  f="$HOOKS/$name.sh"
  [ -f "$f" ] || continue
  case "$CTX_CALLERS" in
    *" $name "*)
      if grep -q '^bionic_context' "$f"; then
        ok "$name resolves its root through the library (bionic_context)"
      else
        no "$name resolves its root through the library (bionic_context)" "no bionic_context call in $f"
      fi
      continue ;;
  esac
  # `project_root_or_refuse` wraps `project_root`; it is accepted only as the command a substitution runs.
  if grep -qE '="?\$\(project_root(_or_refuse)? |=\$\(project_root$|project_root "' "$f"; then
    ok "$name resolves its root through the library"
  else
    no "$name resolves its root through the library" "no project_root call in $f"
  fi
done <<EOF
$ADOPTED
EOF

section "3 — one session id: every reader asks the library"
# The env value is primary and the payload a witness: every hook that derives a session id calls `session_id`, and the
# payload read is its ARGUMENT. The fifteen preamble hooks reach it through `bionic_context`; a hook asking for neither fails.
SID_VIA_LIB='bash-walls
canonical-sdlc-governing-skill dispatch-preflight execution-recorder
stop session-start permission-answer'
SID_DIRECT='preflight-probe stop-orders session-sweeper stop-check engage'
for name in $SID_VIA_LIB; do
  f="$HOOKS/$name.sh"
  [ -f "$f" ] || { no "$name.sh exists" "$f"; continue; }
  if grep -q '^bionic_context' "$f"; then
    ok "$name takes its session id from the library, through bionic_context"
  else
    no "$name takes its session id from the library, through bionic_context" "no bionic_context call in $f"
  fi
done
for name in $SID_DIRECT; do
  f="$HOOKS/$name.sh"
  [ -f "$f" ] || { no "$name.sh exists" "$f"; continue; }
  if grep -q 'session_id "' "$f"; then
    ok "$name takes its session id from the library"
  else
    no "$name takes its session id from the library" "no session_id call in $f"
  fi
done

# The list is complete, not just each member correct: the roster is DERIVED from the tree and compared byte for byte, on
# both sides of the split, so neither half can quietly gain a member.
SID_ACTUAL=$(grep -l 'session_id "' "$HOOKS"/*.sh 2>/dev/null \
  | xargs -n1 basename 2>/dev/null | sed 's/\.sh$//' | sort | tr '\n' ' ' | sed 's/ $//')
SID_DIRECT_EXPECTED=$(printf '%s\n' $SID_DIRECT | sort | tr '\n' ' ' | sed 's/ $//')
expect_eq "the direct session-id reader roster names every hook that calls session_id, and no other" \
  "$SID_DIRECT_EXPECTED" "$SID_ACTUAL"
SID_CTX_ACTUAL=$(grep -l '^bionic_context' "$HOOKS"/*.sh 2>/dev/null \
  | xargs -n1 basename 2>/dev/null | sed 's/\.sh$//' | sort | tr '\n' ' ' | sed 's/ $//')
SID_CTX_EXPECTED=$(printf '%s\n' $SID_VIA_LIB | sort | tr '\n' ' ' | sed 's/ $//')
expect_eq "…and the via-the-library roster names every hook that calls bionic_context, and no other" \
  "$SID_CTX_EXPECTED" "$SID_CTX_ACTUAL"

section "4 — one run predicate: no hook restates it, the run-scoped ones call it"
HS_CARRIERS=$(grep -ln '^has_sdlc_state()' "$HOOKS"/*.sh 2>/dev/null | xargs -n1 basename 2>/dev/null | sort | tr '\n' ' ' | sed 's/ $//')
expect_eq "NO hook defines has_sdlc_state any more — the family is gone, not shrunk" \
  "" "$HS_CARRIERS"
if grep -q 'session_run "' "$HOOKS/session-poker.sh" 2>/dev/null; then
  ok "…and the tick asks lib/run.sh:session_run whose run this session is in"
else
  no "…and the tick asks lib/run.sh:session_run whose run this session is in" \
     "no session_run call in $HOOKS/session-poker.sh"
fi
if grep -q 'active_plan "' "$HOOKS/session-poker.sh" 2>/dev/null; then
  ok "…and still reaches active_plan for the unbound-and-closed arm DISARM needs"
else
  no "…and still reaches active_plan for the unbound-and-closed arm DISARM needs" \
     "no active_plan call in $HOOKS/session-poker.sh"
fi

# The third column's predicate is `session_run` (per session), not `active_run` (one answer per repository). The `no` rows
# are strict: a hook that is not run-scoped calls NEITHER reader, except one function admitted by name where no verb is
# gated on the answer (stop-orders' stopped_row_back finds the row a stopped agent held).
HA_ADMIT="stop-orders:stopped_row_back"
ha_text() {  # <hook name> <file> -> the hook's text less the one function the roster admits for it
  awk -v fn="$(printf '%s\n' $HA_ADMIT | sed -n "s/^$1://p")" 'fn != "" && index($0, fn "() {") == 1 { skip = 1 } !skip { print } skip && /^}/ { skip = 0 }' "$2"
}
while IFS='|' read -r name class scoped; do
  [ -n "$name" ] || continue
  f="$HOOKS/$name.sh"
  [ -f "$f" ] || continue
  # A preamble hook takes the verdict from `bionic_context`, so the proxy for "run-scoped" is a read of BIONIC_RUN_WORD
  # or BIONIC_RUN_PLAN; for a hook outside the preamble it is the call itself.
  if grep -qE 'session_run "|BIONIC_RUN_WORD|BIONIC_RUN_PLAN' "$f"; then found=yes; else found=no; fi
  if ha_text "$name" "$f" | grep -qE 'active_run "|session_run "|BIONIC_RUN_WORD|BIONIC_RUN_PLAN'; then found_any=yes; else found_any=no; fi
  case "$scoped" in
    yes) expect_eq "$name gates on the session-keyed run verdict" "yes" "$found" ;;
    no)  expect_eq "$name is NOT run-scoped and reads neither run predicate" "no" "$found_any" ;;
  esac
done <<EOF
$ADOPTED
EOF
{ cat "$HOOKS/stop-orders.sh"; printf '%s\n' 'second_fn() {' '  r="$(session_run "$a" "$b")"' '}'; } > "$SANDBOX/so-planted.sh"
expect_eq "stop-orders: the admitted function asks the session's run, and a second function that asks it is still read" "yes yes" \
  "$(awk '/^stopped_row_back\(\)/,/^}/' "$HOOKS/stop-orders.sh" | grep -qE 'session_run "' && echo yes || echo no) $(ha_text stop-orders "$SANDBOX/so-planted.sh" | grep -qE 'session_run "' && echo yes || echo no)"

# The one surviving `active_run` caller is the evidence gate's unbound-arm fallback (lib/walls.sh); a second hook shows here.
AR_LIBDIR="$HOOKS/../payload/scripts/lib"
[ -d "$AR_LIBDIR" ] || AR_LIBDIR="$HOOKS/../scripts/lib"
# lib/run.sh is the owner, not a caller; counting its definition site would make both pins unfalsifiable.
AR_CALLERS=$(grep -l 'active_run "' "$HOOKS"/*.sh "$AR_LIBDIR"/*.sh 2>/dev/null \
  | grep -v '/run\.sh$' \
  | xargs -n1 basename 2>/dev/null | sed 's/\.sh$//' | sort | tr '\n' ' ' | sed 's/ $//')
expect_eq "the evidence gate's AC-3 fallback arm is the ONLY caller of active_run, wherever it lives" \
  "walls" "$AR_CALLERS"

# The same pin for `active_plan`: two named callers (the evidence gate's fallback, the tick's `none` arm).
AP_CALLERS=$(grep -l 'active_plan "' "$HOOKS"/*.sh "$AR_LIBDIR"/*.sh 2>/dev/null \
  | grep -v '/run\.sh$' \
  | xargs -n1 basename 2>/dev/null | sed 's/\.sh$//' | sort | tr '\n' ' ' | sed 's/ $//')
expect_eq "active_plan has exactly TWO callers, and both are named exceptions" \
  "session-poker walls" "$AP_CALLERS"

expect_eq "engage reads the binding FIELD (session_plan), which is what the writer needs" "yes" \
  "$(grep -q 'session_plan "' "$HOOKS/engage.sh" && echo yes || echo no)"
expect_eq "…and asks for no run VERDICT: neither session_run nor active_run" "no" \
  "$(grep -qE 'session_run "|active_run "' "$HOOKS/engage.sh" && echo yes || echo no)"

section "5b — the artifact wall is armed by the PROJECT, not by the run (ADOPT/5)"
# canonical-sdlc-governing-skill gates the frontmatter contract on a canonical-sdlc artifact, and the artifact that
# CREATES a run is gated while `active_run` is false, so it is armed by the project instead: an open run, a `.bionic/`
# tree at the root, a target path inside one, or content declaring `canonical_sdlc_version`.
SID="ad0pt111-2222-3333-4444-555555555555"

# mk_root <name> <state> -> a project root; none: no .bionic anywhere above it; open: a run at Step 4 (a page at 15, its log)
mk_root() {
  # Two statements, not one: `local a="$1" b="$SANDBOX/x/$a"` expands before assigning, so $a is empty.
  local name="$1" state="$2"
  local root="$SANDBOX/roots/$name"
  mkdir -p "$root"
  # `none` stays unengaged: the engagement marker lives in `.bionic/tmp`.
  [ "$state" = "none" ] && { printf '%s' "$root"; return 0; }
  mkdir -p "$root/.bionic/docs/plans/epic-99" "$root/.bionic/tmp"
  # ENGAGED: every hook asks whether the session invoked canonical-sdlc first, so without the marker every silence below
  # would hold for the wrong reason.
  : > "$root/.bionic/tmp/engaged-$SID.state"
  plan_fixture "$root/.bionic/docs/plans/epic-99/wave-01.plan.md" wave >/dev/null
  printf '%s' "$root"
}

# seed_hook <hook> <root> — the preconditions each hook's relevance hoist needs before its run gate is reachable.
seed_hook() {  # <hook> <root>
  local hook="$1" root="$2" ts
  # Engagement is planted here, not in mk_root, so the `none` fixture keeps its meaning.
  mkdir -p "$root/.bionic/tmp" 2>/dev/null || true
  : > "$root/.bionic/tmp/engaged-$SID.state"
  case "$hook" in
    stop|stop@TaskStop|execution-recorder|bash-walls)
      {
        roster_header
        roster_row_fixture status=intended session="$SID" name=w1-impl agent_id= \
          launched_at=2026-08-05T00:00:00Z model= \
          deliverable="$root/.bionic/docs/record/never.md" duration='30 minutes' \
          tool_use_id=toolu_ADOPT1
        roster_row_fixture status=identified session="$SID" name=w1-impl \
          agent_id=aw1impl-1111111111111111 launched_at=2026-08-05T00:00:00Z model= \
          deliverable="$root/.bionic/docs/record/never.md" duration='30 minutes' \
          tool_use_id=toolu_ADOPT1
      } > "$root/.bionic/tmp/roster-$SID.state"
      ;;
    stop2)
      printf 'poker-interval: 1s\n' > "$root/.bionic/config.yaml"
      printf 'patrol-stamp/v1|at=2026-08-27T00:00:00Z|session=%s|verb=arm\n' "$SID" \
        > "$root/.bionic/tmp/patrol-$SID.state"
      ts="$(date -v-600S +%Y%m%d%H%M.%S 2>/dev/null || date -d "-600 seconds" +%Y%m%d%H%M.%S)"
      touch -t "$ts" "$root/.bionic/tmp/patrol-$SID.state"
      ;;
  esac
  if [ "$hook" = "stop" ]; then
    printf 'poker-interval: 1s\n' > "$root/.bionic/config.yaml"
    printf 'patrol-stamp/v1|at=2026-08-27T00:00:00Z|session=%s|verb=arm\n' "$SID" \
      > "$root/.bionic/tmp/patrol-$SID.state"
    ts="$(date -v-600S +%Y%m%d%H%M.%S 2>/dev/null || date -d "-600 seconds" +%Y%m%d%H%M.%S)"
    touch -t "$ts" "$root/.bionic/tmp/patrol-$SID.state"
  fi
}

# drive <hook> <payload-json> [extra-env...] -> DRV_ST / DRV_OUT / DRV_ERR
drive() {
  local hook="$1" payload="$2"; shift 2
  DRV_OUT=$(printf '%s' "$payload" | env HOME="$SANDBOX/home" \
      BIONIC_PLUGINS_DIR="$SANDBOX/plugins" CLAUDE_CODE_SESSION_ID="$SID" \
      "$@" bash "$HOOKS/$hook.sh" 2>"$SANDBOX/.err")
  DRV_ST=$?
  DRV_ERR=$(cat "$SANDBOX/.err")
  return 0
}

mkdir -p "$SANDBOX/home" "$SANDBOX/plugins"

TICK_TR="$SANDBOX/tick.jsonl"
printf '%s\n' \
  "{\"type\":\"user\",\"message\":{\"role\":\"user\",\"content\":\"bionic-patrol session=${SID:0:8} — Patrol tick. Run: bash hooks/session-poker.sh tick\"}}" \
  '{"type":"assistant","message":{"role":"assistant","content":[{"type":"tool_use","name":"Read","input":{"file_path":"/x"}}],"usage":{"input_tokens":1000}}}' \
  > "$TICK_TR"

# payload_for <hook> <cwd> -> the smallest payload that reaches that hook's work
payload_for() {
  local hook="$1" cwd="$2"
  case "$hook" in
    bash-walls)
      # The evidence gate's payload: a commit is the one Bash command exactly one of the five walls answers.
      jq -n --arg s "$SID" --arg c "$cwd" '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"Bash",tool_input:{command:"git commit -m wip"}}' ;;
    stop@TaskStop)
      jq -n --arg s "$SID" --arg c "$cwd" '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"TaskStop",tool_input:{task_id:"w1-impl"}}' ;;
    execution-recorder)
      jq -n --arg s "$SID" --arg c "$cwd" --arg t "$TICK_TR" \
        '{session_id:$s, transcript_path:$t, cwd:$c,
          hook_event_name:"PostToolUse", tool_name:"Agent",
          tool_input:{description:"a dispatch", prompt:"go", subagent_type:"implementor",
                      run_in_background:true, name:"w1-impl"},
          tool_response:{isAsync:true, status:"async_launched",
                         agentId:"aw1impl-1111111111111111", description:"a dispatch",
                         resolvedModel:"claude-sonnet-5", prompt:"go"},
          tool_use_id:"toolu_ADOPT1", duration_ms:6}' ;;
    stop)
      jq -n --arg s "$SID" --arg c "$cwd" --arg t "$TICK_TR" '{session_id:$s,cwd:$c,transcript_path:$t,hook_event_name:"Stop",stop_hook_active:false,background_tasks:[]}' ;;
    dispatch-preflight)
      jq -n --arg s "$SID" --arg c "$cwd" '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"Agent",tool_input:{description:"d",subagent_type:"implementor",prompt:"Do the thing.\nExpected artifact: '"$cwd"'/.bionic/docs/record/x.md\n"}}' ;;
    canonical-sdlc-governing-skill)
      jq -n --arg s "$SID" --arg c "$cwd" --arg p "$cwd/.bionic/docs/plans/epic-99/wave-01.plan.md" '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"Write",tool_input:{file_path:$p,content:"x"}}' ;;
    session-start)
      jq -n --arg s "$SID" --arg c "$cwd" '{session_id:$s,cwd:$c,hook_event_name:"SessionStart",source:"startup"}' ;;
    permission-answer)
      jq -n --arg s "$SID" --arg c "$cwd" '{session_id:$s,cwd:$c,permission_mode:"bypassPermissions",hook_event_name:"PermissionRequest",tool_name:"Bash",tool_input:{command:"rm -f $TR"},permission_suggestions:[]}' ;;
  esac
}

GS_UNRELATED="$SANDBOX/roots/gs-unrelated"
mkdir -p "$GS_UNRELATED/docs/plans" "$GS_UNRELATED/.bionic/tmp"
: > "$GS_UNRELATED/.bionic/tmp/engaged-$SID.state"
drive canonical-sdlc-governing-skill "$(jq -n --arg s "$SID" --arg c "$GS_UNRELATED" \
  --arg p "$GS_UNRELATED/docs/plans/deploy.plan.md" \
  '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"Write",
    tool_input:{file_path:$p,content:"# deploy steps\n"}}')"
expect_eq "a .plan.md claiming nothing, in a project with no .bionic -> exit 0" "0" "$DRV_ST"
expect_empty "…and nothing on stdout" "$DRV_OUT"
expect_empty "…and nothing on stderr" "$DRV_ERR"

drive canonical-sdlc-governing-skill "$(jq -n --arg s "$SID" --arg c "$GS_UNRELATED" \
  --arg p "$GS_UNRELATED/docs/plans/deploy.plan.md" \
  '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"Write",
    tool_input:{file_path:$p,content:"---\ncanonical_sdlc_version: 14\n---\n\n# deploy\n"}}')"
expect_eq "…but the same write DECLARING canonical_sdlc_version is refused as misplaced" "2" "$DRV_ST"

GS_FIRST=$(mk_root gs-first none)
mkdir -p "$GS_FIRST/.bionic/tmp"
: > "$GS_FIRST/.bionic/tmp/engaged-$SID.state"
drive canonical-sdlc-governing-skill "$(jq -n --arg s "$SID" --arg c "$GS_FIRST" \
  --arg p "$GS_FIRST/.bionic/docs/plans/epic-01/wave-01.plan.md" \
  '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"Write",
    tool_input:{file_path:$p,content:"# a plan with no frontmatter at all\n"}}')"
expect_eq "a project's FIRST artifact, written into .bionic before any run exists, is gated" \
  "2" "$DRV_ST"

section "5d — ONE session-id guard: a malformed or empty key silences all seven, and the stop of an agent (REQ-1h, AC-1h.2)"
# One session-key shape guard serves all fifteen preamble hooks, asserted by DRIVING them. The fixture is the strongest:
# an OPEN run, every precondition seeded, the marker present, so the session key is the only thing wrong. STDOUT, not
# stderr: session-start deliberately does not suppress lib/session.sh's diagnostic; what must be uniform is that no hook ACTS.

# `stop@TaskStop` is hooks/stop.sh driven by the orchestrator's stop of an agent.
GUARD_FIFTEEN='bash-walls
canonical-sdlc-governing-skill dispatch-preflight execution-recorder
stop session-start stop@TaskStop permission-answer'

# drive_sid <hook> <root> <env-sid> <payload-sid> -> GS_ST / GS_OUT / GS_ERR; the channels are driven SEPARATELY because
# the library prefers the environment and treats the payload as a witness.
drive_sid() {
  local hook="$1" root="$2" esid="$3" psid="$4" pay
  pay=$(payload_for "$hook" "$root" | jq --arg s "$psid" '.session_id=$s')
  GS_OUT=$(printf '%s' "$pay" | env HOME="$SANDBOX/home" \
      BIONIC_PLUGINS_DIR="$SANDBOX/plugins" CLAUDE_CODE_SESSION_ID="$esid" \
      bash "$HOOKS/${hook%@*}.sh" 2>"$SANDBOX/.gerr")
  GS_ST=$?
  GS_ERR=$(cat "$SANDBOX/.gerr")
  return 0
}

# sidguard_fixture <hook> <name> -> a seeded OPEN-run root for §5d; session-start speaks only to a bystander, so its
# fixture is an open run this session has NOT engaged.
sidguard_fixture() {
  local hook="$1" root
  root=$(mk_root "$2" open)
  seed_hook "$hook" "$root"
  [ "$hook" = "session-start" ] && rm -f "$root/.bionic/tmp/engaged-$SID.state"
  printf '%s' "$root"
}

# Session-start's one standing decision line is printed above every exit, so a bad key leaves it as its whole stdout.
SIDGUARD_STANDING='bionic: any decision or choice between approaches you put to the user goes through the bionic:decision skill — invoke it.'

for hook in $GUARD_FIFTEEN; do
  # The control first: the same payload with a WELL-FORMED key must do something, or the silences below mean nothing.
  r_ok=$(sidguard_fixture "$hook" "sidguard-$hook-ok")
  drive_sid "$hook" "$r_ok" "$SID" "$SID"
  ctl_wrote=""
  [ -n "$(ls -A "$r_ok/.bionic/tmp" 2>/dev/null | /usr/bin/grep -v '^patrol-\|^roster-\|^engaged-' || true)" ] && ctl_wrote="state"
  /usr/bin/grep -q 'status=identified\|status=confirmed\|landing-swept' "$r_ok/.bionic/tmp/roster-$SID.state" 2>/dev/null && ctl_wrote="roster"
  if [ "$GS_ST" -ne 0 ] || [ -n "$GS_OUT" ] || [ -n "$GS_ERR" ] || [ -n "$ctl_wrote" ]; then
    ok "$hook: control — a well-formed key over this fixture is NOT silent"
  else
    no "$hook: control — a well-formed key over this fixture is NOT silent" \
       "exit $GS_ST, no output, no state — the two guard rows below prove nothing"
  fi

  # Malformed: `bad/../id` interpolated into a state path addresses a file outside the state directory.
  r_bad=$(sidguard_fixture "$hook" "sidguard-$hook-bad")
  drive_sid "$hook" "$r_bad" 'bad/../id' 'bad/../id'
  expect_eq "$hook: a malformed session id -> exit 0" "0" "$GS_ST"

  # Empty: no key in either channel.
  r_empty=$(sidguard_fixture "$hook" "sidguard-$hook-empty")
  drive_sid "$hook" "$r_empty" '' ''
  expect_eq "$hook: an empty session id -> exit 0" "0" "$GS_ST"
done

# The stop of an agent's SECOND key: a hook reading its session key twice (a resolved value for the guard, a raw payload
# read for the roster filename) would build the roster path from a malformed value, so it is driven alone.
SG_DIV=$(sidguard_fixture stop@TaskStop "sidguard-stopguard-divergent")
drive_sid stop@TaskStop "$SG_DIV" "$SID" 'bad/../id'
expect_absent "the stop of an agent: a malformed PAYLOAD key never reaches a path it builds" \
  "bad/../id" "$GS_OUT$GS_ERR"
expect_eq "the stop of an agent: …and the traversed key addressed no file" "no" \
  "$([ -e "$SG_DIV/.bionic/tmp/id.state" ] && echo yes || echo no)"
# The static half closes it: no raw read, so the divergence has nowhere to enter.

finish
