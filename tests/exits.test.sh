#!/bin/bash
# tests/exits.test.sh — an ordinary answer exits 0, and every caller that needs the answer still gets it.
#
# §CALLERS. A command the gate did not admit ran nothing and exits 0; a caller that needs to know names a file in
# BIONIC_NOT_ADMITTED and the command appends a line to it. §ORDINARY. lib/refuse.sh `refuse_ordinary` lists the
# answers that exit 0, each printing what it printed before.
#
# THE WORLD. A scratch git project with this tree's door, framework, libraries and the shim, and three stub suites:
# x green, f2 red, f1 whose output holds the shell's own refusal of a process, which the door counts as not run. The
# poker is a stub; O8 drives the real close. Each "not run" reading sits beside a green
# control read by the same extractor.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
. "$(dirname "$0")/lib/bound-marker.sh"

REPO="$BIONIC_SCRIPTS_DIR"

TMPROOT="$(mktemp -d "${TMPDIR:-/tmp}/exits-test.XXXXXX")"
TMPROOT="$(cd "$TMPROOT" && pwd -P)"
trap 'rm -rf "$TMPROOT"' EXIT

export BIONIC_PLUGINS_DIR="$TMPROOT/no-plugins"
mkdir -p "$BIONIC_PLUGINS_DIR" "$TMPROOT/config/bionic" "$TMPROOT/gate/cost"
printf '80\n' > "$TMPROOT/config/bionic/share"
printf '1:0.1:1:1700000000\n' > "$TMPROOT/gate/cost/seed"
EX_ENV=(-u BIONIC_GATE_ADMIT -u BIONIC_GATE_AGENT -u BIONIC_GATE_LANDING -u BIONIC_NOT_ADMITTED -u CLAUDE_CODE_SESSION_ID
  "CLAUDE_CONFIG_DIR=$TMPROOT/config" "BIONIC_GATE_DIR=$TMPROOT/gate" BIONIC_GATE_POLL=0.1 BIONIC_RUN_POLL=0.2
  "BIONIC_PRESSURE_RING=$TMPROOT/pressure.ring" BIONIC_PROBE_USED_PCT=10 BIONIC_PROBE_BUSY_CORES=0
  BIONIC_PROBE_BUSY_CORES_5M=0 BIONIC_PROBE_CORES=8 BIONIC_PROBE_TOTAL_MB=8192 BIONIC_PROBE_FREE_PCT=44
  BIONIC_PROBE_SWAP_PCT=0 BIONIC_PROBE_LOAD_1M=0.1 BIONIC_PROBE_FREE_MB=8192)

W="$TMPROOT/world"
mkdir -p "$W/tests/lib" "$W/payload/scripts/lib" "$W/.bionic/tmp"
cp "$REPO/tests/run.sh" "$W/tests/run.sh"
cp "$REPO/tests/lib/resolve-roots.sh" "$REPO/tests/lib/assert.sh" "$W/tests/lib/"
cp "$REPO"/payload/scripts/lib/*.sh "$W/payload/scripts/lib/"
cp "$REPO/payload/scripts/booked.sh" "$W/payload/scripts/booked.sh"
printf '#!/bin/bash\n. "$(dirname "$0")/lib/resolve-roots.sh"; . "$(dirname "$0")/lib/assert.sh"\nexpect_eq "x runs" 1 1\nfinish\n' > "$W/tests/x.test.sh"
RF='fork: Resource temporarily unavailable'
printf '#!/bin/bash\n. "$(dirname "$0")/lib/resolve-roots.sh"; . "$(dirname "$0")/lib/assert.sh"\necho "tests/f1.test.sh: %s" >&2\nexit 1\nfinish\n' "$RF" > "$W/tests/f1.test.sh"
printf '#!/bin/bash\n. "$(dirname "$0")/lib/resolve-roots.sh"; . "$(dirname "$0")/lib/assert.sh"\necho "FAIL: red" >&2\nexit 1\nfinish\n' > "$W/tests/f2.test.sh"
( cd "$W" && git init -q . \
  && printf '.bionic/\n' > .gitignore && git add -A && git commit -qm world ) >/dev/null 2>&1
WH="$(git -C "$W" rev-parse HEAD)"
STAMPS="$(git -C "$W" rev-parse --absolute-git-dir)/bionic-stamps"

ex_booked() {  # <shim options...> -- <command> -> OUT (stdout and stderr), RC: the shim in the world
  OUT="$(cd "$W" && env "${EX_ENV[@]}" bash payload/scripts/booked.sh "$@" 2>&1)"; RC=$?
}
ex_stamp() {  # -> the rc= and suites= of the world's last stamp, as <rc>:<suites>
  tail -n 1 "$STAMPS" 2>/dev/null | tr '|' '\n' | awk -F= '$1 == "rc" { r = $2 } $1 == "suites" { s = $2 } END { print r ":" s }'
}
ex_records() {  # <suite key> -> the proof reader's R lines for the key at the world's head, as their verdicts
  bash -c '. "$1/roots.sh" && . "$1/proof.sh" && _proof_records "$2"' _ "$REPO/payload/scripts/lib" "$W" 2>/dev/null \
    | awk -F'\t' -v h="$WH" -v k="$1" '$1 == "R" && $3 == h && $4 == k { printf "%s%s", (n++ ? "," : ""), $5 } END { print "" }'
}

section "§CALLERS: a run the gate did not admit exits 0, and every caller that needs the answer reads it, never the exit"
# fails-when: the shim stamps an unadmitted run with the door's 0, so it reads green; the detached run's records lose
# the 75; the tick's line records an unadmitted run as a run; the poker's reader takes the door's 0 for a run.

ex_booked --suites x.test.sh --runner -- "bash tests/run.sh --only x.test.sh"
expect_eq "C0 control: a green suite through the shim exits 0, stamped rc=0 with its suite" "0|0:x.test.sh" "$RC|$(ex_stamp)"
expect_eq "C0b …and the proof reader reads it green at the head" "green" "$(ex_records x.test.sh)"

ex_booked --suites f1.test.sh --runner -- "bash tests/run.sh --only f1.test.sh"
expect_eq "C1 a suite the door did not run, through the shim: exit 0, the door's REFUSED line shown" "0|REFUSED" \
  "$RC|$(printf '%s\n' "$OUT" | awk '$1 == "f1.test.sh" { print $3; exit }')"
[ "$RC" = 0 ] || printf '%s\n' "$OUT" | sed 's/^/      the shim said: /'
expect_eq "C1b …stamped as not run, rc=75, with its suite" "75:f1.test.sh" "$(ex_stamp)"
expect_eq "C1c …and the proof reader reads no run of it at the head, beside x's green (C0b)" "" "$(ex_records f1.test.sh)"

ex_booked --expect red --suites f1.test.sh --runner -- "bash tests/run.sh --only f1.test.sh"
expect_eq "C2 declared meant to fail and not run: exit 0, the REFUSED line shown, stamped rc=75" "0|REFUSED|75:f1.test.sh" \
  "$RC|$(printf '%s\n' "$OUT" | awk '$1 == "f1.test.sh" { print $3; exit }')|$(ex_stamp)"
expect_eq "C2b …never said to have failed as declared" "0" "$(printf '%s\n' "$OUT" | grep -c 'failed as declared' || true)"
ex_booked --expect red --suites f2.test.sh -- "exit 1"
expect_eq "C2c control: a declared run that failed is said to have failed as declared, in the same output" "0|1" \
  "$RC|$(printf '%s\n' "$OUT" | grep -c 'failed as declared' || true)"

ex_booked --detach --agent ex --suites f1.test.sh --runner -- "bash tests/run.sh --only f1.test.sh"
EX_LOG="$(printf '%s\n' "$OUT" | sed -n 's/^booked: started .* log=\([^ ]*\) .*/\1/p' | head -n 1)"
expect_nonempty "C3-pre the detached run started and named its log" "$EX_LOG"
expect_eq "C3 detached, the caller exits 0; the run's end and its log's last line keep 75" "0|75|rc=75" \
  "$RC|$(cat "${EX_LOG:-$TMPROOT/none}.rc" 2>/dev/null)|$(tail -n 1 "${EX_LOG:-$TMPROOT/none}" 2>/dev/null)"
ex_booked --detach --agent ex --suites x.test.sh --runner -- "bash tests/run.sh --only x.test.sh"
EX_LOG="$(printf '%s\n' "$OUT" | sed -n 's/^booked: started .* log=\([^ ]*\) .*/\1/p' | head -n 1)"
expect_eq "C3b control: detached and green, the caller exits 0 and the run's end is 0" "0|0" \
  "$RC|$(cat "${EX_LOG:-$TMPROOT/none}.rc" 2>/dev/null)"

ex_note_rc() {  # <suite> -> the reader's code for the door's run of it, given the reader's own note
  ( cd "$W" && env "${EX_ENV[@]}" bash -c '. "$1/hooks/poker/proof.sh" && n="$(poker_note_make)" || exit 9
    BIONIC_NOT_ADMITTED="$n" bash tests/run.sh --only "$2" >/dev/null 2>&1
    poker_note_said "$n" "$?"' _ "$REPO" "$1" ) 2>/dev/null
}
expect_eq "C7 the poker's reader: the door that ran nothing is read 75 (it exits 0) · a red run 1 · a green run 0" "75 1 0" \
  "$(ex_note_rc f1.test.sh) $(ex_note_rc f2.test.sh) $(ex_note_rc x.test.sh)"

section "§ORDINARY: each answer the list holds exits 0 and prints what it printed before; the code it keeps stays in its words"
# fails-when: the checked advance or the judge exits non-zero on would refuse, or the judge's closing line loses the
# step's code; the list maps a code it does not hold to 0.
ex_list() {  # <expression over the list's fields> -> what it prints, the library this tree's own
  bash -c '. "$1/refuse.sh" >/dev/null 2>&1 || exit 9; refuse_ordinary | awk -F"|" "$2"' _ "$REPO/payload/scripts/lib" "$1" 2>/dev/null
}
ex_ordexit() {  # <key> <code>... -> the list's exit for each, space-joined
  bash -c '. "$1/refuse.sh" >/dev/null 2>&1 || exit 9; k="$2"; shift 2; for c in "$@"; do printf "%s " "$(refuse_ordinary_exit "$k" "$c")"; done' \
    _ "$REPO/payload/scripts/lib" "$@" 2>/dev/null
}
expect_eq "O0 the list holds the checked advance's answer and the judge's, each with the code it keeps and its words" \
  "check:1:would refuse judge:1:would refuse" "$(ex_list '$1 == "check" || $1 == "judge" { printf "%s%s:%s:%s", (n++ ? " " : ""), $1, $3, $4 }')"
expect_eq "O0b …every row of it five fields with a code, and the list not empty" "yes|0" \
  "$([ "$(ex_list 'END { print NR }')" -gt 0 ] && echo yes)|$(ex_list 'NF != 5 || $3 !~ /^[0-9]+$/ { n++ } END { print n + 0 }')"
expect_eq "O0c the list's exit: the check's 1 and the judge's 1 are 0, the landing's 75 is 0; a 2, a landing's 1 (RED) and a 0 stay" \
  "0 2 0 |0 2 |0 1 " "$(ex_ordexit check 1 2 0)|$(ex_ordexit judge 1 2)|$(ex_ordexit ready 75 1)"

EX_SID=0e1d2c3b-4a59-4687-9a6b-5c4d3e2f1a0b
O="$TMPROOT/ordinary"; mkdir -p "$O/.bionic/tmp" "$TMPROOT/ohome" "$TMPROOT/ocfg"
( cd "$O" && git init -q . \
  && printf '.bionic/\n' > .gitignore && git add -A && git commit -qm base && git branch -M main ) >/dev/null 2>&1
: > "$O/.bionic/tmp/engaged-$EX_SID.state"
OP="$(plan_fixture --current 7 "$O/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave)"
bound_marker "$O" "$EX_SID" "$OP" >/dev/null 2>&1
ex_poke() {  # <verb args...> -> OUT (both streams), RC: this tree's poker in the run's root, as the bound session
  OUT="$(cd "$O" && env "${EX_ENV[@]}" HOME="$TMPROOT/ohome" CLAUDE_CONFIG_DIR="$TMPROOT/ocfg" CLAUDE_PROJECT_DIR= \
    CLAUDE_CODE_SESSION_ID="$EX_SID" bash "$REPO/hooks/session-poker.sh" "$@" 2>&1)"; RC=$?
}
ex_poke current 7 --check
expect_eq "O1 control: the check of the step the run stands at would advance (exit 0), saying so first" \
  "0|poker: current 7 --check: would advance" "$RC|$(printf '%s\n' "$OUT" | head -n 1)"
ex_poke current 8 --check; EX_CK="$OUT"
expect_eq "O2 the check that would refuse exits 0, its first line the verdict it printed before" \
  "0|poker: current 8 --check: would refuse" "$RC|$(printf '%s\n' "$EX_CK" | head -n 1)"
[ "$RC" = 0 ] || printf '%s\n' "$EX_CK" | sed 's/^/      the check said: /'
ex_poke current 8
expect_eq "O2b …the advance itself still refuses (exit 1), in the words the check printed under its verdict" \
  "1|$OUT" "$RC|$(printf '%s\n' "$EX_CK" | tail -n +2)"
expect_contains "O2c …which name what refuses it: the working branch names no commit" "names no commit here" "$OUT"
ex_poke judge 7 8
expect_eq "O3 the judge asked for a step that would advance and one that would refuse exits 0, each block closed with its code" \
  "0|poker: judged 7 exit 0|poker: judged 8 exit 1" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep '^poker: judged ' | paste -sd'|' -)"
expect_contains "O3b …the step that would refuse said so as the check does" "poker: current 8 --check: would refuse" "$OUT"

expect_eq "O4 the list holds the tick's, the release approval's and the close's answers" \
  "tick:1:decision=NOTIFY release-approval:1:RELEASE-EARLY — close-out:2:the tail runs once the merge is seen" \
  "$(ex_list '$1 ~ /^(tick|release-approval|close-out)$/ { printf "%s%s:%s:%s", (n++ ? " " : ""), $1, $3, $4 }')"
expect_eq "O4b …each code exits 0, a refusal's beside it stays" "0 2 |0 2 |0 1 " \
  "$(ex_ordexit tick 1 2)|$(ex_ordexit release-approval 1 2)|$(ex_ordexit close-out 2 1)"
EX_TK="$( POKER="$REPO/hooks/session-poker.sh"; . "$(dirname "$0")/lib/roster-row.sh" || exit 9
  . "$(dirname "$0")/session-poker.prelude.sh" || exit 9
  r="$(make_repo ex-notify)" && new_roster "$r" || exit 9
  add_row "$r" name=late deliverable="$r/none.md" duration="1 minute" launched_at="$(iso_ago 120)"; poke "$r" tick
  printf '%s\n%s\n' "$RC" "$OUT" )"
expect_eq "O5 the tick that notifies exits 0, its decision line as before" "0|decision=NOTIFY|rows=late" \
  "$(printf '%s\n' "$EX_TK" | head -n 1)|$(printf '%s\n' "$EX_TK" | tail -n 1 | tr '|' '\n' | /usr/bin/grep -e '^decision=' -e '^rows=' | paste -sd'|' -)"
expect_contains "O5b …and says why above it, as before" "poker: NOTIFY — past declared duration: late" "$EX_TK"
ex_poke release-approval "$OP"
expect_eq "O7b control: the release approval on a branch naming no commit still refuses (exit 1)" "1|1" \
  "$RC|$(printf '%s\n' "$OUT" | grep -c "REFUSED — the plan's working branch names no commit")"
git -C "$O" branch wave/01-fixture
OUT="$(cd "$O" && env "${EX_ENV[@]}" HOME="$TMPROOT/ohome" CLAUDE_CONFIG_DIR="$TMPROOT/ocfg" CLAUDE_PROJECT_DIR= \
  CLAUDE_CODE_SESSION_ID="$EX_SID" bash -c '. "$1/loader.sh" && . "$1/release-early.sh" && release_early "$2"' _ "$REPO/payload/scripts/lib" "$OP" 2>&1)"; RC=$?; EX_EARLY="$OUT"
expect_eq "O6 release_early asked early exits 0, its one line RELEASE-EARLY" "0|yes|1" \
  "$RC|$([ "${OUT#RELEASE-EARLY — ?}" != "$OUT" ] && echo yes)|$(printf '%s\n' "$OUT" | awk 'END { print NR }')"
ex_poke release-approval "$OP"
expect_eq "O7 the release approval asked early exits 0, the library's line, no page" "0|$EX_EARLY|" \
  "$RC|$OUT|$(ls "$O"/.bionic/docs/record/*/release-approval-* 2>/dev/null)"
EX_CO="$( . "$(dirname "$0")/lib/regression-fixture.sh" && . "$(dirname "$0")/lib/roster-row.sh" || exit 9
  . "$(dirname "$0")/close-out.prelude.sh" || exit 9
  p="$(mk_task_pr_fixture ex-hold fix/x)" || exit 9; run_close "$p" run; a="$CO_RC|$(printf '%s\n' "$CO_OUT" | tail -n 1)"
  run_close "$p" run; printf '%s\n%s\n' "$a" "$CO_RC|$(printf '%s\n' "$CO_OUT" | tail -n 1)" )"
expect_eq "O8 the close run before the merge exits 0, its last line the hold as before" "0|1" \
  "$(printf '%s\n' "$EX_CO" | head -n 1 | cut -d'|' -f1)|$(printf '%s\n' "$EX_CO" | head -n 1 | grep -c '|bionic: close-out refused — fix/x @ .* is not reachable from main .* the tail runs once the merge is seen$')"
expect_eq "O8b …and run again over the same hold, the same" "0|$(printf '%s\n' "$EX_CO" | head -n 1 | cut -d'|' -f2-)" "$(printf '%s\n' "$EX_CO" | tail -n 1)"

section "§OPENING: a verb that needs a session refuses without a key (exit 3) and decides nothing in a session not engaged (exit 0)"
# fails-when: a verb's opening loses a line, says it on the other stream or in another order, or exits another code.
ex_open() {  # <session id, or empty> <verb args...> -> OPEN: the code, then what each stream said, its lines joined by /
  local sid="$1" rc=0; shift
  ( cd "$O" && env "${EX_ENV[@]}" HOME="$TMPROOT/ohome" CLAUDE_CONFIG_DIR="$TMPROOT/ocfg" CLAUDE_PROJECT_DIR= \
    CLAUDE_CODE_SESSION_ID="$sid" bash "$REPO/hooks/session-poker.sh" "$@" ) >"$TMPROOT/open.out" 2>"$TMPROOT/open.err" </dev/null || rc=$?
  OPEN="$rc|$(paste -sd/ "$TMPROOT/open.out")|$(paste -sd/ "$TMPROOT/open.err")"
}
EX_NOKEY='3||session-id: no session id in env or payload/poker: REFUSED — no session key (CLAUDE_CODE_SESSION_ID is unset or empty)./poker: '
EX_NOTENG='0|poker: NOT-ENGAGED — this session has not invoked /bionic:canonical-sdlc; nothing decided|'
EX_OTHER=1f1d2c3b-4a59-4687-9a6b-5c4d3e2f1a0b
while IFS='|' read -r EX_V EX_WHY; do
  read -r -a EX_A <<< "$EX_V"
  ex_open "" "${EX_A[@]}"
  expect_eq "P1 ${EX_A[0]} with no session key: exit 3, on stderr alone, its own reason after it" "$EX_NOKEY${EX_WHY//%R/$REPO}" "$OPEN"
  EX_TMP="$(ls "$O/.bionic/tmp")"
  ex_open "$EX_OTHER" "${EX_A[@]}"
  expect_eq "P2 ${EX_A[0]} in a session not engaged: exit 0, its one line on stdout, no file made" "$EX_NOTENG|$EX_TMP" "$OPEN|$(ls "$O/.bionic/tmp")"
  ex_open "$EX_SID" "${EX_A[@]}"
  expect_eq "P3 control: ${EX_A[0]} in the engaged session answers, and says neither" "answers|0" \
    "$([ "$OPEN" = "${OPEN%%|*}||" ] || echo answers)|$(printf '%s\n' "$OPEN" | /usr/bin/grep -cE 'no session key|NOT-ENGAGED' || true)"
done <<'OPENS'
tick|A tick answers for ONE session's roster, so without the key there is nothing to read.
adopt|adopt answers 'what did the OTHER sessions launch here', and without this session's/poker: own key it cannot tell their rows from ours.
bind none.plan.md|A binding answers for ONE session, so without the key there is nothing to write.
extend T1 30m|An extension answers for ONE session's roster, so without the key there is nothing to write.
amend T1 --files+ a.sh --reason r|An amendment answers for ONE session's roster, so without the key there is nothing to write./run: bash %R/hooks/session-poker.sh amend T1 --files+ <path> --reason '<why>'
current 8|current writes ONE session's bound plan, so without the key there is nothing to write.
standing|standing writes ONE session's bound plan, so without the key there is nothing to write.
OPENS

finish
