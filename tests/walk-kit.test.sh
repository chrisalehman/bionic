#!/bin/bash
# tests/walk-kit.test.sh — tests/walk/stage.sh, and the walk the folder it stages carries with no file made by hand.
#   §STAGE          every file a walk starts from is staged
#   §ENV            the sign-in folder is named by a path no reader's HOME changes
#   §DRIVE          start, send, keys, the screen and the stand-ins
#   §BUILD          the staged builder makes each project a run at Step 4
#   §ONE-HOME       the builder calls the rehearsal's one writer of typed words and one play
#   §REFUSED        no python3, claude, dependency or tree, or a folder holding something: nothing staged
#   §NO-CREDENTIAL  the settings folder is never copied
# FIXTURE FIDELITY: the real kit and payload; a planted HOME, plugin index and claude stand in for the person's.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/wait.sh"

WALK="$BIONIC_SCRIPTS_DIR/tests/walk"
T="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/walk-kit.XXXXXX")" && pwd -P)" || exit 1
trap 'rm -rf "$T"' EXIT
REAL_HOME="$HOME"
export PYTHONDONTWRITEBYTECODE=1 HOME="$T/home"
mkdir -p "$HOME/.claude/plugins" "$T/fake" "$T/s1" "$T/s3" "$T/s4"
cat > "$T/fake/claude" <<'FAKE'
#!/bin/bash
[ "${1:-}" != -p ] || { printf '{"result": "{\\"ok\\": false, \\"reason\\": \\"a stand-in that objects\\"}"}\n'; exit 0; }
printf 'home=%s\ncfg=%s\nuser=%s\nbash=%s\n' "$HOME" "$CLAUDE_CONFIG_DIR" "$(git config user.name)" "$(. "$CLAUDE_ENV_FILE"; echo "$HOME")"
printf 'flag=%s\n' "$@"
read -r l; printf 'typed=%s\n' "$l"
FAKE
chmod +x "$T/fake/claude"
DEPS="" IDX='{"version": 2, "plugins": {}}'
for d in $(jq -r '.dependencies[] | "\(.name)@\(.marketplace)"' "$BIONIC_SCRIPTS_DIR/payload/.claude-plugin/plugin.json"); do
  p="$HOME/.claude/plugins/cache/${d#*@}/${d%@*}/1.0.0"; mkdir -p "$p" && printf '%s\n' "$d" > "$p/MARK"
  IDX="$(jq --arg k "$d" --arg p "$p" '.plugins[$k] = [{installPath: $p}]' <<<"$IDX")"; DEPS="$DEPS ${d%@*}"
done
printf '%s\n' "$IDX" > "$HOME/.claude/plugins/installed_plugins.json"
rc_of() { awk -v L="($2, " '/^  rc=/ && index($0, L) { print $1 }' "$1" | paste -sd'|' -; }
stage() { PATH="$T/fake:$PATH" bash "${2:-$WALK/stage.sh}" "$1"; }
M="$T/m/tests/walk/stage.sh"
mkdir -p "$T/m/tests" && cp -R "$WALK" "$T/m/tests/walk" && ln -s "$BIONIC_SCRIPTS_DIR/payload" "$T/m/payload" \
  && ln -s "$BIONIC_SCRIPTS_DIR/tests/lib" "$T/m/tests/lib" || exit 1
RUN="drv/start.sh drv/send.sh drv/key.sh drv/bstand/claude bin/claude bin/gh bin/curl bin/wget bin/ssh"
KEPT="drv/env.sh drv/bash-env.sh drv/drive.py drv/screen.py drv/mkrun.sh drv/content-py.sh drv/content-sh.sh settings.json walk.env cases.md py-project/test_calc.py sh-project/tests/run.sh"
to_make() {  # <folder> -> what a walker would still make there by hand
  local f m=""
  for f in $RUN; do [ -x "$1/$f" ] || m="$m $f"; done
  for f in $KEPT; do [ -s "$1/$f" ] || m="$m $f"; done
  for f in $DEPS; do [ -s "$1/plugins/$f/MARK" ] || m="$m plugins/$f"; done
  printf '%s' "${m# }"
}

section "§STAGE: an empty folder gets every file a walk starts from, and the list of files a walker must make is empty"
expect_eq "(s0) the empty folder lacks every one" "$(printf '%s' "$RUN $KEPT$(printf ' plugins/%s' $DEPS)")" "$(to_make "$T/s1")"
OUT="$(stage "$T/s1" 2>&1)"; RC=$?
expect_status "(s1) stage.sh exits 0" 0 "$RC"
expect_eq "(s2) the folder lacks none of them" "" "$(to_make "$T/s1")"
expect_contains "(s3) it says what it staged from" "staged the walk kit into $T/s1 from $(cd "$WALK" && pwd -P)" "$OUT"
expect_contains "(s4) the python project's three tests pass there" "Ran 3 tests" "$(cd "$T/s1/py-project" && python3 -m unittest 2>&1)"
expect_contains "(s6) the shell project's suites run there" "shout: ok" "$("$T/s1/sh-project/tests/run.sh" 2>&1)"
expect_eq "(s7) a home or user of the machine is spelled in walk.env alone, where staging wrote it" "walk.env" \
  "$(cd "$T/s1" && /usr/bin/grep -rlF -e "$HOME" -e "$REAL_HOME" . | sed 's|^\./||'; /usr/bin/grep -rlw "$(id -un)" "$WALK" 2>/dev/null)"

section "§ENV: walk.env names the sign-in folder by an absolute path, which a reader with a scratch HOME reads the same"
expect_eq "(v1) the folder is the stager's, absolute" "BIONIC_WALK_CONFIG=$HOME/.config/bionic/walk" "$(/usr/bin/grep '^BIONIC_WALK_CONFIG=' "$T/s1/walk.env")"
mkdir -p "$T/scratch-home"
CL="$(HOME="$T/scratch-home" "$T/s1/bin/claude" --version </dev/null 2>&1)"
expect_contains "(v2) the claude a Bash child calls, from a scratch HOME, is given the stager's folder" "cfg=$HOME/.config/bionic/walk" "$CL"
expect_contains "(v3) …and the person's HOME, for the keychain" "home=$HOME" "$CL"
expect_contains "(v4) …and git's user is the declared test identity, from no config file" "user=$BIONIC_TEST_NAME" "$CL"
expect_contains "(v5) the call is logged" "claude --version" "$(cat "$T/s1/claude-calls.log" 2>/dev/null)"
mkdir -p "$T/sv"
anchor file tests/walk/stage.sh '"${cfg/#\~/$HOME}"' '"$cfg"' "$M"
stage "$T/sv" "$M" >/dev/null 2>&1
CLM="$(HOME="$T/scratch-home" "$T/sv/bin/claude" --version </dev/null 2>&1)"
expect_contains "(v2m) MUTANT the ~ left for the reader: the claude still runs, given another folder, so (v2) can fail" "home=$HOME" "$CLM"
expect_absent "(v2m) …not the stager's" "cfg=$HOME/.config/bionic/walk" "$CLM"

section "§DRIVE: a session starts on a pty with the walk's environment, takes typed lines and keys, and the stand-ins log and reach nothing"
SO="$(bash "$T/s1/drv/start.sh" F "$T/s1/py-project" 2>&1)"
expect_contains "(d1) start.sh says it started" "started F pid=" "$SO"
bash "$T/s1/drv/send.sh" F "hello walk"
wait_for 20 test -f "$T/s1/cap/F.exit"
SCR="$(python3 "$T/s1/drv/screen.py" F 2>&1)"
expect_contains "(d2) the typed line reached the session, read back from the screen" "typed=hello walk" "$SCR"
RAW="$(tr -d '\r' < "$T/s1/cap/F.raw" 2>/dev/null)"
expect_contains "(d3) the session has the person's HOME" "home=$HOME" "$RAW"
expect_contains "(d4) …its Bash children a scratch one" "bash=$T/s1/bhome" "$RAW"
expect_contains "(d5) …the kit's settings" "$(printf 'flag=--settings\nflag=%s' "$T/s1/settings.json")" "$RAW"
expect_contains "(d6) …this tree's payload as a plugin" "$(printf 'flag=--plugin-dir\nflag=%s' "$BIONIC_SCRIPTS_DIR/payload")" "$RAW"
for d in $DEPS; do
  expect_contains "(d7) …and the staged $d" "$(printf 'flag=--plugin-dir\nflag=%s' "$T/s1/plugins/$d")" "$RAW"
done
bash "$T/s1/drv/start.sh" K "$T/s1/py-project" >/dev/null 2>&1
bash "$T/s1/drv/key.sh" K h i enter
wait_for 20 test -f "$T/s1/cap/K.exit"
expect_contains "(d8) keys reach the session" "typed=hi" "$(python3 "$T/s1/drv/screen.py" K 2>&1)"
SB=""; for c in gh curl wget ssh; do PATH="$T/s1/bin:$PATH" "$c" example.invalid >/dev/null 2>&1; SB="$SB $c:$?"; done
expect_eq "(d9) gh, curl, wget and ssh fail" " gh:1 curl:1 wget:1 ssh:1" "$SB"
expect_eq "(d10) …and each call is logged" "gh curl wget ssh" "$(awk '{ printf "%s%s", s, $2; s = " " }' "$T/s1/stub.log" 2>/dev/null)"

section "§BUILD: the staged builder makes each project a run at Step 4, under the declared test identity"
PY="$T/s1/py-project"
BO="$(bash "$T/s1/drv/mkrun.sh" "$PY" "$T/s1/drv/content-py.sh" 2>&1)"; RB=$?
expect_status "(b1) the python project is built" 0 "$RB"
expect_contains "(b2) …its plan at Step 4" "built py-project: .bionic/docs/plans/epic-01-walk/wave-01-walk.plan.md" "$BO"
expect_eq "(b3) …entered by the tool's own advance" "rc=0" "$(rc_of "$T/s1/cap/build-py-project.txt" 'enter Step 4')"
expect_eq "(b4) every commit is by the declared test identity" "$BIONIC_TEST_NAME <$BIONIC_TEST_EMAIL>" "$(git -C "$PY" log --format='%an <%ae>' | sort -u)"
expect_eq "(b5) git's user in the project, read under the walk's environment alone" "$BIONIC_TEST_NAME" \
  "$(env -i PATH="$PATH" bash -c '. "$1/drv/env.sh" && git -C "$1/py-project" config user.name' _ "$T/s1" 2>&1)"
expect_eq "(b6) the plan's header carries model_plan" "1" \
  "$(awk 'NR == 1 && /^---$/ { h = 1; next } h && /^---$/ { exit } h && /^model_plan: [^ ]/ { n++ } END { print n + 0 }' "$PY/.bionic/docs/plans/epic-01-walk/wave-01-walk.plan.md")"
( cd "$PY" && env -u PYTHONDONTWRITEBYTECODE python3 -m unittest >/dev/null 2>&1 && : > stray.txt )
expect_true "(b7) python's tests leave __pycache__ in the project" test -d "$PY/__pycache__"
expect_eq "(b8) …which git ignores: the stray file alone is untracked" "?? stray.txt" "$(git -C "$PY" status --porcelain)"
SO="$(bash "$T/s1/drv/mkrun.sh" "$T/s1/sh-project" "$T/s1/drv/content-sh.sh" 2>&1)"; RS=$?
expect_status "(b9) the shell project is built, its three born fixes registered" 0 "$RS"
expect_eq "(b10) …each by task-add, exit 0" "rc=0|rc=0|rc=0" \
  "$(for i in 2 3 4; do rc_of "$T/s1/cap/build-sh-project.txt" "task-add T$i"; done | paste -sd'|' -)"
BL="$(/usr/bin/grep -rhs '|ev=opinion|' "$T" | sort -u)"
expect_eq "(b11) …each second opinion asked of the builder's own stand-in: the three calls and each project's design" "5: calls 3, designs 2" \
  "$(/usr/bin/grep -c 'claude -p --model' "$T/s1/builder-claude.log"): calls $(printf '%s\n' "$BL" | /usr/bin/grep -vc '|form='), designs $(printf '%s\n' "$BL" | /usr/bin/grep -c '|form=design|')"
expect_contains "(b12) …the kit's claude, which objects here, logs the walk's own calls" "claude --version" "$(cat "$T/s1/claude-calls.log")"
expect_absent "(b13) …and the builder asked it nothing" "claude -p" "$(cat "$T/s1/claude-calls.log")"

section "§ONE-HOME: the builder engages the skill, draws Step 0 and plays only through the rehearsal"
homes() { /usr/bin/grep -rlF -e "$1" "$WALK" "$BIONIC_SCRIPTS_DIR/tests/lib/rehearsal.sh" | sed "s|^$BIONIC_SCRIPTS_DIR/||"; }
expect_eq "(o1) the skill is invoked in one file" "tests/lib/rehearsal.sh" "$(homes 'skill:"bionic:canonical-sdlc"')"
expect_eq "(o3) …the Step 0 card drawn in one" "tests/lib/rehearsal.sh" "$(homes 'step0')"
expect_contains "(o4) the builder calls the play" "rh_play" "$(cat "$WALK/drv/mkrun.sh")"

section "§REFUSED: no python3, no claude, no installed dependency, no tree or a folder holding something: it says so and stages nothing"
mkdir -p "$T/n1" "$T/nobin" "$T/noclaude"
for t in dirname ls cp rm mkdir jq sed; do ln -s "$(type -P "$t")" "$T/nobin/$t"; ln -s "$(type -P "$t")" "$T/noclaude/$t"; done
ln -s "$(type -P python3)" "$T/noclaude/python3"; ln -s "$T/fake/claude" "$T/nobin/claude"
ONP="$(PATH="$T/nobin" /bin/bash "$WALK/stage.sh" "$T/n1" 2>&1)"; RCN=$?
expect_status "(n1) no python3: exit 1" 1 "$RCN"
expect_contains "(n2) …it names python3" "python3 is missing" "$ONP"
expect_eq "(n3) …the folder is still empty" "0" "$(ls -A "$T/n1" | wc -l | tr -d ' ')"
mkdir -p "$T/n3"
anchor file tests/walk/stage.sh 'command -v python3 >/dev/null 2>&1 ||' 'true ||' "$M"
PATH="$T/nobin" /bin/bash "$M" "$T/n3" >/dev/null 2>&1
expect_ne "(n1m) MUTANT the check dropped: something is staged, so (n3) can fail" "0" "$(ls -A "$T/n3" | wc -l | tr -d ' ')"
mkdir -p "$T/n4"
ONC="$(PATH="$T/noclaude" /bin/bash "$WALK/stage.sh" "$T/n4" 2>&1)"; RCC=$?
expect_status "(n4) no claude: exit 1" 1 "$RCC"
expect_contains "(n5) …it names claude" "claude is missing" "$ONC"
expect_eq "(n6) …the folder is still empty" "0" "$(ls -A "$T/n4" | wc -l | tr -d ' ')"
mkdir -p "$T/n5" "$T/bare/.claude/plugins"; printf '{"version": 2, "plugins": {}}\n' > "$T/bare/.claude/plugins/installed_plugins.json"
OND="$(HOME="$T/bare" stage "$T/n5" 2>&1)"; RCD=$?
expect_status "(n7) a dependency not installed: exit 1" 1 "$RCD"
expect_contains "(n8) …it names the dependency" "the dependency $(set -- $DEPS; echo "$1")@" "$OND"
expect_eq "(n9) …the folder is still empty" "0" "$(ls -A "$T/n5" | wc -l | tr -d ' ')"
mkdir -p "$T/away" "$T/n6"; cp -R "$WALK" "$T/away/walk"
ONT="$(stage "$T/n6" "$T/away/walk/stage.sh" 2>&1)"; RCT=$?
expect_status "(n10) a kit with no tree around it: exit 1" 1 "$RCT"
expect_contains "(n11) …it names the manifest it cannot read" "cannot read the plugin manifest" "$ONT"
expect_eq "(n12) …the folder is still empty" "0" "$(ls -A "$T/n6" | wc -l | tr -d ' ')"
printf 'mine\n' > "$T/s3/keep.txt"
ONE="$(stage "$T/s3" 2>&1)"; RCE=$?
expect_status "(e1) a folder holding something: exit 2" 2 "$RCE"
expect_contains "(e2) …it says the folder is not empty" "is not empty" "$ONE"
expect_eq "(e3) …the folder holds its own file alone" "keep.txt" "$(ls -A "$T/s3")"
mkdir -p "$T/s5"; printf 'mine\n' > "$T/s5/keep.txt"
anchor file tests/walk/stage.sh '[ -z "$(ls -A "$dest")" ] ||' 'true ||' "$M"
stage "$T/s5" "$M" >/dev/null 2>&1
expect_contains "(e1m) MUTANT the check dropped: the kit lands beside the file, so (e3) can fail" "walk.env" "$(ls -A "$T/s5")"

section "§NO-CREDENTIAL: a file in the settings folder walk.env names is never copied or printed"
mkdir -p "$HOME/.config/bionic/walk" && printf 'MARKER-NOT-A-CREDENTIAL\n' > "$HOME/.config/bionic/walk/.credentials.json"
OUC="$(stage "$T/s4" 2>&1)"; RCC=$?
expect_status "(c1) it stages" 0 "$RCC"
expect_eq "(c2) the folder is read as the one that holds the marker" "MARKER-NOT-A-CREDENTIAL" "$(tr -d '\n' < "$HOME/.config/bionic/walk/.credentials.json")"
expect_empty "(c3) no staged file holds the marker" "$(/usr/bin/grep -rl 'MARKER-NOT-A-CREDENTIAL' "$T/s4" 2>/dev/null)"
expect_absent "(c4) the output holds no marker" "MARKER-NOT-A-CREDENTIAL" "$OUC"
mkdir -p "$T/s6"
anchor insert tests/walk/stage.sh 'echo "staged the walk kit' 'cp -R "$HOME/.config/bionic/walk" "$dest/cfg"' "$M"
stage "$T/s6" "$M" >/dev/null 2>&1
expect_contains "(c1m) MUTANT the settings folder copied: the marker is staged, so (c3) can fail" "MARKER-NOT-A-CREDENTIAL" "$(/usr/bin/grep -rh 'MARKER-NOT-A-CREDENTIAL' "$T/s6" 2>/dev/null)"

finish
