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
# ADR-090 — The seal keeps what was vouched

## Status

**Proposed** (Step 7, 2026-11-29). Drafted with the spec of wave 54 on 2026-11-27, from its decisions D21, D22 and D23, before the build. Checked here against the settled head of the run, `78afdb44a0fe`, and its reviews. One decision was widened during the build, to hold a merge as it holds a commit; it is named under Decision.

## Context

The seal answers one question: did anything but the tool change this run's plan or log since the person last vouched for them. It answered by keeping a snapshot of the files as last observed and a latch that only the person's `accept` lowered. Every append rewrote the snapshot, so a line and its accounting were two acts. Wave 53 latched on 39 lines the tool itself wrote; the code allows three ways (a writer killed between its append and the reseal, a reseal that fails after the append, a lock taken from a live child) and none was proved. A plan put back to its sealed bytes stayed changed. An approval vouched for nothing, and its own line latched an earlier change. The hold fell on every commit, a writer's own included, while the landing and the step advance went through.

## Decision

The seal keeps what was vouched and never what it last observed.

- The record (`seal/v2`, in the repository's common git directory) holds the plan's vouched sum and the log's vouched length and sum. "Changed" is worked out from the files at each check and is not stored.
- Each log line carries `seal=<nonce>.<check>`, the sum of a key kept in the seal's home and the line, written in the line's own write. A line past the vouched length is the tool's when its tag holds and no earlier line carries the same tag.
- A Step card's ask records the plan's sum as drawn, and the approval vouches exactly that sum. A plan changed since its card refuses the approval. A plan write the write hook admitted, through the Write or Edit tool, is vouched for the plan alone.
- A commit is free only when it is the command's one commit, placed in a tree on a named branch that is not the working branch. Every other commit is held: one on the working branch, one the wall cannot place, and the close's dry commit wherever it is placed. A `git merge` is held the same way: one onto the working branch, or one the wall cannot place, is refused in the seal's words, and a writer's merge in its own tree is free. The merge was added during the build, after the adversarial review showed that a hand-typed merge onto the working branch walked past a hold that follows the branch.
- The landing's publish, the step advance, the publish and the close each read the seal, and one function (`lib/walls.sh` `wall_seal_held`) prints what is held and what still moves.

## Consequences

- A killed writer, a failed reseal and a stolen lock each leave an accounted line. A hand-written line is still caught.
- A plan back at its vouched sum reads clean and closes its own ask.
- The log's notes and the latch are removed.
- The record's format changes. A run sealed by 2.3.0 is vouched once as it is found, with one `hand what=seal` line in the log.
- The key is readable beside the seal. The seal is a trail, not a lock.
- A landing the seal holds keeps its place in the line and its lease at the gate, and runs the release check again about once a second until the person rules.
- Only `git merge` is held among the hand moves of the working branch. `git update-ref`, `git branch -f`, a local `push` or `fetch` to it, `pull`, `reset`, `rebase` and `cherry-pick` still pass under a changed seal, as does a merge reached through an alias or a subcommand split by quotes. A merge inside a command substitution (`$(...)` or backticks) is not read. Under a changed seal, a merge typed in a writer's tree in the same command that first switches that tree to the working branch is not held: the wall places the merge by the branch the tree was on before the command ran. A commit typed the same way is not held either. A merge onto the working branch is not held while the plan cannot be read: a commit in that state is refused by the gate, and nothing stands behind a merge. `git merge --abort` and `--quit` on the working branch are refused with the merge.

## Alternatives rejected

- A note written before each append, with the lock's true process id: it keeps the latch and a race in which the last writer wins.
- A tag with no key: any line of the right shape would pass.
- An approval that vouches whatever is on disk: the person would vouch for bytes they did not read.
- Holding every way to move a ref: `reset` is also how a person undoes a move while the ruling is open, and the ref-naming forms need a new reader of ref arguments.
