#!/bin/bash
# tests/log.test.sh — payload/scripts/lib/log.sh, the one appender of a run's log.
#   §SHAPE   a line matches the shape and reads back by field name; no type, a bare word, a `|` in a
#            value and a caller's own `at=` are refused; LOG_AT stamps the line when in the shape, is refused
#            when not, and only the files its list names set it, each for its reason.
#   §LOAD    a shell already holding the field reader and the tree library still gets the landing library from log.sh.
#   §TYPES   a hyphenated type no list holds and a retired word are refused; each listed type is accepted, and the
#            list holds those it drives and no more.
#   §COPY    each line goes to the tool's copy and the log; a log cut short or altered is restored by one read, with
#            one `what=log-mend` line and its added line kept aside; an open run found with no copy is copied as found
#            once, with one `what=copy` line; a closed run, a dry call and a log no plan names are not; an epic's log and
#            a tree's link find their plan; racing appends leave the log the copy's.
#   §EDGE    a read compares the log with its copy from the last line it found the same, the copy never read whole;
#            the line at that edge rewritten is found by the next read; a same-size rewrite before it is found at the
#            session's start and at a rebuild of the kept state, which reads through the same comparison.
set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/log.sh"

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

section "LOAD"
# Each library log.sh loads is asked for by a function it defines, so a shell already holding some still gets the rest.
LD_LIB="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"
LD_OUT="$(bash -c '. "$1/worktree.sh"; declare -F line_value _wt_proofs_put; . "$1/log.sh"; declare -F _line_now' _ "$LD_LIB" 2>&1)"
expect_contains "a shell holding the field reader before log.sh holds it still" "line_value" "$LD_OUT"
expect_contains "…and the tree library" "_wt_proofs_put" "$LD_OUT"
expect_contains "…and log.sh still brings the landing library's clock" "_line_now" "$LD_OUT"

section "TYPES"
refused "a hyphenated type no list holds" plant-type row=T1
refused "a retired type" settled row=T1
refused "a type holding a space" "ready step" row=T1
for t in ready candidate verdict published returned stalled standing admitted void run walk step \
  approval proof finding waiver decision order bind handoff dispatch tree born unborn ask stop debt \
  abandon cancel hand drop ruling batch drain carry trigger instruct width room; do
  log_append "$t" k=v 2>/dev/null; rc=$?; n=$((${n:-0} + 1)); expect_eq "$t is accepted" 0 "$rc"
done
# shellcheck disable=SC2086
set -- $LOG_TYPES
expect_true "types were driven" test "$n" -gt 0
expect_eq "the list is closed at the types driven: the copy adds no type" "$#" "$n"

section "COPY"
# fails-when: the mend's rewrite of the log is not moved into place, so a log cut short or altered stays as it is.
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/reader.sh"
SWT="$(cd "$(mktemp -d)" && pwd -P)"; SW="$SWT/r"; mkdir -p "$SW"
export GIT_CEILING_DIRECTORIES="$SWT"
git -C "$SW" init -q && git -C "$SW" -c user.email=t@example.com -c user.name=T commit -q --allow-empty -m seed
D="$SW/.bionic/docs"; mkdir -p "$D/plans/e" "$D/record/w"
WP="$D/plans/e/w.plan.md"; WL="$D/record/w/run.log"; SH="$SW/.git/bionic-seal"
STEP4='run/v1|ev=step|n=4|at=2026-11-01T00:00:00Z'
copy_of() { ls "$SH"/w.*.log 2>/dev/null; }
fresh() { log_copy_drop "$WP"; printf '# plan\n' > "$WP"; rm -f "$WL" "$WL.hand"; RUN_LOG="$WL" log_append step n=4; }
found() { log_copy_drop "$WP"; printf '# plan\n' > "$WP"; rm -f "$WL.hand"; printf '%s\n' "$1" > "$WL"; }
hands() { /usr/bin/grep -c "^run/v1|ev=hand|what=$2|" "$1"; }
same() { cmp -s "$WL" "$(copy_of)" && echo same || echo differs; }

fresh; RUN_LOG="$WL" log_append dispatch row=T1; rc=$?
expect_status "an append to a run's log exits 0" 0 "$rc"
expect_regex "and lands as written" '^run/v1\|ev=dispatch\|row=T1\|at=' "$(tail -n 1 "$WL")"
expect_nonempty "the tool's copy stands in the common git directory's home" "$(copy_of)"
expect_eq "and holds the log byte for byte" same "$(same)"
CP_F="$(copy_of)"; expect_eq "its record names the plan and the log" "copy/v1|plan=$WP|log=$WL" "$(paste -sd'|' - < "${CP_F%.log}.copy")"
expect_eq "a new run's copy is made with no hand line" 0 "$(hands "$WL" copy)"

fresh; for i in 1 2 3 4 5 6 7 8 9 10; do RUN_LOG="$WL" log_append dispatch "row=R$i"; done
truncate -s -100 "$WL"; expect_eq "a log cut short differs from its copy" differs "$(same)"
CP_EV="$(reader_events "$WP")"
expect_eq "one read restores it from the copy" same "$(same)"
expect_contains "and the read is of the whole log" 'row=R10|' "$CP_EV"
expect_eq "with one line that says so" 1 "$(hands "$WL" log-mend)"
expect_regex "naming what was missing" '\|what=log-mend\|added=0\|missing=[12]\|why=[^|]+\|at=' "$(/usr/bin/grep '|what=log-mend|' "$WL")"
expect_eq "and no ask" 0 "$(/usr/bin/grep -c '|ev=ask|' "$WL")"
reader_events "$WP" >/dev/null
expect_eq "a second read finds nothing to mend" 1 "$(hands "$WL" log-mend)"

fresh; for i in 1 2 3; do RUN_LOG="$WL" log_append dispatch "row=R$i"; done
sed -i '' 's/row=R2/row=R9/' "$WL"; expect_eq "a log with one byte altered differs" differs "$(same)"
reader_events "$WP" >/dev/null
expect_eq "one read restores it" "same|0" "$(same)|$(/usr/bin/grep -c 'row=R9' "$WL")"
expect_regex "and says one line was added and one is missing" '\|what=log-mend\|added=1\|missing=1\|' "$(/usr/bin/grep '|what=log-mend|' "$WL")"
expect_contains "the altered line is kept beside the log" 'row=R9|' "$(cat "$WL.hand" 2>/dev/null)"

found "$STEP4"
RUN_LOG="$WL" log_append dispatch row=T5; rc=$?
expect_status "an open run found with no copy takes its append" 0 "$rc"
expect_eq "and its copy is made from the log as found" same "$(same)"
expect_regex "the making is logged as a hand act, ahead of the caller's line" \
  '^run/v1\|ev=hand\|what=copy\|why=[^|]+\|at=' "$(tail -n 2 "$WL" | head -n 1)"
expect_regex "and the caller's line is last" 'row=T5\|' "$(tail -n 1 "$WL")"
RUN_LOG="$WL" log_append dispatch row=T6
expect_eq "a run's copy is made as found once" 1 "$(hands "$WL" copy)"

found "$STEP4"; printf 'run/v1|ev=abandon|at=2026-11-01T00:00:01Z\n' >> "$WL"
RUN_LOG="$WL" log_append dispatch row=T7
expect_regex "an append to an abandoned run with no copy lands" 'row=T7\|' "$(tail -n 1 "$WL")"
expect_eq "and no copy is made, nor logged" "|0" "$(copy_of)|$(hands "$WL" copy)"

found "$STEP4"
BIONIC_DRY_STEP=5 RUN_LOG="$WL" log_append dispatch row=T8
expect_regex "an append under a dry call lands" 'row=T8\|' "$(tail -n 1 "$WL")"
expect_eq "but a dry call makes no copy" "" "$(copy_of)"

mkdir -p "$D/record/orphan"; OL="$D/record/orphan/run.log"
RUN_LOG="$OL" log_append dispatch row=T10
expect_regex "a log no plan names takes the append" 'row=T10\|' "$(tail -n 1 "$OL")"
expect_eq "and has no copy" "" "$(ls "$SH"/orphan.*.log 2>/dev/null)"

EP="$D/plans/epic-9/epic.plan.md"; EL="$D/record/epic-9/run.log"
mkdir -p "${EP%/*}" "${EL%/*}"; printf '# epic\n' > "$EP"
RUN_LOG="$EL" log_append step n=4
expect_eq "an epic's log is joined to its plan by the folder, and copied" "$EL" "$(log_copy_of "$EP" && printf '%s' "$LOG_COPY_LOG")"

git -C "$SW" worktree add -q "$SW/tree" 2>/dev/null; ln -s "$SW/.bionic" "$SW/tree/.bionic"
fresh
RUN_LOG="$SW/tree/.bionic/docs/record/w/run.log" log_append dispatch row=T12
expect_regex "an append through a tree's linked state folder lands in the one log" 'row=T12\|' "$(tail -n 1 "$WL")"
expect_eq "and in the one copy" "same|1" "$(same)|$(ls "$SH"/w.*.log | wc -l | tr -d ' ')"

fresh
for i in 1 2 3 4 5 6 7 8; do RUN_LOG="$WL" log_append dispatch "row=R$i" & done
wait
reader_events "$WP" >/dev/null
expect_eq "eight appends racing all land, and a read finds the log the copy's" "9|same|0" \
  "$(wc -l < "$WL" | tr -d ' ')|$(same)|$(hands "$WL" log-mend)"

section "EDGE"
# fails-when: a read compares the log with its copy whole (freshness is a whole read), the line at the kept edge is
# not compared, or the whole comparison does not run at the session's start and at a rebuild.
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/present.sh"
CT="$SWT/count"; PS="$SW/.bionic/tmp/present/w.state"
grow() { local i; for i in "$@"; do RUN_LOG="$WL" log_append dispatch "row=R$i"; done; }
counted() { : > "$CT"; BIONIC_COUNT="$CT" "$@" >/dev/null; grep '^bytes ' "$CT"; }
ss_start() {
  printf '{"session_id":"e5d4c3b2-1a09-4876-9b5c-4d3e2f1a0b9c","cwd":"%s","source":"startup"}' "$SW" \
    | (cd "$SW" && env CLAUDE_PROJECT_DIR="$SW" HOME="$SWT/home" BIONIC_CLAUDE_HOME="$SWT/home/.claude" \
        CLAUDE_CODE_SESSION_ID=e5d4c3b2-1a09-4876-9b5c-4d3e2f1a0b9c bash "$BIONIC_HOOKS_DIR/session-start.sh" >/dev/null 2>&1)
}
fresh; grow 1 2 3 4 5 6 7 8 9 10; reader_events "$WP" >/dev/null; grow 11 12 13
EB="$(( 2 * $(tail -n 4 "$WL" | wc -c) ))"
expect_eq "E1 a log grown by 3 lines is compared with its copy from the line at its edge on, and the copy is not read whole" \
  "bytes _log_edge $EB" "$(counted reader_events "$WP" | grep '^bytes _log')"
expect_eq "E1-1 …and the next read, nothing grown, from that edge again: the last line alone" \
  "bytes _log_edge $(( 2 * $(tail -n 1 "$WL" | wc -c) ))" "$(counted reader_events "$WP" | grep '^bytes _log')"
expect_match "E1-2 a plant whose freshness is a whole read reads the log and the copy whole" "*bytes _log_same *" \
  "$( _log_edge() { return 2; }; counted reader_events "$WP")"

fresh; grow 1 2 3; reader_events "$WP" >/dev/null
sed -i '' 's/row=R3/row=R9/' "$WL"; expect_eq "E2 control: the last line read is rewritten in place" "differs|1" "$(same)|$(/usr/bin/grep -c 'row=R9' "$WL")"
reader_events "$WP" >/dev/null
expect_eq "E2 a rewrite of the line at the edge is found by the next read: restored, with one line that says so" \
  "same|0|1" "$(same)|$(/usr/bin/grep -c 'row=R9' "$WL")|$(hands "$WL" log-mend)"

fresh; grow 1 2 3; reader_events "$WP" >/dev/null
sed -i '' 's/row=R2/row=R8/' "$WL"; reader_events "$WP" >/dev/null
expect_eq "E3 a same-size rewrite before the edge is not found by the next read, which compares from the edge" \
  "differs|1|0" "$(same)|$(/usr/bin/grep -c 'row=R8' "$WL")|$(hands "$WL" log-mend)"
ss_start
expect_eq "E4 …it is found at the session's start: restored, with one line that says so" \
  "same|0|1" "$(same)|$(/usr/bin/grep -c 'row=R8' "$WL")|$(hands "$WL" log-mend)"

fresh; grow 1 2 3; rm -f "$PS"; present_at "$WP"; rc=$?
expect_eq "E5 control: the kept state is built" "0|$PS" "$rc|$PRESENT_FILE"
sed -i '' 's/row=R2/row=R8/' "$WL"; present_at "$WP"
expect_eq "E5 a read of the kept state, fresh, leaves a same-size rewrite before its edge" "differs|0" "$(same)|$(hands "$WL" log-mend)"
rm -f "$PS"; present_at "$WP"
expect_eq "E6 …a rebuild of the kept state finds it: restored, with one line that says so" "same|0|1" \
  "$(same)|$(/usr/bin/grep -c 'row=R8' "$WL")|$(hands "$WL" log-mend)"
present_at "$WP"; grow 21 22; E7="$(counted present_at "$WP")"
E7E="${E7%%$'\n'*}"; E7P="${E7#*$'\n'}"
expect_eq "E7 a grown log read through the kept state: one comparison from the edge, the module taking the same bytes" \
  "bytes _log_edge|bytes present_at|$(( 2 * $(tail -n 3 "$WL" | wc -c) ))|$(tail -n 3 "$WL" | wc -c | tr -d ' ')" \
  "${E7E% *}|${E7P% *}|${E7E##* }|${E7P##* }"
rm -rf "$SWT"

finish
