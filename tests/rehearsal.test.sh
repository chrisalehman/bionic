#!/bin/bash
# The clean run state, reached by playing a small run forward through the real commands.
#
#   §CLEAN            mid-build, nothing owed: the sheet says so
#   §TRUE             the person accepting the release reads a pace taken in minutes, a close that is not
#                     weeks out, a held task naming what it waits on, and a card head with no invented wave
#   §FACTS            three goals declared, met, not met and not measured; a close at 1× under three landings;
#                     the suites and the whole run named
#   §SEALED           after every verb and landing the run's log is the tool's copy, and its gate reads no change
#   §GATE             a rehearsed world whose own gate is full stops at its landing's WAITING
# Usage: bash tests/rehearsal.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0
RH_LOADED=0
# shellcheck source=/dev/null
. "$(dirname "$0")/lib/rehearsal.sh" && RH_LOADED=1
[ -n "${WORLD_ROOT:-}" ] || . "$(dirname "$0")/lib/world.sh"
# shellcheck source=/dev/null
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/width.sh"
# shellcheck source=/dev/null
. "$(dirname "$0")/lib/rehearsal-read.sh"

section "§CLEAN: mid-build, nothing owed"
# fails-when: the state is not reached through the commands, its sheet shows an ask, or its card fails its check.
rt_state clean
expect_eq "CL-1 rehearse reaches the state and prints the sandbox's plan (exit 0)" "0|yes" \
  "$RT_RC|$([ -f "$RT_PLAN" ] && echo yes)"
if [ "$RT_RC" = 0 ]; then
  expect_eq "CL-1b …through the build row's ready, the release row launched" "yes|yes" \
    "$([ "$(rt_ran 'spawn-worktree.sh ready')" -ge 1 ] && echo yes)|$([ "$(rt_ran 'dispatch event')" -ge 2 ] && echo yes)"
  rt_sheet_and_card CL "" "" ""
fi


section "§TRUE: the sheet of the clean state reads true to the person who accepts the release on it"
# The plan is approved when the rehearsal starts, as a person approves it just before the build.
# fails-when: the plan carries an approval from weeks before, so the pace reads hundreds of hours; a held task says it is building; the head names a wave the plan lacks.
rt_true_state clean

section "§FACTS: the sheet's facts read true: every line a measurement naming what it measures, its unit and its source; every goal the plan declares, a close not scaled by fewer than three landed tasks, the suites and the whole run named"
# The plan declares three goals measured by records: one written passing, one failing, one never written.
# fails-when: a measured line names no measure, unit and source; a goal reads another status; a landed task scales the close; a failed review counts twice; a note counts reads it leaves out.
rt_facts_state clean

section "§SEALED: every verb and landing of the rehearsed run leaves its log the tool's copy, and its gate reads no change"
# fails-when: a writer of the run's log, a verb or a landing, writes a line outside the appender, so the log is not its copy.
SE="$WORLD_ROOT/clean/copies"; SE_GATE() { jq -n --arg s "$WORLD_SID" --arg c "$RT_ROOT" '{session_id:$s, cwd:$c, hook_event_name:"PreToolUse",
  tool_name:"Bash", tool_input:{command:"git commit -m x"}}' | (cd "$RT_ROOT" && CLAUDE_CODE_SESSION_ID="$WORLD_SID" CLAUDE_PROJECT_DIR= \
  bash "$RT_ROOT/hooks/bash-walls.sh" 2>&1 >/dev/null) | head -1; }
expect_eq "SE-1 the build row's landing left the run's log its copy" "the build row says ready|same" "$(/usr/bin/grep '^the build row says ready|' "$SE")"
expect_eq "SE-2 …and no command of the run left it anything but its copy or with none" "" "$(/usr/bin/grep -v '|same$' "$SE" | /usr/bin/grep -v '|none$')"
expect_eq "SE-3 a commit through the sandbox's gate is not refused for a change" "" "$(SE_GATE | /usr/bin/grep 'outside the tool\|is gone')"
SE_L="$RT_ROOT/.bionic/docs/record/wave-x/run.log"; printf 'run/v1|ev=step|n=9|at=z\n' >> "$SE_L"; SE_G="$(SE_GATE)"
expect_eq "SE-3b …nor once a line is added by hand, which its read moves aside" "|0|1" \
  "$(printf '%s' "$SE_G" | /usr/bin/grep 'outside the tool\|is gone')|$(/usr/bin/grep -c '|n=9|at=z' "$SE_L")|$(/usr/bin/grep -c '|n=9|at=z' "$SE_L.hand" 2>/dev/null)"

section "§GATE: a rehearsed world whose own gate is full stops at the build row's landing"
# fails-when: the rehearsal takes a queued row as a landing, or its world's gate ignores its own config.
mkdir -p "$WORLD_ROOT/full/config/bionic" && printf '1\n' > "$WORLD_ROOT/full/config/bionic/share"
GA_RC=0; ( RH_WITHIN=5 rehearse single-verify "$WORLD_ROOT/full" ) > /dev/null 2> "$WORLD_ROOT/full.err" || GA_RC=$?
expect_eq "GA-1 a share of 1% under 30% used admits nothing: rehearse stops (exit 1)" "1" "$GA_RC"
expect_contains "GA-1b …at the build row's ready, whose carry never ended, read from its line, not its exit" "the build row says ready did not land: UNCARRIED T1 " "$(cat "$WORLD_ROOT/full.err")"

finish
