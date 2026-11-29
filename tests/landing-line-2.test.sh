#!/bin/bash
# tests/landing-line-2.test.sh — the landing line, part 2 of 2: §INPUTS through §LAND-RC-HAND, then the landing's
# settlement: §SAMESITE, §CARRIED, §CELL; the hand-holds count's §STARTER.
#
# One landing-line.test.sh promised more than the suite bar, ten minutes of the gate's promise, so it runs as two
# suites cut at a section boundary. Its governing header, its model world and the helpers both parts share are in
# tests/landing-line.prelude.sh, sourced below after the framework.
#
# Usage: bash tests/landing-line-2.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/landing-line.prelude.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"

ll_carrier_env; printf '0\n' > "$CLAUDE_CONFIG_DIR/bionic/reserve"   # part 1's carrier environment (tests/landing-line.prelude.sh); the rows read the share's room whole

section "§INPUTS: the poll and --within read as numbers (read-structure-p12 #7, read-adversarial-p12 #4)"
expect_eq "(i1) BIONIC_LINE_POLL that is no number falls back to 1 s; a decimal one is kept" "1 0.2" \
  "$(BIONIC_LINE_POLL=abc bash -c '. "$1" && printf %s "$LINE_POLL"' _ "$LINE") $(BIONIC_LINE_POLL=0.2 bash -c '. "$1" && printf %s "$LINE_POLL"' _ "$LINE")"
RI="$(ll_rworld)"
ll_verb "$RI" T1 --within 08
expect_eq "(i2) --within 08 is eight seconds, not an octal error: the 5 s suite runs and lands" "0" "$LL_RC"

# ============================================================================ the landing's environment
#
# A suite proved at a landing starts as the whole run starts it, through lib/suite.sh: INT and QUIT at their
# defaults (job control on around each of the landing's two spawns), BIONIC_GATE_DIR unset in the suite, the
# runner's admission in BIONIC_GATE_ADMIT. Each fixture pins its OWN starting dispositions with perl, as slots K6
# does: a shell started in the background without job control has INT and QUIT ignored at entry, and nothing below
# it can reset that.
LL_SUITE_LIB="${REPO}/payload/scripts/lib/suite.sh"
ll_dfl() { perl -e '$SIG{INT} = $SIG{QUIT} = "DEFAULT"; exec @ARGV or exit 126' "$@"; }
# The K6 controls of tests/slots.test.sh as a suite of their own, with the store and admission it sees.
LL_K6_BODY="$(cat <<'K6'
f=0; n=0
k6_row() { n=$((n + 1)); if [ "$2" = "$3" ]; then echo "PASS: $1"; else echo "FAIL: $1 (got: $3)"; f=$((f + 1)); fi; }
echo "entry: $(trap -p INT QUIT | tr '\n' ' ')"
k6_row "K6.1-like the INT trap runs" "got-int after" "$(echo $(bash -c 'trap "echo got-int" INT; kill -INT $$; sleep 0.2; echo after' 2>&1))"
k6_row "K6.3-like the QUIT trap runs" "got-quit after" "$(echo $(bash -c 'trap "echo got-quit" QUIT; kill -QUIT $$; sleep 0.2; echo after' 2>&1))"
k6_row "K6.5-like a process below dies of INT" "rc=130" "$(bash -c "sh -c 'kill -INT \$\$; echo survived'; echo \"rc=\$?\"" 2>&1)"
k6_row "the gate store is not the suite's" "unset" "${BIONIC_GATE_DIR-unset}"
echo "admit=${BIONIC_GATE_ADMIT-unset}"
echo "cwd=$(pwd -P)"
echo; echo "a.test.sh: $((n - f))/$n passed, $f failed  sections=1 setup=0"; [ "$f" -eq 0 ]
K6
)"
LL_SX="$WORLD_ROOT/suite-driver.sh"
cat > "$LL_SX" <<'SX'
#!/bin/bash
# <suite.sh> <start|exec> <tree> <suite> [admission]: the primitive, called from a shell of its own;
# LL_MUTANT is a sed over bionic_job.
. "$1" || exit 99
if [ -n "${LL_MUTANT:-}" ]; then eval "$(declare -f bionic_job | sed "$LL_MUTANT")"; fi
if [ "$2" = start ]; then
  bionic_suite_start ${5:+--admit "$5"} "$3" "$4" || { echo "start-rc=$?"; exit 0; }
  wait "$BIONIC_SUITE_PID"; echo "rc=$?"
else
  bionic_suite_exec ${5:+--admit "$5"} "$3" "$4"; echo "rc=$?"
fi
SX
ll_k6_tree() {  # <dir> -> a directory holding probe.sh, the K6 body
  mkdir -p "$1" && printf '#!/bin/bash\n%s\n' "$LL_K6_BODY" > "$1/probe.sh" && (cd "$1" && pwd -P)
}

section "§SIGNALS: a suite at a landing keeps its signal traps, and the whole run's store and admission (AC-7.1)"
# fails-when: slots K6.1, K6.3 or K6.5 is red under ready at a head where the suite is green through the door.
expect_true "(sig0) perl, which pins each fixture's own starting dispositions, is on PATH" command -v perl
expect_nonempty "(sig0) the caller's environment names a gate store (the world's), which the suite must not inherit" "${BIONIC_GATE_DIR:-}"
SXT="$(ll_k6_tree "$WORLD_ROOT/sx")"
G1="$(cd "$WORLD_ROOT" && ll_dfl bash "$LL_SX" "$LL_SUITE_LIB" start "$SXT" probe.sh 41 2>&1)"
expect_contains "(sig1-pre) bionic_suite_start ran the suite in its tree" "cwd=$SXT" "$G1"
expect_contains "(sig1) started as a job, its INT trap runs (K6.1)" "PASS: K6.1-like the INT trap runs" "$G1"
expect_contains "(sig1) …its QUIT trap runs (K6.3)" "PASS: K6.3-like the QUIT trap runs" "$G1"
expect_contains "(sig1) …the caller's admission is the suite's BIONIC_GATE_ADMIT" "admit=41" "$G1"
expect_contains "(sig1) …and its exit code is the suite's" "rc=0" "$G1"
expect_absent "(sig1) …no row of it fails" "FAIL:" "$G1"
G2="$(cd "$WORLD_ROOT" && BIONIC_GATE_ADMIT=7 ll_dfl bash "$LL_SX" "$LL_SUITE_LIB" start "$SXT" probe.sh 2>&1)"
expect_contains "(sig2-pre) the primitive ran without --admit" "cwd=$SXT" "$G2"
expect_contains "(sig2) with no admission of the caller's, an inherited BIONIC_GATE_ADMIT is left as it was" "admit=7" "$G2"
printf '#!/bin/bash\necho "cwd=$(pwd -P) store=${BIONIC_GATE_DIR-unset} admit=${BIONIC_GATE_ADMIT-unset} held=${BIONIC_HELD-unset}"\nread -r l; echo "stdin=${l:-none}"\nexit 3\n' > "$SXT/rc3.sh"
# THE CALLER'S HOLD. A poker verb holds its command's reads in a folder it names in BIONIC_HELD for every process it
# starts (lib/proof.sh proof_hold_begin), and the regression verb starts the whole run. A suite started under it must
# not read or write that folder: its own fixtures' reads would be served from the command's hold, not from its temp.
# The folder is one the proof trusts: this suite's own pid, alive, this user's, closed to others.
LL_HELD="$(mktemp -d "$WORLD_ROOT/bionic-held-$$.XXXXXX")" && chmod 700 "$LL_HELD"
expect_eq "(sig3-pre) the caller's hold is a folder the proof holds reads in, and the probe run under it reads it" \
  "$LL_HELD|held=$LL_HELD" "$(BIONIC_HELD="$LL_HELD" bash -c '. "$1" && _proof_held_dir && printf %s "$_PROOF_HELD_DIR"' _ "${LL_SUITE_LIB%/suite.sh}/proof.sh")|$(cd "$SXT" && BIONIC_HELD="$LL_HELD" bash rc3.sh </dev/null | grep -o 'held=.*')"
G3="$(cd "$WORLD_ROOT" && printf 'piped\n' | BIONIC_HELD="$LL_HELD" ll_dfl bash "$LL_SX" "$LL_SUITE_LIB" exec "$SXT" rc3.sh 42 2>&1)"
expect_eq "(sig3) bionic_suite_exec runs the suite to its end in its tree, without the store or the caller's hold, with the admission, stdin closed, its rc the suite's" \
  "$(printf 'cwd=%s store=unset admit=42 held=unset\nstdin=none\nrc=3' "$SXT")" "$G3"
G4="$( . "$LL_SUITE_LIB" 2>/dev/null; bionic_suite_exec --admit '' "$SXT" probe.sh 2>&1 )"; G4R=$?
expect_eq "(sig4) an empty --admit is refused (exit 2), naming the flag" "2" "$G4R"
expect_contains "(sig4) …saying so" "--admit" "$G4"
expect_absent "(sig4) …and nothing ran" "cwd=" "$G4"
# MUTANT: job control off in bionic_job. The suite starts as a plain background job, INT and QUIT ignored.
G5="$(cd "$WORLD_ROOT" && LL_MUTANT='s/set -m/:/' ll_dfl bash "$LL_SX" "$LL_SUITE_LIB" start "$SXT" probe.sh 43 2>&1)"
expect_contains "(sig5m-pre) the mutant ran the suite" "cwd=$SXT" "$G5"
expect_contains "(sig5m) MUTANT job control off: the INT trap is not run (the rows can fail)" "FAIL: K6.1-like the INT trap runs" "$G5"

# THE LANDING PATH: T1 lands a suite of the K6 controls through `ready`, said from a shell whose own dispositions
# are the defaults, as the door's and the whole run's are; the line's drainer, started detached, carries it.
world_cost a.test.sh 5 0.5 5
ll_verb_dfl() {  # <root> <row> — ll_verb, from a shell whose INT and QUIT are at their defaults
  local from
  printf 'ready\n' >> "$(world_verbs)"
  from="$(ll_drain_at "$1")"
  LL_READY="$( cd "$1/.worktrees/$2" && ll_dfl bash "$SPAWN" ready 2>&1 )"; LL_READY_RC=$?
  ll_answer "$1" "$2" "$from"
}
RG="$(ll_world)"; ll_launch "$RG" T1 a
ll_commit_suite "$RG" T1 a "$LL_K6_BODY"
ll_verb_dfl "$RG" T1
KG="$(ll_last_cand "$RG" T1)"; LG="$RG/.bionic/docs/record/wave-x/line/T1-a-${KG:0:12}.log"
expect_contains "(sig6-pre) the suite ran on the candidate, in the landing tree" "entry: " "$(cat "$LG" 2>/dev/null)"
expect_eq "(sig6) the K6 controls are green at the landing: ready exits 0, the candidate's verdict green" "0 green" \
  "$LL_RC $(ll_results "$RG" T1 "$KG")"
expect_absent "(sig6) …no row of the suite fails under the landing" "FAIL:" "$(cat "$LG" 2>/dev/null)"
ll_req_kind() {  # <admission id> -> its request's kind= line in the world's store, or the id when it is none
  case "$1" in ''|*[!0-9]*) echo "admit=$1"; return 0 ;; esac
  grep '^kind=' "$BIONIC_GATE_DIR/requests/$1" 2>/dev/null
}
GA="$(sed -n 's/^admit=//p' "$LG" 2>/dev/null)"
expect_eq "(sig7) the suite's BIONIC_GATE_ADMIT is the landing's own admission, a request of kind landing in the gate's store" \
  "kind=landing" "$(ll_req_kind "$GA")"
# MUTANTS, one spawn each: a copy of the library with ONE of the landing's two spawns a plain `&`; either alone
# leaves the suite's INT and QUIT ignored.
ll_lib_mutant() {  # <dir> <file> <from> <to> -> a copy of the library, <from> made <to> in <file>, _ll_plain defined there
  rm -rf "$1"; cp -R "$REPO/payload/scripts/lib" "$1" || return 1
  sed "s/$3/$4/" "$1/$2" > "$1/$2.m" && mv "$1/$2.m" "$1/$2" || return 1
  printf '\n_ll_plain() { "$@" & BIONIC_JOB_PID=$!; }\n' >> "$1/$2"
}
for LGM in "line.sh|bionic_job bash -c|_ll_plain bash -c|the carrier's spawn of the runner" \
           "suite.sh|bionic_job _bionic_suite_run|_ll_plain _bionic_suite_run|the runner's spawn of the suite"; do
  IFS='|' read -r LGF LGA LGB LGW <<EOF_LGM
$LGM
EOF_LGM
  RGM="$(ll_world)"; ll_launch "$RGM" T1 a
  ll_commit_suite "$RGM" T1 a "$LL_K6_BODY"
  ll_lib_mutant "$WORLD_ROOT/lib-${LGF%.sh}" "$LGF" "$LGA" "$LGB"
  expect_eq "(sig8m-pre) the mutant copy of $LGF is doctored: one '$LGB' spawn, no '$LGA' left" "1 0" \
    "$(grep -c "$LGB" "$WORLD_ROOT/lib-${LGF%.sh}/$LGF") $(grep -c "$LGA" "$WORLD_ROOT/lib-${LGF%.sh}/$LGF")"
  LL_LIB="$WORLD_ROOT/lib-${LGF%.sh}" ll_drive "$RGM" T1 "$WORLD_ROOT/g8-${LGF}.out"; LGM_BG=$!
  ll_wait_file "$WORLD_ROOT/g8-${LGF}.out.rc" 1200 || ll_kill_bg "$LGM_BG" "$RGM"
  KGM="$(ll_last_cand "$RGM" T1)"; LGL="$RGM/.bionic/docs/record/wave-x/line/T1-a-${KGM:0:12}.log"
  expect_contains "(sig8m-pre) the mutant ran the suite on a candidate ($LGW plain)" "entry: " "$(cat "$LGL" 2>/dev/null)"
  expect_contains "(sig8m) MUTANT $LGW a plain background job: K6.1 is red at the landing (the rows can fail)" \
    "FAIL: K6.1-like the INT trap runs" "$(cat "$LGL" 2>/dev/null)"
done

# THE RUNNER'S --one WORKER calls the primitive when the plugin library is present, and keeps its own
# path for a tree without it. A scratch tree holds a copy of tests/run.sh; a spy library records the call.
ll_one_tree() {  # <dir> <with: real | spy | none> -> the tree: tests/run.sh, tests/x.test.sh, the library or not
  rm -rf "$1"; mkdir -p "$1/tests" || return 1
  cp "$REPO/tests/run.sh" "$1/tests/run.sh"
  printf '#!/bin/bash\necho "cwd=$(pwd -P) store=${BIONIC_GATE_DIR-unset} admit=${BIONIC_GATE_ADMIT-unset} held=${BIONIC_HELD-unset}"\nexit 3\n' > "$1/tests/x.test.sh"
  case "$2" in
    real) mkdir -p "$1/payload/scripts/lib" && cp "$LL_SUITE_LIB" "${LL_SUITE_LIB%/*}/detach.sh" "$1/payload/scripts/lib/" ;;
    spy) mkdir -p "$1/payload/scripts/lib"
         printf 'bionic_suite_exec() { printf "%%s\\n" "$*" >> "%s/spy.log"; ( cd "$1" && bash "$2" ); }\n' "$1" > "$1/payload/scripts/lib/suite.sh" ;;
  esac
  printf 'x.test.sh\tbash tests/x.test.sh\n' > "$1/queue"; mkdir -p "$1/work"
  (cd "$1" && pwd -P)
}
ll_one() {  # <tree> -> runs its --one worker for x.test.sh, BIONIC_GATE_ADMIT=9 and the caller's hold inherited; prints <rc file>|<out>
  ( cd "$1" && BIONIC_GATE_ADMIT=9 BIONIC_HELD="$LL_HELD" BIONIC_TEST_QUEUE="$1/queue" BIONIC_TEST_WORK="$1/work" bash tests/run.sh --one x.test.sh </dev/null >/dev/null 2>&1 )
  printf '%s|%s' "$(cat "$1/work/x.test.sh.rc" 2>/dev/null)" "$(cat "$1/work/x.test.sh.out" 2>/dev/null)"
}
O1="$(ll_one_tree "$WORLD_ROOT/one-spy" spy)"
expect_eq "(sig9) --one with the library present calls bionic_suite_exec with the tree and the suite's path" \
  "$O1 tests/x.test.sh" "$(ll_one "$O1" >/dev/null; cat "$O1/spy.log" 2>/dev/null)"
O2="$(ll_one_tree "$WORLD_ROOT/one-real" real)"
expect_eq "(sig9) …and through the real primitive the suite runs without the store or the caller's hold, the inherited admission kept, its rc in the .rc file" \
  "3|cwd=$O2 store=unset admit=9 held=unset" "$(ll_one "$O2")"
O3="$(ll_one_tree "$WORLD_ROOT/one-none" none)"
expect_eq "(sig10) a tree without the plugin library runs the suite by the runner's own path, the same, the hold dropped too" \
  "3|cwd=$O3 store=unset admit=9 held=unset" "$(ll_one "$O3")"
expect_false "(sig10) …and no spy log exists there" test -e "$O3/spy.log"

section "§CAUSE: a standing red names its cause and the run that disagrees; the floor judge does not count an environment red (AC-7.2)"
# fails-when: a landing records a standing red with no cause, or the floor judge counts an environment red as the suite's state.
#
# `a` is red at the accepted head while $LL_SIG/<tag>.env exists (a fact outside the tree, as the share
# is) and green otherwise. T2 merges the head first, so the candidate's tree is T2's own, where a door
# run (its stamp, as booked.sh writes one) can be green: that run disagrees with the landing's red.
# a.test.sh DECLARES T2's code file: the floor judge proves a commit's code only through the suites the anchor index
# names for it (lib/anchors.sh `anchors_extract`), and T2 commits T2.txt (world_repo's `T2 work`), so the suite
# carries the shaped call the index reads. It sources no assert.sh, so `anchor` is a no-op here.
ll_cause_world() {  # <tag> [<lands_on>; default a] -> root
  local r
  r="$(ll_world)" || return 1
  ll_launch "$r" T2 "${2:-a}"
  printf '#!/bin/bash\nanchor() { :; }\nanchor file T2.txt %s\necho "PASS: a ran"\nif [ -e "$LL_SIG/%s.env" ]; then echo "FAIL: a reads its environment"; echo; echo "a.test.sh: 1/2 passed, 1 failed  sections=1 setup=0"; exit 1; fi\necho; echo "a.test.sh: 1/1 passed, 0 failed  sections=1 setup=0"\n' \
    "'T2 work'" "$1" > "$r/tests/a.test.sh"
  git -C "$r" commit -qam "a reads its environment" || return 1
  git -C "$r/.worktrees/T2" merge -q --no-edit wave/x >/dev/null 2>&1 || return 1
  : > "$LL_SIG/$1.env"
  printf '%s' "$r"
}
ll_stamp() {  # <tree> <commit> <suite> <rc> <at> — a door run's stamp in the tree's git dir
  printf 'stamp/v1|head=%s|dirty=0|rc=%s|at=%s|suites=%s|cmd=bash tests/run.sh --only %s\n' "$2" "$4" "$5" "$3" "$3" \
    >> "$(git -C "$1" rev-parse --absolute-git-dir)/bionic-stamps"
}
ll_runs() {  # <root> <suite> <red commit> <green commit> -> "<reds> <greens>": the records the floor judge weighs, for the suite
  ( . "$REPO/payload/scripts/lib/proof.sh" >/dev/null 2>&1; _proof_records "$1" "$(ll_log "$1")" ) 2>/dev/null \
    | awk -F'\t' -v s="$2" -v rc="$3" -v gc="$4" '$1 == "R" && $4 == s { if ($5 == "red" && $3 == rc) r++; if ($5 == "green" && $3 == gc) g++ }
      END { print r + 0, g + 0 }'
}
RC1="$(ll_cause_world c1)"; HC1="$(ll_head "$RC1")"; TC1="$(git -C "$RC1/.worktrees/T2" rev-parse HEAD)"
ll_stamp "$RC1/.worktrees/T2" "$TC1" a.test.sh 0 2020-01-01T00:00:00Z
ll_verb "$RC1" T2
KC1="$(ll_last_cand "$RC1" T2)"; LC1="$RC1/.bionic/docs/record/wave-x/line/T2-a-${HC1:0:12}.log"
expect_eq "(cause1-pre) T2's red fails at the head too: published (exit 0), its own verdict red" "0 $KC1 red" \
  "$LL_RC $(ll_head "$RC1") $(ll_results "$RC1" T2 "$KC1")"
expect_eq "(cause1-pre) the candidate's tree is T2's, where the door run was green" \
  "$(git -C "$RC1" rev-parse "$TC1^{tree}")" "$(git -C "$RC1" rev-parse "$KC1^{tree}")"
expect_regex "(cause1) the standing event names its cause, environment, and the run that disagrees: the door run's stamp" \
  "^run/v1\\|ev=standing\\|head=${HC1}\\|suite=a.test.sh\\|lines=1\\|log=${LC1}\\|cause=environment\\|against=stamp:${TC1}@2020-01-01T00:00:00Z\\|at=[0-9T:-]+Z$" \
  "$(ll_ev "$RC1" standing | log_untag)"
expect_contains "(cause2) ready reports the environment red as a defect, with the run that disagrees and the head's log" \
  "STANDING T2 a.test.sh cause=environment against=stamp:${TC1}@2020-01-01T00:00:00Z log=${LC1}" "$LL_OUT"
expect_eq "(cause3) the records the floor judge weighs leave the environment red out and keep the door run's green" \
  "0 1" "$(ll_runs "$RC1" a.test.sh "$KC1" "$TC1")"
RC2="$(ll_cause_world c2)"; HC2="$(ll_head "$RC2")"
ll_verb "$RC2" T2
KC2="$(ll_last_cand "$RC2" T2)"; LC2="$RC2/.bionic/docs/record/wave-x/line/T2-a-${HC2:0:12}.log"
expect_eq "(cause4-pre) with no run disagreeing, T2's red is standing all the same: published, its verdict red" "0 $KC2 red" \
  "$LL_RC $(ll_head "$RC2") $(ll_results "$RC2" T2 "$KC2")"
expect_regex "(cause4) …and its standing event names its cause, code, and no run disagreeing" \
  "^run/v1\\|ev=standing\\|head=${HC2}\\|suite=a.test.sh\\|lines=1\\|log=${LC2}\\|cause=code\\|against=-\\|at=[0-9T:-]+Z$" \
  "$(ll_ev "$RC2" standing | log_untag)"
expect_contains "(cause5-pre) ready printed its landing" "LANDED T2 $KC2" "$LL_OUT"
expect_absent "(cause5) …and no STANDING report: a code red is the branch's own, as before" "STANDING " "$LL_OUT"
expect_eq "(cause6) the records the floor judge weighs keep the code red as the suite's state at the landed commit" \
  "1" "$(ll_runs "$RC2" a.test.sh "$KC2" "$KC2" | cut -d' ' -f1)"
# A STANDING EVENT WITH NO cause= (an older record's) is counted as code: the judge drops only what an
# environment-class event names.
RC3="$(ll_cause_world c3)"; HC3="$(ll_head "$RC3")"; TC3="$(git -C "$RC3/.worktrees/T2" rev-parse HEAD)"
ll_stamp "$RC3/.worktrees/T2" "$TC3" a.test.sh 0 2020-01-01T00:00:00Z
ll_verb "$RC3" T2
KC3="$(ll_last_cand "$RC3" T2)"
expect_contains "(cause7-pre) the landing wrote an environment-class standing event" "cause=environment" "$(ll_ev "$RC3" standing)"
sed 's/|cause=environment|against=[^|]*|/|/' "$(ll_log "$RC3")" > "$(ll_log "$RC3").n" && mv "$(ll_log "$RC3").n" "$(ll_log "$RC3")"
expect_eq "(cause7) a standing event with no cause is counted: the red stays in the records the floor judge weighs, the door run's green beside it" \
  "1 1" "$(ll_runs "$RC3" a.test.sh "$KC3" "$TC3")"

section "§KEY: a standing red and the floor judge key a suite by its file name (wave-35 T6; REQ-5 AC-5.2; D14)"
# A stamp names a suite by its file name; a landing files its verdict under the declared path. `Lands-on:
# tests/a.test.sh` and a door run's green of `a.test.sh` on the same tree are one suite. fails-when: the standing
# red stays `code`.
RK="$(ll_cause_world k1 tests/a.test.sh)"; HK="$(ll_head "$RK")"; TK="$(git -C "$RK/.worktrees/T2" rev-parse HEAD)"
ll_stamp "$RK/.worktrees/T2" "$TK" a.test.sh 0 2020-01-01T00:00:00Z
ll_verb "$RK" T2
KK="$(ll_last_cand "$RK" T2)"
expect_eq "(key0-pre) Lands-on: tests/a.test.sh, red at the head too: published (exit 0), its verdict red" "0 $KK red" \
  "$LL_RC $(ll_head "$RK") $(ll_results "$RK" T2 "$KK")"
expect_contains "(key0-pre) …the verdict filed under the declared path" "|suite=tests/a.test.sh|result=red|" "$(ll_ev "$RK" verdict)"
expect_contains "(key1) the door run's green of a.test.sh on the candidate's tree makes the standing red environment" \
  "|cause=environment|against=stamp:${TK}@2020-01-01T00:00:00Z|" "$(ll_ev "$RK" standing)"
expect_contains "(key2) …and ready reports it as one" "STANDING T2 tests/a.test.sh cause=environment against=stamp:${TK}@2020-01-01T00:00:00Z" "$LL_OUT"
expect_eq "(key3) the records the floor judge weighs key the suite by file name: the declared path's red is left out, the door run's green kept" \
  "0 1" "$(ll_runs "$RK" a.test.sh "$KK" "$TK")"

section "§CAUSE-TREE: a standing red's cause reads only runs the shim could place (wave-35 T6; REQ-5 AC-5.1; D14, Δ7)"
# A door run in a writer's DIRTY tree, typed from the main checkout behind a `cd` the wall cannot read, is handed
# --unplaced: a stamp where the shim stands would be a clean green at the main head that reads a code red as
# environment, so the shim stamps nothing and says on the run's output that the run did not count. fails-when: a
# green record appears at the main head, or the standing red reads environment.
RT="$(ll_cause_world t1)"; HT="$(ll_head "$RT")"
CT_SHIM="$REPO/payload/scripts/booked.sh"
ct_run() {  # <root> [shim options] — from the main checkout, as the wall wraps `cd "$T" || exit 1; bash tests/a.test.sh`
  CT_OUT="$(cd "$1" && T="$1/.worktrees/T2" bash "$CT_SHIM" "${@:2}" --suites a.test.sh -- 'cd "$T" || exit 1; bash tests/a.test.sh' 2>&1)"; CT_RC=$?
}
ct_green_at() {  # <root> <commit> -> how many green records of a.test.sh the floor judge reads at <commit>
  ( . "$REPO/payload/scripts/lib/proof.sh" >/dev/null 2>&1; _proof_records "$1" "$(ll_log "$1")" ) |
    awk -F'\t' -v h="$2" '$1 == "R" && $3 == h && $4 == "a.test.sh" && $5 == "green" { n++ } END { print n + 0 }'
}
# The writer's tree, dirty: an uncommitted a.test.sh, green whatever the environment.
printf '#!/bin/bash\necho "PASS: a ran dirty"\necho; echo "a.test.sh: 1/1 passed, 0 failed  sections=1 setup=0"\n' > "$RT/.worktrees/T2/tests/a.test.sh"
ct_run "$RT" --unplaced
expect_eq "(ct0-pre) the unplaced run ran, green, in the writer's dirty tree" "0 1" \
  "$CT_RC $(printf '%s\n' "$CT_OUT" | grep -c 'PASS: a ran dirty')"
expect_contains "(ct1) AC-5.1 the run's own output says it did not count" "not counted" "$CT_OUT"
expect_eq "(ct2) AC-5.1 …and it left no record at the main head" "0" "$(ct_green_at "$RT" "$HT")"
git -C "$RT/.worktrees/T2" checkout -q -- tests/a.test.sh
ll_verb "$RT" T2
expect_contains "(ct3-pre) T2's red fails at the head too: published" "LANDED T2 " "$LL_OUT"
expect_contains "(ct3) AC-5.1 the standing red's cause reads only the runs it can place: code, no run named" \
  "|cause=code|against=-|" "$(ll_ev "$RT" standing)"
expect_absent "(ct3b) …and no STANDING report" "STANDING " "$LL_OUT"
# The landing removed T2's tree; the rows below need a writer's tree at that path, so its branch is checked out there again.
git -C "$RT" worktree add -q "$RT/.worktrees/T2" wt/T2
# The positive on the same extractor, same world: the shim handed no --unplaced stamps where it stands,
# the main checkout (now at the landed head), and that run is a green record there.
printf '#!/bin/bash\necho "PASS: a ran dirty"\necho; echo "a.test.sh: 1/1 passed, 0 failed  sections=1 setup=0"\n' > "$RT/.worktrees/T2/tests/a.test.sh"
HT4="$(git -C "$RT" rev-parse HEAD)"
expect_eq "(ct4-pre) the main checkout is clean at the branch head" "$(ll_head "$RT") 0" "$HT4 $(git -C "$RT" status --porcelain | awk 'END { print NR }')"
ct_run "$RT"
expect_eq "(ct4) [positive] the same run, stamped where the shim stands, is a green record at the main head" "1" \
  "$(ct_green_at "$RT" "$HT4")"
expect_absent "(ct4b) …and says nothing of not counting" "not counted" "$CT_OUT"
# THE GATE'S TREE IS THE PLACEMENT READER'S. The shim asks the gate from the tree the run is in: its --stamp-dir,
# else `cmd_place <command> <cwd> suite` (lib/placement.sh), so a pinned variable or a cd behind `true &&` asks
# from the tree the run goes to. Read off the one request the shim's run leaves at the gate (its `tree=`).
ct_tree() {  # <root> <command> -> the tree= of the request the shim's run of <command> wrote, from the main checkout
  local before after f
  before="$(ls "$BIONIC_GATE_DIR/requests" 2>/dev/null)"
  ( cd "$1" && T="$1/.worktrees/T2" bash "$CT_SHIM" --suites a.test.sh -- "$2" >/dev/null 2>&1 )
  after="$(ls "$BIONIC_GATE_DIR/requests" 2>/dev/null)"
  f="$(comm -13 <(printf '%s\n' "$before" | sort) <(printf '%s\n' "$after" | sort) | grep . | head -n 1)"
  [ -n "$f" ] && sed -n 's/^tree=//p' "$BIONIC_GATE_DIR/requests/$f" | tail -n 1
}
CT_T2="$(cd "$RT/.worktrees/T2" && pwd -P)"; CT_MAIN="$(cd "$RT" && pwd -P)"
expect_eq "(ct5-pre) [positive] a literal leading cd asks from the tree it names" "$CT_T2" \
  "$(ct_tree "$RT" "cd $RT/.worktrees/T2 && bash tests/a.test.sh")"
expect_eq "(ct5) AC-5.1 a pinned variable's cd asks from the tree it names, not the main checkout" "$CT_T2" \
  "$(ct_tree "$RT" "D=$RT/.worktrees/T2; cd \"\$D\" && bash tests/a.test.sh")"
expect_eq "(ct6) AC-5.1 …and so does a literal cd behind 'true &&'" "$CT_T2" \
  "$(ct_tree "$RT" "true && cd $RT/.worktrees/T2 && bash tests/a.test.sh")"
expect_eq "(ct7) a cd the reader cannot be sure of asks from where the shim stands" "$CT_MAIN" \
  "$(ct_tree "$RT" 'cd "$T" || exit 1; bash tests/a.test.sh')"

section "§PATH: a landing runs a Lands-on suite where it lives, not only under tests/ (wave-34 T7; D23, AC-14.4)"
# The launch line below is written by the real lift and the real row writer. fails-when: a suite under a directory
# other than tests/ stalls at `ready` with "No such file". THE DECLARED PATH IS THE ONE RUN: the lift keeps a
# path-qualified entry as declared, so a same-named tests/<name> never stands in for it (pa4, pa5).
PA_ON="$( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/brief.sh" 2>/dev/null
  brief_field "$(brief_contract 'Lands-on: scripts/deploy/__tests__/x.test.sh')" lands_on)"
expect_eq "(pa0) precondition: the lift keeps the path-qualified Lands-on: line as declared (the positive on that extractor)" \
  "scripts/deploy/__tests__/x.test.sh" "$PA_ON"
world_cost x.test.sh 5 0.5 5
ll_commit_at() {  # <root> <row> <path in the tree> <suite file name> [<rc>] — the row commits <path> as a suite that says where it ran, green (rc 0) or red
  local t="$1/.worktrees/$2" rc="${5:-0}" end="1/1 passed, 0 failed" line="PASS: $3 ran"
  [ "$rc" = 0 ] || { end="0/1 passed, 1 failed"; line="FAIL: $3 ran"; }
  mkdir -p "$t/$(dirname "$3")"
  printf '#!/bin/bash\necho "%s"\necho "ran-from=$(pwd -P) as=$0"\necho\necho "%s: %s  sections=1 setup=0"\nexit %s\n' \
    "$line" "$4" "$end" "$rc" > "$t/$3"
  git -C "$t" add "$3" && git -C "$t" commit -qm "$2: $3 as planted"
}
PA="$(ll_world)"; ll_launch "$PA" T1 "$PA_ON"
ll_commit_at "$PA" T1 scripts/deploy/__tests__/x.test.sh x.test.sh
expect_false "(pa0) precondition: the tree has no tests/x.test.sh, so the old path names nothing" test -e "$PA/.worktrees/T1/tests/x.test.sh"
ll_verb "$PA" T1
KPA="$(ll_last_cand "$PA" T1)"
expect_eq "(pa1) AC-14.4 Lands-on: scripts/deploy/__tests__/x.test.sh runs and lands: ready exits 0, the candidate's verdict green" "0 green" \
  "$LL_RC $(ll_results "$PA" T1 "$KPA")"
expect_contains "(pa1b) …printing LANDED" "LANDED T1 $KPA" "$LL_OUT"
expect_contains "(pa1c) …the log is the suite's own, started at the path it lives at, in the landing tree" \
  "as=scripts/deploy/__tests__/x.test.sh" "$(cat "$PA/.bionic/docs/record/wave-x/line/T1-x-${KPA:0:12}.log" 2>/dev/null)"
expect_absent "(pa1d) …and no 'No such file'" "No such file" "$(cat "$PA/.bionic/docs/record/wave-x/line/T1-x-${KPA:0:12}.log" 2>/dev/null)"
# A suite under tests/ is still started there, whatever else carries its name.
PB="$(ll_world)"; ll_launch "$PB" T1 x
ll_commit_at "$PB" T1 tests/x.test.sh x.test.sh
ll_commit_at "$PB" T1 scripts/deploy/__tests__/x.test.sh x.test.sh
ll_verb "$PB" T1
KPB="$(ll_last_cand "$PB" T1)"
expect_eq "(pa2) a suite named x.test.sh under tests/ and elsewhere: tests/ wins, as before" "0 green" "$LL_RC $(ll_results "$PB" T1 "$KPB")"
expect_contains "(pa2b) …the log shows tests/x.test.sh ran" "as=tests/x.test.sh" "$(cat "$PB/.bionic/docs/record/wave-x/line/T1-x-${KPB:0:12}.log" 2>/dev/null)"
# Two files of that name and neither under tests/: ready does not pick one. The suite cannot start, as for
# any suite the tree does not have, and the entry stalls where the writer sees it.
PC="$(ll_world)"; ll_launch "$PC" T1 x
ll_commit_at "$PC" T1 scripts/deploy/__tests__/x.test.sh x.test.sh
ll_commit_at "$PC" T1 other/x.test.sh x.test.sh
ll_verb "$PC" T1
expect_eq "(pa3) the same name at two paths, none under tests/: ready picks neither and stalls (exit 70, two none verdicts)" "70 none none" \
  "$LL_RC $(ll_results "$PC" T1 "$(ll_last_cand "$PC" T1)")"
# Here tests/x.test.sh is green and the declared scripts/deploy/__tests__/x.test.sh is red, so a landing that ran
# the first would land. fails-when: ready runs tests/<name> in place of the declared path and lands green.
PD="$(ll_world)"; ll_launch "$PD" T1 "$PA_ON"
ll_commit_at "$PD" T1 tests/x.test.sh x.test.sh
ll_commit_at "$PD" T1 scripts/deploy/__tests__/x.test.sh x.test.sh 1
ll_verb "$PD" T1
KPD="$(ll_last_cand "$PD" T1)"
expect_eq "(pa4) Lands-on: scripts/deploy/__tests__/x.test.sh, red, beside a green tests/x.test.sh: ready returns the row (exit 1, verdict red, seen twice)" \
  "1 red red" "$LL_RC $(ll_results "$PD" T1 "$KPD")"
expect_contains "(pa4b) …RED names the declared path" "RED T1 scripts/deploy/__tests__/x.test.sh " "$LL_OUT"
expect_contains "(pa4c) …its verdict is filed under the declared path" "|suite=scripts/deploy/__tests__/x.test.sh|result=red|" \
  "$(ll_ev "$PD" verdict)"
expect_contains "(pa4d) …and the log is the declared suite's run" "as=scripts/deploy/__tests__/x.test.sh" \
  "$(cat "$PD/.bionic/docs/record/wave-x/line/T1-x-${KPD:0:12}.log" 2>/dev/null)"
expect_absent "(pa4e) …not tests/x.test.sh's" "as=tests/x.test.sh" \
  "$(cat "$PD/.bionic/docs/record/wave-x/line/T1-x-${KPD:0:12}.log" 2>/dev/null)"
expect_absent "(pa4f) …and nothing LANDED" "LANDED T1" "$LL_OUT"
# A declared path the tree does not have is never replaced by a same-named file: the suite cannot start,
# and the entry stalls on the declared path. fails-when: ready falls back to tests/<name> and lands.
PE="$(ll_world)"; ll_launch "$PE" T1 "$PA_ON"
ll_commit_at "$PE" T1 tests/x.test.sh x.test.sh
ll_verb "$PE" T1
KPE="$(ll_last_cand "$PE" T1)"
expect_eq "(pa5) Lands-on: scripts/deploy/__tests__/x.test.sh, absent from the tree, beside tests/x.test.sh: ready stalls (exit 70, two none verdicts)" \
  "70 none none" "$LL_RC $(ll_results "$PE" T1 "$KPE")"
expect_contains "(pa5b) …STALLED" "STALLED T1 " "$LL_OUT"
expect_contains "(pa5c) …the verdicts filed under the declared path" "|suite=scripts/deploy/__tests__/x.test.sh|result=none|" \
  "$(ll_ev "$PE" verdict)"
expect_contains "(pa5d) …the log names the declared path it could not start" "scripts/deploy/__tests__/x.test.sh" \
  "$(cat "$PE/.bionic/docs/record/wave-x/line/T1-x-${KPE:0:12}.log" 2>/dev/null)"
expect_absent "(pa5e) …and tests/x.test.sh never ran" "as=tests/x.test.sh" \
  "$(cat "$PE/.bionic/docs/record/wave-x/line/T1-x-${KPE:0:12}"*.log 2>/dev/null)"
# The declared debt names a suite by its file name (the wall writes `lands_red=` so), and a path-qualified
# suite of that name is the debt: its red publishes with the debt written. fails-when: the debt is matched
# against the declared path's whole spelling, so the declared red returns the row, or publishes with no debt.
PF="$(ll_world)"; ll_launch "$PF" T1 "$PA_ON" lands_red='x.test.sh until T9'
ll_commit_at "$PF" T1 scripts/deploy/__tests__/x.test.sh x.test.sh 1
ll_verb "$PF" T1
KPF="$(ll_last_cand "$PF" T1)"
expect_eq "(pa6) a declared red on the path-qualified suite publishes (exit 0, verdict red)" "0 red" \
  "$LL_RC $(ll_results "$PF" T1 "$KPF")"
expect_contains "(pa6b) …its verdict filed under the declared path" "|suite=scripts/deploy/__tests__/x.test.sh|result=red|" \
  "$(ll_ev "$PF" verdict)"
expect_eq "(pa6c) …saying DEBT for the declared suite, once" "1" "$(printf '%s\n' "$LL_OUT" | grep -c '^DEBT T1 x.test.sh ')"
expect_eq "(pa6d) …and the gate's reader of the bound plan deals the debt" "debt	x.test.sh	T9" \
  "$(bash -c '. "$1/proof.sh" && proof_debts "$2"' _ "$REPO/payload/scripts/lib" "$(ll_plan "$PF")" | cut -f1-3)"

section "§FORK: a red whose log holds the shell's own refusal of a process is none: run again, then STALLED naming both logs"
FKR='tests/x.test.sh: fork: Resource temporarily unavailable'; lf_v() { printf '%s\nx.test.sh: 0/1 passed, 1 failed\n' "$2" > "$WORLD_ROOT/fk.log"; bash -c '. "$1" && _line_verdict "$2" "$3"' _ "$LINE" "$1" "$WORLD_ROOT/fk.log"; }
expect_eq "(fk1) refused, rc 1: none · rc 1 without it: red · refused, rc 0: green · quoted: red · bash 5's retry: none" "none red green red none" "$(lf_v 1 "$FKR") $(lf_v 1 'FAIL: x') $(lf_v 0 "$FKR") $(lf_v 1 "missing 'y' in: $FKR") $(lf_v 1 "${FKR/fork:/fork: retry:}")"
FK="$(ll_world)"; ll_launch "$FK" T1 x; ll_commit_suite "$FK" T1 x "echo run >> \"\$LL_SIG/fk.runs\"; echo '$FKR' >&2; echo 'x.test.sh: 0/1 passed, 1 failed  sections=1 setup=0'; exit 1"
ll_verb "$FK" T1; KFK="$(ll_last_cand "$FK" T1)"; LFK="$FK/.bionic/docs/record/wave-x/line/T1-x-${KFK:0:12}"
expect_eq "(fk2) refused on every run: run twice, none and none, then STALLED naming both logs (exit 70), never RED" "70 2 none none STALLED T1 $LFK.log,$LFK-2.log — neither log holds the end line ready reads: \"x.test.sh: <p>/<t> passed, <f> failed\"" "$LL_RC $(ll_lines "$LL_SIG/fk.runs") $(ll_results "$FK" T1 "$KFK") $(printf '%s\n' "$LL_OUT" | grep '^STALLED ')"
section "§DRAIN: a landing drains its suites at most J at once, J the gate's answer; one tree per candidate, the red judge in another (wave-37 T1; D3, REQ-1 AC-1.1; wave-38 T6, D21)"
#
# The planted machine: share 80 on 5 cores is room 4.0; at load 0.5 the gate answers 2 (0.5 + PROMISE,
# then 2 × PROMISE + PROMISE = 4.83 > 4.0), and with one run admitted it answers 1: J=2, whatever the
# order the runs end in. The branch carries four suites. `a` fails one planted line on the
# candidate and at the accepted head alike (a standing red, judged by a run at the head); `b`, `c`
# and `d` each write `start <HEAD> <tree>`, wait for their go file, write `end <HEAD> <tree>` and end
# green. T1 adds a file of its own and lands on all four. The landing tree's points are read by a spy
# over `landing_tree_point` (the anchor below), so "pointed once" is counted, not inferred.
ll_drain_body() {  # <tag> <name> — start, ll_block_body's wait for <tag>-<name>.go (30 s at most), end; green
  printf 'echo "start $(git rev-parse HEAD) $(pwd -P)" >> "$LL_SIG/%s-%s.runs"\n%s\necho "end $(git rev-parse HEAD) $(pwd -P)" >> "$LL_SIG/%s-%s.runs"\necho "PASS: %s"; echo; echo "%s.test.sh: 1/1 passed, 0 failed  sections=1 setup=0"; exit 0\n' \
    "$1" "$2" "$(ll_block_body "$1-$2" "$2" green | sed -n 2p)" "$1" "$2" "$2" "$2"
}
ll_drain_world() {  # <tag> -> root; T1 lands on a b c d, all four carried by the branch
  local r s
  r="$(ll_world)" || return 1
  ll_launch "$r" T1 'a b c d'
  printf '#!/bin/bash\necho "run $(git rev-parse HEAD) $(pwd -P)" >> "$LL_SIG/%s-a.runs"\necho "FAIL: a planted red"\necho; echo "a.test.sh: 0/1 passed, 1 failed  sections=1 setup=0"; exit 1\n' \
    "$1" > "$r/tests/a.test.sh"
  for s in b c d; do printf '#!/bin/bash\n%s' "$(ll_drain_body "$1" "$s")" > "$r/tests/$s.test.sh"; done
  git -C "$r" add tests && git -C "$r" commit -qm "the branch's four suites" || return 1
  printf 'T1 adds this\n' > "$r/.worktrees/T1/drain.txt"
  git -C "$r/.worktrees/T1" add drain.txt && git -C "$r/.worktrees/T1" commit -qm "T1: a file of its own" || return 1
  printf '%s' "$r"
}
ll_live_landings() {  # -> the keys of the landing requests admitted and not ended, sorted
  local f
  for f in "$BIONIC_GATE_DIR"/requests/*; do
    grep -q '^admitted=' "$f" && ! grep -q '^ended=' "$f" && grep -q '^kind=landing$' "$f" && sed -n 's/^key=//p' "$f"
  done | sort | tr '\n' ' ' | sed 's/ $//'
}
ll_widths() {  # <root> <commit> -> `suite:result:width` of each verdict on <commit>, in record order
  ll_ev "$1" verdict | grep -F "|commit=$2|" | while IFS= read -r v; do
    printf '%s:%s:%s ' "$(ll_field "$v" suite)" "$(ll_field "$v" result)" "$(ll_field "$v" width)"
  done | sed 's/ $//'
}
world_machine 5 8192 40 0.5
expect_eq "(dr0-pre) the planted machine: the gate answers a landing with nothing open 2" "2" "$(ll_width_ask dr-probe)"
RDR="$(ll_drain_world d)"; HDR="$(ll_head "$RDR")"
# THE SPY IS NO MUTATION, so it is no shaped anchor: framework §21 checks this suite's anchors on a copy
# that holds line.sh and not worktree.sh. Its precondition is the row below, and (dr4)'s first row.
DR_SPY='s/local t="/echo "$1 $2" >> "$LL_SIG\/d.points"; local t="/'
expect_contains "(dr0-pre) the spy is in landing_tree_point as the driver defines it" 'echo "$1 $2" >> "$LL_SIG/d.points"; local t=' \
  "$(declare -f landing_tree_point | sed "$DR_SPY")"
LL_MUTANT="$DR_SPY" LL_MUTANT_FN=landing_tree_point ll_drive "$RDR" T1 "$WORLD_ROOT/d.out"; DR_BG=$!
expect_true "(dr1-pre) a ran and was judged, and c started while b waits" ll_wait_lines "$LL_SIG/d-c.runs" 1 300
expect_eq "(dr1) two runner jobs live at once: b's and c's landings admitted, neither ended" "b.test.sh c.test.sh" "$(ll_live_landings)"
expect_eq "(dr1) …and no third asked while two run (J=2, the gate's answer): b and c started once each, d not at all" "1 1 0" \
  "$(ll_lines "$LL_SIG/d-b.runs") $(ll_lines "$LL_SIG/d-c.runs") $(ll_lines "$LL_SIG/d-d.runs")"
touch "$LL_SIG/d-b.go" "$LL_SIG/d-c.go" "$LL_SIG/d-d.go"
ll_wait_file "$WORLD_ROOT/d.out.rc" 600 || ll_kill_bg "$DR_BG"
KDR="$(ll_last_cand "$RDR" T1)"
expect_nonempty "(dr2-pre) a candidate was built" "$KDR"
expect_eq "(dr2) the row lands: exit 0, the branch at its candidate" "0 $KDR" "$(cat "$WORLD_ROOT/d.out.rc" 2>/dev/null) $(ll_head "$RDR")"
expect_eq "(dr2) …four verdicts on the candidate, in the order named, each with width=2" \
  "a.test.sh:red:2 b.test.sh:green:2 c.test.sh:green:2 d.test.sh:green:2" "$(ll_widths "$RDR" "$KDR")"
expect_eq "(dr2) …and the judge's run at the head writes its verdict with width=2 too" "a.test.sh:red:2" "$(ll_widths "$RDR" "$HDR")"
expect_eq "(dr3) every run of b, c and d started and ended on the candidate" "6 6" \
  "$(cat "$LL_SIG"/d-[bcd].runs 2>/dev/null | awk 'END { print NR }') $(cat "$LL_SIG"/d-[bcd].runs 2>/dev/null | awk -v k="$KDR" '$2 == k { n++ } END { print n + 0 }')"
DR_LT="$(awk 'NR == 1 { print $3 }' "$LL_SIG/d-b.runs" 2>/dev/null)"
expect_eq "(dr3) …all in one landing tree" "6" "$(cat "$LL_SIG"/d-[bcd].runs 2>/dev/null | awk -v t="$DR_LT" '$3 == t { n++ } END { print n + 0 }')"
expect_eq "(dr4) the spy saw the candidate built in that tree (its base pointed once)" "1" \
  "$(awk -v t="$DR_LT" -v h="$HDR" '$1 == t && $2 == h { n++ } END { print n + 0 }' "$LL_SIG/d.points" 2>/dev/null)"
expect_eq "(dr4) …and that tree pointed at the candidate exactly once" "1" \
  "$(awk -v t="$DR_LT" -v k="$KDR" '$1 == t && $2 == k { n++ } END { print n + 0 }' "$LL_SIG/d.points" 2>/dev/null)"
expect_eq "(dr4) …never at the head after it was built" "0" \
  "$(awk -v t="$DR_LT" -v h="$HDR" '$1 == t { if (b) { if ($2 == h) n++ } else if ($2 == h) b = 1 } END { print n + 0 }' "$LL_SIG/d.points" 2>/dev/null)"
expect_eq "(dr5) a ran twice: on the candidate in that tree, then at the head in another (tree n+1)" "$KDR yes|$HDR no" \
  "$(awk -v t="$DR_LT" 'NR <= 2 { printf "%s%s %s", (NR > 1 ? "|" : ""), $2, ($3 == t ? "yes" : "no") }' "$LL_SIG/d-a.runs" 2>/dev/null)"
# MUTANT: the judge re-points the candidate's tree at the head mid-drain. b is still running in it, and c starts in
# it after: both run on the head while their verdicts name the candidate.
RDM="$(ll_drain_world dm)"; HDM="$(ll_head "$RDM")"
anchor fn payload/scripts/lib/line.sh 'landing_tree_point "$jt" "$head"' _line_red_owner 'landing_tree_point "$_LINE_LT" "$head"'
LL_MUTANT="$ANCHOR_SED" LL_MUTANT_FN=_line_red_owner ll_drive "$RDM" T1 "$WORLD_ROOT/dm.out"; DM_BG=$!
ll_wait_lines "$LL_SIG/dm-c.runs" 1 300
touch "$LL_SIG/dm-b.go" "$LL_SIG/dm-c.go" "$LL_SIG/dm-d.go"
ll_wait_file "$WORLD_ROOT/dm.out.rc" 600 || ll_kill_bg "$DM_BG"
KDM="$(ll_last_cand "$RDM" T1)"
expect_eq "(dr6m-pre) the mutant ran: a was judged at the head" "$HDM" "$(awk 'NR == 2 { print $2 }' "$LL_SIG/dm-a.runs" 2>/dev/null)"
expect_true "(dr6m) MUTANT the candidate's tree re-pointed mid-drain: a sibling ran on the head, its verdict on the candidate (the rows can fail)" \
  test "$(cat "$LL_SIG"/dm-[bcd].runs 2>/dev/null | awk -v h="$HDM" '$2 == h { n++ } END { print n + 0 }')" -ge 1
world_machine 8 8192 40 0.5

section "§GRAMMAR: a verdict's admitted= and width= go after log=, and every reader reads them by key (wave-37 T1; D3, AC-3.2; wave-38 T6, AC-6.4; ownership row 'the landing record grammar')"
#
# `line/v1|ev=verdict|row=<row>|commit=<candidate>|suite=<suite>|result=<result>|log=<log>|admitted=<epoch|->|[asked=<epoch>|behind=<why>|]width=<J>|promised=<s|->|actual=<s|->|at=<UTC>`.
# admitted= is the gate's admission instant for the run the verdict judges, `-` when none is on record for it;
# asked= and behind= stand only when the drain asked room for the run.
# Every reader (`_line_proved`, `_line_red_log`, `_line_none_logs`, `_line_head_verdict`, `_line_declared`,
# `_line_fold` and the landing report) reads a field by its key, so a field's place is the writer's own.
# One writer, `_line_verdict_put`, writes every verdict line a landing writes.
RGR="$(ll_world)"; PGR="$(ll_plan "$RGR")"; RECGR="$(ll_log "$RGR")"; KGR="$(ll_head "$RGR")"
# The ready names the row's own commit: a commit the head already holds would be counted published by git.
line_event "$PGR" ready row=T1 name=wx-T1 "commit=$(git -C "$RGR/.worktrees/T1" rev-parse HEAD)" branch=wt/T1 tree=/t "suites=a.test.sh,b.test.sh,c.test.sh" \
  debt=b.test.sh "carrier=$(ll_carrier)" >/dev/null
ll_grammar_put() {  # <plan> — three verdicts by the writer, J=2; a and b admitted at 1000, c with no admission given
  LINE_WIDTH=2 _line_verdict_put "$1" T1 "$KGR" a.test.sh green /logs/a.log 1000 \
    && LINE_WIDTH=2 _line_verdict_put "$1" T1 "$KGR" b.test.sh red /logs/b.log 1000 300 280 \
    && LINE_WIDTH=2 _line_verdict_put "$1" T1 "$KGR" c.test.sh none /logs/c.log
}
ll_grammar_read() {  # <record> -> every positional reader's answer, one line
  printf '%s|%s|%s|%s|%s' "$(_line_proved "$1" a.test.sh "$KGR" >/dev/null && echo proved)" "$(_line_red_log "$1" T1 "$KGR" b.test.sh)" \
    "$(_line_none_logs "$1" T1 "$KGR" c.test.sh)" "$(_line_head_verdict "$1" "$KGR" b.test.sh | tr '\t' ' ')" "$(_line_declared "$1" T1 "$KGR")"
}
ll_grammar_put "$PGR"
expect_regex "(g1) the writer puts admitted=, width=, then promised= and actual= after log=, and at= last (wave-39 T8; AC-4.2)" \
  "^run/v1\\|ev=verdict\\|row=T1\\|commit=${KGR}\\|suite=b\\.test\\.sh\\|result=red\\|log=/logs/b\\.log\\|admitted=1000\\|width=2\\|promised=300\\|actual=280\\|at=[0-9T:-]+Z$" \
  "$(ll_ev "$RGR" verdict | log_untag)"
expect_regex "(g1b) …and a verdict given no admission carries admitted=-, promised=- and actual=-" \
  "^run/v1\\|ev=verdict\\|row=T1\\|commit=${KGR}\\|suite=c\\.test\\.sh\\|result=none\\|log=/logs/c\\.log\\|admitted=-\\|width=2\\|promised=-\\|actual=-\\|at=[0-9T:-]+Z$" \
  "$(ll_ev "$RGR" verdict | log_untag)"
expect_eq "(g2) every reader reads it: green proved, the red's log, the none's log, the head's verdict, the declared debt" \
  "proved|/logs/b.log|/logs/c.log|red /logs/b.log|b.test.sh" "$(ll_grammar_read "$RECGR")"
line_event "$PGR" candidate row=T1 "base=$KGR" "commit=$KGR" tree=/t >/dev/null
LINE_WIDTH=2 _line_verdict_put "$PGR" T1 "$KGR" c.test.sh green /logs/c-2.log 1000
expect_eq "(g3) the fold reads them by key: a and c green, b the declared debt's red, so the entry is declared" "T1 declared" \
  "$(line_state "$PGR" | awk -F'\t' '$1 == "T1" { print $1, $7 }')"
# The fields placed before log= (a mutated writer): the readers, reading by key, answer as before.
RGM="$(ll_world)"; PGM="$(ll_plan "$RGM")"
line_event "$PGM" ready row=T1 name=wx-T1 "commit=$(git -C "$RGM/.worktrees/T1" rev-parse HEAD)" branch=wt/T1 tree=/t "suites=a.test.sh,b.test.sh,c.test.sh" \
  debt=b.test.sh "carrier=$(ll_carrier)" >/dev/null
anchor fn payload/scripts/lib/line.sh '"log=$6" "admitted=${7:--}"' _line_verdict_put '"admitted=${7:--}" "log=$6"'
GM_READ="$( eval "$(declare -f _line_verdict_put | sed "$ANCHOR_SED")"; ll_grammar_put "$PGM"; ll_grammar_read "$(ll_log "$RGM")" )"
expect_contains "(g4m-pre) the mutated writer put admitted= before log=" "|result=red|admitted=1000|log=/logs/b.log|width=2|" "$(ll_ev "$RGM" verdict)"
expect_eq "(g4m) …and every reader answers as it did: they read by key, not by place" \
  "proved|/logs/b.log|/logs/c.log|red /logs/b.log|b.test.sh" "$GM_READ"


# ============================================================================ the drain asks the gate
#
# Before each pass the drain asks the gate how many runners it may start now (gate.sh `gate_width_ask <landing key>`)
# and starts exactly that many, asking again as each one ends; no landing runner waits in the gate's queue. Each world
# here has a gate store of its own, so no landing of an earlier section is older than the one under test.
ll_ask_world() {  # <tag> <name>... -> root; T1 lands on the named suites: each writes start, waits for its go file (30 s at most), writes end, green
  local r t="$1" s
  shift
  r="$(ll_world)" || return 1
  ll_launch "$r" T1 "$*"
  for s in "$@"; do printf '#!/bin/bash\n%s' "$(ll_drain_body "$t" "$s")" > "$r/tests/$s.test.sh"; done
  git -C "$r" add tests && git -C "$r" commit -qm "the branch's suites" || return 1
  printf 'T1 adds this\n' > "$r/.worktrees/T1/ask.txt"
  git -C "$r/.worktrees/T1" add ask.txt && git -C "$r/.worktrees/T1" commit -qm "T1: a file of its own" || return 1
  printf '%s' "$r"
}
ll_reqs() {  # -> `<filed> <admitted, not ended> <waiting>`: the landing requests in the gate's store
  local f n=0 a=0 w=0
  for f in "$BIONIC_GATE_DIR"/requests/*; do
    [ -f "$f" ] && grep -q '^kind=landing$' "$f" || continue
    n=$((n + 1))
    if grep -q '^ended=' "$f"; then :; elif grep -q '^admitted=' "$f"; then a=$((a + 1)); else w=$((w + 1)); fi
  done
  printf '%s %s %s' "$n" "$a" "$w"
}
ll_req_tags() {  # -> `<requests naming a landing that ends :T1> <distinct promise cores>`
  local f
  for f in "$BIONIC_GATE_DIR"/requests/*; do
    [ -f "$f" ] && grep -q '^kind=landing$' "$f" || continue
    printf '%s %s\n' "$(sed -n 's/^landing=.*:\(T1\)$/\1/p' "$f")" "$(sed -n 's/^promise=[^:]*:\([^:]*\):.*/\1/p' "$f")"
  done | awk '$1 == "T1" { n++ } $2 != "" { c[$2] = 1 } END { for (k in c) s = s (s == "" ? "" : ",") k; print n + 0, s }'
}
ll_started() { cat "$LL_SIG/$1"-*.runs 2>/dev/null | awk '$1 == "start" { n++ } END { print n + 0 }'; }   # <tag> -> runs started
ll_has_started() { [ "$(ll_started "$1")" -ge "$2" ]; }   # <tag> <n>
ll_wait_started() { wait_ticks 300 0.1 ll_has_started "$@"; }   # <tag> <n> -> 0 once at least <n> runs of <tag> have started (30 s at most)
ll_filed_over() { local r; r="$(ll_reqs)"; [ "${r%% *}" -gt "$1" ]; }   # <n> -> 0 once more than <n> landing requests are filed
ll_req_admitted() {  # <suite> -> the gate's admitted= on that suite's landing request(s), space-separated, in id order
  local f
  for f in $(ls "$BIONIC_GATE_DIR/requests" 2>/dev/null | sort -n); do
    grep -q "^key=$1\$" "$BIONIC_GATE_DIR/requests/$f" && sed -n 's/^admitted=//p' "$BIONIC_GATE_DIR/requests/$f"
  done | tr '\n' ' ' | sed 's/ $//'
}
ll_admitted() {  # <root> <commit> -> `suite:admitted` of each verdict on <commit>, in record order
  ll_ev "$1" verdict | grep -F "|commit=$2|" | while IFS= read -r v; do
    printf '%s:%s ' "$(ll_field "$v" suite)" "$(ll_field "$v" admitted)"
  done | sed 's/ $//'
}
LL_GATE_WAS="$BIONIC_GATE_DIR"

section "§ASK: the drain asks the gate before each pass and starts exactly its answer, asking again as each run ends (wave-38 T6; D21, REQ-6 AC-6.1; ADR-060)"
#
# The planted machine: 8 cores at share 92, room 7.36 cores, each run promised resources.sh's measured suite cost,
# the admitted runs counted beside the load.
# At load 2 the sums are 3.61 5.22 6.83, and 8.44 refuses a fourth: the answer is 3. At load 5, 6.61 fits
# one and 8.22 refuses a second, so the landing is answered 1, and 0 while its own run is open.
printf '92\n' > "$CLAUDE_CONFIG_DIR/bionic/share"
world_machine 8 8192 30 2.0
export BIONIC_GATE_DIR="$WORLD_ROOT/gate-k"
expect_eq "(k0) the promise read is the measured suite cost: 1.61 cores a run" "1.61" "$(_res_suite_cores)"
expect_eq "(k0) …and at load 2 the gate answers a landing with nothing open 3" "3" "$(ll_width_ask k-probe)"
RK="$(ll_ask_world k p1 p2 p3 p4 p5 p6)"
ll_verb_bg "$RK" T1 "$WORLD_ROOT/k.out"; K_BG=$!
expect_true "(k1-pre) three runs started" ll_wait_started k 3
expect_false "(k1) no fourth ask is filed in the 2 s after" wait_for 2 ll_filed_over 3
expect_eq "(k1) the drain started exactly the answer: three landing requests, three admitted, none waiting in the gate's queue" "3 3 0" "$(ll_reqs)"
expect_eq "(k1) …three suites running, p5 and p6 not started" "3 0 0" "$(ll_started k) $(ll_lines "$LL_SIG/k-p5.runs") $(ll_lines "$LL_SIG/k-p6.runs")"
expect_eq "(k1) …each request names the row's landing and is promised the measured cost" "3 $(_res_suite_cores)" "$(ll_req_tags)"
K_KEY="$(ll_open_landing)"
expect_eq "(k1) …and the gate answers the landing 0 more while its three run" "0" "$(ll_width_ask "$K_KEY")"
world_tick 30
touch "$LL_SIG/k-p1.go"
expect_true "(k2-pre) a fifth run started once p1 ended" ll_wait_started k 5
expect_false "(k2) no sixth ask is filed in the 2 s after" wait_for 2 ll_filed_over 5
expect_eq "(k2) asked again as p1 ended, half a minute on, the gate answered 2 and the drain started two: five filed, four admitted, none waiting" "5 4 0" "$(ll_reqs)"
expect_eq "(k2) …p5 started, p6 not" "1 0" "$(ll_lines "$LL_SIG/k-p5.runs") $(ll_lines "$LL_SIG/k-p6.runs")"
# p6's width is the runs live plus the gate's answer at the ask that starts it, so which runs have ended by then
# decides it. Released together, the runs end in an order the machine's speed picks, and the drain asks again on
# every poll while the answer is 0, so a run caught between its gate end and its rc line is live to the drain
# and ended to the gate. p5 is released alone, and p6 waits on its end: the drain asks once, on that end, with
# p2 p3 p4 running in both sources (p2 and p3 half faded, half a minute on), and the gate answers 1.
touch "$LL_SIG/k-p5.go"
expect_true "(k3-pre) p6 started once p5 ended" ll_wait_started k 6
expect_eq "(k3-pre) …p5 ended, p2 p3 p4 still running: six filed, four admitted (p2 p3 p4 p6), none waiting" \
  "1 0 6 4 0" "$(grep -c '^end ' "$LL_SIG/k-p5.runs") $(cat "$LL_SIG"/k-p[234].runs | grep -c '^end ') $(ll_reqs)"
touch "$LL_SIG/k-p2.go" "$LL_SIG/k-p3.go" "$LL_SIG/k-p4.go" "$LL_SIG/k-p6.go"
ll_wait_file "$WORLD_ROOT/k.out.rc" 600 || ll_kill_bg "$K_BG"
KK="$(ll_last_cand "$RK" T1)"
expect_eq "(k3) the row lands: exit 0, the branch at its candidate" "0 $KK" "$(cat "$WORLD_ROOT/k.out.rc" 2>/dev/null) $(ll_head "$RK")"
expect_eq "(k3) …six verdicts, each with the width its pass was given (runs live plus the answer): 3, then 4 as p1 ended, then 4 as p5 ended beside three" \
  "p1.test.sh:green:3 p2.test.sh:green:3 p3.test.sh:green:3 p4.test.sh:green:4 p5.test.sh:green:4 p6.test.sh:green:4" "$(ll_widths "$RK" "$KK")"
expect_eq "(k3) …and six landing requests in all, one per run: the drain never filed an ask past the answer" "6 0 0" "$(ll_reqs)"
world_machine 8 8192 30 5.0
export BIONIC_GATE_DIR="$WORLD_ROOT/gate-k6"
expect_eq "(k4-pre) at load 5 the gate answers a landing with nothing open 1, by the rule" "1" "$(ll_width_ask k6-probe)"
RK6="$(ll_ask_world k6 q1 q2)"
ll_verb_bg "$RK6" T1 "$WORLD_ROOT/k6.out"; K6_BG=$!
expect_true "(k4-pre) one run started" ll_wait_started k6 1
expect_false "(k4) no second ask is filed in the 2 s after" wait_for 2 ll_filed_over 1
expect_eq "(k4) at load 5 the drain started one: one request, admitted, none waiting; q2 not started" "1 1 0 0" "$(ll_reqs) $(ll_lines "$LL_SIG/k6-q2.runs")"
expect_eq "(k4) …the gate answers the landing 0 while its run is open" "0" "$(ll_width_ask "$(ll_open_landing)")"
touch "$LL_SIG/k6-q1.go"
expect_true "(k5-pre) q2 started once q1 ended" ll_wait_started k6 2
touch "$LL_SIG/k6-q2.go"
ll_wait_file "$WORLD_ROOT/k6.out.rc" 600 || ll_kill_bg "$K6_BG"
expect_eq "(k5) the row lands, one run at a time: two requests, none waiting, each verdict width=1" "0 2 0 0 q1.test.sh:green:1 q2.test.sh:green:1" \
  "$(cat "$WORLD_ROOT/k6.out.rc" 2>/dev/null) $(ll_reqs) $(ll_widths "$RK6" "$(ll_last_cand "$RK6" T1)")"
# MUTANT: the drain sizes itself (an answer it never asked the gate for): it files more asks than the gate
# admits, and the rest wait in the gate's queue.
world_machine 8 8192 30 2.0
export BIONIC_GATE_DIR="$WORLD_ROOT/gate-km"
RKM="$(ll_ask_world km m1 m2 m3 m4 m5 m6)"
anchor fn payload/scripts/lib/line.sh '_gate_width "$1"' _line_width_ask 'echo 9'
LL_MUTANT="$ANCHOR_SED" LL_MUTANT_FN=_line_width_ask ll_drive "$RKM" T1 "$WORLD_ROOT/km.out"; KM_BG=$!
ll_wait_started km 3
wait_for 5 ll_filed_over 3
KM_REQS="$(ll_reqs)"
expect_eq "(k6m-pre) the mutant ran: the gate admitted three, as on the shipped drain" "3" "$(ll_started km)"
expect_true "(k6m) MUTANT the drain sizes itself: more asks filed than the gate's answer, the rest waiting in its queue (the rows can fail; got $KM_REQS)" \
  test "${KM_REQS%% *}" -gt 3
touch "$LL_SIG"/km-m1.go "$LL_SIG"/km-m2.go "$LL_SIG"/km-m3.go "$LL_SIG"/km-m4.go "$LL_SIG"/km-m5.go "$LL_SIG"/km-m6.go
ll_wait_file "$WORLD_ROOT/km.out.rc" 600 || ll_kill_bg "$KM_BG"

section "§ADMITTED: every verdict line carries admitted=<epoch> after log=, the gate's admission instant for its run (wave-38 T6; REQ-6 AC-6.4)"
#
# From §ASK's landing: p1 to p3 were admitted at one instant, the clock then moved 30 s, and p1's verdict
# was written after that; p4 and p5 were admitted after it. The epoch on each verdict is its run's admission,
# read from the gate, never the time the verdict was written.
export BIONIC_GATE_DIR="$WORLD_ROOT/gate-k"
K_T0="$(ll_req_admitted p1.test.sh)"
expect_true "(ad0-pre) the gate recorded p1's admission instant" test -n "$K_T0"
expect_eq "(ad2) …p1 to p3 carry the instant before the clock moved, p4 and p5 the one after" \
  "p1.test.sh:${K_T0} p2.test.sh:${K_T0} p3.test.sh:${K_T0} p4.test.sh:$((K_T0 + 30)) p5.test.sh:$((K_T0 + 30))" \
  "$(ll_admitted "$RK" "$KK" | cut -d' ' -f1-5)"
expect_eq "(ad3) …each the gate's own admitted= for that run" \
  "$(for s in p1 p2 p3 p4 p5 p6; do printf '%s.test.sh:%s ' "$s" "$(ll_req_admitted "$s.test.sh")"; done | sed 's/ $//')" "$(ll_admitted "$RK" "$KK")"
# asked= is when the drain first asked room for the run; behind= what the last answer of 0 before its start was for.
ll_asked() { ll_ev "$1" verdict | grep -F "|commit=$2|" | while IFS= read -r v; do printf '%s:%s:%s ' "$(ll_field "$v" suite)" "$(ll_field "$v" asked)" "$(ll_field "$v" behind)"; done | sed 's/ $//'; }
expect_eq "(ad4) each verdict carries asked=: p1 to p3 at the first ask, the rest at the ask as a run ended half a minute on; behind=- with no answer of 0" \
  "p1.test.sh:${K_T0}:- p2.test.sh:${K_T0}:- p3.test.sh:${K_T0}:- p4.test.sh:$((K_T0 + 30)):- p5.test.sh:$((K_T0 + 30)):- p6.test.sh:$((K_T0 + 30)):-" "$(ll_asked "$RK" "$KK")"
ll_behind() { ( bionic_need gate.sh gate_ask; eval "_gate_width(){ printf '%s\\n' '$1'; _G_WHOLE=$2; }"; _line_width_ask x:w:T1 ); }   # <the gate's reading> <whole 0|1>
expect_eq "(ad5) an answer of 0 names the older landing it waits behind, else whole while a whole run is admitted, else load" \
  "0 p:w:T9|0 whole|0 load" "$(ll_behind '0 p:w:T9' 0)|$(ll_behind '0 -' 1)|$(ll_behind '0 -' 0)"
export BIONIC_GATE_DIR="$LL_GATE_WAS"
printf '80\n' > "$CLAUDE_CONFIG_DIR/bionic/share"
world_machine 8 8192 40 0.5

section "§STALL: a ready said again while the line carries the entry keeps its none count, so the stall fires"
#
# A suite that ends with no end line; its n-th run waits for the go file `<tag>.go.<n>`. Between the first run's
# none and the second run's, the writer says ready again for the open entry. The count is of `none` verdicts since
# the entry was published, returned or stalled, never since its latest `ready`: the second none stalls the entry.
# (A ready after STALLED is the asked-for retry, §STALLED t5.)
ll_stall_world() {  # <tag> -> root; T1 lands on c, which records its run, waits for its go file and ends with no end line
  local r
  r="$(ll_world)" || return 1
  ll_launch "$r" T1 c
  cat > "$r/tests/c.test.sh" <<SUITE
#!/bin/bash
echo run >> "\$LL_SIG/$1.runs"; n=\$(awk 'END { print NR }' "\$LL_SIG/$1.runs")
i=0; while [ ! -e "\$LL_SIG/$1.go.\$n" ] && [ "\$i" -lt 300 ]; do sleep 0.1; i=\$((i + 1)); done
echo "PASS: a run that ends with no end line"
exit 0
SUITE
  git -C "$r" add tests/c.test.sh && git -C "$r" commit -qm "suite c: no end line, a go file a run" || return 1
  printf '%s' "$r"
}
ll_ready_again() { ( cd "$1/.worktrees/$2" && bash "$SPAWN" ready 2>&1 ) | head -1 | cut -d' ' -f1-2; }   # <root> <row> -> the call's first words
RS="$(ll_stall_world st)"
ll_verb_bg "$RS" T1 "$WORLD_ROOT/st.out"; ST_BG=$!
ll_wait_lines "$LL_SIG/st.runs" 1; touch "$LL_SIG/st.go.1"
expect_true "(st1-pre) the first run ended with no verdict and the second started" ll_wait_lines "$LL_SIG/st.runs" 2 300
expect_eq "(st1-pre) …the writer says ready again for the open entry: queued, as the line carries it" "QUEUED T1" "$(ll_ready_again "$RS" T1)"
touch "$LL_SIG/st.go.2"
ll_wait_file "$WORLD_ROOT/st.out.rc" 1200 || ll_kill_bg "$ST_BG" "$RS"
KS="$(ll_last_cand "$RS" T1)"
LS1="$RS/.bionic/docs/record/wave-x/line/T1-c-${KS:0:12}.log"; LS2="$RS/.bionic/docs/record/wave-x/line/T1-c-${KS:0:12}-2.log"
expect_eq "(st1) two runs with no end line and a ready said between them: STALLED, its carry's code 70" "70" "$(cat "$WORLD_ROOT/st.out.rc" 2>/dev/null)"
expect_eq "(st1) …two runs, both none, no third" "2 none none" "$(ll_lines "$LL_SIG/st.runs") $(ll_results "$RS" T1 "$KS")"
expect_eq "(st1) …the stall names the two runs' logs" "STALLED T1 ${LS1},${LS2} — neither log holds the end line ready reads: \"c.test.sh: <p>/<t> passed, <f> failed\"" \
  "$(grep '^STALLED ' "$WORLD_ROOT/st.out" 2>/dev/null)"
# MUTANT: the count reset at every ready. The ready said between the two runs forgets the first none, so a third run
# starts.
RSM="$(ll_stall_world stm)"
anchor fn payload/scripts/lib/line.sh 'e == "stalled"' _line_none_logs 'e == "ready"'
LL_MUTANT="$ANCHOR_SED" LL_MUTANT_FN=_line_none_logs ll_drive "$RSM" T1 "$WORLD_ROOT/stm.out"; STM_BG=$!
ll_wait_lines "$LL_SIG/stm.runs" 1; touch "$LL_SIG/stm.go.1"
ll_wait_lines "$LL_SIG/stm.runs" 2 300; STM_Q="$(ll_ready_again "$RSM" T1)"; touch "$LL_SIG/stm.go.2"
expect_eq "(st2m-pre) the mutant ran: its second run started, and the ready said then queued" "QUEUED T1" "$STM_Q"
expect_true "(st2m) MUTANT the count reset at every ready: a third run starts (the rows can fail)" ll_wait_lines "$LL_SIG/stm.runs" 3 300
expect_eq "(st2m) …and no stall before it" "" "$(ll_ev "$RSM" stalled)"
touch "$LL_SIG/stm.go.3" "$LL_SIG/stm.go.4"; ll_wait_file "$WORLD_ROOT/stm.out.rc" 1200 || ll_kill_bg "$STM_BG" "$RSM"

section "§GAP: the oldest landing keeps the gate across its run gaps; the drainer opens and closes the carried entry's lease"
#
# An older landing is planted as a lease whose carrier lives and which holds no request: the gap between its runs,
# as the gate sees it. The drainer carrying T1 opens T1's lease and is answered 0 while that lease is open, so it
# starts no run. Once the older lease closes, T1 is answered, proves and publishes, and its lease is closed.
export BIONIC_GATE_DIR="$WORLD_ROOT/gate-gap"
GP_OLD="older:wave-y:T9"
GP_CAR="$(ll_carrier)"
RG="$(ll_rworld)"; ll_commit_suite "$RG" T1 a "$(ll_block_body g-T1 a green)"
GP_KEY="$(_line_landing_key "$RG" "$(ll_plan "$RG")" T1)"
expect_eq "(g0-pre) the older landing's lease is opened, carried by a live process, with no request in the store" "0 yes 0" \
  "$(ll_lease_gate gate_landing_open "$GP_OLD" "$GP_CAR") $(ll_lease_carried "$GP_OLD" && echo yes) $(ls "$BIONIC_GATE_DIR/requests" 2>/dev/null | grep -c '^[0-9]')"
ll_verb_bg "$RG" T1 "$WORLD_ROOT/g1.out"; G1_BG=$!
expect_true "(g1-pre) the drainer carrying T1 opened T1's lease, carried" wait_for 20 ll_lease_carried "$GP_KEY"
expect_false "(g1) no run of T1 starts in the 2 s while the older lease is open, though it holds no request" wait_for 2 ll_has_lines "$LL_SIG/g-T1.runs" 1
expect_eq "(g1) …the gate answers T1 0" "0" "$(ll_width_ask "$GP_KEY")"
expect_eq "(g1) …its lease's carrier is the line's drainer" "$(ll_drainer "$RG")" "$(ll_lease_field "$GP_KEY" carrier | cut -d: -f1)"
expect_eq "(g4-pre) the older landing's carrier closes its lease" "0" "$(ll_lease_gate gate_landing_close "$GP_OLD" "$GP_CAR")"
expect_true "(g4) T1's run starts once the older lease is closed" ll_wait_lines "$LL_SIG/g-T1.runs" 1
touch "$LL_SIG/g-T1.go"
ll_wait_file "$WORLD_ROOT/g1.out.rc" 1200 || ll_kill_bg "$G1_BG" "$RG"
expect_eq "(g5) T1 publishes: its carry's code 0, the branch at its candidate" "0 $(ll_last_cand "$RG" T1)" \
  "$(cat "$WORLD_ROOT/g1.out.rc" 2>/dev/null) $(ll_head "$RG")"
expect_eq "(g5) …and its lease is closed with it" "no" "$(ll_lease_has "$GP_KEY")"
export BIONIC_GATE_DIR="$LL_GATE_WAS"
touch "$LL_SIG/g-T1.go"

section "§ORDER: the line's order is the gate's: the drainer carries the entries in the order they said ready, and both land"
#
# A landing waits to publish behind the entries ahead of it in the line, and the gate holds every landing behind
# the oldest lease. The drainer carries one entry at a time in line order and holds that entry's lease alone, so the
# two orders are one. o1: two readies in one planted instant land in the order their entries opened.
ll_order_world() {  # <tag> -> root; T1 lands on a, T2 on b, each a suite that waits for its go file
  local r
  r="$(ll_rworld)" || return 1
  ll_commit_suite "$r" T1 a "$(ll_block_body "$1-T1" a green)"
  ll_commit_suite "$r" T2 b "$(ll_block_body "$1-T2" b green)"
  printf '%s' "$r"
}
ll_line_order() { ll_ev "$1" ready | awk -F'|' '{ r = $3; sub(/^row=/, "", r); if (!(r in s)) { s[r] = 1; o = o (o == "" ? "" : " ") r } } END { print o }'; }   # <root> -> rows in the order their entries opened
ll_one_carried() {  # <root> -> 0 once both entries are recorded and exactly one of the two leases is carried
  local p a b
  p="$(ll_plan "$1")"; ll_has_ready "$1" T1 && ll_has_ready "$1" T2 || return 1
  a="$(ll_lease_carried "$(_line_landing_key "$1" "$p" T1)" && echo 1)"; b="$(ll_lease_carried "$(_line_landing_key "$1" "$p" T2)" && echo 1)"
  [ "$a$b" = 1 ]
}
export BIONIC_GATE_DIR="$WORLD_ROOT/gate-order"
RO="$(ll_order_world o1)"
ll_verb_bg "$RO" T1 "$WORLD_ROOT/o1-T1.out"; O1A=$!; ll_verb_bg "$RO" T2 "$WORLD_ROOT/o1-T2.out"; O1B=$!
expect_true "(o1-pre) both entries are recorded, in one planted instant, and one lease is carried" wait_for 20 ll_one_carried "$RO"
touch "$LL_SIG/o1-T1.go" "$LL_SIG/o1-T2.go"
ll_wait_file "$WORLD_ROOT/o1-T1.out.rc" 1200 || ll_kill_bg "$O1A" "$RO"; ll_wait_file "$WORLD_ROOT/o1-T2.out.rc" 1200 || ll_kill_bg "$O1B" "$RO"
expect_eq "(o1) both land, in the line's order" "0 0 $(ll_line_order "$RO")" \
  "$(cat "$WORLD_ROOT/o1-T1.out.rc" 2>/dev/null) $(cat "$WORLD_ROOT/o1-T2.out.rc" 2>/dev/null) $(ll_ev "$RO" published | sed 's/.*|row=\([^|]*\)|.*/\1/' | tr '\n' ' ' | sed 's/ $//')"
export BIONIC_GATE_DIR="$LL_GATE_WAS"

section "§LINT: a comment that cites the run is refused at its line; a tracked docs path, a test's fixture row ids and a .bionic/tmp path are accepted; the project's static checks return a row at its own landing for a line it wrote"
#
# The landing line reads the comments a candidate adds to a shell file under payload/ or tests/ and refuses one that
# names a wave or a record path, printing the file, the line and the shapes.
# fails-when: a planted citation is not named by its file and line, or one of the three accepted comments is named.
LN_REPO="$WORLD_ROOT/lint-repo"
mkdir -p "$LN_REPO/payload/scripts" "$LN_REPO/tests"
git -C "$LN_REPO" init -q && git -C "$LN_REPO" config user.name lint && git -C "$LN_REPO" config user.email lint@example.invalid
printf '%s\n' '#!/bin/bash' 'echo one' > "$LN_REPO/payload/scripts/a.sh"; printf '%s\n' '#!/bin/bash' 'echo t' > "$LN_REPO/tests/t.test.sh"
git -C "$LN_REPO" add -A && git -C "$LN_REPO" commit -qm base
LN_BASE="$(git -C "$LN_REPO" rev-parse HEAD)"
printf '%s\n' '# reads .bionic/docs/record/x.md' '# started in wave-39 T5' >> "$LN_REPO/payload/scripts/a.sh"; printf '%s\n' '# from wave-39' >> "$LN_REPO/tests/t.test.sh"
git -C "$LN_REPO" add -A && git -C "$LN_REPO" commit -qm cited
LN_CITED="$(git -C "$LN_REPO" rev-parse HEAD)"
LN_OUT="$(_line_comment_lint "$LN_REPO" "$LN_BASE" "$LN_CITED")"; LN_RC=$?
expect_eq "(ln1) a comment citing a record path, and one naming a wave in a script and in a test, are refused at their lines: rc 1, each named" \
  "1|payload/scripts/a.sh:3 record-path|payload/scripts/a.sh:4 wave,row|tests/t.test.sh:3 wave" "$LN_RC|$(printf '%s\n' "$LN_OUT" | paste -sd'|' -)"
printf '%s\n' '# see docs/adrs/adr-001.md' '# scratch goes under .bionic/tmp/scratch' >> "$LN_REPO/payload/scripts/a.sh"; printf '%s\n' '# T12 waits on T2' >> "$LN_REPO/tests/t.test.sh"
git -C "$LN_REPO" add -A && git -C "$LN_REPO" commit -qm tracked
LN_OUT="$(_line_comment_lint "$LN_REPO" "$LN_CITED" "$(git -C "$LN_REPO" rev-parse HEAD)")"; LN_RC=$?
expect_eq "(ln2) AC-16.2 a tracked docs path and a .bionic/tmp path in a script, and a test's T12 waits on T2, are accepted: rc 0, nothing named" "0|" "$LN_RC|$LN_OUT"
# A review, a finding and a row are cited in code, a review and a finding in a test; a test's fixture row, a backticked
# row id and a tier are not. A moved citation and the untouched ones are not returned.
# fails-when: a shape is not named, the row is judged in a test or in backticks, or a moved line is named.
LN_OK="$(git -C "$LN_REPO" rev-parse HEAD)"
printf '%s\n' '# review 7 settled this' '# F6 stays open' '# row T9 waits' '# a `T2` tier, §T3, wt/14-T6' >> "$LN_REPO/payload/scripts/a.sh"
printf '%s\n' '# review 3 found it' '# T8 the regression row' >> "$LN_REPO/tests/t.test.sh"
git -C "$LN_REPO" add -A && git -C "$LN_REPO" commit -qm shapes
LN_SH="$(git -C "$LN_REPO" rev-parse HEAD)"
LN_OUT="$(_line_comment_lint "$LN_REPO" "$LN_OK" "$LN_SH")"; LN_RC=$?
expect_eq "(ln2b) AC-28.1 a review, a finding and a row in code and a review in a test are named; a test's row, a backticked row, a section and a tree name are not" \
  "1|payload/scripts/a.sh:7 review|payload/scripts/a.sh:8 finding|payload/scripts/a.sh:9 row|tests/t.test.sh:5 review" "$LN_RC|$(printf '%s\n' "$LN_OUT" | paste -sd'|' -)"
sed -i.bak '7d' "$LN_REPO/payload/scripts/a.sh" && rm "$LN_REPO/payload/scripts/a.sh.bak" && echo '# review 7 settled this' >> "$LN_REPO/payload/scripts/a.sh"
git -C "$LN_REPO" add -A && git -C "$LN_REPO" commit -qm moved
LN_OUT="$(_line_comment_lint "$LN_REPO" "$LN_SH" "$(git -C "$LN_REPO" rev-parse HEAD)")"; LN_RC=$?
expect_eq "(ln2c) AC-28.2 a citation moved down its file is not added: rc 0, nothing named" "0|" "$LN_RC|$LN_OUT"
# The project's static checks run at every landing over the files the row changed, from the candidate's own
# tests/lib/lint.sh, whatever its landing set names, and a hit is the row's only on a line the row wrote. The base
# holds hooks/old.sh, a refusal with no exit already over its ceiling. T1 adds a refusal with no exit; T2 adds one
# that names its exit and a line to hooks/old.sh. Both land on a.test.sh alone, which runs no lint.
# fails-when: the landing runs no lint, so T1 lands; or it judges the whole file, so T2 is returned for old.sh's line.
LR="$(ll_world)"; mkdir -p "$LR/tests/lib" "$LR/hooks" "$LR/.worktrees/T1/hooks"
cp "$REPO/tests/lib/lint.sh" "$LR/tests/lib/lint.sh"
printf '%s\n' '#!/bin/bash' 'die "REFUSED — an old refusal"' > "$LR/hooks/old.sh"
git -C "$LR" add tests/lib/lint.sh hooks/old.sh && git -C "$LR" commit -qm "world: the project's lint, and a standing red"
printf '%s\n' '#!/bin/bash' 'die "REFUSED — nothing to run"' > "$LR/.worktrees/T1/hooks/x.sh"
git -C "$LR/.worktrees/T1" add hooks/x.sh && git -C "$LR/.worktrees/T1" commit -qm "T1: a bare refusal"
git -C "$LR/.worktrees/T2" merge -q wave/x
printf '%s\n' '#!/bin/bash' 'die "REFUSED — y; needs: Dana — the reason"' > "$LR/.worktrees/T2/hooks/y.sh"
printf '%s\n' 'echo more' >> "$LR/.worktrees/T2/hooks/old.sh"
git -C "$LR/.worktrees/T2" add hooks && git -C "$LR/.worktrees/T2" commit -qm "T2: a refusal with its exit, a line beside a standing red"
expect_eq "(ln3) the world's base is red on hooks/old.sh, the hit the lint names at its line" "1|EXIT hooks/old.sh:2" \
  "$(printf '%s\n' hooks/old.sh | bash "$LR/tests/lib/lint.sh" "$LR" > "$WORLD_ROOT/ln3.base" 2>&1; echo $?)|$(cut -d' ' -f1-2 "$WORLD_ROOT/ln3.base")"
ll_launch "$LR" T1 a.test.sh; ll_launch "$LR" T2 a.test.sh
ll_verb "$LR" T1
expect_eq "(ln3) AC-22.1 a row that adds a refusal with no exit is returned at its own landing though its landing set names no lint: rc 1, a LINT line naming the check, the file and the line" \
  "1|LINT T1 EXIT hooks/x.sh:2" "$LL_RC|$(printf '%s\n' "$LL_OUT" | /usr/bin/grep '^LINT ' | cut -d' ' -f1-4)"
expect_eq "(ln3) …the landing record returns the row for its lint and publishes nothing of it" "lint|0" \
  "$(ll_field "$(ll_ev "$LR" returned | /usr/bin/grep '|row=T1|' | tail -1)" why)|$(ll_ev "$LR" published | /usr/bin/grep -c '|row=T1|')"
ll_verb "$LR" T2
expect_eq "(ln4) control: a refusal that names its exit, and a line beside a standing red, land with no LINT line" "0|0" \
  "$LL_RC|$(printf '%s\n' "$LL_OUT" | /usr/bin/grep -c '^LINT ')"
LN_H="$(ll_head "$LR")"
LL_OUT="$( cd "$LR" && CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$SPAWN" land "$LR/.worktrees/T1" --by-hand --reason 'lint' 2>&1 )"; LL_RC=$?
expect_eq "(ln5) the same row landed by hand is refused with the same LINT line, and the branch does not move" \
  "2|LINT T1 EXIT hooks/x.sh:2|$LN_H" "$LL_RC|$(printf '%s\n' "$LL_OUT" | /usr/bin/grep '^LINT ' | cut -d' ' -f1-4)|$(ll_head "$LR")"

# the landing's settlement
#
# A landing settles in one act (lib/line.sh `line_settle`, called by the landing's plan write) the findings its row was
# born for, the findings any registered review names at the same site and the findings carried to the row. Nothing is
# settled by hand afterwards, and the correcting verbs refuse what the landing settled, naming it.
#
# THE WORLD. On the working branch, s.txt is three lines (H1), then two lines are put above them (H2). Four reviews are
# registered as `proof-add review` writes them: A at H1 names s.txt:1 and T1 is born of it; B at H2 names s.txt:3, the
# same line moved down two; C at H2 names s.txt:1, a line H1 did not have; E at H1 names s.txt:3; Z, registered last,
# is an evidence read that names no finding. The register is opened as the card's findings reader opens it, E is
# carried to T1 by `finding-move`, and T1 lands through ready on a.test.sh. The plan's Eval design names
# tests/a.test.sh for both of its criteria, and the second criterion is waived by its event.
ll_settle_rev() {  # <record dir> <name> <base> <head> <path:line> — a failing review naming one finding at that site
  printf 'reviewed: %s..%s\nquestion: structure\nresult: fail\nscope: piece\n\nfindings: 1\nfinding: 1 S1 off %s the line is wrong\nshown: 1 cat %s\n' \
    "$3" "$4" "$5" "${5%%:*}" > "$1/$2.md"
}
ll_poker() { ( cd "$1" && shift && bash "$REPO/hooks/session-poker.sh" "$@" 2>&1 ); }   # <root> <verb> [args] -> its output; rc its exit
ll_ask() {  # <root> <record>#<n> -> that finding's ask's newest round in the asks library's list, as <state>|<by>
  local k
  k="finding:$(printf '%s' "$2" | LC_ALL=C tr -c 'A-Za-z0-9._-' ':')"
  bash -c '. "$1/roots.sh" && . "$1/owed.sh" && owed_lines "$2" "$3"' _ "$REPO/payload/scripts/lib" "$(ll_plan "$1")" "$1" 2>/dev/null \
    | awk -F'|' -v k="$k" '{ n = s = b = ""
    for (i = 2; i <= NF; i++) { if ($i ~ /^key=/) n = substr($i, 5); if ($i ~ /^state=/) s = substr($i, 7); if ($i ~ /^by=/) b = substr($i, 4) } }
    n == k { l = s "|" b } END { print l }'
}
ll_fixed() {  # <root> -> proof_fixed's `<record>#<n> <row> <how>` for the plan, one a line, sorted
  ( . "$REPO/payload/scripts/lib/proof.sh" >/dev/null 2>&1; proof_fixed "$(ll_plan "$1")" ) 2>/dev/null \
    | awk -F'\t' '{ sub(/^record\/wave-x\//, "", $1); print $1 " " $2 " " $4 }' | sort
}
ll_settle_world() {  # -> root, the world above, T1 not yet landed
  local r p rd b h1 h2
  r="$(ll_world)" || return 1; p="$(ll_plan "$r")"; rd="$r/.bionic/docs/record/wave-x"; mkdir -p "$rd" || return 1
  b="$(git -C "$r" rev-parse HEAD)"
  printf 'a\nb\nc\n' > "$r/s.txt" && git -C "$r" add s.txt && git -C "$r" commit -qm "s: three lines" || return 1
  h1="$(git -C "$r" rev-parse HEAD)"
  printf 'x\ny\na\nb\nc\n' > "$r/s.txt" && git -C "$r" commit -qam "s: two lines above" || return 1
  h2="$(git -C "$r" rev-parse HEAD)"
  ll_settle_rev "$rd" recA "$b" "$h1" s.txt:1; ll_settle_rev "$rd" recB "$b" "$h2" s.txt:3
  ll_settle_rev "$rd" recC "$b" "$h2" s.txt:1; ll_settle_rev "$rd" recE "$b" "$h1" s.txt:3
  printf 'reviewed: %s..%s\nquestion: evidence\nresult: flag\nscope: piece\n\nAn evidence read that names no finding.\n' "$b" "$h1" > "$rd/recZ.md"
  printf '\n## Test design\n\n| Requirement | Approach | Criterion | Test type | Test | Fails when |\n|---|---|---|---|---|---|\n%s\n%s\n' \
    '| REQ-1 | the row | AC-1.1 | hermetic | `tests/a.test.sh` | a is red |' '| REQ-1 | the row | AC-1.2 | hermetic | `tests/a.test.sh` | a is red |' >> "$p"
  # each review as `proof-add review` registers it, in order, Z last; T1's birth as task-add --born writes it
  printf 'run/v1|ev=%s|at=2026-10-20T00:00:0%s\n' \
    "proof|kind=review|head=$h1|evidence=record/wave-x/recA.md|question=structure|reader=w-recA|result=fail|scope=piece" 1Z \
    "proof|kind=review|head=$h2|evidence=record/wave-x/recB.md|question=structure|reader=w-recB|result=fail|scope=piece" 2Z \
    "proof|kind=review|head=$h2|evidence=record/wave-x/recC.md|question=structure|reader=w-recC|result=fail|scope=piece" 3Z \
    "proof|kind=review|head=$h1|evidence=record/wave-x/recE.md|question=structure|reader=w-recE|result=fail|scope=piece" 4Z \
    "proof|kind=review|head=$h1|evidence=record/wave-x/recZ.md|question=evidence|reader=w-recZ|result=flag|scope=piece" 5Z \
    'born|row=T1|reason=review S1 off|finding=record/wave-x/recA.md#1' 6Z 'waiver|ac=AC-1.2|by=Dana|said=waive the row' 7Z >> "$(ll_log "$r")" || return 1
  seal_fixture "$p" "$(ll_log "$r")"; ll_launch "$r" T1 a.test.sh
  printf '%s' "$r"
}

ST="$(ll_settle_world)"; STP="$(ll_plan "$ST")"
ST_RRC=0; ST_R=""
ST_D="$(for k in recB recC recE; do bash -c '. "$1/roots.sh" && . "$1/owed.sh" && OWED_ROOT="$2" OWED_PLAN="$3" owed_open "finding:record:wave-x:$4.md:1" "Finding S2 needs a ruling" "record/wave-x/$4.md#1"' \
  _ "$REPO/payload/scripts/lib" "$ST" "$STP" "$k" || exit 1; done 2>&1)"; ST_DRC=$?
ST_M="$(ll_poker "$ST" finding-move record/wave-x/recE.md#1 carried T1)"; ST_MRC=$?
expect_eq "(st0) the world is built: the three asks opened on the register and finding-move carried exit 0" "0|0|0" "$ST_RRC|$ST_DRC|$ST_MRC"
[ "$ST_RRC|$ST_DRC|$ST_MRC" = "0|0|0" ] || printf '      render: %s\n      asks: %s\n      move: %s\n' "$ST_R" "$ST_D" "$ST_M"
expect_eq "(st0b) …the open findings B, C and E each hold an open ask, E's answered carry to T1's landing" "open|open|open" \
  "$(ll_ask "$ST" record/wave-x/recB.md#1 | cut -d'|' -f1)|$(ll_ask "$ST" record/wave-x/recC.md#1 | cut -d'|' -f1)|$(ll_ask "$ST" record/wave-x/recE.md#1 | cut -d'|' -f1)"
expect_eq "(st0c) …before the landing no finding reads fixed" "" "$(ll_fixed "$ST")"
STL="$(bash -c '. "$1/reader.sh" && reader_log "$2"' _ "$REPO/payload/scripts/lib" "$STP")"
expect_eq "(st0f) …E's carry is one finding event in the run's log naming the row, and no plan line" \
  "run/v1|ev=finding|ref=record/wave-x/recE.md#1|to=carried|row=T1|0" \
  "$(/usr/bin/grep -F '|ref=record/wave-x/recE.md#1|' "$STL" | sed 's/|by=.*//')|$(/usr/bin/grep -c '^moved: ' "$STP")"
ll_verb "$ST" T1
expect_eq "(st0d) T1 lands through ready" "0" "$LL_RC"
[ "$LL_RC" = 0 ] || printf '      ready said: %s\n' "$LL_OUT"
expect_contains "(st0g) …its words name the landing" "LANDED T1 " "$LL_OUT"
expect_absent "(st0g) …and hold no UNSETTLED, the last registered review (Z) carrying no findings line" "UNSETTLED" "$LL_OUT"
ST_C="$(ll_field "$(ll_ev "$ST" published | /usr/bin/grep '|row=T1|' | tail -1)" commit)"
expect_nonempty "(st0e) the landing record names T1's published commit, which the rows below read" "$ST_C"

section "§SAMESITE: a fix row's landing reads fixed every finding at the site of the finding it was born for, with no move (AC-4.1)"
# fails-when: a second record's finding at the same site still needs `finding-move … fixed` after the landing.
expect_contains "(ss1) B's finding, the born finding's line moved down two at B's head, reads fixed by T1 with no move" \
  "recB.md#1 T1 moved" "$(ll_fixed "$ST")"
expect_eq "(ss1b) …its move is the landing's event in the run's log, naming the landing's commit" \
  "run/v1|ev=finding|ref=record/wave-x/recB.md#1|to=fixed|row=T1|by=landing|landing=$ST_C" \
  "$(/usr/bin/grep -F '|ref=record/wave-x/recB.md#1|to=fixed|' "$STL" | log_untag | sed 's/|at=.*//')"
expect_eq "(ss1c) …and no settled line is written beside it" "0" "$(ll_ev "$ST" settled | grep -c .)"
expect_eq "(ss2) …its ask is closed by the landing" "closed|landing T1" "$(ll_ask "$ST" record/wave-x/recB.md#1)"
expect_absent "(ss3) C's finding, at a line the born finding's head did not have, is not settled" "recC.md#1" "$(ll_fixed "$ST")"
expect_eq "(ss3b) …and its ask stays open" "open" "$(ll_ask "$ST" record/wave-x/recC.md#1 | cut -d'|' -f1)"
ST_FM="$(ll_poker "$ST" finding-move record/wave-x/recB.md#1 fixed T2)"; ST_FMRC=$?
expect_eq "(ss4) finding-move on a finding the landing settled is refused (exit 1)" "1" "$ST_FMRC"
expect_contains "(ss4b) …naming the landing" "settled by the landing of T1 at ${ST_C}" "$ST_FM"
# The refusal asks for the landing library by the function it reads. Loading the fields library, as the roster library
# does, sets the reader's text and not that function, so the verb is run here in a shell holding fields.sh and the proof
# library, and not line.sh, its other readers stubbed: it must load line.sh itself and refuse, never skip the check.
ST_FV="$(sed -n '/^  poker_verb_finding_move() {$/,/^  }$/p' "$REPO/hooks/poker/proof.sh")"
expect_contains "(ss4c) the finding-move verb is read out of the poker's proof part" "line_settled_by" "$ST_FV"
ST_FL="$(bash -c 'BIONIC_LIB="$1"; . "$1/loader.sh" && . "$1/fields.sh" && bionic_need proof.sh proof_finding_rating || exit 3
  die() { printf "%s\n" "$*"; }; clean() { printf "%s" "$1"; }; deferral_fold() { printf "%s" "$1"; }
  proof_finding_rating() { printf "S2 high\n"; }; user_said() { :; }; plan_verb_open() { :; }
  review_readings() { printf "%s\tq\th\n" "${FM_ID%#*}"; }; docs_root() { printf "%s" "$PV_REPO"; }
  proof_findings() { printf "1\tS2\thigh\tx\tx\tx\tt\n"; }; units_rows() { printf "T2\n"; }
  proof_finding_event() { printf "WRITTEN\n"; }
  eval "$2"; declare -F line_settled_by >/dev/null && echo "line.sh preloaded"
  FM_ID="$3" FM_TO=fixed FM_ROW=T2 PV_PLAN="$4" PV_REPO="$5" HOOK_DIR=x
  poker_verb_finding_move' _ "$REPO/payload/scripts/lib" "$ST_FV" record/wave-x/recB.md#1 "$STP" "$ST" 2>&1)"; ST_FLRC=$?
expect_eq "(ss4d) …with the fields library loaded and the landing library not, the move is still refused (exit 1)" "1" "$ST_FLRC"
expect_contains "(ss4e) …naming the landing" "settled by the landing of T1 at ${ST_C}" "$ST_FL"
expect_absent "(ss4f) …and the landing library was not loaded before the verb ran" "line.sh preloaded" "$ST_FL"

section "§CARRIED: a carried finding reads fixed when its row lands; a carry to a landed row closes at once (AC-4.2)"
# fails-when: the carried finding stays open past the row's landing, or a carry to a landed row never closes.
expect_contains "(ca1) E's finding, carried to T1, reads fixed by T1 once T1 lands" "recE.md#1 T1 moved" "$(ll_fixed "$ST")"
expect_eq "(ca1b) …and its ask, answered carry to T1's landing, is closed by the landing" "closed|landing T1" \
  "$(ll_ask "$ST" record/wave-x/recE.md#1)"
ST_CM="$(ll_poker "$ST" finding-move record/wave-x/recC.md#1 carried T1)"; ST_CMRC=$?
expect_eq "(ca2) a carry of C to T1, already landed, exits 0" "0" "$ST_CMRC"
expect_eq "(ca2b) …and its ask closes at once" "closed" "$(ll_ask "$ST" record/wave-x/recC.md#1 | cut -d'|' -f1)"
expect_contains "(ca2c) …and C reads fixed by T1" "recC.md#1 T1 moved" "$(ll_fixed "$ST")"

section "§CELL: a landing writes no criterion's cell or key: no suite a landing ran discharges or evidences a criterion"
# fails-when: a landing writes a criterion's proof from the suites it ran, or its waiver is read over.
ll_cell() { bash "$REPO/payload/scripts/reader.sh" "$1" cell "$2" 2>/dev/null | paste -sd' ' -; }   # <plan> <AC> -> the reader's cell
expect_eq "(ce1) AC-1.1's cell still reads pending after T1 landed green on a.test.sh, its eval's suite: the landing proves no criterion" \
  "state=pending" "$(ll_cell "$STP" AC-1.1)"
expect_eq "(ce2) AC-1.2, waived, keeps its waiver: a landing never overwrites one" "state=discharged by=waiver" "$(ll_cell "$STP" AC-1.2)"
expect_eq "(ce2b) …and the record names no cell settled" "0" "$(ll_ev "$ST" settled | grep -c .)"

section "§STARTER: a whole run the tick or the orchestrator started is no hand-hold; a person's past the first is one"
# `regression-run --starter <tick|orchestrator|person>` writes `starter=` on its `ev=run` line; a run past the record's first counts as
# second-regressions only when a person started it, a proof past the first only when its run line names no starter. FIXTURE FIDELITY:
# the run lines carry the verb's own fields in its order, the proofs are lib/proof.sh's `proof_event`. fails-when: a run the machine
# started counts, a person's second run is not counted, a person's proved run counts twice, or a proof of a starter-less run stops counting.
sr_report() {  # <root> [flags…] -> the hand-holds counts line of the root's plan
  ( cd "$1" && CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO/payload" \
      bash "$BIONIC_HOOKS_DIR/session-poker.sh" landing-report --hand-holds "${@:2}" "$(ll_plan "$1")" 2>/dev/null ) | grep '^hand-holds: '
}
sr_second() { sr_report "$1" | sed -n 's/.*· second-regressions=\([0-9]*\) ·.*/\1/p'; }   # <root> -> the count alone
sr_hex() { local i s=""; for i in $(seq "$2"); do s="$s$1"; done; printf '%s' "$s"; }   # <char> <n> -> the char n times
sr_run() {  # <head char> <minute> [starter] -> one ev=run line of a regression run, in regression-run's field order
  local h; h="$(sr_hex "$1" 40)"
  printf 'run/v1|ev=run|log=record/wave-x/regression-run-%s.log|head=%s|dirty=0|rc=0|sha256=%s%s|at=2026-10-20T10:%s:00Z\n' \
    "$h" "$h" "$(sr_hex e 64)" "${3:+|starter=$3}" "$2"
}
sr_proofs() {  # <root> <head char>… -> one regression proof per head, citing that head's run log, as the floor writes it
  local p c h; p="$(ll_plan "$1")"; shift
  for c in "$@"; do
    h="$(sr_hex "$c" 40)"
    LOG_AT=2026-10-20T11:00:00Z bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_event "$2" kind=regression "head=$3" "evidence=$4"' _ \
      "$REPO/payload/scripts/lib" "$p" "$h" "record/wave-x/regression-run-$h.log"
  done
}

SR1="$(ll_world)"
{ sr_run a 01 tick; sr_run b 02 tick; } >> "$(ll_log "$SR1")"
expect_contains "(sr0) precondition: the report prints its counts line for the world, second-regressions among them" \
  "· second-regressions=" "$(sr_report "$SR1")"
expect_eq "(sr1) two regression runs the tick started: second-regressions=0" "0" "$(sr_second "$SR1")"
sr_run c 03 person >> "$(ll_log "$SR1")"
expect_eq "(sr2) …and a third that a person started, past the first: second-regressions=1" "1" "$(sr_second "$SR1")"
sr_run d 04 orchestrator >> "$(ll_log "$SR1")"
expect_eq "(sr2b) …and a fourth the orchestrator started adds nothing: still 1" "1" "$(sr_second "$SR1")"
sr_proofs "$SR1" a b c d
expect_eq "(sr2c-0) precondition: the run's log holds the four regression proofs" "4" "$(grep -c '|ev=proof|kind=regression|' "$(ll_log "$SR1")")"
expect_eq "(sr2c) …and a proof of each of the four runs adds nothing: the person's run counts once, the machine's proofs none" \
  "1" "$(sr_second "$SR1")"

# (sr3) the older record: run lines with no starter.
SR3="$(ll_world)"
{ sr_run a 01; sr_run b 02; } >> "$(ll_log "$SR3")"
sr_proofs "$SR3" a b
expect_eq "(sr3) two runs with no starter, both proved: the proof past the first counts, second-regressions=1" "1" "$(sr_second "$SR3")"
SR4="$(ll_world)"
{ sr_run a 01 tick; sr_run b 02 tick; } >> "$(ll_log "$SR4")"
sr_proofs "$SR4" a b
expect_eq "(sr4) …and the same two proofs of runs the tick started: second-regressions=0" "0" "$(sr_second "$SR4")"

section "§NEEDS-YOU: a refusal that named a person as its exit is a hand-hold: needs-you joins total, and the header names the fields the printf prints (AC-2.4)"
# fails-when: a needs=person refusal in the window reads needs-you=0 or total=0, one of another needs= or outside the window counts, or the header's fields drift from the printf's.
ny() {  # <needs> <at> -> `total=<n> needs-you=<n>` of a world whose record holds that one refusal, over a window of two hours
  local r; r="$(ll_world)"
  printf 'run/v1|ev=hand|what=refusal|needs=%s|wall=x|why=refused|at=%s\n' "$1" "$2" >> "$(ll_log "$r")"
  sr_report "$r" --since 2026-10-20T10:00:00Z --until 2026-10-20T12:00:00Z | sed 's/^hand-holds: \(total=[0-9]*\) .* \(needs-you=[0-9]*\) .*/\1 \2/'
}
expect_eq "(ny1) needs=person inside the window: needs-you=1, total=1" "total=1 needs-you=1" "$(ny person 2026-10-20T11:00:00Z)"
expect_eq "(ny2) …needs=other counts nothing" "total=0 needs-you=0" "$(ny other 2026-10-20T11:00:00Z)"
expect_eq "(ny3) …and needs=person before the window's start counts nothing" "total=0 needs-you=0" "$(ny person 2026-10-20T09:00:00Z)"
NY_SRC="$REPO/hooks/poker/line.sh"; NY_HDR="$(sed -n '/^#   hand-holds: total=<n>/,/^# THE WINDOW/p' "$NY_SRC")"
NY_PF="$(/usr/bin/grep -m1 "printf 'hand-holds: total=" "$NY_SRC" | /usr/bin/grep -o '[a-z-]*=%d' | sed 's/=%d//' | tr '\n' ' ')"
expect_contains "(ny4-0) precondition: the printf's fields are read, needs-you last among them" "adoptions fixed needs-you " "$NY_PF"
expect_eq "(ny4) the header's example line and its per-kind rows name the fields the printf prints, in its order" "$NY_PF|$NY_PF" \
  "$(printf '%s\n' "$NY_HDR" | sed -n 1p | /usr/bin/grep -o '[a-z-]*=<n>' | sed 's/=<n>//' | tr '\n' ' ')|total $(printf '%s\n' "$NY_HDR" | /usr/bin/grep -o '^#   [a-z][a-z-]*  ' | tr -d '# ' | sed 's/$/ /' | tr -d '\n')"

section "§ONE-HEAD: a drainer whose code a landing moved starts again in its place, on one head's code"
# fails-when: T2 runs T1's units library over its own line library, the drainer starts again twice or not at all, an event is written twice, or T1's carry starts again.
RO="$(ll_rworld)"; cp -R "$REPO/payload" "$RO/payload" && git -C "$RO" add payload && git -C "$RO" commit -qm "the code"
for t in T1 T2; do git -C "$RO/.worktrees/$t" merge -q --no-edit wave/x; done; LO="$RO/.worktrees/T1/payload/scripts/lib"
printf '\nline_probe() { return 0; }\n' >> "$LO/line.sh"; awk '{ print } /^units_record_landings\(\) \{$/ { print "  line_probe || return 0" }' "$LO/units.sh" > "$LO/u"
mv "$LO/u" "$LO/units.sh"; git -C "$RO/.worktrees/T1" commit -qam "T1: line_probe"; ll_commit_suite "$RO" T1 a "$(ll_block_body o-T1 a green)"
line_event "$(ll_plan "$RO")" published row=T0 "commit=$(ll_head "$RO")" kind=git by=- why=-
SPAWN="$RO/payload/scripts/spawn-worktree.sh" ll_verb_bg "$RO" T1 "$WORLD_ROOT/o1.out"; ll_wait_lines "$LL_SIG/o-T1.runs" 1
SPAWN="$RO/payload/scripts/spawn-worktree.sh" ll_verb_bg "$RO" T2 "$WORLD_ROOT/o2.out"; ll_wait_ready "$RO" T2
OHD="$(ll_drainer "$RO")"
touch "$LL_SIG/o-T1.go"; ll_wait_file "$WORLD_ROOT/o1.out.rc" 1200; ll_wait_file "$WORLD_ROOT/o2.out.rc" 1200
expect_eq "(oh1) T2 lands; the drainer started again once, in its own pid, and no command is missing" "0 1 0" \
  "$(cat "$WORLD_ROOT/o2.out.rc") $(/usr/bin/grep -c "^restart: .* pid ${OHD:-none} starts again" "$(ll_drain_log "$RO")") $(/usr/bin/grep -c 'command not found' "$(ll_drain_log "$RO")")"
expect_eq "(oh2) …each of its events written once, after the world's" "ready candidate verdict published" "$(ll_acts "$RO" | /usr/bin/grep '|row=T2|' | cut -d'|' -f2 | sed 's/^ev=//' | tr '\n' ' ' | sed 's/ $//')"
expect_eq "(oh3) T1, whose head never moved under its carry, lands and its carry never starts again" "0 0" "$(cat "$WORLD_ROOT/o1.out.rc") $(/usr/bin/grep -c '^restart' "$WORLD_ROOT/o1.out")"

section "§STALE: a landing that deletes a section or words a criterion's eval cites is returned naming it, until the criterion is restated or waived (AC-11.1, AC-11.2)"
# fails-when: T1 deletes §RUN from a.test.sh and the words two evals quote, and lands with nothing said; or it lands while
# a criterion reads as its dispatch recorded it, unwaived; or a criterion written in free prose holds it.
SL="$(ll_world)"; SLP="$(ll_plan "$SL")"; ll_launch "$SL" T1 a.test.sh
printf '# §RUN: one case\n' >> "$SL/tests/a.test.sh"; printf 'echo "the gone words"\n' > "$SL/p.sh"
git -C "$SL" add -A && git -C "$SL" commit -qm "a section and the words"
git -C "$SL/.worktrees/T1" merge -q --no-edit wave/x && sed -i '' '/§RUN/d' "$SL/.worktrees/T1/tests/a.test.sh" \
  && printf 'echo\n' > "$SL/.worktrees/T1/p.sh" && git -C "$SL/.worktrees/T1" commit -qam "T1: both gone"
{ printf '\n## Test design\n\n| Requirement | Approach | Criterion | Test type | Test | Fails when | Task |\n|---|---|---|---|---|---|---|\n'; printf '%s\n' \
  '| REQ-1 | r | AC-9.1 | hermetic | `tests/run.sh --only a.test.sh` §RUN → one case | x | T1 |' \
  '| REQ-1 | r | AC-9.2 | hermetic | `tests/run.sh --only b.test.sh` → prints `the gone words` | x | T1 |' \
  '| REQ-1 | r | AC-9.3 | hermetic | `tests/run.sh --only b.test.sh` → it says "the gone words" | x | T1 |' \
  '| REQ-1 | r | AC-9.4 | hermetic | `tests/run.sh --only b.test.sh` → it says the gone words | x | T1 |' \
  '| REQ-1 | r | AC-9.5 | hermetic | `tests/run.sh --only a.test.sh` §RU, a prefix of the name the row deletes | x | T1 |'; } >> "$SLP"; seal_fixture "$SLP"
( . "$REPO/payload/scripts/lib/fields.sh"; eval "$(sed -n '/^roster_dispatch_event() {/,/^}/p' "$REPO/payload/scripts/lib/roster.sh")"
  BIONIC_LIB="$REPO/payload/scripts/lib" BIONIC_ROOT="$SL" BIONIC_SID="$WORLD_SID" _RULING_LIB_DIR="$REPO/payload/scripts/lib"
  roster_dispatch_event "status=confirmed|row=T1|name=wx-T1|brief=.bionic/docs/record/wave-x/briefs/T1.md|brief_sum=s|plan=$SLP" )
SL_REC="$(ll_field "$(ll_ev "$SL" dispatch | tail -1)" criteria)"
expect_eq "(sl0) the dispatch records each criterion's sum, as the plan reads it, on its event" \
  "$(bash -c '. "$1" && plan_read_criterion_sums "$2"' _ "$REPO/payload/scripts/lib/plan-read.sh" "$SLP" | tr '\t\n' ':,' | sed 's/,$//')" "$SL_REC"
expect_regex "(sl0) …four criteria, each with a number" '^AC-9\.1:[0-9]+,AC-9\.2:[0-9]+,AC-9\.3:[0-9]+,AC-9\.4:[0-9]+,AC-9\.5:[0-9]+$' "$SL_REC"
sl_stale() { printf '%s\n' "${1:-$LL_OUT}" | awk '$1 == "STALE" { printf "%s%s %s", n++ ? "|" : "", $2, $3 }'; }
ll_verb "$SL" T1
expect_eq "(sl1) AC-11.1 the row is returned STALE naming the section's criterion and both quoting ones; the prose one and a prefix of the name hold nothing" \
  "1|T1 AC-9.1|T1 AC-9.2|T1 AC-9.3" "$LL_RC|$(sl_stale)"
expect_contains "(sl1) …each line names what the row deletes" "§RUN of tests/a.test.sh" "$LL_OUT"
expect_eq "(sl1) …the log returns it, why=stale, and no suite ran" "why=stale 0" \
  "$(ll_ev "$SL" returned | tail -1 | tr '|' '\n' | grep '^why=') $(ll_ev "$SL" verdict | grep -c '|row=T1|')"
SLH="$( cd "$SL" && CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$SPAWN" land "$SL/.worktrees/T1" --by-hand --reason pair 2>&1 )"; SLH_RC=$?
expect_eq "(sl1h) …a landing by hand is refused the same way, and nothing publishes" "2|T1 AC-9.1|T1 AC-9.2|T1 AC-9.3|0" \
  "$SLH_RC|$(sl_stale "$SLH")|$(ll_ev "$SL" published | grep -c '|row=T1|')"
printf 'run/v1|ev=waiver|ac=AC-9.1|by=Dana|said=waive it|at=2026-10-20T00:00:00Z\n' >> "$(ll_log "$SL")"; seal_fixture "$SLP"
ll_verb "$SL" T1
expect_eq "(sl2) AC-11.2 the waived criterion no longer holds it; the two that read as at dispatch still do" "1|T1 AC-9.2|T1 AC-9.3" "$LL_RC|$(sl_stale)"
sed -i '' '/AC-9\.[23] /s/| x |/| restated |/' "$SLP"; seal_fixture "$SLP"
ll_verb "$SL" T1
expect_eq "(sl3) AC-11.2 once both rows differ from their text at dispatch, the row lands" "0|" "$LL_RC|$(sl_stale)"
expect_contains "(sl3) …LANDED" "LANDED T1 " "$LL_OUT"

section "§GONE: a row that deletes a suite in its set lands with no command between, and the landing says the suite left the set (AC-24.3)"
# fails-when: the row lands only once a command takes the suite out of its set, or lands saying nothing of it.
GN="$(ll_world)"; ll_launch "$GN" T1 a,c; ( cd "$GN" && world_cost a.test.sh 5 && world_suite c green >/dev/null )
git -C "$GN" add tests/c.test.sh && git -C "$GN" commit -qm "suite c" && git -C "$GN/.worktrees/T1" merge -q --no-edit wave/x
git -C "$GN/.worktrees/T1" rm -q tests/c.test.sh && git -C "$GN/.worktrees/T1" commit -qm "T1: c removed"; ll_verb "$GN" T1
expect_eq "(gn1) AC-24.3 the row lands on its first ready, a,c in its set and c deleted" "0" "$LL_RC"
expect_contains "(gn1) …LANDED" "LANDED T1 " "$LL_OUT"
expect_eq "(gn2) AC-24.3 the landing says c left the set, and a did not" "GONE T1 c.test.sh" "$(printf '%s\n' "$LL_OUT" | /usr/bin/grep '^GONE ' | cut -d' ' -f1-3)"

section "§REPORT-PARTS: the report splits a landing's minutes by part, read from the record, and prints no count nothing writes (AC-13.1, AC-13.2)"
# One row's hour from 10:00, each second given to the first part holding it: no drainer to :05, queue to :15, gate to :25,
# its red proving to :35, the head's judge and a prefix probe to :41, rework to :44 (an ask at :42 inside it), gate to :48,
# green proving to :58, queue to 11:00. FIXTURE FIDELITY: the verdicts are `_line_verdict_put`'s, given LINE_ASKED and
# LINE_BEHIND as the drain sets them (the prefix probe adds the probe= a bisect names); every line is line_event's.
# fails-when: the writer drops asked=, a part is missing, the parts do not sum to the minutes, or the line prints reused=.
rp_e() { echo $((1795168800 + $1 * 60)); }   # <minute past 10:00 on 2026-11-20> -> its epoch
rp_t() { printf '2026-11-20T%02d:%02d:00Z' $((10 + $1 / 60)) $(($1 % 60)); }   # <minute> -> its instant
rp_ev() { LOG_AT="$(rp_t "$1")" line_event "$P" "${@:2}" >/dev/null; }   # <minute> <ev> <k=v>...
rp_v() { LOG_AT="$(rp_t "$1")" LINE_WIDTH=1 LINE_ASKED="$(rp_e "$2")" LINE_BEHIND="$3" _line_verdict_put "$P" T1 "$4" a.test.sh "$5" /l "$(rp_e "$6")"; }
rp_plant() {  # <root> — the hour above in its run's log
  local P c1 c2 h; P="$(ll_plan "$1")"; c1="$(printf 'c%.0s' $(seq 40))"; c2="$(printf 'd%.0s' $(seq 40))"; h="$(ll_head "$1")"
  LOG_AT=2026-11-20T09:59:00Z line_event "$P" drain state=stop why=idle >/dev/null
  rp_ev 0 ready row=T1 name=wx-T1 "commit=$c1" branch=wt/T1 tree=/t suites=a.test.sh; rp_ev 5 drain state=start
  rp_ev 15 candidate row=T1 "base=$h" "commit=$c1" tree=/t; rp_v 35 15 load "$c1" red 25; rp_v 38 35 - "$h" red 35
  rp_ev 41 verdict row=T1 "commit=$c1" suite=a.test.sh result=red log=/l "admitted=$(rp_e 38)" width=1 "probe=$c1"
  rp_ev 41 returned row=T1 why=red; rp_ev 44 ready row=T1 name=wx-T1 "commit=$c2" branch=wt/T1 tree=/t suites=a.test.sh
  rp_ev 44 candidate row=T1 "base=$h" "commit=$c2" tree=/t; rp_v 58 42 x:w:T9 "$c2" green 48
  rp_ev 60 published row=T1 "commit=$c2" kind=queue by=- why=-
}
rp_report() { ( cd "$1" && CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO/payload" bash "$BIONIC_HOOKS_DIR/session-poker.sh" landing-report --rows "$(ll_plan "$1")" 2>/dev/null ); }
rp_parts() { rp_report "$1" | grep '^T1 queue ' | sed 's/.* \(minutes=.*\) width=.*/\1/'; }   # <root> -> minutes= to nodrain=
RP="$(ll_world)"; rp_plant "$RP"
expect_contains "(rp0-pre) the writer puts asked= and behind= after admitted=" "|admitted=$(rp_e 48)|asked=$(rp_e 42)|behind=x:w:T9|width=1|" "$(ll_ev "$RP" verdict)"
RP_P="minutes=60.0 runs=2 queue=12.0 gate=14.0 prove=20.0 probe=6.0 rework=3.0 nodrain=5.0"
expect_eq "(rp1) AC-13.1 the row prints its hour by part" "$RP_P" "$(rp_parts "$RP")"
expect_eq "(rp2) AC-13.1 …and the parts sum to its minutes" "60 60" \
  "$(rp_parts "$RP" | tr ' =' '\n ' | awk '$1 == "minutes" { m = $2 + 0 } $1 != "minutes" && $1 != "runs" { s += $2 } END { print m, s }')"
RP_L="$(rp_report "$RP" | grep '^landings: ')"
expect_contains "(rp3-pre) the line counts the row's two runs, not its probes" "· runs: green=1 red=1 none=0 discarded=0 red-then-green=0 run=0 absent=0 ·" "$RP_L"
expect_absent "(rp3) AC-13.2 …and holds no reused=" "reused=" "$RP_L"
RPM="$(ll_world)"
anchor fn payload/scripts/lib/line.sh '${LINE_ASKED:+"asked=$LINE_ASKED" "behind=${LINE_BEHIND:--}"}' _line_verdict_put ''
( eval "$(declare -f _line_verdict_put | sed "$ANCHOR_SED")"; rp_plant "$RPM" )
expect_contains "(rp4m-pre) the mutant wrote its verdicts with no asked=" "|admitted=$(rp_e 48)|width=1|" "$(ll_ev "$RPM" verdict)"
expect_eq "(rp4m) MUTANT the writer drops asked=: the gate's minutes fall to the queue" "${RP_P/queue=12.0 gate=14.0/queue=26.0 gate=0.0}" "$(rp_parts "$RPM")"
# §ASK's landing started a drainer: it wrote its start, and its stop once no entry was left.
rp_stopped() { ll_ev "$RK" drain | grep -q '|state=stop|'; }
wait_for 30 rp_stopped
expect_eq "(rp5) the drainer recorded its start and its stop" "start: stop:idle" \
  "$(ll_ev "$RK" drain | while IFS= read -r v; do printf '%s:%s ' "$(ll_field "$v" state)" "$(ll_field "$v" why)"; done | sed 's/ $//')"

finish
