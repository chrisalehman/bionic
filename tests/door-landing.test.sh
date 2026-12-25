#!/bin/bash
# tests/door-landing.test.sh — a landing pushed through the real hand door of a repository that carries the declared
# release check's whole closure, judged by that repository's own copy of the check (tests/lib/door.sh). The suite is three
# parts of near cost: §LAND and §RERENDER are tests/door-landing-2.test.sh, §RENDER to §BUDGET-CLOSE are
# tests/door-landing-3.test.sh, and the fixture and the helpers every part calls are tests/door-landing.prelude.sh.
#
#   §JUDGE   the judge is the release base, the plan's `base-sha:` in a fixture with no tag. The target moves past it
#            with a copy of the check that marks its runs, and a piece rewrites the check to exit 0 and plants a listed
#            name. The door refuses the piece and the release-check verb refuses the person's merge of it: each run is
#            the judge's copy in a landing tree, never the target's or the head's, and each names the judge. With the
#            runner pointed at the head, the piece publishes; both call one runner, which alone runs the declared release check.
#   §OWN-READING, §OLD-LIMIT with `release-limits:` declared, the verb reads the head with its own copy and holds it to the
#            last release's limits, by that release's copy; a landing is judged by the last release's copy alone.
#   §DECLARED the check's files are `release-check-files:`: a piece changing a declared file the check never loads
#            lands, and its line and the release approval name the file; a piece changing an undeclared file
#            lands named by neither. Of the closure's functions only the intersection is named in the tree.
#   §COPY-4  a check declared by the main checkout's absolute path, no checkout holding the branch: a piece that
#            rewrites the check lands, and every run of the check is the judge's copy in a landing tree, the absolute
#            word read inside it.
#   §INFO    the target's committed check carries a bug and a piece fixes it: the piece lands by hand, its run the
#            judge's copy, its landing names the judge and the check file it changes, and the release
#            approval names that file.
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
#            A piece whose tree was changed before the check ran is refused the same way, named as changed after it was
#            queued and not blamed on the check.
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

# dl_cover_copy <dir> -> DV, a copy whose T2 is the release row (a doc row at step 7).
dl_cover_copy() {
  read -r DV DV_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/$1")
EOF
  sed -i.orig 's/^| T2 | 4 | doc |/| T2 | 7 | doc |/' "$DV/$DOOR_PLAN_REL" && rm -f "$DV/$DOOR_PLAN_REL.orig" && seal_fixture "$DV/$DOOR_PLAN_REL"
}

section "§JUDGE: the verb and the door judge with the release base's copy, never the target's or the head's"

# The fixture has no tag, so its release base is the plan's `base-sha:`: that commit's check is the judge, and the
# target's copy marks its runs `copy=target` to be told apart.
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

DL_RUN_FILES="hooks/poker/proof.sh hooks/poker/line.sh payload/scripts/lib/line.sh payload/scripts/lib/worktree.sh"
# dl_execs <file>... -> `<function> <n>` per function that reads `release-check` and execs a command's words n times. An
# exec elsewhere runs another setting's command, such as the landing command's.
dl_execs() {
  ( cd "$BIONIC_SCRIPTS_DIR" && awk '/^ *#/ { next }
      /^ *[a-z_0-9]+\(\) *[{(]/ { fn = $1; sub(/\(.*/, "", fn) }
      /release-check/ { r[fn] = 1 }
      /exec "?\$[@A-Za-z_]/ { n[fn]++ }
      END { for (f in n) if (f in r) print f, n[f] }' "$@" | LC_ALL=C sort )
}
# shellcheck disable=SC2086  # the list splits on blanks
expect_eq "(c7) one function execs the declared release check, the runner, once" "worktree_check_run 1" "$(dl_execs $DL_RUN_FILES)"
printf 'dl_second() {\n  cmd="$(config_value "$1" release-check)"\n  ( exec $cmd ) </dev/null\n}\n' > "$WORLD_ROOT/second.sh"
expect_eq "(c7b) MUTANT a second function that execs it, spelled another way, is named beside the runner" "dl_second 1|worktree_check_run 1" \
  "$(dl_execs $DL_RUN_FILES "$WORLD_ROOT/second.sh" | paste -sd'|' -)"
for DL_F in hooks/poker/proof.sh payload/scripts/lib/worktree.sh; do
  expect_true "(c7c) $DL_F calls the runner" /usr/bin/grep -q 'worktree_check_run ' "$BIONIC_SCRIPTS_DIR/$DL_F"
done

section "§OWN-READING: with release-limits: declared the release is read by the head's own check, a landing by the last release's"

# dl_split <tree> <reading> <limit> -> its check made a stand-in: the lines of notes.txt held to <limit>, then, unless it is
# asked for its limits, a reading that exits <reading>.
dl_split() {
  local c="$1/tests/lib/release-check.sh"
  _door_inside "$1" && { sed -n 1,2p "$DW/tests/lib/release-check.sh"; printf '%s\n' 'n=$(($(git show "$BIONIC_CHECK_HEAD:notes.txt" | wc -l)))' \
    "echo notes \$n/$3; [ \$n -le $3 ] || exit 1; [ \"\$2\" != --limits ] || exit 0; echo reading $2; exit $2"; } > "$c.new" && mv "$c.new" "$c"
}
# dl_verb -> the release-check verb over DO: DO_SAID, its exit, then its log's head, judges and lines of the stand-in.
dl_verb() {
  door_run "$DO" bash "$DOOR_POKER" release-check
  DO_SAID="$DOOR_RC $(ls -t "$DO"/.bionic/docs/record/wave-x/release-check-*.log | head -n 1 | xargs cat \
    | sed -nE 's/^head=[^ ]+ //p; /^(judged-by=|notes |reading )/p' | paste -sd'|' -)"
}
read -r DO DO_B <<EOF
$(door_copy "$DW" "$WORLD_ROOT/own")
EOF
DO_CK="bash tests/lib/release-check.sh $DL_LIST"; echo "release-limits: $DO_CK --limits" >> "$DO/.bionic/config.yaml"
echo 1 > "$DO/notes.txt" && dl_split "$DO" 1 3 && dl_commit "$DO" "a wrong reading" && dl_judge_at "$DO"; DO_B="$(dl_head "$DO")"
DL_PO="$(door_piece "$DO" T1)" && dl_split "$DL_PO" 0 3 && dl_commit "$DL_PO" "the reading mended"
: > "$DOOR_SEEN"; door_land "$DO" "$DL_PO"
expect_eq "(ow1) the landing of the mend is refused (exit 2) by one run, the last release's copy, on its reading; nothing moves" \
  "2 $DO_B 1 1 1" "$DOOR_RC $(dl_head "$DO") $(dl_seen_judge "$DO") $(/usr/bin/grep -cx 'reading 1' <<< "$DOOR_OUT")"
git -C "$DO" merge --no-ff -q -m "by hand" wt/T1 >/dev/null 2>&1; dl_verb
expect_eq "(ow2) the release passes (exit 0): the last release's copy for its limits, then the head's own whole" \
  "0 rc=0|judged-by=$DO_B (base-sha $DO_B) rc=0|judged-by=$(dl_head "$DO") (the head's own copy) rc=0|notes 1/3|notes 1/3|reading 0" "$DO_SAID"
dl_split "$DO" 4 3 && dl_commit "$DO" "a reading the head refuses"; dl_verb
expect_contains "(ow3) a reading the head's own copy refuses is refused, though the limits hold" \
  "REFUSED — the declared release-check ($DO_CK), judged-by=$(dl_head "$DO" | cut -c1-12), exited 4 over " "$DOOR_OUT"

section "§OLD-LIMIT: a head that raises its own limit is refused at the last release's value"

seq 5 > "$DO/notes.txt" && dl_split "$DO" 0 9 && dl_commit "$DO" "the limit raised, and passed"; dl_verb
expect_eq "(ol1) its own copy passes it, and the last release's refuses the release" \
  "1 rc=1|judged-by=$DO_B (base-sha $DO_B) rc=1|judged-by=$(dl_head "$DO") (the head's own copy) rc=0|notes 5/3|notes 5/9|reading 0" "$DO_SAID"
expect_contains "(ol2) …naming the limits and whose they are" \
  "REFUSED — the declared release-limits ($DO_CK --limits), judged-by=${DO_B:0:12}, exited 1 over " "$DOOR_OUT"

section "§DECLARED: the check's files are the declared list; a landing names the ones it changes, and no other"

# The fixture declares `release-check-files:` as bionic does: session.sh is declared by a glob and loaded by no file
# of the check; doctor.sh lies outside every glob.
# dl_declared <dir> <path> -> DQ, DQ_H0, and after landing T1 with one line added to <path>: DQ_OUT, DQ_LINE (the
# judged-by fields) and DQ_CARD (what the release approval prints).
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
expect_eq "(d3) …and the release approval names it as a file of the check the release changes" \
  "check: payload/scripts/lib/session.sh" \
  "$(printf '%s\n' "$DQ_CARD" | /usr/bin/grep '^check: ')"

dl_declared undeclared payload/scripts/doctor.sh
expect_contains "(d4) CONTROL a piece that changes a file no glob declares lands by hand" \
  "LANDED branch=wt/T1 onto=wave/x" "$DQ_OUT"
expect_eq "(d4b) CONTROL …its line names the judge alone" "judged-by=$(dl_release "$DQ" | cut -c1-12)" "$DQ_LINE"
expect_contains "(d4c) CONTROL …the release approval prints its facts" "regression: " "$DQ_CARD"
expect_absent "(d4d) CONTROL …and names no file of the check" $'\ncheck: ' "$DQ_CARD"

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

section "§INFO: a landing that changes the check lands; its line and the release approval name what it changes"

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
DN_CARD="$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep '^check: ')"
expect_nonempty "(n4-0) the release approval has its check line" "$DN_CARD"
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

# dl_cover_world <dir> -> DV as dl_cover_copy makes it, with T1 landed ahead of T2; DV_T1_OUT is what T1's landing printed.
dl_cover_world() {
  dl_cover_copy "$1"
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
# The cover reads the commits past the last review and the check facts at them; no landing is needed for either.
dl_cover_copy cover-range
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

# The fixture's counts are the prelude's, read by the check's own count; ra1c holds the check's test-size line to them.
expect_regex "(ra0) precondition: the fixture's tests and their ceiling are counted" '^[0-9]+ [0-9]+$' "$DL_T $DL_C"
expect_true "(ra0b) …and the head is at or under it: ${DL_ROOM} characters of room" [ "$DL_ROOM" -ge 0 ]
read -r DA DA_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/ratio-over")
EOF
dl_ratio_piece "$DA" "$(( DL_ROOM + 2000 ))"
: > "$DOOR_SEEN"
door_land "$DA" "$DL_PR"
DA_OUT="$DOOR_OUT"
expect_eq "(ra1) a piece adding more test characters than its room is refused (exit 2); the working branch does not move" \
  "2 $DA_H0" "$DOOR_RC $(dl_head "$DA")"
expect_contains "(ra1b) …check-failed, by the declared check" "REFUSED reason=check-failed why=release-check rc=1 branch=wt/T1" "$DA_OUT"
expect_contains "(ra1c) …with the test-size line naming the tests and the ceiling" \
  "test-size: $(( DL_C + 2000 ))/$DL_C · over 2000 — the landing grows it past the release at " "$DA_OUT"
expect_eq "(ra1d) …nothing is published: the working head has no tests/big.test.sh and the record no published line" \
  "gone 0" "$(git -C "$DA" cat-file -e "$(dl_head "$DA"):tests/big.test.sh" 2>/dev/null && echo here || echo gone) $(dl_record "$DA" | /usr/bin/grep -c 'ev=published|row=T1|')"
expect_eq "(ra1e) …and the check that refused is the judge's copy in a landing tree, run once" "1 1" "$(dl_seen_judge "$DA")"

read -r DK DK_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/ratio-under")
EOF
dl_ratio_piece "$DK" "$DL_ROOM"
door_land "$DK" "$DL_PR"
expect_eq "(ra2) CONTROL the piece with the room's test characters lands by hand (exit 0)" "0" "$DOOR_RC"
expect_contains "(ra2b) CONTROL …LANDED onto the working branch" "LANDED branch=wt/T1 onto=wave/x" "$DOOR_OUT"

section "§RATIO-2: a landing that cuts test characters is admitted, and the tests' size prints"

read -r DC DC_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/ratio-cut")
EOF
mkdir -p "$DC/tests" && dl_lines "$(( DL_ROOM + 2000 ))" > "$DC/tests/big.test.sh" && dl_commit "$DC" "tests past the ceiling"
DC_H1="$(dl_head "$DC")"
# The check's refusal of a head over the ceiling is §RATIO's ra1; here the count says the accepted head is such a head.
expect_eq "(rb0) precondition: the accepted head's tests are 2000 over the release's" "$(( DL_C + 2000 ))" "$(dl_count "$DC" "$DC_H1")"
DL_PC="$(door_piece "$DC" T1)" && git -C "$DL_PC" rm -q tests/big.test.sh && dl_commit "$DL_PC" "cut the tests"
door_land "$DC" "$DL_PC"
DC_OUT="$DOOR_OUT"; DC_H2="$(dl_head "$DC")"
expect_eq "(rb1) the piece that cuts the test characters under the ceiling lands by hand (exit 0) and moves the working branch" \
  "0 yes" "$DOOR_RC $([ "$DC_H2" != "$DC_H1" ] && echo yes)"
expect_contains "(rb1b) …LANDED onto the working branch" "LANDED branch=wt/T1 onto=wave/x" "$DC_OUT"
dl_check "$DC" "$DC_H0" "$DC_H2" door-release
expect_contains "(rb2) the declared check at the landed head prints the tests' size, the fixture's own again" "test-size: $DL_T/$DL_C" "$DOOR_OUT"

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
git -C "$DP" reset -q --hard "$DP_H0" && dl_lines 2000 >> "$DP/payload/scripts/lib/english.sh" && dl_commit "$DP" "two thousand characters of code"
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
  printf 'door_dirtied() { :; }\n' >> "$DL_PD/payload/scripts/lib/english.sh"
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
expect_contains "(d1e) …saying the declared check changed the piece's checkout" "changed the piece's checkout" "$DX_OUT"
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

# A writer that edits its tree while the piece is queued: the tree is changed before the check runs, and a check that
# changes nothing is not blamed for it.
read -r DQ DQ_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/dirtied-queued")
EOF
dl_dirty_piece "$DQ"
door_run "$DQ" env 'DOOR_MUTANT=s|worktree_check_run |printf queued >> "$wt_abs/queued.txt"; worktree_check_run |' bash "$DL_DRIVER" "$DL_LIBDIR" "$DL_PD" "door fixture"
DQ_OUT="$DOOR_OUT"
expect_contains "(dq1) a tree changed before the check is refused check-dirtied, naming its path" "piece_paths=queued.txt" "$DQ_OUT"
expect_contains "(dq2) …saying the piece's checkout changed after it was queued" "changed after it was queued" "$DQ_OUT"
expect_eq "(dq2b) …and not blaming the declared check, as (d1e) does where the check wrote" "0" "$(printf '%s\n' "$DQ_OUT" | /usr/bin/grep -c "changed the piece's checkout")"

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

finish
