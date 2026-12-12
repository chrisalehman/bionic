---
governing-skill: agent-skills:documentation-and-adrs
sdlc-step: 7
epic: epic-23-bionic-tech-debt
wave: wave-58-full-width-proven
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
status: Proposed (Step 7, 2026-12-07)
created: 2026-12-07
---
# ADR-109 — A row lands on its own check

## Status

**Proposed** (Step 7, 2026-12-07). Written at Step 7 of wave 58 from the person's ruling D2 ("D2: 1") and the design's
D7 to D11, checked against `e435bc5df`, the head after the fix rows T90 and T91. Reviewed whole at that head
(`critic-adversarial-2.md`, `critic-structure-2.md`, both flag, no S1 or S2).

- It **supersedes ADR-089's one drainer**: the drainer and its drain lock, the batch stacked into one candidate, and
  the bisect over the stack's prefixes are gone. What ADR-089 says of `ready` printing `QUEUED` and returning, of one
  predicate for a green verdict, and of a return carrying its reason and log still holds.
- It **amends ADR-045's decision 3**, "Order is a property of the result". Rows are no longer accepted strictly in order,
  and a copy built on an older head may land when nothing that landed since changed a file the row changes. A landing
  is still a sealed copy made in a tree the tool owns (decision 1), and publishing is still serial under one lock
  (decision 6).
- It **amends ADR-060's width rule**: the gate no longer answers width to the oldest landing first and zero to the
  younger ones. Each runner is answered by the room there is. The gate stays the one owner of capacity.

**Amended by** ADR-114 (Proposed 2026-12-11), "A landing runs its own tests": a row's check runs the suites its own
commits add or change against its base, not the brief's `Lands-on:` list, which is deleted with the roster's
`lands_on=` field and `amend --lands`; and a red counts as one the branch already carries only when the row's log holds
at least one `FAIL: ` line and every one of them is in the head's log. The Decision below is as it was ruled; ADR-114
states what no longer holds.

## Context

In wave 57 a landing's wait was mostly the queue. Of 12,846 landing-minutes over 73 landings, 61 % was time a row sat
queued before a batch took it, and 898 minutes of the narrow time fell with a row queued and room on the machine
(`record/wave-58-full-width-proven/research-landing-wait.md`, "The answer"). 2.7.0's own landing numbers read a
median of 46.3 minutes from ready to landed and a 75th percentile of 307.8 (CHANGELOG 2.7.0, "The landing numbers"),
with up to 14 rows queued behind one line.

The queue was built, not needed. One drainer took the open rows in batches, stacked their candidates and accepted them
in order, so a row waited behind every row ahead of it, and a red anywhere in a batch returned or held the batch while a
bisect ran. Git needs none of that: only the move of the working branch is serial
(`record/wave-58-full-width-proven/design-landing-line.md`).

## Decision

A landing waits only on its own check.

1. **One check per row** (D7). `ready` starts that row's own check under a lock of its own: a candidate built on the
   head in a landing tree from the pool, the row's checks, the release judgment, and each suite through the gate. The
   batch, the stack, the order of acceptance, the drain lock and the gate's rule for the oldest landing are deleted.
2. **A verdict stands by its files** (D8). At publish, under the lock that already makes the branch's move serial: if
   the head is the candidate's base, the branch moves. If not, the files changed from that base to the head are compared
   with the row's files. With none shared the candidate is rebuilt on the head, its green verdicts are recorded again
   with `carried=` naming the commit they were proved at, and the branch moves. With one shared, the row is rebuilt
   and checked again, alone.
3. **A red returns its own row** (D9). A red is judged against the head's run, as before. A new red is run once more and
   returns the row on a second red. A suite with no result twice stalls its own row. Any other failure returns its own
   row. The landing no longer calls the bisect.
4. **The wait is kept per attempt** (D10). One record a landing attempt holds what four parts need: queued, at the
   gate, suites and rework. Each verdict carries `starts=`, the milliseconds twenty program starts took when the run
   began.
5. **A stopped check is named** (D11). A check that cannot record its row's return leaves a `stopped:` line in the
   row's check log; the tick starts no check for that row at that commit and owes one `NOT-LANDED` wake.

## Consequences

- **What was built** (T20 to T28). `line_check` is the check of one row (T20, `payload/scripts/lib/line.sh`);
  `_line_restand` and `_line_stands` decide whether a verdict stands (T21); the gate's width awk ranks no landing (T22);
  `ready` starts the check, and the tick's `tick_check_revive` restarts one that died (T23); the second run is
  `_line_once`, the same run the head's judgment makes (T24); `_line_check_stopped` and the `NOT-LANDED` owe (T26); the
  landing report's four parts and the suites that held the room (T27); `starts=` on each verdict (T28). T25 deleted
  the drainer, the batch and `spawn-worktree.sh drain`: 13,692 bytes of code (T25.md). Old logs that hold `batch`,
  `drain` and `carry` lines are still read by the report.
- **Rows that land side by side are no longer proved together.** This is the risk D8 accepts. Two rows that share no
  file each land on a check that never saw the other, so a break that needs both reaches the working branch.
  - The spec said such a break "is caught at the next whole run, where the existing bisect over landings names the
    row". That is not true as built (`critic-adversarial-2.md`, finding 2). `line_whole_red` runs only on a whole run that
    is not a checkpoint run (hooks/poker/proof.sh, the `else` of `[ -n "$FR_POINT" ]`), and it takes its landings from
    those past an earlier regression proof of the plan. At a wave's first regression run there are none, so it names
    no row.
  - This run shows it. T87 changed the kept state's key, which broke two cases of proof-at-head that were not among
    T87's suites; the break was found only by the whole run at `a295dfea9` (T72), which held no `whole=` verdict. Both
    of that run's reds were traced to their landings by hand (T72.md), and fix rows T88 and T89 mended them.
  - What catches it today: the next whole run of every suite, at a checkpoint row or at Step 5. It finds the red suite.
    The orchestrator then traces it to a landing by hand, and a fix row mends it. How soon depends on where the plan
    puts its checkpoint rows. Making the bisect name the row at a checkpoint run and at a first regression run is
    carried (finding 2). At this release's head no whole run came after the four rows that landed after `a295dfea9`
    (T88 to T91); they changed only tests and the speed tool, and each landed on its own suites (T72.md, `unrun:`).
- **Rows that share a file land one after the other.** The second is checked again on the new head. A plan whose rows
  side by side edit the same files gains little; the plan's `Files:` cells keep such rows apart at dispatch.
- **Proved by its suites, and by the walk at small scale.** This run was driven by the installed 2.7.0, so its queue
  landings went through 2.7.0's batched line: 70 at T73's reading (T73.md §8), 73 in the 2.8.0 entry's landing numbers
  at `70a61dfe9`. The new line is proved by its suites (landing-line-1, -2 and -3, gate, session-poker-5, door-landing)
  and by the walk (walk.md; T74.md), which ran the tool from the checkout at `e435bc5df` in nested sessions on scratch
  projects inside this repository's `.bionic` folder, with its scratch set-up repaired by the walker as T74.md lists, so
  p-land's landings ran a second time after the walker repaired its suite runner. On p-land five rows said ready within
  six seconds and each was checked in its own tree; T1 landed while the four other checks ran, T5 and T2 carried their
  verdicts onto the new base, and T3, which shares `list.txt` with T1, was checked again on top of T1 before it landed.
  On p-red a row whose own change failed its suite was returned on a second red (`ev=returned row=T3 why=red`) and two
  other rows landed; no green check overlapped the red one, so a red check running beside landings was seen only in
  p-land's T4, which was judged standing (below).
- **A dead suite stalls its row; one narrower case remains.** A suite that dies before printing its tally reads `none`
  twice and stalls its own row (T91, case dd1). The tally test matches any tally-shaped line in the log, so a suite that
  prints another suite's tally and then dies reads red and can be judged standing (`critic-adversarial-2.md`, finding 8;
  older than this release). None of this run's 163 landing logs holds more than one tally-shaped line.
- **A red whose check log adds no `FAIL: ` line over the head's stands, and only the check log says so**
  (`research-walk-observations.md`, question 2; older than this release, carried). `_line_red_owner` calls a red
  standing when the head is red too and the candidate's log adds no line beginning `FAIL: ` over the head's
  (line.sh:2227, 2343-2346), so a check log with none stands against any red head, whatever either log says. The walk's
  p-land row T4 landed so, `cause=environment` (walk.md). After the `standing` event, only the check log, the tick's one
  note and the landing's `STANDING` line tell the orchestrating session; the situation report counts it as a red suite
  unnamed, the release card reads no `standing` event, and an environment standing leaves the red out of what the floor
  judge weighs. The red reaches the person only when a later whole run names the suite.
- **A regression row cannot land once fix rows move the head** (`critic-adversarial-2.md`, finding 3; older than this
  release). The test row's landing asks for a regression proof at exactly the working head, and `regression-run`
  refuses a second run at a head the fix rows' greens already prove. This run's T72 was landed by hand for it.
- **The landing target** (D41). The 15-minute median from ready to landed was kept. Mid-run it read 19 minutes over 15
  landings, missed; of that day's returns three were not the row's fault (a batch-mate's refusal, a false parser in the
  one-reader check, stale test rows), and all came from 2.7.0's one batched line (orchestrator-notes 43). At T73's
  reading, over 70 landings, the median was 9.1 minutes (T73.md §8). Both are 2.7.0's line, not this one.
- **AC-7.2 is reworded.** It spoke of a row queued behind another batch. With no batch, a row waits only at the gate,
  and the report names the suite runs that held the room while it waited.

## Alternatives rejected

- **Rows that share a suite stacked and proved together.** It keeps the joint proof when every row is green, and keeps
  the batch, the stack, the order and the bisect with it; a row that arrives late waits or is proved on a guess.
- **A run of the shared suites at the head after two rows land side by side.** It would find a joint break sooner, at
  the cost of a queue of its own. The checkpoint rows already set how soon a whole run comes.
