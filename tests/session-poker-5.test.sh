#!/bin/bash
# Tests for hooks/session-poker.sh — shard 5: §CHECK, §ROUNDS, §GRANTS, §GRANTED-ACT, §EARLY-TICK, §ORDER, §QUIET-LANDING,
# §NOTREADY, §STEP, §TSENTENCE, §CAP, §OWED, §EXEMPT, §REGISTRY, §FOURTH-CALL, §SHARED-NAMES, §APPROVED-BY, §ITEM, §PARTS, §LIMITS-FIRST, §START, §STANDING, §STANDING-CONTROL, §ACTIVE, §HELD-FOR, §CYCLE, §CLOSE-LINE, §CHAIN-LINEAR, §QUEUE-STATUS, §DIAGNOSE, §LOOP-STOP.
# Shard 5; the suite's design is in tests/session-poker.test.sh's header, the shared builders in tests/session-poker.prelude.sh.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/swept-marker.sh"
. "$(dirname "$0")/lib/live-answer.sh"
. "$(dirname "$0")/lib/regression-fixture.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"

# W2_POKER_UNDER_TEST=/tmp/mutant.sh runs the suite against a mutated copy.
POKER="${W2_POKER_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-poker.sh}"

SP_SCR="$BIONIC_SCRIPTS_DIR/payload/scripts"
S46_LIB="$SP_SCR/lib/proof.sh"
S31_STOP_HOOK="${BIONIC_HOOKS_DIR}/stop.sh"
. "$(dirname "$0")/session-poker.prelude.sh"
# Every second opinion a verb asks here is this claude's, first on PATH: it counts each ask and prints the reply file,
# so no case reaches the live model.
OP_DIR="$TMPROOT/opinion"
mkdir -p "$OP_DIR" && printf '#!/bin/sh\necho ask >> "${0%%/*}/count"; cat "${0%%/*}/reply"\n' > "$OP_DIR/claude" && chmod +x "$OP_DIR/claude"
op_reply() { printf '{"result": "%s"}\n' "$1" > "$OP_DIR/reply"; : > "$OP_DIR/count"; }  # <the reply's JSON, quotes escaped>
op_count() { /usr/bin/grep -c . "$OP_DIR/count" 2>/dev/null || :; }
op_reply '{\"ok\": true}'; PATH="$OP_DIR:$PATH"; export PATH
# spoke <repo> <verb>... runs a verb that holds words as the person's, read from SAID_CFG.
spoke() { CLAUDE_CONFIG_DIR="$SAID_CFG" poke "$@"; }
outg() { printf '%s\n' "$OUT" | /usr/bin/grep "$@"; }
# bound <s> sets the poker's bound for a section; unbound puts the one before it back.
bound() { BOUND_WAS="$POKE_BOUND"; POKE_BOUND="$1"; }; unbound() { POKE_BOUND="$BOUND_WAS"; }
# made_repo <label> -> make_repo's path, holding one empty commit.
made_repo() { local r; r="$(make_repo "$1")" && git -C "$r" commit -q --allow-empty -m init && printf '%s' "$r"; }

s31_carry() { s31_stop "$1" "$(s31_transcript "$1" "carry on")"; }
show_out() { printf '%s\n' "$OUT" | tail -"$1" | sed 's/^/    | /'; }  # <lines> -> the last of the run's output, indented
section "§CHECK: current <N> --check runs what current <N> runs before it writes, writes nothing, and answers as the advance would, exiting 0 on either answer"
# fails-when: the check and the advance disagree on a fixture; the check writes a byte anywhere in the
# repository; the check path loses the judge (the mutant below).
bound 180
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
    expect_eq "$label — …and the check's refusal text under its verdict is the advance's, line for line" \
      "$(ck_unpid "$AD_OUT")" "$(printf '%s\n' "$CK_OUT" | tail -n +2 | ck_unpid)"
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
ck_case "CK-7r current 7 from 6, a.test.sh owed by the floor's whole run" 7 6 1 "$(ck_floor "$CK_C" a.test.sh)
$(ck_reads "$CK_C")"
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
poke "$RCK" current 7 --check
expect_eq "CK-u6 …control: current 7 --check on that plan is admitted (exit 0)" "0|poker: current 7 --check: would advance" \
  "$RC|$(printf '%s\n' "$OUT" | head -1)"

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
poke "$RCK" current 7; CK_A7="$RC"
expect_eq "CK-mut2 the mutant flips CK-7r: its check says would advance (exit 0) where the real advance refuses (exit 1)" \
  "0|poker: current 7 --check: would advance|1" "$CK_M7|$CK_A7"
unbound

section "§ROUNDS: decisions put appends a put round to the run's log and decisions rule closes its ask, so the decision is owed from its put to its ruling; each put prints what an hour's wait moves, from the tasks that read it and the longest chain"
# fails-when: a put opens no ask or the ruling leaves it open; the wait line is absent or ignores the chain.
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
RW_T="$CLAUDE_CONFIG_DIR/projects/$(cd "$RW" && pwd -P | sed 's/[^a-zA-Z0-9]/-/g')/$SID.jsonl"; mkdir -p "${RW_T%/*}" "$RW/.bionic/tmp"; : > "$RW/.bionic/tmp/loaded-$SID.state"
jq -nc '{type:"user",isSidechain:false,userType:"external",message:{role:"user",content:"carry on"}}' > "$RW_T"
rw_rule() { poke "$RW" decisions rule D3 --own "$1" --cause c --belongs b --adds 0; }
rw_led() { bash "$SP_SCR/reader.sh" "$PW" ledger "$@"; }
rw_asks() { bash "$SP_SCR/reader.sh" "$PW" asks | sed -n 's/.*|key=\(decide:D[0-9]*\)|.*/\1/p' | tr '\n' ' '; }
poke "$RW" decisions put D3 'the third' --options 2
expect_eq "RD-1 decisions put exits 0 on the bound run" "0" "$RC"
expect_eq "RD-1b …and appends one put round for it to the run's log, the ledger unchanged" "1|2" "$(rw_led D3 | grep -c '|verb=put|')|$(grep -c . "$RW_L")"
RD_PUT="$(rw_asks)"
rw_rule 1; RD_RULED="$(rw_asks)"
poke "$RW" decisions put D3 'the third, again' --options 2; RD_AGAIN="$(rw_asks)"; rw_rule 2
poke "$RW" decisions put D3 'the third, once more' --options 2; rw_rule 3; poke "$RW" decisions put D2 'the second' --options 2
expect_eq "RD-2 a put opens its ask on the register, the verb's ruling closes it, and a second put opens it again" "decide:D3 ||decide:D3 " \
  "$RD_PUT|$RD_RULED|$RD_AGAIN"
poke "$RW" decisions
expect_contains "RD-4 the register still lists the rulings" 'D3 · "3" · orchestrator' "$OUT"
expect_absent "RD-4b …and no put (RD-4 read the same output)" " put" "$OUT"
poke "$RW" decisions put 7 'no number'
expect_eq "RD-5 a put that names no D<n> is refused, no round written" "1|4" "$RC|$(rw_led | grep -c '|verb=put|')"
poke "$RW" decisions put D8 'on the chain' --options 2; RW_ON="$(outg '^wait: ')"
poke "$RW" decisions put D7 'off the chain' --options 2; RW_OFF="$(outg '^wait: ')"
poke "$RW" decisions put D9 'read by none' --options 2; RW_NONE="$(outg '^wait: ')"
expect_contains "WT-1b …and names that task" "T4" "$RW_ON"
expect_contains "WT-3 no task reads it: nothing moves" "nothing moves" "$RW_NONE"
expect_true "WT-4 the put round carries its wait line (WT-1 read it non-empty)" \
  bash -c '[ -n "$1" ] && grep -qF "|wait=$1|" <<< "$2"' _ "${RW_ON#wait: }" "$(rw_led D8)"
rw_table 500; poke "$RW" decisions put D7 'off the chain, now on it' --options 2; RW_FLIP="$(outg '^wait: ')"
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
poke "$R59W" decisions put D1 'the first' T1 --options 2
expect_eq "RD-6 AC-8.1 the put prints what ran at the head: the whole run, the landing with its suites, the state" "2|1" \
  "$(outg -cE "^ran: (whole $S59W_A rc=- owed=a.test.sh|landing $S59W_B row=T1 suites=a.test.sh green)$")|$(outg -c '^ran: state ')"

# fails-when: owed_stops counts a round still open or the tool's own goal ask, or a round's minutes wrong.
RS="$(make_repo stops)"; PS="$(s34_plan "$RS" 4)"
rs_owed() { OWED_ROOT="$RS" OWED_PLAN="$PS" OWED_SID=s1 bash -c '. "$1/roots.sh" && . "$1/owed.sh" && shift && "$@"' _ "$SP_SCR/lib" "$@" 2>/dev/null; }
rs_owed owed_open decide:D1 'the first' 'poker: r1'; rs_owed owed_close decide:D1 ruling
rs_owed owed_open decide:D2 'the second' 'poker: r2'
expect_eq "RD-7 owed_stops over one round ruled and one still open counts the ruled one alone" "1" "$(rs_owed owed_stops "$PS" | cut -f1)"
RS_T=$(($(date +%s) + 3600)); rs_at() { BIONIC_NOW_EPOCH=$((RS_T + $1)) rs_owed "${@:2}"; }
for k in decide:D3:600 gate:push:300 decide:goal:stops:1200; do rs_at 0 owed_open "${k%:*}" t r; rs_at "${k##*:}" owed_close "${k%:*}" ruling; done
expect_eq "RD-8 …and two more ruled, of 10 and 5 minutes, beside a goal ask: three stops, 15 minutes" "3 15" "$(rs_owed owed_stops "$PS" | tr '\t' ' ')"

section "§GRANTS: a decision's ask states its options, a reply may open on its name; decisions rule reads the person's reply to it, and a granted approval keeps the grant's text under its own field"
# fails-when: the ask states an answer twice; the rule takes words, rules with no reply, or on a reply
# naming another decision; an approval is written for another option or the orchestrator's call; the grant's text is
# recorded as the person's word; the ruling prints the reply.
RG="$(make_repo grants)"; PG="$(s34_plan "$RG" 4)"; LG="$(run_log "$PG")"
sed 's/| T1, T2 | 30/| T1, T2, approval:size-room | 30/' "$PG" > "$PG.t"; mv "$PG.t" "$PG"
# Every reply is typed after every ask the section opens, so only the answers decide what a reply answers.
GR_AT=2030-01-01T00:00:00.000Z
gr_put() { LOG_AT=2026-01-01T10:00:00Z poke "$RG" decisions put "$1" 'the room: 1 allow, 2 hold' --holds none --grants "${2:-1=size-room:22,000}" --options 2; GR_P=$RC; }
gr_rule() { spoke "$RG" decisions rule "$@"; printf '%s|%s|%s' "$GR_P" "$RC" "$(grep -c "|ev=approval|key=size-room|.*|via=$1|" "$LG")"; }
gr_typed() { SAID_AT="$GR_AT" said_as typed "$@"; }
gr_ask() { bash "$SP_SCR/reader.sh" "$PG" asks | grep -c 'key=approve:size-room|'; }
# <key> <plan> <root> -> the open ask's answers, `;`-joined, read by lib/owed.sh owed_answers_of
sp_answers() { bash -c '. "$1/owed.sh" >/dev/null 2>&1 && owed_answers_of "$2" "$3" "$4"' _ "$SP_SCR/lib" "$@" | paste -sd';' -; }
gr_answers() { sp_answers "decide:$1" "$PG" "$RG"; }
gr_asked() { OWED_ROOT="$1" OWED_PLAN="$2" OWED_SID="$SID" BIONIC_NOW_EPOCH=1767261600 bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_open --answers "size-room <n>" approve:size-room t r' _ "$SP_SCR/lib"; }
gr_asked "$RG" "$PG"
gr_put D1; GR_ASK="$(gr_ask)"
expect_eq "GR-0 a decision's ask states its option numbers, each once" "1;2" "$(gr_answers D1)"
expect_eq "GR-0b with no reply typed, the rule records nothing and the ask stays open (exit 1)" "0|1|0|0|1" \
  "$(gr_rule D1)|$(grep -c '|d=D1|verb=ruled|' "$LG")|$(gr_answers D1 | grep -c .)"
gr_typed "$RG" 1; GR_M="30000000-0000-4000-8000-$(printf '%012d' "$SAID_N")"
expect_eq "GR-1 the typed 1 rules D1 and writes the approval by the person, their reply its word, the put's text its grant, via D1, which the room reads, both asks closed, the decision's naming the message" "0|0|1|1|1|1|22000 $GIT_AUTHOR_NAME|1|0|1" \
  "$(gr_rule D1)|$(grep -c '|d=D1|verb=put|by=orchestrator|.*|grants=1=size-room:22,000|' "$LG")|$(grep -c "|d=D1|verb=ruled|said=1|message=$GR_M|by=$GIT_AUTHOR_NAME|" "$LG")|$(grep -c "|key=size-room|by=$GIT_AUTHOR_NAME|said=1|grant=22,000|n=22000|via=D1|" "$LG")|$(bash "$SP_SCR/card.sh" size-room "$PG")|$GR_ASK|$(gr_ask)|$(grep -c "|ev=ask|key=decide:D1|.*|message=$GR_M" "$LG")"
gr_put D2; gr_typed "$RG" 2; expect_eq "GR-2 a typed 2 rules D2 and grants nothing" "0|0|0|1" "$(gr_rule D2)|$(grep -c '|d=D2|verb=ruled|said=2|' "$LG")"
# fails-when: a reply naming one decision answers another, or the named form is stated twice.
gr_put D6 '2=size-room:22,000'; gr_put D7
expect_eq "GR-6 D7, put while D6 holds 1 and 2, states each answer once, with its name" "D7: 1;D7: 2" "$(gr_answers D7)"
gr_typed "$RG" 'D7: 1'; GR_6="$(gr_rule D6)"; GR_7="$(gr_rule D7)"
expect_eq "GR-6b \"D7: 1\" answers D7 alone: D6 none (exit 1), D7 ruled and granted (exit 0)" "0|1|0|0|0|1" "$GR_6|$GR_7"
gr_typed "$RG" 'D6: 2'; spoke "$RG" decisions rule D6; GR_6="$RC|$(grep -c '|ev=approval|key=size-room|.*|via=D6|' "$LG")"
expect_eq "GR-6c …and \"D6: 2\" rules D6, granting its option 2, and the ruling prints no reply" "0|1|0" "$GR_6|$(grep -c 'D6: 2' <<< "$OUT")"
expect_contains "GR-6d …the ruling names the option it read (GR-6c read the same output)" "ruled: D6 · option 2" "$OUT"
# fails-when: the room is read from words around the number, or a number passed to the verb.
R7="$(make_repo room)"; P7="$(s34_plan "$R7" 4)"; L7="$(run_log "$P7")"
sed 's/| T1, T2 | 30/| T1, T2, approval:size-room | 30/' "$P7" > "$P7.t"; mv "$P7.t" "$P7"
gr_asked "$R7" "$P7"; spoke "$R7" approve size-room 3000; GR_R="$RC"
gr_typed "$R7" 'room for T9: 3,000'; spoke "$R7" approve size-room; GR_R="$GR_R|$RC|$(grep -c '|key=size-room|' "$L7")"
gr_typed "$R7" 'size-room 3,000'; spoke "$R7" approve size-room
expect_eq "GR-7 approve size-room takes no number, and records the one in the person's answer to its ask: words around it answer nothing, the stated form is taken and read" "2|1|0|0|1|3000 $GIT_AUTHOR_NAME" \
  "$GR_R|$RC|$(grep -c "|key=size-room|by=$GIT_AUTHOR_NAME|said=size-room 3,000|.*n=3000|" "$L7")|$(bash "$SP_SCR/card.sh" size-room "$P7")"
gr_put D3; expect_eq "GR-3 the orchestrator's 1 grants nothing" "0|0|0" "$(gr_rule D3 --own 1 --cause c --belongs b --adds 0)"
gr_put D4; gr_typed "$RG" 1; expect_eq "GR-4 a reply passed to the verb is the usage error (exit 2): nothing ruled" "0|2|0|0" "$(gr_rule D4 1)|$(grep -c '|d=D4|verb=ruled|' "$LG")"
for g in 1=merge-room:5 1=size-room x=size-room:5 '1=size-room:a|b' '1=size-room:room to 22,000' '1=size-room:22,000 characters'; do
  GR_SUM="$(cksum < "$LG")"; gr_put D5 "$g"
  expect_eq "GR-5 a grant malformed or of no approval a row reads ($g) is refused, the log unchanged" "1|1|$GR_SUM" "$RC|$(grep -c -- '--grants takes' <<< "$OUT")|$(cksum < "$LG")"
done

section "§RECOMMEND: a decision put with its recommended option takes yes as that option, and its number alone performs every grant it carries, raises and budgets among them"
# fails-when: the recommended option is not the ask's first answer or yes is not stated; yes or the number performs one
# grant of several, or none; a budget raised by the ruling leaves its ask open; a recommendation no option is is written.
RR="$(make_repo recommend)"; PR="$(s34_plan "$RR" 4)"; LR="$(run_log "$PR")"
sed -e 's/| T1, T2 | 30/| T1, T2, approval:size-room | 30/' -e 's/^parallel-budget: .*/&\noverrun-tests: 3000/' "$PR" > "$PR.t"; mv "$PR.t" "$PR"
rc_put() { LOG_AT=2026-01-01T10:00:00Z poke "$RR" decisions put "$1" 'the budgets' --holds none --options 2 "${@:2}"; }
rc_raise() { grep -c "|ev=raise|allowance=$1|from=[0-9]*|to=$2|by=$GIT_AUTHOR_NAME|said=$3|" "$LR"; }
OWED_ROOT="$RR" OWED_PLAN="$PR" OWED_SID="$SID" BIONIC_NOW_EPOCH=1767261600 bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_open --answers "raise tests to 4000;raise tests to <n>" --proposes budget:tests "budget: tests of T2" q' _ "$SP_SCR/lib"
rc_put D1 --recommends 2 --grants 2=raise:overrun-tests:5,000 --grants 2=raise:fix-cap:6
expect_eq "REC-1 the ask states the recommended option first, then the other, yes and 1 in the name budget:tests left them" \
  "0|2;D1: 1;D1: yes" "$RC|$(sp_answers decide:D1 "$PR" "$RR")"
expect_eq "REC-1b …and the put records each grant" "1" "$(grep -c '|d=D1|verb=put|.*|grants=2=raise:overrun-tests:5,000;2=raise:fix-cap:6|' "$LR")"
SAID_AT="$GR_AT" said_as typed "$RR" 'D1: Yes.'; spoke "$RR" decisions rule D1
expect_eq "REC-2 \"D1: yes\" rules D1 as option 2, raising the tests budget to 5000 and the fix cap to 6, and closes the budget's ask" \
  "0|1|1|1|0" "$RC|$(grep -c '|d=D1|verb=ruled|said=2|' "$LR")|$(rc_raise overrun-tests 5000 2)|$(rc_raise fix-cap 6 2)|$(sp_answers budget:tests "$PR" "$RR" | grep -c .)"
expect_contains "REC-2b …and says each raise it made" "raised: overrun-tests · 3000 to 5000 · via D1" "$OUT"
rc_put D2 --recommends 1 --grants 1=raise:fix-cap:8 --grants 1=size-room:22,000
SAID_AT="$GR_AT" said_as typed "$RR" 1; spoke "$RR" decisions rule D2
expect_eq "REC-3 the recommended number alone performs both grants, a raise and an approval" "0|1|1" \
  "$RC|$(rc_raise fix-cap 8 1)|$(grep -c '|ev=approval|key=size-room|.*|via=D2|' "$LR")"
rc_put D3 --grants 1=size-room:22,000
expect_eq "REC-4 a decision put with no recommendation states no yes" "0|1;2" "$RC|$(sp_answers decide:D3 "$PR" "$RR")"
for g in '--recommends 3' '--recommends x' '--grants 1=raise:overrun-tools:5' '--grants 1=raise:fix-cap:many'; do
  RC_SUM="$(cksum < "$LR")"; rc_put D4 $g
  expect_eq "REC-5 a recommendation no option is, or a raise of no allowance or number ($g), is refused, the log unchanged" "1|$RC_SUM" "$RC|$(cksum < "$LR")"
done

section "§GRANTED-ACT: an option may name an act by the key of its question; ruling that option takes the act once with no question, its record naming the decision, and ruling another option grants nothing"
# fails-when: the granted act asks again, or its record names the latest message and not the decision; the grant is
# taken twice; an act is taken on a ruling of an option that never named it; an act no list allows is put as a grant.
RGA="$(made_repo granted-act)"; GAP="$(s34_plan "$RGA" 4)"; GAL="$(run_log "$GAP")"; git -C "$RGA" branch wave/01-fixture
ga_n() { /usr/bin/grep -cF -- "$1" "$GAL" || :; }
ga_put() { LOG_AT=2026-01-01T10:00:00Z poke "$RGA" decisions put "$1" "$2" --holds none --options 2 --grants "$3"; }
# ga_rule <D<n>> <reply> <at> -> the reply typed at <at>, after every ask, then the ruling; GA_M the reply's id
ga_rule() { SAID_AT="$3" said_as typed "$RGA" "$2"; GA_M="$(printf '30000000-0000-4000-8000-%012d' "$SAID_N")"; spoke "$RGA" decisions rule "$1"; }
ga_put D1 'T5: 1 drop it, 2 keep it' 1=act:drop-T5; GA_P="$RC|$(ga_n '|d=D1|verb=put|')"
ga_rule D1 1 2030-01-01T00:00:00.000Z
expect_eq "GA-1 a put granting act:drop-T5 is written, and ruling its option 1 says the grant" "0|1|0|1" \
  "$GA_P|$RC|$(outg -c 'granted: act:drop-T5 · via D1')"
said_as typed "$RGA" 'thanks, looks good'; spoke "$RGA" task-add T5 --drop
expect_eq "GA-2 the drop is taken on the ruling (exit 0) with no question, its record naming D1 and the ruling's message, not the latest" \
  "0|0|1|0" "$RC|$(outg -c 'Ask them')|$(ga_n "|ev=drop|row=T5|why=T5: 1 drop it, 2 keep it — \"1\"|message=$GA_M|via=D1|")|$(ga_n 'thanks, looks good')"
said_as typed "$RGA" 'order: hold the suites'; spoke "$RGA" order; GA_O="$RC"
said_as typed "$RGA" 'thanks again'; spoke "$RGA" order lift; GA_O="$GA_O $RC"
ga_put D2 'the order: 1 lift it, 2 keep it' 1=act:order-lift; ga_rule D2 'D2: 1' 2030-01-01T00:01:00.000Z
spoke "$RGA" order lift
expect_eq "GA-3 a grant answers the question the act already asked: order lift is taken on D2 (exit 0), naming it" \
  "0 1|0|0|1" "$GA_O|$RC|$(outg -c 'Ask them')|$(ga_n "|ev=order|act=lifted|said=the order: 1 lift it, 2 keep it — \"1\"|message=$GA_M|via=D2|")"
said_as typed "$RGA" 'order: hold them again'; spoke "$RGA" order; GA_O="$RC"
said_as typed "$RGA" 'thanks'; spoke "$RGA" order lift
expect_eq "GA-4 the grant is used once: the next lift asks (exit 1), and one lift names D2" "0|1|1|1" \
  "$GA_O|$RC|$(outg -c 'Ask them: Lift the order')|$(ga_n '|via=D2|')"
ga_put D3 'the run: 1 end it, 2 go on' 1=act:end; ga_rule D3 2 2030-01-01T00:02:00.000Z; GA_R="$RC|$(outg -c 'granted:')"
said_as typed "$RGA" 'ok'; spoke "$RGA" end
expect_eq "GA-5 D3 ruled 2, the option that never named act:end, grants nothing: end asks (exit 1) and the run stands" \
  "0|0|1|1|0" "$GA_R|$RC|$(outg -c 'Ask them: End the run')|$(ga_n '|ev=abandon|')"
for g in 1=act:judge-0123456789ab 1=act:land-T5 1=act:give-order 1=act:give-instruction 1=act:drop-T5:x '1=act:drop T5' 1=act:; do
  GA_SUM="$(cksum < "$GAL")"; ga_put D4 'a grant' "$g"
  expect_eq "GA-6 a grant of an act no list allows, or no key ($g), is refused, the log unchanged" "1|$GA_SUM" "$RC|$(cksum < "$GAL")"
done
expect_contains "GA-6b …and an act no list allows is refused as needing its own question" \
  "needs its own question" "$(ga_put D4 'a grant' 1=act:judge-0123456789ab; printf '%s' "$OUT")"

section "§EARLY-TICK: the tick says CARD-EARLY as advice beside its WAIT lines while an integrate row is open (wave-38 T3; REQ-1 AC-1.2; D20)"
# fails-when: the tick stays silent while a fact fails; it says CARD-EARLY on a settled run, or with no open
# integrate row; its line is not the card's own.
bound 180
et_plan() {
  ck_plan 8 "$1" '| T1 | 4 | build | the x writer | implementor | — | | 30 | REQ-1 | lib/x.sh | — | — | landed |' \
    "| T3 | 8 | integrate | merge into main | orchestrator | approval:release, approval:merge | | 10 | REQ-1 | — | — | — | $2 |"
  [ -z "${3:-}" ] || { /usr/bin/grep -v '^adrs: ' "$PCK" > "$PCK.t" && mv "$PCK.t" "$PCK"; seal_fixture "$PCK"; }
  new_roster "$RCK"
}
ET_CARD="$SP_SCR/card.sh"
et_plan "$CK_GOOD" pending no-document
ET_EARLY="$( ( cd "$RCK" && env CLAUDE_CODE_SESSION_ID="$SID" bash "$ET_CARD" early "$PCK" ) 2>&1 )"
expect_eq "ET-0 precondition: card.sh early names the red check on this plan" "CARD-EARLY — current 7 --check: would refuse" "$ET_EARLY"
forget_digest "$RCK"
poke "$RCK" tick
expect_contains "ET-1 the tick says the card's line as advice, an integrate row open and current 7 --check red" \
  "poker: CARD-EARLY — current 7 --check: would refuse" "$OUT"
expect_contains "ET-1b …beside the integrate row's WAIT line" "poker: WAIT T3" "$OUT"
expect_eq "ET-1c …once" "1" "$(outg -c 'CARD-EARLY')"
et_plan "$CK_GOOD" pending
forget_digest "$RCK"
poke "$RCK" tick
expect_contains "ET-2 on a settled run the tick still says the integrate row's WAIT line" "poker: WAIT T3" "$OUT"
expect_absent "ET-2b …and no CARD-EARLY" "CARD-EARLY" "$OUT"
et_plan "$CK_GOOD" landed no-document
forget_digest "$RCK"
poke "$RCK" tick
expect_contains "ET-3 with no open integrate row the tick still answers" "poker:" "$OUT"
expect_absent "ET-3b …and says no CARD-EARLY, the red check notwithstanding" "CARD-EARLY" "$OUT"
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
# The widths are a gate reading, as the load is: they move no digest, so each tick below forgets it to print in full.
expect_eq "OR-7 precondition: the gate's writer opened three lease files" "3" "$(ls "$BIONIC_GATE_DIR/leases/" | /usr/bin/grep -c '\.lease$' | tr -d ' ')"
OR_N="$(or_ask or:w01:LC)"
expect_eq "OR-7b precondition: the gate answers LC 2 by hand (8 cores at share 80 less the default reserve of 1 is 5.4; a load of 1.0 plus 1.61 a run: 2.61 and 4.22 fit, 5.83 does not) and LB, by the room alone, the same 2" \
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
    "| T3 | 4 | test | a run · point | implementor | T1 | 5 | REQ-x | t.md | pending | |" \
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
  "poker: WIDTH T2,T3,T4,T5 — chain T1→T2→T5 (25 min); waits on a run: T4; split: T2" "$(s47_lines WIDTH)"
OR_R="$(or_room)"; for _ in 1 2; do BIONIC_WATCH_FACTS="$ROR/f" poke "$ROR" tick; done
expect_eq "OR-10b only a pass writes room, once" "|free=1|waiting=4|running=0" "$OR_R|$(or_room)"
expect_regex "OR-10b.a …and the room it wrote carries the width key the pass asked" '^[0-9]+-[0-9]+$' \
  "$(awk -F'|' '$2 == "ev=room" { print $6 }' "$(or_log)" | sed -n '1s/^key=//p')"
forget_digest "$ROR"; BIONIC_PROBE_BUSY_CORES_5M=7.0 poke "$ROR" tick
expect_regex "OR-9b precondition: the gate is full (room=no) on the same plan" '^poker: gate .* room=no ' "$(s47_lines gate)"
expect_eq "OR-9c the gate full and no writer row ready: the width is occupied and the gap 0" \
  "poker: no FILL — width=0 occupied=0 gap=0, and no pending task is ready." "$(or_nofill)"
expect_eq "OR-10c gate full: no WIDTH" "" "$(s47_lines WIDTH)"
BIONIC_WATCH_FACTS="$ROR/f" BIONIC_PROBE_BUSY_CORES_5M=7.0 poke "$ROR" tick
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
RF_TREE="$RRF/.worktrees/01-T1"; RF_BRIEFS="$RRF/.bionic/docs/record/wave-01-fixture/briefs"; RF_RLOG="line/T1-a.test.sh-0123456789ab.log"
poke "$RRF" start T1 first-T1
git -C "$RF_TREE" commit -q --allow-empty -m one
add_row "$RRF" name=first-T1 agent_id=af1 row=T1 plan="$PRF" launched_at="$(iso_ago 600)"
printf 'run/v1|ev=%s|at=%s\n' "dispatch|row=T1|name=first-T1|session=$SID" "$(iso_ago 600)" \
  "ready|row=T1|commit=$(git -C "$RF_TREE" rev-parse HEAD)|tree=$RF_TREE" "$(iso_ago 300)" \
  "returned|row=T1|why=red|detail=$RF_RLOG|log=$RF_RLOG" "$(iso_ago 200)" >> "$RF_LOG"; seal_fixture "$PRF" "$RF_LOG"
rf_back() { /usr/bin/grep -c '|ev=cancel|of=dispatch|row=T1|name=first-T1|' "$RF_LOG"; }
forget_digest "$RRF"; poke "$RRF" tick
expect_eq "OR-11 precondition: the start of the row's first writer made its tree" "wt/01-T1" "$(git -C "$RF_TREE" rev-parse --abbrev-ref HEAD 2>&1)"
expect_eq "OR-11a a writer still up is told its row's return, and the row is not taken back" \
  "poker: RETURNED T1 red $RF_RLOG|0" "$(s47_lines RETURNED)|$(rf_back)"
ack_rows "$RRF" first-T1
forget_digest "$RRF"; poke "$RRF" tick
expect_eq "OR-11b its stop acked, the row goes back once, in its own tree, no return owed, and FILL offers it" \
  "|1|wt/01-T1|poker: FILL T1" "$(s47_lines RETURNED)|$(rf_back)|$(git -C "$RF_TREE" rev-parse --abbrev-ref HEAD 2>&1)|$(or_fill)"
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
# fails-when: a silent row inside its time NOTIFYs; an overdue row with a live carrier or an open request NOTIFYs; a
# carrier or a request of ANOTHER agent masks this row.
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
ql_rows() { printf '%s\n' "$OUT" | sed -n 's/^.*|rows=\([^|]*\).*$/\1/p' | head -1; }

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
ql_sleeper; ql_ready w1 "$QL_CAR"
ql_tick
expect_eq "QL-5c the same overdue row with a live carrier: QUIET, no row named" "QUIET|" "$(ql_decision)|$(ql_rows)"
expect_absent "QL-5d …and no overdue detail is printed" "past declared duration" "$OUT"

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
expect_eq "QL-8 an entry ready queued for w1, naming its session and no carrier: QUIET, no row named — open is present" \
  "QUIET|" "$(ql_decision)|$(ql_rows)"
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
  "NOTIFY|w1" "$(ql_decision)|$(ql_rows)"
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
expect_eq "QL-6c an open gate request for w1 and no carrier: the tick prints QUIET and names no row" "QUIET|" "$(ql_decision)|$(ql_rows)"
ql_clear; ql_ask w2
ql_tick
expect_eq "QL-7 an open request for another agent, w2, masks nothing: w1 is NOTIFY" "NOTIFY|w1" "$(ql_decision)|$(ql_rows)"

# the sleepers and the held requests end here, however the cases above went
for QL_P in $QL_PIDS; do kill "$QL_P" 2>/dev/null; wait "$QL_P" 2>/dev/null; done
ql_clear
unbound

section "§NOTREADY: a row reading an unruled decision or waiting on an open row is not ready: the tick prints its WAIT and offers FILL only for a row that waits on nothing, an open order offers none, and the wall ends the turn"
# fails-when: FILL names T1 or T3; either prints no WAIT; the wall refuses a turn with no row ready; an open order
# leaves a FILL; the tick prints a decline.
NR_REC=".bionic/docs/record/wave-01-fixture/T2-held.md"
RNR="$(make_repo notready)"; new_roster "$RNR"
NR_P="$(s47_plan "$RNR" 8 \
  "| T1 | 4 | build | reads a ruling | implementor | approval:D3 | 10 | REQ-x | payload/a.sh | pending | |" \
  "| T2 | 4 | build | the open row | implementor | — | 10 | REQ-x | $NR_REC, payload/b.sh | active | |" \
  "| T3 | 4 | build | waits on T2 | implementor | T2 | 10 | REQ-x | payload/c.sh | pending | |" \
  "| T4 | 4 | build | waits on nothing | implementor | — | 10 | REQ-x | payload/d.sh | pending | |")"
NR_LOG="$(run_log "$NR_P")"
nr_led() { /usr/bin/grep '^run/v1|ev=stop|' "$NR_LOG" 2>/dev/null | tail -1; }
nr_fill() { outg '^poker: FILL T'; }   # -> the FILL line, never its "FILL —" sentence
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
expect_contains "NR-7b …and no row was ready" "|ready=|" "$(nr_led)"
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

section "§STEP: the approval line alone readies nothing: a plan at current: 2 that carries approved-by: offers no FILL and the wall ends the turn; at current: 4 the same table fills"
# fails-when: at current: 2 the tick prints FILL, the wall refuses, or units_ready names T1; at current: 4 any of
# the three disagrees.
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

section "§TSENTENCE: task-add refuses a Tasks cell with no sentence after its title, or with a backticked one, in the Step-3 card's words"
# fails-when: a verb writes a cell the card would refuse, refuses a cell the card would draw, says other words than the
# card's check, or changes a byte of the plan when it refuses.
bound 180
TS_CARD="$SP_SCR/card.sh"
RTS="$(made_repo tsentence)"
PTS="$(s34_plan "$RTS" 5)"
ts_card_says() {
  bash "$TS_CARD" task-cell "$1" "$2" 2>&1 >/dev/null
}
ts_row() {
  /usr/bin/grep "^| $1 |" "$PTS"
}

ta_add "$RTS" T7 7 doc 'Release the fixture. The fixture ships as one release. The entry names `CHANGELOG.md`.' bionic:implementor 'T5' 30 REQ-1 '—'
expect_eq "TSENT-1 task-add writes a cell that opens on its title and a plain sentence (exit 0)" "0" "$RC"
expect_contains "TSENT-1b …the cell as typed, its detail's backtick too" \
  '| T7 | 7 | doc | Release the fixture. The fixture ships as one release. The entry names `CHANGELOG.md`. |' "$(ts_row T7)"

ta_add "$RTS" T8 7 doc 'Release the fixture.' bionic:implementor 'T5' 30 REQ-1 '—'
TS_WORDS="$(ts_card_says T8 'Release the fixture.')"
expect_eq "TSENT-2 precondition: the card's check refuses that cell with its line" \
  "REFUSED — task T8: no sentence after its title" "$TS_WORDS"
expect_eq "TSENT-2a task-add of a cell with no sentence is refused (exit 1)" "1" "$RC"
expect_contains "TSENT-2b …in the card's words" "$TS_WORDS" "$OUT"
expect_eq "TSENT-2c …and the plan is unchanged" "$(cat "$TMPROOT/s42-before")" "$(cat "$PTS")"

ta_add "$RTS" T8 7 doc 'Release the fixture. The fixture ships `v2` as one release.' bionic:implementor 'T5' 30 REQ-1 '—'
TS_WORDS="$(ts_card_says T8 'Release the fixture. The fixture ships `v2` as one release.')"
expect_eq "TSENT-3 precondition: the card's check refuses that cell with its line" \
  'REFUSED — task T8: the sentence carries a backtick: The fixture ships `v2` as one release.' "$TS_WORDS"
expect_eq "TSENT-3a task-add of a cell whose sentence carries a backtick is refused (exit 1)" "1" "$RC"
expect_contains "TSENT-3b …in the card's words" "$TS_WORDS" "$OUT"
expect_eq "TSENT-3c …and the plan is unchanged" "$(cat "$TMPROOT/s42-before")" "$(cat "$PTS")"

unbound

section "§CAP: task-add refuses a title over the card's cap where it is typed, in the card's words, the born suffix counted"
# fails-when: a verb writes a title the card would refuse, refuses a title the card would draw, says other words than
# the card's check, names only one of two refused cells, or changes a byte of the plan when it refuses.
bound 180
CP_CARD="$SP_SCR/card.sh"
RCP="$(made_repo cap)"
PCP="$(s34_plan "$RCP" 5)"
CP_T30="Thirty columns of title, no more"; CP_T30="${CP_T30:0:30}"
CP_T31="${CP_T30}x"
cp_says() {
  bash "$CP_CARD" task-cell "$1" "$2" 2>&1 >/dev/null
}
cp_row() { /usr/bin/grep "^| $1 |" "$PCP"; }
expect_eq "CAP-0 precondition: the boundary title is 30 columns and the over-long one 31" "30|31" "${#CP_T30}|${#CP_T31}"

ta_add "$RCP" T7 7 doc "${CP_T30}. The fixture ships as one release." bionic:implementor 'T5' 30 REQ-1 '—'
expect_eq "CAP-1 task-add writes a title of exactly 30 columns (exit 0)" "0" "$RC"
expect_contains "CAP-1b …the cell as typed" "| T7 | 7 | doc | ${CP_T30}. The fixture ships as one release. |" "$(cp_row T7)"

CP_CELL="${CP_T31}. The fixture ships as one release."
CP_WORDS="$(cp_says T8 "$CP_CELL")"
expect_eq "CAP-2 precondition: the card's check refuses that cell with the title's length, the cap and the title" \
  "REFUSED — task T8: title is 31 characters, the cap is 30: ${CP_T31}" "$CP_WORDS"
ta_add "$RCP" T8 7 doc "$CP_CELL" bionic:implementor 'T5' 30 REQ-1 '—'
expect_eq "CAP-2a task-add of a 31-column title is refused (exit 1)" "1" "$RC"
expect_contains "CAP-2b …in the card's words" "$CP_WORDS" "$OUT"
expect_eq "CAP-2c …and the plan is unchanged" "$(cat "$TMPROOT/s42-before")" "$(cat "$PCP")"

ta_add "$RCP" T8 7 doc "$CP_CELL" bionic:implementor 'T5' 30 REQ-1 '—' --born 'review S2 on'
expect_eq "CAP-3 task-add of a 31-column title with a born tag is refused all the same (exit 1)" "1" "$RC"
expect_contains "CAP-3b …in the card's words, the title whole" "$CP_WORDS" "$OUT"
expect_eq "CAP-3c …and the plan is unchanged" "$(cat "$TMPROOT/s42-before")" "$(cat "$PCP")"
ta_add "$RCP" T8 7 doc "${CP_T30}. The fixture ships as one release." bionic:implementor 'T5' 30 REQ-1 '—' --born 'review S2 on'
expect_eq "CAP-3d control: the same cell with a 30-column title and the born tag is admitted (exit 0)" "0" "$RC"
CP_BORN_LAST="$(printf '%s\n' "$OUT" | tail -1)"
expect_contains "CAP-3e …with the tag written after the sentence" "| T8 | 7 | doc | ${CP_T30}. The fixture ships as one release. · born: review" "$(cp_row T8)"


section "§OWED: task-add ends on one line naming the task-list entry the turn now owes, by the row's title"
# fails-when: task-add ends on anything but that line, names the entry by anything but the row's title, or says it
# of a refusal.
ta_add "$RCP" T9 7 doc 'Make the entry. The entry is owed the same turn.' bionic:implementor 'T5' 30 REQ-1 '—'
expect_eq "OWED-1 task-add of a row exits 0 and ends on one line naming the task-list entry by its title" \
  "0|poker: task-add — owed: create the task-list entry 7/T9: Make the entry at the end of the list." "$RC|$(printf '%s\n' "$OUT" | tail -1)"
expect_eq "OWED-1b …the line is said once" "1" "$(outg -c 'owed: create the task-list entry')"
expect_eq "OWED-2 a born row (CAP-3d's T8) ends on the same line, its title without the tag" \
  "poker: task-add — owed: create the task-list entry 7/T8: ${CP_T30} at the end of the list." "$CP_BORN_LAST"
ta_add "$RCP" T11 7 doc "${CP_T31}. Over the cap." bionic:implementor 'T5' 30 REQ-1 '—'
expect_eq "OWED-3 a refused task-add says nothing is owed" "1|0" "$RC|$(outg -c 'owed:')"
unbound
section "§EXEMPT: a review-born row inside fix-policy: is exempt from fix-cap:, a promoted or carried one counts, and task-add says which count it applied"
# fails-when: a third row inside the policy is refused at fix-cap: 2; a promoted or a carried row lands uncounted; a
# third counted row lands; the refusal names neither the counted and exempt figures nor its exit; the line task-add
# prints names the wrong count, or none.
bound 180
REX="$(made_repo exempt)"
PEX="$(s34_plan "$REX" 4)"; EX_H="$(git -C "$REX" rev-parse HEAD)"
EX_OWN="record/wave-01-fixture/rev.md"; EX_CARRIED="record/wave-00-prior/critic.md"
mkdir -p "$REX/.bionic/docs/record/wave-01-fixture" "$REX/.bionic/docs/record/wave-00-prior"
printf 'reviewed: %s..%s\nquestion: structure\nresult: fail\nscope: piece\n\nfindings: 3\nfinding: 1 S3 on lib/p1.sh:1 the first promoted defect\nfinding: 2 S3 on lib/p2.sh:1 the second promoted defect\nfinding: 3 S3 on lib/p3.sh:1 the third promoted defect\nshown: 1 cat lib/p1.sh\nshown: 2 cat lib/p2.sh\nshown: 3 cat lib/p3.sh\nsentence: 1 the first defect you meet\nsentence: 2 the second defect you meet\nsentence: 3 the third defect you meet\n' \
  "$EX_H" "$EX_H" > "$REX/.bionic/docs/$EX_OWN"
printf 'reviewed: %s..%s\nquestion: adversarial\nresult: fail\nscope: piece\n\nfindings: 1\nfinding: 1 S2 on lib/c1.sh:1 the carried defect\nshown: 1 cat lib/c1.sh\nsentence: 1 the carried defect reaches you\n' \
  "$EX_H" "$EX_H" > "$REX/.bionic/docs/$EX_CARRIED"
awk '{ print } /^rigor: / && !fm { fm = 1; print "fix-cap: 2"; print "fix-cap-raiser: person" }' "$PEX" > "$PEX.n" && mv "$PEX.n" "$PEX"
for ex_r in "$EX_OWN structure w-rev" "$EX_CARRIED adversarial w-adv"; do set -- $ex_r
  sp_fact "$PEX" "proved: kind=review head=$EX_H at=2026-10-20T00:00:00Z evidence=$1 question=$2 reader=$3 result=fail scope=piece"; done
for ex_i in 1 2 3; do
  printf 'run/v1|ev=finding|ref=%s#%s|to=fix|by='"$GIT_AUTHOR_NAME"'|words=fix it in this wave|why=the user ruled it|at=2026-10-20T01:00:00Z\n' "$EX_OWN" "$ex_i"
done >> "$(plan_fixture_log "$PEX")"
seal_fixture "$PEX" "$(plan_fixture_log "$PEX")"
ex_add() {
  ta_add "$REX" "$1" 4 build "Fix $1. The defect is gone." bionic:implementor '—' 30 REQ-1 "$2" --born "$3"
}
ex_born_line() { outg 'is review-born' || :; }
ex_mark() { bash -c '. "$1/units.sh" >/dev/null 2>&1; _units_born_facts "$2"' _ "$SP_SCR/lib" "$PEX" | awk -F'\t' -v r="$1" '$1 == r { print "born: " $2 ($3 != "" ? " of=" $3 : "") ($4 != "" ? " promoted" : "") }'; }
expect_eq "EX-0 precondition: the plan reads fix-cap: 2 and no fix-policy: (the default, S1,S2-on), and both findings are read" \
  "2||3|1" "$(sed -n 's/^fix-cap: //p' "$PEX")|$(sed -n 's/^fix-policy: //p' "$PEX")|$(/usr/bin/grep -c '^finding: ' "$REX/.bionic/docs/$EX_OWN")|$(/usr/bin/grep -c '^finding: ' "$REX/.bionic/docs/$EX_CARRIED")"

ex_add T6 lib/e6.sh 'review S2 on'
expect_eq "EX-1 the first row born review S2 on lands (exit 0)" "0" "$RC"
expect_contains "EX-1b …and says it was exempt under the policy (AC-1.3)" " · exempt under fix-policy: S1,S2-on" "$(ex_born_line)"
ex_add T7 lib/e7.sh 'review S2 on'
expect_eq "EX-2 the second lands (exit 0)" "0" "$RC"
ex_add T8 lib/e8.sh 'review S2 on'
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
expect_eq "EX-3 the third born review S2 on row lands at fix-cap: 2 (exit 0): inside fix-policy: it is exempt (AC-1.1)" "0" "$RC"
EX_LINE="$(ex_born_line)"
expect_contains "EX-3b …its line ends exempt under fix-policy: S1,S2-on (AC-1.3)" " · exempt under fix-policy: S1,S2-on" "$EX_LINE"
expect_absent "EX-3c …and names no count of the cap for an exempt row (AC-1.3)" "of cap" "$EX_LINE"
expect_eq "EX-3d …its born event carries the plain rating" "born: review S2 on" "$(ex_mark T8)"

ex_add T9 lib/c1.sh "$EX_CARRIED#1"
expect_eq "EX-4 a finding carried from another plan's record lands, counted (exit 0)" "0" "$RC"
expect_contains "EX-4b …its line ends counted 1 of 2 (AC-1.3)" " · counted 1 of 2" "$(ex_born_line)"
expect_eq "EX-4c …its born event names the carried record" "born: review S2 on of=$EX_CARRIED#1" "$(ex_mark T9)"
ex_add T10 lib/p1.sh "$EX_OWN#1"
expect_eq "EX-5 a finding rated S3 on that the person moved to fix lands, counted (exit 0)" "0" "$RC"
expect_contains "EX-5b …its line ends counted 2 of 2 (AC-1.3)" " · counted 2 of 2" "$(ex_born_line)"
expect_eq "EX-5c …its born event says it was promoted" "born: review S3 on of=$EX_OWN#1 promoted" "$(ex_mark T10)"
ex_add T11 lib/p2.sh "$EX_OWN#2"
expect_eq "EX-6 a third counted row, promoted from S3 on, is refused at fix-cap: 2 (exit 1) (AC-1.2)" "1" "$RC"
expect_contains "EX-6b …the refusal names the counted and exempt figures and its exit" \
  "task-add refused — rows born of a review or of the orchestrator's own call: 2 of cap 2 are counted (3 exempt under fix-policy: S1,S2-on); T11 stands in the plan unborn, the person's to remove; this finding goes to the review findings disposition, or the person raises the cap: set fix-cap=3 at the card." "$OUT"
expect_eq "EX-6c …and the plan is unchanged across it" "$(cat "$TMPROOT/s42-before")" "$(cat "$PEX")"
ex_add T11 lib/e11.sh 'review S1 off'
expect_eq "EX-7 control: with the cap full, a row born review S1 off still lands (exit 0): S1 is inside the policy at either reach" "0" "$RC"
expect_contains "EX-7b …exempt" " · exempt under fix-policy: S1,S2-on" "$(ex_born_line)"
xr_log() { log_untag < "$(plan_fixture_log "$PEX")"; }
xr_raises() { xr_log | /usr/bin/grep '|ev=raise|' | sed 's/|at=.*$//' || :; }
xr_asks() { xr_log | /usr/bin/grep -c '|ev=ask|' || :; }
xr_born_n() { xr_log | /usr/bin/grep -c "|ev=born|row=$1|" || :; }
xr_unborn_n() { xr_log | /usr/bin/grep -c "|ev=unborn|row=$1|" || :; }
xr_why() {  # <id> <born> <why> -> OUT, RC: the add again, with its reason, the row's lines pasted as a short row's refusal prints them
  poke "$REX" task-add "$1" --born "$2" --why "$3"
  [ "$RC" = 1 ] && [ "${OUT/ is short /}" != "$OUT" ] || return 0
  ta_put "$(sed -n 's/^plan=//p' "$(marker_of "$REX")")" "$(outg '^| T')"; poke "$REX" task-add "$1" --born "$2" --why "$3"
}
XR_WHY="the cap is full and this finding is owed a fix before the release"
xr_own() { TA_PASTE=1 ta_add "$REX" "$1" 4 build "Fix $1. The defect is gone." bionic:implementor '—' 30 REQ-1 lib/e6.sh --born own; }
xr_set() { awk -v v="$1" '/^fix-cap-raiser: / { next } { print } /^fix-cap: / && v != "" { print "fix-cap-raiser: " v }' "$PEX" > "$PEX.n" && mv "$PEX.n" "$PEX"; }
xr_card() {
  awk '/^## (SDLC State|Tasks)/ && !g { print "## Goal\n\nA fixture goal.\n"; g = 1 } { print }' "$PEX" > "${PEX%.plan.md}.card.plan.md"
  bash "$SP_SCR/card.sh" step0 "${PEX%.plan.md}.card.plan.md" 2>&1 | /usr/bin/grep 'fix-cap-raiser' || :
}
xr_own T12
expect_eq "XR-1 with fix-cap-raiser: person, a row born own past the cap is refused as ever (exit 1), no raise written" "1|" "$RC|$(xr_raises)"
expect_contains "XR-1b …naming the count and the person's raise" "born: own is past fix-cap: 2 of cap 2 rows are counted" "$OUT"
xr_set ""
expect_contains "XR-2 the card draws the raiser as the orchestrator when the plan sets none" "orchestrator" "$(xr_card)"
ex_add T13 lib/p2.sh "$EX_OWN#2"
expect_eq "XR-3a AC-16.1 a raise of the cap with no --why is refused (exit 1), and no raise and no born event is written" "1||0" "$RC|$(xr_raises)|$(xr_born_n T13)"
expect_contains "XR-3a2 …the refusal names the raise and the --why that gives its reason" "a raise of fix-cap says why: task-add T13 --born" "$OUT"
expect_contains "XR-3a3 …and says the row stands unborn" "T13 stands in the plan unborn" "$OUT"
xr_why T13 "$EX_OWN#2" "$XR_WHY"
expect_eq "XR-3 AC-16.1 with no fix-cap-raiser: line, a row born of a review finding past the cap lands with its --why (exit 0), the cap raised once, the reason on the raise's event, no ask opened" \
  "0|run/v1|ev=raise|allowance=fix-cap|from=2|to=3|by=orchestrator|row=T13|why=$XR_WHY|adds=30|0" "$RC|$(xr_raises)|$(xr_asks)"
expect_contains "XR-3b …its line says the count and the raise" " · counted 3 of 3" "$(ex_born_line)"
xr_own T14
expect_eq "XR-4a AC-16.1 a row born own past the cap is refused the same way without its --why (exit 1): the log still holds the one raise, and no born event for T14" \
  "1|1|0" "$RC|$(xr_raises | /usr/bin/grep -c .)|$(xr_born_n T14)"
xr_why T14 own "$XR_WHY"
expect_eq "XR-4 a row born own past the cap lands the same way with its --why (exit 0), the cap raised again from where it stood, each raise holding its reason" \
  "0|run/v1|ev=raise|allowance=fix-cap|from=2|to=3|by=orchestrator|row=T13|why=$XR_WHY|adds=30
run/v1|ev=raise|allowance=fix-cap|from=3|to=4|by=orchestrator|row=T14|why=$XR_WHY|adds=30|0" "$RC|$(xr_raises)|$(xr_asks)"
xr_set person
ex_add T15 lib/p3.sh "$EX_OWN#3"
expect_eq "XR-5 with fix-cap-raiser: person again, a review-born row past the cap is refused (exit 1) and raises nothing more" "1|2" "$RC|$(xr_raises | /usr/bin/grep -c .)"
expect_contains "XR-5b …naming the count against the cap the last raise left" "4 of cap 4 are counted" "$OUT"
expect_contains "XR-5c …and the card draws the person" "person" "$(xr_card)"
xr_set anyone
ex_add T15 lib/p3.sh "$EX_OWN#3"
xr_why T15 "$EX_OWN#3" "$XR_WHY"
expect_eq "XR-6 any other value reads as the orchestrator: the row lands with its --why (exit 0), the cap raised from 4 to 5" "0|1" "$RC|$(xr_raises | /usr/bin/grep -c "from=4|to=5|by=orchestrator|row=T15|why=$XR_WHY|adds=30\$")"
RT_N="$(xr_born_n T6)"
ex_add T6 lib/e6.sh 'review S2 on'
expect_eq "RT-1 AC-22.1 task-add on a row already registered is refused (exit 1) and the log still holds its one born line, and no unborn event" "1|1|1|0" "$RT_N|$RC|$(xr_born_n T6)|$(xr_unborn_n T6)"
expect_contains "RT-1b …naming the row as registered already" "T6 is registered already" "$OUT"
expect_contains "RT-1c …and saying to change it with plan-amend" "plan-amend" "$OUT"
unbound

section "§REGISTRY: the per-file cap does not count a file every test row must touch, and still counts any other; the person's reply to the fourth fix's ask admits a fourth"
# fails-when: a fourth review-born row touching tests/CENSUS.md is refused as a fourth fix on it, or a fourth row on an
# ordinary shared path is admitted, or its refusal names another path; the refusal opens no ask stating its answer; a
# ruling is taken with no reply, on words not its answer, or with no ask open; the born event drops the reply or who
# ruled, or the ask is closed without the message.
bound 180
for RG_I in 1 2 3; do ex_add T2$RG_I "tests/CENSUS.md,lib/r$RG_I.sh,lib/shared.sh" 'review S2 on'; done
ex_add T24 "tests/CENSUS.md,lib/r4.sh" 'review S2 on'
expect_eq "RG-1 a fourth born row touching tests/CENSUS.md, three rows already fixing it, is admitted (exit 0)" "0" "$RC"
ex_add T25 "tests/CENSUS.md,lib/shared.sh" 'review S2 on'
expect_eq "RG-2 control: a fourth on lib/shared.sh, three rows already fixing it, is refused (exit 1)" "1" "$RC"
expect_contains "RG-2b …naming lib/shared.sh and the three rows" "a fourth fix on lib/shared.sh: T21, T22, T23 already fix it" "$OUT"
rg_ask() { sp_answers "fourth-fix:$1" "$PEX" "$REX"; }
RG_A="$(rg_ask T25)"
expect_eq "RG-2c …and it asks the person: the ask fourth-fix:T25 is open proposing the fix, which yes takes, and the refusal prints its reply line" "approved;yes|1" \
  "$RG_A|$(printf '%s' "$OUT" | /usr/bin/grep -cF 'Reply "approved" or "yes".')"
rg_ruled() { spoke "$REX" task-add "$1" --born 'review S2 on' --ruled "${@:2}"; }
rg_born() { log_untag < "$(plan_fixture_log "$PEX")" | /usr/bin/grep -c "ev=born|row=$1|"; }
rg_ruled T25
expect_eq "RG-3 --ruled with no reply typed is refused (exit 1), nothing born, the ask open" "1|0|1" "$RC|$(rg_born T25)|$(rg_ask T25 | grep -c .)"
RG_AT=2030-01-01T00:00:00.000Z
SAID_AT="$RG_AT" said_as typed "$REX" 'yes, fix shared.sh a fourth time'; rg_ruled T25
expect_eq "RG-3b …and so are words that are not its answer" "1|0" "$RC|$(rg_born T25)"
SAID_AT="$RG_AT" said_as typed "$REX" 'Yes'; RG_M="30000000-0000-4000-8000-$(printf '%012d' "$SAID_N")"; rg_ruled T25
expect_eq "RG-4 the person's yes rules the fourth fix: born (exit 0), the ask closed naming the message" "0|1|0|1" \
  "$RC|$(rg_born T25)|$(rg_ask T25 | grep -c .)|$(grep -c "|ev=ask|key=fourth-fix:T25|.*|message=$RG_M" "$(plan_fixture_log "$PEX")")"
expect_contains "RG-4b …its born event carries who ruled and the answer proposed" "|by=$GIT_AUTHOR_NAME|ruled=approved|" "$(log_untag < "$(plan_fixture_log "$PEX")" | /usr/bin/grep 'ev=born|row=T25|')"
rg_ruled T26 'yes'
expect_eq "RG-4c --ruled takes no words: the usage error (exit 2)" "2" "$RC"
ex_add T26 lib/shared.sh 'review S2 on'; RG_L="$(plan_fixture_log "$PEX")"
/usr/bin/grep -v '|key=fourth-fix:T26|' "$RG_L" > "$RG_L.t" && mv "$RG_L.t" "$RG_L"; seal_fixture "$PEX" "$RG_L"; rg_ruled T26
expect_eq "RG-5 a ruling with no ask of the row open is refused (exit 1), saying to ask first" "1|0|1" "$RC|$(rg_born T26)|$(printf '%s' "$OUT" | /usr/bin/grep -c 'ask first')"
unbound

section "§FOURTH-CALL: a fourth fix on one file is registered on the orchestrator's call once the second opinion is asked, and the tool still says it is the fourth"
# FIXTURE FIDELITY: §REGISTRY's plan, where T21, T22, T23 and T25 fix lib/shared.sh; the real verb; the stub claude above.
# fails-when: a fourth fix with neither a call nor a ruling is born, or its refusal does not name --call; a call is taken
# with no cause, or beside a ruling; an objection is passed over with no --kept; a call is taken with no opinion asked,
# is not recorded as a ruling of its row with its cause, belongs and words, or the line saying it is a fourth fix is gone.
bound 180
FC_CALL='the shared helper is split, so each caller owns its part'
fc_call() { poke "$REX" task-add "$1" --born 'review S2 on' --call "$FC_CALL" --cause 'four fixes on one helper' --belongs 'lib/shared.sh' "${@:2}"; }
fc_log() { log_untag < "$(plan_fixture_log "$PEX")"; }
fc_born() { fc_log | /usr/bin/grep -c "ev=born|row=$1|" || :; }
fc_ruling() { fc_log | /usr/bin/grep -E "ev=ruling\|id=[^|]*\|row=$1\|" || :; }
op_reply '{\"ok\": true}'
ex_add T27 lib/shared.sh 'review S2 on'
expect_eq "FC-1 a fourth fix with neither a call nor a ruling is refused (exit 1): nothing born, no opinion asked" "1|0|0" "$RC|$(fc_born T27)|$(op_count)"
expect_contains "FC-1b …naming the file and every row that fixes it" "a fourth fix on lib/shared.sh: T21, T22, T23, T25 already fix it" "$OUT"
expect_contains "FC-1c …and the call that registers it" "--call '<what changed in the approach>' --cause '<why>' --belongs '<where>'" "$OUT"
expect_absent "FC-1d …and asks no one to stop the run" "stop the run" "$OUT"
poke "$REX" task-add T27 --born 'review S2 on' --call "$FC_CALL" --belongs 'lib/shared.sh'
expect_eq "FC-2 --call with no --cause is the usage error (exit 2): nothing born, no opinion asked" "2|0|0" "$RC|$(fc_born T27)|$(op_count)"
fc_call T27 --ruled
expect_eq "FC-2b --call beside --ruled is the usage error (exit 2): one of them admits the fourth fix" "2|0|0" "$RC|$(fc_born T27)|$(op_count)"
op_reply '{\"ok\": false, \"reason\": \"split the helper before the fourth fix\"}'
fc_call T27
expect_eq "FC-3 the second opinion objects: refused (exit 1), nothing born, the opinion asked once and recorded as an objection" "1|0|1|1" \
  "$RC|$(fc_born T27)|$(op_count)|$(fc_log | /usr/bin/grep -c '|ev=opinion|.*|answer=object|' || :)"
expect_contains "FC-3b …saying the objection and how to keep the call" "keep it with --kept" "$OUT"
op_reply '{\"ok\": true}'
fc_call T27 --kept 'the split is the next wave'
expect_eq "FC-4 the call kept over the objection: born (exit 0), no opinion asked again" "0|1|0" "$RC|$(fc_born T27)|$(op_count)"
expect_contains "FC-4b …its ruling names the objection kept and why" "|answer=object|kept=over-objection|fallback=the split is the next wave|" "$(fc_ruling T27)"
ex_add T28 lib/shared.sh 'review S2 on'
op_reply '{\"ok\": true}'
fc_call T28
expect_eq "FC-5 a fourth fix on the orchestrator's call, the opinion passing: born (exit 0), the opinion asked once" "0|1|1" "$RC|$(fc_born T28)|$(op_count)"
expect_contains "FC-5b …the tool still says it is a fourth fix on the file" "T28 is a fourth fix on lib/shared.sh: T21, T22, T23, T25, T27 already fix it" "$OUT"
expect_regex "FC-5c …and the call is one ruling of the row, written as a fourth fix's: its cause, where it belongs, the opinion's answer and the call's words" \
  "\|row=T28\|writer=-\|recorded=[0-9]+\|cause=four fixes on one helper\|belongs=lib/shared.sh\|adds=30\|opinion=o[^|]+\|answer=pass\|by=fourth-fix\|text=$FC_CALL\|" "$(fc_ruling T28)"
unbound

section "§SHARED-NAMES: a fix says which shared functions it changes, or none, and is born only when its Files hold every file that uses each"
# FIXTURE FIDELITY: a committed tree where lib/shared.sh defines shared_fn, lib/a.sh:3 and lib/b.sh:7 call it, lib/c.sh
# holds only shared_fn_x, and a tracked record under the docs root names it; the real verb; a review rating as the birth.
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
PSN="$(s34_plan "$RSN" 4)"
sn_add() { ta_add "$RSN" "$1" 4 build "Fix $1. The defect is gone." bionic:implementor '—' 30 REQ-1 "$2" ${3:+--born "$3"}; }
sn_born() { log_untag < "$(plan_fixture_log "$PSN")" | /usr/bin/grep -c "ev=born|row=$1|" || :; }
sn_unborn() { log_untag < "$(plan_fixture_log "$PSN")" | /usr/bin/grep -c "ev=unborn|row=$1|" || :; }
expect_eq "SN-0 precondition: git finds shared_fn as a whole word in lib/shared.sh:1, lib/a.sh:3, lib/b.sh:7 and the docs-root record, and nowhere else" \
  "$(printf '%s\n' .bionic/docs/record/wave-01-fixture/notes.md:1 lib/a.sh:3 lib/b.sh:7 lib/shared.sh:1)" \
  "$(git -C "$RSN" grep -n -w shared_fn | cut -d: -f1,2)"

TA_CHANGES=- sn_add T7 lib/shared.sh 'review S2 on'
expect_eq "SN-1 AC-1.1 a review-born fix whose section states no changes line is refused (exit 1): nothing born, one unborn event" "1|0|1" "$RC|$(sn_born T7)|$(sn_unborn T7)"
expect_contains "SN-1b …naming the line that names the shared functions" "changes: <function>[, <function>]" "$OUT"
expect_contains "SN-1c …and the line that says it changes none" "changes: none" "$OUT"
TA_CHANGES='shared_fn and the rest' sn_add T7 lib/shared.sh 'review S2 on'
expect_eq "SN-2 a changes line that is neither none nor a list of function names is refused (exit 1), nothing born" "1|0" "$RC|$(sn_born T7)"
expect_contains "SN-2b …quoting the line it read" "changes: shared_fn and the rest" "$OUT"
TA_CHANGES='shared_fx' sn_add T8 lib/shared.sh 'review S2 on'
expect_eq "SN-3 a name no tracked file holds is refused as a misspelling (exit 1), nothing born" "1|0" "$RC|$(sn_born T8)"
expect_contains "SN-3b …naming it" "no tracked file outside the docs root holds shared_fx" "$OUT"
TA_CHANGES='shared_fn' sn_add T9 'lib/shared.sh, lib/a.sh' 'review S2 on'
expect_eq "SN-4 AC-1.2 a fix naming shared_fn whose Files lack lib/b.sh is refused (exit 1), nothing born" "1|0" "$RC|$(sn_born T9)"
expect_contains "SN-4b …naming lib/b.sh and the use there by line" "lib/b.sh (shared_fn at lib/b.sh:7)" "$OUT"
SN_MISSING="$(printf '%s\n' "$OUT" | sed -n 's/.*Files do not hold: //p')"
expect_eq "SN-4c …and the list of files it lacks is lib/b.sh alone: not lib/a.sh, which the Files hold, not lib/c.sh's longer word, not the docs root's record" \
  "lib/b.sh (shared_fn at lib/b.sh:7)" "${SN_MISSING%%;*}"
TA_CHANGES='shared_fn' sn_add T9 'lib/shared.sh, lib/a.sh, lib/b.sh' 'review S2 on'
expect_eq "SN-5 the same fix with lib/b.sh added to its Files is born (exit 0)" "0|1" "$RC|$(sn_born T9)"
TA_CHANGES='`shared_fn`, other_fn' sn_add T10 'lib/*.sh' 'review S2 on'
expect_eq "SN-6 two names, backticked or not, are each covered by a glob: born (exit 0)" "0|1" "$RC|$(sn_born T10)"
sn_add T11 lib/o.sh 'review S2 on'
expect_eq "SN-7 a fix saying changes: none is born with no search asked of it (exit 0)" "0|1" "$RC|$(sn_born T11)"
TA_CHANGES=- sn_add T12 lib/o.sh
expect_eq "SN-8 a row added after the approval and born of no review states no changes line and is born all the same (exit 0)" "0|1" "$RC|$(sn_born T12)"
unbound

section "§APPROVED-BY: approve plan reads the person's answer to its ask, records it with the message's identity, once (REQ-9 AC-9.2)"
# fails-when: approve takes the person's words on the command; it records an answer typed before its ask, a message
# that is no stated answer, or one a program sent; it prints the person's words; the approval or the ask's close omits
# the message; an approval refused after the read closes the ask or uses the message; a step's is refused; it is given twice.
bound 180
RAB="$(made_repo approved-by)"
PAB="$(s34_plan "$RAB" 3)"; L5="$(plan_fixture_log "$PAB")"; /usr/bin/grep -v 'ev=approval' "$L5" > "$L5.t" && mv "$L5.t" "$L5"; plan_fixture_criteria >> "$PAB"; seal_fixture "$PAB" "$L5"
ab_k() { log_untag < "$(run_log "$PAB")" 2>/dev/null | /usr/bin/grep "^run/v1|ev=$1"; }
ab_said() { printf '%s' "$1" | /usr/bin/grep -q "$2" && echo yes || echo no; }
ab_at() { bash -c '. "$1/proof.sh" && proof_step_event "$2" "$3"' _ "${S46_LIB%/*}" "$PAB" "$1"; }
ab_open() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; OWED_ROOT="$2" OWED_PLAN="$3" owed_list | cut -f1' _ "${S46_LIB%/*}" "$RAB" "$PAB" | /usr/bin/grep -cx "$1"; }
# ab_ask <n>…: each step's card ask, answered `approved`, at AB_T (default 10:00).
ab_ask() { local n d; for n in "$@"; do d="$PAB"; case "$n" in 1) d="${PAB%/plans/*}/specs/epic-99-fixture/wave-01-fixture.requirements.md" ;; 2) d="${PAB%/plans/*}/specs/epic-99-fixture/wave-01-fixture.spec.md" ;; esac
  OWED_ROOT="$RAB" OWED_SID="$SID" OWED_PLAN="$PAB" BIONIC_NOW_EPOCH="${AB_T:-1767261600}" bash -c '. "$1" && owed_open --answers approved "approve:step$2" t q "$3"' _ "${S46_LIB%/*}/owed.sh" "$n" "$(cksum < "$d")"; done; }
ab_at 3; spoke "$RAB" approve plan 'approved'
expect_eq "AB-0 approve given the reply is refused (exit 2), naming where the reply is read; nothing appended" "2|yes|0" "$RC|$(ab_said "$OUT" 'read from the conversation')|$(ab_k 'approval|key=step3|' | grep -c .)"
SAID_AT=2026-01-01T10:05:00.000Z said_as typed "$RAB" approved
for k in 'plan step3' 'step0 step0'; do read -r AN_N AN_C <<< "$k"; spoke "$RAB" approve "$AN_N"
  expect_eq "AN-1 with its card never drawn, approve $AN_N on an answer the person typed is refused (exit 1), naming the card that asks it; nothing appended" "1|yes|0" \
    "$RC|$(ab_said "$OUT" "card.sh $AN_C.* opens it")|$(ab_k approval | grep -c .)"; done
AB_T=1767262200 ab_ask 3
spoke "$RAB" approve plan; AU="$RC|$(ab_k 'approval|key=step3|' | grep -c .)"
SAID_AT=2026-01-01T10:12:00.000Z said_as sdk "$RAB" approved; SAID_AT=2026-01-01T10:13:00.000Z said_as typed "$RAB" 'zebra-17, hold on'
spoke "$RAB" approve plan; AU="$AU|$RC|$(ab_k 'approval|key=step3|' | grep -c .)|$(ab_said "$OUT" 'no answer to approve:step3 yet')|$(ab_said "$OUT" zebra-17)"
expect_eq "AU-1 an answer typed before the ask, then one a program sent and a message that is no answer: refused (exit 1) each, nothing appended, the person's words printed nowhere" "1|0|1|0|yes|no" "$AU"
SAID_AT=2026-01-01T10:15:00.000Z said_as typed "$RAB" approved; AB_ID="$(printf '30000000-0000-4000-8000-%012d' "$SAID_N")"
cp "$PAB" "$TMPROOT/pab.drawn"; printf '\n## Added after the card\n' >> "$PAB"; spoke "$RAB" approve plan
expect_eq "AB-R a plan changed since its card, refused after the answer is read (exit 1): nothing appended, the ask open and the message named by no close" "1|0|1|0" \
  "$RC|$(ab_k 'approval|key=step3|' | grep -c .)|$(ab_open approve:step3)|$(ab_k ask | grep -c "|message=$AB_ID|")"
cp "$TMPROOT/pab.drawn" "$PAB"; AB_BEFORE="$(cat "$PAB")"; spoke "$RAB" approve plan
expect_eq "AB-1 approve plan appends one approval (exit 0), the plan unchanged, and says so" "0|1|yes|yes" "$RC|$(ab_k 'approval|key=step3|' | grep -c .)|$([ "$AB_BEFORE" = "$(cat "$PAB")" ] && echo yes || echo no)|$(ab_said "$OUT" 'approved by '"$GIT_AUTHOR_NAME"'')"
AB_V="$(sed -n 's/^ *"version": *"\([^"]*\)".*/\1/p' "${BIONIC_HOOKS_DIR}/../payload/.claude-plugin/plugin.json" | head -1)"
expect_regex "AB-1b …the git user, the answer read, the message's identity, the sum of the text it approved, the tool's version, an ISO-UTC instant" '^run/v1\|ev=approval\|key=step3\|by='"$GIT_AUTHOR_NAME"'\|said=approved\|message='"$AB_ID"'\|sum='"$(cksum < "$PAB")"'\|v='"${AB_V//./\\.}"'\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' "$(ab_k 'approval|key=step3|')"
expect_eq "AB-1c …and the ask's close names that message" "0|1" "$(ab_open approve:step3)|$(ab_k 'ask|key=approve:step3|' | grep -c "|reply=approve plan|message=$AB_ID|")"
ab_at 3; AB_BEFORE="$(cat "$PAB")"; spoke "$RAB" approve plan
expect_eq "AB-3 a second approve plan over the unchanged plan answers already done (exit 0), the plan unchanged and nothing appended" "0|yes|1|yes" "$RC|$([ "$AB_BEFORE" = "$(cat "$PAB")" ] && echo yes || echo no)|$(ab_k 'approval|key=step3|' | grep -c .)|$(ab_said "$OUT" 'already done')"
printf '\n## A section added after approval\n' >> "$PAB"; BIONIC_NOW_EPOCH=1767262800 poke "$RAB" plan-amend; SAID_AT=2026-01-01T10:21:00.000Z said_as typed "$RAB" approved
spoke "$RAB" approve plan
expect_eq "AB-4 AC-21.2 the approval of an amendment, shown by plan-amend, holds the tool's version too, as AB-1b's does (exit 0)" "0|1" \
  "$RC|$(ab_k 'approval|key=step3|' | /usr/bin/grep -c "|via=amend|.*|v=$AB_V|at=")"
AS=""; for k in 0 1 2; do AB_T=1767263400 ab_ask "$k"; SAID_AT=2026-01-01T10:31:00.000Z said_as typed "$RAB" approved; spoke "$RAB" approve "step$k"; AS="$AS$RC|"; done
expect_eq "AS-1 each step's approval, its card drawn and answered, is taken (exit 0)" "0|0|0|" "$AS"
AS="$(ab_k 'approval|key=step1|')"; expect_eq "AS-2 …each under its own key, the git user, the answer and its message, the plan's sum, its requirements' sum and the version, step1's ask closed at its instant naming that message and the word typed" \
  "run/v1|ev=approval|key=step1|by=$GIT_AUTHOR_NAME|said=approved|message=$(printf '30000000-0000-4000-8000-%012d' $((SAID_N - 1)))|sum=$(cksum < "$PAB")|doc=$(cksum < "${PAB%/plans/*}/specs/epic-99-fixture/wave-01-fixture.requirements.md")|v=$AB_V|1" \
  "${AS%|at=*}|$(ab_k "ask|key=approve:step1|reply=approve step1|message=$(printf '30000000-0000-4000-8000-%012d' $((SAID_N - 1)))|typed=approved|${AS##*|}" | grep -c .)"
spoke "$RAB" approve step1; expect_eq "AS-3 a second approve step1 over its unchanged requirements answers already done (exit 0), nothing appended" "0|1|yes" "$RC|$(ab_k 'approval|key=step1|' | grep -c .)|$(ab_said "$OUT" 'already done')"
# fails-when: a step whose requirements changed with the plan file untouched answers already done, its card opens no new
# ask, an answer typed before that ask records it, or an approval that names no sum of its own document is asked again.
RAT="$(made_repo again-step)"; ATP="$(s34_plan "$RAT" 1)"; ATR="${ATP%/plans/*}/specs/epic-99-fixture/wave-01-fixture.requirements.md"; ATL="$(run_log "$ATP")"
/usr/bin/grep -v 'ev=approval' "$ATL" > "$ATL.t" && mv "$ATL.t" "$ATL"; seal_fixture "$ATP" "$ATL"
printf '%s\n' '# requirements' '' '## Goal' '' 'A goal.' '' '## Not Doing' '' '- Nothing.' '' '## Requirements and acceptance criteria' '' \
  '### REQ-1 — one' '' 'It holds.' '' 'provenance: user 2026-10-13 "do it"' '- AC-1.1 the criterion. Fails when: it does not hold.' > "$ATR"
at_card() { (cd "$RAT" && env CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_CONFIG_DIR="$SAID_CFG" BIONIC_NOW_EPOCH="$1" bash "$SP_SCR/card.sh" step1 "$ATR" >/dev/null 2>&1); }
at_n() { log_untag < "$(run_log "$ATP")" 2>/dev/null | /usr/bin/grep -c "^run/v1|ev=approval|key=${2:-step1}|${1:-}" || :; }
at_open() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; OWED_ROOT="$2" OWED_PLAN="$3" owed_list | cut -f1' _ "${S46_LIB%/*}" "$RAT" "$ATP" | /usr/bin/grep -cx approve:step1 || :; }
at_card 1767261600; SAID_AT=2026-01-01T10:05:00.000Z said_as typed "$RAT" approved; spoke "$RAT" approve step1
expect_eq "AT-1 the step 1 card drawn and answered: approved (exit 0), naming its requirements' sum" "0|1" "$RC|$(at_n ".*|doc=$(cksum < "$ATR")|")"
AT_PLAN="$(cksum < "$ATP")"; spoke "$RAT" approve step1
expect_eq "AT-2 approved again, the requirements unchanged: already done (exit 0), nothing appended" "0|1|yes" "$RC|$(at_n)|$(ab_said "$OUT" 'already done')"
printf '\nA sentence added.\n' >> "$ATR"; spoke "$RAT" approve step1
expect_eq "AT-3 the requirements changed, the plan file untouched: not already done; refused (exit 1) for want of a fresh answer, naming the card, nothing appended" \
  "1|1|no|yes|$AT_PLAN" "$RC|$(at_n)|$(ab_said "$OUT" 'already done')|$(ab_said "$OUT" 'card.sh step1')|$(cksum < "$ATP")"
at_card 1767262200; spoke "$RAT" approve step1
expect_eq "AT-4 the card drawn again opens a fresh ask, and the answer typed before it records nothing (exit 1)" "1|1|1" "$(at_open)|$RC|$(at_n)"
SAID_AT=2026-01-01T10:15:00.000Z said_as typed "$RAT" approved; spoke "$RAT" approve step1
expect_eq "AT-5 on the person's fresh answer a new approval is recorded (exit 0), naming the changed requirements' sum" "0|2|1" "$RC|$(at_n)|$(at_n ".*|doc=$(cksum < "$ATR")|")"
printf 'run/v1|ev=approval|key=step2|by=fixture|said=approved|sum=%s|at=2026-01-01T10:20:00Z\n' "$(cksum < "$ATP")" >> "$(run_log "$ATP")"; seal_fixture "$ATP" "$(run_log "$ATP")"
printf '\nA design note.\n' >> "${ATR%.requirements.md}.spec.md"; spoke "$RAT" approve step2
expect_eq "AT-6 an approval on record naming no sum of its own document stands: already done (exit 0) though the spec changed, nothing appended" "0|1|yes" "$RC|$(at_n '' step2)|$(ab_said "$OUT" 'already done')"
RAB="$(made_repo approved-15)"; git -C "$RAB" checkout -q -b wave/01-fixture
PAB="$(plan_fixture --current 3 "$RAB/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave)"; bound_marker "$RAB" "$SID" "$PAB"
L5="$(plan_fixture_log "$PAB")"; /usr/bin/grep -v 'ev=approval' "$L5" > "$L5.t" && mv "$L5.t" "$L5"; seal_fixture "$PAB" "$L5"
ab_ask 3; said_as typed "$RAB" approved; spoke "$RAB" approve plan; AS="$RC|$(ab_k approval | grep -c .)"; printf 'run/v1|ev=step|n=4|at=2026-10-04T00:04:00Z\n' >> "$L5"; seal_fixture "$PAB" "$L5"; s34_gate "$RAB"
expect_eq "AS-4 the plan's approval answers the steps before it: at 15 with none of theirs it is taken, the only one, and a commit at Step 4 admitted" "0|1|0" "$AS|$GATE_RC"
unbound

section "§ITEM: a release card's item approved directly records only an answer that gives it; any other answer is left for the reply"
# fails-when: approve records an answer the card offers to withhold, so the person's withholding is written as their
# approval; or a refused answer closes the ask or is named as used; or an answer that gives it is refused.
RIT="$(make_repo item)"; PIT="$(s34_plan "$RIT" 4)"; LIT="$(run_log "$PIT")"
sed '/^| T5 | /s/| T1, T2 |/| T1, T2, approval:deploy-web, approval:deploy-db |/' "$PIT" > "$PIT.new" && mv "$PIT.new" "$PIT"
it_ask() { OWED_ROOT="$RIT" OWED_PLAN="$PIT" OWED_SID="$SID" BIONIC_NOW_EPOCH=1767261600 bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_open --answers "$3 approve;$3 withhold;$3 default;$3 recommended" "approve:$2" t q' _ "$SP_SCR/lib" "$@"; }
it_open() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; OWED_ROOT="$2" OWED_PLAN="$3" owed_list | cut -f1' _ "$SP_SCR/lib" "$RIT" "$PIT" | /usr/bin/grep -cx "approve:$1"; }
it_ask deploy-web 1; it_ask deploy-db 2; said_as typed "$RIT" '1 withhold' '2 approve'; IT_W="$(printf '30000000-0000-4000-8000-%012d' $((SAID_N - 1)))"
spoke "$RIT" approve deploy-web
expect_eq "IT-1 the person's answer withholds deploy-web: approve refuses it (exit 1), the ask open, no approval, the message named by no close" "1|1|1|0|0" \
  "$RC|$(outg -c 'does not give deploy-web')|$(it_open deploy-web)|$(/usr/bin/grep -c '|ev=approval|key=deploy-web|' "$LIT")|$(/usr/bin/grep -c "|message=$IT_W" "$LIT")"
spoke "$RIT" approve deploy-db
expect_eq "IT-2 the answer that approves deploy-db is recorded (exit 0) with its message, and its ask closed" "0|1|0" \
  "$RC|$(/usr/bin/grep -c "|ev=approval|key=deploy-db|.*|said=2 approve|message=30000000-0000-4000-8000-$(printf %012d "$SAID_N")|" "$LIT")|$(it_open deploy-db)"

section "§PARTS: the release-entry parts render in the checkout they run from: a row's tree commits on its own branch and the working branch stays put, the working branch's checkout moves it, and the part line names the tree (REQ-12 AC-12.1, AC-12.2)"
# fails-when: a verb run from the row's tree commits on the working branch or moves it, leaves the tree's branch or its
# working tree without the part, changes the commit message, or writes no tree= on the part line; the working branch's
# checkout no longer moves its branch; a checkout on main commits on main.
PA_V=9.9.9
PA_S1='The one limit the run defers, stated.'
PA_LIB="$SP_SCR/lib"
pa_lib() { bash -c '. "$1/run.sh" && . "$1/proof.sh" || exit 9; shift; "$@"' _ "$PA_LIB" "$@"; }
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
# defer_finding <root> <head> <sentence> -> the run's one adversarial pass, its record holding one S3 on finding,
# registered as proof-add registers it, then the person's move of that finding to defer with its sentence: on stdout,
# the record written under <root>'s docs.
defer_finding() {
  printf 'reviewed: %s..%s\nquestion: adversarial\nresult: flag\nscope: whole\nfindings: 1\nfinding: 1 S3 on lib/x.sh:1 the one title\nsentence: 1 the one limit\n' \
    "${2:0:10}" "${2:0:10}" > "$1/.bionic/docs/record/wave-01-fixture/critic.md"
  printf 'run/v1|ev=proof|kind=review|head=%s|evidence=record/wave-01-fixture/critic.md|question=adversarial|reader=critic|result=flag|scope=whole|at=2026-10-25T08:30:00Z\n' "$2"
  printf 'run/v1|ev=finding|ref=record/wave-01-fixture/critic.md#1|to=defer|by='"$GIT_AUTHOR_NAME"'|words=defer it|session=%s|why=out of this run|severity=S3|reach=on|title=the one title|stated=%s|at=2026-10-25T09:00:00Z\n' "$SID" "$3"
}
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
RSR="$(make_repo start)"
( cd "$RSR" && printf '.bionic\n' > .gitignore && git add .gitignore && git commit -qm base && git checkout -q -b wave/01-fixture ) >/dev/null 2>&1
PSR="$(plan_fixture "$RSR/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave \
  "| T1 | 4 | build | The first build. It lands. | — | — | — | 30 | REQ-1 | lib/a.sh | — | — | pending |")"
ta_put "$PSR" '| T7 | 4 | build | Start the row. One verb starts it. · complexity: complex | — | 30 | REQ-1 | lib/s.sh, tests/s.test.sh | — |'
SR_LOG="$(plan_fixture_log "$PSR")"; seal_fixture "$PSR" "$SR_LOG"; bind_marker "$RSR" "$PSR"
SR_TREE="$RSR/.worktrees/01-T7"; SR_BRIEFS="$RSR/.bionic/docs/record/wave-01-fixture/briefs"
sr_owed() { outg -c "$1"; }
poke "$RSR" start T7
expect_eq "START-1 start of a row the plan holds exits 0" "0" "$RC"
expect_eq "START-1b AC-14.1 …the run's log holds the row's birth, once" "1" "$(/usr/bin/grep -c '|ev=born|row=T7|' "$SR_LOG")"
expect_true "START-1c AC-14.1 …its brief is rendered under its name" test -s "$SR_BRIEFS/T7.md"
expect_eq "START-1d AC-14.1 …and its tree is made at the working head, on its branch" \
  "wt/01-T7 $(git -C "$RSR" rev-parse wave/01-fixture)" "$(git -C "$SR_TREE" rev-parse --abbrev-ref HEAD 2>&1) $(git -C "$SR_TREE" rev-parse HEAD 2>&1)"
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

section "§GREW: the tick's line for a grown plan names the entry the new row owes, at the end of the list, and no other (REQ-18 AC-18.1)"
# fails-when: the line asks for a delete or a recreate, names a row the digest already held, or names no entry.
bound 120
new_roster "$RSR"; forget_digest "$RSR"; poke "$RSR" tick
ta_add "$RSR" T8 4 build 'Add the row. It is born mid-run.' bionic:implementor '—' 30 REQ-1 lib/g.sh
expect_eq "GREW-0 precondition: task-add of the new row exits 0" "0" "$RC"
poke "$RSR" tick
GR_LINE="$(outg 'poker: RECONCILE' || :)"
expect_eq "GREW-1 the tick over the grown plan says one RECONCILE line, naming the new row's entry and no other" \
  "poker: RECONCILE — the ## Tasks table grew since the last tick: add the task-list entry 4/T8: Add the row at the end of the list" "$GR_LINE"
expect_eq "GREW-1b …and it asks for no delete and no recreate" "0" "$(printf '%s\n' "$GR_LINE" | /usr/bin/grep -c 'delete\|recreate\|rebuild')"
# fails-when: the line names the table's last row (T8, held since the last tick) for a row put ahead of it.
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
# the doc row has written its entry in its own tree: the working branch holds no entry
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

# the entry lands holding the part: the row adds to its entry, then its branch moves the working branch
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


section "§STANDING: instruct records a standing instruction in the person's latest message as one event of the run (REQ-6 AC-6.1)"
# fails-when: the verb writes its event with words of its caller's, or writes none, or numbers a second one I1.
RST="$(make_repo standing)"; STG_P="$(s34_plan "$RST" 4)"
ST_LOG="$(run_log "$STG_P")"
st_ev() { /usr/bin/grep -c '|ev=instruct|' "$ST_LOG" 2>/dev/null; }
said_as typed "$RST" 'push as the named account only'
spoke "$RST" instruct; ST_Q="$RC|$(st_ev)"
expect_eq "ST-0 a message with no prefix gives nothing (exit 1): no instruct event" "1|0" "$ST_Q"
said_as typed "$RST" 'instruction: push as the named account only'
spoke "$RST" instruct
expect_eq "ST-1 the words the person typed after \"instruction:\" are given (exit 0): one instruct event, I1, carrying them" "0|1" \
  "$RC|$(/usr/bin/grep -c '|ev=instruct|act=given|id=I1|said=push as the named account only|' "$ST_LOG")"
spoke "$RST" instruct 'words nobody typed'
expect_eq "ST-2 words passed to the verb are its usage error (exit 2), and no event is written" "2|1" "$RC|$(st_ev)"
said_as typed "$RST" 'Instruction: keep each reply under ten lines'
spoke "$RST" instruct
expect_eq "ST-3 a second instruction is I2, beside I1 (exit 0)" "0|2|1" \
  "$RC|$(st_ev)|$(/usr/bin/grep -c '|ev=instruct|act=given|id=I2|said=keep each reply under ten lines|' "$ST_LOG")"
# fails-when: a fate the person ruled by number files no instruction; an instruction is filed on a ruling of an option
# that never granted it; a disposal still takes a decision by --by.
# Each reply is dated after both asks and answers by the decision's name.
ST_T1="I1's fate: 1 lift it, 2 keep it in your own file"
LOG_AT=2026-01-01T10:00:00Z poke "$RST" decisions put D1 "$ST_T1" --holds none --options 2 --grants 2=act:file-I1
LOG_AT=2026-01-01T10:01:00Z poke "$RST" decisions put D2 "I2's fate: 1 lift it, 2 keep it in your own file" --holds none --options 2 --grants 2=act:file-I2
SAID_AT=2030-01-01T00:00:00.000Z said_as typed "$RST" 'D1: 2'; ST_M="$(printf '30000000-0000-4000-8000-%012d' "$SAID_N")"; spoke "$RST" decisions rule D1; ST_R="$RC"
SAID_AT=2030-01-01T00:00:01.000Z said_as typed "$RST" 'D2: 1'; spoke "$RST" decisions rule D2
expect_eq "ST-4 precondition: D1 is ruled 2 and D2 ruled 1 on the person's typed replies (exit 0 each)" "0|0|1|1" \
  "$ST_R|$RC|$(/usr/bin/grep -c "|ev=decision|.*d=D1|.*verb=ruled|" "$ST_LOG")|$(/usr/bin/grep -c "|ev=decision|.*d=D2|.*verb=ruled|" "$ST_LOG")"
poke "$RST" instruct dispose I2 file --by D2; ST_R="$RC"; spoke "$RST" instruct dispose I2 file
expect_eq "ST-5 a disposal no longer takes --by (exit 2), and D2 ruled 1, the option that never named filing I2, files nothing: the disposal asks (exit 1)" "2|1|1|0" \
  "$ST_R|$RC|$(outg -c 'Ask them: Keep instruction I2 in your own file')|$(/usr/bin/grep -c '|ev=instruct|act=disposed|id=I2|' "$ST_LOG")"
spoke "$RST" instruct dispose I1 file
expect_eq "ST-7 instruct dispose I1 file exits 0 on D1's option 2 alone, with no question: one disposal whose said= holds D1's title and the option the person's reply rules, via D1" "0|0|1" \
  "$RC|$(outg -c 'Ask them')|$(/usr/bin/grep -cF "|ev=instruct|act=disposed|id=I1|to=file|said=$ST_T1 — \"2\"|message=$ST_M|via=D1|" "$ST_LOG")"
[ "$RC" = 0 ] || show_out 4
said_as typed "$RST" 'instruction: go on | stop'; spoke "$RST" instruct
expect_eq "ST-8 instruct takes words holding a bar, as ¦" "0|1" "$RC|$(grep -c '|id=I3|said=go on ¦ stop|' "$ST_LOG")"

section "§CLEAR-YES: an act the person starts is taken on their latest message stating it, or on a yes to the one question it opens; any other message takes none"
# fails-when: an act is taken on "thanks, looks good", "don't end the run" or "should we end the run?"; the refusal puts
# no question, or a second one for the same act; the answer its question states is not taken; a stated wording opens a
# question; an act's event names a message that neither states nor answers it; one message drives the act twice.
RCY="$(made_repo clear-yes)"; CYP="$(s34_plan "$RCY" 4)"; CYL="$(run_log "$CYP")"; git -C "$RCY" branch wave/01-fixture
cy_n() { /usr/bin/grep -c "$1" "$CYL" || :; }
cy_acts() { cy_n '|ev=\(instruct\|order\|drop\|abandon\)|\||ev=approval|key=judge|'; }
cy_yes() { case "$1" in yes|*': yes') echo yes ;; esac; }  # <reply> -> yes when it is a plain yes, or one by the ask's name
cy_id() { printf '30000000-0000-4000-8000-%012d' "$SAID_N"; }  # the id said_as gave the last message
# cy_reply -> the reply the last refusal's question states last: a plain yes, or yes by the ask's name
cy_reply() { printf '%s\n' "$OUT" | sed -n 's/.*"\([^"]*\)"\. On their reply.*/\1/p'; }
CY_OUT=""; CY_RC=""; cy() { spoke "$RCY" "$@"; CY_OUT="$CY_OUT$OUT"$'\n'; CY_RC="$CY_RC$RC "; }
said_as typed "$RCY" 'thanks, looks good'
cy end; cy order; cy instruct; cy task-add T5 --drop; cy check-from
expect_eq "CY-1 AC-5.1 end, order, instruct, a drop and check-from on \"thanks, looks good\" are each refused (exit 1), and no act is written" \
  "1 1 1 1 1 |0" "$CY_RC|$(cy_acts)"
CY_Q=""; for q in 'End the run of wave-01-fixture.plan.md?' 'Record "thanks, looks good" as an order' 'Record "thanks, looks good" as a standing instruction' \
  'Drop T5, so it is never built?' 'Judge every landing and the release check from '; do
  CY_Q="$CY_Q$(printf '%s\n' "$CY_OUT" | /usr/bin/grep -c "Ask them: $q.*yes\"\. On their reply")"; done
expect_eq "CY-2 AC-5.2 …each refusal puts one question stating its act, which a yes answers" "11111" "$CY_Q"
said_as typed "$RCY" "don't end the run"; spoke "$RCY" end; CY_D="$RC"; said_as typed "$RCY" 'should we end the run?'; spoke "$RCY" end
expect_eq "CY-3 AC-5.4 \"don't end the run\" and \"should we end the run?\" end nothing (exit 1 each), the act asked once" \
  "1 1|1|0" "$CY_D $RC|$(cy_n '|ev=ask|key=act:end|')|$(cy_n '|ev=abandon|')"
spoke "$RCY" task-add T5 --drop; CY_A="$(cy_reply)"; SAID_AT=2030-01-01T00:00:00.000Z said_as typed "$RCY" "$CY_A"; CY_ID="$(cy_id)"
spoke "$RCY" task-add T5 --drop
expect_eq "CY-4 AC-5.2 AC-5.5 the answer its question states, typed after it, drops T5 (exit 0): the drop and the ask's close name that message" \
  "yes|0|1|1" "$(cy_yes "$CY_A")|$RC|$(cy_n "|ev=drop|row=T5|why=$CY_A|message=$CY_ID|session=$SID|")|$(cy_n "|ev=ask|key=act:drop-T5|.*reply=task-add|message=$CY_ID|")"
said_as typed "$RCY" 'check from here'; CY_ID="$(cy_id)"; CY_OUT=""; CY_RC=""; cy check-from
expect_eq "CY-5 AC-5.3 AC-5.5 \"check from here\" moves the judge (exit 0) with no question, the approval naming the message" \
  "0 |1|0" "$CY_RC|$(cy_n "|ev=approval|key=judge|.*|said=check from here|message=$CY_ID|session=$SID|")|$(printf '%s' "$CY_OUT" | /usr/bin/grep -c 'Ask them')"
spoke "$RCY" check-from
expect_eq "CY-6 …the message used, the same act run again is asked (exit 1), and the judge moved once" "1|1" "$RC|$(cy_n '|ev=approval|key=judge|')"
CY_OUT=""; CY_RC=""
said_as typed "$RCY" $'Order:  hold\tthe suites'; CY_O="$(cy_id)"; cy order
said_as typed "$RCY" 'lift the order'; CY_L="$(cy_id)"; cy order lift
said_as typed "$RCY" 'instruction: keep each reply short'; CY_I="$(cy_id)"; cy instruct
said_as typed "$RCY" 'Lift I1.'; CY_IL="$(cy_id)"; cy instruct lift I1
expect_eq "CY-7 AC-5.3 an order and an instruction typed after their prefix, and the wordings of their lifts, are each taken (exit 0) with no question" \
  "0 0 0 0 |0" "$CY_RC|$(printf '%s' "$CY_OUT" | /usr/bin/grep -c 'Ask them')"
expect_eq "CY-7b AC-5.5 …each event holds the words it rests on and that message's id: the order's and instruction's own words, the lifts' wordings" "1 1 1 1" \
  "$(cy_n "|ev=order|act=given|said=hold the suites|message=$CY_O|") $(cy_n "|ev=order|act=lifted|said=lift the order|message=$CY_L|") $(cy_n "|ev=instruct|act=given|id=I1|said=keep each reply short|message=$CY_I|") $(cy_n "|ev=instruct|act=lifted|id=I1|said=Lift I1.|message=$CY_IL|")"
said_as typed "$RCY" 'hold every suite until I say'; spoke "$RCY" order; CY_A="$(cy_reply)"; CY_R="$RC"
expect_eq "CY-8 a message with no prefix is refused as an order (exit 1), the question quoting it" "1|1" \
  "$CY_R|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'Ask them: Record "hold every suite until I say" as an order')"
SAID_AT=2030-01-01T00:01:00.000Z said_as typed "$RCY" "$CY_A"; CY_ID="$(cy_id)"; spoke "$RCY" order
expect_eq "CY-8b AC-5.2 AC-5.5 …its yes records the quoted words as the order (exit 0), naming the yes" "yes|0|1|1" \
  "$(cy_yes "$CY_A")|$RC|$(cy_n "|ev=order|act=given|said=hold every suite until I say|message=$CY_ID|")|$(cy_n "|ev=ask|key=act:give-order|.*reply=order|message=$CY_ID|")"
said_as typed "$RCY" 'End the run.'; CY_ID="$(cy_id)"; spoke "$RCY" end
expect_eq "CY-9 AC-5.3 \"End the run.\" ends it (exit 0): the hand end and the abandon each name the message" "0|1|1" \
  "$RC|$(cy_n "|ev=hand|what=end|.*message=$CY_ID|session=$SID|.*why=End the run.|")|$(cy_n "|ev=abandon|said=End the run.|message=$CY_ID|session=$SID|")"
CY_U=""; for a in 'end words' 'order words' 'task-add T5 --drop words' 'instruct lift I1 words'; do
  # shellcheck disable=SC2086  # each case's words split as the verb's operands
  spoke "$RCY" $a; CY_U="$CY_U$RC "; done
spoke "$RCY" check-from 'the person said so'; CY_U="$CY_U$RC "
expect_eq "CY-10 an act passed words is its usage error (exit 2) and writes nothing" "2 2 2 2 2 |2" \
  "$CY_U|$(cy_n '|ev=order|act=given|')"
RAN="$(made_repo act-unread)"; ANP="$(s34_plan "$RAN" 4)"; spoke "$RAN" end
expect_eq "CY-11 with no transcript to read, end is refused (exit 1) saying no message was read, and no end is written" "1|1|0" \
  "$RC|$(outg -c 'no message the person typed')|$(/usr/bin/grep -c '|ev=abandon|' "$(run_log "$ANP")")"

section "§SILENT: no verb that records an answer prints the person's words; an act on words stating none asks, quoting them only to record them as an order or an instruction"
# fails-when: a recorder, or its refusal, prints the message it read on stdout or stderr; an act on such words is taken,
# or opens no ask; the question of an act that records no words of theirs quotes them.
RSL="$(made_repo silent)"; SLP="$(s34_plan "$RSL" 4)"; SLL="$(run_log "$SLP")"; git -C "$RSL" branch wave/01-fixture
LOG_AT=2026-01-01T10:00:00Z poke "$RSL" decisions put D1 'the first' --holds none --options 2
SL_W='zebra-17 hold on, I do not understand'; SAID_AT=2030-01-01T00:00:00.000Z said_as typed "$RSL" "$SL_W"
sl_asks() { /usr/bin/grep -c '|ev=ask|' "$SLL"; }
SL_OUT=""; SL_RC=""; sl() { spoke "$RSL" "$@"; SL_OUT="$SL_OUT$OUT"; SL_RC="$SL_RC$RC "; }
sl approve plan; sl approve D1; sl decisions rule D1; sl waive evidence; sl waive AC-1.1; sl reply; sl approve raise fix-cap --adds 5
SL_A="$(sl_asks)"; SL_RC=""
sl task-add T5 --drop; sl check-from; sl end
SL_Q=""; spoke "$RSL" instruct; SL_Q="$SL_Q$OUT"$'\n'; SL_RC="$SL_RC$RC "; spoke "$RSL" order; SL_Q="$SL_Q$OUT"$'\n'; SL_RC="$SL_RC$RC "
expect_eq "SL-1 a drop, check-from, end, instruct and order on it are refused (exit 1), each opening its ask; asks stood open before them" "1 1 1 1 1 |$((SL_A + 5))|yes" \
  "$SL_RC|$(sl_asks)|$([ "$SL_A" -gt 0 ] && echo yes)"
expect_eq "SL-2 the run's log holds the person's words, so the search below can find them" "yes" \
  "$([ "$(/usr/bin/grep -c zebra-17 "$SLL")" -gt 0 ] && echo yes)"
expect_eq "SL-3 …no line any answer's verb, refusal, or the drop's, check-from's or end's question printed holds them; the instruction's and the order's questions quote them" "0|2" \
  "$(printf '%s\n' "$SL_OUT" | /usr/bin/grep -c zebra-17)|$(printf '%s\n' "$SL_Q" | /usr/bin/grep -c "Ask them: Record \"$SL_W\" as ")"

section "§AGAIN-ASK: a deferral carried a second time is an ask the Step 1 card opens and the person's reply answers"
# fails-when: the card reads words from the requirements file's again: line, opens no ask, renders before the reply,
# or leaves the ask open once the reply is read.
RAG="$(make_repo again-ask)"; AGP="$(s34_plan "$RAG" 1)"; AGL="$(run_log "$AGP")"
AGR="$RAG/.bionic/docs/specs/epic-99-fixture/wave-01-fixture.requirements.md"; mkdir -p "$RAG/.bionic/docs/record/w0"
printf '## Deferrals\n\ndeferred: r/n.md#q-1 2 reach "t" stated="-" from=wz\n' > "$RAG/.bionic/docs/record/w0/continuation.md"
ag_req() { printf '%s\n' '# requirements' '' '## Goal' '' 'A goal.' '' '## Not Doing' '' '- Nothing.' '' \
  '## Requirements and acceptance criteria' '' '### REQ-1 — one' '' 'It holds.' '' 'provenance: user 2026-10-13 "do it"' \
  '- AC-1.1 the criterion. Fails when: it does not hold.' '' '## Inherited deferrals' '' "again: r/n.md#q-1${1:-}" > "$AGR"; }
ag_req
ag_card() { AG_OUT="$(cd "$RAG" && env CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_CONFIG_DIR="$SAID_CFG" BIONIC_NOW_EPOCH=1767261600 bash "$SP_SCR/card.sh" step1 "$AGR" 2>&1)"; AG_RC=$?; }
ag_ask() { /usr/bin/grep -c "|ev=ask|key=again:r:n.md:q-1|$1" "$AGL" 2>/dev/null || :; }
ag_card
expect_eq "AG-1 the twice-carried deferral with no reply: the card refuses (exit 2), naming the ask and its answer, and opens it once" \
  "2|1|1" "$AG_RC|$(printf '%s\n' "$AG_OUT" | /usr/bin/grep -c 'again:r:n.md:q-1.*carry r/n.md#q-1 again')|$(ag_ask '.*answers=carry r/n.md#q-1 again')"
ag_card
expect_eq "AG-2 drawn again with no reply, still refused, the ask still the one round" "2|1" "$AG_RC|$(ag_ask '.*answers=')"
said_as typed "$RAG" 'carry r/n.md#q-1 again'; ag_card
expect_eq "AG-3 on the person's reply the card renders (exit 0) and closes the ask naming the message" "0|1" \
  "$AG_RC|$(ag_ask '.*reply=card.sh step1|message=[0-9a-f-]*|')"
[ "$AG_RC" = 0 ] || printf '%s\n' "$AG_OUT" | tail -3
ag_req ' said="carry it"'; ag_card
expect_eq "AG-4 an again: line holding words is no line of the shape: refused (exit 2), naming it as no disposal" "2|1|1" \
  "$AG_RC|$(printf '%s\n' "$AG_OUT" | /usr/bin/grep -c 'again: r/n.md#q-1 said=')|$(printf '%s\n' "$AG_OUT" | /usr/bin/grep -c 'a disposal names a deferral')"

section "§STANDING-APPROVAL: an early yes is asked, recorded on the person's answer and lifted on it; a closed run's stands in no next run (REQ-2)"
# fails-when: no reader of the answer (SA1b); every log read (SA5b); owed_standing answering with the kept state unusable,
# or a key used twice listed twice. What an early yes covers is session-poker-3.test.sh §EARLY-YES.
SAR="$(make_repo standing-approval)"; SAP="$(s34_plan "$SAR" 4)"; SAL="$(run_log "$SAP")"
ta_put "$SAP" "| T6 | 4 | build | deploy the web | approval:deploy-web | 30 | REQ-1 | web.sh | — |
| T7 | 4 | build | deploy the database | approval:deploy-db | 30 | REQ-1 | db.sh | — |"
sa_n() { /usr/bin/grep -c "$1" "$SAL"; }
sa_reg() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_standing "$2"' _ "$SP_SCR/lib" "$1" | cut -f1,2${2:+,$2} | sed 's/@[0-9-]*//g' | tr '\t\n' ' ;'; }
sa_put() { BIONIC_NOW_EPOCH=1767261720 poke "$SAR" standing "$@"; }
sa_ap() { spoke "$SAR" approve "standing.$1"; }
sa_ok() { said_as typed "$SAR" approved; sa_ap "$@"; }
said_as typed "$SAR" 'Yes, let the deploy rows through.'; sa_put give 'approval:deploy-web'
expect_eq "SA1 give asks, naming the approval and its task" "0|1" "$RC|$(sa_n '|key=approve:standing.1|.*|prompt=[^|]*approval deploy-web, which T6 waits on')"
sa_ap 1; SA_B="$RC|$(outg -c 'no answer to approve:standing.1 yet')"
expect_eq "SA1b a message that is no stated answer records nothing" "1|1|0" "$SA_B|$(sa_n '|ev=approval|key=standing')"
sa_ok 1
expect_eq "SA1c the answer after it records it, with its message" "0|1|standing.1 approval:deploy-web;" \
  "$RC|$(sa_n '|key=standing.1|by='"$GIT_AUTHOR_NAME"'|scope=approval:deploy-web|covers=deploy-web:T6:[0-9.]*|said=approved|message=30000000-')|$(sa_reg "$SAP")"
sa_put give 'approval:deploy-db'; sa_ok 2; sa_put lift 1; SA_L="$RC|$(sa_reg "$SAP")"
sa_ok 1
expect_eq "SA5 lift asks; the reply ends it" "0|standing.1 approval:deploy-web;standing.2 approval:deploy-db;|0|1|standing.2 approval:deploy-db;" \
  "$SA_L|$RC|$(sa_n '|key=standing.1|by='"$GIT_AUTHOR_NAME"'|lifted=1|')|$(sa_reg "$SAP")"
bash -c '. "$1/owed.sh" >/dev/null 2>&1; OWED_ROOT="$2" OWED_PLAN="$3" OWED_SID="$4" owed_open approve:deploy-web t r' _ "$SP_SCR/lib" "$SAR" "$SAP" "$SID"
printf 'run/v1|ev=abandon|at=2026-12-01T00:00:00Z\n' >> "$SAL"; SAB="${SAP%/*}/wave-02-fixture.plan.md"; sed 's/wave-01/wave-02/g' "$SAP" > "$SAB"
SA2="$(run_log "$SAB")"; mkdir -p "${SA2%/*}"; printf 'run/v1|ev=step|n=4|at=2026-12-02T00:00:00Z\n' > "$SA2"
expect_eq "SA5b its kind is asked once lifted; a closed run's stands in no next run" "1||standing.2 approval:deploy-db;" \
  "$(sa_n '|ev=ask|key=approve:deploy-web|')|$(sa_reg "$SAB")|$(sa_reg "$SAP")"
SAL="$SA2"; printf 'run/v1|ev=approval|key=standing.1|scope=approval:*|at=2026-12-02T00:00:00Z\n' >> "$SAL"
RUN_LOG="$SAL" bash -c '. "$1/log.sh" && log_append approval key=deploy-web by=standing.1 said=y' _ "$SP_SCR/lib"
sa_rc() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_standing "$2" | grep -c "^standing\."; echo "rc=${PIPESTATUS[0]}"' _ "${SA_LIB:-$SP_SCR/lib}" "$1" | paste -sd' ' -; }
# A copy of the library whose reader of the log fails stands in for a log that cannot be read.
SA_CL="$SAR/lib-unread"; cp -R "$SP_SCR/lib" "$SA_CL"; printf '\nreader_lines() { return 3; }\n' >> "$SA_CL/reader.sh"
expect_eq "SA-UNTOLD owed_standing answers the standing approval from the log; the log unread, nothing and exit 2" \
  "1 rc=0|0 rc=2" "$(sa_rc "$SAB")|$(SA_LIB="$SA_CL" sa_rc "$SAB")"

section "§STANDING-CONTROL: a control byte in a typed word is recorded as a space, so no typed byte splits the kept state"
# fails-when: log_append passes a control byte through (SA-RS2), or folds it in said= alone (SA-RS2: the waiver's, the
# hand act's, the drop's and the finding's words each hold one).
RS_B=$'\036'; RSR="$(make_repo standing-rs)"; RSP="$(s34_plan "$RSR" 4)"; git -C "$RSR" commit -q --allow-empty -m base >/dev/null 2>&1; git -C "$RSR" branch wave/01-fixture >/dev/null 2>&1; RSL="$(run_log "$RSP")"
RS_LIB="$SP_SCR/lib"
rs_n() { /usr/bin/grep -c "$1" "$RSL" || true; }
rs_dump() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_standing "$2"' _ "$RS_LIB" "$1"; }  # <plan> -> the standing answer, in a fresh process
ta_put "$RSP" '| T6 | 4 | build | deploy the web | approval:deploy-web | 30 | REQ-1 | web.sh | — |'
BIONIC_NOW_EPOCH=1767261720 poke "$RSR" standing give 'approval:deploy-web'
said_as typed "$RSR" approved; spoke "$RSR" approve standing.1
expect_eq "SA-RS the approval exits 0 and is in the log" "0|1" "$RC|$(rs_n '|key=standing.1|by='"$GIT_AUTHOR_NAME"'|scope=approval:deploy-web|covers=[^|]*|said=approved|')"
expect_eq "SA-RS1 …and it is listed (the extractor reads it)" "standing.1 approval:deploy-web;" \
  "$(rs_dump "$RSP" | tail -n 1 | cut -f1,2 | tr '\t\n' ' ;')"

# SA-RS2: the same for each other typed value the log keeps, each given with 0x1E. Each count of 0x1E stays beside the
# line it read, so the zero is read through an extractor that found the line. The waiver is the stated answer to its ask.
spoke "$RSR" waive adversarial; SAID_AT=2099-01-01T00:00:00.000Z said_as typed "$RSR" waive
spoke "$RSR" waive adversarial; RS_W="$RC"; RS_WOUT="$OUT"
SAID_AT=2099-01-01T00:00:01.000Z said_as typed "$RSR" "drop${RS_B}T5"
spoke "$RSR" task-add T5 --drop; RS_D="$RC"
bash -c '. "$1/owed.sh" >/dev/null 2>&1; bionic_need line.sh line_hand_event && line_hand_event "$2" amend "$3"' _ "$RS_LIB" "$RSP" "an amend${RS_B}for a reason"; RS_H="$?"
bash -c '. "$1/proof.sh" >/dev/null 2>&1; proof_finding_event "$2" "ref=rec#1" to=defer "title=$3"' _ "$RS_LIB" "$RSP" "A title${RS_B}of a finding"; RS_F="$?"
expect_eq "SA-RS2a each act exits 0: the waiver, the drop, the hand act, the finding" "0 0 0 0" "$RS_W $RS_D $RS_H $RS_F"
[ "$RS_W" = 0 ] || printf '%s\n' "$RS_WOUT" | head -3
expect_eq "SA-RS2b …and each is in the log with a space where the byte was: waiver, drop, hand act, finding" "1 1 1 1" \
  "$(rs_n '|ev=waiver|question=adversarial|.*|said=waive|') $(rs_n '|ev=drop|row=T5|why=drop T5|') $(rs_n '|what=amend|why=an amend for a reason|') $(rs_n '|ev=finding|ref=rec#1|to=defer|title=A title of a finding|')"
expect_eq "SA-RS2c …and no 0x1E is in the log" "0" "$(rs_n "$RS_B")"

section "§ACTIVE: a row the log holds active, on no roster and its agent gone, is named by the pass as GONE (REQ-9 AC-9.3)"
# fails-when: the tick reads this roster only, so the pass is quiet (AV-1, AV-3); a row a live roster holds is named
# (AV-2); an unreadable plan reads as none (AV-4).
bound 180
RAV="$(make_repo active-orphan)"; new_roster "$RAV"
AV_P="$(wave_plan_at "$RAV" 'epic-99-fixture/wave-01-fixture.plan.md' "-" "| T4 | 4 | build | w | — | — | 60 | REQ-x | a.sh | pending |")"
AV_LOG="$(plan_fixture_log "$AV_P")"; AV_OLD="5f5f5f5f-0000-4000-8000-000000000055"; AV_RF="$(roster_of "$RAV" "$AV_OLD")"
printf 'run/v1|ev=dispatch|row=T4|name=w-old|session=%s|at=2026-10-04T01:00:00Z\n' "$AV_OLD" >> "$AV_LOG"; seal_fixture "$AV_P" "$AV_LOG"
av_pass() { forget_digest "$RAV"; poke "$RAV" tick --watch; AV_N="$RC|$(outg -c '^bionic watch: GONE T4 - ')"; }
av_pass
expect_eq "AV-1 T4 dispatched by an earlier session whose roster is gone: the pass wakes (2), led by GONE T4" "2|1" "$AV_N"
roster_header > "$AV_RF"; roster_row_fixture session="$AV_OLD" name=w-old row=T4 launched_at="$(iso_ago 60)" plan="$AV_P" >> "$AV_RF"
av_pass
expect_eq "AV-2 the row open on that session's roster, its files fresh: no GONE T4" "0" "${AV_N#*|}"
backdate "$AV_RF" 7200; av_pass
expect_eq "AV-3 …its files past the sweep's window, the session dead: GONE T4" "2|1" "$AV_N"
AV_RC=0; bash -c '. "$1/patrol.sh" && patrol_rows_orphan "$2"' _ "$SP_SCR/lib" "$RAV/none.plan.md" || AV_RC=$?
expect_eq "AV-4 the orphan reader over a plan it cannot read exits 2, never none" "2" "$AV_RC"
unbound

section "§CYCLE: a dependency cycle among open rows is a close that could not be forecast, the same on the sheet, the card, the tick and the decision wait line, and the card refuses a sheet that says no task is open while tasks are left (REQ-27 AC-27.1, AC-27.2, AC-27.3)"
# T1 and T2 pending, each waiting on the other.
# fails-when: the chain reader drops the scheduler's cycle answer, so the sheet, the card, the tick or the wait line
# reads an empty chain as no task open and forecasts a close (CY-1 to CY-4); the card draws a sheet whose chain says no
# task is open while its work.left counts tasks (CY-5).
CY="$(made_repo cycle)"; git -C "$CY" branch -M main
CY_P="$(vc_plan "$CY" \
  "| T1 | 4 | build | the first of the pair | implementor | T2, approval:D4 | 30 | REQ-1 | lib/a.sh | pending | — | — |" \
  "| T2 | 4 | build | the second of the pair | implementor | T1 | 30 | REQ-1 | lib/b.sh | pending | — | — |")"
vc_15 "$CY" "$CY_P"; new_roster "$CY"
mkdir -p "$CY/.bionic/docs/record/wave-01-fixture"; printf '# design ledger\n' > "$CY/.bionic/docs/record/wave-01-fixture/design-ledger.md"
CY_CARD="$SP_SCR/card.sh"
cy_m() { printf '%s\n' "$1" | sed -n "s/^$2: \(.*\) — .*/\1/p" | head -1; }
poke "$CY" sitrep; CY_SHEET="$OUT"; printf '%s\n' "$CY_SHEET" > "$TMPROOT/cy-sheet"
expect_eq "CY-0 precondition: the sitrep prints the sheet with both rows left" "0|2 tasks, 60 min" "$RC|$(cy_m "$CY_SHEET" work.left)"
expect_eq "CY-1 (AC-27.1) the sheet's chain names the cycle and predicts no close" \
  "unknown: a cycle among T1,T2|-" "$(cy_m "$CY_SHEET" close.chain)|$(cy_m "$CY_SHEET" close.predicted)"
expect_contains "CY-1b …its basis says the chain is unknown, naming the rows" "basis: the chain is unknown: a cycle among T1,T2" \
  "$(printf '%s\n' "$CY_SHEET" | /usr/bin/grep '^close\.predicted: ')"
CY_J="$(printf 'purpose: the run ships its rows; on course\ncall: Nothing is owed: let the build land.\ngrade: B\npoint: The run moved through its own commands to this state.\nclose: No close predicted yet, if the next command lands first time.\n')"
CY_CARD_OUT="$(bash "$CY_CARD" sitrep "$TMPROOT/cy-sheet" <<< "$CY_J" 2>&1)"; CY_CARD_RC=$?
expect_eq "CY-2 (AC-27.1) the card draws (exit 0), predicts no close and names the cycle as the chain left" "0|1|1" \
  "$CY_CARD_RC|$(printf '%s\n' "$CY_CARD_OUT" | /usr/bin/grep -c 'No close is predicted yet\.')|$(printf '%s\n' "$CY_CARD_OUT" | /usr/bin/grep -c 'The chain left is unknown: a cycle among T1,T2\.')"
expect_eq "CY-2b …and its Blocked on you row is None alone: an unknown chain names no row as the event to land" "1" \
  "$(printf '%s\n' "$CY_CARD_OUT" | /usr/bin/grep -A1 -x '  Blocked on you' | /usr/bin/grep -cx '    • None')"
forget_digest "$CY"; poke "$CY" tick; CY_TICK="$OUT"
expect_eq "CY-3 (AC-27.1) the tick says the chain is unknown, naming the cycle, and its status line forecasts no close time" \
  "1|1" "$(printf '%s\n' "$CY_TICK" | /usr/bin/grep -c 'CHAIN unknown — a cycle among T1,T2')|$(printf '%s\n' "$CY_TICK" | /usr/bin/grep -c '^poker: sitrep .* · close unknown: a cycle among T1,T2$')"
poke "$CY" decisions put D4 'the pair' T1 --options 2; CY_WAIT="$(outg '^wait: ')"
expect_eq "CY-4 (AC-27.1) the decision wait line says the close is unknown, naming the cycle, and never that it holds or moves" \
  "1|0" "$(printf '%s\n' "$CY_WAIT" | /usr/bin/grep -c '^wait: The predicted close is unknown: a cycle among T1,T2\.')|$(printf '%s\n' "$CY_WAIT" | /usr/bin/grep -c 'close holds\|close moves')"
expect_eq "CY-4b (AC-27.2) none of the four says no task is open (CY-1 to CY-4 read each non-empty)" "0" \
  "$(printf '%s\n' "$CY_SHEET" "$CY_CARD_OUT" "$CY_TICK" "$CY_WAIT" | /usr/bin/grep -c 'no task is open')"
# A sheet the fixture builds line by line in the sheet's own form, with a chain that says no task is open.
cy_sheet() {  # <work.left count> -> a sheet file
  { printf 'sheet/v1\n'
    printf '%s: %s — the tasks neither landed nor dropped · unit: count, sized minutes · source: the remaining rows\n' work.left "$1 tasks, 60 min"
    printf '%s: %s — the longest run of tasks left · unit: task labels, sized minutes · source: the open rows\n' close.chain "none: no task is open"
    printf '%s: %s — when the run is expected to end · unit: local time · basis: no task is open; nothing is left to forecast\n' close.predicted "15:00"
  } > "$TMPROOT/cy-sheet-$1"; printf '%s' "$TMPROOT/cy-sheet-$1"
}
CY_R2="$(bash "$CY_CARD" sitrep "$(cy_sheet 2)" <<< "$CY_J" 2>&1)"; CY_R2_RC=$?
CY_R0="$(bash "$CY_CARD" sitrep "$(cy_sheet 0)" <<< "$CY_J" 2>&1)"; CY_R0_RC=$?
expect_eq "CY-5 (AC-27.3) the card refuses a sheet whose chain says no task is open while work.left is 2: exit 64, naming both" \
  "64|1" "$CY_R2_RC|$(printf '%s\n' "$CY_R2" | /usr/bin/grep -c '^card\.sh: sitrep sheet refused: close\.chain says no task is open while work\.left is 2$')"
expect_eq "CY-5b …the same sheet with work.left 0 is not refused so (exit not 64, no such line)" "yes|0" \
  "$([ "$CY_R0_RC" -ne 64 ] && echo yes)|$(printf '%s\n' "$CY_R0" | /usr/bin/grep -c 'sitrep sheet refused')"

section "§CLOSE-LINE: the pass's status line prints the close it worked out whenever the chain was read, and says the chain could not be read only when sitrep_chain says unread, a cycle keeping its own words"
# fails-when: sitrep_gather leaves the unread default over a chain that read, so the tick's status line says the chain could not be read beside a CHAIN line that names it (CLL-1); or the fix reads an unread chain as read (CLL-2).
CLL="$(made_repo closeline)"; git -C "$CLL" branch -M main
CLL_P="$(vc_plan "$CLL" \
  "| T1 | 4 | build | the head of a chain | implementor | — | 30 | REQ-1 | lib/a.sh | pending | — | — |" \
  "| T2 | 4 | build | the tail of a chain | implementor | T1 | 30 | REQ-1 | lib/b.sh | pending | — | — |")"
vc_15 "$CLL" "$CLL_P"; new_roster "$CLL"
mkdir -p "$CLL/.bionic/docs/record/wave-01-fixture"; printf '# design ledger\n' > "$CLL/.bionic/docs/record/wave-01-fixture/design-ledger.md"
forget_digest "$CLL"; poke "$CLL" tick; CLL_TICK="$OUT"
expect_eq "CLL-0 precondition: the tick names the chain it read, T1 then T2, 60 min" "1" \
  "$(printf '%s\n' "$CLL_TICK" | /usr/bin/grep -c 'CHAIN T1→T2 (60 min)')"
expect_eq "CLL-1 the status line over a chain that read prints a close time, and not that the chain could not be read" "1|0" \
  "$(printf '%s\n' "$CLL_TICK" | /usr/bin/grep -c '^poker: sitrep .* · close [0-9][0-9]*:[0-9][0-9]')|$(printf '%s\n' "$CLL_TICK" | /usr/bin/grep -c 'the chain could not be read')"
# Two rows of one id make units_chain refuse its nodes, which is the one way a plan that binds leaves the chain unread.
CLU="$(made_repo closeline-unread)"; git -C "$CLU" branch -M main
CLU_P="$(vc_plan "$CLU" \
  "| T1 | 4 | build | the head of a chain | implementor | — | 30 | REQ-1 | lib/a.sh | pending | — | — |" \
  "| T1 | 4 | build | the same id again | implementor | — | 30 | REQ-1 | lib/b.sh | pending | — | — |")"
vc_15 "$CLU" "$CLU_P"; new_roster "$CLU"
mkdir -p "$CLU/.bionic/docs/record/wave-01-fixture"; printf '# design ledger\n' > "$CLU/.bionic/docs/record/wave-01-fixture/design-ledger.md"
forget_digest "$CLU"; poke "$CLU" tick; CLU_TICK="$OUT"
expect_eq "CLL-2 the status line over a chain sitrep_chain could not read says so, with no close time" "1|0" \
  "$(printf '%s\n' "$CLU_TICK" | /usr/bin/grep -c '^poker: sitrep .* · close unknown: the chain could not be read$')|$(printf '%s\n' "$CLU_TICK" | /usr/bin/grep -c '^poker: sitrep .* · close [0-9][0-9]*:[0-9][0-9]')"

section "§CHAIN-LINEAR: sitrep_chain reads rows past 64,000 bytes in under two seconds, and hands the scheduler their line count, 1 for none"
# fails-when: the line count is a pattern substitution over the rows, which bash runs in time that grows with the square of
# the bytes, so the call over 130 KB of rows takes seconds (CL-2); or the count drifts from the rows' lines, so units_chain
# is handed a ceiling other than the line count, or other than 1 for no rows (CL-3 to CL-3c).
CL_SH="$TMPROOT/cl-chain.sh"
# The newest bash on PATH is the shell the hooks run under; the pattern substitution is slow beyond use under macOS's 3.2.
. "$(dirname "$0")/lib/newest-bash.sh"; CL_BASH="$(ht_newest_bash)"
cat > "$CL_SH" <<'CL'
# <hooks dir> <lib dir> chain -> the rows' bytes, sitrep_chain's exit and answer over 1200 rows, and the seconds it took
# <hooks dir> <lib dir> ceiling <file> <rows> -> the ceiling sitrep_chain hands units_chain, written to <file>
export LC_ALL=en_US.UTF-8
. "$2/loader.sh" 2>/dev/null; export BIONIC_LIB="$2"
bionic_need units.sh units_chain || exit 9
eval "$(awk '/^sitrep_chain[(][)] [{]/ { p = 1 } p; p && /^}/ { exit }' "$1/poker/sitrep.sh")"
now() { perl -MTime::HiRes=time -e 'printf "%.3f\n", time'; }
case "$3" in
chain)
  rows="$(awk -v tb=$'\t' 'BEGIN { for (i = 1; i <= 1200; i++) printf "R%d%stitle of row %d, long enough to read like a plan row%sbuild%sx%simplementor%s-%s10%sREQ-1%slib/a.sh%spending%s-%s-\n", i, tb, i, tb, tb, tb, tb, tb, tb, tb, tb, tb, tb }')"
  edges="$(printf 'R1\tR2\nR2\tR3\nR3\tR4')"
  t0="$(now)"; out="$(sitrep_chain p "$rows" "" "$edges")"; rc=$?; t1="$(now)"
  printf '%s|%s|%s|%s\n' "${#rows}" "$rc" "$out" "$(awk -v a="$t0" -v b="$t1" 'BEGIN { printf "%.2f", b - a }')" ;;
ceiling)
  CF="$4"; units_chain() { cat > /dev/null; printf '%s' "$1" > "$CF"; printf 'chain\t\t0\n'; }
  sitrep_chain p "$5" "" "" > /dev/null ;;
esac
CL
CL_OUT="$("$CL_BASH" "$CL_SH" "$BIONIC_HOOKS_DIR" "$SP_SCR/lib" chain)"
CL_BYTES="${CL_OUT%%|*}"; CL_REST="${CL_OUT#*|}"; CL_SECS="${CL_OUT##*|}"
expect_true "CL-1 precondition: the rows are past 64,000 bytes (${CL_BYTES:-none: $CL_OUT})" test "${CL_BYTES:-0}" -ge 64000
expect_eq "CL-1b …and sitrep_chain over them exits 0 with the chain R1 to R4, 40 min, the sizes the rows carry" \
  "0|chain	R1,R2,R3,R4	40" "${CL_REST%|*}"
expect_true "CL-2 the call over the rows answers in under two seconds (took ${CL_SECS:-none}s)" \
  awk -v s="${CL_SECS:-99}" 'BEGIN { exit !(s < 2) }'
cl_ceiling() { rm -f "$TMPROOT/cl-ceiling"; "$CL_BASH" "$CL_SH" "$BIONIC_HOOKS_DIR" "$SP_SCR/lib" ceiling "$TMPROOT/cl-ceiling" "$1"; cat "$TMPROOT/cl-ceiling" 2>/dev/null; }
expect_eq "CL-3 no rows are a ceiling of 1" "1" "$(cl_ceiling '')"
expect_eq "CL-3b one row is a ceiling of 1" "1" "$(cl_ceiling 'R1	a')"
expect_eq "CL-3c three rows are a ceiling of 3, each line counted whatever it holds" "3" "$(cl_ceiling $'R1\ta\n\nR3\tb c')"

section "§PAGES-STOP: the decision page, the review step's page and the severity page tell the orchestrator no stop at the cap or at a count of fixes"
# fails-when: a page says a count of fixes stops the run. What a raise carries is the decision page's alone, held by
# scale-profile.test.sh §WHOSE-CALL.
PG_ROOT="${BIONIC_HOOKS_DIR}/.."
for pg in skills/decision/SKILL.md skills/canonical-sdlc/steps/6.md payload/context/severity.md; do
  PG_TEXT="$(cat "$PG_ROOT/$pg")"
  expect_contains "PG-1 $pg reads, and names the section that says whose call a fix is" "Whose call it is" "$PG_TEXT"
  expect_absent "PG-1b $pg does not say a count of fixes stops the run" "stop the run" "$PG_TEXT"
  expect_absent "PG-1c $pg does not say three fixes on one component stop anything" "Three fixes on one component" "$PG_TEXT"
done
bash "$PG_ROOT/agents-src/render.sh" --check > "$TMPROOT/pg-render.out" 2>&1
expect_eq "PG-2 the committed pages match a fresh render (exit 0)" "0" "$?"

section "§QUEUE-STATUS: the status line, the tick's and --line's alike, names the landing in progress, the landings queued in record order and the last landed, in the words the sheet gives each row"
# fails-when: the status line skips the queue, so a queued row is missing from it (QS-1); it words a row another way
# than the sheet (QS-3); it keeps a landing in the queue after its row is published (QS-4); or the tick's line and --line differ (QS-2).
bound 180
RQS="$(make_repo queue-status)"; new_roster "$RQS"
QS_PLAN="$(wave_plan_at "$RQS" 'epic-99-fixture/wave-02-fixture.plan.md' "-" \
  "| T1 | 4 | build | the first row | implementor | — | 10 | REQ-1 | a.sh | landed |" \
  "| T2 | 4 | build | the second row | implementor | — | 10 | REQ-1 | b.sh | active |" \
  "| T3 | 4 | build | the third row | implementor | — | 10 | REQ-1 | c.sh | active |" \
  "| T4 | 4 | build | the fourth row | implementor | — | 10 | REQ-1 | d.sh | active |")"
QS_C="$(printf 'c%.0s' $(seq 40))"
qs_ev() { bash -c '. "$1/line.sh" && shift && line_event "$@"' _ "$SP_SCR/lib" "$QS_PLAN" "$@"; }
qs_ready() { qs_ev ready "row=$1" "name=wx-$1" "commit=$QS_C" "branch=wt/$1" "tree=/x/$1" suites=a.test.sh,b.test.sh,c.test.sh debt=none; }
qs_ready T1; qs_ev published row=T1 "commit=$QS_C" kind=queue by=orchestrator why=x
qs_ready T2; qs_ready T3; qs_ready T4
qs_ev candidate row=T2 "base=$QS_C" "commit=$QS_C" tree=/x/L suites=a.test.sh,b.test.sh,c.test.sh
qs_ev verdict row=T2 "commit=$QS_C" suite=a.test.sh result=green log=-
qs_line() { forget_digest "$RQS"; poke "$RQS" sitrep "$QS_PLAN" --line; QS_LINE="$OUT"; QS_RC="$RC"; poke "$RQS" sitrep "$QS_PLAN"; QS_SHEET="$OUT"; }
qs_line
expect_eq "QS-0 precondition: --line prints the status and exits 0" "0|1" "$QS_RC|$(printf '%s\n' "$QS_LINE" | /usr/bin/grep -c '^[0-9]* of [0-9]* tasks · owed: ')"
expect_eq "QS-1 --line ends on the landing in progress, the landings queued in order and the last landed" \
  "4/2 in its landing · 4/3, 4/4 queued · last landed 4/1" "$(printf '%s\n' "$QS_LINE" | sed -n 's/^.* · close [^·]* · //p')"
forget_digest "$RQS"; poke "$RQS" tick
qs_nocl() { sed 's/ · close [^·]* · / · close · /'; }  # the close is a clock minute, and the two runs may straddle one
expect_eq "QS-2 the tick's status line is --line's, byte for byte, but for the close's clock minute" "poker: sitrep $(printf '%s\n' "$QS_LINE" | qs_nocl)" \
  "$(printf '%s\n' "$OUT" | /usr/bin/grep '^poker: sitrep ' | qs_nocl)"
expect_eq "QS-3 the sheet words the same three rows: the first in its landing, the others queued behind the one before" \
  "T2 in its landing, 1 of 3 suites green|T3 queued behind 4/2|T4 queued behind 4/3" \
  "$(printf '%s\n' "$QS_SHEET" | sed -n 's/^task: id=\(T[234]\) .* note=\(.*\)$/\1 \2/p' | paste -sd'|' -)"
qs_ev published row=T2 "commit=$QS_C" kind=queue by=orchestrator why=x
qs_line
expect_eq "QS-4 a landing the log has published leaves the queue and is the last landed: the two rows left are queued" \
  "4/3, 4/4 queued · last landed 4/2" "$(printf '%s\n' "$QS_LINE" | sed -n 's/^.* · close [^·]* · //p')"
unbound

section "§DIAGNOSE: a failed confirming read's findings are fixed only after a diagnosis, asked of the second opinion and recorded since that read; each fix born after it carries its id"
# FIXTURE FIDELITY: a plan at Step 4, an adversarial reading failed at the code with one finding, fixed by T31, then a
# second adversarial reading failed at T31's head; a diagnosis planted before that second reading; the real verbs and
# the stub claude above, so no case reaches the live model.
# fails-when: the first failed reading's fix is refused or asked for a diagnosis (DG-1, DG-2); a fix of the confirming
# read's finding is born with no diagnosis, or one older than that read admits it (DG-3); a diagnosis is recorded with no
# opinion asked, or over an objection (DG-4); its record lacks the question, what was missed, the opinion's id or answer
# (DG-5); the fix born after it does not name it (DG-6); a diagnosis missing a fact is taken (DG-7); a typed rating's
# fix is born while one is owed (DG-3c).
bound 180
. "$(dirname "$0")/lib/fixed-reading.sh"
RDG="$(made_repo diagnose)"; PDG="$(s34_plan "$RDG" 4)"; LDG="$(plan_fixture_log "$PDG")"
DG_C1="$(s57_commit "$RDG" lib/x.sh 'T1: the code')"; DG_C2="$(s57_commit "$RDG" lib/f1.sh 'T31: the first fix')"
DG_R1=record/wave-01-fixture/critic-adversarial.md; DG_R2=record/wave-01-fixture/critic-adversarial-2.md
mkdir -p "$RDG/.bionic/docs/record/wave-01-fixture"
fr_record "$DG_C1" "$DG_C1" adversarial fail piece 1 > "$RDG/.bionic/docs/$DG_R1"
fr_record "$DG_C1" "$DG_C2" adversarial fail piece 1 > "$RDG/.bionic/docs/$DG_R2"
dg_log() { log_untag < "$LDG"; }
dg_plant() { printf '%s\n' "$@" >> "$LDG"; seal_fixture "$PDG" "$LDG"; }
dg_add() { ta_add "$RDG" "$1" 4 build "Fix $1. The defect is gone." bionic:implementor '—' 30 REQ-1 "$2" --born "$3"; }
dg_born() { dg_log | /usr/bin/grep "ev=born|row=$1|" || :; }
dg_diag() { poke "$RDG" diagnose adversarial 'the writers share one error path' --cause 'each writer drops its own error' \
  --belongs 'lib/f.sh' --adds 20 "$@"; }
dg_calls() { dg_log | /usr/bin/grep -c '|ev=ruling|.*|by=diagnosis|' || :; }
dg_plant "$(fr_proof "$DG_C1" "$DG_R1" adversarial fail piece 2026-11-02T00:02:00Z)"

op_reply '{\"ok\": true}'
dg_add T31 lib/f1.sh "$DG_R1#1"
expect_eq "DG-1 AC-5.1 a fix of the question's first failed reading is born (exit 0), and no diagnosis is in the log" "0|1|0" \
  "$RC|$(dg_born T31 | /usr/bin/grep -c .)|$(dg_calls)"
expect_absent "DG-1b …its born event names no diagnosis (DG-1 read the line)" "diag=" "$(dg_born T31)"
dg_add T35 lib/f2.sh 'review S2 on'
expect_eq "DG-1c a typed rating's fix, no diagnosis owed, is born (exit 0)" "0|1" "$RC|$(dg_born T35 | /usr/bin/grep -c .)"
dg_diag --missed 'each fix read one writer'
expect_eq "DG-2 a diagnosis with no failed confirming read is refused (exit 1), no opinion asked, nothing recorded" "1|0|0" \
  "$RC|$(op_count)|$(dg_calls)"
expect_contains "DG-2b …saying the first failed reading's findings are fixed directly" "fixed directly" "$OUT"

DG_OLD="$(bash -c '. "$1/time.sh" && iso_epoch 2026-11-02T00:03:00Z' _ "$SP_SCR/lib")"
dg_plant "run/v1|ev=ruling|id=rdg-old|row=|writer=-|question=adversarial|recorded=$DG_OLD|cause=an older cause|belongs=lib|missed=an older miss|adds=5|opinion=o-old|answer=pass|by=diagnosis|text=an older call|at=2026-11-02T00:03:00Z" \
  "$(fr_proof "$DG_C2" "$DG_R2" adversarial fail piece 2026-11-02T00:05:00Z)"
dg_add T32 lib/f1.sh "$DG_R2#1"
expect_eq "DG-3 AC-5.2 a fix of the failed confirming read's finding, a diagnosis recorded only before that read, is refused (exit 1): nothing born, one unborn event" \
  "1|0|1" "$RC|$(dg_born T32 | /usr/bin/grep -c .)|$(dg_log | /usr/bin/grep -c 'ev=unborn|row=T32|' || :)"
expect_contains "DG-3b …naming the diagnose verb and each fact it takes" \
  "diagnose adversarial '<what the next fix changes>' --cause '<the cause behind the failures>' --belongs '<where it belongs>' --missed '<why the last attempt missed it>' --adds <minutes>" "$OUT"
dg_add T36 lib/f3.sh 'review S2 on'
expect_eq "DG-3c …one while it is owed is refused (exit 1): nothing born" "1|0" "$RC|$(dg_born T36 | /usr/bin/grep -c .)"
expect_regex "DG-3d …told to name its finding" "names no finding, while adversarial owes a diagnosis.*task-add T36 --born <record>#<n>" "$OUT"

op_reply '{\"ok\": false, \"reason\": \"merge the writers first\"}'
dg_diag --missed 'each fix read one writer'
expect_eq "DG-4 AC-5.3 the second opinion objects: refused (exit 1), asked once, its objection recorded and no diagnosis" "1|1|1|1" \
  "$RC|$(op_count)|$(dg_log | /usr/bin/grep -c '|ev=opinion|.*|answer=object|reason=merge the writers first|' || :)|$(dg_calls)"
op_reply '{\"ok\": true}'
dg_diag --missed 'each fix read one writer'
DG_ID="$(printf '%s\n' "$OUT" | sed -n 's/^poker: diagnose — \(r[^ ]*\) .*/\1/p')"
DG_L="$(dg_log | /usr/bin/grep "|ev=ruling|id=$DG_ID|" || :)"
DG_O="$(dg_log | /usr/bin/grep '|ev=opinion|.*|answer=pass|' | sed -n 's/^run\/v1|ev=opinion|id=\(o[^|]*\)|.*/\1/p' | tail -1)"
expect_eq "DG-5 AC-5.3 the opinion passing: the diagnosis is recorded (exit 0), the opinion asked once" "0|1|2" "$RC|$(op_count)|$(dg_calls)"
expect_regex "DG-5b …one call of no writer, holding its question, cause, where it belongs, what was missed, its minutes, the opinion's id and answer" \
  "\|row=\|writer=-\|question=adversarial\|recorded=[0-9]+\|cause=each writer drops its own error\|belongs=lib/f.sh\|missed=each fix read one writer\|adds=20\|opinion=$DG_O\|answer=pass\|by=diagnosis\|text=the writers share one error path\|" "$DG_L"
dg_add T32 lib/f1.sh "$DG_R2#1"
expect_eq "DG-6 AC-5.4 the fix of the confirming read's finding is born now (exit 0)" "0|1" "$RC|$(dg_born T32 | /usr/bin/grep -c .)"
expect_contains "DG-6b …its born event names the newest diagnosis since that read, never the older one" "|diag=$DG_ID|" "$(dg_born T32)"
expect_contains "DG-6c …and task-add says so" "task-add — T32 carries the diagnosis $DG_ID" "$OUT"
dg_add T36 lib/f3.sh 'review S2 on'
expect_eq "DG-6d …and born once it is recorded (exit 0)" "0|1" "$RC|$(dg_born T36 | /usr/bin/grep -c .)"
poke "$RDG" diagnose adversarial 'x' --cause c --belongs b --adds 5
expect_eq "DG-7 a diagnosis with no --missed is the usage error (exit 2), nothing recorded" "2|2" "$RC|$(dg_calls)"
expect_contains "DG-7b …naming it" "--missed" "$OUT"
poke "$RDG" diagnose speed 'x' --cause c --belongs b --missed m --adds 5
expect_eq "DG-7c a diagnosis of no question the run reads is refused (exit 1), nothing recorded" "1|2" "$RC|$(dg_calls)"
unbound


section "§LOOP-STOP: past the cap of three passes a question takes no diagnosis and no fix, its waive ask opens once with two answers, and the rest of the run carries on"
# FIXTURE FIDELITY: §59's world at Step 4 and the reviewer w-crit dealt adversarial; each
# adversarial reading registered by proof-add, the structure reading planted; the real verbs, the stub claude above and
# replies typed into the session's record; the commit wall's and the release card's openers called with their operands.
# fails-when: the cap is under three, so the second diagnosis is refused (LS-1b); a fourth diagnosis is taken (LS-2); the failed reading past the cap opens no ask, a
# second, or one without both answers, the diagnosis or the finding (LS-3); a diagnosis or a fix of the question is
# taken before the reply (LS-4, LS-5); a refusal or another opener opens a second round (LS-6); the stop holds a fix of
# another question (LS-7); a further failed reading closes the open round unanswered and puts it again (LS-7b, LS-7c);
# another pass admits no diagnosis, or two (LS-8, LS-9); a refusal after the person's answer puts the ask again for a
# reading registered before that answer (LS-8a3, LS-9, LS-14); the ask does not open again at the next failure (LS-11,
# LS-15); a waive answer admits a diagnosis (LS-12); another pass is taken as a waiver, or waive is not (LS-8a, LS-13);
# a refusal after the waiver does not say the question is waived (LS-14b, LS-14c); a typed rating's fix is born (LS-5c).
bound 300
. "$(dirname "$0")/lib/fixed-reading.sh"
LS_ADV="$S59_REL/critic-adversarial.md"
s59_world loop-stop "" "| T1 | 4 | build | the code | implementor | — | 30 | REQ-1 | a.sh | — | — | landed |  |" \
  "| T6 | 6 | review | the critic's read | — | — | 30 | REQ-1 | $LS_ADV | — | — | pending | approval:plan, live:head:adversarial |"
RLS="$R59W"; PLS="$P59W"; LLS="$(plan_fixture_log "$PLS")"; LS_WT="$RLS/.worktrees/01-fixture"
printf '%s|questions=adversarial\n' "$(roster_row_fixture session="$SID" name=w-crit agent_id=a-w-crit subagent_type=bionic:critic \
  status=confirmed deliverable="$LS_ADV" files="$LS_ADV")" >> "$(roster_of "$RLS")"
ls_log() { log_untag < "$LLS"; }
ls_rec() { [ "$1" = 1 ] && printf 'record/wave-01-fixture/critic-adversarial.md' || printf 'record/wave-01-fixture/critic-adversarial-%s.md' "$1"; }
ls_read() {  # <n> <from> <to> -> OUT, RC: the n-th adversarial reading, failed with one finding, registered by proof-add
  fr_record "$2" "$3" adversarial fail piece 1 > "$RLS/.bionic/docs/$(ls_rec "$1")"
  bash -c '. "$1/log.sh" && RUN_LOG="$2" log_append dispatch row=T6 name=w-crit brief=b sum=s' _ "$SP_SCR/lib" "$LLS"
  poke "$RLS" proof-add review "$(ls_rec "$1")" --question adversarial --reader w-crit
}
ls_add() { ta_add "$RLS" "$1" 4 build "Fix $1. The defect is gone." bionic:implementor '—' 30 REQ-1 "$2" --born "$3"; }
ls_diag() { spoke "$RLS" diagnose adversarial 'the writers share one error path' --cause 'each writer drops its own error' \
  --belongs 'lib/f.sh' --missed 'each fix read one writer' --adds 20; }
ls_diags() { ls_log | /usr/bin/grep -c '|ev=ruling|.*|by=diagnosis|' || :; }
ls_born() { ls_log | /usr/bin/grep -c "|ev=born|row=$1|" || :; }
ls_cap_opens() { ls_log | /usr/bin/grep -c '|ev=ask|key=waive:adversarial|.*|answers=another pass;waive' || :; }
ls_answers() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; OWED_ROOT="$2" OWED_PLAN="$3" owed_answers_of waive:adversarial' _ "$SP_SCR/lib" "$RLS" "$PLS" | paste -sd';' -; }
ls_prompt() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; OWED_ROOT="$2" OWED_PLAN="$3" owed_list' _ "$SP_SCR/lib" "$RLS" "$PLS" | awk -F'\t' '$1 == "waive:adversarial" { print $4 }'; }
ls_loops() { ls_log | /usr/bin/grep -cE '\|ev=ask\|key=waive:adversarial\|(.*\|)?reply=loop' || :; }
ls_opener() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; OWED_ROOT="$2" OWED_PLAN="$3" owed_open --answers "$4" waive:adversarial "$5" "$6"' _ "$SP_SCR/lib" "$RLS" "$PLS" "$@"; }
LS_BASE="$(git -C "$RLS" rev-parse "$S59W_A^")"
op_reply '{\"ok\": true}'
ls_read 1 "$LS_BASE" "$S59W_A"; LS_RC="$RC"; ls_add T31 lib/f1.sh "$(ls_rec 1)#1"; LS_RC="$LS_RC|$RC"
ls_read 2 "$S59W_A" "$S59W_B"; LS_RC="$LS_RC|$RC"; ls_diag; LS_RC="$LS_RC|$RC"
LS_D1="$(printf '%s\n' "$OUT" | sed -n 's/^poker: diagnose — \(r[^ ]*\) .*/\1/p')"
ls_add T32 lib/f1.sh "$(ls_rec 2)#1"; LS_RC="$LS_RC|$RC"
expect_eq "LS-1 setup: two failed readings registered, the first fixed directly, the diagnosis of the second recorded and its fix born" \
  "0|0|0|0|0|1|1" "$LS_RC|$(ls_diags)|$(ls_born T32)"
[ "$LS_RC" = "0|0|0|0|0" ] || show_out 4
ls_read 3 "$S59W_A" "$S59W_B"; LS_RC="$RC"; ls_diag; LS_RC="$LS_RC|$RC"
ls_read 4 "$S59W_A" "$S59W_B"; LS_RC="$LS_RC|$RC"; ls_diag; LS_RC="$LS_RC|$RC"
expect_eq "LS-1b two more failed readings each take their diagnosis, three in all, under the cap of three" \
  "0|0|0|0|3" "$LS_RC|$(ls_diags)"
: > "$OP_DIR/count"; ls_diag
expect_eq "LS-2 AC-5.5 a fourth diagnosis within the pass, the cap of 3 spent, is refused (exit 1): no opinion asked, three diagnoses" "1|0|3" \
  "$RC|$(op_count)|$(ls_diags)"
expect_contains "LS-2b …naming the cap" "3 diagnoses, the cap of 3" "$OUT"
ls_read 5 "$S59W_B" "$S59W_C"
LS_OPEN="$(ls_log | /usr/bin/grep '|ev=ask|key=waive:adversarial|.*|answers=another pass;waive' || :)"
expect_eq "LS-3 AC-5.6 the third failed reading, past the cap, registers (exit 0) and opens one round of its waive ask, its two answers another pass and waive" \
  "0|1|another pass;waive" "$RC|$(ls_cap_opens)|$(ls_answers)"
expect_eq "LS-3b …the round open before it closed by the loop, with no answer and no message" "1|0" \
  "$(ls_loops)|$(ls_log | /usr/bin/grep -E '\|ev=ask\|key=waive:adversarial\|(.*\|)?reply=loop' | /usr/bin/grep -c 'message=' || :)"
expect_contains "LS-3c …its question names the diagnosis" "$LS_D1" "$LS_OPEN"
expect_contains "LS-3d …and the open finding" "$(ls_rec 5)#1" "$LS_OPEN"
LS_P1="$(ls_prompt)"
expect_contains "LS-3e …its open round's text names the reading it was put for" "failed again at $(ls_rec 5)," "$LS_P1"
SAID_AT=2030-01-01T00:00:00.000Z said_as typed "$RLS" 'carry on'
: > "$OP_DIR/count"; ls_diag
expect_eq "LS-4 AC-5.6 before the reply a diagnosis is refused (exit 1): no opinion asked, three diagnoses, the ask unchanged" "1|0|3|1" \
  "$RC|$(op_count)|$(ls_diags)|$(ls_cap_opens)"
expect_contains "LS-4b …saying how the person answers" 'Reply "another pass" or "waive".' "$OUT"
ls_add T33 lib/f1.sh "$(ls_rec 5)#1"
expect_eq "LS-5 AC-5.6 a fix of the failed reading's finding is refused (exit 1): nothing born, one unborn event" "1|0|1" \
  "$RC|$(ls_born T33)|$(ls_log | /usr/bin/grep -c '|ev=unborn|row=T33|' || :)"
expect_contains "LS-5b …naming the cap and the ask" "past its cap" "$OUT"
ls_add T37 lib/f3.sh 'review S2 on'
expect_eq "LS-5c …and of a typed rating, told to name its finding: no second round" "1|0|1|1" \
  "$RC|$(ls_born T37)|$(ls_cap_opens)|$(outg -c 'names no finding, while adversarial is past its cap')"
ls_add T33 lib/f1.sh "$(ls_rec 5)#1"; LS_RC="$RC"
ls_opener waive "waiver: adversarial" "commit refused — adversarial: the newest review is result=fail"; LS_RC="$LS_RC|$?"
ls_opener "1;waive;withhold" "waive: adversarial" "poker: adversarial is decision 1 on the release approval card"; LS_RC="$LS_RC|$?"
expect_eq "LS-6 AC-5.6 a second refusal, the commit wall's opener and the release card's leave the one round, its answers kept" \
  "1|0|0|1|another pass;waive" "$LS_RC|$(ls_cap_opens)|$(ls_answers)"
LS_S=record/wave-01-fixture/critic-structure.md
fr_record "$S59W_B" "$S59W_C" structure fail piece 1 > "$RLS/.bionic/docs/$LS_S"
printf '%s\n' "$(fr_proof "$S59W_C" "$LS_S" structure fail piece 2026-11-02T00:30:00Z)" >> "$LLS"; seal_fixture "$PLS" "$LLS"
ls_add T40 lib/s1.sh "$LS_S#1"
expect_eq "LS-7 AC-5.7 a fix of a structure finding is born (exit 0) while adversarial is stopped" "0|1" "$RC|$(ls_born T40)"
( printf 'C2\n' >> "$LS_WT/a.sh" && git -C "$LS_WT" commit -qam "landing C2" ) >/dev/null 2>&1
ls_read 6 "$S59W_C" "$(git -C "$LS_WT" rev-parse HEAD)"; [ "$RC" = 0 ] || show_out 4
expect_eq "LS-7b AC-5.6 one more failed reading while the round at the cap is open registers (exit 0) and leaves that one round open, unanswered, its answers kept" \
  "0|1|1|another pass;waive" "$RC|$(ls_cap_opens)|$(ls_loops)|$(ls_answers)"
expect_eq "LS-7c …its text the one first put" "$LS_P1" "$(ls_prompt)"
expect_contains "LS-7d …while the reading's own finding stands open where the tick and the release check read findings" \
  "$(ls_rec 6)#1" "$(bash -c '. "$1/proof.sh" || exit 1; proof_findings_standing "$2" "$3"' _ "$SP_SCR/lib" "$PLS" "$RLS" | awk '{ print $1 }')"
SAID_AT=2030-01-01T00:00:30.000Z said_as typed "$RLS" 'another pass'; LS_M="30000000-0000-4000-8000-$(printf '%012d' "$SAID_N")"
ls_waivers() { ls_log | /usr/bin/grep -c '|ev=waiver|question=adversarial|' || :; }
spoke "$RLS" waive adversarial
expect_eq "LS-8a the person's another pass waives nothing: waive is refused (exit 1), no waiver event, the round open with both answers" \
  "1|0|another pass;waive" "$RC|$(ls_waivers)|$(ls_answers)"
expect_contains "LS-8a2 …naming the verb that acts on it" "session-poker.sh diagnose adversarial" "$OUT"
ls_add T35 lib/f1.sh "$(ls_rec 6)#1"
expect_eq "LS-8a3 after the another pass, a fix of the newer reading's finding is refused (exit 1) before the diagnosis and opens no round: the one, open, its answers kept" \
  "1|0|1|another pass;waive" "$RC|$(ls_born T35)|$(ls_cap_opens)|$(ls_answers)"
: > "$OP_DIR/count"; ls_diag
expect_eq "LS-8 the person's another pass admits the diagnosis (exit 0), asked of the second opinion once" "0|1|4" "$RC|$(op_count)|$(ls_diags)"
expect_eq "LS-8b …and closes the round by the diagnosis, naming the message" "1" \
  "$(ls_log | /usr/bin/grep -c "|ev=ask|key=waive:adversarial|.*|reply=diagnose|message=$LS_M" || :)"
ls_diag
expect_eq "LS-9 another pass admits one diagnosis and no more: the next is refused (exit 1), opening no round" "1|4|1|" \
  "$RC|$(ls_diags)|$(ls_cap_opens)|$(ls_answers)"
ls_add T33 lib/f1.sh "$(ls_rec 5)#1"
expect_eq "LS-10 the fix of the failed reading's finding is born now (exit 0)" "0|1" "$RC|$(ls_born T33)"
( printf 'D\n' >> "$LS_WT/a.sh" && git -C "$LS_WT" commit -qam "landing D" ) >/dev/null 2>&1
ls_read 7 "$S59W_C" "$(git -C "$LS_WT" rev-parse HEAD)"
expect_eq "LS-11 the next failed reading, past the cap again, opens the ask at the cap again with both answers" "0|2|another pass;waive" \
  "$RC|$(ls_cap_opens)|$(ls_answers)"
LS_H="$(git -C "$LS_WT" rev-parse HEAD)"
( printf 'E\n' >> "$LS_WT/a.sh" && git -C "$LS_WT" commit -qam "landing E" ) >/dev/null 2>&1
ls_read 8 "$LS_H" "$(git -C "$LS_WT" rev-parse HEAD)"; LS_RC="$RC"
SAID_AT=2030-01-01T00:01:00.000Z said_as typed "$RLS" 'waive'
ls_diag
expect_eq "LS-12 one more failed reading registered (exit 0) before the reply, the person's waive admits no diagnosis (exit 1): the count stays, the round open" \
  "0|1|4|2|another pass;waive" "$LS_RC|$RC|$(ls_diags)|$(ls_cap_opens)|$(ls_answers)"
expect_contains "LS-12b …naming the verb that acts on it" "session-poker.sh waive adversarial" "$OUT"
spoke "$RLS" waive adversarial
expect_eq "LS-13 the same waive, unspent, waives the question (exit 0): one waiver event, the ask closed" "0|1|" \
  "$RC|$(ls_waivers)|$(ls_answers)"
: > "$OP_DIR/count"; ls_diag; LS_RC="$RC"; LS_OUT="$OUT"
ls_add T34 lib/f1.sh "$(ls_rec 8)#1"
expect_eq "LS-14 after the waiver, a diagnosis and a fix of the newer reading are refused (exit 1 each) and put the ask no second time: no opinion asked, two rounds, none open" \
  "1|1|0|0|2|" "$LS_RC|$RC|$(op_count)|$(ls_born T34)|$(ls_cap_opens)|$(ls_answers)"
expect_regex "LS-14b …the diagnosis's refusal saying the question is waived and the run goes on" \
  'diagnose refused — adversarial is waived: .* Go on: bash [^ ]*/session-poker\.sh tick says what is next\.' "$LS_OUT"
expect_regex "LS-14c …and the fix's" 'task-add refused — adversarial is waived: .* Go on: bash [^ ]*/session-poker\.sh tick says what is next\.' "$OUT"
expect_absent "LS-14d …asking the person nothing" "the person is asked" "$OUT"
LS_H="$(git -C "$LS_WT" rev-parse HEAD)"
( printf 'F\n' >> "$LS_WT/a.sh" && git -C "$LS_WT" commit -qam "landing F" ) >/dev/null 2>&1
ls_read 9 "$LS_H" "$(git -C "$LS_WT" rev-parse HEAD)"
expect_eq "LS-15 a reading that fails after the waiver registers (exit 0) and opens the ask at the cap again with both answers" \
  "0|3|another pass;waive" "$RC|$(ls_cap_opens)|$(ls_answers)"
unbound

finish
