# tests/lib/close-out-fixture.sh — THE CLOSE-OUT FIXTURE: a git project the close-out tail runs on, and its guards
#     . "$(dirname "$0")/lib/close-out-fixture.sh"
# The caller sets, before it calls a builder: SANDBOX (every fixture path is inside it), PLAN_REL, LOG_REL, REPO_ROOT, and for run_close_as SCRIPT and SB_HOME.

declare -F seal_fixture >/dev/null 2>&1 || { [ -r "${BASH_SOURCE[0]%/*}/seal-fixture.sh" ] && . "${BASH_SOURCE[0]%/*}/seal-fixture.sh"; } \
  || { echo "close-out-fixture.sh: cannot load ${BASH_SOURCE[0]%/*}/seal-fixture.sh" >&2; return 1; }
declare -F run_log >/dev/null 2>&1 || { [ -r "${BASH_SOURCE[0]%/*}/run-log.sh" ] && . "${BASH_SOURCE[0]%/*}/run-log.sh"; } \
  || { echo "close-out-fixture.sh: cannot load ${BASH_SOURCE[0]%/*}/run-log.sh" >&2; return 1; }
co_log() { run_log "$1/$PLAN_REL" || printf '%s\n' "$1/$LOG_REL"; }  # <project> -> its run's log; a plan archived away, the address
declare -F maker_stop >/dev/null 2>&1 || { [ -r "${BASH_SOURCE[0]%/*}/maker-stop.sh" ] && . "${BASH_SOURCE[0]%/*}/maker-stop.sh"; } \
  || { echo "close-out-fixture.sh: cannot load ${BASH_SOURCE[0]%/*}/maker-stop.sh" >&2; return 1; }
# A WORLD_ROOT for the load alone: with none, worlds.sh would load world.sh, whose exports change a suite's environment.
declare -F world_get >/dev/null 2>&1 || WORLD_ROOT="${WORLD_ROOT:-unused}" . "${BASH_SOURCE[0]%/*}/worlds.sh" \
  || { echo "close-out-fixture.sh: cannot load ${BASH_SOURCE[0]%/*}/worlds.sh" >&2; return 1; }

# in_fixture <dir> — the only way a subshell below enters a fixture: `cd ""` is a no-op in bash, so an empty fixture path would
# leave the subshell in the suite's own checkout. The guard: non-empty, a real directory, inside the sandbox.
in_fixture() {
  local d="${1:-}"
  if [ -z "$d" ]; then
    echo "${0##*/}: refusing a fixture command with an EMPTY path" >&2
    return 1
  fi
  case "$d" in
    "$SANDBOX"/*) : ;;
    *) echo "${0##*/}: refusing a fixture command outside the sandbox: $d" >&2; return 1 ;;
  esac
  [ -d "$d" ] || { echo "${0##*/}: no fixture directory at $d" >&2; return 1; }
  cd "$d" || return 1
}

# fixture_own — 0 when the directory a subshell entered by in_fixture stands in is the top of a repository of its own: a failed
# `git init` leaves it inside whatever repository holds the sandbox, and the maker that called it stops the suite.
fixture_own() {
  [ "$(git rev-parse --show-toplevel 2>/dev/null)" = "$(pwd -P)" ] && return 0
  maker_stop "${FUNCNAME[1]:-fixture_own}" "no repository of its own at $(pwd -P)"
}

# fixture_git <dir> <git args...> — `git -C` with the same guard.
fixture_git() {
  local d="${1:-}"
  shift
  case "$d" in
    "$SANDBOX"/*) : ;;
    *) echo "${0##*/}: refusing git outside the sandbox: '$d'" >&2; return 1 ;;
  esac
  git -C "$d" "$@"
}

# fixture_plan_header <archive-root> [<line>] -> the header of a close-out plan, <line> among its keys
fixture_plan_header() {
  printf '%s\n' --- 'governing-skill: canonical-sdlc' 'canonical_sdlc_version: 14' 'intent: bugfix' 'rigor: single' 'scale: wave' \
    'deploy_target: n/a' 'has_ui: false' 'multi_agent: false' 'walk: exempt' ${2:+"$2"} "archive-root: $1" ---
}

# fixture_plan_text <archive-root> <current> -> a plan the evidence gate reads clean at current: 9.
# No builder here plants `current: 8` or a Step 9 line: the first is the `current` verb's to write and the second is close-out's.
fixture_plan_text() {
  local aroot="$1" current="$2"
  cat <<PLAN_HEAD
$(fixture_plan_header "$aroot" 'adrs: none')

# fixture wave · close-out suite

## SDLC State

integration-branch: main
working-branch: wave/01-fixture
base: main @ fixture
intent: bugfix
rigor: single
scale: wave
current: ${current}
approved-by: fixture 2026-09-14T00:00Z "approved"

- Step 7: CLOSED — n/a: no ADR owed by a fixture
- Step 8: (pending)

## Tasks

Each row's \`worktree\` cell becomes a tree fact naming its branch, which close-out's census reads.
Neither row's tree exists until a later helper creates the branch, and that is fine:
the census lists only a registered row whose branch this repository actually holds.

| id | step | kind | task | agent | deps | size | serves | Files | status | worktree |
|---|---|---|---|---|---|---|---|---|---|---|
| T1 | 4 | build | fixture writer one | implementor | — | 10 | AC-1 | file.txt | landed | 01-x |
| T2 | 4 | build | fixture writer two | implementor | — | 10 | AC-1 | file.txt | landed | 01-y |

## Verification Matrix

stack-health: n/a: no long-running serve

| AC | tier | status | evidence | auditor |
|---|---|---|---|---|
| AC-1 | T1 | discharged | see AC-1 | CONFIRMED |

AC-1:
  fails-when: the planted defect this eval must go red on
  evidence: record/generic-evidence.md
  tier-run: bash tests/close-out-1.test.sh
  readback: the two lifecycle blocks the script wrote

## Handoff

- resume point: Step 8 open; the tail has not run.
- open blockers: none.
PLAN_HEAD
}

# fixture_epic_text -> an epic page at 15 that is itself open, carrying a shipped wave table with one existing row: an open
# epic keeps `archive_run` from moving its wave's plan, spec and ADRs; the run's working records and its charter still move.
fixture_epic_text() {
  cat <<'EPIC'
---
canonical_sdlc_version: 15
---

# epic-fx

## Waves — shipped

| wave | version | plan | spec / requirements | ADRs | shipped |
|---|---|---|---|---|---|
| 00 | 0.0.1 | `wave-00-seed.plan.md` | — | — | 2026-01-01 |

## Notes

Nothing here.
EPIC
}

# mk_fixture <name> -> an initialised project at $SANDBOX/<name>, echoed: a git repo whose `wave/01-fixture` is merged into `main`, a
# `wt/01-x` branch, `.bionic/tmp/` with three files, the plan at Step 7, an open epic plan and the matrix's evidence file.
mk_fixture() {
  # One assignment per `local`: every word on the line is expanded before the builtin assigns any.
  local name="$1"
  local p="$SANDBOX/$name"
  local aroot="$SANDBOX/$name-archive"
  mkdir -p "$p/.bionic/docs/plans/epic-fx" \
           "$p/.bionic/docs/record/wave-01-fixture" \
           "$p/.bionic/tmp" \
           "$aroot"
  printf 'poker-interval: 20\narchive-root: %s\n' "$aroot" > "$p/.bionic/config.yaml"
  printf 'generic fixture proof — this suite tests the tail, not the artifact.\n' \
    > "$p/.bionic/docs/record/generic-evidence.md"
  : > "$p/.bionic/tmp/engaged-fixture.state"
  : > "$p/.bionic/tmp/roster-fixture.state"
  : > "$p/.bionic/tmp/scratch.txt"

  fixture_epic_text > "$p/.bionic/docs/plans/epic-fx/epic.plan.md"
  fixture_plan_text "$aroot" 7 > "$p/.bionic/docs/plans/epic-fx/wave-01-fixture.plan.md"
  touch "$p/.bionic/docs/plans/epic-fx/wave-01-fixture.plan.md"

  (
    in_fixture "$p" || exit 1
    git init -q . >/dev/null 2>&1
    fixture_own || exit 1
    git symbolic-ref HEAD refs/heads/main
    printf '.bionic/\n' > .gitignore
    printf 'seed\n' > file.txt
    git add -A >/dev/null 2>&1
    git commit -q -m "seed" >/dev/null 2>&1
    git checkout -q -b wave/01-fixture
    printf 'work\n' >> file.txt
    git commit -q -am "wave work" >/dev/null 2>&1
    git branch wt/01-x
    git checkout -q main
    git merge -q --no-ff -m "merge wave" wave/01-fixture >/dev/null 2>&1
  ) || maker_stop mk_fixture "the fixture at $p was not made"
  co_page15 "$p"
  seal_fixture "$p/$PLAN_REL" "$p/$LOG_REL"
  plant_facts "$p"
  seal_fixture "$p/$PLAN_REL" "$p/$LOG_REL"
  printf '%s\n' "$p"
}

# co_fixture <name> -> $SANDBOX/<name>, echoed: mk_fixture's project, its archive and wave tree beside it, copied from the
# one build a run makes of it.
co_fixture() {
  local CO_AS="$SANDBOX/$1" w
  w="$(WORLD_ROOT="$SANDBOX" world_get co-fixture co_world)" || maker_stop co_fixture "no close-out world for $1"
  [ ! -d "$w/fx" ] || co_world_relocate "$w" "$w" || maker_stop co_fixture "the world built for $1 was not moved"
  rm -rf "$w" "$w.log"
  printf '%s\n' "$CO_AS"
}

co_world() { SANDBOX="$1"; mk_fixture fx >/dev/null; }  # <dir> -> <dir>/fx, fx-archive, fx-wave

# co_world_relocate <world> <dir> -> the world's project at $CO_AS and <dir> made; the run's log keeps its name in the
# home, which is its record's place in the project.
co_world_relocate() { co_clone "$1/fx" "$CO_AS" && mkdir -p "$2"; }

# co_clone <project> <new project> -> a writable copy of a project, its wave tree and its archive beside it, at the new
# name, as it stands, a close's writes included: a section that reads on from a close another section ran copies its
# project rather than running that close again.
co_clone() {
  world_relocate "$1" "$2" || return
  if [ -d "$1-archive" ]; then world_relocate "$1-archive" "$2-archive"; else mkdir "$2-archive"; fi || return
  [ -d "$1-wave" ] || return 0
  world_relocate "$1-wave" "$2-wave" && git -C "$2" worktree repair "$2-wave" >/dev/null 2>&1
}

# Every builder writes the run a version-15 plan holds: the page made the version-15 one by co_page15 <project>, and the run's log
# beside it holding what its parts said, each in the shape its writer appends.
co_page15() {
  local plan="$1/$PLAN_REL" log="$(co_log "$1")"
  mkdir -p "${log%/*}" || return 1
  awk -v lf="$log" '
    function ev(s) { printf "run/v1|ev=%s|at=2026-10-04T00:%02d:00Z\n", s, ++t > lf }
    function cells(l, c,   n, i) { n = split(l, c, "|"); for (i = 2; i < n; i++) gsub(/^[ \t]+|[ \t]+$/, "", c[i]); return n }
    FNR == 1 { pass++; sec = "" }
    /^## / { sec = substr($0, 4) }
    pass == 1 && sec == "SDLC State" { if ($0 ~ /^(integration|working)-branch: /) hk = hk $0 "\n"; if ($1 == "current:") cur = $2
      if ($1 == "approved-by:") { by = $2; said = $0; sub(/^[^"]*"/, "", said); sub(/"$/, "", said) } }
    pass == 1 && sec == "Verification Matrix" { if (/^\| AC-/) { cells($0, c); ac[++na] = c[2]; tr[c[2]] = c[3]; st[c[2]] = c[4]; au[c[2]] = c[6] }
      else if (/^[A-Z]+-[0-9.]+:$/) b = substr($0, 1, length($0) - 1); else if (b != "" && match($0, /^  [a-z-]+: /)) k[b, $1] = substr($0, RLENGTH + 1) }
    pass == 1 { next }
    FNR == 1 { for (i = 1; i <= cur; i++) ev("step|n=" i); if (by != "") ev("approval|key=step3|by=" by "|said=" said) }
    FNR == 1 || hd { if ($0 == "---" && hd) printf "%s", hk; hd = ($0 != "---" || FNR == 1); sub(/^canonical_sdlc_version: 14$/, "canonical_sdlc_version: 15"); print; next }
    /^## / && sec == "Verification Matrix" { print "## Test design\n\n| Requirement | Approach | Criterion | Test type | Test | Fails when |\n|---|---|---|---|---|---|"
      for (i = 1; i <= na; i++) { a = ac[i]; e = k[a, "tier-run:"]; printf "| — | fixture | %s | %s | %s | %s |\n", a, tr[a], (e == "" ? "—" : "`" e "`"), k[a, "fails-when:"]
        if (st[a] == "discharged") ev("proof|ac=" a "|evidence=" k[a, "evidence:"] "|auditor=" au[a]) }
      print ""; next }
    sec == "SDLC State" || sec == "Verification Matrix" || sec == "Handoff" { next }
    sec == "Tasks" && /^\|/ { n = cells($0, c); if (!nh) { for (i = 2; i < n; i++) col[c[i]] = i; nh = 1; print "| id | step | kind | task | deps | size | serves | Files | artifact |"; next }
      if (c[2] ~ /^-+$/) { print "|---|---|---|---|---|---|---|---|---|"; next }
      printf "| %s | %s | %s | %s | %s | %s | %s | %s | — |\n", c[col["id"]], c[col["step"]], c[col["kind"]], c[col["task"]], c[col["deps"]], c[col["size"]], c[col["serves"]], c[col["Files"]]
      w = ("worktree" in col) ? c[col["worktree"]] : "—"; s = c[col["status"]]; if (s != "pending") ev("dispatch|row=" c[col["id"]] "|name=" c[col["agent"]])
      if (w != "—" && w != "") ev("tree|row=" c[col["id"]] "|path=" w "|branch=wt/" w); if (s == "landed") ev("published|row=" c[col["id"]]); next }
    { print }' "$plan" "$plan" > "$plan.15" && mv "$plan.15" "$plan"
}

# plant_facts <project> -> what the run owes, held at the working branch's head as a run that reached Step 7 has it: the working
# branch in a linked worktree beside the project (`<project>-wave`), and the floor and every reading lib/proof.sh `facts_owed` deals
# the plan's rigor and scale, each `result=pass`, written through `proof_line`.
plant_facts() {
  local p="$1" plan="$1/$PLAN_REL" wb h
  case "$p" in "$SANDBOX"/*) : ;; *) echo "plant_facts: refusing outside the sandbox: '$p'" >&2; return 1 ;; esac
  wb="$(sed -n 's/^working-branch: //p' "$plan" | head -1)"
  h="$(fixture_git "$p" rev-parse --verify -q "refs/heads/${wb}^{commit}" 2>/dev/null)" || return 0
  # A real base: the judge deals no reading on a plan with no base-sha naming a commit.
  /usr/bin/grep -q '^base-sha:' "$plan" || {
    awk -v b="base-sha: $(fixture_git "$p" rev-list --max-parents=0 "$wb" | head -1)" 'NR == 1 && $0 == "---" { h = 1; print; next }
      h && $0 == "---" { if (!d) print b; d = 1; h = 0 } { print } h && !d && /^working-branch: / { print b; d = 1 }' \
      "$plan" > "$plan.b" && mv "$plan.b" "$plan" && seal_fixture "$plan" "$p/$LOG_REL"; }
  fixture_git "$p" worktree list --porcelain 2>/dev/null | grep -qxF "branch refs/heads/$wb" \
    || fixture_git "$p" worktree add -q "$p-wave" "$wb" >/dev/null 2>&1
  bash -c '. "$1/run.sh" && . "$1/proof.sh" || exit 1
    facts_owed "$(plan_frontmatter_get "$2" rigor)" "$(plan_frontmatter_get "$2" scale)" \
      | while IFS="	" read -r k q role scope; do
          case "$k" in
            regression)  l="$(proof_line regression "$3" 2026-10-04T12:00:00Z record/wave-01-fixture/floor.log)" ;;
            review) l="$(proof_line review "$3" 2026-10-04T12:00:00Z "record/wave-01-fixture/$q-$scope.md" "$q" w-read pass "$scope")" ;;
            *) continue ;;
          esac
          f="${l#proved: }"; LOG_AT=2026-10-04T12:00:00Z proof_event "$2" ${f/ at=2026-10-04T12:00:00Z/}
        done' _ "$REPO_ROOT/payload/scripts/lib" "$plan" "$h"
}

# advance_to <project> <N> -> the run stood at step N: one step event appended to its log, as the `current` verb
advance_to() {
  case "$1" in "$SANDBOX"/*) : ;; *) echo "advance_to: refusing outside the sandbox: '$1'" >&2; return 1 ;; esac
  printf 'run/v1|ev=step|n=%s|at=%s\n' "$2" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$(co_log "$1")" || return
  seal_fixture "$1/$PLAN_REL" "$1/$LOG_REL"
}

# run_close_as <sid> <project> <verb> -> like run_close, but pins CLAUDE_CODE_SESSION_ID to <sid> for the call.
run_close_as() {
  local sid="$1" proj="$2" verb="$3" f="$SANDBOX/co-out"
  ( in_fixture "$proj" || exit 9
    HOME="$SB_HOME" CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO_ROOT/payload" \
      BIONIC_CLAUDE_HOME="$SB_HOME/.claude" \
      CLAUDE_CODE_SESSION_ID="$sid" \
      bash "$SCRIPT" "$proj/$PLAN_REL" "$verb" ) > "$f" 2>&1
  CO_RC=$?
  CO_OUT="$(cat "$f")"
  rm -f "$f"
}

# plant_tmp_session <project> <sid> -> the five session-keyed classes, one file per class, under <project>/.bionic/tmp.
plant_tmp_session() {
  local p="$1" sid="$2" c
  for c in engaged roster patrol preflight sweeper; do
    printf '%s state for %s\n' "$c" "$sid" > "$p/.bionic/tmp/$c-$sid.state"
  done
}
