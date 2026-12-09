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
# ADR-096 — Each text has one job

## Status

**Proposed** (Step 7, 2026-12-01). Drafted with the spec of wave 55 on 2026-11-29, from its decisions D5, D6, D9, D13, D31 to D34 and D47 to D50, before the build. Checked here against the settled head of the run, `50c55515`, and its reviews. It amends ADR-092, "Two sizes and no copies", and turns ADR-068, "A test earns its place", into a ceiling. Of its five numbers, the release meets one, the tests' target, and meets it by the means this record rejected; it misses the other four. Each is stated under Consequences.

**Amended by** ADR-102 (Proposed 2026-12-02), which amends wave 55's D6 (ADR-096), under which the tests' ceiling only moved down.

## Context

The tool is 1,901,653 characters of executable code, 2,570,045 of comments and 5,589,266 of tests. Every row adds, and removal is nobody's row. Each fix leaves a paragraph about the bug it fixed and a test that pins it. The ceilings counted characters after the fact; none said what a comment or a test is for. Wave 54 measured 1,021,894 characters of comment paragraphs that narrate an earlier version. The tests were held by a ratio of 1.25 to the code, which lets them grow whenever the code grows.

The person's bet was that three quarters of the comments could go. A trial on the first 150 comment lines of each of the three largest files kept 38.6% of the text, where a third of the code needs 24.7% kept. No contract was lost, and everything dropped can be found in git. The sample was file headers and docblocks, where contracts are densest.

A whole run took 50 minutes. 16 of 145 suites make half the work, the costliest rebuild the same fixture worlds, and the file that orders a run's suites dates from 1.17.0, so eleven of the twenty costliest start last.

## Decision

Each kind of text has one job and a share of the whole, and a release ends no larger than it began.

- A comment states a contract or a reason that is true now. What changed, when and why lives in git and the decision records, so history in a comment is deleted and not rewritten. This holds for the code and for the tests.
- The comments are cut to that rule first, before any other row branches. The cut is proved by each file's text with its comments stripped being the same before and after. One stripper, `tools/strip.sh`, does the stripping and reads a heredoc's lines as data.
- The code's comments have a target of a third of the executable code. No contract is dropped to reach it; a miss lands with its numbers. The ceiling is then stated at what the cut reached and only moves down. At each landing, a code file that ends over a third may not end with a larger share of comments than it began with.
- The tests have a ceiling of their own in place of the ratio, with a target of 4,471,698 characters. A new test is paid for by removing one that earns less.
- The ceilings are stated in one tracked file that is not a script, `tests/lib/size.ceiling`. The check refuses a stated number above the last release's count.
- The executable code ends the release no larger than it began unless the person names room first, and the plan shows that its rows fit before any lands.
- A whole run has a target of 15 minutes on a quiet machine. Fixture worlds are built once a run and copied. The baseline run is timed first, on the same machine, and rewrites the order suites start in.

## Consequences

- **The comment cut ran and missed its target.** 48 rows cut the comments: a first cut file by file, then a second cut of the files that kept the most. They landed before the families branched. Comments fell from 2,570,045 to 689,630 at the settled head, 73% of them gone, and their share of executable code fell from 1.35 to 0.359. The target was 640,467, a third, so the cut missed by 49,163. The landing's comment lint over the whole tree still prints 52 lines. 25 of them are outside the exam the spec leaves alone, and some are real narration.
- **The comment ceiling rose once, at the release's last landing.** It was stated at 689,422 after the cut. Later landings grew the comments by about 200 characters, and no landing refused them, because v2.4.0's copy of the check judged each one and that copy holds no stated comment ceiling. The release's last landing restates the ceiling at its own count, 689,628. That number is under the last release's count, as the check requires, but above the one stated before. "Only moves down" held for every stated number except this one.
- **The tests met their target by deleting suites.** The rows that pruned tests left them at 4,492,000, 20,302 over. The last of those rows deleted eighteen suites on the person's ruling D59. The person then ordered 56 more suites deleted (`7e409303`). They were graded by the share of their bytes an earlier assessment judged worthless, 20% or more, with no new read of each. The tests stand at 2,679,825, under the target by 1,791,873. This is the alternative rejected below, "deleting suites until the tests' number is met", taken on the person's order. What it leaves with no test is listed in the 2.5.0 entry's Known limits.
- **The executable code ends larger than it began.** It ends at 1,921,391, 19,738 over v2.4.0 and inside the 20,000 of room the person named on D56. The rows that remove delivered about a third of the removal they were budgeted (`record/wave-55-cheap-proof-your-calls/research-size-room.md`). This is a miss of the rule that a release ends no larger, with the room named before the rows that took it landed.
- **The whole run missed 15 minutes.** The baseline took 2,605 seconds for 145 suites, and the regression at the settled head took 1,155 seconds for 76. The fall is the deleted suites; the suites that ran in both are no cheaper. Fixture worlds are built once and copied, except one builder in close-out-1 that is still called directly. The baseline was timed first and rewrote the order.
- The release check runs at the release's base, so the changed ceiling check binds from the release after. Its hermetic suite was deleted in this release. At this release, the proof is a hand run of the head's own copy against `v2.4.0`.
- A comment cut cannot change behaviour and cannot weaken a test, and its proof takes seconds a file. Two suites read comments as data and went red after the cut; both were fixed in a row of their own.

## Alternatives rejected

- Keeping the ratio of tests to code: it forgives growth and never asks for a deletion.
- No limit by size: time measures what a test costs to run, not what it costs to read and keep true.
- A third as a gate: it would be met by dropping contracts.
- Deleting suites until the tests' number is met: it buys a count with coverage. Rejected by this record, and done at the end of this release on the person's order. Its cost is stated above.
- Rewriting history comments: about a million characters of judged rewriting; deletion by kind needs no judgment about wording.
