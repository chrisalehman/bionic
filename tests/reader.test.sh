#!/bin/bash
# tests/reader.test.sh — payload/scripts/reader.sh: `reader <plan> <question>` folds a run's log and answers one question.
#
#   §FOLD     a repeated line counts once, a later value answers, a cancelled line is absent, a step written again answers;
#             an act by hand taken again at another time counts again.
#   §NAME     every answer over a planted log equals the answer over it with each line's fields moved.
#   §FORM     a yes or no answer prints nothing; value lines are `key=value`; list lines start `run/v1|`.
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
#   §IDENTITY   the reader declares each event type's identifying fields once; a proof's is one line naming its kind,
#               head, question, criterion and scope.
#   §PR         the run's pull request is the newest published fact of part pr; a reviews part at the same commit is a
#               fact of its own, and a run with no request answers nothing.
#   §FLAT       the kept state answers every question as the reader over the whole log, after a fold forward as after
#               a rebuild, and a grown log is read from its edge alone, by each door the reader is asked through, a
#               held or deciding one too; a line rewritten in the log past the kept offset never decides; the tick,
#               the release card, the checked advance, resume and the situation report each start as many programs
#               on a long log as on a short one and read a grown log whole no more often than the count reached, and
#               the release base reads every tag in one git start.
#   §CEILING    the same five commands each start no more programs than the count reached.
#   §USES       an ask a standing approval answers logs one use line; the report and the release card list its uses.

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
READER="${BIONIC_SCRIPTS_DIR}/payload/scripts/reader.sh"
D="$(mktemp -d)/docs"; H="$(printf 'a%.0s' {1..40})"; G="$(printf 'b%.0s' {1..40})"
plan() {
  mkdir -p "$D/plans/epic-x" "$D/record/$1"; printf '# %s\n' "$1" > "$D/plans/epic-x/$1.plan.md"
  cat > "$D/record/$1/run.log"
}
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
printf 'run/v1|ev=step|n=4|by=me|at=2026-11-01T00:00:14Z\n' >> "$D/record/fold/run.log"; expect_eq "a step written again is the step the run went back to" "n=4 state=open " "$(ask step | tr '\n' ' ')"
W=fields; plan fields < /dev/null; bash -c '. "$1/proof.sh" && proof_step_event "$2" 8 cleanup=done && ! proof_step_event "$2" 8 merge=main' _ "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib" "$D/plans/epic-x/fields.plan.md"
expect_eq "a field given at the advance is in the step's answer, and one its step does not carry is refused unwritten" "n=8 cleanup=done state=open |1" "$(ask step | tr '\n' ' ')|$(grep -c . "$D/record/fields/run.log")"
W=apw; plan apw < /dev/null; AW="$(bash -c '. "$1/proof.sh" && proof_approval_event "$2" release by=me head="$3" && proof_approved_head "$2" release' _ "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib" "$D/plans/epic-x/apw.plan.md" "$H")"
expect_eq "an approval the one writer appends is the reader's yes, at the head it was given" "$H|0" "$AW|$(ask approved release; echo $?)"
# fails-when: an approval closes an ask, so open asks differ from the register's.
W=again; printf 'run/v1|ev=%s\n' 'ask|key=approve:release|sent=s|at=2026-11-01T00:00:01Z' 'approval|key=release|by=me|at=2026-11-01T00:00:02Z' | plan again
AG="$(keys asks)"; printf 'run/v1|ev=ask|key=approve:release|reply=approve|at=2026-11-01T00:00:03Z\n' >> "$D/record/again/run.log"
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
dk proof_decision_event "$DK" d=D4 verb=ruled said=1 by=Dana "title=the fourth"; dk proof_decision_event "$DK" d=D4 verb=put by=orchestrator "title=the fourth"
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
printf 'run/v1|ev=cancel|of=hand|what=amend|name=w1|by=s|why=the brief missed a.sh|at=2026-11-01T00:00:03Z\n' >> "$D/record/twice/run.log"
expect_eq "…and a cancel naming the act by its fields retracts it at each time it was taken" "stop-run " "$(whats)"

section "NAME"
QS=("step" "approved step3" "approved release" "green $H" "green $G" "proof $H" "proof $H regression" "landed" "asks")
answers() { local q; for q in "${QS[@]}"; do W=$1; out="$(ask $q)"; printf '%s rc=%s %s\n' "$q" "$?" "$out"; done; }
awk -F'|' -v OFS='|' '{ f = $2; for (i = 2; i < NF; i++) $i = $(i + 1); $NF = f; print }' \
  "$D/record/fold/run.log" | plan moved
expect_regex "the moved log has ev off its place" '^run/v1\|n=4\|by=me\|at=[^|]*\|ev=step$' "$(head -1 "$D/record/moved/run.log")"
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

# A log the tool holds a copy of is restored by the read, so it reads its own step and not unlogged; the copy needs a repository.
KP="$(mktemp -d)"; git init -q "$KP"; mkdir -p "$KP/docs/plans/epic-x" "$KP/docs/record/kept"
printf -- '---\ncanonical_sdlc_version: 15\n---\n# kept\n' > "$KP/docs/plans/epic-x/kept.plan.md"
printf 'run/v1|ev=step|n=4|by=me|at=2026-11-01T00:00:01Z\n' > "$KP/docs/record/kept/run.log"; seal_fixture "$KP/docs/plans/epic-x/kept.plan.md"
printf 'a critic record\n' > "$KP/docs/record/kept/critic.md"; rm -f "$KP/docs/record/kept/run.log"
expect_eq "a lost log the tool holds a copy of is restored and reads its step, not unlogged" "n=4 state=open|yes" \
  "$(bash "$READER" "$KP/docs/plans/epic-x/kept.plan.md" step | paste -sd' ' -)|$([ -f "$KP/docs/record/kept/run.log" ] && echo yes || echo no)"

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
awk -F'|' -v OFS='|' '{ f = $2; for (i = 2; i < NF; i++) $i = $(i + 1); $NF = f; print }' "$D/record/rest/run.log" | plan restmoved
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
awk -F'|' -v OFS='|' '{ f = $2; for (i = 2; i < NF; i++) $i = $(i + 1); $NF = f; print }' "$D/record/sts/run.log" | plan stsmoved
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
  mkdir -p "$D/plans/epic-x" "$D/record/$1"; : > "$D/record/$1/run.log"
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
  mkdir -p "$D/plans/epic-x" "$D/record/$1"; : > "$D/record/$1/run.log"
  { printf -- '---\ncanonical_sdlc_version: 15\nrigor: double\nscale: wave\nspec: %s\n---\n\n## Goal\n\nRead in place.\n\n' "$2"
    plan_fixture_head
    printf '| T1 | 4 | build | one | — | 30 | REQ-1, AC-1.2 | a.sh | — |\n| T2 | 4 | build | two | — | 30 | AC-1.1, AC-1.2 | b.sh | — |\n'
    [ -z "${3:-}" ] || printf '\n## Test design\n\n| Requirement | Approach | Criterion | Test type | Test | Fails when | Task |\n|---|---|---|---|---|---|---|\n%s\n' "$3"
  } > "$D/plans/epic-x/$1.plan.md"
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
W=new; cat > "$D/record/new/run.log" <<EOF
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
expect_eq "the proof appended at 15 is stamped with its instant" 1 "$(grep -c '^run/v1|ev=proof|kind=eval|.*|ac=AC-7.4|.*|auditor=CONFIRMED|at=20[0-9-]*T' "$D/record/fwd/run.log")"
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
W=new; printf 'run/v1|ev=%s|at=2026-11-01T00:00:09Z\n' 'published|row=T1|commit=c1|kind=queue' 'approval|key=step3|by=me' 'step|n=4' >> "$D/record/new/run.log"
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
land() { printf 'run/v1|ev=published|row=%s|commit=c|kind=queue|at=2026-11-03T00:00:09Z\n' "$1" >> "$D/record/$W/run.log"; }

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
  printf 'run/v1|ev=published|row=T2|commit=c2|kind=queue|at=2026-11-01T00:00:02Z\n' > "$r/run.log"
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
printf 'line/v1|ev=published|row=T1|commit=c1|kind=queue|by=-|why=-|at=2026-11-01T00:00:01Z\n' > "$HD/beside-a.log"
printf 'owed/v1|key=%s|state=open|sent=-|at=2026-11-01T00:00:0%s|title=t|reply=r\n' decide:D1 2 approve:x 3 > "$HD/beside-b.state"
hev() { ( . "${READER%/reader.sh}/lib/reader.sh" && reader_events "$HP" ); }
expect_eq "files beside a page with no log yield no event" "" "$(hev)"
printf 'run/v1|ev=published|row=T2|commit=c2|kind=queue|at=2026-11-03T00:00:05Z\n' > "$HD/run.log"
expect_eq "…and once it has a log, its events are the log's lines, byte for byte" "$(cat "$HD/run.log")" "$(hev)"
hkey() { TMPDIR="$HT" bash -c '. "$1/proof.sh" && _proof_facts "$2" >/dev/null && printf "%s" "$_PROOF_FACTS_KEY"' _ "${READER%/reader.sh}/lib" "$HP"; }
HT="$(mktemp -d)"; printf -- '---\ncanonical_sdlc_version: 15\n---\n# half\n' > "$HP"; printf 'cv | duplicate | a.sh:1 | raised-by r.md | touches 1 | —\n' > "$HD/debt.md"
HK1="$(hkey)"; printf '# l\n\n## Δ0 — D4 put (orchestrator 2026-11-01 9:00 AM PST): the fourth\n' > "$HD/design-ledger.md"
printf 'cv | duplicate | a.sh:1 | raised-by r.md | touches 1 | burned T9\n' > "$HD/debt.md"; HK2="$(hkey)"
printf 'run/v1|ev=step|n=4|at=2026-11-03T00:00:06Z\n' >> "$HD/run.log"; HK3="$(hkey)"
expect_eq "the fold's key names the log and no other file of the record: an old home edited keeps it, the log appended moves it" \
  "1|same|moved" "$([ -n "$HK1" ] && echo 1)|$([ "$HK1" = "$HK2" ] && echo same || echo moved)|$([ "$HK2" = "$HK3" ] && echo same || echo moved)"
rm -rf "$HT"
section "ASK-LOG"
# fails-when: an act writes a file but the log, leaves no event or one off the library's clock, or a reopened round is numbered off its count.
AR="$(mktemp -d)"; AP="$AR/.bionic/docs/plans/epic-x/askl.plan.md"; AD="$AR/.bionic/docs/record/askl"; T0=1793577600
mkdir -p "${AP%/*}" "$AD"; printf '# askl\n' > "$AP"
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
ao $((T0 + 420)) owed_open approve:step2 "t2" "poker: r2"; printf 'run/v1|ev=approval|key=step2|by=me|at=2026-11-02T00:08:00Z\n' >> "$AD/run.log"
expect_eq "each act is an ask event in the run's log: open, answer, sent, close of the one; open, close, open of the other" \
  "waive:new waive:new waive:new waive:new approve:step2 approve:step2 approve:step2" \
  "$(awk -F'|' '$2 == "ev=ask" { for (i = 3; i <= NF; i++) if ($i ~ /^key=/) printf "%s ", substr($i, 5) }' "$AD/run.log" 2>/dev/null | sed 's/ $//')"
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
RF="$(make_repo ask-doors)"; ( cd "$RF" && git commit -q --allow-empty -m init ); git -C "${RF:?}" config user.name "Dana Fixture"
RF_B="$(git -C "$RF" rev-parse HEAD)"; PF="$(s42_plan "$RF" 4 "  worktree: .worktrees/01-fixture
  base-sha: ${RF_B:0:8}
  branch: wave/01-fixture")"
RF_DIR="$RF/.bionic/docs/record/wave-01-fixture"; printf 'run/v1|ev=published|row=T2|at=2026-10-04T00:30:00Z\n' >> "$RF_DIR/run.log"
( cd "$RF" && git worktree add -q -b wave/01-fixture "$RF/.worktrees/01-fixture" "$RF_B" ) >/dev/null 2>&1; new_roster "$RF"
printf '%s|questions=evidence\n' "$(roster_row_fixture session="$SID" name=w-aud agent_id=a-w-aud subagent_type=bionic:auditor \
  files=.bionic/docs/record/wave-01-fixture/ev-fail.md,.bionic/docs/record/wave-01-fixture/ev-pass.md)" >> "$(roster_of "$RF")"
rec() { printf '# reading\n\nreviewed: %s..%s\nquestion: evidence\nresult: %s\nscope: piece\n\nwhat the reader found\n' "${RF_B:0:10}" "$2" "$3" > "$RF_DIR/$1"; }
rec ev-fail.md "$(s57_commit "$RF/.worktrees/01-fixture" lib/a.sh C1)" fail
RF_SUM="$(cksum < "$PF")"
poke "$RF" proof-add review record/wave-01-fixture/ev-fail.md --question evidence --reader w-aud
expect_eq "a registered proof leaves the plan byte for byte as it was and adds one proof event to the run's log" "$RF_SUM|1" \
  "$(cksum < "$PF")|$(/usr/bin/grep -c '^run/v1|ev=proof|kind=review|head=[0-9a-f]*|evidence=record/wave-01-fixture/ev-fail.md|question=evidence|' "$RF_DIR/run.log")"
expect_eq "a failing reading registered (exit 0) opens its waiver on the run's list at once" "0|waive:evidence" "$RC|$(reg "$RF" "$PF")"
rec ev-pass.md "$(s57_commit "$RF/.worktrees/01-fixture" lib/a.sh C2)" pass
poke "$RF" proof-add review record/wave-01-fixture/ev-pass.md --question evidence --reader w-aud
expect_eq "a passing reading of the question registered (exit 0) closes it, the closer named" "0||yes" "$RC|$(reg "$RF" "$PF")|$(al owed_lines "$PF" "$RF" \
  | /usr/bin/grep -q '|key=waive:evidence|state=closed|by=passing reading|' && echo yes)"
printf '| AC | verdict | why |\n|---|---|---|\n| AC-1.1 | CONFIRMED | walked |\n\nverdict: CONFIRMED — one row\n' > "$RF_DIR/walk.md"
RF_SUM="$(cksum < "$PF")"; poke "$RF" proof-add walk record/wave-01-fixture/walk.md
expect_eq "a registered walk discharges the criterion it confirms by one proof naming it, the plan byte for byte as it was" \
  "0|$RF_SUM|1|state=discharged by=proof" "$RC|$(cksum < "$PF")|$(/usr/bin/grep -c '^run/v1|ev=proof|ac=AC-1\.1|evidence=record/wave-01-fixture/walk\.md|' \
  "$RF_DIR/run.log")|$(bash "$READER" "$PF" cell AC-1.1 | paste -sd' ' -)"
SW_KEYS="approve:step0 approve:step1 approve:step2 approve:step3"
for a in 0 1; do
  SR="$(make_repo "sweep$a")"; new_roster "$SR"
  SW="$(SP_APPROVED_LINE="$([ "$a" = 1 ] && echo 'approved-by: Dana Fixture 2026-10-21T12:00:00Z "approved"')" \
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
printf 'run/v1|ev=bind|session=%s|by=engage|at=2026-11-01T00:00:00Z\n' "$HPRED" >> "$HD/run.log"; seal_fixture "$HP"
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
  ( cd "$HR" && CLAUDE_CODE_SESSION_ID="$SID" SR_WHY="$2" SR_MACHINE="${SR_MACHINE:-}" P="$HP" bash -c 'H="$1"; shift; say() { :; }; die() { :; }
    resolve_run() { POKER_RUN_PLAN="$P"; POKER_RUN_OPEN=yes; }; for l in roots session gate slots run line; do . "$H/../payload/scripts/lib/$l.sh"; done
    . "$H/poker/roster.sh"; REPO_REAL="$PWD"; SR_REPORT_ONLY=no; stop_run_gate "$@"' _ "$BIONIC_HOOKS_DIR" "$1" ${3:+"$3"} ) >/dev/null 2>&1
}
sg 901 'a person stopped it'; SR_MACHINE=tick sg 902 'stood down for the load' --waiting
expect_eq "a request a person stops is a hand event; the tick's withdrawal for the load is none" \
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
( cd "$LR2" && CLAUDE_CODE_SESSION_ID="$SID" bash "$SPW" land "$LT" --by-hand --reason 'no Lands-on could be read' ) >/dev/null 2>&1; LH_RC=$?
expect_eq "a by-hand landing is one published landing of the hand kind with its reason, answered by hands (exit)" \
  "0|hand|no Lands-on could be read" "$LH_RC|$(bash "$READER" "$LP" hands | awk -F'|' '{ for (i = 2; i <= NF; i++) if ($i ~ /^(kind|why)=/) printf "|%s", substr($i, index($i, "=") + 1) }' | cut -c2-)"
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

# A run is kept in a repository, as every real run is: outside one the present keeps no file.
HS="$(cd "$(mktemp -d)" && pwd -P)"; HT="$(cd "$(mktemp -d)" && pwd -P)"; mkdir -p "$HS/docs/plans/epic-x" "$HS/docs/record/held-stop"; git init -q "$HS"
HP="$HS/docs/plans/epic-x/held-stop.plan.md"; HL="$HS/docs/record/held-stop/run.log"
printf -- '---\ncanonical_sdlc_version: 15\n---\n\n# held\n' > "$HP"; printf 'run/v1|ev=step|n=4|at=2026-10-04T00:01:00Z\n' > "$HL"; seal_fixture "$HP" "$HL"
hs_ask() { TMPDIR="$HT" bash -c '. "$1/lib/proof.sh" && proof_step_held "$2" | sed -n "s/^n=//p"' _ "${READER%/*}" "$HP" 2>/dev/null; }
hs_file() { ls -d "$HS"/.git/bionic-seal/held-stop.*.present 2>/dev/null | head -1; }
# The state's first two lines are its head and the log's edge line, which a plant leaves as the log has them.
hs_held() { sed -n '3,$p' "$(hs_file)" 2>/dev/null | /usr/bin/grep -c "|ev=step|n=$1|"; }
hs_plant() { local f; f="$(hs_file)"; [ -n "$f" ] || return 1; sed '3,$ s/|ev=step|n=[45]|/|ev=step|n=7|/' "$f" > "$f.t" && mv "$f.t" "$f"; }
hs_stop() { RUN_LOG="$HL" bash -c '. "$1/lib/log.sh" && log_append stop session=s1 turn="$2" current=4 state=ok ceiling= width=4 open=0 free=4 ready= launched= declined= missed=0 idle= room=4' _ "${READER%/*}" "$1"; }
expect_eq "HS0 meta: the place is answered from the run's kept present, its step in the state's file" "4|held" "$(hs_ask)|$([ "$(hs_held 4)" -ge 1 ] && echo held)"
hs_plant; hs_stop t1
expect_eq "HS1 after a stop event the next ask folds it into the kept state, whose step stands" "7|1" "$(hs_ask)|$(/usr/bin/grep -c '^run/v1|ev=stop|' "$HL")"
RUN_LOG="$HL" bash -c '. "$1/lib/log.sh" && log_append step n=5' _ "${READER%/*}"
expect_eq "HS2 a step event after the stop is folded in, and the new step is read" "5" "$(hs_ask)"
hs_plant; HS_PL="$([ "$(hs_held 7)" -ge 1 ] && echo planted)"
# The tool's copy would restore a log cut by hand, so the copy goes first: what is cut is the run's whole record.
bash -c '. "$1/lib/log.sh" && log_copy_drop "$2"' _ "${READER%/*}" "$HP"; HS_DR="$(hs_file)"; printf 'run/v1|ev=step|n=4|at=2026-10-04T00:01:00Z\n' > "$HL"; seal_fixture "$HP" "$HL"
expect_eq "HS3 the copy dropped, its present goes with it; made again from a log cut short, the state is rebuilt from it" "planted||4|0|1" \
  "$HS_PL|$HS_DR|$(hs_ask)|$(hs_held 7)|$([ "$(hs_held 4)" -ge 1 ] && echo 1)"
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
run/v1|ev=approval|key=step3|by=Dana|at=2026-10-04T00:00:02Z
run/v1|ev=proof|kind=review|head=$H|question=adversarial|result=pass|evidence=r.md|at=2026-10-04T00:00:03Z
run/v1|ev=step|n=4|at=2026-10-04T00:00:04Z
run/v1|ev=approval|key=release|by=Dana|at=2026-10-04T00:00:05Z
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
expect_eq "IX-6 an own append is folded forward into the present: the facts and index under its new key, the log read past its edge alone" "same 0 1" "$(ix 8)"
expect_eq "IX-6b …and the step it appended is the one answered" "n=5" "$(ix 9)"
expect_match "IX-7 a pending step is laid over the fold as an overlay of its own" "out-*" "$(ix 10)"
expect_eq "IX-7b …with an index beside it under the fold's key" "same" "$(ix 11)"
expect_eq "IX-7c …and the pending step is the one answered" "n=6" "$(ix 12)"

section "IDENTITY"
# fails-when: a type's identity is declared twice, or the proof's lacks a field.
RL="${READER%/*}/lib/reader.sh"
id_decl() { awk '$1 == "reader_identity" { print $2 }' "$1"; }
id_dups() { id_decl "$1" | sort | uniq -d | paste -sd' ' -; }
expect_match "ID0 meta: the extractor reads the reader's declarations, proof among them" "* proof *" " $(id_decl "$RL" | paste -sd' ' -) "
expect_eq "ID1 no type's identity is declared twice" "" "$(id_dups "$RL")"
expect_eq "ID2 a proof is declared once, naming kind, head, question, criterion and scope" "1 reader_identity proof kind head question ac scope" \
  "$(id_decl "$RL" | grep -c '^proof$') $(grep '^reader_identity proof ' "$RL")"
ID_PLANT="$(mktemp -d)/reader.sh"; { cat "$RL"; echo 'reader_identity proof kind head question'; } > "$ID_PLANT"
expect_eq "ID3 a second declaration planted for proof is found" "proof" "$(id_dups "$ID_PLANT")"

section "PR"
# fails-when: `pr` answers a request the log lacks, an older one over the newest, or lets a request at the reviews commit replace that part's fact.
W=pr; plan pr <<EOF
run/v1|ev=published|row=T1|commit=$G|kind=queue|at=2026-11-03T00:00:01Z
run/v1|ev=published|part=reviews|commit=$H|branch=wave/x|by=T4|at=2026-11-03T00:00:02Z
EOF
PR_NONE="$(ask pr)"; PR_RC=$?
expect_eq "PR-1 a run with no request: pr prints nothing and exits 1" "1|" "$PR_RC|$PR_NONE"
printf 'run/v1|ev=published|part=pr|url=https://example.invalid/pull/1|branch=wave/x|commit=%s|base=main|by=publish|at=2026-11-03T00:00:03Z\n' "$G" >> "$D/record/pr/run.log"
printf 'run/v1|ev=published|part=pr|url=https://example.invalid/pull/1|branch=wave/x|commit=%s|base=main|by=publish|at=2026-11-03T00:00:04Z\n' "$H" >> "$D/record/pr/run.log"
expect_eq "PR-2 the newest request answers, its fields by name, no ev= or part=" \
  "base=main branch=wave/x by=publish commit=$H url=https://example.invalid/pull/1 at=2026-11-03T00:00:04Z" "$(ask pr | paste -sd' ' -)"
expect_eq "PR-3 the reviews part at that commit still stands beside it, and the row's landing" "reviews pr pr|T1" \
  "$(ask landed | awk -F'|' '{ for (i = 2; i <= NF; i++) if ($i ~ /^part=/) printf "%s%s", (n++ ? " " : ""), substr($i, 6) }')|$(ask landed T1 | awk -F'|' '{ for (i = 2; i <= NF; i++) if ($i ~ /^row=/) print substr($i, 5) }')"

section "FLAT"
# fails-when: an answer from the kept state is not the reader's over the whole log, or a fold forward's state is
# not a rebuild's; a grown log is read again whole, as under a checksum of the file.
W=flat; N=0; P="$D/plans/epic-x/flat.plan.md"; PL="$(mktemp -d)"; git init -q "${D%/*}"
fl() { printf 'run/v1|ev=%s|%s|at=2026-12-01T00:%02d:00Z\n' "$1" "$2" $((N += 1)); }
FA="$(fl step n=3; fl approval key=release; fl approval key=step3; fl ask 'key=approve:D1|sent=x|title=t'
  fl ask key=decide:D2; fl published "row=T1|commit=$H|kind=queue"; fl dispatch 'row=T2|name=a'
  fl proof "kind=regression|head=$H|rc=0|evidence=e"; fl verdict "row=T1|commit=$H|suite=a.test.sh|result=green"
  fl debt 'concept=c|kind=k'; fl finding 'ref=F1|to=carried'; fl order 'act=given|said=go'; fl bind session=s1
  fl hand 'what=amend|why=w'; fl stop turn=1; fl run "log=a.log|head=$H|rc=1"; fl instruct 'id=I1|act=given|said=x')"
FB="$(fl cancel 'of=approval|key=release'; fl ask 'key=approve:D1|reply=yes'; fl step n=4; fl stop turn=2
  fl run "log=a.log|head=$H|rc=0"; fl cancel 'of=hand|what=amend|why=w'; fl published "row=T2|commit=$G|kind=queue")"
pk() { ( . "${READER%/*}/lib/present.sh" && for f in ${PLANT:-}; do . "$f"; done && "$@" ) 2>/dev/null; }
fq() {  # <whole|kept> -> each question's exit and answer
  local q; for q in step asks holds landed debts stop order instructions hands sessions verdicts findings statuses \
    'approved release' 'approved step3' "proof $H" "green $H"; do set -- "$1" $q
    if [ "$1" = whole ]; then o="$(shift; PRESENT_STATE=- ask "$@")"; else o="$(f="$2"; shift 2; pk present_ask "$P" "reader_q_$f" "$P" "$@")"; fi
    printf '%s rc=%s %s\n' "$q" "$?" "$o"; done; }
# The log is sealed at FA and grows by FB as an append grows it, the tool's copy first; its present is kept beside the copy.
fseal() { printf '%s\n' "$FA" | plan flat; seal_fixture "$P"; FK="$(ls "${D%/*}"/.git/bionic-seal/flat.*.log)"; ST="${FK%.log}.present"; }
fadd() { printf '%s\n' "$FB" | tee -a "$FK" >> "$D/record/flat/run.log"; }
fgrow() { fseal; pk present_at "$P"; fadd; }
fgrow; FC="$(fq kept)"; SC="$(cat "$ST")"; rm -f "$ST"; FR="$(fq kept)"
expect_eq "F3 meta: the kept state holds the facts, the cancel's approval gone" "release rc=1 |step3 rc=0 " \
  "$(printf '%s\n' "$FC" | sed -n 's/^approved //p' | paste -sd'|' -)"
expect_eq "F3-1 every answer from the kept state is the reader's own over the whole log" "$(fq whole)" "$FR"
expect_eq "F3-2 …after a fold forward from a shorter log, the answers and the state are a rebuild's" "$FR|$SC" "$FC|$(cat "$ST")"
printf '%s\n' 'f="$(declare -f _present_fold)"; eval "_pf${f#_present_fold}"' \
  '_present_fold() { set -- "$1" "$2" "$3" "$4" "$(printf %s "$5" | grep -v "|ev=cancel|")"; _pf "$@"; }' > "$PL/cancel"
PLANT="$PL/cancel" fgrow; expect_match "F3-3 a fold forward that drops a cancel before its offset answers otherwise" \
  "*approved release rc=0 *" "$(PLANT="$PL/cancel" fq kept | paste -sd' ' -)"
fgrow; E="$(printf '%s\n' "$FA" | tail -1)"; FW="$(printf '%s\n%s\n' "$E" "$FB" | wc -c | tr -d ' ')"; CT="$PL/count"; : > "$CT"; BIONIC_COUNT="$CT" pk present_at "$P"
expect_eq "F2 grown by $(printf '%s\n' "$FB" | wc -l | tr -d ' ') lines, the module reads the bytes past its offset and the edge alone" \
  "bytes _log_edge $((2 * FW))|bytes present_at $FW" "$(grep '^bytes ' "$CT" | paste -sd'|' -)"
sed 's/\[ "\$off" = 0 \] || case/off=""; case/' "${READER%/*}/lib/present.sh" > "$PL/sum"; fgrow; : > "$CT"
BIONIC_COUNT="$CT" PLANT="$PL/sum" pk present_at "$P"
expect_match "F2-1 freshness by a checksum of the file, never folding forward, reads the log whole" "*bytes reader_events *" \
  "$(cmp -s "$PL/sum" "${READER%/*}/lib/present.sh" || grep '^bytes ' "$CT")"
# fails-when: a reader question opens the log itself, so a log grown by n lines is read whole again at the next ask.
# Each door asked once, the log grown, then asked again under the count: its answer is the whole reader's, and the
# bytes it read are the edge and the lines added.
fdoor() {  # <door> -> the step its question answers
  case "$1" in
    ask) bash -c '. "$1/lib/proof.sh" && _proof_ask "$2" reader_q_step "$2"' _ "${READER%/*}" "$P" ;;
    reader) bash "$READER" "$P" step ;;
    place) bash -c '. "$1/lib/proof.sh" && proof_step_held "$2" | grep "^n="' _ "${READER%/*}" "$P" ;;
    facts) bash -c '. "$1/lib/proof.sh" && proof_facts_at "$2" && _proof_facts_awk "index(\$0, \"run/v1|ev=step|\") == 1"' _ "${READER%/*}" "$P" ;;
    held) bash -c '. "$1/lib/proof.sh" && proof_hold_begin && _PROOF_FRESH=1 _proof_ask "$2" reader_q_step "$2"; proof_hold_end' _ "${READER%/*}" "$P" ;;
    *) f="$1"; [ "$f" != fresh ] || f="${READER%/*}/lib/present.sh"
      bash -c '. "$1/lib/proof.sh" && . "$3" && _PROOF_FRESH=1 _proof_ask "$2" reader_q_step "$2"' _ "${READER%/*}" "$P" "$f" ;;
  esac 2>/dev/null | sed -n 's/.*n=\([0-9]*\).*/\1/p' | tail -1
}
for door in ask reader place facts held fresh; do
  fseal; F0="$(fdoor "$door")"; fadd; : > "$CT"
  F1="$(BIONIC_COUNT="$CT" fdoor "$door")"
  expect_eq "F2-$door a question through $door, asked again after the log grew by $(printf '%s\n' "$FB" | wc -l | tr -d ' ') lines, answers the new step and reads the edge and those lines alone" \
    "3|4|_log_edge $((2 * FW)) present_at $FW" "$F0|$F1|$(awk '$1 == "bytes" && $3 + 0 > m[$2] { m[$2] = $3 + 0 } END { for (x in m) print x, m[x] }' "$CT" | sort | paste -sd' ' -)"
done
# fails-when: the fold forward reads the tree's log, not the copy, past an edge a plain read moved: a line rewritten
# there at equal length decides.
fsound() { fgrow; pk reader_events "$P" >/dev/null; sed -i '' 's/|ev=step|n=4|/|ev=step|n=7|/' "$D/record/flat/run.log"; fdoor "$1"; }
sed 's/src="\$_LC_COPY"/src="$LOG_READ"/' "${READER%/*}/lib/present.sh" > "$PL/tree"
expect_eq "S1 the copy's edge moved past the kept offset and a step rewritten in the log behind it: a decider answers the copy's step" \
  "1|4" "$(fgrow; pk reader_events "$P" >/dev/null; [ "$(cat "$FK.edge")" -gt "$(sed -n '1s/^present\/v2|\([0-9]*\)|.*/\1/p' "$ST")" ] && echo 1)|$(fsound fresh)"
expect_eq "S1-1 …where a fold reading the tree's log answers the hand's" "7" "$(cmp -s "$PL/tree" "${READER%/*}/lib/present.sh" || fsound "$PL/tree")"
# fails-when: a landing reader answers otherwise from the kept landing lines than from the whole log at some prefix, as
# when a row made ready again after a return (line 11), or returned again after a later ready, reads through the facts.
N=0; HP="$D/plans/epic-x/hist.plan.md"; HR="$(mktemp -d)"
HX="$(fl ready "row=T18|commit=$H|name=a|sid=s1|debt=a.test.sh"; fl carry "row=T18|commit=$H"; fl carry "row=T18|commit=$H"
  fl candidate "row=T18|commit=$G|base=$H"; for v in none none red; do fl verdict "row=T18|commit=$G|suite=a.test.sh|result=$v|log=$v.log"; done
  fl batch "id=b1|rows=T18,T15|commit=$G"; fl carry "row=T18|commit=$H"; fl returned "row=T18|commit=$H|why=red"
  fl ready "row=T18|commit=$H|name=a|sid=s1|debt=a.test.sh"; fl ready "row=T15|commit=$G|name=b"; fl returned "row=T15|commit=$G|why=x"
  fl ready "row=T15|commit=$H|name=b"; fl returned "row=T15|commit=$G|why=x"; fl run "log=r.log|head=$H|rc=0|starter=person"
  fl stop 'turn=1|idle=T9'; fl room 'free=1|waiting=1'; fl tree "commit=$H"
  fl verdict "row=T18|commit=$G|suite=a.test.sh|result=green|log=g.log|admitted=5"; fl published "row=T18|commit=$G|kind=queue")"
hist() {  # -> `<prefix> <fold>` per kept answer not the whole log's; |<folds answering>|<T18 open at 11>|<tree, published>
  printf '%s\n' "$HX" | head -1 | plan hist; seal_fixture "$HP"
  printf '%s\n' "$HX" | tail -n +2 | bash -c '. "$1/lib/line.sh" && . "$1/lib/units.sh" && . "$1/lib/proof.sh" && . "$1/lib/patrol.sh" && . "$3/poker/line.sh" && _lr_reader || exit 9
    for f in ${PLANT:-}; do . "$f"; done; L="$2"; K="$(ls "$4"/.git/bionic-seal/hist.*.log)"
    typed() { line_lines "$1" | awk -F"|" -v t=" ${PRESENT_LANDING:-} " "$_LINE_FIELDS_AWK"'\''{ e = line_kv("ev") } e != "carry" && index(t, " " e " ")'\''; }
    hf() { local f; for f in "typed $L" "_line_fold $L" "_line_entry_facts $L" "_line_none_logs $L T18 $6 a.test.sh" "_line_red_log $L T18 $6 a.test.sh" \
      "_line_proved $L a.test.sh $6 full" "_line_head_verdict $L $6 a.test.sh" "_line_declared $L T18 $6" "units_record_landings $L" "_lr_made $5 $7"
      do printf "%s %s\n" "${f%% *}" "$($f 2>/dev/null | sed "s/^[0-9]*	//" | paste -sd";" -)"; done; }
    n=1; while IFS= read -r l; do n=$((n + 1)); printf "%s\n" "$l" | tee -a "$K" >> "$L"; line_lines_keep "$L"
      w="$(line_lines() { line_held "$1" && cat "$1"; }; hf "$@")"; a="$(hf "$@")"; r="$(_PRESENT_ST=""; PRESENT_STATE=-; line_lines_keep "$L"; hf "$@")"
      [ "$n" != 11 ] || o="$(_line_fold "$L" | cut -f1 | paste -sd, -)"; y="$y $(printf "%s\n" "$a" | sed -n "s/^\([^ ]*\) ..*/\1/p" | paste -sd" " -)"
      { diff <(printf "%s\n" "$w") <(printf "%s\n" "$a"); diff <(printf "%s\n" "$w") <(printf "%s\n" "$r"); } | sed -n "s/^> \([^ ]*\).*/$n \1/p" | sort -u; done
    printf "|%s|%s|%s %s\n" "$(printf "%s\n" $y | sort -u | grep -c .)" "$o" "$(line_lines "$L" | grep -c "|ev=tree|")" "$(line_lines "$L" | grep -c "|ev=published|")"' \
    _ "${READER%/*}" "$D/record/hist/run.log" "$BIONIC_HOOKS_DIR" "${D%/*}" "$HP" "$G" "$HR" 2>&1; }
expect_eq "H1 every landing fold answers the same from the kept lines, folded forward and rebuilt, as from the whole log at every prefix" \
  "|10|T18|0 1" "$(hist | paste -sd' ' -)"
sed 's/printf .%s. "\$PRESENT_LINES"/printf "%s" "$PRESENT_FACTS"/' "${READER%/*}/lib/line.sh" > "$PL/facts"
expect_match "H1-1 …where lines served by the collapsing fold list nothing for the row made ready again, and answer otherwise" \
  "*11 _line_fold*|*||*" "$(cmp -s "$PL/facts" "${READER%/*}/lib/line.sh" || PLANT="$PL/facts" hist | paste -sd' ' -)"
# fails-when: a landing reader reads the log whole again once it has grown, where the kept landing lines hold it.
ldoor() {  # <lines|report> -> the landings it reads
  bash -c '. "$1/lib/line.sh" && . "$1/lib/patrol.sh" && . "$3/poker/line.sh" && case "$4" in lines) line_lines "$2" | grep -c "|ev=published|" ;;
    *) landing_report "$5" / no | sed -n "s/^landings: queue=\([0-9]*\).*/\1/p" ;; esac' _ "${READER%/*}" "$D/record/flat/run.log" "$BIONIC_HOOKS_DIR" "$1" "$P" 2>/dev/null
}
for door in lines report; do
  fseal; F0="$(ldoor "$door")"; fadd; : > "$CT"; F1="$(BIONIC_COUNT="$CT" ldoor "$door")"
  expect_eq "F2-$door the landing $door, read again after the log grew, reads the edge and the new lines alone" \
    "1|2|_log_edge $((2 * FW)) present_at $FW" "$F0|$F1|$(awk '$1 == "bytes" && $3 + 0 > m[$2] { m[$2] = $3 + 0 } END { for (x in m) print x, m[x] }' "$CT" | sort | paste -sd' ' -)"
done
# fails-when: a reader fed by line_lines, _lr_lines or _lr_events compares an event type the kept landing lines leave out.
ltypes() {  # <files> -> `<function> <type>` per type a function fed by a landing door compares
  awk -v types="$(. "${READER%/*}/lib/log.sh" >/dev/null 2>&1; printf '%s settled' "$LOG_TYPES")" '
    BEGIN { n = split(types, t, " "); for (i = 1; i <= n; i++) ty[t[i]] = 1 }
    FNR == 1 { fn = "" }
    /^[A-Za-z_][A-Za-z0-9_]*\(\) *\{/ { fn = $0; sub(/\(.*/, "", fn) }
    { k = (fn == "") ? "main:" FILENAME : fn; body[k] = body[k] "\n" $0 }
    /^}( |;|$)/ { fn = "" }
    END {
      for (f in body) if (f !~ /^(line_lines|_lr_lines|_lr_events|line_lines_keep)$/ && body[f] ~ /(line_lines|_lr_lines|_lr_events) "/) {
        fed[f] = 1; s = body[f]
        while (match(s, /\| *[A-Za-z_][A-Za-z0-9_]*/)) { g = substr(s, RSTART + 1, RLENGTH - 1); sub(/^ */, "", g); if (g in body) fed[g] = 1; s = substr(s, RSTART + RLENGTH) }
      }
      for (f in fed) { s = body[f]
        while (match(s, /ev=[a-z]+|[^ ]+ *[!=]= *"[a-z]+"|[^ ]+ *!?~ *\/\^?\(?[a-z|]+\)?\$?\//)) {
          w = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
          sub(/^[^ ]+ *(!?~|[!=]=) */, "", w); gsub(/^ev=|["\/^()$]/, "", w); m = split(w, ws, "|")
          for (i = 1; i <= m; i++) if (ws[i] in ty) print f, ws[i] } } }' "$@" | sort -u
}
LT="$(ltypes "$BIONIC_HOOKS_DIR"/*.sh "$BIONIC_HOOKS_DIR"/poker/*.sh "${READER%/*}"/*.sh "${READER%/*}"/lib/*.sh)"
LS="$(. "${READER%/*}/lib/present.sh" 2>/dev/null; printf ' %s ' "${PRESENT_LANDING:-}")"
expect_regex "L1 meta: the compared types are found" '^[1-9][0-9]* published$' "$(printf '%s\n' "$LT" | grep -c ' ') $(printf '%s\n' "$LT" | sed -n 's/^_line_count_git //p')"
expect_eq "L1 every type a landing reader compares is one the kept landing lines hold" "" "$(printf '%s\n' "$LT" | awk -v s="$LS" 'NF == 2 && !index(s, " " $2 " ")')"
printf 'r_tree() {\n  line_lines "$1" | awk -F"|" "$_LINE_FIELDS_AWK"'"'"'line_ev() == "tree"'"'"'\n}\n' > "$PL/tree.sh"
expect_eq "L1-1 …where a reader of a type the lines leave out is found" "r_tree tree" "$(ltypes "$PL/tree.sh")"
# fails-when: a timed command starts more programs on a longer log, or reads its log whole again once it has grown.
# Copies of a generated run, 100 rows, are built once by tools/speed.sh at two log lengths.
SPT="$BIONIC_SCRIPTS_DIR/tools/speed.sh"; SPD="$(mktemp -d)"
sp_copy() {  # <lines> -> the copy's folder
  [ -d "$SPD/l$1/plain/snap" ] || SPEED_DIR="$SPD/l$1" bash "$SPT" build 100 "$1" > "$SPD/build-$1.log" 2>&1 || return 1
  printf '%s' "$SPD/l$1"
}
sp_count() { SPEED_DIR="$1" bash "$SPT" count "$2" 2>/dev/null | sed -n 's/^starts=\([0-9]*\) rc=[0-9]* log_read=\([0-9]*\)$/\1 \2/p'; }
sp_grow() {  # <copy> <command> -> the command run once on its copy, the log grown by 8 lines and snapped; prints its length
  ( . "$SPT"; c="$1/plain"; sp_cmd "$2" "$1"; sp_restore "$c" && sp_env "$c" "${SP_CMD[@]}" >/dev/null 2>&1
    l="$c/proj/$SP_REC_REL/run.log"
    for i in 1 2 3 4 5 6 7 8; do RUN_LOG="$l" LOG_AT="2026-12-0${i}T00:00:00Z" bash -c '. "$1/log.sh" && log_append stop "turn=$2"' _ "$c/proj/payload/scripts/lib" "9$i" || exit; done
    wc -c < "$l"; sp_snap "$c" )
}
sp_whole() {  # <copy> <command> <grown length> -> "<reads> <whole reads>" of the command counted after sp_grow
  sp_count "$1" "$2" >/dev/null
  awk -v L="${3:-0}" '$1 == "bytes" { n++; if ($3 + 0 >= L + 0) w++ } END { print n + 0, w + 0 }' "$1/plain/out/count-$2.bytes" 2>/dev/null
}
SPS="$(sp_copy 1500)" && SPL="$(sp_copy 11700)" || no "F1 meta: the copies are built" "$(tail -2 "$SPD"/build-*.log)"
read -r CS CSR <<< "$(sp_count "$SPS" card)"; read -r CL CLR <<< "$(sp_count "$SPL" card)"
expect_regex "F1 meta: the release card's count reads, at both lengths" '^[1-9][0-9]* [1-9][0-9]*$' "$CS $CL"
expect_eq "F1 card: the release card starts the same programs on about 1,500 and about 11,700 lines" "$CS" "$CL"
read -r TS TSR <<< "$(sp_count "$SPS" tick)"; read -r TL TLR <<< "$(sp_count "$SPL" tick)"
expect_regex "F1 meta: the tick's count reads, at both lengths" '^[1-9][0-9]* [1-9][0-9]*$' "$TS $TL"
expect_eq "F1 tick: the same programs start on about 1,500 and about 11,700 lines" "$TS" "$TL"
read -r KS KSR <<< "$(sp_count "$SPS" check)"; read -r KL KLR <<< "$(sp_count "$SPL" check)"
expect_regex "F1 meta: the checked advance's count reads, at both lengths, and it advances" '^[1-9][0-9]* [1-9][0-9]* would advance$' \
  "$KS $KL $(sed -n 's/.*--check: //p' "$SPL/plain/out/count-check.out")"
expect_eq "F1 check: the checked advance starts the same programs on about 1,500 and about 11,700 lines" "$KS" "$KL"
for c in resume sitrep; do
  read -r a _ <<< "$(sp_count "$SPS" "$c")"; read -r b _ <<< "$(sp_count "$SPL" "$c")"; printf -v "SPN_$c" '%s' "$a"
  expect_regex "F1 meta: $c's count reads, at both lengths" '^[1-9][0-9]* [1-9][0-9]*$' "$a $b"
  expect_eq "F1 $c: the same programs start on about 1,500 and about 11,700 lines" "$a" "$b"
done
# Each grown case below runs on the copy as the last one left it, so every count before them reads the copy as built.
CW="$(sp_whole "$SPL" card "$(sp_grow "$SPL" card)")"
expect_regex "F2 meta: the grown card's reads are counted" '^[1-9][0-9]* [0-9]+$' "$CW"
expect_eq "F2 card: the grown log is read whole at most 13 times, the count reached (14 at 4e17b862a)" "within" \
  "$(awk -v w="${CW#* }" 'BEGIN { print (w <= 13) ? "within" : w " whole reads" }')"
TW="$(sp_whole "$SPL" tick "$(sp_grow "$SPL" tick)")"
expect_regex "F2 meta: the grown tick's reads are counted" '^[1-9][0-9]* [0-9]+$' "$TW"
expect_eq "F2 tick: the grown log is read whole at most 2 times, the count reached (16 in a tick at 4e17b862a)" "within" \
  "$(awk -v w="${TW#* }" 'BEGIN { print (w <= 2) ? "within" : w " whole reads" }')"
KW="$(sp_whole "$SPL" check "$(sp_grow "$SPL" check)")"
expect_regex "F2 meta: the grown check's reads are counted" '^[1-9][0-9]* [0-9]+$' "$KW"
expect_eq "F2 check: the grown log is read whole at most 2 times, the count reached (5 at 4e17b862a)" "within" \
  "$(awk -v w="${KW#* }" 'BEGIN { print (w <= 2) ? "within" : w " whole reads" }')"
for c in "resume 1 5" "sitrep 0 9"; do
  set -- $c; w="$(sp_whole "$SPL" "$1" "$(sp_grow "$SPL" "$1")")"
  expect_regex "F2 meta: the grown $1's reads are counted" '^[1-9][0-9]* [0-9]+$' "$w"
  expect_eq "F2 $1: the grown log is read whole no more often than the count reached, $2 ($3 at d4fc46430)" "within" \
    "$(awk -v w="${w#* }" -v n="$2" 'BEGIN { print (w <= n) ? "within" : w " whole reads" }')"
done
# fails-when: the release base walks the tags one git start each, or a git without the ahead-behind atom finds another base.
RBR="$(mktemp -d)"; mkdir -p "$RBR/bin" "$RBR/r/docs/plans/x"; git -C "$RBR/r" init -q -b main
rbc() { git -C "$RBR/r" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "$1"; }
rbc a; git -C "$RBR/r" tag v1; rbc b; git -C "$RBR/r" -c user.name=t -c user.email=t@t tag -a v2 -m v2; rbc c
git -C "$RBR/r" tag v3; git -C "$RBR/r" checkout -q -b side; rbc d; git -C "$RBR/r" tag v9; git -C "$RBR/r" checkout -q main
printf -- '---\nintegration-branch: main\n---\n# w\n' > "$RBR/r/docs/plans/x/w.plan.md"
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >> "%s/calls"\ncase "$*" in *ahead-behind*) [ -z "${RB_OLD:-}" ] || exit 128 ;; esac\nexec "%s" "$@"\n' \
  "$RBR" "$(command -v git)" > "$RBR/bin/git"; chmod +x "$RBR/bin/git"
rb() {  # [old] -> the release base at the main tip and from where, then how many git starts walked the tags
  : > "$RBR/calls"; ( PATH="$RBR/bin:$PATH"; export RB_OLD="${1:-}"; . "${READER%/*}/lib/worktree.sh" \
    && release_base "$RBR/r/docs/plans/x/w.plan.md" "$RBR/r" "$(git -C "$RBR/r" rev-parse main)" && printf '%s|%s' "$RB_BASE" "$RB_FROM" ) 2>/dev/null
  printf '|%s' "$(/usr/bin/grep -cE '^-C .* (for-each-ref|tag --merged|rev-parse --verify|merge-base|rev-list --count)' "$RBR/calls")"; }
RBV="$(git -C "$RBR/r" rev-parse 'v2^{commit}')"
expect_eq "RB-1 the nearest tag merged into the branch, the head's own and a side branch's left out, read in one git start" "$RBV|tag v2 on main|1" "$(rb)"
expect_eq "RB-2 a git without the ahead-behind atom walks each tag and finds the same base" "$RBV|tag v2 on main|yes" \
  "$(rb old | awk -F'|' '{ print $1 "|" $2 "|" ($3 > 3 ? "yes" : $3) }')"

section "USES"
# fails-when: a use line is not logged, or a list drops its uses.
printf 'run/v1|ev=approval|key=standing.1|by=Dana|scope=approval:deploy-*|said=deploys are yours|at=2026-11-02T00:09:00Z\n' >> "$AD/run.log"
seal_fixture "$AP" "$AD/run.log"
ao $((T0 + 700)) owed_open approve:deploy-web "t" "poker: r"
SU="$(bash -c '. "$1/roots.sh"; . "$1/owed.sh"; . "$1/reader.sh"; eval "$(sed -n "/^sitrep_standing()/,/^}/p" "$2")"; sitrep_standing "$3"' _ \
  "${READER%/reader.sh}/lib" "$BIONIC_HOOKS_DIR/poker/sitrep.sh" "$AP")"
UD="$(sed -n 's/.*|key=deploy-web|by=standing.1|.*|at=\(.\{10\}\).*/\1/p' "$AD/run.log")"
expect_regex "U1 the answered ask leaves one use line naming the approval, its words and a date" '^1[|]20[0-9-]{8}$' \
  "$(/usr/bin/grep -c '|ev=approval|key=deploy-web|by=standing.1|said=deploys are yours|at=' "$AD/run.log")|$UD"
expect_eq "U2 the list is the approval, then its use with its date" "standing: standing.1 approval:deploy-* — deploys are yours|  standing.1 covered deploy-web · $UD" \
  "$(printf '%s\n' "$SU" | paste -sd'|' -)"
expect_contains "U3 the release card prints both lines" "standing.1 covered deploy-web" \
  "$(printf 'title\tP\t1\tMon\tabc12345\t1\t1\n%s\n' "$(printf '%s\n' "$SU" | sed 's/^/standing\t/')" | bash "${READER%/*}/card.sh" release)"

section "CEILING"
# fails-when: the tick starts more programs than this row left it starting.
expect_eq "C1 tick: at most 559 programs start on the 100-row copy, the count reached (685 at 4e17b862a)" "within" \
  "$(awk -v n="${TS:-x}" 'BEGIN { print (n ~ /^[0-9]+$/ && n <= 559) ? "within" : "starts=" n }')"
# fails-when: the release card starts more programs than this row left it starting.
expect_eq "C2 card: at most 758 programs start on the 100-row copy, the count reached (986 at 4e17b862a)" "within" \
  "$(awk -v n="${CS:-x}" 'BEGIN { print (n ~ /^[0-9]+$/ && n <= 758) ? "within" : "starts=" n }')"
# fails-when: the checked advance starts more programs than the count reached.
expect_eq "C3 check: at most 145 programs start on the 100-row copy, the count reached (210 at 4e17b862a)" "within" \
  "$(awk -v n="${KS:-x}" 'BEGIN { print (n ~ /^[0-9]+$/ && n <= 145) ? "within" : "starts=" n }')"
# fails-when: resume or the situation report starts more programs than this row left it starting.
for c in "C4 resume 686 752" "C5 sitrep 440 477"; do
  set -- $c; n="SPN_$2"
  expect_eq "$1 $2: at most $3 programs start on the 100-row copy, the count reached ($4 at d4fc46430)" "within" \
    "$(awk -v n="${!n:-x}" -v c="$3" 'BEGIN { print (n ~ /^[0-9]+$/ && n <= c + 0) ? "within" : "starts=" n }')"
done

finish
