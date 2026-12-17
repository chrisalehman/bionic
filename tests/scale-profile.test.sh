#!/bin/bash
# Tests for payload/scripts/lib/scale.sh — THE SCALE PROFILE.
#   §CELL   the table: every cell, and the refusal of a scale or column it does not hold
#   §TASK   a task-scale fixture at every reader: engagement binds the run; `facts_owed
#           single task` deals one critic; the dispatch wall refuses the fourth writer;
#           close-out accepts `fix/x` and holds on it until the PR merges
#   §TABLE  SKILL.md's scale table cell for cell against the library; no integrate cell, and
#           no page of the method, names a merge as a route
#   §ONE-TEST  the skill's page states the one test, and three pages cite it
#   §WHOSE-CALL  the decision page states whose call an act is, once; the pages that stated it point there
#   §REVIEW-START  one page says when a review starts; two point there
#   §ONE-QUESTION  the question is opinion.sh's constant: both pages pinned to it, the renderer able to fill it
#
# fails-when: two readers dealt unflagged, a branch refused, a fourth writer admitted with no
# person's cap, a cell of the doctrine table differing from the library, or a merge named as a
# route.
# Engagement and close-out roots are SYNTHESIZED: a plan with only the keys its reader asks, in a real git repository for close-out. The dispatch fixtures are the wall's own with the plan's `scale:` line rewritten, so the wall reads the cell, not the fixture.
# Each task-scale row has a wave-scale pair whose answer moves.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/live-answer.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/swept-marker.sh"
. "$(dirname "$0")/dispatch-preflight.prelude.sh"

SP_REPO="$(cd "$(dirname "$0")/.." && pwd -P)"
SP_LIB="$SP_REPO/payload/scripts/lib"
SP_SKILL="$SP_REPO/skills/canonical-sdlc/SKILL.md"
SP_STEP8="$SP_REPO/skills/canonical-sdlc/steps/8.md"
SP_ENGAGE="${BIONIC_HOOKS_DIR}/engage.sh"
SP_CLOSE="$SP_REPO/payload/scripts/close-out.sh"

# sp_ask sets SP_OUT, SP_RC and SP_ERR in this shell: a command substitution would lose them.
SP_OUT=""; SP_RC=0; SP_ERR=""
sp_ask() {
  SP_OUT="$(bash -c '. "$1/scale.sh" || exit 9; scale_cell "$2" "$3"' _ "$SP_LIB" "$1" "$2" 2>"$SANDBOX/.sp-err")"
  SP_RC=$?
  SP_ERR="$(cat "$SANDBOX/.sp-err" 2>/dev/null)"
}
sp_cell() { sp_ask "$1" "$2"; printf '%s' "$SP_OUT"; }

section "§CELL — one table, three rows, seven columns, one reader (D25)"

SP_COLUMNS="patrol rigor writers regression branch integrate dealing"
SP_WANT_task="no single 3 no any pr piece"
SP_WANT_wave="yes double uncapped yes wave/<NN>-<slug> pr piece+whole"
SP_WANT_epic="yes double uncapped no epic/<NN>-<slug> pr piece"
for sp_s in task wave epic; do
  eval "sp_want=\$SP_WANT_$sp_s"
  set -- $sp_want
  for sp_c in $SP_COLUMNS; do
    sp_got="$(sp_cell "$sp_s" "$sp_c")"
    expect_eq "C.$sp_s.$sp_c — scale_cell $sp_s $sp_c" "$1" "$sp_got"
    shift
  done
done

sp_ask task patrol
expect_eq "C.rc0 a known cell exits 0" "0" "$SP_RC"
expect_eq "C.rc1 …and prints it" "no" "$SP_OUT"
sp_ask sprint patrol
expect_eq "C.u1 a scale the table does not hold exits 1" "1" "$SP_RC"
expect_empty "C.u2 …and prints no cell" "$SP_OUT"
expect_contains "C.u3 …and its line names the fix" "use task, wave or epic" "$SP_ERR"
sp_ask task colour
expect_eq "C.u4 a column the table does not hold exits 1" "1" "$SP_RC"
expect_empty "C.u5 …and prints no cell" "$SP_OUT"

section "§TASK — a task-scale fixture at every reader (AC-5.1)"

sp_engage_root() {
  local r p
  mkdir -p "$SANDBOX/engage-$1/.bionic/tmp" "$SANDBOX/engage-$1/.bionic/docs/plans"
  r="$(cd "$SANDBOX/engage-$1" && pwd -P)"
  p="$r/.bionic/docs/plans/$1.plan.md"; mkdir -p "$r/.bionic/docs/record/$1"
  printf -- '---\ncanonical_sdlc_version: 15\nscale: %s\n---\n' "$2" > "$p"
  printf 'run/v1|ev=step|n=4|at=2026-10-04T00:00:00Z\n' > "$(run_log "$p")"
  printf '%s' "$r"
}
sp_engage() {
  local payload
  payload="$(jq -nc --arg s "$1" --arg c "$2" \
    '{session_id:$s,prompt_id:"p-1",transcript_path:"/dev/null",cwd:$c,
      permission_mode:"default",hook_event_name:"PreToolUse",
      tool_name:"Skill",tool_input:{skill:"bionic:canonical-sdlc"},tool_use_id:"toolu_sp"}')"
  env -u CLAUDE_PROJECT_DIR CLAUDE_CODE_SESSION_ID="$1" bash "$SP_ENGAGE" <<< "$payload" >/dev/null 2>&1
}
sp_plan_of() { sed -n 's/^plan=//p' "$1/.bionic/tmp/engaged-$2.state" 2>/dev/null | head -1; }
SP_ESID="5ca1e0e1-1111-2222-3333-444444444444"

SP_ET="$(sp_engage_root etask task)"
sp_engage "$SP_ESID" "$SP_ET"
expect_eq "T.e1 engagement at scale: task binds the task-scale run" "$SP_ET/.bionic/docs/plans/etask.plan.md" "$(sp_plan_of "$SP_ET" "$SP_ESID")"
SP_EW="$(sp_engage_root ewave wave)"
sp_engage "$SP_ESID" "$SP_EW"
expect_eq "T.e3 the pair: engagement at scale: wave binds its run" "$SP_EW/.bionic/docs/plans/ewave.plan.md" "$(sp_plan_of "$SP_EW" "$SP_ESID")"

sp_owed() { bash -c '. "$1/proof.sh" || exit 9; facts_owed "$2" "$3"' _ "$SP_LIB" "$1" "$2" 2>/dev/null; }
SP_OT="$(sp_owed single task)"
expect_eq "T.d1 facts_owed single task deals three questions" "3" "$(printf '%s\n' "$SP_OT" | grep -c '^review	')"
expect_eq "T.d2 …each to bionic:critic" "bionic:critic" "$(printf '%s\n' "$SP_OT" | awk -F'\t' '$1 == "review" { print $3 }' | sort -u)"
expect_eq "T.d3 …each a piece read, no whole read" "piece" "$(printf '%s\n' "$SP_OT" | awk -F'\t' '$1 == "review" { print $4 }' | sort -u)"
SP_OW="$(sp_owed single wave)"
expect_eq "T.d4 the pair: at wave the two code questions owe a whole read" "2" "$(printf '%s\n' "$SP_OW" | awk -F'\t' '$4 == "whole"' | grep -c .)"
SP_OD="$(sp_owed double task)"
expect_eq "T.d5 a flag that raises task to double is still dealt: the auditor takes evidence" "bionic:auditor" "$(printf '%s\n' "$SP_OD" | awk -F'\t' '$2 == "evidence" { print $3 }')"
expect_eq "T.d6 a scale the profile does not hold deals nothing" "" "$(sp_owed single sprint)"

sp_task_repo() {
  local r p
  r="$(make_repo "$1" yes)"
  write_attestation "$r" "$SID_A"
  p="$r/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md"
  sed 's/^scale: wave$/scale: task/' "$p" > "$p.tmp" && mv "$p.tmp" "$p"
  printf '%s' "$r"
}
SP_NONE="$SANDBOX/.sp-none.jsonl"
mk_transcript "$SP_NONE" none

REPO="$(sp_task_repo sp-w3)"
expect_eq "T.w0 the fixture really is task-scale" "yes" \
  "$(grep -q '^scale: task$' "$REPO/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md" && echo yes || echo no)"
s22_roster_row "$REPO" "$SID_A" "W-ONE"
s22_roster_row "$REPO" "$SID_A" "W-TWO"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$BRIEF_FULL" "W-THREE" "claude-sonnet-5" "$SP_NONE" "implementor")"
expect_eq "T.w1 two writers open at task scale → the third is ADMITTED" "allow" "$GATE_VERDICT"
REPO="$(sp_task_repo sp-w4)"
s22_roster_row "$REPO" "$SID_A" "W-ONE"
s22_roster_row "$REPO" "$SID_A" "W-TWO"
s22_roster_row "$REPO" "$SID_A" "W-THREE"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$BRIEF_FULL" "W-FOUR" "claude-sonnet-5" "$SP_NONE" "implementor")"
expect_eq "T.w2 three writers open at task scale → the fourth is REFUSED" "deny" "$GATE_VERDICT"
expect_contains "T.w3 …by the budget wall, at the scale's cap" "writers: budget=3 open=3 with-this-dispatch=4" "$GATE_VERR"
expect_contains "T.w4 …which names the cap's source, the scale profile" "the task scale's writer cap" "$GATE_VERR"
expect_contains "T.w4b …and each holding writer with its state, its row - when no roster row names one" \
  "    open: W-ONE (row -, holds) — once it has landed, close it" "$GATE_VERR"
s22_set_budget "$REPO" "writers=5 source=user"
run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$BRIEF_FULL" "W-FOUR" "claude-sonnet-5" "$SP_NONE" "implementor")"
expect_eq "T.w6 a person's writers=5 line overrides the cell: the fourth is ADMITTED" "allow" "$GATE_VERDICT"

sp_co_root() {
  local d="$SANDBOX/co-$1" p
  mkdir -p "$d"
  (
    cd "$d" || exit 1
    git init -q -b main 2>/dev/null || { git init -q && git checkout -q -b main; }
    echo a > f.txt; git add f.txt; git commit -qm seed
    git checkout -qb fix/x; echo b >> f.txt; git commit -qam fix; git checkout -q main
  ) >/dev/null 2>&1
  p="$d/.bionic/docs/plans/epic-99-test/fix-x.plan.md"
  mkdir -p "${p%/*}" "$d/.bionic/tmp" "$d/.bionic/docs/record/fix-x"
  printf -- '---\ngoverning-skill: canonical-sdlc\ncanonical_sdlc_version: %s\nintent: bugfix\nrigor: single\nscale: %s\nintegration-branch: main\nworking-branch: fix/x\n---\n\n# Fix x\n' "${3:-15}" "$2" > "$p"
  printf 'run/v1|ev=step|n=8|at=2026-10-04T00:00:00Z\n' > "$(run_log "$p")"
  printf '%s' "$d"
}
SP_CT="$(sp_co_root task task)"
SP_MAIN0="$(git -C "$SP_CT" rev-parse main)"
SP_CO_OUT="$(cd "$SP_CT" && bash "$SP_CLOSE" "$SP_CT/.bionic/docs/plans/epic-99-test/fix-x.plan.md" check 2>&1)"
SP_CO_RC=$?
expect_eq "T.c1 close-out check on a task-scale fix/x exits 0" "0" "$SP_CO_RC"
expect_contains "T.c2 …and reaches its merge line" "merge: " "$SP_CO_OUT"
expect_absent "T.c3 …with no branch-shape refusal" "shaped" "$SP_CO_OUT"
expect_contains "T.c4 the unmerged branch holds the merge: it is not reachable from the integration branch" "merge: WOULD REFUSE — fix/x @ " "$SP_CO_OUT"
expect_contains "T.c5 …and the line names the pull request that is not recorded" "is not reachable from main (no pull request of fix/x against main is recorded)" "$SP_CO_OUT"
expect_eq "T.c6 …and merges nothing" "$SP_MAIN0" "$(git -C "$SP_CT" rev-parse main)"
SP_CW="$(sp_co_root wave wave)"
SP_MAINW="$(git -C "$SP_CW" rev-parse main)"
SP_CO_OUT="$(cd "$SP_CW" && bash "$SP_CLOSE" "$SP_CW/.bionic/docs/plans/epic-99-test/fix-x.plan.md" check 2>&1)"
expect_absent "T.c7 the pair: at wave scale fix/x is not refused for its shape either" "shaped" "$SP_CO_OUT"
expect_contains "T.c8 …and the same check holds the merge the same way" "is not reachable from main (no pull request of fix/x against main is recorded)" "$SP_CO_OUT"
expect_eq "T.c9 …and merges nothing" "$SP_MAINW" "$(git -C "$SP_CW" rev-parse main)"

section "§TABLE — the doctrine's scale table is the library's rows, and no route is a merge (AC-13.5)"

sp_table() {
  awk -F'|' '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); gsub(/`/, "", s); return s }
    /^\| Scale \|/ { for (i = 2; i < NF; i++) h[i] = tolower(trim($i)); n = NF; inT = 1; next }
    inT && /^\|---/ { next }
    inT && /^\|/ { s = trim($2); line = s; for (i = 3; i < n; i++) line = line "\t" h[i] "=" trim($i); print line; next }
    inT { exit }' "$1"
}
SP_ROWS="$(sp_table "$SP_SKILL")"
expect_eq "B.0 the extractor finds the three rows before a cell is compared" "3" "$(printf '%s\n' "$SP_ROWS" | grep -c .)"
for sp_s in task wave epic; do
  sp_row="$(printf '%s\n' "$SP_ROWS" | awk -F'\t' -v s="$sp_s" '$1 == s')"
  for sp_c in $SP_COLUMNS; do
    sp_doc="$(printf '%s\n' "$sp_row" | tr '\t' '\n' | sed -n "s/^$sp_c=//p")"
    sp_lib="$(sp_cell "$sp_s" "$sp_c")"
    # Two empties are not agreement: each side names its own absence.
    expect_eq "B.$sp_s.$sp_c — the doctrine's cell is the library's" "${sp_lib:-<no library cell>}" "${sp_doc:-<no doctrine cell>}"
  done
  expect_eq "B.$sp_s.pr — the integrate cell is the pull request, in the library and in the doctrine" "pr pr" \
    "$(sp_cell "$sp_s" integrate) $(printf '%s\n' "$sp_row" | tr '\t' '\n' | sed -n 's/^integrate=//p')"
  expect_absent "B.$sp_s.m — …and neither names a merge" "merge" "$(sp_cell "$sp_s" integrate) $(printf '%s\n' "$sp_row" | tr '\t' '\n' | sed -n 's/^integrate=//p')"
done
expect_contains "B.p the step-8 page names the pull request as the route" "pull request" "$(cat "$SP_STEP8")"
expect_eq "B.m2 …and names no local merge" "0" "$(grep -c 'local merge' "$SP_STEP8")"
expect_eq "B.m3 the skill's page names no local merge" "0" "$(grep -c 'local merge' "$SP_SKILL")"

section "§ONE-TEST — the skill's page states the one test for every judgment call, and three pages cite it"

SP_SKILL_REL="skills/canonical-sdlc/SKILL.md"
# sp_copy <name> -> a copy of what the render reads and writes, under the sandbox.
sp_copy() {
  local t="$SANDBOX/keep-$1" p
  for p in agents-src agents skills payload/commands payload/context payload/integrity payload/.claude-plugin \
    payload/scripts/lib/plan-read.sh payload/scripts/lib/opinion.sh payload/scripts/lib/loader.sh; do
    mkdir -p "$t/$(dirname "$p")" && cp -R "$SP_REPO/$p" "$t/$(dirname "$p")/"
  done
  printf '%s' "$t"
}
# sp_render <name> [<line>] -> `<render exit>|<copy's skill page>`, the line cut from the skill page's template first.
sp_render() {
  local t
  t="$(sp_copy "$1")"
  if [ -n "${2:-}" ]; then
    /usr/bin/grep -vF "$2" "$t/agents-src/templates/skills/canonical-sdlc/SKILL.md.tmpl" > "$t/cut.tmpl" \
      && cat "$t/cut.tmpl" > "$t/agents-src/templates/skills/canonical-sdlc/SKILL.md.tmpl"
  fi
  ( cd "$t" && bash agents-src/render.sh >/dev/null 2>&1 ); echo "$?|$t/$SP_SKILL_REL"
}
SP_PLAIN="$(sp_render plain)"

SP_ONE="$SP_SKILL_REL skills/decision/SKILL.md skills/canonical-sdlc/steps/6.md agents/senior-implementor.md"
sp_fp() { sed -n "s/^FIRST_PRINCIPLES='\([^']*\)'\$/\1/p" "$1/payload/scripts/lib/opinion.sh"; }
SP_FP="$(sp_fp "$SP_REPO")"
expect_contains "O.0 precondition: opinion.sh's question reads, one line" "first principles" "$SP_FP"
sp_one() {
  local p w
  for p in $SP_ONE; do
    for w in "$SP_FP" 'layer where the problem lives' 'The clean design first'; do
      /usr/bin/grep -qF "$w" "$1/$p" && printf 1 || printf 0
    done; printf ' '
  done
}
expect_eq "O.1 the skill's page states the test in opinion.sh's words and no inline words of its own, and the other three cite it by name" \
  "101 001 001 001 " "$(sp_one "$SP_REPO")"
SP_ONE_PARA="$(/usr/bin/grep -F '**The clean design first.**' "$SP_SKILL")"
for sp_w in 'defer a concern that belongs to a later wave, and name it on the release card with its reason' \
  'mend now when later waves depend on it, or when the code is already open in this wave'; do
  expect_contains "O.2 the paragraph holds what follows from the test: $sp_w" "$sp_w" "$SP_ONE_PARA"
done
SP_DOCS="$(awk '/^## /{ s = ($0 == "## Whose call it is") } s && /^- / && index($0, "touches only the release'"'"'s documents")' "$SP_REPO/skills/decision/SKILL.md")"
expect_eq "O.2c the decision page holds the documents rule once, as its own bullet outside the cap bullet" \
  "1|- A correction that touches only the release's documents" \
  "$(printf '%s\n' "$SP_DOCS" | /usr/bin/grep -c .)|$(printf '%s' "$SP_DOCS" | cut -c1-56)"
expect_contains "O.2d …past the fix cap, and uncounted against it" "not counted against the cap" "$SP_DOCS"
sp_t="${SP_PLAIN#*|}"; sp_t="${sp_t%/$SP_SKILL_REL}"
expect_eq "O.3 the render runs and leaves every page as committed" "0|101 001 001 001 0" \
  "${SP_PLAIN%%|*}|$(sp_one "$sp_t")$(for p in $SP_ONE; do cmp -s "$SP_REPO/$p" "$sp_t/$p" || echo "$p"; done | /usr/bin/grep -c .)"
sp_t="$(sp_render one '**The clean design first.**')"; sp_r="${sp_t#*|}"
expect_eq "O.4 with the paragraph cut from the template, the render runs and the page states no test" "0|000 001 001 001 " \
  "${sp_t%%|*}|$(sp_one "${sp_r%/$SP_SKILL_REL}")"

section "§WHOSE-CALL — the decision page states whose call an act is, once; every page that stated it points there"

# Every check reads the section's sentences, split at ". " with the bold marks and bullets gone, and asks for the
# tokens a sentence must hold, so the page's wording can move while what it settles cannot.
SP_DECIDE="skills/decision/SKILL.md"
sp_section() { awk '/^## /{ s = ($0 == "## Whose call it is"); next } s' "$1" 2>/dev/null; }
sp_sentences() {  # text on stdin -> one sentence a line
  awk '{ gsub(/\*\*/, ""); sub(/^[[:space:]]*(- |> ?)/, ""); n = split($0, a, /\. /)
         for (i = 1; i <= n; i++) if (a[i] ~ /[^[:space:]]/) print a[i] }'
}
sp_held() {  # <text> <token>... -> how many of the text's sentences hold every token
  local x="$1"; shift
  printf '%s\n' "$x" | sp_sentences | awk -v t="$(printf '%s\034' "$@")" '
    BEGIN { n = split(t, w, "\034") - 1 } { for (i = 1; i <= n; i++) if (!index($0, w[i])) next; c++ } END { print c + 0 }'
}
SP_WHOSE="$(sp_section "$SP_REPO/$SP_DECIDE")"
expect_eq "W.0 precondition: the section reads, and splits into sentences" "1" \
  "$(printf '%s\n' "$SP_WHOSE" | sp_sentences | awk 'END { print (NR >= 8) }')"

sp_kinds() { sp_held "$1" "is the person's when"; }
expect_eq "W.1 AC-33.1 one heading; one sentence on the page says whose a call is, inside the section, naming the four kinds" "1|1|1" \
  "$(/usr/bin/grep -cx '## Whose call it is' "$SP_REPO/$SP_DECIDE")|$(sp_kinds "$(cat "$SP_REPO/$SP_DECIDE")")|$(sp_held "$SP_WHOSE" \
    "is the person's when" "hard to undo" "changes what the release contains" "leaves this machine" "spends money")"
awk '{ print } $0 == "## When it applies" { print ""; print "A call is the person'"'"'s when it is hard to undo, changes what the release contains, leaves this machine, or touches the network." }' \
  "$SP_REPO/$SP_DECIDE" > "$SANDBOX/decide-two.md"
expect_eq "W.1p …with a second copy planted under another heading and changed by one kind, the page reads two" "2" \
  "$(sp_kinds "$(cat "$SANDBOX/decide-two.md")")"

SP_FIX=("fix to a review finding" "working branch" "orchestrator's")
expect_eq "W.2 AC-34.1 a sentence of the section makes a fix to a review finding on the working branch the orchestrator's" "1" \
  "$(sp_held "$SP_WHOSE" "${SP_FIX[@]}")"
awk -v k="fix to a review finding" '/^## /{ s = ($0 == "## Whose call it is") } s && index($0, k) { m = $0; next }
  { print } $0 == "## The short form" { print ""; print m }' "$SP_REPO/$SP_DECIDE" > "$SANDBOX/decide-moved.md"
expect_eq "W.2p …with that sentence moved under another heading, the section holds none and the page still holds it" "0|1" \
  "$(sp_held "$(sp_section "$SANDBOX/decide-moved.md")" "${SP_FIX[@]}")|$(sp_held "$(cat "$SANDBOX/decide-moved.md")" "${SP_FIX[@]}")"
expect_eq "W.3 AC-34.2 hard to undo is judged from the person's seat, and an act hard only for the tool is not the person's on that ground" "1|1" \
  "$(sp_held "$SP_WHOSE" "to undo" "person's seat")|$(sp_held "$SP_WHOSE" "only the tool" "to undo" "not the person's")"
expect_eq "W.4 AC-34.3 a question from the person is never a ruling" "1" \
  "$(sp_held "$SP_WHOSE" "question from the person" "never" "ruling")"
expect_eq "W.5 AC-34.4 an unattended run grants nothing new; the run does not stop at the person's call and carries on; the cap's raise carries its reason" "1|1|1" \
  "$(sp_held "$SP_WHOSE" "unattended run" "grants")|$(sp_held "$SP_WHOSE" "does not stop" "carries on with whatever else is open")|$(sp_held "$SP_WHOSE" "cap on fixes" "carries its reason")"

# The allowances are the raise function's own list, so one it gains and the page lacks is named here.
sp_allow_lacks() {  # <root> -> each allowance the root's raise function moves, its raiser setting and the starts limit, that the root's section does not name
  local n w
  w="$(sp_section "$1/$SP_DECIDE")"
  for n in $(bash -c '. "$1/payload/scripts/lib/plan-read.sh" && allowance_raised' _ "$1") fix-cap-raiser starts-raise; do
    case "$w" in *"\`$n:\`"*) ;; *) printf '%s ' "$n" ;; esac
  done
}
expect_eq "W.5a precondition: the raise function names its allowances, the cap on fixes first" "fix-cap|1" \
  "$(bash -c '. "$1/payload/scripts/lib/plan-read.sh" && allowance_raised' _ "$SP_REPO" | head -1)|$(bash -c '. "$1/payload/scripts/lib/plan-read.sh" && allowance_raised' _ "$SP_REPO" | awk 'END { print (NR >= 3) }')"
expect_eq "W.5b AC-34.4 the section names every allowance the raise function moves, the setting naming who raises the cap, and the starts limit" \
  "" "$(sp_allow_lacks "$SP_REPO")"
SP_AL="$(sp_copy allow)"
sed 's/^PLAN_BUDGETS="code /PLAN_BUDGETS="docs code /' "$SP_AL/payload/scripts/lib/plan-read.sh" > "$SP_AL/pr.sh" && cat "$SP_AL/pr.sh" > "$SP_AL/payload/scripts/lib/plan-read.sh"
expect_eq "W.5c …and with an allowance added to the function and the page unchanged, the lack is named" "overrun-docs " "$(sp_allow_lacks "$SP_AL")"

# One home: a sentence of the section, or a known paraphrase of an older statement, found on any page under skills,
# agents or payload/context but the decision page is a second statement. The working principles are the general
# rule for a session with no run, so they are left out by name.
SP_PARA=("is the person's when" "Stop and wake" "do not proceed past it" "only the person can settle" "bring to the person" "waits for the user"
  "the user's decision only when" "a call that is yours you decide" "Ask first" "If a wrong call can be reverted")
sp_rule_said() {  # <root> -> the pages holding a sentence of the section or a known paraphrase, space-joined
  local nd="$SANDBOX/needles"
  { sp_section "$1/$SP_DECIDE" | sp_sentences | awk '{ sub(/\.$/, "") } length($0) >= 30'; printf '%s\n' "${SP_PARA[@]}"; } > "$nd"
  (cd "$1" && find skills agents payload/context -name '*.md' ! -path payload/context/working-principles.md | sort |
    while read -r f; do
      awk -v f="$f" 'NR == FNR { n[++k] = $0; next } { gsub(/\*\*/, ""); sub(/^[[:space:]]*(- |> ?)/, ""); t = t " " $0 }
        END { gsub(/[[:space:]]+/, " ", t); for (i = 1; i <= k; i++) if (index(t, n[i])) { print f; exit } }' "$nd" "$f"
    done) | paste -sd' ' -
}
expect_eq "W.6 AC-33.2 no page but the decision page holds a sentence of the section or a known paraphrase" \
  "$SP_DECIDE" "$(sp_rule_said "$SP_REPO")"
SP_POINTED="$SP_SKILL_REL skills/canonical-sdlc/dispatch.md skills/canonical-sdlc/steps/3.md skills/canonical-sdlc/steps/6.md payload/context/severity.md skills/canonical-sdlc/operational-rules.md"
expect_eq "W.7 AC-33.2 each of the six pages that stated the rule points to the section by its heading" "" \
  "$(for p in $SP_POINTED; do /usr/bin/grep -qF '"Whose call it is"' "$SP_REPO/$p" || printf '%s ' "$p"; done)"
expect_eq "W.7b …and the run's page says to read it before Step 4" "1" \
  "$(sp_held "$(cat "$SP_REPO/$SP_SKILL_REL")" "Before Step 4" '"Whose call it is"')"

SP_PL="$(sp_copy plant)"
SP_PLANTED="Room for size and for a budget's overrun is raised only by the person."
printf '\n%s\n' "$SP_PLANTED" >> "$SP_PL/agents-src/templates/skills/canonical-sdlc/steps/5.md.tmpl"
SP_PLRC="$(cd "$SP_PL" && bash agents-src/render.sh >/dev/null 2>&1; echo $?)"
expect_eq "W.8 precondition: a rule sentence planted in a step's template renders onto its page (exit 0)" "0|1" \
  "$SP_PLRC|$(/usr/bin/grep -cxF "$SP_PLANTED" "$SP_PL/skills/canonical-sdlc/steps/5.md")"
expect_eq "W.8b …and the search names the planted page" "skills/canonical-sdlc/steps/5.md $SP_DECIDE" "$(sp_rule_said "$SP_PL")"

section "§ONE-QUESTION — the question is opinion.sh's constant: both pages state it word for word, and the renderer can fill it"

# The landing judges the generated pages with the last release's renderer, which leaves an unknown token raw, so the
# two templates hold the sentence itself and this pin holds each page's sentence to the constant. Once the landing's
# renderer knows @@FIRST_PRINCIPLES@@, the templates take the token and the pin goes.
sp_fp_said() {  # <root> -> one "<page> <sentence>" line per page that states the question
  awk 'index($0, "**The clean design first.**") == 1 { s = $0; sub(/^.*mid-run alike: /, "", s); sub(/ Default to,.*$/, "", s)
         print "skills/canonical-sdlc/SKILL.md " s }' "$1/$SP_SKILL_REL"
  awk 'index($0, "- **first-principles** — ") == 1 { s = $0; sub(/^- \*\*first-principles\*\* — /, "", s)
         print "payload/context/checks-structure.md " s }' "$1/payload/context/checks-structure.md"
}
sp_fp_off() {  # <root> <question> -> the pages whose sentence is not the question, space-joined
  local pg said
  said="$(sp_fp_said "$1")"
  for pg in "$SP_SKILL_REL" payload/context/checks-structure.md; do
    printf '%s\n' "$said" | /usr/bin/grep -xF "$pg $2" >/dev/null || printf '%s ' "$pg"
  done
}
SP_TMPLS="agents-src/templates/skills/canonical-sdlc/SKILL.md.tmpl agents-src/blocks/checks-structure.md"
expect_eq "Q.0 precondition: each page's sentence reads, one line a page" "2" \
  "$(sp_fp_said "$SP_REPO" | awk 'NF > 3' | /usr/bin/grep -c .)"
expect_eq "Q.1 each page states opinion.sh's question word for word" "" "$(sp_fp_off "$SP_REPO" "$SP_FP")"
expect_eq "Q.2 each template keeps the sentence and no token: the landing renders with the last release's renderer, which leaves the token raw" \
  "0:1 0:1 " "$(for t in $SP_TMPLS; do printf '%s:%s ' "$(/usr/bin/grep -cF '@@FIRST_PRINCIPLES@@' "$SP_REPO/$t")" "$(/usr/bin/grep -cF "$SP_FP" "$SP_REPO/$t")"; done)"

SP_Q="$(sp_copy question)"
SP_NEW='Does the change remove its cause at the layer it lives in? A planted question for this suite.'
sp_plant() {  # <copy> <question|empty> -> opinion.sh's constant set to the question, or its line removed when empty
  awk -v q="$2" '/^FIRST_PRINCIPLES=/ { if (q != "") print "FIRST_PRINCIPLES='"'"'" q "'"'"'"; next } 1' \
    "$1/payload/scripts/lib/opinion.sh" > "$1/op.sh" && cat "$1/op.sh" > "$1/payload/scripts/lib/opinion.sh"
}
sp_plant "$SP_Q" "$SP_NEW"
expect_eq "Q.3 precondition: the copy's opinion.sh holds the planted question" "$SP_NEW" "$(sp_fp "$SP_Q")"
expect_eq "Q.4 with the constant alone changed, the pin names both pages" "$SP_SKILL_REL payload/context/checks-structure.md " \
  "$(sp_fp_off "$SP_Q" "$SP_NEW")"
sp_q_words() {  # <text> -> new:old, each 1 when the text holds that question
  printf '%s:%s' "$(printf '%s' "$1" | /usr/bin/grep -qF "$SP_NEW" && echo 1 || echo 0)" \
    "$(printf '%s' "$1" | /usr/bin/grep -qF "$SP_FP" && echo 1 || echo 0)"
}
expect_eq "Q.5 the opinion's prompt reads the constant: the planted question and not the old" "1:0" \
  "$(sp_q_words "$(bash -c '. "$1/payload/scripts/lib/opinion.sh" && opinion_prompt "a cause" "a decision" "a place"' _ "$SP_Q" 2>/dev/null)")"
printf '<!-- GENERATED-HEADER -->\n\nq: @@FIRST_PRINCIPLES@@\n' > "$SP_Q/agents-src/templates/context/zz-question.md.tmpl"
SP_QRC="$(cd "$SP_Q" && bash agents-src/render.sh >/dev/null 2>&1; echo $?)"
expect_eq "Q.6 a fixture template's token renders as the constant: render exit 0, the line filled, no token left" \
  "0|1|0" "$SP_QRC|$(/usr/bin/grep -cxF "q: $SP_NEW" "$SP_Q/payload/context/zz-question.md")|$(/usr/bin/grep -c '@@' "$SP_Q/payload/context/zz-question.md")"
sp_plant "$SP_Q" "A second planted question."
expect_eq "Q.7 …and with the constant changed again and no render, the render's check is red" "1" \
  "$(cd "$SP_Q" && bash agents-src/render.sh --check >/dev/null 2>&1; echo $?)"
sp_plant "$SP_Q" ""
expect_eq "Q.8 …and with the constant gone, the render refuses, naming it" "1|1" \
  "$(cd "$SP_Q" && bash agents-src/render.sh >/dev/null 2>"$SANDBOX/q8.err"; echo $?)|$(/usr/bin/grep -c 'declares no FIRST_PRINCIPLES' "$SANDBOX/q8.err")"

section "§REVIEW-START — one page says when a review starts; two point there"
sp_rs() { (cd "$SP_REPO/skills/canonical-sdlc" && /usr/bin/grep -lF "$1" steps/*.md dispatch.md SKILL.md operational-rules.md | tr '\n' ' '); }
expect_eq "RS.1 one page says it, two point there" "steps/6.md |steps/5.md dispatch.md " "$(sp_rs '**When a review starts.**')|$(sp_rs 'when `steps/6.md` says a review starts')"

finish
