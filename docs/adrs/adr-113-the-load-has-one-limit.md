---
governing-skill: agent-skills:documentation-and-adrs
sdlc-step: 7
epic: epic-23-bionic-tech-debt
wave: wave-58-full-width-proven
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
status: Proposed (Step 7, 2026-12-07)
created: 2026-12-07
---
# ADR-113 — The load has one limit

## Status

**Proposed** (Step 7, 2026-12-07). Written at Step 7 of wave 58 from the person's ruling D40 and the design's D40,
checked against `e435bc5df`. Reviewed whole at that head (`critic-adversarial-2.md`, `critic-structure-2.md`, both flag,
no S1 or S2).

- It **supersedes decision 5 of ADR-077**, "When the 5-minute load exceeds the share's cores and the room is closed,
  the run stands down its newest unlanded writer". That decision was the person's own ruling of 2026-11-06 for issue
  51. The person was told that D40 reverses it only after ruling D40 (orchestrator-notes 57).
- It **amends ADR-077's decision 1 on the promise**. A suite's promise is no longer its kept cores bounded by the room
  free, and an open writer is no longer held the fixed suite figure. Both are now in the unit of the limit (below).
  ADR-077's closed loop over the measured load, its fading promises, its processor limit and its share stand.

## Context

Two rules limited the load. The gate admitted a run by its promise, which counted a suite at the processor time it
used, about half or less of the load it adds. The tick stood down the newest writer when the 5-minute load passed the
share, and left that writer's admitted run going. In this run there were 21 load stand-downs, at loads of 16 to 26,
while the runs the gate had admitted summed to 2.2 to 7.7 promised cores; in 6 of them the stopped writer had no run
at all (`research-load-limit.md`, "Answer first"). A fit over 92 tick readings put an open writer with no run at about
0.29 points of load and an admitted run at about 1.23. Stopping a writer took about a third of a point off the load and
cost its session.

The person ruled D40 three times. First no cap on writers (2026-12-06T23:43Z). Then, after the tool started nine
writers and stopped five within thirteen minutes, a cap of four (2026-12-07T01:36Z). Then, after the measure above,
one limit on the load, at the gate, on test runs, in this release (2026-12-07T02:22Z; run log, `decisions` events).

## Decision

The gate is the one limit on the machine's load. Over the limit a test run waits and no writer starts; nothing stops a
writer for the load.

1. **The stand-down for the load is deleted.** `tick_load_standdown` and its call, `tick_load_held`, the decision arm
   that read the stood-down name, the re-owe of a writer stood down for load, `SCHED_GATE_LOAD`, and `LOAD` from the
   watcher's order of wake kinds and from the dispatch page's list of kinds (T82). The hold before them stays: admission
   and the room question already refuse over the limit, and the dispatch page says "Over the limit no writer is offered
   and a run waits its turn."
2. **A run is counted at the load it adds.** A suite's promise is its kept processor cores times a factor the gate
   learns at each run's end: the load one kept core of a run adds on this machine, the middle of the last 60 readings,
   at least 1 and at most 3, and 1 while none is kept. Admission and the room question read that one figure.
3. **The promise is whole beside a run.** While anything is admitted a run is promised its figure whole, never less
   because the room free is smaller. With nothing admitted its promise counts as no more than the room free, so a run
   alone never waits on its own promise.
4. **An open writer is held the middle of the kept costs** times the same factor, read where admission reads it, and the
   fixed suite figure only while no cost is kept.

## Consequences

- **The measure came first** (T83, AC-26.5). On the second half of this session's 418 load readings, with costs kept
  from earlier runs only, the factor learned as the gate learns it moved the promise's bias from +3.21 points of
  1-minute load to +0.14 and its mean absolute error from 3.36 to 2.51. The limit of that: R² is about 0.2, so most of
  the load's swing is in no run's figure, and the 90th percentile of the error stays near 5.8 points (T83.md).
- **A busy machine now holds work back and stops none.** Over the limit, no writer is offered and a run waits at the
  gate. A writer already at work keeps its session and its tree.
- **This run was not governed by it.** The run was driven by the installed 2.7.0, under which the cap of four writers
  stood and a stand-down for the load was answered by a hold (orchestrator-notes 57). The new rule is proved by its
  suites (stop.test.sh § LOAD, gate.test.sh § LOAD-COST).

## Alternatives rejected

- **A fixed cap on writers.** The person's second ruling; the machine's room, not a count, sets how much fits.
- **Limiting writers by feedback from the load, one start and one stop at a time.** Put to the person as a round of
  D40. A writer with no run adds little load, so stopping writers moves the load little.
- **The load share of each run** (T83, candidate a). No nearer the load than today's measure uncapped (mean absolute
  error 2.93 against 2.90) and seven times as unsteady within one suite.
