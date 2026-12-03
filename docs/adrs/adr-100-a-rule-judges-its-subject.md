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
# ADR-100 — A rule judges its subject

## Status

**Proposed** (Step 7, 2026-12-02). Drafted with the spec of wave 56 on 2026-12-01, from its decisions D15 to D22, before the build. Checked here against the head of the run after its last code landed, `0416498b`, and its reviews. All eight parts were built. The resume line took a second row to run from any folder, the ruled fourth fix binds only short rulings to the time after the refusal, and a new kind of log event could not land in the commit that first writes it. Each is stated under Consequences.

## Context

Nine field reports (issues 77, 79, 80, 82, 83, 84, 86 and 87, and the refusal text of 87) are rules that refused correct work or offered work that could not be done. Read from the code at 2.5.0, each judged a stand-in for the thing it rules on (record/wave-56-a-release-converges/research-field-defects.md).

- The push wall read the branch of the folder the session was launched in, not of the tree the push runs in.
- The landing's time bar keyed a command by its first 60 characters, so half of a split command carried the whole's history.
- The farm-out wall classified each segment of a chain alone, so a path built from a variable set earlier in the call read as a suite.
- The archive took the plan's parent folder, which a flat task-scale plan does not have.
- The resume line named a command with no directory.
- A regression birth kept a test's name only when it looked like a shell suite.
- The schedule read every row in the plan's table, whether or not its birth was refused.

## Decision

A rule reads the thing it rules on. Where it cannot be sure what that is, it refuses.

1. The push wall reads the branch of the tree the command's git runs in, through the reader the commit gate already uses. Its refusal names a command that is admitted.
2. One key serves the time bar and the booked history: a readable prefix and the checksum of the whole command.
3. The farm-out wall classifies each segment with the assignments before it. A path it cannot resolve is not a suite. It offers a timeout only where a timeout admits.
4. The archive is given the plan, and moves a flat plan by its own name.
5. The resume line carries the tool's own path.
6. A test's name is kept as written.
7. **A row's birth is a recorded fact.** A row the approved plan lacks is part of the schedule only once its born event is in the log. A refused birth is an event with its reason, and the tick names the row.
8. A fourth fix on one file is born when the person's ruling is found typed after that refusal, and is stopped otherwise.

## Consequences

- **The push wall reads its tree** (T18). The reader of where a git command runs takes the subcommand, and the push wall reads that tree's branch. The walk fed it payloads by hand and made one real push from a feature-branch tree to a scratch remote; every push of the protected branch was refused, naming a push that is admitted. Two reads are still of a stand-in, both older than this release: a relative `git -C <sub> push` is placed by the shell's folder, and in a chain of two pushes only the first one's tree is read.
- **A protected branch is never pushed from any tree, in a session that has engaged the tool.** In a session that never engaged it, the walk saw every push admitted. That is the design of the walls, which step aside outside an engaged session, but the README says push protection is live in every project.
- **One key serves the bar and the history** (T19): the first 40 characters and the checksum of the whole command. Old time-bar history stops matching once, and a command starts with no bar.
- **An unknown path is no suite** (T20). The wall classifies each segment with the assignments before it. It offers a timeout only when running its short pass at that timeout admits the call, rather than by a list of command classes, since a class can still fail to wrap.
- **A flat plan is archived by its own name** (T21). It was shown by driving the close's own archive step, not by a whole close.
- **The resume line took two rows.** T22 printed the tool's own path, but the verb still found its project from the shell's folder, so the line failed when run from `/`. T56 made the verb find the project from the handoff file it is given.
- **A test's name is kept as written** (T24).
- **A refused birth is an event** (T23). Every refusal of `task-add` writes `unborn` with its reason; the scheduler drops a row with no born event, and the tick names it. A new event type could not land in the commit that first writes it, because the release check reads the ruled types from the judge's own copy; the person ruled a row of its own for the three new types first (D47, T57). This run wrote no `unborn` event, so a row added by hand was never put to the schedule here.
- **A ruled fourth fix is born with `task-add --ruled`** (T25). The words are checked against what the person typed, and the born event holds them. The check binds only a short quote to the time after the refusal: a quote of three words or more counts from any prompt, before the refusal too. That is the typed-words check's own contract, and no test covers the order (the auditor).
- The push wall and the fourth-fix rule got their first tests.

## Alternatives rejected

- **A wider prefix for the time bar.** Any prefix shorter than the command repeats the fault.
- **Skip a flat plan at the archive.** Smaller, and the plan would stay in the plans folder.
- **Refuse the row at the dispatch wall only.** It would still hold later rows and whole runs behind it; the fault is in the schedule's input.
