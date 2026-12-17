#!/bin/bash
# tests/door-landing-3.test.sh — the door-landing suite's third part: the release check's pages, kinds and identity, a
# landing's budgets and goals, and a queued landing's check. The design and the fixture's posture are in
# tests/door-landing.test.sh's header; the fixture and the helpers every part calls are tests/door-landing.prelude.sh.
#
#   §RENDER  a head holding the renderer and its pages passes the render; a line added to a page is refused.
#   §KINDS   a head whose tests define a function no line calls is refused by a line naming it; one call admits it.
#            The count reads one shell file each under tests/, payload/ and tools/ into its own field; a head whose
#            tests are 500 characters over the release's count and whose workshop is 300 over it is refused on both
#            lines, and admitted once the approved plan's rows state those nets.
#   §IDENTITY a config identity is refused.
#   §OVERRUN a plan whose tests' rule is 3000: a piece 4000 over the tests' amount is refused, the branch unmoved, with
#            one ask `budget:tests` naming budget, row, number and rule, and a second refusal opens none; cut to 2000 over,
#            it lands and the log gains one overrun line numbering it, and no ask more; that landing closes the ask,
#            `landed T1`, and the release card no longer lists it.
#   §GOAL-VERDICT a row whose artifact is the record a goal reads is refused `goal-unverdicted` by the hand door while
#            the record holds no flush-left verdict line, nothing merged; with the line written it lands.
#   §BUDGET-CLOSE a row's budget asks end with the row: a row past its rule dropped by `task-add --drop` has its ask
#            closed `dropped T1`, and a raise before that leaves it open. The close touches no other row's ask and no
#            budget ask with no row, and with no ask of the row open it starts no program. With the close cut from the
#            publish the ask stays open. A second row past a budget opens no second ask; only the landing of the row
#            the ask names closes it.
#   §BEFORE  a row queued by `ready` past the release, in the landing line's model world: a check that refuses returns
#            it check-failed with no verdict in the log, the check run once on the numbers commit; one that passes
#            lands it on the commit the check judged, run once. With the carrier's judgment skipped, the suite
#            runs first.
#
# pins: tests/lib/door.sh tests/lib/release-check.sh tests/lib/name-scan.sh tests/door-landing.prelude.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/door-landing.prelude.sh"

dl_n() { dl_record "$1" | /usr/bin/grep -c "^run/v1|ev=$2" || :; }   # <root> <line head> -> its lines
dl_ask() { dl_n "$1" "ask|key=budget:tests|$2"; }   # <root> <rest of the line> -> the tests budget's ask lines like it
# dl_lib <root> <lib file> <function> [args] -> DOOR_OUT, DOOR_RC: one library function run in the root.
dl_lib() { local r="$1"; shift; door_run "$r" bash -c '. "$1/loader.sh" && bionic_need "$2" "$3" && "${@:3}"' _ "$DL_LIBDIR" "$@"; }

section "§RENDER: a page edited by hand is refused"

read -r DR DR_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/render")
EOF
_door_inside "$DR" && (cd "$BIONIC_SCRIPTS_DIR" && tar -cf - agents-src agents skills/canonical-sdlc payload/commands \
  payload/context payload/integrity) | tar -xf - -C "$DR" && dl_commit "$DR" "the renderer and its pages"
DR_H1="$(dl_head "$DR")"
_door_inside "$DR" && printf 'a line by hand\n' >> "$DR/agents/researcher.md" && dl_commit "$DR" "a page edited by hand"
DR_H2="$(dl_head "$DR")"
for DR_L in C en_US.UTF-8; do
  [ "$DR_L" = C ] || [ -n "$(locale -a 2>/dev/null | /usr/bin/grep -iE '^en_US\.utf-?8$')" ] \
    || { echo "SKIPPED: (rn0, rn1) under $DR_L — the machine has no such locale, so that arm proved nothing"; continue; }
  LC_ALL="$DR_L" dl_check "$DR" "$DR_H0" "$DR_H1"
  expect_contains "(rn0) CONTROL the pages as rendered pass, the check run under $DR_L" "render: every generated page at $DR_H1 matches" "$DOOR_OUT"
  LC_ALL="$DR_L" dl_check "$DR" "$DR_H0" "$DR_H2"
  expect_eq "(rn1) one edited by hand is refused, named, the check run under $DR_L" "1 1" \
    "$DOOR_RC $(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -cxF "release-check: a generated page differs from its render at $DR_H2: agents/researcher.md")"
done

section "§KINDS: a function the tests define that no line calls is refused by name, with one call it passes; the count reads three kinds, each held at the release's count plus the approved plan's net"

read -r DD DD_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/kinds-dead")
EOF
_door_inside "$DD" && printf 'zq_uncalled() { :; }\n' > "$DD/tests/dead.sh" && dl_commit "$DD" "a function no line calls"
dl_check "$DD" "$DD_H0" "$(dl_head "$DD")" door-release
expect_eq "(k1) a head whose tests define a function no line calls is refused (exit 1)" "1" "$DOOR_RC"
expect_contains "(k1b) …by a line naming it" "release-check: tests/dead.sh:1 defines zq_uncalled, which no line calls" "$DOOR_OUT"
printf 'zq_uncalled\n' >> "$DD/tests/dead.sh" && dl_commit "$DD" "one call"
dl_check "$DD" "$DD_H0" "$(dl_head "$DD")" door-release
expect_eq "(k2) CONTROL with one call added it passes (exit 0)" "0" "$DOOR_RC"
expect_contains "(k2b) CONTROL …saying none is added" "dead-tests: none added since ${DD_H0:0:12}" "$DOOR_OUT"

DQ="$WORLD_ROOT/kinds-count"; mkdir -p "$DQ/tests" "$DQ/tools" "$DQ/payload" && git -C "$DQ" init -q
printf 'echo proof\n' > "$DQ/tests/a.sh"; printf 'echo workshop\n' > "$DQ/tools/a.sh"; printf 'echo product # said\n' > "$DQ/payload/a.sh"
dl_commit "$DQ" "one shell file of each kind"
expect_eq "(k3) --count: the tests, the code, its executable and comment characters, then the workshop, each file in its field" \
  "9 16 11 5 12" "$(cd "$DQ" && bash "$BIONIC_SCRIPTS_DIR/tests/lib/release-check.sh" --count HEAD)"
read -r DG DG_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/kinds-grow")
EOF
mkdir -p "$DG/tests" "$DG/tools" && dl_lines "$(( DL_ROOM + 500 ))" > "$DG/tests/big.test.sh" && dl_lines 300 > "$DG/tools/w.sh" \
  && dl_commit "$DG" "tests 500 over the release's count, a workshop 300 over its none"
dl_check "$DG" "$DG_H0" "$(dl_head "$DG")" door-release
expect_eq "(k4) with no growth stated the head is refused (exit 1)" "1" "$DOOR_RC"
expect_contains "(k4b) …the tests over the release's count" "test-size: $(( DL_C + 500 ))/$DL_C · over 500" "$DOOR_OUT"
expect_contains "(k4c) …and the workshop over its none" "tools-size: 300/0 · over 300" "$DOOR_OUT"
sed -i.orig 's/| a library change |/| a library change · tests-adds: 700 · tests-removes: 200 · tools-adds: 300 |/' "$DG/$DOOR_PLAN_REL" \
  && rm -f "$DG/$DOOR_PLAN_REL.orig" && seal_fixture "$DG/$DOOR_PLAN_REL"
dl_check "$DG" "$DG_H0" "$(dl_head "$DG")" door-release
expect_contains "(k5) with the approved plan stating the nets, the tests are held at the release's count plus 500" \
  "test-size: $(( DL_C + 500 ))/$(( DL_C + 500 )) · room 0" "$DOOR_OUT"
expect_contains "(k5b) …and the workshop at 300" "tools-size: 300/300 · room 0" "$DOOR_OUT"

read -r DS DS_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/starts-raise")
EOF
SRT="tick=484"
sr_run() { dl_check "$DS" "$DS_H0" "$(dl_head "$DS")" "${1:-door-release}"; }
sr_put() { local f="$DS/payload/scripts/lib/ceilings.sh"; sed -i.bak "s/^SC_CEILING=.*/SC_CEILING=\"$1\"/" "$f" && rm "$f.bak" && dl_commit "$DS" sr; }
sr_put "$SRT"; sr_run
expect_contains "(sr1) a count above the release's, not stated in the plan, is refused naming it" "tick 484, the release at door-release holds none" "$DOOR_OUT"
dl_keep() { door_run "$1" bash -c '. "$1/loader.sh" && bionic_need owed.sh owed_approved_keep && owed_approved_keep "$2"' _ "$DL_LIBDIR" "$1/$DOOR_PLAN_REL"; }
dl_keep "$DS"; echo "starts-raise: tick 484" >> "$DS/$DOOR_PLAN_REL"
sr_run
expect_contains "(sr2) a statement added after the approval was kept does not count" "states no starts-raise: tick 484" "$DOOR_OUT"
dl_keep "$DS"
sr_run; SRH="$(dl_head "$DS")"
expect_contains "(sr3) CONTROL a stated rise holds" "starts: 1 commands, 1 raised, each stated" "$DOOR_OUT"
sr_put "tick=400 card=622 resume=661"; SRL="$(dl_head "$DS")"
sr_put "tick=484 card=623 resume=600"; sr_run "$SRL"
expect_eq "(sr4) an unstated rise is refused; a stated rise and a fall hold" "1|1" "$DOOR_RC|$(grep -c 'ceilings.sh states' <<< "$DOOR_OUT")"
expect_contains "(sr4b) …naming it" "card 623, the release at ${SRL:0:12} holds 622" "$DOOR_OUT"
printf 'run/v1|ev=step|n=9|at=2026-10-04T00:09:00Z\n' >> "$(run_log "$DS/$DOOR_PLAN_REL")" && seal_fixture "$DS/$DOOR_PLAN_REL"
sr_put "$SRT resume=700" && git -C "$DS" tag v2.7.0; sr_run
expect_contains "(sr5) the run closed, a tag of the release-to-be holds nothing" "states no starts-raise: tick 484" "$DOOR_OUT"
sr_put "$SRT"; sr_run "$SRH"
expect_contains "(sr6) …and a count the release holds needs none" "starts: 1 commands, 0 raised, each stated" "$DOOR_OUT"
dl_check "$DS" "$DS_H0" "$(dl_head "$DS")"
expect_eq "(sr7) with no release named the starts and the sizes pass not held, in the same words" "0|2" \
  "$DOOR_RC|$(grep -cE '^(starts|size): .* — no release named, so the (starts|sizes) are not held$' <<< "$DOOR_OUT")"

section "§IDENTITY: an identity in the project's own config is refused"
read -r DI DI_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/identity")
EOF
_door_inside "$DI" && git -C "${DI:?}" config user.name planted  # fails-when: the project's own config is the subject
dl_check "$DI" "$DI_H0" "$DI_H0" door-release
expect_eq "(id1) user.name there is refused by name (exit 1); k2 passes with none" "1|1" "$DOOR_RC|$(grep -c "^release-check: the project's own git config holds user.name planted$" <<< "$DOOR_OUT")"

section "§OVERRUN: past the tests' rule a landing is refused with one ask, never two; inside it, it lands with one overrun line"

DO="$(door_copy "$DW" "$WORLD_ROOT/overrun")"; DO="${DO%% *}"; DO_P="$DO/$DOOR_PLAN_REL"
awk '{ print } /^release: / { print "overrun-tests: 3000" }' "$DO_P" > "$DO_P.n" && mv "$DO_P.n" "$DO_P" && seal_fixture "$DO_P"
DO_H0="$(dl_head "$DO")"
dl_ratio_piece "$DO" "$(( DL_ROOM + 4000 ))"
door_land "$DO" "$DL_PR"
expect_eq "(ov2) 4000 over an amount of 0, a rule of 3000: refused, the branch unmoved, the check's line past" "2 $DO_H0 1" \
  "$DOOR_RC $(dl_head "$DO") $(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -cF 'overrun: tests 4000/0 · past 3000')"
expect_eq "(ov2b) …one ask budget:tests naming budget, row, number and rule" "1" "$(dl_n "$DO" 'ask|key=budget:tests|.*|title=budget: tests of T1|prompt=tests 4000/0 at the landing of T1, .*rule of 3000')"
expect_eq "(ov2p) …proposing the rule that lets it in, so yes or 1 raises it, the slot kept for another number" \
  "1" "$(dl_n "$DO" 'ask|key=budget:tests|.*|prompt=.*raise tests to 4000 lets T1 in.*|answers=raise tests to 4000;raise tests to <n>;yes;1|')"
DL_OVQ="$(dl_lib "$DO" worktree.sh _wt_overruns "$DO" "$DO_P" T7 past 'overrun: code 4321/1000 · past 3000'; dl_record "$DO" | /usr/bin/grep -F '|key=budget:code|')"
expect_contains "(ov2q) …the smallest such rule rounded up to two figures, 3321 to 3400, said in the ask" \
  "raise code to 3400 lets T7 in" "$DL_OVQ"
expect_contains "(ov2r) …and its first answer" "answers=raise code to 3400;raise code to <n>;" "$DL_OVQ"
door_land "$DO" "$DL_PR"
expect_eq "(ov2c) a second refusal opens none: one ask, and no overrun line (ov1 reads one)" "2|1|0" "$DOOR_RC|$(dl_n "$DO" 'ask|key=budget:tests')|$(dl_n "$DO" overrun)"
door_run "$DO" bash "$DOOR_POKER" release-approval --preview
expect_contains "(o4a) while it is open the release card lists it aside, in its own words" "tests 4000/0 at the landing of T1" "$DOOR_OUT"
dl_lines "$(( DL_ROOM + 2000 ))" > "$DL_PR/tests/big.test.sh" && dl_commit "$DL_PR" "tests cut inside the rule"
door_land "$DO" "$DL_PR"
expect_eq "(ov1) 2000 over, inside the rule: lands, one overrun line numbering it, no ask more" \
  "0|1|1|1" "$DOOR_RC|$(dl_n "$DO" overrun)|$(dl_n "$DO" 'overrun|budget=tests|n=2000|amount=0|row=T1|')|$(dl_n "$DO" 'ask|key=budget:tests|sent=')"
expect_eq "(o4) the row's landing closes budget:tests, which names it: one opening, and one close by its landing" "1|1" \
  "$(dl_ask "$DO" 'sent=')|$(dl_ask "$DO" 'reply=landed T1|')"
door_run "$DO" bash "$DOOR_POKER" release-approval --preview
expect_absent "(o4b) …and the release card lists no budget aside (o4a read it there while open)" "tests 4000/0 at the landing of T1" "$DOOR_OUT"

section "§GOAL-VERDICT: a row whose artifact is a goal's record lands only once the record holds its verdict line"

DG="$(door_copy "$DW" "$WORLD_ROOT/goal")"; DG="${DG%% *}"; DG_P="$DG/$DOOR_PLAN_REL"
awk '{ print } /^release: / { print "goals: x · the record reads it (record/goal-x.md)" }' "$DG_P" \
  | sed 's/^\(| T1 | .*\)| — |$/\1| record\/goal-x.md |/' > "$DG_P.n" && mv "$DG_P.n" "$DG_P" && seal_fixture "$DG_P"
expect_eq "(gv0) the fixture: T1's artifact is the record one goal reads" "1|1" \
  "$(/usr/bin/grep -c '^| T1 | .*| record/goal-x.md |$' "$DG_P")|$(/usr/bin/grep -c '^goals: x · .*(record/goal-x.md)$' "$DG_P")"
DG_H0="$(dl_head "$DG")"; DG_T="$(door_piece "$DG" T1)"
printf 'door_landed() { :; }\n' >> "$DG_T/payload/scripts/lib/said.sh" && dl_commit "$DG_T" "a library change"
printf '# goal x\n\nresult: six stops against five\n' > "$DG/.bionic/docs/record/goal-x.md"
door_land "$DG" "$DG_T"
expect_eq "(gv1) with no verdict line the landing is refused goal-unverdicted, and nothing is merged" "2|1|$DG_H0" \
  "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -c "goal-unverdicted row=T1 record=record/goal-x.md — the goal 'x' reads its result from this record")|$(dl_head "$DG")"
printf 'verdict: missed\n' >> "$DG/.bionic/docs/record/goal-x.md"
door_run "$DG" env CLAUDE_CONFIG_DIR="$WORLD_ROOT/no-config" bash "$DOOR_SPAWN" land "$DG_T" --by-hand --reason x --starter person
expect_contains "(gv1a) the person's landing with no message of theirs to read: refused, saying so" "REFUSED reason=message-unread" "$DOOR_OUT"
door_run "$DG" bash "$DOOR_SPAWN" land "$DG_T" --by-hand --reason x --words 'nobody typed these'
expect_contains "(gv1a2) words passed to the landing: refused as an argument it does not take" "REFUSED reason=usage argument=--words" "$DOOR_OUT"
door_land "$DG" "$DG_T"
expect_eq "(gv1b) with the line written it lands" "0|1" "$DOOR_RC|$(dl_published "$DG" T1 | /usr/bin/grep -c .)"
expect_ne "(gv1c) …and the branch moved" "$DG_H0" "$(dl_head "$DG")"

section "§BUDGET-CLOSE: a row's budget asks close when the row lands or is dropped, and no other ask with them"

# dl_budget_world <name> -> DB, a copy whose tests' rule is 3000 and whose T1, 4000 over, is past it: its ask open as the
# door opens it on that refusal, by the function the door calls with the check's line (§OVERRUN lands the refusal itself).
dl_budget_world() {
  DB="$(door_copy "$DW" "$WORLD_ROOT/$1")" && DB="${DB%% *}" || return 1
  awk '{ print } /^release: / { print "overrun-tests: 3000" }' "$DB/$DOOR_PLAN_REL" > "$DB/plan.n" \
    && mv "$DB/plan.n" "$DB/$DOOR_PLAN_REL" && seal_fixture "$DB/$DOOR_PLAN_REL" || return 1
  dl_ratio_piece "$DB" "$(( DL_ROOM + 4000 ))" \
    && dl_lib "$DB" worktree.sh _wt_overruns "$DB" "$DB/$DOOR_PLAN_REL" T1 past 'overrun: tests 4000/0 · past 3000'
}

dl_budget_world budget-mutant; DBM="$DB"
expect_eq "(o4m0) the mutant's world: T1 past the rule, its ask open" "0|1" "$DOOR_RC|$(dl_ask "$DBM" 'sent=')"
dl_lines "$(( DL_ROOM + 2000 ))" > "$DL_PR/tests/big.test.sh" && dl_commit "$DL_PR" "tests cut inside the rule"
door_run "$DBM" env DOOR_MUTANT_FN=line_publish 'DOOR_MUTANT=s|worktree_budget_close "$root" "$plan" "$row" landed|:|' \
  bash "$DL_DRIVER" "$DL_LIBDIR" "$DL_PR" "door fixture"
expect_eq "(o4m) MUTANT the close cut from the publish: T1 lands, and its ask stays open" "0|1|1|0" \
  "$DOOR_RC|$(dl_published "$DBM" T1 | /usr/bin/grep -c .)|$(dl_ask "$DBM" 'sent=')|$(dl_ask "$DBM" 'reply=')"

dl_budget_world budget-drop; DBD="$DB"; DBD_P="$DB/$DOOR_PLAN_REL"
dl_lib "$DBD" plan-read.sh allowance_raise "$DBD_P" overrun-tests 3000 5000 0 person 'tests may land 5000 over'
expect_eq "(o6) a raise of the rule before T1 lands is written, and T1's ask stays open: the raise answers no ask" \
  "0|1|1|0" "$DOOR_RC|$(dl_n "$DBD" 'raise|allowance=overrun-tests|from=3000|to=5000|')|$(dl_ask "$DBD" 'sent=')|$(dl_ask "$DBD" 'reply=')"
dl_lib "$DBD" units.sh units_dispatch_back "$DBD_P" T1 dw-T1
DBD_CFG="$WORLD_ROOT/drop-config"; DBD_TX="$DBD_CFG/projects/$(bash -c '. "$1/detect.sh" >/dev/null 2>&1; project_slug "$2"' _ "$DL_LIBDIR" "$DBD")/$WORLD_SID.jsonl"
mkdir -p "${DBD_TX%/*}" && jq -c '.message.content = "T1 is not wanted now"' "$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move/typed.jsonl" > "$DBD_TX"
printf 'root=%s\nstarted=2026-10-14T00:00:00Z\ncwd=%s\n' "$BIONIC_SCRIPTS_DIR" "$DBD" > "$DBD/.bionic/tmp/loaded-$WORLD_SID.state"
door_run "$DBD" env CLAUDE_CONFIG_DIR="$DBD_CFG" bash "$DOOR_POKER" task-add T1 --drop
expect_eq "(o5a) on a message that states no drop, task-add --drop drops nothing (exit 1) and leaves T1's ask open" "1|0|0" \
  "$DOOR_RC|$(dl_n "$DBD" 'drop|row=T1|')|$(dl_ask "$DBD" 'reply=dropped T1|')"
jq -c '.message.content = "drop T1" | .uuid = "d0000000-0000-4000-8000-0000000000d1"' "$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move/typed.jsonl" >> "$DBD_TX"
door_run "$DBD" env CLAUDE_CONFIG_DIR="$DBD_CFG" bash "$DOOR_POKER" task-add T1 --drop
expect_eq "(o5) task-add --drop closes T1's ask: dropped, one opening, one close by the drop" "0|1|1|1" \
  "$DOOR_RC|$(dl_n "$DBD" 'drop|row=T1|why=drop T1|')|$(dl_ask "$DBD" 'sent=')|$(dl_ask "$DBD" 'reply=dropped T1|')"

# The close itself, over asks opened by owed_open: two budgets naming T2, one T22, one T4, and the run's budget with no row.
# A close is run under a PATH whose every program is a stub that marks its start, then runs the real one.
DL_ASKS="$WORLD_ROOT/door-asks.sh"
cat > "$DL_ASKS" <<'ASKS'
#!/bin/bash
# <lib dir> <root> <plan> <budget>=<row>...: each budget's ask opened naming its row; T4's and T3's closed under the stubs' PATH, each
# printed `<row> <started|none> rc=<rc>`; then T2's closed, `T2 rc=<rc>`.
. "$1/loader.sh" && bionic_need owed.sh owed_open && bionic_need worktree.sh worktree_budget_close || exit 99
r="$2" p="$3" s="$2/.bionic/tmp/stubs"; shift 3
for k in "$@"; do t="budget: ${k%=*}"; [ -z "${k#*=}" ] || t="$t of ${k#*=}"
  OWED_ROOT="$r" OWED_PLAN="$p" owed_open --answers "raise ${k%=*} to <n>" "budget:${k%=*}" "$t" "a planted ask" || exit 98; done
mkdir -p "$s" || exit 97
IFS=: read -ra ds <<< "$PATH"
for d in "${ds[@]}"; do
  for f in "$d"/*; do
    [ -f "$f" ] && [ -x "$f" ] && [ ! -e "$s/${f##*/}" ] || continue
    printf '#!/bin/sh\necho x >> "%s"\nexec "%s" "$@"\n' "$s.marks" "$f" > "$s/${f##*/}"
  done
done
chmod +x "$s"/* || exit 97
for t in T4 T3; do
  : > "$s.marks"; PATH="$s" worktree_budget_close "$r" "$p" "$t" landed; rc=$?
  if [ -s "$s.marks" ]; then printf '%s started rc=%s|' "$t" "$rc"; else printf '%s none rc=%s|' "$t" "$rc"; fi
done
worktree_budget_close "$r" "$p" T2 landed; printf 'T2 rc=%s\n' "$?"
ASKS
door_run "$DBD" bash "$DL_ASKS" "$DL_LIBDIR" "$DBD" "$DBD_P" tests=T2 code=T2 comment=T22 tools=T4 runs=
expect_eq "(o7) with an ask of the row open the close starts programs; with none it starts none, and answers 0" \
  "0|T4 started rc=0|T3 none rc=0|T2 rc=0" "$DOOR_RC|$DOOR_OUT"
expect_eq "(o7b) …T2's close closes both its budgets, landed T2, and leaves T22's and the run's budget open" "1|1|1|0|1|1" \
  "$(dl_n "$DBD" 'ask|key=budget:tests|.*reply=landed T2|')|$(dl_n "$DBD" 'ask|key=budget:code|.*reply=landed T2|')|$(dl_n "$DBD" 'ask|key=budget:comment|sent=')|$(dl_n "$DBD" 'ask|key=budget:comment|.*reply=')|$(dl_n "$DBD" 'ask|key=budget:runs|')|$(dl_n "$DBD" 'ask|key=budget:runs|sent=')"
expect_eq "(o7c) …and T4's close closed the budget naming T4" "1" "$(dl_n "$DBD" 'ask|key=budget:tools|.*reply=landed T4|')"

# fails-when: a second row past a budget opens a second ask, names itself on the first, or the first row's landing
# leaves the ask open.
dl_lib "$DBD" worktree.sh _wt_overruns "$DBD" "$DBD_P" T5 past 'overrun: tests 4000/0 · past 3000'
dl_lib "$DBD" worktree.sh _wt_overruns "$DBD" "$DBD_P" T6 past 'overrun: tests 5000/0 · past 3000'
expect_eq "(o8) two rows past one budget: one ask, its third round, naming the first and the number it needs, proposing a raise, the slot kept" "1|0|1|1" \
  "$(dl_n "$DBD" 'ask|key=budget:tests|round=3|sent=')|$(dl_n "$DBD" 'ask|key=budget:tests|round=4|')|$(dl_n "$DBD" 'ask|key=budget:tests|round=3|sent=.*|title=budget: tests of T5|prompt=tests 4000/0 at the landing of T5')|$(dl_n "$DBD" 'ask|key=budget:tests|round=3|sent=.*|answers=raise tests to [0-9]*;raise tests to <n>;')"
dl_lib "$DBD" worktree.sh worktree_budget_close "$DBD" "$DBD_P" T6 landed; DL_O8="$(dl_n "$DBD" 'ask|key=budget:tests|.*reply=landed T6|')"
dl_lib "$DBD" worktree.sh worktree_budget_close "$DBD" "$DBD_P" T5 landed
expect_eq "(o8b) …the other row's landing leaves it open, the row it names closes it" "0|1" "$DL_O8|$(dl_n "$DBD" 'ask|key=budget:tests|.*reply=landed T5|')"

section "§BEFORE: a queued landing meets the release check before its suites, and publishes the commit it judged"

# The landing line's model world (tests/lib/landing-world.sh), past a published release row so the line renders the
# release numbers as a commit of its own on the candidate. Its check, at the release base, appends the commit it is
# handed to a file and exits as it was written. Last in the suite: the carrier's environment plants a clock.
LL_HERE="$(cd "$(dirname "$0")" && pwd -P)"
. "$LL_HERE/lib/landing-world.sh" || no "lib/landing-world.sh loads" "it does not"
ll_plan() { printf '%s/%s' "$1" "$DOOR_PLAN_REL"; }   # <root> -> its plan, which the model world names as the door world does
ll_carrier_env; world_cost a.test.sh 5 0.5 5
dl_early_world() {  # <check's exit> -> DE, its release base DE_J, T1 launched on a.test.sh
  local p
  DE="$(ll_world)" && p="$(ll_plan "$DE")" || return 1
  printf '# Changelog\n\n## 9.9.9 — 2026-10-20\n\n### The landing numbers\n\n`landing-report --rows` at 0 on 2026-10-20T00:00:00Z:\n\n```\nlandings: as released\n```\n' > "$DE/CHANGELOG.md"
  printf 'printf "%%s\\n" "$BIONIC_CHECK_HEAD" >> "$BIONIC_CHECK_PROJECT/.bionic/tmp/judged"\nexit %s\n' "$1" > "$DE/chk.sh"
  printf 'release-check: bash chk.sh\n' > "$DE/.bionic/config.yaml"
  git -C "$DE" add CHANGELOG.md chk.sh && git -C "$DE" commit -qm "the release and its check" || return 1
  DE_J="$(git -C "$DE" rev-parse HEAD)"
  awk -v j="$DE_J" '{ print } /^working-branch: / { print "release: 9.9.9"; print "base-sha: " j }
    /^\| T2 \| 4 \| build \|/ { print "| T9 | 7 | doc | the release 9.9.9 | — | 10 | REQ-1 | CHANGELOG.md | — |" }' "$p" > "$p.n" && mv "$p.n" "$p"
  printf 'run/v1|ev=%s|at=2026-10-20T00:00:0%s\n' 'dispatch|row=T9|name=wx-T9' 1Z 'tree|row=T9|path=.worktrees/T9' 2Z \
    "published|row=T9|commit=$DE_J|kind=hand|by=t|why=w" 3Z >> "$(run_log "$p")"; seal_fixture "$p" "$(run_log "$p")"
  ll_launch "$DE" T1 a.test.sh
}
dl_early() {  # <root> [<env>…] -> DE_OUT, DE_RC: T1's ready through the driver and the line's carry of it
  DE_OUT="$(cd "$1/.worktrees/T1" && carry_call "$1/.bionic/docs/record/wave-x/line" env "${@:2}" bash "$DL_DRIVER" "$DL_LIBDIR" ready)"; DE_RC=$?
}
dl_early_n() { dl_record "$1" | /usr/bin/grep -c "^run/v1|ev=$2|row=T1|"; }   # <root> <event> -> T1's lines of it
dl_handed() { cat "$1/.bionic/tmp/judged" 2>/dev/null; }   # <root> -> each commit the check was handed
dl_pub_field() { dl_published "$1" T1 | tail -1 | tr '|' '\n' | sed -n "s/^$2=//p"; }   # <root> <field> -> on T1's publish

dl_early_world 1; DF="$DE"; DF_J="$DE_J"
dl_early "$DF" DOOR_MUTANT=
expect_contains "(b1) a release check that refuses returns the queued row check-failed" \
  "REFUSED reason=check-failed why=release-check rc=1" "$DE_OUT"
expect_eq "(b1b) …and the working branch does not move" "$DF_J" "$(dl_head "$DF")"
expect_eq "(b2) the log holds T1's ready and candidate lines and no verdict: no suite ran before the refusal" "1 1 0" \
  "$(dl_early_n "$DF" ready) $(dl_early_n "$DF" candidate) $(dl_early_n "$DF" verdict)"
DF_K="$(dl_handed "$DF")"
expect_eq "(b3) the check ran once, on the release numbers commit over the candidate" "1|line: release numbers T1" \
  "$(printf '%s\n' "$DF_K" | /usr/bin/grep -c .)|$(git -C "$DF" log -1 --format=%s "$DF_K" 2>/dev/null)"

dl_early_world 0; DP="$DE"
dl_early "$DP" DOOR_MUTANT=
DP_C="$(dl_pub_field "$DP" commit)"; DP_K="$(dl_handed "$DP")"
expect_eq "(b4) CONTROL a release check that passes lands the row" "0" "$DE_RC"
expect_eq "(b4b) CONTROL …with a green verdict for its suite on the candidate" "1" \
  "$(/usr/bin/grep -c "^run/v1|ev=verdict|row=T1|commit=$DP_C|suite=a.test.sh|result=green|" "$(run_log "$DP/$DOOR_PLAN_REL")")"
expect_eq "(b5) the check ran once, and the working branch is the commit it judged" "1 $DP_K" \
  "$(printf '%s\n' "$DP_K" | /usr/bin/grep -c .) $(dl_head "$DP")"
expect_eq "(b5b) …the numbers commit on the published candidate, named on the publish" "$DP_C|$DP_K" \
  "$(git -C "$DP" rev-parse "$DP_K^1" 2>/dev/null)|$(dl_pub_field "$DP" numbers)"

dl_early_world 1; DM="$DE"
dl_early "$DM" DOOR_MUTANT_FN=_line_judge 'DOOR_MUTANT=s#_LINE_JUDGED="";#_LINE_JUDGED=""; [ "${FUNCNAME[1]}" != _line_check_carry ] || return 0;#'
expect_contains "(bm1) MUTANT the check called from the publish alone: the row is still refused check-failed" \
  "REFUSED reason=check-failed why=release-check rc=1" "$DE_OUT"
expect_eq "(bm1b) MUTANT …after its suite ran: the log holds its verdict" "1" "$(dl_early_n "$DM" verdict)"

dl_early_world 0; DN="$DE"
dl_early "$DN" DOOR_MUTANT_FN=line_publish 'DOOR_MUTANT=s|tip="${_LINE_JUDGED##\*:}"|tip="$cand"|'
DN_C="$(dl_pub_field "$DN" commit)"
expect_eq "(bm2) MUTANT the candidate published while the check judged the numbers commit: the branch is the candidate" \
  "0 $DN_C" "$DE_RC $(dl_head "$DN")"
expect_ne "(bm2b) MUTANT …a commit the check never read" "$(dl_handed "$DN")" "$(dl_head "$DN")"

finish
