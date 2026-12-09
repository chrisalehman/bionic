#!/bin/bash
# tests/live-agents.test.sh — payload/scripts/lib/agents.sh: the live-agent set reader
# One owner per liveness truth: which agents the harness said were alive, and whether that answer is still this turn's.
# dispatch-preflight's budget count, stop-guard, stop-check, standdown and the Patrol tick all call it.
#   live_agents <transcript.jsonl>
#       stdout  one `name|type|status` line per teammate of the NEWEST recorded answer (none when it has no Teammates block)
#       exit 0  FRESH — the answer's entry postdates the last user-prompt entry
#       exit 3  STALE — an answer exists but predates the last user prompt
#       exit 4  NONE  — no usable ListAgents answer in the file
#       stderr  exactly one line: `live-agents: <fresh|stale|none> age=<seconds|none>`
#   live_agents_status <transcript.jsonl> <name>   its contract is §P's header.
# An answer is located by joining a `tool_result`'s `tool_use_id` to the assistant `tool_use` named `ListAgents`, never by
# content, so a tool that echoes "Teammates (N):" cannot masquerade as the harness (§J). A body with none of the three
# section markers is NONE, never "all gone": a reader returning zero teammates from a body it did not understand would
# tell the dispatch wall the roster is clear; a recognisable answer that lists no teammates is FRESH with zero lines (§D).
# The answer bodies are REAL, captured verbatim from a session transcript and inlined, since `.bionic/` is gitignored and
# a suite reading it would fail in a fresh clone; the surrounding entries are composed from the real entry shapes.
# Every transcript is built under a mktemp sandbox; `BIONIC_NOW_EPOCH` pins "now".
# Usage: bash tests/live-agents.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
LIB="$REPO_ROOT/payload/scripts/lib/agents.sh"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/live-agents-test.XXXXXX")" && pwd -P)"
cleanup() { rm -rf "$SANDBOX"; }
trap cleanup EXIT

PEERS='Peer sessions (15):
  Measure 8 epic 20 w2 [345484]  ·  Remote Control  ·  offline
  Canonical-sdlc skill invocation [ac9e21]  ·  Remote Control  ·  offline
  Canonical-sdlc skill invocation [8c374a]  ·  Remote Control  ·  offline
  mac-mini-local-golden-honey [24fd6f]  ·  Remote Control  ·  offline
  mac-mini-local-cached-castle [0af035]  ·  Remote Control  ·  offline
  mac-mini-local-synchronous-snail [cfbb0d]  ·  Remote Control  ·  offline
  mac-mini-local-humble-elephant [4c7c86]  ·  Remote Control  ·  offline
  mac-mini-local-declarative-wind [fae635]  ·  Remote Control  ·  offline
  mac-mini-local-playful-nest [6f58d1]  ·  Remote Control  ·  offline
  mac-mini-local-golden-crab [03c842]  ·  Remote Control  ·  offline
  Epic 17 wave 3 command surface implementation [90bc8a]  ·  Remote Control  ·  offline
  Clarify blocking status [7f6b8a]  ·  Remote Control  ·  offline
  macbookair-localdomain-playful-hartmanis [30d4c0]  ·  Remote Control  ·  offline
  Reframe decision at higher conceptual level [9ccc08]  ·  Remote Control  ·  offline
  Review elephant SVG shape variants and motif coverage [c6289b]  ·  Remote Control  ·  offline'

SELFLINE='This session is bionic-02 [fc3e2d] — the name other sessions use to message it (it is not listed below; a message to it would be a message to yourself).'

BODY_RUNNING="$SELFLINE

Teammates (1):
  research-code-map [8895ce]  ·  bionic:researcher  ·  running  ·  started 7m ago

$PEERS"

BODY_NOTEAMMATES="$SELFLINE

$PEERS"

BODY_TWO="$SELFLINE

Teammates (2):
  research-code-map [8895ce]  ·  bionic:researcher  ·  running  ·  started 7m ago
  s1-run-library [4b21aa]  ·  bionic:senior-implementor  ·  running  ·  started 2m ago

$PEERS"

BODY_DUP="$SELFLINE

Teammates (2):
  research-code-map [8895ce]  ·  bionic:researcher  ·  running  ·  started 7m ago
  research-code-map [77c310]  ·  bionic:researcher  ·  running  ·  started 1m ago

$PEERS"

json_str() { printf '%s' "$1" | jq -Rs .; }

entry_tool_use() {
  printf '{"type":"assistant","timestamp":"%s","message":{"role":"assistant","content":[{"type":"tool_use","id":"%s","name":"%s","input":{}}]}}\n' \
    "$1" "$3" "$2"
}

entry_tool_result() {
  printf '{"type":"user","timestamp":"%s","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"%s","content":%s}]}}\n' \
    "$1" "$2" "$(json_str "$3")"
}

entry_tool_result_array() {
  printf '{"type":"user","timestamp":"%s","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"%s","content":[{"type":"text","text":%s}]}]}}\n' \
    "$1" "$2" "$(json_str "$3")"
}

entry_prompt() {
  printf '{"type":"user","timestamp":"%s","message":{"role":"user","content":%s}}\n' \
    "$1" "$(json_str "$2")"
}

entry_text() {
  printf '{"type":"assistant","timestamp":"%s","message":{"role":"assistant","content":[{"type":"text","text":%s}]}}\n' \
    "$1" "$(json_str "$2")"
}

call_live_agents() {
  OUT="$(bash -c 'set -u; . "$1"; live_agents "$2"' _ "$LIB" "$1" 2>"$SANDBOX/.err")"
  ST=$?
  ERR="$(cat "$SANDBOX/.err" 2>/dev/null)"
}

call_name_rc() {
  bash -c 'set -u; . "$1"; live_agents_status "$2" "$3"' _ "$LIB" "$1" "$2" >/dev/null 2>"$SANDBOX/.herr"
  HST=$?
  HERR="$(cat "$SANDBOX/.herr" 2>/dev/null)"
}

export BIONIC_NOW_EPOCH=1788570000

section "§B — (a) prompt then a fresh answer: FRESH, one teammate line"
T_FRESH="$SANDBOX/fresh.jsonl"
{
  entry_prompt        "2026-09-05T00:50:00.000Z" "dispatch the code-map researcher"
  entry_text          "2026-09-05T00:52:20.000Z" "Checking the roster."
  entry_tool_use      "2026-09-05T00:52:22.000Z" "ListAgents" "toolu_01E6AEt34433u6NazVYnRk32"
  entry_tool_result   "2026-09-05T00:52:23.349Z" "toolu_01E6AEt34433u6NazVYnRk32" "$BODY_RUNNING"
} > "$T_FRESH"

call_live_agents "$T_FRESH"
expect_eq "fresh answer -> exit 0" 0 "$ST"
expect_eq "fresh answer -> the running researcher, name|type|status" \
  "research-code-map|bionic:researcher|running" "$OUT"
expect_eq "fresh answer -> stderr names the state and the age" \
  "live-agents: fresh age=457" "$ERR"

expect_eq "fresh answer -> peer sessions are not teammates (exactly one line)" \
  1 "$(printf '%s\n' "$OUT" | grep -c .)"

T_ARR="$SANDBOX/fresh-array.jsonl"
{
  entry_prompt            "2026-09-05T00:50:00.000Z" "dispatch the code-map researcher"
  entry_tool_use          "2026-09-05T00:52:22.000Z" "ListAgents" "toolu_arrayshape0000000001"
  entry_tool_result_array "2026-09-05T00:52:23.349Z" "toolu_arrayshape0000000001" "$BODY_RUNNING"
} > "$T_ARR"
call_live_agents "$T_ARR"
expect_eq "array-shaped tool_result content -> exit 0" 0 "$ST"
expect_eq "array-shaped tool_result content -> same one line" \
  "research-code-map|bionic:researcher|running" "$OUT"

T_TWO="$SANDBOX/two.jsonl"
{
  entry_prompt      "2026-09-05T00:50:00.000Z" "who is running"
  entry_tool_use    "2026-09-05T00:52:22.000Z" "ListAgents" "toolu_twoteammates00000001"
  entry_tool_result "2026-09-05T00:52:23.349Z" "toolu_twoteammates00000001" "$BODY_TWO"
} > "$T_TWO"
call_live_agents "$T_TWO"
expect_eq "two teammates -> exit 0" 0 "$ST"
expect_eq "two teammates -> both lines, in answer order" \
  "$(printf 'research-code-map|bionic:researcher|running\ns1-run-library|bionic:senior-implementor|running')" "$OUT"

section "§C — (b) a prompt after the answer makes it STALE"
T_STALE="$SANDBOX/stale.jsonl"
{
  entry_prompt      "2026-09-05T00:50:00.000Z" "dispatch the code-map researcher"
  entry_tool_use    "2026-09-05T00:52:22.000Z" "ListAgents" "toolu_01E6AEt34433u6NazVYnRk32"
  entry_tool_result "2026-09-05T00:52:23.349Z" "toolu_01E6AEt34433u6NazVYnRk32" "$BODY_RUNNING"
  entry_prompt      "2026-09-05T00:58:00.000Z" "now stop it"
} > "$T_STALE"

call_live_agents "$T_STALE"
expect_eq "answer predating the last prompt -> exit 3 (STALE)" 3 "$ST"
expect_eq "STALE -> stderr names the state and the answer's age" \
  "live-agents: stale age=457" "$ERR"
expect_eq "STALE is not reported as a fresh empty set" 3 "$ST"
expect_eq "STALE still prints the newest answer's teammates" \
  "research-code-map|bionic:researcher|running" "$OUT"

section "§D — (d) a real answer with no Teammates block: FRESH, zero lines"
T_EMPTY="$SANDBOX/empty.jsonl"
{
  entry_prompt      "2026-09-05T00:20:00.000Z" "anything running?"
  entry_tool_use    "2026-09-05T00:38:56.000Z" "ListAgents" "toolu_01P5RJ8N617Tw45VVRaUfyrh"
  entry_tool_result "2026-09-05T00:38:57.460Z" "toolu_01P5RJ8N617Tw45VVRaUfyrh" "$BODY_NOTEAMMATES"
} > "$T_EMPTY"

call_live_agents "$T_EMPTY"
expect_eq "answer with no Teammates block -> exit 0 (FRESH, empty is a real answer)" 0 "$ST"
expect_empty "answer with no Teammates block -> zero lines" "$OUT"
expect_eq "empty answer -> stderr still fresh, with its age" \
  "live-agents: fresh age=1263" "$ERR"

section "§E — (c) no ListAgents answer at all: NONE"
T_NONE="$SANDBOX/none.jsonl"
{
  entry_prompt      "2026-09-05T00:50:00.000Z" "get on with it"
  entry_text        "2026-09-05T00:51:00.000Z" "Working."
  entry_tool_use    "2026-09-05T00:51:10.000Z" "Bash" "toolu_bashonly000000000001"
  entry_tool_result "2026-09-05T00:51:11.000Z" "toolu_bashonly000000000001" "total 0"
} > "$T_NONE"

call_live_agents "$T_NONE"
expect_eq "no ListAgents answer -> exit 4 (NONE)" 4 "$ST"
expect_empty "NONE -> no stdout" "$OUT"
expect_eq "NONE -> stderr says none with no age" "live-agents: none age=none" "$ERR"

call_live_agents "$SANDBOX/does-not-exist.jsonl"
expect_eq "missing transcript -> exit 4 (NONE)" 4 "$ST"
expect_eq "missing transcript -> stderr says none" "live-agents: none age=none" "$ERR"

: > "$SANDBOX/blank.jsonl"
call_live_agents "$SANDBOX/blank.jsonl"
expect_eq "empty transcript -> exit 4 (NONE)" 4 "$ST"

section "§H — freshness is measured against the LAST user prompt"
T_INTER="$SANDBOX/interleaved.jsonl"
{
  entry_prompt      "2026-09-05T00:40:00.000Z" "first turn"
  entry_tool_use    "2026-09-05T00:38:56.000Z" "ListAgents" "toolu_01P5RJ8N617Tw45VVRaUfyrh"
  entry_tool_result "2026-09-05T00:41:00.000Z" "toolu_01P5RJ8N617Tw45VVRaUfyrh" "$BODY_NOTEAMMATES"
  entry_prompt      "2026-09-05T00:50:00.000Z" "second turn"
  entry_tool_use    "2026-09-05T00:52:22.000Z" "ListAgents" "toolu_01E6AEt34433u6NazVYnRk32"
  entry_tool_result "2026-09-05T00:52:23.349Z" "toolu_01E6AEt34433u6NazVYnRk32" "$BODY_RUNNING"
} > "$T_INTER"
call_live_agents "$T_INTER"
expect_eq "an answer after the last of two prompts -> exit 0" 0 "$ST"
expect_eq "…and it is the second answer's set" \
  "research-code-map|bionic:researcher|running" "$OUT"

cp "$T_INTER" "$SANDBOX/interleaved-stale.jsonl"
entry_prompt "2026-09-05T00:55:00.000Z" "third turn" >> "$SANDBOX/interleaved-stale.jsonl"
call_live_agents "$SANDBOX/interleaved-stale.jsonl"
expect_eq "…one more prompt appended -> exit 3 (STALE)" 3 "$ST"

call_live_agents "$T_FRESH"
expect_eq "a tool_result entry is not counted as a user prompt" 0 "$ST"

section "§J — the answer is located by the tool_use_id join, never by body text"
T_FORGE="$SANDBOX/forged.jsonl"
{
  entry_prompt      "2026-09-05T00:50:00.000Z" "cat the fixture"
  entry_tool_use    "2026-09-05T00:52:22.000Z" "Bash" "toolu_forgedbybash00000001"
  entry_tool_result "2026-09-05T00:52:23.349Z" "toolu_forgedbybash00000001" "$BODY_RUNNING"
} > "$T_FORGE"
call_live_agents "$T_FORGE"
expect_eq "a Bash result echoing a real answer body -> exit 4 (NONE), not adopted" 4 "$ST"
expect_empty "…and it contributes no teammates" "$OUT"

T_FORGE_OK="$SANDBOX/forged-control.jsonl"
{
  entry_prompt      "2026-09-05T00:50:00.000Z" "cat the fixture"
  entry_tool_use    "2026-09-05T00:52:22.000Z" "ListAgents" "toolu_forgedbybash00000001"
  entry_tool_result "2026-09-05T00:52:23.349Z" "toolu_forgedbybash00000001" "$BODY_RUNNING"
} > "$T_FORGE_OK"
call_live_agents "$T_FORGE_OK"
expect_eq "…the identical file with name=ListAgents -> exit 0" 0 "$ST"
expect_eq "…and the teammate is read" "research-code-map|bionic:researcher|running" "$OUT"

T_ORPHAN="$SANDBOX/orphan.jsonl"
{
  entry_prompt   "2026-09-05T00:50:00.000Z" "who is running"
  entry_tool_use "2026-09-05T00:52:22.000Z" "ListAgents" "toolu_orphancall0000000001"
} > "$T_ORPHAN"
call_live_agents "$T_ORPHAN"
expect_eq "a ListAgents call with no recorded result -> exit 4 (NONE)" 4 "$ST"

section "§K — malformed lines do not stop the reader"
T_DIRTY="$SANDBOX/dirty.jsonl"
{
  printf '{"type":"summary","leafUuid":"aaaa","summary":"earlier work"}\n'
  entry_prompt      "2026-09-05T00:50:00.000Z" "who is running"
  printf 'not json at all\n'
  printf '\n'
  entry_tool_use    "2026-09-05T00:52:22.000Z" "ListAgents" "toolu_01E6AEt34433u6NazVYnRk32"
  entry_tool_result "2026-09-05T00:52:23.349Z" "toolu_01E6AEt34433u6NazVYnRk32" "$BODY_RUNNING"
  printf '{"type":"assistant","timestamp":"2026-09-05T00:5\n'
} > "$T_DIRTY"
call_live_agents "$T_DIRTY"
expect_eq "malformed and untimestamped lines -> the answer is still read, exit 0" 0 "$ST"
expect_eq "…and it is the real teammate line" \
  "research-code-map|bionic:researcher|running" "$OUT"

section "§L — (e) a name's exit: 0 once, 1 absent, 2 twice, 3/4 propagate"
T_GARBAGE="$SANDBOX/garbage.jsonl"
{
  entry_prompt      "2026-09-05T00:50:00.000Z" "who is running"
  entry_tool_use    "2026-09-05T00:52:22.000Z" "ListAgents" "toolu_garbagebody0000000001"
  entry_tool_result "2026-09-05T00:52:23.349Z" "toolu_garbagebody0000000001" \
    "Error: the agent service is unavailable (503). Try again."
} > "$T_GARBAGE"

T_NEWEST="$SANDBOX/newest.jsonl"
{
  entry_prompt      "2026-09-05T00:45:00.000Z" "dispatch, then check twice"
  entry_tool_use    "2026-09-05T00:52:22.000Z" "ListAgents" "toolu_01E6AEt34433u6NazVYnRk32"
  entry_tool_result "2026-09-05T00:52:23.349Z" "toolu_01E6AEt34433u6NazVYnRk32" "$BODY_RUNNING"
  entry_tool_use    "2026-09-05T00:58:56.000Z" "ListAgents" "toolu_01P5RJ8N617Tw45VVRaUfyrh"
  entry_tool_result "2026-09-05T00:58:57.460Z" "toolu_01P5RJ8N617Tw45VVRaUfyrh" "$BODY_NOTEAMMATES"
} > "$T_NEWEST"

call_name_rc "$T_FRESH" "research-code-map"
expect_eq "a name's exit: present exactly once -> exit 0" 0 "$HST"

call_name_rc "$T_FRESH" "s1-run-library"
expect_eq "a name's exit: absent from a fresh answer -> exit 1" 1 "$HST"

call_name_rc "$T_TWO" "s1"
expect_eq "a name's exit: a prefix of a live name is absent -> exit 1" 1 "$HST"
call_name_rc "$T_TWO" "s1-run-library"
expect_eq "…while the whole name is present -> exit 0" 0 "$HST"

call_name_rc "$T_FRESH" "Clarify blocking status"
expect_eq "a name's exit: a peer session is not a teammate -> exit 1" 1 "$HST"

T_DUP="$SANDBOX/dup.jsonl"
{
  entry_prompt      "2026-09-05T00:50:00.000Z" "who is running"
  entry_tool_use    "2026-09-05T00:52:22.000Z" "ListAgents" "toolu_dupnames00000000001"
  entry_tool_result "2026-09-05T00:52:23.349Z" "toolu_dupnames00000000001" "$BODY_DUP"
} > "$T_DUP"
call_name_rc "$T_DUP" "research-code-map"
expect_eq "a name's exit: the same name twice -> exit 2 (ambiguous)" 2 "$HST"
call_name_rc "$T_TWO" "research-code-map"
expect_eq "…while a singly-named agent in a two-teammate answer -> exit 0" 0 "$HST"

call_name_rc "$T_STALE" "research-code-map"
expect_eq "a name's exit: STALE propagates as exit 3" 3 "$HST"
expect_eq "…and the state line is the reader's own" "live-agents: stale age=457" "$HERR"

call_name_rc "$T_NONE" "research-code-map"
expect_eq "a name's exit: NONE propagates as exit 4" 4 "$HST"

call_name_rc "$T_GARBAGE" "research-code-map"
expect_eq "a name's exit: an unparseable answer propagates as exit 4, not 1" 4 "$HST"

call_name_rc "$T_NEWEST" "research-code-map"
expect_eq "a name's exit: present in the older answer only -> exit 1 (gone)" 1 "$HST"


section "§N — every path survives a caller running set -euo pipefail"
# A suite runs `set -uo pipefail` while a hook may run `set -euo pipefail`: under errexit a non-zero status from an inner
# pipeline would kill the caller instead of being returned. The reader is called bare (an `if` would suspend errexit
# for the whole call) and the status the caller's shell ends up with is asserted.
errexit_probe() {
  EERR="$(bash -c '
    set -euo pipefail
    . "$1"
    live_agents "$2" >/dev/null
  ' _ "$LIB" "$1" 2>&1 >/dev/null)"
  ERC=$?
}

errexit_probe "$T_FRESH"
expect_eq "set -e caller: FRESH returns 0" "0" "$ERC"
errexit_probe "$T_STALE"
expect_eq "set -e caller: STALE returns 3, it does not abort the caller" "3" "$ERC"
errexit_probe "$T_NONE"
expect_eq "set -e caller: NONE returns 4" "4" "$ERC"
errexit_probe "$T_GARBAGE"
expect_eq "set -e caller: an unparseable body returns 4, it does not abort the caller" "4" "$ERC"
expect_regex "set -e caller: …and the contract line was still written" \
  '^live-agents: none age=none$' "$EERR"
errexit_probe "$SANDBOX/does-not-exist.jsonl"
expect_eq "set -e caller: a missing transcript returns 4" "4" "$ERC"

has_errexit_probe() {
  bash -c '
    set -euo pipefail
    . "$1"
    live_agents_status "$2" "$3"
  ' _ "$LIB" "$1" "$2" >/dev/null 2>&1
  HERC=$?
}
has_errexit_probe "$T_FRESH" "research-code-map"
expect_eq "set -e caller: live_agents_status present -> 0" "0" "$HERC"
has_errexit_probe "$T_FRESH" "s1-run-library"
expect_eq "set -e caller: live_agents_status absent -> 1" "1" "$HERC"
has_errexit_probe "$T_DUP" "research-code-map"
expect_eq "set -e caller: live_agents_status ambiguous -> 2" "2" "$HERC"
has_errexit_probe "$T_STALE" "research-code-map"
expect_eq "set -e caller: live_agents_status STALE -> 3" "3" "$HERC"
has_errexit_probe "$T_GARBAGE" "research-code-map"
expect_eq "set -e caller: live_agents_status unparseable -> 4" "4" "$HERC"

section "§P — live_agents_status: the status of a name, and idle is not running"
# live_agents_status: the status of a name. The harness keeps listing a teammate that finished its turn and was never
# stopped, with status `idle`, so presence alone cannot say whether a row is a writer. The reader still emits every
# listed teammate with its parsed status (the stop guard needs the idle row); the budget asks the status question from
# the same single parse.
#   live_agents_status <transcript.jsonl> <name>
#       stdout  the status word of a name present EXACTLY ONCE (`running`, `idle`, …)
#       exit 0  FRESH and the name appears exactly once  (status on stdout)
#       exit 1  FRESH and the name is absent             (no stdout)
#       exit 2  FRESH and the name appears more than once (no stdout — unresolvable)
#       exit 3/4 propagated from live_agents unchanged   (no stdout)
# The three bodies are REAL, captured from a 26-result corpus of a session transcript, around one real stop:
# s6-stop-resolution running (02:52:27Z), idle (03:07:41Z), absent (03:09:13Z), the TaskStop at 03:07:46Z between the last two.

BODY_S6_RUNNING="$SELFLINE

Teammates (2):
  s6-stop-resolution [864238]  ·  bionic:senior-implementor  ·  running  ·  started 1h ago
  s5-dispatch-budget [d34f18]  ·  bionic:implementor  ·  running  ·  started 19m ago

$PEERS"

BODY_S6_IDLE="$SELFLINE

Teammates (2):
  s6-stop-resolution [864238]  ·  bionic:senior-implementor  ·  idle  ·  started 1h ago
  s5-dispatch-budget [d34f18]  ·  bionic:implementor  ·  running  ·  started 34m ago

$PEERS"

BODY_S6_GONE="$SELFLINE

Teammates (1):
  s5-dispatch-budget [d34f18]  ·  bionic:implementor  ·  idle  ·  started 36m ago

$PEERS"

call_live_agents_status() {
  SOUT="$(bash -c 'set -u; . "$1"; live_agents_status "$2" "$3"' _ "$LIB" "$1" "$2" 2>"$SANDBOX/.serr")"
  SST=$?
  SERR="$(cat "$SANDBOX/.serr" 2>/dev/null)"
}

DEFS_S="$(bash -c 'set -u; . "$1"; type -t live_agents_status' _ "$LIB" 2>/dev/null)"
expect_eq "defines live_agents_status as a function" "function" "$DEFS_S"

T_IDLE="$SANDBOX/idle-beside-running.jsonl"
{
  entry_prompt      "2026-09-05T03:07:30.000Z" "land S6"
  entry_tool_use    "2026-09-05T03:07:40.000Z" "ListAgents" "toolu_01Amv2QjVrsFDp5uVfKEowty"
  entry_tool_result "2026-09-05T03:07:41.801Z" "toolu_01Amv2QjVrsFDp5uVfKEowty" "$BODY_S6_IDLE"
} > "$T_IDLE"

# The reader is unchanged: it still emits the idle teammate with its status, which the stop guard resolves from.
call_live_agents "$T_IDLE"
expect_eq "the reader still emits BOTH teammates of the real idle answer" \
  "$(printf 's6-stop-resolution|bionic:senior-implementor|idle\ns5-dispatch-budget|bionic:implementor|running')" \
  "$OUT"
expect_eq "…FRESH" "0" "$ST"

call_live_agents_status "$T_IDLE" "s6-stop-resolution"
expect_eq "live_agents_status: the finished-and-unstopped teammate reads idle" "idle" "$SOUT"
expect_eq "…exit 0, it is present exactly once" "0" "$SST"

call_live_agents_status "$T_IDLE" "s5-dispatch-budget"
expect_eq "live_agents_status: its still-working sibling reads running" "running" "$SOUT"
expect_eq "…exit 0" "0" "$SST"


call_live_agents_status "$T_IDLE" "s1-run-library"
expect_eq "live_agents_status: an absent name is exit 1" "1" "$SST"
expect_empty "…and prints nothing" "$SOUT"

call_live_agents_status "$T_IDLE" ""
expect_eq "live_agents_status: an empty name is exit 1" "1" "$SST"

expect_regex "live_agents_status writes the one contract line and nothing else" \
  '^live-agents: fresh age=[0-9]+$' "$SERR"

call_live_agents_status "$T_DUP" "research-code-map"
expect_eq "live_agents_status: a name listed twice is exit 2, unresolvable" "2" "$SST"
expect_empty "…and prints no status, because there are two" "$SOUT"

call_live_agents_status "$T_STALE" "research-code-map"
expect_eq "live_agents_status: STALE propagates 3" "3" "$SST"
expect_empty "…printing no status" "$SOUT"

call_live_agents_status "$T_NONE" "research-code-map"
expect_eq "live_agents_status: NONE propagates 4" "4" "$SST"

call_live_agents_status "$T_GARBAGE" "research-code-map"
expect_eq "live_agents_status: an unparseable body propagates 4" "4" "$SST"

# A doctored parser that drops the status column takes the status reader with it.
DOCTORED_LIB="$SANDBOX/agents-nostatus.sh"
sed 's/print name "|" type "|" status/print name "|" type "|" "running"/' "$LIB" > "$DOCTORED_LIB"
expect_regex "the doctored copy differs from the library in exactly one line" \
  '^2$' "$(diff "$LIB" "$DOCTORED_LIB" | grep -c '^[<>]')"
DOCT_OUT="$(bash -c 'set -u; . "$1"; live_agents_status "$2" "$3"' _ "$DOCTORED_LIB" "$T_IDLE" "s6-stop-resolution" 2>/dev/null)"
expect_eq "a parser doctored to write 'running' into every row moves live_agents_status" \
  "running" "$DOCT_OUT"
call_live_agents_status "$T_IDLE" "s6-stop-resolution"
expect_eq "…while the honest library still reads idle, so the mutation discriminates" \
  "idle" "$SOUT"

# The whole departure on three consecutive real answers: running -> idle -> absent.
mk_chain() {
  local n="$1" f="$SANDBOX/ac6-chain-$1.jsonl"
  {
    entry_prompt      "2026-09-05T02:50:00.000Z" "status of the wave"
    entry_tool_use    "2026-09-05T02:52:26.000Z" "ListAgents" "toolu_01ReEMDaU9DHmtNzwvGQcZPH"
    entry_tool_result "2026-09-05T02:52:27.857Z" "toolu_01ReEMDaU9DHmtNzwvGQcZPH" "$BODY_S6_RUNNING"
    if [ "$n" -ge 2 ]; then
      entry_tool_use    "2026-09-05T03:07:40.000Z" "ListAgents" "toolu_01Amv2QjVrsFDp5uVfKEowty"
      entry_tool_result "2026-09-05T03:07:41.801Z" "toolu_01Amv2QjVrsFDp5uVfKEowty" "$BODY_S6_IDLE"
    fi
    if [ "$n" -ge 3 ]; then
      entry_tool_use    "2026-09-05T03:09:12.000Z" "ListAgents" "toolu_014Hk3hy97HJeygpSkNgNiXp"
      entry_tool_result "2026-09-05T03:09:13.259Z" "toolu_014Hk3hy97HJeygpSkNgNiXp" "$BODY_S6_GONE"
    fi
  } > "$f"
  printf '%s' "$f"
}

CHAIN1="$(mk_chain 1)"
CHAIN2="$(mk_chain 2)"
CHAIN3="$(mk_chain 3)"

call_live_agents_status "$CHAIN1" "s6-stop-resolution"
expect_eq "AC-6 chain (1/3) at 02:52:27.857Z the writer is running" "running" "$SOUT"
expect_eq "…exit 0" "0" "$SST"

call_live_agents_status "$CHAIN2" "s6-stop-resolution"
expect_eq "AC-6 chain (2/3) at 03:07:41.801Z it has FINISHED and is idle, still listed" \
  "idle" "$SOUT"
expect_eq "…and still resolvable, which is why the stop at 03:07:46.215Z could name it" \
  "0" "$SST"

call_live_agents_status "$CHAIN3" "s6-stop-resolution"
expect_eq "AC-6 chain (3/3) after the recorded stop it is ABSENT from the newest answer" \
  "1" "$SST"

call_live_agents_status "$CHAIN3" "s5-dispatch-budget"
expect_eq "…while its sibling is still listed on the newest answer, now idle itself" \
  "idle" "$SOUT"

status_errexit_probe() {
  bash -c '
    set -euo pipefail
    . "$1"
    live_agents_status "$2" "$3"
  ' _ "$LIB" "$1" "$2" >/dev/null 2>&1
  SERC=$?
}
status_errexit_probe "$T_IDLE" "s6-stop-resolution"
expect_eq "set -e caller: live_agents_status present -> 0" "0" "$SERC"
status_errexit_probe "$T_IDLE" "s1-run-library"
expect_eq "set -e caller: live_agents_status absent -> 1" "1" "$SERC"
status_errexit_probe "$T_DUP" "research-code-map"
expect_eq "set -e caller: live_agents_status ambiguous -> 2" "2" "$SERC"
status_errexit_probe "$T_STALE" "research-code-map"
expect_eq "set -e caller: live_agents_status STALE -> 3" "3" "$SERC"
status_errexit_probe "$T_GARBAGE" "research-code-map"
expect_eq "set -e caller: live_agents_status unparseable -> 4" "4" "$SERC"

# live_row_open <transcript.jsonl> <name>: the one row-openness predicate, and it fails closed: a row is open unless the
# harness said `idle`, so a status word never seen here (a renamed or third one) keeps the slot, as the ambiguity arm does.
# The measured corpus is 44 teammate rows with exactly two words, 33 `running` and 11 `idle`.
#       exit 0  OPEN     — present exactly once with a status that is NOT `idle`, or present more than once
#       exit 1  NOT OPEN — absent, or present exactly once with status `idle`
#       exit 3  STALE / exit 4  NONE — propagated verbatim
#       stderr  live_agents' one contract line, passed through unchanged
call_live_row_open() {
  ROUT="$(bash -c 'set -u; . "$1"; live_row_open "$2" "$3"' _ "$LIB" "$1" "$2" 2>"$SANDBOX/.rerr")"
  RST=$?
  RERR="$(cat "$SANDBOX/.rerr" 2>/dev/null)"
}

DEFS_R="$(bash -c 'set -u; . "$1"; type -t live_row_open' _ "$LIB" 2>/dev/null)"
expect_eq "defines live_row_open as a function" "function" "$DEFS_R"

call_live_row_open "$T_IDLE" "s6-stop-resolution"
expect_eq "live_row_open: the finished-and-unstopped teammate (idle) is NOT open" "1" "$RST"
call_live_row_open "$T_IDLE" "s5-dispatch-budget"
expect_eq "live_row_open: its still-working sibling (running) IS open" "0" "$RST"
expect_empty "…and the predicate says so by exit code alone, printing nothing" "$ROUT"


T_THIRD="$SANDBOX/third-status.jsonl"
BODY_THIRD="$SELFLINE

Teammates (2):
  s6-stop-resolution [864238]  ·  bionic:senior-implementor  ·  starting  ·  started 1h ago
  s5-dispatch-budget [d34f18]  ·  bionic:implementor  ·  idle  ·  started 34m ago

$PEERS"
{
  entry_prompt      "2026-09-05T03:07:30.000Z" "land S6"
  entry_tool_use    "2026-09-05T03:07:40.000Z" "ListAgents" "toolu_01Amv2QjVrsFDp5uVfKEowty"
  entry_tool_result "2026-09-05T03:07:41.801Z" "toolu_01Amv2QjVrsFDp5uVfKEowty" "$BODY_THIRD"
} > "$T_THIRD"

call_live_agents_status "$T_THIRD" "s6-stop-resolution"
expect_eq "meta: the reader hands out the unknown status word verbatim" "starting" "$SOUT"

call_live_row_open "$T_THIRD" "s6-stop-resolution"
expect_eq "live_row_open: an UNKNOWN third status word keeps the slot — fail-closed" "0" "$RST"
call_live_row_open "$T_THIRD" "s5-dispatch-budget"
expect_eq "…while the idle row on that SAME answer is still not open" "1" "$RST"

call_live_row_open "$T_IDLE" "s1-run-library"
expect_eq "live_row_open: a name the answer does not carry is NOT open" "1" "$RST"

call_live_row_open "$T_IDLE" ""
expect_eq "live_row_open: an empty name is NOT open" "1" "$RST"

call_live_row_open "$T_DUP" "research-code-map"
expect_eq "live_row_open: a name listed TWICE is unresolvable and stays OPEN" "0" "$RST"

call_live_row_open "$T_STALE" "research-code-map"
expect_eq "live_row_open: STALE propagates 3 verbatim, so callers refuse the same way" "3" "$RST"

call_live_row_open "$T_NONE" "research-code-map"
expect_eq "live_row_open: NONE propagates 4" "4" "$RST"

call_live_row_open "$T_GARBAGE" "research-code-map"
expect_eq "live_row_open: an unparseable body propagates 4" "4" "$RST"

expect_regex "live_row_open passes the one contract line through unchanged" \
  '^live-agents: none age=none$' "$RERR"

ROPEN_DISAGREE=""
for _n in s6-stop-resolution s5-dispatch-budget s1-run-library; do
  call_live_agents_status "$T_IDLE" "$_n"
  call_live_row_open "$T_IDLE" "$_n"
  case "$SST:$SOUT" in
    0:idle) [ "$RST" = "1" ] || ROPEN_DISAGREE="${ROPEN_DISAGREE}${_n}(idle->$RST) " ;;
    0:*)    [ "$RST" = "0" ] || ROPEN_DISAGREE="${ROPEN_DISAGREE}${_n}(live->$RST) " ;;
    1:*)    [ "$RST" = "1" ] || ROPEN_DISAGREE="${ROPEN_DISAGREE}${_n}(absent->$RST) " ;;
  esac
done
expect_empty "live_row_open is derivable from live_agents_status for every name" "$ROPEN_DISAGREE"

row_open_errexit_probe() {
  bash -c '
    set -euo pipefail
    . "$1"
    live_row_open "$2" "$3"
  ' _ "$LIB" "$1" "$2" >/dev/null 2>&1
  RERC=$?
}
row_open_errexit_probe "$T_IDLE" "s5-dispatch-budget"
expect_eq "set -e caller: live_row_open running -> 0" "0" "$RERC"
row_open_errexit_probe "$T_IDLE" "s6-stop-resolution"
expect_eq "set -e caller: live_row_open idle -> 1" "1" "$RERC"
row_open_errexit_probe "$T_THIRD" "s6-stop-resolution"
expect_eq "set -e caller: live_row_open unknown status -> 0" "0" "$RERC"
row_open_errexit_probe "$T_DUP" "research-code-map"
expect_eq "set -e caller: live_row_open ambiguous -> 0" "0" "$RERC"
row_open_errexit_probe "$T_STALE" "research-code-map"
expect_eq "set -e caller: live_row_open STALE -> 3" "3" "$RERC"
row_open_errexit_probe "$T_GARBAGE" "research-code-map"
expect_eq "set -e caller: live_row_open unparseable -> 4" "4" "$RERC"

section "§ STOPS — a made stop is read as made"
# live_stops <transcript.jsonl>
#   stdout  `<target> <ts>` for each main-thread TaskStop whose result is not an error, in transcript order; the target is
#           the first present of .input.task_id, .input.name, .input.shell_id; the ts is normalised to three fraction digits
#   exit 0  always; nothing for an unreadable transcript
# The stop is read from its own tool_use and its own result, never from the ListAgents panel, which lags the stop: a
# ListAgents answer written after the stop that still lists the target changes nothing (s3).

entry_stop() {  # <ts> <tool_use_id> <input json>
  printf '{"type":"assistant","timestamp":"%s","message":{"role":"assistant","content":[{"type":"tool_use","id":"%s","name":"TaskStop","input":%s}]}}\n' \
    "$1" "$2" "$3"
}

entry_result_error() {  # <ts> <tool_use_id> <text>
  printf '{"type":"user","timestamp":"%s","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"%s","is_error":true,"content":%s}]}}\n' \
    "$1" "$2" "$(json_str "$3")"
}

call_live_stops() {
  STOUT="$(bash -c 'set -u; . "$1"; live_stops "$2"' _ "$LIB" "$1" 2>"$SANDBOX/.stderr")"
  STRC=$?
  STERR="$(cat "$SANDBOX/.stderr" 2>/dev/null)"
}

DEFS_STOPS="$(bash -c 'set -u; . "$1"; type -t live_stops' _ "$LIB" 2>/dev/null)"
expect_eq "defines live_stops as a function" "function" "$DEFS_STOPS"

T_STOPS="$SANDBOX/stops.jsonl"
{
  entry_prompt      "2026-09-05T03:00:00.000Z" "stop the finished ones"
  entry_stop        "2026-09-05T03:07:46.123Z" "toolu_stop_ok"   '{"task_id":"s6-stop-resolution"}'
  entry_tool_result "2026-09-05T03:07:46.900Z" "toolu_stop_ok"   '{"message":"Successfully stopped task"}'
  entry_stop        "2026-09-05T03:08:10.000Z" "toolu_stop_bad"  '{"task_id":"no-such-name"}'
  entry_result_error "2026-09-05T03:08:10.500Z" "toolu_stop_bad" "<tool_use_error>No task found with ID: no-such-name</tool_use_error>"
  entry_stop        "2026-09-05T03:08:20.000Z" "toolu_stop_nm"   '{"name":"s5-dispatch-budget"}'
  entry_tool_result "2026-09-05T03:08:20.250Z" "toolu_stop_nm"   'stopped'
  entry_stop        "2026-09-05T03:08:30.000Z" "toolu_stop_sh"   '{"shell_id":"b22rgfd0q"}'
  entry_tool_result "2026-09-05T03:08:30.100Z" "toolu_stop_sh"   'stopped'
  entry_stop        "2026-09-05T03:08:40.000Z" "toolu_stop_tab"  '{"task_id":"a\tb\nc"}'
  entry_tool_result "2026-09-05T03:08:40.100Z" "toolu_stop_tab"  'stopped'
  entry_tool_use    "2026-09-05T03:09:00.000Z" "ListAgents" "toolu_list_after"
  entry_tool_result "2026-09-05T03:09:01.000Z" "toolu_list_after" "$BODY_S6_RUNNING"
} > "$T_STOPS"

call_live_stops "$T_STOPS"
expect_eq "s1: a TaskStop with a plain result prints its target and its time, a refused one prints nothing, in order" \
  "$(printf 's6-stop-resolution 2026-09-05T03:07:46.123\ns5-dispatch-budget 2026-09-05T03:08:20.000\nb22rgfd0q 2026-09-05T03:08:30.000\na_b_c 2026-09-05T03:08:40.000')" \
  "$STOUT"
expect_eq "s1: exit 0" "0" "$STRC"
expect_empty "s1: writes nothing to stderr" "$STERR"

expect_absent "s2: a TaskStop whose result is an error prints nothing" "no-such-name" "$STOUT"

# s3: the answer after the stop still lists the stopped name as running; the stop stays printed.
call_live_agents "$T_STOPS"
expect_contains "s3: the later ListAgents answer still lists the stopped target as running" "s6-stop-resolution|bionic:senior-implementor|running" "$OUT"
call_live_stops "$T_STOPS"
expect_contains "s3: …and the stop is still printed" "s6-stop-resolution 2026-09-05T03:07:46.123" "$STOUT"

# s4: the panel's reading is byte for byte what it was before the scan learned the stops.
call_live_agents "$T_STOPS"
expect_eq "s4: live_agents over the same file prints its two teammate lines, as before" \
  "$(printf 's6-stop-resolution|bionic:senior-implementor|running\ns5-dispatch-budget|bionic:implementor|running')" "$OUT"
expect_eq "s4: …FRESH" "0" "$ST"
expect_eq "s4: …with the one contract line" "live-agents: fresh age=0" "$ERR"

# the cache: a tick that read the panel scans once; a grown file reads again.
CACHE_PROBE="$(bash -c '
  set -u; . "$1"
  live_agents "$2" >/dev/null 2>&1 || :
  k1="$_LA_STOPS_KEY"
  live_stops "$2" >/dev/null
  k2="$_LA_STOPS_KEY"
  printf "%s\n" "$(printf "%s" "$k2" | wc -c | tr -d " ")"
  [ "$k2" = "$(_la_cache_key "$2")" ] && echo same || echo differ
' _ "$LIB" "$T_STOPS")"
expect_contains "live_stops keeps the panel's cache key in _LA_STOPS_KEY" "same" "$CACHE_PROBE"

SCANS="$SANDBOX/scans.count"
: > "$SCANS"
SCAN_ONCE="$(SCANS="$SCANS" bash -c '
  set -u; . "$1"
  eval "_la_scan_real() $(declare -f _la_scan | sed 1d)"
  _la_scan() { echo scan >> "$SCANS"; _la_scan_real "$@"; }
  live_agents "$2" >/dev/null 2>&1 || :
  live_stops "$2" >/dev/null
  live_stops "$2" >/dev/null
  wc -l < "$SCANS" | tr -d " "
' _ "$LIB" "$T_STOPS")"
expect_eq "a tick that read the panel and then the stops scanned the transcript once" "1" "$SCAN_ONCE"

GROWN="$SANDBOX/stops-grown.jsonl"
cp "$T_STOPS" "$GROWN"
GROWN_OUT="$(bash -c '
  set -u; . "$1"
  live_stops "$2" | wc -l | tr -d " "
  printf "%s\n" "$3" >> "$2"
  live_stops "$2" | wc -l | tr -d " "
' _ "$LIB" "$GROWN" "$(entry_stop "2026-09-05T03:10:00.000Z" "toolu_stop_late" '{"task_id":"late-one"}')")"
expect_eq "a grown transcript is read again: one more stop with its result missing is still a made stop" \
  "$(printf '4\n5')" "$GROWN_OUT"

# s5, s6: only the main thread makes a stop, and a stop by the roster address names the agent.
T_MAIN="$SANDBOX/stops-main.jsonl"
{
  entry_stop "2026-09-05T03:11:00.000Z" "toolu_stop_addr" '{"task_id":"w-addr@session-11111111"}'
  entry_stop "2026-09-05T03:11:10.000Z" "toolu_stop_side" '{"task_id":"w-side"}' | jq -c '.isSidechain = true'
  entry_stop "2026-09-05T03:11:20.000Z" "toolu_stop_sub" '{"task_id":"w-sub"}' | jq -c '.agentId = "a1b2c3"'
  entry_stop "2026-09-05T03:11:30.000Z" "toolu_stop_main" '{"task_id":"w-main"}' | jq -c '.isSidechain = false'
} > "$T_MAIN"
call_live_stops "$T_MAIN"
expect_eq "s5: a stop by the address name@session-… prints the name alone" \
  "$(printf 'w-addr 2026-09-05T03:11:00.000\nw-main 2026-09-05T03:11:30.000')" "$STOUT"
expect_absent "s6: a TaskStop on a side chain or under an agent id is no stop the main thread made" "w-s" "$STOUT"

# s7: the stops after the newest answer are the made stops, read once: the same main thread and the same name.
T_SINCE="$SANDBOX/stops-since.jsonl"
{
  entry_prompt      "2026-09-05T03:20:00.000Z" "go on"
  entry_stop        "2026-09-05T03:20:30.000Z" "toolu_stop_old" '{"task_id":"w-before"}'
  entry_tool_use    "2026-09-05T03:21:00.000Z" "ListAgents" "toolu_list_since"
  entry_tool_result "2026-09-05T03:21:01.000Z" "toolu_list_since" "$BODY_S6_RUNNING"
  sed 's/2026-09-05T03:11:/2026-09-05T03:22:/' "$T_MAIN"
  entry_stop        "2026-09-05T03:22:00.000Z" "toolu_stop_no" '{"task_id":"w-refused"}'
  entry_result_error "2026-09-05T03:22:00.500Z" "toolu_stop_no" "declined"
} > "$T_SINCE"
SINCE_OUT="$(bash -c 'set -u; . "$1"; live_agents_since_answer "$2"' _ "$LIB" "$T_SINCE" 2>/dev/null)"
expect_eq "s7: the stops after the newest answer are the made ones by name, none before it, none refused or off the main thread" \
  "$(printf 'stopped\tw-addr\nstopped\tw-main')" "$(printf '%s\n' "$SINCE_OUT" | /usr/bin/grep '^stopped')"

call_live_stops "$SANDBOX/does-not-exist.jsonl"
expect_empty "an unreadable transcript prints nothing" "$STOUT"
expect_eq "…exit 0" "0" "$STRC"

finish
