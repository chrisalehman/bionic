---
governing-skill: agent-skills:documentation-and-adrs
sdlc-step: 3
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
# ADR-102 — A budget counts its own kind

## Status

**Proposed** (Step 7, 2026-12-02). Drafted with the plan of wave 56 on 2026-12-01, from its decisions D41 to D44, on the person's ruling "D41: 1", before the build. Checked here against the head of the run after its last code landed, `0416498b`, and its reviews. It amends wave 55's D6 (ADR-096), under which the tests' ceiling only moved down. All four parts were built. The plan's estimate of the proof's growth was a third of what the rows wrote, the person approved the growth twice more, and the tests' count ends higher than the last release's, not lower. Each is stated under Consequences.

## Context

The release check holds two sizes: the shell text under the tests folder, and the shell text everywhere else. After 2.5.0 the tests stood exactly at their ceiling. Wave 56 adds tests for 59 criteria, about 22,000 characters, and the dead test text found to cut came to 7,745.

Three ways to find the room were put to the person: take the timing tool out of the tree, move the measuring tools out of the tests folder, or raise the ceiling. The person asked for the design from first principles. Looked at that way the three are one act: each lets the proof grow by the same amount and differs only in where the growth is hidden.

Two faults sat under the question. The count read a file's kind from one folder name, so text that only this repository runs was counted as tests or as the product by where it happened to sit: 23,540 characters of measuring tools that no test runs were held against the proof. And a ceiling that only falls gives a release that adds proven behaviour no honest way to grow its proof, so growth arrives as an accounting move.

## Decision

A budget counts only its own subject, and it moves only in the open.

1. **Three kinds of text, three counts.** The product is what runs on a user's machine. The proof is what the runner runs and what a suite loads. The workshop is what only this repository runs to measure, build and judge itself. A file is one kind, read from the folder it lives in.
2. **The workshop has a folder.** The three measuring tools move to it now. The renderer and the release check move when a row touches them.
3. **A count ends a release no larger than it began, unless the plan states the growth and the person approves it on the plan card.** A row states what it adds and removes of each kind, the card sums them, and the release check holds a kind at the last release's count plus the net the approved plan states.
4. **Dead test text is refused by a check.** A function defined in the tests that no line calls does not ship.

## Consequences

- **The count reads three kinds** (T49). `release-check.sh --count` prints the tests, the code, the executable code, the comments and the workshop. The check holds the tests and the workshop each at the last release's count plus the net the approved plan states, read by `card.sh size-net`, and the plan card prints a line for each kind. No ceiling was moved by hand: `tests/lib/size.ceiling` still states 2.5.0's counts.
- **The workshop has a folder** (T48). The timing tool, the stripper and the landing drill moved to `tools/`, 23,356 characters by the check's count, and every path that names them moved too. The renderer and the release check stayed where they were.
- **The estimate was a third of what the rows wrote.** The plan stated about 22,160 characters of tests added and a net growth of about 14,400. The rows' tests came to about three times their estimates, so the person approved a net growth of 30,000 measured from the rows' own cells (D45), then 1,000 more for the turn end's fix (D49), and with the rebuild of what is owed allowed 3,000 over the first 30,000 in all, D49's 1,000 among them (D50): 33,000. At `05822220`, the head after the last change landed, the tests count 2,659,905 against a ceiling of 2,659,912, 7 characters of room, and 32,993 more than 2.5.0's 2,626,912. Counted without the 23,540 that moved to the workshop, the proof grew by about 56,500. **The stated number did not fall**, as this record expected; it rose by the growth the person approved on the plan.
- **The workshop sits at its ceiling.** 23,356 of 23,356, because its ceiling is the move the plan states. Any later growth in `tools/` is refused unless a plan states it.
- **Dead test text is refused** (T50). The release check names a function defined in the tests that no line calls. One that was already uncalled at the base of the range passes, so a fixture's partial copy of the test library is not refused.
- **The release's own check judged from the middle of the run.** The person ruled that this release's check judges every landing from `5017451a` on (D45), and from T57's landing on once it held the new log types (D47). Before that, 2.5.0's check counted the moved tools as code, which is why the move waited on the removal.
- The growth of the proof is sized before a row lands and approved at a stop that already exists, and it was approved again at two later stops when the sizes moved.
- Wave 55's rule that the tests' ceiling only moves down becomes: it moves down, or up by growth approved on a plan card.
- The typed room for the code stays as it is. None was named in this release: the executable code ends at 1,902,621, 18,677 under 2.5.0's 1,921,298.

## Alternatives rejected

- **Take the timing tool out of the tree.** The smallest act. The next release meets the same wall.
- **Move the tools and keep two counts.** The tools would be held against the product, which they are not part of.
- **Raise the tests' ceiling.** It gives up the rule and says nothing about what the growth is for.
- **Derive a file's kind from what loads it.** It needs a map of which files a suite reads, ruled out in wave 40 and wave 55.
