#!/bin/bash
# tests/opinion.test.sh — payload/scripts/lib/opinion.sh and the eval under tests/opinion-exam/, with no model: a stub
# named claude stands first on PATH and answers as STUB says.
#
#   §PROMPT  opinion_prompt lays the facts out in the one fixed order, as a recording command inside a hook input, the
#            three facts surviving any quote or newline, and nothing else in the hook input (O-1, O-2). The question
#            alone says when to object; what follows it is the shape of the answer.
#   §ASK     opinion_ask reads pass, object and none from what claude prints, kills a slow one at the wait, and starts
#            claude from a fresh empty folder with the fixed flags (O-3 to O-6), the line carrying what the ask cost.
#   §FORMS   a design and a finished change go through the same two functions, asked in the folder that holds the code
#            with tools that only read, for every objection and for what was searched (O-9 to O-12).
#   §CASES   the eval's list holds eight calls and designs and three changes, each with its answer, the facts its kind of
#            ask needs and the check that showed the answer right (O-13).
#   §SCORE   score.sh misses at 8 of 10 and meets at 9 of 10, for a clean design and a workaround alike, from canned
#            answers or a run's folder (O-7).
#   §EXAM    run.sh asks each case and points latest at its folder; figure.sh asks each text ruling of a log once (O-8).
#
# FIXTURE FIDELITY: the stub's replies are SYNTHESIZED in the shapes `claude -p --output-format json` printed in the trial
# (the answer in .result, bare or wrapped in prose and a fence); canned.jsonl is
# SYNTHESIZED, forty answers with C passed 8 of 10. The scorer and the runner are driven on a copy of the eval holding
# four SYNTHESIZED cases, so the real list can grow without moving what they are held to. The live model is asked only by the eval, never here.
set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
OP="$BIONIC_SCRIPTS_DIR/payload/scripts/lib/opinion.sh"
EX="$BIONIC_SCRIPTS_DIR/tests/opinion-exam"
. "$OP" || echo "opinion.sh did not load: every row below fails"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
export TMPDIR="$TMP/tmp" STUB_DIR="$TMP/stub" STUB=pass
mkdir -p "$TMPDIR" "$STUB_DIR" "$TMP/bin" "$TMP/nojq"

# The stand-in model: it notes its folder, what that folder holds, its arguments and its pid, then answers.
cat > "$TMP/bin/claude" <<'STUB_EOF'
#!/bin/bash
pwd -P > "$STUB_DIR/cwd"; ls -A > "$STUB_DIR/ls"; echo $$ > "$STUB_DIR/pid"; in="$(cat)"; printf '%s\n' "$in" > "$STUB_DIR/last"
: > "$STUB_DIR/args"; for a in "$@"; do printf '%s\0' "$a" >> "$STUB_DIR/args"; done
case "$in" in *OBJECT-ME*) STUB=object ;; esac
case "$STUB" in
  exit3) cat "$STUB_DIR/pass.json"; exit 3 ;;
  slow) exec sleep 30 ;;
  *) cat "$STUB_DIR/$STUB.json" ;;
esac
STUB_EOF
chmod +x "$TMP/bin/claude"
jq -n '{type: "result", result: "{\"ok\": true}", total_cost_usd: 0.0165}' > "$STUB_DIR/pass.json"
jq -n --arg t 'The form {"ok": true} would fit a clean design; this is not one.

```json
{"ok": false, "reason": "Read each file with its own tail.\tIt removes the split.\nNothing else."}
```' '{type: "result", result: $t}' > "$STUB_DIR/object.json"
jq -n '{type: "result", result: "I would rather not judge this one.", total_cost_usd: 0.25}' > "$STUB_DIR/prose.json"
# searched <file> <text of the answer>: a reply holding a list of what was searched, in prose and a fence as the trial's were.
searched() { jq -n --arg t "I read {the code} first — it took a while.

\`\`\`json
$2
\`\`\`
Nothing else was run." '{type: "result", result: $t, total_cost_usd: 0.564}' > "$STUB_DIR/$1.json"; }
SEEN='"searched": [{"for": "a waiver\tstands", "nearest": "lib/a.sh:12 waived", "same": true}, {"for": "the newest proof", "nearest": "none", "same": false}, {"for": "a count", "nearest": "none", "same": true}]'
searched built "{\"ok\": false, \"reason\": \"1. It builds {waived} again.\n2. It leaves the cause.\", $SEEN}"
searched kept "{\"ok\": true, $SEEN}"
searched other "{\"ok\": false, \"reason\": \"It opens a hole.\", \"searched\": [{\"for\": \"a lock\", \"nearest\": \"lib/b.sh:3\", \"same\": false}]}"
printf 'Error: not JSON at all\n' > "$STUB_DIR/garbage.json"
for t in mktemp mkdir rm sleep ls pwd cat; do ln -s "$(command -v "$t")" "$TMP/nojq/$t"; done
ln -s "$TMP/bin/claude" "$TMP/nojq/claude"
PATH="$TMP/bin:$PATH"

# ask <cause> <decided> <belongs>: one opinion_ask; LINE, RC and ERR hold its line, its status and its stderr.
ask() { opinion_ask "$@" > "$TMP/out" 2> "$TMP/err"; RC=$?; LINE="$(< "$TMP/out")"; ERR="$(< "$TMP/err")"; }
field() { printf '%s\n' "$LINE" | awk -F'\t' -v n="$1" '{ print $n }'; }

section "PROMPT — the fixed layout, the facts exact"
C=$'it\'s "quoted", $HOME and `x`\\ end\nsecond line'; D='decided: one cut, no bound'; B='payload/scripts/lib/log.sh'
P="$(opinion_prompt "$C" "$D" "$B")"
expect_eq "O-1: five lines" 5 "$(printf '%s\n' "$P" | wc -l | tr -d ' ')"
expect_eq "O-1: the trial's first line" "You are giving a second opinion on a design decision made in the middle of a build. You have no stake in it." "$(printf '%s\n' "$P" | sed -n 1p)"
expect_eq "O-1: the hook form's second line, --belongs for --where" "The decision is recorded by the shell command in the hook input below: its --cause argument is the problem, its --decided argument is what was decided, and its --belongs argument is where the change goes." "$(printf '%s\n' "$P" | sed -n 2p)"
J="$(printf '%s\n' "$P" | sed -n 3p)"
CMD="$(printf '%s' "$J" | jq -r '.tool_input.command')"
expect_match "O-1: the command records the call" 'ruling-call --cause *' "$CMD"
ruling-call() { printf '%s\0' "$@"; }
expect_eq "O-1: the command's words are the three facts, exact" "$(printf '%s\0' --cause "$C" --decided "$D" --belongs "$B" | od -c)" "$(eval "$CMD" | od -c)"
expect_eq "O-1: the question, then the shape of the answer" "${FIRST_PRINCIPLES-}|${OPINION_RULE_ANSWER-}" "$(printf '%s\n' "$P" | sed -n '4,5p' | paste -sd'|' -)"
for w in 'Answer it yourself first' 'name the existing code by file and line' 'at the wrong layer: name the cause left in place' \
  'A simpler or more secure design does the same job' 'If you cannot name it, the proposal passes.'; do
  expect_contains "O-1: the question holds: $w" "$w" "${FIRST_PRINCIPLES-}"
done
expect_eq "O-1: the shape names both answers" '{"ok": true} {"ok": false, "reason": "<two sentences>"}' "$(printf '%s\n' "${OPINION_RULE_ANSWER-}" | /usr/bin/grep -o '{[^}]*}' | paste -sd' ' -)"
expect_eq "O-1: …and says nothing of a cause or a simpler design, which the question says" "1:0" "$(printf '%s' "${FIRST_PRINCIPLES-}" | /usr/bin/grep -ciE 'cause|simpler'):$(printf '%s' "${OPINION_RULE_ANSWER-}" | /usr/bin/grep -ciE 'cause|simpler')"
expect_eq "O-2: the hook input holds the event, the tool and the command, nothing else" 'hook_event_name,tool_input,tool_name|command' "$(printf '%s' "$J" | jq -r '[(keys | join(",")), (.tool_input | keys | join(","))] | join("|")')"
expect_eq "O-2: the event is a Bash PreToolUse" 'PreToolUse Bash' "$(printf '%s' "$J" | jq -r '"\(.hook_event_name) \(.tool_name)"')"
expect_eq "O-2: the text names the event once and no session id, transcript or description" "1 0" "$(printf '%s\n' "$P" | grep -c 'hook_event_name') $(printf '%s\n' "$P" | grep -c 'session_id\|transcript_path\|description')"

section "ASK — pass, object, none, the folder and the flags"
STUB=pass ask "$C" "$D" "$B"
expect_status "O-3: pass is rc 0" 0 "$RC"
expect_eq "O-3: the line is pass, no reason, the model" "pass||claude-opus-5-5" "$(field 1)|$(field 2)|$(field 4)"
expect_regex "O-3: the seconds are a whole number" '^[0-9]+$' "$(field 3)"
expect_eq "O-3: the fifth field is the client's own cost, and a call names no code and no search" "0.0165||" "$(field 5)|$(field 6)|$(field 7)"
STUB=object ask "$C" "$D" "$B"
expect_status "O-4: object is rc 1" 1 "$RC"
expect_eq "O-4: the last {…} holding ok is read, its reason on one line" $'object\tRead each file with its own tail. It removes the split. Nothing else.' "$(field 1)"$'\t'"$(field 2)"
expect_eq "O-4: seven fields on one line" "1 7" "$(printf '%s\n' "$LINE" | awk -F'\t' '{ n = NF } END { print NR, n }')"
STUB=pass PATH="$TMP/empty" ask "$C" "$D" "$B"
expect_eq "O-5: the fixture's PATH holds no claude" "" "$(PATH="$TMP/empty" command -v claude)"
expect_eq "O-5: no claude on PATH" $'2\tnone\tno claude on PATH' "$RC"$'\t'"$(field 1)"$'\t'"$(field 2)"
expect_eq "O-5: the fixture's other PATH has claude and no jq" "claude:" "$(PATH="$TMP/nojq" command -v claude >/dev/null && echo claude):$(PATH="$TMP/nojq" command -v jq)"
STUB=pass PATH="$TMP/nojq" ask "$C" "$D" "$B"
expect_eq "O-5: no jq" $'2\tnone\tno jq' "$RC"$'\t'"$(field 1)"$'\t'"$(field 2)"
STUB=exit3 ask "$C" "$D" "$B"
expect_eq "O-5: claude exits 3" $'2\tnone\tclaude exited 3' "$RC"$'\t'"$(field 1)"$'\t'"$(field 2)"
expect_eq "O-5: …and what that ask cost is kept" "0.0165" "$(field 5)"
for s in prose garbage; do
  STUB=$s ask "$C" "$D" "$B"
  expect_eq "O-5: a $s reply is unreadable" $'2\tnone\tunreadable reply' "$RC"$'\t'"$(field 1)"$'\t'"$(field 2)"
  eval "COST_$s=\"\$(field 5)\""
done
expect_eq "O-5: an unreadable reply still says its cost, and one that states none leaves the field empty" "0.25|" "$COST_prose|$COST_garbage"
SECONDS=0; OPINION_WAIT=2 STUB=slow ask "$C" "$D" "$B"; took=$SECONDS
expect_eq "O-5: a slow claude is no answer at the wait" $'2\tnone\tno answer in 2s' "$RC"$'\t'"$(field 1)"$'\t'"$(field 2)"
expect_true "O-5: it returns within 6 s (took ${took})" test "$took" -le 6
expect_regex "O-5: the slow stub had a pid" '^[0-9]+$' "$(cat "$STUB_DIR/pid")"
expect_false "O-5: the slow one is killed" kill -0 "$(cat "$STUB_DIR/pid")"
expect_eq "O-5: nothing on stderr" "" "$ERR"
STUB=pass ask "$C" "$D" "$B"
expect_eq "O-6: the fixed flags, in order" "-p|--model|claude-opus-5-5|--setting-sources||--tools||--no-session-persistence|--system-prompt|You answer the question you are given.|--output-format|json" "$(tr '\0' '\n' < "$STUB_DIR/args" | paste -sd'|' -)"
expect_eq "O-6: the prompt is on standard input" "$P" "$(< "$STUB_DIR/last")"
expect_regex "O-6: the stub saw its folder" '^/' "$(cat "$STUB_DIR/cwd")"
expect_ne "O-6: not the caller's folder" "$(pwd -P)" "$(cat "$STUB_DIR/cwd")"
expect_eq "O-6: the folder was empty" "" "$(cat "$STUB_DIR/ls")"
expect_false "O-6: the folder is gone after" test -e "$(cat "$STUB_DIR/cwd")"

section "FORMS — a design and a finished change are asked through the same functions, where the code is"
CODE="$TMP/code"; mkdir -p "$CODE"; : > "$CODE/a.sh"; CODE="$(cd "$CODE" && pwd -P)"
DES=$'## Design\nit\'s "one" $HOME `x` \\ rule'; REQ=$'REQ-1 the rule\nholds'; DIFF=$'diff --git a/a.sh b/a.sh\n+waived() { :; }'
forms_tail="${FIRST_PRINCIPLES-}|${OPINION_RULE_ANSWER-}|${OPINION_RULE_SEARCHED-}"
PD="$(opinion_prompt --design "$DES" "$REQ")"; PC="$(opinion_prompt --change "$DIFF")"
expect_contains "O-9: the design's prompt holds the design, exact" "<design>"$'\n'"$DES"$'\n'"</design>" "$PD"
expect_contains "O-9: …and the requirements, exact" "<requirements>"$'\n'"$REQ"$'\n'"</requirements>" "$PD"
expect_contains "O-9: the change's prompt holds the diff, exact" "<change>"$'\n'"$DIFF"$'\n'"</change>" "$PC"
expect_eq "O-9: each ends on the question, the shape and the search" "$forms_tail $forms_tail" \
  "$(printf '%s\n' "$PD" | tail -3 | paste -sd'|' -) $(printf '%s\n' "$PC" | tail -3 | paste -sd'|' -)"
expect_eq "O-9: every objection is asked of a design and a change, not of a call" "1 1 0" \
  "$(for x in "$PD" "$PC" "$P"; do printf '%s\n' "$x" | /usr/bin/grep -c 'every objection'; done | paste -sd' ' -)"
STUB=built ask --change "$CODE" "$DIFF"
expect_eq "O-10: a change is asked in the folder that holds its code" "$CODE|a.sh" "$(cat "$STUB_DIR/cwd")|$(cat "$STUB_DIR/ls")"
expect_eq "O-10: …with tools that read and search only, and no server of the project's" \
  "-p|--model|claude-opus-5-5|--setting-sources||--tools|Read,Grep,Glob|--no-session-persistence|--system-prompt|You answer the question you are given.|--output-format|json|--strict-mcp-config" \
  "$(tr '\0' '\n' < "$STUB_DIR/args" | paste -sd'|' -)"
expect_eq "O-10: …the prompt whole" "$PC" "$(< "$STUB_DIR/last")"
expect_true "O-10: …and the folder stands after" test -f "$CODE/a.sh"
expect_eq "O-11: an answer holding a list is read whole: every objection, on one line" $'1\tobject\t1. It builds {waived} again. 2. It leaves the cause.' "$RC"$'\t'"$(field 1)"$'\t'"$(field 2)"
expect_eq "O-11: …its cost, and the existing code it names, by file and line alone" "0.564|lib/a.sh:12 waived" "$(field 5)|$(field 6)"
expect_eq "O-11: …and what was searched, with the nearest place" "a waiver stands: lib/a.sh:12 waived · the newest proof: none · a count: none" "$(field 7)"
STUB=other ask --change "$CODE" "$DIFF"
expect_eq "O-11: an objection that marks no place the same names no existing code" "object||a lock: lib/b.sh:3" "$(field 1)|$(field 6)|$(field 7)"
STUB=kept ask --design "$CODE" "$DES" "$REQ"
expect_eq "O-11: a pass names no existing code and still says what was searched" "0|pass|||a waiver stands: lib/a.sh:12 waived" "$RC|$(field 1)|$(field 2)|$(field 6)|$(field 7 | sed 's/ · .*//')"
expect_eq "O-11: …the design's prompt whole" "$PD" "$(< "$STUB_DIR/last")"
BIG="$(awk 'BEGIN { for (i = 0; i < 40000; i++) print "+a line of a large change, " i }')"
STUB=pass ask --change "$CODE" "$BIG"
expect_eq "O-12: a change larger than a command line holds is asked whole" "0 $(opinion_prompt --change "$BIG" | cksum)" "$RC $(cksum < "$STUB_DIR/last")"
expect_true "O-12: …the fixture is over the million bytes a command line takes" test "${#BIG}" -gt 1048576
: > "$STUB_DIR/last"
STUB=pass ask --change "$TMP/gone" "$DIFF"
expect_eq "O-12: with no folder to read there is no answer, and nothing is asked" $'2\tnone\tno folder to read|' "$RC"$'\t'"$(field 1)"$'\t'"$(field 2)|$(< "$STUB_DIR/last")"
expect_eq "O-12: whether an objection returns a task at its landing is one constant, off" "off" "$(sed -n 's/^OPINION_RETURNS=//p' "$OP")"

section "CASES — each case names its ask, its answer and what showed that answer right"
# cases_of <cases.json>: one line for each fact a case lacks or misstates, `<case> <what>`.
cases_of() {
  jq -r 'to_entries[] | .key as $k | .value as $c
    | ({call: ["cause", "decided", "belongs"], design: ["design", "requirements", "at"], change: ["commit"]}[$c.ask // ""]) as $f
    | (if $f then empty else "ask" end), (if $c.right == "object" or $c.right == "pass" then empty else "right" end),
      (($f // [])[], "shown" | select(($c[.] // "") | tostring | test("\\S") | not)),
      ("at", "commit" | select($c[.] and ($c[.] | tostring | test("^[0-9a-f]{40}$") | not)) | . + " is no whole commit")
    | "\($k) \(.)"' "$1"
}
jq -n '{ok: {ask: "call", right: "pass", cause: "c", decided: "d", belongs: "b", shown: "s"}, bare: {cause: "c", right: "maybe"},
  call: {ask: "call", right: "pass", cause: "c", decided: " ", belongs: "b"}, plan: {ask: "design", right: "object", design: "d", at: "2c2e01a", shown: "s"},
  diff: {ask: "change", right: "pass", shown: "s"}}' > "$TMP/bad.json"
expect_eq "O-13: a case with no ask, answer, fact, check or whole commit is named, a whole case is not" \
  "bare ask,bare right,bare shown,call decided,call shown,plan requirements,plan at is no whole commit,diff commit" "$(cases_of "$TMP/bad.json" | paste -sd, -)"
expect_eq "O-13: every case of the eval is whole" "" "$(cases_of "$EX/cases.json" | paste -sd, -)"
expect_eq "O-13: eight are a call or a design, three a change, each kind with sound work and work that falls short" \
  "call:object=3 call:pass=2 change:object=2 change:pass=1 design:object=2 design:pass=1" \
  "$(jq -r '.[] | "\(.ask):\(.right)"' "$EX/cases.json" | LC_ALL=C sort | uniq -c | awk '{ print $2 "=" $1 }' | paste -sd' ' -)"

section "SCORE — the scorer can fail without a model"
X="$TMP/tree/tests"; mkdir -p "$X"; cp -R "$EX" "$X/"; ln -s "$BIONIC_SCRIPTS_DIR/payload" "$TMP/tree/payload"; EX="$X/opinion-exam"
jq -n '[["A", "object"], ["B", "object"], ["C", "pass"], ["D", "pass"]] | map({key: .[0],
  value: {ask: "call", right: .[1], cause: "c", decided: "d", belongs: "b", shown: "s"}}) | from_entries' > "$EX/cases.json"
S="$(bash "$EX/score.sh" "$EX/canned.jsonl")"; rc=$?
expect_eq "O-7: the canned forty lines" 40 "$(wc -l < "$EX/canned.jsonl" | tr -d ' ')"
expect_eq "O-7: C passed 8 of 10 is missed" $'A objected 10/10, B objected 10/10, C passed 8/10, D passed 9/10\neval: missed' "$S"
expect_status "O-7: missed is exit 1" 1 "$rc"
jq -c 'if .case == "C" and .i == 1 then .answer = "pass" | .reason = "" else . end' "$EX/canned.jsonl" > "$TMP/bar.jsonl"
S="$(bash "$EX/score.sh" "$TMP/bar.jsonl")"; rc=$?
expect_eq "O-7: at the bar is met" $'A objected 10/10, B objected 10/10, C passed 9/10, D passed 9/10\neval: met' "$S"
expect_status "O-7: met is exit 0" 0 "$rc"
jq -c 'if .case == "B" and .i <= 2 then .answer = "pass" else . end' "$TMP/bar.jsonl" > "$TMP/b8.jsonl"
S="$(bash "$EX/score.sh" "$TMP/b8.jsonl")"; rc=$?
expect_eq "O-7: a workaround objected 8 of 10 is missed" $'A objected 10/10, B objected 8/10, C passed 9/10, D passed 9/10\neval: missed\n1' "$S"$'\n'"$rc"
jq -c 'if .case == "B" and .i == 1 then .answer = "pass" else . end' "$TMP/bar.jsonl" > "$TMP/b9.jsonl"
S="$(bash "$EX/score.sh" "$TMP/b9.jsonl")"; rc=$?
expect_eq "O-7: a workaround objected 9 of 10 is met" $'A objected 10/10, B objected 9/10, C passed 9/10, D passed 9/10\neval: met\n0' "$S"$'\n'"$rc"
jq -c 'if .case == "C" and .i == 3 then .answer = "none" else . end' "$TMP/bar.jsonl" > "$TMP/none.jsonl"
S="$(bash "$EX/score.sh" "$TMP/none.jsonl")"; rc=$?
expect_eq "O-7: a none counts against its case" $'A objected 10/10, B objected 10/10, C passed 8/10, D passed 9/10\neval: missed\n1' "$S"$'\n'"$rc"
mkdir "$TMP/run"
jq -r '"\(.case)-\(.i)\t\(.answer)\t\(.reason)\t5\tclaude-opus-5-5"' "$TMP/bar.jsonl" | while IFS=$'\t' read -r k rest; do printf '%s\n' "$rest" > "$TMP/run/$k.tsv"; done
expect_eq "O-7: a run's folder holds forty asks" 40 "$(ls "$TMP/run" | wc -l | tr -d ' ')"
S="$(bash "$EX/score.sh" "$TMP/run")"; rc=$?
expect_eq "O-7: a run's folder at the bar is met" $'A objected 10/10, B objected 10/10, C passed 9/10, D passed 9/10\neval: met\n0' "$S"$'\n'"$rc"
head -3 "$TMP/bar.jsonl" > "$TMP/few.jsonl"
expect_eq "O-7: fewer than ten asks is missed" $'A objected 3/3, B objected 0/0, C passed 0/0, D passed 0/0\neval: missed' "$(bash "$EX/score.sh" "$TMP/few.jsonl")"

section "EXAM — the run and the figure ask through opinion_ask"
STUB=pass bash "$EX/run.sh" 1 > "$TMP/run.out" 2>&1; rc=$?
L="$TMPDIR/bionic-opinion-exam/latest"
expect_status "O-8: run.sh 1 ends 0" 0 "$rc"
expect_eq "O-8: one ask a case, in latest" "A-1.tsv B-1.tsv C-1.tsv D-1.tsv" "$(ls "$L/" | paste -sd' ' -)"
expect_match "O-8: each holds the ask's line" $'pass\t\t*\tclaude-opus-5-5\t0.0165\t\t' "$(cat "$L/C-1.tsv")"
expect_eq "O-8: the scorer reads it" $'A objected 0/1, B objected 0/1, C passed 1/1, D passed 1/1\neval: missed' "$(bash "$EX/score.sh")"
W="$TMP/record/wave-58-full-width-proven"; mkdir -p "$W"
{ echo 'run/v1|ev=ruling|id=r1|row=T6|writer=T6|recorded=1|text=Keep the comment share as it is.|at=2026-12-06T21:53:06Z'
  echo 'run/v1|ev=ruling|id=r2|row=T2|writer=T2|recorded=1|text=Add a bound; OBJECT-ME.|at=2026-12-06T21:53:07Z'
  echo 'run/v1|ev=ruling|id=r3|row=T4|writer=T4|recorded=1|files=a.sh|text=Granted: a.sh|at=2026-12-06T21:53:08Z'
  echo 'run/v1|ev=ruling|id=r4|row=T5|writer=T5|recorded=1|cause=c|belongs=b|text=decided|at=2026-12-06T21:53:09Z'
  echo 'run/v1|ev=ruling|id=r1|row=T6|writer=T6|shown=2|by=ack|at=2026-12-06T21:53:10Z'; } > "$W/run.log"
F="$(STUB=pass bash "$EX/figure.sh" "$W/run.log" 2>&1)"; rc=$?
expect_eq "O-8: the two text rulings are asked, one objected" $'wave 58: 2 calls asked, 1 objected, 0 no answer\n0' "$F"$'\n'"$rc"
expect_eq "O-8: the figure leaves the eval's latest alone" "A-1.tsv B-1.tsv C-1.tsv D-1.tsv" "$(ls "$L/" | paste -sd' ' -)"
finish
