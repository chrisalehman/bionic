---
governing-skill: agent-skills:documentation-and-adrs
sdlc-step: 2
epic: epic-23-bionic-tech-debt
wave: wave-55-cheap-proof-your-calls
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
status: Proposed (Step 7, 2026-12-01)
created: 2026-11-29
---
# ADR-093 — Proof is scheduled and recorded

## Status

**Proposed** (Step 7, 2026-12-01). Drafted with the spec of wave 55 on 2026-11-29, from its decisions D1, D2, D14, D15 and D17 to D22 and D39, before the build. Checked here against the settled head of the run, `50c55515`, and its reviews. It supersedes the section "The pass starts itself" of ADR-074 and that record's rule for what admits the merge, and it amends ADR-085: a whole-run point and the end-of-build whole run are one concept.

The run that built this was not driven by it. The switch to a pinned copy of the scheduler's fix (D53) was prepared and never made, so the installed 2.4.0 drove the run to its end. Its whole runs were placed by the plan, but the old tick started some of them, and the regression at the settled head kept no per-suite seconds (`record/wave-55-cheap-proof-your-calls/T96.md`). The decision is proved by its suites and the walk, not by the run that built it.

## Context

A whole regression run was started by the scheduler, at any head where code had moved and no writer was open. The person ruled that this is a judgment call and not a tool's decision, after a run nobody asked for took the machine for 27 minutes at a head whose proof they had already settled. That settlement lived in a handoff, where no gate could read it, so the advance to Step 7 refused it. A whole run cost 50 minutes, so it ran once, at the end, and ten reds surfaced together in 2.4.0.

Wave 40 measured that the reach of any change is the whole suite, and the person had the index from tests to files deleted then. The research of this wave found the same: 73 of 145 suites go through one entry point that loads about twenty libraries.

## Decision

The plan schedules the proof, the record holds it, and the scheduler only reads it.

- A plan names every whole run the release owes as rows of its Tasks table: one after each family of rows, and one after the last build row. `units_whole_runs` lists them as one list, and the plan card draws them in a `Whole runs` block. The header key `unplanned-runs:` names the budget of unplanned whole runs, 1 when it is absent. Approving the plan authorises both.
- The tick and the watcher start no whole run. At a head where a planned run is due, the tick prints `DUE <row>` once. The orchestrator starts the run with `session-poker.sh regression-run --detach --for <row>`, and the run line records the row it answers as `answers=<row>`.
- An unplanned whole run inside the budget is the orchestrator's call: `--unplanned '<reason>'`, with the reason and the count on its run line. Past the budget, and for dropping a planned run, the person's typed words are required.
- One function answers what proves a head: `proof_head` in `payload/scripts/lib/proof.sh`. It names the whole runs and their heads, each landing since with the suites it ran, and the state. The advance to Step 7, the release card, the close, the suite door and a decision put to the person all read that one answer.
- The tool keeps no map from files to suites. A landing runs the test written for its change and the suites its brief names. A red that a whole run finds is bisected by `line_whole_red`. It runs the red suite alone at the last green whole run and over each landing since, and the row it names gets the fix. A red that also fails at the last green run's head is standing and is charged to no row.
- The release card shows the head's proof. The person's approval of the release writes the settlement, with the runs it rests on (`proof_settled`), and is their word for the merge. At a settled head, the suite door refuses a run that nothing owes.

## Consequences

- A run driven by this release starts no whole run of its own accord. Every one is a row of an approved plan or a recorded reason inside an approved budget.
- A head proved by a whole run and later landings green on their own suites passes Step 7 and, on the person's approval of the release, the merge. ADR-074's rule that green means the whole suite ran at this head no longer gates either. The person ruled this "for now": once a whole run is cheap, a run at the head itself is the simpler rule, and a plan can schedule it.
- With no map, a landing can leave a red on a suite its brief did not name. The next planned whole run finds it, not the landing. That is how this run went. The run after the hold went found 29 red suites, most of them suites that wrote a run's log by hand, and the run after the fixes found two more. Each was born as its own fix row.
- The whole run did not get cheap by making its suites cheaper. The regression at the settled head took 1,155 seconds for 76 suites. The timed baseline took 2,605 seconds for 145, and its target is 900. The 73 suites that ran in both took 14,287 seconds of the baseline's work, while the 76 at the head took 17,005. The wall fell because suites were deleted.
- Once a head's proof is settled, a suite run that nothing owes is refused. A reviewer's note that something was not run again reaches the person as a note beside what did run.

## Alternatives rejected

- A map from files to suites kept by the tool: it would have found three of the eight reds of 2.4.0 one step sooner, on an unverified assumption, and it rebuilds what the person deleted in wave 40.
- Proof as an incremental build, each suite stale or fresh by what it reads: general, and only as sound as the record of reads in a shell codebase where suites load most of the tool.
- A standing order to hold the scheduler: an order stops every suite, landings included.
- The orchestrator starting whole runs on its own judgment with no budget: it spends most of an hour of the machine unasked.
