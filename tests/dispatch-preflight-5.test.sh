#!/bin/bash
# Tests for hooks/dispatch-preflight.sh — THE START GATE. The fifth shard: §AGREE and §PROTOTYPE.
# §QUESTIONS holds the other half: a row's declared questions are the set a reader's brief is compared to.
#
# A STEP-2 PROTOTYPE THE WALL ADMITS. steps/2.md sanctions a prototype at Step 2, before the plan
# carries `approved-by:`, and until 1.21.0 the wall refused every writer role there and named no
# prototype role (ideas/bionic-1.20.0-step2-prototype-wall.md). D16: before
# approval the wall admits a `Kind: prototype` dispatch that writes only under the docs root's
# record/ and inside the throwaway tree the dispatcher spawned for it, refuses it on any tracked
# path, and binds it to no plan row. "What the wall admits is decided by what the dispatch may
# write, not by when it runs."
#
# §AGREE pins the two texts to one set: the dispatches steps 0-2 promise (the grammar below) and
# the set the wall exports with `dispatch-preflight.sh --admitted-before-approval`. §PROTOTYPE
# drives the wall on a prototype brief, and the evidence gate's existing no-row arm on a matrix AC
# naming a prototype row.
#
# The suite's header (what the gate governs, how it stays hermetic) is in
# tests/dispatch-preflight.test.sh; the fixtures are in tests/dispatch-preflight.prelude.sh.
#
# FIXTURE FIDELITY (the rule of that name, .claude/rules/test-harness.md). §AGREE reads the
# SHIPPED steps 0-2 and the shipped hook's export; its plants are scratch copies of steps/2.md.
# §PROTOTYPE's repositories are make_repo's (a real git repository, a real bound plan), the
# approval line taken out; the throwaway tree is a real `git worktree add`, marked by the
# production writer `worktree_mark`. The evidence-gate plan is SYNTHESIZED in Section 38's shape
# (tests/canonical-sdlc-evidence-gate-2.test.sh).
# ANTI-VACUITY (the rule of that name). Every empty readback sits beside a positive on the same
# extractor: the grammar is proved to read the prototype promise before the agreement is asked,
# and each refusal case has an admitted control that differs by one line.
#
# Usage: bash tests/run.sh --only dispatch-preflight-5.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/dispatch-preflight.prelude.sh"

STEPS_DIR="${BIONIC_SKILLS_DIR}/canonical-sdlc/steps"
AGENTS_DIR="${BIONIC_SCRIPTS_DIR}/agents"
DP5_LIB="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"

section "§AGREE — every dispatch a step file promises before approval is one the wall admits (REQ-13 AC-13.1)"
#
# THE WALL'S SIDE IS DATA. `dispatch-preflight.sh --admitted-before-approval` prints the set it
# admits before `approved-by:`, one token a line: each read-only role as `role_is_readonly`
# (lib/roster.sh) holds it, and each brief kind as `kind:<k>`. Never a regex over the hook's prose.
#
# THE STEPS' SIDE IS A GRAMMAR (pinned here, recorded in record/wave-38-one-stop/T21-prototype.md).
# The steps before approval are 0, 1 and 2 (Step 3 ends on the approval). A SENTENCE is a run of a
# paragraph line ended by `.`, `!` or `?` and a blank, by `;`, or by the line end (a clause, then).
# A clause PROMISES a dispatch when it holds `dispatch`, `dispatches`, `dispatched` or `dispatching`
# as a whole word (so `dispatch-preflight` and `dispatched-task` are not it) and no form of `refuse`
# (a clause saying the wall refuses a role states a refusal, not a promise); what it promises is
# every token in it of
#   - `bionic:<role>`, or a bare bionic role name (a basename of agents/*.md) as a whole word,
#     read as `bionic:<role>`;
#   - the harness roles `Explore` and `Plan`, spelled as a code span;
#   - a code span `kind: <k>`, read as `kind:<k>`.
# The agreement holds when the promised set of steps 0-2 is non-empty and inside the admitted set.
# Equality is not asked: the read-only roles are dispatched at any step on SKILL.md's word, and
# steps 0-2 need not name each one.
#
# fails-when: a step sentence promises a dispatch the wall refuses before approval (a planted
# `bionic:senior-implementor` at Step 2 shows it); the wall's set is unreadable or empty.
ap_roles() {  # -> the bionic role names, one a line, from agents/*.md
  local f
  for f in "$AGENTS_DIR"/*.md; do [ -f "$f" ] && basename "$f" .md; done
}
ap_promised() {  # <step file>... -> each promised token, one a line, sorted, unique
  LC_ALL=C /usr/bin/awk -v roles="$(ap_roles | tr '\n' ' ')" '
    BEGIN { nr = split(roles, R, " ") }
    function wordat(s, p, l,   a, b) {
      a = (p == 1) ? "" : substr(s, p - 1, 1)
      b = substr(s, p + l, 1)
      return (a !~ /[A-Za-z0-9:_-]/ && b !~ /[A-Za-z0-9_-]/)
    }
    function hasword(s, re,   rest, off) {
      rest = s; off = 0
      while (match(rest, re)) {
        if (wordat(s, off + RSTART, RLENGTH)) return 1
        off += RSTART; rest = substr(rest, RSTART + 1)
      }
      return 0
    }
    function scan(s,   t, i, p, rest, off) {
      if (!hasword(tolower(s), "dispatch(es|ed|ing)?")) return
      if (hasword(tolower(s), "refus(e|es|ed|ing)")) return
      rest = s
      while (match(rest, /bionic:[a-z][a-z-]*/)) {
        print substr(rest, RSTART, RLENGTH); rest = substr(rest, RSTART + RLENGTH)
      }
      rest = s
      while (match(rest, /`kind:[ ]*[a-z][a-z-]*`/)) {
        t = substr(rest, RSTART + 1, RLENGTH - 2); sub(/^kind:[ ]*/, "", t)
        print "kind:" t; rest = substr(rest, RSTART + RLENGTH)
      }
      if (index(s, "`Explore`")) print "Explore"
      if (index(s, "`Plan`")) print "Plan"
      for (i = 1; i <= nr; i++) {
        rest = s; off = 0
        while ((p = index(rest, R[i])) > 0) {
          if (wordat(s, off + p, length(R[i]))) { print "bionic:" R[i]; break }
          off += p; rest = substr(rest, p + 1)
        }
      }
    }
    {
      line = $0
      # scan() calls match(), which resets RSTART and RLENGTH, so both are kept before the call.
      while (match(line, /([.!?][ \t]|;)/)) {
        cs = RSTART; cl = RLENGTH; scan(substr(line, 1, cs)); line = substr(line, cs + cl)
      }
      scan(line)
    }' "$@" | sort -u
}
ap_admitted() { bash "$GATE" --admitted-before-approval < /dev/null 2>/dev/null | sort -u; }
ap_outside() {  # <promised> <admitted> -> each promised token the admitted set lacks
  /usr/bin/awk 'FILENAME == ARGV[1] { a[$0] = 1; next } NF && !($0 in a)' <(printf '%s\n' "$2") <(printf '%s\n' "$1")
}

AP_ADMITTED="$(ap_admitted)"
expect_contains "AGREE.1 the wall exports its admitted pre-approval set: the prototype kind" \
  "kind:prototype" "$AP_ADMITTED"
expect_contains "AGREE.1b …and the read-only roles, as role_is_readonly holds them" \
  "bionic:researcher" "$AP_ADMITTED"
AP_RO="$( ( . "$DP5_LIB/roster.sh" >/dev/null 2>&1; printf '%s\n' $ROLE_READONLY_SET ) | sort -u)"
expect_nonempty "AGREE.1c precondition: roster.sh's read-only set reads non-empty" "$AP_RO"
expect_eq "AGREE.1c …and the exported set is that set and the prototype kind, nothing else" \
  "$(printf '%s\nkind:prototype\n' "$AP_RO" | sort -u)" "$AP_ADMITTED"
expect_absent "AGREE.1d …a writer role is not in it" "bionic:senior-implementor" "$AP_ADMITTED"

AP_PROMISED="$(ap_promised "$STEPS_DIR/0.md" "$STEPS_DIR/1.md" "$STEPS_DIR/2.md")"
expect_contains "AGREE.2 the grammar reads steps 0-2: steps/2.md promises the prototype dispatch" \
  "kind:prototype" "$AP_PROMISED"
expect_eq "AGREE.3 every dispatch steps 0-2 promise is one the wall admits before approval" \
  "" "$(ap_outside "$AP_PROMISED" "$AP_ADMITTED")"

# THE PLANT: a scratch copy of steps/2.md promising a senior-implementor at Step 2.
AP_SCRATCH="$SANDBOX/ap-steps"; mkdir -p "$AP_SCRATCH"
cp "$STEPS_DIR/2.md" "$AP_SCRATCH/2.md"
printf '\nAt Step 2 a `bionic:senior-implementor` is dispatched to build the prototype.\n' >> "$AP_SCRATCH/2.md"
AP_PLANTED="$(ap_promised "$STEPS_DIR/0.md" "$STEPS_DIR/1.md" "$AP_SCRATCH/2.md")"
expect_contains "AGREE.4 the planted sentence is read as a promise of the writer role" \
  "bionic:senior-implementor" "$AP_PLANTED"
expect_eq "AGREE.4b …and the agreement fails, naming it" "bionic:senior-implementor" \
  "$(ap_outside "$AP_PLANTED" "$AP_ADMITTED")"
cp "$STEPS_DIR/2.md" "$AP_SCRATCH/2b.md"
printf '\nThe design interview dispatches an implementor to try the shape.\n' >> "$AP_SCRATCH/2b.md"
expect_eq "AGREE.4c a bare role name in a dispatch sentence is a promise too" "bionic:implementor" \
  "$(ap_outside "$(ap_promised "$AP_SCRATCH/2b.md")" "$AP_ADMITTED")"
cp "$STEPS_DIR/2.md" "$AP_SCRATCH/2c.md"
printf '\nThe implementor writes nothing before approval.\n' >> "$AP_SCRATCH/2c.md"
expect_eq "AGREE.4d a role named in a sentence with no dispatch in it promises nothing" "" \
  "$(ap_outside "$(ap_promised "$AP_SCRATCH/2c.md")" "$AP_ADMITTED")"
expect_contains "AGREE.4d …while the same file's prototype promise is still read" "kind:prototype" \
  "$(ap_promised "$AP_SCRATCH/2c.md")"
cp "$STEPS_DIR/2.md" "$AP_SCRATCH/2d.md"
printf '\nBefore approval dispatch-preflight refuses every writer-class dispatch (implementor, senior-implementor).\n' >> "$AP_SCRATCH/2d.md"
printf 'The model of every tier (implementor, critic) is read from the dispatched-task ledger.\n' >> "$AP_SCRATCH/2d.md"
expect_eq "AGREE.4e a refusal clause, and a compound of the word, promise nothing" "" \
  "$(ap_outside "$(ap_promised "$AP_SCRATCH/2d.md")" "$AP_ADMITTED")"
expect_contains "AGREE.4e …while the same file's prototype promise is still read" "kind:prototype" \
  "$(ap_promised "$AP_SCRATCH/2d.md")"
cp "$STEPS_DIR/2.md" "$AP_SCRATCH/2e.md"
printf '\nThe walk is ruled; then a senior-implementor is dispatched to try it.\n' >> "$AP_SCRATCH/2e.md"
expect_eq "AGREE.4f …while a promise in the next clause of the same sentence is still read" \
  "bionic:senior-implementor" "$(ap_outside "$(ap_promised "$AP_SCRATCH/2e.md")" "$AP_ADMITTED")"

section "§PROTOTYPE — a confined prototype is admitted before approval and owns no row (REQ-13 AC-13.2)"
#
# THE CONFINEMENT RULE. A brief whose `Kind:` line is `prototype` is admitted before `approved-by:`
# when every `Files:` path sits under the docs root's record/ or under the tree its
# `Throwaway tree:` line names, and no path is one git tracks at the head. The tree is one
# `spawn-worktree.sh create --for <name>` made for this dispatch: a linked worktree whose marker
# (lib/worktree.sh `worktree_mark`, the writer `create --for` calls) holds the agent's name. A
# prototype owns no plan row: it is admitted with no `Row:`, and a `Row:` on one is refused. A
# writer brief without the kind is refused before approval, as before.
#
# FIXTURES: make_repo's run, its log at step 2 with no approval; a linked tree
# under .worktrees/ marked for the agent. README.md is tracked at the head.
#
# fails-when: a confined prototype is refused before approval; one is admitted that names a
# tracked path, a path outside both places, a tree not made for it, or a Row:.
pt_unapprove() {  # <repo> — the bound run at Step 2, its log holding no approval
  printf 'run/v1|ev=step|n=%s|at=2026-09-07T19:0%s:00Z\n' 1 1 2 2 > "$1/.bionic/docs/record/wave-01-test/run.log"
}
pt_tree() {  # <repo> <tree name> <marker name> -> a linked tree under .worktrees/, marked
  local t="$1/.worktrees/$2"
  git -C "$1" worktree add -q -b "proto/$2" "$t" >/dev/null 2>&1 || return 1
  ( . "$DP5_LIB/worktree.sh" >/dev/null 2>&1; worktree_mark "$t" "$3" ) || return 1
  printf '%s' "$t"
}
pt_brief() {  # <Files span> [<extra line>...] — a prototype brief with its tree line
  printf 'Your task: answer the design question with a throwaway.\nKind: prototype\n'
  printf 'Throwaway tree: .worktrees/w99-proto\n'
  printf 'Expected artifact: .bionic/docs/record/w99-proto.md\nExpected duration: ~20 minutes.\n'
  printf 'Progress artifact: .bionic/docs/record/w99-proto.progress.md\nSuites: none\n'
  printf 'Files: %s' "$1"; shift
  local l; for l in "$@"; do printf '\n%s' "$l"; done
}
PT_OK_FILES='.bionic/docs/record/w99-proto.md, .bionic/docs/record/w99-proto.progress.md, .worktrees/w99-proto/lib/try.sh'
pt_gate() {  # <repo> <brief> [<name>] [<role>]
  run_gate "$(mk_agent_payload "$SID_A" "$1" "$2" "${3:-w99-proto}" "claude-sonnet-5" "$S5_LIVE_TRANSCRIPT" \
    "${4:-bionic:senior-implementor}")"
}
pt_repo() {  # <name> -> an unapproved Step-2 fixture with the tree made for w99-proto
  local r; r=$(make_repo "$1" yes) || return 1
  write_attestation "$r" "$SID_A"
  pt_unapprove "$r"
  pt_tree "$r" w99-proto w99-proto >/dev/null || return 1
  printf '%s' "$r"
}

REPO=$(pt_repo rpt1)
expect_eq "PT.0 precondition: the run is at step 2 and approved nowhere" "n=2|1" \
  "$(bash "$DP5_LIB/../reader.sh" "$(pf_plan_path "$REPO")" step | head -1)|$(bash "$DP5_LIB/../reader.sh" "$(pf_plan_path "$REPO")" approved step3; echo $?)"
expect_true "PT.0b precondition: the throwaway tree is a linked worktree" test -f "$REPO/.worktrees/w99-proto/.git"
expect_eq "PT.0c precondition: …marked for the agent" "w99-proto" \
  "$( ( . "$DP5_LIB/worktree.sh" >/dev/null 2>&1; worktree_marker "$REPO/.worktrees/w99-proto" ) )"
expect_eq "PT.0d precondition: README.md is tracked at the head" "README.md" "$(git -C "$REPO" ls-files -- README.md)"

# --- PT.1: the confined prototype is admitted before approval, with no Row: ---
pt_gate "$REPO" "$(pt_brief "$PT_OK_FILES")"
expect_eq "PT.1 AC-13.2 a confined Kind: prototype brief is admitted before approved-by:" "allow" "$GATE_VERDICT"
expect_absent "PT.1b …with no word of approval" "unapproved" "$GATE_ERR$GATE_VERR"
expect_eq "PT.1c …and it is journalled, a launch like any other: one live launch line" "1" "$(roster_rows "$(roster_path "$REPO" "$SID_A")")"
# RECORD FIRST: a prototype is recorded `launching` before it is confined-and-admitted `intended`, like any launch.
expect_eq "PT.1d …recorded launching, then admitted intended, in that order" "launching intended" "$(roster_statuses "$(roster_path "$REPO" "$SID_A")")"

# --- PT.2: THE CONTROL — the same brief without the kind is a writer, refused before approval ---
REPO=$(pt_repo rpt2)
pt_gate "$REPO" "$(pt_brief "$PT_OK_FILES" | /usr/bin/grep -v '^Kind:')"
expect_eq "PT.2 control: the same brief with no Kind: line is refused before approval" "deny" "$GATE_VERDICT"

# --- PT.3: one tracked path refuses, naming it ---
REPO=$(pt_repo rpt3)
pt_gate "$REPO" "$(pt_brief "$PT_OK_FILES, README.md")"
expect_eq "PT.3 AC-13.2 a prototype naming one tracked path is refused" "deny" "$GATE_VERDICT"
expect_contains "PT.3b …the line names the path as tracked" "README.md is tracked" "$GATE_ERR"

# --- PT.4: a tracked record is tracked too ---
REPO=$(pt_repo rpt4)
mkdir -p "$REPO/.bionic/docs/record"; printf 'kept\n' > "$REPO/.bionic/docs/record/kept.md"
git -C "$REPO" add -f .bionic/docs/record/kept.md && git -C "$REPO" commit -qm kept 2>/dev/null
expect_eq "PT.4 precondition: the record is tracked" ".bionic/docs/record/kept.md" \
  "$(git -C "$REPO" ls-files -- .bionic/docs/record/kept.md)"
pt_gate "$REPO" "$(pt_brief "$PT_OK_FILES, .bionic/docs/record/kept.md")"
expect_eq "PT.4b a prototype naming a tracked record is refused" "deny" "$GATE_VERDICT"
expect_contains "PT.4c …naming it" ".bionic/docs/record/kept.md is tracked" "$GATE_VERR"

# --- PT.5: a path outside both places refuses ---
REPO=$(pt_repo rpt5)
pt_gate "$REPO" "$(pt_brief "$PT_OK_FILES, lib/new.sh")"
expect_eq "PT.5 a prototype naming an untracked path outside record/ and its tree is refused" "deny" "$GATE_VERDICT"
expect_contains "PT.5b …naming it as outside both" "lib/new.sh is outside both" "$GATE_VERR"

# --- PT.6: a Row: on a prototype refuses ---
REPO=$(pt_repo rpt6)
pt_gate "$REPO" "$(pt_brief "$PT_OK_FILES" 'Row: T1')"
expect_eq "PT.6 AC-13.2 a prototype brief carrying Row: is refused" "deny" "$GATE_VERDICT"

# --- PT.7: a tree not made for this dispatch refuses ---
REPO=$(make_repo rpt7 yes); write_attestation "$REPO" "$SID_A"; pt_unapprove "$REPO"
pt_tree "$REPO" w99-proto w99-other >/dev/null
pt_gate "$REPO" "$(pt_brief "$PT_OK_FILES")"
expect_eq "PT.7 a throwaway tree marked for another agent is refused" "deny" "$GATE_VERDICT"
expect_contains "PT.7b …naming the tree and the name its marker holds" "w99-other" "$GATE_VERR"
REPO=$(make_repo rpt7b yes); write_attestation "$REPO" "$SID_A"; pt_unapprove "$REPO"
mkdir -p "$REPO/.worktrees/w99-proto"
pt_gate "$REPO" "$(pt_brief "$PT_OK_FILES")"
expect_eq "PT.7c a throwaway tree that is no linked worktree is refused" "deny" "$GATE_VERDICT"
expect_contains "PT.7d …as a tree spawn-worktree did not make" "throwaway tree" "$GATE_ERR"

# --- PT.8: with no Throwaway tree: line, only record/ paths are confined ---
REPO=$(pt_repo rpt8)
pt_gate "$REPO" "$(pt_brief '.bionic/docs/record/w99-proto.md, .bionic/docs/record/w99-proto.progress.md' | /usr/bin/grep -v '^Throwaway tree:')"
expect_eq "PT.8 a prototype writing only under record/ needs no tree, and is admitted" "allow" "$GATE_VERDICT"
REPO=$(pt_repo rpt8b)
pt_gate "$REPO" "$(pt_brief "$PT_OK_FILES" | /usr/bin/grep -v '^Throwaway tree:')"
expect_eq "PT.8b …and a tree path with no Throwaway tree: line is outside both" "deny" "$GATE_VERDICT"
expect_contains "PT.8c …naming it" ".worktrees/w99-proto/lib/try.sh is outside both" "$GATE_VERR"

# --- PT.9: the confinement holds after approval too: what it may write decides, not when ---
REPO=$(make_repo rpt9 yes); write_attestation "$REPO" "$SID_A"; pt_tree "$REPO" w99-proto w99-proto >/dev/null
expect_status "PT.9 precondition: this run is approved" 0 "$(bash "$DP5_LIB/../reader.sh" "$(pf_plan_path "$REPO")" approved step3; echo $?)"
pt_gate "$REPO" "$(pt_brief "$PT_OK_FILES, README.md")"
expect_eq "PT.9b a prototype naming a tracked path is refused on an approved plan" "deny" "$GATE_VERDICT"
expect_contains "PT.9c …naming it" "README.md is tracked" "$GATE_ERR"

# --- PT.10: the evidence gate still refuses a criterion naming a prototype row (its existing arm) ---
# Driven as it stands (lib/walls.sh validate_prototype_no_matrix_row): a run at 15 at Step 4 whose
# `## Tasks` names T12 `kind: prototype` and whose `## Eval design` Task cell for its criterion names T12. The
# control repoints that cell at the build row T13 and changes nothing else.
EG_GATE="${BIONIC_HOOKS_DIR}/bash-walls.sh"   # the evidence gate is a wall of bash-walls.sh
PT_EG_SID="5d4c3b2a-9e8f-4a76-8b1c-2d3e4f506172"
pt_eg_plan() {  # <dir> <the criterion's task> -> writes the plan and its run's log, echoes the plan's path
  local p="$1/.bionic/docs/plans/epic-99-x/wave-01-x.plan.md" n
  mkdir -p "${p%/*}" "$1/.bionic/docs/record/wave-01-x" "$1/.bionic/tmp" "$1/.claude/plans"
  printf 'generic fixture proof\n' > "$1/.bionic/docs/record/generic-evidence.md"
  cat > "$p" <<EOF
---
governing-skill: canonical-sdlc
canonical_sdlc_version: 15
intent: build
rigor: double
scale: wave
deploy_target: none
use_worktree: false
has_ui: true
walk: exempt
working-branch: wave/01-x
base-sha: abc1234
---
## Tasks

| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
| T12 | 4 | prototype | E1: refusal wording (attended) | — | 30 | E1 | record/x.md | — |
| T13 | 4 | build | E1: hooks migrated | T12 | 60 | E1 | hooks/*.sh | — |

## Test design

| Requirement | Approach | Criterion | Test type | Test | Fails when | Task |
|---|---|---|---|---|---|---|
| E1 | the wording, read | AC-1 | static | \`tests/a.test.sh\` | the wording is untested | $2 |
EOF
  for n in 1 2 3 4; do printf 'run/v1|ev=step|n=%s|at=2026-09-07T19:0%s:00Z\n' "$n" "$n"; done > "$1/.bionic/docs/record/wave-01-x/run.log"
  printf 'run/v1|ev=approval|key=step3|by=dana|said=Ok, amazing! Approved.|at=2026-09-07T19:05:00Z\n' >> "$1/.bionic/docs/record/wave-01-x/run.log"
  printf '%s' "$p"
}
pt_eg_run() {  # <dir> -> PT_EG_RC and PT_EG_ERR (the verbose stream) for a `git commit` there
  local in
  : > "$1/.bionic/tmp/engaged-$PT_EG_SID.state"
  bound_marker "$1" "$PT_EG_SID" "$1/.bionic/docs/plans/epic-99-x/wave-01-x.plan.md"
  in=$(jq -n --arg c 'git commit -m "x"' --arg cwd "$1" --arg s "$PT_EG_SID" \
         '{session_id: $s, tool_input: {command: $c}, cwd: $cwd}')
  PT_EG_ERR=$(HOME="$1" CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$PT_EG_SID" BIONIC_WALL_VERBOSE=1 \
    bash "$EG_GATE" <<< "$in" 2>&1 >/dev/null)
  PT_EG_RC=$?
}
PT_EG1="$SANDBOX/pt-eg1"; mkdir -p "$PT_EG1"
pt_eg_plan "$PT_EG1" T12 >/dev/null
pt_eg_run "$PT_EG1"
expect_status "PT.10 AC-13.2 a criterion naming the prototype row is refused by the evidence gate" "2" "$PT_EG_RC"
expect_contains "PT.10b …for the prototype, naming the Task cell to repoint" "repoint the Task cell of 'AC-1'" "$PT_EG_ERR"
PT_EG2="$SANDBOX/pt-eg2"; mkdir -p "$PT_EG2"
pt_eg_plan "$PT_EG2" T13 >/dev/null
pt_eg_run "$PT_EG2"
expect_status "PT.10c control: the same AC pointed at the build row is admitted" "0" "$PT_EG_RC"
expect_absent "PT.10d …with no word of the prototype" "kind: prototype" "$PT_EG_ERR"


section "§LANDS-CMD — Lands-on: may name a backticked command its Re-executes: declares (wave-39 T20; D20, REQ-14 AC-14.3)"
#
# A row whose tests are not shell suites (jest, Playwright) declares its runs under `Re-executes:`, and its
# `Lands-on:` names one of them in backticks. The lift writes the command as ONE lands_on= entry: backticks around
# its text with `%`, blank, tab, `,`, `|`, `/`, `*`, `?` and `[` percent-encoded (lib/suite.sh `lands_cmd`), so
# every lands_on= reader (a comma or blank split, the roster's `|` fold, a `${s##*/}` file-name cut) keeps it
# whole, and `bionic_lands_cmd` gives the command back.
# FIXTURES: make_repo's approved, bound plan with a `## Tasks` row T23; its tree holds lib/widget.sh, read by
# tests/widget.test.sh. The brief is BRIEF_FULL's contract with Files:,
# Suites:, Re-executes: and Lands-on: lines. SYNTHESIZED.
# fails-when: a declared command on Lands-on: is refused, or the row's lands_on= does not give the declared
# command back byte for byte.
lc_gate() {  # <repo tag> <Lands-on line> [<Re-executes line>] -> GATE_*, LC_ROW
  REPO=$(make_repo "$1" yes); write_attestation "$REPO" "$SID_A"
  pf_tasks "$REPO" '| T23 | 4 | build | the widget | — | 30 | REQ-1 | a.sh | — |'
  mkdir -p "$REPO/payload/scripts/lib" "$REPO/tests"
  printf 'the widget\n' > "$REPO/payload/scripts/lib/widget.sh"
  printf '#!/bin/bash\nbash "$REPO/payload/scripts/lib/widget.sh"\n' > "$REPO/tests/widget.test.sh"
  git -C "$REPO" add payload tests >/dev/null 2>&1 && git -C "$REPO" commit -qm "a suite that reads the widget" >/dev/null 2>&1
  run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$(as_brief "$REPO" T23 w99-T23 "$(printf '%s\nFiles: payload/scripts/lib/widget.sh\n%s\n%s' \
    "$BRIEF_FULL" "${3-Re-executes: \`npx jest --testPathPatterns 'w(a|b)'\`}" "$2")")" w99-T23 claude-sonnet-5 "$S5_LIVE_TRANSCRIPT" implementor)"
  LC_ROW=$(roster_nth_row "$(roster_path "$REPO" "$SID_A")" 1)
}
LC_CMD="npx jest --testPathPatterns 'w(a|b)'"
LC_TOK="\`npx%20jest%20--testPathPatterns%20'w(a%7Cb)'\`"

LC_LIFT="$( . "$DP5_LIB/brief.sh" 2>/dev/null
  brief_field "$(brief_contract "Lands-on: widget, \`$LC_CMD\`, tests/x.test.sh")" lands_on)"
expect_eq "LC.0 the lift writes a backticked command as one encoded entry, in its place among the suites" \
  "widget.test.sh,${LC_TOK},tests/x.test.sh" "$LC_LIFT"
expect_eq "LC.0b …which lib/suite.sh gives back as the command, and which is no suite name" \
  "${LC_CMD}|no" \
  "$( . "$DP5_LIB/suite.sh"; printf '%s|' "$(bionic_lands_cmd "$LC_TOK")"; bionic_lands_cmd widget.test.sh >/dev/null && echo yes || echo no)"

lc_gate lc1 "Lands-on: widget, \`$LC_CMD\`"
expect_eq "LC.1 AC-14.3 a Lands-on: naming a backticked Re-executes: command beside its suite is admitted by both arms" \
  "allow" "$GATE_VERDICT"
expect_eq "LC.1b …the row carries the command as its one encoded entry" \
  "widget.test.sh,${LC_TOK}" "$(roster_field "$LC_ROW" lands_on)"
expect_eq "LC.1c …which gives back the declared command byte for byte, its pipe kept" \
  "$LC_CMD" "$( . "$DP5_LIB/suite.sh"; bionic_lands_cmd "$(roster_field "$LC_ROW" lands_on | cut -d, -f2)")"

section "§WAIVER-NONE — \`Deliverable-waiver: none\` is no waiver, so a declared artifact is no conflict"
# A brief that waives nothing may still carry the scaffold's `Deliverable-waiver:` line with the word `none`. Read as a
# reason, it rode the row beside the declared artifact, and the sweeper reported the pair as a contradiction.
# FIXTURES: make_repo's bound plan; BRIEF_FULL's contract (a declared artifact) with one waiver line; the sweeper's
# verdict asked of the journalled row, as the stop gate asks it. SYNTHESIZED.
wn_gate() {  # <repo tag> <waiver line> -> GATE_*, WN_ROW, WN_VERDICT
  REPO=$(make_repo "$1" yes); write_attestation "$REPO" "$SID_A"
  run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$(printf '%s\n%s' "$BRIEF_FULL" "$2")" w99-wn)"
  WN_ROW=$(roster_nth_row "$(roster_path "$REPO" "$SID_A")" 1)
  WN_VERDICT="$(cd "$REPO" && CLAUDE_CODE_SESSION_ID="$SID_A" bash "$BIONIC_HOOKS_DIR/session-sweeper.sh" verdict w99-wn 2>&1)"
}
wn_gate wn1 'Deliverable-waiver: the answer is the report itself'
expect_contains "WN.1b …and the sweeper reports the contradiction" "waiver disregarded" "$WN_VERDICT"
wn_gate wn2 'Deliverable-waiver: none'
expect_eq "WN.2 AC-20.4 Deliverable-waiver: none is no waiver: the row carries the artifact and no waiver" \
  "allow|.bionic/docs/record/w99-widget.txt|" "$GATE_VERDICT|$(roster_field "$WN_ROW" deliverable)|$(roster_field "$WN_ROW" waiver)"
expect_contains "WN.2b …the sweeper judges the row" "w99-wn" "$WN_VERDICT"
expect_absent "WN.2c AC-20.4 …and reports no conflict" "waiver disregarded" "$WN_VERDICT"

section "§LANDS-NONE — Lands-on: none is admitted only for Files the prose list holds (AC-2.3)"
#
# A row that lands on no suite is proved by the whole run at its commit alone, which only a path no suite reads can wait
# for. The wall asks the prose list (lib/prose.sh, the one the judge reads) of every path the brief's Files: names, once per
# dispatch, and refuses the first that is not on it, naming it; the fix is to name the suites that read it or to list it
# under prose: in .bionic/config.yaml.
# FIXTURES: make_repo's approved, bound plan with a `## Tasks` row T23, BRIEF_FULL's contract with Files: and Lands-on: lines
# (SYNTHESIZED); a `prose:` line written to the fixture's .bionic/config.yaml where the case names one.
ln_gate() {  # <repo tag> <Files value> <prose: line or ''> -> GATE_*, LN_ROW
  REPO=$(make_repo "$1" yes); write_attestation "$REPO" "$SID_A"
  pf_tasks "$REPO" '| T23 | 4 | build | the notes | — | 30 | REQ-1 | a.sh | — |'
  [ -z "$3" ] || printf '%s\n' "$3" > "$REPO/.bionic/config.yaml"
  run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$(as_brief "$REPO" T23 w99-T23 "$(printf '%s\nFiles: %s\nLands-on: none the row'"'"'s Files are prose' "$BRIEF_FULL" "$2")")" w99-T23 claude-sonnet-5 "$S5_LIVE_TRANSCRIPT" implementor)"
  LN_ROW=$(roster_nth_row "$(roster_path "$REPO" "$SID_A")" 1)   # the live launch line, bookkeeping filtered out
  # RECORD FIRST: the launch is recorded `launching` before Lands-on is judged (hooks/dispatch-preflight.sh THE
  # RECORD), so a refusal reads `launching refused` here and an admit `launching intended`; LN_ROW stays empty on a
  # refusal.
  LN_STAT=$(roster_statuses "$(roster_path "$REPO" "$SID_A")")
  LN_CLOSED=$(roster_refusal_closed "$(roster_path "$REPO" "$SID_A")")
}
ln_first() { printf '%s\n' "$GATE_ERR" | grep -m1 'bionic: dispatch refused'; }
LN_FACT="Lands-on: none on a row whose Files name scripts/perf/README.md, which is not prose"

ln_gate ln1 scripts/perf/README.md ''
expect_eq "LN.1 AC-2.3 Lands-on: none on a row whose Files name scripts/perf/README.md, not on the prose list: refused" "deny" "$GATE_VERDICT"
expect_contains "LN.1b …its line names the path whole and the exit" "dispatch refused — Lands-on: none, not prose: scripts/perf/README.md (add suites or prose:)" "$(ln_first)"
expect_contains "LN.1c …the whole fact names the path and that it is not prose" "$LN_FACT" "$GATE_VERR"
expect_contains "LN.1d …and says why: only a whole run at its commit proves it" "only a whole run at its commit proves it" "$GATE_VERR"
expect_contains "LN.1e …and both exits: the suites that read it, or the prose: entry in the config" \
  "name the suites that read it in Lands-on:, or list it under prose: in .bionic/config.yaml" "$GATE_VERR"
expect_eq "LN.1f …its first line at most 100 columns" "ok" \
  "$([ "$(bionic_cols "$(ln_first)")" -le 100 ] && echo ok || echo "wide:$(bionic_cols "$(ln_first)")")"
expect_eq "LN.1g …no live row, and the launch is recorded then closed: every launching matched by its refused" "|closed" "$LN_ROW|$LN_CLOSED"

ln_gate ln2 scripts/perf/README.md 'prose: scripts/perf/'
expect_eq "LN.2 AC-2.3 the same brief with prose: scripts/perf/ in the fixture's config: admitted" "allow" "$GATE_VERDICT"
expect_eq "LN.2b …the row carries lands_on=none" "none" "$(roster_field "$LN_ROW" lands_on)"
expect_eq "LN.2c …recorded launching, then admitted intended, in that order" "launching intended" "$LN_STAT"

ln_gate ln3 CHANGELOG.md ''
expect_eq "LN.3 AC-2.3 Files all on the built-in list (CHANGELOG.md): admitted with no prose: entry" "allow" "$GATE_VERDICT"

ln_gate ln4 'CHANGELOG.md, scripts/perf/README.md' 'prose: docs/'
expect_eq "LN.4 a second Files path off the list (a prose: entry that does not hold it): refused" "deny" "$GATE_VERDICT"
expect_contains "LN.4b …naming that path, not the first one" "Files name scripts/perf/README.md, which is not prose" "$GATE_VERR"

# The wall asks the same list the judge does, which holds the tracked docs home and the docs root as dir/ entries.
ln_gate ln5 docs/adrs/adr-999-x.md ''
expect_eq "LN.5 a Files path under the tracked docs home (docs/adrs/…): admitted, as the judge excuses its commit" "allow" "$GATE_VERDICT"
ln_gate ln6 notes-home/records/x.md 'docs-root: notes-home'
expect_eq "LN.6 a Files path under a docs-root: set off the default: admitted" "allow" "$GATE_VERDICT"

section "§DEBT-ONCE — an admitted launch asks the debt verb once for every concept its Files touch"
#
# A brief whose Files: cover a site of a debt the run holds unburned carries one advisory line per item,
# `debt: <concept> <kind> touches <n> — burn it in this row or say why not`, and each item's touches go up by one
# through the debt's one writer, `session-poker.sh debt touched`, a process that reads the run whole. So the wall
# starts it once, naming every concept the brief touches, however many.
# FIXTURES: make_repo's approved, bound plan with two build rows; nine debts of nine concepts written to its run's log
# by the verb's own `debt add` over a record of nine debt: lines sited at notes/c<i>.md:1; a brief binding the first
# row whose Files: name the nine notes, and for the second launch the same brief binding the second row, admitted with
# Lands-on: none by the fixture's `prose: notes/`. SYNTHESIZED.
# THE COUNT: BASH_ENV names a prelude every bash the drive starts reads. In a `session-poker.sh debt touched` process
# alone (known by its command line: bash 3.2 gives the prelude no $0 or arguments of the script) it writes one `call`
# line and exports BIONIC_COUNT as the same file, so the verb and every process it starts count their own reads. A read
# of the run is a `log reader_events` line: lib/reader.sh `reader_events` is the one place the run's log is read, and
# it counts itself there, whichever path asked, a held command's fold or none. A fold's second pass, over the events it
# already holds, goes through a stand-in that counts nothing.
# fails-when: nine concepts start the verb more than once, or it reads the run more than once; the advisory loses an
# item or its count; a second launch is advised at the counts from before the first.
DO_N=9
DO_PRE="$SANDBOX/do-prelude.sh"
cat > "$DO_PRE" <<'DO_PRELUDE'
case "$(ps -o args= -p $$ 2>/dev/null)" in
  *"/session-poker.sh debt touched "*) printf 'call\n' >> "$DO_TRACE"; BIONIC_COUNT="$DO_TRACE"; export BIONIC_COUNT ;;
esac
DO_PRELUDE
do_repo() {  # <repo tag> -> REPO, its run holding DO_N untouched debts of DO_N concepts
  REPO=$(make_repo "$1" yes); write_attestation "$REPO" "$SID_A"
  pf_tasks "$REPO" '| T23 | 4 | build | the notes | — | 30 | REQ-1 | a.sh | — |' '| T24 | 4 | build | the notes again | — | 30 | REQ-1 | a.sh | — |'
  printf 'prose: notes/\n' > "$REPO/.bionic/config.yaml"
  seq 1 "$DO_N" | awk '{ print "debt: duplicate c" $1 " notes/c" $1 ".md:1" }' > "$REPO/.bionic/docs/record/wave-01-test/do-debts.md"
  (cd "$REPO" && bash "$BIONIC_HOOKS_DIR/session-poker.sh" debt add record/wave-01-test/do-debts.md "$(pf_plan_path "$REPO")" >/dev/null 2>&1)
}
do_gate() {  # [<extra jq filter>] [<role>], the brief binding the row DO_ROW names (the first) as w99-<row> -> GATE_*, DO_CALLS, DO_READS, DO_SAID (the advisory's debt lines)
  DO_TRACE="$SANDBOX/do-trace.$RANDOM"; : > "$DO_TRACE"
  GATE_ENV="BASH_ENV=$DO_PRE DO_TRACE=$DO_TRACE" run_gate "$(mk_agent_payload "$SID_A" "$REPO" "$(as_brief "$REPO" "${DO_ROW:-T23}" "w99-${DO_ROW:-T23}" \
    "$(printf '%s\nFiles: %s\nLands-on: none the notes are prose' "$BRIEF_FULL" "$(seq 1 "$DO_N" | awk '{ printf "%snotes/c%s.md", (NR > 1 ? ", " : ""), $1 }')")")" \
    "w99-${DO_ROW:-T23}" claude-sonnet-5 "$S5_LIVE_TRANSCRIPT" "${2:-implementor}" | jq -c "${1:-.}")"
  DO_CALLS="$(/usr/bin/grep -c '^call$' "$DO_TRACE")"
  DO_READS="$(/usr/bin/grep -c -x 'log reader_events' "$DO_TRACE")"
  DO_SAID="$(printf '%s' "$GATE_OUT" | jq -r '.hookSpecificOutput.additionalContext // ""' 2>/dev/null | /usr/bin/grep '^debt: ')"
}
do_touches() {  # -> each debt as <concept>=<touches>, in the run's order
  (cd "$REPO" && bash "$BIONIC_HOOKS_DIR/session-poker.sh" debt list "$(pf_plan_path "$REPO")" 2>/dev/null) \
    | awk '{ for (i = 1; i <= NF; i++) if ($i ~ /^touches=/) printf "%s%s=%s", (NR > 1 ? " " : ""), $1, substr($i, 9) }'
}
do_want() { seq 1 "$DO_N" | awk -v t="$1" '{ printf "%sc%s=%s", (NR > 1 ? " " : ""), $1, t }'; }
do_lines() { seq 1 "$DO_N" | awk -v t="$1" '{ print "debt: c" $1 " duplicate touches " t " — burn it in this row or say why not" }'; }
DO_LINES="$(do_lines 1)"

do_repo rdo1
expect_eq "DO.0 precondition: the run holds nine debts of nine concepts, none touched" "$(do_want 0)" "$(do_touches)"
do_gate
echo "      (DO counts: $DO_CALLS calls of debt touched, $DO_READS reads of the run, for $DO_N concepts)"
expect_eq "DO.1 the brief touching nine concepts is admitted" "allow" "$GATE_VERDICT"
expect_eq "DO.2 …and the wall starts the debt verb once for all nine" "1" "$DO_CALLS"
expect_eq "DO.3 …which reads the run once" "1" "$DO_READS"
expect_eq "DO.4 …each item touched once" "$(do_want 1)" "$(do_touches)"
expect_eq "DO.5 …and the advisory carries one line per item, at its new count, in its words" \
  "$DO_LINES" "$DO_SAID"
# A second row whose Files name the same nine, launched while the first is in flight: the first launch's touches moved
# every count, so an answer taken from before it is told apart.
DO_ROW=T24 do_gate
expect_eq "DO.6 a second launch over the same nine, row T24's, is advised at the counts the first one left, each one up" \
  "$(do_lines 2)" "$DO_SAID"
expect_eq "DO.6b …the run holds each touched twice, in one call that reads the run once" \
  "$(do_want 2)|1|1" "$(do_touches)|$DO_CALLS|$DO_READS"

section "§DEBT-ADMITTED — a touch is written only for a launch the wall admits"
#
# The touch is written past the wall's last refusal, so a launch refused after the debt arm's read leaves every count
# as it was: here by the roster's own two refusals, a roster that is a link and one that cannot be appended to. A launch
# admitted with no row (a read-only role from inside an agent) is still a launch, and touches.
# FIXTURES: §DEBT-ONCE's run and brief; the roster a link to a sandbox file, or a file with no write bit; for the nested
# launch, the payload given an agent_id and the role bionic:researcher. SYNTHESIZED.
# fails-when: a refused launch moves a count; an admitted one, with a row or without, does not touch.
do_repo rda1
ln -s "$SANDBOX/rda1-elsewhere" "$(roster_path "$REPO" "$SID_A")"
do_gate
expect_eq "DA.1 a launch the roster's link refuses, past the debt arm's read: refused, by the link" "deny|symbolic link" \
  "$GATE_VERDICT|$(printf '%s' "$GATE_ERR$GATE_REASON" | /usr/bin/grep -o 'symbolic link' | head -1)"
expect_eq "DA.1b …and no count moved" "$(do_want 0)" "$(do_touches)"
do_repo rda2
printf '# roster\n' > "$(roster_path "$REPO" "$SID_A")"; chmod 400 "$(roster_path "$REPO" "$SID_A")"
do_gate
expect_eq "DA.2 a launch whose roster cannot be appended to: refused, as unwritable" "deny|cannot be written" \
  "$GATE_VERDICT|$(printf '%s' "$GATE_ERR$GATE_REASON" | /usr/bin/grep -o 'cannot be written' | head -1)"
expect_eq "DA.2b …and no count moved" "$(do_want 0)" "$(do_touches)"
chmod 600 "$(roster_path "$REPO" "$SID_A")"
do_repo rda3
do_gate '. + {agent_id: "a7f3c2e1"}' bionic:researcher
expect_eq "DA.3 a read-only role launched from inside an agent: admitted with no row" "allow|0" \
  "$GATE_VERDICT|$(roster_rows "$(roster_path "$REPO" "$SID_A")")"
expect_eq "DA.3b …its items touched once, in one call" "$(do_want 1)|1" "$(do_touches)|$DO_CALLS"
expect_eq "DA.3c …and advised at their new counts" "$DO_LINES" "$DO_SAID"

section "§START — the call start prints is admitted by the wall as printed, and names the role, the tree, the branch and the brief (REQ-14 AC-14.2)"
# FIXTURE: pf_repo's bound, approved run at Step 4 on its working branch, which its header names; one complex build
# row, the orchestrator's edit, sealed again. The call is the JSON start prints, put whole as an Agent payload's
# tool_input; the control takes the brief's line out of the same call.
# fails-when: the wall refuses the printed call, or it lacks the role, the tree, the branch or the brief.
ST_POKER="${BIONIC_HOOKS_DIR}/session-poker.sh"
st_world() {  # <tag> -> REPO, ST_P, ST_R, ST_OUT, ST_CALL: the fixture above, and what start T7 printed
  REPO=$(pf_repo "$1"); write_attestation "$REPO" "$SID_A"; ST_P="$(pf_plan_path "$REPO")"; ST_R="$(cd "$REPO" && pwd -P)"
  awk 'NR == 2 { print "working-branch: wave/99-test" } { print }' "$ST_P" > "$ST_P.t" && mv "$ST_P.t" "$ST_P"
  pf_tasks "$REPO" '| T7 | 4 | build | Start the row. One verb starts it. · complexity: complex | — | 30 | REQ-1 | lib/s.sh, tests/a.test.sh, .bionic/docs/record/wave-01-test/T7.md | record/wave-01-test/T7.md |'
  seal_fixture "$ST_P" "$REPO/.bionic/docs/record/wave-01-test/run.log"
  ST_OUT="$(cd "$REPO" && CLAUDE_CODE_SESSION_ID="$SID_A" bash "$ST_POKER" start T7 2>&1)"
  ST_CALL="$(printf '%s\n' "$ST_OUT" | sed -n 's/^poker: start — dispatch: //p')"
}
st_world rst1
st_in() { jq -n --arg s "$SID_A" --arg c "$REPO" --arg t "$S5_LIVE_TRANSCRIPT" --argjson i "$1" \
  '{session_id:$s, transcript_path:$t, cwd:$c, hook_event_name:"PreToolUse", tool_name:"Agent", tool_input:$i, tool_use_id:"toolu_start"}'; }
st_gate() { run_gate "$(st_in "$1")"; }  # <tool_input json>
expect_eq "ST.1 start prints the call, a JSON object (its output whole when not)" "object" "$(jq -r type <<< "$ST_CALL" 2>/dev/null || printf '%s' "$ST_OUT")"
expect_eq "ST.2 AC-14.2 the call names the role, and the brief on its prompt's first line" \
  "bionic:senior-implementor|.bionic/docs/record/wave-01-test/briefs/T7.md" "$(jq -r '.subagent_type + "|" + (.prompt | split("\n")[0])' <<< "$ST_CALL")"
expect_contains "ST.2b …the tree and the branch" "$ST_R/.worktrees/01-T7, branch wt/01-T7" "$(jq -r .prompt <<< "$ST_CALL")"
st_gate "$(jq '.prompt |= (split("\n")[1:] | join("\n"))' <<< "$ST_CALL")"
expect_eq "ST.3 control: the same call without its brief's line is refused" "deny" "$GATE_VERDICT"
expect_contains "ST.3b …as naming no brief file of its row" "the prompt names no brief file of row T7" "$GATE_REASON"
st_gate "$ST_CALL"
expect_eq "ST.4 AC-14.2 the wall admits the call as printed" "allow" "$GATE_VERDICT${GATE_REASON:+ — $GATE_REASON}"

# FIXTURE: the same run at double rigor, with rows that name no role: two review rows, one per role the rigor deals
# (adversarial and structure the critic's, evidence the auditor's), a doc row, and a build row whose task carries no
# complexity tag. Each start is refused before anything is made, and the retry it prints proposes the role that fits.
# fails-when: a review row is offered an implementor, a doc row anyone but the senior implementor, or the untagged build
# row anything but the implementor it was offered before.
REPO=$(pf_repo rst2); write_attestation "$REPO" "$SID_A"; ST_P="$(pf_plan_path "$REPO")"
awk 'NR == 2 { print "working-branch: wave/99-test" } { print }' "$ST_P" > "$ST_P.t" && mv "$ST_P.t" "$ST_P"
pf_tasks "$REPO" '| T7 | 4 | build | Start the row. One verb starts it. · complexity: complex | — | 30 | REQ-1 | lib/s.sh | record/wave-01-test/T7.md |' \
  '| T8 | 4 | build | No tag. Its task names no complexity. | — | 30 | REQ-1 | lib/t.sh | record/wave-01-test/T8.md |' \
  '| T9 | 6 | review | The critic reads. · questions: adversarial,structure | T7 | 30 | REQ-1 | .bionic/docs/record/wave-01-test/critic-adversarial.md | .bionic/docs/record/wave-01-test/critic-adversarial.md |' \
  '| T10 | 6 | review | The auditor reads. · questions: evidence | T7 | 30 | REQ-1 | .bionic/docs/record/wave-01-test/auditor-evidence.md | .bionic/docs/record/wave-01-test/auditor-evidence.md |' \
  '| T11 | 7 | doc | The pages. Two pages are trued. | T9 | 30 | REQ-1 | docs/a.md | record/wave-01-test/T11.md |'
seal_fixture "$ST_P" "$REPO/.bionic/docs/record/wave-01-test/run.log"
st_refused() {  # <id> -> <rc>|<the --role words the refusal prints, sorted, space-joined>
  local out rc
  out="$(cd "$REPO" && CLAUDE_CODE_SESSION_ID="$SID_A" bash "$ST_POKER" start "$1" 2>&1)"; rc=$?
  printf '%s|%s' "$rc" "$(printf '%s\n' "$out" | grep -o -- "start $1 --role [a-z:-]*" | sed 's/.* --role //' | sort -u | paste -sd' ' -)"
}
expect_eq "ST.5 a review row with no role, on the critic's questions, is refused and offered the critic" "1|bionic:critic" "$(st_refused T9)"
expect_eq "ST.6 a review row with no role, on the auditor's question, is refused and offered the auditor" "1|bionic:auditor" "$(st_refused T10)"
expect_eq "ST.7 a doc row with no role is refused and offered the senior implementor" "1|bionic:senior-implementor" "$(st_refused T11)"
expect_eq "ST.8 control: a build row with no complexity tag is refused and still offered the implementor" "1|bionic:implementor" "$(st_refused T8)"

section "§CUT-OFF — a wall cut off at its limit leaves the launch's row and its dispatch line, and the agent's ready finds them (REQ-4 AC-4.1)"
# FIXTURE: §START's world and the call start prints, driven once. The host cuts a wall off with TERM, which the wall
# makes exit 143. §DEBT-ONCE's seam, a BASH_ENV prelude, arms a DEBUG trap in the wall's own shell that sends it TERM
# at the first command of its watch wall, the first judging arm past the record: the wall dies inside its slow checks.
# The recorder is then handed the call's return, as the host admits the launch, and ready is run from the row's tree.
# fails-when: the row is written after the slow checks, so the cut wall leaves no row and ready is refused no-launch-row.
CO_AT="$(/usr/bin/grep -n '^# =* THE WATCH WALL$' "$GATE" | cut -d: -f1)"
CO_PRE="$SANDBOX/co-prelude.sh"
cat > "$CO_PRE" <<'CO_PRELUDE'
case "$(ps -o args= -p $$ 2>/dev/null)" in
  *"/dispatch-preflight.sh"*) trap '[ "${BASH_SOURCE[0]##*/}" = dispatch-preflight.sh ] && [ "$LINENO" -ge "$CO_AT" ] && { trap - DEBUG; kill -TERM $$; }' DEBUG ;;
esac
CO_PRELUDE
st_world rco1; CO_IN="$(st_in "$ST_CALL")"; CO_NAME="$(jq -r .name <<< "$ST_CALL")"; CO_TREE="$ST_R/.worktrees/01-T7"
CO_LOG="$REPO/.bionic/docs/record/wave-01-test/run.log"; CO_ROSTER="$(roster_path "$REPO" "$SID_A")"
printf '%s' "$CO_IN" | env BASH_ENV="$CO_PRE" CO_AT="$CO_AT" CLAUDE_CODE_SESSION_ID="$SID_A" bash "$GATE" >/dev/null 2>&1; CO_RC=$?
# ready's refusal and its reason, or QUEUED and the row. The drain lock is held by this shell,
# so an entry starts no drainer.
co_ready() { (cd "$CO_TREE" && CLAUDE_CODE_SESSION_ID="$SID_A" bash "$BIONIC_SCRIPTS_DIR/payload/scripts/spawn-worktree.sh" ready 2>&1) | grep -m1 -oE 'REFUSED reason=[a-z-]+|^QUEUED [^ ]+'; }
printf 'x\n' > "$CO_TREE/s.sh"; git -C "$CO_TREE" add s.sh; git -C "$CO_TREE" commit -qm s
mkdir -p "${CO_LOG%/*}/drain.lock"; printf '%s:\n' "$$" > "${CO_LOG%/*}/drain.lock/holder"
expect_eq "CO.1 the wall, cut at its watch wall (line ${CO_AT:-?}), exits by the host's signal" "143" "$CO_RC"
expect_eq "CO.2 …and leaves the launch's row, launching, not refused" "launching|1" \
  "$(roster_statuses "$CO_ROSTER")|$(/usr/bin/grep -c "|name=${CO_NAME}|" "$CO_ROSTER")"
expect_eq "CO.3 …and its dispatch line, not taken back" "1|0" \
  "$(/usr/bin/grep -c "^run/v1|ev=dispatch|.*|name=${CO_NAME}|" "$CO_LOG")|$(/usr/bin/grep -c "^run/v1|ev=cancel|.*|name=${CO_NAME}|" "$CO_LOG")"
expect_eq "CO.4 control: before the call's return, ready reads no launch line and is refused no-launch-row" "REFUSED reason=no-launch-row" "$(co_ready)"
jq -c '. + {hook_event_name:"PostToolUse", tool_response:{isAsync:true, status:"async_launched", agentId:"a0c0ffee1234"}}' <<< "$CO_IN" \
  | CLAUDE_CODE_SESSION_ID="$SID_A" bash "$BIONIC_HOOKS_DIR/execution-recorder.sh" >/dev/null 2>&1
expect_eq "CO.5 the recorder handed the return confirms the cut row" "launching intended confirmed" "$(roster_statuses "$CO_ROSTER")"
expect_eq "CO.6 …and ready for that agent reads its launch line: not refused, entered in the line" "QUEUED T7" "$(co_ready)"

finish
