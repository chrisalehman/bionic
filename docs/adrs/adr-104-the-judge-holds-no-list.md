---
governing-skill: agent-skills:documentation-and-adrs
sdlc-step: 7
epic: epic-23-bionic-tech-debt
wave: wave-57-own-rules-flat-cost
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
status: Proposed (Step 7, 2026-12-05)
created: 2026-12-05
---
# ADR-104 — The judge holds no list

## Status

**Proposed** (Step 7, 2026-12-05). Written at Step 7 of wave 57, as its spec named it, from decision D3, ruled "D3: 1" by the person after they asked for the design from first principles. Checked against `6b1cf255`, the head where the last build row landed and the one whole run passed; no fix row after it, to `938cf650`, the head after the last fix row landed, changes what it decides. Reviewed whole at `6b1cf255` (`critic-adversarial.md`, `critic-structure.md`, both flag) and in piece over `6b1cf255..22d96132` (`critic-adversarial-r2.md`, `critic-structure-r2.md`, both flag); the reviews of the range after `22d96132` are listed in the 2.7.0 entry's reviews section. It amends no record; it removes the cause of ADR-102's consequence that the release's own check could judge wave 56 only once it held the new log types. Built as decided. The new kind it was to prove live was admitted by the old judge, but no line of that kind was written by this run, and a changed check is still judged by the judge's own copy. Each is stated under Consequences.

## Context

The landing judges every commit with a release check pinned at a commit the person approved. That judge carried its own list of the kinds of line the run's log may hold. A row that added a kind was refused until the judge was moved to a commit that knew it, and each move was a stop for the person: in wave 56 the person ruled where the judge stood twice (D45, D47), the second time because it did not hold the new log types.

The obvious fix, having the judge source the judged commit's own library, runs that commit's code inside the judge. The judge exists so that what is judged does not decide its own verdict.

## Decision

The pinned judge carries no list of log kinds. It reads the judged commit's declaration as plain words under a strict grammar, runs none of that commit's code, and refuses when it cannot read the declaration. The rule itself stays pinned.

1. **The declaration is text.** The kinds are the words of `LOG_TYPES` in the judged tree's `payload/scripts/lib/log.sh`, read by awk.
2. **The grammar is strict.** A line at column 0 that is `LOG_TYPES="<words>"` sets the kinds, and `LOG_TYPES="${LOG_TYPES}<words>"` adds to them. The variable may be expanded anywhere. Any other use of the name on a line that is not a comment, a missing file or an empty set refuses with exit 2.
3. **The judge moves once.** The row that built this landed first and alone, the judge was moved to it as a planned act the person approved with the plan, and no later kind needed a move.

## Consequences

- **Built as decided** (T1). `payload/scripts/one-reader-check.sh` reads the declaration with awk and sources nothing from the judged tree. Its cases add a kind, write an undeclared one, drop one the judge declares, and try each shape the grammar refuses; a planted line that would leave a mark if run leaves none.
- **The checks' own fragments carry the tree's declaration.** The lint judges a fragment that holds only the changed files, and a fragment with no `lib/log.sh` was refused as unreadable, so every landing that touched a hook was returned until the fragments carried the tree's own file (T1).
- **The new kind was admitted by a judge that does not know it.** T3 added the `overrun` kind. The judge, at T1's commit, does not list it, and T3 published under it. That is the proof REQ-5 asks for. The spec expected a written `overrun` line to be the live proof; the run's log holds none, because the installed 2.6.0 drove this run and writes none (ADR-103).
- **Known limit: only the text of `lib/log.sh` is read.** Another file could change `LOG_TYPES` while the tool runs. Such a writer passes the judge and fails when it writes, the same exposure the judge had when it sourced its own list.
- **A changed check is judged by the judge's copy.** A row that sharpened the one-reader check was refused by the judge's older copy, and the rules this wave added to the release check did not govern this wave's own landings. That is the pin working as meant; the new rules govern from the next release's judge.
- **The judge's commit carries an author a test invented.** It is one of nine commits of this wave written while a fixture's name sat in the repository's shared config. The person ruled that history stays (D29); ADR-108 records the cause and its removal.

## Alternatives rejected

- **The judge sources the judged commit's library.** It runs the judged commit's code inside the judge.
- **A new kind of log line for each mechanism.** Each would wait on a move of the judge. Existing kinds (`approval`, `hand`, keys on `dispatch`) carried every mechanism but the overrun line.
- **Move the judge whenever a kind is added.** It is the stop this record removes.
