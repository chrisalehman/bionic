#!/bin/bash
# tests/reader.test.sh — payload/scripts/reader.sh: `reader <plan> <question>` folds a run's log and answers one question.

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
READER="${BIONIC_SCRIPTS_DIR}/payload/scripts/reader.sh"
pr_lib() { ( . "${READER%/*}/lib/$1" && "${@:2}" ); }  # <library> <function> [<arg>...] -> it, sourced in a subshell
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

# fails-when: a decision writer skips the log.
W=ledgerone; plan ledgerone < /dev/null
dk() { ( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/proof.sh" && "$@" ); }; DK="$D/plans/epic-x/ledgerone.plan.md"
dk proof_decision_event "$DK" d=D4 verb=ruled said=1 by="$GIT_AUTHOR_NAME" "title=the fourth"; dk proof_decision_event "$DK" d=D4 verb=put by=orchestrator "title=the fourth"
expect_eq "a decision ruled and put again by its writer: the ledger answers each round, numbered in order, and the log is the record's one file" \
  "Δ0/ruled Δ1/put |run.log" "$(ask ledger D4 | sed -n 's/.*|entry=\([^|]*\)|.*|verb=\([a-z]*\)|.*/\1\/\2/p' | tr '\n' ' ')|$(ls "$D/record/ledgerone")"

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

section "WAIVER-AGAIN"
# fails-when: a waiver given again in the same words stays at its old place, before the failure it answers.
W=waived; plan waived <<EOF
run/v1|ev=proof|kind=review|head=$H|question=structure|reader=r|result=fail|scope=piece|evidence=record/waived/a.md|at=2026-11-01T00:00:01Z
run/v1|ev=waiver|question=structure|head=$H|by=me|said=w|at=2026-11-01T00:00:02Z
run/v1|ev=waiver|ac=AC-1|head=$H|by=me|said=w|at=2026-11-01T00:00:03Z
run/v1|ev=proof|kind=review|head=$G|question=structure|reader=r|result=fail|scope=piece|evidence=record/waived/b.md|at=2026-11-01T00:00:04Z
EOF
wa_chain() { ask reviews | awk -F'|' '{ v = "waiver"; for (i = 2; i <= NF; i++) if ($i ~ /^evidence=/) v = $i; print v }' | sed 's/.*[/]//' | tr '\n' ' '
  pr_lib proof.sh proof_waived "$D/plans/epic-x/waived.plan.md" | awk 'END { print NR }'; }
WA_1="$(wa_chain)"
printf 'run/v1|ev=waiver|%s|head=%s|by=me|said=w|at=2026-11-01T00:00:05Z\n' question=structure "$H" ac=AC-1 "$H" >> "$(rl waived)"
expect_eq "WA-1 AC-1.2 a waiver, a failure, and the waiver again in the same words: it folds after the failure, and both records read waived where none did" \
  "a.md waiver b.md 0|a.md b.md waiver 2" "$WA_1|$(wa_chain)"
expect_eq "WA-2 …a criterion's waiver moves too, and is one fact" "AC-1 last 1" \
  "$(pr_lib reader.sh reader_facts "$D/plans/epic-x/waived.plan.md" | awk '/[|]ev=waiver[|]/ && /AC-1/ { n++; l = NR } END { print "AC-1", (l == NR ? "last" : l "/" NR), n }')"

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
  "debts|concept/id/ref|rc=0 d1" "stop|-|rc=0 room=3,session=s1,state=free,at=${t}:21Z,order=given,asks=3,ready="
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
every() { pr_lib plan-read.sh plan_read_header "$D/plans/epic-x/cr.plan.md" "$@" | tr '\n' '|'; }
expect_eq "a repeated key answers its first line, and with all every line of it in the header, the body not read" \
  "goals=a · one (x)||goals=a · one (x)|goals=b · two (y)|" "$(every goals)|$(every goals all)"
headed() { printf -- "$1" > "$D/plans/epic-x/hd.plan.md"; pr_lib plan-read.sh plan_read_headed "$D/plans/epic-x/hd.plan.md"; echo "$?"; }
expect_eq "a page opens with a header when its first line is the fence, keyless, CRLF or CR-only alike" "0 0 0 0" \
  "$(headed '---\n---\n') $(headed '---\nrigor: double\n---\n') $(headed '---\r\n---\r\n') $(headed '---\rbody\r')"
expect_eq "…and has none when its first line is anything else, the page empty, or no page there" "1 1 1 1 2" \
  "$(headed '# A page\n') $(headed '\n---\nrigor: double\n---\n') $(headed ' ---\n---\n') $(headed '') $(pr_lib plan-read.sh plan_read_headed "$D/plans/epic-x/none.plan.md"; echo "$?")"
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
| REQ-1 | a suite | AC-1.1 | unit | \`bash tests/x.test.sh\` new § ONE | it reds |
| REQ-1 | a suite | AC-1.2 | live | \`bash tests/y.test.sh\` new § TWO | it reds |
EOF
}
words_wall() {
  bash -c 'L="$1"; shift; . "$L/root.sh" && . "$L/run.sh" && . "$L/units.sh" && . "$L/walls.sh" >/dev/null 2>&1 || exit 9
    PLAN="$1"; RIGOR="$(plan_frontmatter_get "$1" rigor)"; shift; "$@"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$@"
}
# fw_first <plan> -> the first criterion the one check (lib/units.sh `units_runnable`), which the commit check asks, names
# for an empty Fails when cell.
fw_first() { pr_lib units.sh units_runnable "$1" criteria | awk -F': ' 'index($0, "Fails when cell is empty") { print $1; exit }'; }
words() {
  local p="$D/plans/epic-x/$1.plan.md"
  printf 'criterion %s\n' "$(W=$1 flat criterion AC-1.1)" "$(W=$1 flat criterion AC-1.2)"
  printf 'tiers %s\n' "$(pr_lib reader.sh reader_cells "$p" | awk -F'\037' '{ printf "%s:%s ", $1, $4 }')"
  printf 'fails-when %s\n' "$(fw_first "$p")"
  printf 'sums %s\n' "$(pr_lib plan-read.sh plan_read_criterion_sums "$p" test | tr '\t\n' ':;')"
  printf 'close %s\n' "$(words_wall "$p" matrix_close_rows "$p" | paste -sd' ' -)"
}
words_card() {  # <dir> -> the Step 2 parse's test rows of its spec, then rc=
  local o rc
  o="$(bash -c '. "$1/run.sh" && . "$1/plan-read.sh" && plan_read_doc step2 "$2" && printf "%s\n" "${PLAN_DOC_EROW[@]}"' _ "${READER%/*}/lib" "$1/wave-98-words.spec.md" 2>&1)"; rc=$?
  printf '%s\nrc=%s\n' "$o" "$rc"
}
words_plan words-new 'Test design' 'Test type' Test
words_plan words-old 'Eval design' 'Eval type' Eval
WS="$(mktemp -d)"; words_spec "$WS/new" 'Test design' 'Test type' Test; words_spec "$WS/old" 'Eval design' 'Eval type' Eval
WORDS_NEW="$(words words-new)"; WORDS_OLD="$(words words-old)"
word() { printf '%s\n' "$2" | sed -n "s/^$1 //p" | paste -sd'|' -; }

section "NEW-WORDS"
# fails-when: a Test design plan reads as no criteria, an empty type, no rows for a wall, or a refused Step 2 parse.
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
expect_eq "NW-6 the Step 2 parse reads a spec headed Test design, its two criteria counted, one unit and one live" "rc=0|1" \
  "$(printf '%s\n' "$WC_NEW" | tail -1)|$(printf '%s\n' "$WC_NEW" | awk -F'\t' '$1 == "REQ-1" && $3 == "0/2" && $4 == "unit 1 · live 1" { n++ } END { print n + 0 }')"

section "OLD-WORDS"
# fails-when: the same plan under the old heading answers otherwise, gives a wall no rows, or the parse refuses it.
expect_eq "OW-1 the old plan's criterion reads its type and its test under the same keys" "test-type=unit|test=\`tests/x.test.sh §ONE\`" \
  "$(W=words-old ask criterion AC-1.1 | /usr/bin/grep -e '^test-type=' -e '^test=' | paste -sd'|' -)"
expect_eq "OW-2 each reader answers the old plan as it answers the new: the reader, its tiers, the fails-when wall, the sums, the close's row" \
  "$WORDS_NEW" "$WORDS_OLD"
expect_eq "OW-3 the Step 2 parse reads the old spec as it reads the new" "$WC_NEW" "$(words_card "$WS/old")"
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
ip_list() { pr_lib reader.sh reader_cells "$D/plans/epic-x/$1.plan.md" | cut -d$'\037' -f1,8 | tr '\037\n' ': '; }
expect_eq "IP-1 a plan with no criteria table answers a criterion with the row of the spec its header names" \
  "requirement=REQ-1 approach=a suite criterion=AC-1.2 test-type=hermetic test=\`tests/x.test.sh §TWO\` fails-when=it reds" \
  "$(W=inplace flat criterion AC-1.2)"
expect_eq "IP-2 every criterion of the spec is the plan's, in the spec's order, with its requirement" \
  "AC-1.1:REQ-1 AC-1.2:REQ-1 AC-1.3:REQ-1 " "$(ip_list inplace)"
expect_eq "IP-3 a criterion's task is each row whose serves cell names it; a requirement there names no criterion" \
  "AC-1.1	T2;AC-1.2	T1,T2;" "$(pr_lib reader.sh plan_read_criterion_task "$D/plans/epic-x/inplace.plan.md" | tr '\n' ';')"
expect_eq "IP-4 a plan that holds its own table is read from it, its Task cell answering, though its header names a spec" \
  "AC-9.1:REQ-9 |AC-9.1	T1" "$(ip_list inplace-own)|$(pr_lib reader.sh plan_read_criterion_task "$D/plans/epic-x/inplace-own.plan.md")"
pr_lib reader.sh reader_cells "$D/plans/epic-x/inplace-none.plan.md" >/dev/null; IP_NONE=$?
expect_eq "IP-5 a plan whose spec is not there names no criterion, beside IP-2's three over the same reader" "1|" \
  "$IP_NONE|$(ip_list inplace-none)"

section "TWO-CRITERIA"
# fails-when: a Criterion cell naming two criteria is read as one name, so either criterion reads as having no test on
# the plan's card, at the commit check, in the stale check's sums, in its task, or among the close's rows.
mkdir -p "$D/record/two"
cat > "$D/plans/epic-x/two.plan.md" <<'EOF'
---
canonical_sdlc_version: 15
rigor: double
scale: wave
fix-forecast: 1
---

## Goal

Two criteria in one cell.

## Tasks

| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
| T1 | 4 | build | The build. One script is written. | — | 30 | REQ-1 | a.sh | — |
| T9 | 9 | close | The close. The run is closed. | — | 10 | REQ-2 | — | — |

## Test design

| Requirement | Approach | Criterion | Test type | Test | Fails when | Task |
|---|---|---|---|---|---|---|
| REQ-1 | a suite | AC-1.1, AC-1.2 | unit | `tests/x.test.sh §ONE` | it reds | T1 |
| REQ-2 | the close | AC-2.1,AC-2.2 | live | `bash payload/hooks/session-poker.sh landing-report --hand-holds` at the close | — | 9 |
EOF
printf 'run/v1|ev=proof|kind=eval|head=%s|ac=AC-1.2|rc=0|at=2026-11-01T00:00:01Z\n' "$H" > "$(rl two)"
TP="$D/plans/epic-x/two.plan.md"
expect_eq "TC-1 AC-11.1 each criterion of a shared cell is its own, in the cell's order, with the row's tier and requirement" \
  "AC-1.1:pending:T1:REQ-1 AC-1.2:discharged:T1:REQ-1 AC-2.1:pending:T3:REQ-2 AC-2.2:pending:T3:REQ-2 " \
  "$(pr_lib reader.sh reader_cells "$TP" | cut -d$'\037' -f1,2,4,8 | tr '\037\n' ': ')"
TC_PAIR="$(W=two ask criterion 'AC-1.1, AC-1.2' >/dev/null; echo "$?")"
expect_eq "TC-2 AC-11.1 a criterion of a shared cell answers its row under its own id, and the pair is no name" \
  "requirement=REQ-1 approach=a suite criterion=AC-1.2 test-type=unit test=\`tests/x.test.sh §ONE\` fails-when=it reds task=T1|1" \
  "$(W=two flat criterion AC-1.2)|$TC_PAIR"
expect_eq "TC-3 AC-11.1 a proof naming one criterion of the cell discharges that one alone" \
  "state=pending|state=discharged by=proof" "$(W=two flat cell AC-1.1)|$(W=two flat cell AC-1.2)"
expect_eq "TC-4 AC-11.1 the stale check sums each criterion of a shared cell and reads its Test cell" \
  "AC-1.1 AC-1.2 AC-2.1 AC-2.2|\`tests/x.test.sh §ONE\`" \
  "$(pr_lib plan-read.sh plan_read_criterion_sums "$TP" test | cut -f1 | paste -sd' ' -)|$(pr_lib plan-read.sh plan_read_criterion_sums "$TP" test | awk -F'\t' '$1 == "AC-1.2" { print $3 }')"
expect_eq "TC-5 AC-11.1 each criterion of a shared cell takes the row's Task cell" "AC-1.1	T1;AC-1.2	T1;AC-2.1	9;AC-2.2	9;" \
  "$(pr_lib reader.sh plan_read_criterion_task "$TP" | tr '\n' ';')"
expect_eq "TC-6 AC-11.1 the commit check's fails-when wall names the first criterion of a shared cell with none" "AC-2.1" \
  "$(fw_first "$TP")"
expect_eq "TC-7 AC-11.1 the close's rows are both criteria of a shared cell owed at 9 on the close measure" "AC-2.1 AC-2.2" \
  "$(words_wall "$TP" matrix_close_rows "$TP" | paste -sd' ' -)"
# The put refuses a criterion with no Fails when, so its facts are read with the close's cell filled.
TCC="$D/plans/epic-x/twocard.plan.md"; sed -e 's/| — | 9 |$/| the report is wrong | 9 |/' "$TP" > "$TCC"; mkdir -p "$(dirname "$(rl twocard)")"; cp "$(rl two)" "$(rl twocard)"
TC_CARD="$(BIONIC_GATE_DIR="$D/gate" bash "$READER" "$TCC" facts step3 2>&1)"; TC_RC=$?
expect_eq "TC-8 AC-11.1 the plan's facts count four criteria in two rows" "0|matrix rows: 4" \
  "$TC_RC|$(printf '%s\n' "$TC_CARD" | /usr/bin/grep '^matrix rows: ')"
# A run past its design whose cell carries words beside its id reads that cell whole, as one name, comma and all:
# only the Step 2 put refuses such a cell, and a run already past it neither loses the row nor stops.
sed -e 's/| AC-1.1, AC-1.2 |/| AC-1.1 the first, read whole |/' "$TP" > "$D/plans/epic-x/label.plan.md"; : > "$(rl label)"
TL="$D/plans/epic-x/label.plan.md"
expect_eq "TC-9 a labelled cell past the design is still one criterion under its whole text, beside the shared cell split" \
  "AC-1.1 the first, read whole|AC-2.1|AC-2.2|AC-1.1 the first, read whole	T1" \
  "$(pr_lib reader.sh reader_cells "$TL" | cut -d$'\037' -f1 | paste -sd'|' -)|$(pr_lib reader.sh plan_read_criterion_task "$TL" | head -1)"
expect_eq "TC-10 …its row answers under that whole text, and the stale check's sums leave it out as before, keeping the split pair" \
  "criterion=AC-1.1 the first, read whole|AC-2.1 AC-2.2" \
  "$(W=label ask criterion 'AC-1.1 the first, read whole' | /usr/bin/grep '^criterion=')|$(pr_lib plan-read.sh plan_read_criterion_sums "$TL" | cut -f1 | paste -sd' ' -)"

section "CELL"
# This section's docs stand in a repository of their own: CH a commit, CG an empty one past it, which any review of CH covers.
CR="$(cd "$(mktemp -d)" && pwd -P)"; cr_git() { git -C "$CR" "$@"; }
cr_git init -q; cr_git commit -q --allow-empty -m H; CH="$(cr_git rev-parse HEAD)"; cr_git commit -q --allow-empty -m G; CG="$(cr_git rev-parse HEAD)"
W=new; cat > "$(rl new)" <<EOF
run/v1|ev=proof|kind=eval|head=$H|ac=AC-7.1|rc=0|at=2026-11-01T00:00:01Z
run/v1|ev=cancel|of=proof|kind=eval|head=$H|ac=AC-7.1|at=2026-11-01T00:00:02Z
run/v1|ev=finding|ref=AC-7.1|severity=S2|at=2026-11-01T00:00:03Z
run/v1|ev=approval|key=AC-7.2|by=me|at=2026-11-01T00:00:04Z
run/v1|ev=proof|kind=eval|head=$H|ac=AC-7.4|rc=0|evidence=record/new/e4.md|at=2026-11-01T00:00:05Z
run/v1|ev=proof|kind=eval|head=$H|ac=AC-7.3|rc=1|at=2026-11-01T00:00:06Z
run/v1|ev=waiver|ac=AC-7.5|head=$H|by=me|why=w|at=2026-11-01T00:00:07Z
run/v1|ev=proof|kind=eval|head=$H|ac=AC-9.9|rc=0|at=2026-11-01T00:00:08Z
run/v1|ev=proof|kind=review|question=evidence|head=$CH|result=pass|evidence=record/new/a.md|at=2026-11-01T00:00:09Z
run/v1|ev=proof|kind=review|question=evidence|head=$CG|result=fail|evidence=record/new/b.md|at=2026-11-01T00:00:10Z
EOF
CELL_D="$D"; mkdir -p "$CR/docs/plans/epic-x" "$CR/docs/record/new"
awk '{ print } /^rigor:/ { print "working-branch: wave/cell" }' "$D/plans/epic-x/new.plan.md" > "$CR/docs/plans/epic-x/new.plan.md"
cp "$(rl new)" "$CR/docs/record/new/run.log"; D="$CR/docs"
cells() { local c; for c in 1 2 3 4 5; do printf '%s; ' "$(flat cell "AC-7.$c")"; done; }
expect_eq "discharged only with a standing proof or waiver naming the criterion; an approval alone leaves it pending" \
  "state=pending; state=pending; state=pending; state=discharged by=proof; state=discharged by=waiver; " "$(cells)"
# every [<commit>] -> each criterion's cells with the working branch at <commit>, or naming no commit
every() {
  if [ -n "${1:-}" ]; then cr_git update-ref refs/heads/wave/cell "$1"; else cr_git update-ref -d refs/heads/wave/cell; fi
  pr_lib reader.sh reader_cells "$D/plans/epic-x/$W.plan.md" | tr '\037\n' ',;'
}
expect_eq "at 15 every criterion in one fold: its state, its tier by its test type, its proof's evidence, the evidence review at the working branch, named by no caller (failed, a finding; no commit, none), its approval" \
  "AC-7.1,pending,,T1,,CONFIRMED,,REQ-7;AC-7.2,pending,,T1,,CONFIRMED,me 2026-11-01 AC-7.2,REQ-7;AC-7.3,pending,,T1,,CONFIRMED,,REQ-7;AC-7.4,discharged,proof,T1,record/new/e4.md,CONFIRMED,,REQ-7;AC-7.5,discharged,waiver,T1,,CONFIRMED,,REQ-7;|REFUTED|" "$(every "$CH")|$(every "$CG" | cut -d, -f6)|$(every | cut -d, -f6)"
W=conf; plan conf <<< "run/v1|ev=proof|kind=eval|head=$H|ac=AC-7.4|rc=0|evidence=record/conf/e4.md|at=2026-11-01T00:00:05Z
run/v1|ev=approval|key=AC-7.4|by=me|said=saw it hold|at=2026-11-01T00:00:06Z
run/v1|ev=waiver|ac=AC-7.5|head=$H|by=me|why=w|evidence=record/conf/w5.md|at=2026-11-01T00:00:07Z
run/v1|ev=approval|key=AC-7.5|by=me|at=2026-11-01T00:00:08Z
run/v1|ev=approval|key=AC-7.2|by=me|at=2026-11-01T00:00:09Z"
cp "$D/plans/epic-x/new.plan.md" "$D/plans/epic-x/conf.plan.md"
conf() { every | tr ';' '\n' | awk -F, '$1 ~ /^AC-7\.[245]$/ { printf "%s=%s:%s:%s ", $1, $3, $5, $7 }'; }
expect_eq "at 15 an approval after the proof or the waiver confirms the criterion and leaves its discharge and evidence; alone it confirms and discharges nothing" \
  "AC-7.2=::me 2026-11-01 AC-7.2 AC-7.4=proof:record/conf/e4.md:me 2026-11-01 saw it hold AC-7.5=waiver:record/conf/w5.md:me 2026-11-01 AC-7.5 |state=discharged by=proof" \
  "$(conf)|$(flat cell AC-7.4)"
W=fwd; plan fwd <<< "run/v1|ev=proof|kind=review|question=evidence|head=$CG|result=fail|evidence=record/fwd/b.md|at=2026-11-01T00:00:10Z
run/v1|ev=proof|ac=AC-7.1|evidence=record/fwd/e1.log|auditor=CONFIRMED|at="
cp "$D/plans/epic-x/new.plan.md" "$D/plans/epic-x/fwd.plan.md"
( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/proof.sh" && proof_event "$D/plans/epic-x/fwd.plan.md" kind=eval "head=$H" ac=AC-7.4 evidence=record/fwd/e4.log auditor=CONFIRMED )
expect_eq "the proof appended at 15 is stamped with its instant" 1 "$(grep -c '^run/v1|ev=proof|kind=eval|.*|ac=AC-7.4|.*|auditor=CONFIRMED|at=20[0-9-]*T' "$(rl fwd)")"
fwd() { every "$@" | tr ';' '\n' | awk -F, '$1 == "AC-7.1" || $1 == "AC-7.4" { printf "%s=%s:%s ", $1, $3, $6 }'; }
expect_eq "at 15 a criterion takes the verdict the act carried on its proof, at any head; one named on a proof appended at 15 is the review's at the head" \
  "AC-7.1=proof:CONFIRMED AC-7.4=proof:REFUTED |AC-7.1=proof:CONFIRMED AC-7.4=proof: " "$(fwd "$CG")|$(fwd)"
W=flg; plan flg <<EOF
run/v1|ev=proof|kind=review|question=evidence|head=$CH|result=pass|evidence=record/flg/a.md|at=2026-11-01T00:00:01Z
run/v1|ev=proof|kind=review|question=evidence|head=$CG|result=flag|evidence=record/flg/b.md|at=2026-11-01T00:00:02Z
EOF
cp "$D/plans/epic-x/new.plan.md" "$D/plans/epic-x/flg.plan.md"
expect_eq "an evidence review with no verdict line lends its result to every criterion, a pass CONFIRMED; a flag names none it holds back, so it lends no word, and as the newer it answers" \
  "CONFIRMED|" "$(every "$CH" | cut -d, -f6)|$(every "$CG" | cut -d, -f6)"
W=new; ask cell AC-9.9; expect_status "a criterion the plan lacks has no cell" 1 "$?"
ask cell; expect_status "cell with no criterion is refused" 2 "$?"
D="$CELL_D"; rm -rf "$CR"

section "JOIN"
W=new; expect_eq "a plan with no pointer key reads its log by name" "state=discharged by=proof" "$(flat cell AC-7.4)"
W=ptr; awk '{ print } /^rigor:/ { print "log: record/new/run.log" }' "$D/plans/epic-x/new.plan.md" > "$D/plans/epic-x/ptr.plan.md"
expect_eq "a pointer key in the header is never followed: the proof the pointed-at log holds discharges nothing here" \
  "log=record/new/run.log state=pending" "$(flat header log) $(flat cell AC-7.4)"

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
sect() { pr_lib plan-read.sh plan_read_section "$SP" "$@"; }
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
# A row reading its own id waits on itself, and one reading live:head still writes the settled head.
cat > "$D/plans/epic-x/wr.plan.md" <<'EOF2'
## Tasks

| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
| C1 | 4 | build | t | C1 | 30 | R | src/c.sh | — |
| C2 | 6 | review | t | — | 30 | R | src/d.sh | — |
| C3 | 5 | test | t | C1 | 30 | R | record/C3.md | — |
EOF2
rw() { pr_lib reader.sh plan_read_waits "$D/plans/epic-x/wr.plan.md" | awk -F'\t' '$2 == "row" { printf "%s>%s<%s ", $1, $3, $4 }'; }
expect_eq "each row a wait names, with the waits that name it" "C1>C1<C1 C2>C1<live:head C3>C1<head,C1 C3>C2<head " "$(rw)"
section "HALF"
# fails-when: the reader translates the old homes, or the key sums a home beside the log.
HD="$D/record/half"; mkdir -p "$HD"; HP="$D/plans/epic-x/half.plan.md"; printf '## SDLC State\n\ncurrent: 4\n' > "$HP"
HDL="$(run_log "$HP")"
printf 'line/v1|ev=published|row=T1|commit=c1|kind=queue|by=-|why=-|at=2026-11-01T00:00:01Z\n' > "$HD/beside-a.log"
printf 'owed/v1|key=%s|state=open|sent=-|at=2026-11-01T00:00:0%s|title=t|reply=r\n' decide:D1 2 approve:x 3 > "$HD/beside-b.state"
hev() { pr_lib reader.sh reader_events "$HP"; }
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
expect_eq "the open list: the round open, with its title and prompt" "approve:step2 - t2 D2 · poker: r2" "$(ao "$T0" owed_list | tr '\t' ' ' | paste -sd'|' -)"
expect_eq "the answer reads on its closed round" "no 2026-11-02T00:02:00Z" "$(ao "$T0" owed_answer_of waive:new | cut -f1-2 | tr '\t' ' ')"
expect_eq "the reader gives a round whole, folded once: opened, sent, answered and closed in four events, one line" \
  "run/v1|ev=ask|key=waive:new|state=closed|by=waive|at=2026-11-02T00:04:00Z|opened=2026-11-02T00:01:00Z|sent=2026-11-02T00:03:00Z|round=1|answer=no|answered=2026-11-02T00:02:00Z|event=-" \
  "$(pr_lib reader.sh reader_ask_rounds "$AP" | /usr/bin/grep '|key=waive:new|')"
expect_eq "the library's open list and the reader's open asks agree, an approval with no reply beside the open round" "approve:step2|approve:step2 " \
  "$(ao "$T0" owed_list | cut -f1 | paste -sd' ' -)|$(W=askl; D="$AR/.bionic/docs"; keys asks)"
# fails-when: a round drops the sum it was drawn at, so its readers fold the events again for it.
ao $((T0 + 480)) owed_open --answers approved approve:step1 "t1" "poker: r1" "1234 55"
expect_contains "a round drawn at a sum carries it by name on its line" "|key=approve:step1|state=open|" \
  "$(pr_lib reader.sh reader_ask_rounds "$AP" | /usr/bin/grep -F '|plan_sum=1234 55')"

section "ASK-DOORS"
# fails-when: a passing reading leaves its waiver open; the Stop closes a step ask, which only its answer closes.
. "$(dirname "$0")/lib/bound-marker.sh"; . "$(dirname "$0")/lib/roster-row.sh"; . "$(dirname "$0")/lib/fixed-reading.sh"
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
rec() { printf '# reading\n\nreviewed: %s..%s\nquestion: evidence\nresult: %s\nscope: piece\n\nwhat the reader found\n' "${4:-${RF_B:0:10}}" "$2" "$3" > "$RF_DIR/$1"; }
rec ev-fail.md "$(s57_commit "$RF/.worktrees/01-fixture" lib/a.sh C1)" fail
RF_SUM="$(cksum < "$PF")"
poke "$RF" proof-add review record/wave-01-fixture/ev-fail.md --question evidence --reader w-aud
expect_eq "a registered proof leaves the plan byte for byte as it was and adds one proof event to the run's log" "$RF_SUM|1" \
  "$(cksum < "$PF")|$(/usr/bin/grep -c '^run/v1|ev=proof|kind=review|head=[0-9a-f]*|evidence=record/wave-01-fixture/ev-fail.md|question=evidence|' "$RFL")"
expect_eq "a failing reading registered (exit 0) opens its waiver on the run's list at once" "0|waive:evidence" "$RC|$(reg "$RF" "$PF")"
# A second reading from the failed one's head reads the fixes alone, so the flag reading below is the second full read.
RF_C1="$(git -C "$RF/.worktrees/01-fixture" rev-parse HEAD)"; rec ev-pass.md "$(s57_commit "$RF/.worktrees/01-fixture" lib/a.sh C2)" pass "$RF_C1"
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
  SWEPT="${SWEPT:-}$a:$SB>$(reg "$SR" "$SW") "
done
expect_eq "the Stop closes no step ask, over a plan with no approval or one approved" "0:$SW_KEYS>$SW_KEYS 1:$SW_KEYS>$SW_KEYS " "$SWEPT"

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
printf 'STANDDOWN\tw1\tmet\t0:0:0\n' > "$HR/.bionic/tmp/watch-$SID.owed"
poke "$HR" answer STANDDOWN w1 --why 'kept for a second pass'; HO_RC="$RC"
poke "$HR" extend w1 'more to read'
expect_eq "an amend leaves no hand event; a stand-down's answer and an extension each leave one with the verb's reason (exits)" \
  "0 0 0||extend:more to read|hold:kept for a second pass" \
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
    . "$H/poker/roster.sh"; eval "$(sed -n "/^poker_run_open()/,/^}/p" "$H/session-poker.sh")"
    REPO_REAL="$PWD"; SR_REPORT_ONLY=no; stop_run_gate "$@"' _ "$BIONIC_HOOKS_DIR" "$1" ) >/dev/null 2>&1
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
# fails-when: an amend leaves a hand line, or its grant leaves out what it added or its reason.
H9R="$(make_repo hands9)"; H9P="$(s34_plan "$H9R" 4)"; new_roster "$H9R"
s30_row "$H9R" "$(said "$H9R" w1)"
poke "$H9R" amend w1 --files+ lib/a.sh --reason 'the brief missed a file'; H9A="$RC"
poke "$H9R" amend w1 --files+ lib/b.sh --reason 'the brief missed a file'; H9B="$RC"
H9G="$(/usr/bin/grep '^run/v1|ev=ruling|.*|by=grant|' "$(run_log "$H9P")")"
expect_eq "(h9 meta) both amends exit 0 and the log holds one grant for each, else the amends wrote nothing to read" "0 0 2" "$H9A $H9B $(printf '%s\n' "$H9G" | /usr/bin/grep -c .)"
expect_eq "(h9) the hands read are none: a widening is no hand act" "0" "$(bash "$READER" "$H9P" hands | /usr/bin/grep -c '^run/v1|ev=hand|')"
expect_contains "(h9) each grant names what its amend added and why" "|files=lib/b.sh|by=grant|text=granted: files lib/b.sh; why: the brief missed a file|" "$H9G"

section "STOP-NAME"
# fails-when: a stop by an agent's name ends the detached run of another session's agent of that name.
for n in w-far w-a1; do   # each on the predecessor's roster, and only w-a1 adopted from it
  SN_L="$HR/.bionic/tmp/runs/$n-k.log"; : > "$SN_L"; bash "$TMPROOT/hshim/booked.sh" --run-log "$SN_L" & SN_P="${SN_P:-}$! "
  roster_row_fixture status=identified session="$HPRED" name="$n" run_pid="$!" run_log="$SN_L" >> "$(roster_of "$HR" "$HPRED")"
done
for n in w-far w-a1; do
  poke "$HR" stop-run "$n" --why 'a fixture stop'; SN_O="${SN_O:-}$RC$(for p in $SN_P; do kill -0 "$p" 2>/dev/null && printf u || printf -- -; done) "
done
expect_eq "another session's agent's run is not found by name (exit 2) and goes on; an adopted agent's ends" "2uu 0u- " "$SN_O"
kill $SN_P 2>/dev/null; wait $SN_P 2>/dev/null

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
# hs_plant -> the path of a leftover beside the copy, in 2.8.0's shape, saying step 7
hs_plant() { seal_leftover "$HP" .present "present/v3|0|1" "run/v1|ev=step|n=7|at=2026-10-04T00:01:00Z"; }
hs_stop() { RUN_LOG="$HL" bash -c '. "$1/lib/log.sh" && log_append stop session=s1 turn="$2" current=4 state=ok ceiling= width=4 open=0 free=4 ready= launched= declined= missed=0 idle= room=4' _ "${READER%/*}" "$1"; }
expect_eq "HS0 the place is answered from the run's log, and asking keeps no file beside the copy" "4|0" "$(hs_ask)|$(ls "$HS"/.git/bionic-seal/ | /usr/bin/grep -c 'present\|state\|lists')"
HS_PL="$(/usr/bin/grep -q '|ev=step|n=7|' "$(hs_plant)" && echo planted)"; hs_stop t1
expect_eq "HS1 a leftover beside the copy holding another step is read by no ask: the log's step answers, past a stop event" "planted|4|1" "$HS_PL|$(hs_ask)|$(/usr/bin/grep -c '^run/v1|ev=stop|' "$HL")"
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
  proof_facts_at "$p" || exit 5; cn="$(grep -c "^log reader_events" "$BIONIC_COUNT")"; BIONIC_COUNT=""; m2="$_PROOF_FACTS_KEY"; IFS= read -r k2 < "$f.hot"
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
expect_eq "IX-2 the held facts have their index beside them, led by the key of the log they were taken from" "same" "$(ix 3)"
expect_eq "IX-3 a fold loaded under its index's key is answered from the index, not by a walk of its facts" "n=7|at=x//|planted|" "$(ix 4)"
expect_eq "IX-4 a text equal to the hold's facts file is answered from that file's index" "n=7" "$(ix 5)"
expect_eq "IX-4b …and a text that differs from it by a line is walked: the fold's own step" "n=4" "$(ix 6)"
expect_eq "IX-5 an index under another key is not believed: the facts are walked" "n=4|at=2026-10-04T00:00:04Z//|step3|release|" "$(ix 7)"
expect_eq "IX-5b …nor one cut short of its last line, as one read while it is written is: the facts are walked" "n=4|at=2026-10-04T00:00:04Z//|step3|release|" "$(ix 13)"
expect_eq "IX-6 an own append drops the hold: the facts and index under a new key, from one read of the whole log" "same 1" "$(ix 8)"
expect_eq "IX-6b …and the step it appended is the one answered" "n=5" "$(ix 9)"
expect_match "IX-7 a pending step is laid over the fold as an overlay of its own" "out-*" "$(ix 10)"
expect_eq "IX-7b …with an index beside it under the fold's key" "same" "$(ix 11)"
expect_eq "IX-7c …and the pending step is the one answered" "n=6" "$(ix 12)"

# fails-when: a kept fold tells a list item from a state record otherwise than its lists part; a command reads the log more
# than once, or keeps a file beside the copy but the keys file.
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
FLS="$(TMPDIR="$FLT" bash -c '. "$1/lib/proof.sh" && _proof_reader_load || exit 9
  printf "%s\n" step landed asks hands debts ledger findings verdicts sessions order statuses reviews instructions pr judge handoff > "$TMPDIR/q"
  export BIONIC_COUNT="$TMPDIR/c"; : > "$BIONIC_COUNT"; proof_hold_begin || exit 6
  _proof_facts "$2" > "$TMPDIR/nf" || exit 5; nh="$(cat "$_PROOF_HELD_FOLD.hot")"; nkey="$_PROOF_FACTS_KEY"
  ns="$(reader_kept "$2" state)" && nl="$(reader_kept "$2" lists)" || exit 4
  nk="$(reader_kept_read "$2" both "_pl { n++ } END { print n + 0 }")"
  while read -r q; do printf "%s\n" "$(bash "$4" "$2" "$q" 2>&1; echo "rc=$?")"; done < "$TMPDIR/q" > "$TMPDIR/nq"
  ( reader_kept "$2" state >/dev/null; reader_ask_rounds "$2" >/dev/null ); proof_hold_end
  printf "%s\n" "2=$([ -n "$nkey" ] && [ "${nh%%$'"'\n'"'*}" = "$nkey" ] && [ "${nh##*$'"'\n'"'}" = hot/v1 ] && echo same)" "4=$nk/$(printf "%s\n" "$nl" | grep -c "^[a-z]")" \
    "5=$(grep -c "^run/v1|" "$TMPDIR/nq") $(grep -c "^rc=" "$TMPDIR/nq") $(grep -c "^rc=2$" "$TMPDIR/nq")" "6=$(grep -c "^log reader_events" "$BIONIC_COUNT")" \
    "7=$(ls "$3" | grep -v -c "[.]\(log\|keys\|copy\)$")" "9=$(cat "$3"/*.keys 2>/dev/null | tr "\n" " ")" "8=$(grep -c . "$TMPDIR/nf") $(printf "%s\n" "$ns" | grep -c .)"' \
  _ "${READER%/*}" "$FP" "$FL/.git/bionic-seal" "$READER" 2>&1)"
fls() { printf '%s\n' "$FLS" | sed -n "s/^${1}=//p"; }
expect_eq "FL-0 meta: the hold's fold of the planted log holds facts and state" "1 1" "$(fls 8 | awk '{ print ($1 > 30) " " ($2 > 20) }')"
expect_eq "FL-2 the hold's index is led by the facts' key and closed by its mark" "same" "$(fls 2)"
expect_eq "FL-3b read through the door, a list item is told from a state record" "$(fls 4 | cut -d/ -f2)/$(fls 4 | cut -d/ -f2)" "$(fls 4)"
FLC="$(bash -c '. "$1/lib/proof.sh" && _proof_reader_load || exit 9; p="{ print }"; w="$(reader_kept_read "$2" both "$p")" && s="$(reader_events "$2" | reader_kept_read - both "$p")" \
  && c="$(reader_events "$2" | head -20 | reader_kept_read - both "$p")" || exit 8; printf "%s|%s|%s" "$(printf "%s\n" "$w" | grep -c .)" "$([ "$w" = "$s" ] && echo same)" "$([ -n "$c" ] && [ "$c" != "$w" ] && echo cut)"' _ "${READER%/*}" "$FP" 2>&1)"
expect_eq "FL-3c a source of - folds the lines on stdin: the log's lines answer as the plan does, the first twenty as a cut" "1|same|cut" "$(printf '%s' "$FLC" | awk -F'|' '{ print ($1 > 20) "|" $2 "|" $3 }')"
expect_eq "FL-4 each reader question answers from the hold: step, landed, asks, hands, debts, ledger, findings, verdicts, sessions, order, statuses, reviews, instructions, pr, judge, handoff" "1 16 0" "$(fls 5 | awk '{ print ($1 > 10), $2, $3 }')"
expect_eq "FL-5 one held command reads the log once, its folds and questions in other processes" "1" "$(fls 6)"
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
  d="$(reader_filter "$4" published state "$p")"; printf "6=%s|%s\n" "$?" "$d"; d="$(reader_filter "$2" "" state "$p" 2>&1)"; printf "7=%s|%s\n" "$?" "$d"' _ "${READER%/*}" "$FTP" "$FTR" "$FTL" 2>&1)"
fth() { printf '%s\n' "$FTH" | sed -n "s/^${1}=//p"; }
expect_eq "FT-3 a filter outside a hold reads the log once an ask, and answers each landing in the log's order" "T3,T4 2" "$(fth 1)"
expect_eq "FT-3b …the plan and its record's log answer alike" "same" "$(fth 2)"
expect_eq "FT-4 in a held command a filter reads the hold's copy: the same answer, no read of the log, nothing kept" "T3,T4 0 0 2" "$(fth 3)"
expect_eq "FT-4b …and once the command has made the whole kept fold, the filter reads that fold: the same answer, no line read" "T3,T4 1 0" "$(fth 9)"
expect_eq "FT-5 a kept read of the log at its home's path, which joins to no plan, is unread: exit 2 and nothing" "2|" "$(fth 4)"
expect_eq "FT-5b …so is the kept fold's records" "2|" "$(fth 5)"
expect_eq "FT-5c …and the filter's" "2|" "$(fth 6)"
expect_eq "FT-6 a filter naming no event is refused" "2|reader: filter takes events as a comma list" "$(fth 7)"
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
fl_cells() {  # <commit> -> each cell with the working branch at <commit>, which is put back after
  local was; was="$(git -C "$RF" rev-parse refs/heads/wave/01-fixture)"; git -C "$RF" update-ref refs/heads/wave/01-fixture "$1"
  bash -c '. "$1/reader.sh" && reader_cells "$2"' _ "$AL" "$PF" | awk -F'\037' '{ printf "%s%s=%s:%s", (n++ ? " " : ""), $1, $2, $6 }'
  git -C "$RF" update-ref refs/heads/wave/01-fixture "$was"
}
expect_eq "FL-2 at the flag review's head each cell is its row's verdict, none REFUTED, and discharges none; at the passing review's head, with no verdict line, the result's" \
  "AC-1.1=discharged:CONFIRMED AC-1.2=pending:CONFIRMED AC-1.3=pending:UNVERIFIABLE|AC-1.1=discharged:CONFIRMED AC-1.2=pending:CONFIRMED AC-1.3=pending:CONFIRMED" "$(fl_cells "$FL_C")|$(fl_cells "$FL_P")"
FL_D="$(s57_commit "$RF/.worktrees/01-fixture" .bionic/docs/record/wave-01-fixture/note.md D1)"
fl_ruled() { bash -c '. "$1/run.sh" && . "$1/units.sh" && . "$1/proof.sh" && . "$1/walls.sh" && matrix_load "$2" && matrix_table_rows |
  while IFS=$'"'"'\037'"'"' read -r a t s e u c w; do matrix_row_ruled "$t" "$s" "$u" "$c" "$w" && echo "ruled $a:$u" || echo "not $a:$u"; done' _ "$AL" "$PF" | paste -sd' ' -; }
expect_eq "FL-3 the gate's matrix at a later head the flag review covers rules the rows its record confirms; the one it leaves unverifiable keeps that word and is not ruled" \
  "ruled AC-1.1:CONFIRMED ruled AC-1.2:CONFIRMED not AC-1.3:UNVERIFIABLE" "$(fl_ruled)"
printf 'result: flag\nauditor-wave: CONFIRMED\nAC-1.1: CONFIRMED — red, then green\nAC-1.2: unverifiable\nAC-1.3: shown\n' > "$RF_DIR/lines.md"
expect_eq "FL-4 a record's AC-x: VERDICT lines are its row verdicts too; the wave's line and a word outside the four are not" "AC-1.1=CONFIRMED AC-1.2=UNVERIFIABLE" \
  "$(bash -c '. "$1" && proof_row_verdicts "$2"' _ "$BIONIC_HOOKS_DIR/poker/proof.sh" "$RF_DIR/lines.md" | tr '\t' '=' | paste -sd' ' -)"
# fu_rec <record> <head> <result> <AC=VERDICT>... -> proof-add's exit, the record registered as an evidence review by w-fu, a
# cause of it naming each criterion it gives REFUTED
printf '%s|questions=evidence\n' "$(roster_row_fixture session="$SID" name=w-fu agent_id=a-w-fu subagent_type=bionic:auditor files="$(printf \
  '.bionic/docs/record/wave-01-fixture/%s,' ev-flag2.md ev-form.md fu-{a,b}-pass-same.md fu-{a,b}-flag-same.md fu-{a,b}-flag-later.md | sed 's/,$//')")" >> "$(roster_of "$RF")"
# Its range starts at the newest evidence reading's head, so it reads the fixes since and is no further full reading.
fu_from() { /usr/bin/grep '^run/v1|ev=proof|kind=review|' "$RFL" | /usr/bin/grep '|question=evidence|' | sed -n 's/.*|head=\([0-9a-f]*\)|.*/\1/p' | tail -n 1; }
fu_cause() { printf '\ncauses: 1\n'; fr_cause 1 S3 on no "the test of $1 cannot fail"; printf 'sentence: 1 A test cannot fail.\nrefutes: 1 %s\n' "$1"; }  # <criterion>
fu_rec() {
  local r from
  from="$(fu_from)"
  [ -n "$from" ] || printf 'fu_rec %s: no earlier evidence reading in the log\n' "$1" >&2
  rec "$1" "$2" "$3" "$from"; printf '| AC | verdict | why |\n|---|---|---|\n' >> "$RF_DIR/$1"
  for r in "${@:4}"; do printf '| %s | %s | read |\n' "${r%=*}" "${r#*=}"; done >> "$RF_DIR/$1"
  for r in "${@:4}"; do case "$r" in *=REFUTED) fu_cause "${r%=*}" ;; esac; done >> "$RF_DIR/$1"
  poke "$RF" proof-add review "record/wave-01-fixture/$1" --question evidence --reader w-fu; printf '%s' "$RC"
  [ "$RC" = 0 ] || printf 'fu_rec %s: %s\n' "$1" "$OUT" >&2
}
s57_commit "$RF/.worktrees/01-fixture" .bionic/docs/record/wave-01-fixture/note.md D2 >/dev/null
expect_eq "FL-5 after a second flag review, at a later covered head, names one row, the gate's matrix still rules the rows the first confirmed, and the named row takes its newer word" \
  "0|ruled AC-1.1:CONFIRMED ruled AC-1.2:CONFIRMED not AC-1.3:WAIVED" "$(fu_rec ev-flag2.md "$FL_D" flag AC-1.3=WAIVED)|$(fl_ruled)"

section "FOLLOW-UP"
# fails-when: a verdict counts only at the judged head, so a follow-up record's unnamed criteria read its whole result,
# REFUTED, or nothing; a criterion no record names takes a passing record's result; a record a code change left behind counts.
printf '| REQ-1 | fixture | AC-1.4 | hermetic | `tests/a.test.sh` | the fixture is wrong |\n' >> "$PF"; seal_fixture "$PF" "$RFL"
fu_cells() { bash -c '. "$1/run.sh" && . "$1/units.sh" && . "$1/proof.sh" && . "$1/walls.sh" && matrix_load "$2" && printf "%s\n" "$MATRIX_CELLS"' \
  _ "$AL" "$PF" | awk -F'\037' '{ printf "%s%s=%s:%s", (n++ ? " " : ""), $1, $2, $6 }'; }
# fu_case <the follow-up's result> <same | later> -> both records' proof-add exits, then the cells at the follow-up's head or a
# docs commit past it: a first record at a code change, then a follow-up at a docs commit naming two of its three criteria
fu_case() {
  local a d ra rb fx="$RF/.worktrees/01-fixture"
  a="$(s57_commit "$fx" lib/a.sh "FU-$1-$2")"
  ra="$(fu_rec "fu-a-$1-$2.md" "$a" flag AC-1.1=CONFIRMED AC-1.2=UNVERIFIABLE AC-1.3=UNVERIFIABLE)"
  d="$(s57_commit "$fx" .bionic/docs/record/wave-01-fixture/note.md "FU-$1-$2")"
  rb="$(fu_rec "fu-b-$1-$2.md" "$d" "$1" AC-1.1=REFUTED AC-1.2=CONFIRMED)"
  [ "$2" = same ] || s57_commit "$fx" .bionic/docs/record/wave-01-fixture/note.md "FU-$1-$2 later" >/dev/null
  printf '%s%s|%s' "$ra" "$rb" "$(fu_cells)"
}
FU_KEPT="00|AC-1.1=refuted:REFUTED AC-1.2=pending:CONFIRMED AC-1.3=pending:UNVERIFIABLE AC-1.4=pending:"
FU_PASS="$(fu_case pass same)"
expect_eq "FU-1 a passing follow-up naming two criteria changes those two; the third keeps the first record's word, not the pass" "$FU_KEPT" "$FU_PASS"
expect_eq "FU-2 a flagged follow-up read at its own head changes the two it names and leaves the rest as the first record judged them, none REFUTED" \
  "$FU_KEPT" "$(fu_case flag same)"
expect_eq "FU-3 a flagged follow-up read at a later head it covers leaves the rest as the first record judged them, not empty" \
  "$FU_KEPT" "$(fu_case flag later)"
expect_eq "FU-4 a criterion neither record names reads pending with no auditor word, beside one the first record named" \
  "AC-1.3=pending:UNVERIFIABLE AC-1.4=pending:" "$(printf '%s\n' "${FU_PASS#*|}" | tr ' ' '\n' | /usr/bin/grep -E '^AC-1\.[34]=' | paste -sd' ' -)"
s57_commit "$RF/.worktrees/01-fixture" lib/a.sh FU-none >/dev/null
expect_eq "FU-5 at a code change no record covers, an earlier record's verdict counts only where it refutes, and no landing lifts that" \
  "AC-1.1=refuted:REFUTED AC-1.2=pending: AC-1.3=pending: AC-1.4=pending:" "$(fu_cells)"
# A head whose lines all precede the judged head's newest review with no verdict decides no cell, so it is not walked.
SK=(); for x in a b w; do SK+=("$(s57_commit "$RF/.worktrees/01-fixture" .bionic/docs/record/wave-01-fixture/note.md "SK-$x")"); done
printf 'run/v1|ev=proof|kind=%s|head=%s|evidence=%s|question=evidence|result=%s|ac=%s|verdict=%s|at=2026\n' \
  review ${SK[0]} a flag '' '' verdict ${SK[0]} a '' AC-1.3 WAIVED review ${SK[2]} w pass '' '' review ${SK[1]} b flag '' '' verdict ${SK[1]} b '' AC-1.2 UNVERIFIABLE >> "$RFL"; seal_fixture "$PF" "$RFL"
sk_cells() {  # [<sed expression>] -> each of those heads walked, then each cell's auditor word, _reader_covered edited by it
  _SK="${SK[*]}" bash -c '. "$1/run.sh" && . "$1/units.sh" && . "$1/proof.sh" && . "$1/walls.sh" && _proof_reader_load
    [ -z "$2" ] || eval "$(declare -f _reader_covered | sed "$2")"
    eval "_sk_$(declare -f facts_cover)"; facts_cover() { case "$_SK" in *"$2"*) printf "%s " "$2" >&3 ;; esac; _sk_facts_cover "$@"; }
    matrix_load "$3"; cut -d"$4" -f6 <<< "$MATRIX_CELLS" | paste -sd, -' _ "$AL" "${1:-}" "$PF" $'\037' 3>&1
}
expect_eq "SK-1 only the head with a later verdict is walked, deciding its cell" \
  "${SK[1]} REFUTED,UNVERIFIABLE,CONFIRMED,CONFIRMED" "$(sk_cells)"
expect_eq "SK-2 MUTANT every older head skipped loses it" "REFUTED,CONFIRMED,CONFIRMED,CONFIRMED" "$(sk_cells 's/x == h || at.*> s) print/x == h) print/')"

section "REFUTED"
# fails-when: a cell ignores the auditor's word, or a caller must hand the reader the reviewed commits; the count holds a refuted
# criterion as met; a newer proof, a measure's record, a waiver that rules nothing or a landed fix nobody read ends a refutation;
# a reading of an older version does, or one with no code between; a failed review refutes a criterion it does not judge; one
# that confirms it, one that passes the whole or the person's ruling does not; or a newer failed proof changes nothing.
RU="$(cd "$(mktemp -d)" && pwd -P)"; RUD="$RU/.bionic/docs"; RUP="$RUD/plans/epic-x/ref.plan.md"; RUL="$RUD/record/ref/run.log"
mkdir -p "$RUD/plans/epic-x" "$RUD/record/ref" "$RU/tests"; printf 'section "§MET: the reader holds"\n' > "$RU/tests/x.test.sh"
ru_git() { git -C "$RU" "$@"; }
ru_git init -q -b wave/ref; ru_git add tests; ru_git commit -qm base; RU_H="$(ru_git rev-parse HEAD)"
{ printf -- '---\ncanonical_sdlc_version: 15\nrigor: double\nscale: wave\nworking-branch: wave/ref\n---\n\n'
  plan_fixture_head; printf '| T1 | 4 | build | one | — | 30 | REQ-1 | a.sh | — |\n'; plan_fixture_criteria
  printf '| REQ-1 | fixture | AC-1.%s | %s | %s | it reds |\n' 2 unit '`tests/a.test.sh`' 3 human 'their check' 4 unit '`tests/a.test.sh`' \
    5 hermetic '`tests/x.test.sh` § MET → it holds' 6 measure 'the clock'
} > "$RUP"
RU_N=0; ru() { RU_N=$((RU_N + 1)); printf 'run/v1|ev=%s|at=2026-11-01T00:00:%02dZ\n' "$1" "$RU_N" >> "$RUL"; }
ru_run() {  # <name> -> a whole run's green log at the head, and its proof
  printf 'head=%s dirty=0\ncommand: tests/run.sh\n\nGating suites:\n  x.test.sh                ✓ PASS\n──────────\nGating: 1 passed, 0 failed\nrc=0\n' "$RU_H" > "$RUD/record/ref/$1.log"
  ru "proof|kind=regression|head=$RU_H|evidence=record/ref/$1.log|rc=0"
}
ru_lib() { seal_fixture "$RUP" "$RUL"; ( cd "$RU" && bash -c 'for l in run units proof walls plan; do . "$1/$l.sh"; done; _proof_reader_load; eval "$3"' _ "$AL" "$RUP" "$1" ); }
ru_cells() { ru_lib 'reader_cells "$2"' | awk -F'\037' '{ sub(/^AC-1[.]/, "", $1); printf "%s%s=%s:%s", (n++ ? " " : ""), $1, $2, $3 }'; }
for k in 1 2 3; do ru "proof|ac=AC-1.$k|evidence=r/walk.md"; done
ru 'approval|key=AC-1.3|by=me'; ru 'waiver|ac=AC-1.4|by=me'; ru 'proof|ac=AC-1.6|evidence=r/clock.md'; ru_run run-1
expect_eq "RU-0 precondition: before the review each criterion reads discharged, the fifth by the whole run that read its section green" \
  "1=discharged:proof 2=discharged:proof 3=discharged:proof 4=discharged:waiver 5=discharged:proof 6=discharged:proof" "$(ru_cells)"
ru "proof|kind=review|question=evidence|head=$RU_H|result=flag|evidence=r/ev.md"
for k in 1 3 4 5 6; do ru "proof|kind=verdict|ac=AC-1.$k|verdict=REFUTED|head=$RU_H|evidence=r/ev.md"; done
ru_git commit -q --allow-empty -m 'past the review, no code'
expect_eq "RU-1 AC-6.1 a later review's REFUTED reads refuted and by nothing, over a proof, one the person approved and a section read green and a measure's record; the waiver given before it stands" \
  "1=refuted: 2=discharged:proof 3=refuted: 4=discharged:waiver 5=refuted: 6=refuted:" "$(ru_cells)"
ru_n() { grep -c refuted; }
expect_eq "RU-2 AC-6.1 every caller reads it, handing in no commit: the cell question, the gate's matrix, the plan's figures, a held command" "state=refuted|4|4|4" \
  "$(bash "$READER" "$RUP" cell AC-1.1)|$(ru_lib 'matrix_load "$2"; matrix_table_rows' | ru_n)|$(ru_lib '_plan_matrix_acs "$2"' | ru_n)|$(
     ru_lib 'proof_hold_begin; _proof_ask "$2" reader_cells "$2" >/dev/null; _proof_ask "$2" reader_cells "$2"; proof_hold_end' | ru_n)"
ru_count() { ru_lib '. "'"$BIONIC_HOOKS_DIR"'/poker/plan.sh"; run_counts "$2" "$PWD" "'"${1:-}"'" "" ""' | grep -o ' met=.* · calls' | sed 's/^ //; s/ · calls//; s/yours-//g'; }
expect_eq "RU-3 AC-6.1 the run's count leaves the four out, and holds them at an instant before the review" \
  "met=1 waived=1 yours=1 met=0 waived=0|met=4 waived=1 yours=1 met=1 waived=0" "$(ru_count)|$(ru_count 2026-11-01T00:00:07Z)"
RU_ALL="1=refuted: 2=discharged:proof 3=refuted: 4=discharged:waiver 5=refuted: 6=refuted:"
ru 'proof|ac=AC-1.1|evidence=r/walk.md'; ru_run run-2; ru 'proof|ac=AC-1.6|evidence=r/clock.md|result=met'; ru 'waiver|ac=AC-1.3|by=me'
expect_eq "RU-4 no newer proof ends it: one given again, a whole run, a measure's record, a waiver that names nothing it rules" "$RU_ALL" "$(ru_cells)"
# ru_read <head> <record> <result> <criterion>=<verdict>...: an evidence review and its rows
ru_read() { local h="$1" e="$2" v; ru "proof|kind=review|question=evidence|head=$h|result=$3|evidence=$e"; shift 3
  for v; do ru "proof|kind=verdict|ac=AC-1.${v%=*}|verdict=${v#*=}|head=$h|evidence=$e"; done; }
# ru_try <what ru_read takes> -> the cells with that reading added, the log put back after
ru_try() { cp "$RUL" "$RUL.was"; ru_read "$@"; ru_cells; echo; mv "$RUL.was" "$RUL"; }
RU_OLD="$(ru_git rev-parse HEAD~1)"; RU_PAST="$(ru_git rev-parse HEAD)"
expect_eq "RU-10 a second review with no code between ends none, whatever its word, at the version refuted or past it by a record, by a new record or the same one" \
  "12 $RU_ALL" "$(for h in "$RU_H" "$RU_PAST"; do for e in r/again.md r/ev.md; do for k in UNVERIFIABLE WAIVED CONFIRMED; do ru_try "$h" "$e" flag 1=$k 3=$k 5=$k 6=$k; done; done; done | sort | uniq -c | sed 's/^ *//')"
expect_eq "RU-10b …nor one that passes the whole and judges none by name" "$RU_ALL" "$(ru_try "$RU_PAST" r/again.md pass)"
RU_WORD="$(cp "$RUL" "$RUL.was"; ru_read "$RU_PAST" r/again.md flag 6=CONFIRMED; ru_lib 'matrix_unruled "$2" 8' | grep 'AC-1[.][36]' | paste -sd' ' -; mv "$RUL.was" "$RUL")"
expect_eq "RU-10c …and the gate still owes a ruling on the measured one beside it" "AC-1.3 AC-1.6" "$RU_WORD"
expect_eq "RU-11 a failed review that names no criterion refutes none, and the one it does not judge stands after a second review at its version" \
  "$RU_ALL|$RU_ALL" "$(ru_try "$RU_PAST" r/fail.md fail | paste -sd'|' -)|$(cp "$RUL" "$RUL.two"; ru_read "$RU_PAST" r/fail.md fail; ru_try "$RU_PAST" r/again.md flag 1=CONFIRMED; mv "$RUL.two" "$RUL")"
expect_eq "RU-11b …its word is the auditor's alone, so the gate rules neither met" "AC-1.2" \
  "$(cp "$RUL" "$RUL.was"; ru_read "$RU_PAST" r/fail.md fail; ru_lib 'reader_cells "$2"' | awk -F'\037' '$2 == "discharged" && $3 == "proof" && $6 == "REFUTED" { print $1 }'; mv "$RUL.was" "$RUL")"
ru_git commit -q --allow-empty -m 'one more'; ru_read "$(ru_git rev-parse HEAD)" r/ev2.md flag 6=REFUTED
echo two > "$RU/a.sh"; ru_git add a.sh; ru_git commit -qm 'the fix'
expect_eq "RU-6 a landed fix no review has read ends none" "$RU_ALL" "$(ru_cells)"
ru_read "$(ru_git rev-parse HEAD)" r/ev3.md flag 1=CONFIRMED; ru_read "$RU_OLD" r/ev4.md flag 6=CONFIRMED
expect_eq "RU-7 the review of the fix ends the one it confirms, and a review of a version before the refuted one ends none" \
  "${RU_ALL/1=refuted:/1=discharged:proof}" "$(ru_cells)"
expect_eq "RU-7b each that stands is named with the review that refuted it" "AC-1.3 r/ev.md,AC-1.5 r/ev.md,AC-1.6 r/ev2.md" "$(ru_lib 'reader_refuted "$2"' | tr '\t' ' ' | paste -sd, -)"
echo three > "$RU/a.sh"; ru_git add a.sh; ru_git commit -qm 'code past the review of the fix'
ru 'waiver|ac=AC-1.3|by=me|via=r/ev.md#1'
expect_eq "RU-8 code past the review of the fix brings none back, and a waiver naming what it rules ends its own" \
  "1=discharged:proof 2=discharged:proof 3=discharged:waiver 4=discharged:waiver 5=refuted: 6=refuted:" "$(ru_cells)"
expect_eq "RU-8b a criterion the person let ship stays waived when a later review refutes it again" \
  "1=discharged:proof 2=discharged:proof 3=discharged:waiver 4=discharged:waiver 5=refuted: 6=refuted:" "$(ru_try "$(ru_git rev-parse HEAD)" r/late.md flag 3=REFUTED 4=REFUTED)"
ru_read "$(ru_git rev-parse HEAD)" r/ev5.md pass
expect_eq "RU-9 a review that passes the whole ends what stands" \
  "1=discharged:proof 2=discharged:proof 3=discharged:waiver 4=discharged:waiver 5=discharged:proof 6=discharged:proof" "$(ru_cells)"
ru "proof|kind=eval|head=$RU_H|ac=AC-1.2|rc=1"; for k in 4 5; do ru "proof|ac=AC-1.$k|evidence=r/walk.md|result=fail"; done
expect_eq "RU-5 a failed proof newer than another kind's proof, or than a section read green, takes it back, and never the waiver" \
  "2=pending: 4=discharged:waiver 5=pending:" "$(ru_cells | tr ' ' '\n' | grep '^[245]=' | paste -sd' ' -)"

section "CORRECTED"
# fails-when: a correction counts with no word on it, on a confirmation that names another section, or on the one the last
# correction had; an amendment that leaves the criterion's row alone, or one nobody approved, confirms it; the amended
# design's word does not stand over an older correction; or the design's own section, given back, still waits.
printf '| REQ-1 | fixture | AC-1.%s | hermetic | `tests/x.test.sh` § %s | it reds |\n' 7 GONE 8 MET >> "$RUP"
RUS="$RUD/specs/epic-x/ref.spec.md"; mkdir -p "${RUS%/*}"; sed -n '/^## Test design/,$p' "$RUP" > "$RUS"
sed '/^## Test design/,$d; s|^rigor: double|&\nspec: specs/epic-x/ref.spec.md|' "$RUP" > "$RUP.n" && mv "$RUP.n" "$RUP"
pc_amend() { ru "approval|key=step$1|by=me|via=amend|doc=$(cksum < "$2")"; }  # <step> <its document>
pc_put() { ru "place|ac=AC-1.$1|was=tests/x.test.sh § $2|test=tests/x.test.sh § $3|by=orchestrator|why=w"; }  # <n> <was> <test>
pc_said() { ru "proof|kind=verdict|ac=AC-1.7|verdict=CONFIRMED|head=$RU_H|evidence=r/$1.md${2:+|test=tests/x.test.sh § $2}"; }  # <record> [<section>]
pc() {  # <n> -> the criterion's state, and its correction's
  printf '%s:%s' "$(ru_cells | tr ' ' '\n' | sed -n "s/^$1=\([a-z]*\):.*/\1/p")" "$(ru_lib 'reader_places "$2"' | awk -F'\t' -v c="AC-1.$1" '$1 == c { print $4 }')"
}
expect_eq "PC-0 precondition: the design's section that stands is met, the one that does not is owed, and neither is corrected" "pending:|discharged:" "$(pc 7)|$(pc 8)"
pc_put 7 GONE MET; PC_W="$(pc 7)"; pc_said ev6; PC_W="$PC_W|$(pc 7)"; pc_said ev7 ELSE
expect_eq "PC-1 AC-12.3 a correction waits, whatever confirms the criterion and does not name the corrected section" "pending:waiting|pending:waiting|pending:waiting" "$PC_W|$(pc 7)"
pc_said ev8 MET
expect_eq "PC-2 AC-12.3 …and counts once a confirmation names it, the record kept" "discharged:confirmed by r/ev8.md" "$(pc 7)"
pc_put 7 GONE ELSE
expect_eq "PC-3 a newer correction waits for its own" "pending:waiting" "$(pc 7)"
pc_put 7 GONE MET; pc_amend 2 "$RUS"; PC_W="$(pc 7)"
sed 's/§ GONE/§ MET/' "$RUS" > "$RUS.n" && mv "$RUS.n" "$RUS"; pc_amend 3 "$RUP"
expect_eq "PC-4 an amendment that leaves the row alone confirms nothing, nor does the row changed with nobody's word, the plan alone approved since" "pending:waiting|pending:waiting" "$PC_W|$(pc 7)"
pc_amend 2 "$RUS"
expect_eq "PC-5 AC-12.3 the person's approval of the design amended to name it confirms it" "discharged:approved in the design" "$(pc 7)"
pc_put 7 MET ELSE; pc_said ev9 ELSE; PC_W="$(pc 7)"; sed '/AC-1.7/s/§ MET/§ GONE/' "$RUS" > "$RUS.n" && mv "$RUS.n" "$RUS"; PC_W="$PC_W|$(pc 7)"; pc_amend 2 "$RUS"
expect_eq "PC-6 …and stands, once approved, over a correction confirmed before it, which names another" "pending:confirmed by r/ev9.md|pending:confirmed by r/ev9.md|pending:replaced by the design" "$PC_W|$(pc 7)"
pc_put 8 MET ELSE; PC_W="$(pc 8)"; pc_put 8 MET MET
expect_eq "PC-7 the design's own section given back needs nobody's word" "pending:waiting|discharged:replaced by the design" "$PC_W|$(pc 8)"
cat "$RUS" >> "$RUP"; pc_put 7 GONE MET; sed 's/§ GONE/§ MET/' "$RUP" > "$RUP.n" && mv "$RUP.n" "$RUP"; PC_W="$(pc 7)"; pc_amend 3 "$RUP"
expect_eq "PC-8 rows that stand in the plan are confirmed by the plan's own amendment" "pending:waiting|discharged:approved in the design" "$PC_W|$(pc 7)"
rm -rf "$RU"

section "ASKED-FORM"
# fails-when: the verb the auditor's page names does not read a record in the form it shows, or drops a row's verdict.
printf '| REQ-1 | fixture | AC-1.5 | human | their eyes | the fixture is wrong |\n' >> "$PF"; seal_fixture "$PF" "$RFL"
AF="$(sed -n 's/.*table `proof-add \([a-z]*\)` reads, `\([^`]*\)`.*/\1 \2/p' "$BIONIC_SCRIPTS_DIR/payload/context/checks-evidence.md")"
AF_C="$(s57_commit "$RF/.worktrees/01-fixture" lib/a.sh AF)"; rec ev-form.md "$AF_C" flag "$(fu_from)"
{ printf '%s\n|---|---|\n' "${AF#* }"; printf '| AC-1.%s |\n' '1 | CONFIRMED' '2 | REFUTED' '3 | UNVERIFIABLE' '4 | WAIVED' '5 | CONFIRMED'
  printf '\nauditor-wave: CONFIRMED\n'; fu_cause AC-1.2; } >> "$RF_DIR/ev-form.md"
poke "$RF" proof-add "${AF%% *}" record/wave-01-fixture/ev-form.md --question evidence --reader w-fu
expect_eq "AF-1 a record in the page's form registers by the verb it names (exit 0), each verdict counted, the person's unapproved AC-1.5 among them, and AC-1.1 refuted by an earlier cause still" \
  "review | AC | verdict ||0|AC-1.1=refuted:REFUTED AC-1.2=pending:REFUTED AC-1.3=pending:UNVERIFIABLE AC-1.4=pending:WAIVED AC-1.5=pending:CONFIRMED" "$AF|$RC|$(fu_cells)"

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
# An early yes lists each approval with the row waiting on it at that row's sum (lib/owed.sh `owed_waiting`).
printf '\n## Tasks\n\n| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n| T1 | 4 | build | Deploy the web. It ships. | approval:deploy-web | 30 | REQ-1 | web.sh | — |\n' >> "$AP"
UC="$(bash -c '. "$1/roots.sh" && . "$1/owed.sh" && owed_waiting "$2"' _ "${READER%/reader.sh}/lib" "$AP" | awk -F'\t' '$1 == "deploy-web" { print $1 ":" $2 ":" $3 }')"
expect_true "U0 setup: the plan's row waiting on approval:deploy-web is read with its sum" test -n "$UC"
printf 'run/v1|ev=approval|key=standing.1|by='"$GIT_AUTHOR_NAME"'|scope=approval:deploy-web|covers=%s|said=deploys are yours|at=2026-11-02T00:09:00Z\n' "$UC" >> "$ADL"
seal_fixture "$AP" "$ADL"
ao $((T0 + 700)) owed_open approve:deploy-web "t" "poker: r"
SU="$(bash -c '. "$1/roots.sh"; . "$1/owed.sh"; . "$1/reader.sh"; eval "$(sed -n "/^sitrep_standing()/,/^}/p" "$2")"; sitrep_standing "$3"' _ \
  "${READER%/reader.sh}/lib" "$BIONIC_HOOKS_DIR/poker/sitrep.sh" "$AP")"
UD="$(sed -n 's/.*|key=deploy-web|by=standing.1|.*|at=\(.\{10\}\).*/\1/p' "$ADL")"
expect_regex "U1 the answered ask leaves one use line naming the approval, its words and a date" '^1[|]20[0-9-]{8}$' \
  "$(/usr/bin/grep -c '|ev=approval|key=deploy-web|by=standing.1|said=deploys are yours|at=' "$ADL")|$UD"
expect_eq "U2 the list is the approval with its giver and local time, then its use with its date" "standing: standing.1 approval:deploy-web — deploys are yours · $GIT_AUTHOR_NAME $(bash -c '. "$1"; time_local 1793578140 "%Y-%m-%d %-I:%M %p %Z"' _ "${READER%/reader.sh}/lib/time.sh")|  standing.1 covered deploy-web · $UD" \
  "$(printf '%s\n' "$SU" | paste -sd'|' -)"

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
printf 'verdict: met — 19 of 19 under target\n' > "$D/record/gl/met.md"; printf 'verdict: not met — 2 over\n' > "$D/record/gl/notmet.md"
expect_eq "(g3) the verdict reader: missed rc 0, an old result: pass reads reached, an indented or prose line is none rc 1, no file rc 2" \
  "missed rc=0|reached rc=0|rc=1|rc=2" \
  "$(GL_V "$D/record/goal-x.md")|$(GL_V "$D/record/gl/old.md")|$(GL_V "$D/record/gl/none.md")|$(GL_V "$D/record/gl/absent.md")"
expect_eq "(g3b) AC-11.1 a record that says met reads reached, and one that says not met reads missed" \
  "reached rc=0|missed rc=0" "$(GL_V "$D/record/gl/met.md")|$(GL_V "$D/record/gl/notmet.md")"
expect_eq "(g4) the goals read from a record: theme and the record named" "x	record/goal-x.md" \
  "$( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/plan.sh" && plan_goal_records "$D/plans/epic-x/gl.plan.md")"
printf -- '---\ngoals: x · a mixed set (record/goal-x.md, landing-report)\n---\n' > "$D/plans/epic-x/gm.plan.md"
expect_eq "(g4b) a goal its landing-report reader names is not read from a record" "" \
  "$( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/plan.sh" && plan_goal_records "$D/plans/epic-x/gm.plan.md")"

finish
