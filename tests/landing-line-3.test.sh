#!/bin/bash
# tests/landing-line-3.test.sh — the landing line, part 3 of 3; part 1 is tests/landing-line-1.test.sh.
# Usage: bash tests/landing-line-3.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/landing-line.prelude.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"

section "§PAIR: two publishes never interleave (AC-3.8); a verdict stands by its files (AC-24.4, AC-24.2)"
# fails-when: the publish reads only whether the merge conflicts (PA-m); the first-in-line call is kept (PA-NOTFIRST); a
# verdict is carried to a candidate built again, or a test file runs for it (PA-APART, PA-SHARED).
ll_pair_world() {
  local r h k1 k2
  r="$(ll_world)" || return 1; h="$(ll_head "$r")"
  ll_ready "$r" T1 "$(ll_carrier)" >/dev/null; ll_ready "$r" T2 "$(ll_carrier)" >/dev/null
  k1="$(ll_cand "$r" T1 "$h")"; ll_green "$r" T1 "$k1"
  k2="$(ll_cand "$r" T2 "$h")"; ll_green "$r" T2 "$k2"
  printf '%s' "$r"
}
# ll_planted <root> -> 0 when <root> is a repository this suite planted under WORLD_ROOT; else 1, said. A helper that
# runs git in or writes under a root asks it first: an empty root is the directory the suite runs in, the real tree.
ll_planted() {
  case "$1" in "$WORLD_ROOT"/?*) [ -d "$1/.git" ] && return 0 ;; esac
  printf 'landing-line-3: %s is no planted world, so nothing is done there\n' "${1:-an empty root}" >&2; return 1
}
pa_parents() { ll_planted "$1" || return 1; git -C "$1" rev-parse "$2^1" "$2^2" 2>/dev/null | tr '\n' ' ' | sed 's/ $//'; }   # <root> <commit>
pa_verdict() { ll_ev "$1" verdict | grep -F "|row=$2|commit=$3|" | tail -1; }   # <root> <row> <commit>
# A publisher that notes every claim it makes on the publish lock: a second note means the first claim was refused and the
# publisher is waiting its turn.
LL_PUB_LOOK="$WORLD_ROOT/pub-look.sh"
cat > "$LL_PUB_LOOK" <<'PUB'
#!/bin/bash
# <line.sh> <plan> <row> <looks file>: one publisher in a process of its own.
. "$1" || exit 99
LOOKS="$4"
eval "$(declare -f _slots_take_one | sed '1s/_slots_take_one/_slots_take_one_real/')"
_slots_take_one() { case "$2" in *publish.lock) echo look >> "$LOOKS" ;; esac; _slots_take_one_real "$@"; }
line_publish "$2" "$3"
PUB
ll_pub_look_bg() {  # <root> <row> <out> <looks file>
  ( cd "$1" && bash "$LL_PUB_LOOK" "$LINE" "$(ll_plan "$1")" "$2" "$4" > "$3" 2>&1; echo $? > "$3.rc" ) &
}
RP="$(ll_pair_world)"; KP1="$(line_state "$(ll_plan "$RP")" | awk -F'\t' '$1 == "T1" { print $6 }')"
TP2="$(git -C "$RP/.worktrees/T2" rev-parse HEAD)"
PAUSE="$WORLD_ROOT/pause-p1"; mkdir -p "$PAUSE"
export BIONIC_LINE_PAUSE_BEFORE_PUBLISH="$PAUSE"
ll_pub_bg "$RP" T1 "$WORLD_ROOT/p1-T1.out" >/dev/null
expect_true "(p1) T1 reaches the seam" ll_wait_file "$PAUSE/T1.at-publish"
ll_pub_look_bg "$RP" T2 "$WORLD_ROOT/p1-T2.out" "$PAUSE/T2.looks"
expect_true "(p1-pre) T2 has been refused the publish lock once and tries again" ll_wait_lines "$PAUSE/T2.looks" 2 600
expect_false "(p1) T2 does not reach the seam while T1 holds the lock" test -e "$PAUSE/T2.at-publish"
touch "$PAUSE/T1.go" "$PAUSE/T2.go"
ll_wait_file "$WORLD_ROOT/p1-T1.out.rc" 300; ll_wait_file "$WORLD_ROOT/p1-T2.out.rc" 300
expect_eq "(p1) both exit 0" "0 0" "$(cat "$WORLD_ROOT/p1-T1.out.rc") $(cat "$WORLD_ROOT/p1-T2.out.rc")"
expect_eq "(p1) the branch is T2 built again on T1's candidate" "$KP1 $TP2" "$(pa_parents "$RP" "$(ll_head "$RP")")"
expect_eq "(p1) published in order: T1, then T2" "T1 T2" \
  "$(ll_ev "$RP" published | sed 's/.*|row=\([^|]*\)|.*/\1/' | tr '\n' ' ' | sed 's/ $//')"
unset BIONIC_LINE_PAUSE_BEFORE_PUBLISH

RA="$(ll_pair_world)"; KA2="$(ll_last_cand "$RA" T2)"; TA2="$(git -C "$RA/.worktrees/T2" rev-parse HEAD)"
ll_pub "$RA" T1; RCA1=$LL_RC; KA1="$(ll_head "$RA")"
ll_pub "$RA" T2; KA2N="$(ll_last_cand "$RA" T2)"
expect_eq "(PA-APART) T2, sharing no file with T1, publishes at once after it, on T1's candidate" \
  "0 0 $KA2N $KA1 $TA2" "$RCA1 $LL_RC $(ll_head "$RA") $(pa_parents "$RA" "$KA2N")"
expect_eq "(PA-APART) …and no verdict is written at the new candidate, beside the planted green on its first" "|green" \
  "$(pa_verdict "$RA" T2 "$KA2N")|$(ll_field "$(pa_verdict "$RA" T2 "$KA2")" result)"

RN="$(ll_world)"; HN="$(ll_head "$RN")"
ll_ready "$RN" T1 "$(ll_carrier)" >/dev/null; ll_ready "$RN" T2 "$(ll_carrier)" >/dev/null
KN="$(ll_cand "$RN" T2 "$HN")"; ll_green "$RN" T2 "$KN"
expect_eq "(PA-NOTFIRST-pre) T1 is open ahead of T2, with no candidate" "T1 -" \
  "$(line_state "$(ll_plan "$RN")" | awk -F'\t' '$1 == "T1" { print $1, $6 }')"
ll_pub "$RN" T2
expect_eq "(PA-NOTFIRST) T2, green on the head, publishes alone ahead of the open T1" \
  "0 $KN" "$LL_RC $(ll_head "$RN")"

# T1 and T2 change two ends of each file named (shared.txt by default); T2's b.test.sh notes each commit it runs at.
pa_shared_world() {  # <name> [<b's result: green|red>] [<paths both rows change>] -> root
  local r t f
  r="$(ll_world)" || return 1
  for f in ${3:-shared.txt}; do
    case "$f" in */*) mkdir -p "$r/${f%/*}" || return 1 ;; esac
    printf 'first\nsecond\nthird\nfourth\nlast\n' > "$r/$f" && git -C "$r" add "$f" || return 1
  done
  git -C "$r" commit -qm "the files both rows change" || return 1
  for t in T1 T2; do git -C "$r/.worktrees/$t" reset -q --hard wave/x || return 1; done
  for f in ${3:-shared.txt}; do
    printf 'first, by T1\nsecond\nthird\nfourth\nlast\n' > "$r/.worktrees/T1/$f"
    printf 'first\nsecond\nthird\nfourth\nlast, by T2\n' > "$r/.worktrees/T2/$f"
  done
  git -C "$r/.worktrees/T1" commit -qam "T1: the first lines" && git -C "$r/.worktrees/T2" commit -qam "T2: the last lines" || return 1
  ll_commit_suite "$r" T2 b "$(ll_block_body "$1" b "${2:-green}")" || return 1
  mkdir -p "$WORLD_ROOT/sig" && : > "$WORLD_ROOT/sig/$1.go"
  ll_ready "$r" T1 - >/dev/null; ll_ready "$r" T2 - b.test.sh >/dev/null
  printf '%s' "$r"
}
RS="$(pa_shared_world pa-shared)"; HS="$(ll_head "$RS")"; TS2="$(git -C "$RS/.worktrees/T2" rev-parse HEAD)"
KS1="$(ll_cand "$RS" T1 "$HS")"; ll_green "$RS" T1 "$KS1"
KS2="$(ll_cand "$RS" T2 "$HS")"; ll_green "$RS" T2 "$KS2" b.test.sh
ll_pub "$RS" T1; RCS1=$LL_RC
ll_pub "$RS" T2
expect_eq "(PA-SHARED) T1 publishes; T2, changing the same file, is told to rebuild (rc 3) and the branch stays at T1's" \
  "0 3 $KS1" "$RCS1 $LL_RC $(ll_head "$RS")"
expect_contains "(PA-SHARED) …naming the file both change" "REBUILD T2 — shared.txt changed on the head since its check" "$LL_OUT"
NS0="$(ll_lines "$WORLD_ROOT/sig/pa-shared.runs")"
LL_OUT="$( ll_carrier_env && cd "$RS" && bash "$SPAWN" check "$(ll_plan "$RS")" T2 2>&1 )"; LL_RC=$?
KS2N="$(ll_last_cand "$RS" T2)"
expect_eq "(PA-SHARED) its check builds T2 again on T1's candidate and publishes it" \
  "0 $KS2N $KS1 $TS2" "$LL_RC $(ll_head "$RS") $(pa_parents "$RS" "$KS2N")"
expect_eq "(PA-SHARED) …and no test file ran for it: its suite's runs are as they were, no verdict at the new candidate, the first's planted green read" \
  "$NS0||green" "$(ll_lines "$WORLD_ROOT/sig/pa-shared.runs")|$(pa_verdict "$RS" T2 "$KS2N")|$(ll_field "$(pa_verdict "$RS" T2 "$KS2")" result)"

# A candidate after a row's first names why it was built. A candidate line written before the cause existed
# carries none and is read as before: the check above folded one, built on it and published.
# fails-when: the check drops the publish's words, so its rebuild names no cause (PA-CAUSE-shared, PA-CAUSE-said); the
# check's own build names none for the writer's new commit or a first (PA-CAUSE-ready, PA-CAUSE-first).
pa_cand_line() { ll_ev "$1" candidate | awk -F'|' -v r="row=$2" -v c="commit=$3" '$3 == r && index($0, "|" c "|")' | tail -1; }
pa_cause() { printf '%s %s' "$(ll_field "$1" cause)" "$(ll_field "$1" "$2")"; }   # <candidate line> <paths|suite>
PCS="$(pa_cand_line "$RS" T2 "$KS2N")"
expect_true "(PA-CAUSE-pre) T2's new candidate line is read from the log" test -n "$PCS"
expect_eq "(PA-CAUSE-shared) …and names the path T1's landing shares with it" "shared shared.txt" "$(pa_cause "$PCS" paths)"
expect_eq "(PA-CAUSE-old) T2's first candidate line, written with no cause, still has none" "" \
  "$(ll_field "$(pa_cand_line "$RS" T2 "$KS2")" cause)"
expect_contains "(PA-CAUSE-said) the check's own words carry the publish's REBUILD line" \
  "REBUILD T2 — shared.txt changed on the head since its check; cause=shared paths=shared.txt" "$LL_OUT"

RR="$(pa_shared_world pa-again)"; HR="$(ll_head "$RR")"
KR2="$(ll_cand "$RR" T2 "$HR")"; ll_green "$RR" T2 "$KR2" b.test.sh
printf 'again\n' > "$RR/.worktrees/T2/again.txt"
git -C "$RR/.worktrees/T2" add again.txt && git -C "$RR/.worktrees/T2" commit -qm "T2: once more"
ll_ready "$RR" T2 - b.test.sh >/dev/null; TR2="$(git -C "$RR/.worktrees/T2" rev-parse HEAD)"
LL_OUT="$( ll_carrier_env && cd "$RR" && bash "$SPAWN" check "$(ll_plan "$RR")" T2 2>&1 )"; LL_RC=$?
KR2N="$(ll_last_cand "$RR" T2)"
expect_eq "(PA-CAUSE-ready) T2's check builds its new commit and publishes it, the candidate naming the writer's ready" \
  "0 $KR2N $TR2 ready" \
  "$LL_RC $(ll_head "$RR") $(git -C "$RR" rev-parse "$KR2N^2") $(ll_field "$(pa_cand_line "$RR" T2 "$KR2N")" cause)"
LL_OUT="$( ll_carrier_env && cd "$RR" && bash "$SPAWN" check "$(ll_plan "$RR")" T1 2>&1 )"; LL_RC=$?
KR1="$(ll_last_cand "$RR" T1)"
expect_eq "(PA-CAUSE-first) T1's check, with no candidate, builds its first on T2's landing and names it first" \
  "0 $KR1 $KR2N first" "$LL_RC $(ll_head "$RR") $(ll_field "$(pa_cand_line "$RR" T1 "$KR1")" base) $(ll_field "$(pa_cand_line "$RR" T1 "$KR1")" cause)"

RSM="$(pa_shared_world pa-mutant)"; HSM="$(ll_head "$RSM")"
KSM1="$(ll_cand "$RSM" T1 "$HSM")"; ll_green "$RSM" T1 "$KSM1"
KSM2="$(ll_cand "$RSM" T2 "$HSM")"; ll_green "$RSM" T2 "$KSM2" b.test.sh
ll_pub "$RSM" T1
printf '%s\n' '. "$1" || exit 99' '_line_stands() { return 0; }' 'line_publish "$2" "$3"' > "$WORLD_ROOT/pub-apart.sh"
LL_OUT="$( cd "$RSM" && bash "$WORLD_ROOT/pub-apart.sh" "$LINE" "$(ll_plan "$RSM")" T2 2>&1 )"; LL_RC=$?
expect_eq "(PA-m) MUTANT the files never compared: T2 publishes at once (rc 0, where PA-SHARED reads 3), the branch past T1's (the case can fail)" \
  "0 moved" "$LL_RC $([ "$(ll_head "$RSM")" != "$(git -C "$RSM" rev-parse "$KSM1")" ] && echo moved)"

ll_p4() {
  local r="$1" pause="$2"
  export BIONIC_LINE_PAUSE_BEFORE_PUBLISH="$pause"
  ll_pub_bg "$r" T1 "$3-a.out" >/dev/null
  ll_wait_file "$pause/T1.at-publish"
  rm -f "$pause/T1.at-publish"
  ll_pub_bg "$r" T1 "$3-b.out" >/dev/null
  # The second publisher's mark at the seam: with the lock taken it never comes, and the wait is a second.
  LL_P4_SEAM=no; ! ll_wait_file "$pause/T1.at-publish" "${4:-10}" || LL_P4_SEAM=yes
  touch "$pause/T1.go"; ll_wait_file "$3-a.out.rc" 300; ll_wait_file "$3-b.out.rc" 300
  unset BIONIC_LINE_PAUSE_BEFORE_PUBLISH
}
RP4="$(ll_pair_world)"; mkdir -p "$WORLD_ROOT/pause-p4"
ll_p4 "$RP4" "$WORLD_ROOT/pause-p4" "$WORLD_ROOT/p4"
expect_eq "(p4) the second publisher of a row already published is told to rebuild" "0 3" \
  "$(cat "$WORLD_ROOT/p4-a.out.rc") $(cat "$WORLD_ROOT/p4-b.out.rc")"
RP5="$(ll_pair_world)"; mkdir -p "$WORLD_ROOT/pause-p5"
export LL_MUTANT='/_line_lock_take /d'
ll_p4 "$RP5" "$WORLD_ROOT/pause-p5" "$WORLD_ROOT/p5" 3000
unset LL_MUTANT
# Neither mutant publisher is released until both stand at the seam, so the second has passed every check before the
# first publishes, however slow the machine; their fast-forwards then race on the index lock and either may be refused.
expect_eq "(p5m) precondition: with the lock skipped, the second publisher reaches the seam while the first is held there" \
  "yes" "$LL_P4_SEAM"
expect_ne "(p5m) MUTANT lock skipped: the second publisher of the row is not told to rebuild (the row can fail)" "3" \
  "$(cat "$WORLD_ROOT/p5-b.out.rc" 2>/dev/null)"

RH="$(ll_world)"; HH="$(ll_head "$RH")"
ll_ready "$RH" T1 "$(ll_carrier)" >/dev/null
KH1="$(ll_cand "$RH" T1 "$HH")"; ll_green "$RH" T1 "$KH1"
PAUSEH="$WORLD_ROOT/pause-h"; mkdir -p "$PAUSEH"
export BIONIC_LINE_PAUSE_BEFORE_PUBLISH="$PAUSEH"
ll_pub_bg "$RH" T1 "$WORLD_ROOT/h-T1.out" >/dev/null
ll_wait_file "$PAUSEH/T1.at-publish"
( cd "$RH" && CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$SPAWN" land "$RH/.worktrees/T2" --by-hand --reason 'pair' \
    > "$WORLD_ROOT/h-T2.out" 2>&1; echo $? > "$WORLD_ROOT/h-T2.out.rc" ) &
expect_true "(h1-pre) the hand landing built its candidate, the step before its publish" wait_ticks 600 0.1 ll_has_cand "$RH" T2
expect_false "(h1) the hand landing does not reach the seam while T1 holds the lock" test -e "$PAUSEH/T2.at-publish"
touch "$PAUSEH/T1.go" "$PAUSEH/T2.go"
ll_wait_file "$WORLD_ROOT/h-T1.out.rc" 300; ll_wait_file "$WORLD_ROOT/h-T2.out.rc" 600
unset BIONIC_LINE_PAUSE_BEFORE_PUBLISH
expect_eq "(h1) both exit 0" "0 0" "$(cat "$WORLD_ROOT/h-T1.out.rc" 2>/dev/null) $(cat "$WORLD_ROOT/h-T2.out.rc" 2>/dev/null)"
expect_eq "(h1) published in order: T1 by the queue, then T2 by hand" "T1:queue T2:hand" \
  "$(ll_ev "$RH" published | sed 's/.*|row=\([^|]*\)|commit=[^|]*|kind=\([^|]*\)|.*/\1:\2/' | tr '\n' ' ' | sed 's/ $//')"
expect_true "(h1) the branch holds both rows' commits" git -C "$RH" merge-base --is-ancestor wt/T2 wave/x
expect_true "(h1) …T1's too" git -C "$RH" merge-base --is-ancestor "$KH1" wave/x
expect_eq "(h1-cause) the hand landing's first candidate names it first" "first" \
  "$(ll_field "$(ll_ev "$RH" candidate | awk -F'|' '$3 == "row=T2"' | head -1)" cause)"
RH2="$(ll_world)"; HH2="$(ll_head "$RH2")"; TH2="$(git -C "$RH2/.worktrees/T2" rev-parse HEAD)"
ll_ready "$RH2" T1 "$(ll_carrier)" >/dev/null; KH2="$(ll_cand "$RH2" T1 "$HH2")"; ll_green "$RH2" T1 "$KH2"
LL_OUT="$( cd "$RH2" && CLAUDE_CODE_SESSION_ID="$WORLD_SID" BIONIC_LINE_HAND_WAIT=5 bash "$SPAWN" land "$RH2/.worktrees/T2" \
  --by-hand --reason 'ahead' 2>&1 )"; LL_RC=$?
expect_eq "(PA-HAND) a hand landing publishes on the head while T1 stays open with its candidate" \
  "0 $HH2 $TH2" "$LL_RC $(pa_parents "$RH2" "$(ll_head "$RH2")")"

section "§REGISTRY: a move that shares only the test census shares nothing (AC-22.1, AC-22.2)"
# fails-when: the restart test counts the census as a shared path, so T2's rebuild names it shared (RG-carried); the
# census rule taken for more than the census, so a move that also shares shared.txt is not named shared (RG-shared); a
# test file runs for either (RG-ran, RG-shared).
rg_world() {  # <name> [<b's result>] [<paths both rows change beside the census>] -> root; T1 adds its own a.test.sh
  local r
  r="$(pa_shared_world "$1" "${2:-green}" "${3:+$3 }tests/CENSUS.md")" || return 1
  ll_commit_suite "$r" T1 a "$(ll_block_body "$1-a" a green)" || return 1
  ll_ready "$r" T1 - a.test.sh >/dev/null
  printf '%s' "$r"
}
rg_check() {  # <root> <name>: T2's suite run once in its tree, T1 published on green, then T2's check; LL_OUT, LL_RC, RG_*
  local h; h="$(ll_head "$1")"
  RG_K1="$(ll_cand "$1" T1 "$h")"; ll_green "$1" T1 "$RG_K1"
  RG_K2="$(ll_cand "$1" T2 "$h")"; ll_green "$1" T2 "$RG_K2" b.test.sh
  ( cd "$1/.worktrees/T2" && LL_SIG="$WORLD_ROOT/sig" bash tests/b.test.sh >/dev/null 2>&1 )
  ll_pub "$1" T1; RG_RC1=$LL_RC; RG_H="$h"
  RG_N0="$(ll_lines "$WORLD_ROOT/sig/$2.runs")"
  LL_OUT="$( ll_carrier_env && cd "$1" && bash "$SPAWN" check "$(ll_plan "$1")" T2 2>&1 )"; LL_RC=$?
}
RG="$(rg_world rg-census)"; TG2="$(git -C "$RG/.worktrees/T2" rev-parse HEAD)"
rg_check "$RG" rg-census; KG2N="$(ll_last_cand "$RG" T2)"
expect_eq "(RG-pre) T1 published; the move T2 meets is T1's census line and T1's own test" \
  "0 tests/CENSUS.md tests/a.test.sh" "$RG_RC1 $(git -C "$RG" diff --name-only "$RG_H" "$RG_K1" | tr '\n' ' ' | sed 's/ $//')"
expect_contains "(RG-pre) …and T2's change holds the census too" "tests/CENSUS.md" "$(git -C "$RG" diff --name-only "$RG_H" "$RG_K2")"
expect_eq "(RG-pre) T2's suite ran once before the move, in its own tree" "1 $TG2" \
  "$RG_N0 $(tail -1 "$WORLD_ROOT/sig/rg-census.runs" 2>/dev/null)"
expect_eq "(RG-carried) T2, sharing only the census with T1, publishes on T1's candidate" \
  "0 $KG2N $RG_K1 $TG2" "$LL_RC $(ll_head "$RG") $(pa_parents "$RG" "$KG2N")"
expect_eq "(RG-carried) …its candidate naming a moved head, no path shared" "moved " \
  "$(pa_cause "$(pa_cand_line "$RG" T2 "$KG2N")" paths)"
expect_eq "(RG-ran) …and its suite never ran again" "$RG_N0" "$(ll_lines "$WORLD_ROOT/sig/rg-census.runs")"

RGS="$(rg_world rg-shared green shared.txt)"
rg_check "$RGS" rg-shared; KGS2N="$(ll_last_cand "$RGS" T2)"
expect_eq "(RG-shared) T2, sharing shared.txt beside the census, is built again on T1's candidate and publishes" \
  "0 0 $KGS2N $RG_K1" "$RG_RC1 $LL_RC $(ll_head "$RGS") $(git -C "$RGS" rev-parse "$KGS2N^1")"
expect_eq "(RG-shared) …the cause names shared.txt alone, and its suite did not run again" \
  "$RG_N0 shared shared.txt" \
  "$(ll_lines "$WORLD_ROOT/sig/rg-shared.runs") $(pa_cause "$(pa_cand_line "$RGS" T2 "$KGS2N")" paths)"


section "§REPLAY-2-10: the 43 moves of the 2.10.0 run, under the restart test (AC-22.3)"
# fails-when: the registry list emptied or left unread, so the 17 moves that shared only the census restart (RP-m runs
# the table with the list emptied); the census rule taken for more than the census, so a move sharing another path
# keeps its results.
# The table, tests/fixtures/landing-moves-2.10.0.tsv, is one line per move the 2.10.0 run's landings met: a number, the
# paths the branch moved, the paths the landing's change touched, each list split by spaces. It was taken from that
# run's log and the candidates' commits. Each line's class is read here by plain intersection: nothing shared, only
# tests/CENSUS.md, or another path.
RP_TABLE="$REPO/tests/fixtures/landing-moves-2.10.0.tsv"
rp_replay() {  # -> `<class> <kept|restarted> <moves>` per pair, comma-joined
  local n m c k
  while IFS=$'\t' read -r n m c; do
    k="$(awk -v m=" $m " -v c="$c" 'BEGIN { k = "nothing"; n = split(c, p, " ")
      for (i = 1; i <= n; i++) if (index(m, " " p[i] " ")) k = (p[i] == "tests/CENSUS.md" && k != "other") ? "census" : "other"
      print k }')"
    if _line_shared "${m// /$'\n'}" "${c// /$'\n'}"; then echo "$k kept"; else echo "$k restarted"; fi
  done < "$RP_TABLE" | sort | uniq -c | awk '{ printf "%s%s %s %s", (NR > 1 ? ", " : ""), $2, $3, $1 } END { print "" }'
}
expect_eq "(RP-pre) the table holds 43 moves, each with its moved paths and its change's paths" "43 43" \
  "$(awk -F'\t' 'END { print NR, n + 0 } NF == 3 && $2 != "" && $3 != "" { n++ }' "$RP_TABLE")"
expect_eq "(RP) none of the 17 census-only moves restarts, nor the 3 that share nothing; each of the 23 others does" \
  "census kept 17, nothing kept 3, other restarted 23" "$(rp_replay)"
expect_eq "(RP-m) MUTANT the registry list emptied: the 17 census-only moves restart (the case can fail)" \
  "census restarted 17, nothing kept 3, other restarted 23" \
  "$(bionic_need units.sh units_rows && REGISTRY_FILES="" && rp_replay)"

section "§BUSY: never a publish under a live run in the checkout that holds the branch (AC-3.6)"
RB="$(ll_world)"; HB="$(ll_head "$RB")"
ll_ready "$RB" T1 "$(ll_carrier)" >/dev/null
KB="$(ll_cand "$RB" T1 "$HB")"; ll_green "$RB" T1 "$KB"
mkdir -p "$BIONIC_GATE_DIR/requests"
printf 'key=a.test.sh\nkind=work\nwho=%s:main\ntree=%s\nasked=1\nholder=%s\nadmitted=2\npromise=1:1:1\n' \
  "$WORLD_SID" "$RB" "$(ll_carrier)" > "$BIONIC_GATE_DIR/requests/41"
ll_pub "$RB" T1
expect_eq "(b1) an admitted, unended request in that checkout holds the publish (rc 4)" "4" "$LL_RC"
expect_match "(b1) …printing HELD and naming the run" "HELD T1 — *41*a.test.sh*" "$LL_OUT"
expect_eq "(b1) …and the branch did not move" "$HB" "$(ll_head "$RB")"
printf 'key=a.test.sh\nkind=work\nwho=%s:main\ntree=%s\nasked=1\nholder=%s\nadmitted=2\npromise=1:1:1\n' \
  "$WORLD_SID" "$RB/.worktrees/T2" "$(ll_carrier)" > "$BIONIC_GATE_DIR/requests/41"
expect_true "(b2-pre) a stand-in runner started in the checkout that holds the branch" ll_runner "$RB"
ll_pub "$RB" T1
expect_eq "(b2) an unadmitted suite process there holds the publish too (rc 4)" "4" "$LL_RC"
expect_match "(b2) …naming it" "HELD T1 — *pid=${LL_RUNNER_PID} cwd=${RB}*" "$LL_OUT"
expect_eq "(b2) …and the branch did not move" "$HB" "$(ll_head "$RB")"
kill "$LL_RUNNER_PID" 2>/dev/null; wait "$LL_RUNNER_PID" 2>/dev/null
expect_true "(b3-pre) a stand-in runner started in a row tree under the root" ll_runner "$RB/.worktrees/T2"
ll_pub "$RB" T1
expect_eq "(b3) a run in a row tree, and a request for a row tree, hold nothing: it publishes" "0:$KB" "$LL_RC:$(ll_head "$RB")"
kill "$LL_RUNNER_PID" 2>/dev/null; wait "$LL_RUNNER_PID" 2>/dev/null
rm -f "$BIONIC_GATE_DIR/requests/41"

section "§MOVED: no publish after a run that moved a real checkout (AC-3.9)"
RM="$(ll_world)"; HM="$(ll_head "$RM")"
ll_ready "$RM" T1 "$(ll_carrier)" >/dev/null
KM="$(ll_cand "$RM" T1 "$HM")"
LTM="$(landing_tree_take "$RM")"; landing_tree_point "$LTM" "$KM"
printf '#!/bin/bash\ngit -C %s checkout -q -b moved-by-a-suite\n' "$RM" > "$WORLD_ROOT/mover.sh"
# Git's time is whole seconds and the candidate's own second is not counted, so the suite's move is stamped half a
# minute on: after the candidate's at= by planting, with nothing to wait out.
MV_AT="$(( $(date +%s) + 30 ))"
( cd "$LTM" && GIT_COMMITTER_DATE="$MV_AT +0000" bash "$WORLD_ROOT/mover.sh" )
landing_tree_free "$LTM"
ll_green "$RM" T1 "$KM"
MV_CAND_AT="$(ll_field "$(ll_ev "$RM" candidate | tail -1)" at)"
expect_eq "(m1-pre) the planted stamp reaches the check: a candidate stamped before it finds the checkout moved, one stamped at it does not" \
  "$RM|" "$(_line_moved "$RM" "" "$MV_CAND_AT")|$(_line_moved "$RM" "" "$(date -u -r "$MV_AT" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "@$MV_AT" +%Y-%m-%dT%H:%M:%SZ)")"
ll_pub "$RM" T1
expect_eq "(m1) the publish stops (rc 5)" "5" "$LL_RC"
expect_eq "(m1) …and the report names the checkout" "MOVED $RM" "$(printf '%s\n' "$LL_OUT" | grep '^MOVED')"
expect_eq "(m1) …and the branch did not move" "$HM" "$(ll_head "$RM")"

section "§GIT: a plain git merge is counted, not refused (AC-5.3)"
RG="$(ll_world)"; PG="$(ll_plan "$RG")"
ll_ready "$RG" T1 "$(ll_carrier)" >/dev/null
expect_eq "(g0) T1 is open before the merge" "T1" "$(line_state "$PG" | cut -f1)"
git -C "$RG" merge -q --no-ff -m "a person merges T1 by hand" wt/T1
HG="$(ll_head "$RG")"
expect_eq "(g1) after a plain merge of its branch, the next read closes T1" "" "$(line_state "$PG")"
expect_regex "(g1) …marked landed by git, naming the accepted head" \
  "^run/v1\\|ev=published\\|row=T1\\|commit=${HG}\\|kind=git\\|by=-\\|why=-\\|grew=code:[+]0,comment:[+]0,tests:[+]0,tools:[+]0\\|planned=[0-9]+\\|at=" "$(ll_ev "$RG" published | log_untag)"
line_state "$PG" >/dev/null
expect_eq "(g2) a second read adds nothing" "1" "$(ll_ev "$RG" published | awk 'END { print NR }')"
git -C "$RG" merge -q --no-ff -m "and T2, never on the line" wt/T2
line_state "$PG" >/dev/null
expect_regex "(g3) a plan row never on the line is marked landed by git too" \
  "^run/v1\\|ev=published\\|row=T2\\|commit=$(ll_head "$RG")\\|kind=git\\|" "$(ll_ev "$RG" published | sed -n 2p)"
ll_t3_world() {
  local r
  r="$(ll_world)" || return 1
  git -C "$r" worktree add -q -b wt/T3 "$r/.worktrees/T3" wave/x >/dev/null 2>&1 || return 1
  printf '| T3 | 4 | build | row three | — | 10 | REQ-1 | T3.txt | — |\n' >> "$(ll_plan "$r")"
  printf 'run/v1|ev=%s|at=2026-10-20T00:00:0%s\n' 'dispatch|row=T3|name=wx-T3' 1Z 'tree|row=T3|path=.worktrees/T3' 2Z >> "$(ll_log "$r")"
  seal_fixture "$(ll_plan "$r")" "$(ll_log "$r")"
  printf '%s' "$r"
}
RG4="$(ll_t3_world)"; PG4="$(ll_plan "$RG4")"
ll_ready "$RG4" T1 "$(ll_carrier)" >/dev/null
expect_eq "(g4-pre) T3's tree is at the accepted head" "$(ll_head "$RG4")" "$(git -C "$RG4/.worktrees/T3" rev-parse HEAD)"
line_state "$PG4" >/dev/null
expect_eq "(g4) a row tree with no commit of its own is not counted landed by git" "" "$(ll_ev "$RG4" published)"
printf 't3\n' > "$RG4/.worktrees/T3/T3.txt"; git -C "$RG4/.worktrees/T3" add T3.txt; git -C "$RG4/.worktrees/T3" commit -qm "T3 work"
git -C "$RG4" merge -q --no-ff -m "a person merges T3" wt/T3
line_state "$PG4" >/dev/null
expect_regex "(g4) …and its real plain merge is, once it has one" \
  "^run/v1\\|ev=published\\|row=T3\\|commit=$(ll_head "$RG4")\\|kind=git\\|" "$(ll_ev "$RG4" published)"
RG5="$(ll_t3_world)"; ll_ready "$RG5" T1 "$(ll_carrier)" >/dev/null
OWN_M='s/_line_own "\$tree"/git -C "$tree" rev-parse HEAD/'
expect_ne "(g5m-pre) the mutant changes _line_count_git" "$(declare -f _line_count_git)" "$(declare -f _line_count_git | sed "$OWN_M")"
( eval "$(declare -f _line_count_git | sed "$OWN_M")"; line_state "$(ll_plan "$RG5")" >/dev/null )
expect_contains "(g5m) MUTANT the tree's tip taken for its own: the tree with no commit is counted landed (the row can fail)" \
  "|row=T3|" "$(ll_ev "$RG5" published)"

section "§GUARD: a candidate that commits .bionic is returned before anything is published (AC-14.1, publish half)"
RD="$(ll_world)"; HD="$(ll_head "$RD")"
git -C "$RD/.worktrees/T1" add -f .bionic && git -C "$RD/.worktrees/T1" commit -qm "T1: the link, committed"
TDC="$(git -C "$RD/.worktrees/T1" rev-parse HEAD)"
ll_ready "$RD" T1 - >/dev/null
KD="$(ll_cand "$RD" T1 "$HD")"; ll_green "$RD" T1 "$KD"
LTD="$(line_state "$(ll_plan "$RD")" | cut -f6)"
expect_nonempty "(d0) the candidate was built" "$LTD"
LL_OUT="$( cd "$RD" && bash "$SPAWN" check "$(ll_plan "$RD")" T1 2>&1 )"; LL_RC=$?
expect_eq "(d1) the publish asks the guard, and it refuses (exit 2), naming the path once" "2 1 1" \
  "$LL_RC $(grep -cx 'CHECK T1 guard refused' <<< "$LL_OUT") $(grep -c "^GUARD T1 .bionic $TDC" <<< "$LL_OUT")"
expect_absent "(d1) …never the landing tree" ".bionic/tmp/landing" "$LL_OUT"
expect_absent "(d1) …and nothing of stamps" "stamps" "$LL_OUT"
expect_eq "(d1) nothing is published" "$HD" "$(ll_head "$RD")"
expect_regex "(d1) the row is returned with why=guard" "^run/v1\\|ev=returned\\|row=T1\\|why=guard\\|detail=.bionic $TDC\\|log=.*\\|at=" "$(ll_ev "$RD" returned | log_untag)"
expect_true "(d1) the project's .bionic is still a directory" test -d "$RD/.bionic" -a ! -L "$RD/.bionic"
RD2="$(ll_world)"; HD2="$(ll_head "$RD2")"
git -C "$RD2/.worktrees/T1" add -f .bionic && git -C "$RD2/.worktrees/T1" commit -qm "T1: the link, committed"
ll_ready "$RD2" T1 "$(ll_carrier)" >/dev/null
KD2="$(ll_cand "$RD2" T1 "$HD2")"; ll_green "$RD2" T1 "$KD2"
export LL_MUTANT='s#line_checks_run publish#LINE_CHECKS="${LINE_CHECKS/guard _line_guard ready,publish/}"; &#'
ll_pub "$RD2" T1
unset LL_MUTANT
expect_eq "(d2m) MUTANT the guard off the list of checks: the link is published (the row can fail)" "0:$KD2" "$LL_RC:$(ll_head "$RD2")"

ll_carrier_env

section "§OWN: a row tree that took the working head is not landed by git; the commits its tree made are"
# fails-when: a tree's tip in the head is counted as its row's landing, so a tree moved up to a commit made on the working
# branch is published with none of its work, and its later ready starts no check; or an entry git wrote as a fast-forward
# (`cherry-pick: fast-forward`) is counted as a commit the tree made, so a tree that took the head that way is (own-cp).
own_world() {  # <ff | merge | cp> -> a root whose T1 tree took the working head and made nothing of its own on it
  local r t s
  r="$(ll_rworld)" || return 1; t="$r/.worktrees/T1"
  git -C "$t" reset -q --hard wave/x
  if [ "$1" = merge ]; then
    s="$(git -C "$r" commit-tree -p wave/x -m "side work" "wave/x^{tree}")" && git -C "$r" merge -q --no-ff -m "a person merges side" "$s"
  else git -C "$r" commit -q --allow-empty -m "a commit made on the working branch"; fi
  if [ "$1" = cp ]; then git -C "$t" cherry-pick --ff wave/x >/dev/null
  else git -C "$t" merge -q --no-edit wave/x; fi
  printf '%s' "$r"
}
own_rows() { ll_ev "$1" published | sed 's/.*|row=\([^|]*\)|commit=[^|]*|kind=\([^|]*\)|.*/\1:\2/' | tr '\n' ' ' | sed 's/ $//'; }
for OW in ff merge cp; do
  RO="$(own_world "$OW")"
  expect_eq "(own-$OW-pre) T1's tree is at the working head" "$(ll_head "$RO")" "$(git -C "$RO/.worktrees/T1" rev-parse HEAD)"
  [ "$OW" != cp ] || expect_eq "(own-cp-pre) …moved there by an entry git wrote as a cherry-pick" \
    "cherry-pick: fast-forward" "$(git -C "$RO/.worktrees/T1" log -g -1 --format=%gs HEAD)"
  line_state "$(ll_plan "$RO")" >/dev/null
  expect_eq "(own-$OW) a pass after the tree took the head ($OW) publishes nothing" "" "$(own_rows "$RO")"
  printf 'T1 work\n' > "$RO/.worktrees/T1/T1.txt"; printf '# T1\n' >> "$RO/.worktrees/T1/tests/a.test.sh"
  git -C "$RO/.worktrees/T1" add T1.txt tests/a.test.sh && git -C "$RO/.worktrees/T1" commit -qm "T1: its work"
  ll_verb "$RO" T1
  expect_eq "(own-$OW) …its work, readied, is checked and lands by the line" "0 T1:queue" "$LL_RC $(own_rows "$RO")"
done
RO="$(own_world ff)"
( eval "$(declare -f _line_count_git | sed "$OWN_M")"; line_state "$(ll_plan "$RO")" >/dev/null )
expect_eq "(own-m) MUTANT the tree's tip taken for its own: the tree that took the head is counted landed (the row can fail)" \
  "T1:git" "$(own_rows "$RO")"
RE="$(ll_world)"; git -C "$RE/.worktrees/T1" reset -q --hard wt/T2
ll_ready "$RE" T1 "$(ll_carrier)" >/dev/null
git -C "$RE" merge -q --no-ff -m "a person merges T2" wt/T2; line_state "$(ll_plan "$RE")" >/dev/null
expect_eq "(own-entry) an entry readied at another row's commit is not landed by that row's merge; the row merged is" \
  "T2:git" "$(own_rows "$RE")"

section "§GREW: each landing, by the queue, by hand or by git, records what its change added less what it removed, and the minutes its task was planned at (AC-21.1)"
# fails-when: only line_publish counts, so a git landing has no grew= (GR3); a line rewritten in place counts whole on both
# sides, or a cut reads as growth (GR2); a fast-forward is measured from its own first parent (GR3, GR4, GR5); a row git
# landed is charged with another's commit, or with one made on the branch (GR6, GR7); a row landed
# again is counted from its start (GR6b); a merge its writer finished by hand is given a figure (GR10); a count that
# cannot be made stops the landing (GR8); a landing that changes nothing is given a count (GR9);
# the planned minutes are read by a second rule (GR9b).
# The counts are written out by hand from the text each commit holds, white space left out.
gr_commit() {  # <tree> <path> <text, printf's> [<path> <text>]... -> one commit of those files
  local t="$1"; shift
  while [ $# -gt 0 ]; do mkdir -p "$t/$(dirname "$1")" && printf "$2" > "$t/$1" && git -C "$t" add -- "$1" || return 1; shift 2; done
  git -C "$t" commit -qm "a change"
}
gr_said() { ll_ev "$1" published | awk -F'|' -v r="row=$2" '$3 == r' | tail -1 | tr '|' '\n' | sed -nE 's/^(kind|grew|planned)=//p' | paste -sd' ' -; }   # <root> <row>
GR_LONG="$(printf 'x%.0s' {1..200})"
gr_world() {  # -> T1, T2 launched and T3 with no commit; lib/b.sh on the branch: 208 code, 11 comment
  local r
  r="$(ll_t3_world)" && gr_commit "$r" lib/b.sh "old='$GR_LONG'\n# a comment\necho\n" || return 1
  ll_launch "$r" T1 a.test.sh; ll_launch "$r" T2 b.test.sh
  printf '%s' "$r"
}
RGR="$(gr_world)"; PGR="$(ll_plan "$RGR")"
expect_eq "(GR0) the project declares no release check" "" "$(sed -n '/^release-/p' "$RGR/.bionic/config.yaml" 2>/dev/null)"
gr_commit "$RGR/.worktrees/T1" lib/a.sh '#!/bin/bash\n# sum two\necho one  # say\n' tests/c.sh 'echo t\n# t\n' tools/w.sh 'echo w\n' notes.md 'not counted\n'
ll_verb "$RGR" T1
expect_eq "(GR1) by the queue: code, comment, the tests with the launch's 27, and tools, each beside its plan" \
  "queue code:+18,comment:+11,tests:+34,tools:+5 10" "$(gr_said "$RGR" T1)"
git -C "$RGR/.worktrees/T2" merge -q --no-edit wave/x
gr_commit "$RGR/.worktrees/T2" lib/b.sh "new='${GR_LONG#xxxxxxxxxx}'\necho\n"
LL_OUT="$( cd "$RGR" && bash "$SPAWN" land "$RGR/.worktrees/T2" --by-hand --reason 'by hand' 2>&1 )"; LL_RC=$?
expect_eq "(GR2) by hand: a long line rewritten ten shorter and a comment cut count as what went, not as the line" \
  "0 hand code:-10,comment:-9,tests:+27,tools:+0 10" "$LL_RC $(gr_said "$RGR" T2)"
git -C "$RGR/.worktrees/T3" merge -q --ff-only wave/x
for GR_I in 1 2 3; do gr_commit "$RGR/.worktrees/T3" "lib/c$GR_I.sh" 'echo\n'; done
git -C "$RGR" merge -q --ff-only wt/T3; line_state "$PGR" >/dev/null
expect_eq "(GR3) by git, a fast-forward over three commits: all three" "git code:+12,comment:+0,tests:+0,tools:+0 10" "$(gr_said "$RGR" T3)"
expect_eq "(GR3) …one line for each of the three landings" "T1:queue T2:hand T3:git" "$(own_rows "$RGR")"

RG4="$(ll_world)"
for GR_I in 1 2; do gr_commit "$RG4/.worktrees/T1" "lib/c$GR_I.sh" 'echo\n'; done
git -C "$RG4" merge -q --ff-only wt/T1; line_state "$(ll_plan "$RG4")" >/dev/null
expect_eq "(GR4) a fast-forward that is the run's first landing: from where the tree's work began" \
  "git code:+8,comment:+0,tests:+0,tools:+0 10" "$(gr_said "$RG4" T1)"

RG5="$(gr_world)"; ll_verb "$RG5" T1
gr_commit "$RG5/.worktrees/T3" lib/c.sh 'echo\n'; git -C "$RG5/.worktrees/T3" merge -q --no-edit wave/x
gr_commit "$RG5/.worktrees/T3" lib/d.sh 'echo\n'
git -C "$RG5" merge -q --ff-only wt/T3; line_state "$(ll_plan "$RG5")" >/dev/null
expect_eq "(GR5) a fast-forward onto a tree that had merged the branch and gone on: its own work, not the branch's" \
  "git code:+8,comment:+0,tests:+0,tools:+0 10" "$(gr_said "$RG5" T3)"

RG6="$(ll_world)"
gr_commit "$RG6/.worktrees/T1" lib/a.sh 'echo\n'; gr_commit "$RG6/.worktrees/T2" lib/b.sh 'echo two\n'
ll_ready "$RG6" T1 "$(ll_carrier)" >/dev/null
git -C "$RG6" merge -q --no-ff -m "T1 by hand" wt/T1; gr_commit "$RG6" lib/own.sh 'echo of the branch\n'
git -C "$RG6" merge -q --no-ff -m "T2 by hand" wt/T2; line_state "$(ll_plan "$RG6")" >/dev/null
expect_eq "(GR6) two plain merges before one read, a commit made on the branch between them: each its own change" \
  "git code:+4,comment:+0,tests:+0,tools:+0 10|git code:+7,comment:+0,tests:+0,tools:+0 10" "$(gr_said "$RG6" T1)|$(gr_said "$RG6" T2)"

gr_commit "$RG6/.worktrees/T1" lib/e.sh 'echo again\n'; ll_ready "$RG6" T1 "$(ll_carrier)" >/dev/null
git -C "$RG6" merge -q --no-ff -m "T1 again" wt/T1; line_state "$(ll_plan "$RG6")" >/dev/null
expect_eq "(GR6b) T1 merged once more: what came after its last landing" "git code:+9,comment:+0,tests:+0,tools:+0 10" "$(gr_said "$RG6" T1)"

RG7="$(ll_world)"; gr_commit "$RG7/.worktrees/T2" lib/b.sh 'echo two\n'
ll_ready "$RG7" T2 "$(ll_carrier)" >/dev/null
git -C "$RG7" merge -q --no-ff -m "T2 by hand" wt/T2; gr_commit "$RG7" lib/own.sh 'echo of the branch\n'
git -C "$RG7/.worktrees/T1" rebase -q wave/x
for GR_I in 1 2; do gr_commit "$RG7/.worktrees/T1" "lib/c$GR_I.sh" 'echo\n'; done
git -C "$RG7" merge -q --ff-only wt/T1; line_state "$(ll_plan "$RG7")" >/dev/null
expect_eq "(GR7) a fast-forward over another row's merge and a commit of the branch: its own two commits alone" \
  "git code:+8,comment:+0,tests:+0,tools:+0 10|git code:+7,comment:+0,tests:+0,tools:+0 10" "$(gr_said "$RG7" T1)|$(gr_said "$RG7" T2)"

RG10="$(ll_world)"; gr_commit "$RG10" lib/x.sh 'echo branch\n'; gr_commit "$RG10/.worktrees/T1" lib/x.sh 'echo row\n'
git -C "$RG10/.worktrees/T1" merge -q --no-edit wave/x >/dev/null 2>&1; gr_commit "$RG10/.worktrees/T1" lib/x.sh 'echo both of them\n'
expect_match "(GR10-pre) T1's tree finished a merge by hand" "commit (merge): *" "$(git -C "$RG10/.worktrees/T1" log -g -1 --format=%gs HEAD)"
ll_ready "$RG10" T1 "$(ll_carrier)" >/dev/null; git -C "$RG10" merge -q --ff-only wt/T1; line_state "$(ll_plan "$RG10")" >/dev/null
expect_eq "(GR10) what that merge wrote is not told from what it brought: said, with no figure" "git unknown 10" "$(gr_said "$RG10" T1)"

RG8="$(ll_rworld)"; cp -R "$REPO/payload/scripts" "$WORLD_ROOT/gr-lib" && rm "$WORLD_ROOT/gr-lib/lib/size.sh"
LL_LIB="$WORLD_ROOT/gr-lib/lib" ll_drive "$RG8" T1 "$WORLD_ROOT/gr8.out"; ll_wait_file "$WORLD_ROOT/gr8.out.rc" 1200
expect_eq "(GR8) with no counter to load the row lands, its line without the count" "0 queue 10" \
  "$(cat "$WORLD_ROOT/gr8.out.rc" 2>/dev/null) $(gr_said "$RG8" T1)"
gr_put() { ( . "$LINE" && line_published_event "$(ll_plan "$RG6")" "$@" ) >/dev/null; echo "$? $(ll_ev "$RG6" published | tail -1 | tr '|' '\n' | sed -nE '/^(part|kind|grew|planned)=/p' | paste -sd' ' -)"; }   # <key=value>... -> its exit and the fields the log's last line holds
GR_H="$(ll_head "$RG6")"
expect_eq "(GR9) a record's landing changes nothing, so it holds the minutes alone; an event naming no task holds neither" \
  "0 kind=record planned=10|0 kind=close planned=10|0 part=reviews" \
  "$(gr_put row=T1 "commit=$GR_H" kind=record)|$(gr_put row=T1 "commit=$GR_H" kind=close)|$(gr_put part=reviews "commit=$GR_H")"
sed '/^| T1 /s/| 10 |/| 25 min |/' "$(ll_plan "$RG6")" > "$WORLD_ROOT/gr9" && cat "$WORLD_ROOT/gr9" > "$(ll_plan "$RG6")"
expect_eq "(GR9b) a size cell with a word after its number is read as the plan's own reader reads it" "25|0 kind=record planned=25" \
  "$(bionic_need plan-read.sh plan_row_minutes && plan_row_minutes "$(ll_plan "$RG6")" T1)|$(gr_put row=T1 "commit=$GR_H" kind=record)"

section "§SIDES: which files a landing counts, and on which side, is the project's to set"
# fails-when: size-files: or test-files: is not read (SD2, SD3); a python comment is counted as code (SD1); a project with
# no file the counter knows is told its landings add nothing (SD4), or one with code is told a change of documents has none (SD6); a renamed file counts as growth (SD5).
SD="$WORLD_ROOT/sides"; mkdir -p "$SD/.bionic" && git -C "$SD" init -q -b main && gr_commit "$SD" README 'r\n'
sd_grew() { ( . "$REPO/payload/scripts/lib/size.sh" && size_grew "$SD" "$1" HEAD ); echo "rc=$?"; }   # <base>
gr_commit "$SD" app.js 'let a // b\n' spec/a.js 'let s\n'
expect_eq "(SD4) no file whose comment mark the counter knows: no count" "rc=1" "$(sd_grew HEAD^)"
echo 'size-files: *.js *.py' > "$SD/.bionic/config.yaml"
expect_eq "(SD2) size-files: names them: counted, a file of a mark the counter does not know as code whole" \
  "code:+11,comment:+0,tests:+0,tools:+0"$'\n'"rc=0" "$(sd_grew HEAD^)"
echo 'test-files: spec/*' >> "$SD/.bionic/config.yaml"
expect_eq "(SD3) test-files: names the tests" "code:+7,comment:+0,tests:+4,tools:+0"$'\n'"rc=0" "$(sd_grew HEAD^)"
rm "$SD/.bionic/config.yaml"
gr_commit "$SD" m.py '#!/usr/bin/env python\n# one\ns = """\n# text\n"""\nt = 1  # two\n' z.sh 'echo\n# z\n'
expect_eq "(SD1) unset, shell and python are counted: a python comment as comment, a # line of its string as code" \
  "code:+40,comment:+10,tests:+0,tools:+0"$'\n'"rc=0" "$(sd_grew HEAD^)"
git -C "$SD" mv m.py n.py && git -C "$SD" commit -qm "a rename"
expect_eq "(SD5) a rename adds nothing" "code:+0,comment:+0,tests:+0,tools:+0"$'\n'"rc=0" "$(sd_grew HEAD^)"
gr_commit "$SD" README 'more\n'
expect_eq "(SD6) a change of documents alone, in a project with code, is counted as nothing added" \
  "code:+0,comment:+0,tests:+0,tools:+0"$'\n'"rc=0" "$(sd_grew HEAD^)"

section "§ANCHORS: ready checks every anchor on the candidate and refuses a moved one (wave-35 T3; D16, AC-7.2)"
# The accepted head carries lib/line.sh and tests/c.test.sh, whose anchor inserts before a comment in it.
# T1 takes the head, then rewords (or leaves) that comment, and lands on a.test.sh alone: c.test.sh is
# never run, so only the check over every suite in the tree can see the anchor it moved.
ll_anchor_world() {
  local r t
  r="$(ll_rworld)" || return 1
  t="$r/.worktrees/T1"
  mkdir -p "$r/lib"
  printf '%s\n' '#!/bin/bash' '  # THE ANCHORED COMMENT' 'echo shipped' > "$r/lib/line.sh"
  printf '%s\n' '#!/bin/bash' '. "$(dirname "$0")/lib/assert.sh"' \
    "anchor insert lib/line.sh '  # THE ANCHORED COMMENT' 'echo mutant' \"\$TMPDIR/m\"" > "$r/tests/c.test.sh"
  git -C "$r" add lib/line.sh tests/c.test.sh && git -C "$r" commit -qm "head: an anchored comment"
  git -C "$t" merge -q --no-edit wave/x
  printf '%s\n' '#!/bin/bash' "$1" 'echo shipped, edited' > "$t/lib/line.sh"
  git -C "$t" commit -qam "T1: line.sh edited"
  printf '%s' "$r"
}
RAN="$(ll_anchor_world '  # THE ANCHORED COMMENT')"; HAN="$(ll_head "$RAN")"
ll_verb "$RAN" T1
expect_eq "(an1-pre) a row that keeps the anchored comment lands (exit 0), the check run over the candidate" "0" "$LL_RC"
expect_contains "(an1-pre) …printing LANDED" "LANDED T1 " "$LL_OUT"
RAM="$(ll_anchor_world '  # THE COMMENT, REWORDED')"; HAM="$(ll_head "$RAM")"
ll_verb "$RAM" T1
expect_eq "(an1) the row that rewords it, landing on a.test.sh, is refused (exit 1)" "1" "$LL_RC"
expect_contains "(an1) …saying the anchor moved, for this row" "REFUSED reason=anchor-moved row=T1" "$LL_OUT"
expect_contains "(an1) …naming the suite and line whose anchor it moved" \
  "MOVED tests/c.test.sh:3 insert lib/line.sh found=0" "$LL_OUT"
expect_eq "(an1) …and nothing is published" "$HAM" "$(ll_head "$RAM")"
expect_eq "(an1) …the entry is returned by the check's name, its detail the anchor" "anchors|MOVED tests/c.test.sh:3 insert lib/line.sh found=0" \
  "$(ll_field "$(ll_ev "$RAM" returned)" why)|$(ll_field "$(ll_ev "$RAM" returned)" detail)"
expect_eq "(an1) …before any suite ran on the candidate" "" "$(ll_ev "$RAM" verdict)"
expect_nonempty "(an1) …over a candidate that was built" "$(ll_ev "$RAM" candidate)"

section "§ONE-REASON: a tree whose plan names no working branch is refused with the run library's reason; both request keys have one maker"
# fails-when: the landing spells its own no-working-branch reason, so its words and the run verb's can part: a tree with
# its own record (the plan read from the record) or with none (the plan read through the binding) refused in words
# other than lib/run.sh `run_no_branch_why` prints, or in other bytes than the refusal has always carried; or either
# request key not `<prefix>:` and the branch with every character outside [A-Za-z0-9._-] written `:`.
NB="$(ll_world)"; NBP="$(ll_plan "$NB")"
awk '!/^working-branch: /' "$NBP" > "$NBP.n" && mv "$NBP.n" "$NBP"
printf 'tree/v1|path=%s|plan=%s|row=T1|worker=wx-T1|spawned-by=%s|at=2026-10-04T00:06:00Z\n' "$NB/.worktrees/T1" "$NBP" "$WORLD_SID" \
  > "$(git -C "$NB/.worktrees/T1" rev-parse --absolute-git-dir)/bionic-tree"
nb_run() { ( bionic_need run.sh plan_working_branch || exit 9; line_tree_run "$NB/.worktrees/$1" "$NB" "$WORLD_SID"
  printf '%s|%s|%s' "$?" "$LINE_RUN_WHY" "$(run_no_branch_why "$NBP")" ) 2>&1; }
expect_eq "(nb0) precondition: the plan names no working branch and T1's tree has its own record naming the plan" "0|$NBP" \
  "$(/usr/bin/grep -c '^working-branch: ' "$NBP")|$(line_field "$(worktree_tree_record "$NB/.worktrees/T1")" plan)"
expect_eq "(nb1) a tree with its own record is refused in the run library's words, the bytes the refusal has carried" \
  "1|no-working-branch plan=$NBP|no-working-branch plan=$NBP" "$(nb_run T1)"
expect_eq "(nb2) …and a tree with none, through the binding, in the same words" \
  "1|no-working-branch plan=$NBP|no-working-branch plan=$NBP" "$(nb_run T2)"
expect_eq "(nb3) the publish ask and the closed-unmerged ask are made by one maker, the branch escaped alike" \
  "pr:wave:x-1.a_b:c|pr-closed:wave:x-1.a_b:c|pr-closed:wave:x-1.a_b:c" \
  "$(line_ask_key pr 'wave/x-1.a_b c')|$(line_ask_key pr-closed 'wave/x-1.a_b c')|$(line_merge_ask_key 'wave/x-1.a_b c')"

section "§GROWTH: each landing names the rows planned and added against the forecast, and each added row's cause (AC-20.2)"
# fails-when: the landing drops the growth line or its added: line, a row the approved text holds reads added, a row it
# lacks reads planned, or with no approved text a bare birth (the start verb's of a planned row) reads added.
. "$(dirname "$0")/lib/plan-fixture.sh"
GR_RUN() { bash -c '. "$1/line.sh" >/dev/null 2>&1 || exit 9; _line_growth "$2"' _ "$REPO/payload/scripts/lib" "$1"; }
gr_plan() {  # <label> <keep the approved text: 1|0> <T5's born reason or empty> -> a plan of T1-T4 approved, T5 and T6 added after
  local r="$WORLD_ROOT/growth-$1" p row='| T%s | 4 | build | REQ-1: row %s. A sentence. | implementor | — | — | 30 | REQ-1 | %s.sh | — | — | pending |' log
  mkdir -p "$r" && git -C "$r" init -q && git -C "$r" commit -q --allow-empty -m init
  p="$(plan_fixture "$r/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave \
    "$(printf "$row" 1 1 a)" "$(printf "$row" 2 2 b)" "$(printf "$row" 3 3 c)" "$(printf "$row" 4 4 d)")"
  awk '{ print } /^rigor: / { print "fix-cap: 5" }' "$p" > "$p.n" && mv "$p.n" "$p"
  [ "$2" = 0 ] || bash -c '. "$1/owed.sh" && owed_approved_keep "$2"' _ "$REPO/payload/scripts/lib" "$p"
  awk -v a="$(printf "$row" 5 5 e)" -v b="$(printf "$row" 6 6 f)" '{ print } /^\| T4 / { print a; print b }' "$p" > "$p.n" && mv "$p.n" "$p"
  printf '\n## T5 — row 5\n\ncause: x\n' >> "$p"
  log="$(plan_fixture_log "$p")"
  printf 'run/v1|ev=born|row=T5%s|at=2026-10-05T00:00:00Z\n' "${3:+|reason=$3}" >> "$log"
  printf 'run/v1|ev=born|row=T6|reason=regression y.test.sh|at=2026-10-05T00:01:00Z\nrun/v1|ev=born|row=T2|at=2026-10-05T00:02:00Z\n' >> "$log"
  seal_fixture "$p" "$log"
  printf '%s' "$p"
}
GR_P="$(gr_plan kept 1 own)"
expect_eq "GROWTH-1 an approved text that holds T1-T4: T5 (own, cause: x) and T6 (regression) are added, each with its cause, against the forecast" \
  "rows: 4 planned · 2 added of 3 forecast
added: T5 · x ; T6 · regression y.test.sh" "$(GR_RUN "$GR_P")"
GR_P="$(gr_plan bare-kept 1 '')"
expect_eq "GROWTH-2 the approved text decides, not the born event: T5 born bare by the start verb, lacking from that text, is added" \
  "rows: 4 planned · 2 added of 3 forecast
added: T5 · x ; T6 · regression y.test.sh" "$(GR_RUN "$GR_P")"
GR_P="$(gr_plan bare-none 0 '')"
expect_eq "GROWTH-3 with no approved text a bare birth is the start verb's of a planned row; a reason= marks the added one" \
  "rows: 5 planned · 1 added of 3 forecast
added: T6 · regression y.test.sh" "$(GR_RUN "$GR_P")"
GR_W="$(ll_rworld)"
ll_verb "$GR_W" T1
expect_eq "GROWTH-4 the landing report carries the growth line, next after LANDED" "0|LANDED T1|rows: 1" \
  "$LL_RC|$(printf '%s\n' "$LL_OUT" | grep '^LANDED ' | cut -d' ' -f1-2)|$(printf '%s\n' "$LL_OUT" | awk '/^LANDED / { on = 1; next } on { print substr($0, 1, 6); exit }')$(printf '%s\n' "$LL_OUT" | grep -c '^rows: [0-9]* planned · [0-9]* added')"

section "§ADMITTED: a task declaring a suite red until a named event lands red and writes its admitted line; the gate holds it open once the event has passed (AC-26.5)"
# fails-when: the landing publishes a declared red without writing its admitted line, or refuses it (AD-1), or writes one
# for a row that declared none (AD-1c); `reader_q_debts` loses its
# admitted rows, so the brief and the tick no longer see a red the row may land with (AD-3, AD-m); the gate reads the debt closed
# before a green run follows the event, or open after one (AD-5, AD-6, AD-7).
ad_lib() { printf '%s' "$REPO/payload/scripts/lib"; }
ad_ask() {  # <plan> [<sed over reader_q_debts>] -> the plan's `debts` answer through the one fold the brief and the tick ask
  bash -c '. "$1/run.sh" && . "$1/proof.sh" && _proof_reader_load || exit 9
    if [ -n "${3:-}" ]; then eval "$(declare -f reader_q_debts | sed "$3")"; fi
    _proof_ask "$2" reader_q_debts "$2"' _ "$(ad_lib)" "$1" "${2:-}"
}
ad_open() {  # <plan> -> each debt the gate leaves open, as the commit wall reads it (lib/walls.sh `_eg_reading_gaps`)
  bash -c '. "$1/run.sh" && . "$1/proof.sh" || exit 9
    rec="$(proof_debt_record "$2")" || exit 8
    { proof_approval_lines "$2" && proof_lines "$2"; } | proof_debts_open "$(proof_debts_read "$rec" "$2")"' _ "$(ad_lib)" "$1"
}
ad_write() {  # <plan> <at> <writer> <field>... -> one event of the run's log, dated <at>, by the library's own writer
  LOG_AT="$2" bash -c '. "$1/run.sh" && . "$1/proof.sh" || exit 9; plan="$2"; w="$3"; shift 3; "$w" "$plan" "$@"' \
    _ "$(ad_lib)" "$1" "${@:3}" 2>/dev/null
}
AD="$(ll_world)"; HAD="$(ll_head "$AD")"; PAD="$(ll_plan "$AD")"
ll_launch "$AD" T1 a.test.sh lands_red='a.test.sh until approval:go'
ll_redsuite "$AD" T1 a
ll_verb "$AD" T1
TAD="$(git -C "$AD" rev-parse refs/heads/wt/T1 2>/dev/null)"; KAD="$(ll_field "$(ll_ev "$AD" published)" commit)"
expect_eq "(AD-1) a candidate red on the suite its row declared lands (exit 0), the branch moves to the candidate" "0 $KAD" "$LL_RC $(ll_head "$AD")"
expect_nonempty "(AD-1-pre) the landing published a candidate" "$KAD"
expect_contains "(AD-1) …printing the debt it owes, the suite named" "DEBT T1 a.test.sh — published with the declared suite owed; the run owes a green run of a.test.sh" "$LL_OUT"
expect_regex "(AD-2) …and the admitted line names the row, its branch, its head, the suite and the event it waits on" \
  "^run/v1\\|ev=admitted\\|id=[^|]+\\|row=T1\\|branch=wt/T1\\|head=${TAD}\\|suite=a.test.sh\\|token=approval:go\\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z\$" "$(ll_ev "$AD" admitted)"
AD_ID="$(ll_field "$(ll_ev "$AD" admitted)" id)"
AN="$(ll_world)"; HAN="$(ll_head "$AN")"
ll_launch "$AN" T1 a.test.sh
ll_redsuite "$AN" T1 a
ll_verb "$AN" T1
expect_eq "(AD-1c) the same red with no declaration lands (exit 0), and writes no admitted line, so the declaration is what wrote the first" "0 1 0" \
  "$LL_RC $(ll_ev "$AN" published | grep -c '|row=T1|') $(ll_ev "$AN" admitted | grep -c . || :)"
AD_Q="$(ad_ask "$PAD")"
expect_eq "(AD-3) the debts the reader holds open for the run: the one admitted line, as the landing wrote it" "1 $AD_ID" \
  "$(printf '%s\n' "$AD_Q" | grep -c '|ev=admitted|') $(ll_field "$(printf '%s\n' "$AD_Q" | grep '|ev=admitted|')" id)"
AD_M="$(ad_ask "$PAD" '/e == "admitted"/d; /e == "void"/d')"
expect_eq "(AD-m) MUTANT the admitted rows dropped from reader_q_debts: the reader holds none open (the case can fail)" "0" \
  "$(printf '%s\n' "$AD_M" | grep -c '|ev=admitted|' || :)"
RAD="$(bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_debt_record "$2"' _ "$(ad_lib)" "$PAD")"
expect_regex "(AD-4) the gate reads the debt off the landing's own record: suite, event and the time it landed" \
  "^a\\.test\\.sh	approval:go	[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z\$" \
  "$(bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_debts_read "$2" "$3"' _ "$(ad_lib)" "$RAD" "$PAD")"
expect_eq "(AD-5) before the event the next commit is refused: the debt is open" "debt	a.test.sh	approval:go" "$(ad_open "$PAD")"
expect_true "(AD-6-pre) the approval the debt waits on is written to the run's log" ad_write "$PAD" 2099-01-01T00:00:00Z proof_approval_event go by=fixture said=go
expect_eq "(AD-6-pre) …and the gate reads it, by the name the declaration gave" "approved: go by fixture 2099-01-01T00:00:00Z" \
  "$(bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_approval_lines "$2"' _ "$(ad_lib)" "$PAD" | /usr/bin/grep '^approved: go ')"
expect_eq "(AD-6) the event has passed and the suite is still red (no green run after it): the next commit is refused, the debt open" \
  "debt	a.test.sh	approval:go" "$(ad_open "$PAD")"
expect_true "(AD-7-pre) a regression run dated after the approval is written to the run's log" \
  ad_write "$PAD" 2099-01-01T00:00:09Z proof_event kind=regression head="$KAD" evidence=record/ad-floor.log
expect_empty "(AD-7) a regression run after the event clears it: nothing is held open" "$(ad_open "$PAD")"
# fails-when: the wall offers a failed review the waiver.
AD_W="$(bash -c 'eval "$(sed -n "/^_eg_refuse_readings()/,/^}/p" "$1/walls.sh")"; refuse() { echo "$4 $5"; }
  _eg_reading_gaps() { printf "failing\tq\tr\n"; }; _eg_refuse_readings x wave' _ "$(ad_lib)" 2>/dev/null)"
expect_eq "(AD-8) the wall names no waiver to run" "1 0" \
  "$(grep -c 'proof-add review' <<< "$AD_W") $(grep -c 'sh waive' <<< "$AD_W")"

section "§LANDING-TIMES: tests/lib/landing-times.sh reads each landing's window, test time and slowest wait from a log"
# fails-when: a row that landed twice counts twice, a probe, carried or regression verdict adds test time, a landing's
# wait names a suite that did not overlap its gate, or the median is not the landing report's interpolation.
. "$REPO/payload/scripts/lib/time.sh"
lt_at() { printf 'run/v1|ev=%s|row=%s|%s|at=2026-12-15T%sZ\n' "$1" "$2" "$3" "$4"; }   # <ev> <row> <fields> <time>
lt_t0="$(iso_epoch 2026-12-15T10:00:00Z)"
LT_LOG="$WORLD_ROOT/landing-times.log"
{
  lt_at ready A x=1 10:00:00
  lt_at verdict A "suite=a.test.sh|result=green|asked=$lt_t0|admitted=$lt_t0|actual=600" 10:10:00
  lt_at published A kind=queue 10:10:30
  lt_at ready B x=1 10:02:00
  lt_at verdict B "suite=b.test.sh|result=green|asked=$((lt_t0 + 120))|admitted=$((lt_t0 + 600))|actual=60" 10:11:00
  lt_at verdict B "suite=p.test.sh|result=green|admitted=$lt_t0|actual=900|probe=p.test.sh" 10:11:10
  lt_at verdict B "suite=c.test.sh|result=green|admitted=$lt_t0|actual=900|carried=abc" 10:11:20
  lt_at verdict B "suite=r.test.sh|result=green|admitted=$lt_t0|actual=900|kind=regression" 10:11:30
  lt_at published B kind=queue 10:12:00
  lt_at ready C x=1 10:03:00
  lt_at published C kind=queue 10:03:30
  lt_at published C kind=record 10:20:00
  lt_at ready D x=1 09:00:00
  lt_at published D kind=queue 09:30:00
  lt_at ready D x=1 11:00:00
  lt_at published D kind=queue 11:06:00
  lt_at published E kind=queue 12:00:00
} > "$LT_LOG"
LT_OUT="$(bash "$REPO/tests/lib/landing-times.sh" "$LT_LOG" 2>&1)"
expect_eq "(LT-1) B waited 8.0 minutes on A's suite, and its probe, carried and regression verdicts add no test time" \
  "B ready=2026-12-15T10:02:00Z landed=2026-12-15T10:12:00Z minutes=10.0 tests=1.0m slowest-wait=A/a.test.sh:8.0m" \
  "$(grep '^B ' <<< "$LT_OUT")"
expect_eq "(LT-2) D, landed twice, is its second landing alone; E, never ready, is left out" \
  "D ready=2026-12-15T11:00:00Z landed=2026-12-15T11:06:00Z minutes=6.0 tests=0.0m slowest-wait=-|0" \
  "$(grep '^D ' <<< "$LT_OUT")|$(grep -c '^E ' <<< "$LT_OUT" || :)"
expect_eq "(LT-3) the summary: four landings, the interpolated median and p75, the two counted runs" \
  "landings: 4 · ready-to-landed median=8.0m p75=10.1m max=10.5m · tests total=11.0m over 2 runs" "$(tail -1 <<< "$LT_OUT")"

section "§FOLLOW: after a merge one follower runs the whole command at the newest unproven version and proves the version it ran (AC-2.1, AC-2.2, AC-2.5)"
# fails-when: a merge starts a run, its own agent still open; a second start or merge beside a live one runs a second; the
# proof names the branch's head at the run's end; the report leaves out the newest or the proven version; a project's
# own command is passed over for bionic's runner.
. "$REPO/payload/scripts/lib/follow.sh"
fw_runner() {  # <root> <file> <name> — a committed runner noting each version it runs at in $FW_SIG/<name>.runs
  ll_planted "$1" || return 1
  mkdir -p "$1/${2%/*}"
  cat > "$1/$2" <<FW_RUN
#!/bin/bash
# BIONIC_TEST_FOLLOW marks this tool's own runner.
cd "\$(dirname "\$0")/.." || exit 1
git rev-parse HEAD >> "\$FW_SIG/$3.runs"
printf '%s %s\n' "\$(git rev-parse HEAD)" "\$*" >> "\$FW_SIG/$3.args"
case " \$* " in *" --timed "*) [ ! -e "\$FW_SIG/timed-red" ] || { printf 'Gating suites: t.test.sh\n  t.test.sh  ✗ FAIL\nGating: 0 passed, 1 failed\nFailed:\n    - t.test.sh\n'; exit 1; } ;; esac
case " \$* " in *" --timed "*) [ ! -e real/tests/run.sh ] || exec bash real/tests/run.sh "\$@" ;; esac
[ -z "\${BIONIC_TEST_TIMING:-}" ] || printf 'a.test.sh\t1\n' >> "\$BIONIC_TEST_TIMING"
i=0; while [ -e "\$FW_SIG/hold" ] && [ "\$i" -lt 600 ]; do i=\$((i + 1)); sleep 0.1; done
if [ -e "\$FW_SIG/red" ]; then printf 'Gating suites: r.test.sh\n  r.test.sh  ✗ FAIL\nGating: 0 passed, 1 failed\nFailed:\n    - r.test.sh\n'; exit 1; fi
printf 'Gating suites: a.test.sh\n  a.test.sh  ✓ PASS\nGating: 1 passed, 0 failed\nWall: 1s · work 1s · width 1 · last a.test.sh\n'
FW_RUN
  git -C "$1" add "$2" && git -C "$1" commit -qm "fixture: $2 notes its runs"
}
FW_SID=99999999-2222-4333-8444-555555555555   # another session of the same project
fw_gone() { local f; for f in "$1"/.bionic/tmp/roster-*.state; do chmod 644 "$f" && : > "$f"; done; }   # <root> — no agent open in any session
fw_agent() {  # <root> <name> — a builder of this run with no task, open in another session
  roster_row_fixture session="$FW_SID" name="$2" agent_id="a-$2" subagent_type=bionic:implementor plan="$(ll_plan "$1")" >> "$1/.bionic/tmp/roster-$FW_SID.state"
}
fw_sig() { export FW_SIG="$WORLD_ROOT/$1"; mkdir -p "$FW_SIG"; }   # <name> — the signal directory the runners note in
fw_world() {  # -> a world whose working branch holds tests/run.sh, no agent open
  local r
  r="$(ll_world)" && fw_gone "$r" && fw_runner "$r" tests/run.sh runner >/dev/null || maker_stop fw_world "no world with its runner"
  printf '%s' "$r"
}
fw_runs() { tr '\n' ' ' < "$FW_SIG/${1:-runner}.runs" 2>/dev/null | sed 's/ $//'; }   # [<runner name>] -> the versions run
fw_ran() { /usr/bin/grep -qx "$1" "$FW_SIG/${2:-runner}.runs" 2>/dev/null; }          # <version> [<runner name>]
fw_n() { ll_ev "$1" "$2" | awk 'END { print NR }'; }                                   # <root> <event> -> its count
fw_has() { [ "$(fw_n "$1" "$2")" -ge "$3" ]; }                                        # <root> <event> <count>
# <root> <n> -> the nth result, less its instant and what it measured
fw_follow() { ll_ev "$1" follow | sed -n "${2}p" | log_untag | sed -E 's/[|]at=[^|]*$//; s/[|]secs=[0-9]+([|]width=[0-9]+)?$//'; }
fw_measured() { ll_ev "$1" follow | sed -n "${2}p" | sed -nE 's/.*[|]secs=[0-9]+(([|]width=[0-9]+)?)[|]at=.*/secs\1/p'; }  # <root> <n> -> `secs`, then its width
fw_proof() { ll_ev "$1" proof | /usr/bin/grep -F '|kind=regression|' | /usr/bin/grep -F "|head=$2|"; }   # <root> <head>
fw_lock() { _follow_lock "$1/.bionic/docs/record/wave-x/run.log"; }                   # <root> -> the follower's lock
fw_idle() { ! _line_held_live "$(fw_lock "$1")" && ! kill -0 "$(cat "$1/.bionic/docs/record/wave-x/line/follow.log.pid" 2>/dev/null)" 2>/dev/null; }   # <root> -> no follower lives
fw_mine() {  # <root> — the follower's pid joins the world's, so the suite's end stops a run left going
  local p
  p="$(cat "$1/.bionic/docs/record/wave-x/line/follow.log.pid" 2>/dev/null)"
  [ -z "$p" ] || printf '%s\n' "$(own_pid "$p")" >> "$WORLD_ROOT/pids"
}
fw_said() { follow_said "$(ll_plan "$1")" "$1"; }

fw_sig fw-a; RF="$(fw_world)"; PF="$(ll_plan "$RF")"; HF0="$(ll_head "$RF")"; : > "$FW_SIG/hold"
ll_ready "$RF" T1 "$(ll_carrier)" >/dev/null; KF1="$(ll_cand "$RF" T1 "$HF0")"; ll_green "$RF" T1 "$KF1"
ll_pub "$RF" T1
expect_eq "(F-pre) T1 published at its candidate" "0:$KF1" "$LL_RC:$(ll_head "$RF")"
expect_true "(F1-pre) AC-33.7 the merge's publish starts no follower" fw_idle "$RF"
follow_ensure "$PF"; FE_RC=$?
expect_eq "(F1b) …and with no agent open and no task to start, a start after it does (rc 0)" "0" "$FE_RC"
expect_true "(F1) AC-2.1 …which runs at the published version" wait_for 30 fw_ran "$KF1"
fw_mine "$RF"
FW_HOLDER="$(cat "$(fw_lock "$RF")/holder" 2>/dev/null)"
expect_nonempty "(F1a) …holding the follower's lock" "$FW_HOLDER"
follow_ensure "$PF"; FE_RC=$?
ll_ready "$RF" T2 "$(ll_carrier)" >/dev/null; KF2="$(ll_cand "$RF" T2 "$KF1")"; ll_green "$RF" T2 "$KF2"
ll_pub "$RF" T2
expect_eq "(F2) AC-2.1 a second start (rc 1) and a second merge beside the live follower start none: one holder, one run" \
  "1|0:$KF2|$FW_HOLDER|$KF1" "$FE_RC|$LL_RC:$(ll_head "$RF")|$(cat "$(fw_lock "$RF")/holder" 2>/dev/null)|$(fw_runs)"
FW_AT="$(( $(stat -c %Y "$(fw_lock "$RF")/head" 2>/dev/null || stat -f %m "$(fw_lock "$RF")/head") + 7200 ))"
expect_eq "(F3) AC-2.2 AC-33.8 while it runs the report names the newest version, none proven, the version it runs at and its age on a pinned clock" \
  "newest ${KF2:0:8} · proven none · a whole run has the machine: the follower runs at ${KF1:0:8} (for 2h 0m)" "$(BIONIC_NOW_EPOCH="$FW_AT" fw_said "$RF")"
rm -f "$FW_SIG/hold"
expect_true "(F4-pre) the first version's result is written" wait_for 30 fw_has "$RF" follow 1
expect_eq "(F4) AC-2.2 the result names the version the run ran at, not the head the branch moved to" \
  "run/v1|ev=follow|head=$KF1|result=green|log=record/wave-x/follow-$KF1.log" "$(fw_follow "$RF" 1)"
expect_eq "(F5) AC-2.2 …and its green is the regression proof at that version, none at the moved head yet" "1|0" \
  "$(fw_proof "$RF" "$KF1" | awk 'END { print NR }')|$(ll_ev "$RF" follow | /usr/bin/grep -c "|head=$KF2|" || :)"
expect_eq "(F5a) …the result says how long the run held the machine, and the files at a time as the runner says them" "secs|width=1" "$(fw_measured "$RF" 1)"
FW_LOG="$RF/.bionic/docs/record/wave-x/follow-$KF1.log"
expect_eq "(F6) the log is a whole run's: head and dirty first, the command, the runner's Wall line, rc last" \
  "head=$KF1 dirty=0|command: tests/run.sh|1|rc=0" \
  "$(head -n 1 "$FW_LOG")|$(sed -n 2p "$FW_LOG")|$(/usr/bin/grep -c '^Wall: ' "$FW_LOG")|$(tail -n 1 "$FW_LOG")"
expect_eq "(F6a) …its run is recorded, so proof-add would read it, and each file's seconds sit beside it" \
  "$KF1 0|$(printf 'a.test.sh\t1')" \
  "$(proof_floor_run "$FW_LOG" "$PF" "$RF" | cut -d' ' -f2-)|$(cat "${FW_LOG%.log}.sec" 2>/dev/null)"
expect_true "(F7-pre) the follower goes on to the version the branch moved to, and ends" wait_for 30 fw_has "$RF" follow 2
expect_true "(F7-pre2) …and no follower lives once both are run" wait_for 10 fw_idle "$RF"
expect_eq "(F7) each version ran once, in order, and each green proves its own version" "$KF1 $KF2|1" \
  "$(fw_runs)|$(fw_proof "$RF" "$KF2" | awk 'END { print NR }')"
expect_eq "(F8) AC-2.2 the report: the newest version is the proven one" "newest ${KF2:0:8} · proven ${KF2:0:8} · green at ${KF2:0:8}" \
  "$(fw_said "$RF")"
FW_SHEET="$( cd "$RF" && CLAUDE_CODE_SESSION_ID="$WORLD_SID" CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO/payload" \
  bash "$BIONIC_HOOKS_DIR/session-poker.sh" sitrep "$PF" 2>&1 )"
expect_eq "(F9) AC-2.2 the situation report's sheet prints the same line" "newest ${KF2:0:8} · proven ${KF2:0:8} · green at ${KF2:0:8}" \
  "$(printf '%s\n' "$FW_SHEET" | sed -n 's/^tests\.versions: \(.*\) — .*/\1/p')"

fw_sig fw-b; RF5="$(fw_world)"; PF5="$(ll_plan "$RF5")"
fw_runner "$RF5" ci/check.sh project >/dev/null; HF5="$(ll_head "$RF5")"
printf 'regression-command: bash ci/check.sh\n' > "$RF5/.bionic/config.yaml"
follow_ensure "$PF5"; FE5_RC=$?; fw_mine "$RF5"
expect_true "(F10-pre) the follower's result is written" wait_for 30 fw_has "$RF5" follow 1
expect_eq "(F10) AC-2.5 with the project's own command set, that command ran at the version and bionic's runner never" \
  "0|$HF5||command: bash ci/check.sh" "$FE5_RC|$(fw_runs project)|$(fw_runs runner)|$(sed -n 2p "$RF5/.bionic/docs/record/wave-x/follow-$HF5.log")"
expect_eq "(F11) AC-2.5 …and its green proves the version" "run/v1|ev=follow|head=$HF5|result=green|log=record/wave-x/follow-$HF5.log|1" \
  "$(fw_follow "$RF5" 1)|$(fw_proof "$RF5" "$HF5" | awk 'END { print NR }')"
fw_names() {  # <root> -> per surface: `command`, `suite` or `-`
  local p; p="$(ll_plan "$1")"
  { bash "$REPO/payload/scripts/reader.sh" "$p" facts step0 2>&1 | /usr/bin/grep '^whole run: '
    line_quick_words "$p"
    ( cd "$1" && CLAUDE_CODE_SESSION_ID="$WORLD_SID" CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO/payload" \
      bash "$BIONIC_HOOKS_DIR/session-poker.sh" sitrep "$p" 2>&1 ) | /usr/bin/grep -E '^tests\.(versions|whole-run): '
  } | awk '{ c = index($0, "regression-command `bash ci/check.sh`") > 0; s = index($0, "whole suite") > 0
      w = w (w == "" ? "" : " ") (c && !s ? "command" : s && !c ? "suite" : "-") } END { print w }'
}
expect_eq "(F13) AC-21.1 with the project's own command set, the configuration and the proof of its run name that command, never the whole suite; bionic's runner is the whole suite" \
  "command command command command;suite suite suite suite" "$(fw_names "$RF5");$(fw_names "$RF")"

fw_sig fw-k; RK="$(fw_world)"; PK="$(ll_plan "$RK")"; HK="$(ll_head "$RK")"; : > "$FW_SIG/hold"
follow_ensure "$PK"; fw_mine "$RK"
expect_true "(F12-pre) a follower's run that never ends is under way" wait_for 30 fw_ran "$HK"
kill -TERM "$(cat "$RK/.bionic/docs/record/wave-x/line/follow.log.pid" 2>/dev/null)"
expect_true "(F12) a follower sent TERM leaves no process of its run alive within five seconds" wait_for 5 world_gone "$RK"
expect_eq "(F12a) …writes no result, so the version stays without one, and drops its lock" "0|0|idle" \
  "$(fw_n "$RK" follow)|$(fw_proof "$RK" "$HK" | awk 'END { print NR }')|$(fw_idle "$RK" && echo idle)"
rm -f "$FW_SIG/hold"

# THE TIMED RUN. fails-when: the timed run starts while a build row is open or a row active (FT1), or not once the build
# is quiet (FT3); it runs anything but the version's own tests/run.sh --timed (FT3); its result is not the timed proof at
# the version, or is a whole run's follow event (FT4, FT4a); it runs a second time at a version with a result (FT5, FT9);
# the release goes on over a proven version whose timed files have no green run (FT2, FT8), or is refused once they have
# one, or over prose landed past it (FT6, FT7); a red timed run starts a search for its break (FT9); a project's own
# command is read as owing it (FT10).
fw_drop() {  # <root> — the world's two build rows dropped: no build row open, none active
  local l; ll_planted "$1" || return 1; l="$(ll_log "$1")"
  printf 'run/v1|ev=drop|row=%s|why=fixture|at=2026-10-04T00:10:00Z\n' T1 T2 >> "$l" && seal_fixture "$(ll_plan "$1")" "$l"
}
fw_mark() {  # <root> — a committed test file whose header says timed
  ll_planted "$1" || return 1
  printf '#!/bin/bash\n# tests/t.test.sh — holds a clock against a limit.\n%s\n. "$(dirname "$0")/lib/assert.sh"\nfinish\n' "# $(printf timed)" > "$1/tests/t.test.sh"
  git -C "$1" add tests/t.test.sh && git -C "$1" commit -qm "fixture: a timed file"
}
fw_timed() { ll_ev "$1" proof | /usr/bin/grep -F '|kind=timed|' | /usr/bin/grep -F "|head=$2|" | log_untag | sed 's/|at=[^|]*$//'; }  # <root> <F>
fw_tdone() { [ -n "$(fw_timed "$1" "$2")" ]; }  # <root> <F> -> 0 once its timed result is written
fw_targs() { awk -v h="$2" '$1 == h { $1 = ""; sub(/^ /, ""); print ($0 == "" ? "-" : $0) }' "$FW_SIG/runner.args" 2>/dev/null | paste -sd'|' -; }  # <root> <version> -> the runner's arguments at each run there
fw_set() {  # <root> <key> <value> — the plan's header gains `<key>: <value>`, sealed
  local p; ll_planted "$1" || return 1; p="$(ll_plan "$1")"
  awk -v k="$2" -v v="$3" 'NR == 2 { print k ": " v } { print }' "$p" > "$p.t" && mv "$p.t" "$p" && seal_fixture "$p" "$(ll_log "$1")"
}
fw_judged() { fw_set "$1" rigor double; fw_set "$1" scale wave; fw_set "$1" base-sha "$2"; }  # <root> <commit> — what the judge of a release needs of its plan
fw_unp() { proof_unproven "$(ll_plan "$1")" "$1" "$2"; echo "rc=$?"; }  # <root> <head> -> the release's refusal, then rc=
fw_sig fw-t; RT="$(fw_world)"; fw_mark "$RT" >/dev/null; PT="$(ll_plan "$RT")"; HT="$(ll_head "$RT")"; fw_judged "$RT" "$HT"
follow_ensure "$PT"; fw_mine "$RT"
wait_for 30 fw_has "$RT" follow 1; wait_for 10 fw_idle "$RT"
follow_ensure "$PT"; FT_RC=$?
expect_eq "(FT1) AC-4.2 the version proven green while build rows are open: no timed run starts (rc 1), only the whole run ran there" \
  "1|-|0" "$FT_RC|$(fw_targs "$RT" "$HT")|$(fw_timed "$RT" "$HT" | awk 'END { print NR }')"
expect_regex "(FT2) AC-4.2 …and the release is refused over it, naming its timed files and when they run" \
  "^the version ${HT:0:8} is not proven: its timed files have no run at ${HT:0:8}; they run alone on a quiet machine once no build task is open, no task is active and no agent that writes to this run is open; .* rc=0 $" \
  "$(fw_unp "$RT" "$HT" | tr '\n' ' ')"
fw_drop "$RT"; follow_ensure "$PT"; FT_RC=$?; fw_mine "$RT"
expect_true "(FT3-pre) the build quiet, the timed run's result is written" wait_for 30 fw_tdone "$RT" "$HT"
wait_for 10 fw_idle "$RT"
expect_eq "(FT3) AC-4.2 the build quiet, the follower starts (rc 0) the version's own tests/run.sh --timed there, once" \
  "0|-|--timed" "$FT_RC|$(fw_targs "$RT" "$HT")"
expect_eq "(FT4) AC-4.2 its result is the timed proof at the version, owing nothing" \
  "run/v1|ev=proof|kind=timed|head=$HT|evidence=record/wave-x/timed-$HT.log|rc=0" "$(fw_timed "$RT" "$HT")"
FT_LOG="$RT/.bionic/docs/record/wave-x/timed-$HT.log"
expect_eq "(FT4a) …its log in the whole run's grammar, and no follow event for it" "head=$HT dirty=0|command: tests/run.sh --timed|rc=0|1" \
  "$(head -n 1 "$FT_LOG")|$(sed -n 2p "$FT_LOG")|$(tail -n 1 "$FT_LOG")|$(fw_n "$RT" follow)"
follow_ensure "$PT"; FT_RC=$?
expect_eq "(FT5) a version with a timed result gets no second timed run (rc 1)" "1|-|--timed" "$FT_RC|$(fw_targs "$RT" "$HT")"
expect_eq "(FT6) AC-4.2 the release is not refused over it (rc 1, no words)" "rc=1" "$(fw_unp "$RT" "$HT")"
printf '# notes\n' > "$RT/README.md"; git -C "$RT" add README.md; git -C "$RT" commit -qm "prose alone"; HT2="$(ll_head "$RT")"
follow_ensure "$PT"; FT_RC=$?
expect_eq "(FT7) prose landed past it: the version is proven by the same runs, nothing starts, and the release is not refused" \
  "1|rc=1|" "$FT_RC|$(fw_unp "$RT" "$HT2")|$(fw_targs "$RT" "$HT2")"
fw_sig fw-tr; RTR="$(fw_world)"; fw_mark "$RTR" >/dev/null; PTR="$(ll_plan "$RTR")"; HTR="$(ll_head "$RTR")"; fw_drop "$RTR"; fw_judged "$RTR" "$HTR"
: > "$FW_SIG/timed-red"; follow_ensure "$PTR"; fw_mine "$RTR"
expect_true "(FT8-pre) the whole run, then the timed run red: its result is written" wait_for 60 fw_tdone "$RTR" "$HTR"
expect_true "(FT8-idle) …and the follower that ran it has ended" wait_for 60 fw_idle "$RTR"
FT_U="$(fw_unp "$RTR" "$HTR")"
expect_eq "(FT8) AC-4.2 a red timed run is the timed proof owing its red files, and the release is refused" \
  "run/v1|ev=proof|kind=timed|head=$HTR|evidence=record/wave-x/timed-$HTR.log|rc=1|owed=t.test.sh|rc=0" "$(fw_timed "$RTR" "$HTR")|${FT_U##*$'\n'}"
expect_contains "(FT8b) …naming them" "its timed files ran red at ${HTR:0:8} on t.test.sh" "$FT_U"
rm -f "$FW_SIG/timed-red"; follow_ensure "$PTR"; FT_RC=$?
expect_eq "(FT9) …it is not run again (rc 1), and no break is searched for or written" "1|-|--timed|0" \
  "$FT_RC|$(fw_targs "$RTR" "$HTR")|$(fw_n "$RTR" break)"
printf 'regression-command: bash tests/run.sh\n' > "$RTR/.bionic/config.yaml"
expect_eq "(FT10) a project's own command owes no timed run, where the runner's does" "1|0" \
  "$(_follow_timed_owed "$RTR" "$HTR"; echo $?)|$(rm -f "$RTR/.bionic/config.yaml"; _follow_timed_owed "$RTR" "$HTR"; echo $?)"

section "§FOLLOW-ONCE: a version with a result, green or red, is never run again; no follower at regression: no (AC-2.3)"
# fails-when: a red result is not read as a result, so the red version runs again; a green version runs again; a
# version proven past by prose alone runs; the follower starts at regression: no.
fw_sig fw-c; RO="$(fw_world)"; PO="$(ll_plan "$RO")"; HO="$(ll_head "$RO")"; : > "$FW_SIG/red"
follow_ensure "$PO"; FO_RC=$?; fw_mine "$RO"
expect_true "(O1-pre) the red version's result is written and the follower ends" wait_for 30 fw_has "$RO" follow 1
wait_for 10 fw_idle "$RO"
expect_eq "(O1) a red run's result names its failing file and proves nothing" \
  "0|run/v1|ev=follow|head=$HO|result=red|log=record/wave-x/follow-$HO.log|red=r.test.sh|0" "$FO_RC|$(fw_follow "$RO" 1)|$(fw_proof "$RO" "$HO" | awk 'END { print NR }')"
rm -f "$FW_SIG/red"
follow_ensure "$PO"; FO_RC=$?
expect_eq "(O2) AC-2.3 the red version gets no second run, though it would pass now: nothing starts (rc 1), the count stays at one" \
  "1|$HO|1" "$FO_RC|$(fw_runs)|$(fw_n "$RO" follow)"
expect_eq "(O3) the report names the red and its file, nothing proven" "newest ${HO:0:8} · proven none · red at ${HO:0:8} on r.test.sh" \
  "$(fw_said "$RO")"
printf 'code\n' > "$RO/code.sh"; git -C "$RO" add code.sh; git -C "$RO" commit -qm "a code change"; HO2="$(ll_head "$RO")"
follow_ensure "$PO"; FO_RC=$?; fw_mine "$RO"
expect_true "(O4-pre) a new version is run: its result is written" wait_for 30 fw_has "$RO" follow 2
wait_for 10 fw_idle "$RO"
follow_ensure "$PO"; FO2_RC=$?
expect_eq "(O4) AC-2.3 the new version ran (rc 0) and, green, gets no second run (rc 1): two runs, one a version" \
  "0|1|$HO $HO2" "$FO_RC|$FO2_RC|$(fw_runs)"
printf '# notes\n' > "$RO/README.md"; git -C "$RO" add README.md; git -C "$RO" commit -qm "prose alone"
follow_ensure "$PO"; FO_RC=$?
expect_eq "(O5) a version past the proven one by prose alone is proven: nothing starts" "1|$HO $HO2" "$FO_RC|$(fw_runs)"
fw_sig fw-e; RON="$(fw_world)"; PON="$(ll_plan "$RON")"; HON="$(ll_head "$RON")"
awk 'NR == 2 { print "regression: no" } { print }' "$PON" > "$PON.t" && mv "$PON.t" "$PON" && seal_fixture "$PON" "$(ll_log "$RON")"
follow_ensure "$PON"; FO_RC=$?
expect_eq "(O7) at regression: no there is no follower: nothing starts, nothing runs, and the report says why" \
  "1||newest ${HON:0:8} · no follower: no whole suite runs (regression: no, Step 0)" "$FO_RC|$(fw_runs)|$(fw_said "$RON")"
awk '$0 != "regression: no"' "$PON" > "$PON.t" && mv "$PON.t" "$PON" && seal_fixture "$PON" "$(ll_log "$RON")"
follow_ensure "$PON"; FO_RC=$?; fw_mine "$RON"
expect_true "(O7a) …and the same world with the setting gone starts one, which runs its head" wait_for 30 fw_ran "$HON"
expect_eq "(O7b) …its start said so (rc 0)" "0" "$FO_RC"
wait_for 30 fw_idle "$RON"

section "§BREAK: after a red result the first merge where the file goes red is named in a break event and said as a fix owed; nothing is reverted, returned or moved (AC-3.1, AC-3.3)"
# fails-when: a merge other than the first red is named, or the red version runs again; the branch, a tree or a ref
# moves, a revert is made or a task returned; a red at the floor, on a declared debt or where it never ran names a merge,
# or one with no whole run below names none where the plan's base had it green (BK20 to BK22); the search walks the range
# instead of halving it, names the first red it probes, or runs each red file alone at a version (BK23); a helper runs
# git in, or writes under, a root no world planted (BK0).
bk_world() {  # [red] -> bk_base's world, proven at its head by its first whole run
  local r
  r="$(bk_base "$@")" && follow_ensure "$(ll_plan "$r")" && fw_mine "$r" && wait_for 30 fw_has "$r" follow 1 && wait_for 10 fw_idle "$r" \
    || maker_stop bk_world "its first whole run did not end"
  printf '%s' "$r"
}
bk_base() {  # [red] -> a world no whole run proved, its runner running each suite, b.test.sh reading lib/; red: c fails
  local r
  r="$(ll_world)" && fw_gone "$r" || maker_stop bk_world "no world"
  [ -z "${1:-}" ] || { printf 'echo "FAIL: c"; exit 1\n' > "$r/tests/c.test.sh"; cat > "$r/tests/e.test.sh"; } <<'BK_E'
cd "$(dirname "$0")/.." || exit 1
if grep -qs both lib/b.sh; then echo "FAIL: e reads lib"; echo; echo "e.test.sh: 0/1 passed, 1 failed"; exit 1; fi
echo; echo "e.test.sh: 1/1 passed, 0 failed"
BK_E
  cat > "$r/tests/run.sh" <<'BK_RUN'
#!/bin/bash
# This tool's grammar, which BIONIC_TEST_FOLLOW marks: a row a file, then Gating; its door --only runs the files named.
cd "$(dirname "$0")/.." || exit 1
printf '%s %s\n' "$(git rev-parse HEAD)" "$*" >> "$FW_SIG/door.calls"
[ "${1:-}" = --only ] && shift && set -- "${@/#/tests/}" || set -- tests/*.test.sh
f=""; p=0; for s in "$@"; do if o="$(bash "$s" 2>&1)"; then p=$((p + 1)); o=""; m='✓ PASS'; else f="$f ${s#tests/}"; m='✗ FAIL'; fi; printf '  %s  %s\n' "${s#tests/}" "$m"; [ -z "$o" ] || printf '%s\n' "$o"; done
set -- $f; printf 'Gating: %s passed, %s failed\n' "$p" "$#"
[ -z "$f" ] || { printf 'Failed:\n'; printf '    - %s\n' $f; exit 1; }
BK_RUN
  cat > "$r/tests/b.test.sh" <<'BK_B'
#!/bin/bash
cd "$(dirname "$0")/.." || exit 1
git rev-parse HEAD >> "$FW_SIG/b.runs"
if [ -e "$FW_SIG/always" ] || { [ -e lib/p.sh ] && [ -e lib/q.sh ]; } || grep -qs broken lib/b.sh; then
  echo "FAIL: b reads lib"; echo; echo "b.test.sh: 0/1 passed, 1 failed"; exit 1; fi
echo; echo "b.test.sh: 1/1 passed, 0 failed"
BK_B
  git -C "$r" add tests && git -C "$r" commit -qm "fixture: a runner and b reading lib/" || maker_stop bk_base "its fixture did not commit"
  printf '%s' "$r"
}
bk_land() {  # <root> <row> <file> <text> -> the row's commit merged --no-ff onto the branch and published: BK_M
  ll_planted "$1" || return 1
  git -C "$1" checkout -q -b "bk/$2" && mkdir -p "$1/${3%/*}" && printf '%s\n' "$4" > "$1/$3" && git -C "$1" add "$3" \
    && git -C "$1" commit -qm "$2: $3" && git -C "$1" checkout -q wave/x && git -C "$1" merge -q --no-ff -m "merge bk/$2 (land)" "bk/$2" \
    && BK_M="$(ll_head "$1")" && line_published_event "$(ll_plan "$1")" "row=$2" "commit=$BK_M" kind=queue by=- why=- >/dev/null
}
bk_red() { follow_ensure "$(ll_plan "$1")"; fw_mine "$1"; wait_for 60 fw_has "$1" follow "$2" && wait_for 30 fw_idle "$1"; }
bk_ev() { ll_ev "$1" "$2" | tail -1 | log_untag | sed 's/|at=[^|]*$//'; }   # <root> <event> -> its last, untimed
bk_f() { ll_field "$(bk_ev "$1" "$2")" "$3"; }
bk_of() { local e="$1" f s=""; shift; for f; do printf '%s%s' "$s" "$(ll_field "$e" "$f")"; s='|'; done; }   # <event> <field>... -> its fields, |-joined

bk_tree() { printf '%s %s %s' "$(git -C "$REPO" symbolic-ref -q HEAD)" "$(git -C "$REPO" rev-parse -q --verify HEAD)" "$(git -C "$REPO" for-each-ref --format='%(refname)' refs/heads/bk/ | paste -sd, -)"; }
BK_TREE="$(bk_tree)"; mkdir -p "$WORLD_ROOT/no-world"
BK_NO="$( cd "$WORLD_ROOT" && bk_land "" T9 lib/x.sh x 2>&1; echo "rc=$?" )"
BK_NO2="$( bk_land "$WORLD_ROOT/no-world" T9 lib/x.sh x 2>&1; echo "rc=$?" )"
expect_regex "(BK0-pre) the tree the suite runs from has a head to compare" ' [0-9a-f]{40} ' "$BK_TREE"
expect_eq "(BK0) a helper handed an empty root, or one no world planted, refuses it (rc 1) in its words and does nothing: the tree's branch, head and refs are as they were" \
  "landing-line-3: an empty root is no planted world, so nothing is done there|rc=1|landing-line-3: $WORLD_ROOT/no-world is no planted world, so nothing is done there|rc=1|$BK_TREE" \
  "$(printf '%s\n' "$BK_NO" | paste -sd'|' -)|$(printf '%s\n' "$BK_NO2" | paste -sd'|' -)|$(bk_tree)"
fw_sig bk-a; RK="$(bk_world)"; HK0="$(ll_head "$RK")"
bk_land "$RK" T1 lib/p.sh p; KK1="$BK_M"; bk_land "$RK" T2 lib/q.sh q; KK2="$BK_M"; bk_land "$RK" T3 lib/c.sh c; KK3="$BK_M"
BK_REFS="$(git -C "$RK" for-each-ref --format='%(refname) %(objectname)')|$(git -C "$RK" worktree list | awk 'END { print NR }')"
expect_true "(BK-pre) the red version's whole run ends and its search ends" bk_red "$RK" 2
expect_eq "(BK1) AC-3.1 T1 and T2 green alone and red together: the later merge is named, with its rows, test and red head" \
  "$KK2|T2|b.test.sh|$KK3" "$(bk_of "$(bk_ev "$RK" break)" merge rows test head)"
expect_eq "(BK2) …its log shows the test failing, and the event holds no revert and no reason" "1|||0" \
  "$(/usr/bin/grep -c '^FAIL: b reads lib' "$(bk_f "$RK" break log)")|$(bk_f "$RK" break revert)|$(bk_f "$RK" break why)|$(bk_ev "$RK" break | /usr/bin/grep -c 'revert=')"
expect_eq "(BK3) AC-3.3 nothing is reverted: the head, every ref, the tree list and the checkout are as they were, no task returned, no revert begun" \
  "$KK3|$BK_REFS||0|0|0" "$(ll_head "$RK")|$(git -C "$RK" for-each-ref --format='%(refname) %(objectname)')|$(git -C "$RK" worktree list | awk 'END { print NR }')|$(git -C "$RK" status --porcelain)|$(fw_n "$RK" returned)|$(for t in $(git -C "$RK" worktree list --porcelain | sed -n 's/^worktree //p'); do git -C "$t" rev-parse -q --verify REVERT_HEAD; done | awk 'END { print NR }')|$(git -C "$RK" rev-list --count "$KK3..HEAD")"
expect_eq "(BK4) b ran at the proven version, then each merge in order to the first red; the red version once, by the whole run" \
  "$HK0 $KK3 $HK0 $KK1 $KK2" "$(fw_runs b)"
expect_eq "(BK5) the red version has no proof, and the follower ran nothing after it" "red|0|2" \
  "$(bk_f "$RK" follow result)|$(fw_proof "$RK" "$KK3" | awk 'END { print NR }')|$(fw_n "$RK" follow)"

fw_sig bk-b; RK2="$(bk_world)"; HC0="$(ll_head "$RK2")"
bk_land "$RK2" T1 lib/b.sh broken; KC1="$BK_M"; bk_land "$RK2" T2 lib/b.sh "broken again"; KC2="$BK_M"
bk_red "$RK2" 2
expect_eq "(BK7) AC-3.1 two merges red alone: the first is named, and the head, the checkout and every tree are as they were" \
  "$KC1|T1|$KC2||0|0" "$(bk_of "$(bk_ev "$RK2" break)" merge rows)|$(ll_head "$RK2")|$(git -C "$RK2" status --porcelain)|$(for t in $(git -C "$RK2" worktree list --porcelain | sed -n 's/^worktree //p'); do git -C "$t" rev-parse -q --verify REVERT_HEAD; done | awk 'END { print NR }')|$(fw_n "$RK2" returned)"
expect_eq "(BK8) AC-3.3 …and one alert names the test, the rows, the merge and the act owed, and no revert" "1|0" \
  "$(line_break_said "$(bk_ev "$RK2" break)" | /usr/bin/grep -c "^b.test.sh red since T1 ${KC1:0:12}, green at ${HC0:0:12}: open a fix task for its change$")|$(line_break_said "$(bk_ev "$RK2" break)" | /usr/bin/grep -ci revert)"

fw_sig bk-c; RK3="$(bk_world)"; HK3="$(ll_head "$RK3")"; : > "$FW_SIG/always"; bk_land "$RK3" T1 lib/c.sh c; bk_red "$RK3" 2
expect_eq "(BK9) AC-3.1 red at the proven version too: the test's own fault, said, no merge named, nothing moved" "fault|-|$BK_M|0|1" \
  "$(bk_of "$(bk_ev "$RK3" break)" why merge)|$(ll_head "$RK3")|$(fw_n "$RK3" returned)|$(line_break_said "$(bk_ev "$RK3" break)" | /usr/bin/grep -c "${HK3:0:12}.*own fault")"

fw_sig bk-d; RK4="$(bk_world)"; HK4="$(ll_head "$RK4")"
_wt_debt_write "$(line_record "$(ll_plan "$RK4")")" d1 T1 wt/T1 "$HK4" b.test.sh T9 && bk_land "$RK4" T1 lib/b.sh broken && bk_red "$RK4" 2
expect_eq "(BK10) a red on a declared debt is read as one, its break event saying so and owed by the debt alone, takes nothing out and runs nothing more; the version stays unproven" \
  "1|debt|1|0|$BK_M|$HK4 $BK_M|0" "$(/usr/bin/grep -c 'b.test.sh red is a declared debt' "$RK4/.bionic/docs/record/wave-x/line/follow.log")|$(bk_f "$RK4" break why)|$(follow_owed "$(ll_plan "$RK4")" "" debt | awk 'END { print NR }')|$(follow_owed "$(ll_plan "$RK4")" | awk 'END { print NR }')|$(ll_head "$RK4")|$(fw_runs b)|$(fw_proof "$RK4" "$BK_M" | awk 'END { print NR }')"

bk_brk() { ll_ev "$1" break | /usr/bin/grep -F "|test=$3|" | /usr/bin/grep -F "|head=$2|" | log_untag | sed 's/|at=[^|]*$//'; }  # <root> <head> <test>
bk_probes() {  # <root> <suite> -> `<commit>:<result>` of each verdict the search recorded for it, in order
  ll_ev "$1" verdict | /usr/bin/grep -F "|suite=$2|" | awk -F'|' '{ for (i = 1; i <= NF; i++) { if ($i ~ /^commit=/) c = substr($i, 8); if ($i ~ /^result=/) r = substr($i, 8) } printf "%s%s:%s", s, c, r; s = " " }'
}
fw_sig bk-e; RK5="$(bk_world red)"; HK5="$(ll_head "$RK5")"
bk_land "$RK5" T1 tests/d.test.sh 'exit 1'; KE1="$BK_M"; bk_land "$RK5" T2 lib/b.sh "broken both"; KE2="$BK_M"
bk_land "$RK5" T3 lib/c.sh c; KE3="$BK_M"; bk_red "$RK5" 2
BK_SAID="$(cat "$RK5/.bionic/docs/record/wave-x/line/follow.log" 2>/dev/null)"
expect_eq "(BK11-pre) the earlier whole run is red in c.test.sh alone, so it proves nothing; the head's is red in four files"   "red|c.test.sh|0|b.test.sh,c.test.sh,d.test.sh,e.test.sh"   "$(ll_field "$(fw_follow "$RK5" 1)" result)|$(ll_field "$(fw_follow "$RK5" 1)" red)|$(fw_proof "$RK5" "$HK5" | awk 'END { print NR }')|$(ll_field "$(fw_follow "$RK5" 2)" red)"
expect_eq "(BK11) AC-3.1 b green in an earlier whole run red in another file, red at the head: the first merge it goes red at is named"   "$KE2|T2|$KE3" "$(bk_of "$(bk_brk "$RK5" "$KE3" b.test.sh,e.test.sh)" merge rows head)"
expect_eq "(BK12) …b ran at that run's version, then each merge in order to the first red" "$HK5 $KE3 $HK5 $KE1 $KE2" "$(fw_runs b)"
expect_eq "(BK13) two files one merge broke are named in one break event" "1|b.test.sh,e.test.sh"   "$(ll_ev "$RK5" break | /usr/bin/grep -cF "|merge=$KE2|")|$(ll_field "$(ll_ev "$RK5" break | /usr/bin/grep -F "|merge=$KE2|")" test)"
expect_eq "(BK14) a file red in every earlier whole run names no merge, in one break event at its first red run, and the search says why at each run" \
  "none|-|1|2|1" "$(bk_of "$(bk_brk "$RK5" "$HK5" c.test.sh)" why merge)|$(ll_ev "$RK5" break | /usr/bin/grep -cF '|test=c.test.sh|')|$(printf '%s\n' "$BK_SAID" | /usr/bin/grep -c "^follow: c.test.sh — no merge named: no earlier whole run passed it$")|$(line_break_said "$(bk_brk "$RK5" "$HK5" c.test.sh)" | /usr/bin/grep -c "^c.test.sh red at ${HK5:0:12}, no merge named: no earlier whole run passed it; open a fix task for the test$")"
expect_eq "(BK15) AC-3.1 a file red at the merge that adds it, which the earlier run never held: that merge is named, and d ran nowhere it was not" \
  "$KE1|T1|$KE1:red" "$(bk_of "$(bk_brk "$RK5" "$KE3" d.test.sh)" merge rows)|$(bk_probes "$RK5" d.test.sh)"

fw_sig bk-j; RJ="$(bk_world)"; HJ0="$(ll_head "$RJ")"; KJ=("$HJ0"); bk_land "$RJ" T1 tests/f.test.sh '! grep -qs broken lib/f.sh'; KJ[1]="$BK_M"
for i in 2 3 4 5 6 7 8; do f="lib/x$i.sh"; [ "$i" != 5 ] || f=lib/f.sh; [ "$i" != 6 ] || f=lib/b.sh; bk_land "$RJ" "T$i" "$f" broken; KJ[i]="$BK_M"; done
: > "$FW_SIG/door.calls"; bk_red "$RJ" 2
expect_eq "(BK23) AC-25.1 eight merges, b broken at the sixth and f, which the first added, at the fifth: each break names its merge and the green before it" \
  "${KJ[6]}|T6|${KJ[5]}|${KJ[5]}|T5|${KJ[4]}" "$(bk_of "$(bk_brk "$RJ" "${KJ[8]}" b.test.sh)" merge rows green)|$(bk_of "$(bk_brk "$RJ" "${KJ[8]}" f.test.sh)" merge rows green)"
expect_eq "(BK23a) …the range halved: b ran four times, at the proven version and the fourth, sixth and fifth merges, and f three" \
  "$HJ0:green ${KJ[4]}:green ${KJ[6]}:red ${KJ[5]}:green|${KJ[4]}:green ${KJ[6]}:red ${KJ[5]}:red" "$(bk_probes "$RJ" b.test.sh)|$(bk_probes "$RJ" f.test.sh)"
expect_eq "(BK23b) …one call of the door at each probed version, with both files once f is there" \
  "$HJ0:1 ${KJ[4]}:2 ${KJ[6]}:2 ${KJ[5]}:2" "$(awk '$2 == "--only" { printf "%s%s:%s", s, $1, NF - 2; s = " " }' "$FW_SIG/door.calls")"
expect_eq "(BK23c) …and the words name the pair proved" "b.test.sh red since T6 ${KJ[6]:0:12}, green at ${KJ[5]:0:12}: open a fix task for its change" \
  "$(line_break_said "$(bk_brk "$RJ" "${KJ[8]}" b.test.sh)")"
bk_land "$RJ" T9 sub/a.test.sh 'echo "a.test.sh: 0/1 passed, 1 failed"; exit 1'; KJ[9]="$BK_M"; bk_land "$RJ" T10 lib/y.sh y
expect_eq "(BK24) a suite outside tests/ searched beside its namesake there is run itself, not by the door" "sub/a.test.sh ${KJ[9]}|a.test.sh $BK_M" \
  "$(cd "$RJ" && line_break_find "$(ll_plan "$RJ")" "$BK_M" - sub/a.test.sh a.test.sh 2>/dev/null | cut -d' ' -f1,3 | paste -sd'|' -)"

fw_sig bk-f; RB="$(bk_base)"; HB0="$(ll_head "$RB")"; fw_set "$RB" base-sha "$HB0"
bk_land "$RB" T1 lib/p.sh p; KB1="$BK_M"; bk_land "$RB" T2 lib/q.sh q; KB2="$BK_M"
expect_true "(BK20-pre) the run's first whole run ends red and its search ends" bk_red "$RB" 1
expect_eq "(BK20) AC-3.1 a red in a run's first whole run, at the setting that follows the merges, names its merge: b ran at the red version, then at the base and the merge before" \
  "$KB2|T2|b.test.sh|$KB2|$KB2 $HB0 $KB1|$HB0:green $KB1:green" \
  "$(bk_of "$(bk_ev "$RB" break)" merge rows test head)|$(fw_runs b)|$(bk_probes "$RB" b.test.sh)"
expect_eq "(BK20a) …and the search said its cost in the line it starts with" "1" \
  "$(/usr/bin/grep -c "^follow: b.test.sh — searched from the run's base ${HB0:0:12}: at most 2 runs of b.test.sh, one there and one at each commit past it$" "$RB/.bionic/docs/record/wave-x/line/follow.log")"
fw_sig bk-h; RB2="$(bk_base)"; HB2="$(ll_head "$RB2")"; fw_set "$RB2" base-sha "$HB2"; : > "$FW_SIG/always"
bk_land "$RB2" T1 lib/c.sh c; KB21="$BK_M"; bk_red "$RB2" 1
expect_eq "(BK21) AC-3.1 a file red at the run's base too: the test's own, said with the base named, no merge named, nothing moved" \
  "base|-|$HB2|$KB21|$KB21 $HB2|0|1" \
  "$(bk_of "$(bk_ev "$RB2" break)" why merge floor)|$(ll_head "$RB2")|$(fw_runs b)|$(fw_n "$RB2" returned)|$(line_break_said "$(bk_ev "$RB2" break)" | /usr/bin/grep -c "^b.test.sh red at the run's base ${HB2:0:12} too: the test's own fault; open a fix task for the test$")"
fw_sig bk-i; RB3="$(bk_base)"; HB3="$(ll_head "$RB3")"; fw_set "$RB3" base-sha "$HB3"; : > "$FW_SIG/always"; bk_red "$RB3" 1
expect_eq "(BK22) a first whole run at the base itself, red: the test's own at the base, run nowhere again" \
  "base|-|$HB3|$HB3|$HB3" "$(bk_of "$(bk_ev "$RB3" break)" why merge floor head)|$(fw_runs b)"
bk_land "$RB3" T1 lib/c.sh c; KB31="$BK_M"; bk_red "$RB3" 2
expect_eq "(BK22a) …a later red reads the base's red whole run, runs nothing at the base, and writes no second break" \
  "1|$HB3 $KB31" "$(fw_n "$RB3" break)|$(fw_runs b)"

# A PROJECT'S OWN WORDS. fails-when: a red log naming no file in the grammar writes no break, or not what finding its
# merge would take (BK16); a whole run starts at a merge unasked (BK16a); a probe judged only in this tool's grammar
# names no merge (BK17); a file probed where the version lacks it (BK18); a second red run writes its break again (BK19).
bk_kit() {  # [gating] -> a proven world whose --only runner speaks its own words, its suites reading lib/g.sh; gating:
  # a regression-command printing the grammar's failures alone
  local r
  r="$(ll_world)" && fw_gone "$r" && git -C "$r" rm -q tests/a.test.sh tests/b.test.sh && mkdir -p "$r/tests" "$r/ci" || maker_stop bk_kit "no world"
  cat > "$r/tests/run.sh" <<'BK_KIT'
#!/bin/bash
cd "$(dirname "$0")" || exit 1
printf '%s %s\n' "$(git rev-parse HEAD)" "${2:-all}" >> "$FW_SIG/kit.runs"
if [ "${1:-}" = --only ]; then set -- "${2:?}"; else set -- ./*.test.sh; fi
rc=0; for s in "$@"; do bash "$s" || rc=1; done; exit $rc
BK_KIT
  bk_suite greet > "$r/tests/greet.test.sh"
  cat > "$r/ci/gating.sh" <<'BK_GATING'
#!/bin/bash
cd "$(dirname "$0")/.." || exit 1
p=0; f=""; for s in tests/*.test.sh; do if bash "$s"; then p=$((p + 1)); else f="$f $s"; fi; done
set -- $f; printf 'Gating: %s passed, %s failed\n' "$p" "$#"
[ -z "$f" ] || { printf 'Failed:\n'; printf '    - %s\n' $f; exit 1; }
BK_GATING
  [ -z "${1:-}" ] || printf 'regression-command: bash ci/gating.sh\n' > "$r/.bionic/config.yaml"
  git -C "$r" add tests ci && git -C "$r" commit -qm "fixture: a project of its own words" || maker_stop bk_kit "its fixture did not commit"
  follow_ensure "$(ll_plan "$r")" && fw_mine "$r" && wait_for 30 fw_has "$r" follow 1 && wait_for 10 fw_idle "$r" \
    || maker_stop bk_kit "its first whole run did not end"
  printf '%s' "$r"
}
bk_suite() {  # <name> -> a suite noting each version it runs at, red in its own words once lib/g.sh says broken
  printf 'cd "$(dirname "$0")/.." || exit 1\ngit rev-parse HEAD >> "$FW_SIG/%s.runs"\n' "$1"
  printf 'if grep -qs broken lib/g.sh; then echo "%s: FAIL"; exit 1; fi\necho "%s: ok"\n' "$1" "$1"
}
bk_whole() { awk '$2 == "all" { printf "%s%s", s, $1; s = " " }' "$FW_SIG/kit.runs" 2>/dev/null; }   # -> where the whole command ran

fw_sig bk-w; RW="$(bk_kit)"; HW0="$(ll_head "$RW")"
bk_land "$RW" T1 lib/a.sh a; KW1="$BK_M"; bk_land "$RW" T2 lib/b.sh b; KW2="$BK_M"
bk_land "$RW" T3 lib/g.sh broken; KW3="$BK_M"; bk_land "$RW" T4 lib/d.sh d; KW4="$BK_M"
expect_true "(BK16-pre) the red version's whole run ends" bk_red "$RW" 2
BK_W="finding its merge takes a whole run at each merge since the whole run at ${HW0:0:12}, 4 of them; not started"
expect_eq "(BK16) AC-25.2 a runner of its own words red, naming no file: one break with no merge, saying what finding it would take" \
  "red|tests/run.sh|-|none|tests/run.sh|$KW4|$BK_W" "$(bk_of "$(bk_ev "$RW" follow)" result red)|$(bk_of "$(bk_ev "$RW" break)" merge why test head said)"
expect_eq "(BK16a) AC-25.2 …and no search started: the whole command ran at the proven version and the head alone" "$HW0 $KW4" "$(bk_whole)"
expect_eq "(BK16c) AC-3.2 …and the tick owes it as a fix, in these words" "1|tests/run.sh red at ${KW4:0:12}, no merge named: $BK_W; open a fix task for the test" \
  "$(follow_owed "$(ll_plan "$RW")" | awk 'END { print NR }')|$(line_break_said "$(bk_ev "$RW" break)")"
BK_OWED="$(follow_owed "$(ll_plan "$RW")")"
bk_land "$RW" T5 lib/e.sh e; KW5="$BK_M"; bk_red "$RW" 3
expect_eq "(BK19) a second red run while it stays red: no second break event, the break the tick owes as it was, and the command run at no merge again" \
  "red|1|$BK_OWED|$HW0 $KW4 $KW5" "$(bk_f "$RW" follow result)|$(fw_n "$RW" break)|$(follow_owed "$(ll_plan "$RW")")|$(bk_whole)"

fw_sig bk-g; RG="$(bk_kit gating)"; HG0="$(ll_head "$RG")"
bk_land "$RG" T1 lib/a.sh a; KG1="$BK_M"; bk_land "$RG" T2 tests/h.test.sh "$(bk_suite h)"; KG2="$BK_M"
bk_land "$RG" T3 lib/g.sh broken; KG3="$BK_M"; bk_land "$RG" T4 lib/d.sh d; KG4="$BK_M"
bk_red "$RG" 2
expect_eq "(BK17) AC-3.1 a command printing the grammar's failures and no line for a pass, broken in the third of four merges: the files are named and so is the third merge" \
  "greet.test.sh,h.test.sh|$KG3|T3|greet.test.sh,h.test.sh|1" \
  "$(bk_f "$RG" follow red)|$(bk_of "$(bk_ev "$RG" break)" merge rows test)|$(fw_n "$RG" break)"
expect_eq "(BK17a) …greet ran alone at the whole run's version, green in its own words, then at the middle merge and the next" \
  "$HG0 $KG4 $HG0 $KG2 $KG3|$HG0:green $KG2:green $KG3:red" "$(fw_runs greet)|$(bk_probes "$RG" greet.test.sh)"
expect_eq "(BK18) AC-3.1 a file the second merge added and the third broke: it ran at the head's whole run, then at the merge that added it and the next" \
  "$KG4 $KG2 $KG3|$KG2:green $KG3:red" "$(fw_runs h)|$(bk_probes "$RG" h.test.sh)"

section "§FOLLOW-END: a whole run is due once a batch of versions stands past the newest result, or at end once the last build task has merged; it starts with no writer of the run open on a quiet machine, and its red names its merge (AC-20.1, AC-20.2, AC-20.3, AC-20.4, AC-33.4, AC-33.7)"
# fails-when: the count runs from the newest green, so a fix past a red is never offered (HD3); a prose commit holds
# starts nobody can end (HD6); the hold outlives the result (HD4, HD5); a run starts beside a researcher of another
# session, a roster nobody can read, a ready task or a busy machine (HD7 to HD12). At regression: end a whole run starts while a build task is open, none once the last has merged, or a
# second at that version; the report says the follower
# is not started where the whole run waits on the last build task; the facts show the scale default over end; a red at
# the end names no merge, or the release goes on over an unproven version.
fw_card() { bash "$REPO/payload/scripts/reader.sh" "$(ll_plan "$1")" facts step0 2>&1 | /usr/bin/grep -E '^(regression|whole run): ' | paste -sd' ' -; }   # <root>
fw_late() { ( POKER_RUN_PLAN="$(ll_plan "$1")" REPO_REAL="$1"; . "$BIONIC_HOOKS_DIR/poker/tick.sh"; tick_late proven; echo $? ); }   # <root> -> 0 late
fw_sig fe-a; RE="$(fw_world)"; PE="$(ll_plan "$RE")"; HE0="$(ll_head "$RE")"; fw_set "$RE" regression end; fw_judged "$RE" "$HE0"
follow_ensure "$PE"; FE_RC=$?
expect_eq "(FE1) AC-20.1 at regression: end with both build tasks open nothing starts (rc 1), nothing runs, the report says what the whole run waits for, not late" \
  "1||newest ${HE0:0:8} · proven none · the follower not started; the whole suite runs alone on a quiet machine once the last build task has merged and no agent that writes to this run is open (regression: end, Step 0)|1" \
  "$FE_RC|$(fw_runs)|$(fw_said "$RE")|$(fw_late "$RE")"
expect_regex "(FE1a) AC-20.3 …and the release is refused over the unproven version, saying when it runs" \
  "^the version ${HE0:0:8} is not proven: .*the whole suite runs alone on a quiet machine once the last build task has merged and no agent that writes to this run is open \(regression: end, Step 0\); .*ask again once it has run rc=0 \$" \
  "$(fw_unp "$RE" "$HE0" | tr '\n' ' ')"
expect_eq "(FE2) AC-20.4 AC-19.2 the first step's facts show the setting, where a plan that sets nothing owes whole runs and shows not declared" \
  "regression: end · from the plan whole run: the whole suite runs alone on a quiet machine once the last build task has merged and no agent that writes to this run is open|regression: 10 · not declared whole run: the whole suite runs alone on a quiet machine: at 10 unproven merges no new task starts until it has run; sooner, when no agent that writes to this run is open and no task can start" \
  "$(fw_card "$RE")|$(fw_card "$RF")"
fw_head() {  # <plan> <scale> <regression|-> — both lines set, sealed
  awk -v s="$2" -v v="$3" '/^---$/ { d++ } d == 1 && /^(scale|regression):/ { next } { print } NR == 1 { print "scale: " s; if (v != "-") print "regression: " v }' \
    "$1" > "$1.t" && mv "$1.t" "$1" && seal_fixture "$1" "$(run_log "$1")"
}
fw_facts() { bash "$REPO/payload/scripts/reader.sh" "$1" facts step0 2>&1; }   # <plan>
fw_sig fe-g; RZ="$(fw_world)"; PZ="$(ll_plan "$RZ")"; FZ=""
for z in task=- wave=- epic=- wave=yes wave=no wave=end wave=3; do   # <scale>=<line|->
  fw_head "$PZ" "${z%=*}" "${z#*=}"
  s="$(fw_facts "$PZ" | sed -n 's/^regression: \([a-z0-9]*\).*/\1/p')"
  follow_hold "$PZ"
  FZ="$FZ $s>${FOLLOW_BATCH:-}"
done
expect_eq "(FE2b) AC-19.1 a plan with no line, at each scale, and a plan stating each value: the configuration's facts and the follower name the same setting" \
  "10>10 10>10 10>10 yes>10 no>no end>end 3>3" "${FZ# }"
fw_head "$PZ" task -; FZ0="$(fw_facts "$PZ" | /usr/bin/grep '^regression: ')"
fw_head "$PZ" task end; FZ1="$(fw_facts "$PZ" | /usr/bin/grep '^regression: ')"
expect_eq "(FE2c) AC-19.2 the configuration's facts of a plan with no line say ten, not declared, and never the scale's word; a plan's end is from the plan" \
  "regression: 10 · not declared;regression: end · from the plan" "$FZ0;$FZ1"
fw_sig fe-a
ll_ready "$RE" T1 "$(ll_carrier)" >/dev/null; KE1="$(ll_cand "$RE" T1 "$HE0")"; ll_green "$RE" T1 "$KE1"; ll_pub "$RE" T1
follow_ensure "$PE"; FE_RC=$?
expect_eq "(FE3) AC-20.1 T1 merged and T2 open: the merge's publish and a start after it run nothing (rc 1)" "0:$KE1|1|" \
  "$LL_RC:$(ll_head "$RE")|$FE_RC|$(fw_runs)"
ll_ready "$RE" T2 "$(ll_carrier)" >/dev/null; KE2="$(ll_cand "$RE" T2 "$KE1")"; ll_green "$RE" T2 "$KE2"; ll_pub "$RE" T2
fw_agent "$RE" bld-e; follow_ensure "$PE"; FE_RC=$?; fw_gone "$RE"; follow_ensure "$PE"
expect_eq "(FE4a) AC-33.7 the last build task merged with a builder of this run open starts nothing (rc 1); the builder gone, a start does (rc 0)" "1|0" "$FE_RC|$?"
expect_true "(FE4-pre) AC-20.1 …the whole run at the last build task's version" wait_for 30 fw_ran "$KE2"
fw_mine "$RE"
expect_true "(FE4-pre2) …whose result is written, and the follower ends" wait_for 30 fw_has "$RE" follow 1
wait_for 10 fw_idle "$RE"
follow_ensure "$PE"; FE_RC=$?
expect_eq "(FE4) AC-20.1 one whole run, at the last version alone, proves it, and a start after it runs nothing (rc 1), late" \
  "0:$KE2|$KE2|1|1|newest ${KE2:0:8} · proven ${KE2:0:8} · green at ${KE2:0:8}|0" \
  "$LL_RC:$(ll_head "$RE")|$(fw_runs)|$(fw_proof "$RE" "$KE2" | awk 'END { print NR }')|$FE_RC|$(fw_said "$RE")|$(fw_late "$RE")"
fw_sig fe-c; RX="$(bk_base)"; HX0="$(ll_head "$RX")"; fw_set "$RX" regression end; fw_set "$RX" base-sha "$HX0"
bk_land "$RX" T1 lib/p.sh p; KX1="$BK_M"
follow_ensure "$(ll_plan "$RX")"; FX_RC=$?
expect_eq "(FE6) AC-20.3 a world whose base no whole run proved, set to end: T1 merged, T2 open, nothing runs (rc 1) and the release is refused" \
  "1|0|rc=0" "$FX_RC|$(fw_n "$RX" follow)|$(fw_unp "$RX" "$KX1" | tail -n 1)"
bk_land "$RX" T2 lib/q.sh q; KX2="$BK_M"
expect_true "(FE7-pre) the last merged, the run's first whole run ends red and its search ends" bk_red "$RX" 1
expect_eq "(FE7) AC-20.3 the red at the end names the merge that broke it, searched from the run's base over every merge since, and says its cost when it starts" \
  "$KX2|T2|b.test.sh|$KX2|$KX2 $HX0 $KX1|1" \
  "$(bk_of "$(bk_ev "$RX" break)" merge rows test head)|$(fw_runs b)|$(/usr/bin/grep -c "^follow: b.test.sh — searched from the run's base ${HX0:0:12}: at most 2 runs of b.test.sh, one there and one at each commit past it$" "$RX/.bionic/docs/record/wave-x/line/follow.log")"
expect_regex "(FE8) AC-20.3 …and the release is refused over the red version" "^the version ${KX2:0:8} is not proven: .* rc=0 \$" \
  "$(fw_unp "$RX" "$KX2" | tr '\n' ' ')"
fw_top() { ls "$BIONIC_GATE_DIR/requests" 2>/dev/null | awk '/^[0-9]+$/ && $1 + 0 > m { m = $1 + 0 } END { print m + 0 }'; }   # -> the newest request's number
fw_ten() {  # <root> <n> -> <n> versions of code on the branch
  local i=0; while [ "$i" -lt "$2" ]; do i=$((i + 1)); echo >> "$1/v.sh"; git -C "$1" add v.sh; git -C "$1" commit -qm v; done
}
fw_hold() { follow_hold "$(ll_plan "$1")"; printf '%s|%s|%s' "$?" "${FOLLOW_HOLD:-}" "${FOLLOW_STOOD:-}"; }   # <root> -> held 0|due or running|versions unproven
fw_ready() { ( bionic_need fill.sh fill_ready_tagged; fill_ready_tagged "$(ll_plan "$1")" | tr '\t\n' ': ' ); }   # <root> -> each ready task
fw_task() {  # <root> <id> — a build task nobody has started
  local p; ll_planted "$1" || return 1; p="$(ll_plan "$1")"
  printf '| %s | 4 | build | the fix | — | 10 | REQ-1 | %s.txt | — |\n' "$2" "$2" >> "$p" && seal_fixture "$p" "$(ll_log "$1")"
}
fw_go() { follow_ensure "$(ll_plan "$1")"; FE_RC=$?; [ "$FE_RC" != 0 ] || fw_mine "$1"; printf '%s|%s' "$FE_RC" "$(fw_runs)"; }   # <root> -> the start's rc|the versions run
fw_sig fe-q; RQ="$(fw_world)"; PQ="$(ll_plan "$RQ")"; fw_set "$RQ" base-sha "$(ll_head "$RQ")"; fw_task "$RQ" T3; fw_ten "$RQ" 9
expect_eq "(HD1) AC-33.4 nine versions past the plan's base read nine: starts are free and the task is ready" "1||9|T3:w " "$(fw_hold "$RQ")|$(fw_ready "$RQ")"
expect_eq "(HD7) AC-33.7 …no batch and no agent open, but a task can start: no run does (rc 1)" "1|" "$(fw_go "$RQ")"
fw_ten "$RQ" 1; HQ="$(ll_head "$RQ")"
expect_eq "(HD2) AC-33.4 AC-33.6 ten read ten: a whole run is due and no task is ready" "0|due|10|" "$(fw_hold "$RQ")|$(fw_ready "$RQ")"
fw_agent "$RQ" bld-q
expect_eq "(HD8) AC-33.7 due, a builder of this run with no task open in another session: nothing starts (rc 1)" "1|" "$(fw_go "$RQ")"
expect_contains "(HD8a) AC-33.8 …and the report says a run is due, the count and who is open" \
  "the follower not started; a whole run is due: 10 merges stand unproven; it starts once these agents have ended: bld-q" "$(fw_said "$RQ")"
fw_tick() { ( SCHED_PLAN="$(ll_plan "${1:-$RQ}")" REPO_REAL="${1:-$RQ}" BIONIC_WATCH_OWED="$FW_SIG/owed"; : > "$BIONIC_WATCH_OWED"
  . "$BIONIC_HOOKS_DIR/poker/tick.sh"; say() { echo "$1"; }; clean() { echo "$1"; }; tick_follow; cat "$BIONIC_WATCH_OWED" ) 2>&1 | tr '\t\n' '  '; }
expect_regex "(HD8b) tick and watch name it" "^BUSY bld-q — .*ended: bld-q BUSY bld-q holds .*ListAgents " "$(fw_tick)"
fw_gone "$RQ"; chmod 000 "$RQ/.bionic/tmp/roster-$FW_SID.state"
expect_eq "(HD9) AC-33.7 a roster nobody can read counts as an agent open: nothing starts (rc 1), and it is named" "1||1" \
  "$(fw_go "$RQ")|$(fw_said "$RQ" | /usr/bin/grep -c "roster-$FW_SID.state (cannot be read)")"
fw_gone "$RQ"
# fails-when: a builder that ended with its work not landed no longer holds the run, or is said to be at work.
fw_agent "$RQ" bld-q; printf 'turn-end/v1|at=2026-10-05T00:00:00Z|name=bld-q|agent_id=a-bld-q|state=MET\n' >> "$RQ/.bionic/tmp/roster-$FW_SID.state"
expect_regex "(HD9a) a builder ended, its work not landed: held, named" "^BUSY bld-q — .*landed or .*: bld-q BUSY bld-q ended, " "$(fw_tick)"
fw_gone "$RQ"
expect_eq "(HD10) AC-33.7 no agent open, the machine over what the share leaves (2.6 cores): nothing starts (rc 1)" "1|" "$(BIONIC_PROBE_BUSY_CORES=2.7 fw_go "$RQ")"
: > "$FW_SIG/hold"; : > "$FW_SIG/red"
expect_eq "(HD11) AC-33.7 …both clear, the next start does (rc 0)" "0" "$(BIONIC_PROBE_BUSY_CORES=2.5 fw_go "$RQ" | cut -d'|' -f1)"
wait_for 30 fw_ran "$HQ"
expect_eq "(HD4) AC-33.6 while it runs starts are held" "0|running||" "$(fw_hold "$RQ")|$(fw_ready "$RQ")"
rm -f "$FW_SIG/hold"; wait_for 30 fw_has "$RQ" follow 1; wait_for 30 fw_idle "$RQ"
expect_eq "(HD3) AC-33.4 a red result: the count starts again at that version, and the fix's task is ready" "red|1||0|T3:w " \
  "$(ll_field "$(ll_ev "$RQ" follow | tail -1)" result)|$(fw_hold "$RQ")|$(fw_ready "$RQ")"
fw_ten "$RQ" 1; expect_eq "(HD3a) …and one version past it reads one" "1||1" "$(fw_hold "$RQ")"
fw_set "$RQ" regression 3; fw_ten "$RQ" 1; HD_2="$(fw_hold "$RQ")"; fw_ten "$RQ" 1
expect_eq "(HD6a) AC-33.6 a plan that names three holds at three, not at two" "1||2 0|due|3" "$HD_2 $(fw_hold "$RQ")"
# The follower's own process: the search for the break is replaced by a reading of the hold as it begins.
HD_5="$( follow_breaks() { fw_hold "$RQ" > "$FW_SIG/at-search"; }; follow_run "$PQ" > /dev/null 2>&1; cat "$FW_SIG/at-search" )"
expect_eq "(HD5) AC-33.6 the hold ends when the red result is written, before the search for its merge" "1||0" "$HD_5"
rm -f "$FW_SIG/red"; fw_sig fe-p; RU="$(fw_world)"; fw_set "$RU" base-sha "$(ll_head "$RU")"; fw_set "$RU" regression 2; fw_task "$RU" T3
fw_ten "$RU" 2; follow_run "$(ll_plan "$RU")" > /dev/null 2>&1
printf 'a\n' > "$RU/README.md"; git -C "$RU" add README.md; git -C "$RU" commit -qm a; printf 'b\n' >> "$RU/README.md"; git -C "$RU" commit -qam b
expect_eq "(HD6) prose alone past a green run, a batch of it, owes no run and holds nothing" "green|1||2|T3:w " \
  "$(ll_field "$(ll_ev "$RU" follow | tail -1)" result)|$(fw_hold "$RU")|$(fw_ready "$RU")"
# fails-when: a timed run's hold is missing, or outlives its result.
fw_sig fe-t; RV="$(fw_world)"; PV="$(ll_plan "$RV")"; fw_mark "$RV" >/dev/null; fw_set "$RV" base-sha "$(ll_head "$RV")"; fw_drop "$RV"
fw_held() {  # <signal> -> the hold as a timed run starts, as its lock goes, and its rc
  fw_ten "$RV" 1
  ( follow_ensure() { return 1; }; follow_run "$PV"; : > "$FW_SIG/$1"
    eval "a$(declare -f _follow_one)"; eval "a$(declare -f _follow_drop)"
    _follow_one() { fw_hold "$RV" >&3; a_follow_one "$@"; }; _follow_drop() { fw_hold "$RV" >&3; a_follow_drop; }; follow_run "$PV" ) 3>&1 >/dev/null 2>&1
  ll_field "$(fw_timed "$RV" "$(ll_head "$RV")")" rc
}
expect_eq "(HD13) AC-33.4 a timed run holds starts until its result, green or red" "0|running|1||00 0|running|1||01" "$(fw_held x) $(fw_held timed-red)"
fw_sig fe-i; RI="$(fw_world)"; fw_set "$RI" base-sha "$(ll_head "$RI")"; fw_ten "$RI" 1; fw_agent "$RI" bld-i; FI="$(fw_go "$RI")"; fw_gone "$RI"
expect_eq "(HD12) AC-33.7 one version, no batch: a builder of this run open, nothing starts; no agent open and no task ready, the run does" "1| 0" \
  "$FI $(fw_go "$RI" | cut -d'|' -f1)"
wait_for 30 fw_has "$RI" follow 1; wait_for 10 fw_idle "$RI"
# fails-when: a reader folds ends of its own, or a return to work or a swept mark is missed.
FB="$RI/.bionic/tmp/roster-$WORLD_SID.state"; : > "$RI/n"
fb() { echo $( ( cd "$RI" && CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$BIONIC_HOOKS_DIR/session-poker.sh" tick ) 2>&1 | /usr/bin/grep -oE 'declared duration: b|UNMET p — its turn ended'); }
fb_ends() { echo $(roster_turn_ends "$FB" | cut -f1,4) = $(fill_open_agents "$FB"); }
for n in b p; do roster_row_fixture session="$WORLD_SID" name=$n agent_id=$n teammate_id=${n#p} deliverable=x duration=1s cadence=1h progress=n >> "$FB"; done
FB1="$(fb)"; printf '%s|at=2026-09-03T00:00:00Z|name=%s|agent_id=a|state=UNMET\n' turn-end/v1 b landing-swept/v1 p >> "$FB"
sed -n '/=b|a/s/confirmed/duplicate-start/p' "$FB" >> "$FB"
expect_eq "(FB1) sent back: late as at first, at work to both readers, the swept one UNMET; both ended once the fold misses a return" \
  "declared duration: b|UNMET p — its turn ended declared duration: b|p UNMET = b p UNMET|b UNMET p UNMET = b UNMET p UNMET" \
  "$FB1|$(fb)|$(fb_ends)|$(_ROSTER_OPEN_AWK="${_ROSTER_OPEN_AWK/=duplicate-start/}"; fb_ends)"
FU_RO="$WORLD_ROOT/gate-ro"; mkdir -p "$FU_RO"
# fails-when: a run whose ask the store cannot take goes on as though it held the machine, says nothing, or starts again
# at once (FA3).
fw_sig fe-w; RW="$(fw_world)"; PW="$(ll_plan "$RW")"; HW="$(ll_head "$RW")"; fw_drop "$RW"; chmod 555 "$FU_RO"
FW_LOG="$RW/.bionic/docs/record/wave-x/line/follow.log"
BIONIC_GATE_DIR="$FU_RO/gate" follow_ensure "$PW"; FE_RC=$?; fw_mine "$RW"
fw_ended() { /usr/bin/grep -q '^followed ' "$FW_LOG" && fw_idle "$RW"; }
wait_for 30 fw_ended; chmod 755 "$FU_RO"
expect_eq "(FA3) AC-33.5 the queue's store cannot be written, no build task open: the run started runs nothing and gives no result, says why, and starts no second (start|runs|results|its words|starts)" \
  "0||0|1|1" "$FE_RC|$(fw_runs)|$(fw_n "$RW" follow)|$(/usr/bin/grep -c "^follow: the queue did not admit the whole run at $HW; no result" "$FW_LOG")|$(/usr/bin/grep -c '^follow whole ' "$FW_LOG")"
fw_go "$RW" >/dev/null; wait_for 30 fw_has "$RW" follow 1; wait_for 10 fw_idle "$RW"
expect_eq "(FA3b) …and once it can, the next start runs the same version" "$HW|1" "$(fw_runs)|$(fw_n "$RW" follow)"

section "§WAITS-PROOF: an ended task whose landing waits on a proof it cannot bring, a walk's own or the whole run's, holds no due whole run and is said apart; a reader, or an agent of another run, holds none either; any other ended task holds it"
# fails-when: the due run waits for a walk nobody has proved (WP2, WP4), or for the check task that waits on that run (WP3,
# WP4), for a reader (WP9) or for another run's writer (WP10); or it starts past this run's writer at work (WP1, WP6, WP9), a
# tree returned for a failed check (WP7), a check task that has a tree or has not met its contract (WP8, WP8a); or the walk's
# word outlives its proof (WP5).
fw_sig wp-a; RWP="$(fw_world)"; PWP="$(ll_plan "$RWP")"; WPD=.bionic/docs/record/wave-x; WPR="$RWP/.bionic/tmp/roster-$WORLD_SID.state"
printf '| %s | 4 | %s | reads | — | 10 | REQ-1 | %s/%s.md | — |\n' W1 walk "$WPD" W1 K1 test "$WPD" K1 >> "$PWP"
for t in W1 K1; do echo read > "$RWP/$WPD/$t.md"; printf 'run/v1|ev=dispatch|row=%s|name=wx-%s|at=2026-10-04T00:11:00Z\n' $t $t >> "$(ll_log "$RWP")"; done
fw_set "$RWP" base-sha "$(ll_head "$RWP")"; fw_set "$RWP" regression 1; fw_ten "$RWP" 1; HWP="$(ll_head "$RWP")"
wp_on() {  # <task>:<its end, - at work>[:<field>=<value>] ... — the roster holds these agents alone
  local a t e f; : > "$WPR"
  for a; do IFS=: read -r t e f <<< "$a"
    ll_launch "$RWP" "$t" "" status=confirmed teammate_id=t deliverable="$WPD/$t.md" ${f:+"$f"}
    [ "$e" = - ] || printf 'turn-end/v1|at=2026-10-05T00:00:00Z|name=wx-%s|agent_id=b00%s|state=%s\n' "$t" "$t" "$e" >> "$WPR"; done
}
wp() { wp_on "$@"; follow_hold "$PWP"; printf '%s|%s|%s' "${FOLLOW_OPEN:-}" "${FOLLOW_ENDED:-}" "${FOLLOW_PASSED:-}"; }   # -> at work|ended and holding|passed over
expect_eq "(WP1) this run's builder and check at work: both hold the due run" "wx-T1, wx-K1||" "$(wp T1:- K1:-)"
expect_eq "(WP9) this run's readers at work, by the task's kind and by the role of one with no task: none holds it, and a builder beside them does" \
  "||;||;wx-T1||" "$(wp W1:-);$(wp R9:-:subagent_type=bionic:researcher);$(wp W1:- T1:- R9:-:subagent_type=bionic:researcher)"
expect_eq "(WP10) a builder of another run, and one of no run: neither holds it, at work or ended" "||;||;||" \
  "$(wp "T1:-:plan=$RWP/.bionic/docs/plans/other.plan.md");$(wp T1:-:plan=none);$(wp T1:MET:plan=none)"
expect_eq "(WP2) the walk ended, no proof of it: it holds nothing" "||wx-W1 on walk proof" "$(wp W1:MET)"
expect_eq "(WP3) the check task ended, waiting on this very run: it holds nothing" "||wx-K1 on proven" "$(wp K1:MET)"
expect_eq "(WP6) the check task sent back to work: it holds the run" "wx-K1||" "$(wp_on K1:MET; sed -n '/^roster/s/confirmed/duplicate-start/p' "$WPR" >> "$WPR"; follow_hold "$PWP"; echo "$FOLLOW_OPEN|$FOLLOW_ENDED|${FOLLOW_PASSED:-}")"
line_returned_event "$PWP" row=T1 why=check-failed "commit=$(git -C "$RWP/.worktrees/T1" rev-parse HEAD)" >/dev/null
expect_eq "(WP7) a build task ended, returned for a failed check: it holds the run beside the walk that does not" "|wx-T1|wx-W1 on walk proof" "$(wp T1:MET W1:MET)"
expect_eq "(WP8) a check task that ended unmet holds the run" "|wx-K1|" "$(wp K1:UNMET)"
wp_on W1:MET K1:MET
WP_T="$(cd "$RWP" && BIONIC_PROBE_BUSY_CORES=2.7 CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$BIONIC_HOOKS_DIR/session-poker.sh" tick 2>&1)"
expect_eq "(WP2a) the landing's own refusals, for want of each proof" "1 1" \
  "$(/usr/bin/grep -c 'NOT-LANDED W1 .*no walk proof names its record' <<< "$WP_T") $(/usr/bin/grep -c ' K1 .*no whole run.s proof stands' <<< "$WP_T")"
expect_contains "(WP2b) …and the tick says both apart" "ended, holding nothing: wx-W1 on walk proof, wx-K1 on proven; no other agent that writes to this run is open" "$WP_T"
expect_eq "(WP4) both ended and the machine quiet: the run starts (rc 0)" "0" "$(fw_go "$RWP" | cut -d'|' -f1)"
expect_true "(WP4a) …at the newest version" wait_for 30 fw_ran "$HWP"; wait_for 30 fw_has "$RWP" follow 1; wait_for 10 fw_idle "$RWP"
fw_ten "$RWP" 1; proof_event "$PWP" kind=walk head="$HWP" "evidence=record/wave-x/W1.md"
expect_eq "(WP5) the walk proved: nothing of it is waited for, and it holds the next run no more" "||" "$(wp W1:MET)"
printf 'run/v1|ev=tree|row=K1|path=.worktrees/T2|at=2026-10-04T00:12:00Z\n' >> "$(ll_log "$RWP")"
expect_eq "(WP8a) a check task with a tree lands through ready: it holds the run" "|wx-K1|" "$(wp K1:MET)"

section "§TIMED-QUIET: a due timed run waits while an agent that writes to this run is open or the machine is loaded, holds new starts, then runs (AC-5.1)"
# fails-when: the free-machine test is asked for a whole run alone, so a timed file runs beside a writer or on a busy machine;
# or a due timed run holds no start, so agents started one after another keep it waiting for ever.
fw_sig tq-a; RTQ="$(fw_world)"; fw_mark "$RTQ" >/dev/null; HTQ="$(ll_head "$RTQ")"; fw_go "$RTQ" >/dev/null
expect_true "(TQ0-pre) the version is proven while the build is open" wait_for 30 fw_has "$RTQ" follow 1; wait_for 10 fw_idle "$RTQ"
expect_eq "(TQ0) …so no timed run is due and starts are free" "1||0" "$(fw_hold "$RTQ")"
fw_drop "$RTQ"; fw_agent "$RTQ" bld-t
expect_eq "(TQ1) AC-5.1 the build quiet and a builder of this run open: a timed run is due and holds new starts, and none runs (rc 1)" "0|due|0|1|-" \
  "$(fw_hold "$RTQ")|$(fw_go "$RTQ" | cut -d'|' -f1)|$(fw_targs "$RTQ" "$HTQ")"
expect_regex "(TQ1a) …the tick names who holds it" "^BUSY bld-t — .*a timed run is due: .*ended: bld-t BUSY bld-t holds the due timed run .*ListAgents " "$(fw_tick "$RTQ")"
fw_gone "$RTQ"
tq_busy() { export BIONIC_PROBE_BUSY_CORES=2.7; fw_go "$RTQ" | cut -d'|' -f1; fw_tick "$RTQ"; }
TQ_B="$(tq_busy)"
expect_regex "(TQ2) AC-5.1 no agent open, the machine over what the share leaves: none runs (rc 1), and the second look says why" \
  "^1 ?BUSY ${HTQ:0:8} — the timed run waits for a quiet machine: [^ ]" "$(tr '\n' ' ' <<< "$TQ_B")"
expect_eq "(TQ3) AC-5.1 both clear, it starts (rc 0)" "-|0" "$(fw_targs "$RTQ" "$HTQ")|$(fw_go "$RTQ" | cut -d'|' -f1)"
expect_true "(TQ3a) …and its result is written" wait_for 30 fw_tdone "$RTQ" "$HTQ"; wait_for 10 fw_idle "$RTQ"
expect_eq "(TQ4) …once, and starts are free again" "-|--timed|1||0" "$(fw_targs "$RTQ" "$HTQ")|$(fw_hold "$RTQ")"

section "§UNQUIET: a timed run the machine was busy in gives no result, red or green: one unmeasured event says why, and it is still due (AC-8.1)"
# fails-when: the processor is read only before the run, so load that comes after its start gives a proof (UQ1); the follower takes the
# file's end for green, for red, or for a run the queue refused, and writes no event (UQ1); it starts again at once, on the same busy
# machine (UQ2); the event settles the version, so it is never timed (UQ2, UQ3).
# The version holds this tree's own runner, timed files' prelude and speed tool under real/, over a planted machine: one reading
# is full, the first to end after the timed command has made the file $FW_SIG/on, which it does while $FW_SIG/busy stands.
uq_world() {  # the timed file's body on stdin
  local r t="real/tests" f
  r="$(fw_world)" && fw_mark "$r" >/dev/null && mkdir -p "$r/$t/lib" "$r/real/tools" "$r/real/payload/scripts" "$r/real/hooks" "$r/real/skills" || return 1
  cp "$REPO/tests/run.sh" "$REPO/tests/time-target.prelude.sh" "$r/$t/" && cp "$REPO/tools/speed.sh" "$r/real/tools/" && cp -R "$REPO/payload/scripts/lib" "$r/real/payload/scripts/lib" || return 1
  for f in resolve-roots assert run-log fixture-run plan-fixture identity; do cp "$REPO/tests/lib/$f.sh" "$r/$t/lib/" || return 1; done
  { printf '#!/bin/bash\n%s\nset -uo pipefail\n' "# $(printf timed)"; cat; } > "$r/$t/t.test.sh"
  git -C "$r" add real && git -C "$r" commit -qm "fixture: a timed file that reads the machine" || return 1
  mkdir -p "$FW_SIG/bin"; printf '#!/bin/sh\necho Darwin\n' > "$FW_SIG/bin/uname"; printf '#!/bin/sh\necho " 210.0 /usr/bin/a busy one"\n' > "$FW_SIG/bin/ps"
  printf '#!/bin/sh\nsleep 0.3\nprintf " cpu\\n us sy id\\n  0  0100\\n"\nif rm "$FW_SIG/on" 2>/dev/null; then echo " 90 10  0"; else echo "  0  0100"; fi\n' > "$FW_SIG/bin/iostat"
  chmod +x "$FW_SIG"/bin/*; printf '%s' "$r"
}
uq_go() { ( unset BIONIC_TEST_WORK; fw_go "$1" | cut -d'|' -f1 ); wait_for 60 fw_idle "$1"; }   # <root> -> the start's rc, its follower ended; as a run no runner started
uq_event() { ll_ev "$1" unmeasured | log_untag | sed 's/|at=[^|]*$//'; }
fw_sig uq-a; RUQ="$(uq_world <<'ONE_TIMED'
. "$(dirname "$0")/lib/resolve-roots.sh"; . "$(dirname "$0")/lib/assert.sh"; . "$(dirname "$0")/time-target.prelude.sh"
export PATH="$FW_SIG/bin:$PATH"; unset BIONIC_PROBE_BUSY_CORES; section "ONE"
UQ="$(bash "$SPT" watch sh -c '[ ! -e "$FW_SIG/busy" ] || : > "$FW_SIG/on"; echo timed' 2>/dev/null)"; tt_quiet "$UQ"
expect_eq "the command was timed" timed "$UQ"
finish
ONE_TIMED
)" || maker_stop uq_world "no world with a real timed file"; HUQ="$(ll_head "$RUQ")"
fw_go "$RUQ" >/dev/null; wait_for 30 fw_has "$RUQ" follow 1; wait_for 10 fw_idle "$RUQ"; fw_drop "$RUQ"; : > "$FW_SIG/busy"
expect_eq "(UQ0-pre) the version proven and the build quiet, a timed run is due on a machine that reads quiet" "0|due|0" "$(fw_hold "$RUQ")"
UQ_RC="$(uq_go "$RUQ")"; UQ_LOG="record/wave-x/unmeasured-$HUQ.log"
expect_regex "(UQ1) AC-8.1 load that comes after the run has started: one unmeasured event naming the version, the busy program and the log, and no timed proof, red or green" \
  "^0\\|run/v1\\|ev=unmeasured\\|head=$HUQ\\|why=t\\.test\\.sh: [^|]*cores are in use where [^|]*the most: a busy one 2\\.1\\|log=$UQ_LOG\\|\$" \
  "$UQ_RC|$(uq_event "$RUQ")|$(fw_timed "$RUQ" "$HUQ")"
expect_regex "(UQ1a) …the log holds what the runner printed, and the follower's words say no result" "^head=$HUQ dirty=0 1 1\$" \
  "$(head -n 1 "$RUQ/.bionic/docs/$UQ_LOG") $(grep -c 'NOT MEASURED' "$RUQ/.bionic/docs/$UQ_LOG") $(grep -c "^follow: the timed run at $HUQ was not measured; no result" "$RUQ/.bionic/docs/record/wave-x/line/follow.log")"
expect_eq "(UQ2) …it ran once and is still due, holding new starts" "-|--timed|0|due|0" "$(fw_targs "$RUQ" "$HUQ")|$(fw_hold "$RUQ")"
rm "$FW_SIG/busy"
expect_eq "(UQ3) …and the next start, on a machine quiet throughout, gives the version its one timed proof, green" \
  "0|run/v1|ev=proof|kind=timed|head=$HUQ|evidence=record/wave-x/timed-$HUQ.log|rc=0|1" "$(uq_go "$RUQ")|$(fw_timed "$RUQ" "$HUQ")|$(fw_n "$RUQ" unmeasured)"

section "§PAIRS: a time limit missed at the proven version is measured again once, in pairs with the last release, and only those readings clear it (AC-9.1, AC-9.2, AC-9.3)"
# fails-when: the version is done with at its red, so nothing measures it again (PR2, PR4), or it is measured twice (PR5, PR7); the pairs are
# read against another version than the last release, or on every limit (PR4); the first red or a pair is not in the log (PR4a); a red is
# cleared though this version is slower than the last release by more than a tenth (PR7), by readings of a red run (PR10) or past a failed check
# that is no limit, or a limit left unread (PR8, PR9); the release is refused after it is cleared, or not before (PR3, PR6); a figure typed by
# hand is taken (PR3a); readings the machine was busy in settle it (PR10).
pr_world() {  # -> a world tagged v1 on main, proven once its build is over; its timed file reads the figures planted in $FW_SIG
  local r
  r="$(uq_world <<'PR'
. "$(dirname "$0")/lib/resolve-roots.sh"; . "$(dirname "$0")/lib/assert.sh"; . "$(dirname "$0")/time-target.prelude.sh"
section "ONE"
if [ "${1:-}" = --pairs ]; then
  echo "asked: $*"; shift 2
  [ ! -e "$FW_SIG/busy" ] || tt_quiet "not measured: a busy one"
  for k; do while read -r a s l v n; do [ "$a" != "$k" ] || tt_said "$a" "$s" "$l" "$v" "$n"; done < "$FW_SIG/pairs"; done
  expect_false "each version was built" test -e "$FW_SIG/unbuilt"; finish
fi
while read -r k s l w; do tt_said "$k" "$s" "$l"; expect_eq "$k within its limit" ok "$w"; done < "$FW_SIG/first"
[ ! -e "$FW_SIG/then" ] || . "$FW_SIG/then"
finish
PR
)" && fw_drop "$r" && fw_set "$r" integration-branch main && git -C "$r" tag v1 main && git -C "$r" rev-parse -q --verify v1 >/dev/null || return 1
  printf '%s' "$r"
}
pr_five() {  # <key> <limit> <the last release's five> <this version's five> -> the lines the timed file plants
  local n l t; read -ra l <<< "$3"; read -ra t <<< "$4"
  for n in 0 1 2 3 4; do echo "$1 ${l[n]} $2 last $((n + 1))"; echo "$1 ${t[n]} $2 this $((n + 1))"; done
}
pr_next() { echo "echo $1" > "$RPR/code.sh"; git -C "$RPR" add code.sh; git -C "$RPR" commit -qm "code $1"; HPR="$(ll_head "$RPR")"; uq_go "$RPR" >/dev/null; }  # <n> -> a new version, run whole, timed and what follows
pr_poke() { ( unset BIONIC_TEST_WORK; cd "$RPR" && CLAUDE_CODE_SESSION_ID="$WORLD_SID" CLAUDE_PROJECT_DIR="" bash "$BIONIC_HOOKS_DIR/session-poker.sh" "$@" 2>&1 ); echo "rc=$?"; }  # <verb> [<word>...]
pr_pairs() { ll_ev "$RPR" measured | /usr/bin/grep -F "|head=$HPR|" | log_untag | sed 's/|at=[^|]*$//'; }   # -> this version's pairs
pr_held() { fw_unp "$RPR" "$HPR"; }
fw_sig pr-a; RPR="$(pr_world)" || maker_stop pr_world "no world with a timed file that reads planted figures"; HPR="$(ll_head "$RPR")"; PR_V1="$(git -C "$RPR" rev-parse v1)"; fw_judged "$RPR" "$HPR"
printf 'tick 10.47 10.4 past\nwall 5.0 5.7 ok\nchain 2 <2 past\nask 1.9 <2 ok\n' > "$FW_SIG/first"
printf 'cat >> "%s" <<R\n%s\nR\n' "$RPR/.bionic/tmp/roster-$FW_SID.state" "$(roster_row_fixture session="$FW_SID" name=bld-p agent_id=a-p subagent_type=bionic:implementor plan="$(ll_plan "$RPR")")" > "$FW_SIG/then"
{ pr_five tick 10.4 "10.1 10.0 10.6 10.2 10.3" "10.5 10.9 10.39 10.7 10.6"; pr_five chain "<2" "1.9 1.9 1.9 1.9 1.9" "2 2 1.95 2 2"; } > "$FW_SIG/pairs"
uq_go "$RPR" >/dev/null; PR_LOG="record/wave-x/timed-$HPR.log"; PR_RED="run/v1|ev=proof|kind=timed|head=$HPR|evidence=$PR_LOG|rc=1|owed=t.test.sh|missed=tick,chain"
expect_eq "(PR1) a timed run whose only reds are limits names each it missed, one met at its limit and one that must stay under it read by their own rule" \
  "$PR_RED" "$(fw_timed "$RPR" "$HPR")"
expect_eq "(PR2) AC-9.1 the version is unchanged and its pairs are due, holding new starts while an agent is open" "0|due|0|pairs $HPR" \
  "$(fw_hold "$RPR")|$(_follow_due "$(ll_plan "$RPR")" "$RPR")"
PR_U="$(pr_held)"
expect_regex "(PR3) the release is refused over it, naming the limits, the release they are measured against and the verb" \
  "ran red at ${HPR:0:8} on t\\.test\\.sh .*tick, chain.*${PR_V1:0:8}.*session-poker\\.sh measure-again .*rc=0 \$" "$(tr '\n' ' ' <<< "$PR_U")"
PR_WAS="$(ll_all "$RPR" | cksum)"; PR_T=""; cp "$RPR/.bionic/docs/$PR_LOG" "$RPR/.bionic/docs/record/wave-x/typed.log"
for a in "proof-add timed record/wave-x/typed.log" "proof-add timed 9.9" "measure-again 9.9" "measure-again tick 9.9"; do PR_O="$(pr_poke $a)"; PR_T="$PR_T${PR_O##*rc=} "; done
expect_eq "(PR3a) AC-9.3 a figure offered by proof-add or by the verb is refused, nothing is written and the version stays red" "1 1 2 2 |same|$PR_U" \
  "$PR_T|$([ "$(ll_all "$RPR" | cksum)" = "$PR_WAS" ] && echo same)|$(pr_held)"
expect_regex "(PR3b) beside them the verb alone, an agent open, starts nothing and names who it waits for" "bld-p.*rc=1\$" "$(pr_poke measure-again | tr '\n' ' ' | sed 's/ $//')"
expect_eq "(PR3c) …and nothing has run" "-|--timed" "$(fw_targs "$RPR" "$HPR")"
fw_gone "$RPR"; PR_O="$(pr_poke measure-again)"
expect_eq "(PR4-pre) no agent open, the verb starts the pairs (exit 0)" "0" "${PR_O##*rc=}"
wait_for 60 fw_idle "$RPR"
expect_eq "(PR4) AC-9.1 at the same version, the limits missed alone are read against the last release: ten readings, five events a limit" \
  "-|--timed|--timed --pairs $PR_V1 tick chain|10|run/v1|ev=measured|kind=pair|head=$HPR|last=$PR_V1|key=tick|n=3|last_s=10.6|this_s=10.39" \
  "$(fw_targs "$RPR" "$HPR")|$(pr_pairs | /usr/bin/grep -c .)|$(pr_pairs | sed -n 3p)"
expect_eq "(PR4a) AC-9.2 alike in the pairs and inside each limit, the version has a second timed proof, green, and the first red stands in the log above it" \
  "$PR_RED|run/v1|ev=proof|kind=timed|head=$HPR|evidence=record/wave-x/pairs-$HPR.log|rc=0|of=$PR_LOG|pairs=5" "$(fw_timed "$RPR" "$HPR" | paste -sd'|' -)"
expect_eq "(PR4b) …and so does its own log" "1" "$(/usr/bin/grep -c '^timed: tick 10.47 10.4$' "$RPR/.bionic/docs/$PR_LOG")"
expect_eq "(PR5) …it is measured no third time: nothing is due, starts are free and the verb is refused" "1||0|1|rc=1" \
  "$(fw_hold "$RPR")|$(uq_go "$RPR")|$(pr_poke measure-again | tail -n 1)"
expect_eq "(PR6) …and the release is not refused over it" "rc=1" "$(pr_held)"

rm "$FW_SIG/then"; printf 'tick 10.47 10.4 past\n' > "$FW_SIG/first"
pr_five tick 10.4 "9.3 9.4 9.2 9.9 9.5" "10.3 10.4 10.2 10.9 10.6" > "$FW_SIG/pairs"; pr_next 2
expect_eq "(PR7) AC-9.2 inside the limit and over a tenth slower than the last release, with nobody asking: five pairs, and the red stands, measured no more" \
  "-|--timed|--timed --pairs $PR_V1 tick|5|2|t.test.sh|1||0" \
  "$(fw_targs "$RPR" "$HPR")|$(pr_pairs | /usr/bin/grep -c .)|$(fw_timed "$RPR" "$HPR" | /usr/bin/grep -c .)|$(ll_field "$(fw_timed "$RPR" "$HPR" | tail -n 1)" owed)|$(fw_hold "$RPR")"
expect_contains "(PR7a) …the refusal gives both figures" "tick took 10.2 s at its least, more than a tenth over the last release's 9.2 s" "$(pr_held)"
expect_contains "(PR7b) …and the verb says it was measured" "measured again" "$(pr_poke measure-again)"

echo 'expect_eq "another check" a b' > "$FW_SIG/then"; pr_next 3
expect_eq "(PR8) a failed check that is no limit: pairs could not clear it, so none are read, and the verb is refused" "-|--timed|0|1||0|rc=1" \
  "$(fw_targs "$RPR" "$HPR")|$(pr_pairs | /usr/bin/grep -c .)|$(fw_hold "$RPR")|$(pr_poke measure-again | tail -n 1)"
expect_contains "(PR8a) …the refusal says why" "not measured again" "$(pr_held)"
echo 'tt_quiet "not measured: a busy one"' > "$FW_SIG/then"; pr_next 4
expect_eq "(PR9) a file the machine cut short after its red left limits unread, so the pairs of the one it read clear nothing: none are read" "-|--timed|t.test.sh||" \
  "$(fw_targs "$RPR" "$HPR")|$(ll_field "$(fw_timed "$RPR" "$HPR")" owed)|$(ll_field "$(fw_timed "$RPR" "$HPR")" missed)|$(pr_pairs)"

rm "$FW_SIG/then"; : > "$FW_SIG/busy"; pr_five tick 10.4 "10 10 10 10 10" "10 10 10 10 10" > "$FW_SIG/pairs"; pr_next 5
expect_eq "(PR10) pairs the machine was busy in are no result: one unmeasured event, the one red, and they are still due" "1|1|0|due|0" \
  "$(ll_ev "$RPR" unmeasured | /usr/bin/grep -cF "|head=$HPR|")|$(fw_timed "$RPR" "$HPR" | /usr/bin/grep -c .)|$(fw_hold "$RPR")"
rm "$FW_SIG/busy"; : > "$FW_SIG/unbuilt"; uq_go "$RPR" >/dev/null
expect_eq "(PR10a) …and good figures of a run that was itself red clear nothing, once" "2|t.test.sh|1||0" \
  "$(fw_timed "$RPR" "$HPR" | /usr/bin/grep -c .)|$(ll_field "$(fw_timed "$RPR" "$HPR" | tail -n 1)" owed)|$(fw_hold "$RPR")"

# The one judge, over readings alone.
pr_judge() { sed 's/^/timed: /' | _follow_judge "$1" "${2:-0}" | sed -n -e 's/^why.//p' -e '/^cleared$/p'; }   # <keys> [<the run's exit>], the readings on stdin -> why the red stands, or `cleared`
PR_S="8 8 8 8 8"
expect_eq "(PR11) at its limit, and a tenth over the last release exactly, it is cleared" "cleared" "$(pr_five k 8.8 "$PR_S" "9 9 8.8 9 9" | pr_judge k)"
expect_contains "(PR11a) …a hundredth past the tenth, it stands" "more than a tenth over the last release's 8 s" "$(pr_five k 9 "$PR_S" "9 9 8.81 9 9" | pr_judge k)"
expect_eq "(PR11b) …and at a limit it must stay under, it stands" "k took 8.8 s at its least, not under its limit of 8.8 s" "$(pr_five k "<8.8" "$PR_S" "9 9 8.8 9 9" | pr_judge k)"
expect_eq "(PR12) past the limit in both versions, the words say both and the red stands" "k took 8 s at its least, past its limit of 7 s; the last release missed it too, at 8 s" \
  "$(pr_five k 7 "$PR_S" "$PR_S" | pr_judge k)"
expect_eq "(PR13) one limit cleared does not clear the other" "j took 9 s at its least, past its limit of 8 s" "$({ pr_five k 9 "$PR_S" "$PR_S"; pr_five j 8 "8.5 8 9 9 9" "9 9 9 9 9"; } | pr_judge k,j | sed 's/; .*//')"
PR_K="$(pr_five k 9 "$PR_S" "$PR_S")"
expect_eq "(PR14) four pairs, a reading twice, one with no seconds, a limit unread and a red run: none is cleared, where the same five pairs are" "1 1 1 1 1 cleared" \
  "$(for a in "sed 1d" "sed p" "sed 1s/8/none/"; do $a <<< "$PR_K" | pr_judge k | /usr/bin/grep -vc cleared; done | tr '\n' ' ')$(pr_judge k,j <<< "$PR_K" | /usr/bin/grep -vc cleared) $(pr_judge k 1 <<< "$PR_K" | /usr/bin/grep -vc cleared) $(pr_judge k <<< "$PR_K")"
expect_eq "(PR15) the tool reads as many pairs as the judge asks for" "$( . "$REPO/tools/speed.sh"; echo "$SP_PAIRS" )" "${FOLLOW_PAIRS:-}"

section "§FOLLOW-FILES: a whole run asks the queue once and holds the machine; a project's declared files run under it side by side up to the queue's width, with a result each; a failed file starts once (AC-33.2, AC-33.3, AC-33.5)"
# fails-when: the files run one at a time on a queue with room (FF1); a file has no row of its own, or the run is not
# the version's proof (FF2); a red names no file (FF3); a failed file starts a second time (FF4); a project that
# declares no files runs other than its one command (FF5); the break search starts a declared file as `bash <file>`,
# or files of one name are read as one: by the red, a debt, the search (FF6, FF8), an inherited red or its log (FF9); in any of the three ways of running the run asks for itself more than once or as a request that shares the machine, so a
# test asked while it runs is admitted, or a declared file's request is not under the run's (FF7).
ff_world() {  # [d's text] -> a world declaring t/a..d.test.mjs, run by ci/one.sh, which notes each start and end
  local r f
  r="$(ll_world)" && fw_gone "$r" && mkdir -p "$r/t" "$r/ci" || maker_stop ff_world "no world"
  cat > "$r/ci/one.sh" <<'FF_ONE'
printf 'start %s\n' "$1" >> "$FW_SIG/files"; sleep 1; while [ -e "$FW_SIG/hold" ]; do sleep 0.1; done; printf 'end %s\n' "$1" >> "$FW_SIG/files"
if grep -qs fail "$1"; then echo "FAIL: $1"; exit 1; fi
FF_ONE
  printf 'printf "all\\n" >> "$FW_SIG/files"\n' > "$r/ci/all.sh"
  for f in a b c d; do printf 'pass\n' > "$r/t/$f.test.mjs"; done
  [ -z "${1:-}" ] || printf '%s\n' "$1" > "$r/t/d.test.mjs"
  git -C "$r" add t ci && git -C "$r" commit -qm "fixture: four declared files" || maker_stop ff_world "its fixture did not commit"
  printf 'test-command: bash ci/one.sh\ntest-files: t/*.test.mjs\n' > "$r/.bionic/config.yaml"
  printf '%s' "$r"
}
ff_peak() { awk '$1 == "start" { if (++n > m) m = n } $1 == "end" { n-- } END { print m + 0 }' "$FW_SIG/files" 2>/dev/null; }
ff_starts() { awk -v f="$1" '$1 == "start" && $2 == f { n++ } END { print n + 0 }' "$FW_SIG/files" 2>/dev/null; }
ff_rows() { /usr/bin/grep -cE '^  t/[a-d]\.test\.mjs  (green|red)' "$1/.bionic/docs/record/wave-x/follow-$2.log"; }   # <root> <head>
fw_sig ff-a; RFF="$(ff_world)"; HFF="$(ll_head "$RFF")"
bk_red "$RFF" 1
expect_eq "(FF1) AC-33.2 four declared files on a queue with room: each started once, and two or more at once" \
  "1 1 1 1|yes" "$(ff_starts t/a.test.mjs) $(ff_starts t/b.test.mjs) $(ff_starts t/c.test.mjs) $(ff_starts t/d.test.mjs)|$([ "$(ff_peak)" -ge 2 ] && echo yes || ff_peak)"
expect_eq "(FF2) AC-33.2 …each file has a row of its own in the log, and the green proves the version; the words name the files" \
  "4|run/v1|ev=follow|head=$HFF|result=green|log=record/wave-x/follow-$HFF.log|1|test-files \`t/*.test.mjs\`" \
  "$(ff_rows "$RFF" "$HFF")|$(fw_follow "$RFF" 1)|$(fw_proof "$RFF" "$HFF" | awk 'END { print NR }')|$(follow_run_words "$RFF")"
expect_eq "(FF1a) …and its result has a length, and no width: no line of the run says how many files ran at a time" "secs" "$(fw_measured "$RFF" 1)"
fw_sig ff-b; RFR="$(ff_world fail)"; HFR="$(ll_head "$RFR")"
bk_red "$RFR" 1
expect_eq "(FF3) AC-33.2 one file fails: the run is red on that file alone, and nothing is proven" \
  "run/v1|ev=follow|head=$HFR|result=red|log=record/wave-x/follow-$HFR.log|red=t/d.test.mjs|4|0" \
  "$(fw_follow "$RFR" 1)|$(ff_rows "$RFR" "$HFR")|$(fw_proof "$RFR" "$HFR" | awk 'END { print NR }')"
expect_eq "(FF4) AC-33.3 …the failed file started once in the run, as each other file did" "1|1 1 1" \
  "$(ff_starts t/d.test.mjs)|$(ff_starts t/a.test.mjs) $(ff_starts t/b.test.mjs) $(ff_starts t/c.test.mjs)"
fw_sig ff-c; RFC="$(ff_world)"; HFC="$(ll_head "$RFC")"
printf 'regression-command: bash ci/all.sh\ntest-command: bash ci/one.sh\n' > "$RFC/.bionic/config.yaml"
bk_red "$RFC" 1
expect_eq "(FF5) a project that declares no files runs its one command, once, and no file alone" \
  "all|command: bash ci/all.sh|green" "$(paste -sd' ' "$FW_SIG/files")|$(sed -n 2p "$RFC/.bionic/docs/record/wave-x/follow-$HFC.log")|$(bk_f "$RFC" follow result)"
fw_sig ff-d; RFK="$(ff_world)"; HFK="$(ll_head "$RFK")"; FFN=d.test.mjs
printf 'test-command: bash ci/one.sh\ntest-files: *d.test.mjs\n' > "$RFK/.bionic/config.yaml"; bk_red "$RFK" 1
_wt_debt_write "$(line_record "$(ll_plan "$RFK")")" d1 T1 wt/T1 "$HFK" $FFN T9
bk_land "$RFK" T1 tests/$FFN fail; bk_land "$RFK" T2 ./$FFN fail; KFK2="$BK_M"; bk_land "$RFK" T3 t/$FFN fail; KFK3="$BK_M"
bk_red "$RFK" 2; ff_brk() { bk_of "$(bk_brk "$RFK" "$KFK3" "$1")" merge rows why; }
expect_eq "(FF6) AC-33.2 three declared files of one name, one red a debt: the search runs each other by its declared command and names its own merge" \
  "./$FFN,t/$FFN,$FFN|$KFK2|T2||$KFK3|T3||-|-|debt" "$(bk_f "$RFK" follow red)|$(ff_brk ./$FFN)|$(ff_brk t/$FFN)|$(ff_brk $FFN)"
expect_eq "(FF8) a file no version holds names no merge; a bare name tests/ lacks is the one file of that name" \
  "u/$FFN none the file was not found at ${KFK3:0:12}|t/$FFN" \
  "$(cd "$RFK" && line_break_find "$(ll_plan "$RFK")" "$KFK3" - u/$FFN 2>/dev/null)|$(_line_suite_at "$RFK" "$HFK" $FFN)"
fw_set "$RFK" base-sha "$KFK2"
FF9="$(for f in "regression record/wave-x/follow-$KFK3.log" "inherited $FFN" "inherited ./$FFN" "inherited t/$FFN"; do
  ( cd "$RFK" && bash "$REPO/hooks/session-poker.sh" proof-add $f >/dev/null 2>&1 ); printf '%s' $?; done)"
expect_eq "(FF9) each runs at the base by the declared command into its own log; two are inherited, the one green there stays owed" \
  "0001|$FFN,./$FFN|t/$FFN,-|$FFN,t/$FFN,tests/$FFN" "$FF9|$(proof_inherited "$(ll_plan "$RFK")")|$(_proof_whole_runs "$(ll_plan "$RFK")" | cut -f2 | paste -sd, -)|$(
  sed -n 's/^command: bash ci.one.sh //p' "$RFK"/.bionic/docs/record/wave-x/inherited-* | LC_ALL=C sort | paste -sd, -)"

ff_probe() { bash -c '. "$1"; gate_ask_here p work probe --within 0 2>/dev/null; r=$?; [ "$r" != 0 ] || gate_end "$GATE_ASK_ID" 0; echo "$r"' _ "$REPO/payload/scripts/lib/gate.sh"; }   # -> a test's ask, its rc
ff_alone() {  # <root> <what its runner notes> -> <kinds asked for the run, `under` for a file of it>|<a test's ask while it is held>|<after it>
  local top beside; top="$(fw_top)"; : > "$FW_SIG/hold"
  follow_ensure "$(ll_plan "$1")"; fw_mine "$1"; wait_for 30 test -s "$FW_SIG/$2"; beside="$(ff_probe)"
  rm -f "$FW_SIG/hold"; wait_for 60 fw_has "$1" follow 1; wait_for 30 fw_idle "$1"
  printf '%s|%s|%s' "$(for f in "$BIONIC_GATE_DIR"/requests/[0-9]*; do
    [ "${f##*/}" -le "$top" ] || /usr/bin/grep -qx key=probe "$f" || awk -F= '$1 == "kind" { k = $2 } $1 == "under" { k = k " under" } END { print k }' "$f"; done | paste -sd, -)" "$beside" "$(ff_probe)"
}
fw_sig ff-e; RFE="$(ff_world)"; FF7="$(ff_alone "$RFE" files)"
fw_sig ff-f; RFP="$(fw_world)"; fw_runner "$RFP" ci/check.sh project >/dev/null
printf 'regression-command: bash ci/check.sh\n' > "$RFP/.bionic/config.yaml"; FF7="$FF7 $(ff_alone "$RFP" project.runs)"
fw_sig ff-g; RFO="$(fw_world)"; FF7="$FF7 $(ff_alone "$RFO" runner.runs)"
expect_eq "(FF7) AC-33.5 declared files, a project's one command and this tool's runner: each run asks for itself once, as kind whole, each declared file under it, and a test asked while it runs waits, where one asked after it is admitted (asked|beside|after)" \
  "whole,work under,work under,work under,work under|75|0 whole|75|0 whole|75|0" "$FF7"

section "§CONFIG-REGRESSION: a project's standing regression: value prints with its source, and the plan alone sets the run's (AC-20.2)"
# fails-when: the configuration facts leave the project's value out or print it with no source; lib/run.sh
# plan_regression_at reads the project's value for a plan that states none, so the run follows the project and not its plan.
fw_sig cr-a; RCR="$(fw_world)"; PCR="$(ll_plan "$RCR")"
printf 'regression: end\n' >> "$RCR/.bionic/config.yaml"
cr_end() { case "$(bash -c '. "$1/run.sh" && plan_regression_at "$2"' _ "$REPO/payload/scripts/lib" "$PCR")" in end) echo end ;; *) echo not-end ;; esac; }   # -> whether the plan reads end
CRF="$(cd "$RCR" && bash "$REPO/payload/scripts/reader.sh" "$PCR" facts step0 2>&1)"; CR0="$(cr_end)"
fw_set "$RCR" regression end
expect_eq "(CR1) the facts print the project's value and its source; a plan with no line does not read it, and one stating end does" \
  "1|not-end|end" "$(printf '%s\n' "$CRF" | /usr/bin/grep -cxF 'project regression: end · from config.yaml')|$CR0|$(cr_end)"

section "§FOLLOW-NAMES: the names that stand for a whole run are one list: the writer, the shell test and the awk function are made from it"
# fails-when: a name the writer prints is a whole run to one reader and a file to another; or the writer, a reader or the
# name a red falls back to is spelt apart from the list, so a name changed in the list is not changed there.
fw_sig nm; NM="$(fw_world)"; NM_LIB="$REPO/payload/scripts/lib"
NM_PROJECT=$'regression-command: bash ci/all.sh\n'; NM_FILES=$'test-command: bash ci/one.sh\ntest-files: t/*.test.mjs\n'
nm_unit() { printf '%s' "$2" > "$NM/.bionic/config.yaml"; bash -c '. "$1/follow.sh" && _follow_unit "$2" HEAD' _ "$1" "$NM"; }  # <lib> <config> -> the writer's name
nm_units() { printf '%s|%s|%s' "$(nm_unit "$1" "")" "$(nm_unit "$1" "$NM_PROJECT")" "$(nm_unit "$1" "$NM_FILES")"; }   # <lib>
nm_reads() {  # <lib> <name>... -> per name `<name>:<the shell test's rc>:<the awk function's answer>`
  bash -c '. "$1/follow.sh" || exit 9; shift
    for n; do follow_whole "$n"; s=$?; printf "%s:%s:%s " "$n" "$s" "$(awk -v t="$n" "$_FOLLOW_WHOLE_AWK"" BEGIN { print follow_whole(t) }")"; done' _ "$@"
}
nm_fallback() {  # <lib> -> the unit a red file is named by when no command reads at the head
  bash -c '. "$1/follow.sh" || exit 9; o="$2"; : > "$o"
    _follow_command() { return 1; }; _follow_alone() { return 1; }; _follow_whole_said() { :; }; proof_debts() { :; }; follow_owed() { :; }
    line_break_event() { printf "%s" "$4" > "$o"; }
    follow_breaks plan root head gone.test.sh log >/dev/null; cat "$o"' _ "$1" "$WORLD_ROOT/nm-fallback"
}
expect_eq "(NM1) the writer names each of the three commands a project can prove with" \
  "tests/run.sh|regression-command|test-files" "$(nm_units "$NM_LIB")"
expect_eq "(NM2) each of those names is a whole run to the shell test and to the awk function alike, and a test file to neither" \
  "tests/run.sh:0:1 regression-command:0:1 test-files:0:1 a/run.sh:1:0 " \
  "$(nm_reads "$NM_LIB" tests/run.sh regression-command test-files a/run.sh)"
expect_eq "(NM2b) …whatever separator the caller set" "test-files:0 |tests/run.sh" \
  "$(bash -c '. "$1/follow.sh" || exit 9; IFS=$'"'"'\t'"'"'; follow_whole test-files; printf "test-files:%s |%s" $? "$(_follow_name runner)"' _ "$NM_LIB")"
NM_MUT="$WORLD_ROOT/nm-lib"; cp -R "$NM_LIB" "$NM_MUT"
sed -e 's|runner=tests/run\.sh|runner=ci/new-runner|' -e 's|project=regression-command|project=new-project|' -e 's|files=test-files|files=new-files|' \
  "$NM_LIB/follow.sh" > "$NM_MUT/follow.sh"
expect_eq "(NM3) with the three names changed in the list alone, the writer prints the new ones and both readers take them, the old one gone" \
  "ci/new-runner|new-project|new-files~new-runner:0:1 new-project:0:1 new-files:0:1 test-files:1:0 " \
  "$(nm_units "$NM_MUT")~$(nm_reads "$NM_MUT" new-runner new-project new-files test-files)"
expect_eq "(NM4) …and the name a red file falls back to, with no command to read, is the list's runner" \
  "test=tests/run.sh|test=ci/new-runner" "$(nm_fallback "$NM_LIB")|$(nm_fallback "$NM_MUT")"
nm_ev() { RUN_LOG="$(line_record "$(ll_plan "$NM")")" log_append "$@" rc=0 log=x evidence=x; }
nm_ev follow head=aaaaaaa result=green; nm_ev proof kind=regression head=bbbbbbb; nm_ev proof kind=timed head=ccccccc
nm_results() {  # <lib> -> the versions each calls run
  bash -c '. "$1/follow.sh"; bionic_need fill.sh fill_facts_load; fill_facts_load "$2"; echo $_FILL_WHOLE
    for h in aaaaaaa bbbbbbb ccccccc; do ! follow_result "$2" $h >/dev/null || echo $h; done' _ "$1" "$(ll_plan "$NM")" | paste -sd' ' -
}
sed 's/=follow$/=none/; s/=regression$/=timed/' "$NM_LIB/reader.sh" > "$NM_MUT/reader.sh"
expect_eq "(NM5) the hold and follow_result read one list" \
  "aaaaaaa bbbbbbb aaaaaaa bbbbbbb|ccccccc ccccccc" "$(nm_results "$NM_LIB")|$(nm_results "$NM_MUT")"

section "§REGENERATED: a merge that clashes only in files the project names as generated lands with them made again; any other clash returns the row (AC-32.1, AC-32.2)"
# fails-when: the clash returns the row (RG1, RG5); a file no setting names is settled, or a command runs for it (RG2); the
# row's own words are read (RG3); a file its command did not make is committed (RG4); the publish makes a candidate no check read (RG6).
# The generated file is a registry file, so the publish does not count it as shared and tries the merge itself.
RG_F=tests/CENSUS.md; RG_MAKE="$WORLD_ROOT/rg-make.sh"; RG_LOOK="$WORLD_ROOT/rg-look.sh"
cat > "$RG_MAKE" <<'MK'
#!/bin/bash
# <runs file> [<exit code>] [<file it takes away>]: makes the generated file, count.txt and side.txt, which no setting names
echo run >> "$1"
cat part/* > tests/CENSUS.md; cat part/* | grep -c . > count.txt; echo remade > side.txt
rm -f "${3:-none}"; exit "${2:-0}"
MK
printf '%s\n' 'echo "$(git rev-parse HEAD) $(paste -sd, - < tests/CENSUS.md)" >> "$1"' > "$RG_LOOK"
rg_commit() {  # <tree> <part> [<hand.txt's words>]
  printf '%s\n' "$2" > "$1/part/$2"; ( cd "$1" && bash "$RG_MAKE" /dev/null )
  git -C "$1" checkout -q -- count.txt side.txt; [ -z "${3:-}" ] || printf '%s\n' "$3" > "$1/hand.txt"
  git -C "$1" add -- part "$RG_F" hand.txt && git -C "$1" commit -qm "part $2"
}
rg_world() {  # <name> <the command naming the generated file> [<hand.txt clashes too>] -> root; the head is not yet moved
  local r
  r="$(ll_rworld)" && mkdir "$r/part" && printf 'as it was\n' | tee "$r/count.txt" "$r/side.txt" > "$r/hand.txt" || return 1
  git -C "$r" add count.txt side.txt; rg_commit "$r" 0
  git -C "$r/.worktrees/T1" merge -q --no-edit wave/x && rg_commit "$r/.worktrees/T1" 1 ${3:+"by T1"} || return 1
  printf '%s\n' "landing-command: bash $RG_LOOK $WORLD_ROOT/$1.look" "generated $RG_F: $2" "generated count.txt: $2" >> "$r/.bionic/config.yaml"
  printf '%s' "$r"
}
rg_runs() { ll_lines "$WORLD_ROOT/$1.runs"; }
rg_made() { local f; for f in "$RG_F" count.txt side.txt; do git -C "$1" show "wave/x:$f" | paste -sd, -; done | paste -sd' ' -; }   # <root> -> the three files at the head
rg_folder() { ( cd "$1" && git rev-parse HEAD && git status --porcelain && cat hand.txt count.txt "$RG_F" ) | cksum; }   # <tree>

RG="$(rg_world rg1 "bash $RG_MAKE $WORLD_ROOT/rg1.runs")"; rg_commit "$RG" 2; HG="$(ll_head "$RG")"; TG="$(git -C "$RG/.worktrees/T1" rev-parse HEAD)"
ll_verb "$RG" T1; KG="$(ll_head "$RG")"
expect_eq "(RG1) the row lands, a merge of its commit onto the head" "0 $HG $TG" "$LL_RC $(pa_parents "$RG" "$KG")"
expect_eq "(RG1) …each named file made on the merged code by one run of their one command, and the file no setting names left out" \
  "1 0,1,2 3 as it was" "$(rg_runs rg1) $(rg_made "$RG")"
expect_eq "(RG1) …and the landing's command ran on that commit" "$KG 0,1,2" "$(cat "$WORLD_ROOT/rg1.look" 2>/dev/null)"

RG2="$(rg_world rg2 "bash $RG_MAKE $WORLD_ROOT/rg2.runs" hand)"; rg_commit "$RG2" 2 "by the head"; HG2="$(ll_head "$RG2")"
TG2="$RG2/.worktrees/T1"; WG2="$(rg_folder "$TG2")"
ll_verb "$RG2" T1
expect_eq "(RG2) with a hand-written file clashing too the row comes back naming both, and nothing is published" \
  "1 $HG2 CONFLICT T1 hand.txt,$RG_F"$'\n'"run: git -C $TG2 merge $HG2" "$LL_RC $(ll_head "$RG2") $LL_OUT"
expect_eq "(RG2) …no command ran, and the writer's folder is as it was" "0 $WG2" "$(rg_runs rg2) $(rg_folder "$TG2")"
rm -rf "$TG2/.bionic"; mkdir "$TG2/.bionic"; sed "s,count.txt,hand.txt," "$RG2/.bionic/config.yaml" > "$TG2/.bionic/config.yaml"
git -C "$TG2" add -f .bionic/config.yaml && git -C "$TG2" commit -qm "T1: names hand.txt as generated"
LTG="$(landing_tree_take "$RG2")"
expect_eq "(RG3) a setting the row commits names nothing: both files clash still, and no command ran" "hand.txt,$RG_F 1 0" \
  "$(line_build "$LTG" "$HG2" "$(git -C "$TG2" rev-parse HEAD)" wt/T1 "$RG2") $? $(rg_runs rg2)"
landing_tree_free "$LTG"

for RGC in "bash $RG_MAKE $WORLD_ROOT/rg4.runs 3" true "bash $RG_MAKE /dev/null 0 count.txt"; do
  RG4="$(rg_world rg4 "$RGC")"; rg_commit "$RG4" 2; HG4="$(ll_head "$RG4")"; ll_verb "$RG4" T1
  expect_eq "(RG4) a command that fails, makes nothing or takes a named file away (${RGC##* }) returns the row, and nothing is published" \
    "1 1 $HG4" "$LL_RC $(grep -cxF "CONFLICT T1 $RG_F" <<< "$LL_OUT") $(ll_head "$RG4")"
  expect_contains "(RG4) …its words saying why" "generated: " "$LL_OUT"
done
expect_eq "(RG4) …the failing one having run" "1" "$(rg_runs rg4)"

RG5="$(rg_world rg5 "bash $RG_MAKE $WORLD_ROOT/rg5.runs")"; rg_commit "$RG5" 2
LL_OUT="$( cd "$RG5" && bash "$SPAWN" land "$RG5/.worktrees/T1" --by-hand --reason 'by hand' 2>&1 )"; LL_RC=$?
expect_eq "(RG5) a landing by hand makes them again too" "0 1 0,1,2 3 as it was" "$LL_RC $(rg_runs rg5) $(rg_made "$RG5")"

RG6="$(rg_world rg6 "bash $RG_MAKE $WORLD_ROOT/rg6.runs")"; ll_ready "$RG6" T1 - >/dev/null
KG6="$(ll_cand "$RG6" T1 "$(ll_head "$RG6")")"; ll_green "$RG6" T1 "$KG6"; rg_commit "$RG6" 2; HG6="$(ll_head "$RG6")"
ll_pub "$RG6" T1
expect_eq "(RG6) the publish makes nothing: a clash the head brought since the check sends the row to be built and checked again" \
  "3 0 $HG6" "$LL_RC $(rg_runs rg6) $(ll_head "$RG6")"
expect_contains "(RG6) …naming the file" "REBUILD T1 — $RG_F changed on the head since its check; cause=conflict" "$LL_OUT"

section "§CUTS-FORM: a row changing a test file is held to the whole cuts record, in record-check's words"
# fails-when: a line off its form lands or is refused in other words (CF1); one in form (CF2) or no test change (CF3) is refused.
RCF="$(ll_rworld)"; CFD="$RCF/.bionic/docs/record/wave-x"; mkdir -p "$CFD"
printf '── ONE\nFAIL: x\n── TWO\n' > "$CFD/cf.log"; CFR="red: record/wave-x/cf.log"
cf_land() { echo "$2" > "$CFD/cuts.md"; ll_verb "$RCF" "$1"; }
for CFL in "rewrite: tests/a.test.sh § TWO · fault: x · $CFR" "rewrite: tests/a.test.sh § ONE · $CFR" "- tests/a.test.sh, prose"; do
  cf_land T1 "$CFL"
  CFS="$(cd "$RCF" && bash "$REPO/hooks/session-poker.sh" record-check record/wave-x/cuts.md 2>&1 | sed -n 's/.*cuts\.md, \(line 1: .*\)\. Nothing was.*/\1/p')"
  expect_eq "(CF1) refused, nothing published: $CFL" \
    "1  LINT T1 CUT record/wave-x/cuts.md — ${CFS:-none}" "$LL_RC $(own_rows "$RCF") $(grep ^LINT <<< "$LL_OUT")"
done
expect_contains "(CF1) …naming the forms" "the forms are cut: " "$LL_OUT"
cf_land T1 "rewrite: tests/a.test.sh § ONE · fault: x · $CFR"
expect_eq "(CF2) in form: lands" "0 T1:queue" "$LL_RC $(own_rows "$RCF")"
( cd "$RCF/.worktrees/T2" && git reset -q --hard wave/x && git commit -q --allow-empty -m x )
cf_land T2 "$CFL"
expect_eq "(CF3) no test changed: lands" "0 T1:queue T2:queue" "$LL_RC $(own_rows "$RCF")"

section "§CHANGE-ASKED: before a row that writes code lands, a fresh model is asked about its change with the code it leaves (AC-8.4)"
# fails-when: a code change lands with no answer logged and no line saying so (CA1, CA4); the ask lacks the change, its message or
# the code after it, or can read .bionic (CA1); a candidate built again asks again, or a new commit does not (CA2, CA3); prose is
# asked about (CA5); the door fixture's commands find a claude other than the silent one (CA6).
CA_DIR="$WORLD_ROOT/model"; mkdir -p "$CA_DIR"
# The stand-in model keeps the ask, the last line of the row's suite where it runs, and whether .bionic is there.
cat > "$CA_DIR/claude" <<'CAM'
#!/bin/sh
d="${0%/*}"; echo ask >> "$d/count"; cat > "$d/last"
{ tail -1 tests/a.test.sh; [ ! -e .bionic ] || echo "holds .bionic"; } > "$d/code"; cat "$d/reply"
CAM
chmod +x "$CA_DIR/claude"; PATH="$CA_DIR:$PATH"; export PATH
ca_model() { jq -cn --arg r "$1" '{result: $r, total_cost_usd: 0.5}' > "$CA_DIR/reply"; : > "$CA_DIR/count"; }   # <the answer every ask from here gets>
ca_said() { ll_field "$(ll_ev "$1" opinion | grep '|form=change')" answer; }
ca_field() { ll_field "$(ll_ev "$1" published | tail -1)" asked; }
CA_LINE='# touched by the landing fixture'

ca_model '{"ok": true}'; RC1="$(ll_rworld)"
echo note > "$RC1/.bionic/note"; git -C "$RC1" add -f .bionic/note && git -C "$RC1" commit -qm "a project that tracks a note"; ll_verb "$RC1" T1
expect_eq "(CA1) T1 lands, its change asked about once, the answer logged and nothing to note" "0 T1:queue 1 pass|" \
  "$LL_RC $(own_rows "$RC1") $(ll_lines "$CA_DIR/count") $(ca_said "$RC1")|$(ca_field "$RC1")"
expect_contains "(CA1) …the ask holds the change" $'\n'"+$CA_LINE" "$(< "$CA_DIR/last")"
expect_contains "(CA1) …and its commit's message" "T1: touches the suites it lands on" "$(< "$CA_DIR/last")"
expect_eq "(CA1) …and is put in the code as the change leaves it, with no .bionic" "$CA_LINE" "$(< "$CA_DIR/code")"

ca_model '{"ok": true}'; RC2="$(ll_rworld)"; printf 'landing-command: false\n' >> "$RC2/.bionic/config.yaml"
ll_verb "$RC2" T1; CA2="$LL_RC $(ll_lines "$CA_DIR/count")"
git -C "$RC2" commit -q --allow-empty -m "the head moves"; ll_verb "$RC2" T1
expect_eq "(CA2) returned by the project's command and sent again at one commit, on a moved head, it is not asked about again" \
  "1 1|1 1" "$CA2|$LL_RC $(ll_lines "$CA_DIR/count")"
git -C "$RC2/.worktrees/T1" commit -q --allow-empty -m "T1: again"; ll_verb "$RC2" T1
expect_eq "(CA3) …and at a new commit it is" "1 2" "$LL_RC $(ll_lines "$CA_DIR/count")"

ca_model 'no answer here'; RC4="$(ll_rworld)"; ll_verb "$RC4" T1
expect_eq "(CA4) with no answer T1 lands, and its landing says so" "0 T1:queue none|gave no answer, so it stands unchecked: unreadable reply" \
  "$LL_RC $(own_rows "$RC4") $(ca_said "$RC4")|$(ca_field "$RC4")"
ca_model x; ( cd "$RC4" && . "$LINE" && _line_load_proof && _LINE_LT="$(landing_tree_take "$RC4")" && for i in 1 2; do line_change_asked "$(ll_plan "$RC4")" "$RC4" T1 "$(ll_head "$RC4")^" "$(ll_head "$RC4")"; done; landing_tree_free "$_LINE_LT" )
expect_eq "(CA4) …one check asks once of a commit, however often its candidate is built" 1 "$(ll_lines "$CA_DIR/count")"

ca_model '{"ok": true}'; RC5="$(ll_world)"; git -C "$RC5/.worktrees/T1" reset -q --hard wave/x; echo prose > "$RC5/.worktrees/T1/README.md"
git -C "$RC5/.worktrees/T1" add README.md && git -C "$RC5/.worktrees/T1" commit -qm "T1: prose"; ll_launch "$RC5" T1 ""; ll_verb "$RC5" T1
expect_eq "(CA5) a change of prose alone lands unasked" "0 T1:queue 0 |" "$LL_RC $(own_rows "$RC5") $(ll_lines "$CA_DIR/count") $(ca_said "$RC5")|$(ca_field "$RC5")"

# ca_client <PATH before the door's library loads> [<folder put on PATH after>] -> what a door_run command finds as claude, and
# one on the pull request's PATH: silent, or its folder's name. Its world and temporary folder are its own; what is found is
# never run.
CA_W="$WORLD_ROOT/ca6"; CA_STUB="$REPO/tests/lib/stub-bin"; CA_P="${PATH#"$CA_DIR:"}"; CA_BARE="$CA_W-live:${CA_P//"$CA_STUB:"/}"
mkdir -p "$CA_W/h" "$CA_W/kit" "$CA_W-tmp/own" "$CA_W-live"
for i in "$CA_W/kit" "$CA_W-tmp/own" "$CA_W-live"; do : > "$i/claude"; chmod +x "$i/claude"; done
ca_client() ( WORLD_ROOT="$CA_W"; export TMPDIR="$CA_W-tmp"; PATH="$1"; . "$REPO/tests/lib/rehearsal.sh" || exit 1; PATH="${2:+$2:}$PATH"; rh_host "$CA_W/h"
  door_run "$CA_W/h" bash -c 'command -v claude'; a="$DOOR_OUT"; door_run "$CA_W/h" env PATH="$RH_GHPATH" bash -c 'command -v claude'
  for i in "$a" "$DOOR_OUT"; do cmp -s "$i" "$CA_STUB/claude" && printf 'silent ' || { i="${i%/claude}"; printf '%s ' "${i##*/}"; }; done )
expect_eq "(CA6) a command of the door fixture never finds the live claude, in a suite or outside one" "silent silent | silent silent " \
  "$(ca_client "$CA_P:$CA_W-live")| $(ca_client "$CA_BARE")"
expect_eq "(CA6) …a suite's own is found, put on PATH before the library loads or after, and so is a kit's, the tree's silent one ahead of it or not" \
  "own own | own own | kit kit | kit kit " "$(ca_client "$CA_W-tmp/own:$CA_P")| $(ca_client "$CA_P" "$CA_W-tmp/own")| $(ca_client "$CA_STUB:$CA_W/kit:$CA_BARE")| $(ca_client "$CA_W/kit:$CA_BARE")"

section "§CHANGE-NOTED: only an objection naming existing code returns the row, and only with the rule on; any other lands and is noted (AC-8.5)"
# fails-when: an objection of another kind, or any with the rule off, holds the landing (CN1); the note is dropped or told twice
# (CN1, CN2); a landing by hand is not asked, or is sent back to the queue (CN3); the rule is on over no measured row (CN4).
cn_lib() { mkdir -p "$1" && cp -R "$REPO/payload/scripts" "$1/" && sed -i.was "s/^OPINION_RETURNS=.*/OPINION_RETURNS=$2/" "$1/scripts/lib/opinion.sh"; }   # <dir> <on|off>
cn_lib "$WORLD_ROOT/cn-on" on; cn_lib "$WORLD_ROOT/cn-off" off
CN_B='"searched": [{"for": "the total", "nearest": "lib/sum.sh:3", "same": true}]'
while IFS='~' read -r CN_W CN_SET CN_A CN_WANT; do
  ca_model "$CN_A"; RN1="$(ll_rworld)"
  LL_LIB="$WORLD_ROOT/cn-$CN_SET/scripts/lib" ll_drive "$RN1" T1 "$WORLD_ROOT/cn.out"; CN_BG=$!
  ll_wait_file "$WORLD_ROOT/cn.out.rc" 1200 || ll_kill_bg "$CN_BG" "$RN1"
  expect_eq "(CN1) $CN_W" "$CN_WANT" "$(own_rows "$RN1")|$(ll_field "$(ll_ev "$RN1" returned)" why)|$(ca_field "$RN1")|$(grep -c '^BUILT T1 lib/sum.sh:3' "$WORLD_ROOT/cn.out")"
  rm -f "$WORLD_ROOT"/cn.out*
done <<CNT
with the rule on, one naming existing code returns the row, naming it~on~{"ok": false, "reason": "Twice.", $CN_B}~|built||1
with it off, the same one lands and is noted~off~{"ok": false, "reason": "Twice.", $CN_B}~T1:queue||objects: Twice. · already built: lib/sum.sh:3|0
with it on, one naming no existing code lands and is noted~on~{"ok": false, "reason": "A symptom."}~T1:queue||objects: A symptom.|0
CNT
ca_model '{"ok": false, "reason": "A symptom."}'; RN2="$(ll_rworld)"
cn_tick() { ( cd "$RN2" && env -u CLAUDECODE CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$BIONIC_HOOKS_DIR/session-poker.sh" tick 2>&1 ) | grep -E "^poker: (NOTE|${1:-NOTE}) "; }
cn_tick >/dev/null; ll_verb "$RN2" T1; CN2="$(cn_tick)"
expect_eq "(CN2) the next tick notes it, once" "poker: NOTE T1 $(ll_head "$RN2") — a fresh model asked about its change objects: A symptom.|" "$CN2|$(cn_tick)"
( . "$LINE" && line_published_event "$(ll_plan "$RN2")" row=T1 "commit=$(ll_head "$RN2")" kind=hand by=x why=again "asked=objects: Again." suites=none ) >/dev/null
expect_match "(CN2) …and a tick with nothing else to tell notes one too" "poker: NOTE T1 * objects: Again.
poker: unchanged since *" "$(cn_tick unchanged)"

ca_model "{\"ok\": false, \"reason\": \"Twice.\", $CN_B}"; RN3="$(ll_rworld)"; HN3="$(ll_head "$RN3")"
LL_OUT="$( cd "$RN3" && bash "$WORLD_ROOT/cn-on/scripts/spawn-worktree.sh" land "$RN3/.worktrees/T1" --by-hand --reason 'by hand' 2>&1 )"; LL_RC=$?
expect_eq "(CN3) a landing by hand is asked too: returned, nothing published, and not sent to the queue" "2 $HN3 1 1 0" \
  "$LL_RC $(ll_head "$RN3") $(grep -c '^BUILT T1 ' <<< "$LL_OUT") $(grep -c 'REFUSED reason=returned ' <<< "$LL_OUT") $(grep -c '^run: ' <<< "$LL_OUT")"

# cn_rule <on|off> <RECORD.md> -> 0 when off, or the record measures the cases that name a commit.
CN_X="$REPO/tests/opinion-exam"; CN_Q="$(bash "$CN_X/score.sh" --question)"; CN_K="$(sed -n 's/^EXAM_MARK=//p' "$CN_X/score.sh")"
cn_rule() { [ "$1" != on ] || bash "$CN_X/score.sh" --measured --record "$2" $(jq -r 'to_entries[] | select(.value.commit) | .key' "$CN_X/cases.json"); }
# cn_has <case>: its newest tracked row; cn_row <right>: the changes' row with K that many right.
cn_has() { grep " $1 objected " "$CN_X/RECORD.md" | tail -1; }
cn_row() { cn_has I | sed "s/K passed [0-9]*/K passed $1/"; }
cn_says() { cat > "$WORLD_ROOT/cn-record"; cn_rule on "$WORLD_ROOT/cn-record"; echo $?; }
expect_eq "(CN4) on over its cases at the mark; not under it, or another question or case text" "0 1 1 1" \
  "$(cn_row "$CN_K" | cn_says) $(cn_row $((CN_K - 1)) | cn_says) $(cn_row "$CN_K" | sed "s/| $CN_Q |/| 0 |/" | cn_says) $(cn_row "$CN_K" | sed "s/| $CN_Q | [0-9]* |/| $CN_Q | 0 |/" | cn_says)"
expect_eq "(CN4) a row without them says nothing; the newest with them decides" "0 1 1 0" \
  "$({ cn_row "$CN_K"; cn_has E; } | cn_says) $(cn_has E | cn_says) $({ cn_row "$CN_K"; cn_row 0; } | cn_says) $({ cn_row 0; cn_row "$CN_K"; } | cn_says)"
expect_true "(CN4) …and as it stands it may" cn_rule "$(sed -n 's/^OPINION_RETURNS=//p' "$REPO/payload/scripts/lib/opinion.sh")" "$REPO/tests/opinion-exam/RECORD.md"

section "§WORLD: a world that lies inside a checkout ends the suite that sourced it"
# fails-when: the refusal returns to the sourcing suite, which goes on and commits the checkout's tracked change.
WL_CO="$WORLD_ROOT/leak-co"; mkdir -p "$WL_CO/tmp"
git -C "$WL_CO" init -q && printf 'a\n' > "$WL_CO/f" && git -C "$WL_CO" add f \
  && git -C "$WL_CO" commit -qm base && printf 'b\n' > "$WL_CO/f"
WL_HEAD="$(git -C "$WL_CO" rev-parse HEAD 2>/dev/null)"
WL_OUT="$(cd "$WL_CO" && TMPDIR="$WL_CO/tmp" bash -c '. "$1"; git -C "${WL_NONE:-}" commit -qam leaked; echo went-on' \
  _ "$REPO/tests/lib/world.sh" 2>&1)"; WL_RC=$?
expect_eq "WORLD-1 the suite ends at the refusal: its line, a failing exit, nothing after it run, the checkout's head unmoved" \
  "1|1|0|$WL_HEAD" "$(grep -c 'lies inside a git checkout' <<< "$WL_OUT")|$WL_RC|$(grep -c went-on <<< "$WL_OUT")|$(git -C "$WL_CO" rev-parse HEAD 2>/dev/null)"
expect_nonempty "WORLD-1a precondition: the scratch checkout has a head to compare" "$WL_HEAD"

finish
