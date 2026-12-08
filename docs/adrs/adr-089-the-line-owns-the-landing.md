---
governing-skill: agent-skills:documentation-and-adrs
sdlc-step: 2
epic: epic-23-bionic-tech-debt
wave: wave-54-fast-unstalled
intent: build
rigor: double
scale: wave
canonical_sdlc_version: 15
surface_type: cli-plugin
language: bash
has_ui: false
multi_agent: true
deploy_target: n/a
cleanup_on_finish: true
use_worktree: false
walk: required
design-interview: true
model_plan: orchestrator=claude-fable-5-2; implementor=sonnet-high; senior-implementor=opus-high; researcher=opus-high; test-runner=haiku-high; auditor=opus-high; critic=opus-high
status: Proposed (Step 7, 2026-11-29)
created: 2026-11-27
---
# ADR-089 — The line owns the landing

## Status

**Proposed** (Step 7, 2026-11-29). Drafted with the spec of wave 54 on 2026-11-27, from its decisions D4, D15, D16, D17, D18 and D19, before the build. Checked here against the settled head of the run, `78afdb44a0fe`, and its reviews.

**Amended by** ADR-109 (Proposed 2026-12-07), which supersedes the one drainer: the drain lock, the batch stacked into one candidate and the bisect over the stack's prefixes are gone, and each row lands on its own check. `ready` printing `QUEUED`, one predicate for a green verdict, and a return carrying its reason and log still hold. The Decision below is as it was ruled; ADR-109 states what no longer holds.

## Context

A landing lived exactly as long as its writer's `ready` call. The carrier was that call's own subshell, an entry counted as present only while that process lived, and every suite run stopped itself once the process was gone. Each row ran its own suites on its own candidate, and the gate gave room to one landing at a time. Wave 53's 92 landings were measured: 70% of all the minutes from ready to landed passed with no `ready` call alive, and of the time a landing was worked on, 43.5% was spent waiting while another row's landing ran. The person ruled that the landing work answers to that time ("D4: 1").

## Decision

Entering the line is the writer's, and carrying it is the line's.

- `ready` judges the tree, appends the entry, makes sure a drainer runs, prints `QUEUED <row> <commit>` and exits 0. `--within` is still accepted and bounds nothing.
- One drainer a line is started through the one detached start (`lib/detach.sh`), holds the line's drain lock, carries each batch under one lease at the gate, and exits when no entry is open. `ready` starts it, and the tick starts one when entries are open and none lives.
- A batch is the open entries in ready order, stacked into one candidate. A stalled entry is left out, and a row with a declared debt is proved alone, since its red cannot be told from another row's on the same suite. Each row's own checks run over its own range before any suite. The suites the rows' `Lands-on:` lines name run once on the top, through the project's door.
- A red is judged at the accepted head first, and a red that stands there is the branch's. A red that is not standing is bisected over the stack's prefixes, and the row it falls on is run once more: it is returned only when that run is red too, a red seen in two runs. The rest are stacked and proved again.
- A verdict is one line for one run and names its batch, commit and tree. One predicate (`lib/line.sh` `line_green`) says a verdict proves green: it reads green and the gate admitted its run.
- A return carries its reason and the drainer's log, and the tick says it once and wakes the watcher; the orchestrator messages the writer. A landing wakes nothing.

## Consequences

- A row lands with nobody holding a call open, and rows that wait together are proved together.
- A process outlives the call that started it. It is not one the model keeps: `ready` or the tick starts it, and it ends with the queue.
- A batch is red more often than a row, and a flaky suite can hold several rows at once.
- Every reader of the landing's record reads two shapes, because recorded runs are kept as fixtures.
- The landing report splits each landing's time into six parts that sum to its minutes, and its older fields are gone.
- Every test that drove `ready` to its landing moved with the change, since `ready` now returns before the landing.

## What the build taught

- **The release that brings the line cannot carry its own build.** This run was driven by the installed 2.3.0, so its rows landed through the older line and not the drainer. The time from ready to landed under the new line is not measured for this release; the next run's landing report is the reading.

## Alternatives rejected

- The watcher's pass as the carrier: a pass must end in three seconds.
- Whichever caller is alive carrying every entry: it leaves the time with no caller alive.
- Blame by the files a row changed: the index the person deleted in wave 40.
- Proving each row alone after a red: it restores the serial wait.
- One verdict a row a run: the count of runs would lie.
