#!/bin/bash
# tests/plan-page.test.sh — the plan is the person's: what a version-15 plan may hold, judged where it is written and read through plan-read.sh.
#
#   §SECTIONS  a version-15 plan holding a verification matrix, a state or a handoff section is refused at
#              the write with the heading's line named; a version-15 plan whose only copy of one is inside a
#              fence is admitted.
#   §ROW       a version-15 Tasks table with a status or an agent cell is refused, naming the cell; its nine
#              authored cells alone are admitted.
#   §KEYS      each header key the version-15 header has no place for is refused on a version-15 plan, the
#              refusal naming it.
#   §TASK      a criterion's Task cell at 15 naming a token no Tasks row carries is refused at the write, naming it and
#              what to write; an id, `9`, a dash or no column is admitted; the reader answers the task from the column at
#              15 and from the block's `task:` line at 14.
#   §GATE      the commit gate (hooks/bash-walls.sh) asks the run's facts for the step's evidence: a run at 15 whose
#              log holds what its older homes said is refused for its reviews, and with its reviews still refused,
#              naming each fact its log lacks.
#              At 15 a step's evidence is asked where it is held, owed while missing and not once it stands; a step
#              pending in an advance's judgment moves the gate only in the advance's own session, and is never held.
#              A page at 15 whose landed tasks stand out of order is admitted: the hook judges its copy with the plan's log.
#   §V14       a plan at 14 is a document and never a run: a new one refused at the write, naming 15; one on disk
#              admitted at the write and the commit, open or closed, under any name, an epic too; a plan at 15 with its
#              log lowered to 14 refused at the write and, lowered by hand or its version line lost by a shell edit, at
#              the commit; a page with no version and no step in a log admitted at the commit; a spec at 14 or 15
#              admitted, at 13 refused; an epic at 15 whose log holds its older homes' facts owes only Step 2's approval.
#   §SIZE-KINDS a plan whose rows state `tests-adds:`, `tests-removes:`, `tools-adds:` and `tools-removes:` is admitted at
#              the write, and the plan's facts print a size line a kind, each with its sums and net.
#   §WIDTH     a plan whose build rows wait in a chain is admitted at the write; its facts print the chain, peak and mean.
#   §CHAIN     a task waiting on another it shares a file with carries `· waits-row:` saying what it needs, or the
#              Step-3 put refuses naming the wait (lib/units.sh `units_runnable`); a wait sharing only the census, or a
#              wait by its kind's default alone, is not asked; the facts print the longest chain and the minutes in all.
#   §UNAPPROVED a plan at Step 3 whose kept text is Step 2's: its facts give each row and the chain.
#   §RULE      every budget the plan states carries its rule for an overrun, `overrun-<budget>: <n>` in the header;
#              a plan stating a budget and no rule, or a rule that is no number, is refused at the put naming it;
#              budget_rule and plan_size_net read the text the plan's approval kept, so an edit after it moves neither.
#   §WALK      a plan holding a walk row is admitted at the write and the put; its review waits on the walk; at
#              walk: required with no walk row the put refuses naming the kind; at walk: exempt it passes.
#   §TITLE     a Tasks title is its cell's first sentence.
#   §CAN-RUN   the Step-3 put refuses, every fault at once and each with its fix, a plan whose design holds no criteria or
#              a criterion with no tier or no Fails when, whose review row's questions, records or artifact a start would
#              refuse, or whose Files hold no path.
#   §TEST-NAMES the Step-2 put passes a Test cell naming a section its file holds, a new one by name, or for a human row a
#              person, and its facts count per requirement the criteria an existing test covers; a section the file
#              does not hold, or a cell of a test type naming none, is refused naming the row.
#   §TEST-GROWTH the plan's facts print the tests' net beside the program's; tests growing faster with no
#              `tests-growth-reason:` in the header is refused at the put, and with one it passes.
#   §NO-WHOLE-ROW a plan at regression: yes with no task for a whole run passes; a test row whose cell carries ` · point`
#              is an ordinary test row.
#   §PLAIN-FACTS reader.sh's facts question prints the configuration, the requirements, the design and the plan as
#              `key: value` lines in each document's own words, the document found as the step's approval finds it; the
#              status report's facts are the sheet sitrep prints, read as it is.
#   §FACT-GROUPS the configuration's facts print under six named groups, every setting a plan may hold among them, one
#              not set as not declared, the rigor with the reviewers it means and whether it is the scale's default.
#   §FACTS-REQUIREMENTS each requirement's title is followed by its own sentence.
#   §FACTS-DESIGN the design's facts hold the approach, each risk whole, each decision's sentence and record, how each
#              requirement is tested in words, the branches and the design's files.
#   §FACTS-PLAN the plan's facts hold each task's title, sentence, role and marks apart, each size with its rule, the tests'
#              growth, the room beside the peak width, the work already on the base, and no line of what a task waits on.
#   §EVERY-KIND every kind of test the design names is counted, and the kinds add up to the criteria.
#   §OVERRIDE  a line recording the person's choice of a setting (the whole suite, the rigor, the design interview, a
#              waived design in the spec) is refused at the write with no override event of the same value behind it;
#              session-poker.sh override writes the event and the line, quoting the reply, and says its undo; the
#              configuration facts print each override's who, when and words from the event.
# Each refused plan has an admitted twin differing only in the part under test; a refusal's named line is computed with `grep -n`, never typed.

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"
. "$(dirname "$0")/lib/identity.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
HOOK="${BIONIC_HOOKS_DIR}/canonical-sdlc-governing-skill.sh"
PP_LIB="$BIONIC_SCRIPTS_DIR/payload/scripts/lib"; PLAN_READ="$PP_LIB/plan-read.sh"
[ -r "$HOOK" ] && bash -n "$HOOK" || { echo "plan-page: the write hook is missing or does not parse: $HOOK"; exit 1; }

SID="7c1e5b2a-9d40-4f6e-8a31-2b0c9e4d7f15"
R="$(cd "$(mktemp -d)" && pwd -P)"; HOME_DIR="$(mktemp -d)"
trap 'rm -rf "$R" "$HOME_DIR"' EXIT
# The plan's facts ask the gate for room: a pinned machine and a store of the suite's own.
export BIONIC_GATE_DIR="$HOME_DIR/gate" BIONIC_PROBE_CORES=8 BIONIC_PROBE_USED_PCT=30 BIONIC_PROBE_BUSY_CORES=1.0 BIONIC_PROBE_BUSY_CORES_5M=1.0
git -C "$R" init -q .
PD="$R/.bionic/docs/plans/epic-01-demo" PSD="$R/.bionic/docs/specs/epic-01-demo"; mkdir -p "$PD" "$R/.bionic/tmp"
PP_ENG="$R/.bionic/tmp/engaged-$SID.state"; : > "$PP_ENG"
pp_bind() { printf 'plan=%s\n' "$1" > "$PP_ENG"; }
# asked <plan> <name>: the ask of <name>, at 10:00.
asked() { bash -c '. "$1/owed.sh" && OWED_ROOT="$2" OWED_PLAN="$3" BIONIC_NOW_EPOCH=1767261600 owed_open --answers approved "approve:$4" t q' _ "$PP_LIB" "$R" "$1" "$2" >/dev/null 2>&1; }

# page <version> [extra header line]... -> a plan's text: the whole header, a Goal, the body on stdin.
page() {
  local v="$1" l; shift
  printf -- '---\ngoverning-skill: canonical-sdlc\nsdlc-step: 4\nepic: epic-01-demo\nwave: wave-01-x\n'
  printf 'canonical_sdlc_version: %s\nintent: build\nrigor: double\nscale: wave\n' "$v"
  printf 'surface_type: cli-plugin\nlanguage: bash\n'
  printf 'has_ui: false\nmulti_agent: true\ndeploy_target: n/a\nmodel_plan: orchestrator=a; implementor=b\n'
  for l in "$@"; do printf '%s\n' "$l"; done
  printf -- '---\n\n## Goal\n\nA plan written by a person.\n\n'
  cat
}
# put_page [extra header line]... -> a plan the Step-3 put passes: page 15 with a forecast and one sound criterion.
TD='## Test design

| Requirement | Approach | Criterion | Test type | Test | Fails when |
|---|---|---|---|---|---|
| REQ-1 | a run | AC-1.1 | hermetic | `tests/a.test.sh` | the run is wrong |'
put_page() { { cat; printf '\n%s\n' "$TD"; } | page 15 'fix-forecast: 1' "$@"; }
# pp_checked <plan>: a fresh model's pass of the design as it stands, through the functions the put asks by.
pp_checked() {
  ( cd "${PP_IN:-$R}" && HOME="$HOME_DIR" CLAUDE_CODE_SESSION_ID= bash -c '. "$1/run.sh" && . "$1/plan.sh" && . "$1/plan-read.sh" || exit 1
    pass() { printf "pass\t\t0\tstand-in\n"; }
    plan_design_check "$2" "$(plan_step_document "$2" 2)"; opinion_held "$2" "$DESIGN_SUM" "" pass "${DESIGN_ASK[@]}"' _ "$PP_LIB" "$1" ) >/dev/null 2>&1
}
# pp_step <step> <plan> -> each fault the step's put refuses on as `REFUSED — <fault>`, rc 1; else its facts, rc 0. Run in
# PP_IN, else the project.
pp_step() {
  plan_fixture_reuse "$2"
  [ "$1" != 2 ] || pp_checked "$2"
  local f; f="$(cd "${PP_IN:-$R}" && HOME="$HOME_DIR" CLAUDE_CODE_SESSION_ID= bash -c '. "$1/run.sh" && . "$1/plan.sh" && . "$1/plan-read.sh" && plan_step_faults "$2" "$3"' _ "$PP_LIB" "$@" 2>&1)"
  [ -z "$f" ] || { printf '%s\n' "$f" | sed 's/^/REFUSED — /'; return 1; }
  cd "${PP_IN:-$R}" && HOME="$HOME_DIR" CLAUDE_CODE_SESSION_ID= bash "${PP_LIB%/lib}/reader.sh" "$2" facts "step$1" 2>&1
}

# write_to <path> <text> -> HOOK_EXIT, and HOOK_SAID: the refusal with its detail (BIONIC_WALL_VERBOSE=1).
write_plan() { write_to "$PD/wave-01-x.plan.md" "$1"; }
write_to() {
  local in
  in="$(jq -n --arg p "$1" --arg c "$2" --arg s "$SID" \
    '{session_id: $s, hook_event_name: "PreToolUse", tool_name: "Write", tool_input: {file_path: $p, content: $c}}')"
  HOOK_SAID="$(HOME="$HOME_DIR" CLAUDE_CODE_SESSION_ID="$SID" BIONIC_WALL_VERBOSE=1 bash "$HOOK" <<< "$in" 2>&1 >/dev/null)"
  HOOK_EXIT=$?
}

NINE='| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
| T1 | 4 | build | the first | — | 30 | REQ-1 | a.sh | record/T1.md |'
MACHINE='## Verification Matrix

| AC | tier | status |
|---|---|---|
| AC-1 | T1 | pending |

## SDLC State

current: 4

## Handoff

The next session reads this.'

section "SECTIONS"
write_plan "$(printf '## Tasks\n\n%s\n' "${NINE/the first/The first. It builds.}" | page 15)"
expect_status "a version-15 plan of the person's parts alone is admitted" 0 "$HOOK_EXIT"
for h in "Verification Matrix" "SDLC State" "Handoff"; do
  body="$(printf '## Tasks\n\n%s\n\n%s\n' "$NINE" "$MACHINE")"
  text="$(printf '%s\n' "$body" | page 15)"
  n="$(printf '%s\n' "$text" | grep -n "^## $h\$" | cut -d: -f1)"
  expect_nonempty "the fixture holds ## $h" "$n"
  write_plan "$text"
  expect_status "a version-15 plan holding ## $h is refused" 2 "$HOOK_EXIT"
  expect_contains "the refusal names ## $h at its line" "line $n: ## $h" "$HOOK_SAID"
done
write_plan "$(printf '## Tasks\n\n%s\n\nAn example:\n\n```\n## Handoff\n```\n' "$NINE" | page 15)"
expect_status "a fenced ## Handoff is prose, and admitted" 0 "$HOOK_EXIT"
FP="$PD/wave-01-x.plan.md"; printf '## Tasks\n\n%s\n\n### T1 — a fenced comment\n\nRuling one.\n\n```bash\n# run it like this\n## run\n```\n\nRuling two: never commit.\n' "$NINE" | page 15 > "$FP"
expect_contains "a section holding a fenced # line is read whole" "Ruling two: never commit." "$(bash -c '. "$1" && plan_read_section "$2" T1' _ "$PLAN_READ" "$FP")"
bash -c '. "$1" && plan_read_section "$2" run' _ "$PLAN_READ" "$FP" >/dev/null; expect_status "a heading inside a fence starts no section" 1 "$?"
pp_bind "$FP"; ( cd "$R" && HOME="$HOME_DIR" CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/session-poker.sh" brief T1 w01-T1 ) >/dev/null 2>&1
expect_contains "a brief rendered from that section carries the ruling after the fence" "Ruling two: never commit." "$(cat "$R/.bionic/docs/record/wave-01-x/briefs/w01-T1.md" 2>/dev/null)"

section "ROW"
for c in status agent; do
  table="$(printf '%s\n' "$NINE" | awk -v c="$c" 'NR == 1 { sub(/ artifact \|$/, " artifact | " c " |") } NR == 2 { $0 = $0 "---|" } NR == 3 { $0 = $0 " x |" } { print }')"
  text="$(printf '## Tasks\n\n%s\n' "$table" | page 15)"
  n="$(printf '%s\n' "$text" | grep -n '^| id |' | cut -d: -f1)"
  expect_contains "the fixture's header names the cell $c" "| $c |" "$table"
  write_plan "$text"
  expect_status "a version-15 row with the cell $c is refused" 2 "$HOOK_EXIT"
  expect_contains "the refusal names the $c cell at the header's line" "line $n: the Tasks table holds the cell $c" "$HOOK_SAID"
done

section "KEYS"
gone="$(bash -c '. "$1" && printf "%s" "$PLAN_READ_GONE_KEYS"' _ "$PLAN_READ")"
expect_nonempty "the parser lists the keys a version-15 header has no place for" "$gone"
for k in $gone; do
  write_plan "$(printf '## Tasks\n\n%s\n' "${NINE/the first/The first. It builds.}" | page 15 "$k: 2026-11-10")"
  expect_status "a version-15 header with $k: is refused" 2 "$HOOK_EXIT"
  expect_contains "the refusal names $k" "header key $k:" "$HOOK_SAID"
done

# A run with a log is read from the log alone: the plan holds no proved: line, the log holds the run's step and readings.
section "TASK"
# evp <cell|-> -> the Tasks table, then an Eval design whose one criterion names <cell> in its Task column; `-` writes no column.
evp() {
  local h='| Requirement | Approach | Criterion | Test type | Test | Fails when |' s='|---|---|---|---|---|---|' r='| REQ-1 | a suite | AC-1 | hermetic | `a.test.sh` | a is red |'
  [ "$1" = - ] || { h="$h Task |"; s="${s}---|"; r="$r $1 |"; }
  printf '## Tasks\n\n%s\n\n## Test design\n\n%s\n%s\n%s\n' "$NINE" "$h" "$s" "$r"
}
for v in T1 9 — '' -; do write_plan "$(evp "$v" | page 15)"; expect_status "a criterion whose Task is '$v' (- for no column) is admitted" 0 "$HOOK_EXIT"; done
for v in "T99|T99" "T1, 9|9" "T1, T99|T99"; do write_plan "$(evp "${v%|*}" | page 15)"
  expect_status "a criterion whose Task is '${v%|*}' is refused" 2 "$HOOK_EXIT"
  expect_contains "…naming the token no row of the table carries, and what to write" "AC-1: task ${v#*|} names no row in the Tasks table; write a task id the table holds, several joined by commas, or 9 alone for the close" "$HOOK_SAID"
done
ask_task() { bash -c '. "$1" && plan_read_criterion_task "$2"' _ "$PLAN_READ" "$FP"; }
evp T1 | page 15 > "$FP"; expect_eq "at 15 the reader answers a criterion's task from its column" "AC-1	T1" "$(ask_task)"
evp — | page 15 > "$FP"; expect_eq "…and a dash names none" "" "$(ask_task)"

section "GATE"
git -C "$R" -c core.hooksPath=/dev/null commit -q --allow-empty -m base
H="$(git -C "$R" rev-parse HEAD)"; GL="$(run_log "$PD/wave-01-x.plan.md")"
mkdir -p "${GL%/*}"; printf 'proof\n' > "$R/.bionic/docs/record/generic-evidence.md"
gate_as() {  # <session> <a pending step, or nothing> [the tree it commits in] [the command] -> GATE_EXIT, and GATE_SAID: the gate's words on a commit from the repository
  local in
  seal_fixture "$(sed -n 's/^plan=//p' "$R/.bionic/tmp/engaged-$1.state" 2>/dev/null)"
  in="$(jq -n --arg s "$1" --arg c "${3:-$R}" --arg k "${4:-git commit -m x}" '{session_id: $s, cwd: $c, hook_event_name: "PreToolUse", tool_name: "Bash", tool_input: {command: $k}}')"
  GATE_SAID="$(cd "${3:-$R}" && HOME="$HOME_DIR" CLAUDE_PROJECT_DIR= CLAUDE_CODE_SESSION_ID="$1" BIONIC_DRY_STEP="$2" BIONIC_WALL_VERBOSE=1 bash "$BIONIC_HOOKS_DIR/bash-walls.sh" <<< "$in" 2>&1 >/dev/null)"
  GATE_EXIT=$?
}
gate() { gate_as "$SID" ""; }
for q in evidence adversarial structure; do
  printf 'run/v1|ev=proof|evidence=record/%s.md|head=%s|kind=review|question=%s|reader=r|result=pass|scope=piece|at=2026-11-01T00:00:02Z\n' "$q" "$H" "$q" >> "$GL"
done

P2="$PD/wave-02-y.plan.md"; L2="$(run_log "$P2")"; mkdir -p "$R/.bionic/docs/specs" "${L2%/*}"; : > "$R/.bionic/docs/specs/r.md"
{ printf -- '---\ngoverning-skill: canonical-sdlc\ncanonical_sdlc_version: 15\nintent: build\nrigor: double\nscale: wave\nmulti_agent: true\ndeploy_target: none\nhas_ui: false\nwalk: exempt\n---\n\n## Tasks\n\n'
  printf '| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n| T1 | 4 | build | One. | — | 30 | REQ-1 | a.sh | — |\n\n'
  printf '## Test design\n\n| Requirement | Approach | Criterion | Test type | Test | Fails when |\n|---|---|---|---|---|---|\n| REQ-1 | x | AC-1 | unit | e | a planted defect |\n\n'
} > "$P2"; pp_bind "$P2"
printf 'run/v1|ev=%s|at=2026-11-01T00:00:00Z\n' 'step|n=1' 'step|n=5' 'step|n=6' 'approval|key=step3|by=f|said=approved' 'proof|ac=AC-1|evidence=record/generic-evidence.md' > "$L2"
gate; expect_eq "at 15 with no review event, refused for the reviews" "2 bionic: commit refused — a review question is unanswered (record or waive each review)" "$GATE_EXIT ${GATE_SAID%%$'\n'*}"
expect_contains "…naming the unanswered one" "evidence: no review, and no waiver" "$GATE_SAID"
grep -h 'kind=review' "$GL" >> "$L2"; gate
expect_status "at 15 with each review, still refused: the step's other facts are not in the log" 2 "$GATE_EXIT"
owed() { printf '%s\n' "$GATE_SAID" | /usr/bin/grep -o "owed at 15: $1" | head -1; }
expect_eq "…and owes Step 1's requirements, which a header naming no epic and wave cannot find" "owed at 15: Step 1's requirements" "$(owed "Step 1's requirements")"
expect_absent "…and asks a row's landing and launch of the reader, never naming each row's line as unread" "could not be read at 15: each row's" "$GATE_SAID"
cp "$P2" "$P2.keep"; awk '{ print } /^\| T1 \|/ { t = $0; print; sub(/^\| T1 \|/, "| T2 |", t); sub(/\| build \|/, "| bogus |", t); print t }' "$P2.keep" > "$P2"; gate
expect_eq "at 15 a second row of one id and a row of an unknown kind are refused at the commit, each named" "2|T1: duplicate id|T2: kind bogus" "$GATE_EXIT|$(printf '%s\n' "$GATE_SAID" | /usr/bin/grep -o 'T1: duplicate id\|T2: kind bogus' | paste -sd'|' -)"
awk '{ print } /^\| T1 \|/ { sub(/^\| T1 \|/, "| T2 |"); print }' "$P2.keep" > "$P2"; printf 'run/v1|ev=dispatch|row=T2|name=w-T2|brief=b|at=2026-11-01T00:00:02Z\n' >> "$L2"; gate
expect_eq "a row the log holds dispatched under a name stands at 15 on its dispatch: the gate names neither it nor an evidence line, and owes the requirements still" "|owed at 15: Step 1's requirements" "$(printf '%s\n' "$GATE_SAID" | /usr/bin/grep -oE '(^|[^A-Za-z0-9/])T2([^A-Za-z0-9/]|$)|evidence line' | head -1)|$(owed "Step 1's requirements")"
cp "$P2.keep" "$P2"; for f in "each criterion's fails-when:" "the matrix:"; do expect_absent "…and no longer names $f" "could not be read at 15: $f" "$GATE_SAID"; done
unruled() { ( . "$PP_LIB/run.sh"; . "$PP_LIB/units.sh"; . "$PP_LIB/proof.sh"
  . "$PP_LIB/walls.sh"; matrix_unruled "$P2" 8 "$@" | tr '\n' ' ' ); }
expect_eq "at 15 the merge advance asks the evidence review at the head of a criterion: none read, AC-1 owes its ruling; read, none" "AC-1 |" "$(unruled)|$(unruled "$H")"
printf 'run/v1|ev=step|n=5|at=2026-11-01T00:00:03Z\n' >> "$L2"; gate
expect_eq "at Step 5 with no regression proof in the log the regression is owed" "owed at 15: Step 5's regression" "$(owed "Step 5's regression")"
printf 'run/v1|ev=step|n=6|at=2026-11-01T00:00:04Z\nrun/v1|ev=admitted|id=d1|row=T1|suite=a.test.sh|token=ext:gone|at=2026-11-01T00:00:05Z\n' >> "$L2"; gate
expect_contains "at 15 a declared red the log holds, no proof after it, is owed" "a.test.sh: landed red until ext:gone" "$GATE_SAID"
printf 'run/v1|ev=proof|kind=regression|head=%s|evidence=record/floor.log|at=2026-11-01T00:00:06Z\n' "$H" >> "$L2"; gate
expect_eq "…a regression proof after it in the log clears it: still refused for the facts the log lacks, it names no proof" "2|" "$GATE_EXIT|$(printf '%s\n' "$GATE_SAID" | /usr/bin/grep -o 'landed red until\|could not be read at 15\|the proofs that clear' | LC_ALL=C sort -u | paste -sd'|' -)"
printf 'run/v1|ev=admitted|id=d2|row=T1|suite=b.test.sh|token=approval:ship|at=2026-11-01T00:00:06Z\n' >> "$L2"; gate; AS="$GATE_SAID"; printf 'run/v1|ev=%s|at=2026-11-01T00:00:0%sZ\n' 'approval|key=ship|by=f' 7 "proof|kind=regression|head=$H|evidence=record/floor-2.log" 8 >> "$L2"; gate
expect_eq "…one held until an approval is owed while the log holds none, and cleared by the approval and a proof after it" "1|0" "$(grep -c 'b.test.sh: landed red until approval:ship' <<< "$AS")|$(grep -c 'b.test.sh: landed red' <<< "$GATE_SAID")"

hdr() { awk -v l="$1" '{ print } /^walk: exempt$/ { print l }' "$P2" > "$P2.t" && mv "$P2.t" "$P2"; }   # <a header line> -> the plan's header gains it
hdr 'epic: epic-01-demo'; hdr 'wave: wave-02-y'; hdr 'environments: mac'; mkdir -p "$PSD"
plan_fixture_requirements "$PSD/wave-02-y.requirements.md"; printf 'run/v1|ev=step|n=5|at=2026-11-01T00:00:07Z\n' >> "$L2"; gate
expect_eq "at 5: the regression and the requirements found by the header stand; the environments a walk covered are owed" "||owed at 15: Step 5's environments covered" "$(owed "Step 5's regression")|$(owed "Step 1's requirements")|$(owed "Step 5's environments covered")"
printf 'run/v1|ev=proof|kind=walk|head=%s|evidence=record/generic-evidence.md|environments=mac|at=2026-11-01T00:00:08Z\n' "$H" >> "$L2"; gate
expect_eq "…and stand once the walk's proof names them" "" "$(owed "Step 5's environments covered")"
for c in "2|approval|step1|Step 1's approval" "7|header|adrs: none — no decision this run|Step 7's document" "9|step|delivered=v1|Step 9's delivery"; do
  IFS='|' read -r n k v w <<< "$c"; ev="run/v1|ev=step|n=$n"; [ "$n" != 9 ] || ev="$ev|delivered=no"; printf '%s|at=2026-11-01T00:00:09Z\n' "$ev" >> "$L2"; gate; B="$GATE_EXIT"
  expect_eq "at $n the log lacking it, $w is owed" "owed at 15: $w" "$(owed "$w")"
  case "$k" in approval) asked "$P2" step1; ( cd "$R" && HOME="$HOME_DIR" CLAUDE_CONFIG_DIR="$HOME_DIR/.claude" CLAUDE_CODE_SESSION_ID="$SID" BIONIC_NOW_EPOCH=1793491210 bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$BIONIC_HOOKS_DIR/session-poker.sh" approve "$v" >/dev/null 2>&1 ) ;;
    header) hdr "$v" ;; step) printf 'run/v1|ev=step|n=%s|%s|at=2026-11-01T00:00:10Z\n' "$n" "$v" >> "$L2" ;; esac; gate
  [ "$k" != approval ] || expect_eq "at 2 a commit with no approval of step 1 is refused, and admitted once the approve command gives it" "2|0" "$B|$GATE_EXIT"
  expect_eq "…and not owed once it stands" "" "$(owed "$w")"; done
printf 'run/v1|ev=step|n=8|at=2026-11-01T00:00:11Z\n' >> "$L2"; gate
expect_eq "at 8 with no integrate row no merge is owed, and the close's cleanup is" "|owed at 15: Step 8's cleanup" "$(owed "Step 8's merge")|$(owed "Step 8's cleanup")"
awk '{ print } /^\| T1 \| 4 \| build /{ print "| T2 | 8 | integrate | Merge. | T1 | 10 | REQ-1 | — | — |" }' "$P2" > "$P2.t" && mv "$P2.t" "$P2"; gate
expect_eq "…with one, its landing is owed" "owed at 15: Step 8's merge" "$(owed "Step 8's merge")"
cp "$P2" "$P2.w"; printf '\n## Wake Note\n\nParked: the person holds the merge.\n' >> "$P2"; gate; mv "$P2.w" "$P2"
expect_eq "…and not while the run is parked" "" "$(owed "Step 8's merge")"
printf 'run/v1|ev=step|n=8|cleanup=n/a: kept|at=2026-11-01T00:00:12Z\n' >> "$L2"; gate
expect_eq "…and the cleanup not once the close gives it to the step" "owed at 15: Step 8's merge|" "$(owed "Step 8's merge")|$(owed "Step 8's cleanup")"
printf 'run/v1|ev=cancel|of=approval|key=step1|at=2026-11-01T00:00:13Z\n' >> "$L2"
for d in planverb-4242 closeout-preflight-4243; do printf 'plan=%s\n' "$P2" > "$R/.bionic/tmp/engaged-$d.state"; gate_as "$d" 2
  expect_eq "a dry judgment's own session ($d) is judged at the step pending" "owed at 15: Step 1's approval" "$(owed "Step 1's approval")"; done
gate_as "$SID" 2
expect_eq "a real session's commit with the same variable set is judged at the step its log holds, nothing held of the pending one" "owed at 15: Step 8's merge|" "$(owed "Step 8's merge")|$(owed "Step 1's approval")"
# The close's own judgment folds the facts its acts will write on the channel the pending step rides; nothing else may ride there.
printf 'run/v1|ev=tree|row=T1|path=.worktrees/t1|at=2026-11-01T00:00:14Z\n' >> "$L2"; mkdir -p "$R/.worktrees/t1"
contains() { case "$1" in *"$2"*) printf yes ;; *) printf no ;; esac; }
CF="8|cleanup=done|tmp-wiped=0 entries|tasks-completed=T1"$'\n'"published|row=T2|commit=$H|kind=close|by=close-out|why=merged"$'\n'"tree|row=T1|path="
hdr "working-branch: $(git -C "$R" symbolic-ref --short HEAD)"; L2_SUM="$(cksum < "$L2")"; gate_as closeout-preflight-4243 "$CF"
expect_eq "the close's own session, every other fact standing and its own pending, is admitted at 15: no merge, tree or cleanup owed, no row a 15 lacks" "0|||" "$GATE_EXIT|$(owed "Step 8's merge")|$(owed "Step 8's trees")|$(owed "Step 8's cleanup")"
RQ="$PSD/wave-02-y.requirements.md"; mv "$RQ" "$RQ.t"; gate_as closeout-preflight-4243 "$CF"; mv "$RQ.t" "$RQ"
expect_eq "…the log's other asks still made: a requirements record gone is owed beside the close's facts" "2|owed at 15: Step 1's requirements" "$GATE_EXIT|$(owed "Step 1's requirements")"
gate_as "$SID" "$CF"
expect_eq "a real session with the same facts set is judged on the log, nothing held of them" "owed at 15: Step 8's merge|owed at 15: Step 8's trees" "$(owed "Step 8's merge")|$(owed "Step 8's trees")"
expect_eq "nothing pending is appended: the log is as it was" "$L2_SUM" "$(cksum < "$L2")"
for v in "8|delivered=x" "8"$'\n'"approval|key=step3|by=f|said=yes" "8"$'\n'"proof|kind=regression|head=$H|evidence=x" "8"$'\n'"waiver|question=evidence" "8"$'\n'"finding|ref=r.md#1" "8"$'\n'"published|row=T2|commit=$H|kind=hand|by=f" "8"$'\n'"tree|row=T1|path=.worktrees/t9"; do
  gate_as closeout-preflight-4243 "$v"
  expect_eq "a pending line the close does not write is refused by the fold: ${v//$'\n'/ / }" "2|yes" "$GATE_EXIT|$(contains "$GATE_SAID" "the facts pending in closeout-preflight-4243 are refused")"
done
mkdir -p "$R/payload/.claude-plugin" "$R/agents"; printf '{"name": "bionic"}\n' > "$R/payload/.claude-plugin/plugin.json"; printf 'a\n' > "$R/agents/a.md"; git -C "$R" add payload agents; git -C "$R" -c core.hooksPath=/dev/null commit -q -m set; printf 'ab\n' > "$R/agents/a.md"; git -C "$R" add agents/a.md
nz() { gate; for w in 'no approval of doctrine-growth' 'no .## Tasks. row owns'; do printf '%s\n' "$GATE_SAID" | /usr/bin/grep -q "Not admitted: .*$w" && printf 'y' || printf 'n'; done; }
pp_bind "$P2"; A="$(nz)"; printf 'run/v1|ev=approval|key=doctrine-growth|by=f|said=yes|at=2026-11-01T00:00:14Z\n' >> "$L2"
expect_eq "growth of the loaded set names the approval while the run holds none, and not once it does; no task owns the tree" "yy|ny" "$A|$(nz)"
gate; SEP="$(grep 'loaded set grows' <<< "$GATE_SAID")"; git -C "$R" reset -q agents/a.md; : > "$R/x.txt"
for c in 'git add agents/a.md && git commit -m x|1' 'git stage -A; git commit -m x|1' 'git commit -a -m x|1' 'git commit -qam x|1' 'git commit agents/a.md -m x|1' 'git commit -m x|0' 'git commit -ma|0' 'git add x.txt && git commit x.txt -m x|0' 'git commit -m x && git add agents/a.md|0'; do
  gate_as "$SID" "" "$R" "${c%|*}"; expect_eq "growth by \`${c%|*}\`: the separate add's refusal, $([ "${c#*|}" = 1 ] || printf 'not ')said" "${SEP:+${c#*|}}" "$(grep -cxF "$SEP" <<< "$GATE_SAID")"; done
git -C "$R" add agents/a.md; rm -f "$R/x.txt"
NW="$(printf '%s\n' "$NINE" '| T2 | 4 | build | the second | T1, approval:D7 | 30 | REQ-1 | b.sh | — |')"; write_plan "$(printf '## Tasks\n\n%s\n' "$NW" | page 15)"; A="$HOOK_EXIT"; write_plan "$(printf '## Tasks\n\n%s\n' "${NW/approval:D7/aproval:D7}" | page 15)"
expect_eq "a page at 15 whose task waits on approval:D7 is admitted; one misspelling it is refused, naming it" "0|2|1" "$A|$HOOK_EXIT|$(grep -c 'T2: dep aproval:D7 names no row' <<< "$HOOK_SAID")"
pp_bind "$P2"; T3W="$R/.worktrees/50-T3"; git -C "$R" worktree add -q "$T3W" -b wt/t3 2>/dev/null; printf 'ab\n' > "$T3W/agents/a.md"; git -C "$T3W" add agents/a.md
awk '{ print } /^\| T1 \| 4 \| build /{ print "| T3 | 4 | build | Grow. | — | 10 | REQ-1 | agents/a.md | — |" }' "$P2" > "$P2.t" && mv "$P2.t" "$P2"; printf 'run/v1|ev=tree|row=T3|path=.worktrees/50-T3|branch=wt/t3|base=%s|at=2026-11-01T00:00:15Z\n' "$H" >> "$L2"; seal_fixture "$P2" "$L2"
ap() { ( cd "$R" && HOME="$HOME_DIR" CLAUDE_CONFIG_DIR="$HOME_DIR/.claude" CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$BIONIC_HOOKS_DIR/session-poker.sh" approve "$1" >/dev/null 2>&1 ); printf '%s' "$?"; }; grows() { gate_as "$SID" "" "$T3W"; printf '%s|%s' "$GATE_EXIT$(grep -c 'loaded set grows' <<< "$GATE_SAID")" "$(grep -o 'Not admitted: row T3 does not wait on approval:doctrine-growth\|edit the deps cell of T3 in the plan to: [^ ]*' <<< "$GATE_SAID" | paste -sd'|' -)"; }
hdr "base-sha: $H"; B="$(ap launch)|$(grows)"; sed -i '' 's/| Grow. | — |/| Grow. | approval:doctrine-growth, approval:launch |/' "$P2"
expect_eq "with the approval standing, growth from T3's tree is refused (exit 2) while T3 names no wait on it, saying what to write, and admitted (exit 0) once it does" "1|21|Not admitted: row T3 does not wait on approval:doctrine-growth|edit the deps cell of T3 in the plan to: approval:doctrine-growth|00|" "$B|$(grows)"
A="$(ap launch)"; asked "$P2" launch
expect_eq "approve refuses launch while no task waits on it, and while T3 does with no ask of it open, takes it once its ask is, and refuses a name none waits on" "1|1|0|1" "${B%%|*}|$A|$(ap launch)|$(ap nobody)"
cp "$L2" "$L2.k"; printf 'run/v1|ev=tree|row=T1|path=.worktrees/50-T3/|branch=wt/t3|base=%s|at=2026-11-01T00:00:16Z\n' "$H" >> "$L2"; gate_as "$SID" "" "$T3W"; mv "$L2.k" "$L2"
expect_eq "a tree two rows' latest tree events name is judged at current, naming the rows" "evidence-gate: worktree 50-T3 is named by more than one ## Tasks row (T3, T1)" \
  "$(grep -o 'evidence-gate: worktree [^ ]* is named by more than one ## Tasks row ([^)]*)' <<< "$GATE_SAID")"
OL="$GL"; mkdir -p "${OL%/*}"; [ ! -f "$OL" ] || mv "$OL" "$OL.kept"
for t in T1 T5 T6 T7; do printf 'run/v1|ev=published|row=%s|commit=%s|kind=queue|by=-|why=-|at=2026-11-01T00:00:0%sZ\n' "$t" "$(printf 'a%.0s' {1..40})" "${t#T}"; done > "$OL"
OT='| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
| T1 | 4 | build | the build | — | 30 | REQ-1 | a.sh | — |
| T5 | 5 | test | the regression | — | 30 | REQ-1 | r/T5.md | — |
| T6 | 6 | review | the review | — | 30 | REQ-1 | r/T6.md | — |
| T7 | 7 | doc | the release | — | 30 | REQ-1 | CHANGELOG.md | — |
| T8 | 7 | build | the fix | — | 30 | REQ-1 | b.sh | — |
| T9 | 7 | review | the fix read | T8 | 30 | REQ-1 | r/T9.md | — |'
printf '## Tasks\n\n%s\n' "$OT" | page 15 > "$R/ot-copy"
expect_contains "a copy of that page judged with no plan it is of reads every task open, and its order refused" "T7: the release row comes ahead of the review row T9" \
  "$(bash -c '. "$1/units.sh" 2>/dev/null; units_validate "$2"' _ "${PLAN_READ%/*}" "$R/ot-copy")"
write_plan "$(cat "$R/ot-copy")"
expect_status "…the hook names the plan it writes, so the landed tasks are read from its log and the page is admitted" 0 "$HOOK_EXIT"
rm -f "$OL"; [ ! -f "$OL.kept" ] || mv "$OL.kept" "$OL"

section "V14"
P3="$PD/wave-03-z.plan.md"; SP="$PSD/wave-03-z.spec.md"; mkdir -p "${SP%/*}"
OPEN14="$(printf '%s\n' "$MACHINE" | page 14)"; SHUT14="${OPEN14/current: 4/current: 9
- Step 9: delivered: v1 tagged}"
expect_contains "the closed twin differs in its state alone" "delivered: v1 tagged" "$SHUT14"
printf '%s\n' "$OPEN14" > "$P3"; write_to "$P3" "$OPEN14"
expect_status "a plan at 14 on disk whose run reads open is admitted at the write" 0 "$HOOK_EXIT"
printf '%s\n' "$SHUT14" > "$P3"; write_to "$P3" "$SHUT14"
expect_status "…and so is a closed one" 0 "$HOOK_EXIT"
rm -f "$P3"; write_to "$P3" "$OPEN14"
expect_eq "a new plan at 14 is still refused at the write, naming version 15" "2|1|1" \
  "$HOOK_EXIT|$(grep -c 'a new plan is written at 15' <<< "$HOOK_SAID")|$(grep -c "set 'canonical_sdlc_version: 15'" <<< "$HOOK_SAID")"
for v in 14 15 13; do write_to "$SP" "$(printf '## Design\n\nOne design.\n' | page "$v")"; eval "SPEC$v=\$HOOK_EXIT"; done
expect_eq "a spec at 14 and a spec at 15 are admitted, and one at 13 refused naming the two it may say" "0|0|2|1" "$SPEC14|$SPEC15|$SPEC13|$(grep -c "'14' or '15'" <<< "$HOOK_SAID")"
pp_bind "$P3"; printf '%s\n' "$OPEN14" > "$P3"; gate
expect_status "a plan at 14 on disk whose run reads open is admitted at the commit" 0 "$GATE_EXIT"
printf '%s\n' "$SHUT14" > "$P3"; gate; S="$GATE_EXIT"; printf '%s\n' "${OPEN14/version: 14/version: 13}" > "$P3"; gate
expect_eq "…and so is a closed one, while the same plan at 13 is refused, naming 15" "0|2|1" "$S|$GATE_EXIT|$(grep -c "set 'canonical_sdlc_version: 15'" <<< "$GATE_SAID")"
for P4 in "$PD/wave-04-w.md" "$R/.bionic/docs/incidents/inc-04/incident.md"; do
  mkdir -p "${P4%/*}"; pp_bind "$P4"; printf '%s\n' "$OPEN14" > "$P4"; gate
  expect_status "an open plan at 14 under ${P4#"$R"/} is admitted at the commit" 0 "$GATE_EXIT"
  rm -f "$P4"
done
# A page at 15 under a name not ending .plan.md is found by no walk and joined to no record: it is refused, naming it.
for P5 in "$PD/wave-05-v.md" "$R/.bionic/docs/incidents/inc-05/incident.md"; do
  case "$P5" in */incidents/*) W5="${P5%/*}/inc-05.plan.md" ;; *) W5="${P5%.md}.plan.md" ;; esac
  mkdir -p "${P5%/*}"; cp "$P2" "$P5"; pp_bind "$P5"; gate
  expect_eq "a page at 15 bound under ${P5#"$R"/} is refused at the commit, naming it for its directory" "2|1" \
    "$GATE_EXIT|$(grep -c "mv $P5 $W5\$" <<< "$GATE_SAID")"
  rm -f "$P5"
done
# The one header, quoted and spaced, goes to both gates, each naming the version it read; a shell edit meets no write hook, so the commit refuses it.
LOW="$(sed 's/^canonical_sdlc_version: 15$/canonical_sdlc_version:  "14"/' "$P2")"
expect_contains "the lowered twin of the plan at 15 differs in its version line" 'canonical_sdlc_version:  "14"' "$LOW"
write_to "$P2" "$LOW"
expect_eq "a write lowering a plan at 15 with its log to 14 is refused, naming the line read and 15" "2|1|1" \
  "$HOOK_EXIT|$(grep -c 'this write declares canonical_sdlc_version: 14' <<< "$HOOK_SAID")|$(grep -c "^Fix: leave 'canonical_sdlc_version: 15'" <<< "$HOOK_SAID")"
cp "$P2" "$P2.w"; printf '%s\n' "$LOW" > "$P2"; pp_bind "$P2"; gate; mv "$P2.w" "$P2"
expect_eq "…and lowered by hand, its commit is refused, naming the plan, the line read and 15" "2|1|1|1" \
  "$GATE_EXIT|$(grep -c "^Plan: $P2\$" <<< "$GATE_SAID")|$(grep -c 'this plan declares canonical_sdlc_version: 14' <<< "$GATE_SAID")|$(grep -c "^Fix: put the line back to 'canonical_sdlc_version: 15'" <<< "$GATE_SAID")"
EDITS=('/^canonical_sdlc_version: 15$/d' 's/^canonical_sdlc_version: 15$/# &/' 's/^canonical_sdlc_version:/canonical-sdlc-version:/' '1s/^---$/\
---/'); FOUND=('declares no canonical_sdlc_version' 'declares no canonical_sdlc_version' 'declares no canonical_sdlc_version' 'has no header on its first line')
for i in 0 1 2 3; do
  cp "$P2" "$P2.w"; sed -i '' "${EDITS[$i]}" "$P2"; gate; mv "$P2.w" "$P2"
  expect_eq "…and so is its commit after the shell edit ${EDITS[$i]%%$'\n'*}, naming the plan, what it found and 15" "2|1|1|1" \
    "$GATE_EXIT|$(grep -c "^Plan: $P2\$" <<< "$GATE_SAID")|$(grep -c "this plan ${FOUND[$i]}" <<< "$GATE_SAID")|$(grep -c "^Fix: put the line back to 'canonical_sdlc_version: 15'" <<< "$GATE_SAID")"
done
NR6="$PD/wave-06-u.plan.md"; sed '/^canonical_sdlc_version: 15$/d' "$P2" > "$NR6"
for P6 in "$SP" "$PD/notes.md" "$NR6"; do
  [ "$P6" = "$NR6" ] || printf '# A page\n\nNo header.\n' > "$P6"; pp_bind "$P6"; gate
  expect_eq "a page with no version and no step in a log, ${P6#"$R"/}, is admitted at the commit" "0|1" "$GATE_EXIT|$(grep -c "bound plan closed — $P6;" <<< "$GATE_SAID")"
done
rm -f "$NR6" "$PD/notes.md"

git -C "$R" reset -q; EP="$PD/epic.plan.md"; EL="$(run_log "$EP")"; mkdir -p "${EL%/*}"; plan_fixture_spec "$PSD/epic.spec.md"
epic() { page "$1" | sed -e '/^wave: /d' -e 's/^scale: wave/scale: epic/'; }
EP14="$(printf '## Waves — shipped\n\n## SDLC State\n\ncurrent: 3\n\n- Step 0: configured at 2026-11-01T00:00:00Z via f "go"\n- Step 2: spec: specs/epic-01-demo/epic.spec.md\n- Step 3: plan: this file; approved-by: f 2026-11-01 "ok"\n\n## Verification Matrix\n\n| AC | tier | status | evidence | auditor |\n|---|---|---|---|---|\n| E-1 | T1 | discharged | see E-1 | self |\n' | epic 14)"
printf '%s\n' "$EP14" > "$EP"; pp_bind "$EP"; write_to "$EP" "$EP14"; gate
expect_eq "an open epic at 14 is admitted at the write and at the commit" "0|0" "$HOOK_EXIT|$GATE_EXIT"
printf '## Waves — shipped\n\n## Test design\n\n| Requirement | Criterion | Test type | Test | Fails when | Task |\n|---|---|---|---|---|---|\n| — | E-1 | T1 | — | — | — |\n' | epic 15 > "$EP"
printf 'run/v1|ev=%s|at=2026-11-01T00:00:0%sZ\n' 'approval|key=step0|by=f|said=go' 0 'step|n=0' 0 'step|n=2' 1 'approval|key=step3|by=f|said=ok' 2 'step|n=3' 3 'proof|ac=E-1|auditor=self' 4 > "$EL"
write_to "$EP" "$(cat "$EP")"; gate
expect_eq "the epic at 15: the write is admitted; the commit owes Step 2's approval, which its older homes never held, and no requirements" "0|2|owed at 15: Step 2's approval|" \
  "$HOOK_EXIT|$GATE_EXIT|$(owed "Step 2's approval")|$(owed "Step 1's requirements")"
asked "$EP" step2; ( cd "$R" && HOME="$HOME_DIR" CLAUDE_CONFIG_DIR="$HOME_DIR/.claude" CLAUDE_CODE_SESSION_ID="$SID" BIONIC_NOW_EPOCH=1793491210 bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$BIONIC_HOOKS_DIR/session-poker.sh" approve step2 >/dev/null 2>&1 ); gate
expect_status "…and the commit is admitted once the person approves step 2" 0 "$GATE_EXIT"

section "SIZE-KINDS"
SKP="$PD/wave-09-sk.plan.md"
SKT="$(printf '## Tasks\n\n%s\n%s\n' "$(printf '%s\n' "$NINE" | sed 's/| the first |/| The first. It grows. · adds: 50 · tests-adds: 300 · tools-adds: 7 |/')" \
  '| T2 | 4 | build | The second. It cuts. · tests-removes: 100 · tools-removes: 2 | — | 30 | REQ-1 | b.sh | record/T2.md |' | put_page 'overrun-code: 0' 'overrun-tests: 0' 'overrun-tools: 0' 'tests-growth-reason: the tests of the cut')"
write_to "$SKP" "$SKT"
expect_status "a plan whose rows state the four size tags of the tests and the workshop is admitted" 0 "$HOOK_EXIT"
printf '%s\n' "$SKT" > "$SKP"
SKC="$(pp_step 3 "$SKP")"
expect_contains "the plan's facts sum the code's two tags" "size code: adds 50 · removes 0 · net 50 · 1 of 2 rows state a size" "$SKC"
expect_contains "…a line for the tests" "size tests: adds 300 · removes 100 · net 200 · 2 of 2 rows state a size" "$SKC"
expect_contains "…and one for the workshop" "size tools: adds 7 · removes 2 · net 5 · 2 of 2 rows state a size" "$SKC"

section "WIDTH"
WDP="$PD/wave-10-wd.plan.md"
wdt() { printf '## Tasks\n\n%s\n%s\n%s\n%s\n' "$(printf '%s\n' "$NINE" | sed 's/| the first | — | 30 |/| The first. It builds. | — | 60 |/')" \
  '| T2 | 4 | build | The second. It builds. | T1 | 60 | REQ-1 | b.sh | record/T2.md |' \
  '| T3 | 4 | build | The third. It reads. | T2 | 60 | REQ-1 | c.sh | record/T3.md |' \
  '| T4 | 4 | build | The fourth. It builds. | — | 90 | REQ-1 | d.sh | record/T4.md |' | put_page ${1:+"$1"}; }
WDT="$(wdt)"
write_to "$WDP" "$WDT"
expect_status "a plan whose build rows wait in a chain is admitted at the write" 0 "$HOOK_EXIT"
wdc() { printf '%s\n' "$1" > "$WDP"; WDC="$(pp_step 3 "$WDP")"; WDX=$?; }
wdc "$WDT"
expect_status "the put passes it" 0 "$WDX"
expect_contains "its facts print the longest chain" "longest chain: T1, T2, T3 · 180 min" "$WDC"
expect_contains "…the peak width" "peak width: 2" "$WDC"
expect_contains "…and the mean" "mean width: 1.5" "$WDC"

section "CHAIN"
# fails-when: a wait between two tasks that share a file passes with no reason; a wait sharing only the census, or
# one its kind's default makes, is refused; the facts show the chain's tasks but not its minutes or the minutes in all.
CHP="$PD/wave-14-ch.plan.md"
cht() { printf '## Tasks\n\n%s\n%s\n%s\n%s\n%s\n' "$(printf '%s\n' "$NINE" | sed 's/| the first | — | 30 | REQ-1 | a.sh |/| The first. It builds. | — | 60 | REQ-1 | lib\/a.sh |/')" \
  '| T2 | 4 | build | The second. It builds. | — | 90 | REQ-1 | lib/b.sh, tests/CENSUS.md | record/T2.md |' \
  "| T3 | 4 | build | The third. It calls. $1| T1 | 30 | REQ-1 | lib/a.sh, lib/c.sh | record/T3.md |" \
  '| T4 | 4 | build | The fourth. It counts. | T2 | 30 | REQ-1 | lib/d.sh, tests/CENSUS.md | record/T4.md |' \
  '| T5 | 4 | doc | The page. It tells. | — | 30 | REQ-1 | lib/a.sh, README.md | record/T5.md |' | put_page; }
chc() { printf '%s\n' "$1" > "$CHP"; CHC="$(pp_step 3 "$CHP")"; CHX=$?; }
CHT="$(cht '· waits-row: it calls the reader T1 adds ')"
write_to "$CHP" "$CHT"
expect_status "a plan whose waiting task carries · waits-row: is admitted at the write" 0 "$HOOK_EXIT"
chc "$CHT"
expect_status "the put passes a plan whose wait on a task sharing a file says what it needs" 0 "$CHX"
expect_contains "…the facts print the longest chain's tasks and its minutes" "longest chain: T2, T4, T5 · 150 min" "$CHC"
expect_contains "…and the minutes of work in all" "work in all: 240 min" "$CHC"
chc "$(cht '')"
CH_REF="$(/usr/bin/grep '^REFUSED — ' <<< "$CHC")"
expect_status "the same wait with no reason: the put refuses" 1 "$CHX"
expect_contains "…naming the waiting task, the task it waits on, and the mark to add" \
  "REFUSED — T3 waits on T1 and both write one file, and its task cell says not what it needs from it: add ' · waits-row: <what it needs>' to it, or drop the wait" "$CH_REF"
expect_absent "…and not the wait that shares only the census" "T4 waits" "$CH_REF"
expect_absent "…nor the page's wait its kind makes on every task writing code" "T5 waits" "$CH_REF"

section "UNAPPROVED"
UAP="$PD/wave-12-ua.plan.md"; UAL="$(run_log "$UAP")"; mkdir -p "${UAL%/*}"
printf 'run/v1|ev=%s|at=2026-11-01T00:00:0%sZ\n' 'approval|key=step2|by=f|said=yes' 0 'step|n=3' 1 > "$UAL"
page 15 'fix-forecast: 1' < /dev/null > "$UAP"
( cd "$R" && HOME="$HOME_DIR" . "$PP_LIB/owed.sh" && owed_approved_keep "$UAP" ) || echo "plan-page: the Step-2 text of $UAP was not kept"
wdt > "$UAP"
UAC="$(pp_step 3 "$UAP")"
expect_contains "a plan at Step 3 whose kept text is Step 2's: the facts give the chain through its rows" "longest chain: T1, T2, T3 · 180 min" "$UAC"
expect_contains "…and the last of them" "T3 says: It reads." "$UAC"

section "RULE"
RLP="$PD/wave-11-rl.plan.md"; RLL="$(run_log "$RLP")"; mkdir -p "${RLL%/*}"
RL_RULES=$'overrun-code: 400\noverrun-comment: 0\noverrun-tests: 1,000\noverrun-tools: 20\ntests-growth-reason: the tests of the rule'
# rlt <T1's tests-adds> <budgets whose rule is left out, as a pattern> [<header line>] -> a plan stating code, tests and tools
rlt() { local IFS=$'\n'
  printf '## Tasks\n\n%s\n%s\n' "$(printf '%s\n' "$NINE" | sed "s/| the first |/| The first. It grows. · adds: 50 · tests-adds: $1 · tools-adds: 7 |/")" \
    '| T2 | 4 | test | The run. It proves. · tests-removes: 100 · tools-removes: 2 | T1 | 30 | REQ-1 | record/T2.md | record/T2.md |' \
    | put_page $(printf '%s\n' "$RL_RULES" | /usr/bin/grep -vE "^overrun-($2):") ${3:+"$3"}; }
rlr() { RLR="$(cd "$R" && HOME="$HOME_DIR" CLAUDE_CODE_SESSION_ID= bash -c '. "$1/run.sh" && . "$1/plan.sh" && . "$1/plan-read.sh" && shift && "$@"' _ "$PP_LIB" "$@" 2>&1)"; RLX=$?; }
rlc() { printf '%s\n' "$1" > "$RLP"; RLR="$(pp_step 3 "$RLP")"; RLX=$?; }
RLT="$(rlt 300 none)"
write_to "$RLP" "$RLT"
expect_status "a plan whose header states a rule for each budget is admitted at the write" 0 "$HOOK_EXIT"
rlc "$RLT"
expect_status "the put passes a plan stating a rule for every budget it states" 0 "$RLX"
for b in code tests tools; do
  rlc "$(rlt 300 "$b")"
  expect_eq "a plan stating the $b budget and no rule for it: the put refuses, naming it" "1|1" \
    "$RLX|$(/usr/bin/grep -c "REFUSED — the plan states the $b budget and no rule for going over it: add the header line overrun-$b: " <<< "$RLR")"
done
rlc "$(rlt 300 tools 'overrun-tools: some')"
expect_eq "a rule that is no whole number: the put refuses, naming the line" "1|1" "$RLX|$(/usr/bin/grep -c 'REFUSED — overrun-tools: reads some; it takes a whole number' <<< "$RLR")"
rlc "$(rlt 300 comment)"
expect_status "the comment's amount is the tool's: with no rule for it the put passes" 0 "$RLX"

rlc "$(rlt 300 tests)"; rlr budget_rule "$RLP" tests
expect_eq "budget_rule reads a draft from the plan: the tests' net and, with no rule stated, exit 1 and an allowance of 0" "1|200 0 plan" "$RLX|$RLR"
rlc "$RLT"; rlr budget_rule "$RLP" tests
expect_eq "…with the rule, exit 0" "0|200 1000 plan" "$RLX|$RLR"
rlr budget_rule "$RLP" size
expect_status "…a budget of no name is refused" 2 "$RLX"
printf 'run/v1|ev=approval|key=step3|by=f|said=yes|at=2026-11-01T00:00:00Z\n' > "$RLL"
( cd "$R" && HOME="$HOME_DIR" . "$PP_LIB/owed.sh" && owed_approved_keep "$RLP" ) || echo "plan-page: the approved text of $RLP was not kept"
rlr budget_rule "$RLP" tests; RL_A="$RLR"; rlr plan_size_net "$RLP"
expect_eq "with the plan's approval standing, budget_rule and plan_size_net read the text it kept" "200 1000 approved|200 5" "$RL_A|$RLR"
rlc "$(rlt 9,000 tests 'overrun-tests: 50,000')"; RL_C="$RLR"
rlr budget_rule "$RLP" tests; RL_A="$RLR"; rlr plan_size_net "$RLP"
expect_eq "…a plan edited after its approval leaves both unchanged" "200 1000 approved|200 5" "$RL_A|$RLR"
expect_contains "…while the facts, read for the plan to approve again, read the edit" "size tests: adds 9000 · removes 100 · net 8900 · 2 of 2 rows state a size" "$RL_C"

section "WALK"
# fails-when: a plan at walk: required that holds no walk row passes; a walk row is refused at the write or the put; a
# plan at walk: exempt is refused for holding none.
WKP="$PD/wave-13-wk.plan.md"
WK_REV='| T2 | 6 | review | The read. It reads. · questions: evidence | T1 | 30 | REQ-1 | record/T2.md | record/T2.md |'
WK_WALK='| T3 | 5 | walk | The walk. It walks. | T1 | 30 | REQ-1 | record/walk.md | record/walk.md |'
wkt() { printf '## Tasks\n\n%s\n%s\n' "$(printf '%s\n' "$NINE" | sed 's/| the first | — | 30 |/| The first. It builds. | — | 60 |/')" "$1" | put_page "$2"; }   # <rows> <walk: line> -> the plan
wkc() { printf '%s\n' "$1" > "$WKP"; WKC="$(pp_step 3 "$WKP")"; WKX=$?; }
WKT="$(wkt "$WK_REV"$'\n'"$WK_WALK" 'walk: required')"
write_to "$WKP" "$WKT"
expect_status "a plan holding a row of the kind walk is admitted at the write" 0 "$HOOK_EXIT"
wkc "$WKT"
expect_status "…and the put passes it" 0 "$WKX"
expect_eq "…the review T2 waits on the walk T3 its row never names, so the longest chain runs through the walk" "T1, T3, T2" \
  "$(printf '%s\n' "$WKC" | sed -n 's/^longest chain: \(.*\) · .*/\1/p')"
wkc "$(wkt "$WK_REV" 'walk: required')"
expect_status "a plan at walk: required holding no walk row: the put refuses" 1 "$WKX"
expect_contains "…naming the header line and the kind to add" "REFUSED — the plan reads walk: required and holds no task of the kind walk" "$WKC"
wkc "$(wkt "$WK_REV" 'walk: exempt')"
expect_status "a plan at walk: exempt holding no walk row passes" 0 "$WKX"
expect_absent "…and says nothing of a walk task" "task of the kind walk" "$WKC"

section "TITLE"
expect_eq "a title is its cell's first sentence, ending at its first period and a space, whatever follows" "a prints one" "$(bash -c '. "$1" && plan_task_title "$2"' _ "$PP_LIB/plan.sh" 'a prints one. a.sh prints one')"

section "CAN-RUN"
# fails-when: no criteria, an untyped or unfailable criterion, a review row no one
# reader holds or short of records, its artifact or questions mark out of place, or a Files entry no start carries
# passes the put; or the put names the first fault and stops.
CRP="$PD/wave-14-cr.plan.md"
CR_B='| T1 | 4 | build | The first. It builds. | — | 60 | REQ-1 | a.sh | record/T1.md |'
CR_F='| T3 | 5 | test | The full run. It proves. | T1 | 30 | REQ-1 | record/T3.md | record/T3.md |'
crc() { printf '## Tasks\n\n| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n%s\n' "$1" \
  | put_page "${@:2}" > "$CRP"; CRC="$(pp_step 3 "$CRP")"; CRX=$?; }   # <rows> [<header line>]... -> CRC, CRX
crc "$CR_B"$'\n'"$CR_F" 'regression: yes'
expect_status "CR-0 control: a plan whose full run follows the build passes" 0 "$CRX"
crc "$CR_B"; printf '%s\n' "$(sed '/^## Test design$/,$d' "$CRP")" > "$CRP"; CRC="$(pp_step 3 "$CRP")"; CRX=$?
expect_status "CR-2 a plan with no criteria: the put refuses" 1 "$CRX"
expect_contains "…naming the fix" "REFUSED — the design holds no criteria: add its ## Test design table" "$CRC"
TD="${TD/| hermetic |/| bogus |}"; TD="${TD/the run is wrong/—}"; crc "$CR_B"; TD="${TD/| bogus |/| hermetic |}"; TD="${TD/| — |/| the run is wrong |}"
expect_eq "CR-3 a criterion untyped and unfailable: the put refuses, naming both at once" "1|1|1" \
  "$CRX|$(/usr/bin/grep -c 'REFUSED — AC-1.1: its test type reads "bogus"' <<< "$CRC")|$(/usr/bin/grep -c 'REFUSED — AC-1.1: its Fails when cell is empty' <<< "$CRC")"
CR_R='| T4 | 6 | review | The read. It reads. · questions: evidence | T1 | 30 | REQ-1 | record/T4.md | record/T4.md |'
crc "$CR_B"$'\n'"$CR_R"
expect_eq "CR-4 control: a review row whose questions are one reader's, with its record as artifact, passes, its row in the facts" "0|1" \
  "$CRX|$(printf '%s\n' "$CRC" | /usr/bin/grep -c '^T4: ')"
crc "$CR_B"$'\n''| T4 | 6 | review | The read. It reads. | T1 | 30 | REQ-1 | — | — |'
expect_eq "CR-5 a review row with no questions and no records at double: refused once, both named" "1|1|1" \
  "$CRX|$(/usr/bin/grep -c 'REFUSED — T4: evidence and adversarial and structure are dealt to different roles' <<< "$CRC")|$(/usr/bin/grep -c 'REFUSED — T4: its Files name 0 record(s), and a review row names one per question it owes (evidence adversarial structure)' <<< "$CRC")"
crc "$CR_B"$'\n''| T4 | 6 | review | The read. It reads. · questions: evidence · reruns: a.test.sh | T1 | 30 | REQ-1 | record/T4.md | record/other.md |'
expect_eq "CR-6 a review row whose artifact is not its first record and whose questions mark is not last: both named" "1|1|1" \
  "$CRX|$(/usr/bin/grep -c 'REFUSED — T4: its artifact cell reads "record/other.md", and a review row.s artifact is its first record: write record/T4.md' <<< "$CRC")|$(/usr/bin/grep -c 'REFUSED — T4: its · questions: mark is not last' <<< "$CRC")"
crc "${CR_B/| a.sh |/| a.sh, <the lib> |}"
expect_eq "CR-7 a Files entry a start carries no path from: named" "1|1" "$CRX|$(/usr/bin/grep -c 'REFUSED — T1: its Files cell "a.sh, <the lib>" holds an entry that is no path' <<< "$CRC")"
expect_eq "CR-9 the one check read alone answers the put's faults, and rc 1" "T1: its Files cell|1" \
  "$(bash -c '. "$1" && units_runnable "$2" | cut -c1-18; exit "${PIPESTATUS[0]}"' _ "$PP_LIB/units.sh" "$CRP")|$?"

section "TEST-NAMES"
# fails-when: a named section is never looked for, so a row naming one its file does not hold passes; a row naming no
# section passes; a human row naming a person is refused; or the facts do not count the criteria an existing test covers.
TNR="$R/tn"; mkdir -p "$TNR/tests" "$TNR/.bionic/docs/specs/e" "$TNR/.bionic/docs/plans/e"; git -C "$TNR" init -q .
printf 'section "§ONE: the first holds"\nsection "TWO — the second holds"\n' > "$TNR/tests/x.test.sh"
git -C "$TNR" add tests && git -C "$TNR" commit -qm fixture
TNS="$TNR/.bionic/docs/specs/e/wave-01-tn.spec.md"; printf -- '---\nsdlc-step: 2\n---\n' > "$TNR/.bionic/docs/plans/e/wave-01-tn.plan.md"
TN_ONE='| REQ-1 | a suite | AC-1.1 | unit | `tests/run.sh --only x.test.sh` § ONE → it holds | it reds |'
TN_NEW='| REQ-1 | a suite | AC-1.2, AC-1.3 | hermetic | `tests/run.sh --only x.test.sh` new § THREE → it holds | it reds |'
TN_TWO='| REQ-2 | a page | AC-2.1 | unit | `tests/x.test.sh` § TWO, rewritten → it holds | it reds |'
TN_MAN='| REQ-2 | a page | AC-2.2 | human | the person reads the page → it reads plainly | the words are wrong |'
# tns <rows> -> TNC the Step-2 put's faults, else its facts, over a spec whose Test design holds <rows>; TNX its exit
tns() {
  printf -- '---\nsdlc-step: 2\n---\n\n## Goal\n\nName each test.\n\n## Test design\n\n| Requirement | Approach | Criterion | Test type | Test | Fails when |\n|---|---|---|---|---|---|\n%s\n' "$1" > "$TNS"
  TNC="$(PP_IN="$TNR" pp_step 2 "$TNR/.bionic/docs/plans/e/wave-01-tn.plan.md")"; TNX=$?
}
tns "$TN_ONE"$'\n'"$TN_NEW"$'\n'"$TN_TWO"$'\n'"$TN_MAN"
expect_eq "TN-1 control: sections that exist by their key, a new one by name and a person pass (exit 0)" 0 "$TNX"
expect_contains "…REQ-1: one of its three criteria an existing test covers" "REQ-1 covered by an existing test: 1 of 3 criteria" "$TNC"
expect_contains "…REQ-2: one of two, its other a person's" "REQ-2 covered by an existing test: 1 of 2 criteria" "$TNC"
expect_contains "…and the total, one human row among them" "all test types: unit 2 · hermetic 2 · human 1" "$TNC"
tns "$TN_ONE"$'\n''| REQ-1 | a suite | AC-1.2 | unit | `tests/run.sh --only x.test.sh` § FOUR → it holds | it reds |'
expect_eq "TN-2 a row naming a section its file does not hold: the put refuses, naming the row and the section" "1|1" \
  "$TNX|$(/usr/bin/grep -c 'Test design row REQ-1 AC-1.2: its Test cell names tests/x.test.sh § FOUR, which tests/x.test.sh does not hold' <<< "$TNC")"
tns "$TN_ONE"$'\n''| REQ-1 | a suite | AC-1.2 | unit | `tests/run.sh --only y.test.sh` § ONE → it holds | it reds |'
expect_eq "TN-3 …a section of a file the project does not hold: refused, naming it" "1|1" \
  "$TNX|$(/usr/bin/grep -c 'Test design row REQ-1 AC-1.2: its Test cell names tests/y.test.sh § ONE, which tests/y.test.sh does not hold' <<< "$TNC")"
tns "$TN_ONE"$'\n''| REQ-1 | a suite | AC-1.2 | unit | `tests/x.test.sh` → it holds | it reds |'
expect_eq "TN-4 a row of a test type naming no section: refused, naming the forms" "1|1" \
  "$TNX|$(/usr/bin/grep -c 'Test design row REQ-1 AC-1.2: its Test cell names no section: write <file> § <title> for a test that exists, or <file> new § <title> for one to write' <<< "$TNC")"
tns "$TN_ONE"$'\n'"${TN_MAN/| human |/| T4 |}"
expect_status "TN-5 a row of tier T4 naming a person passes, as a human row does" 0 "$TNX"

section "TEST-GROWTH"
# fails-when: either net is missing from the plan's facts, or a plan whose tests grow faster than its program with no
# reason in its header passes.
TGP="$PD/wave-15-tg.plan.md"
# tgt <adds> <tests-adds> [<header line>] -> a plan whose one row states those sizes
tgt() { printf '## Tasks\n\n%s\n' "$(printf '%s\n' "$NINE" | sed "s/| the first |/| The first. It grows. · adds: $1 · tests-adds: $2 |/")" \
  | put_page 'overrun-code: 0' 'overrun-tests: 0' ${3:+"$3"}; }
tgc() { printf '%s\n' "$1" > "$TGP"; TGC="$(pp_step 3 "$TGP")"; TGX=$?; }
tgc "$(tgt 900 300)"
expect_eq "TG-1 tests growing slower than the program pass (exit 0), the facts printing both nets" "0|1|1" \
  "$TGX|$(/usr/bin/grep -c '^size tests: adds 300 · removes 0 · net 300 ' <<< "$TGC")|$(/usr/bin/grep -c '^size code: adds 900 · removes 0 · net 900 ' <<< "$TGC")"
tgc "$(tgt 100 300)"
expect_eq "TG-2 tests growing faster with no reason in the header: the put refuses, naming both nets and the line to add" "1|1" \
  "$TGX|$(/usr/bin/grep -c 'REFUSED — the tests grow faster than the program (net +300 against +100): add the header line tests-growth-reason: <why>' <<< "$TGC")"
tgc "$(tgt 100 300 'tests-growth-reason: the new reader needs its worlds')"
expect_status "TG-3 …with the reason the put passes" 0 "$TGX"
section "NO-WHOLE-ROW"
# fails-when: the put refuses a plan at regression: yes for naming no whole run, or refuses a test row for its ` · point`
# tag.
crc "$CR_B" 'regression: yes'
expect_eq "NW-1 AC-4.4 a plan at regression: yes whose only row is a build row passes (exit 0)" "0|" \
  "$CRX|$(/usr/bin/grep 'REFUSED' <<< "$CRC" || :)"
crc "$CR_B"$'\n''| T2 | 6 | test | The run. It proves. · point | T1 | 30 | REQ-1 | record/T2.md | record/T2.md |' 'regression: yes'
expect_eq "NW-3 a test row at step 6 whose cell carries ' · point' is an ordinary test row: it passes (exit 0), its row in the facts" "0|1|1" \
  "$CRX|$(/usr/bin/grep -cx 'T2 says: It proves.' <<< "$CRC")|$(/usr/bin/grep -c '^T2 marks: step 6 · kind test .* · point$' <<< "$CRC")"

section "PLAIN-FACTS"
# fails-when: a printer takes a fact from an argument or from another document than its step's, cuts or cleans the
# document's words, or pads a column; or the sheet the status report prints stops being plain lines.
PFP="$PD/wave-20-pf.plan.md" PFQ="$PSD/wave-20-pf.requirements.md" PFS="$PSD/wave-20-pf.spec.md"
PFL="$(run_log "$PFP")"; mkdir -p "${PFL%/*}" "$PSD" "$R/.bionic/docs/record/wave-19-old"
printf 'run/v1|ev=step|n=3|at=2026-11-01T00:00:00Z\n' > "$PFL"
printf '## Tasks\n\n%s\n%s\n' "$(printf '%s\n' "$NINE" | sed 's/| the first | — | 30 |/| The first. It builds. · adds: 50 | — | 60 |/')" \
  '| T2 | 4 | build | The second. It reads `a`. | T1 | 60 | REQ-1 | b.sh | record/T2.md |' | put_page > "$PFP"
printf -- '---\nsdlc-step: 1\n---\n\n## Goal\n\nThe goal the requirements state.\n\n### REQ-1 — Read in place\n\nThe reader reads the file.\n\nprovenance: the person\n\n- AC-1.1 It reads. Fails when: it does not.\n- AC-1.2 It reads again. Fails when: it does not.\n\n### REQ-2 — Print plain lines\n\nOne fact a line.\n\nprovenance: the person\n\n- AC-2.1 It prints. Fails when: it does not.\n\n## Not Doing\n\n- A live mode: deferred by the person.\n- Linux.\n\n## Inherited deferrals\n\nclosed: record/wave-19-old/review.md#1 it is fixed\n' > "$PFQ"
printf '## Deferrals\n\ndeferred: record/wave-19-old/review.md#%s S2 local "A finding" stated="-" from=wave-19-old\n' 1 2 > "$R/.bionic/docs/record/wave-19-old/continuation.md"
printf -- '---\nsdlc-step: 2\n---\n\n## Goal\n\nThe goal the design states.\n\n## Design\n\nThe design in a paragraph.\n\n### Component boundaries\n\n- **D1 — Read in place.** The reader reads the file. (D1; REQ-1)\n- **D2 — Print plain lines.** One fact a line. (D2; REQ-1, REQ-2)\n\n## Test design\n\n| Requirement | Approach | Criterion | Test type | Test | Fails when |\n|---|---|---|---|---|---|\n| REQ-1 | a suite | AC-1.1 | unit | `tests/x.test.sh` new § ONE | it reds |\n| REQ-1 | a suite | AC-1.2 | hermetic | `tests/x.test.sh` new § TWO | it reds |\n| REQ-2 | a page | AC-2.1 | human | the person reads it | the words are wrong |\n' > "$PFS"
pf() { PFO="$(cd "$R" && HOME="$HOME_DIR" CLAUDE_CODE_SESSION_ID= bash "${PP_LIB%/lib}/reader.sh" "$PFP" facts "$@" 2>&1)"; PFX=$?; }
pf_has() { printf '%s\n' "$PFO" | /usr/bin/grep -cxF -- "$1"; }   # <line> -> how many lines of the answer are it, whole
# pf_plain -> `<lines>|<lines not key: value>|<lines holding a padded column>`
pf_plain() { printf '%s\n' "$1" | awk '{ n++ } !/^[^ :][^:]*: [^ ]/ { k++ } /[^ ]  +[^ ]/ { p++ } END { printf "%d|%d|%d", n, k, p }'; }
pf step0
expect_eq "PF-0 the configuration's facts: the plan's goal, each header key with its source, a default with its own, a role file's model" "0|1|1|1|1" \
  "$PFX|$(pf_has 'goal: A plan written by a person.')|$(pf_has 'intent: build · from the plan')|$(pf_has 'review-cadence: once · from the rigor')|$(printf '%s\n' "$PFO" | /usr/bin/grep -c '^model researcher: .* · from the role file$')"
expect_regex "…as plain lines: no line that is not key: value, none with a padded column" '^[1-9][0-9]*\|0\|0$' "$(pf_plain "$PFO")"
pf step1
expect_eq "PF-1 the requirements' facts are read from the requirements file the plan finds: its goal, not the plan's" "0|1|1|0" \
  "$PFX|$(pf_has "document: $PFQ")|$(pf_has 'goal: The goal the requirements state.')|$(pf_has 'goal: A plan written by a person.')"
expect_eq "…each requirement with its count of criteria, an item left out whole, and the inherited counts with where they are listed" "1|1|1|1|1|1|1|1" \
  "$(pf_has 'REQ-1: Read in place')|$(pf_has 'REQ-1 criteria: 2')|$(pf_has 'REQ-2 criteria: 1')|$(pf_has 'not doing: A live mode: deferred by the person.')|$(pf_has 'inherited: 2')|$(pf_has 'inherited closed: 1')|$(pf_has 'inherited again: 0')|$(pf_has 'inherited from: .bionic/docs/record/wave-19-old/continuation.md')"
expect_regex "…as plain lines" '^[1-9][0-9]*\|0\|0$' "$(pf_plain "$PFO")"
pf step2
expect_eq "PF-2 the design's facts, from the spec: its goal and paragraph, each decision with what it serves, the test types of each requirement" "0|1|1|1|1|1|1|1|1|1" \
  "$PFX|$(pf_has "document: $PFS")|$(pf_has 'goal: The goal the design states.')|$(pf_has 'design: The design in a paragraph.')|$(pf_has 'D1: Read in place')|$(pf_has 'D2 serves: REQ-1, REQ-2')|$(pf_has 'REQ-1 test types: unit 1 · hermetic 1')|$(pf_has 'REQ-2 test types: human 1')|$(pf_has 'REQ-1 covered by an existing test: 0 of 2 criteria')|$(pf_has 'all test types: unit 1 · hermetic 1 · human 1')"
expect_regex "…as plain lines" '^[1-9][0-9]*\|0\|0$' "$(pf_plain "$PFO")"
pf step3
expect_eq "PF-3 the plan's facts: each task in its own words, backtick kept, the longest chain, the sizes and the verification line" "0|1|1|1|1|1|1|1|1" \
  "$PFX|$(pf_has 'T1 says: It builds.')|$(pf_has 'T2 says: It reads `a`.')|$(pf_has 'longest chain: T1, T2 · 120 min')|$(pf_has 'work in all: 120 min')|$(pf_has 'size code: adds 50 · removes 0 · net 50 · 1 of 2 rows state a size · no rule for going over it')|$(pf_has 'size tests: adds 0 · removes 0 · net 0 · 0 of 2 rows state a size · no rule for going over it')|$(pf_has 'matrix rows: 1')|$(pf_has 'fix-forecast: 1')"
expect_regex "…as plain lines" '^[1-9][0-9]*\|0\|0$' "$(pf_plain "$PFO")"
pf step1 'A goal typed by the agent'
expect_eq "PF-4 a fact offered as an argument is refused, the usage named (exit 2)" "2|1" "$PFX|$(/usr/bin/grep -c 'facts step0|step1|step2|step3' <<< "$PFO")"
PFR="$(cd "$R" && HOME="$HOME_DIR" CLAUDE_CODE_SESSION_ID= bash "$BIONIC_HOOKS_DIR/session-poker.sh" sitrep "$PFP" 2>&1)"; PFX=$?
expect_eq "PF-5 the status report's facts are the sheet sitrep prints: the plan's goal as written" "0|1" "$PFX|$(printf '%s\n' "$PFR" | /usr/bin/grep -cxF 'run.goal: A plan written by a person.')"
expect_regex "…as plain lines, the version line aside" '^[1-9][0-9]*\|0\|0$' "$(pf_plain "$(printf '%s\n' "$PFR" | sed 1d)")"

section "FACT-GROUPS"
# fails-when: a setting leaves the reader's list, so a plan without it prints no line for it; an unset one prints nothing or an
# empty value; a flag the write hook requires is in no group; the rigor prints without the reviewers it means; a setting
# nothing reads any more prints from an old plan, or a page still teaches it.
FG_SET="epic wave intent rigor regression review-cadence scale scale-recommendation release seed goals forecast fix-forecast passes tests-growth-reason
 overrun-code overrun-comment overrun-tests overrun-tools working-branch base-sha integration-branch archive-root requirements spec adrs
 surface_type language has_ui multi_agent deploy_target environments parallel-budget walk design-interview"
# fg_plan <file> <header lines> -> a plan holding those lines alone
fg_plan() { printf -- '---\n%s\n---\n\n## Goal\n\nThe goal.\n' "$2" > "$1"; }
# fg_lost <pattern after the key> -> each setting with no line, or more than one, reading so
fg_lost() { local k; for k in $FG_SET; do [ "$(printf '%s\n' "$PFO" | /usr/bin/grep -cE "^$k: $1")" = 1 ] || printf '%s ' "$k"; done; }
fg_at() { printf '%s\n' "$PFO" | awk -v k="$1: " '/^group: / { g = substr($0, 8) } index($0, k) == 1 { print g; exit }'; }   # <key> -> its group
PFP="$PD/wave-23-fg.plan.md"
fg_all() { local k v; for k in $FG_SET; do
  case "$k" in rigor) v=double ;; scale) v=wave ;; regression) v=end ;; multi_agent) v=true ;; design-interview) v="false by a-person on 2026-11-01" ;; *) v="v-$k" ;; esac
  printf '%s: %s\n' "$k" "$v"; done; }
fg_plan "$PFP" "$(fg_all)
model_plan: orchestrator=a-model; researcher = b-high; retired-role=c
cleanup_on_finish: true
use_worktree: true
fix-policy: zz
odd-key: kept"
pf step0
expect_eq "FG-7 AC-32.3 an old plan's use_worktree and cleanup_on_finish print no line, while another key that is no setting does" "0|1" \
  "$(printf '%s\n' "$PFO" | /usr/bin/grep -cE 'use_worktree|cleanup_on_finish')|$(pf_has 'odd-key: kept · from the plan')"
expect_eq "FG-9 an old plan's fix-policy: line prints nothing, whatever its value" "0" "$(printf '%s\n' "$PFO" | /usr/bin/grep -c 'fix-policy')"
# fg_pages <pattern> -> the pages the tool loads or shows that hold it, one a line
fg_pages() { (cd "$BIONIC_SCRIPTS_DIR" && /usr/bin/grep -rlE -- "$1" skills agents agents-src payload/context payload/commands README.md); }
expect_contains "FG-8 precondition: the same search finds a flag still asked for" "skills/canonical-sdlc/steps/0.md" "$(fg_pages multi_agent)"
expect_eq "FG-8 AC-32.3 no page names either setting" "" "$(fg_pages 'use_worktree|cleanup_on_finish|opt-in flag')"
expect_contains "FG-10 precondition: the same search finds the review setting still taught" "skills/canonical-sdlc/steps/0.md" "$(fg_pages 'review-cadence:')"
expect_eq "FG-10 no page names fix-policy:, or teaches that a rating makes a row" "" "$(fg_pages 'fix-policy|fix_policy|becomes a row unasked')"
expect_eq "FG-1 the configuration's facts print under the six groups, in order, then the document" "0|Run Branches Paths Shape Gates Models Document" \
  "$PFX|$(printf '%s\n' "$PFO" | sed -n 's/^group: //p' | paste -sd' ' -)"
expect_eq "FG-2 every setting a plan holds prints once, with its value and source" "" "$(fg_lost '[^ ].* · from the plan')"
expect_eq "…each in its group, a key that is no setting with the run's" "Run Run Branches Paths Paths Shape Gates Gates Gates Models" \
  "$(for k in rigor odd-key base-sha tmp spec deploy_target walk permission-screen notify 'model researcher'; do fg_at "$k"; done | paste -sd' ' -)"
expect_eq "FG-3 the rigor says the reviewers it means and that it is the scale's default; the agents, the waiver and the merge in words; the run's name" "1|1|1|1|1" \
  "$(pf_has "rigor: double · from the plan · two independent reviewers · the scale's default")|$(pf_has 'multi_agent: true · from the plan · multi-agent, tiered dispatch')|$(pf_has 'design-interview: false by a-person on 2026-11-01 · from the plan · waived')|$(pf_has 'Step 8 merges into: v-integration-branch')|$(pf_has "name: wave-23-fg · from the plan's file name")"
expect_eq "FG-4 each role's model has a line of its own, one with no role file among them, and the others their role file's" "1|1|1|1|0" \
  "$(pf_has 'model orchestrator: a-model · from the plan')|$(pf_has 'model researcher: b-high · from the plan')|$(pf_has 'model retired-role: c · from the plan')|$(printf '%s\n' "$PFO" | /usr/bin/grep -c '^model auditor: .* · from the role file$')|$(printf '%s\n' "$PFO" | /usr/bin/grep -c '^model researcher: .* · from the role file$')"
expect_regex "…as plain lines" '^[1-9][0-9]*\|0\|0$' "$(pf_plain "$PFO")"
fg_plan "$PFP" 'scale: wave
rigor: single
release:
fix-policy:'
pf step0
expect_eq "FG-5 a setting the plan leaves out, or leaves empty, prints as not declared, but for the ones with a default and the three it holds, and an empty fix-policy: line prints none" \
  "0|rigor regression review-cadence scale archive-root |0" "$PFX|$(fg_lost 'not declared( · |$)')|$(printf '%s\n' "$PFO" | /usr/bin/grep -c 'fix-policy')"
expect_eq "…those five printing their value: the default with where it comes from" "1|1|1|1|1" \
  "$(pf_has "rigor: single · from the plan · one independent reviewer · not the scale's default, which is double")|$(pf_has 'regression: 10 · not declared')|$(pf_has 'review-cadence: once · from the rigor')|$(pf_has 'scale: wave · from the plan')|$(pf_has "archive-root: $HOME_DIR/bionic-archive · by default")"
expect_eq "…and the orchestrator's model among the undeclared, an interview nobody waived required" "1|1" \
  "$(pf_has 'model orchestrator: not declared')|$(pf_has 'design-interview: not declared · required')"
FG_ASK="$(sed -nE 's/^REQUIRED_DISCRIMINATORS=\((.*)\)$/\1/p' "$HOOK" | tr -d '"' | paste -sd' ' -)"
expect_eq "FG-6 every flag the write hook requires of a plan is a setting the facts print" "5|" \
  "$(wc -w <<< "$FG_ASK" | tr -d ' ')|$(for k in $FG_ASK; do [ -n "$(fg_at "$k")" ] || printf '%s ' "$k"; done)"

section "FACTS-REQUIREMENTS"
# fails-when: the parse passes over the text between a requirement's title and its provenance: line, keeps its first
# line or paragraph alone, or takes a criterion or the provenance into it.
PFP="$PD/wave-24-fr.plan.md"; fg_plan "$PFP" 'scale: wave'
printf -- '---\nsdlc-step: 1\n---\n\n## Goal\n\nThe goal.\n\n### REQ-1 — Read in place\n\nThe reader reads `the file`\nwhere it stands.\n\nIt copies **nothing**.\n\nprovenance: the person\nissues: 7\n\n- AC-1.1 It reads. Fails when: it does not.\n\n### REQ-2 — Print plain lines\nprovenance: the person\n\n- AC-2.1 It prints. Fails when: it does not.\n' > "$PSD/wave-24-fr.requirements.md"
pf step1
expect_eq "FR-1 each title is followed by its own sentence, every line of it up to the provenance; one with none says so" "0|REQ-1: Read in place
REQ-1 says: The reader reads the file where it stands. It copies nothing.
REQ-1 criteria: 1
REQ-2: Print plain lines
REQ-2 says: nothing stated
REQ-2 criteria: 1" "$PFX|$(printf '%s\n' "$PFO" | /usr/bin/grep '^REQ-')"
expect_eq "FR-2 the facts print under their groups" "Requirements Not doing Inherited Document" "$(printf '%s\n' "$PFO" | sed -n 's/^group: //p' | paste -sd' ' -)"

section "FACTS-DESIGN"
# fails-when: the parse passes over the Approach or the Risks, cuts a risk at its first line or paragraph, or drops a
# decision's sentence; a record is told of the wrong decision; a second approach of a requirement, or a file, is left out.
PFP="$PD/wave-25-fd.plan.md" PFS="$PSD/wave-25-fd.spec.md"
fg_plan "$PFP" 'working-branch: wave/25
requirements: specs/e/r.md
adrs: adrs/e/adr-3-c.md · adrs/e/adr-1-a.md'
cat > "$PFS" <<'FD'
---
sdlc-step: 2
design-ledger: record/l.md
---

## Goal

The goal.

## Design

### Approach

First the parser,
then `the reader`.

1. Then the pages.

### Risks

- **It may grow.** The facts are longer,
  and a person reads them slower.

  The page says so.
- It may be slow.

### 2. Component boundaries and interfaces

- **D1 — Read in place** The reader reads `the file`. Nothing is copied. (D1; REQ-1)
- D2 — One loop. It walks the list. It ends. (D2; REQ-1, REQ-2)
- **D3 — No copy.** (D3; REQ-2)

### ADR pointers

- `adrs/e/adr-1-a.md` (D1; D3; REQ-1): in place of D2's.
- `adrs/e/adr-2-b.md` (D3; REQ-2): written later.

## Test design

| Requirement | Approach | Criterion | Test type | Test | Fails when |
|---|---|---|---|---|---|
| REQ-1 | a planted file | AC-1.1 | unit | `tests/x.test.sh` new § ONE | it reds |
| REQ-1 | the page read back | AC-1.2 | unit | `tests/x.test.sh` new § TWO | it reds |
| REQ-1 | a planted file | AC-1.3 | unit | `tests/x.test.sh` new § TWO | it reds |
FD
pf step2
fd_of() { printf '%s\n' "$PFO" | /usr/bin/grep -E "^($1)" | paste -sd'~' -; }   # <pattern> -> its lines, joined
expect_eq "FD-1 the approach, a paragraph or step a line, and each risk whole with its later lines and paragraph" \
  "0|approach: First the parser, then the reader.~approach: 1. Then the pages.|risk: It may grow. The facts are longer, and a person reads them slower. The page says so.~risk: It may be slow." \
  "$PFX|$(fd_of 'approach: ')|$(fd_of 'risk: ')"
expect_eq "FD-2 each decision with its own sentence, what it serves and its record or none" \
  "D1: Read in place~D1 says: The reader reads the file.~D1 serves: REQ-1~D1 record: adrs/e/adr-1-a.md~D2: One loop~D2 says: It walks the list.~D2 serves: REQ-1, REQ-2~D2 record: none~D3: No copy~D3 says: nothing stated~D3 serves: REQ-2~D3 record: adrs/e/adr-1-a.md, adrs/e/adr-2-b.md" "$(fd_of 'D[0-9]')"
expect_eq "FD-3 how each requirement is tested, in the design's words, each once" "REQ-1 tested by: a planted file · the page read back" "$(fd_of 'REQ-1 tested')"
expect_eq "FD-4 the branches, and each file of the design once: the requirements, the records of both homes, the ledger" \
  "working-branch: wave/25 · from the plan~base-sha: not declared~integration-branch: not declared~Step 8 merges into: not declared|1|requirements: specs/e/r.md~decision record: adrs/e/adr-1-a.md~decision record: adrs/e/adr-2-b.md~decision record: adrs/e/adr-3-c.md~design-ledger: record/l.md" \
  "$(fd_of '(working-branch|base-sha|integration-branch|Step 8 merges into): ')|$(pf_has "document: $PFS")|$(fd_of '(requirements|decision record|design-ledger): ')"
expect_eq "…under their groups" "Approach Risks Branches Decisions Test design Files Document" "$(printf '%s\n' "$PFO" | sed -n 's/^group: //p' | paste -sd' ' -)"
expect_regex "…as plain lines" '^[1-9][0-9]*\|0\|0$' "$(pf_plain "$PFO")"

section "FACTS-PLAN"
# fails-when: a mark runs into a task's sentence, the role or a size's rule is dropped, a wait is listed, the room is not
# the gate's, a store that cannot be written refuses the facts, or a base that is a release counts from the one before.
FPR="$HOME_DIR/fp"; PFP="$FPR/.bionic/docs/plans/epic-01-demo/wave-27-fp.plan.md"; mkdir -p "${PFP%/*}" "$FPR/.bionic/tmp"
fp_put() { { printf '%s\n' '## Tasks' '' "$(sed '$d' <<< "$NINE")"
  printf '| %s | record/x.md |\n' 'T1 | 4 | build | The first. It writes `a · b`. · complexity: complex · adds: 50 · tests-adds: 90 | — | 60 | REQ-1 | a.sh' \
    'T2 | 4 | build | The second. · complexity: standard · waits-row: T1 writes the form · removes: 10 | T1 | 30 | REQ-1 | a.sh' \
    'T3 | 4 | build | The third | — | 20 | REQ-1 | c.sh' 'T5 | 5 | walk | The walk. | T2 | 20 | REQ-1 | e.sh'
  } | put_page 'spec: specs/e/s.md' "base-sha: $1" 'integration-branch: main' 'overrun-code: 1,200' 'overrun-comment: 500' 'tests-growth-reason: each fact gains a row' > "$PFP"; pf step3; }
git init -q -b main "$FPR"; cd "$FPR"; echo a > a; git add a; git commit -qm a; git tag v1; echo b >> a; git commit -qam b; git commit -q --allow-empty -m c; cd "$OLDPWD"
fp_put "$(git -C "$FPR" rev-parse HEAD)"
expect_eq "FP-1 a task's title, sentence, role and marks each on its own line" \
  '0|T1: The first~T1 says: It writes `a · b`.~T1 done by: senior-implementor~T1 marks: step 4 · kind build · 60 min · serves REQ-1 · complexity: complex · adds: 50 · tests-adds: 90~T2: The second~T2 says: nothing stated~T2 done by: implementor~T2 marks: step 4 · kind build · 30 min · serves REQ-1 · complexity: standard · removes: 10|T5 done by: implementor' \
  "$PFX|$(fd_of 'T[12][: ]')|$(fd_of 'T5 done')"
expect_eq "FP-2 no line lists a wait; the longest chain stays" "0|longest chain: T1, T2, T5 · 110 min" "$(/usr/bin/grep -c waits <<< "$PFO")|$(fd_of longest)"
expect_eq "FP-3 each size beside its rule, the comments' too, and the tests' growth with its reason" \
  "size code: adds 50 · removes 10 · net 40 · 2 of 4 rows state a size · over by up to 1200 lands, listed~size comment: net 0 · over by up to 500 lands, listed|tests growth: tests net +90 · program net +40 · tests grow faster: each fact gains a row" "$(fd_of 'size co')|$(fd_of 'tests g')"
expect_eq "FP-4 the room beside the peak width, a branch, the design's path, the work on the base" \
  "peak width: 2 · room for 2 now|integration-branch: main · from the plan|spec: specs/e/s.md · from the plan|already on the base: tag v1 · commits 2 · 1 file changed, 1 insertion(+)" "$(fd_of peak)|$(fd_of integ)|$(fd_of spec)|$(fd_of already)"
FP="$(BIONIC_PROBE_BUSY_CORES=5 pf step3; fd_of peak)|$(BIONIC_GATE_DIR="$FPR/a/gate" pf step3; echo "$PFX|$(fd_of peak)|$(fd_of fix-)")"
expect_eq "FP-5 a busier machine has less room; with a store that cannot be written it is not measured and the facts print" \
  "peak width: 2 · room for 1 now|0|peak width: 2 · room not measured|fix-forecast: 1" "$FP"
fp_put "$(git -C "$FPR" rev-parse v1)"; FP="$(fd_of already)"; fp_put 0123456
expect_eq "FP-6 a base that is the release; one git cannot find" "already on the base: nothing since tag v1|already on the base: not known" "$FP|$(fd_of already)"
expect_regex "…as plain lines" '^[1-9][0-9]*\|0\|0$' "$(pf_plain "$PFO")"

section "EVERY-KIND"
# fails-when: the count goes back to a list of kinds, so a kind off it is counted nowhere; or a row naming two criteria
# counts one, so the kinds fall short of the criteria.
PFP="$PD/wave-26-ek.plan.md" PFS="$PSD/wave-26-ek.spec.md"; fg_plan "$PFP" 'scale: wave'
{ printf -- '---\nsdlc-step: 2\n---\n\n## Goal\n\nThe goal.\n\n## Test design\n\n| Requirement | Approach | Criterion | Test type | Test | Fails when |\n|---|---|---|---|---|---|\n'
  n=0; for k in static unit hermetic measure live human; do n=$((n + 1)); printf '| REQ-1 | a run | AC-1.%s | %s | `tests/x.test.sh` new § K%s | it reds |\n' "$n" "$k" "$n"; done
  printf '| REQ-2 | a run | AC-2.1, AC-2.2 | hermetic | `tests/x.test.sh` new § L | it reds |\n| REQ-2 | a run | AC-2.3 | rehearsal | `tests/x.test.sh` new § M | it reds |\n'; } > "$PFS"
pf step2
expect_eq "EK-1 every kind the design names is counted, measure and one nobody listed among them, by requirement and in all" "0|1|1|1" \
  "$PFX|$(pf_has 'REQ-1 test types: static 1 · unit 1 · hermetic 1 · measure 1 · live 1 · human 1')|$(pf_has 'REQ-2 test types: hermetic 2 · rehearsal 1')|$(pf_has 'all test types: static 1 · unit 1 · hermetic 3 · measure 1 · live 1 · human 1 · rehearsal 1')"
# ek_sums -> per line of kinds, their sum over the criteria the covered line counts
ek_sums() { printf '%s\n' "$PFO" | awk '/ test types: / { s = 0; for (i = 4; i <= NF; i++) if ($i ~ /^[0-9]+$/) s += $i; sum[$1] = s } / covered by an existing test: / { print $1 " " sum[$1] "/" $(NF - 1) }' | paste -sd' ' -; }
expect_eq "EK-2 the kinds add up to the criteria, a row naming two counting both" "REQ-1 6/6 REQ-2 3/3 all 9/9" "$(ek_sums)"

section "OVERRIDE"
# fails-when: plan-read.sh plan_override_faults left out of plan_shape_faults, or comparing the value alone, so an override
# line with no event behind it, with another user or date, or beside a moved setting, is admitted (OV-1, OV-3b, OV-4,
# OV-6); the verb writes no event, writes the plan, or prints lines naming no user or date (OV-2, OV-5); its undo leaves
# the lines standing (OV-9); the facts print an override with no who or when, or read them from the plan's line (OV-7).
OVP="$PD/wave-21-ov.plan.md" OVS="$PSD/wave-21-ov.spec.md" OVQ="$PD/wave-22-ow.plan.md"
page 15 'regression: yes' < /dev/null > "$OVP"; page 15 < /dev/null > "$OVQ"
OVL="$(run_log "$OVP")"; OVM="$(run_log "$OVQ")"; mkdir -p "${OVL%/*}" "${OVM%/*}" "$PSD"
printf 'run/v1|ev=step|n=0|at=2026-11-01T00:00:00Z\n' | tee "$OVM" > "$OVL"
printf -- '---\nsdlc-step: 2\n---\n\n## Goal\n\nThe design.\n\n## Design\n\nIt is.\n' > "$OVS"
ov() { OVO="$(cd "$R" && HOME="$HOME_DIR" CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$BIONIC_HOOKS_DIR/session-poker.sh" override "$@" 2>&1)"; OVX=$?; }
ov_lines() { printf '%s\n' "$OVO" | /usr/bin/grep -v '^poker: '; }   # -> the header lines the verb printed
# ov_with <file> <lines> -> the file's text, each header key the lines name set to their line, a key it lacks added last
ov_with() { OV_ADD="$2" awk 'BEGIN { add = ENVIRON["OV_ADD"]; n = split(add, A, "\n"); for (i = 1; i <= n; i++) K[substr(A[i], 1, index(A[i], ":") - 1)] = 1 }
  NR == 1 && $0 == "---" { h = 1; print; next } h && $0 == "---" { print add; h = 0 } h && (substr($0, 1, index($0, ":") - 1) in K) { next } { print }' "$1"; }
ov_take() { write_to "$1" "$2"; [ "$HOOK_EXIT" != 0 ] || printf '%s\n' "$2" > "$1"; }   # <plan> <text> -> written when the hook admits it
ov_has() { case "$1" in *"$2"*) echo 1 ;; *) echo 0 ;; esac; }   # <text> <words> -> 1 when it holds them
ov_n() { /usr/bin/grep -c '|ev=override|' "$OVL"; }
write_to "$OVP" "$(ov_with "$OVP" "regression: no
regression-override: by $BIONIC_TEST_NAME on 2026-11-01")"
expect_eq "OV-1 a hand's regression-override: with no override event in the run's log is refused at the write, naming the setting and the verb" "2|1|1" \
  "$HOOK_EXIT|$(ov_has "$HOOK_SAID" "regression: no override event")|$(ov_has "$HOOK_SAID" "session-poker.sh override regression")"
pp_bind "$OVP"; OVB="$(cksum < "$OVP")"; ov regression no
OVD="$(sed -n 's/.*|ev=override|setting=regression|.*|at=\([0-9-]*\)T.*/\1/p' "$OVL")"
expect_eq "OV-2 override regression no: one event with the setting, value and git user; the plan untouched; the two lines printed with who and when" \
  "0|1|$OVB|regression: no
regression-override: by $BIONIC_TEST_NAME on $OVD" \
  "$OVX|$(/usr/bin/grep -c "|ev=override|setting=regression|value=no|by=$BIONIC_TEST_NAME|use=toolu_typed[0-9]*|at=" "$OVL")|$(cksum < "$OVP")|$(ov_lines)"
expect_regex "…the event's date read whole" '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' "$OVD"
expect_contains "…and says its undo" "override — undo: bash " "$OVO"
expect_contains "…naming the command" "session-poker.sh override regression --undo" "$OVO"
OVR="$(ov_lines)"; ov_take "$OVP" "$(ov_with "$OVP" "$OVR")"
expect_eq "OV-3 the printed lines put in by an ordinary edit are admitted at the write" "0|1" "$HOOK_EXIT|$(/usr/bin/grep -cx 'regression: no' "$OVP")"
write_to "$OVP" "$(ov_with "$OVP" "regression-override: by a-person on $OVD")"; OV3B="$HOOK_EXIT $(ov_has "$HOOK_SAID" "regression: the line is not the one the newest override event prints")"
write_to "$OVP" "$(ov_with "$OVP" "regression-override: by $BIONIC_TEST_NAME on 2001-01-01")"; OV3B="$OV3B $HOOK_EXIT"
expect_eq "OV-3b the line with the right value and another user, or another date, is refused: the rule reads the whole line" "2 1 2" "$OV3B"
write_to "$OVP" "$(ov_with "$OVP" 'regression: end')"
expect_eq "OV-4 the setting moved by hand beside the override line is refused" "2|1" "$HOOK_EXIT|$(ov_has "$HOOK_SAID" "regression: the line is not the one")"
ov rigor single; OV5="$OVX"; OVR="$(ov_lines)"
ov design-interview false; OV5="$OV5 $OVX"; OVR="$OVR
$(ov_lines)"
ov design waived; OV5="$OV5 $OVX"; OVW="$(ov_lines)"
expect_eq "OV-5 rigor, the design interview and a waived design: each an event, each printed line naming who and when, the spec's its own" "0 0 0|3|rigor: single
rigor-override: by $BIONIC_TEST_NAME on $OVD
design-interview: false by $BIONIC_TEST_NAME on $OVD|design-waived: by $BIONIC_TEST_NAME on $OVD" \
  "$OV5|$(/usr/bin/grep -c '|ev=override|setting=\(rigor\|design-interview\|design\)|' "$OVL")|$OVR|$OVW"
ov_with "$OVS" "$OVW" > "$OVS.n" && mv "$OVS.n" "$OVS"; ov_take "$OVP" "$(ov_with "$OVP" "$OVR")"
expect_eq "…and the plan holding them is admitted at the write, its spec's waiver with it" "0|1" "$HOOK_EXIT|$(/usr/bin/grep -cx 'rigor: single' "$OVP")"
cp "$OVS" "${OVS%/*}/wave-22-ow.spec.md"; write_to "$OVQ" "$(cat "$OVQ")"
expect_eq "OV-6 a plan whose spec holds a waiver no override event of its run stands behind is refused at the write" "2|1" "$HOOK_EXIT|$(ov_has "$HOOK_SAID" "design: no override event")"
ov rigor --undo; OV9="$OVX $(/usr/bin/grep -c '|ev=cancel|of=override|setting=rigor|' "$OVL")"; write_to "$OVP" "$(cat "$OVP")"; OV9="$OV9 $HOOK_EXIT $(ov_has "$HOOK_SAID" "rigor: no override event")"
write_to "$OVP" "$(ov_with "$OVP" 'rigor: double' | /usr/bin/grep -v '^rigor-override:')"
expect_eq "OV-9 the undo is a cancel event: the rigor lines are refused after it, and admitted once taken out" "0 1 2 1|0" "$OV9|$HOOK_EXIT"
printf 'run/v1|ev=override|setting=regression|value=no|by=a-person|at=2026-11-02T12:00:00Z\n' >> "$OVL"
OVF="$(cd "$R" && HOME="$HOME_DIR" CLAUDE_CODE_SESSION_ID= bash "${PP_LIB%/lib}/reader.sh" "$OVP" facts step0 2>&1)"
expect_eq "OV-7 the configuration facts print each override's who and when from the newest event, not the plan's line" "1|1|0" \
  "$(printf '%s\n' "$OVF" | /usr/bin/grep -cxF 'override regression: no · by a-person · at 2026-11-02T12:00:00Z')|$(printf '%s\n' "$OVF" | /usr/bin/grep -c "^override design-interview: false · by $BIONIC_TEST_NAME · at ${OVD}T")|$(printf '%s\n' "$OVF" | /usr/bin/grep -c "^override regression: no · by $BIONIC_TEST_NAME ")"
OVN="$(ov_n)"; ov regression maybe; OV8="$OVX"; ov regression no more; OV8="$OV8 $OVX"
expect_eq "OV-8 a value the setting does not take, or a word past the value, is a usage error and writes nothing" "2 2|$OVN" "$OV8|$(ov_n)"

finish
