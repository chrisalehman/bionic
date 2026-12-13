# Reads beside the log at the settled head (wave 60, T14)

verdict: met — at 693bffe8c, 0 reads of any file beside the log outside D10's four (the log, the keys file, the copy's record, the session's binding record) by the 19 timed commands on all three logs, so 0 reads of a stored summary; the planted `.present` read reported as counted.

## At 693bffe8c, the settled head

Head 693bffe8ccf46e325f527fe9547282d1ab60ede0. Counted 2026-12-12 from 9:40 AM local, with this folder's
`kept-reads-measure.sh`, unchanged since e636497d3. 57 runs covered every one of the 19 commands on the 1,914-, 11,701-
and 5,927-line logs.

**No command read a file beside the log outside D10's four.** The four are the log, its keys file, the copy's record and
the session's binding record.

**The planted read was reported.** The plant is the same as before: a 93 B `<base>.present` beside the h-gen copy's log,
which tick reads through a builtin `read` on a redirect.

- With the plant: tick read four files, and `<base>.present` was COUNTED, named-for-the-log.
- With the plant taken out (the tree clean): tick read three files, all allowed.

| set | log | runs | binding record reads (allowed) | counted | what was counted |
|---|---|---|---|---|---|
| h-1900 | generated, 1,914 lines | 19 | 15 | 0 | — |
| h-gen | generated, 11,701 lines | 19 + 2 (the plant) | 17 | 1 | the planted `<base>.present` |
| h-fz | frozen, 5,927 lines | 19 | 14 | 0 | — |

Exits: 55 runs rc=0, and 4 rc=2 (wall and watch-cold on the two generated logs). The per-run files are in
`T14/reads-693bffe8c/`. The summary lines and the report are `kept-reads-run.log` and `kept-reads-report.txt` in
`T14/logs-693bffe8ccf46e325f527fe9547282d1ab60ede0/`.

## Before: at e636497d3

before (at e636497d3): met — at e636497d3, 0 reads of any file beside the log outside D10's four (the log, the keys file, the copy's record, the session's binding record) by the 19 timed commands on all three logs, so 0 reads of a stored summary; the planted `.present` read reported as counted.

Head e636497d3f0f73cb3bab3c6f32ae03614e6d8998. Counted 2026-12-12, 12:02 AM to 12:08 AM local, with this folder's
`kept-reads-measure.sh`, which now allows the binding record as D10 names it. The method is the one described under the
before section.

**No timed command reads a file beside the log outside D10's four**: the log, its keys file, the copy's record and the
session's binding record. That held in 57 runs, every one of the 19 commands on the 1,914-, 11,701- and 5,927-line logs.

**The planted read was reported.** A 93 B `<base>.present` went beside the h-gen copy's log, and one line in tick reads it
through a builtin `read` on a redirect.

- With the plant: tick read four files, and `<base>.present` was COUNTED, named-for-the-log.
- With the plant taken out (the tree clean, no `.present` left): tick read the log, the keys file and the binding record,
  all allowed.

| set | log | runs | binding record reads (allowed) | counted | what was counted |
|---|---|---|---|---|---|
| h-1900 | generated, 1,914 lines | 19 | 15 | 0 | — |
| h-gen | generated, 11,701 lines | 19 + 2 (the plant) | 17 | 1 | the planted `<base>.present` |
| h-fz | frozen, 5,927 lines | 19 | 15 | 0 | — |

As at c84286905, the four commands that read no binding record are watch-kept, recorder, ruling and opening. Exits: 55
runs rc=0, and 4 rc=2 (wall and watch-cold on the two generated logs). 2.8.0 was not counted again; its reads of
`.present` stand from the before section.

Commands, with the copies under the per-user temp folder:

    MEASURE_DIR=$TMPDIR/T14 bash T14/kr-all.sh h-1900 h-gen h-fz
    MEASURE_DIR=$TMPDIR/T14 bash kept-reads-measure.sh plant h-gen
    MEASURE_DIR=$TMPDIR/T14 bash kept-reads-measure.sh report h-1900 h-gen h-fz

The report's totals are `counted=0`, `counted=1` (named-for-the-log 1) and `counted=0`. The per-run files are in
`T14/reads-e636497d3/`; the summary lines and the report are `kept-reads-run.log` and `kept-reads-report.txt` in
`T14/logs-e636497d3f0f73cb3bab3c6f32ae03614e6d8998/`.

## Before that: at c84286905

> **Taken at c84286905.** This count was taken at c84286905, before the five fixes that landed on top of it, and the
> orchestrator accepted it as the full measurement. Each of those rows counted program starts before and after, and none
> moved. Scratch logs: `T14/logs-c84286905/` and `T14/reads-c84286905/`.

Head c8428690510319fbc576fe121a772c4e9d23cd39. Counted 2026-12-11, 10:17 PM to 10:26 PM local, by
`kept-reads-measure.sh`, which sits beside this file.

**At the head, no timed command reads a stored summary.** The count covered 76 runs: every one of the 19 commands on
three logs (1,914, 11,701 and the frozen 5,927 lines), and a second pass on the 11,701-line log. No command read any file
beside the log other than the four D10 allows. The planted read was reported. 2.8.0, run the same way, reads its stored
`.present` in 16 of the 19 commands.

**The four allowed files** are the log itself, its keys file, the copy's record and the session's binding record:

- the log, `<base>.log`;
- the keys file, `<base>.keys`;
- the copy's record, `<base>.copy`;
- the session's binding record, `<session>.<cksum>.binding`.

The binding record is allowed because it is no stored summary. It records which plan a session is bound to.
`bind_plan` writes it whole at the bind (payload/scripts/lib/seal.sh:28 and :59), and nothing in it is worked out from the
log: `binding/v1`, the session, the state folder and the plan. The orchestrator ruled so and corrected the spec's D10 to
name it. 15 of the 19 commands read it in every set; it sat in the same folder at 2.8.0, and 2.8.0 reads it too.

The runs were made before that ruling, when the script counted the binding record. Each run's file names every file read,
so the counts below are read again from those files with the binding record allowed, and the script now allows it as well:

- With the binding record set aside, the head's runs hold no counted read at all, apart from the planted `<base>.present`
  (`grep -h '^read .* COUNTED' reads-c84286905/<set>/*.txt`, excluding the `.binding` lines).
- One run of the corrected script, 2.8.0's check, marks the binding record `allowed` and still counts `.present`
  (`T14/logs/kr-binding-allowed-x-gen-check.txt`).

### How it counts

The method is the script's own. Wave 59's timed-readers-measure.sh found reads through the stored summary's function
names and count tags. Once present.sh was deleted, it would report zero whatever was still kept and read. This one
names no function and reads no tag. It works on the folder beside the log, `<proj>/.git/bionic-seal`:

1. Before each run, it lists every file in the folder and sets each one's access time to 2000-01-01.
2. After the run, once no process of the copy is left, it lists the folder again.
3. A file whose access time moved was read, whether by a program, a builtin `read`, a redirect or a copy. A file the
   run put in place with a new inode counts as read when its access time is past its last write.

The file system rewrites the access time when a file's bytes are read. It does not when a file is only tested, listed,
renamed or appended to. A probe in the per-user temp folder showed this before the count: `wc -c` and `[ -f ]` left the
time alone, while `awk`, `cat`, `cp` and `read <` moved it.

Each read is named, then marked:

- allowed: the four files above, where `<base>` is the log's file name less `.log` (the script's runs here allowed the
  first three; the binding record was allowed after the ruling, see above);
- COUNTED otherwise, and split into named-for-the-log (`<base>.<anything>`, the shape the store took) and other-name.

Each command runs as the speed tool times it (`sp_cmd`, `sp_input`, `sp_env`, watch-kept after `sp_look`), from its
copy's snapshot.

**The plant.** In the h-gen plain copy, a 93 B file `<base>.present` (the log's first line) went into the snapshot
beside the log. One line went into the copy's hooks/poker/tick.sh, at the head of `poker_verb_tick`: a builtin `read`
from that file through a redirect, a read that no program's arguments show. The script checked that the line was there
once (`1 line(s)`).

- tick, planted: 4 files read: the log, the keys file, the binding record and `<base>.present`, which was COUNTED and
  named-for-the-log.
- The plant taken out: the tree was clean (`git status --porcelain` empty on both sides) and no `.present` was left.
- tick again: 3 files read, the log, the keys file and the binding record, all allowed.

**A limit.** A file that a run makes and removes before it ends is not seen. A stored summary outlives the command that
wrote it, so this does not hide one. A run's own temporary files beside the log would go unseen.

**A second limit.** A scanner can read a file just after the restore writes it. Two runs of the first pass met it:
h-1900's ready and 2.8.0's resume. The reset did not hold, and both runs stopped before their commands ran. The script
now sets the times again until they hold, a second apart, and both were run again. The second pass on h-gen matched the
first in every COUNTED read. It differed only in allowed `.copy` reads, which pass 1 saw in resume, watch-cold and
dispatch and pass 2 did not, probably the scanner. None of that changes a count.

### The counts

Reads by set, under D10 as corrected (the binding record allowed). "Counted" is every read of a file outside the four.
The h-gen row covers both passes and the plant.

| set | code | log | runs | binding record reads (allowed) | counted | what was counted |
|---|---|---|---|---|---|---|
| h-1900 | head | generated, 1,914 lines | 19 | 15 | 0 | — |
| h-gen | head | generated, 11,701 lines | 19 + 19 + 2 | 32 | 1 | the planted `<base>.present` |
| h-fz | head | frozen, 5,927 lines | 19 | 15 | 0 | — |
| x-gen | 2.8.0 | generated, 11,702 lines | 19 | 15 | 40 | `.present` in 16 commands, `.log.edge`, `.log.w.<pid>`, all named for the log |

As the script recorded them before the ruling, the COUNTED totals were h-1900 15, h-gen 33, h-fz 15 and x-gen 55. The
difference in each is the binding record reads in the column above.

Four commands read no binding record at the head: watch-kept, recorder, ruling and opening. recorder, ruling and
opening read nothing beside the log, and watch-kept reads only the log and its keys file. At 2.8.0 the three that read
no `.present` are recorder, ruling and opening. 2.8.0 keeps its log at the record's run.log, so its `<base>.log` in this
folder is its home copy. That copy is allowed by name here, and the 2.8.0 row stands only as a second positive: a
release that keeps a store is reported as reading it.

The per-run files are `<set>/<key>[.<tag>].txt` under `.bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T14/reads-c84286905/`:
a `run` line (set, key, copy, rc, base, files before and after), then one `read <name> <allowed|COUNTED> <mark> <how>`
line per file. The report's table, from `kept-reads-measure.sh report h-1900 h-gen h-fz x-gen`, is
`T14/logs-c84286905/kept-reads-report.txt`, and the runs' summary lines are in `T14/logs-c84286905/kept-reads-run.log`,
`kept-reads-run2.log` and `kept-reads-run3.log`. Exits at the head: 36 runs rc=0 and 4 rc=2 on h-gen, which are wall and
watch-cold in each pass, as in the timings.

### Commands

    MEASURE_DIR=$TMPDIR/T14 bash kept-reads-measure.sh run <set> <the 19 keys>     # T14/kr-all.sh h-1900 h-gen h-fz x-gen
    MEASURE_DIR=$TMPDIR/T14 MEASURE_TAG=p2 bash T14/kr-all.sh h-gen                # the second pass
    MEASURE_DIR=$TMPDIR/T14 bash kept-reads-measure.sh plant h-gen
    MEASURE_DIR=$TMPDIR/T14 bash kept-reads-measure.sh report h-1900 h-gen h-fz x-gen

The sets are the copies the timings used (numbers-at-head.md). The script's `build <commit>` stage makes its own three
sets (gen1900, gen11700, frozen) with the same tool, for a run with no copies to hand. That stage was not run here
(unverified).

before (at c84286905): met — 0 reads of any file beside the log outside D10's four (the log, the keys file, the copy's record, the session's binding record) by the 19 timed commands on all three logs, so 0 reads of a stored summary; the planted `.present` read reported as counted.

verdict: met — at 693bffe8c, 0 reads of any file beside the log outside D10's four (the log, the keys file, the copy's record, the session's binding record) by the 19 timed commands on all three logs, so 0 reads of a stored summary; the planted `.present` read reported as counted.
