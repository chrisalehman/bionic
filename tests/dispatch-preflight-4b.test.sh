#!/bin/bash
# Tests for hooks/dispatch-preflight.sh — THE START GATE. One shard of four, in two parts: part 2 of 2, §LANDS-ON … §RECORDER.
#
# The suite's header (what it governs, how it stays hermetic) is in tests/dispatch-preflight.test.sh; the
# fixtures and their fidelity notes are in tests/dispatch-preflight.prelude.sh; what the two parts of this shard
# share, and why it is two, is in tests/dispatch-preflight-4.prelude.sh.
#
# Usage: bash tests/run.sh --only dispatch-preflight-4b.test.sh


set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/dispatch-preflight.prelude.sh"

. "$(dirname "$0")/dispatch-preflight-4.prelude.sh"


section "§LANDS-ON — a writer binding a row names the suites it lands on (wave-28 T7; REQ-1 AC-1.4, D4)"
#
# A brief carries `Lands-on: <suite>[, <suite>]` or `Lands-on: none <reason>` on a line of its own.
# The wall writes it on the launch row as `lands_on=`, a bare suite as `<name>.test.sh` and a path-qualified
# one at its declared path (wave-34 T27; the spelling lib/line.sh `_line_suites` decodes, so ready runs
# that file). The plan verb renders the line from the row, so the wall records it as the one reader reads
# it and judges no shape of it. FIXTURES: adv_brief's writer contract (Suites: tests/widget.test.sh), on
# make_repo's approved, bound plan with a `## Tasks` table holding T23 and A2. SYNTHESIZED.
# fails-when: a well-formed line is refused or not written in the one spelling; an unbound writer is refused.
t7_gate() {  # <repo tag> <body lines> [<name>] [<subagent_type>] [<brief>] -> GATE_*, T7_ROW
  REPO=$(make_repo "$1" yes); write_attestation "$REPO" "$SID_A"
  pf_tasks "$REPO" '| T23 | 4 | build | the widget | — | 30 | REQ-1 | a.sh | — |' '| A2 | 4 | build | another | — | 30 | REQ-1 | b.sh | — |'
  run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$(as_brief "$REPO" - "${3:-w99-T23}" "${5:-$(adv_brief "$2")}")" "${3:-w99-T23}" claude-sonnet-5 "$S5_LIVE_TRANSCRIPT" "${4:-implementor}")"
  T7_ROW=$(roster_nth_row "$(roster_path "$REPO" "$SID_A")" 1)
}
t7_first() { printf '%s\n' "$GATE_ERR" | grep -m1 'bionic: dispatch refused'; }
t7_cols_ok() { [ "$(bionic_cols "$(t7_first)")" -le 100 ] && echo ok || echo "wide:$(bionic_cols "$(t7_first)")"; }

t7_gate lo2 'Lands-on: widget'
expect_eq "LO2 Lands-on: widget, a suite of the row's set named bare, is admitted" "allow" "$GATE_VERDICT"
expect_eq "LO2b …the row carries lands_on=widget.test.sh, the one spelling" "widget.test.sh" "$(roster_field "$T7_ROW" lands_on)"
t7_gate lo2t 'Lands-on: tests/widget.test.sh  # the suite this row lands on'
expect_eq "LO2t Lands-on: tests/widget.test.sh with a trailing comment is admitted, written at its declared path" \
  "allow|tests/widget.test.sh" "$GATE_VERDICT|$(roster_field "$T7_ROW" lands_on)"
# A path-qualified suite is in the row's set by its file name (Suites: records suites so), and the row keeps
# the path, so ready runs that file and no other of its name. fails-when: the path is refused as outside
# Suites:, or the row carries the file name alone.
t7_gate lo2p 'Lands-on: scripts/deploy/__tests__/widget.test.sh'
expect_eq "LO2p Lands-on: scripts/deploy/__tests__/widget.test.sh, in Suites: by its file name, is admitted, written at its path" \
  "allow|scripts/deploy/__tests__/widget.test.sh" "$GATE_VERDICT|$(roster_field "$T7_ROW" lands_on)"
t7_gate lo5 '' '' '' "$(adv_brief 'Lands-on: none — the row edits only prose no suite reads' | sed 's#^Files: .*#Files: .bionic/docs/record/w99-widget.txt#')"  # prose-only Files: the none a non-prose path is refused is dispatch-preflight-5 §LANDS-NONE
expect_eq "LO5 Lands-on: none with a reason is admitted, the row carrying lands_on=none" \
  "allow|none" "$GATE_VERDICT|$(roster_field "$T7_ROW" lands_on)"

t7_gate lo6 'Scope constraint: touch only payload/scripts/lib/widget.sh.' w99-misc
expect_eq "LO6 an unbound writer (w99-misc is no row's name, no Row: label) with no Lands-on: is admitted" "allow" "$GATE_VERDICT"
expect_contains "LO6b …its row is written (the extractor reads a real row)" "status=intended" "$T7_ROW"
expect_absent "LO6c …with no lands_on= on it" "lands_on=" "$T7_ROW"
t7_gate lo7 'Scope constraint: read only.' w99-T23 bionic:researcher \
  "$(adv_brief 'Scope constraint: read only.' | sed '/^Files:/d; s#^Suites: .*#Suites: none#')"
expect_eq "LO7 a read-only role bound to T23 by its name, with no Lands-on:, is admitted" "allow" "$GATE_VERDICT"
expect_contains "LO7b …its row is written" "subagent_type=bionic:researcher" "$T7_ROW"


section "§ROW-LABEL — Row: binds the dispatch to a row of the plan, and a Row: the name contradicts is refused (wave-28 T7, T55; REQ-3 AC-3.4, D17)"
# `Row: <id>` on a line of its own is written on the launch row as `row=<id>`; the launch record,
# the fill and the stop wall read it before the name match (tests/session-poker.test.sh §ROW-LABEL,
# tests/stop.test.sh §LAUNCHED). A Row: naming no row of the bound plan is refused.
# fails-when: the label is not written, a row the plan lacks is admitted, or a fenced example binds.
t7_gate rl1 'Row: T23
Lands-on: widget' w-misc
expect_eq "RL1 an agent named w-misc (no row's name) briefed Row: T23 with its Lands-on: is admitted" "allow" "$GATE_VERDICT"
expect_eq "RL1b …the row carries row=T23" "T23" "$(roster_field "$T7_ROW" row)"
expect_eq "RL1c …and lands_on=widget.test.sh" "widget.test.sh" "$(roster_field "$T7_ROW" lands_on)"
t7_gate rl2 'Row: T99
Lands-on: widget' w-A2
expect_eq "RL2 Row: T99, no row of the bound plan, is refused" "deny" "$GATE_VERDICT"
expect_contains "RL2b …the line names the label" "Row: T99 names no plan row" "$(t7_first)"
expect_eq "RL2c …its first line at most 100 columns" "ok" "$(t7_cols_ok)"
expect_contains "RL2d …the detail names the plan" "wave-01-test.plan.md" "$GATE_VERR"
t7_gate rl3 'Lands-on: widget'
expect_contains "RL3 a brief with no Row: is admitted and its row written" "status=intended" "$T7_ROW"
expect_absent "RL3b …with no row= on it" "|row=" "$T7_ROW"
t7_gate rl4 'An example of the label, never read:
```
Row: T23
```' w-misc
expect_eq "RL4 a Row: inside a fenced block is an example: the unbound writer is admitted" "allow" "$GATE_VERDICT"
expect_contains "RL4b …its row is written" "status=intended" "$T7_ROW"
expect_absent "RL4c …with no row= on it" "|row=" "$T7_ROW"


section "§ONE-ROW — a dispatch is bound to ONE row, whichever arm asks (wave-28 T55; REQ-1 AC-1.1, AC-1.3, D4)"
# T7 made `Row:` bind the launch record, the fill, the stop wall and the landing; the approval arm and
# the full-run floor still found the row by the agent's NAME. The wall now answers "whose dispatch is
# this" in one place (`dp_row_reader`): the brief's `Row:` when it carries one, else the row the name
# matches, and every arm reads that id. A `Row:` naming a row other than the one the name matches is
# refused; a name that matches no row with a `Row:` that names one is T7's design and stays admitted.
# FIXTURES: make_repo's approved plan with T1, T2 and T9 (T9 waits on approval:release, never recorded).
# P1-P3 are the reader's probe (w28-T24-r26 probe-dp.log). SYNTHESIZED.
# fails-when: a Row:-bound dispatch under a name that matches no row, or another row, passes the
# approval arm; the full-run floor reads the name when the brief carries Row:; the mismatch is
# admitted or its line is over 100 columns; a name that matches nothing is refused for its Row:.
t55_gate() {  # <tag> <name> <body lines> [<extra row ids, space-separated>] -> GATE_*, T7_ROW
  local _x _ids=""
  REPO=$(make_repo "$1" yes); write_attestation "$REPO" "$SID_A"
  local _r
  for _x in ${4:-}; do
    _r="—"; case "$_x" in *=*) _r="${_x#*=}"; _x="${_x%%=*}" ;; esac   # `<id>=<deps>` gives the row a deps cell
    _ids="${_ids}| ${_x} | 4 | build | long | ${_r} | 30 | REQ-1 | c.sh | — |
"; done
  pf_tasks "$REPO" '| T1 | 4 | build | the widget | — | 30 | REQ-1 | a.sh | — |' '| T2 | 4 | build | another | — | 30 | REQ-1 | b.sh | — |' \
    '| T9 | 7 | doc | the release | approval:release | 20 | REQ-1 | CHANGELOG.md | — |' ${_ids:+"${_ids%$'\n'}"}
  run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$(as_brief "$REPO" - "$2" "$(adv_brief "$3")")" "$2" claude-sonnet-5 "$S5_LIVE_TRANSCRIPT" implementor)"
  T7_ROW=$(roster_nth_row "$(roster_path "$REPO" "$SID_A")" 1)   # the live launch line, bookkeeping filtered out
  # RECORD FIRST: the launch is recorded `launching` before the row/approval arms judge it (hooks/dispatch-preflight.sh
  # THE RECORD), so an admitted call reads `launching intended` here and a refused one `launching refused` — never a
  # launching line left open. T7_ROW above stays empty on a refusal.
  T7_STAT=$(roster_statuses "$(roster_path "$REPO" "$SID_A")")
  T7_CLOSED=$(roster_refusal_closed "$(roster_path "$REPO" "$SID_A")")
}
OR_WAIT="row T9 waits for approval:release"

t55_gate or1 w-T9 'Lands-on: widget'
expect_eq "OR1 (P1) an agent named w-T9, no Row:, is refused: its row waits for the release's approval" "deny" "$GATE_VERDICT"
expect_contains "OR1b …the line names the row and the approval" "$OR_WAIT" "$(t7_first)"
expect_contains "OR1c …its detail names the approve verb that records it" "session-poker.sh approve release '<" "$GATE_VERR"
expect_absent "OR1d …and no state section, which a page at 15 never holds" "SDLC State" "$GATE_VERR"
t55_gate or2 w-release 'Row: T9
Lands-on: widget'
expect_eq "OR2 (P2) an agent named w-release (no row's name) briefed Row: T9 is refused by the approval arm" "deny" "$GATE_VERDICT"
expect_contains "OR2b …the line names the row the label bound and the approval" "$OR_WAIT" "$(t7_first)"
expect_eq "OR2c …no live row, and the launch is recorded then closed: launching and refused both stand" "|closed" "$T7_ROW|$T7_CLOSED"
t55_gate or3 w-T1 'Row: T9
Lands-on: widget'
expect_eq "OR3 (P3) an agent named w-T1 briefed Row: T9 is refused" "deny" "$GATE_VERDICT"
expect_contains "OR3b …the approval wait is on the wire" "$OR_WAIT" "$GATE_ERR"
expect_eq "OR3d …no live row, launching then refused both stand" "|closed" "$T7_ROW|$T7_CLOSED"

t55_gate or4 w-T1 'Row: T2
Lands-on: widget'
expect_eq "OR4 a name that matches T1 briefed Row: T2 (a row waiting on nothing) is refused" "deny" "$GATE_VERDICT"
expect_eq "OR4c …its first line at most 100 columns" "ok" "$(t7_cols_ok)"
expect_contains "OR4d …the detail names both rows and the plan" "wave-01-test.plan.md" "$GATE_VERR"
expect_eq "OR4e …no live row, launching then refused both stand" "|closed" "$T7_ROW|$T7_CLOSED"
OR_LA="a-row-id-of-forty-characters-long-000001"; OR_LB="b-row-id-of-forty-characters-long-000002"
t55_gate or4w "w-${OR_LB}" "Row: ${OR_LA}
Lands-on: widget" "$OR_LA $OR_LB"
expect_eq "OR4f the widest case, two forty-character row ids, is refused for the mismatch" "deny" "$GATE_VERDICT"
expect_eq "OR4h …and that line is at most 100 columns" "ok" "$(t7_cols_ok)"

t55_gate or5 w-misc 'Row: T2
Lands-on: widget'
expect_eq "OR5 a name that matches no row briefed Row: T2 is admitted (T7's design)" "allow" "$GATE_VERDICT"
expect_eq "OR5b …the row carries row=T2" "T2" "$(roster_field "$T7_ROW" row)"
expect_eq "OR5c …recorded launching, then admitted intended, in that order" "launching intended" "$T7_STAT"
t55_gate or6 w-T2 'Row: T2
Lands-on: widget'
expect_eq "OR6 a name that matches T2 briefed Row: T2 is admitted" "allow" "$GATE_VERDICT"
expect_eq "OR6b …the row carries row=T2" "T2" "$(roster_field "$T7_ROW" row)"
t55_gate or7 w-T9 'Row: T9
Lands-on: widget'
expect_eq "OR7 a name and a Row: that agree on T9 are held by T9's approval alike" "deny" "$GATE_VERDICT"
expect_contains "OR7b …naming the wait" "$OR_WAIT" "$(t7_first)"
t55_gate or8 w-release 'Row: T99
Lands-on: widget'
expect_contains "OR8 a Row: naming no plan row is still the one refusal, never a mismatch beside it" \
  "Row: T99 names no plan row" "$(t7_first)"
expect_absent "OR8b …and no mismatch line rides with it" "is not the name's row" "$GATE_ERR"

# THE MUTATION ARM: the reader returning the name's row alone. The shipped reader denies P2; a doctored
# copy of the hook whose reader ignores Row: admits it, so the row above can fail.
OR_ROOT=$(mktemp -d "${TMPDIR:-/tmp}/t55-reader.XXXXXX")
OR_HOOKS=$(s21_plant "$OR_ROOT")
sed 's/^  DP_BOUND_ROW="${DP_ROW:-$DP_NAME_ROW}"$/  DP_BOUND_ROW="$DP_NAME_ROW"/' "$GATE" > "$OR_HOOKS/dispatch-preflight.sh"
OR_SAVED_GATE="$GATE"; GATE="$OR_HOOKS/dispatch-preflight.sh"
t55_gate or10 w-release 'Row: T9
Lands-on: widget'
expect_eq "OR10b with the reader returning the name's row alone, P2 is ADMITTED (the row above is red on it)" \
  "allow" "$GATE_VERDICT"
sed 's/DP_AW_NAMES="$(units_approval_names /DP_AW_NAMES="$(false /' "$OR_SAVED_GATE" > "$GATE"; t55_gate or11 w-T2 'Row: T2
Lands-on: widget'
expect_eq "OR11 a reader that fails refuses a row waiting on nothing by name, leaving no live row but the launching and refused lines both" \
  "deny|row T2's waits could not be read (dispatch again)||closed" "$GATE_VERDICT|$(t7_first | sed 's/^bionic: dispatch refused — //')|$T7_ROW|$T7_CLOSED"
GATE="$OR_SAVED_GATE"; rm -rf "$OR_ROOT"

# AN NAME THAT MATCHES MORE THAN ONE ROW, WITH NO Row:, IS REFUSED. The reader
# bound the first match and the approval arm judged only it, so a second match that waits for approval
# was carried past (the pass-31 probe: `x-A-T1` against rows T1 and A-T1). The launch record already
# records nothing for such a name; the wall now says the same. A `Row:` resolves it (T55's mismatch arm
# still judges a label outside the matches); a name that matches one row or none is as T55 built it.
# FIXTURES: rows T1, T2, T9 and A-T1 (A-T1 waits on approval:release); `x-A-T1` matches T1 and A-T1, in
# plan order. SYNTHESIZED from the probe. fails-when: the ambiguous name is admitted, its line names
# no row or is over 100 columns, or a Row: on it is not bound and judged.
AN_ROWS="A-T1=approval:release"
t55_gate an1 x-A-T1 'Lands-on: widget' "$AN_ROWS"
expect_eq "AN1 (the probe) a name that matches T1 and A-T1, no Row:, is refused" "deny" "$GATE_VERDICT"
expect_eq "AN1c …its first line at most 100 columns" "ok" "$(t7_cols_ok)"
expect_contains "AN1d …the detail names the dispatch's name and the plan" "x-A-T1" "$GATE_VERR"
expect_eq "AN1e …no live row, launching then refused both stand" "|closed" "$T7_ROW|$T7_CLOSED"
expect_absent "AN1f …and no approval wait rides with it: the first match is judged by nothing" "waits for approval" "$GATE_VERR"
t55_gate an2 x-A-T1 'Row: A-T1
Lands-on: widget' "$AN_ROWS"
expect_eq "AN2 the same name briefed Row: A-T1 is bound to A-T1 and refused by the approval arm" "deny" "$GATE_VERDICT"
expect_contains "AN2b …the line names A-T1's wait" "row A-T1 waits for approval:release" "$(t7_first)"
expect_contains "AN2c …the detail names the row" "row A-T1 of" "$GATE_VERR"
expect_absent "AN2d …and no ambiguity line rides with it" "matches rows" "$GATE_ERR$GATE_VERR"
t55_gate an3 x-A-T1 'Row: T1
Lands-on: widget' "$AN_ROWS"
expect_eq "AN3 the same name briefed Row: T1 is admitted" "allow" "$GATE_VERDICT"
expect_eq "AN3b …the row carries row=T1" "T1" "$(roster_field "$T7_ROW" row)"
t55_gate an4 w-T9 'Lands-on: widget' "$AN_ROWS"
expect_eq "AN4 a name that matches exactly one row (T9) is bound to it, as before: refused for its wait" "deny" "$GATE_VERDICT"
expect_contains "AN4b …by T9's wait" "$OR_WAIT" "$(t7_first)"
expect_contains "AN4c …the detail names the row" "row T9 of" "$GATE_VERR"
expect_absent "AN4d …with no ambiguity line" "matches rows" "$GATE_ERR$GATE_VERR"
t55_gate an5 w-misc 'Row: T2
Lands-on: widget' "$AN_ROWS"
expect_eq "AN5 a name that matches no row briefed Row: T2 is still admitted (OR5 stands)" "allow" "$GATE_VERDICT"
t55_gate an6 w-T2 'Lands-on: widget' "$AN_ROWS"
expect_eq "AN6 a name that matches exactly one row (T2), no Row:, is admitted" "allow" "$GATE_VERDICT"
expect_eq "AN6b …and its row is written" "intended" "$(roster_field "$T7_ROW" status)"
AN_LX="a-row-id-of-forty-characters-long-0001"; AN_LY="b-row-${AN_LX}"
t55_gate an7 "w-${AN_LY}" 'Lands-on: widget' "$AN_LX $AN_LY"
expect_eq "AN7 the widest case, two long row ids one behind the other's name, is refused" "deny" "$GATE_VERDICT"
expect_eq "AN7c …and that line is at most 100 columns" "ok" "$(t7_cols_ok)"

# THE MUTATION ARM: the ambiguity check removed, so the first match is bound as before. The shipped
# reader refuses AN1; a doctored copy of the hook admits it, so the row above can fail.
AN_ROOT=$(mktemp -d "${TMPDIR:-/tmp}/t58-reader.XXXXXX")
AN_HOOKS=$(s21_plant "$AN_ROOT")
sed 's/^  if \[ -z "\$DP_ROW" \] \&\& \[ -n "\$DP_NAME_AMBIG" \]; then$/  if false; then/' "$GATE" > "$AN_HOOKS/dispatch-preflight.sh"
AN_SAVED_GATE="$GATE"; GATE="$AN_HOOKS/dispatch-preflight.sh"
t55_gate an8 x-A-T1 'Lands-on: widget' "$AN_ROWS"
expect_eq "AN8b with the check removed, the ambiguous name is ADMITTED on its first match (AN1 is red on it)" \
  "allow" "$GATE_VERDICT"
expect_eq "AN8c …and its row is written, bound to the first match" "intended" "$(roster_field "$T7_ROW" status)"
GATE="$AN_SAVED_GATE"; rm -rf "$AN_ROOT"


section "§BARE — a bare file name with an extension is a deliverable (wave-28 T7; REQ-15 AC-15.1, D32)"
# The deliverable span takes a name `files_entry` calls a path, as a Files: item is read: a name with
# an extension on a stem holding a letter. A word of prose is not one. The writer here binds no row.
# fails-when: `Expected artifact: notes.md` is refused, or a span of prose names a deliverable.
t7_bare() { adv_brief 'Scope constraint: touch only payload/scripts/lib/widget.sh.' | sed "s#^Expected artifact: .*#Expected artifact: $1#"; }
t7_gate bare1 '' w99-bare implementor "$(t7_bare 'notes.md')"
expect_eq "BARE1 Expected artifact: notes.md is admitted" "allow" "$GATE_VERDICT"
expect_eq "BARE1b …the row's deliverable is notes.md" "notes.md" "$(roster_field "$T7_ROW" deliverable)"
t7_gate bare2 '' w99-bare implementor "$(t7_bare 'a written report of the findings.')"
expect_eq "BARE2 a span of prose with no file name is refused" "deny" "$GATE_VERDICT"
expect_contains "BARE2b …it still names no deliverable" "this brief names no deliverable" "$(t7_first)"
t7_gate bare3 '' w99-bare implementor "$(t7_bare 'version 1.12.0 of the notes')"
expect_contains "BARE3 a version number is no file name: still no deliverable" "this brief names no deliverable" "$(t7_first)"

section "§RET — the structure reader is retired: a brief naming bionic:reviewer is refused, and says where structure went (wave-30 T20; REQ-1 AC-1.6, D2)"
# fails-when: the wall admits `subagent_type: bionic:reviewer` at either level or with no bound plan,
# the refusal does not name the retirement and the role that holds `structure`, or its first line is
# wider than 100 columns. Each refusal is read beside the critic admitted on the same plan, so a wall
# that refuses everything cannot pass.
# One dispatch per call, on a fresh repository whose plan carries the rigor (and the scale) given;
# a line is measured in columns, as the refusal library measures it.
RV_N=0
rv_gate() {  # <tag> <rigor> <role> <questions line or empty> [<scale>] -> GATE_* for that dispatch
  # The repository is named by a counter, never by the rigor word, so no path in a refusal carries it.
  RV_N=$((RV_N + 1))
  REPO=$(make_repo "rv-$1-$RV_N" yes); write_attestation "$REPO" "$SID_A"; q_rigor "$REPO" "$2"
  if [ -n "${5:-}" ]; then
    local p="$REPO/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md"
    sed "s/^scale: .*/scale: $5/" "$p" > "$p.tmp" && mv "$p.tmp" "$p"
  fi
  q_gate "$REPO" "rv-$1" "$3" "$(q_brief "rv-$1" "$4")"
}
rv_cols() { bionic_cols "$1"; }
RET_LINE="bionic: dispatch refused — bionic:reviewer is retired (1.14.0) (dispatch bionic:critic)"
for ret_l in single double; do
  rv_gate ret-$ret_l "$ret_l" bionic:reviewer 'Questions: structure'
  expect_eq "RET $ret_l: bionic:reviewer is refused" "deny" "$GATE_VERDICT"
  expect_contains "RET …the detail says structure is the critic's question" "structure is the critic's question" "$GATE_VERR"
  expect_contains "RET …and names the role as typed" "bionic:reviewer" "$GATE_VERR"
  expect_absent "RET …and is not the old 'rigor deals reviewer' refusal" "deals reviewer" "$GATE_ERR"
  rv_gate ret-c-$ret_l "$ret_l" bionic:critic "$([ "$ret_l" = single ] && echo 'Questions: evidence, adversarial, structure' || echo 'Questions: adversarial, structure')"
  expect_eq "RET $ret_l: …while bionic:critic is admitted on the same plan (the positive beside it)" "allow" "$GATE_VERDICT"
done
expect_eq "RET the retirement line is 87 columns, inside the 100 budget" "87" "$(rv_cols "$RET_LINE")"
REPO=$(q_unbound rret-unbound)
q_gate "$REPO" ret-unbound bionic:reviewer "$(q_brief ret-unbound 'Questions: structure')"
expect_eq "RET with no bound plan: bionic:reviewer is refused too" "deny" "$GATE_VERDICT"
REPO=$(q_unbound rret-nq)
q_gate "$REPO" ret-nq bionic:reviewer "$(q_brief ret-nq '')"
# A bare `reviewer` is not the plugin's role (a consumer's own agent of that name may exist): untouched.
REPO=$(make_repo rret-bare yes); write_attestation "$REPO" "$SID_A"
q_gate "$REPO" ret-bare reviewer "$(q_brief ret-bare '')"
expect_absent "RET a bare 'reviewer' is not the retired plugin role" "is retired" "$GATE_ERR"


section "§RECORDER — a dispatch the roster cannot carry is refused, and a slow wall refuses too (wave-28 T70; REQ-5, REQ-6, D8)"
# THE FINDING. Two dispatches of one row were ADMITTED and journalled nothing; the
# harness transcript shows why: both `PreToolUse:Agent` hooks are `hook_cancelled` at 15012 and 15016 ms,
# the registration's own 15 s. A cancelled hook is an admitted dispatch, and the roster append once was the
# hook's last step, so a wall that overran left a writer running with no row for any later wall to judge.
# RECORD FIRST closes that: the launch is written `launching` before the slow checks, so a wall the host cuts off
# after the record leaves a row the recorder confirms (THE RECORD, hooks/dispatch-preflight.sh). The three paths the
# plan listed (a symlinked roster, an unwritable one, a row that did not build) were warnings or silent exits; none
# was what happened, and all three are refusals now, refused before the record so they leave nothing. The fourth is
# the overrun inside the row's own build, before the record could append: the wall carries a deadline of its own,
# strictly under the registration (the rule for every inner bound, pinned by cross-gate-agreement §L.4c), and
# refuses when the deadline passes before the row is journalled.
#
# fails-when: an unwritable, symlinked or unbuilt roster ADMITS the dispatch; a wall that has not finished by
# the deadline lets the dispatch through; the deadline sits at or over the registration's timeout; or the
# read-only role launched from inside an agent (S20's legitimate case) is refused or journalled.
RC_N=0
rc_repo() {  # <tag> -> REPO, attested, bound to the fixture wave
  RC_N=$((RC_N + 1)); REPO=$(make_repo "rc-$1-$RC_N" yes); write_attestation "$REPO" "$SID_A"
}
rc_rows() { roster_rows "$(roster_path "$REPO" "$SID_A")"; }
# rc_plant <root> <plain|unbuilt|slow> -> the path of a copy of the hook beside a library whose roster.sh
# is the shipped one with `roster_row` replaced: unbuilt returns 2 (the row does not build); slow waits
# two seconds past the copy's DP_DEADLINE_S (RC_DEADLINE, below) and then builds the
# real row, so a wall with no deadline admits it with a row and a wall with one refuses it with none.
# The slow copy's deadline is shortened to RC_DEADLINE: RC5 waits that, not the shipped
# one, so one drive costs RC_DEADLINE + 2 s instead of the shipped deadline + 2. Only the scratch copy is
# edited; RC6 reads the shipped file, so the shipped constant is still the one held under the registration.
RC_SHIPPED_DEADLINE="$(sed -n 's/^DP_DEADLINE_S=\([0-9][0-9]*\).*/\1/p' "$GATE" | head -1)"
RC_DEADLINE=8
rc_plant() {
  local root="$1" mode="$2" lib f
  lib="$(cd "${BIONIC_HOOKS_DIR}/../payload/scripts/lib" && pwd -P)"
  mkdir -p "$root/hooks" "$root/scripts/lib"
  for f in "$lib"/*; do
    [ "${f##*/}" = roster.sh ] && continue
    ln -s "$f" "$root/scripts/lib/${f##*/}"
  done
  cp "$lib/roster.sh" "$root/scripts/lib/roster.sh"
  case "$mode" in
    unbuilt) printf '%s\n' 'roster_row() { return 2; }' >> "$root/scripts/lib/roster.sh" ;;
    # the slow roster_row sleeps past the copy's DP_DEADLINE_S (RC_DEADLINE, set in the copy below); the deadline is a constant in the hook (no environment knob pins it), and no wait can observe a deadline sooner than it fires
    slow)    printf '%s\n' '_rc_f="$(declare -f roster_row)"; eval "_rc_orig_${_rc_f}"' \
                           "roster_row() { sleep $(( ${RC_DEADLINE:-12} + 2 )); _rc_orig_roster_row \"\$@\"; }" >> "$root/scripts/lib/roster.sh" ;;
  esac
  if [ "$mode" = slow ]; then
    sed "s/^DP_DEADLINE_S=[0-9][0-9]*/DP_DEADLINE_S=${RC_DEADLINE}/" "$GATE" > "$root/hooks/dispatch-preflight.sh"
  else
    cp "$GATE" "$root/hooks/dispatch-preflight.sh"
  fi
  printf '%s' "$root/hooks/dispatch-preflight.sh"
}
RC_SAVED_GATE="$GATE"
RC_ROOT=$(cd "$(mktemp -d "${TMPDIR:-/tmp}/rc-t70.XXXXXX")" && pwd -P)

# --- RC1: the control. A writable roster journals one row and the dispatch passes, silent.
rc_repo c1
run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
expect_eq "RC1 a writable roster admits the dispatch" "allow" "$GATE_VERDICT"
expect_eq "RC1 …and journals exactly one live launch line" "1" "$(rc_rows)"
# RECORD FIRST: the wall records the launch `launching` before it judges it, then admits it `intended` (THE RECORD),
# so the two lines stand in that order; rc_rows above reads only the live one.
expect_eq "RC1 …recorded launching, then admitted intended, in that order" "launching intended" "$(roster_statuses "$(roster_path "$REPO" "$SID_A")")"
expect_empty "RC1 …and says nothing on the allow path" "$GATE_ERR"

# --- RC2: S10g and S10h above are the unwritable and the symlinked path. Here the wording is held to
# the width the driver sweeps, and the unwritable path's reason is named as the shell gave it.
rc_repo c2
chmod 555 "$REPO/.bionic/tmp"
run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
chmod 755 "$REPO/.bionic/tmp"
RC2_LINE="bionic: dispatch refused — the roster cannot be written (make it writable)"
expect_eq "RC2 …and it is 74 columns, inside the 100" "74" "$(bionic_cols "$RC2_LINE")"

# --- RC3: a row that does not build is refused, not appended blank and not warned about.
RC3_GATE="$(rc_plant "$RC_ROOT/unbuilt" unbuilt)"
rc_repo c3
GATE="$RC3_GATE"
run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
GATE="$RC_SAVED_GATE"
expect_eq "RC3 a launch row that does not build REFUSES the dispatch" "deny" "$GATE_VERDICT"
RC3_LINE="bionic: dispatch refused — the launch row did not build (run /bionic:doctor)"
expect_eq "RC3 …which is 76 columns" "76" "$(bionic_cols "$RC3_LINE")"
expect_contains "RC3 …the detail names the roster path" "roster-${SID_A}.state" "$GATE_VERR"
expect_eq "RC3 …and no live row, blank or otherwise, was appended" "0" "$(rc_rows)"
# The row never built, so the record never ran: not even a `launching` line dangles (the raw count, not the live one).
expect_eq "RC3 …and not even a launching line, the record never ran" "0" "$(roster_raw_rows "$(roster_path "$REPO" "$SID_A")")"
RC3P_GATE="$(rc_plant "$RC_ROOT/plain" plain)"
rc_repo c3p
GATE="$RC3P_GATE"
run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
GATE="$RC_SAVED_GATE"
expect_eq "RC3 control: the same copy with the shipped roster.sh admits and journals" "1" "$(rc_rows)"

# --- RC4: the delegation arm's legitimate case is untouched. A read-only role launched from inside an
# agent is admitted, silent, and journals no row (S20, depth one), even on a roster path the other
# paths refuse: the delegation arm answers before any of them.
rc_repo c4
ln -s "$DECOY_ROSTER" "$(roster_path "$REPO" "$SID_A")"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$BRIEF_FULL" "w99-impl" "claude-sonnet-5" \
             "$S5_LIVE_TRANSCRIPT" "bionic:researcher" | jq -c '. + {agent_id:"a70nested-0123456789ab"}')"
expect_eq "RC4 a read-only role launched from inside an agent is admitted" "allow" "$GATE_VERDICT"
RC4_LINE="bionic: dispatch admitted without a roster row — a read-only role launched from inside an agent; the ledger stays at depth one"
expect_eq "RC4 …which is 126 columns, a notice and not a refusal" "126" "$(bionic_cols "$RC4_LINE")"
expect_status "RC4 …and the decoy was not appended to" "untouched" "$(cat "$DECOY_ROSTER")"

# --- RC5: THE DEADLINE. The wall waits two seconds past its deadline inside the row's build.
RC5_GATE="$(rc_plant "$RC_ROOT/slow" slow)"
# the copy carries the short deadline and the shipped hook is not the one edited (the sed took, and only in the copy)
expect_eq "RC5 precondition: the slow copy's deadline is the short one" "$RC_DEADLINE" \
  "$(sed -n 's/^DP_DEADLINE_S=\([0-9][0-9]*\).*/\1/p' "$RC5_GATE" | head -1)"
expect_eq "RC5 …and the shipped hook still names its own" "$RC_SHIPPED_DEADLINE" \
  "$(sed -n 's/^DP_DEADLINE_S=\([0-9][0-9]*\).*/\1/p' "$RC_SAVED_GATE" | head -1)"
expect_true "RC5 …and the copy differs from the shipped hook in that line alone" \
  test "$(diff "$RC_SAVED_GATE" "$RC5_GATE" | /usr/bin/grep -c '^[<>]')" -eq 2
rc_repo c5
GATE="$RC5_GATE"
run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
GATE="$RC_SAVED_GATE"
expect_eq "RC5 a wall still working at its deadline REFUSES the dispatch" "deny" "$GATE_VERDICT"
RC5_LINE="bionic: dispatch refused — the wall ran out of time (dispatch again)"
expect_eq "RC5 …which is 68 columns" "68" "$(bionic_cols "$RC5_LINE")"
expect_eq "RC5 …and no live row was journalled for the refused launch" "0" "$(rc_rows)"
# The deadline fired inside the row's build, before the record could append: not even a `launching` line dangles.
expect_eq "RC5 …and not even a launching line dangles, the deadline struck before the record" "0" "$(roster_raw_rows "$(roster_path "$REPO" "$SID_A")")"
expect_true "RC5 …after the deadline, not before it (waited at least $(( ${RC_DEADLINE:-12} - 1 )) s)" test "$GATE_TIME" -ge $(( ${RC_DEADLINE:-12} - 1 ))
expect_true "RC5 …and sooner than the shipped deadline of ${RC_SHIPPED_DEADLINE:-?} s (took ${GATE_TIME} s)" test "$GATE_TIME" -lt "${RC_SHIPPED_DEADLINE:-0}"
expect_contains "RC5 …the detail names the roster the row would have gone to" "roster-${SID_A}.state" "$GATE_VERR"

# --- RC6: THE DEADLINE IS UNDER THE REGISTRATION. Both numbers are read, not transcribed.
RC6_DEADLINE="$(sed -n 's/^DP_DEADLINE_S=\([0-9][0-9]*\).*/\1/p' "$GATE" | head -1)"
RC6_TIMEOUT="$(jq -r '.hooks.PreToolUse[] | select(.matcher == "Agent") | .hooks[] | select(.command | test("dispatch-preflight")) | .timeout' "${BIONIC_HOOKS_DIR}/hooks.json" 2>/dev/null)"
expect_nonempty "RC6 precondition: the hook names its deadline" "$RC6_DEADLINE"
expect_nonempty "RC6 precondition: hooks.json registers the hook with a timeout" "$RC6_TIMEOUT"
expect_true "RC6 the deadline sits at least 2 s under the registration's timeout (${RC6_DEADLINE:-?} under ${RC6_TIMEOUT:-?})" \
  test "${RC6_DEADLINE:-99}" -le "$(( ${RC6_TIMEOUT:-0} - 2 ))"
expect_true "RC6 …and above the slowest recorded healthy dispatch (3.8 s)" test "${RC6_DEADLINE:-0}" -ge 8

# --- RC7: THE WATCHDOG LEAVES NOTHING BEHIND. A passed dispatch's hook returns at once, not at the
# deadline, and its timer does not outlive it.
rc_repo c7
RC7_T0=$(date +%s)
run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
expect_true "RC7 an allowed dispatch returns well inside the deadline (took ${GATE_TIME}s)" test "$GATE_TIME" -le 6
expect_eq "RC7 …and journalled its row" "1" "$(rc_rows)"
rm -rf "$RC_ROOT"
GATE="$RC_SAVED_GATE"



finish
