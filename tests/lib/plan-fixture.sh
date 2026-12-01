# tests/lib/plan-fixture.sh — THE ONE PLAN A FIXTURE WRITES, AT EITHER SCALE, AT VERSION 15
# The scales differ in their artifacts and never in the ledger: a wave plan cites a requirements file and a spec, a task plan carries
# its design in the plan.
# plan_fixture [--current <step>] <path> <task|wave> [<row>...] -> writes the plan at <path> (directories made), prints <path>. Each
# <row> is one whole `## Tasks` data row in the header's column order, its agent, worktree and status cells read as the events they
# stand for. `--current` is the run's step, 1 to 9 (default 4). At wave scale under a `<docs root>/plans/` directory, the two artifacts
# its Step-1 and Step-2 lines cite are written under `<docs root>/specs/`.
# The page is the version-15 one: no state, ledger or matrix section, each row in its nine authored cells, the criterion's
# fails-when in an `## Eval design`, and the run's log (`plan_fixture_log`) holding what the agent, worktree and status cells say.
# Each builder seals the plan and the log (tests/lib/seal-fixture.sh); a test that writes more by hand calls `seal_fixture` itself.
plan_fixture_head() { [ -z "${1:-}" ] || echo; printf '## Tasks\n\n| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n'; }

plan_fixture() {
  local cur=4 path scale docs rel stem epic
  if [ "${1:-}" = "--current" ]; then cur="${2:-}"; shift 2; fi
  path="${1:?plan_fixture: a path}"; scale="${2:?plan_fixture: a scale}"; shift 2
  case "$scale" in task|wave) : ;; *) echo "plan_fixture: scale '$scale' is not task or wave" >&2; return 2 ;; esac
  case "$cur:$path" in [1-9]:*/plans/*) : ;;
    *) echo "plan_fixture: a page at 15 takes a step number and a plan under plans/" >&2; return 2 ;; esac
  mkdir -p "$(dirname "$path")" || return 1
  stem="$(basename "$path" .plan.md)"
  epic="$(basename "$(dirname "$path")")"
  rel="plans/$epic/$stem.plan.md"
  if [ "$scale" = wave ]; then
    case "$path" in
      */plans/*/*)
        docs="${path%/plans/*}"
        mkdir -p "$docs/specs/$epic"
        printf '# requirements\n' > "$docs/specs/$epic/$stem.requirements.md"
        printf '# spec\n' > "$docs/specs/$epic/$stem.spec.md" ;;
    esac
  fi
  {
    printf -- '---\ngoverning-skill: canonical-sdlc\nsdlc-step: 3\nepic: %s\nwave: %s\n' "$epic" "$stem"
    printf 'canonical_sdlc_version: 15\nintent: bugfix\nrigor: single\nfix-forecast: 3\nscale: %s\n' "$scale"
    printf 'cleanup_on_finish: true\nuse_worktree: true\nsurface_type: none\nlanguage: none\n'
    printf 'has_ui: false\nmulti_agent: false\ndeploy_target: none\nmodel_plan: orchestrator=fable-5-high\n'
    printf 'working-branch: wave/01-fixture\nbase-sha: abc1234\n'
    printf 'walk: exempt\nparallel-budget: writers=8 suites=4 worktrees=32 test_jobs=8 source=user\n---\n\n'
    printf '# fixture plan\n\n## Goal\n\nOne plan a fixture writes, at either scale, in the one ledger shape.\n\n'
    if [ "$scale" = task ]; then
      printf '## Requirements\n\n### REQ-1 — the fixture\n\n- AC-1.1 the fixture holds.\n\n'
      printf '## Design\n\nThe fixture design paragraph: a task-scale run writes its design here, not in a spec.\n\n'
    fi
    plan_fixture_head
    _plan_fixture_rows "$(plan_fixture_log "$path")" "$cur" "$@" || return 1
    printf '\n## Test design\n\n| Requirement | Approach | Criterion | Test type | Test | Fails when |\n|---|---|---|---|---|---|\n'
    printf '| REQ-1 | fixture | AC-1.1 | hermetic | `tests/a.test.sh` | the fixture is wrong |\n'
  } > "$path" || return 1
  seal_fixture "$path" "$(plan_fixture_log "$path")"
  printf '%s' "$path"
}

# plan_fixture_log <plan> -> the path of the run's log beside a plan under <docs>/plans/[<epic>/], as lib/reader.sh
plan_fixture_log() {
  local d="${1%/*}" n="${1##*/}"; case "${d%/*}" in */plans) d="${d%/*}" ;; esac
  printf '%s/record/%s/run.log' "${d%/plans}" "${n%.plan.md}"
}

# _plan_fixture_rows <log> <step> [<row>...] -> each row printed in the nine cells a version-15 row holds; the log is written whole
# with what the other cells said: a step event for each step to <step>, the plan's approval, then per row its dispatch, tree and landing.
_plan_fixture_rows() {
  local log="$1" n="$2"; shift 2
  mkdir -p "${log%/*}" || return 1
  printf '%s\n' "$@" | awk -F'|' -v lf="$log" -v n="$n" '
    function none(s) { gsub(/—|-/, "", s); return s == "" }
    function ev(s) { printf "run/v1|ev=%s|at=2026-10-04T00:%02d:00Z\n", s, ++t > lf }
    BEGIN { for (i = 1; i <= n; i++) ev("step|n=" i (i == 9 ? "|delivered=no" : "")); ev("approval|key=step3|by=fixture|said=approved") }
    NF > 13 { for (i = 2; i < NF; i++) { c[i - 1] = $i; gsub(/^[ \t]+|[ \t]+$/, "", c[i - 1]) }
      printf "| %s | %s | %s | %s | %s | %s | %s | %s | — |\n", c[1], c[2], c[3], c[4], c[6], c[8], c[9], c[10]
      if (!none(c[5]) && c[13] != "pending") ev("dispatch|row=" c[1] "|name=" c[5])
      if (!none(c[11])) ev("tree|row=" c[1] "|path=" c[11])
      if (c[13] == "landed") ev("published|row=" c[1]) }'
}

# plan_fixture_themes <plan> [<status>...] -> the plan reads two themes from the sibling `<docs root>/specs/<epic>/<slug>.requirements.md`
# (`## The card reads true` over the first requirement, `## The gate admits the work` over the second); the log gains a passing proof of
# each criterion whose next <status> is discharged and a waiver of each waived.
plan_fixture_themes() {
  local plan="$1" d="${1%/*}" q a i=0 r1="AC-168 AC-169" r2=AC-170 log; shift
  q="${d%/*/*}/specs/${d##*/}/$(basename "$plan" .plan.md).requirements.md"; mkdir -p "${q%/*}" || return 1
  { printf -- '---\nscale: wave\n---\n# requirements\n\n## The card reads true\n\nThe card says what was authored.\n\n### REQ-1 — goals\n\n'
    printf -- '- %s read. Fails when: not.\n' $r1
    printf '\n## The gate admits the work\n\nThe gate honours the word.\n\n### REQ-2 — the word\n\n- %s honoured. Fails when: not.\n' "$r2"; } > "$q"
  { awk '/^## / { s = ($0 ~ /^## Test design/) } !s' "$plan"
    printf '## Test design\n\n| Requirement | Approach | Criterion | Test type | Test | Fails when |\n|---|---|---|---|---|---|\n'
    for a in $r1; do printf '| REQ-1 | x | %s | hermetic | `tests/a.test.sh` | %s is wrong |\n' "$a" "$a"; done
    printf '| REQ-2 | x | %s | hermetic | `tests/a.test.sh` | %s is wrong |\n' "$r2" "$r2"; } > "$plan.pft" && mv -f "$plan.pft" "$plan"
  log="$(plan_fixture_log "$plan")"; mkdir -p "${log%/*}"
  for a in $r1 $r2; do i=$((i + 1))
    case "${!i:-pending}" in
      discharged) printf 'run/v1|ev=proof|kind=eval|ac=%s|head=%040d|rc=0|at=2026-10-06T10:00:00Z\n' "$a" 1 >> "$log" ;;
      waived) printf 'run/v1|ev=waiver|ac=%s|head=%040d|by=fixture|said=waive it|at=2026-10-06T10:00:00Z\n' "$a" 1 >> "$log" ;;
    esac; done
  seal_fixture "$plan" "$log"
}

# sp_at15 <plan> -> the page a fixture wrote at 14, rewritten as a run at 15 holds it, with the run's log written whole beside it:
# the state section, dispatch ledger and matrix go, and the log holds a step event for each step to current:, the approval, then per
# row its dispatch, tree and landing.
sp_at15() {
  local p="$1" d n
  d="${p%/*}"; case "$d" in */plans/*) d="${d%/plans/*}" ;; *) d="${d%/plans}" ;; esac
  n="$(basename "$p" .plan.md)"; mkdir -p "$d/record/$n" || return 1
  awk -v lf="$d/record/$n/run.log" '
    function none(s) { gsub(/—|-/, "", s); return s == "" }
    function ev(s) { printf "run/v1|ev=%s|at=2026-10-04T00:%02d:00Z\n", s, ++t > lf }
    function cell(r, k) { return (k in col) ? r[col[k]] : "—" }
    NR == FNR { if (/^current: /) cur = $2; if (/^approved-by: /) ok = 1
      if (/^  base-sha: /) base = $2; if (/^  branch: /) br = $2; if (/^working-branch: /) br = $2
      if (/^integration-branch: /) ib = $2; next }
    FNR == 1 && /^---$/ { fm = 1; print; next }
    fm && /^canonical_sdlc_version:/ { next }
    fm && /^---$/ { fm = 0; print "canonical_sdlc_version: 15"; if (br != "") print "working-branch: " br
      if (base != "") print "base-sha: " base; if (ib != "") print "integration-branch: " ib; print
      for (i = 1; i <= cur; i++) ev("step|n=" i); if (ok) ev("approval|key=step3|by=fixture|said=approved"); next }
    /^## / { skip = ($0 ~ /^## (SDLC State|Dispatch ledger|Verification Matrix)/); tab = ($0 ~ /^## Tasks/); hd = 0
      if ($0 ~ /^## Verification Matrix/) eval = 1 }
    skip { next }
    tab && /^\| *id *\|/ { m = split($0, h, "|"); for (i = 2; i < m; i++) { k = tolower(h[i]); gsub(/^ +| +$/, "", k); col[k] = i }
      print "| id | step | kind | task | deps | size | serves | Files | artifact |"; print "|---|---|---|---|---|---|---|---|---|"; hd = 1; next }
    tab && hd && /^\|---/ { next }
    tab && hd && /^\|/ { l = $0; gsub(/\\\|/, "\001", l); split(l, r, "|"); for (i in r) { gsub(/^[ \t]+|[ \t]+$/, "", r[i]); gsub(/\001/, "\\|", r[i]) }
      printf "| %s | %s | %s | %s | %s | %s | %s | %s | %s |\n", cell(r, "id"), cell(r, "step"), cell(r, "kind"), cell(r, "task"), cell(r, "deps"), cell(r, "size"), cell(r, "serves"), cell(r, "files"), cell(r, "artifact")
      if (!none(cell(r, "agent")) && cell(r, "status") != "pending") ev("dispatch|row=" cell(r, "id") "|name=" cell(r, "agent"))
      if (!none(cell(r, "worktree"))) ev("tree|row=" cell(r, "id") "|path=.worktrees/" cell(r, "worktree"))
      if (cell(r, "status") == "landed") ev("published|row=" cell(r, "id")); next }
    { print }
    END { if (eval) { print "\n## Test design\n\n| Requirement | Approach | Criterion | Test type | Test | Fails when |\n|---|---|---|---|---|---|"
      print "| REQ-1 | fixture | AC-1.1 | hermetic | `tests/a.test.sh` | the fixture is wrong |" } }' "$p" "$p" > "$p.15" && mv "$p.15" "$p" || return
  seal_fixture "$p" "$d/record/$n/run.log"
}

declare -F seal_fixture >/dev/null 2>&1 || . "${BASH_SOURCE[0]%/*}/seal-fixture.sh"
