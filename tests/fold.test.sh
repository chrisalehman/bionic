#!/bin/bash
# tests/fold.test.sh — payload/scripts/lib/fold.sh: `bionic_fold <event> <fn>...` runs every named function in order,
# in the CURRENT shell (a subshell would hide state and make `exit` look like `return`), with no short-circuit:
# any block is a block, all reasons print, blocks before advisories. Every function is a stub; the event is opaque.
# A folded function stages its verdict and returns the code: `fold_block <mode> <verb> <fact> <fix> <detail>` + 2,
# `fold_advise <text>` + 1, nothing + 0. `bionic_fold` returns the status the chosen channel exits with (the Stop
# `block` channel is 0, not a fixed 2).

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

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

STUB_ADVISE='adviseA() {
  fold_advise "ADVISORY-ONE from a function with no refusal"
  return 1
}'

STUB_ADVISE_B='adviseB() {
  fold_advise "ADVISORY-TWO from a second function"
  return 1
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

section "3: blocks before advisories"

drive "$STUB_ADVISE
$STUB_BLOCK_A" Stop adviseA blockA
expect_contains "3a: the block's reason is rendered" "REASON-ALPHA" "$(reason_of)"
expect_contains "3b: the advisory reaches the stream too — it is not dropped" \
  "ADVISORY-ONE" "$FOLD_ERR"
expect_true "3c: the refusal line precedes the advisory on the user stream" \
  test "$(awk '/^bionic: /{print NR; exit}' <<<"$FOLD_ERR")" -lt \
       "$(awk '/ADVISORY-ONE/{print NR; exit}' <<<"$FOLD_ERR")"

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

section "SAY: a line for the person on the quiet channel rides only a turn that blocked nothing"
STUB_SAY='sayS() {
  fold_say "SAY-LINE for the person"
  return 1
}'
STUB_SAY_MUTE='sayM() {
  fold_say "SAY-DISCARDED"
  return 0
}'
say_of() { printf '%s' "$FOLD_OUT" | jq -r '.systemMessage // ""' 2>/dev/null; }
drive "$STUB_SAY" Stop sayS
expect_eq "SAY1: a staged line is one systemMessage object on stdout, exit 0, nothing on stderr" \
  "SAY-LINE for the person|systemMessage|0|" \
  "$(say_of)|$(printf '%s' "$FOLD_OUT" | jq -r 'keys | join(",")' 2>/dev/null)|$FOLD_RC|$FOLD_ERR"
drive "$STUB_SAY
$STUB_ADVISE" Stop sayS adviseA
expect_eq "SAY2: an advisory beside it stays on stderr, the line on stdout" "SAY-LINE for the person|ADVISORY-ONE from a function with no refusal" \
  "$(say_of)|$FOLD_ERR"
drive "$STUB_SAY
$STUB_BLOCK_A" Stop sayS blockA
expect_eq "SAY3: a block takes the turn: the refusal is the one document, and the line is not shown" "block|" \
  "$(fd_decision)|$(say_of)"
expect_absent "SAY3b …anywhere" "SAY-LINE" "$FOLD_OUT$FOLD_ERR"
drive "$STUB_SAY_MUTE" Stop sayM
expect_eq "SAY4: a function that stages a line and returns 0 has said nothing" "" "$FOLD_OUT$FOLD_ERR"

section "10: advisories alone — in order, on stderr, exit 0"

drive "$STUB_ADVISE
$STUB_ADVISE_B" Stop adviseA adviseB
expect_status "10a: advisories do not block" "0" "$FOLD_RC"
expect_empty "10b: …and never write stdout" "$FOLD_OUT"
expect_contains "10c: the first advisory is on stderr" "ADVISORY-ONE" "$FOLD_ERR"
expect_contains "10d: the second is too" "ADVISORY-TWO" "$FOLD_ERR"
expect_true "10e: …in the order the functions were named" \
  test "$(awk '/ADVISORY-ONE/{print NR; exit}' <<<"$FOLD_ERR")" -lt \
       "$(awk '/ADVISORY-TWO/{print NR; exit}' <<<"$FOLD_ERR")"

section "11: the event is handed on, and the fold reads nothing in it"

drive 'echoer() { fold_advise "EVENT=[$1]"; return 1; }' NotAnEventAnyoneRegistered echoer
expect_contains "11a: the event reaches the function verbatim" \
  "EVENT=[NotAnEventAnyoneRegistered]" "$FOLD_ERR"
expect_status "11b: …and an unknown event is not itself a verdict" "0" "$FOLD_RC"

drive "$STUB_BLOCK_A" SubagentStop blockA
expect_contains "11c: a block on any event composes the same way" \
  "REASON-ALPHA" "$(reason_of)"

section "12: the model-facing advisory — one hookSpecificOutput object, merged"
# The second advisory channel: `fold_advise` puts words on the user's stream, while `hooks/farm-out-reminder.sh` puts
# its nudge in `hookSpecificOutput.additionalContext` on stdout, which the model reads. The fold owns that channel as
# it owns the refusal: one object, whatever the number of speakers, strings joined by a blank line; proven by two stubs.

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

drive "$STUB_CONTEXT_A
$STUB_ADVISE" PreToolUse ctxA adviseA
expect_contains "12k: a user advisory still reaches stderr alongside a model one" \
  "ADVISORY-ONE" "$FOLD_ERR"
expect_contains "12l: …and the model one still reaches stdout" "CONTEXT-ONE" "$(context_of)"
expect_absent "12m: …neither leaking onto the other's stream" "CONTEXT-ONE" "$FOLD_ERR"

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
# which `exit2` never emitted, so a second `exit2` wall's sentence disappeared. Every blocker after the first leads its
# `detail` with its own rendered line, and where the channel carries detail to nobody the extra lines follow the
# headline on the user's stream. Where the detail already reached a reader the extra-lines branch stands down: a
# refusal prints its detail once, and the rows pin one occurrence per sentence.

drive "$STUB_BLOCK_EXIT2
$STUB_BLOCK_EXIT2_B" Stop blockE blockE2
expect_status "13a: two exit2 blockers exit 2" "2" "$FOLD_RC"
expect_eq "13d: one line per blocker — two blockers, two lines" "2" \
  "$(printf '%s\n' "$FOLD_ERR" | /usr/bin/grep -c '^bionic: ')"
expect_true "13e: …in the order the functions were named" \
  test "$(awk '/the exit2 fact/{print NR; exit}' <<<"$FOLD_ERR")" -lt \
       "$(awk '/the second exit2 fact/{print NR; exit}' <<<"$FOLD_ERR")"
expect_contains "13f: …and the detail is on the stream too, both blockers' (ADR-030)" \
  "REASON-EXIT2 for the model" "$FOLD_ERR"
expect_contains "13f0: …the second blocker's as well" "REASON-EXIT2-B for the model" "$FOLD_ERR"
expect_eq "13f1: …with the second blocker's SENTENCE printed exactly once, not twice" "1" \
  "$(printf '%s\n' "$FOLD_ERR" | /usr/bin/grep -c 'the second exit2 fact')"
expect_eq "13f2: …and the first's once as well" "1" \
  "$(printf '%s\n' "$FOLD_ERR" | /usr/bin/grep -c 'the exit2 fact')"

drive "$STUB_BLOCK_EXIT2" Stop blockE
expect_eq "13g: a lone exit2 blocker still prints exactly one line" "1" \
  "$(printf '%s\n' "$FOLD_ERR" | /usr/bin/grep -c '^bionic: ')"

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
  "14" "$(printf '%s\n' "$FOLD_ERR" | /usr/bin/grep -c .)"
expect_eq "13m4: …fifteen lines all told, the blank between headline and detail included" \
  "15" "$(printf '%s\n' "$FOLD_ERR" | wc -l | tr -d ' ')"
drive_verbose "$STUB_BLOCK_EXIT2_LONG
$STUB_BLOCK_EXIT2_B" Stop blockELong blockE2
expect_contains "13n: …and the knob still shows the second blocker's sentence in full" \
  "the second exit2 fact" "$FOLD_VERBOSE_ERR"
expect_contains "13n2: …with its detail behind it" "REASON-EXIT2-B for the model" "$FOLD_VERBOSE_ERR"

section "14: the stderr capture is private — a planted symlink at its old name is not truncated (security F-2)"
# `bionic_fold` runs the one render in a subshell and captures its stderr to a file, because `refuse` does not return.
# The old name `$TMPDIR/bionic-fold-$$-$RANDOM.err` was created by the shell's own `2>`, which follows a symlink sitting
# there. The plant is exact: the driver is the rendering process, so `$$` is its own and a seeded `RANDOM` makes the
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

finish
