#!/bin/bash
# Tests for hooks/dispatch-preflight.sh — THE START GATE. One shard: §combined-deny … §scaffold-verbatim.
#
# The suite's fixtures are in tests/dispatch-preflight.prelude.sh.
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
Expected duration: soon'
REPO=$(make_repo rcombdeny yes); write_attestation "$REPO" "$SID_A"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$CD_TWO" "denybot")"
expect_eq "§combined-deny a two-fault brief is denied, exit 0, one object on stdout" "deny|0|1" \
  "$GATE_VERDICT|$GATE_ST|$(printf '%s\n' "$GATE_OUT" | /usr/bin/grep -c . || true)"
expect_eq "§combined-deny …one refusal line on the user stream" "1" "$(printf '%s\n' "$GATE_ERR" | /usr/bin/grep -c '^bionic: ' || true)"
expect_contains "§combined-deny …the first fault is its line" "names no deliverable" "$GATE_ERR"
expect_contains "§combined-deny …the second rides the detail as one line" "duration cannot be read: 'soon' (write e.g. 1h 30m)" "$GATE_REASON"
expect_absent "§combined-deny …no lecture per fault (beside the second fault's line)" "Fix: " "$GATE_REASON"
# RECORD FIRST: a refusal leaves no live row, but the launching line and the refused line closing it both stand.
CD_RP="$(roster_path "$REPO" "$SID_A")"
expect_status "§combined-deny …and leaves no live roster row" "0" "$(roster_rows "$CD_RP")"
expect_status "§combined-deny …but records the launch then closes it: every launching matched by its refused" "closed" "$(roster_refusal_closed "$CD_RP")"
REPO=$(make_repo rcombdeny2 yes); write_attestation "$REPO" "$SID_A"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "Your task: build it.
Expected duration: ~15 minutes." "denybot2")"
expect_eq "§combined-deny a brief naming neither files nor an artifact refuses on the same wire, for one fault" "deny|0" "$GATE_VERDICT|$GATE_ST"
expect_contains "§combined-deny …carrying its arm's own Fix: block" "Fix: declare one durable artifact path" "$GATE_REASON"
# A brief names no tests: an artifact alone, or files alone beside it, is a whole contract.
# fails-when: a brief naming no test is refused, or its row carries a field for one.
REPO=$(make_repo rnotests yes); write_attestation "$REPO" "$SID_A"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "Your task: build it.
Expected artifact: .bionic/docs/record/w99-notests.md
Expected duration: ~15 minutes." "notestsbot")"
NT_ROW="$(roster_nth_row "$(roster_path "$REPO" "$SID_A")" 1)"
expect_eq "§combined-deny a brief naming an artifact, no files and no tests is admitted" "allow|0" "$GATE_VERDICT|$GATE_ST"
expect_eq "§combined-deny …its row carries the artifact and no test field" ".bionic/docs/record/w99-notests.md|0" \
  "$(roster_field "$NT_ROW" deliverable)|$(printf '%s' "$NT_ROW" | /usr/bin/grep -cE '[|](suites_allowed|suites_source|re_executes)=' || true)"
REPO=$(make_repo rnotests2 yes); write_attestation "$REPO" "$SID_A"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "Your task: build it.
Expected artifact: .bionic/docs/record/w99-notests.md
Files: payload/scripts/lib/widget.sh
Expected duration: ~15 minutes." "notestsbot2")"
expect_eq "§combined-deny …and so is one naming files and no tests, its files on its row" "allow|payload/scripts/lib/widget.sh" \
  "$GATE_VERDICT|$(roster_field "$(roster_nth_row "$(roster_path "$REPO" "$SID_A")" 1)" files)"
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

section "§approval — a writer is denied against a plan the person has not approved"
REPO=$(make_repo rappr yes); write_attestation "$REPO" "$SID_A"
L="$(run_log "$REPO/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md")"
/usr/bin/grep -v 'key=step3' "$L" > "$L.n" && mv "$L.n" "$L"
seal_fixture "$REPO/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md" "$L"
run_gate "$(mk_agent_payload "$SID_A" "$REPO")"
expect_eq "§approval an implementor on an unapproved plan is denied for it" "deny|1" \
  "$GATE_VERDICT|$(printf '%s' "$GATE_ERR" | /usr/bin/grep -c unapproved || true)"

section "§scaffold-verbatim — the shipped brief scaffold dispatches as written (AC-2.2)"
# `agents-src/blocks/brief-scaffold.md` renders into dispatch.md and six other surfaces, and an orchestrator writes
# its brief by filling the block in: a scaffold whose filled form the gate refuses teaches the wrong grammar to every
# dispatch. The block is read from the shipped file, never transcribed; only the trailing `  # …` annotations are
# stripped and each `<placeholder>` replaced.
# fails-when: the rendered scaffold, filled in, is refused by the gate it is written for.

SCAFFOLD_FILE="$DISPATCH_FILE"

# scaffold_block is in tests/dispatch-preflight.prelude.sh; it and scaffold_fill read $SCAFFOLD_FILE.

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

expect_absent "§scaffold …and prints no absent-field warning naming progress (T17)" \
  "absent brief field(s)" "$GATE_ERR"
expect_status "§scaffold …the roster row's progress artifact is filled (T17)" \
  ".bionic/docs/record/w99-scaffold.progress" \
  "$(roster_field "$(roster_nth_row "$(roster_path "$REPO" "$SID_A")" 1)" progress)"
expect_status "§scaffold …and its cadence is filled alongside it (T17)" \
  "15 min" \
  "$(roster_field "$(roster_nth_row "$(roster_path "$REPO" "$SID_A")" 1)" cadence)"

REPO=$(make_repo rscaff2 yes)
write_attestation "$REPO" "$SID_A"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$SCAFFOLD_FILES" "scaffoldbot2")"
expect_status "§scaffold the Files: variant DISPATCHES" \
  "0" "$GATE_ST"

REPO=$(make_repo rscaff3 yes)
write_attestation "$REPO" "$SID_A"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "Your task: build the widget.
$SCAFFOLD_RAW" "scaffoldbot3")"
# The unfilled scaffold is refused for its one real fault, the unfilled `<…>` deliverable slot, on the exit-2 channel.
expect_eq "§scaffold the scaffold with its placeholders still in it is REFUSED" \
  "deny" "$GATE_VERDICT"

section "§NO-ADVISORY — a dispatch over files an older run's debt lines name prints no debt advisory and touches nothing"
# A log written before the list was deleted still holds `debt` lines; the gate reads none of them.
# fails-when: the advisory block is kept, so the dispatch prints `debt: … burn it in this row` and writes a touch.
REPO=$(make_repo rnoadv yes); write_attestation "$REPO" "$SID_A"
NA_PLAN="$REPO/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md"; NA_LOG="$(run_log "$NA_PLAN")"
printf 'run/v1|ev=debt|concept=widget_parse|kind=duplicate|sites=payload/scripts/lib/widget.sh:1|raised-by=record/x.md|touches=0|at=2026-09-07T19:06:00Z\n' >> "$NA_LOG"
seal_fixture "$NA_PLAN" "$NA_LOG"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$SCAFFOLD_FILES" "noadvbot")"
expect_eq "§NO-ADVISORY the dispatch is admitted, prints no debt advisory, and the log keeps its one old debt line untouched" \
  "allow|0|0|1" \
  "$GATE_VERDICT|$(printf '%s\n%s\n' "$GATE_OUT" "$GATE_ERR" | /usr/bin/grep -c 'burn it in this row' || true)|$(printf '%s\n%s\n' "$GATE_OUT" "$GATE_ERR" | /usr/bin/grep -c '^debt: ' || true)|$(/usr/bin/grep -c '|ev=debt|' "$NA_LOG" || true)"

section "§DURATION — a start states a time the tool reads"
# The tick names an agent past its time by its duration line, so the wall refuses a brief whose line is absent or unread.
# fails-when: such a brief is admitted, or the refusal names no line or writes a roster row.
du_run() { run_gate "$(mk_agent_payload "$SID_A" "$1" "$2" "$3")"; }
REPO=$(make_repo rdur1 yes); write_attestation "$REPO" "$SID_A"
du_run "$REPO" "$BRIEF_FULL" durbot
expect_eq "du1 a brief stating a time is admitted and its row is written" "allow|1" "$GATE_VERDICT|$(roster_rows "$(roster_path "$REPO" "$SID_A")")"
REPO=$(make_repo rdur2 yes); write_attestation "$REPO" "$SID_A"
du_run "$REPO" "$(printf '%s\n' "$BRIEF_FULL" | /usr/bin/grep -v '^Expected duration')" durbot2
expect_eq "du2 a brief with no duration line is denied, its row never live" "deny|0" "$GATE_VERDICT|$(roster_rows "$(roster_path "$REPO" "$SID_A")")"
expect_contains "du2b …and the refusal names the line to add" "Expected duration:" "$GATE_REASON"
REPO=$(make_repo rdur3 yes); write_attestation "$REPO" "$SID_A"
du_run "$REPO" "${BRIEF_FULL//~25 minutes/soon}" durbot3
expect_contains "du3 a duration the tool cannot read is denied with the value" "Expected duration: soon" "$GATE_REASON"

section "§message — after approval a free body to an open writer is recorded as its ruling; the tool's own lines are not"
# The same wall takes SendMessage: a message from the orchestrator to an open writer of the bound, approved run passes,
# and a body that is none of the lines the tool writes is recorded in the run as that writer's ruling (`by=message`).
# The ruling reads shown at once when the writer's turn has ended, since its next turn is the message; it stays unread,
# for the push on the writer's next tool result, while the writer works. A reader, a closed or landed writer, a peer off
# the roster, an agent's message, a structured body and any message before approval record nothing. FIXTURES:
# make_repo's approved, bound session; a roster of a writer with a row, an ended writer, a researcher, an Explore, a
# writer of an unknown type, a landed writer and an acked one. SYNTHESIZED.
# fails-when: a free body to a writer records no ruling or is refused, one to an ended writer stays unread or one to a
# working writer reads shown, a fixed line records a ruling, the writer test reads a list of its own instead of
# role_is_readonly (mg-unknown, mg-explore), or a message the arm has no business with records one.
mg_row() {  # <repo> <name> <type> [<key=value>...] -> one launch row of the bound plan
  local f; f="$(roster_path "$1" "$SID_A")"; mkdir -p "${f%/*}"
  roster_row status=intended "session=$SID_A" "name=$2" "agent_id=ag-$2" launched_at=2026-09-02T00:00:00Z \
    "subagent_type=$3" model= "deliverable=/tmp/d-$2" source=declared "duration=~10 minutes" progress= claims= \
    cadence= absent= waiver= "tool_use_id=t-$2" "plan=$1/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md" \
    "${@:4}" >> "$f"
}
mk_msg_payload() {  # <cwd> <to> <message as JSON> [<agent_id>]
  jq -n --arg s "$SID_A" --arg c "$1" --arg t "$2" --argjson m "$3" --arg a "${4:-}" \
    '{session_id:$s, cwd:$c, hook_event_name:"PreToolUse", tool_name:"SendMessage",
      tool_input:{to:$t, summary:"a note", message:$m}, tool_use_id:"toolu_msg"}
     + (if $a == "" then {} else {agent_id:$a, agent_type:"bionic:implementor"} end)'
}
mg_send() {  # <to> <body> [<agent_id>] -> the verdict; the user stream in $SANDBOX/.mg.err, read by mg_err
  run_gate "$(mk_msg_payload "$MG" "$1" "$(json_str "$2")" "${3:-}")"; printf '%s' "$GATE_ERR" > "$SANDBOX/.mg.err"
  printf '%s' "$GATE_VERDICT"
}
mg_err() { cat "$SANDBOX/.mg.err"; }
MG=$(make_repo rmsg yes)
MG_L="$(run_log "$MG/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md")"
mg_cnt() { /usr/bin/grep -c '|ev=ruling|.*|by=message|' "$MG_L" || true; }  # <- message rulings recorded so far
mg_sr() {  # <to> <body> [<agent_id>] -> the verdict and the message rulings it recorded: allow|1
  local b v; b="$(mg_cnt)"; v="$(mg_send "$@")"; printf '%s|%s' "$v" "$(($(mg_cnt) - b))"
}
mg_row "$MG" w-T5 bionic:senior-implementor row=T5
mg_row "$MG" r-scan bionic:researcher
mg_row "$MG" x-look Explore
mg_row "$MG" g-T8 general-purpose row=T8
mg_row "$MG" w-T6 bionic:implementor row=T6 landed=0123456789abcdef0123456789abcdef01234567 landed_at=2026-09-02T01:00:00Z
mg_row "$MG" w-T7 bionic:implementor row=T7
mg_row "$MG" w-T10 bionic:implementor row=T10
printf 'turn-end/v1|at=2026-09-02T02:00:00Z|session=%s|name=w-T10|agent_id=ag-w-T10|state=MET\n' "$SID_A" >> "$(roster_path "$MG" "$SID_A")"
printf 'sweeper-ledger/v1|event=ack|name=w-T7|at=2026-09-03T00:00:00Z\n' > "$MG/.bionic/tmp/sweeper-$SID_A.state"
MG_FREE='T67 landed on your files; merge the wave head before ready'
MG_RULE='bionic ruling r1765190000-T17x for w-T5: read it with session-poker.sh rulings w-T5'
expect_eq "mg-free a free body to a working writer passes and records one ruling" "allow|1" "$(mg_sr w-T5 "$MG_FREE")"
expect_eq "mg-free.b …on no user stream (the orchestrator sends no second line)" "" "$(mg_err)"
expect_eq "mg-free.c …the ruling is the writer's, by the message, its text the body" "1" \
  "$(/usr/bin/grep -c "|ev=ruling|id=r[0-9-]*|row=T5|writer=w-T5|recorded=[0-9]*|by=message|text=$MG_FREE|at=" "$MG_L" || true)"
expect_eq "mg-free.d …and it is unread: the writer is working, so the push carries it" "0" \
  "$(/usr/bin/grep -c '|writer=w-T5|.*shown-by=message' "$MG_L" || true)"
expect_status "mg-free.e …and the push's pending flag stands" "yes" "$([ -e "$MG/.bionic/tmp/ruling-pending-$SID_A.state" ] && echo yes)"
expect_eq "mg-idle a free body to a writer whose turn has ended records one ruling" "allow|1" "$(mg_sr w-T10 "$MG_FREE")"
expect_eq "mg-idle.b …and reads it shown at once, by the message, so no alert follows" "1" \
  "$(/usr/bin/grep -c '|writer=w-T10|shown=[0-9]*|shown-by=message|' "$MG_L" || true)"
expect_eq "mg-rule the ruling line rule prints passes and records nothing" "allow|0" "$(mg_sr w-T5 "$MG_RULE")"
expect_eq "mg-rule.b …the same line naming another writer is a free body" "allow|1" \
  "$(mg_sr w-T5 "${MG_RULE//w-T5/w-T9}")"
expect_eq "mg-rule.c …and so is the line with a second line under it" "allow|1" "$(mg_sr w-T5 "$MG_RULE
$MG_FREE")"
expect_eq "mg-ret the tick's RETURNED line for the writer's row passes and records nothing" "allow|0" \
  "$(mg_sr w-T5 'RETURNED T5 conflict /tmp/line/T5.check.log')"
expect_eq "mg-ret.b …another row's is a free body" "allow|1" "$(mg_sr w-T5 'RETURNED T9 conflict /tmp/line/T9.check.log')"
expect_eq "mg-unmet the tick's UNMET line passes and records nothing" "allow|0" \
  "$(mg_sr w-T5 'UNMET w-T5 — its turn ended at 2026-09-02T02:00:00Z and its contract is unmet')"
MG_SHA=0123456789abcdef0123456789abcdef01234567
expect_eq "mg-land the tick's LANDED line for another row passes and records nothing" "allow|0" "$(mg_sr w-T5 "LANDED T9 $MG_SHA")"
# The words are lib/line.sh `line_quick_words`, their one home, read in a child so the suite loads no landing line.
MG_QW="$(bash -c '. "$1" >/dev/null 2>&1 && line_quick_words' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/line.sh")"
expect_nonempty "mg-land.b-pre the quick-checks words are read from their one home" "$MG_QW"
expect_eq "mg-land.b …and with the quick-checks words the tick adds" "allow|0" "$(mg_sr w-T5 "LANDED T9 $MG_SHA — $MG_QW")"
expect_eq "mg-land.c a LANDED line with free words after the commit is a free body" "allow|1" \
  "$(mg_sr w-T5 "LANDED T9 $MG_SHA — merge the wave head before ready")"
expect_eq "mg-land.d …and so is one with no commit" "allow|1" "$(mg_sr w-T5 'LANDED T9 — merge the wave head before ready')"
expect_eq "mg-ref the writer named with a ref is still the writer" "allow|1" "$(mg_sr 'w-T5 [3fa9c1]' "$MG_FREE")"
expect_eq "mg-id …and so is the writer named by its agent id" "allow|1" "$(mg_sr ag-w-T5 "$MG_FREE")"
expect_eq "mg-unknown a writer of a type no role names is a writer" "allow|1" "$(mg_sr g-T8 "$MG_FREE")"
expect_eq "mg-reader a researcher is messaged freely, nothing recorded" "allow|0" "$(mg_sr r-scan "$MG_FREE")"
expect_eq "mg-explore …so is Explore, read-only by the same set" "allow|0" "$(mg_sr x-look "$MG_FREE")"
expect_eq "mg-landed a writer whose work landed is messaged freely" "allow|0" "$(mg_sr w-T6 "$MG_FREE")"
expect_eq "mg-closed …and an acked one" "allow|0" "$(mg_sr w-T7 "$MG_FREE")"
expect_eq "mg-peer a name off the roster passes, nothing recorded" "allow|0" "$(mg_sr other-session "$MG_FREE")"
expect_eq "mg-agent a writer's message to the orchestrator passes, nothing recorded" "allow|0" "$(mg_sr main "$MG_FREE" ag-w-T5)"
expect_eq "mg-agent.b …and an agent's to the writer" "allow|0" "$(mg_sr w-T5 "$MG_FREE" ag-r-scan)"
run_gate "$(mk_msg_payload "$MG" w-T5 '{"type":"shutdown_request","reason":"done"}')"
expect_eq "mg-object a structured body passes" "allow" "$GATE_VERDICT"
write_attestation "$MG" "$SID_A"; run_gate "$(mk_agent_payload "$SID_A" "$MG" "$BRIEF_FULL" mg-agent-call)"
expect_eq "mg-agent-call an Agent call is recorded by the Agent arms, as before, and not judged as a message" "yes|" \
  "$(/usr/bin/grep -q '|name=mg-agent-call|' "$(roster_path "$MG" "$SID_A")" && echo yes)|$(printf '%s' "$GATE_ERR" | /usr/bin/grep 'a message to writer' || true)"
run_gate "$(jq -n --arg s "$SID_A" --arg c "$MG" '{session_id:$s, cwd:$c, tool_name:"SendMessage", tool_input:{message:"go"}}')"
expect_eq "mg-shape a message naming no addressee passes, as the arm cannot judge it" "allow" "$GATE_VERDICT"
MG_R="$(roster_path "$MG" "$SID_A")"; mv "$MG_R" "$MG_R.real" && ln -s "$MG_R.real" "$MG_R"
expect_eq "mg-link a roster reached through a link is no roster: the free body passes, nothing recorded" "allow|0" \
  "$(mg_sr w-T5 "$MG_FREE")"
rm -f "$MG_R" && mv "$MG_R.real" "$MG_R"
expect_eq "mg-link.b …and with the file back the same body is recorded" "allow|1" "$(mg_sr w-T5 "$MG_FREE")"
/usr/bin/grep -v 'key=step3' "$MG_L" > "$MG_L.n" && mv "$MG_L.n" "$MG_L"
seal_fixture "$MG/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md" "$MG_L"
expect_eq "mg-before before the plan's approval the writer is messaged freely, nothing recorded" "allow|0" "$(mg_sr w-T5 "$MG_FREE")"
expect_eq "mg-json hooks.json sends SendMessage to the same wall as Agent" "Agent|SendMessage" \
  "$(jq -r '.hooks.PreToolUse[] | select(.hooks[0].command | endswith("/dispatch-preflight.sh")) | .matcher' "${BIONIC_HOOKS_DIR}/hooks.json")"

section "§landed-sent — every LANDED line the tick prints passes the message arm as printed"
# The tick's LANDED line is one of the three a writer may be sent, so each printer of it gives the form the arm passes:
# `LANDED <row> <commit>`. A real tick lands an integrate row whose proofs stand (tick_landed's printer), in a child bash
# over tests/session-poker.prelude.sh, whose make_repo would shadow this suite's; each `poker: LANDED` line it prints is
# sent as printed, the `poker: ` taken off, to the open writer above. fails-when: a LANDED printer drops the commit.
LS_DIR="$(mktemp -d)"
cat > "$LS_DIR/ls.sh" <<'LS_EOF'
set -uo pipefail
T="$1"
for h in resolve-roots run-log assert bound-marker roster-row swept-marker live-answer plan-fixture; do . "$T/lib/$h.sh"; done
POKER="${BIONIC_HOOKS_DIR}/session-poker.sh"; S46_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/proof.sh"
. "$T/session-poker.prelude.sh"
POKE_BOUND=180
r="$(make_repo landed-sent)"; new_roster "$r"
git -C "$r" commit -q --allow-empty -m base && git -C "$r" branch -M main && git -C "$r" branch wave/01-fixture
h="$(git -C "$r" rev-parse wave/01-fixture)"; rd=record/wave-01-fixture
p="$(plan_fixture --current 8 "$r/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" task \
  "| T1 | 4 | build | built | implementor | — | — | 30 | REQ-1 | lib/a.sh | — | — | landed |" \
  "| T5 | 8 | integrate | into main | — | — | — | 10 | REQ-1 | .bionic/docs/$rd/T5-pr.md | — | — | pending |")"
sed -i '' "s/^base-sha: .*/base-sha: $h/" "$p"
echo '# T5' > "$r/.bionic/docs/$rd/T5-pr.md"
LOG_AT=2026-10-04T12:00:00Z bash -c '. "$1" && proof_event "$2" kind=regression "head=$3" "evidence=$4/floor.log" &&
  for q in evidence adversarial structure; do proof_event "$2" kind=review "head=$3" "evidence=$4/$q.md" "question=$q" \
    reader=w-read result=pass scope=piece || exit 1; done' _ "$S46_LIB" "$p" "$h" "$rd"
poke "$r" tick
printf '%s\n' "$OUT" | /usr/bin/grep '^poker: LANDED ' | sed 's/^poker: //'
LS_EOF
LS_LINES="$(cd "$LS_DIR" && env -u GIT_CEILING_DIRECTORIES bash ls.sh "$BIONIC_SCRIPTS_DIR/tests" 2> ls.err)"
expect_nonempty "ls0 precondition: the tick landed the integrate row and printed its LANDED line" "$LS_LINES"
MG=$(make_repo rmsg-landed yes); mg_row "$MG" w-T5 bionic:senior-implementor row=T5
MG_L="$(run_log "$MG/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md")"
expect_eq "ls0b precondition: on this approved run the arm records a LANDED line with no commit as a free body" "allow|1" \
  "$(mg_sr w-T5 "LANDED T5 — the orchestrator's integrate row")"
LS_V=""
while IFS= read -r LS_L; do [ -n "$LS_L" ] && LS_V="${LS_V}$(mg_sr w-T5 "$LS_L") "; done <<< "$LS_LINES"
expect_eq "ls1 each LANDED line the tick printed, sent to the writer as printed, passes the arm and records no ruling" \
  "$(printf '%s\n' "$LS_LINES" | awk 'NF { printf "allow|0 " }')" "$LS_V"
[ -n "$LS_LINES" ] || tail -20 "$LS_DIR/ls.err"
rm -rf "$LS_DIR"

section "§DURATION-FORMS — hours with minutes and a range in words are read, and an unread line is never called missing"
# fails-when: a readable form is refused, or a line that is there is called missing.
df_run() {  # <name> <duration value>
  REPO=$(make_repo "$1" yes); write_attestation "$REPO" "$SID_A"
  run_gate "$(mk_agent_payload "$SID_A" "$REPO" "${BRIEF_FULL//~25 minutes/$2}" "$1")"
}
df_run rdf1 '1h30m'; df1="$GATE_VERDICT"
df_run rdf2 '90 to 150 minutes'
expect_eq "df1 1h30m and 90 to 150 minutes are read" "allow|allow" "$df1|$GATE_VERDICT"
df_run rdf3 soon
expect_contains "df2 soon is refused as unreadable" "duration cannot be read: 'soon'" "$GATE_REASON"
expect_contains "df2b …with the forms it takes" "1h 30m, 30-40 minutes, 90 to 150 minutes" "$GATE_REASON"
expect_absent "df2c …and is not called missing" "states no time" "$GATE_REASON"
df_run rdf4 '(about 2 hours)'
expect_contains "df3 a line cut to nothing at its bracket is quoted, not called missing" "cannot be read: '(about 2 hours)" "$GATE_REASON"

section "§FILES-UNREAD — a Files: line that reads no path is refused and quoted"
# fails-when: an entry that is no path, or a line holding none, is dropped without a word.
fu_run() {  # <name> <Files value>
  REPO=$(make_repo "$1" yes); write_attestation "$REPO" "$SID_A"
  run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$BRIEF_FULL
Files: $2" "$1")"
}
fu_run rfu1 'lib/a.sh and lib/b.sh'
expect_eq "fu1 an entry that is no path is denied, its row never live" "deny|0" "$GATE_VERDICT|$(roster_rows "$(roster_path "$REPO" "$SID_A")")"
expect_contains "fu1b …and quoted" "Files: no path in 'lib/a.sh and lib/b.sh'" "$GATE_REASON"
fu_run rfu2 'lib/a.sh, the tests beside it'
expect_contains "fu2 an entry dropped from a half-read line is quoted" "no path in 'the tests beside it'" "$GATE_REASON"
fu_run rfu3 ''
expect_contains "fu3 a line holding nothing is refused too" "Files: no path in ''" "$GATE_REASON"
fu_run rfu4 'none, -'
expect_eq "fu4 none and a dash say there are no files" "allow" "$GATE_VERDICT"

finish
