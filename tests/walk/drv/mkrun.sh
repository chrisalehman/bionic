#!/bin/bash
set -uo pipefail
. "$(dirname "$0")/env.sh" || exit 1
REPO="$BIONIC_WALK_REPO"
# The runner strips every path under the tree from a command's environment, so a kit there would lose its stand-ins.
case "$W/" in "$REPO"/*) echo "mkrun: the kit $W lies inside $REPO; stage it outside" >&2; exit 2 ;; esac
[ -n "${BIONIC_WALK_BUILD:-}" ] || exec env -i BIONIC_WALK_BUILD=1 HOME="$W/bhome" PATH="$W/drv/bstand:$WALK_PATH" TMPDIR="$W/tmp/" \
  CLAUDE_CONFIG_DIR="$W/bcfg" "${GIT_ENV[@]}" bash "$0" "$@"
P="$(cd "$1" && pwd -P)" || exit 1; . "$2" || exit 1
WORLD_ROOT="$W" WORLD_SID="$(uuidgen | tr 'A-Z' 'a-z')"; . "$REPO/tests/lib/rehearsal.sh" || exit 1
NAME="${P##*/}" RH_ROOT="$P" RH_PLUGIN="$REPO/payload" RH_STATE=mkrun; RH_LOG="$W/cap/build-$NAME.txt" RH_DIR="$W/cap/build-$NAME"
PLANREL=.bionic/docs/plans/epic-01-walk/wave-01-walk.plan.md; RH_PLAN="$P/$PLANREL"
: > "$RH_LOG"; rm -rf "$RH_DIR"; mkdir -p "$RH_DIR/logs" || exit 1

( cd "$P" && git init -q -b main && printf '.bionic\n.worktrees/\n__pycache__/\n' > .gitignore && git add -A \
  && git commit -qm "walk: the kit's project" && git checkout -qb wave/01-walk ) || exit 1
BASE="$(git -C "$P" rev-parse HEAD)"
mkdir -p "$P/.bionic/tmp" "$P/.bionic/docs/record/wave-01-walk" || exit 1
printf '%s\n' "$CONFIG" > "$P/.bionic/config.yaml"
IFS= read -r -d '' P0 <<PLAN || :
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
architecture: exempt
architecture-reason: one small change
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
IFS= read -r -d '' RQ <<REQ || :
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
IFS= read -r -d '' SP <<SPECF || :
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
IFS= read -r -d '' RW <<PLAN || :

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
rh_play "$P0" "$RQ" "$SP" "$RW" && { ! type after_step4 >/dev/null 2>&1 || after_step4; } \
  || { echo "mkrun $NAME: the build stopped (see $RH_LOG)" >&2; exit 1; }
rm -f "$P/.bionic/tmp/loaded-$WORLD_SID.state"; find "$P/.bionic/tmp" -maxdepth 1 -name "*$WORLD_SID*" -print -delete >> "$RH_LOG"
echo "built $NAME: $PLANREL at $(git -C "$P" rev-parse --short HEAD), builder $WORLD_SID" | tee -a "$RH_LOG"
