# tests/close-out.prelude.sh — the sandbox, pins and drivers every close-out part shares; not a suite.
# The fixture is a real git repository because two acts are git verdicts (`merge-base --is-ancestor`, `git cherry`)
# a stub would get wrong in the safe direction. Act 3 wipes the engagement marker, so each hook drive arms its own.

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
CO_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=/dev/null
declare -F seal_fixture >/dev/null 2>&1 || { [ -r "$CO_HERE/lib/seal-fixture.sh" ] && . "$CO_HERE/lib/seal-fixture.sh"; } \
  || { echo "close-out.prelude.sh: cannot load $CO_HERE/lib/seal-fixture.sh" >&2; exit 1; }
[ -r "$CO_HERE/lib/maker-stop.sh" ] && . "$CO_HERE/lib/maker-stop.sh" \
  || { echo "close-out.prelude.sh: cannot load $CO_HERE/lib/maker-stop.sh" >&2; exit 1; }
SCRIPT="$REPO_ROOT/payload/scripts/close-out.sh"
RUN_LIB="$REPO_ROOT/payload/scripts/lib/run.sh"
HOOK="${BIONIC_HOOKS_DIR}/bash-walls.sh"

# `cd ""` succeeds where it stands, so a failed mktemp stops the suite before the cleanup could remove its directory.
SANDBOX="$(d="$(mktemp -d "${TMPDIR:-/tmp}/close-out-test.XXXXXX")" && cd "$d" && pwd -P)" \
  || { echo "close-out.prelude.sh: no sandbox under ${TMPDIR:-/tmp}" >&2; exit 1; }
# TS_LIVE_PIDS -> `own_pid` records the EXIT trap ends
[ -r "$CO_HERE/lib/own-pid.sh" ] && . "$CO_HERE/lib/own-pid.sh" \
  || { echo "close-out.prelude.sh: cannot load $CO_HERE/lib/own-pid.sh" >&2; exit 1; }
TS_LIVE_PIDS=""
cleanup() {
  own_end $TS_LIVE_PIDS
  chmod -R u+w "$SANDBOX" 2>/dev/null
  rm -rf "$SANDBOX"
}
trap cleanup EXIT

SB_HOME="$SANDBOX/home"
mkdir -p "$SB_HOME/.claude"

# A redirected HOME has no ~/.gitconfig, so every fixture commit is made by this identity.
export GIT_AUTHOR_NAME=fixture GIT_AUTHOR_EMAIL=fixture@example.invalid
export GIT_COMMITTER_NAME=fixture GIT_COMMITTER_EMAIL=fixture@example.invalid

# contains <haystack> <needle> -> yes|no; a function, since bash 3.2 truncates a `case` in a substitution at its first `)`.
contains() {
  case "$1" in
    *"$2"*) printf 'yes' ;;
    *)      printf 'no'  ;;
  esac
}

[ -r "$CO_HERE/lib/close-out-fixture.sh" ] && . "$CO_HERE/lib/close-out-fixture.sh" \
  || { echo "close-out.prelude.sh: cannot load $CO_HERE/lib/close-out-fixture.sh" >&2; exit 1; }

# add_unreached_branch <project> -> `wt/01-y` with one commit the working branch never took
add_unreached_branch() {
  (
    in_fixture "$1" || exit 1
    git checkout -q -b wt/01-y wave/01-fixture
    printf 'never landed\n' >> file.txt
    git commit -q -am "unreached" >/dev/null 2>&1
    git checkout -q main
  )
}

# add_foreign_unreached_branch <project> -> `wt/07-z`, another wave's, with one commit main never took
add_foreign_unreached_branch() {
  (
    in_fixture "$1" || exit 1
    git checkout -q -b wt/07-z main
    printf 'foreign wave work\n' >> file.txt
    git commit -q -am "foreign unreached" >/dev/null 2>&1
    git checkout -q main
  )
}

# mk_census_fixture <name> <working-branch> <tasks-rows> -> a one-commit project whose census is the table's alone.
mk_census_fixture() {
  local name="$1" working="$2" rows="$3"
  local p="$SANDBOX/$name"
  local aroot="$SANDBOX/$name-archive"
  local title="census tests only" cols="| id | step | kind | task | agent | deps | size | serves | Files | status | worktree |"
  local sep="|---|---|---|---|---|---|---|---|---|---|---|" matrix=""
  if [ -n "${CO_NOWT:-}" ]; then
    title="no worktree column at all (C4)"; cols="${cols% worktree |}"; sep="${sep%---|}"
    matrix="## Verification Matrix

stack-health: n/a: no long-running serve

| AC | tier | status | evidence | auditor |
|---|---|---|---|---|
| AC-1 | T1 | discharged | see AC-1 | CONFIRMED |

AC-1:
  fails-when: the planted defect this eval must go red on
  evidence: record/generic-evidence.md
  tier-run: bash tests/close-out-1.test.sh
  readback: the two lifecycle blocks the script wrote

"
  fi
  mkdir -p "$p/.bionic/docs/plans/epic-fx" "$p/.bionic/docs/record" "$p/.bionic/tmp" "$aroot"
  printf 'archive-root: %s\n' "$aroot" > "$p/.bionic/config.yaml"
  # the dry-run judges the open plan, so the matrix evidence file must exist
  printf 'generic fixture proof — this suite tests the tail, not the artifact.\n' \
    > "$p/.bionic/docs/record/generic-evidence.md"
  cat > "$p/.bionic/docs/plans/epic-fx/wave-01-fixture.plan.md" <<PLAN_CENSUS
---
governing-skill: canonical-sdlc
canonical_sdlc_version: 14
intent: bugfix
rigor: single
scale: wave
deploy_target: n/a
use_worktree: false
has_ui: false
multi_agent: false
walk: exempt
archive-root: ${aroot}
---

# fixture register plan — ${title}

## SDLC State

integration-branch: main
working-branch: ${working}
base: main @ fixture
intent: bugfix
rigor: single
scale: wave
current: 7
approved-by: fixture 2026-09-14T00:00Z "approved"

- Step 7: CLOSED — n/a: no ADR owed by a fixture
- Step 8: (pending)

## Tasks

${cols}
${sep}
${rows}

${matrix}## Handoff

- resume point: Step 8 open; the tail has not run.
- open blockers: none.
PLAN_CENSUS
  (
    in_fixture "$p" || exit 1
    git init -q . >/dev/null 2>&1
    fixture_own || exit 1
    git symbolic-ref HEAD refs/heads/main
    printf '.bionic/\n' > .gitignore
    printf 'seed\n' > file.txt
    git add -A >/dev/null 2>&1
    git commit -q -m "seed" >/dev/null 2>&1
  ) || maker_stop mk_census_fixture "the fixture at $p was not made"
  co_page15 "$p"
  seal_fixture "$p/$PLAN_REL" "$p/$LOG_REL"
  printf '%s\n' "$p"
}

# mk_census_branch <project> <branch> -> a bare branch ref off HEAD
mk_census_branch() {
  fixture_git "$1" branch "$2" >/dev/null 2>&1
}

# mk_census_fixture_nowt <name> <working-branch> <tasks-rows> -> mk_census_fixture with no `worktree` column
mk_census_fixture_nowt() { CO_NOWT=1 mk_census_fixture "$@"; }

PLAN_REL=".bionic/docs/plans/epic-fx/wave-01-fixture.plan.md"
EPIC_REL=".bionic/docs/plans/epic-fx/epic.plan.md"
CONT_REL=".bionic/docs/record/wave-01-fixture/continuation.md"
LOG_REL=".bionic/docs/record/wave-01-fixture/run.log"
TASKS_WORDS="mark every 4/"

co_handoff_rel() { bash "$REPO_ROOT/payload/scripts/reader.sh" "$1/$PLAN_REL" handoff 2>/dev/null | sed -n 's/^path=//p'; }

# co_step_answer <project> [<n>] -> the reader's step answer; with <n>, over the log cut at its last step-<n> event.
co_step_answer() {
  if [ -z "${2:-}" ]; then bash "$REPO_ROOT/payload/scripts/reader.sh" "$1/$PLAN_REL" step 2>/dev/null; return; fi
  bash -c '. "$1/lib/reader.sh" || exit 9
    f="$(awk -v n="|ev=step|n=$3|" "{ l[NR] = \$0; if (index(\$0, n)) c = NR } END { for (i = 1; i <= c; i++) print l[i] }" "$2")"
    [ -n "$f" ] || exit 1
    reader_facts() { printf "%s\n" "$f"; }; reader_q_step -' _ "$REPO_ROOT/payload/scripts" "$1/$LOG_REL" "$2" 2>/dev/null
}

# release_approved <project> -> the approve verb's event at the working branch's head
release_approved() {
  local wb; wb="$(sed -n 's/^working-branch: //p' "$1/$PLAN_REL" | head -1)"
  printf 'run/v1|ev=approval|key=release|by=Dana Fixture|head=%s|said=Ship it.|at=2026-10-04T12:30:00Z\n' \
    "$(fixture_git "$1" rev-parse --verify -q "refs/heads/$wb")" >> "$1/$LOG_REL" || return
  seal_fixture "$1/$PLAN_REL" "$1/$LOG_REL"
}


CO_OUT=""
CO_RC=0
# run_close <project> <verb> -> CO_OUT (stdout and stderr) and CO_RC
run_close() {
  local proj="$1" verb="$2" f="$SANDBOX/co-out"
  # claude_home() reads CLAUDE_CONFIG_DIR before HOME, and this suite's own session sets it, so it is pinned too.
  ( in_fixture "$proj" || exit 9
    HOME="$SB_HOME" CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO_ROOT/payload" \
      BIONIC_CLAUDE_HOME="$SB_HOME/.claude" \
      bash "$SCRIPT" "$proj/$PLAN_REL" "$verb" ) > "$f" 2>&1
  CO_RC=$?
  CO_OUT="$(cat "$f")"
  rm -f "$f"
}

tmp_file_exists() {
  if [ -f "$1/.bionic/tmp/$2-$3.state" ]; then printf 'yes'; else printf 'no'; fi
}

# gate_rc <project> -> hooks/bash-walls.sh's verdict on a `git commit` payload, the marker bound to the plan.
gate_rc() {
  local proj="$1"
  local sid="closeout-suite-1"
  local input
  case "$proj" in "$SANDBOX"/*) : ;; *) echo "gate_rc: refusing outside the sandbox: '$proj'" >&2; echo 9; return 0 ;; esac
  mkdir -p "$proj/.bionic/tmp"
  ( in_fixture "$proj" || exit 1; . "$CO_HERE/lib/bound-marker.sh" || exit 1; bound_marker "$proj" "$sid" "$proj/$PLAN_REL" ) \
    || { echo "gate_rc: could not bind the marker in '$proj'" >&2; echo 9; return 0; }
  input=$(jq -n --arg c "git commit -m x" --arg cwd "$proj" --arg s "$sid" \
            '{session_id: $s, cwd: $cwd, hook_event_name: "PreToolUse", tool_name: "Bash",
              tool_input: {command: $c}, tool_use_id: "toolu_suite"}')
  HOME="$SB_HOME" CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$sid" \
    bash "$HOOK" <<< "$input" >/dev/null 2>&1
  echo $?
}

# run_open_rc <plan> -> 0 open, 1 closed
run_open_rc() {
  ( /bin/bash -c '. "$1" || exit 9; run_open "$2"' _ "$RUN_LIB" "$1" >/dev/null 2>&1 )
  echo $?
}

tmp_entries() {
  find "$1/.bionic/tmp" -mindepth 1 -maxdepth 1 2>/dev/null | wc -l | tr -d ' '
}

# sha_of <file> -> a checksum, or `absent`; cksum, since macOS has no sha1sum.
sha_of() {
  if [ -f "$1" ]; then cksum < "$1" | tr -d ' '; else printf 'absent'; fi
}

# sc_strip <continuation> -> the file without its `## Scorecard` section
sc_strip() { awk '/^## / { s = ($0 == "## Scorecard") } !s' "$1"; }

branch_exists() {
  if fixture_git "$1" rev-parse --verify --quiet "refs/heads/$2" >/dev/null 2>&1; then
    printf 'yes'
  else
    printf 'no'
  fi
}

ROWS_NOWT="| T1 | 4 | build | fixture writer one | implementor | — | 10 | AC-1 | file.txt | active |"

mk_task_pr_fixture() {
  local name="$1" working="$2" p
  p="$(mk_census_fixture_nowt "$name" "$working" "$ROWS_NOWT")"; advance_to "$p" 8
  sed -i.bak 's/^scale: wave$/scale: task/' "$p/$PLAN_REL" && rm -f "$p/$PLAN_REL.bak"
  (
    in_fixture "$p" || exit 1
    git checkout -q -b "$working"
    printf 'late fix\n' >> file.txt
    git commit -q -am "late fix" >/dev/null 2>&1
    git checkout -q main
  )
  plant_facts "$p"
  seal_fixture "$p/$PLAN_REL" "$p/$LOG_REL"
  printf '%s\n' "$p"
}

presence_state() {
  printf 'br=%s tmp=%s cont=%s cur8=%s epicrow=%s' \
    "$(branch_exists "$1" "wt/01-x")" "$(tmp_entries "$1")" \
    "$([ -f "$1/$CONT_REL" ] && echo yes || echo no)" \
    "$(co_step_answer "$1" | grep -qx 'n=8' && echo yes || echo no)" \
    "$(grep -c '^| 01 ' "$1/$EPIC_REL")"
}

# table_rows <file> <shipped|planned> -> the data rows of the `| wave |` table with or without a `shipped` cell
table_rows() {
  awk -v kind="$2" '
    function has_shipped(line,   n, i, c, a) {
      n = split(line, a, "|")
      for (i = 2; i < n; i++) { c = a[i]; gsub(/^[ \t]+|[ \t]+$/, "", c); if (c == "shipped") return 1 }
      return 0
    }
    /^\|[ \t]*wave[ \t]*\|/ && !intable {
      if ((kind == "shipped") == has_shipped($0)) { intable = 1; hdr = 1; next }
    }
    intable && !/^\|/ { intable = 0 }
    intable { if (hdr) { hdr = 0; next } print }
  ' "$1"
}

rows_with_wave() {
  table_rows "$1" "$2" | grep -cE "^\|[[:space:]]*$3[[:space:]]*\|" | tr -d ' '
}

adr_cell() {
  table_rows "$1/$EPIC_REL" shipped | grep -E '^\|[[:space:]]*01[[:space:]]*\|' | awk -F'|' '
    { c = $6; gsub(/^[ \t]+|[ \t]+$/, "", c); print c }'
}

# set_plan_keys <project> <spec-line|-> <adrs-line|-> -> the lines inserted after `walk:`
set_plan_keys() {
  local p="$1/$PLAN_REL" extra="" drop=""
  # a key given replaces the fixture's `adrs: none`
  [ "$2" = "-" ] || { extra="${extra}$2"$'\n'; drop="${drop}spec "; }
  [ "$3" = "-" ] || { extra="${extra}$3"$'\n'; drop="${drop}adrs "; }
  EXTRA="$extra" DROP="$drop" awk '
    BEGIN { n = split(ENVIRON["DROP"], d, " ") }
    NR == 1 { fm = 1 }
    fm && NR > 1 && /^---$/ { fm = 0 }
    { for (i = 1; i <= n; i++) if (fm && index($0, d[i] ":") == 1) next }
    { print } /^walk:/ { printf "%s", ENVIRON["EXTRA"] }' "$p" > "$p.tmp" && mv "$p.tmp" "$p" || return
  seal_fixture "$p" "$1/$LOG_REL"
}

CARRY_REC="record/wave-01-fixture/rev.md"

# carry_plant <project> <line>... -> each `deferred:` line as its run's deferral event
carry_plant() {
  local proj="$1"; shift
  case "$proj" in "$SANDBOX"/*) : ;; *) echo "carry_plant: refusing outside the sandbox: '$proj'" >&2; return 1 ;; esac
  printf '%s\n' "$@" | awk '/^deferred: / { s = substr($0, 11); split(s, w, " "); t = substr(s, index(s, "\"") + 1)
    r = substr(t, index(t, "\"") + 1); t = substr(t, 1, index(t, "\"") - 1); o = "|ref=" w[1] "|severity=" w[2] "|reach=" w[3] "|to=deferred|title=" t
    if (match(r, /stated="[^"]*"/) && !index(r, "|")) o = o "|stated=" substr(r, RSTART + 8, RLENGTH - 9)
    print "run/v1|ev=finding" o "|at=2026-10-04T12:00:00Z" }' >> "$proj/$LOG_REL" || return
  seal_fixture "$proj/$PLAN_REL" "$proj/$LOG_REL"
}

# carry_section <continuation> -> the lines under `## Deferrals`, blanks dropped
carry_section() {
  awk '/^## / { s = ($0 == "## Deferrals"); next } s && NF { print }' "$1"
}

CARRY_W="wave-01-fixture"

CARRY_PREV="wave-00-prev"

LAND_GATE="$SANDBOX/land-gate"; mkdir -p "$LAND_GATE/requests"

LAND_C="$(printf 'c%.0s' $(seq 40))"

HH_GATE="$SANDBOX/hh-gate"; mkdir -p "$HH_GATE/requests"

hh_report() {
  local proj="$1"; shift
  ( in_fixture "$proj" || exit 9
    HOME="$SB_HOME" CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO_ROOT/payload" BIONIC_CLAUDE_HOME="$SB_HOME/.claude" \
      BIONIC_GATE_DIR="$HH_GATE" bash "$BIONIC_HOOKS_DIR/session-poker.sh" landing-report "$@" "$proj/$PLAN_REL" 2>/dev/null )
}

debt_plant() {  # <project> -> the run's debts, as the debt verb's events: three items, five touches, one burned
  local d="$1/.bionic/docs/record/wave-01-fixture"
  case "$1" in "$SANDBOX"/*) : ;; *) echo "debt_plant: refusing outside the sandbox: '$1'" >&2; return 1 ;; esac
  mkdir -p "$d"
  printf 'run/v1|ev=debt|%s|at=2026-10-04T12:00:00Z\n' \
    'concept=tree_count|kind=duplicate|sites=lib/a.sh:1, lib/b.sh:2|raised-by=record/wave-01-fixture/critic-structure.md|touches=4' \
    'concept=log_shim|kind=one-case-abstraction|sites=lib/c.sh:3|raised-by=record/wave-01-fixture/critic-structure.md|touches=1|burned=T3' \
    'concept=pair_x|kind=unpinned-pair|sites=lib/d.sh:9|raised-by=record/wave-01-fixture/critic-adversarial.md|touches=0' >> "$d/run.log" || return
  seal_fixture "$1/$PLAN_REL" "$d/run.log"
}

require_helpers in_fixture fixture_git contains fixture_plan_text fixture_epic_text mk_fixture co_fixture \
                add_unreached_branch add_foreign_unreached_branch run_close run_close_as gate_rc \
                run_open_rc tmp_entries sha_of branch_exists plant_tmp_session tmp_file_exists \
                mk_census_fixture mk_census_branch mk_census_fixture_nowt advance_to \
                mk_task_pr_fixture presence_state table_rows rows_with_wave adr_cell set_plan_keys carry_plant carry_section hh_report debt_plant
