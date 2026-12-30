#!/bin/bash
# tests/notify.test.sh — THE PERSON'S LEDGER AND THE ONE SENDER.
# The person's ledger (payload/scripts/lib/owed.sh, `.bionic/tmp/owed-<session>.state`) is written by the sources that
# leave the person a decision (the Step puts, the tick's GATE) and closed by the verbs that record the answer; one sender
# (payload/scripts/lib/notify.sh) is called by the watcher's pass and the tick once per open item, never by the turn end.
# `curl` is a stub on PATH that counts its calls and records each one's title and body; HOME and CLAUDE_CONFIG_DIR are
# scratch and the session id is the fixture's, so no real channel file, cron.env or live store is touched. Fixtures are
# built from the shapes the shipped code writes; the channel file and cron.env are synthesized to the shape the brief names.
# Usage: bash tests/notify.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/poker-helpers.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/notify-channel.sh"
. "$(dirname "$0")/lib/newest-bash.sh"

command -v jq >/dev/null 2>&1 || { echo "notify: jq absent — suite cannot run"; exit 1; }

POKER="${BIONIC_HOOKS_DIR}/session-poker.sh"
STOP_HOOK="${BIONIC_HOOKS_DIR}/stop.sh"
PREFLIGHT="${BIONIC_HOOKS_DIR}/dispatch-preflight.sh"
NT_LIB="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"
. "$(dirname "$0")/session-poker.prelude.sh"


NT_HOME="$TMPROOT/home"
mkdir -p "$NT_HOME"
export HOME="$NT_HOME"
NT_BIN="$TMPROOT/bin"
mkdir -p "$NT_BIN"
export NT_CALLS="$TMPROOT/curl.calls"
: > "$NT_CALLS"
cat > "$NT_BIN/curl" <<'STUB'
#!/bin/bash
url="" title="" body="" prio=""
while [ $# -gt 0 ]; do
  case "$1" in
    -d|--data|--data-raw|--data-binary) body="$2"; shift 2 ;;
    -H) case "$2" in Title:*) title="${2#Title: }" ;; Priority:*) prio="${2#Priority: }" ;; esac; shift 2 ;;
    --max-time|-m|-o|--output) shift 2 ;;
    http*) url="$1"; shift ;;
    *) shift ;;
  esac
done
printf 'url=%s|title=%s|body=%s|prio=%s\n' "$url" "$title" "$(printf '%s' "$body" | tr '\n' ' ')" "$prio" >> "$NT_CALLS"
# NT_CURL_KILL=1: the caller is killed mid-send, after this call is recorded.
[ -z "${NT_CURL_KILL:-}" ] || kill -9 "$PPID"
exit "${NT_CURL_RC:-0}"
STUB
chmod +x "$NT_BIN/curl"
export PATH="$NT_BIN:$PATH"
export NT_CURL_RC=0

nt_calls() { /usr/bin/grep -c '^url=' "$NT_CALLS" 2>/dev/null | tr -d ' ' || true; }
nt_last()  { tail -1 "$NT_CALLS" 2>/dev/null; }

# nt_owed <repo> <function> [args...] -> the shipped owed.sh's answer in that repo for the fixture session, run as a hook runs it.
NT_BASH="$(ht_newest_bash)"
nt_owed() {
  local repo="$1"; shift
  ( cd "$repo" && CLAUDE_CODE_SESSION_ID="$SID" "$NT_BASH" -uc '. "$1/owed.sh" && shift && "$@"' _ "$NT_LIB" "$@" ) 2>/dev/null
}

# nt_stop <repo> [event] [stop_hook_active] -> NT_OUT, NT_RC: the real Stop hook, fed the platform's payload, in the scratch home.
NT_TX="$TMPROOT/stop-transcript.jsonl"
printf '{"type":"user","timestamp":"2026-10-11T00:00:00.000Z","message":{"role":"user","content":"go"}}\n' > "$NT_TX"
nt_stop() {
  local d="$1" ev="${2:-Stop}" sha="${3:-false}" payload
  payload=$(jq -nc --arg c "$d" --arg t "$NT_TX" --arg s "$SID" --arg e "$ev" --argjson a "$sha" \
    '{session_id:$s,transcript_path:$t,cwd:$c,hook_event_name:$e,stop_hook_active:$a,background_tasks:[]}')
  NT_OUT=$(cd "$d" && env CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$SID" bash "$STOP_HOOK" \
    <<< "$payload" 2>"$TMPROOT/stop.err")
  NT_RC=$?
}

# nt_pass <repo> -> RC: one pass of the watcher, `session-poker.sh tick --watch`, the one sender of the person's asks.
nt_pass() { poke "$1" tick --watch; }

nt_card() {  # <repo> <step0-3> -> NT_OUT, NT_RC: that step's put, which opens its ask
  local s="$2"; [ "$s" != step3 ] || s=plan
  NT_OUT=$(cd "$1" && CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER" put "$s" 2>&1 0<&-)
  NT_RC=$?
}

# the run fixture: a bound plan below Step 3 with its requirements and spec of one shared stem, one pending row reading approval:release
nt_run() {
  local r p s q
  r="$(make_repo "$1")"
  p="$r/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
  q="$r/.bionic/docs/specs/epic-99-fixture/wave-01-fixture.requirements.md"
  s="$r/.bionic/docs/specs/epic-99-fixture/wave-01-fixture.spec.md"
  mkdir -p "${p%/*}" "${q%/*}"
  cat > "$p" <<'FIXEOF'
---
governing-skill: superpowers:writing-plans
canonical_sdlc_version: 15
sdlc-step: 3
walk: exempt
architecture: exempt
architecture-reason: small
rigor: double
fix-forecast: 3
parallel-budget: writers=8 suites=4 worktrees=32 test_jobs=8 source=user
working-branch: wave/99-fixture
integration-branch: main
base-sha: abc1234
---

# fixture wave 99 · plan

## Goal

Land the fixture's two requirements under the fixture spec's design.

## Tasks

| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
| T1 | 4 | build | REQ-1: the first task. It makes the first requirement true. complexity: standard | approval:release | 30 | REQ-1 | lib/first.sh | — |

## Test design

| Requirement | Approach | Criterion | Test type | Test | Fails when |
|---|---|---|---|---|---|
| REQ-1 | fixture | AC-1.1 | hermetic | `tests/a.test.sh` | it does not hold |
FIXEOF
  plan_fixture_reuse "$p" || return 1
  mkdir -p "$r/.bionic/docs/record/wave-01-fixture"
  printf 'run/v1|ev=step|n=%s|at=2026-10-11T00:0%s:00Z\n' 1 1 2 2 3 3 > "$(run_log "$p")"
  cat > "$q" <<'FIXEOF'
---
sdlc-step: 1
working-branch: wave/99-fixture
integration-branch: main
base-sha: abc1234
---

# fixture wave 99 · requirements

## Goal

Ship the fixture wave so the cards have an artifact to read.

## Not Doing

- The excluded item: why it is out.

## Requirements and acceptance criteria

### REQ-1 — the first requirement

The fixture does the one thing the cards need to draw.

provenance: user 2026-10-11 "do the thing"
- AC-1.1 the first criterion. Fails when: it does not hold.
FIXEOF
  cat > "$s" <<'FIXEOF'
---
sdlc-step: 2
working-branch: wave/99-fixture
integration-branch: main
base-sha: abc1234
---

# fixture wave 99 · spec

## Goal

Answer the fixture's requirement with a design small enough to read whole.

## Design

### 1. Domain model

- **Fixture** — a file this suite writes and reads back.

### 3. Ownership table

| concept | owning module (SSoT) | rendering surfaces | agreement test |
|---|---|---|---|
| first thing | `lib/first.sh` | `card.sh` rows | `tests/first.test.sh` |

## Test design

| Requirement | Approach | Criterion | Test type | Test | Fails when |
|---|---|---|---|---|---|
| REQ-1 | source pin | AC-1.1 | static | `tests/run.sh --only first.test.sh` new § PIN → the pin stands | the pin is gone |
FIXEOF
  bound_marker "$r" "$SID" "$p"
  ( cd "$r" && git add -f .bionic/docs && git commit -qm fixture ) >/dev/null 2>&1
  printf '%s' "$r"
}
nt_plan() { printf '%s/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md' "$1"; }
nt_req()  { printf '%s/.bionic/docs/specs/epic-99-fixture/wave-01-fixture.requirements.md' "$1"; }
# nt_current <repo> <step> -> the fixture's run at that step: a put opens its step's ask only while that is the run's current step.
nt_current() { bash -c '. "$1/proof.sh" && proof_step_event "$2" "$3"' _ "$NT_LIB" "$(nt_plan "$1")" "$2"; }
nt_card_at() {
  nt_current "$1" "$2"; nt_card "$1" "$3"; nt_current "$1" 3
}
nt_spec() { printf '%s/.bionic/docs/specs/epic-99-fixture/wave-01-fixture.spec.md' "$1"; }

section "§ONCE: a turn that ends blocked sends one notification, and only one per block (AC-2.2)"
export CLAUDE_CONFIG_DIR="$SP_CONFIG_DIR"
channel_on "$CLAUDE_CONFIG_DIR"
RO="$(nt_run nt-once)"
: > "$NT_CALLS"

nt_card_at "$RO" 1 step1 "$(nt_req "$RO")"
expect_eq "N1 the Step-1 put passes (exit 0)" "0" "$NT_RC"
N_LIST="$(nt_owed "$RO" owed_list)"
expect_nonempty "N1b the store reader answers: the put opened an item (the extractor works)" "$N_LIST"
expect_contains "N1c …keyed approve:step1" "approve:step1" "$(printf '%s\n' "$N_LIST" | cut -f1)"
expect_eq "N1d …and it is unsent" "approve:step1" "$(nt_owed "$RO" owed_unsent)"
expect_eq "N1e a put sends nothing by itself" "0" "$(nt_calls)"

nt_stop "$RO"
expect_eq "N2 the Stop that ends the blocked turn sends nothing: a turn end never sends" "0" "$(nt_calls)"
expect_eq "N2-0 …and leaves the item unsent" "approve:step1" "$(nt_owed "$RO" owed_unsent)"
nt_pass "$RO"
expect_eq "N2a AC-2.2 the watcher's pass after it sends exactly one notification" "1" "$(nt_calls)"
expect_contains "N2b …to the topic named in cron.env, never stored in the channel file" \
  "url=https://ntfy.sh/fixture-topic-123|" "$(nt_last)"
expect_contains "N2c …under the declared title prefix" "|title=bionic-fixture " "$(nt_last)"
expect_regex "N2c2 …with ONE space between the prefix and the title, not two" '[|]title=bionic-fixture [^ ]' "$(nt_last)"
expect_eq "N2d …and the item is marked sent: nothing is unsent" "" "$(nt_owed "$RO" owed_unsent)"
expect_contains "N2e …while it stays open (the block is unresolved)" "approve:step1" "$(nt_owed "$RO" owed_list | cut -f1)"
expect_regex "N2f the bound session's store is its run's log under record/" \
  '/\.bionic/docs/record/wave-01-fixture/run\.log$' "$(nt_owed "$RO" owed_file)"
expect_contains "N2g …where the pass stamped the item it sent" "|key=approve:step1|state=open|sent=20" \
  "$(nt_owed "$RO" owed_lines)"

nt_stop "$RO"; nt_pass "$RO"
expect_eq "N3 AC-2.2 a later turn and pass on the same unresolved block send nothing" "1" "$(nt_calls)"
nt_card_at "$RO" 1 step1 "$(nt_req "$RO")"
nt_pass "$RO"
expect_eq "N3a …nor does the same put again (the open is idempotent per key)" "1" "$(nt_calls)"
nt_stop "$RO" Stop true; nt_pass "$RO"
expect_eq "N3b …nor a re-entry Stop and the pass after it" "1" "$(nt_calls)"

nt_owed "$RO" owed_open --answers approved approve:release "approval: release" 'Approve release?' >/dev/null
expect_eq "N4 a second open key is unsent" "approve:release" "$(nt_owed "$RO" owed_unsent)"
nt_stop "$RO" SubagentStop; nt_stop "$RO"
expect_eq "N4a an agent's stop and the person's turn end send nothing" "1" "$(nt_calls)"
nt_pass "$RO"
expect_eq "N4b the next pass sends it: one more, not two (the first key is already sent)" "2" "$(nt_calls)"
expect_contains "N4c …with its own line, its answer named since the put's open ask takes the bare one" "body=D2 · Approve release? Reply \"release: approved\"." "$(nt_last)"

nt_card_at "$RO" 2 step2 "$(nt_spec "$RO")"
expect_eq "N6 the Step-2 put passes (exit 0)" "0" "$NT_RC"
N_KEYS="$(nt_owed "$RO" owed_list | cut -f1)"
expect_contains "N6a …it opens approve:step2" "approve:step2" "$N_KEYS"
expect_absent "N6b …and closes approve:step1: a later step is put only once the earlier one is answered" "approve:step1" "$N_KEYS"
nt_stop "$RO"; nt_pass "$RO"
expect_eq "N7 AC-2.2 a new key sends one" "3" "$(nt_calls)"
nt_pass "$RO"
expect_eq "N7b …and once" "3" "$(nt_calls)"

nt_card "$RO" step3 "$(nt_plan "$RO")"
expect_eq "N8 the Step-3 put passes (exit 0)" "0" "$NT_RC"
[ "$NT_RC" = 0 ] || printf '%s\n' "$NT_OUT" | head -6 | sed 's/^/      the put said: /'
expect_eq "N8a …and its item is unsent" "approve:step3" "$(nt_owed "$RO" owed_unsent)"
poke "$RO" approve plan; N_KEYS="$(nt_owed "$RO" owed_list | cut -f1)"; nt_stop "$RO"; nt_pass "$RO"
expect_eq "N8b a plan approved before the turn ended owes nothing: its approval closes the step items and the pass sends none" \
  "3" "$(nt_calls)"
expect_absent "N8c …approve:step3 is closed" "approve:step3" "$N_KEYS"
expect_absent "N8d …and approve:step2 with it" "approve:step2" "$N_KEYS"


section "§SOURCES: a tick deciding GATE sends one notification per request (AC-2.3, the tick half)"
NS_CFG="$(fake_config_dir nt-gate)"
export CLAUDE_CONFIG_DIR="$NS_CFG"
mkdir -p "$NS_CFG/bionic"; printf '80\n' > "$NS_CFG/bionic/share"
channel_on "$NS_CFG"
NS_TR="$NS_CFG/projects/-fixture-project/$SID.jsonl"
plant_answer "$NS_TR" fresh "busy:running"
gate_of() { printf '%s/.bionic/tmp/gate-%s.state' "$1" "$SID"; }
gate_line() {
  printf 'gate/v1|at=2026-10-11T00:00:00Z|session=%s|asker=%s|category=%s|head=%s\n' "$SID" "$1" "$2" "$3"
}
nt_world() {
  local r; r="$(make_repo "$1")"; new_roster "$r"; bound_ago "$r"
  add_row "$r" name=busy deliverable="$r/never-written.md" duration="4 hours" launched_at="$(iso_ago 60)"
  printf '%s' "$r"
}
RS="$(nt_world nt-gate)"
: > "$NT_CALLS"
gate_line busy leaves-the-machine "git push origin wave/99-fx" >> "$(gate_of "$RS")"
poke "$RS" tick
expect_eq "S1 precondition: the tick decides NOTIFY on the gate request (exit 0)" "0" "$RC"
expect_eq "S2 AC-2.3 the tick that raises the GATE sends one notification" "1" "$(nt_calls)"
expect_contains "S2a …carrying the GATE line it printed" \
  "body=poker: GATE busy — leaves-the-machine: git push origin wave/99-fx" "$(nt_last)"
expect_contains "S2b …and the request is on the person's ledger" "gate:" "$(nt_owed "$RS" owed_list | cut -f1)"
poke "$RS" tick
expect_eq "S3 the next tick does not raise it again, and sends nothing" "1" "$(nt_calls)"
gate_line lead credentials "cat ~/.ssh/id_ed25519" >> "$(gate_of "$RS")"
poke "$RS" tick
expect_eq "S4 a new request raises again and sends one, only its own" "2" "$(nt_calls)"
expect_contains "S4a …the new request's line" "body=poker: GATE lead — credentials: cat ~/.ssh/id_ed25519" "$(nt_last)"

# THE GATE ITEM'S CLOSER: a gate item is closed when its request no longer stands. The positive (two open, two sent) is read first.
RG="$(nt_world nt-gate-close)"
: > "$NT_CALLS"
gate_line busy leaves-the-machine "git push origin wave/99-fx" >> "$(gate_of "$RG")"
gate_line lead credentials "cat ~/.ssh/id_ed25519" >> "$(gate_of "$RG")"
poke "$RG" tick
expect_eq "C1 two requests raised: the tick sent two" "2" "$(nt_calls)"
NG_OPEN="$(nt_owed "$RG" owed_list | cut -f1 | /usr/bin/grep '^gate:')"
expect_eq "C1a …and both are open on the person's ledger (the reader sees them)" "2" "$(printf '%s\n' "$NG_OPEN" | /usr/bin/grep -c .)"
NG_FIRST="$(printf '%s\n' "$NG_OPEN" | sed -n 1p)"; NG_SECOND="$(printf '%s\n' "$NG_OPEN" | sed -n 2p)"
gate_line lead credentials "cat ~/.ssh/id_ed25519" > "$(gate_of "$RG")"
poke "$RG" tick
expect_eq "C2 AC-2.3 the request that left the gate file is closed, and only it" "$NG_SECOND" \
  "$(nt_owed "$RG" owed_list | cut -f1 | /usr/bin/grep '^gate:')"
expect_ne "C2a …(the closed one was the first)" "$NG_FIRST" "$NG_SECOND"
expect_eq "C2b closing sends nothing" "2" "$(nt_calls)"
rm -f "$(gate_of "$RG")"
poke "$RG" tick
expect_eq "C3 the gate file gone: the last gate item closes" "0" \
  "$(nt_owed "$RG" owed_list | cut -f1 | /usr/bin/grep -c '^gate:')"
expect_eq "C3a …and nothing was sent for it" "2" "$(nt_calls)"
gate_line lead credentials "cat ~/.ssh/id_ed25519" >> "$(gate_of "$RG")"
poke "$RG" tick
expect_eq "C4 the same request raised again after it cleared is a new need, and sends once more" "3" "$(nt_calls)"
expect_eq "C4a …on the ledger again" "1" "$(nt_owed "$RG" owed_list | cut -f1 | /usr/bin/grep -c '^gate:')"

# CLOSE-OUT'S DELIVERY: a run delivered at close sends one notification, once, on tests/lib/close-out-fixture.sh's fixture.
. "$(dirname "$0")/lib/close-out-fixture.sh" || { echo "notify.test.sh: cannot load lib/close-out-fixture.sh"; exit 1; }
REPO_ROOT="$BIONIC_SCRIPTS_DIR"
SCRIPT="$REPO_ROOT/payload/scripts/close-out.sh"
PLAN_REL=".bionic/docs/plans/epic-fx/wave-01-fixture.plan.md"; LOG_REL=".bionic/docs/record/wave-01-fixture/run.log"
UNITS_LIB="$REPO_ROOT/payload/scripts/lib/units.sh"
SANDBOX="$(cd "$(mktemp -d "$TMPROOT/co.XXXXXX")" && pwd -P)"
SB_HOME="$SANDBOX/home"; mkdir -p "$SB_HOME/.claude"
CO_SIDA="nt-closeout-session-a1a1a1a1"
channel_on "$SB_HOME/.claude"

PD="$(co_fixture nt-deliver)"; advance_to "$PD" 8
: > "$NT_CALLS"
run_close_as "$CO_SIDA" "$PD" check
expect_eq "D1 precondition: check reaches the end (exit 0) and sends nothing" "0:0" "$CO_RC:$(nt_calls)"
run_close_as "$CO_SIDA" "$PD" run
expect_eq "D2 the close runs to delivered (exit 0)" "0" "$CO_RC"
expect_contains "D2a …and prints the delivered line" "step9: delivered:" "$CO_OUT"
expect_eq "D3 AC-2.3 the delivered run sent one notification" "1" "$(nt_calls)"
expect_contains "D3a …naming the delivery in its title" "delivered: wave-01-fixture|body=" "$(nt_last)"
expect_contains "D3d …under the channel's title prefix" "title=bionic-fixture" "$(nt_last)"
expect_contains "D3b …and carrying the run's name in the body" "wave-01-fixture" "$(nt_last)"
expect_contains "D3c …to the topic cron.env names, read at send time" "https://ntfy.sh/fixture-topic-123" "$(nt_last)"
run_close_as "$CO_SIDA" "$PD" run
expect_contains "D4 a second run says the run is already closed" "already closed" "$CO_OUT"
expect_eq "D4a …and sends nothing more" "1" "$(nt_calls)"

: > "$NT_CALLS"
channel_off "$SB_HOME/.claude"
PN="$(co_fixture nt-nochannel)"; advance_to "$PN" 8
run_close_as "$CO_SIDA" "$PN" run
expect_eq "D5 AC-2.5 with no channel the close still delivers (exit 0)" "0" "$CO_RC"
expect_contains "D5a …to the same delivered line" "step9: delivered:" "$CO_OUT"
expect_eq "D5b …and sends nothing" "0" "$(nt_calls)"
expect_eq "D5c …and writes no ledger under .bionic/tmp (none for a channel nobody declared)" "0" \
  "$(find "$PN/.bionic/tmp" -mindepth 1 -maxdepth 1 -name 'owed-*.state' | wc -l | tr -d ' ')"

channel_on "$SB_HOME/.claude"
export NT_CURL_RC=7
PF="$(co_fixture nt-failing)"; advance_to "$PF" 8
run_close_as "$CO_SIDA" "$PF" run
expect_eq "D6 AC-2.5 a delivery send that fails does not fail the close (exit 0)" "0" "$CO_RC"
expect_contains "D6a …and the delivered line is printed" "step9: delivered:" "$CO_OUT"
expect_eq "D6b …the send was attempted (the failing stub was reached)" "1" "$(nt_calls)"
export NT_CURL_RC=0

# THE WIPE SPARES A LIVE NEIGHBOUR'S LEDGER: close-out's tmp wipe keeps a running neighbour's open items and removes a dead one's.
channel_off "$SB_HOME/.claude"
CO_SIDB="nt-closeout-session-b2b2b2b2"; CO_SIDD="nt-closeout-session-d4d4d4d4"
PW="$(co_fixture nt-wipe)"; advance_to "$PW" 8
plant_tmp_session "$PW" "$CO_SIDA"
for _s in "$CO_SIDA" "$CO_SIDB" "$CO_SIDD"; do
  OWED_SID="$_s" nt_owed "$PW" owed_open approve:release "approval: release" "Approve release?"
done
sleep 300 &
NT_LIVE_PID=$!
mkdir -p "$SB_HOME/.claude/sessions"
jq -nc --arg sid "$CO_SIDB" --argjson pid "$NT_LIVE_PID" --arg cwd "$PW" '{sessionId:$sid,pid:$pid,cwd:$cwd}' \
  > "$SB_HOME/.claude/sessions/${CO_SIDB}.json"
expect_eq "W0 precondition: all three sessions' stores are planted" "yes yes yes" \
  "$(for _s in $CO_SIDA $CO_SIDB $CO_SIDD; do [ -f "$PW/.bionic/tmp/owed-$_s.state" ] && printf 'yes ' ; done | sed 's/ $//')"
run_close_as "$CO_SIDA" "$PW" run
expect_eq "W1 the close runs (exit 0)" "0" "$CO_RC"
expect_eq "W2 AC-2.3 the live neighbour's owed store survives the wipe" "yes" \
  "$([ -f "$PW/.bionic/tmp/owed-$CO_SIDB.state" ] && echo yes || echo no)"
expect_eq "W2a …with its open item" "approve:release" "$(OWED_SID="$CO_SIDB" nt_owed "$PW" owed_list | cut -f1)"
expect_eq "W3 this session's own store is removed, like the rest of its state" "no" \
  "$([ -f "$PW/.bionic/tmp/owed-$CO_SIDA.state" ] && echo yes || echo no)"
expect_eq "W3a …and a dead session's store is removed" "no" \
  "$([ -f "$PW/.bionic/tmp/owed-$CO_SIDD.state" ] && echo yes || echo no)"
kill -9 "$NT_LIVE_PID" 2>/dev/null

section "§ASKS: a named approval a row waits on opens one item, at the tick and at the dispatch wall (T35; AC-2.2)"
# The tick prints `WAIT <id> — approval:<name>` for a row whose only unmet read is an approval; the dispatch wall refuses it
# naming the approve verb. Both open `approve:<name>`; a row that also waits on other work opens nothing.
export CLAUDE_CONFIG_DIR="$NS_CFG"
channel_on "$NS_CFG"
nk_world() {
  local r; r="$(make_repo "$1")"; new_roster "$r"
  s47_plan "$r" 2 \
    "| T1 | 4 | build | in flight | implementor | — | 30 | REQ-x | payload/x.sh | active | |" \
    "| T4 | 4 | build | waits on the release approval | implementor | approval:release | 15 | REQ-x | payload/z.sh | pending | |" \
    "| T5 | 4 | build | waits on two | implementor | approval:doctrine-growth, T1 | 20 | REQ-x | payload/y.sh | pending | |" ${2:+"$2"} >/dev/null
  ( cd "$r" && git add -f .bionic/docs && git commit -qm fixture ) >/dev/null 2>&1
  printf '%s' "$r"
}
nk_reply() { nt_owed "$1" owed_list | awk -F'\t' -v k="$2" '$1 == k { print $4 }'; }
RK="$(nk_world nt-ask-approval)"
: > "$NT_CALLS"
poke_pressure "$RK" 8192 1.0 tick
expect_eq "AK1 precondition: the tick prints the release's WAIT, the approval its only unmet read" \
  "poker: WAIT T4 — approval:release" "$(s47_lines WAIT | /usr/bin/grep '^poker: WAIT T4 ')"
expect_contains "AK1a precondition: …and T5's WAIT names its approval beside a row's write" \
  "approval:doctrine-growth" "$(s47_lines WAIT | /usr/bin/grep '^poker: WAIT T5 ')"
NK_KEYS="$(nt_owed "$RK" owed_list | cut -f1)"
expect_contains "AK2 AC-2.2 the WAIT on an approval opens an item keyed approve:<name>, the approve verb's key" \
  "approve:release" "$NK_KEYS"
expect_absent "AK2a …and the row that also waits on other work opens none (same reader)" "approve:doctrine-growth" "$NK_KEYS"
expect_eq "AK2b …carrying the line the tick printed, and the answer it records" 'D1 · poker: WAIT T4 — approval:release Reply "approved".' "$(nk_reply "$RK" approve:release)"
expect_eq "AK2c the tick sends nothing for it by itself" "0" "$(nt_calls)"
nt_stop "$RK"
expect_eq "AK3 the Stop that ends the blocked turn sends nothing" "0" "$(nt_calls)"
nt_pass "$RK"
expect_eq "AK3a the watcher's pass sends one notification while T1 still works" "1" "$(nt_calls)"
expect_contains "AK3b …carrying the WAIT line" "body=D1 · poker: WAIT T4 — approval:release" "$(nt_last)"
poke_pressure "$RK" 8192 1.0 tick
nt_stop "$RK"; nt_pass "$RK"
expect_eq "AK4 a later turn and pass on the same unresolved approval send nothing" "1" "$(nt_calls)"
expect_eq "AK4a …and the store holds one open item for it, not two" "1" \
  "$(nt_owed "$RK" owed_list | cut -f1 | /usr/bin/grep -c '^approve:release$')"

# THE DISPATCH WALL: a dispatch refused because the approval is not recorded opens the same key, in a fresh world.
RKP="$(nk_world nt-ask-preflight)"
poke_bind "$RKP"
expect_eq "AK6 precondition: the store is empty before the dispatch" "" "$(nt_owed "$RKP" owed_list)"
# nk_pre <repo> -> the preflight's both streams on NK_PAYLOAD, as the fixture session holding a marker key.
nk_pre() { ( cd "$1" && env CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$SID" ANTHROPIC_API_KEY=sk-fixture-marker bash "$PREFLIGHT" <<< "$NK_PAYLOAD" 2>&1 ); }
NK_PAYLOAD=$(jq -nc --arg c "$RKP" --arg s "$SID" \
  '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"Agent",tool_input:{description:"T4",prompt:"do T4\nRow: T4",subagent_type:"bionic:implementor",name:"w99-T4"}}')
NK_OUT="$(nk_pre "$RKP")"
expect_contains "AK6a precondition: the wall refuses the dispatch for the approval" "row T4 waits for approval:release" "$NK_OUT"
expect_contains "AK6b AC-2.2 the refusal opens approve:release" "approve:release" "$(nt_owed "$RKP" owed_list | cut -f1)"
expect_contains "AK6c …carrying the refusal's line" "row T4 waits for approval:release" "$(nk_reply "$RKP" approve:release)"
nk_pre "$RKP" >/dev/null
RKS="$(nk_world nt-ask-standing "| T6 | 4 | build | x | implementor | approval:deploy-web | 15 | REQ-x | payload/w.sh | pending | |")"
KL="$(run_log "$(nt_plan "$RKS")")"
# An early yes lists each approval with the row waiting on it at that row's sum (lib/owed.sh `owed_waiting`).
KC="$(bash -c '. "$1/roots.sh" && . "$1/owed.sh" && owed_waiting "$2"' _ "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib" "$(nt_plan "$RKS")" | awk -F'\t' '$1 == "deploy-web" { print $1 ":" $2 ":" $3 }')"
expect_contains "AK7-0 setup: T6 is read waiting on approval:deploy-web" "deploy-web:T6:" "$KC"
printf 'run/v1|ev=approval|key=standing.1|by='"$GIT_AUTHOR_NAME"'|scope=approval:deploy-web|covers=%s|said=yes|at=2026-10-11T00:00:00Z\n' "$KC" >> "$KL"
seal_fixture "$(nt_plan "$RKS")" "$KL"
poke_bind "$RKS"
NK_PAYLOAD="$(jq -c --arg c "$RKS" '.cwd = $c | .tool_input |= (.description = "T6" | .prompt = "do T6\nRow: T6" | .name = "w99-T6")' <<< "$NK_PAYLOAD")"
NK_OUT="$(nk_pre "$RKS")"
expect_eq "AK7 a covered dispatch: no approval refusal, one approval line naming the standing approval, no ask open" \
  "1|0|1|" "$(printf '%s' "$NK_OUT" | /usr/bin/grep -c 'names no deliverable')|$(printf '%s' "$NK_OUT" | /usr/bin/grep -c 'waits for approval')|$(/usr/bin/grep -c 'key=deploy-web|by=standing.1' "$KL")|$(nt_owed "$RKS" owed_list)"

# THE COMMIT WALL'S ASKS: from Step 6 the evidence gate refuses a commit for a question whose newest reading failed, and the
# matrix arm refuses for a row only the person can let go; hooks/bash-walls.sh opens `waive:<question>` or `waive:<AC>`,
# both closed by `waive`. A question with no reading asks the run, not the person. The world is built by
# tests/lib/bash-walls-world.sh, with the real hook.
. "$(dirname "$0")/lib/bash-walls-world.sh" || { echo "notify.test.sh: cannot load lib/bash-walls-world.sh"; exit 1; }
EG6_LIB="$NT_LIB/proof.sh"
CW_HOOK="${BIONIC_HOOKS_DIR}/bash-walls.sh"
RCW="$(mk_repo nt-ask-gate)"
H_EG6="$(git -C "$RCW" rev-parse HEAD)"
cw_world() {
  eg6_world "$@"
  bound_marker "$1" "$SID" "$EG6_PAGE" >/dev/null 2>&1
}
cw_commit() {
  cw_world "$@"
  cw_fire "$1"
}
cw_fire() {
  CW_ERR="$(jq -nc --arg s "$SID" --arg c "$1" \
      '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"Bash",tool_input:{command:"git commit -m x"},tool_use_id:"toolu_nt_ask"}' \
    | ( cd "$1" && env CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$SID" bash "$CW_HOOK" 2>&1 >/dev/null ))"
  CW_RC=$?
}
cw_open() { nt_owed "$1" owed_list | cut -f1 | sort | paste -sd, -; }
CW_READ="$(eg6_reading "$H_EG6" evidence pass)
$(eg6_reading "$H_EG6" adversarial pass)
$(eg6_reading "$H_EG6" structure pass)"
cw_commit "$RCW" "$(eg6_plan 6 wave "$CW_READ")"
expect_eq "AK-6 precondition: the plan with a passing reading of each question is admitted (exit 0)" "0" "$CW_RC"
expect_eq "AK-6p …and opens nothing" "" "$(cw_open "$RCW")"
CW_FAIL="$(eg6_reading "$H_EG6" evidence pass)
$(eg6_reading "$H_EG6" structure fail record/w27/structure-new.md)"
cw_commit "$RCW" "$(eg6_plan 6 wave "$CW_FAIL")"
expect_eq "AK-6a precondition: no adversarial reading and a failing structure one: refused (exit 2)" "2" "$CW_RC"
expect_contains "AK-6b …naming the failing question" "- structure: the newest review has not passed" "$CW_ERR"
expect_eq "AK-6 AC-4.1 the question refusal opens waive:structure, the waive verb's key, and nothing for the absent question" \
  "waive:structure" "$(cw_open "$RCW")"
expect_contains "AK-6d …carrying the refusal's line for it" "structure: the newest review has not passed (evidence=record/w27/structure-new.md)" \
  "$(nk_reply "$RCW" waive:structure)"
cw_commit "$RCW" "$(eg6_plan 6 wave "$CW_FAIL")"

# THE MATRIX ROW'S ASKS: every reading passes, so only the matrix speaks; each downgrade the person alone makes opens `waive:<AC>`.
cw_na() { EG6_AC=AC-1 EG6_EVIDENCE=n/a "$@" "$RCW" "$(eg6_plan 6 wave "$CW_READ")" live; }
cw_na cw_commit
expect_eq "AK-7 precondition: a T3 row whose evidence is n/a is refused (exit 2)" "2" "$CW_RC"
expect_contains "AK-7a …in the matrix arm's words" "AC-1 calls its evidence evidence n/a" "$CW_ERR"
expect_eq "AK-7 AC-4.1 the matrix-row ask opens waive:AC-1, the waive verb's key" \
  "waive:AC-1,waive:structure" "$(cw_open "$RCW")"
expect_contains "AK-7b …carrying the refusal's line" "AC-1 calls its evidence evidence n/a" "$(nk_reply "$RCW" waive:AC-1)"
# The ruling is demanded on the advance to 8: the evidence review at the head was waived, so the auditor's cell is REFUTED.
EG6_AC=AC-2 cw_commit "$RCW" "$(eg6_plan 8 wave "$CW_READ")" human \
  "run/v1|ev=proof|kind=review|head=$H_EG6|question=evidence|result=fail|scope=piece|reader=w-read|evidence=record/generic-evidence.md|at=2026-10-05T00:00:00Z" \
  "run/v1|ev=waiver|question=evidence|head=$H_EG6|by=$GIT_AUTHOR_NAME|said=ship it|at=2026-10-05T00:00:01Z" \
  'run/v1|ev=step|n=8|cleanup=n/a|at=2026-10-05T00:00:02Z' \
  'run/v1|ev=approval|key=AC-2|by='"$GIT_AUTHOR_NAME"'|said=the fixture works|at=2026-10-05T00:00:03Z'
expect_eq "AK-7c precondition: a user-confirmed T4 row under a REFUTED auditor cell is refused (exit 2)" "2" "$CW_RC"
expect_contains "AK-7d …naming the auditor's finding" "the auditor's finding on AC-2 stands" "$CW_ERR"
expect_eq "AK-7e AC-4.1 that ask opens waive:AC-2" "waive:AC-1,waive:AC-2,waive:structure" "$(cw_open "$RCW")"

# THE ANSWER CLOSES IT: `waive <AC> --why <why>` writes the criterion's waiver event, the person's, and closes
# `waive:<AC>`.
cw_na cw_world
POKE_BOUND=180 poke "$RCW" waive AC-1 --why 'the criterion waits on the next release'
expect_eq "AK-8 precondition: waive records the person's waiver of the criterion (exit 0)" "0" "$RC"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
expect_regex "AK-8 AC-4.1 …and closes the item the matrix ask opened" \
  '\|key=waive:AC-1\|state=closed\|by=waive(\||$)' "$(nt_owed "$RCW" owed_lines | /usr/bin/grep -F '|key=waive:AC-1|')"
expect_regex "AK-8b …its one fact a waiver event naming the criterion and its why, by the waiver's one writer" \
  '^run/v1\|ev=waiver\|ac=AC-1\|.*by='"$GIT_AUTHOR_NAME"'\|why=the criterion waits on the next release\|' \
  "$(cat "$(run_log "$EG6_PAGE")" | grep '|ev=waiver|ac=')"
expect_eq "AK-8a …and no other: the question's and the other row's stay open" "waive:AC-2,waive:structure" "$(cw_open "$RCW")"

# RELEASING OVER A QUESTION SETTLES ITS FINDINGS: the yes closes the `finding:<record>#<n>` items of that question's
# readings with `waive:<question>`; a finding of another question stays open.
fx_waive() {  # <question> -> what the hook writes after the person's yes to a decision that releases over it
  st_log "$RFW" "run/v1|ev=decision|entry=L901|d=D99|verb=put|rec=1|why=x|grants=1=release-over:$FW_C1:7|over1=review:$1 it failed|at=2026-11-01T00:00:00Z" 'run/v1|ev=decision|entry=L902|d=D99|verb=ruled|said=1|by=p|at=2026-11-01T00:00:00Z'
  BIONIC_ROOT="$RFW" BIONIC_SID="$SID" bash -c '. "$1/loader.sh"; . "$1/acts.sh"; ACTS_USE=toolu_o; _acts_over_waive "$2" D99:7 1 p' _ "$NT_LIB" "$(fp_plan_path "$RFW")"
}
fp_repo() {
  local r="$FP_ROOT/$1"
  mkdir -p "$r"
  ( cd "$r" && git init -q . \
    && git checkout -q -b wave/01-fixture && git commit -q --allow-empty -m init ) >/dev/null 2>&1
  mkdir -p "$r/.bionic/tmp" "$r/.bionic/docs/$FP_REC" "$r/.bionic/docs/plans/epic-99-fixture" "$r/.bionic/docs/specs/epic-99-fixture"
  : > "$r/.bionic/tmp/engaged-$FP_SID.state"
  printf '%s' "$r"
}
fp_commit() {
  printf '%s\n' "$3" > "$1/$2"
  ( cd "$1" && git add -f "$2" && git commit -qm "$2: $3" ) >/dev/null 2>&1
  git -C "$1" rev-parse HEAD
}
fp_plan_path() { printf '%s/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md' "$1"; }
fp_plan() {
  local p r="$1" b="$2"; shift 2
  p="$(plan_fixture "$(fp_plan_path "$r")" wave "${FP_ROW:-| T1 | 4 | build | the first build | implementor | — | — | 30 | REQ-1 | a.sh | — | — | landed |}")" || return 1
  awk -v b="$b" '/^rigor: /{ print "rigor: double\nreview-cadence: once\nfix-policy: S1,S2-on\nfix-cap: 4"; next }
    /^multi_agent: /{ $0 = "multi_agent: true" } /^base-sha: /{ $0 = "base-sha: " b } { print }' "$p" > "$p.t" && mv "$p.t" "$p"
  printf '%s\n' "$@" >> "$(run_log "$p")"
  seal_fixture "$p" "$(run_log "$p")"
}
st_log() {  # <root> <line>... -> each appended to the run's log, sealed
  printf '%s\n' "${@:2}" >> "$(run_log "$(fp_plan_path "$1")")"; seal_fixture "$(fp_plan_path "$1")" "$(run_log "$(fp_plan_path "$1")")"
}
fp_record() {
  local r="$1" f="$2" q="$3" res="$4" rg="$5"; shift 5
  { printf 'question: %s\nresult: %s\nscope: piece\nreviewed: %s\n' "$q" "$res" "$rg"; printf '%s\n' "$@"; printf '\nwhat the reader found\n'; } \
    > "$r/.bionic/docs/$FP_REC/$f"
}
fp_proved() {
  printf 'run/v1|ev=proof|kind=review|head=%s|evidence=%s/%s|question=%s|reader=w-read|result=%s|scope=piece|at=2026-10-04T12:00:00Z' "$1" "$FP_REC" "$2" "$3" "$4"
}
FP_SID="$SID"; FP_REC="record/wave-01-fixture"
FP_ROOT="$TMPROOT/nt-findings"; mkdir -p "$FP_ROOT"
RFW="$(fp_repo findings)"
FW_B="$(git -C "$RFW" rev-parse HEAD)"
FW_C1="$(fp_commit "$RFW" a.sh one)"
fp_record "$RFW" adv.md adversarial fail "${FW_B:0:10}..${FW_C1:0:10}" 'findings: 1' \
  'finding: 1 S2 on a.sh:1 data lost on a second run' 'shown: 1 bash a.sh; bash a.sh' 'sentence: 1 a second run loses your data' \
  'refutes: 1 AC-1.1'
fp_record "$RFW" st.md structure fail "${FW_B:0:10}..${FW_C1:0:10}" 'findings: 2' \
  'finding: 1 S2 on b.sh:2 a side path loses data' 'shown: 1 bash b.sh --side' 'sentence: 1 a side path loses your data' \
  'refutes: 1 AC-1.1' 'refutes: 1 AC-7 AC-8, AC-9' 'finding: 2 S1 on b.sh:3 the parser crashes on an empty file' 'shown: 2 bash b.sh < /dev/null' 'sentence: 2 an empty file stops the run'
fp_plan "$RFW" "${FW_B:0:10}\nregression: no\nadrs: none — x" "$(fp_proved "$FW_C1" adv.md adversarial fail)" "$(fp_proved "$FW_C1" st.md structure fail)"
( cd "$RFW" && git add -f .bionic/docs && git commit -qm "the plan and its records" ) >/dev/null 2>&1
bound_marker "$RFW" "$SID" "$(fp_plan_path "$RFW")" >/dev/null 2>&1
FW_KA="finding:record:wave-01-fixture:adv.md:1"
FW_K1="finding:record:wave-01-fixture:st.md:1"
FW_K2="finding:record:wave-01-fixture:st.md:2"
for FW_K in "$FW_KA" "$FW_K1" "$FW_K2"; do nt_owed "$RFW" owed_open "$FW_K" "Finding needs a ruling" "$FW_K" >/dev/null; done; RC=$?
expect_eq "AK-9 precondition: disposition exits 0" "0" "$RC"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
expect_eq "AK-9a precondition: it opens one item per finding needing the person: two of structure, one of adversarial" \
  "$FW_KA,$FW_K1,$FW_K2" "$(cw_open "$RFW")"
fx_waive structure; expect_eq "AK-9b precondition: the yes records the waiver (exit 0)" "0" "$?"
expect_eq "AK-9 AC-4.2 releasing over structure closes both of its finding items; adversarial's stays open" "$FW_KA" "$(cw_open "$RFW")"
expect_contains "AK-9c …each closed by the waiver" "|key=$FW_K2|state=closed|by=review waived, structure|" "$(nt_owed "$RFW" owed_lines)"
# WAIVING ALL A FINDING REFUTES SETTLES THE FINDING, wherever it is asked about.
for i in adv.md#1 st.md#1 st.md#2; do st_log "$RFW" "$(fr_call "$FP_REC/$i" fix orchestrator 2026-10-04T12:05:00Z)"; done
expect_eq "AK-11 precondition: each criterion a finding refutes is read, however written; adversarial's item is open" \
  "adv.md#1 AC-1.1,st.md#1 AC-1.1,st.md#1 AC-7,st.md#1 AC-8,st.md#1 AC-9|$FW_KA" \
  "$(bash -c '. "$1/loader.sh" && bionic_need roots.sh docs_root && bionic_need proof.sh proof_refutes && proof_refutes "$2"' _ "$NT_LIB" "$(fp_plan_path "$RFW")" | sed 's/.*e.//' | sort | paste -sd, -)|$(cw_open "$RFW")"
POKE_BOUND=180 poke "$RFW" waive AC-1.1 --why 'the criterion waits on the next release'
expect_eq "AK-11 AC-2.2 waiving AC-1.1 closes the item of the finding that refutes it" "0|" "$RC|$(cw_open "$RFW")"
expect_contains "AK-11a …closed by the waiver" "|key=$FW_KA|state=closed|by=waive|" "$(nt_owed "$RFW" owed_lines)"
expect_eq "AK-11b …its review waits on no fix" "event confirming read of adversarial" "$(nt_owed "$RFW" ask_waits_on waive:adversarial)"
poke "$RFW" task-add --findings "$FP_REC/adv.md"; expect_eq "AK-11c …no fix task is owed" 0 "$RC"
fx_fix() { poke "$RFW" task-add --findings "$FP_REC/st.md"; echo "$RC $(/usr/bin/grep -c '^| T' <<< "$OUT")"; }
FX_W="$(fp_proved "$FW_C1" st2.md structure fail)"; st_log "$RFW" "${FX_W/scope=piece/scope=whole}"
fx_waive evidence; fx_waive adversarial
expect_eq "AK-11d …a later failing reading puts them back" "1 2" "$(fx_fix)"
fx_waive structure; POKE_BOUND=180 poke "$RFW" release-approval
expect_contains "AK-11e …the page says so" "structure #1 · waived by you" "$OUT"
expect_eq "AK-11f its review's waiver settles them" "|0 0|event confirming read of structure" \
  "$(cw_open "$RFW")|$(fx_fix)|$(nt_owed "$RFW" ask_waits_on waive:AC-7)"
# The copy is the log of a world where nobody has called the findings.
/usr/bin/grep -v '|to=fix|' "$(run_log "$(fp_plan_path "$RFW")")" > "$TMPROOT/fw.waived"
POKE_BOUND=180 poke "$RFW" finding-move "$FP_REC/st.md#1" fix --why x
expect_eq "AK-11g …a move to fix keeps its task" "1 1" "$(fx_fix)"
st_log "$RFW" "$(fp_proved "$FW_C1" st.md structure pass)"
expect_eq "AK-11h …a later record is asked" "1 2" "$(fx_fix)"

# A WAIVER WAITS ON WORK: `waive:<question>` waits on each act that can still pass the failed review, the tick names the
# orchestrator's, and it is sent once none is left. A criterion a finding refutes waits with the review.
# fails-when: it is sent with no fix registered, one of two, a fix open or a landed fix unread; or never, the passes spent.
RFX="$(fp_repo fix-born)"; FX_B="$(git -C "$RFX" rev-parse HEAD)"; FX_C1="$(fp_commit "$RFX" b.sh one)"
for fx_i in "" -2 -3; do fp_record "$RFX" "st$fx_i.md" structure fail "${FX_B:0:10}..${FX_C1:0:10}" 'findings: 2' \
  'finding: 1 S2 on b.sh:2 a side path loses data' 'shown: 1 bash b.sh --side' 'sentence: 1 a side path loses your data' 'refutes: 1 AC-1.1' \
  'finding: 2 S2 on b.sh:3 it stops' 'shown: 2 bash b.sh' 'sentence: 2 it stops'; done
FP_ROW='| T2 | 4 | build | the structure fix | implementor | — | — | 30 | REQ-1 | b.sh | — | — | pending |
| T3 | 4 | build | the stop | implementor | — | — | 30 | REQ-1 | c.sh | — | — | pending |
| T4 | 6 | review | the read · questions: structure | w-read | — | — | 30 | REQ-1 | '"$FP_REC"'/st.md | — | — | pending |' \
  fp_plan "$RFX" "${FX_B:0:10}" "$(fp_proved "$FX_C1" st.md structure fail)|from=$FX_B"
FX_P="$(fp_plan_path "$RFX")"; bound_marker "$RFX" "$SID" "$FX_P" >/dev/null 2>&1
nt_owed "$RFX" owed_open waive:structure "waiver: structure" "the structure review failed: fix it, or waive structure" >/dev/null
fx() {  # [<log lines>] -> <what it waits on>|<the act the tick names>|<sends>
  [ -z "${1:-}" ] || printf '%s\n' "$1" >> "$(run_log "$FX_P")"; seal_fixture "$FX_P" "$(run_log "$FX_P")"
  poke "$RFX" tick; printf '%s' "$OUT" > "$TMPROOT/fx.out"; : > "$NT_CALLS"; nt_owed "$RFX" owed_send
  printf '%s|%s|%s' "$(nt_owed "$RFX" ask_waits_on waive:structure)" "$(sed -n "s/^poker: STUCK structure — .*person's: //p" <<< "$OUT")" "$(nt_calls)"
}
# fails-when: a review whose causes have no call names a fix task or the person first, or a cause already called is named.
fx_weigh() { printf "event weighing of structure|weigh each cause with no call, %s: session-poker.sh finding-move <record>#<n> fix|defer --why '<why>'|0" "$1"; }
fx_call() { fr_call "$FP_REC/st.md#$1" "${2:-fix}" orchestrator "${3:-2026-10-04T12:05:00Z}"; }
expect_eq "AK-10w no cause has a call: the tick names weighing them, once, and nothing is sent; one called: the other's" \
  "$(fx_weigh "$FP_REC/st.md#1, $FP_REC/st.md#2");$(fx_weigh "$FP_REC/st.md#2")" "$(fx);$(fx "$(fx_call 1)")"
fx_call 2 >> "$(run_log "$FX_P")"
FX_F="fix tasks of $FP_REC/st.md"
expect_eq "AK-10 AC-7.2 no fix registered: the tick names registering them, and nothing is sent" \
  "event $FX_F|register its fix tasks: session-poker.sh task-add --findings $FP_REC/st.md|0" "$(fx)"
nt_pass "$RFX"; expect_contains "AK-10a …and the pass wakes on it" "register its fix tasks" "$OUT"
expect_eq "AK-10b the criterion it refutes waits too, another is the person's" "event $FX_F|user" \
  "$(nt_owed "$RFX" ask_waits_on waive:AC-1.1)|$(nt_owed "$RFX" ask_waits_on waive:AC-9.9)"
expect_contains "AK-10c …and a wall says it is not asked" "Not asked of the person (waive:structure)" "$(nt_owed "$RFX" owed_said waive:structure)"
expect_eq "AK-10d one of two registered: still the other's, the tick unchanged; both: the open rows" "event $FX_F||0;event fix row T2, T3||0" \
  "$(fx "$(fr_born T2 "$FP_REC/st.md#1" 2026-10-04T12:10:00Z)");$(fx "$(fr_born T3 "$FP_REC/st.md#2" 2026-10-04T12:11:00Z)")"
fx_keep() { cp "$(run_log "$FX_P")" "$TMPROOT/fx.log"; "$@"; cp "$TMPROOT/fx.log" "$(run_log "$FX_P")"; seal_fixture "$FX_P" "$(run_log "$FX_P")"; }
expect_eq "AK-10l one dropped: its finding wants a fix task again" \
  "event $FX_F|register its fix tasks: session-poker.sh task-add --findings $FP_REC/st.md|0" \
  "$(fx_keep fx 'run/v1|ev=drop|row=T2|why=not wanted|at=2026-11-02T00:03:00Z')"
fx_save() { cp "$(run_log "$FX_P")" "$TMPROOT/fx.$1"; cp "$RFX/.bionic/docs/$FP_REC/st.md" "$TMPROOT/fx.$1.md"; }
fx_save born
FX_C="$(fp_commit "$RFX" b.sh two)"; FX_L="$({ fr_landed T2 "$FX_C" 04; fr_landed T3 "$FX_C" 05; } | /usr/bin/grep -v 'ev=verdict')"
expect_eq "AK-10m landed, not run green: the whole run's" "event whole run over T2, T3||0" "$(fx_keep fx "$FX_L")"
# fails-when: a stuck run is asked for a reader it cannot start or a run turned off.
fx_stuck() {  # -> the acts named
  nt_owed "$RFX" owed_close waive:structure t; : > "$RFX/.bionic/tmp/roster-$SID.state"; rm -f "$RFX"/.bionic/tmp/tick-digest-*
  fx "${1:-}"$'\nrun/v1|ev=step|n=4\nrun/v1|ev=approval|key=step3|by=f|said=approved' >/dev/null
  sed -n 's/.*brings it//p; s/.*head owes [^:]*//p' "$TMPROOT/fx.out" |
    grep -oE '(dispatch|run|first|confirming|waive|waits) [(a-z][^,;:]*' | paste -sd'|' -; }
FX_T='run/v1|ev=dispatch|row=T4|name=w-read|at=2026-11-02T00:06:00Z'; FX_G="run the regression (the whole run)|dispatch the reviews (evidence"
expect_eq "AK-10r …no reader asked for" "$FX_G adversarial)" "$(fx_keep fx_stuck "$FX_L
$FX_T")"
cp "$FX_P" "$TMPROOT/fx.plan"; sed 's/^rigor: double$/&\
regression: no/' "$TMPROOT/fx.plan" > "$FX_P"
expect_eq "AK-10n …that run off: the person's, and sent" "no|user||1" \
  "$(sed -n 's/^regression: //p' "$FX_P")|$(fx_keep fx "$FX_L")"
expect_eq "AK-10s …nor asked for" "waive structure records it)|waive structure records it)|${FX_G#*|} adversarial)" "$(fx_keep fx_stuck "$FX_L
$FX_T")"
sed '/^| T4/s/structure/adversarial/; /^| T3/s/ — / ext:x /' "$TMPROOT/fx.plan" > "$FX_P"
expect_eq "AK-10v a held one named" "$FX_G)|waits on T4 (build T3 is open)|waits on fix row T3" \
  "$(fx_keep fx_stuck "$(head -2 <<< "$FX_L")")"
cp "$TMPROOT/fx.plan" "$FX_P"; seal_fixture "$FX_P" "$(run_log "$FX_P")"
expect_eq "AK-10e landed: the tick names the confirming read" \
  "event confirming read of structure|dispatch its confirming read: session-poker.sh brief <its review row>|0" "$(fx "$(fr_landed T2 "$FX_C" 04; fr_landed T3 "$FX_C" 05)")"
# fails-when: a pass no proof registered is read, so the waiver is sent or a fix task named; its registering goes unnamed;
# a dropped fix answers its finding; or a landed fix, run green nowhere, waits on no whole run, or on one turned off.
FX_R="event confirming read of structure"; FX_H="$(git -C "$RFX" rev-parse HEAD)"; FX_D="$RFX/.bionic/docs/$FP_REC"
fx_text() { printf '%s\n' "$@" >> "$FX_D/st.md"; fx; }
fx_judge() {  # -> structure's state, then what stands; the processor bound ends a read that never would
  bash -c 'ulimit -t 60; . "$1/loader.sh"; bionic_need roots.sh docs_root; bionic_need proof.sh facts_reviews
    facts_reviews "$2" "$3" | awk "/^structure/ { print \$3 }"; proof_findings_standing "$2" | awk "{ print \$1, \$4 }"' _ \
    "$NT_LIB" "$FX_P" "$FX_H" 2>/dev/null | sed 's#record/[^/]*/##' | paste -sd, -; }
fx_save fixed
FX_J="$(fx_judge)"; roster_row_fixture session="$SID" name=w-read subagent_type=bionic:critic > "$RFX/.bionic/tmp/roster-$SID.state"
expect_eq "AK-10i the read started: nothing named, nothing sent" "failing,st.md#1 fixed,st.md#2 fixed|$FX_R||0" \
  "$FX_J|$(fx "$FX_T")"
expect_eq "AK-10i2 …half written, at the first's head: the same" "$FX_R||0" "$(fx_text "reviewed: $FX_C1..$FX_C1" 'question: structure')"
FX_N="event registering of structure"
expect_eq "AK-10i3 …failing with a new finding: to register" "$FX_N||0" \
  "$(fx_text 'result: fail' 'findings: 1' 'finding: 3 S2 on b.sh:4 new' 'shown: 3 b')"
poke "$RFX" task-add --findings "$FP_REC/st.md"
expect_eq "AK-10i4 …task-add makes no fix task of it and names proof-add" "0|2|1" \
  "$RC|$(/usr/bin/grep -c 'born already, as T[23]' <<< "$OUT")|$(/usr/bin/grep -c 'not registered.*proof-add review' <<< "$OUT")"
# fails-when: a command takes the reading no proof registered: it refuses a registered finding or moves the other, or the
# reader's brief or the release page loses the findings that stand.
fx_move() { poke "$RFX" finding-move "$FP_REC/st.md#$1" defer --why later --starter person; printf '%s|%s|%s;' "$RC" \
  "$(/usr/bin/grep -c "#$1|to=defer|" "$(run_log "$FX_P")")" "$(/usr/bin/grep -c 'no finding 3 .*not registered.*proof-add review' <<< "$OUT")"; }
fx_moves() { fx_move 1; fx_move 3; }
expect_eq "AK-10o …finding-move moves a registered finding and refuses the new one as not registered" "0|1|0;1|0|1;" "$(fx_keep fx_moves)"
fx_brief() { POKE_BOUND=180 poke "$RFX" brief T4 r-T4-r2; sed -n 's/^\(finding .*\): S2.*/\1/p; s/^\(fix .*\), landed.*/\1/p' "$FX_D/briefs/r-T4-r2.md" | sed "s#$FP_REC/##" | paste -sd, -; }
expect_eq "AK-10p …the reader's brief lists what stands and each fix" "finding st.md#1,fix T2: st.md#1,finding st.md#2,fix T3: st.md#2" "$(fx_keep fx_brief)"
POKE_BOUND=180 poke "$RFX" release-approval --preview
expect_eq "AK-10q …the release page shows both, fixed" "2" "$(/usr/bin/grep -c 'finding-fixed: .*fixed by T[23]' <<< "$OUT")"
expect_eq "AK-10i5 …passing: the same, to the judge and the criterion too" "$FX_N||0|$FX_J|$FX_N" \
  "$(fx_text "reviewed: $FX_H..$FX_H" 'question: structure' 'result: pass' 'findings: 0')|$(fx_judge)|$(nt_owed "$RFX" ask_waits_on waive:AC-1.1)"
echo "reviewed: $FX_B..$FX_H
question: adversarial
result: pass" > "$FX_D/adv.md"
expect_eq "AK-10i6 a first reading of another written: nothing asks for it" "$FX_N||0|waive:structure" \
  "$(fx)|$(cw_open "$RFX")"
sed "/^| T4/{s/: structure/: adversarial,structure/; s#/st.md#&, $FP_REC/adv.md#;}" "$TMPROOT/fx.plan" > "$FX_P"
FX_T="confirming read"
expect_eq "AK-10t …its row's first one too" "first read|$FX_T|$FX_T|first read|$FX_G)" "$(fx_keep fx_stuck)"
fx_start() { "$@" >/dev/null; poke "$RFX" start T4; sed -n 's/.*REFUSED.* its \(.*\) read:.*\/\(.*\) --q.*/\1 \2/p' <<< "$OUT"; }
expect_eq "AK-10u …start says it" "first adv.md|confirming st.md|confirming st.md|" \
  "$(fx_start :)|$(fx_start sed -i.b s/adv.*/structure/ "$FX_D/adv.md")|$(fx_start rm "$FX_D/adv.md")|$(fx_start fx_text "reviewed: $FX_H..$FX_H")"
cp "$TMPROOT/fx.plan" "$FX_P"; rm "$RFX/.bionic/tmp/roster-$SID.state"
expect_eq "AK-10j the reader ended: registering is named" \
  "$FX_R|register its confirming read: session-poker.sh proof-add review $FP_REC/st.md --question structure --reader w-read (none written: dispatch it again)|0" "$(fx)"
expect_eq "AK-10k registered as passing: not the person's" "$FX_R|0" \
  "$(fx_keep fx "$(fr_proof "$FX_H" "$FP_REC/st.md" structure pass piece 2026-11-02T00:30:00Z)" | cut -d'|' -f1,3)"
fx_text "reviewed: $FX_H..$FX_H" 'question: structure' 'result: flag' 'findings: 1' 'finding: 3 S3 on - it stops' 'refutes: 3 AC-1.1' >/dev/null
expect_eq "AK-10k2 as a flag, its cause called to ship: the same, the criterion it refutes the person's" "$FX_R|0;user" \
  "$(fx "$(fr_proof "$FX_H" "$FP_REC/st.md" structure flag piece 2026-11-02T00:30:00Z)
$(fx_call 3 defer 2026-11-02T00:31:00Z)" | cut -d'|' -f1,3);$(nt_owed "$RFX" ask_waits_on waive:AC-1.1)"
expect_eq "AK-10k3 …edited below it: the same, and start asks no registering" "|$FX_R|0" "$(fx_start fx_text edited)|$(fx | cut -d'|' -f1,3)"
fx_fail() { fr_call "$FP_REC/st-$1.md#1" fix orchestrator "2026-11-02T0$1:00:01Z"; fr_call "$FP_REC/st-$1.md#2" fix orchestrator "2026-11-02T0$1:00:01Z"; fr_proof "$(git -C "$RFX" rev-parse HEAD)" "$FP_REC/st-$1.md" structure fail piece "2026-11-02T0$1:00:00Z"; }
expect_eq "AK-10f failed again: the diagnosis" \
  "event diagnosis of structure|diagnose why its fixes do not converge: session-poker.sh diagnose structure|0" "$(fx "$(fx_fail 2)")"
FX_J="$(fx_judge)"; sed -i.b "s/\.\..*/..$FX_H/" "$FX_D/st-2.md"; echo "reviewed: $FX_H..$FX_C1" >> "$FX_D/st-2.md"
expect_eq "AK-10f2 …text after it: the restated stays so" "failing,st-2.md#1 fix,st-2.md#2 fix|$FX_J" "$FX_J|$(fx_judge)"
expect_eq "AK-10g the passes spent and failed again: the person's, and sent" "user||1" \
  "$(fx "$(for fx_i in 1 2 3; do fr_diagnosis "D-$fx_i" structure 1793586000 2026-11-02T02:20:00Z; done; fx_fail 3)")"
expect_contains "AK-10h …with its prompt" "fix it, or waive structure" "$(nt_last)"
expect_eq "AK-10h2 …start still says a reading to register" "confirming st.md" "$(fx_start fx_text reviewed:\ x 'question: structure' 'result: pass')"

section "§WAIVED-ONCE: a review waived, failed and waived again in the same words reads waived to every reader (AC-1.1)"
# fails-when: a reader of a review's waiver keeps a rule of its own, so one log reads waived here and failing there.
fx_says() {  # -> structure waived, by the loop's stop, the settled findings, the chain, the judge and the page
  POKE_BOUND=180 poke "$RFW" release-approval --preview
  bash -c '. "$1/loader.sh"; bionic_need roots.sh docs_root; bionic_need owed.sh owed_findings_settled; bionic_need units.sh units_loop_stop
    units_loop_stop "$2" structure; echo "${UNITS_LOOP_WAIVED:-no}"; owed_findings_settled "$2" "$3" | grep -c "review waived, s"
    proof_chain_head "$2" structure | cut -d" " -f2; facts_reviews "$2" HEAD | awk "/^structure/ { print \$3 }"' _ \
    "$NT_LIB" "$(fp_plan_path "$RFW")" "$RFW" 2>/dev/null | paste -sd, -
  /usr/bin/grep -c '^review: .*structure.*waived by you' <<< "$OUT"
}
FX_Y="yes,2,waiver,covered 1"; FX_F="no,0,proof,failing 0"
fx_again() { st_log "$RFW" "${FX_W/scope=piece|/scope=whole|n=2|}"; fx_says; fx_waive structure; fx_says; }
cp "$TMPROOT/fw.waived" "$(run_log "$(fp_plan_path "$RFW")")"; seal_fixture "$(fp_plan_path "$RFW")" "$(run_log "$(fp_plan_path "$RFW")")"
expect_eq "WO-1 AC-1.1 waived to every reader; failed again, to none; waived again in the same words, to every one" "$FX_Y $FX_F $FX_Y" "$(echo $(fx_says; fx_again))"
fx_waive structure; st_log "$RFW" "$(fp_proved "$FW_C1" x.md structure fail)"
expect_eq "WO-2 …failed once more: a record replaced since has its causes to weigh again" 2 \
  "$(bash -c '. "$1/proof.sh"; proof_findings_standing "$2"' _ "$NT_LIB" "$(fp_plan_path "$RFW")" 2>/dev/null | /usr/bin/grep -c 'st.md#. .* unweighed ')"

fx_at() {  # <head> <born|fixed> -> the fix-born run as fx_save left it, at <head>
  git -C "$RFX" reset -q --hard "$1"; rm -f "$RFX/.bionic/tmp/roster-$SID.state"; cp "$TMPROOT/fx.plan" "$FX_P"
  cp "$TMPROOT/fx.$2" "$(run_log "$FX_P")"; cp "$TMPROOT/fx.$2.md" "$FX_D/st.md"; seal_fixture "$FX_P" "$(run_log "$FX_P")"; }

section "§NEWEST-PROOF: a record read more than once is held at its newest reading (AC-2.1)"
fx_at "$FX_C" fixed
# fails-when: the newest proof of a record is taken by its place in the state, so a finding a later reading holds reads fixed;
# or a finding restates itself, and the read never ends.
fx_third() {  # <record>:<scope>..., each a failed reading, a + one past the fixes, where st.md is read again -> fx_judge
  local i h; FX_H="$(fp_commit "$RFX" d.sh 3)"; cp "$FX_D/st.md" "$TMPROOT/st.md"
  sed "/^reviewed/s/[.][.].*/..$FX_H/" "$TMPROOT/st.md" >> "$FX_D/st.md"; cp "$FX_D/st.md" "$FX_D/x.md"
  for i; do h="$FX_C1"; [ "$i" = "${i#+}" ] || h="$FX_H"; i="${i#+}"
    st_log "$RFX" "$(fr_proof "$h" "$FP_REC/${i%:*}.md" structure fail "${i#*:}" 2026-11-02T00:06:00Z)"; done
  fx_judge; rm "$FX_D/x.md"; cp "$TMPROOT/st.md" "$FX_D/st.md"; git -C "$RFX" reset -q --hard HEAD~1; }
FX_J="failing,st.md#1 fix,st.md#2 fix"
expect_eq "NP-1 AC-2.1 a record read by piece, whole, piece, or read again and replaced twice, is held at its last head; two in a ring end" \
  "$FX_J;$FX_J;4" "$(fx_keep fx_third st:whole +st:piece);$(fx_keep fx_third x:piece +st:piece +y:piece);$(
  fx_keep fx_third +x:piece +x:whole +st:whole | tr , '\n' | /usr/bin/grep -cE ' (fix|unweighed)$')"

section "§CONFIRM-ACT: once each finding is fixed or waived the tick names the confirming review and start begins it (AC-4.1)"
fx_at "$FX_C1" born
# fails-when: `start` or the judge wants a fix of a finding whose criteria are waived, or takes a fix task not landed for one.
fx_read() { printf '%s;' "$(fx "$1")"; poke "$RFX" start T4; /usr/bin/grep -c 'T4 waits on' <<< "$OUT"; }
FX_V='run/v1|ev=waiver|ac=AC-1.1|by=f|at=2026-11-02T00:03:01Z'; FX_O="run/v1|ev=drop|row=T2|at=2026-11-02T00:03:00Z
$FX_V"
FX_E="event confirming read of structure|dispatch its confirming read: session-poker.sh brief <its review row>|0;0"
expect_eq "CA-1 AC-4.1 one waived, one deferred, nothing landed: the tick names the confirming read and start begins it" "$FX_E" \
  "$(fx_keep fx_read "${FX_O/T2/T3}
$FX_O
run/v1|ev=finding|ref=$FP_REC/st.md#2|to=defer|by=f|at=2026-11-02T00:03:02Z")"
expect_eq "CA-2 one waived, the other's fix open: neither" "event fix row T3||0;1" "$(fx_keep fx_read "$FX_O")"
git -C "$RFX" reset -q --hard "$FX_C"
expect_eq "CA-3 …that fix landed green: both" "$FX_E" "$(fx_keep fx_read "$FX_O
$(fr_landed T3 "$FX_C" 05)")"

section "§CHECK-FIRST: merged release documents owe the check, no review (AC-23.2)"
# fails-when: the judge's act is dropped, or named for code.
ck() { fx_stuck "$CK_R"; /usr/bin/grep '^poker: FILL T' "$TMPROOT/fx.out"; poke "$RFX" current 8 --check; /usr/bin/grep -c 'owes no reading' <<< "$OUT"
  POKE_BOUND=180 poke "$RFX" release-approval --preview; /usr/bin/grep -c 'owes the release check' <<< "$OUT"; }
fx_at "$FX_C" fixed; echo 'release-check: x' >> "$RFX/.bionic/config.yaml"; mkdir -p "$RFX/payload/commands"
CK_Q="evidence adversarial structure"; CK_R="$(for fx_i in $CK_Q; do fr_proof "$FX_C" ck.md "$fx_i" pass whole 2026-11-02T03:00:00Z; done)"
fp_commit "$RFX" payload/commands/x.md x >/dev/null
expect_eq "CK-1 the tick, the step's judge and the page name the check" \
  "${FX_G%%|*}|run the release check for $CK_Q
5
3" "$(fx_keep ck)"
( cd "$RFX" && echo x > z.sh && git add z.sh && git commit -q --amend --no-edit )
expect_eq "CK-2 …with a code file in it, the review" "dispatch its confirming read
poker: FILL T4
0
0" "$(fx_keep ck)"

section "§STILL-HELD: a finding the confirming review still holds owes a fix again, given once a diagnosis is recorded (AC-4.2)"
# fails-when: a fix not dropped settles its finding for good, born of it or named by a move, so no second fix is ever given;
# or the second is given with no diagnosis. The call to fix each finding stands beside the rows; a later move replaces it.
fx_at "$FX_C" fixed; FX_H="$(fp_commit "$RFX" d.sh 3)"
sh_said() {  # -> the events settling st.md's findings | task-add's exit, the rows it prints, whether it asks a diagnosis
  local s; s="$(nt_owed "$RFX" owed_findings_settled "$FX_P" "$RFX" | sed 's/.*#//' | tr '\t' ' ' | paste -sd, -)"
  poke "$RFX" task-add --findings "$FP_REC/st.md"; printf '%s\n' "$OUT" > "$TMPROOT/sh.out"; printf '%s|%s %s %s' "$s" "$RC" "$(/usr/bin/grep -c '^| T' <<< "$OUT")" "$(/usr/bin/grep -c 'diagnose structure' <<< "$OUT")"; }
sh_move() { st_log "$RFX" "run/v1|ev=finding|ref=$FP_REC/st.md#1|to=fixed|row=T3|by=orchestrator|at=2026-11-02T00:05:30Z"; }
sh_move; expect_eq "SH-1 precondition: each fix landed green, one moved to the other's row too: both settled, no task owed" \
  "1 T2 task-add T2,2 T3 task-add T3,1 T3 moved to fixed,2 - moved to fix|0 0 0" "$(sh_said)"
sed "/^reviewed/s/[.][.].*/..$FX_H/" "$TMPROOT/fx.fixed.md" >> "$FX_D/st.md"
st_log "$RFX" "$(fr_proof "$FX_H" "$FP_REC/st.md" structure fail piece 2026-11-02T00:06:00Z)"
SH_1="$(sh_said)"; /usr/bin/grep '^| T' "$TMPROOT/sh.out" > "$TMPROOT/sh.rows"
awk -v r="$TMPROOT/sh.rows" '{ print } /^[|] T4 /{ while ((getline l < r) > 0) print l }' "$TMPROOT/fx.plan" > "$FX_P"
awk '/^## T/ { f = 1 } /owed: the rows/ { f = 0 } f' "$TMPROOT/sh.out" >> "$FX_P"; plan_fixture_reuse "$FX_P" T5 T6; seal_fixture "$FX_P" "$(run_log "$FX_P")"
SH_1="$SH_1;$(sh_said)"; st_log "$RFX" "$(fr_diagnosis D-1 structure 1793586000 2026-11-02T02:20:00Z)"
SH_1="$SH_1;$(sh_said)"
expect_eq "SH-2 AC-4.2 the confirming review holds both: no landed fix settles them and a second fix each is owed, refused until a diagnosis is recorded, then born" \
  "2 - moved to fix|1 2 0;2 - moved to fix|1 0 1;2 - moved to fix|0 0 0;1 T5 task-add T5,2 T6 task-add T6,2 - moved to fix|0 0 0" "$SH_1;$(sh_said)"

section "§REFUSAL-ASKS: a refusal that opened a question names it and the reply it expects, and one that opened none names none (AC-9.1, AC-9.2)"
# Each wall's refusal is read twice on one fixture: the store writable, then the run's log made a link, which the store
# refuses to write. The line comes from the register, so the second refusal names no question and the register holds none.
ra_link() { local l; l="$(run_address "$1")" && mkdir -p "${l%/*}" && { [ -e "$l" ] || : > "$l"; } && mv "$l" "$l.real" && ln -s "$l.real" "$l"; }
ra_asks() { local l; l="$(run_address "$1")"; [ -f "$l.real" ] && printf '%s' "$(/usr/bin/grep -c '|ev=ask|' "$l.real")" || printf 'no-link'; }
ra_open() { nt_owed "$1" owed_list | cut -f1 | paste -sd, -; }
ra_commit() {  # <name> [link] -> RRA, CW_RC, CW_ERR: a commit whose newest structure review failed
  RRA="$(mk_repo "$1")"; H_EG6="$(git -C "$RRA" rev-parse HEAD)"
  cw_world "$RRA" "$(eg6_plan 6 wave "$(eg6_reading "$H_EG6" evidence pass)
$(eg6_reading "$H_EG6" structure fail record/w27/structure-new.md)")"
  [ -z "${2:-}" ] || ra_link "$EG6_PAGE"
  cw_fire "$RRA"
}
H_SAVE="$H_EG6"
ra_commit nt-refusal-commit
expect_eq "RA1 precondition: the failing review is refused (exit 2) and opens waive:structure" "2|waive:structure" "$CW_RC|$(ra_open "$RRA")"
expect_contains "RA1a AC-9.1 the commit wall's refusal names the key, the question and its reply" \
  'Asked the person (waive:structure): commit refused — structure: the newest review has not passed' "$CW_ERR"
expect_contains "RA1b …the reply the register holds" 'Reply "waive".' "$CW_ERR"
cw_fire "$RRA"
expect_eq "RA1d AC-20.2 refused again: what failed, and the question by its key" "1|1|0" \
  "$(/usr/bin/grep -c -- '- structure: the newest review has not passed' <<< "$CW_ERR")|$(/usr/bin/grep -c 'Still open (waive:structure)' <<< "$CW_ERR")|$(/usr/bin/grep -c 'Asked the person' <<< "$CW_ERR")"
expect_absent "RA1c …and the waiver's fix text no longer says it asks" "which asks the person" "$CW_ERR"
ra_commit nt-refusal-commit-link link
expect_eq "RA2 AC-9.2 with the store a link, the store refuses an open (1), the same refusal stands (exit 2) and the log holds no ask" "1|2|0" \
  "$(nt_owed "$RRA" owed_open waive:probe p q >/dev/null; echo $?)|$CW_RC|$(ra_asks "$EG6_PAGE")"
expect_contains "RA2a …still names the failing question" "- structure: the newest review has not passed" "$CW_ERR"
expect_absent "RA2b …and names no question put to the person" "Asked the person" "$CW_ERR"
H_EG6="$H_SAVE"
RRD="$(nk_world nt-refusal-dispatch)"; poke_bind "$RRD"
NK_PAYLOAD="$(jq -c --arg c "$RRD" '.cwd = $c | .tool_input |= (.description = "T4" | .prompt = "do T4\nRow: T4" | .name = "w99-T4")' <<< "$NK_PAYLOAD")"
RA_OUT="$(nk_pre "$RRD")"
expect_contains "RA3 AC-9.1 the dispatch wall's refusal names approve:release, its question and reply" \
  'Asked the person (approve:release): ' "$RA_OUT"
expect_contains "RA3a …its reply sentence" 'Reply \"approved\".' "$RA_OUT"
RRE="$(nk_world nt-refusal-dispatch-link)"; poke_bind "$RRE"; ra_link "$(nt_plan "$RRE")"
NK_PAYLOAD="$(jq -c --arg c "$RRE" '.cwd = $c' <<< "$NK_PAYLOAD")"
RA_OUT="$(nk_pre "$RRE")"
expect_eq "RA4 AC-9.2 with the store a link the dispatch is still refused, names no question, and the log holds no ask" "1|0|0" \
  "$(printf '%s' "$RA_OUT" | /usr/bin/grep -c 'waits for approval:release')|$(printf '%s' "$RA_OUT" | /usr/bin/grep -c 'Asked the person')|$(ra_asks "$(nt_plan "$RRE")")"
# An ask an event closes states its closing command; a closed one is not said.
RRC="$(nt_run nt-refusal-said)"
nt_owed "$RRC" owed_open --answers - hold:merge "merge held: x" "close-out refused" >/dev/null
expect_eq "RA5 an ask with no reply states its closing command" \
  "Asked the person (hold:merge): close-out refused Close it: asks close hold:merge --why '<reason>'." "$(nt_owed "$RRC" owed_question hold:merge)"
nt_owed "$RRC" owed_close hold:merge test >/dev/null
nt_owed "$RRC" owed_said hold:merge; expect_eq "RA5a …and once closed, prints nothing and fails" "1|" "$?|$(nt_owed "$RRC" owed_said hold:merge)"

section "§SETTLED-ROW: an ask about a task closes when the task is registered, lands or is dropped, by=<that event>"
# One world: budgets of T2, T3 and T4 as the landing's refusal opens them, an approval T5 waits on, and a finding of
# structure's review. Then T2 and T5 land, T3 is dropped and T6 is registered as the finding's fix; T4 stays pending.
# st_world <name> <log line>... -> the world's root, bound, its rows pending until the lines say otherwise.
st_world() {
  local r b; r="$(fp_repo "$1")"; shift; b="$(git -C "$r" rev-parse HEAD)"
  fp_record "$r" st.md structure fail "${b:0:10}..${b:0:10}" 'findings: 1' 'finding: 1 S2 on b.sh:2 a side path loses data'
  FP_ROW="$(printf '| T%s | 4 | build | row %s | implementor | %s | — | 30 | REQ-1 | %s.sh | — | — | pending |\n' \
    2 2 — t2 3 3 — t3 4 4 — t4 5 5 approval:deploy t5 6 6 — t6)" fp_plan "$r" "${b:0:10}" "$@"
  bound_marker "$r" "$SID" "$(fp_plan_path "$r")" >/dev/null 2>&1
  printf '%s' "$r"
}
st_by() { nt_owed "$1" owed_lines | awk -F'|' -v k="key=$2" '$3 == k { s = $4 "|" $5 } END { print s }'; }  # <root> <key> -> its state|by
SR_F="finding:record:wave-01-fixture:st.md:1"
RSR="$(st_world settled-row)"
for SR_K in tests:T2 code:T3 docs:T4; do
  nt_owed "$RSR" owed_open --answers - "budget:${SR_K%:*}" "budget: ${SR_K%:*} of ${SR_K#*:}" "past its rule" >/dev/null
done
nt_owed "$RSR" owed_open approve:deploy "approval: deploy" "T5 waits on approval:deploy" >/dev/null
nt_owed "$RSR" owed_open "$SR_F" "Finding needs a ruling" "$SR_F" >/dev/null
expect_eq "SR-0 precondition: each ask waits on the person while its task is pending" "user|user|user|user|user" \
  "$(for k in budget:tests budget:code budget:docs approve:deploy "$SR_F"; do nt_owed "$RSR" ask_waits_on "$k"; done | paste -sd'|' -)"
st_log "$RSR" 'run/v1|ev=published|row=T2|at=2026-10-04T12:20:00Z' 'run/v1|ev=drop|row=T3|why=not wanted|at=2026-10-04T12:21:00Z' \
  'run/v1|ev=published|row=T5|at=2026-10-04T12:22:00Z' "run/v1|ev=born|row=T6|reason=review S2 on|finding=$FP_REC/st.md#1|at=2026-10-04T12:23:00Z"
expect_eq "SR-1 AC-2.1 the test of settled names the event: landed T2, dropped T3, landed T5, task-add T6" \
  "settled landed T2|settled dropped T3|settled landed T5|settled task-add T6" \
  "$(for k in budget:tests budget:code approve:deploy "$SR_F"; do nt_owed "$RSR" ask_waits_on "$k"; done | paste -sd'|' -)"
expect_eq "SR-1a …and T4's budget, its task pending, still waits on the person" "user" "$(nt_owed "$RSR" ask_waits_on budget:docs)"
nt_owed "$RSR" owed_settle
expect_eq "SR-2 AC-2.1 the sweep closes each settled ask by its event" \
  "state=closed|by=landed T2;state=closed|by=dropped T3;state=closed|by=landed T5;state=closed|by=task-add T6" \
  "$(for k in budget:tests budget:code approve:deploy "$SR_F"; do st_by "$RSR" "$k"; done | paste -sd';' -)"
expect_eq "SR-2a …and leaves T4's budget open" "budget:docs" "$(cw_open "$RSR")"

section "§SETTLED-SEND: just before a send, an ask already settled is closed and not sent"
# Open and unsent: an approval already on the log, a decision ruled in the ledger, the budget of a landed task, and
# the Step 1 card's ask, which still waits on the person.
export CLAUDE_CONFIG_DIR="$NS_CFG"; channel_on "$NS_CFG"
RSS="$(st_world settled-send \
  'run/v1|ev=decision|entry=Δ0|d=D1|verb=put|by=orchestrator|title=which way|options=2|at=2026-10-04T12:01:00Z' \
  'run/v1|ev=decision|entry=Δ1|d=D1|verb=ruled|said=1|by=fixture|title=which way|at=2026-10-04T12:02:00Z' \
  'run/v1|ev=published|row=T2|at=2026-10-04T12:03:00Z')"
nt_owed "$RSS" owed_open approve:step1 "approval: Step 1" "Do you approve these requirements?" >/dev/null
nt_owed "$RSS" owed_open approve:deploy-web "approval: deploy-web" "deploy-web waits" >/dev/null
st_log "$RSS" 'run/v1|ev=approval|key=deploy-web|by=fixture|said=yes|at=2026-10-04T12:00:00Z'
nt_owed "$RSS" owed_open decide:D1 "D1 · which way" "reply to D1" >/dev/null
nt_owed "$RSS" owed_open --answers - budget:tests "budget: tests of T2" "past its rule" >/dev/null
expect_eq "SS-0 precondition: four asks open and unsent" "approve:deploy-web,approve:step1,budget:tests,decide:D1" \
  "$(nt_owed "$RSS" owed_unsent | sort | paste -sd, -)"
: > "$NT_CALLS"
nt_owed "$RSS" owed_send
expect_eq "SS-1 AC-2.3 the turn end sends one notification, the ask still waiting on the person" "1" "$(nt_calls)"
expect_contains "SS-1a …the Step 1 card's" "body=D2 · Do you approve these requirements?" "$(nt_last)"
expect_eq "SS-2 AC-2.3 …and closes each settled one by its event, never sent" \
  "state=closed|by=approved deploy-web;state=closed|by=ruled D1;state=closed|by=landed T2" \
  "$(for k in approve:deploy-web decide:D1 budget:tests; do st_by "$RSS" "$k"; done | paste -sd';' -)"
expect_eq "SS-2a …each of the three still reads never sent" "3" "$(nt_owed "$RSS" owed_lines | /usr/bin/grep -E '\|key=(approve:deploy-web|decide:D1|budget:tests)\|' | /usr/bin/grep -c '|sent=-|')"
# A named kind is asked too: the budget of T2 opened again and sent by its prefix.
nt_owed "$RSS" owed_open --answers - budget:code "budget: code of T2" "past its rule" >/dev/null
nt_owed "$RSS" owed_send budget:
expect_eq "SS-3 AC-2.3 a send by a named kind closes its settled ask and sends nothing" "1|state=closed|by=landed T2" \
  "$(nt_calls)|$(st_by "$RSS" budget:code)"
# The repeat: the sitrep's lines read before the event still say user; the sender asks again just before it sends.
nt_owed "$RSS" owed_open approve:later "approval: later" "later waits" >/dev/null
nt_owed "$RSS" owed_open approve:fresh "approval: fresh" "fresh waits" >/dev/null
st_log "$RSS" 'run/v1|ev=approval|key=later|by=fixture|said=yes|at=2026-10-04T12:05:00Z'
nt_owed "$RSS" owed_resend "$(printf 'approve:later\tT9\tlater\t-\tuser\t-\napprove:fresh\tT9\tfresh\t-\tuser\t-')"
expect_eq "SS-4 AC-2.3 a repeat sends the ask that still waits and closes the one settled since its list was read" \
  "2|fresh waits|state=closed|by=approved later" \
  "$(nt_calls)|$(nt_last | sed -n 's/.*|body=\(fresh waits\).*/\1/p')|$(st_by "$RSS" approve:later)"
# A held reading of the decisions answers its own loop, never a send.
nt_owed "$RSS" owed_open decide:D1 "D1" "reply" >/dev/null
expect_eq "SS-5 a held reading says user, yet the sender closes D1 unsent" "user|2|state=closed|by=ruled D1" \
  "$(nt_owed "$RSS" eval '_owed_at; OWED_DECISIONS_OF="$_OWED_P" OWED_DECISIONS=$'"'D1\t1\topen'"'
    ask_waits_on decide:D1; owed_resend $'"'decide:D1\tT9\tD1\t-\tuser\t-'"'')|$(nt_calls)|$(st_by "$RSS" decide:D1)"
# A question put again is a new round: the approval that answered the round before it stands, and answers nothing here.
nt_owed "$RSS" owed_open approve:later "approval: later" "later again" >/dev/null
nt_owed "$RSS" owed_settle; nt_owed "$RSS" owed_send
expect_eq "SS-6 a name approved in its first round and asked again waits on the person and is sent" "user|3|state=open" \
  "$(nt_owed "$RSS" ask_waits_on approve:later)|$(nt_calls)|$(st_by "$RSS" approve:later | cut -d'|' -f1)"
RSZ="$(nt_run settled-step0)"; SZ_P="$(nt_plan "$RSZ")"
sz_put() { nt_card_at "$RSZ" 0 step0; nt_pass "$RSZ"; SZ="$SZ|$NT_RC $(nt_calls) $(st_by "$RSZ" approve:step0 | cut -d'|' -f1)"; }
sz_ok() { poke "$RSZ" approve step0; SZ="$SZ|$RC $(st_by "$RSZ" approve:step0)"; }
: > "$NT_CALLS"; SZ=; sz_put; sz_ok
sed 's/writers=8/writers=6/' "$SZ_P" > "$SZ_P.n" && mv "$SZ_P.n" "$SZ_P"; sz_put; sz_ok
expect_eq "SS-7 Step 0 put again after its configuration changed is sent and stays open until it is approved again" \
  "|0 1 state=open|0 state=closed|by=approve step0|0 2 state=open|0 state=closed|by=approve step0" "$SZ"

section "§QUIET: progress never sends — a landing, a dispatch, a quiet tick (AC-2.4)"
RQ="$(nt_world nt-quiet)"
# An unsent card item sits on the ledger: the tick is not a turn end, and must not send it.
nt_owed "$RQ" owed_open approve:step1 "approval: Step 1" 'Do you approve these requirements?' >/dev/null
expect_eq "Q0 precondition: the ledger holds one unsent item (the reader works on this fixture)" \
  "approve:step1" "$(nt_owed "$RQ" owed_unsent)"
: > "$NT_CALLS"
poke "$RQ" tick
expect_eq "Q1 precondition: the tick is quiet (QUIET, exit 0)" "0" "$RC"
expect_eq "Q1a AC-2.4 a quiet tick sends nothing, an unsent item on the ledger included" "0" "$(nt_calls)"
gate_line busy billing "stripe charges create" >> "$(gate_of "$RQ")"
poke "$RQ" tick
expect_eq "Q1b beside it: the same world's GATE tick sends exactly its one request (the counter works here)" \
  "1" "$(nt_calls)"
expect_contains "Q1c …the GATE line, not the card item" "body=poker: GATE busy — billing: stripe charges create" "$(nt_last)"

# THE RUN WORLD, ON ITS OWN COUNT: nothing owed, a dispatch, then one item opened, which the next watcher's pass sends.
RL="$(nt_run nt-landing)"
: > "$NT_CALLS"
nt_stop "$RL"
expect_eq "Q2 a Stop with nothing owed sends nothing" "0" "$(nt_calls)"
NQ_PAYLOAD=$(jq -nc --arg c "$RL" --arg s "$SID" \
  '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"Agent",tool_input:{description:"T1",prompt:"do T1",subagent_type:"bionic:implementor",name:"w99-T1"}}')
( cd "$RL" && env CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$SID" bash "$PREFLIGHT" <<< "$NQ_PAYLOAD" ) >/dev/null 2>&1
expect_eq "Q4 AC-2.4 a dispatch sends nothing" "0" "$(nt_calls)"
export CLAUDE_CONFIG_DIR="$SP_CONFIG_DIR"
nt_owed "$RL" owed_open approve:release "approval: release" 'Approve release?' >/dev/null
nt_pass "$RL"
expect_eq "Q5 beside them, in the same world, an item opened is sent by the next watcher's pass (the counter works here)" \
  "1" "$(nt_calls)"
export CLAUDE_CONFIG_DIR="$NS_CFG"

section "§RESEND: an ask that holds the run is sent again with no turn, at a gap doubled each send up to a ceiling, and never after its ruling (AC-1.1)"
# The watcher's pass calls owed_resend with the sitrep's asks, here at chosen minutes of a stub clock: each side of
# every due send, and between them.
export CLAUDE_CONFIG_DIR="$SP_CONFIG_DIR"; channel_on "$CLAUDE_CONFIG_DIR"
NR_T0=1800000000
NR_ASKS="$(printf 'approve:release\tthe release\tapproval: release\t-\tuser')"
nr_run() {
  local r="$1" m n; shift; NR_SENT=""
  for m in "$@"; do
    n="$(nt_calls)"
    ( cd "$r" && CLAUDE_CODE_SESSION_ID="$SID" BIONIC_NOW_EPOCH=$((NR_T0 + m * 60)) \
        bash -c '. "$1/owed.sh" && owed_resend "$2"' _ "$NT_LIB" "$NR_ASKS" ) >/dev/null 2>&1
    [ "$(nt_calls)" = "$n" ] || NR_SENT="$NR_SENT $m"
  done
  NR_SENT="${NR_SENT# }"
}
nr_open() { BIONIC_NOW_EPOCH="$NR_T0" nt_owed "$1" owed_open approve:release "approval: release" 'Approve release?' >/dev/null; }
RR="$(nt_run nt-resend)"; nr_open "$RR"
: > "$NT_CALLS"
nr_run "$RR" 0 1 15 29 30 31 60 89 90 91 150 209 210 211 300
expect_eq "RS1 the ask is sent at once, then 30 minutes on, then 60, then 120: at 0, 30, 90 and 210 minutes of its hold" \
  "0 30 90 210" "$NR_SENT"
expect_contains "RS1.a …each send saying how long the run has been held" "held 3h 30m" "$(sed -n 4p "$NT_CALLS")"
expect_contains "RS1.b …and what waits behind it" "holds the release" "$(sed -n 4p "$NT_CALLS")"
nr_run "$RR" 449 450 451 600 689 690 691 929 930
expect_eq "RS2 …then at the ceiling of four hours, 450, which is the fifth and the last" "450" "$NR_SENT"
BIONIC_NOW_EPOCH=$((NR_T0 + 931 * 60)) nt_owed "$RR" owed_close approve:release approved >/dev/null
nr_run "$RR" 940 1170 1180 1500
expect_eq "RS3 …and none after its ruling" "" "$NR_SENT"
cp "$NT_CALLS" "$TMPROOT/resend.calls"
RV="$(nt_run nt-repeat)"; nr_open "$RV"
printf 'notify-repeat: 20m 1h\n' > "$RV/.bionic/config.yaml"
nr_run "$RV" $(seq 0 5 180)
expect_eq "RS4 notify-repeat: 20m 1h names the first gap and the ceiling: sent at 0, 20, 60, 120 and 180" "0 20 60 120 180" "$NR_SENT"
RW="$(nt_run nt-repeat-list)"; nr_open "$RW"
printf 'notify-repeat: 10m 5m 30m\n' > "$RW/.bionic/config.yaml"
nr_run "$RW" $(seq 0 5 90)
expect_eq "RS4.a a longer list gives its first as the first gap and its largest as the ceiling: sent at 0, 10, 30, 60 and 90" \
  "0 10 30 60 90" "$NR_SENT"
# An ask that holds nothing, as the sitrep says it, is sent once and not repeated; held work makes it due again.
RN="$(nt_run nt-holds-nothing)"; nr_open "$RN"
NR_KEEP="$NR_ASKS"; NR_ASKS="${NR_ASKS/	the release	/	nothing	}"
nr_run "$RN" $(seq 0 5 130)
expect_eq "RS5 AC-7.1 an ask that holds nothing is sent at 0 and never again" "0" "$NR_SENT"
NR_ASKS="$NR_KEEP"; nr_run "$RN" 135
expect_eq "RS5.a …and the same ask holding the release is due again" "135" "$NR_SENT"

section "§PRIORITY: a send of an ask held an hour goes at high priority, and of one held two hours at urgent (AC-19.5)"
# §RESEND's sends in order: the 2nd at 30 minutes, the 3rd at 90, the 4th at 210.
nr_prio() { sed -n "${1}p" "$TMPROOT/resend.calls" | sed -n 's/.*|prio=//p'; }
expect_eq "PR1 the send at 90 minutes goes at high priority" "high" "$(nr_prio 3)"
expect_eq "PR2 the send at 210 minutes goes urgent" "urgent" "$(nr_prio 4)"
expect_eq "PR3 the sends at 0 and 30 minutes carry no priority" "|" "$(nr_prio 1)|$(nr_prio 2)"

section "§CHANGED: an ask whose stated facts changed is sent at once, inside its old gap; other words alone change nothing (AC-1.3)"
# Sent at 0, the next send is due at 30. At 10 the same key is opened again in other words with no sum, as a second
# opener does; at 13 with a sum of changed facts.
RC2="$(nt_run nt-changed)"; nr_open "$RC2"
: > "$NT_CALLS"
nr_run "$RC2" 0
expect_eq "CH0 precondition: the ask is sent at 0" "0" "$NR_SENT"
BIONIC_NOW_EPOCH=$((NR_T0 + 10 * 60)) nt_owed "$RC2" owed_open approve:release "approval: the release" 'Is the release approved?' >/dev/null
nr_run "$RC2" 11 12
expect_eq "CH1 opened again in other words with no sum: the same round, nothing sent inside its gap" "1|" \
  "$(nt_owed "$RC2" owed_rounds approve:release | /usr/bin/grep -c .)|$NR_SENT"
BIONIC_NOW_EPOCH=$((NR_T0 + 13 * 60)) nt_owed "$RC2" owed_open approve:release "approval: release" 'Approve release 2.0?' 'release 2.0' >/dev/null
nr_run "$RC2" 14 15
expect_eq "CH2 its facts changed: sent at once, at 14, and not again at 15" "14" "$NR_SENT"
expect_contains "CH2.a …with its new words" "body=D1 · Approve release 2.0?" "$(nt_last)"
expect_eq "CH2.b …the old round closed as drawn again, the new one open" "state=closed|by=drawn again;state=open" \
  "$(nt_owed "$RC2" owed_lines | awk -F'|' '$3 == "key=approve:release" { print $4 ($4 == "state=closed" ? "|" $5 : "") }' | paste -sd';' -)"
# Two tasks waiting on one approval are two WAIT lines in one pass, each opening the approval in its own words.
export CLAUDE_CONFIG_DIR="$NS_CFG"
RC3="$(nk_world nt-changed-two "| T6 | 4 | build | waits on the release too | implementor | approval:release | 15 | REQ-x | payload/w.sh | pending | |")"
: > "$NT_CALLS"
poke_pressure "$RC3" 8192 1.0 tick
expect_eq "CH3 precondition: the tick prints a WAIT on the release approval for T4 and for T6" "2" \
  "$(s47_lines WAIT | /usr/bin/grep -c ' — approval:release$')"
nt_pass "$RC3"; poke_pressure "$RC3" 8192 1.0 tick; nt_pass "$RC3"
expect_eq "CH3.a two tasks waiting on one approval: one round, sent once over two passes" "1|1" \
  "$(nt_owed "$RC3" owed_rounds approve:release | /usr/bin/grep -c .)|$(nt_calls)"
# A budget ask names the counts at the landing; the sum is its kind, its task and the raise it proposes.
nb_over() {  # <root> <check line> [<row>] -> the landing's overrun asks for the row (T1), opened as worktree.sh opens them
  ( cd "$1" && CLAUDE_CODE_SESSION_ID="$SID" bash -c '. "$1/loader.sh" && bionic_need worktree.sh _wt_overruns && _wt_overruns "$2" "$3" "$5" past "$4"' \
      _ "$NT_LIB" "$1" "$(nt_plan "$1")" "$2" "${3:-T1}" ) >/dev/null 2>&1
  nt_owed "$1" owed_send
}
RC4="$(nt_run nt-changed-budget)"
: > "$NT_CALLS"
nb_over "$RC4" "overrun: code 1121/1000 · past 10"
expect_eq "CH4 precondition: the landing past its rule opens budget:code and sends it" "1" "$(nt_calls)"
nb_over "$RC4" "overrun: code 1125/1000 · past 10"
expect_eq "CH4.a the counts moved, the raise it proposes (130) the same: not sent again" "1" "$(nt_calls)"
nb_over "$RC4" "overrun: code 1300/1000 · past 10"
expect_eq "CH4.b the raise it proposes moved to 300: a new question, sent" "2" "$(nt_calls)"
expect_contains "CH4.c …naming the new raise" "--to 300" "$(nt_last)"
nb_over "$RC4" "overrun: code 1500/1000 · past 10" T2
expect_eq "CH4.d a second row over the same budget opens nothing and changes nothing: two rounds, two sends, the open one of T1" \
  "2|2|budget: code of T1" "$(nt_owed "$RC4" owed_rounds budget:code | /usr/bin/grep -c .)|$(nt_calls)|$(nt_owed "$RC4" owed_list | awk -F'\t' '$1 == "budget:code" { print $3 }')"
# A decision put again states its title and options; its wait line moves with the clock and is no fact of it.
uh_world() {
  local r; r="$(make_repo "$1")"; new_roster "$r"; bound_ago "$r"
  bind_marker "$r" "$(sp_plan_at_step "$r" 3 "| T1 | 4 | build | a row | implementor | — | 15m | REQ-x | a.sh | pending |")"
  printf '%s' "$r"
}
RC5="$(uh_world nt-changed-decide)"
: > "$NT_CALLS"
poke "$RC5" decisions put D1 'the split' T1 "${PUT_PARTS[@]}"; nt_owed "$RC5" owed_send
expect_eq "CH5 precondition: decisions put opens decide:D1 and it is sent" "0|1" "$RC|$(nt_calls)"
poke "$RC5" decisions put D1 'the split' T1 "${PUT_AGAIN[@]}"; nt_owed "$RC5" owed_send
expect_eq "CH5.a put again unchanged (exit 0): one round, not sent again" "0|1|1" "$RC|$(nt_owed "$RC5" owed_rounds decide:D1 | /usr/bin/grep -c .)|$(nt_calls)"
poke "$RC5" decisions put D1 'the split, by file' T1 "${PUT_AGAIN[@]}"; nt_owed "$RC5" owed_send
expect_eq "CH5.b put again with a new title (exit 0): a new round, sent at once" "0|2|2" "$RC|$(nt_owed "$RC5" owed_rounds decide:D1 | /usr/bin/grep -c .)|$(nt_calls)"
expect_contains "CH5.c …naming the new title" "the split, by file" "$(nt_last)"
CH5_SAID="$(nt_last | sed 's/.*|title=//; s/|prio=.*//; s/|body=/ /')"
expect_eq "CH5.d the notice is plain text" "1|0" \
  "$(printf '%s\n' "$CH5_SAID" | /usr/bin/grep -cF 'Reply "1"')|$(printf '%s\n' "$CH5_SAID" | /usr/bin/grep -cE '\*|#|\||`|_')"
export CLAUDE_CONFIG_DIR="$NS_CFG"

section "§UNHEARD: with no channel declared, the commit wall's refusal, decisions put, the tick and the sitrep each print the no-channel line (AC-19.1)"
# The line is read from its one home. The world: a run at Step 3 with no row open, so only the person can move the run.
NT_UNHEARD="notify: $(bash -c '. "$1/owed.sh" >/dev/null 2>&1; printf %s "${OWED_UNHEARD:-}"' _ "$NT_LIB")"
expect_ne "UH0 precondition: owed.sh names the no-channel line" "notify: " "$NT_UNHEARD"
uh_has() { printf '%s\n' "$1" | /usr/bin/grep -cF "$NT_UNHEARD" | tr -d ' '; }
uh_commit() {
  local h; h="$(git -C "$1" rev-parse HEAD)"
  cw_commit "$1" "$(eg6_plan 6 wave "$(eg6_reading "$h" evidence pass)
$(eg6_reading "$h" adversarial pass)
$(eg6_reading "$h" structure fail record/w27/structure-new.md)")"
}
channel_off "$NS_CFG"
RUH="$(uh_world nt-unheard)"; PUH="$(nt_plan "$RUH")"
poke "$RUH" decisions put D1 'which way the tick goes' T1 "${PUT_PARTS[@]}"
expect_eq "UH1 decisions put, no channel: the put prints the no-channel line once" "0|1" "$RC|$(uh_has "$OUT")"
poke "$RUH" tick
expect_eq "UH2 the tick over the decision on the person: ON-YOU, and the no-channel line once" "ON-YOU|1" \
  "$(printf '%s\n' "$OUT" | sed -n 's/^poker-tick\/v1|.*|decision=\([^|]*\)|.*$/\1/p')|$(uh_has "$OUT")"
poke "$RUH" sitrep "$PUH"
expect_eq "UH3 the sitrep's sheet holding the blocking ask: the no-channel line once" "0|1" "$RC|$(uh_has "$OUT")"
RUC="$(mk_repo nt-unheard-gate)"
uh_commit "$RUC"
expect_eq "UH4 the commit wall's refusal that opens a waiver: refused, and the no-channel line once" "2|1" "$CW_RC|$(uh_has "$CW_ERR")"
# THE SAME FOUR WITH THE CHANNEL CONFIRMED: each print still happens, and none carries the line.
uh_confirm() {
  channel_on "$NS_CFG"
  CLAUDE_CONFIG_DIR="$NS_CFG" bash -c '. "$1/notify.sh"; echo "confirmed=$(_notify_sum "$(_notify_topic)")" >> "$(notify_file)"' _ "$NT_LIB"
}
uh_confirm
poke "$RUH" decisions put D2 'which way the sitrep goes' T1 "${PUT_PARTS[@]}"
expect_eq "UH5 a channel confirmed: the put prints, without the line" "0|yes|0" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -q '^put: D2 ' && echo yes)|$(uh_has "$OUT")"
forget_digest "$RUH"; poke "$RUH" tick
expect_eq "UH6 …the tick still says ON-YOU, without the line" "1|0" \
  "$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^poker: ON-YOU ' | tr -d ' ')|$(uh_has "$OUT")"
poke "$RUH" sitrep "$PUH"
expect_eq "UH7 …the sheet still lists the ask, without the line" "yes|0" \
  "$(printf '%s\n' "$OUT" | /usr/bin/grep -q '^ask: key=decide:D1 ' && echo yes)|$(uh_has "$OUT")"
uh_commit "$RUC"
expect_eq "UH8 …the commit wall still refuses, without the line" "2|0" "$CW_RC|$(uh_has "$CW_ERR")"
# uh_reach <repo> <text> -> how often the tick, the same tick again and the situation report each say <text>.
uh_reach() {
  local o="" a; forget_digest "$1"
  for a in tick tick "sitrep $(nt_plan "$1")"; do
    poke "$1" $a; o="$o|$RC:$(printf '%s\n' "$OUT" | /usr/bin/grep -cF -- "$2")"
  done
  printf '%s' "${o#|}"
}
section "§FAILED-SEND: a send that failed is said by the tick and the situation report until one goes (AC-14.2)"
# The channel is confirmed and nothing waits on the person, so the failure alone can make either speak.
RFS="$(uh_world nt-failed)"
expect_eq "FS1 before a send fails neither speaks of the channel" "0:0|0:0|0:0" "$(uh_reach "$RFS" 'notify: ')"
FS_WHY='notify: failing — the last send failed (curl exited 7), so the person may be unreachable'
NT_CURL_RC=7 nt_owed "$RFS" notify_send t b
expect_eq "FS2 a send that fails with no question behind it: each says so, and why" "0:1|0:1|0:1" "$(uh_reach "$RFS" "$FS_WHY")"
nt_owed "$RFS" notify_send t b
expect_eq "FS3 …and a good send clears it" "0:0|0:0|0:0" "$(uh_reach "$RFS" 'notify: ')"

section "§REMINDER-CAP: one question is sent five times and no sixth, and the situation report says so (AC-14.3)"
RCP="$(uh_world nt-cap)"; NR_ASKS="$(printf 'decide:D1\tT1\tthe way\t-\tuser')"
poke "$RCP" decisions put D1 'the way' T1 "${PUT_PARTS[@]}"
CP_WHY='no answer after 5 sends of decide:D1, and no more go out'
nr_run "$RCP" 0 30 90 210
expect_eq "CP1 after four sends neither says the reminders ran out" "0 30 90 210|0:0|0:0|0:0" "$NR_SENT|$(uh_reach "$RCP" 'notify: ')"
nr_run "$RCP" 450 690 930 9000
expect_eq "CP2 the fifth goes and no sixth, however late" "450" "$NR_SENT"
expect_eq "CP2a …and on a confirmed channel each says the person may be unreachable, and why" "0:1|0:1|0:1" \
  "$(uh_reach "$RCP" "notify: unanswered — $CP_WHY, so the person may be unreachable")"

section "§UNREACHABLE: an unconfirmed channel, or reminders that ran out, reads as a person who may be unreachable (AC-14.4)"
channel_on "$NS_CFG"
UR_WHY='notify: unconfirmed — no test message to its address has been answered, so the person may be unreachable'
expect_eq "UR1 a channel file nobody confirmed, no question waiting: each says so" "0:1|0:1|0:1" "$(uh_reach "$RFS" "$UR_WHY")"
expect_eq "UR2 …and with the reminders run out, both reasons" "0:1|0:1|0:1" "$(uh_reach "$RCP" "confirms the channel · $CP_WHY")"
channel_off "$NS_CFG"
expect_eq "UR3 no channel declared is said where a question waits, not where none does" "0:1|0:0|0:1 0:0|0:0|0:0" \
  "$(uh_reach "$RUH" "$NT_UNHEARD") $(uh_reach "$RFS" 'notify: ')"
uh_confirm
poke "$RCP" decisions put D1 'the other way' T1 "${PUT_AGAIN[@]}"
nr_run "$RCP" 9030
expect_eq "UR4 a question put again on changed facts is a new one: sent, and nothing is said" "9030|0:0|0:0|0:0" "$NR_SENT|$(uh_reach "$RCP" 'notify: ')"

section "§CONFIRMED: only the word its test message carried, typed back, confirms the channel (AC-14.1)"
# The real setup, its answer on stdin; the word is read from the stand-in sender's record, and no row prints it.
CF="$TMPROOT/cf"; mkdir -p "$CF"; CF_F="$CF/bionic/notify"
cf_topic() { printf 'BIONIC_NTFY_TOPIC=%s\n' "$1" > "$CF/cron.env"; }
cf_setup() {  # [<answer>] -> CF_OUT, CF_N: its output and how many sends it made; no answer is a closed stdin
  : > "$NT_CALLS"
  CF_OUT="$({ [ $# -eq 0 ] || printf '%s\n' "$1"; } | env CLAUDE_CONFIG_DIR="$CF" BIONIC_CLAUDE_HOME="$CF" \
    PATH="$NT_BIN:/usr/bin:/bin" bash "$BIONIC_SCRIPTS_DIR/payload/scripts/setup.sh" --only notify 2>&1)"
  CF_N="$(nt_calls)"
}
cf_word() { nt_last | sed -n 's/.*word: \([a-p]\{6\}\)|.*/\1/p'; }
# Each state is asked with no program on PATH: a tick that waits on the person asks it, and has no start to spare.
cf_lib() { CLAUDE_CONFIG_DIR="$CF" BIONIC_CLAUDE_HOME="$CF" bash -c '. "$1/owed.sh"; PATH=/nonexistent; "$2"' _ "$NT_LIB" "$1" 2>/dev/null; }
cf_has() { case "$1" in *"$2"*) echo yes ;; *) echo no ;; esac; }
cf_topic cf-topic-one
expect_eq "CF0 no channel file: absent" "absent" "$(cf_lib notify_state)"
cf_setup y; W1="$(cf_word)"
expect_eq "CF1 setup declares and its test message, carrying a word, goes: unconfirmed" "1|6|unconfirmed" "$CF_N|${#W1}|$(cf_lib notify_state)"
expect_eq "CF1a …setup says a word is awaited, and neither it nor the file holds the word or the address" "yes|no|no|no" \
  "$(cf_has "$CF_OUT" 'type the word')|$(cf_has "$CF_OUT$(cat "$CF_F")" "${W1:-topic}")|$(cf_has "$CF_OUT" cf-topic-one)|$(cf_has "$(cat "$CF_F")" cf-topic-one)"
expect_eq "CF1b …and the one sentence about reach says so" "yes" "$(cf_has "$(cf_lib owed_unheard)" 'notify: unconfirmed — ')"
cf_setup; expect_eq "CF2 nobody answers: the question stands, nothing is sent" "yes|0|unconfirmed" "$(cf_has "$CF_OUT" 'not asked')|$CF_N|$(cf_lib notify_state)"
for a in '' yess "x$W1"; do
  cf_setup "$a"; expect_eq "CF3 an answer that is not the word (${#a} long) confirms nothing and sends nothing" "0|unconfirmed" "$CF_N|$(cf_lib notify_state)"
done
sed 's/^title-prefix=.*/title-prefix=mine/' "$CF_F" > "$CF/f" && cat "$CF/f" > "$CF_F"
cf_setup y; W2="$(cf_word)"
cf_setup "$W1"; expect_eq "CF4 a new message goes on a yes, and the old one's word is spent" "6|unconfirmed" "${#W2}|$(cf_lib notify_state)"
cf_setup " $(printf %s "$W2" | tr a-p A-P) "
expect_eq "CF5 the new word, as a phone capitalises it: confirmed, the person's prefix kept" "0|confirmed|title-prefix=mine|" \
  "$CF_N|$(cf_lib notify_state)|$(/usr/bin/grep '^title-prefix' "$CF_F")|$(cf_lib owed_unheard)"
cf_setup y; expect_eq "CF5a …and setup then asks and sends nothing" "yes|0" "$(cf_has "$CF_OUT" 'confirmed in')|$CF_N"
cf_topic cf-topic-two
expect_eq "CF6 the address changes: unconfirmed again" "unconfirmed" "$(cf_lib notify_state)"
cf_setup "$W2"; expect_eq "CF6a …and the old address's word does not confirm the new one" "unconfirmed" "$(cf_lib notify_state)"
NT_CURL_RC=7 cf_setup y; expect_eq "CF7 a test message that does not go: unconfirmed, and said" "yes|unconfirmed" "$(cf_has "$CF_OUT" 'did not go')|$(cf_lib notify_state)"
printf 'BIONIC_NTFY_TOPIC=cf-old\n\texport  BIONIC_NTFY_TOPIC="cf-new"\r' > "$CF/cron.env"
cf_setup y; expect_eq "CF7a an address quoted, exported, set twice and ending the file with no newline: the last is sent to, its marks off" "url=https://ntfy.sh/cf-new" \
  "$(nt_last | /usr/bin/grep -o 'url=[^|]*')"
for a in 'cf topic' 'cf|topic'; do cf_topic "$a"
  expect_eq "CF8 an address no send can use, '${a:2:1}' in it: failing, its reason in the sentence, its text not" "failing|yes|no" \
    "$(cf_lib notify_state)|$(cf_has "$(cf_lib owed_unheard)" 'is not an ntfy topic')|$(cf_has "$(cf_lib owed_unheard)" 'cf')"
done

section "§SWITCH: one variable silences every send, and a typed approval is still found (AC-24.1)"
export CLAUDE_CONFIG_DIR="$SP_CONFIG_DIR"
channel_on "$CLAUDE_CONFIG_DIR"
RW="$(nt_run nt-switch)"
nt_owed "$RW" owed_open --answers approved approve:release "approval: release" 'Approve release?' >/dev/null
expect_eq "W0 precondition: the item is open and unsent (the reader works on this fixture)" \
  "approve:release" "$(nt_owed "$RW" owed_unsent)"
: > "$NT_CALLS"
BIONIC_NOTIFY=off nt_pass "$RW"
expect_eq "W1 AC-24.1 under BIONIC_NOTIFY=off a watcher's pass with an unsent item sends nothing" "0" "$(nt_calls)"
expect_eq "W1a …and marks nothing sent: the item waits for a channel" "approve:release" "$(nt_owed "$RW" owed_unsent)"
expect_eq "W1b …notify_declared answers no under the switch" "1" \
  "$(BIONIC_NOTIFY=off bash -c '. "$1/notify.sh"; notify_declared; echo $?' _ "$NT_LIB" 2>/dev/null)"
expect_eq "W1c …and notify_send under it leaves NOTIFY_RC 1, no call" "1:0" \
  "$(BIONIC_NOTIFY=off bash -c '. "$1/notify.sh"; notify_send t b; echo "$NOTIFY_RC:$(/usr/bin/grep -c "^url=" "$2")"' _ "$NT_LIB" "$NT_CALLS" 2>/dev/null)"
expect_eq "W1d …and the unheard line, a channel declared, says sends are silenced" "notify: off — sends are silenced, so an ask reaches the person only in this chat" \
  "$(BIONIC_NOTIFY=off bash -c '. "$1/owed.sh"; owed_unheard' _ "$NT_LIB" 2>/dev/null)"
nt_pass "$RW"
expect_eq "W2 beside it, the same world without the switch sends the one item (the counter works here)" \
  "1" "$(nt_calls)"
nt_owed "$RW" owed_open approve:step1 "approval: step1" 'Approve step 1?' >/dev/null
BIONIC_NOTIFY=on nt_pass "$RW"
expect_eq "W2a any value but off leaves the channel as declared: a new item is sent" "2" "$(nt_calls)"

section "§WATCHER: a watcher's facts file in the run's environment reaches no tick the suite starts"
# fails-when: BIONIC_WATCH_FACTS left out of lib/detach.sh DETACH_SCRUB, which lib/suite.sh BIONIC_SUITE_SCRUB carries: a
# run the watcher's pass started hands the pass's facts file to every fixture tick, which writes it and resends the ask.
channel_on "$CLAUDE_CONFIG_DIR"
# The watcher sends the person's ask only when the person alone can move the run, so its world holds no row in flight:
# a row the log holds active on no roster is an orphan, and the tick then says work is still owed, not the person.
nx_world() {
  local r; r="$(make_repo "$1")"; new_roster "$r"
  s47_plan "$r" 2 \
    "| T4 | 4 | build | waits on the release approval | implementor | approval:release | 15 | REQ-x | payload/z.sh | pending | |" >/dev/null
  ( cd "$r" && git add -f .bionic/docs && git commit -qm fixture ) >/dev/null 2>&1
  printf '%s' "$r"
}
NX_F="$TMPROOT/watcher.facts"; : > "$NX_F"
NX_IN="$(BIONIC_WATCH_FACTS="$NX_F" bash -c '. "$1/suite.sh" && _bionic_suite_env "" "$2" && printf %s "${BIONIC_WATCH_FACTS-}"' _ "$NT_LIB" "$TMPROOT")"
RX="$(nx_world nt-watcher)"; : > "$NT_CALLS"
BIONIC_WATCH_FACTS="$NX_IN" poke_pressure "$RX" 8192 1.0 tick
expect_eq "WF1 under what the suite's scrub passes of a watcher's facts file, the tick sends nothing by itself" "0" "$(nt_calls)"
expect_eq "WF1a …and leaves the watcher's file empty" "" "$(cat "$NX_F")"
BIONIC_WATCH_FACTS="$NX_F" poke_pressure "$RX" 8192 1.0 tick
expect_eq "WF2 beside it, the same tick handed the file itself sends the ask (the plant proved)" "1" "$(nt_calls)"
expect_contains "WF2a …and writes the watcher's file" "watch-facts/v1" "$(cat "$NX_F")"

section "§ANSWERS: an ask records the answers it accepts and states them where it is shown; one an open ask holds is named (AC-9.1)"
# fails-when: owed_open drops the answers, the prompt states other words than the record holds, put prints other words
# than its ask records, a second ask that accepts `approved` records it bare, decisions put asks with no option count,
# or an opener of a person's ask passes none.
export CLAUDE_CONFIG_DIR="$SP_CONFIG_DIR"
an_kv() { nt_owed "$1" owed_lines | /usr/bin/grep -F "|key=$2|" | tail -1 | tr '|' '\n' | sed -n "s/^$3=//p"; }
an_open() { ( cd "$1" && CLAUDE_CODE_SESSION_ID="$SID" bash -c '. "$1/owed.sh" && shift && owed_open "$@" && printf "%s|%s" "$OWED_ANSWERS" "$OWED_PROMPT"' _ "$NT_LIB" "${@:2}" ) 2>/dev/null; }
RA="$(nt_run nt-answers)"
# nt_put_at <repo> <step> <name> -> NT_OUT: the step put while it is the run's step, the run then back at Step 3
nt_put_at() { nt_current "$1" "$2"; poke "$1" put "$3"; NT_OUT="$OUT"; nt_current "$1" 3; }
nt_put_at "$RA" 1 step1
AN_Q='D1 · Do you approve these requirements? Reply "approved" or "yes".'
expect_eq "AS1 the ask step 1's put opens records its answer, and yes, as it proposes" "approved;yes" "$(an_kv "$RA" approve:step1 answers)"
expect_eq "AS1a …and its prompt states it" "$AN_Q" "$(an_kv "$RA" approve:step1 prompt)"
expect_eq "AS1b …put prints the line the record holds" "1" "$(printf '%s\n' "$NT_OUT" | /usr/bin/grep -cxF "question: $AN_Q" | tr -d ' ')"
an_rounds() { nt_put_at "$RA" 1 step1; nt_owed "$RA" owed_rounds approve:step1 | cut -f2,3 | tr '\t\n' ': '; }
AN_1="$(an_rounds)"; echo >> "$(nt_plan "$RA")"; AN_2="$(an_rounds)"; echo >> "$(nt_req "$RA")"
expect_eq "AS1c a step put again is one round, over a changed plan too; over a changed step document, its round closes and the next opens" "1:open |1:open |1:closed 2:open " "$AN_1|$AN_2|$(an_rounds)"
AN_R='D2 · Approve the release? Reply "release: approved".'
expect_eq "AS2 a second ask that accepts approved while step1 is open states it with its name" "release: approved|$AN_R" \
  "$(an_open "$RA" --answers approved approve:release 'approval: release' 'Approve the release?')"
expect_eq "AS2a …and the record holds what the prompt states" "release: approved|$AN_R" \
  "$(an_kv "$RA" approve:release answers)|$(an_kv "$RA" approve:release prompt)"
expect_eq "AS2b …while the first keeps its bare answers" "approved;yes" "$(an_kv "$RA" approve:step1 answers)"
expect_eq "AS3 a name already taken falls back to the whole key" "waive:release: approved;waive" \
  "$(an_open "$RA" --answers 'approved; waive ;approved' waive:release 'waiver: release' 'Waive it?' | cut -d'|' -f1)"
expect_eq "AS4 an open ask opened again keeps its record and says it" "release: approved|$AN_R" \
  "$(an_open "$RA" --answers yes approve:release 'approval: release' 'Again?')"
nt_owed "$RA" owed_open approve:old 'approval: old' 'Approve old?' >/dev/null
expect_eq "AS5 an ask opened with no answers keeps its prompt as given" "Approve old?" "$(an_kv "$RA" approve:old prompt)"
expect_eq "AS5a …and holds no answers field" "" "$(an_kv "$RA" approve:old answers)"
expect_eq "AS5b owed_answers_of reads an open ask's answers" "release: approved" "$(nt_owed "$RA" owed_answers_of approve:release)"
nt_owed "$RA" owed_answers_of approve:old; AN_RC=$?
expect_eq "AS5c …and an ask older code opened as none, without error" "1|" "$AN_RC|$(nt_owed "$RA" owed_answers_of approve:old 2>&1)"
nt_owed "$RA" owed_open --answers - gate:nt 'gate act: nt' 'poker: GATE nt' >/dev/null
expect_eq "AS6 an ask an event closes records - and states no reply" "-|poker: GATE nt" \
  "$(an_kv "$RA" gate:nt answers)|$(an_kv "$RA" gate:nt prompt)"
# THE DECISION: its answers are its option numbers, named once another open decision holds them.
RAD="$(uh_world nt-answers-decide)"
poke "$RAD" decisions put D1 'the first' T1 "${PUT_PARTS[@]}"
expect_eq "AS7 decisions put records its options as the answers" "0|1;2;yes" "$RC|$(an_kv "$RAD" decide:D1 answers)"
expect_contains "AS7a …and prints them as its reply line" 'Reply **1** or **2**' "$OUT"
poke "$RAD" decisions put D2 'the second' T1 "${PUT_PARTS[@]}" --option 'the third way' --answer 'a week' --answer 'none'
expect_eq "AS7b a second decision names the numbers the first holds" 'D2: 1;D2: 2;3;D2: yes' "$(an_kv "$RAD" decide:D2 answers)"
expect_contains "AS7c …in its prompt" 'Reply "D2: 1", "D2: 2", "3" or "D2: yes".' "$(an_kv "$RAD" decide:D2 prompt)"
poke "$RAD" decisions put D3 'the third' T1
expect_eq "AS7d a put with no option is refused, naming the form" "1|yes|" \
  "$RC|$(printf '%s' "$OUT" | /usr/bin/grep -q -- 'lacks .*--option or --patch' && echo yes)|$(an_kv "$RAD" decide:D3 key)"
# THE OPENERS: every call that opens an ask passes its answers; `-` for one an event closes.
AN_SITES="$(cd "$BIONIC_SCRIPTS_DIR" && /usr/bin/grep -nE '(^|[^_[:alnum:]-])(owed_open|proof_owed open) ' hooks/*.sh hooks/poker/*.sh payload/scripts/*.sh payload/scripts/lib/*.sh \
  | /usr/bin/grep -vE ':[0-9]+:[[:space:]]*#|declare -F owed_open|bionic_need owed.sh owed_open|owed_open\(\)|# owed_open|owed_open "\$@"')"
expect_ne "AS8 the scan finds the openers (the extractor works)" "0" "$(printf '%s\n' "$AN_SITES" | /usr/bin/grep -c 'payload/scripts/lib/plan-read.sh:.*approve:step')"
expect_eq "AS8a every opener passes its answers" "" \
  "$(printf '%s\n' "$AN_SITES" | /usr/bin/grep -v -- '--answers ' | cut -d: -f1 | sort -u | paste -sd' ' -)"

finish
