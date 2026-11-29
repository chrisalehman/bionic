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
# ADR-091 — A command has a budget

## Status

**Proposed** (Step 7, 2026-11-29). Drafted with the spec of wave 54 on 2026-11-27, from its decisions D5, D9, D10, D11 and D13, before the build. Checked here against the settled head of the run, `78afdb44a0fe`, its times and its reviews. The budget holds; the times it was meant to buy are not reached, and the person has not ruled on the misses.

## Context

Seven commands took between 5.53 and 15.58 seconds at 2.3.0 on wave 53's record, while loading the libraries alone took 0.08 seconds. A trace of the tick showed 1,556 programs started, 656 of them `awk`, the same facts of the run folded again 20 to 76 times in one command, and one loop run 43,374 times. Issues 64 and 68 found the cost growing with the run's length and the project's history, and the tool's own timed walls overrunning where a program start is slow. The 2.2.0 timing fixture, a real run's log kept on one machine, was lost. The person set three seconds for each command ("D5: 1") and a generated fixture ("D7: 1").

## Decision

A command's cost is a budget of program starts, not a function of the record.

- A command folds the log and the plan once into its hold, and every reader takes its facts from that file. A kept fold is read into the shell, answers a hot reader in a variable, resumes on the new tail when the log only grew, and is served only to a copy of the tool whose proof library sums the same.
- Each command the protocol times, and each hook with a registered limit, has a ceiling of programs started on the fixture, in one table that ships with the payload (`payload/scripts/lib/ceilings.sh`) and is held by one suite. Beside each command's line stands the design's number (300, 500 for `resume`, 40 for the watcher's kept pass); a hook's design number is its limit less 3 s, at 60 ms a start. A row that removes starts lowers its own line, a line is never raised to hide a miss, and a line above its design number is a named miss the suite prints with both numbers.
- The doctor multiplies each hook's line by what a program start costs on this machine and names each timed wall that would overrun.
- A command of a bound run walks no other plan, no other session's state and no finished run's log.
- The fixture is built by the tool's own event writers at any length, and no real run's record is in the repository.

## Consequences

- The commands are measured again on the generated fixture, and the 2.2.0 and 2.3.0 times are not a baseline for it.
- A later row that adds a program start to a command's path is refused by the suite.
- Three seconds was not reached. Of the eight time targets two are met (`ready` before its suites, 2.18 s, and the kept pass, 0.63 s) and six are missed: `resume` 7.20 s against 5, the release card 8.27, the watcher's cold pass 6.36, `tick` 5.66 and `sitrep` 3.49 against 3, at `ea9b19b7`, and the close's check 10.29 against 3, at `78afdb44`. Eight lines stand above their design numbers. A miss ships with its numbers.
- The commit wall's 169 starts at 60 ms are about 10.1 s, and with the 3 s of its own work about 13.1 s against its ten-second limit. A hook past its limit is cut off and the command it judged runs, so the wall fails open. The seal is compared first, before any costly read, so the walls after it are what a slow start lets through.

## What the build taught

- **The close's check and the checked advance are two commands.** The design's test row timed `speed.sh time check`, the checked advance (2.15 s), under the criterion that names the close's check; the evidence review found it, and the close's check, `speed.sh time close`, was timed at the settled head.
- **The protocol voids its second `ready` run every time.** The reset between runs meets a directory not empty, so a `ready` median needs two invocations. The cause was not traced.
- **A program start cost 2.30 to 4.95 ms across the batches,** against the 3 ms the targets assume; `resume` was timed again when the start read high, and missed both times.

## Alternatives rejected

- Trimming each command's largest costs: the cost still grows with the run.
- A real record as the fixture, scrubbed or whole: the repository is public.
- Driving the tool's verbs to build the fixture: too slow to build in a suite.
