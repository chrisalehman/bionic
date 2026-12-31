#!/bin/bash
# Tests for hooks/session-poker.sh — shard 5: §CHECK, §ROUNDS, §FRAME, §FRAME-LOOK, §GRANTS, §RECOMMEND, §OPEN-LIST, §NO-ASK, §EARLY-TICK, §PERSON-OWES, §ORDER, §QUIET-LANDING,
# §NOTREADY, §EARLY-CHANGE, §STEP, §TSENTENCE, §TASK-TITLE, §FIX-BORN, §SHARED-NAMES, §APPROVED-BY, §CHECKS-AT-APPROVAL, §ARCHITECTURE, §DESIGN-CHECKED, §DESIGN-CHANGED, §ITEM, §PARTS,
# §START, §START-ROOM, §ONE-FIGURE, §READER-NO-ROOM, §START-BATCH, §START-ASKS-ALL, §PLACE-HELD, §ENDED-NO-ROOM, §GREW, §LIMITS-FIRST, §CLOSER, §FIX-ALL, §WEIGHED, §BY-MISTAKE, §RELEASE-OVER. The suite's design is in tests/session-poker.test.sh's header, the shared builders in tests/session-poker.prelude.sh,
# this shard's setup in tests/session-poker-5.prelude.sh, shared with session-poker-7.test.sh.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/session-poker-5.prelude.sh"
. "$(dirname "$0")/lib/fixed-reading.sh"
CK_LIB="$SP_SCR/lib"
RCK="$(make_repo check)"
printf '.bionic\n' > "$RCK/.gitignore"
mkdir -p "$RCK/tests" "$RCK/lib" "$RCK/.bionic/docs/plans" "$RCK/.bionic/docs/record/w35"
printf '#!/bin/bash\n[ -s "$(dirname "$0")/../lib/x.sh" ]\n' > "$RCK/tests/a.test.sh"; printf '#!/bin/bash\nexit 0\n' > "$RCK/tests/b.test.sh"
printf 'one\n' > "$RCK/lib/x.sh"
( cd "$RCK" && git add .gitignore tests lib && git commit -qm base && git checkout -q -b wave/01-fixture ) >/dev/null 2>&1
printf 'generic fixture proof\n' > "$RCK/.bionic/docs/record/generic-evidence.md"
CK_B="$(git -C "$RCK" rev-parse HEAD)"
CK_C="$(s57_commit "$RCK" lib/x.sh 'C: a code change after the floor')"
PCK="$RCK/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
ck_line() { bash -c '. "$1/proof.sh" && shift && proof_line "$@"' _ "$CK_LIB" "$@"; }
ck_floor() {
  bash -c '. "$1/proof.sh" && proof_floor_line "$2" 2026-10-12T11:00:00Z record/w35/floor.log "${3:-}"' _ "$CK_LIB" "$1" "${2:-}"
}
ck_reads() {
  ck_line review "$1" 2026-10-12T12:00:00Z record/w35/evidence.md evidence w-read pass piece
  ck_line review "$1" 2026-10-12T12:00:00Z record/w35/adversarial.md adversarial w-read "${2:-pass}" piece
  ck_line review "$1" 2026-10-12T12:00:00Z record/w35/structure.md structure w-read pass piece
  ck_line review "$1" 2026-10-12T12:00:00Z record/w35/adversarial-whole.md adversarial w-read "${2:-pass}" whole
  ck_line review "$1" 2026-10-12T12:00:00Z record/w35/structure-whole.md structure w-read pass whole
}
ck_plan() {
  rm -rf "${PCK%/*}" "$RCK/.bionic/docs/record/wave-01-fixture"
  local cur="$1" proofs="$2" l; shift 2
  plan_fixture --current "$cur" "$PCK" wave "$@" > /dev/null
  awk -v b="$CK_B" '/^rigor: /{ $0 = "rigor: double" } /^base-sha: /{ print "base-sha: " b; print "adrs: none — no decision this run"; next } { print }' \
    "$PCK" > "$PCK.t" && mv "$PCK.t" "$PCK"
  printf '%s\n' "$proofs" | while IFS= read -r l; do [ -z "$l" ] || sp_fact "$PCK" "$l"; done
  printf 'run/v1|ev=proof|ac=AC-1.1|evidence=record/generic-evidence.md|at=2026-10-12T13:00:00Z\n' >> "$(plan_fixture_log "$PCK")"
  seal_fixture "$PCK"
  bind_marker "$RCK" "$PCK"
}
ck_tree() {
  ( cd "$RCK" && find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | while IFS= read -r f; do cksum "$f"; done )
}
ck_unpid() {
  if [ $# -gt 0 ]; then printf '%s\n' "$1" | ck_unpid; return; fi
  sed -E 's/\.current\.[0-9]+/.current.<pid>/g'
}
CK_GOOD="$(ck_floor "$CK_C")
$(ck_reads "$CK_C")"
GR_AT=2030-01-01T00:00:00.000Z
# <key> <plan> <root> -> the open ask's answers, `;`-joined, read by lib/owed.sh owed_answers_of
sp_answers() { bash -c '. "$1/owed.sh" >/dev/null 2>&1 && owed_answers_of "$2" "$3" "$4"' _ "$SP_SCR/lib" "$@" | paste -sd';' -; }
nr_fill() { outg '^poker: FILL T'; }   # -> the FILL line, never its "FILL —" sentence
PA_LIB="$SP_SCR/lib"
pa_lib() { bash -c '. "$1/run.sh" && . "$1/proof.sh" || exit 9; shift; "$@"' _ "$PA_LIB" "$@"; }
# defer_finding <root> <head> <sentence> -> the run's one adversarial pass, its record holding one S3 on finding,
# registered as proof-add registers it, then the person's move of that finding to defer with its sentence: on stdout,
# the record written under <root>'s docs.
defer_finding() {
  printf 'reviewed: %s..%s\nquestion: adversarial\nresult: flag\nscope: whole\nfindings: 1\nfinding: 1 S3 on lib/x.sh:1 the one title\nsentence: 1 the one limit\n' \
    "${2:0:10}" "${2:0:10}" > "$1/.bionic/docs/record/wave-01-fixture/critic.md"
  printf 'run/v1|ev=proof|kind=review|head=%s|evidence=record/wave-01-fixture/critic.md|question=adversarial|reader=critic|result=flag|scope=whole|at=2026-10-25T08:30:00Z\n' "$2"
  printf 'run/v1|ev=finding|ref=record/wave-01-fixture/critic.md#1|to=defer|by='"$GIT_AUTHOR_NAME"'|words=defer it|session=%s|why=out of this run|severity=S3|reach=on|title=the one title|stated=%s|at=2026-10-25T09:00:00Z\n' "$SID" "$3"
}
sr_world() {  # <label> -> RSR, PSR
  RSR="$(make_repo "$1")"
  ( cd "$RSR" && printf '.bionic\n' > .gitignore && git add .gitignore && git commit -qm base && git checkout -q -b wave/01-fixture ) >/dev/null 2>&1
  PSR="$(plan_fixture "$RSR/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave \
    "| T1 | 4 | build | The first build. It lands. | — | — | — | 30 | REQ-1 | lib/a.sh | — | — | pending |")"
  ta_put "$PSR" '| T7 | 4 | build | Start the row. One verb starts it. · complexity: complex | — | 30 | REQ-1 | lib/s.sh, tests/s.test.sh | record/wave-01-fixture/T7.md |'
  plan_fixture_reuse "$PSR" T7
  SR_LOG="$(plan_fixture_log "$PSR")"; seal_fixture "$PSR" "$SR_LOG"; bind_marker "$RSR" "$PSR"; watch_rested "$RSR" "$SID"
  rm -rf "$BIONIC_GATE_DIR/places"  # the store is the machine's: another world's places would hold its room
}
section "§CHECK: current <N> --check runs what current <N> runs before it writes, writes nothing, and answers as the advance would, exiting 0 on either answer"
# fails-when: the check and the advance disagree on a fixture; the check writes a byte anywhere in the
# repository; the check path loses the judge (the mutant below).
bound 180

ck_case() {
  local label="$1" n="$2" cur="$3" want="$4" proofs="$5" verdict
  ck_plan "$cur" "$proofs"; cp "$PCK" "$TMPROOT/ck-before"; ck_tree > "$TMPROOT/ck-tree-before"
  poke "$RCK" current "$n" --check; CK_RC="$RC"; CK_OUT="$OUT"
  ck_tree > "$TMPROOT/ck-tree-after"; cp "$PCK" "$TMPROOT/ck-after"
  ck_plan "$cur" "$proofs"
  expect_true "$label precondition: the advance's fixture is the check's, byte for byte (cmp)" cmp -s "$TMPROOT/ck-before" "$PCK"
  poke "$RCK" current "$n"; AD_RC="$RC"; AD_OUT="$OUT"
  expect_eq "$label — current $n --check exits 0 and current $n exits $want (check|advance)" "0|$want" "$CK_RC|$AD_RC"
  [ "$CK_RC|$AD_RC" = "0|$want" ] || printf '      the check said: %s\n      the advance said: %s\n' "$CK_OUT" "$AD_OUT"
  [ "$want" = 0 ] && verdict="would advance" || verdict="would refuse"
  expect_eq "$label — …the check's first line is its verdict" "poker: current $n --check: $verdict" "$(printf '%s\n' "$CK_OUT" | head -1)"
  expect_true "$label — …the check left the plan byte-identical (cmp)" cmp -s "$TMPROOT/ck-before" "$TMPROOT/ck-after"
  expect_true "$label — …and wrote no file anywhere in the repository (every file's cksum, before and after)" \
    cmp -s "$TMPROOT/ck-tree-before" "$TMPROOT/ck-tree-after"
  if [ "$want" = 0 ]; then
    expect_eq "$label — …the advance appended step $n, the plan byte-identical (the fixture is one the advance takes)" "n=$n|same" \
      "$(bash "$SP_SCR/reader.sh" "$PCK" step | head -1)|$(cmp -s "$TMPROOT/ck-before" "$PCK" && echo same)"
  else
    expect_true "$label — …the advance left the plan byte-identical (cmp)" cmp -s "$TMPROOT/ck-before" "$PCK"
    expect_contains "$label — …the advance refused in words (REFUSED)" "REFUSED" "$AD_OUT"
    expect_eq "$label — …and the check's refusal text under its verdict is the advance's, line for line, but for the lift a check cannot offer" \
      "$(ck_unpid "$AD_OUT" | /usr/bin/grep -v '^to lift this once')" "$(printf '%s\n' "$CK_OUT" | tail -n +2 | ck_unpid)"
  fi
}
expect_regex "CK-0 precondition: the working branch's head is C, a 40-hex commit" '^[0-9a-f]{40}$' "$CK_C"

ck_case "CK-5g current 5 from 4, every fact the gate asks for held" 5 4 0 "$CK_GOOD"
ck_case "CK-5r current 5 from 4, the run holding no regression proof" 5 4 1 "$(ck_reads "$CK_C")"
expect_contains "CK-5r-b …refused by the dry commit, in the gate's words" "Step 5's regression" "$CK_OUT"

CK_FAILREAD="$(ck_floor "$CK_C")
$(ck_reads "$CK_C" fail)"
ck_case "CK-6g current 6 from 5, every fact the gate asks for held" 6 5 0 "$CK_GOOD"
ck_case "CK-6r current 6 from 5, both adversarial readings failing" 6 5 1 "$CK_FAILREAD"

ck_case "CK-7g current 7 from 6, the floor and every reading at the head" 7 6 0 "$CK_GOOD"
CK_7G="$CK_RC|$(printf '%s\n' "$CK_OUT" | head -1)"; cp "$TMPROOT/ck-before" "$TMPROOT/ck-7g"
ck_case "CK-7r current 7 from 6, a.test.sh owed by the floor's whole run" 7 6 1 "$(ck_floor "$CK_C" a.test.sh)
$(ck_reads "$CK_C")"
CK_A7="$AD_RC"; cp "$TMPROOT/ck-before" "$TMPROOT/ck-7r"
expect_contains "CK-7r-b …refused by the judge, naming the owed suite" "$(printf 'regression\towed\ta.test.sh')" "$CK_OUT"
CK_7R_PROOFS="$(ck_floor "$CK_C" a.test.sh)
$(ck_reads "$CK_C")"

ck_case "CK-8g current 8 from 7, every fact the run owes holding at the head" 8 7 0 "$CK_GOOD"
CK_8R_PROOFS="$CK_FAILREAD"
ck_case "CK-8r current 8 from 7, both adversarial readings failing at the head" 8 7 1 "$CK_8R_PROOFS"
ck_case "CK-8r2 current 8 from 7, the floor one commit behind the head" 8 7 1 "$(ck_floor "$CK_B")
$(ck_reads "$CK_C")"
expect_contains "CK-8r2-b …refused by the judge, naming the commit no run proves (the floor owes no suite: unproved, never owed)" \
  "$(printf 'regression\tunproved\t1 of 1 landing not covered since green at %.8s: %.8s; commit %.12s (no landing row) is not proved: ' "$CK_B" "$CK_C" "$CK_C")" "$CK_OUT"

ck_plan 6 "$CK_GOOD"; cp "$PCK" "$TMPROOT/ck-before"
poke "$RCK" current 4 --check
expect_eq "CK-u1 current 4 --check is a usage error (exit 2): the check is for steps 5 to 8" "2" "$RC"
expect_contains "CK-u1b …saying which steps it takes" "--check" "$OUT"
poke "$RCK" current 9 --check
expect_eq "CK-u2 current 9 --check is a usage error (exit 2)" "2" "$RC"
poke "$RCK" current 7 --chek
expect_eq "CK-u3 current 7 with any other second word is a usage error (exit 2)" "2" "$RC"
poke "$RCK" current --check 7
expect_eq "CK-u4 the flag before the step is a usage error (exit 2)" "2" "$RC"
expect_true "CK-u5 …and none of them touched the plan (cmp)" cmp -s "$TMPROOT/ck-before" "$PCK"
expect_eq "CK-u6 …control: that plan is CK-7g's, whose current 7 --check is admitted (exit 0)" "same|0|poker: current 7 --check: would advance" \
  "$(cmp -s "$TMPROOT/ck-7g" "$PCK" && echo same)|$CK_7G"

# A doctored poker copy whose `cur7_judge <N>` calls only bind `PV_HEAD8`: the judge is gone and nothing else.
CK_MUT="$TMPROOT/ck-mutant"; mkdir -p "$CK_MUT/hooks" "$CK_MUT/scripts"
ln -s "$(cd "$(dirname "$POKER")/../payload/scripts/lib" && pwd -P)" "$CK_MUT/scripts/lib"
for ck_sib in "$(dirname "$POKER")"/*; do
  [ "$(basename "$ck_sib")" = session-poker.sh ] && continue
  [ "$(basename "$ck_sib")" = poker ] && continue
  ln -s "$ck_sib" "$CK_MUT/hooks/$(basename "$ck_sib")"
done
cp "$POKER" "$CK_MUT/hooks/session-poker.sh"; cp -R "$(dirname "$POKER")/poker" "$CK_MUT/hooks/poker"
CK_JUDGE="$(dirname "$POKER")/poker/judge.sh"
awk '/^[[:space:]]*cur7_judge [0-9]+[[:space:]]*$/ { sub(/cur7_judge [0-9]+/, ": \"${PV_HEAD8:=}\""); n++ } { print } END { print n + 0 > "/dev/stderr" }' \
  "$CK_JUDGE" > "$CK_MUT/hooks/poker/judge.sh" 2> "$TMPROOT/ck-mutant.n"
expect_eq "CK-mut0 the mutant replaces the judge's two call lines, parses, and differs from the judge" "2 0 differs" \
  "$(cat "$TMPROOT/ck-mutant.n") $(bash -n "$CK_MUT/hooks/poker/judge.sh" >/dev/null 2>&1; echo "$?") $(cmp -s "$CK_MUT/hooks/poker/judge.sh" "$CK_JUDGE" && echo same || echo differs)"
CK_REAL_POKER="$POKER"
ck_plan 6 "$CK_GOOD"
POKER="$CK_MUT/hooks/session-poker.sh"; poke "$RCK" current 7 --check; POKER="$CK_REAL_POKER"
[ "$RC" = 0 ] || printf '      the mutant said: %s\n' "$OUT"
expect_eq "CK-mut1 the mutant runs: current 7 --check on the good fixture still says would advance (exit 0)" \
  "0|poker: current 7 --check: would advance" "$RC|$(printf '%s\n' "$OUT" | head -1)"
ck_plan 6 "$CK_7R_PROOFS"
POKER="$CK_MUT/hooks/session-poker.sh"; poke "$RCK" current 7 --check; POKER="$CK_REAL_POKER"
CK_M7="$RC|$(printf '%s\n' "$OUT" | head -1)"
expect_eq "CK-mut2 the mutant flips CK-7r on CK-7r's plan: its check says would advance (exit 0) where CK-7r's real advance refused (exit 1)" \
  "same|0|poker: current 7 --check: would advance|1" "$(cmp -s "$TMPROOT/ck-7r" "$PCK" && echo same)|$CK_M7|$CK_A7"
unbound

section "§ROUNDS: decisions put appends a put round to the run's log and decisions rule closes its ask, so the decision is owed from its put to its ruling; each put prints what an hour's wait moves, from the tasks that read it and the longest chain"
RW="$(make_repo rounds)"; PW="$(s34_plan "$RW" 4)"
RW_L="$RW/.bionic/docs/record/wave-01-fixture/design-ledger.md"
RW_LG="$(run_log "$PW")"; /usr/bin/grep -Ev '[|]row=T[25][|]' "$RW_LG" > "$RW_LG.t"; mv "$RW_LG.t" "$RW_LG"   # T1 landed, no other row launched
rw_table() {
  awk -v s="$1" '/^## Tasks/ { print; print ""; print "| id | step | kind | task | deps | size | serves | Files | artifact |"
    print "|---|---|---|---|---|---|---|---|---|"
    print "| T1 | 4 | build | the first | — | 30 | REQ-1 | a.sh | — |"
    print "| T2 | 4 | build | the side | approval:D7 | " s " | REQ-1 | b.sh | — |"
    print "| T3 | 4 | build | the long | — | 200 | REQ-1 | c.sh | — |"
    print "| T4 | 4 | build | the last | T3, approval:D8 | 100 | REQ-1 | d.sh | — |"
    print ""; skip = 1; next } skip && /^## / { skip = 0 } !skip' "$PW" > "$PW.t" && mv "$PW.t" "$PW"
}
rw_table 30
printf '# design ledger\n\n## Δ0 — D1 ruled "1" ('"$GIT_AUTHOR_NAME"' 2026-10-05): the frame holds\n' > "$RW_L"
rw_rule() { poke "$RW" decisions rule D3 --own "$1" --cause c --belongs b --adds 0; }
rw_led() { bash "$SP_SCR/reader.sh" "$PW" ledger "$@"; }
rw_asks() { bash "$SP_SCR/reader.sh" "$PW" asks | sed -n 's/.*|key=\(decide:D[0-9]*\)|.*/\1/p' | tr '\n' ' '; }
poke "$RW" decisions put D3 'the third' "${PUT_PARTS[@]}"
expect_eq "RD-1 decisions put exits 0 on the bound run" "0" "$RC"
expect_eq "RD-1b …and appends one put round for it to the run's log, the ledger unchanged" "1|2" "$(rw_led D3 | grep -c '|verb=put|')|$(grep -c . "$RW_L")"
RD_PUT="$(rw_asks)"
rw_rule 1; RD_RULED="$(rw_asks)"
poke "$RW" decisions put D3 'the third, again' "${PUT_AGAIN[@]}"; RD_AGAIN="$(rw_asks)"; rw_rule 2
poke "$RW" decisions put D3 'the third, once more' "${PUT_AGAIN[@]}"; rw_rule 3; poke "$RW" decisions put D2 'the second' "${PUT_PARTS[@]}"
expect_eq "RD-2 a put opens its ask on the register, the verb's ruling closes it, and a second put opens it again" "decide:D3 ||decide:D3 " \
  "$RD_PUT|$RD_RULED|$RD_AGAIN"
poke "$RW" decisions
expect_contains "RD-4 the register still lists the rulings" 'D3 · "3" · orchestrator' "$OUT"
expect_absent "RD-4b …and no put (RD-4 read the same output)" " put" "$OUT"
poke "$RW" decisions put 7 'no number'
expect_eq "RD-5 a put that names no D<n> is refused, no round written" "1|4" "$RC|$(rw_led | grep -c '|verb=put|')"
# rw_wait <D<n>> -> the sentence the put prints after `wait: `, from hooks/poker/sitrep.sh decision_wait alone: which
# close an hour's wait moves is that one function's rule, and D8's put below keeps the verb's own wait line tested. The
# put passes the rows it names and its live writers, here none.
rw_wait() {
  bash -c '. "$1/lib/loader.sh" && bionic_need units.sh units_rows && bionic_need roots.sh docs_root \
      && bionic_need proof.sh proof_plan_slug && bionic_need owed.sh owed_list_plan && . "$2" || exit 9
    decision_wait "$3" "$4" "$5" "" ""' _ "$SP_SCR" "$BIONIC_HOOKS_DIR/poker/sitrep.sh" "$PW" "$1" "$(cd "$RW" && pwd -P)" 2>&1
}
poke "$RW" decisions put D8 'on the chain' "${PUT_PARTS[@]}"; RW_ON="$(outg '^wait: ')"
expect_eq "WT-1 the put prints the wait line decision_wait answers for its decision" "wait: $(rw_wait D8)" "$RW_ON"
RW_OFF="$(rw_wait D7)"; RW_NONE="$(rw_wait D9)"
expect_contains "WT-1b …and names that task" "T4" "$RW_ON"
expect_contains "WT-3 no task reads it: nothing moves" "nothing moves" "$RW_NONE"
expect_true "WT-4 the put round carries its wait line (WT-1 read it non-empty)" \
  bash -c '[ -n "$1" ] && grep -qF "|wait=$1|" <<< "$2"' _ "${RW_ON#wait: }" "$(rw_led D8)"
rw_table 500; RW_FLIP="$(rw_wait D7)"
rw_close() { case "$1" in *'the predicted close moves'*) echo moves ;; *'the predicted close holds'*) echo holds ;; *) echo none ;; esac; }
expect_eq "WT-2 AC-14.1 the line reads the chain: D8's task on it moves the close, D7's off it holds the close, and D7 once its task is the longest moves it" \
  "moves|holds|moves" "$(rw_close "$RW_ON")|$(rw_close "$RW_OFF")|$(rw_close "$RW_FLIP")"

# fails-when: the put prints only its wait line, so the whole run and the landing since it are absent.
s59_world rounds-ran "proved: kind=regression head=@A evidence=record/wave-01-fixture/regression-run-A.log owed=a.test.sh at=2026-10-04T10:00:00Z" "$S60_T1"
RD_LOG="$(run_log "$P59W")"
{ printf 'run/v1|ev=ready|row=T1|name=w-T1|commit=%s|branch=wt/01-T1|tree=%s|suites=a.test.sh|debt=-|carrier=1:x|at=2026-10-04T11:00:00Z\n' "$S59W_B" "$R59W"
  printf 'run/v1|ev=verdict|row=T1|commit=%s|suite=a.test.sh|result=green|log=/rec/T1.log|at=2026-10-04T11:00:30Z\n' "$S59W_B"
  printf 'run/v1|ev=published|row=T1|commit=%s|kind=queue|by=-|why=-|at=2026-10-04T11:00:50Z\n' "$S59W_B"; } >> "$RD_LOG"
seal_fixture "$P59W" "$RD_LOG"
poke "$R59W" decisions put D1 'the first' T1 "${PUT_PARTS[@]}"
expect_eq "RD-6 AC-8.1 the put prints what ran at the head: the whole run, the landing with its suites, the state" "2|1" \
  "$(outg -cE "^ran: (whole $S59W_A rc=- owed=a.test.sh|landing $S59W_B row=T1 suites=a.test.sh code)$")|$(outg -c '^ran: state ')"

# fails-when: owed_stops counts a round still open or the tool's own goal ask, or a round's minutes wrong.
RS="$(make_repo stops)"; PS="$(s34_plan "$RS" 4)"
rs_owed() { OWED_ROOT="$RS" OWED_PLAN="$PS" OWED_SID=s1 bash -c '. "$1/roots.sh" && . "$1/owed.sh" && shift && "$@"' _ "$SP_SCR/lib" "$@" 2>/dev/null; }
rs_owed owed_open decide:D1 'the first' 'poker: r1'; rs_owed owed_close decide:D1 ruling
rs_owed owed_open decide:D2 'the second' 'poker: r2'
expect_eq "RD-7 owed_stops over one round ruled and one still open counts the ruled one alone" "1" "$(rs_owed owed_stops "$PS" | cut -f1)"
RS_T=$(($(date +%s) + 3600)); rs_at() { BIONIC_NOW_EPOCH=$((RS_T + $1)) rs_owed "${@:2}"; }
for k in decide:D3:600 gate:push:300 decide:goal:stops:1200; do rs_at 0 owed_open "${k%:*}" t r; rs_at "${k##*:}" owed_close "${k%:*}" ruling; done
expect_eq "RD-8 …and two more ruled, of 10 and 5 minutes, beside a goal ask: three stops, 15 minutes" "3 15" "$(rs_owed owed_stops "$PS" | tr '\t' ' ')"

section "§FRAME: a decision is put by its parts: one that lacks a part, or whose line is too long, is refused by name with nothing written; the length is the project's to set; a patch leads only patches; the refusal for want of a principle asks the question whole"
# fails-when: a check of a part, its count, mark or length is dropped or counts bytes; a costly put needs no principle;
# the project's length is unread; a patch leads; the question is cut; a fact opens on a capital letter.
RF="$(make_repo frame)"; PF="$(s34_plan "$RF" 4)"; LF="$(run_log "$PF")"
fr_put() { local was; was="$(cksum < "$LF")"; poke "$RF" decisions put "$1" "$2" --holds none "${@:3}"; FR="$RC|$([ "$was" = "$(cksum < "$LF")" ] && echo same || echo written)"; }
fr_said() { printf '%s\n' "$OUT" | /usr/bin/grep -cF -- "$1" || :; }
fr_less() { local a=() d=" $* "; set -- "${PUT_PARTS[@]}"; while [ $# -gt 0 ]; do case "$d" in *" $1 "*) ;; *) a+=("$1" "$2") ;; esac; shift 2; done; fr_put D1 'which way' "${a[@]}"; }
for f in --recommends --principle --facts --why; do
  fr_less "$f"; expect_eq "FR-1 AC-15.2 no $f: refused by name" "1|same|1" "$FR|$(fr_said "D1 lacks $f")"
done
fr_less --option --answer; expect_eq "FR-1d AC-15.2 no option" "1|same|1" "$FR|$(fr_said 'D1 lacks --option')"
fr_less --costly; expect_eq "FR-1e AC-15.6 no undo word" "1|same|1" "$FR|$(fr_said 'D1 lacks --easy, --costly or --never')"
fr_less --measure --answer; expect_eq "FR-1f no measure" "1|same|1" "$FR|$(fr_said 'D1 lacks --measure')"
fr_put D1 '' "${PUT_PARTS[@]}"; expect_eq "FR-1b no decision" "1|same|1" "$FR|$(fr_said 'D1 lacks <what is decided>')"
fr_less --none; expect_eq "FR-1c a whole put is written" "0|written" "$FR"
fr_less --principle; FR_Q="$(sed -n "s/^FIRST_PRINCIPLES='\(.*\)'$/\1/p" "$CK_LIB/opinion.sh")"
expect_eq "FR-2 AC-10.1 AC-10.3 no principle: the question asked whole" "1|same|1|1" \
  "$FR|$(fr_said "$FR_Q")|$(printf '%s' "$FR_Q" | /usr/bin/grep -c 'A simpler or more secure design does the same job')"
FR_ASK="$(bash -c '. "$1/opinion.sh" && opinion_prompt a b c' _ "$CK_LIB")"
expect_eq "FR-2b …and only that question says when to object" "1|1" \
  "$(printf '%s\n' "$FR_ASK" | /usr/bin/grep -cxF -- "$FR_Q")|$(printf '%s\n' "$FR_ASK" | /usr/bin/grep -ci 'object only\|object if\|object when')"
# FR_B: a put less its undo word, principle and options.
FR_B=(--recommends 1 --facts none --why w --measure Work --measure 'Main risk')
FR_O=(--option a --answer x --answer y --option b --answer x --answer y)
FR_L=""; FR_N=40; for f in --easy --costly --never; do fr_put "D$FR_N" t "${FR_B[@]}" --principle p "$f" u "${FR_O[@]}"; FR_L="$FR_L$FR "; FR_N=$((FR_N + 1)); done
fr_put D2 t "${FR_B[@]}" --principle p --easy u --never v "${FR_O[@]}"; FR_L="$FR_L$FR|$(fr_said 'one of --easy, --costly and --never') "
fr_put D2 t "${FR_B[@]}" --principle p "${FR_O[@]}"; FR_L="$FR_L$FR"
expect_eq "FR-7 AC-15.6 one undo level, never two or none" "0|written 0|written 0|written 1|same|1 1|same" "$FR_L"
fr_put D8 t "${FR_B[@]}" --never u "${FR_O[@]}"; FR_L="$FR|$(fr_said 'D8 lacks --principle')"; fr_put D8 t "${FR_B[@]}" --easy u "${FR_O[@]}"
expect_eq "FR-7c only an easy choice needs no principle" "1|same|1|0|written" "$FR_L|$FR"
FR_M=(--recommends 1 --facts none --why w --easy u)
fr_put D9 t "${FR_M[@]}" --measure Work --option a --answer x --option b --answer x; FR_L="$FR|$(fr_said 'two to four --measure')"
fr_put D9 t "${FR_M[@]}" --measure m1 --measure m2 --measure m3 --measure m4 --measure m5 --option a --option b; FR_L="$FR_L|$FR|$(fr_said 'two to four --measure')"
fr_put D9 t "${FR_M[@]}" --measure a --measure b --measure c --measure d --option o --answer 1 --answer 2 --answer 3 --answer 4 --option p --answer 1 --answer 2 --answer 3 --answer 4; FR_L="$FR_L|$FR"
expect_eq "FR-8 two to four measures" "1|same|1|1|same|1|0|written" "$FR_L"
fr_put D10 t "${FR_B[@]}" --easy u --option a --answer x --answer y --option b --answer x; FR_L="$FR|$(fr_said "option 2's answer to Main risk")"
fr_put D10 t "${FR_B[@]}" --easy u --option a --answer x --answer y --answer z --option b --answer x --answer y; FR_L="$FR_L|$FR|$(fr_said 'option 1 has 3 answers and the decision has 2 measures')"
fr_put D10 t "${FR_B[@]}" --easy u --answer x "${FR_O[@]}"; FR_L="$FR_L|$FR|$(fr_said '--answer follows the --option or --patch it answers')"
expect_eq "FR-9 one answer per measure" "1|same|1|1|same|1|1|same|1" "$FR_L"
FR_L=""; for f in '**b**' '_i_' '`c`' '~s~' '[l](u)' '<k>' 'a\b' '# h' '>q' '- i' '+ i' '1. i' ' i' '---'; do
  fr_put D11 t "${FR_B[@]}" --easy u --option "$f" --answer x --answer y --option b --answer x --answer y; FR_L="$FR_L$FR|$(fr_said 'holds a Markdown mark') "; done
expect_eq "FR-10 a Markdown mark is refused" "$(printf '1|same|1 %.0s' {1..14})" "$FR_L"
fr_put D11 'whether size_room is #12' "${FR_B[@]}" --easy 'a < b, -5, 1.5 days' --option '$500 to $1,500' --answer '½ day' --answer '(a patch) 2) no' --option 'c++' --answer '#1' --answer 'x - y'
expect_eq "FR-10c look-alikes are written" "0|written" "$FR"
fr_put D12 t "${FR_B[@]}" --easy u --measure 'A yes also grants' --option a --answer x --answer y --answer nothing --option b --answer x --answer y --answer nothing
expect_eq "FR-11 the grants line is the tool's" "1|same|1" "$FR|$(fr_said 'is the line the tool writes')"
FR_L=""; for f in 'It takes an hour' 'Éric is away' 'it takes an hour'; do fr_put D13 t "${FR_B[@]:0:2}" "${FR_B[@]:4}" --easy u --fact 'a copy exists' --fact "$f" "${FR_O[@]}"; FR_L="$FR_L$FR|$(fr_said 'fact 2 opens on a capital letter') "; done
expect_eq "FR-14 AC-34.3 a fact written as a whole sentence is refused, one that finishes the tool's is written" "1|same|1 1|same|1 0|written|0 " "$FR_L"
FR_160="—$(printf 'a%.0s' {1..159})"
FR_N=20
fr_long() {
  local a=(--recommends 1 --principle p --fact f --why w --costly u --measure Work --measure Risk --option a --answer x --answer y --option b --answer x --answer y) i t=t n="D$FR_N"
  case "$1" in
    title) t="$2" ;;
    --changed) n=D1; a+=(--changed "$2") ;;
    --easy|--never) a[8]="$1"; a[9]="$2" ;;
    --patch) a+=(--patch "$2" --answer x --answer y) ;;
    *) for ((i = 0; i < ${#a[@]}; i += 2)); do [ "${a[i]}" != "$1" ] || { a[i + 1]="$2"; break; }; done ;;
  esac
  fr_put "$n" "$t" "${a[@]}"
}
FR_L=""; for f in title --principle --fact --measure --option --answer --easy --why; do fr_long "$f" '*m*'; FR_L="$FR_L$FR|$(fr_said 'holds a Markdown mark') "; done
expect_eq "FR-10b …in every kind of part" "$(printf '1|same|1 %.0s' {1..8})" "$FR_L"
for f in title --principle --fact --option --patch --answer --easy --costly --never --why; do
  fr_long "$f" "${FR_160}a"; FR_L="$FR|$(fr_said '161 characters')"; fr_long "$f" "$FR_160"
  expect_eq "FR-3 AC-15.2 161 characters refused, 160 written ($f)" "1|same|1|0|written" "$FR_L|$FR"; FR_N=$((FR_N + 1))
done
FR_24="$(printf 'é%.0s' {1..24})"; FR_60="$(printf 'é%.0s' {1..60})"
fr_long --measure "${FR_24}a"; FR_L="$FR|$(fr_said "25 characters and a measure's name holds 24")"; fr_long --measure "$FR_24"; FR_L="$FR_L|$FR"; FR_N=$((FR_N + 1))
expect_eq "FR-12 a measure holds 24" "1|same|1|0|written" "$FR_L"
fr_long --changed "${FR_60}a"; FR_L="$FR|$(fr_said '61 characters and what changed holds 60')"; fr_long --changed "$FR_60"; FR_L="$FR_L|$FR"
expect_eq "FR-13 what changed holds 60" "1|same|1|0|written" "$FR_L"
FR_200="$FR_160$(printf 'a%.0s' {1..40})"; mkdir -p "$RF/.bionic"; echo 'decision-line: 200' > "$RF/.bionic/config.yaml"
fr_long --why "${FR_200}a"; FR_L="$FR|$(fr_said '201 characters and a line of the frame holds 200, the setting decision-line:')"; fr_long --why "$FR_200"; FR_L="$FR_L|$FR"; FR_N=$((FR_N + 1))
echo 'decision-line: none' > "$RF/.bionic/config.yaml"; fr_long --why "${FR_160}a"; rm "$RF/.bionic/config.yaml"
expect_eq "FR-6 AC-15.5 the project's decision-line, else 160" "1|same|1|0|written|1|same|1" \
  "$FR_L|$FR|$(fr_said 'holds 160, the setting decision-line:')"
FR_P=(--recommends 1 --principle p --facts none --why w --costly u --measure Work --measure 'Main risk'); FR_AN=(--answer x --answer y)
fr_put D3 t "${FR_P[@]}" --patch a "${FR_AN[@]}" --option b "${FR_AN[@]}"; FR_L="$FR|$(fr_said 'option 1 is a patch')"
fr_put D3 t "${FR_P[@]}" --option a "${FR_AN[@]}" --patch b "${FR_AN[@]}"; FR_L="$FR_L|$FR"
fr_put D4 t "${FR_P[@]}" --patch a "${FR_AN[@]}" --patch b "${FR_AN[@]}"
expect_eq "FR-4 AC-10.2 a patch never leads" "1|same|1|0|written|0|written" "$FR_L|$FR"
FR_L=""; for f in 'a|b' $'a\nb'; do fr_put D5 t "${FR_P[@]}" --option "$f" "${FR_AN[@]}" --option b "${FR_AN[@]}"; FR_L="$FR_L$FR "; done
fr_put D5 t "${FR_P[@]}" --option a "${FR_AN[@]}"; FR_L="$FR_L$FR "; fr_put D5 t --fact 1 --fact 2 --fact 3 --fact 4 "${PUT_PARTS[@]:0:4}" "${PUT_PARTS[@]:6}"; FR_L="$FR_L$FR "
fr_put D5 t "${PUT_PARTS[@]}" --undo u; FR_L="$FR_L$FR|$(fr_said 'takes no --undo') "
fr_put D5 t "${PUT_PARTS[@]}" --options 2
expect_eq "FR-5 a bad part or count" "1|same 1|same 1|same 1|same 2|same|1 2|same|1" "$FR_L$FR|$(fr_said 'takes no --options')"

section "§FRAME-LOOK: a decision opens on one line nothing else prints and ends on its reply line, a later round says what changed, and every approval put to the person opens with a number from the decisions' sequence"
# fails-when: a part moves or is marked; a blank line stands inside a group, or none between two; a grant goes unsaid or raw; an older put stops printing;
# an approval takes a number that is taken.
fl_frame() { printf '%s\n' "$OUT" | sed -n '/^### D[0-9]/,$p'; }
fl_bold() { fl_frame | /usr/bin/grep -oE '\*\*[^*]+\*\*' | paste -sd'|' -; }
fl_group() { fl_frame | awk -v RS= -v n="$1" 'NR == n'; }   # <n> -> the nth of the parts a blank line sets apart
fl_line() { fl_frame | /usr/bin/grep -c -- "$1" || :; }
# No italic, box, rule, quote or fence, and no byte past ASCII but the dot and the parts' own letters.
fl_marks() { fl_frame | sed 's/\*\*//g; s/·//g; s/½//g; s/é//g' | LC_ALL=C /usr/bin/grep -cE '\*|_|`|^ *>|^ *-{3}|^ *={3}|[^ -~]' || :; }
RF1="$(make_repo frame-one)"; PF1="$(s34_plan "$RF1" 4)"; LF1="$(run_log "$PF1")"
fl_put() { poke "$RF1" decisions put "$1" "$2" --holds none "${@:3}"; }
# The two frames as the design draws them, character for character.
FL_YN='### D7 · Show the list as in this picture: every agent of a job under its lead, and a worker that waits with its figure under the list?

- **Yes:** the design takes this list, and the next picture is stopping one agent.
- **No:** tell me what to change, and I draw it again.

**Recommended: yes.** One line at the top for each job, all of its agents under it, and a wait is one glance away without interrupting you.

Easy to undo: these are words on one screen, and you try them by hand in the prototype before anything is built.
The answer changes if:
- you want to be told when a worker starts to wait, and not only to find it when you open the list
- you want the figure on the worker'"'"'s own line, though the line then wraps on a narrow window

Round 2: the reviewer now stands under its lead.

Reply **yes** or **no**'
FL_OP='### D8 · Stop one agent by a sixth colon word that the program obeys at once, or by asking the chief as a job is stopped today?

**1. A sixth word, :stop**
- What you do: type :stop store in any window
- If an agent is busy: it works at once, and no agent is asked
- What could go wrong: a mistyped name stops the wrong agent

**2. Ask the chief** (a patch)
- What you do: tell the chief in words to stop store
- If an agent is busy: it waits for the chief'"'"'s turn
- What could go wrong: a stop is slowest just when something has gone wrong

**Recommended: option 1.** The word is the one way that never waits on an agent.

Costly to undo: a word you have learned is a habit.
A stop is your authority over what the program runs, so the program takes it from you directly.
The answer changes if:
- you would rather hold the count of words at five than have a stop that works at once
- you expect to stop an agent only rarely, and never in a hurry

Reply **1** or **2**'
fl_yn() {
  fl_put D7 'Show the list as in this picture: every agent of a job under its lead, and a worker that waits with its figure under the list?' --recommends yes \
    --easy 'these are words on one screen, and you try them by hand in the prototype before anything is built' --yes 'the design takes this list, and the next picture is stopping one agent' \
    --no 'tell me what to change, and I draw it again' --fact 'you want to be told when a worker starts to wait, and not only to find it when you open the list' \
    --fact "you want the figure on the worker's own line, though the line then wraps on a narrow window" \
    --why 'One line at the top for each job, all of its agents under it, and a wait is one glance away without interrupting you.' "$@"
}
fl_yn; fl_yn --changed 'the reviewer now stands under its lead'
expect_eq "FK-1 AC-34.1 AC-34.2 AC-34.3 AC-34.4 AC-34.6 the yes-or-no frame in its second round, character for character" "0|$FL_YN" "$RC|$(fl_frame)"
expect_eq "FK-1b bold only on the path" "**Yes:**|**No:**|**Recommended: yes.**|**yes**|**no**|0" "$(fl_bold)|$(fl_marks)"
expect_eq "FK-1c the heading has one writer" "1" "$(cat "$BIONIC_HOOKS_DIR"/*.sh "$BIONIC_HOOKS_DIR"/poker/*.sh "$SP_SCR"/*.sh "$SP_SCR"/lib/*.sh | /usr/bin/grep -c '"### "')"
poke "$RF1" decisions rule D7 --yes
fl_put D8 'Stop one agent by a sixth colon word that the program obeys at once, or by asking the chief as a job is stopped today?' --recommends 1 \
  --costly 'a word you have learned is a habit.' --principle 'A stop is your authority over what the program runs, so the program takes it from you directly' \
  --fact 'you would rather hold the count of words at five than have a stop that works at once.' --fact 'you expect to stop an agent only rarely, and never in a hurry' \
  --why 'The word is the one way that never waits on an agent' --measure 'What you do' --measure 'If an agent is busy' --measure 'What could go wrong' \
  --option 'A sixth word, :stop' --answer 'type :stop store in any window' --answer 'it works at once, and no agent is asked' --answer 'a mistyped name stops the wrong agent' \
  --patch 'Ask the chief' --answer 'tell the chief in words to stop store' --answer "it waits for the chief's turn" --answer 'a stop is slowest just when something has gone wrong'
expect_eq "FK-2 AC-34.2 AC-34.3 AC-34.4 AC-34.5 the frame of options, character for character, its writer's full stops or the tool's" "0|$FL_OP" "$RC|$(fl_frame)"
expect_eq "FK-2b …its bold" "**1. A sixth word, :stop**|**2. Ask the chief**|**Recommended: option 1.**|**1**|**2**|0" "$(fl_bold)|$(fl_marks)"
poke "$RF1" decisions rule D8 --option 1
FL_U=(--recommends 2 --why w --measure Work --measure Risk --option 'Ask first' --answer '2 days' --answer 'about 1 in 20' --option 'Retry for three days' --answer '½ day' --answer 'almost none')
fl_put D6 t "${FL_U[@]}" --option c --answer x --answer y --costly 'a day' --principle 'one home' --fact 'a copy exists.'
expect_eq "FK-3 AC-34.5 AC-34.3 three options of short answers are three lists, and one fact is a sentence" "0|**1. Ask first**
- Work: 2 days
- Risk: about 1 in 20

**2. Retry for three days**
- Work: ½ day
- Risk: almost none

**3. c**
- Work: x
- Risk: y|Costly to undo: a day.
one home.
The answer changes if a copy exists.|Reply **1**, **2** or **3**" "$RC|$(fl_frame | sed -n '/^\*\*1\. /,/^- Risk: y$/p')|$(fl_group 6)|$(fl_group 7)"
fl_put D6 t "${FL_U[@]}" --facts none --easy 'one command' --principle 'never printed here' --changed "$FR_60"
expect_eq "FK-3b AC-15.4 AC-34.6 an easy choice with no fact: its cost to undo alone, then the round's note alone" \
  "0|Easy to undo: one command.|Round 2: $FR_60.|Reply **1** or **2**" "$RC|$(fl_group 5)|$(fl_group 6)|$(fl_group 7)"
fl_put D6 t "${FL_U[@]}" --never 'are the old files gone?' --principle 'keep what cannot be made again' --changed c --facts none
expect_eq "FK-3c never undone; a line that ends on its own mark takes no full stop" "Cannot be undone: are the old files gone?
keep what cannot be made again." "$(fl_group 5)"
poke "$RF1" decisions rule D6 --option 2; poke "$RF1" decisions put D6 again
expect_eq "FK-4 put again" "0|**1. Ask first**
- Work: 2 days
- Risk: about 1 in 20|Round 4: its ruling is undone." "$RC|$(fl_group 2)|$(fl_group 6)"
FL_L="$(fl_frame | tail -1)"; fl_put D9 'the other' "${PUT_PARTS[@]}"
expect_eq "FK-5 the reply line" "Reply **1** or **2**|0|Reply **D9: 1** or **D9: 2**" "$FL_L|$RC|$(fl_frame | tail -1)"
expect_eq "FL-4 AC-15.4 the page's still-open line" "1" \
  "$(/usr/bin/grep -c 'End every other message with one line naming each decision still open' "$BIONIC_SCRIPTS_DIR/skills/decision/SKILL.md")"
# Puts of the form before, from the log.
printf '%s\n' 'run/v1|ev=decision|entry=Δ90|d=D30|verb=put|by=orchestrator|title=an older one|wait=w|rec=1|principle=one home|fact1=a second reader comes|opt1=keep it|opt2=copy it|patch=2|undo=a day of edits|why=nothing reads it|at=2026-10-05T10:02:00Z' \
  'run/v1|ev=decision|entry=Δ91|d=D31|verb=put|by=orchestrator|title=an older grant|wait=w|rec=1|grants=1=raise:overrun-code:6|principle=p|opt1=raise it|opt2=hold|undo=u|why=y|at=2026-10-05T10:03:00Z' \
  'run/v1|ev=decision|entry=Δ92|d=D32|verb=put|by=orchestrator|title=a whole sentence|wait=w|rec=1|easy=u|fact1=It is late|measure1=Work|measure2=Risk|opt1=a|answer1-1=x|answer1-2=y|opt2=b|answer2-1=x|answer2-2=y|why=y|at=2026-10-05T10:04:00Z' >> "$LF1"; seal_fixture "$PF1" "$LF1"
poke "$RF1" decisions open
FL_OPEN="$OUT"; OUT="$(sed -n '/^### D30 /,/^Reply /p' <<< "$FL_OPEN")"
expect_eq "OP-1 an older put, new form" "### D30 · an older one

**1. keep it**

**2. copy it** (a patch)

**Recommended: option 1.** nothing reads it.

Costly to undo: a day of edits.
one home.
The answer changes if a second reader comes.

Reply **D30: 1** or **D30: 2**" "$OUT"
OUT="$(sed -n '/^### D31 /,/^Reply /p' <<< "$FL_OPEN")"
expect_eq "OP-2 …with its grant" "**1. raise it**
- A yes also grants: code overrun 6|**2. hold**
- A yes also grants: nothing" "$(fl_group 2)|$(fl_group 3)"
poke "$RF1" decisions put D30 again
expect_eq "OP-3 …put again" "0|### D30 · an older one|**1. keep it**|Round 2: nothing: it is put again as it was." \
  "$RC|$(fl_group 1)|$(fl_group 2)|$(fl_group 6)"
poke "$RF1" decisions put D32 again
expect_eq "OP-4 a put kept with a fact on a capital letter is put again as it was" "0|1" "$RC|$(fl_line '^The answer changes if It is late\.$')"
RG1="$(make_repo frame-grants)"; PG1="$(s34_plan "$RG1" 4)"
sed -e 's/| T1, T2 | 30/| T1, T2, approval:size-room, approval:merge | 30/' -e 's/^parallel-budget: .*/&\
overrun-tests: 3000\
overrun-code: 100000000\
passes: 2\
live-spend: 10/' "$PG1" > "$PG1.t"; mv "$PG1.t" "$PG1"
fg_put() { poke "$RG1" decisions put next 'the budgets' --holds none "${PUT_PARTS[@]}" "$@"; }
fg_row() { fl_frame | /usr/bin/grep -F 'A yes also grants' | sed 's/^- A yes also grants: //' | paste -sd'~' -; }
fg_put; expect_eq "FG-1 no grant, no line" "0|2|" "$RC|$(fl_line '^- Work: ')|$(fg_row)"
fg_put --grants 1=raise:overrun-tests:5,000
expect_eq "FG-2 a raise, both figures" "0|test overrun 3000 to 5000~nothing" "$RC|$(fg_row)"
fg_put --grants 1=merge:go --grants 2=size-room:22,000
expect_eq "FG-3 an approval and a new room" "0|approval merge~size room 22000" "$RC|$(fg_row)"
fg_put --grants 1=raise:overrun-tests:5000 --grants 1=raise:overrun-code:200000000 --grants 2=merge:go
expect_eq "FG-5 two grants of one option" \
  "0|test overrun 3000 to 5000; code overrun 100000000 to 200000000~approval merge" "$RC|$(fg_row)"
OWED_ROOT="$RG1" OWED_PLAN="$PG1" OWED_SID="$SID" BIONIC_NOW_EPOCH=1767261600 bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_open --answers "size-room <n>" approve:size-room t r' _ "$SP_SCR/lib"
poke "$RG1" approve size-room --to 3000; fg_put --grants 1=raise:size-room:7,000
expect_eq "FG-6 a standing room" "0|size room 3000 to 7000~nothing" "$RC|$(fg_row)"
fg_put --grants 1=raise:passes:4 --grants 2=raise:live-spend:25
expect_eq "FG-7 passes and spending, in words" '0|review passes 2 to 4~live spend $10 to $25' "$RC|$(fg_row)"

# The design holds D1, so the first number is D2.
RL="$(make_repo frame-look)"; PL="$RL/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"; plan_fixture --current 1 "$PL" wave > /dev/null
FL_S="${PL%/plans/*}/specs/epic-99-fixture/wave-01-fixture"; plan_fixture_requirements "$FL_S.requirements.md"; plan_fixture_spec "$FL_S.spec.md"
FL_OLD="$(run_log "$PL")"; sed -i.b '/ev=approval/d' "$FL_OLD"; seal_fixture "$PL" "$FL_OLD"; bound_marker "$RL" "$SID" "$PL" > /dev/null 2>&1
fl_n() { printf '%s\n' "$OUT" | sed -nE 's/^(question: |### )(D[0-9]+) .*/\2/p'; }
poke "$RL" put step1; FL="$(fl_n)"; poke "$RL" decisions put next 'the first' --holds none "${PUT_PARTS[@]}"; FL="$FL $(fl_n)"; poke "$RL" put step2; FL="$FL $(fl_n)"
expect_eq "FL-5 AC-15.4 two steps' approvals with a decision between them open with three numbers in order, none the design has" "D2 D3 D4" "$FL"
echo >> "$FL_S.spec.md"; poke "$RL" put step2
expect_eq "FL-6 an approval put again, unanswered, over a changed document keeps its number" "D4" "$(fl_n)"
poke "$RL" decisions put D4 'a taken number' --holds none "${PUT_PARTS[@]}"
expect_eq "FL-7 a decision put on a number an approval opened with is refused, naming the next free one" "1|1" "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c "D4 is the number of approve:step2;.* next, which is D5")"
# An older version's log: a put with a count and no parts, one ruled, one open, beside a put by parts.
printf '%s\n' 'run/v1|ev=decision|entry=Δ8|d=D8|verb=put|by=orchestrator|title=an old one|wait=w|options=2|rec=1|at=2026-10-05T10:00:00Z' \
  "run/v1|ev=decision|entry=Δ9|d=D8|verb=ruled|said=2|by=$GIT_AUTHOR_NAME|title=an old one|at=2026-10-05T10:01:00Z" \
  'run/v1|ev=decision|entry=Δ10|d=D9|verb=put|by=orchestrator|title=an open one|wait=w|options=2|rec=1|at=2026-10-05T10:02:00Z' \
  'run/v1|ev=ask|key=decide:D9|sent=-|title=reply to D9|prompt=D9 · an open one: w Reply "1" or "2".|answers=1;2|at=2026-10-05T10:02:00Z' >> "$FL_OLD"; seal_fixture "$PL" "$FL_OLD"
poke "$RL" decisions; FL="$OUT"; poke "$RL" decisions --all
expect_eq "FL-10 an open run, its log not yet in its record, is among every run's decisions" "1" "$(outg -c 'D8 · "2" · .* · an old one$')"
bash -c '. "$1/log.sh" && log_publish "$2"' _ "$SP_SCR/lib" "$PL"; poke "$RL" decisions --all; FL_ALL="$OUT"; poke "$RL" sitrep "$PL"
expect_eq "FL-8 a put and its ruling written the old way read as they did, beside the new form: in decisions, in --all, and in the report, which owes the open one of each" "1|1|1|1" \
  "$(printf '%s\n' "$FL" | /usr/bin/grep -c '^D8 · "2" · .* · an old one$')|$(printf '%s\n' "$FL_ALL" | /usr/bin/grep -c 'D8 · "2" · .* · an old one$')|$(outg -c 'D9.*an open one')|$(outg -c 'D3.*the first')"
poke "$RL" decisions rule D9 --option 2; FL="$RC"; poke "$RL" decisions put next 'the next' --holds none "${PUT_PARTS[@]}"
expect_eq "FL-9 …the open one is ruled on its option, and the next number is past them both" "0|0|D10" "$FL|$RC|$(fl_n)"

section "§ONE-REPLY: an option that adopts the change plan-amend showed is ruled once: the plan is adopted by that reply and its own ask closed; with no change shown, or the plan changed since, it adopts nothing"
# fails-when: the grant is taken with no change shown, or over a plan edited since; the ruling adopts another text than
# the put's; the frame does not say the option adopts it; the plan's ask outlives the ruling.
RO="$(make_repo one-reply)"; git -C "$RO" checkout -q -b wave/01-fixture; git -C "$RO" commit -q --allow-empty -m base
PO="$(s34_plan "$RO" 4)"; LO="$(run_log "$PO")"; sed -i.b 's/| T1, T2 | 30/| T1, T2, approval:D4 | 30/' "$PO"
or_lib() { OWED_ROOT="$RO" OWED_PLAN="$PO" bash -c '. "$1/owed.sh" >/dev/null 2>&1; shift; "$@"' _ "$SP_SCR/lib" "$@"; }
or_put() { poke "$RO" decisions put "$1" 'whether the note is added' --holds none "${PUT_PARTS[@]}" --grants "${2:-2=plan}" --grants "${2:-2=plan}"; }
or_state() { printf '%s %s %s' "$([ "$(cksum < "$(or_lib owed_approved "$PO")")" = "$(cksum < "$PO")" ] && echo adopted || echo unadopted)" "$(or_lib owed_list | cut -f1 | /usr/bin/grep -c '^approve:amend$')" "$(grep -c "|ev=approval|key=step3|.*|via=amend|" "$LO")"; }
or_ask() { printf '%s/%s' "$(or_lib owed_list | sed -nE 's/^approve:amend.*	(D[0-9]+) · .*/\1/p')" "$(/usr/bin/grep -c '|ev=ask|key=approve:amend|.*|prompt=' "$LO")"; }   # its number / how often it was asked
or_lib owed_approved_keep "$PO"
or_put D1; OR="$RC|$(outg -c 'no change to the plan stands shown')"
printf '\n## A note\n' >> "$PO"; or_put D1; OR="$OR|$RC"; poke "$RO" plan-amend --why w; OR_N="$(or_ask)"; poke "$RO" plan-amend --why w; OR_N="$OR_N $(or_ask)"; echo more >> "$PO"; or_put D1; OR="$OR|$RC"
expect_eq "ON-1 AC-15.7 with no change shown, one written and not shown, or the plan changed since, the grant is refused at the put, nothing written" "1|1|1|1|0" "$OR|$(grep -c '|d=D1|' "$LO")"
poke "$RO" plan-amend --why w; expect_eq "ON-1b AC-15.4 the same change shown again, unanswered, keeps its one question; a changed one replaces it under the same number" "D1/1 D1/1 D1/2" "$OR_N $(or_ask)"
or_put next; OR_D="$(fl_n)"; OR="$RC|$(fl_group 3 | /usr/bin/grep -c "^- A yes also grants: the plan's change$")|$(outg -c "the plan's change")|$(or_state)"
poke "$RO" decisions rule "$OR_D" --option 2
expect_eq "ON-2 AC-15.7 the frame says which option adopts the change; ruling it adopts the plan as shown and closes the plan's ask, with no second reply" \
  "0|1|1|unadopted 1 0|0|adopted 0 1" "$OR|$RC|$(or_state)"
poke "$RO" decisions put "$OR_D" again
expect_eq "ON-3 …and the way back the ruling prints is taken: put again, no option adopts a change adopted already" "0|0" "$RC|$(outg -c "the plan's change")"
echo again >> "$PO"; poke "$RO" plan-amend --why w; or_put next; OR_D="$(fl_n)"; echo later >> "$PO"; poke "$RO" plan-amend --why w; poke "$RO" decisions rule "$OR_D" --option 2
expect_eq "ON-4 AC-15.7 a change shown after the decision was put is not adopted by its option, the decision left open" "1|unadopted 1 1|0" "$RC|$(or_state)|$(grep -c "|d=$OR_D|verb=ruled|" "$LO")"
poke "$RO" decisions put "$OR_D" again; OR="$RC"; poke "$RO" decisions rule "$OR_D" --option 1; OR="$OR|$RC|$(or_state)"
poke "$RO" decisions put "$OR_D" again; poke "$RO" approve "$OR_D" --option 2
expect_eq "ON-5 …put again it is: option 1 adopts nothing, and option 2, ruled by approve, adopts it" "0|0|unadopted 1 1|0|adopted 0 2" "$OR|$RC|$(or_state)"
echo last >> "$PO"; poke "$RO" plan-amend --why w; or_put D88; or_put D89; poke "$RO" decisions rule --all D88.1=2 D89.1=2
expect_eq "ON-7 AC-16.3 two answers of one reply that each adopt the change are refused, neither written" "1|unadopted 1 2|0" "$RC|$(or_state)|$(grep -cE '\|d=D8[89]\|verb=ruled' "$LO")"
for f in release step2; do or_put D90 "1=$f"; OR_P="$RC"; or_put D90 "1=$f:go"; expect_eq "ON-6 $f stays no option's to grant" "1|1|0" "$OR_P|$RC|$(grep -c '|d=D90|' "$LO")"; done

# pl_keep, pl_back: the places held at the gate, kept and put back as they were.
pl_keep() { rm -rf "$TMPROOT/pl-kept"; mkdir -p "$BIONIC_GATE_DIR/places"; cp -Rp "$BIONIC_GATE_DIR/places" "$TMPROOT/pl-kept"; }
pl_back() { rm -rf "$BIONIC_GATE_DIR/places"; cp -Rp "$TMPROOT/pl-kept" "$BIONIC_GATE_DIR/places"; }
# so_call <repo> <plan> <row> <role> -> what the dispatch wall says of that row's agent: `room`, `batch` or `-` for neither,
# its whole answer in $TMPROOT/so-said. The payload is the call `start` prints; its other faults are not read here.
so_call() {
  local out f; f="$(roster_of "$1")"; pl_keep; cp "$f" "$TMPROOT/so-roster"; cp "$(run_log "$2")" "$TMPROOT/so-log"
  out="$(jq -cn --arg s "$SID" --arg c "$1" --arg n "$3" --arg r "$4" --arg t "$TMPROOT/so-none.jsonl" --arg b ".bionic/docs/record/wave-01-fixture/briefs/$3.md" \
      '{session_id: $s, transcript_path: $t, cwd: $c, hook_event_name: "PreToolUse", tool_name: "Agent", tool_use_id: "toolu_so",
        tool_input: {name: $n, subagent_type: $r, description: "the row", prompt: ($b + "\nRead the brief first."), run_in_background: true}}' \
    | ( cd "$1" && CLAUDE_CODE_SESSION_ID="$SID" BIONIC_WALL_VERBOSE=1 bash "$BIONIC_HOOKS_DIR/dispatch-preflight.sh" 2>&1 ))"
  case "$out" in *'no room for one more writer'*) printf room ;; *"places are taken"*) printf batch ;; *"the run's writer budget"*) printf cap ;; *) printf -- - ;; esac
  printf '%s' "$out" > "$TMPROOT/so-said"
  # A launch let in is on the roster and in the log, and holds a place: all are put back, so the next case asks of the same world.
  pl_back
  case "$out" in *'dispatch refused'*) return ;; esac
  cp "$TMPROOT/so-roster" "$f"; cat "$TMPROOT/so-log" > "$(run_log "$2")"; seal_fixture "$2" "$(run_log "$2")"
}
section "§YES-NO: one act that waits on a go-ahead is put and ruled as yes or no, in the same frame; a no grants nothing"
# fails-when: a part is missing or out of order; a half or mixed form is written; the wrong ruling word, or a script's,
# rules; a no writes an approval or leaves the decision open; the plan's change is asked outside the form.
RY="$(make_repo yes-no)"; PY="$(s34_plan "$RY" 4)"; LY="$(run_log "$PY")"
sed -e 's/| T1, T2 | 30/| T1, T2, approval:D2 | 30/' -e 's/^parallel-budget: .*/&\
overrun-tests: 3000/' "$PY" > "$PY.t"; mv "$PY.t" "$PY"
YN=(--recommends yes --costly 'a day' --principle p --why w --yes 'lands it.' --no 'keeps the branch')
yn_put() { local was; was="$(cksum < "$LY")"; poke "$RY" decisions put "$1" 'Land it now?' --holds none "${@:2}"; FR="$RC|$([ "$was" = "$(cksum < "$LY")" ] && echo same || echo written)"; }
yn_no() { local w="$1"; shift; yn_put D9 "$@"; YN_L="$YN_L$FR|$(fr_said "$w")$(fr_said "--yes '<what a yes does>'") "; }
YN_L=""
yn_no 'never both' "${YN[@]}" --facts none --option a
yn_no 'D9 lacks --no;' "${YN[@]:0:10}" --facts none
yn_no 'D9 lacks --recommends;' "${YN[@]:2}" --facts none
yn_no '--recommends takes yes or no' "${YN[@]:2}" --facts none --recommends 1
yn_no 'D9 lacks --principle;' "${YN[@]:0:4}" "${YN[@]:6}" --facts none
yn_no 'holds a Markdown mark' "${YN[@]:0:8}" --no '**n**' --facts none
yn_no '--grants yes=' "${YN[@]}" --facts none --grants 1=merge:go
expect_eq "YN-2 a mixed, half or unrecommended form is refused with the form to write, nothing written" "$(printf '1|same|11 %.0s' {1..7})" "$YN_L"
yn_put D1 "${YN[@]}" --fact 'a copy exists'
expect_eq "YN-1 AC-34.1 the form, part for part, the reply plain with one open" "0|### D1 · Land it now?

- **Yes:** lands it.
- **No:** keeps the branch.

**Recommended: yes.** w.

Costly to undo: a day.
p.
The answer changes if a copy exists.

Reply **yes** or **no**" "$RC|$(fl_frame)"
yn_put D2 "${YN[@]}" --facts none --grants yes=raise:overrun-tests:5000; YN_F="$(fl_frame)"
expect_eq "YN-3 what a yes grants is one more item of the choices, both figures; two open, the number" "0|- **Yes:** lands it.
- **No:** keeps the branch.
- A yes also grants: test overrun 3000 to 5000.|Reply **D2: yes** or **D2: no**" \
  "$RC|$(fl_group 2)|$(fl_frame | tail -1)"
poke "$RY" decisions put D3 'which way' --holds none "${PUT_PARTS[@]}"
yn_said() { ( cd "$RY" && env CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER" decisions rule D1 "$1" 2>&1 ) | /usr/bin/grep -c 'only a command the lead typed'; }
yn_sum() { /usr/bin/grep -v '|ev=asked|act=session-poker.sh ' "$LY" | cksum; }  # less the gate's own event
YN_L="$(yn_said --yes)$(yn_said --no)"; YN_WAS="$(yn_sum)"
poke "$RY" decisions rule D1 --option 1; YN_L="$YN_L|$RC|$(outg -c 'D1 --yes, or --no')"
poke "$RY" approve D2 --option 1; YN_L="$YN_L|$RC"
poke "$RY" decisions rule D3 --yes; YN_L="$YN_L|$RC|$(outg -c 'D3 --option <k>')"
expect_eq "YN-5 a script's yes or no, an option on yes or no, and yes on options rule nothing" "11|1|1|1|1|1|same" \
  "$YN_L|$([ "$YN_WAS" = "$(yn_sum)" ] && echo same)"
poke "$RY" decisions open
expect_eq "YN-6 decisions open shows its placeholders where formatted text keeps them" "1|0" \
  "$(outg -c 'D2.1=`<yes|no>` D1.1=`<yes|no>` D3.1=`<k>`$')|$(printf '%s\n' "$OUT" | sed 's/`[^`]*`//g' | /usr/bin/grep -c '<[A-Za-z]')"
expect_eq "YN-6b AC-34.7 …and the frame the put printed" "0|$YN_F" "$RC|$(sed -n '/^### D2 /,/^Reply /p' <<< "$OUT")"
poke "$RY" sitrep "$PY"
expect_contains "YN-7 the report closes it by yes or no" "ask-closes: key=decide:D1 command=decisions rule D1 --option <k>, or --yes|--no" "$OUT"
yn_wait() { forget_digest "$RY"; poke "$RY" tick; printf '%s\n' "$OUT" | /usr/bin/grep -o 'approval:D2.*' | head -1; }
# The landings are added to a copy of the log, so no later row sees them.
yn_ord() { cp "$LY" "$LY.keep"; printf 'run/v1|ev=published|row=%s|commit=c%s|kind=queue|at=2026-12-01T00:00:00Z\n' T2 2 T5 5 >> "$LY"
  bash "$SP_SCR/reader.sh" "$PY" ordered | tr '\t\n' ' ;'; mv "$LY.keep" "$LY"; }
# -> how often the wall on row T5 says the answer was no, then whether it advises or asks for an approval
yn_wall() { so_call "$RY" "$PY" T5 bionic:researcher > /dev/null
  printf '%s|%s' "$(/usr/bin/grep -cm1 'approval:D2, answered no (drop the row, or put D2 again with new evidence)' "$TMPROOT/so-said")" \
    "$(/usr/bin/grep -cm1 'approve D2\|approve verb\|Reply "approved"' "$TMPROOT/so-said")"; }
YN_WAIT="$(yn_wait)"; YN_WALL="$(yn_wall)"
poke "$RY" decisions rule D2 --no; YN_L="$RC|$(outg -c 'raise:')|$(grep -c '|d=D2|verb=ruled|said=no|' "$LY")|$(grep -c '|ev=approval|key=D2|' "$LY")"
poke "$RY" decisions open
expect_eq "YN-8 a no closes the decision a row waits on, and grants nothing" "0|0|1|0|0|1" "$YN_L|$(outg -c '^### D2 ')|$(outg -c '^### D1 ')"
expect_eq "YN-14 a row waiting on a decision answered no says so and names the ways on" \
  "approval:D2|approval:D2, answered no: drop the row, or put D2 again with new evidence" "$YN_WAIT|$(yn_wait)"
expect_eq "YN-16 the wall on that row says the same, and advises no approval" "0|1 1|0" "$YN_WALL $(yn_wall)"
YN_ORD="$(yn_ord)"
poke "$RY" decisions rule --all D1.1=yes D3.1=1
expect_eq "YN-9 one reply to all takes yes" "0|1|1" "$RC|$(grep -c '|d=D1|verb=ruled|said=yes|' "$LY")|$(grep -c '|ev=approval|key=D1|.*|said=yes|' "$LY")"
poke "$RY" decisions put D2 again; YN_L="$RC|$(fl_frame | /usr/bin/grep -c '^- \*\*Yes:\*\* lands it\.$')"; poke "$RY" decisions rule D2 --yes
expect_eq "YN-10 put again in its form; its yes prints the raise" "0|1|0|1" "$YN_L|$RC|$(outg -c '^raise: overrun-tests to 5000 ')"
expect_eq "YN-10b after its yes the wait reads plain" "" "$(yn_wait | /usr/bin/grep 'answered no' || true)"
poke "$RY" decisions put D5 'Ship it?' --holds T2 "${YN[@]}" --facts none; poke "$RY" decisions rule D5 --no
expect_eq "YN-15 a no is no order: only the yes counts its rows as ordered" "|c5 T5;" "$YN_ORD|$(yn_ord)"
# A row that waits on nothing but the refused approval: no caller of the question's opener asks the person again.
RZ="$(make_repo yes-no-only)"; PZ="$(s34_plan "$RZ" 4)"
ta_put "$PZ" '| T5 | 4 | build | ship it | approval:D1 | 30 | REQ-1 | z.sh | pending |'
rz_asks() { bash "$SP_SCR/reader.sh" "$PZ" asks | sed -n 's/.*|key=\(decide:D[0-9]*\)|.*/\1/p' | tr '\n' ' '; }
rz_put() { poke "$RZ" decisions put D1 'Ship it?' --holds none "${YN[@]}" --facts none "$@"; }
rz_put; YN_L="$(rz_asks)"; poke "$RZ" decisions rule D1 --no; forget_digest "$RZ"; poke "$RZ" tick
YN_L="$YN_L|$(printf '%s\n' "$OUT" | /usr/bin/grep -o 'approval:D1.*' | head -1)|$(rz_asks)"
( cd "$RZ" && OWED_ROOT="$RZ" OWED_SID="$SID" bash -c '. "$1/owed.sh" && owed_open --answers approved approve:D1 "approval: D1" x' _ "$SP_SCR/lib" ) > /dev/null 2>&1
expect_eq "YN-17 after a no neither the tick nor an approval's opener asks the person again" \
  "decide:D1 |approval:D1, answered no: drop the row, or put D1 again with new evidence||" "$YN_L|$(rz_asks)"
rz_put --changed 'a new copy exists'
expect_eq "YN-18 putting the decision again opens its question" "decide:D1 " "$(rz_asks)"
# A row the put names, with no approval in its plan cell, is held by the put alone.
ta_put "$PZ" '| T6 | 4 | build | drop the table | — | 30 | REQ-1 | y.sh | pending |'
rz_held() { forget_digest "$RZ"; poke "$RZ" tick; printf '%s:%s|' "$(outg -c '^poker: FILL T6')" "$(printf '%s\n' "$OUT" | sed -n 's/^poker: WAIT T6 — //p')"; }
rz_d2() { poke "$RZ" decisions put D2 'Drop the old table?' T6 "${YN[@]}" --facts none "$@"; }
rz_d2; YN_L="$(rz_held)"; poke "$RZ" decisions rule D2 --no; YN_L="$YN_L$(rz_held)"
rz_d2 --changed 'a copy was taken'; poke "$RZ" decisions rule D2 --yes; YN_L="$YN_L$(rz_held)"
expect_eq "YN-19 a row the put names stays held after a no, and is offered after a yes" \
  "0:approval:D2|0:approval:D2, answered no: drop the row, or put D2 again with new evidence|1:|" "$YN_L"
echo yn >> "$PO"; YN_WAS="$(cksum < "$LO")"; poke "$RO" plan-amend; YN_L="$RC|$(outg -c "takes --why '<reason>'")"
poke "$RO" plan-amend --why '*w*'; YN_L="$YN_L|$RC|$([ "$YN_WAS" = "$(cksum < "$LO")" ] && echo same)"
expect_eq "YN-11 the change is not asked without a reason, or with a marked one" "2|1|1|same" "$YN_L"
poke "$RO" plan-amend --why 'the note is owed.'; YN_D="$(or_ask)"; YN_D="${YN_D%/*}"
expect_eq "YN-12 a change to the plan is asked in the form, under its number" "0|### $YN_D · Adopt the change to the plan shown above?

- **Yes:** adopts the change shown above.
- **No:** leaves the plan as approved.

**Recommended: yes.** the note is owed.

Easy to undo: a later change to the plan reverses it.

Reply **$YN_D: yes** or **$YN_D: no**" "$RC|$(fl_frame)"
poke "$RO" plan-amend --why 'a newer reason'
expect_eq "YN-13 asked again: the same number, the newest reason" "$YN_D|1|1" "$(fl_n)|$(fl_line 'a newer reason')|$(/usr/bin/grep -c "|ev=ask|key=approve:amend|.*|prompt=$YN_D " "$LO" | /usr/bin/grep -c '[1-9]')"

section "§HELD-REVIEW: a decision that holds a review whose question failed names it as waiting, though the review landed"
# fails-when: a landed review leaves the waiters, so its decision is said to hold nothing (HR-1, HR-3); or one that owes no
# read stays among them (HR-2); or the minutes a ruled decision held it are lost (HR-4).
hr_world() {  # <label> <result> <T3's last event> -> RD_LOG
  s59_world "$1" "proved: kind=review head=@C at=2026-10-04T10:01:00Z evidence=$S59_REL/T3.md question=structure reader=critic result=$2 scope=whole" \
    "$S60_T1" "$(s59w_q T3 structure)"
  RD_LOG="$(run_log "$P59W")"; printf 'run/v1|ev=%s|at=2026-10-04T10:02:00Z\n' "$3" >> "$RD_LOG"; seal_fixture "$P59W" "$RD_LOG"
}
hr_put() { poke "$R59W" decisions put D1 'what the review is held to' T3 "${PUT_PARTS[@]}"
  printf '%s|%s|%s' "$RC" "$(outg '^wait: ' | grep -c 'T3')" "$(outg '^wait: ' | grep -c 'nothing moves')"; }
HR_PUB="published|row=T3|commit=-|kind=record|by=-|why=-"
hr_world held-review fail "$HR_PUB"
expect_eq "HR-1 AC-13.2 the wait line names T3, landed with its question failed" "0|1|0" "$(hr_put)"
poke "$R59W" sitrep
expect_contains "HR-3 …and so does the sheet, by its place in the plan" "holds=6/3 " "$(outg '^ask: key=decide:D1 ')"
hr_world held-minutes fail "$HR_PUB"
printf 'run/v1|ev=decision|entry=Δ%s|d=D1|verb=%s|at=2026-10-04T1%s:00Z\n' 1 'put|by=orchestrator|title=t|holds=T3|options=2' 1:00 \
  2 "ruled|said=1|by=$GIT_AUTHOR_NAME|title=t" 1:30 >> "$RD_LOG"; seal_fixture "$P59W" "$RD_LOG"; poke "$R59W" sitrep
expect_contains "HR-4 a decision ruled 30 minutes after it held T3 keeps those minutes" "30 min: decide:D1" "$(outg '^waste.waiting-on-you: ')"
hr_world held-review-passed pass "$HR_PUB"
expect_eq "HR-2 a review that passed owes no read: nothing moves" "0|0|1" "$(hr_put)"
hr_world held-review-dropped fail "drop|row=T3|why=not wanted"
expect_eq "HR-2b …nor one dropped" "0|0|1" "$(hr_put)"

# The lead's command as Claude Code runs it, in RO_R: the gate that asks, the command, then the hook after a call that ran.
RO_N=0
ro_hook() {  # <hook> <event> [<agent>] -> RO_ASK, what it asks the person of the command RO_C
  RO_ASK="$(jq -n --arg s "$SID" --arg d "$RO_R" --arg e "$2" --arg c "$RO_C" --arg u "toolu_ro$RO_N" --arg a "${3:-}" \
    '{session_id:$s, cwd:$d, hook_event_name:$e, tool_name:"Bash", tool_input:{command:$c}, tool_use_id:$u, tool_response:{}} + (if $a == "" then {} else {agent_id:$a} end)' \
    | ( cd "$RO_R" && CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/$1" 2>/dev/null ) | jq -r '.hookSpecificOutput.permissionDecisionReason // ""')"
}
ro_type() { RO_N=$((RO_N + 1)); RO_C="${RO_PRE:-}bash $POKER $*"; ro_hook bash-walls.sh PreToolUse; }  # as far as the prompt
ro_run() { OUT="$(cd "$RO_R" && CLAUDE_CODE_SESSION_ID="$SID" bash -c "$RO_C" 2>&1)"; RC=$?; }
ro_ran() { ro_hook execution-recorder.sh PostToolUse "$@"; }
ro_yes() { ro_type "$@"; ro_run; ro_ran; }
require_helpers ro_hook ro_type ro_run ro_ran ro_yes

section "§GRANTS: a decision's ask states its options; decisions rule takes the person's option on the command, and a granted approval keeps the grant's text under its own field"
# fails-when: the ask states an answer twice; the rule takes words, rules with no option or one its ask lacks; an
# approval is written for another option or the orchestrator's call; the grant's text is recorded as the person's word;
# a second approve size-room replaces the standing room, so the room is raised with no prompt (GR-7b); a decision's
# grant replaces it the same way (GR-7c), or a raise by either path fails to move it (GR-7d); a cause asked already is
# asked again under its second name and place, or another at its place is not (GR-8b, GR-8c); an open decision is not what
# its review waits on (GR-8f), or its old call stands (GR-9e); the ruling writes the
# call itself, with no yes, twice, or without whose, why or by what decision (GR-9 to GR-9c).
RG="$(make_repo grants)"; PG="$(s34_plan "$RG" 4)"; LG="$(run_log "$PG")"
sed 's/| T1, T2 | 30/| T1, T2, approval:size-room, approval:merge | 30/' "$PG" > "$PG.t"; mv "$PG.t" "$PG"
gr_put() { LOG_AT=2026-01-01T10:00:00Z poke "$RG" decisions put "$1" 'the room: 1 allow, 2 hold' --holds none --grants "${2:-1=size-room:22,000}" "${PUT_PARTS[@]}"; GR_P=$RC; }
gr_rule() { poke "$RG" decisions rule "$@"; printf '%s|%s|%s' "$GR_P" "$RC" "$(grep -c "|ev=approval|key=[^|]*|.*|via=$1|" "$LG")"; }
gr_ask() { bash "$SP_SCR/reader.sh" "$PG" asks | grep -c 'key=approve:size-room|'; }
gr_answers() { sp_answers "decide:$1" "$PG" "$RG"; }
gr_asked() { OWED_ROOT="$1" OWED_PLAN="$2" OWED_SID="$SID" BIONIC_NOW_EPOCH=1767261600 bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_open --answers "size-room <n>" approve:size-room t r' _ "$SP_SCR/lib"; }
gr_asked "$RG" "$PG"
gr_put D1; GR_ASK="$(gr_ask)"
expect_eq "GR-0 a decision's ask states its option numbers, each once, and yes for the one recommended" "1;2;yes" "$(gr_answers D1)"
expect_eq "GR-0b with no option, the rule is the usage error (exit 2): nothing ruled, the ask open" "0|2|0|0|1" \
  "$(gr_rule D1)|$(grep -c '|d=D1|verb=ruled|' "$LG")|$(gr_answers D1 | grep -c .)"
expect_eq "GR-1 option 1 rules D1 and writes the approval by the person, the option its word, the put's text its grant, via D1, which the room reads, both asks closed" "0|0|1|1|1|1|22000 $GIT_AUTHOR_NAME|1|0|1" \
  "$(gr_rule D1 --option 1)|$(grep -c '|d=D1|verb=put|by=orchestrator|.*|grants=1=size-room:22,000|' "$LG")|$(grep -c "|d=D1|verb=ruled|said=1|by=$GIT_AUTHOR_NAME|" "$LG")|$(grep -c "|key=size-room|by=$GIT_AUTHOR_NAME|said=1|grant=22,000|n=22000|via=D1|" "$LG")|$(bash -c '. "$1/run.sh" && . "$1/plan-read.sh" && plan_size_room "$2"' _ "$SP_SCR/lib" "$PG")|$GR_ASK|$(gr_ask)|$(grep -c '|ev=ask|key=decide:D1|reply=' "$LG")"
gr_put D2; expect_eq "GR-2 option 2 rules D2 and grants nothing" "0|0|0|1" "$(gr_rule D2 --option 2)|$(grep -c '|d=D2|verb=ruled|said=2|' "$LG")"
gr_put D6 '2=merge:go'; gr_put D7 '1=merge:go'
expect_eq "GR-6 D7, put while D6 holds 1 and 2, states each answer once, with its name" "D7: 1;D7: 2;D7: yes" "$(gr_answers D7)"
GR_6="$(gr_rule D6 --option 3)"; GR_7="$(gr_rule D7 --option 1)"
expect_eq "GR-6b an option its ask lacks rules nothing (exit 1); D7's option 1 rules D7 alone and grants (exit 0)" "0|1|0|0|0|1|0" "$GR_6|$GR_7|$(grep -c '|d=D6|verb=ruled|' "$LG")"
poke "$RG" decisions rule D6 --option 2; GR_6="$RC|$(grep -c '|ev=approval|key=merge|.*|via=D6|' "$LG")"
expect_eq "GR-6c …and D6's option 2 rules D6, granting it" "0|1" "$GR_6"
expect_contains "GR-6d …the ruling names the option it took (GR-6c read the same output)" "ruled: D6 · option 2" "$OUT"
R7="$(make_repo room)"; P7="$(s34_plan "$R7" 4)"; L7="$(run_log "$P7")"
sed -e 's/| T1, T2 | 30/| T1, T2, approval:size-room | 30/' -e 's/^intent: bugfix$/&\
working-branch: wave\/01-fixture/' "$P7" > "$P7.t"; mv "$P7.t" "$P7"
git -C "$R7" checkout -q -b wave/01-fixture; git -C "$R7" commit -q --allow-empty -m 'the first head'
gr_card() { bash -c '. "$1/run.sh" && . "$1/plan-read.sh" && plan_size_room "$2"' _ "$SP_SCR/lib" "$P7"; }   # the room the run holds
gr_asked "$R7" "$P7"; poke "$R7" approve size-room 3000; GR_R="$RC"
poke "$R7" approve size-room --to 3,000; GR_R="$GR_R|$RC|$(grep -c '|key=size-room|' "$L7")"
poke "$R7" approve size-room --to 3000
expect_eq "GR-7 approve size-room takes the room after --to, a whole number, and records it: a bare number or one with a comma is the usage error" "2|2|0|0|1|3000 $GIT_AUTHOR_NAME" \
  "$GR_R|$RC|$(grep -c "|key=size-room|by=$GIT_AUTHOR_NAME|.*n=3000|" "$L7")|$(gr_card)"
git -C "$R7" commit -q --allow-empty -m 'a later head'; gr_asked "$R7" "$P7"
poke "$R7" approve size-room --to 99999
expect_eq "GR-7b a second room, at a later head of the working branch with its ask open, is refused (exit 1) naming the raise, which asks; the log holds the one room, which still reads 3000" \
  "1|1|1|3000 $GIT_AUTHOR_NAME" \
  "$RC|$(grep -c 'approve raise size-room --to <n> --adds <minutes>' <<< "$OUT")|$(grep -c '|key=size-room|' "$L7")|$(gr_card)"
LOG_AT=2026-01-01T10:00:00Z poke "$R7" decisions put D8 'a second room: 1 allow, 2 hold' --holds none --grants 1=size-room:99,999 "${PUT_PARTS[@]}"; GR_P=$RC
poke "$R7" decisions rule D8 --option 1
expect_eq "GR-7c a decision's grant of a second room, one standing, is refused (exit 1) naming the raise, which asks: D8 is not ruled, the log holds the one room, which still reads 3000" \
  "0|1|1|0|1|3000 $GIT_AUTHOR_NAME" \
  "$GR_P|$RC|$(grep -c 'approve raise size-room --to <n> --adds <minutes>' <<< "$OUT")|$(grep -c '|d=D8|verb=ruled|' "$L7")|$(grep -c '|key=size-room|' "$L7")|$(gr_card)"
poke "$R7" approve raise size-room --to 5000 --adds 10; GR_V="$RC|$(gr_card)"
LOG_AT=2026-01-01T10:00:00Z poke "$R7" decisions put D9 'raise the room: 1 raise, 2 hold' --holds none --grants 1=raise:size-room:7,000 "${PUT_PARTS[@]}"
poke "$R7" decisions rule D9 --option 1; GR_D="$RC|$(grep -c 'approve raise size-room --to 7000 --adds 0' <<< "$OUT")|$(gr_card)"
poke "$R7" approve raise size-room --to 7000 --adds 0
expect_eq "GR-7d a raise moves the room by either path: the verb's own, and the command a decision's raise grant names, which asks and moves it only when run" \
  "0|5000 $GIT_AUTHOR_NAME|0|1|5000 $GIT_AUTHOR_NAME|0|7000 $GIT_AUTHOR_NAME" "$GR_V|$GR_D|$RC|$(gr_card)"
gr_put D3; expect_eq "GR-3 the orchestrator's 1 grants nothing" "0|0|0" "$(gr_rule D3 --own 1 --cause c --belongs b --adds 0)"
gr_put D4; expect_eq "GR-4 an option passed with no --option is the usage error (exit 2): nothing ruled" "0|2|0|0" "$(gr_rule D4 1)|$(grep -c '|d=D4|verb=ruled|' "$LG")"
for g in 1=merge-room:5 1=size-room x=size-room:5 '1=size-room:a|b' '1=size-room:room to 22,000' '1=size-room:22,000 characters'; do
  GR_SUM="$(cksum < "$LG")"; gr_put D5 "$g"
  expect_eq "GR-5 a grant malformed or of no approval a row reads ($g) is refused, the log unchanged" "1|1|$GR_SUM" "$RC|$(grep -c -- '--grants takes' <<< "$OUT")|$(cksum < "$LG")"
done

# Two readings of one question: the second finds the first's cause 1 again at another place, and cause 2 is new where cause 1 stood.
RO_R="$(make_repo one-cause)"; git -C "$RO_R" commit -q --allow-empty -m init
PG="$(s42_plan "$RO_R" 6 "  worktree: .worktrees/01-fixture
  base-sha: $(git -C "$RO_R" rev-parse --short=8 HEAD)
  branch: wave/01-fixture")"; git -C "$RO_R" branch -q wave/01-fixture; GC_H="$(git -C "$RO_R" rev-parse HEAD)"
LG="$(plan_fixture_log "$PG")"; GC_D=record/wave-01-fixture; mkdir -p "$RO_R/.bionic/docs/$GC_D"
fr_causes "$GC_H" "$GC_H" adversarial flag piece 'S3 off yes lib/a.sh:1' > "$RO_R/.bionic/docs/$GC_D/one.md"
{ fr_causes "$GC_H" "$GC_H" adversarial flag piece 'S3 off yes lib/z.sh:9' 'S3 off yes lib/a.sh:1'; echo "restates: 1 $GC_D/one.md#1"; } > "$RO_R/.bionic/docs/$GC_D/two.md"
for c in one two; do fr_proof "$GC_H" $GC_D/$c.md adversarial flag piece 2026-11-02T00:02:00Z; done >> "$LG"; seal_fixture "$PG" "$LG"
gc_put() { poke "$RO_R" decisions put "$1" "whether cause ${2##*/} ships" --holds none "${PUT_PARTS[@]}" --grants "1=finding:$GC_D/$2:defer" --grants "2=finding:$GC_D/$2:fix" "${@:3}"; }
gc_n() { /usr/bin/grep -c -- "$1" "$LG" || :; }
gc_state() { pa_lib proof_findings_standing "$PG" "$RO_R" | awk -v e="$GC_D/two.md#" 'index($1, e) == 1 { print $4 }' | paste -sd, -; }
gc_judged() { pa_lib facts_state "$PG" "$GC_H" 2>/dev/null | awk -F'\t' '$2 == "adversarial" && $5 == "failing" { print $7; exit }'; }
gc_owed() { bash -c '. "$1/run.sh" && . "$1/owed.sh" || exit 9; shift; "$@"' _ "$PA_LIB" "$@"; }
require_helpers gc_put gc_n gc_state gc_judged gc_owed
GC_S="$(gc_state)|$(gc_judged)"; gc_put D1 two.md#1
expect_eq "GR-8 a cause nobody called is put as one decision (exit 0), its frame naming the cause, its rating and each option's call; it reads asked, and the review waits on that" \
  "unweighed,unweighed|unweighed|0|1|1|asked,unweighed|unweighed" \
  "$GC_S|$RC|$(outg -c "A yes also grants: .*$GC_D/two.md#1, rated S3, .*A save can be lost.*: it ships")|$(outg -c "A yes also grants: .*$GC_D/two.md#1, rated S3, .*A save can be lost.*: it is fixed first")|$(gc_state)|$(gc_judged)"
GC_M="$(cksum < "$LG")"; gc_put D2 one.md#1
expect_eq "GR-8b a second put for that cause, by the name and the place its first reading gave it, is refused (exit 1) naming D1, and writes nothing" \
  "1|1|$GC_M" "$RC|$(outg -c 'REFUSED .*asked as D1.*decisions rule D1 --option <k>')|$(cksum < "$LG")"
gc_put D2 two.md#2
expect_eq "GR-8c …while another cause, at the place the first one had, is put; then the review waits on the person alone" "0|asked,asked|asked" "$RC|$(gc_state)|$(gc_judged)"
expect_eq "GR-8d …and holds the release, in words" "missing the person has not ruled on a cause its review found" \
  "$(pa_lib release_grounds "$PG" "$GC_H" "$RO_R" 2>/dev/null | awk -F'\t' '$2 == "review:adversarial" { print $1 " " $3 }')"
poke "$RO_R" waive adversarial --why x; GC_S="$RC$(outg -c 'a cause with no call yet.*it waits on the ruling of D[12]\.')"
expect_eq "GR-8f …the review's owed act is that ruling, and waiving the review is refused with it" "ruling of D|11" \
  "$(gc_owed owed_review_act adversarial "$PG" "$RO_R" | cut -c1-11)|$GC_S"
cp "$LG" "$TMPROOT/gc.log"; poke "$RO_R" decisions rule D1 --reframe 'ask it another way'
expect_eq "GR-8g …while beside the one asked a cause has no call, the review waits on the orchestrator's weighing first" "unweighed,asked|unweighed" "$(gc_state)|$(gc_judged)"
cp "$TMPROOT/gc.log" "$LG"; seal_fixture "$PG" "$LG"
GC_M="$(cksum < "$LG")"; GC_S=""
for g in two.md#7 none.md#1; do gc_put D3 $g; GC_S="$GC_S$RC$(outg -c REFUSED)"; done
gc_put D1 two.md#1 --grants "1=finding:$GC_D/two.md#1:fix" --changed x; GC_S="$GC_S$RC$(outg -c REFUSED)"
gc_put D1 two.md#1 --grants 1=release-over --changed x; GC_S="$GC_S$RC$(outg -c REFUSED)"
expect_eq "GR-8e a cause no registered review holds, both calls by one option, and one beside a release over bad results: each refused, nothing written" "11111111|$GC_M" "$GC_S|$(cksum < "$LG")"
ro_type decisions rule D1 --option 1
expect_eq "GR-9 the ruling asks at Claude Code's prompt, which shows the cause, its rating and the call" "1|1" \
  "$(/usr/bin/grep -c 'Record this as your call?' <<< "$RO_ASK")|$(/usr/bin/grep -c "($GC_D/two.md#1, rated S3, .*A save can be lost.*: it ships" <<< "$RO_ASK")"
ro_run; GC_S="$RC|$(outg -c 'stands once this call returns')|$(gc_n '|ev=finding|')"; ro_ran agent-gc; GC_S="$GC_S|$(gc_n '|ev=finding|')"; ro_ran; ro_ran
expect_eq "GR-9b the verb writes no call, nor does an agent's report; the lead's writes one, once: the person's, by their reply, that option's reason and that decision" "0|1|0|0|1|1" \
  "$GC_S|$(gc_n '|ev=finding|')|$(gc_n "|ev=finding|ref=$GC_D/two.md#1|to=defer|by=$GIT_AUTHOR_NAME|.*said=1|via=D1|.*why=it holds|")"
ro_type decisions rule D2 --option 1; gc_put D2 two.md#2 --changed x --grants "1=finding:$GC_D/two.md#1:defer"; ro_run; ro_ran
expect_eq "GR-9c a call the prompt did not show is not ruled by its yes: refused, D2 left open" "1|1|1|0" \
  "$RC|$(outg -c 'prompt did not show')|$(gc_n '|ev=finding|')|$(gc_n '|d=D2|verb=ruled|')"
gc_put D2 two.md#2 --changed again; ro_yes decisions rule --all D2.3=2
expect_eq "GR-9d by the answer to all of them too, its second option writing a call to fix in that option's words, and D1's cause defers" "0|1|defer,fix" \
  "$RC|$(gc_n "|ref=$GC_D/two.md#2|to=fix|by=$GIT_AUTHOR_NAME|.*|why=the second way|")|$(gc_state)"
gc_called() { gc_owed owed_findings_settled "$PG" "$RO_R" | /usr/bin/grep -c "^$GC_D/two.md#2.*moved to fix" || :; }
GC_S="$(gc_called)"; gc_put next two.md#2
expect_eq "GR-9e a cause they called may be put again: while that is open the old call settles nothing" "1|0|0|defer,asked" "$GC_S|$RC|$(gc_called)|$(gc_state)"

section "§RECOMMEND: a decision put with its recommended option asks it first, and ruling an option performs every grant it carries, a raise by naming its command, which asks"
# fails-when: the recommended option is not the ask's first answer; the option performs one grant of several, or none;
# the ruling raises with no prompt; a recommendation no option is is written.
RR="$(make_repo recommend)"; PR="$(s34_plan "$RR" 4)"; LR="$(run_log "$PR")"
sed -e 's/| T1, T2 | 30/| T1, T2, approval:size-room | 30/' -e 's/^parallel-budget: .*/&\noverrun-tests: 3000\noverrun-code: 3000/' "$PR" > "$PR.t"; mv "$PR.t" "$PR"
rc_put() { LOG_AT=2026-01-01T10:00:00Z poke "$RR" decisions put "$1" 'the budgets' --holds none "${@:2}" "${PUT_PARTS[@]:2}"; }
OWED_ROOT="$RR" OWED_PLAN="$PR" OWED_SID="$SID" BIONIC_NOW_EPOCH=1767261600 bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_open --answers "raise tests to 4000;raise tests to <n>" --proposes budget:tests "budget: tests of T2" q' _ "$SP_SCR/lib"
rc_put D1 --recommends 2 --grants 2=raise:overrun-tests:5,000 --grants 2=raise:overrun-code:6
expect_eq "REC-1 the ask states the recommended option first, then the other, yes and 1 in the name budget:tests left them" \
  "0|2;D1: 1;D1: yes" "$RC|$(sp_answers decide:D1 "$PR" "$RR")"
expect_eq "REC-1b …and the put records each grant" "1" "$(grep -c '|d=D1|verb=put|.*|grants=2=raise:overrun-tests:5,000;2=raise:overrun-code:6|' "$LR")"
poke "$RR" decisions rule D1 --option 2
expect_eq "REC-2 option 2 rules D1 and raises nothing, the budget's ask still open" \
  "0|1|0|1" "$RC|$(grep -c '|d=D1|verb=ruled|said=2|' "$LR")|$(grep -c '|ev=raise|' "$LR")|$(bash "$SP_SCR/reader.sh" "$PR" asks | grep -c 'key=budget:tests|')"
expect_contains "REC-2b …and names each raise's command (REC-2 read the same output)" "session-poker.sh approve raise overrun-tests --to 5000 --adds 0" "$OUT"
rc_put D2 --recommends 1 --grants 1=raise:overrun-code:8 --grants 1=size-room:22,000
poke "$RR" decisions rule D2 --option 1
expect_eq "REC-3 one option performs both grants: the approval written, the raise named" "0|1|1" \
  "$RC|$(outg -c 'approve raise overrun-code --to 8 --adds 0')|$(grep -c '|ev=approval|key=size-room|.*|via=D2|' "$LR")"
rc_put D3 --recommends 1 --grants 1=size-room:22,000
expect_eq "REC-4 the recommended option's 1 is named while the budget's ask stating 1 stays open" "0|D3: 1;2;D3: yes" "$RC|$(sp_answers decide:D3 "$PR" "$RR")"
for g in '--recommends 3' '--recommends x' '--grants 1=raise:overrun-tools:5' '--grants 1=raise:overrun-code:many' '--grants 1=raise:fix-cap:6'; do
  RC_SUM="$(cksum < "$LR")"; case "$g" in --recommends*) rc_put D4 $g ;; *) rc_put D4 --recommends 1 $g ;; esac
  expect_eq "REC-5 a recommendation no option is, or a raise of no allowance or number ($g), is refused, the log unchanged" "1|$RC_SUM" "$RC|$(cksum < "$LR")"
done

section "§OPEN-LIST: every open decision by one command, those that hold work first, then each other question; a reply in a row is recorded whole or not at all"
# fails-when: the list is in order of number, keeps a ruled decision or leaves out a question; an answer is matched by its place, or
# written before all are judged; a decision reads otherwise in the list than in its put.
RN="$(make_repo open-list)"; PN="$(s34_plan "$RN" 4)"; LN="$(run_log "$PN")"
sed 's/| T1, T2 | 30/| T1, T2, approval:size-room | 30/' "$PN" > "$PN.t"; mv "$PN.t" "$PN"
ol_put() { poke "$RN" decisions put "$1" "about $1" "${@:2}" "${PUT_PARTS[@]}"; }
ol_open() { poke "$RN" decisions open; OL="$RC|$(outg -oE '^### D[0-9]+ ·|^Asked the person \([^)]*\)|--all .*' | sed 's/^### //; s/ ·$//; s/^Asked the person //' | paste -sd'|' -)"; }
ol_sum() { /usr/bin/grep -v '|ev=asked|act=session-poker.sh ' "$LN" | cksum; }  # less the event of the gate, which hears each typed answer
ol_rule() { local was; was="$(ol_sum)"; poke "$RN" decisions rule --all "$@"; OL="$RC|$([ "$was" = "$(ol_sum)" ] && echo same || echo written)"; }
ol_ruled() { grep -oE '\|d=D[0-9]+\|verb=ruled\|said=[0-9]+' "$LN" | sed 's/|d=//; s/|.*=/=/' | paste -sd' ' -; }
ol_open; expect_eq "OL-0 with none open it says so" "0||1" "$OL|$(outg -c 'no question waits on you')"
ol_put D1 --holds none; poke "$RN" decisions
expect_eq "OL-6 AC-16.5 with one put and none ruled, decisions prints it as open and waiting" "0|D1 · open, waits for your answer · about D1" "$RC|$OUT"
ol_put D2 --holds none; ol_put D3 T5; OL_PUT="$(fl_frame)"; gr_asked "$RN" "$PN"; poke "$RN" decisions rule D2 --option 1; ol_open
expect_eq "OL-1 AC-16.1 the one that holds work is first, the ruled one gone, the answering command names each round, the other question follows" \
  '0|D3|D1|--all D3.1=`<k>` D1.1=`<k>`|(approve:size-room)' "$OL"
expect_eq "OL-7 AC-34.7 the list prints the frame the put printed" "### D3 · about D3|$OL_PUT" "${OL_PUT%%$'\n'*}|$(sed -n '/^### D3 /,/^Reply /p' <<< "$OUT")"
expect_eq "OL-1b …each to its reply line" "1|1|1" "$(outg -c '^Reply \*\*D3: 1\*\* or \*\*D3: 2\*\*$')|$(outg -c '^Reply \*\*D1: 1\*\* or \*\*D1: 2\*\*$')|$(outg -c 'Reply "size-room `<n>`"')"
for f in 'D1.1=2' 'D1.1=2 D3.1=1 D9.1=1' 'D1.1=2 D1.1=2 D3.1=1' 'D1.1=2 D3.1=9' 'D1.1=2 D3.2=1'; do
  ol_rule $f; expect_eq "OL-3 AC-16.3 a reply short, over, twice, of no option or another round ($f) is refused in words, the log unchanged" "1|same|1" "$OL|$(outg -c 'REFUSED')"
done
for f in '' 'D1=2 D3=1' 'D1.1=2 D3.1='; do ol_rule $f; expect_eq "OL-3b …one with no round or answer ($f) is the usage error" "2|same" "$OL"; done
poke "$RN" decisions rule D1 --option 1; ol_put D4 --holds none; ol_rule D3.1=1 D1.1=2
expect_eq "OL-2 AC-16.2 one closed and another opened since the print: nothing is recorded, those open named" "1|same|1" "$OL|$(outg -c 'open now: D3.1, D4.1;')"
ol_rule D4.1=2 D3.1=1; expect_eq "OL-2b AC-16.2 answers in another order than printed each reach the decision they name" "0|written|D2=1 D1=1 D4=2 D3=1" "$OL|$(ol_ruled)"
ol_put D5 --holds none --grants 1=size-room:9; ol_put D6 --holds none --grants 1=size-room:8; ol_rule D5.1=1 D6.1=1
expect_eq "OL-4 AC-16.3 two answers that each set the room are refused, neither written" "1|same" "$OL"
ol_rule D5.1=2 D6.1=1; expect_eq "OL-4b …one of them alone sets it" "0|written|1" "$OL|$(grep -c '|key=size-room|.*|via=D6|' "$LN")"
ol_put D7 --holds none; ol_put D8 --holds none --grants 1=size-room:7; ol_rule D7.1=1 D8.1=1
expect_eq "OL-4c …and one over a room that stands" "1|same|1" "$OL|$(outg -c 'already holds a size room')"
printf '%s\n' 'run/v1|ev=decision|entry=Δ90|d=D90|verb=put|title=an old one|options=2|at=2026-10-05T10:02:00Z' \
  'run/v1|ev=ask|key=decide:D90|sent=-|title=reply to D90|prompt=D90 · an old one|answers=1;2|at=2026-10-05T10:02:00Z' >> "$LN"; seal_fixture "$PN" "$LN"
ol_open; expect_eq "OL-5 one put with no parts is listed; the answering command stands with no other question" '0|D7|D8|(decide:D90)|--all D7.1=`<k>` D8.1=`<k>` D90.1=`<k>`' "$OL"
poke "$RN" decisions
expect_eq "OL-6b AC-16.5 decisions prints every decision of the run: each ruled one with its reply, then each open one" \
  '0|D2 "1" D1 "1" D4 "2" D3 "1" D5 "2" D6 "1" D7 open, D8 open, D90 open,' "$RC|$(outg -oE '^D[0-9]+ · [^ ]+' | sed 's/ · / /' | paste -sd' ' -)"

section "§NO-ASK: an act easy to undo is done at once: it opens no ask, and its event holds who took it and how to undo it"
# fails-when: an act easy to undo asks, or is refused for want of a wording; its event names no one, or no way back;
# a drop is done with no why.
RNA="$(made_repo no-ask)"; NAP="$(s34_plan "$RNA" 4)"; NAL="$(run_log "$NAP")"
na_asks() { /usr/bin/grep -c '|ev=ask|' "$NAL" || :; }
NA_A="$(na_asks)"
while IFS='	' read -r na_cmd na_ev; do
  # shellcheck disable=SC2086  # the verb and its operands split on their spaces
  poke "$RNA" $na_cmd
  expect_eq "NA-1 $na_cmd acts (exit 0) with no question, its event holding who took it and its undo" "0|0|1" \
    "$RC|$(outg -c 'Ask them')|$(/usr/bin/grep -cF "|by=$GIT_AUTHOR_NAME|undo=" <<< "$(/usr/bin/grep -F "$na_ev" "$NAL")")"
done <<'NA'
task-add T5 --drop --why not-owed	|ev=drop|row=T5|why=not-owed|
instruct keep replies short --starter person	|ev=instruct|act=given|id=I1|said=keep replies short|
instruct dispose I1 file --starter person	|ev=instruct|act=disposed|id=I1|to=file|
instruct lift I1 --starter person	|ev=instruct|act=lifted|id=I1|
NA
expect_eq "NA-2 …and no act opened an ask, while each printed its way back" "$NA_A|yes" "$(na_asks)|$(outg -q 'instruct — undo: instruct <words>' && echo yes)"
RNU="$(made_repo no-ask-unread)"; NUP="$(s34_plan "$RNU" 4)"; poke "$RNU" task-add T5 --drop
expect_eq "NA-3 a drop with no why is refused (exit 2), its reason named, no drop written" "2|1|0" \
  "$RC|$(outg -c "task-add --drop takes --why")|$(/usr/bin/grep -c '|ev=drop|' "$(run_log "$NUP")")"

section "§EARLY-TICK: the tick says RELEASE-EARLY as advice beside its WAIT lines while an integrate row is open (wave-38 T3; REQ-1 AC-1.2; D20)"
# fails-when: the tick stays silent while a fact fails; it says RELEASE-EARLY on a settled run, or with no open
# integrate row; its line is not the library's own.
bound 180
et_plan() {
  ck_plan 8 "$1" '| T1 | 4 | build | the x writer | implementor | — | | 30 | REQ-1 | lib/x.sh | — | — | landed |' \
    "| T3 | 8 | integrate | merge into main | orchestrator | approval:release, approval:merge | | 10 | REQ-1 | — | — | — | $2 |"
  [ -z "${3:-}" ] || { /usr/bin/grep -v '^adrs: ' "$PCK" > "$PCK.t" && mv "$PCK.t" "$PCK"; seal_fixture "$PCK"; }
  new_roster "$RCK"
}
et_early() {  # [NAME=value...] -> ET_EARLY, release_early's line asked by hand, outside the poker, with those in its environment
  ET_EARLY="$( ( cd "$RCK" && env CLAUDE_CODE_SESSION_ID="$SID" "$@" bash -c '. "$1/loader.sh" && . "$1/release-early.sh" && release_early "$2"' _ "$SP_SCR/lib" "$PCK" ) 2>&1 )"
}
et_plan "$CK_GOOD" pending no-document
et_early
expect_eq "ET-0 precondition: release_early names the red check on this plan" "RELEASE-EARLY — current 7 --check: would refuse" "$ET_EARLY"
forget_digest "$RCK"
poke "$RCK" tick
expect_contains "ET-1 the tick says the library's line as advice, an integrate row open and current 7 --check red" \
  "poker: RELEASE-EARLY — current 7 --check: would refuse" "$OUT"
expect_contains "ET-1b …beside the integrate row's WAIT line" "poker: WAIT T3" "$OUT"
expect_eq "ET-1c …once" "1" "$(outg -c 'RELEASE-EARLY')"
et_plan "$CK_GOOD" pending
forget_digest "$RCK"
poke "$RCK" tick
expect_contains "ET-2 on a settled run the tick still says the integrate row's WAIT line" "poker: WAIT T3" "$OUT"
expect_absent "ET-2b …and no RELEASE-EARLY" "RELEASE-EARLY" "$OUT"
et_plan "$CK_GOOD" landed no-document
forget_digest "$RCK"
poke "$RCK" tick
expect_contains "ET-3 with no open integrate row the tick still answers" "poker:" "$OUT"
expect_absent "ET-3b …and says no RELEASE-EARLY, the red check notwithstanding" "RELEASE-EARLY" "$OUT"
# fails-when: a pass of the tick or a release approval starts `session-poker.sh judge` as a command of its own, where
# the poker judges steps 6 to 8 in its own process.
# A BASH_ENV prelude, read by every bash the pass starts, writes one line per start of the judge verb. It reads the
# process's own command line, since bash 3.2 sets no positional parameter before the prelude runs.
ET_TRACE="$TMPROOT/et-judge.trace"; ET_ENV="$TMPROOT/et-judge.env"
printf 'case "$(/bin/ps -o args= -p $$ 2>/dev/null)" in *"/session-poker.sh judge "*) printf "%%s\\n" "$$" >> %q ;; esac\n' \
  "$ET_TRACE" > "$ET_ENV"
et_starts() { /usr/bin/grep -c . "$ET_TRACE" 2>/dev/null || :; }
et_plan "$CK_GOOD" pending no-document
: > "$ET_TRACE"; et_early BASH_ENV="$ET_ENV"
expect_eq "ET-4 release_early by hand, outside the poker, starts the judge once and says the red check" \
  "1|RELEASE-EARLY — current 7 --check: would refuse" "$(et_starts)|$ET_EARLY"
forget_digest "$RCK"; : > "$ET_TRACE"
BASH_ENV="$ET_ENV" poke "$RCK" tick
expect_eq "ET-4b one pass of the tick says the library's line once and starts no judge command" \
  "1|0" "$(outg -c '^poker: RELEASE-EARLY — current 7 --check: would refuse$')|$(et_starts)"
: > "$ET_TRACE"
BASH_ENV="$ET_ENV" poke "$RCK" release-approval "$PCK"
expect_eq "ET-5 the release approval, early on the same red check, says it and starts no judge command" \
  "1|0" "$(outg -c '^RELEASE-EARLY — current 7 --check: would refuse$')|$(et_starts)"
unbound

section "§PERSON-OWES: once every other criterion is settled, the tick says once what each criterion the person approves still owes"
# fails-when: the tick says nothing, or says it while another criterion is open or again unchanged; a part owed is left
# out, or named once it stands; the release's facts answer otherwise.
bound 180
po() {  # <event>... -> PO: what a tick says once they are in the log
  local l; for l in "$@"; do printf 'run/v1|%s|at=2026-10-12T14:00:00Z\n' "$l"; done >> "$PO_LOG"; seal_fixture "$PCK"
  poke "$RCK" tick; PO="$(outg -o 'AC-1\.[0-9] — .* still owes .*' | sed 's/ — .* still owes /: /')"
}
po_page() { poke "$RCK" release-approval --preview "$PCK"; }
po_proof() { printf 'ev=proof|ac=%s|evidence=record/generic-evidence.md' "$1"; }
po_word() { printf 'ev=proof|kind=verdict|ac=%s|verdict=%s|head=%s|evidence=record/w35/evidence.md' "$1" "$2" "$CK_C"; }
ck_plan 5 "$CK_GOOD" '| T3 | 8 | integrate | merge | orchestrator | approval:merge | | 10 | REQ-1 | — | — | — | pending |' \
  '| T4 | 9 | close | close | orchestrator | T3 | | 10 | AC-1.3 | — | — | — | pending |'
sed 's/| AC-1\.1 | hermetic |/| AC-1.1 | human |/' "$PCK" > "$PCK.t" && mv "$PCK.t" "$PCK"
printf '| REQ-1 | other | AC-1.%s | hermetic | `tests/b.test.sh` | it is wrong |\n' 2 3 >> "$PCK"
PO_LOG="$(plan_fixture_log "$PCK")"; /usr/bin/grep -v '|ac=AC-1\.1|' "$PO_LOG" > "$PO_LOG.t" && mv "$PO_LOG.t" "$PO_LOG"
new_roster "$RCK"; po "$(po_word AC-1.2 UNVERIFIABLE)"; PO_1="$(outg -c '^poker: WAIT T3')|$PO"; po "$(po_proof AC-1.2)"
expect_eq "PO-1 the tick says nothing of it while another is unproved, nor while that one is proved and not confirmed" "1||" "$PO_1|$PO"
po "$(po_word AC-1.2 CONFIRMED)"; PO_1="$PO"; po
expect_eq "PO-2 AC-21.1 with every other settled but the close's it says what the person's owes, once" \
  "AC-1.1: its proof, the auditor's word on its proof, the person's confirmation|" "$PO_1|$PO"
po "$(po_proof AC-1.1)" "$(po_word AC-1.1 UNVERIFIABLE)"; po_page
expect_eq "PO-3 a part met is dropped, a verdict that does not confirm is named, and the release's facts say the same" \
  "AC-1.1: the auditor's word on its proof (now UNVERIFIABLE), the person's confirmation|1" "$PO|$(outg -cF "AC-1.1 (fixture), which still owes ${PO#*: }")"
sed 's/^rigor: double/rigor: single/; /^adrs: /d' "$PCK" > "$PCK.t" && mv "$PCK.t" "$PCK"; po; po_page
expect_eq "PO-4 at single rigor it owes no auditor's word, and facts asked early count it as awaiting, not proved" "AC-1.1: the person's confirmation|1" \
  "$PO|$(outg -c '❔ acceptance — 1 of 2 .*yours, counted apart: 0 of 1 criterion proved; 1 awaiting your confirmation')"
rm -f "$RCK/.bionic/tmp/line-told-$SID.state"; po 'ev=approval|key=AC-1.1|by=Pat|said=looks right'; po_page
expect_eq "PO-5 confirmed, it owes nothing" "|1" "$PO|$(outg -c 'yours, counted apart: 1 of 1 criterion proved; 1 confirmed by you')"
unbound

section "§ORDER: the tick orders dispatch — FILL offers the longest remaining chain first, the gate line prints the width the gate answers each open landing, and SPLIT is a decision line only while width idles (wave-38 T7; REQ-6 AC-6.5; D22)"
# fails-when: FILL names T1 ahead of T3; the writer gap of one keeps T1; the gate line names no widths, puts a
# younger landing ahead of an older, or answers it more than 0; SPLIT? stays on the CHAIN line or prints on a full fill.
OR_LIB="$SP_SCR/lib"
ROR="$(make_repo order)"; new_roster "$ROR"
or_plan() {
  s47_plan "$ROR" "$1" \
    "| T1 | 4 | build | the short chain's head | implementor | — | 10 | REQ-x | payload/a.sh | pending | |" \
    "| T2 | 4 | build | the short chain's tail | implementor | T1 | 10 | REQ-x | payload/a2.sh | pending | |" \
    "| T3 | 4 | build | the long chain's head | implementor | — | 30 | REQ-x | payload/b.sh | pending | |" \
    "| T4 | 4 | build | the long chain's middle | implementor | T3 | 40 | REQ-x | payload/c.sh | pending | |" \
    "| T5 | 4 | build | the long chain's tail | implementor | T4 | 50 | REQ-x | payload/d.sh | pending | |" \
    "| T6 | 4 | build | alone, tying T1's chain | implementor | — | 20 | REQ-x | payload/e.sh | pending | |" >/dev/null
}
or_gate() { s47_lines gate | sed -n 's/^.* widths: //p'; }   # -> the gate line's widths field
or_fill() { outg -m1 '^poker: FILL T'; }   # -> the FILL line, never its "FILL —" sentence
or_lease() {
  bash -c '. "$1/gate.sh" && gate_landing_open "$2" "$3"' _ "$OR_LIB" "$1" "$$" >/dev/null
}
or_ask() { bash -c '. "$1/gate.sh" && gate_width_ask "$2"' _ "$OR_LIB" "$1"; }   # <landing key> -> the gate's answer

or_plan 8
poke_pressure "$ROR" 8192 1.0 tick
expect_eq "OR-0 the tick over the two-chain table exits 0" "0" "$RC"
expect_nonempty "OR-0b precondition: the extractor reads the FILL line" "$(or_fill)"
expect_eq "OR-1 AC-6.5 FILL names the longest-chain row first: T3 (120 min), then T1 and T6 (20 each, by id), where table order is T1 T3 T6" \
  "poker: FILL T3 T1 T6" "$(or_fill)"
expect_eq "OR-2 the CHAIN line is the long chain by hand, 30 + 40 + 50, and carries no SPLIT? (it moved to its own decision line)" \
  "poker: CHAIN T3→T4→T5 (120 min)" "$(s47_lines CHAIN)"

or_plan 1
poke_pressure "$ROR" 8192 1.0 tick
expect_eq "OR-4 AC-6.5 a writer gap of one (cap 1) offers T3, never table-first T1" "poker: FILL T3" "$(or_fill)"
expect_absent "OR-5 …and the fill is full, so no SPLIT decision is printed (OR-4 read this same output)" "poker: SPLIT " "$OUT"
expect_eq "OR-5b …and the CHAIN line is the same chain, no SPLIT? on it" "poker: CHAIN T3→T4→T5 (120 min)" "$(s47_lines CHAIN)"

rm -rf "$BIONIC_GATE_DIR/leases"
or_plan 8
poke_pressure "$ROR" 8192 1.0 tick
expect_nonempty "OR-6 precondition: the gate line is printed" "$(s47_lines gate)"
expect_eq "OR-6b no lease open: the gate line ends widths: none" "none" "$(or_gate)"
# Three leases, opened in reverse name order, so file order is not age order: LC is the oldest.
or_lease or:w01:LC; or_lease or:w01:LB; or_lease or:w01:LA
# The widths are a gate reading, as the cores in use are: they move no digest, so each tick below forgets it to print in full.
expect_eq "OR-7 precondition: the gate's writer opened three lease files" "3" "$(ls "$BIONIC_GATE_DIR/leases/" | /usr/bin/grep -c '\.lease$' | tr -d ' ')"
OR_N="$(or_ask or:w01:LC)"
expect_eq "OR-7b precondition: the gate answers LC 2 by hand (8 cores at share 80 less the default reserve of 1 is 5.4; 1.0 in use plus 1.61 a run: 2.61 and 4.22 fit, 5.83 does not) and LB, by the room alone, the same 2" \
  "2|2" "$OR_N|$(or_ask or:w01:LB)"
forget_digest "$ROR"; poke_pressure "$ROR" 8192 1.0 tick
expect_eq "OR-8 AC-6.5 the gate line prints each open landing in age order with its own width, the room's answer for each" \
  "or:w01:LC=2,or:w01:LB=2,or:w01:LA=2" "$(or_gate)"
expect_regex "OR-8b …on the one gate line, after room=" '^poker: gate share=.* room=(yes|no) widths: or:w01:LC=2,' "$(s47_lines gate)"
OR_TAB="$( . "$OR_LIB/gate.sh" && IFS='	' read -r w <<< "$(gate_width_ask or:w01:LB)" && printf '%s' "$w" )"
expect_eq "OR-8c a gate read under a tab IFS answers LB, beside the others, its own width and keeps all three leases" \
  "2|3" "$OR_TAB|$(ls "$BIONIC_GATE_DIR/leases/" | /usr/bin/grep -c '\.lease$' | tr -d ' ')"
rm -rf "$BIONIC_GATE_DIR/leases"

# With no writer row ready the gate is still asked once, so the line and the turn end carry the machine's room.
or_idle() { s47_plan "$ROR" 8 \
    "| T1 | 4 | build | holds the only other row | implementor | — | 10 | REQ-x | payload/a.sh | active | |" \
    "| T2 | 4 | build | waits on the active T1 | implementor | T1 | 10 | REQ-x | payload/a2.sh | pending | |" \
    "| T3 | 4 | build | on T1 | implementor | T1 | 5 | REQ-x | payload/t.sh | pending | |" \
    "| T4 | 4 | build | on T3 | implementor | T3 | 5 | REQ-x | payload/b.sh | pending | |" \
    "| T5 | 4 | build | on T2 | implementor | T2 | 5 | REQ-x | payload/c.sh | pending | |" >/dev/null; }
or_log() { run_log "$ROR/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"; }
or_room() { awk -F'|' '$2 == "ev=room" { print $3 "|" $4 "|" $5 }' "$(or_log)"; }
or_nofill() { outg -m1 '^poker: no FILL — width='; }
or_idle
poke_pressure "$ROR" 8192 1.0 tick
expect_eq "OR-9 a gate with room and no writer row ready: the width is one more than occupied, not occupied" \
  "poker: no FILL — width=1 occupied=0 gap=1, and no pending task is ready." "$(or_nofill)"
expect_eq "OR-10 WIDTH with room, rows waiting" \
  "poker: WIDTH T2,T3,T4,T5 — chain T1→T2→T5 (25 min); split: T2" "$(s47_lines WIDTH)"
OR_R="$(or_room)"; for _ in 1 2; do BIONIC_WATCH_FACTS="$ROR/f" poke "$ROR" tick; done
expect_eq "OR-10b only a pass writes room, once" "|free=1|waiting=4|running=0" "$OR_R|$(or_room)"
expect_regex "OR-10b.a …and the room it wrote carries the width key the pass asked" '^[0-9]+-[0-9]+$' \
  "$(awk -F'|' '$2 == "ev=room" { print $6 }' "$(or_log)" | sed -n '1s/^key=//p')"
add_row "$ROR" name=res-or agent_id=aresor subagent_type=bionic:researcher plan="$ROR/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
forget_digest "$ROR"; BIONIC_PROBE_BUSY_CORES=7.0 poke "$ROR" tick
expect_regex "OR-9b precondition: the gate is full (room=no) on the same plan" '^poker: gate .* room=no ' "$(s47_lines gate)"
expect_eq "OR-9c the gate full and no writer row ready: the width is occupied and the gap 0" \
  "poker: no FILL — width=0 occupied=0 gap=0, and no pending task is ready." "$(or_nofill)"
expect_eq "OR-10c gate full: no WIDTH" "" "$(s47_lines WIDTH)"
BIONIC_WATCH_FACTS="$ROR/f" BIONIC_PROBE_BUSY_CORES=7.0 poke "$ROR" tick
expect_eq "OR-10d room moved" "free=0|waiting=4|running=0" "$(or_room | tail -1)"
OR_FGW="$(bash -c '. "$1/fill.sh"; gate_room() { printf "room=yes\n"; }; fill_gate_width 2 0 0 8' _ "$OR_LIB")|$(bash -c '. "$1/fill.sh"; gate_room() { return 1; }; fill_gate_width 2 0 0 8' _ "$OR_LIB")"
expect_eq "OR-9d fill_gate_width, the stop wall's width too, asks once at want 0: a yes adds one, a no adds none" "3|2" "$OR_FGW"

# A row returned after its writer stopped goes back to pending in its own tree: FILL offers it, no wake names the
# stopped writer, and the next writer's brief carries the return's reason and log. A writer still up is told.
# fails-when: the returned wake still names the row's first writer and the row stays active.
bound 120
RRF="$(make_repo return-fresh)"
( cd "$RRF" && printf '.bionic\n' > .gitignore && git add .gitignore && git commit -qm base && git checkout -q -b wave/01-fixture ) >/dev/null 2>&1
PRF="$(plan_fixture "$RRF/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave \
  "| T1 | 4 | build | Return the row. A fresh writer takes it. · complexity: complex | — | — | — | 30 | REQ-1 | lib/r.sh | — | — | pending |")"
RF_LOG="$(plan_fixture_log "$PRF")"; bind_marker "$RRF" "$PRF"; new_roster "$RRF"
RF_TREE="$RRF/.worktrees/99-01-T1"; RF_BRIEFS="$RRF/.bionic/docs/record/wave-01-fixture/briefs"; RF_RLOG="line/T1-a.test.sh-0123456789ab.log"
poke "$RRF" start T1 first-T1
git -C "$RF_TREE" commit -q --allow-empty -m one
add_row "$RRF" name=first-T1 agent_id=af1 row=T1 plan="$PRF" launched_at="$(iso_ago 600)"
printf 'run/v1|ev=%s|at=%s\n' "dispatch|row=T1|name=first-T1|session=$SID" "$(iso_ago 600)" \
  "ready|row=T1|commit=$(git -C "$RF_TREE" rev-parse HEAD)|tree=$RF_TREE" "$(iso_ago 300)" \
  "returned|row=T1|why=red|detail=$RF_RLOG|log=$RF_RLOG" "$(iso_ago 200)" >> "$RF_LOG"; seal_fixture "$PRF" "$RF_LOG"
rf_back() { /usr/bin/grep -c '|ev=cancel|of=dispatch|row=T1|name=first-T1|' "$RF_LOG"; }
forget_digest "$RRF"; poke "$RRF" tick
expect_eq "OR-11 precondition: the start of the row's first writer made its tree" "wt/99-01-T1" "$(git -C "$RF_TREE" rev-parse --abbrev-ref HEAD 2>&1)"
expect_eq "OR-11a a writer still up is told its row's return, and the row is not taken back" \
  "poker: RETURNED T1 red $RF_RLOG|0" "$(s47_lines RETURNED)|$(rf_back)"
ack_rows "$RRF" first-T1
forget_digest "$RRF"; poke "$RRF" tick
expect_eq "OR-11b its stop acked, the row goes back once, in its own tree, no return owed, and FILL offers it" \
  "|1|wt/99-01-T1|poker: FILL T1" "$(s47_lines RETURNED)|$(rf_back)|$(git -C "$RF_TREE" rev-parse --abbrev-ref HEAD 2>&1)|$(or_fill)"
poke "$RRF" start T1 T1-r1
expect_eq "OR-11c the fresh writer's brief holds the return's reason and log" \
  "Returned: red · log $RF_RLOG" "$(/usr/bin/grep '^Returned: ' "$RF_BRIEFS/T1-r1.md" 2>&1)"
expect_eq "OR-11d …and names no stopped writer, where the first writer's own brief names it" \
  "0|1" "$(/usr/bin/grep -c first-T1 "$RF_BRIEFS/T1-r1.md")|$(/usr/bin/grep -c -m1 first-T1 "$RF_BRIEFS/first-T1.md")"
add_row "$RRF" name=T1-r1 agent_id=af2 row=T1 plan="$PRF" launched_at="$(iso_ago 100)"
printf 'run/v1|ev=dispatch|row=T1|name=T1-r1|session=%s|at=%s\n' "$SID" "$(iso_ago 100)" >> "$RF_LOG"; seal_fixture "$PRF" "$RF_LOG"
forget_digest "$RRF"; poke "$RRF" tick
expect_eq "OR-11e the fresh writer up, the return its brief holds is owed to no one and taken back no more" \
  "|1|0" "$(s47_lines RETURNED)|$(rf_back)|$(outg -c '^poker: BACK ')"
printf 'run/v1|ev=%s|at=%s\n' "ready|row=T1|commit=$(git -C "$RF_TREE" rev-parse HEAD)|tree=$RF_TREE" "$(iso_ago 50)" \
  "returned|row=T1|why=refused|log=line/T1-b.log" "$(iso_ago 10)" >> "$RF_LOG"; seal_fixture "$PRF" "$RF_LOG"
forget_digest "$RRF"; poke "$RRF" tick
expect_eq "OR-11f …and a return after its dispatch is told to it" "poker: RETURNED T1 refused line/T1-b.log" "$(s47_lines RETURNED)"
unbound

section "§QUIET-LANDING: silence names no row, and the overdue arm reads the row's live landing carrier and the gate's open request for its agent first (wave-39 T22; REQ-16 AC-16.1; REQ-19 AC-19.1)"
# fails-when: a silent row inside its time NOTIFYs; an overdue row with a live carrier or an open request is said silent,
# or not said; a carrier or a request of ANOTHER agent masks this row.
QL_LIB="$SP_SCR/lib"
bound 180
QL_PIDS=""
RQL="$(make_repo quiet-landing)"; new_roster "$RQL"
QL_PLAN="$(wave_plan_at "$RQL" 'epic-99-fixture/wave-01-fixture.plan.md' "-" \
  "| T1 | 4 | build | the writer's row | implementor | — | 60 | REQ-x | a.sh | active |")"
QL_REC="$(bash -c '. "$1/line.sh" && line_record "$2"' _ "$QL_LIB" "$QL_PLAN")"
QL_PROG="$RQL/progress-w1.md"
printf 'working\n' > "$QL_PROG"; backdate "$QL_PROG" 3000   # 10 cadences old
add_row "$RQL" name=w1 agent_id=aquiet-one-bbbbbbbbbbbbbbbb deliverable="$RQL/absent-w1.md" \
  duration="4 hours" launched_at="$(iso_ago 3600)" progress="$QL_PROG" cadence="5 minutes"
ql_sleeper() {
  sleep 600 & local p=$!
  QL_PIDS="$QL_PIDS $p"
  QL_CAR="${p}:$(bash -c '. "$1/slots.sh" && _slots_since "$2"' _ "$QL_LIB" "$p")"
}
ql_ready() {
  bash -c '. "$1/line.sh" && line_event "$2" ready row=T1 "name=$3" "commit=$(printf "c%.0s" $(seq 40))" branch=wt/T1 tree=/x/T1 suites=none debt=none "carrier=$4"' \
    _ "$QL_LIB" "$QL_PLAN" "$1" "$2"
}
ql_clear() { rm -f "$(run_log "$QL_PLAN")"; rm -rf "$BIONIC_GATE_DIR/requests"; mkdir -p "$BIONIC_GATE_DIR/requests"; }
ql_tick() { forget_digest "$RQL"; poke_pressure "$RQL" 8192 1.0 tick; }
ql_decision() { printf '%s\n' "$OUT" | sed -n 's/^.*|decision=\([A-Z]*\)|.*$/\1/p' | head -1; }
ql_work() { printf '%s\n' "$OUT" | /usr/bin/grep -c '^poker: OVERDUE — at work past declared duration: w1: its run is live '; }
ql_rows() { printf '%s\n' "$OUT" | sed -n 's/^.*|rows=\([^|]*\).*$/\1/p' | head -1; }
# ql_live <name> -> live or none: hooks/poker/tick.sh row_live_run over the name's last roster row. Whether a carrier or a
# gate request is the row's own is that one function's rule, so it is asked without a tick; QL-6c keeps the overdue
# arm's own call of it tested.
ql_live() {
  bash -c 'say() { :; }; . "$1/loader.sh" && bionic_need fields.sh line_field && bionic_need gate.sh gate_asked \
      && bionic_need worktree.sh _wt_proofs_path && . "$2/roster.sh" && . "$2/tick.sh" || exit 9
    REPO_REAL="$3"; POKER_RUN_PLAN="$4"; SESSION_ID="$5"; TICK_CARRIERS=""; TICK_CARRIERS_READ=no
    if row_live_run "$6"; then echo live; else echo none; fi' \
    _ "$QL_LIB" "$BIONIC_HOOKS_DIR/poker" "$(cd "$RQL" && pwd -P)" "$QL_PLAN" "$SID" \
    "$(/usr/bin/grep -F "|name=$1|" "$(roster_of "$RQL")" | tail -1)" 2>&1
}

ql_clear
ql_tick
expect_eq "QL-1 an agent in its turn, its notes ten cadences old, inside its time: the tick is QUIET and names no row" \
  "QUIET|" "$(ql_decision)|$(ql_rows)"

add_row "$RQL" name=w1 agent_id=aquiet-one-bbbbbbbbbbbbbbbb deliverable="$RQL/absent-w1.md" \
  duration="1 minute" launched_at="$(iso_ago 3600)" progress="$QL_PROG" cadence="5 minutes"
ql_clear; ql_tick
expect_eq "QL-5 precondition: a row past its declared duration with no carrier is NOTIFY (the overdue arm)" \
  "NOTIFY|w1" "$(ql_decision)|$(ql_rows)"
expect_contains "QL-5b …by the overdue arm's own detail" "past declared duration" "$OUT"
expect_eq "QL-5a …and row_live_run finds no live run for w1 (no carrier, no request)" "none" "$(ql_live w1)"
ql_sleeper; ql_ready w1 "$QL_CAR"
expect_eq "QL-5c the same overdue row with a live carrier: row_live_run finds its live run, which keeps the overdue arm quiet" "live" "$(ql_live w1)"

QL_DLOG="${QL_REC%/*}/line/T1.check.log"
ql_queued() {
  bash -c '. "$1/line.sh" && line_event "$2" ready row=T1 "name=$3" "commit=$(printf "c%.0s" $(seq 40))" branch=wt/T1 tree=/x/T1 suites=none debt=none ${4:+"$4"}' \
    _ "$QL_LIB" "$QL_PLAN" "$1" "${2:-}"
  mkdir -p "${QL_DLOG%/*}" && : >> "$QL_DLOG"
}
# fails-when: the tick starts a check again for an open entry whose last check stopped at its commit (QL-8b).
ql_stopped() { printf '%s\n' "carry T1 $1" "stopped: T1 $1 — its return could not be recorded; no check starts for it again at this commit" "carried T1 rc=2" > "$QL_DLOG"; }
QL_OWED="$TMPROOT/ql.owed"; QL_C="$(printf "c%.0s" $(seq 40))"
ql_owed() { awk -F'\t' '$1 == "NOT-LANDED" { print $1, $2, $4 }' "$QL_OWED" 2>/dev/null; }
ql_clear; ql_queued w1 "sid=$SID"; ql_stopped "$QL_C"; rm -f "$QL_DLOG.pid" "$QL_OWED"
BIONIC_WATCH_OWED="$QL_OWED" ql_tick
expect_eq "QL-8 an entry ready queued for w1, naming its session and no carrier: said at work — open is present" "1" "$(ql_work)"
expect_eq "QL-8b …its check log ends stopped at the entry's commit: the tick starts no check, and owes one NOT-LANDED naming T1 and the commit" \
  "|NOT-LANDED T1 ${QL_C:0:12}" "$(cat "$QL_DLOG.pid" 2>/dev/null)|$(ql_owed)"
expect_contains "QL-8b …saying why and what repairs it" "NOT-LANDED T1 — its check stopped: its return could not be recorded (" "$OUT"
BIONIC_WATCH_OWED="$QL_OWED" ql_tick
expect_eq "QL-8e …a second tick starts none and owes the same key again, nothing new" "|2 1" \
  "$(cat "$QL_DLOG.pid" 2>/dev/null)|$(ql_owed | grep -c .) $(ql_owed | sort -u | grep -c .)"
ql_stopped "$(printf "d%.0s" $(seq 40))"
ql_tick
QL_DP="$(cat "$QL_DLOG.pid" 2>/dev/null)"
expect_contains "QL-8f …its log stopped at another commit: with no check alive the tick starts one for the open entry" "CHECK T1 — no check was running for its open entry; pid ${QL_DP:-none} checks it now" "$OUT"
kill -KILL -- "-$QL_DP"; while kill -0 "$QL_DP" 2>/dev/null; do sleep 0.1; done   # alive, it writes the record below
ql_clear; rm -f "$QL_DLOG.pid"; ql_queued w1
ql_tick
expect_eq "QL-8c an entry naming neither its session nor a carrier is no live run: NOTIFY, naming w1" \
  "NOTIFY|w1|0" "$(ql_decision)|$(ql_rows)|$(ql_work)"
expect_eq "QL-8d …and the tick starts no check for it" "0|" "$(printf '%s\n' "$OUT" | grep -c 'CHECK T1 ')|$(cat "$QL_DLOG.pid" 2>/dev/null)"

ql_clear
ql_ask() {
  ( BIONIC_GATE_AGENT="$1" CLAUDE_CODE_SESSION_ID="$SID" bash -c '. "$1/gate.sh" && gate_ask work ql-fixture.test.sh --within 5 >/dev/null 2>&1; sleep 600' _ "$QL_LIB" ) &
  QL_PIDS="$QL_PIDS $!"
  local i=0
  while [ "$i" -lt 100 ] && ! /usr/bin/grep -qs "^who=${SID}:$1\$" "$BIONIC_GATE_DIR"/requests/[0-9]* 2>/dev/null; do sleep 0.1; i=$((i + 1)); done
}
ql_ask w1
expect_nonempty "QL-6 precondition: the gate holds a request whose who is this session's w1" \
  "$(/usr/bin/grep -ls "^who=${SID}:w1\$" "$BIONIC_GATE_DIR"/requests/[0-9]* 2>/dev/null | head -1)"
expect_eq "QL-6b precondition: the record holds no carrier (no file)" "no" "$([ -f "$(run_log "$QL_PLAN")" ] && echo yes || echo no)"
ql_tick
expect_eq "QL-6c an open gate request for w1 and no carrier: the tick says it at work" "1" "$(ql_work)"
expect_eq "QL-6d …which row_live_run answers as w1's live run" "live" "$(ql_live w1)"
ql_clear; ql_ask w2
expect_eq "QL-7 an open request for another agent, w2, masks nothing: row_live_run finds no live run for w1" "none" "$(ql_live w1)"

add_row "$RQL" name='w 1'; ql_clear; ql_ask w_1
expect_eq "QL-9 w 1" live "$(ql_live 'w 1')"

for QL_P in $QL_PIDS; do kill "$QL_P" 2>/dev/null; wait "$QL_P" 2>/dev/null; done
ql_clear
unbound

section "§NOTREADY: a row reading an unruled decision or waiting on an open row is not ready: the tick prints its WAIT and offers FILL only for a row that waits on nothing, an open order offers none, and the wall ends the turn"
NR_REC=".bionic/docs/record/wave-01-fixture/T2-held.md"
RNR="$(make_repo notready)"; new_roster "$RNR"
NR_P="$(s47_plan "$RNR" 8 \
  "| T1 | 4 | build | reads a ruling | implementor | approval:D3 | 10 | REQ-x | payload/a.sh | pending | |" \
  "| T2 | 4 | build | the open row | implementor | — | 10 | REQ-x | $NR_REC, payload/b.sh | active | |" \
  "| T3 | 4 | build | waits on T2 | implementor | T2 | 10 | REQ-x | payload/c.sh | pending | |" \
  "| T4 | 4 | build | waits on nothing | implementor | — | 10 | REQ-x | payload/d.sh | pending | |")"
NR_LOG="$(run_log "$NR_P")"
nr_led() { /usr/bin/grep '^run/v1|ev=stop|' "$NR_LOG" 2>/dev/null | tail -1; }
poke_pressure "$RNR" 8192 1.0 tick
expect_eq "NR-0 the tick over the table exits 0" "0" "$RC"
expect_eq "NR-1 FILL names only the row that waits on nothing" "poker: FILL T4" "$(nr_fill)"
expect_contains "NR-2 the row reading the unruled D3 prints its WAIT, naming the read" "poker: WAIT T1 — approval:D3" "$OUT"
expect_contains "NR-3 the row waiting on the open T2 prints its WAIT, naming it" "poker: WAIT T3 — waits for T2 (active)" "$OUT"
expect_absent "NR-4 …and the tick prints no decline (NR-1 read this same output)" "decline" "$OUT"
s31_carry "$RNR"
expect_eq "NR-5 the control: T4 ready and nothing launched, the wall refuses the turn" "duty" "$(s31_decision)"
expect_contains "NR-5b …naming T4 alone" "ready with room: T4 " "$(s31_reason)"

printf 'run/v1|ev=dispatch|row=T4|name=implementor|at=2026-10-04T00:30:00Z\n' >> "$NR_LOG"
seal_fixture "$NR_P" "$NR_LOG"
forget_digest "$RNR"; poke_pressure "$RNR" 8192 1.0 tick
expect_contains "NR-6 precondition: the waits still print" "poker: WAIT T1 — approval:D3" "$OUT"
expect_eq "NR-6b …and no row is offered" "" "$(nr_fill)"
s31_carry "$RNR"
expect_contains "NR-7 meta: the wall read the turn, its stop event is there" "run/v1|ev=stop|" "$(nr_led)"
expect_contains "NR-7b …and no ready row was idle" "|idle=|" "$(nr_led)"
expect_eq "NR-7c the wall ends the turn" "" "$(s31_decision)"

printf 'run/v1|ev=%s|at=%s\n' 'cancel|of=dispatch|row=T4|name=implementor' 2026-10-19T23:59:00Z 'order|act=given|said=hold the fleet while I read' 2026-10-20T00:00:00Z >> "$NR_LOG"
seal_fixture "$NR_P" "$NR_LOG"
forget_digest "$RNR"; poke_pressure "$RNR" 8192 1.0 tick
expect_contains "NR-8 under an open order the tick says so, quoting the words" \
  "no FILL — an order of the user stands: given 2026-10-20T00:00:00Z \"hold the fleet while I read\"" "$OUT"
expect_eq "NR-8b …and offers no row" "" "$(nr_fill)"
s31_carry "$RNR"
expect_eq "NR-8c …and the wall ends the turn" "" "$(s31_decision)"
printf 'run/v1|ev=order|act=lifted|said=hold the fleet while I read|at=2026-10-20T00:30:00Z\n' >> "$NR_LOG"
seal_fixture "$NR_P" "$NR_LOG"
forget_digest "$RNR"; poke_pressure "$RNR" 8192 1.0 tick
expect_eq "NR-9 the control: the order lifted, T4 is offered again" "poker: FILL T4" "$(nr_fill)"

section "§EARLY-CHANGE: an approval an early yes gave holds for its task at the sum its grant holds, so the task changed waits, asked again"
REC="$(make_repo early-change)"; new_roster "$REC"; EC_P="$(s34_plan "$REC" 4)"; EC_L="$(run_log "$EC_P")"
ec() { ta_put "$EC_P" "| T5 | 4 | build | $1 | approval:web | 10 | REQ-x | a.sh | — |"; }
et() { forget_digest "$REC"; poke_pressure "$REC" 8192 1.0 tick; }
ec x; BIONIC_NOW_EPOCH=1767261720 poke "$REC" standing give approval:web; poke "$REC" approve standing.1; et; et
expect_eq "EC-1 the early yes gives web, and T5 fills" "1|poker: FILL T5" "$(grep -c '|key=web|by=standing.1|' "$EC_L")|$(nr_fill)"
ec y; et
expect_eq "EC-2 T5 changed waits, asked again" "|1" "$(nr_fill)|$(grep -c '|key=approve:web|sent=-|' "$EC_L")"

section "§STEP: the approval line alone readies nothing: a plan at current: 2 that carries approved-by: offers no FILL and the wall ends the turn; at current: 4 the same table fills"
RST="$(make_repo step)"; new_roster "$RST"
ST_P="$(s47_plan "$RST" 8 "| T1 | 4 | build | ready from step 4 | implementor | — | 10 | REQ-x | payload/a.sh | pending | |")"
st_at() { bash -c '. "$1/proof.sh" && proof_step_event "$2" "$3"' _ "$SP_SCR/lib" "$ST_P" "$1"; }
st_ready() { bash -c '. "$1/units.sh" && units_ready "$2" 4' _ "$SP_SCR/lib" "$ST_P" 2>/dev/null; }
st_at 2
expect_eq "ST-0 precondition: the run is at step 2" "n=2" "$(bash "$SP_SCR/reader.sh" "$ST_P" step | head -1)"
expect_contains "ST-0b precondition: …and its log carries the plan's approval" "|ev=approval|key=step3|" "$(cat "$(plan_fixture_log "$ST_P")")"
poke_pressure "$RST" 8192 1.0 tick
expect_eq "ST-1 the tick at current: 2 exits 0" "0" "$RC"
expect_contains "ST-1b …says the step holds the fill" "no FILL — plan at current: 2" "$OUT"
expect_eq "ST-1c …and offers no row" "" "$(nr_fill)"
s31_carry "$RST"
expect_eq "ST-2 the wall at current: 2 ends the turn" "" "$(s31_decision)"
expect_eq "ST-3 the table reader at current: 2 names no ready row" "" "$(st_ready)"
st_at 4; forget_digest "$RST"
poke_pressure "$RST" 8192 1.0 tick
expect_eq "ST-4 at current: 4 the same table fills" "poker: FILL T1" "$(nr_fill)"
s31_carry "$RST"
expect_eq "ST-5 …the wall refuses the turn that left it" "duty" "$(s31_decision)"
expect_eq "ST-6 …and the table reader names T1" "T1" "$(st_ready)"

section "§TSENTENCE: task-add writes a Tasks cell as typed, with no sentence after its title or a backticked one"
# fails-when: a verb refuses a cell for its sentences, or writes other words than were typed.
bound 180
RTS="$(made_repo tsentence)"
PTS="$(s34_plan "$RTS" 5)"
ts_row() {
  /usr/bin/grep "^| $1 |" "$PTS"
}

ta_add "$RTS" T7 7 doc 'Release the fixture. The fixture ships as one release. The entry names `CHANGELOG.md`.' bionic:implementor 'T5' 30 REQ-1 '—'
expect_eq "TSENT-1 task-add writes a cell that opens on its title and a plain sentence (exit 0)" "0" "$RC"
expect_contains "TSENT-1b …the cell as typed, its detail's backtick too" \
  '| T7 | 7 | doc | Release the fixture. The fixture ships as one release. The entry names `CHANGELOG.md`. |' "$(ts_row T7)"
ta_add "$RTS" T8 7 doc 'Release the fixture.' bionic:implementor 'T5' 30 REQ-1 '—'
expect_eq "TSENT-2 a cell of a title alone is written (exit 0), as typed" "0|1" "$RC|$(ts_row T8 | /usr/bin/grep -c '| Release the fixture. |')"
ta_add "$RTS" T9 7 doc 'Release the fixture. The fixture ships `v2` as one release.' bionic:implementor 'T5' 30 REQ-1 '—'
expect_eq "TSENT-3 a cell whose first sentence carries a backtick is written (exit 0), as typed" "0|1" \
  "$RC|$(ts_row T9 | /usr/bin/grep -c '| Release the fixture. The fixture ships `v2` as one release. |')"

unbound

section "§TASK-TITLE: task-add writes a title of any length where it is typed, the born suffix after its sentence, and a row it adds ends on one line naming the task-list entry the turn owes, by its title"
# fails-when: a verb refuses a title for its length, writes the born tag before the sentence, or ends on another line.
bound 180
RCP="$(made_repo cap)"
PCP="$(s34_plan "$RCP" 5)"
CP_T40="Forty columns of title, and none of it cut"; CP_T40="${CP_T40:0:40}"
cp_row() { /usr/bin/grep "^| $1 |" "$PCP"; }
# called_cause <repo> <plan> <file> -> CC_ID: the one cause, S2 on, of a registered reading, called to be fixed
called_cause() {
  local h l; h="$(git -C "$1" rev-parse HEAD)"; l="$(plan_fixture_log "$2")"; CC_ID="record/wave-01-fixture/$3#1"
  mkdir -p "$1/.bionic/docs/record/wave-01-fixture"
  fr_causes "$h" "$h" evidence flag piece 'S2 on no lib/cc.sh:1' > "$1/.bionic/docs/${CC_ID%#1}"
  { fr_proof "$h" "${CC_ID%#1}" evidence flag piece 2026-10-20T00:00:00Z; fr_call "$CC_ID" fix orchestrator 2026-10-20T00:30:00Z; } >> "$l"
  seal_fixture "$2" "$l"
}
expect_eq "CAP-0 precondition: the title is 40 columns" "40" "${#CP_T40}"

ta_add "$RCP" T7 7 doc "${CP_T40}. The fixture ships as one release." bionic:implementor 'T5' 30 REQ-1 '—'
expect_eq "CAP-1 task-add writes a title of 40 columns (exit 0)" "0" "$RC"
expect_contains "CAP-1b …the cell as typed" "| T7 | 7 | doc | ${CP_T40}. The fixture ships as one release. |" "$(cp_row T7)"
called_cause "$RCP" "$PCP" cap.md
ta_add "$RCP" T8 7 doc "${CP_T40}. The fixture ships as one release." bionic:implementor 'T5' 30 REQ-1 '—' --born "$CC_ID"
expect_eq "CAP-3d the same cell with the born tag is admitted (exit 0)" "0" "$RC"
CP_BORN_LAST="$(printf '%s\n' "$OUT" | tail -1)"
expect_contains "CAP-3e …with the tag written after the sentence" "| T8 | 7 | doc | ${CP_T40}. The fixture ships as one release. · born: review" "$(cp_row T8)"


# fails-when: task-add ends on anything but that line, names the entry by anything but the row's title, or says it
# of a refusal.
ta_add "$RCP" T9 7 doc 'Make the entry. The entry is owed the same turn.' bionic:implementor 'T5' 30 REQ-1 '—'
expect_eq "OWED-1 task-add of a row exits 0 and ends on one line naming the task-list entry by its title" \
  "0|poker: task-add — owed: create the task-list entry 7/T9: Make the entry at the end of the list." "$RC|$(printf '%s\n' "$OUT" | tail -1)"
expect_eq "OWED-1b …the line is said once" "1" "$(outg -c 'owed: create the task-list entry')"
expect_eq "OWED-2 a born row (CAP-3d's T8) ends on the same line, its title without the tag" \
  "poker: task-add — owed: create the task-list entry 7/T8: ${CP_T40} at the end of the list." "$CP_BORN_LAST"
ta_add "$RCP" T11 7 doc "Make it. It is made. · born: review" bionic:implementor 'T5' 30 REQ-1 '—'
expect_eq "OWED-3 a refused task-add (a born tag with no --born) says nothing is owed" "1|0" "$RC|$(outg -c 'owed:')"
unbound
section "§FIX-BORN: review-born rows register by their cause however many there are, each born event carrying its rating and its record, a carried one too; a fix whose section follows a fix that itself follows one is a second return, which the orchestrator's call admits once the second opinion is asked"
# fails-when: a row past the count a 2.13.0 plan's fix-cap: 2 states is refused; a carried row's born event loses its record,
# or one says it was promoted; task-add's line names a count.
bound 180
REX="$(made_repo exempt)"
PEX="$(s34_plan "$REX" 4)"; EX_H="$(git -C "$REX" rev-parse HEAD)"
EX_OWN="record/wave-01-fixture/rev.md"; EX_CARRIED="record/wave-00-prior/critic.md"
mkdir -p "$REX/.bionic/docs/record/wave-01-fixture" "$REX/.bionic/docs/record/wave-00-prior"
printf 'reviewed: %s..%s\nquestion: structure\nresult: fail\nscope: piece\n\nfindings: 3\nfinding: 1 S3 on lib/p1.sh:1 the first own defect\nfinding: 2 S3 on lib/p2.sh:1 the second own defect\nfinding: 3 S3 on lib/p3.sh:1 the third own defect\nshown: 1 cat lib/p1.sh\nshown: 2 cat lib/p2.sh\nshown: 3 cat lib/p3.sh\nsentence: 1 the first defect you meet\nsentence: 2 the second defect you meet\nsentence: 3 the third defect you meet\n' \
  "$EX_H" "$EX_H" > "$REX/.bionic/docs/$EX_OWN"
printf 'reviewed: %s..%s\nquestion: adversarial\nresult: fail\nscope: piece\n\nfindings: 1\nfinding: 1 S2 on lib/c1.sh:1 the carried defect\nshown: 1 cat lib/c1.sh\nsentence: 1 the carried defect reaches you\n' \
  "$EX_H" "$EX_H" > "$REX/.bionic/docs/$EX_CARRIED"
awk '{ print } /^rigor: / && !fm { fm = 1; print "fix-cap: 2"; print "fix-cap-raiser: person" }' "$PEX" > "$PEX.n" && mv "$PEX.n" "$PEX"
for ex_r in "$EX_OWN structure w-rev" "$EX_CARRIED adversarial w-adv"; do set -- $ex_r
  sp_fact "$PEX" "proved: kind=review head=$EX_H at=2026-10-20T00:00:00Z evidence=$1 question=$2 reader=$3 result=fail scope=piece"; done
for ex_i in 1 2 3; do
  printf 'run/v1|ev=finding|ref=%s#%s|to=fix|by='"$GIT_AUTHOR_NAME"'|words=fix it in this wave|why=the user ruled it|at=2026-10-20T01:00:00Z\n' "$EX_OWN" "$ex_i"
done >> "$(plan_fixture_log "$PEX")"
fr_call "$EX_CARRIED#1" fix orchestrator 2026-10-20T01:00:00Z >> "$(plan_fixture_log "$PEX")"
called_cause "$REX" "$PEX" called.md
ex_add() {
  ta_add "$REX" "$1" 4 build "Fix $1. The defect is gone." bionic:implementor '—' 30 REQ-1 "$2" --born "$3"
}
ex_born_line() { outg 'is review-born' || :; }
ex_mark() { bash -c '. "$1/units.sh" >/dev/null 2>&1; _units_born_facts "$2"' _ "$SP_SCR/lib" "$PEX" | awk -F'\t' -v r="$1" '$1 == r { print "born: " $2 ($3 != "" ? " of=" $3 : "") ($4 != "" ? " promoted" : "") }'; }
expect_eq "EX-0 precondition: the plan reads fix-cap: 2, and both records' findings are read" \
  "2|3|1" "$(sed -n 's/^fix-cap: //p' "$PEX")|$(/usr/bin/grep -c '^finding: ' "$REX/.bionic/docs/$EX_OWN")|$(/usr/bin/grep -c '^finding: ' "$REX/.bionic/docs/$EX_CARRIED")"

ex_add T6 lib/e6.sh "$CC_ID"
expect_eq "EX-1 the first row born of a cause called to be fixed lands (exit 0)" "0" "$RC"
ex_add T7 lib/e7.sh "$CC_ID"
expect_eq "EX-2 the second lands (exit 0)" "0" "$RC"
ex_add T8 lib/e8.sh "$CC_ID"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
expect_eq "EX-3 the third such row lands, the plan stating fix-cap: 2 (exit 0)" "0" "$RC"
EX_LINE="$(ex_born_line)"
expect_contains "EX-3b …its line says it is review-born and owed a line in the disposition" "T8 is review-born (review S2 on); say so in the review findings disposition." "$EX_LINE"
expect_absent "EX-3c …and names no count (AC-17.1)" "count" "$EX_LINE"
expect_eq "EX-3d …its born event carries its cause's rating" "born: review S2 on of=$CC_ID" "$(ex_mark T8)"
ex_add T9 lib/c1.sh "$EX_CARRIED#1"
expect_eq "EX-4 a finding carried from another plan's record lands (exit 0)" "0" "$RC"
expect_eq "EX-4c …its born event names the carried record" "born: review S2 on of=$EX_CARRIED#1" "$(ex_mark T9)"
ex_add T10 lib/p1.sh "$EX_OWN#1"
expect_eq "EX-5 a finding rated S3 on that the person moved to fix lands (exit 0)" "0" "$RC"
expect_eq "EX-5c …its born event carries that rating and no promotion" "born: review S3 on of=$EX_OWN#1" "$(ex_mark T10)"
ex_add T11 lib/p2.sh "$EX_OWN#2"
expect_eq "EX-6 a sixth review-born row lands too (exit 0) (AC-17.1)" "0|born: review S3 on of=$EX_OWN#2" "$RC|$(ex_mark T11)"
cp "$(plan_fixture_log "$PEX")" "$TMPROOT/ex.log"
printf 'run/v1|ev=born|row=T12|reason=review S3 on|finding=%s#3|promoted=yes|by=orchestrator|judged=cheap|at=2026-10-20T02:00:00Z\n' "$EX_OWN" >> "$(plan_fixture_log "$PEX")"
expect_eq "EX-7 an older log's birth, judged and marked promoted, is read as before" "born: review S3 on of=$EX_OWN#3 promoted" "$(ex_mark T12)"
cp "$TMPROOT/ex.log" "$(plan_fixture_log "$PEX")"
xr_log() { log_untag < "$(plan_fixture_log "$PEX")"; }
xr_born_n() { xr_log | /usr/bin/grep -c "|ev=born|row=$1|" || :; }
xr_unborn_n() { xr_log | /usr/bin/grep -c "|ev=unborn|row=$1|" || :; }
xr_screen() { bash "$SP_SCR/reader.sh" "$PEX" facts step0 2>&1 | /usr/bin/grep -E '^(permission-screen|screen-commands): '; }
expect_eq "XR-2s the Step 0 facts say the permission screen is on, and the project lists no command of its own, when the config sets none" \
  "permission-screen: on · by default
screen-commands: none listed · by default" "$(xr_screen)"
cp "$REX/.bionic/config.yaml" "$REX/xr.keep" 2>/dev/null; printf 'permission-screen: off\nscreen-commands: x deploy\n' >> "$REX/.bionic/config.yaml"
expect_eq "XR-2t …an off with no yes beside it as written but not confirmed, with the way to confirm it (AC-29.4)" "permission-screen: off · from config.yaml · written but not confirmed: the screen is on; to confirm it, have Claude write the settings file again and answer yes at the prompt
screen-commands: x deploy · from config.yaml" "$(xr_screen)"
seal_screen_yes "$REX"
expect_eq "XR-2u …and one the person said yes to as confirmed" "permission-screen: off · from config.yaml · confirmed" "$(xr_screen | head -n 1)"
rm "$REX/.bionic/config.yaml"; [ ! -f "$REX/xr.keep" ] || mv "$REX/xr.keep" "$REX/.bionic/config.yaml"
RT_N="$(xr_born_n T6)"
ex_add T6 lib/e6.sh "$CC_ID"
expect_eq "RT-1 AC-22.1 task-add on a row already registered is refused (exit 1) and the log still holds its one born line, and no unborn event" "1|1|1|0" "$RT_N|$RC|$(xr_born_n T6)|$(xr_unborn_n T6)"
expect_contains "RT-1b …naming the row as registered already" "T6 is registered already" "$OUT"
expect_contains "RT-1c …and saying to change it with plan-amend" "plan-amend" "$OUT"
unbound

# fails-when: a fourth review-born row on lib/shared.sh, tied to no earlier fix, is refused; a row following a fix that
# itself follows one is admitted with no remedy line, or its refusal names another chain.
bound 180
fx_sec() {  # <id> <line>... -> the row's section in the plan, as an edit of it writes it, before the row is added
  { printf '\n## %s — Fix %s\n\n' "$1" "$1"; printf '%s\n' "${@:2}" "$PLAN_FIXTURE_REUSE"; } | plan_fixture_add "$PEX"
}
FC_REM='each caller reads its own part'
fx_sec T22 'follows: T21'
for RG_I in 1 2 3; do ex_add T2$RG_I "tests/CENSUS.md,lib/r$RG_I.sh,lib/shared.sh" "$CC_ID"; done
ex_add T24 "tests/CENSUS.md,lib/r4.sh" "$CC_ID"
ex_add T29 "lib/shared.sh" "$CC_ID"
expect_eq "RG-1 AC-14.1 a fourth born row on lib/shared.sh, tied to no earlier fix, is admitted (exit 0), three rows already fixing it" "0" "$RC"
fx_sec T25 'follows: T22'
ex_add T25 "tests/CENSUS.md,lib/shared.sh" "$CC_ID"
expect_eq "RG-2 control: T25 follows T22, which follows T21: a second return, refused (exit 1) for its section's missing remedy" "1" "$RC"
expect_contains "RG-2a …naming the chain and the line it lacks" "a second return of one fault: T25 follows T22, which follows T21, and its section states no remedy line" "$OUT"
unbound

# FIXTURE FIDELITY: the plan above, where T22 follows T21, T25 follows T22, and each section is written before the row; the
# real verb; the stub claude above.
# fails-when: a second return with neither a call nor a ruling is born, or its refusal does not name --call; a call is
# taken with no cause, or beside a ruling, or on a row with no remedy line; an objection is passed over with no --kept; a
# call is taken with no opinion asked, is not recorded as a ruling of its row with its cause, belongs, remedy and words, or
# the line saying it is a second return is gone.
bound 180
FC_CALL='the shared helper is split, so each caller owns its part'
fc_call() { poke "$REX" task-add "$1" --born "$CC_ID" --call "$FC_CALL" --cause 'four fixes on one helper' --belongs 'lib/shared.sh' "${@:2}"; }
fc_log() { log_untag < "$(plan_fixture_log "$PEX")"; }
fc_born() { fc_log | /usr/bin/grep -c "ev=born|row=$1|" || :; }
fc_ruling() { fc_log | /usr/bin/grep -E "ev=ruling\|id=[^|]*\|row=$1\|" || :; }
op_reply '{\"ok\": true}'
fx_sec T27 'follows: T22' "remedy: $FC_REM"
ex_add T27 lib/shared.sh "$CC_ID"
expect_eq "FC-1 a second return with neither a call nor a ruling is refused (exit 1): nothing born, no opinion asked" "1|0|0" "$RC|$(fc_born T27)|$(op_count)"
expect_contains "FC-1b …naming the fix it follows and the one that fix follows" "a second return of one fault: T27 follows T22, which follows T21" "$OUT"
expect_contains "FC-1c …and the call that registers it" "--call '<what changed in the approach>' --cause '<why>' --belongs '<where>'" "$OUT"
expect_absent "FC-1d …and asks no one to stop the run" "stop the run" "$OUT"
poke "$REX" task-add T27 --born "$CC_ID" --call "$FC_CALL" --belongs 'lib/shared.sh'
expect_eq "FC-2 --call with no --cause is the usage error (exit 2): nothing born, no opinion asked" "2|0|0" "$RC|$(fc_born T27)|$(op_count)"
op_reply '{\"ok\": false, \"reason\": \"split the helper before another fix\"}'
fc_call T27
expect_eq "FC-3 the second opinion objects: refused (exit 1), nothing born, the opinion asked once and recorded as an objection" "1|0|1|1" \
  "$RC|$(fc_born T27)|$(op_count)|$(fc_log | /usr/bin/grep -c '|ev=opinion|.*|answer=object|' || :)"
expect_contains "FC-3b …saying the objection and how to keep the call" "keep it with --kept" "$OUT"
op_reply '{\"ok\": true}'
fc_call T27 --kept 'the split is the next wave'
expect_eq "FC-4 the call kept over the objection: born (exit 0), no opinion asked again" "0|1|0" "$RC|$(fc_born T27)|$(op_count)"
expect_contains "FC-4b …its ruling names the objection kept and why" "|answer=object|kept=over-objection|fallback=the split is the next wave|" "$(fc_ruling T27)"
fx_sec T28 'follows: T27' "remedy: $FC_REM"
ex_add T28 lib/shared.sh "$CC_ID"
FC_CALL='the shared helper goes, so each caller owns its part'   # an objection stands against the words it was made on
op_reply '{\"ok\": true}'
fc_call T28
expect_eq "FC-5 a second return on the orchestrator's call, the opinion passing: born (exit 0), the opinion asked once" "0|1|1" "$RC|$(fc_born T28)|$(op_count)"
expect_contains "FC-5b …the tool says it is a second return, naming the chain" "T28 is a second return of one fault: T28 follows T27, which follows T22" "$OUT"
expect_regex "FC-5c …and the call is one ruling of the row, written as a fourth fix's: its cause, where it belongs, the opinion's answer and the call's words with the remedy the section states" \
  "\|row=T28\|writer=-\|recorded=[0-9]+\|cause=four fixes on one helper\|belongs=lib/shared.sh\|adds=30\|opinion=o[^|]+\|answer=pass\|by=fourth-fix\|text=$FC_CALL — remedy: $FC_REM\|" "$(fc_ruling T28)"
fx_sec T30 'follows: T27'
ex_add T30 lib/shared.sh "$CC_ID"
op_reply '{\"ok\": true}'
fc_call T30
expect_eq "FC-5d AC-14.3 a call on a second return whose section states no remedy is refused (exit 1): nothing born, no opinion asked" "1|0|0" "$RC|$(fc_born T30)|$(op_count)"
expect_eq "FC-6 a regression birth takes --call as any birth, and --why, a drop's reason, and --ruled not at all: each flag it does not take its usage error (exit 2), T6 born already (exit 1)" "212" \
  "$(for f in '--why x' '--call x --cause y --belongs z' --ruled; do poke "$REX" task-add T6 $f --born regression:a; printf %s "$RC"; done)"
unbound

section "§CLOSER: every kind of question the program opens has one row in the table of closers, the situation report prints the command beside each open question, and asks close closes any question with a reason"
# fails-when: the program opens a kind of question with no row in lib/owed.sh's OWED_CLOSERS, or opens one for a second
# return or a deferral carried again; the row of a kind names another command than the one that closes it; the sheet
# prints a question with no ask-closes: line, or one that names another key; asks close closes a key that is not open,
# a decision, or takes no reason; a returning fix refused for want of its call, or added on it, leaves a question for it
# on the register (CL-1c, its control CL-1d).
# cl_kinds <root> -> the kind of each question the sources under <root> open, one a line: the key literals beside an
# owed_open or proof_owed open call (two lines before it to one after), then the makers of keys by name.
CL_AWK='
  function emit(s, re, strip,   t) { while (match(s, re)) { t = substr(s, RSTART, RLENGTH); sub(strip, "", t); sub(/[^a-z-].*$/, "", t); print t; s = substr(s, RSTART + RLENGTH) } }
  { L[NR] = $0 }
  END { for (i = 1; i <= NR; i++) { if (L[i] ~ /^[ \t]*#/) continue
      if (L[i] ~ /(owed_open|proof_owed open)/) for (j = (i > 2 ? i - 2 : 1); j <= i + 1 && j <= NR; j++) if (L[j] !~ /^[ \t]*#/) emit(L[j], KEYRE, "^[^a-z]+")
      emit(L[i], "printf \x27[a-z][a-z-]*:%s\x27", "^printf \x27")
      emit(L[i], "line_ask_key [a-z][a-z-]* ", "^line_ask_key ")
      emit(L[i], "rr_add [a-z]+ \"[a-z][a-z-]*:", "^rr_add [a-z]+ \"")
      emit(L[i], "AP_ASK=\"[a-z][a-z-]*:", "^AP_ASK=\"") } }'
cl_kinds() {
  local f
  for f in $(/usr/bin/grep -rlE 'owed_open|proof_owed open|printf .[a-z-]+:%s.|line_ask_key|rr_add |AP_ASK=' "$1/hooks" "$1/payload/scripts" 2>/dev/null); do
    awk -v KEYRE="[\"= '][a-z][a-z-]*:[A-Za-z0-9\$<{]" "$CL_AWK" "$f"
  done | sort -u
}
cl_closer() { bash -c '. "$1/lib/owed.sh" && shift && owed_closer "$@"' _ "$SP_SCR" "$@"; }
cl_rows() { bash -c '. "$1/lib/owed.sh" && owed_closer_kinds' _ "$SP_SCR" | sort -u; }
CL_OPENED="$(cl_kinds "$BIONIC_SCRIPTS_DIR")"
CL_ROWS="$(cl_rows)"
cl_lacking() {  # <kinds> -> each kind no glob of the table's kinds matches
  local k r hit
  while IFS= read -r k; do
    [ -n "$k" ] || continue; hit=""
    set -f; for r in $CL_ROWS; do case "$k" in $r) hit=1 ;; esac; done; set +f
    [ -n "$hit" ] || printf '%s\n' "$k"
  done <<< "$1"
}
CL_LACK="$(cl_lacking "$CL_OPENED" | paste -sd' ' -)"
expect_eq "CL-1 the scan of the sources finds the kinds the map names: approve, decide, waive, row, finding, carry, budget, gate, ruling, watch, hold, delivered, pr, pr-closed" \
  "" "$(comm -23 <(printf '%s\n' approve decide waive row finding carry budget gate ruling watch hold delivered pr pr-closed | sort -u) <(printf '%s\n' "$CL_OPENED"))"
expect_eq "CL-1b …budget among them, and neither fourth-fix nor again: the call admits a second return, the again: line a deferral carried again" \
  "budget" "$(printf '%s\n' "$CL_OPENED" | /usr/bin/grep -xE 'budget|fourth-fix|again' | paste -sd' ' -)"
expect_eq "CL-2 every kind the program opens has a row in the table of closers" "" "$CL_LACK"
CL_PLANT="$TMPROOT/cl-plant"; mkdir -p "$CL_PLANT/hooks" "$CL_PLANT/payload/scripts"
printf 'owed_open --answers - "zzz-new:$1" "title" "question"\n' > "$CL_PLANT/hooks/x.sh"
expect_eq "CL-2b control: a kind opened with no row is found lacking (the scan reads a planted source, the table is the real one)" "zzz-new" \
  "$(cl_lacking "$(cl_kinds "$CL_PLANT")" | paste -sd' ' -)"
expect_eq "CL-3 each kind's row names the whole command that closes it, its options and placeholders as typed" \
  "release <version>|approve plan|approve step3|approve copy:c1|approve AC-1.1 or waive AC-1.1 --why '<why>'|waive AC-1 --why '<why>'|decisions put next '<what is decided>' … --grants <k>=release-over|finding-move <record>#<n> <fix|defer> --why '<why>' --starter person|decisions rule D4 --option <k>|approve raise overrun-b --to <n> --adds <minutes>" \
  "$(cl_closer approve:release)|$(cl_closer approve:amend)|$(cl_closer approve:step3)|$(cl_closer approve:copy:c1)|$(cl_closer row:AC-1.1)|$(cl_closer waive:AC-1)|$(cl_closer waive:structure)|$(cl_closer finding:r:1)|$(cl_closer decide:D4)|$(cl_closer budget:b)"
expect_eq "CL-3b a key no row names gets the command that closes any question, and the status 1" "asks close zzz:1 --why '<reason>'|1" \
  "$(cl_closer zzz:1)|$(cl_closer zzz:1 >/dev/null; echo $?)"
bound 180
cl_open() { OWED_ROOT="$REX" OWED_PLAN="$PEX" OWED_SID="$SID" bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_open --answers go watch:x "watch: x" "may x go?"' _ "$SP_SCR/lib"; }
cl_ask() { sp_answers watch:x "$PEX" "$REX"; }
cl_open
expect_eq "CL-4 precondition: a watch's question watch:x is open, its answer go" "go" "$(cl_ask)"
cl_reg() {  # <row> -> `<questions on the register>:<those naming the row>`
  OWED_ROOT="$REX" OWED_PLAN="$PEX" OWED_SID="$SID" bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_list' _ "$SP_SCR/lib" |
    awk -F'\t' -v r="$1" 'NF { n++ } index($0, r) { m++ } END { printf "%d:%d", n, m }'
}
fx_sec T31 'follows: T28' "remedy: $FC_REM"
ex_add T31 lib/shared.sh "$CC_ID"; CL_1C="$RC|$(cl_reg T31)"
op_reply '{\"ok\": true}'; fc_call T31; CL_1C="$CL_1C|$RC|$(fc_born T31)|$(cl_reg T31)"
expect_eq "CL-1c a returning fix added with no call is refused (exit 1), then born on the call (exit 0); after each the register holds its one question, watch:x, and none for the fix" \
  "1|1:0|0|1|1:0" "$CL_1C"
OWED_ROOT="$REX" OWED_PLAN="$PEX" OWED_SID="$SID" bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_open --answers - fourth-fix:T31 "fourth fix: T31" "may T31 go?"' _ "$SP_SCR/lib"
CL_1D="$(cl_reg T31)"
OWED_ROOT="$REX" OWED_PLAN="$PEX" OWED_SID="$SID" bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_close fourth-fix:T31 control' _ "$SP_SCR/lib"
expect_eq "CL-1d control: a question for the fix planted on the register is read, so CL-1c would go red; closed again, none stands" \
  "2:1|1:0" "$CL_1D|$(cl_reg T31)"
poke "$REX" sitrep
CL_ASK="$(outg '^ask: key=watch:x ')"; CL_NEXT="$(printf '%s\n' "$OUT" | /usr/bin/grep -A1 '^ask: key=watch:x ' | tail -1)"
expect_eq "CL-4b the situation report prints the question, and on the next line the command that closes its kind" \
  "1|ask-closes: key=watch:x command=asks close watch:x --why '<reason>'" \
  "$([ -n "$CL_ASK" ] && echo 1 || echo 0)|$CL_NEXT"
expect_eq "CL-4c …and every ask: line of the sheet has its ask-closes: line" "$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^ask: ')" "$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^ask-closes: ')"
poke "$REX" asks close watch:x
expect_eq "CL-5 asks close with no reason is the usage error (exit 2), and the question stays open" "2|go" "$RC|$(cl_ask)"
poke "$REX" asks close watch:x --why ''
expect_eq "CL-5b a blank reason is the usage error too (exit 2)" "2|go" "$RC|$(cl_ask)"
poke "$REX" asks close nokind --why 'x'
expect_eq "CL-5c a word that is no key is the usage error (exit 2)" "2" "$RC"
poke "$REX" asks close watch:y --why 'not asked'
expect_eq "CL-6 a question that is not open is refused (exit 1), naming the open ones" "1|1" "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'no question watch:y is open.*watch:x')"
poke "$REX" asks close decide:D1 --why 'x'
expect_eq "CL-6b a decision is refused (exit 1), naming the verb that rules it" "1|1" "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'decisions rule D1')"
poke "$REX" asks close watch:x --why 'the act is not owed'
CL_CLOSE="$(log_untag < "$(plan_fixture_log "$PEX")" | /usr/bin/grep '|ev=ask|key=watch:x|' | /usr/bin/grep 'reply=asks close: the act is not owed')"
expect_eq "CL-7 asks close closes the open question (exit 0), the reason kept as its reply, and the sheet no longer lists it" "0|1|0" \
  "$RC|$([ -n "$CL_CLOSE" ] && echo 1 || echo 0)|$(cl_ask | /usr/bin/grep -c .)"
poke "$REX" sitrep
expect_eq "CL-7b …the sheet names it no more, key or closer" "0|0" "$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'key=watch:x ')|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'watch:x')"
cl_open
expect_eq "CL-8 the question opens again when its act asks again, which undoes the close" "go" "$(cl_ask)"
unbound

section "§SHARED-NAMES: a fix says which shared functions it changes, or none, and is born only when its Files hold every file that uses each"
# FIXTURE FIDELITY: a committed tree where lib/shared.sh defines shared_fn, lib/a.sh:3 and lib/b.sh:7 call it, lib/c.sh
# holds only shared_fn_x, and a tracked record under the docs root names it; the real verb; a cause called to be fixed as the birth.
# fails-when: a fix states neither a changes line nor none and is born; a malformed line or a name no file holds is
# born; the search reads only the files the row names, so lib/b.sh is never asked for; a part of a longer word or a
# docs-root file is asked for; a row its Files cover, by name or glob, or one saying none, is refused; a row born of
# nothing is asked for the line.
bound 180
RSN="$(made_repo shared-names)"
mkdir -p "$RSN/lib" "$RSN/.bionic/docs/record/wave-01-fixture"
printf 'shared_fn() { :; }\n' > "$RSN/lib/shared.sh"
printf '#!/bin/bash\n# the first caller\nshared_fn a\n' > "$RSN/lib/a.sh"
printf '#!/bin/bash\n\n\n\n\n# the second caller\nshared_fn b\n' > "$RSN/lib/b.sh"
printf 'shared_fn_x is another word\n' > "$RSN/lib/c.sh"
printf 'other_fn() { :; }\n' > "$RSN/lib/o.sh"
printf 'shared_fn is named in the record\n' > "$RSN/.bionic/docs/record/wave-01-fixture/notes.md"
git -C "$RSN" add lib && git -C "$RSN" add -f .bionic/docs/record/wave-01-fixture/notes.md && git -C "$RSN" commit -q -m tree
PSN="$(s34_plan "$RSN" 4)"; called_cause "$RSN" "$PSN" called.md
sn_add() { ta_add "$RSN" "$1" 4 build "Fix $1. The defect is gone." bionic:implementor '—' 30 REQ-1 "$2" ${3:+--born "$3"}; }
sn_born() { log_untag < "$(plan_fixture_log "$PSN")" | /usr/bin/grep -c "ev=born|row=$1|" || :; }
sn_unborn() { log_untag < "$(plan_fixture_log "$PSN")" | /usr/bin/grep -c "ev=unborn|row=$1|" || :; }
expect_eq "SN-0 precondition: git finds shared_fn as a whole word in lib/shared.sh:1, lib/a.sh:3, lib/b.sh:7 and the docs-root record, and nowhere else" \
  "$(printf '%s\n' .bionic/docs/record/wave-01-fixture/notes.md:1 lib/a.sh:3 lib/b.sh:7 lib/shared.sh:1)" \
  "$(git -C "$RSN" grep -n -w shared_fn | cut -d: -f1,2)"

TA_CHANGES=- sn_add T7 lib/shared.sh "$CC_ID"
expect_eq "SN-1 AC-1.1 a review-born fix whose section states no changes line is refused (exit 1): nothing born, one unborn event" "1|0|1" "$RC|$(sn_born T7)|$(sn_unborn T7)"
expect_contains "SN-1b …naming the line that names the shared functions" "changes: <function>[, <function>]" "$OUT"
expect_contains "SN-1c …and the line that says it changes none" "changes: none" "$OUT"
TA_CHANGES='shared_fn and the rest' sn_add T7 lib/shared.sh "$CC_ID"
expect_eq "SN-2 a changes line that is neither none nor a list of function names is refused (exit 1), nothing born" "1|0" "$RC|$(sn_born T7)"
expect_contains "SN-2b …quoting the line it read" "changes: shared_fn and the rest" "$OUT"
TA_CHANGES='shared_fx' sn_add T8 lib/shared.sh "$CC_ID"
expect_eq "SN-3 a name no tracked file holds is refused as a misspelling (exit 1), nothing born" "1|0" "$RC|$(sn_born T8)"
expect_contains "SN-3b …naming it" "no tracked file outside the docs root holds shared_fx" "$OUT"
TA_CHANGES='shared_fn' sn_add T9 'lib/shared.sh, lib/a.sh' "$CC_ID"
expect_eq "SN-4 AC-1.2 a fix naming shared_fn whose Files lack lib/b.sh is refused (exit 1), nothing born" "1|0" "$RC|$(sn_born T9)"
expect_contains "SN-4b …naming lib/b.sh and the use there by line" "lib/b.sh (shared_fn at lib/b.sh:7)" "$OUT"
SN_MISSING="$(printf '%s\n' "$OUT" | sed -n 's/.*Files do not hold: //p')"
expect_eq "SN-4c …and the list of files it lacks is lib/b.sh alone: not lib/a.sh, which the Files hold, not lib/c.sh's longer word, not the docs root's record" \
  "lib/b.sh (shared_fn at lib/b.sh:7)" "${SN_MISSING%%;*}"
TA_CHANGES='shared_fn' sn_add T9 'lib/shared.sh, lib/a.sh, lib/b.sh' "$CC_ID"
expect_eq "SN-5 the same fix with lib/b.sh added to its Files is born (exit 0)" "0|1" "$RC|$(sn_born T9)"
TA_CHANGES='`shared_fn`, other_fn' sn_add T10 'lib/*.sh' "$CC_ID"
expect_eq "SN-6 two names, backticked or not, are each covered by a glob: born (exit 0)" "0|1" "$RC|$(sn_born T10)"
sn_add T11 lib/o.sh "$CC_ID"
expect_eq "SN-7 a fix saying changes: none is born with no search asked of it (exit 0)" "0|1" "$RC|$(sn_born T11)"
TA_CHANGES=- sn_add T12 lib/o.sh
expect_eq "SN-8 a row added after the approval and born of no review states no changes line and is born all the same (exit 0)" "0|1" "$RC|$(sn_born T12)"
unbound

# ab_docs <plan> -> the requirements and spec beside a wave plan, each holding what its step's checks read.
ab_docs() {
  local q="${1%/plans/*}/specs/epic-99-fixture/wave-01-fixture"
  plan_fixture_requirements "$q.requirements.md"; plan_fixture_spec "$q.spec.md"
}
section "§APPROVED-BY: approve records the person's approval of the step its put asked, with no message to read, once, and a step's approval stands only while its document is unchanged (REQ-9 AC-9.2)"
# fails-when: approve takes words on the command; it records an approval with no step put, or of a document changed since;
# an approval refused closes the ask; it is given twice; a requirements file or spec changed after its approval still
# reads approved, so the next step is entered over it; or the plan's own approvals fall when the plan changes.
bound 180
RAB="$(made_repo approved-by)"; git -C "$RAB" checkout -q -b wave/01-fixture
PAB="$(plan_fixture --current 3 "$RAB/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave \
  "| T1 | 4 | build | The first build. It lands. | — | — | — | 30 | REQ-1 | lib/a.sh | — | — | pending |")"; bound_marker "$RAB" "$SID" "$PAB"
L5="$(plan_fixture_log "$PAB")"; /usr/bin/grep -v 'ev=approval' "$L5" > "$L5.t" && mv "$L5.t" "$L5"; seal_fixture "$PAB" "$L5"; ab_docs "$PAB"
ab_k() { log_untag < "$(run_log "$PAB")" 2>/dev/null | /usr/bin/grep "^run/v1|ev=$1"; }
ab_said() { printf '%s' "$1" | /usr/bin/grep -q "$2" && echo yes || echo no; }
ab_at() { bash -c '. "$1/proof.sh" && proof_step_event "$2" "$3"' _ "${S46_LIB%/*}" "$PAB" "$1"; }
ab_open() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; OWED_ROOT="$2" OWED_PLAN="$3" owed_list | cut -f1' _ "${S46_LIB%/*}" "$RAB" "$PAB" | /usr/bin/grep -cx "$1"; }
# ab_ask <n>…: each step's ask, answered `approved`, at AB_T (default 10:00).
ab_ask() { local n d; for n in "$@"; do d="$PAB"; case "$n" in 1) d="${PAB%/plans/*}/specs/epic-99-fixture/wave-01-fixture.requirements.md" ;; 2) d="${PAB%/plans/*}/specs/epic-99-fixture/wave-01-fixture.spec.md" ;; esac
  OWED_ROOT="$RAB" OWED_SID="$SID" OWED_PLAN="$PAB" BIONIC_NOW_EPOCH="${AB_T:-1767261600}" bash -c '. "$1" && owed_open --answers approved "approve:step$2" t q "$3"' _ "${S46_LIB%/*}/owed.sh" "$n" "$(cksum < "$d")"; done; }
# ab_reads <plan> <key> -> the reader's answer whether the approval of <key> stands: 0 yes, 1 no
ab_reads() { bash "$SP_SCR/reader.sh" "$1" approved "$2" >/dev/null 2>&1; printf '%s' "$?"; }
ab_at 3; poke "$RAB" approve plan 'approved'
expect_eq "AB-0 approve given words after the name is the usage error (exit 2); nothing appended" "2|yes|0" "$RC|$(ab_said "$OUT" "the approval's name alone")|$(ab_k 'approval|key=step3|' | grep -c .)"
for k in plan step0; do poke "$RAB" approve "$k"
  expect_eq "AN-1 with its step never put, approve $k is refused (exit 1), naming the put that asks it; nothing appended" "1|yes|0" \
    "$RC|$(ab_said "$OUT" "session-poker.sh put $k.* opens it")|$(ab_k approval | grep -c .)"; done
AB_T=1767262200 ab_ask 3
cp "$PAB" "$TMPROOT/pab.drawn"; printf '\n## Added after the put\n' >> "$PAB"; poke "$RAB" approve plan
expect_eq "AB-R a plan changed since it was put is refused (exit 1), naming the put again: nothing appended, the ask open" "1|yes|0|1" \
  "$RC|$(ab_said "$OUT" 'session-poker.sh put plan')|$(ab_k 'approval|key=step3|' | grep -c .)|$(ab_open approve:step3)"
cp "$TMPROOT/pab.drawn" "$PAB"; AB_BEFORE="$(cat "$PAB")"; poke "$RAB" approve plan
expect_eq "AB-1 approve plan appends one approval (exit 0), the plan unchanged, and says so" "0|1|yes|yes" "$RC|$(ab_k 'approval|key=step3|' | grep -c .)|$([ "$AB_BEFORE" = "$(cat "$PAB")" ] && echo yes || echo no)|$(ab_said "$OUT" 'approved by '"$GIT_AUTHOR_NAME"'')"
AB_V="$(sed -n 's/^ *"version": *"\([^"]*\)".*/\1/p' "${BIONIC_HOOKS_DIR}/../payload/.claude-plugin/plugin.json" | head -1)"
expect_regex "AB-1b …the git user, the sum of the text it approved, the tool's version, an ISO-UTC instant" '^run/v1\|ev=approval\|key=step3\|by='"$GIT_AUTHOR_NAME"'\|sum='"$(cksum < "$PAB")"'\|v='"${AB_V//./\\.}"'\|use=toolu_typed[0-9]+\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' "$(ab_k 'approval|key=step3|')"
expect_eq "AB-1c …and its ask is closed by it" "0|1" "$(ab_open approve:step3)|$(ab_k 'ask|key=approve:step3|' | grep -c "|reply=approve plan|")"
ab_at 3; AB_BEFORE="$(cat "$PAB")"; poke "$RAB" approve plan
expect_eq "AB-3 a second approve plan over the unchanged plan answers already done (exit 0), the plan unchanged and nothing appended" "0|yes|1|yes" "$RC|$([ "$AB_BEFORE" = "$(cat "$PAB")" ] && echo yes || echo no)|$(ab_k 'approval|key=step3|' | grep -c .)|$(ab_said "$OUT" 'already done')"
printf '\n## A section added after approval\n' >> "$PAB"; BIONIC_NOW_EPOCH=1767262800 poke "$RAB" plan-amend --why w; poke "$RAB" approve plan
expect_eq "AB-4 AC-21.2 the approval of an amendment, shown by plan-amend, holds the tool's version too, as AB-1b's does (exit 0)" "0|1" \
  "$RC|$(ab_k 'approval|key=step3|' | /usr/bin/grep -c "|via=amend|.*|v=$AB_V|use=toolu_typed[0-9]*|at=")"
AS=""; for k in 0 1 2; do AB_T=1767263400 ab_ask "$k"; poke "$RAB" approve "step$k"; AS="$AS$RC|"; done
expect_eq "AS-1 each step's approval, its step put, is taken (exit 0)" "0|0|0|" "$AS"
AS="$(ab_k 'approval|key=step1|')"; expect_eq "AS-2 …each under its own key, the git user, the plan's sum, its requirements' sum and the version, step1's ask closed at its instant" \
  "run/v1|ev=approval|key=step1|by=$GIT_AUTHOR_NAME|sum=$(cksum < "$PAB")|doc=$(cksum < "${PAB%/plans/*}/specs/epic-99-fixture/wave-01-fixture.requirements.md")|v=$AB_V|1" \
  "${AS%|use=toolu_typed*}|$(ab_k "ask|key=approve:step1|reply=approve step1|use=${AS##*|use=}" | grep -c .)"
poke "$RAB" approve step1; expect_eq "AS-3 a second approve step1 over its unchanged requirements answers already done (exit 0), nothing appended" "0|1|yes" "$RC|$(ab_k 'approval|key=step1|' | grep -c .)|$(ab_said "$OUT" 'already done')"
AB_RQ="${PAB%/plans/*}/specs/epic-99-fixture/wave-01-fixture.requirements.md"; AS="$(ab_reads "$PAB" step1)|$(ab_reads "$PAB" step2)"
printf '\nA sentence added.\n' >> "$AB_RQ"; printf '\nA design note.\n' >> "${AB_RQ%.requirements.md}.spec.md"; printf '\nA plan note.\n' >> "$PAB"
expect_eq "AS-5 the requirements and the spec read approved while unchanged; changed after it, neither does, while the plan's own approvals, step 0's and the plan's, stand over a changed plan" \
  "0|0|1|1|0|0" "$AS|$(ab_reads "$PAB" step1)|$(ab_reads "$PAB" step2)|$(ab_reads "$PAB" step0)|$(ab_reads "$PAB" step3)"
# fails-when: a step whose requirements changed with the plan file untouched answers already done, its put opens no new
# ask, an approval that names no sum of its own document is asked again, or the advance enters the next step over a
# requirements file changed since its approval.
RAT="$(made_repo again-step)"; ATP="$(s34_plan "$RAT" 1)"; ATR="${ATP%/plans/*}/specs/epic-99-fixture/wave-01-fixture.requirements.md"; ATL="$(run_log "$ATP")"
/usr/bin/grep -v 'ev=approval' "$ATL" > "$ATL.t" && mv "$ATL.t" "$ATL"; seal_fixture "$ATP" "$ATL"
printf '%s\n' '# requirements' '' '## Goal' '' 'A goal.' '' '## Not Doing' '' '- Nothing.' '' '## Requirements and acceptance criteria' '' \
  '### REQ-1 — one' '' 'It holds.' '' 'provenance: user 2026-10-13 "do it"' '- AC-1.1 the criterion. Fails when: it does not hold.' > "$ATR"
at_put() { BIONIC_NOW_EPOCH="$1" poke "$RAT" put step1; }
at_n() { log_untag < "$(run_log "$ATP")" 2>/dev/null | /usr/bin/grep -c "^run/v1|ev=approval|key=${2:-step1}|${1:-}" || :; }
at_open() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; OWED_ROOT="$2" OWED_PLAN="$3" owed_list | cut -f1' _ "${S46_LIB%/*}" "$RAT" "$ATP" | /usr/bin/grep -cx approve:step1.amend || :; }
at_put 1767261600; poke "$RAT" approve step1
expect_eq "AT-1 step 1 put: approved (exit 0), naming its requirements' sum" "0|1" "$RC|$(at_n ".*|doc=$(cksum < "$ATR")|")"
AT_PLAN="$(cksum < "$ATP")"; poke "$RAT" approve step1
expect_eq "AT-2 approved again, the requirements unchanged: already done (exit 0), nothing appended" "0|1|yes" "$RC|$(at_n)|$(ab_said "$OUT" 'already done')"
cp "$ATR" "$TMPROOT/atr.approved"; printf '\nA sentence added.\n' >> "$ATR"; poke "$RAT" current 2; AT_C="$RC|$(ab_said "$OUT" "Step 1's approval")"; poke "$RAT" approve step1
expect_eq "AT-3 the requirements changed, the plan file untouched: the advance to Step 2 is refused, naming Step 1's approval; approve is not already done but refused (exit 1) for want of a fresh put, naming it, nothing appended" \
  "1|yes|1|1|no|yes|$AT_PLAN" "$AT_C|$RC|$(at_n)|$(ab_said "$OUT" 'already done')|$(ab_said "$OUT" 'session-poker.sh put step1')|$(cksum < "$ATP")"
at_put 1767262200; AT_O="$(at_open)"; poke "$RAT" approve step1
expect_eq "AT-4 put again opens an ask of the change, under a key of its own, and a new approval answers it (exit 0), naming the changed requirements' sum" "1|0|2|1" "$AT_O|$RC|$(at_n)|$(at_n ".*|doc=$(cksum < "$ATR")|")"
poke "$RAT" current 2
expect_eq "AT-5 …and with it the advance to Step 2 is taken (exit 0)" "0" "$RC"
printf 'run/v1|ev=approval|key=step2|by=fixture|said=approved|sum=%s|at=2026-01-01T10:20:00Z\n' "$(cksum < "$ATP")" >> "$(run_log "$ATP")"; seal_fixture "$ATP" "$(run_log "$ATP")"
printf '\nA design note.\n' >> "${ATR%.requirements.md}.spec.md"; poke "$RAT" approve step2
expect_eq "AT-6 an approval on record naming no sum of its own document stands: already done (exit 0) though the spec changed, nothing appended" "0|1|yes" "$RC|$(at_n '' step2)|$(ab_said "$OUT" 'already done')"
RAB="$(made_repo approved-15)"; git -C "$RAB" checkout -q -b wave/01-fixture
PAB="$(plan_fixture --current 3 "$RAB/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave)"; bound_marker "$RAB" "$SID" "$PAB"
L5="$(plan_fixture_log "$PAB")"; /usr/bin/grep -v 'ev=approval' "$L5" > "$L5.t" && mv "$L5.t" "$L5"; seal_fixture "$PAB" "$L5"
ab_ask 3; poke "$RAB" approve plan; AS="$RC|$(ab_k approval | grep -c .)"; printf 'run/v1|ev=step|n=4|at=2026-10-04T00:04:00Z\n' >> "$L5"; seal_fixture "$PAB" "$L5"; s34_gate "$RAB"
expect_eq "AS-4 the plan's approval answers the steps before it: at 15 with none of theirs it is taken, the only one, and a commit at Step 4 admitted" "0|1|0" "$AS|$GATE_RC"
unbound

section "§CHECKS-AT-APPROVAL: put runs each check a step's approval needs before it opens the ask, and approve runs each again, so a document one refuses is asked of no one and approved by no one"
# fails-when: a check that refused a step's document before its ask is left out of put, so the ask opens over the fault;
# or left out of approve, so an ask opened before the document broke is approved over it; or the facts are not printed.
bound 180
RCA="$(made_repo checks-at-approval)"; git -C "$RCA" checkout -q -b wave/01-fixture; mkdir -p "$RCA/tests"
printf '#!/bin/bash\nsection "§ONE: the one section"\n' > "$RCA/tests/a.test.sh"; ( cd "$RCA" && git add tests && git commit -qm tests ) >/dev/null 2>&1
PCA="$(plan_fixture --current 1 "$RCA/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave \
  "| T1 | 4 | build | The first build. It lands. | — | — | — | 30 | REQ-1 | lib/a.sh | — | — | pending |")"
LCA="$(plan_fixture_log "$PCA")"; /usr/bin/grep -v 'ev=approval' "$LCA" > "$LCA.t" && mv "$LCA.t" "$LCA"; seal_fixture "$PCA" "$LCA"; bound_marker "$RCA" "$SID" "$PCA"
CA_REQ="${PCA%/plans/*}/specs/epic-99-fixture/wave-01-fixture.requirements.md"; CA_SPEC="${CA_REQ%.requirements.md}.spec.md"
CA_CONT="$RCA/.bionic/docs/record/w0/continuation.md"
ab_docs "$PCA"
for f in "$PCA" "$CA_REQ" "$CA_SPEC"; do cp "$f" "$f.good"; done
ca_doc() { case "$1" in 1) printf '%s' "$CA_REQ" ;; 2) printf '%s' "$CA_SPEC" ;; *) printf '%s' "$PCA" ;; esac; }
ca_name() { case "$1" in 3) printf plan ;; *) printf 'step%s' "$1" ;; esac; }
ca_at() { bash -c '. "$1/proof.sh" && proof_step_event "$2" "$3"' _ "$SP_SCR/lib" "$PCA" "$1"; }
ca_open() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; OWED_ROOT="$2" OWED_PLAN="$3" owed_list | cut -f1' _ "$SP_SCR/lib" "$RCA" "$PCA" | /usr/bin/grep -cxE "approve:step$1([.]amend)?" || :; }
ca_ow() { OWED_ROOT="$RCA" OWED_SID="$SID" OWED_PLAN="$PCA" BIONIC_NOW_EPOCH=1767261600 bash -c '. "$1/owed.sh" >/dev/null 2>&1 && shift && "$@"' _ "$SP_SCR/lib" "${@:2}" >/dev/null 2>&1; }
ca_n() { log_untag < "$LCA" | /usr/bin/grep -c "^run/v1|ev=approval|key=step$1|" || :; }
ca_said() { printf '%s' "$1" | /usr/bin/grep -qF -- "$2" && echo yes || echo no; }
# ca_row <step> <id> <words the fault is named by>: the document is broken; put refuses it and opens nothing, then an
# ask opened over it as it stands is refused by approve, nothing appended; the document is put back.
ca_row() {
  local n="$1" pr po pn
  poke "$RCA" put "$(ca_name "$n")"; pr="$RC"; po="$(ca_said "$OUT" "$3")"; pn="$(ca_open "$n")"
  ca_ow "$n" owed_open --answers approved "approve:step$n" t q "$(cksum < "$(ca_doc "$n")")"
  poke "$RCA" approve "$(ca_name "$n")"
  expect_eq "CA-$2 put refuses it (exit 1), naming the fault, with no ask open; approve of an ask opened over it refuses it too (exit 1), naming it, nothing appended" \
    "1|yes|0|1|yes|0" "$pr|$po|$pn|$RC|$(ca_said "$OUT" "$3")|$(ca_n "$n")"
  ca_ow "$n" owed_close "approve:step$n" fixture
  for f in "$PCA" "$CA_REQ" "$CA_SPEC"; do cp "$f.good" "$f"; done; rm -f "$CA_CONT"
}
ca_put() {  # <step> -> the good document put (exit 0): its facts printed, its ask open at its sum, then approved (exit 0), once
  local n="$1" pr po pf
  poke "$RCA" put "$(ca_name "$n")"; pr="$RC"; po="$(printf '%s\n' "$OUT" | /usr/bin/grep -c "^document: .*/$(basename "$(ca_doc "$n")")$" || :)"; pf="$(ca_said "$OUT" 'Reply "approved"')"
  expect_eq "CA-$n+ the step's good document is put (exit 0): its facts printed, the prompt stated, its ask open at the document's sum" \
    "0|1|yes|1|$(cksum < "$(ca_doc "$n")")" "$pr|$po|$pf|$(ca_open "$n")|$(bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_drawn "approve:step$2" "$3" "$4"' _ "$SP_SCR/lib" "$n" "$PCA" "$RCA")"
  poke "$RCA" approve "$(ca_name "$n")"
  expect_eq "CA-$n+a …and approve records it (exit 0), once, its ask closed" "0|1|0" "$RC|$(ca_n "$n")|$(ca_open "$n")"
}
# ca_grow <header line> -> the plan's row states 100 lines of tests added, and its header the line given
ca_grow() { awk -v h="$1" '{ sub(/\| The first build\. It lands\. \|/, "| The first build. It lands. · tests-adds: 100 |"); print } /^walk: exempt$/ { print h }' "$PCA.good" > "$PCA"; }
ca_at 0
sed 's/^## Goal$/## Aim/' "$PCA.good" > "$PCA"; ca_row 0 0-GOAL 'has no ## Goal'
awk '{ print } /^walk: exempt$/ { print "rigor-override: by f on 2026-01-01" }' "$PCA.good" > "$PCA"; ca_row 0 0-OVERRIDE 'rigor: no override event'
ca_put 0; ca_at 1
sed '/^provenance:/d; /^issues:/d' "$CA_REQ.good" > "$CA_REQ"; ca_row 1 1-PROVENANCE 'REQ-1 has no provenance'
sed 's/^issues: 7$/issues: seven/' "$CA_REQ.good" > "$CA_REQ"; ca_row 1 1-ISSUES 'issues: takes issue numbers'
printf '\n## Inherited deferrals\n\nadopted: r/n.md#q-9 as REQ-1\n' >> "$CA_REQ"; ca_row 1 1-DISPOSAL 'a disposal names a deferral'
plan_fixture_twice "$CA_CONT"; ca_row 1 1-TWICE 'carried twice already (from=wz)'
ca_put 1; ca_at 2
sed 's/ (D1; REQ-1)//' "$CA_SPEC.good" > "$CA_SPEC"; ca_row 2 2-TAG 'carries no (D<n>; REQ-…) tag'
sed 's/| AC-1.1 |/| the first |/' "$CA_SPEC.good" > "$CA_SPEC"; ca_row 2 2-CRITERION 'holds words that are no criterion'
sed 's/new § PIN/§ NOPE/' "$CA_SPEC.good" > "$CA_SPEC"; ca_row 2 2-SECTION 'which tests/a.test.sh does not hold at HEAD'
ca_put 2; ca_at 3
sed 's/^walk: exempt$/walk: required/' "$PCA.good" > "$PCA"; ca_row 3 3-RUNNABLE 'holds no task of the kind walk'
ca_grow 'tests-growth-reason: a new reader'
ca_row 3 3-BUDGET 'states the tests budget and no rule for going over it'
ca_grow 'overrun-tests: 0'
ca_row 3 3-GROWTH 'the tests grow faster than the program (net +100 against 0)'
sed '/^fix-forecast:/d' "$PCA.good" > "$PCA"; ca_row 3 3-FORECAST 'states no fix-forecast'
ca_put 3
unbound

section "§ARCHITECTURE: the configuration says whether an architecture is owed and why, and a design that owes one is put only with its five parts stated, which its facts print"
# fails-when: a missing line reads as exempt at step 0's put (AR-1); the section's presence, an empty part or a bare none
# passes, or a model is asked first (AR-4); a header with no line stops a design (AR-5); one home alone is read (AR-6).
bound 180
# The run above, unapproved.
/usr/bin/grep -v 'ev=approval' "$LCA" > "$LCA.t" && mv "$LCA.t" "$LCA"; seal_fixture "$PCA" "$LCA"; ca_at 0
ar_head() { AR_H="$1" awk '/^architecture/ { next } { print } /^walk: / { print ENVIRON["AR_H"] }' "$PCA" > "$PCA.good"; cp "$PCA.good" "$PCA"; }
ar_facts() { sed -n "/^group: $1\$/,/^group: /s/^architecture/&/p" <<< "$OUT"; }
AR_REQ=$'architecture: required\narchitecture-reason: parts meet'
for h in '' 'architecture-reason: w' $'architecture: maybe\narchitecture-reason: w'; do ar_head "$h"; ca_row 0 "AR-1 '${h%%$'\n'*}'" 'add the header line architecture: required'; done
ar_write() { jq -n --arg p "$PCA" --arg c "$(sed "s/^walk: .*/&\narchitecture: $1/" "$PCA")" --arg s "$SID" '{session_id: $s, tool_name: "Write", tool_input: {file_path: $p, content: $c}}' |
  ( cd "$RCA" && CLAUDE_CODE_SESSION_ID="$SID" BIONIC_WALL_VERBOSE=1 bash "$BIONIC_HOOKS_DIR/canonical-sdlc-governing-skill.sh" 2>&1 ) | /usr/bin/grep -c 'invalid architecture: .* — allowed: required|exempt'; }
expect_eq "AR-2 the write of a plan refuses a word that is neither, and takes both" "1 0 0" "$(ar_write maybe) $(ar_write required) $(ar_write exempt)"
ar_head $'architecture: required\narchitecture-reason:'; ca_row 0 AR-1d 'add the header line architecture-reason: <why>'
ar_head "$AR_REQ"; poke "$RCA" put step0
expect_eq "AR-3 AC-18.10 with both the put goes on (exit 0), and its facts show the call and the reason" \
  "0|${AR_REQ//$'\n'/ · from the plan$'\n'} · from the plan" "$RC|$(ar_facts Gates)"
ca_at 2; ca_row 2 AR-4a 'the design has no ### Architecture'
AR_ALL='architecture: Parts — A reader.
architecture: Changes — It is new.
architecture: Connections — A page calls it, once.
architecture: Surfaces — One command.
architecture: Data — none: nothing is kept.'
ar_in() { # <file> [<edit>]
  printf '\n## Design\n\n### Architecture\n\n%s\n' "$(sed -E 's/^architecture: ([A-Z][a-z]+)/- **\1**/; s/, once/,\n\n  once/' <<< "$AR_ALL" | sed -E "${2:-}")" >> "$1"; }
ar_put() { op_reply '{\"ok\": true}'; poke "$RCA" put step2; }
AR=""; for e in /Parts/d /Changes/d /Connections/d /Surfaces/d /Data/d 's/(Data.*—).*/\1/' 's/none:.*/none/' 's/none:.*/None./'; do
  ar_in "$CA_SPEC" "$e"; ar_put; AR="$AR$RC$(op_count)$(sed -n 's/.*does not state \([A-Z][a-z]*\):.*/\1/p' <<< "$OUT") "; cp "$CA_SPEC.good" "$CA_SPEC"; done
expect_eq "AR-4b AC-18.11 one with a part left out, empty or a bare none is refused (exit 1), that part named alone, no model asked" \
  "10Parts 10Changes 10Connections 10Surfaces 10Data 10Data 10Data 10Data " "$AR"
ar_in "$CA_SPEC"; ar_put; expect_eq "AR-4c …and a whole one is put (exit 0), its facts printing each part whole" "0|$AR_ALL" "$RC|$(ar_facts Architecture)"
cp "$CA_SPEC.good" "$CA_SPEC"; AR=""; for h in $'architecture: exempt\narchitecture-reason: w' ''; do ar_head "$h"; ar_put; AR="$AR$RC$(ar_facts Architecture)"; done
expect_eq "AR-5 none is owed under exempt, nor by a header with no line" "00" "$AR"
ar_head "$AR_REQ"; ar_in "$RCA/d.md"; { printf -- '---\ndesign: d.md\n---\n'; cat "$CA_SPEC.good"; } > "$CA_SPEC"; ar_put; AR="$RC$(ar_facts Architecture)"
rm "$CA_SPEC"; sed 's/`tests.a.test.sh`/& new § PIN/' "$PCA.good" > "$PCA"; ar_in "$PCA"; ar_put
expect_eq "AR-6 it is read where the design is: the file its design: names, or the plan of a run with no spec" "0$AR_ALL|0$AR_ALL" "$AR|$RC$(ar_facts Architecture)"
expect_eq "AR-7 the parts the Step 2 page names are the ones asked for" "$(. "$SP_SCR/lib/plan-read.sh"; echo "$PLAN_ARCHITECTURE_PARTS")" \
  "$(/usr/bin/grep '^\*\*Architecture\.\*\*' "$BIONIC_HOOKS_DIR/../skills/canonical-sdlc/steps/2.md" | /usr/bin/grep -oE '`[A-Z][a-z]+`' | tr -d '`' | paste -sd' ' -)"
unbound

section "§DESIGN-CHECKED: put step2 asks a fresh model about the design as it stands, an objection holds the put and the approval unless the design is kept with a reason, and the facts say what the check found"
# fails-when: the ask of the person opens before the answer is read, or approve reads no answer (DC-1, DC-2, DC-7); the checker's
# folder holds `.bionic`, or code that is not the working head's, or is not given back (DC-4b); the answer is looked up without the
# spec, the design it points to or the requirements (DC-5, DC-6); --kept is taken with no objection, asks again or loses its
# reason (DC-3, DC-3b); the line or the search is dropped from the facts (DC-3, DC-4, DC-5, DC-8); a call's short wait bounds it, or the page's
# timeout ends the put before it (DC-9).
bound 180
RCA="$(made_repo design-checked)"; git -C "$RCA" checkout -q -b wave/01-fixture; mkdir -p "$RCA/lib"
echo 'the head' > "$RCA/lib/x.sh"; echo "the designer's notes" > "$RCA/.bionic/notes.md"
( cd "$RCA" && git add -f lib .bionic/notes.md && git commit -qm code ) >/dev/null 2>&1; echo 'not committed' > "$RCA/lib/x.sh"
PCA="$(plan_fixture --current 2 "$RCA/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave \
  "| T1 | 4 | build | The first build. It lands. | — | — | — | 30 | REQ-1 | lib/a.sh | — | — | pending |")"
LCA="$(plan_fixture_log "$PCA")"; /usr/bin/grep -v 'ev=approval' "$LCA" > "$LCA.t" && mv "$LCA.t" "$LCA"; seal_fixture "$PCA" "$LCA"; bound_marker "$RCA" "$SID" "$PCA"
CA_REQ="${PCA%/plans/*}/specs/epic-99-fixture/wave-01-fixture.requirements.md"; CA_SPEC="${CA_REQ%.requirements.md}.spec.md"; ab_docs "$PCA"
# This section's stand-in keeps what it was asked, where, and what stood there; DC_SLOW makes it outlast a call's wait.
DC_BIN="$TMPROOT/dc-bin"; mkdir -p "$DC_BIN"
printf '#!/bin/sh\necho ask >> "%s/count"; cat > "%s/asked"; pwd -P > "%s/at"; ls -A > "%s/holds"; cat lib/x.sh > "%s/code" 2>/dev/null; [ -z "$DC_SLOW" ] || sleep 3; cat "%s/reply"\n' \
  "$OP_DIR" "$DC_BIN" "$DC_BIN" "$DC_BIN" "$DC_BIN" "$OP_DIR" > "$DC_BIN/claude"; chmod +x "$DC_BIN/claude"
DC_PATH="$PATH"; PATH="$DC_BIN:$PATH"
DC_SEEN='\"searched\": [{\"for\": \"one reader\", \"nearest\": \"lib/x.sh:1\", \"same\": true}]'
DC_NO="{\\\"ok\\\": false, \\\"reason\\\": \\\"a reader exists\\\", $DC_SEEN}"; DC_YES="{\\\"ok\\\": true, $DC_SEEN}"
dc_put() { op_reply "$1"; poke "$RCA" put step2 "${@:2}"; DC="$RC|$(op_count)|$(ca_open 2)"; }   # -> DC: exit|asks|the approval's open asks
dc_fact() { printf '%s\n' "$OUT" | sed -n "s/^design check${1-}: //p"; }   # [<which line>] -> the facts' words
dc_ow() { ca_ow 2 owed_open --answers approved approve:step2 t q "$(cksum < "$CA_SPEC")"; }

dc_put "$DC_NO"
expect_eq "DC-1 AC-8.1 an objection holds the put (exit 1): asked once, no approval opened" "1|1|0" "$DC"
expect_eq "DC-1b …the objection and both ways on are said" "yes|yes|yes" \
  "$(ca_said "$OUT" 'a reader exists')|$(ca_said "$OUT" 'Change the design')|$(ca_said "$OUT" "session-poker.sh put step2 --kept '<why")"
dc_put "$DC_YES"; expect_eq "DC-1c …and put again unchanged it holds still, asking nothing" "1|0|0" "$DC"
dc_ow; poke "$RCA" approve step2
expect_eq "DC-2 AC-8.1 an ask opened over it all the same is not approved (exit 1), the objection named, nothing appended" "1|yes|0" "$RC|$(ca_said "$OUT" 'a reader exists')|$(ca_n 2)"
ca_ow 2 owed_close approve:step2 fixture
dc_put "$DC_YES" --kept ' '; expect_eq "DC-3c --kept with no reason is a usage error (exit 2)" "2|0|0" "$DC"
poke "$RCA" put step1 --kept 'why'; expect_eq "DC-3d …as it is on a step no model is asked about" "2" "$RC"
dc_put "$DC_YES" --kept 'that reader is another'
expect_eq "DC-3 AC-8.1 kept with a reason the put goes on (exit 0): nothing asked again, the approval open" "0|0|1" "$DC"
expect_eq "DC-3a AC-8.3 …the facts' line holds the objection and the reason" "kept over its objection: a reader exists · why: that reader is another" "$(dc_fact)"
dc_put "$DC_YES"; expect_eq "DC-3b …and put again it is kept still, by the same words" "0|0|1|kept over its objection: a reader exists · why: that reader is another" "$DC|$(dc_fact)"

printf '\nA design note.\n' >> "$CA_SPEC"; dc_put "$DC_NO"; ca_ow 2 owed_close approve:step2 fixture
printf '\nIt reads by that reader.\n' >> "$CA_SPEC"; dc_put "$DC_YES"
expect_eq "DC-4 AC-8.3 a design changed after an objection passes: one line says it changed and over what, the search is shown, and no pass is called a proof" \
  "0|1|1|changed; it passes as it stands · objected before: a reader exists|one reader: lib/x.sh:1" "$DC|$(dc_fact)|$(dc_fact ' searched for')"
expect_eq "DC-4b the checker reads the code of the working head, in a landing tree with no .bionic in it, given back after" "$(cd "$RCA" && pwd -P)/.bionic/tmp/landing/1|the head|no|no" \
  "$(cat "$DC_BIN/at")|$(cat "$DC_BIN/code")|$(/usr/bin/grep -qx .bionic "$DC_BIN/holds" && echo yes || echo no)|$([ -e "$RCA/.bionic/tmp/landing/1.held" ] && echo yes || echo no)"
expect_contains "DC-4c …and is handed the design as text, whole" "$(cat "$CA_SPEC")" "$(cat "$DC_BIN/asked")"
expect_contains "DC-4d …and the requirements" "$(cat "$CA_REQ")" "$(cat "$DC_BIN/asked")"

printf '\nAnother design note.\n' >> "$CA_SPEC"; dc_put "$DC_YES"
expect_eq "DC-5 AC-8.2 a design changed after a pass is asked about again" "0|1|1" "$DC"
dc_put "$DC_YES"; expect_eq "DC-5b …and, unchanged, is not" "0|0|1" "$DC"
printf '# epic\n\n## Design\n\nThe epic design.\n' > "$RCA/.bionic/docs/specs/epic.spec.md"
{ printf -- '---\ndesign: specs/epic.spec.md\n---\n'; cat "$CA_SPEC"; } > "$CA_SPEC.t" && mv "$CA_SPEC.t" "$CA_SPEC"; dc_put "$DC_YES"
expect_contains "DC-6 a design the spec points to is handed with it" "The epic design." "$(cat "$DC_BIN/asked")"
expect_eq "DC-6a …found as the write wall finds it: an absolute path as written, a docs folder's under the docs root, any other under the project" "/a/d.md /d/specs/d.md /p/x/d.md" \
  "$(. "$SP_SCR/lib/plan-read.sh"; for f in /a/d.md specs/d.md x/d.md; do resolve_design_path "$f" /d /p; done | paste -sd' ' -)"
for DC_F in "$RCA/.bionic/docs/specs/epic.spec.md" "$CA_REQ"; do
  printf '\nA later line.\n' >> "$DC_F"; poke "$RCA" approve step2; DC_A="$RC|$(ca_said "$OUT" 'has not been checked')|$(ca_n 2)"; dc_put "$DC_YES"
  expect_eq "DC-6b AC-8.2 ${DC_F##*/} changed after the pass, the spec not: the approval is refused (exit 1) until the put asks again" "1|yes|0|0|1|1" "$DC_A|$DC"
done
poke "$RCA" approve step2; expect_eq "DC-6c …and then it is approved (exit 0), once" "0|1" "$RC|$(ca_n 2)"
dc_put "$DC_NO"; expect_eq "DC-6d a design approved as it stands is asked about no more" "0|0|yes" "${DC%|*}|$(ca_said "$OUT" 'settled')"

printf '\nA third design note.\n' >> "$CA_SPEC"; ca_ow 2 owed_open --answers approved approve:step2.amend t q "$(cksum < "$CA_SPEC")"; poke "$RCA" approve step2
expect_eq "DC-7 AC-8.2 an ask opened with no check held is not approved (exit 1), the put named" "1|yes|1" "$RC|$(ca_said "$OUT" 'session-poker.sh put step2')|$(ca_n 2)"
# An approved design's put shows its change and no fact, so the put's own line says what the check found.
dc_said() { printf '%s\n' "$OUT" | sed -nE "s/^poker: the design's check: read [0-9]+, of (.*) since read [0-9]+, /\1, /p"; }
dc_put 'no JSON'; expect_eq "DC-8 no answer holds nothing: the approval opens and the put says so" "0|1|1|what changed, gave no answer: unreadable reply" "$DC|$(dc_said)"
dc_put "$DC_YES" --kept 'why'; expect_eq "DC-3e --kept with no objection held is refused (exit 1), nothing asked" "1|0|yes" "${DC%|*}|$(ca_said "$OUT" '--kept needs an objection')"
dc_put "$DC_YES"
expect_eq "DC-8b no answer is asked for again" "0|1|1|what changed, passes" "$DC|$(dc_said)"
DC_W="$(. "$SP_SCR/lib/opinion.sh"; printf '%s|' "$OPINION_WAIT_DESIGN"; OPINION_WAIT=1 OPINION_WAIT_DESIGN=60; export DC_SLOW=1
  opinion_ask --design "$RCA" d r | cut -f1; opinion_ask c d b | cut -f1)"
expect_eq "DC-9 a design has a wait of its own: an answer too late for a call is in time for it" $'pass\nnone' "${DC_W#*|}"
DC_T="$(sed -n 's/.*put step2` with a Bash `timeout` of \([0-9]*\).*/\1/p' "${BIONIC_HOOKS_DIR}/../skills/canonical-sdlc/steps/2.md")"
expect_true "DC-9b …and the timeout the Step 2 page gives the put (${DC_T:-none} ms) outlasts it by a minute at least" test "${DC_T:-0}" -ge "$(( (${DC_W%%|*} + 60) * 1000 ))"
PATH="$DC_PATH"
unbound

section "§DESIGN-CHANGED: a design put again is asked about by what changed in it, with the objections still open and those kept over; the whole of it is asked about first, with --whole, and where no earlier text is kept"
# fails-when: a later put asks the whole question, or its question lacks the difference, an objection still open or one kept over
# (CG-2 to CG-5), or a changed requirement (CG-6); a closed objection is handed as open (CG-3); no answer is followed, counted or
# kept (CG-7); --whole asks of the change (CG-8), lifts an objection the design holds (CG-8b) or loses a held answer to no answer
# (CG-8c); a read is followed whose text is gone (CG-9); the put says another read or scope (each).
bound 180; PATH="$DC_BIN:$PATH"
# The run above, its design never read.
/usr/bin/grep -v 'ev=approval\|ev=opinion' "$LCA" > "$LCA.t" && mv "$LCA.t" "$LCA"; seal_fixture "$PCA" "$LCA"; ab_docs "$PCA"
CG_DIR="${PCA%/plans/*}/record/wave-01-fixture/design-reads"; rm -rf "$CG_DIR"
cg_whole() { ( . "$SP_SCR/lib/opinion.sh"; opinion_prompt --design "$(cat "$CA_SPEC")" "$(cat "$CA_REQ")" ); }
cg_no() { printf '{\\"ok\\": false, \\"reason\\": \\"%s\\"}' "$1"; }
cg_line() { printf '\n%s\n' "$1" >> "$CA_SPEC"; }
cg_part() { sed -n "/^<$1>\$/,/^<\/$1>\$/p" "$DC_BIN/asked" | sed '1d;$d'; }   # <tag> -> what the question holds in it
cg_put() {  # <reply> [<flag>]… -> CG: exit|asks|the question asked: whole, change or none|what the put says of the read
  : > "$DC_BIN/asked"; dc_put "$@"
  CG=change; [ -s "$DC_BIN/asked" ] || CG=none; [ "$(< "$DC_BIN/asked")" != "$(cg_whole)" ] || CG=whole
  CG="${DC%|*}|$CG|$(printf '%s\n' "$OUT" | sed -n "s/^poker: the design's check: //p")"
}
cg_put "$(cg_no 'a reader exists')"
expect_eq "CG-1 a design never read is asked about whole" "1|1|whole|read 1, of the whole design, objects" "$CG"
cg_line 'It reads by that reader.'; cg_put "$(cg_no 'the new line forks the count')"
expect_eq "CG-2 changed in answer and put again, it is asked about the change" "1|1|change|read 2, of what changed since read 1, objects; an earlier objection it does not repeat is closed" "$CG"
expect_eq "CG-2b …handed the difference, the objection still open, and the design as it stands" "+It reads by that reader.|a reader exists|yes" \
  "$(cg_part change | /usr/bin/grep '^+[^+]')|$(cg_part open)|$(ca_said "$(cg_part design)" "$(cat "$CA_SPEC")")"
CG_E="$(log_untag < "$LCA" | /usr/bin/grep 'ev=opinion|')"
expect_eq "CG-2c …its event naming its count and the answer it follows, as a design's" "1:|2:$(sed -n '1s/.*|id=\([^|]*\)|.*/\1/p' <<< "$CG_E")|2" \
  "$(sed -n 's/.*|read=\([0-9]*\).*/\1/p' <<< "$CG_E" | sed -n 1p):|$(sed -n '2s/.*|read=\([0-9]*\)|follows=\([^|]*\).*/\1:\2/p' <<< "$CG_E")|$(/usr/bin/grep -c '|form=design|' <<< "$CG_E")"
cg_put "$DC_YES"; expect_eq "CG-2d …and put unchanged asks nothing and holds" \
  "1|0|none|read 2, of what changed since read 1, objects; an earlier objection it does not repeat is closed; the design has not changed since, so nothing was asked" "$CG"
cg_line 'One count.'; cg_put "$DC_YES"
expect_eq "CG-3 the next read is handed what the newest left open, not what it closed, and its pass opens the approval" \
  "0|1|change|read 3, of what changed since read 2, passes|the new line forks the count|+One count.|1" "$CG|$(cg_part open)|$(cg_part change | /usr/bin/grep '^+[^+]')|$(ca_open 2)"
cg_line 'A small change.'; cg_put "$(cg_no 'a small fault')"
expect_eq "CG-4 a small change after a pass is asked about as a change, with no objection open" \
  "1|1|change|None: the last read passed the design.|+A small change." "${CG%|*}|$(cg_part open)|$(cg_part change | /usr/bin/grep '^+[^+]')"
cg_put "$DC_YES" --kept 'it is meant'
expect_eq "CG-4b …and kept over, the put says so" "0|0|none|read 4, of what changed since read 3, objects and is kept over" "${CG%%;*}"
for CG_N in 5 5b; do
  cg_line "Change $CG_N."; cg_put "$DC_YES"
  expect_eq "CG-$CG_N an objection kept over is handed as kept, with its reason, and as no open one, at every read after" "0|1|change|a small fault The author's reason: it is meant|no" \
    "${CG%|*}|$(cg_part kept | paste -sd' ' -)|$(ca_said "$(cg_part open)" 'a small fault')"
done
printf '\nA later need.\n' >> "$CA_REQ"; cg_put "$DC_YES"
expect_eq "CG-6 requirements changed alone are asked about as a change" "0|1|change|+A later need." "${CG%|*}|$(cg_part change | /usr/bin/grep '^+[^+]')"
CG_K="$(ls "$CG_DIR" | wc -l)"; cg_line 'Seven.'; cg_put 'no JSON'
expect_eq "CG-7 no answer keeps no text" "0|1|change|read 8, of what changed since read 7, gave no answer: unreadable reply|$CG_K" "$CG|$(ls "$CG_DIR" | wc -l)"
cg_put "$DC_YES"; expect_eq "CG-7b …is neither counted nor followed" "0|1|change|read 8, of what changed since read 7, passes|+Seven." "$CG|$(cg_part change | /usr/bin/grep '^+[^+]')"
cg_line 'Eight.'; cg_put "$(cg_no 'a hole')" --whole
expect_eq "CG-8 --whole asks the whole question of a changed design" "1|1|whole|read 9, of the whole design, objects" "$CG"
cg_put "$DC_YES" --whole
expect_eq "CG-8b …and lifts no objection the design holds as it stands" "1|0|none|read 9, of the whole design, objects; nothing was asked, because a whole read lifts no objection: change the design or keep it with --kept first" "$CG"
cg_line 'Nine.'; cg_put "$DC_YES"; cg_put 'no JSON' --whole
expect_eq "CG-8c a design that passed is asked about whole again, and no answer leaves its pass standing" \
  "0|1|whole|read 11, of the whole design, gave no answer: unreadable reply|yes" "$CG|$(ca_said "$(dc_fact)" 'it passes as it stands')"
cg_put "$(cg_no 'a late hole')" --whole; expect_eq "CG-8d …and an objection takes the pass's place" "1|1|whole" "${CG%|*}"
for CG_A in 'step1 --whole' 'step2 --whole --kept' 'step2 --whole x'; do poke "$RCA" put $CG_A; expect_eq "CG-8e put $CG_A is a usage error (exit 2)" 2 "$RC"; done
rm -rf "$CG_DIR"; cg_line 'Ten.'; cg_put "$DC_YES"
expect_eq "CG-9 with no text kept of the newest read the whole design is asked about" "0|1|whole|read 12, of the whole design, passes" "$CG"
rm -rf "$CG_DIR"; cg_put "$DC_YES"; cg_line 'Eleven.'; cg_put "$DC_YES"
expect_eq "CG-9b …and an answer held with none has it kept at the next put of the same design" "0|1|change|read 13, of what changed since read 12, passes" "$CG"
PATH="$DC_PATH"
unbound

section "§ITEM: a release card's item approved directly is recorded on the command, its ask closed, with no message read"
# fails-when: approve of a release card's item reads a message, or refuses for want of one; it leaves its ask open.
RIT="$(make_repo item)"; PIT="$(s34_plan "$RIT" 4)"; LIT="$(run_log "$PIT")"
sed '/^| T5 | /s/| T1, T2 |/| T1, T2, approval:deploy-web, approval:deploy-db |/' "$PIT" > "$PIT.new" && mv "$PIT.new" "$PIT"
it_ask() { OWED_ROOT="$RIT" OWED_PLAN="$PIT" OWED_SID="$SID" BIONIC_NOW_EPOCH=1767261600 bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_open --answers "$3 approve;$3 withhold;$3 default;$3 recommended" "approve:$2" t q' _ "$SP_SCR/lib" "$@"; }
it_open() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; OWED_ROOT="$2" OWED_PLAN="$3" owed_list | cut -f1' _ "$SP_SCR/lib" "$RIT" "$PIT" | /usr/bin/grep -cx "approve:$1"; }
it_ask deploy-web 1; poke "$RIT" approve deploy-web
expect_eq "IT-1 approve deploy-web, with no message to read, is recorded (exit 0), naming no words, and its ask closed" "0|1|0|0" \
  "$RC|$(/usr/bin/grep -c '|ev=approval|key=deploy-web|' "$LIT")|$(/usr/bin/grep -c '|ev=approval|key=deploy-web|.*|said=' "$LIT")|$(it_open deploy-web)"

section "§PARTS: the release-entry parts render in the checkout they run from: a row's tree commits on its own branch and the working branch stays put, the working branch's checkout moves it, and the part line names the tree (REQ-12 AC-12.1, AC-12.2)"
# fails-when: a verb run from the row's tree commits on the working branch or moves it, leaves the tree's branch or its
# working tree without the part, changes the commit message, or writes no tree= on the part line; the working branch's
# checkout no longer moves its branch; a checkout on main commits on main.
PA_V=9.9.9
PA_S1='The one limit the run defers, stated.'
pa_tip() { git -C "$RPA" rev-parse --verify -q "refs/heads/$1"; }
pa_ev() { cat "$(run_log "$PPA")" 2>/dev/null | /usr/bin/grep "|part=$1|" | tail -1 | log_untag; }
pa_has() { /usr/bin/grep -c "^$2" "$1/CHANGELOG.md" 2>/dev/null | tr -d ' '; }
RPA="$(make_repo parts)"; RPA="$(cd "$RPA" && pwd -P)"
printf '# Changelog\n\n## %s — 2026-10-25\n\n### The work\n\n- one change\n\n### The landing numbers\n\nthe numbers\n' "$PA_V" > "$RPA/CHANGELOG.md"
( cd "$RPA" && git add CHANGELOG.md && git commit -qm "the entry" && git branch -M main && git checkout -qb wave/01-fixture ) >/dev/null 2>&1
PPA="$(s34_plan "$RPA" 4)"; PA_LOG="$(plan_fixture_log "$PPA")"
awk -v v="$PA_V" 'NR == 1 { print; print "release: " v; next }
  { print }
  /^\| T5 \|/ { print "| T3 | 7 | doc | the entry. The release entry is written. | — | 10 | REQ-1 | CHANGELOG.md | — |"
               print "| T4 | 8 | integrate | the pull request. The run reaches main. | — | 10 | REQ-1 | — | — |" }' \
  "$PPA" > "$PPA.n" && mv "$PPA.n" "$PPA"
PA_H="$(pa_tip wave/01-fixture)"
defer_finding "$RPA" "$PA_H" "$PA_S1" >> "$PA_LOG"
sp_fact "$PPA" "$(pa_lib proof_waiver_line adversarial "$PA_H" "$GIT_AUTHOR_NAME" 2026-10-25T10:00:00Z 'go on')"
git -C "$RPA" worktree add -q -b wt/01-T3 "$TMPROOT/parts-T3" wave/01-fixture >/dev/null 2>&1
PA_WT="$(cd "$TMPROOT/parts-T3" && pwd -P)"
expect_eq "PA-0 precondition: the plan's working branch is wave/01-fixture, the sentence is stated, the waiver is a line of its own, the row's tree is on wt/01-T3 at the working branch's head" \
  "wave/01-fixture|1|1|wt/01-T3|$PA_H" \
  "$(pa_lib plan_working_branch "$PPA")|$(/usr/bin/grep -c '|ev=finding|.*|to=defer|.*|stated=' "$PA_LOG" | tr -d ' ')|$(/usr/bin/grep -c '|ev=waiver|question=adversarial|' "$PA_LOG" | tr -d ' ')|$(git -C "$PA_WT" symbolic-ref --short -q HEAD)|$(git -C "$PA_WT" rev-parse HEAD)"

poke "$PA_WT" known-limits-part T3
PA_T1="$(pa_tip wt/01-T3)"
expect_eq "PA-1 known-limits-part run from the row's tree commits on the tree's branch: exit 0, the checkout's own author, on the tree's head, the message as before" \
  "0|$GIT_AUTHOR_NAME <$GIT_AUTHOR_EMAIL>|$PA_H|line: the $PA_V entry's Known limits, rendered from the plan's deferrals" \
  "$RC|$(git -C "$RPA" log -1 --format='%an <%ae>|%P|%s' "$PA_T1" 2>/dev/null)"
[ "$RC" = 0 ] || show_out 6
expect_eq "PA-1b …rendered into the tree: its HEAD is the commit, its CHANGELOG.md holds the sentence and is clean" \
  "$PA_T1|1|" "$(git -C "$PA_WT" rev-parse HEAD)|$(pa_has "$PA_WT" "- $PA_S1")|$(git -C "$PA_WT" status --porcelain -- CHANGELOG.md)"
expect_eq "PA-2 …and the working branch is where it was, its checkout without the part" \
  "$PA_H|$PA_H|0" "$(pa_tip wave/01-fixture)|$(git -C "$RPA" rev-parse HEAD)|$(pa_has "$RPA" "- $PA_S1")"
expect_contains "PA-3 the part line names the commit, the tree's branch and the tree" \
  "|ev=published|part=known-limits|commit=$PA_T1|branch=wt/01-T3|tree=$PA_WT|by=T3|at=" "$(pa_ev known-limits)"

poke "$PA_WT" reviews-part T4
PA_T2="$(pa_tip wt/01-T3)"
expect_eq "PA-4 reviews-part run from the row's tree commits on the tree's branch: exit 0, the checkout's own author, on the tree's head, the message as before" \
  "0|$GIT_AUTHOR_NAME <$GIT_AUTHOR_EMAIL>|$PA_T1|line: the $PA_V entry's reviews, rendered from the plan before the pull request" \
  "$RC|$(git -C "$RPA" log -1 --format='%an <%ae>|%P|%s' "$PA_T2" 2>/dev/null)"
[ "$RC" = 0 ] || show_out 6
expect_eq "PA-4b …rendered into the tree: its HEAD is the commit and its CHANGELOG.md holds the part" \
  "$PA_T2|1" "$(git -C "$PA_WT" rev-parse HEAD)|$(pa_has "$PA_WT" '### The reviews')"
expect_eq "PA-5 …and the working branch is where it was" "$PA_H|0" "$(pa_tip wave/01-fixture)|$(pa_has "$RPA" '### The reviews')"
expect_contains "PA-6 the part line names the commit, the tree's branch and the tree" \
  "|ev=published|part=reviews|commit=$PA_T2|branch=wt/01-T3|tree=$PA_WT|by=T4|at=" "$(pa_ev reviews)"

poke "$RPA" known-limits-part T3
PA_T3="$(pa_tip wave/01-fixture)"
expect_eq "PA-7 run from the checkout holding the working branch, known-limits-part moves that branch: exit 0, a commit on its old head" \
  "0|$GIT_AUTHOR_NAME <$GIT_AUTHOR_EMAIL>|$PA_H" "$RC|$(git -C "$RPA" log -1 --format='%an <%ae>|%P' "$PA_T3" 2>/dev/null)"
expect_eq "PA-7b …by a fast-forward of that checkout, which holds the sentence; the row's branch is untouched" \
  "$PA_T3|1|$PA_T2" "$(git -C "$RPA" rev-parse HEAD)|$(pa_has "$RPA" "- $PA_S1")|$(pa_tip wt/01-T3)"
expect_contains "PA-8 …and its part line names the working branch and its checkout" \
  "|ev=published|part=known-limits|commit=$PA_T3|branch=wave/01-fixture|tree=$RPA|by=T3|at=" "$(pa_ev known-limits)"

git -C "$RPA" worktree add -q "$TMPROOT/parts-main" main >/dev/null 2>&1
PA_M="$(pa_tip main)"
poke "$TMPROOT/parts-main" reviews-part T4
PA_T4="$(pa_tip wave/01-fixture)"
expect_eq "PA-9 run from a checkout on main, reviews-part commits on the working branch as before, main unmoved" \
  "0|$PA_T3|$PA_M|$PA_T4" "$RC|$(git -C "$RPA" log -1 --format='%P' "$PA_T4" 2>/dev/null)|$(pa_tip main)|$(git -C "$RPA" rev-parse HEAD)"
expect_contains "PA-9b …and its part line names the working branch and the checkout holding it" \
  "|ev=published|part=reviews|commit=$PA_T4|branch=wave/01-fixture|tree=$RPA|by=T4|at=" "$(pa_ev reviews)"

section "§START: start <id> records the birth, renders the brief and makes the tree of a row the plan holds, then owes one task-list entry, at the end (REQ-14 AC-14.1, REQ-18 AC-18.1)"
# fails-when: after start the log lacks the row's birth, or its brief or its tree is missing; the owed line names more
# than one entry, or asks for the entries after it to be made again.
bound 120
sr_world start
SR_TREE="$RSR/.worktrees/99-01-T7"; SR_BRIEFS="$RSR/.bionic/docs/record/wave-01-fixture/briefs"
sr_owed() { outg -c "$1"; }
# An older wave of the same number left a branch with a commit no other branch holds; the run's start must not meet it.
( cd "$RSR" && git checkout -q -b wt/01-T7 && git commit -q --allow-empty -m "an older run's work" && git checkout -q wave/01-fixture ) >/dev/null 2>&1
SR_OLD="$(git -C "$RSR" rev-parse refs/heads/wt/01-T7 2>&1)"
poke "$RSR" start T7
expect_eq "START-1 start of a row the plan holds exits 0" "0" "$RC"
expect_eq "START-1b AC-14.1 …the run's log holds the row's birth, once" "1" "$(/usr/bin/grep -c '|ev=born|row=T7|' "$SR_LOG")"
expect_true "START-1c AC-14.1 …its brief is rendered under its name" test -s "$SR_BRIEFS/T7.md"
expect_eq "START-1d AC-14.1 …and its tree is made at the working head, on its branch" \
  "wt/99-01-T7 $(git -C "$RSR" rev-parse wave/01-fixture)" "$(git -C "$SR_TREE" rev-parse --abbrev-ref HEAD 2>&1) $(git -C "$SR_TREE" rev-parse HEAD 2>&1)"
expect_eq "START-1e AC-31.1 …an older wave's branch of the same number refused nothing, and still holds its commit" \
  "$SR_OLD|an older run's work" "$(git -C "$RSR" rev-parse refs/heads/wt/01-T7 2>&1)|$(git -C "$RSR" log -1 --format=%s refs/heads/wt/01-T7 2>&1)"
expect_eq "START-2 AC-18.1 its last line owes one task-list entry, added at the end of the list" \
  "poker: start — owed: add the task-list entry 4/T7: Start the row at the end of the list, and mark it in progress." "$(printf '%s\n' "$OUT" | tail -1)"
expect_eq "START-2b …said once, and no entry after it is to be made again" "1|0" "$(sr_owed 'owed:')|$(sr_owed recreate)"
poke "$RSR" start T7 T7-r2
expect_eq "START-3 a second start under a re-dispatch's name exits 0, and the birth stands once" \
  "0|1" "$RC|$(/usr/bin/grep -c '|ev=born|row=T7|' "$SR_LOG")"
expect_eq "START-3b …the brief is rendered for the new name, and the kept tree is marked for it" "1|T7-r2" \
  "$(test -s "$SR_BRIEFS/T7-r2.md" && echo 1)|$(bash -c '. "$1/worktree.sh" >/dev/null 2>&1; worktree_marker "$2"' _ "$SP_SCR/lib" "$SR_TREE")"
expect_eq "START-3c …and it owes no new entry: the one it has goes in progress" \
  "poker: start — owed: mark the task-list entry 4/T7: Start the row in progress." "$(printf '%s\n' "$OUT" | tail -1)"
poke "$RSR" start T7-r4
expect_contains "START-4 a name typed as the row is refused, naming the form that starts it" "start T7 T7-r4 starts row T7" "$OUT"
unbound

# Counted by the row's own whole names: a folder's path may hold the id by chance.
so_made() {  # <repo> <row> -> how many of the row's briefs, trees and born lines stand
  { ls "$1/.bionic/docs/record/wave-01-fixture/briefs" | /usr/bin/grep -xE "$2(-r[0-9]+)?\.md"
    ls "$1/.worktrees" | /usr/bin/grep -xE ".*-$2"; /usr/bin/grep "|ev=born|row=$2|" "$SR_LOG"; } 2>/dev/null | /usr/bin/grep -c .
}
so_start() { pl_keep; ph_start "$@"; pl_back; }  # as ph_start, the place it took put back, so the next case asks of the same world
ph_start() {  # <repo> <row> [<role>] -> the start's rc and what refused it, its words in $TMPROOT/so-out; `made` if a refusal made anything
  local w=- m
  m="$(so_made "$1" "$2")"; poke "$1" start "$2" ${3:+--role "$3"}; printf '%s' "$OUT" > "$TMPROOT/so-out"
  case "$OUT" in *'no room for one more writer'*) w=room ;; *"places are taken"*) w=batch ;; esac
  [ "$RC" = 0 ] || [ "$m" = "$(so_made "$1" "$2")" ] || w="$w made"
  printf '%s %s' "$RC" "$w"
}
so_landed() { rm -f "$BIONIC_GATE_DIR/cost/agents"; landed_cost "$1" "$PSR"; }
so_fill() { forget_digest "$RSR"; poke "$RSR" tick; printf '%s|%s' "$(printf '%s\n' "$OUT" | sed -n 's/^poker: FILL \(T.*\)/\1/p')" "$(printf '%s\n' "$OUT" | sed -n 's/^poker: no FILL — //p')"; }

section "§START-ROOM: a writer starts beside another agent only where the machine has room for it, at the start and at the dispatch wall; alone it starts, and a reader starts (AC-28.2)"
# fails-when: the start or the wall lets a writer in beside an agent on a full machine, or says no cores in use or share; either
# refuses a writer that would work alone, or the wall a reader with no task; the tick offers what they refuse, or offers none where they start it.
bound 240
sr_world start-room; new_roster "$RSR"; so_landed 2
SR_M="$TMPROOT/holds-T7"; mkdir -p "$SR_M/.bionic/docs/record/wave-01-fixture/briefs/" "$SR_M/.worktrees/99-01-T70"
: > "$SR_M/.bionic/docs/record/wave-01-fixture/briefs/T70.md"; SR_M0="$(so_made "$SR_M" T7)"
mkdir "$SR_M/.worktrees/99-01-T7"; : > "$SR_M/.bionic/docs/record/wave-01-fixture/briefs/T7.md"
expect_eq "SR-0 what a start made is counted by the row's own names, in a folder whose path holds the id (another row's|its own)" \
  "0|2" "$SR_M0|$(so_made "$SR_M" T7)"
export BIONIC_PROBE_BUSY_CORES=5.0
add_row "$RSR" name=T1 row=T1 agent_id=at1 plan="$PSR"
expect_eq "SR-1 5 of 8 cores busy, a task costing 2, the share 80% less one core: with another writer at work a writer's start is refused and makes nothing (rc|why)" \
  "1 room" "$(so_start "$RSR" T7)"
expect_contains "SR-1b …it states the cores in use, the share and who is at work" "5.0 of 8 cores are in use" "$(cat "$TMPROOT/so-out")"
expect_contains "SR-1c …" "the share is 80%" "$(cat "$TMPROOT/so-out")"
expect_contains "SR-1d …" "at work: T1" "$(cat "$TMPROOT/so-out")"
expect_eq "SR-1e …and the tick offers no writer" "|the gate gives no room (its line above); 1 writer row(s) wait." "$(so_fill)"
so_fill > /dev/null; expect_contains "SR-1f …whose gate line says the cores, those in use, what is promised and not in use yet, those held back and those free" \
  "cores=8 busy=5.0 promised=2 held=2.6 free=0 " "$(s47_lines gate)"
expect_eq "SR-2 the same room, asked by the dispatch wall: a writer is refused" "room" "$(so_call "$RSR" "$PSR" T7 bionic:senior-implementor)"
expect_contains "SR-2b …stating the cores in use and the share" "5.0 of 8 cores are in use" "$(cat "$TMPROOT/so-said")"
expect_eq "SR-3 an agent with no task, whose role only reads, is not refused for room there" "-" "$(so_call "$RSR" "$PSR" res-9 bionic:researcher)"
new_roster "$RSR"
expect_eq "SR-4 no agent at work, the machine as busy: the tick offers one writer, and start and wall let it in" "T1||0 -|-" \
  "$(so_fill)|$(so_start "$RSR" T7)|$(so_call "$RSR" "$PSR" T7 bionic:senior-implementor)"
add_row "$RSR" name=T1 row=T1 agent_id=at1 plan="$PSR"
export BIONIC_PROBE_BUSY_CORES=1.0
expect_eq "SR-5 the cores free again, one other writer at work: both let the writer in" "0 -|-" "$(so_start "$RSR" T7)|$(so_call "$RSR" "$PSR" T7 bionic:senior-implementor)"
add_row "$RSR" name=T5 row=T5 agent_id=at5 plan="$PSR"
expect_eq "SR-6 idle, with two writers that have asked for no run yet: what they are promised is held for them, and both refuse a third" \
  "1 room|room" "$(so_start "$RSR" T7)|$(so_call "$RSR" "$PSR" T7 bionic:senior-implementor)"
rm -f "$BIONIC_GATE_DIR/cost/agents"
# From a writer's first test on, the cores in use hold what it uses, so nothing is held for it beside them.
export BIONIC_PROBE_BUSY_CORES=3.0 BIONIC_GATE_DIR="$TMPROOT/gate-start-run"
new_roster "$RSR"; so_landed 2; add_row "$RSR" name=T1 row=T1 agent_id=at1 plan="$PSR"; mkdir -p "$BIONIC_GATE_DIR/requests"
expect_eq "SR-7 3 of 8 cores busy, a writer open that has asked for no run: its whole promise is held, and the tick, the start and the wall refuse a second" \
  "|the gate gives no room (its line above); 1 writer row(s) wait.|1 room|room" \
  "$(so_fill)|$(so_start "$RSR" T7)|$(so_call "$RSR" "$PSR" T7 bionic:senior-implementor)"
s31_carry "$RSR"
expect_absent "SR-7b …and the turn end asks for no start (SR-8c reads the same words here)" "ready with room: T7" "$(s31_reason)"
SR_AT=$(( $(date +%s) - 120 ))
printf 'key=k\nkind=work\nwho=%s:T1\ntree=%s\nasked=%s\nholder=%s:%s\nadmitted=%s\npromise=0:1:60\n' "$SID" "$RSR" "$SR_AT" \
  "$$" "$(bash -c '. "$1/slots.sh"; _slots_since "$2"' _ "$SP_SCR/lib" "$$")" "$SR_AT" > "$BIONIC_GATE_DIR/requests/1"
sed "s/:T1\$/:T5/" "$BIONIC_GATE_DIR/requests/1" > "$TMPROOT/sr-t5"
expect_contains "SR-8 precondition: the store holds that run, admitted and running" "admitted=1 " \
  "$(bash -c '. "$1/gate.sh"; gate_state' _ "$SP_SCR/lib" 2>&1) "
expect_eq "SR-8b as many in use, that writer's first run, of 1 core, let in two minutes ago: the tick offers a second, and the start and the wall let it in" \
  "T7-r2||-|0 -" "$(so_fill)|$(so_call "$RSR" "$PSR" T7 bionic:senior-implementor)|$(so_start "$RSR" T7)"
s31_carry "$RSR"
expect_contains "SR-8c …and the turn end asks for that start" "ready with room: T7" "$(s31_reason)"
printf 'ended=%s\nrc=0\n' "$((SR_AT + 60))" >> "$BIONIC_GATE_DIR/requests/1"
expect_eq "SR-8d …the run ended and none since: both still let it in" "-|0 -" "$(so_call "$RSR" "$PSR" T7 bionic:senior-implementor)|$(so_start "$RSR" T7)"
cp "$TMPROOT/sr-t5" "$BIONIC_GATE_DIR/requests/1"
expect_eq "SR-8e …the same run another agent's: T1 has had none, and both refuse" "room|1 room" "$(so_call "$RSR" "$PSR" T7 bionic:senior-implementor)|$(so_start "$RSR" T7)"
export BIONIC_GATE_DIR="$SP_GATE_DIR"
unbound

section "§ONE-FIGURE: a tick, a start and a dispatch wait for no reading while one of thirty seconds stands, and begin one behind their work when none does"
# fails-when: one of them measures beside a kept figure, or more than once with none, or waits for its first reading in the
# foreground; a no is given on the kept figure, or on the one begun behind the command's own work.
bound 300
sr_world one-figure; new_roster "$RSR"; so_landed 2; add_row "$RSR" name=T1 row=T1 agent_id=at1 plan="$PSR"
OF_D="$TMPROOT/of"; mkdir -p "$OF_D/bin"; printf '#!/bin/bash\necho Darwin\n' > "$OF_D/bin/uname"
printf '%s\n' '#!/bin/bash' "echo x >> '$OF_D/n'; printf ' cpu\n us sy id\n 1 1 98\n%3d  0 50\n' \"\$(cat '$OF_D/us')\"" > "$OF_D/bin/iostat"; chmod +x "$OF_D"/bin/*
of() {  # <percent in use> <a kept figure's cores, or -> <command>... -> what the command says, how often it measured, and `-` for a last reading begun behind it
  local t; echo "$1" > "$OF_D/us"; : > "$OF_D/n"; rm -rf "$OF_D/busy" "$OF_D/busy.lock"; t=$(($(date +%s) - 10)); [ "$2" = - ] || echo "$2 $t $t" > "$OF_D/busy"; shift 2
  ( unset BIONIC_PROBE_BUSY_CORES; export BIONIC_BUSY_DIR="$OF_D" PATH="$OF_D/bin:$PATH"; "$@" )
  printf ' %s%s; ' "$(grep -c . "$OF_D/n")" "$(sed -n '2{/^-$/p;}' "$OF_D/busy")"
}
of_all() { of "$1" "$2" so_fill; of "$1" "$2" so_start "$RSR" T7; of "$1" "$2" so_call "$RSR" "$PSR" T7 bionic:senior-implementor; }
expect_eq "OF-1 a figure ten seconds old gives the yes, and none of them measures (tick; start; wall)" "T7| 0; 0 - 0; - 0; " "$(of_all 10 1)"
expect_eq "OF-2 none kept: each measures once, behind its own work" "T7| 1-; 0 - 1-; - 1-; " "$(of_all 10 -)"
expect_eq "OF-3 a no on the kept figure is measured once, and answered by that" "T7| 1; 0 - 1; - 1; " "$(of_all 10 7)"
OF_N="|the gate gives no room (its line above); 1 writer row(s) wait."
expect_eq "OF-4 a no with none kept: the reading begun behind, and one more waited for" "$OF_N 2; 1 room 2; room 2; " "$(of_all 90 -)"
unbound

section "§READER-NO-ROOM: a task that only reads needs no room and no writer's place, whatever role runs it, and with only readers at work a first writer starts (AC-26.2, AC-26.3)"
# fails-when: a reader at work keeps a first writer out; a site that asks who needs room reads the role of an agent with a task;
# one that asks what an agent may do reads its task.
bound 240
sr_world reader-room; new_roster "$RSR"; so_landed 2; export BIONIC_PROBE_BUSY_CORES=5.0
rr_both() { printf '%s|%s' "$(so_start "$RSR" "$1" "$2")" "$(so_call "$RSR" "$PSR" "$1" "$2")"; }
rr_open() {  # <name>:<role>... -> the roster holds these alone, each name that is a task's bound to it
  local a n; new_roster "$RSR"
  for a in "$@"; do
    n="${a%%:*}"; set -- plan="$PSR" agent_id="a$n" name="$n" subagent_type="bionic:${a#*:}"
    [ "$n" = "${n#T}" ] || set -- "$@" row="$n"
    add_row "$RSR" "$@"
  done
}
# Both writers' files are documents, since a walk waits on each open task that writes a tracked path.
ta_put "$PSR" '| T1 | 4 | build | The first build. It lands. | — | 30 | REQ-1 | .bionic/docs/specs/a.md | — |
| T7 | 4 | build | Start the row. One verb starts it. · complexity: complex | — | 30 | REQ-1 | .bionic/docs/specs/s.md | record/wave-01-fixture/T7.md |'
seal_fixture "$PSR" "$SR_LOG"
rr_open res-1:researcher res-2:researcher
expect_eq "RR-1 AC-26.2 two readers at work, the machine full: the tick offers a first writer, and the start and the wall let it in" \
  "T1||0 -|-" "$(so_fill)|$(rr_both T7 bionic:senior-implementor)"
ta_put "$PSR" '| T8 | 4 | walk | Walk the change. It is seen to work. | approval:plan | 30 | REQ-1 | .bionic/docs/record/wave-01-fixture/T8.md | .bionic/docs/record/wave-01-fixture/T8.md |'
seal_fixture "$PSR" "$SR_LOG"
rr_open T8:implementor
expect_eq "RR-2 the one at work runs a walk under a role that can write: it is no writer, and a first writer goes in" \
  "T1||0 -|-" "$(so_fill)|$(rr_both T7 bionic:senior-implementor)"
rr_open T1:implementor
expect_eq "RR-3 AC-26.3 beside a writer, the machine full: a ready walk is offered, and the start and the wall let it in under a role that can write" \
  "T8||0 -|-" "$(so_fill)|$(rr_both T8 bionic:implementor)"
expect_eq "RR-3b …where a writer is refused by both" "1 room|room" "$(rr_both T7 bionic:senior-implementor)"
expect_eq "RR-4 a task that writes needs room under a role that only reads, too (start|wall)" "1 room|room" \
  "$(rr_both T7 bionic:researcher)"
ta_put "$PSR" '| T9 | 4 | verify | Check the change. It holds. | approval:plan | 30 | REQ-1 | lib/z.sh | — |'; seal_fixture "$PSR" "$SR_LOG"
expect_eq "RR-4b …and so does one whose kind only reads and whose files write a tracked path (start|wall)" "1 room|room" \
  "$(rr_both T9 bionic:implementor)"
export BIONIC_PROBE_BUSY_CORES=1.0
sed 's/^parallel-budget: .*/parallel-budget: writers=1 source=user/' "$PSR" > "$PSR.t" && mv "$PSR.t" "$PSR"; seal_fixture "$PSR" "$SR_LOG"
rr_open T1:implementor
expect_eq "RR-5 a person's limit of one writer, taken: a writer is refused by it, a walk is not" "cap|-" "$(so_call "$RSR" "$PSR" T7 bionic:senior-implementor)|$(so_call "$RSR" "$PSR" T8 bionic:implementor)"
rr_open T8:implementor
expect_eq "RR-5b …and an open walk takes none of it" "-" "$(so_call "$RSR" "$PSR" T7 bionic:senior-implementor)"
rr_open T8:implementor res-1:researcher
for l in T8 res-1; do swept_marker_write "$(roster_of "$RSR")" "$(iso_ago 30)" "$SID" "$l" "a$l" UNMET; done
poke "$RSR" tick
expect_eq "RR-6 what an agent may do is still asked by its role: a walk's agent that ended with nothing written owes it, a researcher does not" \
  "1|1" "$(outg -c "UNMET T8 .*contract is unmet$")|$(outg -c "UNMET res-1 .*its role writes nothing")"
jq -cn --arg s "$SID" --arg c "$RSR" --arg t "$TMPROOT/so-none.jsonl" '{session_id: $s, transcript_path: $t, cwd: $c, hook_event_name: "PreToolUse",
  tool_name: "SendMessage", tool_use_id: "toolu_rr", tool_input: {to: "T8", message: "Walk the second page too."}}' \
  | ( cd "$RSR" && CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/dispatch-preflight.sh" > /dev/null 2>&1 )
expect_eq "RR-6b …and a message to it is kept as its ruling" "1" "$(/usr/bin/grep '|ev=ruling|' "$SR_LOG" | /usr/bin/grep -c '|writer=T8|.*Walk the second page too')"
export BIONIC_PROBE_BUSY_CORES=3.0; rm -f "$BIONIC_GATE_DIR/cost/agents"
unbound

section "§START-BATCH: a task that starts takes a place in the batch, beside the versions that stand unproven, and has it back at a whole run's result (AC-28.5)"
# fails-when: the count reads the landed versions alone; a landed writer holds two places, or a reader one; the refusal
# names no batch; versions that owe no whole run hold places; the tick offers a task past the last place; a whole run's result gives no place back; `regression: end`
# or `no` counts places.
bound 300
sr_world start-batch; new_roster "$RSR"; so_landed 0.1
sb_set() { awk -v v="$1" -v b="$SB_BASE" 'NR == 1 { print; print "regression: " v; print "base-sha: " b; next } /^(regression|base-sha):/ { next } { print }' "$PSR" > "$PSR.t" && mv "$PSR.t" "$PSR"; seal_fixture "$PSR" "$SR_LOG"; }
SB_BASE="$(git -C "$RSR" rev-parse HEAD)"; mkdir -p "$RSR/tests"; printf 'exit 0\n' > "$RSR/tests/run.sh"
sb_version() { echo "$1" >> "$RSR/v.sh"; git -C "$RSR" add v.sh tests; git -C "$RSR" commit -qm "$1"; }
sb_version one; sb_set 3
add_row "$RSR" name=T1 row=T1 agent_id=at1 plan="$PSR"; add_row "$RSR" name=res-1 agent_id=ares1 subagent_type=bionic:researcher plan="$PSR"
expect_eq "SB-1 a batch of three, one version unproven, one writer and one reader open: one place is left, and a writer takes it (tick|start|wall)" \
  "T7||0 -|-" "$(so_fill)|$(so_start "$RSR" T7)|$(so_call "$RSR" "$PSR" T7 bionic:senior-implementor)"
sb_version two
expect_eq "SB-2 two versions and the writer open: three, so one more is refused by both, and the tick offers none" "1 batch|batch" \
  "$(so_start "$RSR" T7)|$(so_call "$RSR" "$PSR" T7 bionic:senior-implementor)"
expect_contains "SB-2b …naming the batch, what stands and which task holds a place" \
  "the batch's 3 places are taken: 2 versions stand unproven and these tasks are open: T1" "$(cat "$TMPROOT/so-out")"
expect_contains "SB-2c …the dispatch wall in the same words" "the batch's 3 places are taken: 2 versions stand unproven and these tasks are open: T1" "$(cat "$TMPROOT/so-said")"
expect_contains "SB-2d …and so does the tick, which offers no writer" "|the batch's 3 places are taken: 2 versions stand unproven and these tasks are open: T1" "$(so_fill)"
ta_put "$PSR" '| T8 | 4 | walk | Walk the change. It is seen to work. | approval:plan | 30 | REQ-1 | .bionic/docs/record/wave-01-fixture/T8.md | — |'; sb_set 3
expect_eq "SB-3 a task that only reads takes no place: the wall lets its agent in under a role that can write" "-" "$(so_call "$RSR" "$PSR" T8 bionic:implementor)"
expect_eq "SB-4 the task that holds the place is not refused by itself: its next agent is let in" "-" "$(so_call "$RSR" "$PSR" T1 bionic:implementor)"
SB_H="$(git -C "$RSR" rev-parse HEAD)"
printf 'run/v1|ev=follow|head=%s|result=red|at=2026-10-25T09:00:00Z\n' "$SB_H" >> "$SR_LOG"; seal_fixture "$PSR" "$SR_LOG"
expect_eq "SB-5 a whole run's result at that version, red, gives its places back: the writer starts" "0 -|-" \
  "$(so_start "$RSR" T7)|$(so_call "$RSR" "$PSR" T7 bionic:senior-implementor)"
sb_version three; sb_version four
expect_eq "SB-6 …until the count is reached again" "1 batch" "$(so_start "$RSR" T7)"
bash -c '. "$1/roster.sh" && roster_mark_landed "$2" T1 "$3" 2026-10-25T10:00:00Z' _ "$SP_SCR/lib" "$(roster_of "$RSR")" "$SB_H"
expect_eq "SB-7 T1's landing on its roster: its version holds the place and the writer no second one" "0 -" "$(so_start "$RSR" T7)"
add_row "$RSR" name=T4 row=T4 agent_id=at4 plan="$PSR"
expect_eq "SB-7b …and a writer in its stead takes the last" "1 batch" "$(so_start "$RSR" T7)"
git -C "$RSR" rm -q tests/run.sh; sb_version five; sb_set 4
expect_eq "SB-9 the count reached and no whole run owed, the version holding no command to run: its versions take no place, since no result would give one back" \
  "0 -" "$(so_start "$RSR" T7)"
sb_set end; SB_END="$(so_start "$RSR" T7)"; sb_set no
expect_eq "SB-8 set to end, or to no, there is no count and no place: the same writer starts (end|no)" "0 -|0 -" "$SB_END|$(so_start "$RSR" T7)"
rm -f "$BIONIC_GATE_DIR/cost/agents"
unbound

section "§START-ASKS-ALL: start is refused on every ground the dispatch wall has, in the wall's words, and for the limit on writers before anything is made"
# fails-when: the wall has a ground neither a case nor a reason here names; start prints a call the wall refuses, in other
# words or none; the limit on writers is asked after a tree stands; the wall's judgment alone writes, or answers another way.
# One ground a line: its key, the wall's words for it, and start's own where start refuses it by its own check first.
SA_CASES="deadline	the wall ran out of time
attest-failed	the environment check ran and did not pass
watch-never	this session was never watched
watch-stopped	the watch stopped without a word
reviewer-retired	bionic:reviewer is retired
unapproved	the plan this writer builds is unapproved	waits on approval:plan
unbound	this session is bound to no run	no bound open run
approval-waits	waits for approval:web	waits on approval:web
worktree	this dispatch came from a worktree
whole-run	a whole run is due
start-batch	the batch's 2 places are taken
start-room	no room for one more writer
budget	the run's writer budget
in-flight	that name is in flight
live-writer	row T7 has a live writer T7-r2
roster-link	the roster path is a symbolic link
roster-unwritable	the roster cannot be written
deliverable-outside	the deliverable is outside this repository
no-deliverable	this brief names no deliverable
duration	duration cannot be read
files-unread	is no path
brief-slot	the brief file has a slot left
no-reuse	names no search for reuse"
# What no call of start's can meet, with the reason.
SA_NEVER="nested-writer	start's call is the main thread's, and carries no agent id
name-ambiguous	start takes one row and writes its Row: line
row-unknown	start stops first at a row the plan does not hold
row-mismatch	start writes the Row: line of the row it was given
proto-row	start's brief has no Kind: line, so its call is no prototype's
proto-tree	start's brief has no Kind: line, so its call is no prototype's
proto-path	start's brief has no Kind: line, so its call is no prototype's
plan-unreadable	start reads the plan first and stops there
facts-unread	start reads the run's facts first and stops there
waits-unread	start reads the row's waits first and stops there
approval-unread	start reads the row's waits first and stops there
fill-missing	a library gone from the install stops start itself
attest-none	a script gone from the install; the ground beside it, attest-failed, has a case
row-unbuilt	the launch's own line failed to build, a fault in the wall
brief-unreadable	start wrote the brief in the same act
brief-unnamed	start's call names its brief
brief-outside	start writes its brief in the run's own record
brief-absent	start wrote the brief in the same act
brief-unrendered	start rendered the brief in the same act
brief-unsummed	start rendered the brief in the same act
brief-unsummable	start rendered the brief in the same act
brief-edited	start rendered the brief in the same act
brief-other-name	start rendered the brief for the name in its call
brief-other-row	start rendered the brief for the row in its call"
sa_grounds() {  # <the wall> -> each ground it refuses on, read from its own calls and from the words it builds a ground of
  { /usr/bin/grep -oE 'dispatch_(finding|refuse (deny|exit2)) [a-z][a-z-]*' "$1" | awk '{ print $NF }'
    /usr/bin/grep -oE '_bf_key=brief-[a-z-]+' "$1" | cut -d= -f2
    sed -n 's/^ *\([a-z|]*\)) _bf_key="brief-\$DP_BRIEF_STATE".*/\1/p' "$1" | tr '|' '\n' | sed 's/^/brief-/'
    /usr/bin/grep -oE 'FILL_WHY=[a-z]+' "$SP_SCR/lib/fill.sh" | sed 's/.*=/start-/'; } | LC_ALL=C sort -u
}
SA_WALL="$BIONIC_HOOKS_DIR/dispatch-preflight.sh"
expect_eq "SA-1 AC-25.2 every ground the wall refuses on has a case here or the reason start cannot meet it, and no line here names another" \
  "$(sa_grounds "$SA_WALL")" "$(printf '%s\n%s\n' "$SA_CASES" "$SA_NEVER" | cut -f1 | LC_ALL=C sort)"
expect_eq "SA-1b …and the two grounds the wall names by a word it builds are the two read above" \
  "\"\$_bf_key\" \"start-\$FILL_WHY\"" "$(/usr/bin/grep -oE 'dispatch_finding "[^ ]*"' "$SA_WALL" | cut -d' ' -f2 | LC_ALL=C sort | paste -sd' ' -)"

bound 300
sr_world asks; new_roster "$RSR"; so_landed 2
SA_JQ="$TMPROOT/sa-jq"; mkdir -p "$SA_JQ"  # a jq that is late once, at the wall's read of the call
printf '#!/bin/sh\ncase "$*" in *".tool_use_id]"*) sleep 4 ;; esac\nexec "%s" "$@"\n' "$(command -v jq)" > "$SA_JQ/jq"; chmod +x "$SA_JQ/jq"
sa_row() { ta_put "$PSR" "| T7 | 4 | build | Start the row. One verb starts it. · complexity: complex | ${4:-—} | $3 | REQ-1 | $1 | $2 |"; seal_fixture "$PSR" "$SR_LOG"; }  # <files> <artifact> <size> [<deps>]
sa_approved() { bash -c '. "$1/owed.sh" && owed_approved_keep "$2"' _ "$SP_SCR/lib" "$PSR"; }
sa_keep() { rm -rf "$TMPROOT/$1"; cp -Rp "$RSR" "$TMPROOT/$1"; }
sa_back() { rm -rf "$BIONIC_GATE_DIR/places"; chmod -R u+w "$RSR/.bionic"; rm -rf "$RSR"; cp -Rp "$TMPROOT/$1" "$RSR"; SA_ARGS=(T7); SA_AT="$RSR"; SA_ENV=(SA=1); }
sa_first() { case "$1" in budget|whole-run|start-*) ;; *) return 1 ;; esac; }  # <ground> -> 0 when start asks it before it makes anything
sa_set() {  # <ground> -> the world where that ground alone stands, SA_ARGS, SA_AT and SA_ENV: what start is given, where, under what
  local t="$RSR/.bionic/tmp" art=record/wave-01-fixture/T7.md
  sa_back sa-born; case "$1" in no-reuse|worktree) sa_back sa-new ;; *) ! sa_first "$1" || sa_back sa-new ;; esac
  case "$1" in
    deadline) SA_ENV=(BIONIC_DEADLINE_S=1 PATH="$SA_JQ:$PATH") ;;
    attest-failed) rm -f "$t/preflight-$SID.state"; mkdir "$t/preflight-$SID.state" ;;
    watch-never) rm "$t/watch-$SID.state" ;;
    watch-stopped) printf 'state=watching\npid=99999999\n' > "$t/watch-$SID.state" ;;
    reviewer-retired) SA_ARGS=(T7 --role bionic:reviewer) ;;
    unapproved) /usr/bin/grep -v 'key=step3' "$SR_LOG" > "$SR_LOG.n"; mv "$SR_LOG.n" "$SR_LOG"; seal_fixture "$PSR" "$SR_LOG" ;;
    unbound) engage "$RSR" ;;
    approval-waits) sa_row lib/s.sh "$art" 30 approval:web ;;
    worktree) sa_row .bionic/docs/specs/s.md "$art" 30; SA_AT="$RSR/.worktrees/by"; git -C "$RSR" worktree add -q -b by "$SA_AT" ;;
    whole-run|start-batch) SB_BASE="$(git -C "$RSR" rev-parse HEAD)"; mkdir -p "$RSR/tests"; printf 'exit 0\n' > "$RSR/tests/run.sh"; sb_version one
      if [ "$1" = whole-run ]; then sb_set 1; else sb_set 2; add_row "$RSR" name=T1 row=T1 agent_id=at1 plan="$PSR"; fi ;;
    start-room) SA_ENV=(BIONIC_PROBE_BUSY_CORES=5.0); add_row "$RSR" name=T1 row=T1 agent_id=at1 plan="$PSR" ;;
    budget) sed 's/^parallel-budget: .*/parallel-budget: writers=1 source=user/' "$PSR" > "$PSR.t"; mv "$PSR.t" "$PSR"; seal_fixture "$PSR" "$SR_LOG"
      add_row "$RSR" name=T1 row=T1 agent_id=at1 plan="$PSR" ;;
    in-flight) add_row "$RSR" name=T7-r2 row=T7 agent_id=a7 plan="$PSR"; SA_ARGS=(T7 T7-r2) ;;
    live-writer) add_row "$RSR" name=T7-r2 row=T7 agent_id=a7 plan="$PSR" ;;
    roster-link) rm "$(roster_of "$RSR")"; ln -s "$TMPROOT/sa-elsewhere" "$(roster_of "$RSR")" ;;
    roster-unwritable) chmod 400 "$(roster_of "$RSR")" ;;
    deliverable-outside) sa_row lib/s.sh ../../../out.md 30 ;;
    no-deliverable) sa_row lib/s.sh — 30 ;;
    duration|brief-slot) sa_row lib/s.sh "$art" soon ;;
    files-unread) sa_row 'lib/s.sh, the whole lib' "$art" 30 ;;
    # An older version approved the row with no such line, so its birth is not refused for it.
    no-reuse) sed '/^reuse: /d' "$PSR" > "$PSR.t"; mv "$PSR.t" "$PSR"; seal_fixture "$PSR" "$SR_LOG"; sa_approved ;;
  esac
}
sa_start() { OUT="$( cd "$SA_AT" && env CLAUDE_CODE_SESSION_ID="$SID" "${SA_ENV[@]}" bash "$POKER" start "${SA_ARGS[@]}" 2>&1 )"; RC=$?; }
sa_call() {  # -> the launch start would print for that world, as the host hands it to the wall
  local n="${SA_ARGS[1]:-T7}" r=bionic:senior-implementor; case "$n" in --role) n=T7; r="${SA_ARGS[2]}" ;; esac
  jq -cn --arg s "$SID" --arg c "$SA_AT" --arg n "$n" --arg r "$r" --arg t "$TMPROOT/so-none.jsonl" --arg b ".bionic/docs/record/wave-01-fixture/briefs/$n.md" \
    '{session_id: $s, transcript_path: $t, cwd: $c, hook_event_name: "PreToolUse", tool_name: "Agent", tool_use_id: "toolu_sa",
      tool_input: {name: $n, subagent_type: $r, description: "the row", prompt: ($b + "\nRead the brief first."), run_in_background: true}}'
}
sa_wall() { sa_call | ( cd "$SA_AT" && env CLAUDE_CODE_SESSION_ID="$SID" BIONIC_WALL_VERBOSE=1 "${SA_ENV[@]}" bash "$SA_WALL" "$@" 2> "$TMPROOT/sa-err" ); }  # [--judge] -> its stdout
sa_reason() { jq -r '.hookSpecificOutput.permissionDecisionReason // empty' 2>/dev/null; }
sa_keep sa-new; sa_back sa-new; sa_start
expect_eq "SA-2 precondition: with nothing in the way start (exit 0) prints the call, and the wall admits it" "0|1|" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'start — dispatch: {')|$(sa_wall | sa_reason)"
sa_back sa-new; sa_start; sa_keep sa-born
while IFS=$'\t' read -r sa_g sa_w sa_s; do
  sa_set "$sa_g"; sa_n="$(so_made "$RSR" T7)"; sa_start; SA_GOT="$RC"
  case "$OUT" in *"${sa_s:-$sa_w}"*) SA_GOT="$SA_GOT said" ;; *) printf '%s\n' "$OUT" | tail -12 | sed 's/^/    start: /' ;; esac
  case "$OUT" in *'start — dispatch: {'*) SA_GOT="$SA_GOT called" ;; esac
  ! sa_first "$sa_g" || SA_GOT="$SA_GOT, made $(( $(so_made "$RSR" T7) - sa_n ))"
  SA_SAID="$(sa_wall; cat "$TMPROOT/sa-err")"
  case "$SA_SAID" in *"$sa_w"*) SA_GOT="$SA_GOT; the wall too" ;; *) printf '%s\n' "$SA_SAID" | cut -c1-600 | sed 's/^/    wall: /' ;; esac
  sa_n="1 said; the wall too"; ! sa_first "$sa_g" || sa_n="1 said, made 0; the wall too"
  expect_eq "SA-3 AC-25.2 $sa_g: start is refused in the wall's words, with no call printed" "$sa_n" "$SA_GOT"
done <<< "$SA_CASES"

sa_set watch-stopped; sa_start; sa_wall > "$TMPROOT/sa-out"
expect_eq "SA-4 what start prints of the refusal is the wall's whole answer, and it says what stands" "$(sa_reason < "$TMPROOT/sa-out")|1"   "$(printf '%s
' "$OUT" | sed '1,/^poker: REFUSED — /d; /^run: /d')|$(printf '%s
' "$OUT" | /usr/bin/grep -c 'its birth, its brief and any tree stand')"
# A machine that is full and a limit that is reached are two grounds, each said, as is each agent that holds a place.
sa_set budget; SA_ENV=(BIONIC_PROBE_BUSY_CORES=5.0); sa_start
expect_eq "SA-5 the limit reached on a full machine: start says both, names who holds the place and its row, and makes nothing (rc|room|limit|holder|made)"   "1|1|1|1|0" "$RC|$(printf '%s
' "$OUT" | /usr/bin/grep -c 'no room for one more writer')|$(printf '%s
' "$OUT" | /usr/bin/grep -c "the run's writer budget")|$(printf '%s
' "$OUT" | /usr/bin/grep -c 'T1 .*T1')|$(so_made "$RSR" T7)"

# The judgment alone. Each world makes the wall write all it can: no attestation, no roster, a dead session's two beside them.
# The step kept beside the log (lib/keys.sh) is left out: whoever reads the log first writes it.
sa_files() { ( cd "$RSR" && find . "$BIONIC_GATE_DIR" ! -name '*.keys' -print -type f -exec cksum {} + ) 2>&1 | LC_ALL=C sort; }
sa_judged() {  # -> <the judgment's rc>|<moved or same>|<the answers' likeness>|<the wall itself: moved or same>
  local was said rc now real
  was="$(sa_files)"; said="$(sa_wall --judge)"; rc=$?; [ "$rc" = 0 ] || said=""; said="$said$(cat "$TMPROOT/sa-err")"; now="$(sa_files)"
  [ "$was" = "$now" ] && now=same || { diff <(printf '%s
' "$was") <(printf '%s
' "$now") >&2; now=moved; }
  real="$(sa_wall | sa_reason | sed '/^Asked the person (/d')"  # the wall says what it asked; the judgment asks nothing
  [ "$said" = "$real" ] && real=alike || { printf '%s
---
%s
' "$said" "$real" >&2; real=apart; }
  printf '%s|%s|%s|%s' "$rc" "$now" "$real" "$([ "$was" = "$(sa_files)" ] && echo same || echo moved)"
}
sa_bare() {
  local t="$RSR/.bionic/tmp" dead=00000000-0000-4000-8000-00000000dead.state
  rm -f "$t"/preflight-* "$(roster_of "$RSR")"; roster_header > "$t/roster-$dead"; echo old > "$t/preflight-$dead"
}
sa_set plain; sa_bare
expect_eq "SA-6 a launch the wall admits: the judgment passes it (exit 0), prints nothing and changes no file, where the wall itself does" "0|same|alike|moved" "$(sa_judged)"
sa_set approval-waits; sa_bare; printf 'state=watching
pid=99999999
start=1
' > "$RSR/.bionic/tmp/watch-$SID.state"
expect_eq "SA-7 one it refuses, on an approval the wall asks the person for and a watch it mends: the judgment refuses it (exit 2) in the same words and changes no file"   "2|same|alike|moved" "$(sa_judged)"
sa_set live-writer
sa_message() { sa_call | jq -c '.tool_name = "SendMessage" | .tool_input = {to: "T7-r2", message: "Take the other road."}' | ( cd "$RSR" && CLAUDE_CODE_SESSION_ID="$SID" bash "$SA_WALL" "$@" >/dev/null 2>&1 ); /usr/bin/grep -c 'Take the other road' "$SR_LOG"; }
expect_eq "SA-8 a message to an open writer is no launch: the judgment records no ruling of it, and the wall one" "0|1" "$(sa_message --judge)|$(sa_message)"
unbound

section "§PLACE-HELD: a started task holds its place until its agent begins: no second start shares it, its dispatch is asked for no room, and a start nobody dispatched is named (AC-25.1)"
# fails-when: gate_place judges and does not write the place; the wall asks a holder for room, keeps the place of a launch it
# refuses, or gives back the start's; the judgment takes one; a place outlives the first run, the landing, the row, the task or
# the session, or ends by its age; one agent counts twice; the limit or the batch counts no place; the tick names none.
bound 300
sr_world held; new_roster "$RSR"; so_landed 2; export BIONIC_PROBE_BUSY_CORES=2.0
for l in T8 T9 T10; do
  ta_put "$PSR" "| $l | 4 | build | Start the row. One verb starts it. · complexity: complex | — | 30 | REQ-1 | lib/$l.sh | record/wave-01-fixture/$l.md |"; plan_fixture_reuse "$PSR" "$l"
done
seal_fixture "$PSR" "$SR_LOG"
ph_held() { ls "$BIONIC_GATE_DIR/places" 2>/dev/null | sed 's/.*://' | sort | paste -sd' ' -; }  # -> the agents that hold a place
ph_wall() { pl_keep; so_call "$RSR" "$PSR" "$1" bionic:senior-implementor; }
ph_launch() {  # <row> [<name>] -> refused or in; a launch let in stays on the roster and holds what it took
  SA_ARGS=("$1" "${2:-$1}"); SA_AT="$RSR"; SA_ENV=(PH=1)
  case "$(sa_wall; cat "$TMPROOT/sa-err")" in *'dispatch refused'*) printf refused ;; *) printf in ;; esac
}
ph_acts() { rm -f "$TMPROOT/ph-owed"; forget_digest "$RSR"; ( cd "$RSR" && CLAUDE_CODE_SESSION_ID="$SID" BIONIC_WATCH_OWED="$TMPROOT/ph-owed" bash "$POKER" tick ) > "$TMPROOT/ph-tick" 2>&1; cut -f1-3 "$TMPROOT/ph-owed" 2>/dev/null | /usr/bin/grep '^UNDISPATCHED'; }
ph_lib() { ( cd "$RSR" && CLAUDE_CODE_SESSION_ID="${PH_SID:-$SID}" bash -c '. "$1/gate.sh" && . "$1/fill.sh" || exit 9; shift; "$@"' _ "$SP_SCR/lib" "$@" ); }
ph_new() { rm -rf "$BIONIC_GATE_DIR/places"; new_roster "$RSR"; }
expect_eq "PH-1 AC-25.1 room for one, nobody at work: of two starts the first is let in and holds its place, and the second is refused for room and makes nothing" \
  "0 -|1 room|T7" "$(ph_start "$RSR" T7)|$(ph_start "$RSR" T8)|$(ph_held)"
expect_contains "PH-1b …told that the first is started and not dispatched" "at work: T7 (started, not dispatched)" "$(cat "$TMPROOT/so-out")"
expect_eq "PH-2 the tick names the started task as an act owed, once, with its two ways out" \
  "UNDISPATCHED	T7	dispatch it (session-poker.sh start T7 T7 prints the call), or drop the task (task-add T7 --drop --why '<why>')" "$(ph_acts)"
expect_eq "PH-2b …and its FILL line offers that task, whose room is held, and no other" "T7" "$(sed -n 's/^poker: FILL \(T.*\)/\1/p' "$TMPROOT/ph-tick")"
export BIONIC_PROBE_BUSY_CORES=6.0
expect_eq "PH-3 AC-25.1 the machine made busy since: the first's dispatch is let through, a task with no place is refused, and a second start of the first is let in" \
  "-|room|0 -" "$(ph_wall T7)|$(ph_wall T8)|$(ph_start "$RSR" T7)"
expect_eq "PH-3b …under another name too, and the place goes with the task" "0|T7-r2" "$(poke "$RSR" start T7 T7-r2; echo "$RC")|$(ph_held)"
poke "$RSR" start T7 T7
expect_eq "PH-4 the launch let in keeps the place, and the tick, which named the start, names it no more" "in|T7|" "$(ph_launch T7)|$(ph_held)|$(ph_acts)"
export BIONIC_PROBE_BUSY_CORES=1.0; forget_digest "$RSR"; poke "$RSR" tick
expect_contains "PH-5 an agent on the roster that holds a place is promised once" "busy=1.0 promised=2 " "$(s47_lines gate)"

# Each end, on a place its agent was dispatched to or not; beside each, the place of another task, which stands.
ph_two() { ph_new; ph_lib gate_place "$SID" T7 T7 "$PSR" "${1:-2020-01-01T00:00:00Z}" 0 = > /dev/null; ph_lib gate_place "$SID" T8 T8 "$PSR" 2020-01-01T00:00:00Z 0 = > /dev/null; ph_held; }
export BIONIC_PROBE_BUSY_CORES=0.0
expect_eq "PH-6 two places, years old: neither has ended by its age, at the tick or at a start" "T7 T8|T7 T8|T7 T8" "$(ph_two)|$(ph_acts > /dev/null; ph_held)|$(ph_start "$RSR" T7 > /dev/null; ph_held)"
expect_eq "PH-6a the agent's first run let in ends its place" "T8" \
  "$(PH_ID="$(BIONIC_GATE_AGENT=T7 ph_lib gate_ask work a.test.sh --within 5 2>/dev/null)"; ph_held; BIONIC_GATE_AGENT=T7 ph_lib gate_end "$PH_ID" 0 > /dev/null 2>&1)"
rm -rf "$BIONIC_GATE_DIR/requests"; ph_two > /dev/null; ph_lib gate_landed "$PSR" "$SID:T7" 2020-01-01T00:00:00Z
expect_eq "PH-6b …its landing" "T8" "$(ph_held)"
ph_two "$(iso_ago 60)" > /dev/null; add_row "$RSR" name=T7 row=T7 agent_id=at7 plan="$PSR" launched_at="$(iso_ago 50)"
ph_acts > /dev/null; PH_OPEN="$(ph_held)"
printf 'sweeper-ledger/v1|event=ack|name=T7|at=%s\n' "$(iso_ago 5)" >> "$RSR/.bionic/tmp/sweeper-$SID.state"; ph_acts > /dev/null
expect_eq "PH-6c …its row's close, where it stood while the row was open" "T7 T8|T8" "$PH_OPEN|$(ph_held)"
rm -f "$RSR/.bionic/tmp/sweeper-$SID.state"; ph_two "$(iso_ago 60)" > /dev/null; poke "$RSR" task-add T8 --drop --why 'not needed'
expect_eq "PH-6d …its task's drop (rc|held)" "0|T7" "$RC|$(ph_held)"
mv "$BIONIC_GATE_DIR/places/$SID:T7" "$BIONIC_GATE_DIR/places/00000000-0000-4000-8000-00000000dead:T7"; ph_lib gate_place "$SID" T9 T9 "$PSR" 2020-01-01T00:00:00Z 0 = > /dev/null
expect_eq "PH-6e …and its session's death" "T9" "$(ph_held)"

ph_new; export BIONIC_PROBE_BUSY_CORES=1.0; add_row "$RSR" name=T1 row=T1 agent_id=at1 plan="$PSR"; sa_keep ph-one
sa_judge() { SA_ARGS=("$1" "$1"); SA_AT="$RSR"; SA_ENV=(PH=1); sa_wall --judge > /dev/null; echo "$?"; }
poke "$RSR" start T7; rm -rf "$BIONIC_GATE_DIR/places"
expect_eq "PH-7 a dispatch with no start before it: the judgment admits it and takes no place, and the launch takes its own" "0||in|T7" \
  "$(sa_judge T7)|$(ph_held)|$(ph_launch T7)|$(ph_held)"
ph_new; rm -f "$RSR/.bionic/docs/record/wave-01-fixture/briefs/T7.md"
expect_eq "PH-7b …one the wall refuses on another ground gives back the place it took" "refused|" "$(ph_launch T7)|$(ph_held)"
poke "$RSR" start T7 T7; rm -f "$RSR/.bionic/docs/record/wave-01-fixture/briefs/T7.md"
expect_eq "PH-7c …and leaves the one its start took, as the judgment does" "T7|refused|T7|2|T7" "$(ph_held)|$(ph_launch T7)|$(ph_held)|$(sa_judge T7)|$(ph_held)"
ph_new; mv "$RSR/.bionic/docs/record/wave-01-fixture/briefs" "$TMPROOT/ph-briefs"; : > "$RSR/.bionic/docs/record/wave-01-fixture/briefs"
expect_eq "PH-8 a start its brief stops gives its place back" "1|" "$(poke "$RSR" start T9; [ "$RC" = 0 ] || echo 1)|$(ph_held)"
rm "$RSR/.bionic/docs/record/wave-01-fixture/briefs"; mv "$TMPROOT/ph-briefs" "$RSR/.bionic/docs/record/wave-01-fixture/briefs"
mv "$RSR/.bionic/tmp/watch-$SID.state" "$TMPROOT/ph-watch"; poke "$RSR" start T9; PH_OPEN="$RC|$(ph_held)"
mv "$TMPROOT/ph-watch" "$RSR/.bionic/tmp/watch-$SID.state"; export BIONIC_PROBE_BUSY_CORES=6.0
expect_eq "PH-8b …one the wall's judgment stops keeps it, and starts again on a machine since filled" "1|T9|0 -" "$PH_OPEN|$(ph_start "$RSR" T9)"

# Two scenes met in use: tasks started in one pass, then dispatched; and a task offered beside two agents whose tests then fill the machine.
ph_new; export BIONIC_PROBE_BUSY_CORES=1.0; PH_L=""
for l in T7 T9 T10; do PH_L="$PH_L$l $(ph_start "$RSR" "$l") "; done
expect_eq "PH-9 three tasks started in one pass, with room for two: as many are let in as can be dispatched" "T7 0 - T9 0 - T10 1 room " "$PH_L"
export BIONIC_PROBE_BUSY_CORES=8.0
expect_eq "PH-9b …and each let in is dispatched, on a machine full since" "in in T7 T9" "$(ph_launch T7) $(ph_launch T9) $(ph_held)"
ph_new; add_row "$RSR" name=T1 row=T1 agent_id=at1 plan="$PSR"
ph_wide() { sed 's/^parallel-budget: .*/parallel-budget: writers='"$1"' source=user/' "$PSR" > "$PSR.t" && mv "$PSR.t" "$PSR"; seal_fixture "$PSR" "$SR_LOG"; }
export BIONIC_PROBE_BUSY_CORES=0.0; ph_wide 2; PH_L="$(ph_start "$RSR" T7)"; poke "$RSR" start T9
expect_eq "PH-10 a limit of two writers, one at work and one started: a third start is refused by it, naming the started one, whose own dispatch is let in" "0 -|1|1|in" \
  "$PH_L|$RC|$(outg -c 'open: T7 (row T7, started, not dispatched)')|$(ph_launch T7)"
ph_new; ph_wide 9; SB_BASE="$(git -C "$RSR" rev-parse HEAD)"; mkdir -p "$RSR/tests"; printf 'exit 0\n' > "$RSR/tests/run.sh"; sb_version one; sb_set 2
expect_eq "PH-10b a batch with one place left, and a started task in it: the next start is refused by the batch" "0 -|1 batch" "$(ph_start "$RSR" T7)|$(ph_start "$RSR" T9)"
sb_set no; ph_new
# Their files are documents here, since a walk waits on each open task that writes a tracked path.
for l in T1 T7 T8 T9 T10; do ta_put "$PSR" "| $l | 4 | build | Start the row. It lands. · complexity: complex | — | 30 | REQ-1 | .bionic/docs/specs/$l.md | record/wave-01-fixture/$l.md |"; done
ta_put "$PSR" '| T11 | 4 | walk | Walk the change. It is seen to work. | approval:plan | 30 | REQ-1 | .bionic/docs/record/wave-01-fixture/T11.md | .bionic/docs/record/wave-01-fixture/T11.md |'; seal_fixture "$PSR" "$SR_LOG"
expect_eq "PH-11 a task that takes no room takes no place, where a writer takes one" "0 -||0 -|T7" "$(ph_start "$RSR" T11 bionic:implementor)|$(ph_held)|$(ph_start "$RSR" T7)|$(ph_held)"
rm -rf "$BIONIC_GATE_DIR/places" "$BIONIC_GATE_DIR/cost/agents"; export BIONIC_PROBE_BUSY_CORES=3.0
unbound

section "§ENDED-NO-ROOM: an agent that has ended holds no room: a start typed in the turn its end woke is let in, and the refusal names it apart; back at work it counts again (AC-28.2)"
# fails-when: a background agent's own stop leaves no mark, or only its first, or none where it declares nothing; the room or a
# place counts a writer that has ended, or not one sent back; the refusal names it as at work, or not at all; the tick, the wall
# or the start tells another tale; the limit or the batch gives up an ended task's place.
bound 300
sr_world ended; new_roster "$RSR"; so_landed 2; export BIONIC_PROBE_BUSY_CORES=2.0 BIONIC_GATE_DIR="$TMPROOT/gate-ended"
mkdir -p "$BIONIC_GATE_DIR/requests"; so_landed 2
for l in T8 T9; do
  ta_put "$PSR" "| $l | 4 | build | Start the row. One verb starts it. · complexity: complex | — | 30 | REQ-1 | lib/$l.sh | record/wave-01-fixture/$l.md |"; plan_fixture_reuse "$PSR" "$l"
done
seal_fixture "$PSR" "$SR_LOG"
en_row() { local n="$1"; shift; add_row "$RSR" status=identified name="$n" row="$n" agent_id="a$n" plan="$PSR" launched_at="$(iso_ago 600)" "$@"; }  # <task> [<key=value>...]
en_hook() {  # <event> <task> <hook> -> the host's own event of that agent, through the shipped hook
  jq -cn --arg s "$SID" --arg c "$RSR" --arg a "a$2" --arg e "$1" '{session_id: $s, transcript_path: "/nowhere.jsonl", cwd: $c, hook_event_name: $e, agent_id: $a,
    agent_type: "bionic:implementor", stop_hook_active: false} + (if $e == "Stop" then {background_tasks: []} else {} end) | if $e == "Stop" then del(.agent_id) else . end' | ( cd "$RSR" && CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/$3" > /dev/null 2>&1 )
}
en_ends() { en_hook SubagentStop "$1" stop.sh; }; en_back() { en_hook SubagentStart "$1" execution-recorder.sh; }
en_ran() {  # <task>: its first test let in two minutes ago and ended, so nothing is owed it
  local at=$(( $(date +%s) - 120 ))
  printf 'key=k\nkind=work\nwho=%s:%s\ntree=%s\nasked=%s\nholder=1:1\nadmitted=%s\npromise=0:1:60\nended=%s\nrc=0\n' "$SID" "$1" "$RSR" "$at" "$at" "$((at + 60))" > "$BIONIC_GATE_DIR/requests/1"
}
en_all() { printf '%s|%s|%s' "$(so_fill)" "$(so_start "$RSR" T7)" "$(so_call "$RSR" "$PSR" T7 bionic:senior-implementor)"; }  # the tick, the start, the wall
EN_NO="|the gate gives no room (its line above); 2 writer row(s) wait.|1 room|room"
en_row T8 deliverable=never.md; en_ran T8; en_row T1 deliverable=never.md
expect_eq "EN-1 room for one writer, T8 past its first test and T1 at work with none run: T1 is promised that room, and all three refuse (tick|start|wall)" "$EN_NO" "$(en_all)"
en_ends T1
expect_eq "EN-2 T1's turn ends, and the orchestrator's goes on: T1 is promised nothing, and all three let the writer in" "T7-r2||0 -|-" "$(en_all)"
export BIONIC_PROBE_BUSY_CORES=4.0; so_start "$RSR" T7 > /dev/null
expect_contains "EN-3 the machine full: the refusal names T8 as at work, and T1 apart" "; at work: T8; ended, holding no room: T1. Row T7" "$(cat "$TMPROOT/so-out")"
so_call "$RSR" "$PSR" T7 bionic:senior-implementor > /dev/null
expect_contains "EN-3b …the wall in the same words" "; at work: T8; ended, holding no room: T1" "$(cat "$TMPROOT/so-said")"
export BIONIC_PROBE_BUSY_CORES=2.0; en_back T1
expect_eq "EN-4 T1 is sent back to work: it is promised its room again" "$EN_NO" "$(en_all)"
expect_contains "EN-4b …and named as at work" "at work: T8, T1. Row T7" "$(cat "$TMPROOT/so-out")"
en_ends T1
expect_eq "EN-5 …and it ends a second time: nothing" "T7-r2||0 -|-" "$(en_all)"
new_roster "$RSR"; en_row T8 deliverable=never.md; en_row T1
EN_L="$(so_start "$RSR" T7)"; en_ends T1
expect_eq "EN-6 an agent that declares no deliverable, at work and ended" "1 room|0 -" "$EN_L|$(so_start "$RSR" T7)"

# A place T1's start took and its agent, dispatched to it, never used.
new_roster "$RSR"; en_row T8 deliverable=never.md
bash -c '. "$1/gate.sh"; gate_place "$2" T1 T1 "$3" "$4" 0 =' _ "$SP_SCR/lib" "$SID" "$PSR" "$(iso_ago 700)" > /dev/null; en_row T1 deliverable=never.md
EN_L="$(so_start "$RSR" T7)|$(ls "$BIONIC_GATE_DIR/places")"; en_ends T1
expect_eq "EN-7 T1 holds its start's place, ran no test and ends: its place ends with it, and the writer goes in" "1 room|$SID:T1|0 -|$SID:T7" \
  "$EN_L|$(ph_start "$RSR" T7)|$(ls "$BIONIC_GATE_DIR/places")"
rm -rf "$BIONIC_GATE_DIR/places"

# With only ended writers open nobody is at work, so a first writer starts on any machine.
new_roster "$RSR"; en_row T1 deliverable=never.md; export BIONIC_PROBE_BUSY_CORES=8.0; EN_L="$(en_all)"; en_ends T1
expect_eq "EN-8 T1 alone, the machine full: at work it keeps a writer out, ended it does not, and the tick offers what the start lets in" \
  "|the gate gives no room (its line above); 3 writer row(s) wait.|1 room|room / T7-r2||0 -|-" "$EN_L / $(en_all)"
export BIONIC_PROBE_BUSY_CORES=0.0; cp "$PSR" "$TMPROOT/en-plan"
sed 's/^parallel-budget: .*/parallel-budget: writers=1 source=user/' "$PSR" > "$PSR.t" && mv "$PSR.t" "$PSR"; seal_fixture "$PSR" "$SR_LOG"
EN_L="$(so_call "$RSR" "$PSR" T7 bionic:senior-implementor)"; cp "$TMPROOT/en-plan" "$PSR"
SB_BASE="$(git -C "$RSR" rev-parse HEAD)"; mkdir -p "$RSR/tests"; printf 'exit 0\n' > "$RSR/tests/run.sh"; sb_version one; sb_set 2
expect_eq "EN-9 T1 ended and not landed: its task still counts for a limit of one writer, and for the batch's last place" "cap|1 batch" "$EN_L|$(so_start "$RSR" T7)"
sb_set no
# An agent that rests between two turns, its notes fresh and its work not yet written, is news to nobody.
EN_TR="$CLAUDE_CONFIG_DIR/projects/ended/$SID.jsonl"; plant_answer "$EN_TR" fresh T1
en_acts() { rm -f "$TMPROOT/en-owed"; forget_digest "$RSR"; ( cd "$RSR" && CLAUDE_CODE_SESSION_ID="$SID" BIONIC_WATCH_OWED="$TMPROOT/en-owed" bash "$POKER" tick ) > "$TMPROOT/en-tick" 2>&1; cut -f1,2 "$TMPROOT/en-owed" | /usr/bin/grep -E '^(UNMET|GONE.?|OVERDUE)' | tr '\t\n' ' ;'; }
en_rest() {  # <seconds since its notes changed> -> the acts owed of T1 as it ends, and once the orchestrator's turn ends
  new_roster "$RSR"; echo note > "$RSR/T1.notes"; backdate "$RSR/T1.notes" "$1"; en_row T1 deliverable=never.md progress=T1.notes cadence='5 minutes'
  en_ends T1; printf '%s|' "$(en_acts)"; en_hook Stop T1 stop.sh; en_acts
}
expect_eq "EN-10 its end raises no UNMET, no GONE and no OVERDUE, at its stop or at the orchestrator's; with its notes long still, the second stop owes UNMET (fresh / still)" \
  "| / |UNMET T1;" "$(en_rest 10) / $(en_rest 900)"
rm -rf "${EN_TR%/*}"
export BIONIC_GATE_DIR="$SP_GATE_DIR" BIONIC_PROBE_BUSY_CORES=3.0; rm -f "$BIONIC_GATE_DIR/cost/agents"
unbound

section "§GREW: the tick's line for a grown plan names the entry the new row owes, at the end of the list, and no other (REQ-18 AC-18.1)"
bound 120
sr_world grew
new_roster "$RSR"; forget_digest "$RSR"; poke "$RSR" tick
ta_add "$RSR" T8 4 build 'Add the row. It is born mid-run.' bionic:implementor '—' 30 REQ-1 lib/g.sh
expect_eq "GREW-0 precondition: task-add of the new row exits 0" "0" "$RC"
poke "$RSR" tick
GR_LINE="$(outg 'poker: RECONCILE' || :)"
expect_eq "GREW-1 the tick over the grown plan says one RECONCILE line, naming the new row's entry and no other" \
  "poker: RECONCILE — the ## Tasks table grew since the last tick: add the task-list entry 4/T8: Add the row at the end of the list" "$GR_LINE"
expect_eq "GREW-1b …and it asks for no delete and no recreate" "0" "$(printf '%s\n' "$GR_LINE" | /usr/bin/grep -c 'delete\|recreate\|rebuild')"
GR2_PLAN="$(sed -n 's/^plan=//p' "$(marker_of "$RSR")")"
expect_true "GREW-2 precondition: the plan holds the row T8, which the last tick read" /usr/bin/grep -q '^| T8 |' "$GR2_PLAN"
awk '/^\| *T1 *\|/ && !d { print "| T9 | 4 | build | Put the row above. It sits mid-table. | — | 30 | REQ-1 | lib/h.sh | — |"; d = 1 } { print }' "$GR2_PLAN" > "$GR2_PLAN.mid" && mv "$GR2_PLAN.mid" "$GR2_PLAN"
poke "$RSR" tick
GR2_LINE="$(outg 'poker: RECONCILE' || :)"
expect_eq "GREW-2b the tick names the row put above the table's end, and not the last row" \
  "poker: RECONCILE — the ## Tasks table grew since the last tick: add the task-list entry 4/T9: Put the row above at the end of the list" "$GR2_LINE"
unbound

section "§LIMITS-FIRST: known-limits-part renders into the doc row's own branch from any folder, with no release entry on the working branch, and the entry then lands holding the part (REQ-10 AC-10.1)"
# fails-when: the verb takes the caller's branch or the working branch while the row is active with a tree of its own, or
# refuses for an entry missing on the working branch; the part lands on a branch other than the row's, or the working
# branch moves before the row lands; a second render from another folder makes a commit or moves another branch; the
# entry's landing loses the part; reviews-part (which names no row) leaves the working branch for the row's tree.
LF_V=9.9.9
LF_S1='The limit the run defers, stated before the entry lands.'
lf_tip() { git -C "$RLF" rev-parse --verify -q "refs/heads/$1"; }
lf_has() { git -C "$RLF" show "$(lf_tip "$1"):CHANGELOG.md" 2>/dev/null | /usr/bin/grep -c "^- $2"; }
lf_ev() { cat "$(run_log "$PLF")" 2>/dev/null | /usr/bin/grep "|part=$1|" | tail -1 | log_untag; }
RLF="$(make_repo limitsfirst)"; RLF="$(cd "$RLF" && pwd -P)"
printf '# Changelog\n\n## 9.8.0 — 2026-10-01\n\n### The work\n\n- an older change\n' > "$RLF/CHANGELOG.md"
( cd "$RLF" && git add CHANGELOG.md && git commit -qm "the older entry" && git branch -M main && git checkout -qb wave/01-fixture ) >/dev/null 2>&1
PLF="$(s34_plan "$RLF" 4)"; LF_LOG="$(plan_fixture_log "$PLF")"
awk -v v="$LF_V" 'NR == 1 { print; print "release: " v; next }
  { print }
  /^\| T5 \|/ { print "| T3 | 7 | doc | the entry. The release entry is written. | — | 10 | REQ-1 | CHANGELOG.md | — |"
               print "| T4 | 8 | integrate | the pull request. The run reaches main. | — | 10 | REQ-1 | — | — |" }' \
  "$PLF" > "$PLF.n" && mv "$PLF.n" "$PLF"
LF_H="$(lf_tip wave/01-fixture)"
git -C "$RLF" worktree add -q -b wt/01-T3 "$TMPROOT/limits-T3" wave/01-fixture >/dev/null 2>&1
git -C "$RLF" worktree add -q -b wt/01-other "$TMPROOT/limits-other" wave/01-fixture >/dev/null 2>&1
LF_WT="$(cd "$TMPROOT/limits-T3" && pwd -P)"; LF_OT="$(cd "$TMPROOT/limits-other" && pwd -P)"
printf '# Changelog\n\n## %s — 2026-10-25\n\n### The work\n\n- one change\n\n### The landing numbers\n\nthe numbers\n\n## 9.8.0 — 2026-10-01\n\n### The work\n\n- an older change\n' "$LF_V" > "$LF_WT/CHANGELOG.md"
( cd "$LF_WT" && git add CHANGELOG.md && git commit -qm "the entry" ) >/dev/null 2>&1
LF_R="$(lf_tip wt/01-T3)"
defer_finding "$RLF" "$LF_H" "$LF_S1" >> "$LF_LOG"
printf 'run/v1|ev=dispatch|row=T3|name=implementor|at=2026-10-25T09:10:00Z\nrun/v1|ev=tree|row=T3|path=%s|branch=wt/01-T3|base=%s|at=2026-10-25T09:11:00Z\n' "$LF_WT" "$LF_H" >> "$LF_LOG"
seal_fixture "$PLF" "$LF_LOG"
sp_fact "$PLF" "$(pa_lib proof_waiver_line adversarial "$LF_H" "$GIT_AUTHOR_NAME" 2026-10-25T10:00:00Z 'go on')"
expect_eq "LF-0 precondition: the working branch holds no entry (0 matches), the row's branch holds it (1), the sentence is stated (1), the row has a tree of its own (1)" \
  "0|1|1|1" \
  "$(git -C "$RLF" show "$LF_H:CHANGELOG.md" | /usr/bin/grep -c "^## $LF_V ")|$(git -C "$LF_WT" show "$LF_R:CHANGELOG.md" | /usr/bin/grep -c "^## $LF_V ")|$(/usr/bin/grep -c '|ev=finding|.*|to=defer|.*|stated=' "$LF_LOG" | tr -d ' ')|$(/usr/bin/grep -c "|ev=tree|row=T3|path=$LF_WT|branch=wt/01-T3|" "$LF_LOG" | tr -d ' ')"

poke "$RLF" known-limits-part T3
LF_T1="$(lf_tip wt/01-T3)"
expect_eq "LF-1 run from the project root, known-limits-part renders into the row's branch: exit 0, a commit on the row's head" \
  "0|$LF_R" "$RC|$(git -C "$RLF" log -1 --format='%P' "$LF_T1" 2>/dev/null)"
[ "$RC" = 0 ] || show_out 6
expect_eq "LF-1b …the row's tree holds the sentence in its entry and is clean; the working branch is where it was, without the entry" \
  "1||$LF_H|0" \
  "$(lf_has wt/01-T3 "$LF_S1")|$(git -C "$LF_WT" status --porcelain -- CHANGELOG.md)|$(lf_tip wave/01-fixture)|$(git -C "$RLF" show "$LF_H:CHANGELOG.md" | /usr/bin/grep -c "^## $LF_V ")"
expect_contains "LF-1c the part line names the commit, the row's branch and the row's tree" \
  "|ev=published|part=known-limits|commit=$LF_T1|branch=wt/01-T3|tree=$LF_WT|by=T3|at=" "$(lf_ev known-limits)"

poke "$LF_OT" known-limits-part T3
expect_eq "LF-2 run from another row's checkout the verb reads the row's branch too: exit 0, nothing made, that checkout's branch unmoved" \
  "0|$LF_T1|$LF_H" "$RC|$(lf_tip wt/01-T3)|$(lf_tip wt/01-other)"
expect_contains "LF-2b …and says it found the part on the row's branch" "on wt/01-T3 already lists" "$OUT"

printf '\n- a second change the row wrote after the part\n' >> "$LF_WT/CHANGELOG.md"
( cd "$LF_WT" && git commit -qam "the row's later work" && cd "$RLF" && git merge -q --ff-only wt/01-T3 ) >/dev/null 2>&1
expect_eq "LF-3 the row's landing carries the entry with the part onto the working branch (1), in the working checkout (1), the entry still once (1)" \
  "1|1|1" \
  "$(lf_has wave/01-fixture "$LF_S1")|$(/usr/bin/grep -c "^- $LF_S1" "$RLF/CHANGELOG.md")|$(/usr/bin/grep -c "^## $LF_V " "$RLF/CHANGELOG.md")"

poke "$RLF" reviews-part T4
LF_T4="$(lf_tip wave/01-fixture)"
expect_eq "LF-4 reviews-part, which names no row, still takes the working branch while T3 has a tree: exit 0, the working branch moved, the row's branch not" \
  "0|1|$(lf_tip wt/01-T3)" "$RC|$([ "$LF_T4" != "$LF_H" ] && git -C "$RLF" show "$LF_T4:CHANGELOG.md" | /usr/bin/grep -c '^### The reviews')|$(git -C "$RLF" rev-parse wt/01-T3)"
[ "$RC" = 0 ] || show_out 6
expect_contains "LF-4b …and its part line names the working branch and the checkout holding it" \
  "|ev=published|part=reviews|commit=$LF_T4|branch=wave/01-fixture|tree=$RLF|by=T4|at=" "$(lf_ev reviews)"

section "§FIX-ALL: task-add --findings <record> writes no plan: it prints one row and one section for each cause called to be fixed that no row answers, naming every place, the reason and the cost, is refused until they are in the plan, then births each of its cause alone; the rest are left with a reason (REQ-18 AC-18.1, AC-5.5)"
# fails-when: the command writes the plan; one row is printed per place (FA-1c), or a section leaves out a place, the call's
# reason or its cost (FA-2b, FA-2c); a cause with no call, or one that ships, gets a row, or is left with no reason (FA-1d);
# two causes share one row; a pasted row is not born of its cause; a third call changes anything; a row already born is
# taken for the next fix of its cause (FA-6); a record no review registered is read.
bound 300
sr_world fix-all; RFA="$RSR"; PFA="$PSR"; FA_H="$(git -C "$RFA" rev-parse HEAD)"
FA_REC="record/wave-01-fixture/critic-adversarial.md"; mkdir -p "$RFA/.bionic/docs/record/wave-01-fixture"
fr_causes "$FA_H" "$FA_H" adversarial flag piece 'S2 on no lib/f1.sh:3 lib/f1b.sh:9 lib/f1.sh:20' 'S1 on no lib/f2.sh:3' 'S3 on no lib/f3.sh:3' \
  'S2 on no lib/f4.sh:3' 'S3 on no - lib/f5.sh:3' 'S3 on no lib/f6.sh:3' > "$RFA/.bionic/docs/$FA_REC"
{ fr_proof "$FA_H" "$FA_REC" adversarial flag piece 2026-10-20T00:00:00Z
  printf 'run/v1|ev=finding|ref=%s#1|to=fix|by=orchestrator|why=a \\"lost\\" save|check=97|run=5704|read=none|shared=run:T7,x.md#2|at=2026-10-20T01:00:00Z\n' "$FA_REC"
  fr_call "$FA_REC#2" fix orchestrator 2026-10-20T01:00:00Z; fr_call "$FA_REC#4" defer orchestrator 2026-10-20T01:00:00Z
  fr_call "$FA_REC#5" fix "$GIT_AUTHOR_NAME" 2026-10-20T01:00:00Z
  printf 'run/v1|ev=finding|ref=%s#6|to=fixed|row=T7|by=orchestrator|at=2026-10-20T01:00:00Z\n' "$FA_REC"
} >> "$(plan_fixture_log "$PFA")"
seal_fixture "$PFA" "$(plan_fixture_log "$PFA")"
fa_born() { bash -c '. "$1/units.sh" >/dev/null 2>&1; _units_born_facts "$2"' _ "$SP_SCR/lib" "$PFA" | awk -F'\t' '{ printf "%s%s=%s", (n++ ? ";" : ""), $1, $3 }'; }
fa_section() { awk -v h="## $1 — " 'index($0, h) == 1 { f = 1; next } f && /^## / { exit } f && NF { if (++n == k) { print; exit } }' k="${2:-1}" "$PFA"; }
fa_rows() { printf '%s\n' "$OUT" | sed -n 's/^| \(T[0-9]*\) |.*/\1/p' | paste -sd' ' -; }
fa_paste() {  # <row>... -> what the command printed put in the plan, as an edit does
  ta_put "$PFA" "$(printf '%s\n' "$OUT" | /usr/bin/grep '^| T')"
  printf '\n%s\n' "$(printf '%s\n' "$OUT" | awk '/^poker:/ { if (f) exit; next } /^## T/ { f = 1 } f')" >> "$PFA"
  plan_fixture_reuse "$PFA" "$@"
}
expect_eq "FA-0 precondition: the record holds six causes, one of them in three places, none born" "6|3|" \
  "$(/usr/bin/grep -c '^cause: ' "$RFA/.bionic/docs/$FA_REC")|$(/usr/bin/grep -c '^finding: 1 ' "$RFA/.bionic/docs/$FA_REC")|$(fa_born)"
cp "$PFA" "$TMPROOT/fa-before"
poke "$RFA" task-add --findings "$FA_REC"
expect_eq "FA-1 with no row answering them, the command is refused (exit 1), births nothing and leaves the plan as it was" "1|" "$RC|$(fa_born)"
expect_true "FA-1b …byte for byte (cmp)" cmp -s "$TMPROOT/fa-before" "$PFA"
expect_eq "FA-1c AC-5.5 …it prints one row and one section for each of causes 1, 2 and 5, the three places of cause 1 in one" "T8 T9 T10|#1;#2;#5" \
  "$(fa_rows)|$(printf '%s\n' "$OUT" | sed -n "s/^.*It answers [^ ,]*\(#[0-9]*\)[,.].*/\1/p" | paste -sd';' -)"
# fails-when: a printed row lacks its complexity or its artifact (FA-1f), so as pasted it does not start (FA-5).
fa_rec() { printf '%s, record/wave-01-fixture/T%s.md|record/wave-01-fixture/T%s.md' "$1" "$2" "$2"; }
expect_eq "FA-1f …each with the complexity of its severity, every file of its places once, and its record as artifact and in Files" \
  "complex|$(fa_rec 'lib/f1.sh, lib/f1b.sh' 8);complex|$(fa_rec lib/f2.sh 9);standard|$(fa_rec lib/f5.sh 10)" \
  "$(printf '%s\n' "$OUT" | sed -n 's/^| T.* complexity: \([a-z]*\) .*| \(lib[^|]*\) | \([^|]*\) |$/\1|\2|\3/p' | paste -sd';' -)"
expect_eq "FA-1d …and says of each other cause why there is no row: unweighed with the call to make, shipped, named fixed" \
  "$FA_REC#3: unweighed: no call says it is fixed or ships; to fix it, finding-move $FA_REC#3 fix --why '<why>'.;$FA_REC#4: called to ship, by orchestrator: weighed; to fix it, finding-move $FA_REC#4 fix --why '<why>'.;$FA_REC#6: T7 is named as its fix." \
  "$(printf '%s\n' "$OUT" | sed -n 's/^poker: task-add — left //p' | paste -sd';' -)"
fa_paste T8 T9 T10
poke "$RFA" task-add --findings "$FA_REC"
[ "$RC" = 0 ] || show_out 8
expect_eq "FA-2 the rows pasted, the same command births each of its cause alone (exit 0)" \
  "0|T8=$FA_REC#1;T9=$FA_REC#2;T10=$FA_REC#5" "$RC|$(fa_born)"
expect_eq "FA-2b AC-5.5 the row's section opens on the cause, its reference and all three places" \
  "Writer 1 drops its error. It answers $FA_REC#1, at lib/f1.sh:3, lib/f1b.sh:9, lib/f1.sh:20." "$(fa_section T8)"
expect_eq "FA-2c …then says who called the fix, the reason and what a fix cost at the call; one with no figure recorded says none, the person's names them" \
  "Called to be fixed by orchestrator: a \"lost\" save. The least a fix cost then: 5801 s (merge check 97 s, whole run 5704 s, owed already by T7,x.md#2, read not taken yet).|Called to be fixed by $GIT_AUTHOR_NAME: weighed." \
  "$(fa_section T8 2)|$(fa_section T10 2)"
FA_BORN="$(fa_born)"; cp "$PFA" "$TMPROOT/fa-before"
poke "$RFA" task-add --findings "$FA_REC"
expect_eq "FA-3 a third call births nothing and leaves the plan as it was (exit 0)" "0|$FA_BORN" "$RC|$(fa_born)"
expect_true "FA-3b …byte for byte (cmp)" cmp -s "$TMPROOT/fa-before" "$PFA"
expect_contains "FA-3c …naming each cause born already and its row" "$FA_REC#1: born already, as T8" "$OUT"
cp "$RFA/.bionic/docs/$FA_REC" "$RFA/.bionic/docs/record/wave-01-fixture/critic-structure.md"
poke "$RFA" task-add --findings record/wave-01-fixture/critic-structure.md
expect_eq "FA-4 a record no review registered is refused (exit 1), nothing born" "1|$FA_BORN" "$RC|$(fa_born)"
expect_true "FA-4b …the plan byte for byte (cmp)" cmp -s "$TMPROOT/fa-before" "$PFA"
poke "$RFA" start T8
expect_eq "FA-5 a row pasted as printed starts: the senior builder, its brief naming its record" "0|1|record/wave-01-fixture/T8.md" \
  "$RC|$(outg 'dispatch:' | /usr/bin/grep -c bionic:senior-implementor)|$(sed -n 's/^Expected artifact: //p' "$RFA/.bionic/docs/record/wave-01-fixture/briefs/T8.md")"
poke "$RFA" task-add T10 --drop --why 'the fix is made another way'
poke "$RFA" task-add --findings "$FA_REC"
expect_eq "FA-6 the row of cause 5 dropped, its section still in the plan: a new row is printed for it, and the dropped one is not born again" \
  "1|T11|0" "$RC|$(fa_rows)|$(outg -c 'registered already' || :)"
unbound

section "§WEIGHED: a fix task is born only of a cause called to be fixed, whatever its rating and whatever the plan's fix-policy: says (AC-5.1)"
# fails-when: an S1 with no call is born, or the refusal names no call to make (WE-1); the log loses the call's reason or cost,
# or the birth says it was judged or promoted (WE-2); a cause that ships, one a row is named to fix with no call, or one
# changed since the orchestrator's call is born, by either command (WE-3), or one an open decision asks the person (WE-8), or one uncalled beside a called one (WE-4); a
# rating or a judgment typed is taken (WE-5); a called S3 is refused for the policy or for its question's full reads (WE-6).
bound 300
sr_world weighed; RWE="$RSR"; PWE="$PSR"; WE_H="$(git -C "$RWE" rev-parse HEAD)"; WE_L="$(plan_fixture_log "$PWE")"
awk '{ print } /^rigor: / && !d { d = 1; print "fix-policy: S1" }' "$PWE" > "$PWE.n" && mv "$PWE.n" "$PWE"
WE_R="record/wave-01-fixture/critic-adversarial.md"; mkdir -p "$RWE/.bionic/docs/record/wave-01-fixture"
fr_causes "$WE_H" "$WE_H" adversarial flag whole 'S1 on yes lib/w1.sh:1' 'S3 off no lib/w2.sh:1' 'S2 on no lib/w3.sh:1' 'S2 on no lib/w4.sh:1' \
  'S2 on no lib/w5.sh:1' 'S2 on no lib/w6.sh:1' 'S2 on no lib/w7.sh:1' > "$RWE/.bionic/docs/$WE_R"
{ fr_proof "$WE_H" "$WE_R" adversarial flag whole 2026-10-20T00:00:00Z
  fr_call "$WE_R#3" defer orchestrator 2026-10-20T01:00:00Z; fr_call "$WE_R#4" defer "$GIT_AUTHOR_NAME" 2026-10-20T01:00:00Z
  printf 'run/v1|ev=finding|ref=%s#5|to=fixed|row=T1|by=orchestrator|at=2026-10-20T01:00:00Z\n' "$WE_R"
  fr_call "$WE_R#6" fix orchestrator 2026-10-20T01:00:00Z 'S3 on no lib/w6.sh'; } >> "$WE_L"
seal_fixture "$PWE" "$WE_L"
we_add() { ta_add "$RWE" "$1" 4 build "Fix $1. The defect is gone." bionic:implementor '—' 30 REQ-1 "$2" --born "$3"; }
we_born() { log_untag < "$WE_L" | /usr/bin/grep "|ev=born|row=$1|" | sed 's/|sum=.*//; s/.*|row=/row=/' || :; }
we_says() { outg -cF -- "$1" || :; }
WE_N="unweighed: no call says it is fixed or ships"
we_add T8 lib/w1.sh "$WE_R#1"
expect_eq "WE-1 AC-5.1 an S1 with no call is refused (exit 1), unborn, and the refusal prints the call that makes it a fix" "1||1" \
  "$RC|$(we_born T8)|$(we_says "$WE_R#1 is $WE_N; nothing is born. To fix it: finding-move $WE_R#1 fix --why '<why>', then task-add T8 again.")"
poke "$RWE" task-add --findings "$WE_R"
expect_eq "WE-1b …and --findings prints no row, for it or for any other, naming the same call" "0||1" \
  "$RC|$(outg -o '^| T[0-9]*' | paste -sd' ' -)|$(we_says "left $WE_R#1: $WE_N; to fix it, finding-move $WE_R#1 fix --why '<why>'")"
poke "$RWE" finding-move "$WE_R#1" fix --why 'a save is lost'
poke "$RWE" task-add T8 --born "$WE_R#1"
expect_eq "WE-2 AC-5.1 called to be fixed, the same row is born (exit 0) and the log holds the call's reason and cost, the birth its rating and cause alone" \
  "0|row=T8|reason=review S1 on|finding=$WE_R#1|to=fix|by=orchestrator|why=a save is lost|check=none|run=none|read=none" \
  "$RC|$(we_born T8)|$(log_untag < "$WE_L" | /usr/bin/grep "|ev=finding|ref=$WE_R#1|" | tail -1 | tr '|' '\n' | /usr/bin/grep -E '^(to|by|why|check|run|read)=' | paste -sd'|' -)"
WE_F="finding-move $WE_R"
for c in "3~is called to ship, by orchestrator: weighed~$WE_F#3 fix --why '<why>'" \
  "4~is called to ship, by $GIT_AUTHOR_NAME: weighed~$WE_F#4 fix --why '<why>' --starter person" \
  "5~is $WE_N~$WE_F#5 fix --why '<why>'" "6~is $WE_N~$WE_F#6 fix --why '<why>'"; do
  IFS='~' read -r k w m <<< "$c"; we_add "T2$k" "lib/w$k.sh" "$WE_R#$k"
  expect_eq "WE-3 cause $k, $w: refused (exit 1), unborn, its own call named" "1||1" "$RC|$(we_born "T2$k")|$(we_says "$WE_R#$k $w; nothing is born. To fix it: $m, then")"
done
we_add T30 "lib/w1.sh,lib/w2.sh" "$WE_R#1,$WE_R#2"
expect_eq "WE-4 one row for a called cause and one with no call is refused for the second" "1||1" "$RC|$(we_born T30)|$(we_says "$WE_R#2 is $WE_N")"
WE_S=""; for c in "--born 'review S1 on'" "--born 'review S3 off'" "--born '$WE_R#2' --judged cheap" "--judged cheap" "--born '$WE_R#2' --judged"; do
  eval "poke \"\$RWE\" task-add T30 $c"; WE_S="$WE_S$RC"; done
expect_eq "WE-5 a rating typed, or a judgment, is the usage error (exit 2), nothing born" "22222|" "$WE_S|$(we_born T30)"
poke "$RWE" task-add T30 --born 'review S1 on'
expect_contains "WE-5b …the rating told to name its cause" "--born 'review S1 on' names no cause; write <record>#<n>" "$OUT"
# A second full read at a later head, passing, so the question is read in full twice.
WE_H2="$(s57_commit "$RWE" lib/w9.sh H2)"; { fr_proof "$WE_H2" record/wave-01-fixture/full-2.md adversarial pass whole 2026-10-20T00:01:00Z; } >> "$WE_L"; seal_fixture "$PWE" "$WE_L"
poke "$RWE" finding-move "$WE_R#2" fix --why 'cheap beside the others'; we_add T31 lib/w2.sh "$WE_R#2"
expect_eq "WE-6 a cause rated S3 off, its question read in full twice and the plan's fix-policy: S1, is born once called to be fixed" \
  "2|0|row=T31|reason=review S3 off|finding=$WE_R#2" \
  "$(bash -c '. "$1/loader.sh"; . "$1/units.sh"; units_full_reads "$2" adversarial; echo "$UNITS_FULL"' _ "$SP_SCR/lib" "$PWE")|$RC|$(we_born T31)"
# The seventh cause is called to be fixed by the orchestrator, then put to the person: while they are asked, that call does not stand.
poke "$RWE" finding-move "$WE_R#7" fix --why 'a small fix'; WE_S="$RC"
poke "$RWE" decisions put D1 'whether cause 7 ships' --holds none "${PUT_PARTS[@]}" --grants "1=finding:$WE_R#7:fix" --grants "2=finding:$WE_R#7:defer"; WE_S="$WE_S$RC"
we_add T32 lib/w7.sh "$WE_R#7"; WE_M="session-poker.sh decisions rule D1 --option <k>, or"
WE_S="$WE_S|$RC|$(we_born T32)|$(outg -c "$WE_R#7 is asked as D1; nothing is born. To fix it: bash .*$WE_M" || :)"
poke "$RWE" task-add --findings "$WE_R"
expect_eq "WE-8 a cause called to be fixed, then put to the person, is refused (exit 1), unborn, and left by --findings, each naming the ruling of that decision" \
  "00|1||1|1" "$WE_S|$(outg -c "left $WE_R#7: asked as D1; to fix it, bash .*$WE_M" || :)"
# Every verb a refusal of the add names, found after `it: `, `then ` or `; or ` and before its operand, or after the poker's own path.
WE_VERBS="$(awk '/ta_called\(\)/ { on = 1 } on && /die \"task-add refused|TA_MAKE=/ { s = $0
  while (match(s, /(it: |then |; or |TA_MAKE=")[a-z][a-z-]* (\$|<|again)|session-poker\.sh [a-z][a-z-]*/)) { w = substr(s, RSTART, RLENGTH); sub(/^(it: |then |; or |TA_MAKE="|session-poker\.sh )/, "", w); sub(/ .*$/, "", w); print w; s = substr(s, RSTART + RLENGTH) } }' \
  "${BIONIC_HOOKS_DIR}/poker/plan.sh" | sort -u | paste -sd, -)"
expect_eq "WE-7 the verbs the refusals name are read (finding-move, task-add and proof-add among them)" " finding-move proof-add task-add" \
  "$(for v in finding-move proof-add task-add; do case ",$WE_VERBS," in (*",$v,"*) printf ' %s' "$v" ;; esac; done)"
WE_S=""
for v in $(printf '%s' "$WE_VERBS" | tr ',' ' '); do poke "$RWE" "$v"; case "$OUT" in *"unknown verb"*) WE_S="$WE_S $v" ;; esac; done
expect_eq "WE-7b …and each dispatches: none answers unknown verb" "" "${WE_S# }"
unbound

section "§BY-MISTAKE: a call to ship is the person's for the top rating, a plain mistake or an unmet criterion, and theirs is never replaced (AC-5.6)"
# fails-when: the rating is read where by-mistake: decides, or no decision named (BM-2); the orchestrator's call waives a criterion
# or signs the person's name (BM-1, BM-2); theirs is replaced, or is past a move to a row (BM-4); the way back is refused (BM-6);
# their call is written with no yes at the prompt, by a script, an agent or the screen's switch (BM-7 to BM-7d); a refuted
# criterion is waived past them, or asked beside the open decision (BM-8, BM-8b).
bound 180
RBM="$(make_repo by-mistake)"; RO_R="$RBM"; PBM="$(s42_plan "$RBM" 6)"; git -C "$RBM" branch -q wave/01-fixture; BM_H="$(git -C "$RBM" rev-parse HEAD)"
BM_L="$(plan_fixture_log "$PBM")"; BM_D=record/wave-01-fixture; BM_R="$RBM/.bionic/docs/$BM_D"; mkdir -p "$BM_R"
{ fr_causes "$BM_H" "$BM_H" adversarial flag piece 'S4 off yes lib/a.sh:1' 'S1 on no lib/b.sh:2' 'S3 on no lib/d.sh:4' 'S2 on no -'; echo 'refutes: 3 AC-1.1'; } | sed 's/ writer 3/ "a"/' > "$BM_R/new.md"
fr_record "$BM_H" "$BM_H" structure flag piece 1 > "$BM_R/old.md"
for c in new.md\ adversarial old.md\ structure; do fr_proof "$BM_H" $BM_D/$c flag piece 2026-11-02T00:02:00Z; done | sed '/new.md/s/$/|refutes=AC-1.1/' >> "$BM_L"
seal_fixture "$PBM" "$BM_L"
bm() { poke "$RBM" finding-move "$BM_D/$1" "${@:2}"; }   # <record>#<n> <operand>...
bm_n() { log_untag < "$BM_L" | /usr/bin/grep -c -- "$1" || :; }
bm_ev() { log_untag < "$BM_L" | /usr/bin/grep -F "|ref=$BM_D/$1|" | tail -1 | tr '|' '\n' | /usr/bin/grep -E "^($2)=" | paste -sd'|' -; }
OWED_ROOT="$RBM" OWED_PLAN="$PBM" bash -c '. "$1/owed.sh"; for i in 2 4; do owed_open --answers "carry;fix" "$(finding_owed_key "$2#$i")" t r; done' _ "$SP_SCR/lib" $BM_D/new.md >/dev/null
bm_asks() { bash "$SP_SCR/reader.sh" "$PBM" asks | /usr/bin/grep -oE 'answer=[a-z]*|new.md:.' | paste -sd' ' -; }   # -> the causes still asked, each after its answer
bm_says() { outg -cF -- "$1" || :; }
bm new.md#4 defer --why 'the "retry" covers it'
expect_eq "BM-1 the orchestrator ships a cause, with its reason, the cost, what it was made on and the reviewer's sentence, and asks no more of it" \
  "0|to=defer|by=orchestrator|why=the \\\"retry\\\" covers it|check=none|run=none|read=none|of=S2 on no|stated=A save can be lost.|1|new.md:2" \
  "$RC|$(bm_ev new.md#4 'to|by|why|check|run|read|shared|of|stated')|$(bm_says 'the least a fix costs now: not taken yet')|$(bm_asks)"
BM_P=' an agent could do this harm by plain mistake'
for c in "new.md#1|says$BM_P" 'new.md#2|is rated S1' 'new.md#3|says AC-1.1 is not met' "old.md#1|does not say whether$BM_P"; do
  bm "${c%|*}" defer --why x
  expect_eq "BM-2 ${c#*|}: refused, the decision to put and the person's call named" "1|1|1|1" \
    "$RC|$(bm_says "$BM_D/${c%|*} ${c#*|}")|$(bm_says "--grants 1=finding:$BM_D/${c%|*}:fix --grants 2=finding:$BM_D/${c%|*}:defer")|$(bm_says "finding-move $BM_D/${c%|*} <fix|defer> --why '<why>' --starter person")"
done
expect_eq "BM-2b …nothing written, no criterion waived" "1|0" "$(bm_n 'ev=finding')|$(bm_n 'ev=waiver')"
poke "$RBM" waive AC-1.1 --why x
expect_eq "BM-8 waive refuses a criterion a cause says is not met, naming that cause and the decision that rules it" "1|1|1|0" \
  "$RC|$(bm_says "the cause is $BM_D/new.md#3, and to rule it: ")|$(bm_says "--grants 2=finding:$BM_D/new.md#3:defer")|$(bm_n 'ev=waiver')"
poke "$RBM" decisions put D1 'whether it ships' --holds none "${PUT_PARTS[@]}" --grants "1=finding:$BM_D/new.md#3:defer"
poke "$RBM" waive AC-1.1 --why x; BM_S="$RC$(bm_says 'decisions rule D1 --option <k>')"
for c in 'fix' 'defer' 'fix --starter person' 'defer --starter person'; do bm new.md#3 $c --why x; BM_S="$BM_S $RC$(bm_says 'decisions rule D1 --option <k>')"; done
expect_eq "BM-8b while their decision is open, neither a waiver nor a call typed beside it is taken, whoever's: each names D1" "11 11 11 11 11|0|0" \
  "$BM_S|$(bm_n 'ref=.*new.md#3')|$(bm_n 'ev=waiver')"
poke "$RBM" decisions rule D1 --reframe 'ask it another way'
expect_eq "BM-8c …and once they reject the question the cause is called again" "0|unweighed" "$RC|$(pa_lib proof_findings_standing "$PBM" "$RBM" | awk -v f="$BM_D/new.md#3" '$1 == f { print $4 }')"
bm new.md#2 fix --why x
expect_eq "BM-2c a fix is the orchestrator's, held to the cause's files" "0|to=fix|by=orchestrator|of=S1 on no lib/b.sh" "$RC|$(bm_ev new.md#2 'to|by|of')"
bm new.md#2 defer --starter person --why seen; BM_S="$RC|$(bm_ev new.md#2 'to|by|why|stated')"
bm new.md#3 defer --why rare 'My own words.' --starter person
expect_eq "BM-3 the person ships an S1, and with it an unmet criterion, waived in their name" \
  "0|to=defer|by=$GIT_AUTHOR_NAME|why=seen|stated=A save can be lost.|0|to=defer|by=$GIT_AUTHOR_NAME|why=rare|title='a' drops its error|stated=My own words.|1|answer=carry new.md:2" \
  "$BM_S|$RC|$(bm_ev new.md#3 'to|by|why|title|stated')|$(bm_n "ev=waiver|ac=AC-1.1|.*by=$GIT_AUTHOR_NAME|why=rare|")|$(bm_asks)"
bm new.md#2 fixed T1; bm new.md#1 fix --why x --starter person; BM_N="$(bm_n 'ev=finding')"; BM_S=""
for c in '3 fix' '2 defer' '2 fix' '1 defer' '1 fix'; do bm new.md#$c --why x; BM_S="$BM_S$RC$(bm_says "; the person's call stands")"; done
expect_eq "BM-4 the orchestrator's call never replaces the person's, either way and past a move to a row" "1111111111|$BM_N" "$BM_S|$(bm_n 'ev=finding')"
BM_S=""; for c in fix "defer x" "defer --starter person" "fix --why x --starter me" "fix --why ''" "fix --why x x" "defer --why x --why y" "defer --cost 9 --why x"; do eval "bm new.md#4 $c"; BM_S="$BM_S$RC"; done
expect_eq "BM-5 no reason, another starter, a sentence to fix, a flag twice or a typed cost is the usage error" "22222222|$BM_N" "$BM_S|$(bm_n 'ev=finding')"
bm_back() { ( cd "$RBM" && eval "$(outg '^poker: finding-move — undo: ' | sed "s/.* undo: bash/CLAUDE_CODE_SESSION_ID=$SID bash \"\$BIONIC_SCRIPTS_DIR\/tests\/lib\/typed.sh\"/")" >/dev/null ); }
bm new.md#4 fix --why x; bm_back; BM_S="$?|$(bm_ev new.md#4 'to|by|why')"
bm new.md#4 fix --why x --starter person; bm_back
expect_eq "BM-6 the way back runs as printed: the old reason, and the person's mark once their call stands" \
  "0|to=defer|by=orchestrator|why=the \\\"retry\\\" covers it|0|to=defer|by=$GIT_AUTHOR_NAME|why=the \\\"retry\\\" covers it" "$BM_S|$?|$(bm_ev new.md#4 'to|by|why|stated')"
BM_N="$(bm_n 'ev=finding')"; BM_C="finding-move $BM_D/new.md#2 fix --why 'mend it' --starter person"
ro_type "$BM_C"; BM_S="$(/usr/bin/grep -c "Record this as your call? ($BM_D/new.md#2, rated S1, .*A save can be lost.*: it is fixed first)" <<< "$RO_ASK")"
expect_eq "BM-7 the person's call is asked at the prompt, which shows the cause, its rating and the call; a No, so nothing ran, writes none" "1|$BM_N" "$BM_S|$(bm_n 'ev=finding')"
ro_run; BM_S="$RC|$(bm_says 'stands once this call returns')|$(bm_n 'ev=finding')"; ro_ran agent-bm; BM_S="$BM_S|$(bm_n 'ev=finding')"; ro_ran; ro_ran
expect_eq "BM-7b the verb writes nothing, nor does an agent's report; the lead's writes the call, once" "0|1|$BM_N|$BM_N|$((BM_N + 1))|to=fix|by=$GIT_AUTHOR_NAME|why=mend it" \
  "$BM_S|$(bm_n 'ev=finding')|$(bm_ev new.md#2 'to|by|why')"
echo "bash $POKER $BM_C" > "$TMPROOT/bm-word.sh"; RO_N=$((RO_N + 1)); RO_C="bash $TMPROOT/bm-word.sh"; ro_hook bash-walls.sh PreToolUse; ro_run; ro_ran
expect_eq "BM-7c a script that types it is asked nothing, refused, and writes none" "|1|$((BM_N + 1))" "$RO_ASK|$RC|$(bm_n 'ev=finding')"
echo 'permission-screen: off' > "$RBM/.bionic/config.yaml"; seal_screen_yes "$RBM"
ro_type "$BM_C"; BM_S="$(/usr/bin/grep -c 'Record this as your call?' <<< "$RO_ASK")"; ro_yes "standing permit 'ship' --act 'session-poker.sh finding-move --starter person' --on 'x'"
expect_eq "BM-7d the screen off asks it all the same, and no standing permission covers it" "1|1" "$BM_S|$(bm_says 'is no act a permission covers')"
rm "$RBM/.bionic/config.yaml"
unbound

section "§RELEASE-OVER: only the person's yes at Claude Code's prompt releases over a bad result"
# fails-when: a verb the lead types, waive, approve or a ruling with no open ask, writes a waiver (RO-3, RO-4); a way to
# rule skips the prompt, or the prompt hides the version or a result (RO-5); a waiver stands with no yes (RO-6), or on a
# report that is not the lead's (RO-7); a result is left without one (RO-8); a red the prompt did not show is ruled (RO-9, RO-9b); the screen off
# or a standing permission is a yes (RO-10, RO-11); the put grants over a result still missing
# (RO-1), or beside a call on a cause (RO-1b).
bound 180; RO_R="$RCK"
ro_red() { printf 'run/v1|ev=follow|head=%s|result=red|log=record/w35/f.log|red=%s|at=2026-10-12T12:50:00Z' "$CK_C" "$1"; }
ro_log() { [ -z "${1:-}" ] || echo "$1" >> "$RO_L"; seal_fixture "$PCK" "$RO_L"; }
ro_world() { ck_plan 6 "$1" ${RO_ROW:+"$RO_ROW"}; RO_L="$(plan_fixture_log "$PCK")"; ro_log "${2:-}"; }  # <proofs> [<event>]
ro_put() { poke "$RCK" decisions put "${1:-D1}" 'whether the red goes out' --holds none "${PUT_PARTS[@]}" --grants 1=release-over "${@:2}"; }
ro_n() { /usr/bin/grep -c '|ev=waiver|' "$RO_L"; }
ro_shown() { local w r=""; for w in 'Release over these bad results?' "${CK_C:0:12}" 'red at .* on a.test.sh' 'the adversarial review found'; do r="$r$(/usr/bin/grep -c -- "$w" <<< "$1")"; done; printf %s "$r"; }
require_helpers ro_red ro_log ro_world ro_put ro_n ro_shown
RO_READS="$(ck_reads "$CK_C" fail)"
ro_world "$CK_GOOD"; ro_put; RO="$RC|$(outg -c 'no bad result holds')"
ro_world "$RO_READS"; ro_put
expect_eq "RO-1 with nothing bad, or a result still missing, the put is refused, the missing one named and nothing written" "1|1|1|1|0" \
  "$RO|$RC|$(outg -c 'missing: .*the follower not started')|$(/usr/bin/grep -c '|ev=decision|' "$RO_L")"
ro_world "$RO_READS" "$(ro_red a.test.sh)"; cp "$RO_L" "$TMPROOT/ro-log"
RO_REC="$RCK/.bionic/docs/record/w35/adversarial.md"; mkdir -p "${RO_REC%/*}"; fr_causes "$CK_B" "$CK_C" adversarial fail piece 'S3 off yes lib/a.sh:1' > "$RO_REC"
ro_log "$(fr_call record/w35/adversarial.md#1 fix orchestrator 2026-10-12T12:30:00Z)"; ro_put; RO="$RC"; cp "$TMPROOT/ro-log" "$RO_L"; ro_log "$(fr_call record/w35/adversarial.md#1 fix orchestrator 2026-10-12T12:30:00Z)"
ro_put D1 --grants "2=finding:record/w35/adversarial.md#1:defer"
expect_eq "RO-1b one decision never releases over the results and calls a cause: put alone the first is taken, with the second it is refused, nothing written" "0|1|1|0" \
  "$RO|$RC|$(outg -c 'put the cause first')|$(/usr/bin/grep -c '|ev=decision|' "$RO_L")"
rm "$RO_REC"; cp "$TMPROOT/ro-log" "$RO_L"; ro_log
for f in 'waive adversarial' 'waive all' 'waive whole' 'waive timed'; do ro_yes "$f --why 'ship it'"
  expect_eq "RO-3 $f is refused and names the decision, no waiver written" "1|1|0" "$RC|$(outg -c 'grants <k>=release-over')|$(ro_n)"; done
for f in whole timed; do ro_yes "approve $f"
  expect_eq "RO-3b approve $f is refused and names the decision" "1|1|0" "$RC|$(outg -c 'grants <k>=release-over')|$(/usr/bin/grep -c "|key=$f|" "$RO_L")"; done
ro_yes decisions rule D1 --option 1; expect_eq "RO-4 a ruling with no open ask is refused" "1|0" "$RC|$(ro_n)"
ro_yes "waive structure --why 'read by me'"; expect_eq "RO-4b a question with no bad result is waived as before" "0|1" "$RC|$(ro_n)"
ro_world "$RO_READS" "$(ro_red a.test.sh)"; ro_put
expect_eq "RO-2 the frame shows the version and each bad result beside the option that releases over them" "0|1" \
  "$RC|$(outg -c "^- A yes also grants: the release of ${CK_C:0:12} over: the whole run is red at .* on a.test.sh.*; the adversarial review found: ")"
for f in 'decisions rule D1 --option 1' 'decisions rule --all D1.1=1' 'approve D1 --option 1'; do ro_type "$f"
  expect_eq "RO-5 $f asks, the prompt showing the version and each bad result" 1111 "$(ro_shown "$RO_ASK")"; done
ro_type decisions rule D1 --option 2; expect_eq "RO-5b …the option that releases nothing does not" "" "$RO_ASK"
expect_eq "RO-6 a No, so nothing ran: no waiver" 0 "$(ro_n)"
ro_type decisions rule D1 --option 1; ro_run; RO="$RC|$(outg -c 'once this call returns')|$(ro_n)"; ro_ran agent-ro
expect_eq "RO-7 the verb writes no waiver itself, and an agent's report under the same call adds none" "0|1|0|0" "$RO|$(ro_n)"
ro_ran; ro_ran
expect_eq "RO-8 the lead's report writes one waiver a bad result, once, each with the version, the person, the reason and the decision" "2|1|1" \
  "$(ro_n)|$(/usr/bin/grep -c "|ev=waiver|ground=whole|head=$CK_C|by=$GIT_AUTHOR_NAME|why=it holds|via=D1|sum=[0-9]*|" "$RO_L")|$(/usr/bin/grep -c "|ev=waiver|ground=review:adversarial|question=adversarial|head=$CK_C|" "$RO_L")"
expect_eq "RO-8b …and the question reads covered at that version" covered "$(pa_lib facts_state "$PCK" "$CK_C" 2>/dev/null | awk -F'\t' '$1 " " $2 == "review adversarial" { print $5; exit }')"
ro_again() { ro_world "$RO_READS" "$(ro_red a.test.sh)"; ro_put; }
ro_again; ro_log "$(ro_red b.test.sh)"; ro_yes decisions rule D1 --option 1
expect_eq "RO-9 a bad result other than the one shown refuses the ruling, the decision left open" "1|1|0|0" \
  "$RC|$(outg -c 'put D1 again')|$(ro_n)|$(/usr/bin/grep -c '|verb=ruled|' "$RO_L")"
ro_again; ro_type decisions rule D1 --option 1; ro_log "$(ro_red b.test.sh)"; ro_put D1 --changed "b.test.sh is red"; ro_run; ro_ran
expect_eq "RO-9b …and one put again with the new result while the prompt stood is not ruled by its yes" "1|1|0|0" \
  "$RC|$(outg -c 'prompt did not show')|$(ro_n)|$(/usr/bin/grep -c '|verb=ruled|' "$RO_L")"
echo 'permission-screen: off' > "$RCK/.bionic/config.yaml"; seal_screen_yes "$RCK"
RO_ROW='| T3 | 8 | integrate | merge | orchestrator | approval:D1 | | 10 | REQ-1 | — | — | — | pending |'
for f in 'approve D1 --option 1' 'decisions rule --all D1.1=1'; do
  ro_again; ro_type "$f"; RO="$(ro_shown "$RO_ASK")"; ro_run; ro_ran
  expect_eq "RO-10 with the screen off $f is still asked, and its yes writes both" "1111|0|2|0" "$RO|$RC|$(ro_n)|$(/usr/bin/grep -c 'screen=off' "$RO_L")"
done
rm "$RCK/.bionic/config.yaml"
ro_again; ro_yes "standing permit 'ship' --act 'session-poker.sh decisions rule release-over' --on 'D1'"
RO="$RC|$(outg -c 'is no act a permission covers')"; RO_PRE='BIONIC_RULING=standing.1 '; ro_yes decisions rule D1 --option 1; RO_PRE=""
expect_eq "RO-11 no standing permission covers the ruling, and one named in its command writes nothing" "1|1|0" "$RO|$(ro_n)"
unbound

section "§TURN-SHARE: the tick's status line and the situation report give one share of the turn ends that ran out of time, a killed one counted"
# fails-when: a begin with no end is skipped, whether another followed it or none did (TS-2); one still running is counted
# (TS-3); the limit is stated in the reader, beside hooks.json (TS-5), or read less its margin (TS-4); an agent's stop is
# counted with the turns, or a log written before the begin lines is not read (TS-2); or the two surfaces differ (TS-2).
bound 180
RTS="$(make_repo turn-share)"; new_roster "$RTS"
TS_P="$(sp_plan_at_step "$RTS" 4 "| T1 | 4 | build | the row | implementor | — | 15m | REQ-x | a.sh | active |")"; TS_L="$(plan_fixture_log "$TS_P")"
ts_log() { printf 'run/v1|ev=%s|at=2026-10-20T%sZ\n' "$@" >> "$TS_L"; seal_fixture "$TS_P" "$TS_L"; }
ts_said() { /usr/bin/grep -oE 'turn ends out of time: ([0-9]+ of [0-9]+ [(][0-9]+%[)]|none recorded)' <<< "$OUT" | paste -sd';' -; }
ts_three() {  # -> the share the tick, `sitrep --line` and the sheet each print
  forget_digest "$RTS"; poke "$RTS" tick; printf '%s|' "$(ts_said)"
  poke "$RTS" sitrep "$TS_P" --line; printf '%s|' "$(ts_said)"; poke "$RTS" sitrep "$TS_P"; ts_said
}
TS_NONE="$(ts_three)"
expect_eq "TS-1 with no turn end on record the status line says nothing of them, and the report says none" "||turn ends out of time: none recorded" "$TS_NONE"
ts_log 'begin|what=stop|session=a|turn=1' 10:00:00 'stop|session=a|turn=1|secs=x:7|late=x' 10:00:07 \
  'begin|what=stop|session=a|turn=2' 10:01:00 'begin|what=stop|session=b|turn=9' 10:01:01 'stop|session=a|turn=2|secs=x:0.1' 10:01:02 \
  'begin|what=stop|session=a|turn=3' 10:02:00 'begin|what=stop|session=a|turn=4' 10:03:00 'stop|session=a|turn=4|secs=x:0.1' 10:03:01 \
  'stop|session=c|turn=5|state=ok|idle=|room=0' 09:00:00 'hand|what=turn-end-unjudged|duty=stop_context_spend|event=Stop|why=w' 09:00:07 \
  'hand|what=turn-end-unjudged|duty=stop_fill_ledger|event=Stop|why=w' 09:01:07 'hand|what=turn-end-unjudged|duty=stop_landing_gate|event=SubagentStop|why=w' 09:02:07 \
  'hand|what=agent-stop-unjudged|duty=stop_landing_gate|why=w' 10:04:07 'hand|what=command-unjudged|why=w' 10:05:00
TS_IS="turn ends out of time: 5 of 7 (71%)"
expect_eq "TS-2 a late one, one another end followed, one nothing followed and the old log's two are out of time, of seven" "$TS_IS|$TS_IS|$TS_IS" "$(ts_three)"
printf 'run/v1|ev=begin|what=stop|session=d|turn=1|at=%s\n' "$(date -u -v+1H +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d '+1 hour' +%Y-%m-%dT%H:%M:%SZ)" >> "$TS_L"; seal_fixture "$TS_P" "$TS_L"
expect_eq "TS-3 one begun within the limit is in neither figure" "$TS_IS|$TS_IS|$TS_IS" "$(ts_three)"
# The platform's limit is hooks.json's: a copy of the payload registers another, and the count follows it to the second.
TS_PL="$(cd "$(mktemp -d)" && pwd -P)"; cp -RL "$BIONIC_SCRIPTS_DIR/payload/." "$TS_PL/"
TS_LIM="$(jq '[.hooks[][].hooks[] | select(.command | test("/hooks/stop[.]sh")) | .timeout] | min' "$BIONIC_HOOKS_DIR/hooks.json")"
ts_at() {  # <payload> <seconds after the open begin> -> the count then, by that payload's reader
  /bin/bash -c '. "$1/scripts/lib/loader.sh"; . "$1/scripts/lib/reader.sh"; bionic_need time.sh iso_epoch; reader_turn_ends "$2" $(($(iso_epoch 2026-10-20T10:01:01Z) + $3))' \
    _ "$1" "$TS_P" "$2" 2>&1
}
expect_eq "TS-4 a turn end is out of time once the limit hooks.json registers has passed, and not at it" "4 6|5 7" \
  "$(ts_at "$TS_PL" "$TS_LIM")|$(ts_at "$TS_PL" $((TS_LIM + 1)))"
jq "(.hooks[][].hooks[] | select(.command | test(\"/hooks/stop[.]sh\")) | .timeout) = $((TS_LIM + 30))" "$BIONIC_HOOKS_DIR/hooks.json" > "$TS_PL/hooks/hooks.json"
expect_eq "TS-5 …and with another limit registered the count follows it" "4 6|5 7" \
  "$(ts_at "$TS_PL" $((TS_LIM + 30)))|$(ts_at "$TS_PL" $((TS_LIM + 31)))"
rm -rf "$TS_PL"
unbound

finish
