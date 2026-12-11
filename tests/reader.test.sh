#!/bin/bash
# tests/reader.test.sh — payload/scripts/reader.sh: `reader <plan> <question>` folds a run's log and answers one question.
#
#   §FOLD     a repeated line counts once, a later value answers, a cancelled line is absent, a step written again answers;
#             an act by hand taken again at another time counts again.
#   §NAME     every answer over a planted log equals the answer over it with each line's fields moved.
#   §FORM     a yes or no answer prints nothing; value lines are `key=value`; list lines start `run/v1|`; `log` prints
#             the lines of the home's log verbatim.
#   §UNKNOWN  an unlisted question exits 2 and prints the list.
#   §REST     the twelve log-side questions each answer a planted log in their form, honour the fold, and
#             answer the same with each line's fields moved.
#   §STATUSES the one pass over every row the facts name answers each Tasks row as its own status ask does, the
#             same with each line's fields moved, and the ledger's findings over it are the launched rows not
#             dispatched under a name.
#   §HEADER     the plan's header keys, its body never read as one, CR-only line ends too.
#   §ROW        a Tasks row is its nine authored cells, named by the table's header.
#   §CRITERION  a criterion is its Test design row, an escaped bar kept as a bar.
#   §NEW-WORDS  a plan whose criteria table is headed Test design, with Test type and Test, answers every reader of
#               the table, each criterion with its type, and the Step 2 card draws its spec.
#   §OLD-WORDS  the same plan under Eval design, with Eval type and Eval, gives every one of those answers unchanged.
#   §IN-PLACE   a plan holding no criteria table reads them from the spec its header names, and each criterion's task
#               from the serves cells naming it; a plan holding its own table is read from it.
#   §CELL       a criterion is discharged only by a standing proof, waiver or approval naming it; at 15 its
#               verdict is the one an untimed proof the act wrote carries, else the evidence review at the head.
#   §JOIN       a plan's log is found by its name; a header key pointing elsewhere is only words.
#   §READY      ready reads a row's deps from its Tasks cell when the caller names none.
#   §JOIN-15    a nine-cell row's waits are its deps and what its kind and step imply.
#   §SECTION    a task's own section is the heading whose first word is its id, read to the next heading.
#   §PLACES     a plan at each place the run walk admits reads its record; any other place is refused.
#   §TABLE      a fenced table is prose, the heading reads in either case and may go on, the header line is the
#               one naming the key column, and a lone CR ends a line.
#   §WAITS      each row a read names carries the reads naming it; a row reading its own id waits on itself, and
#               one reading live:head still writes the settled head.
#   §HALF       a run is its log: a plan at 14 with its old homes and no log has no event, and the fold's key names
#               the log and no other file of the record.
#   §ASK-LOG    lib/owed.sh writes each act on an ask to the run's log on its own clock, and reads the log as one list.
#   §ASK-DOORS  a passing reading closes its question's waiver; the Stop over an approved plan closes the step asks.
#               A registered proof is one proof event in the run's log, the plan byte for byte as it was; a
#               registered walk discharges each criterion it confirms by one proof naming it.
#   §HANDS      an amend, a hold, an extension, an adoption, a by-hand landing and a person's stop of a run each leave
#               one hand event with its reason, through the one writer that refuses an act with none; the tick's
#               withdrawal of a request for the load leaves none.
#   §SESSION    an order, a handoff and a session are the log's, each the last of its kind; a session counts once,
#               by its first act.
#   §HELD       the run's held place, its order and its sessions answer as the whole fold over every plan this suite built;
#               the place is the run's kept present, a stop event folded into it, and a copy made again read whole.
#   §FOLD-SHELL in a hold the step and an approval answer from the fold read into this shell, with no program on PATH, as
#               the questions do; a fold loaded for a path and key is served from the shell, another key reads the file again.
#   §FOLD-INDEX the step and the approvals are noted by the fold's own pass and kept beside the facts the hold takes from
#               the present or lays over, under its key; a loaded fold or the hold's facts text is answered from it, no walk.
#   §FILTER     each narrow asker's filter answers as the whole kept fold of its records, its first event load-bearing;
#               a filter reads the hold's copy in a held command and keeps nothing; a log joined to no plan is unread;
#               the overlay of a pending line is the fold of the facts and the line.
#   §IDENTITY   the reader declares each event type's identifying fields once; a proof's is one line naming its kind,
#               head, question, criterion, scope and point.
#   §FLAG       a flag review's rows read their own verdicts, and the gate rules those it confirms.
#   §PR         the run's pull request is the newest published fact of part pr; a reviews part at the same commit is a
#               fact of its own, and a run with no request answers nothing.
#   §USES       an ask a standing approval answers logs one use line; the report and the release card list its uses.
#   §GOALS      a goal's target written as a number word reads as its number; a goal record's result is its first
#               flush-left verdict line, a prose result: line before it read as none.

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
READER="${BIONIC_SCRIPTS_DIR}/payload/scripts/reader.sh"
D="$(mktemp -d)/docs"; H="$(printf 'a%.0s' {1..40})"; G="$(printf 'b%.0s' {1..40})"
plan() {
  mkdir -p "$D/plans/epic-x" "$D/record/$1"; printf '# %s\n' "$1" > "$D/plans/epic-x/$1.plan.md"
  cat > "$(rl "$1")"
}
rl() { run_log "$D/plans/epic-x/$1.plan.md"; }  # a fixture plan's log, named by its plan
ask() { bash "$READER" "$D/plans/epic-x/$W.plan.md" "$@"; }
keys() { ask "$@" | awk -F'|' '{ for (i = 2; i <= NF; i++) if ($i ~ /^(key|row)=/) print substr($i, 5) }' | tr '\n' ' '; }

section "FOLD"
W=fold; plan fold <<EOF
run/v1|ev=step|n=4|by=me|at=2026-11-01T00:00:01Z
run/v1|ev=published|row=T1|commit=c1|kind=queue|at=2026-11-01T00:00:02Z
run/v1|ev=published|row=T1|commit=c1|kind=queue|at=2026-11-01T00:00:03Z
run/v1|ev=published|row=T2|commit=c2|kind=hand|at=2026-11-01T00:00:04Z
run/v1|ev=ask|key=decide:D1|sent=s|at=2026-11-01T00:00:05Z
run/v1|ev=ask|key=decide:D2|sent=s|at=2026-11-01T00:00:06Z
run/v1|ev=ask|key=decide:D1|sent=s|reply=yes|at=2026-11-01T00:00:07Z
run/v1|ev=proof|kind=regression|head=$H|rc=1|at=2026-11-01T00:00:08Z
run/v1|ev=proof|kind=regression|head=$H|rc=0|at=2026-11-01T00:00:09Z
run/v1|ev=approval|key=step3|by=me|at=2026-11-01T00:00:10Z
run/v1|ev=approval|key=release|by=me|at=2026-11-01T00:00:11Z
run/v1|ev=cancel|of=approval|key=release|at=2026-11-01T00:00:12Z
run/v1|ev=step|n=5|by=me|at=2026-11-01T00:00:13Z
EOF
expect_eq "a repeated line counts once: two landings, not three" "T1 T2 " "$(keys landed)"
expect_eq "a later value answers: the replied ask is closed, the other open" "decide:D2 " "$(keys asks)"
ask green "$H"; expect_status "a later value answers: the regression rerun at rc=0 is green" 0 "$?"
expect_eq "a later value answers: one proof at the head, the later" "rc=0" "$(ask proof "$H" | grep -o 'rc=[0-9]')"
ask approved step3; expect_status "an approval no cancel names is a yes" 0 "$?"
ask approved release; expect_status "a cancelled approval is absent" 1 "$?"
expect_eq "the later step answers" "n=5 state=open" "$(ask step | tr '\n' ' ' | sed 's/ $//')"
printf 'run/v1|ev=step|n=4|by=me|at=2026-11-01T00:00:14Z\n' >> "$(rl fold)"; expect_eq "a step written again is the step the run went back to" "n=4 state=open " "$(ask step | tr '\n' ' ')"
W=fields; plan fields < /dev/null; bash -c '. "$1/proof.sh" && proof_step_event "$2" 8 cleanup=done && ! proof_step_event "$2" 8 merge=main' _ "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib" "$D/plans/epic-x/fields.plan.md"
expect_eq "a field given at the advance is in the step's answer, and one its step does not carry is refused unwritten" "n=8 cleanup=done state=open |1" "$(ask step | tr '\n' ' ')|$(grep -c . "$(rl fields)")"
W=apw; plan apw < /dev/null; AW="$(bash -c '. "$1/proof.sh" && proof_approval_event "$2" release by=me head="$3" && proof_approved_head "$2" release' _ "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib" "$D/plans/epic-x/apw.plan.md" "$H")"
expect_eq "an approval the one writer appends is the reader's yes, at the head it was given" "$H|0" "$AW|$(ask approved release; echo $?)"
# fails-when: an approval closes an ask, so open asks differ from the register's.
W=again; printf 'run/v1|ev=%s\n' 'ask|key=approve:release|sent=s|at=2026-11-01T00:00:01Z' 'approval|key=release|by=me|at=2026-11-01T00:00:02Z' | plan again
AG="$(keys asks)"; printf 'run/v1|ev=ask|key=approve:release|reply=approve|at=2026-11-01T00:00:03Z\n' >> "$(rl again)"
expect_eq "an approval alone closes no ask, and the reply on its round closes it" "approve:release |" "$AG|$(keys asks)"
# fails-when: a proof's identity lacks its scope, so a piece replaces a whole reading.
W=scope; plan scope <<EOF
run/v1|ev=proof|kind=review|head=$H|question=adversarial|result=pass|scope=whole|at=2026-11-01T00:00:01Z
run/v1|ev=proof|kind=review|head=$H|question=adversarial|result=pass|scope=piece|at=2026-11-01T00:00:02Z
run/v1|ev=proof|kind=review|head=$H|question=adversarial|result=fail|scope=piece|at=2026-11-01T00:00:03Z
EOF
expect_eq "a whole and a piece reading at one head are two facts, the later piece replacing the earlier" "whole/pass piece/fail " \
  "$(ask reviews "$H" | awk -F'|' '{ for (i = 2; i <= NF; i++) { if ($i ~ /^scope=/) s = substr($i, 7); if ($i ~ /^result=/) r = substr($i, 8) } printf "%s/%s ", s, r }')"
# fails-when: a review proof's identity lacks its record, or a check's lets a rerun replace it.
W=records; plan records <<EOF
run/v1|ev=proof|kind=review|head=$H|question=structure|result=fail|scope=piece|evidence=r/b.md|at=2026-11-01T00:00:01Z
run/v1|ev=proof|kind=review|head=$H|question=structure|result=fail|scope=piece|evidence=r/c.md|at=2026-11-01T00:00:02Z
run/v1|ev=proof|kind=check|head=$H|rc=1|evidence=r/1.log|at=2026-11-01T00:00:03Z
run/v1|ev=proof|kind=check|head=$H|rc=0|evidence=r/2.log|at=2026-11-01T00:00:04Z
EOF
expect_eq "two review records of one question at one head and scope both stand, and a check's rerun replaces it" "r/b.md r/c.md r/2.log " \
  "$(ask proof "$H" | awk -F'|' '{ for (i = 2; i <= NF; i++) if ($i ~ /^evidence=/) printf "%s ", substr($i, 10) }')"

# fails-when: two open debts are one fact; a burned debt closes another kind; a writer skips the log.
W=debtkind; plan debtkind < /dev/null
dk() { ( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/proof.sh" && "$@" ); }; DK="$D/plans/epic-x/debtkind.plan.md"
dkinds() { ask debts | awk -F'|' '{ for (i = 2; i <= NF; i++) if ($i ~ /^kind=/) printf "%s ", substr($i, 6) }'; }
for k in duplicate unpinned-pair; do dk proof_debt_event "$DK" concept=cv kind=$k sites=a.sh:1 raised-by=r.md touches=1; done
expect_eq "two open debts of one concept and two kinds are two facts" "duplicate unpinned-pair " "$(dkinds)"
dk proof_debt_event "$DK" concept=cv kind=duplicate sites=a.sh:1 raised-by=r.md touches=1 burned=T9
expect_eq "a burned debt closes the debt of its own kind, and the other stays open" "unpinned-pair " "$(dkinds)"
dk proof_decision_event "$DK" d=D4 verb=ruled said=1 by="$GIT_AUTHOR_NAME" "title=the fourth"; dk proof_decision_event "$DK" d=D4 verb=put by=orchestrator "title=the fourth"
expect_eq "a decision ruled and put again by its writer: the ledger answers each round, numbered in order, and the log is the record's one file" \
  "Δ0/ruled Δ1/put |run.log" "$(ask ledger D4 | sed -n 's/.*|entry=\([^|]*\)|.*|verb=\([a-z]*\)|.*/\1\/\2/p' | tr '\n' ' ')|$(ls "$D/record/debtkind")"

# fails-when: two hand acts equal but for time are one fact; two untimed equal lines are not two; a cancel misses one.
W=twice; plan twice <<EOF
run/v1|ev=hand|what=amend|name=w1|by=s|why=the brief missed a.sh|at=2026-11-01T00:00:01Z
run/v1|ev=hand|what=amend|name=w1|by=s|why=the brief missed a.sh|at=2026-11-01T00:00:02Z
run/v1|ev=hand|what=stop-run|name=w2|why=an older line
run/v1|ev=hand|what=stop-run|name=w2|why=an older line
EOF
whats() { ask hands | awk -F'|' '{ for (i = 2; i <= NF; i++) if ($i ~ /^what=/) printf "%s ", substr($i, 6) }'; }
expect_eq "two amends of one agent for one reason at two times are two acts; two equal untimed lines are one" "amend amend stop-run " "$(whats)"
printf 'run/v1|ev=cancel|of=hand|what=amend|name=w1|by=s|why=the brief missed a.sh|at=2026-11-01T00:00:03Z\n' >> "$(rl twice)"
expect_eq "…and a cancel naming the act by its fields retracts it at each time it was taken" "stop-run " "$(whats)"

section "NAME"
QS=("step" "approved step3" "approved release" "green $H" "green $G" "proof $H" "proof $H regression" "landed" "asks")
answers() { local q; for q in "${QS[@]}"; do W=$1; out="$(ask $q)"; printf '%s rc=%s %s\n' "$q" "$?" "$out"; done; }
awk -F'|' -v OFS='|' '{ f = $2; for (i = 2; i < NF; i++) $i = $(i + 1); $NF = f; print }' \
  "$(rl fold)" | plan moved
expect_regex "the moved log has ev off its place" '^run/v1\|n=4\|by=me\|at=[^|]*\|ev=step$' "$(head -1 "$(rl moved)")"
expect_contains "the planted log answers a list with lines" "proof $H rc=0 run/v1|ev=proof|" "$(answers fold)"
expect_eq "every answer is the same with each line's fields moved" "$(answers fold)" "$(answers moved)"

section "FORM"
W=fold; out="$(ask approved step3)"; expect_status "a yes exits 0" 0 "$?"; expect_empty "a yes prints nothing" "$out"
out="$(ask green "$G")"; expect_status "a no exits 1" 1 "$?"; expect_empty "a no prints nothing" "$out"
out="$(ask step)"; expect_nonempty "a value answer prints" "$out"
expect_eq "every value line is key=value" "" "$(printf '%s\n' "$out" | grep -Ev '^[a-z][a-z0-9_-]*=')"
out="$(ask landed; ask asks; ask proof "$H")"; expect_eq "the lists print four lines" 4 "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
expect_eq "every list line starts run/v1|" "" "$(printf '%s\n' "$out" | grep -v '^run/v1|ev=')"
W=done; printf 'run/v1|ev=step|n=9|by=me|at=2026-11-01T00:00:01Z\n' | plan done
expect_eq "a run at Step 9 is delivered" "n=9 state=delivered" "$(ask step | tr '\n' ' ' | sed 's/ $//')"
W=gone; printf 'run/v1|ev=step|n=6|at=2026-11-01T00:00:01Z\nrun/v1|ev=abandon|by=me|why=w|at=2026-11-01T00:00:02Z\n' | plan gone
expect_eq "an abandoned run says so" "n=6 state=abandoned" "$(ask step | tr '\n' ' ' | sed 's/ $//')"
p15() { printf -- '---\ncanonical_sdlc_version: 15\n---\n# %s\n' "$1" > "$D/plans/epic-x/$1.plan.md"; }
plan fresh < /dev/null; p15 fresh; p15 bare; printf 'run/v1|ev=abandon|by=me|why=w|at=2026-11-01T00:00:01Z\n' | plan left; p15 left
plan old < /dev/null
expect_eq "a page at 15 nothing has moved stands at step 0, open: its log empty, or none at all" "n=0 state=open|n=0 state=open" \
  "$(W=fresh; ask step | paste -sd' ' -)|$(W=bare; ask step | paste -sd' ' -)"
expect_eq "…one abandoned before a step reads abandoned at none, and a page not at 15 reads open at none, as before" \
  "state=abandoned|state=open" "$(W=left; ask step | paste -sd' ' -)|$(W=old; ask step | paste -sd' ' -)"

# fails-when: a page at 15 whose record holds files and no log reads open, or one whose record holds none reads unlogged.
p15 lost; mkdir -p "$D/record/lost"; printf 'a critic record\n' > "$D/record/lost/critic.md"
p15 hollow; mkdir -p "$D/record/hollow"
LOST_OPEN="$(bash -c '. "$1/run.sh" || exit 9; run_open "$2" >/dev/null 2>&1; echo $?' _ "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib" "$D/plans/epic-x/lost.plan.md")"
expect_eq "a page at 15 whose record holds files and no log reads unlogged, with no step, and is no open run; an empty record folder or none still reads open" \
  "state=unlogged|1|n=0 state=open|n=0 state=open" \
  "$(W=lost; ask step | paste -sd' ' -)|$LOST_OPEN|$(W=hollow; ask step | paste -sd' ' -)|$(W=bare; ask step | paste -sd' ' -)"

# A run's log in the tool's home, with no file at its address, reads its own step and not unlogged; the home needs a repository.
KP="$(cd "$(mktemp -d)" && pwd -P)"; git init -q "$KP"; mkdir -p "$KP/docs/plans/epic-x" "$KP/docs/record/kept"
KPP="$KP/docs/plans/epic-x/kept.plan.md"; printf -- '---\ncanonical_sdlc_version: 15\n---\n# kept\n' > "$KPP"
KL="$(run_log "$KPP")"; printf 'run/v1|ev=step|n=4|by=me|at=2026-11-01T00:00:01Z\n' > "$KL"
printf 'a critic record\n' > "$KP/docs/record/kept/critic.md"
expect_eq "a log in the home with no file at its address reads its step, not unlogged" "n=4 state=open|no" \
  "$(bash "$READER" "$KPP" step | paste -sd' ' -)|$([ -e "$KP/docs/record/kept/run.log" ] && echo yes || echo no)"
# fails-when: the log question is missing from the list, takes the kept state, or reads the address while the home holds the log.
expect_eq "the log question is listed, of form raw" "log raw" "$(W=fold; ask nosuch 2>&1 | /usr/bin/grep '^log ')"
printf 'run/v1|ev=dispatch|row=T%s|at=2026-11-01T00:00:0%sZ\n' 1 2 2 3 3 4 4 5 >> "$KL"
printf 'run/v1|ev=dispatch|row=X9|at=2026-11-01T00:00:09Z\n' > "$KP/docs/record/kept/run.log"
expect_regex "control: line 3 of the home's log is the second dispatch" '\|row=T2\|' "$(sed -n 3p "$KL")"
KQ="$(bash "$READER" "$KPP" log --line 3-4)"; KQ_RC=$?
expect_eq "log --line 3-4 prints lines 3 and 4 of the home's log, verbatim, exit 0" "$(sed -n 3,4p "$KL")|0" "$KQ|$KQ_RC"

section "UNKNOWN"
W=fold; out="$(ask nosuch 2>&1)"; expect_status "an unlisted question exits 2" 2 "$?"
for q in step approved proof green landed asks; do expect_contains "the refusal lists $q" "$q" "$out"; done
ask step >/dev/null; expect_status "a listed question is answered" 0 "$?"

section "REST"
W=rest; t=2026-11-02T00:00; plan rest <<EOF
run/v1|ev=ask|key=approve:step3|sent=s|at=${t}:01Z
run/v1|ev=ask|key=approve:release|sent=s|holds=T9|at=${t}:02Z
run/v1|ev=ask|key=decide:D1|sent=s|at=${t}:03Z
run/v1|ev=proof|kind=review|head=$H|question=adversarial|result=pass|at=${t}:04Z
run/v1|ev=proof|kind=review|head=$H|question=adversarial|result=pass|at=${t}:05Z
run/v1|ev=proof|kind=review|head=$G|question=structure|result=fail|at=${t}:06Z
run/v1|ev=waiver|question=evidence|head=$H|by=me|at=${t}:07Z
run/v1|ev=decision|d=D1|verb=put|at=${t}:08Z
run/v1|ev=decision|d=D1|verb=ruled|said=yes|at=${t}:09Z
run/v1|ev=decision|d=D2|verb=put|at=${t}:10Z
run/v1|ev=finding|ref=F1|to=defer|at=${t}:11Z
run/v1|ev=finding|ref=F2|to=carried|at=${t}:12Z
run/v1|ev=finding|ref=F1|to=fix|row=T5|at=${t}:13Z
run/v1|ev=debt|concept=c1|kind=k|at=${t}:14Z
run/v1|ev=debt|concept=c2|kind=k|at=${t}:15Z
run/v1|ev=debt|concept=c2|kind=k|burned=T4|at=${t}:16Z
run/v1|ev=admitted|id=d1|row=T3|at=${t}:17Z
run/v1|ev=admitted|id=d2|row=T3|at=${t}:18Z
run/v1|ev=void|id=d2|why=w|at=${t}:19Z
run/v1|ev=stop|session=s1|state=held|room=2|at=${t}:20Z
run/v1|ev=stop|session=s1|state=free|room=3|at=${t}:21Z
run/v1|ev=order|act=given|said=away|at=${t}:22Z
run/v1|ev=order|act=lifted|said=away|at=${t}:23Z
run/v1|ev=order|act=given|said=away|at=${t}:24Z
run/v1|ev=hand|kind=amend|lacked=x|at=${t}:25Z
run/v1|ev=published|row=T2|commit=c2|kind=hand|at=${t}:26Z
run/v1|ev=published|row=T1|commit=c1|kind=queue|at=${t}:27Z
run/v1|ev=dispatch|row=T3|name=w3|suites=a.test.sh|files=f|at=${t}:28Z
run/v1|ev=dispatch|row=T3|name=w3|suites=b.test.sh|files=f|at=${t}:29Z
run/v1|ev=tree|row=T3|path=/t3|branch=wt/T3|base=c0|at=${t}:30Z
run/v1|ev=returned|row=T3|why=red|at=${t}:31Z
run/v1|ev=dispatch|row=T4|name=w4|at=${t}:32Z
run/v1|ev=cancel|of=dispatch|row=T4|name=w4|at=${t}:33Z
run/v1|ev=handoff|path=/h1|at=${t}:34Z
run/v1|ev=handoff|path=/h2|at=${t}:35Z
run/v1|ev=handoff|path=/h1|at=${t}:36Z
run/v1|ev=verdict|row=T1|commit=c1|suite=s.test.sh|result=red|at=${t}:37Z
run/v1|ev=verdict|row=T1|commit=c1|suite=s.test.sh|result=green|at=${t}:38Z
run/v1|ev=verdict|row=T1|commit=c1|suite=s.test.sh|result=discarded|at=${t}:39Z
run/v1|ev=verdict|row=T1|commit=c1|suite=u.test.sh|result=discarded|at=${t}:40Z
run/v1|ev=verdict|row=T1|commit=c1|suite=u.test.sh|result=red|at=${t}:41Z
run/v1|ev=tree|row=T4|path=/t4|branch=wt/T4|base=c4|at=${t}:42Z
run/v1|ev=tree|row=T4|path=|branch=wt/T4|base=|why=removed|at=${t}:43Z
run/v1|ev=tree|row=T2|path=/t2|branch=wt/T2|base=c2|at=${t}:44Z
run/v1|ev=tree|row=T2|path=|branch=wt/T2|base=|why=removed|at=${t}:45Z
run/v1|ev=tree|row=T2|path=/t2|branch=wt/T2|base=c2|at=${t}:46Z
run/v1|ev=tree|row=T3|path=/t3u|branch=wt/T3|base=c0
EOF
plan_fixture_head 1 >> "$D/plans/epic-x/rest.plan.md"
for r in T1 T2 T3 T4; do printf '| %s | 4 | build | t | — | 30 | R | f | out/%s.md |\n' $r $r >> "$D/plans/epic-x/rest.plan.md"; done
REST=("holds|holds|rc=0 step 4,T9" "reviews|question|rc=0 adversarial,structure,evidence" "reviews $H|question|rc=0 adversarial,evidence"
  "ledger|verb|rc=0 put,ruled,put" "ledger D1|verb|rc=0 put,ruled" "findings|to|rc=0 carried,fix" "findings fix|ref|rc=0 F1"
  "debts|concept/id/ref|rc=0 F2,c1,d1" "stop|-|rc=0 room=3,session=s1,state=free,at=${t}:21Z,order=given,asks=3,ready="
  "order|-|rc=0 order=given,said=away,at=${t}:24Z" "hands|kind|rc=0 amend,hand" "handoff|-|rc=0 path=/h1,at=${t}:36Z"
  "status T3|-|rc=0 state=returned,files=f,name=w3,suites=b.test.sh,tree=/t3u,branch=wt/T3,base=c0" "status T2|-|rc=0 state=landed,tree=/t2,branch=wt/T2,base=c2,commit=c2"
  "status T4|-|rc=0 state=pending" "status T1|-|rc=0 state=landed,commit=c1" "ready T4 T1|-|rc=0 " "ready T4 T3|-|rc=1 "
  "ready T3|-|rc=1 " "ready T1|-|rc=1 " "verdicts|result|rc=0 green,red" "verdicts T9|result|rc=0 ")
pick() {
  awk -F'|' -v f="$1" 'BEGIN { n = split(f, w, "/") } { v = (f == "-") ? $0 : ""
    for (j = 1; j <= n && v == ""; j++) for (i = 2; i <= NF; i++) if (index($i, w[j] "=") == 1) v = substr($i, length(w[j]) + 2)
    printf "%s%s", (NR > 1 ? "," : ""), v }'
}
rest() { local r q f; for r in "${REST[@]}"; do q="${r%%|*}"; f="${r#*|}"; f="${f%%|*}"; out="$(ask $q)"; printf '%s|rc=%s %s\n' "$q" "$?" "$(printf '%s\n' "$out" | pick "$f")"; done; }
got="$(rest)"; for r in "${REST[@]}"; do expect_eq "${r%%|*} answers its fold" "${r##*|}" "$(printf '%s\n' "$got" | awk -v p="${r%%|*}|" 'index($0, p) == 1 { print substr($0, length(p) + 1) }')"; done
awk -F'|' -v OFS='|' '{ f = $2; for (i = 2; i < NF; i++) $i = $(i + 1); $NF = f; print }' "$(rl rest)" | plan restmoved
cp "$D/plans/epic-x/rest.plan.md" "$D/plans/epic-x/restmoved.plan.md"
expect_eq "the twelve answer the same with each line's fields moved" "$got" "$(W=restmoved; rest)"
expect_eq "the scheduler's trees: the latest timed tree line of each row" "T2=/t2 T3=/t3 T4=" "$( ( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/units.sh"
  _units_live "$D/plans/epic-x/rest.plan.md" ) | awk -F'\t' '$1 ~ /^T[234]$/ { print $1 "=" $4 }' | sort | paste -sd' ' -)"
ask status 2>/dev/null; expect_status "status with no row exits 2" 2 "$?"
ask ready 2>/dev/null; expect_status "ready with no row exits 2" 2 "$?"

section "STATUSES"
# fails-when: the one pass differs from a row's status ask, or the ledger's findings move.
W=sts; t=2026-11-03T00:00; plan sts <<EOF
run/v1|ev=verdict|row=T1|commit=c1|suite=s.test.sh|result=green|at=${t}:01Z
run/v1|ev=dispatch|row=T2|name=w2|files=f|suites=a.test.sh|at=${t}:02Z
run/v1|ev=dispatch|row=T3|name=w3
run/v1|ev=dispatch|row=T4|name=w4|at=${t}:03Z
run/v1|ev=candidate|row=T4|at=${t}:04Z
run/v1|ev=dispatch|row=T5|name=w5|at=${t}:05Z
run/v1|ev=ready|row=T5|at=${t}:06Z
run/v1|ev=dispatch|row=T6|name=w6|at=${t}:07Z
run/v1|ev=stalled|row=T6|at=${t}:08Z
run/v1|ev=dispatch|row=T7|name=w7|at=${t}:09Z
run/v1|ev=tree|row=T7|path=/t7|branch=wt/T7|base=c0|at=${t}:10Z
run/v1|ev=published|row=T7|commit=c7|kind=queue|at=${t}:11Z
run/v1|ev=dispatch|row=T8|name=w8|at=${t}:12Z
run/v1|ev=drop|row=T8|why=gone|at=${t}:13Z
run/v1|ev=drop|row=T9|why=gone|at=${t}:14Z
run/v1|ev=published|row=T9|commit=c9|kind=queue|at=${t}:15Z
run/v1|ev=dispatch|row=T10|name=w10|at=${t}:16Z
run/v1|ev=tree|row=T10|path=/t10|branch=wt/T10|base=c1|at=${t}:17Z
run/v1|ev=cancel|of=dispatch|row=T10|name=w10|at=${t}:18Z
run/v1|ev=tree|row=T10|path=|branch=wt/T10|base=|why=removed|at=${t}:19Z
run/v1|ev=dispatch|row=T11|name=a11|at=${t}:20Z
run/v1|ev=returned|row=T11|why=red|at=${t}:21Z
run/v1|ev=dispatch|row=T11|name=b11
run/v1|ev=finding|ref=F1|to=fix|row=X1|at=${t}:22Z
run/v1|ev=dispatch|row=T13|at=${t}:23Z
run/v1|ev=dispatch|row=T14|name=|suites=a.test.sh|at=${t}:24Z
EOF
plan_fixture_head 1 >> "$D/plans/epic-x/sts.plan.md"
STS_ROWS="T1 T2 T3 T4 T5 T6 T7 T8 T9 T10 T11 T12 T13 T14"
for r in $STS_ROWS; do printf '| %s | 4 | build | t | — | 30 | R | f | out/%s.md |\n' "$r" "$r" >> "$D/plans/epic-x/sts.plan.md"; done
sts_block() {
  printf '%s\n' "$1" | awk -v r="$2" 'index($0, "row=") == 1 { on = ($0 == "row=" r); seen = seen || on; next } on { print }
    END { if (!seen) print "state=pending" }'
}
STS="$(ask statuses)"; expect_status "ST-1 statuses answers" 0 "$?"
expect_eq "ST-2 the answer reads a landed row with its launch, tree and commit (the block reader proved on real output)" \
  "state=landed name=w7 tree=/t7 branch=wt/T7 base=c0 commit=c7" "$(sts_block "$STS" T7 | paste -sd' ' -)"
expect_eq "ST-3 one block for each row the facts name, in the order the facts first name it" \
  "T1 T2 T3 T4 T5 T6 T7 T8 T9 T10 T11 X1 T13 T14" "$(printf '%s\n' "$STS" | sed -n 's/^row=//p' | paste -sd' ' -)"
for r in $STS_ROWS; do
  expect_eq "ST-4 $r: the one answer is the row's own status ask" "$(ask status "$r")" "$(sts_block "$STS" "$r")"
done
ask status X1 >/dev/null 2>&1; expect_status "ST-5 X1 has no status of its own, the table lacking it" 1 "$?"
expect_eq "ST-5 and the one answer holds it as the facts do, for the caller's join to drop" "state=pending" "$(sts_block "$STS" X1)"
expect_regex "ST-6 the answer has lines to read" '^[1-9][0-9]*$' "$(printf '%s\n' "$STS" | grep -c .)"
expect_eq "ST-6 every line of it is key=value, the value form" "$(printf '%s\n' "$STS" | grep -c .)" "$(printf '%s\n' "$STS" | grep -c '^[a-z_]*=')"
awk -F'|' -v OFS='|' '{ f = $2; for (i = 2; i < NF; i++) $i = $(i + 1); $NF = f; print }' "$(rl sts)" | plan stsmoved
cp "$D/plans/epic-x/sts.plan.md" "$D/plans/epic-x/stsmoved.plan.md"
expect_eq "ST-7 the one answer is the same with each line's fields moved" "$STS" "$(W=stsmoved; ask statuses)"
expect_eq "ST-8 the ledger's findings over the one answer: the launched rows not dispatched under a name" \
  "evidence T4,evidence T5,evidence T6,evidence T11,evidence T13,evidence T14|rc=1" \
  "$( ( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/units.sh"; o="$(units_findings "$D/plans/epic-x/sts.plan.md" "")"; rc=$?
      printf '%s|rc=%s' "$(printf '%s\n' "$o" | paste -sd, -)" "$rc" ) )"

EVAL='| Requirement | Approach | Criterion | Test type | Test | Fails when |
|---|---|---|---|---|---|
| REQ-7 | planted | AC-7.1 | unit | `cell` \| `row` | none |
| REQ-7 | planted | AC-7.2 | unit | e2 | f2 |
| REQ-7 | planted | AC-7.3 | unit | e3 | f3 |
| REQ-7 | planted | AC-7.4 | unit | e4 | f4 |
| REQ-7 | planted | AC-7.5 | unit | e5 | f5 |'
mkdir -p "$D/plans/epic-x" "$D/record/new"
cat > "$D/plans/epic-x/new.plan.md" <<EOF
---
canonical_sdlc_version: 15
rigor: single
scale-recommendation: 'one wave'
---

## Goal

release: none, said in prose.

## Test design

$EVAL

## Tasks

| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
| T1 | 4 | build | Read the plan. | — | 120 | REQ-7 | a.sh, b.sh | out/T1.md |
| T2 | 4 | build | Ask the log. | T1 | 60 | REQ-4 | c.sh | out/T2.md |
| T3 | 4 | build | Wait on two. | T1, T9 | 30 | REQ-4 | d.sh | out/T3.md |
EOF
flat() { ask "$@" | tr '\n' ' ' | sed 's/ $//'; }

section "HEADER"
W=dq; printf -- '---\ncanonical_sdlc_version: 15\nscale-recommendation: "one wave: one plan"\n---\n' > "$D/plans/epic-x/dq.plan.md"
expect_eq "a header key, its quotes dropped" "scale-recommendation=one wave: one plan" "$(ask header scale-recommendation)"
W=new; expect_eq "the newer header, its quotes dropped" "canonical_sdlc_version=15 rigor=single scale-recommendation=one wave" "$(flat header)"
ask header sdlc-step; expect_status "a key the header lacks answers no" 1 "$?"
W=cr; plan cr < /dev/null; printf -- '---\rrigor: double\rabandoned: 2026-11-01\r---\rbody: no\r' > "$D/plans/epic-x/cr.plan.md"
expect_eq "a CR-only header reads key by key, as a CRLF one does" "rigor=double abandoned=2026-11-01|rigor=double" \
  "$(flat header)|$(printf -- '---\r\nrigor: double\r\n---\r\n' > "$D/plans/epic-x/cr.plan.md"; ask header)"
printf -- '---\ngoals: a · one (x)\nrigor: double\ngoals: b · two (y)\n---\ngoals: body\n' > "$D/plans/epic-x/cr.plan.md"
every() { ( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/plan-read.sh" && plan_read_header "$D/plans/epic-x/cr.plan.md" "$@" ) | tr '\n' '|'; }
expect_eq "a repeated key answers its first line, and with all every line of it in the header, the body not read" \
  "goals=a · one (x)||goals=a · one (x)|goals=b · two (y)|" "$(every goals)|$(every goals all)"
headed() { printf -- "$1" > "$D/plans/epic-x/hd.plan.md"; ( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/plan-read.sh" && plan_read_headed "$D/plans/epic-x/hd.plan.md" ); echo "$?"; }
expect_eq "a page opens with a header when its first line is the fence, keyless, CRLF or CR-only alike" "0 0 0 0" \
  "$(headed '---\n---\n') $(headed '---\nrigor: double\n---\n') $(headed '---\r\n---\r\n') $(headed '---\rbody\r')"
expect_eq "…and has none when its first line is anything else, the page empty, or no page there" "1 1 1 1 2" \
  "$(headed '# A page\n') $(headed '\n---\nrigor: double\n---\n') $(headed ' ---\n---\n') $(headed '') $( ( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/plan-read.sh" && plan_read_headed "$D/plans/epic-x/none.plan.md" ); echo "$?")"
rm -f "$D/plans/epic-x/hd.plan.md"

section "ROW"
W=new; expect_eq "a row is its nine authored cells" \
  "id=T2 step=4 kind=build task=Ask the log. deps=T1 size=60 serves=REQ-4 files=c.sh artifact=out/T2.md" "$(flat row T2)"
ask row T9; expect_status "a row the table lacks answers no" 1 "$?"
ask row; expect_status "row with no id is refused" 2 "$?"

section "CRITERION"
W=new; expect_eq "a criterion is its Test design row, an escaped bar read as a bar" \
  "requirement=REQ-7 approach=planted criterion=AC-7.1 test-type=unit test=\`cell\` | \`row\` fails-when=none" "$(flat criterion AC-7.1)"
ask criterion AC-9.9; expect_status "a criterion the Test design lacks answers no" 1 "$?"

words_plan() {
  mkdir -p "$D/plans/epic-x" "$D/record/$1"
  cat > "$D/plans/epic-x/$1.plan.md" <<EOF
---
canonical_sdlc_version: 15
rigor: double
scale: wave
---

## Goal

One plan, written in two spellings.

## Tasks

| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
| T1 | 4 | build | the build | — | 30 | REQ-1 | a.sh | — |
| T9 | 9 | close | the close | — | 10 | REQ-1 | — | — |

## $2

| Requirement | Approach | Criterion | $3 | $4 | Fails when | Task |
|---|---|---|---|---|---|---|
| REQ-1 | a suite | AC-1.1 | unit | \`tests/x.test.sh §ONE\` | it reds | T1 |
| REQ-1 | a suite | AC-1.2 | live | \`bash payload/hooks/session-poker.sh landing-report --hand-holds\` at the close | above zero | 9 |
| REQ-1 | a suite | AC-1.3 | static | "the quoted words" | — | T1 |
EOF
  : > "$(rl "$1")"
}
words_spec() {
  mkdir -p "$1"
  cat > "$1/wave-98-words.spec.md" <<EOF
---
sdlc-step: 2
---

# words · spec

## Goal

Read one table in two spellings.

## Design

- **\`lib/words.sh\`** The one reader. (D1; REQ-1)

## $2

| Requirement | Approach | Criterion | $3 | $4 | Fails when |
|---|---|---|---|---|---|
| REQ-1 | a suite | AC-1.1 the first | unit | \`bash tests/x.test.sh\` | it reds |
| REQ-1 | a suite | AC-1.2 the second | live | \`bash tests/y.test.sh\` | it reds |
EOF
}
words_wall() {
  bash -c 'L="$1"; shift; . "$L/root.sh" && . "$L/run.sh" && . "$L/units.sh" && . "$L/walls.sh" >/dev/null 2>&1 || exit 9
    PLAN="$1"; RIGOR="$(plan_frontmatter_get "$1" rigor)"; shift; "$@"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$@"
}
words() {
  local p="$D/plans/epic-x/$1.plan.md"
  printf 'criterion %s\n' "$(W=$1 flat criterion AC-1.1)" "$(W=$1 flat criterion AC-1.2)"
  printf 'tiers %s\n' "$( ( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/reader.sh" && reader_cells "$p" ) | awk -F'\037' '{ printf "%s:%s ", $1, $4 }')"
  printf 'fails-when %s\n' "$(words_wall "$p" matrix_fails_when_missing "$p")"
  printf 'sums %s\n' "$( ( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/plan-read.sh" && plan_read_criterion_sums "$p" test ) | tr '\t\n' ':;')"
  printf 'close %s\n' "$(words_wall "$p" matrix_close_rows "$p" | paste -sd' ' -)"
}
words_card() {
  local o rc
  o="$(bash "${BIONIC_SCRIPTS_DIR}/payload/scripts/card.sh" step2 "$1/wave-98-words.spec.md" 2>&1)"; rc=$?
  printf '%s\nrc=%s\n' "$(printf '%s\n' "$o" | /usr/bin/grep -v 'wave-98-words.spec.md')" "$rc"
}
words_plan words-new 'Test design' 'Test type' Test
words_plan words-old 'Eval design' 'Eval type' Eval
WS="$(mktemp -d)"; words_spec "$WS/new" 'Test design' 'Test type' Test; words_spec "$WS/old" 'Eval design' 'Eval type' Eval
WORDS_NEW="$(words words-new)"; WORDS_OLD="$(words words-old)"
word() { printf '%s\n' "$2" | sed -n "s/^$1 //p" | paste -sd'|' -; }

section "NEW-WORDS"
# fails-when: a Test design plan reads as no criteria, an empty type, no rows for a wall, or a refused Step 2 card.
expect_eq "NW-1 a criterion under Test design is its row, its type and its test under the keys test-type and test" \
  "requirement=REQ-1 approach=a suite criterion=AC-1.1 test-type=unit test=\`tests/x.test.sh §ONE\` fails-when=it reds task=T1" \
  "$(W=words-new flat criterion AC-1.1)"
expect_eq "NW-2 every criterion has its tier from its Test type" "AC-1.1:T1 AC-1.2:T3 AC-1.3:T0 " "$(word tiers "$WORDS_NEW")"
expect_eq "NW-3 the fails-when wall is handed the rows, and names the one with none" "AC-1.3" "$(word fails-when "$WORDS_NEW")"
expect_eq "NW-4 the stale check sums each criterion and reads its Test cell" \
  "AC-1.1:#:\`tests/x.test.sh §ONE\`;AC-1.2:#:\`bash payload/hooks/session-poker.sh landing-report --hand-holds\` at the close;AC-1.3:#:\"the quoted words\";" \
  "$(word sums "$WORDS_NEW" | sed -E 's/:[0-9]+:/:#:/g')"
expect_eq "NW-5 the close's row is the criterion owed at 9 whose Test is its measure" "AC-1.2" "$(word close "$WORDS_NEW")"
WC_NEW="$(words_card "$WS/new")"
expect_eq "NW-6 the Step 2 card draws a spec headed Test design, its two criteria counted" "rc=0|1" \
  "$(printf '%s\n' "$WC_NEW" | tail -1)|$(printf '%s\n' "$WC_NEW" | awk '$1 == "REQ-1" && $(NF - 1) == 1 && $(NF - 3) == 1 { n++ } END { print n + 0 }')"

section "OLD-WORDS"
# fails-when: the same plan under the old heading answers otherwise, gives a wall no rows, or the card refuses it.
expect_eq "OW-1 the old plan's criterion reads its type and its test under the same keys" "test-type=unit|test=\`tests/x.test.sh §ONE\`" \
  "$(W=words-old ask criterion AC-1.1 | /usr/bin/grep -e '^test-type=' -e '^test=' | paste -sd'|' -)"
expect_eq "OW-2 each reader answers the old plan as it answers the new: the reader, its tiers, the fails-when wall, the sums, the close's row" \
  "$WORDS_NEW" "$WORDS_OLD"
expect_eq "OW-3 the Step 2 card draws the old spec as it draws the new" "$WC_NEW" "$(words_card "$WS/old")"
expect_eq "OW-4 the old row sums as it did before the new words, so a sum a dispatch recorded still holds its cites" \
  "AC-1.1:3503496114:" "$(word sums "$WORDS_OLD" | cut -d';' -f1 | cut -d: -f1-2):"

section "IN-PLACE"
# fails-when: a plan with no table reads none though its spec has them; its own table is ignored; serves cells are not read.
inplace_plan() {
  mkdir -p "$D/plans/epic-x" "$D/record/$1"
  { printf -- '---\ncanonical_sdlc_version: 15\nrigor: double\nscale: wave\nspec: %s\n---\n\n## Goal\n\nRead in place.\n\n' "$2"
    plan_fixture_head
    printf '| T1 | 4 | build | one | — | 30 | REQ-1, AC-1.2 | a.sh | — |\n| T2 | 4 | build | two | — | 30 | AC-1.1, AC-1.2 | b.sh | — |\n'
    [ -z "${3:-}" ] || printf '\n## Test design\n\n| Requirement | Approach | Criterion | Test type | Test | Fails when | Task |\n|---|---|---|---|---|---|---|\n%s\n' "$3"
  } > "$D/plans/epic-x/$1.plan.md"
  : > "$(rl "$1")"
}
mkdir -p "$D/specs/epic-x"
printf -- '---\nsdlc-step: 2\n---\n\n## Goal\n\nThe criteria.\n\n## Test design\n\n%s\n' \
  '| Requirement | Approach | Criterion | Test type | Test | Fails when |
|---|---|---|---|---|---|
| REQ-1 | a suite | AC-1.1 | unit | `tests/x.test.sh §ONE` | it reds |
| REQ-1 | a suite | AC-1.2 | hermetic | `tests/x.test.sh §TWO` | it reds |
| REQ-1 | a suite | AC-1.3 | static | `tests/x.test.sh §THREE` | it reds |' > "$D/specs/epic-x/inplace.spec.md"
inplace_plan inplace specs/epic-x/inplace.spec.md
inplace_plan inplace-own specs/epic-x/inplace.spec.md '| REQ-9 | its own | AC-9.1 | unit | `tests/own.test.sh` | it reds | T1 |'
inplace_plan inplace-none specs/epic-x/absent.spec.md
pr_lib() { ( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/reader.sh" && "$@" ); }
ip_list() { pr_lib reader_cells "$D/plans/epic-x/$1.plan.md" | cut -d$'\037' -f1,8 | tr '\037\n' ': '; }
expect_eq "IP-1 a plan with no criteria table answers a criterion with the row of the spec its header names" \
  "requirement=REQ-1 approach=a suite criterion=AC-1.2 test-type=hermetic test=\`tests/x.test.sh §TWO\` fails-when=it reds" \
  "$(W=inplace flat criterion AC-1.2)"
expect_eq "IP-2 every criterion of the spec is the plan's, in the spec's order, with its requirement" \
  "AC-1.1:REQ-1 AC-1.2:REQ-1 AC-1.3:REQ-1 " "$(ip_list inplace)"
expect_eq "IP-3 a criterion's task is each row whose serves cell names it; a requirement there names no criterion" \
  "AC-1.1	T2;AC-1.2	T1,T2;" "$(pr_lib plan_read_criterion_task "$D/plans/epic-x/inplace.plan.md" | tr '\n' ';')"
expect_eq "IP-4 a plan that holds its own table is read from it, its Task cell answering, though its header names a spec" \
  "AC-9.1:REQ-9 |AC-9.1	T1" "$(ip_list inplace-own)|$(pr_lib plan_read_criterion_task "$D/plans/epic-x/inplace-own.plan.md")"
pr_lib reader_cells "$D/plans/epic-x/inplace-none.plan.md" >/dev/null; IP_NONE=$?
expect_eq "IP-5 a plan whose spec is not there names no criterion, beside IP-2's three over the same reader" "1|" \
  "$IP_NONE|$(ip_list inplace-none)"

section "CELL"
W=new; cat > "$(rl new)" <<EOF
run/v1|ev=proof|kind=eval|head=$H|ac=AC-7.1|rc=0|at=2026-11-01T00:00:01Z
run/v1|ev=cancel|of=proof|kind=eval|head=$H|ac=AC-7.1|at=2026-11-01T00:00:02Z
run/v1|ev=finding|ref=AC-7.1|severity=S2|at=2026-11-01T00:00:03Z
run/v1|ev=approval|key=AC-7.2|by=me|at=2026-11-01T00:00:04Z
run/v1|ev=proof|kind=eval|head=$H|ac=AC-7.4|rc=0|evidence=record/new/e4.md|at=2026-11-01T00:00:05Z
run/v1|ev=proof|kind=eval|head=$H|ac=AC-7.3|rc=1|at=2026-11-01T00:00:06Z
run/v1|ev=waiver|ac=AC-7.5|head=$H|by=me|why=w|at=2026-11-01T00:00:07Z
run/v1|ev=proof|kind=eval|head=$H|ac=AC-9.9|rc=0|at=2026-11-01T00:00:08Z
run/v1|ev=proof|kind=review|question=evidence|head=$H|result=pass|evidence=record/new/a.md|at=2026-11-01T00:00:09Z
run/v1|ev=proof|kind=review|question=evidence|head=$G|result=fail|evidence=record/new/b.md|at=2026-11-01T00:00:10Z
EOF
cells() { local c; for c in 1 2 3 4 5; do printf '%s; ' "$(flat cell "AC-7.$c")"; done; }
expect_eq "discharged only with a standing proof, waiver or approval naming the criterion" \
  "state=pending; state=discharged by=approval; state=pending; state=discharged by=proof; state=discharged by=waiver; " "$(cells)"
every() { ( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/reader.sh" && reader_cells "$D/plans/epic-x/$W.plan.md" "$@" ) | tr '\037\n' ',;'; }
expect_eq "at 15 every criterion in one fold: its state, its tier by its test type, its proof's evidence, the evidence review at the head (failed, a finding; no head, none), its approval" \
  "AC-7.1,pending,,T1,,CONFIRMED,,REQ-7;AC-7.2,discharged,approval,T1,,CONFIRMED,me 2026-11-01 AC-7.2,REQ-7;AC-7.3,pending,,T1,,CONFIRMED,,REQ-7;AC-7.4,discharged,proof,T1,record/new/e4.md,CONFIRMED,,REQ-7;AC-7.5,discharged,waiver,T1,,CONFIRMED,,REQ-7;|REFUTED|" "$(every "$H")|$(every "$G" | cut -d, -f6)|$(every | cut -d, -f6)"
W=conf; plan conf <<< "run/v1|ev=proof|kind=eval|head=$H|ac=AC-7.4|rc=0|evidence=record/conf/e4.md|at=2026-11-01T00:00:05Z
run/v1|ev=approval|key=AC-7.4|by=me|said=saw it hold|at=2026-11-01T00:00:06Z
run/v1|ev=waiver|ac=AC-7.5|head=$H|by=me|why=w|evidence=record/conf/w5.md|at=2026-11-01T00:00:07Z
run/v1|ev=approval|key=AC-7.5|by=me|at=2026-11-01T00:00:08Z
run/v1|ev=approval|key=AC-7.2|by=me|at=2026-11-01T00:00:09Z"
cp "$D/plans/epic-x/new.plan.md" "$D/plans/epic-x/conf.plan.md"
conf() { every "$H" | tr ';' '\n' | awk -F, '$1 ~ /^AC-7\.[245]$/ { printf "%s=%s:%s:%s ", $1, $3, $5, $7 }'; }
expect_eq "at 15 an approval after the proof or the waiver confirms the criterion and leaves its discharge and evidence; alone it discharges" \
  "AC-7.2=approval::me 2026-11-01 AC-7.2 AC-7.4=proof:record/conf/e4.md:me 2026-11-01 saw it hold AC-7.5=waiver:record/conf/w5.md:me 2026-11-01 AC-7.5 |state=discharged by=proof" \
  "$(conf)|$(flat cell AC-7.4)"
W=fwd; plan fwd <<< "run/v1|ev=proof|kind=review|question=evidence|head=$G|result=fail|evidence=record/fwd/b.md|at=2026-11-01T00:00:10Z
run/v1|ev=proof|ac=AC-7.1|evidence=record/fwd/e1.log|auditor=CONFIRMED|at="
cp "$D/plans/epic-x/new.plan.md" "$D/plans/epic-x/fwd.plan.md"
( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/proof.sh" && proof_event "$D/plans/epic-x/fwd.plan.md" kind=eval "head=$H" ac=AC-7.4 evidence=record/fwd/e4.log auditor=CONFIRMED )
expect_eq "the proof appended at 15 is stamped with its instant" 1 "$(grep -c '^run/v1|ev=proof|kind=eval|.*|ac=AC-7.4|.*|auditor=CONFIRMED|at=20[0-9-]*T' "$(rl fwd)")"
fwd() { every "$@" | tr ';' '\n' | awk -F, '$1 == "AC-7.1" || $1 == "AC-7.4" { printf "%s=%s:%s ", $1, $3, $6 }'; }
expect_eq "at 15 a criterion takes the verdict the act carried on its proof, at any head; one named on a proof appended at 15 is the review's at the head" \
  "AC-7.1=proof:CONFIRMED AC-7.4=proof:REFUTED |AC-7.1=proof:CONFIRMED AC-7.4=proof: " "$(fwd "$G")|$(fwd)"
W=new; ask cell AC-9.9; expect_status "a criterion the plan lacks has no cell" 1 "$?"
ask cell; expect_status "cell with no criterion is refused" 2 "$?"

section "JOIN"
W=new; expect_eq "a plan with no pointer key reads its log by name" "state=discharged by=proof" "$(flat cell AC-7.4)"
W=ptr; awk '{ print } /^rigor:/ { print "log: record/new/run.log" }' "$D/plans/epic-x/new.plan.md" > "$D/plans/epic-x/ptr.plan.md"
expect_eq "a pointer key in the header is never followed: the approval the pointed-at log holds discharges nothing here" \
  "log=record/new/run.log state=pending" "$(flat header log) $(flat cell AC-7.2)"

section "READY"
W=new; printf 'run/v1|ev=%s|at=2026-11-01T00:00:09Z\n' 'published|row=T1|commit=c1|kind=queue' 'approval|key=step3|by=me' 'step|n=4' >> "$(rl new)"
readies() { local r; for r in "$@"; do ask ready $r; printf '%s=%s ' "${r// /+}" "$?"; done; }
expect_eq "ready reads the deps cell, and deps a caller names stand as given" "T2=0 T3=1 T3+T1=0 T1=1 T7=1 " "$(readies T2 T3 'T3 T1' T1 T7)"

JLOG="run/v1|ev=approval|key=step3|by=me|at=2026-11-03T00:00:01Z
run/v1|ev=step|n=4|at=2026-11-03T00:00:02Z
run/v1|ev=ask|key=approve:ship|sent=s|at=2026-11-03T00:00:03Z
run/v1|ev=ask|key=waive:F1|sent=s|at=2026-11-03T00:00:04Z
run/v1|ev=proof|kind=review|head=$H|question=adversarial|result=pass|at=2026-11-03T00:00:05Z"
printf '%s\n' "$JLOG" | plan w15
cat > "$D/plans/epic-x/w15.plan.md" <<'EOF'
## Tasks

| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
| B1 | 4 | build | t | — | 30 | R | src/b.sh, out/B1.md | out/B1.md |
| B2 | 4 | build | t | B1 | 30 | R | out/B2.md | out/B2.md |
| B3 | 6 | test | t | — | 30 | R | tests/b.test.sh | out/B3.md |
| B4 | 8 | integrate | t | — | 30 | R | out/B4.md | out/B4.md |
EOF
joined() {
  local h; h="$(ask holds | awk -F'|' '{ for (i = 2; i <= NF; i++) { if ($i ~ /^key=/) k = substr($i, 5); if ($i ~ /^holds=/) v = substr($i, 7) }; printf "%s>%s ", k, v }')"
  local rc; ask status Z9 >/dev/null; rc=$?; printf '%s; %s; %s; Z9=%s' "$(readies "$@")" "$(ask stop | grep '^ready=')" "$h" "$rc"
}
land() { printf 'run/v1|ev=published|row=%s|commit=c|kind=queue|at=2026-11-03T00:00:09Z\n' "$1" >> "$(rl "$W")"; }

section "JOIN-15"
W=w15; expect_eq "a nine-cell row waits on its deps and what its kind and step imply, and no approval holds it" \
  "B1=0 B2=1 B3=1 B4=1 ; ready=B1; waive:F1>B4 ; Z9=1" "$(joined B1 B2 B3 B4)"
land B1; expect_eq "a test row at Step 6 waits for the code writers before it" "B1=1 B2=0 B3=1 B4=1 ; ready=B2" "$(joined B1 B2 B3 B4 | cut -d';' -f1-2)"
printf '%s\n' "$JLOG" | plan w15s; printf '%s\n' '## Tasks' '' '| id | step | kind | task | deps | size | serves | Files | artifact |' '|---|---|---|---|---|---|---|---|---|' \
  '| B1 | 4 | build | t | — | 30 | R | src/b.sh | — |' '| B5 | 4 | build | t | approval:ship | 30 | R | src/e.sh | — |' > "$D/plans/epic-x/w15s.plan.md"
W=w15s; expect_eq "an approval a nine-cell row names in its deps holds it on its ask, and the row beside it is ready" \
  "B1=0 B5=1 ; ready=B1; approve:ship>B5 ; Z9=1" "$(joined B1 B5)"

section "SECTION"
SP="$D/plans/epic-x/sec.plan.md"
printf '%s\n' '## Tasks' '' '| id | task |' '|---|---|' '| T1 | one |' '' '## T1 — the first' '' 'Research to read: a.md' '' \
  'suites: a.test.sh, b.test.sh' '' '### T10: not the first' "T10's words." '## T2' > "$SP"
sect() { ( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/plan-read.sh" && plan_read_section "$SP" "$@" ); }
expect_eq "a section is the body under the heading whose first word is the id, to the next heading" \
  "Research to read: a.md||suites: a.test.sh, b.test.sh|" "$(sect T1 | tr '\n' '|')"
expect_eq "the first word is the whole id, its trailing colon dropped" "T10's words." "$(sect T10)"
expect_eq "a key line of the section answers its value" "a.test.sh, b.test.sh" "$(sect T1 suites)"
sect T2 >/dev/null; expect_status "a heading with no body is a section" 0 "$?"
sect T1 artifact >/dev/null; expect_status "a key the section lacks answers no" 1 "$?"
sect T3 >/dev/null; expect_status "a row with no heading of its own has no section" 1 "$?"

section "PLACES"
P="$(mktemp -d)"
at() {
  local d="$P/${1//\//-}" r; r="${1##*/}"; r="$d/record/${r%.plan.md}"
  mkdir -p "$d/${1%/*}" "$r"; printf '# r\n' > "$d/$1"
  printf 'run/v1|ev=published|row=T2|commit=c2|kind=queue|at=2026-11-01T00:00:02Z\n' > "$(run_log "$d/$1")"
  bash "$READER" "$d/$1" landed | grep -o 'row=T[0-9]'
}
for pl in plans/flat.plan.md plans/epic-y/nest.plan.md incidents/0001-x/plan.md; do expect_eq "$pl: its log is read from its record" \
  "row=T2" "$(at $pl)"; done
for pl in notes/w.plan.md plans/a/b/w.plan.md; do
  mkdir -p "$P/out/${pl%/*}"; printf '# r\n' > "$P/out/$pl"; bash "$READER" "$P/out/$pl" step 2>/dev/null
  expect_status "$pl: no place the walk admits, refused" 2 "$?"
done


section "TABLE"
TH='| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|'
TR='| T1 | 4 | build | real | — | 30 | R | a.sh | out/T1.md |'
tp() { printf '%s\n' "$2" > "$D/plans/epic-x/$1.plan.md"; }
tp tfence "## Goal
\`\`\`
## Tasks
$TH
| T1 | 4 | build | decoy | — | 30 | R | z.sh | out/T1.md |
\`\`\`
## Tasks
$TH
$TR"
tp tsuffix "## Tasks (amended)

$TH
$TR"
tp tlower "## tasks

$TH
$TR"
tp tnote "## Tasks

| note | here |
|---|---|
$TH
$TR"
printf '## Tasks\r\r%s\r%s\r' "$(printf '%s' "$TH" | tr '\n' '\r')" "$TR" > "$D/plans/epic-x/tcr.plan.md"
expect_eq "a fenced table is prose, the heading reads in either case and may go on, the header names id, a lone CR ends a line" \
  "tfence=real tsuffix=real tlower=real tnote=real tcr=real " \
  "$(for W in tfence tsuffix tlower tnote tcr; do printf '%s=%s ' $W "$(ask row T1 | sed -n 's/^task=//p')"; done)"

section "WAITS"
cat > "$D/plans/epic-x/wr.plan.md" <<'EOF2'
## Tasks

| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
| C1 | 4 | build | t | C1 | 30 | R | src/c.sh | — |
| C2 | 6 | review | t | — | 30 | R | src/d.sh | — |
| C3 | 5 | test | t | C1 | 30 | R | record/C3.md | — |
EOF2
rw() { ( . "${READER%/reader.sh}/lib/reader.sh" && plan_read_waits "$D/plans/epic-x/wr.plan.md" ) | awk -F'\t' '$2 == "row" { printf "%s>%s<%s ", $1, $3, $4 }'; }
expect_eq "each row a wait names, with the waits that name it" "C1>C1<C1 C2>C1<live:head C3>C1<head,C1 C3>C2<head " "$(rw)"
section "HALF"
# fails-when: the reader translates the old homes, or the key sums a home beside the log.
HD="$D/record/half"; mkdir -p "$HD"; HP="$D/plans/epic-x/half.plan.md"; printf '## SDLC State\n\ncurrent: 4\n' > "$HP"
HDL="$(run_log "$HP")"
printf 'line/v1|ev=published|row=T1|commit=c1|kind=queue|by=-|why=-|at=2026-11-01T00:00:01Z\n' > "$HD/beside-a.log"
printf 'owed/v1|key=%s|state=open|sent=-|at=2026-11-01T00:00:0%s|title=t|reply=r\n' decide:D1 2 approve:x 3 > "$HD/beside-b.state"
hev() { ( . "${READER%/reader.sh}/lib/reader.sh" && reader_events "$HP" ); }
expect_eq "files beside a page with no log yield no event" "" "$(hev)"
printf 'run/v1|ev=published|row=T2|commit=c2|kind=queue|at=2026-11-03T00:00:05Z\n' > "$HDL"
expect_eq "…and once it has a log, its events are the log's lines, byte for byte" "$(cat "$HDL")" "$(hev)"
hkey() { TMPDIR="$HT" bash -c '. "$1/proof.sh" && _proof_facts "$2" >/dev/null && printf "%s" "$_PROOF_FACTS_KEY"' _ "${READER%/reader.sh}/lib" "$HP"; }
HT="$(mktemp -d)"; printf -- '---\ncanonical_sdlc_version: 15\n---\n# half\n' > "$HP"; printf 'cv | duplicate | a.sh:1 | raised-by r.md | touches 1 | —\n' > "$HD/debt.md"
HK1="$(hkey)"; printf '# l\n\n## Δ0 — D4 put (orchestrator 2026-11-01 9:00 AM PST): the fourth\n' > "$HD/design-ledger.md"
printf 'cv | duplicate | a.sh:1 | raised-by r.md | touches 1 | burned T9\n' > "$HD/debt.md"; HK2="$(hkey)"
printf 'run/v1|ev=step|n=4|at=2026-11-03T00:00:06Z\n' >> "$HDL"; HK3="$(hkey)"
expect_eq "the fold's key names the log and no other file of the record: an old home edited keeps it, the log appended moves it" \
  "1|same|moved" "$([ -n "$HK1" ] && echo 1)|$([ "$HK1" = "$HK2" ] && echo same || echo moved)|$([ "$HK2" = "$HK3" ] && echo same || echo moved)"
rm -rf "$HT"
section "ASK-LOG"
# fails-when: an act writes a file but the log, leaves no event or one off the library's clock, or a reopened round is numbered off its count.
AR="$(mktemp -d)"; AP="$AR/.bionic/docs/plans/epic-x/askl.plan.md"; AD="$AR/.bionic/docs/record/askl"; T0=1793577600
mkdir -p "${AP%/*}" "$AD"; printf '# askl\n' > "$AP"; ADL="$(run_log "$AP")"
ao() {
  local e="$1"; shift
  OWED_ROOT="$AR" OWED_PLAN="$AP" OWED_SID=s1 BIONIC_NOW_EPOCH="$e" \
    bash -c '. "$1/roots.sh" && . "$1/owed.sh" && shift && "$@"' _ "${READER%/reader.sh}/lib" "$@" 2>/dev/null
}
# owed_mark_sent <key> -> an open unsent item stamped sent, through the library's own act writer: the sent act the
# tool writes only behind a channel, written here without one. Exported, since ao runs the library in a child shell.
owed_mark_sent() {
  local key="${1:-}" f st
  _owed_key_ok "$key" || return 1
  key="$(owed_key "$key")"
  _owed_at || return 1; f="$_OWED_F"
  st="$(_owed_last "$key")" && [ -n "$st" ] || return 1
  case "$st" in "open	"*"	-") _owed_act "$f" - "$key" "$(_owed_round "$st")" "sent=$(owed_now)" ;; esac
}
export -f owed_mark_sent
ao $((T0 + 60)) owed_open waive:new "t new" "poker: r new"; ao $((T0 + 120)) owed_answer waive:new no
ao $((T0 + 180)) owed_mark_sent waive:new; ao $((T0 + 240)) owed_close waive:new waive
ao $((T0 + 300)) owed_open approve:step2 "t2" "poker: r2"; ao $((T0 + 360)) owed_close approve:step2 card
ao $((T0 + 420)) owed_open approve:step2 "t2" "poker: r2"; printf 'run/v1|ev=approval|key=step2|by=me|at=2026-11-02T00:08:00Z\n' >> "$ADL"
expect_eq "each act is an ask event in the run's log: open, answer, sent, close of the one; open, close, open of the other" \
  "waive:new waive:new waive:new waive:new approve:step2 approve:step2 approve:step2" \
  "$(awk -F'|' '$2 == "ev=ask" { for (i = 3; i <= NF; i++) if ($i ~ /^key=/) printf "%s ", substr($i, 5) }' "$ADL" 2>/dev/null | sed 's/ $//')"
expect_eq "…and the log is the one file of the record" "run.log" "$(ls "$AD")"
expect_eq "every round reads as one list, on the library's clock, the round opened again numbered 2" \
  "approve:step2 1 closed 2026-11-02T00:05:00Z 2026-11-02T00:06:00Z|approve:step2 2 open 2026-11-02T00:07:00Z -|waive:new 1 closed 2026-11-02T00:01:00Z 2026-11-02T00:04:00Z" \
  "$(ao "$T0" owed_rounds 'approve:step2|waive:.*' | tr '\t' ' ' | LC_ALL=C sort | paste -sd'|' -)"
expect_eq "the open list: the round open, with its title and prompt" "approve:step2 - t2 poker: r2" "$(ao "$T0" owed_list | tr '\t' ' ' | paste -sd'|' -)"
expect_eq "the answer reads on its closed round" "no 2026-11-02T00:02:00Z" "$(ao "$T0" owed_answer_of waive:new | cut -f1-2 | tr '\t' ' ')"
expect_eq "the reader gives a round whole, folded once: opened, sent, answered and closed in four events, one line" \
  "run/v1|ev=ask|key=waive:new|state=closed|by=waive|at=2026-11-02T00:04:00Z|opened=2026-11-02T00:01:00Z|sent=2026-11-02T00:03:00Z|round=1|answer=no|answered=2026-11-02T00:02:00Z|event=-" \
  "$(. "${READER%/reader.sh}/lib/reader.sh" && reader_ask_rounds "$AP" | /usr/bin/grep '|key=waive:new|')"
expect_eq "the library's open list and the reader's open asks agree, an approval with no reply beside the open round" "approve:step2|approve:step2 " \
  "$(ao "$T0" owed_list | cut -f1 | paste -sd' ' -)|$(W=askl; D="$AR/.bionic/docs"; keys asks)"

section "ASK-DOORS"
# fails-when: a passing reading leaves its waiver open; the Stop leaves step asks open or closes an unapproved plan's.
. "$(dirname "$0")/lib/bound-marker.sh"; . "$(dirname "$0")/lib/roster-row.sh"
POKER="${BIONIC_HOOKS_DIR}/session-poker.sh"; S31_STOP_HOOK="${BIONIC_HOOKS_DIR}/stop.sh"; . "$(dirname "$0")/session-poker.prelude.sh"
AL="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"; POKE_BOUND=180
al() { bash -c '. "$1/run.sh" && . "$1/binding.sh" && . "$1/owed.sh" && shift && "$@"' _ "$AL" "$@" 2>/dev/null; }
reg() { al owed_list_plan "$2" "$1" | cut -f1 | LC_ALL=C sort | paste -sd' ' -; }
RF="$(make_repo ask-doors)"; ( cd "$RF" && git commit -q --allow-empty -m init )
RF_B="$(git -C "$RF" rev-parse HEAD)"; PF="$(s42_plan "$RF" 4 "  worktree: .worktrees/01-fixture
  base-sha: ${RF_B:0:8}
  branch: wave/01-fixture")"
RF_DIR="$RF/.bionic/docs/record/wave-01-fixture"; RFL="$(run_log "$PF")"; printf 'run/v1|ev=published|row=T2|at=2026-10-04T00:30:00Z\n' >> "$RFL"
( cd "$RF" && git worktree add -q -b wave/01-fixture "$RF/.worktrees/01-fixture" "$RF_B" ) >/dev/null 2>&1; new_roster "$RF"
printf '%s|questions=evidence\n' "$(roster_row_fixture session="$SID" name=w-aud agent_id=a-w-aud subagent_type=bionic:auditor \
  files=.bionic/docs/record/wave-01-fixture/ev-fail.md,.bionic/docs/record/wave-01-fixture/ev-pass.md,.bionic/docs/record/wave-01-fixture/ev-flag.md)" >> "$(roster_of "$RF")"
rec() { printf '# reading\n\nreviewed: %s..%s\nquestion: evidence\nresult: %s\nscope: piece\n\nwhat the reader found\n' "${RF_B:0:10}" "$2" "$3" > "$RF_DIR/$1"; }
rec ev-fail.md "$(s57_commit "$RF/.worktrees/01-fixture" lib/a.sh C1)" fail
RF_SUM="$(cksum < "$PF")"
poke "$RF" proof-add review record/wave-01-fixture/ev-fail.md --question evidence --reader w-aud
expect_eq "a registered proof leaves the plan byte for byte as it was and adds one proof event to the run's log" "$RF_SUM|1" \
  "$(cksum < "$PF")|$(/usr/bin/grep -c '^run/v1|ev=proof|kind=review|head=[0-9a-f]*|evidence=record/wave-01-fixture/ev-fail.md|question=evidence|' "$RFL")"
expect_eq "a failing reading registered (exit 0) opens its waiver on the run's list at once" "0|waive:evidence" "$RC|$(reg "$RF" "$PF")"
rec ev-pass.md "$(s57_commit "$RF/.worktrees/01-fixture" lib/a.sh C2)" pass
poke "$RF" proof-add review record/wave-01-fixture/ev-pass.md --question evidence --reader w-aud
expect_eq "a passing reading of the question registered (exit 0) closes it, the closer named" "0||yes" "$RC|$(reg "$RF" "$PF")|$(al owed_lines "$PF" "$RF" \
  | /usr/bin/grep -q '|key=waive:evidence|state=closed|by=passing reading|' && echo yes)"
printf '| AC | verdict | why |\n|---|---|---|\n| AC-1.1 | CONFIRMED | walked |\n\nverdict: CONFIRMED — one row\n' > "$RF_DIR/walk.md"
RF_SUM="$(cksum < "$PF")"; poke "$RF" proof-add walk record/wave-01-fixture/walk.md
expect_eq "a registered walk discharges the criterion it confirms by one proof naming it, the plan byte for byte as it was" \
  "0|$RF_SUM|1|state=discharged by=proof" "$RC|$(cksum < "$PF")|$(/usr/bin/grep -c '^run/v1|ev=proof|ac=AC-1\.1|evidence=record/wave-01-fixture/walk\.md|' \
  "$RFL")|$(bash "$READER" "$PF" cell AC-1.1 | paste -sd' ' -)"
SW_KEYS="approve:step0 approve:step1 approve:step2 approve:step3"
for a in 0 1; do
  SR="$(make_repo "sweep$a")"; new_roster "$SR"
  SW="$(SP_APPROVED_LINE="$([ "$a" = 1 ] && echo "approved-by: $GIT_AUTHOR_NAME 2026-10-21T12:00:00Z \"approved\"")" \
    s47_plan "$SR" 8 "| T1 | 4 | build | a work row | implementor | — | 10 | REQ-x | payload/a.sh | pending | |")"; bound_marker "$SR" "$SID" "$SW"
  for k in $SW_KEYS; do OWED_PLAN="$SW" OWED_ROOT="$SR" OWED_SID=sw-sid al owed_open "$k" "approval: $k" "Do you approve?"; done
  SB="$(reg "$SR" "$SW")"; s31_stop "$SR" "$(s31_transcript "$SR" "carry on")"
  SWEPT="${SWEPT:-}$a:$SB>$(reg "$SR" "$SW")>$(al owed_lines "$SW" "$SR" | /usr/bin/grep -c '|state=closed|by=plan approved-by|') "
done
expect_eq "the Stop over a plan with no approved-by: closes no step ask; over one carrying it, all four, the closer named" \
  "0:$SW_KEYS>$SW_KEYS>0 1:$SW_KEYS>>4 " "$SWEPT"

section "HANDS"
# fails-when: a hand act leaves no event or one with no reason; the writer accepts none; the tick's withdrawal counts.
HR="$(make_repo hands)"; HP="$(s34_plan "$HR" 4)"; new_roster "$HR"; HD="$HR/.bionic/docs/record/wave-01-fixture"
hw() {
  bash "$READER" "$HP" hands | awk -F'|' -v w="$1" '{ a = ""; y = ""; for (i = 2; i <= NF; i++) { if ($i == "what=" w) a = w
    if (index($i, "why=") == 1) y = substr($i, 5) } if (a != "") printf "%s%s:%s", (n++ ? "|" : ""), a, y }'
}
lh() { bash -c '. "$1/line.sh" && shift && line_hand_event "$@"' _ "$AL" "$@"; }
lh "$HP" probe 'a reason given' row=T1; LH_RC=$?
expect_eq "the writer appends one hand event with its what and its why (exit 0)" "0|probe:a reason given" "$LH_RC|$(hw probe)"
for y in '' '  ' '-'; do lh "$HP" probe "$y" 2>/dev/null; LH_NO="${LH_NO:-}$?"; done
expect_eq "…and refuses each act with no reason, exit 2, writing nothing (an empty, a blank, a dash)" "222|probe:a reason given" \
  "$LH_NO|$(hw probe)"
s30_row "$HR" deliverable="$HR/w1.md" "$(said "$HR" w1)"; echo done > "$HR/w1.md"
poke "$HR" amend w1 --files+ lib/z.sh --reason 'the brief missed lib/z.sh'; AM_RC="$RC"
poke "$HR" hold w1 'kept for a second pass'; HO_RC="$RC"
poke "$HR" extend w1 'more to read'
expect_eq "an amend, a hold and an extension each leave one hand event with the verb's reason (exits)" \
  "0 0 0|amend:the brief missed lib/z.sh|extend:more to read|hold:kept for a second pass" \
  "$AM_RC $HO_RC $RC|$(hw amend)|$(hw extend)|$(hw hold)"
HPRED="9f1e2d3c-4b5a-6978-8899-aabbccddeeff"; roster_header > "$(roster_of "$HR" "$HPRED")"
for n in a1 a2; do roster_row_fixture status=identified session="$HPRED" name="w-$n" agent_id="a$n" plan="$HP" >> "$(roster_of "$HR" "$HPRED")"; done
printf 'run/v1|ev=bind|session=%s|by=engage|at=2026-11-01T00:00:00Z\n' "$HPRED" >> "$(run_log "$HP")"; seal_fixture "$HP"
poke "$HR" adopt --why 'the session was cleared at 8:21'
expect_eq "an adoption leaves one hand event per row adopted, with its reason (exit 0 or 1, open rows found)" \
  "yes|adopt:the session was cleared at 8:21|adopt:the session was cleared at 8:21" "$( [ "$RC" -le 1 ] && echo yes)|$(hw adopt)"
mkdir -p "$TMPROOT/hshim"; printf '#!/bin/bash\nwhile :; do sleep 0.2; done\n' > "$TMPROOT/hshim/booked.sh"; HL="$HR/.bionic/tmp/runs/h.log"
mkdir -p "${HL%/*}"; : > "$HL"
perl -MPOSIX -e 'my $l = shift; exit 0 if fork; POSIX::setsid(); open(my $f, ">", "$l.pid"); print $f "$$\n"; close $f; exec @ARGV' \
  "$HL" bash "$TMPROOT/hshim/booked.sh" --run-log "$HL"
i=0; while [ ! -s "$HL.pid" ] && [ "$i" -lt 50 ]; do sleep 0.1; i=$((i + 1)); done
poke "$HR" stop-run "$HL"; SR0="$RC"
expect_true "a person's stop of a run with no reason is refused, the run still alive" kill -0 "$(cat "$HL.pid")"
poke "$HR" stop-run "$HL" --why 'hung on a closed pipe'
expect_eq "…and with one stops it and leaves one hand event naming it (exits)" "2 0|stop-run:hung on a closed pipe" "$SR0 $RC|$(hw stop-run)"
mkdir -p "$BIONIC_GATE_DIR/requests"
sg() {
  printf 'key=k%s\nkind=work\nwho=%s:w-q%s\nasked=1000\nholder=-\n' "$1" "$SID" "$1" > "$BIONIC_GATE_DIR/requests/$1"
  ( cd "$HR" && CLAUDE_CODE_SESSION_ID="$SID" SR_WHY="$2" P="$HP" bash -c 'H="$1"; shift; say() { :; }; die() { :; }
    resolve_run() { POKER_RUN_PLAN="$P"; POKER_RUN_OPEN=yes; }; for l in roots session gate slots run line; do . "$H/../payload/scripts/lib/$l.sh"; done
    . "$H/poker/roster.sh"; REPO_REAL="$PWD"; SR_REPORT_ONLY=no; stop_run_gate "$@"' _ "$BIONIC_HOOKS_DIR" "$1" ) >/dev/null 2>&1
}
sg 901 'a person stopped it'
expect_eq "a request a person stops is a hand event" \
  "stop-run:a person stopped it" "$(hw stop-run | tr '|' '\n' | /usr/bin/grep -v 'closed pipe')"
LR2="$TMPROOT/hland"; git init -q "$LR2" && git -C "$LR2" commit -q --allow-empty -m init && mkdir -p "$LR2/.bionic/tmp"
LB="$(git -C "$LR2" rev-parse HEAD)"; SPW="${BIONIC_SCRIPTS_DIR}/payload/scripts/spawn-worktree.sh"
( cd "$LR2" && bash "$SPW" create "$LB" wave/20-demo && bash "$SPW" create "$LB" wt/20-T1 ) >/dev/null 2>&1
LT="$(git -C "$LR2" worktree list --porcelain | sed -n 's/^worktree //p' | /usr/bin/grep '20-T1$')"
[ -n "$LT" ] && echo w > "$LT/t1.txt" && git -C "$LT" add t1.txt && git -C "$LT" commit -qm T1
LP="$LR2/.bionic/docs/plans/epic-x/wave-x.plan.md"; mkdir -p "${LP%/*}"
printf -- '---\ncanonical_sdlc_version: 15\nworking-branch: wave/20-demo\n---\n# plan\n' > "$LP"
printf 'plan=%s\nengaged_at=2026-09-23T00:00:00Z\n' "$LP" > "$LR2/.bionic/tmp/engaged-$SID.state"
seal_fixture "$LP"
( cd "$LR2" && CLAUDE_CODE_SESSION_ID="$SID" bash "$SPW" land "$LT" --by-hand --reason 'the queue could not be read' ) >/dev/null 2>&1; LH_RC=$?
expect_eq "a by-hand landing is one published landing of the hand kind with its reason, answered by hands (exit)" \
  "0|hand|the queue could not be read" "$LH_RC|$(bash "$READER" "$LP" hands | awk -F'|' '{ for (i = 2; i <= NF; i++) if ($i ~ /^(kind|why)=/) printf "|%s", substr($i, index($i, "=") + 1) }' | cut -c2-)"
# fails-when: two amends of one row for one reason in one second count once, or the hand line leaves out what the amend changed.
H9R="$(make_repo hands9)"; H9P="$(s34_plan "$H9R" 4)"; new_roster "$H9R"
s30_row "$H9R" suites_allowed=none "$(said "$H9R" w1)"
export LOG_AT=2026-12-07T10:00:00Z
poke "$H9R" amend w1 --suites+ a.test.sh --reason 'the brief missed a suite'; H9A="$RC"
poke "$H9R" amend w1 --suites+ b.test.sh --reason 'the brief missed a suite'; H9B="$RC"
unset LOG_AT
H9L="$(bash "$READER" "$H9P" hands | /usr/bin/grep '|what=amend|')"
H9S="$(printf '%s\n' "$H9L" | awk -F'|' '{ for (i = 2; i <= NF; i++) if (index($i, "at=") == 1) print substr($i, 4) }' | sort -u | wc -l | tr -d ' ')"
H9T="$(grep -c '|ev=hand|what=amend|' "$(run_log "$H9P")")"
expect_eq "(h9 meta) both amends exit 0 and both lines carry one pinned second, else the clock was not pinned" "0 0 1 2" "$H9A $H9B $H9S $H9T"
expect_eq "(h9) hands total=2 amend=2, the log's two lines" "total=2 amend=2" \
  "total=$(bash "$READER" "$H9P" hands | /usr/bin/grep -c '^run/v1|ev=hand|') amend=$(printf '%s\n' "$H9L" | /usr/bin/grep -c .)"
expect_contains "(h9) each hand line names what its amend added" "|suites=+b.test.sh|" "$H9L"

section "SESSION"
# fails-when: a later bind counts a session again or replaces its first act.
E=1793606400; ut() { date -u -r "$1" +%Y-%m-%dT%H:%M:%SZ; }
W=sesspast; plan sesspast <<EOF2
run/v1|ev=order|act=given|said=stop|at=$(ut "$E")
run/v1|ev=bind|session=s-one|by=write|at=$(ut "$E")
run/v1|ev=handoff|path=h/old.md|at=$(ut "$E")
run/v1|ev=order|act=lifted|said=stop|at=$(ut $((E + 60)))
run/v1|ev=bind|session=s-two|by=engage|at=$(ut $((E + 61)))
run/v1|ev=bind|session=s-one|by=bind|at=$(ut $((E + 62)))
run/v1|ev=handoff|path=h/new.md|at=$(ut $((E + 63)))
EOF2
expect_eq "the order lifted, the newer handoff, each session once in the order it bound, by its first act" \
  "none|h/new.md|s-one:write s-two:engage" "$(ask order | sed -n 's/^order=//p')|$(ask handoff | sed -n 's/^path=//p')|$(ask sessions \
    | awk -F'|' '{ for (i = 2; i <= NF; i++) { split($i, k, "="); f[k[1]] = k[2] } printf "%s%s:%s", (NR > 1 ? " " : ""), f["session"], f["by"] }')"

section "HELD"
held() { TMPDIR="$(mktemp -d)" bash -c '. "$1/lib/proof.sh"; _proof_reader_load; n=0; s=0; bad=""; for p in "$2"/*.plan.md; do n=$((n + 1))
  w="$(reader_q_step "$p"; if reader_q_approved "$p" step3; then echo approved=1; else echo approved=0; fi)"; [ "$(proof_step_held "$p")" = "$w" ] || bad="$bad ${p##*/}"
  case "$w" in n=[1-9]*) s=$((s + 1)) ;; esac
  [ "$(proof_order_held "$p")|$(proof_sessions_held "$p")" = "$(reader_q_order "$p")|$(reader_q_sessions "$p")" ] || bad="$bad ${p##*/}:order-sessions"; done
  echo "$n $s|$bad"' _ "${READER%/*}" "$D/plans/epic-x"; }
HELD="$(held)"; HN="${HELD%%|*}"
expect_eq "the held place, the order and the sessions answer as the whole fold on every plan this suite built, a step on five or more" \
  "1 1|" "$([ "${HN% *}" -ge 20 ] && echo 1) $([ "${HN#* }" -ge 5 ] && echo 1)|${HELD#*|}"

# A run is kept in a repository, as every real run is: there a stored file could stand beside the copy.
HS="$(cd "$(mktemp -d)" && pwd -P)"; HT="$(cd "$(mktemp -d)" && pwd -P)"; mkdir -p "$HS/docs/plans/epic-x" "$HS/docs/record/held-stop"; git init -q "$HS"
HP="$HS/docs/plans/epic-x/held-stop.plan.md"
printf -- '---\ncanonical_sdlc_version: 15\n---\n\n# held\n' > "$HP"; HL="$(run_log "$HP")"; printf 'run/v1|ev=step|n=4|at=2026-10-04T00:01:00Z\n' > "$HL"; seal_fixture "$HP" "$HL"
hs_ask() { TMPDIR="$HT" bash -c '. "$1/lib/proof.sh" && proof_step_held "$2" | sed -n "s/^n=//p"' _ "${READER%/*}" "$HP" 2>/dev/null; }
hs_file() { ls -d "$HS"/.git/bionic-seal/held-stop.*.present 2>/dev/null | head -1; }
# The store's first two lines are its head and the log's edge line, which a plant leaves as the log has them.
hs_held() { sed -n '3,$p' "$(hs_file)" 2>/dev/null | /usr/bin/grep -c "|ev=step|n=$1|"; }
hs_store() { TMPDIR="$HT" bash -c '. "$1/lib/reader.sh" && bionic_need present.sh present_at && present_at "$2"' _ "${READER%/*}" "$HP" 2>/dev/null; }
hs_plant() { local f; hs_store; f="$(hs_file)"; [ -n "$f" ] || return 1; sed '3,$ s/|ev=step|n=[45]|/|ev=step|n=7|/' "$f" > "$f.t" && mv "$f.t" "$f"; }
hs_stop() { RUN_LOG="$HL" bash -c '. "$1/lib/log.sh" && log_append stop session=s1 turn="$2" current=4 state=ok ceiling= width=4 open=0 free=4 ready= launched= declined= missed=0 idle= room=4' _ "${READER%/*}" "$1"; }
expect_eq "HS0 the place is answered from the run's log, and asking keeps no file beside the copy" "4|0" "$(hs_ask)|$(ls "$HS"/.git/bionic-seal/ | /usr/bin/grep -c 'present\|state\|lists')"
hs_plant; HS_PL="$([ "$(hs_held 7)" -ge 1 ] && echo planted)"; hs_stop t1
expect_eq "HS1 a stored file beside the copy holding another step is read by no ask: the log's step answers, past a stop event" "planted|4|1" "$HS_PL|$(hs_ask)|$(/usr/bin/grep -c '^run/v1|ev=stop|' "$HL")"
RUN_LOG="$HL" bash -c '. "$1/lib/log.sh" && log_append step n=5' _ "${READER%/*}"
expect_eq "HS2 a step event after the stop is read" "5" "$(hs_ask)"
# The tool's copy would restore a log cut by hand, so the copy goes first: what is cut is the run's whole record.
bash -c '. "$1/lib/log.sh" && log_copy_drop "$2"' _ "${READER%/*}" "$HP"; printf 'run/v1|ev=step|n=4|at=2026-10-04T00:01:00Z\n' > "$HL"; seal_fixture "$HP" "$HL"
expect_eq "HS3 the copy dropped and made again from a log cut short, the place is the cut log's" "4" "$(hs_ask)"
rm -rf "$HS" "$HT"

section "FOLD-SHELL"
# fails-when: in a hold the step or an approval is answered through a program or otherwise; a loaded fold is read again.
FS="$(TMPDIR="$(mktemp -d)" bash -c '. "$1/lib/proof.sh" && _proof_reader_load && proof_hold_begin || exit 2
  w="$(reader_q_step "$2")"; h="$(proof_step_held "$2")"; f="$(mktemp)"; printf "run/v1|ev=step|n=2|at=x\n" > "$f"
  reader_fold_load "$f" k1; printf "run/v1|ev=step|n=3|at=x\n" > "$f"; reader_fold_load "$f" k1; reader_v_step "$2"; o="$READER_STEP"
  reader_fold_load "$f" k2; reader_v_step "$2"; o="$o/$READER_STEP"
  proof_facts_at "$2" && reader_fold_load "$_PROOF_FACTS_FILE" "$_PROOF_FACTS_KEY" || exit 3
  PATH=/nonexistent; reader_v_step "$2"; s="$READER_STEP"; a="$(_proof_ask "$2" reader_q_step "$2")"
  reader_v_approved "$2" step3; y=$?; reader_v_approved "$2" release; n=$?; _proof_ask "$2" reader_q_approved "$2" step3; q=$?
  [ "$s" = "$w" ] && [ "$a" = "$w" ] && [ "$h" = "$(printf "%s\napproved=1" "$w")" ] && echo same; echo "$y$n$q|$o"' \
  _ "${READER%/*}" "$D/plans/epic-x/fold.plan.md" 2>&1 | tr '\n' ' ')"
expect_eq "FS-1 with no program on PATH the loaded fold answers the step, approved and not, as the questions do, and the held place agrees" \
  "same 010" "${FS%%|*}"
expect_eq "FS-2 a fold loaded for a path and key is served from the shell; another key reads the file again" \
  "n=2 state=open/n=3 state=open " "${FS#*|}"

section "FOLD-INDEX"
# fails-when: the fold's pass does not note the step and approvals; a fold lacks its index; a loaded fold is walked; a bad index is believed.
W=ix; plan ix <<EOF2
run/v1|ev=step|n=3|at=2026-10-04T00:00:01Z
run/v1|ev=approval|key=step3|by=$GIT_AUTHOR_NAME|at=2026-10-04T00:00:02Z
run/v1|ev=proof|kind=review|head=$H|question=adversarial|result=pass|evidence=r.md|at=2026-10-04T00:00:03Z
run/v1|ev=step|n=4|at=2026-10-04T00:00:04Z
run/v1|ev=approval|key=release|by=$GIT_AUTHOR_NAME|at=2026-10-04T00:00:05Z
EOF2
seal_fixture "$D/plans/epic-x/ix.plan.md"
IX="$(TMPDIR="$(mktemp -d)" bash -c '. "$1/lib/proof.sh" && . "$1/lib/log.sh" && _proof_reader_load && proof_hold_begin || exit 2
  p="$2"; ans() { printf "%s/%s/%s" "${_READER_HOT_STEP#*|ev=step|}" "$_READER_HOT_GONE" "$_READER_HOT_KEYS"; }
  _reader_hot "$(reader_facts "$p" -)"; a="$(ans)"
  wk=_reader_hot; declare -F _reader_hot_walk >/dev/null && wk=_reader_hot_walk; "$wk" "$(reader_facts "$p")"; b="$(ans)"
  proof_facts_at "$p" || exit 3; f="$_PROOF_FACTS_FILE"; m="$_PROOF_FACTS_KEY"; IFS= read -r k < "$f.hot"
  IFS= read -r -d "" real < "$f.hot"
  printf "%s\nrun/v1|ev=step|n=7|at=x\n\n|planted|\nhot/v1\n" "$m" > "$f.hot"
  READER_FOLD_SRC=""; reader_fold_load "$f" "$m"; c="$(ans)"
  READER_FOLD=""; READER_FOLD_HOT=""; READER_FOLD_SRC=""; d="$( reader_facts() { cat "$_PROOF_FACTS_FILE"; }; reader_q_step "$p" | head -1 )"
  e="$( reader_facts() { cat "$_PROOF_FACTS_FILE"; printf "run/v1|ev=note|at=x\n"; }; reader_q_step "$p" | head -1 )"
  printf "other key\nrun/v1|ev=step|n=7|at=x\n\n|planted|\nhot/v1\n" > "$f.hot"; READER_FOLD_SRC=""; reader_fold_load "$f" "$m"; g="$(ans)"
  printf "%s\nrun/v1|ev=step|n=7|at=x\n\n|plan" "$m" > "$f.hot"; READER_FOLD_SRC=""; reader_fold_load "$f" "$m"; j="$(ans)"
  printf "%s" "$real" > "$f.hot"
  export RUN_LOG="$(reader_log "$p")"; export BIONIC_COUNT="$TMPDIR/ix.count"; : > "$BIONIC_COUNT"
  LOG_AT=2026-10-04T00:00:06Z log_append step n=5 >/dev/null 2>&1 || exit 4
  proof_facts_at "$p" || exit 5; cn="$(grep -c "^log reader_events" "$BIONIC_COUNT") $(grep -c "^bytes present_at " "$BIONIC_COUNT")"; BIONIC_COUNT=""; m2="$_PROOF_FACTS_KEY"; IFS= read -r k2 < "$f.hot"
  h="$(_proof_ask "$p" reader_q_step "$p" | head -1)"
  _PROOF_PENDING="run/v1|ev=step|n=6|at=2026-10-04T00:00:07Z" proof_facts_at "$p" || exit 6; o="$_PROOF_FACTS_FILE"
  i="$(_PROOF_PENDING="run/v1|ev=step|n=6|at=2026-10-04T00:00:07Z" _proof_ask "$p" reader_q_step "$p" | head -1)"
  IFS= read -r ok < "$o.hot"
  printf "%s\n" "1=$a" "2=$b" "3=$([ -n "$m" ] && [ "$k" = "$m" ] && echo same)" "4=$c" "5=$d" "6=$e" "7=$g" \
    "8=$([ "$m2" != "$m" ] && [ "$k2" = "$m2" ] && echo same) $cn" "9=$h" "10=${o##*/}" "11=$([ "$ok" = "$m2" ] && echo same)" "12=$i" "13=$j"
  proof_hold_end' _ "${READER%/*}" "$D/plans/epic-x/ix.plan.md" 2>&1)"
ix() { printf '%s\n' "$IX" | sed -n "s/^${1}=//p"; }
expect_eq "IX-0 meta: the walk over the fold reads its step and both approvals" "n=4|at=2026-10-04T00:00:04Z//|step3|release|" "$(ix 2)"
expect_eq "IX-1 the fold's own pass notes the step and the approvals as the walk over its facts reads them" "$(ix 2)" "$(ix 1)"
expect_eq "IX-2 the held facts have their index beside them, led by the key of the present they were taken from" "same" "$(ix 3)"
expect_eq "IX-3 a fold loaded under its index's key is answered from the index, not by a walk of its facts" "n=7|at=x//|planted|" "$(ix 4)"
expect_eq "IX-4 a text equal to the hold's facts file is answered from that file's index" "n=7" "$(ix 5)"
expect_eq "IX-4b …and a text that differs from it by a line is walked: the fold's own step" "n=4" "$(ix 6)"
expect_eq "IX-5 an index under another key is not believed: the facts are walked" "n=4|at=2026-10-04T00:00:04Z//|step3|release|" "$(ix 7)"
expect_eq "IX-5b …nor one cut short of its last line, as one read while it is written is: the facts are walked" "n=4|at=2026-10-04T00:00:04Z//|step3|release|" "$(ix 13)"
expect_eq "IX-6 an own append drops the hold: the facts and index under a new key, from one read of the whole log and no stored file" "same 1 0" "$(ix 8)"
expect_eq "IX-6b …and the step it appended is the one answered" "n=5" "$(ix 9)"
expect_match "IX-7 a pending step is laid over the fold as an overlay of its own" "out-*" "$(ix 10)"
expect_eq "IX-7b …with an index beside it under the fold's key" "same" "$(ix 11)"
expect_eq "IX-7c …and the pending step is the one answered" "n=6" "$(ix 12)"

# fails-when: the hold is filled from a stored file, or holds other facts than the store's facts part; a kept fold answers
# otherwise than lib/present.sh's state, lists or answers; a reader question answers otherwise than over the store; a
# command reads the log more than once; a question over a kind the hold leaves out reads the log again.
FL="$(cd "$(mktemp -d)" && pwd -P)"; mkdir -p "$FL/docs/plans/epic-x" "$FL/docs/record/fill"; git init -q "$FL"
FP="$FL/docs/plans/epic-x/fill.plan.md"; printf -- '---\ncanonical_sdlc_version: 15\n---\n\n# fill\n' > "$FP"; FLOG="$(run_log "$FP")"
fl() { printf 'run/v1|ev=%s|at=2026-10-04T00:%s\n' "$1" "$2" >> "$FLOG"; }
fl 'step|n=3' 00:01; fl 'approval|key=step3|by=me' 00:02; fl 'approval|key=standing.1|scope=tests|said=s' 00:03; fl 'approval|key=release|by=me' 00:04
fl 'cancel|of=approval|key=release' 00:05; fl 'step|n=4' 00:06; fl 'run|log=/r/x/regression-run-1.log|head=h1|rc=0' 00:07
fl 'run|log=/r/x/T1-a-1.log|head=h1|rc=0' 00:08; fl 'run|log=/r/x/T1-a-2.log|head=h2|rc=1' 00:09; fl 'run|log=/r/x/T1-a-2.log|head=h2|rc=1' 00:10
fl 'hand|what=turn-end-unjudged|why=w' 00:11; fl 'hand|what=turn-end-unjudged|why=w' 00:12; fl 'hand|what=amend|name=w1|why=a reason' 00:13
fl 'ruling|id=R1|writer=T1|text=t' 00:14; fl 'ruling|id=R1|recorded=2026-10-04' 00:15; fl 'ruling|id=R1|recorded=again' 00:16; fl 'ruling|id=R1|shown=1' 00:17
fl 'born|row=T9|reason=r' 00:18; fl 'born|row=T9|reason=again' 00:19; fl 'width|key=w1|n=2' 00:20; fl 'width|key=w1|n=3' 00:21; fl 'carry|row=T2' 00:22
fl 'dispatch|row=T1|name=a1' 00:23; fl 'dispatch|row=T1|name=a2' 00:24; fl 'decision|entry=E1|d=D1|verb=put' 00:25; fl 'decision|entry=E1|d=D1|verb=ruled' 00:26
fl 'unborn|row=T8' 00:27; fl 'stop|session=s1|turn=t1|idle=1' 00:28; fl 'stop|session=s1|turn=t2' 00:29; fl 'room|free=1|waiting=2' 00:30; fl 'room|free=0|waiting=0' 00:31
fl 'ask|key=approve:D1|sent=s|title=t' 00:32; fl 'ask|key=approve:D1|reply=yes' 00:33; fl 'ask|key=decide:D2|sent=s' 00:34
fl 'ready|row=T1|commit=c1|tree=/t1' 00:35; fl 'candidate|row=T1|commit=c1|base=b' 00:36; fl 'verdict|row=T1|commit=c1|suite=a.test.sh|result=green|log=/r/T1-a-1.log' 00:37
fl 'published|row=T1|commit=c1|kind=queue' 00:38; fl 'finding|ref=r.md#1|to=fixed|row=T1|by=o' 00:39; fl 'instruct|id=I1|act=given|said=s' 00:40
fl 'admitted|id=a1|suite=b.test.sh|row=T1' 00:41; fl 'void|id=a1' 00:42; fl 'debt|concept=c|kind=duplicate' 00:43; fl 'order|act=given|said=go' 00:44
fl 'handoff|path=h.md' 00:45; fl 'bind|session=s1' 00:46; fl 'proof|kind=review|head=h2|question=adversarial|result=pass|evidence=rv.md' 00:47
fl 'waiver|question=structure|head=h2|said=w' 00:48; printf 'line/v1|ev=born|row=T7|at=2026-10-04T00:00:49Z\n' >> "$FLOG"; fl 'born|row=T7|reason=r' 00:50
FLT="$(cd "$(mktemp -d)" && pwd -P)"
FLS="$(TMPDIR="$FLT" bash -c '. "$1/lib/proof.sh" && _proof_reader_load && bionic_need present.sh present_at || exit 9
  present_at "$2" && _present_facts || exit 8; o="$_PRESENT_FX"; oi="$_PRESENT_IX"; os="$(present_state "{ print }")" && ol="$(present_lists_read "{ print }")" && oa="$(present_read "{ print }")" || exit 7
  a="$(present_state "\$1 == \"run\" { print line_kv(\"approved\") }")"; op="${_PRESENT_IX%$'"'\n'"'*}"$'"'\n'"'"${a:+|${a//,/|}}|"
  printf "%s\n" step landed asks hands debts ledger findings verdicts sessions order statuses reviews instructions pr judge handoff > "$TMPDIR/q"
  while read -r q; do f="$(reader_list >/dev/null; printf "%s" "$READER_QUESTIONS" | tr " " "\n" | sed -n "s/^$q:[a-z]*://p")"; printf "%s\n" "$(present_answer "$f" "$2" 2>&1; echo "rc=$?")"; done < "$TMPDIR/q" > "$TMPDIR/oq"
  for f in "$3"/*.present "$3"/*.state "$3"/*.lists; do rm -f "$f"; done
  export BIONIC_COUNT="$TMPDIR/c"; : > "$BIONIC_COUNT"; proof_hold_begin || exit 6
  _proof_facts "$2" > "$TMPDIR/nf" || exit 5; nh="$(cat "$_PROOF_HELD_FOLD.hot")"; nkey="$_PROOF_FACTS_KEY"
  ns="$(reader_kept "$2" state)" && nl="$(reader_kept "$2" lists)" && na="$(reader_kept "$2" answers)" || exit 4
  nk="$(reader_kept_read "$2" both "_pl { n++ } END { print n + 0 }")"
  while read -r q; do printf "%s\n" "$(bash "$4" "$2" "$q" 2>&1; echo "rc=$?")"; done < "$TMPDIR/q" > "$TMPDIR/nq"
  ( reader_kept "$2" state >/dev/null; reader_ask_rounds "$2" >/dev/null; reader_kept "$2" answers > /dev/null ); proof_hold_end
  printf "%s\n" "1=$([ "$o" = "$(cat "$TMPDIR/nf"; printf x)" ] || [ "$o"x = "$(cat "$TMPDIR/nf"; printf x)" ] && echo same)" \
    "2=$([ -n "$nkey" ] && [ "$nh" = "$(printf "%s\n%s\n%s\nhot/v1" "$nkey" "$op" "$(printf "%s\n" "$oi" | tail -1)")" ] && echo same)" \
    "3=$([ "$os" = "$ns" ] && echo same)/$([ "$ol" = "$nl" ] && echo same)/$([ "$oa" = "$na" ] && echo same)" "4=$nk/$(printf "%s\n" "$ol" | grep -c "^[a-z]")" \
    "5=$(cmp -s "$TMPDIR/oq" "$TMPDIR/nq" && echo same) $(grep -c "^run/v1|" "$TMPDIR/nq")" "6=$(grep -c "^log reader_events" "$BIONIC_COUNT") $(grep -c "^bytes present_\|^bytes state_load\|^bytes lists_load" "$BIONIC_COUNT")" \
    "7=$(ls "$3" | grep -c "present\|state\|lists")" "9=$(cat "$3"/*.keys 2>/dev/null | tr "\n" " ")" "8=$(printf "%s\n" "$o" | grep -c .) $(printf "%s\n" "$os" | grep -c .) $(printf "%s\n" "$oa" | grep -c .)"' \
  _ "${READER%/*}" "$FP" "$FL/.git/bionic-seal" "$READER" 2>&1)"
fls() { printf '%s\n' "$FLS" | sed -n "s/^${1}=//p"; }
expect_eq "FL-0 meta: the store's fold of the planted log holds facts, state and answers" "1 1 1" "$(fls 8 | awk '{ print ($1 > 30) " " ($2 > 20) " " ($3 > 20) }')"
expect_eq "FL-1 the hold's facts are the store's facts part, line for line" "same" "$(fls 1)"
expect_eq "FL-2 the hold's index is the store's: the step, abandoned, the state's approvals, then the facts' approvals, under its key" "same" "$(fls 2)"
expect_eq "FL-3 the kept state, lists and answers are the store's, line for line" "same/same/same" "$(fls 3)"
expect_eq "FL-3b …and read through the door, a list item is told from a state record" "$(fls 4 | cut -d/ -f2)/$(fls 4 | cut -d/ -f2)" "$(fls 4)"
FLC="$(bash -c '. "$1/lib/proof.sh" && _proof_reader_load || exit 9; p="{ print }"; w="$(reader_kept_read "$2" both "$p")" && s="$(reader_events "$2" | reader_kept_read - both "$p")" \
  && c="$(reader_events "$2" | head -20 | reader_kept_read - both "$p")" || exit 8; printf "%s|%s|%s" "$(printf "%s\n" "$w" | grep -c .)" "$([ "$w" = "$s" ] && echo same)" "$([ -n "$c" ] && [ "$c" != "$w" ] && echo cut)"' _ "${READER%/*}" "$FP" 2>&1)"
expect_eq "FL-3c a source of - folds the lines on stdin: the log's lines answer as the plan does, the first twenty as a cut" "1|same|cut" "$(printf '%s' "$FLC" | awk -F'|' '{ print ($1 > 20) "|" $2 "|" $3 }')"
expect_eq "FL-4 each reader question answers as it did over the store: step, landed, asks, hands, debts, ledger, findings, verdicts, sessions, order, statuses, reviews, instructions, pr, judge, handoff" "same 1" "$(fls 5 | awk '{ print $1, ($2 > 10) }')"
expect_eq "FL-5 one held command reads the log once, its folds and questions in other processes, and loads no stored file" "1 0" "$(fls 6)"
expect_eq "FL-6 …and keeps nothing beside the copy" "0" "$(fls 7)"
expect_eq "FL-7 …but the keys file, which the fill mends to the step and state it read" "step=4 state=open " "$(fls 9)"
rm -rf "$FL" "$FLT"

section "FILTER"
# fails-when: a narrow asker answers otherwise than the whole kept fold of its records; its filter's first event is not
# load-bearing; a filter reads the log again in a held command or keeps its answer; a kept read or filter answers a log it
# cannot join to a plan with nothing and exit 0; the overlay answers otherwise than the fold of the facts and the pending line.
FT="$(cd "$(mktemp -d)" && pwd -P)"; mkdir -p "$FT/docs/plans/epic-x" "$FT/docs/record/flt"; git init -q "$FT"
FTP="$FT/docs/plans/epic-x/flt.plan.md"; printf -- '---\ncanonical_sdlc_version: 15\n---\n\n# flt\n' > "$FTP"; FTL="$(run_log "$FTP")"
ft() { printf 'run/v1|ev=%s|at=2026-10-04T00:%s\n' "$1" "$2" >> "$FTL"; }
ft 'step|n=4' 00:01; ft 'stop|session=s1|turn=t1|idle=1' 00:02; ft 'room|free=1|waiting=2' 00:03; ft 'hand|what=amend|name=w1|why=r' 00:04
ft 'ready|row=T1|commit=c1|tree=/t1|sid=s1|debt=b.test.sh|until=u1' 00:05; ft 'candidate|row=T1|commit=c1|base=b0' 00:06
ft 'verdict|row=T1|commit=c1|suite=a.test.sh|result=red|log=/r/T1-a-1.log' 00:07; ft 'standing|suite=a.test.sh|head=h0|cause=environment|log=/r/s.log' 00:08
ft 'ready|row=T2|commit=c2|tree=/t2' 00:09; ft 'candidate|row=T2|commit=c2|base=b0' 00:10; ft 'verdict|row=T2|commit=c2|suite=a.test.sh|result=none|log=/r/T2-a-1.log' 00:11
ft 'published|row=T3|commit=C3|kind=queue' 00:12; ft 'ruling|id=R1|writer=T1|text=t' 00:13; ft 'dispatch|row=T1|name=a1' 00:14
ft 'proof|kind=review|head=h2|question=adversarial|result=fail|evidence=rv.md' 00:15; ft 'proof|kind=inherited|suite=c.test.sh|base=b0|head=h2|evidence=/r/c.log' 00:16
ft 'finding|ref=rv.md#1|to=fixed|row=T3|by=o|severity=high' 00:17; ft 'finding|ref=rv.md#2|to=fixed|row=T3|by=landing|landing=C3' 00:18
ft 'finding|ref=rv.md#3|to=defer|by=o|words=w|why=y' 00:19; ft 'standing|suite=d.test.sh|head=h0|cause=code' 00:22
ft 'verdict|row=T2|commit=c2|suite=d.test.sh|result=green|admitted=1|log=/r/T2-d-1.log' 00:23; ft 'published|row=T4|commit=c4|kind=hand' 00:20; ft 'ask|key=approve:D1|sent=s|title=t' 00:21
seal_fixture "$FTP" "$FTL"; FTR="$FT/docs/record/flt/run.log"; FTO="$(cd "$(mktemp -d)" && pwd -P)"
FT_KS="reviews findings inherited landings fold entry standing seen moves landmoves"
# Each narrow asker's answer, a file each under <dir>.
cat > "$FTO/askers.sh" <<'EOF2'
asks() {  # <plan> <record> <dir>
  mkdir -p "$3"; ( _proof_reviews_load "$1" && printf '%s\n' "$_PROOF_REVIEWS" ) > "$3/reviews"; ( _proof_findings_load "$1" && printf '%s\n' "$_PROOF_FINDINGS" ) > "$3/findings"
  proof_inherited_lines "$1" > "$3/inherited"; units_record_landings "$2" > "$3/landings"; _line_fold "$2" > "$3/fold"; _line_entry_facts "$2" > "$3/entry"
  line_standing_open "$2" > "$3/standing"; { _line_seen "$2" T1 c1 a.test.sh '{ print line_kv("result") }'; _line_seen "$2" T2 c2 a.test.sh '{ print line_kv("nones") }'; } > "$3/seen"
  _line_moves "$1" T3 > "$3/moves"; _line_landing_moves "$1" > "$3/landmoves"
}
EOF2
FTS="$(bash -c '. "$1/lib/proof.sh" && _proof_reader_load && bionic_need units.sh units_record_landings && bionic_need line.sh _line_fold || exit 9; . "$4/askers.sh"
  asks "$2" "$3" "$4/narrow" 2>/dev/null
  ( reader_filter() { local s="$1"; shift 2; reader_kept_read "$s" "$@"; }; asks "$2" "$3" "$4/whole" ) 2>/dev/null
  ( eval "_ft_$(declare -f reader_filter)"; reader_filter() { local s="$1" e="$2"; shift 2; case "$e" in *,*) e="${e#*,}" ;; *) e="" ;; esac; _ft_reader_filter "$s" "$e" "$@"; }
    asks "$2" "$3" "$4/short" ) 2>/dev/null
  ( eval "_ft_$(declare -f reader_filter)"; reader_filter() { local s="$1" e="$2"; shift 2; _ft_reader_filter "$s" "${e%,*}" "$@"; }; asks "$2" "$3" "$4/last" ) 2>/dev/null
  for k in $5; do printf "%s=%s %s %s %s\n" "$k" "$(grep -c . < "$4/whole/$k")" "$(cmp -s "$4/whole/$k" "$4/narrow/$k" && echo same)" "$(cmp -s "$4/whole/$k" "$4/short/$k" || echo moved)" \
    "$(cmp -s "$4/whole/$k" "$4/last/$k" || echo moved)"; done' \
  _ "${READER%/*}" "$FTP" "$FTR" "$FTO" "$FT_KS" 2>&1)"
fts() { printf '%s\n' "$FTS" | sed -n "s/^${1}=//p"; }
for k in $FT_KS; do
  expect_true "FT-0 $k: meta: the whole kept fold answers it over the fixture ($(fts $k | cut -d' ' -f1) lines)" test "$(fts $k | cut -d' ' -f1)" -ge 1
  expect_eq "FT-1 $k: the narrow asker's filter answers as the whole kept fold, over a log holding its events and others" "same" "$(fts $k | cut -d' ' -f2)"
  expect_eq "FT-2 $k: …and with the filter's first event left out its answer moves" "moved" "$(fts $k | cut -d' ' -f3)"
done
for k in reviews standing moves; do expect_eq "FT-2b $k: …and so it does with its last event left out" "moved" "$(fts $k | cut -d' ' -f4)"; done
FTH="$(TMPDIR="$FTO" bash -c '. "$1/lib/proof.sh" && _proof_reader_load || exit 9; export BIONIC_COUNT="$TMPDIR/c1"; : > "$BIONIC_COUNT"
  p="\$1 == \"pub\" { print line_kv(\"row\") }"; a="$(reader_filter "$2" published state "$p")"; b="$(reader_filter "$3" published state "$p")"
  printf "1=%s %s\n" "$(printf "%s" "$a" | paste -sd, -)" "$(grep -c "^log reader_events" "$BIONIC_COUNT")"; [ "$a" = "$b" ] && echo "2=same"
  : > "$BIONIC_COUNT"; proof_hold_begin || exit 8; _proof_facts "$2" >/dev/null || exit 7; : > "$BIONIC_COUNT"
  c="$(reader_filter "$2" published state "$p")"; reader_filter "$2" published state "$p" >/dev/null
  printf "3=%s %s %s %s\n" "$(printf "%s" "$c" | paste -sd, -)" "$(grep -c "^log reader_events\|^bytes " "$BIONIC_COUNT")" "$(grep -c "^derive " "$BIONIC_COUNT")" "$(grep -c "^filter lines" "$BIONIC_COUNT")"
  reader_kept "$2" state >/dev/null; : > "$BIONIC_COUNT"; e="$(reader_filter "$2" published state "$p")"
  printf "9=%s %s %s\n" "$(printf "%s" "$e" | paste -sd, -)" "$(grep -c "^filter kept" "$BIONIC_COUNT")" "$(grep -c "^filter lines\|^derive \|^log reader_events" "$BIONIC_COUNT")"; proof_hold_end
  d="$(reader_kept_read "$4" state "$p")"; printf "4=%s|%s\n" "$?" "$d"; d="$(reader_kept "$4" state)"; printf "5=%s|%s\n" "$?" "$d"
  d="$(reader_filter "$4" published state "$p")"; printf "6=%s|%s\n" "$?" "$d"; d="$(reader_filter "$2" "" state "$p" 2>&1)"; printf "7=%s|%s\n" "$?" "$d"
  d="$(reader_filter "$2" published answers "$p" 2>&1)"; printf "8=%s\n" "$?"' _ "${READER%/*}" "$FTP" "$FTR" "$FTL" 2>&1)"
fth() { printf '%s\n' "$FTH" | sed -n "s/^${1}=//p"; }
expect_eq "FT-3 a filter outside a hold reads the log once an ask, and answers each landing in the log's order" "T3,T4 2" "$(fth 1)"
expect_eq "FT-3b …the plan and its record's log answer alike" "same" "$(fth 2)"
expect_eq "FT-4 in a held command a filter reads the hold's copy: the same answer, no read of the log, nothing kept" "T3,T4 0 0 2" "$(fth 3)"
expect_eq "FT-4b …and once the command has made the whole kept fold, the filter reads that fold: the same answer, no line read" "T3,T4 1 0" "$(fth 9)"
expect_eq "FT-5 a kept read of the log at its home's path, which joins to no plan, is unread: exit 2 and nothing" "2|" "$(fth 4)"
expect_eq "FT-5b …so is the kept fold's records" "2|" "$(fth 5)"
expect_eq "FT-5c …and the filter's" "2|" "$(fth 6)"
expect_eq "FT-6 a filter naming no event is refused" "2|reader: filter takes events as a comma list" "$(fth 7)"
expect_eq "FT-6b …so is one asking the answers part, which no filter makes" "2" "$(fth 8)"
# The overlay against the fold it replaces: the held facts and each pending line folded whole by reader_facts.
FTV="$(TMPDIR="$FTO" bash -c '. "$1/lib/proof.sh" && _proof_reader_load && proof_hold_begin || exit 9; _proof_facts "$2" >/dev/null || exit 8; f="$_PROOF_HELD_FOLD"
  for pend in "run/v1|ev=step|n=5|at=2026-10-04T01:00:01Z" "run/v1|ev=cancel|of=hand|what=amend|name=w1|why=r" \
    "run/v1|ev=verdict|row=T1|commit=c1|suite=a.test.sh|result=discarded|log=/r/T1-a-2.log|at=2026-10-04T01:00:02Z" \
    "run/v1|ev=approval|key=release|by=me|at=2026-10-04T01:00:03Z"$'"'\n'"'"run/v1|ev=published|row=T3|commit=C3|kind=queue|at=2026-10-04T01:00:04Z" \
    "run/v1|ev=ready|row=T1|commit=c9|tree=/t1|at=2026-10-04T01:00:05Z"; do
    o="$(reader_overlay "$pend" "$TMPDIR/o.hot" k < "$f")" || exit 6
    w="$( _w() { cat "$1"; printf "%s\n" "$2"; }; reader_events() { _w "$F" "$P"; }; F="$f" P="$pend" reader_facts - "$TMPDIR/w.hot" k )" || exit 5
    printf "%s %s %s\n" "$([ "$o" = "$w" ] && echo same)" "$(cmp -s "$TMPDIR/o.hot" "$TMPDIR/w.hot" && echo same)" "$([ "$o" != "$(cat "$f")" ] && echo moved || echo kept)"; done
  proof_hold_end' _ "${READER%/*}" "$FTP" 2>&1)"
expect_eq "FT-7 the overlay of a step, a hand's cancel, a discarded verdict, an approval with a landing again, and a ready gives the fold's facts and index; the discarded verdict alone moves none" \
  "same same moved|same same moved|same same kept|same same moved|same same moved" "$(printf '%s\n' "$FTV" | paste -sd'|' -)"
rm -rf "$FT" "$FTO"

section "IDENTITY"
# fails-when: a type's identity is declared twice, or the proof's lacks a field.
RL="${READER%/*}/lib/reader.sh"
id_decl() { awk '$1 == "reader_identity" { print $2 }' "$1"; }
id_dups() { id_decl "$1" | sort | uniq -d | paste -sd' ' -; }
expect_match "ID0 meta: the extractor reads the reader's declarations, proof among them" "* proof *" " $(id_decl "$RL" | paste -sd' ' -) "
expect_eq "ID1 no type's identity is declared twice" "" "$(id_dups "$RL")"
expect_eq "ID2 a proof is declared once, naming kind, head, question, criterion, scope and point" "1 reader_identity proof kind head question ac scope point" \
  "$(id_decl "$RL" | grep -c '^proof$') $(grep '^reader_identity proof ' "$RL")"
ID_PLANT="$(mktemp -d)/reader.sh"; { cat "$RL"; echo 'reader_identity proof kind head question'; } > "$ID_PLANT"
expect_eq "ID3 a second declaration planted for proof is found" "proof" "$(id_dups "$ID_PLANT")"
printf 'run/v1|ev=proof|kind=point|head=%s|evidence=r|point=%s|at=2026-11-03T00:00:0%s\n' "$H" T3 1 "$H" T5 2 | plan pts
expect_eq "ID4 two point proofs at one head are both read" "T3 T5" \
  "$(bash -c '. "$1/roots.sh" && . "$1/proof.sh" && proof_points "$2"' _ "${RL%/*}" "$D/plans/epic-x/pts.plan.md" | cut -f1 | paste -sd' ' -)"

section "FLAG"
# fails-when: a flag review reads every criterion REFUTED, or only a pass review covers the rows its record confirms.
printf '| REQ-1 | fixture | AC-1.%s | hermetic | `tests/a.test.sh` | the fixture is wrong |\n' 2 3 >> "$PF"; seal_fixture "$PF" "$RFL"
FL_P="$(git -C "$RF/.worktrees/01-fixture" rev-parse HEAD)"; FL_C="$(s57_commit "$RF/.worktrees/01-fixture" lib/a.sh C3)"; rec ev-flag.md "$FL_C" flag
printf '| AC | verdict | why |\n|---|---|---|\n| AC-1.1 | CONFIRMED | red, then green |\n| AC-1.2 | confirmed | read |\n| AC-1.3 | UNVERIFIABLE | not run |\n' >> "$RF_DIR/ev-flag.md"
poke "$RF" proof-add review record/wave-01-fixture/ev-flag.md --question evidence --reader w-aud
fl_lines() { /usr/bin/grep "^run/v1|ev=proof|kind=verdict|ac=[^|]*|verdict=[A-Z]*|head=$FL_C|evidence=record/wave-01-fixture/ev-flag.md|at=" "$RFL" \
  | sed 's/^[^|]*|[^|]*|[^|]*|ac=\([^|]*\)|verdict=\([^|]*\)|.*/\1=\2/' | paste -sd' ' -; }
expect_eq "FL-1 the flag review registered (exit 0) writes one verdict line per row of its record, the word in upper case" \
  "0|AC-1.1=CONFIRMED AC-1.2=CONFIRMED AC-1.3=UNVERIFIABLE" "$RC|$(fl_lines)"
fl_cells() { bash -c '. "$1/reader.sh" && reader_cells "$2" "$3"' _ "$AL" "$PF" "$1" | awk -F'\037' '{ printf "%s%s=%s:%s", (n++ ? " " : ""), $1, $2, $6 }'; }
expect_eq "FL-2 at the flag review's head each cell is its row's verdict, none REFUTED, and discharges none; at the passing review's head, with no verdict line, the result's" \
  "AC-1.1=discharged:CONFIRMED AC-1.2=pending:CONFIRMED AC-1.3=pending:UNVERIFIABLE|AC-1.1=discharged:CONFIRMED AC-1.2=pending:CONFIRMED AC-1.3=pending:CONFIRMED" "$(fl_cells "$FL_C")|$(fl_cells "$FL_P")"
FL_D="$(s57_commit "$RF/.worktrees/01-fixture" .bionic/docs/record/wave-01-fixture/note.md D1)"
fl_ruled() { bash -c '. "$1/run.sh" && . "$1/units.sh" && . "$1/proof.sh" && . "$1/walls.sh" && matrix_load "$2" "$3" && matrix_table_rows |
  while IFS=$'"'"'\037'"'"' read -r a t s e u c w; do matrix_row_ruled "$t" "$s" "$u" "$c" "$w" && echo "ruled $a:$u" || echo "not $a:$u"; done' _ "$AL" "$PF" "$1" | paste -sd' ' -; }
expect_eq "FL-3 the gate's matrix at a later head the flag review covers rules the rows its record confirms; the one it leaves unverifiable has no verdict there" \
  "ruled AC-1.1:CONFIRMED ruled AC-1.2:CONFIRMED not AC-1.3:" "$(fl_ruled "$FL_D")"
printf 'result: flag\nauditor-wave: CONFIRMED\nAC-1.1: CONFIRMED — red, then green\nAC-1.2: unverifiable\nAC-1.3: shown\n' > "$RF_DIR/lines.md"
expect_eq "FL-4 a record's AC-x: VERDICT lines are its row verdicts too; the wave's line and a word outside the four are not" "AC-1.1=CONFIRMED AC-1.2=UNVERIFIABLE" \
  "$(bash -c '. "$1" && proof_row_verdicts "$2"' _ "$BIONIC_HOOKS_DIR/poker/proof.sh" "$RF_DIR/lines.md" | tr '\t' '=' | paste -sd' ' -)"

section "PR"
# fails-when: `pr` answers a request the log lacks, an older one over the newest, or lets a request at the reviews commit replace that part's fact.
W=pr; plan pr <<EOF
run/v1|ev=published|row=T1|commit=$G|kind=queue|at=2026-11-03T00:00:01Z
run/v1|ev=published|part=reviews|commit=$H|branch=wave/x|by=T4|at=2026-11-03T00:00:02Z
EOF
PR_NONE="$(ask pr)"; PR_RC=$?
expect_eq "PR-1 a run with no request: pr prints nothing and exits 1" "1|" "$PR_RC|$PR_NONE"
printf 'run/v1|ev=published|part=pr|url=https://example.invalid/pull/1|branch=wave/x|commit=%s|base=main|by=publish|at=2026-11-03T00:00:03Z\n' "$G" >> "$(rl pr)"
printf 'run/v1|ev=published|part=pr|url=https://example.invalid/pull/1|branch=wave/x|commit=%s|base=main|by=publish|at=2026-11-03T00:00:04Z\n' "$H" >> "$(rl pr)"
expect_eq "PR-2 the newest request answers, its fields by name, no ev= or part=" \
  "base=main branch=wave/x by=publish commit=$H url=https://example.invalid/pull/1 at=2026-11-03T00:00:04Z" "$(ask pr | paste -sd' ' -)"
expect_eq "PR-3 the reviews part at that commit still stands beside it, and the row's landing" "reviews pr pr|T1" \
  "$(ask landed | awk -F'|' '{ for (i = 2; i <= NF; i++) if ($i ~ /^part=/) printf "%s%s", (n++ ? " " : ""), substr($i, 6) }')|$(ask landed T1 | awk -F'|' '{ for (i = 2; i <= NF; i++) if ($i ~ /^row=/) print substr($i, 5) }')"

section "USES"
# fails-when: a use line is not logged, or a list drops its uses.
printf 'run/v1|ev=approval|key=standing.1|by='"$GIT_AUTHOR_NAME"'|scope=approval:deploy-*|said=deploys are yours|at=2026-11-02T00:09:00Z\n' >> "$ADL"
seal_fixture "$AP" "$ADL"
ao $((T0 + 700)) owed_open approve:deploy-web "t" "poker: r"
SU="$(bash -c '. "$1/roots.sh"; . "$1/owed.sh"; . "$1/reader.sh"; eval "$(sed -n "/^sitrep_standing()/,/^}/p" "$2")"; sitrep_standing "$3"' _ \
  "${READER%/reader.sh}/lib" "$BIONIC_HOOKS_DIR/poker/sitrep.sh" "$AP")"
UD="$(sed -n 's/.*|key=deploy-web|by=standing.1|.*|at=\(.\{10\}\).*/\1/p' "$ADL")"
expect_regex "U1 the answered ask leaves one use line naming the approval, its words and a date" '^1[|]20[0-9-]{8}$' \
  "$(/usr/bin/grep -c '|ev=approval|key=deploy-web|by=standing.1|said=deploys are yours|at=' "$ADL")|$UD"
expect_eq "U2 the list is the approval, then its use with its date" "standing: standing.1 approval:deploy-* — deploys are yours|  standing.1 covered deploy-web · $UD" \
  "$(printf '%s\n' "$SU" | paste -sd'|' -)"
expect_contains "U3 the release card prints both lines" "standing.1 covered deploy-web" \
  "$(printf 'title\tP\t1\tMon\tabc12345\t1\t1\n%s\n' "$(printf '%s\n' "$SU" | sed 's/^/standing\t/')" | bash "${READER%/*}/card.sh" release)"

section "GOALS"
# fails-when: a target written as a number word reads as no target, or a prose result: line hides the record's verdict line.
mkdir -p "$D/plans/epic-x" "$D/record/gl"
printf -- '---\ngoals: hand-holds · five stops or fewer (landing-report) ; speed · median under ten minutes (landing-report) ; x · the record reads it (record/goal-x.md)\n---\n# gl\n' > "$D/plans/epic-x/gl.plan.md"
printf '# goal x\n\nresult: six stops against a target of five\n\nverdict: missed\n' > "$D/record/goal-x.md"
# <hand-holds total> <queue minutes> [<number awk>] -> `<state>:<reading>` per goal, the hand-holds count and report planted
gl_read() {
  ( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/plan.sh" || exit 1
    [ -z "${3:-}" ] || { [ "$3" != "$_PLAN_GOAL_NUMBER_AWK" ] || { echo "the mutant did not change the table"; exit 1; }; _PLAN_GOAL_NUMBER_AWK="$3"; }
    hand_holds_window() { printf -- '-\t-\topen\n'; }
    hand_holds_report() { printf 'hand-holds total=%s\n' "$GL_HH"; }
    GL_HH="$1" plan_goals_read "$D/plans/epic-x/gl.plan.md" "$D/record/gl/run.log" "$(printf 'row kind\nT1 queue minutes=%s\n' "$2")" \
      | awk -F'\t' '{ printf "%s%s:%s", (NR > 1 ? "|" : ""), $1, $4 }' )
}
GL_5="$(gl_read 5 9)"; GL_6="$(gl_read 6 10)"
expect_eq "(g1) a word target reads 5: five holds reach it, six miss it" "reached|missed" \
  "$(printf '%s\n' "$GL_5" | cut -d'|' -f1 | cut -d: -f1)|$(printf '%s\n' "$GL_6" | cut -d'|' -f1 | cut -d: -f1)"
expect_eq "(g1b) under ten minutes reads 10: a median of 9 reaches it, 10 misses it" "reached|missed" \
  "$(printf '%s\n' "$GL_5" | cut -d'|' -f2 | cut -d: -f1)|$(printf '%s\n' "$GL_6" | cut -d'|' -f2 | cut -d: -f1)"
expect_eq "(g2) the record says missed" "missed:the record says missed" "$(printf '%s\n' "$GL_5" | cut -d'|' -f3)"
GL_M="$( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/plan.sh" && printf '%s' "${_PLAN_GOAL_NUMBER_AWK/zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty/}")"
expect_eq "(g1-mutant) the number-word table dropped: the word target reads as none" \
  "unmeasured:the measure names no target count|unmeasured:the measure names no target in minutes" \
  "$(gl_read 5 9 "$GL_M" | cut -d'|' -f1,2)"
GL_V() { ( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/plan.sh" && plan_goal_verdict "$1"; echo "rc=$?" ) | paste -sd' ' -; }
printf 'Result: PASS, all six\n' > "$D/record/gl/old.md"; printf '# none\n verdict: reached\nno verdict: here\n' > "$D/record/gl/none.md"
expect_eq "(g3) the verdict reader: missed rc 0, an old result: pass reads reached, an indented or prose line is none rc 1, no file rc 2" \
  "missed rc=0|reached rc=0|rc=1|rc=2" \
  "$(GL_V "$D/record/goal-x.md")|$(GL_V "$D/record/gl/old.md")|$(GL_V "$D/record/gl/none.md")|$(GL_V "$D/record/gl/absent.md")"
expect_eq "(g4) the goals read from a record: theme and the record named" "x	record/goal-x.md" \
  "$( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/plan.sh" && plan_goal_records "$D/plans/epic-x/gl.plan.md")"
printf -- '---\ngoals: x · a mixed set (record/goal-x.md, landing-report)\n---\n' > "$D/plans/epic-x/gm.plan.md"
expect_eq "(g4b) a goal its landing-report reader names is not read from a record" "" \
  "$( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/plan.sh" && plan_goal_records "$D/plans/epic-x/gm.plan.md")"

finish
