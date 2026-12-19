#!/bin/bash
# tests/doctor-restart.test.sh — doctor.sh's "restart needed" row and the tick's restart line
#
# The CLI snapshots hooks, skills, role files and commands at process start. hooks/session-start.sh records what the
# session loaded in `.bionic/tmp/loaded-<sid>.state` (`root=`, `commit=`, `started=`, one `<sha256> <path>` per file).
# `_doctor_restart_stale` re-hashes the recorded set of each live session of THIS project in the tree a restart would
# load and prints one `✗ restart needed` row naming the pid and each class whose hash moved, plus a FIX line; unchanged
# content prints nothing whatever its mtime says, and no record, no session file or another cwd is silent. The same
# reader (`doctor.sh --restart-lines`) names each changed file. The tick asks for a restart only for a file the run still
# loads (the hooks' registry, this skill's page, a role page a pending row takes; never a deleted file), only while no
# agent works, and once; while one works it is held, and its record (`restart-<sid>.state`) gives the sheet its line.
#
# Hermetic: a fixture project, the "live" session being this test's own pid, the plugin tree a fixture git repository
# named by a fixture installed_plugins.json. project_root canonicalises through `pwd -P` (macOS /tmp is /private/tmp), so
# cwd and `root=` use PROJ_REAL. No `printf | grep -q` below: grep exits at the first match and printf can die of SIGPIPE under pipefail.
#
# Usage: bash tests/doctor-restart.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/doctor-tools.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"

command -v jq >/dev/null 2>&1 || { echo "doctor-restart.test.sh: jq is required"; exit 1; }
command -v git >/dev/null 2>&1 || { echo "doctor-restart.test.sh: git is required"; exit 1; }
command -v shasum >/dev/null 2>&1 || command -v sha256sum >/dev/null 2>&1 \
  || { echo "doctor-restart.test.sh: shasum or sha256sum is required"; exit 1; }

TMP="$(mktemp -d /tmp/bionic-doctor-restart.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT
# The tick reaches the gate's store through the verbs it runs: that store is this test's, never the machine's.
export BIONIC_GATE_DIR="$TMP/gate"

CHOME="${TMP}/claude-home"
mkdir -p "${CHOME}/plugins" "${CHOME}/sessions"
PROJ="${TMP}/proj"
mkdir -p "${PROJ}/.bionic/tmp"
PROJ_REAL="$(cd "$PROJ" && pwd -P)"
FIXTURE_RC="${TMP}/dot.zshrc"
: > "$FIXTURE_RC"

LIVE_PID=$$
SID_LIVE="fixture-${LIVE_PID}"
REC="${PROJ}/.bionic/tmp/loaded-${SID_LIVE}.state"


make_plugin_tree() {  # [<dir>] -> dir on stdout (physical)
  local dir="${1:-}"
  if [ -n "$dir" ]; then mkdir -p "$dir"; else dir="$(mktemp -d -p "$TMP")"; fi
  git init -q "$dir" >/dev/null 2>&1
  mkdir -p "$dir/hooks" "$dir/skills/demo" "$dir/agents" "$dir/commands"
  printf '{}' > "$dir/hooks/hooks.json"
  printf 'skill\n' > "$dir/skills/demo/SKILL.md"
  mkdir -p "$dir/skills/canonical-sdlc"; printf 'the skill\n' > "$dir/skills/canonical-sdlc/SKILL.md"
  printf 'role\n' > "$dir/agents/critic.md"
  printf 'command\n' > "$dir/commands/x.md"
  (cd "$dir" && pwd -P)
}

sha_line() {  # <file> -> its sha256
  local out
  if command -v shasum >/dev/null 2>&1; then out="$(shasum -a 256 "$1")"; else out="$(sha256sum "$1")"; fi
  printf '%s' "${out%% *}"
}

REC_STARTED="2026-08-27T14:00:00Z"
write_record() {  # <sid> <tree> [<commit>] -> PROJ/.bionic/tmp/loaded-<sid>.state
  local sid="$1" tree="$2" commit="${3:-}" p
  {
    printf 'root=%s\n' "$tree"
    [ -n "$commit" ] && printf 'commit=%s\n' "$commit"
    printf 'started=%s\n' "$REC_STARTED"
    ( cd "$tree" && { [ -f hooks/hooks.json ] && printf '%s\n' hooks/hooks.json
        find -L skills agents -type f -name '*.md' 2>/dev/null
        find -L commands -maxdepth 1 -type f -name '*.md' 2>/dev/null; } | LC_ALL=C sort ) \
      | while IFS= read -r p; do printf '%s %s\n' "$(sha_line "$tree/$p")" "$p"; done
  } > "${PROJ}/.bionic/tmp/loaded-${sid}.state"
}

write_installed_plugins() {  # <installPath> [<lastUpdated>]
  jq -nc --arg path "$1" --arg at "${2:-}" \
    '{plugins:{"bionic@bionic":[({installPath:$path} + (if $at == "" then {} else {lastUpdated:$at} end))]}}' \
    > "${CHOME}/plugins/installed_plugins.json"
}

BEFORE_MS=1788000000000
write_session() {  # <pid> <cwd>
  jq -nc --arg cwd "$2" --argjson pid "$1" --argjson started "$BEFORE_MS" \
    '{pid:$pid, sessionId:("fixture-" + ($pid|tostring)), cwd:$cwd, startedAt:$started, status:"busy"}' \
    > "${CHOME}/sessions/$1.json"
}

# `touch -t` reads LOCAL time, so the spec comes from `date -r`.
set_mtime() {  # <file> <epoch-seconds>
  touch -t "$(date -r "$2" +%Y%m%d%H%M.%S)" "$1"
}
mtime_of() { stat -f %m "$1" 2>/dev/null || stat -c %Y "$1" 2>/dev/null; }

run_doctor() {
  ( cd "$PROJ" && HOME="$TMP" BIONIC_SHELL_RC="$FIXTURE_RC" \
      BIONIC_CLAUDE_HOME="$CHOME" BIONIC_PLUGIN_ROOT="$PAYLOAD" \
      BIONIC_DOCTOR_PROBE_SECONDS=15 \
      bash "$DOCTOR_SH" < /dev/null 2>&1 )
}
run_lines() {  # -> doctor.sh --restart-lines in PROJ
  ( cd "$PROJ" && HOME="$TMP" BIONIC_SHELL_RC="$FIXTURE_RC" \
      BIONIC_CLAUDE_HOME="$CHOME" BIONIC_PLUGIN_ROOT="$PAYLOAD" \
      bash "$DOCTOR_SH" --restart-lines < /dev/null 2>&1 )
}
POKER="${REPO}/hooks/session-poker.sh"
run_tick() {  # -> the tick's output in PROJ, as this live session (engaged first)
  : > "${PROJ}/.bionic/tmp/engaged-${SID_LIVE}.state"
  ( cd "$PROJ" || exit 9
    rm -f "${PROJ}/.bionic/tmp/tick-digest-${SID_LIVE}.state"
    HOME="$TMP" BIONIC_SHELL_RC="$FIXTURE_RC" BIONIC_CLAUDE_HOME="$CHOME" \
      BIONIC_PLUGIN_ROOT="$PAYLOAD" CLAUDE_CODE_SESSION_ID="$SID_LIVE" bash "$POKER" tick < /dev/null 2>&1 )
}
count_of() {  # <needle> <text> -> lines of text holding needle
  local n=0 l
  while IFS= read -r l; do [[ "$l" == *"$1"* ]] && n=$((n + 1)); done <<< "$2"
  printf '%s' "$n"
}

section "Section 1: a recorded file's content moved — restart needed"

TREE1="$(make_plugin_tree)"
write_installed_plugins "$TREE1"
write_session "$LIVE_PID" "$PROJ_REAL"
write_record "$SID_LIVE" "$TREE1"
printf '{"hooks":{}}' > "$TREE1/hooks/hooks.json"

OUT1="$(run_doctor)"

expect_match "1: the row fires" "*✗ restart needed*" "$OUT1"
expect_match "2: it names the pid and the class whose content moved" \
  "*restart needed*pid ${LIVE_PID} — hooks changed since load*" "$OUT1"
expect_match "3: a fix line tells the operator to exit and restart" \
  "*exit claude and start it again*" "$OUT1"
expect_match "4: the fix line cites what the process loaded, and when" \
  "*pid ${LIVE_PID} loaded hooks at 2026-08-27 14:00Z*" "$OUT1"

section "Section 3: no session file for this cwd — silent"

TREE2="$(make_plugin_tree)"
write_installed_plugins "$TREE2"
write_record "$SID_LIVE" "$TREE2"
printf 'moved\n' > "$TREE2/skills/demo/SKILL.md"
mv "${CHOME}/sessions/${LIVE_PID}.json" "${TMP}/session.parked"
OUT3="$(run_doctor)"
mv "${TMP}/session.parked" "${CHOME}/sessions/${LIVE_PID}.json"
OUT3B="$(run_doctor)"

expect_match "7a: with the session file back, the same fixture fires the row" "*restart needed*pid ${LIVE_PID} — skills*" "$OUT3B"
expect_match "7b: without it, doctor still ran its PROJECT section" "*PROJECT*" "$OUT3"
expect_no_match "7: no restart-needed row with no session file" "*restart needed*" "$OUT3"

section "Section 4: a session file for ANOTHER cwd is ignored"

ELSEWHERE="${TMP}/elsewhere"
mkdir -p "$ELSEWHERE"
ELSEWHERE_REAL="$(cd "$ELSEWHERE" && pwd -P)"
write_session "$LIVE_PID" "$ELSEWHERE_REAL"
OUT4="$(run_doctor)"

expect_match "8a: doctor ran its PROJECT section" "*PROJECT*" "$OUT4"
expect_no_match "8: a session naming a different cwd is not this project's row" \
  "*restart needed*" "$OUT4"
write_session "$LIVE_PID" "$PROJ_REAL"

section "Section 5 §MANIFEST: restart needed is a content difference, named by class (wave-36 T2; D7, AC-1.3)"

TREE5="$(make_plugin_tree)"
write_installed_plugins "$TREE5"
write_record "$SID_LIVE" "$TREE5"
OUT5Q="$(run_doctor)"
TICK5Q="$(run_tick)"
expect_match "MAN-0 precondition: nothing moved, doctor runs its PROJECT section" "*PROJECT*" "$OUT5Q"
expect_no_match "MAN-0b …and the restart row is silent" "*restart needed*" "$OUT5Q"
expect_match "MAN-0c precondition: the tick ran in the fixture (its decision line)" "*poker-tick/v1|*" "$TICK5Q"
expect_no_match "MAN-0d …and prints no restart line" "*restart needed*" "$TICK5Q"

LATE=$(( BEFORE_MS / 1000 + 7200 ))
for f in hooks/hooks.json skills/demo/SKILL.md agents/critic.md commands/x.md; do set_mtime "$TREE5/$f" "$LATE"; done
MOVED=0
for f in hooks/hooks.json skills/demo/SKILL.md agents/critic.md commands/x.md; do
  [ "$(mtime_of "$TREE5/$f")" = "$LATE" ] && MOVED=$((MOVED + 1))
done
expect_eq "MAN-1a precondition: touch -t moved every loaded file's mtime past the session's start" "4" "$MOVED"
OUT51="$(run_doctor)"
TICK51="$(run_tick)"
expect_match "MAN-1b doctor ran its PROJECT section" "*PROJECT*" "$OUT51"
expect_no_match "MAN-1 AC-1.3 an mtime-only change prints no restart row" "*restart needed*" "$OUT51"
expect_match "MAN-1c the tick ran (its decision line)" "*poker-tick/v1|*" "$TICK51"
expect_no_match "MAN-1d …and prints no restart line" "*restart needed*" "$TICK51"

printf 'skill, edited\n' > "$TREE5/skills/demo/SKILL.md"
OUT52="$(run_doctor)"
TICK52="$(run_tick)"
expect_match "MAN-2 AC-1.3 a skill's content moved: the row names skills" \
  "*✗ restart needed*pid ${LIVE_PID} — skills changed since load*" "$OUT52"
expect_match "MAN-2c the tick ran (its decision line)" "*poker-tick/v1|*" "$TICK52"
expect_eq "MAN-2d AC-12.2 …but a page the run does not load asks the tick for no restart" "0" "$(count_of "restart needed" "$TICK52")"
expect_no_match "MAN-2e only the class that moved is named" "*restart needed*pid ${LIVE_PID} — skills, *" "$OUT52"

printf 'skill\n' > "$TREE5/skills/demo/SKILL.md"
OUT53Q="$(run_doctor)"
expect_match "MAN-3a the content back, the mtime new: PROJECT printed" "*PROJECT*" "$OUT53Q"
expect_no_match "MAN-3b …and no restart row" "*restart needed*" "$OUT53Q"
printf 'role, edited\n' > "$TREE5/agents/critic.md"
OUT53="$(run_doctor)"
TICK53="$(run_tick)"
expect_match "MAN-3 a role file's content moved: the row names agents" "*restart needed*pid ${LIVE_PID} — agents changed since load*" "$OUT53"

printf 'role\n' > "$TREE5/agents/critic.md"
printf 'command, edited\n' > "$TREE5/commands/x.md"
OUT54="$(run_doctor)"
TICK54="$(run_tick)"
expect_match "MAN-4 AC-1.3 commands/x.md's content moved: the row names commands" \
  "*restart needed*pid ${LIVE_PID} — commands changed since load*" "$OUT54"

printf '{"edited":1}' > "$TREE5/hooks/hooks.json"
printf 'skill, edited\n' > "$TREE5/skills/demo/SKILL.md"
OUT55="$(run_doctor)"
expect_match "MAN-5 three classes moved: one row names each, in the order hooks, skills, agents, commands" \
  "*restart needed*pid ${LIVE_PID} — hooks, skills, commands changed since load*" "$OUT55"
expect_eq "MAN-5b …one row for the one session" "1" "$(count_of "✗ restart needed" "$OUT55")"

printf '{}' > "$TREE5/hooks/hooks.json"; printf 'skill\n' > "$TREE5/skills/demo/SKILL.md"; printf 'command\n' > "$TREE5/commands/x.md"
rm -f "$TREE5/agents/critic.md"
OUT56="$(run_doctor)"
expect_match "MAN-6 a recorded file removed is a move: the row names agents" \
  "*restart needed*pid ${LIVE_PID} — agents changed since load*" "$OUT56"
printf 'role\n' > "$TREE5/agents/critic.md"

# MAN-7: a registry install newer than the record may be a /reload-plugins, so the line says so; older says nothing.
printf 'skill, edited\n' > "$TREE5/skills/demo/SKILL.md"
write_installed_plugins "$TREE5" "2026-08-27T15:30:00.250Z"
OUT57="$(run_doctor)"
TICK57="$(run_tick)"
write_installed_plugins "$TREE5" "2026-08-27T13:30:00.000Z"
OUT57B="$(run_doctor)"
expect_match "MAN-7c the registry installed before the record: the row still fires" "*restart needed*pid ${LIVE_PID} — skills*" "$OUT57B"
expect_no_match "MAN-7d …and says nothing of a reload" "*reloaded since*" "$OUT57B"
write_installed_plugins "$TREE5"

mv "$REC" "${TMP}/record.parked"
OUT58="$(run_doctor)"
mv "${TMP}/record.parked" "$REC"
OUT58B="$(run_doctor)"
expect_match "MAN-8 the record back, the same fixture fires the row" "*restart needed*pid ${LIVE_PID} — skills*" "$OUT58B"
expect_match "MAN-8b without the record, doctor ran its PROJECT section" "*PROJECT*" "$OUT58"
expect_no_match "MAN-8c …and prints no restart row" "*restart needed*" "$OUT58"

TREE9="$(make_plugin_tree)"
write_installed_plugins "$TREE9"
rm -f "$REC"
printf '{"session_id":"%s","transcript_path":"%s","cwd":"%s","hook_event_name":"SessionStart","source":"startup"}' \
  "$SID_LIVE" "$TMP/t.jsonl" "$PROJ_REAL" \
  | ( cd "$PROJ_REAL" && HOME="$TMP" BIONIC_SHELL_RC="$FIXTURE_RC" BIONIC_CLAUDE_HOME="$CHOME" \
      CLAUDE_CODE_SESSION_ID="$SID_LIVE" CLAUDE_PLUGIN_ROOT="$TREE9" "${REPO}/hooks/session-start.sh" >/dev/null 2>&1 )
OUT59Q="$(run_doctor)"
expect_match "MAN-9b doctor ran its PROJECT section" "*PROJECT*" "$OUT59Q"
expect_no_match "MAN-9c over the hook's own record, nothing moved: no row" "*restart needed*" "$OUT59Q"
printf 'command, edited\n' > "$TREE9/commands/x.md"
OUT59="$(run_doctor)"
expect_match "MAN-9 …and a command edited after it names commands" "*restart needed*pid ${LIVE_PID} — commands changed since load*" "$OUT59"

# MAN-10: a session that loaded an installed version dir restarts into the dir the registry now names; one running a
# checkout in place restarts into the same checkout.
CACHE="${TMP}/cache/bionic/bionic"
OLD="$(make_plugin_tree "$CACHE/1.0.0")"
NEW="$(make_plugin_tree "$CACHE/1.1.0")"
printf 'skill, released\n' > "$NEW/skills/demo/SKILL.md"
write_installed_plugins "$NEW"
write_record "$SID_LIVE" "$OLD"
OUT510="$(run_lines)"
expect_match "MAN-10 a session on installed 1.0.0, the registry at 1.1.0 with a skill moved: the reader names skills" \
  "*${SID_LIVE}*skills*" "$OUT510"
write_record "$SID_LIVE" "$OLD" "0123456789abcdef0123456789abcdef01234567"
OUT510B="$(run_lines)"
OUT510C="$(run_doctor)"
expect_match "MAN-10b the same session run in place: doctor ran its PROJECT section" "*PROJECT*" "$OUT510C"
expect_empty "MAN-10c …and the reader compares the checkout it loaded, which did not move" "$OUT510B"

RF="${PROJ}/.bionic/tmp/roster-${SID_LIVE}.state"
RREC="${PROJ}/.bionic/tmp/restart-${SID_LIVE}.state"
fresh() {  # -> TREE, a new plugin tree installed and recorded as this session's load, no restart record, no roster
  TREE="$(make_plugin_tree)"
  write_installed_plugins "$TREE"
  write_record "$SID_LIVE" "$TREE"
  rm -f "$RREC" "$RF" "${PROJ}/.bionic/tmp/watch-${SID_LIVE}.state"
}
agent_works() {  # -> one row on this session's roster whose writer has not delivered
  { roster_header
    roster_row_fixture session="$SID_LIVE" name=w1 launched_at="$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
      deliverable="$PROJ_REAL/out/w1.md" duration=60; } > "$RF"
}
rec_field() { sed -n "s/.*|$1=\([^|]*\).*/\1/p" "$RREC" 2>/dev/null | head -1; }   # <key> -> its value in the restart record
open_of() { printf '%s\n' "$1" | sed -n 's/^poker-tick\/v1|.*|open=\([0-9]*\).*/\1/p' | head -1; }   # <tick output> -> open=
sheet_line() {  # -> the situation report's restart line for this session
  bash -c '. "$1/patrol.sh" && restart_sheet_line "$2" "$3"' _ "${REPO}/payload/scripts/lib" "$PROJ_REAL" "$SID_LIVE" 2>&1
}

section "Section 6 §USE: a restart is asked for only for a file the run still loads (AC-12.2)"

# One fixture, each change kept as the next is made: the count of restart lines stays 0 until a file the run loads moves.
fresh; printf 'skill, edited\n' > "$TREE/skills/demo/SKILL.md"
expect_match "USE-1 precondition: the reader names the changed file, not only its class" \
  "*${SID_LIVE}*skills*skills/demo/SKILL.md*" "$(run_lines)"
TU1="$(run_tick)"
expect_match "USE-1a the tick ran (its decision line)" "*poker-tick/v1|*" "$TU1"
expect_eq "USE-1b AC-12.2 a skill the run does not load changed: no restart is asked" "0" "$(count_of "restart needed" "$TU1")"
rm -f "$TREE/skills/demo/SKILL.md"
TU2="$(run_tick)"
expect_eq "USE-2 AC-12.2 deleting that unused skill asks for no restart" "0" "$(count_of "restart needed" "$TU2")"
printf 'role, edited\n' > "$TREE/agents/critic.md"
TU3="$(run_tick)"
expect_eq "USE-3 a role page no row still to be dispatched takes (no plan is bound): no restart" "0" "$(count_of "restart needed" "$TU3")"
rm -f "$TREE/hooks/hooks.json"
expect_match "USE-4 precondition: the deleted registry is a move the reader names" "*${SID_LIVE}*hooks, skills, agents*" "$(run_lines)"
TU4="$(run_tick)"
expect_eq "USE-4a a deleted file is loaded by nothing: no restart" "0" "$(count_of "restart needed" "$TU4")"
printf 'the skill, edited\n' > "$TREE/skills/canonical-sdlc/SKILL.md"
TU5="$(run_tick)"
expect_eq "USE-5 this skill's own page changed, no agent working: one restart line" "1" "$(count_of "restart needed" "$TU5")"
expect_match "USE-5a …naming that file alone and what the restart gives" \
  "*restart needed — skills/canonical-sdlc/SKILL.md changed since this session loaded it (pid*a restart gives this skill's page as it now stands*" "$TU5"

# The role a pending row takes is the one its dispatch takes (lib/units.sh `units_kind_role`); a landed row takes none.
RP="$(plan_fixture "$PROJ/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave \
  "| T1 | 4 | build | still to come · complexity: complex | — | — | — | 30 | REQ-1 | lib/a.sh | — | — | pending |" \
  "| T2 | 4 | build | done · complexity: standard | w-T2 | — | — | 30 | REQ-1 | lib/b.sh | — | — | landed |")"
RU="$(bash -c '. "$1/patrol.sh" && restart_used "$2" agents/critic.md agents/implementor.md agents/senior-implementor.md commands/x.md hooks/hooks.json skills/canonical-sdlc/SKILL.md skills/demo/SKILL.md' \
  _ "${REPO}/payload/scripts/lib" "$RP" 2>&1)"
expect_eq "USE-6 of seven changed files the run loads three: the role page of the pending row, the registry, this skill's page" \
  "agents/senior-implementor.md	the senior-implementor page for T1
hooks/hooks.json	the hooks as they now stand
skills/canonical-sdlc/SKILL.md	this skill's page as it now stands" "$RU"
rm -rf "$PROJ/.bionic/docs"

section "Section 7 §QUIET: held while an agent works, shown as waiting, raised once at the first tick with none (AC-12.1, AC-12.3, AC-12.4)"

fresh; printf '{"hooks":{"x":1}}' > "$TREE/hooks/hooks.json"; agent_works
TQ1="$(run_tick)"
expect_eq "QUI-1 precondition: the tick counts the one agent working" "1" "$(open_of "$TQ1")"
expect_eq "QUI-1a AC-12.1 the registry changed while an agent works: no restart is asked" "0" "$(count_of "restart needed" "$TQ1")"
expect_eq "QUI-1b …the record holds it waiting, with the count and the file" "held|1|hooks/hooks.json" \
  "$(rec_field state)|$(rec_field agents)|$(rec_field files)"
expect_match "QUI-1c AC-12.4 the situation report shows it waiting, with the count of agents" \
  "restart: waiting — hooks/hooks.json changed since this session loaded it; held while 1 agent works, as of *" "$(sheet_line)"
rm -f "$RF"
TQ2="$(run_tick)"
expect_eq "QUI-2 precondition: no agent works now" "0" "$(open_of "$TQ2")"
expect_eq "QUI-2a AC-12.3 at the first tick with none it is raised, once" "1" "$(count_of "restart needed" "$TQ2")"
expect_match "QUI-2b …naming the file, what the restart gives and the one command that resumes the run" \
  "*restart needed — hooks/hooks.json changed since this session loaded it (pid ${LIVE_PID}); a restart gives the hooks as they now stand. Exit claude, then resume the run with: claude --resume ${SID_LIVE}*" "$TQ2"
TQ3="$(run_tick)"
expect_match "QUI-3 the tick after it ran (its decision line)" "*poker-tick/v1|*" "$TQ3"
expect_eq "QUI-3a AC-12.3 …and does not raise it again" "0" "$(count_of "restart needed" "$TQ3")"
expect_match "QUI-3b the situation report shows it asked, with the command" \
  "restart: asked at * — hooks/hooks.json changed since this session loaded it; resume the run with: claude --resume ${SID_LIVE}" "$(sheet_line)"
printf 'command, edited\n' > "$TREE/commands/x.md"
TQ4="$(run_tick)"
expect_match "QUI-4 precondition: the reader now names a command too" "*${SID_LIVE}*hooks, commands*" "$(run_lines)"
expect_eq "QUI-4a a change the run does not load beside the told one raises nothing again" "0" "$(count_of "restart needed" "$TQ4")"
printf 'the skill, edited\n' > "$TREE/skills/canonical-sdlc/SKILL.md"
TQ5="$(run_tick)"
expect_match "QUI-5 a second file the run loads changed: it is raised for the two" \
  "*restart needed — hooks/hooks.json, skills/canonical-sdlc/SKILL.md changed since this session loaded them*" "$TQ5"
printf '{}' > "$TREE/hooks/hooks.json"
printf 'the skill\n' > "$TREE/skills/canonical-sdlc/SKILL.md"; printf 'command\n' > "$TREE/commands/x.md"
TQ6="$(run_tick)"
expect_match "QUI-6 the content back: the tick ran" "*poker-tick/v1|*" "$TQ6"
expect_eq "QUI-6a …and the record is gone, the sheet silent" "no|" "$([ -e "$RREC" ] && echo yes || echo no)|$(sheet_line)"

section "Section 8 §WATCH: the watcher wakes on a restart the session was not told, never while an agent works"

# An unchanged print wakes no pass on its own, so the pass owes the restart until the session's own tick has said it.
WATCH_HOOK="${REPO}/hooks/watch.sh"
printf 'watch-interval: 1s\n' > "${PROJ}/.bionic/config.yaml"
run_watch() {  # [env assignment...] -> WRC, WERR (stderr), WOUT; bounded at 60 s
  local p i=0
  jq -nc --arg s "$SID_LIVE" --arg c "$PROJ_REAL" '{session_id:$s,cwd:$c,hook_event_name:"Stop",stop_hook_active:false}' > "$TMP/watch.in"
  ( cd "$PROJ" && exec env -u CLAUDE_CODE_SESSION_ID HOME="$TMP" BIONIC_SHELL_RC="$FIXTURE_RC" BIONIC_CLAUDE_HOME="$CHOME" \
      BIONIC_PLUGIN_ROOT="$PAYLOAD" "$@" bash "$WATCH_HOOK" < "$TMP/watch.in" ) > "$TMP/watch.out" 2> "$TMP/watch.err" &
  p=$!
  while kill -0 "$p" 2>/dev/null && [ "$i" -lt 600 ]; do sleep 0.1; i=$((i + 1)); done
  if kill -0 "$p" 2>/dev/null; then
    kill "$p" 2>/dev/null; wait "$p" 2>/dev/null
    WRC=124 # clock-wait: the bound is the watchdog on a hook that must return, not a wait for an event
  else wait "$p" 2>/dev/null; WRC=$?; fi
  WOUT="$(cat "$TMP/watch.out")"; WERR="$(cat "$TMP/watch.err")"
}
fresh; printf '{"hooks":{"x":1}}' > "$TREE/hooks/hooks.json"; agent_works
run_watch BIONIC_WATCH_DEADLINE=3
expect_match "WAT-1 precondition: an agent out, the watcher ends its span waking once, to renew" "bionic watch: RENEW - *" "$WERR"
expect_no_match "WAT-1a AC-12.1 …and no line it says asks for the restart due while the agent works" "*restart*" "$WERR"
rm -f "$RF" "${PROJ}/.bionic/tmp/watch-${SID_LIVE}.state"
run_watch
expect_eq "WAT-2 the agent gone: the watcher exits with the wake code" "2" "$WRC"
expect_match "WAT-2a …its one line names the file and has the session's tick say the rest" \
  "bionic watch: restart hooks/hooks.json - run session-poker.sh tick and tell the person its restart line*" "$WERR"
expect_eq "WAT-2b …one line, and nothing on stdout" "1|" "$(count_of "bionic watch" "$WERR")|$WOUT"
TW="$(run_tick)"
expect_eq "WAT-3 the session's tick then says it, once" "1" "$(count_of "restart needed" "$TW")"
rm -f "${PROJ}/.bionic/tmp/watch-${SID_LIVE}.state"
run_watch BIONIC_WATCH_DEADLINE=3
expect_eq "WAT-3a told by the session's tick, a new watcher wakes on it no more: it ends at its limit, quietly" "0|" "$WRC|$WERR"
rm -f "${PROJ}/.bionic/config.yaml"

finish
