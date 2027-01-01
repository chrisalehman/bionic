#!/bin/bash
# Tests for the shipped watcher hook, hooks/watch.sh, run as the platform runs it: its registration, its passes over an
# unchanged run, the pass stamp, its look file, a stopped run, a refused pass, a conversation cleared or gone, and the
# hand-over of what is owed as a turn starts.
# The fixtures are tests/watch.prelude.sh's, shared with tests/watch.test.sh.
# Usage: bash tests/watch-hook.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

. "$(dirname "$0")/watch.prelude.sh"

section "§HOOK: the watcher is registered on a turn's end or death, a session's start and an agent's end, as a hook that can neither wake nor speak, and its hand-over on the prompt (AC-37.1)"
# fails-when: a registration is a hook that can wake (H0.<event>), a monitor is declared (H0.m), or the watcher speaks or
# ends over an owed act (HQ4).
for ev in Stop StopFailure SessionStart SubagentStop UserPromptSubmit; do
  expect_eq "H0.$ev hooks.json registers hooks/watch.sh on $ev, once" \
    "$([ "$ev" = UserPromptSubmit ] && echo '--hand|null|null|10' || echo '|true|null|null')" \
    "$(jq -r --arg e "$ev" '.hooks[$e][]?.hooks[]? | select(.command | test("/hooks/watch\\.sh( |$)"))
      | "\(.command | sub(".*/hooks/watch\\.sh *"; ""))|\(.async)|\(.asyncRewake)|\(.timeout)"' "${BIONIC_HOOKS_DIR}/hooks.json" 2>/dev/null)"
done
expect_eq "H0.m …and the plugin declares no monitor" "" \
  "$(ls -d "$BIONIC_SCRIPTS_DIR/payload/monitors" 2>/dev/null; jq -r '.monitors // empty' "$BIONIC_SCRIPTS_DIR/payload/.claude-plugin/plugin.json")"
plant_answer "$WP_TR" fresh "busy:running"
RHF="$(wp_quiet_world wh-fail)"; wh_fast "$RHF"; printf 'state=resting\nwhy=gone\n' > "$(wh_rec "$RHF")"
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
wh_start "$RHQ" Stop; wh_up "$RHQ" 2
expect_eq "HQ4 the same world with a request denied: the act is on the list, the watcher up, both streams empty" "1|up||" \
  "$(grep -c '^GATE' "$RHQ/.bionic/tmp/watch-$SID.owed")|$WH_UP|$WH_OUT|$WH_ERR"
wh_kill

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

section "§HOOK-REFUSED: a pass the tick refuses is counted and the watcher goes on, the third in a row owed as FAILED; a session bionic never engaged gets no watcher"
RHR="$(make_repo wh-refused)"; wh_fast "$RHR"; ln -s /dev/null "$(roster_of "$RHR")"
wh_start "$RHR" SessionStart
wh_i=0; until [ -n "$(wh_field "$RHR" fails)" ] || [ "$wh_i" -ge 600 ]; do sleep 0.1; wh_i=$((wh_i + 1)); done
expect_eq "HR1 the roster a link, so the tick refuses: the watcher stays up, one failure counted" \
  "up|watching|1" "$(kill -0 "$WH_PID" 2>/dev/null && echo up)|$(wh_field "$RHR" state)|$(wh_field "$RHR" fails)"
hr_owed() { grep -s '^FAILED' "$RHR/.bionic/tmp/watch-$SID.owed"; }
wait_for "$WH_BOUND" hr_owed >/dev/null; HR_N="$(wh_field "$RHR" fails)"; wh_up "$RHR" 1
expect_regex "HR1.a …the third puts FAILED on the list, once, with the first error line; the watcher is up and silent" \
  "^3[|]FAILED	pass	run session-poker.sh tick: the watcher's pass failed 3 times: [^ ].*[|]up[|]\$" "$HR_N|$(hr_owed | tr '\n' ' ' | sed 's/[	 ]*$//')|$WH_UP|$WH_OUT$WH_ERR"
wh_kill
rm -f "$(wh_rec "$RHR")"; unengage "$RHR"
wh_start "$RHR" SessionStart; wh_wait
expect_eq "HR2 the same project, the session not engaged: the watcher exits 0, silent" "0|" "$WH_RC|$WH_OUT$WH_ERR"
expect_false "HR2.a …and leaves no watch record" test -e "$(wh_rec "$RHR")"
engage "$RHR"
printf '{}' > "$TMPROOT/wh.in"
( cd "$RHR" && exec env -u CLAUDE_CODE_SESSION_ID bash "$WH_HOOK" < "$TMPROOT/wh.in" ) > "$TMPROOT/wh.out" 2> "$TMPROOT/wh.err"
expect_eq "HR3 an input that names no session: exit 0, silent, no record" "0||no" \
  "$?|$(cat "$TMPROOT/wh.out" "$TMPROOT/wh.err")|$([ -e "$(wh_rec "$RHR")" ] && echo yes || echo no)"

section "§HAND: what is owed is handed over as context when a turn starts, each act once with its verb, and again only past its gap (AC-37.3)"
# fails-when: a kind is left out of the hand-over (HA1); an act is handed twice inside its gap (HA2); an agent's own prompt
# or a session bionic never engaged is answered, or takes the act (HA0); a run is judged at the prompt (HA1.b); a turn with no
# prompt is told nothing (HA3); the repeat gap stops growing, or a held act is repeated (HA4, HA5).
RHH="$(make_repo wh-hand)"; new_roster "$RHH"; bound_ago "$RHH"; HA_L="$RHH/.bionic/tmp/watch-$SID.owed"
HA_P="$(wave_plan_at "$RHH" 'epic-99-fixture/wave-01-fixture.plan.md' "-" "| T1 | 4 | build | landed | implementor | — | 15m | REQ-x | a.sh | landed |")"
wp_break "$HA_P" T1 "$(printf 'e%.0s' $(seq 40))"
for wk in u s; do add_row "$RHH" name=w-$wk agent_id=aw-$wk deliverable="$RHH/absent-$wk.md" duration="4 hours" launched_at="$(iso_ago 900)"; done
turn_end_write "$(roster_of "$RHH")" "$(iso_ago 300)" "$SID" w-u aw-u UNMET
sleep 600 & HA_PID=$!
mkdir -p "$BIONIC_GATE_DIR/requests"
printf 'key=a.test.sh\nkind=work\nwho=%s:w-s\ntree=%s\nasked=1\nholder=%s:%s\n' "$SID" "$RHH" "$HA_PID" "$(_slots_since "$HA_PID")" \
  > "$BIONIC_GATE_DIR/requests/1"
plant_answer "$WP_TR" fresh "w-u:idle"
( cd "$RHH" && CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/session-sweeper.sh" ack w-s --by human --reason abandoned ) >/dev/null 2>&1
poke "$RHH" tick
ha() { wp_hand "$RHH" "$@"; }
expect_eq "HA0 precondition: the tick's list holds a stopped agent, a run left behind and a broken test" "BREAK NOTIFY UNMET" "$(cut -f1 "$HA_L" | sort | paste -sd' ' -)"
expect_eq "HA0.a an agent's own prompt is answered with nothing" "0||" "$(ha ',agent_id:"a1"')"
unengage "$RHH"; HA_U="$(ha)"; engage "$RHH"; bind_marker "$RHH" "$HA_P"
expect_eq "HA0.b …nor is a session bionic never engaged" "0||" "$HA_U"
HA_1="$(ha)"
expect_eq "HA1 the first prompt's context names all three, each with its verb, and nothing else is said" \
  "0|BREAK b.test.sh - open the fix task it names
NOTIFY w-s - end the run it left with session-poker.sh stop-run
UNMET w-u - stopped without its deliverable: send it the UNMET line, or stop it|" "$HA_1"
expect_eq "HA1.b …no pass ran for it, and its one line is all it asked of the run's log" "append _log_put" "$(cat "$TMPROOT/ha.count" 2>/dev/null)"
expect_eq "HA2 the second prompt's names none, and says nothing" "0||0" "$(ha)$(wc -c < "$TMPROOT/ha.out" | tr -d ' ')"
# The next pass writes the list again: one act come since, and a mark one gap old.
ha_mark() { sed -E "s/^($1[^ ]*) [0-9]+ /\\1 $(( $(date +%s) - $2 )) /" "$HA_M" > "$TMPROOT/ha.m" && cat "$TMPROOT/ha.m" > "$HA_M"; }
HA_M="$RHH/.bionic/tmp/watch-$SID.handed"; HA_GAP="$(wp_const WATCH_INTERVAL_DEFAULT)"
printf 'GATE\tlead\tanswer the request\nLANDED\tT1\tmark its task completed\n' >> "$HA_L"; touch -t 202001010000 "$HA_M"
expect_eq "HA3 a turn that an agent's end starts carries no prompt: the first tool call hands what came since, the news with it" \
  "0|GATE lead - answer the request
LANDED T1 - mark its task completed|" "$(ha "" PostToolUse)"
expect_eq "HA3.a …once: the next call, and the next prompt, are answered with nothing" "0|| 0||" "$(ha "" PostToolUse) $(ha)"
touch -t 202001010000 "$HA_M"
expect_eq "HA3.b …an agent's own call takes nothing" "0||" "$(ha ',agent_id:"a1"' PostToolUse)"
ha_mark BREAK "$HA_GAP"
expect_eq "HA4 an act still owed one gap after it was handed is handed again, alone" "0|BREAK b.test.sh - open the fix task it names|" "$(ha)"
ha_mark BREAK "$HA_GAP"
expect_eq "HA4.a …and then waits twice as long" "0||" "$(ha)"
ha_mark BREAK $(( HA_GAP * 2 ))
expect_eq "HA4.b …before the third" "0|BREAK b.test.sh - open the fix task it names|" "$(ha)"
printf 'GONE\tT4\tclose its row\t\tdecide:D7\n' >> "$HA_L"
HA_H1="$(ha)"; ha_mark 'decide:D7>GONE' 99999
expect_eq "HA5 an act an open question holds is handed once, since its question is put again" "0|GONE T4 - close its row| 0||" "$HA_H1 $(ha)"
kill "$HA_PID" 2>/dev/null; wait "$HA_PID" 2>/dev/null; rm -f "$BIONIC_GATE_DIR/requests/1"

section "§HOOK-CLEARED: a watcher whose conversation was cleared, or whose CLI has gone, ends silently; a new conversation's start brings its own"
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
wh_cli "$SID"; wh_start "$RHC" Stop; wh_passes "$RHC" 1; kill "$WH_CLI" 2>/dev/null; wait "$WH_CLI" 2>/dev/null; wh_wait 20
expect_eq "HC2 the CLI gone, its file left behind: the watcher exits 0, silent, resting" "0||resting|gone" \
  "$WH_RC|$WH_OUT$WH_ERR|$(wh_field "$RHC" state)|$(wh_field "$RHC" why)"
rm -f "$WP_CFG/sessions/$WH_CLI.json"

section "§ASKED-TURN: the module that starts a turn is inside the plugin's own folder; in a real idle session an agent that hangs starts one, with nothing typed (AC-37.4)"
# fails-when: the module is registered through the linked hooks folder, which Claude Code refuses in a checkout (AT0); its
# timer is removed, so no turn starts (AT1); the turn starts and is not handed the act (AT2).
# AT1 and AT2 run a real session and cost a few cents, so they run only where BIONIC_WALK_STAGED names the folder
# tests/walk/stage.sh staged: BIONIC_WALK_STAGED=<W> bash tests/run.sh --only watch-hook.test.sh
AT_M="$(jq -r '.modules[]' "$BIONIC_HOOKS_DIR/hooks.json")"; AT_F="$BIONIC_SCRIPTS_DIR/payload/${AT_M#../}"
expect_eq "AT0 one module, a file of the plugin's own folder and no link, which reads the watcher's ask" "../scripts/watch.ts|file|1" \
  "$AT_M|$([ -f "$AT_F" ] && [ ! -L "$AT_F" ] && echo file)|$(grep -c 'watch-\${await \$.session.id()}.turn' "$AT_F")"
if [ -z "${BIONIC_WALK_STAGED:-}" ]; then echo "  AT1, AT2 not run: BIONIC_WALK_STAGED names no staged walk"
else
  . "$BIONIC_WALK_STAGED/drv/env.sh" || exit 1
  SID="$(uuidgen | tr 'A-Z' 'a-z')"; RAT="$(make_repo wh-asked)"; new_roster "$RAT"; bound_ago "$RAT"; wh_fast "$RAT"
  AT_P="$(wave_plan_at "$RAT" 'epic-99-fixture/wave-01-fixture.plan.md' "-" "| T1 | 4 | build | the writer's row | implementor | — | 60 | REQ-x | a.sh | active |")"; bind_marker "$RAT" "$AT_P"
  at_turns() { jq -r 'select(.type == "result") | .origin.kind // "typed"' "$TMPROOT/at.jsonl" | paste -sd' ' -; }
  at_took() { [ "$(at_turns)" = "$1" ]; }
  mkfifo "$TMPROOT/at.in"
  ( cd "$RAT" && exec env -i "${NESTED_ENV[@]}" "$BIONIC_WALK_CLAUDE" -p --session-id "$SID" "${NESTED_FLAGS[@]}" --input-format stream-json \
      --output-format stream-json --verbose --debug-file "$W/cap/debug-asked-turn.log" < "$TMPROOT/at.in" > "$TMPROOT/at.jsonl" 2> "$TMPROOT/at.err" ) &
  AT_PID=$!; exec 9> "$TMPROOT/at.in"
  jq -nc '{type:"user",message:{role:"user",content:"Reply with the one word: ready"}}' >&9
  wait_for 90 at_took typed; AT_1="$(at_turns)"
  add_row "$RAT" name=h1 agent_id=ah1 deliverable="$RAT/absent-h1.md" duration="1 hour" launched_at="$(iso_ago 10800)"
  wait_for 240 at_took "typed plugin"
  expect_eq "AT1 one prompt typed; the session idle, the hung agent alone starts the second turn" "typed|typed plugin" "$AT_1|$(at_turns)"
  expect_match "AT2 …which was asked for once, and was handed the act" "*how=asked|kind=NOTIFY|keys=NOTIFY:h1*how=handed|kind=NOTIFY|keys=NOTIFY:h1*" \
    "$(grep -h '|ev=wake|' "$(plan_fixture_log "$AT_P")" | paste -sd' ' -)"
  exec 9>&-; kill "$AT_PID" 2>/dev/null; wait "$AT_PID" 2>/dev/null
  cp "$TMPROOT/at.jsonl" "$W/cap/asked-turn.jsonl"
fi

finish
