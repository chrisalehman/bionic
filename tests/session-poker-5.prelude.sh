# The setup both parts of shard 5 share, session-poker-5.test.sh and -7: the libraries, the poker under test, the
# second-opinion stub and the small readers every section calls. Sourced after resolve-roots.sh and assert.sh; not a suite.

# W2_POKER_UNDER_TEST=/tmp/mutant.sh runs the suite against a mutated copy.
POKER="${W2_POKER_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-poker.sh}"

SP_SCR="$BIONIC_SCRIPTS_DIR/payload/scripts"
S46_LIB="$SP_SCR/lib/proof.sh"
S31_STOP_HOOK="${BIONIC_HOOKS_DIR}/stop.sh"
# A helper is found beside this file; one that does not load stops the suite before any section runs.
SP5_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
for SP5_HELPER in lib/bound-marker lib/roster-row lib/swept-marker lib/live-answer lib/regression-fixture lib/plan-fixture session-poker.prelude; do
  [ -r "$SP5_HERE/$SP5_HELPER.sh" ] && . "$SP5_HERE/$SP5_HELPER.sh" \
    || { echo "session-poker-5.prelude.sh: cannot load $SP5_HERE/$SP5_HELPER.sh" >&2; exit 1; }
done
# Every second opinion a verb asks here is this claude's, first on PATH: it counts each ask and prints the reply file,
# so no case reaches the live model.
OP_DIR="$TMPROOT/opinion"
mkdir -p "$OP_DIR" && printf '#!/bin/sh\necho ask >> "${0%%/*}/count"; cat "${0%%/*}/reply"\n' > "$OP_DIR/claude" && chmod +x "$OP_DIR/claude"
op_reply() { printf '{"result": "%s"}\n' "$1" > "$OP_DIR/reply"; : > "$OP_DIR/count"; }  # <the reply's JSON, quotes escaped>
op_count() { /usr/bin/grep -c . "$OP_DIR/count" 2>/dev/null || :; }
op_reply '{\"ok\": true}'; PATH="$OP_DIR:$PATH"; export PATH
# spoke <repo> <verb>... runs a verb that holds words as the person's, read from SAID_CFG.
spoke() { CLAUDE_CONFIG_DIR="$SAID_CFG" poke "$@"; }
outg() { printf '%s\n' "$OUT" | /usr/bin/grep "$@"; }
# bound <s> sets the poker's bound for a section; unbound puts the one before it back.
bound() { BOUND_WAS="$POKE_BOUND"; POKE_BOUND="$1"; }; unbound() { POKE_BOUND="$BOUND_WAS"; }
# made_repo <label> -> make_repo's path, holding one empty commit.
made_repo() { local r; r="$(make_repo "$1")" && git -C "$r" commit -q --allow-empty -m init && printf '%s' "$r"; }

s31_carry() { s31_stop "$1" "$(s31_transcript "$1" "carry on")"; }
show_out() { printf '%s\n' "$OUT" | tail -"$1" | sed 's/^/    | /'; }  # <lines> -> the last of the run's output, indented
