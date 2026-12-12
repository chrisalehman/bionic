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
# ADR-111 — An agent is read, not inferred

## Status

**Proposed** (Step 7, 2026-12-07). Written at Step 7 of wave 58 from the person's ruling D3 ("D3: 1") and the design's
D12 to D17, checked against `e435bc5df`. Reviewed whole at that head (`critic-adversarial-2.md`, `critic-structure-2.md`,
both flag, no S1 or S2).

It **amends ADR-105's decision 2**, "A quiet agent is an act": an agent silent past its notes' cadence no longer wakes
the session, and the quiet arm that read it is deleted. What remains of that decision is the phone: a taken act still
owed past the limit is sent once. ADR-105's other decisions stand, and a wake's key is still its act and the facts it
rests on.

**Amended by** ADR-117 (Proposed 2026-12-11), "A slot has one owner": the scheduler, the admission controller and the
turn-end hook count a freed slot through one function, `roster_slot_holders`, and a stop that was made frees the slot
whatever the last listing of agents says, so decision 3's freed slot no longer rests on a listing taken after the
stop; and a start whose brief states no time is refused, so decision 2 can name every agent once its time has passed.
The Decision below is as it was ruled; ADR-117 states what no longer holds.

## Context

The run that built this release was driven by 2.7.0, and 2.7.0's claim that the session is woken once per change of
facts and never for an agent at work failed (`claims-2.7.0.md`, claim 3). The patrol woke for `GONE? unread` before any
agent was dispatched, for agents already stopped, and for agents quiet past their cadence whose work was on disk. It
learned that a writer had stopped from the model's panel or from silence. The platform already reports a turn's end:
its stop event reached the tool, which wrote one marker per agent name and started no pass while a watcher lived
(`design-agent-facts.md`).

## Decision

An agent is read from the platform's events and its contract, never from how long it has written nothing.

1. **A turn's end is an event** (D12). The stop hook appends one `turn-end/v1` line a turn end (agent, row, met or
   unmet, time), and the watch hook, started by the same event, signals the live watcher, whose pass runs at once. An
   unmet end is owed once, keyed on the agent and that end.
2. **No pass reads silence** (D13). An agent is in its turn when it started and no turn end follows. It is named only
   when it stops undelivered or runs past its declared time. A plan with no task table owes no reading.
3. **Ready frees the slot** (D14). A writer whose row is open on the line and whose turn has ended is ordered stood
   down and no longer counted. A row that comes back with no writer goes back to pending, its tree kept, for a fresh
   writer.
4. **A stuck run names its debt** (D15). A run only the orchestrator can move wakes the session once, naming the
   regression and the reviews it owes, keyed on the head and that list.
5. **The watch stamps each pass and rests after a slow one** (D16). Each pass records its end and length; the doctor
   draws a watcher stopped whose last pass is older than three intervals; the loop sleeps the longer of the interval
   and its last pass.
6. **Width asks what can move** (D17). The width question is not asked while every waiting row waits only on the
   person.

## Consequences

- **What was built.** T35 read the stop event first: it fires at a teammate's turn end that is not its last and carries
  the parent session's id, on a sample of one; whether it fires at every later turn is not shown (T35.md). T36 writes
  the turn-end line through the marker's own writer, and `roster_turn_ends` is its one reader. T37's `watch_poke` sends
  the live watcher `SIGUSR1`. T38 deleted `row_quiet`, its arm, its wake and its words; the overdue arm now reaches
  every agent in its turn. T39: no task table, no reading. T40 stands down a queued writer whose turn has ended. T41
  sends a return with no writer to pending. T42 and T43 stamp the pass and rest after a slow one. T44 owes `STUCK`. T45
  asks width only for rows that can move. T46 counts a stand-down made before the person's reply.
- **An agent whose turn end is never written can sit unnamed** (`critic-adversarial-2.md`, finding 1). The overdue arm
  needs a duration the tick can parse. If the stop event does not fire, the sweeper's verdict gives no line, or the
  hook runs out of time, and the brief's duration does not parse, no pass names the agent and the run waits in silence.
  A teammate woken by a message after its turn end also reads as ended for its whole resumed turn. Making the declared
  time total, and stamping a resumed turn's start, is carried.
- **The slot is counted three ways** (`critic-structure-2.md`, finding 1; `critic-adversarial-2.md`, finding 4), and the
  walk met it live (walk.md, "The fill after a stand-down"). The tick leaves out a writer it has ordered stood down; the
  dispatch wall and the turn-end wall count it until a fresh reading of the agents panel shows it stopped, or its row
  lands. In p-fill, with TaskStop, then ListAgents, then the dispatch, the fill was admitted 3 min 34 s before the
  stopped writer's check ended. With TaskStop and the dispatch alone it was refused, and went out only once the stopped
  writer's row had landed, 4 min 01 s and 4 min 37 s after the refusal. Nothing the tool prints asks for that reading:
  dispatch.md:40 places the panel before the tick and dispatch.md:80 stops a met row "with no observation call first",
  and the refusal's "land or stand down an open row first" names a row already stood down. D14 holds in part (the spec's
  Corrections at Step 5). Rated S3 as the reviewer rated it; one count read by all three is carried as the first fix of
  the next release.
- **This run's own wakes are 2.7.0's.** The run was driven by the installed 2.7.0, so none of this governed its own
  wakes and stand-downs. The new behavior is proved by its suites (stop-orders, watch, watch-hook, watch-wake,
  doctor-patrol, session-poker-5, patrol-duties-gate) and by the walk (walk.md; T74.md), nested sessions on scratch
  projects whose set-up the walker repaired as T74.md lists; the fill after a stand-down ran a third round in a new
  session. In p-idle a writer ran one 25-minute step with a 15-minute note interval and a declared 45 minutes: for 22
  min 13 s, 7 minutes past its interval, no pass woke the session and no hook ran. In p-land, a run only its
  orchestrator could move woke once, at 12:23:35 local, with `STUCK` naming the owed regression and review, and then
  drew nothing for 16 minutes. In p-fill a writer that said ready was ordered stood down at its turn's end three times.
- **The stop guard, the stop check and `adopt` keep their own reads**, which D3 did not rule.

## Alternatives rejected

- **A better sign of a stall, such as a running command.** D3 ruled it out: it is still a guess.
- **Reading the panel for an idle writer.** Only the model refreshes the panel, which cost three calls for each
  stand-down in this run.
