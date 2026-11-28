#!/bin/bash
# tests/doctor-walls.test.sh — doctor's `walls` row.
#
# THE CONTRACT UNDER TEST. AC-15: "Doctor verifies every fail-closed wall's
# library resolves and prints a row with a repair-phrased FIX line before the
# first refusal; intact → clean."
#
# The FIVE walls are the five PreToolUse|Bash walls the fold made functions of
# payload/scripts/lib/walls.sh: protect-main and
# canonical-sdlc-evidence-gate, which refuse when they cannot read a command;
# protect-database, which refuses a destructive one; and farm-out-reminder and
# background-suite-guard, which classify one. Each DECLARES the library basenames
# its function sources, in walls.sh's per-wall table, and doctor resolves those
# THROUGH THE IDIOM ITSELF — `bionic_loader_pin` driven with `$0` set to the
# carrier hook's own path — so this row can never disagree with what the wall
# will do at fire time. One hook file, five verdicts: a row that collapsed to the
# carrier would say "bash-walls cannot load cmd-class.sh" and leave the reader to
# work out that three of the five are untouched.
#
# WHY THE FIXTURE IS A COPIED TREE. The row is about a DAMAGED install, and the
# only honest way to produce one is to damage a real one: the payload is copied
# with `cp -RL` (payload/hooks is a symlink to the top-level hooks/, so the copy
# must dereference), one library is deleted, and doctor is pointed at the copy
# through BIONIC_PLUGIN_ROOT. Nothing under the repo is touched.
#
# HERMETIC. HOME and BIONIC_PLUGINS_DIR are both overridden per run, so the
# loader's candidate (2) and (3) — the marketplace source tree and the plugin
# cache — resolve against an empty fixture registry instead of this machine's
# real ~/.claude, which would otherwise HEAL the damage and turn the row green.
#
# ASSERTION-HELPER RACE. No `printf | grep -q` anywhere below
# (tests/assert-helper-race.test.sh): containment is bash `[[ == * ]]`.
#
# Usage: bash tests/doctor-walls.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/doctor-tools.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

expect_true "payload/scripts/doctor.sh exists" test -f "$DOCTOR_SH"

# the fixture plugin tree
#
# `cp -RL`: payload/hooks is a symlink into the repo's top-level hooks/, and a
# copy that preserved the link would leave the fixture's walls pointing at the
# repo — where deleting a library would damage the checkout rather than the
# fixture.
PLUG="${TMP}/plug"
mkdir -p "$PLUG"
cp -RL "${PAYLOAD}/." "$PLUG/" 2>/dev/null

# THE FIVE WALLS ARE ONE FILE. protect-main,
# protect-database, the evidence gate, farm-out-reminder and background-suite-guard are
# functions of payload/scripts/lib/walls.sh behind hooks/bash-walls.sh, so the roster
# lib/checks.sh keeps names five WALLS and resolves each of them to that one file.
expect_true "the fixture tree carries the wall hook" \
  test -f "$PLUG/hooks/bash-walls.sh"
expect_true "the fixture tree carries its own library" test -f "$PLUG/scripts/lib/git-argv.sh"

# An empty registry: no installed_plugins.json, no known_marketplaces.json, no
# cache. The loader's healing candidates therefore find nothing, which is what
# makes a deleted library actually missing rather than merely misplaced.
EMPTY_PLUGINS="${TMP}/no-plugins"
mkdir -p "$EMPTY_PLUGINS"

FIXTURE_RC="${TMP}/dot.zshrc"
: > "$FIXTURE_RC"


# The toolbox, and why a launch's PATH is it alone: tests/lib/doctor-tools.sh.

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

# LOCALE-SAFE BY CONSTRUCTION. The glyph that opens every row is three BYTES and
# one column, and awk's `.` matches a CHARACTER only under a UTF-8 locale. Under
# `LC_ALL=C` — the locale scripts/lib/width.sh exists for, and the one a stripped
# environment hands a hook — `/^  . wall/` matched nothing, this function returned
# the empty string, and all seven row assertions below failed as "no match … in: ''"
# while the FIX-line assertions kept passing. `[^ ]+` counts bytes or characters
# indifferently, so the filter now says the same thing in either locale.
walls_rows() {  # <full-output> -> the walls summary row and any per-wall rows
  printf '%s\n' "$1" | awk '/^  [^ ]+ wall/'
}

section "Section 2: one library deleted — the two walls that want it go red"
#
# TWO OF FIVE, NOT TWO OF FOUR. protect-database joined the roster
# with the fold and wants neither library this suite deletes, so the counts below
# moved by the one wall that was always there and never had a row of its own.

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

# THE PARTY THIS LINE NAMES CHANGED AT 1.5.1, and the sentence is the reason. It
# used to end `run /bionic:setup — repair`, and there is no `repair` verb in
# setup's argv (`--all`, `--only`, `--list`): the line named a command that could
# not have worked. A wall that cannot reach its library is a broken install, so
# the party is the CLI, the same one a missing core dependency takes, and the
# route is read from the wall's own row in lib/checks.sh rather than pinned as a
# literal here — a pin that spelled the route again would be the second source
# the table exists to remove.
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

# ONE WALL STILL RESOLVES, AND IT IS NAMED. protect-database wants neither
# git-argv.sh nor cmd-class.sh (walls.sh's table: context.sh refuse.sh root.sh
# run.sh session.sh), so a "0/5" here would be asserting a wall had broken that
# had not. The pair below is the assertion: four red, and the fifth explicitly
# not named on the page.
expect_match "9: five of the six no longer resolve" "*✗ walls*1/6*" "$ROWS3"
expect_no_match "9: …and the one that wants neither deleted library is not named" \
  "*protect-database*" "$ROWS3"
expect_match "10: farm-out-reminder is named with cmd-class.sh" \
  "*farm-out-reminder*cmd-class.sh*" "$ROWS3"
expect_match "11: background-suite-guard is named with cmd-class.sh" \
  "*background-suite-guard*cmd-class.sh*" "$ROWS3"

section "Section 3b: the permission-answer hook is in the census (wave-25, REQ-7, AC-7.3)"

# THE SIXTH ENTRY IS A HOOK, NOT A WALL FUNCTION. hooks/permission-answer.sh is standalone, so the
# roster in lib/checks.sh appends its name to the five walls.sh declares, and the row text calls it
# what the code calls every entry. A FRESH COPY, with ONLY roster.sh deleted: roster.sh is a library
# no wall wants, so the five walls stay green and the one red row is this hook's, named with the file
# it wanted. (The tree above has lost git-argv.sh and cmd-class.sh, which the hook also wants, and
# the probe names the FIRST unreadable want, so it could not show which library the row names.)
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

# TWO IMPLEMENTATIONS OF ONE FACT, until the 1.5.1 fix-up batch. doctor's wall
# loop asked `is the file readable` and `does the loader answer` in its own
# render loop, while `bionic_check_wall_missing` and `bionic_check_wall_unloadable`
# in lib/checks.sh asked the same two questions for the row — and nothing ever
# invoked those two, so the copy this page ran and the copy the row named were
# free to drift with nothing going red. `bionic_check_wall_state` is the one
# implementation now, and this section is where it is asked on the very fixture
# the sections above rendered: both libraries are deleted at this point, so every
# wall is unloadable and none is missing.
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
# THE TWO ROW DETECTORS, over the same root: no wall FILE is gone, so the
# payload row is quiet, while every wall fails to load, so the library row fires.
expect_eq "14.5: the wall-payload row is quiet — no wall hook is missing here" \
  "no" "$(wall_ask 'bionic_check_fires wall-payload && echo yes || echo no')"
expect_eq "14.6: …while the wall-library row fires, which is what the page reported" \
  "yes" "$(wall_ask 'bionic_check_fires wall-library && echo yes || echo no')"
# PAIRED POSITIVE: put the library back and the same answers move with it, so
# none of the rows above is a constant.
cp "${PAYLOAD}/scripts/lib/git-argv.sh" "$PLUG/scripts/lib/git-argv.sh"
expect_eq "14.7: restoring the library flips that wall's verdict to ok" \
  "ok" "$(wall_ask 'bionic_check_wall_state protect-main')"
expect_match "14.8: …and doctor's page stops naming that wall on the same tree" \
  "*background-suite-guard*" "$(walls_rows "$(run_doctor)")"
expect_no_match "14.9: …while protect-main is no longer named at all" \
  "*protect-main*" "$(walls_rows "$(run_doctor)")"
# AND THE MISSING ARM, which the sections above never reach: take the hook file
# itself away and the payload row is the one that fires.
rm -f "$PLUG/hooks/bash-walls.sh"
expect_eq "14.10: with the hook file itself gone the verdict is missing, not unloadable" \
  "missing" "$(wall_ask 'bionic_check_wall_state protect-main')"
expect_eq "14.11: …and the wall-payload row is what fires for it" \
  "yes" "$(wall_ask 'bionic_check_fires wall-payload && echo yes || echo no')"
expect_match "14.12: …which is the line doctor prints for that state" \
  "*protect-main*not in this payload*" "$(run_doctor)"

section "Section 7: a payload missing a library doctor sources prints a route, not a shell trace (Walk-D3)"

# THE DAMAGE SETUP ALREADY ANSWERS, PUT TO DOCTOR. setup.sh checks every library
# it sources before it sources one, and a payload without lib/checks.sh gets a
# named file and a reinstall route from it. Doctor sourced its nine with bare `.`
# lines, so the same copy answered with three interpreter diagnostics, no report,
# and status 1 — in a file whose header states that a diagnosis exits 0. The
# Step-5 walk measured that (walk-doctor.md §4b), and this section is the wall.
#
# ITS OWN COPY, because the sections above have been deleting libraries and hooks
# out of $PLUG since section 1 and a guard reading that tree would be answering
# their damage instead of this one's.
PLUG_INT="${TMP}/plug-integrity"
mkdir -p "$PLUG_INT"
cp -RL "${PAYLOAD}/." "$PLUG_INT/" 2>/dev/null

INT_OUT="${TMP}/integrity-stdout.txt"
INT_ERR="${TMP}/integrity-stderr.txt"
# THE COPY'S OWN doctor.sh IS WHAT RUNS, not the repo's pointed at the copy:
# `DOCTOR_LIB` is derived from `${BASH_SOURCE[0]}` and takes no env override, so
# the only way to make a library missing to THIS script is to run the script that
# lives beside the missing file. BIONIC_PLUGIN_ROOT still points at the copy so
# every other root the page reads is the fixture's.
run_copy_doctor() {  # -> the exit status; stdout in $INT_OUT, stderr in $INT_ERR
  ( cd "$REPO" && HOME="$TMP" PATH="$BIN" BIONIC_SHELL_RC="$FIXTURE_RC" \
      BIONIC_CLAUDE_HOME="$TMP/claude-home" BIONIC_PLUGIN_ROOT="$PLUG_INT" \
      BIONIC_PLUGINS_DIR="$EMPTY_PLUGINS" BIONIC_DOCTOR_PROBE_SECONDS=15 \
      bash "$PLUG_INT/scripts/doctor.sh" < /dev/null > "$INT_OUT" 2> "$INT_ERR" )
  echo $?
}

# THE INTACT ARM FIRST, so nothing below can pass over a copy that was never able
# to render at all. This is the same tree, one file later.
INT_RC_OK="$(run_copy_doctor)"
expect_status "17.1: an intact payload copy renders and exits 0" "0" "$INT_RC_OK"
expect_match "17.2: …with the report on stdout" \
  "*Bionic Doctor — payload*" "$(cat "$INT_OUT")"
expect_no_regex "17.3: …and nothing shaped like an interpreter diagnostic on stderr" \
  "line [0-9]+:" "$(cat "$INT_ERR")"

# NOW THE DAMAGE. checks.sh is the library the walk deleted, and the one every
# row's detector comes from.
rm -f "$PLUG_INT/scripts/lib/checks.sh"
INT_RC_BAD="$(run_copy_doctor)"
INT_ERR_BAD="$(cat "$INT_ERR")"
expect_ne "17.4: a payload copy without lib/checks.sh does not exit 0" "0" "$INT_RC_BAD"
expect_match "17.5: …it names the file it could not find" \
  "*scripts/lib/checks.sh — the payload looks incomplete.*" "$INT_ERR_BAD"
expect_match "17.6: …and the reinstall route, the same one setup prints" \
  "*claude plugin install bionic@bionic*" "$INT_ERR_BAD"
# THE POINT OF THE WHOLE SECTION, and a negative paired with the two positives
# directly above it: what the reader gets is the sentence, not the three
# `doctor.sh: line NNN: …` lines the walk captured.
expect_no_regex "17.7: …and no interpreter diagnostic anywhere in it" \
  "line [0-9]+:" "$INT_ERR_BAD"
expect_empty "17.8: …and no half-rendered page on stdout" "$(cat "$INT_OUT")"

# A SECOND NAME, so 17.5 is not a guard that only knows one file. root.sh is
# sourced from a different line and carries no detectors at all.
cp "${PAYLOAD}/scripts/lib/checks.sh" "$PLUG_INT/scripts/lib/checks.sh"
rm -f "$PLUG_INT/scripts/lib/root.sh"
INT_RC_ROOT="$(run_copy_doctor)"
INT_ERR_ROOT="$(cat "$INT_ERR")"
expect_ne "17.9: a copy without lib/root.sh does not exit 0 either" "0" "$INT_RC_ROOT"
expect_match "17.10: …and names that file, not the previous one" \
  "*scripts/lib/root.sh — the payload looks incomplete.*" "$INT_ERR_ROOT"
expect_no_regex "17.11: …with no interpreter diagnostic there either" \
  "line [0-9]+:" "$INT_ERR_ROOT"

# AND BACK TO INTACT, which is what makes every assertion above a difference the
# deletion made rather than a property of the fixture.
cp "${PAYLOAD}/scripts/lib/root.sh" "$PLUG_INT/scripts/lib/root.sh"
INT_RC_BACK="$(run_copy_doctor)"
expect_status "17.12: restoring the library brings the report and exit 0 back" "0" "$INT_RC_BACK"
expect_match "17.13: …and the page is there again" \
  "*Bionic Doctor — payload*" "$(cat "$INT_OUT")"


section "Section 8: setup's own payload guard, over the same copy (Step-6 recheck A-1/R-1)"

# THE OTHER HALF OF SECTION 7. setup.sh has carried this guard since 2ff47c7 and
# `lib/checks.sh` was added to its list by the Step-6 review that found the hole
# — but nothing went red if a future edit dropped the name again, which is the
# one PARTIAL the recheck called a real gap (review-recheck.md part 1).
# Same payload copy, same deletion, the other script: what a reader gets from a
# payload with no check table is the reinstall route and a non-zero status, never
# an empty roster and exit 0. An empty roster is the shape a caller reads as
# "this machine has nothing to set up", which is the lie the guard exists to stop.
#
# THE COPY'S OWN setup.sh RUNS, for the same reason doctor's does above: pointing
# the repo's script at the copy through BIONIC_LIB_DIR would test the override,
# not the payload, and the override is not what a broken install has.
run_copy_setup_list() {  # -> the exit status; stdout in $INT_OUT, stderr in $INT_ERR
  ( cd "$REPO" && HOME="$TMP" PATH="$BIN" BIONIC_SHELL_RC="$FIXTURE_RC" \
      BIONIC_CLAUDE_HOME="$TMP/claude-home" BIONIC_PLUGIN_ROOT="$PLUG_INT" \
      BIONIC_PLUGINS_DIR="$EMPTY_PLUGINS" \
      bash "$PLUG_INT/scripts/setup.sh" --list < /dev/null > "$INT_OUT" 2> "$INT_ERR" )
  echo $?
}

# INTACT FIRST — section 7 restored the copy at 17.12, and this re-establishes it
# for the script that has not been run against it yet. Without these three, 18.4
# could pass over a payload that was never able to list anything.
SET_RC_OK="$(run_copy_setup_list)"
SET_OUT_OK="$(cat "$INT_OUT")"
expect_status "18.1: an intact payload copy lists its roster and exits 0" "0" "$SET_RC_OK"
expect_match "18.2: …with the names on stdout, from the check table" \
  "*legacy-hook-files*" "$SET_OUT_OK"
expect_no_regex "18.3: …and nothing shaped like an interpreter diagnostic on stderr" \
  "line [0-9]+:" "$(cat "$INT_ERR")"

# NOW THE DAMAGE, the same file section 7 deleted.
rm -f "$PLUG_INT/scripts/lib/checks.sh"
SET_RC_BAD="$(run_copy_setup_list)"
SET_ERR_BAD="$(cat "$INT_ERR")"
expect_ne "18.4: a payload copy without lib/checks.sh does not exit 0" "0" "$SET_RC_BAD"
expect_match "18.5: …it names the file it could not find" \
  "*scripts/lib/checks.sh — the payload looks incomplete.*" "$SET_ERR_BAD"
expect_match "18.6: …and the reinstall route, the same one doctor prints" \
  "*claude plugin install bionic@bionic*" "$SET_ERR_BAD"
# THE NEGATIVE THE WHOLE SECTION IS FOR, beside the two positives above it: what
# the reader gets is the sentence, not `setup.sh: line NNN: …/lib/checks.sh: No
# such file or directory` followed by `bionic_check_items: command not found`.
expect_no_regex "18.7: …and no interpreter diagnostic anywhere in it" \
  "line [0-9]+:" "$SET_ERR_BAD"
expect_empty "18.8: …and no roster on stdout for a caller to believe" "$(cat "$INT_OUT")"

# AND BACK TO INTACT, so every assertion above is a difference the deletion made.
cp "${PAYLOAD}/scripts/lib/checks.sh" "$PLUG_INT/scripts/lib/checks.sh"
SET_RC_BACK="$(run_copy_setup_list)"
expect_status "18.9: restoring the library brings the roster and exit 0 back" "0" "$SET_RC_BACK"
expect_match "18.10: …and the names are there again" \
  "*legacy-hook-files*" "$(cat "$INT_OUT")"

section "§START-COST: the page prints what a program start costs and names each timed wall that would overrun at it"
# fails-when: the page prints no cost, names a wall that fits, omits one that does not, reads its limit from anywhere but
# hooks/hooks.json, or reads its starts from anywhere but the shipped ceilings table (scripts/lib/ceilings.sh).
PLUG_SC="${TMP}/plug-start-cost"
mkdir -p "$PLUG_SC"
cp -RL "${PAYLOAD}/." "$PLUG_SC/" 2>/dev/null
printf '%s\n' 'SC_CEILING="wall=300 stop=100 dispatch=300"' 'SC_HOOK_FILE="wall=bash-walls stop=stop dispatch=dispatch-preflight"' \
  > "$PLUG_SC/scripts/lib/ceilings.sh"
cost_rows() {  # <full-output> -> the start-cost summary row and any slow-wall rows
  printf '%s\n' "$1" | awk '/^  [^ ]+ (starts|slow-wall) /'
}
SC_LIM_WALL="$(sed -n '/bash-walls.sh/,/timeout/s/.*"timeout": *\([0-9]*\).*/\1/p' "$PLUG_SC/hooks/hooks.json" | head -1)"
SC_LIM_DISP="$(sed -n '/dispatch-preflight.sh/,/timeout/s/.*"timeout": *\([0-9]*\).*/\1/p' "$PLUG_SC/hooks/hooks.json" | head -1)"
expect_eq "SC-0 the fixture's registered limits are read (10 s wall, 25 s dispatch)" "10 25" "$SC_LIM_WALL $SC_LIM_DISP"

OUT_SC="$(BIONIC_DOCTOR_START_MS=60 PLUG="$PLUG_SC" run_doctor)"; ROWS_SC="$(cost_rows "$OUT_SC")"
expect_match "SC-1 a planted 60 ms start prints the cost on a cross row" "*✗ starts*60.0 ms*" "$ROWS_SC"
expect_match "SC-2 …and names the wall whose 300 starts leave 7 s and take 18 s" "*✗ slow-wall*wall*300 starts*18.0 s*7 s*" "$ROWS_SC"
expect_no_match "SC-3 …a wall whose starts fit (stop, 100 starts, 6 s of 7 s) is not named" "*slow-wall*stop*" "$ROWS_SC"
expect_no_match "SC-4 …nor one with the room (dispatch, 300 starts, 18 s of 22 s)" "*slow-wall*dispatch*" "$ROWS_SC"
expect_match "SC-5 …and the FIX section carries the wall's line" "*wall*would overrun its 10 s limit*" "$OUT_SC"

OUT_SC_FAST="$(BIONIC_DOCTOR_START_MS=1 PLUG="$PLUG_SC" run_doctor)"; ROWS_SC_FAST="$(cost_rows "$OUT_SC_FAST")"
expect_match "SC-6 a planted 1 ms start prints the cost on a tick row" "*✓ starts*1.0 ms*" "$ROWS_SC_FAST"
expect_no_match "SC-7 …and names no wall" "*slow-wall*" "$ROWS_SC_FAST"
expect_no_match "SC-8 …and no wall's FIX line" "*would overrun*" "$OUT_SC_FAST"

# THE LIMIT IS THE REGISTRATION'S: lowering dispatch's from 25 s to 15 s leaves 12 s, under its 18 s.
sed -i.bak '/dispatch-preflight.sh/,/timeout/s/"timeout": *25/"timeout": 15/' "$PLUG_SC/hooks/hooks.json"
OUT_SC_LIM="$(BIONIC_DOCTOR_START_MS=60 PLUG="$PLUG_SC" run_doctor)"
expect_match "SC-9 a lowered registered limit names the wall it now overruns" "*✗ slow-wall*dispatch*300 starts*12 s*" "$(cost_rows "$OUT_SC_LIM")"

# THE COUNT IS THE TABLE'S: a table giving the wall 600 starts moves its time to double.
printf '%s\n' 'SC_CEILING="wall=600 stop=100 dispatch=300"' 'SC_HOOK_FILE="wall=bash-walls stop=stop dispatch=dispatch-preflight"' \
  > "$PLUG_SC/scripts/lib/ceilings.sh"
expect_match "SC-10 a table with 600 starts for the wall moves its time to 36.0 s" "*slow-wall*wall*600 starts*36.0 s*" \
  "$(cost_rows "$(BIONIC_DOCTOR_START_MS=60 PLUG="$PLUG_SC" run_doctor)")"

# NOT PLANTED: the page measures this machine, and says what it measured.
expect_regex "SC-11 an unplanted run prints a measured cost in tenths of a millisecond" "starts +[0-9]+\.[0-9] ms" \
  "$(cost_rows "$(PLUG="$PLUG_SC" run_doctor)")"

finish
