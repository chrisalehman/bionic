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
# ADR-095 — A gate that cannot judge refuses

## Status

**Proposed** (Step 7, 2026-12-01). Drafted with the spec of wave 55 on 2026-11-29, from its decisions D3, D11, D23 to D25 and D30, before the build. Checked here against the settled head of the run, `50c55515`, and its reviews. The build measured a hole the deadline narrows and does not close; it is named under Consequences.

## Context

Three walls had no deadline of their own: the commit wall, the write wall and the turn-end check. The code said that a hook cut off at its registered limit lets the call through, and nobody had measured it. The commit wall starts 169 programs, which at 60 ms a start is about 13 seconds against a limit of ten.

A throwaway measured it on the platform version installed here (2.1.332), with a five-second limit. At the limit the platform signals the hook, waits about a second and a half, and runs the tool call with no verdict. That holds for a shell command and for a file write, and for a hook registered by a plugin. A refusal the hook makes after the signal is ignored. A slow turn-end check does not hold the turn. The model is shown an ordinary success; the only warning goes to the host program. The record is `record/wave-55-cheap-proof-your-calls/proto-hook-timeout.md`.

Separately, every wall exited 0 in silence when given empty or unparseable input, and when `jq` was missing; without `jq` the protection of the main branch passed everything.

## Decision

A gate that has not judged says so and refuses. Nothing it does at or after the platform's limit counts, so it refuses on its own clock.

- Every wall that can refuse arms its own deadline before the platform's limit, through one function, `bionic_deadline_arm` in `payload/scripts/lib/context.sh`. The dispatch wall and the stop guard already worked this way; the commit wall, the write wall and the turn-end check join them. The refusal says the wall ran out of time and to run again. The handler writes to the hook's own output, saved when the deadline is armed, because a trap runs under the redirections of the command it interrupts.
- Each wall's registered limit covers its counted program starts at 60 ms a start plus the margin. The limit, the margin of 3 seconds and the cost of a start have one home, `payload/scripts/lib/ceilings.sh`, which the doctor and the check both read. The commit wall is registered at 14 seconds, which leaves an 11-second deadline for its 169 starts against a budget of 183.
- A turn end refused for time alone is refused once. The next is admitted with one `hand what=turn-end-unjudged` line on the bound run.
- In an engaged session a wall given nothing it can read, or missing `jq`, refuses and says what was missing. Whether a session is engaged is known without `jq`, from the session's own id. A session that is not engaged is never refused for any of this.
- A criterion still pending when the close delivers refuses the delivery by name.

## Consequences

- A wall that finishes its work after its own deadline but before the platform's limit now refuses, where before it passed. On a slow machine a commit can be refused for time and has to be run again; the raised limit makes that rare.
- **The deadline is checked only between commands.** One command that outlasts the platform's limit is still cut off by the platform, and the call it was judging runs unjudged. This was measured: a 200 KB commit command at a load of 15 to 18 on 18 cores took 19.5 seconds against the commit wall's registration of 14. The hole was there before this release. The deadline narrows it and does not close it.
- The suites that held each wall's program starts to its budget (speed-ceiling and speed-counts) were deleted in this release on the person's order. Nothing at the head now catches a wall whose starts outgrow its deadline. hook-timeout still drives the deadline and the turn end, and hooks-closed still drives the refusal of unreadable input.
- The test of the close refusing a pending criterion was deleted with its suite. That refusal stands in the code with no test at the head.

## Alternatives rejected

- A longer limit alone: a cut-off at the longer limit still passes unjudged.
- A refusal made when the platform's signal arrives: measured, and ignored by the platform.
- Refusing with the limit left at ten seconds: on a slow machine every commit is refused until the machine recovers.
- Cutting the commit wall's program starts to fit ten seconds: that is the speed target the person carried to the release after this one.
