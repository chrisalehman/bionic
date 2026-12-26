#!/bin/bash
# tests/doctor-walls.test.sh — doctor's `walls` row.
#
# Doctor verifies every fail-closed wall's library resolves and prints a row with a repair-phrased FIX line before the
# first refusal; intact → clean. The five PreToolUse|Bash walls are functions of payload/scripts/lib/walls.sh, each
# declaring the libraries it sources; doctor resolves them through the idiom itself (`bionic_loader_pin` with `$0` set
# to the carrier hook's path), so the row cannot disagree with the wall at fire time.
#
# The fixture is a copy of the payload (`cp -RL`, since payload/hooks is a symlink to hooks/) with one library deleted,
# doctor pointed at it through BIONIC_PLUGIN_ROOT. HOME and BIONIC_PLUGINS_DIR are overridden so the loader's marketplace
# and cache candidates find an empty registry; the real ~/.claude would heal the damage. No `printf | grep -q` below.
#
# Usage: bash tests/doctor-walls.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/doctor-tools.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

expect_true "payload/scripts/doctor.sh exists" test -f "$DOCTOR_SH"

PLUG="${TMP}/plug"
mkdir -p "$PLUG"
cp -RL "${PAYLOAD}/." "$PLUG/" 2>/dev/null

expect_true "the fixture tree carries the wall hook" \
  test -f "$PLUG/hooks/bash-walls.sh"
expect_true "the fixture tree carries its own library" test -f "$PLUG/scripts/lib/git-argv.sh"

EMPTY_PLUGINS="${TMP}/no-plugins"
mkdir -p "$EMPTY_PLUGINS"

FIXTURE_RC="${TMP}/dot.zshrc"
: > "$FIXTURE_RC"



BIN="${TMP}/toolbox"
BIN_NO_CLAUDE="${TMP}/toolbox-no-claude"
_TOOLS_MISSING="$(make_tool_dir "$BIN" yes)$(make_tool_dir "$BIN_NO_CLAUDE" no)"
if [ -z "$_TOOLS_MISSING" ]; then ok "T0: the fixture's tool directory carries every program doctor runs"
else no "T0: a program doctor runs is missing from the fixture's tool directory" "$_TOOLS_MISSING"; fi

run_doctor() {  # -> doctor's whole output
  ( cd "$REPO" && HOME="$TMP" PATH="$BIN" BIONIC_SHELL_RC="$FIXTURE_RC" \
      BIONIC_CLAUDE_HOME="$TMP/claude-home" BIONIC_PLUGIN_ROOT="$PLUG" \
      BIONIC_PLUGINS_DIR="$EMPTY_PLUGINS" BIONIC_DOCTOR_PROBE_SECONDS=15 \
      bash "$DOCTOR_SH" < /dev/null 2>&1 )
}

mkdir -p "$TMP/claude-home/plugins"

# The row glyph is three bytes and one column, and awk's `.` matches a character only under a UTF-8 locale; `[^ ]+` is
# locale-proof.
walls_rows() {  # <full-output> -> the walls summary row and any per-wall rows
  printf '%s\n' "$1" | awk '/^  [^ ]+ wall/'
}

section "Section 2: one library deleted — the two walls that want it go red"
# Two of five: protect-database wants neither library this suite deletes.

rm -f "$PLUG/scripts/lib/git-argv.sh"

OUT2="$(run_doctor)"
ROWS2="$(walls_rows "$OUT2")"

expect_match "4: the summary row drops to three of six and is a cross" "*✗ walls*3/6*" "$ROWS2"
expect_match "5: protect-main is named with the library it wanted" \
  "*protect-main*git-argv.sh*" "$ROWS2"
expect_match "6: the evidence gate is named with the library it wanted" \
  "*canonical-sdlc-evidence-gate*git-argv.sh*" "$ROWS2"
expect_no_match "7: a wall whose library is intact is not named" \
  "*background-suite-guard*" "$ROWS2"

# A wall that cannot reach its library is a broken install: the party is the CLI, and the route is read from the wall's
# own row in lib/checks.sh, not pinned here.
WALL_ROUTE="$( . "$PLUG/scripts/lib/checks.sh" >/dev/null 2>&1; bionic_check_hint wall-library )"
expect_true "8: the wall's own table row names a repair route (the row below is not vacuous)" \
  test -n "$WALL_ROUTE"
expect_match "8: the FIX section carries the repair-phrased line" \
  "*protect-main*cannot load*git-argv.sh*→ ${WALL_ROUTE}*" "$OUT2"
expect_no_match "8: …and never setup's phantom repair verb" \
  "*/bionic:setup — repair*" "$OUT2"

section "Section 3: the second library deleted — all four go red"

rm -f "$PLUG/scripts/lib/cmd-class.sh"

OUT3="$(run_doctor)"
ROWS3="$(walls_rows "$OUT3")"

expect_match "9: five of the six no longer resolve" "*✗ walls*1/6*" "$ROWS3"
expect_no_match "9: …and the one that wants neither deleted library is not named" \
  "*protect-database*" "$ROWS3"
expect_match "10: farm-out-reminder is named with cmd-class.sh" \
  "*farm-out-reminder*cmd-class.sh*" "$ROWS3"
expect_match "11: background-suite-guard is named with cmd-class.sh" \
  "*background-suite-guard*cmd-class.sh*" "$ROWS3"

section "Section 3b: the permission-answer hook is in the census (wave-25, REQ-7, AC-7.3)"

# The sixth entry is a hook, not a wall function (hooks/permission-answer.sh is standalone). With only roster.sh deleted
# the five walls stay green and the one red row is this hook's, named with the file it wanted.
PLUG_PA="${TMP}/plug-pa"
mkdir -p "$PLUG_PA"
cp -RL "${PAYLOAD}/." "$PLUG_PA/" 2>/dev/null
expect_true "3b.0: the fixture copy carries the hook and the library this section deletes" \
  test -f "$PLUG_PA/hooks/permission-answer.sh" -a -f "$PLUG_PA/scripts/lib/roster.sh"
rm -f "$PLUG_PA/scripts/lib/roster.sh"
OUT_PA="$(PLUG="$PLUG_PA" run_doctor)"
ROWS_PA="$(walls_rows "$OUT_PA")"
expect_match "3b.1: the summary row counts the hook: five of six" "*✗ walls*5/6*" "$ROWS_PA"
expect_match "3b.2: the broken loader is named with the file it wanted" \
  "*permission-answer*cannot load*roster.sh*" "$ROWS_PA"
expect_no_match "3b.3: no wall function is named (they are intact)" "*protect-main*" "$ROWS_PA"
expect_match "3b.4: the FIX section carries the line" "*permission-answer*cannot load*roster.sh*" "$OUT_PA"

section "Section 6: the page and the table's row read ONE wall verdict (Step-6 review B-2)"

# `bionic_check_wall_state` is the one implementation of the row's two questions: here every wall is unloadable and none
# is missing.
wall_ask() {  # <expression> -> what checks.sh answers on THIS fixture's payload root
  ( cd "$REPO" && HOME="$TMP" PATH="$BIN" BIONIC_SHELL_RC="$FIXTURE_RC" \
      BIONIC_CLAUDE_HOME="$TMP/claude-home" BIONIC_PLUGIN_ROOT="$PLUG" \
      BIONIC_PLUGINS_DIR="$EMPTY_PLUGINS" \
      bash -c '. "$1" >/dev/null 2>&1 || exit 9; eval "$2"' _ \
      "$PLUG/scripts/lib/checks.sh" "$1" 2>/dev/null )
}

expect_eq "14.1: the row's per-wall verdict names the same library the page named" \
  "unloadable=git-argv.sh" "$(wall_ask 'bionic_check_wall_state protect-main')"
expect_match "14.2: …and the page it was taken from said exactly that" \
  "*protect-main*cannot load*git-argv.sh*" "$ROWS3"
expect_match "14.3: the wanted basenames come from the hook itself, not from a list here" \
  "*git-argv.sh*" "$(wall_ask "bionic_check_wall_want '$PLUG/hooks/bash-walls.sh'")"
expect_match "14.4: the loader probe answers with an empty library and names the one it wanted" \
  "lib=|missing=git-argv.sh*" "$(wall_ask "bionic_check_wall_probe '$PLUG/hooks/bash-walls.sh' git-argv.sh")"
expect_eq "14.5: the wall-payload row is quiet — no wall hook is missing here" \
  "no" "$(wall_ask 'bionic_check_fires wall-payload && echo yes || echo no')"
expect_eq "14.6: …while the wall-library row fires, which is what the page reported" \
  "yes" "$(wall_ask 'bionic_check_fires wall-library && echo yes || echo no')"
cp "${PAYLOAD}/scripts/lib/git-argv.sh" "$PLUG/scripts/lib/git-argv.sh"
expect_eq "14.7: restoring the library flips that wall's verdict to ok" \
  "ok" "$(wall_ask 'bionic_check_wall_state protect-main')"
expect_match "14.8: …and doctor's page stops naming that wall on the same tree" \
  "*background-suite-guard*" "$(walls_rows "$(run_doctor)")"
expect_no_match "14.9: …while protect-main is no longer named at all" \
  "*protect-main*" "$(walls_rows "$(run_doctor)")"
rm -f "$PLUG/hooks/bash-walls.sh"
expect_eq "14.10: with the hook file itself gone the verdict is missing, not unloadable" \
  "missing" "$(wall_ask 'bionic_check_wall_state protect-main')"
expect_eq "14.11: …and the wall-payload row is what fires for it" \
  "yes" "$(wall_ask 'bionic_check_fires wall-payload && echo yes || echo no')"
expect_match "14.12: …which is the line doctor prints for that state" \
  "*protect-main*not in this payload*" "$(run_doctor)"

section "Section 7: a payload missing a library doctor sources prints a route, not a shell trace (Walk-D3)"

# A payload without lib/checks.sh gets a named file and a reinstall route from setup.sh; doctor must too, not shell
# diagnostics and status 1. Its own copy, since the sections above deleted libraries out of $PLUG.
PLUG_INT="${TMP}/plug-integrity"
mkdir -p "$PLUG_INT"
cp -RL "${PAYLOAD}/." "$PLUG_INT/" 2>/dev/null

INT_OUT="${TMP}/integrity-stdout.txt"
INT_ERR="${TMP}/integrity-stderr.txt"
# The copy's own doctor.sh runs: `DOCTOR_LIB` derives from `${BASH_SOURCE[0]}` with no env override.
run_copy_doctor() {  # -> the exit status; stdout in $INT_OUT, stderr in $INT_ERR
  ( cd "$REPO" && HOME="$TMP" PATH="$BIN" BIONIC_SHELL_RC="$FIXTURE_RC" \
      BIONIC_CLAUDE_HOME="$TMP/claude-home" BIONIC_PLUGIN_ROOT="$PLUG_INT" \
      BIONIC_PLUGINS_DIR="$EMPTY_PLUGINS" BIONIC_DOCTOR_PROBE_SECONDS=15 \
      bash "$PLUG_INT/scripts/doctor.sh" < /dev/null > "$INT_OUT" 2> "$INT_ERR" )
  echo $?
}

INT_RC_OK="$(run_copy_doctor)"
expect_status "17.1: an intact payload copy renders and exits 0" "0" "$INT_RC_OK"
expect_match "17.2: …with the report on stdout" \
  "*Bionic Doctor — payload*" "$(cat "$INT_OUT")"
expect_no_regex "17.3: …and nothing shaped like an interpreter diagnostic on stderr" \
  "line [0-9]+:" "$(cat "$INT_ERR")"

rm -f "$PLUG_INT/scripts/lib/checks.sh"
INT_RC_BAD="$(run_copy_doctor)"
INT_ERR_BAD="$(cat "$INT_ERR")"
expect_ne "17.4: a payload copy without lib/checks.sh does not exit 0" "0" "$INT_RC_BAD"
expect_match "17.5: …it names the file it could not find" \
  "*scripts/lib/checks.sh — the payload looks incomplete.*" "$INT_ERR_BAD"
expect_match "17.6: …and the reinstall route, the same one setup prints" \
  "*claude plugin install bionic@bionic*" "$INT_ERR_BAD"
expect_no_regex "17.7: …and no interpreter diagnostic anywhere in it" \
  "line [0-9]+:" "$INT_ERR_BAD"
expect_empty "17.8: …and no half-rendered page on stdout" "$(cat "$INT_OUT")"

cp "${PAYLOAD}/scripts/lib/checks.sh" "$PLUG_INT/scripts/lib/checks.sh"
rm -f "$PLUG_INT/scripts/lib/root.sh"
INT_RC_ROOT="$(run_copy_doctor)"
INT_ERR_ROOT="$(cat "$INT_ERR")"
expect_ne "17.9: a copy without lib/root.sh does not exit 0 either" "0" "$INT_RC_ROOT"
expect_match "17.10: …and names that file, not the previous one" \
  "*scripts/lib/root.sh — the payload looks incomplete.*" "$INT_ERR_ROOT"
expect_no_regex "17.11: …with no interpreter diagnostic there either" \
  "line [0-9]+:" "$INT_ERR_ROOT"

cp "${PAYLOAD}/scripts/lib/root.sh" "$PLUG_INT/scripts/lib/root.sh"
INT_RC_BACK="$(run_copy_doctor)"
expect_status "17.12: restoring the library brings the report and exit 0 back" "0" "$INT_RC_BACK"
expect_match "17.13: …and the page is there again" \
  "*Bionic Doctor — payload*" "$(cat "$INT_OUT")"


section "Section 8: setup's own payload guard, over the same copy (Step-6 recheck A-1/R-1)"

# A payload with no check table gives setup.sh's reinstall route and a non-zero status, never an empty roster and exit 0;
# the copy's own setup.sh runs, since BIONIC_LIB_DIR would test the override, not the payload.
run_copy_setup_list() {  # -> the exit status; stdout in $INT_OUT, stderr in $INT_ERR
  ( cd "$REPO" && HOME="$TMP" PATH="$BIN" BIONIC_SHELL_RC="$FIXTURE_RC" \
      BIONIC_CLAUDE_HOME="$TMP/claude-home" BIONIC_PLUGIN_ROOT="$PLUG_INT" \
      BIONIC_PLUGINS_DIR="$EMPTY_PLUGINS" \
      bash "$PLUG_INT/scripts/setup.sh" --list < /dev/null > "$INT_OUT" 2> "$INT_ERR" )
  echo $?
}

SET_RC_OK="$(run_copy_setup_list)"
SET_OUT_OK="$(cat "$INT_OUT")"
expect_status "18.1: an intact payload copy lists its roster and exits 0" "0" "$SET_RC_OK"
expect_match "18.2: …with the names on stdout, from the check table" \
  "*claude-proxy*" "$SET_OUT_OK"
expect_no_regex "18.3: …and nothing shaped like an interpreter diagnostic on stderr" \
  "line [0-9]+:" "$(cat "$INT_ERR")"

rm -f "$PLUG_INT/scripts/lib/checks.sh"
SET_RC_BAD="$(run_copy_setup_list)"
SET_ERR_BAD="$(cat "$INT_ERR")"
expect_ne "18.4: a payload copy without lib/checks.sh does not exit 0" "0" "$SET_RC_BAD"
expect_match "18.5: …it names the file it could not find" \
  "*scripts/lib/checks.sh — the payload looks incomplete.*" "$SET_ERR_BAD"
expect_match "18.6: …and the reinstall route, the same one doctor prints" \
  "*claude plugin install bionic@bionic*" "$SET_ERR_BAD"
expect_no_regex "18.7: …and no interpreter diagnostic anywhere in it" \
  "line [0-9]+:" "$SET_ERR_BAD"
expect_empty "18.8: …and no roster on stdout for a caller to believe" "$(cat "$INT_OUT")"

cp "${PAYLOAD}/scripts/lib/checks.sh" "$PLUG_INT/scripts/lib/checks.sh"
SET_RC_BACK="$(run_copy_setup_list)"
expect_status "18.9: restoring the library brings the roster and exit 0 back" "0" "$SET_RC_BACK"
expect_match "18.10: …and the names are there again" \
  "*claude-proxy*" "$(cat "$INT_OUT")"

section "§START-COST: the page prints what a program start costs and names each timed wall that would overrun at it"
# fails-when: the page prints no cost, names a wall that fits, omits one that does not, or reads a wall's limit, margin or
# starts from anywhere but the shipped ceilings table (scripts/lib/ceilings.sh).
PLUG_SC="${TMP}/plug-start-cost"
mkdir -p "$PLUG_SC"
cp -RL "${PAYLOAD}/." "$PLUG_SC/" 2>/dev/null
sc_table() {  # <wall starts> -> the shipped table with three hooks counted, the wall at that many starts
  sed -i.bak -e "s/^SC_CEILING=.*/SC_CEILING=\"wall=$1 stop=100 dispatch=300\"/" \
    -e 's/^SC_HOOK_FILE=.*/SC_HOOK_FILE="wall=bash-walls stop=stop dispatch=dispatch-preflight"/' "$PLUG_SC/scripts/lib/ceilings.sh"
}
sc_table 300
cost_rows() {  # <full-output> -> the start-cost summary row and any slow-wall rows
  printf '%s\n' "$1" | awk '/^  [^ ]+ (starts|slow-wall) /'
}
SC_LIMITS="$(. "$PLUG_SC/scripts/lib/ceilings.sh" && sc_deadline wall && printf '%s ' "$SC_S" && sc_deadline dispatch && printf '%s' "$SC_S")"
expect_eq "SC-0 the table's deadlines are read (14 s less 3 for the wall, 25 s less 3 for dispatch)" "11 22" "$SC_LIMITS"

OUT_SC="$(BIONIC_DOCTOR_START_MS=60 PLUG="$PLUG_SC" run_doctor)"; ROWS_SC="$(cost_rows "$OUT_SC")"
expect_match "SC-1 a planted 60 ms start prints the cost on a cross row" "*✗ starts*60.0 ms*" "$ROWS_SC"
expect_match "SC-2 …and names the wall whose 300 starts leave 11 s and take 18 s" "*✗ slow-wall*wall*300 starts*18.0 s*11 s*" "$ROWS_SC"
expect_no_match "SC-3 …a wall whose starts fit (stop, 100 starts, 6 s of 7 s) is not named" "*slow-wall*stop*" "$ROWS_SC"
expect_no_match "SC-4 …nor one with the room (dispatch, 300 starts, 18 s of 22 s)" "*slow-wall*dispatch*" "$ROWS_SC"
expect_match "SC-5 …and the FIX section carries the wall's line" "*wall would overrun its 14 s limit*" "$OUT_SC"

OUT_SC_FAST="$(BIONIC_DOCTOR_START_MS=1 PLUG="$PLUG_SC" run_doctor)"; ROWS_SC_FAST="$(cost_rows "$OUT_SC_FAST")"
expect_match "SC-6 a planted 1 ms start prints the cost on a tick row" "*✓ starts*1.0 ms*" "$ROWS_SC_FAST"
expect_no_match "SC-7 …and names no wall" "*slow-wall*" "$ROWS_SC_FAST"
expect_no_match "SC-8 …and no wall's FIX line" "*would overrun*" "$OUT_SC_FAST"

sed -i.bak '/^SC_LIMIT=/s/dispatch=25/dispatch=15/' "$PLUG_SC/scripts/lib/ceilings.sh"
expect_eq "SC-9 the table now registers dispatch at 15 s (the plant proved)" "1" "$(/usr/bin/grep -c '^SC_LIMIT=.* dispatch=15 ' "$PLUG_SC/scripts/lib/ceilings.sh")"
OUT_SC_LIM="$(BIONIC_DOCTOR_START_MS=60 PLUG="$PLUG_SC" run_doctor)"
expect_match "SC-9 a limit lowered in the table names the wall it now overruns" "*✗ slow-wall*dispatch*300 starts*12 s*" "$(cost_rows "$OUT_SC_LIM")"

sc_table 600
expect_match "SC-10 a table with 600 starts for the wall moves its time to 36.0 s" "*slow-wall*wall*600 starts*36.0 s*" \
  "$(cost_rows "$(BIONIC_DOCTOR_START_MS=60 PLUG="$PLUG_SC" run_doctor)")"

expect_regex "SC-11 an unplanted run prints a measured cost in tenths of a millisecond" "starts +[0-9]+\.[0-9] ms" \
  "$(cost_rows "$(PLUG="$PLUG_SC" run_doctor)")"

section "§HIDDEN-ACT: an act written after a \$'…' word is judged as its plain form"
# fails-when: lib/git-argv.sh ends a $'…' word at its \' (HA-1), reads its text undecoded (HA-2) or a heredoc's $'…' tag
# with the $ (HA-3), takes $$ and a quote for one (HA-4); or lib/cmd-class.sh reads a comment as code (HA-5).
ha_h="$(cd "$TMP" && pwd -P)/ha"; ha_r="$ha_h/r"; mkdir -p "$ha_h/bin" "$ha_r/.bionic/tmp"; : > "$ha_r/.bionic/tmp/engaged-ha.state"
for p in gh curl; do printf '#!/bin/sh\nexit 1\n' > "$ha_h/bin/$p"; chmod +x "$ha_h/bin/$p"; done
for p in "$ha_r" "$ha_h/o"; do git init -q -b main "$p"; git -C "$p" -c user.name=x -c user.email=x@x commit -q --allow-empty -m x; git -C "$p" checkout -qb w; done
ha() {  # <command> [<agent id>] -> the real hook's exit and its question or refusal; it is handed text and runs none of it
  local n o rc
  for n in 1 2 3; do rc=0; o="$(jq -nc --arg c "$1" --arg a "${2:-}" --arg d "$ha_r" '{session_id: "ha", cwd: $d, hook_event_name: "PreToolUse", tool_name: "Bash",
    tool_use_id: "ha", tool_input: {command: $c}} + (if $a == "" then {} else {agent_id: $a} end)' | (cd "$ha_r" && HOME="$ha_h" PATH="$ha_h/bin:$PATH" \
    CLAUDE_CONFIG_DIR="$ha_h" CLAUDE_CODE_SESSION_ID=ha CLAUDE_PROJECT_DIR="$ha_r" bash "$BIONIC_HOOKS_DIR/bash-walls.sh" 2>&1))" || rc=$?; case "$o" in *"command late"*) ;; *) break ;; esac; done
  o="${o##*Reason\": \"}"; o="${o%% Yes runs*}"; printf '%s %s' "$rc" "${o%%$'\n'*}"
}
ha_same() { expect_eq "$1" "$(ha "$2" "${4:-}")" "$(ha "$3" "${4:-}")"; }  # <label> <plain> <hidden> [<agent id>]
ha_p='git push origin main'; ha_m="gh pr merge 5 --match-head-commit $(printf '%040d' 7)"
expect_match "HA-0 the lead's plain push to main is refused" "2 *main is a protected branch*" "$(ha "$ha_p")"
expect_match "HA-0 …a plain merge is asked about" "0 *Merge this pull request?*" "$(ha "$ha_m")"
expect_match "HA-0 …and an agent's plain tag is refused" "2 *an agent's command*" "$(ha 'git tag v9' a1)"
for e in on off; do
  echo "permission-screen: $e" > "$ha_r/.bionic/config.yaml"
  for c in "$ha_p" 'git push origin tag v9' "$ha_m" 'git tag v9' 'gh pr create --fill'; do
    for a in "" a1; do ha_same "HA-1 screen $e, ${a:-lead}: $c" "$c" "git commit -m \$'Don\\'t drop it' && $c" "$a"; done
  done
done
ha_same "HA-2 a \$'…' word is its text" "$ha_p" "git \$'pu\\163h' origin \$'\\x6dain'; true push"
ha_same "HA-2 …and so is a \$\"…\" one" "$ha_p" 'git $"push" origin main'
ha_same "HA-3 after a heredoc whose tag is a \$'…' word" "$ha_p" $'cat <<$\'E\'\nx\nE\n'"$ha_p"
ha_same "HA-4 after \$\$ and a quote" "$ha_p" "echo \$\$'a\\' && $ha_p; echo 'b'"
git -C "$ha_r" checkout -q main
expect_match "HA-5 a bare push on main is refused" "2 *runs on a protected branch*" "$(ha 'git push')"
ha_same "HA-5 …and after a comment that holds a cd" 'git push' "true # ; cd $ha_h/o"$'\n'"git push"

finish
