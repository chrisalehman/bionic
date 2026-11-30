#!/bin/bash
# tests/bash-walls.test.sh — the five walls of the one PreToolUse|Bash process, and how their verdicts combine: any
# block is a block, all reasons print, blocks before advisories; each wall's own verdict is its own suite's.
# farm-out-reminder answers on stdout as JSON, the other four by exit 2 on stderr; the fold keeps one JSON document.
# HOME, CLAUDE_PROJECT_DIR and BIONIC_PLUGINS_DIR point into the sandbox, away from the installed plugin.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
HOOK="${BIONIC_BASH_WALLS_UNDER_TEST:-${BIONIC_HOOKS_DIR}/bash-walls.sh}"

# The prelude is sourced before the framework; its header says why.
. "$(dirname "$0")/bash-walls.prelude.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/bound-marker.sh"

require_helpers mk_repo block_plan arm_roster mk_payload run_hook json_docs deny_reason \
                context_of line_of updated_timeout_of has_updated_input updated_command_of

setup_section "the repos"
R_QUIET="$(mk_repo quiet)"
R_PUSH="$(mk_repo push)"
R_TWO="$(mk_repo twoblocks)"
R_COMMIT="$(mk_repo commit)";   block_plan "$R_COMMIT"
R_BG="$(mk_repo background)"
ok "five repos built under $SANDBOX"

section "2 — the anti-vacuity control: each of the five still speaks through the one process"
# One payload per wall that only it answers, so no composition row below measures fewer walls than it claims.

run_hook "$(mk_payload "$R_QUIET" 'git push origin main')"
expect_status "2a: protect-main still refuses a push to main" 2 "$ST"

# `_wall_mentions_git` screens ahead of `git_argv_*` for protect-main and the evidence gate alike, so a
# backslash-newline between `g` and `it` must still read as git.
run_hook "$(mk_payload "$R_QUIET" "$(printf 'g\\\n''it push origin main')")"
expect_status "2b1: a 'g\<newline>it push' is a push — the screen does not hide it from protect-main" 2 "$ST"

run_hook "$(mk_payload "$R_QUIET" 'psql -c "DROP TABLE users"')"
expect_status "2c: protect-database still refuses a DROP" 2 "$ST"

run_hook "$(mk_payload "$R_COMMIT" 'git commit -m "step 5"')"
expect_status "2e: the evidence gate still refuses a commit its step's facts do not admit" 2 "$ST"

run_hook "$(mk_payload "$R_QUIET" 'bash tests/run.sh')"
expect_status "2g: farm-out-reminder still denies at exit 0 — its channel, not exit 2" 0 "$ST"
expect_eq "2h: …on the deny wire" "deny" \
  "$(printf '%s' "$OUT" | jq -r '.hookSpecificOutput.permissionDecision // ""' 2>/dev/null)"
expect_contains "2i: …naming the role it redirects to" "subagent_type: test-runner" "$(deny_reason)"

# `agent_type` silences farm-out-reminder, so this row reads one wall.
arm_roster "$R_BG"
run_hook "$(mk_payload "$R_BG" 'bash tests/run.sh' "$ACTOR" true Bash test-runner)"
expect_status "2j: background-suite-guard still refuses a backgrounded suite" 2 "$ST"

section "3 — two walls, one payload: both reasons print, in manifest order"

# The destructive literal is assembled at run time: the machine's own walls refuse a tool call that spells it.
DROPSQL="$(printf 'D%sP T%sLE users' 'RO' 'AB')"
run_hook "$(mk_payload "$R_TWO" "git push origin main && psql -c \"$DROPSQL\"")"
expect_status "3a: two blockers still block" 2 "$ST"
expect_true "3d: …in manifest order, by line" \
  test "$(line_of 'push refused')" -lt "$(line_of 'sql refused')"
# One line per blocker: two walls refusing one command are two refusals.
expect_eq "3e: exactly one user line per blocker — no more, no fewer" "2" \
  "$(printf '%s\n' "$ERR" | /usr/bin/grep -c '^bionic: ')"
expect_eq "3f2: …with the second wall's sentence on it exactly once, not twice" "1" \
  "$(printf '%s\n' "$ERR" | /usr/bin/grep -c 'sql refused')"

section "4 — a block and a model-facing nudge on one payload (R7)"

run_hook "$(mk_payload "$R_PUSH" 'git clone u d && git push origin main')"
expect_status "4a: the refusal decides the status" 2 "$ST"
expect_eq "4c: stdout carries exactly one JSON document" "1" "$(json_docs)"

section "9 — no library: fail-closed direction and reach, unchanged (R4)"
# protect-main and the evidence gate refuse when the library cannot load; the other three step aside.

BROKEN="$SANDBOX/broken-plugin"
mkdir -p "$BROKEN/hooks" "$SANDBOX/plugins-empty"
BROKEN_REAL="$(cd "$BROKEN" && pwd -P)"
cp "$HOOK" "$BROKEN/hooks/bash-walls.sh"
NOBIONIC="$SANDBOX/nowhere/deep"
mkdir -p "$NOBIONIC"

DRV_ST=0; DRV_ERR=""; DRV_OUT=""
drive_broken() {  # <command> <cwd>
  DRV_OUT=$(jq -n --arg s "$SID" --arg c "$2" --arg m "$1" \
      '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"Bash",tool_input:{command:$m}}' \
    | env HOME="$SANDBOX/home" BIONIC_PLUGINS_DIR="$SANDBOX/plugins-empty" \
          CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= \
          bash "$BROKEN/hooks/bash-walls.sh" 2>"$SANDBOX/.berr")
  DRV_ST=$?
  DRV_ERR=$(cat "$SANDBOX/.berr")
  return 0
}
require_helpers drive_broken

drive_broken 'git push origin main' "$NOBIONIC"
expect_status "9a: with no library the compound refuses a push" 2 "$DRV_ST"

drive_broken 'ls' "$NOBIONIC"
expect_status "9c: …and refuses a command it cannot classify, in a project with no .bionic" \
  2 "$DRV_ST"

drive_broken "claude plugin update bionic@bionic" "$NOBIONIC"
expect_status "9d: the repair itself is PERMITTED, whole-string matched" 0 "$DRV_ST"
expect_empty "9e: …silently" "$DRV_ERR"

drive_broken "bash $BROKEN_REAL/scripts/doctor.sh" "$NOBIONIC"
expect_status "9f: …and so is doctor" 0 "$DRV_ST"

drive_broken "bash $BROKEN_REAL/scripts/doctor.sh; git push origin main" "$NOBIONIC"
expect_status "9g: a repair with a command chained after it is not a repair" 2 "$DRV_ST"


section "10 — fail-closed is PER WALL, not per compound (A-56.1)"
# Fail-closed is per wall: a missing `cmd-class.sh` makes only the two walls that read it step aside. The tree is a
# plugin-shaped copy holding every library but the classifier.
NOCLASS="$SANDBOX/no-classifier"
mkdir -p "$NOCLASS/hooks" "$NOCLASS/scripts/lib"
for _nc in "${BIONIC_SCRIPTS_DIR}"/payload/scripts/lib/*.sh; do
  case "$(basename "$_nc")" in cmd-class.sh) continue ;; esac
  cp "$_nc" "$NOCLASS/scripts/lib/"
done
cp "$HOOK" "$NOCLASS/hooks/bash-walls.sh"
expect_true "10a: the fixture library is whole except for the classifier" \
  test ! -e "$NOCLASS/scripts/lib/cmd-class.sh" -a -r "$NOCLASS/scripts/lib/git-argv.sh"

R_NOCLASS="$(mk_repo noclassifier)"
arm_roster "$R_NOCLASS"
NC_ST=0; NC_ERR=""; NC_OUT=""
drive_noclass() {  # <payload>
  NC_OUT=$(printf '%s' "$1" | env HOME="$FAKE_HOME" \
      BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" CLAUDE_CODE_SESSION_ID="$SID" \
      CLAUDE_PROJECT_DIR= bash "$NOCLASS/hooks/bash-walls.sh" 2>"$SANDBOX/.nerr")
  NC_ST=$?
  NC_ERR=$(cat "$SANDBOX/.nerr")
  return 0
}
require_helpers drive_noclass

drive_noclass "$(mk_payload "$R_NOCLASS" 'git push origin main')"
expect_status "10b: a push is STILL refused with the classifier absent" 2 "$NC_ST"
expect_contains "10c: …by protect-main's own fact, not by the loader arm" \
  "push refused" "$NC_ERR"
expect_absent "10d: …and nothing on this stream says the library would not load" \
  "cannot load the bionic library" "$NC_ERR"

drive_noclass "$(mk_payload "$R_NOCLASS" 'ls')"
expect_status "10e: an ordinary command PASSES, where the union refused it" 0 "$NC_ST"
expect_empty "10f: …writing nothing to stdout" "$NC_OUT"

drive_noclass "$(mk_payload "$R_NOCLASS" 'bash tests/run.sh' "$ACTOR" true)"
expect_status "10g: a backgrounded suite is neither refused nor classified" 0 "$NC_ST"
expect_empty "10h: …with nothing on stdout" "$NC_OUT"
expect_contains "10i: farm-out-reminder names the file it could not load" \
  "farm-out-reminder: library cmd-class.sh not found" "$NC_ERR"
expect_contains "10j: background-suite-guard names it too, for itself" \
  "background-suite-guard: library cmd-class.sh not found" "$NC_ERR"
expect_contains "10k: …and both point at the diagnosis" "/bionic:doctor" "$NC_ERR"
expect_eq "10l: …one line per wall that stood down, and no more" "2" \
  "$(printf '%s\n' "$NC_ERR" | grep -c .)"

R_ARMED="$(mk_repo noclassifier-control)"
arm_roster "$R_ARMED"
run_hook "$(mk_payload "$R_ARMED" 'bash tests/run.sh' "$ACTOR" true)"

section "§STAGE — a refusal keeps its words whatever the temp directory holds (wave-27 T71; diagnosis EG6l)"
# A refusal keeps its words whatever sits at `$TMPDIR/bionic-gate-$$` and however the temp directory fails. Planting
# and gating in one shell holds the pid; STAGE-e's `bash -c` plants and then `exec`s the hook, which keeps it.

WALLS_LIB="$BIONIC_HOOKS_DIR/../payload/scripts/lib"
[ -d "$WALLS_LIB" ] || WALLS_LIB="$BIONIC_HOOKS_DIR/../scripts/lib"
ST_OUT=""; ST_ERR=""; ST_RC=0; ST_TMP=""; ST_DIR=""
st_drive() {  # <name> <before the gate> <stub> [<after the gate>] — sets ST_OUT/ST_ERR/ST_RC
  ST_DIR="$SANDBOX/stage-$1"; ST_TMP="$ST_DIR/tmp"; mkdir -p "$ST_TMP"
  {
    printf '%s\n' '#!/bin/bash' 'set -uo pipefail'
    printf 'export TMPDIR=%s\n' "$ST_TMP"
    printf '. "%s/refuse.sh"\n. "%s/fold.sh"\n. "%s/walls.sh"\n' "$WALLS_LIB" "$WALLS_LIB" "$WALLS_LIB"
    printf '%s\n' "$3"
    printf '%s\n' 'COMMAND="git commit -m x"' 'OLD="$TMPDIR/bionic-gate-$$"'
    printf '%s\n' 'sig() { /bin/ls -ldin "$OLD" 2>&1; if [ -d "$OLD" ] && [ ! -L "$OLD" ]; then /bin/ls -A "$OLD"; for f in "$OLD"/*; do [ -f "$f" ] && /bin/cat "$f"; done; elif [ -f "$OLD" ] && [ ! -L "$OLD" ]; then /bin/cat "$OLD"; fi; }'
    printf '%s\n' "$2"
    printf '%s\n' 'bionic_fold PreToolUse wall_evidence_gate; ST_GATE=$?'
    printf '%s\n' "${4:-:}"
    printf '%s\n' 'exit $ST_GATE'
  } > "$ST_DIR/drive.sh"
  ST_OUT=$(bash ${ST_X:-} "$ST_DIR/drive.sh" 2>"$ST_DIR/err"); ST_RC=$?
  ST_ERR=$(cat "$ST_DIR/err" 2>/dev/null)
}
st_first() { printf '%s\n' "$ST_ERR" | awk 'NF { print; exit }'; }

ST_FACT="the step-6 readings are not all held"
ST_FIX="record the missing reading"
ST_LINE="bionic: commit refused — $ST_FACT ($ST_FIX)"
ST_REFUSING="_eg_body() { refuse exit2 commit \"$ST_FACT\" \"$ST_FIX\" \"- adversarial: no reading, and no waiver\"; }"
ST_SILENT='_eg_body() { exit 0; }'
ST_BEFORE='sig > "$TMPDIR/../before"'
ST_AFTER='sig > "$TMPDIR/../after"; [ -z "${ST_WD:-}" ] || kill "$ST_WD" 2>/dev/null'

# st_planted <tag> <shape> <plant> — one row set per shape left at the old name.
st_planted() {
  st_drive "$1" "$3
$ST_BEFORE" "$ST_REFUSING" "$ST_AFTER"
  expect_status "STAGE-$1a: $2 at bionic-gate-<this pid>: the commit is still refused" 2 "$ST_RC"
  expect_eq "STAGE-$1b: …and its first line is the refusal's own fact and fix" "$ST_LINE" "$(st_first)"
  expect_absent "STAGE-$1c: …never the malformed line" "own refusal is malformed" "$ST_ERR"
  expect_absent "STAGE-$1d: …and nothing planted there is read" "PLANTED" "$ST_OUT$ST_ERR"
  expect_contains "STAGE-$1e: the planted thing was there before the gate" "bionic-gate-" \
    "$(cat "$ST_DIR/before" 2>/dev/null)"
  expect_eq "STAGE-$1f: …and is exactly as it was after it (not removed, not followed)" \
    "$(cat "$ST_DIR/before" 2>/dev/null)" "$(cat "$ST_DIR/after" 2>/dev/null)"
}

st_planted dir "a full five-file stage" \
  'mkdir -m 700 "$OLD"; for i in 1 2 3 4 5; do printf "PLANTED$i" > "$OLD/$i"; done'
st_planted file "a regular file" 'printf PLANTED-FILE > "$OLD"'
# A FIFO blocks an open, so a watchdog ends a hung drive at 30 s; its fds go to /dev/null.
st_planted fifo "a FIFO" \
  'mkfifo "$OLD"; { sleep 30; kill -9 $$; } >/dev/null 2>&1 </dev/null & ST_WD=$!'
st_planted link "a dangling symlink" 'ln -s "$TMPDIR/nowhere" "$OLD"'

ST_HT="$SANDBOX/stage-hook"; mkdir -p "$ST_HT"
OUT=$(printf '%s' "$(mk_payload "$R_COMMIT" 'git commit -m "step 5"')" | env HOME="$FAKE_HOME" \
        BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" CLAUDE_CODE_SESSION_ID="$SID" \
        CLAUDE_PROJECT_DIR= TMPDIR="$ST_HT" \
        bash -c 'mkdir -m 700 "$TMPDIR/bionic-gate-$$" || exit 99; printf PLANTED > "$TMPDIR/bionic-gate-$$/1"; exec bash "$0"' "$HOOK" \
        2>"$SANDBOX/.err")
ST=$?; ERR=$(cat "$SANDBOX/.err")
expect_status "STAGE-e1: the real hook, a stage already at its pid: the commit is refused" 2 "$ST"
expect_absent "STAGE-e3: …never the malformed line" "own refusal is malformed" "$ERR"
expect_eq "STAGE-e4: …and the stage it found is still there, untouched" "PLANTED" \
  "$(cat "$ST_HT"/bionic-gate-*/1 2>/dev/null)"

# The `cat` shim SIGKILLs the gate's shell on its first call; `$BASHPID` is bash 4's, so that pid is read as the PPID
# of an exec'd `sh`.
ST_KSHIM="$SANDBOX/killshim"; mkdir -p "$ST_KSHIM"
printf '%s\n' '#!/bin/bash' \
  'if [ -n "${KILL_FLAG:-}" ] && [ ! -e "$KILL_FLAG" ]; then : > "$KILL_FLAG"; kill -9 "$KILL_PID"; sleep 1; fi' \
  'exec /bin/cat "$@"' > "$ST_KSHIM/cat"
chmod +x "$ST_KSHIM/cat"
st_drive kill "{ ( KILL_PID=\$(exec sh -c 'echo \$PPID'); export KILL_PID; PATH=\"$ST_KSHIM:\$PATH\" KILL_FLAG=\"\$TMPDIR/../killflag\" bionic_fold PreToolUse wall_evidence_gate ); echo \"\$?\" > \"\$TMPDIR/../killed\"; } >/dev/null 2>&1" \
  "$ST_REFUSING"
expect_eq "STAGE-k1: control — the first gate really was killed (KILL, 137)" "137" \
  "$(cat "$ST_DIR/killed" 2>/dev/null)"
expect_status "STAGE-k2: the next refusing gate at the same pid refuses" 2 "$ST_RC"
expect_eq "STAGE-k3: …in its own words" "$ST_LINE" "$(st_first)"
expect_absent "STAGE-k4: …never the malformed line" "own refusal is malformed" "$ST_ERR"

st_drive ten ': > "$TMPDIR/keep.me"; for i in 1 2 3 4 5 6 7 8 9; do bionic_fold PreToolUse wall_evidence_gate 2>/dev/null; echo "$?" >> "$TMPDIR/../rcs"; done' \
  "$ST_REFUSING" '/bin/ls -A "$TMPDIR" > "$TMPDIR/../left"'
expect_eq "STAGE-t1: ten refusing gates each exit 2" "2 2 2 2 2 2 2 2 2 2" \
  "$(tr '\n' ' ' < "$ST_DIR/rcs" 2>/dev/null)$ST_RC"
expect_eq "STAGE-t2: …and the temp directory holds only what was there before" "keep.me" \
  "$(cat "$ST_DIR/left" 2>/dev/null)"

st_drive ro 'chmod 500 "$TMPDIR"' "$ST_REFUSING" 'chmod 700 "$TMPDIR"'
expect_status "STAGE-h1: TMPDIR of mode 500: the commit is refused" 2 "$ST_RC"
expect_eq "STAGE-h2: …with its own first line" "$ST_LINE" "$(st_first)"
st_drive gone 'export TMPDIR=/nonexistent/x' "$ST_REFUSING"
expect_status "STAGE-i1: TMPDIR=/nonexistent/x: the commit is refused" 2 "$ST_RC"
expect_eq "STAGE-i2: …with its own first line" "$ST_LINE" "$(st_first)"

run_hook "$(mk_payload "$R_QUIET" 'bash tests/run.sh')"
ST_DENY_OK="$OUT"
for ST_BAD in ro gone; do
  if [ "$ST_BAD" = ro ]; then ST_T="$SANDBOX/stage-hook-ro"; mkdir -p "$ST_T"; chmod 500 "$ST_T"
  else ST_T=/nonexistent/x; fi
  run_hook "$(mk_payload "$R_QUIET" 'git push origin main')" TMPDIR="$ST_T"
  expect_status "STAGE-$ST_BAD-p1: protect-main still refuses a push to main" 2 "$ST"
  run_hook "$(mk_payload "$R_COMMIT" 'git commit -m "step 5"')" TMPDIR="$ST_T"
  expect_status "STAGE-$ST_BAD-g1: the evidence gate still refuses the commit" 2 "$ST"
  run_hook "$(mk_payload "$R_QUIET" 'bash tests/run.sh')" TMPDIR="$ST_T"
  expect_status "STAGE-$ST_BAD-d1: farm-out-reminder still denies on its own channel" 0 "$ST"
  expect_nonempty "STAGE-$ST_BAD-d2: …its JSON is on stdout" "$OUT"
  expect_eq "STAGE-$ST_BAD-d3: …byte for byte what a writable TMPDIR gets" "$ST_DENY_OK" "$OUT"
  [ "$ST_BAD" = ro ] && chmod 700 "$ST_T"
done

# The stub closes its own stdout, the pipe the refusal travels on, then refuses.
st_drive pipe ':' "_eg_body() { exec 1>&-; refuse exit2 commit \"$ST_FACT\" \"$ST_FIX\" \"detail\"; }"
ST_FALLBACK="bionic: commit refused — the evidence gate could not stage its refusal on its pipe (commit again)"
expect_status "STAGE-j1: a refusal that cannot be staged still refuses the commit" 2 "$ST_RC"
expect_absent "STAGE-j3: …it does not say malformed" "malformed" "$ST_ERR"
expect_absent "STAGE-j4: …and does not send the user to doctor" "doctor" "$ST_ERR"
expect_true "STAGE-j5: …in at most 100 columns" \
  test "$(printf '%s' "$ST_FALLBACK" | LC_ALL=en_US.UTF-8 awk '{ print length($0) }')" -le 100

st_drive arity ':' "_eg_body() { refuse exit2 commit \"$ST_FACT\" \"$ST_FIX\"; }"
expect_status "STAGE-m1: a refusal with four arguments still refuses the commit" 2 "$ST_RC"

# The record is `\036` then five fields split by `\037`; a field holding either byte shows it as `?`.
st_drive sep ':' "_eg_body() { refuse exit2 commit \$'the \\037fact\\036 here' \$'fix\\037 it' \$'a \\036detail\\037 line'; }"
expect_status "STAGE-n1: a refusal whose fields hold the separators still refuses" 2 "$ST_RC"
expect_contains "STAGE-n3: …the detail keeps its words too" "a ?detail? line" "$ST_ERR"
st_drive nl ':' "_eg_body() { refuse exit2 commit \$'$ST_FACT\\n\\n' \$'$ST_FIX\\n' \$'the detail\\n\\n\\n'; }"
expect_status "STAGE-n4: fields ending in line breaks still refuse" 2 "$ST_RC"
expect_eq "STAGE-n5: …and lose them, as the files did" "$ST_LINE" "$(st_first)"
expect_eq "STAGE-n6: …the detail too: it is the last line on the stream" "the detail" \
  "$(printf '%s\n' "$ST_ERR" | awk 'NF { l = $0 } END { print l }')"
st_drive out ':' "_eg_body() { printf 'BODY-LINE-1\\nBODY-LINE-2\\n'; refuse exit2 commit \"$ST_FACT\" \"$ST_FIX\" \"d\"; }"
expect_status "STAGE-n7: a body that prints on stdout and then refuses still refuses" 2 "$ST_RC"
expect_eq "STAGE-n8: …and what it printed is on the hook's stdout, whole" \
  "BODY-LINE-1
BODY-LINE-2" "$ST_OUT"
expect_eq "STAGE-n9: …beside its refusal on stderr" "$ST_LINE" "$(st_first)"
st_drive outq ':' "_eg_body() { printf 'BODY-QUIET\\n'; exit 0; }"
expect_status "STAGE-n10: a body that prints on stdout and refuses nothing exits 0" 0 "$ST_RC"
expect_eq "STAGE-n11: …and what it printed is on the hook's stdout" "BODY-QUIET" "$ST_OUT"

# `bash -x` prints one `+` line per external command; the refusing drive is the positive on the same counter.
ST_EXT='^\++ (jq|grep|awk|sed|cut|tr|git|date|stat|find|sort|uniq|head|tail|wc|mkdir|rm|mktemp|cat|ls|mv|cp|ln)( |$)'
ST_X=-x st_drive quiet ': > "$TMPDIR/keep.me"' "$ST_SILENT" '/bin/ls -A "$TMPDIR" > "$TMPDIR/../left"'
expect_status "STAGE-q1: the silent gate exits 0" 0 "$ST_RC"
expect_eq "STAGE-q2: …forking no external command" "0" \
  "$(printf '%s\n' "$ST_ERR" | grep -cE "$ST_EXT" || true)"
expect_eq "STAGE-q3: …and leaving no file" "keep.me" "$(cat "$ST_DIR/left" 2>/dev/null)"
ST_X=-x st_drive quietpos ':' "$ST_REFUSING"
expect_true "STAGE-q4: control — the same counter sees the refusing gate's forks" \
  test "$(printf '%s\n' "$ST_ERR" | grep -cE "$ST_EXT" || true)" -ge 1

section "13 — §cwd-split: the push wall judges the payload's cwd, not the hook process's own (D2, REQ-5)"
# The hook's cwd and the payload's differ on purpose: every other row lets the hook inherit this suite's.
# run_hook_in <dir> <payload> [env...] — run_hook, with the hook process started in <dir>.
run_hook_in() {
  local dir="$1" payload="$2"; shift 2
  OUT=$(cd "$dir" && printf '%s' "$payload" | env HOME="$FAKE_HOME" \
          BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" CLAUDE_CODE_SESSION_ID="$SID" \
          CLAUDE_PROJECT_DIR= "$@" bash "$HOOK" 2>"$SANDBOX/.err")
  ST=$?
  ERR=$(cat "$SANDBOX/.err")
  return 0
}

# mk_cwd_repo <name> <branch> <engaged:yes|no> — a real repo on <branch>, by `git init -b`.
mk_cwd_repo() {
  local repo="$SANDBOX/$1"
  mkdir -p "$repo/.bionic/tmp"
  git -C "$repo" init -q -b "$2" 2>/dev/null
  git -C "$repo" config user.email t@example.com
  git -C "$repo" config user.name "T"
  printf 'seed\n' > "$repo/README.md"
  git -C "$repo" add README.md
  git -C "$repo" commit -qm seed 2>/dev/null
  [ "$3" = yes ] && : > "$repo/.bionic/tmp/engaged-$SID.state"
  printf '%s' "$repo"
}

# Engagement is read from the payload's cwd (CLAUDE_PROJECT_DIR is empty), so the launch repos carry no marker.
CWD_LAUNCH_MAIN="$(mk_cwd_repo cwd-launch-main main no)"
CWD_LAUNCH_FEATURE="$(mk_cwd_repo cwd-launch-feature feature/launch no)"

CWD_PAYLOAD_FEATURE="$(mk_cwd_repo cwd-payload-feature feature/payload yes)"
CWD_PAYLOAD_MAIN="$(mk_cwd_repo cwd-payload-main main yes)"
CWD_FALLBACK="$(mk_cwd_repo cwd-fallback main yes)"

expect_eq "13-setup: the launch repo is on main" "main" \
  "$(git -C "$CWD_LAUNCH_MAIN" symbolic-ref --short HEAD 2>/dev/null)"
expect_eq "13-setup: the other launch repo is on a feature branch" "feature/launch" \
  "$(git -C "$CWD_LAUNCH_FEATURE" symbolic-ref --short HEAD 2>/dev/null)"

# `git push origin HEAD` names no destination, so only the block scoped to the payload's branch judges it.
run_hook_in "$CWD_LAUNCH_MAIN" "$(mk_payload "$CWD_PAYLOAD_FEATURE" 'git push origin HEAD')"
expect_status "13a: process on main + payload cwd on a feature branch — allowed" 0 "$ST"
expect_empty "13b: …silently, on both streams" "$OUT$ERR"

run_hook_in "$CWD_LAUNCH_FEATURE" "$(mk_payload "$CWD_PAYLOAD_MAIN" 'git push origin HEAD')"
expect_status "13c: process on a feature branch + payload cwd on main — refused" 2 "$ST"
expect_contains "13d: …in the existing words" "the current branch is protected" "$ERR"

# With an empty `.cwd`, `bionic_context` falls back to `pwd`.
run_hook_in "$CWD_FALLBACK" "$(mk_payload "" 'git push origin HEAD')"
expect_status "13e: no usable payload cwd — falls back to the hook's own directory, refused" 2 "$ST"
expect_contains "13f: …in the existing words" "the current branch is protected" "$ERR"

section "§VERDICT / §RULED — the matrix asks for a verdict from step 6 and for a ruling from step 8"
# fails-when: a REFUTED row is refused at 6; an empty auditor cell passes 6; an unruled row passes 8 or opens no
#   item; a waived row is refused at 8; a T4 row its approval confirms is refused at 8; a second definition of the
#   predicate, or a parser of the user's confirmation outside walls.sh.
R_RU="$(mk_repo ruled)"
H_RU="$(git -C "$R_RU" rev-parse HEAD)"
RU_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib"
RU_POKER="${BIONIC_HOOKS_DIR}/session-poker.sh"
ru_reading() { bash -c '. "$1/proof.sh" && shift && proof_line "$@"' _ "$RU_LIB" review "$H_RU" 2026-10-12T12:00:00Z "$@"; }
ru_plan() {  # <current> <the second row's tier | status | evidence | auditor> [<its block lines>] -> the plan text
  printf -- '---\ngoverning-skill: canonical-sdlc\ncanonical_sdlc_version: 14\nintent: build\nrigor: double\nscale: wave\n'
  printf 'deploy_target: none\nuse_worktree: false\nhas_ui: false\nwalk: exempt\n---\n# plan\n\n## SDLC State\n\n'
  printf 'current: %s\nworking-branch: feature/t23\napproved-by: fixture 2026-09-22T00:00Z approved\n' "$1"
  printf -- '- Step 4: dispatched, record/r/dispatch.md\n  worktree: .\n  base-sha: %s\n  branch: feature/t23\n' "$H_RU"
  printf -- '- Step 5: floor green, record/r/floor.log\n  auditor: CONFIRMED, record/r/audit.md\n'
  printf -- '- Step 6: review at record/r/review.md\n'
  [ "$1" -ge 7 ] && printf -- '- Step 7: documented at record/r/docs.md\n  n/a: no decision this run\n'
  bash -c '. "$1/proof.sh" && proof_floor_line "$2" 2026-10-12T11:00:00Z record/r/floor.log ""' _ "$RU_LIB" "$H_RU"
  ru_reading record/r/evidence.md evidence w-read pass piece
  ru_reading record/r/adversarial.md adversarial w-read pass piece
  ru_reading record/r/structure.md structure w-read pass piece
  ru_reading record/r/adversarial-whole.md adversarial w-read pass whole
  ru_reading record/r/structure-whole.md structure w-read pass whole
  printf '\n## Verification Matrix\n\nstack-health: n/a: no long-running serve\n\n'
  printf '| AC | tier | status | evidence | auditor |\n|---|---|---|---|---|\n| AC-1 | T1 | discharged | see AC-1 | CONFIRMED |\n'
  printf '| AC-2 | %s |\n\n' "$2"
  printf 'AC-1:\n  fails-when: the planted defect\n  evidence: record/generic-evidence.md\n'
  printf 'AC-2:\n  fails-when: a second planted defect\n  evidence: record/generic-evidence.md\n'
  [ -z "${3:-}" ] || printf '%s\n' "$3"
}
RU_OUT=""; RU_RC=0
ru_poke() {  # <verb args...> -> RU_OUT (both streams), RU_RC of session-poker.sh in the repository, as this session
  RU_OUT="$( cd "$R_RU" && env HOME="$FAKE_HOME" BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" CLAUDE_CODE_SESSION_ID="$SID" \
    CLAUDE_PROJECT_DIR= bash "$RU_POKER" "$@" 2>&1 )"; RU_RC=$?
}
ru_owed() { bash -c '. "$1/owed.sh"; OWED_ROOT="$2" OWED_SID="$3" owed_list' _ "$RU_LIB" "$R_RU" "$SID" 2>/dev/null | cut -f1 | sort | paste -sd, -; }

# ru_put <current> <eval type> <evidence review: pass | fail, waived | none, the question waived> [<log line>...]
#   -> RU_P, a bound run whose auditor cell is that review's verdict.
ru_put() {
  local c="$1" ty="$2" ev="$3" t; shift 3
  t="$(ru_plan "$c" 'T1 | discharged | see AC-2 | CONFIRMED')"
  [ "$ev" = pass ] || t="$(printf '%s\n' "$t" | /usr/bin/grep -v 'question=evidence')"
  [ "$ev" = pass ] || set -- "run/v1|ev=waiver|question=evidence|head=$H_RU|by=Dana|said=ship it|at=2026-10-12T12:11:00Z" "$@"
  [ "$ev" != fail ] || set -- "run/v1|ev=proof|kind=review|head=$H_RU|question=evidence|result=fail|scope=piece|reader=w-read|evidence=record/r/evidence-2.md|at=2026-10-12T12:10:00Z" "$@"
  EG6_AC=AC-2 eg6_world "$R_RU" "$t" "$ty" "$@"; RU_P="$EG6_PAGE"
  bound_marker "$R_RU" "$SID" "$RU_P" >/dev/null 2>&1
}
ru_step() { bash "$RU_LIB/../reader.sh" "$RU_P" step 2>/dev/null | head -1; }
git -C "$R_RU" checkout -q -B wave/01-fixture
RU_AP='run/v1|ev=approval|key=AC-2|by=Dana|said=opened the page and read the line back|at=2026-10-12T12:20:00Z'

ru_put 5 unit fail
RU_STEP_LOG="$(bash -c '. "$1/reader.sh" && reader_log "$2"' _ "$RU_LIB" "$RU_P")"; RU_SUMS="$(cksum "$RU_STEP_LOG" 2>&1)"
ru_poke current 6 --check
expect_eq "VERDICT-1: a REFUTED row with no waiver — current 6 --check passes, and appends nothing to the run's log" "0|$RU_SUMS" "$RU_RC|$(cksum "$RU_STEP_LOG" 2>&1)"
expect_contains "VERDICT-1b: …saying it would advance" "current 6 --check: would advance" "$RU_OUT"
ru_put 5 unit none
ru_poke current 6 --check
expect_eq "VERDICT-2: an empty auditor cell on a T1 row — current 6 --check refuses, an answer: exit 0, saying it would refuse" "0|1" \
  "$RU_RC|$(printf '%s\n' "$RU_OUT" | /usr/bin/grep -c -- 'current 6 --check: would refuse')"
expect_contains "VERDICT-2b: …naming the row" "the auditor has not confirmed AC-2" "$RU_OUT"

ru_put 7 unit fail
ru_poke current 8 --check
expect_eq "RULED-1: an unruled REFUTED row — current 8 --check refuses, an answer: exit 0, saying it would refuse" "0|1" \
  "$RU_RC|$(printf '%s\n' "$RU_OUT" | /usr/bin/grep -c -- 'current 8 --check: would refuse')"
expect_contains "RULED-1b: …naming the row in the matrix arm's words" "the auditor has not confirmed AC-2" "$RU_OUT"
expect_eq "RULED-1c: …and the check writes no item" "" "$(ru_owed)"
ru_poke current 8
expect_eq "RULED-1d: the advance itself refuses too, the run's step unchanged" "1|n=7" "$RU_RC|$(ru_step)"
expect_eq "RULED-1e: …and the judge opens one row:AC-2 item for the card to settle" "row:AC-2" "$(ru_owed)"
ru_put 7 human none "$RU_AP"
ru_poke current 8 --check
expect_eq "RULED-4: a T4 row its approval confirms, its cell empty — current 8 --check passes, saying it would advance" "0|1" \
  "$RU_RC|$(printf '%s\n' "$RU_OUT" | /usr/bin/grep -c -- 'current 8 --check: would advance')"
ru_put 7 unit fail
printf 'run/v1|ev=waiver|ac=AC-2|by=Dana|said=waive it|at=2026-10-20T00:00:00Z\n' >> "$RU_STEP_LOG"
seal_fixture "$RU_P" "$RU_STEP_LOG"
ru_poke current 8 --check
expect_eq "RULED-2: the same row waived — current 8 --check passes, saying it would advance" "0|1" \
  "$RU_RC|$(printf '%s\n' "$RU_OUT" | /usr/bin/grep -c -- 'current 8 --check: would advance')"
ru_poke current 8
expect_eq "RULED-2b: the advance appends step 8" "0|n=8" "$RU_RC|$(ru_step)"
expect_eq "RULED-2c: …and the row:AC-2 item RULED-1e read open is closed" "" "$(ru_owed)"

ru_put 6 unit pass
RU_LOG="$RU_STEP_LOG"
ru_verdict() { bash -c '. "$1/units.sh" && . "$1/walls.sh" && PLAN="$2" && matrix_load "$2" "$3" && awk -F"\037" "\$1 == \"AC-2\" { print \$6 }" <<< "$MATRIX_CELLS"' \
  _ "$RU_LIB" "$RU_P" "$(git -C "$R_RU" rev-parse HEAD)" 2>/dev/null; }
ru_commit() { run_hook "$(mk_payload "$R_RU" 'git commit -m x')"; }
printf 'more prose\n' >> "$R_RU/README.md"; git -C "$R_RU" commit -qam prose; ru_commit
expect_eq "STANDING-1: past the review's head a prose commit the judge covers keeps the verdict, and a commit is admitted" "CONFIRMED|0" "$(ru_verdict)|$ST"
[ "$ST" = 0 ] || printf '      the gate said: %s\n' "$ERR" | head -3
printf 'x\n' > "$R_RU/lib.sh"; git -C "$R_RU" add lib.sh; git -C "$R_RU" commit -qm code; ru_commit
expect_eq "STANDING-2: …a code commit it does not cover ends it: no verdict, the commit refused" "|2" "$(ru_verdict)|$ST"
expect_contains "STANDING-2b: …naming the row" "the auditor has not confirmed AC-2" "$ERR"
printf 'run/v1|ev=proof|kind=review|head=%s|evidence=record/r/evidence-2.md|question=evidence|reader=w-read|result=fail|scope=piece|at=2026-10-12T13:00:00Z\n' "$H_RU" >> "$RU_LOG"
seal_fixture "$RU_P" "$RU_LOG"
git -C "$R_RU" reset -q --hard "$H_RU"
expect_eq "STANDING-3: a failing review after the passing one at the same head: the passing one no longer stands" "REFUTED" "$(ru_verdict)"

RU_WALLS="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/walls.sh"
expect_eq "RULED-ONE: matrix_row_ruled has exactly one definition in walls.sh" "1" \
  "$(/usr/bin/grep -c '^matrix_row_ruled()' "$RU_WALLS")"
RU_UC="$(/usr/bin/grep -rn 'user-confirmed' "${BIONIC_HOOKS_DIR}" "${BIONIC_HOOKS_DIR}/../payload/scripts")"
expect_contains "RULED-ONE-d: …the search reads walls.sh's own parser of the key" "lib/walls.sh:" "$RU_UC"
expect_eq "RULED-ONE-c: …and nothing names user-confirmed outside walls.sh and the reader's files, no writer of it either" "" \
  "$(printf '%s\n' "$RU_UC" | /usr/bin/grep -v 'walls.sh' | /usr/bin/grep -vE 'lib/reader\.sh:')"

section "§AWAITS — at 15 a criterion the person confirms, proved and not yet confirmed, owes the confirmation at 8 and nothing before"
# fails-when: a commit at 6 or 7 is refused for the confirmation; the advance to 8 passes, or opens no item; a commit at
#   8 is admitted with no approval, or refused with one written after the proof; any of these at single rigor but the
#   judge's item, which double alone asks.
R_AW="$(mk_repo awaits)"; H_AW="$(git -C "$R_AW" rev-parse HEAD)"; git -C "$R_AW" checkout -q -B wave/01-fixture
AW_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib"
aw_ev() { bash -c '. "$1/proof.sh" && shift && proof_event "$@"' _ "$AW_LIB" "$AW_P" "$@"; }
aw_approve() { bash -c '. "$1/proof.sh" && proof_approval_event "$2" AC-1.1 by=Dana "said=opened the page and read the line back"' _ "$AW_LIB" "$AW_P"; }
aw_put() {  # <current> <rigor> -> AW_P, the run at 15 bound to this session, its criterion proved and not confirmed
  local q
  rm -rf "$R_AW/.bionic/docs/plans/epic-99-fixture" "$R_AW/.bionic/docs/record/wave-01-fixture"
  AW_P="$(plan_fixture --current "$1" "$R_AW/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave)"
  sed -i.bak -e "s/^rigor: .*/rigor: $2/" -e "s/^base-sha: .*/base-sha: $H_AW\\
adrs: none — no decision this run/" -e 's/| AC-1\.1 | hermetic |/| AC-1.1 | human |/' "$AW_P"
  rm -f "$AW_P.bak"
  # Sealed here, or the appender's first proof line reads the rewrite as a changed plan.
  seal_fixture "$AW_P"
  aw_ev kind=regression "head=$H_AW" evidence=record/floor.log
  for q in evidence:piece adversarial:piece structure:piece adversarial:whole structure:whole; do
    aw_ev kind=review "head=$H_AW" evidence=record/generic-evidence.md "question=${q%:*}" reader=w-read result=pass "scope=${q#*:}"
  done
  aw_ev ac=AC-1.1 evidence=record/generic-evidence.md
  [ "$1" != 8 ] || bash -c '. "$1/proof.sh" && proof_step_event "$2" 8 "cleanup=n/a: kept"' _ "$AW_LIB" "$AW_P"
  bound_marker "$R_AW" "$SID" "$AW_P" >/dev/null 2>&1
}
aw_commit() { run_hook "$(mk_payload "$R_AW" 'git commit -m x')"; }
AW_OUT=""; AW_RC=0
aw_poke() {  # <verb args...> -> AW_OUT (both streams), AW_RC of session-poker.sh in the repository, as this session
  AW_OUT="$( cd "$R_AW" && env HOME="$FAKE_HOME" BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" CLAUDE_CODE_SESSION_ID="$SID" \
    CLAUDE_PROJECT_DIR= bash "${BIONIC_HOOKS_DIR}/session-poker.sh" "$@" 2>&1 )"; AW_RC=$?
}
aw_owed() { bash -c '. "$1/owed.sh"; OWED_ROOT="$2" OWED_SID="$3" owed_list' _ "$AW_LIB" "$R_AW" "$SID" 2>/dev/null | cut -f1 | sort | paste -sd, -; }
aw_step() { bash "$AW_LIB/../reader.sh" "$AW_P" step 2>/dev/null | head -1; }
# aw_awaits <tier> <status> <auditor cell> <user-confirmed value> <waiver 1|0> -> matrix_row_awaits' exit, asked
#   from a subshell that sources the library.
aw_awaits() { bash -c '. "$1/walls.sh" >/dev/null 2>&1 && shift && matrix_row_awaits "$@"' _ "$AW_LIB" "$@"; echo $?; }
expect_eq "AW-0: a proved T4 criterion under CONFIRMED with no confirmation awaits its person; confirmed, under REFUTED, or of another tier, it does not" \
  "0|1|1|1" "$(aw_awaits T4 discharged CONFIRMED '' 0)|$(aw_awaits T4 discharged CONFIRMED 'Dana 2026-10-04 read it back' 0)|$(aw_awaits T4 discharged REFUTED '' 0)|$(aw_awaits T2 discharged CONFIRMED '' 0)"

for AW_R in double single; do
  aw_put 6 "$AW_R"; aw_commit
  expect_eq "AW-1 ($AW_R): a commit at 6 owes nothing for the criterion awaiting its person" "0" "$ST"
  [ "$ST" = 0 ] || printf '      the gate said: %s\n' "$ERR" | head -3
  aw_put 7 "$AW_R"; aw_commit
  expect_eq "AW-2 ($AW_R): …nor a commit at 7" "0" "$ST"
  [ "$ST" = 0 ] || printf '      the gate said: %s\n' "$ERR" | head -3
  aw_put 8 "$AW_R"; aw_commit
  expect_eq "AW-3 ($AW_R): a commit at 8 is refused" "2" "$ST"
  expect_contains "AW-3b ($AW_R): …saying the criterion awaits its person's confirmation" "AC-1.1 awaits its person's confirmation" "$ERR"
  expect_contains "AW-3c ($AW_R): …and naming the reply that gives it" "reply <n> confirm, <n> being the decision the card gives AC-1.1" "$ERR"
  aw_approve; aw_commit
  expect_eq "AW-4 ($AW_R): the person's approval given after the proof, the commit at 8 is admitted" "0" "$ST"
  [ "$ST" = 0 ] || printf '      the gate said: %s\n' "$ERR" | head -3
done
aw_put 7 double
AW_LOG="$(bash -c '. "$1/reader.sh" && reader_log "$2"' _ "$AW_LIB" "$AW_P" 2>/dev/null)"
expect_eq "AW-5-0: the bound session's asks are filed in its run's log, the one the reader reads" "$AW_LOG|yes" \
  "$(bash -c '. "$1/owed.sh"; OWED_ROOT="$2" OWED_SID="$3" owed_file' _ "$AW_LIB" "$R_AW" "$SID" 2>/dev/null)|$([ -f "$AW_LOG" ] && echo yes)"
aw_poke current 8 --check
expect_eq "AW-5: at 7, the advance to 8 is refused for the criterion awaiting its person: the check exits 0, saying it would refuse" "0|1" \
  "$AW_RC|$(printf '%s\n' "$AW_OUT" | /usr/bin/grep -c -- 'current 8 --check: would refuse')"
expect_contains "AW-5b: …naming it" "AC-1.1" "$AW_OUT"
aw_poke current 8
expect_eq "AW-5c: the advance itself refuses, the run's step unchanged" "1|n=7" "$AW_RC|$(aw_step)"
expect_eq "AW-5d: …and the judge opens the one row:AC-1.1 item the card settles" "row:AC-1.1" "$(aw_owed)"
aw_approve; aw_poke current 8 --check
expect_eq "AW-5e: the approval given after the proof, the advance to 8 would be taken" "0|1" \
  "$AW_RC|$(printf '%s\n' "$AW_OUT" | /usr/bin/grep -c -- 'current 8 --check: would advance')"
[ "$AW_RC" = 0 ] || printf '      the judge said: %s\n' "$AW_OUT" | head -3

section "§REFUSED-VERB — a dispatched agent's approve of a criterion is refused by the wall; the orchestrator's own is not"
# fails-when: a verb leaves the wall's list and a dispatched agent's call passes; or the control call is refused
#   by the same arm.
R_RV="$(mk_repo refusedverb)"
arm_roster "$R_RV"
RV_ARM="a subagent may not change a contract or the run's record"
RV_CMD="bash ${BIONIC_HOOKS_DIR}/session-poker.sh approve AC-x 'yes'"
run_hook "$(mk_payload "$R_RV" "$RV_CMD" "$ACTOR" "" Bash test-runner)"
expect_status "RV-1: a dispatched agent's approve AC-x is refused" 2 "$ST"
expect_contains "RV-1b: …with the wall's line" "$RV_ARM" "$ERR"
expect_contains "RV-1c: …naming the verb it refused" "session-poker.sh approve" "$ERR"
run_hook "$(mk_payload "$R_RV" "$RV_CMD")"
expect_status "RV-2: the orchestrator's own approve AC-x passes the wall" 0 "$ST"
expect_absent "RV-2b: …and that arm's line is absent on the same stream RV-1b read" "$RV_ARM" "$ERR"
# An agent quoting the person's earlier words must not move the judge.
RV_CF="bash ${BIONIC_HOOKS_DIR}/session-poker.sh check-from 'the new check judges from here'"
run_hook "$(mk_payload "$R_RV" "$RV_CF" "$ACTOR" "" Bash test-runner)"
expect_status "RV-4: a dispatched agent's check-from is refused" 2 "$ST"
expect_contains "RV-4b: …with the wall's line" "$RV_ARM" "$ERR"
expect_contains "RV-4c: …naming the verb it refused" "session-poker.sh check-from" "$ERR"
run_hook "$(mk_payload "$R_RV" "$RV_CF")"
expect_status "RV-5: the orchestrator's own check-from passes the wall" 0 "$ST"
expect_absent "RV-5b: …and that arm's line is absent on the same stream RV-4b read" "$RV_ARM" "$ERR"
RV_BY="bash ${BIONIC_HOOKS_DIR}/session-poker.sh bypass 'ran it by hand' --why 'the gate was down'"
run_hook "$(mk_payload "$R_RV" "$RV_BY" "$ACTOR" "" Bash test-runner)"
expect_status "RV-6: a dispatched agent's bypass is refused" 2 "$ST"
expect_contains "RV-6b: …with the wall's line" "$RV_ARM" "$ERR"
expect_contains "RV-6c: …naming the verb it refused" "session-poker.sh bypass" "$ERR"
run_hook "$(mk_payload "$R_RV" "$RV_BY")"
expect_status "RV-7: the orchestrator's own bypass passes the wall" 0 "$ST"
expect_absent "RV-7b: …and that arm's line is absent on the same stream RV-6b read" "$RV_ARM" "$ERR"
RV_EN="bash ${BIONIC_HOOKS_DIR}/session-poker.sh end 'stop the run'"
run_hook "$(mk_payload "$R_RV" "$RV_EN" "$ACTOR" "" Bash test-runner)"
expect_status "RV-8: a dispatched agent's end is refused" 2 "$ST"
expect_contains "RV-8b: …with the wall's line" "$RV_ARM" "$ERR"
expect_contains "RV-8c: …naming the verb it refused" "session-poker.sh end" "$ERR"
run_hook "$(mk_payload "$R_RV" "$RV_EN")"
expect_status "RV-9: the orchestrator's own end passes the wall" 0 "$ST"
expect_absent "RV-9b: …and that arm's line is absent on the same stream RV-8b read" "$RV_ARM" "$ERR"
run_hook "$(mk_payload "$R_RV" "bash ${BIONIC_HOOKS_DIR}/session-poker.sh instruct dispose I1 mechanism T5" "$ACTOR" "" Bash test-runner)"
expect_status "RV-10: a dispatched agent's instruct, a disposal that takes no typed words, is refused" 2 "$ST"
expect_contains "RV-10b: …naming the verb it refused" "session-poker.sh instruct" "$ERR"

section "§PART — reviews-part is the main thread's and the integrate row's own writer's; any other writer is refused with the row named"
# fails-when: the verb leaves the wall's list and a build row's writer runs it; the integrate row's writer is refused for
#   its own row; or the main thread is refused.
R_PT="$(mk_repo part)"
PT_ACTOR_I="at13integrate-1a2b3c4d5e6f7081"
PT_ACTOR_B="at13build-8f7e6d5c4b3a2910"
plan_fixture --current 5 "$R_PT/.bionic/docs/plans/active.md" wave \
  '| T3 | 4 | build | a build row | w-build | — | — | 10 | AC-1 | none | — | — | active |' \
  '| T9 | 8 | integrate | merge the wave | w-integrate | T3 | — | 10 | AC-1 | none | — | — | active |' > /dev/null
bw_bind "$R_PT"
{
  roster_header
  roster_row_fixture "session=$SID" status=confirmed name=w-integrate "agent_id=$PT_ACTOR_I" subagent_type=bionic:implementor row=T9
  roster_row_fixture "session=$SID" status=confirmed name=w-build "agent_id=$PT_ACTOR_B" subagent_type=bionic:implementor row=T3 tool_use_id=toolu_01FIXTURE2
} > "$R_PT/.bionic/tmp/roster-$SID.state"
PT_ARM="a subagent may not change a contract or the run's record"
PT_CMD() { printf 'bash %s/session-poker.sh reviews-part %s' "${BIONIC_HOOKS_DIR}" "$1"; }
run_hook "$(mk_payload "$R_PT" "$(PT_CMD T9)")"
expect_status "PART-1: the main thread's reviews-part passes the wall" 0 "$ST"
expect_absent "PART-1b: …and the contract arm's line is absent on the stream PART-3b reads" "$PT_ARM" "$ERR"
run_hook "$(mk_payload "$R_PT" "$(PT_CMD T9)" "$PT_ACTOR_I" "" Bash implementor)"
expect_status "PART-2: the integrate row's own writer runs reviews-part on its own row" 0 "$ST"
expect_absent "PART-2b: …and the contract arm is silent" "$PT_ARM" "$ERR"
run_hook "$(mk_payload "$R_PT" "$(PT_CMD T9)" "$PT_ACTOR_B" "" Bash implementor)"
expect_status "PART-3: a build row's writer is refused the integrate row's reviews-part" 2 "$ST"
expect_contains "PART-3b: …with the contract arm's line" "$PT_ARM" "$ERR"
expect_contains "PART-3c: …naming the verb" "session-poker.sh reviews-part" "$ERR"
expect_contains "PART-3d: …the row it asked for and the row it holds" '`reviews-part T9`: T9 is not your row (yours is T3)' "$ERR"
run_hook "$(mk_payload "$R_PT" "$(PT_CMD T3)" "$PT_ACTOR_B" "" Bash implementor)"
expect_status "PART-4: …and its own row too, because its row is not the integrate row" 2 "$ST"
expect_contains "PART-4b: …naming the row" '`reviews-part T3`: T3 is not the integrate row' "$ERR"
run_hook "$(mk_payload "$R_PT" "$(PT_CMD T3)" "$PT_ACTOR_I" "" Bash implementor)"
expect_status "PART-5: the integrate row's writer is refused another row" 2 "$ST"
expect_contains "PART-5b: …naming the row it asked for and its own" '`reviews-part T3`: T3 is not your row (yours is T9)' "$ERR"
run_hook "$(mk_payload "$R_PT" "$(PT_CMD T9); $(PT_CMD T3)" "$PT_ACTOR_I" "" Bash implementor)"
expect_status "PART-6: its own row chained with another in one call is refused" 2 "$ST"

section "§CARRY — a budgeted agent's plain call is left as typed in every mode"
# fails-when: the wrap is staged for a budgeted agent's call that runs no suite.
R_CA="$(mk_repo carry)"
CA_ACTOR="atcarry-0a1b2c3d4e5f6071"
{ roster_header
  roster_row_fixture "session=$SID" status=identified name=w-carry "agent_id=$CA_ACTOR" \
    subagent_type=bionic:implementor suites_allowed=x.test.sh suites_source=declared
} > "$R_CA/.bionic/tmp/roster-$SID.state"
ca_payload() {  # <permission mode> <command>
  mk_payload "$R_CA" "$2" "$CA_ACTOR" "" Bash bionic:implementor | jq -c --arg m "$1" '. + {permission_mode: $m}'
}
run_hook "$(ca_payload bypassPermissions 'tests/run.sh --only x.test.sh')"
expect_contains "CARRY-positive: the budgeted agent's on-budget suite is staged into the shim" "booked.sh" "$(updated_command_of)"
run_hook "$(ca_payload bypassPermissions 'ls -la')"
expect_status "CARRY-a: in bypass mode the budgeted agent's ls -la passes" 0 "$ST"
expect_eq "CARRY-a2: …left as typed: no rewrite staged" "no" "$(has_updated_input)"
run_hook "$(ca_payload default 'ls -la')"
expect_status "CARRY-c: in default mode the budgeted agent's ls -la passes" 0 "$ST"
expect_eq "CARRY-c2: …left as typed: no rewrite staged" "no" "$(has_updated_input)"

section "§INPUT — the payload is read to \$(cat)'s value"
# fails-when: a line end is kept (INPUT-1), none is judged (INPUT-3).
IN_READ="$(/usr/bin/grep -F -e "IFS= read -r -d '' BIONIC_INPUT" -e 'BIONIC_INPUT="${BIONIC_INPUT%' "$HOOK")"
expect_eq "INPUT-0 the read lines are found" 2 "$(printf '%s\n' "$IN_READ" | awk 'END { print NR }')"
for IN_C in '{"a":1}' $'{"a":1}\n' $'{"a":1}\n\n' ''; do
  expect_eq "INPUT-1 (${#IN_C} bytes) as \$(cat) reads" \
    "$(printf '%s' "$IN_C" | bash -c 'X=$(cat); printf "%s|" "$X"')" \
    "$(printf '%s' "$IN_C" | bash -c 'set -uo pipefail; '"$IN_READ"'; printf "%s|" "$BIONIC_INPUT"')"
done
run_hook "$(mk_payload "$R_QUIET" 'git push origin main')"$'\n'
expect_status "INPUT-2 a line end after the payload is judged" 2 "$ST"
run_hook ''
expect_eq "INPUT-3 …no payload passes silently" "0||" "$ST|$OUT|$ERR"

finish
