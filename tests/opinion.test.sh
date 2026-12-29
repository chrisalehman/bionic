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
#            with tools that only read, for every objection and for what was searched (O-9 to O-12); a changed design is asked
#            about by its change, and the whole read's question holds none of that rule (O-20).
#   §CASES   the eval's list holds ten calls and designs and three changes, each with its answer, the facts its kind of
#            ask needs and the check that showed the answer right (O-13).
#   §SCORE   score.sh misses at 40 of 50 and meets at 41, for a clean design and a workaround alike, and only at fifty
#            asks; the row it prints for the record names what was asked and what it cost (O-7).
#   §EXAM    run.sh asks each case as the kind it is and points latest at its folder; figure.sh asks each text ruling of a
#            log once (O-8).
#   §CEILING run.sh asks nothing past the live-spend: the plan's approval states or the person raised, over all its runs
#            (O-14 to O-17), and the tracked record holds no plan past its own (O-18).
#   §RECORD  the model the tool asks has a met row for the question and the cases as they stand (O-19).
#
# FIXTURE FIDELITY: the stub's replies are SYNTHESIZED in the shapes `claude -p --output-format json` printed in the trial
# (the answer in .result, bare or wrapped in prose and a fence); the scorer's answer lines are SYNTHESIZED by a loop. The
# scorer and the runner are driven on a copy of the eval holding
# four SYNTHESIZED cases, so the real list can grow without moving what they are held to. The live model is asked only by the eval, never here.
set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
. "$(dirname "$0")/lib/wait.sh"
OP="$BIONIC_SCRIPTS_DIR/payload/scripts/lib/opinion.sh"
EX="$BIONIC_SCRIPTS_DIR/tests/opinion-exam"
. "$OP" || echo "opinion.sh did not load: every row below fails"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
export TMPDIR="$TMP/tmp" STUB_DIR="$TMP/stub" STUB=pass
mkdir -p "$TMPDIR" "$STUB_DIR" "$TMP/bin" "$TMP/nojq"

# The stand-in model: it notes its folder, what that folder holds, its arguments and its pid, then answers.
cat > "$TMP/bin/claude" <<'STUB_EOF'
#!/bin/bash
pwd -P > "$STUB_DIR/cwd"; ls -A > "$STUB_DIR/ls"; find . -type f > "$STUB_DIR/files"; echo $$ | tee -a "$STUB_DIR/pids" > "$STUB_DIR/pid"; in="$(cat)"; printf '%s\n' "$in" > "$STUB_DIR/last"
: > "$STUB_DIR/args"; for a in "$@"; do printf '%s\0' "$a" >> "$STUB_DIR/args"; done
case "$in" in *OBJECT-ME*) STUB=object ;; *HALF-DOLLAR*) STUB=half ;; esac
case "$STUB" in
  exit3) cat "$STUB_DIR/pass.json"; exit 3 ;;
  slow) echo asked > "$STUB_DIR/slow"; trap 'kill $!; exit 143' TERM; sleep 30 & wait; echo answered >> "$STUB_DIR/slow" ;;
  *) cat "$STUB_DIR/$STUB.json" ;;
esac
STUB_EOF
chmod +x "$TMP/bin/claude"
jq -n '{type: "result", result: "{\"ok\": true}", total_cost_usd: 0.0165}' > "$STUB_DIR/pass.json"
jq -n --arg t 'The form {"ok": true} would fit a clean design; this is not one.

```json
{"ok": false, "reason": "Read each file with its own tail.\tIt removes the split.\nNothing else."}
```' '{type: "result", result: $t}' > "$STUB_DIR/object.json"
for p in quarter:0.25 half:0.5; do jq --argjson c "${p#*:}" '.total_cost_usd = $c' "$STUB_DIR/pass.json" > "$STUB_DIR/${p%:*}.json"; done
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
P="$(opinion_prompt "$C" "$D" "$B")"; GLOSS='A check switched off where it fails is a symptom patched.'
BLIND='You see no code: trust each part the text names to do its whole job, so a gap that part covers is no hole; a cause left standing is one.'
expect_eq "O-1: six lines" 6 "$(printf '%s\n' "$P" | wc -l | tr -d ' ')"
expect_eq "O-1: the trial's first line" "You are giving a second opinion on a design decision made in the middle of a build. You have no stake in it." "$(printf '%s\n' "$P" | sed -n 1p)"
expect_eq "O-1: the hook form's second line, --belongs for --where" "The decision is recorded by the shell command in the hook input below: its --cause argument is the problem, its --decided argument is what was decided, and its --belongs argument is where the change goes. $BLIND" "$(printf '%s\n' "$P" | sed -n 2p)"
J="$(printf '%s\n' "$P" | sed -n 3p)"
CMD="$(printf '%s' "$J" | jq -r '.tool_input.command')"
expect_match "O-1: the command records the call" 'ruling-call --cause *' "$CMD"
ruling-call() { printf '%s\0' "$@"; }
expect_eq "O-1: the command's words are the three facts, exact" "$(printf '%s\0' --cause "$C" --decided "$D" --belongs "$B" | od -c)" "$(eval "$CMD" | od -c)"
expect_eq "O-1: the question, its one gloss, then the shape of the answer" "${FIRST_PRINCIPLES-}|$GLOSS|${OPINION_RULE_ANSWER-}" "$(printf '%s\n' "$P" | sed -n '4,6p' | paste -sd'|' -)"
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
expect_eq "O-3: the line is pass, no reason, the model" "pass||claude-opus-5-6" "$(field 1)|$(field 2)|$(field 4)"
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
OPINION_WAIT=2 STUB=slow ask "$C" "$D" "$B"
expect_eq "O-5: a slow claude is no answer at the wait" $'2\tnone\tno answer in 2s' "$RC"$'\t'"$(field 1)"$'\t'"$(field 2)"
expect_eq "O-5: it returns before the slow one answers" "asked" "$(xargs < "$STUB_DIR/slow")"
expect_regex "O-5: the slow stub had a pid" '^[0-9]+$' "$(cat "$STUB_DIR/pid")"
expect_false "O-5: the slow one is killed" kill -0 "$(cat "$STUB_DIR/pid")"
expect_eq "O-5: nothing on stderr" "" "$ERR"
STUB=pass ask "$C" "$D" "$B"
expect_eq "O-6: the fixed flags, in order" "-p|--model|claude-opus-5-6|--setting-sources||--tools||--no-session-persistence|--system-prompt|You answer the question you are given.|--output-format|json" "$(tr '\0' '\n' < "$STUB_DIR/args" | paste -sd'|' -)"
expect_eq "O-6: the prompt is on standard input" "$P" "$(< "$STUB_DIR/last")"
expect_regex "O-6: the stub saw its folder" '^/' "$(cat "$STUB_DIR/cwd")"
expect_ne "O-6: not the caller's folder" "$(pwd -P)" "$(cat "$STUB_DIR/cwd")"
expect_eq "O-6: the folder was empty" "" "$(cat "$STUB_DIR/ls")"
expect_false "O-6: the folder is gone after" test -e "$(cat "$STUB_DIR/cwd")"

section "FORMS — a design and a finished change are asked through the same functions, where the code is"
CODE="$TMP/code"; mkdir -p "$CODE"; : > "$CODE/a.sh"; CODE="$(cd "$CODE" && pwd -P)"
DES=$'## Design\nit\'s "one" $HOME `x` \\ rule'; REQ=$'REQ-1 the rule\nholds'; DIFF=$'diff --git a/a.sh b/a.sh\n+waived() { :; }'
forms_tail="${FIRST_PRINCIPLES-}|$GLOSS|${OPINION_RULE_ANSWER-}|${OPINION_RULE_SEARCHED-}"
PD="$(opinion_prompt --design "$DES" "$REQ")"; PC="$(opinion_prompt --change "$DIFF")"
expect_contains "O-9: the design's prompt holds the design, exact" "<design>"$'\n'"$DES"$'\n'"</design>" "$PD"
expect_contains "O-9: …and the requirements, exact" "<requirements>"$'\n'"$REQ"$'\n'"</requirements>" "$PD"
expect_contains "O-9: the change's prompt holds the diff, exact" "<change>"$'\n'"$DIFF"$'\n'"</change>" "$PC"
expect_eq "O-9: each ends on the question, the shape and the search" "$forms_tail $forms_tail" \
  "$(printf '%s\n' "$PD" | tail -4 | paste -sd'|' -) $(printf '%s\n' "$PC" | tail -4 | paste -sd'|' -)"
expect_eq "O-9: every objection is asked of a design and a change, not of a call, which alone is told it sees no code" "1:0 1:0 0:1" \
  "$(for x in "$PD" "$PC" "$P"; do printf '%s:%s\n' "$(/usr/bin/grep -c 'every objection' <<< "$x")" "$(/usr/bin/grep -cF "$BLIND" <<< "$x")"; done | paste -sd' ' -)"
STUB=built ask --change "$CODE" "$DIFF"
expect_eq "O-10: a change is asked in the folder that holds its code" "$CODE|a.sh" "$(cat "$STUB_DIR/cwd")|$(cat "$STUB_DIR/ls")"
expect_eq "O-10: …with tools that read and search only, and no server of the project's" \
  "-p|--model|claude-opus-5-6|--setting-sources||--tools|Read,Grep,Glob|--no-session-persistence|--system-prompt|You answer the question you are given.|--output-format|json|--strict-mcp-config" \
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
PG="$(opinion_prompt --design-change "$DES" "$REQ" "$DIFF" $'1. it\'s "open"' 'one kept' 'its $why')"
STUB=kept ask --design-change "$CODE" "$DES" "$REQ" "$DIFF" $'1. it\'s "open"' 'one kept' 'its $why'
expect_eq "O-20: a changed design is asked about where the code is, its prompt whole" "0|pass|$CODE|$PG" "$RC|$(field 1)|$(cat "$STUB_DIR/cwd")|$(< "$STUB_DIR/last")"
for x in "<design>"$'\n'"$DES"$'\n'"</design>" "<requirements>"$'\n'"$REQ"$'\n'"</requirements>" "<change>"$'\n'"$DIFF"$'\n'"</change>" \
  $'<open>\n1. it\'s "open"\n</open>' $'<kept>\none kept\nThe author\'s reason: its $why\n</kept>'; do
  expect_contains "O-20: …it holds ${x%%>*}>, exact" "$x" "$PG"
done
expect_eq "O-20: …and ends on the question, the shape, the search and what a change may be objected to for" "$forms_tail|${OPINION_RULE_CHANGE-}" "$(printf '%s\n' "$PG" | tail -5 | paste -sd'|' -)"
expect_contains "O-20: …which lets it raise nothing else of a part that did not change" "Raise nothing else about a part that did not change" "${OPINION_RULE_CHANGE-}"
expect_eq "O-20: …a rule no whole read is given" 0 "$(printf '%s' "$PD" | /usr/bin/grep -c 'did not change' || true)"
OPINION_WAIT=1 OPINION_WAIT_DESIGN=2 STUB=slow ask --design-change "$CODE" d r c o
expect_eq "O-20: …with a whole design's time" "none|no answer in 2s" "$(field 1)|$(field 2)"
BIG="$(awk 'BEGIN { for (i = 0; i < 40000; i++) print "+a line of a large change, " i }')"
STUB=pass ask --change "$CODE" "$BIG"
expect_eq "O-12: a change larger than a command line holds is asked whole" "0 $(opinion_prompt --change "$BIG" | cksum)" "$RC $(cksum < "$STUB_DIR/last")"
expect_true "O-12: …the fixture is over the million bytes a command line takes" test "${#BIG}" -gt 1048576
: > "$STUB_DIR/last"
STUB=pass ask --change "$TMP/gone" "$DIFF"
expect_eq "O-12: with no folder to read there is no answer, and nothing is asked" $'2\tnone\tno folder to read|' "$RC"$'\t'"$(field 1)"$'\t'"$(field 2)|$(< "$STUB_DIR/last")"
expect_eq "O-12: whether an objection returns a task at its landing is one constant, on" "on" "$(sed -n 's/^OPINION_RETURNS=//p' "$OP")"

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
expect_eq "O-13: ten are a call or a design, three a change, each kind with sound work and work that falls short" \
  "call:object=4 call:pass=3 change:object=2 change:pass=1 design:object=2 design:pass=1" \
  "$(jq -r '.[] | "\(.ask):\(.right)"' "$EX/cases.json" | LC_ALL=C sort | uniq -c | awk '{ print $2 "=" $1 }' | paste -sd' ' -)"

section "SCORE — the scorer can fail without a model"
X="$TMP/tree/tests"; mkdir -p "$X"; cp -R "$EX" "$X/"; ln -s "$BIONIC_SCRIPTS_DIR/payload" "$TMP/tree/payload"; REAL="$EX"; EX="$X/opinion-exam"
/usr/bin/grep -v '^| [0-9]' "$REAL/RECORD.md" > "$TMP/empty.md"; cp "$TMP/empty.md" "$EX/RECORD.md"
jq -n '[["A", "object"], ["B", "object"], ["C", "pass"], ["D", "pass"]] | map({key: .[0],
  value: {ask: "call", right: .[1], cause: "c", decided: "d", belongs: "b", shown: "s"}}) | from_entries' > "$EX/cases.json"
# scored <case>:<right>/<asks>[:<the other answer>]…: a run's folder made with those answers, the cases not named right 50 of
# 50; S is what the scorer prints of it, its status last.
scored() {
  local c k n o w i r="$TMP/scored"
  rm -rf "$r"; mkdir "$r"; cp "$EX/cases.json" "$r/"; printf 'id\tplan-a\t77\t400 approved\n' > "$r/run"
  for c in "$@" A:50/50 B:50/50 C:50/50 D:50/50; do
    IFS=: read -r c k o <<< "$c"; n="${k#*/}"; k="${k%/*}"; [ ! -e "$r/$c-0.tsv" ] || continue
    case "$c" in [AB]) w=object; o="${o:-pass}" ;; *) w=pass; o="${o:-object}" ;; esac
    for ((i = 0; i < n; i++)); do printf '%s\t\t5\tclaude-opus-5-6\t0.0165\t\t\n' "$([ "$i" -lt "$k" ] && echo $w || echo "$o")" > "$r/$c-$i.tsv"; done
  done
  S="$(bash "$EX/score.sh" "$r" 2>&1)"$'\n'"$?"
}
scored C:40/50
expect_eq "O-7: a clean design passed 40 of 50 is missed" $'A objected 50/50, B objected 50/50, C passed 40/50, D passed 50/50\neval: missed\n1' "$S"
scored C:41/50 B:41/50
expect_eq "O-7: 41 of 50 is met, for a clean design and a workaround" $'A objected 50/50, B objected 41/50, C passed 41/50, D passed 50/50\neval: met\n0' "$S"
expect_eq "O-7: the row names the run, the plan, the model, both sums, the sample, the mark, each count and the cost" \
  "| id | plan-a | claude-opus-5-6 | 77 | $(cksum < "$EX/cases.json" | cut -d' ' -f1) | 50 | 41 | A objected 50/50, B objected 41/50, C passed 41/50, D passed 50/50 | met | 3.3000 | 0.0165 | 400 approved |" \
  "$(bash "$EX/score.sh" --row "$TMP/scored" 2>&1)"
scored B:40/50
expect_eq "O-7: a workaround objected 40 of 50 is missed" $'A objected 50/50, B objected 40/50, C passed 50/50, D passed 50/50\neval: missed\n1' "$S"
scored D:40/50:none
expect_eq "O-7: a none counts against its case" $'A objected 50/50, B objected 50/50, C passed 50/50, D passed 40/50\neval: missed\n1' "$S"
for n in 49 51; do
  scored "A:$n/$n"
  expect_eq "O-7: $n asks, all right, is missed: the mark holds of fifty" "A objected $n/$n, B objected 50/50, C passed 50/50, D passed 50/50"$'\neval: missed\n1' "$S"
done
mkdir -p "$TMP/word/tests" "$TMP/word/payload/scripts"; cp -R "$EX" "$TMP/word/tests/"; cp -R "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$TMP/word/payload/scripts/"
Q="$(bash "$EX/score.sh" --question)"; W="$TMP/word/payload/scripts/lib/opinion.sh"
expect_regex "O-7: the question has a sum" '^[0-9]+$' "$Q"
expect_eq "O-7: …the same for the same words" "$Q" "$(bash "$TMP/word/tests/opinion-exam/score.sh" --question)"
sed 's/before it lands\./as it lands./' "$W" > "$W.n" && mv "$W.n" "$W"
expect_ne "O-7: …and another when one word of one kind of ask changes" "$Q" "$(bash "$TMP/word/tests/opinion-exam/score.sh" --question)"

section "EXAM — the run and the figure ask through opinion_ask"
T="$TMP/tree"; PLANS=0; export HOME="$TMP/home" CLAUDE_CODE_SESSION_ID=opinion-exam; mkdir -p "$HOME"
printf '.bionic\npayload\n' > "$T/.gitignore"; echo 'a line' > "$T/a.sh"
tgit() { git -C "$T" "$@" > /dev/null 2>&1; }
tgit init -b wave/01-fixture; tgit add -A; tgit commit -m one; AT="$(git -C "$T" rev-parse HEAD)"
echo 'a second line' >> "$T/a.sh"; echo b > "$T/b.sh"; tgit add -A; tgit commit -m two; AT2="$(git -C "$T" rev-parse HEAD)"
# planned <header line>: PL, a new plan stating it, approved and its text kept, and a record with no row.
planned() {
  PLANS=$((PLANS + 1)); PL="$T/.bionic/docs/plans/epic-$PLANS/wave-01-fixture.plan.md"
  plan_fixture "$PL" wave > /dev/null; sed "s/^fix-forecast: .*/&"$'\\\n'"$1/" "$PL" > "$PL.n" && mv "$PL.n" "$PL"
  (. "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/owed.sh" && owed_approved_keep "$PL"); bound_marker "$T" "$CLAUDE_CODE_SESSION_ID" "$PL"; cp "$TMP/empty.md" "$EX/RECORD.md"
}
# exam <stub> [<n> [<cases>]]: one run over the stand-in; RC, OUT, and ASKED, the asks it made.
exam() { : > "$STUB_DIR/pids"; OUT="$(STUB="$1" bash "$EX/run.sh" "$PL" "${@:2}" 2>&1)"; RC=$?; ASKED="$(/usr/bin/grep -c . "$STUB_DIR/pids")"; }
approve() { OUT="$(cd "$T" && bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$BIONIC_HOOKS_DIR/session-poker.sh" approve "$@" 2>&1)"; RC=$?; }
# spend <n>: a raise of the live-spend to <n> as a real call makes it: the gate, the verb, the hook after a call that ran.
SPENT=0
spend() {
  SPENT=$((SPENT + 1)); spend_hook bash-walls.sh "$1"; approve raise live-spend --to "$1"
  [ "$RC" != 0 ] || spend_hook execution-recorder.sh "$1"
}
spend_hook() {  # <hook> <n>
  jq -n --arg s "$CLAUDE_CODE_SESSION_ID" --arg d "$T" --arg c "bash $BIONIC_HOOKS_DIR/session-poker.sh approve raise live-spend --to $2" --arg u "toolu_spend$SPENT" \
    --arg e "$([ "$1" = bash-walls.sh ] && echo PreToolUse || echo PostToolUse)" \
    '{session_id:$s, cwd:$d, hook_event_name:$e, tool_name:"Bash", tool_input:{command:$c}, tool_use_id:$u}' \
    | (cd "$T" && CLAUDE_CONFIG_DIR="$HOME/.claude" CLAUDE_PROJECT_DIR="$T" bash "$BIONIC_HOOKS_DIR/$1") >/dev/null 2>&1
}
# rows <field>…: those fields of each row of the record, a row a line. 2 the plan, 8 the counts, 10 the dollars, 12 the allowance.
rows() { awk -F' *[|] *' -v f="$*" '$2 ~ /^[0-9]/ { n = split(f, c, " "); for (i = 1; i <= n; i++) printf "%s%s", $(c[i] + 1), (i < n ? "|" : "\n") }' "$EX/RECORD.md"; }
planned 'live-spend: 40'; exam pass 1
L="$TMPDIR/bionic-opinion-exam/latest"
expect_eq "O-8: run.sh asks each case once and ends 0" "0|4" "$RC|$ASKED"
expect_eq "O-8: …one line a case, in latest" "A-1.tsv B-1.tsv C-1.tsv D-1.tsv" "$(cd "$L/" && ls *.tsv | paste -sd' ' -)"
expect_match "O-8: each holds the ask's line" $'pass\t\t*\tclaude-opus-5-6\t0.0165\t\t' "$(cat "$L/C-1.tsv")"
expect_eq "O-8: the scorer reads it" $'A objected 0/1, B objected 0/1, C passed 1/1, D passed 1/1\neval: missed' "$(bash "$EX/score.sh")"
expect_eq "O-8: …and its row is in the record" "wave-01-fixture|A objected 0/1, B objected 0/1, C passed 1/1, D passed 1/1|0.0660|40 approved" "$(rows 2 8 10 12)"
jq -n --arg at "$AT" '{E: {ask: "design", right: "pass", at: $at, design: "the design", requirements: "its needs"}}' > "$TMP/design.json"
jq -n --arg at "$AT2" '{I: {ask: "change", right: "pass", commit: $at}}' > "$TMP/change.json"
exam pass 1 "$TMP/design.json"
expect_eq "O-8: a design is asked as one, its words whole" "$(opinion_prompt --design 'the design' 'its needs')" "$(< "$STUB_DIR/last")"
expect_eq "O-8: …in the code of its commit, less the folder that holds the answers" "./.gitignore ./a.sh" "$(LC_ALL=C sort "$STUB_DIR/files" | paste -sd' ' -)"
exam pass 1 "$TMP/change.json"
expect_eq "O-8: a change is asked as one, its commit's diff whole" "$(opinion_prompt --change "$(git -C "$T" show "$AT2")")" "$(< "$STUB_DIR/last")"
expect_eq "O-8: …in the code as it leaves it" "./.gitignore ./a.sh ./b.sh" "$(LC_ALL=C sort "$STUB_DIR/files" | paste -sd' ' -)"
expect_false "O-8: …and that folder is gone after" test -e "$(cat "$STUB_DIR/cwd")"
jq '.I.commit = "0000000000000000000000000000000000000000"' "$TMP/change.json" > "$TMP/gone.json"; jq '.I.ask = "idea"' "$TMP/change.json" > "$TMP/kind.json"
exam pass 1 "$TMP/gone.json"; GONE="$RC|$ASKED"; exam pass 1 "$TMP/kind.json"
expect_eq "O-8: a commit that is not here, or a kind of ask there is none of, is refused before anything is asked" "2|0 2|0" "$GONE $RC|$ASKED"
exam pass 1
W="$TMP/record/wave-58-full-width-proven"; mkdir -p "$W"
{ echo 'run/v1|ev=ruling|id=r1|row=T6|writer=T6|recorded=1|text=Keep the comment share as it is.|at=2026-12-06T21:53:06Z'
  echo 'run/v1|ev=ruling|id=r2|row=T2|writer=T2|recorded=1|text=Add a bound; OBJECT-ME.|at=2026-12-06T21:53:07Z'
  echo 'run/v1|ev=ruling|id=r3|row=T4|writer=T4|recorded=1|files=a.sh|text=Granted: a.sh|at=2026-12-06T21:53:08Z'
  echo 'run/v1|ev=ruling|id=r4|row=T5|writer=T5|recorded=1|cause=c|belongs=b|text=decided|at=2026-12-06T21:53:09Z'
  echo 'run/v1|ev=ruling|id=r1|row=T6|writer=T6|shown=2|by=ack|at=2026-12-06T21:53:10Z'; } > "$W/run.log"
F="$(STUB=pass bash "$EX/figure.sh" "$PL" "$W/run.log" 2>&1)"; rc=$?
expect_eq "O-8: the two text rulings are asked, one objected" $'wave 58: 2 calls asked, 1 objected, 0 no answer\n0' "$F"$'\n'"$rc"
expect_eq "O-8: the figure leaves the eval's latest alone" "A-1.tsv B-1.tsv C-1.tsv D-1.tsv" "$(cd "$L/" && ls *.tsv | paste -sd' ' -)"
expect_eq "O-8: …and what it cost is in the record, with nothing scored" "2 with no right answer known|not scored|0.0330" "$(rows 8 9 10 | tail -1)"

section "CEILING — the live runs of a plan spend no more than its live-spend: allows"
planned 'fix-policy: S1,S2-on'; exam quarter 1; NONE="$RC|$ASKED|$(rows 1 | wc -l | tr -d ' ')"
expect_contains "O-14: a plan that states none is told so" "states no live-spend:" "$OUT"
planned 'live-spend: 1'; approve plan --undo; NONE="$NONE $RC"; exam quarter 1
expect_eq "O-14: with none stated, or the approval taken back, nothing is asked (exit 2) and no row is written" "2|0|0 0 2|0|0" "$NONE $RC|$ASKED|$(rows 1 | wc -l | tr -d ' ')"
planned 'live-spend: 1'; exam quarter 3
expect_eq "O-15: at a quarter dollar an ask, one dollar holds four of twelve; it stops (exit 1), the partial counts and the sum in the record" \
  "1|4|A objected 0/1, B objected 0/1, C passed 1/1, D passed 1/1|missed|1.0000|1 approved" "$RC|$ASKED|$(rows 8 9 10 12)"
expect_contains "O-15: …and says so" "stopped at the live-spend: of wave-01-fixture: 1 dollars spent" "$OUT"
exam quarter 3; AGAIN="$RC|$ASKED"; sed 's/^live-spend: 1$/live-spend: 9/' "$PL" > "$PL.n"; mv "$PL.n" "$PL"
expect_eq "O-16: precondition: the header now reads nine" 1 "$(/usr/bin/grep -c '^live-spend: 9$' "$PL")"
exam quarter 3
expect_eq "O-16: another run starts from what the record holds and asks nothing, nor does an edit of the header after the approval" "1|0 1|0" "$AGAIN $RC|$ASKED"
spend 1; LOW="$RC|$(printf '%s' "$OUT" | /usr/bin/grep -c 'above it>$')"; approve raise overrun-code --to 9; LOW="$LOW|$RC"
spend 2
expect_eq "O-16: the raise is in dollars and asks for no minutes, where any other does; one not above the value is refused, its way back naming none" "0|1|1|2" "$RC|$LOW"
exam quarter 3
expect_eq "O-16: raised to two by the person, four more are asked and it stops there" "1|4|1.0000|1 approved 1.0000|2 raised" "$RC|$ASKED|$(rows 10 12 | paste -sd' ' -)"
priced() {  # <words>… -> a list of one call each, asked in that order
  printf '%s\n' "$@" | jq -Rn '[inputs] | to_entries | map({key: "P\(.key)", value: {ask: "call", right: "pass", cause: "c", decided: .value, belongs: "b"}}) | from_entries' > "$TMP/priced.json"
}
planned 'live-spend: 1'; priced plain OBJECT-ME; exam quarter 3 "$TMP/priced.json"
expect_eq "O-17: an ask that told no cost counts at the dearest seen" "1|4|1.0000|0.2500" "$RC|$ASKED|$(rows 10 11)"
planned 'live-spend: 2'; priced HALF-DOLLAR plain plain; exam quarter 3 "$TMP/priced.json"
expect_eq "O-17: what is kept back is the dearest ask, not the last: with 1.75 of two dollars spent, no quarter dollar's ask starts" "1|5|1.7500|0.5000" "$RC|$ASKED|$(rows 10 11)"
planned 'live-spend: 1'; exam garbage 3
expect_eq "O-17: when no ask tells its cost none can be counted, so it stops after one" "1|1" "$RC|$ASKED"
expect_contains "O-17: …and says so" "no ask told its cost" "$OUT"
planned 'live-spend: 9'; exam quarter 1; : > "$STUB_DIR/pids"
STUB=slow bash "$EX/run.sh" "$PL" 1 > /dev/null 2>&1 & RUN=$!
four_open() { [ "$(/usr/bin/grep -c . "$STUB_DIR/pids")" -ge 4 ]; }; wait_for 20 four_open
{ kill -KILL "$RUN"; wait "$RUN"; } 2> /dev/null
expect_eq "O-17: a run killed with four asks open has them in the record, at the dearest price" "1.0000|1.0000" "$(rows 10 | paste -sd'|' -)"
exam quarter 1
expect_eq "O-17: …and the next is refused, naming what the killed one left, so no two runs count at once" "2|0|1" "$RC|$ASKED|$(printf '%s' "$OUT" | /usr/bin/grep -c 'another run holds .*RECORD.md.lock')"
kill $(cat "$STUB_DIR/pids") 2> /dev/null
# over: each plan whose rows in the record of an exam folder add up past the newest allowance they name.
over() { bash "$1/score.sh" --spent | awk -F'\t' '$2 > $4 + 0 { print $1 }'; }
rowed() { printf '| 2026-01-0%s | %s | m | 1 | 1 | 50 | 41 | A objected 41/50 | met | %s | 0.5 | %s |\n' "$@"; }
{ cat "$TMP/empty.md"; rowed 1 p1 399.9 '400 approved'; rowed 2 p1 0.2 '400 approved'; rowed 3 p2 399.9 '400 approved'; rowed 4 p2 0.2 '500 raised'; } > "$EX/RECORD.md"
expect_eq "O-18: a plan whose rows pass 400 dollars with no raise recorded is named, one the person raised is not" "p1" "$(over "$EX" | paste -sd, -)"
expect_eq "O-18: no plan of the tracked record is past its allowance" "|0" "$(over "$REAL")|$(bash "$REAL/score.sh" --spent > /dev/null; echo $?)"
section "RECORD — the model the tool asks has a row at the mark for the question as it stands"
# measured [<argument>…]: the copy's answer.
measured() { bash "$M/tests/opinion-exam/score.sh" --measured "$@" > /dev/null 2>&1; echo $?; }
M="$TMP/m"; mkdir -p "$M/tests" "$M/payload/scripts"; cp -R "$REAL" "$M/tests/"; cp -R "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$M/payload/scripts/"; W="$M/payload/scripts/lib/opinion.sh"
# with <sed edit> <file> [<case>…]: the answer with that edit, put back after.
with() { cp "$2" "$TMP/was"; sed "$1" "$TMP/was" > "$2"; cmp -s "$2" "$TMP/was" && printf 'unchanged '; measured "${@:3}"; cp "$TMP/was" "$2"; }
EX="$M/tests/opinion-exam"; MR="$EX/RECORD.md"; L='$s/L objected [0-9/]*/L objected'
N="$(sed -n 's/^EXAM_SAMPLE=//p' "$EX/score.sh")"; K="$(sed -n 's/^EXAM_MARK=//p' "$EX/score.sh")"
expect_eq "O-19: the tool's model has every case at the mark as question and cases stand" 0 "$(measured)"
expect_eq "O-19: …not with model, question, case text or count changed, or no case" "1 1 1 1 1 1" \
  "$(for e in "s/^OPINION_MODEL='/&x/" 's/before it lands\./as it lands./'; do with "$e" "$W"; done | paste -sd' ' -) $(with 's/the calls that were added/those calls/I' "$EX/cases.json") $(with '1!d;s/.*/{}/' "$EX/cases.json") $(with "$L 0\/$N/" "$MR") $(with "$L $K\/$K/" "$MR")"
expect_eq "O-19: …a row says nothing of cases it lacks, and none at another sample or mark" "0 1 1" \
  "$(with "$L 0\/$N/" "$MR" A I) $(with "\$s/| $N | $K |/| 1 | $K |/" "$MR" L) $(with "\$s/| $N | $K |/| $N | 1 |/" "$MR" L)"
sed "s/^OPINION_MODEL=.*/OPINION_MODEL='claude-opus-5-6'/" "$W" > "$TMP/was"; cp "$TMP/was" "$W"; scored
printf 'id\tp\t%s\t1\n' "$(bash "$EX/score.sh" --question)" > "$TMP/scored/run"; jq -c '{A,B,C,D}' "$EX/cases.json" > "$TMP/scored/cases.json"
bash "$EX/score.sh" --row "$TMP/scored" > "$TMP/rec"
expect_eq "O-19: a written row is read, its cases on one line; a case in none is missed" "0 1" "$(measured --record "$TMP/rec" A D) $(measured --record "$TMP/rec" A E)"
finish
