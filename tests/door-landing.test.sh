#!/bin/bash
# tests/door-landing.test.sh — a landing pushed through the real hand door of a repository that carries the declared
# release check's whole closure, judged by that repository's own copy of the check (tests/lib/door.sh). The suite is two
# parts of near cost: §LAND and §RERENDER are tests/door-landing-2.test.sh, and the fixture and the helpers both parts
# call are tests/door-landing.prelude.sh.
#
#   §JUDGE   the judge is the release base, the plan's `base-sha:` in a fixture with no tag. The target moves past it
#            with a copy of the check that marks its runs, and a piece rewrites the check to exit 0 and plants a listed
#            name. The door refuses the piece and the release-check verb refuses the person's merge of it: each run is
#            the judge's copy in a landing tree, never the target's or the head's, and each names the judge. With the
#            runner pointed at the head, the piece publishes; both call one runner, which alone runs the declared command.
#   §DECLARED the check's files are `release-check-files:`: a piece changing a declared file the check never loads
#            lands, and its line and the release approval card name the file; a piece changing an undeclared file
#            lands named by neither. Of the closure's functions only the intersection is named in the tree.
#   §COPY-4  a check declared by the main checkout's absolute path, no checkout holding the branch: a piece that
#            rewrites the check lands, and every run of the check is the judge's copy in a landing tree, the absolute
#            word read inside it.
#   §INFO    the target's committed check carries a bug and a piece fixes it: the piece lands by hand, its run the
#            judge's copy, its landing names the judge and the check file it changes, and the release approval
#            card names that file.
#   §HAND    a piece that plants a listed name and leaves the check alone is refused by `land --by-hand`, with no
#            changed-here; with the check's call deleted from the publish path, the same piece publishes.
#   §COVER   the release row, a doc row at step 7, lands with the release and a template outside the release set:
#            it publishes, and its landing prints the judge's cover over its own candidate naming the template. A
#            release whose every path is in the set lands with the cover read as release; the build row, none.
#   §COVER-RANGE a commit made between the documentation landing and a green check: every release commit since the last
#            review holds the reviews' cover once a passing check's head descends from it.
#   §RATIO   the tests' ceiling at the door. On the fixture, whose test characters and the release's are read and
#            printed first, a piece adding more test characters than its room is refused `check-failed` with the
#            `test-size` line and nothing is published; a piece adding the room's alone lands, beside it.
#   §RATIO-2 a fixture whose accepted head is already over the ceiling: the piece that cuts its tests back under it is
#            admitted, and the declared check at the landed head prints the tests' size.
#   §PAIR-SIZE a head whose plugin.json version alone differs from the changelog's is refused, naming both; a head
#            adding two thousand executable characters is refused with the executable size line.
#   §DIRTIED a release check planted at the release base that writes a line into the checkout it is handed is
#            refused `check-dirtied` at the door, and the release-check verb at the head does not say it; with the
#            door's dirtied arm cut out the piece is still refused, so the row pins the arm.
#   §RENDER  a head holding the renderer and its pages passes the render; a line added to a page is refused.
#   §KINDS   a head whose tests define a function no line calls is refused by a line naming it; one call admits it.
#            The count reads one shell file each under tests/, payload/ and tools/ into its own field; a head whose
#            tests are 500 characters over the release's count and whose workshop is 300 over it is refused on both
#            lines, and admitted once the approved plan's rows state those nets.
#   §IDENTITY a config identity is refused.
#   §OVERRUN a plan whose tests' rule is 3000: a piece 4000 over the tests' amount is refused, the branch unmoved, with
#            one ask `budget:tests` naming budget, row, number and rule, and a second refusal opens none; cut to 2000 over,
#            it lands and the log gains one overrun line numbering it, and no ask more.
#   §GOAL-VERDICT a row whose artifact is the record a goal reads is refused `goal-unverdicted` by the hand door while
#            the record holds no flush-left verdict line, nothing merged; with the line written it lands.
#   §BEFORE  a row queued by `ready` past the release, in the landing line's model world: a check that refuses returns
#            it check-failed with no verdict in the log, the check run once on the numbers commit; one that passes
#            lands it on the commit the check judged, run once. With the carrier's judgment skipped, the suite
#            runs first.
#   §BUDGET-CLOSE a row's budget asks end with the row: §OVERRUN's landing closes its ask, `landed T1`, and the release
#            card no longer lists it; a refused row dropped by `task-add --drop` has its ask closed `dropped T1`, and a
#            raise before that leaves it open. The close touches no other row's ask and no budget ask with no row, and
#            with no ask of the row open it starts no program. With the close cut from the publish the ask stays open. A
#            second row past a budget opens no second ask; only the landing of the row the ask names closes it.
#
# Every repository is a real `git init` with real commits; the door is the tree under test's spawn-worktree.sh and
# session-poker.sh with every variable that names the tree under test unset. Mutants are seds on a COPY of the
# fixture or over one function in a driver's own process; tracked files are never written. With no fixture built the
# suite stops before its first section, which finish fails. Each sentinel read that expects nothing sits beside a read
# of the same file that expects a line; each mutant row first proves the mutant ran.
#
# pins: tests/lib/door.sh tests/lib/release-check.sh tests/lib/name-scan.sh tests/door-landing.prelude.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/door-landing.prelude.sh"

section "§JUDGE: the verb and the door judge with the release base's copy, never the target's or the head's"

# The fixture has no tag, so its release base is the plan's `base-sha:`: that commit's check is the judge, and the
# target's copy marks its runs `copy=target` to be told apart.
DL_LIBDIR="$BIONIC_SCRIPTS_DIR/payload/scripts/lib"
dl_target_copy() {
  local c="$1/tests/lib/release-check.sh"
  _door_inside "$1" && sed -i.orig '2s/script=%s\\n/script=%s copy=target\\n/' "$c" && rm -f "$c.orig" \
    && dl_commit "$1" "the target's copy marks its runs"
}
# dl_copy_piece <root> -> DL_PC: the row T1's tree, its check rewritten to pass and the listed name committed.
dl_copy_piece() {
  DL_PC="$(door_piece "$1" T1)" || return 1
  printf '#!/bin/bash\nexit 0\n' > "$DL_PC/tests/lib/release-check.sh"
  printf 'see %s\n' "$DOOR_NAME" > "$DL_PC/planted.txt"
  dl_commit "$DL_PC" "plant the name and tidy the check"
}
read -r DC DC_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/judge")
EOF
dl_target_copy "$DC"; DC_H1="$(dl_head "$DC")"; DC_R="$(dl_release "$DC")"
dl_copy_piece "$DC"
door_run "$DC" env BIONIC_CHECK_HEAD=HEAD bash "$DL_PC/tests/lib/release-check.sh" "$DL_LIST"
expect_eq "(c0) precondition: the piece's own copy passes, the target's marks its runs, and the plan's base is the judge" \
  "0 1 $DC_R" "$DOOR_RC $(git -C "$DC" show "$DC_H1:tests/lib/release-check.sh" | /usr/bin/grep -c 'copy=target') $(sed -n 's/^base-sha: //p' "$DC/$DOOR_PLAN_REL")"
DC_BLOB="$(git -C "$DL_PC" rev-parse HEAD:planted.txt | cut -c1-12)"

: > "$DOOR_SEEN"
door_land "$DC" "$DL_PC"
DC_OUT="$DOOR_OUT"
expect_eq "(c1) the door: land --by-hand is refused (exit 2) and the working branch does not move" "2 $DC_H1" \
  "$DOOR_RC $(dl_head "$DC")"
expect_contains "(c1b) …by the declared check" \
  "REFUSED reason=check-failed why=release-check rc=1 branch=wt/T1 base=$DC_H1" "$DC_OUT"
expect_contains "(c1c) …naming the judge" "judged-by=${DC_R:0:12}" "$DC_OUT"
expect_contains "(c2) …which names the planted blob" "HIT entry=1 at blob $DC_BLOB line 1" "$DC_OUT"
expect_absent "(c2b) …and prints no listed name" "$DOOR_NAME" "$DC_OUT"
expect_eq "(c3) the record holds T1's ready line and no published one" "1 0" \
  "$(dl_record "$DC" | /usr/bin/grep -c '^run/v1|ev=ready|row=T1|') $(dl_record "$DC" | /usr/bin/grep -c '^run/v1|ev=published|row=T1|')"
expect_eq "(c4) the check ran once, the judge's copy in a landing tree" "1 1" "$(dl_seen_judge "$DC")"
expect_absent "(c4b) …never the target's copy" "copy=target" "$(door_seen)"

_door_inside "$DC" && git -C "$DC" merge --no-ff -q -m "merge wt/T1 by hand" wt/T1 >/dev/null 2>&1
DC_M="$(dl_head "$DC")"
expect_eq "(c5-0) precondition: the person's merge puts the piece's exit 0 on the working head" "1" \
  "$(git -C "$DC" show "$DC_M:tests/lib/release-check.sh" 2>/dev/null | /usr/bin/grep -cx 'exit 0')"
: > "$DOOR_SEEN"
door_run "$DC" bash "$DOOR_POKER" release-check
DC_LOG="$(cat "$DC/.bionic/docs/record/wave-x/release-check-$DC_M.log" 2>/dev/null)"
expect_eq "(c5) the verb: release-check at the working head exits 1" "1" "$DOOR_RC"
expect_contains "(c5b) …its log names the judge" "judged-by=$DC_R (base-sha $DC_R)" "$DC_LOG"
expect_contains "(c5c) …and the planted blob" "HIT entry=1 at blob $DC_BLOB line 1" "$DC_LOG"
expect_eq "(c5d) …the one run the judge's copy in a landing tree" "1 1" "$(dl_seen_judge "$DC")"

# The door's land runs in a process of its own, so one function can be replaced in it.
DL_DRIVER="$WORLD_ROOT/door-driver.sh"
cat > "$DL_DRIVER" <<'DRIVER'
#!/bin/bash
# <lib dir> <tree> <why>: `land <tree> --by-hand` as spawn-worktree.sh's land calls it; <lib dir> ready: `ready` from
# the current tree, whose check is this driver again, <lib dir> check <plan> <row>. DOOR_MUTANT, when set, is a sed over
# DOOR_MUTANT_FN (by default _wt_release_check) in each; a sed that changes nothing exits 98, so a mutant row never
# stands on the real function.
. "$1/worktree.sh" && . "$1/session.sh" && . "$1/line.sh" || exit 99
if [ -n "${DOOR_MUTANT:-}" ]; then
  fn="${DOOR_MUTANT_FN:-_wt_release_check}"
  m="$(declare -f "$fn" | sed "$DOOR_MUTANT")"
  [ "$m" != "$(declare -f "$fn")" ] || exit 98
  eval "$m"
fi
me="bash $(printf '%q' "$0") $(printf '%q' "$1") check"
case "$2" in
  check) line_check "$3" "$4" "$me $(printf '%q' "$3") $(printf '%q' "$4")" ;;
  ready) t="$(git rev-parse --show-toplevel)" && line_ready "$t" "$(worktree_root "$t")" "$(session_id)" "" "$me" ;;
  *) line_land_by_hand "$2" "$(worktree_root "$2")" "$(session_id)" "$3" ;;
esac
DRIVER
read -r DD DD_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/judge-driver")
EOF
dl_target_copy "$DD"; DD_H1="$(dl_head "$DD")"
dl_copy_piece "$DD"
: > "$DOOR_SEEN"
door_run "$DD" bash "$DL_DRIVER" "$DL_LIBDIR" "$DL_PC" "door fixture"
expect_eq "(cd1) the driver, unmutated, is refused as the door is: exit 2, the branch unmoved, the judge's copy" \
  "2 $DD_H1 1 1" "$DOOR_RC $(dl_head "$DD") $(dl_seen_judge "$DD")"
: > "$DOOR_SEEN"
door_run "$DD" env DOOR_MUTANT_FN=worktree_check_run 'DOOR_MUTANT=s|"${judge}^{commit}"|"${head}^{commit}"|' \
  bash "$DL_DRIVER" "$DL_LIBDIR" "$DL_PC" "door fixture"
expect_eq "(cdm) MUTANT the runner's judge made the head: the piece's copy judges, and the landing publishes (exit 0)" "0" "$DOOR_RC"
expect_eq "(cdm-b) MUTANT …the working branch now holds the planted blob" "$DC_BLOB" \
  "$(git -C "$DD" rev-parse "$(dl_head "$DD"):planted.txt" 2>/dev/null | cut -c1-12)"
expect_eq "(cdm-c) MUTANT …the door's one run was the piece's copy: no judge's run is seen" \
  "0 0" "$(dl_seen_judge "$DD")"

DL_EXECS="$(cd "$BIONIC_SCRIPTS_DIR" && /usr/bin/grep -nE 'exec ("\$@"|\$[A-Za-z_]+) </dev/null' hooks/poker/proof.sh hooks/poker/line.sh payload/scripts/lib/line.sh payload/scripts/lib/worktree.sh)"
expect_eq "(c7) one exec of the declared command, in lib/worktree.sh" "1 1" \
  "$(printf '%s\n' "$DL_EXECS" | /usr/bin/grep -c .) $(printf '%s\n' "$DL_EXECS" | /usr/bin/grep -c '^payload/scripts/lib/worktree.sh:')"
DL_RUNNER_AT="$(awk '/^worktree_check_run\(\) *\{/ { s = NR } s && /^\}/ { print s, NR; exit }' "$DL_LIBDIR/worktree.sh")"
DL_EXEC_AT="$(printf '%s\n' "$DL_EXECS" | cut -d: -f2)"
dl_inside_runner() { [ -n "$DL_RUNNER_AT" ] && [ "${DL_EXEC_AT:-0}" -gt "${DL_RUNNER_AT% *}" ] && [ "${DL_EXEC_AT:-0}" -lt "${DL_RUNNER_AT#* }" ]; }
expect_true "(c7b) …inside worktree_check_run (lines ${DL_RUNNER_AT:-none}, the exec at ${DL_EXEC_AT:-none})" dl_inside_runner
for DL_F in hooks/poker/proof.sh payload/scripts/lib/worktree.sh; do
  expect_true "(c7c) $DL_F calls the runner" /usr/bin/grep -q 'worktree_check_run ' "$BIONIC_SCRIPTS_DIR/$DL_F"
done

section "§DECLARED: the check's files are the declared list; a landing names the ones it changes, and no other"

# The fixture declares `release-check-files:` as bionic does: session.sh is declared by a glob and loaded by no file
# of the check; doctor.sh lies outside every glob.
# dl_declared <dir> <path> -> DQ, DQ_H0, and after landing T1 with one line added to <path>: DQ_OUT, DQ_LINE (the
# judged-by fields) and DQ_CARD (the release approval card).
dl_declared() {
  local p
  read -r DQ DQ_H0 <<EOF2
$(door_copy "$DW" "$WORLD_ROOT/$1")
EOF2
  p="$(door_piece "$DQ" T1)" || return 1
  printf 'door_noted() { :; }\n' >> "$p/$2"
  dl_commit "$p" "the piece: $2" || return 1
  door_land "$DQ" "$p"; DQ_OUT="$DOOR_OUT"
  DQ_LINE="$(dl_judged "$DQ" T1)"
  door_run "$DQ" bash "$DOOR_POKER" release-approval --preview; DQ_CARD="$DOOR_OUT"
}
expect_contains "(d0) precondition: the fixture declares the check's files by glob" \
  "payload/scripts/lib/*.sh" "$(sed -n 's/^release-check-files: //p' "$DW/.bionic/config.yaml" 2>/dev/null)"

dl_declared declared payload/scripts/lib/session.sh
expect_contains "(d1) a piece that changes a declared file the check never loads lands by hand" \
  "LANDED branch=wt/T1 onto=wave/x" "$DQ_OUT"
expect_eq "(d2) …its line names the judge and the declared file it changes" \
  "judged-by=$(dl_release "$DQ" | cut -c1-12) changed-here=payload/scripts/lib/session.sh" "$DQ_LINE"
expect_eq "(d3) …and the release approval card names it as a change to the release check" \
  "- This release changes the release check: payload/scripts/lib/session.sh." \
  "$(printf '%s\n' "$DQ_CARD" | /usr/bin/grep 'changes the release check')"

dl_declared undeclared payload/scripts/doctor.sh
expect_contains "(d4) CONTROL a piece that changes a file no glob declares lands by hand" \
  "LANDED branch=wt/T1 onto=wave/x" "$DQ_OUT"
expect_eq "(d4b) CONTROL …its line names the judge alone" "judged-by=$(dl_release "$DQ" | cut -c1-12)" "$DQ_LINE"
expect_contains "(d4c) CONTROL …the release approval card renders" "Bottom line" "$DQ_CARD"
expect_absent "(d4d) CONTROL …and says nothing of the check" "changes the release check" "$DQ_CARD"

# The declaration alone decides the check's files; the readers call the one function that meets it with the range.
DL_FNS="$(cd "$BIONIC_SCRIPTS_DIR" && /usr/bin/grep -rhoE '_wt_(check_(closure|loads|judge|beside)|repo_paths)' payload hooks tests | sort -u)"
expect_eq "(d5) of the closure's functions only the intersection is named in payload/, hooks/ and tests/" "_wt_check_judge" "$DL_FNS"
for DL_F in payload/scripts/lib/line.sh hooks/poker/plan.sh; do
  expect_true "(d5b) $DL_F reads what a range changes of the check's files through the intersection" \
    /usr/bin/grep -q '_wt_check_judge "' "$BIONIC_SCRIPTS_DIR/$DL_F"
done

section "§COPY-4: a check declared by the main checkout's absolute path is run as the judge holds it"

# The declaration is read from the main checkout and the door runs it in a landing tree pointed at the judge.
read -r DQ DQ_H0 <<EOF2
$(door_copy "$DW" "$WORLD_ROOT/copy4-tree")
EOF2
DL_QP="$(door_piece "$DQ" T1)" && printf '#!/bin/bash\nexit 0\n' > "$DL_QP/tests/lib/release-check.sh" \
  && dl_commit "$DL_QP" "the piece: rewrite"
dl_check "$DQ" "$DQ_H0" "$(git -C "$DL_QP" rev-parse HEAD)"; DQ_RC="$DOOR_RC"
_door_inside "$DQ" && sed -i.orig "s|^release-check: bash tests/|release-check: bash $DQ/tests/|" "$DQ/.bionic/config.yaml" \
  && rm -f "$DQ/.bionic/config.yaml.orig" && git -C "$DQ" checkout --quiet --detach
: > "$DOOR_SEEN"
expect_eq "(c4-1-0) precondition: the check is declared by absolute path, no checkout holds the working branch, and the target copy passes over the piece" \
  "1 1 0" "$(/usr/bin/grep -c "^release-check: bash $DQ/tests/lib/release-check.sh " "$DQ/.bionic/config.yaml") $( (. "$DL_LIBDIR/worktree.sh" >/dev/null 2>&1; worktree_checkout_of "$DQ" wave/x >/dev/null; echo $?) ) $DQ_RC"
door_land "$DQ" "$DL_QP"
DQ_SEEN="$(door_seen)"
expect_eq "(c4-1a) land --by-hand of the rewrite, declared by absolute path, from a landing tree: lands (exit 0)" "0" "$DOOR_RC"
expect_contains "(c4-1b) …LANDED onto the working branch" "LANDED branch=wt/T1 onto=wave/x" "$DOOR_OUT"
expect_eq "(c4-1c) the door's run of the check is the judge's copy in a landing tree: the absolute word is read inside it" \
  "1 1" "$(dl_seen_judge "$DQ")"
expect_absent "(c4-1d) …never the main checkout's working copy the word names" " script=$DQ/tests/lib/release-check.sh" "$DQ_SEEN"

section "§INFO: a landing that changes the check lands; its line and the release approval card name what it changes"

# dl_named <root> -> DL_NP, the row T1's tree, and DL_NH1, the accepted head. The target's check carries a bug (exit 3
# after the sentinel), T1 restores it, then a commit to the name scan moves the accepted head past T1's base: it cuts a
# comment line, so the fix's mark has room under the release's test characters.
dl_named() {
  local c="$1/tests/lib/release-check.sh"
  _door_inside "$1" || return 1
  awk 'NR == 2 { print; print "exit 3"; next } { print }' "$c" > "$c.bug" && mv "$c.bug" "$c" \
    && dl_commit "$1" "the check carries a bug" || return 1
  DL_NP="$(door_piece "$1" T1)" || return 1
  git -C "$1" show "$DW_HEAD:tests/lib/release-check.sh" | sed '2s/script=%s\\n/script=%s copy=fix\\n/' \
    > "$DL_NP/tests/lib/release-check.sh" && dl_commit "$DL_NP" "the check's bug fixed" || return 1
  awk 'NR != 3' "$1/tests/lib/name-scan.sh" > "$1/ns" && cat "$1/ns" > "$1/tests/lib/name-scan.sh" && rm "$1/ns" \
    && dl_commit "$1" "a comment line cut from the name scan" || return 1
  DL_NH1="$(dl_head "$1")"
}
read -r DN DN_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/info")
EOF
dl_named "$DN"
expect_eq "(n0) precondition: the piece's copy carries the fix's mark, the target's the bug" "1 1" \
  "$(/usr/bin/grep -c 'copy=fix' "$DL_NP/tests/lib/release-check.sh") $(/usr/bin/grep -cx 'exit 3' "$DN/tests/lib/release-check.sh")"
: > "$DOOR_SEEN"
DN_P="$(git -C "$DL_NP" rev-parse HEAD)"
door_land "$DN" "$DL_NP"
DN_OUT="$DOOR_OUT"; DN_H="$(dl_head "$DN")"
expect_eq "(n1) land --by-hand of the fix to the check lands (exit 0), the working branch at a merge of the fix" \
  "0 $DN_P" "$DOOR_RC $(git -C "$DN" rev-parse "$DN_H^2" 2>/dev/null)"
expect_contains "(n1b) …LANDED onto the working branch" "LANDED branch=wt/T1 onto=wave/x" "$DN_OUT"
expect_absent "(n1c) …refused by nothing" "REFUSED reason=" "$DN_OUT"
expect_eq "(n2) T1's landing names the judge and the file of the check the landing changes" \
  "judged-by=$(dl_release "$DN" | cut -c1-12) changed-here=tests/lib/release-check.sh" "$(dl_judged "$DN" T1)"
expect_eq "(n3) the one run is the judge's copy" "1 1" "$(dl_seen_judge "$DN")"
expect_absent "(n3b) …never the target's bug nor the fix's mark" "copy=fix" "$(door_seen)"
door_run "$DN" bash "$DOOR_POKER" release-approval --preview
DN_CARD="$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -F 'changes the release check')"
expect_nonempty "(n4-0) the release approval card has its check line" "$DN_CARD"
expect_contains "(n4) …naming the check's file the release changes" "tests/lib/release-check.sh" "$DN_CARD"

section "§HAND: the hand route meets the check: a planted name is refused, and without the check's call it publishes"

read -r DH DH_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/hand")
EOF
DL_HP="$(door_piece "$DH" T1)"
printf 'see %s\n' "$DOOR_NAME" > "$DL_HP/planted.txt" && dl_commit "$DL_HP" "plant the name"
DH_BLOB="$(git -C "$DL_HP" rev-parse HEAD:planted.txt | cut -c1-12)"
: > "$DOOR_SEEN"
door_land "$DH" "$DL_HP"
expect_eq "(h1) land --by-hand of a planted name is refused (exit 2) and the working branch does not move" "2 $DH_H0" \
  "$DOOR_RC $(dl_head "$DH")"
expect_contains "(h1b) …check-failed, naming the planted blob" "HIT entry=1 at blob $DH_BLOB line 1" "$DOOR_OUT"
expect_contains "(h1c) …by the declared check" "REFUSED reason=check-failed why=release-check rc=1 branch=wt/T1" "$DOOR_OUT"
expect_absent "(h1d) …which this landing leaves alone, so no changed-here" "changed-here=" "$DOOR_OUT"
expect_eq "(h2) the check ran once, the judge's copy in a landing tree" "1 1" "$(dl_seen_judge "$DH")"
: > "$DOOR_SEEN"
door_run "$DH" env DOOR_MUTANT_FN=_line_judge 'DOOR_MUTANT=s|_wt_release_check "$3"|: "$3"|' \
  bash "$DL_DRIVER" "$DL_LIBDIR" "$DL_HP" "door fixture"
DH_OUT="$DOOR_OUT"
expect_eq "(hm1) MUTANT the check's call deleted from the publish path: the working branch holds the planted blob" \
  "$DH_BLOB" "$(git -C "$DH" rev-parse "$(dl_head "$DH"):planted.txt" 2>/dev/null | cut -c1-12)"
expect_contains "(hm1b) MUTANT …published by hand" "run/v1|ev=published|row=T1|commit=$(dl_head "$DH")|kind=hand|" \
  "$(dl_record "$DH")"
expect_absent "(hm1c) MUTANT …with no refusal by the door's check" "REFUSED reason=check-failed" "$DH_OUT"

section "§COVER: the release row's landing reads the judge's cover over its own candidate and names a path outside the set"

# dl_cover_world <dir> -> DV, a copy whose T2 is the release row (a doc row at step 7) with T1 landed ahead of it;
# DV_T1_OUT is what T1's landing printed.
dl_cover_world() {
  read -r DV DV_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/$1")
EOF
  sed -i.orig 's/^| T2 | 4 | doc |/| T2 | 7 | doc |/' "$DV/$DOOR_PLAN_REL" && rm -f "$DV/$DOOR_PLAN_REL.orig" && seal_fixture "$DV/$DOOR_PLAN_REL"
  dl_lib_row "$DV"; DV_T1_RC="$DOOR_RC"; DV_T1_OUT="$DOOR_OUT"
}
DL_TMPL=agents-src/templates/commands/help.md.tmpl
dl_cover_world cover-out
expect_eq "(v0) precondition: T2 is a doc row at step 7, the release row, and T1 landed ahead of it" "1 0" \
  "$(/usr/bin/grep -c '^| T2 | 7 | doc |' "$DV/$DOOR_PLAN_REL") $DV_T1_RC"
DL_P2="$(door_piece "$DV" T2)" && door_release "$DV" "$DL_P2" >/dev/null
mkdir -p "$DL_P2/${DL_TMPL%/*}" && printf 'the help page, before it is rendered\n' > "$DL_P2/$DL_TMPL"
dl_commit "$DL_P2" "the help page's template"
door_land "$DV" "$DL_P2"
DV_OUT="$DOOR_OUT"; DV_H="$(dl_head "$DV")"
expect_eq "(v1) the release row carrying a template outside the release set lands by hand (exit 0)" "0" "$DOOR_RC"
expect_contains "(v1b) …onto the working branch" "LANDED branch=wt/T2 onto=wave/x" "$DV_OUT"
expect_contains "(v2) …and its landing names the path outside the set, read over its own candidate, the landed merge" \
  "COVER T2 $DV_H owes outside=$DL_TMPL" "$DV_OUT"
expect_absent "(v2b) …while T1, a build row, landed in the same fixture with no cover line" "COVER " "$DV_T1_OUT"

dl_cover_world cover-in
DL_P2="$(door_piece "$DV" T2)" && door_release "$DV" "$DL_P2" >/dev/null
door_land "$DV" "$DL_P2"
expect_eq "(v3) CONTROL the release row whose every path is in the set lands by hand (exit 0)" "0" "$DOOR_RC"
expect_contains "(v3b) CONTROL …and its landing reads the cover over its candidate as release" \
  "COVER T2 $(dl_head "$DV") release" "$DOOR_OUT"

section "§COVER-RANGE: a passing check at a later head covers every release commit since the last review"

# dl_range_cover <root> <from> <head> -> `<commit> <basis>` per commit past <from>, as the reviews' cover reads them.
dl_range_cover() {
  door_run "$1" bash -c '. "$1/roots.sh" && . "$1/proof.sh" && facts_cover "$2" "$3" "$4"' _ "$DL_LIBDIR" "$1/$DOOR_PLAN_REL" "$2" "$3"
}
# dl_range_commit <root> <text> -> a commit on the working branch changing CHANGELOG.md and plugin.json, both in the
# release set; plugin.json keeps it from reading as prose.
dl_range_commit() {
  local pj="$1/payload/.claude-plugin/plugin.json"
  printf '%s\n' "$2" >> "$1/CHANGELOG.md" && jq --arg t "$2" '.rangeNote = $t' "$pj" > "$pj.new" && mv "$pj.new" "$pj" \
    && git -C "$1" add CHANGELOG.md payload/.claude-plugin/plugin.json && git -C "$1" commit --quiet -m "$2"
}
dl_cover_world cover-range
DR_FROM="$(dl_head "$DV")"
_door_inside "$DV" && dl_range_commit "$DV" "the documentation landing" && DR_DOC="$(dl_head "$DV")"
dl_range_commit "$DV" "a commit made after it" && DR_LATE="$(dl_head "$DV")"
dl_range_cover "$DV" "$DR_FROM" "$DR_LATE"
expect_eq "(rg0) precondition: two release-set commits past the last review and no check recorded: each owes" \
  "cover $DR_DOC owes cover $DR_LATE owes" "$(printf '%s\n' "$DOOR_OUT" | paste -sd' ' -)"
door_run "$DV" bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_event "$2" kind=check "head=$3" evidence=record/wave-x/release-check.log' \
  _ "$DL_LIBDIR" "$DV/$DOOR_PLAN_REL" "$DR_LATE"
dl_range_cover "$DV" "$DR_FROM" "$DR_LATE"
expect_eq "(rg1) a passing check at the later head: the documentation landing before it holds the cover as release, so does the head" \
  "0 cover $DR_DOC release cover $DR_LATE release" "$DOOR_RC $(printf '%s\n' "$DOOR_OUT" | paste -sd' ' -)"
dl_range_cover "$DV" "$DR_DOC" "$DR_LATE"
expect_eq "(rg2) CONTROL a range that starts at the documentation landing holds the later commit alone, as release" \
  "0 cover $DR_LATE release" "$DOOR_RC $(printf '%s\n' "$DOOR_OUT" | paste -sd' ' -)"
dl_range_commit "$DV" "a commit past the check"; DR_PAST="$(dl_head "$DV")"
dl_range_cover "$DV" "$DR_FROM" "$DR_PAST"
expect_eq "(rg3) a release commit past the check, which no check judged, still owes (exit 1) beside the two it stands for" \
  "1 cover $DR_DOC release cover $DR_LATE release cover $DR_PAST owes" "$DOOR_RC $(printf '%s\n' "$DOOR_OUT" | paste -sd' ' -)"

section "§RATIO: a landing that grows the tests past their ceiling is refused at the door; one inside it lands beside it"

# dl_counts <check output> -> `<tests> <ceiling>` from the check's test-size line; nothing when it has none.
dl_counts() { printf '%s\n' "$1" | sed -n 's/^.*test-size: \([0-9][0-9]*\)\/\([0-9][0-9]*\) .*$/\1 \2/p' | head -n 1; }
dl_lines() { awk -v n="$1" 'BEGIN { for (; n > 0; n -= 100) { s = ""; for (i = 0; i < n && i < 100; i++) s = s ":"; print s } }'; }
# dl_ratio_piece <root> <test characters> -> DL_PR the row T1's tree: a tests/big.test.sh of that many characters.
dl_ratio_piece() {
  DL_PR="$(door_piece "$1" T1)" || return 1
  mkdir -p "$DL_PR/tests" && dl_lines "$2" > "$DL_PR/tests/big.test.sh" || return 1
  dl_lines 10 >> "$DL_PR/payload/scripts/lib/said.sh"
  dl_commit "$DL_PR" "a test file and ten lines of code"
}

read -r DA DA_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/ratio-over")
EOF
dl_check "$DA" "$DA_H0" "$DA_H0" door-release
DA_COUNTS="$(dl_counts "$DOOR_OUT")"
DA_T="${DA_COUNTS% *}"; DA_C="${DA_COUNTS#* }"
echo "door fixture test characters at its accepted head: ${DA_T:-?} against the release's ${DA_C:-?}"
expect_regex "(ra0) precondition: the fixture's check reads the tests and their ceiling" '^[0-9]+ [0-9]+$' "$DA_COUNTS"
DA_ROOM=$(( ${DA_C:-0} - ${DA_T:-0} ))
expect_true "(ra0b) …and the head is at or under it: ${DA_ROOM} characters of room" [ "$DA_ROOM" -ge 0 ]
dl_ratio_piece "$DA" "$(( DA_ROOM + 2000 ))"
: > "$DOOR_SEEN"
door_land "$DA" "$DL_PR"
DA_OUT="$DOOR_OUT"
expect_eq "(ra1) a piece adding more test characters than its room is refused (exit 2); the working branch does not move" \
  "2 $DA_H0" "$DOOR_RC $(dl_head "$DA")"
expect_contains "(ra1b) …check-failed, by the declared check" "REFUSED reason=check-failed why=release-check rc=1 branch=wt/T1" "$DA_OUT"
expect_contains "(ra1c) …with the test-size line naming the tests and the ceiling" \
  "test-size: $(( DA_C + 2000 ))/$DA_C · over 2000 — the landing grows it past the release at " "$DA_OUT"
expect_eq "(ra1d) …nothing is published: the working head has no tests/big.test.sh and the record no published line" \
  "gone 0" "$(git -C "$DA" cat-file -e "$(dl_head "$DA"):tests/big.test.sh" 2>/dev/null && echo here || echo gone) $(dl_record "$DA" | /usr/bin/grep -c 'ev=published|row=T1|')"
expect_eq "(ra1e) …and the check that refused is the judge's copy in a landing tree, run once" "1 1" "$(dl_seen_judge "$DA")"

read -r DK DK_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/ratio-under")
EOF
dl_ratio_piece "$DK" "$DA_ROOM"
door_land "$DK" "$DL_PR"
expect_eq "(ra2) CONTROL the piece with the room's test characters lands by hand (exit 0)" "0" "$DOOR_RC"
expect_contains "(ra2b) CONTROL …LANDED onto the working branch" "LANDED branch=wt/T1 onto=wave/x" "$DOOR_OUT"

section "§RATIO-2: a landing that cuts test characters is admitted, and the tests' size prints"

read -r DC DC_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/ratio-cut")
EOF
mkdir -p "$DC/tests" && dl_lines "$(( DA_ROOM + 2000 ))" > "$DC/tests/big.test.sh" && dl_commit "$DC" "tests past the ceiling"
DC_H1="$(dl_head "$DC")"
dl_check "$DC" "$DC_H0" "$DC_H1" door-release
expect_eq "(rb0) precondition: the accepted head is over the ceiling, the declared check refusing it (exit 1)" "1" "$DOOR_RC"
expect_contains "(rb0b) …with the test-size line" "test-size: $(( DA_C + 2000 ))/$DA_C · over 2000" "$DOOR_OUT"
DL_PC="$(door_piece "$DC" T1)" && git -C "$DL_PC" rm -q tests/big.test.sh && dl_commit "$DL_PC" "cut the tests"
door_land "$DC" "$DL_PC"
DC_OUT="$DOOR_OUT"; DC_H2="$(dl_head "$DC")"
expect_eq "(rb1) the piece that cuts the test characters under the ceiling lands by hand (exit 0) and moves the working branch" \
  "0 yes" "$DOOR_RC $([ "$DC_H2" != "$DC_H1" ] && echo yes)"
expect_contains "(rb1b) …LANDED onto the working branch" "LANDED branch=wt/T1 onto=wave/x" "$DC_OUT"
dl_check "$DC" "$DC_H0" "$DC_H2" door-release
expect_contains "(rb2) the declared check at the landed head prints the tests' size, the fixture's own again" "test-size: $DA_T/$DA_C" "$DOOR_OUT"

section "§PAIR-SIZE: a head whose version pair disagrees, or whose executable text is over the ceiling, is refused by the check"

read -r DP DP_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/pair-size")
EOF
jq '.version = "0.0.1"' "$DP/payload/.claude-plugin/plugin.json" > "$DP/pj.new" && mv "$DP/pj.new" "$DP/payload/.claude-plugin/plugin.json" \
  && dl_commit "$DP" "plugin.json alone changes its version"
dl_check "$DP" "$DP_H0" "$(dl_head "$DP")" door-release
expect_eq "(ps1) a head whose plugin.json version alone differs is refused (exit 1)" "1" "$DOOR_RC"
expect_contains "(ps1b) …naming both versions" "version mismatch — CHANGELOG.md says " "$DOOR_OUT"
expect_contains "(ps1c) …and the plugin's" "plugin.json says 0.0.1" "$DOOR_OUT"
git -C "$DP" reset -q --hard "$DP_H0" && dl_lines 2000 >> "$DP/payload/scripts/lib/said.sh" && dl_commit "$DP" "two thousand characters of code"
dl_check "$DP" "$DP_H0" "$(dl_head "$DP")" door-release
expect_eq "(ps2) a head adding two thousand executable characters is refused (exit 1)" "1" "$DOOR_RC"
expect_regex "(ps2b) …with the executable size line" 'release-check: size: executable [0-9]+/[0-9]+ · over ' "$DOOR_OUT"

section "§DIRTIED: a release check that dirties the tree it is handed, planted at the release base, is refused check-dirtied"

# The check runs as the release base holds it, so the dirtying copy is committed on the working branch and the plan's
# base-sha moved onto it. It writes one line into the checkout it is handed (BIONIC_CHECK_TREE) and passes.
# fails-when: the door lands the piece; the door refuses it on anything but check-dirtied; the verb's run at the head
# says no check-dirtied; with the door's dirtied arm cut out the piece is still refused (the row would pin nothing).
dl_dirty_base() {  # <root> -> the dirtying check committed on the working branch, and the plan's base-sha moved onto it
  local c="$1/tests/lib/release-check.sh"
  _door_inside "$1" || return 1
  { sed -n 1,2p "$c"; cat <<'DIRTY'
printf 'dirt\n' >> "$BIONIC_CHECK_TREE/CHANGELOG.md"
exit 0
DIRTY
  } > "$c.new" && mv "$c.new" "$c" && dl_commit "$1" "the check writes into the tree it is handed" && dl_judge_at "$1"
}
dl_dirty_piece() {  # <root> -> DL_PD: the row T1's tree, one library line committed
  DL_PD="$(door_piece "$1" T1)" || return 1
  printf 'door_dirtied() { :; }\n' >> "$DL_PD/payload/scripts/lib/said.sh"
  dl_commit "$DL_PD" "a library change under the dirtying check"
}
read -r DX DX_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/dirtied")
EOF
dl_dirty_base "$DX"; DX_H1="$(dl_head "$DX")"
expect_eq "(d0) precondition: the dirtying copy is at the working head, and the plan's base-sha names that head" \
  "1 $DX_H1" "$(git -C "$DX" show "$DX_H1:tests/lib/release-check.sh" 2>/dev/null | /usr/bin/grep -c 'BIONIC_CHECK_TREE/CHANGELOG.md') $(sed -n 's/^base-sha: //p' "$DX/$DOOR_PLAN_REL")"
dl_dirty_piece "$DX"
: > "$DOOR_SEEN"
door_land "$DX" "$DL_PD"
DX_OUT="$DOOR_OUT"
expect_eq "(d1) the door: land --by-hand is refused (exit 2) and the working branch does not move" "2 $DX_H1" \
  "$DOOR_RC $(dl_head "$DX")"
expect_contains "(d1b) …check-dirtied, by the declared check" "REFUSED reason=check-dirtied why=release-check" "$DX_OUT"
expect_contains "(d1c) …naming the piece's file it changed" "piece_paths=CHANGELOG.md" "$DX_OUT"
expect_contains "(d1d) …and the judge, the release base" "judged-by=${DX_H1:0:12}" "$DX_OUT"
expect_eq "(d2) the plant lands nowhere: the record holds T1's ready line and no published one" "1 0" \
  "$(dl_record "$DX" | /usr/bin/grep -c '^run/v1|ev=ready|row=T1|') $(dl_record "$DX" | /usr/bin/grep -c '^run/v1|ev=published|row=T1|')"
expect_eq "(d3) the check ran once, the judge's copy in a landing tree" "1 1" "$(dl_seen_judge "$DX")"

read -r DY DY_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/dirtied-mutant")
EOF
dl_dirty_base "$DY"; DY_H1="$(dl_head "$DY")"
dl_dirty_piece "$DY"
door_run "$DY" env 'DOOR_MUTANT=s|if \[ -n "$left" \]; then|if false; then|' bash "$DL_DRIVER" "$DL_LIBDIR" "$DL_PD" "door fixture"
expect_eq "(dm) MUTANT the door's dirtied arm cut out: the plant is not refused check-dirtied, and the branch moves" \
  "0 yes" "$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -c 'reason=check-dirtied') $([ "$(dl_head "$DY")" != "$DY_H1" ] && echo yes)"
[ "$(dl_head "$DY")" != "$DY_H1" ] || printf '      the mutant said: %s\n' "$DOOR_OUT"

_door_inside "$DX" && printf 'past the base\n' > "$DX/notes.txt" && dl_commit "$DX" "a commit past the release base"
DX_H2="$(dl_head "$DX")"
door_run "$DX" bash "$DOOR_POKER" release-check
DX_LOG="$(cat "$DX/.bionic/docs/record/wave-x/release-check-$DX_H2.log" 2>/dev/null)"
expect_eq "(d4) the verb: release-check at the working head is refused (exit 1)" "1" "$DOOR_RC"
expect_contains "(d4b) …check-dirtied, naming the checkout it changed" \
  "REFUSED — check-dirtied: the declared release-check (bash tests/lib/release-check.sh" "$DOOR_OUT"
expect_contains "(d4c) …its log says what the check left" "check-dirtied: the check left tracked files changed in $DX" "$DX_LOG"
expect_contains "(d4d) …and a failing check fact is written at that head" "head=$DX_H2" \
  "$(bash -c '. "$1/proof.sh" && proof_lines "$2"' _ "$DL_LIBDIR" "$DX/$DOOR_PLAN_REL" | /usr/bin/grep '^proved: kind=check ' | /usr/bin/grep 'result=fail')"
_door_inside "$DX" && git -C "$DX" checkout -q -- CHANGELOG.md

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
mkdir -p "$DG/tests" "$DG/tools" && dl_lines "$(( DA_ROOM + 500 ))" > "$DG/tests/big.test.sh" && dl_lines 300 > "$DG/tools/w.sh" \
  && dl_commit "$DG" "tests 500 over the release's count, a workshop 300 over its none"
dl_check "$DG" "$DG_H0" "$(dl_head "$DG")" door-release
expect_eq "(k4) with no growth stated the head is refused (exit 1)" "1" "$DOOR_RC"
expect_contains "(k4b) …the tests over the release's count" "test-size: $(( DA_C + 500 ))/$DA_C · over 500" "$DOOR_OUT"
expect_contains "(k4c) …and the workshop over its none" "tools-size: 300/0 · over 300" "$DOOR_OUT"
sed -i.orig 's/| a library change |/| a library change · tests-adds: 700 · tests-removes: 200 · tools-adds: 300 |/' "$DG/$DOOR_PLAN_REL" \
  && rm -f "$DG/$DOOR_PLAN_REL.orig" && seal_fixture "$DG/$DOOR_PLAN_REL"
dl_check "$DG" "$DG_H0" "$(dl_head "$DG")" door-release
expect_contains "(k5) with the approved plan stating the nets, the tests are held at the release's count plus 500" \
  "test-size: $(( DA_C + 500 ))/$(( DA_C + 500 )) · room 0" "$DOOR_OUT"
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
dl_n() { dl_record "$1" | /usr/bin/grep -c "^run/v1|ev=$2" || :; }   # <root> <line head> -> its lines
dl_lib() { local r="$1"; shift; door_run "$r" bash -c '. "$1/loader.sh" && bionic_need "$2" "$3" && "${@:3}"' _ "$DL_LIBDIR" "$@"; }
awk '{ print } /^release: / { print "overrun-tests: 3000" }' "$DO_P" > "$DO_P.n" && mv "$DO_P.n" "$DO_P" && seal_fixture "$DO_P"
DO_H0="$(dl_head "$DO")"
dl_ratio_piece "$DO" "$(( DA_ROOM + 4000 ))"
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
dl_lines "$(( DA_ROOM + 2000 ))" > "$DL_PR/tests/big.test.sh" && dl_commit "$DL_PR" "tests cut inside the rule"
door_land "$DO" "$DL_PR"
expect_eq "(ov1) 2000 over, inside the rule: lands, one overrun line numbering it, no ask more" \
  "0|1|1|1" "$DOOR_RC|$(dl_n "$DO" overrun)|$(dl_n "$DO" 'overrun|budget=tests|n=2000|amount=0|row=T1|')|$(dl_n "$DO" 'ask|key=budget:tests|sent=')"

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

section "§BUDGET-CLOSE: a row's budget asks close when the row lands or is dropped, and no other ask with them"

# §BEFORE planted a clock for the landing line's world; these landings run on the wall clock.
unset BIONIC_NOW_FILE
dl_ask() { dl_n "$1" "ask|key=budget:tests|$2"; }   # <root> <rest of the line> -> the tests budget's ask lines like it
expect_eq "(o4) the row's landing closes budget:tests, which names it: one opening, and one close by its landing" "1|1" \
  "$(dl_ask "$DO" 'sent=')|$(dl_ask "$DO" 'reply=landed T1|')"
door_run "$DO" bash "$DOOR_POKER" release-approval --preview
expect_absent "(o4b) …and the release card lists no budget aside (o4a read it there while open)" "tests 4000/0 at the landing of T1" "$DOOR_OUT"

# dl_budget_world <name> -> DB, a copy whose tests' rule is 3000 and whose T1, 4000 over, was refused: its ask open.
dl_budget_world() {
  DB="$(door_copy "$DW" "$WORLD_ROOT/$1")" && DB="${DB%% *}" || return 1
  awk '{ print } /^release: / { print "overrun-tests: 3000" }' "$DB/$DOOR_PLAN_REL" > "$DB/plan.n" \
    && mv "$DB/plan.n" "$DB/$DOOR_PLAN_REL" && seal_fixture "$DB/$DOOR_PLAN_REL" || return 1
  dl_ratio_piece "$DB" "$(( DA_ROOM + 4000 ))" && door_land "$DB" "$DL_PR"
}
# dl_lib <root> <lib file> <function> [args] -> DOOR_OUT, DOOR_RC: one library function run in the root.

dl_budget_world budget-mutant; DBM="$DB"
expect_eq "(o4m0) the mutant's world: refused, T1's ask open" "2|1" "$DOOR_RC|$(dl_ask "$DBM" 'sent=')"
dl_lines "$(( DA_ROOM + 2000 ))" > "$DL_PR/tests/big.test.sh" && dl_commit "$DL_PR" "tests cut inside the rule"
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

finish
