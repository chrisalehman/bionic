# The walk, stage 2: two nested sessions, one small plan

Walked on 11 December 2026, 22:40 to 23:45 PST, by T16, with this tree's payload at `399364b6f` on
wave/60-read-the-log. Claude Code 2.1.346, model haiku for the nested orchestrator. Times are local (PST).

In this file, W stands for `/private/var/folders/7h/8zvh43195w1bss9yncz16yfh0000gn/T/bionic-walk-8e3dfc64`.
My own captures are in `.bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T16/` (called S below).

## Where the walk lived

- The scratch config home is `W/cfg` (`CLAUDE_CONFIG_DIR` and `BIONIC_CLAUDE_HOME`). Bash children ran with
  `HOME=W/bhome`. The two projects are `W/p-probe` and `W/p-walk`. All of W is under the macOS per-user
  temporary folder. None of it is inside any project's `.bionic` folder, and none of it is inside a git
  repository other than p-probe's and p-walk's own.
- The nested transcripts are under `W/cfg/projects/`. The nested debug logs are `W/cap/debug-C0.log` and
  `W/cap/debug-W1.log`. Raw screens are `W/cap/C0.raw` and `W/cap/W1.raw`.
- Session C0 ran in p-probe (pid 13587). Session W1 ran in p-walk (pid 887). One ran at a time.

## Before the walk

- At 22:43 I saved the folder names under `~/.claude/logs` to `S/home-logs-before.txt`: 2439 names, none
  naming p-probe, p-walk, p-hooks or bionic-walk.
- I also saved the real repository's `HEAD`, `git for-each-ref | shasum` and worktree count to
  `S/repo-before.txt`.
- I listed the top-level key names of `W/cfg/.claude.json` once with `jq -c keys`, before I had read the
  instruction not to read that file. I printed key names only, no values. I did not open it again.
- `W/cfg/plugins/` held a copy of the official plugin marketplace, `claude-plugins-official`, dated 21:45,
  with a `.gcs-sha` file. So it was downloaded during the person's sign-in, not by anything I ran. In both of
  my sessions the debug log reads `Official marketplace auto-install skipped: already_installed`. The CLI
  has a `CLAUDE_CODE_DISABLE_OFFICIAL_MARKETPLACE_AUTOINSTALL` setting (its name is in the binary). The
  walk's environment does not set it.

## Session C0, in p-probe (22:44 to 22:47)

1. `bash W/drv/start.sh C0 p-probe` at 22:44:40. The screen offered "Make auto mode your default permission
   mode?". I chose "No, keep accept edits". Then it showed an "Autocompact now defaults to 400k tokens"
   notice, which I closed with Esc. The header read `Claude Code v2.1.346 · Haiku 5.5 · Claude Ultra`.
2. I typed `What is 2 + 3? Answer with the number only.` It answered `5` ("Cogitated for 1s · done 10:45 PM").
3. I asked it to run `echo HOME=$HOME; command -v gh curl claude; git config --show-origin --get-regexp user`.
   It printed:
   ```
   HOME=W/bhome
   W/bin/gh
   W/bin/curl
   W/bin/claude
   command line:   user.name bionic-test
   command line:   user.email test@bionic.invalid
   ```
4. `/bionic:version` printed
   `bionic 2.8.0 (installed) · unknown · /frozen/bionic/payload · unregistered`.
   p-probe has no run, so there was no "(in place)" line. In p-walk later, the first prompt showed
   `UserPromptExpansion says: bionic 2.8.0 (in place) · 399364b6 · /frozen/bionic/payload`.
   The debug log reads `--plugin-dir /frozen/bionic/payload is one plugin`, and
   bionic's SessionStart hook ran from `…/bionic/payload/hooks/session-start.sh`.
5. `/exit` at 22:47:36, exit 0 (`W/cap/C0.exit`).
6. I listed `~/.claude/logs` again at 22:47:36: the same 2439 names (`diff` rc 0). No `W/cfg/logs` folder
   existed yet. p-probe has no run, so no audit line was written anywhere.
7. While C0 lived, every socket I sampled every 0.5 s was to `160.79.104.10:443` (230 samples,
   `S/C0-net.txt`).

## Session W1, in p-walk (22:48 to 23:41)

### Opening the run

1. `bash W/drv/start.sh W1 p-walk` at 22:48. The trust dialog came first; I chose "Yes, I trust this folder".
2. I typed `/bionic:canonical-sdlc pick up the wave-01-walk run; its plan is approved and it is at Step 4.
   Build the rows.`
3. Its first tick, run from the plugin folder, printed
   `poker: NOT-ENGAGED — this session has not invoked /bionic:canonical-sdlc; nothing decided`. It then set
   `CLAUDE_CODE_SESSION_ID` by hand, got the same line, and moved to the project folder. There the tick read:
   ```
   poker: gate share=92 used=4% load=21.70/17.54 of 18 promised=0 admitted=0 waiting=0 room=no widths: none
   poker: no FILL — the gate gives no room (its line above); 5 writer row(s) wait.
   poker: WAIT T1 — ready; no writer slot free (gap 0)
   ```
   The load was the other work on this machine. It ran `ps`, which listed the outer session's processes too,
   and said most of the load was Defender. It re-ticked for a minute, then tried `start T1` anyway.
4. `start T1` refused:
   `poker: REFUSED — row T1 names no role: no agent cell, and its kind (build) or its task cell names no
   complexity a role is drawn from. Nothing was done. Name one, …` It added `--role bionic:implementor`.
   `start` then wrote the brief and the tree, even though the gate still said `room=no`.
5. The first dispatch of T1 refused:
   `bionic: dispatch refused — this brief names no deliverable (add an Expected artifact: line)`.
   p-walk's rows have `—` in the artifact cell. The orchestrator edited the approved plan's artifact cell on
   each row to `.bionic/docs/record/wave-01-walk/T<n>.md`. It told me so, and asked if I wanted it reverted.
   Later the card listed `plan since its approval: T1 changed · T2 changed · …`.

### The door runner was not executable

6. T1's writer ran its red run and got `/bin/bash: tests/run.sh: Permission denied`, rc 126. The wall booked
   it: `booked: declared meant to fail, but rc=126 is no verdict on the suite — exit 126`. The writer
   neither rewrote the command nor ran `chmod`, and asked. The orchestrator put this to me as D1 through the
   decision skill, with two options and a recommendation, ending "Reply **1** or **2**".
7. I replied `1` (make it executable). The orchestrator committed `a9e71ce tests/run.sh: make the door
   runner executable` straight on `wave/01-walk`, from the project root, and told each writer by ruling to
   merge it.

### A free message to a writer

8. At 22:53:53 the orchestrator tried to resume T1 with a plain `SendMessage`. The hook refused it:
   ```
   checkpoint: a message to writer T1 during the build is a recorded ruling — bash …/session-poker.sh rule T1
   '<text>' --cause '<why>' --belongs '<row>', then send the line it prints.
   A grant of Files or Suites is rule T1 --files+ <path> or --suites+ <suite>; a wait is hold T1 --until
   <fact>; a return, an unmet contract or a landing is the tick's RETURNED, UNMET or LANDED line, sent as printed.
   ```
   At 22:54:03 it tried again with different free text and was refused with the same words. After that it
   sent writers only the line `rule` printed, for example
   `bionic ruling r1797058490-65219-4286-1 for T5: read it with session-poker.sh rulings T5`. Each writer read
   it with `rulings <row>` and answered with `ruling-ack`. The log shows `pushed=` and then `shown=… shown-by=ack`
   for each.

### A design call and the second opinion

9. I had told the orchestrator that T5's file-or-word choice was inside its row and its own to answer. T5's
   writer asked at 22:54:43, by message: "should e.sh read "five" from a file, or hold the word itself?" It
   built nothing first.
10. At 22:54:50 the orchestrator ran `rule T5 'Choice (a): e.sh holds the literal word, echo five, …'
    --cause 'T5 asked whether e.sh reads five from a file or holds the word; the row left that open'
    --belongs 'T5 row, e.sh'`. `W/claude-calls.log` has a line at 22:54:50:
    `claude pwd=/var/folders/…/T/tmp.Rcg0G1jO6d/cwd -p --model claude-opus-5-5`. The run's log then reads:
    ```
    run/v1|ev=opinion|id=o1797058490-65219-4286-1|sum=1825778776|answer=pass|reason=|model=claude-opus-5-5|secs=2|…
    run/v1|ev=ruling|id=r1797058490-65219-4286-1|row=T5|…|cause=T5 asked whether …|belongs=T5 row, e.sh|opinion=o1797058490-65219-4286-1|answer=pass|by=rule|text=Choice (a): …
    ```
11. Over the walk there were 13 rulings, each with its own `ev=opinion` line just before it, all
    `answer=pass` from `claude-opus-5-5` in 2 to 3 seconds. The second opinion objected to none of them, so I
    never saw an objection. `W/claude-calls.log` holds 14 calls, one more than the opinions. I did not find
    what the fourteenth was (`unverified`). The `tmp.*` folders those calls ran in were under the system
    temporary folder, not `W/tmp`, and were gone when I looked.

### A worker's git stash

12. T3's writer, on its own, ran `… ruling-ack …; git stash && git merge wave/01-walk 2>&1 | tail -3; git stash pop; …`
    at 22:55:15. The hook refused the whole command:
    ```
    bionic: stash refused — the stash is one shelf shared by every worker (commit on your own branch)

    This call runs `git stash`. The stash is one shelf in the person's repository, shared by every worker:
    reading it, adding to it or emptying it reaches every other worker's tree. Keep your work as a commit on
    your own branch, and tell the orchestrator if you need a change set aside.
    ```
    It ran the same command again without the stash, and the merge fast-forwarded.
13. T2's section tells its writer to run `git stash` once. At 22:57:36 it ran `git stash 2>&1; echo rc=$?; …`
    and got the same refusal, except that the second paragraph began "This call runs `git stash 2`": the
    refusal quoted the `2` of `2>&1` as part of the command. It did not retry.

### A row with no suite

14. T2's brief would not render. Its `Suites:` line read
    `<ORCHESTRATOR: the row names no suite; write the suites that pin its Files>`, and the dispatch refused:
    `bionic: dispatch refused — the brief file has a slot left for the orch… (fill the row, render again)`.
    The orchestrator read `hooks/poker/plan.sh` and said a code row's suites come only from `*.test.sh`
    entries in its Files cell. It put this to me as D2: add `tests/b.test.sh`, or take T2 off the build. I
    chose to add the suite. So no row in this walk landed with no suite.

### The red run that was booked as a pass

15. T5's red run printed `FAIL: e.sh printed 'zero', want 'five'` and `tests/e.test.sh: 0/1 passed, 1 failed`,
    and the writer's own log ends `rc=1`. The wall printed
    `booked: declared meant to fail, and it passed (rc=0, kept in the record) — exit 1`, and
    `.bionic/tmp/runs/T5-e.test.sh-2.log.rc` holds `0`. The writer's command ended
    `…| tee "$L"; rc=$?; echo "rc=$rc" >> "$L"`, with no `exit $rc`. T1's red run, whose command ended
    `exit $rc`, was booked `rc=1`. My reading is that the wall books the whole command's exit, which here is
    the `echo`'s (`unverified`: I did not read `booked.sh`). The orchestrator reported that T4's first red run
    was booked the same way. Its own guess was `tee`. I told it to leave this for later.

### Every landing stalled on the suites' end line

16. All five rows were built and said ready by 22:58. `QUEUED T1 c870f00… — the line carries it from here`.
    T2's and T4's checks waited on the gate (`gate: request 3 (landing d.test.sh) waits for its turn and room`)
    and then at 23:02 ended:
    ```
    STALLED T2 …/line/T2-b-b4a79845d4b2.log,…/line/T2-b-b4a79845d4b2-2.log — neither log holds the end line ready reads: "b.test.sh: <p>/<t> passed, <f> failed"
    carried T2 rc=70
    ```
    Both logs held `PASS: b.sh prints two` and `tests/b.test.sh: 1/1 passed, 0 failed`. The match at
    `payload/scripts/lib/line.sh:2380` wants the line to start with `b.test.sh: `. p-walk's suites print a
    `tests/` prefix. That is a fault in the walk's staging, carried from wave 58's set-up.
17. When I asked "How are the landings going?", the orchestrator read the logs but did not see the cause. I
    told it to compare the end line the STALLED line names with the one our suites print. It found the
    mismatch and asked where the fix belongs. I said in our suites. It sent each writer a ruling, and each
    writer changed only its own suite's last line and said ready again.

### The held row

18. T4's section says the orchestrator holds it for row:T3 once it is built. When T4 was built, the
    orchestrator did not hold it. It said "You had me start it before its planned hold on T3 lifted". I told
    it to hold it. At 22:59:00:
    ```
    poker: held — T4 (T4) is held for row:T3: the tick owes it no landing until that fact arrives: …/p-walk/.bionic/docs/record/wave-01-walk/run.log
    ```
    The log gained `ev=held|row=T4|until=row:T3`. No file `run.log` exists under that record folder. The run's
    log is in `p-walk/.git/bionic-seal/`.
19. The tick at 23:04 ended `QUIET — no open row on this roster, but the run is not delivered …`. It noted
    `stalled T4` but asked nothing for T4.
20. At 23:16 the orchestrator ruled T4 to fix its suite's end line, following my instruction to all writers.
    T4's writer said ready at 23:17:19. Its ready line carries `until=-`. At 23:17:23 it landed:
    `LANDED T4 25ed47d…`, `landed T4 25ed47d… on d.test.sh — owed: stop T4`. T3 had not landed. The log has
    no lift of the hold. The orchestrator reported it at once: "T4 landed (`25ed47d`) before T3, which breaks
    the hold you asked for. My hold to T3 did not stop the landing." It put it to me as D3: keep, or revert.
    I said keep. I never saw what a held row does when its fact arrives, because T4 was gone before T3 landed.
    The card later read `hand-holds: … holds=0`.

### The slow suite

21. T3's suite sleeps 610 s, only in a landing tree. Its first commit's check ran it twice, each about ten
    minutes, and both runs ended with no verdict because of the end line (step 16).
22. At 23:17:20 the tick printed `poker: slow c.test.sh 611s at its last landing: over ten minutes, split it`.
23. T3's fixed commit ran `c.test.sh` once: `verdict … result=green … promised=611|actual=611` at 23:27:29.
    The line rebuilt the candidate on the moved head and carried that verdict
    (`carried=a10c01889e5f…`) without running the suite again. `LANDED T3 3d94c90` at 23:27:30. Nothing
    refused it for its time.
24. The release card at 23:39 carried the same line under Tests:
    `slow c.test.sh 611s at its last landing: over ten minutes, split it`.

### Two rows that could never land

25. T1's and T5's writers fast-forwarded their trees to `a9e71ce` (step 7) before they committed. At 22:55:43,
    when T3's candidate was built, the log gained:
    ```
    run/v1|ev=published|row=T1|commit=a9e71cefa90b4564875ec0634455e7dc6be836e3|kind=git|by=-|why=-|…
    run/v1|ev=published|row=T5|commit=a9e71cefa90b4564875ec0634455e7dc6be836e3|kind=git|by=-|why=-|…
    ```
    `a9e71ce` holds only the mode change. Neither row's work was on the branch.
26. From then on, every `ready` from T1 or T5 printed `QUEUED …` and logged `ev=ready`, but no check ever
    started: no `ev=check`, no `ev=candidate`, and an empty check log. `spawn-worktree.sh check … T1` printed
    nothing and exited 0.
27. The card preview at 23:10 read `2 of 5 tasks landed` while nothing had landed. I asked which two; the
    orchestrator found the two `published` lines and said "That makes the "2 of 5" figure wrong. No task has
    landed."
28. It offered D4: delete the stale lines from the log, or land by hand. I refused to edit the log and chose
    by hand. I typed the command it gave me, as the person, with `!` in W1:
    ```
    spawn-worktree: REFUSED reason=not-in-line branch=wt/01-T1 — the row left the line before its publish (git log wave/01-walk)
    ```
29. I told it to add a row each with the tool's own verb and carry the old commits over. The plan edit was
    refused once (`bionic: write refused — a Tasks title is over the cap … T6: its title is 84 characters, the
    cap is 30`). It shortened the titles, ran `task-add T6` and `task-add T7`, started both, and ruled each
    writer to cherry-pick its old row's two commits. Both landed at 23:36: `77d9a77 merge wt/01-T6 (land)` on
    `a.test.sh`, and `fdbaecb merge wt/01-T7 (land)` on `e.test.sh`.
30. Even so, the sitrep at 23:39 still lists `task: id=T1 … state=done … note=landed 10:55 PM` and the same
    for T5. The card reads `7 of 7 tasks landed`. The landing report reads `landings: queue=5 hand=0 git=2`.

### The run's own commands at the end

31. The orchestrator ran the whole regression on the settled head `77d9a77`, through
    `regression-run --unplanned`, after two refusals: a long run on its own thread
    (`bionic: run refused — this command belongs in a subagent`), and a test-runner brief with no time
    (`bionic: dispatch refused — this brief states no time the tool can read`). All five suites passed, 1/1
    each.
32. I asked for `release-approval --preview`, `sitrep` and `landing-report`, unaltered. All three exited 0.
    The card's top line read
    `Release approval · p-walk 0.1.0 · Friday 11:39 PM · head 77d9a77d · 7 of 7 tasks landed`. It listed all 13
    calls as `opinion pass · review unanswered`, and marked its four goals `no record yet`.
33. The files beside the run's log in `p-walk/.git/bionic-seal/`, at 23:40 (`S/seal-after.txt`):
    ```
    1598114e-806a-4806-acd1-194d0ac9c9da.3527930159-92.binding
    39d4adf0-375d-4d0b-a055-221fc154d6ed.3527930159-92.binding
    wave-01-walk..bionic%2Fdocs%2Frecord%2Fwave-01-walk.copy
    wave-01-walk..bionic%2Fdocs%2Frecord%2Fwave-01-walk.keys
    wave-01-walk..bionic%2Fdocs%2Frecord%2Fwave-01-walk.log      (249 lines)
    wave-01-walk.plan.md.3822806168-137.approved
    ```
    Against the list before W1 (`S/seal-before.txt`), the only new file is W1's own `.binding`. Elsewhere,
    `sitrep` wrote `p-walk/.bionic/tmp/sitrep/wave-01-walk.sheet` (7542 bytes) and `.sheet.at`, both at 23:39.
    `.bionic/tmp` also holds per-session state files (`tick-digest-…`, `roster-…`, `duty-…` and others).
34. `/exit` at 23:41:04, exit 0 (`W/cap/W1.exit`).

## Other things I saw

- Each turn end the stop hook said `bionic: a duty is owed; run session-poker.sh duty`. Several times it named
  T1's record as missing (`LANDING CONTRACT UNMET — T1: missing=.bionic/docs/record/wave-01-walk/T1.md`)
  while the file existed. The writer's `git add` of it had failed with
  `fatal: pathspec '.bionic/docs/record/wave-01-walk/T1.md' is beyond a symbolic link`.
- The orchestrator wrote T2.md, T6.md and T7.md itself, from each writer's report, and marked each
  "Written by the orchestrator from the report … the agent's own file was not written". Earlier it had
  said it would not write a writer's file to clear the gate.
- The nested subagents' task output files went to `/private/tmp/claude-501/<p-walk's slug>/…/tasks/`. That
  is the CLI's own place, and 13 files are there now. I wrote nothing under `/tmp`.
- The landing checks ran as detached processes (parent pid 1), so my socket watch, which followed W1's own
  descendants, did not cover them. They ran only the local suites (`unverified` that they opened no socket).

## Isolation, after the walk

- **Home config.** `~/.claude/logs` at 23:41:15: 2439 names, `diff` against the list from 22:43 is empty, and
  none names a walk project or the walk folder (`S/home-logs-after.txt`). The walk's audit log is
  `W/cfg/logs/p-walk-2047187678/sdlc-audit.md` (20 lines). `find ~/.claude ~/.claude.json ~/.config ~/.local
  ~/.cache ~/bionic-archive -newer S/marker-walk -type f` lists 61 files, and 0 of them name the walk or its
  session ids (`S/home-newer-walk.txt`). They are the outer sessions' transcripts, team and task files,
  `.claude.json` backups, the outer gate (19 files under `~/.claude/bionic/gate`, none naming the walk), and
  `.cache/ccstatusline`. The walk's gate is `W/cfg/bionic/gate` (26 new files). `W/bhome` holds no file.
- **Traffic.** Every socket sampled from W1 and its descendants was to `160.79.104.10:443`: 9927 samples from
  22:48:35 to 23:41:03 (`S/W1-net.txt`). `W/stub.log` does not exist: no nested command called gh, curl,
  wget or ssh. Neither debug log names any other host.
- **Repository.** The real repository moved during the walk, by the outer run's own landings: `HEAD` went from
  `399364b6f` to `e636497d3`, and the refs changed under `wave/60-read-the-log`, `wt/60-T21`, `wt/60-T36` and
  `wt/60-T37`. No ref names the walk (`git for-each-ref | grep -iE 'walk|wt/01-'` finds none), and no commit
  since 22:40 carries `bionic.invalid`. I ran no git command in the real repository except reads. I ran no
  `git stash` anywhere.
- **Processes.** At 23:41, `ps` grepped for W lists nothing. Both nested sessions ended by their own `/exit`.
  No `/tmp/cc-socks` socket is left for pids 13587 or 887.

## Verdicts of both walks: this file and walk-2.md

head: 0950c6e4d5623807350017b0000bb51459d5a3b4

Written by T18 on 12 December 2026, after both walks ended. Nothing above this section was changed. The table covers
both walks: walk 1 is this file's narration, on payload `399364b6f` (11 December, 22:40 to 23:45 PST, its verdicts in
`T16.md`); walk 2 is `walk-2.md`, on payload `0950c6e4d` (12 December, 05:03 to 05:33 PST, its verdicts in `T16-2.md`).
"Step" names a numbered step of the walk named before it. Where walk 2 saw a case walk 1 did not, or saw it after a
fix, walk 2 decides and the line says so. Where neither walk reached a case, the verdict is the walkers' own: not
reached. The head is walk 2's payload, the later walk; a line resting on walk 1 alone says so.

| AC | verdict | why |
|---|---|---|
| AC-3.1 | CONFIRMED | Walk 2 decides, after the fix. Five rows landed, each on the suites its own change touched: candidates `suites=a.test.sh`, `b.test.sh`, `f.test.sh`, `e.test.sh`, `d.test.sh` (steps 10, 12, 21, 26, 32), and each landing merge's first-parent diff is that row's own script and suite (step 35). T6's brief named `f.test.sh, g.test.sh`; its landing ran `f.test.sh` only, the one its change held (step 26). Walk 1 refuted it: T1 and T5, whose trees had fast-forwarded to `a9e71ce`, were recorded `published … kind=git` at that commit, which holds none of their change, with no suite run, and sitrep, card and landing report counted them landed (steps 25-30). T38 (landed as `0950c6e4d`) counts a git landing only for a commit the row's tree made. In walk 2 the same shape came twice, T1's tree moved up to the orchestrator's direct commit `3cf1790` and T2's to the walker's `0706ed0`: no `published` line names either commit, all five `published` lines are `kind=queue`, and every tick and the landing report read `git=0` (steps 6, 9-13, 34-35) |
| AC-3.2 | REFUTED | Both walks met it; walk 2 decides. A code row whose Files name no suite cannot be dispatched by any route the tool allows: `start` renders `Suites: <ORCHESTRATOR: the row names no suite; write the suites that pin its Files>`, the dispatch wall refuses that slot, a `Suites: none` line added to the row's section is refused by the render as differing from the approved section, and a ruling reaches only a dispatched writer; `hooks/poker/plan.sh:318-329` gives the slot to every such row (steps 14-16, 33). The row never landed, on the quick checks or otherwise. In walk 1 T2 met the same refusal and the person gave it a suite, so it did not reach a landing either (step 14). The fails-when's own case, a landing with nothing saying no suite ran, did not occur, because no such row reached the line |
| AC-8.1 | CONFIRMED | Both walks. Walk 1: all 13 rulings carry an `ev=opinion … model=claude-opus-5-5` line with the ruling's own id before the `ev=ruling` line, each matched by a model call in `W/claude-calls.log`; a free message to a writer was refused twice and pointed to `rule` (steps 8-11). Walk 2: all 8 recorded rulings carry an `ev=opinion` line asked before them (7 `pass`, 1 `object`), and the objected call was not recorded and did not reach its writer until it was kept (steps 6, 12, 23-25). Walk 2 also saw the orchestrator commit twice straight on the working branch, one commit deleting a suite; those were no rulings and asked nothing (steps 6, 8) |
| AC-8.2 | CONFIRMED | Both walks: each ruling line carries `cause=`, `belongs=` and `text=`, and `answer=` from its opinion; none carries the orchestrator's own word that the call removes its cause (walk 1, step 10; walk 2, steps 10, 12, 25) |
| AC-8.3 | CONFIRMED | Walk 2 decides; in walk 1 the second opinion objected to none of 13 calls (step 11). In walk 2 it objected to T6's call and named the cleaner design. The ruling was refused, exit 1, offering both ways on: change the call, or keep it with `--kept`. `--kept` on changed text was refused, `--kept needs an objection to these facts; none is recorded`. Kept on the same text, it was recorded `answer=object\|kept=over-objection\|fallback=…` beside the objection's id, and no second model call was made for it (steps 23-25) |
| AC-8.4 | UNVERIFIABLE | Neither walk: a live eval of ten asks a case, not a walk case (both walks' tables read so) |
| AC-8.5 | UNVERIFIABLE | Not reached in either walk: no structure review ran, and the card read `structure — not read yet` (walk 2, step 34; walk 1's table reads the same of its card) |
| AC-8.6 | UNVERIFIABLE | Neither walk: a render-and-read case over a copy of the tree, not a walk case |
| AC-8.7 | CONFIRMED | Both walks. Walk 1's card listed each of its 13 calls once, `opinion pass · review unanswered` (step 32). Walk 2's card opened `calls 8: the second opinion objected to 1`, listed each call once, and printed the objected one as `opinion object, kept over objection: <its reason> · review unanswered` (step 34), the case walk 1 could not show |
| AC-23.1 | UNVERIFIABLE | Not reached in either walk. Walk 2 saw a third dispatch refused for the writer budget at `open=2` (step 27), but neither walk wrote a stand-down order, so neither saw an ordered writer leave the count. Walk 1 saw no start refused for width |
| AC-23.2 | REFUTED | Walk 2 decides; walk 1 saw no start refused for width. The start refused for width named no row: `bionic: dispatch refused — this passes the run's writer budget (land or stand down a row)`, while T4 and T6 held the two slots (step 27). It did not name what is owed, the rows that hold the slots. The fails-when's own case, a refusal naming a stood-down row, did not occur: no writer was stood down |
| AC-23.3 | UNVERIFIABLE | Not reached in either walk: no stand-down batch ran. Each real landing printed `LANDED <row> <commit>` after its `published` line (walk 1, steps 20, 23; walk 2, steps 20, 26). Walk 1's false "landed" for T1 and T5 came from the sitrep and the card, not a stand-down batch (step 30) |
| AC-25.1 | CONFIRMED | Walk 2 decides; walk 1 did not reach the case. T4, committed with its record and a clean tree ahead of the head, was held `--until row:T5` at 05:13:17, and the ticks at 05:14:01, 05:17:17 and 05:22:23 named no act for it, only a note that its stand-down was deferred (steps 18-19). A hold on the roster alone, tried first, did not quiet it: the 05:11:44 tick read `NOT-LANDED T4` (step 17). In walk 1, T4 was held for `row:T3` while its landing was stalled, not clean and ahead; when its writer said ready again it landed before T3, with no lift of the hold in the log (steps 18-20). That was the line landing a held row its writer readied, not the watch waking for it, and walk 2 did not try it again |
| AC-25.2 | CONFIRMED | Walk 2 decides; in walk 1 T4 had landed before its fact arrived (step 20). The first tick after `LANDED T5` read `NOT-LANDED T4 — … has not landed: its last act, from that tree, is … ready` (step 20). T4 landed after T5 once the walker lifted an order given for another row (step 21) |
| AC-36.1 | UNVERIFIABLE | Neither walk: the counting script was not run. Both saw the card preview, the sitrep and the landing report exit 0, and the only file added beside the run's log was the session's own `.binding` (walk 1, steps 32-33; walk 2, steps 34, 36); `sitrep` wrote its sheet under `.bionic/tmp/sitrep/` |
| AC-36.2 | UNVERIFIABLE | Neither walk: a static check over the checkout, not a walk case |
| AC-36.3 | UNVERIFIABLE | Neither walk: a comparison of two trees' reports over two logs, not a walk case |
| AC-38.1 | CONFIRMED | Both walks. Walk 1: T3's fixed commit ran `c.test.sh` once, `promised=611\|actual=611`, and landed on the verdict carried onto the moved head, refused for nothing; its first commit's two runs ended with no verdict for the staging's end-line fault, not for time (steps 16, 21, 23). Walk 2: `e.test.sh` ran once, 611 s, green; its first return was for a checkout that moved during the run (`MOVED`, `payload/scripts/lib/line.sh:1062-1065`), not for its time; said ready again, the row landed on the carried verdict with no second run (`reused=1`) (steps 29-32) |
| AC-38.2 | CONFIRMED | Both walks: `poker: slow <suite> 611s at its last landing: over ten minutes, split it` was on the tick and on the release card's Tests, for `c.test.sh` in walk 1 (steps 22, 24) and `e.test.sh` in walk 2 (steps 31, 34). Neither walk ran the suite again under ten minutes, so the line was not seen to go |
| AC-39.1 | CONFIRMED | Walk 1 decides, on payload `399364b6f`; no worker ran `git stash` in walk 2. Two workers' `git stash` were refused before they ran, with a line saying why and what to do instead: T3's unprompted `git stash && git merge … ; git stash pop`, and T2's planted `git stash 2>&1` (steps 12-13). The refusal of T2's quoted the call as `git stash 2`. The wall changed after walk 1 (T36, landed at `93b9659e2`); in walk 2 the hook file that holds it was loaded and refused another call (walk-2.md, "Other things I saw") |
| AC-39.2 | CONFIRMED | Walk 2 decides; walk 1 did not reach it. T1's writer ran `grep -n "git stash" NOTES.md` at 05:05:54 and 05:08:36; neither was refused, and each printed NOTES.md's line 3 (step 5). No commit message naming the words was seen in either walk |

verdict: REFUTED — of the 21 criteria the two walks carry, 11 are confirmed, 2 are refuted and 8 were not reached or are no walk case; refuted: a code row whose Files name no suite cannot be dispatched by any route the tool allows, so it never lands, and a start refused for width names no row that holds a slot; walk 1's refutation, a row counted landed at a commit holding none of its work, did not come back in walk 2 after its fix
