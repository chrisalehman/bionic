#!/bin/bash
# tests/landing-command.test.sh — the landing's declared command: `landing-command:` in .bionic/config.yaml, run by
# lib/line.sh `_line_command` on both landing paths, in a landing tree at the candidate, through the gate.
# Usage: bash tests/landing-command.test.sh
#
#   §GIVEN        the command is handed the landing's own range: the working head the candidate was built on, and
#                 the candidate.
#   §BOTH-PATHS   a landing by ready and a landing by hand each run the command once, the candidate checked out where
#                 it runs.
#   §REFUSES      a command that exits non-zero returns the row and publishes nothing, naming the command and its code.
#   §OTHER-RUNNER the kept python project, tested by python3 -m unittest: a break no task names is returned.
#   §RECORD       the published line holds command= and the log's path, apart from suites=.
#   §NO-WHOLE-RUN the command asks the gate as a landing, never as a whole run.
#   §FIRST-FAIL   a command is ended at the first line its output matches `landing-fail:`, its group gone and its gate
#                 request ended, and the return names that line.
#   §ONE-COMMAND  the landing runs the setting's command and its log names it; the brief names no command.
#   §MANUAL       the rendered pages say the release check runs the last release's code and the declared command runs
#                 the landing's own, and that the command is ended at its first failure line, as text.
#
# FIXTURE FIDELITY: the model world of tests/lib/landing-world.sh, with the real ready, check and hand landing; only the
# command is planted, a recording script outside every checkout. §OTHER-RUNNER copies the kept tests/walk/py-project and
# runs the real python3 -m unittest. The gate is the world's own store.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/landing-line.prelude.sh"

ll_carrier_env
export PYTHONDONTWRITEBYTECODE=1

# The recording command: one line per run, of what the landing handed it and where it ran.
LC_REC="$WORLD_ROOT/lc-rec.sh"
cat > "$LC_REC" <<'REC'
#!/bin/bash
# <out file> [<exit code>]
printf 'base=%s|head=%s|dir=%s|at=%s|f=%s|args=%s\n' "${BIONIC_LANDING_BASE:-}" "${BIONIC_LANDING_HEAD:-}" "$(pwd -P)" \
  "$(git rev-parse HEAD 2>/dev/null)" "$(cat f.txt 2>/dev/null)" "$*" >> "$1"
exit "${2:-0}"
REC
lc_rec() { printf 'bash %s %s/%s.out %s' "$LC_REC" "$WORLD_ROOT" "$1" "${2:-0}"; }   # <name> [<rc>] -> the command
lc_runs() { cat "$WORLD_ROOT/$1.out" 2>/dev/null; }
lc_n() { if [ -f "$WORLD_ROOT/$1.out" ]; then awk 'END { print NR }' "$WORLD_ROOT/$1.out"; else echo 0; fi; }
lc_world() {  # <command | empty> -> a world declaring the command, its T1 launch line naming no suite
  local r
  r="$(ll_world)" || return 1
  [ -z "$1" ] || printf 'landing-command: %s\n' "$1" >> "$r/.bionic/config.yaml"
  ll_launch "$r" T1 ""
  printf '%s' "$r"
}
lc_change() {  # <world> <row> <content of f.txt> -> the row's tree commits f.txt
  printf '%s\n' "$3" > "$1/.worktrees/$2/f.txt" && git -C "$1/.worktrees/$2" add f.txt && git -C "$1/.worktrees/$2" commit -qm "$2: f.txt"
}
# A hand landing in a process of its own; LL_MUTANT is a sed over the function LL_MUTANT_FN.
LC_HAND="$WORLD_ROOT/hand-driver.sh"
cat > "$LC_HAND" <<'HD'
#!/bin/bash
# <lib dir> <tree> <why>
. "$1/worktree.sh" && . "$1/session.sh" && . "$1/line.sh" || exit 99
if [ -n "${LL_MUTANT:-}" ]; then eval "$(declare -f "$LL_MUTANT_FN" | sed "$LL_MUTANT")"; fi
line_land_by_hand "$2" "$(worktree_root "$2")" "$(session_id)" "$3"
HD
lc_hand() {  # <world> <row> -> LL_OUT, LL_RC
  [ -z "${LL_MUTANT:-}" ] || ll_mutant_bites
  LL_OUT="$( cd "$1" && env -u CLAUDECODE bash "$LC_HAND" "$REPO/payload/scripts/lib" "$1/.worktrees/$2" 'by hand' 2>&1 )"; LL_RC=$?
}
lc_drive() {  # <world> <row> <name> [<tenths>] -> LL_OUT, LL_RC, LC_CUT yes when ended at <tenths>: ready under LL_MUTANT
  ll_drive "$1" "$2" "$WORLD_ROOT/$3.out-drive"; local bg=$!
  LC_CUT=no; ll_wait_file "$WORLD_ROOT/$3.out-drive.rc" "${4:-1200}" || { LC_CUT=yes; ll_kill_bg "$bg" "$1"; }
  LL_OUT="$(cat "$WORLD_ROOT/$3.out-drive" 2>/dev/null)"; LL_RC="$(cat "$WORLD_ROOT/$3.out-drive.rc" 2>/dev/null)"
}

section "§GIVEN: the command is handed the landing's own range: the working head the candidate was built on, and the candidate (AC-2.1)"
# fails-when: the base handed over is the task tree's branch point, which sweeps in the landings made since it.
lc_given() {  # <name> -> a world whose working head is two landings past T1's branch point; LC_BP that point
  local r n
  r="$(lc_world "$(lc_rec "$1")")" || return 1
  LC_BP="$(git -C "$r/.worktrees/T1" rev-parse HEAD^)"
  for n in 1 2; do
    printf 'earlier %s\n' "$n" > "$r/earlier-$n.txt" && git -C "$r" add "earlier-$n.txt" && git -C "$r" commit -qm "an earlier landing $n"
  done
  printf '%s' "$r"
}
RG="$(lc_given given)"; BPG="$(git -C "$RG/.worktrees/T1" merge-base HEAD wave/x)"; HG="$(ll_head "$RG")"
expect_ne "(g0-pre) the working head is past T1's branch point" "$BPG" "$HG"
ll_verb "$RG" T1; KG="$(ll_field "$(ll_ev "$RG" published)" commit)"
expect_nonempty "(g0-pre) T1 was published" "$KG"
expect_eq "(g1) the command ran once, BIONIC_LANDING_BASE the working head, BIONIC_LANDING_HEAD the candidate" \
  "1|$HG|$KG" "$(lc_n given)|$(ll_field "$(lc_runs given)" base)|$(ll_field "$(lc_runs given)" head)"
expect_eq "(g2) …the base the candidate's first parent, not the tree's branch point" "$(git -C "$RG" rev-parse "$KG^1")|no" \
  "$(ll_field "$(lc_runs given)" base)|$([ "$(ll_field "$(lc_runs given)" base)" = "$BPG" ] && echo yes || echo no)"
anchor fn payload/scripts/lib/line.sh 'BIONIC_LANDING_BASE="$cbase"' _line_command_run \
  'BIONIC_LANDING_BASE="$(git -C "$t" merge-base "$cand^1" "$cand^2")"'
RGM="$(lc_given given-m)"; BPGM="$(git -C "$RGM/.worktrees/T1" merge-base HEAD wave/x)"
LL_MUTANT="$ANCHOR_SED" LL_MUTANT_FN=_line_command_run lc_drive "$RGM" T1 given-m
expect_eq "(g1m) MUTANT the base is the branch point: the command is handed that, so (g1) can fail" "$BPGM" \
  "$(ll_field "$(lc_runs given-m)" base)"

section "§BOTH-PATHS: a landing by ready and a landing by hand each run the command once, the candidate where it runs (AC-3.1)"
# fails-when: the hand path's call is removed, or the command runs in a tree not at the candidate.
# The file f.txt differs between the working head and each candidate; the command reads it where it runs. Each path
# lands in a world of its own, so neither row's f.txt conflicts with the other's.
lc_both() {  # <row> -> a world whose head holds f.txt and whose <row> changes it
  local r
  r="$(lc_world "$(lc_rec both)")" || return 1
  printf 'at the head\n' > "$r/f.txt" && git -C "$r" add f.txt && git -C "$r" commit -qm "f.txt at the head" \
    && git -C "$r/.worktrees/$1" merge -q --no-edit wave/x && lc_change "$r" "$1" "$1's f" && printf '%s' "$r"
}
RB="$(lc_both T1)"; RB2="$(lc_both T2)"
ll_verb "$RB" T1; KB1="$(ll_field "$(ll_ev "$RB" published | grep '|row=T1|')" commit)"
expect_nonempty "(b0-pre) T1 was published by ready" "$KB1"
lc_hand "$RB2" T2; KB2="$(ll_field "$(ll_ev "$RB2" published | grep '|row=T2|')" commit)"
expect_nonempty "(b0-pre) T2 was published by hand" "$KB2"
expect_eq "(b1) the command ran twice: once per landing, each in a tree at its candidate, reading the candidate's file" \
  "2|$KB1|T1's f|$KB2|T2's f" \
  "$(lc_runs both | awk -F'|' -v k1="$KB1" -v k2="$KB2" '
       { at = $4; sub(/^at=/, "", at); f = $5; sub(/^f=/, "", f); g[at] = f; n++ }
       END { printf "%d|%s|%s|%s|%s", n, (k1 in g ? k1 : "-"), g[k1], (k2 in g ? k2 : "-"), g[k2] }')"
expect_eq "(b2) …never in the branch's checkout or the row's tree" "0" \
  "$(lc_runs both | awk -F'|' -v r1="dir=$RB" -v r2="dir=$RB2" '$3 == r1 || $3 == r2 || index($3, r1 "/.worktrees/") == 1 || index($3, r2 "/.worktrees/") == 1 { n++ } END { print n + 0 }')"
anchor fn payload/scripts/lib/line.sh '_line_command "$plan" "$root" "$row" "$lt" "$base" "$c"' _line_hand ':'
RBM="$(lc_world "$(lc_rec both-m)")"; lc_change "$RBM" T2 "T2's f"
LL_MUTANT="$ANCHOR_SED" LL_MUTANT_FN=_line_hand lc_hand "$RBM" T2
expect_eq "(b1m) MUTANT the hand path's call removed: T2 lands and the command never ran, so (b1) can fail" "0|0" \
  "$LL_RC|$(lc_n both-m)"

section "§REFUSES: a command that exits non-zero returns the row and publishes nothing (AC-3.2)"
# fails-when: the line publishes after a non-zero exit, or the return does not name the command and its code.
RR="$(lc_world "$(lc_rec refuses 3)")"; HR="$(ll_head "$RR")"; lc_change "$RR" T1 "T1's f"
ll_verb "$RR" T1
RRL="$(ll_field "$(ll_ev "$RR" returned | tail -1)" log)"
expect_eq "(rf1) the command ran once and the working head did not move; nothing published" "1|$HR|0" \
  "$(lc_n refuses)|$(ll_head "$RR")|$(ll_ev "$RR" published | grep -c . || :)"
expect_eq "(rf2) the row is returned for the command, the tick's RETURNED line naming why and the command's log" \
  "1|command|yes" \
  "$LL_RC|$(ll_field "$(ll_ev "$RR" returned | tail -1)" why)|$(case "$RRL" in ("$RR"/.bionic/docs/record/wave-x/line/T1-command-*.log) [ -f "$RRL" ] && echo yes ;; esac)"
expect_contains "(rf3) …the returned line names the command and exit 3" "COMMAND T1 exit 3 — $(lc_rec refuses 3)" "$LL_OUT"
expect_eq "(rf4) …and its log holds the command's words and rc=3" "yes|rc=3" \
  "$(/usr/bin/grep -qF "command: $(lc_rec refuses 3)" "$RRL" 2>/dev/null && echo yes)|$(tail -1 "$RRL" 2>/dev/null)"
RRH="$(lc_world "$(lc_rec refuses-h 3)")"; HRH="$(ll_head "$RRH")"
lc_hand "$RRH" T2
expect_eq "(rf5) by hand: refused, the head unmoved, the return the command's" "2|$HRH|command" \
  "$LL_RC|$(ll_head "$RRH")|$(ll_field "$(ll_ev "$RRH" returned | tail -1)" why)"
expect_contains "(rf5) …naming the command and exit 3" "exit 3 — $(lc_rec refuses-h 3)" "$LL_OUT"
anchor fn payload/scripts/lib/line.sh '[ "$rc" -ne 0 ] || [ -n "$f" ] || return 0' _line_command 'return 0'
RRM="$(lc_world "$(lc_rec refuses-m 3)")"; lc_change "$RRM" T1 "T1's f"
LL_MUTANT="$ANCHOR_SED" LL_MUTANT_FN=_line_command lc_drive "$RRM" T1 refuses-m
expect_eq "(rf1m) MUTANT the exit is not read: the command fails and T1 publishes, so (rf1) can fail" "1|1" \
  "$(lc_n refuses-m)|$(ll_ev "$RRM" published | grep -c . || :)"

section "§OTHER-RUNNER: the kept python project, tested by python3 -m unittest, returns a break no task names (AC-3.3)"
# fails-when: the command runs in the main checkout, where the break is absent.
PY="$REPO/tests/walk/py-project"
lc_py() {  # -> a world holding the python project at its head, T1 on it breaking add() alone
  local r t
  r="$(lc_world 'python3 -m unittest')" || return 1; t="$r/.worktrees/T1"
  cp "$PY/calc.py" "$PY/test_calc.py" "$r/" && git -C "$r" add calc.py test_calc.py && git -C "$r" commit -qm "the python project" \
    && git -C "$t" merge -q --no-edit wave/x || return 1
  sed 's/return a + b/return a - b/' "$t/calc.py" > "$t/calc.py.new" && mv "$t/calc.py.new" "$t/calc.py" \
    && git -C "$t" commit -qam "T1: add() changed" && printf '%s' "$r"
}
expect_eq "(o0-pre) the kept project's own tests pass where it is kept" "0" \
  "$(cd "$PY" && python3 -m unittest >/dev/null 2>&1; echo $?)"
expect_eq "(o0-pre) …it holds no shell suite" "0" "$(find "$PY" -name '*.test.sh' | grep -c . || :)"
RO="$(lc_py)"; HO="$(ll_head "$RO")"
expect_nonempty "(o0-pre) the python world was made" "$RO"
ll_verb "$RO" T1
ROL="$(ll_field "$(ll_ev "$RO" returned | tail -1)" log)"
expect_eq "(o1) T1's candidate is built and names no suite, yet it is returned for the command; nothing published" \
  "T1||command|$HO|0" \
  "$(ll_field "$(ll_ev "$RO" candidate | tail -1)" row)|$(ll_field "$(ll_ev "$RO" candidate | tail -1)" suites)|$(ll_field "$(ll_ev "$RO" returned | tail -1)" why)|$(ll_head "$RO")|$(ll_ev "$RO" published | grep -c . || :)"
expect_contains "(o2) …its log holds unittest's failure" "FAIL: test_" "$(cat "$ROL" 2>/dev/null)"
anchor fn payload/scripts/lib/line.sh '_bionic_suite_env "$id" "$t"' _line_command_run '_bionic_suite_env "$id" "$root"'
ROM="$(lc_py)"
LL_MUTANT="$ANCHOR_SED" LL_MUTANT_FN=_line_command_run lc_drive "$ROM" T1 other-m
expect_eq "(o1m) MUTANT the command runs in the main checkout, where add() is whole: T1 lands, so (o1) can fail" "1" \
  "$(ll_ev "$ROM" published | grep -c . || :)"

section "§RECORD: the published line holds command= and its log, apart from suites= (AC-3.4)"
# fails-when: the result is written into suites=, or not written.
RC="$(lc_world "$(lc_rec record)")"
ll_verb "$RC" T1; PC="$(ll_ev "$RC" published)"
expect_nonempty "(rc0-pre) T1 was published" "$PC"
expect_eq "(rc1) the published line holds command=0, a log path that exists, and suites= names no command" \
  "0|yes|none" \
  "$(ll_field "$PC" command)|$([ -f "$(ll_field "$PC" command-log)" ] && echo yes || echo no)|$(ll_field "$PC" suites)"
expect_eq "(rc2) …the log is the command's: its words and rc=0" "yes|rc=0" \
  "$(/usr/bin/grep -qF "command: $(lc_rec record)" "$(ll_field "$PC" command-log)" 2>/dev/null && echo yes)|$(tail -1 "$(ll_field "$PC" command-log)" 2>/dev/null)"
expect_contains "(rc3) the landed line says the command ran, and not that the quick checks alone did" \
  "on the landing command — owed:" "$LL_OUT"
expect_absent "(rc3) …not the quick-checks words" "$(line_quick_words)" "$LL_OUT"
RCN="$(lc_world "")"; ll_verb "$RCN" T1; PCN="$(ll_ev "$RCN" published)"
expect_eq "(rc4) with no setting the published line holds no command= and the landed line says the quick checks alone ran" \
  "none||yes" \
  "$(ll_field "$PCN" suites)|$(ll_field "$PCN" command)|$(case "$LL_OUT" in (*" $(line_quick_words) — owed:"*) echo yes ;; esac)"
anchor fn payload/scripts/lib/line.sh '${LINE_COMMAND_RC:+"command=${LINE_COMMAND_RC}"}' line_publish ''
RCM="$(lc_world "$(lc_rec record-m)")"
LL_MUTANT="$ANCHOR_SED" LL_MUTANT_FN=line_publish lc_drive "$RCM" T1 record-m
expect_eq "(rc1m) MUTANT command= unwritten: T1 lands, its line holds no command=, so (rc1) can fail" "1|" \
  "$(ll_ev "$RCM" published | grep -c . || :)|$(ll_field "$(ll_ev "$RCM" published)" command)"

section "§NO-WHOLE-RUN: over a landing with a declared command the gate takes no whole-run request (AC-3.5)"
# fails-when: the command asks the gate as a whole run.
lc_reqs() { /usr/bin/grep -lx "kind=$1" "$BIONIC_GATE_DIR"/requests/[0-9]* 2>/dev/null | grep -c . || :; }   # <kind> -> how many
lc_keyed() { /usr/bin/grep -lxF "key=$1" "$BIONIC_GATE_DIR"/requests/[0-9]* 2>/dev/null | xargs /usr/bin/grep -hx 'kind=.*' 2>/dev/null; }
RW="$(lc_world "$(lc_rec whole)")"; WW0="$(lc_reqs whole)"
ll_verb "$RW" T1
expect_eq "(w1) the command ran, its one request a landing's, keyed by the command; no whole request is new" \
  "1|kind=landing|$WW0" "$(lc_n whole)|$(lc_keyed "$(line_cmd_key "$(lc_rec whole)")")|$(lc_reqs whole)"
anchor fn payload/scripts/lib/line.sh 'gate_ask_here line-id landing "$(line_cmd_key "$cmd")"' _line_command \
  'gate_ask_here line-id whole "$(line_cmd_key "$cmd")"'
RWM="$(lc_world "$(lc_rec whole-m)")"; WWM0="$(lc_reqs whole)"
LL_MUTANT="$ANCHOR_SED" LL_MUTANT_FN=_line_command lc_drive "$RWM" T1 whole-m
expect_eq "(w1m) MUTANT the command asks as a whole run: a whole request is made, so (w1) can fail" "$((WWM0 + 1))" "$(lc_reqs whole)"

section "§ONE-COMMAND: the landing runs the setting's command and its log names it; the brief names no command"
# fails-when: the landing runs another command than the setting's, its log names none, or the brief carries a command.
RN="$(lc_world "$(lc_rec one)")"
( cd "$RN" && env -u CLAUDECODE CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$BIONIC_HOOKS_DIR/session-poker.sh" brief T1 w-T1 >/dev/null 2>&1 )
BN="$(cat "$RN/.bionic/docs/record/wave-x/briefs/w-T1.md" 2>/dev/null)"
expect_eq "(on1) with the setting naming a command, the brief renders and holds no Re-executes line" "1|0" \
  "$(printf '%s\n' "$BN" | grep -c '^Row: T1$')|$(printf '%s\n' "$BN" | grep -c '^Re-executes:')"
ll_verb "$RN" T1
expect_eq "(on2) …the command the landing ran is that command, and its log names it" "$(lc_rec one)|yes" \
  "bash $LC_REC $(ll_field "$(lc_runs one)" args)|$(/usr/bin/grep -qxF "command: $(lc_rec one)" "$(ll_field "$(ll_ev "$RN" published)" command-log)" 2>/dev/null && echo yes)"

section "§FIRST-FAIL: a command is ended at its first failure line, gives back its place and names that line (AC-24.1, AC-24.2)"
# fails-when: the command runs on past its first failure line, its group outlives the landing, its gate request stays
# open, or the return names only the exit code.
# The planted command starts a long sleep in its own process group, writes both pids and its start, prints a failure
# line, and waits; left alone it exits 1 after the sleep.
LC_FAIL="$WORLD_ROOT/lc-fail.sh"
cat > "$LC_FAIL" <<'FL'
#!/bin/bash
# <pid file> <seconds>
sleep "$2" & printf '%s %s %s\n' "$$" "$!" "$(date +%s)" > "$1"
printf 'ok: (x0) before\nFAIL: (x1) planted\n'
wait
exit 1
FL
lc_fail() { printf 'bash %s %s/%s.pid %s' "$LC_FAIL" "$WORLD_ROOT" "$1" "$2"; }   # <name> <seconds> -> the command
lc_pid() { awk -v n="$2" '{ print $n }' "$WORLD_ROOT/$1.pid" 2>/dev/null; }    # <name> <1 its pid | 2 the sleep's | 3 its start>
lc_ended() {  # <command> -> the ended= of its gate request
  /usr/bin/grep -lxF "key=$(line_cmd_key "$1")" "$BIONIC_GATE_DIR"/requests/[0-9]* 2>/dev/null | xargs sed -n 's/^ended=//p' 2>/dev/null
}
lc_gone() { if kill -0 "$1" 2>/dev/null; then echo live; else echo gone; fi; }
RF="$(lc_world "$(lc_fail first 600)")"; HF="$(ll_head "$RF")"; lc_change "$RF" T1 "T1's f"
lc_drive "$RF" T1 first 300; TF="$(date +%s)"
RFE="$(ll_ev "$RF" returned | tail -1)"
expect_eq "(ff0-pre) the command started: its pid, its sleep's pid and its start are written" "yes" \
  "$([ -n "$(lc_pid first 1)" ] && [ -n "$(lc_pid first 2)" ] && [ -n "$(lc_pid first 3)" ] && echo yes)"
expect_eq "(ff1) the row is returned for the command within 10 seconds of its start, the head unmoved, nothing published" \
  "command|yes|$HF|0" \
  "$(ll_field "$RFE" why)|$([ "$((TF - $(lc_pid first 3)))" -le 10 ] && echo yes)|$(ll_head "$RF")|$(ll_ev "$RF" published | grep -c . || :)"
expect_eq "(ff2) …the command and the sleep it started are gone, though the test's own bound did not end them" "gone|gone|no" \
  "$(lc_gone "$(lc_pid first 1)")|$(lc_gone "$(lc_pid first 2)")|$LC_CUT"
expect_eq "(ff3) …its gate request is one and reads ended" "1|yes" \
  "$(/usr/bin/grep -lxF "key=$(line_cmd_key "$(lc_fail first 600)")" "$BIONIC_GATE_DIR"/requests/[0-9]* 2>/dev/null | grep -c . || :)|$([ -n "$(lc_ended "$(lc_fail first 600)")" ] && echo yes)"
expect_contains "(ff4) the returned line names the failure line where the command was stopped" \
  "COMMAND T1 stopped at its first failure: FAIL: (x1) planted — $(lc_fail first 600); its log " "$LL_OUT"
expect_contains "(ff5) …and the returned event's detail names it" "stopped at its first failure: FAIL: (x1) planted" \
  "$(ll_field "$RFE" detail)"
expect_eq "(ff6) …the log holds the line, the stop and the code last" "yes|yes|rc=143" \
  "$(/usr/bin/grep -qxF 'FAIL: (x1) planted' "$(ll_field "$RFE" log)" 2>/dev/null && echo yes)|$(/usr/bin/grep -qxF 'stopped at its first failure: FAIL: (x1) planted' "$(ll_field "$RFE" log)" 2>/dev/null && echo yes)|$(tail -1 "$(ll_field "$RFE" log)" 2>/dev/null)"
anchor fn payload/scripts/lib/line.sh '_line_command_watch "$pid" "$log" "$from" "$pat"' _line_command 'false'
LL_MUTANT="$ANCHOR_SED" LL_MUTANT_FN=_line_command lc_drive "$(lc_world "$(lc_fail first-m 12)")" T1 first-m; TFM="$(date +%s)"
expect_eq "(ff1m) MUTANT no watch: the command runs out its 12-second sleep before the row returns, so (ff1) can fail" \
  "yes|yes" "$([ "$((TFM - $(lc_pid first-m 3)))" -ge 12 ] && echo yes)|$(case "$LL_OUT" in (*"COMMAND T1 exit 1 at its first failure: FAIL: (x1) planted"*) echo yes ;; esac)"
anchor fn payload/scripts/lib/line.sh '[ -z "$f" ] || w="${w} at its first failure: ${f}"' _line_command ':'
LL_MUTANT="$ANCHOR_SED" LL_MUTANT_FN=_line_command lc_drive "$(lc_world "$(lc_fail first-w 600)")" T1 first-w
expect_eq "(ff4m) MUTANT the return names no line: it says the command was stopped and nothing more, so (ff4) can fail" \
  "yes|no" "$(case "$LL_OUT" in (*"COMMAND T1 stopped — "*) echo yes ;; esac)|$(case "$LL_OUT" in (*"(x1) planted"*) echo yes ;; (*) echo no ;; esac)"
# The setting names the failure line: a project's own grammar is read, and bionic's is not then.
LC_TAP="$WORLD_ROOT/lc-tap.sh"
printf '#!/bin/bash\nprintf "FAIL: (x9) not ours\\nnot ok 3 - planted\\n"\nexit 2\n' > "$LC_TAP"
RT="$(lc_world "bash $LC_TAP")"; printf 'landing-fail: ^not ok\n' >> "$RT/.bionic/config.yaml"; lc_change "$RT" T1 "T1's f"
ll_verb "$RT" T1; RTE="$(ll_ev "$RT" returned | tail -1)"
expect_eq "(ff7) with landing-fail: set, the row is returned naming the project's failure line" "command|yes|yes" \
  "$(ll_field "$RTE" why)|$(case "$LL_OUT" in (*"at its first failure: not ok 3 - planted — bash $LC_TAP"*) echo yes ;; esac)|$(case "$(ll_field "$RTE" detail)" in (*"not ok 3 - planted"*) echo yes ;; esac)"
expect_eq "(ff8) …and not the line of bionic's grammar it also printed" "no" "$(case "$LL_OUT" in (*"(x9)"*) echo yes ;; (*) echo no ;; esac)"

section "§MANUAL: the manual's pages say what runs (AC-5.1)"
# fails-when: a page says the release check runs the target checkout's or the landing's code, or loses the sentence that
# says the declared command runs the landing's own code.
# A clause is the text between a full stop or a semicolon and the next blank, so a table row reads as its clauses.
lc_clauses() { tr '\n' ' ' < "$1" | sed 's/\([.;]\) /\1\
/g'; }   # <page> -> one clause a line
lc_cnt() { grep -c -- "$1" || :; }   # <regex> on stdin -> how many lines match
for pg in operational-rules dispatch; do
  PG="$REPO/skills/canonical-sdlc/$pg.md"
  CL="$(lc_clauses "$PG")"
  expect_eq "($pg-1) the extractor reads the page: clauses name the declared check" "yes" \
    "$([ "$(printf '%s\n' "$CL" | lc_cnt 'release-check')" -ge 1 ] && echo yes)"
  expect_eq "($pg-2) no clause says the check runs in the target checkout" "0" \
    "$(printf '%s\n' "$CL" | lc_cnt 'target checkout')"
  expect_eq "($pg-3) no clause names the release check beside the merged commit, the candidate or the landing's code" "0" \
    "$(printf '%s\n' "$CL" | grep -- 'release-check' | lc_cnt "merged\\|candidate\\|landing's")"
  expect_eq "($pg-4) one clause says the release check runs the code of the last release" "1" \
    "$(printf '%s\n' "$CL" | grep -- 'release-check' | lc_cnt 'runs the code of the last release')"
  expect_eq "($pg-5) one clause says the declared command runs the landing's own code" "1" \
    "$(printf '%s\n' "$CL" | grep -- 'landing-command:' | lc_cnt "runs the landing's own code")"
  expect_eq "($pg-6) one clause says the command ends at its first output line matching landing-fail:" "1" \
    "$(printf '%s\n' "$CL" | grep -- 'landing-fail:' | lc_cnt 'first output line matching')"
done
expect_eq "(m1) the rendered pages are what their templates and blocks render" "0" \
  "$(cd "$REPO" && bash agents-src/render.sh --check >/dev/null 2>&1; echo $?)"

finish
