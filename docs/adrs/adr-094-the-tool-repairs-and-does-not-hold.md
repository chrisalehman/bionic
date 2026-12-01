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
# ADR-094 — The tool repairs, it does not hold

## Status

**Proposed** (Step 7, 2026-12-01). Drafted with the spec of wave 55 on 2026-11-29, from its decisions D4, D12 and D26 to D29, before the build. Checked here against the settled head of the run, `50c55515`, and its reviews. It supersedes ADR-090, "The seal keeps what was vouched". The build narrowed one decision, D27, and that change is named under Decision.

## Context

A run is two plain files, its plan and its log, and the tool is shell scripts in the agent's own shell with the agent's own rights. Nothing can stop either file being changed outside the tool. The seal detected a change afterwards and held the run until the person ruled. ADR-090 called it a trail and not a lock.

The hold stopped the last three runs six times. The person accepted all six, after waits from under a minute to eleven hours. Two causes are on record: an orchestrator editing one sentence of the plan from the shell, and the tool's own lines failing its own check. The agent may already change the plan through the edit tool with no stop, so the hold on a plan change guarded the route and not the authority. The hold read only a commit and a plain merge, and each release found new ways past it.

## Decision

A run changed outside the tool is not held for the person. The tool judges, ignores or repairs each kind of change, and reports it.

- A plan's Tasks table and the rest of its shape are judged from disk at every gate, whatever route wrote it. A plan in shape stops nothing. A plan out of shape, or gone, refuses the tool's acts by name until it is put right, and no ruling is asked. **Narrowed in the build:** the header's rules (the header fault, the missing flags, the goal rule) are applied by the write hook alone, not at the gates. Twelve of the sixteen suites that drive the commit gate hand-make a header that lacks a flag the write hook requires, so a header put out of shape from the shell is not refused at a gate.
- The tool keeps its own copy of the log, at `<common git dir>/bionic-seal/<record>.<sum>.log`, and writes each line there first, then to the log. A line is the tool's when it is in the copy. `log_mend` runs where the readers start. If the log differs from the copy, the mend makes it the copy again and moves the lines the copy lacks to `run.log.hand`. It then writes one `hand what=log-mend` line. A line the tool did not write is never read as a fact. The keyed tag, the key and the seal's record are gone.
- The text of the plan is kept at each approval, as `<plan>.<sum>.approved` beside the copy. The release card compares it with the plan as it stands, row by row (`plan since its approval: T2 changed · T9 added · T3 dropped`), beside every hand act of the run.
- `session-poker.sh bypass '<what was done>' --why '<reason>'` declares a bypass of the tool and records what was done and why.
- The hold, its ask and the verbs `accept` and `abandon` are gone; both verbs now answer that they are unknown. Ending an open run early keeps a verb of its own, `end '<their words>'`, on words the person typed. That was `abandon`'s second job and has nothing to do with a changed run.

## Consequences

- No run stops for a change the tool can settle. The person sees every change at the release card, which is a stop they already have, and everything before it is on the working branch and can be undone.
- The design expected about 26,600 characters of executable code to go and about 6,800 to be added. The family's net was a removal of 9,563, against the 19,069 it was budgeted to remove (`record/wave-55-cheap-proof-your-calls/research-size-room.md`).
- The two merges that slipped the hold, the refusal that named a commit for a held merge, and the landing that ran the release check every second while held all went with the hold.
- The copy can be read by the same account. This is still a trail and not a lock.
- Suites that wrote a run's log by hand after the tool's copy existed had their lines moved aside by the mend. The whole run after the hold found 29 red suites with 212 failing rows. Most of them now vouch their hand writes through the seal fixture, or drop the copy with the log. Each case had to be fixed in its suite.
- Nothing at the head shows a changed or dropped row on the release card. The walk showed `plan since its approval: T4 added`, and the suite that held the other two kinds was deleted in this release.

## Alternatives rejected

- A hold by effect, checked where the branch moves: it perfects a stop whose answer has never been no.
- A longer list of held commands: the same chase with more spellings.
- A true lock, with the record written by a separate process the agent's shell cannot reach: the purer answer, and a different architecture for the whole tool. It is written up as an idea for a later release.
- Keeping the keyed tag and filtering every reader on it: the mend needs the copy in any case, and the copy alone answers whose line it is.
