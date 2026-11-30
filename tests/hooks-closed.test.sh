#!/bin/bash
# tests/hooks-closed.test.sh — §CLOSED: a hook with no library exits 2 and says so. §OPEN: an advisory hook steps aside.
# §REPAIR: the Bash wall admits the four repair commands. §STUB-WHOLE: the loader's stub is equal in all fourteen hooks.
# §NOTHING: given no input, input that is not JSON, or no jq, a wall refuses an engaged session and passes any other.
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

finish
