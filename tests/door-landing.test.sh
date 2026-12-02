#!/bin/bash
# tests/door-landing.test.sh — a landing pushed through the real hand door of a repository that carries the declared
# release check's whole closure, judged by that repository's own copy of the check (tests/lib/door.sh).
#
#   §LAND    a library row and then the release row land by hand. The release row carries the CHANGELOG entry
#            whose landing numbers `release-note` rendered and plugin.json at the version, so it is the carrier
#            the check must exempt: the landing publishes, the second run of the check passes and the plan row is
#            written, both runs are the judge's copy in a landing tree, and the release-check verb at the landed head says the
#            numbers agree. The same landings under a copy whose carrier test quits at its match (`grep -qxF`)
#            leave the plan unwritten and the verb red; with a CHANGELOG that fits a pipe's buffer the same mutant
#            passes, so the size of the real file is what these rows exercise.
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
#   §RERENDER a fix row lands by hand past the landed release row: the line commits the refreshed landing numbers
#            on the working branch as its own commit, so the release check at the new head passes and the block
#            equals what `release-note` renders for the head and instant it names. With the renderer refusing
#            the plan, the landing is refused in the renderer's words and the branch does not move. While the
#            release row is open, a landing leaves CHANGELOG.md as it was.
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
#   §BEFORE  a row queued by `ready` past the release, in the landing line's model world: a check that refuses returns
#            it check-failed with no verdict in the log, the check run once on the numbers commit; one that passes
#            lands it on the commit the check judged, run once. With the carrier's judgment skipped, the suite
#            runs first.
#
# Every repository is a real `git init` with real commits; the door is the tree under test's spawn-worktree.sh and
# session-poker.sh with every variable that names the tree under test unset. Mutants are seds on a COPY of the
# fixture or over one function in a driver's own process; tracked files are never written. With no fixture built the
# suite stops before its first section, which finish fails. Each sentinel read that expects nothing sits beside a read
# of the same file that expects a line; each mutant row first proves the mutant ran.
#
# pins: tests/lib/door.sh tests/lib/release-check.sh tests/lib/name-scan.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0
DL_LOADED=0
# shellcheck source=/dev/null
. "$(dirname "$0")/lib/door.sh" && DL_LOADED=1
[ -n "${WORLD_ROOT:-}" ] || . "$(dirname "$0")/lib/world.sh"

setup_section "the door fixture, built once"

DW=""; DW_HEAD=""
DL_T0="$(date +%s)"
if [ "$DL_LOADED" = 1 ]; then read -r DW DW_HEAD <<EOF
$(door_get)
EOF
fi
DL_BUILD=$(( $(date +%s) - DL_T0 ))
echo "door_get: built in ${DL_BUILD} s at ${DW:-<nothing>}"
if [ "$DL_LOADED" != 1 ] || [ -z "$DW" ] || [ ! -d "$DW/.git" ]; then
  finish
fi

dl_record() { cat "$1/.bionic/docs/record/wave-x/run.log" 2>/dev/null; }   # <root> -> the run's log, which holds its landings
dl_head() { git -C "$1" rev-parse --verify -q refs/heads/wave/x; }   # <root>
dl_plan_line() { /usr/bin/grep -E "^\\| $2 \\|" "$1/$DOOR_PLAN_REL" 2>/dev/null; }   # <root> <row> -> its Tasks row
dl_commit() { _door_inside "$1" && git -C "$1" add -A >/dev/null 2>&1 && git -C "$1" commit --quiet -m "$2"; }   # <tree> <message>
# dl_lib_row <root> [in-place] -> the library row T1 landed by hand; in place, it upper-cases the first comment line
# holding no digit, so no size grows and the lint finds no citation.
dl_lib_row() {
  local p t0="$SECONDS" f
  p="$(door_piece "$1" T1)" || return 1
  f="$p/payload/scripts/lib/said.sh"
  if [ "${2:-}" = in-place ]; then
    LC_ALL=C awk '!d && NR > 1 && /^#.*[a-z]/ && !/[0-9]/ { $0 = toupper($0); d = 1 } 1' "$f" > "$f.new" \
      && mv "$f.new" "$f" || return 1
  else
    printf 'door_landed() { :; }\n' >> "$f"
  fi
  dl_commit "$p" "a library change" && door_land "$1" "$p"
  echo "door: T1 landed by hand in $((SECONDS - t0)) s (rc ${DOOR_RC})"
}
# dl_release_row <root> -> DL_P2 the release row's tree, landed by hand, the sentinel emptied first.
dl_release_row() {
  DL_P2="$(door_piece "$1" T2)" && door_release "$1" "$DL_P2" >/dev/null || return 1
  DL_P2_HEAD="$(git -C "$DL_P2" rev-parse HEAD)"
  : > "$DOOR_SEEN"
  local t0="$SECONDS"
  door_land "$1" "$DL_P2"
  echo "door: T2 landed by hand in $((SECONDS - t0)) s (rc ${DOOR_RC})"
}
# dl_mutant <root> — the carrier test planted back as a reader that quits at its match, committed as the head.
# dl_check <root> <base> <head> [<release>] -> DOOR_OUT, DOOR_RC: the declared check run as the verb runs it; the verb's own run
# folds the whole changelog and costs a minute, so the mutant and the control read the check alone.
dl_check() {
  door_run "$1" env BIONIC_CHECK_BASE="$2" BIONIC_CHECK_HEAD="$3" BIONIC_CHECK_RELEASE="${4:-}" BIONIC_CHECK_TREE="$1" bash tests/lib/release-check.sh "$DL_LIST"
}
dl_mutant() {
  _door_inside "$1" || return 1
  sed -i.orig 's|/usr/bin/grep -xF -- "\$2" >/dev/null|/usr/bin/grep -qxF -- "$2"|' "$1/tests/lib/release-check.sh" \
    && rm -f "$1/tests/lib/release-check.sh.orig" && dl_commit "$1" "the carrier test quits at its match"
}

dl_judge_at() {
  local p="$1/$DOOR_PLAN_REL"
  _door_inside "$1" && sed -i.orig "s/^base-sha: .*/base-sha: $(dl_head "$1")/" "$p" && rm -f "$p.orig" && seal_fixture "$p"
}
dl_release() { git -C "$1" rev-parse door-release; }   # <root> -> the world's release, the judge its plan names
# dl_seen_judge <root> -> `<runs> <judged>`: the sentinel's lines, and of them the runs made in a landing tree by the
# copy that tree holds, unmarked.
dl_seen_judge() {
  door_seen | awk -v r="$1/.bionic/tmp/landing/" '
    { n++ }
    index($0, "pwd=" r) == 1 { t = substr($0, 5); sub(/ .*$/, "", t)
      if (t ~ /\/[0-9]+$/ && $0 == "pwd=" t " script=" t "/tests/lib/release-check.sh") k++ }
    END { print n + 0, k + 0 }'
}

section "§LAND: the release row lands by hand with the real changelog, and the check passes at the landed head"

DL_DECL="$(sed -n 's/^release-check: //p' "$DW/.bionic/config.yaml" 2>/dev/null)"
DL_LIST="${DL_DECL##* }"

read -r DL DL_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/land")
EOF
dl_lib_row "$DL"
expect_eq "(l0) precondition: the library row T1 lands by hand first, so the record holds a landing" "0" "$DOOR_RC"
DL_H1="$(dl_head "$DL")"
dl_release_row "$DL"
DL_OUT="$DOOR_OUT"; DL_RC="$DOOR_RC"; DL_H2="$(dl_head "$DL")"
expect_eq "(l1) land --by-hand of the release row exits 0" "0" "$DL_RC"
expect_contains "(l1b) …LANDED onto the working branch" "LANDED branch=wt/T2 onto=wave/x" "$DL_OUT"
expect_eq "(l2) the working branch moved to a merge of the release row's head onto the head before it" \
  "$DL_H1 $DL_P2_HEAD" "$(git -C "$DL" rev-parse "$DL_H2^1" "$DL_H2^2" 2>/dev/null | tr '\n' ' ' | sed 's/ $//')"
expect_contains "(l3) the record holds the release row's published landing, by hand" \
  "run/v1|ev=published|row=T2|commit=$DL_H2|kind=hand|" "$(dl_record "$DL")"
dl_judged() { dl_record "$1" | /usr/bin/grep "^run/v1|ev=published|row=$2|.*|kind=hand|" | tail -1 | tr '|' '\n' | /usr/bin/grep -E '^(judged-by|changed-here)=' | paste -sd' ' -; }   # <root> <row>
expect_regex "(l4) the T2 row stands in the plan" "^\\| T2 \\| " "$(dl_plan_line "$DL" T2)"
expect_absent "(l4a) …untouched by its landing" "landed" "$(dl_plan_line "$DL" T2)"
expect_absent "(l4b) …and the door printed no unwritten plan" "PLAN-UNWRITTEN" "$DL_OUT"
expect_eq "(l4c) each hand landing's event names the judge, and the library row's the file of the check it changes" \
  "judged-by=$(dl_release "$DL" | cut -c1-12)|judged-by=$(dl_release "$DL" | cut -c1-12) changed-here=payload/scripts/lib/said.sh" "$(dl_judged "$DL" T2)|$(dl_judged "$DL" T1)"
DL_SEEN="$(door_seen)"
expect_eq "(l5) the check ran once, before the fast-forward" "1" \
  "$(printf '%s\n' "$DL_SEEN" | /usr/bin/grep -c '^pwd=')"
expect_eq "(l5b) …the judge's copy, in a landing tree" "1 1" "$(dl_seen_judge "$DL")"
door_run "$DL" bash "$DOOR_POKER" release-check
expect_eq "(l6) session-poker.sh release-check at the landed head exits 0" "0" "$DOOR_RC"
DL_LOG="$DL/.bionic/docs/record/wave-x/release-check-$DL_H2.log"
expect_contains "(l7) …its log is the landed head's, with rc 0" "head=$DL_H2 rc=0" "$(cat "$DL_LOG" 2>/dev/null)"
expect_contains "(l7b) …and the landing numbers agree with the report" \
  "landing-numbers: $DOOR_VERSION agrees with the landing report at ${DL_H1:0:12}" "$(cat "$DL_LOG" 2>/dev/null)"
expect_contains "(l7c) …and the name scan is clean over the release range" "hits=0" "$(cat "$DL_LOG" 2>/dev/null)"
expect_eq "(l7d) …the verb's run is the judge's copy too" "2 2" "$(dl_seen_judge "$DL")"

# The carrier test planted back as `grep -qxF`: on the real changelog the reader quits far past a pipe's buffer, the
# writer dies of SIGPIPE, and pipefail makes the test false.
read -r DM DM_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/mutant")
EOF
dl_mutant "$DM" && dl_judge_at "$DM"
expect_eq "(lm0) MUTANT precondition: the committed check's carrier test is the quitting reader" "1" \
  "$(git -C "$DM" show HEAD:tests/lib/release-check.sh | /usr/bin/grep -c 'grep -qxF -- "\$2"$')"
dl_lib_row "$DM" in-place
DM_H1="$(dl_head "$DM")"
dl_release_row "$DM"
DM_OUT="$DOOR_OUT"; DM_H2="$(dl_head "$DM")"
expect_eq "(lm1) MUTANT the mutant ran: the plan's base is the mutant, and its one run is its copy in a landing tree" \
  "$(git -C "$DM" rev-parse "$DM_H1^1" 2>/dev/null) 1 1" "$(sed -n 's/^base-sha: //p' "$DM/$DOOR_PLAN_REL") $(dl_seen_judge "$DM")"
dl_check "$DM" "$DM_H0" "$DM_H2"
expect_eq "(lm3) MUTANT the declared check at the landed head is red" "1" "$DOOR_RC"
expect_contains "(lm3b) MUTANT …naming the carrier" "T2 landed after them at ${DM_H2:0:12}" "$DOOR_OUT"

read -r DS DS_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/small")
EOF
dl_mutant "$DS"
awk '/^## [0-9]/ { n++ } n < 2 && NR <= 40 { print }' "$DS/CHANGELOG.md" > "$DS/CHANGELOG.small" \
  && mv "$DS/CHANGELOG.small" "$DS/CHANGELOG.md" && dl_commit "$DS" "a changelog of a few lines" && dl_judge_at "$DS"
DS_SIZE="$(git -C "$DS" cat-file -s HEAD:CHANGELOG.md 2>/dev/null || echo 0)"
expect_true "(ls0) CONTROL precondition: the small changelog fits a pipe's buffer (${DS_SIZE} bytes)" \
  [ "$DS_SIZE" -gt 0 -a "$DS_SIZE" -lt 65536 ]
dl_lib_row "$DS" in-place
dl_release_row "$DS"
expect_contains "(ls1) CONTROL the same mutant passes the carrier when the changelog is small: T2 lands by hand" \
  "judged-by=" "$(dl_judged "$DS" T2)"
dl_check "$DS" "$DS_H0" "$(dl_head "$DS")"
expect_eq "(ls2) CONTROL …and the declared check at the landed head is green, so the red above is the file's size" "0" \
  "$DOOR_RC"
expect_contains "(ls2b) CONTROL …its numbers agreeing" "landing-numbers: $DOOR_VERSION agrees" "$DOOR_OUT"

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
# the current tree, whose drainer is this driver again, <lib dir> drain <plan>. DOOR_MUTANT, when set, is a sed over
# DOOR_MUTANT_FN (by default _wt_release_check) in each; a sed that changes nothing exits 98, so a mutant row never
# stands on the real function.
. "$1/worktree.sh" && . "$1/session.sh" && . "$1/line.sh" || exit 99
if [ -n "${DOOR_MUTANT:-}" ]; then
  fn="${DOOR_MUTANT_FN:-_wt_release_check}"
  m="$(declare -f "$fn" | sed "$DOOR_MUTANT")"
  [ "$m" != "$(declare -f "$fn")" ] || exit 98
  eval "$m"
fi
me="bash $(printf '%q' "$0") $(printf '%q' "$1") drain"
case "$2" in
  drain) line_drain "$3" "$me $(printf '%q' "$3")" ;;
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


section "§RERENDER: a row landing past the landed release has its release numbers rendered and committed by the line"

# dl_rr_world <dir> -> DR, DR_H0: a copy whose T2 is the release row and whose plan gains the fix row T3; with
# RR_RELEASE=1, T1 and T2 land by hand first (DR_T1_RC, DR_T2_RC, DR_H2).
dl_rr_world() {
  read -r DR DR_H0 <<EOF2
$(door_copy "$DW" "$WORLD_ROOT/$1")
EOF2
  awk '{ sub(/^\| T2 \| 4 \| doc \|/, "| T2 | 7 | doc |"); print }
    /^\| T2 \| 7 \| doc \|/ { print "| T3 | 4 | build | a fix after the release | — | 10 | REQ-1 | fix.sh | — |" }' "$DR/$DOOR_PLAN_REL" > "$DR/$DOOR_PLAN_REL.new" \
    && mv "$DR/$DOOR_PLAN_REL.new" "$DR/$DOOR_PLAN_REL" && RUN_LOG="$DR/.bionic/docs/record/wave-x/run.log" bash -c '. "$1/log.sh" && log_append dispatch row=T3 name=dw-T3' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" && seal_fixture "$DR/$DOOR_PLAN_REL"
  DR_T1_RC=-; DR_T2_RC=-; DR_H2="$DR_H0"
  [ "${RR_RELEASE:-0}" = 1 ] || return 0
  dl_lib_row "$DR"; DR_T1_RC="$DOOR_RC"
  dl_release_row "$DR"; DR_T2_RC="$DOOR_RC"; DR_H2="$(dl_head "$DR")"
}
# dl_fix_row <root> -> DL_P3, the fix row T3's tree, one code file, landed by hand.
dl_fix_row() {
  DL_P3="$(door_piece "$1" T3)" || return 1
  printf 'door_fixed() { :; }\n' > "$DL_P3/fix.sh" && dl_commit "$DL_P3" "the fix after the release" || return 1
  DL_P3_HEAD="$(git -C "$DL_P3" rev-parse HEAD)"
  door_land "$1" "$DL_P3"
}
# dl_numbers <root> <rev> -> the `### The landing numbers` entry part of CHANGELOG.md at <rev>, up to the next heading.
dl_numbers() {
  git -C "$1" show "$2:CHANGELOG.md" 2>/dev/null | awk -v v="## $DOOR_VERSION " '
    /^## / { inb = (index($0, v) == 1); inp = 0 }
    inb && /^### / { t = $0; sub(/[[:space:]]+$/, "", t); inp = (t == "### The landing numbers") }
    inb && inp'
}
dl_published() { dl_record "$1" | /usr/bin/grep -F "run/v1|ev=published|row=$2|"; }   # <root> <row>

RR_RELEASE=1 dl_rr_world rerender
expect_eq "(rr0) precondition: T2 is the release row and the plan holds T3; T1 and the release row landed by hand" \
  "1 1 0 0" "$(/usr/bin/grep -c '^| T2 | 7 | doc |' "$DR/$DOOR_PLAN_REL") $(/usr/bin/grep -c '^| T3 | 4 | build |' "$DR/$DOOR_PLAN_REL") $DR_T1_RC $DR_T2_RC"
DR_OLD="$(dl_numbers "$DR" "$DR_H2")"
expect_contains "(rr0b) precondition: the release head carries numbers rendered at the head before it" \
  "\`landing-report --rows\` at $(git -C "$DR" rev-parse "$DR_H2^1") on " "$DR_OLD"
dl_fix_row "$DR"
DR_OUT="$DOOR_OUT"; DR_RC="$DOOR_RC"; DR_H3="$(dl_head "$DR")"
DR_C3="$(git -C "$DR" rev-parse --verify -q "$DR_H3^1" 2>/dev/null)"
expect_eq "(rr1) the fix row lands by hand past the release (exit 0)" "0" "$DR_RC"
expect_contains "(rr1b) …onto the working branch" "LANDED branch=wt/T3 onto=wave/x" "$DR_OUT"
expect_eq "(rr1c) the head is one commit on the published candidate, the merge of the fix onto the release head" \
  "$DR_H2 $DL_P3_HEAD" "$(git -C "$DR" rev-parse "$DR_C3^1" "$DR_C3^2" 2>/dev/null | tr '\n' ' ' | sed 's/ $//')"
DR_PUB="$(dl_published "$DR" T3)"
expect_contains "(rr1d) the record publishes the candidate" "run/v1|ev=published|row=T3|commit=$DR_C3|kind=hand|" "$DR_PUB"
expect_contains "(rr1e) …and names the numbers commit the line made" "|numbers=$DR_H3|" "$DR_PUB"
dl_check "$DR" "$DR_H0" "$DR_H3"
expect_eq "(rr2) the declared release check at the new head exits 0" "0" "$DOOR_RC"
expect_contains "(rr2b) …its numbers agree with the report at the published candidate" \
  "landing-numbers: $DOOR_VERSION agrees with the landing report at ${DR_C3:0:12}" "$DOOR_OUT"
expect_absent "(rr2c) …and no row landed after them" "landed after them" "$DOOR_OUT"
expect_contains "(rr2d) the landing names the judge that held it" "judged-by=" "$(dl_judged "$DR" T3)"
expect_absent "(rr2e) …and the door printed no unwritten plan" "PLAN-UNWRITTEN" "$DR_OUT"
DR_NEW="$(dl_numbers "$DR" "$DR_H3")"
DR_ON="$(printf '%s\n' "$DR_NEW" | sed -n 's/^`landing-report --rows` at [0-9a-f]* on \([0-9TZ:-]*\):$/\1/p')"
expect_contains "(rr3) the block at the working head names the published candidate" \
  "\`landing-report --rows\` at $DR_C3 on $DR_ON:" "$DR_NEW"
door_run "$DR" bash "$DOOR_POKER" release-note --at "$DR_C3" --on "${DR_ON:-none}" "$DR/$DOOR_PLAN_REL"
expect_eq "(rr3b) …and equals what release-note renders for that head and instant" "$DOOR_OUT" "$DR_NEW"
expect_ne "(rr3c) …which is not the block the release carried" "$DR_OLD" "$DR_NEW"
expect_eq "(rr4) the commit that wrote it is the line one: its author is the checkout's own, and its message says the line made it" \
  "door <door@example.invalid>|line: release numbers T3" "$(git -C "$DR" log -1 --format='%an <%ae>|%s' "$DR_H3")"
expect_eq "(rr4b) …and it changes CHANGELOG.md alone" "CHANGELOG.md" \
  "$(git -C "$DR" diff-tree --no-commit-id --name-only -r "$DR_H3")"
expect_eq "(rr4c) of the commits the landing brought, the line one is the only one to touch CHANGELOG.md" \
  "line: release numbers T3" "$(git -C "$DR" log --format=%s "$DR_H2..$DR_H3" -- CHANGELOG.md)"
expect_eq "(rr4d) …the piece wrote none of it" "" "$(git -C "$DR" log --format=%s "$DR_H2..$DL_P3_HEAD" -- CHANGELOG.md)"

RR_RELEASE=1 dl_rr_world rerender-fail
mv "$DR/$DOOR_PLAN_REL" "${DR}/${DOOR_PLAN_REL%.plan.md}.real.md" \
  && ln -s "$(basename "${DOOR_PLAN_REL%.plan.md}").real.md" "$DR/$DOOR_PLAN_REL" && seal_fixture "$DR/$DOOR_PLAN_REL"
expect_eq "(rr5) precondition: T1 and the release row landed, and the bound plan is now a link" "0 0 yes" \
  "$DR_T1_RC $DR_T2_RC $([ -L "$DR/$DOOR_PLAN_REL" ] && [ -f "$DR/$DOOR_PLAN_REL" ] && echo yes)"
dl_fix_row "$DR"
expect_eq "(rr5b) the fix row past the release is refused (exit 2) and the working branch does not move" "2 $DR_H2" \
  "$DOOR_RC $(dl_head "$DR")"
expect_contains "(rr5c) …in the words of the renderer" "no plan file at" "$DOOR_OUT"
expect_contains "(rr5d) …named as the numbers refusal" "REFUSED reason=numbers-unrendered row=T3" "$DOOR_OUT"
expect_contains "(rr5e) the log holds the fix row ready" "run/v1|ev=ready|row=T3|" "$(dl_record "$DR")"
expect_eq "(rr5f) …and never published" "" "$(dl_published "$DR" T3)"

dl_rr_world rerender-open
dl_fix_row "$DR"
DR_H3="$(dl_head "$DR")"
expect_eq "(rr6) with the release row open, the fix row lands by hand (exit 0) as the merge of its head" "0 $DL_P3_HEAD" \
  "$DOOR_RC $(git -C "$DR" rev-parse "$DR_H3^2" 2>/dev/null)"
DR_B0="$(git -C "$DR" rev-parse "$DR_H0:CHANGELOG.md" 2>/dev/null)"
expect_true "(rr6b) CHANGELOG.md is read at the head before the landing" [ -n "$DR_B0" ]
expect_eq "(rr6c) …and the head after it carries the same file" "$DR_B0" "$(git -C "$DR" rev-parse "$DR_H3:CHANGELOG.md" 2>/dev/null)"
DR_PUB="$(dl_published "$DR" T3)"
expect_contains "(rr6d) the record publishes the landing at the head" "run/v1|ev=published|row=T3|commit=$DR_H3|" "$DR_PUB"
expect_absent "(rr6e) …with no numbers commit" "numbers=" "$DR_PUB"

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
dl_check "$DR" "$DR_H0" "$DR_H1"
expect_contains "(rn0) CONTROL the pages as rendered pass" "render: every generated page at $DR_H1 matches" "$DOOR_OUT"
_door_inside "$DR" && printf 'a line by hand\n' >> "$DR/agents/researcher.md" && dl_commit "$DR" "a page edited by hand"
DR_H2="$(dl_head "$DR")"
dl_check "$DR" "$DR_H0" "$DR_H2"
expect_eq "(rn1) one edited by hand is refused, named" "1 1" \
  "$DOOR_RC $(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -cxF "release-check: a generated page differs from its render at $DR_H2: agents/researcher.md")"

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

DQ="$WORLD_ROOT/kinds-count"; mkdir -p "$DQ/tests" "$DQ/tools" "$DQ/payload" && git -C "$DQ" init -q \
  && git -C "$DQ" config user.name k && git -C "$DQ" config user.email k@example.invalid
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
    "published|row=T9|commit=$DE_J|kind=hand|by=t|why=w" 3Z >> "$DE/.bionic/docs/record/wave-x/run.log"; seal_fixture "$p" "$DE/.bionic/docs/record/wave-x/run.log"
  ll_launch "$DE" T1 a.test.sh
}
dl_early() {  # <root> [<env>…] -> DE_OUT, DE_RC: T1's ready through the driver and the line's carry of it
  DE_OUT="$(cd "$1/.worktrees/T1" && carry_call "$1/.bionic/docs/record/wave-x/line/drain.log" 1200 env "${@:2}" bash "$DL_DRIVER" "$DL_LIBDIR" ready)"; DE_RC=$?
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
  "$(/usr/bin/grep -c "^run/v1|ev=verdict|row=T1|commit=$DP_C|suite=a.test.sh|result=green|" "$DP/.bionic/docs/record/wave-x/run.log")"
expect_eq "(b5) the check ran once, and the working branch is the commit it judged" "1 $DP_K" \
  "$(printf '%s\n' "$DP_K" | /usr/bin/grep -c .) $(dl_head "$DP")"
expect_eq "(b5b) …the numbers commit on the published candidate, named on the publish" "$DP_C|$DP_K" \
  "$(git -C "$DP" rev-parse "$DP_K^1" 2>/dev/null)|$(dl_pub_field "$DP" numbers)"

dl_early_world 1; DM="$DE"
dl_early "$DM" DOOR_MUTANT_FN=_line_judge 'DOOR_MUTANT=s#_LINE_JUDGED="";#_LINE_JUDGED=""; [ "${FUNCNAME[1]}" != _line_carry ] || return 0;#'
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
