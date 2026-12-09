#!/bin/bash
# tests/hooks-closed.test.sh — §CLOSED: a hook with no library exits 2 and says so. §OPEN: an advisory hook steps aside.
# §REPAIR: the Bash wall admits the four repair commands. §STUB-WHOLE: the loader's stub is equal in all fourteen hooks.
# §NOTHING: given no input, input that is not JSON, or no jq, a wall refuses an engaged session and passes any other.
# §5d: a malformed or empty session id leaves every preamble hook at exit 0 over an open run.
# HOME and BIONIC_PLUGINS_DIR are sandboxed so no healing candidate exists.
set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

S="$(cd "$(mktemp -d)" && pwd -P)"; mkdir -p "$S/hooks" "$S/home" "$S/plugins" "$S/nojq"
hc() {  # <hook file> <event> <tool> <stop_hook_active: true|false|null|raw> [PATH] -> exit status
  { if [ "$4" = raw ]; then printf 'not json'; else jq -nc --arg d "$S" --arg e "$2" --arg t "$3" --argjson a "$4" \
      '{session_id:"hc",cwd:$d,hook_event_name:$e,tool_name:$t,tool_input:{command:"ls",file_path:"\($d)/x.md"},
        agent_id:"a1",stop_hook_active:$a} | if $a == null then del(.stop_hook_active) else . end'; fi; } \
    | (cd "$S" && env HOME="$S/home" BIONIC_PLUGINS_DIR="$S/plugins" CLAUDE_PROJECT_DIR= CLAUDE_CODE_SESSION_ID=hc \
        PATH="${5:-$PATH}" /bin/bash "$1" >/dev/null 2>"$S/err"); echo $?
}

section "CLOSED"
while read -r h ev tool _; do
  cp "$BIONIC_HOOKS_DIR/$h.sh" "$S/hooks/"
  expect_eq "$h on $ev, no library: exit 2" 2 "$(hc "$S/hooks/$h.sh" "$ev" "$tool" false)"
  expect_contains "$h on $ev, no library: it says it cannot load" "cannot load the bionic library" "$(cat "$S/err")"
  expect_eq "$h on $ev, library present, quiet payload: exit 0" 0 "$(hc "$BIONIC_HOOKS_DIR/$h.sh" "$ev" "$tool" false)"
done <<'EOF'
bash-walls PreToolUse Bash
dispatch-preflight PreToolUse Agent
canonical-sdlc-governing-skill PreToolUse Write
permission-answer PermissionRequest Bash  exit 2 is not honoured on this event: the dialog shows
stop Stop -
stop SubagentStop -
EOF
hc "$S/hooks/stop.sh" Stop - false >/dev/null
expect_eq "stop on Stop, no library: the person's line, whole, on the person's stream" \
  "bionic: load refused — stop cannot load the bionic library (run /bionic:doctor)" "$(cat "$S/err")"
for ev in Stop SubagentStop; do
  for a in true null raw; do expect_eq "stop on $ev, no library, stop_hook_active $a: the turn ends" 0 "$(hc "$S/hooks/stop.sh" "$ev" - "$a")"; done
  expect_eq "stop on $ev, no library, no jq: the turn ends" 0 "$(hc "$S/hooks/stop.sh" "$ev" - false "$S/nojq")"
done


# ha <hook file> <payload> [args...] -> exit status; stdout in $S/out, stderr in $S/err
ha() {
  local f="$1" p="$2"; shift 2
  printf '%s' "$p" | (cd "$S" && env HOME="$S/home" BIONIC_PLUGINS_DIR="$S/plugins" CLAUDE_PROJECT_DIR= CLAUDE_CODE_SESSION_ID=hc \
    /bin/bash "$f" "$@" >"$S/out" 2>"$S/err"); echo $?
}
section "STUB-WHOLE"
# The stub is a copy by design: it must find the library before any library exists.
PIN="$( . "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/loader.sh" && bionic_loader_pin)"
NPIN="$(printf '%s\n' "$PIN" | wc -l | tr -d ' ')"
expect_contains "the stub's line that sources the loader is read" '. "$_bl_l"; bionic_load' "$PIN"
expect_nonempty "the pin is a block of lines" "$PIN"
stub_under() { awk -v n="$NPIN" 'f && c < n { print; c++ } /^BIONIC_LIB_WANT=/ && !f { f = 1 }' "$1"; }
HOOKS_WITH_STUB="$(cd "$BIONIC_HOOKS_DIR" && /usr/bin/grep -lE '^BIONIC_LIB_WANT=' ./*.sh | sed 's|^\./||' | sort)"
expect_eq "fourteen hooks carry a WANT line" 14 "$(printf '%s\n' "$HOOKS_WITH_STUB" | /usr/bin/grep -c .)"
while IFS= read -r h; do
  expect_eq "$h holds the whole stub under its WANT line" "$PIN" "$(stub_under "$BIONIC_HOOKS_DIR/$h")"
done <<EOF2
$HOOKS_WITH_STUB
EOF2
awk -v n="$NPIN" 'f && c < n { c++; if (c == 6) $0 = $0 " " } { print } /^BIONIC_LIB_WANT=/ && !f { f = 1 }' \
  "$BIONIC_HOOKS_DIR/session-poker.sh" > "$S/hooks/poker-mutant.sh"
expect_nonempty "the mutant stub reads out of the copy" "$(stub_under "$S/hooks/poker-mutant.sh")"
expect_ne "…and its stub no longer matches the pin (the pin can go red)" "$PIN" "$(stub_under "$S/hooks/poker-mutant.sh")"

section "OPEN"
while IFS='|' read -r h p a; do
  cp "$BIONIC_HOOKS_DIR/$h.sh" "$S/hooks/"
  # shellcheck disable=SC2086
  expect_eq "$h, no library: exit 0" 0 "$(ha "$S/hooks/$h.sh" "$p" $a)"
  expect_contains "$h, no library: it says it steps aside" "$h: library " "$(cat "$S/err")"
  expect_eq "$h, no library: nothing on stdout" "" "$(cat "$S/out")"
done <<EOF
engage|{"session_id":"hc","cwd":"$S","hook_event_name":"UserPromptExpansion","command_name":"canonical-sdlc"}|
execution-recorder|{"session_id":"hc","cwd":"$S","hook_event_name":"SubagentStart","agent_id":"a1","agent_type":"x"}|
preflight-probe||
session-poker||adopt
session-start|{"session_id":"hc","cwd":"$S","hook_event_name":"SessionStart","source":"startup"}|
session-sweeper||verdict
stop-check||no-such-agent
stop-orders||stopped no-such-agent
watch|{"session_id":"hc","cwd":"$S","hook_event_name":"Stop","stop_hook_active":false}|
EOF

section "REPAIR"
cp "$BIONIC_HOOKS_DIR/bash-walls.sh" "$S/hooks/"
bw() { ha "$1" "$(jq -nc --arg d "$S" --arg c "$2" '{session_id:"hc",cwd:$d,hook_event_name:"PreToolUse",tool_name:"Bash",tool_input:{command:$c}}')"; }
for c in "claude plugin update bionic@bionic" "claude plugin install bionic@bionic" "bash $S/scripts/doctor.sh" "bash $S/scripts/setup.sh"; do
  expect_eq "bash-walls, no library: '$c' passes" 0 "$(bw "$S/hooks/bash-walls.sh" "$c")"
  expect_eq "…in silence" "" "$(cat "$S/err")"
done
expect_eq "bash-walls, no library: a repair with a push chained after it is refused" 2 "$(bw "$S/hooks/bash-walls.sh" "bash $S/scripts/doctor.sh; git push origin main")"
mkdir -p "$S/lo/hooks" "$S/lo/scripts/lib"; cp "$BIONIC_HOOKS_DIR/bash-walls.sh" "$S/lo/hooks/"; cp "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/loader.sh" "$S/lo/scripts/lib/"
NAMED="$(BIONIC_WALL_VERBOSE=1 bw "$S/lo/hooks/bash-walls.sh" ls >/dev/null; sed -n 's/^    \(.*[a-z]\)$/\1/p' "$S/err")"
expect_eq "bash-walls, loader alone: the verbose refusal names four commands" 4 "$(printf '%s\n' "$NAMED" | grep -c .)"
while IFS= read -r c; do expect_eq "…and '$c', as named, passes" 0 "$(bw "$S/lo/hooks/bash-walls.sh" "$c")"; done <<EOF
$NAMED
EOF

section "NOTHING"
# The session id comes from the environment alone; `hn` is engaged in $S/eng, `hc` is not.
mkdir -p "$S/eng/.bionic/tmp" "$S/nj"; : > "$S/eng/.bionic/tmp/engaged-hn.state"
# A PATH of every system program but jq, since /usr/bin holds jq on this platform.
ln -s /bin/* "$S/nj/" 2>/dev/null; ln -s /usr/bin/* "$S/nj/" 2>/dev/null; rm -f "$S/nj/jq"
expect_false "the PATH without jq finds no jq" env PATH="$S/nj" /bin/bash -c 'command -v jq'
expect_true "…and finds git" env PATH="$S/nj" /bin/bash -c 'command -v git'
hn() {  # <hook> <sid> <payload> [PATH] -> exit status; stderr in $S/err
  printf '%s' "$3" | (cd "$S/eng" && env HOME="$S/home" BIONIC_PLUGINS_DIR="$S/plugins" CLAUDE_PROJECT_DIR= \
    CLAUDE_CODE_SESSION_ID="$2" PATH="${4:-$PATH}" /bin/bash "$BIONIC_HOOKS_DIR/$1.sh" >/dev/null 2>"$S/err"); echo $?
}
while read -r h ev tool; do
  for p in '' 'not json {'; do
    expect_eq "$h, engaged, payload '$p': exit 2" 2 "$(hn "$h" hn "$p")"
    expect_contains "$h, engaged, payload '$p': it says it had nothing to read" "nothing to read" "$(cat "$S/err")"
    expect_eq "$h, unengaged, payload '$p': exit 0" 0 "$(hn "$h" hc "$p")"
    expect_eq "…in silence" "" "$(cat "$S/err")"
  done
  for sid in hn hc; do
    p="$(jq -nc --arg s "$sid" --arg d "$S/eng" --arg e "$ev" --arg t "$tool" '{session_id:$s,cwd:$d,hook_event_name:$e,
      tool_name:$t,tool_input:{command:"git push origin main",file_path:"\($d)/x.md",prompt:"x"},stop_hook_active:false}')"
    if [ "$sid" = hn ]; then
      expect_eq "$h, engaged, no jq: exit 2" 2 "$(hn "$h" "$sid" "$p" "$S/nj")"
      expect_contains "$h, engaged, no jq: it names jq" "jq" "$(cat "$S/err")"
    else
      expect_eq "$h, unengaged, no jq: exit 0" 0 "$(hn "$h" "$sid" "$p" "$S/nj")"
      expect_eq "…in silence" "" "$(cat "$S/err")"
    fi
  done
done <<'EOF'
bash-walls PreToolUse Bash
stop Stop -
dispatch-preflight PreToolUse Agent
canonical-sdlc-governing-skill PreToolUse Write
EOF
p="{\"session_id\":\"hn\",\"cwd\":\"$S/eng\",\"tool_input\":{\"command\":\"git push origin main\"}}"
expect_eq "bash-walls, no jq, no session in the environment, run outside the project: the payload's engaged session is refused" 2 \
  "$(printf '%s' "$p" | (cd "$S" && env HOME="$S/home" BIONIC_PLUGINS_DIR="$S/plugins" CLAUDE_PROJECT_DIR= CLAUDE_CODE_SESSION_ID= \
    PATH="$S/nj" /bin/bash "$BIONIC_HOOKS_DIR/bash-walls.sh" >/dev/null 2>&1); echo $?)"
mkdir -p "$S/plain"
expect_eq "bash-walls, no jq, the project variable a folder in no project, the payload's cwd engaged (engage.sh --root): refused" 2 \
  "$(printf '%s' "$p" | (cd "$S" && env HOME="$S/home" BIONIC_PLUGINS_DIR="$S/plugins" CLAUDE_PROJECT_DIR="$S/plain" \
    CLAUDE_CODE_SESSION_ID=hn PATH="$S/nj" /bin/bash "$BIONIC_HOOKS_DIR/bash-walls.sh" >/dev/null 2>&1); echo $?)"
HC_WALK="$( HOME="$S/home"; . "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/context.sh" || exit 1
  for d in "$S/eng" "$S/plain"; do _bionic_walk "$d"; r="${_BIONIC_ROOT_REPORT%$'\n'}"; printf '%s|%s ' "$_BIONIC_ROOT_ANSWER" "${r##*$'\t'}"; done )"
expect_eq "the walk kept for one directory is not handed to the next: each gets its own root and tag" \
  "$S/eng|chosen $S/plain|cwd-fallback " "$HC_WALK"
expect_eq "stop, engaged, no jq, a re-entered stop: the turn ends" 0 \
  "$(hn stop hn '{"session_id":"hn","hook_event_name":"Stop","stop_hook_active":true}' "$S/nj")"

section "5d — ONE session-id guard: a malformed or empty key silences every preamble hook, and the stop of an agent"
# Each hook is driven over the strongest fixture: an OPEN run, every precondition seeded, the marker present, so the session
# key is the only thing wrong. `stop@TaskStop` is hooks/stop.sh driven by the orchestrator's stop of an agent.
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
SID="ad0pt111-2222-3333-4444-555555555555"
GUARD_HOOKS='bash-walls canonical-sdlc-governing-skill dispatch-preflight execution-recorder stop session-start stop@TaskStop permission-answer'
TICK_TR="$S/tick.jsonl"
printf '%s\n' \
  "{\"type\":\"user\",\"message\":{\"role\":\"user\",\"content\":\"bionic-patrol session=${SID:0:8} — Patrol tick. Run: bash hooks/session-poker.sh tick\"}}" \
  '{"type":"assistant","message":{"role":"assistant","content":[{"type":"tool_use","name":"Read","input":{"file_path":"/x"}}],"usage":{"input_tokens":1000}}}' \
  > "$TICK_TR"
# sidguard_fixture <hook> <name> -> an engaged root with an open run, seeded so the hook reaches its work; session-start
# speaks only to a bystander, so its root is one this session has NOT engaged.
sidguard_fixture() {
  local hook="$1" root="$S/roots/$2" ts
  mkdir -p "$root/.bionic/docs/plans/epic-99" "$root/.bionic/tmp"
  : > "$root/.bionic/tmp/engaged-$SID.state"
  plan_fixture "$root/.bionic/docs/plans/epic-99/wave-01.plan.md" wave >/dev/null
  case "$hook" in
    stop|stop@TaskStop|execution-recorder|bash-walls)
      {
        roster_header
        roster_row_fixture status=intended session="$SID" name=w1-impl agent_id= launched_at=2026-08-05T00:00:00Z model= \
          deliverable="$root/.bionic/docs/record/never.md" duration='30 minutes' tool_use_id=toolu_ADOPT1
        roster_row_fixture status=identified session="$SID" name=w1-impl agent_id=aw1impl-1111111111111111 \
          launched_at=2026-08-05T00:00:00Z model= deliverable="$root/.bionic/docs/record/never.md" duration='30 minutes' \
          tool_use_id=toolu_ADOPT1
      } > "$root/.bionic/tmp/roster-$SID.state" ;;
  esac
  if [ "$hook" = "stop" ]; then
    printf 'poker-interval: 1s\n' > "$root/.bionic/config.yaml"
    printf 'patrol-stamp/v1|at=2026-08-27T00:00:00Z|session=%s|verb=arm\n' "$SID" > "$root/.bionic/tmp/patrol-$SID.state"
    ts="$(date -v-600S +%Y%m%d%H%M.%S 2>/dev/null || date -d "-600 seconds" +%Y%m%d%H%M.%S)"
    touch -t "$ts" "$root/.bionic/tmp/patrol-$SID.state"
  fi
  [ "$hook" = "session-start" ] && rm -f "$root/.bionic/tmp/engaged-$SID.state"
  printf '%s' "$root"
}
# payload_for <hook> <cwd> -> the smallest payload that reaches that hook's work
payload_for() {
  local hook="$1" cwd="$2"
  case "$hook" in
    bash-walls)
      jq -n --arg s "$SID" --arg c "$cwd" '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"Bash",tool_input:{command:"git commit -m wip"}}' ;;
    stop@TaskStop)
      jq -n --arg s "$SID" --arg c "$cwd" '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"TaskStop",tool_input:{task_id:"w1-impl"}}' ;;
    execution-recorder)
      jq -n --arg s "$SID" --arg c "$cwd" --arg t "$TICK_TR" \
        '{session_id:$s, transcript_path:$t, cwd:$c, hook_event_name:"PostToolUse", tool_name:"Agent",
          tool_input:{description:"a dispatch", prompt:"go", subagent_type:"implementor", run_in_background:true, name:"w1-impl"},
          tool_response:{isAsync:true, status:"async_launched", agentId:"aw1impl-1111111111111111", description:"a dispatch",
                         resolvedModel:"claude-sonnet-5", prompt:"go"},
          tool_use_id:"toolu_ADOPT1", duration_ms:6}' ;;
    stop)
      jq -n --arg s "$SID" --arg c "$cwd" --arg t "$TICK_TR" '{session_id:$s,cwd:$c,transcript_path:$t,hook_event_name:"Stop",stop_hook_active:false,background_tasks:[]}' ;;
    dispatch-preflight)
      jq -n --arg s "$SID" --arg c "$cwd" '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"Agent",tool_input:{description:"d",subagent_type:"implementor",prompt:"Do the thing.\nExpected duration: 5 minutes\nExpected artifact: '"$cwd"'/.bionic/docs/record/x.md\n"}}' ;;
    canonical-sdlc-governing-skill)
      jq -n --arg s "$SID" --arg c "$cwd" --arg p "$cwd/.bionic/docs/plans/epic-99/wave-01.plan.md" '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"Write",tool_input:{file_path:$p,content:"x"}}' ;;
    session-start)
      jq -n --arg s "$SID" --arg c "$cwd" '{session_id:$s,cwd:$c,hook_event_name:"SessionStart",source:"startup"}' ;;
    permission-answer)
      jq -n --arg s "$SID" --arg c "$cwd" '{session_id:$s,cwd:$c,permission_mode:"bypassPermissions",hook_event_name:"PermissionRequest",tool_name:"Bash",tool_input:{command:"rm -f $TR"},permission_suggestions:[]}' ;;
  esac
}
# drive_sid <hook> <root> <env-sid> <payload-sid> -> GS_ST / GS_OUT / GS_ERR; the channels are driven SEPARATELY because
# the library prefers the environment and treats the payload as a witness.
drive_sid() {
  local hook="$1" root="$2" esid="$3" psid="$4" pay
  pay=$(payload_for "$hook" "$root" | jq --arg s "$psid" '.session_id=$s')
  GS_OUT=$(printf '%s' "$pay" | env HOME="$S/home" BIONIC_PLUGINS_DIR="$S/plugins" CLAUDE_CODE_SESSION_ID="$esid" \
      bash "$BIONIC_HOOKS_DIR/${hook%@*}.sh" 2>"$S/.gerr")
  GS_ST=$?
  GS_ERR=$(cat "$S/.gerr")
}
for hook in $GUARD_HOOKS; do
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
  drive_sid "$hook" "$(sidguard_fixture "$hook" "sidguard-$hook-bad")" 'bad/../id' 'bad/../id'
  expect_eq "$hook: a malformed session id -> exit 0" "0" "$GS_ST"
  drive_sid "$hook" "$(sidguard_fixture "$hook" "sidguard-$hook-empty")" '' ''
  expect_eq "$hook: an empty session id -> exit 0" "0" "$GS_ST"
done
# The stop of an agent's SECOND key: a hook reading its session key twice (a resolved value for the guard, a raw payload
# read for the roster filename) would build the roster path from a malformed value, so it is driven alone.
SG_DIV=$(sidguard_fixture stop@TaskStop "sidguard-stopguard-divergent")
drive_sid stop@TaskStop "$SG_DIV" "$SID" 'bad/../id'
expect_absent "the stop of an agent: a malformed PAYLOAD key never reaches a path it builds" "bad/../id" "$GS_OUT$GS_ERR"
expect_eq "the stop of an agent: …and the traversed key addressed no file" "no" \
  "$([ -e "$SG_DIV/.bionic/tmp/id.state" ] && echo yes || echo no)"

finish
