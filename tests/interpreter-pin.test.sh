#!/bin/bash
# tests/interpreter-pin.test.sh — the interpreter pin, the environment stamp, and the runner's stderr-strict arm.
# Every payload script pins `#!/bin/bash` (3.2 on a Mac) and a hook runs by path, but suites type `bash "$HOOK"`, which
# takes whatever bash is first on PATH. `tests/run.sh` launches every child with a one-entry directory first on PATH
# (`bash -> /bin/bash`) and leaves the rest of PATH as the caller's.
# §3 plants two measured 3.2-vs-5.x divergences, each asserting the 5.x answer: red through the pinned runner, green
# under the other interpreter: (a) a quoted `$( )` inside `case`, where 3.2 ends the substitution at the first `)`;
# (b) `VAR=x cmd <<< "$(f)"`, where 3.2 applies the temporary assignment while the here-string expands and 5.3 does not.
# The second interpreter is discovered: rows needing a bash whose version differs from /bin/bash's skip, by name, on a
# host with one bash. Hermetic: every runner drive is over a scratch tree holding the shipped tests/run.sh and this
# suite's own probe files, so nothing runs the real roster.
# Usage: bash tests/interpreter-pin.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
REPO="$BIONIC_SCRIPTS_DIR"

SKIPPED=0
skip() { SKIPPED=$((SKIPPED + 1)); echo "SKIP: $1"; [ -n "${2:-}" ] && echo "      $2"; return 0; }

TMPROOT="$(mktemp -d "${TMPDIR:-/tmp}/interpreter-pin-test.XXXXXX")"
trap 'chmod -R -N "$TMPROOT" 2>/dev/null; rm -rf "$TMPROOT"' EXIT

SYS_BASH="/bin/bash"
SYS_VER="$("$SYS_BASH" -c 'echo "$BASH_VERSION"' 2>/dev/null)"

# The other interpreter: any bash whose $BASH_VERSION differs from /bin/bash's, Homebrew's first.
find_alt_bash() {
  local c v
  for c in /opt/homebrew/bin/bash /usr/local/bin/bash $(type -ap bash 2>/dev/null); do
    [ -x "$c" ] || continue
    v="$("$c" -c 'echo "$BASH_VERSION"' 2>/dev/null)"
    [ -n "$v" ] || continue
    if [ "$v" != "$SYS_VER" ]; then printf '%s' "$c"; return 0; fi
  done
  return 1
}
ALT_BASH="$(find_alt_bash)" || ALT_BASH=""
ALT_VER=""
ALT_DIR="$TMPROOT/alt-bin"
mkdir -p "$ALT_DIR"
if [ -n "$ALT_BASH" ]; then
  ALT_VER="$("$ALT_BASH" -c 'echo "$BASH_VERSION"')"
  ln -sf "$ALT_BASH" "$ALT_DIR/bash"
fi

echo "=== interpreter-pin: /bin/bash is ${SYS_VER:-unknown}; other interpreter: ${ALT_BASH:-none} ${ALT_VER}"
echo ""

# ── the scratch tree: the shipped runner byte for byte; its roster is the tests/ directory, and no framework half is
# present, so the probes are raw interpreter probes.
mk_tree() {  # mk_tree <dir>
  local dir="$1"
  mkdir -p "$dir/tests/lib" "$dir/payload/scripts/lib"
  cp "$REPO/tests/run.sh" "$dir/tests/run.sh"
  cp "$REPO/tests/lib/resolve-roots.sh" "$dir/tests/lib/resolve-roots.sh"
  cp "$REPO"/payload/scripts/lib/*.sh "$dir/payload/scripts/lib/" 2>/dev/null
}

# drive <tree> <mode|""> — run the scratch runner with the ALTERNATE interpreter first on PATH, leaving DRV_OUT and
# DRV_RC. The pin marker is unset first: an inherited one would make the hand-run rows vacuous.
DRV_OUT=""; DRV_RC=0
drive() {
  local tree="$1" mode="${2:-}"
  DRV_OUT="$( cd "$tree" && \
    unset BIONIC_TEST_INTERPRETER_PINNED && \
    PATH="$ALT_DIR:$PATH" \
    BIONIC_PRESSURE_RING="$TMPROOT/ring" \
    BIONIC_NOW_EPOCH="1700000000" \
    BIONIC_TEST_JOBS_CEILING="2" \
    BIONIC_PROBE_OUT="$TMPROOT/probe.out" \
    bash tests/run.sh ${mode:+"$mode"} 2>&1 )"
  DRV_RC=$?
}

section "§1 the pin: every child of the runner is /bin/bash, and the rest of PATH is intact (AC-1)"
# The probe cannot report through stdout, so it writes what it reads to $BIONIC_PROBE_OUT.

PROBE_TREE="$TMPROOT/probe-tree"
mk_tree "$PROBE_TREE"
cat > "$PROBE_TREE/tests/probe.test.sh" <<'PROBE_EOF'
#!/bin/bash
{ echo "BASH_VERSION=$BASH_VERSION"
  echo "bash=$(command -v bash 2>/dev/null || echo MISSING)"
  echo "git=$(command -v git 2>/dev/null || echo MISSING)"
  echo "first_path_entry=${PATH%%:*}"
  echo "bash_target=$(readlink "$(command -v bash 2>/dev/null)" 2>/dev/null || echo NONE)"
} > "$BIONIC_PROBE_OUT"
exit 0
PROBE_EOF

HOST_GIT="$(command -v git 2>/dev/null || echo MISSING)"

for MODE in "--serial" ""; do
  MODE_NAME="parallel"; [ -n "$MODE" ] && MODE_NAME="serial"
  : > "$TMPROOT/probe.out"
  drive "$PROBE_TREE" "$MODE"
  P_OUT="$(cat "$TMPROOT/probe.out" 2>/dev/null)"
  P_VER="$(printf '%s\n' "$P_OUT" | sed -n 's/^BASH_VERSION=//p')"
  P_BASH="$(printf '%s\n' "$P_OUT" | sed -n 's/^bash=//p')"
  P_GIT="$(printf '%s\n' "$P_OUT" | sed -n 's/^git=//p')"
  P_FIRST="$(printf '%s\n' "$P_OUT" | sed -n 's/^first_path_entry=//p')"

  expect_eq "1.1 ($MODE_NAME) the probe suite ran at all (not vacuous)" "0" "$DRV_RC"
  expect_eq "1.2 ($MODE_NAME) the suite's interpreter is the system one" "$SYS_VER" "$P_VER"
  expect_eq "1.3 ($MODE_NAME) \`bash\` inside a suite resolves through the launch directory" \
    "$P_FIRST/bash" "$P_BASH"
  if [ -n "$ALT_BASH" ]; then
    expect_ne "1.3b ($MODE_NAME) …a directory the RUNNER put ahead of the caller's own PATH" \
      "$ALT_DIR" "$P_FIRST"
  else
    skip "1.3b ($MODE_NAME) the launch directory is the runner's, not the caller's" "this host has only one bash"
  fi
  expect_eq "1.4 ($MODE_NAME) …and that entry is /bin/bash" "$SYS_BASH" \
    "$(printf '%s\n' "$P_OUT" | sed -n 's/^bash_target=//p')"
  expect_eq "1.5 ($MODE_NAME) the rest of PATH is the caller's own: git resolves where it did" \
    "$HOST_GIT" "$P_GIT"
  # Non-vacuity: a foreign interpreter was offered, so 1.2 is the pin answering.
  if [ -n "$ALT_BASH" ]; then
    expect_ne "1.6 ($MODE_NAME) …and the interpreter the drive offered was NOT the system one" \
      "$SYS_VER" "$ALT_VER"
  else
    skip "1.6 ($MODE_NAME) the drive offered a foreign interpreter" "this host has only one bash"
  fi
done
echo ""

section "§2 hand-run parity: a suite invoked by hand re-execs once under /bin/bash (AC-2)"
# The guard is the running interpreter, not a marker: after `exec /bin/bash "$0"`, `$BASH` is `/bin/bash`, so the
# re-exec happens once.

# The children too: the probe records what a child `bash -c` and a child `bash <hook copy>` report, and the PATH they
# are handed. The hook copy is a real hook with one line after its shebang that prints the interpreter and exits.
HOOK_COPY="$TMPROOT/hook-copy.sh"
{ head -1 "$BIONIC_HOOKS_DIR/session-poker.sh"
  printf 'printf "%%s\\n" "$BASH_VERSION"; exit 0\n'
  tail -n +2 "$BIONIC_HOOKS_DIR/session-poker.sh"
} > "$HOOK_COPY"

mk_hand() {  # mk_hand <seam> <file> — a hand-run suite that sources <seam>
  { printf '#!/bin/bash\n'
    printf 'echo start >> "$HAND_COUNT"\n'
    printf '. "%s"\n' "$1"
    cat <<'HAND_EOF'
echo "BASH_VERSION=$BASH_VERSION" > "$HAND_OUT"
echo "argv=$*" >> "$HAND_OUT"
echo "roots=$BIONIC_HOOKS_DIR" >> "$HAND_OUT"
echo "child=$(bash -c 'echo "$BASH_VERSION"' 2>/dev/null)" >> "$HAND_OUT"
echo "hook=$(bash "$HAND_HOOK" 2>/dev/null)" >> "$HAND_OUT"
echo "first_target=$(readlink "${PATH%%:*}/bash" 2>/dev/null || echo NONE)" >> "$HAND_OUT"
echo "rest=${PATH#*:}" >> "$HAND_OUT"
echo "git=$(command -v git 2>/dev/null || echo MISSING)" >> "$HAND_OUT"
echo "jq=$(command -v jq 2>/dev/null || echo MISSING)" >> "$HAND_OUT"
HAND_EOF
  } > "$2"
  chmod +x "$2"
}
HAND="$TMPROOT/hand.test.sh"
mk_hand "$REPO/tests/lib/resolve-roots.sh" "$HAND"

HAND_GIVEN_PATH="$ALT_DIR:$PATH"

hand_run() {  # hand_run <interpreter> [marker] [suite] — leaves HAND_VER / HAND_STARTS / HAND_ARGV / HAND_CHILD …
  : > "$TMPROOT/hand.count"; : > "$TMPROOT/hand.out"
  ( if [ -n "${2:-}" ]; then
      BIONIC_TEST_INTERPRETER_PINNED="$2"; export BIONIC_TEST_INTERPRETER_PINNED
    else
      unset BIONIC_TEST_INTERPRETER_PINNED
    fi
    PATH="$HAND_GIVEN_PATH" \
    HAND_COUNT="$TMPROOT/hand.count" HAND_OUT="$TMPROOT/hand.out" HAND_HOOK="$HOOK_COPY" \
    "$1" "${3:-$HAND}" one two ) >/dev/null 2>&1
  HAND_VER="$(sed -n 's/^BASH_VERSION=//p' "$TMPROOT/hand.out")"
  HAND_ARGV="$(sed -n 's/^argv=//p' "$TMPROOT/hand.out")"
  HAND_ROOTS="$(sed -n 's/^roots=//p' "$TMPROOT/hand.out")"
  HAND_CHILD="$(sed -n 's/^child=//p' "$TMPROOT/hand.out")"
  HAND_HOOKVER="$(sed -n 's/^hook=//p' "$TMPROOT/hand.out")"
  HAND_FIRST_TARGET="$(sed -n 's/^first_target=//p' "$TMPROOT/hand.out")"
  HAND_REST="$(sed -n 's/^rest=//p' "$TMPROOT/hand.out")"
  HAND_GIT="$(sed -n 's/^git=//p' "$TMPROOT/hand.out")"
  HAND_JQ="$(sed -n 's/^jq=//p' "$TMPROOT/hand.out")"
  HAND_STARTS="$(wc -l < "$TMPROOT/hand.count" | tr -d ' ')"
}

expect_eq "2.0 the hook copy reports the interpreter it is run with (/bin/bash)" \
  "$SYS_VER" "$("$SYS_BASH" "$HOOK_COPY" 2>/dev/null)"
if [ -n "$ALT_BASH" ]; then
  expect_eq "2.0b …and the other one under the other interpreter" \
    "$ALT_VER" "$("$ALT_BASH" "$HOOK_COPY" 2>/dev/null)"
else
  skip "2.0b the hook copy under the other interpreter" "this host has only one bash"
fi

if [ -n "$ALT_BASH" ]; then
  hand_run "$ALT_BASH"
  expect_eq "2.1 a hand-run suite under the other interpreter reports the system version" \
    "$SYS_VER" "$HAND_VER"
  expect_eq "2.2 …by re-executing exactly once (the marker cannot loop)" "2" "$HAND_STARTS"
  expect_eq "2.3 …with its arguments intact across the re-exec" "one two" "$HAND_ARGV"
  expect_eq "2.4 …and the seam still answers the question it exists for" \
    "$REPO/hooks" "$HAND_ROOTS"

  # The marker is not the test: a hand-run inheriting BIONIC_TEST_INTERPRETER_PINNED must still be pinned.
  hand_run "$ALT_BASH" "1"
  expect_eq "2.4a an inherited pin marker does not defeat the pin" "$SYS_VER" "$HAND_VER"
  expect_eq "2.4b …and the re-exec still happens exactly once" "2" "$HAND_STARTS"
  expect_eq "2.4c …with its arguments still intact" "one two" "$HAND_ARGV"
  # Paired: the same marker with the SYSTEM bash must not provoke a second start.
  hand_run "$SYS_BASH" "1"
  expect_eq "2.4d …and a suite already under /bin/bash still does not re-exec" "1" "$HAND_STARTS"
else
  skip "2.1–2.4d hand-run parity under a foreign interpreter" "this host has only one bash"
fi

hand_run "$SYS_BASH"
expect_eq "2.5 a hand-run suite ALREADY under /bin/bash does not re-exec" "1" "$HAND_STARTS"
expect_eq "2.6 …and reports the system version" "$SYS_VER" "$HAND_VER"
echo ""

section "§2b hand-run parity reaches the children: the suite and all it starts get /bin/bash (T81)"
# A suite typed at a prompt gets the same world from the same function; both shapes are driven, under the other
# interpreter (the seam re-executes) and already under /bin/bash (no re-exec).
HAND_EXP_GIT="$(PATH="$HAND_GIVEN_PATH" command -v git 2>/dev/null || echo MISSING)"
HAND_EXP_JQ="$(PATH="$HAND_GIVEN_PATH" command -v jq 2>/dev/null || echo MISSING)"
for HAND_IN in "$ALT_BASH" "$SYS_BASH"; do
  [ -n "$HAND_IN" ] || continue
  HAND_SHAPE="started under /bin/bash"; [ "$HAND_IN" = "$SYS_BASH" ] || HAND_SHAPE="re-executed"
  hand_run "$HAND_IN"
  expect_eq "2.7 ($HAND_SHAPE) the suite itself reports the system version" "$SYS_VER" "$HAND_VER"
  if [ -n "$ALT_BASH" ]; then
    expect_eq "2.8 ($HAND_SHAPE) a child \`bash -c\` reports the system version" "$SYS_VER" "$HAND_CHILD"
    expect_eq "2.9 ($HAND_SHAPE) a child \`bash <a hook copy>\` reports the system version" \
      "$SYS_VER" "$HAND_HOOKVER"
  else
    skip "2.8–2.9 ($HAND_SHAPE) a child under a foreign interpreter first on PATH" "this host has only one bash"
  fi
  expect_eq "2.10 ($HAND_SHAPE) the first PATH entry the children get is the pin: bash -> /bin/bash" \
    "$SYS_BASH" "$HAND_FIRST_TARGET"
  expect_eq "2.11 ($HAND_SHAPE) …and the rest of PATH is the PATH the suite was given, unchanged" \
    "$HAND_GIVEN_PATH" "$HAND_REST"
  expect_eq "2.12 ($HAND_SHAPE) git resolves where it did" "$HAND_EXP_GIT" "$HAND_GIT"
  expect_eq "2.13 ($HAND_SHAPE) jq resolves where it did" "$HAND_EXP_JQ" "$HAND_JQ"
done
expect_ne "2.14 git was found at all on the PATH the hand-run was given" "MISSING" "$HAND_EXP_GIT"
echo ""

section "§4 the environment stamp: the run says which environment it ran in (AC-3)"
# One line, twice: in the header and beside `Gating:`.

drive "$PROBE_TREE" "--serial"
STAMPS="$(printf '%s\n' "$DRV_OUT" | grep -c '^env: ')"
expect_eq "4.1 the stamp is printed exactly twice" "2" "$STAMPS"
expect_regex "4.2 …with all four fields, in order" \
  '^env: os=[a-z]+ bash=[^ ]+ locale=[^ ]+ path=/' "$DRV_OUT"
STAMP_LINE="$(printf '%s\n' "$DRV_OUT" | grep '^env: ' | head -1)"
STAMP_TAIL="$(printf '%s\n' "$DRV_OUT" | grep '^env: ' | tail -1)"
expect_eq "4.3 the header stamp and the Gating stamp are the same line" "yes" \
  "$( [ -n "$STAMP_LINE" ] && [ "$STAMP_LINE" = "$STAMP_TAIL" ] && echo yes || echo no )"
expect_contains "4.4 the version it names is the interpreter the suites actually got" \
  "bash=$SYS_VER" "$STAMP_LINE"
expect_eq "4.5 the os field is this machine's" \
  "$(uname -s | tr '[:upper:]' '[:lower:]')" \
  "$(printf '%s\n' "$STAMP_LINE" | sed -n 's/^env: os=\([^ ]*\).*/\1/p')"
expect_eq "4.6 the locale field is the one the run inherited" \
  "${LC_ALL:-${LANG:-unset}}" \
  "$(printf '%s\n' "$STAMP_LINE" | sed -n 's/.* locale=\([^ ]*\).*/\1/p')"
STAMP_PATH="$(printf '%s\n' "$STAMP_LINE" | sed -n 's/.* path=\(.*\)$/\1/p')"
expect_eq "4.7 the path field is the launch directory the suites were given" \
  "$(sed -n 's/^first_path_entry=//p' "$TMPROOT/probe.out")" "$STAMP_PATH"
expect_contains "4.8 the Gating line is unchanged in shape" "Gating: 1 passed, 0 failed" "$DRV_OUT"
echo ""

section "§5 stderr-strict: a green suite that lost a command is red (the runner half of AC-14)"
# `set -uo pipefail` with no `-e` lets a vanished helper print `command not found` while the suite passes, so the
# runner refuses a green suite whose output holds the interpreter's own diagnostic shape. A suite that merely quotes
# the words stays green.

STRICT_TREE="$TMPROOT/strict-tree"
mk_tree "$STRICT_TREE"
cat > "$STRICT_TREE/tests/noisy.test.sh" <<'NOISY_EOF'
#!/bin/bash
set -uo pipefail
echo "PASS: 1: a helper that still exists"
bionic_helper_that_vanished "argument"
echo "PASS: 2: and the suite finished, none the wiser"
exit 0
NOISY_EOF
cat > "$STRICT_TREE/tests/quoting.test.sh" <<'QUOTING_EOF'
#!/bin/bash
set -uo pipefail
echo "PASS: fix-command run produces no 'command not found'"
echo "PASS: and no 'command not found' anywhere else either"
exit 0
QUOTING_EOF

drive "$STRICT_TREE" "--serial"
expect_eq "5.1 the run fails when a green suite lost a command" "1" "$DRV_RC"
expect_contains "5.2 …and the tally counts it failed" "Gating: 1 passed, 1 failed" "$DRV_OUT"
expect_contains "5.3 …naming the suite and why" "- noisy.test.sh" "$DRV_OUT"
expect_contains "5.4 …in words that send the reader to the missing command" "command not found" "$DRV_OUT"
expect_regex "5.5 a suite that only QUOTES the phrase stays green" \
  '^  quoting\.test\.sh +✓ PASS' "$DRV_OUT"
echo ""

finish
