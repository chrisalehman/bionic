#!/bin/bash
# tests/farm-out-reminder.test.sh — hooks/farm-out-reminder.sh's wall answers on STDOUT as JSON, never exit 2.
#   tier 1  a suite/build/install-class command on the main thread DENIES (`permissionDecision = "deny"`, exit 0).
#   tier 2  a production-shaped command NUDGES with `additionalContext`, once per (session, class).
#   silence a non-Bash payload, a subagent, a session that never engaged; nothing to read refuses (exit 2).
# Hermetic: HOME and BIONIC_PLUGINS_DIR sit inside a mktemp'd sandbox; session ids and commands are synthesized.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

HOOK="${BIONIC_HOOKS_DIR}/bash-walls.sh"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/farm-out-test.XXXXXX")" && pwd -P)"
cleanup() { rm -rf "$SANDBOX"; }
trap cleanup EXIT

SID="9c8b7a65-4321-4abc-8def-0123456789ab"
SID2="1a2b3c4d-5e6f-4071-8213-445566778899"
FAKE_HOME="$SANDBOX/home"
mkdir -p "$FAKE_HOME"


mk_repo() {
  local repo="$SANDBOX/$1"
  mkdir -p "$repo/.bionic/tmp"
  [ "$2" = yes ] && : > "$repo/.bionic/tmp/engaged-$SID.state"
  printf '%s' "$repo"
}

mk_payload() {
  jq -n --arg s "$SID" --arg c "$1" --arg cmd "$2" \
        --arg t "${3:-Bash}" --arg a "${4:-}" \
    '{session_id:$s, cwd:$c, hook_event_name:"PreToolUse", tool_name:$t,
      tool_input:{command:$cmd}, tool_use_id:"toolu_01farmout"}
     + (if $a == "" then {} else {agent_type:$a} end)'
}

OUT=""; ERR=""; ST=0
EXTRA_ENV=""
# run_hook <payload> [session id] — drive the wall, capturing all three streams. The environment agrees with the
# payload (lib/session.sh takes the environment value as primary), or every silence is silence for the wrong reason.
run_hook() {
  local payload="$1" sid="${2:-$SID}"
  # shellcheck disable=SC2086  # EXTRA_ENV is this file's own space-free assignments
  OUT=$(printf '%s' "$payload" | env HOME="$FAKE_HOME" \
          BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" CLAUDE_CODE_SESSION_ID="$sid" \
          CLAUDE_PROJECT_DIR= $EXTRA_ENV bash "$HOOK" 2>"$SANDBOX/.err")
  ST=$?
  ERR=$(cat "$SANDBOX/.err")
  return 0
}

# expect_wrap_only <label> <original command> — stdout is the booking wrap alone, the shim around the original command.
expect_wrap_only() {  # <label> <command> [<options regex after --detach; default none>] [<suites; default run\.sh>]
  local _cmd _s _r="'\\''" _o="${3-} --suites ${4-run\\.sh}"
  expect_eq "$1: …no deny and no advisory beside the booking wrap" '["hookEventName","updatedInput"]' \
    "$(printf '%s' "$OUT" | jq -c '.hookSpecificOutput | keys' 2>/dev/null)"
  _cmd=$(printf '%s' "$OUT" | jq -r '.hookSpecificOutput.updatedInput.command // empty' 2>/dev/null)
  expect_regex "$1: …the updated command runs the booking shim" \
    "^bash [^ ]+/scripts/booked\\.sh( --shell [^ ]+)? --detach${_o} -- " "$_cmd"
  _s=${2//\'/$_r}
  expect_eq "$1: …around the original command, byte for byte" "'$_s'" "${_cmd#* -- }"
}

audit_file() {
  local base sum
  base=$(basename "$1" | sed 's/[^A-Za-z0-9._-]/-/g')
  sum=$(printf '%s' "$1" | cksum | cut -d' ' -f1)
  printf '%s/.claude/logs/%s-%s/sdlc-audit.md' "$FAKE_HOME" "$base" "$sum"
}

setup_section "the engaged and bystander repos"
ENGAGED="$(mk_repo engaged yes)"
PLAIN="$(mk_repo plain no)"
ok "fixtures built: $ENGAGED and $PLAIN"

section "1 — the silences, and nothing to read"

run_hook "$(mk_payload "$ENGAGED" 'bash tests/run.sh' Read)"
expect_status "1a: a non-Bash payload exits 0" 0 "$ST"
expect_empty "1a: …writing nothing to stdout" "$OUT"
expect_empty "1a: …and nothing to stderr" "$ERR"

run_hook "$(mk_payload "$ENGAGED" 'bash tests/run.sh' Bash implementor)"
expect_status "1b: a subagent payload exits 0" 0 "$ST"
expect_wrap_only "1b" 'bash tests/run.sh'
expect_empty "1b: …and nothing to stderr" "$ERR"

run_hook "$(mk_payload "$ENGAGED" '')"
expect_status "1c: an empty command exits 0" 0 "$ST"
expect_empty "1c: …silently" "$OUT$ERR"

# Nothing to read is refused, since the engaged session is known from the environment and the project alone.
EXTRA_ENV="CLAUDE_PROJECT_DIR=$ENGAGED"
run_hook 'this is not json at all {'
expect_status "1d: a malformed payload in the engaged project exits 2" 2 "$ST"
expect_empty "1d: …writing nothing to stdout" "$OUT"
expect_contains "1d: …and saying it had nothing to read" "nothing to read" "$ERR"

run_hook ''
expect_status "1e: an empty payload in the engaged project exits 2" 2 "$ST"
expect_contains "1e: …saying it had nothing to read" "nothing to read" "$ERR"
EXTRA_ENV=""

section "2 — the bystander session: nothing applies until bionic is triggered"

run_hook "$(mk_payload "$PLAIN" 'bash tests/run.sh')"
expect_status "2a: an unengaged session's tier-1 command exits 0" 0 "$ST"
expect_empty "2a: …with no deny on stdout" "$OUT"
expect_empty "2a: …and no audit line on stderr" "$ERR"

run_hook "$(mk_payload "$PLAIN" 'docker run x')"
expect_status "2b: an unengaged session's tier-2 command exits 0" 0 "$ST"
expect_empty "2b: …with no nudge on stdout" "$OUT"
expect_empty "2b: …and nothing on stderr" "$ERR"

expect_false "2c: …and no audit file was written for the bystander project" \
  test -e "$(audit_file "$PLAIN")"

section "3 — tier 1: the deny, on stdout, at exit 0"

run_hook "$(mk_payload "$ENGAGED" 'bash tests/run.sh')"
expect_status "3a: a suite-class command on the main thread exits 0" 0 "$ST"
expect_ne "3b: …and NEVER by exit 2 — the status is this wall's whole distinction" "2" "$ST"
expect_eq "3c: …the decision read back off the wire" "deny" \
  "$(printf '%s' "$OUT" | jq -r '.hookSpecificOutput.permissionDecision // empty' 2>/dev/null)"
expect_eq "3d: …on the PreToolUse event" "PreToolUse" \
  "$(printf '%s' "$OUT" | jq -r '.hookSpecificOutput.hookEventName // empty' 2>/dev/null)"

FO_REASON="$(printf '%s' "$OUT" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty' 2>/dev/null)"
expect_contains "3f: …names the role a suite redirects to" "subagent_type: test-runner" "$FO_REASON"
expect_contains "3g: …and names the sanctioned override" "FARM_OUT_ALLOW=1" "$FO_REASON"
expect_contains "3i: …and the instrument line naming the class" "farm-out [deny] class=suite" "$ERR"

run_hook "$(mk_payload "$ENGAGED" 'npm install')"
expect_eq "3j: an install-class command also denies" "deny" \
  "$(printf '%s' "$OUT" | jq -r '.hookSpecificOutput.permissionDecision // empty' 2>/dev/null)"
expect_contains "3k: …and redirects to the implementor" "subagent_type: implementor" \
  "$(printf '%s' "$OUT" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty' 2>/dev/null)"

section "4 — tier 2: one additionalContext nudge per class per session"

ctx_of() { printf '%s' "$OUT" | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null; }

run_hook "$(mk_payload "$ENGAGED" 'docker run x')"
expect_status "4a: a tier-2 single exits 0" 0 "$ST"
expect_eq "4b: …nudging on the additionalContext channel" "PreToolUse" \
  "$(printf '%s' "$OUT" | jq -r '.hookSpecificOutput.hookEventName // empty' 2>/dev/null)"
FO_CTX="$(ctx_of)"
expect_contains "4d: …and says it is advisory" "Advisory only." "$FO_CTX"
expect_empty "4e: …and it is NOT a deny" \
  "$(printf '%s' "$OUT" | jq -r '.hookSpecificOutput.permissionDecision // empty' 2>/dev/null)"
expect_contains "4f: …with the instrument line on stderr" "farm-out [nudge] class=docker-run" "$ERR"

run_hook "$(mk_payload "$ENGAGED" 'docker run x')"
expect_status "4g: the second docker-run command exits 0" 0 "$ST"
expect_empty "4h: …saying nothing on stdout" "$OUT"
expect_contains "4i: …and recording the suppression" "farm-out [suppressed] class=docker-run" "$ERR"

run_hook "$(mk_payload "$ENGAGED" 'git clone https://example.invalid/r.git')"
expect_contains "4j: a different tier-2 class still nudges" "clone-class command" "$(ctx_of)"
expect_contains "4k: …recorded under its own class" "farm-out [nudge] class=clone" "$ERR"

: > "$ENGAGED/.bionic/tmp/engaged-$SID2.state"
run_hook "$(jq -n --arg s "$SID2" --arg c "$ENGAGED" \
  '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"Bash",
    tool_input:{command:"docker run x"}}')" "$SID2"
expect_contains "4l: a second session gets its own first nudge" "docker-run-class command" "$(ctx_of)"


section "4b — the chain tier-2 arm is retired; tier 1 and the singles stay (wave-24 T11, AC-7.7)"
# Every silence sits beside a positive on the same extractor and wall, on a FRESH farm-out.state.
FO_STATE="$ENGAGED/.bionic/tmp/farm-out.state"
cp "$FO_STATE" "$SANDBOX/.state.keep"
fresh_state() { rm -f "$FO_STATE"; }

decision_of() { printf '%s' "$OUT" | jq -r '.hookSpecificOutput.permissionDecision // empty' 2>/dev/null; }

fresh_state
run_hook "$(mk_payload "$ENGAGED" 'docker run x')"

NTFY='source ~/.claude/cron.env && curl -s -H "Title: x — y" -H "Priority: high" -d "one line" "https://ntfy.sh/$T"'
for c in "$NTFY" "$NTFY && echo sent" 'git commit -m "a && b"' 'git commit -m "a && b && c"' \
         'git add -A && git commit -m "a && b"' 'git add -A && git commit -m "a && b && c"' \
         "cd x && git commit -m 'a && b && c'" 'cd x && git fetch -q origin develop && git rev-parse HEAD && date'; do
  fresh_state
  run_hook "$(mk_payload "$ENGAGED" "$c")"
  expect_status "4o: a chain with no tier-1 segment exits 0 [$c]" 0 "$ST"
  expect_empty "4p: …and draws no context [$c]" "$(ctx_of)"
  expect_absent "4q: …and no [nudge] on stderr [$c]" "[nudge]" "$ERR"
done

for c in 'cd /tmp && ./build.sh && ./deploy.sh' 'cd x && git status && rm -rf build' \
         'cd x && gh api -X POST repos/o/r && git log -1' 'cd x && gh pr merge 5 && git log -1' \
         'cd x && mv a b && git log -1' 'cd x && mkdir d && git log -1' \
         'cd x && sort -o f f && git log -1' 'cd x && gh api -f k=v repos/x && git log -1' \
         'cd x && git status && jq . a.json > b.json' 'cd x && git status && date > stamp' \
         'cd x && git status && jq -n "{}" | tee out.json' 'cd x && git status; rm -rf build && date'; do
  fresh_state
  run_hook "$(mk_payload "$ENGAGED" "$c")"
  expect_empty "4r: a chain the retired arm nudged for is silent [$c]" "$(ctx_of)"
  expect_ne "4s: …and is no deny [$c]" "deny" "$(decision_of)"
done

for c in 'cd x && make && echo ok' 'cd x && git status && bash tests/a.test.sh' \
         'cd x && make' 'cd x && npm install && git status && date' \
         'cd x && make && echo "a && b && c"' 'echo "a && b" && cd x && bash tests/run.sh'; do
  fresh_state
  run_hook "$(mk_payload "$ENGAGED" "$c")"
  expect_eq "4t: a chain carrying a tier-1 segment denies [$c]" "deny" "$(decision_of)"
  expect_status "4u: …at exit 0, the way this wall denies [$c]" 0 "$ST"
done
fresh_state
run_hook "$(mk_payload "$ENGAGED" 'cd x && make && echo ok')"
expect_contains "4v: a 3-segment chain with a build segment is labelled class=chain" \
  "farm-out [deny] class=chain" "$ERR"
expect_contains "4w: …and redirects to the implementor (the build segment's role)" \
  "subagent_type: implementor" \
  "$(printf '%s' "$OUT" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty' 2>/dev/null)"
fresh_state
run_hook "$(mk_payload "$ENGAGED" 'cd x && git status && bash tests/a.test.sh')"
expect_contains "4x: …and one with a suite segment to the test-runner" "subagent_type: test-runner" \
  "$(printf '%s' "$OUT" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty' 2>/dev/null)"

# The count is read by the quote-aware segmenter: `make` behind two quoted `&&` is 2 segments, not a chain.
fresh_state
run_hook "$(mk_payload "$ENGAGED" 'make "a && b && c"')"
expect_contains "4y: quoted && do not make a chain — the whole command keeps its class" \
  "farm-out [deny] class=build" "$ERR"

# A name is read the way the machine resolves it: on a case-blind filesystem `GIT clone` is git. Each pair runs on a
# fresh state, the lower-case control first.
for _fo12 in 'clone|git clone https://x/r.git|GIT clone https://x/r.git' \
             'docker-run|docker run x|DOCKER run x' 'docker-run|docker pull x|Docker pull x' \
             'docker-run|sudo docker run x|SUDO Docker run x' \
             'docker-run|docker run "a b"|DOCKER run "a b"'; do
  IFS='|' read -r _cls _lo _up <<< "$_fo12"
  fresh_state
  run_hook "$(mk_payload "$ENGAGED" "$_lo")"
  expect_contains "4z: control — [$_lo] nudges as $_cls" "farm-out [nudge] class=$_cls" "$ERR"
  fresh_state
  run_hook "$(mk_payload "$ENGAGED" "$_up")"
  expect_contains "4z: [$_up] nudges as $_cls, exactly as [$_lo]" "farm-out [nudge] class=$_cls" "$ERR"
  expect_contains "4z: …on the context channel" "$_cls-class command" "$(ctx_of)"
done
for _fo12 in 'suite|bash tests/run.sh|BASH tests/run.sh' 'build|sudo make|SUDO MAKE' \
             'install|npm install|NPM install' 'suite|env pytest|ENV Pytest'; do
  IFS='|' read -r _cls _lo _up <<< "$_fo12"
  fresh_state
  run_hook "$(mk_payload "$ENGAGED" "$_lo")"
  expect_contains "4z2: control — [$_lo] denies as $_cls" "farm-out [deny] class=$_cls" "$ERR"
  fresh_state
  run_hook "$(mk_payload "$ENGAGED" "$_up")"
  expect_eq "4z2: [$_up] denies, exactly as [$_lo]" "deny" "$(decision_of)"
  expect_contains "4z2: …as class=$_cls" "farm-out [deny] class=$_cls" "$ERR"
done
fresh_state
run_hook "$(mk_payload "$ENGAGED" 'GITK clone x')"
expect_empty "4z3: GITK clone draws no clone nudge (beside 4z's positive)" "$(ctx_of)"
cp "$SANDBOX/.state.keep" "$FO_STATE"

section "5 — the sanctioned override, and the config modes"

EXTRA_ENV=""
run_hook "$(mk_payload "$ENGAGED" 'FARM_OUT_ALLOW=1 bash tests/run.sh')"
expect_status "5a: the override exits 0" 0 "$ST"
expect_wrap_only "5a" 'FARM_OUT_ALLOW=1 bash tests/run.sh'
expect_contains "5b: …and is audited by name" "farm-out [override] class=user-sanctioned" "$ERR"

run_hook "$(mk_payload "$ENGAGED" 'cd /x && FARM_OUT_ALLOW=1 bash tests/run.sh')"
expect_wrap_only "5c honoured mid-chain as well" 'cd /x && FARM_OUT_ALLOW=1 bash tests/run.sh' ' --stamp-dir /x'

ADV="$(mk_repo advisory yes)"
printf 'farm-out-mode: advisory\n' > "$ADV/.bionic/config.yaml"
run_hook "$(mk_payload "$ADV" 'bash tests/run.sh')"
expect_empty "5d: under advisory mode a tier-1 command does NOT deny" \
  "$(printf '%s' "$OUT" | jq -r '.hookSpecificOutput.permissionDecision // empty' 2>/dev/null)"
expect_contains "5f: …and the downgrade is audited" "farm-out [deny-downgraded] class=suite" "$ERR"

OFFREPO="$(mk_repo off yes)"
printf 'farm-out-mode: off\n' > "$OFFREPO/.bionic/config.yaml"
run_hook "$(mk_payload "$OFFREPO" 'bash tests/run.sh')"
expect_status "5g: under off mode the wall exits 0" 0 "$ST"
expect_wrap_only "5h saying nothing at all" 'bash tests/run.sh'
expect_empty "5h: …and nothing on stderr" "$ERR"

section "SHORT — a short command stays on the thread, known by the call's own timeout (wave-26 T9, D14, AC-4.1)"
# The pass reads the timeout, never the name: a tier-1 command whose Bash call declares a `timeout` from 6000 ms to
# the short limit (`farm-out-short-ms:`, default 120000) passes. A suite segment is wrapped plus `--kill-after <s>`
# (s = the timeout in whole seconds less 5); a command with no suite segment runs as typed. Without a timeout it is
# refused, the limit as its first fix. Every row pairs a pass with a refusal of the SAME command.
SHORTR="$(mk_repo short yes)"
ONE='bash tests/one.test.sh'
with_timeout() { printf '%s' "$1" | jq -c --argjson t "$2" '.tool_input.timeout = $t'; }
wrapped_cmd() { printf '%s' "$OUT" | jq -r '.hookSpecificOutput.updatedInput.command // empty' 2>/dev/null; }
reason_of() { printf '%s' "$OUT" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty' 2>/dev/null; }
first_fix() { local r; r="$(reason_of)"; case "$r" in *'Fix: '*) r="${r#*Fix: }"; printf '%s' "${r%% — *}" ;; esac; }
kill_re() {  # <seconds> <command regex> [<suites; default one\.test\.sh>] — the wrap, carrying --kill-after <seconds>
  printf '%s' "^bash [^ ]+/scripts/booked\\.sh( --shell [^ ]+)? --kill-after $1 --suites ${3-one\\.test\\.sh} -- $2\$"
}

run_hook "$(with_timeout "$(mk_payload "$SHORTR" "$ONE")" 60000)"
expect_status "S1a: a one-file suite call with timeout 60000 exits 0" 0 "$ST"
expect_empty "S1b: …and is not refused (beside S3's deny on the same extractor)" "$(decision_of)"
expect_regex "S1c: …it is wrapped with a kill limit of 55 s" "$(kill_re 55 "'bash tests/one\\.test\\.sh'")" "$(wrapped_cmd)"
expect_absent "S1d: …and no [deny] instrument line" "[deny]" "$ERR"

run_hook "$(mk_payload "$SHORTR" "$ONE")"
expect_eq "S3a: the same command with no timeout is refused" "deny" "$(decision_of)"
expect_nonempty "S3c: the reason carries a Fix" "$(first_fix)"
expect_contains "S3d: …and its FIRST fix is the limit" "timeout of at most 120000 ms" "$(first_fix)"
expect_contains "S3e: …dispatch is still offered after it" "Agent(subagent_type: test-runner" "$(reason_of)"
expect_empty "S3f: …and nothing is wrapped (beside S1's wrap on the same extractor)" "$(wrapped_cmd)"

run_hook "$(with_timeout "$(mk_payload "$SHORTR" "$ONE")" 120000)"
expect_regex "S4a: timeout 120000 (at the limit) passes, killed at 115 s" "$(kill_re 115 "'bash tests/one\\.test\\.sh'")" "$(wrapped_cmd)"
# Under six seconds is not short: the kill would land at one second and its grace would outlive the harness's timeout.
run_hook "$(with_timeout "$(mk_payload "$SHORTR" "$ONE")" 6000)"
expect_regex "S4b: timeout 6000 (the floor) passes, killed at 1 s" "$(kill_re 1 "'bash tests/one\\.test\\.sh'")" "$(wrapped_cmd)"
run_hook "$(with_timeout "$(mk_payload "$SHORTR" "$ONE")" 5999)"
expect_eq "S4e: timeout 5999 is not short — refused" "deny" "$(decision_of)"
expect_empty "S4f: …and not wrapped (beside S4b's wrap)" "$(wrapped_cmd)"
expect_contains "S4h: …and the reason's first fix names the whole band" "timeout of 6000 to 120000 ms" "$(first_fix)"
for _t in 5999 1000; do
  run_hook "$(with_timeout "$(mk_payload "$SHORTR" 'make')" "$_t")"
  expect_status "S4i: a $_t ms build exits 0" 0 "$ST"
  expect_empty "S4j: …prints nothing on stdout: no wrap, no decision (beside S4e's deny) [$_t]" "$OUT"
  expect_empty "S4k: …and nothing on stderr (beside S4g's line) [$_t]" "$ERR"
done
run_hook "$(with_timeout "$(mk_payload "$SHORTR" "make && $ONE")" 5999)"
expect_eq "S4l: a 5999 ms chain that holds a suite is refused" "deny" "$(decision_of)"
expect_contains "S4m: …with the floor as its fix" "(timeout ≥6000 ms, or dispatch it)" "$ERR"
for _t in 120001 0 -5 60000.5 '"soon"' null 99999999999; do
  run_hook "$(with_timeout "$(mk_payload "$SHORTR" "$ONE")" "$_t")"
  expect_eq "S4c: timeout $_t is not short — refused" "deny" "$(decision_of)"
  expect_empty "S4d: …and not wrapped [$_t]" "$(wrapped_cmd)"
done

# Every class the wall refuses is short by the same test, but only a suite is wrapped: a short command with no suite
# segment comes back with nothing, since the wrap would run it in a child shell where `cd` does not carry.
for _c in 'make' 'npm install' 'cd x && make && echo ok' 'BIONIC_SLOT_HELD=1 make'; do
  run_hook "$(with_timeout "$(mk_payload "$SHORTR" "$_c")" 30000)"
  expect_status "S5a: a short [$_c] exits 0" 0 "$ST"
  expect_empty "S5b: …prints nothing on stdout: no wrap, no decision [$_c]" "$OUT"
  expect_empty "S5f: …and nothing on stderr [$_c]" "$ERR"
  run_hook "$(mk_payload "$SHORTR" "$_c")"
  expect_eq "S5c: …while [$_c] with no timeout is refused" "deny" "$(decision_of)"
  expect_contains "S5g: …with its user line on stderr [$_c]" "bionic: run refused" "$ERR"
done
run_hook "$(with_timeout "$(mk_payload "$SHORTR" "cd x && make && $ONE")" 30000)"
S5E_DIR_RE="$(printf '%s' "$SHORTR/x" | sed 's/[][\.*^$+?(){}|]/\\&/g')"
expect_regex "S5e: a short chain that ends in a suite is wrapped with the kill limit and its stamp dir" \
  "$(kill_re "25 --stamp-dir $S5E_DIR_RE" "'cd x && make && bash tests/one\\.test\\.sh'")" "$(wrapped_cmd)"
run_hook "$(with_timeout "$(mk_payload "$SHORTR" "make && $ONE && echo done")" 30000)"
expect_regex "S5h: a short chain with a suite in the middle is wrapped too" \
  "$(kill_re 25 "'make && bash tests/one\\.test\\.sh && echo done'")" "$(wrapped_cmd)"
run_hook "$(with_timeout "$(mk_payload "$SHORTR" "BIONIC_QUIET=1 $ONE")" 60000)"
expect_regex "S5d: a short suite with BIONIC_QUIET=1 carries the kill limit and no --quiet" \
  "^bash [^ ]+/scripts/booked\\.sh( --shell [^ ]+)? --kill-after 55 --suites one\\.test\\.sh -- " "$(wrapped_cmd)"
expect_absent "S5d2: …no --quiet anywhere in the wrap (S5d is the positive on the same extractor)" "--quiet" "$(wrapped_cmd)"

run_hook "$(with_timeout "$(mk_payload "$SHORTR" 'ls -la')" 5000)"
expect_status "S6a: a short ls exits 0" 0 "$ST"
expect_empty "S6b: …and is neither wrapped nor answered (beside S1's wrap)" "$OUT"

# A short timeout the shim cannot enforce is not short: a shell-backgrounded command detaches from the shim.
run_hook "$(with_timeout "$(mk_payload "$SHORTR" "BIONIC_SLOT_HELD=1 $ONE")" 60000)"
expect_status "S7a: a short call carrying BIONIC_SLOT_HELD=1 passes" 0 "$ST"
expect_regex "S7b: …wrapped with the kill limit, like any short suite call" \
  "$(kill_re 55 "'BIONIC_SLOT_HELD=1 bash tests/one\\.test\\.sh'")" "$(wrapped_cmd)"
run_hook "$(with_timeout "$(mk_payload "$SHORTR" "$ONE &")" 60000)"
expect_eq "S7c: a short call the shell backgrounds is refused" "deny" "$(decision_of)"
expect_contains "S7d: …its first fix says to run it in the foreground" "foreground" "$(first_fix)"
run_hook "$(with_timeout "$(mk_payload "$SHORTR" "make &")" 60000)"
expect_eq "S7e: a short build the shell backgrounds is refused" "deny" "$(decision_of)"
expect_contains "S7f: …its first fix says to run it in the foreground" "foreground" "$(first_fix)"

SHORTC="$(mk_repo shortcfg yes)"
printf 'farm-out-short-ms: 30000\n' > "$SHORTC/.bionic/config.yaml"
run_hook "$(with_timeout "$(mk_payload "$SHORTC" "$ONE")" 60000)"
expect_eq "S8a: under farm-out-short-ms: 30000 a 60000 call is refused" "deny" "$(decision_of)"
expect_contains "S8b: …the fix names the project's limit" "(timeout ≤30000 ms, or dispatch it)" "$ERR"
run_hook "$(with_timeout "$(mk_payload "$SHORTC" "$ONE")" 30000)"
expect_regex "S8c: …and a 30000 call passes" "$(kill_re 25 "'bash tests/one\\.test\\.sh'")" "$(wrapped_cmd)"
printf 'farm-out-short-ms: 90000 \r\n' > "$SHORTC/.bionic/config.yaml"
run_hook "$(with_timeout "$(mk_payload "$SHORTC" "$ONE")" 90000)"
expect_regex "S8d: a CRLF line with trailing space still reads 90000" "$(kill_re 85 "'bash tests/one\\.test\\.sh'")" "$(wrapped_cmd)"
for _v in soon '' -1 '12 ms' 9999999999; do
  printf 'farm-out-short-ms: %s\n' "$_v" > "$SHORTC/.bionic/config.yaml"
  run_hook "$(with_timeout "$(mk_payload "$SHORTC" "$ONE")" 120000)"
  expect_regex "S8e: a malformed limit [$_v] is the default 120000" "$(kill_re 115 "'bash tests/one\\.test\\.sh'")" "$(wrapped_cmd)"
  run_hook "$(mk_payload "$SHORTC" "$ONE")"
  expect_contains "S8f: …and the refusal names it [$_v]" "(timeout ≤120000 ms, or dispatch it)" "$ERR"
done
printf 'farm-out-short-ms: 5999\n' > "$SHORTC/.bionic/config.yaml"
run_hook "$(with_timeout "$(mk_payload "$SHORTC" "$ONE")" 5999)"
expect_eq "S8i: a limit under the 6000 ms floor makes no call short" "deny" "$(decision_of)"
printf 'farm-out-short-ms: 0\n' > "$SHORTC/.bionic/config.yaml"
run_hook "$(with_timeout "$(mk_payload "$SHORTC" "$ONE")" 6000)"
expect_eq "S8g: under farm-out-short-ms: 0 no call is short" "deny" "$(decision_of)"

# The pass sits after the mode and the override: advisory passes with its kill and no nudge; off, the override and a
# subagent leave the booking wrap without a kill.
run_hook "$(with_timeout "$(mk_payload "$ADV" "$ONE")" 60000)"
expect_regex "S9a: under advisory a short call passes with its kill limit" "$(kill_re 55 "'bash tests/one\\.test\\.sh'")" "$(wrapped_cmd)"
expect_empty "S9b: …and draws no nudge" "$(ctx_of)"
run_hook "$(with_timeout "$(mk_payload "$OFFREPO" "$ONE")" 60000)"
expect_wrap_only "S9c: under off the wrap carries no kill" "$ONE" "" "one\\.test\\.sh"
run_hook "$(with_timeout "$(mk_payload "$SHORTR" "FARM_OUT_ALLOW=1 $ONE")" 60000)"
expect_wrap_only "S9d: the override wins, no kill" "FARM_OUT_ALLOW=1 $ONE" "" "one\\.test\\.sh"
expect_contains "S9e: …and is audited" "farm-out [override] class=user-sanctioned" "$ERR"
run_hook "$(with_timeout "$(mk_payload "$SHORTR" "$ONE" Bash implementor)" 60000)"
expect_wrap_only "S9f: a subagent's short call carries no kill" "$ONE" "" "one\\.test\\.sh"
run_hook "$(with_timeout "$(mk_payload "$PLAIN" "$ONE")" 60000)"
expect_empty "S9g: an unengaged session's short call is untouched (beside S1)" "$OUT$ERR"

FO_STATE_S="$SHORTR/.bionic/tmp/farm-out.state"
rm -f "$FO_STATE_S"
run_hook "$(mk_payload "$SHORTR" 'docker run x')"
expect_contains "S2.0: control — docker run still nudges here" "docker-run-class command" "$(ctx_of)"
for _c in 'npx prettier --check a.md' 'uvx ruff check .' 'NPX create-thing' 'sudo npx create-thing' 'npx create-thing "a b"'; do
  rm -f "$FO_STATE_S"
  run_hook "$(mk_payload "$SHORTR" "$_c")"
  expect_status "S2a: [$_c] exits 0" 0 "$ST"
  expect_empty "S2b: …prints nothing on stdout [$_c]" "$OUT"
  expect_empty "S2c: …and nothing on stderr [$_c]" "$ERR"
done

section "CHAIN-NL — a suite on its own line after a 3-segment chain is refused as on one line (review 8, T39 item 1)"
# The chain arm reads the flattened text, where a newline is a space, so a suite on the line after `a && b && c` is an
# argument of `c`; when no segment classifies the arm reads the raw command whole. Each row pairs the two forms.
NL_ONE='true && true && true && bash tests/t.test.sh'
NL_TWO="$(printf 'true && true && true\nbash tests/t.test.sh')"
run_hook "$(mk_payload "$SHORTR" "$NL_ONE")"
NL_ONE_ERR="$ERR"
expect_eq "NL1: the one-line form is refused" "deny" "$(decision_of)"
expect_contains "NL2: …as class=chain" "farm-out [deny] class=chain" "$NL_ONE_ERR"
# The two-line form runs under a BASH_ENV shim that puts one job-control warning at the head of the hook's stderr, as
# a loaded machine can at the fork, so NL4 is read with a line the one-line form never had; NL-W proves it arrived.
NL_WARN="bash: child setpgid (1 to 2): Operation not permitted"
printf '[ -n "${NL_WARNED:-}" ] || { export NL_WARNED=1; echo "%s" >&2; }\n' "$NL_WARN" > "$SANDBOX/nl-warn.sh"
EXTRA_ENV="BASH_ENV=$SANDBOX/nl-warn.sh"; run_hook "$(mk_payload "$SHORTR" "$NL_TWO")"; EXTRA_ENV=""
expect_eq "NL-W: the shim's warning heads the stderr NL4 reads" "$NL_WARN" "$(head -1 <<< "$ERR")"
expect_eq "NL3: the two-line form is refused too" "deny" "$(decision_of)"
expect_status "NL4: …at exit 0, as the one-line form" 0 "$ST"
expect_contains "NL4: …with the same instrument line on stderr" "farm-out [deny] class=chain" "$ERR"
expect_contains "NL5: …naming the test-runner as the one-line form does" "Agent(subagent_type: test-runner" "$(reason_of)"
expect_empty "NL6: …and nothing is wrapped (beside NL7's wrap)" "$(wrapped_cmd)"
run_hook "$(with_timeout "$(mk_payload "$SHORTR" "$NL_TWO")" 60000)"
expect_regex "NL7: the two-line form with a short timeout is a short suite: wrapped with the kill limit" \
  "^bash [^ ]+/scripts/booked\\.sh( --shell [^ ]+)? --kill-after 55 --suites t\\.test\\.sh -- " "$(wrapped_cmd)"
NL_PLAIN="$(printf 'true && true && true\necho done')"
run_hook "$(mk_payload "$SHORTR" "$NL_PLAIN")"
expect_status "NL8: the same chain with no suite on its next line exits 0" 0 "$ST"
expect_empty "NL9: …and is not refused (beside NL3's deny)" "$(decision_of)"

section "UNKNOWN — a chain segment is read with the assignments before it, and a timeout is offered only where one admits"
# `$P` set from another variable is a path the reader cannot resolve, so `bash $P` there is no suite; a literal `P=`
# naming a suite file is one. A refusal names "timeout of at most N" only when the same call with timeout N passes.
run_hook "$(mk_payload "$SHORTR" 'D=/tmp && P=$D/x.sh && R=r && bash $P hello')"
expect_status "UK1: the field chain exits 0" 0 "$ST"
expect_empty "UK2: …and is not refused (beside UK3's deny)" "$(decision_of)"
run_hook "$(mk_payload "$SHORTR" 'P=tests/t.test.sh && true && true && bash $P')"
expect_eq "UK3: a literal P= naming a suite, run as bash \$P, is refused" "deny" "$(decision_of)"
expect_contains "UK4: …as class=chain" "farm-out [deny] class=chain" "$ERR"
for _c in "$ONE" 'make' 'cd x && make && echo ok' 'cd x && git status && bash tests/a.test.sh'; do
  run_hook "$(mk_payload "$SHORTR" "$_c")"
  _ms="$(reason_of | sed -n 's/.*timeout of at most \([0-9][0-9]*\) ms.*/\1/p')"
  expect_nonempty "UK5: [$_c] refused, naming a timeout" "$_ms"
  run_hook "$(with_timeout "$(mk_payload "$SHORTR" "$_c")" "${_ms:-0}")"
  expect_empty "UK6: …and the same call with that timeout passes [$_c]" "$(decision_of)"
done
NPM_NL="$(printf 'true && true && npm\ntest')"
run_hook "$(mk_payload "$SHORTR" "$NPM_NL")"
expect_eq "UK7: a chain whose flat form holds a suite and whose lines hold none is refused" "deny" "$(decision_of)"
expect_absent "UK8: …naming no timeout (UK5 reads the same words)" "timeout of at most" "$(reason_of)"
expect_contains "UK9: …its fix is dispatch alone" "(dispatch it with the Agent tool)" "$ERR"
run_hook "$(with_timeout "$(mk_payload "$SHORTR" "$NPM_NL")" 120000)"
expect_eq "UK10: …since the call with a timeout is refused still" "deny" "$(decision_of)"

section "6 — the audit stream: outside the project, and carrying no command text"
# The payload is `class=<c> mode=<m>` and nothing else: a length bound is not a sanitizer, so the command text must be ABSENT.

AUD="$(audit_file "$ENGAGED")"
expect_true "6a: the audit file lands under \$HOME, outside the project" test -f "$AUD"
expect_no_match "6b: …never inside the project tree" "$ENGAGED*" "$AUD"
expect_contains "6c: …recording the deny by class and mode" "farm-out deny: class=suite mode=block" \
  "$(cat "$AUD" 2>/dev/null)"
expect_absent "6d: …and carrying no word of the command itself" "tests/run.sh" \
  "$(cat "$AUD" 2>/dev/null)"

SECRETCMD='npm install --token=AAAABBBBCCCCDDDDEEEEFFFF00001111'
run_hook "$(mk_payload "$ENGAGED" "$SECRETCMD")"
expect_absent "6e: a secret in the command never reaches the audit file" "AAAABBBBCCCCDDDD" \
  "$(cat "$AUD" 2>/dev/null)"
expect_contains "6f: …and the deny reason redacts it on the wire" "[REDACTED]" \
  "$(printf '%s' "$OUT" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty' 2>/dev/null)"

finish
