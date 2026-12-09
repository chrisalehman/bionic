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
# ADR-092 — Two sizes and no copies

## Status

**Proposed** (Step 7, 2026-11-29). Drafted with the spec of wave 54 on 2026-11-27, from its decisions D2, D3, D30, D31, D32 and D35, before the build. Checked here against the settled head of the run, `78afdb44a0fe`, and its reviews.

**Amended by** ADR-096 (Proposed 2026-12-01), which amends ADR-092, "Two sizes and no copies", and turns ADR-068, "A test earns its place", into a ceiling.

## Context

2.3.0 set out to make the code smaller and shipped it 39,529 characters larger. Its criterion summed only the rows that removed copies. The size research found that 35,108 of those characters were comment lines and that comments were more than half of what the count calls code, so a target on the one number can be met by cutting comments while the code grows. The person ruled for two numbers, each held at 2.3.0's level ("D2: 2"), spent as room at each landing ("D3: 3"), and added that no code may be duplicated in the wave without their approval.

## Decision

- The count classes each code-side character as executable or comment in its one pass, using the comment lint's lexer, and prints four numbers: tests, code, executable and comment, where code is the sum of the last two.
- At each landing the count is taken at the tip, its base and the release tag. A tip above its ceiling that also grows the number over its base is refused, each number alone. The comment ceiling is the release's own count; the executable ceiling is the release's count raised by the budget the person stated for the release (`SIZE_BUDGET` in `tests/lib/release-check.sh`, 15 in 1,000 over 2.3.0 for this release).
- A six-line window, or a printed message of 60 characters, whose sites rose from the base to the tip and stand at two or more is a copy the row added. It is named by its content (`copy:` and twelve hex of its text's hash), and it lands only on the person's typed `approve copy:<id>`.
- The same checks over the release tag to the head are the release-head checks.
- The release check that judges a landing is run from a fixed commit, the judge, which no landing it judges wrote, so the checks a row lands do not judge that row. The judge is moved by `check-from` on words the person typed. In this run their word was that moving it needs no approval of theirs, and it was moved three times, last to `09743edf`.

## Consequences

- Neither number can pay for the other, and a removal makes room that a later row spends.
- A copy that stood is never judged, and a moved block raises nothing.
- A row that edits the same line in both halves of a standing pair is judged: it wrote the text twice.
- A copy that shares no text with its original is not seen by the check; a reviewer finds it. The structure review found three at this release (two readers of the hooks' registered limits, the three seconds a hook keeps for its own work spelled in three places, and a hook's start budget no test pins between its two sites), and they stand as debts.
- The design estimated that the checks add about five seconds to each landing; it was not measured.

## Alternatives rejected

- A target on the whole count: comment cuts would pay for code.
- A rule on each row alone: it would have refused 46 of wave 53's 92 landings.
- The copy check inside the shipped copy check: it reads one tree, and this needs two and the run's log.
- Naming a copy by its two sites: they move with every landing above them.
