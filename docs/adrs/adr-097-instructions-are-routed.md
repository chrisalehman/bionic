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
# ADR-097 — Instructions are routed

## Status

**Proposed** (Step 7, 2026-12-01). Drafted with the spec of wave 55 on 2026-11-29, from its decisions D16, D40 and D41, before the build. Checked here against the settled head of the run, `50c55515`, and its reviews. The person's ruling D55 added one timing rule for the check of typed words during the build, and it is named under Decision.

## Context

Wave 54 ended with six standing instructions from the person written nowhere a new session reads. One of them, the account for GitHub writes, was broken three times in one session. The first design offered was a file the tool owns in the project. The person asked for the design that gets this right once.

A standing instruction is lost because it is kept as a sentence in a place agents must remember to read. A file owned by the tool is one more such place, and only sessions that invoke the tool would read it. The person's own instruction file loads in every session of every project; in this session it was found in the transcripts of three of three dispatched agents. Its one gap is that it is read at session start, so an instruction given mid-run does not reach agents dispatched afterwards.

Separately, an order and a ruling were recorded without a check that the person typed their words: an agent could give or lift an order, and a ruling whose words were not found was recorded as the orchestrator's.

## Decision

The tool stores no standing instructions. It captures each one and routes it to a home that already exists.

- Every standing instruction is one of three things, and the strongest home is preferred. Something a machine can enforce becomes a mechanism. Something about how the tool should behave is a requirement on the tool. Something about how agents should work with the person goes in the person's own instruction file.
- When the person gives one mid-run, `session-poker.sh instruct '<words>'` records it in their typed words as an event of the run. Every agent dispatched in that run from then on receives it at its start, whatever its agent type, and `resume` prints it. `instruct lift I<n> '<words>'` ends one.
- At the close each one is disposed of, as a deferral is: `instruct dispose I<n>` to a mechanism (a row), a requirement, or the person's own file on their approval with the exact lines shown. The close refuses to deliver while one has no disposal, and its check names each one.
- One check of typed words, `said_check` in `payload/scripts/lib/said.sh`, replaces the nine copies that were there. Every act recorded as the person's goes through it: approvals, rulings, orders and their lifting, waivers, instructions and the ending of a run. A miss refuses. The check has one timing rule (D55): the words must come after the instant of the ask they answer, and with no ask known, the whole prompt is read. The orchestrator's own ruling has its own form and is recorded as the orchestrator's.

## Consequences

- No instruction can sit in a handoff note: the close asks where each one lives.
- The run that built this gave no instruction through the verb; its log holds no `instruct` event. The capture, the push and the close's refusal are proved by their suites and by the walk, which recorded a typed sentence.
- Of wave 54's six, three are requirements this release builds, one is already the tool's rule, one becomes a mechanism the person sets (it touches credentials), and one belongs in the person's pull request template. The sixth the person withdrew.
- A reply typed on another device counts only if the platform marks its prompt as typed by a person. The build settled this before the check changed: the installed client marks a prompt from another device `origin.kind: human`, which the check already accepts, so nothing was widened.

## Alternatives rejected

- A file the tool owns in the project: a fourth place for a rule to live, unread by a session that never invokes the tool.
- A rules file in the repository: it is tracked, and would publish an account name.
- The person's file by hand with nothing built: the capture gap is why this recurs.
