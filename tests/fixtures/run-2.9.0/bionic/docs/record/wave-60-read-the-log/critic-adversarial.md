reviewed: efd51c18..c8428690510319fbc576fe121a772c4e9d23cd39
question: adversarial
result: flag
scope: whole

findings: 4
finding: 1 S3 on payload/scripts/lib/walls.sh:3708 a worker's git reflog delete or expire of refs/stash passes the stash wall
sentence: 1 A worker can still drop an entry from your stash with `git reflog delete refs/stash@{0}` or `git reflog expire … refs/stash`; the wall refuses only `git stash` and `git update-ref` on refs/stash, and the release names neither as a limit.
finding: 2 S4 off payload/scripts/lib/log.sh:192 the close never drops the home files 2.8.0 left for a run that crosses the upgrade
finding: 3 S4 off payload/scripts/lib/reader.sh:299 the kept fold's answers part and thirteen named fold questions are reached by no caller
finding: 4 S4 off - the spec's domain invariant and D2 still describe questions over standing facts, which the code no longer does, and ADR-116 is being written from them

## Finding 1: the stash wall misses the reflog's two ways to drop a stash entry

What is wrong. `_wall_stash_run` (payload/scripts/lib/walls.sh:3708-3725) names a segment for two
subcommands only: `stash`, and `update-ref` with `refs/stash` among its arguments. `git reflog delete
refs/stash@{N}` and `git reflog expire --expire-unreachable=now refs/stash` remove stash entries, and both
pass. D14 (spec:84) names its limits as a stash inside a command substitution and one behind a git alias.
These two forms are not named there, so the release would meet a limit without saying so.

How I know. A read-only probe sources `git-argv.sh` and `walls.sh` in a scratch copy and calls the
recogniser on each command.
- Script: .bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T20/stash-probe.sh
- Log: .bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T20/stash-probe.log

```
git stash                                                  rc=0 git stash
git update-ref -d refs/stash                               rc=0 git update-ref refs/stash
git reflog delete refs/stash@{0}                           rc=1
git reflog expire --expire-unreachable=now refs/stash      rc=1
```

The probe calls only the recogniser. That `wall_stash` blocks exactly when `BIONIC_STASH_RUN` is
non-empty I read in hooks/bash-walls.sh:144-153 and walls.sh:3729-3736, and did not run.

It is harmless only if no worker ever reaches for the reflog to change the stash. Wave 59 is the reason
this wall exists: workers stashed in spite of five prompts (spec:153).

Design that removes the cause: the wall refuses any git subcommand that writes `refs/stash` or its
reflog, by the ref it names, not by the name of the subcommand. That means `stash`, `update-ref`, and
`reflog delete|expire` naming `stash` or `refs/stash`. Smallest change: a `reflog` arm in the same `case`,
plus a w1 case for each form. Either way, Known limits names what is still not seen.

## Finding 2: 2.8.0's home files are never dropped

What is wrong. 2.8.0 named a run's file in the home by a sum of the log's path:
`<record>.<sum>.log`, with `.copy`, `.present` and `.edge` beside it. Commands:
- `git show efd51c18:payload/scripts/lib/log.sh | sed -n 94,96p` shows the sum.
- `git show efd51c18:payload/scripts/lib/log.sh | sed -n '/^log_copy_drop()/,/^}/p'` shows the old drop.

Wave 59 renamed the home file by its folder (commit e2d3839be, in this range): payload/scripts/lib/log.sh:91-96.

The drop at the close removes `"${LOG_COPY_REC%.copy}".*`, the files of the record `log_copy_of` finds
(payload/scripts/lib/log.sh:192). `log_copy_of` returns the new-name record first (log.sh:171-172).
A run opened under 2.8.0 and closed under 2.9.0 has both records once 2.9.0 has taken its log in. So
only the new name's files go, and the 2.8.0 copy of the whole log, its summary and its record stay in
`.git/bionic-seal/` for good.

Two texts claim otherwise:
- log.sh:183 says the drop takes "an older version's too";
- D16 (spec:86) says a leftover "goes with it".

The test cannot see this. run-keys k5 plants "2.8.0's files" at 2.9.0's name: `seal_leftover` builds the
path from `_log_copy_place` at the head (tests/lib/seal-fixture.sh:12-25; tests/run-keys.test.sh:237-240).
So k5 never meets the name 2.8.0 actually wrote.

It is harmless if those files are never read. Nothing at the head opens a `<record>.<sum>.*` name
(the new `_log_copy_place` cannot form it), so no answer moves. The cost is disk and a stale `.copy`
record naming the plan. I read this; I did not run a close across versions (unverified by run).

Design that removes the cause: the drop removes every record whose `plan=` names the plan being closed,
together with that record's files, not only the first record found. k5 plants one file at 2.8.0's name.

## Finding 3: code with no caller

What is wrong.
- The answers part of the kept fold has no caller: `_READER_ANSWERS_AWK` (reader.sh:299-388) and the
  `answers)` arm (reader.sh:593). Only `reader.sh <plan> kept answers`, typed by hand, reaches it. Its
  callers were deleted by T10, which kept the program (T10.md:15-17).
- Thirteen registered questions are asked by nothing (reader.sh:659-684).
- The stored summary's resume arms sit inside the kept state fold (reader.sh:566-581).

How I know: the commands are under debt lines 3 to 5 of critic-structure.md. One of them is
`/usr/bin/grep -rnoE 'reader_kept(_read)? "[^"]*" [a-z"$]+' payload hooks tools | awk '{print $NF}' | sort | uniq -c`.
That tally shows no `answers` part asked.

It is harmless if nothing reaches it, and nothing does. The cost: the code counts against the release's
size claim (AC-37.4), and a reader of reader.sh meets a second, dead way to fold the log.

Design that removes it: delete the dead program, arms and aliases. If a question should stay, a caller
or a test asks it by name.

## Finding 4: the design text no longer says what the code does

What is wrong. Two sentences of the spec do not match the code:
- spec:60: "every question is asked of standing facts, never of raw lines, so the rules of standing have
  one home".
- D2 (spec:72): the first ask "folds it with `reader_facts`".

At the head:
- the fifteen folds run over raw lines (D3's own correction, spec:73);
- the hold's fill is `reader_fill` with its own selection program (reader.sh:196-222);
- short filters and T30's verdict reader read raw lines with their own newest-wins rules: line.sh:336-340,
  proof.sh:998, roster.sh:701.

The spec's rejected alternative 3 ("each filter would carry its own copy of the rules of standing") is
what was partly built, on note 37's three ways to read. Nothing ties it back to the spec's invariant.
ADR-116, which T21 is writing now, is listed against D1 to D7 (spec:125). If it is written from spec:60,
the record will state a rule the code breaks.

It is harmless if ADR-116 states the exception: which questions read raw lines, and why each one's rule
agrees with the reader's. Not verified: I did not read T21's draft.

## How the pieces interact: what I tried, and what held

- The keys file under two writers. Commands: `cat -n payload/scripts/lib/keys.sh`; proof.sh:1316-1343;
  log.sh:52-71.
  - A step put locks, appends, then moves the file from the lines put.
  - A mend reads the file before its fold and, under the same lock, writes only when the file's bytes
    have not changed since that read.
  - I walked three orders: the append before the mend's read, between its read and its fold, and after
    its fold. Each ends with the file matching the log.
  - A put that cannot take the lock deletes the file, and the next per-call read rebuilds it from the
    log.
  - Held.
- T28 against T3. T3's `run_open` answers from the keys file without folding, which emptied
  `_PROOF_PLACE`. Command:
  `/usr/bin/grep -rn '_PROOF_PLACE' payload hooks | grep -v lib/proof.sh` lists two readers.
  - payload/scripts/lib/walls.sh:531 reads it right after its own `proof_step_held` call.
  - run.sh:206 makes it local.
  - `plan_delivered` (hooks/session-poker.sh:1551) reads `KEYS_STATE`, which `run_open` clears at entry
    (run.sh:193).
  - Held.
- T30 against T8's ruling that the line check keeps no memory. T30 made `_line_log` read the hold's copy
  (line.sh:320-321). `_proof_lines_at` answers only inside a held directory (proof.sh:1396-1398). The
  line check runs with its hold scrubbed (T8.md:145), so it still reads the live log. Held.
  - Not settled: inside `ready`, which takes a plain hold and appends, each `_line_log` after an append now
    refills the whole hold where it used to read lines. Its seconds are T14's to report against `ready`'s
    1.9 s target (unverified).
- T29 against the five upstream callers that drop exit 2 (T29.md, and note 56). T30's `_line_log` swallows
  `_reader_plan_of`'s refusal and falls back to the live file (line.sh:320-321). An unjoinable log still
  reads there, but no longer as an empty log. No production path hands one in (T29.md). Left as carried.

## The design calls, by name

Each is a cause, where it belongs, and whether it removes the cause or fences it. My answer follows each.

- T24 (`sitrep_chain` counts lines by a pattern pass whose cost grows with the square of the bytes):
  removes. Commit 343d154ff counts with `read`, which is linear. For "", for one line and for a trailing
  newline it counts what the old form did (read, not run).
- r1796998440 T5 (the spec's refusal line cannot print): removes. The wording now fits the library, and
  spec D14 and the plan say so.
- r1797002118 T24 (a pattern kill ended every worker's suite): fences. The ruling binds one worker. The
  tool still lets any worker run `pkill -f`, and note 23 carries that as a limit and to issue 116. Labeled
  "removes" in the log; it is a fence until a wall refuses the pattern.
- r1797005426 T9 (two readers fold a cut copy of the log): removes. The `-` source exists
  (reader.sh:275), and no caller redefines a reader function.
- r1797005697 T8 (ready and the line check fold with no hold): reversed by r1797005825. The reversal is
  logged; it was wrong for the long-lived check.
- r1797005825 T8 (the line check's memory goes stale): removes. The check asks bare, and T25 made bare
  asks narrow (`reader_filter`).
- r1797006400 T7, r1797007602 T9, r1797018523 T10 (the brief derived the row's suites from its test
  files): fence, each labeled "removes". Each grants one row the suites it missed. The cause is carried
  wave 59 design (REQ-3: a row lands on the tests its change touches), and it struck four more times:
  note 22's run_open suites, T25's units, and T3's and T7's breaks found by the whole run (T11.md). The
  person ruled the cost (note 42). The label should be "fences".
- T25, task-add and r1797012715 (the hold and kept questions fold more than is asked): removes, for the
  narrow askers. `reader_filter` folds only the named kinds. The report folds stay whole, as note 37 says.
- r1797015867 T25 (FOLD-4's plant missed the fold): removes. Fixed in the test and in the verb.
- r1797018244 T10 (dead doors and the store's names): removes for the names. But the store's programs
  went into the reader with their resume arms and an answers part no caller asks (finding 3), so
  "leaves no name of it behind" holds for names only.
- r1797026509 T10 (three programs per narrow question): removes. Note 51 reports every ceiling met with
  none raised. I did not re-run it.
- T26 (`sitrep_gather` defaults the close to unknown): removes. 3ed8c0d2c sets the close in both modes
  from what the chain read.
- T27 (the close sweeps a session's scratch by the wrong roster): removes, at the production layer.
  `_co_bound_here` (close-out.sh:784-789) gates the sweep (close-out.sh:799). Note 53 had placed the cause
  at tests/run.sh ("suites inherit the live session's id and the user's temp folder") and refused the
  run_close pin as a fence. T27's section moved the cause to `act_tmp` and kept the pin as a second
  guard, and no ruling event records the move.
  - tests/run.sh still sets no TMPDIR: `/usr/bin/grep -n TMPDIR tests/run.sh` prints nothing.
  - Of the fourteen suite files that name close-out.sh, the ones that reach the close pin the session id
    (door.sh:238, landing-world.sh:55, rehearsal.sh:31). With the guard, a pinned id sweeps only its own
    fake folder under the user's real temp folder, never a live worker's.
  - Harmless if every suite that closes pins the id. I read them and did not run them.
- T28 (callers read a variable a fold happened to set): removes. The class was listed and mended, as
  above.
- T29 (two names for one log): removes at the reader's door. Five upstream callers still drop exit 2,
  carried on the card.
- r1797048115 T30 (the proof of a head needs every verdict per commit): removes the wrong answer. The
  reader it uses is line.sh's private `_line_log`, a by-kind door outside the reader (structure debt 8).
- D2 (build on targets from 2.8.0): the person's. Note 39 shows its generated-log half compared two
  different generators, and D5 replaced that half like-for-like. Sound as ruled.
- D3 (carry wave 59's allowances once): the person's. It fences an installed-tool gap, an approval with
  no renew verb (issue 117), with hand edits declared by `bypass`. The fourth allowance (`overrun-tools`)
  was added on the orchestrator's own reading of D3 (note 25), which D3's words support.
- D4 (2.8.0 notes left as released): the person's. The reopening was the orchestrator's error, recorded
  in note 35.
- D5 (targets like-for-like on the generated log): removes the mismatch D2 carried. Five keys change.
- D6 (fix cap 3 to 8): the person's. T27 to T30 sit under it.
