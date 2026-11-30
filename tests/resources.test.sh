#!/bin/bash
# tests/resources.test.sh — payload/scripts/lib/resources.sh and the attestation v2 it feeds.
# resources_probe says what this machine is, resources_budget <cores> <mem> <disk> how wide a wave may run on it, pressure_level <ceiling> how much may be used now.
# Memory is the hard term and compute the soft one: a kernel SIGKILL after seven concurrent suites on an 8 GB machine drove free memory to ~188 MB.
# resources_budget is a pure function of its three arguments; pressure is the live question and can only hold or narrow, never move the ceiling.
#
# Hermetic: the budget and pressure arms take every reading as an argument or through BIONIC_PROBE_* overrides; only §C reads the real machine, by shape.
# The fourth budget fixture (18c / 128 GB / 1700 GB) is the machine it was measured on; pressure readings are injected either side of the constants;
# the v1 attestation fixture is the field set hooks/preflight-probe.sh wrote; session ids are shape-only uuids.
#
# Usage: bash tests/resources.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
LIB="$REPO_ROOT/payload/scripts/lib/resources.sh"
PROBE="${BIONIC_HOOKS_DIR}/preflight-probe.sh"

TMPROOT="$(mktemp -d "${TMPDIR:-/tmp}/resources-test.XXXXXX")"
cleanup() { chmod -R u+rwX "$TMPROOT" 2>/dev/null; rm -rf "$TMPROOT"; }
trap cleanup EXIT


if [ ! -r "$LIB" ]; then
  echo "FAIL: payload/scripts/lib/resources.sh is not readable at $LIB"
  echo; echo "resources.test.sh: 0 passed, 1 failed, 1 total"
  exit 1
fi
# shellcheck disable=SC1090
. "$LIB"

# field <line> <key> — reads a `key=value` out of a one-line record by key, never by position.
field() {
  printf '%s\n' "$1" | tr ' ' '\n' | grep "^$2=" | head -1 | cut -d= -f2-
}


section "A — constants carry their datum (AC-24: 'every constant carries its datum and date')"

expect_eq   "MEM_RESERVE_GB"    "2"    "${MEM_RESERVE_GB:-unset}"
expect_eq   "MEM_PER_SUITE_GB"  "1.2"  "${MEM_PER_SUITE_GB:-unset}"
expect_eq   "CORES_PER_SUITE"   "1.61" "${CORES_PER_SUITE:-unset}"
expect_eq   "DISK_PER_TREE_GB"  "0.5"  "${DISK_PER_TREE_GB:-unset}"
expect_eq   "WRITERS_EXTRA"     "4"    "${WRITERS_EXTRA:-unset}"
expect_eq   "TEST_JOBS_MIN"     "4"    "${TEST_JOBS_MIN:-unset}"
expect_eq   "TEST_JOBS_MAX"     "24"   "${TEST_JOBS_MAX:-unset}"
expect_eq   "WORKTREES_MIN"     "2"    "${WORKTREES_MIN:-unset}"
expect_eq   "WORKTREES_MAX"     "32"   "${WORKTREES_MAX:-unset}"
expect_eq   "WRITERS_MIN"       "2"    "${WRITERS_MIN:-unset}"
expect_eq   "WRITERS_MAX"       "32"   "${WRITERS_MAX:-unset}"
expect_eq   "HOLD_LOAD_FACTOR"  "1.5"  "${HOLD_LOAD_FACTOR:-unset}"

# Every assignment above carries a trailing comment: a number with no provenance is what this suite exists to remove.
for _c in MEM_RESERVE_GB MEM_PER_SUITE_GB CORES_PER_SUITE DISK_PER_TREE_GB WRITERS_EXTRA \
          TEST_JOBS_MIN TEST_JOBS_MAX WORKTREES_MIN WORKTREES_MAX WRITERS_MIN WRITERS_MAX \
          HOLD_LOAD_FACTOR; do
  if grep -Eq "^${_c}=[^ ]+[[:space:]]+#[[:space:]]*\S" "$LIB"; then
    ok "$_c assignment carries a datum comment"
  else
    no "$_c assignment carries a datum comment"
  fi
done

expect_true "CORES_PER_SUITE carries its AC-32 measurement (date, jobs, sha, record)" \
  grep -q 'measured 2026-09-03 at BIONIC_TEST_JOBS=18' "$LIB"
expect_true "CORES_PER_SUITE names the full-suite record it was measured from" \
  grep -q 'record/wave-1.4.0/step5-full-suite-report.md' "$LIB"
expect_true "MEM_PER_SUITE_GB cites the tests/run.sh:83-89 kill datum" \
  grep -q 'tests/run.sh:83-89' "$LIB"


section "B — resources_budget: memory hard, compute soft, disk for trees (AC-24)"

# The plan's four fixtures: suites = max(1, min(floor((mem_gb − 2) / 1.2), floor(cores / CORES_PER_SUITE))); test_jobs = clamp(cores, 4, 24);
# worktrees = clamp(floor(disk_free_gb / 0.5), 2, 32); writers = clamp(suites + 4, 2, 32).

B1="$(resources_budget 8 8 100)"
expect_eq "8c/8GB/100GB → suites 4 (compute binds: floor(8/1.61)=4 < floor(6/1.2)=5)" "4" "$(field "$B1" suites)"
expect_eq "8c/8GB/100GB → writers 8"                             "8" "$(field "$B1" writers)"
expect_eq "8c/8GB/100GB → test_jobs 8"                           "8" "$(field "$B1" test_jobs)"
expect_eq "8c/8GB/100GB → worktrees 32 (disk term clamped)"      "32" "$(field "$B1" worktrees)"

B2="$(resources_budget 32 128 1000)"
expect_eq "32c/128GB/1000GB → suites 19 (compute binds: floor(32/1.61))" "19" "$(field "$B2" suites)"
expect_eq "32c/128GB/1000GB → writers 23 (19 + 4)"       "23" "$(field "$B2" writers)"
expect_eq "32c/128GB/1000GB → test_jobs 24 (clamped)"    "24" "$(field "$B2" test_jobs)"

B3="$(resources_budget 2 4 10)"
expect_eq "2c/4GB/10GB → suites 1 (floor never falls below one)" "1"  "$(field "$B3" suites)"
expect_eq "2c/4GB/10GB → writers 5"                             "5"  "$(field "$B3" writers)"
expect_eq "2c/4GB/10GB → test_jobs 4 (clamped up)"              "4"  "$(field "$B3" test_jobs)"
expect_eq "2c/4GB/10GB → worktrees 20 (disk binds)"             "20" "$(field "$B3" worktrees)"

# This machine's own probe, with CORES_PER_SUITE measured on it; the measurement narrowed the compute term to floor(18/1.61) = 11.
B4="$(resources_budget 18 128 1700)"
expect_eq "18c/128GB/1700GB (this machine) → suites 11 (floor(18/1.61))" "11" "$(field "$B4" suites)"
expect_eq "18c/128GB/1700GB (this machine) → writers 15"   "15" "$(field "$B4" writers)"
expect_eq "18c/128GB/1700GB (this machine) → worktrees 32" "32" "$(field "$B4" worktrees)"
expect_eq "18c/128GB/1700GB (this machine) → test_jobs 18" "18" "$(field "$B4" test_jobs)"

expect_regex "output is one key=value line, four keys, plan order" '^writers=[0-9]+ suites=[0-9]+ worktrees=[0-9]+ test_jobs=[0-9]+$'\
  "$B4"

# A pure function of its arguments: a machine under load answers what an idle one does.
expect_eq "budget ignores live pressure (never re-derived from readings)" \
  "$B4" "$(BIONIC_PROBE_FREE_MB=64 BIONIC_PROBE_LOAD_1M=99.0 resources_budget 18 128 1700)"

B5="$(resources_budget 1 1 1)"
expect_eq "1c/1GB/1GB → suites 1 (memory term would be 0)"  "1" "$(field "$B5" suites)"
expect_eq "1c/1GB/1GB → writers 5"                          "5" "$(field "$B5" writers)"
expect_eq "1c/1GB/1GB → test_jobs 4"                        "4" "$(field "$B5" test_jobs)"
expect_eq "1c/1GB/1GB → worktrees 2 (clamped up)"           "2" "$(field "$B5" worktrees)"

resources_budget 8 abc 100 >/dev/null 2>&1
expect_true "non-numeric argument is refused (non-zero exit)" [ "$?" -ne 0 ]
resources_budget 8 8 >/dev/null 2>&1
expect_true "a missing argument is refused (non-zero exit)" [ "$?" -ne 0 ]

# The row reads the rendered Step-0 sentence itself, never a copy, so a drift of the doc from the real API goes red, then runs the call exactly as the sentence describes it.
STEP0_RECIPE_MD="$REPO_ROOT/skills/canonical-sdlc/steps/0.md"
if [ -r "$STEP0_RECIPE_MD" ]; then
  STEP0_RECIPE_FLAT="$(tr '\n' ' ' < "$STEP0_RECIPE_MD")"
  expect_true "Step-0 skill text names the probe call verbatim" \
    [ -n "$(printf '%s' "$STEP0_RECIPE_FLAT" | grep -F '`resources_probe` prints `cores=… mem_gb=… disk_free_gb=…`')" ]
  expect_eq "…and no longer tells a reader to derive a budget from it (T22)" \
    "" "$(printf '%s' "$STEP0_RECIPE_FLAT" | grep -oF 'resources_budget')"

  RECIPE_OUT="$(resources_probe)"
  expect_regex "the probe the sentence names prints the three keys it lists, in order" \
    '^cores=[0-9]+ mem_gb=[0-9]+ disk_free_gb=[0-9]+ ' "$RECIPE_OUT"
else
  echo "FAIL: $STEP0_RECIPE_MD is not readable"
fi


section "C — resources_probe reads THIS machine (AC-24; shape and plausibility only)"

P="$(resources_probe)"
expect_regex "probe prints all five keys in order" '^cores=[0-9]+ mem_gb=[0-9]+ disk_free_gb=[0-9]+ load_1m=[0-9]+(\.[0-9]+)? os=(darwin|linux)$'\
  "$P"

P_CORES="$(field "$P" cores)"; P_MEM="$(field "$P" mem_gb)"
P_DISK="$(field "$P" disk_free_gb)"; P_OS="$(field "$P" os)"

expect_true "cores is at least 1"       [ "$P_CORES" -ge 1 ]
expect_true "mem_gb is at least 1"      [ "$P_MEM" -ge 1 ]
expect_true "disk_free_gb is not negative" [ "$P_DISK" -ge 0 ]

case "$(uname -s)" in
  Darwin) expect_eq "os is darwin on this host" "darwin" "$P_OS"
          expect_eq "cores agrees with sysctl hw.ncpu" "$(sysctl -n hw.ncpu)" "$P_CORES"
          expect_eq "mem_gb agrees with sysctl hw.memsize" \
            "$(( $(sysctl -n hw.memsize) / 1073741824 ))" "$P_MEM" ;;
  Linux)  expect_eq "os is linux on this host" "linux" "$P_OS"
          expect_eq "cores agrees with nproc" "$(nproc)" "$P_CORES" ;;
  *)      ok "os arm: host is neither Darwin nor Linux; shape assertions above stand" ;;
esac

PB="$(resources_budget "$P_CORES" "$P_MEM" "$P_DISK")"
expect_regex "probe output feeds resources_budget without editing" '^writers=[0-9]+ suites=[0-9]+ worktrees=[0-9]+ test_jobs=[0-9]+$'\
  "$PB"


section "E — the preflight attestation is version 2 and carries the machine + the budget (AC-25)"

SESSION_A="6c85684c-9588-45a0-bd26-e8c46956c94f"   # fixture-fidelity: SHAPE-ONLY uuid
SESSION_V1="2b7d90aa-51c4-4f8e-9d21-6c0b3ea4517f"  # fixture-fidelity: SHAPE-ONLY uuid

SBX="$TMPROOT/sbx"
mkdir -p "$SBX/home/.claude/projects/proj" "$SBX/repo"
( cd "$SBX/repo" && git init -q . && git config user.email t@e && git config user.name t ) >/dev/null 2>&1
: > "$SBX/home/.claude/projects/proj/$SESSION_A.jsonl"
STATE_REL=".bionic/tmp/preflight-$SESSION_A.state"

run_probe() {  # runs the probe in the sandbox as SESSION_A
  ( cd "$SBX/repo" && \
    HOME="$SBX/home" CLAUDE_CONFIG_DIR="$SBX/home/.claude" \
    ANTHROPIC_API_KEY=fixture-not-a-real-key \
    CLAUDE_CODE_SESSION_ID="$SESSION_A" \
    bash "$PROBE" ) >"$TMPROOT/probe.out" 2>"$TMPROOT/probe.err"
}

run_probe
PRC=$?
expect_true "the probe still exits 0 on a healthy sandbox" [ "$PRC" -eq 0 ]
ATT="$SBX/repo/$STATE_REL"
expect_true "an attestation was written" [ -f "$ATT" ]

att_field() { grep -m1 "^$1=" "$ATT" 2>/dev/null | cut -d= -f2-; }

expect_eq "the attestation declares version 2" "2" "$(att_field version)"
expect_eq "kind is unchanged"      "preflight-attestation" "$(att_field kind)"
expect_eq "session_id is unchanged" "$SESSION_A"           "$(att_field session_id)"

for _k in cores mem_gb disk_free_gb load_1m os; do
  if [ -n "$(att_field "$_k")" ]; then ok "attestation carries $_k"; else no "attestation carries $_k"; fi
done
expect_regex "attestation cores is an integer" '^[0-9]+$' "$(att_field cores)"
expect_regex "attestation mem_gb is an integer" '^[0-9]+$' "$(att_field mem_gb)"
expect_regex "attestation disk_free_gb is an integer" '^[0-9]+$' "$(att_field disk_free_gb)"
expect_regex "attestation load_1m is a number" '^[0-9]+(\.[0-9]+)?$' "$(att_field load_1m)"
expect_regex "attestation os is darwin or linux" '^(darwin|linux)$' "$(att_field os)"

expect_eq "attestation cores match the live probe"  "$P_CORES" "$(att_field cores)"
expect_eq "attestation mem_gb matches the live probe" "$P_MEM"  "$(att_field mem_gb)"

# The budget line has the shape the plan frontmatter's `parallel-budget:` carries, so the walls and doctor read one string.
BUD="$(att_field budget)"
expect_regex "attestation carries a budget line in parallel-budget shape" '^writers=[0-9]+ suites=[0-9]+ worktrees=[0-9]+ test_jobs=[0-9]+ source=probe$'\
  "$BUD"
expect_eq "the recorded budget is what the library derives from the recorded machine" \
  "$(resources_budget "$(att_field cores)" "$(att_field mem_gb)" "$(att_field disk_free_gb)") source=probe" \
  "$BUD"


section "F — the attestation reader accepts version 1 and version 2 (AC-25)"

read_att() { bash "$PROBE" --read "$1" >"$TMPROOT/read.out" 2>"$TMPROOT/read.err"; }

read_att "$ATT"
expect_true "reader accepts the v2 record it just wrote" [ "$?" -eq 0 ]
expect_true "reader echoes the budget line" grep -q "^budget=" "$TMPROOT/read.out"

# A v1 record: the exact field set hooks/preflight-probe.sh wrote before v2.
V1="$TMPROOT/preflight-$SESSION_V1.state"
cat > "$V1" <<EOF
# bionic environment attestation — machine-local, safe to delete
version=1
kind=preflight-attestation
session_id=$SESSION_V1
written_at=1756800000
written_at_iso=2026-09-02T12:00:00Z
repo=/somewhere
git_branch=main
git_head=deadbee
git_dirty=0
credential_source=environment
other_sessions=0
EOF

read_att "$V1"
expect_true "reader still accepts a version 1 record" [ "$?" -eq 0 ]
expect_false "a v1 record carries no budget line" grep -q "^budget=" "$TMPROOT/read.out"

V9="$TMPROOT/preflight-v9.state"
sed 's/^version=1$/version=9/' "$V1" > "$V9"
read_att "$V9"
expect_true "reader refuses an unrecognised version" [ "$?" -ne 0 ]
expect_true "the refusal names the version it saw" grep -q '9' "$TMPROOT/read.err"

V0="$TMPROOT/preflight-v0.state"
grep -v '^version=' "$V1" > "$V0"
read_att "$V0"
expect_true "reader refuses a record with no version line" [ "$?" -ne 0 ]

read_att "$TMPROOT/definitely-absent.state"
expect_true "reader refuses an absent file" [ "$?" -ne 0 ]

# The read mode must be read-only: it may not write, prune, or take an attestation.
BEFORE="$(ls "$SBX/repo/.bionic/tmp" | sort | tr '\n' ' ')"
read_att "$ATT"
AFTER="$(ls "$SBX/repo/.bionic/tmp" | sort | tr '\n' ' ')"
expect_eq "--read changes nothing in the state directory" "$BEFORE" "$AFTER"


section "G — a missing library degrades the attestation to v1, never blocks the probe (fail-open)"

# A machine whose library cannot be read must still take an attestation and dispatch; the honest record is a v1 attestation, not a v2 with empty fields.
DEG="$TMPROOT/degraded"
mkdir -p "$DEG/hooks" "$DEG/scripts/lib"
cp "$PROBE" "$DEG/hooks/preflight-probe.sh"
# Every other lib is present and only resources.sh is missing, as POKER/4 and ADOPT/9 do; without the rest the probe resolves no root or session key and writes no attestation.
cp "$REPO_ROOT/payload/scripts/lib/"*.sh "$DEG/scripts/lib/"
rm -f "$DEG/scripts/lib/resources.sh"
mkdir -p "$DEG/home/.claude/projects/proj" "$DEG/repo"
( cd "$DEG/repo" && git init -q . ) >/dev/null 2>&1
: > "$DEG/home/.claude/projects/proj/$SESSION_A.jsonl"
( cd "$DEG/repo" && \
  HOME="$DEG/home" CLAUDE_CONFIG_DIR="$DEG/home/.claude" \
  ANTHROPIC_API_KEY=fixture-not-a-real-key \
  CLAUDE_CODE_SESSION_ID="$SESSION_A" \
  bash "$DEG/hooks/preflight-probe.sh" ) >"$TMPROOT/deg.out" 2>"$TMPROOT/deg.err"
DRC=$?
expect_true "the probe still exits 0 with the library missing" [ "$DRC" -eq 0 ]
DATT="$DEG/repo/$STATE_REL"
expect_true "an attestation was still written" [ -f "$DATT" ]
expect_eq "the degraded attestation declares version 1" "1" \
  "$(grep -m1 '^version=' "$DATT" 2>/dev/null | cut -d= -f2-)"
expect_false "the degraded attestation carries no budget line" \
  grep -q '^budget=' "$DATT"

# Differential control: resources.sh put back into the same tree under the same session id (same DATT path) flips the v1 record, so v1 was caused by the missing library.
cp "$REPO_ROOT/payload/scripts/lib/resources.sh" "$DEG/scripts/lib/resources.sh"
( cd "$DEG/repo" && \
  HOME="$DEG/home" CLAUDE_CONFIG_DIR="$DEG/home/.claude" \
  ANTHROPIC_API_KEY=fixture-not-a-real-key \
  CLAUDE_CODE_SESSION_ID="$SESSION_A" \
  bash "$DEG/hooks/preflight-probe.sh" ) >"$TMPROOT/undeg.out" 2>"$TMPROOT/undeg.err"
URC=$?
expect_true "the probe still exits 0 with the library restored" [ "$URC" -eq 0 ]
expect_eq "restoring resources.sh flips the same attestation to version 2" "2" \
  "$(grep -m1 '^version=' "$DATT" 2>/dev/null | cut -d= -f2-)"
expect_true "the restored attestation carries a budget line" \
  grep -q '^budget=' "$DATT"


section "H — the free % and swap % sensors, behind env pins (AC-13)"
pcts() { printf 'free_pct=%s swap_pct=%s' "$(_res_free_pct)" "$(_res_swap_pct)"; }   # the two sensors pressure_sample reads

# The two stubs reproduce this machine's raw output verbatim: `memory_pressure` ends in `System-wide memory free percentage: 44%` after a stats block of varying shape,
# and `sysctl vm.swapusage` reports total = 3072.00M used = 2132.44M (69 %), so the parse is pinned against the real surface.
STUBS="$TMPROOT/stubs"
mkdir -p "$STUBS"

cat > "$STUBS/memory_pressure" <<'STUB'
#!/bin/bash
cat <<'OUT'
The system has 8589934592 (524288 pages with a page size of 16384).

Stats:
Pages free: 5837
Pages purgeable: 1929
Pages purged: 3520941

Swap I/O:
Swapins: 616876
Swapouts: 910136

Page Q counts:
Pages active: 107807
Pages inactive: 105366
Pages speculative: 2097
Pages throttled: 0
Pages wired down: 117511

Compressor Stats:
Pages used by compressor: 153455

File I/O:
Pageins: 13004722
Pageouts: 394999

System-wide memory free percentage: 44%
OUT
STUB

cat > "$STUBS/sysctl" <<'STUB'
#!/bin/bash
case "$*" in
  "vm.swapusage")    echo "vm.swapusage: total = 3072.00M  used = 2132.44M  free = 939.56M  (encrypted)" ;;
  "-n vm.swapusage") echo "total = 3072.00M  used = 2132.44M  free = 939.56M  (encrypted)" ;;
  "-n vm.loadavg")   echo "{ 1.60 1.20 1.10 }" ;;
  "-n hw.ncpu")      echo "8" ;;
  "-n hw.memsize")   echo "8589934592" ;;
  *) exit 1 ;;
esac
STUB

# Swap configured but empty: the divide-by-total guard.
cat > "$STUBS/sysctl-noswap" <<'STUB'
#!/bin/bash
case "$*" in
  "vm.swapusage")    echo "vm.swapusage: total = 0.00M  used = 0.00M  free = 0.00M  (encrypted)" ;;
  *) exit 1 ;;
esac
STUB

# A sensor that is not there.
cat > "$STUBS/memory_pressure-broken" <<'STUB'
#!/bin/bash
exit 1
STUB
chmod +x "$STUBS/memory_pressure" "$STUBS/sysctl" "$STUBS/sysctl-noswap" "$STUBS/memory_pressure-broken"

R="$(BIONIC_PROBE_FREE_PCT=44 BIONIC_PROBE_SWAP_PCT=69 pcts)"
expect_eq "BIONIC_PROBE_FREE_PCT pins the free percentage" "44" "$(field "$R" free_pct)"
expect_eq "BIONIC_PROBE_SWAP_PCT pins the swap percentage" "69" "$(field "$R" swap_pct)"

if [ "$(uname -s 2>/dev/null)" = "Darwin" ]; then
  RS="$(PATH="$STUBS:$PATH" pcts)"
  expect_eq "Darwin: memory_pressure's LAST line gives free_pct 44" "44" "$(field "$RS" free_pct)"
  expect_eq "Darwin: sysctl vm.swapusage used/total gives swap_pct 69" "69" "$(field "$RS" swap_pct)"
  expect_eq "Darwin: the stats block above the percentage line does not confuse the parse" \
    "free_pct=44 swap_pct=69" "$RS"

  # Synthetic: a `memory_pressure` whose stats block carries an earlier line matching the same phrase; the last match wins.
  mkdir -p "$TMPROOT/stub-double"
  cat > "$TMPROOT/stub-double/memory_pressure" <<'STUB'
#!/bin/bash
cat <<'OUT'
The system has 8589934592 (524288 pages with a page size of 16384).

Historic:
System-wide memory free percentage: 99%

Stats:
Pages free: 5837

System-wide memory free percentage: 44%
OUT
STUB
  cp "$STUBS/sysctl" "$TMPROOT/stub-double/sysctl"
  chmod +x "$TMPROOT/stub-double/memory_pressure" "$TMPROOT/stub-double/sysctl"
  RD="$(PATH="$TMPROOT/stub-double:$PATH" pcts)"
  expect_eq "Darwin: the LAST matching percentage line is the reading" "44" "$(field "$RD" free_pct)"

  RP="$(PATH="$STUBS:$PATH" BIONIC_PROBE_FREE_PCT=7 BIONIC_PROBE_SWAP_PCT=91 pcts)"
  expect_eq "Darwin: the free-% pin overrides the live sensor" "7"  "$(field "$RP" free_pct)"
  expect_eq "Darwin: the swap-% pin overrides the live sensor" "91" "$(field "$RP" swap_pct)"

  mkdir -p "$TMPROOT/stub-noswap"
  cp "$STUBS/sysctl-noswap" "$TMPROOT/stub-noswap/sysctl"
  cp "$STUBS/memory_pressure" "$TMPROOT/stub-noswap/memory_pressure"
  chmod +x "$TMPROOT/stub-noswap/sysctl" "$TMPROOT/stub-noswap/memory_pressure"
  RZ="$(PATH="$TMPROOT/stub-noswap:$PATH" pcts)"
  expect_eq "Darwin: a zero swap total reads 0 %, never a divide fault" "0" "$(field "$RZ" swap_pct)"
  expect_eq "Darwin: the free-% read still lands beside the zero swap" "44" "$(field "$RZ" free_pct)"

  mkdir -p "$TMPROOT/stub-broken"
  cp "$STUBS/memory_pressure-broken" "$TMPROOT/stub-broken/memory_pressure"
  cp "$STUBS/sysctl" "$TMPROOT/stub-broken/sysctl"
  chmod +x "$TMPROOT/stub-broken/memory_pressure" "$TMPROOT/stub-broken/sysctl"
  RB="$(PATH="$TMPROOT/stub-broken:$PATH" pcts)"
  expect_eq "Darwin: an unreadable free-% sensor reads -1"        "-1" "$(field "$RB" free_pct)"
  expect_eq "Darwin: the readable swap sensor beside it still answers" "69" "$(field "$RB" swap_pct)"
else
  RL="$(pcts)"
  expect_regex "non-Darwin: free_pct is a percentage or the -1 degrade" \
    '^(-1|100|[0-9]{1,2})$' "$(field "$RL" free_pct)"
  expect_regex "non-Darwin: swap_pct is a percentage or the -1 degrade" \
    '^(-1|100|[0-9]{1,2})$' "$(field "$RL" swap_pct)"
fi

# The live machine, no stubs and no pins: shape and range only.
R_LIVE_PCT="$(pcts)"
expect_regex "the live sensors read both percentages in range" '^free_pct=(-1|100|[0-9]{1,2}) swap_pct=(-1|100|[0-9]{1,2})$'\
  "$R_LIVE_PCT"


section "J — pressure_sample appends one line and prunes to the window (AC-16)"

RING="$TMPROOT/ring/pressure.ring"
sample() {  # <epoch> [<cores>]
  BIONIC_PRESSURE_RING="$RING" BIONIC_NOW_EPOCH="$1" \
  BIONIC_PROBE_FREE_PCT=44 BIONIC_PROBE_SWAP_PCT=69 BIONIC_PROBE_LOAD_1M=1.6 \
    pressure_sample "${2:-8}"
}

expect_eq "PRESSURE_WINDOW_S is the five-minute smoothing window" "300" "${PRESSURE_WINDOW_S:-unset}"

sample 1000 >/dev/null 2>&1
expect_true "the first sample creates the ring and its parent directory" [ -f "$RING" ]
expect_regex "the line is epoch|free|swap|load|cores" \
  '^1000\|44\|69\|1\.6\|8$' "$(head -1 "$RING")"

sample 1001 >/dev/null 2>&1
sample 1002 >/dev/null 2>&1
expect_eq "the samples are kept oldest first" "1000 1001 1002" \
  "$(cut -d'|' -f1 < "$RING" | tr '\n' ' ' | sed 's/ $//')"

# The window is a read-side rule: `_pressure_window_lines` is the one owner of it, and both the reader and the prune call it; the file may carry more, and is rewritten only past PRESSURE_RING_MAX_LINES (§J.2).
window_ts() {  # <ring> <now> -> the in-window timestamps, space separated
  _pressure_window_lines "$1" "$2" | cut -d'|' -f1 | tr '\n' ' ' | sed 's/ $//'
}

sample 1402 >/dev/null 2>&1
expect_eq "and the window a consumer reads holds only the new one" "1402" \
  "$(window_ts "$RING" 1402)"

# The boundary: exactly PRESSURE_WINDOW_S old is still in the window.
rm -f "$RING"
sample 2000 >/dev/null 2>&1
sample 2300 >/dev/null 2>&1
expect_eq "a sample exactly 300 s old is inside the window" "2000 2300" \
  "$(window_ts "$RING" 2300)"
sample 2301 >/dev/null 2>&1
expect_eq "at 301 s it drops out of the window" "2300 2301" "$(window_ts "$RING" 2301)"

printf 'not-a-sample\n' >> "$RING"
expect_eq "a malformed line is not a sample and never enters the window" "2300 2301" \
  "$(window_ts "$RING" 2301)"

# §J.2 — the prune fires only above PRESSURE_RING_MAX_LINES: 600 stale lines plus three inside the window are planted.
expect_eq "PRESSURE_RING_MAX_LINES is the rewrite threshold, not the window" \
  "512" "${PRESSURE_RING_MAX_LINES:-unset}"

PRING="$TMPROOT/ring-prune/pressure.ring"
mkdir -p "$(dirname "$PRING")"
: > "$PRING"
pi=1; while [ $pi -le 600 ]; do printf '1000|44|69|1.6|8\n' >> "$PRING"; pi=$((pi + 1)); done
printf '9000|44|69|1.6|8\n9100|20|69|1.6|8\n9200|44|69|1.6|8\n' >> "$PRING"
expect_eq "the planted ring is over the threshold" "603" "$(wc -l < "$PRING" | tr -d ' ')"

BIONIC_PRESSURE_RING="$PRING" BIONIC_NOW_EPOCH=9300 \
  BIONIC_PROBE_FREE_PCT=44 BIONIC_PROBE_SWAP_PCT=69 BIONIC_PROBE_LOAD_1M=1.6 \
  pressure_sample 8 >/dev/null 2>&1

expect_eq "over the threshold the prune fires and drops the stale lines" "4" \
  "$(wc -l < "$PRING" | tr -d ' ')"
expect_eq "the prune keeps EVERY line inside the 300 s window, and the new one" \
  "9000 9100 9200 9300" "$(cut -d'|' -f1 < "$PRING" | tr '\n' ' ' | sed 's/ $//')"
expect_eq "and it leaves no temp file behind in the ring's directory" "0" \
  "$(find "$(dirname "$PRING")" -name 'pressure.ring.prune.*' | grep -c .)"

# §J.3 — concurrency: `${ring}.tmp.$$` is the parent shell's pid, so concurrent background samplers shared one temp path (12 samplers left 0 lines).
CRING="$TMPROOT/ring-conc/pressure.ring"
mkdir -p "$(dirname "$CRING")"
: > "$CRING"
ci=1; while [ $ci -le 12 ]; do
  ( BIONIC_PRESSURE_RING="$CRING" BIONIC_NOW_EPOCH=$((7000 + ci)) \
    BIONIC_PROBE_FREE_PCT=44 BIONIC_PROBE_SWAP_PCT=69 BIONIC_PROBE_LOAD_1M=1.6 \
    pressure_sample 8 >/dev/null 2>&1 ) &
  ci=$((ci + 1))
done
wait
expect_eq "12 concurrent samplers as subshells of ONE shell leave 12 lines" "12" \
  "$(wc -l < "$CRING" | tr -d ' ')"

PRING2="$TMPROOT/ring-conc2/pressure.ring"
mkdir -p "$(dirname "$PRING2")"
: > "$PRING2"
pj=1; while [ $pj -le 12 ]; do
  BIONIC_PRESSURE_RING="$PRING2" BIONIC_NOW_EPOCH=$((7000 + pj)) \
  BIONIC_PROBE_FREE_PCT=44 BIONIC_PROBE_SWAP_PCT=69 BIONIC_PROBE_LOAD_1M=1.6 \
    bash -c '. "$1"; pressure_sample 8' _ "$LIB" >/dev/null 2>&1 &
  pj=$((pj + 1))
done
wait
expect_eq "12 samplers in 12 SEPARATE processes leave 12 lines" "12" \
  "$(wc -l < "$PRING2" | tr -d ' ')"

# §J.4 — `>` follows a symlink and truncates its target, and the old temp name was predictable; nothing writes it now.
SRING="$TMPROOT/ring-sym/pressure.ring"
mkdir -p "$(dirname "$SRING")"
: > "$SRING"
printf 'PRECIOUS\n' > "$TMPROOT/ring-sym/victim.txt"
( BIONIC_PRESSURE_RING="$SRING" BIONIC_NOW_EPOCH=8000 \
  BIONIC_PROBE_FREE_PCT=44 BIONIC_PROBE_SWAP_PCT=69 BIONIC_PROBE_LOAD_1M=1.6 \
  bash -c '
    . "$1"
    ln -sfn "$2" "${BIONIC_PRESSURE_RING}.tmp.$$"
    pressure_sample 8
  ' _ "$LIB" "$TMPROOT/ring-sym/victim.txt" ) >/dev/null 2>&1
expect_eq "a symlink pre-planted at the old temp path is not followed" "PRECIOUS" \
  "$(cat "$TMPROOT/ring-sym/victim.txt")"
expect_eq "and the sample still landed on the ring" "1" \
  "$(wc -l < "$SRING" | tr -d ' ')"

RHOME="$TMPROOT/ringhome"
mkdir -p "$RHOME"
( unset BIONIC_PRESSURE_RING
  CLAUDE_CONFIG_DIR="$RHOME/cfg" BIONIC_NOW_EPOCH=3000 BIONIC_PROBE_FREE_PCT=44 \
  BIONIC_PROBE_SWAP_PCT=69 BIONIC_PROBE_LOAD_1M=1.6 pressure_sample 8 ) >/dev/null 2>&1
expect_true "with no override the ring lands under CLAUDE_CONFIG_DIR/bionic/pressure.ring" \
  [ -f "$RHOME/cfg/bionic/pressure.ring" ]
( unset BIONIC_PRESSURE_RING CLAUDE_CONFIG_DIR
  HOME="$RHOME/hm" BIONIC_NOW_EPOCH=3000 BIONIC_PROBE_FREE_PCT=44 \
  BIONIC_PROBE_SWAP_PCT=69 BIONIC_PROBE_LOAD_1M=1.6 pressure_sample 8 ) >/dev/null 2>&1
expect_true "and with no config dir either, under \$HOME/.claude/bionic/pressure.ring" \
  [ -f "$RHOME/hm/.claude/bionic/pressure.ring" ]

RA="$TMPROOT/ring-a/pressure.ring"
RB="$TMPROOT/ring-b/pressure.ring"
BIONIC_PRESSURE_RING="$RA" BIONIC_NOW_EPOCH=4000 BIONIC_PROBE_FREE_PCT=44 \
  BIONIC_PROBE_SWAP_PCT=69 BIONIC_PROBE_LOAD_1M=1.6 pressure_sample 8 >/dev/null 2>&1
BIONIC_PRESSURE_RING="$RB" BIONIC_NOW_EPOCH=4000 BIONIC_PROBE_FREE_PCT=10 \
  BIONIC_PROBE_SWAP_PCT=50 BIONIC_PROBE_LOAD_1M=1.0 pressure_sample 8 >/dev/null 2>&1
expect_eq "two ring paths hold their own samples — A" "4000|44|69|1.6|8" "$(cat "$RA")"
expect_eq "two ring paths hold their own samples — B" "4000|10|50|1.0|8" "$(cat "$RB")"

mkdir -p "$TMPROOT/root-one" "$TMPROOT/root-two"
RSHARED="$TMPROOT/ring-shared/pressure.ring"
( cd "$TMPROOT/root-one" && BIONIC_PRESSURE_RING="$RSHARED" BIONIC_NOW_EPOCH=5000 \
    BIONIC_PROBE_FREE_PCT=44 BIONIC_PROBE_SWAP_PCT=69 BIONIC_PROBE_LOAD_1M=1.6 \
    pressure_sample 8 ) >/dev/null 2>&1
( cd "$TMPROOT/root-two" && BIONIC_PRESSURE_RING="$RSHARED" BIONIC_NOW_EPOCH=5001 \
    BIONIC_PROBE_FREE_PCT=44 BIONIC_PROBE_SWAP_PCT=69 BIONIC_PROBE_LOAD_1M=1.6 \
    pressure_sample 8 ) >/dev/null 2>&1


finish
