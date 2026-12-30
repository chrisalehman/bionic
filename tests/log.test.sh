#!/bin/bash
# tests/log.test.sh — payload/scripts/lib/log.sh, the one appender of a run's log.
#   §SHAPE   a line matches the shape and reads back by field name; no type, a bare word, a `|` in a
#            value and a caller's own `at=` are refused; LOG_AT stamps the line when in the shape, is refused
#            when not, and only the files its list names set it, each for its reason.
#   §CONTROL each control byte but LF and CR (0x01-0x1F, 0x7F) in a value is appended as a space; LF and CR are refused.
#   §LOAD    a shell already holding the field reader and the tree library still gets the landing library from log.sh.
#   §TYPES   a hyphenated type no list holds and a retired word are refused; each listed type is accepted, and the
#            list holds those it drives and no more.
#   §COPY    each line goes to the run's one log in the tool's home; an open run found with its log at the address and
#            none in the home is taken in as found once, with one `what=copy` line; a closed run, a dry call and a log no
#            plan names take the line at the address; an epic's log and a tree's link find their plan; racing appends land.
#   §ONE     no file is written at the record path while the home holds the log, and none found there is read; a run
#            with both answers from the home's; a publication copies the home's bytes to the record path.
#   §MOVED   a run whose log was taken in from its address is said once, at resume, to have moved; while the log at
#            its address holds what its copy lacks, a reader question is refused, naming both, and nothing is answered.
#   §RUN-LOG run_log names the home's log of a plan in a repository, the address of one in none, and nothing for no
#            plan; a suite leaves the real checkout's home as it found it.
set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/log.sh"
. "${BIONIC_SCRIPTS_DIR}/tests/lib/run-log.sh"

H_REAL="$(unset GIT_DIR GIT_COMMON_DIR GIT_WORK_TREE; git -C "$BIONIC_SCRIPTS_DIR" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"
H_REAL="${H_REAL:+$H_REAL/bionic-seal}"
h_real() { (cd "$H_REAL" 2>/dev/null && ls -d -- *.log *.copy 2>/dev/null | LC_ALL=C sort | paste -sd' ' -); }
H_BEFORE="$(h_real)"
export RUN_LOG; RUN_LOG="$(mktemp -d)/record/w/run.log"
refused() {
  local before; before="$(cat "$RUN_LOG")"; local l="$1"; shift
  log_append "$@" 2>/dev/null; expect_eq "$l: exit 2" 2 "$?"
  expect_eq "$l: file unchanged" "$before" "$(cat "$RUN_LOG")"
}

section "SHAPE"
log_append ready row=T6 name=w50-T6; expect_eq "a valid call exits 0" 0 "$?"
log_append step n=4 by=me; line="$(tail -n 1 "$RUN_LOG")"
expect_regex "the line is run/v1, ev, fields, at as UTC seconds" \
  '^run/v1\|ev=step\|n=4\|by=me\|at=[0-9]{4}(-[0-9]{2}){2}T[0-9]{2}(:[0-9]{2}){2}Z$' "$line"
expect_eq "a field reads back by name" "me" "$(line_value "$line" by)"
refused "no event type"
refused "a bare word" step n
refused "a value with a bar" step "why=a|b"
refused "a key that sets at" step at=1
LOG_AT=2026-10-06T11:48:01Z log_append ask key=a:b
expect_eq "a caller's instant in the log's shape stamps the line" "2026-10-06T11:48:01Z" "$(line_value "$(tail -n 1 "$RUN_LOG")" at)"
LOG_AT=2026-10-06T11:48Z refused "a caller's instant off the log's shape" ask key=a:b
LA_WHO="hooks/poker/proof.sh:the approval of the plan and its asks close at one instant
payload/scripts/close-out.sh:the delivery is restated with the archive line at its own second, so every reader of it reads one instant
payload/scripts/lib/owed.sh:the asks library stamps a round of an ask at the instant it was raised"
expect_eq "no file hands the appender an instant but those the list names, each for its reason" "$(printf '%s\n' "$LA_WHO" | cut -d: -f1 | paste -sd' ' -)" "$(cd "$BIONIC_SCRIPTS_DIR" && /usr/bin/grep -rl 'LOG_AT=' payload hooks | LC_ALL=C sort | paste -sd' ' -)"

section "CONTROL"
# A control byte in a value is written as a space, so a typed word never splits the kept state (0x1E is its record
# separator). Every byte 0x01-0x1F but LF and CR, and 0x7F, is proved by itself; LF and CR keep the refusal.
# fails-when: one byte of the 33 passes through, is refused, or the fold reaches a byte beside it.
CT_BAD=0; CT_N=0
for CT_C in 1 2 3 4 5 6 7 8 9 11 12 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 127; do
  CT_B="$(printf "$(printf '\\%03o' "$CT_C")")"
  CT_BEFORE="$(wc -l < "$RUN_LOG" | tr -d ' ')"
  log_append step "why=a${CT_B}b" 2>/dev/null; CT_RC=$?
  CT_AFTER="$(wc -l < "$RUN_LOG" | tr -d ' ')"
  CT_LINE="$(tail -n 1 "$RUN_LOG")"
  CT_N=$((CT_N + 1))
  if [ "$CT_RC" != 0 ] || [ "$CT_AFTER" != "$((CT_BEFORE + 1))" ] || [ "${CT_LINE#*|why=a b|}" = "$CT_LINE" ]; then
    CT_BAD=$((CT_BAD + 1)); printf '  byte %d: rc=%s lines %s->%s\n' "$CT_C" "$CT_RC" "$CT_BEFORE" "$CT_AFTER"
  fi
done
expect_eq "CT-1 each of the 30 bytes 0x01-0x1F but LF and CR, and 0x7F, is appended, rc 0, as a space, one line more (bytes failing)" "30|0" "$CT_N|$CT_BAD"
log_append step "why=a${CT_B}b|x" 2>/dev/null; expect_eq "CT-2 a value holding a control byte and a bar is still refused" 2 "$?"
refused "CT-3 a line feed in a value" step $'why=a\nb'
refused "CT-4 a carriage return in a value" step $'why=a\rb'
log_append step "why=a$(printf '\036')b" 2>/dev/null
CT_LINE="$(tail -n 1 "$RUN_LOG")"
expect_eq "CT-5 0x1E leaves the line whole: one field, no byte of it left" "a b|0" "$(line_value "$CT_LINE" why)|$(printf '%s' "$CT_LINE" | /usr/bin/grep -c "$(printf '\036')")"

section "LOAD"
# Each library log.sh loads is asked for by a function it defines, so a shell already holding some still gets the rest.
LD_LIB="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"
LD_OUT="$(bash -c '. "$1/worktree.sh"; declare -F line_value _wt_proofs_put; . "$1/log.sh"; declare -F _line_now' _ "$LD_LIB" 2>&1)"
expect_contains "a shell holding the field reader before log.sh holds it still" "line_value" "$LD_OUT"
expect_contains "…and the tree library" "_wt_proofs_put" "$LD_OUT"
expect_contains "…and log.sh still brings the landing library's clock" "_line_now" "$LD_OUT"

section "TYPES"
refused "a hyphenated type no list holds" plant-type row=T1
for t in settled batch drain carry debt width; do refused "$t, a retired type" "$t" row=T1; done
refused "a type holding a space" "ready step" row=T1
for t in ready candidate verdict published returned stalled standing admitted void run walk step \
  approval proof finding waiver decision order bind handoff dispatch tree born unborn ask begin stop \
  abandon cancel hand drop ruling trigger instruct answer room overrun check raise held opinion repeat correction asked follow break override unmeasured measured place wake wake-answer; do
  log_append "$t" k=v 2>/dev/null; rc=$?; n=$((${n:-0} + 1)); expect_eq "$t is accepted" 0 "$rc"
done
# shellcheck disable=SC2086
set -- $LOG_TYPES
expect_true "types were driven" test "$n" -gt 0
expect_eq "the list is closed at the types driven: the copy adds no type" "$#" "$n"
# fails-when: the release check reads a declared type of two words joined by a hyphen as a line outside its grammar.
TY_T="$(mktemp -d)"; TY_L=payload/scripts/lib/log.sh; mkdir -p "$TY_T/hooks" "$TY_T/${TY_L%/*}"
sed '/^LOG_TYPES=.* "$/s/ "$/ plant-type "/' "$BIONIC_SCRIPTS_DIR/$TY_L" > "$TY_T/$TY_L"
printf 'plant() {\n  log_append plant-type what=x\n}\n' > "$TY_T/hooks/probe.sh"
expect_eq "the release check reads a hyphenated type the table declares, and its writer" "$(printf 'writer\tplant-type\thooks/probe.sh:2 plant')|unruled=0" \
  "$(bash "$BIONIC_SCRIPTS_DIR/payload/scripts/one-reader-check.sh" "$TY_T" 2>&1 | /usr/bin/grep -E 'plant-type|^unruled=|LOG_TYPES' | paste -sd'|' -)"
rm -rf "$TY_T"

section "COPY"
# fails-when: a line goes to the record's address while the run's log stands in the home, or an open run found with a
# log at its address and none in the home is not taken in once.
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/reader.sh"
SWT="$(cd "$(mktemp -d)" && pwd -P)"; SW="$SWT/r"; mkdir -p "$SW"
export GIT_CEILING_DIRECTORIES="$SWT"
git -C "$SW" init -q && git -C "$SW" commit -q --allow-empty -m seed
D="$SW/.bionic/docs"; mkdir -p "$D/plans/e" "$D/record/w"
WP="$D/plans/e/w.plan.md"; printf '# plan\n' > "$WP"; WL="$(reader_log "$WP")"; SH="$SW/.git/bionic-seal"
STEP4='run/v1|ev=step|n=4|at=2026-11-01T00:00:00Z'
READER="${BIONIC_SCRIPTS_DIR}/payload/scripts/reader.sh"
copy_of() { ls "$SH"/w.*.log 2>/dev/null; }
fresh() { log_copy_drop "$WP"; printf '# plan\n' > "$WP"; rm -f "$WL"; RUN_LOG="$WL" log_append step n=4; }
found() { log_copy_drop "$WP"; printf '# plan\n' > "$WP"; printf '%s\n' "$1" > "$WL"; }
hands() { /usr/bin/grep -c "^run/v1|ev=hand|what=$2|" "$1"; }
step_of() { bash "$READER" "$WP" step | sed -n 's/^n=//p'; }

fresh; RUN_LOG="$WL" log_append dispatch row=T1; rc=$?
expect_status "an append to a run's log exits 0" 0 "$rc"
expect_nonempty "the run's log stands in the common git directory's home" "$(copy_of)"
expect_regex "and the line lands there as written" '^run/v1\|ev=dispatch\|row=T1\|at=' "$(tail -n 1 "$(copy_of)")"
CP_F="$(copy_of)"; expect_eq "its record names the plan and the log" "copy/v1|plan=$WP|log=$WL" "$(paste -sd'|' - < "${CP_F%.log}.copy")"
expect_eq "a new run's log is made with no hand line" 0 "$(hands "$(copy_of)" copy)"

found "$STEP4"
RUN_LOG="$WL" log_append dispatch row=T5; rc=$?
expect_status "an open run found with its log at the address and none in the home takes its append" 0 "$rc"
expect_eq "and the home's log starts with the log as found" "$STEP4" "$(head -n 1 "$(copy_of)")"
expect_regex "the taking is logged as a hand act, ahead of the caller's line" \
  '^run/v1\|ev=hand\|what=copy\|why=[^|]+\|at=' "$(tail -n 2 "$(copy_of)" | head -n 1)"
expect_regex "and the caller's line is last" 'row=T5\|' "$(tail -n 1 "$(copy_of)")"
RUN_LOG="$WL" log_append dispatch row=T6
expect_eq "a run's copy is made as found once" 1 "$(hands "$(copy_of)" copy)"

found "$STEP4"; printf 'run/v1|ev=abandon|at=2026-11-01T00:00:01Z\n' >> "$WL"
RUN_LOG="$WL" log_append dispatch row=T7
expect_regex "an append to an abandoned run with no home's log lands at its address" 'row=T7\|' "$(tail -n 1 "$WL")"
expect_eq "and no home's log is made, nor logged" "|0" "$(copy_of)|$(hands "$WL" copy)"

found "$STEP4"
BIONIC_DRY_STEP=5 RUN_LOG="$WL" log_append dispatch row=T8
expect_regex "an append under a dry call lands at the address" 'row=T8\|' "$(tail -n 1 "$WL")"
expect_eq "but a dry call makes no home's log" "" "$(copy_of)"

mkdir -p "$D/record/orphan"; OL="$D/record/orphan/run.log"
RUN_LOG="$OL" log_append dispatch row=T10
expect_regex "a log no plan names takes the append at its address" 'row=T10\|' "$(tail -n 1 "$OL")"
expect_eq "and has no home's log" "" "$(ls "$SH"/orphan.*.log 2>/dev/null)"

EP="$D/plans/epic-9/epic.plan.md"; mkdir -p "${EP%/*}"; printf '# epic\n' > "$EP"
EL="$(reader_log "$EP")"; mkdir -p "${EL%/*}"
RUN_LOG="$EL" log_append step n=4
expect_eq "an epic's log is joined to its plan by the folder, and made in the home" "$EL" "$(log_copy_of "$EP" && printf '%s' "$LOG_COPY_LOG")"

git -C "$SW" worktree add -q "$SW/tree" 2>/dev/null; ln -s "$SW/.bionic" "$SW/tree/.bionic"
fresh
RUN_LOG="$SW/tree/.bionic/docs/record/w/run.log" log_append dispatch row=T12
expect_eq "an append through a tree's linked state folder lands in the one home's log" "1|1" \
  "$(/usr/bin/grep -c 'row=T12|' "$(copy_of)")|$(ls "$SH"/w.*.log | wc -l | tr -d ' ')"

fresh
for i in 1 2 3 4 5 6 7 8; do RUN_LOG="$WL" log_append dispatch "row=R$i" & done
wait
expect_eq "eight appends racing all land in the home's log, none at the address" "9|no" \
  "$(wc -l < "$(copy_of)" | tr -d ' ')|$([ -e "$WL" ] && echo yes || echo no)"

section "ONE"
# fails-when: an append writes the record's address again while the run's log stands in the home, or a reader opens the
# address while the home's log stands.
fresh; RUN_LOG="$WL" log_append dispatch row=O1
expect_regex "O-1 control: the home's log ends with the append" 'row=O1\|' "$(tail -n 1 "$(copy_of)")"
expect_eq "O-1 an append writes the home's log and no file at the record path; reader.sh <plan> log --tail 1 prints it" \
  "no|$(tail -n 1 "$(copy_of)")" "$([ -e "$WL" ] && echo yes || echo no)|$(bash "$READER" "$WP" log --tail 1)"
fresh; printf 'run/v1|ev=step|n=7|at=2026-11-01T00:00:00Z\n' > "$WL"
expect_eq "O-2 control: the record path holds step 7, written by hand" 1 "$(/usr/bin/grep -c '|n=7|' "$WL")"
expect_eq "O-2 a file at the record path is read by no reader: step answers the home's" 4 "$(step_of)"
fresh; printf 'run/v1|ev=step|n=7|at=2026-11-01T00:00:00Z\nrun/v1|ev=dispatch|row=V1|at=2026-11-01T00:00:01Z\n' > "$WL"
RUN_LOG="$WL" log_append dispatch row=C1
expect_eq "C-280 a 2.8.0 run with both files answers from the home's" "4|1|0|2" \
  "$(step_of)|$(/usr/bin/grep -c 'row=C1|' "$(copy_of)")|$(hands "$(copy_of)" copy)|$(wc -l < "$WL" | tr -d ' ')"
# fails-when: the home's file is named by the project's place on disk, so a copied or moved project reads no log, or a
# run begun on 2.8.0, its home's file under the old name, is not taken in from its visible log.
fresh; RUN_LOG="$WL" log_append dispatch row=M1; MV_N="$(wc -l < "$(copy_of)" | tr -d ' ')"
mv_read() { bash "$READER" "$1/.bionic/docs/plans/e/w.plan.md" log | wc -l | tr -d ' '; }
cp -R "$SW" "$SWT/copied"; mv "$SWT/copied" "$SWT/moved"; cp -R "$SWT/moved" "$SWT/copied"
expect_eq "MV control: the home's log holds the run's lines" 2 "$MV_N"
expect_eq "MV a project copied and a project moved each read their whole log, with no file at either's address" "2|2|no|no" \
  "$(mv_read "$SWT/copied")|$(mv_read "$SWT/moved")|$([ -e "$SWT/copied/.bionic/docs/record/w/run.log" ] && echo yes || echo no)|$([ -e "$SWT/moved/.bionic/docs/record/w/run.log" ] && echo yes || echo no)"
rm -rf "$SWT/copied" "$SWT/moved"
found "$STEP4"; printf 'run/v1|ev=dispatch|row=F1|at=2026-11-01T00:00:01Z\n' >> "$WL"
printf '%s\n' "$STEP4" > "$SH/w.1234567.log"; printf 'copy/v1\nplan=%s\nlog=%s\n' "$WP" "$WL" > "$SH/w.1234567.copy"
_log_copy_place "$WL"; F_H="$_LC_COPY"; RUN_LOG="$WL" log_append dispatch row=F2
expect_eq "C-280b a run begun on 2.8.0, its home's file under the old name, takes its visible log in once, with one hand line" \
  "4|2|1|1" "$(step_of)|$(/usr/bin/grep -c '|ev=dispatch|' "$F_H")|$(hands "$F_H" copy)|$(/usr/bin/grep -c 'row=F1|' "$F_H")"
rm -f "$SH"/w.1234567.*

section "MOVED"
# fails-when: resume is silent over a log a version took in from its address, says so only as the copy is made, or says
# it twice; a reader answers from a copy that the log it was made from has outgrown or moved past; a published log
# that is the copy's start, or a log made in the home with a file at its address, is refused.
mv_ask() { MV_OUT="$(bash "$READER" "$WP" "$1" 2>"$SWT/mv.err")"; MV_RC=$?; }
mv_names() { printf '%s|%s' "$(/usr/bin/grep -cF "$WL" "$SWT/mv.err")" "$(/usr/bin/grep -cF "$MV_H" "$SWT/mv.err")"; }
found "$STEP4"; printf 'run/v1|ev=dispatch|row=F1|at=2026-11-01T00:00:01Z\n' >> "$WL"; MV_OLD="$(cat "$WL")"
printf '%s\n' "$STEP4" > "$SH/w.1234567.log"; printf 'copy/v1\nplan=%s\nlog=%s\n' "$WP" "$WL" > "$SH/w.1234567.copy"
RUN_LOG="$WL" log_append dispatch row=F2; _log_copy_place "$WL"; MV_H="$_LC_COPY"
MV_SAY1="$(log_moved_say "$WP")"; MV_SAY2="$(log_moved_say "$WP")"; MV_RC=$?
expect_eq "MV-1 AC-23.1 a run 2.8.0 left, its copy made at an earlier append: the first ask says once where the log was and where it is, the second nothing" \
  "log: moved — this run's log was $WL and is $MV_H; the address is written again when the run ends|1|" "$MV_SAY1|$MV_RC|$MV_SAY2"
fresh; MV_SAY3="$(log_moved_say "$WP")"; MV_RC=$?
expect_eq "MV-2 a run whose log was made in the home is not said to have moved (MV-1 read the same teller)" "1|" "$MV_RC|$MV_SAY3"
MV_RS="$(awk '/^  poker_verb_resume\(\) \{/ { f = 1 } f { print } f && /^  \}$/ { exit }' "$BIONIC_HOOKS_DIR/poker/sitrep.sh")"
expect_contains "MV-3 control: the resume verb's body is read" "rs_step 0 bind" "$MV_RS"
expect_contains "MV-3 …and resume asks the teller, on the terminal, for its plan" 'log_moved_say "$RS_PLAN"' "$(printf '%s\n' "$MV_RS" | sed -n '/exec 1>&3 3>&-/,$p')"

found "$STEP4"; printf 'run/v1|ev=dispatch|row=F1|at=2026-11-01T00:00:01Z\n' >> "$WL"; RUN_LOG="$WL" log_append dispatch row=F2
mv_ask step
expect_eq "MV-4 control: the run taken in from its address answers from its copy" "0|4" "$MV_RC|$(printf '%s\n' "$MV_OUT" | sed -n 's/^n=//p')"
cp "$MV_H" "$WL"; printf 'run/v1|ev=step|n=6|at=2026-11-01T00:00:09Z\n' >> "$WL"
mv_ask log
expect_eq "MV-4 AC-23.2 the log one line longer than its copy: the log question is refused, answers nothing, and names both paths" \
  "2||1|1" "$MV_RC|$MV_OUT|$(mv_names)"
mv_ask step
expect_eq "MV-4b …and so is a question folded from the facts" "2||1|1" "$MV_RC|$MV_OUT|$(mv_names)"
printf '%s\nrun/v1|ev=step|n=6|at=2026-11-01T00:00:09Z\n' "$MV_OLD" > "$WL"; touch -t 203001010000 "$WL"
mv_ask step
expect_eq "MV-5 the log shorter than its copy but newer, a line the copy never took past its start: refused, naming both" \
  "2||1|1" "$MV_RC|$MV_OUT|$(mv_names)"
rm -f "$WL"; log_publish "$WP"; touch -t 203001010000 "$WL"; mv_ask step
expect_eq "MV-6 published, the log newer and the same bytes as its copy: answered" "0|4" "$MV_RC|$(printf '%s\n' "$MV_OUT" | sed -n 's/^n=//p')"
RUN_LOG="$WL" log_append dispatch row=F3; mv_ask step
expect_eq "MV-6b …and the copy grown past it: answered" "0|4" "$MV_RC|$(printf '%s\n' "$MV_OUT" | sed -n 's/^n=//p')"
fresh; printf 'run/v1|ev=step|n=7|at=2026-11-01T00:00:00Z\nrun/v1|ev=step|n=8|at=2026-11-01T00:00:01Z\n' > "$WL"; touch -t 203001010000 "$WL"; mv_ask step
expect_eq "MV-7 a log made in the home, a longer and newer file written at its address: no file the copy was made from, answered from the home's" \
  "0|4" "$MV_RC|$(printf '%s\n' "$MV_OUT" | sed -n 's/^n=//p')"
rm -f "$SH"/w.1234567.* "$SWT/mv.err"

fresh; RUN_LOG="$WL" log_append abandon; log_publish "$WP"; rc=$?
expect_eq "a publication copies the home's log to the record path, byte for byte, and appends nothing" "0|same|2" \
  "$rc|$(cmp -s "$WL" "$(copy_of)" && echo same)|$(wc -l < "$WL" | tr -d ' ')"
log_copy_drop "$WP"; RUN_LOG="$WL" log_append dispatch row=P2
expect_eq "the home's log dropped, a closed run's published log is read and appended to at its address" "4|3|" \
  "$(step_of)|$(wc -l < "$WL" | tr -d ' ')|$(copy_of)"

section "RUN-LOG"
# fails-when: run_log names the address of a plan in a repository, makes the log file, answers a path for no plan, or a
# case writes a run's log into the checkout the suite runs from.
RZ="$D/plans/e/z.plan.md"; printf '# plan\n' > "$RZ"; _log_copy_place "$(reader_log "$RZ")"; RZ_H="$_LC_COPY"
expect_eq "R-3 run_log of a plan in a repository names its home's log, writes the home's record of it and no log" "$RZ_H|yes|no" \
  "$(run_log "$RZ")|$([ -f "${RZ_H%.log}.copy" ] && echo yes)|$([ -e "$RZ_H" ] && echo yes || echo no)"
. "${BIONIC_SCRIPTS_DIR}/tests/lib/resolve-roots.sh"
RL="$SWT/rl"; mkdir -p "$RL/.bionic/docs/plans/e" "$RL/.bionic/docs/incidents"
printf '# plan\n' > "$RL/.bionic/docs/plans/e/w.plan.md"; printf '# incident\n' > "$RL/.bionic/docs/incidents/i.plan.md"
RL_BEFORE="$(cd "$RL" && find . | sort | paste -sd' ' -)"
for RL_P in "$RL/.bionic/docs/plans/e/w.plan.md" "$RL/.bionic/docs/incidents/i.plan.md"; do
  RL_WANT="$(reader_log "$RL_P")"; RL_GOT="$(run_log "$RL_P")"; RL_RC=$?
  expect_nonempty "R-1 the address reader_log names for ${RL_P##*/} is not empty" "$RL_WANT"
  expect_eq "R-1 run_log names the path reader_log names for ${RL_P##*/}, returning 0" "$RL_WANT|0" "$RL_GOT|$RL_RC"
done
expect_eq "R-1 …and it creates nothing" "$RL_BEFORE" "$(cd "$RL" && find . | sort | paste -sd' ' -)"
RL_GOT="$(run_log "$RL/notes.txt")"; RL_RC=$?
expect_eq "R-2 run_log of a file that is no plan prints nothing and returns 1" "|1" "$RL_GOT|$RL_RC"
RL_GOT="$(run_log "")"; RL_RC=$?
expect_eq "R-2 run_log of no argument prints nothing and returns 1" "|1" "$RL_GOT|$RL_RC"
rm -rf "$SWT"
expect_nonempty "H-1 control: the home of the checkout the suite runs from is found" "$H_REAL"
expect_eq "H-1 the suite leaves the logs and records in that home as it found them" "$H_BEFORE" "$(h_real)"

finish
