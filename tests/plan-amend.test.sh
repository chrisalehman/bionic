#!/bin/bash
# tests/plan-amend.test.sh — `session-poker.sh plan-amend '<the person's words>'`: an edited plan adopted as the
# approved one.
#
#   §CANCEL   the reader's answer to a cancel of an approval: every read path counts the plan unapproved after one,
#             and approved again after the approval that follows it.
#   §WORDS    the verb adopts the edited plan on words typed after the edit, printing what changed; on words typed
#             before it, on none typed, or on a plan as approved, it is refused and the kept copy is unchanged.
#   §READERS  after an amendment the budget's text, the kept section check, a changed task's brief and that task's
#             start answer from the amended text; a task registered after approval, edited and amended, renders.
#   §ALLOWANCE a `starts-raise:` line the plan never stated, added by the edit and adopted, is read by the release
#             check, and no file but the plan was edited.
#   §WALL     a dispatched agent's plan-amend is refused by the Bash wall, as its approve is.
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
RC0="$(make_repo cancel)"
( cd "$RC0" && git checkout -q -b wave/01-fixture && git commit -q --allow-empty -m base )
PC0="$(plan_fixture "$RC0/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave)"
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
    plan_fixture_head; printf '%s\n' "$3"; printf '%s' "$4"; } > "$1"
}
pa_run() {
  local repo="${1%/.bionic/*}"
  printf 'run/v1|ev=step|n=3|at=2026-10-04T00:03:00Z\nrun/v1|ev=approval|key=step3|by=fixture|said=approved|at=2026-10-04T00:05:00Z\nrun/v1|ev=step|n=4|at=2026-10-04T00:06:00Z\n' \
    > "$(run_log "$1")"
  seal_fixture "$1" "$(run_log "$1")"
  pa_lib owed.sh -- 'owed_approved_keep "$1"' "$1"
  bind_marker "$repo" "$1"
}
pa_kept() { cksum < "$(pa_lib owed.sh -- 'owed_approved "$1"' "$1")"; }   # <plan> -> the kept approved text's sum
pa_ev() { log_untag < "$(run_log "$1")" 2>/dev/null | /usr/bin/grep -c "^run/v1|ev=$2"; }   # <plan> <ev|fields> -> lines
# The edit's instant is the plan's time of writing: a plan dated before the fixture prompt's stamp, 2026-01-01T10:05Z,
# was edited before the words; one written now, after them.
pa_edited_before_words() { touch -t 202512310000 "$1"; }
pa_amend() { CLAUDE_CONFIG_DIR="$SAID_CFG" poke "$1" plan-amend "$2"; }   # <repo> <words> -> OUT, RC, the prompts said_as wrote read

section "§WORDS: the verb adopts the edited plan only on words typed after the edit, and says what changed (AC-20.1)"
# fails-when: the words check is skipped, so words typed before the edit, or never, adopt it; the kept copy moves on a
# refusal; the adoption prints nothing of what changed.
RW="$(make_repo words)"; ( cd "$RW" && git checkout -q -b wave/01-fixture && git commit -q --allow-empty -m base )
PW="$RW/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
pa_plan "$PW" "" '| T1 | 4 | build | the first row | — | 30 | REQ-1 | lib/a.sh, tests/a.test.sh | — |' $'\n## T1 — the first row\n\nRulings: the approved words.\n'
pa_run "$PW"; PW_KEPT="$(pa_kept "$PW")"
said_as typed "$RW" 'adopt the second row'
pa_amend "$RW" 'adopt the second row'
expect_eq "W-1 a plan as approved is refused (exit 1), nothing to adopt" "1|1" "$RC|$(printf '%s' "$OUT" | /usr/bin/grep -c 'as approved')"
ta_put "$PW" '| T2 | 4 | build | the second row | — | 30 | REQ-1 | lib/b.sh, tests/b.test.sh | — |'
pa_amend "$RW" 'words nobody typed here'
expect_eq "W-2 the edited plan on words no prompt holds is refused (exit 1), the kept copy and the approvals unchanged" \
  "1|$PW_KEPT|1|0" "$RC|$(pa_kept "$PW")|$(pa_ev "$PW" 'approval|key=step3|')|$(pa_ev "$PW" cancel)"
pa_amend "$RW" 'adopt the second row'
expect_eq "W-3 on words typed before the edit it is refused (exit 1), the kept copy and the approvals unchanged" \
  "1|$PW_KEPT|1|0" "$RC|$(pa_kept "$PW")|$(pa_ev "$PW" 'approval|key=step3|')|$(pa_ev "$PW" cancel)"
expect_contains "W-3b …saying they were typed before the edit" "typed before the plan's last edit" "$OUT"
pa_edited_before_words "$PW"
said_as typed "$RW" 'TBD'; pa_amend "$RW" 'TBD'
expect_eq "W-4 a placeholder for the words is refused (exit 1)" "1|$PW_KEPT" "$RC|$(pa_kept "$PW")"
pa_amend "$RW" 'adopt the second row'
expect_eq "W-5 on words typed after the edit the edited plan is adopted (exit 0): the kept copy is the plan" \
  "0|$(cksum < "$PW")" "$RC|$(pa_kept "$PW")"
expect_contains "W-5b …and it prints what changed against the kept copy" "+| T2 | 4 | build | the second row |" "$OUT"
expect_eq "W-5c …the approval cancelled once, and one approval made by the amend on the words, with the version" "1|1|2" \
  "$(pa_ev "$PW" 'cancel|of=approval|key=step3|')|$(pa_ev "$PW" 'approval|key=step3|by=[^|]*|said=adopt the second row|via=amend|first=2026-10-04T00:05:00Z|v=[0-9]')|$(pa_ev "$PW" 'approval|key=step3|')"
expect_eq "W-5d …and the plan stands approved" "yes|yes|yes" "$(pa_approved "$PW")"
expect_eq "W-6 the plan's approval time stays the first approval's, so the run's window does not move" \
  "$(pa_lib time.sh -- 'iso_epoch 2026-10-04T00:05:00Z')" \
  "$(pa_lib proof.sh owed.sh -- 'proof_facts_at "$1" >/dev/null && owed_approved_ready' "$PW")"
expect_eq "W-6b …in the kept fold too, whose asks and counts since the approval read it" \
  "$(pa_lib time.sh -- 'iso_epoch 2026-10-04T00:05:00Z')" \
  "$(pa_lib reader.sh -- 'reader_kept_read "$1" state "\$1 == \"run\" { print line_kv(\"step3\") }"' "$PW")"

section "§READERS: after an amendment every reader of the approved text answers from the amended one (AC-20.2)"
# fails-when: the kept copy is not rewritten, so the budget reads the old allowance and the changed task's brief and
# start are refused as differing from what was approved; a task registered after approval and edited stays refused.
RR="$(make_repo readers)"; ( cd "$RR" && printf '.bionic\n' > .gitignore && git add .gitignore && git commit -qm base && git checkout -q -b wave/01-fixture ) >/dev/null 2>&1
PR="$RR/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
pa_plan "$PR" $'overrun-code: 100\n' \
  $'| T1 | 4 | build | The changed row. Its section changes after approval. | — | 30 | REQ-1 | lib/a.sh, tests/a.test.sh | — |\n| T2 | 4 | build | the row left | — | 30 | REQ-1 | lib/b.sh, tests/b.test.sh | — |' \
  $'\n## T1 — the changed row\n\nRulings: the approved words.\n'
pa_run "$PR"
ta_put "$PR" '| T5 | 4 | build | The row added. It is added after approval. | — | 30 | REQ-1 | lib/e.sh, tests/e.test.sh | — |'
printf '\n## T5 — the row added after approval\n\ncause: the defect · belongs: lib/e.sh · removed by: the fix\nRulings: the words at birth.\n' >> "$PR"
poke "$RR" task-add T5
expect_eq "R-0 setup: the row added after approval is born, its section's sum on the birth" "0|1" "$RC|$(pa_ev "$PR" 'born|row=T5|.*sum=[0-9]')"
sed -i.bak -e 's/^overrun-code: 100$/overrun-code: 200/' -e 's/^Rulings: the approved words\.$/Rulings: the amended words./' \
  -e 's/^Rulings: the words at birth\.$/Rulings: the words amended after birth./' "$PR" && rm -f "$PR.bak"
pa_bud() { pa_lib plan-read.sh -- 'allowance_value "$1" overrun-code' "$PR"; }
pa_kept_check() { pa_lib units.sh -- 'units_section_kept "$1" "$2"; echo "$?:$UNITS_KEPT"' "$PR" "$1"; }
RR_BUD="$(pa_bud)"; RR_KEPT="$(pa_kept_check T1)"; poke "$RR" brief T1 pa-T1; RR_B="$RC"; poke "$RR" brief T5 pa-T5
expect_eq "R-1 CONTROL before the amendment: the budget reads 100, and T1's and T5's edited sections are refused" \
  "100 approved|1:approved|1|1" "$RR_BUD|$RR_KEPT|$RR_B|$RC"
said_as typed "$RR" 'take the amended plan'; pa_edited_before_words "$PR"
pa_amend "$RR" 'take the amended plan'
expect_eq "R-2 setup: the amendment is adopted (exit 0)" "0" "$RC"
expect_eq "R-3 the budget's text is the amended one: overrun-code reads 200, as approved" "200 approved" "$(pa_bud)"
expect_eq "R-4 the kept section check holds T1's amended section as approved" "0:approved" "$(pa_kept_check T1)"
poke "$RR" brief T1 pa-T1
expect_eq "R-5 the changed task's brief renders (exit 0), its judgment the amended words" "0|Rulings: the amended words." \
  "$RC|$(awk '/^## Judgment/ { f = 1; next } f && NF' "$RR/.bionic/docs/record/wave-01-fixture/briefs/pa-T1.md")"
poke "$RR" start T1 --role bionic:implementor; [ "$RC" = 0 ] || printf '%s\n' "$OUT" | sed 's/^/  start: /'
expect_eq "R-6 that task starts (exit 0): its brief carries the amended words and its tree is made" "0|1|wt/01-T1" \
  "$RC|$(/usr/bin/grep -c '^Rulings: the amended words\.$' "$RR/.bionic/docs/record/wave-01-fixture/briefs/T1.md")|$(git -C "$RR/.worktrees/01-T1" rev-parse --abbrev-ref HEAD 2>&1)"
poke "$RR" brief T5 pa-T5
expect_eq "R-7 the task registered after approval, edited, then amended renders (exit 0) with its amended words" "0|1" \
  "$RC|$(/usr/bin/grep -c '^Rulings: the words amended after birth\.$' "$RR/.bionic/docs/record/wave-01-fixture/briefs/pa-T5.md")"

section "§ALLOWANCE: an allowance the plan never stated is added by the edit and the amendment, and the release check reads it (AC-20.3)"
# fails-when: the release check reads the allowance from the first approval only; adding it needs an edit of a file
# other than the plan.
RA="$(make_repo allowance)"; ( cd "$RA" && git checkout -q -b wave/01-fixture && git commit -q --allow-empty -m base )
PA="$RA/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
pa_plan "$PA" "" '| T1 | 4 | build | the row | — | 30 | REQ-1 | lib/a.sh, tests/a.test.sh | — |' ''
pa_run "$PA"
# The release check's own read of the approved text, taken from its file whole.
eval "$(awk '/^approved_text\(\) \{/ { f = 1 } f { print } f && /^}/ { exit }' "$BIONIC_SCRIPTS_DIR/tests/lib/release-check.sh")"
HERE="$BIONIC_SCRIPTS_DIR/tests/lib"
pa_starts() { BIONIC_CHECK_PROJECT="$RA" approved_text | /usr/bin/grep -cxF 'starts-raise: tick 484'; }
pa_files() { ( cd "$RA" && find . -path ./.git -prune -o -path ./.bionic/tmp -prune -o -type f -print | LC_ALL=C sort | while IFS= read -r f; do cksum "$f"; done ); }
expect_eq "A-0 setup: the release check reads the approved text" "1" "$(BIONIC_CHECK_PROJECT="$RA" approved_text | /usr/bin/grep -c '^| T1 ')"
awk '{ print } /^working-branch: / { print "starts-raise: tick 484" }' "$PA" > "$PA.n" && mv "$PA.n" "$PA"
RA_FILES="$(pa_files | /usr/bin/grep -v 'wave-01-fixture.plan.md$')"
expect_eq "A-1 CONTROL the line added by the edit alone is not read" "0" "$(pa_starts)"
said_as typed "$RA" 'add the start ceiling raise'; pa_edited_before_words "$PA"
pa_amend "$RA" 'add the start ceiling raise'
expect_eq "A-2 once adopted (exit 0), the release check reads starts-raise: tick 484 from the approved text" "0|1" "$RC|$(pa_starts)"
expect_eq "A-3 …and no file but the plan was written by hand or by the verb in the project" "$RA_FILES" "$(pa_files | /usr/bin/grep -v 'wave-01-fixture.plan.md$')"

section "§WALL: plan-amend is the orchestrator's verb, refused to a dispatched agent as approve is"
# fails-when: the Bash wall's list of verbs a dispatched agent may not run leaves plan-amend off.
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
  "$(pa_walled "$(pa_wall "bash $BIONIC_HOOKS_DIR/session-poker.sh approve plan 'yes'")")"
expect_eq "WA-1 …and its plan-amend the same way" "2" \
  "$(pa_walled "$(pa_wall "bash $BIONIC_HOOKS_DIR/session-poker.sh plan-amend 'adopt it'")")"
expect_eq "WA-2 …while its read of its own rulings is not" "0" \
  "$(pa_walled "$(pa_wall "bash $BIONIC_HOOKS_DIR/session-poker.sh rulings pawriter")")"

section "§RESUME-OLDER: a run 2.9.0 wrote, cut at its plan approval, resumes and goes on with at most one approval (AC-21.1, AC-21.3)"
# fails-when: an approval with no v= is refused; a task whose section types no label needs an approval to start; the
# next task, whose 2.9.0 section types suites: and lands-on:, is still refused once the lines are out and amended.
. "$BIONIC_SCRIPTS_DIR/tests/lib/frozen-run.sh"
RO="$TMPROOT/older"; mkdir -p "$RO"
frozen_run "$RO"; RO_LOG="$(_fr_env "$RO" bash -c '. "$1/tests/lib/run-log.sh" && run_log "$PWD/$2"' _ "$BIONIC_SCRIPTS_DIR" "$FR_PLAN_REL")"
RO_CUT="$(/usr/bin/grep -n '^run/v1|ev=step|n=4|' "$RO_LOG" | head -1 | cut -d: -f1)"
head -n "$RO_CUT" "$RO_LOG" > "$RO_LOG.cut" && mv "$RO_LOG.cut" "$RO_LOG" && _fr_env "$RO" bash -c '. "$1/tests/lib/seal-fixture.sh" && seal_fixture "$PWD/$2"' _ "$BIONIC_SCRIPTS_DIR" "$FR_PLAN_REL"
expect_eq "O-0 setup: the cut log ends at Step 4, its one plan approval 2.9.0's, naming no version" "1|0|run/v1|ev=step|n=4" \
  "$(/usr/bin/grep -c '|ev=approval|key=step3|' "$RO_LOG")|$(/usr/bin/grep -c '|ev=approval|.*|v=' "$RO_LOG")|$(tail -1 "$RO_LOG" | cut -d'|' -f1-3)"
_fr_env "$RO" bash "$BIONIC_HOOKS_DIR/session-poker.sh" handoff < /dev/null > "$TMPROOT/older.out" 2>&1
RO_DOOR="$(tail -1 "$TMPROOT/older.out" | sed -n 's#^/bionic:canonical-sdlc ##p')"
expect_true "O-0b setup: a handoff of the run is written" test -s "$RO/bionic/$RO_DOOR"
_fr_env "$RO" bash "$BIONIC_HOOKS_DIR/session-poker.sh" resume "$RO_DOOR" > "$TMPROOT/older.out" 2>&1; RO_RC=$?
expect_eq "O-1 resume exits 0" "0" "$RO_RC"
[ "$RO_RC" = 0 ] || sed 's/^/  older: /' "$TMPROOT/older.out"
ro_poke() { _fr_env "$RO" bash "$BIONIC_HOOKS_DIR/session-poker.sh" "$@" > "$TMPROOT/older.out" 2>&1; RO_RC=$?; }
ro_appr() { printf '%s|%s' "$(/usr/bin/grep -c '|ev=approval|key=step3|' "$RO_LOG")" "$(/usr/bin/grep -c '|ev=cancel|of=approval|' "$RO_LOG")"; }
ro_poke start T2 --role bionic:senior-implementor
expect_eq "O-2 a task whose section types no contract label starts (exit 0): born and briefed, with no approval appended" "0|1|1|1|0" \
  "$RO_RC|$(/usr/bin/grep -c '|ev=born|row=T2|' "$RO_LOG")|$(test -s "$RO/bionic/.bionic/docs/record/wave-60-read-the-log/briefs/T2.md" && echo 1)|$(ro_appr)"
[ "$RO_RC" = 0 ] || sed 's/^/  older: /' "$TMPROOT/older.out"
ro_poke start T1 --role bionic:senior-implementor
expect_eq "O-3 T1, whose 2.9.0 section types suites: and lands-on:, is refused at its brief (exit 1), naming the label" "1|1" \
  "$RO_RC|$(/usr/bin/grep -c 'types the contract label suites:' "$TMPROOT/older.out")"
# The person's words reach the copy's own transcript, as said_as writes this suite's.
ro_said() {
  local d; d="$RO/config/projects/$(bash -c '. "$1/detect.sh" >/dev/null 2>&1; project_slug "$2"' _ "$PA_LIB" "$RO/bionic")"
  mkdir -p "$d"; [ -s "$d/$FR_SID.jsonl" ] || cat "$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move/frame.jsonl" > "$d/$FR_SID.jsonl"
  [ -f "$RO/bionic/.bionic/tmp/loaded-$FR_SID.state" ] || printf 'root=%s\nstarted=2026-10-14T00:00:00Z\ncwd=%s\n' "${BIONIC_HOOKS_DIR%/*}" "$RO/bionic" > "$RO/bionic/.bionic/tmp/loaded-$FR_SID.state"
  jq -c --arg t "$1" '.message.content = $t' "$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move/typed.jsonl" >> "$d/$FR_SID.jsonl"
}
RO_PLAN="$RO/bionic/$FR_PLAN_REL"
awk '/^## / { s = ($0 ~ /^## T1 /) } !(s && /^(suites|lands-on): /)' "$RO_PLAN" > "$RO_PLAN.n" && mv "$RO_PLAN.n" "$RO_PLAN"
ro_said 'take the labels out of T1'; pa_edited_before_words "$RO_PLAN"
ro_poke plan-amend 'take the labels out of T1'
expect_eq "O-4 with the two lines taken out, the plan is adopted on one approval (exit 0)" "0|2|1" "$RO_RC|$(ro_appr)"
[ "$RO_RC" = 0 ] || sed 's/^/  older: /' "$TMPROOT/older.out"
ro_poke start T1 --role bionic:senior-implementor
expect_eq "O-5 …and T1 starts (exit 0): briefed, its dispatch printed (a row that writes no tracked path gets no tree)" "0|1|1" \
  "$RO_RC|$(test -s "$RO/bionic/.bionic/docs/record/wave-60-read-the-log/briefs/T1.md" && echo 1)|$(/usr/bin/grep -c '^poker: start — dispatch: {"name":"T1"' "$TMPROOT/older.out")"
[ "$RO_RC" = 0 ] || sed 's/^/  older: /' "$TMPROOT/older.out"

finish
