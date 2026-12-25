#!/bin/bash
# Tests for the shipped watcher hook, hooks/watch.sh, run as the platform runs it: its registration, its passes over an
# unchanged run, the pass stamp, its look file, a stopped run, a refused pass, its day's end, a cleared conversation
# and the relay that prints its wake.
# The fixtures are tests/watch.prelude.sh's, shared with tests/watch.test.sh.
# Usage: bash tests/watch-hook.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

. "$(dirname "$0")/watch.prelude.sh"

section "§HOOK: the watcher is registered on a turn's end or death, a session's start and an agent's end, as a hook that can wake, for one day"
expect_regex "H0 precondition: the library names the watch's day" '^[0-9]+$' "$WP_LIFE"
for ev in Stop StopFailure SessionStart SubagentStop; do
  WH_REG="$(jq -c --arg e "$ev" '[.hooks[$e][]?.hooks[]? | select(.command | test("/hooks/watch\\.sh$"))]' \
    "${BIONIC_HOOKS_DIR}/hooks.json" 2>/dev/null)"
  expect_eq "H0.$ev hooks.json registers hooks/watch.sh on $ev, once" "1" "$(printf '%s' "$WH_REG" | jq 'length' 2>/dev/null)"
  expect_eq "H0.$ev.a …as a hook that can wake (asyncRewake)" "true" "$(printf '%s' "$WH_REG" | jq -r '.[0].asyncRewake' 2>/dev/null)"
  expect_eq "H0.$ev.b …with the watch's day as its time limit" "$WP_LIFE" "$(printf '%s' "$WH_REG" | jq -r '.[0].timeout' 2>/dev/null)"
done
plant_answer "$WP_TR" fresh "busy:running"
RHF="$(wp_quiet_world wh-fail)"; wh_fast "$RHF"; printf 'state=resting\nwhy=woke\n' > "$(wh_rec "$RHF")"
wh_start "$RHF" StopFailure; wh_up "$RHF" 1
expect_eq "H1 a dead turn's payload over a resting record: the watcher passes and stays" "1|up" "$WH_SEEN|$WH_UP"
expect_eq "H1.a …the record watching, its pid" "watching|$WH_PID" "$(wh_field "$RHF" state)|$(wh_field "$RHF" pid)"
wh_kill

section "§HOOK-QUIET: over an unchanged run the watcher passes again and again and says nothing (AC-9.1, the suite's half)"
plant_answer "$WP_TR" fresh "busy:running"
RHQ="$(wp_quiet_world wh-quiet)"; wh_fast "$RHQ"
wh_start "$RHQ" SessionStart
wh_up "$RHQ" 3
expect_eq "HQ1 three passes while the watcher stays up" "3" "$WH_SEEN"
expect_eq "HQ1.a …it is still running, waiting out its interval" "up" "$WH_UP"
expect_eq "HQ1.b …and it said nothing on either stream" "|" "$WH_OUT|$WH_ERR"
expect_eq "HQ2 the watch record says watching, naming the watcher's own process" \
  "watching|$WH_PID" "$(wh_field "$RHQ" state)|$(wh_field "$RHQ" pid)"
expect_eq "HQ2.a …and the start the one alive rule reads it by" \
  "$(_slots_since "$WH_PID")" "$(wh_field "$RHQ" start)"
WH_FIRST="$WH_PID"
wh_start "$RHQ" Stop; wh_wait 20
expect_eq "HQ3 a second watcher while the first watches ends at once, quietly" "0|" "$WH_RC|$WH_OUT$WH_ERR"
expect_eq "HQ3.a …and the record still names the first" "watching|$WH_FIRST" "$(wh_field "$RHQ" state)|$(wh_field "$RHQ" pid)"
WH_PID="$WH_FIRST"; wh_kill
gate_line lead leaves-the-machine "git push origin wave/99-q" >> "$(gate_of "$RHQ")"
wh_start "$RHQ" Stop; wh_wait
expect_eq "HQ4 the same world with a request denied: the watcher wakes" "$WP_WAKE" "$WH_RC"
expect_regex "HQ4.a …with the gate's line on stderr" '^bionic watch: GATE ' "$WH_ERR"

section "§HOOK-PASS: every pass stamps the record with its end, its length and the interval, on a pass that changed nothing (AC-5.1)"
# fails-when: the pass time moves only on a change, so an unchanged run shows no later time on pass two.
hp_set() { local v; v="$(wh_field "$1" pass_at)"; [ -n "$v" ] && [ "$v" != "${2:-}" ]; }
hp_stamp() { wait_for "$WH_BOUND" hp_set "$1" "${2:-}" >/dev/null; wh_field "$1" pass_at; }
plant_answer "$WP_TR" fresh "busy:running"
RHS="$(wp_quiet_world wh-pass)"; wh_fast "$RHS"
wh_start "$RHS" SessionStart
HP_1="$(hp_stamp "$RHS")"; HP_S="$(wh_field "$RHS" pass_s)"; HP_IV="$(wh_field "$RHS" pass_iv)"
HP_2="$(hp_stamp "$RHS" "$HP_1")"
expect_regex "HP1 after the first pass the record holds its end as an epoch" '^[0-9]{10}$' "$HP_1"
expect_regex "HP1.a …the pass's whole seconds" '^[0-9]+$' "$HP_S"
expect_eq "HP1.b …and the interval that pass read" "1" "$HP_IV"
expect_true "HP2 after the second pass over the unchanged run the pass time is later" test "${HP_2:-0}" -gt "${HP_1:-0}"
expect_eq "HP2.a …and the watcher is still the record's holder" "watching|$WH_PID" "$(wh_field "$RHS" state)|$(wh_field "$RHS" pid)"
wh_kill
expect_regex "HP3 a record rested by the watcher's end keeps the stamp" '^[0-9]{10}$' "$(wh_field "$RHS" pass_at)"

section "§HOOK-LOOK: the watcher keeps one file for what its passes read, for as long as it runs"
# fails-when: the watcher names no file for its passes' look, so each pass over an open request runs the whole tick; or
# the file outlives the watcher, so a killed watcher leaves a file in the temporary folder for every day of the watch.
# wl_files -> the look files in the watcher's own temporary folder
wl_files() { find "$TMPROOT/wl-tmp" -maxdepth 1 -name 'bionic-watch-look.*' 2>/dev/null | wc -l | tr -d ' '; }
mkdir -p "$TMPROOT/wl-tmp"
plant_answer "$WP_TR" fresh "busy:running"
RHL="$(wp_quiet_world wh-look)"; wh_fast "$RHL"
wh_start "$RHL" Stop TMPDIR="$TMPROOT/wl-tmp"
wh_passes "$RHL" 2
expect_eq "HK1 the watcher is running, two passes made, and it holds one look file" "2|1" "$WH_SEEN|$(wl_files)"
wh_kill
expect_eq "HK2 …the watcher ended, and the file went with it" "0" "$(wl_files)"

section "§HOOK-STAYS: with an agent or a detached run out and nothing changing, ten passes leave the watcher running (AC-10.4, the suite's half)"
wp_person_world wh-stays-row
RHA="$WP_R"; wh_fast "$RHA"
wp_ask "$RHA" "$WP_PLAN" owed_open approve:step4 "approval: step4" "the plan is put to you"
add_row "$RHA" name=busy deliverable="$RHA/never-written.md" duration="4 hours" launched_at="$(iso_ago 60)"
plant_answer "$WP_TR" fresh "busy:running"
poke "$RHA" tick >/dev/null
wh_start "$RHA" Stop
wh_up "$RHA" 10
expect_eq "HS1 one active row: ten passes, the watcher up through all of them" "10" "$WH_SEEN"
expect_eq "HS1.a …still running after the tenth, silent" "up||" "$WH_UP|$WH_OUT|$WH_ERR"
wh_kill
wp_person_world wh-stays-run
RHD="$WP_R"; wh_fast "$RHD"
wp_ask "$RHD" "$WP_PLAN" owed_open approve:step4 "approval: step4" "the plan is put to you"
WH_RUNLOG="$RHD/.bionic/tmp/runs/regression@cccccccc.log"; mkdir -p "${WH_RUNLOG%/*}"; : > "$WH_RUNLOG"
wp_run_shim
bash "$TMPROOT/shim/booked.sh" --run-log "$WH_RUNLOG" >/dev/null 2>&1 &
WH_RUNPID=$!
roster_row_fixture status=run session="$SID" name=regression@cccccccc agent_id= launched_at="$(iso_ago 60)" \
  subagent_type=bionic:test-runner model= waiver="a whole run the tick started, not an agent: its log and its proof are its record" \
  tool_use_id= plan="$WP_PLAN" \
  run_log="$WH_RUNLOG" run_pid="$WH_RUNPID" run_started_at="$(iso_ago 60)" >> "$(roster_of "$RHD")"
poke "$RHD" tick >/dev/null
wh_start "$RHD" Stop
wh_up "$RHD" 10
expect_eq "HS2 no row but a live detached run: ten passes, the watcher up through all of them" "10" "$WH_SEEN"
expect_eq "HS2.a …still running after the tenth, silent" "up||" "$WH_UP|$WH_OUT|$WH_ERR"
wh_kill
kill "$WH_RUNPID" 2>/dev/null; wait "$WH_RUNPID" 2>/dev/null; printf '0\n' > "$WH_RUNLOG.rc"
# The word of whom the watcher waits on is written once its first pass ends, so the check waits for that word: a pass
# counted or a sleep seen comes before it, since the tick counts itself at its start and the watcher's start floor is a sleep.
wh_is() { [ "$(wh_field "$1" "$2")" = "$3" ]; }  # <repo> <field> <value>
wh_start "$RHD" Stop; wait_for "$WH_BOUND" wh_is "$RHD" wait person
expect_eq "HS2.b …and once the run has ended the next watcher waits on the person" "up|watching|person" \
  "$(kill -0 "$WH_PID" 2>/dev/null && echo up)|$(wh_field "$RHD" state)|$(wh_field "$RHD" wait)"
wh_kill

section "§HOOK-REFUSED: a pass the tick refuses is counted and the watcher goes on, waking on the third in a row; a session bionic never engaged gets no watcher"
RHR="$(make_repo wh-refused)"; wh_fast "$RHR"; ln -s /dev/null "$(roster_of "$RHR")"
wh_start "$RHR" SessionStart
wh_i=0; until [ -n "$(wh_field "$RHR" fails)" ] || [ "$wh_i" -ge 600 ]; do sleep 0.1; wh_i=$((wh_i + 1)); done
expect_eq "HR1 the roster a link, so the tick refuses: the watcher stays up, one failure counted" \
  "up|watching|1" "$(kill -0 "$WH_PID" 2>/dev/null && echo up)|$(wh_field "$RHR" state)|$(wh_field "$RHR" fails)"
wh_wait
expect_regex "HR1.a …the third wakes FAILED, with the first error line" \
  "^$WP_WAKE[|]bionic watch: FAILED - the pass failed 3 times: [^ ].*$" "$WH_RC|$WH_ERR"
expect_eq "HR1.b …the record rests, woken, three counted" "resting|woke|3" "$(wh_field "$RHR" state)|$(wh_field "$RHR" why)|$(wh_field "$RHR" fails)"
rm -f "$(wh_rec "$RHR")"; unengage "$RHR"
wh_start "$RHR" SessionStart; wh_wait
expect_eq "HR2 the same project, the session not engaged: the watcher exits 0, silent" "0|" "$WH_RC|$WH_OUT$WH_ERR"
expect_false "HR2.a …and leaves no watch record" test -e "$(wh_rec "$RHR")"
engage "$RHR"
printf '{}' > "$TMPROOT/wh.in"
( cd "$RHR" && exec env -u CLAUDE_CODE_SESSION_ID bash "$WH_HOOK" < "$TMPROOT/wh.in" ) > "$TMPROOT/wh.out" 2> "$TMPROOT/wh.err"
expect_eq "HR3 an input that names no session: exit 0, silent, no record" "0||no" \
  "$?|$(cat "$TMPROOT/wh.out" "$TMPROOT/wh.err")|$([ -e "$(wh_rec "$RHR")" ] && echo yes || echo no)"

section "§HOOK-DAY: near its day's end a watcher with an agent out rests, and the next tick says so until a new watch starts; with none, or waiting on the person, it rests"
RHL="$(wp_quiet_world wh-day)"; wh_fast "$RHL"
plant_answer "$WP_TR" fresh "busy:running"
hl_said() { poke "$RHL" tick; printf '%s\n' "$OUT" | /usr/bin/grep -c '^poker: RENEW — .*end of this turn starts a new watch'; }
expect_eq "HL0 no watch has rested at its day's end: the tick says nothing of it" "0" "$(hl_said)"
wh_start "$RHL" Stop BIONIC_WATCH_DEADLINE=3; wh_wait
expect_eq "HL1 an agent out and the day nearly spent: the watcher exits 0, silent" "0|" "$WH_RC|$WH_OUT$WH_ERR"
expect_eq "HL1.a …its record says resting, to be renewed" "resting|renew" "$(wh_field "$RHL" state)|$(wh_field "$RHL" why)"
expect_eq "HL1.b …the next tick says so, over a run it has already shown" "1" "$(hl_said)"
wh_start "$RHL" Stop; wh_passes "$RHL" 1
expect_eq "HL1.c …and once a new watcher claims the record, no more" "watching|0" "$(wh_field "$RHL" state)|$(hl_said)"; wh_kill
wp_person_world wh-day-none
RHN="$WP_R"; wh_fast "$RHN"
wh_start "$RHN" Stop BIONIC_WATCH_DEADLINE=3; wh_wait
expect_eq "HL2 no agent out and the day nearly spent: the watcher exits 0, silent" "0|" "$WH_RC|$WH_OUT$WH_ERR"
expect_eq "HL2.a …its record says resting, at its limit" "resting|limit" "$(wh_field "$RHN" state)|$(wh_field "$RHN" why)"
wp_ask "$RHN" "$WP_PLAN" owed_open approve:step4 "approval: step4" "the plan is put to you"
wh_start "$RHN" Stop BIONIC_WATCH_DEADLINE=3; wh_wait
expect_eq "HL3 waiting on the person with the day nearly spent: the watcher exits 0, silent; their reply starts the next" \
  "0|" "$WH_RC|$WH_OUT$WH_ERR"
expect_eq "HL3.a …its record says resting, at its limit" "resting|limit" "$(wh_field "$RHN" state)|$(wh_field "$RHN" why)"

section "§HOOK-CLEARED: a watcher whose conversation was cleared ends silently; the new conversation's start brings its own"
RHC="$(wp_quiet_world wh-cleared)"; wh_fast "$RHC"
plant_answer "$WP_TR" fresh "busy:running"
poke "$RHC" tick >/dev/null
sleep 600 & WH_CLI=$!
WH_CLI_START="$(_slots_since "$WH_CLI")"
mkdir -p "$WP_CFG/sessions"
wh_cli() { jq -nc --argjson p "$WH_CLI" --arg s "$1" --arg st "$WH_CLI_START" --arg c "$RHC" \
  '{pid:$p,sessionId:$s,procStart:$st,cwd:$c}' > "$WP_CFG/sessions/$WH_CLI.json"; }
wh_cli "$SID"
wh_start "$RHC" Stop
wh_passes "$RHC" 2
expect_eq "HC0 precondition: the CLI's file names this conversation, and the watcher passes" "2" "$WH_SEEN"
wh_cli "a-new-conversation-0000"
wh_wait 20
expect_eq "HC1 the CLI's file now names another conversation: the watcher exits 0, silent" "0|" "$WH_RC|$WH_OUT$WH_ERR"
expect_eq "HC1.a …its record says resting, cleared" "resting|cleared" "$(wh_field "$RHC" state)|$(wh_field "$RHC" why)"
kill "$WH_CLI" 2>/dev/null; wait "$WH_CLI" 2>/dev/null; rm -f "$WP_CFG/sessions/$WH_CLI.json"

section "§HOOK-RELAY: the session's monitor prints a watcher's wake, so it reaches the model as a monitor event and not as a hook error; a wake the relay does not answer for wakes by the exit code, once"
# fails-when: the watcher wakes by its exit code while the session's relay runs, so every wake carries the hook's error
# label; a relay that stalls or died swallows the wake, or prints it after the watcher has woken by its exit code; or a
# relay outlives its session, or ends while the session lives, which costs a turn.
WR_MON="${BIONIC_SCRIPTS_DIR}/payload/monitors/monitors.json"
expect_eq "RL0 the plugin declares one monitor that runs the watcher's relay from session start, with a description" \
  "1|\"\${CLAUDE_PLUGIN_ROOT}/hooks/watch.sh\" --relay|always|yes" \
  "$(jq -r 'length' "$WR_MON" 2>/dev/null)|$(jq -r '.[0].command' "$WR_MON" 2>/dev/null)|$(jq -r '.[0].when // "always"' "$WR_MON" 2>/dev/null)|$(jq -r 'if (.[0].description // "") != "" then "yes" else "no" end' "$WR_MON" 2>/dev/null)"
# wr_start [env assignment...] -> WR_PID: the relay, started as the monitor starts it, its stdout in wr.out
wr_start() {
  ( exec env "$@" bash "$WH_HOOK" --relay < /dev/null ) > "$TMPROOT/wr.out" 2> "$TMPROOT/wr.err" &
  WR_PID=$!; WH_ALL+="$(own_pid $WR_PID) "
}
wr_dir() { printf '%s/bionic/watch/%s' "$WP_CFG" "$WH_CLI"; }
wr_up() { wait_for "$WH_BOUND" test -s "$(wr_dir)/relay" >/dev/null; }
wr_lines() { grep -c "^$1" "$TMPROOT/wr.out" 2>/dev/null | tr -d ' '; }
wr_left() { find "$(wr_dir)" -name '*.line*' 2>/dev/null | wc -l | tr -d ' '; }
# wr_gate <label> -> repo: a world whose pass wakes on a denied request
wr_gate() { local r; r="$(wp_quiet_world "$1")"; wh_fast "$r"; gate_line lead leaves-the-machine "git push origin wave/99-q" >> "$(gate_of "$r")"; printf '%s' "$r"; }
sleep 600 & WH_CLI=$!
WH_CLI_START="$(_slots_since "$WH_CLI")"
plant_answer "$WP_TR" fresh "busy:running"
RRL="$(wr_gate wh-relay)"; wh_cli "$SID"
wr_start CLAUDE_PID="$WH_CLI"; wr_up
wh_start "$RRL" Stop; wh_wait
expect_eq "RL1 a session whose relay runs: the relay prints the wake, once" "1" "$(wr_lines 'bionic watch: GATE ')"
expect_eq "RL1.a …and the watcher exits 0 with nothing on stderr, so no hook error is shown" "0|" "$WH_RC|$WH_ERR"
expect_eq "RL1.b …its record rests, woken" "resting|woke" "$(wh_field "$RRL" state)|$(wh_field "$RRL" why)"
expect_eq "RL1.c …the relay is still up, since a monitor that ends costs a turn, and no handed line is left" \
  "up|0" "$(kill -0 "$WR_PID" 2>/dev/null && echo up)|$(wr_left)"
kill -STOP "$WR_PID"
wh_start "$(wr_gate wh-relay-stalled)" Stop; wh_wait
expect_regex "RL2 the relay stalled: the watcher takes its line back and wakes by its exit code" \
  "^$WP_WAKE[|]bionic watch: GATE " "$WH_RC|$WH_ERR"
kill -CONT "$WR_PID"
wh_start "$(wr_gate wh-relay-back)" Stop; wh_wait
expect_eq "RL2.a …the relay, going again, prints only the next wake: none is told twice" "0|2|0" \
  "$WH_RC|$(wr_lines 'bionic watch: GATE ')|$(wr_left)"
kill "$WR_PID" 2>/dev/null; wait "$WR_PID" 2>/dev/null
wh_start "$(wr_gate wh-relay-gone)" Stop; wh_wait
expect_regex "RL3 the relay dead and its record left: the watcher wakes by its exit code" "^$WP_WAKE[|]bionic watch: GATE " "$WH_RC|$WH_ERR"
printf 'pid=%s\nstart=%s\n' "$WH_CLI" "Thu Jan  1 00:00:00 1970" > "$(wr_dir)/relay"
wh_start "$(wr_gate wh-relay-reused)" Stop; wh_wait
expect_regex "RL3.a the record's process number now another process's: the watcher wakes by its exit code" \
  "^$WP_WAKE[|]bionic watch: GATE " "$WH_RC|$WH_ERR"
expect_eq "RL3.b …and that process is left alone" "up" "$(kill -0 "$WH_CLI" 2>/dev/null && echo up)"
rm -f "$(wr_dir)/relay"; wr_start CLAUDE_PID="$WH_CLI"; wr_up
expect_eq "RL4 precondition: a relay serves the CLI" "up" "$(kill -0 "$WR_PID" 2>/dev/null && echo up)"
kill "$WH_CLI" 2>/dev/null; wait "$WH_CLI" 2>/dev/null; rm -f "$WP_CFG/sessions/$WH_CLI.json"
wait_for "$WH_BOUND" wp_gone "$WR_PID" >/dev/null
expect_eq "RL4.a its session's CLI ended: the relay ends too, silent, and leaves no process" "gone|" \
  "$(wp_gone "$WR_PID" && echo gone)|$(cat "$TMPROOT/wr.out" "$TMPROOT/wr.err")"
wr_start CLAUDE_PID="$WH_CLI"; wait_for "$WH_BOUND" wp_gone "$WR_PID" >/dev/null
expect_eq "RL4.b a relay started for a CLI already gone ends at once, silent" "gone|" \
  "$(wp_gone "$WR_PID" && echo gone)|$(cat "$TMPROOT/wr.out" "$TMPROOT/wr.err")"
wr_start CLAUDE_PID=
wr_idle() { pgrep -P "$WR_PID" -f '^sleep 3600$' >/dev/null; }
wait_for "$WH_BOUND" wr_idle
expect_eq "RL5 a relay with no CLI to serve stays up and says nothing" "up|" \
  "$(kill -0 "$WR_PID" 2>/dev/null && echo up)|$(cat "$TMPROOT/wr.out" "$TMPROOT/wr.err")"
kill "$WR_PID" 2>/dev/null; wait "$WR_PID" 2>/dev/null

finish
