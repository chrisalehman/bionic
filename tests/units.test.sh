#!/bin/bash
# tests/units.test.sh — payload/scripts/lib/units.sh: THE ONE READER OF `## Tasks`
# The contract three callers bind to (the evidence gate's ledger and prototype checks, the tick's FILL and the Step-3
# wall), so that none carries a parser of its own.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/regression-fixture.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
# A page at 15 opened to its Tasks table, with and without blank lines; u_log [<event> <second>…] -> a log at Step 4,
# the plan approved, then those events.
U_PAGE='---\ncanonical_sdlc_version: 15\n---\n## Tasks\n| id | step | kind | task | deps | size | serves | files | artifact |\n|---|---|---|---|---|---|---|---|---|\n'
U_PAGE_GAP='---\ncanonical_sdlc_version: 15\n---\n\n## Tasks\n\n| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n'
u_log() { printf 'run/v1|ev=%s|at=2026-11-01T00:00:0%s\n' 'step|n=4' 1Z 'approval|key=step3|by=me' 2Z "$@"; }

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
LIB="$REPO_ROOT/payload/scripts/lib/units.sh"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/units-test.XXXXXX")" && pwd -P)"
cleanup() { rm -rf "$SANDBOX"; }
trap cleanup EXIT

CALL_RC=0
call() {
  local fn="$1" out; shift
  out="$(bash -c '. "$1" >/dev/null 2>&1 || exit 127; fn="$2"; shift 2; "$fn" "$@"' \
         _ "$LIB" "$fn" "$@" 2>"$SANDBOX/.err")"
  CALL_RC=$?
  printf '%s' "$out"
}

call_rc() { call "$@" >/dev/null; printf '%s' "$CALL_RC"; }
# One run read for both its output and its exit code, so no check runs a function twice on the same state.
call_keep() { call "$@" > "$SANDBOX/.out"; CALL_OUT="$(cat "$SANDBOX/.out")"; }  # -> CALL_OUT, CALL_RC
call_out_rc() { call_keep "$@"; printf '%s|%s' "$CALL_OUT" "$CALL_RC"; }

nlines() { [ -z "$1" ] && { printf '0'; return; }; printf '%s\n' "$1" | wc -l | tr -d ' '; }

setup_section "0s — the fixtures"

# A verbatim specimen of a live plan's `## Tasks`, cut to the nine cells of a page at 15: the plan tree is absent from
# a worktree, and a hand-copied table tests its own typing.
cat > "$SANDBOX/tasks-table.md" <<'TASKS_TABLE_EOF'
| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
| T1 | 3 | doc | Plan, Tasks and matrix written; Step-3 card approved | — | 30m | all | plan | — |
| T2 | 4 | build | 1d: `disable-model-invocation: true` on the five command templates; re-render; frontmatter pin | T1 | 15m | REQ-1d | agents-src/templates/commands/*.tmpl, payload/commands/*.md, payload/integrity/rendered.sha256, tests/docs-pins.test.sh | — |
| T3 | 4 | build | 1c-a: survival renders once to payload/context/survival.md; auditor mandate moved the same way; role templates ≤5 KB with a one-line pointer; §5 writer rules as defaults; PIPESTATUS fixed; six pins re-pointed | T1 | 60m | REQ-1c | agents-src/blocks/survival.md, agents-src/templates/*.md.tmpl, agents-src/render.sh, agents/*.md, payload/context/survival.md, tests/docs-pins.test.sh, tests/render.test.sh, payload/integrity/rendered.sha256 | — |
| T4 | 4 | build | 1c-b: SubagentStart hook injects survival for bionic:* agents, self-attributed first line; stdout-equals-file pin | T3 | 45m | REQ-1c | hooks/execution-recorder.sh, tests/execution-recorder.test.sh | — |
| T5 | 4 | build | 1b: core + steps/0–9 + dispatch.md from the template; render.sh unit rows; 168 pins re-pointed, 4 structural ones rewritten; prune to caps; session-start pointer line | T1 | 120m | REQ-1b | agents-src/templates/skills/canonical-sdlc/, agents-src/render.sh, skills/canonical-sdlc/, tests/docs-pins.test.sh, tests/render.test.sh, payload/integrity/rendered.sha256, hooks/session-start.sh | — |
| T6 | 4 | build | 1a: three prose surfaces re-pointed to record/ paths; evidence-gate fixtures (path-cited ≤40 KB passes; empty evidence value fails) | T3, T5 | 45m | REQ-1a | agents-src/blocks/critic-template.md, agents-src/templates/senior-implementor.md.tmpl, agents-src/templates/skills/canonical-sdlc/steps/, tests/canonical-sdlc-evidence-gate.test.sh | — |
| T7 | 4 | build | 1e-a: lib/units.sh (units_rows, units_ready, units_validate) TDD from tests/units.test.sh; domain dictionary entry | T1 | 60m | REQ-1e | payload/scripts/lib/units.sh, tests/units.test.sh, design/domain-dictionary.md | — |
| T8 | 4 | build | 1e-b: callers onto units.sh (gate ledger checks + prototype check, tick FILL, governing-skill Step-3 wall); the retired word becomes task; fixtures migrated; differential vs old parsers on the specimen plan | T7 | 120m | REQ-1e | hooks/canonical-sdlc-evidence-gate.sh, hooks/session-poker.sh, hooks/canonical-sdlc-governing-skill.sh, hooks/dispatch-preflight.sh, tests/canonical-sdlc-evidence-gate.test.sh, tests/session-poker.test.sh, tests/canonical-sdlc-governing-skill.test.sh, tests/docs-pins.test.sh, agents-src/ | — |
| T9 | 4 | build | 1f-a: delete hooks/stop-check.sh and every reference; remove the seven dead functions | T8 | 30m | REQ-1f | hooks/stop-check.sh, payload/scripts/lib/, tests/ | — |
| T10 | 4 | build | 1f-b: lib/context.sh with bionic_context; fifteen hooks call it; no-inline-sequence pin | T9 | 90m | REQ-1f | payload/scripts/lib/context.sh, hooks/*.sh, tests/cross-gate-agreement.test.sh | — |
| T11 | 4 | build | 1f-c: loader block ≤95 lines in loader.sh's heredoc and all 21 hooks; §N.1 pin and mutation arm green | T10 | 60m | REQ-1f | payload/scripts/lib/loader.sh, hooks/*.sh, tests/cross-gate-agreement.test.sh | — |
| T12 | 4 | build | 1f-d: context-spend suite first (RED); lib/stop.sh four functions; hooks/stop.sh on Stop + SubagentStop with fold; differential vs the four originals; hooks.json ≤12 command objects | T11 | 150m | REQ-1f | payload/scripts/lib/stop.sh, hooks/stop.sh, hooks/hooks.json, hooks/context-spend.sh, hooks/landing-gate.sh, hooks/patrol-duties-gate.sh, hooks/patrol-revive.sh, tests/stop.test.sh, tests/context-spend.test.sh, tests/ | — |
| T13 | 5 | verify | Walk: an agent that has not read the ACs drives the candidate by plugin-dir in a throwaway project and narrates; record/wave-11-lean-spine/walk.md | T2, T4, T5, T6, T8, T12, T22 | 30m | all | record/wave-11-lean-spine/walk.md | — |
| T14 | 5 | test | Tests floor: bash tests/run.sh in the wave worktree; census commands re-run; evidence/floor.md | T2, T4, T5, T6, T8, T12, T22 | 40m | all | record/wave-11-lean-spine/evidence/floor.md | — |
| T15 | 5 | verify | Discharge the matrix: 22 static pins, 12 hermetic rows, 6 live drives; one evidence file per AC | T13, T14 | 90m | all | record/wave-11-lean-spine/evidence/ | — |
| T16 | 5 | verify | Auditor on the REQ-1e and REQ-1f rows (double) and the wave verdict | T15 | 45m | REQ-1e, REQ-1f | record/wave-11-lean-spine/auditor.md | — |
| T17 | 6 | review | Six-axis self-review, one reviewer per axis in parallel at exec-complex | T16 | 45m | all | record/wave-11-lean-spine/review/ | — |
| T18 | 6 | review | Critic on T7–T12 (double rows) | T17 | 45m | REQ-1e, REQ-1f | record/wave-11-lean-spine/critic.md | — |
| T19 | 7 | doc | ADRs 001–004; spec adrs: pointer | T18 | 30m | D1, D3, D4, D5 | adrs/epic-23-bionic-tech-debt/ | — |
| T20 | 8 | integrate | Wake Note, then attended no-ff merge to main; writer worktrees and the wave worktree removed; tmp ephemera wiped | T19 | 20m | all | none | — |
| T22 | 4 | build | 1g: fix the doctor/setup agreement on the `motion` row so DS.2a/2c/9/11 pass on this machine; honour the 2026-08-22 ruling | T1 | 60m | REQ-1g | payload/scripts/lib/deps.sh, payload/scripts/doctor.sh, payload/scripts/setup.sh, tests/cross-gate-agreement.test.sh | — |
| T21 | 9 | close | Close-out report with dispositions; continuation.md; archive_run; Patrol CronDelete + disarm | T20 | 30m | all | record/wave-11-lean-spine/closeout-report.md | — |
TASKS_TABLE_EOF

{
  printf -- '---\ncanonical_sdlc_version: 15\n---\n\n'
  printf -- '## Tasks\n\n'
  cat "$SANDBOX/tasks-table.md"
  printf -- '\nParallel width: 15 writers budgeted.\n\n'
  printf -- '## Verification Matrix\n\n| AC | Criterion |\n|---|---|\n| AC-1e.1 | id | 4 | x |\n'
} > "$SANDBOX/live.md"

# The reversal is name-blind: a permuter keyed on header names would be a second implementation of the reader.
reverse_cells() {
  awk '
    /^[[:space:]]*\|/ {
      n = split($0, c, "|")
      out = "|"
      for (i = n - 1; i >= 2; i--) out = out c[i] "|"
      print out
      next
    }
    { print }
  ' "$1"
}
reverse_cells "$SANDBOX/tasks-table.md" > "$SANDBOX/tasks-table-reversed.md"
{
  printf -- '---\ncanonical_sdlc_version: 15\n---\n\n## Tasks\n\n'
  cat "$SANDBOX/tasks-table-reversed.md"
  printf -- '\n## Verification Matrix\n'
} > "$SANDBOX/reordered.md"

# literal below is the retired word, kept on purpose: this fixture is what proves the
# reader refuses it.  # retired: slice
{
  printf -- '---\ncanonical_sdlc_version: 15\n---\n\n'
  printf -- '## Slices (machine-readable)\n\n'  # retired: slice
  printf -- '| id | deps | complexity | status |\n|---|---|---|---|\n'
  printf -- '| S1 | — | complex | landed |\n| S2 | S1 | standard | pending |\n\n'
  printf -- '## Tasks\n\n'
  cat "$SANDBOX/tasks-table.md"
  printf -- '\n## Notes\n\nThe schema, for a reader:\n\n```\n'
  printf -- '| id | step | kind | task | deps | size | serves | Files | artifact |\n'
  printf -- '|---|---|---|---|---|---|---|---|---|\n'
  printf -- '| T99 | 4 | build | example row | — | 1m | none | none | — |\n'
  printf -- '```\n'
} > "$SANDBOX/decoys.md"

R4A="$(plan_fixture --current 4 "$SANDBOX/ready/plans/e/ready-a.plan.md" task \
  '| T1 | 3 | doc | plan written | orchestrator | — | — | 30m | all | plan | — | — | landed |' \
  '| T2 | 4 | build | already landed | implementor | T1 | — | 15m | REQ-x | a.sh | — | — | landed |' \
  '| T3 | 4 | build | free to go | implementor | T1 | — | 15m | REQ-x | b.sh | — | — | pending |' \
  '| T4 | 4 | build | blocked behind T3 | implementor | T3 | — | 15m | REQ-x | c.sh | — | — | pending |' \
  '| T5 | 4 | build | free to go | implementor | T2 | — | 15m | REQ-x | d.sh | — | — | pending |')"

R4B="$(plan_fixture --current 5 "$SANDBOX/ready/plans/e/ready-b.plan.md" task \
  '| T1 | 3 | doc | plan written | orchestrator | — | — | 30m | all | plan | — | — | landed |' \
  '| T2 | 4 | build | landed | implementor | T1 | — | 15m | REQ-x | a.sh | — | — | landed |' \
  '| T3 | 4 | build | landed | implementor | T1 | — | 15m | REQ-x | b.sh | — | — | landed |' \
  '| T7 | 5 | verify | the walk | researcher | T2, T3 | — | 30m | all | walk.md | — | — | pending |' \
  '| T6 | 5 | verify | names a dep nobody defines | researcher | T2, T3, T9 | — | 30m | all | x.md | — | — | pending |' \
  '| T5 | 5 | test | the floor | test-runner | T2, T3 | — | 40m | all | floor.md | — | — | pending |')"

cat > "$SANDBOX/broken.md" <<'BROKEN_EOF'
---
current: 4
---

## Tasks

| id | step | kind | task | agent | deps | size | serves | Files | status |
|---|---|---|---|---|---|---|---|---|---|
| T1 | 4 | build | the good row | implementor | — | 15m | REQ-x | a.sh | pending |
| T1 | 4 | build | the same id again | implementor | — | 15m | REQ-x | b.sh | pending |
| X1 | 4 | build | an id of the wrong shape | implementor | — | 15m | REQ-x | c.sh | pending |
| T3 | 2 | build | a step below the range | implementor | — | 15m | REQ-x | d.sh | pending |
| T4 | 4 | slice | the retired word as a kind | implementor | — | 15m | REQ-x | e.sh | pending |  # retired: slice
| T6 | 4 | build | a dep naming no row | implementor | T99 | 15m | REQ-x | g.sh | pending |
| T7 | 6 | review | reaches only T1 | critic | T1 | 15m | REQ-x | h.sh | pending |
BROKEN_EOF

cat > "$SANDBOX/missing-column.md" <<'MISSING_EOF'
---
canonical_sdlc_version: 15
---

## Tasks

| id | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|
| T1 | build | no step column anywhere | — | 15m | REQ-x | a.sh | — |
MISSING_EOF

printf -- '---\ncanonical_sdlc_version: 15\n---\n\n## Notes\n\n- Step 4: in flight\n' > "$SANDBOX/no-table.md"

call_keep units_rows "$SANDBOX/live.md"; ROWS_LIVE="$CALL_OUT"; ROWS_LIVE_RC="$CALL_RC"

DB_SID="6e5d4c3b-2a1f-4e0d-9c8b-7a6f5e4d3c2b"
DB_ROOT="$SANDBOX/debt"; mkdir -p "$DB_ROOT/home" "$DB_ROOT/config/bionic" "$DB_ROOT/gate" "$DB_ROOT/no-plugins"
# Every second opinion task-add asks here is this claude's, first on PATH: it counts each ask and prints the reply
# file, so no case reaches the live model.
DB_OP="$DB_ROOT/opinion"
mkdir -p "$DB_OP" && printf '#!/bin/sh\necho ask >> "${0%%/*}/count"; cat "${0%%/*}/reply"\n' > "$DB_OP/claude" && chmod +x "$DB_OP/claude"
db_op() { printf '{"result": "%s"}\n' "$1" > "$DB_OP/reply"; : > "$DB_OP/count"; }  # <the reply's JSON, quotes escaped>
db_op_n() { /usr/bin/grep -c . "$DB_OP/count" 2>/dev/null || :; }
db_op '{\"ok\": true}'
DB_OWN="record/wave-01-debt"; DB_CARRIED="record/wave-00-prior"
db_log() { run_log "$1/.bionic/docs/plans/epic-99-fixture/wave-01-debt.plan.md"; }  # <repo> -> its debt plan's log
db_plan() {  # <repo> <fix-cap> <tasks rows> <born events> [<header line>] -> the plan path at 15, bound to DB_SID
  local f="$1/.bionic/docs/plans/epic-99-fixture/wave-01-debt.plan.md" h e n=0
  mkdir -p "${f%/*}" "$1/.bionic/docs/specs/epic-99-fixture" "$1/.bionic/docs/$DB_OWN" "$1/.bionic/docs/$DB_CARRIED"
  printf '# requirements\n' > "$1/.bionic/docs/specs/epic-99-fixture/wave-01-debt.requirements.md"
  printf '# spec\n' > "$1/.bionic/docs/specs/epic-99-fixture/wave-01-debt.spec.md"
  h="$(git -C "$1" rev-parse HEAD 2>/dev/null)"
  printf 'reviewed: %s..%s\nquestion: adversarial\nresult: fail\nscope: piece\n\nfindings: 2\nfinding: 1 S2 on lib/c1.sh:1 the first carried defect\nfinding: 2 S2 on lib/c2.sh:1 the second carried defect\nshown: 1 cat lib/c1.sh\nshown: 2 cat lib/c2.sh\nsentence: 1 the first carried defect reaches you\nsentence: 2 the second carried defect reaches you\n' \
    "$h" "$h" > "$1/.bionic/docs/$DB_CARRIED/critic.md"
  {
    printf -- '---\ngoverning-skill: canonical-sdlc\ncanonical_sdlc_version: 15\nintent: bugfix\n'
    printf 'rigor: double\nfix-cap: %s\n%sscale: wave\nmulti_agent: true\nuse_worktree: true\nhas_ui: false\n' "$2" "${5:+$5
}"
    printf 'walk: exempt\ndeploy_target: n/a\nworking-branch: wave/01-debt\nbase-sha: abc1234\n'
    printf 'parallel-budget: writers=8 suites=4 worktrees=32 test_jobs=8 source=user\n---\n\n# fixture wave\n\n## Tasks\n\n'
    printf '| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n'
    printf '| T1 | 4 | build | the first build | — | 30 | REQ-1 | a.sh | — |\n| T2 | 4 | build | the second build | — | 30 | REQ-1 | b.sh | — |\n'
    printf '%s' "${3:+$3
}"
    printf '| T5 | 5 | verify | the floor | T1, T2 | 30 | REQ-1 | — | — |\n\n'
  } > "$f"
  { printf '%s\n' 'step|n=1' 'step|n=2' 'step|n=3' 'step|n=4' 'approval|key=step3|by=fixture|said=approved' \
      "proof|kind=review|head=$h|evidence=$DB_CARRIED/critic.md|question=adversarial|reader=w-adv|result=fail|scope=piece" \
      'dispatch|row=T1|name=implementor' 'published|row=T1' 'dispatch|row=T2|name=w-T2' 'tree|row=T2|path=.worktrees/01-T2'
    [ -z "$4" ] || printf '%s\n' "$4"
  } | while IFS= read -r e; do n=$((n + 1)); printf 'run/v1|ev=%s|at=2026-10-20T00:00:%02dZ\n' "$e" "$n"; done > "$(db_log "$1")"
  bound_marker "$1" "$DB_SID" "$f" >/dev/null 2>&1 || :
  printf '%s' "$f"
}
db_repo() {  # <label> -> a fresh repository with one commit, engaged by DB_SID
  local r="$DB_ROOT/$1"
  rm -rf "$r"; mkdir -p "$r/.bionic/tmp"
  git -C "$r" init -q; git -C "$r" commit -q --allow-empty -m init
  : > "$r/.bionic/tmp/engaged-$DB_SID.state"
  printf '%s' "$r"
}
db_row() { printf '| %s | 4 | build | fix %s | — | 30 | REQ-1 | %s | — |' "$1" "$1" "$2"; }
db_led() {
  local r="${2%% of=*}" f="" m=""; [ "$r" = "$2" ] || { f="${2#* of=}"; f="${f%% *}"; }
  case "$2" in *' promoted') m='|promoted=yes' ;; esac
  printf 'born|row=%s|reason=%s%s%s' "$1" "$r" "${f:+|finding=$f}" "$m"
}
db_poke() {  # <poker> <repo> <id> <files> <born> -> DB_OUT, DB_RC: the step-4 build row an edit adds, then task-add of it as DB_SID
  local p t=review; p="$(sed -n 's/^plan=//p' "$2/.bionic/tmp/engaged-$DB_SID.state")"; DB_RC=0
  [ "$5" != own ] || t=own
  awk -v r="| $3 | 4 | build | Fix $3. The defect is gone. · born: $t | — | 30 | REQ-1 | $4 | — |" '/^\| T5 \| 5 \|/ { sub(/T1, T2/, "&, " id) } { print } /^\| T5 \| 5 \|/ { print r }' id="$3" "$p" > "$p.t" && mv "$p.t" "$p"
  case "${DB_NO_CAUSE:-}:$5" in *:regression*) ;; :*) db_cause "$p" "$3" ;; *) printf '\n## %s — Fix %s\n\nchanges: none\n' "$3" "$3" >> "$p" ;; esac
  db_ta "$@"
}
# db_cause <plan> <id>: the row's section states its cause and that it changes none; a section DB_NO_CAUSE wrote, holding
# only the changes line, gains the cause line under its heading.
db_cause() {
  if /usr/bin/grep -q "^## $2 " "$1"; then
    awk -v h="## $2 " '{ print } index($0, h) == 1 { print ""; print "cause: the defect · belongs: lib · removes · removed by: the fix" }' "$1" > "$1.t" && mv "$1.t" "$1"
  else
    printf '\n## %s — Fix %s\n\ncause: the defect · belongs: lib · removes · removed by: the fix\nchanges: none\n' "$2" "$2" >> "$1"
  fi
}
db_ta() {
  DB_RC=0
  DB_OUT="$(cd "$2" && env CLAUDE_CODE_SESSION_ID="$DB_SID" HOME="$DB_ROOT/home" CLAUDE_CONFIG_DIR="$DB_ROOT/config" \
    BIONIC_GATE_DIR="$DB_ROOT/gate" BIONIC_PLUGINS_DIR="$DB_ROOT/no-plugins" PATH="$DB_OP:$PATH" bash "$1" task-add "$3" --born "$5" "${@:6}" 2>&1)" || DB_RC=$?
}
db_lib() { bash -c '. "$1/units.sh" >/dev/null 2>&1 && . "$1/run.sh" >/dev/null 2>&1 || exit 9; shift; "$@"' _ "$REPO_ROOT/payload/scripts/lib" "$@"; }
DB_POKER="${BIONIC_HOOKS_DIR}/session-poker.sh"
db_mutant() {  # <name> <ERE of the line to remove> -> the mutant poker's path; `<name>.n` holds the count removed
  local m="$DB_ROOT/mut-$1" s
  # From empty: a link made over an existing link to a directory would land inside the tree it points at.
  rm -rf "$m"; mkdir -p "$m/hooks" "$m/scripts"
  for s in "$REPO_ROOT/payload/scripts"/*; do ln -s "$s" "$m/scripts/$(basename "$s")"; done
  for s in "${BIONIC_HOOKS_DIR}"/*; do
    case "$(basename "$s")" in session-poker.sh|poker) continue ;; esac
    ln -s "$s" "$m/hooks/$(basename "$s")"
  done
  cp "$DB_POKER" "$m/hooks/session-poker.sh"; cp -R "${BIONIC_HOOKS_DIR}/poker" "$m/hooks/poker"
  # The line and, for a refusal, the `exit 1` under it become `:`, so the verb goes on past the rule and nothing else changes.
  awk -v re="$2" 'skip && /^[[:space:]]*exit 1[[:space:]]*$/ { print ":"; skip = 0; next } { skip = 0 }
    $0 ~ re { print ":"; n++; skip = 1; next } { print } END { print n + 0 > "/dev/stderr" }' \
    "${BIONIC_HOOKS_DIR}/poker/plan.sh" > "$m/hooks/poker/plan.sh" 2> "$DB_ROOT/mut-$1.n"
  printf '%s' "$m/hooks/session-poker.sh"
}
db_mut_ok() {  # <name> <mutant> -> `1 0 differs` when one line was removed, the copy parses, and it is not the shipped file
  printf '%s %s %s' "$(cat "$DB_ROOT/mut-$1.n")" "$(bash -n "${2%/session-poker.sh}/poker/plan.sh" >/dev/null 2>&1; echo "$?")" \
    "$(cmp -s "${2%/session-poker.sh}/poker/plan.sh" "${BIONIC_HOOKS_DIR}/poker/plan.sh" && echo same || echo differs)"
}
O5="$SANDBOX/docs/plans/e/o5.plan.md"; mkdir -p "${O5%/*}"
o5() { printf -- "$U_PAGE" > "$O5"; printf '| %s | %s | %s | t | %s | 30m | R | %s | — |\n' "$@" >> "$O5"; }   # <id step kind deps files>...
o5log() { O5_LOG="$(run_log "$O5")"; mkdir -p "${O5_LOG%/*}"; printf 'run/v1|ev=%s|at=2026-11-01T00:00:00Z\n' 'step|n=7' "$@" > "$O5_LOG"; }   # <event>... -> the run's log
ov() { call_out_rc units_validate "$O5"; }
O5_REG="T5 5 test — r/T5.md"; O5_REV="T6 6 review — r/T6.md"; O5_REL="T7 7 doc — CHANGELOG.md"
OR_REGLINE='T5: the regression row comes after the review row T6; the order is build, regression, review, release: put T5 at step 5, ahead of T6'
PO_ORD='T7: the release row comes ahead of the review row T9; the order is build, regression, review, release: put T7 at step 7, after T9'
PROOF_LIB="$REPO_ROOT/payload/scripts/lib/proof.sh"
LINE_LIB="$REPO_ROOT/payload/scripts/lib/line.sh"
RR="$SANDBOX/release-repo"
git init -q "$RR"
printf 'a\n' > "$RR/a.sh"; git -C "$RR" add a.sh; git -C "$RR" commit -qm base; RB="$(git -C "$RR" rev-parse HEAD)"
mkdir -p "$RR/payload/.claude-plugin" "$RR/payload/commands" "$RR/payload/integrity" "$RR/tests" "$RR/docs/adrs"
for f in CHANGELOG.md payload/.claude-plugin/plugin.json payload/commands/help.md payload/integrity/rendered.sha256 \
  docs/adrs/adr-001-a.md; do printf 'x\n' > "$RR/$f"; done
git -C "$RR" add -A; git -C "$RR" commit -qm release; RH="$(git -C "$RR" rev-parse HEAD)"
RP="$(plan_fixture --current 7 "$RR/.bionic/docs/plans/release.plan.md" task)"
printf 'run/v1|ev=proof|kind=check|head=%s|evidence=check.log|at=2026-10-20T00:00:00Z\n' "$RH" >> "$(plan_fixture_log "$RP")"; seal_fixture "$RP" "$(plan_fixture_log "$RP")"
bash -c '. "$1" && . "$2" || exit 1; for s in $(_proof_release_readers); do line_event "$3" verdict row=T8 "commit=$4" "suite=$s" result=green log=- admitted=1000 width=-; done' _ "$LINE_LIB" "$PROOF_LIB" "$RP" "$RH"
cover() { bash -c '. "$1" >/dev/null 2>&1 || exit 127; facts_cover "$2" "$3" "$4"; echo "rc=$?"' _ "$PROOF_LIB" "$RP" "$RB" "$RH"; }
own_has() { case "$1" in *"$2"*) echo yes ;; esac; }
own_ev() { /usr/bin/grep -h "|ev=born|row=$2|" "$(db_log "$1")" 2>/dev/null || true; }
LV_P="$SANDBOX/docs/plans/e/w.plan.md"; mkdir -p "${LV_P%/*}"
lv_world() {  # -> T1 and T2 launched
  { printf -- "$U_PAGE_GAP"
    printf '| T1 | 4 | build | one | — | 30m | R | a.sh | — |\n| T2 | 4 | build | two | — | 30m | R | b.sh | — |\n'; } > "$LV_P"
  LV_LOG="$(run_log "$LV_P")"; mkdir -p "${LV_LOG%/*}"
  u_log > "$LV_LOG"
  lv_log dispatch row=T1 name=a1 brief=b sum=s
  lv_log dispatch row=T2 name=w-T2 brief=b sum=s
}
lv_back() { lv_world; call units_dispatch_back "$LV_P" T2 w-T2; }
dp_world() {
  printf -- "$U_PAGE"'%s\n%s\n%s\n' '| T1 | 4 | build | one | — | 30m | R | a.sh | — |' '| T2 | 4 | build | two | T1 | 30m | R | b.sh | — |' '| T3 | 4 | build | three | — | 30m | R | c.sh | — |' > "$DP"
  LV_LOG="$(run_log "$DP")"; mkdir -p "${LV_LOG%/*}"
}
u_cols() {  # <plan> <awk expression of a row> <ids, space-separated> -> that expression for each id, in the order asked, from one units_rows
  call units_rows "$1" | awk -F'\t' -v ids="$3" "BEGIN { n = split(ids, w, \" \") } { s[\$1] = $2 } END { for (i = 1; i <= n; i++) printf \"%s%s\", (i > 1 ? \" \" : \"\"), s[w[i]] }"
}
lv() { u_cols "${2:-$LV_P}" '$10 "/" $5' "$1"; }  # <id or ids> [plan]
lv_log() { bash -c '. "$1/log.sh" && RUN_LOG="$2" log_append "${@:3}"' _ "${LIB%/*}" "$LV_LOG" "$@"; }
DP="$SANDBOX/docs/plans/e/d.plan.md"; dq() { bash -c '. "$1/reader.sh" && reader_main "$2" "${@:3}"' _ "${LIB%/*}" "$DP" "$@"; }
PT="$SANDBOX/docs/plans/e/pt.plan.md"; mkdir -p "${PT%/*}"
pt() { printf -- "$U_PAGE" > "$PT"; printf '| %s | %s | %s | %s | %s | 30m | R | %s | — |\n' "$@" >> "$PT"; }
pw() { call plan_read_waits "$PT" "$1" | awk -F'\t' '$2 == "kind" { k = $4 } $2 == "row" { r = r (r == "" ? "" : " ") $3 } END { printf "%s|%s", k, r }'; }
PT_TAIL=(T4 6 review rev — record/pt/T4.md T5 7 doc rel — CHANGELOG.md T6 8 integrate merge — record/pt/T6.md)
pt_land() { printf 'run/v1|ev=published|row=%s|commit=c%s|by=w|at=2026-11-01T00:00:0%sZ\n' "$@" >> "$PT_LOG"; }   # <row> <n> <second>... -> each row landed in PT's log
PT_LOG="$(run_log "$PT")"; mkdir -p "${PT_LOG%/*}"
u_log 'published|row=T1|commit=c1|by=w' 3Z > "$PT_LOG"
prd_poke() {  # <id> <suite> -> DB_OUT, DB_RC: a step-4 build row an edit adds, then task-add of it born of <suite>'s red
  awk -v r="| $1 | 4 | build | Fix $2. It is green again. · born: regression | — | 30 | REQ-1 | lib/$1.sh | — |" '{ print } /^\| T3 \|/ { print r }' "$PRD_P" > "$PRD_P.t" && mv "$PRD_P.t" "$PRD_P"
  DB_RC=0; DB_OUT="$(cd "$PRD_R" && env CLAUDE_CODE_SESSION_ID="$DB_SID" HOME="$DB_ROOT/home" CLAUDE_CONFIG_DIR="$DB_ROOT/config" \
    BIONIC_GATE_DIR="$DB_ROOT/gate" BIONIC_PLUGINS_DIR="$DB_ROOT/no-plugins" bash "$DB_POKER" task-add "$1" --born "regression:$2" 2>&1)" || DB_RC=$?
}
kd_spelt() {  # <fixed string> -> the code files under payload/scripts and hooks that spell it, paths from the tree
  (cd "$REPO_ROOT" && /usr/bin/grep -rlF -- "$1" payload/scripts hooks 2>/dev/null | sort | paste -sd' ' -)
}
section "1 — units_rows: the live table, thirteen fields per row, in the fixed order"

expect_eq "the live specimen yields one line per data row (22)" "22" "$(nlines "$ROWS_LIVE")"

expect_eq "every line carries exactly thirteen tab-separated fields" "22" \
  "$(printf '%s\n' "$ROWS_LIVE" | awk -F'\t' 'NF == 13 { n++ } END { print n + 0 }')"

T2_LINE="$(printf '%s\n' "$ROWS_LIVE" | awk -F'\t' '$1 == "T2"')"
expect_eq "T2 field 6 is deps"   "T1"     "$(printf '%s\n' "$T2_LINE" | cut -f6)"
expect_eq "T2 field 2 is the step" "4"     "$(printf '%s\n' "$T2_LINE" | cut -f2)"
expect_eq "T2 field 3 is the kind" "build" "$(printf '%s\n' "$T2_LINE" | cut -f3)"

expect_contains "T2 field 9 is the Files cell, matched case-insensitively on the header" \
  "payload/integrity/rendered.sha256" "$(printf '%s\n' "$T2_LINE" | cut -f9)"

expect_eq "T13's deps cell comes through unsplit" "T2, T4, T5, T6, T8, T12, T22" \
  "$(printf '%s\n' "$ROWS_LIVE" | awk -F'\t' '$1 == "T13"' | cut -f6)"

expect_eq "rows come out in TABLE order — T22 is 21st and T21 is 22nd" "T22 T21" \
  "$(printf '%s\n' "$ROWS_LIVE" | sed -n '21p;22p' | cut -f1 | tr '\n' ' ' | sed 's/ $//')"

expect_eq "no separator or prose line is emitted as a row" "" \
  "$(printf '%s\n' "$ROWS_LIVE" | awk -F'\t' '$1 ~ /^[-: ]*$/ || $1 ~ /Parallel/')"

UL_FNS="$(bash -c '. "$1" >/dev/null 2>&1; declare -F | awk "{ print \$3 }"' _ "$LIB" \
  | /usr/bin/grep -xE 'bionic_need|units_rows|_units_lib|_units_proof_lib|_units_plan_read' | LC_ALL=C sort | paste -sd' ' -)"
expect_eq "units.sh sourced alone defines the loader's bionic_need and units_rows, and no private loader" \
  "bionic_need units_rows" "$UL_FNS"

section "2 — units_rows is keyed on header NAMES: reversed columns, identical output (AC-1e.2)"

expect_eq "…so the two table files are not the same bytes" "differ" \
  "$(cmp -s "$SANDBOX/tasks-table.md" "$SANDBOX/tasks-table-reversed.md" && echo same || echo differ)"

ROWS_REORDERED="$(call units_rows "$SANDBOX/reordered.md")"
expect_eq "…and the comparison is over 22 real rows, not two empty strings" "22" \
  "$(nlines "$ROWS_REORDERED")"
expect_eq "reversing every column changes not one byte of the TSV" "$ROWS_LIVE" "$ROWS_REORDERED"

cat > "$SANDBOX/kind-slot.md" <<'KIND_SLOT_EOF'
---
canonical_sdlc_version: 15
---

## Tasks

| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
| T1 | 4 | build | fix the frontmatter parser | — | 30m | REQ-1 | a.sh | — |
| T2 | 4 | test | extract the ledger helper | T1 | 30m | REQ-1 | b.sh | — |
| T3 | 4 | build | two empty cells |  |  | REQ-1 | c.sh | — |
KIND_SLOT_EOF

ROWS_KIND="$(call units_rows "$SANDBOX/kind-slot.md")"
expect_eq "the nine-cell page yields its three rows" "3" "$(nlines "$ROWS_KIND")"
expect_eq "units_field takes the row's id and kind by name" "T2 test" \
  "$(bash -c '. "$1" >/dev/null 2>&1 || exit 127
     row="$(units_rows "$2" | sed -n 2p)"
     printf "%s %s" "$(units_field "$row" id)" "$(units_field "$row" kind)"' \
     _ "$LIB" "$SANDBOX/kind-slot.md")"
expect_eq "…and refuses rigor, a name the contract no longer carries (rc 1)" "1" \
  "$(bash -c '. "$1" >/dev/null 2>&1 || exit 127
     row="$(units_rows "$2" | sed -n 2p)"
     units_field "$row" rigor >/dev/null; echo $?' \
     _ "$LIB" "$SANDBOX/kind-slot.md")"
expect_eq "…and refuses a column name the contract does not carry" "1" \
  "$(bash -c '. "$1" >/dev/null 2>&1 || exit 127; units_field "x" intent' _ "$LIB" >/dev/null 2>&1; echo $?)"
expect_eq "an empty cell reads empty, not as the cell after it: T3's deps and size, then its serves" "[][][REQ-1]" \
  "$(printf '%s\n' "$ROWS_KIND" | sed -n 3p | awk -F'\t' '{ printf "[%s][%s][%s]", $6, $7, $8 }')"

section "3 — units_rows reads the ## Tasks section and nothing else"

ROWS_DECOYS="$(call units_rows "$SANDBOX/decoys.md")"
expect_eq "…over 22 real rows, not two empty strings" "22" "$(nlines "$ROWS_DECOYS")"
expect_eq "a retired ## Slices table in the same file is ignored" "$ROWS_LIVE" "$ROWS_DECOYS"  # retired: slice
expect_eq "…so no S-row reaches the output" "" \
  "$(printf '%s\n' "$ROWS_DECOYS" | awk -F'\t' '$1 ~ /^S[0-9]/')"
expect_eq "…and the fenced example row is documentation, not a row" "" \
  "$(printf '%s\n' "$ROWS_DECOYS" | awk -F'\t' '$1 == "T99"')"

call_keep units_rows "$SANDBOX/no-table.md"
expect_eq "a plan with no ## Tasks section yields no rows" "" "$CALL_OUT"
expect_eq "…and says so with a non-zero status" "1" "$CALL_RC"
expect_eq "a plan that has the table exits 0" "0" "$ROWS_LIVE_RC"

section "4 — units_ready: pending and every dep landed; the step is a label (wave-20 Δ1)"

R4A_4="$(call units_ready "$R4A" 4)"; R4B_5="$(call units_ready "$R4B" 5)"
expect_eq "step 4: a row whose dep is still pending is not ready, and its siblings are" \
  "$(printf 'T3\nT5')" "$R4A_4"
expect_eq "…so T4, blocked behind pending T3, is absent" "" \
  "$(printf '%s\n' "$R4A_4" | grep -x T4)"
expect_eq "…and T2, already landed, is not offered again" "" \
  "$(printf '%s\n' "$R4A_4" | grep -x T2)"
expect_eq "…and asked at step 3 the same rows are ready: the argument is not a filter (Δ1)" \
  "$(printf 'T3\nT5')" "$(call units_ready "$R4A" 3)"

expect_eq "step 5 with every Step-4 row landed: the ready rows, in TABLE order" \
  "$(printf 'T7\nT5')" "$R4B_5"
expect_eq "…a dep naming an id the table does not carry is never ready" "" \
  "$(printf '%s\n' "$R4B_5" | grep -x T6)"
expect_eq "…asked at step 4 the Step-5 rows are still ready: their deps landed (Δ1)" \
  "$(printf 'T7\nT5')" "$(call units_ready "$R4B" 4)"
expect_eq "…and at step 9 too: no work row waits for the run to reach its step" \
  "$(printf 'T7\nT5')" "$(call units_ready "$R4B" 9)"

R4D="$(plan_fixture --current 4 "$SANDBOX/ready/plans/e/ready-dashes.plan.md" task \
  '| T1 | 4 | build | em dash | implementor | — | — | 1m | x | a | — | — | pending |' \
  '| T2 | 4 | build | hyphen | implementor | - | — | 1m | x | b | — | — | pending |' \
  '| T3 | 4 | build | empty | implementor |  | — | 1m | x | c | — | — | pending |')"
expect_eq "an em dash, a hyphen and an empty cell all mean no dependency" \
  "$(printf 'T1\nT2\nT3')" "$(call units_ready "$R4D" 4)"
R4G="$(plan_fixture --current 4 "$SANDBOX/ready/plans/e/ready-gate.plan.md" task \
  '| T1 | 4 | build | landed | implementor | — | — | 15m | REQ-x | a.sh | — | — | landed |' \
  '| T20 | 9 | close | the close | orchestrator | T1 | — | 15m | REQ-x | .bionic/docs/record/e/T20.md | — | — | pending |')"
expect_eq "a gate act whose deps landed is held for its step at Step 4 and ready at Step 9" \
  "T20: step 9 close row waits for current: 9||T20" "$(call units_held "$R4G" 4)|$(call units_ready "$R4G" 4)|$(call units_ready "$R4G" 9)"

section "6 — units_validate: one line per broken invariant, naming the id and the rule"

call_keep units_validate "$SANDBOX/broken.md"; VAL_BAD="$CALL_OUT"; VAL_BAD_RC="$CALL_RC"

expect_eq "every violation line names one of the five offending rows" "" \
  "$(printf '%s\n' "$VAL_BAD" | grep -vE '^(T1|X1|T3|T4|T6): ')"
expect_eq "…and exits 1" "1" "$VAL_BAD_RC"

expect_contains "an id used twice is named once, as a duplicate" \
  "T1: duplicate id" "$VAL_BAD"
expect_contains "an id of the wrong shape names the shape it must match" \
  "X1: id does not match ^T[0-9]+\$" "$VAL_BAD"
expect_contains "a step outside 3-9 names the step and the range" \
  "T3: step 2 is outside 3-9" "$VAL_BAD"
expect_eq "a Step-6 row that reaches one Step-4 row of five draws no violation" "" \
  "$(printf '%s\n' "$VAL_BAD" | grep '^T7: ')"

expect_eq "the one well-formed row draws no violation of its own" "0" \
  "$(printf '%s\n' "$VAL_BAD" | grep -c '^T1: [^d]' | tr -d ' ')"

section "7 — units_validate: a missing column is a violation of the table, not of a row"

call_keep units_validate "$SANDBOX/missing-column.md"; VAL_MISSING="$CALL_OUT"; VAL_MISSING_RC="$CALL_RC"
expect_contains "a schema with no step column is refused, naming the column" \
  "## Tasks: missing column step" "$VAL_MISSING"
expect_eq "…and exits 1" "1" "$VAL_MISSING_RC"
call_keep units_validate "$SANDBOX/no-table.md"
expect_eq "a plan with no ## Tasks section at all is refused" "1" "$CALL_RC"
expect_contains "…naming the absent section" "## Tasks" "$CALL_OUT"

section "9 — a markdown-escaped pipe in a cell (the critic's Issue 1)"
# `\|` is the one escape a GFM table cell defines, and a raw `|` to `split()`: a reader that splits as written reads every
# cell after it one slot early, silently. A purpose-built page at 15 isolates the shift; the derived one puts the live
# plan's actual row back and asks the validator of it.
ES15="$SANDBOX/esc/plans/e/esc.plan.md"; mkdir -p "${ES15%/*}" "$SANDBOX/esc/record/esc" "$SANDBOX/esc/record/esc-control"
{ printf -- "$U_PAGE_GAP"
  printf '%s\n' '| T1 | 4 | build | the five PreToolUse\|Bash walls fold into one process | — | 90m | REQ-1f | payload/scripts/lib/walls.sh | — |' \
    '| T2 | 4 | build | matches \|first\| and \|second\| both | T1 | 10m | REQ-1f | hooks/a\|b.sh | — |' '| T3 | 5 | verify | plain prose, no escape anywhere | T1, T2 | 20m | all | record/x.md | — |'
} > "$ES15"
awk '{ gsub(/\\[|]/, "-"); print }' "$ES15" > "${ES15%/*}/esc-control.plan.md"
printf 'run/v1|ev=%s|at=2026-10-20T00:00:0%sZ\n' 'step|n=5' 1 'approval|key=step3|by=me|said=approved' 2 'published|row=T1' 3 'published|row=T2' 4 \
  | tee "$(run_log "${ES15%/*}/esc-control.plan.md")" > "$(run_log "$ES15")"

ROWS_ESC="$(call units_rows "$ES15")"

expect_eq "three data rows, escapes and all" "3" "$(nlines "$ROWS_ESC")"
expect_eq "every row still carries exactly thirteen fields" "3" \
  "$(printf '%s\n' "$ROWS_ESC" | awk -F'\t' 'NF == 13 { n++ } END { print n + 0 }')"

ESC_T1="$(printf '%s\n' "$ROWS_ESC" | awk -F'\t' '$1 == "T1"')"
expect_eq "…and field 6 is still deps"       "—"                  "$(printf '%s\n' "$ESC_T1" | cut -f6)"
expect_eq "…and field 7 is still size"       "90m"                "$(printf '%s\n' "$ESC_T1" | cut -f7)"
expect_eq "…and field 8 is still serves"     "REQ-1f"             "$(printf '%s\n' "$ESC_T1" | cut -f8)"
expect_eq "…and field 9 is still Files"      "payload/scripts/lib/walls.sh" \
  "$(printf '%s\n' "$ESC_T1" | cut -f9)"

ESC_T2="$(printf '%s\n' "$ROWS_ESC" | awk -F'\t' '$1 == "T2"')"
expect_eq "a cell carrying two escaped pipes reads back with both" \
  "matches |first| and |second| both" "$(printf '%s\n' "$ESC_T2" | cut -f4)"
expect_eq "…and the Files cell after it keeps its own escape" "hooks/a|b.sh" "$(printf '%s\n' "$ESC_T2" | cut -f9)"

call_keep units_validate "$ES15"
expect_eq "units_validate finds no violation in a table whose only oddity is the escape" "" "$CALL_OUT"
expect_eq "…and exits 0" "0" "$CALL_RC"
ES_READY="$(call units_ready "$ES15" 5)"
expect_eq "units_ready can still schedule the Step-5 row behind those two, on a page at 15" "T3" "$ES_READY"
expect_eq "…and the escape changes NOTHING about that answer: the same page with the escapes spent schedules the same" \
  "$ES_READY" "$(call units_ready "${ES15%/*}/esc-control.plan.md" 5)"

# The specimen predates the live plan's T23 row, cut to nine cells as the specimen is. The transform extends T13's and
# T14's deps cells as the live plan does, and the page's log lands every row but those two: while its step-3 doc row is
# open that row waits on the head and every build row waits on it, so the same page with an empty log is a read cycle.
T23_ROW='| T23 | 4 | build | 1f-e: the five PreToolUse\|Bash walls fold by the same bionic_fold into one process (hooks/bash-walls.sh); differential vs the five originals incl. stdout JSON merge; hooks.json 16 → 12 (AC-1f.5) | T12 | 90m | REQ-1f | payload/scripts/lib/walls.sh, hooks/bash-walls.sh, hooks/hooks.json | — |'

printf '%s\n' "$T23_ROW" > "$SANDBOX/t23-row.md"

EL="$SANDBOX/esc/plans/e/esc-live.plan.md"; mkdir -p "$SANDBOX/esc/record/esc-live"
{
  printf -- '---\ncanonical_sdlc_version: 15\n---\n\n## Tasks\n\n'
  awk '
    FNR == NR { t23 = $0; next }
    /^\|[ \t]*T[0-9]+[ \t]*\|/ {
      sub(/\| T2, T4, T5, T6, T8, T12, T22 \|/, "| T2, T4, T5, T6, T8, T12, T22, T23 |")
      print
      if ($0 ~ /^\|[ \t]*T12[ \t]*\|/) print t23
      next
    }
    { print }
  ' "$SANDBOX/t23-row.md" "$SANDBOX/tasks-table.md"
  printf -- '\n## Verification Matrix\n'
} > "$EL"
awk -F'|' '/^\| T[0-9]+ / { r = $2; gsub(/ /, "", r); if (r != "T13" && r != "T14") printf "run/v1|ev=published|row=%s|commit=c|by=w|at=2026-10-20T00:00:00Z\n", r }' \
  "$EL" > "$(run_log "$EL")"

expect_eq "units_validate clears the escaped schedule too" "" \
  "$(call units_validate "$EL")"

ESC_T23="$(call units_rows "$EL" | awk -F'\t' '$1 == "T23"')"
expect_eq "T23's deps is the deps"     "T12"                "$(printf '%s\n' "$ESC_T23" | cut -f6)"
expect_contains "T23's task cell keeps its pipe" "PreToolUse|Bash" \
  "$(printf '%s\n' "$ESC_T23" | cut -f4)"

section "§ORDER — build, regression, review, release: units_validate refuses any other order naming the rows; units_order reads it"
# shellcheck disable=SC2086
o5 $O5_REG $O5_REV $O5_REL; o5log
expect_eq "ORD-1b units_order names the regression row of the ordered page" "T5|0" "$(call_out_rc units_order "$O5")"
# shellcheck disable=SC2086
o5 $O5_REV $O5_REL ${O5_REG/ 5 / 7 }
expect_eq "ORD-2b the regression after the review: units_order reads no order" "|1" "$(call_out_rc units_order "$O5")"
# shellcheck disable=SC2086
o5 $O5_REG $O5_REL
expect_eq "ORD-6 no review row: the regression ahead of the release validates, and is the order" "|0|T5" "$(ov)|$(call units_order "$O5")"
# shellcheck disable=SC2086
o5 $O5_REG $O5_REV
expect_eq "ORD-7 no release row: no order to read (rc 1)" "|1" "$(call_out_rc units_order "$O5")"

section "§AFTER-PUBLISH — after the release is the order the landing record published in, not the plan's step and table position"
AP_REPO="$SANDBOX/ap-repo"
git init -q "$AP_REPO" && mkdir -p "$AP_REPO/.bionic/docs/plans" "$AP_REPO/.bionic/docs/record/ap"
AP_P="$AP_REPO/.bionic/docs/plans/ap.plan.md"
AP_H="$(printf '%040d' 1)"
ap_state() { printf '%s|%s' "$(call_out_rc units_validate "$AP_P")" "$(call units_post_readers "$AP_P")"; }
AP_T9="$(printf 'T9\tpending\tunread')"

ap15() {  # <published row>... -> AP_P at 15, and its log
  local r
  { printf -- "$U_PAGE_GAP"
    printf '| %s | %s | %s | t | %s | 30 | REQ-1 | %s | — |\n' T1 4 build — 'lib/a.sh, .bionic/docs/record/w/T1.md' T5 5 test — .bionic/docs/record/w/T5.md \
      T6 6 review — .bionic/docs/record/w/T6.md T7 7 doc — CHANGELOG.md T8 4 build — 'lib/b.sh, .bionic/docs/record/w/T8.md' \
      T9 7 review T8 .bionic/docs/record/w/T9-adversarial.md; } > "$AP_P"
  AP_LOG="$(run_log "$AP_P")"; mkdir -p "${AP_LOG%/*}"
  printf 'run/v1|ev=%s|at=2026-10-12T00:00:00Z\n' 'step|n=7' 'approval|key=step3|by=fixture|said=approved' > "$AP_LOG"
  for r in "$@"; do printf 'run/v1|ev=published|row=%s|commit=%s|kind=queue|by=-|why=-|at=2026-10-12T00:00:00Z\n' "$r" "$AP_H"; done >> "$AP_LOG"
}

ap15 T1 T5 T6 T7 T8
expect_eq "AP-0 precondition: the log holds both the release row T7 and the fix row T8, T7 first" "T7 T8" \
  "$(awk -F'|' '{ for (i = 1; i <= NF; i++) if ($i ~ /^row=T[78]$/) printf "%s%s", (n++ ? " " : ""), substr($i, 5) }' "$AP_LOG")"
expect_eq "AP-1 the fix row published after the release: T9 reading its record is admitted (no line, rc 0) and listed for the card" \
  "|0|$AP_T9" "$(ap_state)"
ap15 T1 T5 T6 T8 T7
expect_eq "AP-2 the same plan with the log's order reversed, the fix published before the release: refused with the order text, nothing listed" \
  "$PO_ORD|1|" "$(ap_state)"
ap15
expect_eq "AP-3 the same plan with no landing in its log: plan order decides, and the step-4 fix row is not past the release (refused, nothing listed)" \
  "$PO_ORD|1|" "$(ap_state)"
ap15 T1 T5 T6 T7
expect_eq "AP-4 the fix row open and unpublished, the release published: it will publish past the release, so T9 is admitted and listed" \
  "|0|$AP_T9" "$(ap_state)"

AP_COPY="$AP_P.task-add-dry.4242"
ap_copy_state() { printf '%s|%s' "$(call_out_rc units_validate "$AP_COPY" "$1")" "$(call units_post_readers "$AP_COPY" "$1")"; }
ap15 T1 T5 T6 T7 T8; cp "$AP_P" "$AP_COPY"
AP_CS="$(ap_copy_state "$AP_P")"
expect_eq "AP-6 the copy of a plan whose record published the fix row after the release, judged with the plan as origin: admitted and listed as the plan is" \
  "$(ap_state)" "$AP_CS"
expect_eq "AP-6b …and that answer is an admission, so the equality above is not two refusals" "|0|$AP_T9" "$AP_CS"
expect_eq "AP-7 the control: the same copy with no origin names no record and is refused by plan order, nothing listed" "$PO_ORD|1|" "$(ap_copy_state "")"
ap15 T1 T5 T6 T8 T7
expect_eq "AP-8 the copy with the origin whose record published the fix row BEFORE the release: refused with the order text, as the plan is" \
  "$PO_ORD|1|" "$(ap_copy_state "$AP_P")"
rm -f "$AP_COPY"

section "§JUDGE — covered at the last green whole run's head; past it each commit owes its row's suites, never a second whole run"

JR="$SANDBOX/judge-repo"
git init -q "$JR"
printf 'a\n' > "$JR/a.sh"; git -C "$JR" add a.sh; git -C "$JR" commit -qm H
JH="$(git -C "$JR" rev-parse HEAD)"
printf 'b\n' > "$JR/b.sh"; git -C "$JR" add b.sh; git -C "$JR" commit -qm H1
JH1="$(git -C "$JR" rev-parse HEAD)"
git -C "$JR" commit -q --allow-empty -m H2
JH2="$(git -C "$JR" rev-parse HEAD)"
JP="$(plan_fixture --current 5 "$SANDBOX/judge/plans/judge.plan.md" task)"
printf 'run/v1|ev=proof|kind=regression|head=%s|evidence=whole.log|at=2026-10-20T00:00:00Z\n' "$JH" >> "$(plan_fixture_log "$JP")"
judge() { bash -c '. "$1" >/dev/null 2>&1 || exit 127; _proof_floor_judge "$2" "$3" "$4"' _ "$PROOF_LIB" "$JP" "$JR" "$1"; }
unproved() { printf 'uncovered\tcommit %.12s (no landing row) is not proved: no run of its row\047s suites is recorded at it' "$1"; }

expect_eq "the fixture's three heads are three commits" "3" \
  "$(printf '%s\n%s\n%s\n' "$JH" "$JH1" "$JH2" | sort -u | grep -c '^[0-9a-f]\{40\}$' | tr -d ' ')"
expect_eq "head H, the last green whole run's head: covered" "covered" "$(judge "$JH")"
expect_eq "head H+1, a commit no landing proves: named, and no whole run asked" "$(unproved "$JH1")" "$(judge "$JH1")"
expect_eq "H+2 changed no file, so the judge names H+1 still" "$(unproved "$JH1")" "$(judge "$JH2")"

bash -c '. "$1" && RUN_LOG="$2" LOG_AT=2026-01-01T00:00:00Z log_append verdict row=T1 "commit=$3" suite=a.test.sh result=green \
  log=a.log admitted=1000 width=1 "reads=$4"' _ "${LINE_LIB%/*}/log.sh" "$SANDBOX/judge-rec.log" "$JH1" "$(printf '%064d' 7)"
proved() { bash -c '. "$1" >/dev/null 2>&1 || exit 127; _line_proved "$2" a.test.sh "$3"; echo "rc=$?"' _ "$LINE_LIB" "$SANDBOX/judge-rec.log" "$1"; }
expect_eq "a verdict at a commit proves its suite at that commit" "$(printf '%s\nrc=0' "$JH1")" "$(proved "$JH1")"
expect_eq "…and a reads key in its place is refused" "rc=1" "$(proved "reads=$(printf '%064d' 7)")"

expect_eq "a release commit with the check suite and a promoted ADR, a check and its readers green at it: release" "$(printf 'cover %s release\nrc=0' "$RH")" "$(cover)"

section "§WALK — the regression walk excuses a release commit whose check passed, as the judge's cover reads it"

expect_eq "WALK-0 the release commit built above, CHANGELOG.md among its paths, a check passing at it: excused (rc 0)" "rc=0" \
  "$(bash -c '. "$1" >/dev/null 2>&1 || exit 127; _proof_past_f "$2" "$3" "$4" "$5" ""; echo "rc=$?"' _ "$PROOF_LIB" "$RP" "$RR" "$RB" "$RH" </dev/null)"

section "§SECOND — regression-run at a head past the plan's whole run runs it again, and at the head the run read too"

# FIXTURE FIDELITY: one real repository; the plan bound to a session through the product's own binder; the whole run
# recorded through the product's own writers (tests/lib/regression-fixture.sh); the project's regression writes a marker
# file, so a run that started leaves proof of it and a refusal leaves none.
# fails-when: a head past the recorded whole run is refused a run of the declared regression, or the head the whole run read is.
SEC_SID="5d4c3b2a-1f0e-4d9c-8b7a-6f5e4d3c2b1a"
SEC_ROOT="$SANDBOX/second"; mkdir -p "$SEC_ROOT"; SEC="$SEC_ROOT/repo"
SEC_PLAN="$SEC/.bionic/docs/plans/epic-99-fixture/wave-01-second.plan.md"; SEC_REL="record/wave-01-second"
mkdir -p "$SEC/.bionic/tmp" "${SEC_PLAN%/*}" "$SEC/.bionic/docs/$SEC_REL"
sec_git() { git -C "$SEC" "$@"; }
sec_git init -q; sec_git checkout -q -b wave/01-second
printf '.bionic/\n' > "$SEC/.gitignore"; printf 'one\n' > "$SEC/a.sh"
printf 'regression-command: touch %s/ran\n' "$SEC_ROOT" > "$SEC/.bionic/config.yaml"
sec_git add -A; sec_git commit -qm base; SEC_H="$(sec_git rev-parse HEAD)"
printf -- '---\ngoverning-skill: canonical-sdlc\ncanonical_sdlc_version: 15\nintent: build\nrigor: double\nscale: wave\nworking-branch: wave/01-second\nintegration-branch: main\n---\n# plan\n\n## Tasks\n\n| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n| T1 | 4 | build | b | — | 30 | R | a.sh | — |\n| T2 | 5 | test | the whole run | — | 30 | R | record/T2.md | — |\n| T3 | 7 | doc | rel | — | 30 | R | CHANGELOG.md | — |\n' > "$SEC_PLAN"
printf 'run/v1|ev=step|n=5|at=2026-10-20T00:00:00Z\n' > "$(run_log "$SEC_PLAN")"
bound_marker "$SEC" "$SEC_SID" "$SEC_PLAN" >/dev/null 2>&1 || :
# The verb asks its gate for the whole machine, and a gate on the host's reading waits while the host is busy, as it is
# whenever this file runs beside others; the section's own gate reads a quiet machine planted through the readers' pins.
sec_poke() {  # -> SEC_OUT (stdout and stderr), SEC_RC: regression-run [flags…] as the bound session, in the repository
  SEC_RC=0
  SEC_OUT="$(cd "$SEC" && env CLAUDE_CODE_SESSION_ID="$SEC_SID" HOME="$SEC_ROOT/home" CLAUDE_CONFIG_DIR="$SEC_ROOT/config" \
    BIONIC_GATE_DIR="$SEC_ROOT/gate" BIONIC_PROBE_CORES=8 BIONIC_PROBE_USED_PCT=30 BIONIC_PROBE_BUSY_CORES=1.0 \
    BIONIC_PROBE_BUSY_CORES_5M=1.0 bash "${BIONIC_HOOKS_DIR}/session-poker.sh" regression-run "$@" 2>&1)" || SEC_RC=$?
}
sec_ran() { [ -e "$SEC_ROOT/ran" ] && printf yes || printf no; }
sec_logs() { find "$SEC/.bionic/docs/$SEC_REL" -name 'regression-run-*.log' | wc -l | tr -d ' '; }
sec_rec() { run_log "$SEC_PLAN"; }
sec_runline() { cat "$(sec_rec)" 2>/dev/null | /usr/bin/grep -F "|ev=run|log=$SEC_REL/$1|" | log_untag || :; }
printf 'all green\n' | regression_fixture "$SEC_PLAN" "$SEC/.bionic/docs/$SEC_REL/regression-run-$SEC_H.log" "$SEC_H" 0 0
expect_eq "SEC-0 precondition: the record holds a whole run at H, clean, and no run has started" "1|no|1" \
  "$(sec_runline "regression-run-$SEC_H.log" | /usr/bin/grep -c "^run/v1|ev=run|log=$SEC_REL/regression-run-$SEC_H.log|head=$SEC_H|dirty=0|")|$(sec_ran)|$(sec_logs)"

sec_poke --for T2
expect_eq "SEC-2 the working head is H, the head the whole run read: not refused by this arm — the regression starts (exit 0, marker written)" \
  "0|yes" "$SEC_RC|$(sec_ran)"
expect_contains "SEC-2b …and its run line names the starter, the orchestrator by default, and the planned run it answers" "|starter=orchestrator|answers=T2|at=" \
  "$(sec_runline "regression-run-$SEC_H-2.log")"
rm -f "$SEC_ROOT/ran"
printf 'two\n' > "$SEC/a.sh"; sec_git commit -qam 'a fix row lands'; SEC_H1="$(sec_git rev-parse HEAD)"
SEC_N="$(sec_logs)"
sec_poke --starter someone
expect_eq "SEC-3 --starter that is neither of the two: a usage error (exit 2), nothing ran, no log" "2|no|$SEC_N" "$SEC_RC|$(sec_ran)|$(sec_logs)"
expect_contains "SEC-3b …naming the two starters" "regression-run --starter takes orchestrator or person." "$SEC_OUT"
d="$SEC_ROOT/config/projects/$(bash -c '. "$1/detect.sh" >/dev/null 2>&1; project_slug "$2"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$SEC")"; mkdir -p "$d" "$SEC/.bionic/tmp"; printf 'root=%s\nstarted=2026-10-14T00:00:00Z\ncwd=%s\n' "${BIONIC_HOOKS_DIR%/*}" "$SEC" > "$SEC/.bionic/tmp/loaded-$SEC_SID.state"; { cat "$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move/frame.jsonl"; jq -c --arg t 'the user asked for a second run' '.message.content = $t' "$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move/typed.jsonl"; } > "$d/$SEC_SID.jsonl"
sec_poke --starter person
expect_eq "SEC-1 the working head is H+1, past the whole run at H: the regression runs (exit 0, marker written, one more log)" \
  "0|yes|$((SEC_N + 1))" "$SEC_RC|$(sec_ran)|$(sec_logs)"
expect_contains "SEC-1b …and the verb reports the run at H+1, with its log" \
  "regression-run — head=$SEC_H1 dirty=0 rc=0 evidence=$SEC_REL/regression-run-$SEC_H1.log" "$SEC_OUT"
expect_absent "SEC-1c …and no refusal names the whole run at H" "runs once" "$SEC_OUT"
expect_contains "SEC-1d …and its run line names the person as its starter, with their latest message and no way back" \
  "|latest=the user asked for a second run|undo=none: a whole run is not undone; its log stays|" "$(sec_runline "regression-run-$SEC_H1.log")"
expect_contains "SEC-1e …the starter first" "|starter=person|by=" "$(sec_runline "regression-run-$SEC_H1.log")"
expect_contains "SEC-1f …and answers no planned row, so it counts as an unplanned run" "|answers=unplanned|unplanned=1/1|" "$(sec_runline "regression-run-$SEC_H1.log")"
expect_eq "SEC-4 each run the gate admitted read the section's planted machine, never the host's load" "1.0" \
  "$(sed -n 's/^load=//p' "$SEC_ROOT"/gate/requests/[0-9]* 2>/dev/null | sort -u | paste -sd' ' -)"

section "§DEBT — the review-born count: exempt under fix-policy: or counted, and the three task-add rules each held by a row a removal turns red"
# FIXTURE FIDELITY: planted plans at 15, the page's nine cells and the run's log, the born events as `task-add --born`
# writes them; every task-add is the real verb, run as a session bound to the plan, against the shipped tree and against
# a copy with one rule removed.
# fails-when: the reader calls an exempt row counted or a promoted or carried one exempt; the landing line prints one
# total; the cap refusal or the count on task-add's line is removed and no row here goes red.

DBR="$(db_repo reader)"
DB_ROWS="$(db_row T3 lib/x.sh)
$(db_row T4 lib/y.sh)
$(db_row T6 lib/z.sh)
$(db_row T7 lib/w.sh)
$(db_row T8 lib/v.sh)"
DB_LEDS="$(db_led T3 'review S2 on')
$(db_led T4 "review S3 on of=$DB_OWN/rev.md#1 promoted")
$(db_led T6 "review S2 on of=$DB_CARRIED/critic.md#1")
$(db_led T7 "review S1 off of=$DB_OWN/rev.md#2")
$(db_led T8 'regression a.test.sh of=floor')"
PDR="$(db_plan "$DBR" 2 "$DB_ROWS" "$DB_LEDS")"
expect_eq "DEBT-1 units_born_counted: the policy's own rows exempt, the promoted, the carried and the regression-born rows counted" \
  "T3	S2 on	exempt
T4	S3 on	counted
T6	S2 on	counted
T7	S1 off	exempt
T8	regression	counted" "$(db_lib units_born_counted "$PDR")"
PDR1="$(db_plan "$DBR" 2 "$DB_ROWS" "$DB_LEDS" 'fix-policy: S1')"
expect_eq "DEBT-2 the policy is the plan's own: at fix-policy: S1 the S2 on row is counted, the S1 off row still exempt" \
  "T3	S2 on	counted
T4	S3 on	counted
T6	S2 on	counted
T7	S1 off	exempt
T8	regression	counted" "$(db_lib units_born_counted "$PDR1")"
PDR="$(db_plan "$DBR" 2 "$DB_ROWS" "$DB_LEDS")"
expect_eq "DEBT-3 the landing line prints the counted rows against the cap, the exempt ones beside, in its growth line" \
  "rows: 3 planned · 5 added, no forecast stated · 3 of cap 2 counted (2 exempt)"$'\n'"added: T3 · no cause recorded ; T4 · no cause recorded ; T6 · no cause recorded ; T7 · no cause recorded ; T8 · regression a.test.sh" \
  "$(bash -c '. "$1/line.sh" >/dev/null 2>&1 || exit 9; _line_growth "$2"' _ "$REPO_ROOT/payload/scripts/lib" "$PDR")"

db_cap() {  # <poker> -> green when a counted row past fix-cap: 1 is refused naming the count and its exit
  local r p
  r="$(db_repo cap)"
  p="$(db_plan "$r" 1 "$(db_row T3 lib/c1.sh)" "$(db_led T3 "review S2 on of=$DB_CARRIED/critic.md#1")" 'fix-cap-raiser: person')"
  db_poke "$1" "$r" T6 lib/c2.sh "$DB_CARRIED/critic.md#2"
  case "$DB_RC|$DB_OUT" in
    "1|"*"task-add refused — rows born of a review or of the orchestrator's own call: 1 of cap 1 are counted (0 exempt under fix-policy: S1,S2-on); T6 stands in the plan unborn, the person's to remove; this finding goes to the review findings disposition, or the person raises the cap: set fix-cap=2 at the card."*) echo green ;;
    "0|"*) echo "red: admitted" ;;
    *) echo "red: $DB_RC" ;;
  esac
}
db_count() {  # <poker> -> green when task-add's line says the row was exempt, and a counted one its count
  local r p a b
  r="$(db_repo count)"
  p="$(db_plan "$r" 2 "" "")"
  db_poke "$1" "$r" T6 lib/e.sh 'review S2 on'; a="$DB_RC|$(printf '%s\n' "$DB_OUT" | /usr/bin/grep 'is review-born')"
  db_poke "$1" "$r" T7 lib/c1.sh "$DB_CARRIED/critic.md#1"; b="$DB_RC|$(printf '%s\n' "$DB_OUT" | /usr/bin/grep 'is review-born')"
  case "$a" in "0|"*" · exempt under fix-policy: S1,S2-on") : ;; "0|"*) echo "red: no exempt"; return ;; *) echo "red: $a"; return ;; esac
  case "$b" in "0|"*" · counted 1 of 2") echo green ;; "0|"*) echo "red: no count" ;; *) echo "red: $b" ;; esac
}
expect_eq "DEBT-4 the cap: a counted row past fix-cap: 1 is refused, naming the count and its exit" "green" "$(db_cap "$DB_POKER")"
expect_eq "DEBT-6 task-add's line says which count it applied: exempt under the policy, or counted <n> of <cap>" "green" "$(db_count "$DB_POKER")"

DBM_CAP="$(db_mutant cap 'die "task-add refused — [$]LINE_CAP_COUNTS: ')"
expect_eq "DEBT-7 precondition: the cap mutant removes the one cap refusal, parses, and differs" "1 0 differs" "$(db_mut_ok cap "$DBM_CAP")"
expect_eq "DEBT-7b with the cap refusal removed, DEBT-4's check goes red: the counted row past the cap is admitted" "red: admitted" "$(db_cap "$DBM_CAP")"
DBM_COUNT="$(db_mutant count 'say "task-add — [$]TA_ID is review-born ')"
expect_eq "DEBT-9 precondition: the count mutant removes the one line, parses, and differs" "1 0 differs" "$(db_mut_ok count "$DBM_COUNT")"
expect_eq "DEBT-9b with the count line removed, DEBT-6's check goes red: the row lands and its line says no count" "red: no exempt" "$(db_count "$DBM_COUNT")"

section "§OWN — a row born on the orchestrator's own call is counted by the one counter, refused past the cap or outside the plan's files"
# The plan's files are the Files cells of its other rows; the cell carries ` · born: own` as an edit writes it.
# fails-when: an own-call row is not counted against fix-cap:, one past the cap or naming a file no other row names is
# taken, one inside both is refused, or its born event does not say who made it.
OW_R="$(db_repo own-in)"; OW_P="$(db_plan "$OW_R" 2 "" "")"
db_poke "$DB_POKER" "$OW_R" T6 a.sh own
expect_eq "OWN-1 inside the plan's files and under the cap, task-add --born own takes the row (exit 0) and says its count" \
  "0|yes" "$DB_RC|$(own_has "$DB_OUT" "T6 is born on the orchestrator's own call · counted 1 of 2")"
expect_regex "OWN-1b …its one born event says it was the orchestrator's call" '\|reason=own\|.*by=orchestrator\|' "$(own_ev "$OW_R" T6)"
expect_eq "OWN-1c …and the one counter counts it against fix-cap:" "T6	own	counted" "$(db_lib units_born_counted "$OW_P")"
expect_contains "OWN-1d AC-35.1 …and its own call carries the row's size as the minutes it adds" "|belongs=lib|adds=30|opinion=o" \
  "$(/usr/bin/grep -h '|ev=ruling|.*|row=T6|' "$(db_log "$OW_R")" 2>/dev/null || true)"
OW_R="$(db_repo own-adds)"; OW_P="$(db_plan "$OW_R" 2 "" "")"
db_poke "$DB_POKER" "$OW_R" T6 a.sh own --adds 5
expect_eq "OWN-1e AC-35.1 a row's size is its minutes: task-add --adds is the usage error (exit 2), and nothing is born" "2|yes|" \
  "$DB_RC|$(own_has "$DB_OUT" "task-add takes no --adds")|$(own_ev "$OW_R" T6)"
OW_R="$(db_repo own-cap)"
OW_P="$(db_plan "$OW_R" 1 "$(db_row T3 lib/c1.sh)" "$(db_led T3 "review S2 on of=$DB_CARRIED/critic.md#1")" 'fix-cap-raiser: person')"
db_poke "$DB_POKER" "$OW_R" T6 a.sh own
expect_eq "OWN-2 one past fix-cap: 1 is refused (exit 1), naming the count and the person's words that raise it" "1|yes|yes" \
  "$DB_RC|$(own_has "$DB_OUT" "born: own is past fix-cap: 1 of cap 1 rows are counted")|$(own_has "$DB_OUT" "set fix-cap=2 at the card")"
expect_eq "OWN-2b …and no born event is written for it, while the counted row's stands" "|yes" \
  "$(own_ev "$OW_R" T6)|$([ -n "$(own_ev "$OW_R" T3)" ] && echo yes)"
OW_R="$(db_repo own-out)"; OW_P="$(db_plan "$OW_R" 2 "" "")"
db_poke "$DB_POKER" "$OW_R" T6 "a.sh, lib/zz.sh" own
expect_eq "OWN-3 a row naming a file no other row names is refused (exit 1), naming that file alone" "1|yes|" \
  "$DB_RC|$(own_has "$DB_OUT" "born: own names files outside the plan's: lib/zz.sh, so the fix is the person's to rule")|$(own_has "$DB_OUT" "a.sh, lib/zz.sh")"
expect_eq "OWN-3b …and no born event is written for it" "" "$(own_ev "$OW_R" T6)"
OW_R="$(db_repo own-late)"; OW_P="$(db_plan "$OW_R" 2 "" 'approval|key=release|by=fixture|said=approved')"
db_poke "$DB_POKER" "$OW_R" T6 a.sh own
expect_eq "OWN-4 after the release approval the row is the person's: refused (exit 1)" "1|yes|" \
  "$DB_RC|$(own_has "$DB_OUT" "born: own comes after the release approval")|$(own_ev "$OW_R" T6)"
OW_R="$(db_repo own-mix)"; OW_P="$(db_plan "$OW_R" 1 "$(db_row T3 a.sh)" "$(db_led T3 own)" 'fix-cap-raiser: person')"
db_poke "$DB_POKER" "$OW_R" T6 lib/c1.sh "$DB_CARRIED/critic.md#1"
expect_eq "OWN-5 one counter: an own-call row fills the cap a carried review row then meets (exit 1)" "1|yes" \
  "$DB_RC|$(own_has "$DB_OUT" "1 of cap 1 are counted")"
OW_R="$(db_repo own-unkept)"; OW_P="$(db_plan "$OW_R" 2 "" 'approval|key=step3|by=fixture|said=approved|sum=1 1')"
db_poke "$DB_POKER" "$OW_R" T6 a.sh own
expect_eq "OWN-5b the plan's approval standing with no text of it kept, the cap is unread: refused (exit 1), naming the way back" \
  "1|yes" "$DB_RC|$(own_has "$DB_OUT" "plan-amend shows the plan as it stands, then approve plan")"
own_raises() { /usr/bin/grep -c '|ev=raise|allowance=fix-cap|from=1|to=2|by=orchestrator|row=T6|' "$(db_log "$1")" 2>/dev/null || true; }
own_born_n() { /usr/bin/grep -c "|ev=born|row=T6|" "$(db_log "$1")" 2>/dev/null || true; }
own_cap_row() {  # <label> -> a plan at its cap of 1 with T3 counted, the orchestrator raising, T6 edited in and not yet born
  OW_R="$(db_repo "$1")"; OW_P="$(db_plan "$OW_R" 1 "$(db_row T3 a.sh)" "$(db_led T3 own)" "")"
  awk -v r="| T6 | 4 | build | Fix T6. The defect is gone. · born: review | — | 30 | REQ-1 | lib/c1.sh | — |" '/^\| T5 \| 5 \|/ { sub(/T1, T2/, "&, T6") } { print } /^\| T5 \| 5 \|/ { print r }' "$OW_P" > "$OW_P.t" && mv "$OW_P.t" "$OW_P"
  db_cause "$OW_P" T6
}
own_cap_row own-raise-nowhy
db_ta "$DB_POKER" "$OW_R" T6 lib/c1.sh "$DB_CARRIED/critic.md#1"
expect_eq "OWN-6a AC-16.1 the cap full and no --why: a raise says why, so the row is refused (exit 1) naming it, and no raise and no born event is written" \
  "1|yes|0|0" "$DB_RC|$(own_has "$DB_OUT" "a raise of fix-cap says why: task-add T6 --born")|$(own_born_n "$OW_R")|$(own_raises "$OW_R")"
db_ta "$DB_POKER" "$OW_R" T6 lib/c1.sh "$DB_CARRIED/critic.md#1" --why 'the cap is full and the row is owed'
expect_eq "OWN-6a2 …and with its --why the same row is born (exit 0), one raise, and the raise's event holds the reason and the row's size as its minutes" \
  "0|1|1|1" "$DB_RC|$(own_raises "$OW_R")|$(own_born_n "$OW_R")|$(/usr/bin/grep -c '|ev=raise|allowance=fix-cap|from=1|to=2|by=orchestrator|row=T6|why=the cap is full and the row is owed|adds=30|' "$(db_log "$OW_R")")"
own_cap_row own-raise-refused
chmod a-w "$(db_log "$OW_R")"
db_ta "$DB_POKER" "$OW_R" T6 lib/c1.sh "$DB_CARRIED/critic.md#1" --why 'the cap is full and the row is owed'
expect_eq "OWN-6 the raise refused (the log unwritable after the cap check): exit 1, the refusal printed, no born event and no raise written" \
  "1|yes|0|0" "$DB_RC|$(own_has "$DB_OUT" "task-add — the raise of fix-cap for T6 could not be appended to the run's log; nothing is born. Run task-add T6 again.")|$(own_born_n "$OW_R")|$(own_raises "$OW_R")"
chmod u+w "$(db_log "$OW_R")"
db_ta "$DB_POKER" "$OW_R" T6 lib/c1.sh "$DB_CARRIED/critic.md#1" --why 'the cap is full and the row is owed'
expect_eq "OWN-6b …and with the log writable again, task-add T6 raises once and births the row (exit 0)" "0|1|1" "$DB_RC|$(own_raises "$OW_R")|$(own_born_n "$OW_R")"
own_cap_row own-raise-stands
printf 'run/v1|ev=raise|allowance=fix-cap|from=1|to=2|by=orchestrator|row=T6|at=2026-10-20T00:01:00Z\n' >> "$(db_log "$OW_R")"
db_ta "$DB_POKER" "$OW_R" T6 lib/c1.sh "$DB_CARRIED/critic.md#1"
expect_eq "OWN-7 a raise written and no row born (the birth failed after it): task-add T6 again reads the raised cap, writes no second raise, and births the row (exit 0)" \
  "0|1|1|yes" "$DB_RC|$(own_raises "$OW_R")|$(own_born_n "$OW_R")|$(own_has "$DB_OUT" "counted 2 of 2")"
# The mutant appends the born event before the raise: the swapped copy parses, differs, and the refused raise then names the born event.
own_swap_mutant() {  # -> the mutant poker's path: the raise block moved to the line that says the row is born
  local m
  m="$(db_mutant swap 'no line matches this')"
  awk '/^    if \[ -n "\$\{TA_RAISED:-\}" \]/ { hold = 1 } hold { buf = buf $0 "\n"; if ($0 ~ /^    fi$/) hold = 0; next }
    { lines[++n] = $0 } END { for (i = 1; i <= n; i++) { if (lines[i] ~ /say "task-add — \$TA_ID is born:/) printf "%s", buf; print lines[i] } }' \
    "${BIONIC_HOOKS_DIR}/poker/plan.sh" > "${m%/session-poker.sh}/poker/plan.sh"
  printf '%s' "$m"
}
OW_MUT="$(own_swap_mutant)"
expect_eq "OWN-8 precondition: the swapped copy parses and differs" "0 differs" \
  "$(bash -n "${OW_MUT%/session-poker.sh}/poker/plan.sh" >/dev/null 2>&1; echo $?) $(cmp -s "${OW_MUT%/session-poker.sh}/poker/plan.sh" "${BIONIC_HOOKS_DIR}/poker/plan.sh" && echo same || echo differs)"
own_cap_row own-raise-mutant
chmod a-w "$(db_log "$OW_R")"
db_ta "$OW_MUT" "$OW_R" T6 lib/c1.sh "$DB_CARRIED/critic.md#1" --why 'the cap is full and the row is owed'
chmod u+w "$(db_log "$OW_R")"
expect_eq "OWN-8b with the born event appended before the raise, OWN-6's check goes red: the refusal names the born event, not the raise" \
  "1|" "$DB_RC|$(own_has "$DB_OUT" "the raise of fix-cap for T6 could not be appended")"
OW_R="$(db_repo own-tests)"; OW_P="$(db_plan "$OW_R" 2 "" "")"; db_op '{\"ok\": true}'
db_poke "$DB_POKER" "$OW_R" T6 "a.sh, tests/zz.test.sh, tests/lib/zz.sh" own
expect_eq "OWN-9 a row naming a suite and a test library file no other row names is born (exit 0) on the orchestrator's call, the stub's opinion asked once" \
  "0|yes|1" "$DB_RC|$([ -n "$(own_ev "$OW_R" T6)" ] && echo yes)|$(db_op_n)"
OW_R="$(db_repo own-tests-mix)"; OW_P="$(db_plan "$OW_R" 2 "" "")"
db_poke "$DB_POKER" "$OW_R" T6 "a.sh, tests/zz.test.sh, lib/zz.sh" own
expect_eq "OWN-9b control: the same suite beside a code file outside the plan is refused (exit 1), naming the code file alone, nothing born" "1|yes|" \
  "$DB_RC|$(own_has "$DB_OUT" "born: own names files outside the plan's: lib/zz.sh, so")|$(own_ev "$OW_R" T6)"
OW_R="$(db_repo own-tests-deep)"; OW_P="$(db_plan "$OW_R" 2 "" "")"
db_poke "$DB_POKER" "$OW_R" T6 "a.sh, tests/fixtures/zz.sh, tests/sub/zz.test.sh" own
expect_eq "OWN-9c a fixture, and a suite in a folder below tests/, are held as any other file (exit 1), both named" "1|yes" \
  "$DB_RC|$(own_has "$DB_OUT" "outside the plan's: tests/fixtures/zz.sh, tests/sub/zz.test.sh, so")"

section "§RETURNS — a fix names the fix it follows: unrelated fixes to one file are registered unasked, and a fault's second return is refused until its section states a cause and a remedy"
# FIXTURE FIDELITY: §DEBT's plans, with T3, T4 and T6 born on lib/x.sh as `task-add --born` writes them; the section an
# edit of the plan writes for a row; the real verb, against the shipped tree and against a copy with one rule removed.
# fails-when: a fourth fix to one file, tied to no earlier fix by a follows: line, is refused or asked about; a row whose
# section follows a fix is not counted into the chain, or a chain of two is let through with no remedy line, with no call
# or ruling, or with a call the second opinion has not weighed; a call is taken on a row that is no second return; a
# follows: line naming no row, a row no born event shows, or the row itself is born.
rt_sec() {  # <plan> <id> <line>... -> the row's section, as an edit of the plan writes it
  local p="$1" id="$2"; shift 2
  { printf '\n## %s — Fix %s\n\n' "$id" "$id"; printf '%s\n' "$@"; } >> "$p"
}
rt_world() {  # <label> -> RT_R, RT_P: T3, T4 and T6 born on lib/x.sh, T4's section following T3; the stub opinion passing
  RT_R="$(db_repo "rt-$1")"
  RT_P="$(db_plan "$RT_R" 9 "$(db_row T3 lib/x.sh)
$(db_row T4 lib/x.sh)
$(db_row T6 lib/x.sh)" "$(db_led T3 'review S2 on')
$(db_led T4 'review S2 on')
$(db_led T6 'review S2 on')")"
  rt_sec "$RT_P" T4 'follows: T3' 'changes: none'
  db_op '{\"ok\": true}'
}
rt_add() {  # <poker> <section line>... -> DB_OUT, DB_RC: T7 on lib/x.sh with its section holding the lines, RT_ARGS after --born
  local p="$1"; shift
  rt_sec "$RT_P" T7 "$@" 'changes: none'
  db_poke "$p" "$RT_R" T7 lib/x.sh 'review S2 on' ${RT_ARGS[@]+"${RT_ARGS[@]}"}
}
rt_born() { /usr/bin/grep -c '|ev=born|row=T7|' "$(db_log "$RT_R")" || :; }
rt_asks() { /usr/bin/grep -c '|ev=ask|key=fourth-fix:T7|' "$(db_log "$RT_R")" || :; }
rt_rulings() { /usr/bin/grep -c '|ev=ruling|' "$(db_log "$RT_R")" || :; }
RT_CALL=(--call 'the reader is rebuilt' --cause 'the cache is read twice' --belongs lib/x.sh)
RT_ARGS=()
rt_world chain; rt_sec "$RT_P" T7 'follows: T4' 'changes: none'; rt_sec "$RT_P" T10 'follows: T11'; rt_sec "$RT_P" T12 'follows: T12'
rt_sec "$RT_P" T13 'follows: the first fix'
rt_rc() { db_lib units_returns "$RT_P" "$1" >/dev/null 2>&1; echo $?; }
expect_eq "RET-1 AC-14.2 units_returns lists the fixes a row follows, nearest first: T7 follows T4, which follows T3" "T4
T3" "$(db_lib units_returns "$RT_P" T7)"
expect_eq "RET-1b …a row following one fix lists that one, and a row following none lists none (exit 0)" "T3|0|0" \
  "$(db_lib units_returns "$RT_P" T4)|$(rt_rc T4)|$(rt_rc T3)"
expect_eq "RET-1c …a line naming a row no born event shows is 4 and prints it, one naming the row itself 5, one naming no row id 3" "T11|4|5|3" \
  "$(db_lib units_returns "$RT_P" T10)|$(rt_rc T10)|$(rt_rc T12)|$(rt_rc T13)"

rt_world free; rt_add "$DB_POKER"
expect_eq "RET-2 AC-14.1 a fourth fix to lib/x.sh whose section follows no fix is registered with no question (exit 0): born, no opinion asked, no ask opened" "0|1|0|0" \
  "$DB_RC|$(rt_born)|$(db_op_n)|$(rt_asks)"
rt_world first; rt_add "$DB_POKER" 'follows: T3'
expect_eq "RET-2b a fix that follows T3, which follows nothing, is a first return: registered unasked (exit 0), and not said to be a second" "0|1|0|0" \
  "$DB_RC|$(rt_born)|$(db_op_n)|$(printf '%s\n' "$DB_OUT" | /usr/bin/grep -c 'second return' || :)"
rt_world second; rt_add "$DB_POKER" 'follows: T4'
expect_eq "RET-3 AC-14.3 a fix that follows T4, which follows T3, is a second return: refused (exit 1) for the remedy its section lacks, nothing born, no ask opened, no opinion asked" "1|0|0|0" \
  "$DB_RC|$(rt_born)|$(rt_asks)|$(db_op_n)"
expect_contains "RET-3b …the refusal names the chain and the missing line" "a second return of one fault: T7 follows T4, which follows T3, and its section states no remedy line" "$DB_OUT"
rt_world ask; rt_add "$DB_POKER" 'follows: T4' 'remedy: the reader stops reading the cache twice'
expect_eq "RET-4 with its remedy and neither a call nor a ruling the second return is refused (exit 1): nothing born, no opinion asked, the ask fourth-fix:T7 open" "1|0|0|1" \
  "$DB_RC|$(rt_born)|$(db_op_n)|$(rt_asks)"
expect_contains "RET-4b …naming the call that registers it" "--call '<what changed in the approach>' --cause '<why>' --belongs '<where>'" "$DB_OUT"
RT_ARGS=("${RT_CALL[@]}")
rt_world call; rt_add "$DB_POKER" 'follows: T4' 'remedy: the reader stops reading the cache twice'
expect_eq "RET-5 on the orchestrator's call the second return is born (exit 0): the opinion asked once, one call recorded" "0|1|1|1" "$DB_RC|$(rt_born)|$(db_op_n)|$(rt_rulings)"
expect_contains "RET-5b …the tool says it is a second return" "T7 is a second return of one fault: T7 follows T4, which follows T3" "$DB_OUT"
expect_contains "RET-5c …and the call is written as a fourth fix's, its words carrying the remedy the opinion judged" \
  "|by=fourth-fix|text=the reader is rebuilt — remedy: the reader stops reading the cache twice|" "$(/usr/bin/grep '|ev=ruling|' "$(db_log "$RT_R")")"
rt_world callnorem; rt_add "$DB_POKER" 'follows: T4'
expect_eq "RET-5d the call with no remedy line in the section is refused (exit 1): nothing born, no opinion asked, no call recorded" "1|0|0|0" \
  "$DB_RC|$(rt_born)|$(db_op_n)|$(rt_rulings)"
rt_world callfirst; rt_add "$DB_POKER" 'follows: T3' 'remedy: the reader is rebuilt'
expect_eq "RET-5e --call on a first return is refused (exit 1): nothing born, no opinion asked, no call recorded" "1|0|0|0" \
  "$DB_RC|$(rt_born)|$(db_op_n)|$(rt_rulings)"
expect_contains "RET-5f …saying the row is no second return" "T7 is none" "$DB_OUT"
RT_ARGS=()
rt_world unborn; rt_add "$DB_POKER" 'follows: T11'
expect_eq "RET-6 a follows: line naming a row no born event shows is refused (exit 1), nothing born" "1|0" "$DB_RC|$(rt_born)"
expect_contains "RET-6b …naming that row" "says it follows T11, and no born event of the run names that row as a fix" "$DB_OUT"
rt_world noname; rt_add "$DB_POKER" 'follows: the first fix'
expect_eq "RET-6c a follows: line naming no row id is refused (exit 1), nothing born" "1|0" "$DB_RC|$(rt_born)"
rt_world itself; rt_add "$DB_POKER" 'follows: T7'
expect_eq "RET-6d a row that follows itself is refused (exit 1), nothing born" "1|0" "$DB_RC|$(rt_born)"

rt_ask() {  # <poker> -> green when a second return with its remedy and no call is refused
  rt_world mut-ask; RT_ARGS=(); rt_add "$1" 'follows: T4' 'remedy: the reader stops reading the cache twice'
  case "$DB_RC|$DB_OUT" in
    "1|"*"task-add refused — a second return of one fault: T7 follows T4, which follows T3; T7 stands"*) echo green ;;
    "0|"*) echo "red: admitted" ;;
    *) echo "red: $DB_RC" ;;
  esac
}
rt_lack() {  # <poker> -> green when a second return with a call and no remedy line is refused
  rt_world mut-lack; RT_ARGS=("${RT_CALL[@]}"); rt_add "$1" 'follows: T4'; RT_ARGS=()
  case "$DB_RC|$DB_OUT" in
    "1|"*"and its section states no remedy line"*) echo green ;;
    "0|"*) echo "red: admitted" ;;
    *) echo "red: $DB_RC" ;;
  esac
}
expect_eq "RET-7 the shipped verb passes both checks" "green|green" "$(rt_ask "$DB_POKER")|$(rt_lack "$DB_POKER")"
RTM_ASK="$(db_mutant ret-ask 'die "task-add refused — [$]TA_RETURN; ')"
expect_eq "RET-7b precondition: the ask mutant removes the one refusal, parses, and differs" "1 0 differs" "$(db_mut_ok ret-ask "$RTM_ASK")"
expect_eq "RET-7c with that refusal removed, RET-4's check goes red: the second return is admitted with neither call nor ruling" "red: admitted" "$(rt_ask "$RTM_ASK")"
RTM_LACK="$(db_mutant ret-lack 'die "task-add refused — [$]TA_RETURN, and its section states no ')"
expect_eq "RET-7d precondition: the lack mutant removes the one refusal, parses, and differs" "1 0 differs" "$(db_mut_ok ret-lack "$RTM_LACK")"
expect_eq "RET-7e with the remedy refusal removed, RET-5d's check goes red: the second return is admitted on a call and no remedy" "red: admitted" "$(rt_lack "$RTM_LACK")"

section "§CAUSE-LINE — a record or own birth with no cause line in its section is refused"
# FIXTURE FIDELITY: §DEBT's plans and the real verb.
# fails-when: task-add does not read the row's section, so a record or own birth with no `cause:` line is born.
cl_born() { /usr/bin/grep -c "|ev=born|row=$2|" "$(db_log "$1")" 2>/dev/null || true; }
cl_case() {  # <poker> <born> -> `<rc>|<line printed>|<born events>` without the line, then `<rc>|<born events>` with it
  local r a
  r="$(db_repo "cause-${2%%/*}")"; db_plan "$r" 9 "" "" >/dev/null
  DB_NO_CAUSE=1 db_poke "$1" "$r" T6 a.sh "$2"
  a="$DB_RC|$(printf '%s\n' "$DB_OUT" | /usr/bin/grep -c '^cause: <the cause> · belongs: <where the thing belongs> · removed by:' || true)|$(cl_born "$r" T6)"
  db_cause "$(sed -n 's/^plan=//p' "$r/.bionic/tmp/engaged-$DB_SID.state")" T6; db_ta "$1" "$r" T6 a.sh "$2"
  printf '%s %s|%s' "$a" "$DB_RC" "$(cl_born "$r" T6)"
}
expect_eq "CL-1 --born <record>#1 with no cause line is refused, printing the line, and born with it" "1|1|0 0|1" "$(cl_case "$DB_POKER" "$DB_CARRIED/critic.md#1")"
expect_eq "CL-2 --born own the same" "1|1|0 0|1" "$(cl_case "$DB_POKER" own)"
DBM_CAUSE="$(db_mutant cause 'die "REFUSED — [$]TA_ID is [$]TA_OF, and its section states no cause line')"
expect_eq "CL-3 precondition: the mutant removes the one refusal, parses, and differs" "1 0 differs" "$(db_mut_ok cause "$DBM_CAUSE")"
expect_eq "CL-3b with the section unread, CL-1's row is born without the line, and the second add, with the line, is refused as registered already: one born event" "0|0|1 1|1" "$(cl_case "$DBM_CAUSE" "$DB_CARRIED/critic.md#1")"

section "§ASK — the units readers ask the plan's one parser: a row edited by hand reads as the reader's row, and a proof wait still asks the judge"
# A later edit changes only T2: its deps cell becomes T1 and a tab pasted from an editor stays in its task cell; a record
# split on that tab reads every later cell one slot late.
AK_P="$SANDBOX/ask.plan.md"
ak_plan() {  # <T2 task cell> <T2 deps cell> -> a page at 15
  printf -- "$U_PAGE_GAP"
  printf '| T1 | 4 | build | one | — | 30m | R | a.sh | — |\n| T2 | 4 | build | %s | %s | 30m | R | b.sh | — |\n' "$1" "$2"
}
ak_t2() { call units_rows "$AK_P" | awk -F'\t' '$1 == "T2"'; }
ak_plan two — > "$AK_P"
expect_eq "ASK-1 before the edit, units_field T2 deps reads no dependency" "—" "$(call units_field "$(ak_t2)" deps)"
ak_plan "$(printf 'two\tpasted')" T1 > "$AK_P"
expect_eq "ASK-2 after the edit, units_field T2 deps answers the edit, as the reader's row reads it" "T1 T1" \
  "$(call units_field "$(ak_t2)" deps) $(bash -c '. "$1" && plan_read_row "$2" Tasks id T2' _ "${LIB%/*}/plan-read.sh" "$AK_P" | sed -n 's/^deps=//p')"
# A proof wait asks the judge: the review proof stands at an older head, so the floor row is ready only when the judge
# reads the reviews covered. At 15: nine cells, T2 waiting on T1; the log holds the step, approval, both landings and the review proof.
AK_J="$SANDBOX/ask/plans/ask-judge.plan.md"; mkdir -p "${AK_J%/*}" "$SANDBOX/ask/record/ask-judge"
{ printf -- '---\ncanonical_sdlc_version: 15\n---\n\n## Tasks\n\n| id | step | kind | task | deps | size | serves | Files | artifact |\n'
  printf '|---|---|---|---|---|---|---|---|---|\n| T1 | 4 | build | b | — | 30m | R | src/a.sh | — |\n'
  printf '| T2 | 6 | review | r | T1 | 30m | R | .bionic/docs/record/w/r.md | — |\n| T3 | 6 | test | the floor | — | 30m | R | .bionic/docs/record/w/f.md | — |\n'
} > "$AK_J"
printf 'run/v1|ev=%s|at=2026-10-20T00:00:0%sZ\n' 'step|n=6' 1 'approval|key=step3|by=me|said=approved' 2 'published|row=T1' 3 'published|row=T2' 4 \
  "proof|kind=review|head=$(printf 'a%.0s' {1..40})|question=adversarial|result=pass|scope=piece" 5 > "$(run_log "$AK_J")"
ak_ready() { ( export UNITS_READINGS_STATE="$1"; call units_ready "$AK_J" 6 ); }
expect_eq "ASK-3 the floor row with the reviews covered at the head is ready; past the proof at an older head it is not" "T3|" \
  "$(ak_ready covered)|$(ak_ready 'review adversarial critic piece uncovered')"
printf -- '---\nrigor: double\n---\n\n# p\n\nfix-policy: S1\n' > "$AK_P"
expect_eq "ASK-4 a fix-policy: line below the header is not the plan's policy: the default answers" "S1,S2-on" \
  "$(bash -c '. "$1/units.sh" && . "$1/run.sh" && units_fix_policy "$2"' _ "${LIB%/*}" "$AK_P" 2>/dev/null)"

section "§LIVE — a row's state and agent are the run's: a launch in the log, on the plan and its dry copy"
lv_world
cp "$LV_P" "$LV_P.dry.1"
expect_eq "LIVE-2 a launch in the log reads active under its name, on the plan and its dry copy, and is not ready" \
  "active/w-T2 active/w-T2 active/a1|" "$(lv T2 "$LV_P.dry.1") $(lv 'T2 T1')|$(call units_ready "$LV_P" 4)"

section "§BORN — a row's birth is one born event in the run's log, and a marker in the page's text is none"
lv_back
lv_ev() {  # <event> <id>... -> " <count>" per id, from one read of the facts
  local f r; f="$(bash -c '. "$1/reader.sh" && reader_facts "$2"' _ "${LIB%/*}" "$LV_P")"
  for r in "${@:2}"; do printf ' %s' "$(printf '%s\n' "$f" | grep -c "^run/v1|ev=$1|.*row=$r|")"; done
}
call units_born_event "$LV_P" T2 "review S1 on" "record/w/r.md#1"; BN_RC=$CALL_RC
call units_born_event "$LV_P" T1
expect_eq "BORN-1 the writer appends one born event per row, the reader lists each once" "0 1 1" "$BN_RC$(lv_ev born T2 T1)"
expect_eq "BORN-2 the findings read the review-born row from the log; the plain one is none of them" \
  "T2	pending	record/w/r.md#1" "$(call units_born_findings "$LV_P")"
printf '\n## SDLC State\n\n- T1: born: review S2 on of=record/w/r.md#2\n' >> "$LV_P"
expect_eq "BORN-3 a born marker in the page's text, with no born event, is no born row: the born rows are the log's alone" \
  "T2	pending	record/w/r.md#1" "$(call units_born_findings "$LV_P")"
sed -i.bak '/^## SDLC State$/,$d' "$LV_P"

section "§BACK — a launch taken back is the log's cancel, the plan untouched"
lv_back
lv_log dispatch row=T2 name=w-T2b brief=b sum=s; BK_SUM="$(cksum < "$LV_P")"
call units_row_back "$LV_P" T2
expect_eq "BACK-1 a launch in the log returns to pending by one cancel, the plan untouched" "pending/ 1 same" \
  "$(lv T2) $(grep -c '|ev=cancel|of=dispatch|row=T2|name=w-T2b|' "$LV_LOG") $([ "$(cksum < "$LV_P")" = "$BK_SUM" ] && echo same)"

section "§TREE — a row's tree and base are the run's: the newest tree event in the log"
TV_P="$SANDBOX/docs/plans/e/t.plan.md"
{ printf -- "$U_PAGE_GAP"
  printf '| T1 | 4 | build | one | — | 30m | R | a.sh | — |\n| T2 | 4 | build | two | — | 30m | R | b.sh | — |\n'; } > "$TV_P"
LV_LOG="$(run_log "$TV_P")"; mkdir -p "${LV_LOG%/*}"
tv() { u_cols "$TV_P" '$10 "/" $5 "/" $11 "/" $12' "$*"; }
lv_log dispatch row=T1 name=a1 brief=b sum=s
lv_log tree row=T1 path=.worktrees/t1 branch=wt/t1 base=1111aaaa by=a1
TV_SUM="$(cksum < "$TV_P")"
lv_log tree row=T2 path=.worktrees/t2 branch=wt/t2 base=2222bbbbccccdddd by=w-T2
expect_eq "TREE-1 a tree in the log fills the row's tree and base, its state untouched, beside a launched row's own" \
  "pending//.worktrees/t2/2222bbbb active/a1/.worktrees/t1/1111aaaa" "$(tv T2 T1)"
lv_log dispatch row=T2 name=w-T2 brief=b sum=s
lv_log tree row=T2 path=.worktrees/t2b branch=wt/t2b base=3333eeee by=w-T2
expect_eq "TREE-2 with its launch it reads active under its name in its newest tree, and the plan is unchanged" \
  "active/w-T2/.worktrees/t2b/3333eeee same" "$(tv T2) $([ "$(cksum < "$TV_P")" = "$TV_SUM" ] && echo same)"

section "§LEDGER — a landed row with no line of its own is the reader's to answer: admitted when it answers landed"
lv_world; call units_dispatch_back "$LV_P" T1 a1; lv_log published row=T2 commit=abcdef1 by=w-T2b
expect_eq "LEDGER-1 T2 landed by its event, with no line in the plan, owes nothing: the reader answers landed" "landed|" "$(lv T2 | cut -d/ -f1)|$(call units_findings "$LV_P")"

section "§DROP — a drop in the run's log is the row's one answer at 15: dropped for the reader and the fill, holding no slot, a wait on it met"
dp_world
u_log 'dispatch|row=T3|name=w-T3|brief=b|sum=s' 3Z 'drop|row=T1|why=no longer owed' 4Z 'drop|row=T3|why=no longer owed' 5Z > "$LV_LOG"
expect_eq "DROP-1 T1 and T3, one of them launched, read dropped by the reader and the fill; T2's wait on T1 is met, the only row ready" \
  "state=dropped state=dropped dropped/ dropped/w-T3|T2|ready=T2" "$(dq status T1 | head -1) $(dq status T3 | head -1) $(lv 'T1 T3' "$DP")|$(call units_ready "$DP" 4)|$(dq stop | grep '^ready=')"
call units_drop_event "$DP" T2 'the person said so'; DP_RC=$CALL_RC; call units_drop_event "$DP" T2 'a|b'
expect_eq "DROP-2 the one writer appends the person's words, and refuses words holding a bar" "0 2 1 state=dropped" "$DP_RC $CALL_RC $(grep -c '|ev=drop|row=T2|why=the person said so|at=' "$LV_LOG") $(dq status T2 | head -1)"

section "§UNTIMED — a dispatch with no instant, in the one row fold: the reader's dispatched while no other fact of its row stands, never the fill's launch"
dp_world
printf 'run/v1|ev=%s\n' 'step|n=4|at=2026-11-01T00:00:01Z' 'published|row=T2|commit=c2|by=w|at=2026-11-01T00:00:02Z' 'dispatch|row=T1|name=a1|brief=b|sum=s' 'dispatch|row=T2|name=a2|brief=b|sum=s' > "$LV_LOG"
expect_eq "UNTIMED-1 alone it reads dispatched and after a landing landed, and the fill holds neither launched" "state=dispatched state=landed pending/ landed/" "$(dq status T1 | head -1) $(dq status T2 | head -1) $(lv 'T1 T2' "$DP")"
printf 'run/v1|ev=%s\n' 'tree|row=T1|path=/x/t1|branch=wt/t1|base=aaaaaaaaaaaa' 'tree|row=T2|path=/x/t2|branch=wt/t2|base=bbbbbbbbbbbb|at=2026-11-01T00:00:03Z' >> "$LV_LOG"
expect_eq "UNTIMED-2 a tree line with no instant is the reader's tree and never the fill's; one with its instant is both" "tree=/x/t1 tree=/x/t2 T1:/ T2:/x/t2/bbbbbbbb" \
  "$(dq status T1 | grep '^tree=') $(dq status T2 | grep '^tree=') $(call units_rows "$DP" | awk -F'\t' '$1 == "T1" || $1 == "T2" { printf "%s%s:%s/%s", s, $1, $11, $12; s = " " }')"

section "§NAMED — a task at 15 names in its deps the approval it waits on: admitted, held until it stands, its name the one approve takes"
dp_world
sed 's/| T1 | 30m/| T1, approval:D7 | 30m/' "$DP" > "$DP.n"; mv "$DP.n" "$DP"; sed 's/approval:D7/aproval:D7/' "$DP" > "$DP.bad"; u_log 'published|row=T1|commit=c1|by=w' 3Z > "$LV_LOG"
expect_eq "NAMED-1 the wait is admitted; a misspelled one is refused, naming it" "|T2: dep aproval:D7 names no row in the table" "$(call units_validate "$DP")|$(call units_validate "$DP.bad")"
NM_A="$(call units_ready "$DP" 4)|$(dq stop | grep '^ready=')|$(call units_approval_names "$DP" | paste -sd' ' -)"; printf 'run/v1|ev=approval|key=D7|by=me|at=2026-11-01T00:00:04Z\n' >> "$LV_LOG"
expect_eq "NAMED-2 the fill and the reader hold T2 while D7 is absent and ready it once it stands; D7 is the name approve takes" "T3|ready=T3|D7 plan T2 T3|ready=T2 T3" "$NM_A $(call units_ready "$DP" 4 | paste -sd' ' -)|$(dq stop | grep '^ready=')"
expect_eq "NAMED-7 asked for one task, its names alone; a plan it cannot read is a failure it returns, where the whole list answers nothing" "D7 plan|1|0" "$(call units_approval_names "$DP" T2 | paste -sd' ' -)|$(call_rc units_approval_names "$DP.none" T2)|$(call_rc units_approval_names "$DP.none")"
printf 'run/v1|ev=%s|at=2026-11-01T00:00:0%s\n' 'step|n=2' 1Z 'approval|key=step3|by=me' 2Z > "$LV_LOG"
expect_eq "NAMED-4 every task waits on the plan's approval by its kind: with the run at step 2, the fill offers none at step 4, as the reader offers none" "|ready=" "$(call units_ready "$DP" 4)|$(dq stop | grep '^ready=')"
NP="$SANDBOX/docs/plans/e/r.plan.md"; rw() { call units_waiting "$NP" 8 | awk -F'\t' '$2 ~ /^approval:/ { print $1 " " $2 }'; }
sed 's/| T2 | 4 | build | two | T1, approval:D7 |/| T2 | 8 | integrate | two | approval:release |/' "$DP" > "$NP"; LV_LOG="$(run_log "$NP")"; mkdir -p "${LV_LOG%/*}"; printf 'run/v1|ev=%s|at=2026-11-01T00:00:0%s\n' 'step|n=8' 1Z 'approval|key=step3|by=me' 2Z 'published|row=T1|commit=c1|by=w' 3Z > "$LV_LOG"; RW_A="$(rw)"; sed -i.bak 's/| approval:release |/| — |/' "$NP"
expect_eq "NAMED-6 with no release row an integrate task waits on the release approval it names, never on the one its kind implies" "T2 approval:release|" "$RW_A|$(rw)"
expect_eq "NAMED-3 the stop wall's edit that makes a row wait names the deps cell and a row's id at 15" "deps RID" "$(bash -c '. "$1/stop.sh" && stop_wait_cell "$2"' _ "${LIB%/*}" "$DP")"

section "§ORDER-15 — the order and its exception past the release: a row is open unless the run's log lands or drops it, and the fix read as a piece is the reader's waits"
# shellcheck disable=SC2086
o5 $O5_REG $O5_REV $O5_REL; o5log
expect_eq "ORD15-1 control: regression at 5, review at 6, release at 7, all open: admitted (rc 0)" "|0" "$(ov)"
# shellcheck disable=SC2086
o5 $O5_REV $O5_REL ${O5_REG/ 5 / 7 }; O5_A="$(ov)"; o5log 'published|row=T5|commit=c1|by=w' 'published|row=T6|commit=c2|by=w' 'published|row=T7|commit=c3|by=w'; O5_B="$(ov)"; o5log 'drop|row=T5|why=not owed'
expect_eq "ORD15-2 the regression after the review: refused with the order's own words (rc 1); every row landed, or the regression dropped: not judged" "$OR_REGLINE|1 |0 |0" "$O5_A $O5_B $(ov)"
# shellcheck disable=SC2086
o5 $O5_REG $O5_REL ${O5_REV/ 6 / 7 }; o5log
expect_eq "ORD15-3 the release ahead of a review: refused with the order's own words (rc 1)" \
  "T7: the release row comes ahead of the review row T6; the order is build, regression, review, release: put T7 at step 7, after T6|1" "$(ov)"
# shellcheck disable=SC2086
o5 T1 4 build — a.sh $O5_REG $O5_REV $O5_REL T8 7 build — b.sh T9 7 review T8 r/T9.md; o5log 'published|row=T1|commit=c1|by=w' 'published|row=T5|commit=c2|by=w' 'published|row=T6|commit=c3|by=w'
O5_A="$(ov)"; printf 'run/v1|ev=published|row=T7|commit=c4|by=w|at=2026-11-01T00:00:01Z\n' >> "$O5_LOG"; O5_B="$(ov)"; sed -i.bak 's/| review | t | T8 |/| review | t | T1 |/' "$O5"
expect_eq "ORD15-4 a review past the release waiting on the fix T8: refused while the release is open, admitted once the log lands it, refused when it waits on T1 written before it" \
  "$PO_ORD|1 |0 $PO_ORD|1" "$O5_A $O5_B $(ov)"
# shellcheck disable=SC2086
o5 $O5_REV ${O5_REG/ 5 / 6 } $O5_REL; o5log
expect_eq "ORD15-6 the regression at the review's step, after it in the table: refused with the order's own words (rc 1)" "$OR_REGLINE|1" "$(ov)"
# shellcheck disable=SC2086
o5 T1 4 build — a.sh $O5_REG $O5_REV $O5_REL T8 7 build — b.sh T9 7 review — r/T9.md
o5log 'published|row=T1|commit=c1|by=w' 'published|row=T5|commit=c2|by=w' 'published|row=T6|commit=c3|by=w' 'published|row=T7|commit=c4|by=w'; O5_A="$(ov)"
# shellcheck disable=SC2086
o5 T1 4 build — a.sh $O5_REG $O5_REV $O5_REL T8 7 build — b.sh T9 7 review 'T8, T6' r/T9.md
expect_eq "ORD15-7 the release landed, a review past it that names no row it waits on, or the fix and a reading written before the release: refused each (rc 1)" \
  "$PO_ORD|1 $PO_ORD|1" "$O5_A $(ov)"
# shellcheck disable=SC2086
o5 T1 4 build — a.sh $O5_REG $O5_REV $O5_REL T8 7 build — b.sh T9 7 review T8 r/T9.md; O5_A="$(call units_post_readers "$O5")"; sed -i.bak 's/| review | t | T8 |/| review | t | T1 |/' "$O5"
expect_eq "ORD15-5 the card's question at 15, as release-approval's §POST asks it at 14: the review past the landed release waiting on the fix is named, open and unread; waiting on T1 it is not" \
  "T9	pending	unread|" "$O5_A|$(call units_post_readers "$O5")"

section "§DEPS-15 — a row at 15 waits by its deps and its kind's default alone: no step hold, the release approval once, the questions tag judged at the write"
W5="$SANDBOX/docs/plans/e/w5.plan.md"; mkdir -p "${W5%/*}"
W5_ROWS=(T2 4 build two T3 b.sh T3 4 build three — c.sh T12 4 build late — e.sh T5 5 test reg — r/T5.md T6 6 review 'rev · questions: evidence' — r/T6.md T9 7 doc rel — CHANGELOG.md T10 8 integrate merge approval:release r/T10.md)
printf -- "$U_PAGE" > "$W5"; printf '| %s | %s | %s | %s | %s | 30m | R | %s | — |\n' "${W5_ROWS[@]}" >> "$W5"; W5_LOG="$(run_log "$W5")"; mkdir -p "${W5_LOG%/*}"
printf 'run/v1|ev=%s|at=2026-11-01T00:00:0%s\n' 'step|n=6' 1Z 'approval|key=step3|by=me' 2Z > "$W5_LOG"
w9() { printf '%s %s' "$(call units_waiting "$1" 6 | awk -F'\t' '$1 == "T9" { print $2 }' | sort -u | paste -sd' ' -)" "$(call plan_read_waits "$1" T9 | awk -F'\t' '$2 == "wait" { print $3 }' | paste -sd' ' -)"; }
expect_eq "DEPS-2 the release text at 15 waits on what it reads and on no step, for the fill and the reader" \
  "head approval:plan" "$(w9 "$W5")"
expect_eq "DEPS-4 an integrate row at 15 whose deps name the release approval waits on it once" \
  "proof:regression,proof:review,head,approval:release" "$(call plan_read_waits "$W5" T10 | head -1 | cut -f4)"
DQ_TAIL="which is no list of questions: each one of evidence adversarial structure, once, comma-separated with no space"; DQ_OUT="$(call units_validate "$W5"; printf '|%s' "$CALL_RC")"
for v in 's/: evidence |/: evidense |/' 's/: evidence |/: |/' 's/: evidence |/: evidence,evidence |/' 's/| three |/| three · questions: structure |/'; do sed "$v" "$W5" > "$W5.v"; DQ_OUT="$DQ_OUT $(call units_validate "$W5.v")"; done
expect_eq "DEPS-5 at 15 the validator holds the questions tag to the verb's rule: a word outside the set, an empty tag, a question twice, a tag on a row no review" \
  "|0 T6: task declares questions: evidense, $DQ_TAIL T6: task declares questions: (empty), $DQ_TAIL T6: task declares questions: evidence,evidence, $DQ_TAIL T3: task declares questions: structure; only a review row is dealt questions" "$DQ_OUT"

section "§PROSE-ROW — a dep on a review row is met by its cover, and for a row whose Files are all prose by the question being read: an unread change holds the code alone (AC-17.2)"
# fails-when: the release text waits on the read of a change it does not touch, or a code row stops waiting for that read.
CV="$SANDBOX/cover/plans/cv.plan.md"; mkdir -p "${CV%/*}"
printf -- "$U_PAGE"'| T1 | 4 | build | b | — | 30m | R | src/a.sh | — |\n| T2 | 6 | review | r | T1 | 30m | R | r/T2.md | — |\n| T3 | 7 | doc | d | T2 | 30m | R | CHANGELOG.md | — |\n| T4 | 7 | build | c | T2 | 30m | R | src/b.sh | — |\n' > "$CV"
CV_LOG="$(run_log "$CV")"; mkdir -p "${CV_LOG%/*}"
printf 'run/v1|ev=%s|at=2026-10-20T00:00:0%sZ\n' 'step|n=7' 1 'approval|key=step3|by=me|said=approved' 2 'published|row=T1' 3 > "$CV_LOG"
cv() { ( export UNITS_READINGS_STATE="$1"; call units_waiting "$CV" 7 | awk -F'\t' '$2 == "T2" { print $1 }' | sort -u | paste -sd, - ); }
CV_A="$(cv covered)"; printf 'run/v1|ev=proof|kind=review|head=%s|question=adversarial|result=pass|scope=piece|at=2026-10-20T00:00:05Z\n' "$(printf 'a%.0s' {1..40})" >> "$CV_LOG"
expect_eq "PR-1 unread, the review row holds the prose row and the code row alike, though the judge reads covered" "T3,T4" "$CV_A"
expect_eq "PR-2 read, a change landed past it unread: the prose row T3 starts, the code row T4 waits for the read" "T4" "$(cv 'review adversarial critic piece uncovered')"
expect_eq "PR-3 …and once the read covers the head, neither waits (PR-1, PR-2 read the same waits)" "" "$(cv covered)"


section "§POINT-NONE — a plan with no point reads the order and the waits it read at 2.2.0, and the whole run's open-row refusal holds until its last build row lands"
# fails-when: a task cell that only resembles the mark is read as one, so the regression row stops waiting on a code row,
# the order names another row, or the refusal of regression-run (rule 2, `units_floor_holds`) clears while a build row is
# open. The plain page and the lookalike page differ only in their task cells; every reader must answer them alike.
pt T1 4 build b1 — a.sh T2 4 build b2 — b.sh T3 5 test reg — record/pt/T3.md "${PT_TAIL[@]}"
PN_W="$(call plan_read_waits "$PT")"; PN_A="$(pw T3)|$(call units_order "$PT")|$(call units_floor_holds "$PT" "" | cut -f1 | paste -sd' ' -)|$(call units_validate "$PT"; printf '%s' "$CALL_RC")"
pt T1 4 build 'b1 · pointer' — a.sh T2 4 build 'b2 · point: none' — b.sh T3 5 test 'reg · points · born: regression' — record/pt/T3.md "${PT_TAIL[@]}"
expect_true "PN-0 precondition: the reader reads the plain page (a T3 kind line and its rows)" test -n "$PN_W"
expect_eq "PN-1 no point: the regression row T3 waits on both build rows by head; the order names it; rule 2 holds T2, the open build row; the page validates" \
  "approval:plan,head|T1 T2|T3|T2|0" "$PN_A"
expect_eq "PN-2 a task cell that only resembles the mark (· pointer, · point: none, · points) is no mark: every reader answers as on the plain page" \
  "$PN_W|$PN_A" "$(call plan_read_waits "$PT")|$(pw T3)|$(call units_order "$PT")|$(call units_floor_holds "$PT" "" | cut -f1 | paste -sd' ' -)|$(call units_validate "$PT"; printf '%s' "$CALL_RC")"
pt_land T2 2 4
expect_eq "PN-3 …and once the last build row T2 lands, rule 2 holds nothing, so the whole run is no longer refused for an open row" \
  "|0" "$(call_out_rc units_floor_holds "$PT" "")"
u_log 'published|row=T1|commit=c1|by=w' 3Z > "$PT_LOG"

section "§POINT-MARK — a test row whose task cell carries \` · point\` is a whole-run point: it waits on its deps alone, is never the regression row, and is admitted on a test row at step 5 or earlier only"
# fails-when: the point still waits on every code row (so a row that names it in its deps closes a cycle), the release
# order takes it for the regression row, or the validator admits the mark where no point can stand.
pt T1 4 build b1 — a.sh T2 4 build b2 — b.sh T3 4 test 'the whole run after T1 · point' T1 record/pt/T3.md T7 4 build b3 T3 c.sh T8 5 test reg — record/pt/T8.md "${PT_TAIL[@]}"
expect_eq "PM-1 the point T3 waits on the plan's approval and T1, the row its deps name, and on no other code row" \
  "approval:plan,T1|T1" "$(pw T3)"
expect_eq "PM-2 the regression row T8 still waits on every code row by head, the point not among them (its Files are its record)" \
  "approval:plan,head|T1 T2 T7" "$(pw T8)"
expect_eq "PM-3 the order's regression row is T8, never the point ahead of it; the page validates though T7 waits on the point" \
  "T8||0" "$(call units_order "$PT")|$(call_out_rc units_validate "$PT")"
pt T1 4 build b1 — a.sh T3 4 test 'the whole run after T1 · point · born: regression' T1 record/pt/T3.md "${PT_TAIL[@]}"
expect_eq "PM-4 a mark followed by another tag is still the mark; with the point the only test row there is no regression row (rc 1)" \
  "approval:plan,T1|T1||1" "$(pw T3)|$(call_out_rc units_order "$PT")"
pt T1 4 build 'b1 · point' — a.sh T3 6 test 'the floor · point' T1 record/pt/T3.md "${PT_TAIL[@]}"
expect_eq "PM-5 the mark on a build row, or on a test row past step 5, is refused naming the row (rc 1)" \
  "T1: task marks a whole-run point; only a test row is a point T3: task marks a whole-run point at step 6; a point stands among the build, at step 5 or earlier|1" \
  "$(call_keep units_validate "$PT"; printf '%s|%s' "$(printf '%s\n' "$CALL_OUT" | paste -sd' ' -)" "$CALL_RC")"

section "§POINT-RUN — a point's run is held by the point's own rows; an open point holds no whole run and writes no regression proof"
# fails-when: the one reader of the mark answers a row that is no point; rule 2 of a point's run asks rows the point does not
# follow; the whole run's refusal asks an open point's rows; the integrate row's regression wait counts the point a writer.
# T1 has landed (the page's log); T2 is open, T3 is the point after T2, T7 a later build waiting on it, T8 the regression row.
pt T1 4 build b1 — a.sh T2 4 build b2 — b.sh T3 4 test 'the whole run after T2 · point' T2 record/pt/T3.md T7 4 build b3 T3 c.sh T8 5 test reg — record/pt/T8.md "${PT_TAIL[@]}"
expect_eq "PR-1 the reader of the mark names the point T3 with its status, and only it (T8, a plain test row, is none: rc 1)" \
  "$(printf 'T3\tpending')|$(printf 'T3\tpending')|1" "$(call units_points "$PT")|$(call units_points "$PT" T3)|$(call_rc units_points "$PT" T8)"
expect_eq "PR-2 the point's run is held by T2 alone, the row it follows, while the later build T7 is open too" \
  "T2" "$(call units_floor_holds "$PT" T3 | cut -f1 | paste -sd' ' -)"
pr_regw() { call plan_read_waits "$PT" "$1" | awk -F'\t' '$2 == "row" && index("," $4 ",", ",proof:regression,") { printf "%s%s", (n++ ? " " : ""), $3 }'; }
expect_eq "PR-3 the integrate row's regression wait names the regression row T8 as its writer, never the point T3" "T8" "$(pr_regw T6)"
pt T1 4 build b1 — a.sh T2 4 build b2 — b.sh T3 4 test 'the whole run after T2 · point' T2 record/pt/T3.md "${PT_TAIL[@]}"
expect_eq "PR-4 a page whose only test row is an open point: its run is held by T2, and the whole run's refusal holds nothing for it" \
  "T2|" "$(call units_floor_holds "$PT" T3 | cut -f1 | paste -sd' ' -)|$(call units_floor_holds "$PT" "" | cut -f1 | paste -sd' ' -)"

section "§UNBORN — a row the approved plan lacks, with no born event, stays in the scheduler's waits: never offered, holding each row that waits on it, named, until its registration or its drop"
# fails-when: the unborn T9 is offered, or cut from the waits so T10 is offered and the point's run is not held by it
# (UB-2); a row waiting on it names no cause (UB-7); a row is held with no approved text (UB-1), past its born event (UB-4)
# or past its drop (UB-8); the other readers lose it (UB-3); the tick's line names no row it holds (UB-9).
UB_R="$SANDBOX/unb"; UB_P="$UB_R/docs/plans/e/ub.plan.md"; mkdir -p "${UB_P%/*}"; git -C "$UB_R" init -q
ub_plan() { PT="$UB_P" pt T1 4 build b1 — a.sh T2 4 build b2 — b.sh T3 4 test "the whole run after $1 · point" "$2" record/ub/T3.md "${@:3}"; }
ub_grown() { ub_plan 'T2 and T9' 'T2, T9' T9 4 build fix — z.sh T10 4 build later T9 c.sh; }
ub_ask() { printf '%s|%s' "$(call units_ready "$UB_P" 4 | paste -sd' ' -)" "$(call units_floor_holds "$UB_P" T3 | cut -f1 | paste -sd' ' -)"; }
ub_grown
UB_L="$(run_log "$UB_P")"; mkdir -p "${UB_L%/*}"
u_log 'published|row=T1|commit=c1|by=w' 3Z 'born|row=T10|reason=own' 4Z > "$UB_L"
expect_eq "UB-1 with no approved text kept nothing is cut: T9 is ready, T10 waits on it, and the point T3's run is held by T2 and T9" "T2 T9|T2 T9" "$(ub_ask)"
ub_plan T2 T2; bash -c '. "$1/owed.sh" && owed_approved_keep "$2"' _ "${LIB%/*}" "$UB_P"; ub_grown
expect_eq "UB-2 AC-24.1 past the approval the added T9, with no born event, is not offered, nor is T10, which waits on it; the point's run is held by T2 and T9" \
  "T2|T2 T9" "$(ub_ask)"
expect_eq "UB-3 the plan's other readers still see T9: its row, and units_growth's added" "T9|T9	added" \
  "$(call units_rows "$UB_P" | cut -f1 | /usr/bin/grep -x T9)|$(call units_growth "$UB_P" | cut -f1,2 | /usr/bin/grep '^T9')"
UB_W="$(call units_waiting "$UB_P" 4)"
ub_wait() { printf '%s\n' "$UB_W" | awk -F'\t' -v r="$1" '$1 == r && ($3 == "T9" || $2 == "unborn") { printf "%s%s", (n++ ? ";" : ""), $0 }'; }
expect_eq "UB-7 AC-24.1 the wait names its cause: T10 and the point T3 wait on T9, read unborn, and T9's own line says unborn; units_unborn_holds gives T9 and the rows it holds" \
  "T3	T9	T9	unborn|T10	T9	T9	unborn|T9	unborn	-	-|T9		T3, T10" \
  "$(ub_wait T3)|$(ub_wait T10)|$(ub_wait T9)|$(call units_unborn_holds "$UB_P" 4)"
UB_LOG0="$(cat "$UB_L")"
printf 'run/v1|ev=drop|row=T9|why=the person dropped it|at=2026-11-01T00:00:05Z\n' >> "$UB_L"
expect_eq "UB-8 a drop of T9 releases it: T10 is offered, the point's run is held by T2 alone, and T9 is unborn no more" \
  "T2 T10|T2|" "$(ub_ask)|$(call units_unborn "$UB_P")"
printf '%s\n' "$UB_LOG0" > "$UB_L"
printf 'run/v1|ev=born|row=T9|reason=own|at=2026-11-01T00:00:05Z\n' >> "$UB_L"
expect_eq "UB-4 once T9's born event stands it is ready, and T10 and the point wait on it again" "T2 T9|T2 T9" "$(ub_ask)"
UB_R="$(db_repo unborn)"; UB_P="$(db_plan "$UB_R" 1 "$(db_row T3 a.sh)" "$(db_led T3 own)" 'fix-cap-raiser: person')"
bash -c '. "$1/owed.sh" && owed_approved_keep "$2"' _ "${LIB%/*}" "$UB_P"; db_poke "$DB_POKER" "$UB_R" T6 a.sh own
expect_eq "UB-5 task-add's refusal writes one unborn event, and units_unborn, which the tick's UNBORN line reads, gives its first clause" \
  "1|1|T6	born: own is past fix-cap: 1 of cap 1 rows are counted, so the fix is the person's to rule" \
  "$DB_RC|$(/usr/bin/grep -c '|ev=unborn|row=T6|why=' "$(db_log "$UB_R")")|$(db_lib units_unborn "$UB_P")"
UB_TICK="$(cd "$UB_R" && env CLAUDE_CODE_SESSION_ID="$DB_SID" HOME="$DB_ROOT/home" CLAUDE_CONFIG_DIR="$DB_ROOT/config" \
  BIONIC_GATE_DIR="$DB_ROOT/gate" BIONIC_PLUGINS_DIR="$DB_ROOT/no-plugins" bash "$DB_POKER" tick 2>&1)"
expect_contains "UB-9 control: the tick over the run prints its plan report" "poker: " "$UB_TICK"
expect_eq "UB-9 AC-24.1 the tick names the refused T6, the row T5 its wait holds, and the refusal" \
  "poker: UNBORN T6 — holds T5; refused: born: own is past fix-cap: 1 of cap 1 rows are counted, so the fix is the person's to rule" \
  "$(printf '%s\n' "$UB_TICK" | /usr/bin/grep -F 'UNBORN ')"
ub_drop() {  # <config dir> -> UB_OUT, UB_RC: task-add T6 --drop, the session's messages read under <config dir>
  UB_RC=0
  UB_OUT="$(cd "$UB_R" && env CLAUDE_CODE_SESSION_ID="$DB_SID" HOME="$DB_ROOT/home" CLAUDE_CONFIG_DIR="$1" \
    BIONIC_GATE_DIR="$DB_ROOT/gate" BIONIC_PLUGINS_DIR="$DB_ROOT/no-plugins" PATH="$DB_OP:$PATH" bash "$DB_POKER" task-add T6 --drop 2>&1)" || UB_RC=$?
}
ub_drops() { /usr/bin/grep -c '|ev=drop|row=T6|' "$(db_log "$UB_R")" || :; }
ub_unb() { db_lib units_unborn "$UB_P" | cut -f1 | paste -sd' ' -; }
UB_WORDS='drop the row T6, the person no longer wants that fix'
UB_SAID="$DB_ROOT/said-cfg"
d="$UB_SAID/projects/$(bash -c '. "$1/detect.sh" >/dev/null 2>&1; project_slug "$2"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$UB_R")"; mkdir -p "$d" "$UB_R/.bionic/tmp"
printf 'root=%s\nstarted=2026-10-14T00:00:00Z\ncwd=%s\n' "${BIONIC_HOOKS_DIR%/*}" "$UB_R" > "$UB_R/.bionic/tmp/loaded-$DB_SID.state"
{ cat "$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move/frame.jsonl"; jq -c --arg t "$UB_WORDS" '.message.content = $t' "$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move/typed.jsonl"; } > "$d/$DB_SID.jsonl"
expect_eq "UB-10 precondition: T6 is unborn before its drop" "T6" "$(ub_unb)"
ub_drop "$UB_SAID"
expect_eq "UB-10 AC-22.1 a drop of the unborn T6 is written at once (exit 0), once, holding the person's latest message, and T6 is unborn no more" "0|1|1|" \
  "$UB_RC|$(ub_drops)|$(/usr/bin/grep -cF "|ev=drop|row=T6|why=$UB_WORDS|" "$(db_log "$UB_R")")|$(ub_unb)"

UB_R="$SANDBOX/unb-step2"; UB_P="$UB_R/docs/plans/e/ua.plan.md"; mkdir -p "${UB_P%/*}"; git -C "$UB_R" init -q
printf -- '---\ncanonical_sdlc_version: 15\n---\n## Tasks\n' > "$UB_P"; UB_L="$(run_log "$UB_P")"; mkdir -p "${UB_L%/*}"
printf 'run/v1|ev=%s|at=2026-11-01T00:00:0%s\n' 'approval|key=step2|by=me' 1Z 'step|n=3' 2Z > "$UB_L"; bash -c '. "$1/owed.sh" && owed_approved_keep "$2"' _ "${LIB%/*}" "$UB_P"
PT="$UB_P" pt T1 4 build b1 — a.sh T2 4 build b2 T1 b.sh; UB_A="$(call units_unborn "$UB_P" | cut -f1 | paste -sd' ' -)"
printf 'run/v1|ev=approval|key=step3|by=me|at=2026-11-01T00:00:03Z\n' >> "$UB_L"
expect_eq "UB-6 at Step 3 the kept text is Step 2's, with no rows: no row is unborn until the plan's own approval stands, then both are" \
  "|T1 T2" "$UB_A|$(call units_unborn "$UB_P" | cut -f1 | paste -sd' ' -)"

section "§POINT-RED — a suite red in a point's run is born as a fix row whose birth names the point and the rows it follows"
# fails-when: a red the point's proof owes backs no born row; the birth names no point, or not the rows the point follows; a
# suite the point's proof does not owe is admitted.
# FIXTURE FIDELITY: §DEBT's planted plan at 15 with a point row T3 after T1 and T2, its proof in the run's log as proof-add
# point writes it (kind=point, the point's row, the red suite owed); task-add is the real verb, as this session.
PRD_R="$(db_repo point-red)"; PRD_H="$(git -C "$PRD_R" rev-parse HEAD)"
PRD_P="$(db_plan "$PRD_R" 4 '| T3 | 4 | test | the whole run after T1 and T2 · point | T1, T2 | 30 | REQ-1 | .bionic/docs/record/wave-01-debt/T3.md | — |' \
  "proof|kind=point|head=$PRD_H|evidence=$DB_OWN/point-run-T3-$PRD_H.log|owed=b.test.sh|point=T3")"
prd_born() { { /usr/bin/grep -F "|ev=born|row=$1|" "$(db_log "$PRD_R")" || :; } | log_untag | sed -e 's/^run\/v1//' -e 's/|at=.*//'; }
prd_poke T6 b.test.sh
expect_eq "PRD-1 task-add born of b.test.sh, which the point's proof owes, exits 0" "0" "$DB_RC"
[ "$DB_RC" = 0 ] || printf '      the verb said: %s\n' "$DB_OUT"
expect_eq "PRD-2 …and its birth names the point's red, the point, the rows it follows and its section's sum (none: the empty text's)" \
  "|ev=born|row=T6|reason=regression b.test.sh|finding=point@${PRD_H:0:12}|point=T3|rows=T1,T2|sum=$(printf '' | cksum | awk '{ print $1 }')" "$(prd_born T6)"
expect_contains "PRD-3 …and the verb says which point's run it fixes" "a red of the run of point T3, after T1, T2" "$DB_OUT"
prd_poke T7 a.test.sh
expect_eq "PRD-4 a suite the point's proof does not owe backs no birth: refused (exit 1), and no born event for T7 (PRD-2 read it for T6)" \
  "1|" "$DB_RC|$(prd_born T7)"

section "§RED-ROUTE — a fix born of a failed whole run is counted against fix-cap:"
# fails-when: units_born_counted holds no row for a regression-born fix or reads it exempt, task-add counts none against
# the cap.
# FIXTURE FIDELITY: §POINT-RED's prd_poke on a plan whose regression proof owes b.test.sh, as proof-add writes the line.
PRD_R="$(db_repo red-route)"
PRD_P="$(db_plan "$PRD_R" 3 "$(db_row T3 lib/c1.sh)" "$(db_led T3 "review S2 on of=$DB_CARRIED/critic.md#1")
proof|kind=regression|head=$(git -C "$PRD_R" rev-parse HEAD)|evidence=$DB_OWN/whole.log|owed=b.test.sh")"
RR_BEFORE="$(db_lib units_born_counted "$PRD_P")"
prd_poke T6 b.test.sh
expect_eq "RR-1 AC-14.2 a fix born of the red raises the count from one to two" \
  "T3	S2 on	counted|0|T3	S2 on	counted
T6	regression	counted" "$RR_BEFORE|$DB_RC|$(db_lib units_born_counted "$PRD_P")"
expect_contains "RR-1b …and the verb says so" "counted 2 of 3" "$DB_OUT"

section "§REVIEW-WAITS — the planned whole runs are one list, and a review row reading the run (evidence, or no question named) waits on each placed before it until it lands"
# fails-when: the review kind's default waits drop the planned runs, so the review is ready while T3 is out; the list
# leaves out the point or the regression row.
pt T1 4 build b1 — a.sh T2 4 test 'the whole run after T1 · point' T1 record/pt/T2.md T3 5 test reg — record/pt/T3.md "${PT_TAIL[@]}"
expect_eq "RW-1 the list holds the point T2 and the regression row T3, each with its status and kind; a build row is none (rc 1)" \
  "$(printf 'T2\tpending\tpoint\nT3\tpending\tregression')|1" "$(call units_whole_runs "$PT")|$(call_rc units_whole_runs "$PT" T1)"
rw_ready() { call units_ready "$PT" 6 | awk -F'\t' '$1 == "T4"' | wc -l | tr -d ' '; }
rw_wait() { call units_waiting "$PT" 6 | awk -F'\t' '$1 == "T4" && $2 ~ /^T[0-9]+$/ { print $2 }' | sort -u | paste -sd' ' -; }
expect_eq "RW-2 with T2 and T3 out, the review T4 is not ready and waits on both" "0|T2 T3" "$(rw_ready)|$(rw_wait)"
pt_land T2 2 4 T3 3 5
expect_eq "RW-3 once both land, the review T4 is ready and waits on no row" "1|" "$(rw_ready)|$(rw_wait)"
u_log 'published|row=T1|commit=c1|by=w' 3Z > "$PT_LOG"

section "§WALK-WAITS — a row of the kind walk is the walk, and every review row reading the run (evidence, or no question named) waits on each walk row until it lands"
# fails-when: the walk is known by its record's name and not by its kind; a review row waits on no walk row, or only on
# one placed at an earlier step; a review row is ready while a walk row is out; the validator refuses the kind.
# FIXTURE FIDELITY: a version-15 plan as the Tasks table is written; the run's log as the landing writes it.
pt T1 4 build b1 — a.sh T2 5 walk 'the walk' — record/pt/walk.md T3 5 verify 'a check whose record is named walk' — record/pt/x/walk.md \
  T4 6 review rev — record/pt/T4.md T5 5 review 'a review at the walk'"'"'s own step' — record/pt/T5.md
expect_eq "WW-1 plan_walk_rows names T2 alone: a verify row whose record is named walk.md is no walk; the page validates" \
  "T2|0" "$(call plan_walk_rows "$PT" | paste -sd' ' -)|$(call_rc units_validate "$PT")"
expect_eq "WW-2 the walk row reads as a verify row does: the approval and the head, so it waits on the build row T1" \
  "approval:plan,head|T1" "$(pw T2)"
ww_rows() { call plan_read_waits "$PT" "$1" | awk -F'\t' '$2 == "row" { print $3 }' | sort | paste -sd' ' -; }
expect_eq "WW-3 the review T4 at step 6 and the review T5 at the walk's own step each wait on the walk T2" \
  "T2|T2" "$(ww_rows T4 | /usr/bin/grep -o T2)|$(ww_rows T5 | /usr/bin/grep -o T2)"
ww_ready() { call units_ready "$PT" 6 | awk -v ids="$*" 'BEGIN { n = split(ids, w, " ") } { c[$1]++ } END { for (i = 1; i <= n; i++) printf "%s%d", (i > 1 ? " " : ""), c[w[i]] }'; }  # <id>... -> a count each
ww_wait() {  # <id>... -> the rows each waits on, a bar between ids, from one units_waiting
  local o r s=""; o="$(call units_waiting "$PT" 6)"
  for r; do printf '%s%s' "$s" "$(printf '%s\n' "$o" | awk -F'\t' -v r="$r" '$1 == r && $2 ~ /^T[0-9]+$/ { print $2 }' | sort -u | paste -sd' ' -)"; s="|"; done
}
expect_eq "WW-4 with the walk T2 out, neither review is ready and each waits on T2" "0 0|T2|T2" "$(ww_ready T4 T5)|$(ww_wait T4 T5)"
pt_land T2 2 4
expect_eq "WW-5 once the walk lands, neither review waits on a row, and T4 is ready" \
  "1||" "$(ww_ready T4)|$(ww_wait T4 T5)"
u_log 'published|row=T1|commit=c1|by=w' 3Z > "$PT_LOG"
pt T1 4 build b1 — a.sh T4 6 review rev — record/pt/T4.md
expect_eq "WW-6 a plan with no walk row: plan_walk_rows names none (rc 1), and the review waits on no walk" \
  "|1|T1" "$(call_out_rc plan_walk_rows "$PT")|$(ww_rows T4)"
section "§LIVE-BUILD — a review reading the live head waits on a build row that is still open, however late the row was born"
# fails-when: `live_sat` asks the judge for the head without first asking the rows plan_read_waits names as its writers.
lb_plan() {  # <T9 status> -> the plan: build T1 landed, review T5 pending, build T9 born after it
  plan_fixture --current 4 "$SANDBOX/lb/plans/e/lb.plan.md" task \
    '| T1 | 4 | build | one | implementor | — | — | 15m | R | src/a.sh | — | — | landed |' \
    '| T5 | 6 | review | the read | critic | — | — | 15m | R | .bionic/docs/record/e/r.md | — | — | pending |' \
    "| T9 | 4 | build | born late | implementor | — | — | 15m | R | src/b.sh | — | — | $1 |"
}
LB="$(lb_plan pending)"
expect_eq "LB-1 build T9 pending: the review is not ready, and its wait names T9" "T9|T5	live:head: build T9 is open	-	-" \
  "$(call units_ready "$LB" 6 | paste -sd, -)|$(call units_waiting "$LB" 6 | awk -F'\t' '$1 == "T5"')"
LB="$(lb_plan landed)"
expect_eq "LB-2 …and with T9 landed the same review is ready" "T5" "$(call units_ready "$LB" 6)"

section "§HELD — inside a held command the table's answer and the status pass are kept for the command, keyed by what they read"
# fails-when: a read inside a held command is not served the command's one read (the count grows), or a plan edited or a
# fact of a row set during the command is served the answer kept before it (a stale read), or anything is kept outside a
# held command. The libraries in one child shell, as a command's process holds them (lib/proof.sh `proof_hold_begin`).
HD_P="$SANDBOX/docs/plans/e/held.plan.md"; HD_C="$SANDBOX/held.count"; mkdir -p "${HD_P%/*}"
printf -- "$U_PAGE"'%s\n%s\n' \
  '| T1 | 4 | build | one | — | 30m | REQ-1 | a.sh | — |' '| T2 | 4 | build | two | — | 30m | REQ-1 | b.sh | — |' > "$HD_P"
HD_F1='run/v1|ev=dispatch|row=T1|name=w-T1|brief=b|sum=s|at=2026-11-01T00:00:01Z'
HD_F2='run/v1|ev=published|row=T1|commit=c1|by=w-T1|at=2026-11-01T00:00:02Z'
# shellcheck disable=SC2016  # the child shell's script
hd_run() {  # <script> -> the child's print; the counters in $HD_C, made empty first
  : > "$HD_C"
  BIONIC_COUNT="$HD_C" HD_P="$HD_P" HD_F1="$HD_F1" HD_F2="$HD_F2" TMPDIR="$SANDBOX" bash -c '. "$1/proof.sh" && . "$1/units.sh" || exit 127
    bionic_need reader.sh reader_q_statuses || exit 127
    hd_st() { _UNITS_FACTS_PLAN="$HD_P" _UNITS_FACTS="$1" _units_statuses "$HD_P" | paste -sd" " -; }
    '"$1" _ "${LIB%/*}" 2>&1
}
hd_n() { awk -v k="$1" '$1 == k { n++ } END { print n + 0 }' "$HD_C"; }
HD_OUT="$(hd_run 'proof_hold_begin || exit 3; a="$(_units_read "$HD_P")"; ra=$?; b="$(_units_read "$HD_P")"; rb=$?
  printf "%s|%s|%s\n" "$ra$rb" "$([ "$a" = "$b" ] && echo same)" "$(printf "%s\n" "$a" | grep -c "^T[12]	")"
  printf "| T3 | 4 | build | three | — | 30m | REQ-1 | c.sh | — |\n" >> "$HD_P"; c="$(_units_read "$HD_P")"
  printf "%s\n" "$(printf "%s\n" "$c" | grep -c "^T[123]	")"; proof_hold_end')"
expect_eq "HELD-1 two reads in one held command: one read counted, the same answer and exit, both rows read (the reader proved)" \
  "00|same|2" "$(printf '%s\n' "$HD_OUT" | sed -n 1p)"
expect_eq "HELD-2 the plan edited during the command is read again: a second read counted, the new row in its answer" \
  "2 3" "$(hd_n table) $(printf '%s\n' "$HD_OUT" | sed -n 2p)"
HD_OUT="$(hd_run '_units_read "$HD_P" >/dev/null; _units_read "$HD_P" >/dev/null; ls "$TMPDIR" | grep -c "^units-" ')"
expect_eq "HELD-3 outside a held command every read is made and nothing is kept" "2 0" "$(hd_n table) $HD_OUT"
HD_OUT="$(hd_run 'proof_hold_begin || exit 3; hd_st "$HD_F1"; hd_st "$HD_F1"
  hd_st "$HD_F1"$'"'"'\n'"'"'"run/v1|ev=step|n=6|at="; hd_st "$HD_F1"$'"'"'\n'"'"'"$HD_F2"; proof_hold_end')"
expect_eq "HELD-4 the status pass: asked twice, and with a pending step that names no row laid over, it is passed once; T1 dispatched" \
  "1|row=T1 state=dispatched name=w-T1 brief=b sum=s|3" \
  "$(printf '%s\n' "$HD_OUT" | head -3 | sort -u | wc -l | tr -d ' ')|$(printf '%s\n' "$HD_OUT" | sed -n 1p)|$(printf '%s\n' "$HD_OUT" | head -3 | grep -c 'state=dispatched')"
expect_eq "HELD-5 a fact of a row set since is passed again and read: a second status pass, T1 landed" \
  "2|row=T1 state=landed name=w-T1 brief=b sum=s commit=c1" "$(hd_n status)|$(printf '%s\n' "$HD_OUT" | sed -n 4p)"

section "§ONCE — inside a held command the schedule, the run's place and the waits are worked out once for the plan and the facts"
# fails-when: a scheduling question asked again in a held command, in the same memo or a later one, works its answer
# out again, or works out the place or the waits again for another question; or an answer is served after the log was
# appended to or the plan edited; or a held answer differs from the one worked out with nothing held.
ON_P="$SANDBOX/docs/plans/e/once.plan.md"; ON_C="$SANDBOX/once.count"
mkdir -p "${ON_P%/*}"
PT="$ON_P.grown" pt T1 4 build one — a.sh T2 4 build two T1 b.sh T3 4 build three — c.sh
PT="$ON_P" pt T1 4 build one — a.sh T2 4 build two T1 b.sh
ON_LOG="$(run_log "$ON_P")"; mkdir -p "${ON_LOG%/*}"
u_log > "$ON_LOG"
# shellcheck disable=SC2016  # the child shell's script
on_run() {  # <held|plain> -> each answer on a line of its own, `|`-joined; the counters in $ON_C, made empty first
  : > "$ON_C"
  BIONIC_COUNT="$ON_C" ON_P="$ON_P" ON_LOG="$ON_LOG" TMPDIR="$SANDBOX" bash -c '. "$1/proof.sh" && . "$1/units.sh" && . "$1/log.sh" || exit 127
    [ "$2" = plain ] || proof_hold_begin || exit 3
    asks() { units_ready "$ON_P" 4 | paste -sd, -; units_ready "$ON_P" 4 | paste -sd, -; units_waiting "$ON_P" 4 | cut -f1,2 | paste -sd, -; }
    units_memoised "$ON_P" asks; units_memoised "$ON_P" asks
    RUN_LOG="$ON_LOG" LOG_AT=2026-11-01T00:00:03Z log_append drop row=T1 why=probe >/dev/null || exit 4
    units_memoised "$ON_P" units_ready "$ON_P" 4 | paste -sd, -
    cp "$ON_P.grown" "$ON_P"
    units_memoised "$ON_P" units_ready "$ON_P" 4 | paste -sd, -
    [ "$2" = plain ] || proof_hold_end' _ "${LIB%/*}" "$1" 2>&1 | paste -sd'|' -
}
on_n() { awk -v k="$1" '$1 == "derive" && $2 == k { n++ } END { print n + 0 }' "$ON_C"; }
cp "$ON_P" "$ON_P.orig"
ON_HELD="$(on_run held)"
expect_eq "ONCE-1 the answers: T1 ready and T2 waiting on it, then T2 once T1 is dropped, then T2 and the new T3 (the reader proved)" \
  "T1|T1|T2	T1|T1|T1|T2	T1|T2|T2,T3" "$ON_HELD"
expect_eq "ONCE-2 held: the ready set and the waits worked out once each over six asks in two memos, once more after the append and once after the edit; the place and the waits once for each facts and plan text" \
  "4 3 3" "$(on_n _units_sched) $(on_n _units_place) $(on_n _units_waits)"
cp "$ON_P.orig" "$ON_P"; u_log > "$ON_LOG"
expect_eq "ONCE-3 with nothing held the same answers are worked out, and none is kept" "$ON_HELD|0" "$(on_run plain)|$(on_n _units_sched)"

section "§RELEASE — whether a row is the plan's release is one function, and each asker's rule of which states count is its argument"
# fails-when: the function admits a row that is not a doc row at a numeric step of 7 or more, or reads the state against
# the rule its asker passes (a pending row counted where only a landed one does, a dropped one where it stands dropped,
# or a state read at all where the asker passes no rule); or the release readers do not load it, so it is undefined.
# One child shell sources the units library, as every asker's process does, and the cases run through one awk program.
# Each row is `<kind> <step> <state> <rule> <answer>`, `-` for an empty field: the rules are `landed` (the publish order,
# the validator's landed release, the post-release readers), `standing` (the approval names, the scheduler) and empty
# (the waits' reader, the order, the validator's order, whose callers skip a dropped row and a word step themselves).
RL_CASES='doc 7 landed landed 1
doc 7 pending landed 0
doc 7 active landed 0
doc 7 dropped landed 0
doc 7 pending standing 1
doc 7 active standing 1
doc 7 landed standing 1
doc 7 dropped standing 0
doc 7 - standing 1
doc 7 dropped - 1
doc 9 pending - 1
doc 6 landed landed 0
doc 6 pending - 0
test 7 landed landed 0
integrate 8 pending standing 0
doc 7a pending - 0
doc x landed landed 0
doc - pending standing 0'
RL_OUT="$(printf '%s\n' "$RL_CASES" | bash -c '. "$1" >/dev/null 2>&1 || exit 127
  awk "$_PLAN_READ_RELEASE_AWK"'"'"'{ for (k = 1; k <= 4; k++) if ($k == "-") $k = ""
    if (release_row($1, $2, $3, $4) != $5) printf "%s %s %s %s: %s\n", $1, $2, $3, $4, release_row($1, $2, $3, $4); n++ }
    END { print "cases=" n }'"'"'' _ "$LIB" 2>&1)"
expect_eq "RL-1 every case answers as its row says, each state under each rule an asker passes (the cases read)" \
  "cases=18" "$RL_OUT"

section "§KINDS — one list holds the kinds of row, which of them take a read-only slot, and the role each kind is run by"
# fails-when: a kind reads a slot or a role other than the one its copies answered before the list, the validator's
# refusal names other kinds, or the tag's rule or the kind words are spelt again outside the list's library.
KD_ALL="$(call units_kinds)"
expect_eq "KD-1 the kinds, in the order the validator's refusal names them; the read-only kinds are verify, walk and review" \
  "build test verify walk review doc integrate close prototype correction|verify walk review|build test correction|review" \
  "$KD_ALL|$(call units_kinds slot readonly)|$(call units_kinds role tag)|$(call units_kinds role questions)"
KD_GOT=""
for KD_K in build test verify walk review doc integrate close prototype '' nope 'build test'; do
  for KD_T in 'a · complexity: complex' 'a · complexity: standard' 'a · complexity: huge' 'a' 'xcomplexity: complex'; do
    KD_GOT="$KD_GOT${KD_K:-(none)}/${KD_T##* }=$(call units_kind_role "$KD_K" "$KD_T");"
  done
done
expect_eq "KD-2 a build or a test row draws its role from the tag, complex the senior implementor and standard the implementor; no other kind, no tag, an undefined word or a word joined to the tag draws one" \
  "build/complex=senior-implementor;build/standard=implementor;build/huge=;build/a=;build/complex=;test/complex=senior-implementor;test/standard=implementor;test/huge=;test/a=;test/complex=;verify/complex=;verify/standard=;verify/huge=;verify/a=;verify/complex=;walk/complex=;walk/standard=;walk/huge=;walk/a=;walk/complex=;review/complex=;review/standard=;review/huge=;review/a=;review/complex=;doc/complex=;doc/standard=;doc/huge=;doc/a=;doc/complex=;integrate/complex=;integrate/standard=;integrate/huge=;integrate/a=;integrate/complex=;close/complex=;close/standard=;close/huge=;close/a=;close/complex=;prototype/complex=;prototype/standard=;prototype/huge=;prototype/a=;prototype/complex=;(none)/complex=;(none)/standard=;(none)/huge=;(none)/a=;(none)/complex=;nope/complex=;nope/standard=;nope/huge=;nope/a=;nope/complex=;build test/complex=;build test/standard=;build test/huge=;build test/a=;build test/complex=;" \
  "$KD_GOT"
expect_eq "KD-3 the role offered a row that names none: the role its questions are dealt for a review row, the senior implementor for a doc row, the implementor for the rest and for a word the list does not hold" \
  "implementor implementor implementor implementor questions senior-implementor implementor implementor implementor implementor" \
  "$(for KD_K in build test verify walk review doc integrate close prototype nope; do call units_kind_offer "$KD_K"; printf ' '; done | sed 's/ $//')"
pt T1 4 nope b1 — a.sh T2 4 build b2 — b.sh
expect_eq "KD-4 the validator refuses a kind the list does not hold, naming the list's kinds" \
  "T1: kind nope is not one of build test verify walk review doc integrate close prototype correction" \
  "$(call units_validate "$PT" | grep -F 'kind nope')"
pt T1 7 correction c1 — a.sh T2 8 correction c2 — b.sh
expect_eq "KD-4b a correction row comes after the merge: one at step 7 is refused naming step 8, one at step 8 is not" \
  "T1: a correction row comes after the merge: put T1 at step 8" "$(call units_validate "$PT" | grep -F 'a correction row')"
pt T1 4 build b1 — a.sh T6 8 integrate merge — record/pt/T6.md T7 8 correction fix — a.sh
expect_eq "KD-4c …and reads the merge: it waits on the integrate row, not on the build row writing its file" "merge|T6" "$(pw T7)"
pt T1 4 build b1 — a.sh T2 4 doc rel — CHANGELOG.md T6 8 integrate merge — record/pt/T6.md T7 8 correction fix — 'a.sh, CHANGELOG.md' \
  T9 8 correction fix2 — a.sh
expect_eq "KD-4d a release row reading head beside two corrections: the table stands with no cycle, the release row waits on the build row and on neither correction, each correction on the merge" \
  "|approval:plan,head|T1|merge|T6|merge|T6" "$(call units_validate "$PT")|$(pw T2)|$(pw T7)|$(pw T9)"
pt T1 4 build b1 — a.sh T6 8 integrate merge — record/pt/T6.md T7 8 correction fix — 'a.sh, CHANGELOG.md' \
  T5 8 doc note CHANGELOG.md n.md T4 8 doc note2 T7 n2.md T8 9 close c CHANGELOG.md record/pt/T8.md
expect_eq "KD-4e a path the correction writes: read at its step it is not waited on, read at a later step it is, and a deps cell naming the correction is obeyed" \
  "approval:plan,head,CHANGELOG.md|T1|merge,CHANGELOG.md|T6 T7|approval:plan,head,T7|T1 T7" "$(pw T5)|$(pw T8)|$(pw T4)"
expect_eq "KD-5 the tag's rule is spelt in one file, the list's library" \
  "payload/scripts/lib/units.sh" "$(kd_spelt 'complexity:[[:space:]]*([[:alpha:]]+)')"
expect_eq "KD-5b …and the kinds in one line nowhere, so the validator's words are the list's" \
  "" "$(kd_spelt 'build test verify walk review doc integrate close prototype correction')"
kd_reader() {  # -> the kinds hooks/poker/plan.sh reads as a reader row's, one record of its own owed, of every kind and a word none holds
  bash -c 'eval "$(/usr/bin/grep -E "^poker_reader_kind\(\) " "$1")" || exit 1
    for k in $2 nope; do poker_reader_kind "$k" && printf "%s " "$k"; done' _ "$BIONIC_HOOKS_DIR/poker/plan.sh" "$KD_ALL" | sed 's/ $//'
}
expect_eq "KD-6 a reader row, which owes a record of its own when its Files name none, is a test, verify, walk or review row" \
  "test verify walk review" "$(kd_reader)"

section "§READER — a review row's reader is the one role its questions are dealt to, asked of the library, and a mark of its task cell is read by one function"
# fails-when: the deal answers a role for questions two roles hold, or none for one role's (RD-1, RD-2); a review row's
# kind draws no role from its questions with the plan given (RD-3); a mark is read past the next one, or a cell with none
# reads words (RD-4); or the deal is spelt again outside the library (RD-5).
for RD_R in double single; do printf -- '---\ncanonical_sdlc_version: 15\nrigor: %s\nscale: wave\n---\n' "$RD_R" > "$SANDBOX/rd-$RD_R.md"; done
rd_deal() {  # <plan> <questions> -> rc:role:the reason's first words
  bash -c '. "$1" >/dev/null 2>&1 || exit 127; units_reader "$2" "$3"; r=$?; printf "%s:%s:%s" "$r" "$UNITS_READER" "${UNITS_READER_SAID%% rigor*}"' \
    _ "$LIB" "$1" "$2"
}
expect_eq "RD-1 at double rigor evidence is the auditor's and adversarial with structure the critic's; evidence with adversarial, none named, or an unknown word is no one role's, the reason naming the deal" \
  "0:auditor:|0:critic:|1::evidence and adversarial are dealt to different roles at double|1::evidence and adversarial and structure are dealt to different roles at double|1::bogus is dealt to no role at double" \
  "$(rd_deal "$SANDBOX/rd-double.md" evidence)|$(rd_deal "$SANDBOX/rd-double.md" adversarial,structure)|$(rd_deal "$SANDBOX/rd-double.md" evidence,adversarial)|$(rd_deal "$SANDBOX/rd-double.md" '')|$(rd_deal "$SANDBOX/rd-double.md" bogus)"
expect_eq "RD-2 at single rigor the critic holds every question, so none named is the critic's too" \
  "0:critic:|0:critic:" "$(rd_deal "$SANDBOX/rd-single.md" evidence,adversarial)|$(rd_deal "$SANDBOX/rd-single.md" '')"
expect_eq "RD-3 a review row's kind draws the role its questions are dealt to when the plan is given, and none without it" \
  "auditor|critic|critic|" \
  "$(call units_kind_role review 'a · questions: evidence' "$SANDBOX/rd-double.md")|$(call units_kind_role review 'a · questions: adversarial,structure' "$SANDBOX/rd-double.md")|$(call units_kind_role review 'a · questions: evidence' "$SANDBOX/rd-single.md")|$(call units_kind_role review 'a · questions: evidence')"
expect_eq "RD-4 a mark's words end at the next mark; a cell holding another mark only reads none, and the questions read through the same reader" \
  "tests/a.test.sh, b.test.sh||z.test.sh|x,y" \
  "$(call units_mark 'a · reruns: tests/a.test.sh, b.test.sh · questions: x' reruns)|$(call units_mark 'a · questions: x' reruns)|$(call units_mark 'a · reruns: z.test.sh' reruns)|$(call units_questions "$(printf 'T1\t6\treview\ta · reruns: q.test.sh · questions: x,y')")"
expect_eq "RD-5 the deal's refusal is spelt in one file, the library's" \
  "payload/scripts/lib/units.sh" "$(kd_spelt 'and a review row is one role')"

section "§LISTS — the measured keys follow their source"
LS_S="$BIONIC_HOOKS_DIR/poker/sitrep.sh"
ls_k() { (. "$REPO_ROOT/tests/lib/rehearsal-read.sh"; rt_measured_keys "$1"); }
awk '1; /^  sitrep_m waste.waiting-on-you /{print "  sitrep_m zz.planted x"}' "$LS_S" > "$SANDBOX/ls.sh"
expect_eq "LISTS-1 the keys hold tests.cap, and a measure planted in the sheet's calls ends them" "yes|$(ls_k "$LS_S") zz.planted" \
  "$([[ " $(ls_k "$LS_S") " == *" tests.cap "* ]] && echo yes)|$(ls_k "$SANDBOX/ls.sh")"

section "§WIDTH — units_width: chain, peak, mean, narrow stretches with the rows running, each edge's class, implied rows"
# fails-when: the mean over the rows or the minutes in all left out; a stretch naming the chain's first row; the point
# read at the wrong end of an edge; a registry file counted shared; all waits read as the kind's.
wd() { tr ' ' '\t' | call units_width "$@" | tr '\t' ' ' | paste -sd'|' -; }
expect_eq "WD-1 the minutes in all are every row's, and the mean is them over makespan: A then B, C alone, 60 each, is 1.5" "chain A,B 120|width 2|total 180|mean 1.5" \
  "$({ printf 'N %s 60\n' A B C; echo E A B; } | wd 3)"
expect_eq "WD-2 a narrow stretch names the row running: B alone while D waits, ceiling 3" "chain A,B,D 180|width 2|total 240|mean 1.3|narrow 60 120 1 B" \
  "$({ printf 'N %s 60\n' A B C D; printf 'E %s %s\n' A B B D; } | wd 3)"
WD="$SANDBOX/docs/plans/e/wd.plan.md"; PT="$WD" pt T1 4 build a — 'lib/a.sh, tests/CENSUS.md' T2 4 build b lib/a.sh lib/b.sh T3 4 build c T1 lib/a.sh \
  T4 4 build d T1 'lib/d.sh, tests/CENSUS.md' T5 4 build 'e from record/w/T1.md' T1 lib/e.sh T8 4 test 'run · point' T5 r T9 4 build f T8 lib/f.sh T6 4 doc g — CHANGELOG.md
sed 's#^\(| T1 .*\)— |$#\1record/w/T1.md |#' "$WD" > "$WD.t" && mv "$WD.t" "$WD"
WD_E="$({ printf 'N T%s 30\n' 1 2 3 4 5 6 8 9; printf 'E %s %s\n' T5 T8 T8 T9 T1 T2 T1 T3 T1 T4 T1 T5 T1 T6; } | wd 9 "$WD")"
expect_contains "WD-3 an edge into a point is into-point, one out of it after-point" "|edge T5 T8 into-point|edge T8 T9 after-point|" "$WD_E"
expect_contains "WD-4 a deps path is path, a shared file shared-file, a registry file alone unexplained, a named record artifact" \
  "|edge T1 T2 path|edge T1 T3 shared-file|edge T1 T4 unexplained|edge T1 T5 artifact|" "$WD_E"
expect_eq "WD-5 the doc row waiting by its kind's head alone is implied, no row a deps cell names" "implied T6" "${WD_E##*unexplained|}"

section "§OWN-DOCS — a row born on the orchestrator's own call whose Files are all prose is exempt from fix-cap:, read from its Files each time"
# FIXTURE FIDELITY: §DEBT's plans and the real verb for the birth; the reader cases plant the born event as the verb writes
# it and the Files cell in the plan, because an edit of the cell and an amend are what widen it afterwards.
# fails-when: a documents-only own row is counted or refused at the cap, a row with one code or test path among its
# documents is exempt (the first path alone asked, or the Files read after the own rule), an empty Files cell or a path
# off the prose list is exempt, or a row widened after its birth keeps the class it was born with.
od_cell() {  # <repo> <id> -> the plan's cell for the row
  local p; p="$(sed -n 's/^plan=//p' "$1/.bionic/tmp/engaged-$DB_SID.state")"
  awk -F'|' -v r="$2" '$2 ~ "^ *" r " *$" { gsub(/^ +| +$/, "", $9); print $9 }' "$p"
}
od_class() {  # <plan> <id>... -> each row's class, a space between, from one count
  db_lib units_born_counted "$1" | awk -F'\t' -v ids="${*:2}" 'BEGIN { n = split(ids, w, " ") } { c[$1] = $3 } END { for (i = 1; i <= n; i++) printf "%s%s", (i > 1 ? " " : ""), c[w[i]] }'
}
OD_DOCS="CHANGELOG.md, docs/adrs/x.md"
OD_ROWS="$(db_row T3 lib/c1.sh)
$(db_row T8 "$OD_DOCS, hooks/x.sh, tests/y.test.sh")"
OD_LED="$(db_led T3 "review S2 on of=$DB_CARRIED/critic.md#1")"
OD_R="$(db_repo od-docs)"; OD_P="$(db_plan "$OD_R" 1 "$OD_ROWS" "$OD_LED" 'fix-cap-raiser: person')"
db_poke "$DB_POKER" "$OD_R" T6 "$OD_DOCS" own
expect_eq "OD-1 an own-call row whose Files are CHANGELOG.md and a path in the docs home is born at the cap (exit 0), its line saying it is a document fix, not counted" \
  "0|yes|" "$DB_RC|$(own_has "$DB_OUT" "T6 is born on the orchestrator's own call · a document fix, not counted under fix-cap;")|$(own_has "$DB_OUT" "counted 1 of")"
expect_eq "OD-1b …its born event is written, and the one counter says exempt for it and counted for the carried row" \
  "yes|exempt counted" "$([ -n "$(own_ev "$OD_R" T6)" ] && echo yes)|$(od_class "$OD_P" T6 T3)"
OD_R="$(db_repo od-mix)"; OD_P="$(db_plan "$OD_R" 1 "$OD_ROWS" "$OD_LED" 'fix-cap-raiser: person')"
db_poke "$DB_POKER" "$OD_R" T6 "$OD_DOCS, hooks/x.sh" own
expect_eq "OD-2 the same documents and one code file is counted, so refused past the cap (exit 1) naming the count" "1|yes|" \
  "$DB_RC|$(own_has "$DB_OUT" "born: own is past fix-cap: 1 of cap 1 rows are counted")|$(own_ev "$OD_R" T6)"
OD_R="$(db_repo od-test)"; OD_P="$(db_plan "$OD_R" 1 "$OD_ROWS" "$OD_LED" 'fix-cap-raiser: person')"
db_poke "$DB_POKER" "$OD_R" T6 "tests/y.test.sh, $OD_DOCS" own
expect_eq "OD-2b one test file, listed first, is counted too (exit 1)" "1|yes" \
  "$DB_RC|$(own_has "$DB_OUT" "born: own is past fix-cap: 1 of cap 1 rows are counted")"
od_plan() {  # <label> <Files cell of T6> <extra born events> -> a plan with T3 counted and T6 born own with that cell
  local r; r="$(db_repo "od-$1")"
  db_plan "$r" 9 "$(db_row T3 lib/c1.sh)
$(db_row T6 "$2")" "$OD_LED
$(db_led T6 own)${3:+
$3}" >/dev/null
  printf '%s' "$r"
}
od_one() { od_class "$(sed -n 's/^plan=//p' "$1/.bionic/tmp/engaged-$DB_SID.state")" T6; }
OD_Q="$(od_plan empty "—")"
expect_eq "OD-3 a row with an empty Files cell is counted, not exempt" "counted" "$(od_one "$OD_Q")"
OD_Q="$(od_plan code "lib/a.sh")"
expect_eq "OD-3b a code file alone is counted" "counted" "$(od_one "$OD_Q")"
OD_Q="$(od_plan doc-one "README.md")"
expect_eq "OD-3c one document alone is exempt: the answer is the prose list's, so the empty cell above is no accident" "exempt" "$(od_one "$OD_Q")"
OD_Q="$(od_plan rec ".bionic/docs/record/wave-01-debt/T6.md, CHANGELOG.md")"
expect_eq "OD-4 a record file named from the root (.bionic/docs/record/...) is prose, so the row is exempt" "exempt" "$(od_one "$OD_Q")"
OD_Q="$(od_plan bare "record/wave-01-debt/T6.md")"
expect_eq "OD-4b a record path written without the .bionic/docs head is no prose to the list, so the row is counted" "counted" "$(od_one "$OD_Q")"
OD_Q="$(od_plan cfg "docs/adrs/x.md, notes/y.txt")"
expect_eq "OD-5 a path off the prose list (notes/y.txt) makes the row counted" "counted" "$(od_one "$OD_Q")"
OD_R="$(db_repo od-born)"; OD_P="$(db_plan "$OD_R" 9 "$(db_row T3 CHANGELOG.md)" "$OD_LED")"
expect_eq "OD-6 a review-born row with only a document in its Files is counted as before: the rule is for own rows" "counted" "$(od_class "$OD_P" T3)"
OD_Q="$(od_plan widen "CHANGELOG.md")"
OD_QP="$(sed -n 's/^plan=//p' "$OD_Q/.bionic/tmp/engaged-$DB_SID.state")"
OD_A="$(od_class "$OD_QP" T6)"
sed 's#^\(| T6 .*| \)CHANGELOG.md\( | — |\)$#\1CHANGELOG.md, hooks/x.sh\2#' "$OD_QP" > "$OD_QP.t" && mv "$OD_QP.t" "$OD_QP"
expect_eq "OD-7 the class is read from the Files each time the cap is counted: widened in the plan after its birth, an exempt row is counted" \
  "exempt|counted|CHANGELOG.md, hooks/x.sh" "$OD_A|$(od_class "$OD_QP" T6)|$(od_cell "$OD_Q" T6)"
OD_Q="$(od_plan amend-code "CHANGELOG.md" "hand|what=amend|name=w-T6|row=T6|files=+hooks/x.sh|why=the fix needs it")"
expect_eq "OD-8 an amend that adds a code file to the row, in the run's log, makes it counted from then on, the plan's cell unchanged" \
  "counted|CHANGELOG.md" "$(od_one "$OD_Q")|$(od_cell "$OD_Q" T6)"
OD_Q="$(od_plan amend-doc "CHANGELOG.md" "hand|what=amend|name=w-T6|row=T6|files=+docs/adrs/x.md|why=another document")"
expect_eq "OD-8b an amend that adds a document only leaves it exempt" "exempt" "$(od_one "$OD_Q")"
OD_Q="$(od_plan amend-other "CHANGELOG.md" "hand|what=amend|name=w-T7|row=T7|files=+hooks/x.sh|why=another row")"
expect_eq "OD-8c an amend of another row leaves it exempt" "exempt" "$(od_one "$OD_Q")"

section "§ASKS — the readers in units, plans, asks and walls ask the run's log"
# FIXTURE FIDELITY: §DEBT's plan, its log carrying the events each reader folds, written in the verbs' shapes.
# fails-when: a reader answers otherwise than from the run's log, so it prints nothing or another answer.
AS_R="$(db_repo asks)"; AS_H="$(printf 'a%.0s' {1..40})"
AS_P="$(db_plan "$AS_R" 10 "" "$(printf '%s\n' 'published|row=T2|commit=ABCDEF1' \
  'verdict|row=T2|commit=c0ffee1200|suite=a.test.sh|result=green|log=-' \
  'approval|key=standing.1|scope=approval:ship-a|covers=ship-a:T1:1.2|said=ships are yours' 'approval|key=ship-a|by=standing.1|said=s' \
  'ask|key=approve:x|title=t|prompt=p' 'ask|key=approve:x|reply=me|answer=yes' \
  "proof|kind=walk|head=$AS_H|evidence=walk.md|result=pass|scope=whole|environments=local,ci")" \
  'goals: gate · a green (a.test.sh §ONE)')"
# Each reader is handed the log by its address in the record, as its callers hand it (lib/line.sh `line_record`).
AS_REC="$AS_R/.bionic/docs/$DB_OWN/run.log"
as_ask() { bash -c 'for l in units plan owed walls line; do . "$1/$l.sh" >/dev/null 2>&1 || exit 9; done; shift; "$@"' _ "$REPO_ROOT/payload/scripts/lib" "$@" 2>/dev/null; }
expect_eq "AS-1 units_record_landings: each published row in order, its commit in lower case" "$(printf '1\tT1\t\n2\tT2\tabcdef1')" "$(as_ask units_record_landings "$AS_REC")"
expect_eq "AS-2 plan_goals_read: a suite goal reads its newest green" "$(printf 'reached\tgate\ta green\ta.test.sh green at c0ffee12')" "$(as_ask plan_goals_read "$AS_P" "$AS_REC" "")"
expect_eq "AS-3 owed_standing: the standing rule, its scope, its use and the list it covers" "$(printf 'standing.1\tapproval:ship-a\t2026-10-20T00:00:13Z\tships are yours\tship-a@2026-10-20\tship-a:T1:1.2')" "$(as_ask owed_standing "$AS_P")"
expect_eq "AS-4 owed_stops: the asks after Step 3 and their minutes" "$(printf '1\t0')" "$(as_ask owed_stops "$AS_P")"
# The evidence gate defines its readers inside its own body, so this one is taken from the file as written.
AS_WALK="$(sed -n '/^_eg_v15_walk_envs() {/,/^}/p' "$REPO_ROOT/payload/scripts/lib/walls.sh")"
as_walk() { bash -c 'for l in reader proof line walls; do . "$1/$l.sh" >/dev/null 2>&1 || exit 9; done
  eval "$3"; _eg_v15_walk_envs "$2"' _ "$REPO_ROOT/payload/scripts/lib" "$1" "$AS_WALK" 2>/dev/null; }
expect_nonempty "AS-5 setup: the gate's walk reader is found in walls.sh" "$AS_WALK"
expect_eq "AS-5 _eg_v15_walk_envs: the walk proof's environments" "local,ci" "$(as_walk "$AS_P")"
# fails-when: a landing reader handed a log no plan joins answers it as no landings, or refuses it without its words.
# The same lines at a path outside the record: a log no plan joins, so each reader refuses it where AS-1 reads it.
AS_ODD="$AS_R/.bionic/tmp/odd.log"; mkdir -p "${AS_ODD%/*}"
bash -c '. "$1/log.sh" >/dev/null 2>&1 && log_file "$2" && cat "$_LOG_FILE"' _ "$REPO_ROOT/payload/scripts/lib" "$AS_REC" > "$AS_ODD"
as_say() {  # <function> <args…> -> `<stdout>|rc=<exit>|<stderr>` of it, stdin empty
  local o rc
  o="$(bash -c 'for l in units plan owed walls line; do . "$1/$l.sh" >/dev/null 2>&1 || exit 9; done; shift; "$@"' _ "$REPO_ROOT/payload/scripts/lib" "$@" \
    < /dev/null 2>"$AS_R/.bionic/tmp/as.err")"; rc=$?
  printf '%s|rc=%s|%s' "$o" "$rc" "$(cat "$AS_R/.bionic/tmp/as.err")"
}
AS_W="reader: $AS_ODD joins to no plan, so it is not read: a run's log is named by its address, <docs>/record/<run>/run.log"
expect_eq "AS-6 setup: the odd path holds the log's two landings" "2" "$(grep -c '|ev=published|' "$AS_ODD")"
expect_eq "AS-6 units_record_landings handed a log no plan joins exits 2 with the reader's words, where AS-1 reads two landings" \
  "|rc=2|$AS_W" "$(as_say units_record_landings "$AS_ODD")"
expect_eq "AS-6b units_landings refuses it too, never answering no landed rows" "|rc=2|$AS_W" "$(as_say units_landings "$AS_P" "$AS_ODD")"
expect_eq "AS-6c …and units_unrecorded, never answering every merge unrecorded" "|rc=2|$AS_W" "$(as_say units_unrecorded "$AS_P" "$AS_ODD")"

section "§CAN-RUN — whether a plan can run is one function: the plan card, a change to the plan and a task added later each refuse when it does"
# FIXTURE FIDELITY: a planted plan at 15 the shipped check passes, run through the shipped card and poker and through a
# copy whose lib/units.sh ends with units_runnable planting a fault in every row; each verb is the real one, bound as
# DB_SID. A change and a task added later answer for the rows they touch, so the change edits the first build row.
# fails-when: one of the three keeps a check of its own, so a stubbed refusal leaves it answering as before.
CN_M="$DB_ROOT/mut-runnable"; rm -rf "$CN_M"; mkdir -p "$CN_M/hooks" "$CN_M/scripts/lib"
for s in "$REPO_ROOT/payload/scripts"/*; do [ "$(basename "$s")" = lib ] || ln -s "$s" "$CN_M/scripts/$(basename "$s")"; done
for s in "$REPO_ROOT/payload/scripts/lib"/*; do [ "$(basename "$s")" = units.sh ] || ln -s "$s" "$CN_M/scripts/lib/$(basename "$s")"; done
for s in "${BIONIC_HOOKS_DIR}"/*; do ln -s "$s" "$CN_M/hooks/$(basename "$s")"; done
{ cat "$REPO_ROOT/payload/scripts/lib/units.sh"; cat <<'STUB'; } > "$CN_M/scripts/lib/units.sh"
units_runnable() { plan_read_rows "$1" Tasks id | awk -F'\t' '{ sub(/^id=/, "", $1); print $1 ": a fault the stub plants" }'; return 1; }
STUB
cn_repo() {  # <label> -> CN_R, CN_P: a plan at 15 the card draws, approved and bound to DB_SID, with one criterion
  CN_R="$(db_repo "$1")"; CN_P="$(db_plan "$CN_R" 2 "" "" 'fix-forecast: 1')"
  sed -e 's#| T5 | 5 | verify | the floor | T1, T2 | 30 | REQ-1 | — | — |#| T5 | 5 | verify | The floor. The suite runs once. | T1, T2 | 30 | REQ-1 | record/T5.md | record/T5.md |#' \
    -e 's/| the first build |/| The first build. One script is written. |/' -e 's/| the second build |/| The second build. One script is written. |/' \
    -e 's/^# fixture wave$/&\
\
## Goal\
\
A fixture./' "$CN_P" > "$CN_P.t" && mv "$CN_P.t" "$CN_P"
  plan_fixture_criteria >> "$CN_P"
  ( cd "$CN_R" && HOME="$DB_ROOT/home" bash -c '. "$1/owed.sh" && owed_approved_keep "$2"' _ "$REPO_ROOT/payload/scripts/lib" "$CN_P" ) \
    || printf 'units: the approved text of %s was not kept\n' "$CN_P" >&2
}
cn_card() { CN_OUT="$(cd "$CN_R" && HOME="$DB_ROOT/home" CLAUDE_CODE_SESSION_ID= bash "$1/card.sh" step3 "$CN_P" 2>&1)"; CN_RC=$?; }   # <scripts dir>
cn_amend() { CN_OUT="$(cd "$CN_R" && env CLAUDE_CODE_SESSION_ID="$DB_SID" HOME="$DB_ROOT/home" CLAUDE_CONFIG_DIR="$DB_ROOT/config" BIONIC_GATE_DIR="$DB_ROOT/gate" BIONIC_PLUGINS_DIR="$DB_ROOT/no-plugins" bash "$1" plan-amend 2>&1)"; CN_RC=$?; }   # <poker>
cn_said() { printf '%s' "$CN_RC|$(printf '%s\n' "$CN_OUT" | /usr/bin/grep -q 'a fault the stub plants' && echo 1 || echo 0)"; }
expect_eq "CN-0 precondition: the copy's units.sh parses and differs from the shipped one, which the check passes on this plan" "0 differs 0" \
  "$(bash -n "$CN_M/scripts/lib/units.sh"; echo "$?") $(cmp -s "$CN_M/scripts/lib/units.sh" "$REPO_ROOT/payload/scripts/lib/units.sh" && echo same || echo differs) $(cn_repo cn-pre; db_lib units_runnable "$CN_P" >/dev/null; echo "$?")"
cn_repo cn-card; cn_card "$REPO_ROOT/payload/scripts"; CN_A="$(cn_said)"; cn_card "$CN_M/scripts"
expect_eq "CN-1 the plan card draws the sound plan, and with the check stubbed to refuse exits 64 naming its fault" "0|0 64|1" "$CN_A $(cn_said)"
cn_repo cn-amend; sed 's/| The first build. One script is written. |/| The first build. One script is written twice. |/' "$CN_P" > "$CN_P.t" && mv "$CN_P.t" "$CN_P"
cn_amend "$CN_M/hooks/session-poker.sh"; CN_A="$(cn_said)"; cn_amend "$DB_POKER"
expect_eq "CN-2 a change to the plan is refused naming the stubbed fault, and asked by the shipped poker" "1|1 0|0" "$CN_A $(cn_said)"
cn_repo cn-add; db_poke "$CN_M/hooks/session-poker.sh" "$CN_R" T6 lib/z.sh 'review S2 on'; CN_RC="$DB_RC"; CN_OUT="$DB_OUT"; CN_A="$(cn_said)"
db_ta "$DB_POKER" "$CN_R" T6 lib/z.sh 'review S2 on'; CN_RC="$DB_RC"; CN_OUT="$DB_OUT"
expect_eq "CN-3 a task added later is refused naming the stubbed fault, and born by the shipped poker" "1|1 0|0" "$CN_A $(cn_said)"
CN_R="$(db_repo cn-since)"; db_plan "$CN_R" 2 "" "" 'fix-forecast: 1' >/dev/null
db_poke "$DB_POKER" "$CN_R" T6 lib/z.sh 'review S2 on'
expect_eq "CN-4 a task added beside an approved row whose Files name no record is born (exit 0), that fault printed as a note" "0|1" \
  "$DB_RC|$(printf '%s\n' "$DB_OUT" | /usr/bin/grep -c 'note — .*T5: a verify row.s Files name no record')"
section "§OWN-PUBLISH — the publishing row the orchestrator holds is one function's answer, asked of the plan and the log"
# fails-when: the rule is spelt again in the tick, so a row the tick lands is no longer the one the fill leaves out; a
# dispatched row, a point, a row with a tree or a kind outside the six is named; the kind filter names another kind.
OP="$SANDBOX/docs/plans/e/op.plan.md"; mkdir -p "${OP%/*}"
printf -- "$U_PAGE"'| T1 | 4 | build | b | — | 30m | R | src/a.sh | — |\n| T2 | 4 | doc | d | — | 30m | R | CHANGELOG.md | — |\n| T3 | 8 | integrate | merge | — | 30m | R | r/T3.md | — |\n| T4 | 8 | integrate | merge two | — | 30m | R | r/T4.md | — |\n| T5 | 4 | test | pt · point · | — | 30m | R | r/T5.md | — |\n' > "$OP"
OP_LOG="$(run_log "$OP")"; mkdir -p "${OP_LOG%/*}"
printf 'run/v1|ev=%s|at=2026-12-01T00:00:0%sZ\n' 'step|n=8' 1 'approval|key=step3|by=me|said=approved' 2 > "$OP_LOG"
op_ids() { call units_orchestrator_rows "$OP" "$@" | awk -F'\t' '{ printf "%s%s:%s", (n++ ? " " : ""), $1, $2 }'; }
expect_eq "OP-1 every pending record row of the six kinds is the orchestrator's, a build row and a point are not; with a kind, only that kind" \
  "T2:doc T3:integrate T4:integrate|T3:integrate T4:integrate|" "$(op_ids)|$(op_ids integrate)|$(op_ids build)"
printf 'run/v1|ev=dispatch|row=T3|agent=w-T3|at=2026-12-01T00:00:05Z\n' >> "$OP_LOG"
expect_eq "OP-2 a row an agent was dispatched for is no longer the orchestrator's, the other integrate row still is" "T4:integrate" "$(op_ids integrate)"
finish
