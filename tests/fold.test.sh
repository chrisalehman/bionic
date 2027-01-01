#!/bin/bash
# tests/fold.test.sh — payload/scripts/lib/fold.sh: `bionic_fold <event> <fn>...` runs every named function in order,
# in the CURRENT shell (a subshell would hide state and make `exit` look like `return`), with no short-circuit: any
# block is a block, all reasons print. Every function is a stub; the event is opaque. A folded function stages its
# verdict and returns the code: `fold_block <mode> <verb> <fact> <fix> <detail>` + 2, `fold_context <text>` + 1,
# nothing + 0. `bionic_fold` returns the status the chosen channel exits with (the Stop `block` channel is 0, not a
# fixed 2).

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"; . "${0%/*}/lib/wait.sh"; . "${0%/*}/lib/seal-fixture.sh"; . "${0%/*}/lib/run-log.sh"

LIB="${BIONIC_FOLD_LIB_UNDER_TEST:-${BIONIC_SCRIPTS_DIR}/payload/scripts/lib}"

command -v jq >/dev/null 2>&1 || { echo "fold: jq absent — suite cannot run"; exit 1; }

[ -f "$LIB/fold.sh" ] || { echo "fold: no library at $LIB/fold.sh — suite refuses to run"; exit 1; }
bash -n "$LIB/fold.sh" || { echo "fold: $LIB/fold.sh does not parse — suite refuses to run"; exit 1; }


FOLD_OUT=""
FOLD_ERR=""
FOLD_RC=0
FOLD_ERRFILE="$(mktemp)"

drive() {  # <stub script text> <event> <fn>...
  local body="$1" event="$2"; shift 2
  local d; d=$(mktemp -d)
  {
    printf '%s\n' '#!/bin/bash'
    printf '%s\n' 'set -uo pipefail'
    printf '. "%s/refuse.sh"\n' "$LIB"
    printf '. "%s/fold.sh"\n' "$LIB"
    printf '%s\n' "$body"
    printf 'bionic_fold "%s"' "$event"
    printf ' %s' "$@"
    printf '\nexit $?\n'
  } > "$d/drive.sh"
  FOLD_OUT=$(bash "$d/drive.sh" 2>"$FOLD_ERRFILE")
  FOLD_RC=$?
  FOLD_ERR=$(cat "$FOLD_ERRFILE" 2>/dev/null)
  rm -rf "$d"
}
err_n() { printf '%s\n' "$FOLD_ERR" | /usr/bin/grep -c "$1"; }  # <pattern> -> the stderr lines holding it

reason_of() {
  printf '%s' "$FOLD_OUT" | jq -r '(.reason // .hookSpecificOutput.permissionDecisionReason) // ""' 2>/dev/null
}

# index_of <needle>: the byte offset in the composed reason, or -1; ordering is a claim about position.
index_of() {
  local hay; hay=$(reason_of)
  local pre="${hay%%$1*}"
  if [ "$pre" = "$hay" ]; then printf '%s' "-1"; else printf '%s' "${#pre}"; fi
}

STUB_QUIET='q1() { return 0; }
q2() { return 0; }
q3() { return 0; }'

STUB_BLOCK_A='blockA() {
  fold_block block stop "the first fact" "fix the first" "REASON-ALPHA for the model"
  return 2
}'

STUB_BLOCK_B='blockB() {
  fold_block block stop "the second fact" "fix the second" "REASON-BETA for the model"
  return 2
}'

STUB_BLOCK_EXIT2='blockE() {
  fold_block exit2 stop "the exit2 fact" "fix the exit2" "REASON-EXIT2 for the model"
  return 2
}'

STUB_BLOCK_EXIT2_B='blockE2() {
  fold_block exit2 stop "the second exit2 fact" "fix the second" "REASON-EXIT2-B for the model"
  return 2
}'

# A fourteen-line detail: `refuse` bounds what it prints at twelve lines plus `+N more`.
STUB_BLOCK_EXIT2_LONG='blockELong() {
  fold_block exit2 stop "the long exit2 fact" "fix the long one" "LONG-01
LONG-02
LONG-03
LONG-04
LONG-05
LONG-06
LONG-07
LONG-08
LONG-09
LONG-10
LONG-11
LONG-12
LONG-13
LONG-14"
  return 2
}'

stub_witness() {  # <file> <name> <return code>
  printf 'w_%s() { printf %s%s%s >> "%s"; return %s; }\n' \
    "$2" "'" "$2 " "'" "$1" "$3"
}

require_helpers drive reason_of index_of stub_witness

section "1: nothing to say — silence, and the status of a turn that passes"

drive "$STUB_QUIET" Stop q1 q2 q3
expect_status "1a: three quiet functions exit 0" "0" "$FOLD_RC"
expect_empty "1b: …with nothing on stdout" "$FOLD_OUT"
expect_empty "1c: …and nothing on stderr" "$FOLD_ERR"

section "7: the return code is the verdict; staged text alone says nothing"

drive 'liar() {
  fold_block block stop "a fact nobody claimed" "do nothing" "STAGED-BUT-UNCLAIMED"
  return 0
}' Stop liar
expect_status "7a: a function that stages a block and returns 0 blocks nothing" "0" "$FOLD_RC"
expect_absent "7b: …and its staged text is discarded, not leaked into a later verdict" \
  "STAGED-BUT-UNCLAIMED" "$FOLD_OUT$FOLD_ERR"

section "9: mixed channels — the composed verdict rides the one that carries detail"

# `exit2` has one wire and it is the user's, bounded at twelve lines; composing onto it would put every reason behind
# that bound, while `deny` and `block` deliver the whole payload to the model. The rule is data-driven: the first
# blocker's mode whose `model_only` cell says yes.
drive "$STUB_BLOCK_EXIT2
$STUB_BLOCK_A" Stop blockE blockA
expect_contains "9a: the exit2 blocker's reason survives the mixed fold" \
  "REASON-EXIT2" "$(reason_of)"
expect_contains "9b: …and so does the block blocker's" "REASON-ALPHA" "$(reason_of)"
expect_true "9c: …in the order the functions were named" \
  test "$(index_of REASON-EXIT2)" -lt "$(index_of REASON-ALPHA)"

FD_ROOT="$(cd "$(mktemp -d)" && pwd -P)"; mkdir -p "$FD_ROOT/.bionic/tmp"
FD_FILE="$FD_ROOT/.bionic/tmp/duty-fs.state"
FD_ENV="BIONIC_ROOT='$FD_ROOT'; BIONIC_SID=fs"
STUB_DUTY_A='dutyA() {
  fold_block duty stop "the duty fact" "do the duty" "REASON-DUTY for the model"
  return 2
}'
STUB_DUTY_B='dutyB() {
  fold_block duty stop "the second duty" "do the second" "REASON-DUTY-B for the model"
  return 2
}'
fd_headline() { printf '%s\n' "$FOLD_ERR" | /usr/bin/grep -m1 '^bionic: ' || true; }
fd_ctx() { printf '%s' "$FOLD_OUT" | jq -r '.hookSpecificOutput.additionalContext // ""' 2>/dev/null; }
fd_decision() { printf '%s' "$FOLD_OUT" | jq -r '.decision // ""' 2>/dev/null; }
for FD_ORDER in "dutyA blockA" "blockA dutyA"; do
  rm -f "$FD_FILE"
  # shellcheck disable=SC2086
  drive "$FD_ENV
$STUB_DUTY_A
$STUB_BLOCK_A" Stop $FD_ORDER
  expect_eq "9d [$FD_ORDER]: the person's refusal keeps its channel: a block" "block" "$(fd_decision)"
  expect_eq "9e [$FD_ORDER]: …and its headline is the person's line, on the person's stream" \
    "bionic: stop refused — the first fact (fix the first)" "$(fd_headline)"
  expect_contains "9f [$FD_ORDER]: …while the duty still binds: its line rides the model's reason" \
    "bionic: stop refused — the duty fact (do the duty)" "$(reason_of)"
  expect_contains "9g [$FD_ORDER]: …with its detail" "REASON-DUTY" "$(reason_of)"
  expect_contains "9h [$FD_ORDER]: …beside the person's detail" "REASON-ALPHA" "$(reason_of)"
  expect_false "9i [$FD_ORDER]: …and no duty file is left to say it a second time" test -e "$FD_FILE"
done
rm -f "$FD_FILE"
drive "$FD_ENV
$STUB_DUTY_A
$STUB_DUTY_B" Stop dutyA dutyB
expect_eq "9j: two duties compose onto the duty channel: the fixed line, exit 0, nothing for the person" \
  "bionic: a duty is owed; run session-poker.sh duty|0|" "$(fd_ctx)|$FOLD_RC|$FOLD_ERR"
expect_eq "9k: …the file opens on the first duty's line" "bionic: stop refused — the duty fact (do the duty)" \
  "$(sed -n '1p' "$FD_FILE" 2>/dev/null)"
expect_contains "9l: …and holds the second's line and both details" \
  "bionic: stop refused — the second duty (do the second)" "$(cat "$FD_FILE" 2>/dev/null)"
expect_true "9m: …in the order the functions were named" \
  test "$(awk '/REASON-DUTY for/{print NR; exit}' "$FD_FILE" 2>/dev/null)" -lt "$(awk '/REASON-DUTY-B/{print NR; exit}' "$FD_FILE" 2>/dev/null)"
drive "$FD_ENV
$STUB_DUTY_A
$STUB_BLOCK_EXIT2" Stop dutyA blockE
expect_eq "9n: an exit2 beside a duty: the person's exit2 keeps its status and its headline" \
  "2|bionic: stop refused — the exit2 fact (fix the exit2)" "$FOLD_RC|$(fd_headline)"
expect_contains "9o: …and the duty's line still reaches the one wire both readers read" "the duty fact" "$FOLD_ERR"

section "11: the event is handed on, and the fold reads nothing in it"

drive 'echoer() { fold_context "EVENT=[$1]"; return 1; }' NotAnEventAnyoneRegistered echoer
expect_contains "11a: the event reaches the function verbatim" \
  "EVENT=[NotAnEventAnyoneRegistered]" "$FOLD_OUT"
expect_status "11b: …and an unknown event is not itself a verdict" "0" "$FOLD_RC"

drive "$STUB_BLOCK_A" SubagentStop blockA
expect_contains "11c: a block on any event composes the same way" \
  "REASON-ALPHA" "$(reason_of)"

section "12: the model-facing advisory — one hookSpecificOutput object, merged"
# `hooks/farm-out-reminder.sh` puts its nudge in `hookSpecificOutput.additionalContext` on stdout, which the model
# reads. The fold owns that channel as it owns the refusal: one object, whatever the number of speakers, strings
# joined by a blank line; proven by two stubs.

STUB_CONTEXT_A='ctxA() {
  fold_context "CONTEXT-ONE from the first speaker"
  return 1
}'
STUB_CONTEXT_B='ctxB() {
  fold_context "CONTEXT-TWO from the second speaker"
  return 1
}'
STUB_CONTEXT_MUTE='ctxM() {
  fold_context "CONTEXT-DISCARDED by a function that said nothing"
  return 0
}'

context_of() {  # the merged additionalContext, read through jq and never by substring
  printf '%s' "$FOLD_OUT" | jq -r '.hookSpecificOutput.additionalContext // ""' 2>/dev/null
}
require_helpers context_of

drive "$STUB_CONTEXT_A" PreToolUse ctxA
expect_status "12a: a model-facing advisory does not block" "0" "$FOLD_RC"
expect_eq "12b: …it rides hookSpecificOutput on the event it was folded for" \
  "PreToolUse" "$(printf '%s' "$FOLD_OUT" | jq -r '.hookSpecificOutput.hookEventName // ""' 2>/dev/null)"
expect_eq "12c: …carrying the text verbatim" "CONTEXT-ONE from the first speaker" "$(context_of)"
expect_empty "12d: …and saying nothing on the user's stream" "$FOLD_ERR"

drive "$STUB_CONTEXT_A
$STUB_CONTEXT_B" PreToolUse ctxA ctxB
expect_eq "12e: two model-facing advisories produce exactly one JSON document" "1" \
  "$(printf '%s' "$FOLD_OUT" | jq -s 'length' 2>/dev/null)"
expect_contains "12f: …carrying the first speaker's text" "CONTEXT-ONE" "$(context_of)"
expect_contains "12g: …and the second's" "CONTEXT-TWO" "$(context_of)"
expect_true "12h: …in the order the functions were named" \
  test "$(awk '/CONTEXT-ONE/{print NR; exit}' <<<"$(context_of)")" -lt \
       "$(awk '/CONTEXT-TWO/{print NR; exit}' <<<"$(context_of)")"

drive "$STUB_CONTEXT_MUTE" PreToolUse ctxM
expect_empty "12j: a function that stages context and returns 0 has said nothing" "$FOLD_OUT"

drive "$STUB_BLOCK_EXIT2
$STUB_CONTEXT_A" PreToolUse blockE ctxA
expect_status "12n: an exit2 block still exits 2 with a model advisory beside it" "2" "$FOLD_RC"
expect_contains "12o: …the refusal on the user's stream" "the exit2 fact" "$FOLD_ERR"
expect_eq "12p: …and the advisory as the one object on stdout" \
  "CONTEXT-ONE from the first speaker" "$(context_of)"

# A block that already owns stdout (`deny`, `block`): a second JSON document beside it would make the wire unparseable,
# the fail-open direction. The refusal keeps the channel and the advisory degrades to the user's stream.
drive "$STUB_BLOCK_A
$STUB_CONTEXT_A" PreToolUse blockA ctxA
expect_eq "12q: a JSON refusal keeps stdout to itself — one document" "1" \
  "$(printf '%s' "$FOLD_OUT" | jq -s 'length' 2>/dev/null)"
expect_contains "12r: …and that document is the refusal" "REASON-ALPHA" "$(reason_of)"
expect_contains "12s: …the displaced advisory is not lost, it degrades to stderr" \
  "CONTEXT-ONE" "$FOLD_ERR"

section "13: two blockers on a channel that carries no detail — no reason is deleted"
# The composed object keeps the first blocker's verb, fact and fix; every other blocker's words live in `detail`,
# which `exit2` never emits. Every blocker after the first leads its
# `detail` with its own rendered line, and where the channel carries detail to nobody the extra lines follow the
# headline on the user's stream. Where the detail already reached a reader the extra-lines branch stands down: a
# refusal prints its detail once, and the rows pin one occurrence per sentence.

drive "$STUB_BLOCK_EXIT2
$STUB_BLOCK_EXIT2_B" Stop blockE blockE2
expect_status "13a: two exit2 blockers exit 2" "2" "$FOLD_RC"
expect_eq "13d: one line per blocker — two blockers, two lines" "2" \
  "$(err_n '^bionic: ')"
expect_true "13e: …in the order the functions were named" \
  test "$(awk '/the exit2 fact/{print NR; exit}' <<<"$FOLD_ERR")" -lt \
       "$(awk '/the second exit2 fact/{print NR; exit}' <<<"$FOLD_ERR")"
expect_contains "13f: …and the detail is on the stream too, both blockers' (ADR-030)" \
  "REASON-EXIT2 for the model" "$FOLD_ERR"
expect_contains "13f0: …the second blocker's as well" "REASON-EXIT2-B for the model" "$FOLD_ERR"
expect_eq "13f1: …with the second blocker's SENTENCE printed exactly once, not twice" "1" \
  "$(err_n 'the second exit2 fact')"
expect_eq "13f2: …and the first's once as well" "1" \
  "$(err_n 'the exit2 fact')"

drive "$STUB_BLOCK_EXIT2" Stop blockE
expect_eq "13g: a lone exit2 blocker still prints exactly one line" "1" \
  "$(err_n '^bionic: ')"

drive "$STUB_BLOCK_A
$STUB_BLOCK_B" Stop blockA blockB
expect_true "13j: …ahead of that blocker's own detail" \
  test "$(index_of 'the second fact')" -lt "$(index_of REASON-BETA)"

FOLD_VERBOSE_ERR=""
drive_verbose() {  # <stub text> <event> <fn>...
  local body="$1" event="$2"; shift 2
  local d; d=$(mktemp -d)
  {
    printf '%s\n' '#!/bin/bash'
    printf '%s\n' 'set -uo pipefail'
    printf '. "%s/refuse.sh"\n' "$LIB"
    printf '. "%s/fold.sh"\n' "$LIB"
    printf '%s\n' "$body"
    printf 'bionic_fold "%s"' "$event"
    printf ' %s' "$@"
    printf '\nexit $?\n'
  } > "$d/drive.sh"
  BIONIC_WALL_VERBOSE=1 bash "$d/drive.sh" >/dev/null 2>"$FOLD_ERRFILE"
  FOLD_VERBOSE_ERR=$(cat "$FOLD_ERRFILE" 2>/dev/null)
  rm -rf "$d"
}
require_helpers drive_verbose
drive_verbose "$STUB_BLOCK_EXIT2
$STUB_BLOCK_EXIT2_B" Stop blockE blockE2
expect_eq "13k: under the verbose knob the second sentence appears once, not twice" "1" \
  "$(printf '%s\n' "$FOLD_VERBOSE_ERR" | /usr/bin/grep -c 'the second exit2 fact')"

# A first blocker whose detail is longer than BIONIC_REFUSE_DETAIL_LINES pushes the second blocker's sentence behind
# the `+N more` count: announced, `exit 2` still blocks and the knob shows everything (13n). Pinned, not repaired:
# re-ordering the composed detail would change the model's payload shape on `deny` and `block`.
drive "$STUB_BLOCK_EXIT2_LONG
$STUB_BLOCK_EXIT2_B" Stop blockELong blockE2
expect_status "13l: two exit2 blockers, the first with a fourteen-line detail, still exit 2" \
  "2" "$FOLD_RC"
expect_contains "13l3: …the twelfth detail line prints" "LONG-12" "$FOLD_ERR"
expect_absent "13l4: …the thirteenth does not" "LONG-13" "$FOLD_ERR"
expect_regex "13m: …and the count line says how much was held back" '\+[0-9]+ more' "$FOLD_ERR"
expect_absent "13m2: …which is where the second blocker's sentence went (the named residual)" \
  "the second exit2 fact" "$FOLD_ERR"
expect_eq "13m3: …so the stream is the bound: a headline, twelve detail lines and the count" \
  "14" "$(err_n .)"
expect_eq "13m4: …fifteen lines all told, the blank between headline and detail included" \
  "15" "$(printf '%s\n' "$FOLD_ERR" | wc -l | tr -d ' ')"
drive_verbose "$STUB_BLOCK_EXIT2_LONG
$STUB_BLOCK_EXIT2_B" Stop blockELong blockE2
expect_contains "13n: …and the knob still shows the second blocker's sentence in full" \
  "the second exit2 fact" "$FOLD_VERBOSE_ERR"
expect_contains "13n2: …with its detail behind it" "REASON-EXIT2-B for the model" "$FOLD_VERBOSE_ERR"

section "14: the stderr capture is private — a planted symlink at its old name is not truncated (security F-2)"
# `bionic_fold` runs the one render in a subshell and captures its stderr to a file, because `refuse` does not return.
# The plant is exact: the driver is the rendering process, so `$$` is its own and a seeded `RANDOM` makes the
# next draw predictable (`a=$( RANDOM=n; echo $RANDOM )`).

T20_TMPC="$(mktemp -d "${TMPDIR:-/tmp}/fold-t20.XXXXXX")"
T20_VICTIM="$T20_TMPC/victim.txt"
printf 'ORIGINAL FOLD VICTIM\n' > "$T20_VICTIM"

drive "export TMPDIR='$T20_TMPC'
T20_SEED=20260916
T20_PRED=\$( RANDOM=\$T20_SEED; echo \$RANDOM )
ln -s '$T20_VICTIM' \"\$TMPDIR/bionic-fold-\$\$-\$T20_PRED.err\"
RANDOM=\$T20_SEED
blockT20() {
  fold_block exit2 commit 'the t20 fold fact' 'the t20 fold fix' 'the t20 fold detail'
  return 2
}" \
  PreToolUse blockT20

expect_eq "14a: the fold rendered a blocking verdict" "2" "$FOLD_RC"
expect_contains "14b: …putting the staged fact on the user's stream" \
  "the t20 fold fact" "$FOLD_ERR"

expect_eq "14c: a symlink planted at the capture's old name is NOT followed" \
  "ORIGINAL FOLD VICTIM" "$(cat "$T20_VICTIM" 2>/dev/null)"
expect_eq "14d: …and the capture the fold made for itself is cleaned up" "0" \
  "$(ls "$T20_TMPC" 2>/dev/null | /usr/bin/grep -c 'bionic-fold\.' || true)"
rm -rf "$T20_TMPC"

section "15: no capture file, no lost line — the user line reaches stderr when mktemp cannot run (wave-27 T71, S1)"
# §14's private capture needs a writable TMPDIR; when `mktemp` fails, exit2's stderr IS the user's line. A TMPDIR that
# does not exist and one of mode 500 are the two ways there. The deny stub's stdout under a broken TMPDIR is compared
# byte for byte with the same fold's under a good one.

STUB_DENY='denyD() {
  fold_block deny dispatch "the t71 deny fact" "fix the t71 deny" "the t71 deny detail"
  return 2
}'
drive "$STUB_DENY" PreToolUse denyD
T71_DENY_OUT="$FOLD_OUT"
T71_RO="$(mktemp -d "${TMPDIR:-/tmp}/fold-t71.XXXXXX")"; chmod 500 "$T71_RO"
for T71_T in /nonexistent/x "$T71_RO"; do
  drive "export TMPDIR='$T71_T'
$STUB_BLOCK_EXIT2" PreToolUse blockE
  expect_eq "15a: TMPDIR=$T71_T — an exit2 refusal still exits 2" "2" "$FOLD_RC"
  drive "export TMPDIR='$T71_T'
$STUB_DENY" PreToolUse denyD
  expect_eq "15c: TMPDIR=$T71_T — a deny keeps its own exit status" "0" "$FOLD_RC"
  expect_nonempty "15d: …its JSON is on stdout" "$FOLD_OUT"
  expect_eq "15e: …byte for byte what a writable TMPDIR gets" "$T71_DENY_OUT" "$FOLD_OUT"
done
chmod 700 "$T71_RO"; rm -rf "$T71_RO"

section "ASK: an act that cannot be undone is put to the person by Claude Code's own prompt, and waits on them until it ran"
# fails-when: an ask beside a block prints (a1); the prompt's words lose the act or its object (a4-a8); a plain or nested
# merge runs unasked (a5, a6); the ask is not recorded with its call, so a refused command is forgotten (a10); an
# agent's call closes the lead's question (a12); a call that ran leaves it open once it returns (a13r); a call that
# failed or was refused leaves it open past the next call (a13, a14).
STUB_ASK='askA() { fold_ask "ASK-ONE words"; return 3; }
askB() { fold_ask "ASK-TWO words"; return 3; }
askMute() { fold_ask "ASK-DISCARDED"; return 0; }'
ask_of() { printf '%s' "$FOLD_OUT" | jq -r 'select(.hookSpecificOutput.permissionDecision == "ask") | .hookSpecificOutput.permissionDecisionReason' 2>/dev/null; }
drive "$STUB_ASK" PreToolUse askA
expect_eq "a0: an ask alone is one object on stdout, exit 0, carrying its words" "0|1|ASK-ONE words" \
  "$FOLD_RC|$(printf '%s' "$FOLD_OUT" | jq -s 'length' 2>/dev/null)|$(ask_of)"
drive "$STUB_ASK
$STUB_BLOCK_EXIT2" PreToolUse askA blockE
expect_eq "a1: a block beside an ask blocks: exit 2, the block's line, no ask printed" "2|1|" \
  "$FOLD_RC|$(err_n '^bionic: stop refused — the exit2 fact')|$(ask_of)"
drive "$STUB_ASK
$STUB_CONTEXT_A" PreToolUse askA askB askMute ctxA
expect_eq "a2: two asks join in the order named, a mute one says nothing, and an advisory rides the same object" \
  "ASK-ONE words ASK-TWO words|CONTEXT-ONE from the first speaker|1" \
  "$(ask_of)|$(context_of)|$(printf '%s' "$FOLD_OUT" | jq -s 'length' 2>/dev/null)"
drive "jq() { return 1; }
$STUB_ASK" PreToolUse askA
expect_eq "a3: an ask whose prompt cannot be written (no jq) refuses: exit 2, its words on the person's stream" "2|1" \
  "$FOLD_RC|$(err_n 'ASK-ONE words')"

# The wall in hooks/bash-walls.sh, an engaged session in a repository on a branch of its own.
AK_SID="a5k0wall-1111-2222-3333-444444444444"
AK_HOME="$(mktemp -d)"; AK_R="$(cd "$(mktemp -d)" && pwd -P)"
git -C "$AK_R" init -q -b main 2>/dev/null && git -C "$AK_R" commit -q --allow-empty -m seed 2>/dev/null \
  && git -C "$AK_R" checkout -q -b wave/fx 2>/dev/null
mkdir -p "$AK_R/.bionic/tmp"; : > "$AK_R/.bionic/tmp/engaged-$AK_SID.state"
AK_OWED="$AK_R/.bionic/tmp/owed-$AK_SID.state"
AK_N=0; AK_M="gh pr merge 5 --match-head-commit 0123456789abcdef0123456789abcdef01234567"
ak_hook() {  # <hook> <event> <command> <tool_use_id> [<agent_id>] -> AK_OUT, AK_RC
  jq -n --arg s "$AK_SID" --arg c "${AK_AT:-$AK_R}" --arg e "$2" --arg x "$3" --arg u "$4" --arg a "${5:-}" \
    '{session_id:$s, cwd:$c, hook_event_name:$e, tool_name:"Bash", tool_input:{command:$x}, tool_use_id:$u,
      tool_response:{stdout:"", stderr:""}} + (if $a == "" then {} else {agent_id:$a} end)' \
    | (cd "$AK_R" && env HOME="$AK_HOME" CLAUDE_CONFIG_DIR="$AK_HOME/.claude" BIONIC_PLUGINS_DIR="$AK_HOME/plugins" \
        CLAUDE_CODE_SESSION_ID="$AK_SID" CLAUDE_PROJECT_DIR="$AK_R" bash "$BIONIC_HOOKS_DIR/$1" 2>"$AK_HOME/err") > "$AK_HOME/out"
  AK_RC=$?; AK_OUT="$(cat "$AK_HOME/out")"
}
ak_wall() { AK_N=$((AK_N + 1)); ak_hook bash-walls.sh PreToolUse "$1" "toolu_ak$AK_N" "${2:-}"; FOLD_OUT="$AK_OUT"; }
ak_state() {  # <key> -> `<state>|<by>` of its newest round, as the register's reader folds it
  local l
  l="$(bash -c '. "$1/reader.sh" 2>/dev/null; reader_ask_rounds - < "$2"' _ "$LIB" "$AK_OWED" 2>/dev/null \
    | /usr/bin/grep "|key=$1|" | tail -n 1)"
  printf '%s|%s' "$(printf '%s' "$l" | sed -n 's/.*|state=\([a-z]*\).*/\1/p')" "$(printf '%s' "$l" | sed -n 's/.*|by=\([a-z]*\).*/\1/p')"
}
require_helpers ak_hook ak_wall ak_state
ak_wall 'git status'
expect_eq "a4: a command that acts on nothing the table asks about passes unasked, nothing recorded" "0||0" \
  "$AK_RC|$(ask_of)|$( [ -f "$AK_OWED" ] && /usr/bin/grep -c . "$AK_OWED" || echo 0)"
ak_wall "$AK_M"
expect_eq "a5: a merge asks, its question naming the pull request, then what each answer does, and nothing else: no number, and no command, which Claude Code shows" \
  "0|Merge pull request 5 at 0123456789ab? It runs once if you approve, and not at all if you decline." "$AK_RC|$(ask_of)"
expect_eq "a10: the ask is recorded with its call and its command, and its question waits on the person, open" \
  "toolu_ak2|$AK_M|open|" \
  "$(/usr/bin/grep -m1 '|ev=asked|key=act:gh-pr-merge|' "$AK_OWED" | sed -n 's/.*|use=\([^|]*\)|.*|command=\([^|]*\)|.*/\1|\2/p')|$(ak_state act:gh-pr-merge)"
AK_LIST="$(cd "$AK_R" && OWED_ROOT="$AK_R" OWED_SID="$AK_SID" bash -c '. "$1/owed.sh"; owed_list; ask_waits_on act:gh-pr-merge' _ "$LIB" 2>/dev/null)"
expect_contains "a11: the person's list shows it with what it does, and its command" \
  "act:gh-pr-merge	-	Merge this pull request? (pull request 5 at 0123456789ab)	asked by Claude Code's prompt and not yet run: $AK_M" "$AK_LIST"
expect_eq "a11b: …waiting on the person" "user" "$(printf '%s\n' "$AK_LIST" | tail -n 1)"
ak_wall 'ls' agent-a5k
expect_eq "a12: an agent's call in the same session leaves the lead's question open: the lead may still be at its prompt" \
  "open|" "$(ak_state act:gh-pr-merge)"
# The question is open only while its asker waits at the prompt; the asker's next call is past it. The hooks hear no
# event for a call that ran and failed, nor for one the person refused, so the next call is what closes either.
ak_wall 'ls'
expect_eq "a13: the merge ran and failed, which no hook hears; the session's next call closes its question" \
  "closed|answered" "$(ak_state act:gh-pr-merge)"
ak_wall "bash -c '$AK_M'"
expect_contains "a6: a merge through a nested shell asks the same" "Merge pull request 5 at 0123456789ab?" "$(ask_of)"
expect_eq "a6b: …and its question is open while the person is at the prompt" "open|" "$(ak_state act:gh-pr-merge)"
ak_hook execution-recorder.sh PostToolUse "bash -c '$AK_M'" "toolu_ak$AK_N"
expect_eq "a13r: the person said Yes and the merge ran: its question is closed when the call returns" \
  "closed|ran" "$(ak_state act:gh-pr-merge)"
ak_wall 'git push origin tag v9.9.9'
expect_contains "a8: a push of a tag asks, naming it" "Put the tag v9.9.9 on the code host, where everyone sees it?" "$(ask_of)"
ak_wall "bash $BIONIC_HOOKS_DIR/session-poker.sh approve raise live-spend --to 500"
expect_contains "a9: a listed bionic verb asks the table's question, naming the new sum" "spend to 500 dollars?" "$(ask_of)"
AK_RAISE=act:session-poker-approve-raise-live-spend
expect_eq "a14-pre: the raise's question is open while the person is at its prompt" "open|" "$(ak_state $AK_RAISE)"
ak_wall 'ls'
expect_eq "a14: the person said No to the raise; at the next call nothing of the session's asks is left open" \
  "closed|answered closed|answered closed|ran" "$(ak_state $AK_RAISE) $(ak_state act:pushes-a-tag) $(ak_state act:gh-pr-merge)"
AK_LINES="$(/usr/bin/grep -c . "$AK_OWED")"
ak_wall 'git push origin main'
expect_eq "a15: a push to main beside the ask is blocked, and nothing is asked or recorded" "2||$AK_LINES" \
  "$AK_RC|$(ask_of)|$(/usr/bin/grep -c . "$AK_OWED")"
AK_H="$AK_HOME/.claude"; mkdir -p "$AK_H/bionic"; echo topic-from=e:T > "$AK_H/bionic/notify"; echo T=a > "$AK_H/e"
printf '#!/bin/sh\necho "$*" >>%s/s\n' "$AK_H" > "$AK_H/curl"; chmod +x "$AK_H/curl"; PATH="$AK_H:$PATH"
ak_wall "$AK_M" agent-a5k
expect_eq "a16: an agent's ask is refused, saying what and to whom, unasked" \
  "2||1" "$AK_RC|$(ask_of)|$(/usr/bin/grep -c 'pull request 5 at 0123456789ab.*lead' "$AK_HOME/err")"
ak_wall 'git status'; ak_wall "$AK_M"
wait_for 5 test -s "$AK_H/s"
expect_eq "a17: the lead's ask alone alerts, once, by its kind" \
  "Merge this pull request? https://ntfy.sh/a" "$(sed 's/.*runs: //' "$AK_H/s")"
echo 'permission-screen: off' > "$AK_R/.bionic/config.yaml"; seal_screen_yes "$AK_R"; AK_LINES="$(/usr/bin/grep -c '|ev=asked|' "$AK_OWED")"
ak_wall 'gh pr merge 5'
expect_eq "a18: with permission-screen: off, the lead's asking command runs: unasked, unalerted, unrecorded" \
  "0||1|$AK_LINES" "$AK_RC|$(ask_of)|$(/usr/bin/grep -c . "$AK_H/s")|$(/usr/bin/grep -c '|ev=asked|' "$AK_OWED")"
ak_wall 'gh pr merge 5' agent-a5k
expect_eq "a19: …an agent's is refused all the same" "2|1" "$AK_RC|$(/usr/bin/grep -c 'pull request 5.*lead' "$AK_HOME/err")"
rm "$AK_R/.bionic/config.yaml"

section "FACES: with no setting each command the table lists goes to the screen in a bound run, and no other does"
# fails-when: the default is off again, or a listed command falls to a row that asks nothing (f1); a row holds another
# face, or no question (f0); an agent's is let through (f2, f4); any other act opens the screen (f3).
fc_row() { [ -z "$(ask_of)" ] || cat "$AK_OWED" "$(run_log "$AK_P")" 2>/dev/null | sed -n "/|use=toolu_ak$AK_N|/{s/.*|act=\([^|]*\)|.*/\1/p;q;}"; }  # -> the row the last call's screen is kept under
fc_do() { bash -c '. "$1/acts.sh"; eval "$2"' _ "$LIB" "$1"; }
fc_q() { fc_do "acts_row '$1' && printf %s \"\$ACTS_QUESTION\""; }
expect_eq "f0: each row that asks holds one of the four faces, all four are used, and no other row holds one" "paid permanent protection public |free lead " \
  "$(fc_do 'for k in ask ""; do acts_names $k | while IFS= read -r n; do acts_row "$n"; [ -n "$k$ACTS_QUESTION" ] && [ -z "$k" ] || echo "$ACTS_KIND"; done | sort -u | tr "\n" " "; [ -z "$k" ] || printf "|"; done')"
AK_P="$AK_R/.bionic/docs/plans/fx.plan.md"; mkdir -p "${AK_P%/*}"
printf -- '---\ncanonical_sdlc_version: 15\nworking-branch: wave/fx\nintegration-branch: develop\n---\n' > "$AK_P"
printf 'plan=%s\n' "$AK_P" > "$AK_R/.bionic/tmp/engaged-$AK_SID.state"; git -C "$AK_R" tag v1; echo '# roster' > "$AK_R/.bionic/tmp/roster-$AK_SID.state"; FC_SP="bash $BIONIC_HOOKS_DIR/session-poker.sh"
while IFS='|' read -r fc_r fc_c; do
  fc_c="${fc_c/SP/$FC_SP}"; fc_n="${fc_c#"${FC_SP%/*}/"}"; ak_wall "$fc_c"; fc_got="$AK_RC|$(fc_row)"
  if [ -n "$fc_r" ]; then expect_eq "f1: $fc_n goes to the screen as: $fc_r" "0|$fc_r" "$fc_got"
  else expect_eq "f3: $fc_n opens none" "0|" "$fc_got"; fi
  [ "$fc_r" != "${fc_was-}" ] || continue
  fc_was="$fc_r"; ak_wall "$fc_c" agent-a5k; expect_eq "f2: …and an agent's is refused, unasked" "2|" "$AK_RC|$(ask_of)"
done <<'FCROWS'
gh pr merge|gh pr merge 5 --squash --match-head-commit 0123456789abcdef0123456789abcdef01234567
pushes to the integration branch|git push origin HEAD:develop
rewrites or deletes|git push origin --delete old
rewrites or deletes|git push -qd origin old
rewrites or deletes|git push origin :old
rewrites or deletes|gh pr close 5 --delete-branch
rewrites or deletes|gh api -X DELETE repos/o/r
rewrites or deletes|npm unpublish p
pushes a tag|git push origin v1
pushes a tag|git push --follow-tags
publishes|gh release create v1
publishes|npm publish
changes protection|gh repo edit --visibility public
changes protection|gh secret set X
leaves the machine|gh label create x
leaves the machine|git tag v3 && git push origin v3
session-poker.sh approve raise live-spend|SP approve raise live-spend --to 500
|git push origin wave/fx
|git push -u origin HEAD
|git push
|git tag v2
|gh pr create --fill
|gh pr merge 5 --disable-auto
|gh issue close 5
|SP approve step2
|SP release 1.0.0
|SP correction
|SP waive review-x
|SP check-from abc
|SP approve raise overrun-tests --to 5 --adds 0
FCROWS
for fc_c in 'git push origin wave/fx' 'git tag v2' 'gh pr create --fill' 'gh issue close 5' "$FC_SP waive review-x"; do
  ak_wall "$fc_c" agent-a5k; expect_eq "f4: an agent's ${fc_c##*/} is the lead's to run: refused" "2|" "$AK_RC|$(ask_of)"
done

section "PUSH-WORDS: the push wall and the screen read one push the same, however it is spelled"
# fails-when: git-argv.sh git_push_targets takes an option's value for an option, or misses a shortened or joined one, a
# dry run taken back, a push by another command or a pattern of branches; or either caller reads the words itself; or a
# push something else may move passes.
git init -q -b main "$AK_HOME/m"; git init -q -b develop "$AK_HOME/d"
pw_both() (  # commands on stdin -> `<the wall's refusal>|<the screen's row>|<command>` each
  cd "$AK_R"; for f in loader acts fold git-argv walls; do . "$LIB/$f.sh"; done
  bionic_jq() { case "$1" in .cwd) echo "$AK_R" ;; .agent_id) echo "$A" ;; esac; }; fold_block() { F="$3"; }; acts_fold_ask() { :; }
  BIONIC_LIB="$LIB"; BIONIC_ROOT="$AK_R"; BIONIC_BOUND_PLAN="$AK_P"
  while IFS= read -r COMMAND; do
    F=""; A=""; wall_protect_main x; W="$F"; wall_ask x; echo "$W|${BIONIC_WALL_ASKS%%$'\t'*}|$COMMAND"
    [ -z "$BIONIC_WALL_ASKS" ] || { F=""; A=a5k; wall_ask x; [ -n "$F" ] || echo "an agent ran $COMMAND"; }
  done 2>/dev/null
)
require_helpers pw_both; PW_U="bionic cannot read all this command runs"
while IFS='|' read -r pw_w pw_s pw_c; do
  pw_w="${pw_w/#U/$PW_U}"; pw_c="git ${pw_c//; /$'\n'git }"; pw_c="${pw_c//@M/$AK_HOME/m}"; pw_c="${pw_c//@O/origin wave/fx}"
  expect_eq "pw: ${pw_w:-no refusal}, ${pw_s:-no question}" "$(while IFS= read -r c; do echo "$pw_w|$pw_s|$c"; done <<< "$pw_c")" "$(pw_both <<< "$pw_c")"
done <<'PWROWS'
this is a force push|rewrites or deletes|push -f @O; push -uf @O; push origin +wave/fx; push --force-w @O; push --force-i @O; push origin tag -f v1; push -n --no-dry-run --force @O; send-pack --force origin develop; http-push --force u wave/fx
main is a protected branch here|pushes to the integration branch|push origin main; push --al origin; push --b origin; send-pack --std origin; push origin refs/heads/*:refs/heads/*; push origin refs/heads/mai*; push origin refs/heads/mas*; push origin :; push -o -n origin main; push --dry-run --no-dry-run origin main; push --recurse-submodules check origin heads/main; send-pack origin main; send-pack origin; send-pack --stdin origin; http-push u main
main is a protected branch here|rewrites or deletes|push origin :main; push --mirror origin; push --prune origin refs/heads/*; push -qd origin main; http-push -D u main; push --m origin
this push runs on a protected branch||-C @M push -n @O; -C @M send-pack -n @O
|pushes to the integration branch|push origin develop; push --dry-run --no-dry-run origin develop; push -n --no-dr origin develop; push -o -n origin develop; push origin develop -o -n; push -uon origin develop; push --rece --dry-run origin develop; send-pack origin develop
|pushes a tag|push origin tag v1; push origin tag main; push origin tags/v1; push --push-option --dry-run origin v1; push --dry-run --no-dry-run origin v1; push --fol origin; push --ta origin
|rewrites or deletes|push origin --delete old; push origin :old; push --dry-run --no-dry-run --de origin old; push --pru origin; http-push -d u old
|leaves the machine|push origin nosuch; push ssh://h/main nosuch; send-pack h:main nosuch
||push @O; push -u origin HEAD; push; push -odf @O; push --pu --force @O; push --e --force @O; push --rece --force @O; push --rep --force @O; send-pack --rem --force @O; push --no-force @O; push -nv origin develop; send-pack --dr origin develop
|leaves the machine|-c remote.origin.push=wave/fx:develop push; -c push.default=matching push origin; -c PUSH.Default=upstream push @O; -c remote.origin.mirror=true push origin; -c push.followTags=1 push; --config-env=push.default=V push
U|leaves the machine|push {--force,origin} wave/fx; push origin mai{n,x}; push -o {a,--force} @O; push {origin,{x,+wave/fx}}; push {origin,develop}; push origin wave/{fx,fx}; push -n ~/b wave/fx; push orig?n wave/fx; push orig*n wave/fx; push [o]rigin wave/fx; push -n $R wave/fx; push origin "$B"; push origin `b`
|leaves the machine|push --f @O; push --no-d @O; push --zz @O; push -z @O; push --recurse-submodules=on-demand @O
||-c push.default=current push; -c a.b=x push; push -h; push --help; push --no-verify --at --recu check @O; push -4 --po --se @O
PWROWS
while IFS='|' read -r pw_w pw_s pw_c; do
  pw_s="${pw_s/#L/leaves the machine}"; pw_s="${pw_s/#I/pushes to the integration branch}"; pw_c="${pw_c//@D/$AK_HOME/d}"; pw_c="${pw_c//@P/gh pr checkout 5}"; expect_eq "pw2: $pw_c" "${pw_w/#U/$PW_U}|$pw_s|$pw_c" "$(pw_both <<< "$pw_c")"
done <<'PWROWS'
|L|git config remote.origin.push wave/fx:develop && git push
|L|git config push.default matching; git push origin wave/fx
|L|git remote add --mirror=push h u; git push h
|L|echo '[push]default=matching' >> .git/config; git push
|L|GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=push.default GIT_CONFIG_VALUE_0=matching git push
|L|git checkout develop && git push
|L|git branch -m develop; git push origin HEAD
U|L|echo develop | xargs git push origin
U|rewrites or deletes|X=--force; git push $X origin wave/fx
U|I|B=main; git push origin $B
U|L|git -C "$W" push
U|L|git -C ~/t push
U|I|W=@D; git -C $W push
|I|git push origin wave/fx; git -C @D push
|L|git push origin wave/fx; cd @D && git push
|I|=git push origin develop
|L|@P && git push
|L|bash ./switch.sh && git push origin wave/fx
|L|git checkout wave/fx; git push origin wave/fx
|L|git -c a.b=x status; git push
|L|git commit -m "$(@P)" && git push
|L|cd .git && echo x > HEAD; git push
|L|git status > "$F"; git push
|L|git diff --output=.git/HEAD; git push
|L|f() { git push; }; @P; f
|L|f() ( git push ); @P; f
|L|function f ( git push ); @P; f
|L|f() if git push; then :; fi; @P; f
|L|until git push; do @P; done
|L|for i in 1 2; do git push; gh pr checkout $i; done
|L|trap 'git push' EXIT; @P
||cd . && git add . && git commit -m "f() a -> b <x@y>" && git push
||git -C . status 2>&1; git status > /dev/null; echo; cat x; git push origin wave/fx > log 2>&1; @P
PWROWS
while IFS='|' read -r pw_s pw_k pw_v; do
  pw_s="${pw_s/#L/leaves the machine}"; git -C "$AK_R" config "$pw_k" "$pw_v"; pw_c="$(pw_both <<< $'git push\ngit push origin wave/fx\ngit push -n')"; git -C "$AK_R" config --unset "$pw_k"
  expect_eq "pw3: $pw_k=$pw_v" "|$pw_s|git push
|$pw_s|git push origin wave/fx
||git push -n" "$pw_c"
done <<'PWROWS'
L|push.default|matching
L|remote.origin.push|wave/fx:develop
L|remote.origin.mirror|true
|push.default|simple
PWROWS
ak_wall 'gh pr checkout 5; git push'; expect_contains "pw4: no branch is guessed" "Run this? It changes something on " "$(ask_of)"

section "YES-COMMIT: a merge names the commit it merges, and a yes covers that commit alone"
# fails-when: a merge held to no commit reaches the screen, or its refusal lacks the command (y1-y3); the record drops the
# commit (y4); a yes for another commit merges, or the new head goes unasked (y5, y6); a commit is made up (y7).
YC_GH="$(. "${0%/*}/lib/rehearsal.sh" >/dev/null && rh_remote "$AK_R" "$AK_HOME/bare" main && rh_host "$AK_HOME/host" && printf %s "$RH_GHPATH")"
yc_gh() { (cd "$AK_R" && PATH="$YC_GH" bash -c "$1" 2>&1); }
yc_head() {  # a new head on the host, published by the run -> YC_H, and YC_C, the merge that names it
  echo "$1" > "$AK_R/yc"; git -C "$AK_R" add yc && git -C "$AK_R" commit -q -m "$1" && git -C "$AK_R" push -q origin wave/fx; YC_H="$(git -C "$AK_R" rev-parse HEAD)"
  YC_C="gh pr merge 1 --squash --match-head-commit $YC_H"
  bash -c '. "$1/loader.sh"; . "$1/line.sh"; line_published_event "$2" part=pr url=https://example.invalid/pull/1 branch=wave/fx commit="$3" base=develop by=publish' _ "$LIB" "$AK_P" "$YC_H"
}
yc_said() { /usr/bin/grep -cF -- "$1" "$AK_HOME/err"; }
yc_main() { git -C "$AK_HOME/bare" rev-list --count main; }
require_helpers yc_gh yc_head yc_said yc_main
yc_head one; YC_ONE="$YC_C"; YC_H1="$YC_H"; yc_gh 'gh pr create --base main --head wave/fx' >/dev/null
for yc_c in 1 wave/fx https://example.invalid/pull/1 ''; do
  ak_wall "gh pr merge $yc_c --squash"; expect_eq "y1: a merge of '$yc_c' naming no commit is refused, with the command that names the head" \
    "2||1" "$AK_RC|$(ask_of)|$(yc_said "gh pr merge ${yc_c:+$yc_c }--squash --match-head-commit $YC_H")"
done
while IFS= read -r yc_c; do
  ak_wall "$yc_c"; expect_eq "y3: ${yc_c//$YC_H/<head>} is refused, with one to write" "2||1" \
    "$AK_RC|$(ask_of)|$(yc_said "--match-head-commit $YC_H")"
done <<YCROWS
gh pr merge 1 --match-head-commit ${YC_H:0:12}
gh pr merge 1 --match-head-commit \$H
gh pr merge 1 --body --match-head-commit=$YC_H
gh pr merge 1 -st --match-head-commit=$YC_H
$YC_C --auto
bash -c 'gh pr merge 1'
$YC_C && gh pr merge 1
gh api -X PUT repos/o/r/pulls/1/merge
YCROWS
ak_wall "gh api graphql -f query='mutation { mergePullRequest(input: {}) { clientMutationId } }'"
expect_eq "y3b: …and one whose request is not read" "2||1" "$AK_RC|$(ask_of)|$(yc_said 'gh pr merge <number>')"
ak_wall "$YC_C"
expect_contains "y4: the command given goes to the screen, naming the commit" "Merge pull request 1 at ${YC_H:0:12}, squashed?" "$(ask_of)"
expect_eq "y4b: …and the record keeps the whole commit with the question" "1" \
  "$(/usr/bin/grep -c "|ev=asked|key=act:gh-pr-merge|.*|commit=$YC_H|" "$(. "${0%/*}/lib/run-log.sh"; run_log "$AK_P")")"
yc_head two; YC_N="$(yc_main)"
expect_eq "y5: the head moved after the yes: the host refuses that merge" "1|$YC_N" \
  "$(yc_gh "$YC_ONE" | /usr/bin/grep -c 'Head branch was modified')|$(yc_main)"
ak_wall 'gh pr merge 1 --squash'; expect_eq "y6: the next merge is given the new head, not the old" "2|1|0" "$AK_RC|$(yc_said "$YC_C")|$(yc_said "$YC_H1")"
ak_wall "$YC_C"; expect_contains "y6b: …and goes to the screen again, for the new head" "Merge pull request 1 at ${YC_H:0:12}, squashed?" "$(ask_of)"
yc_gh "$YC_C" >/dev/null; expect_eq "y6c: …whose yes merges it" "$((YC_N + 1))" "$(yc_main)"
ak_wall 'gh pr merge 9 --squash'
expect_eq "y7: a request the run did not open: the command that reads its commit" "2||1|1|0" \
  "$AK_RC|$(ask_of)|$(yc_said 'gh pr merge 9 --squash --match-head-commit <commit>')|$(yc_said 'gh pr view 9 --json headRefOid')|$(yc_said "$YC_H")"

section "UNREAD: a command that cannot be read whole is refused with how to write it, never put to the person"
# fails-when: such a command opens the screen, or runs with the screen on (u1, u2); a readable one is refused (u0); an
# allowance named by a variable passes as one that asks nothing (u1); one stands in the way with the screen off (u3).
ak_wall 'echo hi | sort'; expect_eq "u0: a command read whole runs" "0|" "$AK_RC|$(ask_of)"
for un_c in '$GIT push origin x' 'git {push,origin,x}' '{git,push} origin x' 'gi? push origin x' 'git pu{sh,} origin x' 'git -C . pu${X}sh origin x' 'git p?sh origin x' 'curl x | bash' "$FC_SP approve raise \$A --to 500"; do
  ak_wall "$un_c"; expect_eq "u1: ${un_c##*/} is refused, unasked, saying how to write it" "2||1" \
    "$AK_RC|$(ask_of)|$(/usr/bin/grep -c 'write each word of it out' "$AK_HOME/err")"
done
ak_wall '$GIT push origin x' agent-a5k; expect_eq "u2: …and an agent's too" "2|" "$AK_RC|$(ask_of)"
echo 'permission-screen: off' > "$AK_R/.bionic/config.yaml"; seal_screen_yes "$AK_R"
ak_wall '$GIT push origin x'; expect_eq "u3: with the screen off it runs, as the act it may hide does" "0|" "$AK_RC|$(ask_of)"
rm "$AK_R/.bionic/config.yaml"

section "SCREEN-WORDS: the screen says in a person's words what the command does and to what, and is kept under its number with its answer"
# fails-when: a question names the tool's insides, or not the act and its thing (w0, w1); the run's merge names no tag or
# issue, or another's does (w1, w5); the register loses the number, which is the next, or the answer (w2 to w6).
AK_OWED="$(. "${0%/*}/lib/run-log.sh"; run_log "$AK_P")"; mkdir -p "$AK_R/.bionic/specs/plans"
printf '## Goal\nx\n\n## Requirements\n\n### REQ-1 — x\n\nprovenance: x\nissues: 7, 5, 3\n\n- AC-1.1 x\n\n### REQ-2 — x\n\nprovenance: x\nissues: 5, 3 in part\n\n- AC-2.1 x\n' > "$AK_R/.bionic/specs/plans/fx.requirements.md"
sed 's/^integration-branch:.*/&\nrelease: 1.2.0/' "$AK_P" > "$AK_HOME/p" && cat "$AK_HOME/p" > "$AK_P"
bash -c '. "$1/log.sh"; RUN_LOG="$2" log_append decision verb=put d=D41' _ "$LIB" "$AK_OWED"
sw_ask() { ak_wall "$1"; SW="$(ask_of | sed 's/ It runs once if.*//')"; }
sw_kept() { /usr/bin/grep "|ev=ask|key=$1|.*|prompt=" "$AK_OWED" | tail -n 1 | sed 's/.*|prompt=\(D[0-9]*\) .*/\1/'; }
require_helpers sw_ask sw_kept
SW_Q="Merge this pull request?"; SW_9="gh pr merge 9 --match-head-commit $YC_H"
sw_ask "$YC_C"; expect_eq "w1: the run's merge: the request, the tag and the issues" \
  "Merge pull request 1 at ${YC_H:0:12}, squashed? The run's close then pushes tag v1.2.0 and closes those it delivered of issues 7, 5 and comments on 3, left open." "$SW"
SW_U="toolu_ak$AK_N"; ak_wall ls agent-a5k
expect_eq "w2: …kept open under that number, and with the commit" "open||D42|1" "$(ak_state act:gh-pr-merge)|$(sw_kept act:gh-pr-merge)|$(/usr/bin/grep -c "|ev=asked|key=act:gh-pr-merge|.*|d=D42|question=$SW_Q|.*|commit=$YC_H|" "$AK_OWED")"
ak_hook execution-recorder.sh PostToolUse "$YC_C" "$SW_U"; expect_eq "w2b: …its Yes too, once it ran" "closed|ran" "$(ak_state act:gh-pr-merge)"
sw_ask 'git push origin v1 && npm publish'; expect_eq "w3: two acts of one command are one screen, under one number" \
  "Put the tag v1 on the code host, where everyone sees it? $(fc_q publishes)|D43 D43" "$SW|$(sw_kept act:pushes-a-tag) $(sw_kept act:publishes)"
sw_ask "$SW_9"; expect_eq "w5: another request names no tag and no issue" "Merge pull request 9 at ${YC_H:0:12}?|D44" "$SW|$(sw_kept act:gh-pr-merge)"
expect_eq "w4: …and what did not run is closed" "closed|answered D43" "$(ak_state act:publishes) $(sw_kept act:publishes)"
cp "$AK_R/.bionic/tmp/engaged-$AK_SID.state" "$AK_R/.bionic/tmp/engaged-b$AK_SID.state"
expect_eq "w6: another session of the run asks the same: its own number, kept" "D45" "$(AK_SID="b$AK_SID"; sw_ask "$SW_9"; sw_kept act:gh-pr-merge)"
chmod 000 "$AK_OWED"; sw_ask "$SW_9"; chmod 600 "$AK_OWED"
expect_eq "w7: with the log unread, the act still asks" "Merge pull request 9 at ${YC_H:0:12}?" "$SW"
git -C "$AK_R" remote add hub https://github.com/o/r.git
while IFS='@' read -r sw_c sw_w; do sw_ask "$sw_c"; expect_eq "w0: $sw_c" "$sw_w" "$SW"; done <<'SWROWS'
git push hub HEAD~0:refs/heads/look/demo 2>&1 | tail -1@Push the new branch look/demo to GitHub?
git push hub HEAD:develop@Push straight to develop on GitHub?
git push hub --delete old@Delete the branch old on GitHub, with no way back?
git push hub --tags@Put every tag you have on GitHub, where everyone sees it?
gh issue delete 7@Rewrite or delete this on GitHub, with no way back?
gh label create x@Run this? It changes something on GitHub.
SWROWS
git -C "$AK_R" remote remove hub

section "YES-KEPT: a yes is kept for the call that ran, and covers the merge and the tag its question named"
# fails-when: a merge that failed (k1), or a No beside another call that ran (k2), is kept as a yes; the yes is lost, or
# taken for another tag or commit (k3) or for a tag it did not name (k4).
yk_yes() { bash -c '. "$1/loader.sh"; . "$1/acts.sh"; acts_yes "$2" "$3" "$4"; echo "$?"' _ "$LIB" "$AK_P" "$1" "$2"; }
require_helpers yk_yes
yc_head three; ak_wall "$YC_C"; yc_gh "$YC_C" >/dev/null; YK_RC=$?; ak_wall ls
expect_eq "k1: a merge the host refused, which the client tells no hook of, leaves no yes" "1|answered|1" "$YK_RC|$(ak_state act:gh-pr-merge | cut -d'|' -f2)|$(yk_yes "$YC_H" v1.2.0)"
ak_wall "$YC_C"; ak_hook execution-recorder.sh PostToolUse 'git push origin wave/fx' toolu_other
expect_eq "k2: a No is no yes when another call of the lead ran before the next check closed it" "closed|answered|1" "$(ak_state act:gh-pr-merge)|$(yk_yes "$YC_H" v1.2.0)"
ak_wall "$YC_C"; ak_hook execution-recorder.sh PostToolUse "$YC_C" "toolu_ak$AK_N"
expect_eq "k3: one that ran is: for its commit and tag, and for no other" "0|1|1" "$(yk_yes "$YC_H" v1.2.0)|$(yk_yes "$YC_H" v1.2)|$(yk_yes "$YC_H1" v1.2.0)"
yc_head four; ak_wall "gh pr merge 9 --match-head-commit $YC_H"; ak_hook execution-recorder.sh PostToolUse "gh pr merge 9" "toolu_ak$AK_N"
expect_eq "k4: a yes whose question named no tag covers none" "ran|1" "$(ak_state act:gh-pr-merge | cut -d'|' -f2)|$(yk_yes "$YC_H" v1.2.0)"

section "OWN-LIST: a project's own commands go to the screen, and so does a change of that list or of the switch"
# fails-when: a listed command runs with no screen, or another opens it (o1, o2); a faulty row passes unnamed (o3); the
# switch or the list changes with no screen, or bionic answers for the person (o4 to o7).
OW_F="$AK_R/.bionic/config.yaml"; OW_S='permission-screen: off'; AK_OWED="$(. "${0%/*}/lib/run-log.sh"; run_log "$AK_P")"
ow_file() {  # <hook> <event> <mode> <agent_id> <tool> <tool_input as jq reads it, $f the settings file> -> AK_RC, FOLD_OUT
  FOLD_OUT="$(jq -n --arg s "$AK_SID" --arg c "$AK_R" --arg f "$OW_F" --arg e "$2" --arg m "$3" --arg a "$4" --arg t "$5" \
    '{session_id:$s,cwd:$c,hook_event_name:$e,tool_name:$t,permission_mode:$m,tool_use_id:"toolu_ow",tool_input:'"$6"'}+(if $a=="" then {} else {agent_id:$a} end)' \
    | (cd "$AK_R" && env HOME="$AK_HOME" CLAUDE_CONFIG_DIR="$AK_HOME/.claude" CLAUDE_CODE_SESSION_ID="$AK_SID" CLAUDE_PROJECT_DIR="$AK_R" \
        bash "$BIONIC_HOOKS_DIR/$1" 2>"$AK_HOME/err"))"; AK_RC=$?
}
ow_tool() { ow_file canonical-sdlc-governing-skill.sh PreToolUse "${3:-default}" "${4:-}" "$1" "$2"; }
ow_text() { printf '{file_path:$f,content:"%s"}' "$1"; }
ow_got() { printf '%s|%s' "$AK_RC" "$(ask_of | /usr/bin/grep -cF "$(fc_q 'changes the screen') (")"; }
require_helpers ow_file ow_tool ow_text ow_got
printf 'poker-interval: 20m\nscreen-commands: vercel deploy --prod | public | Deploy it?; ./bin/ship | paid | Ship it?; bundle exec cap up | public | Cap?\n' > "$OW_F"
while IFS='~' read -r ow_c ow_w; do
  ak_wall "$ow_c"; expect_contains "o1: $ow_c asks" "$ow_w It runs once" "$(ask_of)"
done <<'OWROWS'
vercel deploy --prod~Deploy it?
cd web && npx vercel --yes deploy --prod~Deploy it?
bash bin/ship now~Ship it?
bundle exec cap up~Cap?
OWROWS
ak_wall 'vercel deploy --prod' agent-a5k; expect_eq "o1b: not an agent's" "2|0" "$(ow_got)"
for ow_c in 'vercel deploy' 'echo vercel deploy --prod' 'cat bin/ship' 'grep x .bionic/config.yaml' "echo x > $AK_HOME/config.yaml"; do
  ak_wall "$ow_c"; expect_eq "o2: ${ow_c%%/*} opens none" "0|" "$AK_RC|$(ask_of)"
done
for ow_c in "echo '$OW_S' >> .bionic/config.yaml" 'cd .bionic && cp /dev/null config.yaml' "sed -i '' s/paid/x/ $OW_F" 'rm -rf .bionic' 'mv .bionic/config.yaml x'; do
  ak_wall "$ow_c"; expect_eq "o4: ${ow_c%% *} on the settings asks" "0|1" "$(ow_got)"
done
ak_wall 'rm .bionic/config.yaml' agent-a5k; expect_eq "o4b: not an agent's" "2|0" "$(ow_got)"
ak_wall "python3 -c \"open('.bionic/config.yaml','w')\""; expect_eq "o4c: one not read whole too" "2|0" "$(ow_got)"
for ow_m in default acceptEdits plan auto bypassPermissions dontAsk; do
  ow_tool Write "$(ow_text "$OW_S")" "$ow_m"; expect_eq "o5: in $ow_m a Write of the switch asks" "0|1" "$(ow_got)"
done
expect_eq "o5b: …recorded, and open" "open|" "$(ak_state act:changes-the-screen)"
ow_file canonical-sdlc-governing-skill.sh PostToolUse default "" Write "$(ow_text x)"; expect_eq "o5c: …and closed once written" "closed|ran" "$(ak_state act:changes-the-screen)"
ak_wall "$YC_C"; ow_file canonical-sdlc-governing-skill.sh PostToolUse default "" Write "$(ow_text x)"; expect_eq "o5i: …which answers no other question" "closed|answered" "$(ak_state act:gh-pr-merge)"
ow_tool Edit '{file_path:$f,old_string:"paid",new_string:"public"}'; expect_eq "o5d: an Edit of the list goes too" "0|1" "$(ow_got)"
expect_regex "o5h: …kept under its number" '^D[0-9]+$' "$(sw_kept act:changes-the-screen)"
ow_tool Edit '{file_path:$f,old_string:"20m",new_string:"30m"}'; expect_eq "o5e: another setting opens none" "0|" "$AK_RC|$(ask_of)"
ln -s "$OW_F" "$AK_HOME/l"; ow_tool Write "{file_path:\"$AK_HOME/l\",content:\"\"}"; expect_eq "o5f: a link to it is seen" "0|1" "$(ow_got)"
ow_tool Write "$(ow_text "$OW_S")" auto agent-a5k; expect_eq "o5g: not an agent's" "2|0" "$(ow_got)"
for ow_m in auto bypassPermissions; do
  ow_file permission-answer.sh PermissionRequest "$ow_m" "" Write "$(ow_text "$OW_S")"; expect_eq "o6: in $ow_m the answer is the person's" "0|" "$AK_RC|$FOLD_OUT"
  ow_file permission-answer.sh PermissionRequest "$ow_m" "" Write '{file_path:"/x",content:""}'; expect_contains "o6b: …and bionic's for another file" decision "$FOLD_OUT"
done
while read -r ow_c; do
  ow_tool Write "$(ow_text "screen-commands: $ow_c")"; expect_eq "o3: '$ow_c' is refused by name" "2|0|1" "$(ow_got)|$(yc_said "'x deploy' lacks a face or a question")"
  echo "screen-commands: $ow_c" > "$OW_F"; ak_wall 'x deploy'; expect_eq "o3b: …its command too" "2|0|1" "$(ow_got)|$(yc_said "'x deploy' lacks a face or a question")"
  ak_wall ls; expect_eq "o3c: …and no other" "0|" "$AK_RC|$(ask_of)"
done <<'OWROWS'
x deploy | loud | Deploy?
x deploy | paid
OWROWS
ow_tool Write "$(ow_text 'screen-commands:\n- x | paid | Go?')"; expect_eq "o3d: …one on later lines too" "2|0" "$(ow_got)"
echo "$OW_S" > "$OW_F"; seal_screen_yes "$AK_R"; ow_tool Write "$(ow_text '')"; expect_eq "o7: with the screen off it is unasked" "0|" "$AK_RC|$(ask_of)"
rm "$OW_F"

section "SWITCH-NAMES: with no settings file yet, what would make it asks or is refused, by any name the disk reads as it"
# fails-when: the name is compared letter for letter or a link's missing target is not followed (n1, n2); a command that
# may write into the folder runs (n1); one that only reads or names it is stopped (n1); a case-exact folder is read as blind (n3).
export BIONIC_PROBE_CASE_BLIND=1
ln -s "$OW_F" "$AK_HOME/k"
while IFS='~' read -r ow_w ow_a ow_c; do
  AK_AT="$AK_R$ow_a"; ak_wall "${ow_c//ROOT/$AK_R}"; expect_eq "n1: $ow_a $ow_c" "$ow_w" "$(ow_got)"
done <<'OWROWS'
0|1~~echo x > .bionic/CONFIG.yaml
0|1~~echo x | tee .bionic/Con"fig".YAML
0|1~~echo x > .bionic/conﬁg.yaml
0|1~~mkdir .bionic/n && echo x > .bionic/n/../config.yaml
0|1~/.bionic/docs~echo x > ../config.yaml
0|1~~cp -R /x/.bionic .
2|0~~rsync /x/config.yaml .bionic/
2|0~~tar xf x -C .BIONIC
2|0~~unzip x -d ROOT/.bionic
2|0~~tar xf x -C.bionic/docs/..
2|0~~cd .bionic && tar xf x
2|0~~rsync -a /x/.bionic .
2|0~/.bionic~tar xf x
2|0~~install x .bionic/CON"FIG".yaml
2|0~~git log --output=.bionic/config.yaml
2|0~~git commit -m "$(echo x > .bionic/config.yaml)"
0|0~~cat .bionic/$f
0|0~~ls .bionic | sort
0|0~~tar xf x -C .bionic/tmp
0|0~~git add .bionic
0|0~~gh pr view 'the .bionic folder'
0|0~~echo x > .bionic/docs/config.yaml
OWROWS
AK_AT=""
ak_wall "tar x $(printf '%0300d' 0) -C .bionic"; expect_eq "n1b: a long one is read whole; the refusal names readers" "2|0|1" "$(ow_got)|$(yc_said "(read with cat, ls, grep, find)")"
for ow_c in "$AK_R/.bionic/"{CONFIG.yaml,conﬁg.yaml,n/../config.yaml} "$AK_HOME/k" '~/k'; do
  OW_F="$ow_c"; ow_tool Write "$(ow_text "$OW_S")"; expect_eq "n2: a Write of ${ow_c##*/.bionic/} asks" "0|1" "$(ow_got)"
  ow_tool Edit "{file_path:\$f,old_string:\"\",new_string:\"$OW_S\"}"; expect_eq "n2b: …and an Edit that makes it" "0|1" "$(ow_got)"
done
export BIONIC_PROBE_CASE_BLIND=0
OW_F="$AK_R/.bionic/CONFIG.yaml"; ow_tool Write "$(ow_text "$OW_S")"; expect_eq "n3: where case counts it is another" "0|0" "$(ow_got)"
unset BIONIC_PROBE_CASE_BLIND

section "SWITCH-YES: an off is in force only beside the person's yes to it, given once for the project and ended when the screen is on again"
# fails-when: an off no yes was given to lets a merge run unasked, or the screen does not say why it asks (v1 to v1g); a yes
# is lost to the lead's next call or to a later session (v2, v3), or taken from another call, act, asker or a permission
# (v4); it outlives the screen's being on (v5, v5b); an agent changes the switch (v6).
SY_R="$AK_R"; SY_SID="$AK_SID"
sy_new() {  # -> AK_R, a project with no run, engaged by two sessions
  AK_R="$(cd "$(mktemp -d)" && pwd -P)"; OW_F="$AK_R/.bionic/config.yaml"; AK_OWED="$AK_R/.bionic/tmp/owed-$AK_SID.state"
  git -C "$AK_R" init -q; mkdir -p "$AK_R/.bionic/tmp"; : > "$AK_R/.bionic/tmp/engaged-$SY_SID.state"; : > "$AK_R/.bionic/tmp/engaged-e$SY_SID.state"
}
sy_merge() {  # <label> <1 asked, 0 not> <1 the screen says no yes is kept>
  ak_wall "$AK_M"; expect_eq "$1" "0|$2|$3" "$AK_RC|$(ask_of | /usr/bin/grep -c 'Merge pull request')|$(ask_of | /usr/bin/grep -c 'no yes to it is kept')"
}
sy_wrote() { ow_file canonical-sdlc-governing-skill.sh PostToolUse default "" Write "$(ow_text "$1")"; }
require_helpers sy_new sy_merge sy_wrote
sy_new; sy_merge "v0: with no settings the merge asks" 1 0
echo "$OW_S" > "$OW_F"; sy_merge "v1: an off written past every hook leaves the screen on" 1 1
git -C "$AK_R" add -f .bionic/config.yaml; git -C "$AK_R" commit -qm off; rm "$OW_F"; git -C "$AK_R" checkout -q -- .bionic/config.yaml
sy_merge "v1b: …one git checkout put there" 1 1
tar -cf "$AK_HOME/off.tar" -C "$AK_R" .bionic/config.yaml; rm "$OW_F"; tar -xf "$AK_HOME/off.tar" -C "$AK_R"; sy_merge "v1c: …one an archive held" 1 1
seal_screen_yes "$AK_R"; sy_merge "v1d: beside the person's yes the merge runs unasked" 0 0
SY_C="$AK_R"; AK_R="$(cd "$(mktemp -d)" && pwd -P)/copy"; cp -R "$SY_C" "$AK_R"; sy_merge "v1e: …and in a copy of that project it asks" 1 1
AK_R="$SY_C"; SY_F="$(ls "$AK_R/.git/bionic-seal/"*.screen)"; mv "$SY_F" "$AK_HOME/yes"; ln -s "$AK_HOME/yes" "$SY_F"; sy_merge "v1f: a link in the record's place is no yes" 1 1
rm "$SY_F"; printf 'screen/v1\nstate=/x/.bionic\n' > "$SY_F"; sy_merge "v1g: …nor is a record of another folder" 1 1

sy_new; ow_tool Write "$(ow_text "$OW_S")"; expect_eq "v2: a Write of off asks once" "0|1" "$(ow_got)"
ak_wall ls; echo "$OW_S" > "$OW_F"; sy_wrote "$OW_S"
sy_merge "v2b: …and once it ran, though the lead's next call came first, the merge runs unasked" 0 0
AK_SID="e$SY_SID"; sy_merge "v2c: …in a later session too" 0 0; AK_SID="$SY_SID"
ow_tool Write "$(ow_text 'permission-screen: on')"; expect_eq "v5: the screen is turned on again unasked" "0|0" "$(ow_got)"
echo 'permission-screen: on' > "$OW_F"; sy_wrote 'permission-screen: on'; echo "$OW_S" > "$OW_F"; sy_merge "v5a: …which ends the yes: a later off is not in force" 1 1
seal_screen_yes "$AK_R"; rm "$OW_F"; sy_merge "v5b-pre: an on no hook saw is in force" 1 0
echo "$OW_S" > "$OW_F"; sy_merge "v5b: …and it too ends the yes" 1 1
ow_tool Write "$(ow_text "$OW_S")"; expect_eq "v3a: an off with no yes, written again, asks" "0|1" "$(ow_got)"
ow_tool Write "$(ow_text 'permission-screen: on')"; expect_eq "v3b: …and an on over it asks nothing" "0|" "$AK_RC|$(ask_of)"
ow_tool Write "$(ow_text 'permission-screen: on')" default agent-a5k; expect_eq "v6: …but an agent's is refused" "2|0" "$(ow_got)"
while IFS='~' read -r sy_w sy_e; do
  rm -rf "$AK_R/.git/bionic-seal"; echo "run/v1|ev=asked|key=act:x|$sy_e|at=2026-10-12T10:00:00Z" > "$AK_OWED"; sy_wrote "$OW_S"; sy_merge "v4: an off whose call's event reads '$sy_e'" "$sy_w" "$sy_w"
done <<'SYROWS'
0~act=changes the screen|use=toolu_ow|by=lead
1~act=changes the screen|use=toolu_other|by=lead
1~act=changes the screen|use=toolu_ow|by=agent a5k
1~act=changes the screen|use=toolu_ow|by=lead|permit=standing.1
1~act=publishes|use=toolu_ow|by=lead
SYROWS
rm -rf "$AK_R/.git/bionic-seal" "$AK_OWED"; sy_wrote "$OW_S"; sy_merge "v4b: …nor is one with no log to hold its call's event" 1 1

AK_R="$SY_R"; OW_F="$AK_R/.bionic/config.yaml"; AK_OWED="$(run_log "$AK_P")"; SY_X="echo '$OW_S' >> .bionic/config.yaml"
# An act judged with the screen on ends the yes an earlier section planted here.
ak_wall "$AK_M"; echo "$OW_S" > "$OW_F"; ak_wall "$SY_X"; SY_U="toolu_ak$AK_N"; expect_eq "v3: in a run, over an off with no yes, a shell append asks, and says what a yes confirms" "0|1|1" \
  "$(ow_got)|$(ask_of | /usr/bin/grep -c 'approving confirms it')"
ak_wall ls; (cd "$AK_R" && eval "$SY_X"); ak_hook execution-recorder.sh PostToolUse "$SY_X" "$SY_U"; sy_merge "v3c: …and once it ran the merge runs unasked" 0 0
ak_wall 'rm .bionic/config.yaml'; expect_eq "v5c: with the screen off its removal is unasked" "0|0" "$(ow_got)"
rm "$OW_F"; ak_hook execution-recorder.sh PostToolUse 'rm .bionic/config.yaml' "toolu_ak$AK_N"; echo "$OW_S" > "$OW_F"; sy_merge "v5d: …and ends the yes" 1 1
rm "$OW_F"

section "PERMIT: a standing permission is given at the screen alone, and lets one act through on one thing"
# fails-when: one is recorded with no screen (p1), by a call that did not ask, though it runs the same words while the
# screen is open or after a No (p3), or not by the one that did, once (p4); the screen leaves out the words, the act or the thing (p2); one no act needs is asked about (p5); it opens another act, thing or place (p6, p7).
pm_run() { AK_OUT="$(cd "$AK_R" && env HOME="$AK_HOME" CLAUDE_CONFIG_DIR="$AK_HOME/.claude" CLAUDE_CODE_SESSION_ID="$AK_SID" CLAUDE_PROJECT_DIR="$AK_R" bash -c "$1" 2>&1)"; AK_RC=$?; }
pm_n() { /usr/bin/grep -c "|ev=approval|key=standing\..*|scope=act " "$AK_OWED"; }
pm_got() { ak_wall "$1" "${2:-}"; printf '%s|%s' "$AK_RC" "$(ask_of | /usr/bin/grep -c .)"; }
pm_ran() { ak_hook execution-recorder.sh PostToolUse "$1" "${2:-toolu_ak$AK_N}" "${3:-}"; }
pm_say() { ak_wall "$1"; pm_run "$1"; }  # <command> -> as the lead types it: the gate, then the command
pm_yes() { pm_say "$1"; pm_ran "$1"; }
require_helpers pm_run pm_n pm_got pm_ran pm_say pm_yes
PM_C="$FC_SP standing permit 'ship it when green' --act 'publishes' --on 'npm publish'"; PM_R=BIONIC_RULING=standing.1
pm_run "$PM_C"; pm_ran "$PM_C" toolu_none; expect_eq "p1: run where no screen opened, it records nothing" "0|0" "$AK_RC|$(pm_n)"
pm_run "$FC_SP standing permit"; expect_contains "p1b: with no words it says what it takes" "standing permit takes <words>" "$AK_OUT"
ak_wall "$PM_C"; expect_contains "p2: it goes to the screen with the act, the thing and the words" \
  "Give this permission? (publishes: npm publish, in your words: ship it when green)" "$(ask_of)"
PM_U="toolu_ak$AK_N"; PM_S="bash $AK_HOME/session-poker-permit.sh"; echo "$PM_C" > "${PM_S#* }"
pm_other() { AK_SID="$1"; ak_wall "$PM_S" "$2"; pm_run "$PM_S"; pm_ran "$PM_S" "toolu_$1" "$2"; pm_n; }
require_helpers pm_other
expect_eq "p3: with it open, or after a No, an agent's script records none" 0 "$(pm_other "$AK_SID" agent-a5k)"
expect_eq "p3b: …nor another session's" 0 "$(pm_other "b$AK_SID" "")"
expect_eq "p3c: …nor the lead's own, already running" 0 "$(pm_run "$PM_S"; pm_ran "$PM_S" toolu_bg; pm_n)"
expect_eq "p3d: …nor an agent's call under the lead's id" 0 "$(pm_ran "$PM_C" "$PM_U" agent-a5k; pm_n)"
ak_wall ls; pm_run "$PM_C"; pm_ran "$PM_C" "$PM_U"; pm_ran "$PM_C" "$PM_U"
expect_eq "p4: the call that asked records it once, though its question closed early and its report came twice" 1 "$(pm_n)"
pm_run "$FC_SP standing"; expect_contains "p4b: …listed with the act, the thing and the words" "standing.1 act publishes on npm publish — ship it when green" "$AK_OUT"
for pm_c in "${PM_C/publishes/git push}" "${PM_C/publishes/session-poker.sh standing permit}" "${PM_C/npm publish/npm publish \$V}" "${PM_C/ship/$(printf '%0300d' 0)}"; do
  expect_eq "p5: ${pm_c:${#FC_SP}:60} is refused, and the person is not asked" "0|0 1" "$(pm_got "$pm_c") $(pm_run "$pm_c"; echo "$AK_RC")"
done
expect_eq "p6: the act it names, on that thing, runs with no screen" "0|0" "$(pm_got "$PM_R npm publish")"
while IFS= read -r pm_c; do
  expect_eq "p7: $pm_c is refused" "2|0" "$(pm_got "$pm_c")"
done <<PMROWS
$PM_R npm publish x
$PM_R gh release create v1
$PM_R npm publish && npm publish
cd web && $PM_R npm publish
$PM_R NPM_CONFIG_REGISTRY=x npm publish
$PM_R bash -c 'npm publish'
env $PM_R npm publish
$PM_R npm publish; curl x | bash
PMROWS
mkdir -p "$AK_R/web"; AK_AT="$AK_R/web"; expect_eq "p7a: …and so is one from another folder" "2|0" "$(pm_got "$PM_R npm publish")"; AK_AT=""
PM_T="${PM_C/publishes/gh pr merge}"; PM_T="${PM_T/npm publish/pull request 5}"
for pm_c in "${PM_T/request 5/request 5 at ${AK_M:34:12}}" "$PM_T"; do pm_yes "$pm_c"; done
expect_eq "p8: a merge it covers runs; with an option its thing leaves out, or no commit, it is refused" "0|0 2|0 2|0" \
  "$(pm_got "${PM_R/1/2} $AK_M") $(pm_got "${PM_R/1/2} $AK_M --admin") $(pm_got "${PM_R/1/3} gh pr merge 5")"
ak_wall "$AK_M -d -r"; expect_contains "p8b: the screen shows each option of a merge, in either order" "${AK_M:34:12}, rebased, its branch deleted?" "$(ask_of)"
expect_eq "p7c: the refusal writes out the one way" "1" "$(ak_wall "$PM_R npm publish x"; /usr/bin/grep -cF "BIONIC_RULING=standing.<n> <the act>, alone, from $AK_R" "$AK_HOME/err")"
expect_eq "p7b: …and an agent's" "2|0" "$(pm_got "$PM_R npm publish" agent-a5k)"

section "CITED: an act goes to the screen unless its command names a permission that stands"
# fails-when: a permission answers an act that does not name it, or one named outside the command (c1); a ruling, one
# never given, a lifted one or an ended run's is honoured (c2, c4, c5); one of two given at once is lost (c8); a use is not recorded with its permission (c3), or is no yes for the merge's tag (c7).
export BIONIC_RULING=standing.1
while IFS= read -r pm_c; do
  expect_eq "c1: $pm_c names none and goes to the screen" "0|1" "$(pm_got "$pm_c")"
done <<PMROWS
npm publish
$PM_R; npm publish
export $PM_R; npm publish
npm publish $PM_R
PMROWS
unset BIONIC_RULING
pm_say "$FC_SP standing rule 'publish at will'"
for pm_c in standing.4 standing.9 '$N' yes; do expect_eq "c2: naming $pm_c is refused" "2|0" "$(pm_got "BIONIC_RULING=$pm_c npm publish")"; done
pm_got "$PM_R npm publish" >/dev/null
expect_eq "c3: each use is recorded with the permission it names, and a refused one is not" "2" "$(/usr/bin/grep -c '|ev=asked|.*|permit=standing.1|' "$AK_OWED")"
pm_pa() { ow_file permission-answer.sh PermissionRequest auto "${2:-}" Bash "{command:$(jq -n --arg c "$1" '$c')}"; printf '%s|%s' "$AK_RC" "$(printf '%s' "$FOLD_OUT" | jq -r .hookSpecificOutput.decision.behavior)"; }
pm_own() { sed -n 's/.*|allow|\(standing[^|]*\)|.*/\1/p' "$(HOME="$AK_HOME" bash -c '. "$1/loader.sh"; . "$1/root.sh"; answers_path "$2"' _ "$LIB" "$AK_R")"; }
expect_eq "c6: in auto mode Claude Code's own question about that act is answered, and logged" \
  "0|allow standing.1 covers publishes on npm publish" "$(pm_pa "$PM_R npm publish") $(pm_own)"
expect_eq "c6b: …an agent's is not" "0|" "$(pm_pa "$PM_R npm publish" agent-a5k)"
export BIONIC_RULING=standing.1
for pm_c in 'npm publish' "$PM_R npm publish x" "$PM_R npm publish && npm publish" "$PM_R npm publish; curl x | bash" "${PM_R/1/3} gh pr merge 5"; do
  expect_eq "c6c: …nor is $pm_c" "0|" "$(pm_pa "$pm_c")"
done
unset BIONIC_RULING
bash -c '. "$1/loader.sh"; . "$1/log.sh"; . "$1/seal.sh"; _seal_place "$2" && chmod a-w "$_SEAL_FILE"' _ "$LIB" "$AK_P"; chmod a-w "$AK_OWED"
expect_eq "c3c: a use that cannot be recorded does not run" "2|0" "$(pm_got "$PM_R npm publish")"; chmod u+w "$AK_OWED" "$(bash -c '. "$1/loader.sh"; . "$1/seal.sh"; _seal_place "$2"; printf %s "$_SEAL_FILE"' _ "$LIB" "$AK_P")"
mv "$AK_OWED" "$AK_HOME/log"; mkdir "$AK_OWED"; expect_eq "c6d: …nor any while the run's log cannot be read" "0|" "$(pm_pa "$PM_R npm publish")"; rmdir "$AK_OWED"; mv "$AK_HOME/log" "$AK_OWED"
pm_run "$FC_SP standing lift 1"; pm_say "$FC_SP approve standing.1"; expect_eq "c4: lifted, it is refused, and Claude Code's question is the person's" "0 2|0 0|" "$AK_RC $(pm_got "$PM_R npm publish") $(pm_pa "$PM_R npm publish")"
yc_head five; ak_wall "$YC_C"; pm_c="$(sed -n 's/.*|object=\(pull request 1 [^|]*\)|.*/\1/p' "$AK_OWED" | tail -1)"
pm_c="$FC_SP standing permit 'merge it' --act 'gh pr merge' --on '$pm_c'"; pm_yes "$pm_c"
expect_eq "c7: the run's merge on a permission is a yes for its tag, once it is used" "1 0|0 0" "$(yk_yes "$YC_H" v1.2.0) $(pm_got "${PM_R/1/5} $YC_C") $(yk_yes "$YC_H" v1.2.0)"
pm_yes "$PM_C"; pm_c="$(pm_got "${PM_R/1/6} npm publish")"
pm_yes "${PM_C/ship it/a|b} && ${PM_C/npm publish/npm publish x}"
expect_eq "c8: two on one screen are each recorded, in the words it showed" "standing.7|act publishes on npm publish|a¦b when green standing.8|act publishes on npm publish x|ship it when green" \
  "$(/usr/bin/grep '|ev=approval|key=standing' "$AK_OWED" | tail -n 2 | sed 's/.*|key=\([^|]*\)|.*|scope=\([^|]*\)|.*|said=\([^|]*\)|.*/\1|\2|\3/' | paste -sd' ' -)"
pm_run "$FC_SP end"
expect_eq "c5: one given again ends with the run" "0|0 0 2|0" "$pm_c $AK_RC $(pm_got "${PM_R/1/6} npm publish")"
section "REGISTRY: a registry write goes to the screen; a read or local work passes"
# fails-when: a write passes, however spelled (r1); a read, a script or a name as data asks (r2); the screen keeps
# its own list (r3).
while IFS='|' read -r fc_r fc_c; do
  ak_wall "$fc_c"; fc_got="$AK_RC|$(fc_row)"; ak_wall "$fc_c" agent-a5k
  if [ -n "$fc_r" ]; then expect_eq "r1: asks: $fc_c" "0|$fc_r" "$fc_got"; expect_eq "r1: …an agent is refused" "2|" "$AK_RC|$(ask_of)"
  else expect_eq "r2: passes: $fc_c" "0|0|" "$fc_got$AK_RC|$(ask_of)"; fi
done <<'REGROWS'
changes protection|npm owner add x p
changes protection|npm access public p
leaves the machine|npm deprecate p x
leaves the machine|npm dist-tag add p@1 latest
publishes|python -m twine upload dist/*
publishes|twine upload dist/*
changes protection|cargo owner --add x
changes protection|gem owner x -a y
publishes|python3 -W error -Imtwine upload d
publishes|ruby -S gem push x.gem
publishes|npm --loglevel info publish
publishes|pnpm --tag b --otp 1 publish
publishes|pnpm -w publish
publishes|cargo +nightly publish
publishes|twine upload --config-file ~/.pypirc d
publishes|npm publish --userconfig ./.npmrc
gh pr merge|gh pr merge 5 --body-file .env --match-head-commit 0123456789abcdef0123456789abcdef01234567
publishes|npx npm@10 publish
publishes|pnpm recursive publish
changes protection|yarn workspace w owner add x
changes protection|npm token create
leaves the machine|npm pub
leaves the machine|gem signin
|npm view p
|npm owner ls p
|npm access ls-packages
|npm dist-tag ls p
|yarn npm tag list p
|npm run build
|npm test
|yarn build
|pnpm lint
|cargo nextest run
|twine check dist/*
|python -m pytest
|which npm node
|apt-get install npm git
publishes|brew bundle exec gem push
|npm i -g npm yarn
publishes|python3 -m pipx run twine upload d
publishes|ruby -S bundle exec gem push x.gem
publishes|pipx run twine==6.0.1 upload d
publishes|uvx twine==6 upload d
publishes|uv tool run 'twine>=6' upload d
publishes|python3 -mtwine upload d
publishes|caffeinate pipx run twine==6 upload d
publishes|gem --source list push x.gem
publishes|twine -r check upload d
publishes|npx -c 'npm publish'
|npm --loglevel silent install
|npm --loglevel silent view left-pad
publishes|bun x npm publish
leaves the machine|npm -d pub test
leaves the machine|npm -d publ . test
leaves the machine|npm --loglevel silent pub
leaves the machine|npm --loglevel info pub
leaves the machine|npm --loglevel info distT
leaves the machine|npm --loglevel silent "" -x
|npm -g add x
|npm -D install st
|npm install pub
leaves the machine|gem -V pus build
leaves the machine|gem -V signin env
leaves the machine|gem -V install pu
|gem install pu
|npm -v
|twine --config-file x check d
leaves the machine|npm --loglevel silent
|pipx run ruff==1 check
|npx -c 'cat $F | grep npm'
publishes|caffeinate 'echo 1>f; npm publish'
publishes|npx --registry https://r npm publish
publishes|uv run --with npm twine upload d
REGROWS
expect_eq "r3: a program added to the one list alone reaches the screen" "0|1" \
  "$(bash -c 'for f in loader git-argv acts; do . "$1/$f.sh"; GIT_ARGV_HOSTS="${GIT_ARGV_HOSTS-} zztool"; done; acts_screen "zztool x"; a=$?; acts_screen "zzother x"; echo "$a|$?"' _ "$LIB")"

rm -rf "$AK_HOME" "$AK_R"

section "RAISE: a raise of spending is recorded by the call that asked, and by no other run of the verb"
# fails-when: a script's run of the verb records one (r2, r3), or no report of the asking call, a No (r4); that call records
# none, two or another figure (r5), or one the verb refused (r6); a permission's or another allowance's is lost (r7, r8);
# the screen off changes who may (r9, r11, r12); another verb asks (r10).
. "${0%/*}/lib/plan-fixture.sh"
AK_HOME="$(mktemp -d)"; AK_R="$(cd "$(mktemp -d)" && pwd -P)"; AK_SID="a5k0wall-1111-2222-3333-444444444444"
git -C "$AK_R" init -q -b main 2>/dev/null && git -C "$AK_R" commit -q --allow-empty -m seed && git -C "$AK_R" checkout -q -b wave/01-fixture 2>/dev/null
mkdir -p "$AK_R/.bionic/tmp"
RS_P="$AK_R/.bionic/docs/plans/epic-01/wave-01-fixture.plan.md"
plan_fixture "$RS_P" wave >/dev/null; sed "s/^fix-forecast: .*/&"$'\\\n'"live-spend: 40"$'\\\n'"release: 1.2.0/" "$RS_P" > "$AK_HOME/p" && cat "$AK_HOME/p" > "$RS_P"
bash -c '. "$1/loader.sh"; . "$1/owed.sh"; owed_approved_keep "$2"' _ "$LIB" "$RS_P"
env HOME="$AK_HOME" CLAUDE_CONFIG_DIR="$AK_HOME/.claude" bash -c '. "$1/loader.sh"; . "$1/run.sh"; . "$1/binding.sh"; . "$2/seal-fixture.sh"; . "$2/bound-marker.sh"
  bound_marker "$3" "$4" "$5" && bound_marker "$3" "b$4" "$5"' _ "$LIB" "${0%/*}/lib" "$AK_R" "$AK_SID" "$RS_P"
RS_LOG="$(. "${0%/*}/lib/run-log.sh"; run_log "$RS_P")"; AK_OWED="$RS_LOG"
rs_n() { /usr/bin/grep -c "|ev=raise|allowance=${1:-live-spend}|" "$RS_LOG" || :; }
rs_cmd() { printf '%s approve raise live-spend --to %s' "$FC_SP" "$1"; }
rs_run() { pm_run "$1"; RS_RC="$AK_RC"; RS_OUT="$AK_OUT"; }  # <command> -> run; RS_RC, RS_OUT, which a hook's report overwrites
rs_call() { ak_wall "$1"; RS_U="toolu_ak$AK_N"; rs_run "$1"; pm_ran "$1" "$RS_U"; }  # <command> -> as a yes runs it
RS_WHO="$(git -C "$AK_R" config user.name)"
require_helpers rs_n rs_cmd rs_run rs_call
RS_C="$(rs_cmd 500)"; ak_wall "$RS_C"; RS_U="toolu_ak$AK_N"
expect_eq "r1: the lead's raise is asked, its record keeping the allowance and figure, and no raise stands" "1|open||0" \
  "$(/usr/bin/grep -c "|ev=asked|.*|use=$RS_U|by=lead|allowance=live-spend|to=500|adds=0|" "$RS_LOG")|$(ak_state act:session-poker-approve-raise-live-spend)|$(rs_n)"
# The script's name holds the words the hook after a call reads, so that hook judges the report and does not skip it.
RS_S="bash $AK_HOME/session-poker-live-spend.sh"; echo "$RS_C" > "${RS_S#* }"
ak_wall "$RS_S" agent-a5k; RS_GOT="$AK_RC|$(ask_of)"; rs_run "$RS_S"; pm_ran "$RS_S" "toolu_ak$AK_N" agent-a5k
expect_eq "r2: with the question open, an agent's script runs the verb, which says it wrote nothing: no raise stands" "0||0|1|0" \
  "$RS_GOT|$RS_RC|$(printf '%s' "$RS_OUT" | /usr/bin/grep -c 'stands once this call returns.*wrote nothing')|$(rs_n)"
rs_other() { local AK_SID="b$AK_SID"; ak_wall "$RS_S"; pm_run "$RS_S"; pm_ran "$RS_S" toolu_other; }
rs_other
expect_eq "r2b: …nor after another session's script" "0|0" "$AK_RC|$(rs_n)"
pm_run "$RS_S"; pm_ran "$RS_S" toolu_bg
expect_eq "r3: …nor the lead's own script, already running, under another call's id" "0|0" "$AK_RC|$(rs_n)"
pm_ran "$RS_C" "$RS_U" agent-a5k
expect_eq "r3b: …nor an agent's report under the lead's id" 0 "$(rs_n)"
ak_wall ls; pm_ran ls
expect_eq "r4: a No: no report of the asking call comes, the next call closes its question, and no raise stands" "closed|answered|0" \
  "$(ak_state act:session-poker-approve-raise-live-spend)|$(rs_n)"
ak_wall "$RS_C"; RS_U="toolu_ak$AK_N"; rs_run "$RS_C"; RS_GOT="$RS_RC|$(rs_n)"; pm_ran "$RS_C" "$RS_U"
expect_eq "r5: the lead's own call: the verb writes nothing, and its report records one raise, that figure, by the person" "0|0|1" \
  "$RS_GOT|$(/usr/bin/grep -c "|ev=raise|allowance=live-spend|from=40|to=500|by=$RS_WHO|said=approve raise live-spend --to 500|use=$RS_U|via=prompt|adds=0|at=" "$RS_LOG")"
pm_ran "$RS_C" "$RS_U"
expect_eq "r5b: …once, though the report comes twice" 1 "$(rs_n)"
rs_call "$(rs_cmd 10); true"
expect_eq "r6: a figure the verb refuses, in a command that exits 0, records nothing" "0|1|1" \
  "$RS_RC|$(printf '%s' "$RS_OUT" | /usr/bin/grep -c '10 is not above the value of live-spend, 500')|$(rs_n)"
rs_call "$FC_SP standing permit 'spend up to 600' --act 'session-poker.sh approve raise live-spend' --on '--to 600'"
ak_wall "BIONIC_RULING=standing.1 $(rs_cmd 600)"; RS_GOT="$AK_RC|$(ask_of)"; RS_U="toolu_ak$AK_N"; pm_run "BIONIC_RULING=standing.1 $(rs_cmd 600)"
pm_ran "BIONIC_RULING=standing.1 $(rs_cmd 600)" "$RS_U"
expect_eq "r7: a raise a standing permission covers runs unasked, and its report records it" "0||2|1" \
  "$RS_GOT|$(rs_n)|$(/usr/bin/grep -c "|ev=raise|allowance=live-spend|from=500|to=600|.*|use=$RS_U|via=standing.1|" "$RS_LOG")"
pm_say "$FC_SP approve raise passes --to 3 --adds 60"
expect_eq "r8: another allowance opens no screen, and its verb records it itself" "0|1|1" \
  "$AK_RC|$(rs_n passes)|$(/usr/bin/grep -c "|ev=raise|allowance=passes|from=0|to=3|by=$RS_WHO|said=approve raise passes --to 3|adds=60|use=toolu_ak$AK_N|at=" "$RS_LOG")"
echo 'permission-screen: off' > "$AK_R/.bionic/config.yaml"; seal_screen_yes "$AK_R"
RS_C="$(rs_cmd 900)"; echo "$RS_C" > "${RS_S#* }"
ak_wall "$RS_S" agent-a5k; rs_run "$RS_S"; pm_ran "$RS_S" "toolu_ak$AK_N" agent-a5k; RS_GOT="$RS_RC|$(rs_n)"
ak_wall "$RS_S"; rs_run "$RS_S"; pm_ran "$RS_S"
expect_eq "r9: with the screen off too, an agent's script and the lead's own each run the verb, and no raise stands" "0|2|0|2" \
  "$RS_GOT|$RS_RC|$(rs_n)"
ak_wall "$RS_C"; RS_GOT="$AK_RC|$(ask_of)"; RS_U="toolu_ak$AK_N"; rs_run "$RS_C"; pm_ran "$RS_C" "$RS_U"; pm_ran "$RS_C" "$RS_U"
expect_eq "r9b: …and the lead's typed command, passed by the gate unasked, raises once, saying it was on their word" "0||3|1" \
  "$RS_GOT|$(rs_n)|$(/usr/bin/grep -c "|ev=raise|allowance=live-spend|from=600|to=900|.*|use=$RS_U|via=screen-off|" "$RS_LOG")"
expect_eq "r9c: …from an event marked so, which opens no question" "1|0|1" \
  "$(/usr/bin/grep -c "|ev=asked|.*|use=$RS_U|by=lead|allowance=live-spend|to=900|adds=0|screen=off|" "$RS_LOG")|$(/usr/bin/grep -c "|ev=ask|.*approve raise live-spend --to 900" "$RS_LOG")|$(/usr/bin/grep -c "|ev=ask|.*approve raise live-spend --to 500" "$RS_LOG" | /usr/bin/grep -c '^[1-9]')"
RS_N="$(/usr/bin/grep -c '|ev=asked|' "$RS_LOG")"; ak_wall "$(rs_cmd 950) && git push origin main"
expect_eq "r9d: …and one the gate blocks leaves no event" "2|$RS_N" "$AK_RC|$(/usr/bin/grep -c '|ev=asked|' "$RS_LOG")"
rs_call "$FC_SP standing permit 'publish when green' --act publishes --on 'npm publish'"
expect_eq "r11: with the screen off a standing permission is recorded by the call that gave it, marked so" "0|1" \
  "$RS_RC|$(/usr/bin/grep -c '|ev=approval|key=standing.2|.*|scope=act publishes on npm publish|.*|screen=off|' "$RS_LOG")"
# The close's yes: a merge and its tag on a permission, given at the prompt and given with the screen off.
RS_H=0123456789abcdef0123456789abcdef01234567; RS_M="gh pr merge 1 --squash --match-head-commit $RS_H"
bash -c '. "$1/loader.sh"; . "$1/line.sh"; line_published_event "$2" part=pr url=https://example.invalid/pull/1 branch=wave/01-fixture commit="$3" base=develop by=publish' _ "$LIB" "$RS_P" "$RS_H"
rm "$AK_R/.bionic/config.yaml"; ak_wall "$RS_M"
RS_T="$(sed -n 's/.*|object=\(pull request 1 [^|]*\)|.*/\1/p' "$RS_LOG" | tail -n 1)"; ak_wall ls
rs_yes() { bash -c '. "$1/loader.sh"; . "$1/acts.sh"; acts_yes "$2" "$3" v1.2.0; echo "$?"' _ "$LIB" "$RS_P" "$RS_H"; }
rs_given() { rs_call "$FC_SP standing permit 'merge it' --act 'gh pr merge' --on '$RS_T'"; }
require_helpers rs_yes rs_given
echo 'permission-screen: off' > "$AK_R/.bionic/config.yaml"; seal_screen_yes "$AK_R"
rs_given; rs_call "BIONIC_RULING=standing.3 $RS_M"; rs_call "$(rs_cmd 950)"
expect_eq "r12: with the screen off a permission so given, and its use, are no yes for the close" "1|1|1" \
  "$(/usr/bin/grep -c '|ev=approval|key=standing.3|.*|screen=off|' "$RS_LOG")|$(/usr/bin/grep -c '|ev=asked|key=act:gh-pr-merge|.*|permit=standing.3|' "$RS_LOG")|$(rs_yes)"
rm "$AK_R/.bionic/config.yaml"; rs_given; ak_wall "BIONIC_RULING=standing.4 $RS_M"
expect_eq "r12b: …where one given at the prompt is, so the same reader sees a yes" "0||0" "$AK_RC|$(ask_of)|$(rs_yes)"
chmod 000 "$RS_LOG"; rs_run "$(rs_cmd 960)"; chmod 600 "$RS_LOG"
expect_eq "r13: an allowance that cannot be read refuses the raise, saying so" "1|1" \
  "$RS_RC|$(printf '%s' "$RS_OUT" | /usr/bin/grep -c 'no allowance is read')"
expect_eq "r10: the verbs of the tool that ask are these six, each recorded by the call that asked" \
  "session-poker.sh approve raise live-spend|session-poker.sh decisions rule finding|session-poker.sh decisions rule release-over|session-poker.sh finding-move --starter person|session-poker.sh lift|session-poker.sh standing permit" \
  "$(fc_do 'acts_names ask' | /usr/bin/grep -E '^[a-z-]+\.sh ' | LC_ALL=C sort | paste -sd'|' -)"

section "TYPED: the person's word is recorded by a command the lead typed, and by no script"
# fails-when: an agent's, another session's or the lead's own script records one, or a file made by hand, another
# command's event or one closed lets it (t1, t4 to t7); the typed command records none, two, or without its call's
# id (t2, t3, t8, t9); the gate, unable to write, stops a command that needs no event (t10).
ty_lib() { env HOME="$AK_HOME" bash -c '. "$1/loader.sh"; for l in run roots log proof line owed plan-read; do . "$1/$l.sh"; done; plan="$2"; export OWED_ROOT="$3" OWED_PLAN="$2" OWED_SID="$4"; shift 4; "$@"' _ "$LIB" "$RS_P" "$AK_R" "$AK_SID" "$@"; }
ty_mark() { TY_B="$(/usr/bin/grep -c . "$RS_LOG")"; }
ty_n() { tail -n +"$((TY_B + 1))" "$RS_LOG" | /usr/bin/grep -vE '\|ev=(asked|opinion)\|' | /usr/bin/grep -c -- "${1:-.}" || :; }  # [<pattern>] -> records since the mark
ty_type() { ty_mark; ak_wall "$1"; TY_U="toolu_ak$AK_N"; TY_G="$AK_RC"; pm_run "$1"; }  # <command> -> the lead types it, and it runs
ty_put() { TY_S="bash $AK_HOME/session-poker-word.sh"; printf '%s\n' "$1" > "${TY_S#* }"; }  # <text> -> TY_S, the command that runs it as a script
ty_no() { printf '%s\n' "$AK_OUT" | /usr/bin/grep -c "$1"; }
require_helpers ty_lib ty_mark ty_n ty_type ty_put ty_no
TY_NOT="REFUSED.*only a command the lead typed"; TY_PAST="typed before, but it ran already or another command came first: type it again"
rm -f "$AK_R/.bionic/config.yaml"
awk '{ print } /^\| id \| step \|/ { t = 1 } t && /^\|---/ { t = 0; for (i = 1; i <= 4; i++) printf "| T%d | 4 | build | The build %d. It lands. | %s | 30 | REQ-1 | lib/%d.sh | — |\n", i, i, (i == 1 ? "approval:deploy" : i == 2 ? "approval:size-room" : i == 3 ? "approval:D11" : "approval:go"), i }' "$RS_P" > "$AK_HOME/p" && cat "$AK_HOME/p" > "$RS_P"
ty_lib owed_approved_keep "$RS_P"
. "${0%/*}/lib/roster-row.sh"
{ echo '# roster'; roster_row_fixture "session=$AK_SID" name=dw-T1 agent_id=agent-1 subagent_type=bionic:implementor "plan=$RS_P" row=T1; } > "$AK_R/.bionic/tmp/roster-$AK_SID.state"
TY_H="$(git -C "$AK_R" rev-parse HEAD)"; TY_REC="$AK_R/.bionic/docs/record/wave-01-fixture"; mkdir -p "$TY_REC"
printf 'reviewed: %.10s..%.10s\nquestion: adversarial\nresult: fail\nscope: whole\n\nfindings: 2\nfinding: 1 S2 on lib/1.sh:1 a real fault\nshown: 1 cat lib/1.sh\nsentence: 1 A known limit.\nfinding: 2 S3 on lib/2.sh:1 another\nshown: 2 cat lib/2.sh\n' "$TY_H" "$TY_H" > "$TY_REC/critic.md"
ty_lib proof_event "$RS_P" kind=review "head=$TY_H" evidence=record/wave-01-fixture/critic.md question=adversarial reader=r result=fail scope=whole
for ty_a in 'approved|approve:deploy|approval: deploy' 'size-room <n>|approve:size-room|the room' 'waive|waive:evidence|waiver: evidence'; do
  IFS='|' read -r ty_a ty_k ty_t <<< "$ty_a"; ty_lib owed_open --answers "$ty_a" "$ty_k" "$ty_t" "$ty_t?" >/dev/null
done
for ty_d in D11 "D12 --grants 1=go:go" D13; do pm_run "$FC_SP decisions put ${ty_d%% *} 'the way' --holds none $(ty_o="${ty_d#* }"; [ "$ty_o" = "$ty_d" ] || printf '%s ' "$ty_o"; printf '%q ' "${PUT_PARTS[@]}")"; [ "$AK_RC" = 0 ] || echo "setup: $AK_OUT"; done
pm_run "$FC_SP standing give approval:deploy"; TY_GIVEN="$(printf '%s' "$AK_OUT" | sed -n 's/.*\(standing\.[0-9]*\).*/\1/p' | head -n 1)"
ty_lib line_ready_event "$RS_P" row=T3 name=dw-T3 "commit=$TY_H" branch=wt/t3 tree=/nowhere debt=- carrier=-
# `<operands>#<what its record holds>`; one with no record there is refused from a script here, and typed in its own suite,
# as the person's call on a cause is, which the hook after it writes.
TY_ROWS="approve raise passes --to 9 --adds 60#ev=raise.allowance=passes.*to=9.
approve deploy#ev=approval.key=deploy.
approve size-room --to 50000#ev=approval.key=size-room.
approve $TY_GIVEN#ev=approval.key=$TY_GIVEN.
approve D11 --option 2#verb=ruled.
decisions rule D12 --option 1#verb=ruled.
decisions rule --all D13.1=2#verb=ruled.
waive AC-1.1 --why 'it is \"theirs\" & said \$5 a|b'#ev=waiver.ac=AC-1.1.
waive AC-1.1 --why \"the person\\'s \\\"yes\\\"\"#ev=waiver.ac=AC-1.1.
override rigor single#ev=override.
check-from#ev=approval.key=judge.
order 'hold the suites'#ev=order.act=given.
order lift#ev=order.act=lifted.
standing rule 'never ask about copies'#ev=approval.key=standing.*scope=ruling.
instruct 'keep replies short' --starter person#ev=instruct.act=given.
rule dw-T1 'use tabs' --cause c --belongs b --adds 0 --starter person#ev=ruling.
finding-move record/wave-01-fixture/critic.md@1 defer --why 'the person carries it' 'A known limit.' --starter person#
asks close waive:evidence --why 'done'#ev=ask.*key=waive:evidence.
withdraw T3#ev=[a-z]*.*row=T3.
task-add T3 --drop --why 'not wanted'#ev=drop.
approve plan --undo#ev=cancel.*key=step3.
correction#
release 1.2.0#"
TY_C=""; TY_ALL=0
while IFS= read -r ty_r; do ty_r="${ty_r%#*}"; TY_ALL=$((TY_ALL + 1)); TY_C="$TY_C$FC_SP ${ty_r/@/#}"$'\n'; done <<< "$TY_ROWS"
ty_put "$TY_C"
for ty_w in "an agent's|$AK_SID|agent-a5k" "a second session's, bound to the same run,|b$AK_SID|" "the lead's own|$AK_SID|"; do
  IFS='|' read -r ty_w ty_s ty_a <<< "$ty_w"; ty_mark
  expect_eq "t1: $ty_w script runs every verb of the list: each is refused, saying who may, and nothing is recorded" "0 $TY_ALL 0" \
    "$(AK_SID="$ty_s"; ak_wall "$TY_S" "$ty_a"; printf '%s ' "$AK_RC"; pm_run "$TY_S"; ty_no "$TY_NOT") $(ty_n)"
done
echo 'One more line.' >> "$RS_P"
ty_type "$FC_SP plan-amend --why w && $FC_SP approve plan && $FC_SP current 4"
expect_eq "t3: a change put, its approval and the step in one typed line: the approval is recorded, as its own part" "0 0 1" \
  "$TY_G $AK_RC $(ty_n "ev=approval.key=step3.*use=$TY_U|")"
while IFS= read -r ty_r; do
  ty_v="${ty_r%#*}"; ty_v="${ty_v/@/#}"; ty_r="${ty_r##*#}"; [ -n "$ty_r" ] || continue
  ty_type "$FC_SP $ty_v"
  expect_eq "t2: ${ty_v:0:60}, typed: it records once, and each record holds its call's id" "0 0 1 0" \
    "$TY_G $AK_RC $(ty_n "$ty_r.*use=$TY_U|") $(($(ty_n) - $(ty_n "|use=$TY_U|")))"
  [ "$AK_RC" = 0 ] || printf "%s\n" "$AK_OUT" | head -n 1
done <<< "$TY_ROWS"
ty_w="$FC_SP waive AC-1.1 --why"
ty_type "$FC_SP approve raise passes --to 11 --adds 1 && $FC_SP approve raise passes --to 12 --adds 1"
expect_eq "t3b: two that record, joined: each finds its own" "0 0 2" "$TY_G $AK_RC $(ty_n "ev=raise.*use=$TY_U|")"
ty_mark; ty_put "$ty_w forged && $FC_SP approve raise passes --to 20 --adds 1 && $FC_SP release 1.2.0"; pm_run "$TY_S"
expect_eq "t4: a waiver, a raise and the release from one script: refused at the first" "1 0" "$(ty_no "$TY_NOT") $(ty_n)"
ty_left() { ls "$AK_R/.bionic/tmp/typed-$AK_SID".* 2>/dev/null | /usr/bin/grep -c .; }
ty_put "$ty_w late"; ak_wall "$ty_w late"; TY_GOT="$(ty_left)"; ak_wall ls agent-a5k; TY_GOT="$TY_GOT $(ty_left)"; ak_wall ls; ty_mark; pm_run "$TY_S"
expect_eq "t5: typed and never run: an agent's command leaves its event, the lead's next ends it, and a script then records nothing" "1 1 0|1 0" \
  "$TY_GOT $(ty_left)|$(ty_no "$TY_PAST") $(ty_n)"
ty_type "$ty_w once"; ty_put "$ty_w once"; pm_run "$TY_S"
expect_eq "t5b: …and one typed and run is spent: a script of the same words records nothing more" "1 1" "$(ty_no "$TY_PAST") $(ty_n)"
echo "waive AC-1.1 --why made" > "$AK_R/.bionic/tmp/typed-$AK_SID.toolu_made-1.state"; ty_put "LOG_USE=toolu_made ACTS_WORDS= $ty_w made"; ty_mark; pm_run "$TY_S"
expect_eq "t6: a file made by hand, with no event of the gate's, and settings of the script's own let nothing through" "1 0" "$(ty_no "$TY_NOT") $(ty_n)"
ak_wall "$ty_w one"; ty_put "$ty_w two"; ty_mark; pm_run "$TY_S"; TY_GOT="$(ty_no "$TY_NOT") $(ty_n)"; pm_run "$ty_w one"
expect_eq "t7: an event lets through its own words alone" "1 0 0 1" "$TY_GOT $AK_RC $(ty_n)"
ty_mark; ak_wall "$ty_w agent" agent-a5k; ty_put "$ty_w agent"; TY_GOT="$AK_RC $(ty_left)"; pm_run "$TY_S"
expect_eq "t7b: an agent that types it is refused, and leaves no event" "2 0 1 0" "$TY_GOT $(ty_no "$TY_NOT") $(ty_n)"
expect_eq "t7c: the lead of a session not bound to the run records nothing in it, and one bound to it does" "0 1" \
  "$(AK_SID="c$AK_SID"; ty_type "$ty_w other"; ty_n) $(AK_SID="b$AK_SID"; ty_type "$ty_w other"; ty_n "use=$TY_U|")"
echo 'permission-screen: off' > "$AK_R/.bionic/config.yaml"; seal_screen_yes "$AK_R"; ty_type "$ty_w off"; ty_put "$ty_w off2"; TY_GOT="$(ty_n "use=$TY_U|")"; ty_mark; pm_run "$TY_S"
expect_eq "t9: with the screen off the lead's typed command records, and a script does not" "1 0" "$TY_GOT $(ty_n)"
rm "$AK_R/.bionic/config.yaml"
chmod a-w "$RS_LOG" "$AK_R/.bionic/tmp"; ty_mark; ak_wall 'git status'; TY_GOT="$AK_RC"; ak_wall "$FC_SP sitrep"; TY_GOT="$TY_GOT $AK_RC"; ak_wall "$ty_w unkept"; TY_GOT="$TY_GOT $AK_RC"; pm_run "$ty_w unkept"
chmod u+w "$RS_LOG" "$AK_R/.bionic/tmp"
expect_eq "t10: an event that cannot be kept stops no command at the gate; the verb it was for refuses" "0 0 0 1 0" "$TY_GOT $AK_RC $(ty_n)"
ak_wall "$ty_w unread"; ty_mark; chmod 000 "$RS_LOG"; pm_run "$ty_w unread"; chmod 600 "$RS_LOG"
expect_eq "t10b: …and with the run's log unread it refuses, saying so" "1 1 0" "$AK_RC $(ty_no "the run's log could not be read") $(ty_n)"
TY_R="$AK_R"; AK_R="$(cd "$(mktemp -d)" && pwd -P)"; git -C "$AK_R" init -q; AK_SID="d$AK_SID"; TY_L="$AK_R/.bionic/docs/record/orders.log"
ty_put "$FC_SP order 'by a script'"; pm_run "$TY_S"; TY_GOT="$AK_RC"; TY_S="$FC_SP order 'by an agent'"; ak_wall "$TY_S" agent-a5k; pm_run "$TY_S"
TY_GOT="$TY_GOT $AK_RC $(cat "$TY_L" 2>/dev/null | /usr/bin/grep -c .)"; pm_say "$FC_SP order 'hold it'"
expect_eq "t8: with no run and no session of bionic's, the person's order too is taken from the lead's typed command alone" "1 1 0 0 1" \
  "$TY_GOT $AK_RC $(/usr/bin/grep -c '^order: given .*"hold it"$' "$TY_L")"
rm -rf "$AK_R"; AK_R="$TY_R"
rm -rf "$AK_HOME" "$AK_R"

finish
