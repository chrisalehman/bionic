---
governing-skill: agent-skills:documentation-and-adrs
status: Proposed (2026-12-24)
created: 2026-12-24
---
# ADR-148 — The machine is filled by what is measured

## Status

**Proposed** (2026-12-24). The design was agreed before it was built. The figures after the change are added when the
release is checked.

- It **amends ADR-113**, "The load has one limit". The gate is still the one limit on the machine's load. The line it
  holds the load to is now learned and is no longer fixed.
- A whole run of the suite still has the machine alone.

## Context

The goal is finished, proven work each hour, on any machine, with no number set by hand.

The gate let a test file in only when three figures added up to less than the share's cores: the machine's load, what
files let in within the last minute are expected to use, and what this file is expected to use. On a machine of 14
cores that line is 11.88. Over one night of building with six to thirteen agents open, it was measured:

| What | Figure |
|---|---|
| Test files running at once | about 5 |
| Requests waiting behind them | 20 to 70 |
| A request's typical wait | 30 to 58 minutes, for a run of under 4 |
| A file's time against the same file in a whole run, 11 at once | 0.79 |
| A whole run with the machine to itself, against that night | 1.7 times the test work a second |
| Memory used | 24% at most |
| Cores idle the next morning while requests waited | 2 to 6 of 14 |

The load averaged 9.95 of the 11.88, and most of it was not tests. The gate read the machine as nearly full while the
files it let in lost no time to each other.

Two smaller faults were in the same sum. A third of the files were counted at a fixed 1.61 cores, because they ran in a
new copy of the repository and had no record there; files measured about 0.89. And requests whose programs had ended
still showed as waiting many hours later.

A machine is full when one more job slows the others by more than it adds. The load only stands in for that. The gate
already kept each file's time and compared it with nothing.

## Decision

Two loops, one inside the other. Both read figures the gate already records. Both live in `payload/scripts/lib/gate.sh`,
with no second scheduler and no stored number of agents.

1. **The line is learned.** It is the share's cores plus what finished files have shown fits above them.
   - A file's **record** is the fastest passing run of the same version of the file within a day. A slow run cannot
     become the record, so crowding cannot hide itself. A failed run is not judged, as it may have stopped early.
   - The gate judges a **window** of finished files: as many as run at once, and at least three.
   - One more file adds one part in *n* of the work when *n* run. So files that lose no more than that **keep their
     time**. Then the line rises by what one more file is expected to use, if a request waits and the line is what
     holds it back.
   - When files lose more than that and less work is done than before, what is above the share's cores **halves**. When
     they lose more and more work is done, the line stays.
   - The line is never under the share's cores. Memory's limit is asked first, as before, and does not move.
2. **Agents follow the queue.** A second agent starts only while waiting requests have waited, in all, no longer than
   the running ones have run. The refusal gives both figures. An agent always starts when no other is at work, and what
   an open agent is held stays as it was.
3. **A file new to a folder** is expected to use what it measured in the folder that ran it last.
4. **An ended program's request is ended** a minute after the gate finds the program gone. The minute is there because a
   killed command hands its place back for its next try, just after its program goes.
5. **With no task's cost known yet**, each open agent is held half of the room that the higher of the 1-minute and
   5-minute loads leaves, and at least one core. A second agent can start beside the first and a third waits. Before,
   the first was held all the room, so no second could start until a task had landed.

## Consequences

- A crowded machine shows in the files' own times, so programs outside the gate are counted by the harm they do and not
  by the load they show.
- The line rises one file at a time and halves, so it cannot be far over for long. Reverting the change restores the
  fixed line, and the one file it keeps, `line` in the gate's store, is then read by nothing.
- More files at once may fail a test that depends on the clock. That is a fault to look into, never a run to repeat.
- Beside working agents the gain may be small. The line then stays near the share's cores and nothing is lost.

## Alternatives rejected

- **A higher fixed line.** It would be wrong on the next machine, and on this one an hour later.
- **A file's last runs as its record.** Under steady crowding the slow runs become the record, and slowing no longer
  shows.
- **A whole run beside working agents.** It was given the machine because a shared run did not finish. That is judged
  again once this change has been measured.
- **Pausing an agent at work.** Nothing does this safely. A queue that backs up only holds back the next start.
- **Counting out the security software's own load.** It is outside this tool, and it now matters only as far as it slows
  the files.
