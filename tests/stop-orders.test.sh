#!/bin/bash
# Tests for hooks/stop-orders.sh: the human's stop order, and the batch stand-down.
# Hermetic: every run is in a mktemp'd repo with its own roster, sweeper ledger and session key.
# Fixture fidelity: roster rows copy hooks/dispatch-preflight.sh's `ROW=` line field for field; the ack ledger is written
# by the real `session-sweeper.sh ack` verb; session ids, agent ids and artifact contents are synthesized.
# Usage: bash tests/stop-orders.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/live-answer.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/swept-marker.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
. "$(dirname "$0")/lib/run-log.sh"

HERE="${BIONIC_HOOKS_DIR}"
ORDERS="$HERE/stop-orders.sh"
SWEEPER="$HERE/session-sweeper.sh"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/stop-orders-test.XXXXXX")" && pwd)"
RU_ALL=""; trap 'kill $RU_ALL 2>/dev/null; rm -rf "$SANDBOX"' EXIT
# The machine is pinned and the store of test runs is the sandbox's: the tick and `stopped` read both.
export BIONIC_GATE_DIR="$SANDBOX/gate" BIONIC_GATE_POLL=0.1 BIONIC_PRESSURE_RING="$SANDBOX/ring" BIONIC_PROBE_FREE_MB=8192 BIONIC_PROBE_LOAD_1M=1.0 \
  BIONIC_PROBE_FREE_PCT=60 BIONIC_PROBE_SWAP_PCT=0 BIONIC_PROBE_CORES=8 BIONIC_PROBE_USED_PCT=30 BIONIC_PROBE_BUSY_CORES=1.0 BIONIC_PROBE_BUSY_CORES_5M=1.0
mkdir -p "$BIONIC_GATE_DIR/requests"

# The name a transcript is filed under is detect.sh `project_slug`'s over the PHYSICAL path: the sandbox is a logical
# path (macOS /var is /private/var), and a copy of the rule over it would name a directory own_transcript does not ask first.
so_slug() { bash -c '. "$1/detect.sh" >/dev/null 2>&1; project_slug "$2"' _ "$HERE/../payload/scripts/lib" "$1" 2>/dev/null; }  # <path>

SID="6c85684c-9588-45a0-bd26-e8c46956c94f"

make_repo() {  # <name> -> repo path
  local repo="$SANDBOX/$1"
  mkdir -p "$repo/.bionic/tmp" "$repo/.bionic/docs/record"
  git -C "$repo" init -q 2>/dev/null
# The initial branch is named here: `land` refuses a protected branch, so a branch inherited from init.defaultBranch would vary by machine.
  git -C "$repo" symbolic-ref HEAD refs/heads/wave/fixture 2>/dev/null
  printf '%s\n' "$repo"
}

# Not named `roster_row`: that is the production writer (payload/scripts/lib/roster.sh), and a private copy would shadow it.
so_roster_row() {  # <repo> <name> <deliverable> [waiver] [teammate-id] [claims] [progress] [cadence] [done marker] [role]
  local repo="$1" name="$2" deliv="$3" waiver="${4:-}" tmid="${5:-}" claims="${6:-}"
  local progress="${7:-}" cadence="${8:-}" dmark="${9:-}"
  local f="$repo/.bionic/tmp/roster-$SID.state"
  [ -f "$f" ] || roster_header > "$f"
  roster_row_fixture status=confirmed session="$SID" name="$name" agent_id= \
    launched_at=2026-08-05T00:00:00Z deliverable="$deliv" claims="$claims" \
    waiver="$waiver" teammate_id="$tmid" progress="$progress" cadence="$cadence" \
    ${dmark:+"done=$dmark"} ${10:+"subagent_type=${10}"} >> "$f"
  return 0
}

# MET is a landed deliverable and a completion signal after the launch; a row meant to read MET gets its Done marker.
so_said() {  # <repo> <name> -> the marker path, the marker written
  mkdir -p "$1/.bionic/tmp"; : > "$1/.bionic/tmp/$2.done"; printf '%s/.bionic/tmp/%s.done' "$1" "$2"
}

so_mark() {  # <repo> <name> <landed commit> — the name's roster line marked landed
  bash -c '. "$1" && roster_mark_landed "$2" "$3" "$4" 2026-10-07T03:30:00Z' _ \
    "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/roster.sh" "$1/.bionic/tmp/roster-$SID.state" "$2" "$3"
}

# standdown lands a tree onto the bound plan's `working-branch:` only, so a fixture expecting a LANDED line binds the
# session to a plan naming its checkout's branch.
so_bind_plan() {  # <repo> <working-branch> -> echoes the plan path
  local repo="$1" wb="$2" p
  p="$repo/.bionic/docs/plans/epic-x/wave-x.plan.md"
  mkdir -p "${p%/*}" "$repo/.bionic/tmp" "$repo/.bionic/docs/record/wave-x"
  printf -- '---\ncanonical_sdlc_version: 15\nworking-branch: %s\n---\n# fixture plan\n' "$wb" > "$p"
  printf 'run/v1|ev=step|n=4|at=2026-09-23T00:00:00Z\n' >> "$(run_log "$p")"
  printf 'plan=%s\nengaged_at=2026-09-23T00:00:00Z\n' "$p" > "$repo/.bionic/tmp/engaged-$SID.state"
  printf '%s\n' "$p"
}

OUT=""; ERR=""; ST=0
run_orders() {  # <repo> <args…>
  local repo="$1"; shift
  OUT=$( cd "$repo" && CLAUDE_CODE_SESSION_ID="$SID" bash "$ORDERS" "$@" 2>"$SANDBOX/.err" ); ST=$?
  ERR=$(cat "$SANDBOX/.err")
  return 0
}

section "Section 1: usage, session key, hostile paths"

R1="$(make_repo usage)"

run_orders "$R1"
expect_status "no verb: usage error" 2 "$ST"
run_orders "$R1" nonsense
expect_status "unknown verb: usage error" 2 "$ST"
run_orders "$R1" order
expect_status "order with no target: usage error" 2 "$ST"
run_orders "$R1" order --at 12345
run_orders "$R1" order agent --at notanumber
expect_status "--at takes epoch seconds" 2 "$ST"
run_orders "$R1" standdown extra
expect_status "standdown takes no arguments" 2 "$ST"

ST=0
OUT=$( cd "$R1" && env -u CLAUDE_CODE_SESSION_ID bash "$ORDERS" order someone 2>&1 ); ST=$?
expect_status "no session key: exit 3, nothing read or written" 3 "$ST"

R2="$(make_repo hostile)"
ln -s /tmp/elsewhere.state "$R2/.bionic/tmp/stop-orders-$SID.state"
run_orders "$R2" order someone
expect_status "a symlinked orders file is REFUSED" 2 "$ST"

section "Section 2: the order verb records, reports, and never refuses (R3)"

R3="$(make_repo ordering)"
so_roster_row "$R3" "unlanded" ".bionic/docs/record/unlanded.md"

run_orders "$R3" order unlanded
expect_status "an order over an UNMET contract is recorded, not refused" 0 "$ST"

ORDERS_FILE="$R3/.bionic/tmp/stop-orders-$SID.state"
if grep -q "^stop-order/v1|.*|target=unlanded$" "$ORDERS_FILE"; then
  ok "the record is on disk, schema-versioned and key-addressed"
else
  no "the record is on disk, schema-versioned and key-addressed" "$(cat "$ORDERS_FILE" 2>&1)"
fi

echo landed > "$R3/.bionic/docs/record/landed.md"
so_roster_row "$R3" "landed" ".bionic/docs/record/landed.md"
run_orders "$R3" order landed
expect_status "an order over a MET contract is recorded too" 0 "$ST"

run_orders "$R3" order ghost
expect_status "an order for an unknown name is still recorded" 0 "$ST"

R3B="$(make_repo order-by)"
so_roster_row "$R3B" "attributed" ".bionic/docs/record/attributed.md"
ORDERS_FILE_B="$R3B/.bionic/tmp/stop-orders-$SID.state"

run_orders "$R3B" order attributed
expect_status "an order with no --by is recorded" 0 "$ST"
expect_contains "…and is attributed to a human, which is what an unattributed order is" \
  "|by=human|target=attributed" "$(cat "$ORDERS_FILE_B" 2>/dev/null)"

run_orders "$R3B" order patrolled --by patrol
expect_status "an order the Patrol places is recorded" 0 "$ST"
expect_contains "…and says so on the line the stop gate reads" \
  "|by=patrol|target=patrolled" "$(cat "$ORDERS_FILE_B" 2>/dev/null)"

run_orders "$R3B" order explicit --by human
expect_status "an explicitly human order is recorded" 0 "$ST"
expect_contains "…and reads exactly as the default does" \
  "|by=human|target=explicit" "$(cat "$ORDERS_FILE_B" 2>/dev/null)"

run_orders "$R3B" order someone --by nobody
expect_status "--by takes human or patrol, and refuses anything else" 2 "$ST"
run_orders "$R3B" order someone --by
expect_status "--by with no value is a usage error" 2 "$ST"
expect_absent "…and a refused order writes nothing" "target=someone" \
  "$(cat "$ORDERS_FILE_B" 2>/dev/null)"

run_orders "$R3B" order --by patrol
expect_status "the target still comes first, before any option" 2 "$ST"

run_orders "$R3B" order both --at 1788000000 --by patrol
expect_status "--at and --by compose" 0 "$ST"
expect_contains "…and both land on the one line" "|epoch=1788000000|" \
  "$(grep -F "|target=both" "$ORDERS_FILE_B" 2>/dev/null)"
expect_contains "…in the order the reader parses" "|by=patrol|target=both" \
  "$(cat "$ORDERS_FILE_B" 2>/dev/null)"

section "Section 3: standdown — the batch, and what it leaves alone (AC-11, R8)"

R4="$(make_repo standdown)"

echo a > "$R4/.bionic/docs/record/a.md"
echo b > "$R4/.bionic/docs/record/b.md"
so_roster_row "$R4" "met-one" ".bionic/docs/record/a.md" "" "met-one@session-6c85684c" "" "" "" "" bionic:critic
so_roster_row "$R4" "met-two" ".bionic/docs/record/b.md" "" "met-two@session-6c85684c" "" "" "" "" bionic:critic
so_roster_row "$R4" "waived-one" "" "produces nothing durable" "waived-one@session-6c85684c"
so_roster_row "$R4" "acked-one" ".bionic/docs/record/never.md" "" "acked-one@session-6c85684c"
( cd "$R4" && CLAUDE_CODE_SESSION_ID="$SID" bash "$SWEEPER" ack acked-one ) >/dev/null 2>&1

so_roster_row "$R4" "unmet-one" ".bionic/docs/record/missing.md" "" "unmet-one@session-6c85684c"
so_roster_row "$R4" "live-one" ".bionic/docs/record/missing2.md" "" "live-one@session-6c85684c" \
  "stop-orders.test.sh"

run_orders "$R4" standdown
expect_status "standdown reports and exits clean" 0 "$ST"
STANDDOWN_BLOCK=$(printf '%s\n' "$OUT" | sed -n '/STAND DOWN/,/LEFT ALONE/p')
expect_contains "the MET row is in the batch" "met-one" "$STANDDOWN_BLOCK"
expect_contains "…and so is the second" "met-two" "$STANDDOWN_BLOCK"
expect_contains "the WAIVED row is in the batch" "waived-one" "$STANDDOWN_BLOCK"
expect_contains "the ACKED row is in the batch though its artifact never landed" \
  "acked-one" "$STANDDOWN_BLOCK"
expect_contains "…each addressed the way the stop primitive takes it" \
  "met-one@session-6c85684c" "$STANDDOWN_BLOCK"

expect_absent "the UNMET row is NOT in the stand-down batch" "unmet-one" "$STANDDOWN_BLOCK"
expect_absent "the STILL-LIVE row is NOT in the stand-down batch" "live-one" "$STANDDOWN_BLOCK"
LEFT_BLOCK=$(printf '%s\n' "$OUT" | sed -n '/LEFT ALONE/,$p')
expect_contains "…the UNMET row is named as left alone" "unmet-one" "$LEFT_BLOCK"
expect_contains "…the STILL-LIVE row is named as left alone" "live-one" "$LEFT_BLOCK"

R5="$(make_repo vacuous)"
so_roster_row "$R5" "declares-nothing" ""
run_orders "$R5" standdown
expect_status "a contract-less roster still answers" 0 "$ST"
STANDDOWN_BLOCK=$(printf '%s\n' "$OUT" | sed -n '/STAND DOWN/,/LEFT ALONE/p')
expect_absent "a vacuous MET is not a landing: not in the batch" "declares-nothing" "$STANDDOWN_BLOCK"
( cd "$R5" && CLAUDE_CODE_SESSION_ID="$SID" bash "$SWEEPER" ack declares-nothing ) >/dev/null 2>&1
run_orders "$R5" standdown
expect_contains "…and the ack is what puts it in the batch" "1 row(s) are done (0 landed)" "$OUT"

R5B="$(make_repo advanced)"
echo landed > "$R5B/.bionic/docs/record/advanced.md"
so_roster_row "$R5B" "advancing" "" "" "stale-address@session-6c85684c"
so_roster_row "$R5B" "advancing" ".bionic/docs/record/advanced.md" "" "live-address@session-6c85684c" "" "" "" "" bionic:critic
run_orders "$R5B" standdown
expect_status "a roster carrying two rows for one name still answers" 0 "$ST"
STANDDOWN_BLOCK=$(printf '%s\n' "$OUT" | sed -n '/STAND DOWN/,/LEFT ALONE/p')
expect_contains "the LATER row is the contract: the batch addresses it by that row" \
  "live-address@session-6c85684c" "$STANDDOWN_BLOCK"
expect_absent "…and never by the superseded row's address" "stale-address@session-6c85684c" "$OUT"
expect_contains "…counted once, not twice" "1 row(s) are done (0 landed)" "$OUT"

R5C="$(make_repo met-not-landed)"
echo m > "$R5C/.bionic/docs/record/m.md"
echo w > "$R5C/.bionic/docs/record/w.md"
so_roster_row "$R5C" "w-marked" ".bionic/docs/record/w.md" "" "w-marked@session-6c85684c"
so_mark "$R5C" w-marked 1111111111111111111111111111111111111111
so_roster_row "$R5C" "w-met" ".bionic/docs/record/m.md" "" "w-met@session-6c85684c"
run_orders "$R5C" standdown
expect_contains "a marked writer is landed; a MET writer with no mark is only done" "1 row(s) are done (1 landed)" "$OUT"
expect_contains "…and the MET writer waits under LEFT ALONE as met, not landed" "w-met   (met, not landed" \
  "$(printf '%s\n' "$OUT" | sed -n '/LEFT ALONE/,$p')"

R6="$(make_repo emptyroster)"
run_orders "$R6" standdown
expect_status "an empty roster answers cleanly" 0 "$ST"

section "Section 3b: standdown on an ADOPTED WAIVED row survives /clear (S17, AC-12)"
R3B="$(make_repo adopted-waived)"
mkdir -p "$R3B/.bionic/docs/record"
ADOPT3B_PRED="9f1e2d3c-4b5a-6978-8899-aabbccddeeff"
ADOPT3B_ID="aadoptedwaived00000000000000000"
ADOPT3B_ROSTER="$R3B/.bionic/tmp/roster-$ADOPT3B_PRED.state"
roster_header > "$ADOPT3B_ROSTER"
roster_row_fixture status=identified session="$ADOPT3B_PRED" name=adopted-waived-row \
  agent_id="$ADOPT3B_ID" launched_at=2026-08-05T00:00:00Z cadence='10 minutes' \
  waiver='probe only — a throwaway read-only agent for the standdown/adopt walk' \
  tool_use_id=toolu_01S17FIX >> "$ADOPT3B_ROSTER"

: > "$R3B/.bionic/tmp/engaged-$SID.state"
( cd "$R3B" && CLAUDE_CODE_SESSION_ID="$SID" bash "$HERE/session-poker.sh" adopt ) >/dev/null 2>&1

run_orders "$R3B" standdown
expect_status "standdown over a freshly-adopted roster reports and exits clean" 0 "$ST"
SD3B_BLOCK=$(printf '%s\n' "$OUT" | sed -n '/STAND DOWN/,/LEFT ALONE/p')
expect_contains "the adopted row is in the stand-down batch" \
  "adopted-waived-row" "$SD3B_BLOCK"
expect_contains "…because its CARRIED waiver, not an ack or a fresh MET" \
  "waived — adopted-waived-row" "$SD3B_BLOCK"

section "Section 4: the pinned root — a worktree cwd answers for the MAIN repository (6-axis A-1)"
# From a worktree cwd `git rev-parse --show-toplevel` answers the worktree root, so a roster at the main root must still be found.

R7="$(make_repo worktree)"
echo seed > "$R7/README.md"
git -C "$R7" add README.md >/dev/null 2>&1
git -C "$R7" commit -qm seed >/dev/null 2>&1
so_roster_row "$R7" "live-worker" ".bionic/docs/record/never.md" "" "live-worker@session-6c85684c"

R7WT="$SANDBOX/worktree-wt"
git -C "$R7" worktree add -q -b w-r3-wt "$R7WT" >/dev/null 2>&1

run_orders "$R7" standdown
expect_status "from the main repo root, standdown sees the true roster" 0 "$ST"
expect_contains "…and leaves the open row alone (not a landing)" "live-worker" "$OUT"

run_orders "$R7WT" standdown
expect_status "from the WORKTREE cwd, the SAME session's standdown still reads the true roster" 0 "$ST"
expect_contains "…still names the open row through the worktree cwd" "live-worker" "$OUT"

git -C "$R7" worktree remove --force "$R7WT" >/dev/null 2>&1

section "Section 6: standdown LANDS NOTHING; a row is stoppable by its roster mark (wave-28 T6; REQ-3, D7)"
# A row lands through `ready`, which marks its roster line `landed=<40-hex> landed_at=<ISO-UTC>`; standdown merges nothing,
# removes nothing and moves no ref, and a row carrying the mark is stoppable whatever its deliverable says. A row named
# `<x>` (or `W-<X>`) holds `.worktrees/<x>`.

R8="$(make_repo standdown-lands-nothing)"
echo seed > "$R8/README.md"
git -C "$R8" add README.md >/dev/null 2>&1
git -C "$R8" commit -qm seed >/dev/null 2>&1
for t in land-a land-b mark-c; do
  git -C "$R8" worktree add -q -b "$t" "$R8/.worktrees/$t" >/dev/null 2>&1
  echo "$t" > "$R8/.worktrees/$t/$t.txt"
  git -C "$R8/.worktrees/$t" add -A >/dev/null 2>&1
  git -C "$R8/.worktrees/$t" commit -qm "$t work" >/dev/null 2>&1
done
git -C "$R8" worktree add -q -b still-working "$R8/.worktrees/still-working" >/dev/null 2>&1
echo working > "$R8/.worktrees/still-working/wip.txt"
git -C "$R8/.worktrees/still-working" add -A >/dev/null 2>&1
git -C "$R8/.worktrees/still-working" commit -qm "wip" >/dev/null 2>&1
for n in land-a land-b; do
  echo "$n" > "$R8/.bionic/docs/record/$n.md"
  so_roster_row "$R8" "$n" ".bionic/docs/record/$n.md" "" "$n@session-6c85684c" "" "" "" "" bionic:critic
done
so_roster_row "$R8" "still-working" ".bionic/docs/record/nothing.md" "" "still-working@session-6c85684c"
so_roster_row "$R8" "mark-c" ".bionic/docs/record/never.md" "" "mark-c@session-6c85684c"
R8_MC="$(git -C "$R8" rev-parse mark-c)"
so_mark "$R8" mark-c "$R8_MC"
so_bind_plan "$R8" wave/fixture >/dev/null
R8_REFS0="$(git -C "$R8" for-each-ref --format='%(refname) %(objectname)')"

run_orders "$R8" standdown
expect_status "standdown with trees exits clean" 0 "$ST"
expect_contains "the discharged rows are listed to stop (precondition: land-a is READY)" \
  "land-a@session-6c85684c   (met — land-a)" "$OUT"
expect_contains "a row carrying the roster mark is stoppable by it, though its deliverable is absent" \
  "mark-c@session-6c85684c   (landed ${R8_MC:0:12} — mark-c)" "$OUT"
expect_absent "no tree is landed: no LANDED line" "LANDED branch=" "$OUT"
expect_eq "no ref moved: nothing merged, nothing deleted" "$R8_REFS0" \
  "$(git -C "$R8" for-each-ref --format='%(refname) %(objectname)')"
for t in land-a land-b mark-c still-working; do
  if [ -d "$R8/.worktrees/$t" ]; then ok "the tree of $t stands"; else no "the tree of $t stands"; fi
done
expect_absent "…and the held row is not listed to stop" "still-working@session-6c85684c   (" "$OUT"

run_orders "$R4" standdown
expect_status "a session with no trees stands down unchanged" 0 "$ST"
expect_absent "…and reports no landings" "LANDED branch=" "$OUT"

section "Section 7: standdown reports LIVENESS beside a held row, and still writes nothing (S6)"

R8="$(make_repo liveness)"
R8CFG="$SANDBOX/liveness-cfg"
R8SLUG=$(so_slug "$R8")
mkdir -p "$R8CFG/projects/$R8SLUG"
R8TR="$R8CFG/projects/$R8SLUG/$SID.jsonl"

# The answer body is composed by tests/lib/live-answer.sh from the committed corpus; fresh because it postdates the last user prompt.
LIVE_ANSWER_TYPE="bionic:implementor"
plant_live() {  # <transcript> <fresh|stale> <name>...
  local tr="$1" freshness="$2"; shift 2
  local body
  body="$(live_answer_body "$@")"
  {
    jq -nc --arg ts "2026-09-05T00:50:00.000Z" \
      '{type:"user",timestamp:$ts,message:{role:"user",content:"go"}}'
    jq -nc --arg ts "2026-09-05T00:51:00.000Z" \
      '{type:"assistant",timestamp:$ts,message:{role:"assistant",content:[{type:"tool_use",id:"toolu_01FIXTURELISTAGENTS",name:"ListAgents",input:{}}]}}'
    jq -nc --arg ts "2026-09-05T00:52:23.349Z" --arg b "$body" \
      '{type:"user",timestamp:$ts,message:{role:"user",content:[{type:"tool_result",tool_use_id:"toolu_01FIXTURELISTAGENTS",content:$b}]}}'
    if [ "$freshness" = "stale" ]; then
      jq -nc --arg ts "2026-09-05T00:53:00.000Z" \
        '{type:"user",timestamp:$ts,message:{role:"user",content:"a later turn"}}'
    fi
  } > "$tr"
  return 0
}

run_orders_cfg() {  # <repo> <args…> — like run_orders, with the metadata root pinned
  local repo="$1"; shift
  OUT=$( cd "$repo" && CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_CONFIG_DIR="$R8CFG" \
         bash "$ORDERS" "$@" 2>"$SANDBOX/.err" ); ST=$?
  ERR=$(cat "$SANDBOX/.err")
  return 0
}

echo landed > "$R8/.bionic/docs/record/landed.md"
so_roster_row "$R8" "met-row"   ".bionic/docs/record/landed.md"  "" "met-row@session-6c85684c" "" "" "" \
  "$(so_said "$R8" met-row)" bionic:critic
so_roster_row "$R8" "still-at-it" ".bionic/docs/record/nope.md"  "" "still-at-it@session-6c85684c"
so_roster_row "$R8" "walked-off"  ".bionic/docs/record/nope2.md" "" "walked-off@session-6c85684c"
plant_live "$R8TR" fresh "still-at-it"

R8_BEFORE=$(cat "$R8/.bionic/tmp/roster-$SID.state")
run_orders_cfg "$R8" standdown
expect_status "standdown reports and exits clean" 0 "$ST"

R8_SD=$(printf '%s\n' "$OUT" | sed -n '/STAND DOWN/,/LEFT ALONE/p')
R8_LA=$(printf '%s\n' "$OUT" | sed -n '/LEFT ALONE/,$p')
expect_contains "the MET row is stood down, unchanged by any of this" "met-row" "$R8_SD"
expect_contains "…and named as met" "met" "$R8_SD"
expect_contains "the row whose agent the harness still names is marked live" \
  "still-at-it   (UNMET" "$R8_LA"
expect_contains "…with the liveness the roster alone cannot express" "[live]" "$R8_LA"
expect_contains "the row whose agent the harness does NOT name is marked not live" \
  "walked-off" "$R8_LA"
expect_contains "…which is the finished-but-unstopped state (B-2)" "[not live]" "$R8_LA"

if [ "$R8_BEFORE" = "$(cat "$R8/.bionic/tmp/roster-$SID.state")" ]; then
  ok "standdown wrote nothing to the roster"
else
  no "standdown wrote nothing to the roster" "the roster changed"
fi

plant_live "$R8TR" stale "still-at-it"
run_orders_cfg "$R8" standdown
R8_LA2=$(printf '%s\n' "$OUT" | sed -n '/LEFT ALONE/,$p')
expect_contains "a stale answer still leaves the held rows reported" "still-at-it" "$R8_LA2"
expect_absent "…but with no liveness claim on them" "[live]" "$R8_LA2"
expect_absent "…and none the other way either" "[not live]" "$R8_LA2"

: > "$R8TR"
run_orders_cfg "$R8" standdown
R8_LA3=$(printf '%s\n' "$OUT" | sed -n '/LEFT ALONE/,$p')
expect_contains "with no answer at all the held rows are still reported" "walked-off" "$R8_LA3"
expect_absent "…and still carry no liveness claim" "[not live]" "$R8_LA3"

# A name is not a pattern: a `.`, `*` or `[` in a row's name must not over-match the live set.
so_roster_row "$R8" "s.ill-at-it" ".bionic/docs/record/nope3.md" "" "s.ill-at-it@session-6c85684c"
plant_live "$R8TR" fresh "still-at-it"
run_orders_cfg "$R8" standdown
R8_LA4=$(printf '%s\n' "$OUT" | sed -n '/LEFT ALONE/,$p')
R8_META=$(printf '%s\n' "$R8_LA4" | grep -F 's.ill-at-it')
expect_contains "the metacharacter row is still reported (the arm is not vacuous)" \
  "s.ill-at-it" "$R8_META"
expect_contains "…and a name carrying a regex metacharacter is matched LITERALLY: not live" \
  "[not live]" "$R8_META"
expect_absent "…never annotated live off the neighbour its pattern would have matched" \
  "  [live]" "$R8_META"
expect_contains "…while the real still-at-it beside it is still live" "[live]" \
  "$(printf '%s\n' "$R8_LA4" | grep -F 'still-at-it   (UNMET')"

# A `claude -p` answer lists a running subagent under `Subagents (N):`, not `Teammates (N):`; the composer only
# substitutes into the Teammates shape, so this body is hand-built.
plant_live_subagent() {  # <transcript> <name>
  local tr="$1" name="$2" body
  body="This session is stop-orders [aaaaaa] — the name other sessions use to message it.

Subagents (1):
  ${name} [238027]  ·  general-purpose  ·  running  ·  started 13s ago
"
  jq -nc --arg ts "2026-09-05T00:50:00.000Z" \
    '{type:"user",timestamp:$ts,message:{role:"user",content:"go"}}' > "$tr"
  jq -nc --arg ts "2026-09-05T00:51:00.000Z" \
    '{type:"assistant",timestamp:$ts,message:{role:"assistant",content:[{type:"tool_use",id:"toolu_01FIXTURESUBAGENT",name:"ListAgents",input:{}}]}}' >> "$tr"
  jq -nc --arg ts "2026-09-05T00:52:23.349Z" --arg b "$body" \
    '{type:"user",timestamp:$ts,message:{role:"user",content:[{type:"tool_result",tool_use_id:"toolu_01FIXTURESUBAGENT",content:$b}]}}' >> "$tr"
}

plant_live_subagent "$R8TR" "still-at-it"
run_orders_cfg "$R8" standdown
expect_status "standdown against a Subagents-only panel still reports and exits clean" 0 "$ST"
R8_LA5=$(printf '%s\n' "$OUT" | sed -n '/LEFT ALONE/,$p')
expect_contains "a Subagents-only panel still reports the held row" "still-at-it" "$R8_LA5"
expect_contains "…and now marks it live — the Subagents block is read, not just Teammates" \
  "[live]" "$(printf '%s\n' "$R8_LA5" | grep -F 'still-at-it   (UNMET')"
expect_contains "…while a row the Subagents block does NOT name is still not live" \
  "[not live]" "$(printf '%s\n' "$R8_LA5" | grep -F 'walked-off')"

section "Section 8: stopped <name> acks the row it stops; standdown drops a row only when acked AND gone (wave-19 T1; REQ-1 AC-1.2/1.3; D3; ADR-034)"
# `stopped <name>` closes the name through the sweeper's `ack` verb, one verdict read deciding whether there is a row. An ack
# frees the name for a fresh dispatch, so the panel must be fresh and show the agent gone: MET or WAIVED closes `landed`,
# UNMET `abandoned`, any other state is refused. The ack is `--by human`, never `--by patrol`.
R9="$(make_repo stopped)"
R9SLUG=$(so_slug "$R9")
mkdir -p "$R8CFG/projects/$R9SLUG"
R9TR="$R8CFG/projects/$R9SLUG/$SID.jsonl"
so_roster_row "$R9" "open-one" ".bionic/docs/record/never.md" "" "open-one@session-6c85684c"
s9_ledger() { cat "$R9/.bionic/tmp/sweeper-$SID.state" 2>/dev/null; }

plant_live "$R9TR" fresh "open-one"
run_orders_cfg "$R9" stopped open-one
expect_status "stopped on an UNMET row the fresh panel still lists is refused, exit 2 (C4)" 2 "$ST"
expect_contains "…naming the verdict" "UNMET" "$OUT$ERR"
expect_contains "…and naming it live" "still on the panel" "$OUT$ERR"
expect_absent "…and acks nothing" "|name=open-one|" "$(s9_ledger)"

plant_live "$R9TR" stale
run_orders_cfg "$R9" stopped open-one
expect_status "stopped on an UNMET row under a stale panel is refused, exit 2 (C4)" 2 "$ST"
expect_contains "…naming the verdict" "UNMET" "$OUT$ERR"
expect_absent "…and acks nothing" "|name=open-one|" "$(s9_ledger)"

# UNMET and gone closes `abandoned`, never `landed` and never the tick's `moot-and-gone`.
plant_live "$R9TR" fresh
run_orders_cfg "$R9" stopped open-one
expect_status "stopped on an UNMET row the fresh panel shows gone acks it, exit 0 (V-1)" 0 "$ST"
expect_contains "…through the sweeper, by a human verb, reason abandoned" \
  "|name=open-one|by=human|reason=abandoned" "$(s9_ledger)"
expect_absent "…and never as landed" "|name=open-one|by=human|reason=landed" "$(s9_ledger)"
expect_contains "…saying so to the operator" "reason abandoned" "$OUT"
expect_contains "…so the one verdict line reports it closed" "|acked=yes|" \
  "$( cd "$R9" && CLAUDE_CODE_SESSION_ID="$SID" bash "$SWEEPER" verdict open-one 2>/dev/null )"
run_orders_cfg "$R9" standdown
expect_status "standdown after an abandoned close exits clean" 0 "$ST"
expect_absent "…and lists the abandoned row nowhere: closed, and nobody left to stop (AC-1.3)" \
  "open-one" "$OUT"

echo landed > "$R9/.bionic/docs/record/met-live.md"
so_roster_row "$R9" "met-live" ".bionic/docs/record/met-live.md" "" "met-live@session-6c85684c" "" "" "" \
  "$(so_said "$R9" met-live)"
plant_live "$R9TR" fresh
run_orders_cfg "$R9" stopped met-live
expect_status "stopped on a MET row the fresh panel shows gone acks it, exit 0" 0 "$ST"
expect_contains "…acked through the sweeper, by a human verb, reason landed" \
  "|name=met-live|by=human|reason=landed" "$(s9_ledger)"
expect_contains "…on the sweeper's own ledger schema" "sweeper-ledger/v1|event=ack|" "$(s9_ledger)"
expect_contains "…so the one verdict line now reports it closed" "|acked=yes|" \
  "$( cd "$R9" && CLAUDE_CODE_SESSION_ID="$SID" bash "$SWEEPER" verdict met-live 2>/dev/null )"

run_orders_cfg "$R9" stopped met-live
expect_status "stopped on an ALREADY-ACKED name answers it done, exit 0" 0 "$ST"
expect_contains "…saying so in one line" "met-live — already done" "$OUT$ERR"
expect_eq "…and writes no second ack" "1" \
  "$(s9_ledger | grep -c '|event=ack|.*|name=met-live|' | tr -d ' ')"

run_orders "$R9" stopped nobody-here
expect_status "stopped on an UNKNOWN name is refused, exit 2" 2 "$ST"
expect_eq "…in exactly one line" "1" \
  "$(printf '%s\n' "$OUT$ERR" | grep -c . | tr -d ' ')"
expect_absent "…and nothing is recorded for it" "|name=nobody-here|" "$(s9_ledger)"

run_orders "$R9" stopped
expect_status "stopped with no target is a usage refusal" 2 "$ST"
run_orders "$R9" stopped --by human
expect_status "stopped takes the target first, as order does" 2 "$ST"
expect_contains "…and says so" "the target comes first" "$ERR"

R10="$(make_repo standdown-acked)"
R10SLUG=$(so_slug "$R10")
mkdir -p "$R8CFG/projects/$R10SLUG"
R10TR="$R8CFG/projects/$R10SLUG/$SID.jsonl"
so_roster_row "$R10" "acked-live" ".bionic/docs/record/n1.md" "" "acked-live@session-6c85684c"
so_roster_row "$R10" "acked-gone" ".bionic/docs/record/n2.md" "" "acked-gone@session-6c85684c"
( cd "$R10" && CLAUDE_CODE_SESSION_ID="$SID" bash "$SWEEPER" ack acked-live acked-gone ) >/dev/null 2>&1
plant_live "$R10TR" fresh "acked-live"
run_orders_cfg "$R10" standdown
expect_status "standdown with acked rows exits clean" 0 "$ST"
R10_SD=$(printf '%s\n' "$OUT" | sed -n '/STAND DOWN/,/LEFT ALONE/p')
expect_contains "an acked row the fresh panel still lists keeps its stop address (AC-1.3)" \
  "acked-live@session-6c85684c   (acked — acked-live)" "$R10_SD"
expect_absent "an acked row a fresh panel shows GONE is not listed at all (AC-1.3)" \
  "acked-gone" "$OUT"

plant_live "$R10TR" stale "acked-live"
run_orders_cfg "$R10" standdown
expect_contains "under a stale panel the acked-gone row keeps its address" \
  "acked-gone@session-6c85684c   (acked — acked-gone)" "$OUT"

# standdown ends the lease of an acked-and-gone row too: it is the only pass that will look at that row again.
R11="$(make_repo standdown-acked-gone-lease)"
echo seed > "$R11/README.md"
git -C "$R11" add README.md >/dev/null 2>&1
git -C "$R11" commit -qm seed >/dev/null 2>&1
git -C "$R11" worktree add -q -b acked-gone-lease "$R11/.worktrees/acked-gone-lease" >/dev/null 2>&1
echo work > "$R11/.worktrees/acked-gone-lease/work.txt"
git -C "$R11/.worktrees/acked-gone-lease" add -A >/dev/null 2>&1
git -C "$R11/.worktrees/acked-gone-lease" commit -qm "acked-gone-lease work" >/dev/null 2>&1

R11SLUG=$(so_slug "$R11")
mkdir -p "$R8CFG/projects/$R11SLUG"
R11TR="$R8CFG/projects/$R11SLUG/$SID.jsonl"
echo landed > "$R11/.bionic/docs/record/n3.md"
so_roster_row "$R11" "acked-gone-lease" ".bionic/docs/record/n3.md" "" "acked-gone-lease@session-6c85684c" "" "" "" \
  "$(so_said "$R11" acked-gone-lease)"
so_bind_plan "$R11" wave/fixture >/dev/null
( cd "$R11" && CLAUDE_CODE_SESSION_ID="$SID" bash "$SWEEPER" ack acked-gone-lease ) >/dev/null 2>&1
plant_live "$R11TR" fresh
run_orders_cfg "$R11" standdown
expect_status "standdown over an acked-and-gone row with a tree exits clean" 0 "$ST"

R11_SD=$(printf '%s\n' "$OUT" | sed -n '/STAND DOWN/,/LEFT ALONE/p')
expect_absent "the acked-and-gone row is kept out of READY (AC-1.3 unchanged by R2)" \
  "acked-gone-lease" "$R11_SD"
expect_absent "…and no LANDED line claims it" "LANDED branch=acked-gone-lease" "$OUT"
if [ -d "$R11/.worktrees/acked-gone-lease" ]; then
  ok "the acked-and-gone row's tree stands: standdown removes nothing"
else
  no "the acked-and-gone row's tree stands: standdown removes nothing"
fi
expect_eq "…and its work is NOT merged: standdown merges nothing" "1" \
  "$(git -C "$R11" rev-list --count "HEAD..acked-gone-lease" 2>/dev/null)"

# An abandoned row's tree stands: the main checkout sits on a non-protected branch (`integration`), the one shape where the
# protected-branch refusal cannot mask a merge.
R12="$(make_repo standdown-abandoned-stands)"
echo seed > "$R12/README.md"
git -C "$R12" add README.md >/dev/null 2>&1
git -C "$R12" commit -qm seed >/dev/null 2>&1
git -C "$R12" checkout -qb integration
git -C "$R12" worktree add -q -b half-done "$R12/.worktrees/half-done" >/dev/null 2>&1
echo partial > "$R12/.worktrees/half-done/partial.txt"
git -C "$R12/.worktrees/half-done" add -A >/dev/null 2>&1
git -C "$R12/.worktrees/half-done" commit -qm "half-done WIP" >/dev/null 2>&1

R12SLUG=$(so_slug "$R12")
mkdir -p "$R8CFG/projects/$R12SLUG"
R12TR="$R8CFG/projects/$R12SLUG/$SID.jsonl"
so_roster_row "$R12" "half-done" ".bionic/docs/record/never.md" "" "half-done@session-6c85684c"
plant_live "$R12TR" fresh

run_orders_cfg "$R12" stopped half-done
expect_status "stopped closes the UNMET-and-gone row (the T1e precondition)" 0 "$ST"
expect_contains "…as abandoned" "reason abandoned" "$OUT"

run_orders_cfg "$R12" standdown
expect_status "standdown over an abandoned row with a tree exits clean" 0 "$ST"
if [ "$(git -C "$R12" rev-parse --abbrev-ref HEAD 2>/dev/null)" = "integration" ]; then
  ok "the main checkout is on a non-protected branch (the refusal cannot mask a merge)"
else
  no "the main checkout is on a non-protected branch (the refusal cannot mask a merge)"
fi
if [ "$(git -C "$R12" rev-list --count "HEAD..half-done" 2>/dev/null)" = "1" ]; then
  ok "the abandoned branch is NOT merged: it is still ahead of the main checkout"
else
  no "the abandoned branch is NOT merged: it is still ahead of the main checkout" \
    "HEAD..half-done = $(git -C "$R12" rev-list --count "HEAD..half-done" 2>&1)"
fi
expect_absent "…and no LANDED line claims it" "LANDED branch=half-done" "$OUT"
if [ -d "$R12/.worktrees/half-done" ] && [ -f "$R12/.worktrees/half-done/partial.txt" ]; then
  ok "…its tree stands, the partial work still in it"
else
  no "…its tree stands, the partial work still in it"
fi

section "Section 9: stopped — STILL-LIVE is not a close on its own; a fresh, absent panel overrides the progress-artifact shape (wave-19 T1g, audit V2-1, critic C2-2)"
# A claimed-process pattern that still matches a live process is a fact the panel cannot speak to, so that shape stays refused even panel-gone.
R13="$(make_repo stopped-still-live)"
R13SLUG=$(so_slug "$R13")
mkdir -p "$R8CFG/projects/$R13SLUG"
R13TR="$R8CFG/projects/$R13SLUG/$SID.jsonl"
s13_ledger() { cat "$R13/.bionic/tmp/sweeper-$SID.state" 2>/dev/null; }

R13PROG="$R13/.bionic/docs/record/progress13.md"
mkdir -p "$(dirname "$R13PROG")"
echo working > "$R13PROG"
so_roster_row "$R13" "still-live-gone" ".bionic/docs/record/never-slg.md" "" \
  "still-live-gone@session-6c85684c" "" "$R13PROG" "10 minutes"

plant_live "$R13TR" fresh
run_orders_cfg "$R13" stopped still-live-gone
expect_status "STILL-LIVE the fresh panel shows gone is acked, exit 0 (V2-1)" 0 "$ST"
expect_contains "…through the sweeper, by a human verb, reason abandoned" \
  "|name=still-live-gone|by=human|reason=abandoned" "$(s13_ledger)"
expect_contains "…and the operator is told the panel is what decided it" \
  "panel-gone overrides STILL-LIVE" "$OUT"
expect_contains "…naming the progress artifact's age and the cadence" "s old, cadence" "$OUT"
expect_contains "…so the one verdict line reports it closed" "|acked=yes|" \
  "$( cd "$R13" && CLAUDE_CODE_SESSION_ID="$SID" bash "$SWEEPER" verdict still-live-gone 2>/dev/null )"

# The live claim is a background child of this suite, never the suite itself: macOS `pgrep` excludes its own ancestors.
CLAIMS_MARKER="bionic-t1g-claim-marker-$$"
( exec -a "$CLAIMS_MARKER" sleep 30 ) &
CLAIMS_MARKER_PID=$!
so_roster_row "$R13" "claims-live-gone" ".bionic/docs/record/never-clg.md" "" \
  "claims-live-gone@session-6c85684c" "$CLAIMS_MARKER"
plant_live "$R13TR" fresh
run_orders_cfg "$R13" stopped claims-live-gone
expect_status "a claimed-process STILL-LIVE row stays refused even panel-gone, exit 2" 2 "$ST"
expect_contains "…naming the claim, not the panel" "claimed process pattern" "$OUT$ERR"
expect_absent "…and acks nothing" "|name=claims-live-gone|" "$(s13_ledger)"
kill "$CLAIMS_MARKER_PID" 2>/dev/null
wait "$CLAIMS_MARKER_PID" 2>/dev/null

R14="$(make_repo standdown-stilllive-stands)"
echo seed > "$R14/README.md"
git -C "$R14" add README.md >/dev/null 2>&1
git -C "$R14" commit -qm seed >/dev/null 2>&1
git -C "$R14" checkout -qb integration
git -C "$R14" worktree add -q -b still-working "$R14/.worktrees/still-working" >/dev/null 2>&1
echo partial > "$R14/.worktrees/still-working/partial14.txt"
git -C "$R14/.worktrees/still-working" add -A >/dev/null 2>&1
git -C "$R14/.worktrees/still-working" commit -qm "still-working WIP" >/dev/null 2>&1

R14SLUG=$(so_slug "$R14")
mkdir -p "$R8CFG/projects/$R14SLUG"
R14TR="$R8CFG/projects/$R14SLUG/$SID.jsonl"
R14PROG="$R14/.bionic/docs/record/progress14.md"
echo working > "$R14PROG"
so_roster_row "$R14" "still-working" ".bionic/docs/record/never-sw.md" "" \
  "still-working@session-6c85684c" "" "$R14PROG" "10 minutes"
plant_live "$R14TR" fresh

run_orders_cfg "$R14" stopped still-working
expect_status "stopped closes the STILL-LIVE-and-gone row (V2-1 precondition)" 0 "$ST"
expect_contains "…as abandoned" "reason abandoned" "$OUT"

run_orders_cfg "$R14" standdown
expect_status "standdown over the closed row with a tree exits clean" 0 "$ST"
if [ "$(git -C "$R14" rev-list --count "HEAD..still-working" 2>/dev/null)" = "1" ]; then
  ok "the closed branch is NOT merged: it is still ahead of the main checkout"
else
  no "the closed branch is NOT merged: it is still ahead of the main checkout" \
    "HEAD..still-working = $(git -C "$R14" rev-list --count "HEAD..still-working" 2>&1)"
fi
expect_absent "…and no LANDED line claims it" "LANDED branch=still-working" "$OUT"
if [ -d "$R14/.worktrees/still-working" ] && [ -f "$R14/.worktrees/still-working/partial14.txt" ]; then
  ok "…its tree stands, the partial work still in it"
else
  no "…its tree stands, the partial work still in it"
fi

section "§TREE: stopped finds a landed row's tree by its row's tree in the run's log when the session's record lacks it, removes it, and names it"
# A row's tree is recorded under the session whose carrier made it, so after a `/clear` `stopped` asks the run for the tree
# of the row the name was dispatched to, not the name's convention spelling.
# FIXTURE FIDELITY: the tree is made by `spawn-worktree.sh create --for` under a predecessor session, the mark by
# the roster's one marker (`so_mark`), the panel by tests/lib/live-answer.sh.
# fails-when: a predecessor's tree is left standing in silence.
RT="$(make_repo stopped-tree)"; RT_REAL="$(cd "$RT" && pwd -P)"
echo seed > "$RT/README.md"; git -C "$RT" add README.md >/dev/null 2>&1; git -C "$RT" commit -qm seed >/dev/null 2>&1
RT_P="$RT/.bionic/docs/plans/epic-x/wave-x.plan.md"; mkdir -p "${RT_P%/*}"
{ printf -- '---\ncanonical_sdlc_version: 15\nworking-branch: wave/fixture\n---\n# fixture plan\n\n## Tasks\n\n'
  printf '| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n'
  printf '| T%s | 4 | build | row %s | — | 10 | REQ-1 | T%s.txt | — |\n' 1 one 1 2 two 2; } > "$RT_P"
mkdir -p "$RT/.bionic/docs/record/wave-x"
printf 'run/v1|ev=%s|at=2026-09-23T00:00:0%sZ\n' 'step|n=4' 1 'dispatch|row=T1|name=w45-T1' 2 'tree|row=T1|path=.worktrees/45-T1' 3 \
  'dispatch|row=T2|name=w45-T2' 4 'tree|row=T2|path=.worktrees/45-T2' 5 > "$(run_log "$RT_P")"
printf 'plan=%s\nengaged_at=2026-09-23T00:00:00Z\n' "$RT_P" > "$RT/.bionic/tmp/engaged-$SID.state"
RT_PRED="77777777-8888-4999-8aaa-bbbbbbbbbbbb"
mkdir -p "$RT/.bionic/docs/record/wave-x/briefs"
printf '<!-- brief: rendered from row %s for %s; sum %064d; render it again to change it, never edit it -->\n' T1 w45-T1 0 > "$RT/.bionic/docs/record/wave-x/briefs/w45-T1.md"
( cd "$RT" && CLAUDE_CODE_SESSION_ID="$RT_PRED" bash "$HERE/../payload/scripts/spawn-worktree.sh" create \
    "$(git -C "$RT" rev-parse HEAD)" wt/45-T1 --for w45-T1 >/dev/null 2>&1 )
RT_T1="$RT_REAL/.worktrees/45-T1"
echo one > "$RT_T1/T1.txt"; git -C "$RT_T1" add T1.txt >/dev/null 2>&1; git -C "$RT_T1" commit -qm "T1 work" >/dev/null 2>&1
RT_C1="$(git -C "$RT_T1" rev-parse HEAD)"
so_roster_row "$RT" w45-T1 ".bionic/docs/record/never-t1.md" "" "w45-T1@session-6c85684c"
so_mark "$RT" w45-T1 "$RT_C1"
so_roster_row "$RT" w45-T2 ".bionic/docs/record/never-t2.md" "" "w45-T2@session-6c85684c"
so_mark "$RT" w45-T2 "$RT_C1"
RTSLUG=$(so_slug "$RT"); mkdir -p "$R8CFG/projects/$RTSLUG"
plant_live "$R8CFG/projects/$RTSLUG/$SID.jsonl" fresh
rt_ws() {  # <sid> -> the tree the session's workspace record names for the first row's agent, then rc=<n>
  bash -c '. "$1" && workspace_for_name "$2" "$3" w45-T1; echo "rc=$?"' _ \
    "$HERE/../payload/scripts/lib/worktree.sh" "$RT_REAL" "$1" 2>/dev/null
}
expect_eq "(tt0) the predecessor's record names the tree" "$(printf '%s\nrc=0' "$RT_T1")" "$(rt_ws "$RT_PRED")"
expect_eq "(tt0b) …and this session's names none" "rc=1" "$(rt_ws "$SID")"
run_orders_cfg "$RT" stopped w45-T1
expect_status "(tt1) stopped closes the landed row (exit 0)" 0 "$ST"
expect_contains "(tt1b) …finds its tree by its row's tree, removes it and names it" \
  "stopped: w45-T1 — its tree is removed: ${RT_T1} (branch wt/45-T1 stays; landed ${RT_C1:0:12}" "$OUT"
expect_false "(tt2) …the tree is gone" test -d "$RT_T1"
expect_eq "(tt2b) …and its branch stays" "$RT_C1" "$(git -C "$RT" rev-parse --verify -q wt/45-T1)"
run_orders_cfg "$RT" stopped w45-T2
expect_status "(tt3) stopped closes a landed row whose cell names no tree on disk (exit 0)" 0 "$ST"
expect_contains "(tt3b) …and says it found no tree, naming where it looked" \
  "stopped: w45-T2 — its tree is not found: ${RT_REAL}/.worktrees/45-T2" "$OUT"

section "§BACK: stopped on an agent gone unlanded takes its row's launch back, so the row is offered again"
# FIXTURE FIDELITY: the launch is written by the one appender, the rows read through lib/units.sh, the panel planted.
# fails-when: an abandoned agent's row reads running for good, or its launch is taken back twice.
RB="$(make_repo stopped-back)"; RB_P="$RB/.bionic/docs/plans/epic-x/wave-x.plan.md"; mkdir -p "${RB_P%/*}" "$RB/.bionic/docs/record/wave-x"
{ printf -- '---\ncanonical_sdlc_version: 15\n---\n\n## Tasks\n\n| id | step | kind | task | deps | size | serves | Files | artifact |\n'
  printf '|---|---|---|---|---|---|---|---|---|\n| T1 | 4 | build | one | — | 30 | R | a.sh | — |\n'
  printf '| T2 | 4 | build | two | — | 30 | R | b.sh | — |\n'; } > "$RB_P"
printf 'plan=%s\nengaged_at=2026-09-23T00:00:00Z\n' "$RB_P" > "$RB/.bionic/tmp/engaged-$SID.state"
RB_LIB="$HERE/../payload/scripts/lib"
bash -c '. "$1/log.sh" && RUN_LOG="$2" log_append step n=4 && RUN_LOG="$2" log_append approval key=step3 by=fixture said=approved && RUN_LOG="$2" log_append dispatch row=T1 name=w-log brief=b sum=s && RUN_LOG="$2" log_append dispatch row=T2 name=w-cell brief=b sum=s' _ "$RB_LIB" "$(run_log "$RB_P")"
so_roster_row "$RB" w-log ".bionic/docs/record/never-log.md" "" "w-log@session-6c85684c"
so_roster_row "$RB" w-cell ".bionic/docs/record/never-cell.md" "" "w-cell@session-6c85684c"
RBSLUG=$(so_slug "$RB"); mkdir -p "$R8CFG/projects/$RBSLUG"; plant_live "$R8CFG/projects/$RBSLUG/$SID.jsonl" fresh
rb_rows() { bash -c '. "$1/units.sh" 2>/dev/null; units_rows "$2" | awk -F"\t" "{ printf \"%s/%s/%s \", \$1, \$10, \$5 }"; echo "ready=$(units_ready "$2" 4 | tr "\n" ,)"' _ "$RB_LIB" "$RB_P"; }
rb_cancels() { grep -c '|ev=cancel|' "$(run_log "$RB_P")"; }
expect_eq "(bk0) before: T1 and T2 run by the log, neither offered" "T1/active/w-log T2/active/w-cell ready=" "$(rb_rows)"
run_orders_cfg "$RB" stopped w-log
expect_status "(bk1) stopped closes the gone, unlanded agent (exit 0)" 0 "$ST"
expect_eq "(bk1b) …its row reads pending and is offered, by exactly one cancel" "T1/pending/ T2/active/w-cell ready=T1, 1" "$(rb_rows) $(rb_cancels)"
run_orders_cfg "$RB" stopped w-log
expect_eq "(bk3) once its row is back, a closed name is already done (exit 0), its row still pending" "0|T1/pending/" "$ST|$(rb_rows | cut -d' ' -f1)"

section "§KEPT: a met writer whose work waits on the line is kept, its turn ended or not, a panel read or not, a return between, and keeps its slot; the first tick after its landing orders it stood down"
# FIXTURE FIDELITY: the tick itself over a plan, its run's log and the line's record written by line.sh `line_event`; the
# turn-end line by stop.sh's own `turn_end_write`; the landing's roster mark by roster.sh's own `roster_mark_landed`; the
# machine, the gate and the metadata root (one a repo, since a transcript is found by the session's id alone) are the
# sandbox's.
# fails-when: a writer on the line is ordered stood down, with no panel (k1) or a fresh one that lists it (k2); its
# order or its turn end drops it from the fill's count (k1); a return closes it (k3); its landing leaves it up (k4); a
# log that holds a hold-until-fact event no longer reads (k1, k4).
eval "$(/usr/bin/grep -m1 '^TURN_END_SCHEMA=' "$BIONIC_SWEPT_SOURCE")"
eval "$(sed -n '/^turn_end_write()/,/^}/p' "$BIONIC_SWEPT_SOURCE")"
require_helpers turn_end_write
QD_LIB="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"
QD_ROW='| %s | 4 | build | row %s | %s | %s | — | 30 | REQ-1 | %s.sh | — | — | %s |'
qd_world() {  # <label> <row spec "id name deps state turn-end">... -> the repo; each row active, its writer on the line
  local repo spec id nm dp st te p rows=() d
  repo="$(make_repo "queued-$1")"; shift
  for spec in "$@"; do read -r id nm dp st te <<< "$spec"; rows+=("$(printf "$QD_ROW" "$id" "$id" "$nm" "$dp" "$id" active)"); done
  rows+=("$(printf "$QD_ROW" T9 T9 — ext:person T9 pending)")
  p="$(plan_fixture "$repo/.bionic/docs/plans/epic-x/wave-x.plan.md" wave "${rows[@]}")"
  printf 'plan=%s\nengaged_at=2026-09-23T00:00:00Z\n' "$p" > "$repo/.bionic/tmp/engaged-$SID.state"
  for spec in "$@"; do
    read -r id nm dp st te <<< "$spec"
    d=""; [ "$st" = MET ] && { d=".bionic/docs/record/$nm.md"; echo done > "$repo/$d"; }
    so_roster_row "$repo" "$nm" "${d:-.bionic/docs/record/never-$nm.md}" "" "$nm@session-6c85684c" "" "" "" "$([ -n "$d" ] && so_said "$repo" "$nm")"
    bash -c '. "$1/line.sh" && line_event "$2" ready "row=$3" "name=$4" "commit=$(printf "c%.0s" $(seq 40))" "branch=wt/$3" "tree=/x/$3" suites=none debt=none "sid=$5"' \
      _ "$QD_LIB" "$p" "$id" "$nm" "$SID"
    [ "$te" = yes ] && turn_end_write "$repo/.bionic/tmp/roster-$SID.state" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$SID" "$nm" "a-$nm" "$st"
  done
  printf '%s' "$repo"
}
qd_tick() {  # <repo> -> OUT, the tick's lines; the owed acts in <repo>/owed, `qd_owed` those naming an agent
  OUT=$( cd "$1" && CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_CONFIG_DIR="$1-cfg" BIONIC_WATCH_OWED="$1/owed" bash "$HERE/session-poker.sh" tick 2>&1 )
}
qd_panel() { mkdir -p "$1-cfg/projects/$(so_slug "$1")" && plant_live "$1-cfg/projects/$(so_slug "$1")/$SID.jsonl" fresh "$2"; }  # <repo> <listed name>
qd_orders() { awk -F'|' '/\|by=patrol\|/ { sub(/^target=/, "", $NF); printf "%s%s", s, $NF; s = " " }' "$1/.bionic/tmp/stop-orders-$SID.state" 2>/dev/null; }
qd_owed() { awk -F'\t' '$2 !~ /^T[0-9]+$/ { printf "%s%s %s", s, $1, $2; s = "; " }' "$1/owed" 2>/dev/null; }
qd_occupied() { printf '%s\n' "$OUT" | sed -n 's/^.* occupied=\([0-9]*\) .*$/\1/p' | head -1; }

qd_land() {  # <repo> <row> <name> -> its landing in the run's log and its roster mark
  local c; c="$(printf 'c%.0s' $(seq 40))"
  qd_ev "$1" published "row=$2" "commit=$c" kind=queue by=line
  so_mark "$1" "$3" "$c"
}
qd_plan() { sed -n 's/^plan=//p' "$1/.bionic/tmp/engaged-$SID.state"; }  # <repo>
qd_ev() { bash -c '. "$1/line.sh" && shift && line_event "$@"' _ "$QD_LIB" "$(qd_plan "$1")" "${@:2}"; }  # <repo> <ev> <key=value>...
qd_evs() { bash -c '. "$1/line.sh" && bionic_need reader.sh reader_events && reader_events "$2"' _ "$QD_LIB" "$(qd_plan "$1")" | /usr/bin/grep -c "^run/v1|ev=$2|row=T1|"; }  # <repo> <ev>
qd_acked() { cat "$1/.bionic/tmp/sweeper-$SID.state" 2>/dev/null | /usr/bin/grep -c "|name=$2|by=patrol|reason=landed"; }  # <repo> <name>

RK="$(qd_world k "T1 w1 — MET yes")"
qd_ev "$RK" held row=T1 until=row:T9 "by=$SID"
qd_tick "$RK"
expect_eq "(k1) a met writer on the line, its turn ended, no panel read, the log holding a hold-until-fact event: the tick reads it, orders nothing, owes nothing, and the writer keeps its slot" \
  "1|0||1|" "$(qd_evs "$RK" held)|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'STANDDOWN w1')|$(qd_orders "$RK")|$(qd_occupied)|$(qd_owed "$RK")"
qd_panel "$RK" w1
qd_tick "$RK"
expect_eq "(k2) a fresh panel that lists it: still kept" "0|" "$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'STANDDOWN w1')|$(qd_orders "$RK")"
qd_ev "$RK" returned row=T1 why=red detail=- log=-
qd_tick "$RK"
expect_eq "(k3) the line returns its work: no order, and its row stays open for the return" "1||0" \
  "$(qd_evs "$RK" returned)|$(qd_orders "$RK")|$(qd_acked "$RK" w1)"
qd_ev "$RK" ready row=T1 name=w1 "commit=$(printf 'd%.0s' $(seq 40))" branch=wt/T1 tree=/x/T1 suites=none debt=none "sid=$SID"
qd_land "$RK" T1 w1
qd_tick "$RK"
expect_eq "(k4) its fix said ready again and landed: the first tick after the landing orders it stood down" "w1" "$(qd_orders "$RK")"
expect_contains "(k4) …saying why" "STANDDOWN w1 — contract MET and the agent is still on the panel" "$OUT"

RQB="$(qd_world qb "T2 b-dep T9 UNMET yes" "T1 w1 — MET yes")"
qd_panel "$RQB" other
qd_tick "$RQB"
expect_eq "(k5) a fresh panel that shows the queued writer gone: acked landed as before, and no order" "1|" \
  "$(qd_acked "$RQB" w1)|$(qd_orders "$RQB")"

section "§ACCEPTED: stopping an agent whose report was met raises no alert while its task waits on proven (REQ-16 AC-16.3)"
# FIXTURE FIDELITY: §KEPT's tick and turn end; the follower's lock held by lib/line.sh's own `_line_take` in a live process.
# fails-when: the tick owes the row before the stop or after it, as not landed or gone (k6, k7), or the stop is refused (k7).
RA="$(make_repo accepted)"; RA_P="$(plan_fixture "$RA/.bionic/docs/plans/epic-x/wave-x.plan.md" wave \
  "| T1 | 5 | test | the check | w1 | — | — | 30 | REQ-1 | .bionic/docs/record/w1.md | — | — | active |")"
printf 'plan=%s\nengaged_at=2026-09-23T00:00:00Z\n' "$RA_P" > "$RA/.bionic/tmp/engaged-$SID.state"
echo checked > "$RA/.bionic/docs/record/w1.md"
so_roster_row "$RA" w1 .bionic/docs/record/w1.md "" w1@session-6c85684c "" "" "" "$(so_said "$RA" w1)"
turn_end_write "$RA/.bionic/tmp/roster-$SID.state" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$SID" w1 a-w1 MET
RA_LOCK="$(bash -c '. "$1/follow.sh" && _follow_lock "$(line_record "$2")"' _ "$QD_LIB" "$RA_P")"; mkdir -p "${RA_LOCK%/*}"
bash -c '. "$1/line.sh" && _line_me && _line_take "$2" follow && exec sleep 900' _ "$QD_LIB" "$RA_LOCK" >/dev/null 2>&1 &
RA_HOLD=$!
expect_true "(k6-pre) the follower's lock is held" bash -c 'for i in $(seq 50); do [ -s "$1/holder" ] && exit 0; sleep 0.2; done; exit 1' _ "$RA_LOCK"
ra_said() { printf '%s\n' "$OUT" | /usr/bin/grep -c "$@"; }
ra_owed() { awk -F'\t' '$2 == "T1" || $2 == "w1"' "$RA/owed" 2>/dev/null | /usr/bin/grep -c .; }
qd_tick "$RA"
expect_eq "(k6) AC-15.1 the met writer's check task waits on proven: said waiting, owed nothing" "1|0" \
  "$(ra_said '^poker: WAITING T1 on proven')|$(ra_owed)"
qd_panel "$RA" other
OUT=$( cd "$RA" && CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_CONFIG_DIR="$RA-cfg" bash "$ORDERS" stopped w1 2>&1 ); ST=$?
qd_tick "$RA"
expect_eq "(k7) AC-16.3 its agent stopped (exit 0), the next tick still says it waiting and owes nothing: not gone, not unlanded" \
  "0|1|0|0" "$ST|$(ra_said '^poker: WAITING T1 on proven')|$(ra_said -e 'GONE T1' -e 'NOT-LANDED T1')|$(ra_owed)"
kill "$RA_HOLD" 2>/dev/null; wait "$RA_HOLD" 2>/dev/null

section "§FINISHED: stopped closes a read-only row whose deliverable stands landed, and a writer in the same state abandoned"
# fails-when: a reader whose only fault is that no message named its record closes abandoned, or a writer in that state closes landed.
RF="$(make_repo stopped-finished)"; RFSLUG=$(so_slug "$RF"); mkdir -p "$R8CFG/projects/$RFSLUG"
echo read > "$RF/.bionic/docs/record/fin.md"
so_roster_row "$RF" rdr ".bionic/docs/record/fin.md" "" rdr@session-6c85684c "" "" "" "$RF/.bionic/tmp/rdr.done" bionic:critic
so_roster_row "$RF" wtr ".bionic/docs/record/fin.md" "" wtr@session-6c85684c "" "" "" "$RF/.bionic/tmp/wtr.done"
plant_live "$R8CFG/projects/$RFSLUG/$SID.jsonl" fresh
run_orders_cfg "$RF" stopped rdr
expect_contains "(fn1) a read-only row with its deliverable, unsaid and gone, closes landed" "|name=rdr|by=human|reason=landed" "$(cat "$RF/.bionic/tmp/sweeper-$SID.state")"
run_orders_cfg "$RF" stopped wtr
expect_contains "(fn2) a writer in the same state closes abandoned" "|name=wtr|by=human|reason=abandoned" "$(cat "$RF/.bionic/tmp/sweeper-$SID.state")"

section "§STOPPED: a stop made after the newest list closes the record with no new list; a listed agent with no stop is still refused"
# fails-when: an agent stopped after the list is refused until the agents are listed again; or a listed agent with no
# stop, a stop that failed, or a stop a later message to the agent undid, is closed.
RS="$(make_repo stopped-since)"; RSSLUG=$(so_slug "$RS"); mkdir -p "$R8CFG/projects/$RSSLUG"; RSTR="$R8CFG/projects/$RSSLUG/$SID.jsonl"
for n in w-stopped w-running w-refused w-resumed; do so_roster_row "$RS" "$n" ".bionic/docs/record/never-$n.md" "" "$n@session-6c85684c"; done
so_call() {  # <ts> <id> <tool> <input json> [error] -> a main-thread call and its result, one transcript line each
  jq -nc --arg ts "$1" --arg id "$2" --arg n "$3" --argjson in "$4" \
    '{type:"assistant",timestamp:$ts,message:{role:"assistant",content:[{type:"tool_use",id:$id,name:$n,input:$in}]}}'
  jq -nc --arg ts "$1" --arg id "$2" --arg e "${5:-}" \
    '{type:"user",timestamp:$ts,message:{role:"user",content:[{type:"tool_result",tool_use_id:$id,content:"done"} + (if $e == "" then {} else {is_error:true} end)]}}'
}
plant_live "$RSTR" fresh w-stopped w-running w-refused w-resumed
{ so_call 2026-09-05T00:54:00.000Z toolu_st1 TaskStop '{"task_id":"w-stopped@session-6c85684c"}'
  so_call 2026-09-05T00:54:10.000Z toolu_st2 TaskStop '{"task_id":"w-refused"}' error
  so_call 2026-09-05T00:54:20.000Z toolu_st3 TaskStop '{"task_id":"w-resumed"}'
  so_call 2026-09-05T00:54:30.000Z toolu_st4 SendMessage '{"to":"w-resumed","message":"one more thing"}'; } >> "$RSTR"
s_ack() { cat "$RS/.bionic/tmp/sweeper-$SID.state" 2>/dev/null | /usr/bin/grep -c "|event=ack|.*|name=$1|"; }
run_orders_cfg "$RS" stopped w-stopped
expect_eq "(st1) an agent stopped after the newest list closes with no new list (exit 0), acked abandoned once" "0|1|1" \
  "$ST|$(printf '%s' "$OUT" | /usr/bin/grep -c 'reason abandoned')|$(s_ack w-stopped)"
run_orders_cfg "$RS" stopped w-running
expect_eq "(st2) a listed agent with no stop is refused (exit 2) as still on the list, and nothing is acked" "2|1|0" \
  "$ST|$(printf '%s' "$ERR" | /usr/bin/grep -c 'still on the panel')|$(s_ack w-running)"
run_orders_cfg "$RS" stopped w-refused
expect_eq "(st3) a stop whose result is an error is no stop: refused (exit 2), nothing acked" "2|0" "$ST|$(s_ack w-refused)"
run_orders_cfg "$RS" stopped w-resumed
expect_eq "(st4) a stop a later message to the agent undid is no stop: refused (exit 2), nothing acked" "2|0" "$ST|$(s_ack w-resumed)"

section "§TWICE: closing a closed record answers already done, exits 0 and writes nothing, before any list is read"
# fails-when: the second closing is refused, refused for a stale list, or writes a second ack or any line.
plant_live "$RSTR" stale w-stopped
RS_BEFORE="$(cat "$RS/.bionic/tmp/sweeper-$SID.state" "$RS/.bionic/tmp/roster-$SID.state" 2>/dev/null)"
run_orders_cfg "$RS" stopped w-stopped
expect_eq "(tw1) the closed record closed again under a stale list: already done (exit 0), the state files unchanged" "0|1|yes" \
  "$ST|$(printf '%s' "$OUT" | /usr/bin/grep -c 'w-stopped — already done')|$([ "$RS_BEFORE" = "$(cat "$RS/.bionic/tmp/sweeper-$SID.state" "$RS/.bionic/tmp/roster-$SID.state" 2>/dev/null)" ] && echo yes)"

section "§STOPPED-RUNS: a recorded stop ends the agent's own test runs and no other; until then the tick names each with its command"
# Each run is the real shim; the landing, the follower and the unbooked process are sleeps. All end by the id kept at the start.
# fails-when: a name is matched without its session; a landing or the follower is ended; a run is left.
RU="$(make_repo stopped-runs)"; so_bind_plan "$RU" wave/fixture >/dev/null; qd_panel "$RU" w-own; R8CFG="$RU-cfg"
RUTR="$RU-cfg/projects/$(so_slug "$RU")/$SID.jsonl"; RU_ACKS="$RU/.bionic/tmp/sweeper-$SID.state"
ru_run() {  # <session> <agent> <suite>
  ( cd "$RU" && CLAUDE_CODE_SESSION_ID="$1" exec perl -MPOSIX -e 'POSIX::setsid(); exec @ARGV' \
    bash "$HERE/../payload/scripts/booked.sh" --agent "$2" --suites "$3" -- 'sleep 600' ) >/dev/null 2>&1 & RU_ALL="$RU_ALL $!"
  local i=0; until /usr/bin/grep -qs "^key=$3" "$BIONIC_GATE_DIR"/requests/* || [ $((i += 1)) -gt 99 ]; do sleep 0.1; done
}
ru_up() { local p; for p in $RU_ALL; do kill -0 "$p" 2>/dev/null && printf u || printf -- -; done; }   # -> one mark a process, u up
ru_named() { qd_tick "$RU"; printf '%s' "$OUT" | sed -n 's/^poker: NOTIFY \([^ ]*\) .* its run \([^ ]*\) .*stop-run [0-9]* --why.*/\1:\2/p; s/.*|decision=.*/decided/p' | sort | paste -sd' ' -; }
for n in w-own w-busy; do so_roster_row "$RU" "$n" ".bionic/docs/record/never-$n.md"; done
ru_run "$SID" w-own a.test.sh; ru_run "$SID" w-own b.test.sh; ru_run "$SID" w-busy c.test.sh; ru_run "${SID%f}0" w-own d.test.sh
for n in landing follow -; do
  sleep 600 & RU_ALL="$RU_ALL $!"; [ "$n" = - ] || printf 'kind=%s\nwho=%s:w-own\nholder=%s:\n' "$n" "$SID" "$!" > "$BIONIC_GATE_DIR/requests/${#RU_ALL}"
done
plant_live "$RUTR" stale w-own w-busy
expect_eq "(sr1) with no agent stopped the tick names no run" "decided" "$(ru_named)"
so_call 2026-09-05T00:54:00.000Z toolu_ru1 TaskStop '{"task_id":"w-own"}' >> "$RUTR"
expect_eq "(sr2) w-own stopped, the tick names its two runs and no other, and ends none" \
  "decided w-own:a.test.sh w-own:b.test.sh uuuuuuu" "$(ru_named) $(ru_up)"
run_orders_cfg "$RU" stopped w-own
expect_eq "(sr3) stopped ends both, never another agent's, another session's w-own's, the landing, the follower or an unbooked process" \
  "0 --uuuuu decided" "$ST $(ru_up) $(ru_named)"

section "§STOPPED-CLOSES: a recorded stop closes the entry on an old list; with none recorded the refusal names the next command"
# fails-when: a recorded stop is refused for an old list; the refusal names no command.
expect_eq "(sc1) w-own closed on the old list" "1" "$(/usr/bin/grep -c 'name=w-own|by=human|reason=abandoned' "$RU_ACKS")"
so_call 2026-08-04T00:00:00.000Z toolu_ru2 TaskStop '{"task_id":"w-busy"}' >> "$RUTR"
run_orders_cfg "$RU" stopped w-busy
expect_eq "(sc2) a stop before the launch is none: refused with the next command" "2 yes --uuuuu" \
  "$ST $(case "$ERR" in (*TaskStop*ListAgents*"bash $HERE/stop-orders.sh stopped w-busy") echo yes ;; esac) $(ru_up)"
( cd "$RU" && CLAUDE_CODE_SESSION_ID="$SID" bash "$SWEEPER" ack w-busy ) >/dev/null 2>&1
expect_eq "(sc3) a closed row's run is named" "decided w-busy:c.test.sh" "$(ru_named)"
so_roster_row "$RU" w-claim ".bionic/docs/record/never-c.md" "" "" "claim-$$.test.sh"; ru_run "$SID" w-claim "claim-$$.test.sh"
so_call 2026-09-05T00:55:00.000Z toolu_ru3 TaskStop '{"task_id":"w-claim"}' >> "$RUTR"
run_orders_cfg "$RU" stopped w-claim
expect_eq "(sc4) a claimed process that was its own run ends with it, and the entry closes" "0 --uuuuu- 1" \
  "$ST $(ru_up) $(/usr/bin/grep -c 'name=w-claim|' "$RU_ACKS")"
# fails-when: a reader cuts a name at its space, or a run line names the agent other than as typed.
git -C "$RU" commit -q --allow-empty -m x
so_roster_row "$RU" "w sp" ".bionic/docs/record/never-s.md"; ru_run "$SID" "w sp" e.test.sh
( cd "$RU" && CLAUDE_CODE_SESSION_ID="$SID" bash "$SWEEPER" ack "w sp" ) >/dev/null 2>&1; qd_tick "$RU"
expect_contains "(sr4) a closed row named with a space: the tick names its run under the whole name" \
  "NOTIFY w sp — stopped or closed, and its run e.test.sh goes on" "$OUT"
( cd "$RU" && CLAUDE_CODE_SESSION_ID="$SID" bash "$HERE/session-poker.sh" stop-run "w sp" --why over ) >/dev/null 2>&1
expect_eq "(sr5) stop-run by that name ends it" "0 --uuuuu--" "$? $(ru_up)"
( cd "$RU" && CLAUDE_CODE_SESSION_ID="$SID" bash "$HERE/../payload/scripts/booked.sh" --detach --agent "w sp" -- true ) >/dev/null 2>&1
expect_eq "(sr6) a detached run's line names that agent as typed, as its dispatch line does" "1" \
  "$(/usr/bin/grep -c '|agent=w sp|' "$(run_log "$(qd_plan "$RU")")")"
kill $RU_ALL 2>/dev/null; wait $RU_ALL 2>/dev/null

section "§LANDED: stopped on a landed row needs no panel reading (AC-15.2)"
# FIXTURE FIDELITY: the mark by the roster's one marker (`so_mark`); a metadata root of its own holds no transcript, so
# no panel reading exists (the shared root's planted ones answer for this session's id). The section is the suite's last.
# fails-when: it refuses for want of a panel reading.
R8CFG="$SANDBOX/landed-cfg"; mkdir -p "$R8CFG/projects"
RL="$(make_repo stopped-landed)"
so_roster_row "$RL" w-landed ".bionic/docs/record/never-l.md" "" "w-landed@session-6c85684c"
so_mark "$RL" w-landed 0123456789abcdef0123456789abcdef01234567
so_roster_row "$RL" w-unmarked ".bionic/docs/record/never-u.md" "" "w-unmarked@session-6c85684c"
run_orders_cfg "$RL" stopped w-unmarked
expect_eq "(ld0) an unmarked row with no panel reading is refused for want of one (exit 2)" "2 yes" \
  "$ST $(printf '%s' "$OUT$ERR" | grep -qF 'no fresh panel reading' && echo yes)"
run_orders_cfg "$RL" stopped w-landed
expect_status "(ld1) a landed row with no panel reading closes (exit 0)" 0 "$ST"
expect_contains "(ld1) …acked by the sweeper, reason landed" "|name=w-landed|by=human|reason=landed" \
  "$(cat "$RL/.bionic/tmp/sweeper-$SID.state" 2>/dev/null)"
run_orders_cfg "$RL" stopped w-landed
expect_eq "(ld2) once closed, as the landing closes it, stopped still answers (exit 0), with no second ack" "0 1" \
  "$ST $(grep -c '|event=ack|.*|name=w-landed|' "$RL/.bionic/tmp/sweeper-$SID.state")"

finish
