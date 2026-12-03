---
governing-skill: agent-skills:documentation-and-adrs
sdlc-step: 2
epic: epic-23-bionic-tech-debt
wave: wave-56-a-release-converges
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
status: Proposed (Step 7, 2026-12-02)
created: 2026-12-01
---
# ADR-099 — Work never waits for a check

## Status

**Proposed** (Step 7, 2026-12-02). Drafted with the spec of wave 56 on 2026-12-01, from its decisions D7 and D24 to D28, before the build. Checked here against the head of the run after its last code landed, `0416498b`, and its reviews. All six parts were built. The plan card first set its peak against a declared writer count, and was changed after the reviews to set it against the machine's room. This run's log holds no room event, so the narrow minutes it was meant to count are not known. Both are stated under Consequences.

## Context

The person reported that when they ask whether a run is at its safe width, the answer is no about four times in five, and the orchestrator then reorders a row or splits one. Wave 55's record agrees (record/wave-56-a-release-converges/design-width.md). Of 2,088 build minutes, 699 had fewer than five writers running while rows waited and none was ready. The cause was the plan's shape: 26 waits on a whole run made the approved plan 2,535 minutes long where 915 were needed.

Two things hid it. The plan card showed a peak width and no mean, so a plan that ran one row wide for most of its length looked wide. And when no row was ready the tick never asked the gate for room, so its line read full on an idle machine and nothing woke anyone.

A program cannot tell a forced dependency from an unforced one. On wave 55's plan, all 64 edges between rows that share no file were real reads of a tool or a library.

## Decision

Work does not wait for a check, and unused room is filled or explained.

1. **A wait on a whole run says why** (the person's D7). A build row with an edge to a whole-run point carries its reason in the row, or the plan card refuses to draw.
2. **Width has one function,** read by the plan card, the tick and the loop: the longest chain, the peak, the mean, each narrow stretch with the rows that hold it, and each edge's class.
3. **Room is read when no row is ready.**
4. **The loop asks.** After a whole interval with room, rows waiting and none ready, it wakes the orchestrator with the longest chain, the rows that wait only on a whole run and the rows large enough to split.
5. **An answer quiets the question** until a row lands or the room changes. A reorder and a split are recorded by the plan's own events; a reason is an event of its own.
6. **The report never calls an edge removable.** It names an edge with no shared file as a read to be written down.

## Consequences

- **The parts were built as decided.** `units_width` prints the chain, the peak, the mean, each narrow stretch with the rows that hold it, and each edge's class, plus one `implied` line for a row whose only waits are its kind's default (T14). It runs the same program as `units_chain`. The plan card reads it, and refuses a build row that waits on a whole run with no `· waits-run:` reason (T15). The fill asks the gate for room when no writer row is ready (T16). The tick reads its chain from that same program and prints the `WIDTH` line; a pass writes a `room` event when the room changes (T51). The loop wakes on `WIDTH` from the second pass in a row with room, not after a whole interval, and `width --why` quiets it until a row lands, a wait moves or the room changes (T17). The walk drove the refusal and the card by hand, and the question and its answer live.
- **The plan card sets the peak against the room.** As first built it set the peak against the writer count a plan declares (`parallel-budget` with a user or override source), never against what the gate would admit now, so a plan that declares no writers, the default and this run's own plan, printed `writers not declared`. The auditor refuted AC-18.1 on this; T64 had added a case for the declared arm and changed no code. On the person's ruling (D50), T70 reads the room from `fill_gate_width`, the function the tick reads, and the card prints `<peak> · room for <n> now`, adding `· <w> writers declared` only when the plan declares a count. Its case pins both lines on an empty gate store and fixed readings, and goes red when the room is set to the peak or the count is printed undeclared.
- **A pass's own room event made the next pass judge again.** The pass wrote a `room` event to the log, and the next pass read the moved log as a change and ran a whole tick. The whole run after the build found it red. T60 leaves the pass's own append out of that test while the log keeps its length, and reads the `room` and `width` events by field name through the one reader.
- **The tick and the room event can disagree.** The walk saw the tick print `IDLE 2 of 3 writer slots` beside a room event with `free=1` while a row was ready.
- **Narrow minutes are counted, and this run has none to count.** The situation report and the scorecard sum them from the `room` events (T33). This run was driven by the installed 2.5.0, whose tick writes no `room` event, so the scorecard reads `narrow not measured: the log holds no room event`. D3's fourth number, no row ready with room and nothing started, cannot be read for this release. The nearest figure is 50 minutes ready and unstarted, which does not ask whether there was room.
- This run's own plan put no build row behind a whole run, so the width rule was met by its plan and not tested by its loop.
- Plans get wider, so a red is found by a whole run that covers more rows and is traced to its landing by the bisect of 2.5.0.
- The judgment stays with the model: whether a row has an independent half, and whether a wait is caution or a ruling. The program supplies the facts and the question.

## Alternatives rejected

- **Flag every edge with no shared file as unforced.** Wrong 64 times in 64.
- **A scheduler that reorders the plan by itself.** It cannot make the judgments above. It is the end state ADR-098 names, and not this release.
- **A width question at every tick.** It would spend the orchestrator's context; the loop asks once per set of facts.
