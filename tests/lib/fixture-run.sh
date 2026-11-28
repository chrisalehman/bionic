#!/bin/bash
# tests/lib/fixture-run.sh — A RUN'S RECORD OF ANY LENGTH, EACH LINE WRITTEN BY ITS EVENT'S OWN WRITER
#
#     . tests/lib/fixture-run.sh
#     fixture_run <root> [<rows>] [<lines>] [<last step>]   -> prints the plan's path
#     bash tests/lib/fixture-run.sh <root> [<rows>] [<lines>] [<last step>]
#
# WHAT IT BUILDS, in the git checkout <root>, whose HEAD is the code that will read it: one wave run of <rows> Tasks
# rows (default 100, at least 8) whose log holds about <lines> lines (default 5850), standing at <last step> (8, the
# default: the two review rows pending, their launches taken back once their readings were recorded, the integrate row
# open and the close row pending, every other row landed; or 7: the same with the release not yet approved). Beside the plan: its
# requirements, spec and decision records, the record's files the log names, a project config naming a release check,
# and a working branch `wave/01-fx` of one commit a row off HEAD, which is the plan's base. The record holds what a
# recorded run's copy held at its integration: the integrate row's record and the continuation stand already, so the
# tick lands that row and the close's check reads the continuation, as on the copy the speed profile was measured on. The run is the shape of a recorded double, multi-agent run
# at its integration: born, launched, landed rows with their readies, candidates, verdicts, rulings and debts, the
# person's approvals, decisions and asks, the whole runs, walks and reviews owed at its head, and turn stops; history
# pads it to the length asked, in the kinds a long run piles up (whole-suite runs, verdicts, stops, debts, candidates).
#
# EACH LINE BY ITS OWN WRITER. The log's format has one home, lib/log.sh `log_append`, and nothing here formats a log
# line: every event is written by the library function that writes its type (lib/proof.sh `proof_*_event`, lib/line.sh
# `line_*_event`, lib/units.sh, lib/worktree.sh, lib/owed.sh), or, for a type whose writer is a hook acting on a
# session's roster or a turn's state (dispatch, ruling, stop, standing, walk), by lib/line.sh `line_event`, the one
# writer those types reach the appender through. The events are first listed as calls, one a line, a writer's name
# and its arguments; the list is then cut into FIXTURE_JOBS segments (default 8), each written by its own shell into a
# run of its own under a staging folder outside every repository (so no seal is taken a line), and the segments are
# joined in order. Each line's instant is handed to its writer (LOG_AT), one minute apart and rising, ending at
# FIXTURE_END_EPOCH (default now), so the join reads in the order written. The run is sealed once, as it then stands.
#
# NO REAL RUN IS READ. Every name, path and sentence in the run is made here; nothing is read from another record, so
# the build stands in a fresh clone that holds none (tests/speed-ceiling.test.sh §FRESH-CLONE).
#
# EXITS. 0 built; 1 a writer refused or failed (the first refusal is named on stderr); 2 a usage fault.
#
# bash 3.2.

FX_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." 2>/dev/null && pwd -P)/payload/scripts/lib"
FX_EPIC=epic-01-fx; FX_NAME=wave-01-fx; FX_BRANCH=wave/01-fx
FX_SID=f1x7c0de-0000-4000-8000-00000000a001
FX_PROSE="The writer of this row changes the one made file the row names and the test beside it, and nothing else in the tree. Its brief names the suites it may run and the record it writes; the made rulings above bind it, and a judgment it makes beyond them is logged in the run's assumptions before its last commit. When the approach is blocked it stops and says so, and when a check it runs expects no match it ends that check so that none found is a pass. Its record names what it built, the two sizes of the code, its red and green logs, each site it reused, and anything it left for another row."

# The writers a call may name: a listed call naming any other is refused before anything is written.
FX_WRITERS=" proof_bind_event proof_approval_event proof_step_event proof_handoff_event proof_order_event
  proof_decision_event proof_event proof_debt_event proof_waiver_event proof_finding_event units_born_event
  units_dispatch_back worktree_tree_event line_event line_ready_event line_candidate_event line_verdict_event
  line_returned_event line_published_event line_run_event line_hand_event _owed_act "

fixture_run() {  # <root> [<rows>] [<lines>] [<last step>] -> the plan's path; see the header
  local root="${1:-}" rows="${2:-100}" lines="${3:-5850}" last="${4:-8}" lib="${FIXTURE_LIB:-$FX_LIB_DIR}"
  local docs plan rec stage calls w
  case "$rows:$lines:$last" in *[!0-9:]*|:*|*::*) echo "fixture_run: rows, lines and the last step are numbers" >&2; return 2 ;; esac
  [ "$rows" -ge 8 ] && { [ "$last" = 7 ] || [ "$last" = 8 ]; } || { echo "fixture_run: at least 8 rows, last step 7 or 8" >&2; return 2; }
  root="$(cd "$root" 2>/dev/null && pwd -P)" && git -C "$root" rev-parse -q --verify HEAD >/dev/null 2>&1 \
    || { echo "fixture_run: ${1:-<root>} is no git checkout with a HEAD" >&2; return 2; }
  FX_ROOTV="$root"
  [ -r "$lib/proof.sh" ] || { echo "fixture_run: no libraries at $lib" >&2; return 2; }
  docs="$root/.bionic/docs"; plan="$docs/plans/$FX_EPIC/$FX_NAME.plan.md"; rec="$docs/record/$FX_NAME"
  mkdir -p "${plan%/*}" "$rec/briefs" "$docs/specs/$FX_EPIC" "$root/.bionic/tmp" || return 1
  stage="$(mktemp -d "${TMPDIR:-/tmp}/fixture-run.XXXXXX")" && stage="$(cd "$stage" && pwd -P)" || return 1
  if git -C "$stage" rev-parse --git-dir >/dev/null 2>&1 || ! git init -q "$stage"; then
    echo "fixture_run: the staging folder $stage lies in a repository or cannot be one" >&2; rm -rf "$stage"; return 2
  fi
  _fx_commits "$root" "$rows" || { rm -rf "$stage"; return 1; }
  _fx_plan "$plan" "$rows" "$last" && _fx_specs "$docs/specs/$FX_EPIC" "$rows" && _fx_files "$root" "$rec" "$rows" \
    || { rm -rf "$stage"; return 1; }
  calls="$stage/calls"
  _fx_calls "$rows" "$lines" "$last" "$lib" "$plan" > "$calls" || { rm -rf "$stage"; return 1; }
  w="$(awk 'END { print NR }' "$calls")"
  _fx_write "$lib" "$stage" "$plan" "$rec/run.log" "$w" "${FIXTURE_JOBS:-8}" || { rm -rf "$stage"; return 1; }
  rm -rf "$stage"
  _fx_seal "$lib" "$plan" "$rec/run.log"
  printf '%s\n' "$plan"
}

# _fx_commits <root> <rows> -> FX_BASE (HEAD) and FX_C<i>, the working branch's commit landing row i, the branch made.
_fx_commits() {
  local root="$1" rows="$2" i=1 tree prev
  FX_BASE="$(git -C "$root" rev-parse HEAD)" && tree="$(git -C "$root" rev-parse 'HEAD^{tree}')" || return 1
  prev="$FX_BASE"
  while [ "$i" -le "$rows" ]; do
    prev="$(GIT_AUTHOR_DATE='2026-11-01T00:00:00Z' GIT_COMMITTER_DATE='2026-11-01T00:00:00Z' \
      git -C "$root" -c user.name=fixture -c user.email=fixture@example.invalid commit-tree -p "$prev" -m "T$i lands" "$tree")" || return 1
    eval "FX_C$i=\$prev"
    i=$((i + 1))
  done
  FX_HEAD="$prev"
  git -C "$root" branch -f "$FX_BRANCH" "$FX_HEAD" >/dev/null || return 1
}

# _fx_kind <i> <rows> -> FX_KIND and FX_STEP of row i: builds, then a verify, two reviews, a doc, the integrate, the close
_fx_kind() {
  case $(($2 - $1)) in
    0) FX_KIND=close; FX_STEP=9 ;; 1) FX_KIND=integrate; FX_STEP=8 ;; 2) FX_KIND=doc; FX_STEP=7 ;;
    3|4) FX_KIND=review; FX_STEP=6 ;; 5) FX_KIND=verify; FX_STEP=5 ;; *) FX_KIND=build; FX_STEP=4 ;;
  esac
}
# <i> <rows> -> FX_REQ, the requirement row i serves: one every five build rows, the first for every other row
# <i> <rows> -> FX_QS, the questions review row i reads, and FX_Q, the record it writes: the auditor's, then the critic's
_fx_review() { if [ $(($2 - $1)) = 3 ]; then FX_QS=adversarial,structure; FX_Q=adversarial; else FX_QS=evidence; FX_Q=evidence; fi; }
_fx_req() { if [ "$1" -le $(($2 - 6)) ]; then FX_REQ="REQ-$(( ($1 - 1) / 5 + 1 ))"; else FX_REQ=REQ-1; fi; }

# _fx_plan <path> <rows> <last step> -> the plan: the header a double, multi-agent wave run carries, its criteria
# (three a requirement, each tested by a build row), its Tasks table and a section a row.
_fx_plan() {
  local p="$1" rows="$2" i deps task files art
  {
    printf -- '---\ngoverning-skill: superpowers:writing-plans\nsdlc-step: 3\nepic: %s\nwave: %s\n' "$FX_EPIC" "$FX_NAME"
    printf 'intent: build\nrigor: double\nreview-cadence: once\nfix-policy: S1,S2-on\nfix-cap: 10%%\nscale: wave\n'
    printf 'canonical_sdlc_version: 15\nsurface_type: cli-plugin\nlanguage: bash\nhas_ui: false\nmulti_agent: true\n'
    printf 'deploy_target: n/a\ncleanup_on_finish: true\nuse_worktree: false\nwalk: required\ndesign-interview: true\n'
    printf 'model_plan: orchestrator=fixture-high; implementor=fixture-high; critic=fixture-high\n'
    printf 'working-branch: %s\nintegration-branch: main\nbase-sha: %s\n' "$FX_BRANCH" "$FX_BASE"
    printf 'requirements: specs/%s/%s.requirements.md\nspec: specs/%s/%s.spec.md\n' "$FX_EPIC" "$FX_NAME" "$FX_EPIC" "$FX_NAME"
    printf 'adrs: adrs/%s/adr-001-the-made-record.md, adrs/%s/adr-002-the-made-reader.md\n' "$FX_EPIC" "$FX_EPIC"
    printf -- '---\n\n'
    printf '# The fixture run\n\n## Goal\n\nA run of %s rows, built for timing the tool: every row a made one, none of it real work.\n\n' "$rows"
    printf '## Test design\n\n| Requirement | Approach | Criterion | Test type | Test | Fails when | Task |\n|---|---|---|---|---|---|---|\n'
    i=1; while [ "$i" -le "$rows" ]; do _fx_kind "$i" "$rows"
      if [ "$FX_KIND" = build ] && [ $((i % 5)) -ne 0 ] && [ $((i % 5)) -ne 4 ]; then _fx_req "$i" "$rows"
        printf '| %s | a fixture of row %s | AC-%s.%s | hermetic | `tests/run.sh --only fx-%s.test.sh` §ROW-%s → row %s holds | row %s is wrong | T%s |\n' \
          "$FX_REQ" "$i" "${FX_REQ#REQ-}" $((i % 5)) "$i" "$i" "$i" "$i" "$i"; fi
      i=$((i + 1)); done
    printf '\n## Tasks\n\n| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n'
    i=1; while [ "$i" -le "$rows" ]; do _fx_kind "$i" "$rows"; _fx_req "$i" "$rows"; deps="—"
      [ "$i" -le 3 ] || [ "$FX_KIND" != build ] || deps="T$((i - 3))"
      [ "$FX_KIND" = build ] || deps="T$((i - 1))"
      task="Row $i of the fixture. A made row that changes one made file, so its writer has a tree to land. complexity: standard"
      case "$FX_KIND" in review) _fx_review "$i" "$rows"; task="$task · questions: $FX_QS" ;; esac
      files=".bionic/docs/record/$FX_NAME/T$i.md"; art="record/$FX_NAME/T$i.md"
      case "$FX_KIND" in
        build) files="lib/fx-$i.sh, tests/fx-$i.test.sh, $files" ;;
        review) _fx_review "$i" "$rows"; files=".bionic/docs/record/$FX_NAME/$FX_Q.md"; art="record/$FX_NAME/$FX_Q.md" ;;
      esac
      printf '| T%s | %s | %s | %s | %s | 45 | %s | %s | %s |\n' "$i" "$FX_STEP" "$FX_KIND" "$task" "$deps" "$FX_REQ" "$files" "$art"
      i=$((i + 1)); done
    printf '\n## Assumptions\n\n`record/%s/assumptions.md` holds them.\n' "$FX_NAME"
    i=1; while [ "$i" -le "$rows" ]; do
      printf '\n## T%s — Row %s of the fixture\n\nResearch to read: record/%s/research.md, row %s there.\n\n' "$i" "$i" "$FX_NAME" "$i"
      # A recorded run's sections run to some fifteen hundred bytes; the made words give the plan that weight.
      printf '%s\n\n' "$FX_PROSE" "$FX_PROSE"
      _fx_kind "$i" "$rows"
      if [ "$FX_KIND" = build ]; then
        printf 'Rulings: none. The row changes lib/fx-%s.sh and its test, and nothing else.\n\n' "$i"
        printf 'suites: fx-%s.test.sh, fx-%s.test.sh, shell-lint.test.sh\nlands-on: fx-%s.test.sh, shell-lint.test.sh\n' "$i" $((i > 1 ? i - 1 : 1)) "$i"
      else
        printf 'Rulings: none. The row writes its record and nothing else.\n'
      fi
      i=$((i + 1)); done
  } > "$p"
}

# _fx_specs <specs dir> <rows> -> the requirements (a requirement every five rows, its criteria as the plan names
# them), the spec, its decisions and decision records in the one shape the card reads, and those records
_fx_specs() {
  local d="$1" rows="$2" i n
  n=$(( (rows - 7) / 5 + 1 ))
  {
    printf -- '---\nscale: wave\n---\n# Requirements of the fixture run\n\n## The fixture holds\n\nWhat the made run must do.\n'
    i=1; while [ "$i" -le "$n" ]; do
      printf '\n### REQ-%s — The made requirement %s\n\nThe rows it serves hold.\n\n' "$i" "$i"
      printf -- '- AC-%s.1 the first made criterion holds. Fails when: it does not.\n' "$i"
      printf -- '- AC-%s.2 the second made criterion holds. Fails when: it does not.\n' "$i"
      printf -- '- AC-%s.3 the third made criterion holds. Fails when: it does not.\n' "$i"
      i=$((i + 1)); done
  } > "$d/$FX_NAME.requirements.md"
  {
    printf -- '---\nscale: wave\n---\n# Spec of the fixture run\n\n## Decisions\n\n'
    i=1; while [ "$i" -le 20 ]; do
      printf -- '- **D%s — The made decision %s** It holds as ruled. (D%s; REQ-%s)\n' "$i" "$i" "$i" $(( (i - 1) % n + 1 ))
      i=$((i + 1)); done
    printf '\n## Decision records\n\n'
    printf -- '- `adrs/%s/adr-001-the-made-record.md` (D1; D2; REQ-1): drafted with the spec.\n' "$FX_EPIC"
    printf -- '- `adrs/%s/adr-002-the-made-reader.md` (D3; REQ-2): drafted with the spec.\n' "$FX_EPIC"
  } > "$d/$FX_NAME.spec.md"
  mkdir -p "${d%/specs/*}/adrs/$FX_EPIC" || return 1
  for i in 001-the-made-record 002-the-made-reader; do
    printf -- '---\nscale: wave\nepic: %s\nwave: %s\n---\n# ADR-%s\n\nStatus: Proposed\n\nA made record of the fixture run.\n' \
      "$FX_EPIC" "$FX_NAME" "${i%%-*}" > "${d%/specs/*}/adrs/$FX_EPIC/adr-$i.md"
  done
}

# _fx_files <root> <record> <rows> -> the files the log names as standing: each row's brief and record (all but the
# close row's), the continuation, the evidence of the whole runs, walks, reviews and the release check, and the
# project's config naming that check
_fx_files() {
  local root="$1" rec="$2" rows="$3" i f
  i=1; while [ "$i" -le "$rows" ]; do
    printf '# T%s brief\n\nThe made row %s.\n' "$i" "$i" > "$rec/briefs/T$i.md"
    [ "$i" -ge "$rows" ] || printf '# T%s\n\nThe made row %s landed.\n' "$i" "$i" > "$rec/T$i.md"
    i=$((i + 1)); done
  for f in walk.md adversarial.md structure.md evidence.md adversarial-r2.md structure-r2.md evidence-r2.md \
           critic-structure.md research.md assumptions.md; do
    printf '# %s\n\nA made record of the fixture run.\n' "$f" > "$rec/$f"
  done
  printf '# continuation — %s\n\n## Next wave\n\nNone made.\n\n## Deferrals\n\nNone yet.\n' "$FX_NAME" > "$rec/continuation.md"
  printf 'whole\n' > "$rec/regression-run-$FX_HEAD.log"
  printf 'ok\n' > "$rec/release-check-$FX_HEAD.log"
  [ -f "$root/.bionic/config.yaml" ] || printf 'poker-interval: 20m\nrelease-check: bash tests/lib/release-check.sh\nrigor-minimum: single\n' \
    > "$root/.bionic/config.yaml"
}

# ---------- the calls: one line a call, the writer's name then its arguments, tab-separated ----------
#
# Its tokens, replaced by the segment's shell: @P the plan, @L the run's log, @R the root, @AT the line's instant,
# @NONE an empty argument. Each call writes exactly one line.
_fx_c() { local IFS='	'; printf '%s\n' "$*"; }
_fx_sha() { local h="$1$1$1$1$1$1$1$1"; FX_SHA="${h:0:64}"; }   # <hex word> -> FX_SHA, a sum's 64 hex places

# _fx_calls <rows> <lines> <last step> <lib> <plan> -> every call of the run, in the order its lines stand
_fx_calls() {
  local rows="$1" lines="$2" last="$3" lib="$4" plan="$5" core pad per extra i f tmp
  tmp="$(mktemp "${TMPDIR:-/tmp}/fixture-calls.XXXXXX")" || return 1
  { _fx_head
    i=1; while [ "$i" -le "$rows" ]; do _fx_kind "$i" "$rows"
      case "$FX_KIND" in build|verify|doc) _fx_row "$i" ;; review) _fx_reader "$i" ;; esac
      [ "$FX_KIND" != verify ] || _fx_judged "$lib" "$plan" || return 1
      i=$((i + 1)); done
    _fx_tail "$rows" "$last"; } > "$tmp" || { rm -f "$tmp"; return 1; }
  core="$(grep -vc '^@PAD' "$tmp")"
  pad=$((lines - core)); [ "$pad" -ge 0 ] || pad=0
  per=$((pad / (rows - 6))); extra=$((pad % (rows - 6)))
  # History pads the build rows evenly: each row's share of the kinds a long run piles up, where its row marks it.
  while IFS= read -r f; do
    case "$f" in
      "@PAD	"*) i="${f#@PAD	}"; core=$((per + (extra > 0 ? 1 : 0))); extra=$((extra - 1))
        while [ "$core" -gt 0 ]; do _fx_pad "$i" "$core"; core=$((core - 1)); done ;;
      *) printf '%s\n' "$f" ;;
    esac
  done < "$tmp"
  rm -f "$tmp"
}

# _fx_pad <row> <n> -> the n-th line of the row's history, in the kinds a long run piles up
_fx_pad() {
  local i="$1" j="$2"; _fx_sha "$(printf '%08x' $((i * 1000 + j)))"
  case $((j % 10)) in
    1|3|6|9) _fx_c line_run_event @L "log=.bionic/tmp/runs/T$i-fx-$i.test.sh.log" "head=$FX_BASE" dirty=0 rc=0 "sha256=$FX_SHA" starter=orchestrator ;;
    2|8) _fx_c line_verdict_event @P "row=T$i" "commit=$(_fx_cv "$i")" "suite=fx-$i.test.sh" result=green \
           "log=.bionic/docs/record/$FX_NAME/line/T$i-fx-$i-$j.log" admitted=1795000000 width=4 promised=60 actual=58 ;;
    4) _fx_c line_event @P stop "session=$FX_SID" "turn=f1x7-$i-$j" current=4 state=ok ceiling= width=6 open=5 free=1 \
         ready= "launched=T$i" declined= missed=0 idle= room=1 ;;
    5|0) _fx_c proof_debt_event @P "concept=fx-concept-$(( (i + j) % 40 ))" kind=duplicate \
           "sites=lib/fx-$i.sh:1, lib/fx-$((i + 1)).sh:1" "raised-by=record/$FX_NAME/critic-structure.md" "touches=$j" ;;
    7) _fx_c line_candidate_event @P "row=T$i" "base=$FX_BASE" "commit=$(_fx_cv "$i")" "tree=$FX_ROOTV/.bionic/tmp/landing/$(( j % 3 + 1 ))" ;;
  esac
}
_fx_cv() { eval "printf '%s' \"\$FX_C$1\""; }   # <i> -> the commit landing row i

# _fx_head -> the run's opening: its first binding, the person's approvals of Steps 0 to 3 and their asks, the steps,
# the decisions put and ruled with their asks, a handoff and a second binding, the person's order given and lifted
_fx_head() {
  local s d
  _fx_c proof_bind_event @P "$FX_SID" write
  for s in 0 1 2 3; do
    _fx_c _owed_act @L @AT "approve:step$s" 1 sent=- "title=approval: Step $s" "prompt=Do you approve Step $s? Reply approved."
    _fx_c _owed_act @L @AT "approve:step$s" 1 sent=2026-11-01T00:00:00Z
    _fx_c proof_approval_event @P "step$s" by=fixture said=approved
    _fx_c _owed_act @L @AT "approve:step$s" 1 "reply=approve step$s"
    _fx_c proof_step_event @P $((s + 1))
    [ "$s" != 1 ] && [ "$s" != 2 ] || for d in $(seq $((s * 8 - 7)) $((s * 8 + 2))); do
      [ "$d" -le 20 ] || continue
      _fx_c _owed_act @L @AT "decide:D$d" 1 sent=- "title=reply to D$d" "prompt=D$d · the made decision $d: reply with the option number."
      _fx_c proof_decision_event @P "d=D$d" verb=put by=orchestrator "title=the made decision $d" "wait=Answered now or later, no row moves."
      _fx_c proof_decision_event @P "d=D$d" verb=ruled "said=D$d: 1" by=fixture "title=the made decision $d"
      _fx_c _owed_act @L @AT "decide:D$d" 1 reply=ruled
    done
  done
  _fx_c proof_handoff_event @P ".bionic/docs/record/handoffs/2026-11-01-$FX_NAME.md"
  _fx_c proof_bind_event @P "$FX_SID" bind
  _fx_c proof_order_event @P given "Stand down for now."
  _fx_c proof_order_event @P lifted "Stand down for now."
}

# _fx_row <i> <rows> -> row i's life: born (every other row), its tree, its launch, a turn's stops, a ruling, its
# readies, candidates and verdicts, a killed run, a return, a hand act, a relaunch, its landing, its tree removed,
# the debts it touched
_fx_row() {
  local i="$1" c tr nm="T$1" br="wt/01-T$1" j
  c="$(_fx_cv "$i")"; tr="$FX_ROOTV/.worktrees/01-T$i"
  [ $((i % 2)) -ne 0 ] || _fx_c units_born_event @P "T$i"
  _fx_c worktree_tree_event @R "$FX_SID" "T$i" "@R/.worktrees/01-T$i" "$br" "$FX_BASE" "T$i" @P
  _fx_c line_event @P dispatch "row=T$i" "name=T$i" role=bionic:implementor "session=$FX_SID" "tool_use_id=toolu_fx$i" \
    "brief=.bionic/docs/record/$FX_NAME/briefs/T$i.md" "sum=$(printf '%064d' "$i")"
  _fx_c line_event @P stop "session=$FX_SID" "turn=f1x7-$i-a" current=4 state=hold ceiling= width=8 open=8 free=0 \
    "ready=T$((i + 1)),T$((i + 2))" "launched=T$i" declined= missed=0 idle= room=0
  if [ $((i % 3)) -eq 0 ]; then
    _fx_c line_event @P ruling "id=r17950000$i-1" "row=T$i" "writer=T$i" "recorded=17950000$i" \
      "text=Hold: the machine is being measured. Start no suite until a ruling lifts this hold."
    _fx_c line_event @P ruling "id=r17950000$i-1" "row=T$i" "writer=T$i" "shown=17950001$i" by=ready
  fi
  if [ $((i % 10)) -eq 0 ]; then
    _fx_c units_dispatch_back @P "T$i" "T$i"
    nm="T$i-r2"
    _fx_c line_event @P dispatch "row=T$i" "name=$nm" role=bionic:implementor "session=$FX_SID" "tool_use_id=toolu_fx${i}b" \
      "brief=.bionic/docs/record/$FX_NAME/briefs/T$i.md" "sum=$(printf '%064d' "$((i + 1))")"
  fi
  for j in 1 2; do
    _fx_c line_ready_event @P "row=T$i" "name=$nm" "commit=$c" "branch=$br" "tree=$tr" \
      "suites=fx-$i.test.sh,fx-$((i > 1 ? i - 1 : 1)).test.sh,shell-lint.test.sh" debt=- "carrier=1$i:Mon Nov 23 10:00:00 2026" "age=1795000000:$i"
    _fx_c line_candidate_event @P "row=T$i" "base=$FX_BASE" "commit=$c" "tree=$FX_ROOTV/.bionic/tmp/landing/$j"
    if [ "$j" = 1 ] && [ $((i % 5)) -eq 0 ]; then
      _fx_c line_returned_event @P "row=T$i" why=lint "detail=lib/fx-$i.sh:1 wave"
      continue
    fi
    _fx_c line_verdict_event @P "row=T$i" "commit=$c" "suite=fx-$i.test.sh" "result=$([ "$j" = 1 ] && [ $((i % 7)) -eq 0 ] && echo red || echo green)" \
      "log=.bionic/docs/record/$FX_NAME/line/T$i-fx-$i-$j.log" "admitted=1795$i$j" width=8 promised=55 actual=48
    _fx_c line_verdict_event @P "row=T$i" "commit=$c" "suite=fx-$((i > 1 ? i - 1 : 1)).test.sh" "result=$([ $((i % 4)) -eq 0 ] && [ "$j" = 1 ] && echo discarded || echo green)" \
      "log=.bionic/docs/record/$FX_NAME/line/T$i-fx-$((i > 1 ? i - 1 : 1))-$j.log" "admitted=1795$i$j" width=8 promised=40 actual=-
    _fx_c line_verdict_event @P "row=T$i" "commit=$c" suite=shell-lint.test.sh result=green \
      "log=.bionic/docs/record/$FX_NAME/line/T$i-shell-lint-$j.log" "admitted=1795$i$j" width=8 promised=300 actual=290
  done
  [ $((i % 4)) -ne 0 ] || _fx_c line_run_event @L rc=137 "key=fx-$((i > 1 ? i - 1 : 1)).test.sh" kind=landing "tree=$tr" "landing=fx:$FX_NAME:T$i" "request=$i"
  [ $((i % 6)) -ne 0 ] || _fx_c line_hand_event @P stop-run "the machine was slow, so the writer was paused with its work kept" "name=$nm"
  # A build row's share of the history stands before its landing, so no line after it moves the row from landed.
  [ "$FX_KIND" != build ] || printf '@PAD\t%s\n' "$i"
  # A build row lands through the queue, from its own branch; a record row by its writer's record.
  if [ "$FX_KIND" = build ]; then
    _fx_c line_published_event @P "row=T$i" "commit=$c" kind=queue by=- why= "branch=$br" "head=$c"
  else
    _fx_c line_published_event @P "row=T$i" "commit=$c" kind=record "by=T$i" "why=record/$FX_NAME/T$i.md" "branch=$FX_BRANCH" "head=$c"
  fi
  [ $((i % 5)) -ne 0 ] || _fx_c line_event @P standing "head=$c" "suite=fx-$i.test.sh" lines=2 \
    "log=.bionic/docs/record/$FX_NAME/line/T$i-standing.log" cause=code against=-
  _fx_c worktree_tree_event @R "$FX_SID" "T$i" @NONE "$br" @NONE "T$i" @P
  _fx_c proof_debt_event @P "concept=fx-concept-$((i % 40))" kind=duplicate "sites=lib/fx-$i.sh:1, lib/fx-$((i + 2)).sh:1" \
    "raised-by=record/$FX_NAME/critic-structure.md" "touches=$i"
  [ $((i % 10)) -ne 5 ] || _fx_c proof_debt_event @P "concept=fx-concept-$((i % 40))" kind=duplicate "sites=lib/fx-$i.sh:1" \
    "raised-by=record/$FX_NAME/critic-structure.md" "touches=$i" "burned=T$i"
}

# _fx_reader <i> -> review row i born, launched, and its launch taken back once its reading is recorded: a review row
# stands pending at the run's integration, waiting on the reading at the head
_fx_reader() {
  _fx_c units_born_event @P "T$1"
  _fx_c line_event @P dispatch "row=T$1" "name=T$1-r2" role=bionic:critic "session=$FX_SID" "tool_use_id=toolu_fx$1" \
    "brief=.bionic/docs/record/$FX_NAME/briefs/T$1.md" "sum=$(printf '%064d' "$1")"
  _fx_c line_event @P stop "session=$FX_SID" "turn=f1x7-$1-a" current=6 state=ok ceiling= width=2 open=2 free=0 \
    ready= "launched=T$1" declined= missed=0 idle= room=0
  _fx_c units_dispatch_back @P "T$1" "T$1-r2"
}

# _fx_judged <lib> <plan> -> what the run's head is judged on, after its last build row: the whole run, the walk and
# each criterion it discharges, the reviews the dealing owes (a flag first, then a pass at the head), their findings
# carried with the sentence the release entry states them by,
# the release check, a waiver, a standing red
_fx_judged() {
  local lib="$1" plan="$2" q role scope k a
  _fx_c proof_event @P kind=regression "head=$FX_HEAD" "evidence=record/$FX_NAME/regression-run-$FX_HEAD.log" run=2026-11-01T00:00:00Z rc=0
  _fx_c proof_step_event @P 5
  _fx_c proof_event @P kind=walk "head=$FX_HEAD" "evidence=record/$FX_NAME/walk.md"
  awk -F' [|] ' '$3 ~ /^AC-/ { print $3 }' "$plan" | while IFS= read -r a; do
    _fx_c proof_event @P "ac=$a" "evidence=record/$FX_NAME/walk.md"
  done
  _fx_c line_event @P walk "record=record/$FX_NAME/walk.md" discharged=1
  _fx_c line_event @P standing "head=$FX_HEAD" suite=shell-lint.test.sh lines=1 "log=.bionic/docs/record/$FX_NAME/line/standing.log" cause=code against=-
  ( . "$lib/run.sh" && . "$lib/proof.sh" || exit 1
    facts_owed double wave "$FX_ROOTV" | while IFS='	' read -r k q role scope; do
      case "$k" in
        review)
          _fx_c proof_event @P kind=review "head=$FX_BASE" "evidence=record/$FX_NAME/$q-r2.md" "question=$q" reader=r1 result=flag "scope=$scope"
          _fx_c proof_finding_event @P "ref=record/$FX_NAME/$q-r2.md#1" severity=S3 reach=on to=deferred "title=a made finding on $q"
          _fx_c proof_finding_event @P "ref=record/$FX_NAME/$q-r2.md#1" to=deferred "stated=The made finding on $q is a known limit of the made run." by=fixture
          _fx_c _owed_act @L @AT "carry:record:$FX_NAME:$q-r2.md:1" 1 sent=- "title=Carried S3 finding" "prompt=record/$FX_NAME/$q-r2.md#1 S3 on: a made finding on $q"
          _fx_c _owed_act @L @AT "carry:record:$FX_NAME:$q-r2.md:1" 1 sent=2026-11-01T00:00:00Z
          _fx_c _owed_act @L @AT "carry:record:$FX_NAME:$q-r2.md:1" 1 "reply=release approval reply"
          _fx_c proof_event @P kind=review "head=$FX_HEAD" "evidence=record/$FX_NAME/$q.md" "question=$q" reader=r2 result=pass "scope=$scope" ;;
      esac
    done ) || return 1
  _fx_c proof_waiver_event @P ac=AC-1.1 "head=$FX_HEAD" by=fixture "said=D1: 1" "why=waived by name in the made run"
  _fx_c proof_event @P kind=check "head=$FX_HEAD" "evidence=record/$FX_NAME/release-check-$FX_HEAD.log"
}

# _fx_tail <rows> <last step> -> Steps 6 and 7; at 8 also the release asked and approved, Step 8 and the reviews part
# the integrate row publishes (the orchestrator's own row: nothing launches it)
_fx_tail() {
  local rows="$1" last="$2" g=$(($1 - 1))
  _fx_c proof_step_event @P 6
  _fx_c proof_step_event @P 7
  [ "$last" = 8 ] || return 0
  _fx_c _owed_act @L @AT approve:release 1 sent=- "title=approve: release" "prompt=poker: release is decision 1 on the release approval card"
  _fx_c _owed_act @L @AT approve:release 1 sent=2026-11-01T00:00:00Z
  _fx_c proof_approval_event @P release by=fixture "head=$FX_HEAD" "said=all recommended"
  _fx_c _owed_act @L @AT approve:release 1 reply=approve
  _fx_c proof_step_event @P 8
  _fx_c line_published_event @P part=reviews "commit=$FX_HEAD" "branch=$FX_BRANCH" "tree=$FX_ROOTV" "by=T$g"
}

# ---------- the writing ----------

# _fx_at <index> -> FX_AT, the instant of the index-th line: one minute a line, rising to FIXTURE_END_EPOCH. Each day's
# date is asked of the clock once (FX_DAY<n>); the time of day is arithmetic.
_fx_at() {
  local e=$((FX_T0 + $1 * 60)) d s
  d=$(( (e - FX_D0) / 86400 )); s=$(( (e - FX_D0) % 86400 ))
  eval "FX_AT=\"\${FX_DAY$d}\""
  printf -v FX_AT '%sT%02d:%02d:%02dZ' "$FX_AT" $((s / 3600)) $((s % 3600 / 60)) $((s % 60))
}
_fx_days() {  # <lines> -> FX_T0, FX_D0 (midnight before it, UTC) and FX_DAY0.. through the last line
  local end="${FIXTURE_END_EPOCH:-}" n=0
  case "$end" in ''|*[!0-9]*) end="$(date -u +%s)" ;; esac
  FX_T0=$((end - $1 * 60)); FX_D0=$((FX_T0 - FX_T0 % 86400))
  while [ $((FX_D0 + n * 86400)) -le "$end" ]; do
    eval "FX_DAY$n=\"\$(date -u -r $((FX_D0 + n * 86400)) +%Y-%m-%d 2>/dev/null || date -u -d @$((FX_D0 + n * 86400)) +%Y-%m-%d)\""
    n=$((n + 1))
  done
}

# _fx_write <lib> <stage> <plan> <log> <calls> <jobs> -> the calls written in <jobs> segments at once, joined into <log>
_fx_write() {
  local lib="$1" stage="$2" plan="$3" log="$4" w="$5" jobs="$6" per s=0 first rc=0 pids=""
  case "$jobs" in ''|*[!0-9]*|0) jobs=8 ;; esac
  per=$(( (w + jobs - 1) / jobs ))
  _fx_days "$w"
  : > "$stage/refused"
  while [ $((s * per)) -lt "$w" ]; do
    first=$((s * per + 1))
    sed -n "${first},$((first + per - 1))p" "$stage/calls" > "$stage/calls.$s"
    ( _fx_segment "$lib" "$stage" "$plan" "$s" "$first" < "$stage/calls.$s" ) &
    pids="$pids $!"
    s=$((s + 1))
  done
  for first in $pids; do wait "$first" || rc=1; done
  if [ "$rc" -ne 0 ] || [ -s "$stage/refused" ]; then
    echo "fixture_run: a writer refused its line: $(head -1 "$stage/refused")" >&2; return 1
  fi
  mkdir -p "${log%/*}" && : > "$log" || return 1
  first=0; while [ "$first" -lt "$s" ]; do
    cat "$stage/.bionic/docs/record/fx-seg-$first/run.log" >> "$log" || return 1
    first=$((first + 1))
  done
  first="$(awk 'END { print NR }' "$log")"
  [ "$first" -eq "$w" ] || { echo "fixture_run: $w calls wrote $first lines" >&2; return 1; }
}

# _fx_segment <lib> <stage> <plan> <segment> <first index> < its calls -> each call made by its writer into the segment's
# own run under <stage>, a repository of its own: the writers find a run's log from its plan's folder in a checkout. The
# segment's plan is no file, so the appender finds no run to seal a line; only a decision, whose writer numbers its
# round from the run's facts, is written with a copy of the plan in place, as a dry call, so it too takes no seal.
_fx_segment() {
  local lib="$1" stage="$2" plan="$3" sp i="$5" a x
  local -a v
  sp="$stage/.bionic/docs/plans/$FX_EPIC/fx-seg-$4.plan.md"
  mkdir -p "${sp%/*}" "$stage/.bionic/docs/record/fx-seg-$4" "$stage/.bionic/tmp" || exit 1
  # shellcheck source=/dev/null
  for x in proof.sh line.sh log.sh units.sh worktree.sh owed.sh; do . "$lib/$x" >/dev/null 2>&1 || exit 1; done
  cd "$stage" || exit 1
  local L="$stage/.bionic/docs/record/fx-seg-$4/run.log"
  while IFS= read -r a; do
    _fx_at "$i"
    v=(); local IFS='	'; set -f; set -- $a; set +f; IFS=$' \t\n'
    for x in "$@"; do
      case "$x" in @P) x="$sp" ;; @L) x="$L" ;; @R) x="$stage" ;; @R/*) x="$stage${x#@R}" ;; @AT) x="$FX_AT" ;; @NONE) x="" ;; esac
      v[${#v[@]}]="$x"
    done
    case "$FX_WRITERS" in *" ${v[0]} "*|*" ${v[0]}
"*) ;; *) printf 'line %s: %s is no writer\n' "$i" "${v[0]}" >> "$stage/refused"; exit 1 ;; esac
    if [ "${v[0]}" = proof_decision_event ]; then
      cp "$plan" "$sp" && BIONIC_DRY_STEP=1 LOG_AT="$FX_AT" "${v[@]}" >/dev/null 2>&1; x=$?; rm -f "$sp"
    else
      LOG_AT="$FX_AT" "${v[@]}" >/dev/null 2>&1; x=$?
    fi
    [ "$x" -eq 0 ] || { printf 'line %s: %s\n' "$i" "$a" >> "$stage/refused"; exit 1; }
    i=$((i + 1))
  done
}

# _fx_seal <lib> <plan> <log> -> the run sealed, clean, as it now stands (tests/lib/seal-fixture.sh, with these libraries)
_fx_seal() {
  declare -F seal_fixture >/dev/null 2>&1 || . "${BASH_SOURCE[0]%/*}/seal-fixture.sh"
  BIONIC_SCRIPTS_DIR="${1%/payload/scripts/lib}" seal_fixture "$2" "$3"
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  fixture_run "$@"
fi
