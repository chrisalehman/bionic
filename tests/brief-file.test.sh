#!/bin/bash
# tests/brief-file.test.sh — `session-poker.sh brief <row> [<name>]`: the dispatch brief rendered whole.
#
#   §RENDER  a review brief's range starts at the last proof's head; the Questions and Lands-red are rendered;
#            a row's section is its judgment, and a row with none is marked absent in words; every verb the
#            file names is listed; a section naming no verb, or typing a contract label, is refused with
#            nothing written; a brief this verb did not render is never rewritten.
#   §RULINGS the brief of a review that reads structure names each call since approval, no answer; no other review's does.
#   §FILES   a brief's Files are its Files cell, it names no test to run, and no brief carries Lands-on or a
#            landing-bar line.
#   §NAMES   the dispatch wall: a dispatch that binds a plan row names its row's rendered brief file on the
#            prompt's first line, or is refused with the render to run; the file's path and sum go on the
#            roster row; a read-only dispatch that binds no row needs no file.
#   §NO-SUITE a task whose files name no shell suite renders with no slot, is admitted by the dispatch check as
#            rendered, and is named by the tick's FILL line; a doc page and a delete-only task go the same way.
#   §REUSE   a build, test or correction row with no search for code to reuse in its section is refused at the put
#            and at dispatch, each showing the line's two forms.
#   §NO-LANDS a brief names no landing: a `Lands-on:` line typed in one is read as nothing, and a dispatch's roster
#            row carries no `lands_on=`.
#   §PROSE   with one brief file, prose in the prompt naming other suites changes neither the verdict nor
#            the roster contract.
#   §SUM     a file edited after its render, or marked before sums existed, is refused; a roster row that
#            carries no brief path or sum is not refused by amend or hold.
#   §LIFT    the library carries one reader and no lift; a row dispatch's roster contract is its brief file's
#            as that reader reads it, and a label typed only in the prompt's prose changes nothing; amend,
#            hold and extend keep the row's brief path and sum.
#   §KEPT-SECTION a row's section renders only as approved or as task-add recorded it; one edited after either, a
#            bare row's included, is refused, naming rule; amend, hold and task-add leave the plan's bytes as they were;
#            a born row's section edited, then shown by plan-amend and approved on the person's words, renders.
#   §USERS   a row's brief lists each use of the functions its `changes:` line names, by file and line, at the
#            working head; a row saying none lists none.
#   §FIXES-READ a review whose question is unconfirmed is briefed to read the fixes alone: from the failed reading's
#            head to the working head, its findings and each fix task with its landing.
#   §DIAGNOSIS-READ a review after a failed confirming read and its diagnosis holds the diagnosis and asks whether
#            its cause is gone.
#   §REVIEW-RUNS an approved review row starts with no role typed, as the one role its questions are dealt to; its
#            brief carries the task cell's reruns mark in the row's own words, beside the range it reads, and it stays a
#            reader with no tree; a row whose questions are two roles' is refused naming the deal.
#   §FIX-CLASS the brief of a fix born of findings names each with its title, then the fix-class block's words, which
#            the builder role pages carry too; a row born of no finding is asked for no class.
#   §FIX-RECORD a fix's record in the wave's record folder names its class and a planted case in flush-left lines; the
#            landing's publish refuses a fix whose record lacks either, and asks nothing of a row born of no finding.

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
. "$(dirname "$0")/lib/fixed-reading.sh"
POKER="${BIONIC_HOOKS_DIR}/session-poker.sh"
S46_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/proof.sh"
. "$(dirname "$0")/session-poker.prelude.sh"

section "§RENDER: the brief is the row, its section and the reader's answers, and nothing typed"
BR="$(make_repo brief-render)"
cm() { git -C "$BR" commit -q --allow-empty -m "$1" && git -C "$BR" rev-parse HEAD; }
( cd "$BR" && git checkout -q -b wave/01-fixture )
O="$(cm old)"; A="$(cm a)"; B="$(cm b)"; C="$(cm c)"; HD="$(cm head)"
REC="$BR/.bionic/docs/record/wave-01-fixture"; BD="$REC/briefs"; mkdir -p "$BD"
BP="$BR/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"; mkdir -p "${BP%/*}"
{ fr_top "${O:0:9}"
  printf '| T1 | 4 | build | the build with a section | — | 30 | REQ-1 | lib/a.sh, tests/a.test.sh | — |\n'
  printf '| T2 | 4 | build | the build with none | — | 30 | REQ-1 | lib/b.sh, tests/b.test.sh | — |\n'
  printf '| T3 | 4 | build | a section naming no verb | — | 30 | REQ-1 | lib/c.sh, tests/c.test.sh | — |\n'
  printf '| T4 | 4 | build | a section typing a contract | — | 30 | REQ-1 | lib/d.sh, tests/d.test.sh | — |\n'
  printf '| T5 | 4 | build | a verb built here, named in its section | — | 30 | REQ-1 | hooks/session-poker.sh, tests/e.test.sh | — |\n'
  printf '| V1 | 5 | verify | walk | — | 30 | REQ-1 | record/wave-01-fixture/walk.md | record/wave-01-fixture/walk.md |\n'
  printf '| V2 | 5 | verify | criteria | — | 30 | REQ-1 | record/wave-01-fixture/criteria.md, record/wave-01-fixture/walk.md | record/wave-01-fixture/criteria.md |\n'
  printf '| R1 | 6 | review | the critic reads it · questions: adversarial,structure | — | 30 | REQ-1 | record/wave-01-fixture/critic-adversarial.md, record/wave-01-fixture/critic-structure.md | — |\n'
  printf '| R2 | 6 | review | the auditor reads it · questions: evidence | — | 30 | REQ-1 | record/wave-01-fixture/auditor-evidence.md | — |\n\n'
  printf '## T1 — the build with a section\n\nResearch to read: record/wave-01-fixture/research.md\nRulings: render again with bash /x/hooks/session-poker.sh brief T1 once this section changes.\n\n'
  printf '## T3 — naming no verb\n\nRun bash /x/hooks/session-poker.sh floor-run first.\n\n'
  printf '## T4 — typing a contract\n\nFiles: lib/x.sh\n\n'
  printf '## T5 — a verb built here\n\nRun bash /x/hooks/session-poker.sh floor-run first.\n\n'
} > "$BP"
bind_marker "$BR" "$BP"
t=2026-11-01T00:00
BLOG="$(run_log "$BP")"; cat > "$BLOG" <<EOF
run/v1|ev=step|n=4|at=${t}:00Z
run/v1|ev=proof|kind=review|head=$O|question=adversarial|result=pass|scope=piece|at=${t}:01Z
run/v1|ev=proof|kind=review|head=$A|question=adversarial|result=flag|scope=piece|at=${t}:02Z
run/v1|ev=proof|kind=review|head=$A|question=structure|result=pass|scope=piece|at=${t}:03Z
run/v1|ev=proof|kind=review|head=$B|question=evidence|result=pass|scope=piece|at=${t}:04Z
run/v1|ev=proof|kind=regression|head=$C|rc=0|at=${t}:05Z
run/v1|ev=admitted|id=d1|row=T1|suite=a.test.sh|token=ext:ci|at=${t}:06Z
EOF
printf '# typed by hand before the brief was rendered\n' > "$BD/T2.md"; cp "$BD/T2.md" "$TMPROOT/T2.before"

poke "$BR" brief R1 w01-R1
expect_eq "R0 the review brief is written under its dispatch name (exit 0)" "0" "$RC"
expect_eq "R1 AC-6.3 its range starts at the last proof's head of its questions and ends at the working head" \
  "Reviewed range: $A..$HD" "$(grep '^Reviewed range:' "$BD/w01-R1.md" | sed 's/ (scope: [a-z]*)$//')"
expect_eq "R1b a range that starts past the base prints scope: piece beside it, which a record of it registers on" \
  "Reviewed range: $A..$HD (scope: piece)" "$(grep '^Reviewed range:' "$BD/w01-R1.md")"
expect_eq "R2 its Questions are the row's, rendered" "Questions: adversarial, structure" "$(grep '^Questions:' "$BD/w01-R1.md")"
cp "$BLOG" "$TMPROOT/log.proofs"; printf 'run/v1|ev=step|n=4|at=%s:00Z\n' "$t" > "$BLOG"
poke "$BR" brief R1 first-R1
expect_eq "R2b with no proof held, the range starts at the base and prints scope: whole" \
  "Reviewed range: ${O:0:9}..$HD (scope: whole)" "$(grep '^Reviewed range:' "$BD/first-R1.md")"
cp "$TMPROOT/log.proofs" "$BLOG"

poke "$BR" brief T1 w01-T1
expect_eq "R3 a build row with a section of its own renders (exit 0)" "0" "$RC"
judg() { awk '/^## Judgment/ { f = 1; next } f' "$BD/$1.md"; }
expect_contains "R3b …the section's words are its judgment" "Research to read: record/wave-01-fixture/research.md" "$(judg w01-T1)"
expect_eq "R3d …its Files are the Files cell's, and it names no test to run: no Suites and no Re-executes line" \
  "1|0" "$(grep -c '^Files: .*tests/a.test.sh' "$BD/w01-T1.md")|$(grep -c '^Suites:\|^Re-executes:' "$BD/w01-T1.md")"
expect_eq "R3e …it names the builders' checks page by its path, and a review's brief names none" "1|0" \
  "$(grep -c '^Your work is read against the checks in .*/context/checks-build.md, ' "$BD/w01-T1.md")|$(grep -c 'checks-build.md' "$BD/w01-R1.md")"
expect_eq "R4 the row's admitted red is its Lands-red, with the evidence the writer writes" \
  "Lands-red: a.test.sh until ext:ci|Red-evidence: .bionic/docs/record/wave-01-fixture/w01-T1-red.md" \
  "$(grep '^Lands-red:\|^Red-evidence:' "$BD/w01-T1.md" | tr '\n' '|' | sed 's/|$//')"
expect_absent "R4b …and a row with none has no Lands-red line (beside R4's, the same reader)" "Lands-red:" "$(cat "$BD/w01-R1.md")"

poke "$BR" brief T2
expect_eq "R5 a brief this verb did not render is not rewritten (exit 1)" "1" "$RC"
expect_true "R5b …it is byte for byte as it was" cmp -s "$TMPROOT/T2.before" "$BD/T2.md"
poke "$BR" brief T2 w01-T2
expect_eq "R6 a row with no section renders under its dispatch name (exit 0)" "0" "$RC"
expect_contains "R6b …its judgment marked absent, in words" "NO JUDGMENT: the plan has no section for T2" "$(judg w01-T2)"
expect_contains "R6c …beside the way to give it one" "brief T2 w01-T2" "$(judg w01-T2)"
poke "$BR" brief T2 w01-T2
expect_eq "R6d a second render of a row not yet dispatched replaces its own file (exit 0)" "0" "$RC"

BF_SHAPE="$(bash -c '. "$1" && printf %s "$PROOF_RECORD_SHAPE"' _ "$BIONIC_HOOKS_DIR/poker/proof.sh")"
bf_shape() { grep -cFx "Record shape: $BF_SHAPE" "$BD/$1.md"; }
poke "$BR" brief V1 w01-V1
expect_eq "R6e a walk row's brief carries the shape right after Expected artifact" "0|1|1" \
  "$RC|$(bf_shape w01-V1)|$(grep -A1 '^Expected artifact:' "$BD/w01-V1.md" | grep -c '^Record shape: ')"
expect_eq "R6f …naming the header, the four words and the verdict: line" "3" \
  "$(grep -o 'columns AC and verdict\|UNVERIFIABLE or WAIVED\|line: verdict: <VERDICT>' <<< "$BF_SHAPE" | wc -l | tr -d ' ')"
poke "$BR" brief V2 w01-V2
expect_eq "R6g a row whose Files name the walk's record carries it, a build row none" "0|1|0" "$RC|$(bf_shape w01-V2)|$(bf_shape w01-T1)"

VL="$(bash "$POKER" 2>&1 | sed -n 's/.*session-poker\.sh \([a-z][a-z-]*\).*/\1/p' | sort -u)"
NAMED="$(cat "$BD/w01-T1.md" "$BD/w01-T2.md" "$BD/w01-R1.md" | grep -o 'session-poker\.sh [a-z][a-z-]*' | sed 's/^session-poker\.sh //' | sort -u)"
expect_contains "R7 setup: the verb listing is read" "brief" "$VL"
expect_contains "R7b setup: the rendered briefs name a verb" "brief" "$NAMED"
expect_eq "R7c AC-6.3 every verb a rendered brief names is in the verb listing" "" "$(comm -23 <(printf '%s\n' "$NAMED") <(printf '%s\n' "$VL"))"

poke "$BR" brief T3 w01-T3
expect_eq "R8 a section naming a verb the listing lacks is refused (exit 1)" "1" "$RC"
expect_contains "R8b …the refusal names it" "floor-run" "$OUT"
expect_false "R8c …and nothing is written" test -e "$BD/w01-T3.md"
expect_contains "R8d …before the plan's approval it says to correct the section" "correct the plan's section for T3" "$OUT"
poke "$BR" brief T5 w01-T5
expect_eq "R8e the same section on a row whose Files name hooks/session-poker.sh renders (exit 0)" "0" "$RC"
expect_contains "R8f …its brief says in one line which verbs it names that are not built yet" \
  "Verbs this brief names that are not built yet: floor-run" "$(cat "$BD/w01-T5.md")"
expect_contains "R8g …beside the section's own words (the same file)" "session-poker.sh floor-run first" "$(judg w01-T5)"
poke "$BR" brief T4 w01-T4
expect_eq "R9 a section typing a contract label is refused: the contract is rendered (exit 1)" "1" "$RC"
expect_contains "R9b …the refusal names the label" "Files:" "$OUT"
expect_false "R9c …and nothing is written" test -e "$BD/w01-T4.md"
poke "$BR" brief T1 w01-T2
expect_eq "R10 a name another row's dispatch carries is refused (exit 1)" "1" "$RC"
expect_true "R10b …and the row's own file stands" test -s "$BD/w01-T1.md"

# A verb with no script before it is a command a writer cannot run.
lands_by() { grep '^Lands-by:' "$BD/$1.md"; }
land_sh() { lands_by "$1" | sed -n 's/^Lands-by: bash \(\/[^ ]*\/spawn-worktree\.sh\) ready --within <seconds under your Bash timeout>$/\1/p'; }
expect_true "R11 setup: the build brief carries a Lands-by line" test -n "$(lands_by w01-T1)"
expect_true "R11b the build brief's Lands-by names the script by its full path, then the verb" test -f "$(land_sh w01-T1)"
expect_true "R11c …and the review brief's does too (beside R11b, the same extractor)" test -f "$(land_sh w01-R1)"
expect_eq "R11d …one script for both briefs" "$(land_sh w01-T1)" "$(land_sh w01-R1)"
ROLE_BAD=""; ROLE_N=0
for rf in "$BIONIC_HOOKS_DIR"/../agents/*.md; do
  ROLE_N=$((ROLE_N + 1))
  grep -q 'ready --within' "$rf" || ROLE_BAD="$ROLE_BAD ${rf##*/}:none"
  grep 'ready --within' "$rf" | grep -qv 'spawn-worktree\.sh ready --within' && ROLE_BAD="$ROLE_BAD ${rf##*/}"
done
expect_eq "R12 setup: the six role files are read" "6" "$ROLE_N"
expect_eq "R12b each role file that names the landing verb has the script before it (and each names it)" "" "$ROLE_BAD"

section "§RULINGS: the brief of a review that reads structure names each call recorded since the plan's approval, with its facts and no answer, and no other review's does"
# fails-when: the brief reads the run's rulings and not calls_since, so a call from before the approval, a grant or an
# id-less own line is named, the call's facts or the landing's range are not, or the second opinion's answer is printed.
cat >> "$BLOG" <<EOF
run/v1|ev=ruling|id=r0|row=T1|writer=w01-T1|recorded=1|cause=a cause before approval|belongs=lib|kind=fences|leaves=the old path|text=t|at=${t}:07Z
run/v1|ev=ruling|writer=-|d=D3|cause=no page states it|belongs=the page|kind=removes|by=decision|at=${t}:08Z
run/v1|ev=approval|key=step3|by=fixture|said=approved|at=${t}:09Z
run/v1|ev=candidate|row=T1|base=$B|commit=$C|tree=.worktrees/01-T1|suites=a.test.sh|at=${t}:10Z
run/v1|ev=published|row=T1|commit=$C|kind=queue|by=-|why=-|suites=a.test.sh|at=${t}:11Z
run/v1|ev=ruling|id=r1|row=T1|writer=w01-T1|recorded=1793491212|cause=the cause|belongs=lib/a.sh|opinion=o1|answer=pass|by=rule|text=the decision session-poker.sh is|at=${t}:12Z
run/v1|ev=ruling|id=r2|row=T2|writer=-|recorded=1793491213|cause=the second cause|belongs=lib/b.sh|opinion=o2|answer=object|kept=over-objection|fallback=the named design does not fit|by=decision|text=the second decision|at=${t}:13Z
run/v1|ev=ruling|id=g1|row=T1|writer=w01-T1|recorded=1793491214|files=lib/z.sh|by=grant|text=granted: files lib/z.sh|at=${t}:14Z
EOF
poke "$BR" brief R1 rul-R1; RL_RC="$RC"; poke "$BR" brief R2 rul-R2
rl_lines() { grep '^call ' "$BD/$1.md" | paste -sd'|' -; }
rl_has() { grep -c "$1" "$BD/rul-R1.md"; }
expect_eq "RL-1 AC-8.5 the structure review's brief names r1 and r2 with cause, decision, belongs and the row's landed range, or - unlanded" \
  "0|call r1: the cause · the decision session-poker.sh is · lib/a.sh · ${B:0:12}..${C:0:12}|call r2: the second cause · the second decision · lib/b.sh · -" \
  "$RL_RC|$(rl_lines rul-R1)"
expect_eq "RL-1b …and no answer=, objection or fallback is anywhere in it" "0|0|0" \
  "$(rl_has 'answer=')|$(rl_has 'over-objection')|$(rl_has 'the named design does not fit')"
expect_eq "RL-1c …nor a call from before the approval, a grant or an id-less line" "0|0|0" \
  "$(rl_has 'a cause before approval')|$(rl_has 'granted: files')|$(rl_has 'no page states it')"
expect_eq "RL-2 a review brief with no structure question renders (exit 0) and holds none" "0|" "$RC|$(rl_lines rul-R2)"
poke "$BR" brief T1 gr-T1
expect_contains "RL-3 a ruling that grants a file to a row puts it on the row's brief's Files line" "lib/z.sh" "$(grep '^Files:' "$BD/gr-T1.md")"

section "§FILES: a brief's Files are the Files cell, it names no test to run, and no brief names a landing"
# fails-when: a brief prints a test list, drops a Files cell entry, or prints Lands-on.
FS="$(make_repo files-suites)"
( cd "$FS" && git checkout -q -b wave/01-fixture && git commit -q --allow-empty -m base )
FSREC="$FS/.bionic/docs/record/wave-01-fixture"; FSBD="$FSREC/briefs"; mkdir -p "$FSBD"
FSP="$FS/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"; mkdir -p "${FSP%/*}"
bf_top() { printf -- '---\ncanonical_sdlc_version: 15\nrigor: double\nscale: wave\nworking-branch: wave/01-fixture\n---\n\n# fixture\n\n'; plan_fixture_head; }
{ bf_top
  printf '| T1 | 4 | build | a section naming another suite | — | 30 | REQ-1 | lib/a.sh, tests/a.test.sh | — |\n'
  printf '| T2 | 4 | build | a section naming none | — | 30 | REQ-1 | lib/b.sh, tests/b.test.sh | — |\n\n'
  printf '## T1 — a section naming another suite\n\nRulings: none. Run z.test.sh too.\n\n'
  printf '## T2 — a section naming none\n\nRulings: none.\n'
} > "$FSP"
bind_marker "$FS" "$FSP"
printf 'run/v1|ev=step|n=4|at=2026-11-01T00:04:00Z\n' > "$(run_log "$FSP")"
poke "$FS" brief T1 fs-T1
expect_eq "fs1 a row whose section names another test renders (exit 0) with its Files cell whole" "0|Files: lib/a.sh, tests/a.test.sh" \
  "$RC|$(grep '^Files:' "$FSBD/fs-T1.md")"
poke "$FS" brief T2 fs-T2
expect_eq "fs2 a row with no such line reads its Files cell the same way" "0|Files: lib/b.sh, tests/b.test.sh" "$RC|$(grep '^Files:' "$FSBD/fs-T2.md")"
expect_eq "fs3 neither brief prints a test list, a Lands-on or a landing-bar line (beside fs1's Files line, the same files)" "0" \
  "$(grep -c '^Suites:\|^Re-executes:\|^Lands-on:\|^Landing bar:' "$FSBD/fs-T1.md" "$FSBD/fs-T2.md" | awk -F: '{ n += $NF } END { print n + 0 }')"

section "§NAMES: a dispatch that binds a plan row names its row's rendered brief file (AC-6.1)"
NR="$(make_repo wall-names)"
( cd "$NR" && git checkout -q -b wave/01-fixture && git commit -q --allow-empty -m base )
mkdir -p "$NR/tests" "$NR/lib"; printf '#!/bin/bash\n' > "$NR/tests/n.test.sh"
NREC="$NR/.bionic/docs/record/wave-01-fixture"; NBD="$NREC/briefs"; mkdir -p "$NBD"
NP="$NR/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"; mkdir -p "${NP%/*}"
{ printf -- '---\ngoverning-skill: canonical-sdlc\ncanonical_sdlc_version: 15\nrigor: double\nscale: wave\nworking-branch: wave/01-fixture\n---\n\n# fixture\n\n## Tasks\n\n'
  printf '| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n'
  printf '| N1 | 4 | build | the wall reads its brief | — | 30 | REQ-6 | lib/n.sh, tests/n.test.sh, record/wave-01-fixture/N1.md | — |\n'
  printf '| N2 | 4 | build | a code row whose files name no suite | — | 30 | REQ-1 | lib/n2.sh, record/wave-01-fixture/N2.md | — |\n'
  printf '| N3 | 4 | build | a page of the manual | — | 30 | REQ-1 | README.md, record/wave-01-fixture/N3.md | — |\n'
  printf '| N4 | 4 | build | a task that only deletes | — | 30 | REQ-1 | lib/old.sh, record/wave-01-fixture/N4.md | — |\n\n'
  printf '## N1 — the wall reads its brief\n\nRulings: the file is the contract.\n'
} > "$NP"
plan_fixture_reuse "$NP"
bind_marker "$NR" "$NP"
for n in 1 2 3 4; do printf 'run/v1|ev=step|n=%s|at=2026-10-04T00:0%s:00Z\n' "$n" "$n"; done > "$(run_log "$NP")"
printf 'run/v1|ev=approval|key=step3|by=fixture|said=approved|at=2026-10-04T00:05:00Z\n' >> "$(run_log "$NP")"
printf 'version=1\nkind=preflight-attestation\nsession_id=%s\nwritten_at=1785790000\nrepo=%s\n' "$SID" "$NR" > "$NR/.bionic/tmp/preflight-$SID.state"
chmod 600 "$NR/.bionic/tmp/preflight-$SID.state"
printf 'state=resting\nwhy=person\nat=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$NR/.bionic/tmp/watch-$SID.state"
: > "$TMPROOT/wall.jsonl"
WALL="${BIONIC_HOOKS_DIR}/dispatch-preflight.sh"
# No reader counts the wall's `launching` and `refused` lines, so WROW reads past them.
wall() {  # <name> <subagent type> <prompt> -> WV (allow|deny), WR (the deny reason), WROW (the live roster row, its clock off)
  local p; rm -f "$(roster_of "$NR")"
  p="$(jq -n --arg s "$SID" --arg c "$NR" --arg t "$TMPROOT/wall.jsonl" --arg n "$1" --arg y "$2" --arg pr "$3" \
    '{session_id:$s, transcript_path:$t, cwd:$c, hook_event_name:"PreToolUse", tool_name:"Agent", tool_use_id:"toolu_wall",
      tool_input:{description:"a dispatch", subagent_type:$y, prompt:$pr, name:$n, run_in_background:true}}')"
  WOUT="$(printf '%s' "$p" | ( cd "$NR" && env CLAUDE_CODE_SESSION_ID="$SID" bash "$WALL" 2>"$TMPROOT/wall.err" ))"; WST=$?
  WR="$(printf '%s' "$WOUT" | jq -r '.hookSpecificOutput.permissionDecisionReason // ""' 2>/dev/null)"
  if [ -n "$WR" ]; then WV=deny; elif [ "$WST" -eq 0 ]; then WV=allow; else WV="exit$WST"; WR="$(cat "$TMPROOT/wall.err")"; fi
  WROW="$(grep -v '^#' "$(roster_of "$NR")" 2>/dev/null | grep -vE '^roster-state/[^|]*\|status=(launching|refused)\|' | tail -1 | tr '|' '\n' | grep -v '^launched_at=' | tr '\n' '|')"
}
verdict_as() {  # <the verdict a row expects> -> it, or the verdict given with the wall's own words
  if [ "$WV" = "$1" ]; then printf '%s' "$1"; else printf '%s — %s' "$WV" "$WR"; fi
}
poke "$NR" brief N1 w01-N1
NB=".bionic/docs/record/wave-01-fixture/briefs/w01-N1.md"
expect_eq "N0 setup: the row's brief renders (exit 0)" "0" "$RC"
wall w01-N1 bionic:implementor "$NB
Read the file whole before your first act."
expect_eq "N1 a row dispatch whose prompt names its rendered brief file is admitted" "allow" "$(verdict_as allow)"
expect_contains "N1b …and the roster row carries the brief's path" "|brief=$NB|" "|$WROW"
expect_regex "N1c …and its sum" '\|brief_sum=[0-9a-f]{64}\|' "|$WROW"
NCONTRACT="$WROW"
wall w01-N1 bionic:implementor "$(tail -n +2 "$NR/$NB")"
expect_eq "N2 the same row dispatched with its brief pasted and no file named is refused" "deny" "$(verdict_as deny)"
expect_contains "N2b …the refusal names the render that fixes it" "session-poker.sh brief N1 w01-N1" "$WR"
expect_absent "N2c …and no live roster row is written (beside N1's, the same reader)" "name=w01-N1" "$WROW"
cp "$NR/$NB" "$NBD/w01-N1-r2.md"
wall w01-N1-r2 bionic:implementor ".bionic/docs/record/wave-01-fixture/briefs/w01-N1-r2.md"
expect_eq "N3 a brief rendered for another name is refused" "deny" "$(verdict_as deny)"
expect_contains "N3b …the refusal names the name it was rendered for" "w01-N1" "$WR"
wall w01-research bionic:researcher "Read lib/n.sh and say what it does.
Expected duration: 5 minutes
Expected artifact: .bionic/docs/record/wave-01-fixture/research-n.md"
expect_eq "N4 a read-only dispatch that binds no row needs no brief file" "allow" "$(verdict_as allow)"
expect_contains "N4b …its row is written (the same reader as N1b)" "|name=w01-research|" "|$WROW"
expect_absent "N4c …and carries no brief path" "brief=" "$WROW"

section "§NO-SUITE: a task whose files name no shell suite renders with no slot, is admitted by the wall, and is offered by the tick (AC-1.1, AC-1.2)"
# fails-when: the render leaves a blank for the orchestrator, or the wall refuses the brief it writes.
ns_brief() { printf '.bionic/docs/record/wave-01-fixture/briefs/w01-%s.md' "$1"; }
for NSR in N2 N3 N4; do
  poke "$NR" brief "$NSR" "w01-$NSR"
  NSB="$(ns_brief "$NSR")"
  expect_eq "ns-$NSR a row writing a tracked path and naming no suite renders (exit 0) with its Files, no test list and no slot" \
    "0|1|0|0" "$RC|$(grep -c '^Files: ' "$NR/$NSB")|$(grep -c '^Suites:' "$NR/$NSB")|$(grep -c '<ORCHESTRATOR' "$NR/$NSB")"
  wall "w01-$NSR" bionic:implementor "$NSB
Read the file whole before your first act."
  expect_eq "ns-$NSR-wall …and the dispatch check admits the brief as rendered, no edit by hand" "allow" "$(verdict_as allow)"
  expect_contains "ns-$NSR-row …its roster row carries the brief's path (the same reader as N1b)" "|brief=$NSB|" "|$WROW"
done
NSF="$(make_repo no-suite-fill)"; new_roster "$NSF"
s47_plan "$NSF" 8 \
  "| T1 | 4 | build | a code row naming no suite | implementor | — | 10 | REQ-1 | lib/a.sh | pending | |" \
  "| T2 | 4 | build | a page of the manual | implementor | — | 10 | REQ-1 | README.md | pending | |" \
  "| T3 | 4 | build | a task that only deletes | implementor | — | 10 | REQ-1 | lib/old.sh | pending | |" >/dev/null
poke_pressure "$NSF" 8192 1.0 tick
NSFILL="$(printf '%s\n' "$OUT" | /usr/bin/grep -m1 '^poker: FILL T')"
expect_nonempty "ns-F0 precondition: the extractor reads the tick's FILL line" "$NSFILL"
expect_eq "ns-F the tick's FILL line names all three rows, none held back for naming no suite" "3" \
  "$(printf '%s\n' "$NSFILL" | grep -o 'T[123]' | sort -u | wc -l | tr -d ' ')"

section "§REUSE: a build, test or correction row names the search it made for code to reuse, or its put and its dispatch are refused; no other row owes one (AC-9.1, AC-9.2)"
# fails-when: a bare none or an unfilled form is an answer, a row is told by its role and not its kind, one of the two
# checks is dropped, or a refusal leaves out either form.
cp "$NP" "$TMPROOT/ru-plan"
RU_S="reuse: searched 'a (b|<c>)' in lib hooks ·"; RU_FORM="reuse: searched '<pattern>' in <paths> ·"
ru_row() {  # <id> <step> <kind> <its section's line>
  ta_put "$NP" "| $1 | $2 | $3 | Row $1. A case. | — | 30 | REQ-1 | lib/$1.sh, record/wave-01-fixture/$1.md | record/wave-01-fixture/$1.md |"
  printf '\n## %s — row %s\n\n%s\n' "$1" "$1" "$4" >> "$NP"; }
ru_row U1 4 build 'Rulings: none.'
ru_row U2 4 test 'reuse: none'
ru_row U3 8 correction 'reuse: none fits: nothing does it'
ru_row U4 4 build "$RU_FORM reused <site>"
ru_row U5 4 build "$RU_S reused none"
ru_row U6 4 build "reuse: searched '' in lib · reused lib/a.sh:1, f"
ru_row G1 4 build "$RU_S reused lib/a.sh:1, f"
ru_row G2 4 test "$RU_S none fits: each reads another file"
ru_row G3 8 correction "$RU_S reused lib/a.sh:1, f"
ru_row D1 4 doc 'Rulings: none.'
ru_row R1 6 review 'Rulings: none.'
RU_PUT="$(bash -c '. "$1/run.sh"; . "$1/plan-read.sh"; plan_step_faults 3 "$2"' _ "${S46_LIB%/*}" "$NP" 2>&1)"
RU_NO=""
for RU_I in U1 U2 U3 U4 U5 U6 G1 G2 G3 D1 R1; do
  poke "$NR" brief "$RU_I" "w01-$RU_I"; RU_T=bionic:implementor; [ "$RU_I" != R1 ] || RU_T=bionic:critic
  wall "w01-$RU_I" "$RU_T" "$(ns_brief "$RU_I")"
  case "$WR" in *"names no search"*) RU_NO="$RU_NO$RU_I " ;; esac
  [ "$RU_I" != U1 ] || RU_WR="$WR"; [ "$RU_I" != G1 ] || RU_G="$(verdict_as allow)"
done
expect_eq "RU-1 AC-9.1 the put refuses each writing row whose section has no line, a bare none, an unfilled form or an empty search, and no other row" \
  "U1 U2 U3 U4 U5 U6" "$(printf '%s\n' "$RU_PUT" | sed -n 's/^\([A-Z][0-9]\): .* names no search.*/\1/p' | paste -sd' ' -)"
expect_eq "RU-2 AC-9.1 …the dispatch check refuses the same rows, and admits a build whose line is whole" "U1 U2 U3 U4 U5 U6 |allow" "$RU_NO|$RU_G"
ru_forms() { printf '%s' "$(grep -cF "$RU_FORM reused <site>" <<< "$1")|$(grep -cF "$RU_FORM none fits: <why>" <<< "$1")"; }
expect_eq "RU-3 AC-9.2 both refusals show the line with its search, ending in the code reused and ending in none fits with the reason" \
  "1|1 1|1" "$(ru_forms "$(grep '^U1: ' <<< "$RU_PUT")") $(ru_forms "$RU_WR")"
cp "$TMPROOT/ru-plan" "$NP"

section "§NO-LANDS: a brief names no landing; a typed Lands-on: line is read as nothing, and the roster row carries no lands_on="
# The brief rewritten as a person could: the render's body with one more line typed in, the mark and sum made again by the
# library's own `brief_sum` and `brief_mark`.
BLIB_NL="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/brief.sh"
nl_brief() {  # <brief path from the root> <typed line> -> rewrites it in place
  local f="$NR/$1" b="$TMPROOT/nl-body" s
  tail -n +2 "$f" > "$b"; printf '%s\n' "$2" >> "$b"
  { printf 'x\n'; cat "$b"; } > "$TMPROOT/nl-tmp"
  s="$(bash -c '. "$1" >/dev/null 2>&1; brief_sum "$2"' _ "$BLIB_NL" "$TMPROOT/nl-tmp")"
  { bash -c '. "$1" >/dev/null 2>&1; brief_mark N1 w01-N1 "$2"' _ "$BLIB_NL" "$s"; printf '\n'; cat "$b"; } > "$f"
}
cp "$NR/$NB" "$TMPROOT/nl-orig.md"
expect_eq "nl2 setup: the brief the verb renders names no landing" "0" "$(grep -c '^Lands-on:' "$NR/$NB")"
wall w01-N1 bionic:implementor "$NB"
expect_eq "nl2 a dispatch whose brief names no landing is admitted" "allow" "$(verdict_as allow)"
expect_contains "nl2b setup: …its roster row is written, the brief's own" "|brief=$NB|" "|$WROW"
expect_absent "nl2c …and the row carries no lands_on=" "lands_on" "$WROW"
nl_brief "$NB" "Lands-on: x.test.sh"
expect_eq "nl1 setup: the brief types a Lands-on: line" "Lands-on: x.test.sh" "$(grep '^Lands-on:' "$NR/$NB")"
wall w01-N1 bionic:implementor "$NB"
expect_eq "nl1 a brief typing Lands-on: x.test.sh is admitted, the label no longer read" "allow" "$(verdict_as allow)"
expect_contains "nl1b setup: …its roster row is written, the brief's own" "|brief=$NB|" "|$WROW"
expect_absent "nl1c …and its contract carries no landing list from the line" "lands_on" "$WROW"
expect_absent "nl1d …nor the suite the line named, as a budget" "x.test.sh" "$WROW"
NL_BC="$(bash -c '. "$1" >/dev/null 2>&1; brief_contract "$(cat "$2")"' _ "$BLIB_NL" "$NR/$NB")"
expect_contains "nl1e setup: the one reader reads the brief, its Row: among the lines" "row=N1" "$NL_BC"
expect_absent "nl1f …and answers no lands_on= for the typed line" "lands_on" "$NL_BC"
cp "$TMPROOT/nl-orig.md" "$NR/$NB"

section "§PROSE: with one brief file, the prompt's prose changes neither the verdict nor the contract (AC-6.2)"
wall w01-N1 bionic:implementor "$NB
Suites: other.test.sh, c.test.sh
Files: lib/zzz.sh"
expect_eq "P1 a prompt whose prose names other suites gets the same verdict" "allow" "$(verdict_as allow)"
expect_eq "P2 …and the same roster contract, row for row" "$NCONTRACT" "$WROW"
expect_contains "P2b setup: the contract holds the brief's files, read from the row" "|files=lib/n.sh,tests/n.test.sh," "|$WROW"

section "§SUM: a brief edited after rendering is refused; an old roster row asks for no sum"
printf 'Files: lib/zzz.sh\n' >> "$NR/$NB"
wall w01-N1 bionic:implementor "$NB"
expect_eq "S1 a brief edited after its render is refused" "deny" "$(verdict_as deny)"
expect_contains "S1b …the refusal says the sum differs and names the render" "session-poker.sh brief N1 w01-N1" "$WR"
poke "$NR" brief N1 w01-N1
wall w01-N1 bionic:implementor "$NB"
expect_eq "S2 rendered again, it is admitted" "allow" "$(verdict_as allow)"
{ printf '<!-- brief: rendered from row N1 for w01-N1; render it again to change it, never edit it -->\n'; tail -n +2 "$NR/$NB"; } > "$TMPROOT/nosum.md"
cp "$TMPROOT/nosum.md" "$NR/$NB"
wall w01-N1 bionic:implementor "$NB"
expect_eq "S3 a brief rendered before its sum was written is refused, to be rendered again" "deny" "$(verdict_as deny)"
expect_contains "S3b …naming the render" "session-poker.sh brief N1 w01-N1" "$WR"
poke "$NR" brief N1 w01-N1; wall w01-N1 bionic:implementor "$NB"
expect_eq "S3c …and the render replaces that file, which is then admitted" "0|allow" "$RC|$(verdict_as allow)"
printf "done\n" > "$NR/n-done.md"
new_roster "$NR"; s30_row "$NR" row=N1 "deliverable=$NR/n-done.md" "$(said "$NR" w1)"
expect_absent "S4 setup: the old row carries neither a brief path nor a sum" "brief" "$(s30_last "$NR")"
expect_contains "S4b setup: …read by the same reader that finds its row" "|row=N1" "$(s30_last "$NR")"
rc_said() { if [ "$RC" = 0 ]; then echo 0; else echo "$RC $OUT"; fi; }
# bf_answer <repo>: w1 answered as the stand-down a tick raised for it, the session's owed list naming it so.
bf_answer() { printf 'STANDDOWN\tw1\tmet\t0:0:0\n' > "$1/.bionic/tmp/watch-$SID.owed"; poke "$1" answer STANDDOWN w1 --why "kept on purpose"; }
poke "$NR" amend w1 --files+ lib/z.sh --reason 'one more file'
expect_eq "S5 amend on such a row is not refused" "0" "$(rc_said)"
bf_answer "$NR"
expect_eq "S6 a stand-down's answer on such a row is not refused" "0" "$(rc_said)"

section "§LIFT: the brief file is a row dispatch's contract, and no prose is lifted"
BLIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/brief.sh"
# read from the deletion list, so no line of this suite spells a removed function
BLIFT="$(/usr/bin/grep -o '`[a-z_]*`' "${BIONIC_SCRIPTS_DIR}/tests/fixtures/deletion-list.txt" | tr -d '`' | /usr/bin/grep -E '^(lift|brief)_' | paste -sd' ' -)"
expect_eq "L1 the library keeps the one reader and the file check, and defines no lift, grammar or advisory" \
  "3|brief_contract brief_file_read" "$(printf '%s\n' $BLIFT | grep -c .)|$(bash -c '. "$1" >/dev/null 2>&1 || exit 9
  for f in $2 _brief_lift_awk brief_files_entry brief_contract brief_file_read; do
    declare -F "$f"; done | tr "\n" " " | sed "s/ $//"' _ "$BLIB" "$BLIFT")"
poke "$NR" brief N1 w01-N1
wall w01-N1 bionic:implementor "$NB"
NCONTRACT="$WROW"
BC="$(bash -c '. "$1" >/dev/null 2>&1; brief_contract "$(cat "$2")"' _ "$BLIB" "$NR/$NB")"
expect_contains "L2 setup: the one reader reads the file's Files" "files=lib/n.sh,tests/n.test.sh" "$BC"
for k in files deliverable duration row; do
  expect_contains "L2 the roster's ${k}= is the brief file's, as the one reader reads it" \
    "|${k}=$(printf '%s\n' "$BC" | sed -n "s/^${k}=//p" | head -1)|" "|$WROW"
done
expect_absent "L2c a rendered brief carries no Lands-on line" "Lands-on:" "$(cat "$NR/$NB")"
wall w01-N1 bionic:implementor "$NB
Deliverable-waiver: a report by message
Done marker: .bionic/docs/record/wave-01-fixture/done.md
Lands-red: n.test.sh until ext:ci
Red-evidence: record/wave-01-fixture/N1-red.md
Re-executes: \`make check\`
Questions: evidence
Subprocess claim: \`gh run watch\`"
expect_eq "L3 a label typed only in the prompt's prose changes neither the verdict" "allow" "$(verdict_as allow)"
expect_eq "L3b …nor the roster contract, row for row" "$NCONTRACT" "$WROW"
expect_contains "L3c setup: the contract read is the file's (beside L3b, the same reader)" "|row=N1|" "|$WROW"
NBS="$(printf '%s' "$WROW" | tr '|' '\n' | sed -n 's/^brief_sum=//p')"
new_roster "$NR"; s30_row "$NR" row=N1 "brief=$NB" "brief_sum=$NBS" "deliverable=$NR/n-done.md" "$(said "$NR" w1)"
expect_contains "L4 setup: the row carries the brief's path and sum" "|brief=$NB|brief_sum=$NBS" "$(s30_last "$NR")"
poke "$NR" amend w1 --files+ lib/z.sh --reason 'one more file'
expect_eq "L4b amend writes its row (exit 0)" "0" "$(rc_said)"
expect_contains "L4c …and the amended row keeps the brief's path and sum" "|brief=$NB|brief_sum=$NBS" "$(s30_last "$NR")"
bf_answer "$NR"
expect_eq "L5 a stand-down's answer writes its row (exit 0)" "0" "$(rc_said)"
expect_contains "L5b …and the held row keeps them" "|brief=$NB|brief_sum=$NBS" "$(s30_last "$NR")"
poke "$NR" extend w1 "more to do"
expect_eq "L6 extend writes its row (exit 0)" "0" "$(rc_said)"
expect_contains "L6b …and the extended row keeps them" "|brief=$NB|brief_sum=$NBS" "$(s30_last "$NR")"

section "§KEPT-SECTION: a brief renders a row's section only as it was approved, or as task-add recorded it"
# fails-when: the brief reads the live section on both sides of the compare (KS-2, KS-5), or task-add records no sum.
KS="$(make_repo kept-section)"
( cd "$KS" && git checkout -q -b wave/01-fixture && git commit -q --allow-empty -m base )
KSBD="$KS/.bionic/docs/record/wave-01-fixture/briefs"; mkdir -p "$KSBD"
KSP="$KS/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"; mkdir -p "${KSP%/*}"
{ bf_top
  printf '| T1 | 4 | build | the row left as approved | — | 30 | REQ-1 | lib/a.sh, tests/a.test.sh | — |\n'
  printf '| T2 | 4 | build | the row edited after approval | — | 30 | REQ-1 | lib/b.sh, tests/b.test.sh | — |\n'
  printf '| T3 | 4 | build | the row with no section | — | 30 | REQ-1 | lib/c.sh, tests/c.test.sh | — |\n'
  printf '| T4 | 4 | build | an approved section naming an unlisted verb | — | 30 | REQ-1 | lib/d.sh, tests/d.test.sh | — |\n'
  printf '| T8 | 4 | build | an approved section naming a verb built here | — | 30 | REQ-1 | hooks/session-poker.sh, tests/f.test.sh | — |\n\n'
  printf '## T4 — an unlisted verb\n\nRun bash /x/hooks/session-poker.sh floor-run first.\n\n'
  printf '## T8 — a verb built here\n\nRun bash /x/hooks/session-poker.sh floor-run first.\n\n'
  printf '## T1 — the row left as approved\n\nRulings: the approved words.\n\n'
  printf '## T2 — the row edited after approval\n\nRulings: the approved design.\n'
  plan_fixture_criteria
} > "$KSP"
bind_marker "$KS" "$KSP"
KSL="$(run_log "$KSP")"
cat > "$KSL" <<EOF
run/v1|ev=step|n=3|at=2026-10-04T00:03:00Z
run/v1|ev=approval|key=step3|by=fixture|said=approved|at=2026-10-04T00:05:00Z
run/v1|ev=step|n=4|at=2026-10-04T00:06:00Z
EOF
KS_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib"
bash -c '. "$1/owed.sh" && owed_approved_keep "$2"' _ "$KS_LIB" "$KSP"
cp "$KSP" "$TMPROOT/ks-approved.plan.md"
expect_true "KS-0 setup: the approved text is kept" bash -c '. "$1/owed.sh" && owed_approved "$2" >/dev/null' _ "$KS_LIB" "$KSP"

poke "$KS" brief T1 ks-T1
expect_eq "KS-1 a row whose section is as approved renders (exit 0), its words the judgment" "0|Rulings: the approved words." \
  "$RC|$(awk '/^## Judgment/ { f = 1; next } f && NF' "$KSBD/ks-T1.md")"
poke "$KS" brief T3 ks-T3
expect_eq "KS-1b a row the approved text holds with no section, and none now, renders (exit 0)" "0" "$RC"
expect_contains "KS-1c …its judgment names rule, not a section to write, as the way its words reach the writer" \
  "a section written now is refused. Give them to its writer as a ruling once it runs: bash" "$(cat "$KSBD/ks-T3.md")"
expect_contains "KS-1d …with the row (beside KS-1c, the same file)" "session-poker.sh rule ks-T3 '<the change>' --cause '<why>' --belongs 'T3'" "$(cat "$KSBD/ks-T3.md")"
awk '{ print } /^Rulings: the approved design\.$/ { print "Rulings: a design answer typed in after approval." }' "$KSP" > "$KSP.n" && mv "$KSP.n" "$KSP"
poke "$KS" brief T2 ks-T2
expect_eq "KS-2 a row whose section was edited after approval is refused (exit 1)" "1" "$RC"
expect_contains "KS-2b …saying its section differs from the one approved" "T2's section differs from the one approved" "$OUT"
expect_contains "KS-2c …and naming rule, with the row, as the way a change reaches its writer" \
  "session-poker.sh rule ks-T2 '<the change>' --cause '<why>' --belongs 'T2'" "$OUT"
expect_false "KS-2d …and nothing is written (beside KS-1's file, the same place)" test -e "$KSBD/ks-T2.md"
poke "$KS" brief T4 ks-T4
expect_eq "KS-2e an approved section naming an unlisted verb is refused (exit 1)" "1" "$RC"
expect_contains "KS-2f …after approval it says the change reaches the writer as a ruling, with the row" \
  "session-poker.sh rule ks-T4 '<the change>' --cause '<why>' --belongs 'T4'" "$OUT"
expect_false "KS-2g …and not that the section is corrected (the same refusal)" bash -c '[[ "$1" == *"correct the plan"* ]]' _ "$OUT"
poke "$KS" brief T8 ks-T8
expect_eq "KS-2h the same approved section on a row whose Files name hooks/session-poker.sh renders (exit 0)" "0" "$RC"
cp "$TMPROOT/ks-approved.plan.md" "$KSP"
poke "$KS" brief T2 ks-T2
expect_eq "KS-3 put back as approved, it renders (exit 0)" "0" "$RC"
printf '\n## T3 — the row with no section\n\nRulings: a section written after approval.\n' >> "$KSP"
poke "$KS" brief T3 ks-T3
expect_eq "KS-3b a section written after approval for a row approved with none is refused (exit 1)" "1" "$RC"
cp "$TMPROOT/ks-approved.plan.md" "$KSP"

# A row added after approval: task-add records its section's sum on its born event, and the brief holds to it.
ta_put "$KSP" '| T5 | 4 | build | The row added. It is added after approval. | — | 30 | REQ-1 | lib/e.sh, tests/e.test.sh | — |'
printf '\n## T5 — the row added after approval\n\ncause: the defect · belongs: lib/e.sh · removed by: the fix\nRulings: the words at birth.\n' >> "$KSP"
plan_fixture_reuse "$KSP" T5
poke "$KS" task-add T5
KS_BORN="$(/usr/bin/grep '|ev=born|row=T5|' "$KSL" | tail -1)"
expect_eq "KS-4 task-add of a row added after approval is born (exit 0)" "0" "$RC"
expect_regex "KS-4b …its born event carries the section's sum" '\|sum=[0-9]+\|' "$KS_BORN|"
cp "$KSP" "$TMPROOT/ks-born.plan.md"
poke "$KS" brief T5 ks-T5
expect_eq "KS-4c the born row as task-add saw it renders (exit 0)" "0" "$RC"
awk '{ print } /^Rulings: the words at birth\.$/ { print "Rulings: a design answer typed in after birth." }' "$KSP" > "$KSP.n" && mv "$KSP.n" "$KSP"
poke "$KS" brief T5 ks-T5
expect_eq "KS-5 a born row whose section was edited after its birth is refused (exit 1)" "1" "$RC"
expect_contains "KS-5b …saying its section differs from the one born at task-add" "T5's section differs from the one born at task-add" "$OUT"
expect_contains "KS-5c …naming rule with the row" "--belongs 'T5'" "$OUT"
cp "$TMPROOT/ks-born.plan.md" "$KSP"

# The tool's own verbs write the roster and the log, never the plan: after each, both rows still render.
KS_SUM="$(cksum < "$KSP")"
printf "done\n" > "$KS/ks-done.md"
new_roster "$KS"; s30_row "$KS" row=T2 "deliverable=$KS/ks-done.md" "$(said "$KS" w1)"
poke "$KS" amend w1 --files+ lib/z.sh --reason 'one more file'; KS_V="$RC"
bf_answer "$KS"; KS_V="$KS_V|$RC"
ta_put "$KSP" '| T6 | 4 | build | Another row added. It is added too. | — | 30 | REQ-1 | lib/f.sh, tests/f.test.sh | — |'
printf '\n## T6 — another row added\n\ncause: a second defect · belongs: lib/f.sh · removed by: the fix\n' >> "$KSP"
plan_fixture_reuse "$KSP" T6
cp "$KSP" "$TMPROOT/ks-six.plan.md"; KS_SUM="$(cksum < "$KSP")"
poke "$KS" task-add T6; KS_V="$KS_V|$RC"
expect_eq "KS-6 setup: amend, a stand-down's answer and a second task-add each exit 0" "0|0|0" "$KS_V"
expect_eq "KS-6b …and the plan's bytes are as they were" "$KS_SUM" "$(cksum < "$KSP")"
poke "$KS" brief T2 ks-T2; KS_V="$RC"; poke "$KS" brief T5 ks-T5
expect_eq "KS-6c …after which the approved row and the born row each render (exit 0)" "0|0" "$KS_V|$RC"

# A row born with no section carries the empty text's sum, as task-add writes it for a regression-born row; a section
# written after that birth is a change nobody recorded.
ta_put "$KSP" '| T7 | 4 | build | A row born bare. It has no section. | — | 30 | REQ-1 | lib/g.sh, tests/g.test.sh | — |'
printf 'run/v1|ev=born|row=T7|reason=regression g.test.sh|sum=%s|at=2026-10-04T00:09:00Z\n' "$(printf '' | cksum | awk '{ print $1 }')" >> "$KSL"
seal_fixture "$KSP" "$KSL"
poke "$KS" brief T7 ks-T7
expect_eq "KS-7 a row born with no section, none now, renders (exit 0), naming rule as the way" "0|1" \
  "$RC|$(grep -c "had no words when born at task-add\|as when born at task-add, so this brief carries no research" "$KSBD/ks-T7.md")"
printf '\n## T7 — A row born bare\n\nRulings: a design answer written after birth.\n' >> "$KSP"
poke "$KS" brief T7 ks-T7
expect_eq "KS-7b a section written after a bare birth is refused (exit 1), as differing from that birth" "1|1" \
  "$RC|$(printf '%s\n' "$OUT" | grep -c "T7's section differs from the one born at task-add")"

# A row registered after approval, its section edited, then shown by plan-amend and approved by the person after that
# ask: the born sum is read only while the approved text lacks the row, so the amended section renders.
sed -i.bak 's/^Rulings: the words at birth\.$/Rulings: the words amended after birth./' "$KSP" && rm -f "$KSP.bak"
plan_fixture_reuse "$KSP" T7
poke "$KS" brief T5 ks-T5; KS_V="$RC"
BIONIC_NOW_EPOCH=1767261600 poke "$KS" plan-amend; KS_V="$KS_V|$RC"
poke "$KS" approve plan; KS_V="$KS_V|$RC"
poke "$KS" brief T5 ks-T5
expect_eq "KS-8 a born row edited is refused (exit 1); shown (exit 0) and approved (exit 0) it renders (exit 0), with its amended words" \
  "1|0|0|0|1" "$KS_V|$RC|$(grep -c '^Rulings: the words amended after birth\.$' "$KSBD/ks-T5.md")"

section "§USERS: a row's brief lists each use of the shared functions its changes line names, by file and line, beside the range"
# FIXTURE FIDELITY: a committed working branch where lib/shared.sh:1 defines shared_fn and lib/a.sh:3 and lib/b.sh:7 call
# it, and a later commit adds the call at lib/b.sh:7; the real verb.
# fails-when: the brief prints file names without lines, drops a use, reads a tree other than the working head, lists
# a name no file holds as if found, or lists uses for a row whose line says none.
US="$(make_repo brief-users)"
( cd "$US" && git checkout -q -b wave/01-fixture && mkdir -p lib && printf 'shared_fn() { :; }\n' > lib/shared.sh \
  && printf '#!/bin/bash\n# the first caller\nshared_fn a\n' > lib/a.sh && git add lib && git commit -q -m tree \
  && printf '#!/bin/bash\n\n\n\n\n# the second caller\nshared_fn b\n' > lib/b.sh && git add lib && git commit -q -m caller )
USBD="$US/.bionic/docs/record/wave-01-fixture/briefs"; mkdir -p "$USBD"
USP="$US/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"; mkdir -p "${USP%/*}"
{ bf_top
  printf '| T1 | 4 | build | a fix naming what it changes | — | 30 | REQ-1 | lib/shared.sh, lib/a.sh, lib/b.sh | — |\n'
  printf '| T2 | 4 | build | a fix changing none | — | 30 | REQ-1 | lib/c.sh | — |\n\n'
  printf '## T1 — a fix naming what it changes\n\nRulings: none.\n\ncause: the defect · belongs: lib/shared.sh\nchanges: shared_fn, gone_fn\n\n'
  printf '## T2 — a fix changing none\n\nRulings: none.\n\nchanges: none\n'
} > "$USP"
bind_marker "$US" "$USP"
printf 'run/v1|ev=step|n=4|at=2026-11-01T00:04:00Z\n' > "$(run_log "$USP")"
( cd "$US" && git checkout -q --detach HEAD~1 )
poke "$US" brief T1 us-T1
us_uses() { /usr/bin/grep '^use ' "$USBD/$1.md" || :; }
expect_eq "US-1 AC-1.3 the brief of a row naming shared_fn is written (exit 0), listing each use at the working head by file and line" \
  "0|$(printf '%s\n' 'use shared_fn: lib/a.sh:3' 'use shared_fn: lib/b.sh:7' 'use shared_fn: lib/shared.sh:1' 'use gone_fn: no tracked file outside the docs root holds it')" \
  "$RC|$(us_uses us-T1)"
expect_eq "US-1b …beside the range: after the working head, before the plan's line" "Working head|use|Plan" \
  "$(awk '/^Working head: / { print "Working head" } /^use / && !u++ { print "use" } /^Plan: / { print "Plan" }' "$USBD/us-T1.md" | paste -sd'|' -)"
poke "$US" brief T2 us-T2
expect_eq "US-2 a row whose line says none is briefed (exit 0) with no use listed (US-1's lines read from the same render)" "0|" "$RC|$(us_uses us-T2)"

section "§FIXES-READ: the brief of a review whose question is unconfirmed draws the read of the fixes alone"
# FIXTURE FIDELITY: a working branch from the base through the code to the first fix and the second, a failed adversarial
# reading at the code with two findings, a fix row born of each and landed with a green verdict, then a reviewer's pass
# at the first fix that the second fix's landing left unconfirmed; the real verb.
# fails-when: the range starts at the plan's base or at the last proof's head, or a finding of the failed reading or a
# fix task with its landing is missing from the brief.
FX="$(make_repo brief-fixes)"; ( cd "$FX" && git commit -q --allow-empty -m init && git checkout -q -b wave/01-fixture )
FX_B="$(git -C "$FX" rev-parse HEAD)"
FX_C="$(s57_commit "$FX" lib/x.sh 'T1: the code')"; FX_F1="$(s57_commit "$FX" lib/f1.sh F1)"; FX_F2="$(s57_commit "$FX" lib/f2.sh F2)"
FXBD="$FX/.bionic/docs/record/wave-01-fixture/briefs"; mkdir -p "$FXBD"; FX_EV=record/wave-01-fixture/critic-adversarial.md
FXP="$FX/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"; mkdir -p "${FXP%/*}"
fr_page "$FX_B" F1 lib/f1.sh F2 lib/f2.sh | awk '{ print } /^\| R1 \|/ { print "| R2 | 6 | review | the auditor reads it · questions: evidence | — | 30 | REQ-1 | record/wave-01-fixture/auditor-evidence.md | — |" }' > "$FXP"
bind_marker "$FX" "$FXP"
fr_record "${FX_B:0:10}" "${FX_C:0:10}" adversarial fail piece 2 > "$FX/.bionic/docs/$FX_EV"
{ printf 'run/v1|ev=step|n=%s|at=2026-11-02T00:00:0%sZ\n' 4 1 5 2 6 3
  fr_proof "$FX_C" "$FX_EV" adversarial fail piece 2026-11-02T00:02:00Z
  fr_born F1 "$FX_EV#1" 2026-11-02T00:03:01Z; fr_born F2 "$FX_EV#2" 2026-11-02T00:03:02Z
  fr_landed F1 "$FX_F1" 04; fr_landed F2 "$FX_F2" 05
  fr_proof "$FX_F1" record/wave-01-fixture/critic-adversarial-2.md adversarial pass piece 2026-11-02T00:06:00Z
  fr_proof "$FX_C" record/wave-01-fixture/auditor-evidence.md evidence fail piece 2026-11-02T00:07:00Z; } > "$(run_log "$FXP")"
poke "$FX" brief R1 fx-R1
fx_lines() { /usr/bin/grep -E '^(Reviewed range:|Failed reading|finding|fix) ' "$FXBD/fx-R1.md" || :; }
expect_eq "FX-1 AC-3.4 the brief renders (exit 0): the range runs from the failed reading's head to the working head, scope piece; then that reading, each finding and the fix that landed for it" \
  "0|$(printf '%s\n' "Reviewed range: $FX_C..$FX_F2 (scope: piece)" "Failed reading (adversarial): $FX_EV at $FX_C" \
    "finding $FX_EV#1: S2 on lib/f1.sh:1 the f1 writer drops its error" "fix F1: $FX_EV#1, landed at $FX_F1" \
    "finding $FX_EV#2: S2 on lib/f2.sh:1 the f2 writer drops its error" "fix F2: $FX_EV#2, landed at $FX_F2")" "$RC|$(fx_lines)"
expect_absent "FX-1b …and names no range from the plan's base (FX-1 read the range line)" "Reviewed range: ${FX_B:0:7}" "$(fx_lines)"
# A confirming read is the same row dispatched again, whose Files still name the first reading's record.
fx_rec() { /usr/bin/grep -E '^(Expected artifact|Files): ' "$FXBD/$1.md" || :; }
FX_REC=record/wave-01-fixture
expect_eq "FX-2 AC-17.1 the brief of a row whose question has two registered readings names the newest reading's record as its artifact and in its Files, to add its range to: never a new record, nor the first's" \
  "0|$(printf '%s\n' "Expected artifact: $FX_REC/critic-adversarial-2.md" "Files: $FX_REC/critic-adversarial-2.md")" "$RC|$(fx_rec fx-R1)"
poke "$FX" brief R2 fx-R2
expect_eq "FX-2b …a record of another stem by the same rule: auditor-evidence.md, read once, is the record read again" \
  "0|$(printf '%s\n' "Expected artifact: $FX_REC/auditor-evidence.md" "Files: $FX_REC/auditor-evidence.md")" "$RC|$(fx_rec fx-R2)"
poke "$FX" brief T1 fx-T1
expect_eq "FX-2c …and a row that is no review's keeps its Files as its cell has them" "0|Files: lib/x.sh" "$RC|$(/usr/bin/grep '^Files: ' "$FXBD/fx-T1.md")"
# The working branch at the first fix: the question's newest proof, the pass there, stands at the working head, and the
# second fix's landing is past it, so that pass confirms nothing.
git -C "$FX" update-ref refs/heads/wave/01-fixture "$FX_F1"
expect_eq "FX-3 precondition: at the working head F1 the judge reads adversarial failing, unconfirmed" "failing|unconfirmed" \
  "$(bash -c '. "$1" && facts_state "$2" "$3"' _ "$S46_LIB" "$FXP" "$FX_F1" 2>/dev/null | awk -F'\t' '$1 == "review" && $2 == "adversarial" && $4 == "piece" { print $5 "|" $7 }')"
poke "$FX" brief R1 fx3-R1
expect_eq "FX-3 AC-11.1 with the newest proof at the working head, the range still runs from the failed reading's head to it, never the empty range at the head" \
  "0|Reviewed range: $FX_C..$FX_F1 (scope: piece)" "$RC|$(/usr/bin/grep '^Reviewed range:' "$FXBD/fx3-R1.md")"
git -C "$FX" update-ref refs/heads/wave/01-fixture "$FX_F2"

section "§DIAGNOSIS-READ: the brief of the review after a failed confirming read holds its diagnosis and asks whether the cause is gone"
# FIXTURE FIDELITY: §FIXES-READ's world, a second failed adversarial reading at the first fix's head, a diagnosis of the
# question recorded after it and one before, and a fix of the second reading landed; the real verb.
# fails-when: the brief reads only the plan's section, so the diagnosis is missing; it prints the older diagnosis; it
# does not ask whether the cause is gone; or a brief whose failed reading is the question's first prints one.
DR="$(make_repo brief-diagnosis)"; ( cd "$DR" && git commit -q --allow-empty -m init && git checkout -q -b wave/01-fixture )
DR_B="$(git -C "$DR" rev-parse HEAD)"
DR_C="$(s57_commit "$DR" lib/x.sh 'T1: the code')"; DR_F1="$(s57_commit "$DR" lib/f1.sh T31)"; DR_F2="$(s57_commit "$DR" lib/f1.sh T32)"
DRBD="$DR/.bionic/docs/record/wave-01-fixture/briefs"; mkdir -p "$DRBD"
DR_R1=record/wave-01-fixture/critic-adversarial.md; DR_R2=record/wave-01-fixture/critic-adversarial-2.md
DRP="$DR/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"; mkdir -p "${DRP%/*}"
fr_page "$DR_B" T31 lib/f1.sh T32 lib/f1.sh > "$DRP"
bind_marker "$DR" "$DRP"
fr_record "${DR_B:0:10}" "${DR_C:0:10}" adversarial fail piece 1 > "$DR/.bionic/docs/$DR_R1"
fr_record "${DR_C:0:10}" "${DR_F1:0:10}" adversarial fail piece 1 > "$DR/.bionic/docs/$DR_R2"
dr_at() { bash -c '. "$1/time.sh" && iso_epoch "$2"' _ "${S46_LIB%/*}" "$1"; }
dr_diag() {  # <id> <at> <cause>
  printf 'run/v1|ev=ruling|id=%s|row=|writer=-|question=adversarial|recorded=%s|cause=%s|belongs=lib/f1.sh|missed=each fix read one writer|adds=20|opinion=o1|answer=pass|by=diagnosis|text=one error path for the writers|at=%s\n' \
    "$1" "$(dr_at "$2")" "$3" "$2"
}
dr_log() {  # <with the second reading: yes|no>
  printf 'run/v1|ev=step|n=%s|at=2026-11-02T00:00:0%sZ\n' 4 1 5 2 6 3
  fr_proof "$DR_C" "$DR_R1" adversarial fail piece 2026-11-02T00:02:00Z
  fr_born T31 "$DR_R1#1" 2026-11-02T00:03:00Z; fr_landed T31 "$DR_F1" 04
  dr_diag rdg-old 2026-11-02T00:04:30Z 'an older cause'
  [ "$1" = yes ] || return 0
  fr_proof "$DR_F1" "$DR_R2" adversarial fail piece 2026-11-02T00:05:00Z
  dr_diag rdg-new 2026-11-02T00:06:00Z 'each writer drops its own error'
  fr_born T32 "$DR_R2#1" 2026-11-02T00:06:30Z; fr_landed T32 "$DR_F2" 07
}
dr_lines() { /usr/bin/grep -E '^(Failed reading|Diagnosis|Is the cause gone)' "$DRBD/$1.md" || :; }
dr_log yes > "$(run_log "$DRP")"; seal_fixture "$DRP"
poke "$DR" brief R1 dr-R1
expect_eq "DR-1 AC-5.4 the brief renders (exit 0): the failed confirming read, then the diagnosis recorded since it, then the question whether its cause is gone" \
  "0|$(printf '%s\n' "Failed reading (adversarial): $DR_R2 at $DR_F1" \
    "Diagnosis rdg-new (adversarial): the cause, each writer drops its own error · where it belongs, lib/f1.sh · why the last attempt missed it, each fix read one writer · what the fixes change, one error path for the writers" \
    "Is the cause gone? Say in your record whether the working head still holds this cause, beside each finding above.")" \
  "$RC|$(dr_lines dr-R1)"
expect_absent "DR-1b …and not the diagnosis recorded before that read (DR-1 read the lines)" "an older cause" "$(dr_lines dr-R1)"
dr_log no > "$(run_log "$DRP")"; seal_fixture "$DRP"
poke "$DR" brief R1 drfirst-R1
expect_eq "DR-2 a brief whose failed reading is the question's first names its reading and no diagnosis (exit 0)" \
  "0|Failed reading (adversarial): $DR_R1 at $DR_C" "$RC|$(dr_lines drfirst-R1)"
[ "$RC" = 0 ] || printf '%s\n' "$OUT" | sed 's/^/    | /'

section "§REVIEW-RUNS: an approved review row starts as written: its reader follows from its questions, and its brief holds the tests its cell names and the code it reads (AC-12.1, AC-12.3)"
# fails-when: start asks a review row for --role though its questions are one role's (RV-1, RV-2); the brief drops the
# tests the task cell names, or prints a test list (RV-3); naming the tests makes the row a writer, with a tree and a
# re-run command (RV-4); or a row whose questions no one role holds starts on a guess (RV-5).
RV_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=120
RV="$(make_repo review-runs)"
( cd "$RV" && printf '.bionic\n' > .gitignore && git add .gitignore && git commit -qm base && git checkout -q -b wave/01-fixture ) >/dev/null 2>&1
RV_BASE="$(git -C "$RV" rev-parse HEAD)"; git -C "$RV" commit -q --allow-empty -m build; RV_HEAD="$(git -C "$RV" rev-parse HEAD)"
RV_REC=record/wave-01-fixture
RVP="$(plan_fixture --current 6 "$RV/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave \
  "| T1 | 6 | review | The critic reads it. It reads the build. · reruns: tests/a.test.sh, b.test.sh · questions: adversarial,structure | — | — | — | 30 | REQ-1 | $RV_REC/critic-adversarial.md, $RV_REC/critic-structure.md | — | — | pending |" \
  "| T2 | 6 | review | The auditor reads it. It reads the proof. · questions: evidence | — | — | — | 30 | REQ-1 | $RV_REC/auditor-evidence.md | — | — | pending |" \
  "| T3 | 6 | review | Both read it. They read it all. · questions: evidence,adversarial | — | — | — | 30 | REQ-1 | $RV_REC/auditor-evidence.md, $RV_REC/critic-adversarial.md | — | — | pending |" \
  "| T4 | 4 | build | The build. | implementor | — | — | 30 | REQ-1 | lib/a.sh | — | — | landed |")"
# A review row's artifact is its first record, as task-add writes it; the fixture writes it so the row stands as accepted.
awk -F'|' -v OFS='|' -v b="$RV_BASE" '/^rigor: / { print "rigor: double"; next } /^base-sha: / { print "base-sha: " b; next }
  $2 ~ /^ T[1-3] $/ { a = $9; sub(/,.*/, "", a); sub(/^ +/, "", a); $10 = " " a " " } { print }' "$RVP" > "$RVP.n" && mv "$RVP.n" "$RVP"
printf '\n## T1 — The critic reads it\n\nRead the build.\n\n## T2 — The auditor reads it\n\nRead the proof.\n\n## T3 — Both read it\n\nRead both.\n' >> "$RVP"
seal_fixture "$RVP" "$(run_log "$RVP")"; bind_marker "$RV" "$RVP"
bash -c '. "$1/owed.sh" && owed_approved_keep "$2"' _ "${BIONIC_HOOKS_DIR}/../payload/scripts/lib" "$RVP"
RV_SUM="$(cksum < "$RVP")"; RVBD="$RV/.bionic/docs/$RV_REC/briefs"
rv_type() { printf '%s\n' "$OUT" | sed -n 's/.*"subagent_type": *"\([^"]*\)".*/\1/p' | head -1; }
poke "$RV" start T1
expect_eq "RV-1 AC-12.1 a review row whose questions are the critic's starts with no role typed (exit 0), dispatched as the critic" \
  "0|bionic:critic" "$RC|$(rv_type)"
[ "$RC" = 0 ] || printf '%s\n' "$OUT" | sed 's/^/    | /'
expect_eq "RV-1b …and the plan's bytes are as approved" "$RV_SUM" "$(cksum < "$RVP")"
poke "$RV" start T2
expect_eq "RV-2 a review row whose question is the auditor's at double rigor starts as the auditor (exit 0)" \
  "0|bionic:auditor" "$RC|$(rv_type)"
expect_eq "RV-3 AC-12.3 its brief carries the tests the task cell's reruns mark names, in the row's words, beside the range it reads from the run's base" \
  "1|Reviewed range: $RV_BASE..$RV_HEAD (scope: whole)" \
  "$(grep -c '· reruns: tests/a.test.sh, b.test.sh ·' "$RVBD/T1.md")|$(grep '^Reviewed range:' "$RVBD/T1.md")"
expect_eq "RV-3b …and neither review brief prints a test list (beside RV-3's reruns line, the same file)" "0|0" \
  "$(grep -c '^Suites:' "$RVBD/T1.md")|$(grep -c '^Suites:' "$RVBD/T2.md")"
expect_eq "RV-4 naming the tests leaves the row a reader: its Files are its two records, and its brief has a Files line but no Re-executes" \
  "Files: $RV_REC/critic-adversarial.md, $RV_REC/critic-structure.md|0" \
  "$(grep '^Files:' "$RVBD/T1.md" | sed 's|\.bionic/docs/||g')|$(grep -c '^Re-executes:' "$RVBD/T1.md")"
expect_eq "RV-4b …and start made it no tree: the repository holds one worktree, its own" "1" "$(git -C "$RV" worktree list | wc -l | tr -d ' ')"
poke "$RV" start T3
expect_eq "RV-5 a review row whose questions are two roles' is refused (exit 1), naming the deal and offering the critic" \
  "1|1|1" "$RC|$(printf '%s\n' "$OUT" | grep -c 'are dealt to different roles at double rigor')|$(printf '%s\n' "$OUT" | grep -c -- '--role bionic:critic')"
POKE_BOUND="$RV_BOUND_WAS"

section "§FIX-CLASS: the brief of a fix born of a finding names each finding and asks for its class and every case of it (AC-12.1)"
# FIXTURE FIDELITY: a failed adversarial reading at the code with two findings, a fix row born of the first, another
# born of both, and the x code's row born of none; the real verb, and the block the role pages are rendered from.
# fails-when: a fix row's brief prints no finding, a finding without its title, or the finding with the class sentence
# dropped or typed apart from the block; a row born of no finding is asked for a class; or a builder role page does
# not carry the block's words.
FC="$(make_repo brief-fix-class)"; ( cd "$FC" && git commit -q --allow-empty -m init && git checkout -q -b wave/01-fixture )
FC_B="$(git -C "$FC" rev-parse HEAD)"; FC_C="$(s57_commit "$FC" lib/x.sh 'T1: the code')"
FCBD="$FC/.bionic/docs/record/wave-01-fixture/briefs"; mkdir -p "$FCBD"; FC_EV=record/wave-01-fixture/critic-adversarial.md
FCP="$FC/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"; mkdir -p "${FCP%/*}"
# Its rows are T-numbered, the review's too, so the plan is in the shape a publish holds it to.
fr_page "$FC_B" T2 lib/f1.sh T3 'lib/f1.sh, lib/f2.sh' | sed 's/^| R1 |/| T4 |/' > "$FCP"
bind_marker "$FC" "$FCP"
fr_record "${FC_B:0:10}" "${FC_C:0:10}" adversarial fail piece 2 > "$FC/.bionic/docs/$FC_EV"
{ printf 'run/v1|ev=step|n=%s|at=2026-11-02T00:00:0%sZ\n' 4 1 5 2 6 3
  fr_proof "$FC_C" "$FC_EV" adversarial fail piece 2026-11-02T00:02:00Z
  fr_born T2 "$FC_EV#1" 2026-11-02T00:03:01Z; fr_born T3 "$FC_EV#1,$FC_EV#2" 2026-11-02T00:03:02Z; } > "$(run_log "$FCP")"
FC_BLOCK="$(cat "$BIONIC_SCRIPTS_DIR/agents-src/blocks/fix-class.md" 2>/dev/null)"
expect_nonempty "FC-0 the block the fix's words come from holds them" "$FC_BLOCK"
# Of the part of a brief between its working head and its plan line, where a row's findings are printed, each finding
# line and each line of the block's words, in order.
fc_part() {
  FC_W="$FC_BLOCK" awk 'BEGIN { n = split(ENVIRON["FC_W"], L, "\n"); for (i = 1; i <= n; i++) w[L[i]] = 1 }
    /^Working head: / { f = 1; next } /^Plan: / { f = 0 } f && (/^finding / || ($0 in w))' "$FCBD/$1.md" 2>/dev/null
}
poke "$FC" brief T2 fc-T2
expect_eq "FC-1 the brief of a fix born of one finding renders (exit 0): the finding with its title, then the block's words" \
  "0|$(printf '%s\n' "finding $FC_EV#1: S2 on lib/f1.sh:1 the f1 writer drops its error" "$FC_BLOCK")" "$RC|$(fc_part fc-T2)"
[ "$RC" = 0 ] || printf '%s\n' "$OUT" | sed 's/^/    | /'
poke "$FC" brief T3 fc-T3
expect_eq "FC-2 a fix born of two findings names both, in their record's order, then the words once" \
  "0|$(printf '%s\n' "finding $FC_EV#1: S2 on lib/f1.sh:1 the f1 writer drops its error" \
    "finding $FC_EV#2: S2 on lib/f2.sh:1 the f2 writer drops its error" "$FC_BLOCK")" "$RC|$(fc_part fc-T3)"
poke "$FC" brief T1 fc-T1
expect_eq "FC-3 a row born of no finding is asked for no class: its part is empty (exit 0; FC-1 read the same part)" \
  "0|" "$RC|$(fc_part fc-T1)"
for FC_ROLE in implementor senior-implementor; do
  FC_PAGE="$(awk '/^<!-- FIX-CLASS-END -->$/ { f = 0 } f; /^<!-- FIX-CLASS-BEGIN -->$/ { f = 1 }' "$BIONIC_SCRIPTS_DIR/agents/$FC_ROLE.md")"
  expect_eq "FC-4 the $FC_ROLE role page carries the block's words, between its markers, and they are not empty" \
    "words|$FC_BLOCK" "${FC_PAGE:+words}|$FC_PAGE"
done

# The findings' rows as printed, pasted and born with their reuse line unfilled, in a copy of the plan where none is born.
cp "$FCP" "$TMPROOT/fc-plan"; cp "$(run_log "$FCP")" "$TMPROOT/fc-log"
grep -v '^| T[23] |' "$TMPROOT/fc-plan" > "$FCP"; grep -v '|ev=born|' "$TMPROOT/fc-log" > "$(run_log "$FCP")"
poke "$FC" task-add --findings "$FC_EV"; RU_F="$(grep -cFx "$RU_FORM reused <site>" <<< "$OUT")"
ta_put "$FCP" "$(grep '^| T' <<< "$OUT")"; printf '\n%s\n' "$(awk '/^## T/ { f = 1 } /^poker:/ { f = 0 } f' <<< "$OUT")" >> "$FCP"
poke "$FC" task-add --findings "$FC_EV"
expect_eq "RU-4 each finding's section is printed with the line to fill, and left unfilled its birth is refused naming the search" \
  "2|1|1|0" "$RU_F|$RC|$(grep -c '^T[0-9]*: .* names no search' <<< "$OUT")|$(grep -c '|ev=born|' "$(run_log "$FCP")")"
cp "$TMPROOT/fc-plan" "$FCP"; cp "$TMPROOT/fc-log" "$(run_log "$FCP")"

section "§FIX-RECORD: a fix whose record lacks its class or a planted case is refused at its landing (AC-12.2)"
# FIXTURE FIDELITY: §FIX-CLASS's world; the record in the wave's record folder, where the landing reads a task's
# record; the landing's own reader and its publish, from line.sh.
# fails-when: the check accepts a record with class: and no planted:, or one with neither; a fix whose record names both
# is held; a row born of no finding is asked for either; or the publish lands a fix whose record lacks one.
FR_DIR="$FC/.bionic/docs/record/wave-01-fixture"; FR_LINE="$BIONIC_SCRIPTS_DIR/payload/scripts/lib/line.sh"
fr_lacks() { bash -c '. "$1" && line_fix_lacks "$2" "$3"' _ "$FR_LINE" "$FCP" "$1" 2>&1; }
fr_publish() { bash -c '. "$1" && line_publish "$2" "$3"; echo "rc=$?"' _ "$FR_LINE" "$FCP" "$1" 2>&1; }
rm -f "$FR_DIR/T2.md"
expect_eq "FR-1 a fix born of a finding with no record lacks both lines" "$(printf '%s\n' class planted)" "$(fr_lacks T2)"
printf '# T2\n\nclass: a writer that drops its error\n' > "$FR_DIR/T2.md"
expect_eq "FR-2 a record that names the class and no planted case lacks the planted line" "planted" "$(fr_lacks T2)"
FR_OUT="$(fr_publish T2)"
expect_contains "FR-2b …and the publish refuses it (exit 2), naming the row and the line it lacks" \
  "REFUSED reason=fix-class row=T2" "$FR_OUT"
expect_contains "FR-2c …saying the line it lacks" "T2.md lacks planted:" "$FR_OUT"
expect_contains "FR-2d …the refusal's end" "rc=2" "$FR_OUT"
printf '# T2\n\n  class: indented, so not the line\nplanted: lib/f3.sh:4 a third writer — tests/a.test.sh caught it\n' > "$FR_DIR/T2.md"
expect_eq "FR-3 a class: line that is not flush left is no class" "class" "$(fr_lacks T2)"
printf '# T2\n\nclass: a writer that drops its error\nplanted: lib/f3.sh:4 a third writer — tests/a.test.sh caught it\n' > "$FR_DIR/T2.md"
expect_eq "FR-4 a record naming both lacks nothing (FR-1 read the same check)" "" "$(fr_lacks T2)"
FR_OUT="$(fr_publish T2)"
expect_contains "FR-4b …and the publish goes past the record: it is refused for another cause (FR-2b read the same publish)" \
  "rc=" "$FR_OUT"
expect_absent "FR-4c …never this one" "reason=fix-class" "$FR_OUT"
rm -f "$FR_DIR/T1.md"
expect_eq "FR-5 a row born of no finding lacks nothing, with no record at all (FR-1 read the same check)" "" "$(fr_lacks T1)"

finish
