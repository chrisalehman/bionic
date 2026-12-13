# Numbers at the settled head (wave 60, T14)

verdict: met — at 693bffe8c, 19 of 19 timed commands at or under their targets on the generated log and 19 of 19 on the frozen log (least of five, all 350 runs started at a load under 4), all 19 within their program-start ceilings; no key over, so 2.8.0 was not timed again; the closest to its target is watch-kept on the generated log (0.66 s of 0.7, 94 %).

The released head is 693bffe8ccf46e325f527fe9547282d1ab60ede0. Its figures are the first section below. Two sections
follow as the before:
- e636497d3, the head before T38, T39 and T40;
- c84286905, the full measurement taken with 2.8.0 timed beside it.

## At 693bffe8c, the settled head

Timed 2026-12-12, 8:37 AM to 9:21 AM local, with the head only. Every figure is the least of five valid runs. All 350
timed runs started at a one-minute load under 4 (3.01 to 3.99 in their `load-before=`), on 18 cores. Another worker
ran its comparison's commands on copies at the same time; the load gate held runs back until the load was under 4.

**All 19 commands are within their targets on both logs.** No key came out over, so 2.8.0 was not timed again. Its
figures and the targets stand from the c84286905 pass.

- **The closest keys, by share of their targets:**
  - watch-kept on the generated log: 0.66 s against 0.7 (94 %); five takes 0.65 to 0.69;
  - tick on the frozen log: 4.80 against 5.4 (89 %);
  - card on the frozen log: 3.98 against 4.5 (88 %).
- **card on the frozen log:** five takes of 3.98 to 4.04 s, against 4.02 to 4.15 at e636497d3.
- **ready:** five takes of 1.54 to 1.61 s against 1.9 on the generated log, and 1.34 to 1.38 against 2.1 on the frozen
  log.
- **Against e636497d3:** 28 key-and-log pairs are lower, 8 are the same, and 2 are 0.01 s higher (opening and engage on
  the frozen log, one step of the tool's two-decimal clock). The largest drops are resume on the generated log
  (8.28 to 8.01) and watch-cold on both logs (8.75 to 8.52, 6.68 to 6.47).

**The generator.** `git diff --stat c84286905 693bffe8c -- tests/lib/fixture-run.sh` printed nothing: the generator is
unchanged. The code that changed since e636497d3 is payload/scripts/lib/line.sh and payload/scripts/lib/walls.sh
(`git diff --stat e636497d3 693bffe8c -- payload hooks tools`).

### Generated log (fixture_run, 100 rows, 11,701 lines)

| key | head s | target s | within | 2.8.0 s (c84286905 pass) | head / 2.8.0 | load before the head's runs | head's walls | started | takes |
|---|---|---|---|---|---|---|---|---|---|
| resume | 8.01 | 11.0 | yes | 9.03 | 0.89 | 3.79-3.94 | 8.01 8.26 8.28 8.49 8.79 | 08:42-08:45 |  |
| card | 7.26 | 10.8 | yes | 8.41 | 0.86 | 3.30-3.91 | 7.26 7.26 7.42 7.58 7.70 | 08:47-08:47 | 7.26, 7.28, 7.34, 7.25, 7.26 |
| tick | 6.66 | 8.3 | yes | 7.10 | 0.94 | 3.19-3.52 | 6.66 6.74 6.77 6.92 7.01 | 08:48-08:48 |  |
| watch-cold | 8.52 | 10.4 | yes | 8.43 | 1.01 | 3.13-3.91 | 8.52 8.61 8.61 8.66 8.70 | 08:49-08:50 |  |
| watch-kept | 0.66 | 0.7 | yes | 0.53 | 1.25 | 3.51-3.55 | 0.66 0.66 0.67 0.68 0.69 | 08:51-08:51 | 0.66, 0.67, 0.69, 0.65, 0.66 |
| check | 1.68 | 2.6 | yes | 2.01 | 0.84 | 3.76-3.78 | 1.68 1.68 1.70 1.72 1.80 | 08:51-08:51 | 1.68, 1.70, 1.71, 1.71, 1.70 |
| close | 6.30 | 10.9 | yes | 14.65 | 0.43 | 3.74-3.96 | 6.30 6.34 6.40 6.56 6.57 | 08:52-08:52 |  |
| ready | 1.61 | 1.9 | yes | 1.96 | 0.82 | 3.78-3.83 | 1.61 1.63 1.64 1.65 1.68 | 08:53-08:53 | 1.61, 1.54, 1.54, 1.60, 1.57 |
| sitrep | 4.88 | 5.7 | yes | 4.35 | 1.12 | 3.46-3.83 | 4.88 4.88 4.89 4.92 4.94 | 08:56-08:56 |  |
| wall | 3.49 | 4.4 | yes | 4.08 | 0.86 | 3.59-3.70 | 3.49 3.53 3.54 3.58 3.59 | 08:57-08:57 |  |
| stop | 0.86 | 1.2 | yes | 1.88 | 0.46 | 3.19-3.34 | 0.86 0.89 0.89 0.90 0.93 | 08:58-08:58 |  |
| dispatch | 2.59 | 3.8 | yes | 3.22 | 0.80 | 3.44-3.52 | 2.59 2.67 2.67 2.68 3.28 | 08:58-08:58 |  |
| recorder | 0.01 | 0.3 | yes | 0.01 | 1.00 | 3.97-3.97 | 0.01 0.01 0.01 0.01 0.01 | 08:41-08:41 |  |
| ruling | 0.01 | 0.3 | yes | 0.01 | 1.00 | 3.97-3.97 | 0.01 0.01 0.01 0.01 0.01 | 08:42-08:42 |  |
| guard | 0.11 | 0.4 | yes | 0.47 | 0.23 | 3.70-3.70 | 0.11 0.11 0.11 0.11 0.12 | 08:58-08:58 |  |
| engage | 0.54 | 0.7 | yes | 0.48 | 1.13 | 3.88-3.89 | 0.54 0.56 0.56 0.57 0.59 | 08:58-08:59 |  |
| opening | 0.07 | 0.3 | yes | 0.07 | 1.00 | 3.87-3.95 | 0.07 0.07 0.08 0.08 0.08 | 08:42-08:42 |  |
| permission | 0.07 | 0.3 | yes | 0.39 | 0.18 | 3.75-3.75 | 0.07 0.08 0.08 0.08 0.08 | 08:59-08:59 |  |
| session-start | 0.97 | 3.2 | yes | 3.08 | 0.31 | 3.78-3.85 | 0.97 0.97 0.97 1.04 1.10 | 08:59-08:59 |  |

### Frozen log (the first 5,925 lines of wave 59's log, 5,927 in the plain copy)

| key | head s | target s | within | 2.8.0 s (c84286905 pass) | head / 2.8.0 | load before the head's runs | head's walls | started | takes |
|---|---|---|---|---|---|---|---|---|---|
| resume | 6.25 | 7.6 | yes | 6.39 | 0.98 | 3.79-3.99 | 6.25 6.27 6.46 6.54 6.60 | 08:45-08:46 |  |
| card | 3.98 | 4.5 | yes | 3.70 | 1.08 | 3.28-3.79 | 3.98 4.02 4.07 4.08 4.20 | 08:48-08:48 | 3.98, 4.04, 4.00, 4.00, 4.00 |
| tick | 4.80 | 5.4 | yes | 4.59 | 1.05 | 3.09-3.27 | 4.80 4.81 4.87 4.89 4.90 | 08:49-08:49 |  |
| watch-cold | 6.47 | 7.9 | yes | 6.26 | 1.03 | 3.55-3.92 | 6.47 6.57 6.63 6.66 7.09 | 08:50-08:50 |  |
| watch-kept | 0.51 | 0.6 | yes | 0.47 | 1.09 | 3.57-3.57 | 0.51 0.51 0.52 0.53 0.53 | 08:51-08:51 | 0.51, 0.52, 0.52, 0.52, 0.51 |
| check | 1.53 | 2.1 | yes | 1.74 | 0.88 | 3.80-3.98 | 1.53 1.57 1.61 1.65 1.65 | 08:51-08:51 | 1.53, 1.49, 1.52, 1.51, 1.49 |
| close | 2.78 | 4.8 | yes | 3.88 | 0.72 | 3.62-3.88 | 2.78 2.80 2.84 2.85 2.86 | 08:52-08:53 |  |
| ready | 1.34 | 2.1 | yes | 1.69 | 0.79 | 3.38-3.72 | 1.34 1.36 1.38 1.42 1.44 | 08:54-08:55 | 1.34, 1.38, 1.37, 1.38, 1.35 |
| sitrep | 3.87 | 4.4 | yes | 3.70 | 1.05 | 3.34-3.82 | 3.87 3.98 3.98 4.05 4.12 | 08:56-08:57 |  |
| wall | 2.66 | 4.4 | yes | 2.87 | 0.93 | 3.24-3.46 | 2.66 2.68 2.69 2.77 2.79 | 08:57-08:57 |  |
| stop | 0.65 | 2.0 | yes | 1.67 | 0.39 | 3.34-3.39 | 0.65 0.68 0.68 0.69 0.71 | 08:58-08:58 |  |
| dispatch | 2.41 | 3.8 | yes | 3.04 | 0.79 | 3.27-3.41 | 2.41 2.43 2.52 2.52 3.26 | 08:58-08:58 |  |
| recorder | 0.01 | 0.3 | yes | 0.01 | 1.00 | 3.97-3.97 | 0.01 0.01 0.01 0.01 0.01 | 08:42-08:42 |  |
| ruling | 0.01 | 0.3 | yes | 0.01 | 1.00 | 3.87-3.87 | 0.01 0.01 0.01 0.01 0.01 | 08:42-08:42 |  |
| guard | 0.11 | 0.5 | yes | 0.37 | 0.30 | 3.70-3.88 | 0.11 0.11 0.11 0.11 0.11 | 08:58-08:58 |  |
| engage | 0.43 | 0.5 | yes | 0.40 | 1.07 | 3.89-3.90 | 0.43 0.43 0.44 0.44 0.46 | 08:59-08:59 |  |
| opening | 0.08 | 0.3 | yes | 0.07 | 1.14 | 3.94-3.95 | 0.08 0.08 0.08 0.08 0.08 | 08:42-08:42 |  |
| permission | 0.07 | 0.5 | yes | 0.38 | 0.18 | 3.75-3.85 | 0.07 0.08 0.08 0.08 0.08 | 08:59-08:59 |  |
| session-start | 0.79 | 2.9 | yes | 2.20 | 0.36 | 3.96-3.96 | 0.79 0.80 0.81 0.82 0.82 | 08:59-08:59 |  |

### Program starts at 1,914 lines, against payload/scripts/lib/ceilings.sh

All 19 are within their ceilings, with counts equal to e636497d3's for every key:

> resume 643/661 · card 589/622 · tick 471/483 · watch-cold 526/633 · watch-kept 56/56 · check 122/135 · close 656/700 ·
> ready 99/113 · sitrep 395/421 · wall 139/142 · stop 29/32 · dispatch 207/308 · recorder 2/6 · ruling 2/2 ·
> guard 18/37 · engage 34/52 · opening 13/13 · permission 8/27 · session-start 25/63

The list is from `logs-693bffe8c…/count-h-1900.txt`.

### The git-landing count on the frozen copy (T38, T40)

`_line_count_git` was rewritten by T38 and T40. It counts a landing made by plain git for each open entry and each plan
row with a tree. Two places call it:
- `_line_check_carry`, the landing check that `ready` detaches;
- `line_state`, which nothing in hooks/ or payload/scripts/ calls (`git grep -w line_state 693bffe8c -- hooks payload/scripts`).

The detacher drops the counter's environment (payload/scripts/lib/detach.sh `DETACH_SCRUB`), so no timed key's wall
and no `count` includes this function. A trace of tick on the frozen copy found no call to it. So I counted the
function alone (`T14/git-count-probe.sh`):

- **The setup:** one call on the frozen ready copy, from its snapshot, with the record, root and accepted head worked out
  as `line_state` does, under bash 5 xtrace with each record led by its function. The copies were built at both commits
  over the same frozen log.
- **The result:** the call got past its early returns at both commits and wrote no `published kind=git` line at either.

**Per-tree cost:**
- **A row whose tree cell names a folder that does not exist costs no program at either commit.** The `[ -d ]` test is a
  builtin and the loop goes on. On the frozen plan, 102 rows were read. 97 have no tree cell. 5 name a tree, and only
  one of those exists: the timing row's `.worktrees/59-T108`. 59-T54, 59-T66, 59-T95 and 59-T105 do not.
- **A tree that exists:**
  - e636497d3: three git programs (`rev-parse HEAD` in the tree; `rev-parse <base>^{commit}` in `_line_cut_at`;
    `merge-base --is-ancestor`);
  - 693bffe8c: one, `git log -g` of the tree's HEAD (41 reflog entries here).

  693bffe8c also starts one `git rev-list <head> ^<last landed>` per call, the first time a tree shows commits of its
  own; here it listed 104 commits.
- **The first loop** (open entries with a commit): one `merge-base` at e636497d3, none at 693bffe8c.
- **One `awk`** at both.

In all, the call starts 2 git programs at each commit on this copy. `count` of the 19 keys on the frozen copy built at
each commit:

| key | starts at e636497d3 | starts at 693bffe8c |
|---|---|---|
| resume | 654 | 654 |
| card | 396 | 396 |
| tick | 499 | 499 |
| watch-cold | 592 | 592 |
| watch-kept | 57 | 57 |
| check | 151 | 150 |
| close | 282 | 282 |
| ready | 101 | 101 |
| sitrep | 431 | 431 |
| wall | 94 | 94 |
| stop | 29 | 29 |
| dispatch | 240 | 240 |
| recorder | 2 | 2 |
| ruling | 2 | 2 |
| guard | 18 | 18 |
| engage | 34 | 34 |
| opening | 13 | 13 |
| permission | 8 | 8 |
| session-start | 25 | 25 |

All are equal except check, which is one fewer. The call alone, timed five times in one process, took 0.90 to 1.04 s at
e636497d3 and 0.88 to 0.95 s at 693bffe8c (`git-count-time.log`). That was at a load of 15, while the other worker's
commands ran, so these are not quiet figures. They show the rewrite made the call no slower here.

### How

- **The copies.** The same tool and wrapper as before. `T14/build.sh 693bffe8c h-gen h-fz h-1900` built them at 8:35 AM
  under the per-user temp folder (`build-head.log`, all rc=0), and every copy's checkout is 693bffe8c. A frozen copy at
  e636497d3 (`e-fz`, `build-e-fz.log`, rc=0) was built for the counts above.
- **The timings.** `COPIES="h-gen h-fz" T14/time-set.sh <take> <keys>`.
- **Exits.** Every timed run exited 0, except wall and watch-cold on the generated log (rc=2, as before).
- **The machine.** The same epsext process ran from 8:56 PM the night before through this pass: `defender-guard
  status` read "running 03-22:14:48" at 9:35 AM.
- **Logs.** `.bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T14/logs-693bffe8ccf46e325f527fe9547282d1ab60ede0/`.
  The copies were removed after the counts.

## Before: at e636497d3

Timed 2026-12-11 11:24 PM to 2026-12-12 12:01 AM local, by T14, with the head only. Every figure is the least of five
valid runs. All 350 timed runs started at a one-minute load under 4 (`load-before=` in every `label=` line, 1.71 to
3.99), on 18 cores.

**All 19 commands are within their targets on both logs.** No key came out over, so 2.8.0 was not timed again. Its
figures and the targets stand from the c84286905 pass.

- **The closest keys, by share of their targets:**
  - watch-kept on the generated log, 0.68 s against 0.7 (97 %), five takes 0.66 to 0.69;
  - card on the frozen log, 4.12 s against 4.5 (92 %);
  - tick on the frozen log, 4.91 s against 5.4 (91 %).

  In seconds, engage on the frozen log has the least room: 0.42 s against 0.5.
- **card on the frozen log** (the one to watch, after the fix that draws the landing report's held-by when the report is
  drawn): five takes of 4.02 to 4.15 s against 4.5. It was 4.06 at c84286905.
- **ready:** five takes of 1.56 to 1.66 s against 1.9 on the generated log, and 1.30 to 1.40 against 2.1 on the frozen
  log. It was 1.67 and 1.33 at c84286905, so the verdict reader's use of the held copy left it no slower.

**The generator did not change:** `git diff --stat c84286905 e636497d3 -- tests/lib/fixture-run.sh` printed nothing.
So the c84286905 pass's 2.8.0 run is still the same generated run as the head's. The head's generated log was the same
11,701 lines and 2,210,960 B as at c84286905, and the frozen copy the same 5,927 lines and 1,400,692 B.

The columns:
- "2.8.0 s" is 2.8.0's least of five from the c84286905 pass; on the generated log, close is that pass's retake.
- "head / 2.8.0" divides today's head by it.
- "takes" lists five leasts of five, for ready, watch-kept, check and card.
- The targets are those of the c84286905 pass: tests/lib/time.target on the generated log, numbers.md's "by 2.8.0"
  column on the frozen one.

before (at e636497d3): met — at e636497d3, 19 of 19 timed commands at or under their targets on the generated log and 19 of 19 on the frozen log (least of five, every run started at a load under 4), all 19 within their program-start ceilings; no key over, so 2.8.0 was not timed again; the closest to its target is watch-kept on the generated log (0.68 s of 0.7, 97 %), then card (4.12 s of 4.5) and tick (4.91 s of 5.4) on the frozen log.

### Generated log (fixture_run, 100 rows, 11,701 lines)

| key | head s | target s | within | 2.8.0 s (c84286905 pass) | head / 2.8.0 | load before the head's runs | head's walls | started | takes |
|---|---|---|---|---|---|---|---|---|---|
| resume | 8.28 | 11.0 | yes | 9.03 | 0.92 | 2.95-3.56 | 8.28 8.30 8.31 8.32 8.57 | 23:25-23:26 |  |
| card | 7.41 | 10.8 | yes | 8.41 | 0.88 | 3.01-3.27 | 7.41 7.48 7.51 7.64 7.73 | 23:27-23:27 | 7.41, 7.54, 7.40, 7.30, 7.38 |
| tick | 6.75 | 8.3 | yes | 7.10 | 0.95 | 2.52-3.16 | 6.75 6.91 6.98 6.99 7.12 | 23:28-23:28 |  |
| watch-cold | 8.75 | 10.4 | yes | 8.43 | 1.04 | 2.85-3.14 | 8.75 8.79 8.91 8.93 9.30 | 23:29-23:30 |  |
| watch-kept | 0.68 | 0.7 | yes | 0.53 | 1.28 | 3.15-3.15 | 0.68 0.68 0.68 0.68 0.69 | 23:31-23:31 | 0.68, 0.67, 0.69, 0.66, 0.66 |
| check | 1.73 | 2.6 | yes | 2.01 | 0.86 | 2.96-3.12 | 1.73 1.76 1.77 1.77 1.78 | 23:31-23:31 | 1.73, 1.70, 1.77, 1.65, 1.68 |
| close | 6.43 | 10.9 | yes | 14.65 | 0.44 | 2.84-3.26 | 6.43 6.44 6.45 6.46 6.53 | 23:31-23:32 |  |
| ready | 1.65 | 1.9 | yes | 1.96 | 0.84 | 2.07-2.38 | 1.65 1.66 1.66 1.66 1.74 | 23:32-23:33 | 1.65, 1.56, 1.66, 1.62, 1.58 |
| sitrep | 4.93 | 5.7 | yes | 4.35 | 1.13 | 3.36-3.99 | 4.93 5.04 5.34 5.35 5.37 | 23:36-23:36 |  |
| wall | 3.54 | 4.4 | yes | 4.08 | 0.87 | 3.29-3.75 | 3.54 3.56 3.56 3.56 3.57 | 23:37-23:37 |  |
| stop | 0.93 | 1.2 | yes | 1.88 | 0.49 | 2.79-2.80 | 0.93 0.93 0.93 0.93 0.96 | 23:38-23:38 |  |
| dispatch | 2.62 | 3.8 | yes | 3.22 | 0.81 | 2.45-2.72 | 2.62 2.74 2.77 2.83 3.46 | 23:38-23:38 |  |
| recorder | 0.01 | 0.3 | yes | 0.01 | 1.00 | 3.89-3.89 | 0.01 0.01 0.01 0.01 0.01 | 23:25-23:25 |  |
| ruling | 0.01 | 0.3 | yes | 0.01 | 1.00 | 3.82-3.83 | 0.01 0.01 0.01 0.01 0.02 | 23:25-23:25 |  |
| guard | 0.11 | 0.4 | yes | 0.47 | 0.23 | 2.62-2.62 | 0.11 0.11 0.11 0.11 0.12 | 23:38-23:38 |  |
| engage | 0.57 | 0.7 | yes | 0.48 | 1.19 | 2.69-2.69 | 0.57 0.57 0.57 0.59 0.61 | 23:39-23:39 |  |
| opening | 0.07 | 0.3 | yes | 0.07 | 1.00 | 3.61-3.61 | 0.07 0.07 0.07 0.08 0.08 | 23:25-23:25 |  |
| permission | 0.08 | 0.3 | yes | 0.39 | 0.21 | 2.83-2.83 | 0.08 0.09 0.09 0.09 0.09 | 23:39-23:39 |  |
| session-start | 0.98 | 3.2 | yes | 3.08 | 0.32 | 2.54-2.68 | 0.98 1.00 1.00 1.01 1.04 | 23:39-23:39 |  |

### Frozen log (the first 5,925 lines of wave 59's log, 5,927 in the plain copy)

| key | head s | target s | within | 2.8.0 s (c84286905 pass) | head / 2.8.0 | load before the head's runs | head's walls | started | takes |
|---|---|---|---|---|---|---|---|---|---|
| resume | 6.41 | 7.6 | yes | 6.39 | 1.00 | 2.82-3.31 | 6.41 6.41 6.53 6.54 6.62 | 23:26-23:27 |  |
| card | 4.12 | 4.5 | yes | 3.70 | 1.11 | 2.95-3.25 | 4.12 4.14 4.19 4.23 4.28 | 23:27-23:28 | 4.12, 4.15, 4.07, 4.04, 4.02 |
| tick | 4.91 | 5.4 | yes | 4.59 | 1.07 | 2.90-3.15 | 4.91 4.93 4.93 4.94 5.02 | 23:29-23:29 |  |
| watch-cold | 6.68 | 7.9 | yes | 6.26 | 1.07 | 2.47-3.11 | 6.68 6.78 6.89 6.95 7.07 | 23:30-23:30 |  |
| watch-kept | 0.52 | 0.6 | yes | 0.47 | 1.11 | 2.96-3.04 | 0.52 0.52 0.53 0.53 0.53 | 23:31-23:31 | 0.52, 0.51, 0.55, 0.51, 0.52 |
| check | 1.53 | 2.1 | yes | 1.74 | 0.88 | 3.02-3.11 | 1.53 1.55 1.56 1.57 1.60 | 23:31-23:31 | 1.53, 1.54, 1.52, 1.53, 1.51 |
| close | 2.86 | 4.8 | yes | 3.88 | 0.74 | 2.28-2.56 | 2.86 2.88 2.88 2.91 2.94 | 23:32-23:32 |  |
| ready | 1.40 | 2.1 | yes | 1.69 | 0.83 | 2.33-3.19 | 1.40 1.43 1.50 1.53 1.58 | 23:33-23:35 | 1.40, 1.39, 1.38, 1.31, 1.30 |
| sitrep | 3.90 | 4.4 | yes | 3.70 | 1.05 | 3.26-3.82 | 3.90 3.92 4.05 4.06 4.16 | 23:37-23:37 |  |
| wall | 2.76 | 4.4 | yes | 2.87 | 0.96 | 2.86-3.11 | 2.76 2.78 2.81 2.82 2.83 | 23:37-23:38 |  |
| stop | 0.67 | 2.0 | yes | 1.67 | 0.40 | 2.61-2.66 | 0.67 0.69 0.70 0.71 0.75 | 23:38-23:38 |  |
| dispatch | 2.51 | 3.8 | yes | 3.04 | 0.83 | 2.76-2.83 | 2.51 2.51 2.58 2.60 3.09 | 23:38-23:38 |  |
| recorder | 0.01 | 0.3 | yes | 0.01 | 1.00 | 3.82-3.82 | 0.01 0.01 0.01 0.01 0.01 | 23:25-23:25 |  |
| ruling | 0.01 | 0.3 | yes | 0.01 | 1.00 | 3.61-3.83 | 0.01 0.01 0.01 0.01 0.01 | 23:25-23:25 |  |
| guard | 0.11 | 0.5 | yes | 0.37 | 0.30 | 2.49-2.49 | 0.11 0.11 0.12 0.12 0.13 | 23:38-23:39 |  |
| engage | 0.42 | 0.5 | yes | 0.40 | 1.05 | 2.64-2.83 | 0.42 0.43 0.44 0.44 0.45 | 23:39-23:39 |  |
| opening | 0.07 | 0.3 | yes | 0.07 | 1.00 | 3.56-3.61 | 0.07 0.07 0.08 0.08 0.08 | 23:25-23:25 |  |
| permission | 0.08 | 0.5 | yes | 0.38 | 0.21 | 2.68-2.83 | 0.08 0.08 0.08 0.08 0.08 | 23:39-23:39 |  |
| session-start | 0.80 | 2.9 | yes | 2.20 | 0.36 | 2.42-2.95 | 0.80 0.82 0.85 0.89 0.91 | 23:39-23:39 |  |

### Program starts at 1,914 lines, against payload/scripts/lib/ceilings.sh

All 19 are within their ceilings. Against c84286905:

- check: 123 to 122;
- close: 657 to 656;
- wall: 140 to 139;
- every other key: the same.

watch-kept (56 of 56), ruling (2 of 2) and opening (13 of 13) are at their ceilings. Counted once each on the h-1900
copies (`T14/count-all.sh h-1900`, `logs-e636497d3…/count-h-1900.txt`).

| key | starts | ceiling | rc |
|---|---|---|---|
| resume | 643 | 661 | 0 |
| card | 589 | 622 | 0 |
| tick | 471 | 483 | 0 |
| watch-cold | 526 | 633 | 2 |
| watch-kept | 56 | 56 | 0 |
| check | 122 | 135 | 0 |
| close | 656 | 700 | 0 |
| ready | 99 | 113 | 0 |
| sitrep | 395 | 421 | 0 |
| wall | 139 | 142 | 2 |
| stop | 29 | 32 | 0 |
| dispatch | 207 | 308 | 0 |
| recorder | 2 | 6 | 0 |
| ruling | 2 | 2 | 0 |
| guard | 18 | 37 | 0 |
| engage | 34 | 52 | 0 |
| opening | 13 | 13 | 0 |
| permission | 8 | 27 | 0 |
| session-start | 25 | 63 | 0 |

### How

- **The copies.** The same tool and wrapper as before. `T14/build.sh e636497d3 h-gen h-fz h-1900` built three sets at
  11:22 PM under the per-user temp folder (`build-head.log`, all rc=0). Every copy's checkout is e636497d3.
- **The timings.** `COPIES="h-gen h-fz" T14/time-set.sh <take> <keys>`: take a for the 19 keys, takes b to e for the
  four keys.
- **Exits.** Every timed run exited 0, except wall and watch-cold on the generated log (rc=2, as at c84286905: the
  probe's refusal and the watch waking on a landing).
- **The machine.** The same epsext process ran throughout (`defender-guard status`: "running 03-12:40:40" at 12:08 AM,
  the process that ran at 8:56 PM). Beside these runs were one light worker that starts a small suite now and then and
  two writers, which the load gate covered.
- **Logs.** `.bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T14/logs-e636497d3f0f73cb3bab3c6f32ae03614e6d8998/`:
  `time-<take>-<set>-<key>.log`, `time-a-1.log`, `time-a-2.log`, `time-bcde.log`, `table.txt` (from `table2.py`).
  The copies were removed after the counts.

## Before that: at c84286905, the full measurement with 2.8.0 beside it

The five-take tables below are c84286905's, before the five fixes. The section above is the released head's.

Head c8428690510319fbc576fe121a772c4e9d23cd39 (wave/60-read-the-log). Timed 2026-12-11, 9:04 PM to 10:30 PM local, by
T14. Every figure is the least of five valid runs. Each run waited for a one-minute load under 4 on 18 cores, and each
key's 2.8.0 figure was taken minutes after the head's, over the same log.

**All 19 timed commands are within their targets on both long logs.** Six keys are slower than 2.8.0 measured the same
hour, all of them within their targets:

- watch-kept: 1.32 times 2.8.0 on the generated log, 1.19 on the frozen one;
- engage: 1.23 and 1.12;
- sitrep: 1.13 and 1.08;
- watch-cold: 1.05 and 1.07;
- card and tick, on the frozen log only: 1.10 and 1.07.

The tightest key is watch-kept on the generated log: 0.70 s against its target of 0.7 s, and five takes of five runs
gave 0.66 to 0.70 s. The next tightest are engage on the frozen log (0.45 s against 0.5) and watch-kept on the frozen
log (0.56 s against 0.6, five takes 0.53 to 0.56).

### Generated log (fixture_run, 100 rows, 11,701 lines in the plain copy)

The targets are tests/lib/time.target at the head, unchanged. "2.8.0 x 1.25" is today's 2.8.0 figure under the rule,
shown for comparison; it is not the target. The head's walls are its five runs, sorted.

| key | head s | target s | within | 2.8.0 s, same hour | head / 2.8.0 | 2.8.0 x 1.25 this hour | load before the head's runs | head's walls | head's runs started |
|---|---|---|---|---|---|---|---|---|---|
| resume | 8.14 | 11.0 | yes | 9.03 | 0.90 | 11.3 | 3.08-3.71 | 8.14 8.18 8.18 8.36 8.46 | 9:06-9:07 PM |
| card | 7.56 | 10.8 | yes | 8.41 | 0.90 | 10.6 | 3.13-3.59 | 7.56 7.61 7.63 7.65 7.81 | 9:09 PM |
| tick | 6.74 | 8.3 | yes | 7.10 | 0.95 | 8.9 | 3.07-3.75 | 6.74 6.77 6.80 6.93 6.96 | 9:12-9:13 PM |
| watch-cold | 8.89 | 10.4 | yes | 8.43 | 1.05 | 10.6 | 3.08-3.65 | 8.89 8.91 9.08 9.14 9.30 | 9:15 PM |
| watch-kept | 0.70 | 0.7 | yes | 0.53 | 1.32 | 0.7 | 3.77 | 0.70 0.70 0.71 0.71 0.74 | 9:19 PM |
| check | 1.80 | 2.6 | yes | 2.01 | 0.90 | 2.6 | 3.84 | 1.80 1.82 1.85 1.88 2.04 | 9:32 PM |
| close | 6.76 | 10.9 | yes | 14.65 | 0.46 | 18.4 | 3.34-3.89 | 6.76 6.79 6.80 6.80 6.87 | 10:26-10:27 PM |
| ready | 1.67 | 1.9 | yes | 1.96 | 0.85 | 2.5 | 3.50-3.92 | 1.67 1.69 1.73 1.74 1.79 | 9:37-9:47 PM |
| sitrep | 4.90 | 5.7 | yes | 4.35 | 1.13 | 5.5 | 2.09-2.39 | 4.90 4.94 4.97 5.01 5.13 | 9:56-9:57 PM |
| wall | 3.55 | 4.4 | yes | 4.08 | 0.87 | 5.1 | 3.40-3.75 | 3.55 3.56 3.60 3.62 3.65 | 9:58 PM |
| stop | 0.90 | 1.2 | yes | 1.88 | 0.48 | 2.4 | 2.72-2.99 | 0.90 0.91 0.92 0.92 0.93 | 10:01 PM |
| dispatch | 2.74 | 3.8 | yes | 3.22 | 0.85 | 4.1 | 3.17-3.79 | 2.74 2.76 2.79 2.80 4.45 | 10:02 PM |
| recorder | 0.01 | 0.3 | yes | 0.01 | 1.00 | 0.1 | 3.77 | 0.01 0.01 0.01 0.01 0.01 | 9:05 PM |
| ruling | 0.01 | 0.3 | yes | 0.01 | 1.00 | 0.1 | 3.88-3.97 | 0.01 0.01 0.01 0.01 0.02 | 9:05 PM |
| guard | 0.11 | 0.4 | yes | 0.47 | 0.23 | 0.6 | 2.34-2.37 | 0.11 0.11 0.11 0.12 0.12 | 10:03 PM |
| engage | 0.59 | 0.7 | yes | 0.48 | 1.23 | 0.6 | 2.12-2.27 | 0.59 0.59 0.60 0.60 0.63 | 10:03 PM |
| opening | 0.07 | 0.3 | yes | 0.07 | 1.00 | 0.1 | 3.52-3.74 | 0.07 0.07 0.07 0.07 0.08 | 9:06 PM |
| permission | 0.08 | 0.3 | yes | 0.39 | 0.21 | 0.5 | 2.41 | 0.08 0.08 0.08 0.09 0.09 | 10:04 PM |
| session-start | 1.00 | 3.2 | yes | 3.08 | 0.32 | 3.9 | 2.37-2.41 | 1.00 1.00 1.01 1.01 1.02 | 10:04 PM |

close is the retake. In the first take (9:33 PM), one of the head's runs started at a load of 4.15 (close-5, 6.92 s).
That take's least was 6.74 s and 2.8.0's 14.54 s. Both versions were timed again at 10:26 PM with every run under a load
of 4, and the row gives those figures. That is the only run of the whole set that started at a load of 4 or more
(`logs-c84286905/time-*.log`, every `load-before=`).

### Frozen log (the first 5,925 lines of wave 59's log, 5,927 in the plain copy)

These targets are numbers.md's "target frozen s by 2.8.0" column: T1's 2.8.0 least of five times 1.25, rounded up to
0.1 s. No tracked file holds them.

| key | head s | target s | within | 2.8.0 s, same hour | head / 2.8.0 | 2.8.0 x 1.25 this hour | load before the head's runs | head's walls | head's runs started |
|---|---|---|---|---|---|---|---|---|---|
| resume | 6.34 | 7.6 | yes | 6.39 | 0.99 | 8.0 | 3.29-3.76 | 6.34 6.37 6.45 6.46 6.66 | 9:08 PM |
| card | 4.06 | 4.5 | yes | 3.70 | 1.10 | 4.7 | 3.50-3.72 | 4.06 4.07 4.08 4.28 4.28 | 9:11-9:12 PM |
| tick | 4.93 | 5.4 | yes | 4.59 | 1.07 | 5.8 | 3.31-3.84 | 4.93 5.02 5.11 5.14 5.17 | 9:13-9:14 PM |
| watch-cold | 6.71 | 7.9 | yes | 6.26 | 1.07 | 7.9 | 3.48-3.92 | 6.71 6.97 7.02 7.11 7.27 | 9:16-9:18 PM |
| watch-kept | 0.56 | 0.6 | yes | 0.47 | 1.19 | 0.6 | 3.60-3.82 | 0.56 0.57 0.57 0.58 0.60 | 9:27-9:32 PM |
| check | 1.62 | 2.1 | yes | 1.74 | 0.93 | 2.2 | 3.72-3.99 | 1.62 1.65 1.66 1.67 1.74 | 9:32-9:33 PM |
| close | 2.94 | 4.8 | yes | 3.88 | 0.76 | 4.9 | 3.31-3.39 | 2.94 2.95 2.96 2.97 2.99 | 9:36 PM |
| ready | 1.33 | 2.1 | yes | 1.69 | 0.79 | 2.2 | 2.70-3.94 | 1.33 1.34 1.40 1.40 1.63 | 9:50-9:53 PM |
| sitrep | 4.00 | 4.4 | yes | 3.70 | 1.08 | 4.7 | 2.33-2.49 | 4.00 4.11 4.14 4.23 4.28 | 9:57-9:58 PM |
| wall | 2.76 | 4.4 | yes | 2.87 | 0.96 | 3.6 | 3.18-3.28 | 2.76 2.78 2.79 2.84 2.85 | 10:00-10:01 PM |
| stop | 0.68 | 2.0 | yes | 1.67 | 0.41 | 2.1 | 3.44-3.73 | 0.68 0.70 0.73 0.74 0.79 | 10:01 PM |
| dispatch | 2.45 | 3.8 | yes | 3.04 | 0.81 | 3.8 | 2.62-2.77 | 2.45 2.54 2.54 2.55 3.48 | 10:02-10:03 PM |
| recorder | 0.01 | 0.3 | yes | 0.01 | 1.00 | 0.1 | 3.87 | 0.01 0.01 0.01 0.01 0.01 | 9:05 PM |
| ruling | 0.01 | 0.3 | yes | 0.01 | 1.00 | 0.1 | 3.72-3.97 | 0.01 0.01 0.01 0.01 0.01 | 9:05-9:06 PM |
| guard | 0.11 | 0.5 | yes | 0.37 | 0.30 | 0.5 | 2.21-2.23 | 0.11 0.11 0.11 0.12 0.12 | 10:03 PM |
| engage | 0.45 | 0.5 | yes | 0.40 | 1.12 | 0.5 | 2.25-2.31 | 0.45 0.46 0.47 0.47 0.47 | 10:03-10:04 PM |
| opening | 0.07 | 0.3 | yes | 0.07 | 1.00 | 0.1 | 3.52-3.80 | 0.07 0.07 0.08 0.08 0.08 | 9:06 PM |
| permission | 0.08 | 0.5 | yes | 0.38 | 0.21 | 0.5 | 2.30-2.35 | 0.08 0.08 0.08 0.08 0.08 | 10:04 PM |
| session-start | 0.83 | 2.9 | yes | 2.20 | 0.38 | 2.8 | 2.12-2.27 | 0.83 0.85 0.86 0.86 0.88 | 10:04 PM |

### The two close keys, five takes each

Each take is the least of five runs, taken 10:05 to 10:13 PM local, with the head and 2.8.0 alternating.

| key, log | head's takes s | 2.8.0's takes s | target s |
|---|---|---|---|
| watch-kept, generated | 0.70, 0.66, 0.67, 0.67, 0.70 | 0.53, 0.54, 0.52, 0.53, 0.53 | 0.7 |
| watch-kept, frozen | 0.56, 0.54, 0.53, 0.53, 0.53 | 0.47, 0.49, 0.46, 0.47, 0.47 | 0.6 |
| check, generated | 1.80, 1.75, 1.71, 1.74, 1.75 | 2.01, 2.00, 1.98, 1.98, 1.97 | 2.6 |
| check, frozen | 1.62, 1.55, 1.52, 1.61, 1.56 | 1.74, 1.73, 1.76, 1.75, 1.72 | 2.1 |

The head's watch-kept on the generated log is within its target in all five takes, at the target in two of them. It
runs about 0.15 s behind 2.8.0's, which is the cost T10 measured: one whole read and fold of the log in the hold
(T10.md, "watch-kept, over its target"). check is within its target by 0.8 s on the generated log and 0.5 s on the
frozen one, and faster than 2.8.0 on both.

### Program starts at 1,914 lines, against payload/scripts/lib/ceilings.sh

Each key was counted once on the h-1900 copies (`sp.sh count`, the tool's own `sp_traced`). **All 19 are within their
ceilings.** watch-kept (56 of 56), ruling (2 of 2) and opening (13 of 13) are at their ceilings.

| key | starts | ceiling | rc | log_read B |
|---|---|---|---|---|
| resume | 643 | 661 | 0 | 858,179 |
| card | 589 | 622 | 0 | 429,011 |
| tick | 471 | 483 | 0 | 858,179 |
| watch-cold | 526 | 633 | 2 | 1,287,651 |
| watch-kept | 56 | 56 | 0 | 429,326 |
| check | 123 | 135 | 0 | 429,011 |
| close | 657 | 700 | 0 | 429,011 |
| ready | 99 | 113 | 0 | 860,008 |
| sitrep | 395 | 421 | 0 | 429,011 |
| wall | 140 | 142 | 2 | 429,011 |
| stop | 29 | 32 | 0 | 429,011 |
| dispatch | 207 | 308 | 0 | 2,147,866 |
| recorder | 2 | 6 | 0 | 0 |
| ruling | 2 | 2 | 0 | 0 |
| guard | 18 | 37 | 0 | 0 |
| engage | 34 | 52 | 0 | 429,011 |
| opening | 13 | 13 | 0 | 0 |
| permission | 8 | 27 | 0 | 0 |
| session-start | 25 | 63 | 0 | 429,011 |

The log is 429,011 B, so a log_read of that size is one whole read. watch-cold's rc=2 is the watch waking on a landing
(`bionic watch: LANDED T99`), and the same exit comes from 2.8.0 on the same run. wall's rc=2 is its probe's refusal, as
in T29's counts. Both exit 0 on the frozen log, at the head and at 2.8.0.

### How the figures were taken

- **The tool.** The plan's tool, `prototype-read/speed-over-log.sh`, run through `T14/sp.sh`. sp.sh sources the tool
  whole and adds two guards:
  1. Before every restore it waits while a process still runs the copy's code (as the tracked tool's `sp_settle` does).
     It ends nothing.
  2. Before every run it waits for a one-minute load under 4.

  The prototype tool sets each clone's push address to a path that does not exist and gives each copy a `gh` that
  answers nothing. So no timed command could write a ref in this repository or reach a host.
- **The copies.** All five sets were built at 9:00 PM by `T14/build.sh` (`logs-c84286905/build-*.log`, all rc=0) under the
  per-user temp folder (`$TMPDIR/T14`). That is outside any repository and any `.bionic` path, so guard took the
  governing-skill wall's usual path. Its stdout and stderr are empty on all four sets, with no refusal on the unpinned
  `.bionic` root that voided T1's guard figures.
  - h-gen: the head, `build 100 11700`.
  - x-gen: 2.8.0 over a run the same generator writes, with the head's own code: broad-floor/xbuild.sh's recipe. The
    fixture runs under the head's code. Then one commit holding efd51c18's tree goes on the branch, and the log moves to
    the record's run.log. The tree checked out is a30f331b7, efd51c18's. The generator, tests/lib/fixture-run.sh, is
    unchanged since 3fa77a91d (`git diff --stat 3fa77a91d HEAD -- tests/lib/fixture-run.sh` prints nothing).
  - h-fz: `build-log` of the frozen copy at the head.
  - x-fz: `build-log` with SPEED_REV=3fa77a91d and SPEED_CODE_REV=efd51c18, as numbers.md M6.
  - h-1900: `build 100 1900`.

  Each set's binding record names its own folder, and no 2.8.0 run printed `not an open run`: none of these copies is a
  `cp -R` of another. On the generated log, both versions' tick printed the same sitrep line, "97 of 100 tasks", with
  the same landings figures.
- **The logs' sizes.** The head's generated log has 11,701 lines and 2,210,960 B. The 2.8.0 copy's has 11,702 lines
  and 2,211,089 B, because its build binds and hands off under 2.8.0's writers. The frozen log is 5,927 lines and
  1,400,692 B in both.
- **The machine.** The same epsext process ran from start to end: `defender-guard status` read "running 03-09:29:37"
  at 8:56 PM and "running 03-11:02:58" at 10:30 PM, so it did not restart. Another worker ran speed-tool commands from
  9:20 PM (T33's `speed-base` copies), and the load gate held several sets back for that, once for 555 s. Every run's
  load, start cost (`start20=`) and reference job are in its `label=` line.
- **Exits.** Every timed run exited 0, except wall and watch-cold on the generated log at both versions (rc=2, as
  above).

Logs live in `.bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T14/logs-c84286905/`:

- `time-<take>-<set>-<key>.log`: each set's full print, with take `a` the first, `b` to `e` the extra takes, and `r`
  the close retake;
- `time-a-1.log` to `time-a-3.log`, `time-bcde.log` and `time-r.log`: the summary lines;
- `table.txt`: these tables, as `table.py` wrote them from the logs, before the close retake;
- `count-h-1900.txt` and `count-h-1900/<key>.log`: the start counts.

before (at c84286905): met — 19 of 19 timed commands at or under their targets on the generated log and 19 of 19 on the frozen log, at c84286905, with all 19 within their program-start ceilings; six keys run slower than 2.8.0 the same hour, watch-kept the most (1.32 times on the generated log, at its 0.7 s target).

verdict: met — at 693bffe8c, 19 of 19 timed commands at or under their targets on the generated log and 19 of 19 on the frozen log (least of five, all 350 runs started at a load under 4), all 19 within their program-start ceilings; no key over, so 2.8.0 was not timed again; the closest to its target is watch-kept on the generated log (0.66 s of 0.7, 94 %).
