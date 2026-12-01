#!/bin/bash
# tests/runner-roster.test.sh — the gating roster IS the tests/ directory: the sorted `tests/*.test.sh` listing read at run time, so no hand-kept list can forget a suite. This file is the one place that is proved.
# Four claims, each driven against a scratch tree carrying the shipped tests/run.sh byte for byte: (a) a suite dropped into tests/ runs on the very next invocation, paired against the run before the drop; (b) a file in the glob that is not a suite makes the runner refuse, naming it, before any suite runs; (c) an empty tests/ refuses rather than reporting green over nothing; (d) the roster equals the glob as a set, not a count.
# A scratch tree and not this repo: driving the real runner would launch the whole roster, this suite included. The real tests/ is read and never written.
# Every drive pins `BIONIC_PRESSURE_RING` under the mktemp root, `BIONIC_NOW_EPOCH`, and `BIONIC_PROBE_FREE_PCT` / `_SWAP_PCT` / `_LOAD_1M` to the calm reading §8.9's ring is seeded with (44/0/0.1): a non-dry run samples the live pressure into that ring and could move a later `pressure_level` read off the fixture's band.
# Usage: bash tests/runner-roster.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO="$BIONIC_SCRIPTS_DIR"
RUNNER="$REPO/tests/run.sh"

TMPROOT="$(mktemp -d "${TMPDIR:-/tmp}/runner-roster-test.XXXXXX")"
trap 'rm -rf "$TMPROOT"' EXIT

RR_NOW=1700000000

# The gate's store is this suite's own: each drive names a store under the mktemp root, a short poll, and a pinned low memory reading and idle processor, so an admission never waits on this machine. An inherited BIONIC_GATE_ADMIT is cleared (§11 drives nesting).
RR_GATE_ENV=(-u BIONIC_GATE_ADMIT -u BIONIC_GATE_AGENT
  "BIONIC_GATE_DIR=$TMPROOT/gate" BIONIC_GATE_POLL=0.1 BIONIC_PROBE_USED_PCT=10
  BIONIC_PROBE_BUSY_CORES=0 BIONIC_PROBE_CORES=8 BIONIC_PROBE_TOTAL_MB=8192)
# The store knows a cost: with no cost line a request is admitted only when nothing else is, and under the pinned clock every run is zero seconds, which teaches the gate nothing; one small line is planted.
mkdir -p "$TMPROOT/gate/cost"
printf '1:0.1:1:%s\n' "$RR_NOW" > "$TMPROOT/gate/cost/rr-seed"

# rr_tree <dir> — a scratch tree the shipped runner resolves against: the runner byte for byte, the seam, the real framework (so the shape wall has one to ask about) and the payload libraries it sources for its width.
rr_tree() {
  local dir="$1"
  mkdir -p "$dir/tests/lib" "$dir/payload/scripts/lib"
  cp "$RUNNER" "$dir/tests/run.sh"
  cp "$REPO/tests/lib/resolve-roots.sh" "$dir/tests/lib/resolve-roots.sh"
  cp "$REPO/tests/lib/assert.sh" "$dir/tests/lib/assert.sh"
  cp "$REPO"/payload/scripts/lib/*.sh "$dir/payload/scripts/lib/" 2>/dev/null
}

rr_stub() {
  local dir="$1" name="$2"
  { printf '#!/bin/bash\n'
    printf 'set -uo pipefail\n'
    printf '. "$(dirname "$0")/lib/assert.sh"\n'
    printf ': > "$RR_MARKS/%s.ran"\n' "$name"
    printf 'section "%s"\n' "$name"
    printf 'expect_eq "%s ran" "x" "x"\n' "$name"
    printf 'finish\n'
  } > "$dir/tests/$name.test.sh"
}

RR_OUT=""; RR_RC=0
rr_drive() {
  local dir="$1" mode="${2:-}"
  RR_OUT="$( cd "$dir" && \
    RR_MARKS="$RR_MARKS" \
    BIONIC_PRESSURE_RING="$TMPROOT/ring" \
    BIONIC_NOW_EPOCH="$RR_NOW" \
    BIONIC_TEST_JOBS_CEILING="2" \
    BIONIC_PROBE_FREE_PCT="44" \
    BIONIC_PROBE_SWAP_PCT="0" \
    BIONIC_PROBE_LOAD_1M="0.1" \
    env "${RR_GATE_ENV[@]}" bash tests/run.sh ${mode:+"$mode"} 2>&1 )"
  RR_RC=$?
}

rr_labels() {
  printf '%s\n' "$1" | sed -n 's/^  \([A-Za-z0-9_.-]*\.test\.sh\) .*/\1/p' | sort -u
}

rr_glob() {
  ls "$1"/tests/*.test.sh 2>/dev/null | sed 's|.*/||' | sort
}

RR_MARKS="$TMPROOT/marks"
mkdir -p "$RR_MARKS"

section "§2 a suite dropped into tests/ gates on the next invocation (a)"
# The pair is the point: the same tree driven twice with one new file between; under the hand list the second run looked like the first.

T1="$TMPROOT/t1"
rr_tree "$T1"
for RR_N in alpha bravo charlie; do rr_stub "$T1" "$RR_N"; done
rr_drive "$T1"

expect_absent "2.1 before the drop, the new suite is not in the roster" \
  "delta.test.sh" "$RR_OUT"

rm -f "$RR_MARKS"/*.ran
rr_stub "$T1" "delta"
rr_drive "$T1"

expect_contains "2.2 after the drop, the runner names it — no edit anywhere" \
  "delta.test.sh" "$RR_OUT"
expect_eq "2.3 …and it actually ran (its own marker)" "yes" \
  "$([ -f "$RR_MARKS/delta.ran" ] && echo yes || echo no)"
expect_contains "2.4 …and it is counted in the tally" "Gating: 4 passed, 0 failed" "$RR_OUT"
expect_eq "2.5 …and the roster is still exactly the glob" \
  "$(rr_glob "$T1")" "$(rr_labels "$RR_OUT")"

rm -f "$RR_MARKS"/*.ran
rr_drive "$T1" "--serial"
expect_eq "2.6 --serial reads the same derived roster" \
  "$(rr_glob "$T1")" "$(rr_labels "$RR_OUT")"
expect_contains "2.7 …and reaches the same tally" "Gating: 4 passed, 0 failed" "$RR_OUT"
expect_eq "2.8 …and the same exit status" "0" "$RR_RC"

section "§3 a file in the glob that is not a suite is REFUSED, by name (b)"
# Every suite has first line `#!/bin/bash` and a line sourcing the framework; a file with neither is not a suite. Each half is driven against a tree that is green without the plant.

T3="$TMPROOT/t3"
rr_tree "$T3"
rr_stub "$T3" "keeper"
rm -f "$RR_MARKS"/*.ran
rr_drive "$T3"
expect_eq "3.1 the unplanted tree is green (the control)" "0" "$RR_RC"
expect_eq "3.2 …and its one suite ran" "yes" \
  "$([ -f "$RR_MARKS/keeper.ran" ] && echo yes || echo no)"

{ printf '#!/bin/bash\n'
  printf 'echo "a helper someone dropped in tests/, not a suite"\n'
  printf ': > "$RR_MARKS/stray.ran"\n'
} > "$T3/tests/stray.test.sh"
rm -f "$RR_MARKS"/*.ran
rr_drive "$T3"
expect_eq "3.3 a file that adopts no framework makes the run refuse" "2" "$RR_RC"
expect_contains "3.4 …naming the file" "tests/stray.test.sh" "$RR_OUT"
expect_contains "3.5 …and saying what the shape is" "does not source the framework" "$RR_OUT"
expect_eq "3.6 …before any suite runs: nothing ran at all" "0" \
  "$(ls "$RR_MARKS" 2>/dev/null | grep -c '\.ran$')"
expect_absent "3.7 …and the suite that IS a suite is not named as the offender" \
  "tests/keeper.test.sh does not" "$RR_OUT"
rm -f "$T3/tests/stray.test.sh"

{ printf '#!/usr/bin/env bash\n'
  printf 'set -uo pipefail\n'
  printf '. "$(dirname "$0")/lib/assert.sh"\n'
  printf 'section "wrong shebang"\n'
  printf 'expect_eq "x" "x" "x"\n'
  printf 'finish\n'
} > "$T3/tests/wrongbang.test.sh"
rm -f "$RR_MARKS"/*.ran
rr_drive "$T3"
expect_eq "3.8 a file whose first line is not #!/bin/bash makes the run refuse" "2" "$RR_RC"
expect_contains "3.9 …naming the file" "tests/wrongbang.test.sh" "$RR_OUT"
expect_contains "3.10 …and saying which half of the shape it failed" \
  "first line is not #!/bin/bash" "$RR_OUT"
expect_eq "3.11 …before any suite runs: nothing ran at all" "0" \
  "$(ls "$RR_MARKS" 2>/dev/null | grep -c '\.ran$')"
rm -f "$T3/tests/wrongbang.test.sh"

rm -f "$RR_MARKS"/*.ran
rr_drive "$T3"
expect_eq "3.12 with both plants removed the same tree is green again" "0" "$RR_RC"
expect_eq "3.13 …and its suite ran" "yes" \
  "$([ -f "$RR_MARKS/keeper.ran" ] && echo yes || echo no)"

# A tree with no framework has nothing to ask about (the state the runner-mechanics suites drive their trees in); the shebang half still binds there.
T3B="$TMPROOT/t3b"
rr_tree "$T3B"
rm -f "$T3B/tests/lib/assert.sh"
{ printf '#!/bin/bash\n'
  printf ': > "$RR_MARKS/probe.ran"\n'
  printf 'exit 0\n'
} > "$T3B/tests/probe.test.sh"
rm -f "$RR_MARKS"/*.ran
rr_drive "$T3B"
expect_eq "3.14 a framework-less tree runs its raw probe rather than refusing it" "0" "$RR_RC"
expect_eq "3.15 …and the probe really ran" "yes" \
  "$([ -f "$RR_MARKS/probe.ran" ] && echo yes || echo no)"
{ printf '#!/usr/bin/env bash\n'
  printf 'exit 0\n'
} > "$T3B/tests/probe2.test.sh"
rm -f "$RR_MARKS"/*.ran
rr_drive "$T3B"
expect_eq "3.16 …but a wrong shebang is still refused with no framework present" "2" "$RR_RC"
expect_contains "3.17 …naming that file" "tests/probe2.test.sh" "$RR_OUT"

section "§4 an empty tests/ refuses rather than reporting green over nothing (c)"

T4="$TMPROOT/t4"
rr_tree "$T4"
rr_drive "$T4"
expect_eq "4.1 a tree with no suites at all exits non-zero" "2" "$RR_RC"
expect_contains "4.2 …saying so in words" "no suites under tests/" "$RR_OUT"
expect_absent "4.3 …and does not report a green run" "All gating suites green" "$RR_OUT"

rr_drive "$T4" "--serial"
expect_eq "4.4 --serial refuses the same way" "2" "$RR_RC"
expect_contains "4.5 …in the same words" "no suites under tests/" "$RR_OUT"

rr_drive "$T4" "--dry-run"
expect_eq "4.6 --dry-run refuses the same way" "2" "$RR_RC"
expect_contains "4.7 …in the same words" "no suites under tests/" "$RR_OUT"
rm -f "$RR_MARKS"/*.ran
rr_drive "$T1" "--dry-run"
expect_eq "4.8 …while --dry-run over a populated tree still exits 0" "0" "$RR_RC"
expect_contains "4.9 …printing the width" "JOBS=" "$RR_OUT"
expect_eq "4.10 …and running nothing" "0" \
  "$(ls "$RR_MARKS" 2>/dev/null | grep -c '\.ran$')"

section "§5 the shipped tree: the roster the real runner reads is the real glob"

expect_eq "5.2 …and every file in tests/ satisfies the shape it demands" "0" \
  "$(RR_BAD=0
     for RR_F in "$REPO"/tests/*.test.sh; do
       [ "$(head -1 "$RR_F")" = '#!/bin/bash' ] || RR_BAD=$((RR_BAD + 1))
       grep -qE '^[[:space:]]*(\.|source)[[:space:]].*assert\.sh' "$RR_F" || RR_BAD=$((RR_BAD + 1))
     done
     echo "$RR_BAD")"
expect_eq "5.3 …over a directory with suites in it (not vacuous)" "yes" \
  "$([ "$(ls "$REPO"/tests/*.test.sh | grep -c .)" -ge 40 ] && echo yes || echo no)"
expect_eq "5.4 …every glob match in the shipped tree is a regular file, not a link" "0" \
  "$(RR_BAD=0
     for RR_F in "$REPO"/tests/*.test.sh; do
       { [ -f "$RR_F" ] && [ ! -L "$RR_F" ]; } || RR_BAD=$((RR_BAD + 1))
     done
     echo "$RR_BAD")"
# A `)` closing a case pattern inside `$( )` is mis-parsed by bash 3.2 as the end of the substitution, so the pattern opens with `(`.
expect_eq "5.5 …and every name is inside [A-Za-z0-9._-]" "0" \
  "$(RR_BAD=0
     for RR_F in "$REPO"/tests/*.test.sh; do
       case "${RR_F##*/}" in (*[!A-Za-z0-9._-]*) RR_BAD=$((RR_BAD + 1)) ;; esac
     done
     echo "$RR_BAD")"
# The reader exam lives under tests/exam/ and is run by name; the roster glob must not reach it.
expect_eq "5.6 …the reader exam is outside the roster glob" "0" \
  "$(ls "$REPO"/tests/*.test.sh | grep -c 'reader-exam')"
expect_eq "5.7 …and the exam is shipped, to be run by name" "yes" \
  "$([ -f "$REPO/tests/exam/reader-exam.sh" ] && echo yes || echo no)"

section "§6 a glob match that is not a plain, plainly-named file is REFUSED"
# The glob matches more than files. A symlink is followed by `read` and `grep`, so its target's shebang passes the wall while the body that runs lives outside the tree; a directory raises `read error: Is a directory`; a name with a space or a quote breaks the queue (xargs re-splits on whitespace and honours quotes), so the default mode would report every suite KILLED while --serial reported them green. The name is asked first.

T6="$TMPROOT/t6"
rr_tree "$T6"
rr_stub "$T6" "keeper"
rm -f "$RR_MARKS"/*.ran
rr_drive "$T6"
expect_eq "6.1 the unplanted tree is green (the control)" "0" "$RR_RC"
expect_eq "6.2 …and its one suite ran" "yes" \
  "$([ -f "$RR_MARKS/keeper.ran" ] && echo yes || echo no)"

{ printf '#!/bin/bash\n'
  printf 'set -uo pipefail\n'
  printf '. "$(dirname "$0")/lib/assert.sh"\n'
  printf ': > "$RR_MARKS/outside.ran"\n'
  printf 'section "outside"\n'
  printf 'expect_eq "outside ran" "x" "x"\n'
  printf 'finish\n'
} > "$TMPROOT/outside-the-tree.sh"
ln -sf "$TMPROOT/outside-the-tree.sh" "$T6/tests/linked.test.sh"
rm -f "$RR_MARKS"/*.ran
rr_drive "$T6"
expect_eq "6.3 a symlink matching the glob makes the run refuse" "2" "$RR_RC"
expect_contains "6.4 …naming the file" "tests/linked.test.sh" "$RR_OUT"
expect_contains "6.5 …and saying it is not a regular file" "not a regular file" "$RR_OUT"
expect_eq "6.6 …with the body it points at never executed" "no" \
  "$([ -f "$RR_MARKS/outside.ran" ] && echo yes || echo no)"
expect_eq "6.7 …and nothing else run either" "0" \
  "$(ls "$RR_MARKS" 2>/dev/null | grep -c '\.ran$')"
expect_absent "6.8 …and no green verdict is printed" "All gating suites green" "$RR_OUT"
rm -f "$T6/tests/linked.test.sh"

mkdir -p "$T6/tests/adir.test.sh"
rm -f "$RR_MARKS"/*.ran
rr_drive "$T6"
expect_eq "6.9 a directory matching the glob makes the run refuse" "2" "$RR_RC"
expect_contains "6.10 …naming it" "tests/adir.test.sh" "$RR_OUT"
expect_absent "6.11 …without a read error in front of the refusal" "read error" "$RR_OUT"
expect_absent "6.12 …and without the interpreter's own words for it" "Is a directory" "$RR_OUT"
rmdir "$T6/tests/adir.test.sh"

{ printf '#!/bin/bash\n'
  printf 'set -uo pipefail\n'
  printf '. "$(dirname "$0")/lib/assert.sh"\n'
  printf ': > "$RR_MARKS/spaced.ran"\n'
  printf 'section "spaced"\n'
  printf 'expect_eq "spaced ran" "x" "x"\n'
  printf 'finish\n'
} > "$T6/tests/bad name.test.sh"
rm -f "$RR_MARKS"/*.ran
rr_drive "$T6"
expect_eq "6.13 a name with a space in it makes the run refuse" "2" "$RR_RC"
expect_contains "6.14 …naming it" "bad name.test.sh" "$RR_OUT"
expect_contains "6.15 …and saying the name is what is wrong" "the file name" "$RR_OUT"
expect_eq "6.16 …before anything ran" "0" \
  "$(ls "$RR_MARKS" 2>/dev/null | grep -c '\.ran$')"
rr_drive "$T6" "--serial"
expect_eq "6.17 …and --serial refuses it the same way" "2" "$RR_RC"
expect_contains "6.18 …in the same words" "the file name" "$RR_OUT"
rm -f "$T6/tests/bad name.test.sh"

printf '#!/bin/bash\n. "$(dirname "$0")/lib/assert.sh"\nfinish\n' > "$T6/tests/'quoted.test.sh"
rm -f "$RR_MARKS"/*.ran
rr_drive "$T6"
expect_eq "6.19 a name carrying a quote makes the run refuse" "2" "$RR_RC"
expect_contains "6.20 …naming it" "quoted.test.sh" "$RR_OUT"
expect_absent "6.21 …and the launcher never sees it (no unterminated quote)" \
  "unterminated quote" "$RR_OUT"
rm -f "$T6/tests/'quoted.test.sh"

rm -f "$RR_MARKS"/*.ran
rr_drive "$T6"
expect_eq "6.22 with every plant removed the same tree is green again" "0" "$RR_RC"
expect_eq "6.23 …and its suite ran" "yes" \
  "$([ -f "$RR_MARKS/keeper.ran" ] && echo yes || echo no)"

section "§7 the runner refuses when its own width oracle is absent (walk F-9)"
# The width comes from `pressure_level` in payload/scripts/lib/resources.sh. A tree without it prints two lines on the runner's own stderr, falls back to JOBS=8 and finishes `All gating suites green ✓`; nothing reads those lines, so a run whose width oracle never answered would call itself green.

T7="$TMPROOT/t7"
rr_tree "$T7"
rr_stub "$T7" "keeper"
rm -f "$RR_MARKS"/*.ran
rr_drive "$T7"
expect_eq "7.1 the intact tree is green (the control)" "0" "$RR_RC"
expect_contains "7.2 …and it says so" "All gating suites green" "$RR_OUT"

rm -f "$T7/payload/scripts/lib/resources.sh"
rm -f "$RR_MARKS"/*.ran
rr_drive "$T7"
expect_eq "7.3 with the width library gone the run refuses" "2" "$RR_RC"
expect_contains "7.4 …naming the library it could not load" "resources.sh" "$RR_OUT"
expect_contains "7.5 …and the function that answers the width" "pressure_level" "$RR_OUT"
expect_absent "7.6 …and never reports a green run" "All gating suites green" "$RR_OUT"
expect_eq "7.7 …with nothing run at all" "0" \
  "$(ls "$RR_MARKS" 2>/dev/null | grep -c '\.ran$')"
rr_drive "$T7" "--dry-run"
expect_eq "7.8 --dry-run refuses too" "2" "$RR_RC"
expect_absent "7.9 …and prints no width" "JOBS=" "$RR_OUT"


section "§9 the progress knob: one line per suite as it lands (T7, REQ-9)"
# A default run prints no verdict until the queue has drained, so a floor run is a silent hour. `BIONIC_TEST_PROGRESS` is the opt-in answer, and a gating run's output must not change because someone watched it.
# Claims: (a) knob set: one TAB line per suite, `<UTC>TAB<label>TAB<rc>`, as it lands; (b) a suite whose worker is killed contributes no line; (c) knob unset: not one byte of the report moves and no file is created; (d) a nested `bash tests/run.sh` does not append to the outer file. The file also records completion order, which makes the report's roster-order contract falsifiable.

RR9_RING="$TMPROOT/t9-ring"

# rr9_drive: a freshly seeded pressure ring per drive, so two drives print the same `samples=` reading and compare byte for byte; an empty second argument means the knob is not in the environment.
RR9_OUT=""; RR9_RC=0
rr9_drive() {
  local dir="$1" prog="${2:-}"
  printf '%s|44|0|0.1|2\n' "$RR_NOW" > "$RR9_RING"
  if [ -n "$prog" ]; then
    RR9_OUT="$( cd "$dir" && \
      RR_MARKS="$RR_MARKS" \
      BIONIC_PRESSURE_RING="$RR9_RING" \
      BIONIC_NOW_EPOCH="$RR_NOW" \
      BIONIC_TEST_JOBS_CEILING="2" \
      BIONIC_PROBE_FREE_PCT="44" \
      BIONIC_PROBE_SWAP_PCT="0" \
      BIONIC_PROBE_LOAD_1M="0.1" \
      BIONIC_TEST_PROGRESS="$prog" \
      env "${RR_GATE_ENV[@]}" bash tests/run.sh 2>&1 )"
  else
    RR9_OUT="$( cd "$dir" && \
      RR_MARKS="$RR_MARKS" \
      BIONIC_PRESSURE_RING="$RR9_RING" \
      BIONIC_NOW_EPOCH="$RR_NOW" \
      BIONIC_TEST_JOBS_CEILING="2" \
      BIONIC_PROBE_FREE_PCT="44" \
      BIONIC_PROBE_SWAP_PCT="0" \
      BIONIC_PROBE_LOAD_1M="0.1" \
      env "${RR_GATE_ENV[@]}" bash tests/run.sh 2>&1 )"
  fi
  RR9_RC=$?
}

# rr9_norm masks the report's per-run nonces: the interpreter pin's `mktemp -d` path and the seconds of the `Wall:` line.
rr9_norm() { printf '%s\n' "$1" | sed -e 's|path=[^ ]*|path=PIN|g' -e 's/^Wall: .*/Wall: (masked)/'; }

rr9_shaped() {
  LC_ALL=C awk -F'\t' '
    NF == 3 &&
    $1 ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z$/ &&
    $2 ~ /\.test\.sh$/ &&
    $3 ~ /^[0-9]+$/ { n++ }
    END { print n+0 }' "$1" 2>/dev/null
}

# rr9_ends — the SUITE-END lines only: a suite's own `section()` also appends `<UTC>TAB<label>TAB§<section>` to the same file (§PROGRESS).
rr9_ends() { LC_ALL=C awk -F'\t' '$3 ~ /^[0-9]+$/' "$1" 2>/dev/null; }

rr9_prog_labels() { rr9_ends "$1" | LC_ALL=C awk -F'\t' '{ print $2 }' | sort -u; }

rr_labels_ordered() {
  printf '%s\n' "$1" | sed -n 's/^  \([A-Za-z0-9_.-]*\.test\.sh\) .*/\1/p'
}

T9="$TMPROOT/t9"
rr_tree "$T9"
for RR_N in alpha bravo charlie; do rr_stub "$T9" "$RR_N"; done
P9="$TMPROOT/t9.progress.tsv"
rm -f "$P9"
rr9_drive "$T9" "$P9"

expect_eq "9.1 the run is green over the three suites" "0" "$RR9_RC"
expect_eq "9.2 the knob created the progress file" "yes" \
  "$([ -f "$P9" ] && echo yes || echo no)"
expect_eq "9.4 …and every one of those lines carries the pinned shape" "3" \
  "$(rr9_shaped "$P9")"
expect_eq "9.5 …naming exactly the suites in the glob, as a set" \
  "$(rr_glob "$T9")" "$(rr9_prog_labels "$P9")"
expect_eq "9.6 …each with the rc its suite actually exited with (all green)" "3" \
  "$(LC_ALL=C awk -F'\t' '$3 == "0" { n++ } END { print n+0 }' "$P9")"
printf 'not a progress line\n' > "$TMPROOT/t9-bogus.tsv"
expect_eq "9.7 …and that shape check is not vacuous (a malformed file counts zero)" "0" \
  "$(rr9_shaped "$TMPROOT/t9-bogus.tsv")"

P9U="$TMPROOT/t9-unset.progress.tsv"
rm -f "$P9U"
RR9_WITH="$RR9_OUT"
rr9_drive "$T9" ""
expect_eq "9.8 the unset run is green too" "0" "$RR9_RC"
expect_eq "9.9 …and wrote no progress file anywhere" "no" \
  "$([ -f "$P9U" ] && echo yes || echo no)"
expect_eq "9.10 …and its report is the watched run's, byte for byte" \
  "$(rr9_norm "$RR9_WITH")" "$(rr9_norm "$RR9_OUT")"
expect_contains "9.11 …and that report is a real one (the tally is in it)" \
  "Gating: 3 passed, 0 failed" "$RR9_OUT"
expect_absent "9.12 …and no run of either kind prints a progress path" \
  "$P9" "$RR9_WITH"

# A verdict that never reached disk means the worker dying, not the suite exiting non-zero: the planted suite kills its own parent (the `--one` worker) with SIGKILL, so no `.rc` is written and the runner reports it KILLED. xargs abandons its queue when a child dies by signal, so the suite first waits for both siblings' end lines.
T9K="$TMPROOT/t9k"
rr_tree "$T9K"
for RR_N in k-one k-two; do rr_stub "$T9K" "$RR_N"; done
cat > "$T9K/tests/zzz-killed.test.sh" <<'RR9_KILLED'
#!/bin/bash
set -uo pipefail
. "$(dirname "$0")/lib/assert.sh"
i=0
while [ "$i" -lt 200 ] && [ "$(awk -F'\t' '$3 ~ /^[0-9]+$/ { n++ } END { print n + 0 }' "${_BIONIC_TEST_PROGRESS_FILE:-/dev/null}" 2>/dev/null)" -lt 2 ]; do
  i=$((i + 1)); sleep 0.1
done
kill -9 "$PPID"
sleep 0.5
section "zzz-killed"
expect_eq "unreachable: the worker died before this suite could finish" "x" "x"
finish
RR9_KILLED
P9K="$TMPROOT/t9k.progress.tsv"
rm -f "$P9K"
rr9_drive "$T9K" "$P9K"

expect_contains "9.13 the runner reports the suite whose worker died as KILLED" \
  "✗ KILLED (no exit status recorded)" "$RR9_OUT"
expect_eq "9.14 …and the run is red, as it must be" "1" "$RR9_RC"
expect_eq "9.15 the progress file names the two suites that DID land" \
  "$(printf 'k-one.test.sh\nk-two.test.sh\n')" "$(rr9_prog_labels "$P9K")"
expect_absent "9.16 …and never names the one that never finished in an end line" \
  "zzz-killed.test.sh" "$(rr9_ends "$P9K")"
expect_contains "9.18 …while the report still carries it, in roster order" \
  "zzz-killed.test.sh" "$RR9_OUT"

# The nested run is handed a store under the mktemp root (RR9_INNER_GATE): the outer worker scrubs BIONIC_GATE_DIR from the suite it starts, and the inner run would otherwise ask the machine's real store.
T9N_INNER="$TMPROOT/t9n-inner"
rr_tree "$T9N_INNER"
rr_stub "$T9N_INNER" "zin-inner"
export RR9_INNER="$T9N_INNER"
export RR9_INNER_GATE="$TMPROOT/gate-9n-inner"

T9N="$TMPROOT/t9n"
rr_tree "$T9N"
rr_stub "$T9N" "n-plain"
cat > "$T9N/tests/n-outer.test.sh" <<'RR9_NESTED'
#!/bin/bash
set -uo pipefail
. "$(dirname "$0")/lib/assert.sh"
: > "$RR_MARKS/n-outer.ran"
section "n-outer"
( cd "$RR9_INNER" && BIONIC_GATE_DIR="$RR9_INNER_GATE" bash tests/run.sh >/dev/null 2>&1 )
expect_eq "the nested run over the inner tree is green" "0" "$?"
finish
RR9_NESTED
P9N="$TMPROOT/t9n.progress.tsv"
rm -f "$P9N" "$RR_MARKS/zin-inner.ran"
rr9_drive "$T9N" "$P9N"

expect_eq "9.19 the outer run is green, nested drive and all" "0" "$RR9_RC"
expect_eq "9.20 the nested run really ran its own suite" "yes" \
  "$([ -f "$RR_MARKS/zin-inner.ran" ] && echo yes || echo no)"
expect_eq "9.20a the nested run's request is in the scratch store it was handed, keyed tests/run.sh" \
  "1" "$(grep -lx 'key=tests/run.sh' "$RR9_INNER_GATE"/requests/[0-9]* 2>/dev/null | wc -l | tr -d ' ')"
expect_eq "9.21 the outer file names the outer tree's two suites" \
  "$(printf 'n-outer.test.sh\nn-plain.test.sh\n')" "$(rr9_prog_labels "$P9N")"
expect_absent "9.22 …and carries no label from the nested tree" \
  "zin-inner.test.sh" "$(cat "$P9N")"

# The slow suite is alphabetically first and lands last, so the two orders disagree and the report has to pick the roster's.
T9O="$TMPROOT/t9o"
rr_tree "$T9O"
for RR_N in mmm-mid zzz-fast; do rr_stub "$T9O" "$RR_N"; done
{ printf '#!/bin/bash\n'
  printf 'set -uo pipefail\n'
  printf '. "$(dirname "$0")/lib/assert.sh"\n'
  printf 'sleep 2\n'
  printf 'section "aaa-slow"\n'
  printf 'expect_eq "aaa-slow ran" "x" "x"\n'
  printf 'finish\n'
} > "$T9O/tests/aaa-slow.test.sh"
P9O="$TMPROOT/t9o.progress.tsv"
rm -f "$P9O"
rr9_drive "$T9O" "$P9O"

expect_eq "9.24 the run is green over the three" "0" "$RR9_RC"
expect_eq "9.25 the report prints the roster's ORDER, not a sorted set of it" \
  "$(rr_glob "$T9O")" "$(rr_labels_ordered "$RR9_OUT")"
expect_eq "9.26 …and completion order really did disagree: the slow suite landed LAST" \
  "aaa-slow.test.sh" "$(rr9_ends "$P9O" | LC_ALL=C awk -F'\t' 'END { print $2 }')"
expect_eq "9.27 …while the report printed that same suite FIRST" \
  "aaa-slow.test.sh" "$(rr_labels_ordered "$RR9_OUT" | sed -n '1p')"


section "§PROGRESS a section boundary inside a running suite writes a line (wave-30 T8; Δ5a, AC-3.8)"
# With the knob set, `tests/lib/assert.sh` `section()` appends `<UTC>TAB<suite>TAB§<section>` to the progress file as the section opens. The probe suite opens a section, holds on a go-file, then opens a second; the rows read the file while it holds, proving the line comes before the suite's end.
PRT="$TMPROOT/tpr"
rr_tree "$PRT"
rr_stub "$PRT" "pr-plain"
cat > "$PRT/tests/pr-probe.test.sh" <<'PR_PROBE'
#!/bin/bash
set -uo pipefail
. "$(dirname "$0")/lib/assert.sh"
section "one"
expect_eq "the first section ran" "x" "x"
: > "$RR_MARKS/pr-probe.one"
i=0; while [ ! -f "$RR_MARKS/pr-probe.go" ] && [ "$i" -lt 300 ]; do i=$((i+1)); sleep 0.05; done
section "two"
expect_eq "the second section ran" "x" "x"
finish
PR_PROBE
PRP="$TMPROOT/tpr.progress.tsv"
rm -f "$PRP" "$RR_MARKS/pr-probe.one" "$RR_MARKS/pr-probe.go"
printf '%s|44|0|0.1|2\n' "$RR_NOW" > "$RR9_RING"
( cd "$PRT" && RR_MARKS="$RR_MARKS" BIONIC_PRESSURE_RING="$RR9_RING" BIONIC_NOW_EPOCH="$RR_NOW" \
    BIONIC_TEST_JOBS_CEILING="2" BIONIC_PROBE_FREE_PCT="44" BIONIC_PROBE_SWAP_PCT="0" \
    BIONIC_PROBE_LOAD_1M="0.1" BIONIC_TEST_PROGRESS="$PRP" \
    env "${RR_GATE_ENV[@]}" bash tests/run.sh > "$TMPROOT/tpr.out" 2>&1; echo "$?" > "$TMPROOT/tpr.rc" ) &
PR_BG=$!
pr_i=0
while [ ! -f "$RR_MARKS/pr-probe.one" ] && [ "$pr_i" -lt 200 ]; do pr_i=$((pr_i + 1)); sleep 0.05; done
expect_true "PR.1 (fixture) the probe suite reached its first section and holds" test -f "$RR_MARKS/pr-probe.one"
PR_MID="$(cat "$PRP" 2>/dev/null)"
expect_regex "PR.2 while the suite runs, the file already holds its first section's line" \
  "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z	pr-probe[.]test[.]sh	§one\$" "$PR_MID"
expect_no_regex "PR.3 …and no end line for it yet" "	pr-probe[.]test[.]sh	[0-9]+\$" "$PR_MID"
: > "$RR_MARKS/pr-probe.go"
wait "$PR_BG"
expect_eq "PR.4 the run is green" "0" "$(cat "$TMPROOT/tpr.rc" 2>/dev/null)"
expect_eq "PR.5 the probe's lines, in order: §one, §two, then its end line" \
  "$(printf '§one\n§two\n0')" \
  "$(LC_ALL=C awk -F'\t' '$2 == "pr-probe.test.sh" { print $3 }' "$PRP" 2>/dev/null)"
expect_eq "PR.6 the other suite's section line names it, by its own file" "§pr-plain" \
  "$(LC_ALL=C awk -F'\t' '$2 == "pr-plain.test.sh" && $3 !~ /^[0-9]+$/ { print $3 }' "$PRP" 2>/dev/null)"
expect_absent "PR.7 the report itself is unchanged by the knob: no section line printed" \
  "	§one" "$(cat "$TMPROOT/tpr.out" 2>/dev/null)"
rm -f "$RR_MARKS/pr-probe.one"; : > "$RR_MARKS/pr-probe.go"
PRU="$TMPROOT/tpr-unset.progress.tsv"; rm -f "$PRU"
( cd "$PRT" && RR_MARKS="$RR_MARKS" BIONIC_PRESSURE_RING="$RR9_RING" BIONIC_NOW_EPOCH="$RR_NOW" \
    BIONIC_TEST_JOBS_CEILING="2" BIONIC_PROBE_FREE_PCT="44" BIONIC_PROBE_SWAP_PCT="0" \
    BIONIC_PROBE_LOAD_1M="0.1" env "${RR_GATE_ENV[@]}" bash tests/run.sh >/dev/null 2>&1 )
expect_true "PR.8a (control) the probe ran again with the knob unset" test -f "$RR_MARKS/pr-probe.one"
expect_false "PR.8 …and with the knob unset section() writes no file" test -e "$PRU"

section "§10 the header names the head and the dirt of the tree under test (wave-26 T4; D5)"
# The header says which state of the code a verdict claims: `head=<40-hex> dirty=<porcelain lines>`, taken against git's own answers for the scratch tree; a tree that is no repository says so rather than inventing a head.
T10="$TMPROOT/t10"
rr_tree "$T10"
rr_stub "$T10" "h-one"
( cd "$T10" && git init -q . && git add -A \
  && git -c user.name=fixture -c user.email=fixture@example.invalid -c commit.gpgsign=false \
       -c core.hooksPath=/dev/null commit -q -m tree ) >/dev/null 2>&1
printf 'untracked\n' > "$T10/dirt.txt"
T10_HEAD="$(git -C "$T10" rev-parse HEAD 2>/dev/null)"
T10_DIRTY="$(git -C "$T10" status --porcelain 2>/dev/null | awk 'END { print NR+0 }')"
expect_regex "10.0 precondition: the scratch tree has a 40-hex head" '^[0-9a-f]{40}$' "$T10_HEAD"
expect_true "10.0b precondition: …and git counts it dirty" test "$T10_DIRTY" -gt 0
rr_drive "$T10"
expect_eq "10.1 the run over the scratch tree is green" "0" "$RR_RC"
expect_eq "10.2 the header carries one head= line, naming that tree's head and dirt" \
  "head=${T10_HEAD} dirty=${T10_DIRTY}" "$(printf '%s\n' "$RR_OUT" | /usr/bin/grep '^head=')"
expect_true "10.3 …and it sits in the header, before the first suite's verdict" \
  test "$(printf '%s\n' "$RR_OUT" | awk '/^head=/ { print NR; exit }')" -lt \
       "$(printf '%s\n' "$RR_OUT" | awk '/h-one\.test\.sh/ { print NR; exit }')"
T10N="$TMPROOT/t10n"
rr_tree "$T10N"
rr_stub "$T10N" "h-two"
rr_drive "$T10N"
expect_eq "10.4 a tree that is no repository names no head" "head=none dirty=none" \
  "$(printf '%s\n' "$RR_OUT" | /usr/bin/grep '^head=')"

section "§ASK a whole run asks the gate once; --serial asks per suite (T12; AC-2.12; wave-32 T2, D1, AC-1.1)"
# A whole run asks `whole tests/run.sh` once and every worker runs inside that request (BIONIC_GATE_ADMIT names it); --serial and --only ask per suite.
TA="$TMPROOT/ask"; RA_GATE="$TMPROOT/ask-gate"
rr_tree "$TA"
ra_stub() {
  { printf '#!/bin/bash\n'
    printf 'set -uo pipefail\n'
    printf '. "$(dirname "$0")/lib/assert.sh"\n'
    printf 'printf "%%s\\n" "${BIONIC_GATE_ADMIT:-none}" > "$RR_MARKS/%s.admit"\n' "$1"
    printf 'section "%s"\n' "$1"
    printf 'expect_eq "%s ran" "x" "x"\n' "$1"
    printf 'finish\n'
  } > "$TA/tests/$1.test.sh"
}
for _ra in ask-a ask-b ask-c; do ra_stub "$_ra"; done
ra_drive() {
  RR_OUT="$( cd "$TA" && RR_MARKS="$RR_MARKS" BIONIC_PRESSURE_RING="$TMPROOT/ask-ring" \
    BIONIC_NOW_EPOCH="$RR_NOW" BIONIC_TEST_JOBS_CEILING=2 BIONIC_PROBE_FREE_PCT=44 \
    BIONIC_PROBE_SWAP_PCT=0 BIONIC_PROBE_LOAD_1M=0.1 \
    env "${RR_GATE_ENV[@]}" BIONIC_GATE_DIR="$RA_GATE" bash tests/run.sh ${1:+"$1"} 2>&1 )"
  RR_RC=$?
}
ra_reqs() {
  local f
  for f in "$RA_GATE"/requests/[0-9]*; do
    [ -f "$f" ] || continue
    printf '%s %s %s\n' "$(sed -n 's/^key=//p' "$f" | tail -n 1)" "$(sed -n 's/^kind=//p' "$f" | tail -n 1)" \
      "$(sed -n 's/^rc=//p' "$f" | tail -n 1)"
  done | sort
}
ra_id_of() {
  grep -l "^key=$1\$" "$RA_GATE"/requests/[0-9]* 2>/dev/null | head -n 1 | sed 's#.*/##'
}
rm -rf "$RA_GATE"; rm -f "$RR_MARKS"/*.admit
ra_drive
expect_eq "ASK.1 the run is green" "0" "$RR_RC"
expect_eq "ASK.2 one request for the run, keyed by the runner, whole, ended with the run's code (T2)" \
  "tests/run.sh whole 0" "$(ra_reqs)"
expect_absent "ASK.3 …and none keyed by a suite: no worker asked for itself (T2)" ".test.sh" "$(ra_reqs)"
expect_eq "ASK.4 the three batch suites all ran under that one request (T2)" "1 $(ra_id_of tests/run.sh)" \
  "$(for _ra in ask-a ask-b ask-c; do cat "$RR_MARKS/$_ra.admit" 2>/dev/null; done | sort -u | awk '{ n++; v = $0 } END { print n + 0, v }')"
expect_eq "ASK.5 ask-a ran under the run's request (T2)" "$(ra_id_of tests/run.sh)" \
  "$(cat "$RR_MARKS/ask-a.admit" 2>/dev/null)"
rm -rf "$RA_GATE"; rm -f "$RR_MARKS"/*.admit
ra_drive --serial
expect_eq "ASK.7 --serial is green" "0" "$RR_RC"
expect_eq "ASK.8 --serial asks per suite too, each as work, each ended" \
  "ask-a.test.sh work 0
ask-b.test.sh work 0
ask-c.test.sh work 0" "$(ra_reqs)"
expect_eq "ASK.9 …and each suite ran under its own request (ask-b)" "$(ra_id_of ask-b.test.sh)" \
  "$(cat "$RR_MARKS/ask-b.admit" 2>/dev/null)"
rm -rf "$RA_GATE"; rm -f "$RR_MARKS"/*.admit
RR_OUT="$( cd "$TA" && RR_MARKS="$RR_MARKS" BIONIC_PRESSURE_RING="$TMPROOT/ask-ring" \
  BIONIC_NOW_EPOCH="$RR_NOW" BIONIC_TEST_JOBS_CEILING=2 BIONIC_PROBE_FREE_PCT=44 \
  BIONIC_PROBE_SWAP_PCT=0 BIONIC_PROBE_LOAD_1M=0.1 \
  env "${RR_GATE_ENV[@]}" BIONIC_GATE_DIR="$RA_GATE" \
  bash "$REPO/payload/scripts/booked.sh" --agent ask --max-wait 60 --suites run.sh -- 'bash tests/run.sh' 2>&1 )"
RR_RC=$?
expect_eq "ASK.10 a run wrapped in the shim is green" "0" "$RR_RC"
expect_eq "ASK.11 …the shim took no number, and the run asked once for itself (T2)" \
  "tests/run.sh whole 0" "$(ra_reqs)"

section "§SCRUB a suite never sees the runner's store (wave-30 T9; REQ-4 AC-4.2; D8)"
# A runner and its workers keep BIONIC_GATE_DIR for their own ask, but the suite process a worker starts loses it, with CLAUDE_PROJECT_DIR and CLAUDE_PLUGIN_ROOT: through them a suite read the run's store and a fixture's hooks judged the hook's project. The ask itself is not scrubbed.
TS="$TMPROOT/scrub"; RS_GATE="$TMPROOT/scrub-gate"
rr_tree "$TS"
rs_probe() {
  { printf '#!/bin/bash\n'
    printf 'set -uo pipefail\n'
    printf '. "$(dirname "$0")/lib/assert.sh"\n'
    printf 'printf "%%s\\n" "BIONIC_GATE_DIR=${BIONIC_GATE_DIR:-unset} CLAUDE_PROJECT_DIR=${CLAUDE_PROJECT_DIR:-unset} CLAUDE_PLUGIN_ROOT=${CLAUDE_PLUGIN_ROOT:-unset}" > "$RR_MARKS/%s.seen"\n' "$1"
    printf 'section "%s"\n' "$1"
    printf 'expect_eq "%s ran" "x" "x"\n' "$1"
    printf 'finish\n'
  } > "$TS/tests/$1.test.sh"
}
rs_probe probe-a
rs_drive() {
  RR_OUT="$( cd "$TS" && RR_MARKS="$RR_MARKS" BIONIC_PRESSURE_RING="$TMPROOT/scrub-ring" \
    BIONIC_NOW_EPOCH="$RR_NOW" BIONIC_TEST_JOBS_CEILING=2 BIONIC_PROBE_FREE_PCT=44 \
    BIONIC_PROBE_SWAP_PCT=0 BIONIC_PROBE_LOAD_1M=0.1 \
    env "${RR_GATE_ENV[@]}" BIONIC_GATE_DIR="$RS_GATE" CLAUDE_PROJECT_DIR="$TS" CLAUDE_PLUGIN_ROOT="$TS/payload" bash tests/run.sh ${1:+"$1"} 2>&1 )"
  RR_RC=$?
}
rs_keys() {
  local f
  for f in "$RS_GATE"/requests/[0-9]*; do
    [ -f "$f" ] || continue
    printf '%s %s\n' "$(sed -n 's/^key=//p' "$f" | tail -n 1)" "$(sed -n 's/^rc=//p' "$f" | tail -n 1)"
  done | sort
}
rm -rf "$RS_GATE"; rm -f "$RR_MARKS"/*.seen
rs_drive
expect_eq "SCRUB.1 the run is green" "0" "$RR_RC"
expect_eq "SCRUB.2 the probe in the batch saw none of the three names, though the run was started under all three" \
  "BIONIC_GATE_DIR=unset CLAUDE_PROJECT_DIR=unset CLAUDE_PLUGIN_ROOT=unset" "$(cat "$RR_MARKS/probe-a.seen" 2>/dev/null)"
expect_eq "SCRUB.4 …while the run's own ask landed in the run's store, ended with its code (the ask is not scrubbed)" \
  "tests/run.sh 0" "$(rs_keys)"
rm -rf "$RS_GATE"; rm -f "$RR_MARKS"/*.seen
rs_drive --serial
expect_eq "SCRUB.5 --serial is green" "0" "$RR_RC"
expect_eq "SCRUB.6 …and its probe saw none of them either" "BIONIC_GATE_DIR=unset CLAUDE_PROJECT_DIR=unset CLAUDE_PLUGIN_ROOT=unset" "$(cat "$RR_MARKS/probe-a.seen" 2>/dev/null)"
expect_eq "SCRUB.7 …with the ask in the run's store as well" \
  "probe-a.test.sh 0" "$(rs_keys)"
rm -f "$RR_MARKS/probe-a.seen"
BIONIC_GATE_DIR=control-store CLAUDE_PROJECT_DIR=control-proj CLAUDE_PLUGIN_ROOT=control-plug RR_MARKS="$RR_MARKS" bash "$TS/tests/probe-a.test.sh" >/dev/null 2>&1
expect_eq "SCRUB.8 the probe run by hand under the three reads each back" "BIONIC_GATE_DIR=control-store CLAUDE_PROJECT_DIR=control-proj CLAUDE_PLUGIN_ROOT=control-plug" \
  "$(cat "$RR_MARKS/probe-a.seen" 2>/dev/null)"

# The interpreter pin. Every payload script pins `#!/bin/bash` (3.2 on a Mac), but suites type `bash "$HOOK"`, which takes whatever bash is first on PATH; a suite run under a newer bash would pass code the hooks' own interpreter breaks on. The other interpreter is discovered: rows that need a bash whose version differs from /bin/bash's skip, by name, on a host with one bash.
SYS_BASH="/bin/bash"
SYS_VER="$("$SYS_BASH" -c 'echo "$BASH_VERSION"' 2>/dev/null)"
skip() { echo "SKIP: $1"; [ -n "${2:-}" ] && echo "      $2"; return 0; }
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
echo "interpreter pin: /bin/bash is ${SYS_VER:-unknown}; other interpreter: ${ALT_BASH:-none} ${ALT_VER}"

# pin_tree <dir> — a tree with no framework, so its probes are raw interpreter probes the roster wall runs rather than refuses.
pin_tree() { rr_tree "$1"; rm -f "$1/tests/lib/assert.sh"; }
# pin_drive <tree> <mode|""> — rr_drive with the other interpreter first on the caller's PATH and the pin marker cleared, since an inherited marker would make the rows vacuous.
pin_drive() {
  local dir="$1" mode="${2:-}"
  RR_OUT="$( cd "$dir" && \
    PATH="$ALT_DIR:$PATH" \
    BIONIC_PRESSURE_RING="$TMPROOT/ring" \
    BIONIC_NOW_EPOCH="$RR_NOW" \
    BIONIC_TEST_JOBS_CEILING="2" \
    BIONIC_PROBE_FREE_PCT="44" \
    BIONIC_PROBE_SWAP_PCT="0" \
    BIONIC_PROBE_LOAD_1M="0.1" \
    BIONIC_PROBE_OUT="$TMPROOT/probe.out" \
    env -u BIONIC_TEST_INTERPRETER_PINNED "${RR_GATE_ENV[@]}" bash tests/run.sh ${mode:+"$mode"} 2>&1 )"
  RR_RC=$?
}

section "§1 the pin: every child of the runner is /bin/bash, and the rest of PATH is intact (AC-1)"
# The probe cannot report through stdout, so it writes what it reads to $BIONIC_PROBE_OUT.

PROBE_TREE="$TMPROOT/probe-tree"
pin_tree "$PROBE_TREE"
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
  pin_drive "$PROBE_TREE" "$MODE"
  P_OUT="$(cat "$TMPROOT/probe.out" 2>/dev/null)"
  P_VER="$(printf '%s\n' "$P_OUT" | sed -n 's/^BASH_VERSION=//p')"
  P_BASH="$(printf '%s\n' "$P_OUT" | sed -n 's/^bash=//p')"
  P_GIT="$(printf '%s\n' "$P_OUT" | sed -n 's/^git=//p')"
  P_FIRST="$(printf '%s\n' "$P_OUT" | sed -n 's/^first_path_entry=//p')"

  expect_eq "1.1 ($MODE_NAME) the probe suite ran at all (not vacuous)" "0" "$RR_RC"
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

section "§2 hand-run parity: a suite invoked by hand re-execs once under /bin/bash (AC-2)"
# The guard is the running interpreter, not a marker: after `exec /bin/bash "$0"`, `$BASH` is `/bin/bash`, so the re-exec happens once.

# The children too: the probe records what a child `bash -c` and a child `bash <hook copy>` report, and the PATH they are handed. The hook copy is a real hook with one line after its shebang that prints the interpreter and exits.
HOOK_COPY="$TMPROOT/hook-copy.sh"
{ head -1 "$BIONIC_HOOKS_DIR/session-poker.sh"
  printf 'printf "%%s\\n" "$BASH_VERSION"; exit 0\n'
  tail -n +2 "$BIONIC_HOOKS_DIR/session-poker.sh"
} > "$HOOK_COPY"

HAND="$TMPROOT/hand.test.sh"
{ printf '#!/bin/bash\n'
  printf 'echo start >> "$HAND_COUNT"\n'
  printf '. "%s"\n' "$REPO/tests/lib/resolve-roots.sh"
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
} > "$HAND"
chmod +x "$HAND"

HAND_GIVEN_PATH="$ALT_DIR:$PATH"

hand_run() {  # hand_run <interpreter> [marker] — leaves HAND_VER / HAND_STARTS / HAND_ARGV / HAND_CHILD …
  : > "$TMPROOT/hand.count"; : > "$TMPROOT/hand.out"
  ( if [ -n "${2:-}" ]; then
      BIONIC_TEST_INTERPRETER_PINNED="$2"; export BIONIC_TEST_INTERPRETER_PINNED
    else
      unset BIONIC_TEST_INTERPRETER_PINNED
    fi
    PATH="$HAND_GIVEN_PATH" \
    HAND_COUNT="$TMPROOT/hand.count" HAND_OUT="$TMPROOT/hand.out" HAND_HOOK="$HOOK_COPY" \
    "$1" "$HAND" one two ) >/dev/null 2>&1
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

section "§2b hand-run parity reaches the children: the suite and all it starts get /bin/bash (T81)"
# A suite typed at a prompt gets the same world from the same function; both shapes are driven, under the other interpreter (the seam re-executes) and already under /bin/bash (no re-exec).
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

section "§5 stderr-strict: a green suite that lost a command is red (the runner half of AC-14)"
# `set -uo pipefail` with no `-e` lets a vanished helper print `command not found` while the suite passes, so the runner refuses a green suite whose output holds the interpreter's own diagnostic shape. A suite that merely quotes the words stays green.

STRICT_TREE="$TMPROOT/strict-tree"
pin_tree "$STRICT_TREE"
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

pin_drive "$STRICT_TREE" "--serial"
expect_eq "5.1 the run fails when a green suite lost a command" "1" "$RR_RC"
expect_contains "5.2 …and the tally counts it failed" "Gating: 1 passed, 1 failed" "$RR_OUT"
expect_contains "5.3 …naming the suite and why" "- noisy.test.sh" "$RR_OUT"
expect_contains "5.4 …in words that send the reader to the missing command" "command not found" "$RR_OUT"
expect_regex "5.5 a suite that only QUOTES the phrase stays green" \
  '^  quoting\.test\.sh +✓ PASS' "$RR_OUT"

finish
