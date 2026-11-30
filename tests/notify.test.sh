#!/bin/bash
# tests/notify.test.sh — THE PERSON'S LEDGER AND THE ONE SENDER.
#
# WHAT THIS SUITE IS FOR. Nothing in a run called the person: the harness's push reaches a phone
# only while Remote Control is connected, and the tick's GATE line told the orchestrator to use
# "the human's own notify channel", which did not exist. D2 adds a store of what the person owes
# (payload/scripts/lib/owed.sh, `.bionic/tmp/owed-<session>.state`), written by the sources that
# leave the person a decision (the Step cards, the tick's GATE) and closed by the verbs that
# record the answer, and one sender (payload/scripts/lib/notify.sh) that the Stop and the tick
# call once per open item.
#
# THE SECTIONS ARE THE SPEC'S EVAL DESIGN ROWS, in order:
#   §ONCE     AC-2.2 one open key, a Stop sends 1; a second Stop 0; the answer verb closes; a new
#             key sends 1
#   §SOURCES  AC-2.3 (tick half) a tick deciding GATE sends 1, and the next tick 0
#   §QUIET    AC-2.4 a landing, a dispatch, a quiet tick send 0
#   §ASKS     a named approval a row waits on opens one item, at the tick and at the dispatch wall
#   §RESEND   a held ask is sent again at 0, 30, 45, 55, 65 minutes, and not after its ruling
#   §PRIORITY high priority at an hour's hold, urgent at two
#   §UNHEARD  with no channel declared, the commit wall, decisions put, the tick and the sitrep say so
#   §SWITCH   BIONIC_NOTIFY=off sends nothing and marks nothing sent, and a typed approval is still found
#   §WATCHER  a watcher's facts file in the run's environment reaches no tick the suite starts
# T12 adds §SETUP (AC-2.1: setup's notify item and doctor's read-only report), the close-out half
# of §SOURCES (D: a delivered run sends one notification), the gate item's closer (C) and the
# wipe's sparing of a live neighbour's ledger (W).
#
# HERMETIC. `curl` is a stub on PATH that counts its calls and records each one's title and body;
# HOME and CLAUDE_CONFIG_DIR are scratch, so neither the real channel file nor the real cron.env
# can be read, and the session id is the fixture's, so no store of a live session is touched.
#
# FIXTURE FIDELITY. Every fixture is built here from the shapes the shipped code writes: the
# Stop payload is the platform's (tests/stop.test.sh's `fire`), the gate lines are
# hooks/permission-answer.sh's `gate/v1` shape (tests/session-poker-2.test.sh §GATE), the tick
# world is §45's QUIET world, and the cards render artifacts whose stem matches the bound plan
# the way a run's requirements, spec and plan share one. The channel file and cron.env are
# SYNTHESIZED to the shape the brief names (`topic-from=cron.env:BIONIC_NTFY_TOPIC`,
# `title-prefix=`); T12's setup writes the real one.
#
# ANTI-VACUITY. The store reader (`nt_owed`) and the call counter (`nt_calls`) are each proven to
# return a positive reading on a fixture that must produce one (§ONCE 1 and 2) before any zero is
# read through them, and every "sends nothing" row sits beside the positive row of the same
# section on the same counter.
#
# Usage: bash tests/notify.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/swept-marker.sh"
. "$(dirname "$0")/lib/live-answer.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"

command -v jq >/dev/null 2>&1 || { echo "notify: jq absent — suite cannot run"; exit 1; }

POKER="${BIONIC_HOOKS_DIR}/session-poker.sh"
STOP_HOOK="${BIONIC_HOOKS_DIR}/stop.sh"
PREFLIGHT="${BIONIC_HOOKS_DIR}/dispatch-preflight.sh"
CARD_SH="${BIONIC_SCRIPTS_DIR}/payload/scripts/card.sh"
NT_LIB="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"
. "$(dirname "$0")/session-poker.prelude.sh"

# the stub, the scratch home, the channel

NT_HOME="$TMPROOT/home"
mkdir -p "$NT_HOME"
export HOME="$NT_HOME"
NT_BIN="$TMPROOT/bin"
mkdir -p "$NT_BIN"
export NT_CALLS="$TMPROOT/curl.calls"
: > "$NT_CALLS"
# One line per call: `url=<url>|title=<Title header>|body=<-d value>|prio=<Priority header>`, then exit NT_CURL_RC.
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
# NT_CURL_KILL=1: the caller is killed mid-send, after this call is recorded (the Stop's ten seconds).
[ -z "${NT_CURL_KILL:-}" ] || kill -9 "$PPID"
exit "${NT_CURL_RC:-0}"
STUB
chmod +x "$NT_BIN/curl"
export PATH="$NT_BIN:$PATH"
export NT_CURL_RC=0

nt_calls() { /usr/bin/grep -c '^url=' "$NT_CALLS" 2>/dev/null | tr -d ' ' || true; }
nt_last()  { tail -1 "$NT_CALLS" 2>/dev/null; }

channel_on() {  # <config dir> — the declared channel: topic named in cron.env, a title prefix
  mkdir -p "$1/bionic"
  printf 'topic-from=cron.env:BIONIC_NTFY_TOPIC\ntitle-prefix=bionic-fixture\n' > "$1/bionic/notify"
  printf '# fixture cron env\nexport BIONIC_NTFY_TOPIC=fixture-topic-123\n' > "$1/cron.env"
}
channel_off() { rm -f "$1/bionic/notify"; }

# nt_owed <repo> <function> [args...] -> what owed.sh answers, in that repo, for the fixture
# session. Sourced from the shipped library, so the reader is the code under test; `owed_file`
# names the store the session's asks resolve to, the run's log where the session is bound.
nt_owed() {
  local repo="$1"; shift
  ( cd "$repo" && CLAUDE_CODE_SESSION_ID="$SID" bash -c '. "$1/owed.sh" && shift && "$@"' _ "$NT_LIB" "$@" ) 2>/dev/null
}

# nt_stop <repo> [event] [stop_hook_active] -> NT_OUT, NT_RC: the real Stop hook, fed the
# platform's payload, in the scratch home. The transcript is one short user line.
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

# nt_card <repo> <verb> <artifact...> -> NT_OUT, NT_RC: card.sh run from the repo, as the run does.
nt_card() {
  local repo="$1"; shift
  NT_OUT=$(cd "$repo" && CLAUDE_CODE_SESSION_ID="$SID" bash "$CARD_SH" "$@" 2>&1 0<&-)
  NT_RC=$?
}

# the run fixture: a bound plan below Step 3, its requirements and its spec
#
# The three artifacts share the stem `wave-01-fixture`, the way a run's requirements, spec and
# plan do, so the Step cards render the session's own run. The plan carries no approved-by: line
# (a Step-1 card is shown before the plan is approved) and one pending row reading
# approval:release, the name the approve verb is asked to record.
nt_run() {  # <label> -> repo path; bound, committed, a git user
  local r p s q
  r="$(make_repo "$1")"
  git -C "$r" config user.name "Dana Fixture"
  git -C "$r" config user.email "dana@example.invalid"
  p="$r/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
  q="$r/.bionic/docs/specs/epic-99-fixture/wave-01-fixture.requirements.md"
  s="$r/.bionic/docs/specs/epic-99-fixture/wave-01-fixture.spec.md"
  mkdir -p "${p%/*}" "${q%/*}"
  cat > "$p" <<'FIXEOF'
---
governing-skill: superpowers:writing-plans
canonical_sdlc_version: 15
sdlc-step: 3
walk: required
rigor: double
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
  mkdir -p "$r/.bionic/docs/record/wave-01-fixture"
  printf 'run/v1|ev=step|n=%s|at=2026-10-11T00:0%s:00Z\n' 1 1 2 2 3 3 > "$r/.bionic/docs/record/wave-01-fixture/run.log"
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
| REQ-1 | source pin | AC-1.1 the first criterion | static | `grep` | the pin is gone |
FIXEOF
  bound_marker "$r" "$SID" "$p"
  ( cd "$r" && git add -f .bionic/docs && git commit -qm fixture ) >/dev/null 2>&1
  printf '%s' "$r"
}
nt_plan() { printf '%s/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md' "$1"; }
nt_req()  { printf '%s/.bionic/docs/specs/epic-99-fixture/wave-01-fixture.requirements.md' "$1"; }
# nt_current <repo> <step> -> the fixture's run at that step, by a step event. A card opens its step's ask only while
# that step is the run's current one, so a card is rendered through nt_card_at, at the step it draws, and the run goes
# back to the fixture's own step 3, the one the approve verb's commit gate reads.
nt_current() { bash -c '. "$1/proof.sh" && proof_step_event "$2" "$3"' _ "$NT_LIB" "$(nt_plan "$1")" "$2"; }
nt_card_at() {  # <repo> <step> <verb> <artifact> -> nt_card at that step, the plan restored after
  nt_current "$1" "$2"; nt_card "$1" "$3" "$4"; nt_current "$1" 3
}
nt_spec() { printf '%s/.bionic/docs/specs/epic-99-fixture/wave-01-fixture.spec.md' "$1"; }

section "§ONCE: a turn that ends blocked sends one notification, and only one per block (AC-2.2)"
export CLAUDE_CONFIG_DIR="$SP_CONFIG_DIR"
channel_on "$CLAUDE_CONFIG_DIR"
RO="$(nt_run nt-once)"
: > "$NT_CALLS"

nt_card_at "$RO" 1 step1 "$(nt_req "$RO")"
expect_eq "N1 the Step-1 card renders (exit 0)" "0" "$NT_RC"
N_LIST="$(nt_owed "$RO" owed_list)"
expect_nonempty "N1b the store reader answers: the card opened an item (the extractor works)" "$N_LIST"
expect_contains "N1c …keyed approve:step1" "approve:step1" "$(printf '%s\n' "$N_LIST" | cut -f1)"
expect_eq "N1d …and it is unsent" "approve:step1" "$(nt_owed "$RO" owed_unsent)"
expect_eq "N1e rendering a card sends nothing by itself" "0" "$(nt_calls)"

nt_stop "$RO"
expect_eq "N2 AC-2.2 the Stop that ends the blocked turn sends exactly one notification" "1" "$(nt_calls)"
expect_contains "N2b …to the topic named in cron.env, never stored in the channel file" \
  "url=https://ntfy.sh/fixture-topic-123|" "$(nt_last)"
expect_contains "N2c …under the declared title prefix" "|title=bionic-fixture " "$(nt_last)"
expect_regex "N2c2 …with ONE space between the prefix and the title, not two" '[|]title=bionic-fixture [^ ]' "$(nt_last)"
expect_eq "N2d …and the item is marked sent: nothing is unsent" "" "$(nt_owed "$RO" owed_unsent)"
expect_contains "N2e …while it stays open (the block is unresolved)" "approve:step1" "$(nt_owed "$RO" owed_list | cut -f1)"
expect_regex "N2f the bound session's store is its run's log under record/" \
  '/\.bionic/docs/record/wave-01-fixture/run\.log$' "$(nt_owed "$RO" owed_file)"
expect_contains "N2g …where the Stop stamped the item it sent" "|key=approve:step1|state=open|sent=20" \
  "$(nt_owed "$RO" owed_lines)"

nt_stop "$RO"
expect_eq "N3 AC-2.2 a later turn on the same unresolved block sends nothing" "1" "$(nt_calls)"
nt_card_at "$RO" 1 step1 "$(nt_req "$RO")"
nt_stop "$RO"
expect_eq "N3a …nor does the same card rendered again (the open is idempotent per key)" "1" "$(nt_calls)"
nt_stop "$RO" Stop true
expect_eq "N3b …nor a re-entry Stop" "1" "$(nt_calls)"

# A NAMED APPROVAL, answered by its verb. The item is opened through the library, as a source
# would; the approve verb records the user's reply and closes it.
nt_owed "$RO" owed_open approve:release "approval: release" 'Approve release? Reply "approved".' >/dev/null
expect_eq "N4 a second open key is unsent" "approve:release" "$(nt_owed "$RO" owed_unsent)"
nt_stop "$RO" SubagentStop
expect_eq "N4a a subagent's stop is not the person's turn end: it sends nothing" "1" "$(nt_calls)"
nt_stop "$RO"
expect_eq "N4b the next Stop sends it: one more, not two (the first key is already sent)" "2" "$(nt_calls)"
expect_contains "N4c …with its own line" "body=Approve release? Reply \"approved\"." "$(nt_last)"
POKE_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
said_as typed "$RO" 'Ship it.'; CLAUDE_CONFIG_DIR="$SAID_CFG" poke "$RO" approve release 'Ship it.'
POKE_BOUND="$POKE_BOUND_WAS"
expect_eq "N5 the answer verb records the approval (exit 0)" "0" "$RC"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
N_KEYS="$(nt_owed "$RO" owed_list | cut -f1)"
expect_contains "N5a …the store still lists the card's open item (the reader works here)" "approve:step1" "$N_KEYS"
expect_absent "N5b …and the approval's item is closed by the verb that answered it" "approve:release" "$N_KEYS"

nt_card_at "$RO" 2 step2 "$(nt_spec "$RO")"
expect_eq "N6 the Step-2 card renders (exit 0)" "0" "$NT_RC"
N_KEYS="$(nt_owed "$RO" owed_list | cut -f1)"
expect_contains "N6a …it opens approve:step2" "approve:step2" "$N_KEYS"
expect_absent "N6b …and closes approve:step1: a later card is shown only once the earlier one is answered" "approve:step1" "$N_KEYS"
nt_stop "$RO"
expect_eq "N7 AC-2.2 a new key sends one" "3" "$(nt_calls)"
nt_stop "$RO"
expect_eq "N7b …and once" "3" "$(nt_calls)"

nt_card "$RO" step3 "$(nt_plan "$RO")"
expect_eq "N8 the Step-3 card renders (exit 0)" "0" "$NT_RC"
expect_eq "N8a …and its item is unsent" "approve:step3" "$(nt_owed "$RO" owed_unsent)"
printf 'run/v1|ev=approval|key=step3|by=Dana Fixture|said=approved|at=2026-10-11T00:00:00Z\n' >> "$RO/.bionic/docs/record/wave-01-fixture/run.log"
nt_stop "$RO"
expect_eq "N8b a plan approved before the turn ended owes nothing: the Stop closes the step items and sends none" \
  "3" "$(nt_calls)"
N_KEYS="$(nt_owed "$RO" owed_list | cut -f1)"
expect_absent "N8c …approve:step3 is closed" "approve:step3" "$N_KEYS"
expect_absent "N8d …and approve:step2 with it" "approve:step2" "$N_KEYS"

# A CARD THAT IS NOT THIS SESSION'S RUN OWES NOTHING. Another run's requirements, rendered in the
# same root (a suite rendering its fixtures, a reader comparing waves), open no item.
RO2="$(nt_run nt-other)"
mkdir -p "$RO2/.bionic/docs/specs/epic-98-other"
cp "$(nt_req "$RO2")" "$RO2/.bionic/docs/specs/epic-98-other/wave-02-other.requirements.md"
nt_card_at "$RO2" 1 step1 "$RO2/.bionic/docs/specs/epic-98-other/wave-02-other.requirements.md"
expect_eq "N9 another run's card renders (exit 0)" "0" "$NT_RC"
nt_card_at "$RO2" 1 step1 "$(nt_req "$RO2")"
expect_eq "N9a …and opens nothing: the only item is this run's own card's" "approve:step1" \
  "$(nt_owed "$RO2" owed_list | cut -f1 | tr '\n' ' ' | sed 's/ $//')"

section "§SOURCES: a tick deciding GATE sends one notification per request (AC-2.3, the tick half)"
NS_CFG="$(fake_config_dir nt-gate)"
export CLAUDE_CONFIG_DIR="$NS_CFG"
mkdir -p "$NS_CFG/bionic"; printf '80\n' > "$NS_CFG/bionic/share"
channel_on "$NS_CFG"
NS_TR="$NS_CFG/projects/-fixture-project/$SID.jsonl"
plant_answer "$NS_TR" fresh "busy:running"
gate_of() { printf '%s/.bionic/tmp/gate-%s.state' "$1" "$SID"; }
gate_line() {  # <asker> <category> <head>
  printf 'gate/v1|at=2026-10-11T00:00:00Z|session=%s|asker=%s|category=%s|head=%s\n' "$SID" "$1" "$2" "$3"
}
nt_world() {  # <label> -> a repo: armed, one open row inside its duration (the QUIET world)
  local r; r="$(make_repo "$1")"; new_roster "$r"; bound_ago "$r"
  add_row "$r" name=busy deliverable="$r/never-written.md" duration="4 hours" launched_at="$(iso_ago 60)"
  printf '%s' "$r"
}
RS="$(nt_world nt-gate)"
: > "$NT_CALLS"
gate_line w99-T1 leaves-the-machine "git push origin wave/99-fx" >> "$(gate_of "$RS")"
poke "$RS" tick
expect_eq "S1 precondition: the tick decides NOTIFY on the gate request (exit 0)" "0" "$RC"
expect_eq "S2 AC-2.3 the tick that raises the GATE sends one notification" "1" "$(nt_calls)"
expect_contains "S2a …carrying the GATE line it printed" \
  "body=poker: GATE w99-T1 — leaves-the-machine: git push origin wave/99-fx" "$(nt_last)"
expect_contains "S2b …and the request is on the person's ledger" "gate:" "$(nt_owed "$RS" owed_list | cut -f1)"
poke "$RS" tick
expect_eq "S3 the next tick does not raise it again, and sends nothing" "1" "$(nt_calls)"
gate_line lead credentials "cat ~/.ssh/id_ed25519" >> "$(gate_of "$RS")"
poke "$RS" tick
expect_eq "S4 a new request raises again and sends one, only its own" "2" "$(nt_calls)"
expect_contains "S4a …the new request's line" "body=poker: GATE lead — credentials: cat ~/.ssh/id_ed25519" "$(nt_last)"

# T12: THE GATE ITEM'S CLOSER. A gate item is closed when the gate is no longer raised: its key
# is gone from `gate_raised=` (the request left the gate file). Two requests are raised, one is
# cleared, then the other. The positive (two items open, two sent) is read through the same
# `nt_owed` reader before any item is read as closed.
RG="$(nt_world nt-gate-close)"
: > "$NT_CALLS"
gate_line w99-T1 leaves-the-machine "git push origin wave/99-fx" >> "$(gate_of "$RG")"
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

# ---- T12: CLOSE-OUT'S DELIVERY (AC-2.3, the close half). A run delivered at close sends one
# notification, once. The fixture is close-out's own (a git project at Step 8 that `run`
# takes to delivered): its builders are tests/lib/close-out-fixture.sh, which every close-out part
# loads too, so this suite holds no second copy of the fixture and a builder that changes there
# changes here.
. "$(dirname "$0")/lib/close-out-fixture.sh" || { echo "notify.test.sh: cannot load lib/close-out-fixture.sh"; exit 1; }
REPO_ROOT="$BIONIC_SCRIPTS_DIR"
SCRIPT="$REPO_ROOT/payload/scripts/close-out.sh"
PLAN_REL=".bionic/docs/plans/epic-fx/wave-01-fixture.plan.md"; LOG_REL=".bionic/docs/record/wave-01-fixture/run.log"
UNITS_LIB="$REPO_ROOT/payload/scripts/lib/units.sh"
SANDBOX="$(cd "$(mktemp -d "$TMPROOT/co.XXXXXX")" && pwd -P)"
SB_HOME="$SANDBOX/home"; mkdir -p "$SB_HOME/.claude"
export GIT_AUTHOR_NAME=fixture GIT_AUTHOR_EMAIL=fixture@example.invalid
export GIT_COMMITTER_NAME=fixture GIT_COMMITTER_EMAIL=fixture@example.invalid
CO_SIDA="nt-closeout-session-a1a1a1a1"
channel_on "$SB_HOME/.claude"

PD="$(mk_fixture nt-deliver)"; advance_to "$PD" 8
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
PN="$(mk_fixture nt-nochannel)"; advance_to "$PN" 8
run_close_as "$CO_SIDA" "$PN" run
expect_eq "D5 AC-2.5 with no channel the close still delivers (exit 0)" "0" "$CO_RC"
expect_contains "D5a …to the same delivered line" "step9: delivered:" "$CO_OUT"
expect_eq "D5b …and sends nothing" "0" "$(nt_calls)"
expect_eq "D5c …and leaves nothing under .bionic/tmp (no ledger written for a channel nobody declared)" "0" \
  "$(find "$PN/.bionic/tmp" -mindepth 1 -maxdepth 1 | wc -l | tr -d ' ')"

channel_on "$SB_HOME/.claude"
export NT_CURL_RC=7
PF="$(mk_fixture nt-failing)"; advance_to "$PF" 8
run_close_as "$CO_SIDA" "$PF" run
expect_eq "D6 AC-2.5 a delivery send that fails does not fail the close (exit 0)" "0" "$CO_RC"
expect_contains "D6a …and the delivered line is printed" "step9: delivered:" "$CO_OUT"
expect_eq "D6b …the send was attempted (the failing stub was reached)" "1" "$(nt_calls)"
export NT_CURL_RC=0

# T12: THE WIPE SPARES A LIVE NEIGHBOUR'S LEDGER. `owed` is a session-state class, so
# close-out's tmp wipe keeps a still-running neighbour's open items and removes a dead one's.
channel_off "$SB_HOME/.claude"
CO_SIDB="nt-closeout-session-b2b2b2b2"; CO_SIDD="nt-closeout-session-d4d4d4d4"
PW="$(mk_fixture nt-wipe)"; advance_to "$PW" 8
plant_tmp_session "$PW" "$CO_SIDA"
for _s in "$CO_SIDA" "$CO_SIDB" "$CO_SIDD"; do
  OWED_ROOT="$PW" OWED_SID="$_s" bash -c '. "$1/owed.sh" && owed_open approve:release "approval: release" "Approve release?"' _ "$NT_LIB"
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
expect_eq "W2a …with its open item" "approve:release" "$(OWED_ROOT="$PW" OWED_SID="$CO_SIDB" bash -c '. "$1/owed.sh" && owed_list' _ "$NT_LIB" | cut -f1)"
expect_eq "W3 this session's own store is removed, like the rest of its state" "no" \
  "$([ -f "$PW/.bionic/tmp/owed-$CO_SIDA.state" ] && echo yes || echo no)"
expect_eq "W3a …and a dead session's store is removed" "no" \
  "$([ -f "$PW/.bionic/tmp/owed-$CO_SIDD.state" ] && echo yes || echo no)"
kill -9 "$NT_LIVE_PID" 2>/dev/null

section "§ASKS: a named approval a row waits on opens one item, at the tick and at the dispatch wall (T35; AC-2.2)"
#
# The tick prints `WAIT <id> — approval:<name>` for a row whose only unmet read is an approval the
# user gives, and the dispatch wall refuses a dispatch of that row naming the approve verb. Both
# open `approve:<name>`, the key the approve verb closes, with the line they printed. A row that
# waits on an approval AND on other work is not yet blocked on the person: it opens nothing.
export CLAUDE_CONFIG_DIR="$NS_CFG"
channel_on "$NS_CFG"
nk_world() {  # <label> -> a repo: armed, bound to a run at 15 at Step 4, its waits in deps, committed, a git user
  local r; r="$(make_repo "$1")"; new_roster "$r"
  git -C "$r" config user.name "Dana Fixture"
  s47_plan "$r" 2 \
    "| T1 | 4 | build | in flight | implementor | — | 30 | REQ-x | payload/x.sh | active | |" \
    "| T4 | 4 | build | waits on the release approval | implementor | approval:release | 15 | REQ-x | payload/z.sh | pending | |" \
    "| T5 | 4 | build | waits on two | implementor | approval:doctrine-growth, T1 | 20 | REQ-x | payload/y.sh | pending | |" >/dev/null
  ( cd "$r" && git add -f .bionic/docs && git commit -qm fixture ) >/dev/null 2>&1
  printf '%s' "$r"
}
nk_reply() { nt_owed "$1" owed_list | awk -F'\t' -v k="$2" '$1 == k { print $4 }'; }  # <repo> <key>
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
expect_eq "AK2b …carrying the line the tick printed" "poker: WAIT T4 — approval:release" "$(nk_reply "$RK" approve:release)"
expect_eq "AK2c the tick sends nothing for it by itself" "0" "$(nt_calls)"
nt_stop "$RK"
expect_eq "AK3 the Stop that ends the blocked turn sends one notification" "1" "$(nt_calls)"
expect_contains "AK3a …carrying the WAIT line" "body=poker: WAIT T4 — approval:release" "$(nt_last)"
poke_pressure "$RK" 8192 1.0 tick
nt_stop "$RK"
expect_eq "AK4 a later turn on the same unresolved approval sends nothing" "1" "$(nt_calls)"
expect_eq "AK4a …and the store holds one open item for it, not two" "1" \
  "$(nt_owed "$RK" owed_list | cut -f1 | /usr/bin/grep -c '^approve:release$')"
POKE_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
said_as typed "$RK" 'Ship it.'; CLAUDE_CONFIG_DIR="$SAID_CFG" poke "$RK" approve release 'Ship it.'
POKE_BOUND="$POKE_BOUND_WAS"
expect_eq "AK5 the approve verb records the user's reply (exit 0)" "0" "$RC"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
expect_contains "AK5a …and closes the item it answers" "|key=approve:release|state=closed|by=approve|" \
  "$(nt_owed "$RK" owed_lines)"
poke_pressure "$RK" 8192 1.0 tick
nt_stop "$RK"
expect_eq "AK5b …so the next tick reopens nothing and the next Stop sends nothing" "1" "$(nt_calls)"

# THE DISPATCH WALL. A dispatch of the release row, refused because the approval is not recorded,
# opens the same key with the refusal's own line; a fresh world, so the tick has opened nothing.
RKP="$(nk_world nt-ask-preflight)"
poke_bind "$RKP"
expect_eq "AK6 precondition: the store is empty before the dispatch" "" "$(nt_owed "$RKP" owed_list)"
NK_PAYLOAD=$(jq -nc --arg c "$RKP" --arg s "$SID" \
  '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"Agent",tool_input:{description:"T4",prompt:"do T4\nRow: T4",subagent_type:"bionic:implementor",name:"w99-T4"}}')
NK_OUT="$( cd "$RKP" && env CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$SID" ANTHROPIC_API_KEY=sk-fixture-marker bash "$PREFLIGHT" <<< "$NK_PAYLOAD" 2>&1 )"
expect_contains "AK6a precondition: the wall refuses the dispatch for the approval" "row T4 waits for approval:release" "$NK_OUT"
expect_contains "AK6b AC-2.2 the refusal opens approve:release" "approve:release" "$(nt_owed "$RKP" owed_list | cut -f1)"
expect_contains "AK6c …carrying the refusal's line" "row T4 waits for approval:release" "$(nk_reply "$RKP" approve:release)"
( cd "$RKP" && env CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$SID" ANTHROPIC_API_KEY=sk-fixture-marker bash "$PREFLIGHT" <<< "$NK_PAYLOAD" ) >/dev/null 2>&1

# THE COMMIT WALL'S ASKS (wave-34 T5; REQ-4 AC-4.1, AC-4.2; D14). From Step 6 the evidence gate refuses a commit for
# a question whose newest reading failed, and the matrix arm refuses for a row only the person can let go: a live-tier
# field written n/a, or an auditor's finding a T4 confirmation does not overturn. Each asks the person for a waiver.
# The gate is a pure predicate (the freeze, .claude/rules/hook-authoring.md), so it hands each ask back beside its
# refusal and hooks/bash-walls.sh, the hook that calls it, opens the item, keyed as the answer verb closes it:
# `waive:<question>` and `waive:<AC>`, both closed by `waive`. A question with no reading at all asks the run for a
# reading first, not the person, and opens nothing (the tick's own rule, T35's A-T35-4).
# FIXTURE FIDELITY: bash-walls-egd.test.sh's §EG-DERIVE world, built by its own builders, tests/lib/bash-walls-world.sh (the
# run at 15 eg6_world builds from a plan's text, which the real gate admits at current: 6 bar the readings; the reading
# lines in lib/proof.sh's writer's shape, written into the log as the events a run at 15 holds); the real hook.
. "$(dirname "$0")/lib/bash-walls-world.sh" || { echo "notify.test.sh: cannot load lib/bash-walls-world.sh"; exit 1; }
EG6_LIB="$NT_LIB/proof.sh"
CW_HOOK="${BIONIC_HOOKS_DIR}/bash-walls.sh"
RCW="$(mk_repo nt-ask-gate)"
H_EG6="$(git -C "$RCW" rev-parse HEAD)"
cw_world() {  # <repo> <plan text> [<eval type>] [<log line>...] -> EG6_PAGE, the run at 15 (eg6_world), the session bound to it
  eg6_world "$@"
  bound_marker "$1" "$SID" "$EG6_PAGE" >/dev/null 2>&1
}
cw_commit() {  # <repo> <plan text> [<eval type>] [<log line>...] -> CW_ERR, CW_RC: a main-checkout `git commit` through the hook
  cw_world "$@"
  CW_ERR="$(jq -nc --arg s "$SID" --arg c "$1" \
      '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"Bash",tool_input:{command:"git commit -m x"},tool_use_id:"toolu_nt_ask"}' \
    | ( cd "$1" && env CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$SID" bash "$CW_HOOK" 2>&1 >/dev/null ))"
  CW_RC=$?
}
cw_open() { nt_owed "$1" owed_list | cut -f1 | sort | paste -sd, -; }  # <repo> -> the open keys, sorted, comma-joined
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
expect_contains "AK-6b …naming the failing question" "- structure: the newest review is result=fail" "$CW_ERR"
expect_eq "AK-6 AC-4.1 the question refusal opens waive:structure, the waive verb's key, and nothing for the absent question" \
  "waive:structure" "$(cw_open "$RCW")"
expect_contains "AK-6d …carrying the refusal's line for it" "structure: the newest review is result=fail (evidence=record/w27/structure-new.md)" \
  "$(nk_reply "$RCW" waive:structure)"
cw_commit "$RCW" "$(eg6_plan 6 wave "$CW_FAIL")"

# THE MATRIX ROW'S ASKS. Every reading passes, so only the matrix speaks. A T3 criterion whose proof's evidence is n/a is
# a downgrade only the person makes; a T4 criterion its approval confirms, under a REFUTED evidence review, needs the
# finding settled or the criterion waived. Each opens `waive:<AC>`.
cw_na() { EG6_AC=AC-1 EG6_EVIDENCE=n/a "$@" "$RCW" "$(eg6_plan 6 wave "$CW_READ")" live; }
cw_na cw_commit
expect_eq "AK-7 precondition: a T3 row whose evidence is n/a is refused (exit 2)" "2" "$CW_RC"
expect_contains "AK-7a …in the matrix arm's words" "AC-1 calls its evidence evidence n/a" "$CW_ERR"
expect_eq "AK-7 AC-4.1 the matrix-row ask opens waive:AC-1, the waive verb's key" \
  "waive:AC-1,waive:structure" "$(cw_open "$RCW")"
expect_contains "AK-7b …carrying the refusal's line" "AC-1 calls its evidence evidence n/a" "$(nk_reply "$RCW" waive:AC-1)"
# The ruling is demanded on the advance to 8, the merge: the run's Step 8 holds its cleanup, so the commit is judged by
# the matrix arm. The evidence review at the head failed and was waived, so the auditor's cell is REFUTED.
EG6_AC=AC-2 cw_commit "$RCW" "$(eg6_plan 8 wave "$CW_READ")" human \
  "run/v1|ev=proof|kind=review|head=$H_EG6|question=evidence|result=fail|scope=piece|reader=w-read|evidence=record/generic-evidence.md|at=2026-10-05T00:00:00Z" \
  "run/v1|ev=waiver|question=evidence|head=$H_EG6|by=Dana|said=ship it|at=2026-10-05T00:00:01Z" \
  'run/v1|ev=step|n=8|cleanup=n/a|at=2026-10-05T00:00:02Z' \
  'run/v1|ev=approval|key=AC-2|by=Dana|said=the fixture works|at=2026-10-05T00:00:03Z'
expect_eq "AK-7c precondition: a user-confirmed T4 row under a REFUTED auditor cell is refused (exit 2)" "2" "$CW_RC"
expect_contains "AK-7d …naming the auditor's finding" "the auditor's finding on AC-2 stands" "$CW_ERR"
expect_eq "AK-7e AC-4.1 that ask opens waive:AC-2" "waive:AC-1,waive:AC-2,waive:structure" "$(cw_open "$RCW")"

# THE ANSWER CLOSES IT. `waive <AC>` writes the criterion's waiver event on the person's words and closes `waive:<AC>`; the
# transcript is the CLI's typed-prompt shape (tests/fixtures/transcript-move), under a config dir of the verb's own, so
# the section's transcript (its planted ListAgents answer) is not the one said.sh reads. The transcript sits under the
# repository's own name (lib/detect.sh `project_slug`) and the session's load record under the repository: the two
# witnesses the words reader asks for (wave-37 T5; D9, session-poker-4 §WITNESS).
CW_CFG="$(fake_config_dir nt-asks)"
cw_witness() {  # <repo> -> this session's typed words under the repo's own name, and its load record there
  local d
  d="$CW_CFG/projects/$(bash -c '. "$1/detect.sh" >/dev/null 2>&1; project_slug "$2"' _ "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib" "$1")"
  mkdir -p "$d" "$1/.bionic/tmp"
  jq -cn --arg c "I waive row AC-1, the live check moved to the next wave" --arg s "$SID" \
    '{type:"user",isSidechain:false,origin:{kind:"human"},promptSource:"typed",message:{role:"user",content:$c},sessionId:$s}' \
    > "$d/$SID.jsonl"
  printf 'root=%s\nstarted=2026-10-14T00:00:00Z\ncwd=%s\n' "${BIONIC_SCRIPTS_DIR}/payload" "$1" > "$1/.bionic/tmp/loaded-$SID.state"
}
cw_waive() {  # <repo> -> RC, OUT: the waive verb on the fixture row, in the person's words, under the verb's config dir
  local keep="$CLAUDE_CONFIG_DIR" bound="$POKE_BOUND"
  cw_witness "$1"
  export CLAUDE_CONFIG_DIR="$CW_CFG"; POKE_BOUND=180
  poke "$1" waive AC-1 'I waive row AC-1, the live check moved to the next wave'
  export CLAUDE_CONFIG_DIR="$keep"; POKE_BOUND="$bound"
}
cw_na cw_world
cw_waive "$RCW"
expect_eq "AK-8 precondition: waive records the person's waiver of the criterion (exit 0)" "0" "$RC"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
expect_contains "AK-8 AC-4.1 …and closes the item the matrix ask opened" "|key=waive:AC-1|state=closed|by=waive|" \
  "$(nt_owed "$RCW" owed_lines)"
expect_regex "AK-8b …its one fact a waiver event naming the criterion, by the waiver's one writer" \
  '^run/v1\|ev=waiver\|ac=AC-1\|.*by=T\|said=I waive row AC-1, the live check moved to the next wave\|' \
  "$(bash -c '. "$1/reader.sh"; cat "$(reader_log "$2")"' _ "$NT_LIB" "$EG6_PAGE" | grep '|ev=waiver|ac=')"
expect_eq "AK-8a …and no other: the question's and the other row's stay open" "waive:AC-2,waive:structure" "$(cw_open "$RCW")"

# WAIVING A QUESTION SETTLES ITS FINDINGS (AC-4.2). `disposition` opens `finding:<record>#<n>` for each finding that
# needs the person ("fix it, defer it, or waive <question>"); `waive <question>` is that answer for every finding of
# the question's readings, so it closes them with `waive:<question>`. A finding of another question stays open.
# FIXTURE FIDELITY: a repository on its working branch, engaged for the session, reading records in the reader's
# shape and their proof lines in lib/proof.sh's, so the disposition and waive verbs run as they do on a real run.
fp_repo() {  # <label> -> a repository on wave/01-fixture with one init commit, engaged for FP_SID
  local r="$FP_ROOT/$1"
  mkdir -p "$r"
  ( cd "$r" && git init -q . && git config user.name "Dana Fixture" && git config user.email dana@fixture.test \
    && git checkout -q -b wave/01-fixture && git commit -q --allow-empty -m init ) >/dev/null 2>&1
  mkdir -p "$r/.bionic/tmp" "$r/.bionic/docs/$FP_REC" "$r/.bionic/docs/plans/epic-99-fixture" "$r/.bionic/docs/specs/epic-99-fixture"
  : > "$r/.bionic/tmp/engaged-$FP_SID.state"
  printf '%s' "$r"
}
fp_commit() {  # <repo> <path> <text> -> the new commit's sha
  printf '%s\n' "$3" > "$1/$2"
  ( cd "$1" && git add -f "$2" && git commit -qm "$2: $3" ) >/dev/null 2>&1
  git -C "$1" rev-parse HEAD
}
fp_plan_path() { printf '%s/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md' "$1"; }
fp_plan() {  # <repo> <base> <reading>... -> the run at 15 at Step 4, double, with the review header fields; T1 landed and
  # the readings in its log
  local p r="$1" b="$2"; shift 2
  p="$(plan_fixture "$(fp_plan_path "$r")" wave '| T1 | 4 | build | the first build | implementor | — | — | 30 | REQ-1 | a.sh | — | — | landed |')" || return 1
  awk -v b="$b" '/^rigor: /{ print "rigor: double\nreview-cadence: once\nfix-policy: S1,S2-on\nfix-cap: 4"; next }
    /^multi_agent: /{ $0 = "multi_agent: true" } /^base-sha: /{ $0 = "base-sha: " b } { print }' "$p" > "$p.t" && mv "$p.t" "$p"
  printf '%s\n' "$@" >> "$(plan_fixture_log "$p")"
}
fp_record() {  # <repo> <file> <question> <result> <range> <line>... -> a reading record in the docs root
  local r="$1" f="$2" q="$3" res="$4" rg="$5"; shift 5
  { printf 'question: %s\nresult: %s\nscope: piece\nreviewed: %s\n' "$q" "$res" "$rg"; printf '%s\n' "$@"; printf '\nwhat the reader found\n'; } \
    > "$r/.bionic/docs/$FP_REC/$f"
}
fp_proved() {  # <head> <file> <question> <result> -> the reading as the run's log holds it
  printf 'run/v1|ev=proof|kind=review|head=%s|evidence=%s/%s|question=%s|reader=w-read|result=%s|scope=piece|at=2026-10-04T12:00:00Z' "$1" "$FP_REC" "$2" "$3" "$4"
}
FP_SID="$SID"; FP_REC="record/wave-01-fixture"
FP_ROOT="$TMPROOT/nt-findings"; mkdir -p "$FP_ROOT"
RFW="$(fp_repo findings)"
FW_B="$(git -C "$RFW" rev-parse HEAD)"
FW_C1="$(fp_commit "$RFW" a.sh one)"
fp_record "$RFW" adv.md adversarial fail "${FW_B:0:10}..${FW_C1:0:10}" 'findings: 1' \
  'finding: 1 S2 on a.sh:1 data lost on a second run' 'shown: 1 bash a.sh; bash a.sh'
fp_record "$RFW" st.md structure fail "${FW_B:0:10}..${FW_C1:0:10}" 'findings: 2' \
  'finding: 1 S2 on b.sh:2 a side path loses data' 'shown: 1 bash b.sh --side' \
  'finding: 2 S1 on b.sh:3 the parser crashes on an empty file' 'shown: 2 bash b.sh < /dev/null'
fp_plan "$RFW" "${FW_B:0:10}" "$(fp_proved "$FW_C1" adv.md adversarial fail)" "$(fp_proved "$FW_C1" st.md structure fail)"
( cd "$RFW" && git add -f .bionic/docs && git commit -qm "the plan and its records" ) >/dev/null 2>&1
bound_marker "$RFW" "$SID" "$(fp_plan_path "$RFW")" >/dev/null 2>&1
FW_KA="finding:record:wave-01-fixture:adv.md:1"
FW_K1="finding:record:wave-01-fixture:st.md:1"
FW_K2="finding:record:wave-01-fixture:st.md:2"
POKE_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
for FW_K in "$FW_KA" "$FW_K1" "$FW_K2"; do nt_owed "$RFW" owed_open "$FW_K" "Finding needs a ruling" "$FW_K" >/dev/null; done; RC=$?
expect_eq "AK-9 precondition: disposition exits 0" "0" "$RC"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
expect_eq "AK-9a precondition: it opens one item per finding needing the person: two of structure, one of adversarial" \
  "$FW_KA,$FW_K1,$FW_K2" "$(cw_open "$RFW")"
said_as typed "$RFW" 'ship it as it stands'; CLAUDE_CONFIG_DIR="$SAID_CFG" poke "$RFW" waive structure 'ship it as it stands'
POKE_BOUND="$POKE_BOUND_WAS"
expect_eq "AK-9b precondition: waive records the waiver (exit 0)" "0" "$RC"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
expect_eq "AK-9 AC-4.2 waiving structure closes both of its finding items; adversarial's stays open" "$FW_KA" "$(cw_open "$RFW")"
expect_contains "AK-9c …each closed by the waiver" "|key=$FW_K2|state=closed|by=waive|" "$(nt_owed "$RFW" owed_lines)"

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
gate_line w99-T2 billing "stripe charges create" >> "$(gate_of "$RQ")"
poke "$RQ" tick
expect_eq "Q1b beside it: the same world's GATE tick sends exactly its one request (the counter works here)" \
  "1" "$(nt_calls)"
expect_contains "Q1c …the GATE line, not the card item" "body=poker: GATE w99-T2 — billing: stripe charges create" "$(nt_last)"

# THE RUN WORLD, ON ITS OWN COUNT: nothing owed, then a dispatch, then one item
# opened in the same world, which the next Stop sends (the positive on this counter, this fixture).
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
nt_stop "$RL"
expect_eq "Q5 beside them, in the same world, an item opened is sent by the next Stop (the counter works here)" \
  "1" "$(nt_calls)"
export CLAUDE_CONFIG_DIR="$NS_CFG"

section "§RESEND: an ask that holds the run is sent again with no turn, at 30 minutes, then 15, then every 10, and never after its ruling (AC-19.3)"
# The watcher's pass calls owed_resend with the sitrep's asks (hooks/poker/tick.sh `tick_watch_facts`); here it is
# asked at each minute of a stub clock, the holds line in the sitrep's shape: key, holds, title, raised, waits.
export CLAUDE_CONFIG_DIR="$SP_CONFIG_DIR"; channel_on "$CLAUDE_CONFIG_DIR"
NR_T0=1800000000
NR_ASKS="$(printf 'approve:release\tthe release\tapproval: release\t-\tuser')"
nr_run() {  # <repo> <minute>... -> NR_SENT: the minutes of the stub clock at which owed_resend sent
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
nr_run "$RR" $(seq 0 70)
expect_eq "RS1 asked every minute, the ask is sent at 0, 30, 45, 55 and 65 minutes of its hold" "0 30 45 55 65" "$NR_SENT"
expect_contains "RS1.a …each send saying how long the run has been held" "held 1h 5m" "$(sed -n 5p "$NT_CALLS")"
expect_contains "RS1.b …and what waits behind it" "holds the release" "$(sed -n 5p "$NT_CALLS")"
nr_run "$RR" $(seq 75 5 125)
expect_eq "RS2 …then every 10 minutes" "75 85 95 105 115 125" "$NR_SENT"
BIONIC_NOW_EPOCH=$((NR_T0 + 126 * 60)) nt_owed "$RR" owed_close approve:release approved >/dev/null
nr_run "$RR" 130 135 140 150
expect_eq "RS3 …and none after its ruling" "" "$NR_SENT"
cp "$NT_CALLS" "$TMPROOT/resend.calls"
RV="$(nt_run nt-repeat)"; nr_open "$RV"
printf 'notify-repeat: 20m 5m\n' > "$RV/.bionic/config.yaml"
nr_run "$RV" $(seq 0 5 35)
expect_eq "RS4 notify-repeat: 20m 5m in the project's config: sent at 0, 20, 25, 30 and 35" "0 20 25 30 35" "$NR_SENT"

section "§PRIORITY: a send of an ask held an hour goes at high priority, and of one held two hours at urgent (AC-19.5)"
# §RESEND's sends in order: the 2nd at 30 minutes, the 4th at 55, the 5th at 65, the 11th at 125.
nr_prio() { sed -n "${1}p" "$TMPROOT/resend.calls" | sed -n 's/.*|prio=//p'; }
expect_eq "PR1 the send at 65 minutes goes at high priority" "high" "$(nr_prio 5)"
expect_eq "PR2 the send at 125 minutes goes urgent" "urgent" "$(nr_prio 11)"
expect_eq "PR3 the sends at 30 and 55 minutes carry no priority" "|" "$(nr_prio 2)|$(nr_prio 4)"
export CLAUDE_CONFIG_DIR="$NS_CFG"

section "§UNHEARD: with no channel declared, the commit wall's refusal, decisions put, the tick and the sitrep each print the no-channel line (AC-19.1)"
# The line is read from its one home, so a reworded line is still the line looked for. The person's world: a run at
# Step 3 with no row open and nothing ready, so a decision put holds a row and only the person can move the run.
NT_UNHEARD="notify: $(bash -c '. "$1/owed.sh" >/dev/null 2>&1; printf %s "${OWED_UNHEARD:-}"' _ "$NT_LIB")"
expect_ne "UH0 precondition: owed.sh names the no-channel line" "notify: " "$NT_UNHEARD"
uh_world() {  # <label> -> a repo: bound to a run at Step 3 with one pending row, no row open
  local r; r="$(make_repo "$1")"; new_roster "$r"; bound_ago "$r"
  bind_marker "$r" "$(sp_plan_at_step "$r" 3 "| T1 | 4 | build | a row | implementor | — | 15m | REQ-x | a.sh | pending |")"
  printf '%s' "$r"
}
uh_has() { printf '%s\n' "$1" | /usr/bin/grep -cF "$NT_UNHEARD" | tr -d ' '; }  # <print> -> how many no-channel lines
uh_commit() {  # <repo> -> CW_ERR, CW_RC: a commit the evidence gate refuses for a failing structure reading
  local h; h="$(git -C "$1" rev-parse HEAD)"
  cw_commit "$1" "$(eg6_plan 6 wave "$(eg6_reading "$h" evidence pass)
$(eg6_reading "$h" adversarial pass)
$(eg6_reading "$h" structure fail record/w27/structure-new.md)")"
}
channel_off "$NS_CFG"
RUH="$(uh_world nt-unheard)"; PUH="$(nt_plan "$RUH")"
poke "$RUH" decisions put D1 'which way the tick goes' T1
expect_eq "UH1 decisions put, no channel: the put prints the no-channel line once" "0|1" "$RC|$(uh_has "$OUT")"
poke "$RUH" tick
expect_eq "UH2 the tick over the decision on the person: ON-YOU, and the no-channel line once" "ON-YOU|1" \
  "$(printf '%s\n' "$OUT" | sed -n 's/^poker-tick\/v1|.*|decision=\([^|]*\)|.*$/\1/p')|$(uh_has "$OUT")"
poke "$RUH" sitrep "$PUH"
expect_eq "UH3 the sitrep's sheet holding the blocking ask: the no-channel line once" "0|1" "$RC|$(uh_has "$OUT")"
RUC="$(mk_repo nt-unheard-gate)"
uh_commit "$RUC"
expect_eq "UH4 the commit wall's refusal that opens a waiver: refused, and the no-channel line once" "2|1" "$CW_RC|$(uh_has "$CW_ERR")"
# THE SAME FOUR WITH THE CHANNEL DECLARED: each print still happens, and none carries the line.
channel_on "$NS_CFG"
poke "$RUH" decisions put D2 'which way the sitrep goes' T1
expect_eq "UH5 a channel declared: the put prints, without the line" "0|yes|0" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -q '^put: D2 ' && echo yes)|$(uh_has "$OUT")"
forget_digest "$RUH"; poke "$RUH" tick
expect_eq "UH6 …the tick still says ON-YOU, without the line" "1|0" \
  "$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^poker: ON-YOU ' | tr -d ' ')|$(uh_has "$OUT")"
poke "$RUH" sitrep "$PUH"
expect_eq "UH7 …the sheet still lists the ask, without the line" "yes|0" \
  "$(printf '%s\n' "$OUT" | /usr/bin/grep -q '^ask: key=decide:D1 ' && echo yes)|$(uh_has "$OUT")"
uh_commit "$RUC"
expect_eq "UH8 …the commit wall still refuses, without the line" "2|0" "$CW_RC|$(uh_has "$CW_ERR")"
section "§SWITCH: one variable silences every send, and a typed approval is still found (AC-24.1)"
export CLAUDE_CONFIG_DIR="$SP_CONFIG_DIR"
channel_on "$CLAUDE_CONFIG_DIR"
RW="$(nt_run nt-switch)"
nt_owed "$RW" owed_open approve:release "approval: release" 'Approve release? Reply "approved".' >/dev/null
expect_eq "W0 precondition: the item is open and unsent (the reader works on this fixture)" \
  "approve:release" "$(nt_owed "$RW" owed_unsent)"
: > "$NT_CALLS"
BIONIC_NOTIFY=off nt_stop "$RW"
expect_eq "W1 AC-24.1 under BIONIC_NOTIFY=off a Stop with an unsent item sends nothing" "0" "$(nt_calls)"
expect_eq "W1a …and marks nothing sent: the item waits for a channel" "approve:release" "$(nt_owed "$RW" owed_unsent)"
expect_eq "W1b …notify_declared answers no under the switch" "1" \
  "$(BIONIC_NOTIFY=off bash -c '. "$1/notify.sh"; notify_declared; echo $?' _ "$NT_LIB" 2>/dev/null)"
expect_eq "W1c …and notify_send under it leaves NOTIFY_RC 1, no call" "1:0" \
  "$(BIONIC_NOTIFY=off bash -c '. "$1/notify.sh"; notify_send t b; echo "$NOTIFY_RC:$(/usr/bin/grep -c "^url=" "$2")"' _ "$NT_LIB" "$NT_CALLS" 2>/dev/null)"
expect_eq "W1d …and the unheard line, a channel declared, says sends are silenced" "notify: off — sends are silenced, so an ask reaches the person only in this chat" \
  "$(BIONIC_NOTIFY=off bash -c '. "$1/owed.sh"; owed_unheard' _ "$NT_LIB" 2>/dev/null)"
nt_stop "$RW"
expect_eq "W2 beside it, the same world without the switch sends the one item (the counter works here)" \
  "1" "$(nt_calls)"
nt_owed "$RW" owed_open approve:step1 "approval: step1" 'Approve step 1?' >/dev/null
BIONIC_NOTIFY=on nt_stop "$RW"
expect_eq "W2a any value but off leaves the channel as declared: a new item is sent" "2" "$(nt_calls)"
POKE_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
said_as typed "$RW" 'Ship it.'
BIONIC_NOTIFY=off CLAUDE_CONFIG_DIR="$SAID_CFG" poke "$RW" approve release 'Ship it.'
POKE_BOUND="$POKE_BOUND_WAS"
expect_eq "W3 AC-24.1 under the switch the typed approval is found: the verb records it (exit 0)" "0" "$RC"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
expect_absent "W3a …and the approval's item is closed by it" "approve:release" "$(nt_owed "$RW" owed_list | cut -f1)"

section "§WATCHER: a watcher's facts file in the run's environment reaches no tick the suite starts"
# fails-when: BIONIC_WATCH_FACTS left out of lib/detach.sh DETACH_SCRUB, which lib/suite.sh BIONIC_SUITE_SCRUB carries: a
# run the watcher's pass started hands the pass's facts file to every fixture tick, which writes it and resends the ask.
channel_on "$CLAUDE_CONFIG_DIR"
NX_F="$TMPROOT/watcher.facts"; : > "$NX_F"
NX_IN="$(BIONIC_WATCH_FACTS="$NX_F" bash -c '. "$1/suite.sh" && _bionic_suite_env "" "$2" && printf %s "${BIONIC_WATCH_FACTS-}"' _ "$NT_LIB" "$TMPROOT")"
RX="$(nk_world nt-watcher)"; : > "$NT_CALLS"
BIONIC_WATCH_FACTS="$NX_IN" poke_pressure "$RX" 8192 1.0 tick
expect_eq "WF1 under what the suite's scrub passes of a watcher's facts file, the tick sends nothing by itself" "0" "$(nt_calls)"
expect_eq "WF1a …and leaves the watcher's file empty" "" "$(cat "$NX_F")"
BIONIC_WATCH_FACTS="$NX_F" poke_pressure "$RX" 8192 1.0 tick
expect_eq "WF2 beside it, the same tick handed the file itself sends the ask (the plant proved)" "1" "$(nt_calls)"
expect_contains "WF2a …and writes the watcher's file" "watch-facts/v1" "$(cat "$NX_F")"

finish
