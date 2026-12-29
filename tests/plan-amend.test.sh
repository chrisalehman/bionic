#!/bin/bash
# tests/plan-amend.test.sh — an edited plan approved again: `plan-amend` shows the change and asks, and
# `approve plan` adopts it, the person's act.
#
#   §CANCEL   the reader's answer to a cancel of an approval: every read path counts the plan unapproved after one,
#             and approved again after the approval that follows it.
#   §ASK      plan-amend takes no words, shows the change and adopts nothing; approve plan adopts it only while
#             that ask is open and the plan is the one shown; the amendment names the rows it adopted.
#   §TURN-END the turn's end closes no ask: the amendment's and a step card's stay open past it; the sitrep names the
#             amendment's a change to the plan, approve plan closes it, and no standing approval reaches it; the
#             plan's first approval closes the four step asks.
#   §DOC-AMEND the requirements or the design changed since approval is put as the difference from the approved text,
#             under an ask of its own; its approval names the document and `via=amend`, and the next difference is
#             from the text it approved.
#   §LOGGED   the kept approved text is read only while the standing approval names its sum, so a failed append leaves
#             the earlier approval, its text and the open ask; an approval that names no sum still reads its text.
#   §READERS  an amendment moving a stated allowance is refused, naming the raise verb; after an amendment the budget's
#             text, the kept section check, a changed task's brief and that task's start answer from the amended text
#             (a task registered after approval: brief-file.test.sh KS-8).
#   §ALLOWANCE allowances the plan never stated, a `starts-raise:` line among them, are added by the edit and the
#             amendment, which names them, and the release check reads them; the fix cap, which the raise verb moves
#             unstated, is refused, and so is a starts-raise: line moving a ceiling the approved plan states.
#   §ONE-LIST the verb's parse, the reader of an allowance's value and the amendment follow one function's list.
#   §WALL     a dispatched agent's plan-amend, release and reopen are refused by the Bash wall, as its approve is; so is any verb the table of acts asks.
#   §CAN-RUN  a change that leaves the plan unable to run is refused before it is asked, every fault named and the plan
#             unchanged; a fault the approved plan already showed is noted, unless the change edits its row.
#   §RESUME-OLDER a run whose plan and log 2.9.0 wrote, cut at its plan approval, resumes; a task whose section types no
#             contract label starts with no approval, and the next task, whose section types two, starts once the lines
#             are taken out and the plan amended: one approval.

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
. "$(dirname "$0")/lib/roster-row.sh"
POKER="${BIONIC_HOOKS_DIR}/session-poker.sh"
S46_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/proof.sh"
. "$(dirname "$0")/session-poker.prelude.sh"
PA_LIB="${S46_LIB%/*}"

# pa_lib <lib…> -- <shell text> [<arg>…] -> the text run with those libraries loaded, the args its $1…, in a shell of its own.
pa_lib() {
  local libs=()
  while [ "$1" != -- ]; do libs+=("$1"); shift; done; shift
  bash -c 'l="$1"; n="$2"; shift 2; for x in "${@:1:$n}"; do . "$l/$x" >/dev/null 2>&1 || exit 9; done; shift "$n"; t="$1"; shift; eval "$t"' \
    _ "$PA_LIB" "${#libs[@]}" "${libs[@]}" "$@"
}
pa_repo() { local r; r="$(make_repo "$1")"; ( cd "$r" && git checkout -q -b wave/01-fixture && git commit -q --allow-empty -m base ); printf '%s' "$r"; }
PA_REL=.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md PA_AP='approval|key=step3|'
PA_T3='| T3 | 4 | build | a third row | — | 30 | REQ-1 | lib/c.sh, tests/c.test.sh | — |'
pa_acts() { printf '%s|%s' "$(pa_ev "$1" "$PA_AP")" "$(pa_ev "$1" cancel)"; }
pa_keep() { pa_lib owed.sh -- 'owed_approved_keep "$1"' "$1"; }
pa_in() { local f="$1"; shift; "$@" "$f" > "$f.n" && mv "$f.n" "$f"; }
pa_out() { printf '%s' "$OUT" | /usr/bin/grep -c "$1"; }
pa_ref() { pa_out 'plan-amend.*approve plan'; }
pa_keep_at() { pa_lib owed.sh -- 'bionic_need seal.sh _seal_place && _seal_place "$1" && printf %s "${_SEAL_FILE%.seal}"' "$1"; }
# pa_approved <plan> -> what three readers say of step3: proof_approved's answer, the fill's state list, the kept fold's.
pa_approved() {
  local a f k
  if pa_lib proof.sh -- 'proof_approved "$1" step3' "$1"; then a=yes; else a=no; fi
  f="$(pa_lib reader.sh -- 'reader_fill "$1"' "$1" | sed -n 4p)"
  case "$f" in *'|step3|'*) f=yes ;; *) f=no ;; esac
  k="$(pa_lib reader.sh -- 'reader_kept_read "$1" state "\$1 == \"run\" { print line_kv(\"approved\") }"' "$1")"
  case ",$k," in *,step3,*) k=yes ;; *) k=no ;; esac
  printf '%s|%s|%s' "$a" "$f" "$k"
}

section "§CANCEL: a cancel of an approval is read by every reader as the approval gone, and the approval after it as standing"
# fails-when: a reader keeps the plan approved after its cancel, or keeps it unapproved after the approval that follows.
RC0="$(pa_repo cancel)"
PC0="$(plan_fixture "$RC0/$PA_REL" wave)"
LC0="$(plan_fixture_log "$PC0")"
expect_eq "CN-0 setup: the fixture's plan approval stands in each reader" "yes|yes|yes" "$(pa_approved "$PC0")"
printf 'run/v1|ev=cancel|of=approval|key=step3|at=2026-10-04T01:00:00Z\n' >> "$LC0"; seal_fixture "$PC0" "$LC0"
expect_eq "CN-1 after a cancel of=approval key=step3, no reader holds the plan approved" "no|no|no" "$(pa_approved "$PC0")"
printf 'run/v1|ev=approval|key=step3|by=fixture|said=adopt it|via=amend|at=2026-10-04T01:00:01Z\n' >> "$LC0"; seal_fixture "$PC0" "$LC0"
expect_eq "CN-2 …and after the approval that follows it, each holds it approved again" "yes|yes|yes" "$(pa_approved "$PC0")"

# pa_plan <plan> <head lines> <rows> <sections> -> a plan at 15 in the fixture's shape; pa_run <plan> -> its log at Step 4
# with the plan approved, the approved text kept and the session bound.
pa_plan() {
  mkdir -p "${1%/*}"
  { printf -- '---\ncanonical_sdlc_version: 15\nrigor: double\nscale: wave\nworking-branch: wave/01-fixture\n%s---\n\n# fixture\n\n' "$2"
    plan_fixture_head; printf '%s\n' "$3"; printf '%s' "$4"; printf '\n%s\n' "$PA_TD"; } > "$1"
  plan_fixture_reuse "$1"
}
pa_put() { ta_put "$1" "$2" && plan_fixture_reuse "$1"; }   # <plan> <Tasks lines> -> the rows, each writing one with its reuse line
PA_TD='## Test design

| Requirement | Approach | Criterion | Test type | Test | Fails when |
|---|---|---|---|---|---|
| REQ-1 | a run | AC-1.1 | hermetic | `tests/a.test.sh` | the run is wrong |'
pa_run() {
  local repo="${1%/.bionic/*}"
  printf 'run/v1|ev=step|n=3|at=2026-10-04T00:03:00Z\nrun/v1|ev=approval|key=step3|by=fixture|said=approved|at=2026-10-04T00:05:00Z\nrun/v1|ev=step|n=4|at=2026-10-04T00:06:00Z\n' \
    > "$(run_log "$1")"
  seal_fixture "$1" "$(run_log "$1")"
  pa_keep "$1"
  bind_marker "$repo" "$1"
}
pa_kept() { cksum < "$(pa_lib owed.sh -- 'owed_approved "$1"' "$1")"; }   # <plan> -> the kept approved text's sum
pa_ev() { log_untag < "$(run_log "$1")" 2>/dev/null | /usr/bin/grep -c "^run/v1|ev=$2"; }   # <plan> <ev|fields> -> lines
PA_EARLY=1767261600   # 2026-01-01T10:00:00Z
pa_show() { BIONIC_NOW_EPOCH="${2:-}" poke "$1" plan-amend --why w; }   # <repo> [<epoch of the ask>] -> OUT, RC
pa_words() { poke "$1" plan-amend "$2"; }   # <repo> <words> -> the verb given words
pa_approve() { poke "$1" approve plan; }   # <repo> -> OUT, RC
pa_amend() { pa_show "$1" "$PA_EARLY"; pa_approve "$1"; }   # <repo> -> the change shown, then approved
pa_drawn() { pa_lib owed.sh -- 'owed_drawn approve:amend "$1" "${1%/.bionic/*}"' "$1"; }   # <plan> -> the open ask's plan sum

section "§ASK: plan-amend shows the change and asks; approve plan adopts it while the ask is open and the plan is the one shown (AC-20.1)"
# fails-when: plan-amend takes words; the change is adopted before it is shown, or with the plan moved since; the
# amendment does not name the rows it adopted.
RW="$(pa_repo words)"
PW="$RW/$PA_REL"
pa_plan "$PW" "" '| T1 | 4 | build | the first row | — | 30 | REQ-1 | lib/a.sh, tests/a.test.sh | — |' $'\n## T1 — the first row\n\nRulings: the approved words.\n'
pa_run "$PW"; PW_KEPT="$(pa_kept "$PW")"
pa_show "$RW"
expect_eq "W-1 a plan as approved: plan-amend is refused (exit 1), nothing to show" "1|1" "$RC|$(pa_out 'as approved')"
pa_put "$PW" '| T2 | 4 | build | the second row | — | 30 | REQ-1 | lib/b.sh, tests/b.test.sh | — |'
pa_approve "$RW"
expect_eq "W-2a the change before it is shown adopts nothing: approve plan is refused (exit 1), the kept copy and the approvals unchanged" \
  "1|$PW_KEPT|1|0" "$RC|$(pa_kept "$PW")|$(pa_acts "$PW")"
pa_words "$RW" 'ok'
expect_eq "W-2 plan-amend given words is refused (exit 2), the kept copy and the approvals unchanged" \
  "2|$PW_KEPT|1|0" "$RC|$(pa_kept "$PW")|$(pa_acts "$PW")"
expect_eq "W-2b …and the refusal names the two acts" "1|1" \
  "$(pa_out 'plan-amend takes --why')|$(pa_out 'is recorded by approve plan')"
pa_show "$RW"
expect_eq "W-3 plan-amend shows the change (exit 0) and adopts nothing: the kept copy and the approvals unchanged, one ask holding the plan's sum" \
  "0|$PW_KEPT|1|0|$(cksum < "$PW")" "$RC|$(pa_kept "$PW")|$(pa_acts "$PW")|$(pa_drawn "$PW")"
expect_contains "W-3b …printing what changed against the kept copy" "+| T2 | 4 | build | the second row |" "$OUT"
cp "$PW" "$TMPROOT/pw.shown"; pa_put "$PW" "$PA_T3"
pa_approve "$RW"
expect_eq "W-6 a plan moved since the ask is refused (exit 1), naming plan-amend to show it again; the kept copy unchanged, the ask open" \
  "1|1|$PW_KEPT|$(cksum < "$TMPROOT/pw.shown")" "$RC|$(pa_out 'plan-amend')|$(pa_kept "$PW")|$(pa_drawn "$PW")"
cp "$TMPROOT/pw.shown" "$PW"
pa_approve "$RW"
expect_eq "W-7 with the ask open, approve plan adopts the plan as shown (exit 0): the kept copy is the plan, the ask closed by it" \
  "0|$(cksum < "$PW")||1" "$RC|$(pa_kept "$PW")|$(pa_drawn "$PW")|$(pa_ev "$PW" "ask|key=approve:amend|reply=approve plan|")"
expect_eq "W-7b …the approval cancelled once, and one approval by the amendment, naming the row it added, with the version" "1|1|2" \
  "$(pa_ev "$PW" 'cancel|of=approval|key=step3|')|$(pa_ev "$PW" "approval|key=step3|by=[^|]*|sum=[^|]*|via=amend|first=2026-10-04T00:05:00Z|added=T2|v=[0-9]")|$(pa_ev "$PW" "$PA_AP")"
expect_eq "W-7c …and the plan stands approved" "yes|yes|yes" "$(pa_approved "$PW")"
expect_eq "W-8 the plan's approval time stays the first approval's, so the run's window does not move" \
  "$(pa_lib time.sh -- 'iso_epoch 2026-10-04T00:05:00Z')" \
  "$(pa_lib proof.sh owed.sh -- 'proof_facts_at "$1" >/dev/null && owed_approved_ready' "$PW")"
expect_eq "W-8b …in the kept fold too, whose asks and counts since the approval read it" \
  "$(pa_lib time.sh -- 'iso_epoch 2026-10-04T00:05:00Z')" \
  "$(pa_lib reader.sh -- 'reader_kept_read "$1" state "\$1 == \"run\" { print line_kv(\"step3\") }"' "$PW")"
pa_approve "$RW"
expect_eq "W-9 with no ask open, approve plan over the plan as approved answers already done (exit 0), nothing appended" "0|1|2" \
  "$RC|$(pa_out 'already done')|$(pa_ev "$PW" "$PA_AP")"

section "§TURN-END: the turn's end closes no ask, so the amendment's stays open until approve plan closes it"
# fails-when: the Stop that ends the turn closes an ask once the plan reads approved, so approve plan adopts nothing
# (TE-1, TE-2, TE-3); the sitrep names the amendment no change to the plan (TE-1b);
# approve plan's close of it is not its own (TE-2, TE-3); a standing approval answers it, or one reaching it
# is given (TE-1, TE-4); the plan's first approval leaves a step card's ask open or asks an amendment (TE-5).
pa_ask() {  # <plan> <key> [<plan sum>] -> the key asked, as a card asks it, at PA_EARLY
  pa_lib owed.sh -- 'OWED_ROOT="${1%/.bionic/*}" OWED_PLAN="$1" OWED_SID="$2" BIONIC_NOW_EPOCH="$3" owed_open --answers approved "$4" t q "$5"' \
    "$1" "$SID" "$PA_EARLY" "$2" "${3:-}" >/dev/null
}
pa_open() { pa_lib owed.sh -- 'owed_list_plan "$1" "${1%/.bionic/*}"' "$1" | cut -f1 | LC_ALL=C sort | paste -sd' ' -; }   # <plan> -> its open keys
pa_stop() {  # <repo> -> the Stop hook run as the turn's end
  : > "$TMPROOT/pa-stop.jsonl"
  jq -nc --arg c "$1" --arg s "$SID" --arg t "$TMPROOT/pa-stop.jsonl" \
    '{session_id:$s,transcript_path:$t,cwd:$c,hook_event_name:"Stop",stop_hook_active:false,background_tasks:[]}' \
    | ( cd "$1" && env CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/stop.sh" ) >/dev/null 2>&1
}
RT="$(pa_repo turnend)"; PT="$RT/$PA_REL"
pa_plan "$PT" "" '| T1 | 4 | build | the first row | — | 30 | REQ-1 | lib/a.sh, tests/a.test.sh | — |' ''
pa_run "$PT"
printf 'run/v1|ev=approval|key=standing.1|by=fixture|scope=approval:a*|said=approved|at=2026-10-04T00:07:00Z\n' >> "$(run_log "$PT")"
seal_fixture "$PT" "$(run_log "$PT")"
pa_put "$PT" '| T2 | 4 | build | the second row | — | 30 | REQ-1 | lib/b.sh, tests/b.test.sh | — |'
pa_show "$RT" "$PA_EARLY"; TE_RC="$RC"
pa_ask "$PT" approve:step2
pa_stop "$RT"
expect_eq "TE-1 plan-amend asks (exit 0); the Stop that ends the turn leaves it open on the plan's sum, and a step card's ask beside it, answered by no standing approval" \
  "0|approve:amend approve:step2|$(cksum < "$PT")|0" \
  "$TE_RC|$(pa_open "$PT")|$(pa_drawn "$PT")|$(pa_ev "$PT" 'approval|key=amend|')"
pa_lib owed.sh -- 'OWED_ROOT="${1%/.bionic/*}" OWED_PLAN="$1" owed_close approve:step2 fixture' "$PT"
poke "$RT" sitrep
expect_contains "TE-1b …and the sitrep shows it as the change to the plan, holding the person" \
  "ask: key=approve:amend holds=the change to the plan title=approval: an amendment of the plan raised=" "$OUT"
pa_approve "$RT"
expect_eq "TE-2 after it approve plan adopts the change (exit 0): the plan kept as approved, nothing open, the amendment's ask closed by that act" \
  "0|$(cksum < "$PT")||1|1" \
  "$RC|$(pa_kept "$PT")|$(pa_open "$PT")|$(pa_ev "$PT" "ask|key=approve:amend|reply=approve plan|")|$(pa_ev "$PT" "approval|key=step3|.*|via=amend|")"
pa_put "$PT" "$PA_T3"
pa_show "$RT" "$PA_EARLY"; pa_stop "$RT"; TE_OPEN="$(pa_open "$PT")"
pa_approve "$RT"
expect_eq "TE-3 the same again: open past the turn's end, then adopted (exit 0), each closed by approve plan" \
  "approve:amend|0|$(cksum < "$PT")|2" \
  "$TE_OPEN|$RC|$(pa_kept "$PT")|$(pa_ev "$PT" "ask|key=approve:amend|.*reply=approve plan|")"
pa_put "$PT" '| T4 | 4 | build | the deploy | approval:deploy | 30 | REQ-1 | lib/d.sh | — |'
BIONIC_NOW_EPOCH="$PA_EARLY" poke "$RT" standing give 'approval:deploy'; TE_RC="$RC"
BIONIC_NOW_EPOCH="$PA_EARLY" poke "$RT" standing give 'approval:deploy,amend'
expect_eq "TE-4 an early yes is asked for the deploy row (exit 0), but one naming the amendment's key is refused (exit 1), naming a change to the plan, and nothing more is asked" \
  "0|1|1|1" "$TE_RC|$RC|$(pa_out 'reaches a change to the plan')|$(pa_ev "$PT" 'ask|key=approve:standing\.')"
RF="$(pa_repo first)"; PF="$RF/$PA_REL"
pa_plan "$PF" $'fix-forecast: 3\n' '| T1 | 4 | build | the first row | — | 30 | REQ-1 | lib/a.sh, tests/a.test.sh | — |' $'\n## Goal\n\nThe plan first approved.\n'
printf 'run/v1|ev=step|n=3|at=2026-10-04T00:03:00Z\n' > "$(run_log "$PF")"; seal_fixture "$PF" "$(run_log "$PF")"; bind_marker "$RF" "$PF"
for k in 0 1 2; do pa_ask "$PF" "approve:step$k"; done; pa_ask "$PF" approve:step3 "$(cksum < "$PF")"; TF_OPEN="$(pa_open "$PF")"
pa_approve "$RF"
expect_eq "TE-5 CONTROL the plan's first approval is as it was (exit 0): the four step asks closed by it, and no amendment asked" \
  "approve:step0 approve:step1 approve:step2 approve:step3|0|yes|yes|yes||4|0" \
  "$TF_OPEN|$RC|$(pa_approved "$PF")|$(pa_open "$PF")|$(pa_ev "$PF" 'ask|key=approve:step[0-3]|.*reply=approve plan|')|$(pa_ev "$PF" 'ask|key=approve:amend|')"

section "§DOC-AMEND: requirements or a design changed since approval are put as what changed in them, under an ask that stays open until the person's answer (AC-36.1, AC-36.2)"
# fails-when: the put prints the document's facts again or leaves out a changed line (DA-1, DA-8); its ask is the step
# card's, so the next step's put or the plan's approval closes it unanswered (DA-7), or a turn's end does (DA-2); the
# approval names no document, or keeps a plan nobody approved (DA-3, DA-8b); the next difference is from a text other
# than the one approved last (DA-4, DA-5); with no kept text nothing says why the whole is shown (DA-6); a document put
# back as approved leaves its ask open (DA-9); the close leaves the texts behind (DA-10).
mkdir -p "$TMPROOT/da-bin"; printf '%s\n' '{"result": "{\"ok\": true}"}' > "$TMPROOT/da-bin/reply"
printf '#!/bin/sh\ncat "${0%%/*}/reply"\n' > "$TMPROOT/da-bin/claude"; chmod +x "$TMPROOT/da-bin/claude"
DA_PATH="$PATH"; PATH="$TMPROOT/da-bin:$PATH"; DA_BOUND="$POKE_BOUND"; POKE_BOUND=180
da_run() {  # <label> <step> -> RD, PD, DR, DS: a repository at that step, its plan, requirements and design, nothing approved
  RD="$(pa_repo "$1")"; PD="$RD/$PA_REL"; DS="${PD%/plans/*}/specs/epic-99-fixture/wave-01-fixture"; DR="$DS.requirements.md"; DS="$DS.spec.md"
  pa_plan "$PD" $'fix-forecast: 3\n' '| T1 | 4 | build | the first row | — | 30 | REQ-1 | lib/a.sh, tests/a.test.sh | — |' $'\n## Goal\n\nThe plan first approved.\n'
  plan_fixture_requirements "$DR"; plan_fixture_spec "$DS"
  printf 'run/v1|ev=step|n=%s|at=2026-01-01T09:00:00Z\n' "$2" > "$(run_log "$PD")"; seal_fixture "$PD" "$(run_log "$PD")"; bind_marker "$RD" "$PD"
}
da_log() { printf 'run/v1|%s\n' "$@" >> "$(run_log "$PD")"; seal_fixture "$PD" "$(run_log "$PD")"; }
da_put() { BIONIC_NOW_EPOCH="$PA_EARLY" poke "$RD" put "$1"; }
da_say() { pa_in "$DR" sed "s/^It holds.*\$/It holds$1./"; }   # <words> -> the one sentence of the requirements ends on them
da_diff() { printf '%s\n' "$OUT" | /usr/bin/grep '^[-+][^-+]' | paste -sd'~' -; }   # -> the difference's changed lines
da_at() { pa_lib owed.sh -- 'owed_drawn "$2" "$1" "${1%/.bionic/*}"' "$PD" "$1"; }   # <key> -> the sum its open ask holds
da_facts() { pa_out '^REQ-1 says: '; }
da_kept() { ls "$(pa_keep_at "$PD")".approved.* 2>/dev/null | wc -l | tr -d ' '; }
DA_K=approve:step1.amend
da_run doc-amend 1; da_put step1; DA_F="$(da_facts)"; poke "$RD" approve step1
expect_eq "DA-0 CONTROL the first put prints the requirements' facts, and their first approval (exit 0) names the plan's sum and theirs, no amendment" "1|0|1|0|" \
  "$DA_F|$RC|$(pa_ev "$PD" "approval|key=step1|by=[^|]*|sum=$(cksum < "$PD")|doc=$(cksum < "$DR")|v=")|$(pa_ev "$PD" 'approval|.*via=amend')|$(pa_open "$PD")"
da_log 'ev=step|n=3|at=2026-10-04T00:03:00Z' 'ev=approval|key=step3|by=fixture|said=approved|at=2026-10-04T00:05:00Z' 'ev=step|n=4|at=2026-10-04T00:06:00Z'; pa_keep "$PD"
DA_SUM="$(cksum < "$PD")"; da_say ' twice'; da_put step1
expect_eq "DA-1 one line changed at Step 4, the plan approved: put step1 (exit 0) prints that line as a difference and no fact again, and asks once, under a key of its own, at the changed sum" \
  "0|-It holds.~+It holds twice.|0|1|$DA_K|$(cksum < "$DR")" "$RC|$(da_diff)|$(da_facts)|$(pa_out '^question: .*this change to the requirements')|$(pa_open "$PD")|$(da_at "$DA_K")"
pa_stop "$RD"; pa_stop "$RD"; DA_O="$(pa_open "$PD")"; da_put step1; poke "$RD" sitrep
expect_eq "DA-2 …the ask outlives two turns' ends, a second put opens no other, and the sitrep says what it holds" "$DA_K|1|1" \
  "$DA_O|$(pa_ev "$PD" "ask|key=$DA_K|")|$(pa_out "ask: key=$DA_K holds=the change to the requirements ")"
pa_put "$PD" "$PA_T3"; poke "$RD" approve step1
expect_eq "DA-3 approve step1 (exit 0) records one approval naming the requirements' new sum and via=amend, and closes the ask; the plan edited meanwhile is not kept as approved" \
  "0|1||$DA_SUM" "$RC|$(pa_ev "$PD" "approval|key=step1|by=[^|]*|doc=$(cksum < "$DR")|via=amend|")|$(pa_open "$PD")|$(pa_kept "$PD")"
da_say ' thrice'; da_put step1; DA_D="$RC|$(da_diff)"
export TYPED_THEN="chmod 444 '$(run_log "$PD")'"; poke "$RD" approve step1; unset TYPED_THEN; DA_RC="$RC"; chmod 644 "$(run_log "$PD")"
expect_eq "DA-4 changed again, the difference is from the amended text; an approval that cannot be written is refused (exit 2) and leaves the ask open" \
  "0|-It holds twice.~+It holds thrice.|2|$DA_K" "$DA_D|$DA_RC|$(pa_open "$PD")"
da_say ' four times'; da_put step1
expect_eq "DA-5 …and the text it did not approve is not compared with" "0|-It holds twice.~+It holds four times." "$RC|$(da_diff)"
poke "$RD" approve step1; DA_A="$RC"; rm -f "$(pa_keep_at "$PD")".approved.*; da_say ' five times'; da_put step1
expect_eq "DA-6 with no approved text kept the whole is put, saying why, under the same ask" "0|0|1|1|$DA_K" \
  "$DA_A|$RC|$(da_facts)|$(pa_out 'no text of its approval is kept')|$(pa_open "$PD")"
poke "$RD" approve step1; da_say ' six times'; da_put step1
expect_eq "DA-6b …and its approval keeps the text the next difference is from" "0|-It holds five times.~+It holds six times." "$RC|$(da_diff)"
da_say ' five times'; da_put step1
expect_eq "DA-9 put back as approved, there is nothing to ask: the put says settled (exit 0) and closes the ask" "0|1|" "$RC|$(pa_out settled)|$(pa_open "$PD")"
DA_N="$(da_kept)"; pa_lib log.sh -- 'log_copy_drop "$1"' "$PD"
expect_eq "DA-10 the close's drop of the run's copies takes the kept texts too" "yes|0" "$([ "$DA_N" -gt 0 ] && echo yes)|$(da_kept)"
da_run doc-early 1; da_put step1; poke "$RD" approve step1; da_say ' twice'; da_put step1; da_log 'ev=step|n=2|at=2026-10-04T00:02:00Z'
da_put step2; DA_O="$(pa_open "$PD")"; poke "$RD" approve step2; da_log 'ev=step|n=3|at=2026-10-04T00:03:00Z'
da_put plan; DA_SUM="$(cksum < "$PD")"; poke "$RD" approve plan
expect_eq "DA-7 the requirements' ask is closed by neither the design's put nor the plan's approval (exit 0)" "$DA_K approve:step2|0|$DA_K" "$DA_O|$RC|$(pa_open "$PD")"
da_run doc-design 2; da_log "ev=approval|key=step1|by=fixture|said=approved|doc=$(cksum < "$DR")|at=2026-01-01T09:30:00Z"
da_put step2; poke "$RD" approve step2; DA_SUM="$(cksum < "$PD")"; pa_in "$DS" sed 's/^One design\.$/One smaller design./'; pa_put "$PD" "$PA_T3"; da_put step2
expect_eq "DA-8 the design the same way: its changed line, the check's answer to it, and one ask of its own" "0|-One design.~+One smaller design.|1|approve:step2.amend" \
  "$RC|$(da_diff)|$(pa_out "the design's check: .* passes")|$(pa_open "$PD")"
poke "$RD" approve step2
expect_eq "DA-8b …approved (exit 0) as the design's, the plan still kept as its last approval kept it" "0|1||$DA_SUM" \
  "$RC|$(pa_ev "$PD" "approval|key=step2|by=[^|]*|doc=$(cksum < "$DS")|via=amend|")|$(pa_open "$PD")|$(pa_kept "$PD")"
PATH="$DA_PATH"; POKE_BOUND="$DA_BOUND"

section "§LOGGED: the kept text is read as approved only while the standing approval names its sum (AC-20.2)"
# fails-when: an approval names no sum of the text it adopted; a kept text no standing approval names is read as
# approved; an append that fails leaves the amended text kept or the ask closed, so the approval cannot be given again;
# an approval written before approvals named a sum stops reading its kept text; a keep that fails writes the approval.
RL="$(pa_repo logged)"
PL="$RL/$PA_REL"
pa_plan "$PL" "" '| T1 | 4 | build | the first row | — | 30 | REQ-1 | lib/a.sh, tests/a.test.sh | — |' ''
pa_run "$PL"; PL_KEPT="$(pa_kept "$PL")"
expect_eq "L-1 an approval that names no sum, as every approval before this did, still reads its kept text: the plan as approved" \
  "$(cksum < "$PL")|0" "$PL_KEPT|$(pa_ev "$PL" 'approval|key=step3|.*|sum=')"
pa_put "$PL" '| T2 | 4 | build | the second row | — | 30 | REQ-1 | lib/b.sh, tests/b.test.sh | — |'
pa_show "$RL" "$PA_EARLY"; PL_LOG="$(run_log "$PL")"
export TYPED_THEN="chmod 444 '$PL_LOG'"; pa_approve "$RL"; unset TYPED_THEN; PL_RC="$RC"; chmod 644 "$PL_LOG"
expect_eq "L-2 an approval whose append to the log fails is refused (exit 2): the earlier approval stands uncancelled, its text the kept one read, the ask open on the plan's sum" \
  "2|1|0|$PL_KEPT|$(cksum < "$PL")" "$PL_RC|$(pa_acts "$PL")|$(pa_kept "$PL")|$(pa_drawn "$PL")"
pa_approve "$RL"
expect_eq "L-3 …so the person's approval is given again (exit 0): the plan kept as approved, the ask closed, the new approval naming the sum of the text it adopted" \
  "0|$(cksum < "$PL")||1" "$RC|$(pa_kept "$PL")|$(pa_drawn "$PL")|$(pa_ev "$PL" "approval|key=step3|.*|sum=$(cksum < "$PL")|")"
cp "$PL" "$TMPROOT/pl.adopted"
pa_put "$PL" "$PA_T3"
pa_keep "$PL"
expect_eq "L-4 a kept text no standing approval names is not read as approved: the edited plan kept by hand reads as none kept (2)" \
  "2" "$(pa_lib owed.sh -- 'owed_approved "$1" >/dev/null; echo $?' "$PL")"
cp "$TMPROOT/pl.adopted" "$PL"; pa_keep "$PL"
expect_eq "L-4b CONTROL …and the adopted text kept again is read again" "0|$(cksum < "$PL")" \
  "$(pa_lib owed.sh -- 'owed_approved "$1" >/dev/null; echo $?' "$PL")|$(pa_kept "$PL")"
pa_put "$PL" "$PA_T3"
pa_show "$RL" "$PA_EARLY"
PL_AT="$(pa_keep_at "$PL")"; mkdir -m 555 "$PL_AT.approving"; pa_approve "$RL"; rmdir "$PL_AT.approving"
expect_eq "L-5 a keep made to fail refuses the approval (exit 2), saying so: nothing appended, the adopted text still read" \
  "2|1|2|1|$(cksum < "$TMPROOT/pl.adopted")" "$RC|$(pa_out 'could not be kept')|$(pa_acts "$PL")|$(pa_kept "$PL")"

section "§READERS: an amendment moves no stated allowance, and after one every reader of the approved text answers from the amended one (AC-20.2)"
# fails-when: an amendment moves an allowance the approved plan states, so the allowance has two writers; the kept copy
# is not rewritten, so the changed task's brief and start are refused as differing from what was approved; with no
# kept text an allowance is read from the plan as it stands.
RR="$(make_repo readers)"; ( cd "$RR" && printf '.bionic\n' > .gitignore && git add .gitignore && git commit -qm base && git checkout -q -b wave/01-fixture ) >/dev/null 2>&1
PR="$RR/$PA_REL"
pa_plan "$PR" $'overrun-code: 100\n' \
  $'| T1 | 4 | build | The changed row. Its section changes after approval. | — | 30 | REQ-1 | lib/a.sh, tests/a.test.sh | — |\n| T2 | 4 | build | the row left | — | 30 | REQ-1 | lib/b.sh, tests/b.test.sh | — |' \
  $'\n## T1 — the changed row\n\nRulings: the approved words.\n'
pa_run "$PR"
pa_in "$PR" sed -e 's/^overrun-code: 100$/overrun-code: 200/' -e 's/^Rulings: the approved words\.$/Rulings: the amended words./'
pa_bud() { pa_lib plan-read.sh -- 'allowance_value "$1" overrun-code' "$PR"; }
pa_kept_check() { pa_lib units.sh -- 'units_section_kept "$1" "$2"; echo "$?:$UNITS_KEPT"' "$PR" "$1"; }
RR_BUD="$(pa_bud)"; RR_KEPT="$(pa_kept_check T1)"; poke "$RR" brief T1 pa-T1
expect_eq "R-1 CONTROL before the amendment: the budget reads 100, and T1's edited section is refused" \
  "100 approved|1:approved|1" "$RR_BUD|$RR_KEPT|$RC"
pa_show "$RR" "$PA_EARLY"
expect_eq "R-2 an amendment moving overrun-code, which the approved plan states, from 100 to 200 is refused (exit 1), naming it and the raise verb; nothing is asked" \
  "1|1|" "$RC|$(pa_out "overrun-code.*approve raise overrun-code --to <n> --adds <minutes>\. Nothing was asked")|$(pa_drawn "$PR")"
pa_approve "$RR"
expect_eq "R-2b …and approve plan adopts nothing (exit 1): the budget still reads 100" "1|100 approved" "$RC|$(pa_bud)"
pa_in "$PR" sed 's/^overrun-code: 200$/overrun-code: 100/'
pa_amend "$RR"
expect_eq "R-3 with the allowance as stated, the amendment is adopted (exit 0), and the budget reads 100, as approved" "0|100 approved" "$RC|$(pa_bud)"
expect_eq "R-4 the kept section check holds T1's amended section as approved" "0:approved" "$(pa_kept_check T1)"
poke "$RR" brief T1 pa-T1
expect_eq "R-5 the changed task's brief renders (exit 0), its judgment the amended words" "0|Rulings: the amended words.
$PLAN_FIXTURE_REUSE" \
  "$RC|$(awk '/^## Judgment/ { f = 1; next } f && NF' "$RR/.bionic/docs/record/wave-01-fixture/briefs/pa-T1.md")"
poke "$RR" start T1 --role bionic:implementor; [ "$RC" = 0 ] || printf '%s\n' "$OUT" | sed 's/^/  start: /'
expect_eq "R-6 that task starts (exit 0): its brief carries the amended words and its tree is made" "0|1|wt/01-T1" \
  "$RC|$(/usr/bin/grep -c '^Rulings: the amended words\.$' "$RR/.bionic/docs/record/wave-01-fixture/briefs/T1.md")|$(git -C "$RR/.worktrees/01-T1" rev-parse --abbrev-ref HEAD 2>&1)"
pa_in "$PR" sed 's/^overrun-code: 100$/overrun-code: 300/'; PR_AT="$(pa_keep_at "$PR")"; mv "$PR_AT.approved" "$PR_AT.approving"
expect_eq "R-7 overrun-code edited to 300 by hand, the approved text kept only as the copy made before its approval: the budget reads 100" "100 approved" "$(pa_bud)"
rm -f "$PR_AT.approving"; poke "$RR" approve raise overrun-code --to 400 --adds 0
expect_eq "R-8 with no kept text, the budget is not read and a raise is refused (exit 1), naming plan-amend then approve plan" \
  "|1|1|0|0" "$(pa_bud)|$RC|$(pa_ref)|$(pa_ev "$PR" raise)|$(pa_out 'No such file')"
poke "$RR" brief T1 pa-T1
expect_eq "R-8b …T1's brief is refused alike (exit 1)" "3:|1|1" "$(pa_kept_check T1)|$RC|$(pa_ref)"
OUT="$(cd "$RR" && bash -c '. "$1/run.sh" && . "$1/plan-read.sh" && plan_size_net "$2"' _ "$PA_LIB" "$PR" 2>&1)"; RC=$?
expect_eq "R-8c …and plan_size_net (exit 2)" "2|1" "$RC|$(pa_ref)"
pa_amend "$RR"
expect_eq "R-9 …and that way back approves the plan as it stands (exit 0): the budget reads 300" "0|300 approved" "$RC|$(pa_bud)"

section "§ALLOWANCE: allowances the plan never stated are added by the edit and the amendment, which names them, and the release check reads them (AC-20.3)"
# fails-when: the release check reads the allowance from the first approval only; adding it needs an edit of a file
# other than the plan; the amendment does not name what it added.
RA="$(pa_repo allowance)"
PA="$RA/$PA_REL"
pa_plan "$PA" "" '| T1 | 4 | build | the row | — | 30 | REQ-1 | lib/a.sh, tests/a.test.sh | — |' ''
pa_run "$PA"
# The release check's own read of the approved text, taken from its file whole.
eval "$(awk '/^approved_text\(\) \{/ { f = 1 } f { print } f && /^}/ { exit }' "$BIONIC_SCRIPTS_DIR/tests/lib/release-check.sh")"
HERE="$BIONIC_SCRIPTS_DIR/tests/lib"
pa_starts() { BIONIC_CHECK_PROJECT="$RA" approved_text | /usr/bin/grep -cxF 'starts-raise: tick 484'; }
pa_files() { ( cd "$RA" && find . -path ./.git -prune -o -path ./.bionic/tmp -prune -o -type f -print | LC_ALL=C sort | while IFS= read -r f; do cksum "$f"; done ); }
expect_eq "A-0 setup: the release check reads the approved text" "1" "$(BIONIC_CHECK_PROJECT="$RA" approved_text | /usr/bin/grep -c '^| T1 ')"
pa_in "$PA" awk '{ print } /^working-branch: / { print "starts-raise: tick 484"; print "overrun-tools: 500" }'
RA_FILES="$(pa_files | /usr/bin/grep -v 'wave-01-fixture.plan.md$')"
expect_eq "A-2 CONTROL the line added by the edit alone is not read" "0" "$(pa_starts)"
pa_amend "$RA"
expect_eq "A-3 once adopted (exit 0), the release check reads starts-raise: tick 484 from the approved text" "0|1" "$RC|$(pa_starts)"
expect_eq "A-4 …the amendment names the two allowances it added" "1" \
  "$(pa_ev "$PA" 'approval|key=step3|.*|via=amend|.*|allowances=overrun-tools,starts-raise tick|')"
expect_eq "A-5 …and no file but the plan was written by hand or by the verb in the project" "$RA_FILES" "$(pa_files | /usr/bin/grep -v 'wave-01-fixture.plan.md$')"
pa_in "$PA" sed 's/^starts-raise: tick 484$/starts-raise: tick 4840/'
pa_show "$RA" "$PA_EARLY"
expect_eq "A-6 a starts-raise: line moving a ceiling the approved plan states, tick 484 to 4840, is refused (exit 1) by name, saying what can move it; nothing is asked" \
  "1|1|1|" "$RC|$(pa_out 'starts-raise tick from 484 to 4840')|$(pa_out 'next run.s plan')|$(pa_drawn "$PA")"
pa_in "$PA" /usr/bin/grep -v '^starts-raise: tick 4840$'
pa_show "$RA" "$PA_EARLY"
expect_eq "A-6b …and one taking the stated line out is refused (exit 1) as moved to none" "1|1|" \
  "$RC|$(pa_out 'starts-raise tick from 484 to none')|$(pa_drawn "$PA")"
pa_in "$PA" awk '{ print } /^working-branch: / { print "starts-raise: tick 484"; print "starts-raise: card 700" }'
pa_amend "$RA"
expect_eq "A-7 …while a line for a command the plan never named is added (exit 0), and the amendment names it" "0|1" \
  "$RC|$(pa_ev "$PA" 'approval|key=step3|.*|via=amend|.*|allowances=starts-raise card|')"

section "§ONE-LIST: which allowances move only by the raise verb is one function, read by the verb's parse, the reader of an allowance's value and the amendment (AC-20.3, AC-16.1)"
# fails-when: one of the three keeps a list of its own, so an allowance added to the one function is admitted by two of
# them and not the third. The plant adds extra-cap to the function in a copy of the plugin, and all three must follow.
PO_T="$TMPROOT/plant"; mkdir -p "$PO_T/payload"; cp -R "$BIONIC_HOOKS_DIR" "$PO_T/hooks"; cp -R "$BIONIC_SCRIPTS_DIR/payload/scripts" "$PO_T/payload/scripts"
cp -R "$BIONIC_SCRIPTS_DIR/payload/.claude-plugin" "$PO_T/payload/.claude-plugin" 2>/dev/null
PO_PR="$PO_T/payload/scripts/lib/plan-read.sh"
pa_in "$PO_PR" sed 's/^  for n in size-room passes overrun-/  for n in size-room passes extra-cap overrun-/'
expect_eq "OL-0 setup: the plant reaches the one function's list" "1" "$(/usr/bin/grep -c '^  for n in size-room passes extra-cap overrun-' "$PO_PR")"
RP="$(pa_repo onelist)"
PP="$RP/$PA_REL"
pa_plan "$PP" $'extra-cap: 5\noverrun-code: 100\n' '| T1 | 4 | build | the row | — | 30 | REQ-1 | lib/a.sh, tests/a.test.sh | — |' ''
pa_run "$PP"; cp "$(pa_lib owed.sh -- 'owed_approved "$1"' "$PP")" "$TMPROOT/pp.kept"
sed -e 's/^extra-cap: 5$/extra-cap: 6/' -e 's/^overrun-code: 100$/overrun-code: 101/' "$TMPROOT/pp.kept" > "$PP"
po_three() {  # <lib dir> <poker> -> the parse's answer to extra-cap, its value, and the amendment's moves, as `<parse>|<value>|<moved>`
  local p v m
  p="$( cd "$RP" && env CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$2" approve raise extra-cap --to 5 --adds 0 2>&1; echo "rc=$?" )"
  case "$p" in *'approve raise takes'*rc=2) p=refused ;; *rc=[01]) p=admitted ;; *) p="other: $p" ;; esac
  v="$(bash -c '. "$1/plan-read.sh" >/dev/null 2>&1 && allowance_value "$2" extra-cap' _ "$1" "$PP")" || v=none
  m="$(bash -c '. "$1/plan-read.sh" >/dev/null 2>&1 && allowance_amended "$2" "$3"' _ "$1" "$PP" "$TMPROOT/pp.kept" | awk -F'\t' '$1 == "moved" { printf "%s%s", (n++ ? "," : ""), $2 }')"
  printf '%s|%s|%s' "$p" "$v" "$m"
}
expect_eq "OL-1 the shipped function holds no extra-cap: the parse refuses it, its value reads none, and the amendment moves only overrun-code" \
  "refused|none|overrun-code" "$(po_three "$PA_LIB" "$POKER")"
expect_eq "OL-2 with extra-cap added to the one function alone, all three hold it: the parse admits it, its value reads the approved 5, and the amendment moves it" \
  "admitted|5 approved|extra-cap,overrun-code" "$(po_three "$PO_T/payload/scripts/lib" "$PO_T/hooks/session-poker.sh")"

section "§CAN-RUN: a change that leaves the plan unable to run is refused before it is asked, every fault named (AC-10.3)"
# fails-when: a change that removes every criterion is shown and asked, or only the first approval runs the check.
RCR="$(pa_repo can-run)"; PCR="$RCR/$PA_REL"
PCR_F='| T2 | 5 | test | the full run | T1 | 30 | REQ-1 | record/T2.md | record/T2.md |'
pa_plan "$PCR" $'regression: yes\n' '| T1 | 4 | build | the first row | — | 30 | REQ-1 | lib/a.sh, tests/a.test.sh | — |'$'\n'"$PCR_F" ''
pa_run "$PCR"; PCR_KEPT="$(pa_kept "$PCR")"
pa_in "$PCR" /usr/bin/grep -vF "$PCR_F"; PCR_SUM="$(cksum < "$PCR")"
pa_show "$RCR"
expect_eq "CR-1 a change that removes the last test row is shown and asked (exit 0), no fault named; the plan and the kept copy unchanged" \
  "0|0|$PCR_SUM|$PCR_SUM|$PCR_KEPT" "$RC|$(pa_out 'add a test row')|$(pa_drawn "$PCR")|$(cksum < "$PCR")|$(pa_kept "$PCR")"
pa_put "$PCR" "$PCR_F"; pa_in "$PCR" sed '/^## Test design$/,$d'
pa_show "$RCR"
expect_eq "CR-2 a change that removes every criterion is refused (exit 1), naming the fix, and asks nothing: the ask CR-1 opened stands" "1|1|$PCR_SUM" \
  "$RC|$(pa_out '^the design holds no criteria: add its ## Test design table')|$(pa_drawn "$PCR")"
printf '\n%s\n' "$PA_TD" >> "$PCR"; pa_put "$PCR" '| T3 | 4 | build | a third row | — | 30 | REQ-1 | lib/c.sh, tests/c.test.sh | — |'
pa_show "$RCR"
expect_eq "CR-3 control: a change that keeps both is shown and asked (exit 0)" "0|$(cksum < "$PCR")" "$RC|$(pa_drawn "$PCR")"
# An approved plan was judged at its approval: a fault it already showed is noted, unless the change edits its row.
RCS="$(pa_repo can-run-since)"; PCS="$RCS/$PA_REL"
pa_plan "$PCS" $'walk: required\n' '| T1 | 4 | build | the first row | — | 30 | REQ-1 | lib/a.sh, tests/a.test.sh | — |'$'\n''| T2 | 5 | verify | the floor | T1 | 30 | REQ-1 | — | — |' ''
pa_run "$PCS"; pa_put "$PCS" "$PA_T3"
pa_show "$RCS"
expect_eq "CR-4 a change beside two faults the approved plan showed is asked (exit 0), each fault printed as a note" "0|$(cksum < "$PCS")|1|1|0" \
  "$RC|$(pa_drawn "$PCS")|$(pa_out 'note — .*walk: required and holds no task of the kind walk')|$(pa_out 'note — .*T2: a verify row.s Files name no record')|$(pa_out REFUSED)"
pa_in "$PCS" sed 's/| the floor |/| the floor, run twice |/'
pa_show "$RCS"
expect_eq "CR-5 …and a change that edits the faulty row is refused (exit 1), naming its fault and not the walk's" "1|1|0" \
  "$RC|$(pa_out '^T2: a verify row.s Files name no record')|$(pa_out 'walk: required')"

section "§WALL: plan-amend is the orchestrator's verb, refused to a dispatched agent as approve is"
# fails-when: the Bash wall's list of verbs a dispatched agent may not run leaves plan-amend or diagnose off.
RWL="$(make_repo wall)"; new_roster "$RWL"
pa_wall() {  # <command> -> the wall's words and exit, as a dispatched agent's Bash call
  jq -n --arg s "$SID" --arg c "$RWL" --arg cmd "$1" '{session_id:$s, transcript_path:"/irrelevant.jsonl", cwd:$c,
      permission_mode:"bypassPermissions", hook_event_name:"PreToolUse", tool_name:"Bash",
      tool_input:{command:$cmd, timeout:86400000}, tool_use_id:"toolu_01pawall",
      agent_id:"pawriter-0123456789abcdef", agent_type:"bionic:senior-implementor"}' \
    | ( cd "$RWL" && env CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= bash "$BIONIC_HOOKS_DIR/bash-walls.sh" ) 2>&1
  echo "rc=$?"
}
pa_walled() { printf '%s' "$1" | /usr/bin/grep -c 'a subagent may not change a contract\|^rc=2$'; }
expect_eq "WA-0 CONTROL a dispatched agent's approve is refused (exit 2) as a change of the run's record" "2" \
  "$(pa_walled "$(pa_wall "bash $BIONIC_HOOKS_DIR/session-poker.sh approve plan")")"
expect_eq "WA-1 …and its plan-amend the same way" "2" \
  "$(pa_walled "$(pa_wall "bash $BIONIC_HOOKS_DIR/session-poker.sh plan-amend")")"
expect_eq "WA-2 …while its read of its own rulings is not" "0" \
  "$(pa_walled "$(pa_wall "bash $BIONIC_HOOKS_DIR/session-poker.sh rulings pawriter")")"
expect_eq "WA-3 …and its diagnose is refused the same way: a writer never records the diagnosis its own fix is born on" "2" \
  "$(pa_walled "$(pa_wall "bash $BIONIC_HOOKS_DIR/session-poker.sh diagnose adversarial 'x' --cause c --belongs b --missed m --adds 5")")"
expect_eq "WA-4 …and its release, which approves the release and pushes the branch, the same way" "2" \
  "$(pa_walled "$(pa_wall "bash $BIONIC_HOOKS_DIR/session-poker.sh release 9.9.9")")"
expect_eq "WA-5 …and its reopen of an ended run" "2" \
  "$(pa_walled "$(pa_wall "bash $BIONIC_HOOKS_DIR/session-poker.sh reopen")")"
expect_eq "WA-6 …and a verb the wall names nowhere but whose row in the table of acts asks the person, waive" "2" \
  "$(pa_walled "$(pa_wall "bash $BIONIC_HOOKS_DIR/session-poker.sh waive review-x")")"

section "§RESUME-OLDER: a run 2.9.0 wrote, cut at its plan approval, resumes and goes on with at most one approval (AC-21.1, AC-21.3)"
# fails-when: an approval with no v= is refused; a task whose section types no label needs an approval to start; the
# next task, whose 2.9.0 section types suites: and lands-on:, starts, and starts again once the lines are out and amended.
. "$BIONIC_SCRIPTS_DIR/tests/lib/frozen-run.sh"
RO="$TMPROOT/older"; mkdir -p "$RO"
frozen_run "$RO"; RO_LOG="$(_fr_env "$RO" bash -c '. "$1/tests/lib/run-log.sh" && run_log "$PWD/$2"' _ "$BIONIC_SCRIPTS_DIR" "$FR_PLAN_REL")"
RO_CUT="$(/usr/bin/grep -n '^run/v1|ev=step|n=4|' "$RO_LOG" | head -1 | cut -d: -f1)"
# Cut back, so no whole run is due.
git -C "$RO/bionic" checkout -q -B "$FR_BRANCH" "$FR_BASE"
head -n "$RO_CUT" "$RO_LOG" > "$RO_LOG.cut" && mv "$RO_LOG.cut" "$RO_LOG" && _fr_env "$RO" bash -c '. "$1/tests/lib/seal-fixture.sh" && seal_fixture "$PWD/$2"' _ "$BIONIC_SCRIPTS_DIR" "$FR_PLAN_REL"
expect_eq "O-0 setup: the cut log ends at Step 4, its one plan approval 2.9.0's, naming no version" "1|0|run/v1|ev=step|n=4" \
  "$(/usr/bin/grep -c '|ev=approval|key=step3|' "$RO_LOG")|$(/usr/bin/grep -c '|ev=approval|.*|v=' "$RO_LOG")|$(tail -1 "$RO_LOG" | cut -d'|' -f1-3)"
RO_OUT="$TMPROOT/older.out"
ro_poke() { _fr_env "$RO" bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$BIONIC_HOOKS_DIR/session-poker.sh" "$@" > "$RO_OUT" 2>&1; RO_RC=$?; }
ro_show() { [ "$RO_RC" = 0 ] || sed 's/^/  older: /' "$RO_OUT"; }
ro_poke handoff < /dev/null
RO_DOOR="$(tail -1 "$RO_OUT" | sed -n 's#^/bionic:canonical-sdlc ##p')"
expect_true "O-0b setup: a handoff of the run is written" test -s "$RO/bionic/$RO_DOOR"
ro_poke resume "$RO_DOOR"
expect_eq "O-1 resume exits 0" "0" "$RO_RC"
ro_show
ro_appr() { printf '%s|%s' "$(/usr/bin/grep -c '|ev=approval|key=step3|' "$RO_LOG")" "$(/usr/bin/grep -c '|ev=cancel|of=approval|' "$RO_LOG")"; }
/usr/bin/grep '|ev=approval|key=targets|' "$FR_FIXTURE/run.log" >> "$RO_LOG"; ro_poke start T5 --role bionic:senior-implementor
expect_eq "O-2 a task whose section types no contract label starts (exit 0): born and briefed, with no approval appended" "0|1|1|1|0" \
  "$RO_RC|$(/usr/bin/grep -c '|ev=born|row=T5|' "$RO_LOG")|$(test -s "$RO/bionic/.bionic/docs/record/wave-60-read-the-log/briefs/T5.md" && echo 1)|$(ro_appr)"
ro_show
ro_poke start T1 --role bionic:senior-implementor
expect_eq "O-3 T1, whose 2.9.0 section types suites: and lands-on:, starts (exit 0): neither is a contract label now, so its brief names none" "0|0" \
  "$RO_RC|$(/usr/bin/grep -c 'types the contract label' "$RO_OUT")"
RO_PLAN="$RO/bionic/$FR_PLAN_REL"
# 2.9.0 approved it at walk: required with no walk row; the change leaves that, a fault judged at the approval.
pa_in "$RO_PLAN" awk '/^## / { s = ($0 ~ /^## T1 /) } !(s && /^(suites|lands-on): /)'
_fr_env "$RO" env BIONIC_NOW_EPOCH="$PA_EARLY" bash "$BIONIC_HOOKS_DIR/session-poker.sh" plan-amend --why w > "$RO_OUT" 2>&1; RO_RC=$?
ro_show
ro_poke approve plan
expect_eq "O-4 with the two lines taken out, the plan is adopted on one approval (exit 0)" "0|2|1" "$RO_RC|$(ro_appr)"
ro_show
ro_poke start T1 --role bionic:senior-implementor
expect_eq "O-5 …and T1 starts (exit 0): briefed, its dispatch printed (a row that writes no tracked path gets no tree)" "0|1|1" \
  "$RO_RC|$(test -s "$RO/bionic/.bionic/docs/record/wave-60-read-the-log/briefs/T1.md" && echo 1)|$(/usr/bin/grep -c '^poker: start — dispatch: {"name":"T1"' "$RO_OUT")"
ro_show

finish
