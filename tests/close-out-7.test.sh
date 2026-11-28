#!/bin/bash
# tests/close-out-7.test.sh — payload/scripts/close-out.sh, part 7: §NEIGHBOUR.
#
# A short part of its own beside the six cut from one close-out.test.sh, so it lands under the landing's suite bar.
# Its design, sandbox, fixture builders and helpers are in tests/close-out.prelude.sh, sourced below after the framework.
#
# Usage: bash tests/close-out-7.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/close-out.prelude.sh"

section "§NEIGHBOUR — a live neighbour's load record outlives a close-out, counted among the spared, and its typed words are still taken"
# Two sessions share one root, each with a load record and a roster. A closes out; B is live the way close-out-2 §5
# proves a neighbour live (a real process named in a session file under the sandboxed home) and typed words in its
# transcript, which lib/said.sh `user_said` reads only while B's load record stands.
# fails-when: the load record is in no owned class, so the wipe removes B's and counts it nowhere.
NB_A="closeout-suite-session-a5a5a5a5"; NB_B="closeout-suite-session-b6b6b6b6"
PNB="$(mk_fixture neighbour)"; advance_to "$PNB" 8
for s in "$NB_A" "$NB_B"; do
  printf 'root=%s\nstarted=2026-10-14T00:00:00Z\ncwd=%s\n' "$REPO_ROOT/payload" "$PNB" > "$PNB/.bionic/tmp/loaded-$s.state"
  printf 'roster for %s\n' "$s" > "$PNB/.bionic/tmp/roster-$s.state"
done
sleep 3600 & NB_PID=$!; TS_LIVE_PIDS="$TS_LIVE_PIDS $NB_PID"
mkdir -p "$SB_HOME/.claude/sessions"
jq -nc --arg sid "$NB_B" --argjson pid "$NB_PID" --arg cwd "$PNB" '{sessionId:$sid,pid:$pid,cwd:$cwd}' > "$SB_HOME/.claude/sessions/$NB_B.json"
NB_T="$SB_HOME/.claude/projects/$(cd "$PNB" && pwd -P | sed 's/[^a-zA-Z0-9]/-/g')/$NB_B.jsonl"; mkdir -p "${NB_T%/*}"
jq -c '.message.content = "keep the neighbour running please"' "$REPO_ROOT/tests/fixtures/transcript-move/typed.jsonl" > "$NB_T"
nb_said() {  # <words> -> user_said's status and SAID_SESSION, asked as B in B's root
  ( cd "$PNB" && CLAUDE_CONFIG_DIR="$SB_HOME/.claude" CLAUDE_CODE_SESSION_ID="$NB_B" \
      bash -c '. "$1/said.sh" || exit 9; user_said "$2"; printf "%s|%s" "$?" "$SAID_SESSION"' _ "$REPO_ROOT/payload/scripts/lib" "$1" )
}
expect_eq "NB-0 precondition: before the close, B's typed words are taken from B's transcript" "0|$NB_B" "$(nb_said 'keep the neighbour running')"
run_close_as "$NB_A" "$PNB" run
expect_eq "NB-1 run (as A, with B live) exits 0" "0" "$CO_RC"
[ "$CO_RC" = 0 ] || printf '%s\n' "$CO_OUT" | tail -5 | sed 's/^/    | /'
expect_eq "NB-2 B's load record survives A's close-out, and A's own is removed" "yes|no" \
  "$(tmp_file_exists "$PNB" loaded "$NB_B")|$(tmp_file_exists "$PNB" loaded "$NB_A")"
expect_eq "NB-3 after it, B's typed words are still taken" "0|$NB_B" "$(nb_said 'keep the neighbour running')"
expect_contains "NB-4 the tmp-wiped line counts B's record among the spared, beside its roster" \
  "2 spared for a live neighbour session" "$(printf '%s\n' "$CO_OUT" | grep '^tmp-wiped: ')"

finish
