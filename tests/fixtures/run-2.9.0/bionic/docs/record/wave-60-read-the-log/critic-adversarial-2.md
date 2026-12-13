reviewed: c8428690510319fbc576fe121a772c4e9d23cd39..399364b6f7e72503422ef50dacded553ef75f199
question: adversarial
result: fail
scope: piece

# Critic, second pass: adversarial

What landed in the range: T35 (dc63e903e), T32 (d31b20af7), T31 (7aeb4ec42), T34 (136832401), T33 in two parts
(3e72a9406, 399364b6f). Every diff was read whole (`git diff <a> <b>` per landing). No suite was run; two read-only
probes call library functions in the scratch folder `.bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T20-r2/`.

findings: 5
finding: 1 S2 on payload/scripts/lib/walls.sh:3725 the stash wall still passes `git reflog drop` of the stash, which deletes the whole stash list
shown: 1 bash .bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T20-r2/probe-stash.sh
sentence: 1 A worker can still wipe every stash entry in your repository with one `git reflog drop` command, and the wall lets it through.
finding: 2 S4 off hooks/canonical-sdlc-governing-skill.sh:559 two descriptions still put the audit log under $HOME/.claude/logs after T31 moved it under the config home
finding: 3 S4 off payload/scripts/lib/roots.sh:159 with HOME unset, audit_path now prints `HOME: unbound variable` on stderr where it used to return 1 quietly
finding: 4 S4 off hooks/poker/proof.sh:332 two comments still say a fact is read "from the present beside the log's sealed copy", a file the run deleted
finding: 5 S4 off tests/stop.test.sh:935 a test counter still counts `bytes log_since` lines, from a function T33 deleted

## Finding 1: the stash wall refuses two reflog subcommands, not every one that writes the stash reflog

What is wrong. `_wall_stash_run` (payload/scripts/lib/walls.sh:3723-3728) refuses a `git reflog` command only when its
subcommand is `delete` or `expire` (line 3725: `case "${_v[0]:-}" in delete|expire)`). The git on this machine, 2.55.0,
has two more subcommands that write a reflog: `drop`, which deletes a ref's entire reflog (`--all` included), and
`write`, which appends an entry. For refs/stash the reflog *is* the stash list. So `git reflog drop refs/stash`,
`git reflog drop stash` and `git reflog drop --all` remove every stash entry but the newest commit the ref points at,
and the wall answers "none" for each.

How I know.
- `git reflog -h` (read-only) lists `git reflog drop [--all [--single-worktree] | <refs>...]` and
  `git reflog write <ref> <old-oid> <new-oid> <message>`, on `git version 2.55.0`.
- The probe sources payload/scripts/lib/git-argv.sh and the head's `_wall_stash_run` (copied from walls.sh with sed) and
  calls it on command text; it runs no git command. Output, saved at
  `.bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T20-r2/probe-stash.log`:
  ```
  rc=0  [git reflog delete refs/stash@{0}]  <- git reflog delete refs/stash@{0}
  rc=0  [git reflog expire --all]  <- git reflog expire --all
  rc=1  []  <- git reflog drop refs/stash
  rc=1  []  <- git reflog drop stash
  rc=1  []  <- git reflog drop --all
  rc=1  []  <- git reflog write refs/stash 0000… 1111… x
  rc=1  []  <- git -c gc.reflogExpire=now -c gc.reflogExpireUnreachable=now gc
  rc=1  []  <- git reflog show refs/stash
  ```
- The word screen in hooks/bash-walls.sh:146-149 passes any command holding `reflog` to the recogniser, so rc=1 there
  is the hook's answer: the call is allowed.

Why it is a finding against this range and not a gap of an older version. T32's plan section states its reason as
"what is refused is a git command that writes `refs/stash` or its reflog, named by the ref, whichever subcommand
carries it", and the recogniser's own comment at walls.sh:3707 says "whichever subcommand". The code lists two
subcommands instead. The row's record (T32.md line 13), written as the sentence the release notes are to quote,
says "The wall refuses a git command that writes the stash or its reflog by the ref's name"; for `drop` and `write`
that is not true. No line in assumptions.md says the list of reflog subcommands was chosen or limited. The tests
(tests/stash-wall.test.sh w1p-w1x, w2i-w2q) never name `drop` or `write`, so nothing could have caught it.

A further form of the same cause, which is a design call and not mine to settle: `git gc` runs `reflog expire --all`
inside itself, so `git -c gc.reflogExpireUnreachable=now gc` expires every stash entry but the newest. The ruling that
widened T32 to `--all` refused by "what the command writes"; by that test, gc with those settings writes the stash
reflog too. Refusing every `git gc` would be too wide; refusing gc with a `gc.reflogExpire*` setting of `now` or `all`
is one choice.

Rating. A guardrail of the release lets through a command that loses the person's data with no undo short of
`git fsck`. I could not choose between S2 (the wall, a core function of the release, gives a wrong answer with no
workaround for the person) and S3 (it takes an agent choosing that command); the rule says write the higher.

What would have to be true for it to be harmless: no agent ever runs `git reflog drop` on the stash or `--all`, and the
release notes do not quote T32's limits sentence as it stands.

The design that removes the cause: decide a `reflog` command by whether it can write, not by a list of writing
subcommands. `show`, `list` and `exists` (and no subcommand, which is `show`) only read; every other subcommand that
names `stash`, `refs/stash`, a `stash@{…}` form or `--all` is refused. A subcommand git adds later is then refused by
default, which is the side a wall should fail on.
The smallest change: add `drop` and `write` to the `delete|expire` arm at walls.sh:3725, with cases beside w1p-w1x.

## Finding 2: two descriptions of where the audit log lives were not moved with it

T31 made `audit_path` (payload/scripts/lib/root.sh:294-301) build the folder from `claude_home`. Two places still say
`$HOME/.claude/logs/<project-slug>/sdlc-audit.md`: the comment at hooks/canonical-sdlc-governing-skill.sh:559, and the
hook diagram, skills/canonical-sdlc/diagrams/hook-chain.svg:216 (`/usr/bin/grep -rn '\.claude/logs' hooks skills`).
Neither file is in the range; the range made them false. The diagram is read by people. Harmless if nobody looks for
the log by the diagram while naming a config home. The design that removes the cause: describe the place by the
function that decides it (`audit_path`), not by a path, so the description cannot drift from it. The smallest change:
write `<config home>/logs/...` in both.

## Finding 3: audit_path reaches claude_home's unguarded $HOME

Before T31, `audit_path` began `[ -n "${HOME:-}" ] || return 1`. Now it asks `claude_home`, whose
`${BIONIC_CLAUDE_HOME:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}}` (payload/scripts/lib/roots.sh:159, older than the range)
names `$HOME` bare. Under `set -u` with HOME unset, the call still returns 1 but prints an error line on stderr.
Probe: `bash .bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T20-r2/probe-audit.sh`, saved at `probe-audit.log`
in the same folder:
```
-- HOME empty
rc=1 out=[]
-- HOME unset
…/payload/scripts/lib/roots.sh: line 159: HOME: unbound variable
rc=1 out=[]
-- CLAUDE_CONFIG_DIR set, HOME unset
rc=0 out=[/cfg/logs/proj-788244000/sdlc-audit.md]
```
Harmless while the CLI always sets HOME, which is the ordinary case. The design that removes the cause:
`claude_home` writes `${HOME:-}` and answers nothing when there is no home, so every caller gets one quiet answer.

## Finding 4: two comments still name the deleted sealed copy

hooks/poker/proof.sh:332 ("read from the present beside the log's sealed copy") and hooks/poker/judge.sh:108 ("It judges
on the present beside the log's sealed copy"). T33's second part corrected the same sentence in walls.sh (now line 1160,
"judged on a fill no older than the log"), and T33's plan section says comments describing a kept file that no longer
exists are corrected with the code. Found by `/usr/bin/grep -rn "sealed copy" hooks payload/scripts`, which finds only
these two. The orchestrator's note 63 lists them as left; I rate them here. The smallest change: use the walls.sh wording.

## Finding 5: a test counter names a deleted function

tests/stop.test.sh:935 counts `grep -Ec '^bytes (reader_events|reader_q_log|log_since) '`. T33 deleted `log_since`
(payload/scripts/lib/log.sh), so that part of the pattern can never match again. Harmless: the other two names still
count. `/usr/bin/grep -rnw log_since hooks payload tools tests skills` finds this line alone. A gap in test tooling.

## The design calls of the range, each checked from first principles

- **D7 (the person, option 1): the audit log and the permission answers log follow the config home.** Holds. Every
  other file bionic writes for the CLI asks `claude_home`. The audit was the one path built from `$HOME/.claude`, and now
  there is one builder: every writer and reader of either log goes through `audit_path` or `answers_path`
  (`/usr/bin/grep -rn -e audit_path -e answers_path hooks payload/scripts tools`: root.sh, walls.sh 2265 and 2471,
  stop.sh 213, notify.sh 80, doctor.sh 802, permission-answer.sh 126). Only findings 2 and 3 are left over.
- **Ruling r1797052650 (T31, fences): the runner is not changed, and suites that pin no config home still write under
  the person's home.** It is a fence, honestly labeled as one, and its `leaves=` names what stays. The reason holds: a
  landing starts its suites by another path than tests/run.sh, so one variable in the runner would not cover every start.
  This is the cause of the 2,434 folders T31's section counts; it stays open until that design is made.
- **T32: refuse by the ref, whichever subcommand writes it.** The reason is right and the code falls short of it; see
  finding 1.
- **T34 (task-add, removes): held-by is worked out when the report is drawn, over every run the log holds.** Holds. The
  cause, a held-by settled at fold time from intervals pruned by a hyphen split, is gone with the `iv` records
  (reader.sh diff 7aeb4ec42..136832401). T34.md shows the column byte-equal to 2.8.0 folding afresh over this run's log
  and equal on all 84 rows of the earlier run's log (claim read in the record, not rerun: unverified by me). Outside a
  hold the report reads the log a second time for its run lines. T34.md says every session-poker verb runs in a hold
  and only the suite calls the library outside one; I did not trace every caller (unverified). The plan forbade "a
  second pass over the whole log". Inside a hold the report reads the hold's copy again, which is a second read of the
  same lines and not of the log. The start counts are unchanged (card 589, tick 471, T34.md). The time is not
  measured at this head yet; T14 is to take it.
- **T35 (task-add, removes): a discarded verdict moves no time.** Holds: one filter term at payload/scripts/lib/line.sh:337,
  with s4 and s4-pre in tests/slow-suite.test.sh. The rule is written a second time beside the reader's own
  (structure record).
- **Ruling r1797053240 (T33, removes): the COMMENT lint fires only when comment characters grew.** Holds. The check exists
  to stop comments growing; a share that rises only because code was deleted is not growth. The new clause
  `[ "$m" -gt "$m0" ]` (tests/lib/lint.sh:690) leaves the first-time case (`m0` = 0) as it was, and cm1, cm2, cm3 and the
  cm2m mutant in tests/spawn-worktree.test.sh pin the three shapes.
- **T33, first part: remove only what is dead; the close drops every record naming the plan.** Holds on what I checked.
  Each removed name has no reference left: `/usr/bin/grep -rnw` over hooks, payload, tools, tests, skills, agents-src and
  commands gives 0 for AM_ROLE, SC_DESIGN, dispatch_keys, rc_get, DETECT_PLUGIN_ROOT_JQ, _proof_lines, skey, sls and sll,
  and 1 for log_since (finding 5). No caller asks any of the fourteen deleted fold questions by name (searched the
  `reader <plan> <question>` and `reader_q_<name>` forms). The awk variables of the deleted resume arms (KF, KL, SEND,
  SEDGE, SNEW, pof, sof) have no use left in reader.sh. `log_copy_drop`'s loop ends: each pass removes the record it
  found or breaks, and `log_copy_of` finds records by their `plan=` line, whichever name they have. The test's older name
  (tests/lib/seal-fixture.sh `_seal_copy … 1`) uses the same hash and home as 2.8.0's `_log_copy_place`, which I read in
  the installed 2.8.0 copy (`~/.claude/plugins/cache/bionic/bionic/2.8.0/scripts/lib/log.sh` lines 87-96; the
  `SEAL_HOME_NAME=bionic-seal` is the same in both).
- **T33, second part (the orchestrator's ruling, in T33's section): the release check reads `published` lines through the
  by-kind door, and the answers program goes.** Holds. The old answers part turned every `published` line into a
  `landed` record carrying row and commit. The new filter (tests/lib/release-check.sh:284-285) takes the same two fields
  from the same lines, and removes repeats. The check fails open when the log cannot be read, but it did so before the
  range as well. tw1 pins a row that landed twice.
- **Ruling r1797048115 (T30):** its code landed before this range. I read it only as far as T34 depends on it (verdicts
  per commit as events); nothing in the range contradicts it.

## What else I tried that held

- T34's held-by program against the fold's run rule. Both count a verdict that is not a regression, has a known result
  and a suite, has no `reused=` and has a numeric `admitted=`, and give a batch verdict to its batch's rows. A row's
  runs begin at its `ready` and end at its `published` in both. I found no input they read differently. The duplicate
  itself is in the structure record.
- T33's change to the state fold's line count. With `-v M=1 -v pof=0 -v sof=0`, the old main rule ran `sf()` once per
  line with `SLN` counting from 0, which is what `{ SLN++; sf() }` does. The removed `state/v1` and `edge` header lines
  have no reader left (`/usr/bin/grep -rn -e 'state/v1' -e "edge|" hooks payload/scripts tools` finds only `roster-state/v1`).

Not done: the brief's progress file `T20.progress.md` was not appended, because the orchestrator's rules allow this
row to write only its two records.
