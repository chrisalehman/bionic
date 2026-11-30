#!/bin/bash
# tests/runner-width.test.sh — tests/run.sh takes its job width from the machine's pressure rung, read against the share's room, gate_width = floor(share × cores ÷ 100) (Section 6).
# Every case drives the real runner through `tests/run.sh --dry-run`, which prints the rung the ring already carries without launching the roster; nothing here reimplements the width computation.
# --dry-run writes nothing to the ring (Section 2), so every fixture pre-seeds it before `dry_run`; the BIONIC_PROBE_* readings stay pinned because Section 2's ordinary-path case samples.
# BIONIC_PRESSURE_RING always points under this suite's own mktemp root, never the real pressure.ring, and BIONIC_NOW_EPOCH pins the clock so every ring line lands inside the smoothing window.
# Usage: bash tests/runner-width.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

RUN="${BIONIC_SCRIPTS_DIR}/tests/run.sh"

TMPROOT="$(mktemp -d "${TMPDIR:-/tmp}/runner-width-test.XXXXXX")"
trap 'rm -rf "$TMPROOT"' EXIT

NOW=1700000000

# Every drive runs under a planted home holding the share file (CLAUDE_CONFIG_DIR, which also keeps the gate store under this suite's root) and a planted 8-core probe. Sections 1-5 plant share 100 (room 8); Section 6 plants the default, 92.
# The room is the share's cores less the reserve (one core absent a reserve file); the home plants reserve 0 so Sections 1-5 read the share whole.
RW_HOME="$TMPROOT/home"
mkdir -p "$RW_HOME/bionic"
rw_share() { printf '%s\n' "$1" > "$RW_HOME/bionic/share"; }
rw_share 100
printf '0\n' > "$RW_HOME/bionic/reserve"
RW_PIN=(CLAUDE_CONFIG_DIR="$RW_HOME" BIONIC_PROBE_CORES=8)

# ring_of <path> <epoch> <sample>... — rewrite a ring with one line per sample, all at <epoch>
ring_of() {
  local path="$1" t="$2"; shift 2
  mkdir -p "$(dirname "$path")"
  : > "$path"
  local s
  for s in "$@"; do printf '%s|%s\n' "$t" "$s" >> "$path"; done
}

# dry_run <ring> <probe-sample> [ceiling-env-assignment]: the real `tests/run.sh --dry-run` with the ring, clock and probe pinned.
# BIONIC_TEST_JOBS_CEILING is scrubbed first: this suite runs under a floor that exports it, which made 1c read JOBS=1. A passed assignment still wins, because `env` applies its options before its assignments.
DRY_OUT=""; DRY_ERR=""; DRY_ST=0
dry_run() {
  local ring="$1" sample="$2" ceiling_env="${3:-}"
  local f s l c
  IFS='|' read -r f s l c <<<"$sample"
  DRY_OUT=$(cd "$BIONIC_SCRIPTS_DIR" && \
    env -u BIONIC_TEST_JOBS_CEILING -u BIONIC_GATE_DIR "${RW_PIN[@]}" \
        BIONIC_PRESSURE_RING="$ring" BIONIC_NOW_EPOCH="$NOW" \
        BIONIC_PROBE_FREE_PCT="$f" BIONIC_PROBE_SWAP_PCT="$s" BIONIC_PROBE_LOAD_1M="$l" \
        ${ceiling_env:+BIONIC_TEST_JOBS_CEILING="$ceiling_env"} \
        bash "$RUN" --dry-run 2>"$TMPROOT/.err")
  DRY_ST=$?
  DRY_ERR=$(cat "$TMPROOT/.err")
}

# Bands: free|swap|load|cores.
S_CLEAR='44|69|1.6|8'
S_CRIT='10|50|1|8'

section "Section 1: --dry-run prints JOBS=<n> and exits before any suite runs"

RING_A="$TMPROOT/a/pressure.ring"
ring_of "$RING_A" "$NOW" "$S_CRIT" "$S_CRIT"
dry_run "$RING_A" "$S_CRIT" 8
expect_eq   "1a a critical ring at ceiling 8 prints JOBS=2" "0" "$DRY_ST"
expect_contains "1a …exactly that line" "JOBS=2" "$DRY_OUT"

RING_B="$TMPROOT/b/pressure.ring"
ring_of "$RING_B" "$NOW" "$S_CLEAR" "$S_CLEAR"
dry_run "$RING_B" "$S_CLEAR" 8
expect_contains "1b a clear ring at ceiling 8 prints JOBS=8" "JOBS=8" "$DRY_OUT"

RING_C="$TMPROOT/c/pressure.ring"
ring_of "$RING_C" "$NOW" "$S_CLEAR" "$S_CLEAR"
dry_run "$RING_C" "$S_CLEAR"
expect_contains "1c no ceiling var: the default ceiling is 8" "JOBS=8" "$DRY_OUT"
RING_C2="$TMPROOT/c2/pressure.ring"
ring_of "$RING_C2" "$NOW" "$S_CRIT" "$S_CRIT"
dry_run "$RING_C2" "$S_CRIT"
expect_contains "1c …confirmed against a critical ring too (quarters 8, not another default)" \
  "JOBS=2" "$DRY_OUT"

echo
section "Section 2: --dry-run writes NOTHING (S25, critic K-4 option 2)"
# A dry run writes nothing: §2a proves the ring byte-identical afterwards (count and checksum); §2b is the paired positive, the ordinary non-dry path still samples exactly once.

ring_fingerprint() {
  printf '%s %s' "$(wc -c < "$1" | tr -d ' ')" "$(shasum "$1" | awk '{print $1}')"
}

RING_D="$TMPROOT/d/pressure.ring"
ring_of "$RING_D" "$NOW" "$S_CLEAR" "$S_CLEAR"
BEFORE_FP="$(ring_fingerprint "$RING_D")"
dry_run "$RING_D" "$S_CLEAR" 8
AFTER_FP="$(ring_fingerprint "$RING_D")"
expect_contains "2a --dry-run still prints the width" "JOBS=8" "$DRY_OUT"
expect_eq "2a …a dry run leaves the ring byte-identical (bytes+sha unchanged)" \
  "$BEFORE_FP" "$AFTER_FP"

# §2b copies the real tests/run.sh into a scratch tree whose tests/ holds one stub suite: a drive of the real roster would launch this suite and others that run --dry-run.
# The stub is not an empty tests/: a runner over an empty roster refuses before it samples.
ORD_TREE="$TMPROOT/ordinary"
mkdir -p "$ORD_TREE/tests/lib" "$ORD_TREE/payload/scripts/lib"
cp "${BIONIC_SCRIPTS_DIR}/tests/run.sh" "$ORD_TREE/tests/run.sh"
cp "${BIONIC_SCRIPTS_DIR}/tests/lib/resolve-roots.sh" "$ORD_TREE/tests/lib/resolve-roots.sh"
cp "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/"*.sh "$ORD_TREE/payload/scripts/lib/" 2>/dev/null
printf '#!/bin/bash\nexit 0\n' > "$ORD_TREE/tests/stub.test.sh"
expect_eq "2b the scratch runner is the shipped one, byte for byte (not vacuous)" "yes" \
  "$(cmp -s "${BIONIC_SCRIPTS_DIR}/tests/run.sh" "$ORD_TREE/tests/run.sh" && echo yes || echo no)"

RING_D2="$TMPROOT/d2/pressure.ring"
ring_of "$RING_D2" "$NOW" "$S_CLEAR"
BEFORE_LINES2=$(wc -l < "$RING_D2" | tr -d ' ')
( cd "$ORD_TREE" && env -u BIONIC_GATE_DIR "${RW_PIN[@]}" BIONIC_PRESSURE_RING="$RING_D2" BIONIC_NOW_EPOCH="$NOW" \
      BIONIC_PROBE_FREE_PCT=44 BIONIC_PROBE_SWAP_PCT=69 BIONIC_PROBE_LOAD_1M=1.6 \
      BIONIC_TEST_JOBS_CEILING=8 \
      bash tests/run.sh >/dev/null 2>&1 )
AFTER_LINES2=$(wc -l < "$RING_D2" | tr -d ' ')
expect_eq "2b the ordinary path still appends exactly one sample (AC-15 intact)" \
  "$((BEFORE_LINES2 + 1))" "$AFTER_LINES2"

echo
section "Section 3: BIONIC_TEST_JOBS is retired"

RING_E="$TMPROOT/e/pressure.ring"
ring_of "$RING_E" "$NOW" "$S_CLEAR"
DRY_OUT=""; DRY_ERR=""
DRY_OUT=$(cd "$BIONIC_SCRIPTS_DIR" && \
  env -u BIONIC_GATE_DIR "${RW_PIN[@]}" BIONIC_PRESSURE_RING="$RING_E" BIONIC_NOW_EPOCH="$NOW" \
      BIONIC_PROBE_FREE_PCT=44 BIONIC_PROBE_SWAP_PCT=69 BIONIC_PROBE_LOAD_1M=1.6 \
      BIONIC_TEST_JOBS=4 BIONIC_TEST_JOBS_CEILING=8 \
      bash "$RUN" --dry-run 2>"$TMPROOT/.err3")
DRY_ERR=$(cat "$TMPROOT/.err3")
expect_contains "3a a caller who still sets BIONIC_TEST_JOBS is told once, on stderr" \
  "BIONIC_TEST_JOBS is retired" "$DRY_ERR"
expect_contains "3b …and the value is ignored: width still comes from the rung (clear -> 8, not 4)" \
  "JOBS=8" "$DRY_OUT"

RING_F="$TMPROOT/f/pressure.ring"
ring_of "$RING_F" "$NOW" "$S_CLEAR"
dry_run "$RING_F" "$S_CLEAR" 8
expect_absent "3c no notice when BIONIC_TEST_JOBS was never set" "BIONIC_TEST_JOBS is retired" "$DRY_ERR"

echo
section "Section 5: a garbage ceiling falls back, it does not kill the run (C-6)"

# `pressure_level` refuses a ceiling that is not a positive integer with exit 2 and no stdout; `:-8` covers only unset, so JOBS came out empty and `xargs -P ""` aborted the run.
RING_G="$TMPROOT/g/pressure.ring"
for BAD_CEIL in 0 eight -1 "3 4"; do
  ring_of "$RING_G" "$NOW" "$S_CLEAR" "$S_CLEAR"
  dry_run "$RING_G" "$S_CLEAR" "$BAD_CEIL"
  expect_eq "5 ceiling [$BAD_CEIL]: the runner still exits 0" "0" "$DRY_ST"
  expect_contains "5 ceiling [$BAD_CEIL]: falls back to the default width" "JOBS=8" "$DRY_OUT"
  expect_contains "5 ceiling [$BAD_CEIL]: and the refusal is on stderr to explain it" \
    "pressure_level: need <ceiling> as a positive integer" "$DRY_ERR"
done

ring_of "$RING_G" "$NOW" "$S_CLEAR" "$S_CLEAR"
dry_run "$RING_G" "$S_CLEAR" 3
expect_contains "5 a valid ceiling of 3 is still honoured (not replaced by 8)" "JOBS=3" "$DRY_OUT"

echo
section "Section 6: the width is the share's room, read through the gate's one formula (wave-32 T2; D1)"
# THE CLAIM. A run's width is gate_width (payload/scripts/lib/gate.sh): 7 at share 92 on 8 cores with reserve 0, 6 under the default reserve of 1. BIONIC_TEST_JOBS_CEILING caps under it and never raises; the expected width is read from the library under the same pins, so runner and gate are held to one formula.
rw_width() {
  env "${RW_PIN[@]}" bash -c '. "$1/payload/scripts/lib/gate.sh" 2>/dev/null; gate_width' _ "$BIONIC_SCRIPTS_DIR"
}
RING_W="$TMPROOT/w/pressure.ring"
rw_share 92
RW_W92="$(rw_width)"
expect_eq "6a the formula's width at share 92 on 8 cores is 7 (the readback is real)" "7" "$RW_W92"
ring_of "$RING_W" "$NOW" "$S_CLEAR" "$S_CLEAR"
dry_run "$RING_W" "$S_CLEAR"
expect_contains "6b no ceiling named: a clear ring runs at the formula's width" "JOBS=$RW_W92" "$DRY_OUT"
ring_of "$RING_W" "$NOW" "$S_CLEAR" "$S_CLEAR"
dry_run "$RING_W" "$S_CLEAR" 8
expect_contains "6d a ceiling above the width is a cap, not a raise: ceiling 8 at share 92 is the width" \
  "JOBS=$RW_W92" "$DRY_OUT"
ring_of "$RING_W" "$NOW" "$S_CLEAR" "$S_CLEAR"
dry_run "$RING_W" "$S_CLEAR" 3
expect_contains "6e a ceiling under the width still decides: 3" "JOBS=3" "$DRY_OUT"
rw_share 50
RW_W50="$(rw_width)"
expect_eq "6f the formula's width at share 50 on 8 cores is 4" "4" "$RW_W50"
ring_of "$RING_W" "$NOW" "$S_CLEAR" "$S_CLEAR"
dry_run "$RING_W" "$S_CLEAR"
expect_contains "6g …and the runner follows the share: JOBS=4" "JOBS=$RW_W50" "$DRY_OUT"
ring_of "$RING_W" "$NOW" "$S_CLEAR" "$S_CLEAR"
dry_run "$RING_W" "$S_CLEAR" "eight"
expect_contains "6h a garbage ceiling falls back to the width, not to 8" "JOBS=$RW_W50" "$DRY_OUT"
# No reserve file: one core is the person's, so the width is one lower.
rm -f "$RW_HOME/bionic/reserve"
rw_jobs() { sed -n 's/^\(JOBS=[0-9]*\)$/\1/p' <<<"$DRY_OUT"; }
ring_of "$RING_W" "$NOW" "$S_CLEAR" "$S_CLEAR"
rw_share 92; dry_run "$RING_W" "$S_CLEAR"; RW_R92="$(rw_jobs)"
ring_of "$RING_W" "$NOW" "$S_CLEAR" "$S_CLEAR"
rw_share 50; dry_run "$RING_W" "$S_CLEAR"; RW_R50="$(rw_jobs)"
expect_eq "6i the default reserve of 1 comes off the runner's width: share 92 -> JOBS=6, share 50 -> JOBS=3" \
  "JOBS=6 JOBS=3" "$RW_R92 $RW_R50"
printf '0\n' > "$RW_HOME/bionic/reserve"
rw_share 100

echo
section "§NO-VOID nothing passes or fails by the clock: no solo drain, no settle, no VOID (wave-35 T2; D11, AC-2.1)"
# THE CLAIM. A suite carrying `# runner: solo` is an ordinary suite: listed in the one launch order, started with no wait for a settled load, its verdict its exit code; nothing reports VOID. `booked.sh --quiet` is unknown (usage, 2) and `BIONIC_QUIET=1` is read by nobody.
# FAILS WHEN: a suite ends VOID, or a settle wait or a retry runs.
# A scratch tree with the shipped runner byte for byte and this tree's libraries; the load is planted at 99 through BIONIC_LOAD_NOW_FILE and the old ceiling knob at 1 second, so retired code would wait, then print VOID.
NV="$TMPROOT/novoid"
NV_MARKS="$TMPROOT/novoid-marks"; NV_LOAD="$TMPROOT/novoid-load"
mkdir -p "$NV/tests/lib" "$NV/payload/scripts/lib" "$NV_MARKS"
cp "${BIONIC_SCRIPTS_DIR}/tests/run.sh" "$NV/tests/run.sh"
cp "${BIONIC_SCRIPTS_DIR}/tests/lib/resolve-roots.sh" "$NV/tests/lib/resolve-roots.sh"
cp "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/"*.sh "$NV/payload/scripts/lib/" 2>/dev/null
printf '#!/bin/bash\n# runner: solo\necho run >> "$NV_MARKS/marked.runs"\nexit 0\n' > "$NV/tests/aaa-marked.test.sh"
printf '#!/bin/bash\necho run >> "$NV_MARKS/plain.runs"\nexit 0\n' > "$NV/tests/b-plain.test.sh"
NV_OUT=""; NV_RC=0
nv_drive() {
  NV_OUT="$( cd "$NV" && env -u BIONIC_GATE_DIR -u BIONIC_GATE_ADMIT -u BIONIC_GATE_AGENT -u BIONIC_TEST_JOBS_CEILING \
      "${RW_PIN[@]}" NV_MARKS="$NV_MARKS" NV_LOAD="$NV_LOAD" BIONIC_GATE_DIR="$TMPROOT/novoid-gate" BIONIC_GATE_POLL="${NV_POLL:-0.1}" \
      BIONIC_PROBE_USED_PCT=10 BIONIC_PROBE_BUSY_CORES="${NV_BUSY:-0}" BIONIC_PROBE_TOTAL_MB=8192 \
      BIONIC_LOAD_NOW_FILE="$NV_LOAD" BIONIC_SETTLE_MAX_WAIT="${NV_MAXW:-1}" \
      BIONIC_PRESSURE_RING="$TMPROOT/novoid-ring" BIONIC_NOW_EPOCH="$NOW" \
      BIONIC_PROBE_FREE_PCT=44 BIONIC_PROBE_SWAP_PCT=0 BIONIC_PROBE_LOAD_1M=0.1 \
      bash tests/run.sh "$@" 2>&1 )"
  NV_RC=$?
}
nv_line() { printf '%s\n' "$NV_OUT" | grep -F "  $1 "; }
nv_runs() { awk 'END { print NR + 0 }' "$NV_MARKS/$1.runs" 2>/dev/null || echo 0; }

printf '99\n' > "$NV_LOAD"
nv_drive --dry-run
NV_ORDER="$(printf '%s\n' "$NV_OUT" | awk -F'\t' 'NF == 2 { print $1 }')"
expect_eq "NV.1 the dry run's launch order holds both suites, the marked one among them" \
  "aaa-marked.test.sh b-plain.test.sh" "$(printf '%s\n' "$NV_ORDER" | sort | paste -sd' ' -)"
expect_eq "NV.2 …and lists no suite as solo (NV.1 is the positive on the same output)" "" \
  "$(printf '%s\n' "$NV_OUT" | grep '^solo:')"

rm -f "$NV_MARKS"/*; rm -rf "$TMPROOT/novoid-gate"; printf '99\n' > "$NV_LOAD"
nv_drive
expect_eq "NV.3 a whole run with the marked suite, the load at 99, is green" "0" "$NV_RC"
expect_contains "NV.4 the marked suite's verdict is its exit code: PASS" "✓ PASS" "$(nv_line aaa-marked.test.sh)"
expect_eq "NV.5 …it ran once" "1" "$(nv_runs marked)"
expect_absent "NV.6 nothing in the run reads VOID (NV.4 is the positive on the same output)" "VOID" "$NV_OUT"
expect_absent "NV.7 …no Void: line" "Void:" "$NV_OUT"
expect_absent "NV.8 …and no wait for the load to settle" "waiting for the load" "$NV_OUT"
expect_contains "NV.9 the run calls itself green, as a run with no failure is" "All gating suites green" "$NV_OUT"

NV_BK="${BIONIC_SCRIPTS_DIR}/payload/scripts/booked.sh"
NV_BKD="$TMPROOT/novoid-booked"; mkdir -p "$NV_BKD"
nv_booked() {
  local pre=()
  while [ "$#" -gt 0 ] && [ "$1" != -- ]; do pre+=("$1"); shift; done
  shift
  NV_OUT="$( cd "$NV_BKD" && env -u BIONIC_GATE_ADMIT -u BIONIC_GATE_AGENT -u BIONIC_QUIET \
      "${RW_PIN[@]}" BIONIC_GATE_DIR="$TMPROOT/novoid-bgate" BIONIC_GATE_POLL=0.1 \
      BIONIC_PROBE_USED_PCT=10 BIONIC_PROBE_BUSY_CORES=0 BIONIC_PROBE_TOTAL_MB=8192 \
      BIONIC_LOAD_NOW_FILE="$NV_LOAD" BIONIC_SETTLE_MAX_WAIT=1 ${pre[@]+"${pre[@]}"} \
      bash "$NV_BK" "$@" 2>&1 )"
  NV_RC=$?
}
nv_kinds() {
  sed -n 's/^kind=//p' "$TMPROOT/novoid-bgate"/requests/[0-9]* 2>/dev/null | sort | paste -sd' ' -
}
rm -f "$NV_BKD"/*; rm -rf "$TMPROOT/novoid-bgate"
nv_booked -- -- "touch $NV_BKD/plain.ran"
expect_eq "NV.10 control: the shim runs a command, rc 0" "0 yes" \
  "$NV_RC $([ -f "$NV_BKD/plain.ran" ] && echo yes || echo no)"
nv_booked -- --quiet -- "touch $NV_BKD/quiet.ran"
expect_eq "NV.11 --quiet is an option the shim does not know: usage, 2, and the command never ran" "2 no" \
  "$NV_RC $([ -f "$NV_BKD/quiet.ran" ] && echo yes || echo no)"
expect_contains "NV.12 …the usage line says so (NV.10 ran the same shim)" "booked: usage:" "$NV_OUT"
rm -rf "$TMPROOT/novoid-bgate"
nv_booked BIONIC_QUIET=1 -- -- "touch $NV_BKD/envq.ran"
expect_eq "NV.13 BIONIC_QUIET=1 is read by nobody: the command runs at once, the load at 99, rc 0" "0 yes" \
  "$NV_RC $([ -f "$NV_BKD/envq.ran" ] && echo yes || echo no)"
expect_absent "NV.14 …and nothing says void (NV.13 is the positive on the same drive)" "void" "$NV_OUT"
expect_eq "NV.15 …asking the gate as work, never for the whole machine" "work" "$(nv_kinds)"

section "§GRANT a whole run starts no more jobs than the gate promised it (AC-3.3)"
# The width is read from the run's own admitted request: busy 2.0, share 92, reserve 1 on 8 cores leave 4 free, under the share's width of 6.
rw_share 92; printf '1\n' > "$RW_HOME/bionic/reserve"; rm -rf "$TMPROOT/novoid-gate"; printf '0\n' > "$NV_LOAD"
NV_BUSY=2.0 nv_drive
expect_eq "GR.1 the whole run is promised the free room, 4, and runs 4 jobs wide, not the width (rc|promise|width)" "0|0:4:0|width 4" \
  "$NV_RC|$(sed -n 's/^promise=//p' "$TMPROOT/novoid-gate"/requests/[0-9]* 2>/dev/null)|$(printf '%s\n' "$NV_OUT" | grep -o 'width [0-9]*')"
printf '0\n' > "$RW_HOME/bionic/reserve"; rw_share 100
# THE ASK IS THE HOLDER'S OWN. The gate's cpu0= baseline is the asking shell's `times`, so a runner that asks inside `$( )` leaves out what it reaped before asking; the planted timing table gives that a floor, and another process holds the gate until the run's request is filed.
NV_TT="$NV/tests/timing.tsv"; NV_TP='BEGIN { while ((getline row < tbl) > 0) { split(row, f, "\t"); if (f[1] != "" && f[2] ~ /^[0-9]+$/) sec[f[1]] = f[2] } }'
awk 'BEGIN { for (i = 0; i < 200000; i++) printf "x%d.test.sh\t%d\n", i, i % 90 }' > "$NV_TT"
times > "$TMPROOT/tt0"; for i in 1 2; do LC_ALL=C awk -F'\t' -v tbl="$NV_TT" "$NV_TP" < /dev/null; done; times > "$TMPROOT/tt1"
rm -rf "$TMPROOT/novoid-gate"
env "${RW_PIN[@]}" BIONIC_GATE_DIR="$TMPROOT/novoid-gate" BIONIC_PROBE_USED_PCT=10 BIONIC_PROBE_BUSY_CORES=0 BIONIC_PROBE_TOTAL_MB=8192 \
    BIONIC_PROBE_FREE_PCT=44 BIONIC_PROBE_SWAP_PCT=0 BIONIC_PROBE_LOAD_1M=0.1 bash -c '. "$1/payload/scripts/lib/gate.sh"
  id="$(gate_ask work blocker)"; i=0
  while [ ! -e "$BIONIC_GATE_DIR/requests/$((id + 1))" ] && [ "$i" -lt 300 ]; do sleep 0.1; i=$((i + 1)); done
  sleep 0.5; gate_end "$id" 0' _ "$BIONIC_SCRIPTS_DIR" >/dev/null 2>&1 & NV_BLK=$!
NV_POLL=0.3 nv_drive; wait "$NV_BLK"
NV_REQ="$(grep -l '^kind=whole$' "$TMPROOT/novoid-gate"/requests/[0-9]* 2>/dev/null | head -n 1)"; nv_req() { sed -n "s/^$1=//p" "$NV_REQ" 2>/dev/null | tail -n 1; }
expect_eq "GR.2 the whole run waited behind the planted holder, then ran green (rc|waited)" "0|yes" \
  "$NV_RC|$(printf '%s\n' "$NV_OUT" | grep -q 'waits for its turn and room' && echo yes)"
expect_regex "GR.3-pre the extractor reads the run's request: its admitted= is a clock reading" '^[0-9]+$' "$(nv_req admitted)"
# cpu0= is written to two decimals, so it may round 0.005 under the seconds it counts.
expect_eq "GR.3 its cpu0= is at least the floor the runner reaped before it asked" "yes" \
  "$(cat "$TMPROOT/tt0" "$TMPROOT/tt1" | awk -v c="$(nv_req cpu0)" 'FNR % 2 == 0 { gsub(",", "."); gsub(/[ms]/, " "); t[NR] = $1 * 60 + $2 + $3 * 60 + $4 }
     END { b = t[4] - t[2]; print (c != "" && c + 0.005 >= b) ? "yes" : "no: cpu0=" c " floor=" b }')"
rm -f "$NV_TT"

finish
