#!/bin/bash
# The regression's old spellings: the plan-read rows stay, the typed and config rows are gone.
# Owns payload/scripts/lib/alias.sh and the seam each old spelling is met at: a person-typed or config spelling is refused naming the new one,
# and a spelling a past tool wrote into a plan is read as it always was.
#
# §ALIAS-MAP: the map's four plan-read rows answer the old and the new spelling with one answer, silently.
# §GONE: each typed or config spelling is refused naming the new one, through the library and the real verb; the new spelling still works.
# §ALIAS-PLAN: a 1.20.0 plan (kind=floor, proof:floor, born: floor … of=floor) judges as its renamed twin does.
# §AGREE: old and new spellings reach one implementation, and no production line outside alias.sh spells an old token.
#
# Usage: bash tests/run.sh --only regression-rename.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/swept-marker.sh"
. "$(dirname "$0")/lib/live-answer.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"

POKER="${BIONIC_HOOKS_DIR}/session-poker.sh"
LIB="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"
ALIAS_SH="$LIB/alias.sh"
S46_LIB="$LIB/proof.sh"
. "$(dirname "$0")/session-poker.prelude.sh"


# al <function> <args...> -> stdout of one alias.sh function in a clean shell; stderr to $TMPROOT/al.err
al() {
  bash -c '. "$1" || exit 9; shift; "$@"' _ "$ALIAS_SH" "$@" 2> "$TMPROOT/al.err"
}
al_err() { cat "$TMPROOT/al.err" 2>/dev/null; }
# tok <kind> <value> -> ALIAS_TOKEN as alias_read sets it, the way proof.sh reads it; stderr to $TMPROOT/al.err
tok() {
  bash -c '. "$1" || exit 9; alias_read "$2" "$3"; printf "%s\n" "$ALIAS_TOKEN"' _ "$ALIAS_SH" "$1" "$2" 2> "$TMPROOT/al.err"
}
# gone <function> <args...> -> `gone|<the refusal's sentence>` when the library refuses the spelling, `kept|` when it does not
gone() {
  bash -c '. "$1" || exit 9; fn="$2"; shift 2; if "$fn" "$@"; then printf "gone|%s" "$ALIAS_GONE_SAID"; else printf "kept|"; fi' _ "$ALIAS_SH" "$@" 2> "$TMPROOT/al.err"
}

section "§ALIAS-MAP: alias_read answers the four plan-read rows, the new spelling and the old one alike, both silently"
expect_true "AM-0 lib/alias.sh exists and passes bash -n" bash -n "$ALIAS_SH"
for am_pair in \
  "kind|floor|regression" \
  "reads|proof:floor|proof:regression" \
  "born|floor|regression" \
  "born-of|floor|regression"; do
  IFS='|' read -r am_k am_old am_new <<< "$am_pair"
  expect_eq "AM-$am_k-1 alias_read $am_k $am_new is $am_new" "$am_new" "$(tok "$am_k" "$am_new")"
  expect_eq "AM-$am_k-1b …and says nothing on stderr" "" "$(al_err)"
  expect_eq "AM-$am_k-2 alias_read $am_k $am_old is $am_new" "$am_new" "$(tok "$am_k" "$am_old")"
  expect_eq "AM-$am_k-2b …and says nothing on stderr either: a plan's old token is read silently, nobody is told to edit a record" "" "$(al_err)"
done
expect_eq "AM-3 a word the map does not carry is answered as itself" "review" "$(tok kind review)"
expect_eq "AM-3b …a typed spelling is not in the map any more: the verb floor-run is answered as itself" "floor-run" "$(tok verb floor-run)"
expect_eq "AM-3c …silently" "" "$(al_err)"
expect_eq "AM-5 alias_spellings born names the new spelling first, then the old (the born reader's alternation)" "regression floor" \
  "$(al alias_spellings born | paste -sd' ' -)"
expect_eq "AM-5b …and nothing for the verb, whose old spelling is gone" "" "$(al alias_spellings verb)"
expect_eq "AM-6 the removed readers are not defined: alias_cell, alias_config, alias_keyed, alias_spellings log" "0|0|0" \
  "$(bash -c '. "$1"; for f in alias_cell alias_config alias_keyed; do declare -F "$f" >/dev/null && c=$((c + 1)); done; printf "%s" "${c:-0}"' _ "$ALIAS_SH")|$(bash -c '. "$1"; alias_spellings log | grep -c .' _ "$ALIAS_SH" | tr -d ' ')|$(bash -c '. "$1"; declare -F alias_gone >/dev/null && echo 0' _ "$ALIAS_SH")"

section "§GONE: the library refuses each typed and config spelling and names the new one; the new spelling is kept"
for go_row in \
  "alias_gone|verb|floor-run|regression-run|floor-run is gone; write regression-run" \
  "alias_gone|proof-kind|floor|regression|proof-add floor is gone; write proof-add regression" \
  "alias_gone|born-operand|floor:|regression:|--born floor: is gone; write --born regression:"; do
  IFS='|' read -r go_fn go_k go_old go_new go_say <<< "$go_row"
  expect_eq "GO-$go_k-1 $go_fn $go_k $go_old is refused, naming the new spelling" "gone|$go_say" "$(gone "$go_fn" "$go_k" "$go_old")"
  expect_eq "GO-$go_k-1b …$go_new beside it is kept" "kept|" "$(gone "$go_fn" "$go_k" "$go_new")"
  expect_eq "GO-$go_k-1c …a word of no row is kept" "kept|" "$(gone "$go_fn" "$go_k" review)"
done
expect_eq "GO-config-1 a config text carrying the floor: key is refused, naming regression-command:" "gone|floor: is gone; write regression-command:" \
  "$(gone alias_gone_text config "$(printf 'poker-interval: 20m\nfloor: bash old.sh\n')")"
expect_eq "GO-config-1b …with the new key beside it too: the old key is still refused, never read past" "gone|floor: is gone; write regression-command:" \
  "$(gone alias_gone_text config "$(printf 'floor: bash old.sh\nregression-command: bash new.sh\n')")"
expect_eq "GO-config-1c …the new key alone is kept" "kept|" "$(gone alias_gone_text config 'regression-command: bash new.sh')"
expect_eq "GO-config-1d …and floor-attestation:, another key that begins with the word, is not this one" "kept|" "$(gone alias_gone_text config 'floor-attestation: yes')"
expect_eq "GO-rigor-1 a text carrying rigor-floor: is refused, naming rigor-minimum:" "gone|rigor-floor: is gone; write rigor-minimum:" \
  "$(gone alias_gone_text rigor-key "$(printf 'x: 1\nrigor-floor: double \r\n')")"
expect_eq "GO-rigor-1b …rigor-minimum: beside it is kept" "kept|" "$(gone alias_gone_text rigor-key "$(printf 'x: 1\nrigor-minimum: double\n')")"
expect_eq "GO-silent-1 the refusals say it once, in their sentence: nothing reaches stderr" "" "$(al_err)"

# rr_whole <plan>: the plan names its whole run, T6, which regression-run --for answers.
rr_whole() { awk '{ print } /^\| T5 \| 5 \| verify/ { print "| T6 | 5 | test | the whole run | — | 30 | REQ-1 | .bionic/docs/record/wave-01-fixture/T6.md | — | — | — |" }' "$1" > "$1.t" && mv "$1.t" "$1"; }

section "§GONE-VERB: floor-run, floor: and proof-add floor are refused by the real verb, naming the new spelling; regression-run, regression-command: and proof-add regression beside each work"
# A plan bound to this session, its branch in a linked worktree one commit ahead, and a declared command that is a stub printing a runner's verdict.
AV_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
RAV="$(make_repo gone-verbs)"; ( cd "$RAV" && git commit -q --allow-empty -m init )
PAV="$(s42_plan "$RAV" 4)"; rr_whole "$PAV"
( cd "$RAV" && git worktree add -q -b wave/01-fixture "$RAV/.worktrees/01-fixture" \
  && git -C "$RAV/.worktrees/01-fixture" commit -q --allow-empty -m "wave work" ) >/dev/null 2>&1
AV_W="$(git -C "$RAV/.worktrees/01-fixture" rev-parse HEAD 2>/dev/null)"
AV_REC="$RAV/.bionic/docs/record/wave-01-fixture"; mkdir -p "$AV_REC"
AV_STUB="$TMPROOT/av-regression.sh"
printf '#!/bin/bash\necho "Gating: 4 passed, 0 failed"\nexit 0\n' > "$AV_STUB"
av_logs() { ls "$AV_REC"/regression-run-*.log "$AV_REC"/floor-run-*.log 2>/dev/null | awk 'END { print NR + 0 }'; }   # -> the run logs the record holds, by either name
expect_regex "GV-0 precondition: the working head is a 40-hex commit" '^[0-9a-f]{40}$' "$AV_W"

printf 'regression-command: bash %s\n' "$AV_STUB" > "$RAV/.bionic/config.yaml"
poke "$RAV" regression-run --for T6
expect_eq "GV-1 regression-run runs the declared regression-command: (exit 0)" "0" "$RC"
expect_true "GV-1b …and writes its log as regression-run-<head>.log" test -f "$AV_REC/regression-run-$AV_W.log"
expect_eq "GV-1c …and prints no word about a spelling" "0" "$(printf '%s\n' "$OUT" | /usr/bin/grep -c -e 'deprecated' -e ' is gone' | tr -d ' ')"
poke "$RAV" floor-run
expect_eq "GV-2 floor-run, on the same config, is refused (exit 1)" "1" "$RC"
expect_contains "GV-2b …the refusal names the new verb" "floor-run is gone; write regression-run" "$OUT"
expect_eq "GV-2c …and nothing ran: the one log of GV-1 is all the record holds" "1" "$(av_logs)"
poke "$RAV" proof-add floor "record/wave-01-fixture/regression-run-$AV_W.log"
expect_eq "GV-3 proof-add floor, citing the log GV-1 wrote, is refused (exit 1)" "1" "$RC"
poke "$RAV" proof-add regression "record/wave-01-fixture/regression-run-$AV_W.log"
expect_eq "GV-3d proof-add regression citing the same log works (exit 0)" "0" "$RC"

printf 'floor: bash %s\n' "$AV_STUB" > "$RAV/.bionic/config.yaml"
poke "$RAV" regression-run --for T6
expect_eq "GV-4 regression-run with only the old floor: key is refused (exit 1)" "1" "$RC"
expect_contains "GV-4b …the refusal names the new key" "floor: is gone; write regression-command:" "$OUT"
expect_eq "GV-4c …and nothing ran: still the one log" "1" "$(av_logs)"
printf 'floor: bash %s\nregression-command: bash %s\n' "$AV_STUB" "$AV_STUB" > "$RAV/.bionic/config.yaml"
poke "$RAV" regression-run --for T6
expect_eq "GV-4d …and with both keys written the old one is refused all the same (exit 1)" "1|1" "$RC|$(av_logs)"
expect_contains "GV-4e …naming the new key" "floor: is gone; write regression-command:" "$OUT"
printf 'regression-command: bash %s\n' "$AV_STUB" > "$RAV/.bionic/config.yaml"
poke "$RAV" regression-run --for T6
expect_eq "GV-4f the new key alone runs again (the refusals above were the old key's, not the verb's): second log, exit 0" "0|2" "$RC|$(av_logs)"
POKE_BOUND="$AV_BOUND_WAS"

section "§GONE-BORN: --born floor:<suite> is refused naming the new spelling; --born regression:<suite> writes its row"
# The run's log carries a regression proof with owed=a.test.sh,b.test.sh, which backs the marker.
AB_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
RAB="$(make_repo gone-born)"; ( cd "$RAB" && git commit -q --allow-empty -m init )
AB_C1="$(git -C "$RAB" rev-parse HEAD)"
git -C "$RAB" branch wave/01-fixture
PAB="$(s42_plan "$RAB" 4)"
printf 'run/v1|ev=proof|kind=regression|head=%s|evidence=record/wave-01-fixture/floor.txt|owed=a.test.sh,b.test.sh|at=2026-10-14T00:00:00Z\n' "$AB_C1" \
  >> "$RAB/.bionic/docs/record/wave-01-fixture/run.log"
seal_fixture "$PAB" "$RAB/.bionic/docs/record/wave-01-fixture/run.log"
ta_add "$RAB" T6 4 build 'fix the red. The red suite turns green.' bionic:implementor '—' 30 REQ-5 'lib/c.sh' --born regression:a.test.sh
expect_eq "GB-1 task-add --born regression:a.test.sh, which the regression proof owes, exits 0, born with no other row edited" "0|same" \
  "$RC|$(cmp -s "$TMPROOT/s42-before" "$PAB" && echo same)"
ta_add "$RAB" T7 4 build 'fix the other red. The other red suite turns green.' bionic:implementor '—' 30 REQ-5 'lib/d.sh' --born floor:b.test.sh
expect_eq "GB-2 task-add --born floor:b.test.sh is refused (exit 1)" "1" "$RC"
expect_contains "GB-2b …the refusal names the new operand" "--born floor: is gone; write --born regression:" "$OUT"
POKE_BOUND="$AB_BOUND_WAS"

section "§GONE-LOG: the one-run glob reads regression-run-<sha>.log; a floor-run-<sha>.log is not the head's whole run"
# A stub tests/run.sh at the head, no config key, no proof; under the old log name the log is not read, so the run goes.
GL_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
RGL="$(make_repo gone-log)"; ( cd "$RGL" && git commit -q --allow-empty -m init )
GL_SEEN="$TMPROOT/gl-seen"
mkdir -p "$RGL/tests"
printf '#!/bin/bash\nprintf "ran\\n" >> "%s"\nprintf "head=x dirty=0\\nGating: 1 passed, 0 failed\\n"\n' "$GL_SEEN" > "$RGL/tests/run.sh"
printf 'printf "a.test.sh\\t3\\n" >> "$BIONIC_TEST_TIMING"\n' >> "$RGL/tests/run.sh"   # the runner's one seconds row, to the file the verb names
printf '#!/bin/bash\nexit 0\n' > "$RGL/tests/a.test.sh"
( cd "$RGL" && git add tests && git commit -qm suites ) >/dev/null 2>&1
PGL="$(s42_plan "$RGL" 4)"; rr_whole "$PGL"; GL_REC="$RGL/.bionic/docs/record/wave-01-fixture"
printf 'run/v1|ev=published|row=T2|at=2026-10-04T00:30:00Z\n' >> "$GL_REC/run.log"   # the build rows landed: a whole read waits on none open
seal_fixture "$PGL" "$GL_REC/run.log"
( cd "$RGL" && git worktree add -q -b wave/01-fixture "$RGL/.worktrees/01-fixture" \
  && git -C "$RGL/.worktrees/01-fixture" commit -q --allow-empty -m "wave work" ) >/dev/null 2>&1
GL_W="$(git -C "$RGL/.worktrees/01-fixture" rev-parse HEAD 2>/dev/null)"
gl_ran() { [ -f "$GL_SEEN" ] && awk 'END { print NR + 0 }' "$GL_SEEN" || echo 0; }
expect_regex "GL-0 precondition: the working head is a 40-hex commit" '^[0-9a-f]{40}$' "$GL_W"
printf 'head=%s dirty=0\ncommand: tests/run.sh\nGating: 1 passed, 0 failed\nrc=0\n' "$GL_W" > "$GL_REC/regression-run-$GL_W.log"
poke "$RGL" regression-run --for T6
expect_eq "GL-1 a whole-run log under the new name at the head refuses another run: exit 1, and the stub never ran" "1|0" "$RC|$(gl_ran)"
rm -f "$GL_REC/regression-run-$GL_W.log"
printf 'head=%s dirty=0\ncommand: tests/run.sh\nGating: 1 passed, 0 failed\nrc=0\n' "$GL_W" > "$GL_REC/floor-run-$GL_W.log"
poke "$RGL" regression-run --for T6
expect_eq "GL-2 the same log under the 1.20.0 name is not read: the whole run goes (exit 0), the stub ran once" "0|1" "$RC|$(gl_ran)"
expect_true "GL-2b …and wrote its log under the new name" test -f "$GL_REC/regression-run-$GL_W.log"
expect_eq "GL-2c …and kept the runner's seconds row beside the log, one row for the suite" "a.test.sh	3" "$(cat "$GL_REC/regression-run-$GL_W.sec" 2>/dev/null)"
rm -f "$GL_REC/floor-run-$GL_W.log"
poke "$RGL" regression-run --for T6
expect_eq "GL-3 the verb's own log refuses the next run at that head: exit 1, the stub still ran once" "1|1" "$RC|$(gl_ran)"
# A run whose runner wrote no row (a stub with no timing line) at the next head leaves no seconds file.
printf '#!/bin/bash\nprintf "Gating: 1 passed, 0 failed\\n"\n' > "$RGL/.worktrees/01-fixture/tests/run.sh"
( cd "$RGL/.worktrees/01-fixture" && git commit -qam "no rows" ) >/dev/null 2>&1
GL_W2="$(git -C "$RGL/.worktrees/01-fixture" rev-parse HEAD 2>/dev/null)"
poke "$RGL" regression-run --for T6
expect_eq "GL-4 a runner that wrote no seconds row leaves no .sec: the run went, its log is there, no .sec" "0|yes|no" "$RC|$([ -f "$GL_REC/regression-run-$GL_W2.log" ] && echo yes)|$([ -e "$GL_REC/regression-run-$GL_W2.sec" ] && echo yes || echo no)"
POKE_BOUND="$GL_BOUND_WAS"


section "§ALIAS-PLAN: a plan 1.20.0 wrote (kind=floor, proof:floor, born: floor … of=floor) judges as its renamed twin does, silently"
AP_DIR="$TMPROOT/ap"; mkdir -p "$AP_DIR/docs/plans/e"
AP_H="0123456789abcdef0123456789abcdef01234567"
ap_plan() {  # <run name> <proof kind> <born word> <of word> -> the run's page at 15 and its log; prints the page's path
  local p="$AP_DIR/docs/plans/e/$1.plan.md" l="$AP_DIR/docs/record/$1/run.log"
  mkdir -p "${l%/*}"
  { printf -- '---\ngoverning-skill: superpowers:writing-plans\ncanonical_sdlc_version: 15\nparallel-budget: writers=8 suites=2 worktrees=8 test_jobs=8 source=user\n---\n\n'
    printf '# fixture plan\n\n## Tasks\n\n| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n'
    printf '| T3 | 6 | build | the fix | — | 30 | REQ-1 | a.sh | — |\n'
    printf '| T5 | 7 | review | the live read | — | 30 | REQ-1 | .bionic/docs/record/w/r2.md | — |\n'
    printf '| T4 | 7 | doc | the release | approval:release | 30 | REQ-1 | b.md | — |\n'
    printf '| T6 | 8 | integrate | the merge | — | 30 | REQ-1 | — | — |\n'; } > "$p"
  printf 'run/v1|ev=%s|at=2026-10-14T00:00:0%sZ\n' 'step|n=7' 1 'approval|key=step3|by=fixture|said=approved' 2 'published|row=T3|commit=c3' 3 \
    "born|row=T3|reason=$3 a.test.sh|finding=$4" 4 "proof|kind=$2|head=$AP_H|evidence=record/w/r.log|owed=a.test.sh" 5 > "$l"
  printf '%s' "$p"
}
AP_OLD="$(ap_plan old floor floor floor)"; AP_NEW="$(ap_plan new regression regression regression)"
ap() {  # <plan> <function> [args] -> the library's answer, roots, run, units (and through it proof, alias) sourced
  bash -c '. "$1/roots.sh"; . "$1/run.sh"; . "$1/units.sh"; p="$2"; fn="$3"; shift 3; "$fn" "$p" "$@"' _ "$LIB" "$1" "${@:2}" 2>> "$TMPROOT/ap.err"
}
ap_both() {  # <label> <function...> -> the old plan's answer equals the new plan's, and both are non-empty
  local o n; o="$(ap "$AP_OLD" "${@:2}")"; n="$(ap "$AP_NEW" "${@:2}")"
  expect_nonempty "$1 — the renamed plan answers" "$n"
  expect_eq "$1 — the 1.20.0 plan answers as its renamed twin" "$n" "$o"
}
: > "$TMPROOT/ap.err"
expect_eq "AP-0 the new plan's last regression proof is its head (the reader's positive)" "$AP_H" \
  "$(bash -c '. "$1/proof.sh"; proof_last "$2" regression' _ "$LIB" "$AP_NEW" 2>/dev/null)"
expect_eq "AP-1 the 1.20.0 plan's kind=floor line is the last regression proof too" "$AP_H" \
  "$(bash -c '. "$1/proof.sh"; proof_last "$2" regression' _ "$LIB" "$AP_OLD" 2>/dev/null)"
expect_eq "AP-2 …and its owed= field reads a.test.sh" "a.test.sh" \
  "$(bash -c '. "$1/proof.sh"; _proof_last_read "$2" regression owed' _ "$LIB" "$AP_OLD" 2>/dev/null)"
expect_eq "AP-3 …and the absent judge finds a regression line (exit 1, nothing printed)" "1|" \
  "$(o="$(bash -c '. "$1/proof.sh"; proof_floor_absent "$2"' _ "$LIB" "$AP_OLD" 2>/dev/null)"; printf '%s|%s' "$?" "$o")"
expect_eq "AP-4 the born-marker reader reads the 1.20.0 marker as a regression-born row" "$(printf 'T3\tregression\ta.test.sh')" \
  "$(ap "$AP_OLD" units_born_marks)"
ap_both "AP-5 units_born_marks" units_born_marks
expect_eq "AP-6 the units validator passes the renamed plan (no violation)" "" "$(ap "$AP_NEW" units_validate)"
expect_eq "AP-6b …and passes the 1.20.0 run's page the same" "" "$(ap "$AP_OLD" units_validate)"
ap_both "AP-7 units_waiting at step 7" units_waiting 7
ap_both "AP-8 units_edges" units_edges
expect_eq "AP-9 none of these readers printed a word on stderr for the on-disk tokens (the readers' positives are the answers above)" "0" "$(wc -c < "$TMPROOT/ap.err" | tr -d ' ')"


SP_SH="$POKER"; PROOF_SH="$LIB/proof.sh"


section "§AGREE-SCAN: no production line outside alias.sh spells an old token; a planted second copy goes red"
SCAN_ERE='floor-run|proof-add floor|kind=floor|proof:floor|born: floor|born floor:|of=floor|rigor-floor|(intent|project|epic)-floor|born-floor|second-floors|"floor"|= floor( |\]|;|$)|^[[:space:]]*floor\)|\|floor\)|config_value [^)]* floor '
scan() {  # <file>... -> the lines spelling an old token, `<file>:<line>`
  local f
  for f in "$@"; do
    awk -v f="${f##*/}" '/^[[:space:]]*#/ { next } { print f ":" FNR ":" $0 }' "$f"
  done | /usr/bin/grep -E "$SCAN_ERE" | /usr/bin/grep -v -E '^alias\.sh:'
}
SCAN_FILES=()
for f in "${BIONIC_HOOKS_DIR}"/*.sh "${BIONIC_HOOKS_DIR}"/poker/*.sh "${BIONIC_SCRIPTS_DIR}"/payload/scripts/*.sh "$LIB"/*.sh; do [ -f "$f" ] && SCAN_FILES+=("$f"); done
expect_eq "AS-0b the scan reads the core script's seven parts beside the dispatcher" "7" \
  "$(printf '%s\n' "${SCAN_FILES[@]}" | /usr/bin/grep -c '/hooks/poker/[a-z]*\.sh$' | tr -d ' ')"
expect_nonempty "AS-0 the scan has files to read (the scanner's positive)" "${SCAN_FILES[*]}"
AS_HITS="$(scan "${SCAN_FILES[@]}")"
expect_eq "AS-1 no production code line spells an old token (hits: $(printf '%s' "$AS_HITS" | head -c 400))" "0" \
  "$(printf '%s' "$AS_HITS" | /usr/bin/grep -c . | tr -d ' ')"
AS_MUT="$TMPROOT/as-mut"; mkdir -p "$AS_MUT"
cp "$SP_SH" "$AS_MUT/session-poker.sh"; cp "$PROOF_SH" "$AS_MUT/proof.sh"
anchor -E "$AS_MUT/session-poker.sh" '^  regression-run\) : ;;$' 1
awk '/^  regression-run\) : ;;$/ && !d { print "  floor-run) : ;;"; d = 1 } { print }' "$AS_MUT/session-poker.sh" > "$AS_MUT/sp.tmp" && mv "$AS_MUT/sp.tmp" "$AS_MUT/session-poker.sh"
expect_true "AS-2 precondition: the planted poker still parses" bash -n "$AS_MUT/session-poker.sh"
anchor "$AS_MUT/proof.sh" 'PROOF_KIND == "regression" || PROOF_KIND == "task"' 1
sed 's/PROOF_KIND == "regression" || PROOF_KIND == "task"/PROOF_KIND == "floor" || PROOF_KIND == "regression" || PROOF_KIND == "task"/' "$AS_MUT/proof.sh" > "$AS_MUT/p.tmp" && mv "$AS_MUT/p.tmp" "$AS_MUT/proof.sh"
expect_true "AS-3 precondition: the planted proof library still parses" bash -n "$AS_MUT/proof.sh"


section "§ALLOWLIST: the AC-9.3 grep over the tree under test prints nothing; a planted prose floor line is printed"
# The allowlist holds grep -v -f patterns: a ^-anchored one admits a class of line, every other names one identifier; each must admit a printed line, so none is dead.
# A prose "floor" beside an identifier would pass the grep, so AL-2c deletes each identifier outside the class lines and finds no "floor" left.
AL_ROOT="$BIONIC_SCRIPTS_DIR"
AL_FILE="$AL_ROOT/tests/fixtures/floor-allowlist.txt"
al_grep() {  # <root> -> the AC-9.3 grep's output at that root, verbatim; rc is the pipeline's (1: no line printed)
  ( cd "$1" || exit 9; /usr/bin/grep -rni floor hooks/ payload/scripts payload/commands skills/ agents/ agents-src/ | grep -v -f tests/fixtures/floor-allowlist.txt )
}
al_raw() { ( cd "$1" || exit 9; /usr/bin/grep -rni floor hooks/ payload/scripts payload/commands skills/ agents/ agents-src/ ); }
al_left() {  # <root> -> each raw line outside the class patterns that still spells floor once every identifier is deleted
  /usr/bin/grep '^\^' "$AL_FILE" > "$TMPROOT/al-class"
  /usr/bin/grep -v '^\^' "$AL_FILE" | awk '{ print "s/" $0 "//g" }' > "$TMPROOT/al-strip.sed"
  al_raw "$1" | /usr/bin/grep -v -f "$TMPROOT/al-class" | sed -f "$TMPROOT/al-strip.sed" \
    | awk '{ c = $0; sub(/^[^:]*:[0-9]*:/, "", c); if (tolower(c) ~ /floor/) print }'
}
expect_true "AL-0 the allowlist exists and is not empty" test -s "$AL_FILE"
expect_eq "AL-0c …and no identifier pattern carries a / (the strip's delimiter)" "0" \
  "$(/usr/bin/grep -v '^\^' "$AL_FILE" | /usr/bin/grep -c / | tr -d ' ')"
AL_RAW="$(al_raw "$AL_ROOT")"
expect_nonempty "AL-1 the raw grep reads lines at this tree (the grep's positive)" "$AL_RAW"
AL_DEAD=""
while IFS= read -r al_pat; do
  [ -n "$al_pat" ] || continue
  [ "$(printf '%s\n' "$AL_RAW" | grep -c -e "$al_pat")" -gt 0 ] || AL_DEAD="$AL_DEAD [$al_pat]"
done < "$AL_FILE"
expect_eq "AL-1b every pattern admits a line the raw grep prints (dead:$AL_DEAD)" "" "$AL_DEAD"
AL_OUT="$(al_grep "$AL_ROOT")"; AL_RC=$?
expect_eq "AL-2 the AC-9.3 grep prints nothing at this tree (printed: $(printf '%s' "$AL_OUT" | head -c 600))" "0" \
  "$(printf '%s' "$AL_OUT" | /usr/bin/grep -c . | tr -d ' ')"
expect_eq "AL-2b …and grep -v read the allowlist (rc 1, no line selected; 2 is an unread file)" "1" "$AL_RC"
AL_LEFT="$(al_left "$AL_ROOT")"
expect_eq "AL-2c no prose floor sits beside an identifier (left: $(printf '%s' "$AL_LEFT" | head -c 600))" "0" \
  "$(printf '%s' "$AL_LEFT" | /usr/bin/grep -c . | tr -d ' ')"
# Four prose lines planted: the eval's grep prints three, AL-2c's reading all four.
AL_MUT="$TMPROOT/al-tree"; mkdir -p "$AL_MUT/payload" "$AL_MUT/tests/fixtures"
cp -R "$AL_ROOT/hooks" "$AL_ROOT/skills" "$AL_ROOT/agents" "$AL_ROOT/agents-src" "$AL_MUT/"
cp -R "$AL_ROOT/payload/scripts" "$AL_ROOT/payload/commands" "$AL_MUT/payload/"
cp "$AL_FILE" "$AL_MUT/tests/fixtures/"
expect_eq "AL-3 precondition: the copy prints what the tree prints" "$AL_OUT" "$(al_grep "$AL_MUT")"
printf '\nThe floor is one whole run plus the greens after it.\n' >> "$AL_MUT/skills/canonical-sdlc/SKILL.md"
printf '%s\n' '  die "REFUSED — the floor is owed at the head"' '  say "the floor holds"  # planted beside a comment' \
  '  log_floor_finding project-minimum "project floor single"' '  echo "the floor is printed by echo"' \
  '# a planted comment: the floor stays code-internal' >> "$AL_MUT/hooks/session-poker.sh"
expect_true "AL-3b precondition: the planted poker still parses" bash -n "$AL_MUT/hooks/session-poker.sh"
AL_MOUT="$(al_grep "$AL_MUT")"
AL_MLEFT="$(al_left "$AL_MUT")"
expect_eq "AL-4 the grep prints the four planted prose lines with no identifier beyond what the tree prints" "4" \
  "$(( $(printf '%s' "$AL_MOUT" | /usr/bin/grep -c . | tr -d ' ') - $(printf '%s' "$AL_OUT" | /usr/bin/grep -c . | tr -d ' ') ))"
expect_contains "AL-4d …and the printed line a trailing comment does not admit" 'say "the floor holds"' "$AL_MOUT"
expect_contains "AL-4f the planted comment is read by the raw grep (the positive)" 'a planted comment: the floor' "$(al_raw "$AL_MUT")"
expect_absent "AL-4g …and the comment class admits it: the grep does not print it" 'a planted comment: the floor' "$AL_MOUT"
expect_eq "AL-5 AL-2c's reading prints all five planted prose lines beyond what the tree leaves" "5" \
  "$(( $(printf '%s' "$AL_MLEFT" | /usr/bin/grep -c . | tr -d ' ') - $(printf '%s' "$AL_LEFT" | /usr/bin/grep -c . | tr -d ' ') ))"
expect_contains "AL-5b …the prose beside log_floor_finding, which the eval's grep admits" 'project floor single' "$AL_MLEFT"
# A line that looks like a comment but is printed (inside a heredoc body or an open double-quoted string) would pass the class. al_guard walks each file with a
# quote and heredoc stack and prints each such admitted line; a $( ) inside a double-quoted string opens code again. An open single-quoted string is awk, whose comments are code.
AL_GUARD_AWK=''
read -r -d '' AL_GUARD_AWK <<'AWK' || true
FNR == NR { if ($1 == f) W[$2] = 1; next }
term != "" {
  t = $0; if (strip) sub(/^\t+/, "", t)
  if (t == term) { term = ""; next }
  if (FNR in W) print f ":" FNR ": in a heredoc body (" term ")"
  next
}
{
  if (substr(S, length(S)) == "d" && (FNR in W)) print f ":" FNR ": in an open double-quoted string"
  line = $0; n = length(line); opener = ""
  for (i = 1; i <= n; i++) {
    c = substr(line, i, 1); q = substr(S, length(S))
    if (q == "s") { if (c == "\047") S = substr(S, 1, length(S) - 1); continue }
    if (q == "d") {
      if (c == "\\") { i++; continue }
      if (c == "\"") { S = substr(S, 1, length(S) - 1); continue }
      if (substr(line, i, 2) == "$(") { S = S "c"; i++ }
      continue
    }
    if (c == "\\") { i++; continue }
    if (c == "#" && (i == 1 || substr(line, i - 1, 1) ~ /[ \t;(|&]/)) break
    if (c == "\047") { S = S "s"; continue }
    if (c == "\"") { S = S "d"; continue }
    if (substr(line, i, 2) == "$(") { S = S "c"; i++; continue }
    if (q == "c" || q == "p") {
      if (c == "(") { S = S "p"; continue }
      if (c == ")") { S = substr(S, 1, length(S) - 1); continue }
    }
    if (substr(line, i, 2) == "<<" && substr(line, i, 3) != "<<<") {
      h = substr(line, i + 2); st = (h ~ /^-/); sub(/^-/, "", h); sub(/^[ ]*/, "", h); gsub(/["\047\\]/, "", h)
      if (match(h, /^[A-Za-z_][A-Za-z_0-9]*/)) { opener = substr(h, 1, RLENGTH); ostrip = st }
      i++
    }
  }
  if (opener != "") { term = opener; strip = ostrip }
}
AWK
al_guard() {  # <root> -> each admitted comment line inside a heredoc body or an open double-quoted string
  /usr/bin/grep '^\^' "$AL_FILE" | /usr/bin/grep -v 'alias' > "$TMPROOT/al-cmt"
  ( cd "$1" || exit 9
    al_raw . | /usr/bin/grep -f "$TMPROOT/al-cmt" | awk -F: '{ print $1 "\t" $2 }' > "$TMPROOT/al-adm.tsv"
    cut -f1 "$TMPROOT/al-adm.tsv" | sort -u | while IFS= read -r al_f; do
      awk -F'\t' -v f="$al_f" "$AL_GUARD_AWK" "$TMPROOT/al-adm.tsv" "$al_f"
    done )
}
AL_GUARD="$(al_guard "$AL_ROOT")"
expect_nonempty "AL-6 the guard walks the comment lines the class admits (the reader's positive)" "$(cat "$TMPROOT/al-adm.tsv" 2>/dev/null)"
expect_eq "AL-6b no admitted comment line sits in a heredoc body or an open double-quoted string (found: $(printf '%s' "$AL_GUARD" | head -c 400))" \
  "0" "$(printf '%s' "$AL_GUARD" | /usr/bin/grep -c . | tr -d ' ')"
# The third plant nests quotes in a $( ) in a string, then a comment: a flat walk reads it as printed, the stack does not.
printf '%s\n' '  v="$(K="$k" \' "    awk 'BEGIN { gsub(/[\`\"]/, \"\", s) }')\"" "  msg=\"the \${who}'s line\"" \
  '# the floor, after quotes nested in a substitution' \
  'cat <<EOF' '# the floor, printed by a heredoc' 'EOF' '  say "a printed message' '# the floor, inside the printed string"' \
  >> "$AL_MUT/hooks/session-poker.sh"
expect_true "AL-6c precondition: the guard's plants still parse" bash -n "$AL_MUT/hooks/session-poker.sh"
AL_MGUARD="$(al_guard "$AL_MUT")"
expect_eq "AL-6d the guard finds both planted lines in the copy" "2" "$(printf '%s' "$AL_MGUARD" | /usr/bin/grep -c . | tr -d ' ')"
expect_contains "AL-6e …the heredoc's" "in a heredoc body (EOF)" "$AL_MGUARD"
expect_contains "AL-6f …and the open string's" "in an open double-quoted string" "$AL_MGUARD"
AL_NESTED_LN="$(/usr/bin/grep -n '^# the floor, after quotes nested' "$AL_MUT/hooks/session-poker.sh" | cut -d: -f1)"
expect_nonempty "AL-6g precondition: the nested plant's line is found" "$AL_NESTED_LN"
expect_contains "AL-6g …and the class admits it: the guard walks it" "$(printf 'hooks/session-poker.sh\t%s' "$AL_NESTED_LN")" \
  "$(cat "$TMPROOT/al-adm.tsv" 2>/dev/null)"
expect_absent "AL-6g …and the comment after quotes nested in a substitution is not reported" \
  "hooks/session-poker.sh:$AL_NESTED_LN:" "$AL_MGUARD"

finish
