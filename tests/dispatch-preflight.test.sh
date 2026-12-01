#!/bin/bash
# Tests for hooks/dispatch-preflight.sh — THE START GATE (PreToolUse|Agent).
#
# Hermetic: payloads are crafted and piped into the script; nothing dispatches a real Agent call or touches the installed
# hooks. Attestations are written directly as fixtures, except in S9, which installs a COPY of the real producer into a
# sandboxed HOME to prove its fix command executes.
#
# Usage: bash tests/dispatch-preflight.test.sh
#
# Split by section into shards the runner schedules side by side; each names its sections in its own header and passes
# alone. Shared fixtures are in tests/dispatch-preflight.prelude.sh. S10h's decoy roster file stays beside §RECORDER;
# §no-listagents sweeps only the traffic of the shard it closes.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/dispatch-preflight.prelude.sh"

section "§CAP — a probe's writers= refuses nothing; a plan with no line is not named (wave-28 T9, AC-2.9)"
CAP_RUN_LIB="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/run.sh"
cap_of() {  # <budget value or "-"> -> what budget_cap prints for a plan carrying that line
  local d; d="$(mktemp -d)"
  if [ "$1" = "-" ]; then printf -- '---\nx: y\n---\n' > "$d/p.plan.md"
  else printf -- '---\nparallel-budget: %s\n---\n' "$1" > "$d/p.plan.md"; fi
  ( . "$CAP_RUN_LIB" >/dev/null 2>&1; budget_cap "$d/p.plan.md" )
  rm -rf "$d"
}
require_helpers cap_of
expect_eq "§CAP.u1 budget_cap: source=user answers writers=<n>" "writers=3" "$(cap_of "writers=3 suites=2 source=user")"
expect_eq "§CAP.u2 budget_cap: source=override answers too" "writers=4" "$(cap_of "writers=4 source=override")"
expect_eq "§CAP.u3 budget_cap: source=probe answers nothing" "" "$(cap_of "writers=3 suites=2 source=probe")"
expect_eq "§CAP.u4 budget_cap: a line with no source= answers nothing" "" "$(cap_of "writers=3 suites=2")"
expect_eq "§CAP.u5 budget_cap: no line answers nothing" "" "$(cap_of -)"
expect_eq "§CAP.u6 budget_cap: the whole field, not max_writers=" "writers=2" "$(cap_of "max_writers=9 writers=2 source=user")"
expect_eq "§CAP.u7 budget_cap: a user line with no writers= answers nothing" "" "$(cap_of "suites=2 source=user")"

REPO=$(make_repo r22c yes)
write_attestation "$REPO" "$SID_A"
s22_set_budget "$REPO" "writers=1 suites=9 worktrees=9 test_jobs=4 source=probe"
s22_roster_row "$REPO" "$SID_A" "W-ONE"
s22_roster_row "$REPO" "$SID_A" "W-TWO"
expect_contains "§CAP.1 meta: the plan carries the probe's line" "parallel-budget: writers=1 suites=9 worktrees=9 test_jobs=4 source=probe" \
  "$(cat "$REPO/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md")"
run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
expect_eq "§CAP.1 source=probe writers=1 with two open rows → the third dispatch is admitted" "allow" "$GATE_VERDICT"
expect_absent "§CAP.1b …no ceiling count is printed" "writers: budget=" "$GATE_ERR$GATE_VERR"
expect_absent "§CAP.1c …and nothing is said about the budget line" "parallel-budget" "$GATE_ERR$GATE_VERR"

REPO=$(make_repo r22c2 yes)
write_attestation "$REPO" "$SID_A"
s22_set_budget "$REPO" "writers=1 suites=9 worktrees=9 test_jobs=4"
s22_roster_row "$REPO" "$SID_A" "W-ONE"
run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
expect_eq "§CAP.2 a line with no source= caps nothing: writers=1 and one open row → admitted" "allow" "$GATE_VERDICT"

REPO=$(make_repo r22c3 yes)
write_attestation "$REPO" "$SID_A"
s22_roster_row "$REPO" "$SID_A" "W-ONE"
s22_roster_row "$REPO" "$SID_A" "W-TWO"
s22_roster_row "$REPO" "$SID_A" "W-THREE"
expect_absent "§CAP.3 meta: the live plan carries no parallel-budget: line" "parallel-budget" \
  "$(cat "$REPO/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md")"
run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
expect_eq "§CAP.3 no line in a live plan → admitted, three rows notwithstanding" "allow" "$GATE_VERDICT"
expect_absent "§CAP.3b …and the plan is not named for want of the line" "parallel-budget" "$GATE_ERR"
expect_absent "§CAP.3c …nor is the budget listed as not checked" "not checked: budget" "$GATE_ERR$GATE_VERR"

REPO=$(make_repo r22c4 yes)
write_attestation "$REPO" "$SID_A"
s22_set_budget "$REPO" "writers=1 suites=9 worktrees=9 test_jobs=4 source=user"
sed -i '' 's/^parallel-budget: /  parallel-budget: /' "$REPO/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md"
s22_roster_row "$REPO" "$SID_A" "W-ONE"
expect_contains "§CAP.4 meta: the plan carries the indented key" "  parallel-budget: writers=1" \
  "$(cat "$REPO/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md")"
run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
expect_eq "§CAP.4 an indented key reads as no key: nothing is refused on writers=1" "allow" "$GATE_VERDICT"

# §CAP-USER: the paired control for §CAP.1. fails-when: a third writer is admitted under `source=user writers=2`.

section "§CAP-USER — a person's writers= refuses the writer past it (wave-28 T9, AC-2.10)"
REPO=$(make_repo r22cu yes)
write_attestation "$REPO" "$SID_A"
s22_set_budget "$REPO" "writers=2 suites=9 worktrees=9 test_jobs=4 source=user"
s22_roster_row "$REPO" "$SID_A" "W-ONE"
s22_roster_row "$REPO" "$SID_A" "W-TWO"
run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
expect_eq "§CAP-USER.1 source=user writers=2 with two open rows → the third writer is REFUSED" "deny" "$GATE_VERDICT"
expect_contains "§CAP-USER.1b …on the writer count" "writers: budget=2 open=2 with-this-dispatch=3" "$GATE_VERR"
expect_contains "§CAP-USER.1c …saying the cap is a person's" "That cap is a person's" "$GATE_VERR"
REPO=$(make_repo r22co yes)
write_attestation "$REPO" "$SID_A"
s22_set_budget "$REPO" "writers=1 source=override"
s22_roster_row "$REPO" "$SID_A" "W-ONE"
run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
expect_eq "§CAP-USER.2 source=override writers=1 with one open row → REFUSED" "deny" "$GATE_VERDICT"
expect_contains "§CAP-USER.2b …on the writer count" "writers: budget=1 open=1 with-this-dispatch=2" "$GATE_VERR"

REPO=$(make_repo r22c6 yes)
write_attestation "$REPO" "$SID_A"
s22_set_budget "$REPO" "max_writers=9 writers=1 suites=9 worktrees=9 test_jobs=4 source=user"
s22_roster_row "$REPO" "$SID_A" "W-ONE"
run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
expect_eq "r22c6 max_writers=9 writers=1 with one open row → REFUSED on writers=1" "deny" "$GATE_VERDICT"
expect_contains "…naming the whole-field reading" "writers: budget=1 open=1 with-this-dispatch=2" "$GATE_VERR"

REPO=$(make_repo r22d yes)
write_attestation "$REPO" "$SID_A"
s22_set_budget "$REPO" "writers=1 suites=9 worktrees=9 test_jobs=4 source=user"
s22_roster_row "$REPO" "$SID_A" "W-ONE"
run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
expect_eq "r22d one LIVE row against writers=1 → refused (the control)" "deny" "$GATE_VERDICT"
R22D_ABSENT="$SANDBOX/.r22d-absent.jsonl"
mk_transcript "$R22D_ABSENT" fresh
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$BRIEF_FULL" "w99-impl" "claude-sonnet-5" "$R22D_ABSENT")"
expect_status "…and the same row, absent from a fresh answer, no longer counts → passes" \
  "0" "$GATE_ST"


# No worktrees ceiling: the disk is asked where a tree is made (tests/spawn-worktree.test.sh §DISK), so a `worktrees=1`
# line with a live tree standing still dispatches; the writer cap on it is obeyed.
REPO=$(make_repo r22h yes)
write_attestation "$REPO" "$SID_A"
s22_set_budget "$REPO" "writers=9 suites=9 worktrees=1 test_jobs=4 source=user"
s22_fake_tree "$REPO" "one"
s22_fake_tree "$REPO" "two"
run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
expect_eq "r22h worktrees=1 with two live trees → admitted: no worktrees ceiling" "allow" "$GATE_VERDICT"
expect_absent "r22h2 …and no tree count is printed" "worktrees: budget=" "$GATE_ERR$GATE_VERR"

REPO=$(make_repo r22g yes)
write_attestation "$REPO" "$SID_A"
s22_set_budget "$REPO" "writers=3 suites=9 worktrees=9 test_jobs=4 source=user"
s22_roster_row "$REPO" "$SID_A" "W-ONE"
s22_roster_row "$REPO" "$SID_A" "W-TWO"
s22_roster_row "$REPO" "$SID_A" "W-THREE"
s22_roster_row "$REPO" "$SID_A" "W-FOUR"
s22_ack "$REPO" "$SID_A" "W-FOUR"
R22G_TRANSCRIPT="$SANDBOX/.r22g-live.jsonl"
mk_transcript "$R22G_TRANSCRIPT" fresh W-ONE W-TWO W-THREE
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$BRIEF_FULL" "w99-impl" "claude-sonnet-5" "$R22G_TRANSCRIPT")"
expect_eq "r22g three live rows and one absent, against writers=3 → REFUSED" "deny" "$GATE_VERDICT"
expect_contains "…the wall counts three open" "writers: budget=3 open=3 with-this-dispatch=4" "$GATE_VERR"
# shellcheck source=/dev/null
( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/patrol.sh" 2>/dev/null \
  && patrol_roster_state "$REPO" "$SID_A" ) > "$SANDBOX/.r22g" 2>/dev/null
expect_contains "…and so does lib/patrol.sh's patrol_roster_state, on the same file (T17: W-FOUR closed by an ack, not a MET marker)" \
  "open=3" "$(cat "$SANDBOX/.r22g")"

# S22b-nla: with no fresh ListAgents answer, N deduped `status=intended` rows ARE N open writers, so the count falls back to
# the roster. Each pair moves only the ceiling across N+1: a rule counting 0 passes both halves, one still refusing on
# freshness fails both, only one counting exactly N passes one and refuses the other.

section "S22b-nla: with no ListAgents answer the count is the open roster rows"

REPO=$(make_repo r22nla yes)
write_attestation "$REPO" "$SID_A"
s22_set_budget "$REPO" "writers=3 suites=9 worktrees=9 test_jobs=4 source=user"
s22_roster_row "$REPO" "$SID_A" "n1"
s22_roster_row "$REPO" "$SID_A" "n2"
R22NLA_NONE="$SANDBOX/.r22nla-none.jsonl"
mk_transcript "$R22NLA_NONE" none
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$BRIEF_FULL" "w99-impl" "claude-sonnet-5" "$R22NLA_NONE")"
expect_status "r22nla 2 open rows, no answer, ceiling 3 -> judged against 2, ALLOWED" \
  "0" "$GATE_ST"
expect_absent "…and nothing is said about a missing live-agents answer" \
  "live-agents:" "$GATE_ERR"
expect_absent "…and no tool call is demanded of the dispatcher" \
  "call ListAgents" "$GATE_ERR"

REPO=$(make_repo r22nlb yes)
write_attestation "$REPO" "$SID_A"
s22_set_budget "$REPO" "writers=2 suites=9 worktrees=9 test_jobs=4 source=user"
s22_roster_row "$REPO" "$SID_A" "n1"
s22_roster_row "$REPO" "$SID_A" "n2"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$BRIEF_FULL" "w99-impl" "claude-sonnet-5" "$R22NLA_NONE")"
expect_eq "r22nlb the same two rows against a ceiling of 2 -> REFUSED on the BUDGET" \
  "deny" "$GATE_VERDICT"
expect_contains "…naming the roster count as the live-agent count" \
  "writers: budget=2 open=2 with-this-dispatch=3" "$GATE_VERR"
expect_absent "…and never asking for a ListAgents call first" \
  "call ListAgents" "$GATE_VERR"
expect_absent "…nor refusing for want of a fresh answer" "live-agents: none" "$GATE_VERR"

REPO=$(make_repo r22nlc yes)
write_attestation "$REPO" "$SID_A"
s22_set_budget "$REPO" "writers=3 suites=9 worktrees=9 test_jobs=4 source=user"
s22_roster_row "$REPO" "$SID_A" "n1"
s22_roster_row "$REPO" "$SID_A" "n2"
s22_roster_row "$REPO" "$SID_A" "n3"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$BRIEF_FULL" "w99-impl" "claude-sonnet-5" "$R22NLA_NONE")"
expect_eq "r22nlc three open rows against a ceiling of 3 -> REFUSED" "deny" "$GATE_VERDICT"
expect_contains "…counting three, because three is what the roster holds" \
  "writers: budget=3 open=3 with-this-dispatch=4" "$GATE_VERR"

REPO=$(make_repo r22nld yes)
write_attestation "$REPO" "$SID_A"
s22_set_budget "$REPO" "writers=2 suites=9 worktrees=9 test_jobs=4 source=user"
s22_roster_row "$REPO" "$SID_A" "n1"
s22_roster_row "$REPO" "$SID_A" "n2"
R22NLD_STALE="$SANDBOX/.r22nld-stale.jsonl"
mk_transcript "$R22NLD_STALE" stale n1 n2
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$BRIEF_FULL" "w99-impl" "claude-sonnet-5" "$R22NLD_STALE")"
expect_eq "r22nld a STALE answer is judged against the roster too -> REFUSED" "deny" "$GATE_VERDICT"
expect_contains "…on the budget, with the same count" \
  "writers: budget=2 open=2 with-this-dispatch=3" "$GATE_VERR"
expect_absent "…not on the staleness" "call ListAgents" "$GATE_VERR"

REPO=$(make_repo r22nle yes)
write_attestation "$REPO" "$SID_A"
s22_set_budget "$REPO" "writers=1 suites=9 worktrees=9 test_jobs=4 source=user"
s22_roster_row "$REPO" "$SID_A" "n1"
s22_roster_row "$REPO" "$SID_A" "n2"
R22NLE_FRESH="$SANDBOX/.r22nle-fresh.jsonl"
mk_transcript "$R22NLE_FRESH" fresh W-OTHER
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$BRIEF_FULL" "w99-impl" "claude-sonnet-5" "$R22NLE_FRESH")"
expect_status "r22nle a FRESH answer naming neither row still closes both -> ALLOWED" \
  "0" "$GATE_ST"
expect_absent "…so no writers count is printed at all" "writers:" "$GATE_ERR"

REPO=$(make_repo r22jd yes)
write_attestation "$REPO" "$SID_A"
s22_set_budget "$REPO" "writers=1 suites=9 worktrees=9 test_jobs=4 source=user"
R22JD_STALE="$SANDBOX/.r22jd-stale.jsonl"
mk_transcript "$R22JD_STALE" stale r1
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$BRIEF_FULL" "w99-impl" "claude-sonnet-5" "$R22JD_STALE")"
expect_status "r22jd an empty roster needs no live reading -> the same STALE transcript passes" \
  "0" "$GATE_ST"
expect_absent "…and says nothing about live-agents" "live-agents:" "$GATE_ERR"

# (e) The closing marker is unreachable while the panel is fresh: everything the count does when the panel has spoken for a
# row sits between `BEGIN fresh-panel branch` and `END fresh-panel branch`, and no closing reading may appear inside it.
BUDGET_FN_BODY="$(sed -n '/^  budget_roster_counts() {/,/^  }$/p' "$GATE")"
BUDGET_FRESH_SPAN="$(printf '%s\n' "$BUDGET_FN_BODY" \
  | /usr/bin/awk '/BEGIN fresh-panel branch/, /END fresh-panel branch/')"
expect_nonempty "…and the fresh-panel branch is delimited (the span pin is not vacuous)" \
  "$BUDGET_FRESH_SPAN"
expect_eq "the fresh-panel branch consults no landing marker at all (never while FRESH)" "0" \
  "$(printf '%s\n' "$BUDGET_FRESH_SPAN" | /usr/bin/grep -cE 'landing-swept|roster_open_names' || true)"

# A doctored copy reading a marker inside the span must fail the pin; the doctor inserts one inert statement after the
# opening delimiter, not a signature change that would move the extractor's anchor.
GATE_MUT_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/dispatch-preflight-swept-mut.XXXXXX")"
GATE_MUT="$GATE_MUT_ROOT/dispatch-preflight.sh"
awk '
  { print }
  /---- BEGIN fresh-panel branch/ { print "        : \"$(roster_open_names \"$f\")\" # landing-swept read on the FRESH path (test-only)" }
' "$GATE" > "$GATE_MUT"
BUDGET_FN_BODY_MUT="$(sed -n '/^  budget_roster_counts() {/,/^  }$/p' "$GATE_MUT")"
BUDGET_FRESH_SPAN_MUT="$(printf '%s\n' "$BUDGET_FN_BODY_MUT" \
  | /usr/bin/awk '/BEGIN fresh-panel branch/, /END fresh-panel branch/')"
expect_contains "…and the doctored fresh branch now DOES read a marker (the pin above discriminates)" \
  "roster_open_names" "$BUDGET_FRESH_SPAN_MUT"
rm -rf "$GATE_MUT_ROOT"

# (h) A closed-set lookup `printf '%s\n' "$closed" | grep -qxF -- "$nm"` exits 141 under pipefail when grep quits early with
# more queued than the pipe buffer holds, so a landed row would keep its writer slot. Six thousand closed rows is the margin
# (the threshold is roughly 4,000-6,000), built from one real row and ack substituted six thousand times.

section "§budget-markers-pipe: a closed name past the pipe buffer is still recognised"

R22MKH_N=6000
REPO=$(make_repo r22mkh yes)
write_attestation "$REPO" "$SID_A"
s22_set_budget "$REPO" "writers=1 suites=9 worktrees=9 test_jobs=4 source=user"

R22MKH_F="$(roster_path "$REPO" "$SID_A")"
mkdir -p "$(dirname "$R22MKH_F")"

R22MKH_ROW_TMPL="$(roster_row_no_plan status=intended "session=$SID_A" "name=%%NM%%" \
  agent_id= launched_at=2026-09-02T00:00:00Z subagent_type=implementor model= \
  "deliverable=/tmp/d-%%NM%%" source=declared "duration=~10 minutes" progress= \
  claims= cadence= absent= waiver= "tool_use_id=t-%%NM%%")"
R22MKH_ACK_REPO="$SANDBOX/.r22mkh-ack-one"
s22_ack "$R22MKH_ACK_REPO" "$SID_A" "%%NM%%"
R22MKH_MARK_TMPL="$(cat "$R22MKH_ACK_REPO/.bionic/tmp/sweeper-$SID_A.state" 2>/dev/null)"
R22MKH_LEDGER="$REPO/.bionic/tmp/sweeper-$SID_A.state"

expect_nonempty "§budget-markers-pipe meta: the row template came from the real writer" \
  "$R22MKH_ROW_TMPL"
expect_nonempty "§budget-markers-pipe meta: the ack template came from the ledger's shape" \
  "$R22MKH_MARK_TMPL"

/usr/bin/awk -v tmpl="$R22MKH_ROW_TMPL" -v n="$R22MKH_N" '
  BEGIN {
    for (i = 0; i < n; i++) {
      nm = sprintf("f%05d", i)
      row = tmpl
      gsub(/%%NM%%/, nm, row)
      print row
    }
  }
' >> "$R22MKH_F"
/usr/bin/awk -v tmpl="$R22MKH_MARK_TMPL" -v n="$R22MKH_N" '
  BEGIN {
    for (i = 0; i < n; i++) {
      nm = sprintf("f%05d", i)
      row = tmpl
      gsub(/%%NM%%/, nm, row)
      print row
    }
  }
' >> "$R22MKH_LEDGER"


R22MKH_STALE="$SANDBOX/.r22mkh-stale.jsonl"
mk_transcript "$R22MKH_STALE" stale f00000
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$BRIEF_FULL" "w99-impl" "claude-sonnet-5" "$R22MKH_STALE")"
expect_status "r22mkh six thousand acked rows on a stale panel, writers=1 -> ALLOWED" \
  "0" "$GATE_ST"
expect_absent "…so no writers count is printed at all" "writers:" "$GATE_ERR"

# §budget-roster-one-pass: the count reads the roster once, and counts the same. (a) The extracted function is driven over
# five planted rosters, stdout byte for byte as the pre-change function printed. (b) Over §budget-markers-pipe's 6,000 rows
# it spawns at most BRC_CEIL tools through a counting shim; a per-row read (about 54,000 spawns) fails in under a second.

section "§budget-roster-one-pass: the count reads the roster once and prints the same bytes"

BRC_DIR="$SANDBOX/.brc"
mkdir -p "$BRC_DIR/fx" "$BRC_DIR/shim"
BRC_LIB="$(cd "${BIONIC_HOOKS_DIR}/../payload/scripts/lib" && pwd -P)"
BRC_FN="$BRC_DIR/fn.sh"
sed -n '/^  budget_roster_counts() {/,/^  }$/p' "$GATE" > "$BRC_FN"

brc_harness() {
  {
    printf '#!/bin/bash\nset -uo pipefail\n'
    printf '. %q\n. %q\n. %q\n' "$BRC_LIB/agents.sh" "$BRC_LIB/roster.sh" "$BRC_LIB/alive.sh"
    printf 'ROSTER_VERSION="$ROSTER_SCHEMA_VERSION"\nACK_LEDGER_FILE="$2"\n'
    printf 'BIONIC_SID=%q CLAUDE_CODE_SESSION_ID=%q\n' "$SID_A" "$SID_A"
    printf '. %q\n' "$2"
    printf 'export BRC_HARNESS_PID=$$\n'
    [ -z "${3:-}" ] || printf 'PATH=%q:"$PATH"\n' "$3"
    printf 'budget_roster_counts "$1" "$3"\n'
  } > "$1"
}
BRC_H="$BRC_DIR/harness.sh"
brc_harness "$BRC_H" "$BRC_FN"

brc_run() { BRC_OUT="$(bash "$BRC_H" "$1" "$2" "$3" 2>/dev/null; printf x)"; BRC_OUT="${BRC_OUT%x}"; }

brc_row() {
  roster_row_no_plan "status=${4:-intended}" "session=$SID_A" "name=$2" agent_id= \
    launched_at=2026-09-02T00:00:00Z "subagent_type=${3:-implementor}" model= \
    "deliverable=/tmp/d-$2" source=declared "duration=~10 minutes" progress= \
    claims= cadence= absent= waiver= "tool_use_id=t-$2" >> "$1"
}
brc_ack() {
  printf '%s|event=ack|at=%s|epoch=1756771200|pid=%s|session=%s|name=%s|by=human\n' \
    "$S22_LEDGER_SCHEMA" "${3:-2026-09-03T00:00:00Z}" "$$" "$SID_A" "$2" >> "$1"
}

BRC_FX="$BRC_DIR/fx"

# (a.1) A dark panel over every shape the read skips or settles: kept a1 (duplicate row), r1 (read-only), a3 (acked before
# its launch) and q.1; skipped a `confirmed` row, an empty or missing `name=`, another schema version; closed by an ack a2,
# -d1 (a name grep would read as an option) and qx1 (a name a regex q.1 would match).
roster_header > "$BRC_FX/mixed.roster"
brc_row "$BRC_FX/mixed.roster" a1
brc_row "$BRC_FX/mixed.roster" a2
brc_row "$BRC_FX/mixed.roster" r1 bionic:researcher
brc_row "$BRC_FX/mixed.roster" c1 implementor confirmed
brc_row "$BRC_FX/mixed.roster" a1
BRC_TMPL="$(brc_row /dev/stdout TMPL)"
printf '%s\n' "${BRC_TMPL/|name=TMPL|/|name=|}" >> "$BRC_FX/mixed.roster"
printf '%s\n' "${BRC_TMPL/|name=TMPL|/|}" >> "$BRC_FX/mixed.roster"
BRC_V0="${BRC_TMPL/roster-state\/${ROSTER_SCHEMA_VERSION}|/roster-state/v0|}"
printf '%s\n' "${BRC_V0/|name=TMPL|/|name=old1|}" >> "$BRC_FX/mixed.roster"
brc_row "$BRC_FX/mixed.roster" a3
brc_row "$BRC_FX/mixed.roster" -d1
brc_row "$BRC_FX/mixed.roster" q.1
brc_row "$BRC_FX/mixed.roster" qx1
brc_ack "$BRC_FX/mixed.ledger" a2
brc_ack "$BRC_FX/mixed.ledger" a3 2026-09-01T00:00:00Z
brc_ack "$BRC_FX/mixed.ledger" -d1
brc_ack "$BRC_FX/mixed.ledger" qx1
mk_transcript "$BRC_FX/mixed.jsonl" stale a1
expect_eq "§budget-roster-one-pass meta: the mixed roster holds its twelve rows and its header" "13" \
  "$(/usr/bin/awk 'END { print NR }' "$BRC_FX/mixed.roster")"
expect_contains "…one of them a row of another schema version" "roster-state/v0|status=intended|" \
  "$(cat "$BRC_FX/mixed.roster")"
brc_run "$BRC_FX/mixed.roster" "$BRC_FX/mixed.ledger" "$BRC_FX/mixed.jsonl"
expect_eq "brc-a1 dark panel: three writers open, the open names in roster order, no last newline" \
  "3"$'\n'"a1"$'\n'"r1"$'\n'"a3"$'\n'"q.1" "$BRC_OUT"

brc_row "$BRC_FX/fresh.roster" a1
brc_row "$BRC_FX/fresh.roster" a2
brc_row "$BRC_FX/fresh.roster" a3
brc_ack "$BRC_FX/fresh.ledger" a1
mk_transcript "$BRC_FX/fresh.jsonl" fresh a1 a2:idle
brc_run "$BRC_FX/fresh.roster" "$BRC_FX/fresh.ledger" "$BRC_FX/fresh.jsonl"
expect_eq "brc-a2 fresh panel: the panel's one running row, and its last newline kept" \
  "1"$'\n'"a1"$'\n' "$BRC_OUT"

brc_row "$BRC_FX/none.roster" a1
brc_row "$BRC_FX/none.roster" a2
mk_transcript "$BRC_FX/none.jsonl" none
brc_run "$BRC_FX/none.roster" "$BRC_FX/none.ledger" "$BRC_FX/none.jsonl"
expect_eq "brc-a3 no answer, no ack: both rows open, last newline kept" \
  "2"$'\n'"a1"$'\n'"a2"$'\n' "$BRC_OUT"

BRC_TMPL="$(brc_row /dev/stdout '%%NM%%')"
/usr/bin/awk -v tmpl="$BRC_TMPL" -v sch="$S22_LEDGER_SCHEMA" -v sid="$SID_A" -v led="$BRC_FX/pipe.ledger" '
  BEGIN {
    pad = sprintf("%250s", ""); gsub(/ /, "x", pad)
    for (i = 0; i < 320; i++) {
      nm = sprintf("p%04d-%s", i, pad); r = tmpl; gsub(/%%NM%%/, nm, r); print r
      printf "%s|event=ack|at=2026-09-03T00:00:00Z|epoch=1756771200|pid=1|session=%s|name=%s|by=human\n", sch, sid, nm > led
    }
  }' > "$BRC_FX/pipe.roster"
brc_row "$BRC_FX/pipe.roster" z-open
mk_transcript "$BRC_FX/pipe.jsonl" stale
expect_eq "§budget-roster-one-pass meta: the pipe ledger holds more than a pipe buffer of names" "yes" \
  "$(/usr/bin/awk '{ n += length($0) + 1 } END { print (n > 65536) ? "yes" : "no" }' "$BRC_FX/pipe.ledger")"
brc_run "$BRC_FX/pipe.roster" "$BRC_FX/pipe.ledger" "$BRC_FX/pipe.jsonl"
expect_eq "brc-a4 320 closed names past the pipe buffer close, the one after them stays open" \
  "1"$'\n'"z-open" "$BRC_OUT"

mk_transcript "$BRC_FX/absent.jsonl" stale
brc_run "$BRC_FX/absent.roster" "$BRC_FX/absent.ledger" "$BRC_FX/absent.jsonl"
expect_eq "brc-a5 no roster: a bare 0" "0" "$BRC_OUT"

BRC_CEIL=40
cat > "$BRC_DIR/shim/_count" <<'BRCSHIM'
#!/bin/bash
printf '%s\n' "${0##*/}" >> "$BRC_COUNT_LOG"
c=0; read -r c < "$BRC_COUNT" 2>/dev/null || c=0
c=$((c + 1)); printf '%s\n' "$c" > "$BRC_COUNT"
if [ "$c" -gt "$BRC_CEIL" ]; then kill -TERM "$BRC_HARNESS_PID" 2>/dev/null; exit 1; fi
for d in /usr/bin /bin; do [ -x "$d/${0##*/}" ] && exec "$d/${0##*/}" "$@"; done
exit 127
BRCSHIM
chmod +x "$BRC_DIR/shim/_count"
for _t in awk grep sed tr head tail cat cut wc sort uniq tee; do ln -s _count "$BRC_DIR/shim/$_t"; done
sed 's#/usr/bin/##g' "$BRC_FN" > "$BRC_DIR/fn-counted.sh"
brc_harness "$BRC_DIR/harness-counted.sh" "$BRC_DIR/fn-counted.sh" "$BRC_DIR/shim"
printf '0\n' > "$BRC_DIR/count"; : > "$BRC_DIR/count.log"
BRC_OUT="$(BRC_COUNT="$BRC_DIR/count" BRC_COUNT_LOG="$BRC_DIR/count.log" BRC_CEIL="$BRC_CEIL" \
  bash "$BRC_DIR/harness-counted.sh" "$R22MKH_F" "$R22MKH_LEDGER" "$R22MKH_STALE" 2>/dev/null
  printf '\nrc=%s' "$?")"
BRC_SPAWNS="$(/usr/bin/awk 'END { print NR }' "$BRC_DIR/count.log")"
expect_eq "brc-b six thousand acked rows close and the admitted dispatch's own row stays open, the harness finished" \
  "1"$'\n'"w99-impl"$'\n'"rc=0" "$BRC_OUT"
if [ "${BRC_SPAWNS:-0}" -ge 1 ]; then
  ok "brc-b …the shims saw the function's tools (the ceiling below is not vacuous)"
else
  no "brc-b …the shims saw the function's tools (the ceiling below is not vacuous)" "counted 0 spawns"
fi
if [ "${BRC_SPAWNS:-0}" -le "$BRC_CEIL" ]; then
  ok "brc-b …in at most $BRC_CEIL tool spawns, whatever the roster's length"
else
  no "brc-b …in at most $BRC_CEIL tool spawns, whatever the roster's length" \
    "spawned $BRC_SPAWNS before the ceiling stopped it: $(sort "$BRC_DIR/count.log" | uniq -c | tr -s ' \n' ' ')"
fi

# S22c: a finished-but-unstopped agent (status `idle`, never TaskStop'd) is not a writer: a row counts OPEN only when its
# name is present in the fresh answer with status `running`. Presence is still what the STOP GUARD resolves on.
# AMBIGUITY (a name listed twice, exit 2) counts OPEN: spending a slot beats handing one out on an unmade reading.

section "§WHOLE-RUN-ADMITTED — the dispatch wall holds no whole-run rule: regression-run is the one that refuses"
# fails-when: the wall refuses a whole run, or names approve regression-2.
REPO=$(pf_repo rwr1)
write_attestation "$REPO" "$SID_A"
pf_plan "$REPO" "" "$(pf_row T1 4 active 'lib/two.sh')" "$(pf_row T12 5 pending .bionic/docs/record/w99-floor.txt test T1)"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$(as_brief "$REPO" T12 w99-T12 "$PF_FULL_BRIEF")" "w99-T12")"
expect_eq "WA.1 AC-7.3 a whole run with a build row open is ADMITTED by the dispatch wall" "allow" "$GATE_VERDICT"
expect_status "WA.1 …and journalled: one live launch line" "1" "$(roster_rows "$(roster_path "$REPO" "$SID_A")")"
expect_status "WA.1 …recorded launching, then admitted intended, in that order" "launching intended" "$(roster_statuses "$(roster_path "$REPO" "$SID_A")")"
expect_contains "WA.1 …its row holds run.sh (the run a second dispatch follows)" "run.sh" \
  "$(roster_field "$(roster_nth_row "$(roster_path "$REPO" "$SID_A")" 1)" suites_allowed)"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$PF_FULL_BRIEF" "w-wr-again")"
expect_eq "WA.2 AC-7.3 a second whole run on the plan is ADMITTED: no approval is asked" "allow" "$GATE_VERDICT"
expect_absent "WA.2 …and nothing names a second-run approval" "regression-2" "$GATE_ERR"
expect_status "WA.2 …and it is journalled beside the first" "2" "$(roster_rows "$(roster_path "$REPO" "$SID_A")")"

section "§LANDS-ON — a brief's Lands-on is held within its Suites and nothing more"
# A writer bound to a row names its Lands-on suites from its own Suites, not every suite that reads its Files.
lo_gate() {  # <repo tag> <Lands-on line> -> GATE_*, LO_ROW
  REPO=$(make_repo "$1" yes); write_attestation "$REPO" "$SID_A"
  pf_tasks "$REPO" '| T23 | 4 | build | the widget | — | 30 | REQ-1 | a.sh | — |'
  mkdir -p "$REPO/payload/scripts/lib" "$REPO/tests"
  printf 'the widget\n' > "$REPO/payload/scripts/lib/widget.sh"
  printf '#!/bin/bash\nbash "$REPO/payload/scripts/lib/widget.sh"\n' > "$REPO/tests/widget.test.sh"
  printf '#!/bin/bash\ngrep -c widget "$REPO/payload/scripts/lib/widget.sh"\n' > "$REPO/tests/reader.test.sh"
  git -C "$REPO" add payload tests >/dev/null 2>&1 && git -C "$REPO" commit -qm "suites that read the widget" >/dev/null 2>&1
  run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$(as_brief "$REPO" T23 w99-T23 "Canonical-sdlc Step 4, task 4/9 of epic-99 wave-01; build · double · wave.
Your task: implement the widget behind the existing seam.
$2
Expected artifact: .bionic/docs/record/w99-widget.txt
Exit condition: the artifact exists and the paired suite is green.
Expected duration: ~25 minutes.
Progress artifact: .bionic/tmp/w99-widget.progress
Files: payload/scripts/lib/widget.sh
Suites: tests/widget.test.sh")" w99-T23 claude-sonnet-5 "$S5_LIVE_TRANSCRIPT" implementor)"
  LO_ROW=$(roster_nth_row "$(roster_path "$REPO" "$SID_A")" 1)
}
lo_gate lo1 'Lands-on: widget'
expect_eq "LO-1 one suite on Lands-on, within Suites, is admitted though another suite reads the Files" \
  "allow|widget.test.sh" "$GATE_VERDICT|$(roster_field "$LO_ROW" lands_on)"
expect_absent "LO-1b …and nothing asks for the other reader" "reader.test.sh" "$GATE_ERR"

section "§PLACE — the plan's approval and the step a writer is refused at are the run's facts, its log's among them"
REPO=$(make_repo pl1 yes); write_attestation "$REPO" "$SID_A"; PL="$REPO/.bionic/docs/record/wave-01-test/run.log"
printf 'run/v1|ev=step|n=6|at=2026-11-01T00:00:01Z\n' > "$PL"; seal_fixture "$(pf_plan_path "$REPO")" "$PL"; run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
expect_eq "PL.1 a writer on a plan approved nowhere is refused at the step its log holds" "deny|Step: 6 " \
  "$GATE_VERDICT|$(printf '%s\n' "$GATE_OUT$GATE_ERR" | /usr/bin/grep -o 'Step: [0-9]* ' | head -1)"
expect_contains "PL.1b …its detail names the approve verb that records the plan's approval" "session-poker.sh approve plan '<" "$GATE_VERR"
expect_absent "PL.1c …and no state section" "SDLC State" "$GATE_VERR"
printf 'run/v1|ev=approval|key=step3|by=u|said=approved|at=2026-11-01T00:00:02Z\n' >> "$PL"; seal_fixture "$(pf_plan_path "$REPO")" "$PL"; run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
expect_eq "PL.2 …and admitted once its log alone holds the approval" "allow" "$GATE_VERDICT"

section "§WATCH — the wall reads the watch record: a watch alive or rested admits; none, or a dead watcher, refuses"
# hooks/watch.sh keeps `watch-<sid>.state`. Watching over a live process admits, as does a record that rested on purpose;
# watching over a dead process is refused, naming it; no record is refused as never watched, except in the turn that
# engaged the session. The turn end is the platform's `stop_hook_summary` transcript record.
# fails-when: a dispatch is admitted with no watch record in a session that has ended a turn since it engaged, or with a
# record naming a dead watcher; or refused over a live or a rested watch.
wa_record() { printf '%s/.bionic/tmp/watch-%s.state' "$1" "$2"; }
wa_engaged() {  # <repo> <sid> <seconds ago> -> the marker's engagement instant moved back
  local f="$1/.bionic/tmp/engaged-$2.state"
  sed "s/^engaged_at=.*/engaged_at=$(s21_iso "$3")/" "$f" > "$f.t" && cat "$f.t" > "$f" && rm -f "$f.t"
}
wa_tr() {  # <name> <turn end, seconds ago, or -> -> a transcript: a prompt 900s ago, a turn end, a prompt 5s ago
  local p="$SANDBOX/.wa-$1.jsonl"
  { printf '{"type":"user","timestamp":"%s","message":{"role":"user","content":"go"}}\n' "$(s21_iso 900)"
    [ "$2" = - ] || printf '{"type":"system","subtype":"stop_hook_summary","hookCount":2,"preventedContinuation":false,"timestamp":"%s"}\n' "$(s21_iso "$2")"
    printf '{"type":"user","timestamp":"%s","message":{"role":"user","content":"carry on"}}\n' "$(s21_iso 5)"
  } > "$p"
  printf '%s' "$p"
}
wa_gate() {  # <repo> <transcript> -> the gate run on a dispatch carrying that transcript, named for it so no name is in flight
  local n="${2##*/.wa-}"; n="wch-${n%.jsonl}"
  run_gate "$(mk_agent_payload "$SID_A" "$1" "$BRIEF_FULL" "$n" "claude-sonnet-5" "$2" "implementor")"
}
sleep 600 & WA_LIVE=$!
WA_START="$(bash -c '. "$1/alive.sh" && alive_since "$2"' _ "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib" "$WA_LIVE")"
( exit 0 ) & WA_DEAD=$!; wait "$WA_DEAD" 2>/dev/null
expect_nonempty "WA0 the live fixture watcher has a start the alive rule can compare (the extractor works)" "$WA_START"

REPO=$(make_repo wch1 yes); write_attestation "$REPO" "$SID_A"; rm -f "$(wa_record "$REPO" "$SID_A")"
wa_engaged "$REPO" "$SID_A" 600; wa_gate "$REPO" "$(wa_tr ended 300)"
expect_eq "WA1 no watch record, and a turn has ended since the session engaged: refused" "deny" "$GATE_VERDICT"
expect_contains "WA1a …as never watched" "this session was never watched" "$GATE_VERR"
expect_contains "WA1b …naming the watcher a hand can start until the session restarts" "hooks/watch.sh" "$GATE_VERR"
REPO=$(make_repo wch2 yes); write_attestation "$REPO" "$SID_A"; rm -f "$(wa_record "$REPO" "$SID_A")"
wa_engaged "$REPO" "$SID_A" 600; wa_gate "$REPO" "$(wa_tr before 700)"
expect_eq "WA2 no watch record, and the only turn end came before the session engaged (the engaging turn): admitted" \
  "allow" "$GATE_VERDICT"
expect_contains "WA2a …saying this turn's end starts the watch" "this turn's end starts the first watch" "$GATE_ERR"
wa_gate "$REPO" "$SANDBOX/.wa-absent.jsonl"
expect_eq "WA2b …and refused when no transcript can say the turn has not ended" "deny" "$GATE_VERDICT"

REPO=$(make_repo wch3 yes); write_attestation "$REPO" "$SID_A"
printf 'state=watching\npid=%s\nstart=%s\nat=%s\n' "$WA_DEAD" "$WA_START" "$(s21_iso 60)" > "$(wa_record "$REPO" "$SID_A")"
wa_gate "$REPO" "$(wa_tr dead 300)"
expect_eq "WA3 a record that says watching over a dead process: refused" "deny" "$GATE_VERDICT"
expect_contains "WA3a …as stopped" "the watch stopped without a word" "$GATE_VERR"
expect_contains "WA3b …naming the watcher that died" "pid $WA_DEAD" "$GATE_VERR"
printf 'state=watching\npid=%s\nstart=%s\nat=%s\n' "$WA_LIVE" "$WA_START" "$(s21_iso 60)" > "$(wa_record "$REPO" "$SID_A")"
wa_gate "$REPO" "$(wa_tr live 300)"
expect_eq "WA4 the same record over a live watcher: admitted" "allow" "$GATE_VERDICT"
expect_absent "WA4a …with no word about the watch" "watch" "$GATE_VERR"

for WA_WHY in person woke limit refused cleared; do
  printf 'state=resting\nwhy=%s\nat=%s\n' "$WA_WHY" "$(s21_iso 60)" > "$(wa_record "$REPO" "$SID_A")"
  wa_gate "$REPO" "$(wa_tr "rest-$WA_WHY" 300)"; WA_REST="${WA_REST:-}${WA_WHY}=${GATE_VERDICT} "
done
expect_eq "WA5 a watch that rested on purpose admits, whatever it rested for (AC-10.3: the person's reply needs no hand act)" \
  "person=allow woke=allow limit=allow refused=allow cleared=allow " "$WA_REST"

REPO=$(make_repo wch6 yes); write_attestation "$REPO" "$SID_A"; rm -f "$(wa_record "$REPO" "$SID_A")"
p="$REPO/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md"
sed "s/^scale: wave$/scale: task/" "$p" > "$p.tmp" && mv "$p.tmp" "$p"
seal_fixture "$p" "$REPO/.bionic/docs/record/wave-01-test/run.log"
wa_engaged "$REPO" "$SID_A" 600; wa_gate "$REPO" "$(wa_tr task 300)"
expect_absent "WA6 a scale with no Patrol owes no watch: a task-scale dispatch is not refused for one" \
  "was never watched" "$GATE_VERR"
kill "$WA_LIVE" 2>/dev/null

section "§WORDS — every refusal of the wall is said by key from lib/dispatch.sh, in the words the wall gave"
WORDS_GOT="$(bash -c '. "$1/refuse.sh" && . "$1/dispatch.sh" || exit 3
w() { local k="$1" rc=0; shift; dispatch_say "$k" "$@" || rc=$?; printf "%s|%s (%s)|%s\n" "$k" "$DISPATCH_FACT" "$DISPATCH_FIX" "$rc"; }
w deadline 22 /r; w attest-none "bash /h/p.sh"; w attest-failed out "bash /h/p.sh"; w plan-unreadable /p.md
w watch-never /h /r; w watch-stopped 4242 /w
w reviewer-retired bionic:reviewer; w facts-unread w /p.md; w fill-missing w /p.md /lib "a b"; w unapproved w /p.md 3 "a b"
w unbound w adv "a b"; w name-ambiguous x-T1 "$(printf "T1\nA-T1")" /p.md; w approval-waits T9 release w-T9 /p.md /h
w approval-unread T9 release w-T9 /p.md; w waits-unread T9 w-T9 /p.md; w nested-writer w id ch ty "a b"; w worktree /c /t /m
w budget 3 3 4 "" /h/ss.sh "writers=3 source=user" /p.md person wave /h; w in-flight w-1 intended
w deliverable-outside /x /x /r; w proto-row T1; w proto-tree w-1 t /r/t none "" /s.sh; w proto-path a.sh /rec "" "$(printf "a.sh\ttracked")"
w no-deliverable; w no-suites; w row-unknown T99 /p.md; w row-mismatch T2 T1 w-T1 /p.md; w lands-none a.sh why a.sh
w live-writer T1 w-2 abcdef123456 w-1 /t abcdef123456
for b in unreadable unnamed outside absent unrendered unsummed unsummable edited other-name other-row slot; do w brief-$b w-T1 T1 "" /h T2 x; done
w roster-link /r; w row-unbuilt /r; w roster-unwritable /r denied /s; w no-such-key a
printf "detail|%s\n" "$(dispatch_say deadline 22 "" && printf "%s" "$DISPATCH_DETAIL" | head -4 | tail -1)"' _ "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib")"
expect_eq "W.1 each key says the fact and fix the wall gave, and an unknown key answers 2 with no words" "deadline|the wall ran out of time (dispatch again)|0
attest-none|this repo has no environment attestation (run the preflight probe)|0
attest-failed|the environment check ran and did not pass (fix what the probe named)|0
plan-unreadable|the bound plan cannot be read (restore read access to the plan)|0
watch-never|this session was never watched (restart claude, or start the watcher)|0
watch-stopped|the watch stopped without a word (end this turn; it starts another)|0
reviewer-retired|bionic:reviewer is retired (1.14.0) (dispatch bionic:critic)|0
facts-unread|the run's facts could not be read (dispatch again)|0
fill-missing|the approval check lib/fill.sh cannot be loaded (reinstall the plugin)|0
unapproved|the plan this writer builds is unapproved (get the Step-3 plan approved)|0
unbound|this session is bound to no run (bind it, or write its plan)|0
name-ambiguous|the name matches rows T1, A-T1 (add Row: <id>)|0
approval-waits|row T9 waits for approval:release (record it with the approve verb)|0
approval-unread|the run's facts could not be read (dispatch again)|0
waits-unread|row T9's waits could not be read (dispatch again)|0
nested-writer|a subagent may launch only read-only roles (ask the orchestrator)|0
worktree|this dispatch came from a worktree (dispatch from the main checkout)|0
budget|this passes the run's writer budget (land or stand down a row)|0
in-flight|that name is in flight (use the FILL line's name)|0
deliverable-outside|the deliverable is outside this repository (name a path inside the repo)|0
proto-row|a prototype owns no plan row; it names Row: T1 (drop Row:)|0
proto-tree|throwaway tree not made for w-1 (spawn it for this agent)|0
proto-path|prototype path a.sh is tracked (drop it from Files:)|0
no-deliverable|this brief names no deliverable (add an Expected artifact: line)|0
no-suites|this brief declares no Files: and no Suites: (declare Suites:)|0
row-unknown|Row: T99 names no plan row (name a ## Tasks row id)|0
row-mismatch|Row: T2 is not the name's row T1 (rename or drop Row:)|0
lands-none|Lands-on: none, not prose: a.sh (add suites or prose:)|0
live-writer|row T1 has a live writer w-2 (session abcdef12) (stop it or ack it)|0
brief-unreadable|the brief check lib/brief.sh cannot be loaded (reinstall the plugin)|0
brief-unnamed|the prompt names no brief file of row T1 (run the brief verb)|0
brief-outside|the brief file is outside this project (run the brief verb)|0
brief-absent|the brief file the prompt names is not there (run the brief verb)|0
brief-unrendered|the brief file carries no render mark (run the brief verb)|0
brief-unsummed|the brief file's mark carries no sum (run the brief verb)|0
brief-unsummable|the brief file's sum cannot be taken (install shasum or sha256sum)|0
brief-edited|the brief file was edited after its render (run the brief verb)|0
brief-other-name|the brief file is for x, not this name (run the brief verb)|0
brief-other-row|the brief file is row T2's, not row T1's (run the brief verb)|0
brief-slot|the brief file has a slot left for the orchestrator (fill the row, render again)|0
roster-link|the roster path is a symbolic link (remove the link)|0
row-unbuilt|the launch row did not build (run /bionic:doctor)|0
roster-unwritable|the roster cannot be written (make it writable)|0
no-such-key| ()|2
detail|Roster:  (not reached)" "$WORDS_GOT"

w2_repo() { REPO=$(make_repo "$1" yes); write_attestation "$REPO" "$SID_A"; PL="$REPO/.bionic/docs/record/wave-01-test/run.log"
  pf_tasks "$REPO" '| T8 | 8 | integrate | the merge | — | 20 | REQ-1 | — | — |' '| T9 | 7 | doc | the release | approval:release | 20 | REQ-1 | CHANGELOG.md | — |'
  W2_I8="$(mk_agent_payload "$SID_A" "$REPO" "$(as_brief "$REPO" T8 w-T8 "$BRIEF_FULL")" w-T8)"; }
w2_repo wa1; W2_PAY="$(mk_agent_payload "$SID_A" "$REPO" "$(as_brief "$REPO" T9 w-T9 "$BRIEF_FULL")" w-T9)"; run_gate "$W2_PAY"
expect_eq "W.2a a row whose deps cell waits on approval:release is refused while no approval stands" "deny" "$GATE_VERDICT"
run_gate "$W2_I8"; W2_V="$GATE_VERDICT $(printf '%s\n' "$GATE_ERR" | grep -o 'row T8 waits for approval:release' | head -1)"
printf 'run/v1|ev=approval|key=release|by=u|said=approved|at=2026-11-01T00:00:02Z\n' >> "$PL"; seal_fixture "$(pf_plan_path "$REPO")" "$PL"; run_gate "$W2_PAY"
expect_eq "W.2 a row whose deps cell waits on approval:release is admitted on an approval its log alone holds" "allow" "$GATE_VERDICT"
run_gate "$W2_I8"; W2_V="$W2_V|$GATE_VERDICT"; w2_repo wa2; printf 'run/v1|ev=drop|row=T9|why=w|at=2026-11-01T00:00:02Z\n' >> "$PL"; seal_fixture "$(pf_plan_path "$REPO")" "$PL"
run_gate "$W2_I8"; expect_eq "W.3 an integrate row waits for the release's approval: refused, admitted on it, admitted when the release row is dropped" \
  "deny row T8 waits for approval:release|allow|allow" "$W2_V|$GATE_VERDICT"

section "S13 — the suite budget: the brief's own set, one alphabet"
# `brief.sh` records the brief's `Suites:` tokens as basenames and `walls.sh` enforces them; the seam is the one
# contract reader driven over every spelling a brief uses.
S13_CMDCLASS="$BIONIC_HOOKS_DIR/../payload/scripts/lib/cmd-class.sh"
[ -r "$S13_CMDCLASS" ] || S13_CMDCLASS="$BIONIC_HOOKS_DIR/../scripts/lib/cmd-class.sh"
# The contract's one reader: the dispatch wall, `amend` and `task-add` all record the set `brief_contract` reads.
S13_HOOK="$BIONIC_HOOKS_DIR/../payload/scripts/lib/brief.sh"
[ -r "$S13_HOOK" ] || S13_HOOK="$BIONIC_HOOKS_DIR/../scripts/lib/brief.sh"
expect_eq "S13.2 the library this section reads is present" "yes" \
  "$([ -r "$S13_HOOK" ] && echo yes || echo no)"

# §S13.2: the set the row records is the brief's tokens (path-relative, `./`-prefixed, absolute), once each, as
# basenames.
s13_set() {  # <Suites: span> -> the suites= value the reader records
  bash -c '. "$1" || exit 9; brief_field "$(brief_contract "Suites: $2")" suites' _ "$S13_HOOK" "$1" 2>/dev/null
}
S13_GOT="$(s13_set "tests/cmd-class.test.sh, ./tests/walls.test.sh, $BIONIC_SCRIPTS_DIR/tests/brief-x.test.sh, tests/cmd-class.test.sh")"
expect_eq "S13.2 the recorded set is the brief's tokens as basenames, once each" \
  "cmd-class.test.sh walls.test.sh brief-x.test.sh" "$S13_GOT"
S13_SET="$S13_GOT"
expect_eq "S13.2 …carrying no path, no tab and no duplicate" "0" \
  "$(printf '%s\n' "$S13_SET" | tr ' ' '\n' | awk '/\// || /\t/ { n++ } END { print n + 0 }')"
# A different Suites: line lands a different set, so the row above is the brief's answer and not a constant.
expect_eq "S13.2 …and a different Suites: line records a different set" \
  "gamma.test.sh" "$(s13_set "tests/gamma.test.sh")"

# §S13.3: every basename the reader recorded must be one `cmd_suite_claims` produces from the command a writer would
# type.
S13_TARGETS_OK=0
for _s13_b in $S13_SET; do
  _s13_got=$(bash -c '
    set -uo pipefail
    . "$1" || exit 1
    cmd_suite_claims "bash tests/$2" | cut -f2
  ' _ "$S13_CMDCLASS" "$_s13_b" 2>/dev/null)
  [ "$_s13_got" = "$_s13_b" ] || S13_TARGETS_OK=$((S13_TARGETS_OK + 1))
done
expect_eq "S13.3 every recorded basename round-trips through cmd_suite_claims" "0" "$S13_TARGETS_OK"
# The loop really ran over a non-empty set.
expect_eq "S13.3 …over a set with something in it" "0" \
  "$([ -n "$S13_SET" ] && echo 0 || echo 1)"

section "S13b — one run normaliser on both sides of the row (wave-20 T4; REQ-7, D7)"
# `re_executes=` is written by `brief_contract` and compared by the budget arm to the run the claim reader built
# (cmd-class.sh LAST_RUN); the two must spell one run one way across every redirected form. Only brief.sh is sourced,
# which proves it loads cmd-class.sh itself.
s13b_lift_runs() {  # <brief text> -> the re_executes= value the reader records
  bash -c '. "$1" || exit 1; brief_contract "$2" | sed -n "s/^re_executes=//p"' \
    _ "$S13_HOOK" "$1" 2>&1
}
s13b_claim_run() {  # <command> -> the first claim's run column
  bash -c '. "$1" || exit 1; cmd_suite_claims "$2" | awk -F"\t" "NR == 1 { print \$3 }"' \
    _ "$S13_CMDCLASS" "$1" 2>&1
}
S13B_BT='`'
S13B_RUN="npx jest --testPathPatterns 'x'"
S13B_STORED=$(s13b_lift_runs "Re-executes: ${S13B_BT}npx    jest  --testPathPatterns 'x'${S13B_BT}")
expect_eq "S13b the lift stores the declared run, collapsed, marks kept (non-vacuity)" \
  "${S13B_BT}${S13B_RUN}${S13B_BT}" "$S13B_STORED"
for _sp in "2>&1" "> /tmp/s13b.log 2>&1" "&> /tmp/s13b.log" "2>&1 | tee /tmp/s13b.log" "|& tee /tmp/s13b.log" "|| true"; do
  expect_eq "S13b the claim of the run redirected [$_sp] is the run the lift stored" \
    "$S13B_STORED" "${S13B_BT}$(s13b_claim_run "$S13B_RUN $_sp")${S13B_BT}"
done
# A different run, however redirected, is a different stored value.
expect_ne "S13b …and a narrower run redirected the same way is NOT the stored one" \
  "$S13B_STORED" "${S13B_BT}$(s13b_claim_run 'npx jest 2>&1 | tee /tmp/s13b.log')${S13B_BT}"

finish
