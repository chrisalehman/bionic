#!/bin/bash
# tests/walk-kit.test.sh — the walk kit in tests/walk/ and stage.sh, which copies it into a scratch folder.
#   §STAGE          the kit staged, its tests green there
#   §NO-PYTHON      no python3: nothing staged
#   §NOT-EMPTY      a folder holding something is refused
#   §NO-CREDENTIAL  the settings folder is never copied
# FIXTURE FIDELITY: the real stage.sh and kit, in a folder and home of its own; the planted credential is a marker.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

WALK="$BIONIC_SCRIPTS_DIR/tests/walk"
W="$(mktemp -d "${TMPDIR:-/tmp}/walk-kit.XXXXXX")" || exit 1
trap 'rm -rf "$W"' EXIT
export PYTHONDONTWRITEBYTECODE=1 HOME="$W/home"
mkdir -p "$HOME" "$W/s1" "$W/s2" "$W/s3" "$W/s4"

section "§STAGE: an empty folder gets both projects, the cases and the settings file, and their tests pass there"
OUT="$(bash "$WALK/stage.sh" "$W/s1" 2>&1)"; RC=$?
expect_status "(s1) stage.sh exits 0" 0 "$RC"
expect_eq "(s2) the folder holds the five names and nothing else" "cases.md py-project sh-project walk.env" \
  "$(cd "$W/s1" && ls | tr '\n' ' ' | sed 's/ $//')"
expect_contains "(s3) it says what it read from" "read from $(cd "$WALK" && pwd -P) alone" "$OUT"
expect_contains "(s4) the python project's three tests pass there" "Ran 3 tests" "$(cd "$W/s1/py-project" && python3 -m unittest 2>&1)"
expect_contains "(s6) the shell project's suites run there" "shout: ok" "$("$W/s1/sh-project/tests/run.sh" 2>&1)"
mkdir -p "$W/away" && cp -R "$WALK" "$W/away/walk" && bash "$W/away/walk/stage.sh" "$W/s2" >/dev/null 2>&1
expect_eq "(s8) a copy of tests/walk/ alone, far from the repository, stages the same" "$(cd "$W/s1" && find . | sort)" "$(cd "$W/s2" && find . | sort)"
expect_contains "(s9) walk.env names the settings folder" "BIONIC_WALK_CONFIG=~/.config/bionic/walk" "$(cat "$W/s1/walk.env")"

section "§NO-PYTHON: with python3 off the path it says so, stages nothing and exits 1"
mkdir -p "$W/n1" "$W/nobin"
for t in dirname ls cp; do ln -s "$(command -v $t)" "$W/nobin/$t"; done   # what stage.sh runs, and no python3
ONP="$(PATH="$W/nobin" /bin/bash "$WALK/stage.sh" "$W/n1" 2>&1)"; RCN=$?
expect_status "(n1) exit 1" 1 "$RCN"
expect_contains "(n2) it names python3" "python3 is missing" "$ONP"
expect_eq "(n3) the folder is still empty" "0" "$(ls -A "$W/n1" | wc -l | tr -d ' ')"
mkdir -p "$W/n2" "$W/n3"; cp -R "$WALK" "$W/n2/walk"
anchor file tests/walk/stage.sh 'command -v python3 >/dev/null 2>&1 ||' 'true ||' "$W/n2/walk/stage.sh"
PATH="$W/nobin" /bin/bash "$W/n2/walk/stage.sh" "$W/n3" >/dev/null 2>&1
expect_ne "(n1m) MUTANT the check dropped: something is staged, so (n3) can fail" "0" "$(ls -A "$W/n3" | wc -l | tr -d ' ')"

section "§NOT-EMPTY: a folder that holds something is refused and left as it was"
printf 'mine\n' > "$W/s3/keep.txt"
ONE="$(bash "$WALK/stage.sh" "$W/s3" 2>&1)"; RCE=$?
expect_status "(e1) exit 2" 2 "$RCE"
expect_contains "(e2) it says the folder is not empty" "is not empty" "$ONE"
expect_eq "(e3) the folder holds its own file alone" "keep.txt" "$(ls -A "$W/s3")"
mkdir -p "$W/e2" "$W/s5"; cp -R "$WALK" "$W/e2/walk"; printf 'mine\n' > "$W/s5/keep.txt"
anchor file tests/walk/stage.sh '[ -z "$(ls -A "$dest")" ] ||' 'true ||' "$W/e2/walk/stage.sh"
bash "$W/e2/walk/stage.sh" "$W/s5" >/dev/null 2>&1
expect_contains "(e1m) MUTANT the check dropped: the kit lands beside the file, so (e3) can fail" "walk.env" "$(ls -A "$W/s5")"

section "§NO-CREDENTIAL: a file in the settings folder walk.env names is never copied or printed"
mkdir -p "$HOME/.config/bionic/walk" && printf 'MARKER-NOT-A-CREDENTIAL\n' > "$HOME/.config/bionic/walk/.credentials.json"
OUC="$(bash "$WALK/stage.sh" "$W/s4" 2>&1)"; RCC=$?
expect_status "(c1) it stages" 0 "$RCC"
expect_eq "(c2) the folder is read as the one that holds the marker" "MARKER-NOT-A-CREDENTIAL" "$(tr -d '\n' < "$HOME/.config/bionic/walk/.credentials.json")"
expect_empty "(c3) no staged file holds the marker" "$(/usr/bin/grep -rl 'MARKER-NOT-A-CREDENTIAL' "$W/s4" 2>/dev/null)"
expect_absent "(c4) the output holds no marker" "MARKER-NOT-A-CREDENTIAL" "$OUC"
mkdir -p "$W/c1" "$W/s6"; cp -R "$WALK" "$W/c1/walk"
anchor insert tests/walk/stage.sh 'echo "staged the walk kit' 'cp -R "$HOME/.config/bionic/walk" "$dest/cfg"' "$W/c1/walk/stage.sh"
bash "$W/c1/walk/stage.sh" "$W/s6" >/dev/null 2>&1
expect_contains "(c1m) MUTANT the settings folder copied: the marker is staged, so (c3) can fail" "MARKER-NOT-A-CREDENTIAL" "$(/usr/bin/grep -rh 'MARKER-NOT-A-CREDENTIAL' "$W/s6" 2>/dev/null)"

finish
