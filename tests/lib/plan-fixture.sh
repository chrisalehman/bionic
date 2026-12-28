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
# The parts of a decision's put, two options with the first recommended, the recommendation its first two words so a
# test naming its own takes the rest (`"${PUT_PARTS[@]:2}"`), the options last, so a test may add one; PUT_AGAIN, a round after the first, says what changed.
PUT_PARTS=(--recommends 1 --principle 'one rule decides it' --facts none --costly 'one command' --why 'it holds'
  --measure 'Work' --measure 'Main risk' --option 'the first way' --answer 'a day' --answer 'none'
  --option 'the second way' --answer 'two days' --answer 'some')
PUT_AGAIN=("${PUT_PARTS[@]}" --changed 'a fact moved')
# plan_fixture_criteria -> the fixture's `## Test design`, one criterion with its tier and its Fails when, a blank line first.
plan_fixture_criteria() {
  printf '\n## Test design\n\n| Requirement | Approach | Criterion | Test type | Test | Fails when |\n|---|---|---|---|---|---|\n'
  printf '| REQ-1 | fixture | AC-1.1 | hermetic | `tests/a.test.sh` | the fixture is wrong |\n'
}

# The line a writing task's section carries: the search made for code that already does its job, and what it found.
PLAN_FIXTURE_REUSE="reuse: searched 'fixture' in tests/lib · none fits: a fixture task names no code"

# plan_fixture_reuse <plan> [<id>...] -> each build, test and correction row of the plan's `## Tasks` (each <id>'s, when
# any is given) holds that line in its section: at the end of the section under the row's heading where one stands, the
# first being the one read, else in a section put before `## Tasks`, so a row appended to the end of a plan still lands
# in its table. It goes last in a section because a section's first line says what was decided. A section that holds a
# reuse line is left as it is. Both builders call it; a test that writes its own plan, or a row after a builder, calls
# it before the plan is kept or approved.
plan_fixture_reuse() {
  local p="$1" out; shift
  out="$(PFR_LINE="$PLAN_FIXTURE_REUSE" awk -v only=" $* " '
    function note() { if (sec != "" && NF) last[sec] = NR }
    { L[NR] = $0 }
    /^```/ { fence = !fence; note(); next }
    fence { note(); next }
    /^#+[ \t]/ { h = $0; sub(/^#+[ \t]+/, "", h); sub(/[ \t].*$/, "", h); sub(/[:.,]+$/, "", h)
      table = ($0 ~ /^## [Tt]asks[ \t]*$/); if (table && !at) at = NR; sec = ""; if (!(h in last)) { sec = h; last[h] = NR }; next }
    { note() }
    sec != "" && /^reuse:/ { held[sec] = 1; if (/<site>/) L[NR] = ENVIRON["PFR_LINE"] }
    table && /^\|/ { n = split($0, c, "|"); for (i = 2; i < n; i++) gsub(/^[ \t]+|[ \t]+$/, "", c[i])
      if (c[2] == "id") { for (i = 2; i < n; i++) if (c[i] == "kind") k = i; next }
      if (k && c[k] ~ /^(build|test|correction)$/ && (only == "  " || index(only, " " c[2] " "))) row[++m] = c[2] }
    END { for (i = 1; i <= m; i++) if (!(row[i] in held)) { if (row[i] in last) add[last[row[i]]] = 1; else new[++a] = row[i] }
      for (i = 1; i <= NR; i++) {
        if (i == at) for (j = 1; j <= a; j++) printf "## %s — task %s\n\n%s\n\n", new[j], new[j], ENVIRON["PFR_LINE"]
        print L[i]; if (i in add) printf "\n%s\n", ENVIRON["PFR_LINE"] } }' "$p")" \
    && printf '%s\n' "$out" > "$p"
}

# plan_fixture_add <plan> -> the sections on stdin put in the plan, each row they name holding the reuse line where it
# owes one. The text under a `## <id>` whose heading already stands goes under that heading, since only the first
# heading of an id is read; every other section is appended.
plan_fixture_add() {
  local p="$1" add out ids
  add="$(cat)"
  out="$(PFA="$add" awk '
    function idof(h) { sub(/^## +/, "", h); sub(/[ \t].*$/, "", h); sub(/[:.,]+$/, "", h); return h }
    { L[NR] = $0 }
    /^```/ { fence = !fence; next }
    !fence && /^## / { h = idof($0); if (!(h in head)) head[h] = NR }
    END { n = split(ENVIRON["PFA"], a, "\n")
      for (i = 1; i <= n; i++) { if (a[i] ~ /^## /) { h = idof(a[i]); into = (h in head) ? head[h] : 0; if (!into) tail = tail "\n" a[i] "\n"; continue }
        if (into) { if (a[i] != "") under[into] = under[into] "\n" a[i] } else if (tail != "") tail = tail a[i] "\n" }
      for (i = 1; i <= NR; i++) { print L[i]; if (i in under) print under[i] }
      printf "%s", tail }' "$p")" && printf '%s\n' "$out" > "$p" || return 1
  ids="$(printf '%s\n' "$add" | awk '/^## / { sub(/^## +/, ""); sub(/[ \t].*$/, ""); sub(/[:.,]+$/, ""); print }')"
  [ -z "$ids" ] || plan_fixture_reuse "$p" $ids
}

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
    printf 'walk: exempt\narchitecture: exempt\narchitecture-reason: small\nparallel-budget: writers=8 suites=4 worktrees=32 test_jobs=8 source=user\n---\n\n'
    printf '# fixture plan\n\n## Goal\n\nOne plan a fixture writes, at either scale, in the one ledger shape.\n\n'
    if [ "$scale" = task ]; then
      printf '## Requirements\n\n### REQ-1 — the fixture\n\n- AC-1.1 the fixture holds.\n\n'
      printf '## Design\n\nThe fixture design paragraph: a task-scale run writes its design here, not in a spec.\n\n'
    fi
    plan_fixture_head
    _plan_fixture_rows "$(plan_fixture_log "$path")" "$cur" "$@" || return 1
    plan_fixture_criteria
  } > "$path" || return 1
  plan_fixture_reuse "$path" || return 1
  seal_fixture "$path" "$(plan_fixture_log "$path")"
  printf '%s' "$path"
}

# plan_fixture_requirements <file>, plan_fixture_spec <file> -> a requirements file, a spec, at <file> (directories made), each holding
# what its step's checks read, so the put and the approve of that step take it: one requirement with its provenance, issues line and
# criterion; one tagged decision and a Test design row naming a section it adds.
plan_fixture_requirements() {
  mkdir -p "${1%/*}" && printf '%s\n' '# requirements' '' '## Goal' '' 'A goal.' '' '## Not Doing' '' '- Nothing.' '' \
    '## Requirements and acceptance criteria' '' '### REQ-1 — one' '' 'It holds.' '' 'provenance: user 2026-10-13 "do it"' 'issues: 7' \
    '- AC-1.1 the criterion. Fails when: it does not hold.' > "$1"
}
plan_fixture_spec() {
  mkdir -p "${1%/*}" && printf '%s\n' '# spec' '' '## Goal' '' 'A design.' '' '## Design' '' 'One design.' '' '### Component boundaries' '' \
    '- **D1 — one** (D1; REQ-1) It holds.' '' '## Test design' '' '| Requirement | Approach | Criterion | Test type | Test | Fails when |' \
    '|---|---|---|---|---|---|' '| REQ-1 | pin | AC-1.1 | static | `tests/a.test.sh` new § PIN | the pin is gone |' > "$1"
}

# plan_fixture_twice <continuation> -> a predecessor's continuation (directories made) carrying deferral r/n.md#q-1 from=wz,
# a run before it, so the deferral is carried a second time.
plan_fixture_twice() {
  mkdir -p "${1%/*}" && printf '## Deferrals\n\ndeferred: r/n.md#q-1 2 reach "t" stated="-" from=wz\n' > "$1"
}

# plan_fixture_log <plan> -> the path of the run's log beside a plan under <docs>/plans/[<epic>/]: run_log's answer
plan_fixture_log() { run_log "$1"; }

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

# sp_at15 <plan> -> the page a fixture wrote at 14, rewritten as a run at 15 holds it, with the run's log written whole beside it:
# the state section, dispatch ledger and matrix go, and the log holds a step event for each step to current:, the approval, then per
# row its dispatch, tree and landing.
sp_at15() {
  local p="$1" log
  log="$(run_log "$p")" && mkdir -p "${log%/*}" || return 1
  awk -v lf="$log" '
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
  plan_fixture_reuse "$p" || return
  seal_fixture "$p" "$log"
}

declare -F seal_fixture >/dev/null 2>&1 || . "${BASH_SOURCE[0]%/*}/seal-fixture.sh"
declare -F run_log >/dev/null 2>&1 || . "${BASH_SOURCE[0]%/*}/run-log.sh"
