#!/bin/bash
# Tests for hooks/dispatch-preflight.sh — THE START GATE. One shard: §combined-deny … §scaffold-verbatim.
#
# The suite's header and fixtures are in tests/dispatch-preflight.test.sh and tests/dispatch-preflight.prelude.sh.
#
# Usage: bash tests/run.sh --only dispatch-preflight-3.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/dispatch-preflight.prelude.sh"


section "§combined-deny — every fault one refusal on the deny wire, the first its line and the rest one line each"
# The pool refuses once for every fault its arms found, on `deny`: exit 0, one verdict on stdout, one line on the user
# stream; a lone fault keeps its arm's own detail, several list each fault after the first. FIXTURES: make_repo's
# approved, bound, watched session; a watch record over a dead watcher for the state fault. SYNTHESIZED.
# fails-when: a refusal exits non-zero, prints a second line or object, journals a row, drops a fault from the
# several-fault detail, or a lone fault loses its own Fix: block.
expect_empty "§combined-deny the verbose knob is UNSET for every arm here" "${BIONIC_WALL_VERBOSE:-}"
CD_TWO='Your task: review the wave.
Expected duration: 20 minutes'
REPO=$(make_repo rcombdeny yes); write_attestation "$REPO" "$SID_A"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$CD_TWO" "denybot")"
expect_eq "§combined-deny a two-fault brief is denied, exit 0, one object on stdout" "deny|0|1" \
  "$GATE_VERDICT|$GATE_ST|$(printf '%s\n' "$GATE_OUT" | /usr/bin/grep -c . || true)"
expect_eq "§combined-deny …one refusal line on the user stream" "1" "$(printf '%s\n' "$GATE_ERR" | /usr/bin/grep -c '^bionic: ' || true)"
expect_contains "§combined-deny …the first fault is its line" "names no deliverable" "$GATE_ERR"
expect_contains "§combined-deny …the second rides the detail as one line" "declares no Files: and no Suites: (declare Suites:)" "$GATE_REASON"
expect_absent "§combined-deny …no lecture per fault (beside the second fault's line)" "Fix: " "$GATE_REASON"
# RECORD FIRST: a refusal leaves no live row, but the launching line and the refused line closing it both stand.
CD_RP="$(roster_path "$REPO" "$SID_A")"
expect_status "§combined-deny …and leaves no live roster row" "0" "$(roster_rows "$CD_RP")"
expect_status "§combined-deny …but records the launch then closes it: every launching matched by its refused" "closed" "$(roster_refusal_closed "$CD_RP")"
REPO=$(make_repo rcombdeny2 yes); write_attestation "$REPO" "$SID_A"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "Your task: build it.
Expected duration: ~15 minutes.
Suites: tests/widget.test.sh" "denybot2")"
expect_eq "§combined-deny a single-fault brief refuses on the same wire" "deny|0" "$GATE_VERDICT|$GATE_ST"
expect_contains "§combined-deny …carrying its arm's own Fix: block" "Fix: declare one durable artifact path" "$GATE_REASON"
# A WATCH RECORD OVER A DEAD WATCHER is a state fault: the watch wall refuses it (lib/patrol.sh `watch_verdict`).
cd_dead_watch() {  # <repo>
  printf 'state=watching\npid=999999\nstart=Thu Jan  1 00:00:00 2026\nat=2026-01-01T00:00:00Z\n' > "$1/.bionic/tmp/watch-$SID_A.state"
}
REPO=$(make_repo rcombdeny3 yes); write_attestation "$REPO" "$SID_A"; cd_dead_watch "$REPO"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$BRIEF_FULL" "denybot3")"
expect_eq "§combined-deny a lone state fault (a watcher that died) takes the deny wire too" "deny|1" \
  "$GATE_VERDICT|$(printf '%s\n' "$GATE_OUT" | /usr/bin/grep -c . || true)"
expect_contains "§combined-deny …refusing for the state, in the watch wall's own words" "the watch stopped without a word" "$GATE_ERR$GATE_VERR"
REPO=$(make_repo rcombdeny3b yes); write_attestation "$REPO" "$SID_A"; cd_dead_watch "$REPO"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$CD_TWO" "denybot3b")"
expect_eq "§combined-deny the state fault beside brief faults refuses once" "deny|1" \
  "$GATE_VERDICT|$(printf '%s\n' "$GATE_ERR" | /usr/bin/grep -c '^bionic: ' || true)"
expect_contains "§combined-deny …the brief's faults ride its detail" "names no deliverable" "$GATE_REASON"

section "§scaffold-verbatim — the shipped brief scaffold dispatches as written (AC-2.2)"
# `agents-src/blocks/brief-scaffold.md` renders into dispatch.md and six other surfaces, and an orchestrator writes
# its brief by filling the block in: a scaffold whose filled form the gate refuses teaches the wrong grammar to every
# dispatch. The block is read from the shipped file, never transcribed; only the trailing `  # …` annotations are
# stripped and each `<placeholder>` replaced.
# fails-when: the rendered scaffold, filled in, is refused by the gate it is written for.

SCAFFOLD_FILE="$DISPATCH_FILE"

# scaffold_block is in tests/dispatch-preflight.prelude.sh; it and scaffold_fill read $SCAFFOLD_FILE, reassigned for
# the SKILL.md pass.

scaffold_fill() {  # <suites|files> -> the scaffold as a brief, placeholders filled
  local mode="$1" line label value
  printf 'Your task: build the widget.\n'
  while IFS= read -r line; do
    line="${line%%  #*}"
    line="$(printf '%s' "$line" | sed 's/[[:space:]]*$//')"
    [ -n "$line" ] || continue
    label="${line%%:*}"
    case "$label" in
      "Deliverable-waiver") continue ;;
      "Files")  [ "$mode" = "files" ]  || continue ;;
    esac
    case "$label" in
      "Expected duration") value="20" ;;
      "Expected artifact") value=".bionic/docs/record/w99-scaffold.md" ;;
      "Progress artifact") value=".bionic/docs/record/w99-scaffold.progress" ;;
      "Cadence")           value="15" ;;
      "Files")             value="payload/scripts/lib/widget.sh" ;;
      "Suites")            value="none" ;;
      *)                   value="" ;;
    esac
    case "$line" in
      *"<"*">"*) line="${line%%<*}${value}${line##*>}" ;;
    esac
    printf '%s\n' "$line"
  done < <(scaffold_block "$SCAFFOLD_FILE")
}

SCAFFOLD_RAW="$(scaffold_block "$SCAFFOLD_FILE")"

SCAFFOLD_SUITES="$(scaffold_fill suites)"
SCAFFOLD_FILES="$(scaffold_fill files)"
expect_absent "§scaffold the filled brief leaves no placeholder behind" "<" "$SCAFFOLD_SUITES"
expect_absent "§scaffold …in either variant" "<" "$SCAFFOLD_FILES"
expect_contains "§scaffold …and still spells the labels the way the file does" \
  "Expected artifact: .bionic/docs/record/" "$SCAFFOLD_SUITES"

REPO=$(make_repo rscaff1 yes)
write_attestation "$REPO" "$SID_A"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$SCAFFOLD_SUITES" "scaffoldbot1")"
expect_status "§scaffold the rendered scaffold, filled in, DISPATCHES" "0" "$GATE_ST"
expect_status "§scaffold …with the named artifact as the contract" \
  ".bionic/docs/record/w99-scaffold.md" \
  "$(roster_field "$(roster_nth_row "$(roster_path "$REPO" "$SID_A")" 1)" deliverable)"

# A brief built from the scaffold leaves no absent field, and the row records both.
expect_absent "§scaffold …and prints no absent-field warning naming progress (T17)" \
  "absent brief field(s)" "$GATE_ERR"
expect_status "§scaffold …the roster row's progress artifact is filled (T17)" \
  ".bionic/docs/record/w99-scaffold.progress" \
  "$(roster_field "$(roster_nth_row "$(roster_path "$REPO" "$SID_A")" 1)" progress)"
expect_status "§scaffold …and its cadence is filled alongside it (T17)" \
  "15 min" \
  "$(roster_field "$(roster_nth_row "$(roster_path "$REPO" "$SID_A")" 1)" cadence)"

# variant 2: the `Files:` form, its Suites: line beside it (Files: is scope, not a budget)
REPO=$(make_repo rscaff2 yes)
write_attestation "$REPO" "$SID_A"
expect_contains "§scaffold the Files: variant carries the scaffold's Suites: line too" \
  "Suites: none" "$SCAFFOLD_FILES"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$SCAFFOLD_FILES" "scaffoldbot2")"
expect_status "§scaffold the Files: variant DISPATCHES" \
  "0" "$GATE_ST"
expect_status "§scaffold …and the budget is the brief's own Suites: line" "none" \
  "$(roster_field "$(roster_nth_row "$(roster_path "$REPO" "$SID_A")" 1)" suites_allowed)"

REPO=$(make_repo rscaff3 yes)
write_attestation "$REPO" "$SID_A"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "Your task: build the widget.
$SCAFFOLD_RAW" "scaffoldbot3")"
# The scaffold's own `Suites: none   # …` comment is not a span of dropped suites: the unfilled scaffold is refused for
# its one real fault, the unfilled `<…>` deliverable slot, on the exit-2 channel.
expect_eq "§scaffold the scaffold with its placeholders still in it is REFUSED" \
  "deny" "$GATE_VERDICT"

# ---- the SECOND home: SKILL.md carries the same scaffold, injected ----
SCAFFOLD_FILE="${BIONIC_SKILLS_DIR}/canonical-sdlc/SKILL.md"

SCAFFOLD_RAW="$(scaffold_block "$SCAFFOLD_FILE")"

SCAFFOLD_SUITES="$(scaffold_fill suites)"

REPO=$(make_repo rscaff4 yes)
write_attestation "$REPO" "$SID_A"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$SCAFFOLD_SUITES" "scaffoldbot4")"
expect_status "§scaffold …SKILL.md's rendered scaffold, filled in, DISPATCHES" "0" "$GATE_ST"
expect_status "§scaffold …with the named artifact as the contract" \
  ".bionic/docs/record/w99-scaffold.md" \
  "$(roster_field "$(roster_nth_row "$(roster_path "$REPO" "$SID_A")" 1)" deliverable)"

REPO=$(make_repo rscaff5 yes)
write_attestation "$REPO" "$SID_A"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "Your task: build the widget.
$SCAFFOLD_RAW" "scaffoldbot5")"
expect_eq "§scaffold …SKILL.md's scaffold, unfilled, is REFUSED the same way" \
  "deny" "$GATE_VERDICT"

finish
