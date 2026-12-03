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
# ADR-101 — Proof is earned once

## Status

**Proposed** (Step 7, 2026-12-02). Drafted with the spec of wave 56 on 2026-12-01, from its decisions D6 and D29 to D32, before the build. Checked here against the head of the run after its last code landed, `0416498b`, and its reviews. All five parts were built. Every landing of this run went through the installed 2.5.0's line, so none of the savings was exercised by the run itself. The void line on a row made ready had no test until a case was added after the reviews. Both are stated under Consequences.

## Context

Wave 55 repeated proof in four places (record/wave-56-a-release-converges/research-proof-once.md). Writers ran their landing suites and the landing ran them again. Whole runs were named due at heads the gate would have admitted, because the tick and the gate read two different readers. Whole runs were started that a row already open would make void. And 35 green landing runs, 192 minutes, were thrown away because the release check runs after the suites and refused the candidate.

The largest repeat is the first, and the person ruled at D6 that it stays: the landing is the check a writer does not control, and wave 28's rule that a landing never passes on a run the tool did not start stands. Reuse on the identical tree would also have reached only 32 of 134 such repeats.

## Decision

A result that stands is not earned again, and a check that can refuse in seconds refuses before one that costs minutes.

1. **The landing stays independent** (the person's D6). It reads only verdicts it wrote.
2. **Proof is keyed by the tree.** The landing skips a suite that has a green verdict at the candidate's tree, and writes a verdict that names the commit it rests on. Content that differs by a byte is another tree.
3. **Due asks the gate's reader.** The tick's due line, the verb's refusal and the step advance read one reader.
4. **The release check runs before the suites,** with the render of the release numbers that makes the commit it judges.
5. **A void run is named** when a row that writes what it reads is born or made ready. The refusal to start a whole run over an open row stands with no override.

## Consequences

- **Proof is keyed by the tree** (T27). The landing skips a suite whose green verdict stands at the candidate's tree, writes a verdict with `reused=<commit>`, and the landing report counts `reused=`. A landing can pass on an earlier result, and the record says which. Identical-tree reuse is small: it saves a suite on a rebuilt candidate of the same content. The repeat of a writer's run remains, by ruling.
- **Due asks the gate's reader** (T28). The tick's due line and the verb's refusal read the reader the step advance reads, so the tick stops naming whole runs the gate does not need. The verb's refusal of a covered head now reads as proved, and two pins of the old reading were rewritten (T59). The case of a head with no proof at all has no red of its own: its test passed before the change too (the auditor).
- **The check runs before the suites** (T29). The landing renders the release numbers and runs the release check for the batch's top candidate before the first suite, and the publish reuses that judgment. A candidate the check refuses costs seconds. The hand route has no batch and still judges at the publish. Because the numbers are rendered before the suites, the numbers a landing commits leave out that landing's own runs; the release check recomputes at the entry's own instant, so it stays consistent (the first adversarial review, finding 5, a note).
- **A void run is named** (T30). A birth by `task-add` or `start`, and a row made ready, that writes what an open whole run reads prints the `VOID` line with the verb that stops it. Both are tested. The ready was not at first: no suite drove `ready` beside an open whole run, and the auditor read AC-11.1 as unverifiable. On the person's ruling (D50), T71 added the case: a row made ready beside an open whole request prints the `VOID` line with the stop-run verb, and a row whose files the run does not read prints none. It was green at its base, so the code was right and only its proof was missing; with the `units_void` call removed it goes red. The gate's request for a whole run names no row, so a running point's run is named and judged as the regression's. The refusal to start a whole run over an open row stands with no override, and has its first test.
- **None of this was exercised by the run that built it.** The installed 2.5.0's line landed every row, and it runs the release check after the suites; the batch it refused on a log type not yet ruled (T33, T23 and T56) was refused there. Read with this release's code, the run's landing report counts `reused=0`.

## Alternatives rejected

- **A writer's run as the landing's proof.** Ruled out at D6.
- **Reuse by what a suite reads.** It needs a map from files to suites, ruled out in wave 40 and wave 55.
- **Hashing a tree with uncommitted files.** It writes objects on every run for no measured reuse.
- **A reason that overrides the start refusal.** It would weaken a guard that is right.
