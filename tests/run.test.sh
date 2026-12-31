#!/bin/bash
# tests/run.test.sh — the test runner obeys the user's order.
# §ORDER. While `order <words>` stands, tests/run.sh refuses to start a suite and prints the words, for the bound session and for a shell with no session key; `order lift` ends it, and an order only the log holds stops it the same.
# §SETTLED. At a settled head (proved with no build row open) the working checkout's door refuses a run nothing owes.
# §MARK. A command the suite wall marked as a reviewer's declared run passes that head; nothing else does.
# §ASKS-BY-MEMORY. How many files a run asks for at once depends on memory, never on the load.
# THE WORLD. A scratch project with this tree's runner, framework and libraries, a stub suite that counts its runs, and a plan bound to the session; the gate's store, share and machine readings are pinned under the suite's mktemp root.
# Stub suites: x, a green row and a line per run; f1-f4, a line and an exit; h, a green row, the BIONIC_HELD it saw and the BIONIC_WATCH_ names it inherited.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"

REPO="$BIONIC_SCRIPTS_DIR"
POKER="${RUN_POKER_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-poker.sh}"

TMPROOT="$(mktemp -d "${TMPDIR:-/tmp}/run-test.XXXXXX")"
TMPROOT="$(cd "$TMPROOT" && pwd -P)"
trap 'rm -rf "$TMPROOT"' EXIT
. "$(dirname "$0")/lib/world.sh"; world_machine 8 8192 10 0   # 8 cores, a tenth of memory used, no core in use

SID="5c1e7f20-3a4b-4c8d-9e0f-1a2b3c4d5e6f"
export BIONIC_PLUGINS_DIR="$TMPROOT/no-plugins"
mkdir -p "$BIONIC_PLUGINS_DIR" "$TMPROOT/config/bionic" "$TMPROOT/gate/cost"
printf '80\n' > "$TMPROOT/config/bionic/share"
printf '1:0.1:1:1700000000\n' > "$TMPROOT/gate/cost/seed"
RT_ENV=(-u BIONIC_GATE_ADMIT -u BIONIC_GATE_AGENT -u BIONIC_GATE_LANDING -u BIONIC_GATE_MARK
  "CLAUDE_CONFIG_DIR=$TMPROOT/config" "BIONIC_GATE_DIR=$TMPROOT/gate" BIONIC_GATE_POLL=0.1)

W="$TMPROOT/world"
mkdir -p "$W/tests/lib" "$W/payload/scripts/lib" "$W/.bionic/tmp"
cp "$REPO/tests/run.sh" "$W/tests/run.sh"
cp "$REPO/tests/lib/resolve-roots.sh" "$REPO/tests/lib/assert.sh" "$W/tests/lib/"
cp "$REPO"/payload/scripts/lib/*.sh "$W/payload/scripts/lib/"
cat > "$W/tests/x.test.sh" <<'SUITE'
#!/bin/bash
set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
printf 'ran\n' >> "$(dirname "$0")/../ran.log"
expect_eq "x runs" "1" "1"
finish
SUITE
cat > "$W/tests/h.test.sh" <<'SUITE'
#!/bin/bash
. "$(dirname "$0")/lib/resolve-roots.sh"; . "$(dirname "$0")/lib/assert.sh"
printf 'held=%s watch=%s\n' "${BIONIC_HELD-unset}" "$(env | sed -n 's/^\(BIONIC_WATCH_[A-Z_]*\)=.*/\1/p' | sort | paste -sd, -)" >> "$(dirname "$0")/../held.log"
expect_eq "h runs" 1 1
finish
SUITE
rt_plant() { printf '#!/bin/bash\n. "$(dirname "$0")/lib/resolve-roots.sh"; . "$(dirname "$0")/lib/assert.sh"\necho "%s" >&2\nexit %s\nfinish\n' "$2" "$3" > "$W/tests/$1.test.sh"; }
RF='fork: Resource temporarily unavailable'; rt_plant f1 "tests/f1.test.sh: $RF" 1; rt_plant f2 'FAIL: red' 1; rt_plant f3 "tests/f3.test.sh: $RF" 0; rt_plant f4 "missing 'y' in: tests/f4.test.sh: $RF" 1
( cd "$W" && git init -q . \
  && printf '.bionic/\nran.log\nheld.log\n' > .gitignore && git add -A && git commit -qm world ) >/dev/null 2>&1
P="$(plan_fixture "$W/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave \
  "| T1 | 4 | build | the first build | implementor | — | — | 30 | REQ-1 | a.sh | — | — | pending |")"
bound_marker "$W" "$SID" "$P" >/dev/null 2>&1

rt_poke() {
  OUT="$(cd "$W" && env "${RT_ENV[@]}" CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$POKER" "$@" 2>&1)"; RC=$?
}
rt_run() {
  if [ "${1:-}" = nokey ]; then
    OUT="$(cd "$W" && env -u CLAUDE_CODE_SESSION_ID "${RT_ENV[@]}" bash tests/run.sh --only x.test.sh 2>&1)"; RC=$?
  else
    OUT="$(cd "$W" && env "${RT_ENV[@]}" CLAUDE_CODE_SESSION_ID="$SID" bash tests/run.sh --only x.test.sh 2>&1)"; RC=$?
  fi
}
rt_order() { bash "$REPO/payload/scripts/reader.sh" "$P" order | sed -nE 's/^(order|said)=//p' | paste -sd'|' -; cksum < "$P"; }
rt_runs() { if [ -f "$W/ran.log" ]; then wc -l < "$W/ran.log" | tr -d ' '; else printf '0'; fi; }

section "§ORDER: an order in words stops every suite at the runner, with the words, until it is lifted"
expect_eq "O0 the world's plan is the session's bound run" "plan=$P" "$(grep '^plan=' "$W/.bionic/tmp/engaged-$SID.state")"
WORDS="no suites until I say"

RT_SUM="$(cksum < "$P")"
rt_poke order
expect_eq "O7 order passed no words is its usage error (exit 2), and no order stands (O1 reads one through the same reader)" \
  "2|none" "$RC|$(rt_order | head -1)"
rt_poke order "$WORDS"
expect_eq "O1 order records its words (exit 0), the reader's standing order with them, the plan's sum unchanged" \
  "0|given|$WORDS
$RT_SUM" "$RC|$(rt_order)"

rt_run
expect_eq "O2 with the order open, the runner refuses (exit 1)" "1" "$RC"
expect_contains "O2b …printing the user's words" "$WORDS" "$OUT"
expect_eq "O2c …and the suite never ran" "0" "$(rt_runs)"
rt_run nokey
expect_eq "O3 a shell with no session key is refused the same (exit 1)" "1" "$RC"
expect_contains "O3b …with the same words" "$WORDS" "$OUT"
expect_eq "O3c …and the suite never ran" "0" "$(rt_runs)"

rt_poke order lift 'an agent wrote this'
expect_eq "O8 a lift passed words is its usage error (exit 2), and the order stands" \
  "2|given|$WORDS" "$RC|$(rt_order | head -1)"
rt_poke order lift
expect_eq "O4 order lift ends it (exit 0): no order stands, the plan's sum unchanged" "0|none
$RT_SUM" "$RC|$(rt_order)"

rt_run
expect_eq "O5 lifted, the runner runs the suite (exit 0)" "0" "$RC"
expect_eq "O5b …and the suite ran once" "1" "$(rt_runs)"
rt_ev() { local l; l="$(run_log "$P")"; mkdir -p "${l%/*}"; printf 'run/v1|ev=order|act=%s|said=held in the log|at=%s\n' "$1" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$l"; seal_fixture "$P" "$l"; }
rt_ev given; rt_run
expect_eq "O6 an order the log alone holds stops the runner, with its words, and the suite never ran again" "1|held in the log|1" \
  "$RC|$(printf '%s\n' "$OUT" | grep -o 'held in the log' | head -1)|$(rt_runs)"
rt_ev lifted
section "§FORK: a failed suite whose output holds the shell's own refusal of a process did not run: exit 0, its output shown, the caller's note written"
rt_fk() { OUT="$(cd "$W" && env "${RT_ENV[@]}" CLAUDE_CODE_SESSION_ID="$SID" bash tests/run.sh --only "$1.test.sh" 2>&1)"; FK="$FK$?:$(printf '%s\n' "$OUT" | awk -v l="$1.test.sh" '$1 == l { print $3 }') "; }; FK=""; rt_fk f1; F1="$OUT"; rt_fk f2; rt_fk f3; rt_fk f4
expect_eq "F1 refused, exit 1: not run (exit 0), its line shown · exit 1 without it: red · refused, exit 0: green · quoted: red" "0:REFUSED 1:FAIL 0:PASS 1:FAIL 1" "$FK$(printf '%s\n' "$F1" | grep -c "^tests/f1.test.sh: $RF\$")"
# BIONIC_NOT_ADMITTED names a file the runner writes a line to when it ran nothing; a red run leaves it empty.
rt_note() { : > "$TMPROOT/note"; ( cd "$W" && env "${RT_ENV[@]}" CLAUDE_CODE_SESSION_ID="$SID" BIONIC_NOT_ADMITTED="$TMPROOT/note" \
  bash tests/run.sh --only "$1.test.sh" >/dev/null 2>&1 ); local r=$?; printf '%s:%s ' "$r" "$([ -s "$TMPROOT/note" ] && echo written || echo empty)"; }
expect_eq "F2 the runner that ran nothing writes the caller's note and exits 0 · one whose suite ran red leaves it empty and exits 1" \
  "0:written 1:empty " "$(rt_note f1; rt_note f2)"
section "§UNMEASURED: a file that ends 'not measured' has no result: exit 0 and the caller's note, with its words; a red beside it is still red"
# fails-when: the file reads as red (U1); the exit alone, or the words alone, stand for it (U1); the note leaves out the words, or
# is written beside a red, so a caller takes a red run for one that never ran (U2).
RU='not measured: tick: 4.0 cores are in use; the most: x 2.0'; rt_plant u1 "$RU" 75; rt_plant u2 "$RU" 1; rt_plant u3 'no words' 75
FK=""; rt_fk u1; U1="$OUT"; rt_fk u2; rt_fk u3
expect_eq "U1 exit 75 with the words: no result (exit 0), the words shown · the words with another exit: red · 75 without them: red" "0:NOT 1:FAIL 1:FAIL 1" \
  "$FK$(printf '%s\n' "$U1" | grep -c "NOT MEASURED (${RU#not measured: })")"
rt_noted() { : > "$TMPROOT/note"; ( cd "$W" && env "${RT_ENV[@]}" CLAUDE_CODE_SESSION_ID="$SID" BIONIC_NOT_ADMITTED="$TMPROOT/note" bash tests/run.sh --only "$@" >/dev/null 2>&1 ); printf '%s:' "$?"; paste -sd'|' - < "$TMPROOT/note"; }
expect_eq "U2 alone, or beside a green one, the note names the file and the words; beside a red one it is empty and the exit is 1" \
  "0:tests/run.sh: not admitted: u1.test.sh|tests/run.sh: not measured: u1.test.sh: ${RU#not measured: } 0:tests/run.sh: not admitted: u1.test.sh|tests/run.sh: not measured: u1.test.sh: ${RU#not measured: } 1:" \
  "$(rt_noted u1.test.sh) $(rt_noted u1.test.sh x.test.sh) $(rt_noted u1.test.sh f2.test.sh)"
rm "$W"/tests/u[123].test.sh; : > "$W/ran.log"
section "§HELD: a suite the runner starts from inside a held command never inherits the command's hold, by the door or --serial"
# A poker verb names its command's hold in BIONIC_HELD for every process it starts; a suite that inherited it would use the command's folder.
# The watch starts its tick with BIONIC_WATCH_ names, and a whole run the tick starts would hand them on: under BIONIC_WATCH_KEYS a
# watch test reads a second line of keys. fails-when: a BIONIC_WATCH_ name outside the scrub list reaches the suite.
RT_HELD="$(mktemp -d "$TMPROOT/bionic-held-$$.XXXXXX")" && chmod 700 "$RT_HELD"
RT_WATCH=(BIONIC_WATCH_KEYS=1 "BIONIC_WATCH_OWED=$TMPROOT/owed")
rt_held() { : > "$W/held.log"; OUT="$(cd "$W" && env "${RT_ENV[@]}" CLAUDE_CODE_SESSION_ID="$SID" BIONIC_HELD="$RT_HELD" "${RT_WATCH[@]}" bash tests/run.sh "$@" --only h.test.sh 2>&1)"; RC=$?; printf '%s|%s' "$RC" "$(cat "$W/held.log")"; }
expect_eq "H0 meta: the hold is a folder the proof holds reads in, and h run bare under it and the watch's names records them" \
  "$RT_HELD|held=$RT_HELD watch=BIONIC_WATCH_KEYS,BIONIC_WATCH_OWED" \
  "$(BIONIC_HELD="$RT_HELD" bash -c '. "$1" && _proof_held_dir && printf %s "$_PROOF_HELD_DIR"' _ "$REPO/payload/scripts/lib/proof.sh")|$(: > "$W/held.log"; cd "$W" && env BIONIC_HELD="$RT_HELD" "${RT_WATCH[@]}" bash tests/h.test.sh >/dev/null 2>&1; cat "$W/held.log")"
expect_eq "H1 the door: started held under the watch, the runner runs h green, and h sees no BIONIC_HELD and no BIONIC_WATCH_ name" "0|held=unset watch=" "$(rt_held)"
expect_eq "H2 --serial: the same" "0|held=unset watch=" "$(rt_held --serial)"
section "§FOLLOW: under the follower's one admission each of the runner's files asks under it; started otherwise each asks on its own"
# The follower (lib/follow.sh) asks once as kind whole and starts the runner under that admission. fails-when: a file of
# the run asks beside the admission, so it waits on its own run, or is believed on it and asks nothing (FW1).
rt_top() { ls "$TMPROOT/gate/requests" 2>/dev/null | awk '/^[0-9]+$/ && $1 + 0 > m { m = $1 + 0 } END { print m + 0 }'; }
rt_asks() {  # <above id> -> `<kind> <key>`, one per request filed past it, sorted
  local f
  for f in "$TMPROOT"/gate/requests/[0-9]*; do
    [ "${f##*/}" -gt "$1" ] 2>/dev/null || continue
    printf '%s %s\n' "$(sed -n 's/^kind=//p' "$f" | tail -n 1)" "$(sed -n 's/^key=//p' "$f" | tail -n 1)"
  done | LC_ALL=C sort | paste -sd',' -
}
rt_each() { (cd "$W/tests" && ls ./*.test.sh) | sed "s#^\./#$1 #" | LC_ALL=C sort | paste -sd',' -; }
rt_under() {  # <above id> -> the `under=` of each request filed past it, `-` for none, each value once
  local f
  for f in "$TMPROOT"/gate/requests/[0-9]*; do
    [ "${f##*/}" -gt "$1" ] 2>/dev/null || continue
    [ "$(sed -n 's/^kind=//p' "$f")" = whole ] || printf '%s\n' "$(sed -n 's/^under=//p;' "$f" | tail -n 1 | grep . || echo -)"
  done | LC_ALL=C sort -u | paste -sd',' -
}
rt_whole() { OUT="$(cd "$W" && env "${RT_ENV[@]}" CLAUDE_CODE_SESSION_ID="$SID" bash tests/run.sh 2>&1)"; RC=$?; }
RT_TOP="$(rt_top)"; RT_N="$(rt_runs)"
OUT="$(cd "$W" && env "${RT_ENV[@]}" CLAUDE_CODE_SESSION_ID="$SID" bash -c '. payload/scripts/lib/gate.sh; gate_ask_here a whole follow 2>/dev/null
  echo "admitted as $GATE_ASK_ID"; BIONIC_GATE_ADMIT="$GATE_ASK_ID" bash tests/run.sh 2>&1; gate_end "$GATE_ASK_ID" 0')"
FW_RUN="$(printf '%s\n' "$OUT" | sed -n 's/^admitted as //p')"
expect_eq "FW1 AC-33.5 a whole run under one whole admission runs its files, each asking under that admission (gating line|x's runs|asks|under)" \
  "1|$((RT_N + 1))|$( (rt_each work; echo ",whole follow") | tr ',' '\n' | grep . | LC_ALL=C sort | paste -sd',' -)|$FW_RUN" \
  "$(printf '%s\n' "$OUT" | grep -c '^Gating: ')|$(rt_runs)|$(rt_asks "$RT_TOP")|$(rt_under "$RT_TOP")"
FW_GATE="$(printf '%s\n' "$OUT" | grep '^Gating: ')"; RT_N="$(rt_runs)"
OUT="$(cd "$W" && env "${RT_ENV[@]}" CLAUDE_CODE_SESSION_ID="$SID" bash -c '. payload/scripts/lib/gate.sh; gate_ask_here a whole follow 2>/dev/null
  BIONIC_PROBE_USED_PCT=99 BIONIC_GATE_ADMIT="$GATE_ASK_ID" bash tests/run.sh 2>&1; gate_end "$GATE_ASK_ID" 0')"
expect_eq "FW1b …and with memory at 99% used once it is admitted, the same run finishes: its files waited, and ended as they did with room (gating line|x's runs|a file waited)" \
  "$FW_GATE|$((RT_N + 1))|yes" "$(printf '%s\n' "$OUT" | grep '^Gating: ')|$(rt_runs)|$(printf '%s\n' "$OUT" | grep -q '(work .*) waits for its turn and room' && echo yes || echo no)"
RT_TOP="$(rt_top)"; rt_whole
expect_eq "FW2 …started otherwise, each file asks as work (asks)" "$(rt_each work)" "$(rt_asks "$RT_TOP")"

section "§TIMED: a file whose header says timed is left out of a whole run, and --timed runs those files alone, one at a time"
# A file that holds a clock against a limit cannot share a busy machine fairly, so the whole run leaves it to --timed, which
# asks the gate as kind whole for each file. fails-when: the header unread, so a timed file runs in the whole run (TM1) or
# --timed runs nothing marked (TM2); the mark read past the header (TM1); --timed asking as work, or two timed files at
# once (TM2, TM3); the door refusing a timed file (TM4); --timed under another runner running (TM5); --timed over no marked file reading green (TM6); a real file that holds a clock left unmarked, or one whose rows count marked (TM8, TM8b).
rt_tplant() {  # <name> <header line|-> <body line|-> -> a suite that stamps its start and end in timed.log
  { printf '#!/bin/bash\n# tests/%s.test.sh — a fixture suite.\n' "$1"
    [ "$2" = - ] || printf '%s\n' "$2"
    printf '. "$(dirname "$0")/lib/resolve-roots.sh"; . "$(dirname "$0")/lib/assert.sh"\n'
    [ "$3" = - ] || printf '%s\n' "$3"
    printf 'echo "start %s" >> "$(dirname "$0")/../timed.log"; sleep 0.3; echo "end %s" >> "$(dirname "$0")/../timed.log"\nexpect_eq "%s runs" 1 1\nfinish\n' "$1" "$1" "$1"
  } > "$W/tests/$1.test.sh"
}
RT_MARK="# $(printf timed)"
rt_tplant t1 "$RT_MARK" -; rt_tplant t2 "$RT_MARK" -; rt_tplant tb - "$RT_MARK"
rt_timed() { : > "$W/timed.log"; : > "$W/ran.log"; OUT="$(cd "$W" && env -u BIONIC_TEST_WORK "${RT_ENV[@]}" CLAUDE_CODE_SESSION_ID="$SID" bash tests/run.sh "$@" 2>&1)"; RC=$?; }  # as a run no runner started
rt_tlog() { paste -sd' ' - < "$W/timed.log"; }
rt_timed
expect_eq "TM1 a whole run leaves both marked files out and runs the rest: x ran, tb (marked below its header) ran, t1 and t2 did not" \
  "1|start tb end tb" "$(rt_runs)|$(rt_tlog)"
expect_contains "TM1b …and it names the files it left to --timed" "Timed, left to tests/run.sh --timed: t1.test.sh t2.test.sh" "$OUT"
RT_TOP="$(rt_top)"; rt_timed --timed
expect_eq "TM2 --timed runs the marked files and nothing else, each asking the gate as kind whole (rc|x runs|asks)" \
  "0|0|whole t1.test.sh,whole t2.test.sh" "$RC|$(rt_runs)|$(rt_asks "$RT_TOP")"
expect_eq "TM3 …one at a time: each file ends before the next starts" "start t1 end t1 start t2 end t2" "$(rt_tlog)"
expect_contains "TM3b …and the run's tally counts them" "Gating: 2 passed, 0 failed" "$OUT"
: > "$W/timed.log"; OUT="$(cd "$W" && env "${RT_ENV[@]}" BIONIC_TEST_WORK="$TMPROOT" bash tests/run.sh --timed 2>&1)"; RC=$?
expect_eq "TM5 --timed under another runner is refused (exit 2) and runs nothing, so a copy of this tree cannot start its own timed files again" \
  "2||1" "$RC|$(rt_tlog)|$(printf '%s\n' "$OUT" | grep -c 'refused inside another test run')"
rt_timed --only t1.test.sh
expect_eq "TM4 the door runs a marked file named to it" "0|start t1 end t1" "$RC|$(rt_tlog)"
rm -f "$W/tests/t1.test.sh" "$W/tests/t2.test.sh"; rt_timed --timed
expect_eq "TM6 --timed with no marked file is refused (exit 2) and runs nothing" "2||0" "$RC|$(rt_tlog)|$(rt_runs)"
expect_contains "TM6b …saying no file is marked" "no suite under tests/ says timed in its header" "$OUT"
rt_timed --timed --only x.test.sh
expect_eq "TM7 --timed beside --only is a usage error (exit 2) that runs nothing" "2|0" "$RC|$(rt_runs)"
# fails-when: the version or a key asked for does not reach the timed file, or reaches one run without them, or an untimed file (TP1); a
# reading is shown only when the file is red (TP1); pairs asked for without --timed, or of no limit, run something (TP3).
rt_tplant t1 "$RT_MARK" 'echo "timed: tick 1.5 8.3 [$*]"'
rt_timed --timed --pairs abc tick wall; RT_P="$RC|$(rt_runs)|$(printf '%s\n' "$OUT" | grep '^timed: ')"; rt_timed --timed
expect_eq "TP1 --pairs hands the timed file the version and the limits, and a run without it hands it nothing" \
  "0|0|timed: tick 1.5 8.3 [--pairs abc tick wall] 0|timed: tick 1.5 8.3 []" "$RT_P $RC|$(printf '%s\n' "$OUT" | grep '^timed: ')"
expect_contains "TP2 meta: the file whose readings those were was green" "Gating: 1 passed, 0 failed" "$OUT"
RT_P=""; for a in "--pairs abc tick" "--timed --pairs abc" "--timed --pairs" "--only t1.test.sh --pairs abc tick"; do rt_timed $a; RT_P="$RT_P$RC:$(rt_tlog):$(rt_runs) "; done
expect_eq "TP3 pairs without --timed, or with no limit named, are a usage error that runs nothing" "2::0 2::0 2::0 2::0 " "$RT_P"
rm -f "$W/tests/t1.test.sh" "$W/tests/tb.test.sh" "$W/timed.log"
RT_DRY="$(cd "$REPO" && bash tests/run.sh --timed --dry-run 2>&1)"
RT_TF="$(printf '%s\n' "$RT_DRY" | awk -F'\t' '$1 ~ /\.test\.sh$/ { print $1 }')"
expect_contains "TM8 this tree's timed files hold its clocks against their targets" "time-target-2.test.sh" "$RT_TF"
expect_eq "TM8b …and none of the files whose rows count, so a change that adds starts is caught by the whole run" "" \
  "$(printf '%s\n' "$RT_TF" | /usr/bin/grep -x -e time-target.test.sh -e hook-timeout.test.sh -e speed.test.sh || true)"
RT_ROWS="$(cd "$REPO" && bash tests/run.sh --dry-run 2>&1 | awk -F'\t' '$1 ~ /\.test\.sh$/ { n++; if ($2 !~ /^[0-9]+$/) m++ } END { print n + 0 "|" m + 0 }')"
expect_eq "TM9 every untimed test file of this tree has its seconds in tests/timing.tsv, so none launches last for want of a row (files|without)" \
  "$(( $(ls "$REPO"/tests/*.test.sh | wc -l) - $(printf '%s\n' "$RT_TF" | grep -c .) ))|0" "$RT_ROWS"

section "§ASKS-BY-MEMORY: a run asks for the share's whole room at any load and any swap; memory in use holds its files at the admission check alone"
# fails-when: the runner cuts its count by a load, a swap or a free memory it reads for itself (AM1, AM2, AM4); a file of an
# admitted run starts with memory over the share, or none waits its turn with room (AM2); the ceiling raises the count, or
# one that is no number from 1 stops the run (AM3); a tree with no admission check runs several files at once (AM5).
rt_mem() { env -u BIONIC_TEST_JOBS_CEILING "${RT_ENV[@]}" CLAUDE_CODE_SESSION_ID="$SID" "$@"; }   # <env pair>... <command>
rt_width() { (cd "$W" && rt_mem "$@" bash tests/run.sh 2>&1) | sed -n 's/^Wall: .* width \([0-9]*\) .*/\1/p'; }
rt_jobs() { (cd "$W" && rt_mem "$@" bash tests/run.sh --dry-run 2>&1) | sed -n 's/^JOBS=//p'; }
expect_eq "AM1 AC-28.6 a whole run on 8 cores asks for the same count at load 3 and at load 40 (width at 3|at 40)" \
  "5|5" "$(rt_width BIONIC_PROBE_LOAD_1M=3)|$(rt_width BIONIC_PROBE_LOAD_1M=40)"
mkdir -p "$TMPROOT/swapped"; printf '%s\n' '#!/bin/sh' 'case "$*" in *swapusage*) echo "vm.swapusage: total = 1000.00M  used = 950.00M  free = 50.00M" ;; *) exec /usr/sbin/sysctl "$@" ;; esac' > "$TMPROOT/swapped/sysctl"
chmod +x "$TMPROOT/swapped/sysctl"
expect_eq "AM4 …and with swap at 95% and memory free, for the same (width)" "5" "$(rt_width "PATH=$TMPROOT/swapped:$PATH")"
for f in p1 p2 p3; do   # each waits until AM_MEET files have started, so that files let in together are seen together
  rt_tplant "$f" - 'echo "start '"$f"'" >> "$(dirname "$0")/../peak.log"; i=0; until [ "$(grep -c start "$(dirname "$0")/../peak.log")" -ge "${AM_MEET:-1}" ] || [ "$i" -ge 300 ]; do i=$((i + 1)); sleep 0.1; done'
  printf '%s\n' 'echo "end '"$f"'" >> "$(dirname "$0")/../peak.log"' > "$W/end.t"
  awk -v e="$(cat "$W/end.t")" '$0 == "finish" { print e } { print }' "$W/tests/$f.test.sh" > "$W/end.t" && mv "$W/end.t" "$W/tests/$f.test.sh"
done
rt_peak() {  # <env pair>... -> a run whose admission is held at 10% used, then read as given: its width|the most files at once|files ended
  : > "$W/peak.log"
  (cd "$W" && rt_mem bash -c '. payload/scripts/lib/gate.sh; gate_ask_here gate-id whole tests/run.sh >/dev/null 2>&1 || exit 9
    env "$@" BIONIC_GATE_ADMIT="$GATE_ASK_ID" bash tests/run.sh 2>&1; gate_end "$GATE_ASK_ID" 0' _ "$@") | sed -n 's/^Wall: .* width \([0-9]*\) .*/\1/p' | tr '\n' '|'
  awk '$1 == "start" { if (++n > m) m = n } $1 == "end" { n--; e++ } END { print m + 0 "|" e + 0 }' "$W/peak.log"
}
expect_eq "AM2 of an admitted run's files three run at once with room, and one at a time with memory at 99% used, where it asks for the same count and all three still run (width|most at once|ended)" \
  "5|3|3 5|1|3" "$(rt_peak AM_MEET=3) $(rt_peak BIONIC_PROBE_USED_PCT=99 BIONIC_PROBE_FREE_PCT=1)"
rm -f "$W"/tests/p[123].test.sh "$W/peak.log" "$W/timed.log"
expect_eq "AM3 a ceiling is a cap and never a raise, and one that is no number from 1 is none (at 2, 40, 0, x and unset)" "2 5 5 5 5" \
  "$(rt_jobs BIONIC_TEST_JOBS_CEILING=2) $(rt_jobs BIONIC_TEST_JOBS_CEILING=40) $(rt_jobs BIONIC_TEST_JOBS_CEILING=0) $(rt_jobs BIONIC_TEST_JOBS_CEILING=x) $(rt_jobs)"
mv "$W/payload/scripts/lib/gate.sh" "$W/gate.t"
expect_eq "AM5 a tree with no admission check has nothing to hold its files, so they run one at a time (jobs)" "1" "$(rt_jobs)"
mv "$W/gate.t" "$W/payload/scripts/lib/gate.sh"

section "§SETTLED: at a settled head the working checkout's door refuses a run nothing owes; an owed run, a row's tree or a build row open runs"
git -C "$W" checkout -qb wave/01-fixture; RT_L="$(plan_fixture_log "$P")"
rt_log() { printf 'run/v1|ev=%s|head=%s|at=2026-10-04T12:30:0%s\n' "$1" "$(git -C "$W" rev-parse HEAD)" "$2" >> "$RT_L"; seal_fixture "$P" "$RT_L"; }
rt_adm() { (cd "$W" && env "${RT_ENV[@]}" CLAUDE_CODE_SESSION_ID="$SID" bash -c '. payload/scripts/lib/gate.sh; gate_ask_here a "$1" k >/dev/null 2>&1; o="$GATE_ASK_ID"; export BIONIC_GATE_ADMIT="$o"
  if [ -n "${2:-}" ]; then gate_ask_here a work f >/dev/null 2>&1; export BIONIC_GATE_ADMIT="$GATE_ASK_ID"; fi
  bash tests/run.sh --only x.test.sh >/dev/null 2>&1; r=$?; [ "$BIONIC_GATE_ADMIT" = "$o" ] || gate_end "$BIONIC_GATE_ADMIT" "$r" >/dev/null 2>&1
  gate_end "$o" "$r" >/dev/null 2>&1; exit $r' _ "$1" "${2:-}"); printf '%s ' "$?"; }
git -C "$W" worktree add -q -b wt/01-T1 "$TMPROOT/wt" >/dev/null 2>&1
RT_N="$(rt_runs)"
rt_log 'proof|kind=regression|evidence=record/wave-01-fixture/r.log|rc=0' 2; rt_run
expect_eq "S5 proved by a whole run at the head while build row T1 is open: x runs (exit 0)" "0|$((RT_N + 1))" "$RC|$(rt_runs)"
rt_log 'drop|row=T1|why=not owed' 3; rt_run
expect_eq "S6 AC-7.1 proved with no build row open: refused (exit 1), naming how, and x never ran" "1|1|$((RT_N + 1))" "$RC|$(printf '%s\n' "$OUT" | grep -c 'settled (proved, no build row open)')|$(rt_runs)"
expect_contains "S7 AC-17.1 …and the refusal names the follower's whole run as owed, with when the plan's setting has it run" \
  "the follower's whole run (session-poker.sh regression-run prints its state; the whole suite runs alone on a quiet machine:" "$OUT"
expect_eq "S2 …a run under a landing's or a whole run's admission is owed and runs (exit 0); one under a suite's own admission is refused" "0 0 1 " "$(rt_adm landing; rt_adm whole; rt_adm work)"
expect_eq "S2b …and so is a run started by a file of one of those, which carries a request of its own (landing, whole, work)" "0 0 1 " \
  "$(for k in landing whole work; do rt_adm "$k" file; done)"
expect_eq "S3 …a run in a row's own tree runs (exit 0)" "0|ran" "$(cd "$TMPROOT/wt" && env "${RT_ENV[@]}" CLAUDE_CODE_SESSION_ID="$SID" bash tests/run.sh --only x.test.sh >/dev/null 2>&1; printf '%s|%s' "$?" "$(cat ran.log)")"

section "§MARK: a command the suite wall marked as a reviewer's declared run passes the settled head; the word alone does not"
# fails-when: the settled-head check reads no mark; or a typed nonce, another agent's mark or an aged one passes.
rt_refused() { printf '%s\n' "$OUT" | grep -c 'refused — the proof of' || :; }
rt_mark() {  # <agent> -> a mark the wall would write for <agent> in this session, its nonce on stdout
  (cd "$W" && env "${RT_ENV[@]}" CLAUDE_CODE_SESSION_ID="$SID" bash -c '. payload/scripts/lib/gate.sh && gate_mark_put "$1"' _ "$1")
}
rt_marked() {  # <agent> <nonce> -> the door's run of x under that agent and nonce
  OUT="$(cd "$W" && env "${RT_ENV[@]}" CLAUDE_CODE_SESSION_ID="$SID" BIONIC_GATE_AGENT="$1" BIONIC_GATE_MARK="$2" bash tests/run.sh --only x.test.sh 2>&1)"; RC=$?
}
RT_MK="$(rt_mark critic-T28)"; RT_N="$(rt_runs)"
expect_eq "M0 the mark is a 24-hex nonce with its file in the gate's store, naming its agent" "24|agent=critic-T28" \
  "${#RT_MK}|$(grep '^agent=' "$TMPROOT/gate/marks/$RT_MK" 2>/dev/null)"
rt_marked critic-T28 "$RT_MK"
expect_eq "M1 AC-18.1 the reviewer's marked run at the settled head runs (exit 0), and x ran" "0|0|$((RT_N + 1))" "$RC|$(rt_refused)|$(rt_runs)"
rt_marked critic-T28 0123456789abcdef01234567
expect_eq "M2 AC-18.2 a nonce the wall never wrote is refused (exit 1), and x did not run" "1|1|$((RT_N + 1))" "$RC|$(rt_refused)|$(rt_runs)"
rt_marked implementor-T1 "$RT_MK"
expect_eq "M3 AC-18.2 the reviewer's mark carried by another agent is refused (exit 1)" "1|1|$((RT_N + 1))" "$RC|$(rt_refused)|$(rt_runs)"
awk '/^at=/ { $0 = "at=1700000000" } { print }' "$TMPROOT/gate/marks/$RT_MK" > "$TMPROOT/mk.t" && mv "$TMPROOT/mk.t" "$TMPROOT/gate/marks/$RT_MK"
rt_marked critic-T28 "$RT_MK"
expect_eq "M4 a mark older than a day is refused (exit 1)" "1|1|$((RT_N + 1))" "$RC|$(rt_refused)|$(rt_runs)"
RT_MK2="$(rt_mark critic-T28)"
expect_eq "M5 …and the next put sweeps it from the store, leaving the fresh one" "gone|kept" \
  "$([ -e "$TMPROOT/gate/marks/$RT_MK" ] && echo kept || echo gone)|$([ -e "$TMPROOT/gate/marks/$RT_MK2" ] && echo kept || echo gone)"

section "§SCHEDULE: one clause says when the whole suite runs, and the merge's line, the first step's facts, the follower's report, the situation report's sheet and the door's refusal each print it at yes, no and end"
# fails-when: a surface words the schedule, the command or a missing setting of its own, so one setting reads two ways.
rt_set() { awk -v v="$1" '/^regression:/ { next } NR == 1 { print; print "regression: " v; next } { print }' "$P" > "$P.t" && mv "$P.t" "$P" && seal_fixture "$P" "$RT_L"; }
rt_lib() { (cd "$W" && BIONIC_LIB="$W/payload/scripts/lib" bash -c '. "$BIONIC_LIB/loader.sh"; . "$BIONIC_LIB/$1"; shift; "$@"' _ "$@"); }
rt_says() {
  rt_set "$1"
  printf '%s|%s|%s|%s|%s|%s' "$(rt_lib run.sh plan_regression_clause "$1" "$W")" \
    "$(rt_lib line.sh line_quick_words "$P" | sed 's/^on the quick checks alone: //')" \
    "$(bash "$REPO/payload/scripts/reader.sh" "$P" facts step0 | sed -n 's/^whole run: //p')" \
    "$(rt_poke sitrep "$P"; printf '%s\n' "$OUT" | sed -n 's/^tests.versions: .*(regression:, Step 0): \(.*\) · unit: .*/\1/p')" \
    "$(rt_run; printf '%s\n' "$OUT" | sed -n 's/^.*prints its state; \(.*\)), any run in a row.*/\1/p')" \
    "$(rt_lib follow.sh follow_said "$P" "$W" | sed -n 's/^.* no follower: \(.*\) (regression: no, Step 0)$/\1/p')"
}
SC_Y="the whole suite runs alone on a quiet machine: at 7 unproven merges no new task starts until it has run; sooner, when no agent that writes to this run is open and no task can start"; SC_N="no whole suite runs"; SC_E="the whole suite runs alone on a quiet machine once the last build task has merged and no agent that writes to this run is open"
expect_eq "SC1 AC-20.4 AC-33.6 at a number, no and end the function's clause, the merge's line, the facts, the sheet and the door's refusal say the same words, and the follower's report says them at no" \
  "$SC_Y|$SC_Y|$SC_Y|$SC_Y|$SC_Y|;$SC_N|$SC_N|$SC_N|$SC_N|$SC_N|$SC_N;$SC_E|$SC_E|$SC_E|$SC_E|$SC_E|" \
  "$(rt_says 7);$(rt_says no);$(rt_says end)"
printf 'regression-command: bash ci/check.sh\n' > "$W/.bionic/config.yaml"
SC_C='the regression-command `bash ci/check.sh`'
SC_Y="$SC_C runs alone on a quiet machine: at 7 unproven merges no new task starts until it has run; sooner, when no agent that writes to this run is open and no task can start"; SC_N="no ${SC_C#the } runs"; SC_E="$SC_C runs alone on a quiet machine once the last build task has merged and no agent that writes to this run is open"
expect_eq "SC2 AC-21.1 with the project's own command set, the same surfaces name that command at a number, no and end, never the whole suite" \
  "$SC_Y|$SC_Y|$SC_Y|$SC_Y|$SC_Y|;$SC_N|$SC_N|$SC_N|$SC_N|$SC_N|$SC_N;$SC_E|$SC_E|$SC_E|$SC_E|$SC_E|" \
  "$(rt_says 7);$(rt_says no);$(rt_says end)"
rm -f "$W/.bionic/config.yaml"
rt_facts() { awk '/^regression:/ { next } { print }' "$P" > "$P.t" && mv "$P.t" "$P" && seal_fixture "$P" "$RT_L"; [ -z "$1" ] || rt_set "$1"
  bash "$REPO/payload/scripts/reader.sh" "$P" facts step0 | /usr/bin/grep '^regression: '; BIONIC_GATE_DIR="$TMPROOT/gate" bash "$REPO/payload/scripts/reader.sh" "$P" facts step3 | /usr/bin/grep '^regression: '; }
expect_eq "SC3 AC-19.2 the plan's facts at the first step and the plan's: a plan with no line reads ten, not declared; one stating end reads end" \
  "regression: 10 · not declared|regression: 10 · not declared|regression: end · from the plan|regression: end" "$(rt_facts '' | paste -sd'|' -)|$(rt_facts end | paste -sd'|' -)"

section "§HOST: a test file finds no gh, no host token and no network transport for git; its own stand-in wins; local clones and pushes work"
# REACHED marks a call that would leave the machine: a door that lets one through fails the row.
HO="$TMPROOT/ho"; mkdir "$HO"; printf '%s\n' '#!/bin/bash' 'case "${0##*/}$*" in gh*|git*http*://*|git*ssh://*) [ "${GIT_ALLOW_PROTOCOL-}" = file ] || { echo REACHED; exit 1; } ;; esac' "exec $(command -v git) \"\$@\"" > "$HO/git"
chmod +x "$HO/git"; ln -s git "$HO/gh"
cat > "$W/tests/host.test.sh" <<'SUITE'
#!/bin/bash
. "$(dirname "$0")/lib/resolve-roots.sh"; . "$(dirname "$0")/lib/assert.sh"
exec > "$(dirname "$0")/../host.log" 2>&1
case "$(command -v gh)" in "$HO"/*|*/door-bin/*) ;; *) echo UNSAFE; exit 1 ;; esac
printf '%s %s%s%s ' "${GIT_ALLOW_PROTOCOL-u}" "${GH_TOKEN-u}" "${GITHUB_TOKEN-u}" "${GH_ENTERPRISE_TOKEN-u}"
d="$(mktemp -d)"; git init -q "$d/s"; git init -q --bare "$d/b"; git -C "$d/s" commit -qm 1 --allow-empty; mkdir "$d/own"; printf '#!/bin/sh\necho own\n' > "$d/own/gh"; chmod +x "$d/own/gh"
for c in 'gh release create v0' 'gh pr list' 'git ls-remote https://example.invalid/x.git' 'git ls-remote ssh://example.invalid/x.git' \
  "git clone -q $d/s $d/c1" "git clone -q file://$d/s $d/c2" "git -C $d/s push -q $d/b HEAD:refs/heads/m" 'PATH=$d/own:$PATH gh pr list'; do
  o="$(eval "$c" 2>&1)"; r=$?; case "$o" in *tests/run.sh*) w=door ;; *"not allowed"*) w=git ;; *REACHED*) w=REACHED ;; own) w=own ;; *) w=- ;; esac; printf '%s%s ' $r $w
done
exec >/dev/null 2>&1; finish
SUITE
( cd "$W" && git add -A && git commit -qm host ) >/dev/null 2>&1
HO_OUT="$(export PATH="$HO:$PATH" HO GH_TOKEN=x GITHUB_TOKEN=x GH_ENTERPRISE_TOKEN=x; unset GIT_ALLOW_PROTOCOL; rt_fk host; cat "$W/host.log")"
expect_eq "HO1 in order: allow=file and no token; gh release create, gh pr list: the door's refusal (1); git ls-remote by https, by ssh: git's own rule (128); clone by path, by file://, push to a bare repository: work; the file's own gh wins" \
  "file uuu 1door 1door 128git 128git 0- 0- 0- 0own " "$HO_OUT"

section "§CONFIG: a test file finds no CLAUDE_CONFIG_DIR; the runner's own asks still go where it says"
# fails-when: a test file inherits the setting, so a hook under test writes under the person's folder; or a runner process
# that asks the gate loses it, so the runner's own state leaves that folder.
printf '%s\n' '#!/bin/bash' '. "$(dirname "$0")/lib/resolve-roots.sh"; . "$(dirname "$0")/lib/assert.sh"' \
  'printf "%s\n" "${CLAUDE_CONFIG_DIR-unset}" > "$(dirname "$0")/../cf.log"' 'expect_eq "cf runs" 1 1' 'finish' > "$W/tests/cf.test.sh"
( cd "$W" && git add -A && git commit -qm config ) >/dev/null 2>&1
cf_run() {  # <dir> [--serial] — the setting exported as <dir>, no gate store named; prints rc|what the file saw|whether the gate filed there
  mkdir -p "$1/bionic/gate/cost" "$1.home"; printf '80\n' > "$1/bionic/share"; printf '1:0.1:1:1700000000\n' > "$1/bionic/gate/cost/seed"; rm -f "$W/cf.log"
  ( cd "$W" && env "${RT_ENV[@]}" env -u BIONIC_GATE_DIR HOME="$1.home" CLAUDE_CONFIG_DIR="$1" CLAUDE_CODE_SESSION_ID="$SID" \
      bash tests/run.sh ${2:+"$2"} --only cf.test.sh >"$1.out" 2>&1 ); local rc=$?
  printf '%s|%s|%s' "$rc" "$(cat "$W/cf.log" 2>/dev/null)" "$(grep -qs 'key=cf.test.sh' "$1"/bionic/gate/requests/* && echo filed || echo none)"
}
CF="$TMPROOT/cf"; mkdir "$CF"; CF_LIB="$W/payload/scripts/lib/suite.sh"
expect_eq "CF1 the setting exported: a queued file and a --serial one find it unset, and each ask is filed under it (rc|seen|asks)" \
  "0|unset|filed 0|unset|filed" "$(cf_run "$CF/a") $(cf_run "$CF/b" --serial)"
cp "$CF_LIB" "$CF/suite.sh"; sed '/^BIONIC_SUITE_SCRUB=/s/ CLAUDE_CONFIG_DIR / /' "$CF/suite.sh" > "$CF_LIB"
expect_eq "CF2 anchor: the one list of names a suite does not inherit holds the setting, and the mutant's lacks it (list|mutant)" "1|0" \
  "$(grep -c '^BIONIC_SUITE_SCRUB=.* CLAUDE_CONFIG_DIR ' "$CF/suite.sh")|$(grep -c '^BIONIC_SUITE_SCRUB=.* CLAUDE_CONFIG_DIR ' "$CF_LIB")"
expect_eq "CF3 mutant: with the name out of the list, a queued file and a --serial one are handed the setting" \
  "0|$CF/m|filed 0|$CF/n|filed" "$(cf_run "$CF/m") $(cf_run "$CF/n" --serial)"
cp "$CF/suite.sh" "$CF_LIB"

finish
