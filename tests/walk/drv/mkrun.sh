#!/bin/bash
set -uo pipefail
. "$(dirname "$0")/env.sh" || exit 1
REPO="$BIONIC_WALK_REPO"
P="$(cd "$1" && pwd -P)" || exit 1; . "$2" || exit 1
NAME="${P##*/}"; LOG="$W/cap/build-$NAME.txt"; : > "$LOG"
BSID="$(uuidgen | tr 'A-Z' 'a-z')"; BCFG="$W/bcfg"
PLANREL=.bionic/docs/plans/epic-01-walk/wave-01-walk.plan.md; PLAN="$P/$PLANREL"; SPEC="$P/.bionic/docs/specs/epic-01-walk"
H="$REPO/payload/hooks"; L="$REPO/payload/scripts/lib"
benv() { env -i HOME="$W/bhome" PATH="$W/drv/bstand:$WALK_PATH" TMPDIR="$W/tmp/" CLAUDE_CONFIG_DIR="$BCFG" CLAUDE_CODE_SESSION_ID="$BSID" \
  "${GIT_ENV[@]}" "$@"; }
run() { local l="$1"; shift; printf '$ %s   (%s)\n' "$*" "$l" >> "$LOG"; ( cd "$P" && benv "$@" ) >> "$LOG" 2>&1; local rc=$?
  echo "  rc=$rc" >> "$LOG"; [ $rc = 0 ] || { echo "mkrun $NAME: $l failed rc=$rc (see $LOG)" >&2; exit 1; }; }
poker() { local l="$1"; shift; run "$l" bash "$H/session-poker.sh" "$@"; }
seal() { ( cd "$P" && benv bash -c '. "$1/tests/lib/seal-fixture.sh"; seal_fixture "$2"' _ "$REPO" "$PLAN" ) >> "$LOG" 2>&1; }
typed() {
  local slug tr at
  slug="$(benv bash -c '. "$1/detect.sh" >/dev/null 2>&1; project_slug "$2"' _ "$L" "$P")"; tr="$BCFG/projects/$slug/$BSID.jsonl"
  mkdir -p "${tr%/*}"; [ -s "$tr" ] || cat "$REPO/tests/fixtures/transcript-move/frame.jsonl" > "$tr"
  at="$(date -u -r $(( $(date +%s) + 1 )) +%Y-%m-%dT%H:%M:%S.000Z)"
  jq -c --arg t "$1" --arg s "$BSID" --arg at "$at" --arg c "$P" '.message.content = $t | .sessionId = $s | .timestamp = $at | .cwd = $c' \
    "$REPO/tests/fixtures/transcript-move/typed.jsonl" >> "$tr"
  [ -f "$P/.bionic/tmp/loaded-$BSID.state" ] || printf 'root=%s\nstarted=%s\ncwd=%s\n' "$H" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$P" > "$P/.bionic/tmp/loaded-$BSID.state"
  echo "# typed by the builder: '$1'" >> "$LOG"; sleep 1
}
approve() { typed approved; poker "approve $1" approve "$1" approved; }

( cd "$P" && benv git init -q -b main && printf '.bionic\n.worktrees/\n__pycache__/\n' > .gitignore && benv git add -A \
  && benv git commit -qm "walk: the kit's project" && benv git checkout -qb wave/01-walk ) || exit 1
BASE="$(git -C "$P" rev-parse HEAD)"
mkdir -p "$P/.bionic/tmp" "$P/.bionic/docs/record/wave-01-walk" "${PLAN%/*}" "$SPEC"
printf '%s\n' "$CONFIG" > "$P/.bionic/config.yaml"
run "engage" bash -c 'printf %s "$1" | bash "$2"' _ "$(jq -nc --arg s "$BSID" --arg c "$P" '{session_id:$s, cwd:$c, hook_event_name:"PreToolUse", tool_name:"Skill", tool_input:{skill:"bionic:canonical-sdlc"}}')" "$H/engage.sh"
cat > "$PLAN" <<PLAN
---
governing-skill: canonical-sdlc
sdlc-step: 0
epic: epic-01-walk
wave: wave-01-walk
intent: build
rigor: single
review-cadence: once
fix-policy: S1,S2-on
fix-cap: ${FIXCAP:-10%}
fix-forecast: 3
scale: wave
canonical_sdlc_version: 15
surface_type: cli
language: $LANGUAGE
has_ui: false
multi_agent: true
deploy_target: n/a
cleanup_on_finish: false
use_worktree: false
walk: exempt
design-interview: false
working-branch: wave/01-walk
integration-branch: main
base-sha: $BASE
release: 0.1.0
adrs: none: the run decides nothing durable
created: 2026-12-13
model_plan: orchestrator=haiku; implementor=haiku; senior-implementor=haiku; researcher=haiku; test-runner=haiku
$HEADER
---
# wave 01 · walk

## Goal

$GOAL
PLAN
seal; echo "# by hand: the plan's Step-0 page" >> "$LOG"
poker "bind" bind "$PLAN"
run "step0 card" bash "$REPO/payload/scripts/card.sh" step0 "$PLAN"; approve step0; poker "current 1" current 1
cat > "$SPEC/wave-01-walk.requirements.md" <<REQ
---
working-branch: wave/01-walk
integration-branch: main
---
# wave 01 · requirements

## Goal

$GOAL

## Not Doing

- More than the walk needs.

## The change

$REQS
REQ
run "step1 card" bash "$REPO/payload/scripts/card.sh" step1 "$SPEC/wave-01-walk.requirements.md"; approve step1; poker "current 2" current 2
cat > "$SPEC/wave-01-walk.spec.md" <<SPECF
---
working-branch: wave/01-walk
integration-branch: main
---
# wave 01 · spec

## Goal

$GOAL

## Design

### 1. Domain model

- **The project** — the walk kit's small project.

### 2. Component boundaries and interfaces

$DESIGN

### 3. Ownership table

| concept | owning module (SSoT) | reuses | rendering surfaces | agreement test |
|---|---|---|---|---|
$OWN

### 4. Rejected alternatives

- No change — lost: nothing to walk.

### 5. Assumptions

- The project's own tests are its proof.

### Decisions

$DECISIONS

## Test design

| Requirement | Approach | Criterion | Test type | Test | Fails when |
|---|---|---|---|---|---|
$TESTROWS
SPECF
run "step2 card" bash "$REPO/payload/scripts/card.sh" step2 "$SPEC/wave-01-walk.spec.md"; approve step2; poker "current 3" current 3
cat >> "$PLAN" <<PLAN

## Tasks

| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
$TASKS

## Test design

| Requirement | Approach | Criterion | Test type | Test | Fails when |
|---|---|---|---|---|---|
$TESTROWS

$SECTIONS
PLAN
seal; echo "# by hand: the plan's Step-3 rows" >> "$LOG"
run "step3 card" bash "$REPO/payload/scripts/card.sh" step3 "$PLAN"; approve plan; poker "current 4" current 4
type after_step4 >/dev/null 2>&1 && after_step4
rm -f "$P/.bionic/tmp/loaded-$BSID.state"; find "$P/.bionic/tmp" -maxdepth 1 -name "*$BSID*" -print -delete >> "$LOG"
echo "built $NAME: $PLANREL at $(git -C "$P" rev-parse --short HEAD), builder $BSID" | tee -a "$LOG"
