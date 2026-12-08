# Changelog

Earlier releases are recorded as git tags (`v1.4.3` … `v1.8.3`) rather than in this file,
which starts at 1.8.4.

Versioning follows semver from 1.9.0 on:
- **MAJOR** for a `canonical_sdlc_version` bump or an artifact a user must migrate.
- **MINOR** for new capability.
- **PATCH** for a fix, including deleting a check or verb that was itself the defect.

## 2.8.0 — 2026-12-07

This release lands each row on its own check, keeps answers in place of the log's history, reads an agent from the
platform's events, puts every ruling in one checked line, and makes the gate the one limit on the machine's load. A row
that says ready is checked by itself as soon as the machine has room and lands as soon as its own check is green: no
batch, no stack, no order of acceptance, and a red returns only its own row. The kept state beside the log holds answers
in plain lines that awk reads: a record per row, key or act, and still a small entry per suite run. The three hooks with
deadlines hold them under the system shell at 20,000 lines: the commit wall in 2.97 s of 11, the turn end in 0.91 s of
7, the dispatch wall in 1.90 s of 22. An agent is read from its turn's end and its declared time, never from silence.
The release card prints counts and each criterion's own verdict, a finding must state its sentence for the person, and a
ruling names its cause, where it belongs, and whether it removes the cause or fences it. Over the load limit a test run
waits and no writer is stopped.

It is not finished. What a command loads still grows with the run: AC-9.1 is not met, and the person ruled that the
release ships with it reported as not met, the work to meet it carried (D45). The tick, the release card and resume
still miss their times, and against 2.7.0 the tick is about 2 % slower and resume about 5 %. Rows that land side by side
are no longer proved together, and the bisect the design relied on to name the row that broke a whole run names none at
a checkpoint run or at a wave's first regression run. The close command starts 1,021 programs against its ceiling of
1,011, and the suite that holds the ceilings judges seven of the nineteen commands the table lists: AC-11.1 is not met,
and the person ruled that the release ships with it stated as not met, the work to meet it carried (D46). A row whose
suite fails in its own check, where that suite already fails at the head, is taken as a failure the branch already
carries, and lands, when the row's own check log holds no line beginning `FAIL: ` that the head's log lacks; a check
log with no such line lands so whatever the head's log says. The release card and the watch's lines do not name that
suite, and only the row's check log and one note to the orchestrating session do (`research-walk-observations.md`,
question 2; older than this release, carried). When two or more of a session's agents have been kept up with the `hold` verb, the Stop
hook prints `awk: newline in string` and silently drops any stand-down order still unanswered at that turn's end
(`payload/scripts/lib/stop.sh:1009`; older than this release, carried). The new landing line governed none of this run's
own landings: the run was driven by the installed 2.7.0, so the line is proved by its suites and the walk. Every suite
last ran at once at `a295dfea9`, 83 of 85 green; the released head is proved by that run and the own suites of the four
rows after it, which changed only tests and the speed tool; the two suites that rest on the speed tool's builder were
run again on the release's own tree, green. After the plan's approval the person answered ten rounds by T73's reading,
against five, and since then signed in for the walk and ruled one more decision, D46. The tests grew past the size the
plan was approved for, and the person raised their limit (D44).

**The numbers the release steers by.** Each is read from `record/wave-58-full-width-proven/T73.md`, measured at
`60ed666cc`, except where T90 corrected it; T90 and T91 changed only the speed tool and the tests after that reading.
The landings row gives this entry's own landing numbers beside T73's reading.

| target | measured | verdict |
|---|---|---|
| each timed command loads no more on a log of about 11,700 lines than on one of about 1,900 (AC-9.1) | every command that loads the kept state loads more; per 1,000 lines, from 26,771 B (turn end) to 1,159,326 B (close) | not met (D45) |
| the commit wall inside 11 s at 20,000 lines under `/bin/bash` | 2.97 s (2.7.0: 8.23 s) | met |
| the turn end inside 7 s, same length and shell | 0.91 s (2.7.0: 7.84 s, past its cut) | met |
| the dispatch wall inside 22 s, same length and shell | 1.90 s (2.7.0: not timed) | met |
| the tick in 3 s at about 5,850 lines | 4.31 s | missed by 1.31 s |
| the release card in 3 s | 5.87 s | missed by 2.87 s |
| resume in 5 s | 5.86 s | missed by 0.86 s |
| every timed command within its start ceiling, by the speed tool's count, and the suite holding each to it (AC-11.1) | 18 of 19 within; close 1,013 to 1,021 against 1,011; the suite judges 7 of the 19 | not met (D46) |
| the median landing under 15 minutes from ready to landed | 9.1 min over 70 landings at T73's reading (`60ed666cc`); 9.0 min over 73 in this entry's landing numbers (`70a61dfe9`); all made by 2.7.0's line | met, by the old line |
| five stops or fewer after the plan's approval | 10 at T73's reading; since then the walk's sign-in and D46, ruled | missed by 5 or more |

- **Flat load.** At 100 rows, from 1,914 to 20,001 lines, each command loads more per 1,000 lines of log: the tick
  248,447 B, the release card 228,131, resume 314,751, the situation report 225,529, the checked advance 29,323, the
  turn end 26,771, the commit wall 33,126, close 1,159,326, a cold watch pass 323,657, ready 286,038 and the session
  start 449,176 (T73.md §2). close, ready and the session start still read the whole log. The dispatch wall and three
  small hooks load the same bytes from 5,850 lines on. The kept state itself still grows by a small entry for each
  suite run and each verdict, and by one line for each new run name and kept candidate (`research-flat-bytes.md` §1;
  `critic-adversarial-2.md`, finding 7), so its size follows the run's length as well as its rows. What improved, on the
  span from about 1,900 to 11,700 lines: the wave's head before the kept file was rewritten loaded 2.41 to 38.07 MB
  more per command, and this head loads 0.37 to 3.81 MB more (`research-flat-bytes.md` §5; T73.md §2). Between those
  two lengths the kept file grows 193,129 B, where before it grew 2,072,206 B against the log's 2,203,524 (T18.md).
  2.7.0 counted no loads; the one figure for it is a lower bound of 1,885,309 B more per command. Meeting AC-9.1 as
  written takes bounded records per run and per candidate, the landing report's figures folded at landing, the kept
  file split by kind, one read a command, and the facts' readers moved onto answers; that is carried as designed work
  (`research-flat-bytes.md` §4).
- **The hooks.** Each is the middle of three at 20,001 lines under `/bin/bash` 3.2.57, the shell the hooks' first line
  names (T73.md §3). 2.7.0's figures are from `research-measure-270.md` §3, on a copy whose kept state was written
  under bash 5, which is how a session's verbs leave it; on a copy built under `/bin/bash` 2.7.0's hooks took 4.89,
  4.29 and 8.84 s (T19.md). The fix that made the difference is the kept state's key: 2.7.0 keyed it by the shell's
  own print of the fold's functions, which bash 3.2 and bash 5 print differently, so a state one shell wrote was
  rebuilt whole by the other (T87.md).
- **The times.** Each is the middle of three on a 100-row copy of 5,851 lines, at a 1-minute load of 4.3 to 5.2. Each
  steers and none gates, and all three goals are missed (T73.md §4). These times are not comparable with the figures
  2.7.0's entry published: this release's speed tool times every command with its byte counting on, and 2.7.0's tool
  did not, so each time above includes that counting, about 0.2 s on the release card and resume (on the tick its cost
  did not resolve).
  Timed against 2.7.0 with counting off on both sides, alternating in one window (`research-slower-than-270.md`): the
  release card is level, 5.68 to 5.75 s against 5.74 to 5.78 s. The tick is slower by about 0.1 s, about 2 %
  (4.34 to 4.35 s against 4.23 to 4.28 s). Resume is slower by 0.24 to 0.33 s, about 5 % (5.86 to 6.12 s against 5.62
  to 5.81 s). The resume gap is traced to one place this release added: the kept state's scan reads the kept file one
  line at a time in a shell loop (`_present_scan`, payload/scripts/lib/present.sh:203-211), and the tick takes the
  same path. Neither is fixed in this release: the scan is carried with the flat-load work (D45), and timing with the
  counting off with the speed tool's next change.
- **The program starts.** By the speed tool's count on its own copy, against the one table in
  `payload/scripts/lib/ceilings.sh` (T73.md §5; T90.md §3 and §4):

  | command | 2.7.0 | count at the head | ceiling |
  |---|---|---|---|
  | tick | 483 | 460 | 483 |
  | release card | 621 | 612 | 622 |
  | resume | 660 | 635 | 661 |
  | situation report | 421 | 401 | 421 |
  | checked advance | 135 | 132 | 135 |
  | turn end | 36 | 30 | 32 |
  | commit wall | 144 | 141 | 141 |
  | close | 1,049 | 1,021 | 1,011 |
  | kept watch pass | 56 | 54 | 56 |

  The table shows nine of the nineteen keys; the other ten, among them the cold watch pass, ready and the dispatch wall,
  are within their ceilings (T73.md §5). The starts are the same at all four lengths but ready's, 99 or 100 against 113.
  close reads 1,021 in the checkout where T73's clone read 1,013; the cause of the 8 is not traced (T90.md §4). T73
  printed 452 for the kept watch pass because the speed tool's pr copy began with remote refs from the source checkout,
  so its first fetch moved `origin/main` and the counted run was a whole pass; T90 mended the tool, and the kept pass
  starts 54. The turn end's and the commit wall's ceilings stay at 32 and 141. The 36 and 144 that 2.7.0's entry read
  for them on the tool's copy were the tool folding its own handoff line on every run (T4.md), so they are within on the
  tool's copy now. No ceiling was lowered to its new count. The suite that holds the ceilings, tests/flat.test.sh
  §CEILING, judges seven of the nineteen keys, cases C1 to C7; close and the kept watch pass are among the twelve it
  does not judge, so a count over its ceiling there passes the suite. AC-11.1 is not met (T73.md §5), and the person
  ruled that the release ships with it stated as not met, the fix carried to the next release (D46). A hook's starts are
  counted under the tool's bash and its time taken under `/bin/bash`, which starts more programs
  (`critic-adversarial-2.md`, finding 10).
- **Rows that land side by side are no longer proved together.** Two rows that share no file each land on a check that
  never saw the other, so a break that needs both reaches the working branch. The next whole run of every suite finds
  it, at a checkpoint row or at Step 5. It does not name the row: the bisect over landings runs only on a whole run
  that is not a checkpoint run, and only over landings past an earlier regression proof, so at a wave's first
  regression run it names none (`critic-adversarial-2.md`, finding 2). The orchestrator traces the red to its landing by
  hand and a fix row mends it. That is how this run's two reds were found and traced (T72.md). Rows that share a file
  are checked again, one after the other.
- **The whole runs.** Three whole runs of every suite ran. At the 2.7.0 head `8ad16ef6e`, 81 of 81 passed (T1.md). At
  `52dbaa1b`, after the landing line, 84 of 85 passed; door-landing's page check failed because the renderer listed its
  templates in the caller's locale's order, which T85 fixed (orchestrator-notes 141). At `a295dfea9`, after the last
  build row, 83 of 85 passed (T72.md). proof-at-head failed because T87's new key no longer made its stand-in fold
  owed, and T88 mended the cases. flat failed because the speed tool's 11,700-line copy was not built and the builder's
  words were lost; the cause is not found, and T89 makes the builder say why the next time. No whole run was made at
  the released head `e435bc5df`. The proof of that head is the run at `a295dfea9` together with the landing greens of
  the four rows after it, T88, T89, T90 and T91, each on its own suites; the tool reads those as proof of the head and
  refuses a second run. Those four rows changed only tests and the speed tool; nothing under payload/ or hooks/ changed
  after `a295dfea9` (`git diff --stat a295dfea9 e435bc5df`). Of the 83 suites green at `a295dfea9`, two were run again:
  speed and hook-timeout, which rest on the speed tool's builder that T89 and T90 changed, ran once each on the release's
  own tree, `51c0249cc` (`e435bc5df` with the version and this entry), and each read `Gating: 1 passed, 0 failed`, exit
  0 (T78.md). Besides those two, only this row's own suites, doctor, detect and plan-page, ran on that tree; the rest
  of the 83 were not run again (T72.md, the `unrun:` line).
- **The landings.** Every landing of this run went through 2.7.0's batched line: 70 by T73's reading at `60ed666cc`,
  their median 9.1 minutes from ready to landed (T73.md §8), and 73 in this entry's landing numbers at `70a61dfe9`,
  their median 9.0 minutes. That median says nothing of the new line. Mid-run the median read 19 minutes over 15 landings; the person
  kept the 15-minute target and ruled the miss recorded with its cause (D41): rows waited behind one batched line, and
  three of that day's returns were not the row's fault (orchestrator-notes 43). The new line landed real rows only in
  the walk (walk.md; T74.md). The walk ran the tool from the checkout at `e435bc5df` in nested sessions on scratch
  projects inside this repository's `.bionic` folder; the walker repaired its own scratch set-up in the ways T74.md
  lists, so the landings on the first project ran a second time after the walker repaired its suite runner, and the fill
  after a stand-down ran a third round in a new session. On one project five rows said ready within six seconds and each
  was checked in its own tree. The first landed while the four other checks still ran; the two rows that shared no file
  with it carried their verdicts to the new base, and the row that shared a file with it was checked again on top of it
  before it landed. On a second project a row whose own change failed its suite was returned on a second red and two
  other rows landed, though no green check ran while the red one did. A planted red that failed at the head too was
  judged standing and its row landed: the first older defect named under "It is not finished".
- **The stops.** By T73's reading the person had answered ten rounds after the plan's approval, on eight decisions
  (T73.md §7): how much the code may grow (D37, D39, which set 25,000 characters), the limit on writers and then on the
  load (D40, three rounds), the landing target (D41), the release check's quadratic fold (D42), whether the instruction
  pages may grow (D43), whether the tests may grow past their approved size (D44), and whether the release ships with
  flat load not met (D45). Two rounds of the landing goal's ask closed with no `by=` in the log; if the person answered
  both, the count is 12. Since that reading the person gave the walk's sign-in, an act recorded as the approval
  `walk-sign-in`, and was asked one more decision, D46: whether the release ships with AC-11.1 stated not met. The
  person ruled that it does, the work to meet it carried to the next release.
- **What 2.7.0 claimed, and what this run showed.** This run was the first driven by 2.7.0
  (`claims-2.7.0.md`, T79.md). Of its seven claims, two held: an overrun lands with its number, and a late turn end is
  quiet. Two failed. The session was woken for agents at work: a stand-down for the load stopped writers 21 times, and
  the patrol woke for agents whose work was on disk. The whole-run rule and the release check failed in three places,
  among them a regression row that cannot land once fix rows move the head. Three were not exercised: the standing
  approval, the commit wall in time (the log is too short to show it), and the shorter release card. Of the nine issues
  closed at 2.7.0, none came back, five were seen not to, and four were not exercised.

**The sizes.** Read at `e435bc5df`, the head after the last fix row, against `v2.7.0` (`8ad16ef6e`), by
`bash tests/lib/release-check.sh --count <commit>`, which prints `tests code executable comment tools`:
`2802871 2614982 1938043 676939 24661` before and `2927023 2633317 1963026 670291 26731` at `e435bc5df`. This entry's
own row adds no counted text.

| what | before | after | limit | delta |
|---|---|---|---|---|
| executable code | 1,938,043 | 1,963,026 | 1,938,043 plus the 25,000 the person named (D39) | +24,983, 17 under |
| tests | 2,802,871 | 2,927,023 | a refusal point of 125,900 over the release (D44) | +124,152, 1,748 under |
| workshop (`tools/`) | 24,661 | 26,731 | the rows' `tools-` marks net to 1,850, with an overrun of 300 the plan's header allows | +2,070: 220 over the net, inside the overrun, listed |
| comments | 676,939 | 670,291 | no more than before | −6,648 |

The tests' limit was 108,900 over the release when the plan was approved. When the rows still to land needed more, the
person raised it to 125,900 (D44); no verb raises an allowance after the plan's approval, so it was applied by hand in
the approved plan's kept copy and declared (orchestrator-notes 194). The instruction pages a session loads grew from
177,959 to 179,523 B on the person's ruling that they may grow where a requirement calls for page text (D43;
orchestrator-notes 218).

**What you do when you upgrade.**
- **Update the plugin and restart Claude Code with no agent out.** The turn end, the watch hook, the walls and the
  landing line changed, and a session reads its hooks when it starts.
- **The kept state is rebuilt once.** Its file is now plain lines (`present/v3`) and its key is present.sh's own text,
  so the first command after the upgrade folds the log whole once. Any later release that edits present.sh, even a
  comment, costs the same one read.
- **The landing line has no drainer.** `ready` starts the row's own check, whose log is
  `record/<wave>/line/<row>.check.log`. `spawn-worktree.sh drain` is no verb and exits 2. A returned row whose writer
  has been stood down goes back to pending with its tree kept, for a fresh writer. Logs that hold the old `batch`,
  `drain` and `carry` lines still read.
- **No writer is stopped for the load.** The `LOAD` wake and the stand-down are gone; over the limit no writer is
  offered and a run waits at the gate. The gate learns the load a run adds from the runs that end after the upgrade;
  until it has readings, its factor is 1.
- **A ruling needs its shape.** `rule` and `decisions rule --own` take `--cause '<why>'`, `--belongs '<where>'`, and
  `--removes` or `--fences '<what it leaves>'`, and refuse a ruling without them. A row born on the orchestrator's own
  call (`task-add --born own`) is refused unless its section's `cause:` line states where it belongs and whether it
  removes the cause or fences it.
- **A finding the table sends to fix or defer needs a `sentence:` line**, the plain sentence the person reads. A walk
  or criteria record uses CONFIRMED, REFUTED, UNVERIFIABLE or WAIVED, in any case; other words are refused when the
  record is registered.
- **Who raises the fix cap.** With no `fix-cap-raiser:` in the plan's header, the orchestrator raises it, one logged
  line a raise, and the release card lists each. Write `fix-cap-raiser: person` to keep it the person's.
- **New verb forms.** `decisions put D<n> '<title>' … --grants <option>=<approval>:<words>` declares the approval an
  option grants, recorded when the person rules that option. `instruct dispose I<n> carried <path>` and
  `--by D<n>` end a standing instruction without new typed words.
- **With a limit on writers, list the agents after you stop a stood-down writer, then start the next row.** The dispatch
  wall frees a stopped writer's slot only on a reading of the agents panel (ListAgents) taken after the stop. Without
  one, the next row's dispatch is refused until the stopped writer's row lands, and the refusal's "land or stand down an
  open row first" names a row already stood down.
- **A control byte typed into a logged value is recorded as a space.** Line feed and carriage return are still
  refused.
- The plan format stays at `canonical_sdlc_version: 15`. It is a minor release.

### What shipped

**A row lands on its own check** (`adr-109`).
- `ready` starts the row's own check under a lock of its own: a candidate built on the head in a landing tree, the
  row's checks, the release judgment and its suites through the gate. The drainer, the batch, the stack, the drain
  lock and the order of acceptance are deleted, 13,692 bytes of code (T25.md).
- At publish, a verdict proved on an older head stands while no landing since changed a file the row changes. The
  candidate is rebuilt on the head and its greens recorded again with `carried=` naming the commit they were proved
  at. A shared file sends the row back to be checked again, alone.
- A new red runs once more and returns its own row on a second red; a suite with no result twice stalls its own row;
  no other row is returned or held. The landing calls no bisect.
- The gate answers each landing by the room there is, not the oldest first.
- A check that cannot record its row's return leaves a `stopped:` line, and the tick owes one `NOT-LANDED` wake and
  starts no check for that row at that commit.
- The landing report splits each landing's wait into queued, at the gate, suites and rework, with each part's median
  and 75th percentile, and names the suites that held the room. Each verdict carries `starts=`, the time twenty
  program starts took when the run began.
- It supersedes ADR-089's one drainer, and amends ADR-045's order of acceptance and ADR-060's width for the oldest
  landing.

**The kept state holds answers** (`adr-110`).
- One fold keeps a record per row and per landing attempt, the latest verdict per commit and suite, sets, counts,
  running sums, the last room and stop, and one entry per ruling, dispatch, decision, birth and person's act. The same
  fold runs over the whole log when the kept file cannot be used. The landing lines and `line_lines` are gone.
- The kept file is one record a line: the shell reads its head lines and awk the rest. Its key is present.sh's own
  source text, the reader's identity and the three programs other files lend the fold, so bash 3.2 and bash 5 read
  each other's state forward.
- The speed tool times each hook under the shell its first line names, times the dispatch wall, prints the bytes each
  command loads beside its seconds, counts on its own copy with its own `HOME`, and a copy it cannot build says why.
- `SC_CEILING` in `payload/scripts/lib/ceilings.sh` is the one table of start ceilings; `tests/lib/starts.ceiling` is
  deleted, and the release check reads the table.
- The third refusal of the wall for time in a row prints the doctor's command and the verb that declares a hand act.
- It amends ADR-107.

**An agent is read, not inferred** (`adr-111`).
- The stop hook writes one `turn-end/v1` line a turn end, and the watch hook signals the live watcher, whose pass runs
  at once. An unmet end is owed once.
- Nothing is concluded from how long an agent has written nothing: the quiet arm is deleted, and an agent is named only
  when it stops undelivered or runs past its declared time. A plan with no task table owes no reading.
- A writer whose row waits on the line and whose turn has ended is stood down, and the tick counts its slot free. The
  dispatch wall counts the slot free once the orchestrator has listed the agents (ListAgents) after the stop, and
  otherwise holds it until the row lands; nothing the tool prints says so yet. In the walk a fill was admitted 3 min 34
  s before the stopped writer's check ended with that reading, and without it waited for the landing, 4 min 01 s and 4
  min 37 s after its refusal (walk.md, "The fill after a stand-down"). One count read by the tick, the dispatch wall and
  the turn-end wall is carried, the first fix of the next release.
- A run only the orchestrator can move wakes once with `STUCK`, naming the regression and the reviews it owes.
- The watcher stamps each pass's end and length, the doctor draws one stopped past three intervals, and a slow pass is
  followed by an equal rest.
- The width question is not asked while every waiting row waits only on the person.
- It amends ADR-105's quiet agent.

**A ruling is one checked line** (`adr-112`).
- A ruling states its cause, where it belongs, and whether it removes the cause or fences it, with what a fence leaves.
  The card counts the run's rulings and names each fence.
- The release card prints one line per kind of hand act with its count and writes the list to
  `record/<wave>/hand-acts.md`; landings print as one line.
- A finding the table sends to fix or defer carries its sentence, and the card prints it with no fallback.
- Each criterion's cell reads that criterion's own verdict, and the overall result is the worst one not waived.
- A walk or criteria record in unknown words is refused where it is registered, and a row that registers one cannot
  land while every criterion reads pending.
- A standing instruction ends by the person's words, a ruled decision that names it, or being carried; the cap's
  raiser is a setting; a decision's option can grant an approval; the test for every judgment call is one paragraph
  on the skill's page.

**The load has one limit** (`adr-113`).
- The tick's stand-down for the load, its hold test, its duty and its rank in the watcher's wake are deleted.
- A suite is promised its kept processor cores times a factor the gate learns at each run's end, the load one kept core
  adds on this machine. Beside an admitted run the promise is whole; alone, a run never waits on its own promise. An
  open writer is held the middle of the kept costs times the same factor. Measured on this run's readings, the
  promise's bias fell from +3.21 points of load to +0.14 (T83.md).
- It supersedes decision 5 of ADR-077 and amends its decision on the promise.

**Smaller fixes.** The release check's fold of white space reads line by line: the changelog, 938 KB, took over six
minutes and a text of 1,000,000 bytes now folds in under a second (T84). The renderer lists its templates in one order
whatever the caller's locale (T85). The three doors to the kept answers set their own word separator, so under bash 3.2
a caller's tab separator no longer joins the options they pass on (T86). The close archives nothing of an epic whose
plan names a wave not yet delivered (T47). A whole run answers every checkpoint row it was started for, and a green one
closes them (T63). The one-reader check refuses any program given the log outside `lib/log.sh`, and a late wall's parent
writes its one answer (T65, T66). The 2.7.0 decision records, design and requirements are promoted into `docs/`; the
commit wall that refused them seven times at the last close was out of time on wave 57's log, not refusing on a rule
(T64).

### The reviews

Rendered from the plan's review and waiver lines, in the order they were registered.

- adversarial review, whole: fail at 60ed666c by T77, 2026-12-07T19:14:12Z (`critic-adversarial.md`)
- structure review, whole: flag at 60ed666c by T77, 2026-12-07T19:14:14Z (`critic-structure.md`)
- adversarial review, whole: flag at e435bc5d by T77, 2026-12-07T19:48:34Z (`critic-adversarial-2.md`)
- structure review, whole: flag at e435bc5d by T77, 2026-12-07T19:48:36Z (`critic-structure-2.md`)
- evidence review, whole: flag at e435bc5d by T76, 2026-12-07T20:12:38Z (`auditor-evidence.md`)
- evidence review, whole: flag at e435bc5d by T76, 2026-12-07T21:30:02Z (`auditor-evidence-2.md`)
- evidence review, piece: flag at 70a61dfe by T76-r2, 2026-12-07T22:31:48Z (`auditor-evidence-3.md`)
- adversarial review, piece: flag at 70a61dfe by T77-r2, 2026-12-07T22:35:35Z (`critic-adversarial-3.md`)
- structure review, piece: flag at 70a61dfe by T77-r2, 2026-12-07T22:35:37Z (`critic-structure-3.md`)
- evidence review, piece: pass at fef688af by T76-r3, 2026-12-08T00:18:53Z (`auditor-evidence-4.md`)

### Known limits

Rendered from the plan's deferred findings, each its stated sentence, in the order they were registered. The four
after them are written by hand: the limits the entry's opening states that no deferral carries.

- An agent that stops without its stop being recorded, and whose brief states no time the tool can read, can sit unnoticed with nothing reminding you of it.
- When tests break after several changes land side by side, the tool does not say which change broke them: the first full test run of a release has nothing to compare against.
- Once fixes land after the full test run, that run's task cannot be closed by the tool, and nothing lets you run it again for the new state.
- With a limit on writers, the tool names the next row to start as soon as a finished writer is stood down, then refuses that start until the writer's row has landed or you list the agents after stopping it; nothing the tool prints says to do that.
- Two instruction pages give different tests for which decisions are the person's, so a call that was theirs can be made for them.
- If the saved summary of the run cannot be read, some reports say nothing was landed or proved, where they should read the full record or say they could not tell.
- A change that breaks a test suite can land as an old known failure, when that suite prints another suite's result line before it breaks and already had a failing test.
- A change whose test fails can still land when that test already fails on the branch and the change's own check prints no line beginning `FAIL: `; the release card does not name the test.
- What a command loads still grows with the length of the run's log: the flat-load criterion (AC-9.1) is not met, and the release ships with it stated as not met on the person's ruling (D45), the work to meet it carried.
- The tick, the release card and resume still miss their times at about 5,850 lines of log (4.31 s against 3, 5.87 s against 3 and 5.86 s against 5), and against 2.7.0 the tick is about 2 % slower and resume about 5 %.
- The close command starts 1,021 programs against its ceiling of 1,011, and the test that holds the ceilings judges only seven of the nineteen commands the table lists, close not among them, so a count over its ceiling there passes: the start-ceiling criterion (AC-11.1) is not met, and the release ships with it stated as not met on the person's ruling (D46), the work to meet it carried.
- When two or more of a session's agents have been kept up with the `hold` verb, the Stop hook prints `awk: newline in string` and drops any stand-down order still unanswered at that turn's end.

### The landing numbers

`landing-report --rows` at 70a61dfe9110f62c2778123e925c0ef6894f1c08 on 2026-12-08T00:00:03Z:

```
landings: queue=73 hand=0 git=0 · ready-to-landed median=9.0m p75=16.5m max=91.8m · runs: green=162 red=1 none=0 discarded=0 red-then-green=0 run=494 absent=0 reused=0 · waited median=51s · killed=2
T22 queue ready=2026-12-06T21:30:28Z landed=2026-12-06T21:37:47Z minutes=7.3 runs=2 line=0.5 build=0.0 suites=6.8 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=2
  gate.test.sh green promised=70s actual=58s ratio=0.83
  session-poker-5.test.sh green promised=307s actual=347s ratio=1.13
T48 queue ready=2026-12-06T21:47:37Z landed=2026-12-06T22:11:07Z minutes=23.5 runs=3 line=1.4 build=0.1 suites=16.2 rework=5.7 publish=0.0 nodrain=0.0 gate=3.6 width=2
  release-approval-2.test.sh green promised=522s actual=464s ratio=0.89
  close-out-3.test.sh green promised=235s actual=278s ratio=1.18
  landing-line-1.test.sh green promised=222s actual=293s ratio=1.32
T6 queue ready=2026-12-06T22:05:33Z landed=2026-12-06T22:19:33Z minutes=14.0 runs=2 line=6.2 build=0.0 suites=7.8 rework=0.0 publish=0.0 nodrain=0.0 gate=1.6 width=1
  log.test.sh green promised=9s actual=18s ratio=2.00
  session-poker-5.test.sh green promised=353s actual=351s ratio=0.99
T2 queue ready=2026-12-06T22:20:50Z landed=2026-12-06T22:23:18Z minutes=2.5 runs=1 line=0.5 build=0.0 suites=1.9 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=5
  speed.test.sh green promised=161s actual=116s ratio=0.72
T20 queue ready=2026-12-06T21:39:51Z landed=2026-12-06T22:29:31Z minutes=49.7 runs=3 line=3.6 build=0.1 suites=5.7 rework=40.3 publish=0.0 nodrain=0.0 gate=0.0 width=6
  landing-line-2.test.sh red promised=107s actual=173s ratio=1.62
  log.test.sh green promised=5s actual=10s ratio=2.00
  landing-line-3.test.sh green promised=80s actual=102s ratio=1.27
T58 queue ready=2026-12-06T22:30:28Z landed=2026-12-06T22:40:02Z minutes=9.6 runs=2 line=0.5 build=0.1 suites=3.6 rework=5.4 publish=0.0 nodrain=0.0 gate=0.0 width=3
  inbox.test.sh green promised=37s actual=40s ratio=1.08
  session-poker-6.test.sh green promised=254s actual=212s ratio=0.83
T45 queue ready=2026-12-06T22:37:39Z landed=2026-12-06T22:56:13Z minutes=18.6 runs=1 line=2.9 build=0.0 suites=15.6 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=4
  watch.test.sh green promised=594s actual=936s ratio=1.58
T36 queue ready=2026-12-06T23:09:58Z landed=2026-12-06T23:12:33Z minutes=2.6 runs=4 line=0.5 build=0.0 suites=2.0 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=5
  landing-gate.test.sh green promised=13s actual=19s ratio=1.46
  session-sweeper.test.sh green promised=10s actual=16s ratio=1.60
  stop.test.sh green promised=87s actual=121s ratio=1.39
  stop-orders.test.sh green promised=11s actual=18s ratio=1.64
T27 queue ready=2026-12-06T23:49:10Z landed=2026-12-07T00:00:10Z minutes=11.0 runs=2 line=0.5 build=0.0 suites=10.4 rework=0.0 publish=0.1 nodrain=0.0 gate=0.0 width=3
  landing-line-1.test.sh green promised=195s actual=215s ratio=1.10
  door-landing-2.test.sh green promised=642s actual=624s ratio=0.97
T21 queue ready=2026-12-06T23:55:28Z landed=2026-12-07T00:09:47Z minutes=14.3 runs=1 line=6.0 build=0.2 suites=5.8 rework=2.4 publish=0.0 nodrain=0.0 gate=3.6 width=1
  landing-line-3.test.sh green promised=124s actual=131s ratio=1.06
T60 queue ready=2026-12-06T23:29:40Z landed=2026-12-07T00:19:47Z minutes=50.1 runs=2 line=11.2 build=0.2 suites=7.7 rework=31.0 publish=0.0 nodrain=0.0 gate=0.0 width=5
  close-out-1.test.sh green promised=396s actual=463s ratio=1.17
  session-poker-5.test.sh green promised=172s actual=330s ratio=1.92
T69 queue ready=2026-12-07T00:21:09Z landed=2026-12-07T00:43:14Z minutes=22.1 runs=3 line=0.6 build=0.1 suites=21.4 rework=0.0 publish=0.0 nodrain=0.0 gate=4.5 width=6
  flat.test.sh green promised=407s actual=394s ratio=0.97
  release-approval-2.test.sh green promised=443s actual=409s ratio=0.92
  close-out-3.test.sh green promised=147s actual=209s ratio=1.42
T71 queue ready=2026-12-07T00:21:25Z landed=2026-12-07T00:51:00Z minutes=29.6 runs=0 line=22.3 build=0.1 suites=7.1 rework=0.0 publish=0.1 nodrain=0.0 gate=0.0 width=-
T42 queue ready=2026-12-07T00:03:26Z landed=2026-12-07T00:51:00Z minutes=47.6 runs=0 line=32.4 build=0.1 suites=7.1 rework=7.9 publish=0.1 nodrain=0.0 gate=0.0 width=-
T8 queue ready=2026-12-07T00:29:06Z landed=2026-12-07T00:51:01Z minutes=21.9 runs=6 line=14.7 build=0.1 suites=7.1 rework=0.0 publish=0.1 nodrain=0.0 gate=0.0 width=7
  landing-line-2.test.sh green promised=189s actual=247s ratio=1.31
  log.test.sh green promised=9s actual=14s ratio=1.56
  watch-hook.test.sh green promised=114s actual=200s ratio=1.75
  doctor-patrol.test.sh green promised=18s actual=50s ratio=2.78
  watch-wake.test.sh green promised=223s actual=271s ratio=1.22
  flat.test.sh green promised=217s actual=425s ratio=1.96
T44 queue ready=2026-12-07T00:42:01Z landed=2026-12-07T01:28:29Z minutes=46.5 runs=3 line=9.7 build=0.1 suites=15.6 rework=21.1 publish=0.0 nodrain=0.0 gate=2.8 width=3
  watch.test.sh green promised=630s actual=459s ratio=0.73
  session-poker-5.test.sh green promised=418s actual=311s ratio=0.74
  watch-wake.test.sh green promised=271s actual=235s ratio=0.87
T4 queue ready=2026-12-07T00:59:01Z landed=2026-12-07T01:34:43Z minutes=35.7 runs=1 line=16.0 build=0.0 suites=5.7 rework=14.1 publish=0.0 nodrain=0.0 gate=0.0 width=6
  flat.test.sh green promised=284s actual=337s ratio=1.19
T61 queue ready=2026-12-07T01:27:13Z landed=2026-12-07T01:41:29Z minutes=14.3 runs=3 line=1.8 build=6.3 suites=6.2 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=5
  session-poker-5.test.sh green promised=192s actual=370s ratio=1.93
  units.test.sh green promised=101s actual=104s ratio=1.03
  session-poker-4.test.sh green promised=185s actual=197s ratio=1.06
T9 queue ready=2026-12-07T01:22:19Z landed=2026-12-07T01:52:51Z minutes=30.5 runs=1 line=12.9 build=0.0 suites=6.2 rework=11.4 publish=0.0 nodrain=0.0 gate=0.0 width=4
  flat.test.sh green promised=288s actual=369s ratio=1.28
T43 queue ready=2026-12-07T02:07:12Z landed=2026-12-07T02:15:33Z minutes=8.3 runs=3 line=0.5 build=0.0 suites=7.8 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=7
  watch.test.sh green promised=255s actual=468s ratio=1.84
  watch-hook.test.sh green promised=127s actual=225s ratio=1.77
  watch-wake.test.sh green promised=181s actual=252s ratio=1.39
T59 queue ready=2026-12-07T02:07:18Z landed=2026-12-07T02:23:50Z minutes=16.5 runs=2 line=9.3 build=0.2 suites=5.6 rework=1.4 publish=0.0 nodrain=0.0 gate=0.0 width=4
  inbox.test.sh green promised=28s actual=48s ratio=1.71
  session-poker-5.test.sh green promised=334s actual=334s ratio=1.00
T47 queue ready=2026-12-07T02:19:34Z landed=2026-12-07T02:31:53Z minutes=12.3 runs=0 line=4.8 build=0.1 suites=7.4 rework=0.0 publish=0.0 nodrain=0.0 gate=1.0 width=-
T3 queue ready=2026-12-07T02:21:30Z landed=2026-12-07T02:31:53Z minutes=10.4 runs=0 line=2.9 build=0.1 suites=7.4 rework=0.0 publish=0.0 nodrain=0.0 gate=1.0 width=-
T7 queue ready=2026-12-07T02:23:25Z landed=2026-12-07T02:31:54Z minutes=8.5 runs=4 line=1.0 build=0.1 suites=7.4 rework=0.0 publish=0.0 nodrain=0.0 gate=1.0 width=3
  archive.test.sh green promised=3s actual=7s ratio=2.33
  flat.test.sh green promised=376s actual=441s ratio=1.17
  speed.test.sh green promised=106s actual=202s ratio=1.91
  hook-timeout.test.sh green promised=286s actual=254s ratio=0.89
T46 queue ready=2026-12-07T02:30:19Z landed=2026-12-07T02:34:31Z minutes=4.2 runs=2 line=2.1 build=0.0 suites=2.0 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=4
  patrol-duties-gate.test.sh green promised=99s actual=69s ratio=0.70
  stop.test.sh green promised=117s actual=118s ratio=1.01
T28 queue ready=2026-12-07T02:55:07Z landed=2026-12-07T02:56:38Z minutes=1.5 runs=1 line=0.5 build=0.0 suites=1.0 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=3
  gate.test.sh green promised=55s actual=57s ratio=1.04
T64 queue ready=2026-12-07T02:57:41Z landed=2026-12-07T02:58:13Z minutes=0.5 runs=0 line=0.5 build=0.0 suites=0.0 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=-
T82 queue ready=2026-12-07T02:56:00Z landed=2026-12-07T03:04:32Z minutes=8.5 runs=4 line=1.2 build=0.1 suites=4.0 rework=3.2 publish=0.0 nodrain=0.0 gate=0.0 width=4
  stop.test.sh green promised=105s actual=124s ratio=1.18
  reader.test.sh green promised=43s actual=77s ratio=1.79
  gate.test.sh green promised=42s actual=67s ratio=1.60
  watch-wake.test.sh green promised=263s actual=240s ratio=0.91
T16 queue ready=2026-12-07T03:17:57Z landed=2026-12-07T03:25:52Z minutes=7.9 runs=3 line=0.5 build=0.1 suites=7.3 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=4
  flat.test.sh green promised=499s actual=402s ratio=0.81
  reader.test.sh green promised=66s actual=91s ratio=1.38
  release-approval-2.test.sh green promised=379s actual=439s ratio=1.16
T23 queue ready=2026-12-07T02:14:28Z landed=2026-12-07T03:46:18Z minutes=91.8 runs=0 line=9.0 build=0.2 suites=19.7 rework=62.8 publish=0.0 nodrain=0.0 gate=2.4 width=-
T53 queue ready=2026-12-07T03:22:01Z landed=2026-12-07T03:46:18Z minutes=24.3 runs=11 line=4.4 build=0.1 suites=19.7 rework=0.0 publish=0.0 nodrain=0.0 gate=2.4 width=3
  landing-line-1.test.sh green promised=148s actual=247s ratio=1.67
  landing-line-2.test.sh green promised=218s actual=213s ratio=0.98
  landing-line-3.test.sh green promised=103s actual=151s ratio=1.47
  door-landing.test.sh green promised=584s actual=611s ratio=1.05
  session-poker-5.test.sh green promised=346s actual=406s ratio=1.17
  close-replay-single.test.sh green promised=58s actual=51s ratio=0.88
  rehearsal-failed-review.test.sh green promised=966s actual=966s ratio=1.00
  pr-route.test.sh green promised=361s actual=370s ratio=1.02
  release-approval-2.test.sh green promised=439s actual=517s ratio=1.18
  session-poker-6.test.sh green promised=254s actual=248s ratio=0.98
  session-poker-4.test.sh green promised=197s actual=188s ratio=0.95
T38 queue ready=2026-12-07T03:30:35Z landed=2026-12-07T04:01:20Z minutes=30.8 runs=5 line=16.3 build=0.0 suites=7.2 rework=7.2 publish=0.0 nodrain=0.0 gate=0.0 width=7
  session-poker-5.test.sh green promised=203s actual=326s ratio=1.61
  session-poker.test.sh green promised=16s actual=39s ratio=2.44
  watch.test.sh green promised=230s actual=432s ratio=1.88
  exits.test.sh green promised=9s actual=20s ratio=2.22
  watch-wake.test.sh green promised=122s actual=241s ratio=1.98
T24 queue ready=2026-12-07T04:11:06Z landed=2026-12-07T04:15:42Z minutes=4.6 runs=3 line=0.5 build=0.1 suites=4.1 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=6
  landing-line-2.test.sh green promised=134s actual=238s ratio=1.78
  landing-line-1.test.sh green promised=181s actual=241s ratio=1.33
  worktree.test.sh green promised=39s actual=71s ratio=1.82
T84 queue ready=2026-12-07T04:10:32Z landed=2026-12-07T04:19:03Z minutes=8.5 runs=2 line=2.3 build=0.1 suites=2.6 rework=3.5 publish=0.0 nodrain=0.0 gate=0.5 width=1
  said.test.sh green promised=5s actual=4s ratio=0.80
  proof-at-head.test.sh green promised=137s actual=121s ratio=0.88
T26 queue ready=2026-12-07T04:20:53Z landed=2026-12-07T04:27:00Z minutes=6.1 runs=2 line=0.5 build=0.1 suites=5.6 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=6
  landing-line-2.test.sh green promised=170s actual=197s ratio=1.16
  session-poker-5.test.sh green promised=278s actual=332s ratio=1.19
T83 queue ready=2026-12-07T04:22:36Z landed=2026-12-07T04:37:42Z minutes=15.1 runs=2 line=5.4 build=0.1 suites=5.1 rework=4.5 publish=0.0 nodrain=0.0 gate=0.0 width=7
  gate.test.sh green promised=57s actual=59s ratio=1.04
  session-poker-5.test.sh green promised=218s actual=303s ratio=1.39
T40 queue ready=2026-12-07T05:10:18Z landed=2026-12-07T05:18:14Z minutes=7.9 runs=3 line=0.5 build=0.0 suites=7.4 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=4
  stop-orders.test.sh green promised=31s actual=40s ratio=1.29
  session-poker-5.test.sh green promised=327s actual=336s ratio=1.03
  watch.test.sh green promised=165s actual=440s ratio=2.67
T17 queue ready=2026-12-07T05:09:01Z landed=2026-12-07T05:25:50Z minutes=16.8 runs=4 line=5.4 build=0.1 suites=6.9 rework=4.4 publish=0.0 nodrain=0.0 gate=0.0 width=5
  session-poker-5.test.sh green promised=243s actual=360s ratio=1.48
  session-poker-3.test.sh green promised=192s actual=259s ratio=1.35
  flat.test.sh green promised=259s actual=412s ratio=1.59
  reader.test.sh green promised=74s actual=94s ratio=1.27
T49 queue ready=2026-12-07T05:22:52Z landed=2026-12-07T05:35:16Z minutes=12.4 runs=0 line=3.5 build=0.1 suites=8.8 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=-
T25 queue ready=2026-12-07T05:15:24Z landed=2026-12-07T05:35:17Z minutes=19.9 runs=5 line=4.9 build=0.1 suites=8.8 rework=6.1 publish=0.0 nodrain=0.0 gate=0.0 width=6
  release-approval-2.test.sh green promised=273s actual=426s ratio=1.56
  landing-line-2.test.sh green promised=229s actual=222s ratio=0.97
  landing-line-3.test.sh green promised=111s actual=146s ratio=1.32
  door-landing.test.sh green promised=470s actual=527s ratio=1.12
  log.test.sh green promised=9s actual=15s ratio=1.67
T39 queue ready=2026-12-07T05:35:23Z landed=2026-12-07T05:43:04Z minutes=7.7 runs=1 line=0.5 build=0.0 suites=7.2 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=7
  watch.test.sh green promised=220s actual=428s ratio=1.95
T37 queue ready=2026-12-07T06:13:27Z landed=2026-12-07T06:22:48Z minutes=9.3 runs=3 line=0.5 build=0.0 suites=8.8 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=5
  watch.test.sh green promised=455s actual=525s ratio=1.15
  landing-gate.test.sh green promised=17s actual=20s ratio=1.18
  session-poker-5.test.sh green promised=344s actual=397s ratio=1.15
T50 queue ready=2026-12-07T06:28:51Z landed=2026-12-07T06:36:48Z minutes=8.0 runs=1 line=0.6 build=0.1 suites=7.3 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=2
  release-approval-2.test.sh green promised=459s actual=437s ratio=0.95
T10 queue ready=2026-12-07T06:37:40Z landed=2026-12-07T06:45:02Z minutes=7.4 runs=2 line=0.5 build=0.0 suites=6.8 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=6
  flat.test.sh green promised=347s actual=406s ratio=1.17
  landing-line-1.test.sh green promised=149s actual=239s ratio=1.60
T11 queue ready=2026-12-07T07:09:28Z landed=2026-12-07T07:17:05Z minutes=7.6 runs=3 line=0.5 build=0.0 suites=7.0 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=6
  flat.test.sh green promised=434s actual=418s ratio=0.96
  landing-line-2.test.sh green promised=200s actual=239s ratio=1.20
  gate.test.sh green promised=59s actual=79s ratio=1.34
T51 queue ready=2026-12-07T07:16:50Z landed=2026-12-07T07:26:01Z minutes=9.2 runs=2 line=0.8 build=0.0 suites=7.1 rework=1.2 publish=0.0 nodrain=0.0 gate=0.0 width=7
  release-approval-2.test.sh green promised=219s actual=424s ratio=1.94
  session-poker-5.test.sh green promised=225s actual=324s ratio=1.44
T41 queue ready=2026-12-07T07:34:37Z landed=2026-12-07T07:42:57Z minutes=8.3 runs=3 line=0.5 build=0.0 suites=7.8 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=7
  session-poker-5.test.sh green promised=275s actual=355s ratio=1.29
  brief-file.test.sh green promised=33s actual=38s ratio=1.15
  watch.test.sh green promised=233s actual=464s ratio=1.99
T54 queue ready=2026-12-07T08:25:18Z landed=2026-12-07T08:32:55Z minutes=7.6 runs=2 line=0.5 build=0.1 suites=7.0 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=8
  reader.test.sh green promised=31s actual=63s ratio=2.03
  release-approval-2.test.sh green promised=255s actual=422s ratio=1.65
T55 queue ready=2026-12-07T08:50:28Z landed=2026-12-07T08:54:13Z minutes=3.8 runs=2 line=0.5 build=0.1 suites=3.2 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=5
  session-poker-4.test.sh green promised=119s actual=188s ratio=1.58
  brief-file.test.sh green promised=31s actual=38s ratio=1.23
T12 queue ready=2026-12-07T09:11:25Z landed=2026-12-07T09:18:59Z minutes=7.6 runs=2 line=0.5 build=0.1 suites=7.0 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=7
  flat.test.sh green promised=274s actual=417s ratio=1.52
  landing-line-2.test.sh green promised=157s actual=240s ratio=1.53
T85 queue ready=2026-12-07T09:12:36Z landed=2026-12-07T09:43:35Z minutes=31.0 runs=1 line=7.5 build=0.1 suites=8.8 rework=14.5 publish=0.0 nodrain=0.0 gate=0.0 width=5
  door-landing.test.sh green promised=567s actual=529s ratio=0.93
T14 queue ready=2026-12-07T09:12:36Z landed=2026-12-07T09:51:27Z minutes=38.9 runs=3 line=12.4 build=0.0 suites=7.2 rework=19.1 publish=0.0 nodrain=0.0 gate=0.0 width=7
  landing-line-1.test.sh green promised=184s actual=259s ratio=1.41
  flat.test.sh green promised=411s actual=432s ratio=1.05
  close-out-3.test.sh green promised=134s actual=253s ratio=1.89
T5 queue ready=2026-12-07T10:35:43Z landed=2026-12-07T10:45:54Z minutes=10.2 runs=3 line=0.6 build=0.0 suites=9.6 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=5
  flat.test.sh green promised=485s actual=447s ratio=0.92
  door-landing.test.sh green promised=573s actual=572s ratio=1.00
  doctor-walls.test.sh green promised=56s actual=84s ratio=1.50
T13 queue ready=2026-12-07T11:03:10Z landed=2026-12-07T11:11:49Z minutes=8.7 runs=2 line=0.6 build=0.0 suites=8.0 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=7
  flat.test.sh green promised=457s actual=468s ratio=1.02
  watch.test.sh green promised=331s actual=480s ratio=1.45
T86 queue ready=2026-12-07T12:30:10Z landed=2026-12-07T12:34:47Z minutes=4.6 runs=2 line=0.5 build=0.1 suites=4.0 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=4
  watch-wake.test.sh green promised=241s actual=237s ratio=0.98
  landing-line-2.test.sh green promised=222s actual=212s ratio=0.95
T57 queue ready=2026-12-07T12:58:53Z landed=2026-12-07T13:04:15Z minutes=5.4 runs=2 line=0.6 build=0.0 suites=4.7 rework=0.0 publish=0.0 nodrain=0.0 gate=0.1 width=3
  session-poker-6.test.sh green promised=208s actual=281s ratio=1.35
  scale-profile.test.sh green promised=19s actual=32s ratio=1.68
T56 queue ready=2026-12-07T13:09:22Z landed=2026-12-07T13:13:16Z minutes=3.9 runs=1 line=0.6 build=0.0 suites=3.3 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=5
  session-poker-4.test.sh green promised=214s actual=196s ratio=0.92
T15 queue ready=2026-12-07T13:12:56Z landed=2026-12-07T13:26:38Z minutes=13.7 runs=4 line=0.3 build=0.4 suites=12.9 rework=0.0 publish=0.0 nodrain=0.0 gate=0.1 width=4
  flat.test.sh green promised=353s actual=569s ratio=1.61
  session-poker-4.test.sh green promised=189s actual=255s ratio=1.35
  flat.test.sh green promised=539s actual=564s ratio=1.05
  session-poker-4.test.sh green promised=255s actual=191s ratio=0.75
T62 queue ready=2026-12-07T13:22:09Z landed=2026-12-07T13:34:11Z minutes=12.0 runs=0 line=5.1 build=0.1 suites=6.8 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=-
T63 queue ready=2026-12-07T13:22:39Z landed=2026-12-07T13:34:12Z minutes=11.6 runs=4 line=4.6 build=0.1 suites=6.8 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=7
  release-approval-2.test.sh green promised=273s actual=409s ratio=1.50
  brief-file.test.sh green promised=19s actual=39s ratio=2.05
  session-poker-4.test.sh green promised=120s actual=221s ratio=1.84
  reader.test.sh green promised=40s actual=64s ratio=1.60
T65 queue ready=2026-12-07T13:59:38Z landed=2026-12-07T14:03:48Z minutes=4.2 runs=2 line=0.5 build=0.1 suites=3.5 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=5
  landing-line-2.test.sh green promised=212s actual=212s ratio=1.00
  framework.test.sh green promised=2s actual=4s ratio=2.00
T66 queue ready=2026-12-07T14:08:57Z landed=2026-12-07T14:18:58Z minutes=10.0 runs=2 line=0.6 build=0.0 suites=9.4 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=3
  hook-timeout.test.sh green promised=254s actual=226s ratio=0.89
  door-landing.test.sh green promised=563s actual=562s ratio=1.00
T68 queue ready=2026-12-07T14:16:29Z landed=2026-12-07T14:25:22Z minutes=8.9 runs=1 line=3.1 build=0.0 suites=5.7 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=5
  session-poker-5.test.sh green promised=373s actual=340s ratio=0.91
T67 queue ready=2026-12-07T14:36:55Z landed=2026-12-07T14:37:52Z minutes=0.9 runs=1 line=0.6 build=0.0 suites=0.3 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=5
  scale-profile.test.sh green promised=18s actual=20s ratio=1.11
T52 queue ready=2026-12-07T15:07:24Z landed=2026-12-07T15:16:26Z minutes=9.0 runs=1 line=0.6 build=0.1 suites=8.3 rework=0.0 publish=0.1 nodrain=0.0 gate=0.0 width=7
  release-approval-2.test.sh green promised=325s actual=499s ratio=1.54
T18 queue ready=2026-12-07T15:58:28Z landed=2026-12-07T16:06:48Z minutes=8.3 runs=7 line=0.5 build=0.1 suites=7.7 rework=0.0 publish=0.0 nodrain=0.0 gate=3.2 width=4
  flat.test.sh green promised=459s actual=426s ratio=0.93
  proof-at-head.test.sh green promised=129s actual=169s ratio=1.31
  run-predicate.test.sh green promised=15s actual=19s ratio=1.27
  log.test.sh green promised=15s actual=21s ratio=1.40
  run-mend.test.sh green promised=146s actual=140s ratio=0.96
  reader.test.sh green promised=66s actual=65s ratio=0.98
  stop.test.sh green promised=124s actual=107s ratio=0.86
T87 queue ready=2026-12-07T16:32:17Z landed=2026-12-07T16:40:09Z minutes=7.9 runs=1 line=0.5 build=0.0 suites=7.2 rework=0.0 publish=0.1 nodrain=0.0 gate=0.0 width=7
  flat.test.sh green promised=232s actual=433s ratio=1.87
T19 queue ready=2026-12-07T16:44:30Z landed=2026-12-07T16:51:16Z minutes=6.8 runs=1 line=0.5 build=0.0 suites=6.2 rework=0.0 publish=0.1 nodrain=0.0 gate=0.0 width=7
  hook-timeout.test.sh green promised=195s actual=367s ratio=1.88
T88 queue ready=2026-12-07T17:34:53Z landed=2026-12-07T17:38:00Z minutes=3.1 runs=1 line=0.7 build=0.1 suites=2.4 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=1
  proof-at-head.test.sh green promised=180s actual=141s ratio=0.78
T89 queue ready=2026-12-07T17:51:36Z landed=2026-12-07T17:59:00Z minutes=7.4 runs=1 line=0.5 build=0.0 suites=6.8 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=5
  flat.test.sh green promised=464s actual=407s ratio=0.88
T90 queue ready=2026-12-07T19:24:44Z landed=2026-12-07T19:33:09Z minutes=8.4 runs=1 line=0.6 build=0.0 suites=7.8 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=6
  flat.test.sh green promised=367s actual=463s ratio=1.26
T91 queue ready=2026-12-07T19:26:34Z landed=2026-12-07T19:38:36Z minutes=12.0 runs=1 line=7.2 build=0.0 suites=4.8 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=6
  landing-line-2.test.sh green promised=166s actual=286s ratio=1.72
T78 queue ready=2026-12-07T22:16:57Z landed=2026-12-07T22:23:30Z minutes=6.5 runs=4 line=0.4 build=0.0 suites=6.1 rework=0.0 publish=0.1 nodrain=0.0 gate=0.0 width=8
  doctor.test.sh green promised=4s actual=10s ratio=2.50
  detect.test.sh green promised=2s actual=5s ratio=2.50
  speed.test.sh green promised=101s actual=141s ratio=1.40
  hook-timeout.test.sh green promised=196s actual=362s ratio=1.85
```

## 2.7.0 — 2026-12-05

This release lets a run settle its own rules and stops the programs a command starts from growing with the run. A budget
the plan states now carries its rule for going over: inside it a landing lands and the overrun is recorded with its
number, and past it the landing is refused. Every budget is read from the plan as the person approved it, never from the
plan as it reads now. The person can give a standing approval in reply to an ask that states its scope, and the run then
answers the asks it covers itself, listing each use. The landing's time bar keys a suite's cost by the suite's content,
so a suite a row does not touch never holds it back. The session is woken only for an act it can take, and not again for
the same facts once a turn has seen it. A late turn end ends the turn quietly, and the commit wall answers inside the
host's limit. The release card prints what the gate owes instead of working it out again, one rule names the whole run
that stands for a head, publishing goes out as the account the project names, and a reply to a card is written whole or
not at all. The timed commands no longer read the log file whole: each loads a kept present and reads the log's new
lines. The kept present holds most of the run's lines, though, so its load still grows with the run. The tests wait on
events instead of clocks, and a test can no longer write an author into the repository's config. The check before a
dispatch no longer looks for a sign-in, and a start ceiling is held by the size ceilings' one rule: it may fall, and
it rises only on the approved plan's word.

It is not finished. No timed command reaches half the programs it started at 2.6.0. The person ruled that the release
ships with each ceiling at the count reached (D28), and half is carried with the redesign of the read path (Issue 101).
The tick, the release card and resume are faster than 2.6.0 and still miss their times. The first audit failed the
wave on AC-12.2, because the release card and resume still read the whole log, through the reader of standing
approvals; the person ruled it fixed in the wave (D38), and T80 keeps those lines in the present. After the plan was
approved the person answered seventeen rounds (D22 to D38), against five; one ask more, whether to waive the first
audit's failed evidence result, was open when this entry was written. Of its 84 rows, eighteen were added after the
approval, against a cap of eight on fix rows.
The kept present keeps every suite run, verdict, turn end and room line as written, so it grows with every turn end
and every suite run, that is, with the run's length (see Known limits). This run was driven by the installed 2.6.0,
so the overrun line, the standing approval and the amended landing were never written by the run that built them;
they are proved by their suites and the walk. The stop hook keeps its old deadline, and a push as the named account
was not driven against the host. Nine commits of this release carry an author name a test invented, with the
person's own address; the person ruled that history stays.

**The numbers the release steers by.** Each is read at `6b1cf255`, the head after the last build row landed, where the
one whole run passed 81 suites of 81. A miss lands with its number.

| target | measured | verdict |
|---|---|---|
| the tick in 3 s at about 5,850 lines | 3.75 s (2.6.0: 6.86 s) | missed by 0.75 s |
| the release card in 3 s | 5.36 s (2.6.0: 8.91 s) | missed by 2.36 s |
| resume in 5 s | 5.12 s (2.6.0: 8.10 s) | missed by 0.12 s |
| the situation report in 3 s | 2.80 s (2.6.0: 4.44 s) | met |
| the checked advance no slower than 2.30 s | 1.31 s (2.6.0: 2.30 s) | met |
| each timed command starts at most half its 2.6.0 programs | none of the seven; each ceiling raised to the count reached (D28) | missed by all seven |
| each command starts the same number at 1,914 and 11,701 lines | all seven equal at both lengths | met |
| each hook's starts at 15 ms plus its own work within half its deadline | the commit wall 3.26 s of 5.5, the turn end 0.90 s of 3.5, every other timed hook within; the dispatch wall's own work not timed | met where timed |
| five stops or fewer after the plan's approval | 17 answered, 1 open at writing | missed by 12 |

- **The times.** Each is the middle of three runs on a 100-row fixture of 5,851 lines, on a quiet machine. Each steers
  and none gates. All five are faster than 2.6.0, by 37 to 45 %, and three still miss. The programs started no longer
  grow with the log, but the shell's own time still does for the tick, the release card, resume and the situation
  report: the tick's goes from 2.40 s at 1,914 lines to 3.45 s at 11,701. At that reading the release card and resume
  still read the whole log, 2.63 MB at 11,701 lines, where the other five read 1.7 to 8.4 KB at either length. Since
  T80 (D38) they read about 11 KB of it at either length, but the shell's own time for them still grows, the card's
  from 3.92 s at 1,914 lines to 5.04 s at 11,701 and resume's from 3.56 s to 4.89 s. The misses are carried with the
  redesign of the read path (Issue 101). The fix rows that landed after that reading did not read the times against
  their targets again; in the whole run the person asked for at `5b245b93`, after the first five, every timed command
  started no more programs than its ceiling and the same number at both lengths.
- **The whole runs.** The head's registered proof is the tool's own: the one whole run at `6b1cf255` and each later
  landing's own suites. The person asked for one whole run more after the fix rows (D36): `tests/run.sh` at
  `5b245b93`, 81 suites passed and none failed. The installed 2.6.0 refused it as a registered run, because it read
  the head as proved, so it was started by hand and declared, and no proof was registered from it. T79 came after it:
  its landing at `22d96132` ran the three suites that read what it changed, all green, and the release check, which
  passed, and the five other suites that read its files ran green in the release entry's own tree. After T80 (D38)
  one whole run more ran at `8bd7e90d`, the head holding it: 81 suites passed and none failed, started by hand while
  T81 was open and declared, with no proof registered from it. T81 changes only two suites and the census, and its
  landing ran both at the merged head, `938cf650`, green. That run and T81's landing prove the final code head. No
  whole run stands at the head that holds the released version files: the tool admits none there. The whole suite
  last ran at `8bd7e90d`, 81 passed and none failed. The 22 suites that read the files this entry changes, found by
  searching the tests and the code they run for those files, ran green at this entry's corrected text. The search
  missed three that read the version in plugin.json and the checksums in integrity/rendered.sha256 through
  doctor.sh: doctor-patrol, doctor-restart and permission-answer. The whole run at `8bd7e90d` ran them under 2.6.0.
- **The program starts.** On a 100-row run:

  | command | 2.6.0 | half | ceiling | count at the head | raised above half by | fewer than 2.6.0 |
  |---|---|---|---|---|---|---|
  | tick | 602 | 301 | 483 | 483 | 182 | 20 % |
  | release card | 833 | 416 | 622 | 621 | 206 | 25 % |
  | resume | 782 | 391 | 661 | 660 | 270 | 16 % |
  | situation report | 469 | 234 | 421 | 421 | 187 | 10 % |
  | checked advance | 186 | 93 | 135 | 135 | 42 | 27 % |
  | turn end | 53 | 26 | 32 | 32 | 6 | 40 % |
  | commit wall | 159 | 79 | 141 | 141 | 62 | 11 % |

  Every count was at its ceiling at `6b1cf255`; since T80 the release card and resume start one fewer, under ceilings
  that did not move. Every ceiling is above half: the person ruled that the
  release ships at the counts reached and states each raise in the approved plan (D28), so the halving is met by none.
  On the speed tool's copy, which also holds a handoff, the turn end starts 36 and the commit wall 144, over their
  ceilings by 4 and 3. The session start, which no ceiling covers, reads 2.59 MB of the log at 5,850 lines and 5.23 MB
  at 11,700: it still grows with the log.
- **The hooks.** The turn end's own work fell from 2.79 s at 2.6.0 to 0.26 to 0.36 s, and the commit wall's from 1.88 s
  to 0.97 to 1.10 s. The dispatch wall's own work was not timed; its 228 starts alone take 3.42 s of its 11.
- **The stops.** The stops are the rounds the person answered after the plan was approved: seventeen, D22 to D38.
  One ask more was open when this entry was written, and the tool counts eighteen, because it counts an open ask
  as a round. The seventeen are these decisions. Five were the room for
  tests or code binding (D22, D23, D26, D27, D31). One was the start ceilings (D28). Two were fixes found mid-run:
  install the quiet late turn end into the running copy (D24) and fix the once-refused covered dispatch (D25). Two were
  the identity leak: whether to rewrite the nine commits (D29), and whether to build the identity design here (D30).
  One was how the walk signs in: the person signed its own setting in (D32). Three were gaps found by the walk and the
  criteria's map after the fix cap was spent, each closed in this release on the person's word: the dispatch's sign-in
  check, four criteria with no case and a raise that died with its run (D33), the standing approval's cover (D34), and
  the width answer's key, whose criterion was corrected (D35). Two came after the fix rows had landed: one whole run
  more, asked by the person (D36), and the start ceilings' rule, replaced after the review failed the first way a
  raise was kept (D37). The last came after the first audit failed the wave: fix the one cause of AC-12.2 and add the
  two missing cases (D38). The open ask came after it: the tool asked to fix or waive the first audit's failed
  evidence result. At `6b1cf255`, as T51 read it, the run had spent 1,040 minutes waiting on the person.
- **The width.** The mean number of agents open during the build was 3.69, against the plan card's 3.7, about two
  fewer than waves 54 to 56 (6.50, 5.90, 5.78). The limit was the landing line, with up to 14 rows queued behind its one
  line, not the number of writers. For 35 % of the time one agent or none was open.
- **What 2.6.0 claimed, and what this run showed.** This run was the first driven by 2.6.0. One claim is contradicted:
  2.6.0 said its false wakes were gone, and the false `NOT-LANDED` came back for a queued row, because the tick compares
  the roster's writer name with the queue's repair name, not the row; it is carried as a finding. One claim is not
  shown: a suite's result is never earned twice on the same tree, yet the run reused none (`reused=0`) and four results
  the last landing had just earned were earned again at the same head by the whole run. The room is now measured: 132
  room events, 1,514 minutes with room and rows waiting. That owed acts woke again was seen and its count not recorded;
  whether a dead turn restarted the loop and how often the witness phoned are not in the log.

**The sizes.** Read at `938cf650`, the head after the last fix row landed; this entry's own row adds no counted text.
Before is `v2.6.0` (`513ea7a2`), counted by `bash tests/lib/release-check.sh --count <commit>`, which prints `tests code
executable comment tools`: `2659905 2582914 1904129 678785 23356` before and `2802871 2614982 1938043 676939 24661` at
`938cf650`. The fix rows after `6b1cf255` added 2,171 to the tests and took 99 from the executable code and 408 from
the comments.

| what | before | after | target | delta |
|---|---|---|---|---|
| executable code | 1,904,129 | 1,938,043 | 1,904,129 plus the 37,000 the person named (D22, D23) | +33,914, 3,086 under |
| tests | 2,659,905 | 2,802,871 | 2,659,905 plus the 135,000 the approved plan states, with an overrun of 8,500 (D27, D31, D33) | +142,966: over the plan by 7,966, 534 inside the overrun |
| workshop (`tools/`) | 23,356 | 24,661 | 23,356 plus the 1,500 the plan states | +1,305, 195 under |
| comments | 678,785 | 676,939 | no more than before | −1,846 |

The tests grew by more than four times 2.6.0's growth, and about three times the spec's estimate of 40,000 to 45,000.
The person raised the room to 115,000 (D22), then to 135,000 (D27), and allowed 6,500 more for the tests of the last
two fixes as an overrun of the budget's own rule (D31), raised to 8,500 for the gaps closed past the fix cap (D33).
The executable code grew by 33,914 against a room of 37,000 the person named before the build, about one and a half
times the spec's estimate of 20,000 to 25,000.

**What you do when you upgrade.**
- **Update the plugin and restart Claude Code with no agent out.** The turn end, the commit wall and the watcher
  changed, and a session reads its hooks when it starts.
- **A budget the plan states needs its rule.** A plan whose rows carry `adds:`, `tests-adds:` or `tools-adds:`, or
  whose header has `unplanned-runs:`, states that budget. Write `overrun-<budget>: <n>` in the header for each, from
  `code`, `comment`, `tests`, `tools`, `runs` and `bar`: how far a landing may go past it and still land, `0` for not
  at all. The plan card refuses to draw a budget stated with none, exits 64 and names the line to add. A budget is read from the text the plan's
  approval kept, so an edit after the approval does not move it.
- **The time bar starts again.** Each cost sample now carries the suite file's content, so history kept before it
  matches nothing, once. A command entry is judged as before.
- **The kept present is built once.** The first command after the upgrade rebuilds it from the log, beside the log's
  sealed copy. A present written by other code is always rebuilt, so a later upgrade costs the same one read.
- **New verbs.** `session-poker.sh standing give approval:<glob>|budget:<name>` puts an ask that states its scope, and
  the person's reply, recorded with `approve standing.<n> '<their words>'`, makes it stand; `standing lift <n>` ends
  it. A standing approval never covers the acts only the person may take. `amend <row> --lands+ <entry> --reason '<why>'`,
  with `--lands- <entry>` or `--lands <old>=<new>[,<new>]` in its place, changes a started row's landing entries.
- **A host account.** With `host-account: <name>` in `.bionic/config.yaml`, publish makes every host call and the push
  as that account and writes nothing when its token cannot be had. Origin must be an https GitHub address. With none
  named, publish behaves as before.
- **A late turn end no longer refuses.** It exits clean and writes `hand what=turn-end-unjudged`, and the release card
  counts late ends. A late commit wall answers with the host's own deny instead of exit 2. A commit made past a cut
  wall is recorded as unjudged, and `ready` and the next wall refuse until it leaves the range or a `bypass` names it.
- **A reply of `approved`** to the release card reads as the card's approval.
- **A width answer kept before the upgrade is asked once more.** Its key held the free room and no longer does, so
  the first WIDTH after the upgrade asks again and the answer is kept under the new key.
- The plan format stays at `canonical_sdlc_version: 15`. It is a minor release.

### What shipped

**A ruling is given once** (`adr-103`).
- One `budget_rule` reader answers every budget's refusal from the approved plan text: code, comments, tests, tools,
  unplanned runs and the landing's time bar. The plan card draws each budget with its rule.
- Inside the rule a landing lands and leaves one `overrun` line with its budget, number and row, written when the
  landing publishes, and the release card lists each. Past the rule the landing is refused, and for the time bar the
  refusal names the split and `amend --lands`.
- A standing approval is recorded only as the reply to an ask that states its scope, typed after the ask. The one place
  an ask opens answers an ask it covers with an approval line naming it, and the dispatch wall admits a covered
  dispatch on its first try. The situation report and the release card list each standing approval with its uses.
- A covered ask writes one use however many rows wait on it, and an ask opened before its standing approval was given
  is closed by it, with a reply naming the approval, so the tick no longer says the ask is on the person.
- The time bar keys cost by the suite's content. Neither the landing's bar nor the brief's refuses or drops a suite the
  row does not edit; an edited suite taken over the bar is an overrun under the bar's rule.
- `amend --lands` changes a started row's landing entries with one `hand` line naming the row, the entries and why.
- It extends ADR-102: the approved plan states each budget's overrun as well as its growth.

**The judge holds no list** (`adr-104`).
- The pinned release check reads the judged commit's kinds of log line as words under a strict grammar and runs none of
  its code; a declaration it cannot read refuses. A row that adds a kind no longer waits on a move of the judge: this
  release's `overrun` kind was admitted by a judge that does not list it.

**Only an act wakes** (`adr-105`).
- A wake's key is its act and the facts it rests on. A wake a turn has seen is not sent again until a fact moves; a
  wake whose turn died is sent again as before. A hold, such as a row waiting on a whole run in flight, wakes nothing.
- A quiet agent wakes the session. A taken act still owed past an hour is sent to the phone once; with no channel
  declared, setup says so once.
- A width answer is kept by the facts it is about, the waiting rows and the landings, so the same facts do not ask
  again. The free room is the condition for asking and is not in the key: a change of room alone asks nothing.
- A late turn end exits clean and silent every time with one line. The commit wall's body runs as a group its parent
  waits on, with the deadline armed before the first read, so a late wall answers inside the host's limit. A commit no
  wall judged is named in the run's log and holds `ready` and the next wall.
- The landing line records every return it makes. A return's words are cleaned before they are written and the log's
  answer is read, so a lint line that quotes a pipeline no longer loops the drainer on one commit (Issue 100), and the
  drainer stops rather than carry a commit again with nothing recorded.
- It amends ADR-098's repeat at a gap and ADR-095's refuse-once and its deadline between commands.

**One answer is read twice** (`adr-106`).
- Who an agent is lives in the run's log: the dispatch line carries what the reviewer lookup, the sweeper and the tick
  need, so reviews survive a restart and a refused dispatch is no agent. A row the log holds active with its agent gone
  is named by the tick as `GONE`.
- The release card prints the set the gate owes and works out none of its own. The plan card draws every row's
  dependencies and the chain before the plan is approved.
- One rule in the proof library names the whole run that stands for a head, and the scorecard, the reviews' cover and
  the pull request's testing line read it.
- `publish_gh` makes every host call as the project's named account. Pull request 74's two fixes, an open pull request
  kept and a walk id that holds a space, are written against today's code with their author credited in each commit.
- A reply is checked whole, then written in one append with one seal, or not at all.
- The Known limits render into the doc row's own branch, and a session can be handed off before its plan has a Tasks
  section.

**The present is kept** (`adr-107`).
- One module keeps the run's present beside the log's sealed copy and folds in only the log's new lines. The reader,
  the tick, the release card, resume, the situation report, the checked advance, the turn end and the commit wall ask
  it. The one-reader check refuses other code that hands the log to awk, sed, grep, cut, head, tail or cat, feeds it
  to a `while read` loop, or reads it with `cksum` or a `<` redirect, when the log is named `RUN_LOG` or `LOG_READ`,
  by a path ending `run.log`, or by a variable set from `reader_log`, `reader_log_in` or `line_record` on that line
  or above. It does not see any other program given the log, such as `sort` or `perl`, nor a read whose path is
  written in place as `$(reader_log …)`, and the count of log bytes read, which counts only the readers' own reads,
  misses those reads too. ADR-091's kept fold is gone. The standing approvals and their uses are one more fold
  of it, so the release card and resume read only the log's new lines too.
- The present is keyed by the text of the code that writes it, so a changed library always reads fresh. The landing
  history is kept verbatim in its own section, so the landing readers never read the log whole.
- A read checks only the log's new lines and the edge of what it read before, cut by position in linear time; the
  whole comparison with the sealed copy runs at a rebuild and at the session's start.
- Each timed command's program starts are held in `tests/lib/starts.ceiling`, one ceiling a command, by the rule the
  size ceilings keep: a ceiling the release the check measures against already holds, at that number or higher, needs
  nothing, and any other is accepted only from the open run's approved plan, with a `starts-raise:` line. No tag is
  looked up by name. With no release named, every line counts as a rise and needs the plan, where the size ceilings
  call theirs not held. No release check holds a start ceiling for this release itself, because the check that judges
  a release is the release base's copy and 2.6.0's has no start check: for 2.7.0 the ceilings are held by the suites
  and by a hand run of the head's own check, which takes all seven from the approved plan. The rule first judges the
  next release, against this release's own file. The speed tool prints each command's starts,
  their cost, the shell's own time and the bytes of the log it read.
- A first design (T75) kept each raise with the release it was ruled for, and took it from any tag of that name once
  one stood. It landed and failed review the same day: a stray tag of the name passed every raise. It was replaced
  (T79, D37), because a goal not yet reached, half the 2.6.0 count, had been built as a standing check with
  exceptions. Half is the next wave's goal, and no check holds it.
- The tests' lint refuses a fixed pause before an assertion and an assertion that is a timed-out poll, and one case runs
  it over every suite. A bound kept as a watchdog carries `# clock-wait: <reason>`.

**A test has one declared identity** (`adr-108`).
- One synthetic identity, `bionic-test` at a reserved address, is declared in `tests/lib/identity.sh` and carried in
  the environment. No test writes an identity to a git config, and the lint refuses one that does.
- Each suite's end checks that its checkout's config identity is unchanged and that no commit it made carries the test
  identity or a reserved address. The release check refuses a project config that holds an identity, and a pull-request
  check refuses the test identity and reserved addresses in the commits a request adds.

**Smaller fixes.** The environment check before a dispatch no longer looks for a sign-in: the session that asks is
already signed in, so a session signed in where the check could not see, such as under its own `CLAUDE_CONFIG_DIR`,
dispatches. The check had guessed another product's private sign-in store wrong twice; it now holds only its two write
checks. Its attestation no longer writes `credential_source=`, and one written by 2.6.0 still reads. The step reading
on the system bash no longer takes time that grows with the cube of the session list; 1,000 sessions took 53 s and now
take about 1.4. The close's dry-run ask of the commit wall no longer leaves a file behind. A handoff before the plan
has a Tasks section is written instead of refused.

### The reviews

Rendered from the plan's review and waiver lines, in the order they were registered.

- adversarial review, whole: flag at 6b1cf255 by T55, 2026-12-05T21:05:22Z (`critic-adversarial.md`)
- structure review, whole: flag at 6b1cf255 by T55, 2026-12-05T21:05:25Z (`critic-structure.md`)
- adversarial review, piece: flag at 22d96132 by T55-r2, 2026-12-06T02:36:04Z (`critic-adversarial-r2.md`)
- structure review, piece: flag at 22d96132 by T55-r2, 2026-12-06T02:36:06Z (`critic-structure-r2.md`)
- evidence review, whole: fail at 22d96132 by T54, 2026-12-06T02:55:56Z (`auditor-evidence.md`)
- adversarial review, piece: flag at cc837672 by T55-r3, 2026-12-06T07:34:10Z (`critic-adversarial-r3.md`)
- structure review, piece: flag at cc837672 by T55-r3, 2026-12-06T07:34:12Z (`critic-structure-r3.md`)
- evidence review, piece: flag at 14d336c5 by T54-r2, 2026-12-06T07:46:01Z (`auditor-evidence-r2.md`)
- evidence review, piece: pass at 9e01ea94 by T54-r3, 2026-12-06T10:24:24Z (`auditor-evidence-r3.md`)

### Known limits

- No release check holds a start ceiling for 2.7.0 itself. The check that judges a release is the release base's
  copy, and 2.6.0's has no start check, so for this release the ceilings are held by the suites and by a hand run of
  the head's own check; the rule first judges the release after this one.
- With no release named, the start check holds every line to the approved plan, while the size and kind checks hold
  nothing, so one rule still gives two answers there; nothing reaches that case today.
- A standing approval's use is read and then appended with no lock, so two callers covering one ask in the same moment
  can each write a use.
- Two tables of start ceilings stand and disagree: `tests/lib/starts.ceiling`, the release's gate, and
  `payload/scripts/lib/ceilings.sh`, the doctor's estimate (tick 483 against 568, the commit wall 141 against 157).
  Folding them into one is carried.
- The timed commands no longer read the log file whole, but the kept present each one loads holds most of the run's
  lines. At 11,701 lines it is 2,531,919 bytes against the log's 2,618,647, and it keeps 9,153 of the log's lines as
  written, among them every suite run, verdict, turn end and room line. So it grows with every turn end and every
  suite run, and the shell's own time still grows with the run: the release card's from 3.92 s at 1,914 lines to
  5.04 s at 11,701. The criterion's words, the log bytes read, are met. The requirement's aim, a cost that does not
  grow with the run, is not met for the load of the kept present, which the bytes read do not count. Whether that
  load causes the growing time is not shown. It is carried with Issue 101.
- The first audit, at `22d96132`, confirmed 48 of the 53 criteria, refuted AC-12.2 and AC-13.1, and found AC-6.2,
  AC-15.1 and AC-17.1 unverifiable. On the person's ruling (D38) three were answered in this release: AC-12.2 by T80,
  which keeps the standing lines in the present; AC-6.2 by a case in which a waiting row's wait moves, with no row
  added or landed, and the width is asked again; and AC-15.1 by a count of the reply's seals, one at 2 decisions and
  one at 20 (T81). Two stand:
  - AC-13.1: no command reaches half its 2.6.0 start count (D28, carried); that a ceiling does not rise without the
    approved plan's statement is shown by the start check's cases. On the speed tool's own copy the turn end starts 36
    programs against its ceiling of 32 and the commit wall 144 against 141, where the suite's own copy holds both.
  - AC-17.1 waits on the person's word: in the walk, the second idle window was clean for 45 minutes, and the first
    was woken twice by a NOTIFY for a writer quiet past its cadence.
- Two things the new cases cannot see: a fault that splits the one function writing the sealed copy into several
  writes still counts as one seal, and the fixture row of the case for a newly waiting row waits on no row.

- A whole run started for two checkpoint rows and no regression row is known as running by its first row only, so the watch calls the second row due while that run is still running; starting it again is refused.
- Two checkpoint results recorded at one commit are read as one, so only the newer is seen and the older row lands only after its result is recorded again.
- A checkpoint row that a green whole run answers is not closed by that run; its result has to be recorded under the checkpoint's own name by hand.
- If the words of a standing approval hold the control character the kept present splits its sections on (0x1E), every later load of the kept present reads the standing approvals and the landing lines wrongly until it is rebuilt; whether a typed prompt can carry that character is not verified.

### The landing numbers

`landing-report --rows` at 3e025059ee1f510deb796fcf5ee00e7ce42b5254 on 2026-12-06T09:59:54Z:

```
landings: queue=72 hand=0 git=0 · ready-to-landed median=46.3m p75=307.8m max=798.1m · runs: green=194 red=6 none=0 discarded=0 red-then-green=0 run=766 absent=0 reused=0 · waited median=819s · killed=2
T1 queue ready=2026-12-04T05:28:55Z landed=2026-12-04T05:45:10Z minutes=16.2 runs=3 line=0.6 build=0.1 suites=12.8 rework=2.6 publish=0.1 nodrain=0.0 gate=0.0 width=4
  landing-line-2.test.sh green promised=274s actual=378s ratio=1.38
  door-landing.test.sh green promised=449s actual=768s ratio=1.71
  spawn-worktree.test.sh green promised=58s actual=91s ratio=1.57
T32 queue ready=2026-12-04T05:27:15Z landed=2026-12-04T05:52:26Z minutes=25.2 runs=0 line=13.5 build=0.2 suites=6.2 rework=5.1 publish=0.1 nodrain=0.0 gate=0.0 width=-
T2 queue ready=2026-12-04T05:40:38Z landed=2026-12-04T05:52:27Z minutes=11.8 runs=2 line=5.4 build=0.1 suites=6.2 rework=0.0 publish=0.1 nodrain=0.0 gate=0.0 width=5
  reader.test.sh green promised=41s actual=126s ratio=3.07
  plan-page.test.sh green promised=168s actual=370s ratio=2.20
T30 queue ready=2026-12-04T05:54:09Z landed=2026-12-04T06:36:58Z minutes=42.8 runs=2 line=1.3 build=0.2 suites=21.4 rework=19.7 publish=0.2 nodrain=0.0 gate=14.0 width=5
  hook-timeout.test.sh red promised=357s actual=384s ratio=1.08
  canonical-sdlc-evidence-gate.test.sh green promised=153s actual=168s ratio=1.10
T33 queue ready=2026-12-04T06:32:27Z landed=2026-12-04T07:22:19Z minutes=49.9 runs=2 line=7.1 build=0.3 suites=26.7 rework=15.4 publish=0.3 nodrain=0.0 gate=0.1 width=5
  reader.test.sh green promised=306s actual=363s ratio=1.19
  landing-line-2.test.sh green promised=341s actual=1226s ratio=3.60
T24 queue ready=2026-12-04T09:33:52Z landed=2026-12-04T14:03:52Z minutes=270.0 runs=0 line=245.5 build=0.8 suites=20.7 rework=0.0 publish=0.1 nodrain=2.9 gate=3.7 width=-
T44 queue ready=2026-12-04T09:48:24Z landed=2026-12-04T14:03:53Z minutes=255.5 runs=0 line=231.0 build=0.8 suites=20.7 rework=0.0 publish=0.1 nodrain=2.9 gate=3.7 width=-
T41 queue ready=2026-12-04T10:17:33Z landed=2026-12-04T14:03:54Z minutes=226.3 runs=0 line=201.8 build=0.8 suites=20.7 rework=0.0 publish=0.1 nodrain=2.9 gate=3.7 width=-
T19 queue ready=2026-12-04T10:30:04Z landed=2026-12-04T14:03:55Z minutes=213.8 runs=0 line=189.3 build=0.8 suites=20.7 rework=0.0 publish=0.1 nodrain=2.9 gate=3.7 width=-
T45 queue ready=2026-12-04T10:43:35Z landed=2026-12-04T14:03:56Z minutes=200.3 runs=12 line=175.8 build=0.8 suites=20.7 rework=0.0 publish=0.1 nodrain=2.9 gate=3.7 width=2
  session-poker-5.test.sh green promised=5002s actual=447s ratio=0.09
  gate.test.sh green promised=1271s actual=83s ratio=0.07
  booked.test.sh green promised=522s actual=40s ratio=0.08
  log.test.sh green promised=171s actual=9s ratio=0.05
  run-mend.test.sh green promised=2483s actual=246s ratio=0.10
  reader.test.sh green promised=973s actual=99s ratio=0.10
  proof-at-head.test.sh green promised=353s actual=257s ratio=0.73
  canonical-sdlc-evidence-gate-2.test.sh green promised=2806s actual=247s ratio=0.09
  landing-line-2.test.sh green promised=2248s actual=234s ratio=0.10
  landing-line-3.test.sh green promised=1332s actual=175s ratio=0.13
  session-poker-4.test.sh green promised=2360s actual=320s ratio=0.14
  fail-direction-table.test.sh green promised=60s actual=25s ratio=0.42
T26 queue ready=2026-12-04T11:52:07Z landed=2026-12-04T17:54:26Z minutes=362.3 runs=0 line=118.3 build=22.6 suites=216.3 rework=0.0 publish=0.0 nodrain=5.0 gate=70.8 width=1
T11 queue ready=2026-12-04T07:02:55Z landed=2026-12-04T17:54:27Z minutes=651.5 runs=1 line=104.5 build=1.2 suites=537.1 rework=3.7 publish=0.1 nodrain=5.0 gate=71.0 width=5
  watch.test.sh red promised=2686s actual=7426s ratio=2.76
T42 queue ready=2026-12-04T07:23:17Z landed=2026-12-04T17:54:28Z minutes=631.2 runs=9 line=405.4 build=0.7 suites=216.3 rework=3.7 publish=0.1 nodrain=5.0 gate=70.8 width=7
  pr-route.test.sh green promised=3266s actual=856s ratio=0.26
  watch.test.sh red promised=13885s actual=2157s ratio=0.16
  session-poker-5.test.sh green promised=379s actual=896s ratio=2.36
  pr-route-2.test.sh green promised=3492s actual=1335s ratio=0.38
  pr-route.test.sh green promised=677s actual=462s ratio=0.68
  watch.test.sh red promised=575s actual=986s ratio=1.71
  session-poker-5.test.sh green promised=448s actual=504s ratio=1.12
  pr-route-2.test.sh green promised=1666s actual=602s ratio=0.36
  spawn-worktree.test.sh green promised=76s actual=37s ratio=0.49
T31 queue ready=2026-12-04T09:18:53Z landed=2026-12-04T18:03:06Z minutes=524.2 runs=0 line=278.8 build=228.7 suites=8.0 rework=3.7 publish=0.0 nodrain=5.0 gate=0.0 width=-
T3 queue ready=2026-12-04T10:45:28Z landed=2026-12-04T18:03:07Z minutes=437.6 runs=6 line=188.5 build=228.4 suites=8.0 rework=7.8 publish=0.0 nodrain=5.0 gate=0.0 width=7
  canonical-sdlc-evidence-gate.test.sh green promised=422s actual=78s ratio=0.18
  execution-recorder.test.sh green promised=40s actual=31s ratio=0.78
  landing-line-1.test.sh green promised=502s actual=216s ratio=0.43
  door-landing.test.sh green promised=754s actual=476s ratio=0.63
  log.test.sh green promised=121s actual=7s ratio=0.06
  canonical-sdlc-evidence-gate-2.test.sh green promised=181s actual=210s ratio=1.16
T21 queue ready=2026-12-04T15:49:01Z landed=2026-12-04T19:16:31Z minutes=207.5 runs=0 line=73.3 build=74.7 suites=57.4 rework=0.0 publish=0.1 nodrain=2.2 gate=3.2 width=-
T43 queue ready=2026-12-04T16:42:48Z landed=2026-12-04T19:16:32Z minutes=153.7 runs=0 line=19.5 build=74.7 suites=57.4 rework=0.0 publish=0.1 nodrain=2.2 gate=3.2 width=-
T62 queue ready=2026-12-04T17:51:57Z landed=2026-12-04T19:16:33Z minutes=84.6 runs=0 line=3.0 build=24.1 suites=57.4 rework=0.0 publish=0.1 nodrain=0.0 gate=3.2 width=-
T8 queue ready=2026-12-04T08:13:27Z landed=2026-12-04T19:16:34Z minutes=663.1 runs=0 line=572.6 build=11.8 suites=57.4 rework=16.3 publish=0.1 nodrain=5.0 gate=3.2 width=-
T5 queue ready=2026-12-04T05:58:31Z landed=2026-12-04T19:16:35Z minutes=798.1 runs=0 line=529.4 build=3.7 suites=57.4 rework=202.5 publish=0.1 nodrain=5.0 gate=3.2 width=-
T10 queue ready=2026-12-04T07:52:55Z landed=2026-12-04T19:16:36Z minutes=683.7 runs=9 line=588.0 build=0.5 suites=57.4 rework=32.7 publish=0.1 nodrain=5.0 gate=3.2 width=7
  pr-route.test.sh green promised=1785s actual=552s ratio=0.31
  watch.test.sh red promised=1175s actual=1092s ratio=0.93
  spawn-worktree.test.sh green promised=68s actual=49s ratio=0.72
  notify.test.sh red promised=243s actual=297s ratio=1.22
  landing-line-1.test.sh green promised=140s actual=302s ratio=2.16
  brief-file.test.sh green promised=56s actual=60s ratio=1.07
  gate.test.sh green promised=681s actual=103s ratio=0.15
  session-poker-5.test.sh green promised=286s actual=552s ratio=1.93
  session-poker-6.test.sh green promised=276s actual=339s ratio=1.23
T18 queue ready=2026-12-04T14:11:24Z landed=2026-12-04T19:35:10Z minutes=323.8 runs=2 line=297.1 build=0.6 suites=11.8 rework=12.0 publish=0.1 nodrain=2.2 gate=0.0 width=5
  release-approval-2.test.sh green promised=887s actual=708s ratio=0.80
  session-poker-6.test.sh green promised=184s actual=390s ratio=2.12
T59 queue ready=2026-12-04T14:27:44Z landed=2026-12-04T20:16:14Z minutes=348.5 runs=0 line=290.9 build=1.1 suites=31.6 rework=14.4 publish=8.3 nodrain=2.2 gate=4.2 width=-
T23 queue ready=2026-12-04T14:38:00Z landed=2026-12-04T20:16:15Z minutes=338.2 runs=0 line=278.7 build=1.1 suites=31.6 rework=16.4 publish=8.3 nodrain=2.2 gate=4.2 width=-
T15 queue ready=2026-12-04T06:59:24Z landed=2026-12-04T20:16:16Z minutes=796.9 runs=0 line=167.9 build=2.2 suites=552.2 rework=61.2 publish=8.3 nodrain=5.0 gate=75.2 width=7
T28 queue ready=2026-12-04T14:32:20Z landed=2026-12-04T20:16:18Z minutes=344.0 runs=0 line=209.9 build=74.8 suites=31.6 rework=17.1 publish=8.4 nodrain=2.2 gate=4.2 width=-
T46 queue ready=2026-12-04T14:27:35Z landed=2026-12-04T20:16:19Z minutes=348.7 runs=0 line=208.3 build=74.8 suites=31.6 rework=23.4 publish=8.4 nodrain=2.2 gate=4.2 width=-
T22 queue ready=2026-12-04T15:29:05Z landed=2026-12-04T20:16:20Z minutes=287.2 runs=0 line=219.6 build=1.0 suites=31.6 rework=24.4 publish=8.4 nodrain=2.2 gate=4.2 width=-
T20 queue ready=2026-12-04T16:13:59Z landed=2026-12-04T20:16:22Z minutes=242.4 runs=0 line=173.0 build=1.0 suites=31.6 rework=26.1 publish=8.4 nodrain=2.2 gate=4.2 width=-
T60 queue ready=2026-12-04T14:50:47Z landed=2026-12-04T20:16:23Z minutes=325.6 runs=0 line=182.2 build=74.8 suites=31.6 rework=26.4 publish=8.4 nodrain=2.2 gate=4.2 width=-
T61 queue ready=2026-12-04T15:13:53Z landed=2026-12-04T20:16:24Z minutes=302.5 runs=14 line=222.4 build=1.0 suites=31.6 rework=36.8 publish=8.5 nodrain=2.2 gate=4.2 width=4
  handoff-file.test.sh green promised=148s actual=185s ratio=1.25
  session-sweeper.test.sh green promised=21s actual=21s ratio=1.00
  stop-orders.test.sh green promised=77s actual=33s ratio=0.43
  watch.test.sh green promised=1164s actual=1320s ratio=1.13
  session-poker-5.test.sh green promised=571s actual=606s ratio=1.06
  session-poker-4.test.sh green promised=654s actual=380s ratio=0.58
  detect-probes.test.sh green promised=33s actual=15s ratio=0.45
  stop-check.test.sh green promised=38s actual=19s ratio=0.50
  session-poker-3.test.sh green promised=1030s actual=386s ratio=0.37
  dispatch-preflight-3.test.sh green promised=31s actual=21s ratio=0.68
  door-landing.test.sh green promised=1505s actual=658s ratio=0.44
  units.test.sh green promised=155s actual=216s ratio=1.39
  plan-page.test.sh green promised=390s actual=272s ratio=0.70
  spawn-worktree.test.sh green promised=56s actual=62s ratio=1.11
T27 queue ready=2026-12-04T18:21:38Z landed=2026-12-04T20:39:55Z minutes=138.3 runs=0 line=82.2 build=0.3 suites=22.1 rework=33.6 publish=0.1 nodrain=0.0 gate=3.0 width=-
T16 queue ready=2026-12-04T11:26:30Z landed=2026-12-04T20:39:56Z minutes=553.4 runs=0 line=433.4 build=0.3 suites=22.1 rework=92.6 publish=0.1 nodrain=5.0 gate=3.0 width=-
T4 queue ready=2026-12-04T20:08:57Z landed=2026-12-04T20:39:57Z minutes=31.0 runs=6 line=8.5 build=0.3 suites=22.1 rework=0.0 publish=0.1 nodrain=0.0 gate=3.0 width=3
  pr-route.test.sh green promised=305s actual=640s ratio=2.10
  watch.test.sh green promised=694s actual=1319s ratio=1.90
  hook-timeout.test.sh green promised=160s actual=296s ratio=1.85
  stop.test.sh green promised=123s actual=273s ratio=2.22
  patrol-duties-gate.test.sh green promised=128s actual=197s ratio=1.54
  release-approval-2.test.sh green promised=869s actual=715s ratio=0.82
T9 queue ready=2026-12-04T20:27:46Z landed=2026-12-04T20:49:15Z minutes=21.5 runs=1 line=13.2 build=0.1 suites=6.1 rework=2.0 publish=0.1 nodrain=0.0 gate=0.0 width=2
  landing-line-1.test.sh green promised=333s actual=364s ratio=1.09
T25 queue ready=2026-12-04T15:21:30Z landed=2026-12-04T21:08:14Z minutes=346.7 runs=2 line=241.1 build=0.1 suites=16.6 rework=86.7 publish=0.1 nodrain=2.2 gate=0.3 width=1
  session-poker-5.test.sh green promised=616s actual=613s ratio=1.00
  landing-line-1.test.sh green promised=413s actual=363s ratio=0.88
T47 queue ready=2026-12-04T21:00:38Z landed=2026-12-04T21:17:57Z minutes=17.3 runs=0 line=8.2 build=0.1 suites=8.9 rework=0.0 publish=0.1 nodrain=0.0 gate=0.5 width=-
T63 queue ready=2026-12-04T21:04:21Z landed=2026-12-04T21:17:59Z minutes=13.6 runs=0 line=4.5 build=0.1 suites=8.9 rework=0.0 publish=0.1 nodrain=0.0 gate=0.5 width=-
T29 queue ready=2026-12-04T16:43:59Z landed=2026-12-04T21:18:00Z minutes=274.0 runs=8 line=173.2 build=0.1 suites=8.9 rework=89.4 publish=0.1 nodrain=2.2 gate=0.5 width=4
  spawn-worktree.test.sh green promised=42s actual=79s ratio=1.88
  doctor-restart.test.sh green promised=523s actual=219s ratio=0.42
  landing-gate.test.sh green promised=19s actual=23s ratio=1.21
  landing-line-2.test.sh green promised=219s actual=278s ratio=1.27
  session-poker.test.sh green promised=68s actual=76s ratio=1.12
  notify.test.sh green promised=333s actual=352s ratio=1.06
  session-poker-6.test.sh green promised=397s actual=427s ratio=1.08
  units.test.sh green promised=186s actual=275s ratio=1.48
T6 queue ready=2026-12-04T21:14:52Z landed=2026-12-04T21:32:21Z minutes=17.5 runs=0 line=3.8 build=0.1 suites=13.5 rework=0.0 publish=0.1 nodrain=0.0 gate=0.1 width=-
T17 queue ready=2026-12-04T21:17:12Z landed=2026-12-04T21:32:22Z minutes=15.2 runs=5 line=1.5 build=0.1 suites=13.5 rework=0.0 publish=0.1 nodrain=0.0 gate=0.1 width=6
  session-poker-3.test.sh green promised=244s actual=397s ratio=1.63
  notify.test.sh green promised=210s actual=341s ratio=1.62
  dispatch-preflight-3.test.sh green promised=11s actual=23s ratio=2.09
  pr-route-2.test.sh green promised=636s actual=744s ratio=1.17
  release-approval-2.test.sh green promised=521s actual=778s ratio=1.49
T13 queue ready=2026-12-04T20:38:45Z landed=2026-12-04T21:56:41Z minutes=77.9 runs=3 line=3.5 build=0.1 suites=23.5 rework=50.7 publish=0.1 nodrain=0.0 gate=0.1 width=5
  watch.test.sh green promised=742s actual=1407s ratio=1.90
  session-poker-5.test.sh green promised=344s actual=615s ratio=1.79
  pr-route-2.test.sh green promised=590s actual=727s ratio=1.23
T7 queue ready=2026-12-04T22:11:06Z landed=2026-12-04T22:22:32Z minutes=11.4 runs=2 line=0.6 build=0.1 suites=10.7 rework=0.0 publish=0.1 nodrain=0.0 gate=0.1 width=5
  reader.test.sh green promised=60s actual=103s ratio=1.72
  release-approval-2.test.sh green promised=535s actual=639s ratio=1.19
T12 queue ready=2026-12-04T19:38:51Z landed=2026-12-04T22:42:08Z minutes=183.3 runs=3 line=40.1 build=0.1 suites=18.0 rework=125.0 publish=0.1 nodrain=0.0 gate=0.0 width=6
  watch.test.sh green promised=896s actual=1081s ratio=1.21
  doctor-patrol.test.sh green promised=37s actual=34s ratio=0.92
  notify.test.sh green promised=210s actual=250s ratio=1.19
T34 queue ready=2026-12-04T22:33:31Z landed=2026-12-04T23:54:04Z minutes=80.5 runs=4 line=9.5 build=0.1 suites=2.7 rework=68.1 publish=0.1 nodrain=0.0 gate=0.0 width=7
  reader.test.sh green promised=71s actual=79s ratio=1.11
  landing-line-2.test.sh green promised=127s actual=159s ratio=1.25
  run-mend.test.sh green promised=3s actual=159s ratio=53.00
  units.test.sh green promised=96s actual=117s ratio=1.22
T14 queue ready=2026-12-04T23:57:17Z landed=2026-12-05T00:20:01Z minutes=22.7 runs=3 line=0.3 build=0.1 suites=22.3 rework=0.0 publish=0.1 nodrain=0.0 gate=0.0 width=8
  watch.test.sh green promised=648s actual=1335s ratio=2.06
  notify.test.sh green promised=163s actual=300s ratio=1.84
  doctor-patrol.test.sh green promised=22s actual=31s ratio=1.41
T64 queue ready=2026-12-05T01:29:16Z landed=2026-12-05T01:37:40Z minutes=8.4 runs=1 line=0.8 build=0.1 suites=7.5 rework=0.0 publish=0.1 nodrain=0.0 gate=0.1 width=2
  notify.test.sh green promised=547s actual=442s ratio=0.81
T65 queue ready=2026-12-05T01:35:31Z landed=2026-12-05T01:43:24Z minutes=7.9 runs=3 line=3.0 build=0.1 suites=4.7 rework=0.0 publish=0.1 nodrain=0.0 gate=0.1 width=3
  reader.test.sh green promised=353s actual=157s ratio=0.44
  run-mend.test.sh green promised=342s actual=275s ratio=0.80
  proof-at-head.test.sh green promised=303s actual=268s ratio=0.88
T36 queue ready=2026-12-05T02:21:40Z landed=2026-12-05T02:31:01Z minutes=9.3 runs=3 line=0.5 build=0.1 suites=8.7 rework=0.0 publish=0.1 nodrain=0.0 gate=0.1 width=2
  reader.test.sh green promised=407s actual=247s ratio=0.61
  release-approval-2.test.sh green promised=1208s actual=519s ratio=0.43
  session-poker-6.test.sh green promised=423s actual=249s ratio=0.59
T35 queue ready=2026-12-05T02:38:29Z landed=2026-12-05T02:55:44Z minutes=17.2 runs=5 line=0.4 build=0.1 suites=16.8 rework=0.0 publish=0.0 nodrain=0.0 gate=1.6 width=3
  reader.test.sh green promised=185s actual=250s ratio=1.35
  session-poker-2.test.sh green promised=302s actual=180s ratio=0.60
  session-poker-5.test.sh green promised=380s actual=374s ratio=0.98
  units.test.sh green promised=169s actual=111s ratio=0.66
  watch.test.sh green promised=1509s actual=798s ratio=0.53
T38 queue ready=2026-12-05T02:45:31Z landed=2026-12-05T03:37:17Z minutes=51.8 runs=3 line=10.8 build=0.1 suites=12.6 rework=28.2 publish=0.0 nodrain=0.0 gate=1.6 width=2
  reader.test.sh green promised=348s actual=298s ratio=0.86
  session-poker-4.test.sh green promised=332s actual=205s ratio=0.62
  canonical-sdlc-evidence-gate-2.test.sh green promised=290s actual=155s ratio=0.53
T66 queue ready=2026-12-05T03:59:36Z landed=2026-12-05T04:04:59Z minutes=5.4 runs=2 line=0.3 build=0.1 suites=4.9 rework=0.0 publish=0.1 nodrain=0.0 gate=0.0 width=2
  reader.test.sh green promised=236s actual=294s ratio=1.25
  landing-line-2.test.sh green promised=232s actual=168s ratio=0.72
T37 queue ready=2026-12-05T04:02:56Z landed=2026-12-05T04:30:31Z minutes=27.6 runs=4 line=2.5 build=0.0 suites=5.7 rework=19.4 publish=0.1 nodrain=0.0 gate=0.0 width=5
  reader.test.sh green promised=219s actual=339s ratio=1.55
  handoff-file.test.sh green promised=89s actual=106s ratio=1.19
  engage.test.sh green promised=38s actual=36s ratio=0.95
  units.test.sh green promised=114s actual=107s ratio=0.94
T39 queue ready=2026-12-05T04:45:37Z landed=2026-12-05T04:51:20Z minutes=5.7 runs=3 line=0.3 build=0.1 suites=5.3 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=7
  hook-timeout.test.sh green promised=177s actual=316s ratio=1.79
  stop.test.sh green promised=68s actual=113s ratio=1.66
  canonical-sdlc-evidence-gate.test.sh green promised=44s actual=47s ratio=1.07
T68 queue ready=2026-12-05T06:22:42Z landed=2026-12-05T06:34:41Z minutes=12.0 runs=2 line=0.5 build=0.1 suites=11.4 rework=0.0 publish=0.0 nodrain=0.0 gate=1.3 width=5
  close-out-1.test.sh green promised=1059s actual=392s ratio=0.37
  close-out-3.test.sh green promised=368s actual=217s ratio=0.59
T67 queue ready=2026-12-05T06:21:05Z landed=2026-12-05T06:37:26Z minutes=16.4 runs=2 line=9.6 build=0.1 suites=2.1 rework=4.5 publish=0.0 nodrain=0.0 gate=0.0 width=4
  stop.test.sh green promised=145s actual=127s ratio=0.88
  binding.test.sh green promised=29s actual=23s ratio=0.79
T69 queue ready=2026-12-05T06:38:04Z landed=2026-12-05T06:55:45Z minutes=17.7 runs=3 line=0.7 build=0.1 suites=5.0 rework=11.9 publish=0.1 nodrain=0.0 gate=0.0 width=6
  run-predicate.test.sh green promised=9s actual=11s ratio=1.22
  proof-at-head.test.sh green promised=151s actual=122s ratio=0.81
  reader.test.sh green promised=189s actual=299s ratio=1.58
T40 queue ready=2026-12-05T08:33:04Z landed=2026-12-05T17:06:43Z minutes=513.6 runs=4 line=415.7 build=0.1 suites=13.6 rework=76.0 publish=8.3 nodrain=0.0 gate=7.7 width=2
  reader.test.sh green promised=309s actual=105s ratio=0.34
  door-landing.test.sh green promised=658s actual=494s ratio=0.75
  flat.test.sh green promised=455s actual=439s ratio=0.96
  hook-timeout.test.sh green promised=354s actual=228s ratio=0.64
T71 queue ready=2026-12-05T16:52:27Z landed=2026-12-05T17:13:28Z minutes=21.0 runs=2 line=15.1 build=0.1 suites=2.0 rework=3.7 publish=0.0 nodrain=0.0 gate=0.0 width=7
  log.test.sh green promised=8s actual=9s ratio=1.12
  run-mend.test.sh green promised=141s actual=122s ratio=0.87
T70 queue ready=2026-12-05T16:54:36Z landed=2026-12-05T17:17:32Z minutes=22.9 runs=3 line=15.4 build=0.2 suites=3.5 rework=3.8 publish=0.0 nodrain=0.0 gate=0.0 width=6
  landing-line-2.test.sh green promised=96s actual=161s ratio=1.68
  landing-line-1.test.sh green promised=168s actual=208s ratio=1.24
  worktree.test.sh green promised=1163s actual=65s ratio=0.06
T72 queue ready=2026-12-05T19:50:59Z landed=2026-12-05T20:03:33Z minutes=12.6 runs=4 line=0.8 build=0.3 suites=7.8 rework=3.6 publish=0.1 nodrain=0.0 gate=0.0 width=8
  spawn-worktree.test.sh green promised=24s actual=35s ratio=1.46
  door-landing.test.sh green promised=270s actual=464s ratio=1.72
  session-poker-5.test.sh green promised=158s actual=293s ratio=1.85
  notify.test.sh green promised=168s actual=157s ratio=0.93
T73 queue ready=2026-12-05T23:11:13Z landed=2026-12-05T23:15:05Z minutes=3.9 runs=2 line=0.6 build=0.1 suites=0.2 rework=3.0 publish=0.1 nodrain=0.0 gate=0.0 width=6
  fail-direction-table.test.sh green promised=21s actual=15s ratio=0.71
  hooks-closed.test.sh green promised=9s actual=10s ratio=1.11
T74 queue ready=2026-12-05T23:32:59Z landed=2026-12-05T23:45:04Z minutes=12.1 runs=4 line=0.4 build=0.1 suites=11.6 rework=0.0 publish=0.1 nodrain=0.0 gate=0.0 width=7
  session-poker-5.test.sh green promised=179s actual=310s ratio=1.73
  watch.test.sh green promised=749s actual=694s ratio=0.93
  landing-gate.test.sh green promised=10s actual=18s ratio=1.80
  session-poker-6.test.sh green promised=183s actual=215s ratio=1.17
T77 queue ready=2026-12-06T00:12:31Z landed=2026-12-06T00:17:59Z minutes=5.5 runs=2 line=0.4 build=0.1 suites=5.0 rework=0.0 publish=0.1 nodrain=0.0 gate=0.0 width=5
  session-poker-3.test.sh green promised=197s actual=206s ratio=1.05
  session-poker-5.test.sh green promised=310s actual=297s ratio=0.96
T75 queue ready=2026-12-06T00:22:25Z landed=2026-12-06T00:31:47Z minutes=9.4 runs=2 line=0.4 build=0.1 suites=8.8 rework=0.0 publish=0.1 nodrain=0.0 gate=0.1 width=2
  flat.test.sh green promised=455s actual=356s ratio=0.78
  door-landing.test.sh green promised=531s actual=526s ratio=0.99
T78 queue ready=2026-12-06T00:28:20Z landed=2026-12-06T00:43:11Z minutes=14.8 runs=1 line=4.0 build=0.1 suites=10.8 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=8
  watch.test.sh green promised=385s actual=648s ratio=1.68
T79 queue ready=2026-12-06T02:11:47Z landed=2026-12-06T02:21:31Z minutes=9.7 runs=3 line=0.4 build=0.1 suites=9.2 rework=0.0 publish=0.1 nodrain=0.0 gate=0.0 width=8
  flat.test.sh green promised=220s actual=362s ratio=1.65
  door-landing.test.sh green promised=263s actual=538s ratio=2.05
  door-landing-2.test.sh green promised=279s actual=552s ratio=1.98
T80 queue ready=2026-12-06T05:44:44Z landed=2026-12-06T05:52:47Z minutes=8.1 runs=6 line=0.5 build=0.1 suites=7.5 rework=0.0 publish=0.1 nodrain=0.0 gate=0.0 width=7
  flat.test.sh green promised=386s actual=388s ratio=1.01
  reader.test.sh green promised=49s actual=101s ratio=2.06
  session-poker-3.test.sh green promised=125s actual=262s ratio=2.10
  session-poker-5.test.sh green promised=201s actual=357s ratio=1.78
  release-approval-2.test.sh green promised=236s actual=449s ratio=1.90
  run-predicate.test.sh green promised=10s actual=15s ratio=1.50
T81 queue ready=2026-12-06T07:04:13Z landed=2026-12-06T07:15:49Z minutes=11.6 runs=2 line=0.4 build=0.1 suites=11.1 rework=0.0 publish=0.1 nodrain=0.0 gate=0.0 width=8
  watch.test.sh green promised=406s actual=666s ratio=1.64
  session-poker-6.test.sh green promised=122s actual=199s ratio=1.63
T56 queue ready=2026-12-06T07:23:17Z landed=2026-12-06T07:23:53Z minutes=0.6 runs=2 line=0.4 build=0.0 suites=0.1 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=6
  doctor.test.sh green promised=41s actual=6s ratio=0.15
  detect.test.sh green promised=17s actual=2s ratio=0.12
T82 queue ready=2026-12-06T09:14:23Z landed=2026-12-06T09:30:32Z minutes=16.1 runs=11 line=0.5 build=0.0 suites=15.6 rework=0.0 publish=0.1 nodrain=0.0 gate=0.1 width=11
  doctor.test.sh green promised=4s actual=10s ratio=2.50
  detect.test.sh green promised=1s actual=4s ratio=4.00
  plan-page.test.sh green promised=128s actual=142s ratio=1.11
  door-landing.test.sh green promised=278s actual=544s ratio=1.96
  door-landing-2.test.sh green promised=270s actual=588s ratio=2.18
  session-poker-6.test.sh green promised=140s actual=241s ratio=1.72
  close-out-1.test.sh green promised=271s actual=426s ratio=1.57
  pr-route.test.sh green promised=154s actual=338s ratio=2.19
  pr-route-2.test.sh green promised=377s actual=406s ratio=1.08
  close-replay-single.test.sh green promised=49s actual=51s ratio=1.04
  rehearsal-failed-review.test.sh green promised=744s actual=926s ratio=1.24
T83 queue ready=2026-12-06T09:42:03Z landed=2026-12-06T09:58:50Z minutes=16.8 runs=22 line=0.5 build=0.1 suites=16.2 rework=0.0 publish=0.1 nodrain=0.0 gate=4.9 width=8
  doctor.test.sh green promised=10s actual=9s ratio=0.90
  detect.test.sh green promised=3s actual=3s ratio=1.00
  plan-page.test.sh green promised=142s actual=153s ratio=1.08
  door-landing.test.sh green promised=544s actual=583s ratio=1.07
  door-landing-2.test.sh green promised=588s actual=611s ratio=1.04
  session-poker-6.test.sh green promised=241s actual=255s ratio=1.06
  close-out-1.test.sh green promised=426s actual=460s ratio=1.08
  pr-route.test.sh green promised=338s actual=361s ratio=1.07
  pr-route-2.test.sh green promised=406s actual=434s ratio=1.07
  close-replay-single.test.sh green promised=51s actual=55s ratio=1.08
  rehearsal-failed-review.test.sh green promised=926s actual=958s ratio=1.03
  handoff-file.test.sh green promised=93s actual=124s ratio=1.33
  archive.test.sh green promised=14s actual=8s ratio=0.57
  close-out-3.test.sh green promised=368s actual=266s ratio=0.72
  exits.test.sh green promised=49s actual=19s ratio=0.39
  log.test.sh green promised=28s actual=10s ratio=0.36
  notify.test.sh green promised=157s actual=189s ratio=1.20
  patrol-stale.test.sh green promised=8s actual=4s ratio=0.50
  proof-at-head.test.sh green promised=139s actual=136s ratio=0.98
  release-approval-2.test.sh green promised=449s actual=393s ratio=0.88
  run-mend.test.sh green promised=275s actual=140s ratio=0.51
  scale-profile.test.sh green promised=89s actual=18s ratio=0.20
```

## 2.6.0 — 2026-12-02

This release keeps a run moving while you are away. When the run owes an act, such as a row ready to start, a landing
to mark or a writer gone quiet, the session is woken and woken again at a lengthening gap until the act is taken. What
is owed is read from the run's state each time, so an act is never told once and then forgotten, and that holds after a
turn dies on a failed request too. If the loop that wakes it is gone, one message goes to your phone. The plan card
shows how wide a plan runs against the room the machine has, and refuses a row that waits on a whole run without saying
why. When room sits unused while rows wait, the loop asks the orchestrator about it. Rules that refused correct work
now read what they rule on: a push from a feature-branch tree, a long command split in two, a path set earlier in the
same call, a flat plan at the close, the resume line, a test's name. A suite's result is not earned twice on the same
tree, and the release check runs before the suites. The code that migrated a machine installed before bionic was a
plugin is gone, which repays the size loan 2.5.0 took. Each size budget now counts one kind of text, and grows only by
what the person approves on the plan.

It is not finished. The witness phones a false alarm when a watcher is ended by a signal, and when a woken turn runs
longer than ten minutes. The loop was walked live only through turns that died, never through one that succeeded. This
run was driven by the installed 2.5.0, so the new loop, its rebuild and the new landing line are proved by their suites
and a walk, not by the run that built them. The plan-page suite has no green run at the release head: run alone three
times there, it failed 25 to 30 of 137 cases on the commit wall's 11-second deadline, with the failing set moving
between runs. It failed the same way with the version files reverted, on a machine whose Defender extension could not be
restarted. It was green at `0416498b` in the whole run, and is run again at the release head when the machine is
restored. Some owed facts are still read wider or narrower than the act they stand for; those cases are listed under
Known limits.

Of the 59 criteria, the auditor confirmed 54 at `14890f45`, refuted 3 (AC-1.1, AC-2.2 and AC-18.1) and could not verify
2 (AC-11.1 and AC-14.2). The person ruled that the refuted ones and the unproved ready are built in this release, not
waived (D50). What is owed is now read from the run's state. The plan card now sets its peak width against the
machine's room. A case now proves that a row made ready beside a whole run is told the run will be void; the code was
already right. The criteria read again after the rebuild found two acts still ended by the wrong fact: an agent started
without its checks was read from the agent panel, and a delivery was owed only on the pass that closed the run. The
person ruled both fixed in this release too (D51). Read a third time at `0416498b`, all 59 criteria are confirmed, and
the auditor's second read there passed with 59 of 59 confirmed and no findings. The critic's third and fourth passes
drove the rebuild and the two ends; what they required was fixed before it landed.

**The four numbers the release steers by** (D3). Each is read at `05822220`, the head after the last change landed,
from the run's log by `landing-report --scorecard` and `landing-report`, the third by this release's tree only. A miss
lands with its number.

| target | measured | verdict |
|---|---|---|
| one stop on the unattended half | 12 | missed by 11 |
| median ready to landed under 15 minutes | 16.1 min over 62 landings (p75 41.5, widest T69 at 137.3) | missed by 1.1 min |
| the planned whole runs, and at most one unplanned | 5 of 5 planned, 0 unplanned, 0 without a result | met as counted; the last ended with one red case, since fixed |
| no row ready with room and nothing started | not measured: the log holds no room event | not measured |

- **The stops.** All twelve are decisions put to the person after the plan was approved. The room for the tests was
  put twice (D45). The split of three suites too long for the landing's bar was put twice (D46). The new log types
  (D47), the turn end's slowness (D48) and its test room (D49) were put once each. What to do about the criteria the
  reviews refuted was put four times (D50). The person answered the third with a question, what the most elegant design
  from first principles would be, and ruled on the fourth: rebuild what is owed, and fix the card and the test, in this
  release. The two ends the criteria's third read found were put once (D51).
- **The median.** It missed by 1.1 minutes. It stood at 14.3 to 14.8 minutes until the last fixes landed, each slower
  than that. The widest row, the rebuild of what is owed at 137.3 minutes from ready to landed, was returned once by
  the landing line and corrected twice on review before it landed. The next, 106.7 minutes, waited on the release
  check's refusal of a log type the judge did not yet rule.
- **The whole runs.** Seven were started. The first after the cuts ended when the head moved under it, and left no
  log. Its second run found two suites red. The run after the build was then run twice at the same head, once as its
  row and once as the regression proof, about 22 minutes spent twice. The run after the fixes was green. The run after
  the rebuild found two suites red, each on a test still pinning the rule the rebuild replaced; the tests were
  rewritten with no code changed. The run after the two ends, the fifth planned, ended
  `Gating: 79 passed, 1 failed` at `0416498b`: one case of the worktree suite sleeps three seconds and expects a
  background landing to have made two candidates by then, and found one. No landing code changed since that suite was
  green in the run before, and the run took 3,097 s on a machine slowed by its virus scanner. It is recorded as a run
  with one red case, not as a green one. That case waited on a clock; it now waits on the landing's first candidate,
  and the landing of that fix ran the suite green.
- **The room.** This release's tick writes a room event, and the situation report counts narrow minutes from it. The
  installed 2.5.0 drove this run and writes none, so the number cannot be read for this release. The nearest figure is
  394 minutes ready and unstarted, which does not ask whether there was room.

**The sizes.** Read at `05822220`, the head after the last change landed; this entry's own row adds no counted text.
Before is `v2.5.0` (`83a87350`), counted by `bash tests/lib/release-check.sh --count <commit>`, which prints `tests code
executable comment tools`: `2626912 2608145 1921298 686847 0` before, `2626902 2548781 1877570 671211 0` at the
removal's last landing (`dbbb2247`), and `2659905 2582914 1904129 678785 23356` at `05822220`.

| what | before | after | target | delta |
|---|---|---|---|---|
| executable code | 1,921,298 | 1,904,129 | at most 1,901,653 once the removal lands; no larger than before at the end | −17,169; met both: 1,877,570 after the removal, −43,728 |
| tests | 2,626,912 | 2,659,905 | 2,626,912 plus the 33,000 the person approved | +32,993, 7 under the ceiling |
| workshop (`tools/`) | 0 | 23,356 | 0 plus the 23,356 the plan states for the move | +23,356, at the ceiling |
| comments | 686,847 (0.357 of executable) | 678,785 (0.356 of executable) | a third of executable, 634,709 | −8,062; missed by 44,076 |
| the whole run | 1,155 s, 76 suites | 3,097 s, 80 suites, at `0416498b`, one red case | none in this release | +1,942 s |

The tests grew by 32,993 characters even after 23,540 moved out to the workshop, so the proof grew by about 56,500. The
plan had estimated 22,160 added and a net of about 14,400. The rows' tests came to about three times their estimates.
The person approved a net of 30,000 measured from the rows' own cells (D45), then 1,000 more for the turn end's fix
(D49), and with the rebuild 3,000 over the first 30,000 in all (D50). The executable code fell after the removal, then
grew back by 26,559 as the rows landed, and ends 17,169 under 2.5.0 with no room named. The whole run was not a target
of this release. The last whole run took 3,097 s against 2.5.0's 1,155 s, on four more suites and a machine its virus
scanner slowed to 11 to 13 ms a program start; the four before it took 1,292 to 1,814 s.

**What you do when you upgrade.**
- **Update the plugin and restart Claude Code with no agent out.** The watcher is now also registered on the dead turn,
  the session start and an agent's end, and a session reads its hooks when it starts.
- **If this machine was installed before bionic was a plugin and has not run setup since,** this release no longer
  migrates it. The doctor prints one line naming the shell startup file that still holds the retired block: install
  2.5.0 and run its setup once, or delete the block by hand.
- **A plan whose build row waits on a whole run must say why.** Write `· waits-run: <reason>` in the row's task cell, or
  the plan card refuses to draw and names the row.
- **A plan states the tests and workshop text it adds.** A row's task cell may carry `· tests-adds:`, `· tests-removes:`,
  `· tools-adds:` and `· tools-removes:`. The plan card sums each kind, and the release check holds each at the last
  release's count plus the net the approved plan states.
- **`release-check.sh --count` prints five numbers,** the workshop's last. The landing report's runs line gains
  `reused=<n>`. A script that splits either by position sees one field more.
- **New verbs.** `session-poker.sh width --why '<reason>'` answers the width question until a row lands, a wait moves or
  the room changes. `task-add --ruled '<words>'` births a fourth fix on one file when the person has ruled it. A row may
  declare a check owed before the release card with `· before-card: <name>`.
- **The landing's time bar starts again.** It keys a command by its first 40 characters and the checksum of the whole,
  so history kept under the old key no longer matches, once.
- The plan format stays at `canonical_sdlc_version: 15`. It is a minor release.

### What shipped

**One loop owns what is owed** (`adr-098`).
- What is owed is a fact of the run's state. A line the tick prints says what is true now, and is printed while its fact
  holds and gone when it does not; nothing records that a line was said. One list holds what is owed, and the tick's
  print and the watcher's wake are two views of it, so the wake never parses printed text. It amends ADR-080's decision
  3.
- Each kind has a fact that ends it. A gate request is owed until its ask is sent or its asker is gone. A missed goal is
  owed until it is put to you; your answer stands while the goal stays missed, and a goal reached and then missed again
  is owed again. A returned row is owed until it is made ready again or its writer's tree changes from what it queued,
  so a return that comes back while the writer is still writing its report is still said. A refused landing is owed
  until it lands. An agent started without its checks is owed, as its own subject, until its stop is recorded or its
  row is acked; the agent panel is not read. An agent ended by TaskStop never reaches the hook that records its stop,
  so its wake names `stop-orders.sh stopped <its id>`, which records it. A landing is owed until the orchestrator's
  own tick has told it, and so is a delivery, whichever pass or person closed the run and even after a new run has
  started; its wake says to do the acts in the close's account, then run `session-poker.sh tick`.
- Only the orchestrator's own tick writes what it has shown: the digest it compares against and the told file. A pass
  run by the watcher reads both and writes neither, so a pass never uses up the telling of an act. The told file's one
  writer refuses a link and an unsafe folder.
- Each owed act is kept in the watch record with the time of its last wake and a count. The same act wakes again at the
  interval doubled per wake, to 60 minutes at most, and a new act wakes at once. Each act's key travels whole beside the
  line, so a long line cut for the person never drops an act.
- The watcher starts on the turn end, the dead turn, the session start and an agent's end. A start that finds a live
  watcher exits. No wake comes sooner than two seconds after the claim.
- Each pass is a child with a limit. A failed pass is counted and the watcher goes on; the third failure in a row wakes
  once as `FAILED`. A watcher ended by a signal rests as `killed`, and any hook that finds a record naming a dead watcher
  rewrites it as `lost`.
- The watcher leaves a witness that outlives it by ten minutes. It sends one message to the phone when no watcher claims
  the record after a wake, or when the watcher is gone with no rest. It cannot wake the session and starts nothing.
- The phone carries only asks that wait on the person, and a repeat only when the ask holds work.

**Work never waits for a check** (`adr-099`).
- One function reports a plan's width: the longest chain, the peak, the mean, each narrow stretch with the rows that hold
  it, and each edge's class. The plan card prints it, and refuses a build row that waits on a whole run with no reason.
- The plan card sets the peak against the room the machine has now, read by the same function the tick uses:
  `<peak> · room for <n> now`. It adds the writer count a plan declares only when the plan declares one.
- The fill reads the machine's room when no row is ready. With room, rows waiting and none ready, the tick prints a
  `WIDTH` line, and from the second such pass the loop wakes the orchestrator with the chain, the rows that wait only on a
  whole run and a row large enough to split.
- An answer given with `width --why` quiets the question until its facts change. The report never calls an edge
  removable.
- The situation report and the scorecard count the narrow minutes and the whole runs, planned and unplanned.

**A rule judges its subject** (`adr-100`).
- The push wall reads the branch of the tree the push runs in, and its refusal names a push it admits.
- One key serves the landing's time bar and the booked history: a readable prefix and the checksum of the whole command.
- The farm-out wall reads each segment with the assignments before it, takes a path it cannot resolve for no suite, and
  offers a timeout only where one admits the call.
- The close archives a flat task-scale plan by its own name.
- Session start prints the resume line with the tool's own path, and the line runs from any folder.
- A regression birth keeps the test's name as written.
- A row's birth is a recorded fact. A refused birth writes an `unborn` event with its reason, the scheduler leaves the
  row out, and the tick names it.

**Proof is earned once** (`adr-101`).
- The landing skips a suite whose green verdict stands at the candidate's tree, and says so with `reused=`. The landing
  stays independent: a writer's own run is never its proof.
- The tick's due line and the verb's refusal ask the reader the step advance asks.
- The landing renders the release numbers and runs the release check before the first suite.
- A birth or a ready that writes what a running whole run reads prints `VOID` with the verb that stops the run. A case
  proves each, and that a row whose files the run does not read is told nothing.

**A budget counts its own kind** (`adr-102`).
- The product, the proof and the workshop are counted apart, each held at the last release's count plus the net the
  approved plan states. The three measuring tools moved to `tools/`.
- The release check refuses a function defined in the tests that no line calls, and names it.

**The removal and the gates' tests.** The code that migrated and cleaned up a pre-plugin install is gone from the
remover, setup, the doctor and the libraries, about 43,700 characters of executable code. 39 test helpers no line called
were cut. The database wall, the release check's version pair and executable ceiling, and the dispatch wall's refusal of
an unapproved plan have their first tests. The release check renders the head's pages with its own renderer and refuses
a page that differs from its render. One test helper ends a saved process, checking that it is still the one saved.

**Smaller fixes.** The turn end reads the run's facts once, where it read and summed the log about 21 times, so a turn end
on a copy of this run fell from about 4.5 s to about 1.9 s, and a long run's turn end is judged in time again instead of
refused as late. Three suites over the landing's bar were split. A rendered
Known limits keeps the written section whole and adds only the deferred sentences it lacks. The release card lists the
checks owed before it, each as run with its result or not run. The turn end's ledger leaves out a whole-run row whose run is
in flight.

### The reviews

Rendered from the plan's review and waiver lines, in the order they were registered.

- adversarial review, whole: fail at 6bd4d8ab by T44, 2026-12-02T13:44:41Z (`critic-adversarial.md`)
- structure review, whole: flag at 6bd4d8ab by T44, 2026-12-02T13:44:57Z (`critic-structure.md`)
- adversarial review, piece: fail at 14890f45 by T44-r2, 2026-12-02T18:31:55Z (`critic-adversarial-r2.md`)
- structure review, piece: fail at 14890f45 by T44-r2, 2026-12-02T18:32:14Z (`critic-structure-r2.md`)
- evidence review, whole: flag at 14890f45 by T43, 2026-12-02T18:56:47Z (`auditor-evidence.md`)
- adversarial review, piece: flag at 5edeb2d4 by T44-r3, 2026-12-03T02:16:53Z (`critic-adversarial-r3.md`)
- structure review, piece: flag at 5edeb2d4 by T44-r3, 2026-12-03T02:17:28Z (`critic-structure-r3.md`)
- adversarial review, piece: flag at 9ffdfb36 by T44-r3, 2026-12-03T08:08:55Z (`critic-adversarial-r4.md`)
- structure review, piece: flag at 9ffdfb36 by T44-r3, 2026-12-03T08:09:56Z (`critic-structure-r4.md`)
- evidence review, piece: pass at 0416498b by T43, 2026-12-03T09:05:43Z (`auditor-evidence-r2.md`)

### Known limits

- The witness phones that the loop is gone when a watcher is ended by a signal, even one that wrote its rest first, so a deliberate stop of a session can send a false alarm.
- The witness phones when no watcher has claimed the record within ten minutes of a wake, so a woken turn that runs longer than ten minutes with no agent ending sends a false alarm while the session is working.

### The landing numbers

`landing-report --rows` at 058222207d8a4de09833b026ad167f5865c77641 on 2026-12-03T11:09:45Z:

```
landings: queue=62 hand=0 git=0 · ready-to-landed median=16.1m p75=41.5m max=137.3m · runs: green=194 red=2 none=0 discarded=0 red-then-green=0 run=522 absent=0 · waited median=153s · killed=0
T1 queue ready=2026-12-02T00:32:15Z landed=2026-12-02T00:33:13Z minutes=1.0 runs=2 line=0.0 build=0.0 suites=0.7 rework=0.0 publish=0.2 nodrain=0.0 gate=0.0 width=7
  loader.test.sh green promised=4s actual=3s ratio=0.75
  doctor-walls.test.sh green promised=51s actual=39s ratio=0.76
T2 queue ready=2026-12-02T00:42:16Z landed=2026-12-02T00:46:10Z minutes=3.9 runs=3 line=0.0 build=0.0 suites=0.7 rework=2.9 publish=0.3 nodrain=0.0 gate=0.0 width=7
  loader.test.sh green promised=3s actual=3s ratio=1.00
  doctor-walls.test.sh green promised=39s actual=40s ratio=1.03
  doctor.test.sh green promised=3s actual=5s ratio=1.67
T3 queue ready=2026-12-02T00:49:14Z landed=2026-12-02T00:50:16Z minutes=1.0 runs=5 line=0.0 build=0.0 suites=0.7 rework=0.0 publish=0.3 nodrain=0.0 gate=0.0 width=6
  loader.test.sh green promised=3s actual=5s ratio=1.67
  doctor-walls.test.sh green promised=40s actual=42s ratio=1.05
  doctor.test.sh green promised=4s actual=5s ratio=1.25
  detect.test.sh green promised=2s actual=2s ratio=1.00
  detect-probes.test.sh green promised=17s actual=15s ratio=0.88
T4 queue ready=2026-12-02T01:03:19Z landed=2026-12-02T01:04:57Z minutes=1.6 runs=7 line=0.0 build=0.0 suites=1.2 rework=0.0 publish=0.3 nodrain=0.0 gate=0.0 width=7
  loader.test.sh green promised=3s actual=6s ratio=2.00
  doctor-walls.test.sh green promised=35s actual=45s ratio=1.29
  doctor.test.sh green promised=3s actual=7s ratio=2.33
  detect.test.sh green promised=1s actual=3s ratio=3.00
  detect-probes.test.sh green promised=13s actual=16s ratio=1.23
  spawn-worktree.test.sh green promised=30s actual=32s ratio=1.07
  worktree.test.sh green promised=65s actual=74s ratio=1.14
T5 queue ready=2026-12-02T01:06:34Z landed=2026-12-02T01:19:40Z minutes=13.1 runs=8 line=0.0 build=0.0 suites=12.7 rework=0.0 publish=0.3 nodrain=0.0 gate=0.1 width=8
  patrol-duties-gate.test.sh green promised=48s actual=54s ratio=1.12
  run.test.sh green promised=17s actual=25s ratio=1.47
  canonical-sdlc-evidence-gate.test.sh green promised=55s actual=66s ratio=1.20
  dispatch-preflight-3.test.sh green promised=10s actual=14s ratio=1.40
  landing-line-1.test.sh green promised=508s actual=518s ratio=1.02
  release-approval-2.test.sh green promised=238s actual=366s ratio=1.54
  close-out-1.test.sh green promised=663s actual=594s ratio=0.90
  door-landing.test.sh green promised=607s actual=746s ratio=1.23
T48 queue ready=2026-12-02T01:20:28Z landed=2026-12-02T01:34:13Z minutes=13.8 runs=1 line=0.0 build=0.0 suites=12.5 rework=0.8 publish=0.3 nodrain=0.0 gate=0.0 width=7
  door-landing.test.sh green promised=373s actual=752s ratio=2.02
T36 queue ready=2026-12-02T01:24:04Z landed=2026-12-02T01:35:42Z minutes=11.6 runs=0 line=10.2 build=0.1 suites=1.1 rework=0.0 publish=0.3 nodrain=0.0 gate=0.0 width=-
T6 queue ready=2026-12-02T01:25:13Z landed=2026-12-02T01:35:43Z minutes=10.5 runs=0 line=9.1 build=0.1 suites=1.1 rework=0.0 publish=0.3 nodrain=0.0 gate=0.0 width=-
T34 queue ready=2026-12-02T01:27:49Z landed=2026-12-02T01:35:44Z minutes=7.9 runs=3 line=6.5 build=0.1 suites=1.1 rework=0.0 publish=0.3 nodrain=0.0 gate=0.0 width=4
  dispatch-preflight-3.test.sh green promised=11s actual=14s ratio=1.27
  doctor.test.sh green promised=8s actual=8s ratio=1.00
  canonical-sdlc-evidence-gate.test.sh green promised=62s actual=63s ratio=1.02
T38 queue ready=2026-12-02T01:56:44Z landed=2026-12-02T02:13:49Z minutes=17.1 runs=6 line=0.0 build=0.0 suites=16.6 rework=0.0 publish=0.4 nodrain=0.0 gate=0.3 width=4
  session-sweeper.test.sh green promised=20s actual=24s ratio=1.20
  watch.test.sh green promised=730s actual=789s ratio=1.08
  landing-gate.test.sh green promised=38s actual=24s ratio=0.63
  alive.test.sh green promised=18s actual=3s ratio=0.17
  worktree.test.sh green promised=83s actual=112s ratio=1.35
  stop.test.sh green promised=159s actual=157s ratio=0.99
T37 queue ready=2026-12-02T02:09:23Z landed=2026-12-02T02:27:41Z minutes=18.3 runs=1 line=4.5 build=0.1 suites=13.4 rework=0.0 publish=0.3 nodrain=0.0 gate=0.1 width=1
  door-landing.test.sh green promised=789s actual=797s ratio=1.01
T35 queue ready=2026-12-02T02:04:54Z landed=2026-12-02T02:41:05Z minutes=36.2 runs=1 line=21.9 build=0.1 suites=12.9 rework=0.9 publish=0.3 nodrain=0.0 gate=0.0 width=5
  door-landing.test.sh green promised=449s actual=774s ratio=1.72
T50 queue ready=2026-12-02T02:29:11Z landed=2026-12-02T02:56:49Z minutes=27.6 runs=0 line=11.9 build=0.1 suites=15.2 rework=0.0 publish=0.4 nodrain=0.0 gate=0.1 width=-
T9 queue ready=2026-12-02T02:18:25Z landed=2026-12-02T02:56:50Z minutes=38.4 runs=0 line=20.5 build=0.1 suites=15.2 rework=2.2 publish=0.4 nodrain=0.0 gate=0.1 width=-
T16 queue ready=2026-12-02T02:19:29Z landed=2026-12-02T02:56:51Z minutes=37.4 runs=7 line=19.4 build=0.1 suites=15.2 rework=2.2 publish=0.4 nodrain=0.0 gate=0.1 width=6
  door-landing.test.sh green promised=477s actual=910s ratio=1.91
  doctor-patrol.test.sh green promised=23s actual=43s ratio=1.87
  watch.test.sh green promised=394s actual=703s ratio=1.78
  dispatch-preflight-3.test.sh green promised=8s actual=16s ratio=2.00
  stop.test.sh green promised=81s actual=150s ratio=1.85
  session-poker-5.test.sh green promised=308s actual=427s ratio=1.39
  slots.test.sh green promised=82s actual=112s ratio=1.37
T14 queue ready=2026-12-02T02:41:54Z landed=2026-12-02T02:59:56Z minutes=18.0 runs=2 line=15.1 build=0.0 suites=2.6 rework=0.0 publish=0.3 nodrain=0.0 gate=0.0 width=4
  units.test.sh green promised=127s actual=153s ratio=1.20
  slots.test.sh green promised=112s actual=113s ratio=1.01
T49 queue ready=2026-12-02T02:28:10Z landed=2026-12-02T03:54:06Z minutes=85.9 runs=3 line=13.0 build=0.1 suites=52.2 rework=19.6 publish=1.1 nodrain=0.0 gate=8.4 width=1
  door-landing.test.sh green promised=953s actual=1960s ratio=2.06
  plan-page.test.sh green promised=198s actual=448s ratio=2.26
  canonical-sdlc-governing-skill.test.sh green promised=57s actual=208s ratio=3.65
T8 queue ready=2026-12-02T03:18:11Z landed=2026-12-02T04:37:26Z minutes=79.2 runs=0 line=36.2 build=0.7 suites=41.6 rework=0.0 publish=0.7 nodrain=0.0 gate=16.7 width=-
T21 queue ready=2026-12-02T03:50:13Z landed=2026-12-02T04:37:29Z minutes=47.3 runs=0 line=4.2 build=0.7 suites=41.6 rework=0.0 publish=0.8 nodrain=0.0 gate=16.7 width=-
T22 queue ready=2026-12-02T03:50:29Z landed=2026-12-02T04:37:30Z minutes=47.0 runs=0 line=4.0 build=0.7 suites=41.6 rework=0.0 publish=0.8 nodrain=0.0 gate=16.7 width=-
T18 queue ready=2026-12-02T03:54:03Z landed=2026-12-02T04:37:32Z minutes=43.5 runs=14 line=0.4 build=0.7 suites=41.6 rework=0.0 publish=0.8 nodrain=0.0 gate=16.7 width=3
  watch.test.sh green promised=1309s actual=1421s ratio=1.09
  doctor-restart.test.sh green promised=336s actual=508s ratio=1.51
  doctor-patrol.test.sh green promised=43s actual=118s ratio=2.74
  dispatch-preflight-3.test.sh green promised=36s actual=39s ratio=1.08
  notify.test.sh green promised=567s actual=490s ratio=0.86
  archive.test.sh green promised=14s actual=19s ratio=1.36
  close-out-1.test.sh green promised=1510s actual=1153s ratio=0.76
  handoff-file.test.sh green promised=336s actual=304s ratio=0.90
  session.test.sh green promised=2s actual=16s ratio=8.00
  canonical-sdlc-evidence-gate.test.sh green promised=156s actual=177s ratio=1.13
  canonical-sdlc-evidence-gate-2.test.sh green promised=369s actual=445s ratio=1.21
  placement.test.sh green promised=9s actual=29s ratio=3.22
  hooks-closed.test.sh green promised=40s actual=40s ratio=1.00
  context.test.sh green promised=16s actual=18s ratio=1.12
T20 queue ready=2026-12-02T03:37:59Z landed=2026-12-02T04:59:15Z minutes=81.3 runs=0 line=54.2 build=0.1 suites=20.6 rework=5.8 publish=0.6 nodrain=0.0 gate=1.1 width=-
T26 queue ready=2026-12-02T04:36:25Z landed=2026-12-02T04:59:16Z minutes=22.9 runs=7 line=1.6 build=0.1 suites=20.6 rework=0.0 publish=0.6 nodrain=0.0 gate=1.1 width=4
  farm-out-reminder.test.sh green promised=115s actual=70s ratio=0.61
  background-suite-guard.test.sh green promised=120s actual=67s ratio=0.56
  hook-timeout.test.sh green promised=400s actual=307s ratio=0.77
  notify.test.sh green promised=388s actual=363s ratio=0.94
  session-poker-3.test.sh green promised=243s actual=423s ratio=1.74
  session-poker-4.test.sh green promised=624s actual=724s ratio=1.16
  session-poker-5.test.sh green promised=472s actual=574s ratio=1.22
T53 queue ready=2026-12-02T05:06:05Z landed=2026-12-02T05:20:34Z minutes=14.5 runs=2 line=9.2 build=0.0 suites=4.8 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=4
  session-poker-4.test.sh green promised=684s actual=217s ratio=0.32
  session-poker-6.test.sh green promised=499s actual=286s ratio=0.57
T29 queue ready=2026-12-02T05:18:32Z landed=2026-12-02T06:00:48Z minutes=42.3 runs=5 line=2.1 build=0.0 suites=15.8 rework=0.0 publish=24.3 nodrain=0.0 gate=0.1 width=6
  door-landing.test.sh green promised=376s actual=945s ratio=2.51
  landing-line-1.test.sh green promised=207s actual=548s ratio=2.65
  pr-route.test.sh green promised=195s actual=383s ratio=1.96
  spawn-worktree.test.sh green promised=50s actual=57s ratio=1.14
  worktree.test.sh green promised=67s actual=109s ratio=1.63
T56 queue ready=2026-12-02T04:48:54Z landed=2026-12-02T06:08:00Z minutes=79.1 runs=10 line=50.2 build=0.4 suites=21.6 rework=6.4 publish=0.4 nodrain=0.0 gate=1.8 width=4
  release-approval-2.test.sh green promised=525s actual=481s ratio=0.92
  stop.test.sh green promised=218s actual=202s ratio=0.93
  close-out-3.test.sh green promised=398s actual=459s ratio=1.15
  session-poker-4.test.sh green promised=541s actual=636s ratio=1.18
  units.test.sh green promised=189s actual=220s ratio=1.16
  slots.test.sh green promised=183s actual=138s ratio=0.75
  stop-orders.test.sh green promised=110s actual=27s ratio=0.25
  session-poker-5.test.sh green promised=799s actual=442s ratio=0.55
  handoff-file.test.sh green promised=272s actual=161s ratio=0.59
  session.test.sh green promised=3s actual=5s ratio=1.67
T33 queue ready=2026-12-02T04:38:51Z landed=2026-12-02T06:08:01Z minutes=89.2 runs=0 line=60.1 build=0.4 suites=21.6 rework=6.6 publish=0.4 nodrain=0.0 gate=1.8 width=-
T24 queue ready=2026-12-02T05:22:55Z landed=2026-12-02T06:08:02Z minutes=45.1 runs=0 line=38.0 build=0.2 suites=6.5 rework=0.0 publish=0.4 nodrain=0.0 gate=0.1 width=-
T30 queue ready=2026-12-02T05:22:56Z landed=2026-12-02T06:08:03Z minutes=45.1 runs=9 line=38.0 build=0.2 suites=6.5 rework=0.0 publish=0.5 nodrain=0.0 gate=0.1 width=10
  handoff-file.test.sh green promised=97s actual=160s ratio=1.65
  session.test.sh green promised=3s actual=6s ratio=2.00
  release-approval-2.test.sh green promised=508s actual=388s ratio=0.76
  stop.test.sh green promised=198s actual=165s ratio=0.83
  close-out-3.test.sh green promised=230s actual=368s ratio=1.60
  session-poker-4.test.sh green promised=139s actual=256s ratio=1.84
  units.test.sh green promised=145s actual=163s ratio=1.12
  spawn-worktree.test.sh green promised=40s actual=57s ratio=1.43
  stop-orders.test.sh green promised=46s actual=33s ratio=0.72
T54 queue ready=2026-12-02T05:28:14Z landed=2026-12-02T06:11:33Z minutes=43.3 runs=0 line=32.7 build=7.4 suites=2.9 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=-
T57 queue ready=2026-12-02T05:35:01Z landed=2026-12-02T06:11:34Z minutes=36.5 runs=2 line=25.9 build=7.4 suites=2.9 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=6
  landing-line-2.test.sh green promised=101s actual=171s ratio=1.69
  log.test.sh green promised=6s actual=5s ratio=0.83
T19 queue ready=2026-12-02T06:15:25Z landed=2026-12-02T06:18:44Z minutes=3.3 runs=3 line=0.0 build=0.0 suites=2.8 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=7
  landing-line-1.test.sh green promised=134s actual=167s ratio=1.25
  units.test.sh green promised=145s actual=129s ratio=0.89
  booked.test.sh green promised=27s actual=38s ratio=1.41
T23 queue ready=2026-12-02T04:39:56Z landed=2026-12-02T06:26:35Z minutes=106.7 runs=5 line=23.1 build=0.2 suites=22.5 rework=60.4 publish=0.4 nodrain=0.0 gate=1.8 width=5
  units.test.sh green promised=220s actual=171s ratio=0.78
  slots.test.sh green promised=95s actual=120s ratio=1.26
  stop-orders.test.sh green promised=55s actual=29s ratio=0.53
  session-poker-4.test.sh green promised=557s actual=265s ratio=0.48
  session-poker-5.test.sh green promised=448s actual=438s ratio=0.98
T55 queue ready=2026-12-02T05:28:11Z landed=2026-12-02T06:36:19Z minutes=68.1 runs=0 line=43.2 build=0.1 suites=9.1 rework=15.2 publish=0.5 nodrain=0.0 gate=0.0 width=-
T52 queue ready=2026-12-02T06:24:30Z landed=2026-12-02T06:36:20Z minutes=11.8 runs=4 line=2.2 build=0.1 suites=9.1 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=6
  door-landing-2.test.sh green promised=387s actual=547s ratio=1.41
  landing-line-1.test.sh green promised=380s actual=167s ratio=0.44
  fail-direction-table.test.sh green promised=73s actual=23s ratio=0.32
  dispatch-preflight-3.test.sh green promised=20s actual=15s ratio=0.75
T27 queue ready=2026-12-02T06:29:05Z landed=2026-12-02T06:51:10Z minutes=22.1 runs=0 line=7.4 build=0.1 suites=12.4 rework=0.0 publish=2.3 nodrain=0.0 gate=0.6 width=-
T32 queue ready=2026-12-02T06:32:33Z landed=2026-12-02T06:51:11Z minutes=18.6 runs=6 line=3.9 build=0.1 suites=12.4 rework=0.0 publish=2.3 nodrain=0.0 gate=0.6 width=2
  landing-line-1.test.sh green promised=190s actual=275s ratio=1.45
  door-landing.test.sh green promised=1163s actual=512s ratio=0.44
  units.test.sh green promised=171s actual=184s ratio=1.08
  reader.test.sh green promised=160s actual=82s ratio=0.51
  release-approval-2.test.sh green promised=481s actual=449s ratio=0.93
  canonical-sdlc-governing-skill.test.sh green promised=97s actual=55s ratio=0.57
T15 queue ready=2026-12-02T07:04:28Z landed=2026-12-02T07:08:48Z minutes=4.3 runs=3 line=0.0 build=0.1 suites=3.8 rework=0.0 publish=0.5 nodrain=0.0 gate=0.1 width=3
  plan-page.test.sh green promised=208s actual=225s ratio=1.08
  canonical-sdlc-governing-skill.test.sh green promised=42s actual=59s ratio=1.40
  units.test.sh green promised=149s actual=185s ratio=1.24
T28 queue ready=2026-12-02T07:13:49Z landed=2026-12-02T07:19:06Z minutes=5.3 runs=2 line=0.0 build=0.1 suites=4.8 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=4
  session-poker-4.test.sh green promised=173s actual=283s ratio=1.64
  exits.test.sh green promised=21s actual=21s ratio=1.00
T12 queue ready=2026-12-02T07:22:46Z landed=2026-12-02T07:24:02Z minutes=1.3 runs=2 line=0.0 build=0.0 suites=0.8 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=5
  doctor-patrol.test.sh green promised=25s actual=45s ratio=1.80
  hooks-closed.test.sh green promised=9s actual=12s ratio=1.33
T25 queue ready=2026-12-02T07:27:21Z landed=2026-12-02T07:38:38Z minutes=11.3 runs=3 line=0.0 build=0.1 suites=10.8 rework=0.0 publish=0.5 nodrain=0.0 gate=0.1 width=4
  session-poker-5.test.sh green promised=297s actual=442s ratio=1.49
  session-poker-4.test.sh green promised=144s actual=284s ratio=1.97
  canonical-sdlc-evidence-gate-2.test.sh red promised=231s actual=215s ratio=0.93
T31 queue ready=2026-12-02T07:56:44Z landed=2026-12-02T08:04:45Z minutes=8.0 runs=4 line=0.0 build=0.0 suites=7.5 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=5
  landing-line-1.test.sh green promised=133s actual=222s ratio=1.67
  release-approval-2.test.sh green promised=225s actual=412s ratio=1.83
  session-poker-5.test.sh green promised=392s actual=447s ratio=1.14
  door-landing.test.sh green promised=305s actual=447s ratio=1.47
T10 queue ready=2026-12-02T08:05:34Z landed=2026-12-02T08:10:02Z minutes=4.5 runs=3 line=0.0 build=0.1 suites=4.0 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=5
  notify.test.sh green promised=271s actual=239s ratio=0.88
  doctor-restart.test.sh green promised=100s actual=135s ratio=1.35
  doctor-patrol.test.sh green promised=25s actual=42s ratio=1.68
T51 queue ready=2026-12-02T08:18:49Z landed=2026-12-02T08:28:56Z minutes=10.1 runs=2 line=0.0 build=0.0 suites=9.6 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=6
  session-poker-5.test.sh green promised=259s actual=441s ratio=1.70
  units.test.sh red promised=146s actual=132s ratio=0.90
T58 queue ready=2026-12-02T08:37:54Z landed=2026-12-02T08:40:46Z minutes=2.9 runs=1 line=0.0 build=0.0 suites=2.4 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=4
  units.test.sh green promised=142s actual=141s ratio=0.99
T59 queue ready=2026-12-02T08:42:21Z landed=2026-12-02T08:46:08Z minutes=3.8 runs=1 line=0.0 build=0.0 suites=3.4 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=5
  canonical-sdlc-evidence-gate-2.test.sh green promised=184s actual=199s ratio=1.08
T11 queue ready=2026-12-02T09:25:50Z landed=2026-12-02T09:38:19Z minutes=12.5 runs=2 line=0.0 build=0.0 suites=12.0 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=7
  watch.test.sh green promised=493s actual=720s ratio=1.46
  doctor-patrol.test.sh green promised=25s actual=30s ratio=1.20
T17 queue ready=2026-12-02T09:53:52Z landed=2026-12-02T10:06:48Z minutes=12.9 runs=2 line=0.0 build=0.0 suites=12.5 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=7
  watch.test.sh green promised=632s actual=746s ratio=1.18
  session-poker-5.test.sh green promised=251s actual=438s ratio=1.75
T13 queue ready=2026-12-02T09:59:21Z landed=2026-12-02T10:38:40Z minutes=39.3 runs=2 line=7.5 build=0.0 suites=13.0 rework=18.3 publish=0.4 nodrain=0.0 gate=0.0 width=8
  watch.test.sh green promised=494s actual=780s ratio=1.58
  notify.test.sh green promised=120s actual=230s ratio=1.92
T39 queue ready=2026-12-02T11:26:20Z landed=2026-12-02T11:30:15Z minutes=3.9 runs=2 line=0.0 build=0.1 suites=3.4 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=7
  canonical-sdlc-governing-skill.test.sh green promised=30s actual=46s ratio=1.53
  plan-page.test.sh green promised=113s actual=202s ratio=1.79
T60 queue ready=2026-12-02T12:25:59Z landed=2026-12-02T12:39:44Z minutes=13.8 runs=4 line=0.0 build=0.0 suites=13.2 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=8
  landing-line-2.test.sh green promised=99s actual=162s ratio=1.64
  pr-route-2.test.sh green promised=556s actual=561s ratio=1.01
  session-poker-5.test.sh green promised=249s actual=438s ratio=1.76
  watch.test.sh green promised=669s actual=793s ratio=1.19
T64 queue ready=2026-12-02T14:27:30Z landed=2026-12-02T14:31:15Z minutes=3.8 runs=1 line=0.0 build=0.0 suites=3.2 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=4
  plan-page.test.sh green promised=202s actual=193s ratio=0.96
T61 queue ready=2026-12-02T15:01:53Z landed=2026-12-02T15:15:57Z minutes=14.1 runs=6 line=0.0 build=0.0 suites=13.6 rework=0.0 publish=0.5 nodrain=0.0 gate=0.1 width=7
  watch.test.sh green promised=857s actual=811s ratio=0.95
  pr-route-2.test.sh green promised=561s actual=572s ratio=1.02
  stop.test.sh green promised=147s actual=138s ratio=0.94
  doctor-patrol.test.sh green promised=23s actual=41s ratio=1.78
  patrol-revive.test.sh green promised=14s actual=28s ratio=2.00
  session-sweep.test.sh green promised=16s actual=27s ratio=1.69
T65 queue ready=2026-12-02T16:06:41Z landed=2026-12-02T16:11:34Z minutes=4.9 runs=5 line=0.0 build=0.0 suites=4.4 rework=0.0 publish=0.5 nodrain=0.0 gate=0.1 width=7
  stop.test.sh green promised=177s actual=204s ratio=1.15
  hook-timeout.test.sh green promised=183s actual=258s ratio=1.41
  proof-at-head.test.sh green promised=183s actual=189s ratio=1.03
  doctor-patrol.test.sh green promised=41s actual=44s ratio=1.07
  patrol-duties-gate.test.sh green promised=51s actual=123s ratio=2.41
T63 queue ready=2026-12-02T16:40:30Z landed=2026-12-02T17:53:48Z minutes=73.3 runs=8 line=0.5 build=0.1 suites=28.7 rework=43.6 publish=0.5 nodrain=0.0 gate=0.1 width=8
  watch.test.sh green promised=428s actual=850s ratio=1.99
  pr-route-2.test.sh green promised=298s actual=578s ratio=1.94
  session-poker-5.test.sh green promised=359s actual=456s ratio=1.27
  landing-line-2.test.sh green promised=125s actual=168s ratio=1.34
  watch.test.sh green promised=647s actual=869s ratio=1.34
  pr-route-2.test.sh green promised=394s actual=578s ratio=1.47
  session-poker-5.test.sh green promised=345s actual=459s ratio=1.33
  landing-line-2.test.sh green promised=122s actual=175s ratio=1.43
T68 queue ready=2026-12-02T19:33:32Z landed=2026-12-02T19:48:40Z minutes=15.1 runs=6 line=0.0 build=0.0 suites=14.6 rework=0.0 publish=0.5 nodrain=0.0 gate=0.1 width=7
  watch.test.sh green promised=537s actual=874s ratio=1.63
  pr-route-2.test.sh green promised=438s actual=576s ratio=1.32
  stop.test.sh green promised=138s actual=198s ratio=1.43
  doctor-patrol.test.sh green promised=23s actual=42s ratio=1.83
  patrol-revive.test.sh green promised=16s actual=25s ratio=1.56
  session-sweep.test.sh green promised=20s actual=28s ratio=1.40
T71 queue ready=2026-12-02T20:37:28Z landed=2026-12-02T20:42:26Z minutes=5.0 runs=2 line=0.0 build=0.0 suites=4.5 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=6
  landing-line-2.test.sh green promised=173s actual=170s ratio=0.98
  session-poker-4.test.sh green promised=288s actual=265s ratio=0.92
T70 queue ready=2026-12-02T20:39:03Z landed=2026-12-02T20:50:57Z minutes=11.9 runs=2 line=3.5 build=0.0 suites=8.0 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=7
  plan-page.test.sh green promised=135s actual=189s ratio=1.40
  session-poker-5.test.sh green promised=459s actual=477s ratio=1.04
T69 queue ready=2026-12-02T23:58:28Z landed=2026-12-03T02:15:44Z minutes=137.3 runs=7 line=0.1 build=0.1 suites=16.8 rework=119.8 publish=0.5 nodrain=0.0 gate=0.1 width=8
  watch.test.sh green promised=680s actual=1007s ratio=1.48
  pr-route-2.test.sh green promised=328s actual=655s ratio=2.00
  session-poker-2.test.sh green promised=129s actual=302s ratio=2.34
  session-poker-4.test.sh green promised=153s actual=379s ratio=2.48
  session-poker-5.test.sh green promised=239s actual=536s ratio=2.24
  notify.test.sh green promised=143s actual=341s ratio=2.38
  stop.test.sh green promised=94s actual=263s ratio=2.80
T74 queue ready=2026-12-03T04:19:11Z landed=2026-12-03T04:38:59Z minutes=19.8 runs=2 line=0.0 build=0.1 suites=18.6 rework=0.0 publish=1.1 nodrain=0.0 gate=0.1 width=8
  doctor-restart.test.sh green promised=276s actual=523s ratio=1.89
  pr-route.test.sh green promised=891s actual=1108s ratio=1.24
T75 queue ready=2026-12-03T07:43:45Z landed=2026-12-03T08:06:34Z minutes=22.8 runs=5 line=0.3 build=0.2 suites=19.0 rework=2.1 publish=1.2 nodrain=0.1 gate=0.1 width=8
  pr-route.test.sh green promised=1160s actual=1131s ratio=0.97
  exits.test.sh green promised=19s actual=35s ratio=1.84
  engage.test.sh green promised=25s actual=76s ratio=3.04
  session-poker-4.test.sh green promised=372s actual=753s ratio=2.02
  stop.test.sh green promised=515s actual=449s ratio=0.87
T77 queue ready=2026-12-03T09:55:08Z landed=2026-12-03T10:12:55Z minutes=17.8 runs=1 line=0.1 build=0.2 suites=15.5 rework=0.0 publish=2.0 nodrain=0.0 gate=0.1 width=7
  worktree.test.sh green promised=1163s actual=922s ratio=0.79
```

## 2.5.0 — 2026-12-01

This release makes the plan schedule its whole runs, so the tool starts none on its own. A run changed outside the tool is
repaired and reported, not held for the person. A wall that cannot judge refuses, and a standing instruction is carried
to every agent and disposed of at the close. It cuts the comments by 73%. It does not keep its own size rules. The
executable code ends 19,645 characters larger than 2.4.0, inside the 20,000 of room the person named. The comments miss
their target of a third of the code. The whole run misses its 15 minutes. The tests meet their target only because the
person ordered 70 suites deleted at the end of the run. Of the 95 criteria, 59 are confirmed and 36 are waived by the
person; none is refuted, and an independent evidence review passed at `20765455`. Two of the 59, AC-13.3 and AC-29.3,
were refuted first and fixed in this release. The
person ruled on the five refuted ones on 2026-12-01 (D61): AC-13.2, AC-15.1 and AC-29.1 are waived, and AC-13.3 and
AC-29.3 are fixed.

**The numbers.** Before is `v2.4.0` (`87203ebb`). After is this release's last landing, counted by
`bash tests/lib/release-check.sh --count HEAD`, which printed `2626912 2608145 1921298 686847`. The whole run and the drill
are T96's readings at the settled head, `50c55515`.

| what | before | after | target | delta |
|---|---|---|---|---|
| tests | 5,589,266 | 2,626,912 | at most 4,471,698 | −2,962,354 (−53%), met |
| executable code | 1,901,653 | 1,921,298 | no larger than before, unless the person names room (20,000 named) | +19,645, the rule missed, 355 left in the room |
| comments | 2,570,045 | 686,847 (0.357 of executable) | a third of executable, 640,432 | −1,883,198 (−73%), missed by 46,415 |
| the whole run | 2,605 s, 145 suites | 1,155 s, 76 suites | 900 s | −1,450 s, missed by 255 s; not like for like |
| suites over the landing's 600 s bar | two | none (highest 426 s) | none | met |
| ready to landed, the ten-row drill | 9.6 min (one row under load) | 0.4 min median | 15 min | met; no two rows were in the line at once |

The tests met their target because suites were deleted, not because tests were cut. The rows that pruned tests, the last
of them deleting eighteen suites on the person's ruling D59, left them at 4,492,000. That was 20,302 over. The person then
ordered the bad and neutral suites deleted, 56 more, graded by the share of their bytes an earlier assessment judged
worthless (20% or more), with no new read of each (`7e409303`). What that leaves with no test is under Known limits.

The whole run is not like for like. The 73 suites that ran in both runs took 14,287 seconds of the baseline's work; the
76 at the head took 17,005. The wall fell because suites were deleted, not because the kept ones got cheaper.

**The release ends larger than it began, and that misses its rule.** The rule is that a release ends with no more
executable code than it began. This one ends 19,645 characters over 2.4.0's 1,901,653. That is inside the 20,000 of room
the person named on D56 ("Size room: 20000."), with 355 left. The reason is that the planned removals delivered about a
third of their budget. At the head where it was measured, the landed requirements had budgeted a net 19,089 characters
removed and delivered 6,606; the hold's family alone delivered 9,563 against 19,069
(`record/wave-55-cheap-proof-your-calls/research-size-room.md`). The room is a loan against the removal described under
the upgrade notes, which the next release makes first.

**The comment ceiling rose once and ends below where the cut left it.** `tests/lib/size.ceiling` stated the comments
at 689,422 after the cut. Landings after it grew the comments to 689,630 at the settled head. None was refused, because v2.4.0's copy of the check
judged each landing and that copy holds no stated comment ceiling. This release's last landing restates both lines at its
own counts: tests 2,626,912 and comments 686,847. Each is under 2.4.0's count, which the check requires. The comment line
is 2,575 below the 689,422 stated after the cut.

**2.4.0's speed-up, with its caveat.** 2.4.0's entry stated no speed-up, because 2.3.0 had been timed only on its own
release run's record. These are the times its pull request carried, each the median of three runs on the same 18-core
machine. 2.3.0 was timed on its own release run's record (5,855 log lines). 2.4.0 was timed on a generated run of 100 rows
and 5,850 log lines. **They are the same size of run, not the same record**, so read each change as indicative.

| command | 2.3.0, its own record | 2.4.0, the generated run | change |
|---|---|---|---|
| `resume` | 15.58 s | 7.20 s | −8.38 s (−54%) |
| the release card | 14.09 s | 8.27 s | −5.82 s (−41%) |
| the watcher's cold pass | 10.86 s | 6.36 s | −4.50 s (−41%) |
| `tick` | 9.95 s | 5.66 s | −4.29 s (−43%) |
| `sitrep` | 5.53 s | 3.49 s | −2.04 s (−37%) |
| `ready`, before its suites | 7.81 s | 2.18 s | −5.63 s (−72%) |
| the watcher's pass with its look kept | 0.78 s | 0.63 s | −0.15 s (−19%) |
| the close's check | 8.42 s | 10.29 s | +1.87 s (+22%) |

The close's check is the one command that read slower, and it was measured again on one run. With each version's code
swapped in place on one generated run, 2.3.0's close took 10.83 and 10.86 s (two batches of three) and 2.4.0's took 8.76
and 8.47 s. 2.4.0's close also started 1,047 programs against 2,239. The 8.42 s was 2.3.0 on a record where the pull
request was not yet recorded, so its merge check stopped early. The 10.29 s was 2.4.0 on the generated run at a load of 6
to 7.5. So the slowing came from the input and the machine, not the code (`record/wave-55-cheap-proof-your-calls/T96.md`).

**The eight commands at `v2.4.0` and at this release.** These are timed by each version's own `tests/lib/speed.sh` on a
generated run of 100 rows and 5,850 lines built by that version's generator. Each is the median of three runs, each quiet,
`rc=0` and clean, on 18 cores. The load was 2.2 to 5.3 and a program start cost 2.86 to 5.65 ms. Each pair is from one
pass, alternating the two versions; the machine grew quieter through the hour, so only a pair is comparable.

| command | `v2.4.0` | 2.5.0 (`50c55515`) | change |
|---|---|---|---|
| `resume` | 6.38 s | 6.83 s | +0.45 s |
| the release card | 7.56 s | 7.72 s | +0.16 s |
| the watcher's cold pass | 5.83 s | 6.87 s | +1.04 s |
| `tick` | 5.10 s | 5.52 s | +0.42 s |
| the close's check | 8.47 s | 9.37 s | +0.90 s |
| `sitrep` | 3.28 s | 3.80 s | +0.52 s |
| `ready`, before its suites | 2.21 s | 2.40 s | +0.19 s |
| the watcher's pass with its look kept | 0.67 s | 0.68 s | +0.01 s |

This release is slower than 2.4.0 on seven of the eight and level on the kept pass. No time target was set for this
release, and none was chased. In the close's check, 2.5.0 starts 28 fewer programs than 2.4.0 and spends more time in the
shell's own work. The time moved to reading the log against its copy, judging the plan's shape from disk, and the two lines
the check now prints for owed criteria and standing instructions. `ready`'s second run of each batch is void on both
versions. 2.5.0's timing tool leaves it out of the median, so the `v2.4.0` figure above is the middle of its two valid
runs.

**What you do when you upgrade.**
- **Update the plugin and restart Claude Code with no agent out.** The commit wall is registered at 14 seconds, up from
  10, and a session reads its hooks when it starts.
- **If this machine was installed before bionic was a plugin and has not run setup since, run setup once on 2.5.0 before
  you upgrade past it.** The release after this one starts by removing the code that migrates and cleans up such an
  install: the retired alias block in the shell rc, legacy hook entries, the legacy skill copy, legacy hook files,
  legacy agent copies, the retired permission block and legacy worktree links. It is about 22,000 characters of
  executable code (`ideas/retire-pre-plugin-install.md`). A machine that has run setup since the plugin arrived is
  already migrated and needs nothing.
- **A changed run is no longer held.** `accept` and `abandon` are gone and answer `unknown verb`. To end an open run
  early, use `session-poker.sh end '<their words>'`, on words the person typed. To declare an act taken by hand, use
  `session-poker.sh bypass '<what was done>' --why '<reason>'`. A log altered or cut short is mended from the tool's
  copy where the readers start. The lines it lacked are moved to `run.log.hand`, and one `hand what=log-mend` line says
  so.
- **A run begun under 2.4.0 continues.** At its next write the tool makes its copy from the log as found, with one hand
  line that says so. 2.4.0's seal record is no longer read. A line written by 2.5.0 carries no `seal=` field, so a script
  that splits a log line on `|` sees one field fewer than under 2.4.0.
- **The tick starts no whole run.** It prints `DUE <row>` once for a planned run, and the orchestrator starts it with
  `session-poker.sh regression-run --detach --for <row>`. `--point` is gone. An unplanned run takes
  `--unplanned '<reason>'` and counts against the plan's `unplanned-runs:` budget, 1 when the header does not name it.
- **A standing instruction has a verb.** `session-poker.sh instruct '<words>'` records it, and every agent dispatched
  after it receives it. The close refuses to deliver until each instruction is disposed of with
  `instruct dispose I<n> …`.
- The plan format stays at `canonical_sdlc_version: 15`. It is a minor release.

### What shipped

**The plan schedules the proof** (`adr-093`).
- A plan's whole runs are rows of its Tasks table, and the plan card lists them with the unplanned budget. A review waits
  on each planned whole run before it.
- The tick and the watcher start no whole run. A due run is said once, and the orchestrator starts it with the verb.
- One function answers what proves a head: the whole runs, each landing since with its suites, and the state. The advance
  to Step 7, the release card, the close, the suite door and a decision put to the person all read it. A decision shows
  what ran at the head.
- A red found by a whole run is bisected over the landings since the last green whole run, and the row it names is born
  with that cause.
- The release approval writes the settlement with the runs it rests on. At a settled head the suite door refuses a run
  nothing owes.
- A run's whole-run verb keeps each suite's seconds in the run's record when this release starts it.

**The tool repairs and does not hold** (`adr-094`).
- The hold, its ask, the verbs `accept` and `abandon`, and the seal's keyed tag and record are gone.
- The tool keeps its own copy of the log and mends the log from it. A line the tool did not write is never read as a
  fact.
- A plan's shape is judged from disk at every gate. The approved plan's text is kept, and the release card lists each
  row added, changed or dropped since, beside each act taken by hand.
- `bypass` declares a hand act, and `end` ends a run on the person's typed words.

**A gate that cannot judge refuses** (`adr-095`).
- The commit wall, the write wall and the turn-end check each refuse on a deadline of their own, set from one table of
  limits, margin and start cost that the doctor also reads. A turn end refused for time is admitted the next time, with a
  line that says it was not judged.
- In a session that invoked the tool, a wall given input it cannot read, or with no `jq`, refuses and names what was
  missing. A session that never invoked the tool is never refused for it, and each hook tests for that before it loads
  the tool's libraries.
- The close refuses to deliver while a criterion owed at Step 9 is pending, and names it.

**Each text has one job** (`adr-096`).
- The comments of the code and the tests were cut to state only a contract or a reason true now. Each file's stripped text
  was the same before and after, by one stripper that reads a heredoc as data.
- The tests and the comments have ceilings stated in `tests/lib/size.ceiling`. The release check refuses a stated number
  above the last release's count. A code file over a third of comments may not land with a larger share.
- The plan card prints what its rows expect to add and remove against the room. The plan's header states the fix rows it
  expects, and a row past them needs its cause.
- Fixture worlds are built once a run and copied. The order suites start in was rewritten from the timed baseline. Two
  suites over the landing's bar were split.
- The timing tool leaves a void run out of its median.

**Instructions are routed, and every act of the person's is checked** (`adr-097`).
- `instruct` records a standing instruction, the recorder pushes it to every agent dispatched after it, `resume` prints
  it, and the close holds until it is disposed of.
- One check of typed words replaces nine copies. Orders and their lifting go through it, with one rule for when the words
  must have been typed.

**Smaller fixes.** A plan with a record folder and no log reads as unlogged, and an archived plan finds its log through
the archive. The configuration card and the watcher's line print the one text for sends that cannot go. The engage hook
reads a handoff path as `resume` does. A deferral carried once already draws no card without the person's word. A row
born on the orchestrator's judgment says why. The hand-holds window opens at the plan's approval. The two quotes in
tracked files are trimmed to their substance.

### The reviews

Rendered from the plan's review and waiver lines, in the order they were registered.

- adversarial review, whole: flag at 50c55515 by T100, 2026-12-01T09:02:50Z (`critic-adversarial.md`)
- structure review, whole: flag at 50c55515 by T100, 2026-12-01T09:02:54Z (`critic-structure.md`)
- evidence review, whole: fail at 50c55515 by T99, 2026-12-01T09:14:51Z (`auditor-evidence.md`)
- adversarial review, piece: flag at e7625076 by T100-r2, 2026-12-01T13:29:13Z (`critic-adversarial-r2.md`)
- structure review, piece: flag at e7625076 by T100-r2, 2026-12-01T13:29:19Z (`critic-structure-r2.md`)
- evidence review, piece: pass at 20765455 by T99-r2, 2026-12-01T13:51:07Z (`auditor-evidence-r2.md`)

### Known limits

Stated first because they are what this release leaves on purpose, or could not reach.
- The entry for this release states that the tests met their target of 4,471,698 characters; the earlier ruling that recorded a miss was written before the person ordered the bad and neutral suites deleted.
- **What is no longer tested because its suite was deleted.** On the person's orders 70 suites were deleted in this
  release, and 76 remain, against 2.4.0's 145. Nothing at the head tests:
  - the push wall and the database wall (protect-main, protect-database);
  - the commit gate suite (bash-walls) and the main dispatch suite (dispatch-preflight);
  - the release check (release-check) and the check that rendered pages match their sources (render);
  - first install and removal (setup, fresh-home, rc-item-1, rc-item-2, principles-item);
  - the interpreter the suites run under (interpreter-pin, runner-roster);
  - the card and the situation report (card, sitrep, sitrep-card);
  - the landing line's second suite and the batch (landing-line-2, line-batch);
  - four close-out suites (close-out-2, close-out-4, close-out-5, close-out-6);
  - the program-start counts and their ceilings (speed-counts, speed-ceiling).

  Earlier in the run, the checks that the deletions of D59 moved into neighbouring suites were moved on the premise that
  nothing real was lost. They were deleted with the suites that received them. Seven requirements now rest on the
  person's waiver alone, with no proof at the head: REQ-12, REQ-14, REQ-17, REQ-18, REQ-21, REQ-30 and REQ-32.
- **Five criteria were refuted, and the person ruled on them on 2026-12-01 (D61).** AC-15.1: the whole run takes
  1,155 s against 900. AC-29.1: comments are 0.357 of the executable code against a third. AC-13.2: the census
  held the keys of the deleted suites, and no plant stands for them. These three are waived by the person; the first
  two are tune targets and land with their numbers. AC-13.3: one fixture builder in close-out-1 was called outside the
  world cache. AC-29.3: the comment lint over the whole tree printed 52 lines, 25 of them outside the exam. These two
  are fixed in this release: the builder takes the world's copy, and the lint over the whole tree prints no line.
- **The executable code ends 19,645 characters over 2.4.0.** That misses the rule that a release ends no larger. It is
  inside the room the person named, and the next release's first row is the removal that repays it.
- **The comments miss their target by 46,415 characters**, and their stated ceiling ends 2,575 below where the cut
  left it. Comments that survived the cut still tell history. Commit-and-date bounds (`env.sh`, `remove.sh`,
  `detect.sh`), a datum (`resources.sh`) and a review cite (`git-argv.sh`) survive, and `agents-src/render.sh` still cites a
  deleted suite, `tests/plugin-payload.test.sh`, in one comment.
- **Nothing checks a generated page against its sources now,** so a template edited without a render lands green, and an install then fails the doctor's manifest compare.
- **17 census rows of sections culled as duplicates now read keep:** the suites that caught their defects were
  deleted. The ten-row drill takes a file's suites from the census and does not check that they exist. No check holds the census to the tests directory since the suite that did was deleted.
- **`remove.sh` keeps five copies of library values** (the rc block markers, the alias block markers, the earlier rc
  bodies, the lone-block rule and the link target) so that it runs standalone. They agree today. The tests that held
  them equal were deleted.
- **The whole run is 1,155 s, not 900, and it is not like for like with the baseline.** The suites that ran in both
  runs are not cheaper. The regression at the settled head kept no per-suite seconds, because it was started through the
  installed 2.4.0. That a run started by this release's verb keeps them is shown by that verb's suite, not by a whole
  run.
- **This run was driven to its end by the installed 2.4.0.** The switch to a pinned copy of the scheduler's fix (D53)
  was prepared and not made. The new scheduler, the copy of the log and the mend were proved by their suites and a walk
  of nested sessions, not by the run that built them.
- **A wall's deadline is checked only between commands.** One command that outlasts the platform's limit is still cut
  off by the platform, and the call it was judging runs unjudged. A 200 KB commit command at a load of 15 to 18 took
  19.5 s against the commit wall's 14.
- **A plan's header is judged only by the write hook.** A header put out of shape from the shell is not refused at a
  gate, because twelve of the sixteen suites that drive the commit gate hand-make a header that lacks a flag the write
  hook requires.
- **The release card's list of rows changed or dropped since the approval is shown by no test at the head.** The walk
  showed a row added.
- **No suite walks a real release merge now.** The rows that walked three earlier release merges were cut, because each
  of those merges changed the deleted release-check suite and no longer reads as a release commit; a built release
  commit is still walked.
- **The ten-row drill never had two rows in the line at once,** so its 0.4-minute median holds no wait in the queue or
  at the gate.
- **2.5.0 is slower than 2.4.0 on seven of the eight timed commands,** by 0.01 to 1.04 seconds, and the six time
  targets 2.4.0 missed are still missed.
- **The 2.4.0 limits not named here were not read again against this release's code** and stand as 2.4.0 wrote them,
  except the hold's: the merges that walked past it and the held landing that ran the release check every second went
  with the hold.
- Deferred and not in this release: the remaining speed targets, the watcher's issues (58 and 59), Code Mode and the
  task list at epic scale (60 and 62), and a true lock on the run's
  record written by a process the agent's shell cannot reach.

### The landing numbers

`landing-report --rows` at 7dd8c6a615e2b68c82b4e10ed98d83f6ff9d2fc8 on 2026-12-01T15:12:56Z:

```
landings: queue=131 hand=3 git=0 · ready-to-landed median=8.5m p75=29.8m max=205.6m · runs: green=265 red=10 none=0 discarded=2 red-then-green=0 run=929 absent=1 · waited median=175s · killed=10
T4 queue ready=2026-11-29T21:42:40Z landed=2026-11-29T21:45:21Z minutes=2.7 runs=1 line=0.0 build=0.0 suites=0.3 rework=0.0 publish=2.4 nodrain=0.0 gate=0.0 width=7
  runner-width.test.sh green promised=12s actual=15s ratio=1.25
T106 queue ready=2026-11-29T22:45:10Z landed=2026-11-29T22:50:58Z minutes=5.8 runs=1 line=0.0 build=0.0 suites=5.3 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=5
  rc-item-2.test.sh green promised=605s actual=316s ratio=0.52
T107 queue ready=2026-11-29T22:47:39Z landed=2026-11-29T22:55:59Z minutes=8.3 runs=1 line=3.4 build=0.1 suites=4.5 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=5
  session-poker-5.test.sh green promised=278s actual=266s ratio=0.96
T105 queue ready=2026-11-29T22:57:22Z landed=2026-11-29T23:07:08Z minutes=9.8 runs=2 line=0.5 build=0.1 suites=5.2 rework=3.5 publish=0.5 nodrain=0.0 gate=0.0 width=7
  close-out-6.test.sh green promised=86s actual=157s ratio=1.83
  close-out-6.test.sh green promised=120s actual=151s ratio=1.26
T2 queue ready=2026-11-29T22:49:04Z landed=2026-11-29T23:15:47Z minutes=26.7 runs=6 line=3.3 build=0.1 suites=8.1 rework=14.8 publish=0.5 nodrain=0.0 gate=0.1 width=7
  session-poker-4.test.sh green promised=267s actual=328s ratio=1.23
  watch.test.sh green promised=365s actual=483s ratio=1.32
  canonical-sdlc-evidence-gate-2.test.sh green promised=206s actual=119s ratio=0.58
  exits.test.sh green promised=31s actual=21s ratio=0.68
  booked.test.sh green promised=28s actual=37s ratio=1.32
  gate.test.sh green promised=106s actual=71s ratio=0.67
T109 queue ready=2026-11-30T00:04:24Z landed=2026-11-30T00:06:03Z minutes=1.6 runs=1 line=0.0 build=0.0 suites=1.1 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=4
  shell-lint.test.sh green promised=73s actual=63s ratio=0.86
T3 queue ready=2026-11-30T00:25:09Z landed=2026-11-30T00:36:54Z minutes=11.8 runs=2 line=0.5 build=0.1 suites=2.9 rework=7.8 publish=0.5 nodrain=0.0 gate=0.0 width=7
  shell-lint.test.sh green promised=90s actual=85s ratio=0.94
  shell-lint.test.sh green promised=88s actual=85s ratio=0.97
T13 queue ready=2026-11-30T01:22:20Z landed=2026-11-30T01:37:25Z minutes=15.1 runs=1 line=0.8 build=0.1 suites=6.0 rework=0.0 publish=8.2 nodrain=0.0 gate=2.5 width=1
  shell-lint.test.sh green promised=161s actual=213s ratio=1.32
T9 queue ready=2026-11-30T01:23:06Z landed=2026-11-30T01:40:35Z minutes=17.5 runs=0 line=14.4 build=0.6 suites=1.7 rework=0.0 publish=0.8 nodrain=0.0 gate=0.0 width=-
T11 queue ready=2026-11-30T01:25:33Z landed=2026-11-30T01:40:37Z minutes=15.1 runs=0 line=12.0 build=0.5 suites=1.7 rework=0.0 publish=0.9 nodrain=0.0 gate=0.0 width=-
T10 queue ready=2026-11-30T01:27:25Z landed=2026-11-30T01:40:40Z minutes=13.2 runs=0 line=10.2 build=0.5 suites=1.7 rework=0.0 publish=0.9 nodrain=0.0 gate=0.0 width=-
T14 queue ready=2026-11-30T01:28:19Z landed=2026-11-30T01:40:42Z minutes=12.4 runs=0 line=9.3 build=0.5 suites=1.7 rework=0.0 publish=1.0 nodrain=0.0 gate=0.0 width=-
T5 queue ready=2026-11-30T01:28:51Z landed=2026-11-30T01:40:43Z minutes=11.9 runs=0 line=8.8 build=0.4 suites=1.7 rework=0.0 publish=1.0 nodrain=0.0 gate=0.0 width=-
T16 queue ready=2026-11-30T01:29:44Z landed=2026-11-30T01:40:44Z minutes=11.0 runs=0 line=7.9 build=0.4 suites=1.7 rework=0.0 publish=1.0 nodrain=0.0 gate=0.0 width=-
T15 queue ready=2026-11-30T01:29:47Z landed=2026-11-30T01:40:46Z minutes=11.0 runs=0 line=7.9 build=0.3 suites=1.7 rework=0.0 publish=1.0 nodrain=0.0 gate=0.0 width=-
T17 queue ready=2026-11-30T01:31:28Z landed=2026-11-30T01:40:47Z minutes=9.3 runs=0 line=6.3 build=0.3 suites=1.7 rework=0.0 publish=1.1 nodrain=0.0 gate=0.0 width=-
T20 queue ready=2026-11-30T01:32:20Z landed=2026-11-30T01:40:48Z minutes=8.5 runs=0 line=5.5 build=0.3 suites=1.7 rework=0.0 publish=1.1 nodrain=0.0 gate=0.0 width=-
T18 queue ready=2026-11-30T01:33:49Z landed=2026-11-30T01:40:49Z minutes=7.0 runs=0 line=4.0 build=0.2 suites=1.7 rework=0.0 publish=1.1 nodrain=0.0 gate=0.0 width=-
T22 queue ready=2026-11-30T01:35:14Z landed=2026-11-30T01:40:50Z minutes=5.6 runs=0 line=2.6 build=0.2 suites=1.7 rework=0.0 publish=1.1 nodrain=0.0 gate=0.0 width=-
T23 queue ready=2026-11-30T01:35:21Z landed=2026-11-30T01:40:51Z minutes=5.5 runs=0 line=2.5 build=0.1 suites=1.7 rework=0.0 publish=1.1 nodrain=0.0 gate=0.0 width=-
T12 queue ready=2026-11-30T01:35:44Z landed=2026-11-30T01:40:52Z minutes=5.1 runs=0 line=2.2 build=0.1 suites=1.7 rework=0.0 publish=1.1 nodrain=0.0 gate=0.0 width=-
T8 queue ready=2026-11-30T01:35:59Z landed=2026-11-30T01:40:53Z minutes=4.9 runs=0 line=2.0 build=0.1 suites=1.7 rework=0.0 publish=1.1 nodrain=0.0 gate=0.0 width=-
T19 queue ready=2026-11-30T01:36:13Z landed=2026-11-30T01:40:55Z minutes=4.7 runs=2 line=1.8 build=0.0 suites=1.7 rework=0.0 publish=1.2 nodrain=0.0 gate=0.0 width=4
  shell-lint.test.sh green promised=95s actual=101s ratio=1.06
  cmd-class.test.sh green promised=10s actual=10s ratio=1.00
T24 queue ready=2026-11-30T01:38:50Z landed=2026-11-30T01:44:05Z minutes=5.2 runs=2 line=2.6 build=0.1 suites=1.8 rework=0.0 publish=0.7 nodrain=0.0 gate=0.0 width=3
  shell-lint.test.sh green promised=109s actual=108s ratio=0.99
  preflight-probe.test.sh green promised=20s actual=22s ratio=1.10
T21 queue ready=2026-11-30T01:45:23Z landed=2026-11-30T01:47:57Z minutes=2.6 runs=2 line=0.0 build=0.0 suites=1.8 rework=0.0 publish=0.7 nodrain=0.0 gate=0.0 width=7
  shell-lint.test.sh green promised=54s actual=105s ratio=1.94
  render.test.sh green promised=29s actual=49s ratio=1.69
T108 queue ready=2026-11-30T01:45:42Z landed=2026-11-30T02:02:50Z minutes=17.1 runs=6 line=2.3 build=0.0 suites=14.3 rework=0.0 publish=0.5 nodrain=0.0 gate=0.1 width=6
  units.test.sh green promised=180s actual=402s ratio=2.23
  speed-ceiling.test.sh green promised=176s actual=357s ratio=2.03
  speed-counts.test.sh green promised=492s actual=830s ratio=1.69
  notify.test.sh green promised=165s actual=370s ratio=2.24
  session-poker-4.test.sh green promised=340s actual=662s ratio=1.95
  watch.test.sh green promised=507s actual=855s ratio=1.69
T25 queue ready=2026-11-30T02:00:34Z landed=2026-11-30T02:05:03Z minutes=4.5 runs=0 line=2.3 build=0.1 suites=1.6 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=-
T28 queue ready=2026-11-30T02:02:34Z landed=2026-11-30T02:05:04Z minutes=2.5 runs=1 line=0.4 build=0.0 suites=1.6 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=5
  shell-lint.test.sh green promised=82s actual=91s ratio=1.11
T26 queue ready=2026-11-30T01:59:30Z landed=2026-11-30T02:07:57Z minutes=8.4 runs=1 line=3.4 build=0.0 suites=1.5 rework=3.0 publish=0.5 nodrain=0.0 gate=0.0 width=6
  shell-lint.test.sh green promised=74s actual=89s ratio=1.20
T27 queue ready=2026-11-30T02:07:41Z landed=2026-11-30T02:10:00Z minutes=2.3 runs=1 line=0.3 build=0.0 suites=1.5 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=5
  shell-lint.test.sh green promised=91s actual=89s ratio=0.98
T29 queue ready=2026-11-30T02:19:50Z landed=2026-11-30T02:21:46Z minutes=1.9 runs=2 line=0.0 build=0.0 suites=1.4 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=4
  shell-lint.test.sh green promised=89s actual=86s ratio=0.97
  loader.test.sh green promised=5s actual=4s ratio=0.80
T6 queue ready=2026-11-30T02:21:36Z landed=2026-11-30T02:23:55Z minutes=2.3 runs=1 line=0.2 build=0.0 suites=1.6 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=5
  shell-lint.test.sh green promised=83s actual=96s ratio=1.16
T30 queue ready=2026-11-30T02:22:03Z landed=2026-11-30T02:25:52Z minutes=3.8 runs=0 line=1.9 build=0.1 suites=1.4 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=-
T7 queue ready=2026-11-30T02:22:31Z landed=2026-11-30T02:25:53Z minutes=3.4 runs=1 line=1.5 build=0.0 suites=1.4 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=2
  shell-lint.test.sh green promised=96s actual=84s ratio=0.88
T31 queue ready=2026-11-30T02:27:39Z landed=2026-11-30T02:29:32Z minutes=1.9 runs=1 line=0.0 build=0.0 suites=1.4 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=7
  shell-lint.test.sh green promised=43s actual=83s ratio=1.93
T33 queue ready=2026-11-30T02:28:42Z landed=2026-11-30T02:31:28Z minutes=2.8 runs=2 line=0.9 build=0.0 suites=1.4 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=5
  shell-lint.test.sh green promised=57s actual=85s ratio=1.49
  one-reader.test.sh green promised=67s actual=68s ratio=1.01
T32 queue ready=2026-11-30T02:34:47Z landed=2026-11-30T02:36:43Z minutes=1.9 runs=1 line=0.0 build=0.0 suites=1.4 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=5
  shell-lint.test.sh green promised=86s actual=85s ratio=0.99
T34 queue ready=2026-11-30T02:38:48Z landed=2026-11-30T02:41:01Z minutes=2.2 runs=1 line=0.0 build=0.0 suites=1.7 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=5
  shell-lint.test.sh green promised=76s actual=102s ratio=1.34
T35 queue ready=2026-11-30T02:40:52Z landed=2026-11-30T02:43:13Z minutes=2.4 runs=1 line=0.2 build=0.0 suites=1.7 rework=0.0 publish=0.4 nodrain=0.0 gate=0.2 width=1
  shell-lint.test.sh green promised=102s actual=91s ratio=0.89
T36 queue ready=2026-11-30T02:43:08Z landed=2026-11-30T02:45:10Z minutes=2.0 runs=1 line=0.1 build=0.0 suites=1.4 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=3
  shell-lint.test.sh green promised=61s actual=84s ratio=1.38
T38 queue ready=2026-11-30T02:51:37Z landed=2026-11-30T02:54:53Z minutes=3.3 runs=1 line=0.1 build=0.0 suites=1.5 rework=1.2 publish=0.5 nodrain=0.0 gate=0.0 width=6
  shell-lint.test.sh green promised=53s actual=90s ratio=1.70
T37 queue ready=2026-11-30T02:55:47Z landed=2026-11-30T02:57:49Z minutes=2.0 runs=1 line=0.0 build=0.0 suites=1.5 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=5
  shell-lint.test.sh green promised=90s actual=91s ratio=1.01
T112 queue ready=2026-11-30T02:56:12Z landed=2026-11-30T02:59:54Z minutes=3.7 runs=1 line=1.7 build=0.0 suites=1.5 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=5
  shell-lint.test.sh green promised=92s actual=91s ratio=0.99
T111 queue ready=2026-11-30T02:57:58Z landed=2026-11-30T03:01:58Z minutes=4.0 runs=0 line=2.0 build=0.1 suites=1.5 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=-
T114 queue ready=2026-11-30T02:58:38Z landed=2026-11-30T03:01:58Z minutes=3.3 runs=1 line=1.4 build=0.0 suites=1.5 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=4
  shell-lint.test.sh green promised=93s actual=88s ratio=0.95
T113 queue ready=2026-11-30T03:01:51Z landed=2026-11-30T03:04:00Z minutes=2.1 runs=1 line=0.2 build=0.0 suites=1.5 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=6
  shell-lint.test.sh green promised=67s actual=86s ratio=1.28
T39 queue ready=2026-11-30T03:02:24Z landed=2026-11-30T03:13:44Z minutes=11.3 runs=0 line=1.6 build=0.1 suites=9.2 rework=0.0 publish=0.5 nodrain=0.0 gate=0.1 width=-
T110 queue ready=2026-11-30T03:02:39Z landed=2026-11-30T03:13:45Z minutes=11.1 runs=4 line=1.4 build=0.0 suites=9.2 rework=0.0 publish=0.5 nodrain=0.0 gate=0.1 width=7
  shell-lint.test.sh green promised=47s actual=120s ratio=2.55
  speed-counts.test.sh green promised=501s actual=546s ratio=1.09
  speed-ceiling.test.sh green promised=125s actual=219s ratio=1.75
  notify.test.sh green promised=123s actual=215s ratio=1.75
T40 queue ready=2026-11-30T03:12:56Z landed=2026-11-30T03:15:57Z minutes=3.0 runs=1 line=0.9 build=0.0 suites=1.6 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=5
  shell-lint.test.sh green promised=115s actual=93s ratio=0.81
T41 queue ready=2026-11-30T03:19:54Z landed=2026-11-30T03:22:00Z minutes=2.1 runs=1 line=0.0 build=0.0 suites=1.6 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=6
  shell-lint.test.sh green promised=86s actual=92s ratio=1.07
T43 queue ready=2026-11-30T03:20:08Z landed=2026-11-30T03:24:08Z minutes=4.0 runs=0 line=1.9 build=0.1 suites=1.5 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=-
T42 queue ready=2026-11-30T03:19:07Z landed=2026-11-30T03:24:09Z minutes=5.0 runs=1 line=0.5 build=0.0 suites=1.5 rework=2.5 publish=0.5 nodrain=0.0 gate=0.0 width=6
  shell-lint.test.sh green promised=92s actual=91s ratio=0.99
T44 queue ready=2026-11-30T03:27:43Z landed=2026-11-30T03:29:47Z minutes=2.1 runs=1 line=0.0 build=0.0 suites=1.5 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=8
  shell-lint.test.sh green promised=49s actual=90s ratio=1.84
T46 queue ready=2026-11-30T03:30:33Z landed=2026-11-30T03:32:27Z minutes=1.9 runs=1 line=0.0 build=0.0 suites=1.4 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=6
  shell-lint.test.sh green promised=91s actual=84s ratio=0.92
T45 queue ready=2026-11-30T03:31:24Z landed=2026-11-30T03:34:24Z minutes=3.0 runs=1 line=1.1 build=0.0 suites=1.4 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=6
  shell-lint.test.sh green promised=90s actual=85s ratio=0.94
T47 queue ready=2026-11-30T03:35:59Z landed=2026-11-30T03:37:58Z minutes=2.0 runs=1 line=0.0 build=0.0 suites=1.4 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=8
  shell-lint.test.sh green promised=43s actual=85s ratio=1.98
T48 queue ready=2026-11-30T03:40:40Z landed=2026-11-30T03:42:40Z minutes=2.0 runs=1 line=0.0 build=0.0 suites=1.4 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=8
  shell-lint.test.sh green promised=71s actual=84s ratio=1.18
T115 queue ready=2026-11-30T04:52:16Z landed=2026-11-30T05:00:19Z minutes=8.1 runs=3 line=0.0 build=0.0 suites=7.5 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=7
  framework.test.sh green promised=6s actual=8s ratio=1.33
  landing-line-1.test.sh green promised=379s actual=452s ratio=1.19
  shell-lint.test.sh green promised=89s actual=87s ratio=0.98
T116 queue ready=2026-11-30T05:33:46Z landed=2026-11-30T05:45:17Z minutes=11.5 runs=3 line=0.0 build=0.0 suites=11.1 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=7
  door-landing.test.sh green promised=371s actual=662s ratio=1.78
  door-card.test.sh green promised=301s actual=628s ratio=2.09
  shell-lint.test.sh green promised=62s actual=80s ratio=1.29
T50 queue ready=2026-11-30T06:12:20Z landed=2026-11-30T06:17:08Z minutes=4.8 runs=4 line=0.0 build=0.1 suites=4.3 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=7
  run-mend.test.sh green promised=84s actual=134s ratio=1.60
  session-poker-2.test.sh green promised=111s actual=157s ratio=1.41
  landing-line-2.test.sh green promised=174s actual=257s ratio=1.48
  bash-walls.test.sh green promised=96s actual=67s ratio=0.70
T117 queue ready=2026-11-30T06:31:13Z landed=2026-11-30T06:43:58Z minutes=12.8 runs=5 line=0.0 build=0.0 suites=12.3 rework=0.0 publish=0.4 nodrain=0.0 gate=0.1 width=6
  gate.test.sh green promised=69s actual=91s ratio=1.32
  door-landing.test.sh green promised=669s actual=735s ratio=1.10
  pr-route.test.sh green promised=497s actual=572s ratio=1.15
  door-card.test.sh green promised=628s actual=650s ratio=1.04
  shell-lint.test.sh green promised=83s actual=96s ratio=1.16
T54 queue ready=2026-11-30T07:01:20Z landed=2026-11-30T07:15:52Z minutes=14.5 runs=1 line=0.0 build=0.1 suites=14.0 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=6
  release-approval.test.sh green promised=677s actual=841s ratio=1.24
T53 queue ready=2026-11-30T07:17:22Z landed=2026-11-30T07:22:49Z minutes=5.5 runs=2 line=0.0 build=0.0 suites=5.0 rework=0.0 publish=0.4 nodrain=0.0 gate=0.1 width=6
  run-mend.test.sh red promised=142s actual=159s ratio=1.12
  canonical-sdlc-governing-skill.test.sh green promised=37s actual=43s ratio=1.16
T51 queue ready=2026-11-30T07:33:36Z landed=2026-11-30T07:49:17Z minutes=15.7 runs=2 line=0.0 build=0.0 suites=15.2 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=7
  run-mend.test.sh red promised=117s actual=152s ratio=1.30
  release-approval.test.sh green promised=580s actual=910s ratio=1.57
T118 queue ready=2026-11-30T08:37:07Z landed=2026-11-30T08:45:22Z minutes=8.2 runs=4 line=0.0 build=0.1 suites=7.8 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=6
  bash-walls.test.sh green promised=65s actual=69s ratio=1.06
  landing-line-1.test.sh green promised=463s actual=463s ratio=1.00
  landing-line-2.test.sh green promised=269s actual=275s ratio=1.02
  shell-lint.test.sh green promised=74s actual=88s ratio=1.19
T52 queue ready=2026-11-30T11:11:44Z landed=2026-11-30T11:15:06Z minutes=3.4 runs=3 line=0.0 build=0.1 suites=2.9 rework=0.0 publish=0.4 nodrain=0.0 gate=0.0 width=8
  log.test.sh green promised=4s actual=5s ratio=1.25
  run-mend.test.sh green promised=161s actual=172s ratio=1.07
  reader.test.sh green promised=29s actual=49s ratio=1.69
T75 queue ready=2026-11-30T12:17:50Z landed=2026-11-30T12:32:47Z minutes=14.9 runs=1 line=0.1 build=0.1 suites=7.4 rework=0.0 publish=7.3 nodrain=0.0 gate=2.4 width=1
  shell-lint.test.sh green promised=215s actual=298s ratio=1.39
T64 queue ready=2026-11-30T12:39:47Z landed=2026-11-30T12:44:20Z minutes=4.5 runs=2 line=0.1 build=0.1 suites=3.1 rework=0.0 publish=1.2 nodrain=0.0 gate=0.9 width=1
  hooks-closed.test.sh green promised=30s actual=23s ratio=0.77
  farm-out-reminder.test.sh green promised=99s actual=103s ratio=1.04
T67 queue ready=2026-11-30T12:44:00Z landed=2026-11-30T12:52:29Z minutes=8.5 runs=0 line=0.5 build=0.1 suites=7.2 rework=0.0 publish=0.6 nodrain=0.0 gate=3.1 width=-
T92 queue ready=2026-11-30T12:44:24Z landed=2026-11-30T12:52:31Z minutes=8.1 runs=3 line=0.2 build=0.1 suites=7.2 rework=0.0 publish=0.6 nodrain=0.0 gate=3.1 width=4
  rehearsal.test.sh green promised=125s actual=223s ratio=1.78
  run.test.sh red promised=35s actual=73s ratio=2.09
  speed-ceiling.test.sh green promised=397s actual=399s ratio=1.01
T79 queue ready=2026-11-30T12:19:01Z landed=2026-11-30T12:55:29Z minutes=36.5 runs=1 line=18.9 build=0.1 suites=2.2 rework=14.7 publish=0.5 nodrain=0.0 gate=0.0 width=2
  line-batch.test.sh green promised=346s actual=131s ratio=0.38
T120 queue ready=2026-11-30T12:53:29Z landed=2026-11-30T13:03:29Z minutes=10.0 runs=6 line=2.1 build=0.0 suites=7.3 rework=0.0 publish=0.6 nodrain=0.0 gate=0.1 width=4
  bash-walls.test.sh green promised=159s actual=103s ratio=0.65
  canonical-sdlc-evidence-gate-2.test.sh green promised=454s actual=211s ratio=0.46
  card.test.sh green promised=307s actual=329s ratio=1.07
  proof-at-head.test.sh green promised=324s actual=249s ratio=0.77
  regression-rename.test.sh green promised=26s actual=32s ratio=1.23
  shell-lint.test.sh green promised=202s actual=127s ratio=0.63
T121 queue ready=2026-11-30T13:05:54Z landed=2026-11-30T13:44:13Z minutes=38.3 runs=6 line=0.0 build=0.1 suites=37.1 rework=0.0 publish=1.1 nodrain=0.0 gate=17.9 width=2
  release-approval-2.test.sh green promised=959s actual=610s ratio=0.64
  units.test.sh green promised=457s actual=302s ratio=0.66
  session-poker-2.test.sh green promised=490s actual=592s ratio=1.21
  session-poker-3.test.sh green promised=367s actual=683s ratio=1.86
  session-poker-4.test.sh green promised=662s actual=673s ratio=1.02
  shell-lint.test.sh green promised=108s actual=257s ratio=2.38
T80 queue ready=2026-11-30T12:50:54Z landed=2026-11-30T14:27:08Z minutes=96.2 runs=0 line=40.2 build=0.4 suites=31.5 rework=13.3 publish=10.8 nodrain=0.0 gate=9.0 width=-
T81 queue ready=2026-11-30T12:58:38Z landed=2026-11-30T14:27:10Z minutes=88.5 runs=0 line=26.0 build=0.2 suites=31.5 rework=19.9 publish=10.8 nodrain=0.0 gate=9.0 width=-
T89 queue ready=2026-11-30T13:04:20Z landed=2026-11-30T14:27:12Z minutes=82.9 runs=6 line=18.9 build=0.1 suites=31.5 rework=21.5 publish=10.9 nodrain=0.0 gate=9.0 width=1
  line-batch.test.sh green promised=268s actual=312s ratio=1.16
  landing-line-2.test.sh green promised=722s actual=466s ratio=0.65
  gate.test.sh green promised=105s actual=89s ratio=0.85
  reader.test.sh green promised=82s actual=85s ratio=1.04
  archive.test.sh green promised=8s actual=4s ratio=0.50
  close-out-2.test.sh green promised=633s actual=474s ratio=0.75
T125 queue ready=2026-11-30T13:55:35Z landed=2026-11-30T14:50:56Z minutes=55.4 runs=0 line=31.9 build=0.3 suites=22.6 rework=0.0 publish=0.5 nodrain=0.0 gate=3.0 width=-
T127 queue ready=2026-11-30T14:00:46Z landed=2026-11-30T14:50:57Z minutes=50.2 runs=0 line=26.8 build=0.3 suites=22.6 rework=0.0 publish=0.5 nodrain=0.0 gate=3.0 width=-
T119 queue ready=2026-11-30T14:02:02Z landed=2026-11-30T14:50:59Z minutes=49.0 runs=0 line=25.6 build=0.2 suites=22.6 rework=0.0 publish=0.6 nodrain=0.0 gate=3.0 width=-
T126 queue ready=2026-11-30T14:15:43Z landed=2026-11-30T14:51:00Z minutes=35.3 runs=0 line=11.9 build=0.2 suites=22.6 rework=0.0 publish=0.6 nodrain=0.0 gate=3.0 width=-
T122 queue ready=2026-11-30T14:24:39Z landed=2026-11-30T14:51:01Z minutes=26.4 runs=18 line=3.0 build=0.1 suites=22.6 rework=0.0 publish=0.6 nodrain=0.0 gate=3.0 width=4
  log.test.sh green promised=18s actual=23s ratio=1.28
  shell-lint.test.sh green promised=81s actual=148s ratio=1.83
  dispatch-preflight.test.sh green promised=121s actual=114s ratio=0.94
  dispatch-preflight-5.test.sh green promised=155s actual=136s ratio=0.88
  run.test.sh green promised=15s actual=31s ratio=2.07
  replay-bed.test.sh green promised=752s actual=590s ratio=0.78
  sitrep-card.test.sh green promised=185s actual=153s ratio=0.83
  words.test.sh green promised=67s actual=41s ratio=0.61
  time.test.sh green promised=17s actual=13s ratio=0.76
  stop.test.sh green promised=264s actual=155s ratio=0.59
  session-poker-5.test.sh green promised=582s actual=439s ratio=0.75
  notify.test.sh green promised=399s actual=279s ratio=0.70
  watch.test.sh green promised=899s actual=730s ratio=0.81
  landing-line-1.test.sh green promised=924s actual=625s ratio=0.68
  handoff-file.test.sh green promised=219s actual=147s ratio=0.67
  close-out-3.test.sh green promised=773s actual=424s ratio=0.55
  spawn-worktree.test.sh green promised=276s actual=59s ratio=0.21
  plan-page.test.sh green promised=257s actual=195s ratio=0.76
T123 queue ready=2026-11-30T14:40:46Z landed=2026-11-30T15:16:28Z minutes=35.7 runs=0 line=10.6 build=0.1 suites=10.9 rework=0.0 publish=14.1 nodrain=0.0 gate=0.2 width=-
T65 queue ready=2026-11-30T14:27:09Z landed=2026-11-30T15:16:29Z minutes=49.3 runs=0 line=10.2 build=0.1 suites=10.9 rework=14.0 publish=14.1 nodrain=0.0 gate=0.2 width=-
T70 queue ready=2026-11-30T14:46:58Z landed=2026-11-30T15:16:31Z minutes=29.6 runs=8 line=4.4 build=0.0 suites=10.9 rework=0.0 publish=14.2 nodrain=0.0 gate=0.2 width=5
  one-reader.test.sh red promised=65s actual=89s ratio=1.37
  run-mend.test.sh green promised=126s actual=233s ratio=1.85
  render.test.sh green promised=27s actual=48s ratio=1.78
  shell-lint.test.sh green promised=118s actual=118s ratio=1.00
  close-out-1.test.sh green promised=465s actual=651s ratio=1.40
  line-batch.test.sh green promised=157s actual=184s ratio=1.17
  landing-line-2.test.sh green promised=379s actual=353s ratio=0.93
  refuse.test.sh green promised=55s actual=42s ratio=0.76
T73 queue ready=2026-11-30T16:13:11Z landed=2026-11-30T16:47:17Z minutes=34.1 runs=3 line=0.0 build=0.1 suites=33.5 rework=0.0 publish=0.5 nodrain=0.0 gate=1.8 width=2
  card.test.sh green promised=388s actual=408s ratio=1.05
  release-approval.test.sh green promised=1777s actual=1492s ratio=0.84
  sitrep-card.test.sh green promised=141s actual=183s ratio=1.30
T66 queue ready=2026-11-30T16:18:25Z landed=2026-11-30T17:08:35Z minutes=50.2 runs=1 line=29.0 build=0.1 suites=20.6 rework=0.0 publish=0.6 nodrain=0.0 gate=15.8 width=4
  hooks-closed.test.sh green promised=4s actual=7s ratio=1.75
T83 queue ready=2026-11-30T17:03:15Z landed=2026-11-30T17:31:48Z minutes=28.6 runs=3 line=5.6 build=0.2 suites=18.6 rework=3.7 publish=0.6 nodrain=0.0 gate=2.1 width=2
  run.test.sh green promised=14s actual=22s ratio=1.57
  session-poker-3.test.sh green promised=358s actual=399s ratio=1.11
  session-poker-5.test.sh green promised=414s actual=563s ratio=1.36
T78 queue ready=2026-11-30T17:26:14Z landed=2026-11-30T17:39:33Z minutes=13.3 runs=2 line=5.7 build=0.1 suites=6.9 rework=0.0 publish=0.7 nodrain=0.0 gate=0.0 width=3
  landing-line-2.test.sh green promised=320s actual=412s ratio=1.29
  line-batch.test.sh green promised=142s actual=210s ratio=1.48
T63 queue ready=2026-11-30T16:31:29Z landed=2026-11-30T17:52:17Z minutes=80.8 runs=5 line=46.3 build=0.1 suites=7.0 rework=26.5 publish=0.9 nodrain=0.0 gate=0.8 width=3
  hook-timeout.test.sh green promised=259s actual=300s ratio=1.16
  speed-ceiling.test.sh green promised=319s actual=349s ratio=1.09
  bash-walls.test.sh green promised=98s actual=147s ratio=1.50
  doctor-walls.test.sh green promised=122s actual=79s ratio=0.65
  dispatch-preflight-4b.test.sh green promised=195s actual=142s ratio=0.73
T57 queue ready=2026-11-30T16:28:07Z landed=2026-11-30T18:28:47Z minutes=120.7 runs=10 line=20.0 build=0.2 suites=42.6 rework=57.1 publish=0.8 nodrain=0.0 gate=16.1 width=2
  speed-ceiling.test.sh red promised=278s actual=317s ratio=1.14
  hooks-closed.test.sh green promised=5s actual=8s ratio=1.60
  proof-at-head.test.sh green promised=196s actual=251s ratio=1.28
  session-poker-4.test.sh green promised=602s actual=589s ratio=0.98
  proof-at-head.test.sh green promised=206s actual=253s ratio=1.23
  session-poker-4.test.sh green promised=407s actual=540s ratio=1.33
  canonical-sdlc-evidence-gate-2.test.sh green promised=214s actual=227s ratio=1.06
  proof-at-head.test.sh green promised=253s actual=232s ratio=0.92
  session-poker-4.test.sh green promised=510s actual=542s ratio=1.06
  canonical-sdlc-evidence-gate-2.test.sh green promised=245s actual=208s ratio=0.85
T82 queue ready=2026-11-30T18:15:46Z landed=2026-11-30T19:31:08Z minutes=75.4 runs=0 line=13.1 build=0.1 suites=61.6 rework=0.0 publish=0.6 nodrain=0.0 gate=27.5 width=3
T68 queue ready=2026-11-30T18:17:01Z landed=2026-11-30T19:31:10Z minutes=74.2 runs=0 line=11.9 build=0.1 suites=61.6 rework=0.0 publish=0.6 nodrain=0.0 gate=27.5 width=5
T69 queue ready=2026-11-30T18:25:24Z landed=2026-11-30T19:31:11Z minutes=65.8 runs=11 line=3.6 build=0.1 suites=61.6 rework=0.0 publish=0.6 nodrain=0.0 gate=27.5 width=4
  shell-lint.test.sh green promised=99s actual=103s ratio=1.04
  close-out-1.test.sh green promised=675s actual=943s ratio=1.40
  close-out-2.test.sh green promised=385s actual=561s ratio=1.46
  close-out-3.test.sh green promised=311s actual=578s ratio=1.86
  close-out-5.test.sh red promised=431s actual=660s ratio=1.53
  close-out-6.test.sh green promised=462s actual=374s ratio=0.81
  rehearsal-stop-rule.test.sh green promised=130s actual=133s ratio=1.02
  rehearsal-release-waiting.test.sh discarded promised=806s actual=- ratio=-
  door-landing.test.sh discarded promised=842s actual=- ratio=-
  rehearsal-release-waiting.test.sh green promised=645s actual=767s ratio=1.19
  door-landing.test.sh green promised=842s actual=747s ratio=0.89
T62 queue ready=2026-11-30T20:19:29Z landed=2026-11-30T20:56:41Z minutes=37.2 runs=2 line=11.0 build=0.1 suites=24.5 rework=0.0 publish=1.6 nodrain=0.0 gate=10.8 width=1
  line-batch.test.sh green promised=202s actual=234s ratio=1.16
  session-poker-4.test.sh green promised=573s actual=589s ratio=1.03
T91 queue ready=2026-11-30T21:06:50Z landed=2026-11-30T21:33:27Z minutes=26.6 runs=0 line=8.7 build=0.1 suites=17.2 rework=0.0 publish=0.7 nodrain=0.0 gate=0.2 width=-
T87 queue ready=2026-11-30T18:30:51Z landed=2026-11-30T21:33:29Z minutes=182.6 runs=4 line=100.8 build=0.1 suites=17.2 rework=63.9 publish=0.7 nodrain=0.0 gate=0.2 width=2
  card.test.sh green promised=308s actual=308s ratio=1.00
  release-check.test.sh green promised=185s actual=170s ratio=0.92
  session-poker-4.test.sh green promised=494s actual=539s ratio=1.09
  units.test.sh green promised=152s actual=151s ratio=0.99
T86 queue ready=2026-11-30T18:51:26Z landed=2026-11-30T22:17:00Z minutes=205.6 runs=9 line=78.8 build=0.1 suites=57.4 rework=68.5 publish=0.6 nodrain=0.0 gate=7.7 width=1
  card.test.sh green promised=303s actual=293s ratio=0.97
  close-out-5.test.sh green promised=539s actual=550s ratio=1.02
  close-out-6.test.sh green promised=428s actual=337s ratio=0.79
  card.test.sh green promised=281s actual=352s ratio=1.25
  close-out-5.test.sh green promised=550s actual=643s ratio=1.17
  close-out-6.test.sh green promised=372s actual=331s ratio=0.89
  card.test.sh green promised=292s actual=302s ratio=1.03
  close-out-5.test.sh green promised=643s actual=515s ratio=0.80
  close-out-6.test.sh green promised=305s actual=299s ratio=0.98
T84 queue ready=2026-11-30T22:19:29Z landed=2026-11-30T22:55:32Z minutes=36.0 runs=3 line=23.4 build=0.1 suites=11.7 rework=0.0 publish=0.9 nodrain=0.0 gate=0.1 width=4
  session-poker-5.test.sh green promised=285s actual=409s ratio=1.44
  execution-recorder.test.sh green promised=28s actual=33s ratio=1.18
  close-out-1.test.sh green promised=454s actual=699s ratio=1.54
T124 queue ready=2026-11-30T21:16:01Z landed=2026-11-30T23:12:54Z minutes=116.9 runs=0 line=45.8 build=0.5 suites=63.5 rework=6.3 publish=0.7 nodrain=0.0 gate=5.3 width=-
T90 queue ready=2026-11-30T22:06:52Z landed=2026-11-30T23:12:56Z minutes=66.1 runs=0 line=21.5 build=0.4 suites=40.9 rework=2.6 publish=0.7 nodrain=0.0 gate=4.8 width=-
T128 queue ready=2026-11-30T22:11:16Z landed=2026-11-30T23:12:57Z minutes=61.7 runs=0 line=17.1 build=0.3 suites=40.9 rework=2.7 publish=0.7 nodrain=0.0 gate=4.8 width=-
T56 queue ready=2026-11-30T22:13:44Z landed=2026-11-30T23:12:59Z minutes=59.2 runs=22 line=14.4 build=0.2 suites=40.9 rework=3.0 publish=0.8 nodrain=0.0 gate=4.8 width=4
  close-out-1.test.sh green promised=638s actual=715s ratio=1.12
  doctor-fleet.test.sh green promised=88s actual=88s ratio=1.00
  canonical-sdlc-evidence-gate.test.sh green promised=65s actual=71s ratio=1.09
  shell-lint.test.sh green promised=94s actual=106s ratio=1.13
  card.test.sh green promised=302s actual=341s ratio=1.13
  watch.test.sh green promised=768s actual=809s ratio=1.05
  engage.test.sh green promised=48s actual=49s ratio=1.02
  hook-timeout.test.sh green promised=272s actual=300s ratio=1.10
  units.test.sh green promised=166s actual=205s ratio=1.23
  canonical-sdlc-evidence-gate-2.test.sh green promised=193s actual=240s ratio=1.24
  session-poker-4.test.sh green promised=564s actual=539s ratio=0.96
  close-out-1.test.sh green promised=358s actual=796s ratio=2.22
  doctor-fleet.test.sh green promised=47s actual=153s ratio=3.26
  canonical-sdlc-evidence-gate.test.sh green promised=38s actual=94s ratio=2.47
  shell-lint.test.sh green promised=55s actual=162s ratio=2.95
  card.test.sh green promised=148s actual=411s ratio=2.78
  watch.test.sh green promised=372s actual=828s ratio=2.23
  engage.test.sh green promised=45s actual=96s ratio=2.13
  hook-timeout.test.sh green promised=252s actual=323s ratio=1.28
  units.test.sh green promised=205s actual=248s ratio=1.21
  canonical-sdlc-evidence-gate-2.test.sh green promised=240s actual=248s ratio=1.03
  session-poker-4.test.sh green promised=565s actual=498s ratio=0.88
T77 queue ready=2026-11-30T23:20:13Z landed=2026-11-30T23:24:32Z minutes=4.3 runs=1 line=2.9 build=0.0 suites=0.6 rework=0.0 publish=0.8 nodrain=0.0 gate=0.0 width=3
  runner-roster.test.sh green promised=87s actual=35s ratio=0.40
T72 queue ready=2026-11-30T23:27:13Z landed=2026-11-30T23:34:31Z minutes=7.3 runs=3 line=0.0 build=0.0 suites=6.5 rework=0.0 publish=0.7 nodrain=0.0 gate=0.1 width=5
  rehearsal-release-waiting.test.sh red promised=396s actual=7s ratio=0.02
  close-out-2.test.sh green promised=215s actual=387s ratio=1.80
  shell-lint.test.sh green promised=105s actual=107s ratio=1.02
T59 queue ready=2026-11-30T22:48:11Z landed=2026-12-01T00:04:40Z minutes=76.5 runs=1 line=25.1 build=0.1 suites=8.9 rework=41.8 publish=0.6 nodrain=0.0 gate=0.1 width=5
  release-approval-2.test.sh green promised=378s actual=525s ratio=1.39
T76 queue ready=2026-11-30T21:21:32Z landed=2026-12-01T00:15:54Z minutes=174.4 runs=12 line=53.5 build=0.1 suites=42.5 rework=77.2 publish=1.0 nodrain=0.0 gate=0.7 width=4
  close-out-1.test.sh green promised=943s actual=659s ratio=0.70
  doctor-fleet.test.sh green promised=105s actual=93s ratio=0.89
  canonical-sdlc-evidence-gate.test.sh green promised=69s actual=69s ratio=1.00
  shell-lint.test.sh green promised=116s actual=109s ratio=0.94
  pr-route-2.test.sh green promised=581s actual=581s ratio=1.00
  close-replay-single.test.sh green promised=60s actual=71s ratio=1.18
  shell-lint.test.sh green promised=53s actual=93s ratio=1.75
  pr-route-2.test.sh green promised=291s actual=574s ratio=1.97
  close-replay-single.test.sh red promised=31s actual=5s ratio=0.16
  shell-lint.test.sh green promised=140s actual=158s ratio=1.13
  pr-route-2.test.sh green promised=745s actual=600s ratio=0.81
  close-replay-single.test.sh green promised=53s actual=97s ratio=1.83
T85 queue ready=2026-11-30T23:13:15Z landed=2026-12-01T00:29:59Z minutes=76.7 runs=3 line=19.6 build=0.1 suites=12.5 rework=43.1 publish=1.4 nodrain=0.0 gate=0.1 width=5
  card.test.sh green promised=240s actual=338s ratio=1.41
  landing-line-1.test.sh green promised=364s actual=744s ratio=2.04
  session-poker-4.test.sh green promised=511s actual=619s ratio=1.21
T130 queue ready=2026-12-01T00:40:35Z landed=2026-12-01T01:04:34Z minutes=24.0 runs=2 line=0.0 build=0.1 suites=23.2 rework=0.0 publish=0.7 nodrain=0.0 gate=0.2 width=3
  speed-ceiling.test.sh red promised=419s actual=410s ratio=0.98
  close-out-1.test.sh green promised=796s actual=663s ratio=0.83
T129 queue ready=2026-12-01T00:47:47Z landed=2026-12-01T01:22:56Z minutes=35.1 runs=0 line=16.9 build=0.2 suites=16.6 rework=0.0 publish=1.4 nodrain=0.0 gate=2.5 width=-
T60 queue ready=2026-12-01T00:52:57Z landed=2026-12-01T01:22:58Z minutes=30.0 runs=0 line=11.8 build=0.1 suites=16.6 rework=0.0 publish=1.5 nodrain=0.0 gate=2.5 width=-
T58 queue ready=2026-12-01T01:03:26Z landed=2026-12-01T01:23:00Z minutes=19.6 runs=8 line=1.4 build=0.1 suites=16.6 rework=0.0 publish=1.5 nodrain=0.0 gate=2.5 width=5
  render.test.sh green promised=52s actual=85s ratio=1.63
  decision-skill.test.sh green promised=2s actual=4s ratio=2.00
  words.test.sh green promised=34s actual=72s ratio=2.12
  plan-page.test.sh green promised=227s actual=200s ratio=0.88
  run.test.sh green promised=29s actual=33s ratio=1.14
  release-approval-2.test.sh green promised=525s actual=504s ratio=0.96
  canonical-sdlc-evidence-gate-2.test.sh green promised=243s actual=284s ratio=1.17
  session-poker-4.test.sh green promised=499s actual=673s ratio=1.35
T131 queue ready=2026-12-01T01:31:51Z landed=2026-12-01T01:33:42Z minutes=1.9 runs=2 line=0.0 build=0.1 suites=1.1 rework=0.0 publish=0.7 nodrain=0.0 gate=0.0 width=4
  reader.test.sh green promised=68s actual=62s ratio=0.91
  roster.test.sh green promised=3s actual=3s ratio=1.00
T61 queue ready=2026-12-01T02:33:51Z landed=2026-12-01T02:42:49Z minutes=9.0 runs=2 line=0.0 build=0.0 suites=8.2 rework=0.0 publish=0.7 nodrain=0.0 gate=0.0 width=6
  session-poker-5.test.sh green promised=262s actual=400s ratio=1.53
  sitrep.test.sh green promised=413s actual=489s ratio=1.18
T74 queue ready=2026-12-01T02:35:22Z landed=2026-12-01T02:52:02Z minutes=16.7 runs=2 line=7.6 build=0.1 suites=8.4 rework=0.0 publish=0.6 nodrain=0.0 gate=0.1 width=2
  release-check.test.sh green promised=244s actual=150s ratio=0.61
  sitrep.test.sh green promised=489s actual=500s ratio=1.02
T95 queue ready=2026-12-01T03:06:02Z landed=2026-12-01T03:10:49Z minutes=4.8 runs=1 line=0.0 build=0.0 suites=4.2 rework=0.0 publish=0.6 nodrain=0.0 gate=0.0 width=7
  card.test.sh green promised=178s actual=248s ratio=1.39
T88 queue ready=2026-12-01T03:13:46Z landed=2026-12-01T03:37:47Z minutes=24.0 runs=2 line=0.0 build=0.1 suites=23.3 rework=0.0 publish=0.6 nodrain=0.0 gate=7.3 width=6
  sitrep.test.sh green promised=500s actual=491s ratio=0.98
  session-poker-4.test.sh green promised=290s actual=465s ratio=1.60
T94 queue ready=2026-12-01T03:29:18Z landed=2026-12-01T04:30:01Z minutes=60.7 runs=4 line=8.6 build=0.0 suites=2.7 rework=0.0 publish=49.4 nodrain=0.0 gate=0.1 width=8
  render.test.sh green promised=22s actual=41s ratio=1.86
  decision-skill.test.sh green promised=2s actual=3s ratio=1.50
  words.test.sh green promised=34s actual=32s ratio=0.94
  plan-page.test.sh green promised=100s actual=158s ratio=1.58
T134 queue ready=2026-12-01T04:59:40Z landed=2026-12-01T05:04:35Z minutes=4.9 runs=1 line=0.0 build=0.1 suites=4.1 rework=0.0 publish=0.7 nodrain=0.0 gate=0.1 width=4
  run-mend.test.sh green promised=238s actual=242s ratio=1.02
T133 queue ready=2026-12-01T05:05:22Z landed=2026-12-01T05:10:49Z minutes=5.5 runs=1 line=0.0 build=0.1 suites=4.6 rework=0.0 publish=0.8 nodrain=0.0 gate=0.0 width=5
  speed-ceiling.test.sh green promised=403s actual=275s ratio=0.68
T137 queue ready=2026-12-01T05:35:28Z landed=2026-12-01T05:38:05Z minutes=2.6 runs=1 line=0.0 build=0.0 suites=1.9 rework=0.0 publish=0.6 nodrain=0.0 gate=0.1 width=1
  shell-lint.test.sh green promised=104s actual=108s ratio=1.04
T143 queue ready=2026-12-01T05:38:14Z landed=2026-12-01T05:38:57Z minutes=0.7 runs=0 line=0.7 build=0.1 suites=0.0 rework=0.0 publish=0.0 nodrain=0.0 gate=0.0 width=-
T139 queue ready=2026-12-01T05:40:17Z landed=2026-12-01T05:41:31Z minutes=1.2 runs=2 line=0.0 build=0.1 suites=0.5 rework=0.0 publish=0.7 nodrain=0.0 gate=0.0 width=3
  hooks-closed.test.sh green promised=8s actual=14s ratio=1.75
  roots.test.sh green promised=23s actual=27s ratio=1.17
T142 queue ready=2026-12-01T05:41:01Z landed=2026-12-01T05:43:01Z minutes=2.0 runs=2 line=0.7 build=0.0 suites=0.7 rework=0.0 publish=0.7 nodrain=0.0 gate=0.1 width=4
  framework.test.sh green promised=8s actual=4s ratio=0.50
  runner-roster.test.sh green promised=31s actual=35s ratio=1.13
T138 queue ready=2026-12-01T05:41:42Z landed=2026-12-01T05:44:41Z minutes=3.0 runs=1 line=1.5 build=0.0 suites=0.8 rework=0.0 publish=0.7 nodrain=0.0 gate=0.0 width=4
  brief-file.test.sh green promised=46s actual=48s ratio=1.04
T140 queue ready=2026-12-01T05:43:11Z landed=2026-12-01T05:46:18Z minutes=3.1 runs=1 line=2.2 build=0.0 suites=0.9 rework=0.0 publish=0.0 nodrain=0.0 gate=0.1 width=4
  dispatch-preflight-2.test.sh red promised=17s actual=24s ratio=1.41
T132 hand ready=- landed=2026-12-01T05:54:50Z minutes=- runs=1 line=- build=- suites=- rework=- publish=- nodrain=- gate=- width=-
  door-landing.test.sh green promised=- actual=- ratio=-
T135 hand ready=- landed=2026-12-01T05:55:40Z minutes=- runs=1 line=- build=- suites=- rework=- publish=- nodrain=- gate=- width=-
  watch.test.sh green promised=- actual=- ratio=-
T141 hand ready=- landed=2026-12-01T05:58:00Z minutes=- runs=0 line=- build=- suites=- rework=- publish=- nodrain=- gate=- width=-
T144 queue ready=2026-12-01T06:30:03Z landed=2026-12-01T07:10:05Z minutes=40.0 runs=1 line=0.0 build=0.0 suites=8.0 rework=0.0 publish=32.0 nodrain=0.0 gate=0.0 width=7
  session-poker-4.test.sh green promised=337s actual=476s ratio=1.41
T145 queue ready=2026-12-01T07:16:41Z landed=2026-12-01T07:18:08Z minutes=1.4 runs=1 line=0.0 build=0.0 suites=0.8 rework=0.0 publish=0.6 nodrain=0.0 gate=0.0 width=7
  patrol-duties-gate.test.sh green promised=24s actual=48s ratio=2.00
T101 queue ready=2026-12-01T09:28:53Z landed=2026-12-01T09:30:11Z minutes=1.3 runs=1 line=0.0 build=0.1 suites=0.7 rework=0.0 publish=0.6 nodrain=0.0 gate=0.0 width=8
  session-poker.test.sh green promised=33s actual=39s ratio=1.18
T147 queue ready=2026-12-01T13:10:54Z landed=2026-12-01T13:20:43Z minutes=9.8 runs=4 line=0.1 build=0.1 suites=9.1 rework=0.0 publish=0.6 nodrain=0.0 gate=0.1 width=8
  close-out-1.test.sh green promised=372s actual=546s ratio=1.47
  gate.test.sh green promised=45s actual=84s ratio=1.87
  notify.test.sh green promised=127s actual=213s ratio=1.68
  proof-at-head.test.sh green promised=104s actual=164s ratio=1.58
T146 queue ready=2026-12-01T13:32:56Z landed=2026-12-01T13:33:48Z minutes=0.9 runs=2 line=0.0 build=0.1 suites=0.2 rework=0.0 publish=0.5 nodrain=0.0 gate=0.0 width=8
  hooks-closed.test.sh green promised=7s actual=10s ratio=1.43
  loader.test.sh green promised=2s actual=4s ratio=2.00
T148 queue ready=2026-12-01T14:11:57Z landed=2026-12-01T14:20:03Z minutes=8.1 runs=2 line=0.1 build=0.0 suites=1.9 rework=5.5 publish=0.6 nodrain=0.0 gate=0.0 width=8
  context.test.sh green promised=4s actual=4s ratio=1.00
  units.test.sh green promised=106s actual=113s ratio=1.07
```

## 2.4.0 — 2026-11-29

This release makes a landing land itself, makes a run stop only for something that needs the person, and holds the tool's
size by its two parts. It does not make the commands fast enough. Of the eight time targets the requirement set, two are
met and six are missed, and the commit wall overruns its limit at the start cost its criterion sets, so seven criteria
are missed. Of the program starts the design allowed each command, eight lines are over. No line was raised to hide a
miss. The times below were taken on a generated run of 100 rows and 5,850 log lines at `ea9b19b7`, and the close's
check at `78afdb44`, the settled head.

**The times.** Each is the median of three runs, each quiet by the protocol's test, by `bash tests/lib/speed.sh time
<command>` on a clone under the temporary folder, on 18 cores after the whole regression run had ended. The one-minute
load was under 4 before each batch but the close's, where the build just before it left the load between 6 and 7.5. A
program start cost between 2.30 and 4.95 ms across the batches (twenty starts of `/usr/bin/true`, read at the head of
each; not read for the close's), against the 3 ms the targets assume. `resume` was timed again when its start read
4.95 ms, and its second median, 6.94 s at 3.20 ms, misses too. The start counts are the suite's own, on the same
fixture, with the design's number beside them (`payload/scripts/lib/ceilings.sh`).

| command | target | measured | program starts, now / design |
|---|---|---|---|
| `resume` | 5.00 s | 7.20 s, missed | 758 / 500 |
| the release card | 3.00 s | 8.27 s, missed | 706 / 300 |
| the watcher's cold pass | 3.00 s | 6.36 s, missed | 647 / 300 |
| `tick` | 3.00 s | 5.66 s, missed | 582 / 300 |
| the close's check | 3.00 s | 10.29 s, missed | 1,018 / 300 |
| `sitrep` | 3.00 s | 3.49 s, missed | 452 / 300 |
| `ready`, before its suites | 3.00 s | 2.18 s, met | 116 / 300 |
| the watcher's pass with its look kept | 1.00 s | 0.63 s, met | 56 / 40, missed |
| the checked advance (no time target) | none | 2.15 s | 193 / 300 |
| the commit wall | its 10 s limit at 60 ms a start | about 13.1 s, missed | 169 / 116, missed |

The kept pass is inside its second and over its start count. The commit wall's 116 is what its ten-second limit allows at
60 ms a start with 3 s set aside for its own work; at 60 ms its 169 starts take about 10.1 s, and with those 3 s about
13.1 s. A hook that runs past its limit is cut off and the command it was judging runs: the commit wall fails open. It
compares the seal first, before any costly read, so the walls after the seal are what a slow start lets through. The
profile timed 2.3.0's commands (`resume` at 15.58 s down to the kept pass at 0.78 s) on wave 53's own record, and no
2.3.0 time was taken on the generated fixture, so this entry states no speed-up from them. The `ready` figure is the
middle of the two valid runs of three, 2.19 and 2.17 s: the protocol's second `ready` run is void every time (the reset
leaves the record folder not empty, the run prints no `QUEUED` line, and `speed.sh` says the run is void), and the
median `speed.sh` prints, 2.17, counts it. `record/wave-54-fast-unstalled/T17.md`
names what stands between each missed count and its design number; for `resume` it is chiefly the tick it contains.

**The size.** `bash tests/lib/release-check.sh --count` prints four numbers now: tests, code, executable and comment,
where code is the sum of the last two. At `f6f64eb6` it prints `5589266 4471698 1901653 2570045`, against 2.3.0's
`5558931 4473465 1877206 2596259`. Executable code is 24,447 characters over 2.3.0's, inside the 28,158 the person
allowed this release (1.5% of 2.3.0's, a ceiling of 1,905,364) by 3,711. Comments are 26,214 under 2.3.0's, which is
their ceiling. Tests are 30,335 over, under their limit of 5,591,831 (1.25 times 2.3.0's code) by 2,565. The code side
as a whole is 1,767 smaller than 2.3.0's.

**The plan** grew from 47 rows to 78. Seven rows were for the tests' cap (five prune rows and two dead-code rows), ten
were fix rows for reds that landings had left on suites they did not run (most of them one change to how a plan is
bound), and the rest were the run's own defects: a log type not yet ruled, a gate that made a worker wait on its own
run, a whole run refused for its own budget, and the like. It is a minor release: the plan format stays at
`canonical_sdlc_version: 15`, and a run begun under 2.3.0 continues under 2.4.0.

**What you do when you upgrade.**
- **Update the plugin and restart Claude Code with no agent out.** A session reads its hooks and pages when it starts.
  One paragraph of the working principles changed (the comment rule), so setup has a span of your instructions file to
  replace, and updates it without asking.
- **`ready` queues and returns.** It judges the tree, prints `QUEUED <row> <commit> — the line carries it from here`, and
  exits 0 at once; one drainer for the line lands the rows. `WAITING`, `BUSY` and `LANDED` are no longer its first words.
  A row lands, or comes back, later: the tick says `LANDED <row> <commit>` or `RETURNED <row> <why> <log>` once, and a
  return wakes the watcher. `ready --within <seconds>` is still accepted and bounds nothing. A changed seal answers
  `HELD <row> — <what>`, and the row stays queued. A script that read the first word of `ready` for the landing now reads
  `QUEUED` and then the tick.
- **A run begun under 2.3.0 is sealed again.** The seal's record is a new version. A 2.3.0 record reads as none, and the
  next append to the open run seals it as found, with one `hand what=seal` line in the log.
- **Each log line carries a tag.** A new field, `seal=<nonce>.<check>`, stands before `|at=`. A script that splits a log
  line on `|` sees one more field. A line written by hand has no valid tag and reads as a change.
- **An approval vouches for the plan as the card drew it.** If the plan changed after the card, `approve` refuses and
  says to draw the card again. A plan put back to the sealed bytes reads clean at the next check.
- **The tick has a fifth decision, `ON-YOU`,** for a run that waits only on the person, with the ask and its age. It
  exits 0, as QUIET does.
- **The landing report's row line changed.** It ends `runs=<n> queue= gate= prove= probe= rework= nodrain= width=`, six
  parts that sum to `minutes=`; `waited=`, `wait=` and `reused=` are gone.
- **The count prints four numbers** where it printed two; a reader of the first two reads them as before.
- **New things you may use:** `session-poker.sh marker` writes a lost session marker again from the transcript;
  `task-add <id> --born own` takes a fix you recommend and make yourself, counted against `fix-cap:`;
  `release-approval --against row:<id>` recommends withholding the approvals until a fix is made; `approve copy:<id>`
  admits one named copy of text; `BIONIC_NOTIFY=off` silences every send and still finds typed words; `notify-repeat:`
  in the project's config sets the gaps between sends of a held ask.

### What shipped

**Every command is quick, or says how far it is from quick.**
- The timing protocol runs from a fresh clone and reads nothing outside it: `tests/lib/speed.sh build`, `time` and
  `count` write a run of any length with each event's own writer, so no real run's record is in the repository.
- A suite holds each of the seven commands and each timed hook to a ceiling on the programs it starts, in one table
  (`ceilings.sh`), and is red on a planted start. Each speed row lowered its own line.
- A command folds the run's log once. A kept fold is read into the shell and answers the step and an approval in a
  variable, resumes on the new tail when the log only grew, and is served only to a copy of the tool whose proof library
  sums the same. Proof questions start no program, and a reading of the run costs no commands.
- A command of a bound run reads its own plan, log and roster and walks no other plan: binding, engaging and adoption no
  longer cost more for a project with history. The gate's store and the landing report are read in one pass. The commit
  wall parses the plan once.
- A watcher pass over a run that has not changed since the pass before runs no tick.
- The dispatch wall writes the launch's roster row and its dispatch line before it judges, so a wall the host cut off
  leaves a row the recorder confirms, and a refusal closes the row.
- The doctor prints what a program start costs on this machine and names each timed wall it would overrun.

**A landing lands itself.**
- `ready` enters the row and returns; one drainer a line, started by `ready` or the tick, carries the open rows in the
  order they said ready. Rows ready together are stacked into one candidate, and each suite their `Lands-on:` lines name
  runs once, through the project's own door.
- A red is judged at the accepted head first, and a red that stands there is the branch's. Otherwise the candidate is
  run over its prefixes and a row is returned only on a red seen twice; the others are stacked and proved again. Each
  verdict is one line naming its batch, commit and tree, and a run the gate did not admit proves nothing.
- A return carries its reason and the drainer's log, and the tick says it once. The report splits each landing's time by
  part.
- The dispatch page, the brief and both writer role files say the landing is the run of a row's `Lands-on:` suites and
  that saying ready is the writer's last act, so a writer runs a suite once.

**The run does not stop for itself.**
- The seal keeps what was vouched (the plan's sum, the log's length and sum), each log line carries a keyed tag written
  in the same write, and a change is worked out at each check. The latch and the log's notes are gone. A line written by
  hand beside a tool's write is still caught.
- Under a changed seal a writer's commit in its own tree is admitted; the landing, the step advance, the publish and the
  close are held, and the refusal names what is held and what still moves.
- A card over a run whose seal reads changed says so. Step 3 no longer asks the orchestrator to copy the criteria's table
  by script: they are read from the spec the plan names, a row's `serves` cell names the criteria it serves, and every
  printed instruction to change the plan names the Write or Edit tool and says a shell write trips the seal.
- A held ask is sent again with no turn of the session, at 30 minutes, 15, then every 10, at high priority after an hour
  and urgent after two, and the watcher stays up while the run waits on the person. With no channel declared, the verb
  that opens an ask, the tick, the sitrep and the Step 0 card each say so. The forecast reads that the close waits on you.
- A fix the orchestrator recommends before release, inside the plan's files and under the fix cap, is its own to make
  and is listed on the release card; a recommendation to withhold takes any row or criterion and changes the card's
  bottom line.
- Close-out spares a live neighbour's session marker and counts it. A scratch run driven by a walk sends nothing to the
  person's channel.

**Smaller, and held that way.**
- The size check holds executable code and comments apart, each against its ceiling, and spends the release's budget on
  executable code only. A landing is returned only for a number it grows past the ceiling, so a removal always lands.
- The landing's comment lint refuses a new comment that names a review or a finding, and in a code file a row; both
  writer role files and the working principles say a comment states the present rule.
- A new copy of text, six lines of shell or a message of 60 characters, is refused at the landing and admitted only by
  the person's typed approval naming it. The pass over the 54 concepts that have one home added a search by shape for 13
  more and converted six one-line copies: 22 of the 54 are searched by shape, 3 more were guessed findable and not
  added, 6 have nothing textual to search, and 23 remain a reviewer's judgment (`copy-pass.md` has a line for each).
- Rows across the run removed history from the comments of the tool and its tests, and three dead-code rows took out
  functions nothing reaches.

**The clean design is offered first.** The decision page has a decision begin from whether the thing should exist, puts
the design derived from the purpose first, labels a patch a fallback and says what it leaves in place, and says so when
every option is a patch. A row born of a finding states the cause and the design that removes it before the fix, and the
critic's and the senior implementor's role files ask the same.

**Repairs that landed with it.** Reds that landings left at the head were each traced to a stale pin or a fixture where
the new behaviour is right, and to the code where it is not; three suites that read the minute or the machine now read a
fixed value; a whole run's budget admits every suite it runs; and the release check's numbers rule passes the landing of
the plan's integrate row.

### The reviews

Rendered from the plan's review and waiver lines, in the order they were registered.

- adversarial review, whole: fail at 8623240e by T44, 2026-11-29T13:00:57Z (`critic-adversarial.md`)
- structure review, whole: flag at 8623240e by T44, 2026-11-29T13:01:06Z (`critic-structure.md`)
- evidence review, whole: fail at 8623240e by T43, 2026-11-29T13:08:04Z (`auditor-evidence.md`)
- adversarial review, piece: flag at aa5e1c8d by T44-r2, 2026-11-29T14:47:28Z (`critic-adversarial-r2.md`)
- structure review, piece: flag at aa5e1c8d by T44-r2, 2026-11-29T14:47:39Z (`critic-structure-r2.md`)
- evidence review, whole: fail at 47a264af by T43-r3, 2026-11-29T16:29:29Z (`auditor-evidence-r2.md`)
- evidence review, whole: pass at 47a264af by T43-r4, 2026-11-29T16:36:30Z (`auditor-evidence-r3.md`)

### Known limits

Stated first because they are what this release leaves on purpose, or could not reach. The person ruled to ship with the
seven missed criteria stated here and carried to the next wave, and waived each by name: AC-1.1 to AC-1.5, AC-1.7 and
AC-3.1.
- **Seven criteria are missed: six of the eight time targets and the commit wall** (AC-1.1 to AC-1.5 and AC-1.7 by
  time, AC-3.1 the commit wall). `resume` takes 7.20 s against 5.00, the release card 8.27 against 3.00, the watcher's
  cold pass 6.36 against 3.00, `tick` 5.66 against 3.00 and `sitrep` 3.49 against 3.00, at `ea9b19b7`; the close's
  check takes 10.29 against 3.00, at `78afdb44`. The checked advance, 2.15 s, has no time target and is not the close's
  check. The commit wall's 169 starts at 60 ms are about 10.1 s, and with the 3 s its criterion sets aside for its own
  work about 13.1 s, against its ten-second limit; a wall past its limit is cut off and the command it was judging
  runs. `ready` before its suites (2.18 s) and the kept pass (0.63 s) are met.
- **The reviews.** The review of the evidence failed the release on the missed criteria above. The adversarial review
  failed it on one finding: under a changed seal, a hand-typed merge onto the working branch walked past the hold. That
  is mended as far as the next sentence says, and its three other findings, with the two its second reading of the mend
  left, are the last five items of this list, which the person deferred. The structure review flagged three copies that
  share no text with their originals, which the copy check cannot see: two readers of the hooks' registered limits, the
  three seconds a hook keeps for its own work spelled in three places, and a hook's start budget that no test holds the
  same at its two sites. They stand as debts.
- **Only a hand `git merge` onto the working branch is held by a changed seal.** The other ways to move the branch by
  hand still pass: `git update-ref`, `git branch -f`, a local `push` or `fetch` to it, `pull`, `reset`, `rebase`,
  `cherry-pick`, and a merge reached through an alias or a subcommand split by quotes. A merge inside a command
  substitution (`$(...)` or backticks) is not read. Under a changed seal `git merge --abort` and `--quit` on the
  working branch are refused with the merge.
- **Eight program-start counts are over the design's number:** `resume` 758 against 500, the card 706 against 300,
  `tick` 582 against 300, the watcher's cold pass 647 against 300 and its kept pass 56 against 40, the close 1,018
  against 300, `sitrep` 452 against 300, and the commit wall 169 against 116, which at 60 ms a start overruns its
  ten-second limit. The checked advance (193) and `ready` (116) are under 300. For `resume`, reaching 500 takes a tick
  under about 200 starts where it now starts 463.
- **The protocol's second `ready` run is void,** so a `ready` median needs two invocations. The cause of the reset's
  `Directory not empty` was not traced.
- **The line's time from ready to landed is not measured for 2.4.0's line.** This run was driven by the installed
  2.3.0, so its rows did not land through the new drainer. The landing numbers below were rendered by the judge's
  report, which is the 2.3.0-era one (its rows print `waited=` and `reused=`, not the six parts the shipped report
  prints), and put the median at 26.3 minutes beside wave 53's 35.1; that is the older line's. They are to be rendered
  again with `release-note` when the judge is moved to the release head. The next run's report is the reading.
- **Four suites read over the landing's 600-second bar under load:** pr-route, landing-line-1, landing-line-2 and sitrep.
- **The landing line holds every landing while any suite runs under the project root** outside `.worktrees/`, a scratch
  clone in `.bionic/tmp/scratch/` included. A held landing keeps its place in the line and its gate lease, so a run held
  for the person's ruling holds back the landings of every other plan that shares the gate. It was flagged and not changed.
- **A whole run and a writer cannot share this machine.** While a whole run is going the gate keeps the machine at its
  line, so nothing else builds, and the run's hour is not usable for building.
- **The copy check searches by shape for 22 of the 54 concepts.** A copy of one of the other 32, 23 of them a matter of
  judgment, is found only by a reviewer.
- **The 2.3.0 limits not named here were not read again against this release's code and stand as 2.3.0 wrote them,**
  except that its seven commands over ten seconds, its `ready` by path and its eight-of-54 copy check are answered by
  the entries above.
- Deferred and not in this release: the watcher's two issues (58 and 59, reopened by the first stall with a quiet or dead
  watcher), Code Mode and the task list at epic scale (60 and 62), rewriting the history already in comments (about a
  million characters) and the mechanical comment cut, the cache's two edges (the tick's own whole run and a project's
  regression command), showing what a seal changed (the seal keeps sums, not bytes), a standing acceptance, a waiting
  writer's gate room, the suite bar's recovery (issue 64), `resume`'s progress lines (issue 68) and briefs for other
  runners.
- A landing that is held because the run was changed outside the tool runs the release check again about once a second until the person rules, with its place at the gate kept.
- With sends switched off, the configuration card says no channel is declared where it should say that sends are silenced.
- The line the watcher prints when it stops for the person says it sends again until they reply, even when no channel is declared or sends are switched off.
- Under a changed seal, a merge typed in a writer's tree in the same command that first switches that tree to the working branch is not held: the wall places the merge by the branch the tree was on before the command ran. A commit typed the same way is not held either.
- A merge onto the working branch is not held while the plan cannot be read: a commit in that state is refused by the gate, and nothing stands behind a merge.

### The landing numbers

`landing-report --rows` at 75af68957f0125798863157ee14b9c99958dbb26 on 2026-11-29T15:21:09Z:

```
landings: queue=74 hand=0 git=0 · ready-to-landed median=26.3m p75=71.4m max=423.5m · runs: green=249 red=23 none=0 discarded=44 red-then-green=0 run=690 reused=0 absent=0 · waited median=1020s · killed=39
T2 queue ready=2026-11-28T01:19:15Z landed=2026-11-28T01:48:03Z minutes=28.8 runs=6 waited=1385s wait=23.1 prove=5.6 rework=0.1 width=1
  shell-lint.test.sh green promised=55s actual=56s ratio=1.02
  one-reader.test.sh green promised=61s actual=61s ratio=1.00
  cmd-class.test.sh green promised=32s actual=9s ratio=0.28
  shell-lint.test.sh green promised=56s actual=119s ratio=2.12
  one-reader.test.sh green promised=61s actual=133s ratio=2.18
  cmd-class.test.sh green promised=31s actual=18s ratio=0.58
T1 queue ready=2026-11-28T02:04:37Z landed=2026-11-28T02:06:38Z minutes=2.0 runs=3 waited=24s wait=0.4 prove=1.0 rework=0.6 width=8
  shell-lint.test.sh green promised=55s actual=60s ratio=1.09
  framework.test.sh green promised=18s actual=7s ratio=0.39
  words.test.sh green promised=11s actual=23s ratio=2.09
T21 queue ready=2026-11-28T02:17:00Z landed=2026-11-28T02:18:24Z minutes=1.4 runs=1 waited=30s wait=0.5 prove=0.9 rework=0.0 width=1
  booked.test.sh green promised=47s actual=53s ratio=1.13
T29 queue ready=2026-11-28T02:27:37Z landed=2026-11-28T02:40:11Z minutes=12.6 runs=1 waited=108s wait=1.8 prove=9.9 rework=0.9 width=2
  notify.test.sh green promised=312s actual=590s ratio=1.89
T32 queue ready=2026-11-28T03:23:12Z landed=2026-11-28T03:36:52Z minutes=13.7 runs=4 waited=78s wait=1.3 prove=12.4 rework=0.0 width=2
  card.test.sh green promised=613s actual=740s ratio=1.21
  reader.test.sh green promised=170s actual=410s ratio=2.41
  words.test.sh green promised=124s actual=57s ratio=0.46
  render.test.sh green promised=211s actual=97s ratio=0.46
T31 queue ready=2026-11-28T04:31:25Z landed=2026-11-28T04:44:31Z minutes=13.1 runs=1 waited=589s wait=9.8 prove=3.3 rework=0.0 width=1
  session-start.test.sh green promised=288s actual=193s ratio=0.67
T51 queue ready=2026-11-28T04:45:01Z landed=2026-11-28T04:50:08Z minutes=5.1 runs=2 waited=76s wait=1.3 prove=3.9 rework=0.0 width=2
  one-reader.test.sh green promised=234s actual=212s ratio=0.91
  shell-lint.test.sh green promised=183s actual=220s ratio=1.20
T28 queue ready=2026-11-28T04:43:20Z landed=2026-11-28T05:42:05Z minutes=58.8 runs=3 waited=253s wait=4.2 prove=29.9 rework=24.6 width=3
  notify.test.sh green promised=387s actual=761s ratio=1.97
  card.test.sh green promised=572s actual=865s ratio=1.51
  cross-gate-agreement-1.test.sh green promised=67s actual=158s ratio=2.36
T30 queue ready=2026-11-28T05:37:38Z landed=2026-11-28T05:49:59Z minutes=12.3 runs=3 waited=273s wait=4.5 prove=4.2 rework=3.6 width=4
  units.test.sh green promised=437s actual=251s ratio=0.57
  words.test.sh green promised=38s actual=76s ratio=2.00
  decision-skill.test.sh green promised=2s actual=9s ratio=4.50
T27 queue ready=2026-11-28T05:09:59Z landed=2026-11-28T06:30:34Z minutes=80.6 runs=2 waited=2234s wait=37.2 prove=23.8 rework=19.6 width=1
  watch.test.sh green promised=1294s actual=852s ratio=0.66
  notify.test.sh green promised=761s actual=567s ratio=0.75
T5 queue ready=2026-11-28T06:15:45Z landed=2026-11-28T06:56:26Z minutes=40.7 runs=1 waited=1680s wait=28.0 prove=12.7 rework=0.0 width=5
  speed-counts.test.sh red promised=749s actual=760s ratio=1.01
T53 queue ready=2026-11-28T07:05:52Z landed=2026-11-28T07:41:56Z minutes=36.1 runs=5 waited=2033s wait=33.9 prove=2.2 rework=0.0 width=6
  shell-lint.test.sh discarded promised=113s actual=- ratio=-
  framework.test.sh discarded promised=18s actual=- ratio=-
  shell-lint.test.sh green promised=67s actual=57s ratio=0.85
  framework.test.sh green promised=18s actual=7s ratio=0.39
  words.test.sh green promised=63s actual=22s ratio=0.35
T18 queue ready=2026-11-28T06:11:42Z landed=2026-11-28T08:07:38Z minutes=115.9 runs=13 waited=3054s wait=50.9 prove=50.7 rework=14.3 width=4
  speed-counts.test.sh discarded promised=550s actual=- ratio=-
  run-seal.test.sh discarded promised=634s actual=- ratio=-
  log.test.sh discarded promised=9s actual=- ratio=-
  speed-counts.test.sh discarded promised=506s actual=- ratio=-
  run-seal.test.sh green promised=843s actual=429s ratio=0.51
  log.test.sh green promised=13s actual=10s ratio=0.77
  speed-counts.test.sh red promised=760s actual=910s ratio=1.20
  run-seal.test.sh green promised=470s actual=628s ratio=1.34
  log.test.sh green promised=11s actual=9s ratio=0.82
  speed-counts.test.sh red promised=990s actual=415s ratio=0.42
  run-seal.test.sh green promised=233s actual=504s ratio=2.16
  log.test.sh green promised=5s actual=7s ratio=1.40
  speed-counts.test.sh red promised=521s actual=1045s ratio=2.01
T3 queue ready=2026-11-28T06:44:43Z landed=2026-11-28T08:10:20Z minutes=85.6 runs=3 waited=4893s wait=81.5 prove=4.1 rework=0.0 width=2
  release-check.test.sh green promised=265s actual=108s ratio=0.41
  release-check.test.sh discarded promised=195s actual=- ratio=-
  release-check.test.sh green promised=266s actual=123s ratio=0.46
T34 queue ready=2026-11-28T07:20:51Z landed=2026-11-28T08:17:58Z minutes=57.1 runs=9 waited=3015s wait=50.2 prove=6.9 rework=0.0 width=4
  words.test.sh green promised=32s actual=23s ratio=0.72
  units.test.sh discarded promised=192s actual=- ratio=-
  decision-skill.test.sh green promised=5s actual=3s ratio=0.60
  units.test.sh discarded promised=303s actual=- ratio=-
  words.test.sh discarded promised=23s actual=- ratio=-
  units.test.sh discarded promised=303s actual=- ratio=-
  words.test.sh green promised=23s actual=50s ratio=2.17
  units.test.sh green promised=281s actual=372s ratio=1.32
  decision-skill.test.sh green promised=5s actual=2s ratio=0.40
T54 queue ready=2026-11-28T08:31:13Z landed=2026-11-28T08:36:51Z minutes=5.6 runs=4 waited=114s wait=1.9 prove=3.7 rework=0.0 width=2
  shell-lint.test.sh green promised=180s actual=103s ratio=0.57
  dispatch-preflight-3.test.sh green promised=54s actual=26s ratio=0.48
  doctor-version.test.sh green promised=223s actual=92s ratio=0.41
  protect-main.test.sh green promised=54s actual=17s ratio=0.31
T4 queue ready=2026-11-28T05:52:56Z landed=2026-11-28T09:10:05Z minutes=197.2 runs=2 waited=8251s wait=137.5 prove=8.0 rework=51.6 width=1
  release-check.test.sh green promised=296s actual=251s ratio=0.85
  release-check.test.sh green promised=173s actual=227s ratio=1.31
T52 queue ready=2026-11-28T07:32:19Z landed=2026-11-28T10:01:47Z minutes=149.5 runs=2 waited=7973s wait=132.9 prove=16.6 rework=0.0 width=6
  session-poker-5.test.sh green promised=626s actual=924s ratio=1.48
  shell-lint.test.sh green promised=112s actual=68s ratio=0.61
T57 queue ready=2026-11-28T09:51:46Z landed=2026-11-28T10:18:27Z minutes=26.7 runs=6 waited=1405s wait=23.4 prove=3.3 rework=0.0 width=5
  shell-lint.test.sh discarded promised=170s actual=- ratio=-
  framework.test.sh discarded promised=28s actual=- ratio=-
  words.test.sh discarded promised=86s actual=- ratio=-
  shell-lint.test.sh green promised=116s actual=107s ratio=0.92
  framework.test.sh green promised=28s actual=47s ratio=1.68
  words.test.sh green promised=50s actual=27s ratio=0.54
T50 queue ready=2026-11-28T09:58:06Z landed=2026-11-28T10:22:25Z minutes=24.3 runs=2 waited=1310s wait=21.8 prove=2.5 rework=0.0 width=1
  release-check.test.sh discarded promised=299s actual=- ratio=-
  release-check.test.sh green promised=560s actual=145s ratio=0.26
T19 queue ready=2026-11-28T10:01:27Z landed=2026-11-28T10:26:24Z minutes=24.9 runs=4 waited=1270s wait=21.2 prove=3.8 rework=0.0 width=4
  card.test.sh discarded promised=774s actual=- ratio=-
  run-seal.test.sh green promised=366s actual=209s ratio=0.57
  card.test.sh green promised=458s actual=203s ratio=0.44
  notify.test.sh green promised=411s actual=177s ratio=0.43
T22 queue ready=2026-11-28T07:34:18Z landed=2026-11-28T10:33:22Z minutes=179.1 runs=9 waited=4726s wait=78.8 prove=19.4 rework=80.9 width=6
  line-batch.test.sh green promised=31s actual=31s ratio=1.00
  session-poker-5.test.sh discarded promised=557s actual=- ratio=-
  gate.test.sh green promised=88s actual=160s ratio=1.82
  line-batch.test.sh green promised=28s actual=21s ratio=0.75
  session-poker-5.test.sh green promised=615s actual=509s ratio=0.83
  gate.test.sh red promised=106s actual=121s ratio=1.14
  line-batch.test.sh green promised=15s actual=12s ratio=0.80
  session-poker-5.test.sh green promised=283s actual=208s ratio=0.73
  gate.test.sh green promised=67s actual=40s ratio=0.60
T20 queue ready=2026-11-28T10:17:13Z landed=2026-11-28T10:36:37Z minutes=19.4 runs=2 waited=943s wait=15.7 prove=2.8 rework=0.8 width=7
  run-seal.test.sh green promised=105s actual=169s ratio=1.61
  bash-walls.test.sh green promised=66s actual=58s ratio=0.88
T55 queue ready=2026-11-28T10:05:12Z landed=2026-11-28T13:22:31Z minutes=197.3 runs=4 waited=11771s wait=196.2 prove=1.1 rework=0.0 width=8
  reader.test.sh green promised=144s actual=57s ratio=0.40
  brief-file.test.sh green promised=55s actual=52s ratio=0.95
  words.test.sh green promised=44s actual=22s ratio=0.50
  shell-lint.test.sh green promised=52s actual=66s ratio=1.27
T6 queue ready=2026-11-28T09:08:59Z landed=2026-11-28T13:52:46Z minutes=283.8 runs=2 waited=14847s wait=247.4 prove=36.3 rework=0.0 width=2
  speed-counts.test.sh red promised=931s actual=1463s ratio=1.57
  speed-counts.test.sh green promised=1023s actual=714s ratio=0.70
T56 queue ready=2026-11-28T10:13:09Z landed=2026-11-28T14:09:12Z minutes=236.1 runs=8 waited=1870s wait=31.2 prove=17.4 rework=187.4 width=4
  canonical-sdlc-governing-skill.test.sh green promised=86s actual=49s ratio=0.57
  run-seal.test.sh red promised=230s actual=175s ratio=0.76
  shell-lint.test.sh green promised=70s actual=57s ratio=0.81
  canonical-sdlc-governing-skill.test.sh discarded promised=117s actual=- ratio=-
  run-seal.test.sh discarded promised=327s actual=- ratio=-
  canonical-sdlc-governing-skill.test.sh green promised=82s actual=163s ratio=1.99
  run-seal.test.sh green promised=209s actual=735s ratio=3.52
  shell-lint.test.sh green promised=104s actual=120s ratio=1.15
T58 queue ready=2026-11-28T14:22:17Z landed=2026-11-28T14:35:41Z minutes=13.4 runs=2 waited=171s wait=2.9 prove=10.6 rework=0.0 width=2
  release-check.test.sh green promised=764s actual=627s ratio=0.82
  shell-lint.test.sh green promised=186s actual=157s ratio=0.84
T60 queue ready=2026-11-28T15:08:06Z landed=2026-11-28T15:29:55Z minutes=21.8 runs=3 waited=1254s wait=20.9 prove=0.9 rework=0.0 width=8
  shell-lint.test.sh green promised=151s actual=54s ratio=0.36
  framework.test.sh green promised=19s actual=7s ratio=0.37
  words.test.sh green promised=88s actual=19s ratio=0.22
T16 queue ready=2026-11-28T16:35:07Z landed=2026-11-28T16:39:56Z minutes=4.8 runs=1 waited=217s wait=3.6 prove=1.2 rework=0.0 width=1
  doctor-walls.test.sh green promised=203s actual=72s ratio=0.35
T9 queue ready=2026-11-28T15:50:56Z landed=2026-11-28T17:02:30Z minutes=71.6 runs=6 waited=1714s wait=28.6 prove=42.0 rework=1.0 width=3
  gate.test.sh green promised=212s actual=221s ratio=1.04
  speed-counts.test.sh green promised=946s actual=1170s ratio=1.24
  speed-ceiling.test.sh green promised=422s actual=532s ratio=1.26
  gate.test.sh green promised=169s actual=176s ratio=1.04
  speed-counts.test.sh green promised=799s actual=779s ratio=0.97
  speed-ceiling.test.sh green promised=355s actual=508s ratio=1.43
T7 queue ready=2026-11-28T16:37:11Z landed=2026-11-28T17:20:13Z minutes=43.0 runs=9 waited=1096s wait=18.3 prove=22.8 rework=2.0 width=2
  reader.test.sh discarded promised=99s actual=- ratio=-
  speed-counts.test.sh discarded promised=709s actual=- ratio=-
  speed-ceiling.test.sh discarded promised=296s actual=- ratio=-
  reader.test.sh discarded promised=144s actual=- ratio=-
  reader.test.sh green promised=151s actual=119s ratio=0.79
  speed-counts.test.sh discarded promised=830s actual=- ratio=-
  reader.test.sh green promised=81s actual=65s ratio=0.80
  speed-counts.test.sh green promised=818s actual=846s ratio=1.03
  speed-ceiling.test.sh green promised=386s actual=486s ratio=1.26
T59 queue ready=2026-11-28T17:46:53Z landed=2026-11-28T18:12:44Z minutes=25.9 runs=2 waited=125s wait=2.1 prove=23.8 rework=0.0 width=4
  close-replay.test.sh green promised=1448s actual=1418s ratio=0.98
  shell-lint.test.sh green promised=103s actual=149s ratio=1.45
T25 queue ready=2026-11-28T18:10:09Z landed=2026-11-28T18:16:55Z minutes=6.8 runs=1 waited=302s wait=5.0 prove=1.7 rework=0.0 width=3
  line-batch.test.sh green promised=59s actual=102s ratio=1.73
T35 queue ready=2026-11-28T18:44:52Z landed=2026-11-28T18:52:31Z minutes=7.7 runs=3 waited=357s wait=6.0 prove=1.7 rework=0.0 width=3
  words.test.sh green promised=52s actual=61s ratio=1.17
  render.test.sh green promised=77s actual=90s ratio=1.17
  brief-file.test.sh green promised=149s actual=96s ratio=0.64
T15 queue ready=2026-11-28T19:02:40Z landed=2026-11-28T19:29:37Z minutes=26.9 runs=3 waited=197s wait=3.3 prove=20.9 rework=2.8 width=1
  dispatch-preflight-5.test.sh green promised=303s actual=101s ratio=0.33
  speed-counts.test.sh green promised=860s actual=629s ratio=0.73
  speed-ceiling.test.sh green promised=398s actual=517s ratio=1.30
T64 queue ready=2026-11-28T19:07:49Z landed=2026-11-28T19:39:18Z minutes=31.5 runs=3 waited=1420s wait=23.7 prove=7.8 rework=0.0 width=3
  log.test.sh green promised=12s actual=17s ratio=1.42
  replay-bed.test.sh green promised=686s actual=446s ratio=0.65
  shell-lint.test.sh green promised=58s actual=67s ratio=1.16
T23 queue ready=2026-11-28T18:05:11Z landed=2026-11-28T19:54:17Z minutes=109.1 runs=2 waited=4372s wait=72.9 prove=6.4 rework=29.9 width=1
  line-batch.test.sh green promised=105s actual=225s ratio=2.14
  line-batch.test.sh green promised=142s actual=148s ratio=1.04
T8 queue ready=2026-11-28T19:10:54Z landed=2026-11-28T20:21:45Z minutes=70.8 runs=11 waited=2430s wait=40.5 prove=30.1 rework=0.2 width=5
  speed-counts.test.sh discarded promised=442s actual=- ratio=-
  speed-ceiling.test.sh discarded promised=344s actual=- ratio=-
  units.test.sh green promised=256s actual=385s ratio=1.50
  speed-counts.test.sh discarded promised=437s actual=- ratio=-
  speed-ceiling.test.sh green promised=399s actual=465s ratio=1.17
  units.test.sh green promised=193s actual=350s ratio=1.81
  speed-counts.test.sh green promised=315s actual=611s ratio=1.94
  speed-ceiling.test.sh green promised=229s actual=397s ratio=1.73
  units.test.sh green promised=385s actual=122s ratio=0.32
  speed-counts.test.sh green promised=272s actual=526s ratio=1.93
  speed-ceiling.test.sh green promised=496s actual=274s ratio=0.55
T14 queue ready=2026-11-28T19:13:50Z landed=2026-11-28T20:47:10Z minutes=93.3 runs=9 waited=4369s wait=72.8 prove=19.8 rework=0.7 width=5
  canonical-sdlc-evidence-gate.test.sh green promised=62s actual=40s ratio=0.65
  speed-counts.test.sh discarded promised=258s actual=- ratio=-
  speed-ceiling.test.sh discarded promised=471s actual=- ratio=-
  canonical-sdlc-evidence-gate.test.sh green promised=52s actual=105s ratio=2.02
  speed-counts.test.sh green promised=294s actual=551s ratio=1.87
  speed-ceiling.test.sh green promised=366s actual=313s ratio=0.86
  canonical-sdlc-evidence-gate.test.sh green promised=34s actual=84s ratio=2.47
  speed-counts.test.sh green promised=451s actual=427s ratio=0.95
  speed-ceiling.test.sh green promised=235s actual=219s ratio=0.93
T65 queue ready=2026-11-28T19:52:57Z landed=2026-11-28T20:50:38Z minutes=57.7 runs=3 waited=3323s wait=55.4 prove=2.3 rework=0.0 width=6
  shell-lint.test.sh red promised=50s actual=66s ratio=1.32
  framework.test.sh green promised=14s actual=9s ratio=0.64
  words.test.sh green promised=41s actual=32s ratio=0.78
T49 queue ready=2026-11-28T19:17:36Z landed=2026-11-28T21:15:42Z minutes=118.1 runs=12 waited=6205s wait=103.4 prove=14.0 rework=0.7 width=7
  reader.test.sh discarded promised=76s actual=- ratio=-
  reader.test.sh discarded promised=55s actual=- ratio=-
  reader.test.sh green promised=49s actual=47s ratio=0.96
  speed-counts.test.sh discarded promised=452s actual=- ratio=-
  speed-ceiling.test.sh green promised=365s actual=235s ratio=0.64
  reader.test.sh discarded promised=70s actual=- ratio=-
  speed-counts.test.sh discarded promised=631s actual=- ratio=-
  speed-ceiling.test.sh discarded promised=247s actual=- ratio=-
  speed-ceiling.test.sh discarded promised=188s actual=- ratio=-
  reader.test.sh green promised=45s actual=41s ratio=0.91
  speed-counts.test.sh green promised=383s actual=365s ratio=0.95
  speed-ceiling.test.sh green promised=139s actual=178s ratio=1.28
T10 queue ready=2026-11-28T20:26:21Z landed=2026-11-29T00:12:39Z minutes=226.3 runs=9 waited=12077s wait=201.3 prove=22.1 rework=3.0 width=3
  speed-counts.test.sh discarded promised=343s actual=- ratio=-
  binding.test.sh green promised=29s actual=62s ratio=2.14
  roster.test.sh green promised=4s actual=5s ratio=1.25
  speed-counts.test.sh green promised=399s actual=631s ratio=1.58
  speed-ceiling.test.sh green promised=203s actual=250s ratio=1.23
  binding.test.sh green promised=58s actual=43s ratio=0.74
  roster.test.sh green promised=6s actual=7s ratio=1.17
  speed-counts.test.sh green promised=768s actual=617s ratio=0.80
  speed-ceiling.test.sh green promised=316s actual=295s ratio=0.93
T62 queue ready=2026-11-28T20:38:48Z landed=2026-11-29T00:19:00Z minutes=220.2 runs=8 waited=2050s wait=34.2 prove=7.8 rework=178.2 width=4
  shell-lint.test.sh green promised=88s actual=75s ratio=0.85
  one-reader.test.sh green promised=137s actual=87s ratio=0.64
  gate.test.sh discarded promised=94s actual=- ratio=-
  shell-lint.test.sh red promised=88s actual=87s ratio=0.99
  one-reader.test.sh red promised=83s actual=88s ratio=1.06
  gate.test.sh green promised=69s actual=100s ratio=1.45
  cmd-class.test.sh green promised=12s actual=13s ratio=1.08
  resources.test.sh green promised=5s actual=11s ratio=2.20
T67 queue ready=2026-11-28T23:49:45Z landed=2026-11-29T00:28:35Z minutes=38.8 runs=4 waited=1850s wait=30.8 prove=8.0 rework=0.0 width=6
  log.test.sh discarded promised=15s actual=- ratio=-
  log.test.sh green promised=9s actual=11s ratio=1.22
  replay-bed.test.sh green promised=244s actual=469s ratio=1.92
  shell-lint.test.sh red promised=38s actual=76s ratio=2.00
T61 queue ready=2026-11-29T00:08:13Z landed=2026-11-29T01:00:08Z minutes=51.9 runs=1 waited=3021s wait=50.4 prove=1.6 rework=0.0 width=4
  shell-lint.test.sh red promised=69s actual=93s ratio=1.35
T70 queue ready=2026-11-29T00:38:03Z landed=2026-11-29T01:06:36Z minutes=28.6 runs=3 waited=1587s wait=26.4 prove=2.1 rework=0.0 width=1
  shell-lint.test.sh red promised=93s actual=75s ratio=0.81
  framework.test.sh green promised=9s actual=10s ratio=1.11
  words.test.sh green promised=32s actual=37s ratio=1.16
T69 queue ready=2026-11-29T00:39:08Z landed=2026-11-29T01:11:43Z minutes=32.6 runs=4 waited=1797s wait=29.9 prove=2.6 rework=0.0 width=1
  shell-lint.test.sh discarded promised=70s actual=- ratio=-
  shell-lint.test.sh red promised=72s actual=73s ratio=1.01
  framework.test.sh green promised=10s actual=11s ratio=1.10
  words.test.sh green promised=37s actual=36s ratio=0.97
T48 queue ready=2026-11-28T20:08:04Z landed=2026-11-29T01:29:42Z minutes=321.6 runs=4 waited=6632s wait=110.5 prove=24.9 rework=186.2 width=3
  speed-counts.test.sh green promised=263s actual=540s ratio=2.05
  speed-ceiling.test.sh green promised=169s actual=224s ratio=1.33
  speed-counts.test.sh green promised=714s actual=949s ratio=1.33
  speed-ceiling.test.sh green promised=261s actual=305s ratio=1.17
T26 queue ready=2026-11-29T01:18:17Z landed=2026-11-29T02:35:56Z minutes=77.7 runs=4 waited=4344s wait=72.4 prove=4.7 rework=0.6 width=6
  line-batch.test.sh green promised=98s actual=83s ratio=0.85
  shell-lint.test.sh red promised=87s actual=65s ratio=0.75
  line-batch.test.sh green promised=42s actual=119s ratio=2.83
  shell-lint.test.sh red promised=124s actual=112s ratio=0.90
T68 queue ready=2026-11-29T01:54:17Z landed=2026-11-29T02:39:02Z minutes=44.8 runs=4 waited=2132s wait=35.5 prove=9.2 rework=0.0 width=2
  proof-at-head.test.sh green promised=308s actual=408s ratio=1.32
  shell-lint.test.sh green promised=149s actual=218s ratio=1.46
  proof-at-head.test.sh green promised=408s actual=142s ratio=0.35
  shell-lint.test.sh green promised=218s actual=70s ratio=0.32
T12 queue ready=2026-11-28T19:47:48Z landed=2026-11-29T02:51:17Z minutes=423.5 runs=10 waited=8640s wait=144.0 prove=23.4 rework=256.1 width=4
  time.test.sh discarded promised=6s actual=- ratio=-
  speed-counts.test.sh discarded promised=364s actual=- ratio=-
  speed-ceiling.test.sh discarded promised=294s actual=- ratio=-
  sitrep.test.sh green promised=582s actual=736s ratio=1.26
  time.test.sh green promised=9s actual=19s ratio=2.11
  speed-counts.test.sh green promised=344s actual=535s ratio=1.56
  speed-ceiling.test.sh red promised=224s actual=230s ratio=1.03
  time.test.sh green promised=25s actual=9s ratio=0.36
  speed-counts.test.sh green promised=1038s actual=653s ratio=0.63
  speed-ceiling.test.sh green promised=309s actual=242s ratio=0.78
T63 queue ready=2026-11-29T02:30:16Z landed=2026-11-29T03:16:51Z minutes=46.6 runs=8 waited=1437s wait=23.9 prove=5.1 rework=17.5 width=3
  shell-lint.test.sh red promised=63s actual=76s ratio=1.21
  one-reader.test.sh red promised=74s actual=83s ratio=1.12
  roster.test.sh green promised=9s actual=6s ratio=0.67
  units.test.sh discarded promised=137s actual=- ratio=-
  shell-lint.test.sh red promised=60s actual=69s ratio=1.15
  one-reader.test.sh red promised=72s actual=78s ratio=1.08
  roster.test.sh green promised=7s actual=6s ratio=0.86
  units.test.sh red promised=130s actual=139s ratio=1.07
T71 queue ready=2026-11-29T03:49:37Z landed=2026-11-29T03:52:07Z minutes=2.5 runs=3 waited=40s wait=0.7 prove=1.8 rework=0.0 width=5
  units.test.sh green promised=113s actual=108s ratio=0.96
  roster.test.sh green promised=2s actual=3s ratio=1.50
  shell-lint.test.sh red promised=68s actual=60s ratio=0.88
T11 queue ready=2026-11-29T00:28:04Z landed=2026-11-29T04:02:14Z minutes=214.2 runs=3 waited=1806s wait=30.1 prove=9.4 rework=174.7 width=4
  watch.test.sh green promised=506s actual=558s ratio=1.10
  speed-counts.test.sh green promised=430s actual=560s ratio=1.30
  speed-ceiling.test.sh green promised=193s actual=225s ratio=1.17
T24 queue ready=2026-11-29T04:45:19Z landed=2026-11-29T04:51:03Z minutes=5.7 runs=3 waited=47s wait=0.8 prove=5.0 rework=0.0 width=6
  line-batch.test.sh green promised=62s actual=81s ratio=1.31
  landing-line-2.test.sh green promised=229s actual=294s ratio=1.28
  reader.test.sh green promised=51s actual=47s ratio=0.92
T66 queue ready=2026-11-29T05:26:38Z landed=2026-11-29T05:35:49Z minutes=9.2 runs=3 waited=42s wait=0.7 prove=8.5 rework=0.0 width=6
  canonical-sdlc-evidence-gate.test.sh green promised=26s actual=73s ratio=2.81
  speed-counts.test.sh green promised=393s actual=506s ratio=1.29
  speed-ceiling.test.sh green promised=109s actual=213s ratio=1.95
T13 queue ready=2026-11-29T05:30:54Z landed=2026-11-29T05:58:18Z minutes=27.4 runs=3 waited=351s wait=5.8 prove=8.6 rework=12.9 width=6
  speed-counts.test.sh green promised=490s actual=515s ratio=1.05
  speed-ceiling.test.sh green promised=159s actual=205s ratio=1.29
  session-poker-3.test.sh green promised=190s actual=254s ratio=1.34
T73 queue ready=2026-11-29T06:16:28Z landed=2026-11-29T06:21:04Z minutes=4.6 runs=2 waited=56s wait=0.9 prove=3.7 rework=0.0 width=5
  run-seal.test.sh green promised=178s actual=219s ratio=1.23
  shell-lint.test.sh green promised=47s actual=62s ratio=1.32
T17 queue ready=2026-11-29T06:36:46Z landed=2026-11-29T06:46:21Z minutes=9.6 runs=2 waited=51s wait=0.8 prove=8.7 rework=0.0 width=6
  speed-counts.test.sh green promised=261s actual=523s ratio=2.00
  speed-ceiling.test.sh green promised=109s actual=236s ratio=2.17
T72 queue ready=2026-11-29T07:00:34Z landed=2026-11-29T07:04:24Z minutes=3.8 runs=4 waited=46s wait=0.8 prove=3.1 rework=0.0 width=8
  bash-walls-egd.test.sh green promised=50s actual=109s ratio=2.18
  reader.test.sh green promised=27s actual=64s ratio=2.37
  speed-ceiling.test.sh green promised=219s actual=182s ratio=0.83
  shell-lint.test.sh green promised=32s actual=70s ratio=2.19
T74 queue ready=2026-11-29T08:07:48Z landed=2026-11-29T08:09:31Z minutes=1.7 runs=3 waited=40s wait=0.7 prove=1.1 rework=0.0 width=4
  shell-lint.test.sh green promised=70s actual=62s ratio=0.89
  framework.test.sh green promised=7s actual=9s ratio=1.29
  words.test.sh green promised=23s actual=29s ratio=1.26
T33 queue ready=2026-11-29T08:21:56Z landed=2026-11-29T08:27:46Z minutes=5.8 runs=2 waited=44s wait=0.7 prove=5.1 rework=0.0 width=4
  landing-line-2.test.sh green promised=296s actual=305s ratio=1.03
  words.test.sh green promised=29s actual=33s ratio=1.14
T77 queue ready=2026-11-29T08:35:08Z landed=2026-11-29T08:37:58Z minutes=2.8 runs=4 waited=43s wait=0.7 prove=2.1 rework=0.0 width=4
  gate.test.sh green promised=84s actual=57s ratio=0.68
  runner-width.test.sh green promised=53s actual=24s ratio=0.45
  stop.test.sh green promised=311s actual=121s ratio=0.39
  shell-lint.test.sh green promised=63s actual=62s ratio=0.98
T36 queue ready=2026-11-29T08:44:53Z landed=2026-11-29T08:56:30Z minutes=11.6 runs=6 waited=72s wait=1.2 prove=10.4 rework=0.0 width=6
  refuse.test.sh green promised=24s actual=37s ratio=1.54
  one-reader.test.sh green promised=70s actual=124s ratio=1.77
  spawn-worktree.test.sh green promised=88s actual=197s ratio=2.24
  shell-lint.test.sh green promised=56s actual=76s ratio=1.36
  speed-counts.test.sh green promised=497s actual=621s ratio=1.25
  speed-ceiling.test.sh green promised=236s actual=249s ratio=1.06
T76 queue ready=2026-11-29T08:51:52Z landed=2026-11-29T09:07:39Z minutes=15.8 runs=4 waited=321s wait=5.3 prove=10.4 rework=0.0 width=5
  doctor-version.test.sh green promised=80s actual=96s ratio=1.20
  rehearsal-failed-review.test.sh green promised=626s actual=624s ratio=1.00
  rehearsal-release-waiting.test.sh green promised=735s actual=612s ratio=0.83
  shell-lint.test.sh green promised=70s actual=68s ratio=0.97
T75 queue ready=2026-11-29T09:08:24Z landed=2026-11-29T09:09:59Z minutes=1.6 runs=3 waited=37s wait=0.6 prove=1.0 rework=0.0 width=6
  inbox.test.sh green promised=25s actual=31s ratio=1.24
  brief-file.test.sh green promised=26s actual=38s ratio=1.46
  shell-lint.test.sh green promised=38s actual=56s ratio=1.47
T78 queue ready=2026-11-29T09:13:22Z landed=2026-11-29T09:17:12Z minutes=3.8 runs=3 waited=46s wait=0.8 prove=3.1 rework=0.0 width=8
  gate.test.sh green promised=39s actual=59s ratio=1.51
  speed-ceiling.test.sh green promised=119s actual=181s ratio=1.52
  shell-lint.test.sh green promised=34s actual=66s ratio=1.94
T37 queue ready=2026-11-29T09:35:59Z landed=2026-11-29T09:42:25Z minutes=6.4 runs=10 waited=146s wait=2.4 prove=4.0 rework=0.0 width=7
  release-check.test.sh green promised=222s actual=117s ratio=0.53
  name-scan.test.sh green promised=52s actual=74s ratio=1.42
  render.test.sh green promised=45s actual=39s ratio=0.87
  doctor-version.test.sh green promised=41s actual=65s ratio=1.59
  commands.test.sh green promised=9s actual=5s ratio=0.56
  release-check.test.sh green promised=212s actual=119s ratio=0.56
  name-scan.test.sh green promised=83s actual=74s ratio=0.89
  render.test.sh green promised=49s actual=40s ratio=0.82
  doctor-version.test.sh green promised=48s actual=67s ratio=1.40
  commands.test.sh green promised=9s actual=6s ratio=0.67
T79 queue ready=2026-11-29T11:38:01Z landed=2026-11-29T11:42:05Z minutes=4.1 runs=4 waited=35s wait=0.6 prove=3.5 rework=0.0 width=7
  session-poker-3.test.sh green promised=181s actual=208s ratio=1.15
  shell-lint.test.sh green promised=66s actual=58s ratio=0.88
  one-reader.test.sh green promised=49s actual=67s ratio=1.37
  release-check.test.sh green promised=119s actual=117s ratio=0.98
T81 queue ready=2026-11-29T12:24:32Z landed=2026-11-29T12:27:11Z minutes=2.6 runs=4 waited=36s wait=0.6 prove=2.0 rework=0.0 width=6
  words.test.sh green promised=25s actual=27s ratio=1.08
  render.test.sh green promised=40s actual=41s ratio=1.02
  shell-lint.test.sh green promised=59s actual=58s ratio=0.98
  release-check.test.sh green promised=118s actual=121s ratio=1.03
T80 queue ready=2026-11-29T12:43:59Z landed=2026-11-29T12:47:41Z minutes=3.7 runs=4 waited=34s wait=0.6 prove=3.1 rework=0.0 width=8
  dispatch-preflight-5.test.sh green promised=28s actual=57s ratio=2.04
  run-seal.test.sh green promised=97s actual=186s ratio=1.92
  shell-lint.test.sh green promised=29s actual=56s ratio=1.93
  release-check.test.sh green promised=61s actual=116s ratio=1.90
T82 queue ready=2026-11-29T14:01:36Z landed=2026-11-29T14:15:39Z minutes=14.1 runs=10 waited=387s wait=6.5 prove=7.6 rework=0.0 width=8
  run-seal.test.sh green promised=141s actual=219s ratio=1.55
  bash-walls.test.sh green promised=48s actual=87s ratio=1.81
  speed-ceiling.test.sh green promised=154s actual=180s ratio=1.17
  shell-lint.test.sh green promised=45s actual=71s ratio=1.58
  release-check.test.sh green promised=74s actual=150s ratio=2.03
  run-seal.test.sh green promised=219s actual=235s ratio=1.07
  bash-walls.test.sh green promised=67s actual=96s ratio=1.43
  speed-ceiling.test.sh green promised=180s actual=194s ratio=1.08
  shell-lint.test.sh green promised=71s actual=81s ratio=1.14
  release-check.test.sh green promised=150s actual=165s ratio=1.10
T45 queue ready=2026-11-29T14:34:49Z landed=2026-11-29T14:37:25Z minutes=2.6 runs=3 waited=39s wait=0.7 prove=1.9 rework=0.0 width=8
  render.test.sh green promised=23s actual=37s ratio=1.61
  shell-lint.test.sh green promised=43s actual=53s ratio=1.23
  release-check.test.sh green promised=108s actual=115s ratio=1.06
T83 queue ready=2026-11-29T14:55:12Z landed=2026-11-29T14:57:44Z minutes=2.5 runs=2 waited=37s wait=0.6 prove=1.9 rework=0.0 width=8
  shell-lint.test.sh green promised=62s actual=54s ratio=0.87
  release-check.test.sh green promised=123s actual=114s ratio=0.93
```

## 2.3.0 — 2026-11-27

This release gives each rule, key and read of the tool one home, and makes a command's exit say whether the command did
its work, not what it found. The copies went, and the tree grew. The 32 rows that carried the prune rule removed 27,074
non-whitespace characters of code against a target of 25,000, by the release check's own count. 24,921 of that is one
sweep, the loader (six rows); the other 26 rows together removed 2,153. Four of the seven families of the prune added code,
because a new home, its header and the reasons beside it cost more than the copies they replaced. Over the whole release
the tree is larger than 2.2.0's. `bash tests/lib/release-check.sh --count <rev>` prints tests, then code: `5369032 4433936`
at `v2.2.0` and `5558931 4473465` at `24ce9a53`, the head this entry was last trued at. That is 39,529 more characters of
code and 189,899 more of tests. The code growth sits in rows that were not prune rows, and no sum of them by row was taken. The
release makes no command faster. It is a minor release: the plan format stays at `canonical_sdlc_version: 15`, and a run
begun under 2.2.0 continues under 2.3.0.

The prune by family, in characters of code (a minus is code removed, a plus is code added), with the change in tests beside it:

| family | rows | code | tests |
|---|---|---|---|
| the loader sweep | 6 | −24,921 | +1,800 |
| records, the roster, the patrol | 8 | −10,143 | +3,262 |
| walls, the plan header, kinds | 5 | −1,094 | +12,256 |
| proofs and the kept answer | 3 | +405 | +2,054 |
| time | 4 | +2,932 | +4,900 |
| kinds, keys and lists | 3 | +3,365 | +9,399 |
| small copies and names | 3 | +2,382 | +15,362 |
| all 32 prune rows | 32 | −27,074 | +49,033 |

Tests grew in every family: the rows added agreement checks, plants and mutants, and lost none.

**What you do when you upgrade.**
- **Update the plugin and restart Claude Code with no agent out.** A session reads its hooks and pages when it starts, so
  one that was running at the upgrade keeps the 2.2.0 hooks and pages. The working principles are unchanged, so setup has
  no span of your instructions file to replace.
- **A script that tests one of these exits breaks at the upgrade.** Each command below answered a question the caller had
  asked, and exited non-zero to say "not yet" or "no". It now exits 0 and says the answer in its output. The codes the
  tool keeps inside its own records (a stamped 75, the closing line's `exit 1`) are unchanged: only the command's exit
  moved. Read the printed answer, as the last column says.

  | command | when | exit in 2.2.0 | exit now | what a caller reads instead |
  |---|---|---|---|---|
  | `spawn-worktree.sh ready` | the landing waits (`WAITING`), or another landing holds the lock (`BUSY`) | 75 | 0 | the first word of the line: `LANDED <row> <commit>`, `WAITING` or `BUSY`; run the same command again on the last two |
  | `tests/run.sh`, the suite door | the gate admitted nothing, so no suite ran | 75 | 0 | its printed refusal, and the line it appends to the file named by `BIONIC_NOT_ADMITTED` when that variable is set |
  | `booked.sh` | the gate did not admit the wrapped command, so it ran nothing | 75 | 0 | the same note; the shim's own record still stamps `rc=75` |
  | `session-poker.sh regression-run` | the gate did not admit the whole run | 75 | 0 | the same note |
  | `session-poker.sh current <N> --check` | the step would refuse | 1 | 0 | its first line, the verdict words; the lines under it say why |
  | `session-poker.sh judge <N>…` | a step would refuse | 1 | 0 | the closing line `judged <N> exit 1`, whose code is unchanged |
  | `session-poker.sh tick` | the decision is NOTIFY | 1 | 0 | the `decision=NOTIFY` line and the lines above it |
  | `card.sh early <plan>` | the release approval card may not render yet | 1 | 0 | the stderr line that starts `CARD-EARLY — `; a card that cannot load or read its context still exits 1 |
  | `session-poker.sh release-approval` | asked too early | 1 | 0 | the same `CARD-EARLY — ` line |
  | `close-out.sh <plan> run` | held because the working branch is not merged yet | 2 | 0 | its last line; a request closed unmerged, a merge that cannot be read and every other hold still exit 2 |

  An advance that is not checked (`current <N>` with no `--check`) and a refusal of a wrong call keep their codes: a
  refusal stays red because something was wrong. The watcher's wake keeps its code, the one the platform wakes a session
  on. The entries below this one still carry the old wording where they gave a code; they are left as they were written.
- **A run meant to fail is written `BIONIC_EXPECT=red tests/run.sh --only <suite>.test.sh`.** A run led by that word
  exits 0 when its suite fails and 1 when its suite passes, and says which on one stderr line.
- **A call may carry one `ruling-ack`.** A call that holds one is taken, whether it follows a `cd` guard, is joined or
  piped, or sits inside a `bash -c` string. A call that holds two is refused, naming how many.
- **Plans and specs are written with the new words, and the old ones still read.** The table is `## Test design`, with the
  columns `Test type` and `Test`. A page written as `## Eval design` with `Eval type` and `Eval` reads as before, and its
  criterion sums do not move. The Step 2 card is headed `Test design`; its view word is `tests` (`card.sh step2 <spec> tests
  <REQ>`, where it was `evals`) and its batch kind is `test-design`. The Step 3 card no longer offers `show evals`, which
  had no view behind it. A script that reads the card's old words, or the refusals that named the Eval design, sees the new ones.
- **The situation report's fact sheet has one more key,** `waste.failed-commands`, before `waste.waiting-on-you`, and the
  scorecard's `waste:` line ends with the same count.
- **A script that parses a row's brief sees one more label,** `Lands-by:`, and each `Reviewed range` line ends with
  `(scope: piece)` or `(scope: whole)`.

### What shipped

**The build is checked on the way.**
- A plan marks a row with the tag ` · point` in its task cell, and the rows its deps name are the rows it waits on.
  `regression-run --point <row>` runs every suite at the head the point stands at; `proof-add point <log>` records it; the
  tick starts a ready point and lands it on its proof. A plan with no point reads as it did. This run had two points: the
  first ran 136 suites green and 2 red, the second 129 green and 11 red, and each red suite became a fix row before the
  build went on. The whole run after the last build row, at `5074682017bb`, ran 142 suites, all green.
- The landing bar is judged as if the machine were quiet (`LINE_BAR_LOAD=0`), so a suite gets the same verdict at any load,
  and the row's brief and its landing read that one answer.
- A row's birth line, brief and landing name the same suites: one reader, `poker_row_suites`. The birth of a row born of
  findings no longer says it lands on none while its brief names suites.

**One home for each thing.**
- The loader has one function, `bionic_need <lib> <marker>`. The libraries, scripts and hooks that copied a load-once guard
  or a lookup of the library's folder call it, and it finds its own folder with builtins, so it works with only `bash` on
  the path. The eight-line stub each hook opens with stays, since it runs before any library, and a test holds the copies
  equal. This is the 24,921 characters above.
- Time has one home: four functions in the time library (`time_now`, `file_mtime`, `iso_now`, `epoch_iso`). `time_now`
  follows the clock a test pins, and the code that should follow that clock calls it. Three `now_epoch` copies and a few
  inline `date +%s` reads stay on purpose, because they must read the real clock even when a test pins it.
- One reader each for: a field by key, the roster's path, a proof line, a plan's header, the git common directory, whether a
  session is judged (`bionic_judged`), a session's seal, the triple's intents, rigors and scales, the kinds and the roles
  of a task row (`UNITS_KINDS`), a pull request's two ask keys, the gate's small copies, a handoff file, and small helpers.
  Two lists that were copied, the situation report's measured keys and the debt kinds, are derived from their source.
- A name the tool makes comes from `bionic_new` or `bionic_id`: the eleven `$RANDOM` sites and 44 lines that joined a
  process number to a name. Two sibling subshells under bash 3.2 draw different names.
- A kept answer is served only to a process whose libraries in that answer's key sum the same as those of the process
  that kept it. A derived answer is keyed by the eighteen libraries its derivations reach, and a test measures that reach
  from the code and is red while the key's list differs from it. The held facts and a step's kept place are keyed by the
  reader's five libraries, `fields.sh` among them, and the place by the proof library as well; a test is red while a
  library that the reader functions they run reach is missing from that list.
- Test suites borrow no function out of another suite's file: the builders live in libraries under `tests/lib` that both
  load. Six pairs that cannot be merged (a page against code) are held equal by a test, and so are the kept copies: the
  loader stub each hook opens with, and the remover's copies.
- The one-reader check has twelve counts, and each refuses: parsers, plan writers, shared types, hook refusals, loader
  copies, unheard folds, names, load guards, git homes, field readers, writers of the log with no kind, and homes. Each reads
  zero in this tree, with the kept copies named. The release check runs it at every landing, and the landing's lint names
  the home when a changed file holds a copy. The register's 54 earlier lines are burned; the review of the whole added
  three, named under Known limits.

**A failed command means something is wrong.**
- The ordinary answers above exit 0. The dispatch page, the survival text and the six role files name no code for an
  answer that exits 0. They teach `BIONIC_EXPECT=red` for a run meant to fail, and that a check which expects no match ends
  with `|| true`. The eight reason clauses a row of this release cut from the dispatch page, the survival text and the
  role files are back word for word, and the set of pages every session loads is 739 bytes larger than 2.2.0's.
- The scorecard counts the failed commands of the run's sessions by kind: refusal, killed, meant-to-fail, red-suite,
  ordinary, check, not-run, other. One table, `SITREP_RED_TABLE` in the situation report's code, classes them, and the first
  matching row wins; it reads the exit, the command's text and the output. On this run's own sessions it counted 304
  failed commands: refusal 75, killed 6, meant-to-fail 0, red-suite 96, ordinary 23, check 27, not-run 11, other 66. It
  makes one pass over the sessions' transcripts and the agents' transcripts: about 3.0 s over 138 transcripts, 213 MB, so
  the situation report and the scorecard are that much slower (the scorecard took 5.7 s before and 8.7 s with it), and the
  cost grows with the transcripts. The pass is not cached.
- An acknowledgement of a ruling, made as the ruling's own text tells the writer, is taken the first time.

**The run needs fewer hands.**
- The tick names a writer that has met its record and committed past the working head with no landing, once for each tree
  head, with the command to land. Its reconcile line names the row added, wherever it sits in the table.
- A writer's brief gives the landing command with its script, `bash <plugin-root>/scripts/spawn-worktree.sh ready --within
  <seconds>`.
- A reply typed after a card was drawn is taken even inside a longer message, a quote's line breaks are folded, and an
  approval is asked again at the instant of its open round.
- A session logged in only by `CLAUDE_CODE_OAUTH_TOKEN` passes the dispatch wall's login check. The token is counted by
  presence and never read, printed or recorded.
- A sealed run asks the person for a plain message, and says the verb is run by the agent with the person's words.
- Registering a review that defers a finding with no sentence says so then, with the `finding-move … stated` command to
  type. The registration still passes and no ask is opened. A landing that leaves the entry as it was is told of a missing
  sentence or missing landing numbers as a note and passes; the landing that writes the entry is judged in full.
- The close lands a close row only once its record stands, and leaves the continuation to a writer whose launch was taken
  back. The close's check now reads the run's log six times where it read five.
- A landing that stalls on a suite with no summary line names the line it reads. The hand-holds line of a run with no
  delivery says the run's log holds none.
- The pages teach today's verbs: the dispatch page and the Step 4 page name `start`, the dispatch page teaches the rule
  verb's `--files+` and `--suites+` and `check-from`, and the Step 7 page says a carried finding's sentence is stated before
  the release card.
- A deterministic check is a test, and an eval is a test of a model: the tool's cards, refusals and
  reports say test, the pages define both words once, and the fixtures write the new words. The Step 2 card's counts each
  start under the label of the type they count.

**Repairs that landed with it.** A proof log that holds a byte that is not a character no longer hides its failed suites from
the readers in a UTF-8 locale. Several suite checks that bounded a wait by a stopwatch now wait for the event they read, on
a slow machine or a busy one. Two records of the tests are trued: the census cites only rows its suites hold, and the release
check's suite no longer prints an error and passes.

### The reviews

Rendered from the plan's review and waiver lines, in the order they were registered.

- adversarial review, whole: flag at 50746820 by T68, 2026-11-27T18:42:45Z (`critic-adversarial.md`)
- structure review, whole: flag at 50746820 by T68, 2026-11-27T18:42:48Z (`critic-structure.md`)
- evidence review, whole: fail at 50746820 by T67, 2026-11-27T18:50:06Z (`auditor-evidence.md`)
- adversarial review, piece: flag at c0ecca8c by T68-r2, 2026-11-27T20:52:07Z (`critic-adversarial-r2.md`)
- structure review, piece: flag at c0ecca8c by T68-r2, 2026-11-27T20:52:20Z (`critic-structure-r2.md`)
- adversarial review, piece: flag at c9cf4301 by T68-r3, 2026-11-27T22:08:56Z (`critic-adversarial-r3.md`)
- structure review, piece: flag at c9cf4301 by T68-r3, 2026-11-27T22:09:09Z (`critic-structure-r3.md`)
- evidence review, piece: fail at c9cf4301 by T67-r2, 2026-11-27T22:13:12Z (`auditor-evidence-r2.md`)
- evidence review, piece: pass at b9c4f1c3 by T67-r3, 2026-11-27T23:13:28Z (`auditor-evidence-r3.md`)

### Known limits

Stated first because they are what this release leaves on purpose.
- **The prune's 25,000 is met by one sweep.** Outside the loader sweep the prune rows removed 2,153 characters. Counted over
  38 rows (the 32 and six more that moved code on purpose), the prune removed 17,460, which is 7,540 short of 25,000. The tree as a whole is
  39,529 characters of code larger than 2.2.0's. The requirement that the code be 25,000 characters smaller is not met in
  its plain sense. The person waived it for this release (D31, 2026-11-27), and the next wave opens with a target on the
  size of the whole codebase.
- **Seven commands are still over the 10-second bound, as 2.2.0 recorded them.** No record of this run times them again. The
  failed-command count adds about 3.0 s to the situation report, which was already one of the seven (11.63 s in 2.2.0), and
  to the scorecard.
- The landing line can report a pass's width one core too high. One cause found: a runner that has called the gate's end and
  not yet written its result is counted by the gate as ended and by the drain as running, so an ask made then counts it
  twice. It moves only the line's `width=` field; every runner is still admitted.
- A row's landing suites run three times and no run is reused (issue 70).
- The library's field cleaner drops what follows a byte that is not valid UTF-8.
- The failed-command classifier reads text. A compound command is read by its last segment; a run of a workspace file by
  `bash` lands in other; a failing-first run typed without the meant-to-fail word counts as a red suite. A session with no
  loaded-state file is not counted.
- The shell has two readers of a field by key in the fields library, `line_value` and `line_field`, which read a line
  differently; the copy check names `line_value` as the home while the library names `line_field`, and no test holds the
  two equal.
- The English list has its home in `english.sh`, and one inline copy stands beside it in the poker's plan part, which
  prints "a, b, c and N more" where the home prints "a, b and c".
- A project that stands anywhere under a `.bionic` folder cannot be written by a dispatched writer.
- The key that a kept fold of the run's log is served under leaves out the proof library, so a copy of the tool whose proof library differs can be served another copy's kept findings until the log is next appended; no gate reads that kept file.
- In a fresh project, the first session cannot record an approval until Claude Code is restarted, because the session
  writes its load record only when `.bionic/tmp/` exists at its start, and the refusal names a missing transcript where
  the load record is what is missing.
- `ready` runs each suite by its path (`bash tests/<suite>`), not through the project's door (`tests/run.sh --only`), so
  a suite whose end line comes only from the door stalls the landing (`STALLED`, exit 70) although it is green through
  the door.
- The copy check searches by shape for 8 of the 54 concepts that have one home; a copy of any of the other 46 is
  found only by a review. The close's hand-spelt instant, which the audit found that way, now calls the time library's
  `iso_now`, and the instant is one of the eight shapes the check searches.
- For nine of the release's criteria the first failing run was proved by reading the tests and not from a saved log,
  because the logs were lost with two scratch folders when the machine was restarted.
- Not in this release, and tentative for 2.4.0: the watcher's two issues (58 and 59, with an outside check that a run is
  alive), the cache's two edges (the tick's own whole run and a project's regression command), and Code Mode (issue 60).

What this release changed in the limits of 2.2.0, which stand as 2.2.0's entry wrote them except where this says.
- Gone: a writer that has written its record and committed but not landed is named by a line of the tick; a brief names the
  landing script; a session logged in only by `CLAUDE_CODE_OAUTH_TOKEN` can dispatch; a sealed run no longer tells the person
  to type a command behind `!` that is refused when typed; a landing that stalls on a missing summary line names the line;
  the dispatch page teaches `start`; a derived answer is keyed by the code that derives it.
- Every other 2.2.0 limit was not read again against this release's code and stands as 2.2.0 wrote it.

### The landing numbers

`landing-report --rows` at 48ce42c8a04d71b04d3d00a91b1fe2fe7d4919a0 on 2026-11-28T01:37:28Z:

```
landings: queue=92 hand=0 git=0 · ready-to-landed median=35.1m p75=152.9m max=4545.1m · runs: green=579 red=29 none=2 discarded=95 red-then-green=0 run=1374 reused=0 absent=0 · waited median=1217s · killed=25
T1 queue ready=2026-11-22T20:09:40Z landed=2026-11-22T20:34:36Z minutes=24.9 runs=6 waited=992s wait=16.5 prove=8.4 rework=0.0 width=1
  units.test.sh green promised=78s actual=81s ratio=1.04
  reader.test.sh green promised=43s actual=47s ratio=1.09
  session-poker-5.test.sh green promised=244s actual=239s ratio=0.98
  bash-walls.test.sh green promised=73s actual=68s ratio=0.93
  render.test.sh green promised=17s actual=18s ratio=1.06
  shell-lint.test.sh green promised=49s actual=47s ratio=0.96
T11 queue ready=2026-11-22T20:35:32Z landed=2026-11-22T21:16:05Z minutes=40.5 runs=4 waited=1605s wait=26.8 prove=13.8 rework=0.0 width=1
  landing-line-1.test.sh green promised=444s actual=458s ratio=1.03
  landing-line-2.test.sh green promised=259s actual=288s ratio=1.11
  brief-file.test.sh green promised=31s actual=30s ratio=0.97
  shell-lint.test.sh green promised=39s actual=48s ratio=1.23
T52 queue ready=2026-11-22T21:03:22Z landed=2026-11-24T15:08:21Z minutes=2525.0 runs=7 waited=150040s wait=2500.7 prove=24.3 rework=0.0 width=7
  landing-line-1.test.sh green promised=444s actual=426s ratio=0.96
  landing-line-2.test.sh green promised=262s actual=259s ratio=0.99
  landing-line-1.test.sh green promised=0s actual=770s ratio=-
  landing-line-2.test.sh green promised=0s actual=430s ratio=-
  session-poker-4.test.sh green promised=0s actual=455s ratio=-
  close-out-3.test.sh green promised=0s actual=288s ratio=-
  shell-lint.test.sh green promised=0s actual=44s ratio=-
T53 queue ready=2026-11-22T21:13:54Z landed=2026-11-24T15:10:53Z minutes=2517.0 runs=6 waited=150883s wait=2514.7 prove=2.3 rework=0.0 width=3
  words.test.sh discarded promised=16s actual=- ratio=-
  words.test.sh green promised=0s actual=38s ratio=-
  render.test.sh green promised=0s actual=53s ratio=-
  dispatch-preflight-3.test.sh green promised=0s actual=36s ratio=-
  context-spend.test.sh green promised=0s actual=17s ratio=-
  shell-lint.test.sh green promised=44s actual=72s ratio=1.64
T3 queue ready=2026-11-22T20:48:15Z landed=2026-11-24T15:14:34Z minutes=2546.3 runs=15 waited=152530s wait=2542.2 prove=3.8 rework=0.4 width=3
  loader.test.sh green promised=2s actual=3s ratio=1.50
  hook-adoption.test.sh green promised=9s actual=10s ratio=1.11
  hooks-closed.test.sh red promised=3s actual=3s ratio=1.00
  loader.test.sh green promised=0s actual=4s ratio=-
  hook-adoption.test.sh green promised=0s actual=10s ratio=-
  hooks-closed.test.sh green promised=0s actual=4s ratio=-
  doctor-walls.test.sh discarded promised=0s actual=- ratio=-
  one-reader.test.sh discarded promised=0s actual=- ratio=-
  shell-lint.test.sh discarded promised=0s actual=- ratio=-
  loader.test.sh green promised=4s actual=9s ratio=2.25
  hook-adoption.test.sh green promised=10s actual=26s ratio=2.60
  hooks-closed.test.sh green promised=4s actual=8s ratio=2.00
  doctor-walls.test.sh green promised=0s actual=91s ratio=-
  one-reader.test.sh green promised=0s actual=113s ratio=-
  shell-lint.test.sh green promised=72s actual=85s ratio=1.18
T10 queue ready=2026-11-22T21:20:35Z landed=2026-11-24T15:38:21Z minutes=2537.8 runs=2 waited=151066s wait=2517.8 prove=20.0 rework=0.0 width=2
  release-check.test.sh green promised=0s actual=205s ratio=-
  door-landing.test.sh green promised=0s actual=1196s ratio=-
T54 queue ready=2026-11-24T16:20:42Z landed=2026-11-24T16:49:06Z minutes=28.4 runs=5 waited=196s wait=3.3 prove=25.1 rework=0.0 width=4
  shell-lint.test.sh discarded promised=255s actual=- ratio=-
  release-check.test.sh discarded promised=581s actual=- ratio=-
  shell-lint.test.sh green promised=336s actual=332s ratio=0.99
  release-check.test.sh discarded promised=857s actual=- ratio=-
  release-check.test.sh green promised=636s actual=967s ratio=1.52
T44 queue ready=2026-11-24T15:22:44Z landed=2026-11-25T02:21:59Z minutes=659.2 runs=13 waited=37474s wait=624.6 prove=34.7 rework=0.0 width=7
  inbox.test.sh discarded promised=60s actual=- ratio=-
  bash-walls.test.sh discarded promised=137s actual=- ratio=-
  bash-walls-egd.test.sh discarded promised=220s actual=- ratio=-
  inbox.test.sh green promised=73s actual=267s ratio=3.66
  bash-walls.test.sh green promised=137s actual=437s ratio=3.19
  bash-walls-egd.test.sh green promised=220s actual=709s ratio=3.22
  hooks-closed.test.sh green promised=7s actual=22s ratio=3.14
  shell-lint.test.sh green promised=147s actual=180s ratio=1.22
  inbox.test.sh green promised=138s actual=239s ratio=1.73
  bash-walls.test.sh green promised=137s actual=509s ratio=3.72
  bash-walls-egd.test.sh green promised=220s actual=923s ratio=4.20
  hooks-closed.test.sh green promised=8s actual=11s ratio=1.38
  shell-lint.test.sh green promised=0s actual=198s ratio=-
T49 queue ready=2026-11-24T15:31:24Z landed=2026-11-25T03:22:39Z minutes=711.2 runs=10 waited=40509s wait=675.1 prove=36.1 rework=0.0 width=7
  preflight-probe.test.sh green promised=58s actual=142s ratio=2.45
  resources.test.sh green promised=17s actual=43s ratio=2.53
  cross-gate-agreement-1.test.sh green promised=138s actual=429s ratio=3.11
  preflight-probe.test.sh green promised=58s actual=210s ratio=3.62
  resources.test.sh green promised=17s actual=48s ratio=2.82
  cross-gate-agreement-1.test.sh none promised=138s actual=- ratio=-
  dispatch-preflight.test.sh none promised=0s actual=- ratio=-
  shell-lint.test.sh green promised=198s actual=413s ratio=2.09
  cross-gate-agreement-1.test.sh green promised=138s actual=609s ratio=4.41
  dispatch-preflight.test.sh green promised=0s actual=1237s ratio=-
T55 queue ready=2026-11-25T02:02:54Z landed=2026-11-25T19:59:03Z minutes=1076.2 runs=16 waited=63678s wait=1061.3 prove=14.2 rework=0.6 width=5
  notify.test.sh discarded promised=0s actual=- ratio=-
  plan-page.test.sh discarded promised=0s actual=- ratio=-
  sitrep-card.test.sh discarded promised=0s actual=- ratio=-
  card.test.sh discarded promised=10s actual=- ratio=-
  notify.test.sh discarded promised=0s actual=- ratio=-
  plan-page.test.sh green promised=0s actual=120s ratio=-
  sitrep-card.test.sh green promised=0s actual=96s ratio=-
  shell-lint.test.sh green promised=413s actual=47s ratio=0.11
  notify.test.sh discarded promised=384s actual=- ratio=-
  plan-page.test.sh discarded promised=299s actual=- ratio=-
  shell-lint.test.sh discarded promised=56s actual=- ratio=-
  card.test.sh green promised=472s actual=662s ratio=1.40
  notify.test.sh green promised=384s actual=429s ratio=1.12
  plan-page.test.sh green promised=299s actual=290s ratio=0.97
  sitrep-card.test.sh green promised=96s actual=209s ratio=2.18
  shell-lint.test.sh green promised=88s actual=82s ratio=0.93
T76 queue ready=2026-11-25T21:07:36Z landed=2026-11-25T21:12:16Z minutes=4.7 runs=1 waited=90s wait=1.5 prove=3.2 rework=0.0 width=8
  shell-lint.test.sh green promised=48s actual=188s ratio=3.92
T12 queue ready=2026-11-25T02:02:48Z landed=2026-11-25T23:42:14Z minutes=1299.4 runs=13 waited=71866s wait=1197.8 prove=100.9 rework=0.8 width=7
  brief-file.test.sh green promised=55s actual=482s ratio=8.76
  session-poker-4.test.sh discarded promised=0s actual=- ratio=-
  session-poker-5.test.sh discarded promised=467s actual=- ratio=-
  dispatch-preflight-5.test.sh red promised=0s actual=1114s ratio=-
  shell-lint.test.sh green promised=413s actual=305s ratio=0.74
  session-poker-4.test.sh discarded promised=0s actual=- ratio=-
  session-poker-4.test.sh discarded promised=305s actual=- ratio=-
  brief-file.test.sh green promised=94s actual=147s ratio=1.56
  session-poker-4.test.sh green promised=279s actual=1079s ratio=3.87
  brief-file.test.sh green promised=482s actual=202s ratio=0.42
  session-poker-4.test.sh red promised=491s actual=1779s ratio=3.62
  session-poker-5.test.sh green promised=467s actual=1270s ratio=2.72
  shell-lint.test.sh green promised=0s actual=134s ratio=-
T46 queue ready=2026-11-25T19:36:08Z landed=2026-11-25T23:50:08Z minutes=254.0 runs=14 waited=12499s wait=208.3 prove=45.7 rework=0.0 width=6
  watch.test.sh discarded promised=0s actual=- ratio=-
  shell-lint.test.sh discarded promised=0s actual=- ratio=-
  watch.test.sh discarded promised=0s actual=- ratio=-
  shell-lint.test.sh discarded promised=0s actual=- ratio=-
  watch.test.sh discarded promised=0s actual=- ratio=-
  shell-lint.test.sh discarded promised=0s actual=- ratio=-
  session-poker-5.test.sh green promised=467s actual=1598s ratio=3.42
  stop.test.sh green promised=323s actual=668s ratio=2.07
  watch.test.sh red promised=0s actual=2248s ratio=-
  shell-lint.test.sh green promised=1s actual=157s ratio=157.00
  session-poker-5.test.sh green promised=467s actual=277s ratio=0.59
  stop.test.sh green promised=323s actual=136s ratio=0.42
  watch.test.sh green promised=0s actual=458s ratio=-
  shell-lint.test.sh green promised=0s actual=48s ratio=-
T77 queue ready=2026-11-25T21:11:41Z landed=2026-11-25T23:55:55Z minutes=164.2 runs=6 waited=9364s wait=156.1 prove=8.2 rework=0.0 width=5
  run-seal.test.sh discarded promised=874s actual=- ratio=-
  shell-lint.test.sh discarded promised=80s actual=- ratio=-
  run-seal.test.sh discarded promised=0s actual=- ratio=-
  shell-lint.test.sh green promised=1s actual=46s ratio=46.00
  run-seal.test.sh green promised=0s actual=319s ratio=-
  shell-lint.test.sh green promised=0s actual=44s ratio=-
T45 queue ready=2026-11-22T21:22:15Z landed=2026-11-26T01:07:18Z minutes=4545.1 runs=10 waited=261091s wait=4351.5 prove=88.2 rework=105.3 width=4
  session-poker-4.test.sh green promised=409s actual=491s ratio=1.20
  session-poker-5.test.sh green promised=467s actual=495s ratio=1.06
  watch.test.sh red promised=538s actual=938s ratio=1.74
  stop.test.sh green promised=323s actual=226s ratio=0.70
  shell-lint.test.sh green promised=413s actual=73s ratio=0.18
  session-poker-4.test.sh green promised=491s actual=1072s ratio=2.18
  session-poker-5.test.sh green promised=467s actual=1977s ratio=4.23
  watch.test.sh green promised=0s actual=2395s ratio=-
  stop.test.sh green promised=323s actual=288s ratio=0.89
  shell-lint.test.sh green promised=0s actual=90s ratio=-
T48 queue ready=2026-11-25T19:21:42Z landed=2026-11-26T01:48:46Z minutes=387.1 runs=8 waited=17880s wait=298.0 prove=47.7 rework=41.4 width=5
  session-poker-4.test.sh red promised=491s actual=2105s ratio=4.29
  session-poker-3.test.sh green promised=278s actual=1065s ratio=3.83
  session-poker.test.sh green promised=74s actual=180s ratio=2.43
  shell-lint.test.sh green promised=0s actual=139s ratio=-
  session-poker-4.test.sh green promised=491s actual=739s ratio=1.51
  session-poker-3.test.sh green promised=278s actual=371s ratio=1.33
  session-poker.test.sh green promised=74s actual=84s ratio=1.14
  shell-lint.test.sh green promised=99s actual=75s ratio=0.76
T78 queue ready=2026-11-25T23:49:23Z landed=2026-11-26T02:04:21Z minutes=135.0 runs=3 waited=7220s wait=120.3 prove=14.6 rework=0.0 width=5
  shell-lint.test.sh discarded promised=90s actual=- ratio=-
  session-poker-4.test.sh green promised=491s actual=873s ratio=1.78
  shell-lint.test.sh green promised=119s actual=76s ratio=0.64
T72 queue ready=2026-11-25T21:13:58Z landed=2026-11-26T02:39:22Z minutes=325.4 runs=14 waited=17103s wait=285.1 prove=40.4 rework=0.0 width=4
  reader.test.sh discarded promised=0s actual=- ratio=-
  card.test.sh discarded promised=10s actual=- ratio=-
  reader.test.sh green promised=0s actual=172s ratio=-
  card.test.sh green promised=10s actual=755s ratio=75.50
  plan-page.test.sh green promised=120s actual=373s ratio=3.11
  one-reader.test.sh green promised=113s actual=171s ratio=1.51
  replay-bed.test.sh green promised=0s actual=1311s ratio=-
  shell-lint.test.sh green promised=90s actual=152s ratio=1.69
  reader.test.sh green promised=172s actual=73s ratio=0.42
  card.test.sh green promised=10s actual=288s ratio=28.80
  plan-page.test.sh green promised=373s actual=163s ratio=0.44
  one-reader.test.sh green promised=171s actual=77s ratio=0.45
  replay-bed.test.sh green promised=0s actual=441s ratio=-
  shell-lint.test.sh green promised=97s actual=73s ratio=0.75
T50 queue ready=2026-11-25T18:38:47Z landed=2026-11-26T03:00:02Z minutes=501.2 runs=18 waited=13268s wait=221.1 prove=87.7 rework=192.4 width=5
  run-seal.test.sh discarded promised=201s actual=- ratio=-
  pr-route.test.sh discarded promised=0s actual=- ratio=-
  canonical-sdlc-governing-skill.test.sh green promised=0s actual=247s ratio=-
  run-seal.test.sh red promised=232s actual=988s ratio=4.26
  pr-route.test.sh discarded promised=0s actual=- ratio=-
  bash-walls.test.sh green promised=509s actual=256s ratio=0.50
  shell-lint.test.sh green promised=75s actual=102s ratio=1.36
  run-seal.test.sh green promised=0s actual=591s ratio=-
  pr-route.test.sh discarded promised=0s actual=- ratio=-
  canonical-sdlc-governing-skill.test.sh green promised=0s actual=180s ratio=-
  bash-walls.test.sh green promised=509s actual=200s ratio=0.39
  shell-lint.test.sh green promised=97s actual=97s ratio=1.00
  pr-route.test.sh discarded promised=0s actual=- ratio=-
  run-seal.test.sh green promised=591s actual=395s ratio=0.67
  pr-route.test.sh green promised=0s actual=1171s ratio=-
  canonical-sdlc-governing-skill.test.sh green promised=180s actual=143s ratio=0.79
  bash-walls.test.sh green promised=174s actual=158s ratio=0.91
  shell-lint.test.sh green promised=71s actual=81s ratio=1.14
T79 queue ready=2026-11-26T00:13:53Z landed=2026-11-26T03:02:34Z minutes=168.7 runs=5 waited=10021s wait=167.0 prove=1.7 rework=0.0 width=5
  detect-probes.test.sh discarded promised=0s actual=- ratio=-
  shell-lint.test.sh discarded promised=95s actual=- ratio=-
  loader.test.sh green promised=8s actual=8s ratio=1.00
  detect-probes.test.sh green promised=0s actual=25s ratio=-
  shell-lint.test.sh green promised=74s actual=88s ratio=1.19
T7 queue ready=2026-11-26T01:08:44Z landed=2026-11-26T03:07:04Z minutes=118.3 runs=7 waited=6914s wait=115.2 prove=3.1 rework=0.0 width=5
  bash-walls.test.sh green promised=196s actual=178s ratio=0.91
  hooks-closed.test.sh green promised=11s actual=20s ratio=1.82
  hook-adoption.test.sh green promised=26s actual=29s ratio=1.12
  execution-recorder.test.sh green promised=0s actual=18s ratio=-
  session-start.test.sh green promised=0s actual=69s ratio=-
  stop-orders.test.sh green promised=0s actual=62s ratio=-
  booked.test.sh green promised=0s actual=74s ratio=-
T4 queue ready=2026-11-26T01:17:48Z landed=2026-11-26T03:21:42Z minutes=123.9 runs=10 waited=6590s wait=109.8 prove=14.1 rework=0.0 width=3
  proof-at-head.test.sh discarded promised=0s actual=- ratio=-
  speed-counts.test.sh discarded promised=0s actual=- ratio=-
  units.test.sh discarded promised=309s actual=- ratio=-
  regression-rename.test.sh discarded promised=0s actual=- ratio=-
  proof-at-head.test.sh red promised=0s actual=433s ratio=-
  reader.test.sh green promised=67s actual=135s ratio=2.01
  speed-counts.test.sh green promised=0s actual=690s ratio=-
  units.test.sh green promised=309s actual=83s ratio=0.27
  regression-rename.test.sh green promised=0s actual=20s ratio=-
  loader.test.sh green promised=13s actual=6s ratio=0.46
T8 queue ready=2026-11-26T01:37:06Z landed=2026-11-26T03:24:48Z minutes=107.7 runs=15 waited=6278s wait=104.6 prove=3.1 rework=0.0 width=7
  stop.test.sh discarded promised=144s actual=- ratio=-
  roster.test.sh green promised=6s actual=3s ratio=0.50
  run.test.sh discarded promised=0s actual=- ratio=-
  reader.test.sh discarded promised=48s actual=- ratio=-
  binding.test.sh discarded promised=0s actual=- ratio=-
  notify.test.sh discarded promised=0s actual=- ratio=-
  handoff-file.test.sh discarded promised=0s actual=- ratio=-
  stop.test.sh green promised=162s actual=136s ratio=0.84
  roster.test.sh green promised=6s actual=6s ratio=1.00
  run.test.sh green promised=0s actual=12s ratio=-
  reader.test.sh green promised=54s actual=65s ratio=1.20
  binding.test.sh green promised=0s actual=49s ratio=-
  notify.test.sh green promised=0s actual=148s ratio=-
  handoff-file.test.sh green promised=0s actual=107s ratio=-
  log.test.sh green promised=0s actual=20s ratio=-
T47 queue ready=2026-11-26T01:42:16Z landed=2026-11-26T03:31:00Z minutes=108.7 runs=6 waited=6172s wait=102.9 prove=5.9 rework=0.0 width=7
  brief-file.test.sh green promised=482s actual=50s ratio=0.10
  session-poker-4.test.sh green promised=295s actual=349s ratio=1.18
  dispatch-preflight-3.test.sh green promised=42s actual=31s ratio=0.74
  render.test.sh green promised=114s actual=34s ratio=0.30
  words.test.sh green promised=62s actual=22s ratio=0.35
  shell-lint.test.sh green promised=89s actual=45s ratio=0.51
T5 queue ready=2026-11-26T02:55:15Z landed=2026-11-26T03:40:37Z minutes=45.4 runs=8 waited=2416s wait=40.3 prove=5.1 rework=0.0 width=4
  session-poker-5.test.sh discarded promised=467s actual=- ratio=-
  session-poker.test.sh green promised=87s actual=42s ratio=0.48
  session-poker-2.test.sh green promised=386s actual=194s ratio=0.50
  session-poker-5.test.sh green promised=467s actual=302s ratio=0.65
  units.test.sh green promised=309s actual=116s ratio=0.38
  roots.test.sh green promised=61s actual=16s ratio=0.26
  engage.test.sh green promised=142s actual=58s ratio=0.41
  loader.test.sh green promised=8s actual=6s ratio=0.75
T58 queue ready=2026-11-26T03:13:01Z landed=2026-11-26T03:43:46Z minutes=30.8 runs=8 waited=1708s wait=28.5 prove=2.3 rework=0.0 width=6
  context.test.sh green promised=20s actual=5s ratio=0.25
  detect.test.sh green promised=8s actual=3s ratio=0.38
  refuse.test.sh green promised=147s actual=41s ratio=0.28
  grant.test.sh green promised=50s actual=24s ratio=0.48
  placement.test.sh green promised=9s actual=5s ratio=0.56
  roots.test.sh green promised=41s actual=21s ratio=0.51
  doctor-walls.test.sh green promised=113s actual=50s ratio=0.44
  principles-item.test.sh green promised=283s actual=117s ratio=0.41
T80 queue ready=2026-11-26T04:43:37Z landed=2026-11-26T04:45:43Z minutes=2.1 runs=2 waited=16s wait=0.3 prove=1.8 rework=0.0 width=6
  proof-at-head.test.sh green promised=80s actual=109s ratio=1.36
  shell-lint.test.sh green promised=38s actual=40s ratio=1.05
T9 queue ready=2026-11-26T01:50:47Z landed=2026-11-26T04:50:42Z minutes=179.9 runs=10 waited=6158s wait=102.6 prove=8.6 rework=68.7 width=5
  one-reader.test.sh red promised=63s actual=79s ratio=1.25
  release-check.test.sh red promised=0s actual=132s ratio=-
  shell-lint.test.sh green promised=60s actual=60s ratio=1.00
  landing-line-2.test.sh discarded promised=486s actual=- ratio=-
  spawn-worktree.test.sh green promised=125s actual=96s ratio=0.77
  one-reader.test.sh green promised=65s actual=71s ratio=1.09
  release-check.test.sh green promised=114s actual=113s ratio=0.99
  shell-lint.test.sh green promised=43s actual=51s ratio=1.19
  landing-line-2.test.sh green promised=469s actual=280s ratio=0.60
  spawn-worktree.test.sh green promised=142s actual=84s ratio=0.59
T73 queue ready=2026-11-26T04:43:46Z landed=2026-11-26T05:03:16Z minutes=19.5 runs=6 waited=436s wait=7.3 prove=12.2 rework=0.0 width=6
  words.test.sh green promised=14s actual=28s ratio=2.00
  card.test.sh green promised=119s actual=181s ratio=1.52
  reader.test.sh green promised=37s actual=58s ratio=1.57
  release-approval.test.sh green promised=0s actual=732s ratio=-
  close-out-4.test.sh green promised=0s actual=613s ratio=-
  shell-lint.test.sh green promised=35s actual=52s ratio=1.49
T6 queue ready=2026-11-26T03:12:55Z landed=2026-11-26T05:05:11Z minutes=112.3 runs=4 waited=2857s wait=47.6 prove=1.5 rework=63.1 width=4
  units.test.sh green promised=163s actual=91s ratio=0.56
  worktree.test.sh green promised=250s actual=90s ratio=0.36
  gate.test.sh green promised=144s actual=52s ratio=0.36
  loader.test.sh green promised=8s actual=5s ratio=0.62
T37 queue ready=2026-11-26T05:05:42Z landed=2026-11-26T05:07:31Z minutes=1.8 runs=4 waited=20s wait=0.3 prove=1.5 rework=0.0 width=5
  hooks-closed.test.sh green promised=2s actual=4s ratio=2.00
  principles-item.test.sh green promised=85s actual=88s ratio=1.04
  hook-adoption.test.sh green promised=23s actual=11s ratio=0.48
  shell-lint.test.sh green promised=52s actual=43s ratio=0.83
T81 queue ready=2026-11-26T05:10:13Z landed=2026-11-26T05:11:17Z minutes=1.1 runs=2 waited=19s wait=0.3 prove=0.8 rework=0.0 width=4
  shell-rc.test.sh green promised=1s actual=2s ratio=2.00
  shell-lint.test.sh green promised=52s actual=43s ratio=0.83
T74 queue ready=2026-11-26T05:13:58Z landed=2026-11-26T05:15:07Z minutes=1.1 runs=4 waited=21s wait=0.3 prove=0.8 rework=0.0 width=5
  words.test.sh green promised=26s actual=24s ratio=0.92
  render.test.sh green promised=21s actual=27s ratio=1.29
  context-spend.test.sh green promised=17s actual=11s ratio=0.65
  shell-lint.test.sh green promised=40s actual=45s ratio=1.12
T51 queue ready=2026-11-26T05:45:32Z landed=2026-11-26T05:52:26Z minutes=6.9 runs=5 waited=30s wait=0.5 prove=6.4 rework=0.0 width=6
  release-check.test.sh green promised=73s actual=136s ratio=1.86
  session-poker-4.test.sh green promised=345s actual=382s ratio=1.11
  worktree.test.sh green promised=98s actual=93s ratio=0.95
  door-cover.test.sh green promised=10s actual=13s ratio=1.30
  shell-lint.test.sh green promised=40s actual=48s ratio=1.20
T2 queue ready=2026-11-26T04:46:35Z landed=2026-11-26T06:05:14Z minutes=78.7 runs=16 waited=1382s wait=23.0 prove=25.8 rework=29.8 width=9
  session-poker-4.test.sh red promised=194s actual=421s ratio=2.17
  units.test.sh green promised=61s actual=117s ratio=1.92
  canonical-sdlc-evidence-gate-2.test.sh green promised=77s actual=146s ratio=1.90
  proof-at-head.test.sh green promised=106s actual=169s ratio=1.59
  regression-rename.test.sh green promised=20s actual=23s ratio=1.15
  sitrep.test.sh green promised=483s actual=598s ratio=1.24
  render.test.sh green promised=16s actual=33s ratio=2.06
  shell-lint.test.sh green promised=45s actual=61s ratio=1.36
  session-poker-4.test.sh green promised=270s actual=533s ratio=1.97
  units.test.sh green promised=71s actual=133s ratio=1.87
  canonical-sdlc-evidence-gate-2.test.sh green promised=89s actual=165s ratio=1.85
  proof-at-head.test.sh green promised=111s actual=200s ratio=1.80
  regression-rename.test.sh green promised=14s actual=25s ratio=1.79
  sitrep.test.sh green promised=598s actual=715s ratio=1.20
  render.test.sh green promised=18s actual=43s ratio=2.39
  shell-lint.test.sh green promised=58s actual=60s ratio=1.03
T83 queue ready=2026-11-26T07:19:47Z landed=2026-11-26T07:22:37Z minutes=2.8 runs=2 waited=67s wait=1.1 prove=1.7 rework=0.0 width=7
  one-reader.test.sh green promised=97s actual=101s ratio=1.04
  shell-lint.test.sh green promised=33s actual=71s ratio=2.15
T84 queue ready=2026-11-26T07:26:07Z landed=2026-11-26T07:28:13Z minutes=2.1 runs=2 waited=61s wait=1.0 prove=1.1 rework=0.0 width=8
  booked.test.sh green promised=33s actual=50s ratio=1.52
  shell-lint.test.sh green promised=36s actual=63s ratio=1.75
T39 queue ready=2026-11-26T08:11:01Z landed=2026-11-26T08:55:53Z minutes=44.9 runs=14 waited=213s wait=3.5 prove=39.6 rework=1.7 width=5
  booked.test.sh green promised=105s actual=172s ratio=1.64
  background-suite-guard.test.sh green promised=41s actual=298s ratio=7.27
  cmd-class.test.sh green promised=16s actual=84s ratio=5.25
  bash-walls.test.sh green promised=129s actual=443s ratio=3.43
  proof-at-head.test.sh green promised=303s actual=879s ratio=2.90
  slots.test.sh red promised=228s actual=610s ratio=2.68
  shell-lint.test.sh green promised=83s actual=197s ratio=2.37
  booked.test.sh green promised=119s actual=127s ratio=1.07
  background-suite-guard.test.sh green promised=48s actual=185s ratio=3.85
  cmd-class.test.sh green promised=15s actual=69s ratio=4.60
  bash-walls.test.sh green promised=332s actual=392s ratio=1.18
  proof-at-head.test.sh green promised=303s actual=832s ratio=2.75
  slots.test.sh green promised=186s actual=525s ratio=2.82
  shell-lint.test.sh green promised=115s actual=165s ratio=1.43
T27 queue ready=2026-11-26T09:15:10Z landed=2026-11-26T09:25:35Z minutes=10.4 runs=8 waited=96s wait=1.6 prove=8.8 rework=0.0 width=9
  git-argv.test.sh green promised=115s actual=235s ratio=2.04
  grant.test.sh green promised=91s actual=113s ratio=1.24
  protect-main.test.sh green promised=34s actual=109s ratio=3.21
  bash-walls.test.sh green promised=483s actual=328s ratio=0.68
  canonical-sdlc-governing-skill.test.sh green promised=178s actual=314s ratio=1.76
  dispatch-preflight-5.test.sh green promised=414s actual=370s ratio=0.89
  root.test.sh green promised=14s actual=53s ratio=3.79
  shell-lint.test.sh green promised=146s actual=114s ratio=0.78
T28 queue ready=2026-11-26T09:17:42Z landed=2026-11-26T09:39:45Z minutes=22.1 runs=5 waited=580s wait=9.7 prove=12.4 rework=0.0 width=4
  canonical-sdlc-governing-skill.test.sh green promised=305s actual=195s ratio=0.64
  scale-profile.test.sh green promised=138s actual=73s ratio=0.53
  commands.test.sh green promised=32s actual=17s ratio=0.53
  card.test.sh green promised=237s actual=499s ratio=2.11
  units.test.sh green promised=268s actual=327s ratio=1.22
T18 queue ready=2026-11-26T10:10:17Z landed=2026-11-26T10:30:28Z minutes=20.2 runs=11 waited=840s wait=14.0 prove=4.4 rework=1.8 width=2
  patrol-stale.test.sh green promised=11s actual=19s ratio=1.73
  doctor-patrol.test.sh discarded promised=62s actual=- ratio=-
  worktree.test.sh discarded promised=127s actual=- ratio=-
  stop-check.test.sh green promised=41s actual=44s ratio=1.07
  one-reader.test.sh discarded promised=67s actual=- ratio=-
  roster.test.sh green promised=41s actual=7s ratio=0.17
  patrol-stale.test.sh green promised=17s actual=11s ratio=0.65
  doctor-patrol.test.sh green promised=127s actual=90s ratio=0.71
  worktree.test.sh green promised=239s actual=165s ratio=0.69
  stop-check.test.sh green promised=53s actual=33s ratio=0.62
  one-reader.test.sh green promised=120s actual=87s ratio=0.72
T24 queue ready=2026-11-26T09:40:58Z landed=2026-11-26T10:42:39Z minutes=61.7 runs=8 waited=2744s wait=45.7 prove=7.9 rework=8.1 width=3
  one-reader.test.sh green promised=87s actual=144s ratio=1.66
  root.test.sh green promised=48s actual=12s ratio=0.25
  canonical-sdlc-governing-skill.test.sh green promised=314s actual=203s ratio=0.65
  dispatch-preflight.test.sh green promised=354s actual=239s ratio=0.68
  canonical-sdlc-evidence-gate.test.sh green promised=296s actual=91s ratio=0.31
  stop.test.sh green promised=557s actual=334s ratio=0.60
  session-poker.test.sh green promised=167s actual=133s ratio=0.80
  shell-lint.test.sh red promised=220s actual=115s ratio=0.52
T23 queue ready=2026-11-26T10:29:47Z landed=2026-11-26T11:47:06Z minutes=77.3 runs=8 waited=2065s wait=34.4 prove=42.9 rework=0.0 width=5
  close-out-1.test.sh discarded promised=0s actual=- ratio=-
  close-out-1.test.sh green promised=0s actual=1308s ratio=-
  close-out-2.test.sh green promised=0s actual=893s ratio=-
  close-out-3.test.sh green promised=288s actual=968s ratio=3.36
  close-out-5.test.sh green promised=0s actual=486s ratio=-
  close-out-6.test.sh green promised=0s actual=281s ratio=-
  card.test.sh green promised=360s actual=334s ratio=0.93
  notify.test.sh green promised=148s actual=342s ratio=2.31
T16 queue ready=2026-11-26T09:31:43Z landed=2026-11-26T12:45:36Z minutes=193.9 runs=16 waited=8512s wait=141.9 prove=52.0 rework=0.0 width=2
  names.test.sh green promised=3s actual=14s ratio=4.67
  slots.test.sh green promised=187s actual=453s ratio=2.42
  run-seal.test.sh green promised=430s actual=870s ratio=2.02
  units.test.sh green promised=330s actual=510s ratio=1.55
  speed-counts.test.sh green promised=0s actual=1142s ratio=-
  sitrep.test.sh green promised=598s actual=1961s ratio=3.28
  inbox.test.sh green promised=155s actual=251s ratio=1.62
  shell-lint.test.sh green promised=114s actual=230s ratio=2.02
  names.test.sh green promised=3s actual=12s ratio=4.00
  slots.test.sh green promised=180s actual=277s ratio=1.54
  run-seal.test.sh green promised=430s actual=500s ratio=1.16
  units.test.sh green promised=309s actual=326s ratio=1.06
  speed-counts.test.sh red promised=0s actual=580s ratio=-
  sitrep.test.sh green promised=598s actual=884s ratio=1.48
  inbox.test.sh green promised=184s actual=100s ratio=0.54
  shell-lint.test.sh red promised=91s actual=125s ratio=1.37
T25 queue ready=2026-11-26T09:52:38Z landed=2026-11-26T12:53:39Z minutes=181.0 runs=13 waited=9860s wait=164.3 prove=16.7 rework=0.0 width=4
  canonical-sdlc-evidence-gate.test.sh green promised=109s actual=180s ratio=1.65
  canonical-sdlc-evidence-gate-2.test.sh green promised=171s actual=587s ratio=3.43
  plan-page.test.sh green promised=204s actual=516s ratio=2.53
  canonical-sdlc-governing-skill.test.sh green promised=115s actual=293s ratio=2.55
  reader.test.sh green promised=96s actual=285s ratio=2.97
  run.test.sh green promised=35s actual=100s ratio=2.86
  canonical-sdlc-evidence-gate.test.sh green promised=170s actual=58s ratio=0.34
  canonical-sdlc-evidence-gate-2.test.sh green promised=212s actual=149s ratio=0.70
  plan-page.test.sh green promised=483s actual=171s ratio=0.35
  canonical-sdlc-governing-skill.test.sh green promised=174s actual=102s ratio=0.59
  reader.test.sh green promised=153s actual=107s ratio=0.70
  run.test.sh green promised=43s actual=43s ratio=1.00
  bash-walls.test.sh green promised=290s actual=104s ratio=0.36
T22 queue ready=2026-11-26T10:27:10Z landed=2026-11-26T13:08:13Z minutes=161.1 runs=19 waited=7769s wait=129.5 prove=31.6 rework=0.0 width=9
  watch.test.sh green promised=0s actual=1076s ratio=-
  patrol-stale.test.sh green promised=11s actual=26s ratio=2.36
  session-sweep.test.sh green promised=82s actual=93s ratio=1.13
  stop.test.sh green promised=230s actual=553s ratio=2.40
  stop-check.test.sh green promised=52s actual=63s ratio=1.21
  doctor-patrol.test.sh green promised=127s actual=202s ratio=1.59
  booked.test.sh green promised=62s actual=115s ratio=1.85
  alive.test.sh green promised=102s actual=44s ratio=0.43
  patrol-stale.test.sh discarded promised=22s actual=- ratio=-
  session-sweep.test.sh discarded promised=93s actual=- ratio=-
  stop.test.sh discarded promised=203s actual=- ratio=-
  watch.test.sh green promised=12s actual=745s ratio=62.08
  patrol-stale.test.sh green promised=22s actual=33s ratio=1.50
  session-sweep.test.sh green promised=93s actual=61s ratio=0.66
  stop.test.sh green promised=200s actual=213s ratio=1.06
  stop-check.test.sh green promised=52s actual=69s ratio=1.33
  doctor-patrol.test.sh green promised=152s actual=87s ratio=0.57
  booked.test.sh green promised=103s actual=91s ratio=0.88
  alive.test.sh green promised=33s actual=31s ratio=0.94
T20 queue ready=2026-11-26T11:05:19Z landed=2026-11-26T13:34:43Z minutes=149.4 runs=18 waited=5084s wait=84.7 prove=61.1 rework=3.5 width=8
  session-poker.test.sh green promised=96s actual=248s ratio=2.58
  session-poker-3.test.sh green promised=450s actual=855s ratio=1.90
  session-poker-5.test.sh discarded promised=421s actual=- ratio=-
  sitrep.test.sh discarded promised=598s actual=- ratio=-
  roster.test.sh green promised=39s actual=78s ratio=2.00
  preflight-probe.test.sh green promised=155s actual=146s ratio=0.94
  session-sweeper.test.sh green promised=132s actual=90s ratio=0.68
  stop-orders.test.sh green promised=78s actual=181s ratio=2.32
  session-poker-5.test.sh green promised=411s actual=633s ratio=1.54
  sitrep.test.sh discarded promised=598s actual=- ratio=-
  session-poker.test.sh green promised=76s actual=97s ratio=1.28
  session-poker-3.test.sh green promised=598s actual=477s ratio=0.80
  session-poker-5.test.sh green promised=540s actual=663s ratio=1.23
  sitrep.test.sh green promised=598s actual=1490s ratio=2.49
  roster.test.sh green promised=24s actual=10s ratio=0.42
  preflight-probe.test.sh green promised=91s actual=79s ratio=0.87
  session-sweeper.test.sh green promised=72s actual=52s ratio=0.72
  stop-orders.test.sh green promised=62s actual=88s ratio=1.42
T13 queue ready=2026-11-26T11:31:15Z landed=2026-11-26T13:49:53Z minutes=138.6 runs=13 waited=7445s wait=124.1 prove=14.6 rework=0.0 width=4
  bash-walls-egd.test.sh discarded promised=378s actual=- ratio=-
  plan-page.test.sh discarded promised=482s actual=- ratio=-
  canonical-sdlc-evidence-gate.test.sh discarded promised=180s actual=- ratio=-
  bash-walls-egd.test.sh discarded promised=432s actual=- ratio=-
  plan-page.test.sh discarded promised=515s actual=- ratio=-
  proof-at-head.test.sh discarded promised=301s actual=- ratio=-
  bash-walls-egd.test.sh green promised=323s actual=160s ratio=0.50
  plan-page.test.sh green promised=152s actual=141s ratio=0.93
  canonical-sdlc-evidence-gate.test.sh green promised=53s actual=51s ratio=0.96
  proof-at-head.test.sh green promised=302s actual=194s ratio=0.64
  session-poker-4.test.sh green promised=548s actual=511s ratio=0.93
  pr-route.test.sh green promised=0s actual=667s ratio=-
  units.test.sh green promised=326s actual=133s ratio=0.41
T15 queue ready=2026-11-26T11:34:47Z landed=2026-11-26T14:16:27Z minutes=161.7 runs=6 waited=8283s wait=138.1 prove=23.6 rework=0.0 width=6
  speed-counts.test.sh red promised=580s actual=614s ratio=1.06
  reader.test.sh green promised=102s actual=108s ratio=1.06
  sitrep.test.sh green promised=598s actual=1246s ratio=2.08
  proof-at-head.test.sh green promised=211s actual=273s ratio=1.29
  session-poker-4.test.sh green promised=548s actual=856s ratio=1.56
  shell-lint.test.sh red promised=88s actual=98s ratio=1.11
T85 queue ready=2026-11-26T12:06:36Z landed=2026-11-26T14:22:11Z minutes=135.6 runs=4 waited=7794s wait=129.9 prove=5.7 rework=0.0 width=6
  session-poker-4.test.sh discarded promised=297s actual=- ratio=-
  shell-lint.test.sh discarded promised=46s actual=- ratio=-
  session-poker-4.test.sh green promised=548s actual=311s ratio=0.57
  shell-lint.test.sh red promised=49s actual=46s ratio=0.94
T14 queue ready=2026-11-26T12:12:14Z landed=2026-11-26T14:34:27Z minutes=142.2 runs=7 waited=7841s wait=130.7 prove=11.5 rework=0.0 width=6
  proof-at-head.test.sh green promised=234s actual=191s ratio=0.82
  session-poker-4.test.sh green promised=400s actual=455s ratio=1.14
  release-approval-2.test.sh green promised=510s actual=308s ratio=0.60
  units.test.sh green promised=76s actual=110s ratio=1.45
  bash-walls-egd.test.sh green promised=212s actual=174s ratio=0.82
  canonical-sdlc-evidence-gate-2.test.sh green promised=243s actual=179s ratio=0.74
  sitrep.test.sh green promised=598s actual=564s ratio=0.94
T61 queue ready=2026-11-26T12:53:31Z landed=2026-11-26T14:42:35Z minutes=109.1 runs=8 waited=6124s wait=102.1 prove=7.0 rework=0.0 width=10
  execution-recorder.test.sh green promised=20s actual=22s ratio=1.10
  permission-answer.test.sh green promised=108s actual=103s ratio=0.95
  stop-orders.test.sh green promised=44s actual=38s ratio=0.86
  dispatch-preflight.test.sh green promised=109s actual=108s ratio=0.99
  dispatch-preflight-4b.test.sh green promised=334s actual=164s ratio=0.49
  session-poker-5.test.sh green promised=540s actual=314s ratio=0.58
  landing-line-2.test.sh green promised=216s actual=404s ratio=1.87
  refuse.test.sh green promised=40s actual=54s ratio=1.35
T26 queue ready=2026-11-26T14:06:21Z landed=2026-11-26T15:03:32Z minutes=57.2 runs=8 waited=2312s wait=38.5 prove=18.6 rework=0.0 width=8
  run-seal.test.sh green promised=292s actual=389s ratio=1.33
  pr-route.test.sh green promised=0s actual=1102s ratio=-
  bash-walls.test.sh green promised=193s actual=177s ratio=0.92
  canonical-sdlc-evidence-gate.test.sh green promised=71s actual=75s ratio=1.06
  canonical-sdlc-evidence-gate-2.test.sh green promised=152s actual=239s ratio=1.57
  context.test.sh green promised=10s actual=33s ratio=3.30
  permission-answer.test.sh green promised=180s actual=149s ratio=0.83
  session-start.test.sh green promised=104s actual=65s ratio=0.62
T40 queue ready=2026-11-26T12:46:36Z landed=2026-11-26T15:18:23Z minutes=151.8 runs=7 waited=7333s wait=122.2 prove=14.0 rework=15.6 width=9
  exits.test.sh green promised=13s actual=37s ratio=2.85
  landing-line-2.test.sh green promised=333s actual=774s ratio=2.32
  booked.test.sh green promised=56s actual=100s ratio=1.79
  slots.test.sh green promised=139s actual=190s ratio=1.37
  session-poker-4.test.sh green promised=455s actual=837s ratio=1.84
  run.test.sh green promised=22s actual=48s ratio=2.18
  rehearsal.test.sh green promised=224s actual=151s ratio=0.67
T62 queue ready=2026-11-26T15:33:10Z landed=2026-11-26T15:42:40Z minutes=9.5 runs=7 waited=131s wait=2.2 prove=7.3 rework=0.0 width=6
  bash-walls.test.sh green promised=152s actual=94s ratio=0.62
  permission-answer.test.sh green promised=109s actual=92s ratio=0.84
  inbox.test.sh green promised=60s actual=63s ratio=1.05
  watch.test.sh green promised=12s actual=436s ratio=36.33
  stop.test.sh green promised=297s actual=151s ratio=0.51
  booked.test.sh green promised=59s actual=51s ratio=0.86
  dispatch-preflight.test.sh green promised=108s actual=89s ratio=0.82
T21 queue ready=2026-11-26T15:44:41Z landed=2026-11-26T15:47:32Z minutes=2.9 runs=7 waited=37s wait=0.6 prove=2.2 rework=0.0 width=8
  execution-recorder.test.sh green promised=8s actual=12s ratio=1.50
  stop-orders.test.sh green promised=19s actual=30s ratio=1.58
  permission-answer.test.sh green promised=48s actual=75s ratio=1.56
  brief-file.test.sh green promised=40s actual=52s ratio=1.30
  stop.test.sh green promised=129s actual=120s ratio=0.93
  inbox.test.sh green promised=31s actual=50s ratio=1.61
  log.test.sh green promised=10s actual=16s ratio=1.60
T89 queue ready=2026-11-26T17:02:31Z landed=2026-11-26T17:14:45Z minutes=12.2 runs=2 waited=683s wait=11.4 prove=0.8 rework=0.0 width=1
  hook-adoption.test.sh green promised=12s actual=12s ratio=1.00
  shell-lint.test.sh red promised=50s actual=48s ratio=0.96
T90 queue ready=2026-11-26T17:08:54Z landed=2026-11-26T17:17:13Z minutes=8.3 runs=3 waited=430s wait=7.2 prove=1.1 rework=0.0 width=3
  words.test.sh green promised=43s actual=43s ratio=1.00
  regression-rename.test.sh green promised=25s actual=36s ratio=1.44
  shell-lint.test.sh green promised=58s actual=63s ratio=1.09
T87 queue ready=2026-11-26T17:10:16Z landed=2026-11-26T17:19:48Z minutes=9.5 runs=3 waited=509s wait=8.5 prove=1.1 rework=0.0 width=4
  time.test.sh green promised=7s actual=22s ratio=3.14
  loader.test.sh green promised=4s actual=14s ratio=3.50
  shell-lint.test.sh green promised=45s actual=59s ratio=1.31
T92 queue ready=2026-11-26T17:18:02Z landed=2026-11-26T17:44:59Z minutes=26.9 runs=2 waited=203s wait=3.4 prove=23.6 rework=0.0 width=4
  canonical-sdlc-evidence-gate-2.test.sh green promised=107s actual=1412s ratio=13.20
  shell-lint.test.sh green promised=41s actual=64s ratio=1.56
T91 queue ready=2026-11-26T17:24:23Z landed=2026-11-26T18:15:51Z minutes=51.5 runs=2 waited=2566s wait=42.8 prove=8.7 rework=0.0 width=3
  speed-counts.test.sh green promised=485s actual=520s ratio=1.07
  shell-lint.test.sh green promised=64s actual=63s ratio=0.98
T93 queue ready=2026-11-26T18:32:47Z landed=2026-11-26T18:48:33Z minutes=15.8 runs=2 waited=59s wait=1.0 prove=14.8 rework=0.0 width=5
  landing-line-2.test.sh green promised=465s actual=883s ratio=1.90
  shell-lint.test.sh green promised=80s actual=71s ratio=0.89
T59 queue ready=2026-11-26T18:48:24Z landed=2026-11-26T18:53:31Z minutes=5.1 runs=7 waited=68s wait=1.1 prove=4.0 rework=0.0 width=7
  time.test.sh green promised=13s actual=11s ratio=0.85
  binding.test.sh green promised=39s actual=54s ratio=1.38
  notify.test.sh green promised=184s actual=225s ratio=1.22
  run.test.sh green promised=16s actual=50s ratio=3.12
  slots.test.sh green promised=107s actual=176s ratio=1.64
  stop.test.sh green promised=176s actual=209s ratio=1.19
  handoff-file.test.sh green promised=175s actual=170s ratio=0.97
T88 queue ready=2026-11-26T19:12:59Z landed=2026-11-26T19:33:45Z minutes=20.8 runs=6 waited=115s wait=1.9 prove=18.9 rework=0.0 width=6
  one-reader.test.sh green promised=70s actual=116s ratio=1.66
  release-check.test.sh green promised=199s actual=213s ratio=1.07
  door-landing.test.sh green promised=592s actual=773s ratio=1.31
  door-card.test.sh green promised=580s actual=548s ratio=0.94
  close-replay.test.sh green promised=0s actual=996s ratio=-
  reader.test.sh green promised=87s actual=108s ratio=1.24
T17 queue ready=2026-11-26T19:23:26Z landed=2026-11-26T19:38:21Z minutes=14.9 runs=4 waited=744s wait=12.4 prove=2.5 rework=0.0 width=6
  time.test.sh green promised=7s actual=26s ratio=3.71
  reader.test.sh green promised=68s actual=90s ratio=1.32
  handoff-file.test.sh green promised=101s actual=141s ratio=1.40
  shell-lint.test.sh green promised=44s actual=73s ratio=1.66
T60 queue ready=2026-11-26T19:26:20Z landed=2026-11-26T19:57:26Z minutes=31.1 runs=7 waited=857s wait=14.3 prove=16.8 rework=0.0 width=8
  time.test.sh green promised=8s actual=23s ratio=2.88
  execution-recorder.test.sh green promised=17s actual=38s ratio=2.24
  permission-answer.test.sh green promised=125s actual=143s ratio=1.14
  preflight-probe.test.sh green promised=44s actual=71s ratio=1.61
  session-start.test.sh green promised=41s actual=60s ratio=1.46
  booked.test.sh green promised=58s actual=73s ratio=1.26
  close-out-1.test.sh green promised=468s actual=965s ratio=2.06
T41 queue ready=2026-11-26T19:56:23Z landed=2026-11-26T20:43:55Z minutes=47.5 runs=8 waited=385s wait=6.4 prove=41.1 rework=0.0 width=5
  exits.test.sh green promised=39s actual=42s ratio=1.08
  bash-walls.test.sh green promised=186s actual=262s ratio=1.41
  canonical-sdlc-evidence-gate-2.test.sh green promised=140s actual=506s ratio=3.61
  card.test.sh green promised=467s actual=1056s ratio=2.26
  release-approval-2.test.sh green promised=320s actual=1224s ratio=3.83
  run-seal.test.sh green promised=389s actual=1094s ratio=2.81
  session-poker-4.test.sh green promised=575s actual=1721s ratio=2.99
  session-poker-5.test.sh green promised=428s actual=1181s ratio=2.76
T29 queue ready=2026-11-26T22:14:09Z landed=2026-11-26T22:30:22Z minutes=16.2 runs=5 waited=92s wait=1.5 prove=14.7 rework=0.0 width=5
  card.test.sh green promised=488s actual=878s ratio=1.80
  dispatch-preflight-5.test.sh green promised=378s actual=505s ratio=1.34
  units.test.sh green promised=384s actual=566s ratio=1.47
  refuse.test.sh green promised=154s actual=159s ratio=1.03
  render.test.sh green promised=128s actual=140s ratio=1.09
T34 queue ready=2026-11-26T22:50:32Z landed=2026-11-26T23:26:21Z minutes=35.8 runs=8 waited=426s wait=7.1 prove=28.7 rework=0.0 width=2
  english.test.sh green promised=2s actual=49s ratio=24.50
  card.test.sh green promised=488s actual=944s ratio=1.93
  sitrep.test.sh green promised=598s actual=1705s ratio=2.85
  release-approval-2.test.sh green promised=275s actual=1016s ratio=3.69
  doctor.test.sh green promised=31s actual=113s ratio=3.65
  setup.test.sh green promised=8s actual=36s ratio=4.50
  root.test.sh green promised=13s actual=38s ratio=2.92
  shell-lint.test.sh red promised=82s actual=187s ratio=2.28
T19 queue ready=2026-11-26T23:08:18Z landed=2026-11-26T23:35:24Z minutes=27.1 runs=10 waited=1167s wait=19.4 prove=7.7 rework=0.0 width=7
  session-sweep.test.sh discarded promised=116s actual=- ratio=-
  session-poker.test.sh discarded promised=188s actual=- ratio=-
  session-sweeper.test.sh green promised=28s actual=77s ratio=2.75
  session-sweep.test.sh green promised=116s actual=141s ratio=1.22
  session-poker.test.sh green promised=162s actual=162s ratio=1.00
  session-poker-2.test.sh green promised=391s actual=353s ratio=0.90
  stop-orders.test.sh green promised=52s actual=157s ratio=3.02
  time.test.sh green promised=16s actual=44s ratio=2.75
  landing-gate.test.sh green promised=104s actual=65s ratio=0.62
  shell-lint.test.sh red promised=106s actual=83s ratio=0.78
T65 queue ready=2026-11-26T23:28:58Z landed=2026-11-26T23:43:15Z minutes=14.3 runs=8 waited=571s wait=9.5 prove=4.8 rework=0.0 width=7
  names.test.sh green promised=6s actual=29s ratio=4.83
  gate.test.sh green promised=154s actual=118s ratio=0.77
  worktree.test.sh green promised=313s actual=245s ratio=0.78
  roster.test.sh green promised=27s actual=30s ratio=1.11
  session-start.test.sh green promised=102s actual=106s ratio=1.04
  setup.test.sh green promised=11s actual=78s ratio=7.09
  alive.test.sh green promised=13s actual=31s ratio=2.38
  shell-lint.test.sh red promised=65s actual=102s ratio=1.57
T32 queue ready=2026-11-26T23:31:07Z landed=2026-11-26T23:57:26Z minutes=26.3 runs=6 waited=933s wait=15.6 prove=10.8 rework=0.0 width=5
  gate.test.sh green promised=79s actual=128s ratio=1.62
  booked.test.sh green promised=60s actual=136s ratio=2.27
  runner-roster.test.sh green promised=51s actual=103s ratio=2.02
  runner-width.test.sh green promised=35s actual=80s ratio=2.29
  session-poker-2.test.sh green promised=560s actual=517s ratio=0.92
  run.test.sh green promised=115s actual=51s ratio=0.44
T33 queue ready=2026-11-26T23:43:50Z landed=2026-11-27T00:11:41Z minutes=27.9 runs=6 waited=902s wait=15.0 prove=12.8 rework=0.0 width=6
  engage.test.sh green promised=150s actual=126s ratio=0.84
  session-start.test.sh green promised=57s actual=81s ratio=1.42
  handoff-file.test.sh green promised=176s actual=177s ratio=1.01
  sitrep.test.sh green promised=598s actual=765s ratio=1.28
  close-out-1.test.sh green promised=468s actual=601s ratio=1.28
  hook-adoption.test.sh green promised=55s actual=53s ratio=0.96
T64 queue ready=2026-11-26T23:53:02Z landed=2026-11-27T00:22:52Z minutes=29.8 runs=8 waited=1267s wait=21.1 prove=8.7 rework=0.0 width=7
  one-reader.test.sh green promised=182s actual=76s ratio=0.42
  units.test.sh green promised=510s actual=196s ratio=0.38
  roster.test.sh green promised=5s actual=9s ratio=1.80
  inbox.test.sh green promised=70s actual=83s ratio=1.19
  binding.test.sh green promised=57s actual=61s ratio=1.07
  session-poker-5.test.sh green promised=382s actual=425s ratio=1.11
  bash-walls.test.sh green promised=394s actual=145s ratio=0.37
  stop.test.sh green promised=225s actual=230s ratio=1.02
T35 queue ready=2026-11-27T00:14:45Z landed=2026-11-27T00:38:25Z minutes=23.7 runs=8 waited=796s wait=13.3 prove=10.4 rework=0.0 width=5
  card.test.sh green promised=297s actual=451s ratio=1.52
  close-out-6.test.sh green promised=180s actual=360s ratio=2.00
  notify.test.sh green promised=196s actual=314s ratio=1.60
  worktree.test.sh green promised=123s actual=226s ratio=1.84
  stop.test.sh green promised=141s actual=294s ratio=2.09
  proof-at-head.test.sh green promised=232s actual=341s ratio=1.47
  bash-walls.test.sh green promised=137s actual=172s ratio=1.26
  shell-lint.test.sh red promised=117s actual=139s ratio=1.19
T31 queue ready=2026-11-26T23:53:09Z landed=2026-11-27T02:29:31Z minutes=156.4 runs=12 waited=4629s wait=77.2 prove=75.4 rework=3.9 width=7
  rehearsal.test.sh green promised=121s actual=181s ratio=1.50
  rehearsal-stop-rule.test.sh green promised=94s actual=121s ratio=1.29
  card.test.sh green promised=251s actual=488s ratio=1.94
  units.test.sh green promised=166s actual=275s ratio=1.66
  session-poker-4.test.sh green promised=575s actual=1173s ratio=2.04
  close-out-3.test.sh green promised=381s actual=720s ratio=1.89
  rehearsal.test.sh green promised=100s actual=475s ratio=4.75
  rehearsal-stop-rule.test.sh green promised=72s actual=358s ratio=4.97
  card.test.sh green promised=242s actual=1340s ratio=5.54
  units.test.sh green promised=361s actual=722s ratio=2.00
  session-poker-4.test.sh green promised=575s actual=2746s ratio=4.78
  close-out-3.test.sh green promised=532s actual=1615s ratio=3.04
T75 queue ready=2026-11-27T01:48:43Z landed=2026-11-27T14:37:07Z minutes=768.4 runs=17 waited=15377s wait=256.3 prove=512.1 rework=0.0 width=6
  canonical-sdlc-evidence-gate.test.sh discarded promised=26s actual=- ratio=-
  dispatch-preflight-5.test.sh discarded promised=175s actual=- ratio=-
  landing-line-2.test.sh discarded promised=465s actual=- ratio=-
  notify.test.sh discarded promised=170s actual=- ratio=-
  reader.test.sh green promised=134s actual=1600s ratio=11.94
  card.test.sh green promised=488s actual=3054s ratio=6.26
  canonical-sdlc-evidence-gate.test.sh green promised=26s actual=725s ratio=27.88
  dispatch-preflight-5.test.sh green promised=175s actual=1383s ratio=7.90
  landing-line-2.test.sh red promised=465s actual=5578s ratio=12.00
  notify.test.sh green promised=374s actual=2315s ratio=6.19
  plan-page.test.sh green promised=67s actual=1508s ratio=22.51
  refuse.test.sh green promised=101s actual=614s ratio=6.08
  sitrep-card.test.sh green promised=137s actual=1616s ratio=11.80
  sitrep.test.sh green promised=598s actual=12440s ratio=20.80
  close-out-4.test.sh green promised=0s actual=16884s ratio=-
  shell-lint.test.sh red promised=393s actual=891s ratio=2.27
  sitrep.test.sh green promised=598s actual=16109s ratio=26.94
T94 queue ready=2026-11-27T14:35:44Z landed=2026-11-27T14:38:18Z minutes=2.6 runs=6 waited=94s wait=1.6 prove=1.0 rework=0.0 width=5
  shell-lint.test.sh discarded promised=393s actual=- ratio=-
  root.test.sh green promised=6s actual=4s ratio=0.67
  roots.test.sh green promised=11s actual=13s ratio=1.18
  shell-lint.test.sh red promised=393s actual=44s ratio=0.11
  root.test.sh green promised=7s actual=4s ratio=0.57
  roots.test.sh green promised=19s actual=10s ratio=0.53
T30 queue ready=2026-11-27T00:12:18Z landed=2026-11-27T14:58:06Z minutes=885.8 runs=24 waited=10631s wait=177.2 prove=136.7 rework=571.9 width=5
  sitrep.test.sh discarded promised=598s actual=- ratio=-
  pr-route.test.sh discarded promised=0s actual=- ratio=-
  units.test.sh green promised=121s actual=372s ratio=3.07
  sitrep.test.sh discarded promised=598s actual=- ratio=-
  pr-route.test.sh discarded promised=0s actual=- ratio=-
  dispatch-preflight-4b.test.sh green promised=172s actual=603s ratio=3.51
  session-poker-5.test.sh discarded promised=293s actual=- ratio=-
  regression-rename.test.sh green promised=22s actual=62s ratio=2.82
  reader.test.sh green promised=99s actual=267s ratio=2.70
  units.test.sh green promised=581s actual=997s ratio=1.72
  sitrep.test.sh green promised=598s actual=5954s ratio=9.96
  pr-route.test.sh green promised=0s actual=5864s ratio=-
  dispatch-preflight-4b.test.sh green promised=455s actual=1194s ratio=2.62
  session-poker-5.test.sh red promised=411s actual=2528s ratio=6.15
  regression-rename.test.sh green promised=37s actual=303s ratio=8.19
  reader.test.sh green promised=135s actual=478s ratio=3.54
  units.test.sh green promised=581s actual=189s ratio=0.33
  sitrep.test.sh green promised=598s actual=1005s ratio=1.68
  pr-route.test.sh green promised=0s actual=1005s ratio=-
  landing-line-1.test.sh green promised=510s actual=956s ratio=1.87
  dispatch-preflight-4b.test.sh green promised=455s actual=216s ratio=0.47
  session-poker-5.test.sh green promised=296s actual=478s ratio=1.61
  regression-rename.test.sh green promised=145s actual=51s ratio=0.35
  reader.test.sh green promised=478s actual=117s ratio=0.24
T38 queue ready=2026-11-27T14:50:22Z landed=2026-11-27T15:24:40Z minutes=34.3 runs=7 waited=491s wait=8.2 prove=16.8 rework=9.3 width=9
  one-reader.test.sh green promised=216s actual=145s ratio=0.67
  spawn-worktree.test.sh green promised=103s actual=314s ratio=3.05
  shell-lint.test.sh red promised=54s actual=114s ratio=2.11
  release-check.test.sh green promised=213s actual=326s ratio=1.53
  landing-line-1.test.sh green promised=510s actual=1003s ratio=1.97
  landing-line-2.test.sh green promised=428s actual=777s ratio=1.82
  units.test.sh green promised=545s actual=266s ratio=0.49
T36 queue ready=2026-11-27T15:10:34Z landed=2026-11-27T15:27:04Z minutes=16.5 runs=4 waited=873s wait=14.6 prove=1.9 rework=0.0 width=6
  one-home.test.sh green promised=22s actual=12s ratio=0.55
  shell-lint.test.sh red promised=66s actual=50s ratio=0.76
  render.test.sh green promised=90s actual=23s ratio=0.26
  proof-at-head.test.sh green promised=175s actual=114s ratio=0.65
T63 queue ready=2026-11-27T15:52:42Z landed=2026-11-27T16:06:22Z minutes=13.7 runs=8 waited=30s wait=0.5 prove=13.2 rework=0.0 width=8
  exits.test.sh green promised=20s actual=21s ratio=1.05
  session-poker.test.sh green promised=81s actual=40s ratio=0.49
  notify.test.sh green promised=164s actual=155s ratio=0.95
  pr-route.test.sh green promised=0s actual=566s ratio=-
  watch.test.sh green promised=243s actual=463s ratio=1.91
  release-approval.test.sh green promised=0s actual=789s ratio=-
  close-out-4.test.sh green promised=0s actual=698s ratio=-
  shell-lint.test.sh green promised=81s actual=61s ratio=0.75
T42 queue ready=2026-11-27T16:21:24Z landed=2026-11-27T16:22:37Z minutes=1.2 runs=4 waited=23s wait=0.4 prove=0.8 rework=0.0 width=7
  words.test.sh green promised=20s actual=20s ratio=1.00
  render.test.sh green promised=18s actual=20s ratio=1.11
  execution-recorder.test.sh green promised=5s actual=9s ratio=1.80
  shell-lint.test.sh green promised=46s actual=48s ratio=1.04
T43 queue ready=2026-11-27T17:09:46Z landed=2026-11-27T17:17:00Z minutes=7.2 runs=4 waited=20s wait=0.3 prove=6.9 rework=0.0 width=8
  sitrep.test.sh green promised=430s actual=413s ratio=0.96
  session-poker.test.sh green promised=44s actual=29s ratio=0.66
  proof-at-head.test.sh green promised=109s actual=103s ratio=0.94
  shell-lint.test.sh green promised=37s actual=46s ratio=1.24
T56 queue ready=2026-11-27T17:28:23Z landed=2026-11-27T17:30:18Z minutes=1.9 runs=5 waited=24s wait=0.4 prove=1.5 rework=0.0 width=8
  release-check.test.sh green promised=107s actual=90s ratio=0.84
  name-scan.test.sh green promised=0s actual=71s ratio=-
  render.test.sh green promised=10s actual=20s ratio=2.00
  doctor-version.test.sh green promised=176s actual=70s ratio=0.40
  commands.test.sh green promised=9s actual=4s ratio=0.44
T69 queue ready=2026-11-27T19:24:24Z landed=2026-11-27T19:26:38Z minutes=2.2 runs=2 waited=28s wait=0.5 prove=1.8 rework=0.0 width=6
  release-check.test.sh green promised=133s actual=104s ratio=0.78
  name-scan.test.sh green promised=71s actual=83s ratio=1.17
T96 queue ready=2026-11-27T18:57:51Z landed=2026-11-27T19:29:02Z minutes=31.2 runs=2 waited=1754s wait=29.2 prove=1.9 rework=0.0 width=4
  shell-lint.test.sh green promised=58s actual=57s ratio=0.98
  shell-lint.test.sh green promised=59s actual=59s ratio=1.00
T95 queue ready=2026-11-27T19:20:22Z landed=2026-11-27T19:31:47Z minutes=11.4 runs=18 waited=377s wait=6.3 prove=5.1 rework=0.0 width=5
  one-reader.test.sh discarded promised=62s actual=- ratio=-
  handoff-file.test.sh discarded promised=171s actual=- ratio=-
  shell-lint.test.sh discarded promised=59s actual=- ratio=-
  release-check.test.sh discarded promised=265s actual=- ratio=-
  shell-lint.test.sh discarded promised=59s actual=- ratio=-
  release-check.test.sh discarded promised=326s actual=- ratio=-
  one-reader.test.sh green promised=62s actual=74s ratio=1.19
  handoff-file.test.sh green promised=239s actual=97s ratio=0.41
  shell-lint.test.sh green promised=59s actual=59s ratio=1.00
  release-check.test.sh green promised=326s actual=133s ratio=0.41
  one-reader.test.sh discarded promised=59s actual=- ratio=-
  handoff-file.test.sh discarded promised=60s actual=- ratio=-
  shell-lint.test.sh discarded promised=38s actual=- ratio=-
  release-check.test.sh discarded promised=90s actual=- ratio=-
  one-reader.test.sh green promised=69s actual=76s ratio=1.10
  handoff-file.test.sh green promised=72s actual=99s ratio=1.38
  shell-lint.test.sh green promised=41s actual=71s ratio=1.73
  release-check.test.sh green promised=105s actual=132s ratio=1.26
T99 queue ready=2026-11-27T19:27:14Z landed=2026-11-27T19:33:28Z minutes=6.2 runs=3 waited=307s wait=5.1 prove=1.1 rework=0.0 width=4
  words.test.sh green promised=22s actual=28s ratio=1.27
  render.test.sh green promised=29s actual=31s ratio=1.07
  shell-lint.test.sh green promised=69s actual=65s ratio=0.94
T98 queue ready=2026-11-27T20:15:46Z landed=2026-11-27T20:20:42Z minutes=4.9 runs=3 waited=25s wait=0.4 prove=4.5 rework=0.0 width=8
  speed-counts.test.sh green promised=236s actual=269s ratio=1.14
  proof-at-head.test.sh green promised=77s actual=118s ratio=1.53
  shell-lint.test.sh green promised=33s actual=55s ratio=1.67
T101 queue ready=2026-11-27T20:47:56Z landed=2026-11-27T20:53:01Z minutes=5.1 runs=3 waited=26s wait=0.4 prove=4.7 rework=0.0 width=8
  speed-counts.test.sh green promised=215s actual=278s ratio=1.29
  proof-at-head.test.sh green promised=111s actual=121s ratio=1.09
  shell-lint.test.sh green promised=54s actual=55s ratio=1.02
T100 queue ready=2026-11-27T20:59:09Z landed=2026-11-27T22:00:06Z minutes=61.0 runs=2 waited=3558s wait=59.3 prove=1.6 rework=0.0 width=7
  release-check.test.sh green promised=67s actual=98s ratio=1.46
  name-scan.test.sh green promised=83s actual=78s ratio=0.94
```

## 2.2.0 — 2026-11-21

This release drives a wave with a fraction of the waiting and the typing, in five themes. The cap on tests counts what
joining lines cannot shrink and deleting code cannot hurt, and it judges this release. The six slow commands take from a
seventeenth to about a tenth of their 2.1.0 time, and **seven commands are still over the 10-second bound**; the person
waived each of them by name (Known limits, first). The run no longer closes, waits, stops or wakes on something that is
not true. A row takes one command to start and none to close. One page says when the person is asked, and the person
waited 138 minutes for this run's asks against wave 51's 364, though they were asked 13 times against 5 (Known limits).
The working principles bionic installs carry two paragraphs the person approved word for word. It is a minor release:
the plan format stays at `canonical_sdlc_version: 15`, and a run begun under 2.1.0 continues under 2.2.0.

**What you do when you upgrade.**
- **Run `/bionic:setup` again, then restart Claude Code with no agent out.** Setup replaces the span between the
  `bionic:principles` markers in your instructions file, and touches no byte outside them; the span now holds "Own the
  code" and "Write for a reader with no context". A session reads that file when it starts, and takes its hooks when it
  starts, so one that was running at the upgrade keeps the 2.1.0 principles and hooks. Exit `claude` and start it again:
  a `/clear` is not a restart.
- **One change of behaviour inside a command.** Within one running command, a line written to the run's log from outside
  it (another session's stop event during a tick, say) is now seen at that command's next append or its next judgment,
  not at its next ask. A judgment still folds the log as it stands when it begins. A script that appends to the log
  while a command runs should not expect the command to see the line before then.
- **Every release card needs each deferral's sentence stated first.** `session-poker.sh finding-move <record>#<n> stated
  '<sentence>'` writes it; a card over a deferral with no sentence is refused before it puts anything, naming the
  finding, and the reply refuses a carry with none.
- **`publish` opens the pull request from your text.** It stops calling `gh pr create --fill`: it reads
  `record/<wave>/pr-summary.md` (three sections you write) and refuses, before it pushes, a missing or empty section.
  `session-poker.sh pr-facts` prints the four sections the reader owns.
- **The close tags the merge.** On a merge the tool has seen, with the release approval in the log, the close tags the
  merge commit `v<release>` and pushes the tag to `origin`. It never moves a tag and makes none without both. A failed
  push holds the close with an ask, and the close runs again once the push can be made.
- **Commits the tool makes carry your configured author.** The landing numbers, the reviews part and the close's reviews
  are committed as the checkout's configured user, and each message says the tool made it.
- **A release judged by a typed word.** `session-poker.sh check-from '<words>' [<commit>]`, on words you typed in a session
  of the run, moves the copy of the release check that every landing is judged by to a commit the working head holds.
  The landing's line and the release card name the judge and whose word set it. A dispatched agent cannot run it.
- **Your release check holds nothing of bionic's.** The command a project declares as `release-check:` is started with
  no hold, so it folds the run's log with its own copy of bionic's libraries. A check that loads bionic's proof library
  costs that fold again; one that does not sees no change.
- **The situation report's fact sheet has one more line,** `tests.cap`, between `tests.whole-run` and `reviews`: the
  release check's cap line from its newest log, or `not measured` before any check has run.

### What shipped

**Room to test.**
- The cap reads the non-whitespace characters of the tracked shell files, tests against code, with tests allowed 1.25
  times the largest of the head's code, the base's and the last release's. Joining lines changes no reading, and a commit
  that deletes code is admitted and so is the next that adds a test. The line reads `test-ratio: <tests>/<code> chars ·
  limit <n> · room <n>`. The release card quotes it on its Tests line and the situation report's fact sheet as
  `tests.cap`, both through the one function that reads it from the check's log.
- The helpers of the worktree library that nothing called are deleted, 295 lines, with the two test lines that pinned
  one of them. The 2.1.0 limit that they stay is gone.

**Nothing waited on is slow.**
- Slowness is caught without a clock. With one variable set, the libraries write a line per whole read of the log, fold,
  parse of the plan, read of its table, status ask, facts answer and gate pass, and a suite counts them for each slow
  command over a fixture of n rows and of 2n rows.
- Each cost was a repetition, and each is cut: one reader answer gives every row's status; in one command the log is
  folded once and the folded facts are written as files under one key that every reader in every process reads by path;
  each answer that depends only on the plan, the facts and fixed commits is computed once and served from the command's
  hold; the judge runs one gate pass for all steps, and the card renders held facts and starts no child to draw them;
  the tick and resume read once, and the sitrep formats its dates without a process each. The commit wall and the
  close's check each open a hold of their own, so the wall folds once where it folded five times, and the close's check
  went from 88.46 s to 19.31 s.
- A held fold is served only to a process whose reader's libraries sum the same as those of the process that folded
  it. A process that loaded another copy of the libraries folds for itself.
- With a pull request open the watcher's pass reads the request's state and runs the tick only when what the tick reads
  has changed. A first quiet pass keeps its look, so the next asks one question and runs no tick, and the pass after the
  merge still reads the run as merged.

**The run manages its edges.**
- The watcher's merge pass and the close refuse while a row of the run has a live writer, and the pass wakes once naming
  the rows out. The close lands no row a writer holds, and its wipe spares a live session's scratch folder.
- A dep on a review row is met when the review is registered and its questions read covered at the head, so no row waits
  for ever on one that never lands. A tick that declines to start an owed regression prints one line with the cause and
  what would let it start.
- A landing is returned, naming the criterion, when its change deletes a test section or quoted words that a criterion's
  eval cites, until the criterion's row differs from the one recorded at dispatch or is waived.
- A ruling and its acknowledgement are events of the run's log, named by row, so a ruling reaches its writer whichever
  session recorded it. A writer is stood down only when its row has landed, and a stand-down for load wakes with the load
  and the writer's name and does not offer the hold verb.

**A row takes one command.**
- `session-poker.sh start <id>` records the birth, renders the brief, makes the tree, and prints the dispatch call whole
  with the one task-list entry the row owes. A row born mid-run owes one entry added at the end of the list.
- A landing closes its row: the roster row, the tree, the record's assumptions appended to the run's. What it owes the
  orchestrator is the stop of the agent.
- One resolver reads a docs path spelled from the project root or from the docs root. Every landing runs the static
  checks over the files the row changed. A brief names a suite whose promise is over the landing bar and leaves it out of
  the landing set. `rule <writer> '<text>' --files+ <path> --suites+ <suite>` widens a row and records the ruling in one
  event, and a successor row is born with the grants. Each refusal of `start`, `rule`, `amend` and the landing's returns
  ends on the command to type, in one `run:` line.

**Asking has one rule.**
- The decision skill is the one page that says whose call it is, with the short form as its default and one question to a
  message; the method's, Step 2's and the dispatch page point to it and state no test of their own. The release card
  draws its decisions heaviest first, each with a recommendation.
- An ask counts against the person from the instant it is put to them, and the scorecard prints the asks put after the
  plan's approval and their minutes. A reply is recorded as the person's when one prompt answers several decisions; the
  cause was the match on the command's text, which a loop of puts never held, and it now reads the instant of the put.
- The working principles gain "Own the code" and "Write for a reader with no context", each word for word as approved.

**Repairs that landed with it.** The static checks that were red at the head are green again; a shared test setup stops
its suite when a helper it loads is missing or its repository was not made, and no shared setup writes through an empty
path; the one-reader check and the proof suite's failed-fold row pass again; the door's five test-ratio rows pass. The
whole run of the tests is started holding nothing, so no suite reads the facts of the command that started it.

Every suite ran whole at `6d523e840da4`, the head this entry is trued at, on 2026-11-22: 138 passed and none failed. The
walk discharged 62 of the 68 criteria at that head; the other six are waived by the person (Known limits).

### Timings

Every time is a wall-clock time as measured on one copy of wave 50's record (11,868 log lines), by the protocol in
`.bionic/tests/w52-speed.md`, on a quiet machine (one-minute load 1.9 to 3.7, no suite running). Each row names the head
its time was taken at:
- **The 2.2.0 median** is the median of three runs from a restored state. Every median was taken at `115cd25fb` (rows T35
  and T56), except the close's check and `ready` before its suites, taken at `2e2b712ce` (row T58). The close's check was
  timed again there because it began to hold its facts after `115cd25fb`. At that head it is 19.31 s, where it was
  88.46 s at `115cd25fb`. `ready` was timed there for the first time. The three runs of a median agree within 0.7 s,
  except resume's first run, 45.69 s, which is 2.4 s above its other two.
- **The one run at `2e2b712ce`** is T58's run of every other command once more, set beside its median. None differs from
  it by a tenth or more. The largest gap is the situation report's: +0.60 s, +5.16%.
- **The 2.1.0 time** is one run of the same command at `75643b752`, taken with another writer's suite on the machine
  (load 3.5 to 4.7), so part of each ratio is the load.

The records are `speed-baseline.md`, `speed-after.md`, `speed-verbs.md` and `speed-close.md`. No time below is rounded.

| command | 2.1.0, at `75643b752` | 2.2.0 median | median taken at | one run at `2e2b712ce` | the 10 s bound |
|---|---|---|---|---|---|
| `resume` from a handoff | 484.85 s | **43.31 s** | `115cd25fb` | 44.46 s | **over** |
| the watcher's first pass, pull request open | 452.92 s | **33.79 s** | `115cd25fb` | 34.10 s | **over** |
| one tick, integrate row open | 454.33 s | **32.42 s** | `115cd25fb` | 32.27 s | **over** |
| the release card's preview | 481.19 s | **29.02 s** | `115cd25fb` | 29.22 s | **over** |
| the close's check, `close-out.sh <plan> check` | | **19.31 s** | `2e2b712ce` | | **over** |
| `ready` before its suites | | **16.45 s** | `2e2b712ce` | | **over** |
| `sitrep` (the fact sheet) | | **11.63 s** | `115cd25fb` | 12.23 s | **over** |
| one checked advance, `current 6 --check` | 82.57 s | 7.76 s | `115cd25fb` | 7.82 s | under |
| `start` | | 6.95 s | `115cd25fb` | 7.03 s | under |
| the commit wall | 55.62 s | 5.61 s | `115cd25fb` | 5.65 s | under |
| `approve` | | 3.14 s | `115cd25fb` | 3.17 s | under |
| `brief` | | 2.46 s | `115cd25fb` | 2.50 s | under |
| `proof-add` | | 2.10 s | `115cd25fb` | 2.12 s | under |
| `decisions` | | 2.07 s | `115cd25fb` | 2.11 s | under |
| the watcher's later passes | | 1.84 s | `115cd25fb` | | under |

A blank 2.1.0 cell is a command the 2.1.0 baseline did not time. The watcher's first pass is the one the protocol times:
its state folder is emptied before every run, so no look is kept. A pass after a first that kept its look made no tick
and took 1.83 to 1.85 s over four passes (one copy, `quiet`, exit 0). The release card's, the tick's, resume's and the
watcher's first pass are one cost, a whole tick's fold. The profile that said what remains of it was not taken again, so
what the 11.63 to 44.46 s of the seven commands over the bound are spent on, by function, is not known. `ready` stops at its
first suite without starting it, so its time runs to the point where the suites would start. Each print was compared with
the print of the run it is set beside. The only differences are clock times, a copy's path, one load reading on the
tick's gate line, and, in the close's check, the installed version and the head of the shipped row.

### The reviews

Rendered from the plan's review and waiver lines, in the order they were registered.

- adversarial review, whole: fail at b8732178 by T39, 2026-11-22T13:14:51Z (`critic-adversarial.md`)
- structure review, whole: flag at b8732178 by T39, 2026-11-22T13:14:59Z (`critic-structure.md`)
- evidence review, whole: flag at b8732178 by T38, 2026-11-22T13:15:16Z (`auditor-evidence.md`)
- adversarial review, piece: flag at 6d523e84 by T39-r2, 2026-11-22T15:04:16Z (`critic-adversarial-2.md`)
- structure review, piece: flag at 6d523e84 by T39-r2, 2026-11-22T15:04:30Z (`critic-structure-2.md`)
- evidence review, piece: pass at 6d523e84 by T38-r2, 2026-11-22T16:12:44Z (`auditor-evidence-2.md`)

### Known limits

Stated first because they are what this release leaves on purpose.
- **Seven commands are over the 10-second bound, and the person waived each of them by name: D36, in their words
  "D36: 1", the option to waive by name and ship.** The waived criteria are AC-4.1, the release card's preview: 29.02 s
  (29.22 s in one later run). AC-4.2, the tick: 32.42 s (32.27 s). AC-4.3, `resume`: 43.31 s (44.46 s). AC-5.1, the
  watcher's first pass: 33.79 s (34.10 s); the waiver judges the criterion on that pass, not on the later passes of
  1.84 s. AC-7.1 for three commands: the close's check, 19.31 s; `ready` before its suites, 16.45 s; the situation report,
  11.63 s (12.23 s). The heads are in the Timings table. The waivers were written when the close's check stood at 88.46 s
  and `ready` was not yet timed, and each names its criterion, so it covers the later times. `sitrep card` and
  `sitrep --line` were not timed, and `proof-add` was timed on a regression proof only.
- **AC-28.2 is not met, and the person waived it: D38, in their words "D38: 1", ship 2.2.0 with the criterion not met and
  its numbers stated.** The criterion asks that this run put fewer asks to the person than wave 51 did, and that the
  person wait fewer minutes for them. The scorecard verb (`landing-report --scorecard`) over both plans, read at
  `6d523e840da4` on 2026-11-22, prints `asks put to you: 13 · 138 min` for this run and `asks put to you: 5 · 364 min`
  for wave 51. The minutes are lower, and the count is not. The walk read 9 asks and 16 minutes earlier
  (`asks-compared.md`), and the count has grown with each ask put since, D38 among them.
- The commit wall's ten-second registration is unchanged, and a commit wall that outruns it still admits the commit
  unjudged. The wall took 5.61 s on a plain `git commit` over this record; the quote-dense 200 KB command that took 23.5
  to 25.5 s in 2.0.0 was not measured again.

What this release changed in the limits of 2.1.0, which stay as 2.1.0's entry wrote them except where this says.
- Gone: the helpers that stayed in the worktree library; the cap that joined lines could lower, and the room that left
  later rows writing joined lines (the lines already joined stay joined); the watcher's pass that was a whole tick every
  five minutes while a pull request is open (its first pass is 33.79 s, its later passes 1.84 s, on the record this
  entry times); the tick that said nothing when it declined to start the regression; the stand-down wake that offered
  `hold` for a writer whose work was not done or for a load stand-down; the ruling sent to a writer before a `/clear` that
  was not shown again, which is now an event of the run's log (not driven live across a clear).
- Every other 2.1.0 limit was not read again against this release's code and stands as 2.1.0 wrote it.

New in this release.
- A session logged in only by `CLAUDE_CODE_OAUTH_TOKEN` cannot dispatch a writer in a bound run. The dispatch wall's
  environment check knows three credentials, `ANTHROPIC_API_KEY`, the config directory's `.credentials.json` and the
  login keychain's entry, and refuses with `credential absent` though the session is logged in. Seen in the walk.
- A session that edits its approved plan with its own tools seals the run: the next commit is refused as changed outside
  the tool. The session may then tell the person to type `! bash …/session-poker.sh accept '<their words>'`, and so typed,
  `accept` refuses, because the words stand in no prompt the person typed. A plain message saying what they accept works.
  Seen in the walk.
- Six events of this run's own log name the test fixture where the person ruled or approved: the approvals of `seal`,
  `judge`, `doctrine-growth` and `reader-paragraph`, and the rulings of D8 and D31. The judge's and the reader
  paragraph's approvals are recorded again under the person's name, and every landing line and the card now name the
  person as the judge's setter. The other four stand under the fixture's name. The tool's verbs cannot record them again,
  and they stand as they are (D39).
- The turn-end stop gate's refusal still says "contract MET" and offers `hold` for every unanswered stand-down order,
  including a load order that `hold` refuses: a stop order carries no cause. The load stand-down counts load the run did
  not make, so each tick can stand one more writer down while the five-minute average is falling.
- `stopped` on a writer that built its row early and has not landed closes its row with the reason `landed` and keeps the
  tree. The pages that tell the orchestrator to run `stopped` after a landing are stale, not wrong.
- A waiver the tool opened and no card has put is not counted against the person's minutes; the Patrol's "on you" count and
  the watcher's rest still read it as the person's.
- Inside one command, a review record rewritten with no log event is not seen, since the judge's record files are not in the
  facts key; a command killed by SIGKILL leaves its held directory behind, and a dead process's directory is refused.
  A debt written mid-command re-folds everything after it, and the card is still drawn by `card.sh release` as a process.
- The watcher's look assumes sub-second file times, and files in `.bionic/tmp` deeper than two levels are not in it.
- Refusals of the landing that end through the runner's own FAIL line (the anchor moved; by-hand conflict, lint and
  stale) give no `run:` line, `usage` of `start`, `rule` and `amend` prints the whole verb list before it, and where the
  command needs a value only the person has it shows the placeholder.
- A close row whose Files name the continuation owns all of it: the close appends none of its sections there.
- No row pins any one of the card's guards against a failed fold alone; the proof suite's row goes red only when all are
  gone.
- A writer that has written its record and committed but has not landed is named by no line of the tick, so the orchestrator finds it only by reading the list of agents.
- When the load on the machine stands down the writer of a close row, the close may write the continuation itself and add to what that writer left.
- The whole run the tick starts by itself inherits the facts the tick holds for its own pass, in a folder the tick removes when the pass ends; no failure from it has been seen.
- A project's declared `regression-command:` is also started holding the command's hold; only the test runner, the
  landing's suites and the project's release check drop it. A derived answer is keyed by the facts and the reader's
  libraries, never by the code that derives it, so the proof and units libraries are outside the held key. A regression
  command that loads bionic's proof library from another copy is served this copy's derived answers. This repository
  declares no regression command.
- A writer's brief names the landing verb, `ready --within …`, with no script before it, and no writer's role file names
  the worktree script. The dispatch page teaches `spawn-worktree.sh create` and never names `start`, which since this
  release makes the tree, renders the brief and prints the call. The rules page says the main skill page's Step 9 holds
  the terminal-disposition rule, which renders into the Step 9 page.
- Four suites promise more than the landing bar's 600 seconds and were left out of landing sets by hand, none split:
  `release-approval.test.sh` (858 s), `rehearsal-failed-review.test.sh` (638 s), `rehearsal-release-waiting.test.sh`
  (630 s) and `close-replay.test.sh`. A landing does not run them; a whole run does.
- 30 debts stand in the run's log by `session-poker.sh debt list`: two items burned of 32. Four of the 30 were raised by
  this release's structure reviews: `row-has-writer`, `row-start-taught`, `reader-lib-sum` and `sheet-measured-keys`.
  The other 26 were raised by earlier waves.

## 2.1.0 — 2026-11-19

This release closes the gaps 2.0.0 shipped with, in five themes. The gate holds: a run changed around the tool is caught
at the next commit, and work stops until the person rules. The release card says what the reader says. A run that is only
waiting costs no model turn: a shell watcher, started by the platform's own hooks, replaces the timed job. The tool pushes
the branch and opens the pull request on the release approval, and sees the merge itself. The release card and the step
advance are about a third of their 2.0.0 time, every target for them is still missed, and the debts and dead code 2.0.0
accepted are mostly gone. It is a minor release: the plan format stays at `canonical_sdlc_version: 15`, and a run begun
under 2.0.0 continues under 2.1.0.

**What you do when you upgrade.**
- **Restart Claude Code once, with no agent out.** The new hook file registers the watcher (`hooks/watch.sh`) on the turn
  end and on session start, and widens the write hook's after-arm from Write to Write and Edit. A session takes its hooks
  when it starts, so one that was running at the upgrade keeps the 2.0.0 hooks. Exit `claude` and start it again: a
  `/clear` is not a restart. `doctor.sh` and the tick both say "exit claude and start it again" when what is on disk is
  newer than what the session loaded. Until you do, a dispatch is refused as "this session was never watched", and the
  refusal names the command that starts a watcher by hand.
- **A timed job left in a session's table now fails.** The `prompt`, `arm` and `disarm` verbs are gone, so a 2.0.0 job
  that fires answers `unknown verb`: delete it once with CronDelete, or restart. Nothing on a clock replaces it.
- **The rule of 1.3.2 is narrowed.** Until now a session with no engaged file was never judged, and the engagement was
  called a consent boundary. That holds now only for a session the seal does not bind. A session bound to an open run has
  its commits judged against it until the run closes or the session binds another through the tool, whatever happens to
  its engaged file, its plan, its log or its binding. Removing, renaming, emptying or replacing any of them with a link
  no longer lifts the commit wall, since the Bash hook believes the binding. The dispatch wall, the write hook, the
  turn-end walls and the watcher still act on the engaged file alone, so with it gone they step aside for that session,
  and its plan edits through the tool are not sealed and read as changed at the next commit.
- **The seal is a trail, not a lock.** A record of the plan's and the log's digests, in plain text in the repository's
  common git directory, written by the tool and checked at every commit. It catches a change made around the tool; it
  does not stop a process that sets out to rewrite it. A run found open with no seal, which is every run open at the
  upgrade, is sealed as found at its first sight: nothing done to it before that is judged.
- **A caught change refuses the commit until you rule.** The refusal names what changed and how, opens an ask on the
  run's register, and names the two replies: `session-poker.sh accept '<your words>'` takes the run as it stands, and
  `abandon '<your words>'` ends it. Each is refused unless the words are ones you typed in a session of the run. A script
  of yours that edits a run's plan or log by hand now meets this refusal at the next commit.
- **Release ends in a pull request.** At task and wave scale the release approval is the consent, `publish` pushes the
  working branch to `origin` and opens the request against the integration branch through `gh`, and you merge it. No path
  of the tool merges into the integration branch. `gh` must be installed and signed in; a failed push or request exits 4
  with the cause and opens an ask for you. The run learns of the merge from the remote.
- **One setting.** `watch-interval:` in `.bionic/config.yaml` sets the watcher's pass, five minutes by default, and a
  value above twenty minutes is refused. A project that never set it needs nothing.
- **Counts that changed.** 41 poker verbs, from 39: `accept`, `abandon`, `judge`, `publish` and `duty` are new, and
  `prompt`, `arm` and `disarm` are gone. 11 hook scripts are registered, from 9.

### What shipped

**The gate holds.**
- The seal library, one resolver of the git home, and the seal written by the log's appender and by the write hook's
  after-arm for Write and for Edit (an Edit seals and does not bind; a write that was denied or failed seals nothing).
- The commit gate compares the bound run with its seal first, ahead of the engagement test and every costly read. The
  binding is recorded beside the seal and believed over the engaged file. Write, Edit or a shell command the wall can
  read as a write or a delete in the seal's home is refused, engaged or not.
- `publish` asks the seal too, before it reads the release approval: a changed run is refused with the gate's words,
  pushes nothing, and opens the same ask.
- No judgment reads a kept fact. The commit gate, the step advance, publish, close-out and the approve verb fold the
  run's facts from the log the seal vouches for and neither read nor write the kept facts file, so a line written into
  it by hand moves none of them. A commit on a copy of this run's log costs about 1.2 s less for it. The tick, the cards
  and the situation report keep the kept file.
- A plan write through the tool is not caught as a change around it. The write hook's before-arm tells the seal the
  digest of the bytes the tool will write, so a log append or a commit that checks the run inside the write reads them
  as the tool's.
- `accept` and `abandon` are verbs. Six honest acts are driven through the gate and none is caught: close-out's archive,
  step 8's wipe, the bind verb, a cleared session engaging again, the step verb's own move down, and a writer's record
  written into the record folder. A run driven by its verbs alone never reads as changed.
- The growth wall reads the commit's own arguments and the adds before it in the same call, so `git add <file> && git
  commit`, `git commit -a` and `git commit <file>` are refused as growth staged in a call of its own is.

**The card tells the record's truth.**
- The release card numbers every open ask that waits on the person, and the reply closes every ask the card numbered and
  none it never showed.
- Four lines are repaired. The bottom line names a criterion owed later and says every criterion is proved only when the
  reader does. A review whose newest reading is a flag, covered at the head, draws no pass mark and says its result. A
  carried finding the log holds no deferral of is counted and named apart from those it does. The sheet of a version-15
  plan names no serves cell. The sitrep's sheet and the card now count a review's mark by one rule.
- Each of the four repairs was reverted in turn with the mutation script, and its suite went red.
- One function says whether an advance to a step would pass, by running the gate's judge in process (`session-poker.sh
  judge <N>…`). The checked advance, the card, the tick and the release card ask it in place of three dry commits through
  the whole wall. Drawn over the copy before and after that change alone, the card differs in one line, the header's
  clock time.

**The window is the person's.**
- `hooks/watch.sh` is registered on the turn end and on session start as a hook that can wake, under a time limit of one
  day. It takes the session's lock, runs one pass of the tick with no model every five minutes, and exits quiet when
  nothing needs the model. It wakes with one line of at most 120 characters when a row is ready with room, an agent has
  reported, an agent is quiet past its cadence, or a reserved request was denied. Near its day's limit, with an agent
  still out, it wakes once so the turn's end replaces it.
- When no agent and no background job is out and the run waits only on the person (no open row, nothing ready, no detached
  run, no pull request open, every open ask the person's), the watch rests at its next pass, spends no turn, and the turn-end hook
  says so once: `bionic watch: stopped - waiting on you; your reply starts it again`. The turn's end after your reply
  starts it again; nothing is typed to restore it.
- The dispatch wall, the turn-end wall, session start and the doctor read the watch record. A watch that is alive or rested
  on purpose admits a dispatch; no record is refused as never watched; a record that says watching over a dead process is
  refused as stopped, and the next turn end says so in one line and starts another. A tick that is already running is seen
  and never started twice.
- A turn-end refusal whose fix is the agent's goes out as one short fixed line with no error look, `bionic: a duty is owed;
  run session-poker.sh duty`, and `duty` prints the whole reason. A refusal whose fix is yours keeps its channel and wins
  when both arise at one turn end. The duty still binds once.
- A wake for a row quiet past its cadence or its duration, and the restart notice, are each said once for their cause, and
  a row dispatched after the newest panel answer is no longer named gone. The timed prompt is deleted with its verbs, its marker and every line of
  resume, handoff, session start, the situation report and close-out that named it.

**The pull request is the road to main.**
- `session-poker.sh publish` checks the release approval at the working head before any network call, pushes, opens the
  request, and records it as a published event; done twice at one head it does nothing the second time. The reader answers
  the run's request (`reader.sh <plan> pr`).
- One library function says whether the working branch is merged, reading the request's state from the host and the
  ancestry against the fetched remote branch, and never moving the local one. A squash or rebase merge counts when the host
  says merged and names a commit the integration branch holds. A request closed unmerged opens an ask. Close-out and step
  8's gate ask it, and close-out's arm that reported a merge that had not happened is gone.
- The situation report names an open request as what the run waits on and offers no ready row. While it is open the
  watcher fetches and stays quiet until the merge can be reached, then the integrate row lands. A tree asked for an
  integrate row is refused, naming the kind; a removed tree is an event the reader reads. The method says pull request at
  every scale.

**Faster, and less to carry.**
- One gate pass is cut: the plan's rows were read 162 times in a pass and are now read once. One pass went from 326.1 s to
  94.5 s on its own copy, and no verdict of the gate's suites changed.
- Resume prints one line as each of its steps starts. When the method is invoked with a handoff file, the engage hook
  hands the model the resume command whole: absolute, through the plugin's hooks folder as it was invoked, in the form
  the Bash wall admits.
- `card.sh opening [<rigor>]` prints the method's opening announcement whole, its first line the line the version
  command prints. A hook of its own, `hooks/opening-line.sh`, also shows that line under the typed command, before the
  model's first word, behind the prefix the host puts before a hook's message (`UserPromptExpansion says:`). It is
  registered on the Skill tool too, which no walk reached. So a model that shows the card as told puts the line in the
  window twice.
- A suite run by this repository's runner or by a landing, and so the whole regression the tick starts, runs without
  the project root or the plugin root of whoever started it.
- Paid: a row's tree has one fold in the reader, a proof's identity one declaration, and the run log's path one function.
  The two landing functions nothing called are deleted with their comments and test groups, each rule they pinned moved
  to the live landing line or dropped with its reason.
- The fix rows this run's own use found: the close replay follows the pages that no longer name the timed job (and the
  method's page paid for the two sentences it gained by three cuts in the same page: the Diagrams caveat's list, the
  Handoff parenthesis and the tail of the resume sentence; `approve doctrine-growth` on a row restores them); a wake is
  said once; the sheet counts a review as the card marks it.
- `debt sites <concept> <kind> "<path>:<line>[, …]" [<plan>]` says a carried debt's sites again: a debt is written once, and
  nothing could correct a site that had drifted.

### Timings

Four timings of the poker's slow verbs, on one copy of the previous wave's record, one run at a time (`speed-baseline.md`,
`speed-after.md`). Before is 2.0.0's code at a10392e14, after is 2.1.0's at 8ad6397a0. **Every target is missed.**

| timing | before | after | target |
|---|---|---|---|
| the release card's preview | 1286.0 s | 355.0 s | 120 s |
| one checked advance, `current 6 --check` | 305.8 s | 87.8 s | 60 s |
| one tick with the integrate row open | 989.9 s | 342.9 s | 120 s |
| `resume` from a handoff | 1100.7 s | 376.9 s | 300 s |

Each is between 0.28 and 0.35 of its before. Each is one run; the baseline's own repeats agreed within 5 percent, and the
machine was no quieter for the after (load averages of 2.5 to 4.1, against 1.6 to 3.0), so the after figures are if
anything somewhat high. The targets are round numbers recorded and carried, not a gate. The next two costs of a gate pass
are `validate_dispatch_ledger`, 69.6 of 131 traced seconds, which reads the whole plan once for each landed or active row
(232 rows), and `matrix_load`'s criterion cover, 21.7 traced seconds. Neither was cut, since only the largest cost of one
pass was in scope. A tick over an unchanged digest cost as much as a full one (343.5 s). The second timing is the largest
of the card's three advances: the card is still about four gate passes.

### The reviews

Rendered from the plan's review and waiver lines, in the order they were registered.

- adversarial review, whole: fail at 358a2df9 by T49, 2026-11-20T03:52:59Z (`critic-adversarial.md`)
- structure review, whole: flag at 358a2df9 by T49, 2026-11-20T03:53:02Z (`critic-structure.md`)
- evidence review, whole: fail at 358a2df9 by T48, 2026-11-20T04:21:13Z (`auditor-evidence.md`)
- adversarial review, piece: flag at 49064dd8 by T49-r2, 2026-11-20T08:43:49Z (`critic-adversarial-2.md`)
- structure review, piece: flag at 49064dd8 by T49-r2, 2026-11-20T08:43:59Z (`critic-structure-2.md`)
- evidence review, piece: flag at 49064dd8 by T48-r2, 2026-11-20T09:51:36Z (`auditor-evidence-2.md`)
- adversarial review, piece: flag at 79b043e7 by T49-r3, 2026-11-20T10:39:01Z (`critic-adversarial-3.md`)
- structure review, piece: flag at 79b043e7 by T49-r3, 2026-11-20T10:39:06Z (`critic-structure-3.md`)
- evidence review, piece: pass at 79b043e7 by T48-r3, 2026-11-20T15:35:58Z (`auditor-evidence-3.md`)

### Known limits

Stated first because they are what this release leaves on purpose.
- A commit that never meets the gate is still not judged: one made by a merge, a cherry-pick, an alias or a script. It
  is older than 2.0.0, and the first item of a wave of its own.
- The commit wall's ten-second registration is unchanged, and a commit wall that outruns it still admits the commit
  unjudged. In 2.0.0 a quote-dense command of 200 KB took 23.5 to 25.5 s; it was not measured again in this release.
- Not done, by decision: notifications (the re-notify of issue 53 among them, and issue 53's other two parts); the rest of
  issue 56 (the date launches, the double fold of adopt, the one-line sitrep wait, and resume's own costs, which wait on
  the timing above); issue 54's proof wait, which holds in its ruling case and not its proof case. The dispatch, write and
  Bash walls still refuse on the error channel, 37 refusals in the previous wave. The lower findings of 2.0.0 stay carried,
  ten of them on their triggers. No criterion passes or fails by time.

What the seal and the gate do not do.
- The seal is a trail, not a lock. A process that sets out to rewrite the seal can, and a shell command the wall cannot
  read (a glob, `rm -rf .git/bionic-*`) can still remove it, after which the run is sealed as found again.
- A shell write that lands between an admitted Write or Edit and its after-arm, with no check between them, is sealed
  with it. The after-arm seals a run found with no seal and logs no line, where the appender logs one. Two plans that
  share one record: only the first is sealed. A binding record is never swept. A writer that waited out the seal's lock,
  and the write hook at its admit of a plan write, each leave a note of the exact bytes beside the seal so the next check
  does not catch them; a note is a plain file, as open as the seal to a process set on writing one.
- Every judgment folds the run's facts fresh from the log, pinned by run-seal's §JUDGED. Two readers that decide no
  commit still read the kept facts file: the release approval verb's check for a stale approval and the dispatch wall's
  check of an approval. The gate's judge sets the collector's facts a second time beside the hook, a copy held equal by
  release-approval's §ASKED rows.
- Only the commit wall believes the binding: the dispatch wall, the write hook, the turn-end walls and the watcher act on
  the engaged file alone, so with it gone a bound session's plan edits through the tool are not sealed and read as
  changed at the next commit.
- The step advance does not compare the run with its seal: its dry commit asks the gate's judge in its own process, so
  a changed run advances as a clean one, while its commits and its publish are still refused.
- The write hook's note covers only bytes it can predict. A write the tool makes in other bytes than the posted content
  or the one-match splice, or one whose permission prompt is held past the minute the note lives, is caught as a change
  if a check lands inside it, and only the person clears it.
- The growth wall does not read stage acts other than add: `git mv`, `git rm`, `git apply --cached`, `update-index` and
  `read-tree` in the same call. A call that stages only through them is judged on the index as it stands.
- The step-8 gate now reaches git, and the host on the squash path.
- A reopened pull request is read open again only by the next fetch. A run delivered but still engaged wakes no model and
  its watcher passes quietly to its day's limit.
- A `/clear` writes a load record that reads as a fresh load in a process that reloaded nothing, so the restart line and
  the watcher's restart wake both go quiet at the first clear after a hook change; restart the process.
- Only three kinds of wake are said once: a row quiet past its cadence or its duration, a row gone, and the restart. The
  gate's, the fill's, the stand-down's and the others are as they were.
- The wake hook was walked in fresh sessions that loaded the checkout's hooks through a plugin folder of links: an hour
  with a writer out and no model turn, thirty minutes resting on the person with none, and a dispatch admitted after the
  reply with nothing typed. Not driven: a full day, a plugin loaded from the plugin cache, a session whose plugin root is
  the checkout itself, the start sources `clear`, `resume` and `compact`, and a watcher inside a dispatched agent.
- The stop line, `bionic watch: stopped - waiting on you; …`, was not seen in a live session: at the turn end where the
  walk's session came to rest nothing was shown, and which rest the watcher read was not recorded. The suite holds it.
- Every stand-down wake says `met: TaskStop it, or keep it up with the hold verb`, also for a writer whose work is not
  done and for a load stand-down the hold verb refuses.
- While a pull request is open the watcher's pass is a whole tick every five minutes, whose cost grows with the record:
  about 343 s on the previous wave's, about 12.5 s on this run's.
- A whole regression the tick starts inherits the hook's environment, and `regression-run` hands its project root and
  plugin root to a project's own regression command; this repository's runner drops them, another project's may not,
  so its tick-started run can be red where a shell's is green.
- The tick says nothing when it declines to start the whole regression because a row is ready or a writer's row is
  open.
- The sheet's count of reviews with no judge still scores a flag as passed, where the card draws it as not passed. The
  sheet's ready set leaves out an integrate row while a request is open, and the fill's own ready set does not, so the two
  can disagree about that row.
- A tick in a fixture that starts a detached regression run can outlive its suite and its world, and the gate's lock wait
  has no bound once the store it waits on is deleted. A repository under a folder that holds a `.bionic` directory
  resolves its project root to that folder, past its own git top level. No page a writer reads says `git stash` is one
  list for every worktree of the repository.
- The release check's cap on test lines left the branch one line of room, so the later fix rows wrote their tests in
  joined lines: run-seal's §JUDGED holds rows of up to 550 characters that check three or four things in one expected
  string, and a red prints the joint value. Nine helpers in `worktree.sh` that only the two deleted landing functions
  called stay, about 340 lines (`_wt_stale_proof`, `_wt_not_current`, `_wt_refuse_not_current`, `_wt_undo_merge`,
  `_wt_shares_a_file`, `_wt_own_merge`, `_wt_undo_failed_fix`, `_wt_undo_arrival_fix`, `_wt_declared_debt`), because
  deleting them takes back the room the row exists to give; their removal needs about 340 lines of room or a higher cap.
- The method's page still spells the opening's rigor as required, so a model with no triple passes one of its own and
  the card prints that rigor as engaged. A relative handoff path is read by the engage hook against the project root
  alone, where resume also reads it against the docs root, so a docs-root spelling gets no resume command handed. The
  step-8 page still says the integrate row runs the push and `gh pr create`, beside the sentence giving both to publish.
- At a tool call on the main thread a refusal shared with the person's wall leaves on exit 2, whose detail is cut at
  twelve lines, so the farm-out refusal's tee form can fall behind the cut.
- The version line names the commit the session loaded, or the installed plugin's, not the working tree's head, so in a
  checkout run in place it can trail the tree. A changed hook file is live only after the process is restarted.
- A ruling sent to a writer before a `/clear` is not shown again to it once the next session adopts it, and the
  writer's acknowledgement verb cannot reach the old session's roster.
- The runner's scrub for a tree without the plugin library (`tests/run.sh`, the worker's `env -u`) is reached by no row.
- This release's check ran under the last tagged release's copy of the check, 1.30.0's, since 2.0.0 has no tag. That
  copy held no Known limits and no landing numbers to the plan (`no plan … names release: 2.1.0`), though the plan names
  it.
- The diagrams, `diagrams/lifecycle.svg` and `diagrams/hook-chain.svg`, are not redrawn for the watcher or the seal: they
  still draw the timed job's marker, and the skill says they are not redrawn. The scale table's "Patrol" column keeps its
  name because `lib/scale.sh` reads it by that name, and comments and usage text in the hooks and libraries still say
  Patrol or stamp. The close replay's CS-2b title and its section's comment still say "disarming".
- The one fold of a row's tree changed two edge cases: the order of rows in the gate's collision line when a row names
  one tree twice with another row's between, and close-out's pending tree removal, which now follows a row's latest tree
  alone. Close-out's tree-branch read still reads every tree line.
- Some suites are not on the landing line and were run once on the final commit instead: the close replay and the replay
  bed are over the bar; eight suites that plant engaged files by hand were not run against the engagement change; the
  suites that render the card or replay its reply were not run on the card's numbered decisions and its "Also yours" lines
  at the row, only in the card pass; and the tick's no-roster refusal has no fixture that reaches it.

Debts that stand, by concept. Their sites were read at 49064dd8a (`debt-sites.md`), and the four raised after it at
79b043e74; each is still the duplication or the unpinned pair it was registered as. The four later ones: the seal's
judgment of a bound run, written in the commit hook and again in publish and missing from the step advance; "is a
handoff", read inline in four places that read a relative path two ways; the skill-name test, copied from the engage
hook into the opening-line hook under a test that holds them equal; and the set of names a suite never sees from its
starter, written at three sites. The others: a process record's claim written three times; the watch record read twice;
the pull request's ask key spelt twice; the bound-session rule written in the Bash hook and the wall library; a
mktemp-redirect-read idiom copied in four places; the gate library's usable-cores line written twice; the working-branch
refusal's word spelt in code and prose and pinned by no test; the rule that a documentation row carries the release,
read in several places; the declared version key and the header grammar, each read separately by the gate, the write
hook and the plan reader; the full pass's green decided in two places; the walk's per-path classification written twice;
the wrapper over the open reds past the floor written twice; a decision's key spelt in two files; the kinds of a
writer's row and of a task's role listed in two files; the common git directory still resolved privately at fourteen
sites (the pin counts them); the line library's loaded-guard copied in many places; the five-case rule for a plan's
version written in the skill and in the gate; and the walk's proof line, which now travels as an event and is read at
the gate but pinned by no evidence-gate suite. Three debts the run found already paid or gone are not limits: the key
reader of the ac block, the open-deferrals reader, and the second reader of the proof line (probably paid, not decided).

Still carried from 2.0.0, unchanged: two rows that write the same file are offered at once unless the later names the other
in its deps; an archived plan read where the archive moved it reads as an open run at step 0; a build row added after the
review rows is no wait of theirs; where the tick takes a reader answer through a pipe, a failed fold reads as an empty
answer; a review row at 15 returns to pending after each reading and a row that names it in its deps waits for ever; the
tick may order a writer stood down while it is inside `spawn-worktree.sh ready` (hold it with `session-poker.sh hold`);
the kept folds of a run's facts are shared by every project and suite of one user under `$TMPDIR`, so another process can
evict a live run's fold and cost the next commit wall about 3 seconds more.

### The release

- The plugin reads 2.1.0, and the help and version pages are rendered from their templates by `agents-src/render.sh`.
- The walk ran: three walks of fresh sessions (the watcher's hour, the rest on the person, the reply and the duty line;
  then the opening, twice more) and a look at every criterion at the settled head, 68 of 68 confirmed (`walk-5.md`).
  AC-9.4 was restated on the person's ruling D38, not waived, after the turn-end duty to run a tick was deleted; its
  not-refused half is seen by a static search and not driven.
- The whole regression is green at 79b043e74, `Gating: 137 passed, 0 failed`, started by the tick under a hook's
  environment (`regression-run-79b043e74f312ebbee15aff75e5d4a9e118c9763.log`).
- The three questions are read at that head: evidence pass, adversarial and structure each a flag with nothing at S1 or
  S2. The Known limits above are trued against them. The reviews part is still the integrate row's to render.
- The 14 findings deferred to this release carry no stated sentence, so `known-limits-part` rendered nothing and the
  Known limits above are written by hand.

### The landing numbers

`landing-report --rows` at 75643b7526e84830b9853d6d5f79053db011bd4c on 2026-11-21T05:29:20Z:

```
landings: queue=58 hand=0 git=0 · ready-to-landed median=6.6m p75=14.6m max=151.0m · runs: green=148 red=2 none=0 discarded=2 red-then-green=0 run=824 reused=0 absent=0 · waited median=130s · killed=0
T3 queue ready=2026-11-19T03:25:23Z landed=2026-11-19T03:25:41Z minutes=0.3 runs=1 waited=8s wait=0.1 prove=0.2 rework=0.0 width=2
  run-seal.test.sh green promised=8s actual=10s ratio=1.25
T35 queue ready=2026-11-19T03:35:15Z landed=2026-11-19T03:37:26Z minutes=2.2 runs=2 waited=8s wait=0.1 prove=2.0 rework=0.0 width=2
  watch.test.sh green promised=28s actual=33s ratio=1.18
  session-poker-2.test.sh green promised=95s actual=122s ratio=1.28
T9 queue ready=2026-11-19T04:09:13Z landed=2026-11-19T04:16:13Z minutes=7.0 runs=3 waited=123s wait=2.0 prove=5.0 rework=0.0 width=1
  canonical-sdlc-governing-skill.test.sh green promised=29s actual=30s ratio=1.03
  run-seal.test.sh green promised=19s actual=18s ratio=0.95
  hook-timeout.test.sh green promised=239s actual=246s ratio=1.03
T26 queue ready=2026-11-19T04:23:17Z landed=2026-11-19T04:28:49Z minutes=5.5 runs=3 waited=253s wait=4.2 prove=1.3 rework=0.0 width=1
  pr-route.test.sh green promised=20s actual=22s ratio=1.10
  reader.test.sh green promised=34s actual=38s ratio=1.12
  render.test.sh green promised=15s actual=17s ratio=1.13
T36 queue ready=2026-11-19T04:28:06Z landed=2026-11-19T04:43:40Z minutes=15.6 runs=3 waited=809s wait=13.5 prove=2.1 rework=0.0 width=1
  stop.test.sh green promised=88s actual=94s ratio=1.07
  patrol-stale.test.sh green promised=3s actual=3s ratio=1.00
  session-sweep.test.sh green promised=22s actual=25s ratio=1.14
T5 queue ready=2026-11-19T04:43:23Z landed=2026-11-19T04:47:57Z minutes=4.6 runs=3 waited=136s wait=2.3 prove=2.3 rework=0.0 width=1
  bash-walls.test.sh green promised=56s actual=55s ratio=0.98
  reader.test.sh green promised=37s actual=33s ratio=0.89
  rehearsal.test.sh green promised=38s actual=49s ratio=1.29
T37 queue ready=2026-11-19T04:52:39Z landed=2026-11-19T04:58:23Z minutes=5.7 runs=2 waited=10s wait=0.2 prove=5.6 rework=0.0 width=2
  watch.test.sh green promised=76s actual=140s ratio=1.84
  sitrep.test.sh green promised=173s actual=334s ratio=1.93
T11 queue ready=2026-11-19T05:00:31Z landed=2026-11-19T05:08:30Z minutes=8.0 runs=3 waited=11s wait=0.2 prove=1.5 rework=6.3 width=1
  run-predicate.test.sh green promised=7s actual=8s ratio=1.14
  cross-gate-agreement-1.test.sh green promised=32s actual=37s ratio=1.16
  binding.test.sh green promised=41s actual=41s ratio=1.00
T8 queue ready=2026-11-19T05:07:43Z landed=2026-11-19T05:10:12Z minutes=2.5 runs=2 waited=60s wait=1.0 prove=0.5 rework=1.0 width=1
  log.test.sh green promised=8s actual=8s ratio=1.00
  run-seal.test.sh green promised=18s actual=19s ratio=1.06
T10 queue ready=2026-11-19T06:17:26Z landed=2026-11-19T07:33:33Z minutes=76.1 runs=2 waited=4138s wait=69.0 prove=7.2 rework=0.0 width=1
  close-out-1.test.sh green promised=238s actual=404s ratio=1.70
  run-seal.test.sh green promised=20s actual=25s ratio=1.25
T7 queue ready=2026-11-19T07:17:06Z landed=2026-11-19T07:51:34Z minutes=34.5 runs=3 waited=1542s wait=25.7 prove=8.8 rework=0.0 width=1
  reader.test.sh green promised=37s actual=38s ratio=1.03
  sitrep.test.sh green promised=300s actual=379s ratio=1.26
  stop.test.sh green promised=103s actual=106s ratio=1.03
T6 queue ready=2026-11-19T07:21:19Z landed=2026-11-19T08:03:11Z minutes=41.9 runs=4 waited=1982s wait=33.0 prove=8.8 rework=0.0 width=1
  bash-walls.test.sh discarded promised=62s actual=- ratio=-
  bash-walls.test.sh green promised=63s actual=61s ratio=0.97
  binding.test.sh green promised=43s actual=42s ratio=0.98
  landing-line-1.test.sh green promised=394s actual=416s ratio=1.06
T38 queue ready=2026-11-19T07:50:29Z landed=2026-11-19T08:16:05Z minutes=25.6 runs=6 waited=781s wait=13.0 prove=12.6 rework=0.0 width=1
  watch.test.sh green promised=118s actual=276s ratio=2.34
  hook-timeout.test.sh green promised=246s actual=240s ratio=0.98
  hooks-closed.test.sh green promised=4s actual=3s ratio=0.75
  doctor-restart.test.sh green promised=195s actual=206s ratio=1.06
  patrol-stale.test.sh green promised=3s actual=3s ratio=1.00
  session-sweep.test.sh green promised=22s actual=22s ratio=1.00
T27 queue ready=2026-11-19T08:03:06Z landed=2026-11-19T08:24:46Z minutes=21.7 runs=3 waited=843s wait=14.1 prove=7.6 rework=0.0 width=1
  pr-route.test.sh green promised=45s actual=58s ratio=1.29
  close-out-1.test.sh green promised=282s actual=358s ratio=1.27
  shell-lint.test.sh red promised=37s actual=38s ratio=1.03
T39 queue ready=2026-11-19T09:59:05Z landed=2026-11-19T10:03:57Z minutes=4.9 runs=5 waited=44s wait=0.7 prove=3.5 rework=0.6 width=1
  dispatch-preflight.test.sh green promised=56s actual=64s ratio=1.14
  dispatch-preflight-3.test.sh green promised=21s actual=21s ratio=1.00
  patrol-revive.test.sh green promised=38s actual=46s ratio=1.21
  session-start.test.sh green promised=24s actual=32s ratio=1.33
  doctor-patrol.test.sh green promised=33s actual=44s ratio=1.33
T41 queue ready=2026-11-19T10:36:40Z landed=2026-11-19T10:40:16Z minutes=3.6 runs=1 waited=21s wait=0.3 prove=3.2 rework=0.0 width=1
  pr-route.test.sh green promised=158s actual=194s ratio=1.23
T31 queue ready=2026-11-19T11:22:55Z landed=2026-11-19T11:31:20Z minutes=8.4 runs=1 waited=426s wait=7.1 prove=1.3 rework=0.0 width=1
  one-reader.test.sh green promised=86s actual=78s ratio=0.91
T12 queue ready=2026-11-19T11:28:13Z landed=2026-11-19T11:34:37Z minutes=6.4 runs=4 waited=208s wait=3.5 prove=2.9 rework=0.0 width=1
  run-seal.test.sh green promised=53s actual=53s ratio=1.00
  bash-walls.test.sh green promised=47s actual=61s ratio=1.30
  canonical-sdlc-evidence-gate.test.sh green promised=24s actual=26s ratio=1.08
  cross-gate-agreement-1.test.sh green promised=28s actual=34s ratio=1.21
T13 queue ready=2026-11-19T12:54:16Z landed=2026-11-19T12:55:48Z minutes=1.5 runs=1 waited=19s wait=0.3 prove=1.2 rework=0.0 width=1
  run-seal.test.sh green promised=65s actual=72s ratio=1.11
T34 queue ready=2026-11-19T13:00:35Z landed=2026-11-19T13:32:20Z minutes=31.8 runs=6 waited=1071s wait=17.9 prove=13.9 rework=0.0 width=1
  worktree.test.sh green promised=52s actual=62s ratio=1.19
  stop-orders.test.sh green promised=18s actual=20s ratio=1.11
  landing-line-1.test.sh green promised=342s actual=398s ratio=1.16
  landing-line-2.test.sh green promised=192s actual=212s ratio=1.10
  spawn-worktree.test.sh green promised=46s actual=59s ratio=1.28
  one-reader.test.sh green promised=79s actual=77s ratio=0.97
T14 queue ready=2026-11-19T13:25:20Z landed=2026-11-19T13:33:53Z minutes=8.6 runs=2 waited=428s wait=7.1 prove=1.4 rework=0.0 width=1
  run-seal.test.sh discarded promised=72s actual=- ratio=-
  run-seal.test.sh green promised=63s actual=74s ratio=1.17
T40 queue ready=2026-11-19T11:20:50Z landed=2026-11-19T13:51:49Z minutes=151.0 runs=10 waited=8219s wait=137.0 prove=14.0 rework=0.0 width=1
  refuse.test.sh green promised=3s actual=6s ratio=2.00
  fold.test.sh green promised=1s actual=3s ratio=3.00
  stop.test.sh green promised=96s actual=112s ratio=1.17
  watch.test.sh green promised=303s actual=309s ratio=1.02
  hooks-closed.test.sh green promised=3s actual=3s ratio=1.00
  refuse.test.sh green promised=6s actual=5s ratio=0.83
  fold.test.sh green promised=3s actual=2s ratio=0.67
  stop.test.sh green promised=112s actual=102s ratio=0.91
  watch.test.sh green promised=292s actual=289s ratio=0.99
  hooks-closed.test.sh green promised=3s actual=2s ratio=0.67
T15 queue ready=2026-11-19T13:47:35Z landed=2026-11-19T13:54:17Z minutes=6.7 runs=2 waited=276s wait=4.6 prove=2.1 rework=0.0 width=1
  run-seal.test.sh green promised=85s actual=86s ratio=1.01
  reader.test.sh green promised=33s actual=39s ratio=1.18
T16 queue ready=2026-11-19T14:03:19Z landed=2026-11-19T14:15:12Z minutes=11.9 runs=4 waited=347s wait=5.8 prove=3.5 rework=2.6 width=1
  run-seal.test.sh green promised=94s actual=103s ratio=1.10
  bash-walls.test.sh green promised=61s actual=63s ratio=1.03
  canonical-sdlc-governing-skill.test.sh green promised=31s actual=30s ratio=0.97
  cmd-class.test.sh red promised=8s actual=9s ratio=1.12
T18 queue ready=2026-11-19T14:18:52Z landed=2026-11-19T14:20:48Z minutes=1.9 runs=1 waited=28s wait=0.5 prove=1.5 rework=0.0 width=1
  plan-page.test.sh green promised=139s actual=87s ratio=0.63
T25 queue ready=2026-11-19T14:30:19Z landed=2026-11-19T14:30:51Z minutes=0.5 runs=2 waited=16s wait=0.3 prove=0.3 rework=0.0 width=2
  commands.test.sh green promised=2s actual=2s ratio=1.00
  render.test.sh green promised=13s actual=14s ratio=1.08
T24 queue ready=2026-11-19T14:48:15Z landed=2026-11-19T15:04:11Z minutes=15.9 runs=1 waited=572s wait=9.5 prove=6.4 rework=0.0 width=1
  sitrep.test.sh green promised=395s actual=384s ratio=0.97
T17 queue ready=2026-11-19T15:13:54Z landed=2026-11-19T15:17:31Z minutes=3.6 runs=2 waited=26s wait=0.4 prove=3.2 rework=0.0 width=1
  run-seal.test.sh green promised=128s actual=132s ratio=1.03
  rehearsal.test.sh green promised=60s actual=57s ratio=0.95
T28 queue ready=2026-11-19T15:26:00Z landed=2026-11-19T15:30:25Z minutes=4.4 runs=2 waited=226s wait=3.8 prove=0.7 rework=0.0 width=1
  scale-profile.test.sh green promised=20s actual=21s ratio=1.05
  render.test.sh green promised=17s actual=17s ratio=1.00
T30 queue ready=2026-11-19T16:01:18Z landed=2026-11-19T16:10:56Z minutes=9.6 runs=3 waited=52s wait=0.9 prove=8.8 rework=0.0 width=1
  spawn-worktree.test.sh green promised=65s actual=79s ratio=1.22
  landing-line-1.test.sh green promised=409s actual=403s ratio=0.99
  reader.test.sh green promised=39s actual=42s ratio=1.08
T32 queue ready=2026-11-19T16:19:27Z landed=2026-11-19T16:22:29Z minutes=3.0 runs=1 waited=145s wait=2.4 prove=0.6 rework=0.0 width=1
  reader.test.sh green promised=38s actual=36s ratio=0.95
T33 queue ready=2026-11-19T17:01:50Z landed=2026-11-19T17:05:02Z minutes=3.2 runs=1 waited=90s wait=1.5 prove=1.4 rework=0.3 width=1
  one-reader.test.sh green promised=68s actual=82s ratio=1.21
T4 queue ready=2026-11-19T17:07:54Z landed=2026-11-19T17:09:39Z minutes=1.8 runs=1 waited=22s wait=0.4 prove=1.4 rework=0.0 width=1
  one-reader.test.sh green promised=80s actual=82s ratio=1.02
T29 queue ready=2026-11-19T17:45:18Z landed=2026-11-19T17:52:09Z minutes=6.8 runs=1 waited=21s wait=0.3 prove=6.5 rework=0.0 width=1
  sitrep.test.sh green promised=386s actual=389s ratio=1.01
T42 queue ready=2026-11-19T18:27:30Z landed=2026-11-19T18:43:25Z minutes=15.9 runs=11 waited=74s wait=1.2 prove=14.7 rework=0.0 width=1
  patrol-revive.test.sh green promised=12s actual=10s ratio=0.83
  patrol-duties-gate.test.sh green promised=48s actual=49s ratio=1.02
  patrol-stale.test.sh green promised=3s actual=4s ratio=1.33
  handoff-file.test.sh green promised=69s actual=67s ratio=0.97
  session-start.test.sh green promised=29s actual=24s ratio=0.83
  stop.test.sh green promised=95s actual=98s ratio=1.03
  session-poker-2.test.sh green promised=109s actual=126s ratio=1.16
  hook-adoption.test.sh green promised=8s actual=9s ratio=1.12
  doctor-patrol.test.sh green promised=34s actual=36s ratio=1.06
  dispatch-preflight-3.test.sh green promised=16s actual=15s ratio=0.94
  close-out-1.test.sh green promised=405s actual=435s ratio=1.07
T43 queue ready=2026-11-19T19:32:13Z landed=2026-11-19T19:32:49Z minutes=0.6 runs=1 waited=20s wait=0.3 prove=0.3 rework=0.0 width=2
  render.test.sh green promised=15s actual=15s ratio=1.00
T22 queue ready=2026-11-19T20:41:09Z landed=2026-11-19T20:48:55Z minutes=7.8 runs=3 waited=91s wait=1.5 prove=6.2 rework=0.0 width=1
  release-approval-2.test.sh green promised=250s actual=346s ratio=1.38
  card.test.sh green promised=179s actual=250s ratio=1.40
  canonical-sdlc-evidence-gate.test.sh green promised=31s actual=28s ratio=0.90
T19 queue ready=2026-11-19T20:41:28Z landed=2026-11-19T20:57:42Z minutes=16.2 runs=2 waited=473s wait=7.9 prove=8.3 rework=0.0 width=1
  release-approval-2.test.sh green promised=346s actual=298s ratio=0.86
  card.test.sh green promised=250s actual=201s ratio=0.80
T20 queue ready=2026-11-19T20:41:22Z landed=2026-11-19T21:10:32Z minutes=29.2 runs=2 waited=1030s wait=17.2 prove=11.2 rework=0.8 width=1
  release-approval-2.test.sh green promised=337s actual=308s ratio=0.91
  sitrep.test.sh green promised=389s actual=361s ratio=0.93
T23 queue ready=2026-11-19T22:06:32Z landed=2026-11-19T22:15:01Z minutes=8.5 runs=4 waited=238s wait=4.0 prove=4.5 rework=0.0 width=1
  canonical-sdlc-evidence-gate.test.sh green promised=29s actual=29s ratio=1.00
  bash-walls.test.sh green promised=57s actual=63s ratio=1.11
  cross-gate-agreement-1.test.sh green promised=38s actual=38s ratio=1.00
  run-seal.test.sh green promised=135s actual=138s ratio=1.02
T53 queue ready=2026-11-19T23:06:29Z landed=2026-11-19T23:14:01Z minutes=7.5 runs=1 waited=436s wait=7.3 prove=0.3 rework=0.0 width=1
  render.test.sh green promised=15s actual=15s ratio=1.00
T55 queue ready=2026-11-19T23:38:51Z landed=2026-11-19T23:46:05Z minutes=7.2 runs=2 waited=22s wait=0.4 prove=6.9 rework=0.0 width=1
  sitrep.test.sh green promised=319s actual=358s ratio=1.12
  sitrep-card.test.sh green promised=51s actual=53s ratio=1.04
T54 queue ready=2026-11-19T23:48:16Z landed=2026-11-19T23:53:45Z minutes=5.5 runs=3 waited=21s wait=0.3 prove=5.1 rework=0.0 width=2
  watch.test.sh green promised=220s actual=307s ratio=1.40
  notify.test.sh green promised=79s actual=109s ratio=1.38
  stop.test.sh green promised=98s actual=92s ratio=0.94
T56 queue ready=2026-11-20T01:17:14Z landed=2026-11-20T01:28:51Z minutes=11.6 runs=3 waited=298s wait=5.0 prove=6.7 rework=0.0 width=1
  session-poker-4.test.sh green promised=259s actual=275s ratio=1.06
  one-reader.test.sh green promised=79s actual=81s ratio=1.03
  shell-lint.test.sh green promised=39s actual=39s ratio=1.00
T46 queue ready=2026-11-20T01:27:00Z landed=2026-11-20T01:42:35Z minutes=15.6 runs=3 waited=714s wait=11.9 prove=3.7 rework=0.0 width=1
  release-check.test.sh green promised=89s actual=94s ratio=1.06
  detect-probes.test.sh green promised=13s actual=15s ratio=1.15
  name-scan.test.sh green promised=106s actual=110s ratio=1.04
T58 queue ready=2026-11-20T01:47:28Z landed=2026-11-20T01:48:54Z minutes=1.4 runs=2 waited=26s wait=0.4 prove=1.0 rework=0.0 width=1
  words.test.sh green promised=13s actual=14s ratio=1.08
  shell-lint.test.sh green promised=38s actual=45s ratio=1.18
T59 queue ready=2026-11-20T03:32:16Z landed=2026-11-20T03:37:33Z minutes=5.3 runs=2 waited=20s wait=0.3 prove=5.0 rework=0.0 width=3
  watch.test.sh green promised=180s actual=296s ratio=1.64
  engage.test.sh green promised=18s actual=21s ratio=1.17
T62 queue ready=2026-11-20T05:24:15Z landed=2026-11-20T05:33:28Z minutes=9.2 runs=1 waited=545s wait=9.1 prove=0.1 rework=0.0 width=1
  cmd-class.test.sh green promised=9s actual=7s ratio=0.78
T63 queue ready=2026-11-20T05:32:57Z landed=2026-11-20T05:34:00Z minutes=1.1 runs=1 waited=59s wait=1.0 prove=0.1 rework=0.0 width=1
  commands.test.sh green promised=2s actual=3s ratio=1.50
T60 queue ready=2026-11-20T06:28:37Z landed=2026-11-20T06:35:10Z minutes=6.5 runs=2 waited=161s wait=2.7 prove=3.9 rework=0.0 width=1
  pr-route.test.sh green promised=207s actual=217s ratio=1.05
  words.test.sh green promised=13s actual=13s ratio=1.00
T66 queue ready=2026-11-20T06:48:51Z landed=2026-11-20T06:51:51Z minutes=3.0 runs=1 waited=142s wait=2.4 prove=0.6 rework=0.0 width=1
  engage.test.sh green promised=39s actual=38s ratio=0.97
T65 queue ready=2026-11-20T06:50:14Z landed=2026-11-20T07:09:21Z minutes=19.1 runs=4 waited=826s wait=13.8 prove=5.3 rework=0.0 width=2
  canonical-sdlc-governing-skill.test.sh green promised=51s actual=51s ratio=1.00
  run-seal.test.sh green promised=161s actual=136s ratio=0.84
  canonical-sdlc-governing-skill.test.sh green promised=37s actual=49s ratio=1.32
  run-seal.test.sh green promised=81s actual=132s ratio=1.63
T67 queue ready=2026-11-20T07:07:16Z landed=2026-11-20T07:26:17Z minutes=19.0 runs=6 waited=539s wait=9.0 prove=10.0 rework=0.0 width=2
  opening-line.test.sh green promised=4s actual=4s ratio=1.00
  hook-timeout.test.sh green promised=277s actual=296s ratio=1.07
  hooks-closed.test.sh green promised=2s actual=3s ratio=1.50
  opening-line.test.sh green promised=3s actual=4s ratio=1.33
  hook-timeout.test.sh green promised=231s actual=294s ratio=1.27
  hooks-closed.test.sh green promised=2s actual=2s ratio=1.00
T69 queue ready=2026-11-20T07:49:16Z landed=2026-11-20T07:50:14Z minutes=1.0 runs=1 waited=21s wait=0.3 prove=0.6 rework=0.0 width=1
  engage.test.sh green promised=38s actual=36s ratio=0.95
T61 queue ready=2026-11-20T08:24:04Z landed=2026-11-20T08:27:06Z minutes=3.0 runs=3 waited=20s wait=0.3 prove=2.7 rework=0.0 width=3
  run-seal.test.sh green promised=102s actual=161s ratio=1.58
  one-reader.test.sh green promised=41s actual=78s ratio=1.90
  bash-walls.test.sh green promised=42s actual=57s ratio=1.36
T71 queue ready=2026-11-20T10:13:10Z landed=2026-11-20T10:16:13Z minutes=3.0 runs=1 waited=20s wait=0.3 prove=2.7 rework=0.0 width=1
  run-seal.test.sh green promised=165s actual=162s ratio=0.98
T70 queue ready=2026-11-20T10:28:39Z landed=2026-11-20T10:31:05Z minutes=2.4 runs=1 waited=20s wait=0.3 prove=0.4 rework=1.7 width=2
  runner-roster.test.sh green promised=21s actual=23s ratio=1.10
T50 queue ready=2026-11-20T20:19:44Z landed=2026-11-20T20:21:11Z minutes=1.4 runs=1 waited=15s wait=0.2 prove=1.2 rework=0.0 width=2
  release-check.test.sh green promised=60s actual=71s ratio=1.18
```

## 2.0.0 — 2026-11-16

This is the one-log release. Every act of a run is written once, to one log, `record/<wave>/run.log`; one reader,
`payload/scripts/reader.sh <plan> <question>`, answers every card, report, brief and gate from it; and the plan holds
only what a person wrote. It answers the kernel spike's count of facts read two ways, and the decision record is ADR-078,
"The record is the truth", promoted into docs/adrs as Proposed, which supersedes ADR-002, ADR-027, ADR-032 and ADR-035.
The plan format moves to `canonical_sdlc_version: 15`, and 2.0.0 reads a run at version 15 and nothing older: the person
ruled a hard cutoff (D44, D48, D49), so the act this wave built to bring a version-14 run forward was used on this run's
own plan and then removed with the reader's translation of older runs, and no such act ships. This is a major release by
the policy above: a `canonical_sdlc_version` bump and an artifact a user must migrate. The one-reader check,
`payload/scripts/one-reader-check.sh`, prints `parsers=0 plan_writers=0 shared_types=0 hook_refusals=0 loader_copies=0
unheard_folds=0 names=0` at 53428ccdf, the release head's code, and the release check's cap on test lines held there:
92913 test lines against 93588 of code (`test-ratio: 92913/93588`).

**Migration.** What a person with an older run, or a script of theirs, meets:
- A version-14 run, one begun under 1.30.0 (its plan at `canonical_sdlc_version: 14`), is finished under 1.30.0 and is
  not read by 2.0.0: finish it through its close before the upgrade. No gate judges it as a run and no session binds
  it, and no act that brings a version-14 run forward to 15 ships. Its plan stays on disk as a document.
- What the hooks do with such a plan, which has no run log, driven at 53428ccdf on a scratch project
  (`T68-r2-drives/drive14.out`): with no session bound, a commit meets no gate and prints no word, and a write to the
  plan on disk is admitted with nothing judged. A new plan written at 14 is refused at the write, naming 15.
  `session-poker.sh bind` refuses the plan as not an open run. A session marker written before the upgrade that names
  it reads as bound to a closed run: both hooks print `bound plan closed — <plan>; this session has no open run` and
  admit. A plan below 14 that a session is bound to is refused at the commit as an unsupported version; with no
  session bound it meets no gate.
- A plan at 15 stays at 15 (T228, T233), driven at 53428ccdf (`T68-r2-drives/version.out`, `values.out`): a write
  that sets its version line to 14 or another value, deletes it, comments it out or misspells its key is refused at
  the write, bound or not. At the commit the gate judges only the plan a session is bound to: once its run's log
  holds a step, a page that does not declare 15, whichever of those edits a shell command made, is refused with
  `commit refused — this run's plan is lowered below 15 (put its version back to 15)`. With no step in its log the
  bound page reads as a closed run: with its version line deleted, commented out or misspelled, or at 14, the commit
  is admitted with `bound plan closed`, and with another value (empty, 51, 13) it is refused as an unsupported
  version. With no session bound, the gate judges none of these pages and admits the commit without a word.
- A new run is written at 15: its header, `## Goal`, `## Tasks` with nine cells (id, step, kind, task, deps, size,
  serves, Files, artifact), a section per row and `## Eval design`. Both gates refuse a plan at 15 that holds a
  `## SDLC State`, `## Verification Matrix` or `## Handoff` section, or a `current:`, `approved-by:`, `abandoned:` or
  `cleaned:` header key, naming each (payload/scripts/lib/plan-read.sh `PLAN_READ_GONE_SECTIONS` and
  `PLAN_READ_GONE_KEYS`). The step, the approvals, the launches, the landings, the proofs, the findings and the asks are
  events of the run's log, written by the poker's verbs; no verb writes the plan. A row waits on the rows and
  approvals its deps cell names, and on the approval its kind implies.
- 29 poker verbs are gone, and a script that calls one meets `poker: unknown verb: <verb>` and the usage: `budget`,
  `confirm-row`, `continuation-fill`, `cover`, `deliver`, `discharge`, `disposition`, `epic-row`, `fill-report`,
  `finding-stated`, `interval-default`, `launch-sync`, `ledger-add`, `ledger-set`, `matrix-render`, `matrix-retier`,
  `matrix-set`, `patrol`, `regression`, `regression-runs`, `row-landed`, `step-field`, `step-line`, `task-set`,
  `task-split`, `tasks-prose`, `wait`, `waive-row` and `window`. 39 remain, and none was added.
- Two hook scripts are gone from hooks/hooks.json, `agent-context-guard.sh` and `stop-guard.sh`; 9 are registered.
- tests/fixtures/refusal-inventory.md is removed: no file of the tree read it since its reader, refuse.test.sh §INV, was
  cut in 5947e68af, and two of its lines named removed verbs as fixes.

### The readings

The eight readings of REQ-12, each a reading and never a gate, printed by `bash payload/scripts/readings.sh <rev>
<record>` from this checkout (`T68-readings.log`, `T68-r2-readings.log`, `T236-readings.log`). 1.30.0 is 7a9633486 read with its run's
record, `record/wave-49-what-a-run-costs`; 2.0.0 is 53428ccdf, whose shell files the release head leaves as they are,
read with this run's record, `record/wave-50-one-log`.
Reading 7 of 1.30.0 is read over that run's recording at 15 in the replay bed,
`tests/fixtures/replay/wave-49-what-a-run-costs` (`T68-readings-49replay.log`): 2.0.0's reader reads no plan at 14, and
over the run's own record it prints 0.

| reading | 1.30.0 | 2.0.0 |
|---|---|---|
| r1_parsers: files that parse a plan or a log outside the reader | 24 | 0 |
| r2_session_poker_verbs | 68 | 39 |
| r3_registered_hook_scripts, r3_over_30pct_in_file, r3_loader_copies | 11, 9, 15 | 9, 9, 0 |
| r4_shell_outside_tests_lines | 101513 | 92879 |
| r5_tests_lines | 102161 | 92913 |
| r6_hand_edit_lines, r6_hand_holds_total_at_close | 0, 3 | 0, not yet: the close writes it in the continuation |
| r7_born_events: the born events the run's record holds, for 2.0.0 those it held when this entry was last edited, so a row born after that makes the count one more | 11 | 164 |
| r8_whole_runs: the whole-run logs the run's record holds, for 2.0.0 those it held when this entry was last edited, so a whole run taken after that makes the count one more | 4 | 5 |

### The walk, the regression, the reviews

- The whole regression: five runs. The second, at 546bc0eb5 after the build rows then in the plan, was
  red on two suites of 134 (`Gating: 132 passed, 2 failed`): hook-timeout and rehearsal-release-waiting; T229 and T230
  were born of it, and neither was a defect a landing made in the product (A-orch.800). The third, at 47159892a, was
  green, and the fourth, at 6480eb685 with every code row of the run landed (T228 to T234 among them), was green,
  `Gating: 134 passed, 0 failed` (`regression-run-6480eb6858f1bcb1f3af16c548855e53402e91c8.log`). The fifth, at
  d0a256229, the head this entry first landed at, was green, `Gating: 134 passed, 0 failed`
  (`regression-run-d0a25622967ec1495a7a1921b34dc881cc9c79a3.log`). The release head differs from d0a256229 by this
  entry's own later edits to CHANGELOG.md and by nothing else.
- The reviews of the whole and of the phases are registered in the run's log and are rendered into this entry by the
  integrate row; the evidence reviews of the flip and of the whole were open when this entry was written.

### The release

- T68 (`T68.md`): this entry, `plugin.json` 2.0.0, the help and version pages rendered by `agents-src/render.sh`,
  `rendered.sha256` refreshed, ADR-078 promoted as Proposed and the four records it supersedes marked, and the text the
  night's rows left saying what no longer stands: the skill's version paragraph and its Diagrams section, step three's
  card, a comment of the field library, the units suite's labels, and the operational rules' line on what merges a
  landed tree. The landing numbers are not printed in this entry.

### The reviews

Rendered from the plan's review and waiver lines, in the order they were registered.

- adversarial review, piece: fail at 9da9d511 by w50-T35, 2026-11-11T01:58:51Z (`critic-adversarial-p1.md`)
- structure review, piece: fail at 9da9d511 by w50-T35, 2026-11-11T01:58:54Z (`critic-structure-p1.md`)
- evidence review, piece: fail at 9da9d511 by w50-T34, 2026-11-11T02:07:45Z (`auditor-evidence-p1.md`)
- adversarial review, piece: fail at c8506be5 by w50-T47, 2026-11-12T12:57:39Z (`critic-adversarial-p2.md`)
- structure review, piece: flag at c8506be5 by w50-T47, 2026-11-12T12:59:13Z (`critic-structure-p2.md`)
- evidence review, piece: flag at c8506be5 by w50-T46, 2026-11-12T13:08:02Z (`auditor-evidence-p2.md`)
- evidence review, piece: fail at 94ecc7f8 by w50-T63, 2026-11-15T08:35:24Z (`auditor-evidence-p3.md`)
- evidence review, piece: fail at e7886805 by w50-T63-r2, 2026-11-15T09:20:28Z (`auditor-evidence-p3-r2.md`)
- adversarial review, piece: fail at 546bc0eb by w50-T64, 2026-11-16T11:19:41Z (`critic-adversarial-p3.md`)
- structure review, piece: flag at 546bc0eb by w50-T64, 2026-11-16T11:21:17Z (`critic-structure-p3.md`)
- adversarial review, whole: flag at 546bc0eb by w50-T67, 2026-11-16T11:41:46Z (`critic-adversarial.md`)
- structure review, whole: flag at 546bc0eb by w50-T67, 2026-11-16T11:42:58Z (`critic-structure.md`)
- evidence review, piece: fail at 97e71dac by w50-T63-r3, 2026-11-16T13:42:03Z (`auditor-evidence-p3-r3.md`)
- evidence review, whole: fail at 97e71dac by w50-T66, 2026-11-16T14:07:27Z (`auditor-evidence.md`)
- adversarial review, piece: fail at 47159892 by w50-T64-r2, 2026-11-16T16:48:34Z (`critic-adversarial-p3-r2.md`)
- structure review, piece: flag at 47159892 by w50-T64-r2, 2026-11-16T16:50:25Z (`critic-structure-p3-r2.md`)
- adversarial review, piece: fail at 6480eb68 by w50-T64-r3, 2026-11-16T20:30:41Z (`critic-adversarial-p3-r3.md`)
- structure review, piece: flag at 6480eb68 by w50-T64-r3, 2026-11-16T20:32:21Z (`critic-structure-p3-r3.md`)
- adversarial review, piece: flag at d0a25622 by w50-T64-r4, 2026-11-16T21:52:54Z (`critic-adversarial-p3-r4.md`)
- structure review, piece: flag at d0a25622 by w50-T64-r4, 2026-11-16T21:53:57Z (`critic-structure-p3-r4.md`)
- evidence review, piece: pass at d0a25622 by w50-T63-r4, 2026-11-16T21:55:46Z (`auditor-evidence-p3-r4.md`)
- adversarial review, whole: pass at d0a25622 by w50-T67-r2, 2026-11-16T21:56:37Z (`critic-adversarial-r2.md`)
- structure review, whole: flag at d0a25622 by w50-T67-r2, 2026-11-16T21:57:50Z (`critic-structure-r2.md`)
- evidence review, whole: fail at d0a25622 by w50-T66-r2, 2026-11-16T22:17:21Z (`auditor-evidence-r2.md`)
- evidence review, whole: pass at e14f464c by w50-T66-r3, 2026-11-17T01:17:17Z (`auditor-evidence-r4.md`)
- adversarial review: waived at e14f464c by Dana Fixture, 2026-11-18T00:14:08Z: "D61: 1 <- I formally waive this"
- adversarial review: waived at 933579cc by Dana Fixture, 2026-11-18T00:42:26Z: "D61: 1 <- I formally waive this"

### Known limits

- The commit gate judges a commit against files under `.bionic/` that any shell command can change, and six such changes to a bound run at 15 end or narrow the judging: after any of the first five each later commit is admitted with nothing judged, after the sixth it is judged only on what an earlier step owes, and no wall refuses the command that made the change. Driven at 53428ccdf on a run at step 6 whose commit is refused as written (`T68-r2-drives/roads.out`): the plan removed or renamed off `.plan.md` (the gate prints `bound plan closed` and `the plan this session is bound to is not on disk … Nothing is validated for this commit`); the session's engaged file removed (silent); the binding rewritten to `plan=none` or to no plan line (the gate prints `run resolved by newest-plan fallback (session unbound)`); the run's log removed, renamed or emptied (silent; the session still reads as bound to an open run); an abandon line or a step 9 appended to the log by hand (the gate prints `bound plan closed`); and, driven at 51f5e93a4 on that run (`T235-drives/steps.out`, `steps-full.out`), a step lower than the run's appended to the log by hand (silent; the session still reads as bound to an open run, at the lower step: a step 0 is admitted with nothing judged, and on a run that holds what steps 1 to 5 owe, each of those steps admits the commit that step 6 refused for its review). A step higher than the run's appended that is not 9 leaves the judging on: a step 7 or 8 is refused for the review as step 6 is. Putting the file back restores the judging (`roads-back.out`); once the engaged file is gone, `session-poker.sh bind` refuses with `NOT-ENGAGED` until the session invokes `/bionic:canonical-sdlc` (critic-adversarial-p3-r3.md findings 1 to 4).
- At version 15 a row waits only on what its deps cell names, so two rows that write the same file, by their Files cells or by amend, are offered at once; name the file, or the other row, in the later row's deps (critic-adversarial-p1.md finding 9; proposed wording, `T68-r2-drives/p1-9.out`).
- The release approval card opens only its approvals and waivers on the register of open asks, not a criterion's row or a finding it puts to you, so it can say you owe four decisions where the register holds two; a reply must answer every decision on the card, but approvals given with the approve verb close the register while a row's decision stays unanswered and nothing holds it until the card is drawn again; answer the card with its reply, or draw it again after approving (critic-adversarial-p1.md finding 10; proposed wording, `T68-r2-drives/p1-10.out`).
- The release approval card can print three things that the reader does not answer. This release's card, drawn at e14f464c3 and approved, prints all three (`release-approval-e14f464c.md`; `card-agreement.md`, D2 to D4; read again at e14f464c3, `T237-looks/`). Its bottom line can say "Every criterion is proved or waived by you." beside criteria the reader holds pending: this card says it while `reader.sh <plan> cell` answered `state=pending` for five criteria, AC-10.3, AC-13.4, AC-14.1, AC-14.2 and AC-16.2, and it answers so for the first four after AC-16.2's waiver (D59); the card's own Tests line counts them as owed, so read the Tests line for what is owed. It marks a review ✅ with no result word whenever the judge reads the question as covered, whatever the review's result (hooks/poker/plan.sh, the card's Reviews lines): this card marks the structure review ✅, and the reader's `reviews` gives its newest structure reading, `critic-structure-r2.md` at d0a25622, as `result=flag`; ask the reader for a review's result, `reader.sh <plan> reviews`. It lists a finding as carried from its review record's `finding:` line when the run's log holds no line of it: of this card's 21 carried findings, 15, each rated S4, have no line in the log and stand on the review records alone, and the reader's `findings` holds the other 6 as `to=defer`; read the review records for a carried finding.
- An archived plan, read where the archive moved it, reads as an open run at step 0 with exit 0, because its record and its log stay in the project; to read a closed run, read its record, or name its plan before it is archived (critic-adversarial-p2.md finding 2; proposed wording, `T68-r2-drives/p2-2.out`).
- A build row added to the Tasks table after the review rows is no wait of theirs unless it is named in their deps, so the tick can offer a review while that build row is still out; when you add a late build row, add it to every review row's deps (critic-adversarial-p3.md finding 2; proposed wording, `T68-r2-drives/p3-2.out`).
- Where the tick takes a reader answer through a pipe, a failed fold of the run's log is read as an empty answer, not refused; a fold fails only when the log cannot be read, so ask the tick again once it can (critic-adversarial.md finding 1; proposed wording, `T68-r2-drives/whole-1.out`).
- A review row at 15 returns to pending after each reading of its question and is never landed by it, so a row that names a review row in its deps waits for ever; name the build rows a doc or merge row waits on, never a review row (hooks/poker/proof.sh, "A REVIEW THAT FOLLOWS THE BUILD GOES BACK TO WAITING"; A-orch.802, A-orch.803).
- The tick may order a writer stood down while it is inside `spawn-worktree.sh ready`, once its record meets its contract, since the stand-down arm reads a met contract (hooks/poker/tick.sh, the STANDDOWN arm; it stands at 1.30.0); keep it up with `session-poker.sh hold <name> '<why>'` until its landing publishes (A-orch.788).
- The commit wall takes about 24 seconds on a quote-dense command of 200 KB, past its 10-second registration in hooks/hooks.json, so the harness cancels it and the commit is admitted unjudged: 23.5 to 23.6 seconds in three runs at 53428ccdf under /bin/bash (`T68-r2-wall-time.log`; 24.2 to 25.5 at 97e71dac5, `T68-wall-time.log`; T229.md measured 24 to 26 seconds at 546bc0eb5 and at 94ecc7f8f). It has stood since 1.18.0's limit of the same command; this release does not close it. AC-5.4 of this release, that the commit gate asks the reader whether the current step's evidence is present at the head, holds for a command the wall reads inside its 10 seconds; on a command like this one the gate's answer is never heard, and no waiver of AC-5.4 is recorded for it.
- The commit wall's check on the growth of the loaded skill text reads what is staged before the Bash call runs, so it sees only growth staged by an earlier call. Driven at 51f5e93a4 on a scratch project whose manifest names bionic, bound to a run at 15 at step 4 that owes nothing else, with `skills/canonical-sdlc/SKILL.md` grown by 2048 B and no approval of `doctrine-growth` in its log (`T235-drives/growth.out`): staged by `git add` in a call of its own, the next call's `git commit` is refused with `commit refused — loaded set grows +2048 B, 1 files (approve doctrine-growth or shrink)`; staged and committed in one call, `git add <file> && git commit`, the walls say nothing and the growth is committed, and the same holds for `git commit -a` and `git commit <file>` with nothing staged, the two the wall's own comment names (payload/scripts/lib/walls.sh, above `validate_net_zero`). The operational rules' "The doctrine is net zero" says the wall refuses growth; for these three spellings it does not. Stage in a Bash call of its own and commit in the next, so the wall reads the growth before the commit.
- The kept folds of a run's facts are 16 files under `$TMPDIR/bionic-facts-<uid>`, shared by every project and suite of one user, so a suite or another project's hook running in the same session can evict a live run's fold, and the next commit wall folds the log again: on this run's log of 11,173 lines at 53428ccdf the facts fold took 972 to 993 ms and the place 2,753 to 2,758 ms with the kept folds absent, against 551 to 560 ms and 99 to 103 ms with them present, about 3 seconds more of the wall's 10 (`T68-r2-live-fold.log`; T229.md). The listed limit of 1.13.0, that a hook which outruns its timeout under load is cancelled and the action admitted, stands with it.
- The skill's two diagrams, `diagrams/lifecycle.svg` and `diagrams/hook-chain.svg`, are not redrawn for version 15: they still draw a plan's state section, its verification matrix and a task row's status, and the skill's Diagrams section says so (A-orch.767).

## 1.30.0 — 2026-11-06

This is the what-a-run-costs release: the gate controls the machine's capacity by what each run costs, and never by how
many agents are running. It answers GitHub issue #51, in which a user project's wave drove an 8-core machine to a
1-minute load of 17 to 34 for eleven minutes, and the three defects and the three findings of the issue's comment, each
by one rule of the control law (D2, ADR-077). The wall now books every command that drives a browser or compiles the app
(D4, D8). A booked run promises the cores its own past runs measured, a class prior until it has any, and a run already
in the measured load is counted once, by its promise fading into the reading (D3, D5, D9, D13). The processor limit
binds with nothing admitted, the oldest waiter goes first when the load falls, the person keeps a reserve core, and the
run stands its newest unlanded writer down when the 5-minute load stays over the share (D6, D7, D12). The principle is
the person's, in their words: "the system needs to be able to detect when resources are getting over-taxed, and
self-regulate", with constants as ceilings and feedback as the safety. ADR-077 records the rulings D2 to D13 and amends
ADR-051's "a `whole` admission runs alone" (a browser or compile run is alone by arithmetic, not by kind, and is owed
its measured cost), ADR-060's "the per-run core promise is the measured suite cost" (a prior now) and wave-33 D4's "no
cores are read from recorded runs" (cores are; memory is not). Every run now also owes one act of consolidation, or a
stated none (D1, D10). This is a minor release by the policy above: new capability, the booked browser and compile
classes, measured cores on the cost line, a reserve for the person and the dial-down. It adds one shim option,
`--class`, one file, `bionic/reserve`, and one field on the cost line that every older reader ignores. There is no new
verb kind, and `canonical_sdlc_version` stays 14. The release check's cap on test lines held, with the headroom it
prints: 102091 test lines against 102206 of code at the head, 115 to spare.

**Migration.** Rows that changed a printed line, a wall or a default a script of yours may meet:
- T1: the reserve defaults to one core, so the share's cores are the share less one on every machine: 6.36 where 7.36
  was, at share 92 on 8 cores. `bionic/reserve`, beside the share file, sets it; a value that is not a non-negative
  number no larger than the machine's cores reads as 1. A script that read 7.36 of room reads 6.36 (A-T1.1 to A-T1.3).
- T6: `session-poker.sh share reserve=<cores>` sets the reserve, and the bare `share` prints one line,
  `share=<n> reserve=<c> cores=<n> room=<r>`, where it printed the lone number. A bad reserve exits 2 with one line and
  writes nothing, `reserve=9` on 8 cores included (A-T6.1 to A-T6.3).
- T4: `playwright test`, `cypress run` and `lighthouse` classify as browser, and `next dev`, `next build` and `next
  start` as compile, bare or behind a package runner. Typed into Bash they are now wrapped into the booking shim, with
  `--class`, and wait at the gate as a suite does; `vitest` joins the suite class beside `jest`. A command the wall
  refused or wrapped before keeps that reading. The key of a heavy command is its first 60 characters (A-T4.1 to
  A-T4.5).
- T5: `booked.sh` takes `--class browser|compile`, forwarded on a detached run's argv; any other word is a usage error,
  exit 2, before any ask (A-T5.1, A-T5.2).
- T2: a lone request is no longer admitted past the processor line. A run on a machine whose load is over the share's
  cores waits where it used to start, and the width ask answers 0 on load, where it floored at 1. A promise fades
  linearly over the 60-second load window at admission, at the room and at the width ask alike, and the room line's
  `promised=` no longer adds a running run's promise to the load that already holds it (A-T2.1, A-T2.7).
- T3: the cost line gains a fourth field, the cores the run measured, `<seconds>:<epoch>:<load>:<cores>`, with the load
  written empty when unknown. A key's next ask is promised those cores by the robust rule the seconds use. A whole run,
  and a browser or compile run before its key has a measurement, is promised the room free at admission,
  max(1, floor(lim − busy − faded)), and no longer the width; the test runner's jobs are capped by its own admitted
  promise (A-T3.1, A-T3.2, A-T3.6, A-T3.7).
- T7: the Patrol's tick, when the 5-minute load exceeds the share's cores and the room is closed, orders STANDDOWN of
  the newest live writer whose row is not landed, one per tick, with `load <5m> over <cores>` on its line, and leaves
  the row pending for the next offer. An admitted run is never ended for load (A-T7.3 to A-T7.8).
- T8: `session-poker.sh sitrep --line` with no plan bound prints its line and nothing on stderr (A-T8.1).
- T16: the test runner's width follows the reserve: 6 jobs at share 92 on 8 cores, where it was 7 (A-T16.1, A-T16.2).
- T17: a measured promise is bounded by the same free room and is never less than one core, so a key measured past the
  line is still admitted; the gate's own polls are not charged to the run, a baseline `times` read at admission being
  subtracted at the end. A hand-written reserve file value of ten characters or more now reads as 1 (A-T17.1, A-T17.4).
- T18, T19 and T5's DC.0: fixtures that assumed the lone admission are re-pinned (below); no product line moved.
- T20: a caller under `set -u` that reads `gate_promise` for a measured key before any scan prints nothing on stderr and
  reads an empty promise list as a sum of 0 (A-T20.2).

### Theme 1 — every heavy command is booked (REQ-1, REQ-2: D4, D8, D13)

- T4 (A-T4.1 to A-T4.6): `cmd-class.sh` is the one place the classes are named, and the wall wraps suite, browser and
  compile. The farm-out wall treats browser and compile as it treated none, so booking is the only change on the
  orchestrator's thread (A-T4.3). `build` stays unwrapped.
- T5 (A-T5.1 to A-T5.6): the shim carries the class to the gate, and a request for a browser or compile run is filed
  `kind=work` with `class=` on it. D4 was ruled "2": no new kind, `whole` stays the test runner's, and AC-2.1 was amended
  with attribution.
- D13 was ruled "2" at Step 4, on the finding that with the lone admission gone a full-width promise waits for an idle
  machine (busy at most 0.36 cores at share 92, reserve 1, 8 cores; A-T2.6). The prior of a whole run, and of a browser
  or compile run before its first measurement, is the room free at admission, and the runner sizes its jobs from it.

### Theme 2 — a run is charged what it costs (REQ-3, REQ-4: D3, D5, D9)

- T3 (A-T3.1 to A-T3.9): `gate_end` reads the children's processor time with `times` in the holder's own shell and
  writes the cores as the cost line's fourth field, capped at the machine's cores and floored at 0.1. This reverses
  wave-33 D4 for cores, on D3's rider that the solution be simple: one builtin and one field. AC-3.2's plant was
  corrected with attribution (A-T3.1): 5.8, 6.0 and 13.0 promise 6.0, which is neither the largest nor the mean.
- T2 (A-T2.1 to A-T2.11): `_gate_faded` is the one function that weights a promise by max(0, 1 − age/60), read at
  admission, at the room and at the width ask; an unknown busy reading counts every promise whole.
- T17 (A-T17.1 to A-T17.10): born of the critic's two S2 findings. The measured promise is bounded by the free room, and
  the baseline `times` is written under the admission's own lock and subtracted at the end: a 2-second idle run after a
  14-second wait now writes 0.1 cores, not 1.93. T17 also burned the reserve-rule and robust-pick debt items (below).

### Theme 3 — the machine's load holds the line (REQ-5, REQ-6, REQ-9: D6, D7, D12)

- T1 and T6 (A-T1.1 to A-T1.4, A-T6.1 to A-T6.5): `_gate_share_cores` is the one site that reads the share and takes the
  reserve from it, so admission, the room, the width ask, `gate_width` and the `share` verb all leave it.
- T2: D12 removed the lone guard from the processor refusal. The oldest waiter is admitted first once the load falls,
  and the landing queue's order is unchanged (AC-5.4). AC-5.3 was corrected with attribution (A-orch.18): an unknown
  memory reading keeps today's rule, and an unknown busy reading counts every promise whole.
- T7 (A-T7.1 to A-T7.9): the dial-down. D7 was ruled "2": hold, then stand the newest unlanded writer down, one per tick,
  never end an admitted run. The sustained signal is the 5-minute load, the one the gate already reads (AC-9.1,
  corrected with attribution). The overshoot while the average lags a stop (A-T7.9) is bounded at the default 20-minute
  Patrol interval.

### Theme 4 — one reader per fact, standing (REQ-7, REQ-8: D1, D10, D11)

- D1 was ruled "1": the consolidation force is a standing requirement, and `steps/9.md` now says so. Every run owes one
  act of consolidation, or a stated none, read from the debt ledger (`burned T<n>` by a row of the run) and, failing
  that, from the continuation's `consolidation: none found — <reason>` line.
- This run's acts: T3 reworded the two stale cost comments in tests/run.sh to name the fourth field, which the code now
  writes. T15 (A-T15.1 to A-T15.7) burned close-criterion-eval: `matrix_close_eval` is the one test of the close's
  criterion: the matrix render hands its set to its awk and `taskof` tests membership, where each kept its own regex. T17 burned reserve-rule
  (`gate_reserve_ok`, one predicate the verb calls) and robust-pick (`_GATE_PICK_AWK`, one awk the two readers include).
  The ledger holds the 14 items adopted and 4 raised by the structure read, 3 burned, 15 open.
- T8 (A-T8.1): the status line's variable is initialised beside its siblings. The defect is bash-version dependent: macOS
  `/bin/bash` 3.2 sets a bare `local` to empty, so the suite never saw it; bash 4.4 and later leave it unset under
  `set -u`. The case runs under the newest bash it finds.

### Fixtures that met the new rules

- T2, T7 and T16 (A-T2.5, A-T2.7, A-T2.9, A-T7.1, A-T16.1): the blast of the reserve default (reserve-blast.log, A-orch.14)
  named landing-line-2, stop and runner-width. Each is re-pinned at the reserve default or plants a reserve of 0 where it
  reads absolute room: landing-line-2's width numbers moved with the aligned count, stop's busy readings went from 7.0 to
  6.0, and runner-width gained case 6i for the default.
- T2: H.4 and WA.3 are inverted in place; H.8 is kept under the corrected AC-5.3 (A-orch.33). Fixtures that leaned on the
  lone admission, §TWO, §NUMBER, §RESUME-KIND, §TERM and §WHOLE-HOLDER among them, are re-planted at a load that leaves
  room for exactly one run.
- T5 (A-T5.4, A-T5.6; A-orch.22): booked.test.sh §DETACH-CEILING's DC.0 held its holder at 6.0 busy cores, which the lone
  admission had admitted; it reads 3.0 now.
- T18 (A-T18.1; A-orch.25): slots.test.sh §RUN B2 planted 7.0 busy cores, and with the lone admission gone its first shim
  waited with no ceiling, for 28 minutes on the whole run. It reads 4.0 now: the first fits under 6.36, the second does not.
- T19 (A-T19.1): session-poker-5.test.sh §ORDER expected the oldest landing answered 3 at share 80 on 8 cores. Two rulings
  together moved it to 2, neither alone: the reserve line of 5.4, and the summed count (1.0 + 3 × 1.61 = 5.83 against 5.4).
  Younger landings still answer 0, so no defect; the section's shape holds.
- T20 (A-T20.1 to A-T20.3): RM.4 and RM.5 pin AC-5.3's unknown-busy clause, red first on a scratch mutant with `num(busy)`
  dropped from `_gate_faded`; CO.5b and CO.5c pin the `set -u` reader, red first at the head.
- AC-3.2's plant, AC-5.3, AC-2.1 and AC-3.3 were corrected with attribution in the requirements, the spec and the plan
  (A-T3.1 and A-orch.20; A-orch.18; A-orch.19).

### The walk, the regression, the critic

- T9 (`walk.md`): the walk at 68ef6f335 drove the issue's three defects, its proposed fix and its comment's three findings
  over scratch fixtures and planted stores. 26 of 26 criteria are CONFIRMED, verdict CONFIRMED. The two drives the wall
  refuses a dispatched agent, the `share` verb and a fixture whole run, were run by the orchestrator from the walk's own
  prepared script.
- The regression: the one whole run, at 68ef6f335 after the last build landing, ran 126 of 128 and was red on two suites
  (`regression-run-68ef6f3350834e887d6cd212c975a114348aabfa.log`). slots.test.sh was killed by the orchestrator after a
  28-minute hang on a fixture that encoded the lone admission (A-orch.25), and session-poker-5.test.sh was red on §ORDER.
  T18 and T19 were born of it and closed both suites. The later commits, T17, T19, T18 and T20, are covered by their rows' own
  suites. A second whole run at the release head is the orchestrator's, after this row lands.
- T11 (`critic-adversarial.md`, `critic-structure.md`): the critic's read of the whole at 68ef6f335. Adversarial failed on
  seven findings. #1 and #2, both S2, are fixed by T17: a measured key over the share's line was never admitted and held
  every other request, and the gate's own polls were charged to the run. #3 to #6, S3, are deferred, each a Known limit
  below. #7, S4, is noted: the `share` verb's header claims both files are as they were on a refused write, but a
  failed reserve write after the share write leaves the share changed. Structure flagged, with no finding and four debt
  lines: reserve-rule and robust-pick, which T17 burned, and class-vocabulary, two lines over six sites, which is carried
  with the ledger. AC-7.3, which fails when a `debt:` line has two sites both landed in the wave, read unproved as
  written and is left to the person at the card.
- T10 (`auditor-evidence.md`, `auditor-evidence-2.md`): the auditor's evidence at 68ef6f335 failed, with 25 of 30 rows
  CONFIRMED, AC-5.3 REFUTED because the corrected criterion's unknown-busy clause had no test, and the four static rows
  pending by design. Its wave verdict is CONFIRMED: every requirement reaches a decision and a criterion. T20 pinned the
  clause, RM.5 red first on a mutant, and the auditor's re-read of that one row at dd9b12e18 passes, AC-5.3 CONFIRMED.

### The release

- T12 (`T12.md`): this entry, `plugin.json` 1.30.0, the help and version pages and `steps/9.md` rendered by
  `agents-src/render.sh`, `rendered.sha256` refreshed, and ADR-077, promoted into docs/adrs from this row's tree as
  Proposed, with ADR-051's and ADR-060's Status naming the amendment. It lands on release-check, render, commands and
  shell-lint. T13 writes the reviews and merges, and T14 closes the run.

### The reviews

Rendered from the plan's review and waiver lines, in the order they were registered.

- adversarial review, whole: fail at 68ef6f33 by w49-T11, 2026-11-07T05:17:45Z (`critic-adversarial.md`)
- structure review, whole: flag at 68ef6f33 by w49-T11, 2026-11-07T05:17:46Z (`critic-structure.md`)
- evidence review, whole: fail at 68ef6f33 by w49-T10, 2026-11-07T06:08:47Z (`auditor-evidence.md`)
- evidence review, piece: pass at dd9b12e1 by w49-T10, 2026-11-07T06:22:47Z (`auditor-evidence-2.md`)
- adversarial review, piece: fail at dd9b12e1 by w49-T21, 2026-11-07T06:49:28Z (`critic-adversarial-2.md`)
- structure review, piece: flag at dd9b12e1 by w49-T21, 2026-11-07T06:49:30Z (`critic-structure-2.md`)
- evidence review, piece: fail at 1c3ada20 by w49-T23, 2026-11-07T07:23:10Z (`auditor-evidence-3.md`)
- adversarial review, piece: flag at f87acbfc by w49-T24, 2026-11-07T08:33:03Z (`critic-adversarial-3.md`)
- structure review, piece: flag at f87acbfc by w49-T24, 2026-11-07T08:33:04Z (`critic-structure-3.md`)
- evidence review: waived at f87acbfc by Dana Fixture, 2026-11-07T15:53:03Z: "all recommended"

### Known limits

Rendered from the plan's deferred findings, each its stated sentence, in the order they were registered.

- A browser or compile run typed with a `cd <tree> || exit 1;` prefix is keyed by the first 60 characters of the whole command, so the heavy commands of one tree share one cost line and a fresh tree starts at the prior; type the command bare, or expect the free-room prior in a new tree.
- The promise fades linearly over 60 seconds while the 1-minute load average rises exponentially, so a fresh admission is under-counted by up to 37 percent through its second minute; the gate may admit one suite more than the law intends beside a fresh heavy run.
- The dial-down stands down the newest unlanded writer by launch time and does not read the gate store, so a stopped writer whose detached run or waiting ask lives on frees little load within the five-minute window, and a tick still over the line stands down another.
- A browser or compile run typed on the orchestrator thread is booked and followed in the foreground, where a suite of the same length is refused and farmed out; the heaviest class the wall knows is the one that stays on the thread.
- The slots suite plants its machine but reads the host's own share and reserve files, so on a host whose share is 82 or lower, or whose reserve is 1.76 or more, its B2 row's first shim is never admitted and the suite hangs the whole run; plant CLAUDE_CONFIG_DIR in the suite, or run it on a default share and reserve until then.

### The landing numbers

`landing-report --rows` at 9b55f229c9285aac7800b40ba1dc0d5a9aca9bbe on 2026-11-07T16:19:22Z:

```
landings: queue=17 hand=6 git=0 · ready-to-landed median=1.4m p75=3.0m max=9.8m · runs: green=46 red=0 none=0 discarded=0 red-then-green=0 run=110 reused=0 absent=0 · waited median=12s · killed=3
T1 queue ready=2026-11-07T02:37:05Z landed=2026-11-07T02:37:51Z minutes=0.8 runs=2 waited=9s wait=0.1 prove=0.6 rework=0.0 width=4
  gate.test.sh green promised=44s actual=25s ratio=0.57
  shell-lint.test.sh green promised=33s actual=37s ratio=1.12
T4 queue ready=2026-11-07T02:37:12Z landed=2026-11-07T02:38:38Z minutes=1.4 runs=3 waited=47s wait=0.8 prove=0.7 rework=0.0 width=4
  cmd-class.test.sh green promised=6s actual=8s ratio=1.33
  background-suite-guard.test.sh green promised=31s actual=23s ratio=0.74
  shell-lint.test.sh green promised=33s actual=37s ratio=1.12
T6 queue ready=2026-11-07T02:46:38Z landed=2026-11-07T02:52:53Z minutes=6.2 runs=2 waited=245s wait=4.1 prove=2.2 rework=0.0 width=2
  session-poker-2.test.sh green promised=102s actual=92s ratio=0.90
  shell-lint.test.sh green promised=39s actual=37s ratio=0.95
T8 queue ready=2026-11-07T02:47:49Z landed=2026-11-07T02:57:36Z minutes=9.8 runs=2 waited=356s wait=5.9 prove=3.9 rework=0.0 width=2
  sitrep.test.sh green promised=225s actual=230s ratio=1.02
  shell-lint.test.sh green promised=39s actual=39s ratio=1.00
T16 queue ready=2026-11-07T03:04:14Z landed=2026-11-07T03:05:04Z minutes=0.8 runs=2 waited=11s wait=0.2 prove=0.7 rework=0.0 width=2
  runner-width.test.sh green promised=8s actual=10s ratio=1.25
  shell-lint.test.sh green promised=30s actual=39s ratio=1.30
T7 queue ready=2026-11-07T03:10:40Z landed=2026-11-07T03:11:33Z minutes=0.9 runs=2 waited=8s wait=0.1 prove=0.8 rework=0.0 width=2
  stop.test.sh green promised=37s actual=44s ratio=1.19
  shell-lint.test.sh green promised=39s actual=38s ratio=0.97
T15 queue ready=2026-11-07T03:20:37Z landed=2026-11-07T03:25:39Z minutes=5.0 runs=3 waited=10s wait=0.2 prove=4.9 rework=0.0 width=3
  close-out-4.test.sh green promised=211s actual=291s ratio=1.38
  session-poker-4.test.sh green promised=109s actual=204s ratio=1.87
  shell-lint.test.sh green promised=20s actual=39s ratio=1.95
T2 queue ready=2026-11-07T03:23:53Z landed=2026-11-07T03:26:26Z minutes=2.5 runs=2 waited=115s wait=1.9 prove=0.6 rework=0.0 width=3
  gate.test.sh green promised=50s actual=28s ratio=0.56
  shell-lint.test.sh green promised=39s actual=37s ratio=0.95
T3 queue ready=2026-11-07T04:39:36Z landed=2026-11-07T04:40:53Z minutes=1.3 runs=3 waited=11s wait=0.2 prove=0.8 rework=0.3 width=3
  gate.test.sh green promised=25s actual=31s ratio=1.24
  runner-width.test.sh green promised=8s actual=10s ratio=1.25
  shell-lint.test.sh green promised=30s actual=35s ratio=1.17
T5 queue ready=2026-11-07T04:52:12Z landed=2026-11-07T04:55:04Z minutes=2.9 runs=2 waited=132s wait=2.2 prove=0.7 rework=0.0 width=2
  booked.test.sh green promised=27s actual=28s ratio=1.04
  shell-lint.test.sh green promised=36s actual=39s ratio=1.08
T9 hand ready=- landed=2026-11-07T05:22:07Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T11 hand ready=- landed=2026-11-07T05:22:07Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T19 queue ready=2026-11-07T05:56:07Z landed=2026-11-07T05:59:06Z minutes=3.0 runs=2 waited=12s wait=0.2 prove=2.8 rework=0.0 width=1
  session-poker-5.test.sh green promised=130s actual=129s ratio=0.99
  shell-lint.test.sh green promised=35s actual=37s ratio=1.06
T17 queue ready=2026-11-07T05:59:02Z landed=2026-11-07T06:01:44Z minutes=2.7 runs=4 waited=15s wait=0.2 prove=2.5 rework=0.0 width=2
  gate.test.sh green promised=55s actual=56s ratio=1.02
  session-poker-2.test.sh green promised=85s actual=89s ratio=1.05
  runner-width.test.sh green promised=10s actual=10s ratio=1.00
  shell-lint.test.sh green promised=35s actual=39s ratio=1.11
T18 queue ready=2026-11-07T06:08:13Z landed=2026-11-07T06:09:18Z minutes=1.1 runs=2 waited=9s wait=0.1 prove=0.9 rework=0.0 width=2
  slots.test.sh green promised=43s actual=55s ratio=1.28
  shell-lint.test.sh green promised=29s actual=37s ratio=1.28
T20 queue ready=2026-11-07T06:18:39Z landed=2026-11-07T06:19:36Z minutes=0.9 runs=3 waited=9s wait=0.1 prove=0.8 rework=0.0 width=3
  gate.test.sh green promised=58s actual=33s ratio=0.57
  runner-width.test.sh green promised=7s actual=10s ratio=1.43
  shell-lint.test.sh green promised=34s actual=36s ratio=1.06
T10 hand ready=- landed=2026-11-07T06:23:13Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T21 hand ready=- landed=2026-11-07T06:50:50Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T12 queue ready=2026-11-07T07:14:27Z landed=2026-11-07T07:15:43Z minutes=1.3 runs=4 waited=11s wait=0.2 prove=1.1 rework=0.0 width=2
  release-check.test.sh green promised=61s actual=64s ratio=1.05
  render.test.sh green promised=15s actual=16s ratio=1.07
  commands.test.sh green promised=2s actual=2s ratio=1.00
  shell-lint.test.sh green promised=36s actual=38s ratio=1.06
T23 hand ready=- landed=2026-11-07T07:24:11Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T22 queue ready=2026-11-07T07:22:36Z landed=2026-11-07T07:28:08Z minutes=5.5 runs=4 waited=12s wait=0.2 prove=5.3 rework=0.0 width=3
  landing-line-1.test.sh green promised=261s actual=320s ratio=1.23
  runner-width.test.sh green promised=12s actual=13s ratio=1.08
  run.test.sh green promised=2s actual=4s ratio=2.00
  shell-lint.test.sh green promised=32s actual=37s ratio=1.16
T24 hand ready=- landed=2026-11-07T08:34:01Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T25 queue ready=2026-11-07T15:59:23Z landed=2026-11-07T16:00:16Z minutes=0.9 runs=2 waited=14s wait=0.2 prove=0.7 rework=0.0 width=2
  background-suite-guard.test.sh green promised=21s actual=27s ratio=1.29
  shell-lint.test.sh green promised=37s actual=39s ratio=1.05
```

## 1.29.2 — 2026-11-05

This is the reads-true release: the six defects and one feature gap a user project reported against 1.29.1 after its epic 23
wave 9 (`ideas/bionic-1.29.2-bugfix-report-20261103.md`). Each defect was two readers of one fact that disagreed, and
each is fixed by moving the fact to the one place its readers already share (D4). The release card's Goals read the
requirement a criterion serves from the matrix, where `matrix-render` writes it (D8, D9). A landing whose row names no
suite owes none, and a row that names none must touch only prose (D10, D11). The project names its prose in its config,
and the floor judge, the review walk and the dispatch wall read one list (D2, D12). A criterion keyed to a doc row waits
for the row's landing (D7), a review row declares the questions it owes (D6), and the born-regression marker reads the
red the run recorded (D13). One ruling outlives the run as a decision. The person's merge word covers a head where proof
is absent, covered or uncovered by content, and never a suite the whole run left red. The card draws it and the gate
honours it through one function, and the floor judge reads the open reds before the head's own coverage (D5, ADR-076,
amending ADR-074's sentence that the word never passes an owed or uncovered suite). This is a patch release by the
policy above: six repairs within the design, and one config key, `prose:`, the gap the report named (D2). There is no
new verb kind, and `canonical_sdlc_version` stays 14. The release check's cap on test lines was paid by a census pass
that culled by the rubric, not by suspending the cap or thinning the proof (D15).

**Migration.** Rows that changed a printed line or a wall a script of yours may meet:
- T1: a `prose:` line in `.bionic/config.yaml`, a comma list of exact paths or `dir/` prefixes, is read beside the
  built-in prose list. A commit that touches only those paths owes no suite and no review. With no `prose:` line the
  list reads as before. An entry holding `*`, `?` or `[` also matches as a case pattern (A-T1.1).
- T2: a queue landing whose ready line recorded `suites=none` reads as a landing with no suite, as a hand landing did.
  The floor judge says `no run of its row's suites is recorded at it` where it said `none has no run recorded at it`.
  The dispatch wall refuses a brief with `Lands-on: none` whose Files name a path the prose list does not hold:
  `bionic: dispatch refused — Lands-on: none, not prose: <path> (add suites or prose:)`, with the full sentence first in
  the detail (A-T2.1).
- T3: over an uncovered floor the regression line reads `unproved`, then `<whole suite's state>; <the judge's reason>`,
  naming the commit no run proved, where it read `uncovered <range>` and the reason (A-T3.10). The owed line gains a
  third field, `needs: the pass — a fix row for <suites>, then the pass (session-poker.sh regression-run)`, and the
  card's Tests line appends the same text (A-T3.3). `proof_merge_ask` is new: it exits 0 on a covered or uncovered
  floor and 2 on an owed one, printing the owed suites (A-T3.1). release-approval.test.sh is split: §JUDGE, §WORD,
  §UNPROVED-ASK and §COVERED run in release-approval-2.test.sh over tests/release-approval.prelude.sh, and a suite that
  imported the release-approval builders reads them from the prelude (A-T3.11, A-T3.13).
- T4: `matrix-render` writes `serves: REQ-<n>` into each AC block from the Eval design's Requirement cell, after
  `provenance:`, and back-fills it into blocks that lack it; a present key is never rewritten (A-T4.1, A-T4.3). The
  release card refuses while any matrix row maps to no requirement, under `--preview` too: `poker: release-approval
  refused — <n> matrix rows map to no requirement (no serves: and no dotted id): run session-poker.sh matrix-render to
  write serves: (<rows>)`. A plan rendered before 1.29.2 with flat or bare ids meets it until `matrix-render` runs. The
  situation report prints `not mapped: <n> rows carry no serves: and no dotted id`, or `mapped by id: <n> rows carry no
  serves:` when it falls back to dotted ids.
- T5: a criterion keyed to task rows is deferred while its owing step equals the current step and a named row is
  neither landed nor dropped. The advance into the row's step and the commits that land the row are admitted with the
  criterion pending; it is demanded once every named row has landed, and at the advance out of the step. Owing step 9
  is excluded, so the close's own rule stands (A-T5.1). `matrix_row_deferred` takes a fifth argument, read from the new
  `matrix_owing_open`.
- T6: `task-add <id> 6 review … --questions q,q` declares the questions a review row owes and writes ` · questions:
  q,q` into its task cell; the records owed and the dispatch wall's dealt set read it. A repeated or unknown question is
  a usage error, exit 2, and a mix of the two roles' questions at double rigor is refused (A-T6.1, A-T6.2). Without the
  operand the rigor's full deal stands.
- T7: `task-add … --born regression:<suite>` is admitted on the red verdict a whole run recorded, before any
  proof-add, and writes `of=run@<12-hex>` on the row's state-block line (A-T7.4). Where nothing backs it and a red
  run's log with `dirty=0` is on disk, the refusal names the line to run: `task-add refused — born: regression <suite>
  names no red the machine recorded; proof-add the red run's log first: bash <hooks>/session-poker.sh proof-add
  regression <log>; the plan is unchanged.` (A-T7.1).
- T15: at a head past a floor proof whose owed suites no later landing ran green, the regression reads `owed` where it
  read `uncovered`, whatever the commits past the floor, and also where the whole run's head is not in the branch's
  history. The card draws no merge decision there, and `proof_merge_ask` exits 2 (A-T15.2, A-T15.3).
- T13: seven test sections are culled by the census rubric: card.test.sh §Section 3, §Section 4 and §ABBR;
  sitrep-card.test.sh §PURPOSE, §REASONS and §SKILL; units.test.sh §5. tests/CENSUS.md records each with its kind. card
  §Section 4's `over_budget` helper moved beside `cols()`, since later sections read it (A-T13.3).

### Goals read what is authored (REQ-1: D8, D9)

- T4 (A-T4.1 to A-T4.8): `serves:` is written by the render from the Eval design, and one mapper, `_plan_ac_req` in
  lib/plan.sh, is spliced into both theme readers, so the release card and the situation report group the matrix by the
  requirement each row serves. A dotted id is the fallback, said once. A row that maps to nothing is named, and the
  card refuses to print `Goals — 0 of N reached` over it. The report's `0 of 6` over 30 of 36 CONFIRMED cannot print.

### No suite named none, and the project names its prose (REQ-2, REQ-7: D2, D10, D11, D12)

- T1 (A-T1.1 to A-T1.5): `lib/prose.sh` owns the built-in paths and the project's `prose:` entries, `prose_list` and
  `prose_path`. The floor judge and the review walk read them beside the docs root and the tracked docs home.
- T18 (A-T18.1 to A-T18.6): born of the critic's S3 finding, D16 ruled fix. `prose_list` prints the docs root and the
  tracked docs home as `dir/` entries after the built-in paths, so `prose_path` alone is the predicate the floor
  judge, the past-F walk and the dispatch wall ask; the two prefix arms in `proof.sh` are gone, and
  `_facts_tracked_prefix` with them. dispatch-preflight-5 §LANDS-NONE LN.5 and LN.6 and bash-walls-egd §PROSE-6 pin
  a `docs/adrs/` path and a path under `docs-root:` admitted at dispatch, red first. A docs-relative record path stays
  refused at both sites, as it always was at the judge.
- T2 (A-T2.1 to A-T2.4): the landing-record fold maps a ready line's `none` to no suite once, for hand and queue
  landings alike, and the hand-only arm is gone. The dispatch wall refuses `Lands-on: none` over non-prose Files by
  `prose_path`. The critic found the wall does not read the judge's whole predicate, which also excuses the docs root
  and the tracked docs home (finding 2, below).

### The merge word is honoured (REQ-3: D5, ADR-076)

- T3 (A-T3.1 to A-T3.13): `proof_merge_ask` is the one function the card's draw and the gate's honour read. On an
  uncovered floor its line names the commit no run proved, so the person reads what they accept before they give the
  word. release-approval-2.test.sh §WORD pins the states table, so each state of the floor reads the same exits at the
  card and at the gate. T3 burned the carried debt item merge-unproved-decision-number into
  `proof_merge_decision`.
- T15 (A-T15.1 to A-T15.6): born of the critic's S2 finding. The floor judge dropped the open reds in two uncovered
  arms, so a red floor followed by one unproved landing read uncovered and the word waived a known red. The judge now
  asks the past-F walk for its closes first and judges the commits only when no red is open. release-approval-2.test.sh
  §OWED-FIRST pins it, red at the base first.
- ADR-076 records the rule and amends ADR-074's Status line.

### The doc row's criterion waits (REQ-4: D7)

- T5 (A-T5.1 to A-T5.4): `matrix_owing_open` says whether a row a criterion names is still open, and the deferral reads
  it at its three call sites, `matrix_unruled`, the gate's matrix loop and `rr_rows`, not the five the spec named. T5
  burned the carried debt item matrix-table-rows: `rr_rows` reads the table through `matrix_table_rows`.

### Records per reader (REQ-5: D6)

- T6 (A-T6.1 to A-T6.7): a review row's declared questions are the records it owes and the set the dispatch wall
  deals, read through the new `units_questions`. The wall honours a declaration only inside what the rigor deals the
  dispatched role, so a wrong-role dispatch cannot reach the other role's question.

### The red's order is said (REQ-6: D13)

- T7 (A-T7.1 to A-T7.5): `born_floor_backing` gains its third backing, the red verdict at a commit on the working
  branch, and `born_red_log` names the log a refusal sends the user to. steps/5.md, through its template, says in the
  paragraph on the red that the log is proof-added before the fix row's `task-add`. Three unpinned clauses left the
  paragraph to keep its size; the `advisory-exceeded:` sentence stays in operational-rules.md (A-T7.3).

### No new second reader, and the consolidation force (REQ-8: D3, D14, D15)

- D3 was ruled "2": no new standing rule, and REQ-8 holds it, measured by the critic's structure read.
- D14 was ruled "1", read as consolidation in its many forms. The standing force is chartered for 1.30.0 in
  `ideas/consolidation-force.md`, and this run burned the two carried items its rows already edited: T3
  merge-unproved-decision-number and T5 matrix-table-rows.
- D15 was ruled "2". T13 (A-T13.1 to A-T13.7) culled seven sections by the rubric, 184 net shell test lines, each
  catcher of a kept section proved by a mutation probe on a scratch clone. It fell short of the row's round target of
  400; the measured need was 68 lines (A-orch.11, A-orch.12). The rubric yielded nothing in the other seven suites read.
- The structure read raised two debt lines: prose-predicate (the wall's and the judge's prose tests) and
  role-question-deal (`poker_questions_dealt` beside the wall's derivation), and the adversarial re-read a third,
  open-reds-past-f. T18 burned prose-predicate, so the ledger stands at 14: fourteen in, three raised, three burned.
  AC-8.2 holds at that count; AC-8.3 asks for 13 and is the close's to read.

### Fixtures that met the new rules

- T14 (A-T14.1 to A-T14.3): born of the first whole run's red. bash-walls-egd §PROSE-CONFIG-3b now reads the unproved
  floor line the card asks the word on, `pc_floor` keeping the third field. dispatch-preflight-4b LO5 stays an
  admission case with prose-only Files, since the refusal over a non-prose path is dispatch-preflight-5 §LANDS-NONE's.
  Four lines changed, net zero.
- T15 (A-T15.5): session-poker-3 57c and session-poker-5 CK-8r2-b re-pinned to the unproved line. Their fixtures'
  floors owe no suite, so the owed-first judge leaves them unproved, every assertion kept.
- T3 (A-T3.5, A-T3.11, A-T3.13): the split moved four census lines under a release-approval-2.test.sh heading;
  asks.test.sh §SHARED reads its six builders from the prelude. JUDGE-2b and JUDGE-2d were inverted, and JUDGE-2e pins
  the merge decision absent.
- T4 (A-T4.8, A-T4.9): release-approval.test.sh part 1 gained §GOALS-REFUSE, and tests/lib/plan-fixture.sh a `bare`
  variant, the report's reproduction.
- T5 (A-T5.2, A-T5.3): canonical-sdlc-evidence-gate's 9g was inverted, and the old 9h and 9i are 9m and 9n.
- T13 (A-T13.7): the seven culls, each recorded in tests/CENSUS.md with its kind.

### The walk, the regression, the critic

- T8 (`walk.md`): the walk at 999c8e6cd drove the report's six reproductions and the feature gap over scratch fixtures.
  21 of 21 criteria are CONFIRMED, verdict CONFIRMED. The plan verbs the wall refuses a dispatched agent were run by the
  orchestrator from prepared scripts (A-orch.16). That the wall screens the typed text and not the verb reached is
  carried to the continuation.
- The regression: the first whole run (D1), at 999c8e6cd after the last build landing, ran 124 of 128 and was red on four
  suites by one assertion each: bash-walls-egd, dispatch-preflight-4b, session-poker-3 and session-poker-5
  (`regression-run-999c8e6cd….log`). T14 was born of it for the first two. The other two were the critic's S2 finding,
  and T15 closed them. The second whole run, at 227313af4 after T15, ran 128 of 128 green
  (`regression-run-227313af4….log`), and the run at the release head 19242438d, after T18 and this entry, the same
  (`regression-run-19242438d….log`).
- T9 (`critic-evidence.md`, `critic-adversarial.md`, `critic-structure.md`): the critic's read of the whole at
  999c8e6cd. Adversarial failed on one S2: the merge word waived a suite the whole run left red once a later landing was
  unproved. T15 fixed it, and T16 re-reads T15 as a piece. Finding 2, S3 on: the dispatch wall reads a path the judge
  excuses as prose as code, and refuses the row. It was put as D16, fix now or defer, and ruled fix: T18 is its row,
  and T19 re-reads T18 for evidence. Finding 3 is an S4 note on a stale comment in card.test.sh. Evidence failed: 18 criteria CONFIRMED,
  AC-2.3 and AC-8.1 REFUTED on finding 2, AC-7.1 and AC-7.3 UNVERIFIABLE until T14 landed, and AC-8.2 and AC-8.3 owed
  at the close; its wave verdict REFUTED on the S2. Structure flagged, with no finding and the two debt lines above.

### The release

- T10 (`T10.md`): this entry, `plugin.json` 1.29.2, the help and version pages rendered by `agents-src/render.sh`,
  `rendered.sha256` refreshed, and ADR-076, promoted into docs/adrs from this row's tree, with ADR-074's Status naming
  the amendment. It lands on release-check, render, commands and shell-lint. T11 opens the pull request and writes the
  reviews, and T12 closes the run.

### The reviews

Rendered from the plan's review and waiver lines, in the order they were registered.

- adversarial review, whole: fail at 999c8e6c by w48-T9, 2026-11-05T07:37:17Z (`critic-adversarial.md`)
- structure review, whole: flag at 999c8e6c by w48-T9, 2026-11-05T07:37:23Z (`critic-structure.md`)
- evidence review, whole: fail at 999c8e6c by w48-T9, 2026-11-05T07:38:02Z (`critic-evidence.md`)
- evidence review, piece: pass at 227313af by w48-T16, 2026-11-05T08:46:24Z (`critic-evidence-2.md`)
- adversarial review, piece: flag at 227313af by w48-T16, 2026-11-05T08:46:28Z (`critic-adversarial-2.md`)
- structure review, piece: flag at 227313af by w48-T17, 2026-11-05T08:53:16Z (`critic-structure-2.md`)
- evidence review, piece: flag at 047c014e by w48-T19, 2026-11-05T16:13:14Z (`critic-evidence-3.md`)
- evidence review, piece: flag at 047c014e by w48-T19, 2026-11-05T16:14:33Z (`critic-evidence-3.md`)

### Known limits

None. The first pass's one deferred finding, the dispatch wall and the floor judge disagreeing on what is prose, was moved to fix on D16 and fixed by T18.

### The landing numbers

`landing-report --rows` at 01eecc091ad38f6be00e6e5d20bd832e8b8f08ab on 2026-11-05T15:03:32Z:

```
landings: queue=11 hand=0 git=0 · ready-to-landed median=6.4m p75=11.9m max=103.8m · runs: green=70 red=2 none=0 discarded=1 red-then-green=0 run=128 reused=0 absent=0 · waited median=83s · killed=5
T1 queue ready=2026-11-05T04:03:04Z landed=2026-11-05T04:03:52Z minutes=0.8 runs=2 waited=9s wait=0.1 prove=0.7 rework=0.0 width=3
  bash-walls-egd.test.sh green promised=37s actual=38s ratio=1.03
  shell-lint.test.sh green promised=38s actual=38s ratio=1.00
T2 queue ready=2026-11-05T04:21:46Z landed=2026-11-05T04:23:15Z minutes=1.5 runs=3 waited=9s wait=0.1 prove=1.3 rework=0.0 width=2
  canonical-sdlc-evidence-gate-2.test.sh green promised=64s actual=75s ratio=1.17
  dispatch-preflight-5.test.sh green promised=32s actual=36s ratio=1.12
  shell-lint.test.sh green promised=38s actual=40s ratio=1.05
T6 queue ready=2026-11-05T04:52:19Z landed=2026-11-05T05:03:37Z minutes=11.3 runs=4 waited=473s wait=7.9 prove=3.2 rework=0.2 width=4
  session-poker-4.test.sh discarded promised=132s actual=- ratio=-
  session-poker-4.test.sh green promised=149s actual=194s ratio=1.30
  dispatch-preflight-5.test.sh green promised=35s actual=49s ratio=1.40
  shell-lint.test.sh green promised=33s actual=42s ratio=1.27
T7 queue ready=2026-11-05T05:23:31Z landed=2026-11-05T05:36:01Z minutes=12.5 runs=8 waited=359s wait=6.0 prove=6.5 rework=0.0 width=3
  session-poker-4.test.sh green promised=198s actual=192s ratio=0.97
  words.test.sh green promised=13s actual=13s ratio=1.00
  render.test.sh green promised=17s actual=18s ratio=1.06
  shell-lint.test.sh green promised=45s actual=39s ratio=0.87
  session-poker-4.test.sh green promised=167s actual=197s ratio=1.18
  words.test.sh green promised=13s actual=12s ratio=0.92
  render.test.sh green promised=18s actual=18s ratio=1.00
  shell-lint.test.sh green promised=41s actual=41s ratio=1.00
T5 queue ready=2026-11-05T05:48:41Z landed=2026-11-05T05:50:44Z minutes=2.0 runs=2 waited=83s wait=1.4 prove=0.7 rework=0.0 width=2
  canonical-sdlc-evidence-gate.test.sh green promised=34s actual=35s ratio=1.03
  shell-lint.test.sh green promised=36s actual=39s ratio=1.08
T13 queue ready=2026-11-05T06:11:38Z landed=2026-11-05T06:16:15Z minutes=4.6 runs=11 waited=24s wait=0.4 prove=4.2 rework=0.0 width=3
  card.test.sh green promised=42s actual=45s ratio=1.07
  units.test.sh green promised=27s actual=32s ratio=1.19
  stop.test.sh green promised=22s actual=39s ratio=1.77
  stop-orders.test.sh green promised=17s actual=18s ratio=1.06
  canonical-sdlc-governing-skill.test.sh green promised=32s actual=34s ratio=1.06
  principles-item.test.sh green promised=97s actual=75s ratio=0.77
  slots.test.sh green promised=68s actual=66s ratio=0.97
  sitrep-card.test.sh green promised=48s actual=48s ratio=1.00
  session-poker-5.test.sh green promised=126s actual=127s ratio=1.01
  runner-roster.test.sh green promised=24s actual=23s ratio=0.96
  shell-lint.test.sh green promised=39s actual=40s ratio=1.03
T3 queue ready=2026-11-05T04:49:38Z landed=2026-11-05T06:25:55Z minutes=96.3 runs=15 waited=3081s wait=51.4 prove=43.4 rework=1.5 width=4
  release-approval.test.sh green promised=531s actual=591s ratio=1.11
  canonical-sdlc-evidence-gate-2.test.sh red promised=57s actual=77s ratio=1.35
  shell-lint.test.sh green promised=29s actual=41s ratio=1.41
  release-approval.test.sh red promised=535s actual=610s ratio=1.14
  canonical-sdlc-evidence-gate-2.test.sh green promised=60s actual=74s ratio=1.23
  shell-lint.test.sh green promised=42s actual=42s ratio=1.00
  release-approval.test.sh green promised=363s actual=471s ratio=1.30
  canonical-sdlc-evidence-gate-2.test.sh green promised=64s actual=74s ratio=1.16
  shell-lint.test.sh green promised=29s actual=42s ratio=1.45
  release-approval.test.sh green promised=434s actual=468s ratio=1.08
  canonical-sdlc-evidence-gate-2.test.sh green promised=78s actual=76s ratio=0.97
  shell-lint.test.sh green promised=43s actual=39s ratio=0.91
  release-approval.test.sh green promised=388s actual=460s ratio=1.19
  canonical-sdlc-evidence-gate-2.test.sh green promised=54s actual=71s ratio=1.31
  shell-lint.test.sh green promised=35s actual=40s ratio=1.14
T4 queue ready=2026-11-05T04:59:44Z landed=2026-11-05T06:43:30Z minutes=103.8 runs=8 waited=4224s wait=70.4 prove=17.8 rework=15.5 width=4
  session-poker-4.test.sh green promised=183s actual=215s ratio=1.17
  sitrep.test.sh green promised=234s actual=259s ratio=1.11
  release-approval.test.sh green promised=599s actual=580s ratio=0.97
  shell-lint.test.sh green promised=42s actual=45s ratio=1.07
  session-poker-4.test.sh green promised=99s actual=218s ratio=2.20
  sitrep.test.sh green promised=122s actual=253s ratio=2.07
  release-approval.test.sh green promised=408s actual=488s ratio=1.20
  shell-lint.test.sh green promised=31s actual=42s ratio=1.35
T14 queue ready=2026-11-05T07:35:47Z landed=2026-11-05T07:38:58Z minutes=3.2 runs=3 waited=11s wait=0.2 prove=3.0 rework=0.0 width=4
  bash-walls-egd.test.sh green promised=39s actual=41s ratio=1.05
  dispatch-preflight-4b.test.sh green promised=121s actual=180s ratio=1.49
  shell-lint.test.sh green promised=42s actual=40s ratio=0.95
T15 queue ready=2026-11-05T07:57:17Z landed=2026-11-05T08:05:33Z minutes=8.3 runs=6 waited=11s wait=0.2 prove=8.1 rework=0.0 width=4
  release-approval-2.test.sh green promised=80s actual=154s ratio=1.93
  session-poker-3.test.sh green promised=51s actual=93s ratio=1.82
  session-poker-5.test.sh green promised=102s actual=155s ratio=1.52
  release-approval.test.sh green promised=488s actual=484s ratio=0.99
  canonical-sdlc-evidence-gate-2.test.sh green promised=71s actual=80s ratio=1.13
  shell-lint.test.sh green promised=40s actual=38s ratio=0.95
T10 queue ready=2026-11-05T08:42:33Z landed=2026-11-05T08:48:57Z minutes=6.4 runs=8 waited=255s wait=4.2 prove=2.1 rework=0.0 width=4
  release-check.test.sh green promised=71s actual=63s ratio=0.89
  render.test.sh green promised=11s actual=16s ratio=1.45
  commands.test.sh green promised=1s actual=1s ratio=1.00
  shell-lint.test.sh green promised=25s actual=38s ratio=1.52
  release-check.test.sh green promised=40s actual=64s ratio=1.60
  render.test.sh green promised=10s actual=17s ratio=1.70
  commands.test.sh green promised=1s actual=3s ratio=3.00
  shell-lint.test.sh green promised=24s actual=39s ratio=1.62
```

## 1.29.1 — 2026-10-27

This is the one-pass release: the four small fixes of the 1.30.0 charter's Phase 0, so that no run pays five whole
passes for one (`ideas/bionic-1.30.0-charter.md`). 1.29.0 ran five whole runs of 127 suites where one or two carried
information, and three of them were started because a changelog or a test arm landed. The charter's two themes are the
run's: proof is sized to what landed, and the verb and the text say what shipped. One ruling outlives it as a decision.
A whole run proves the tree it ran on, and a landing that moved no code is proved by the pass before it. A head whose
commits since the pass are all prose, or release-set commits with the release check passing and the five suites that
read the release set green at them, reads `green at <F8>, <n> landings since moved no code`, and the card, the judges,
the tick and the run verb ask no second pass for it (D3, D7, ADR-075, amending ADR-074's reading of "ran here"). D7
reopened D3 on the critic's one S2 finding and was ruled by Chris Lehman. Around it the Step-7 refusal names the pass
and the verb that starts it (D4), the two regression paragraphs state the shipped rule (D5), and `promote` writes its
copy in the checkout it runs from (D6). This is a patch release by the policy above: the pass is sized, the exit
renamed, two paragraphs corrected and one verb's target moved. There is no new verb and no new kind.
`canonical_sdlc_version` stays 14.

**Migration.** Rows that changed what a script of yours may meet:
- T1: past a green pass whose landings since moved no code, the full pass's state prints `green at <F8>, <n> landings
  since moved no code` (`1 landing since moved no code` for one), where it printed `red at <F8>, <n> landings before
  this head`. The release card's `whole suite:` line, the sitrep's `whole run` and the continuation carry it. At F the
  line is still `green at <F8>`, and a head past a code commit keeps the red line byte for byte.
- T2: at such a head the tick starts no whole run and prints no `regression-run started` line. `regression-run` refuses
  there with exit 1, runs nothing and writes no log: `poker: REFUSED — the full pass already proves <h12>: green at
  <F8>, <n> landings since moved no code, its log <log>. A pass runs where code lands, and the next whole run is at the
  head a landing of code makes: land it with spawn-worktree.sh ready. Nothing was run and no log was written.`
- T3: the Step-7 refusal on an unproved head carries `needs: the pass — wait for it (the tick starts it once no row is
  ready), or start it: session-poker.sh regression-run` where it named the card's reply. `proof_unproved_needs` takes
  an optional fourth argument, the step. With `8` or none it prints the card's reply as before.
- T4: `promote` run from a linked worktree writes the tracked copy under that worktree and nothing under the main
  checkout, and its line ends `is promoted to <to> in <tree>.` The already-holds line adds `The tree is <tree>.` From
  the main checkout both lines are unchanged.
- T12: a release-set commit reads `release` only when its check passes at it and release-check, shell-lint, render,
  commands and words each have a green `ev=verdict` at that exact commit in the landing record. A release row whose
  Lands-on does not name the five reads red past the pass and pays a whole run or the merge-unproved word.
  `_proof_release_readers` and `_proof_release_proved` are new.

### Proof sized to what landed (D3, D4, D7, ADR-075)

- T1 (`T1-report.md`): the full pass's state reads green past F when every landing since moved no code by the judge's
  own walk, and the one printer carries it to every surface.
- T2 (`T2-report.md`): the tick and the run verb read that printer, so neither starts a whole run that a landing of no
  code does not need.
- T3 (`T3-report.md`): the Step-7 refusal names the pass and the verb that starts it, and the Step-8 refusal the card's
  reply, through one printer of the exit.
- T12 (`T12-report.md`): a release-set commit is release only with its readers green at it, so a release landing that
  changed what a suite reads cannot read green on the check alone. Born of `critic-adversarial.md#1` under D7, it
  carries the two evidence arms that closed `critic-evidence.md#1` and `#2`.

### The verb and the text say what shipped (D5, D6)

- T4 (`T4-report.md`): `promote` reads its source where the record lives and writes its copy in the checkout it runs
  from, so ADR-075's tracked copy was written in this release row's own tree.
- T5 (`T5-report.md`): the regression paragraphs of operational-rules.md and steps/5.md state the rule that shipped,
  the step file through its template and the renderer.

### Fixtures that met the new rules

- T1 (`T1-report.md`): session-poker-4's §CUR7-COVERED, the two rehearsal suites, the shared whole-run reader FA-3 and
  release-approval's red world pinned a prose or release landing past the pass as red. Each was rewritten to the new
  rule, red first and then green.
- T11 (`T11-report.md`): sitrep.test.sh WH3 and WH4 pinned the old red line, and their landings held only the run's
  record files because the fixture wrote into a missing directory. They now commit README.md and CHANGELOG.md and read
  green, and WH5 pins the red line at a code landing. Born of the first whole run's red.
- T12 (`T12-report.md`): door-cover, units, door-card and the rehearsal laid a check at a release commit and no
  readers. Each now lays the five greens, in the suite or through `door_readers`.

### The walk, the regression, the critic

- T6 (`walk.md`): the walk at 5e90ae1e, its parts 4 and 5 driven at 1db103fd once that pass was green. A docs head past
  F read green on the card, the printer and the tick's guard, the card asked no merge, and `regression-run` refused
  naming the pass. A code head read red, drew the merge ask and started the tick's run. Ten criteria are CONFIRMED.
  AC-2.1 and AC-2.2 are UNVERIFIABLE, because the two exit lines were read from the printer and no `current` refusal
  carrying them could be driven on a scratch commit, so the walk's verdict is UNVERIFIABLE.
- The regression: three whole runs, each started by the orchestrator. The first, at 5e90ae1e, the last build landing,
  ran 126 of 127 and was red on sitrep.test.sh WH3 and WH4, which pinned the old line; T11 was born of it. The second,
  at 1db103fd after T11, a test landing and so a code landing by the cover basis, ran 127 of 127 green. The third, at
  d328d73d after T12, ran 127 of 127 green (`regression-run-5e90ae1e….log`, `regression-run-1db103fd….log`,
  `regression-run-d328d73d….log`).
- T7 (`critic-evidence.md`, `critic-adversarial.md`, `critic-structure.md`): the critic's read of the whole at
  1db103fd. Adversarial failed on one S2: the full pass read green over a release-set landing that changed files suites
  read, tests/release-check.test.sh, the command pages and the integrity manifest among them, with only the release
  check at it. D7 reopened D3 on it, and Chris Lehman ruled the second shape, release reads with its readers, which T12
  built. The same record rated an S4 on the Step-7 exit's "wait for it" at task scale, where nothing starts the tick.
  Evidence flagged two S4 holes, AC-4.3's arm unable to fail and REQ-1's passed-at-F condition unpinned, and T12's two
  arms closed both. Structure raised no finding and carried three debt lines. The critic re-read T12 as a piece at
  d328d73d (`critic-evidence-2.md`, `critic-adversarial-2.md`). Evidence passed, with both mutants re-run and the wave
  verdict CONFIRMED. Adversarial flagged two S3 findings, deferred and stated as this entry's Known limits.

### The release

- T8 (`T8.md`): this entry, `plugin.json` 1.29.1, the help and version pages rendered by `agents-src/render.sh`,
  `rendered.sha256` refreshed, and ADR-075, promoted into docs/adrs from this row's tree. It lands on the five suites
  that read the release set (D7), so its landing records the greens the judge reads. T9 opens the pull request and
  writes the reviews, and T10 closes the run.

### The reviews

Rendered from the plan's review and waiver lines, in the order they were registered.

- adversarial review, whole: fail at 1db103fd by w47-T7, 2026-10-27T03:29:43Z (`critic-adversarial.md`)
- structure review, whole: flag at 1db103fd by w47-T7, 2026-10-27T03:29:44Z (`critic-structure.md`)
- evidence review, whole: flag at 1db103fd by w47-T7, 2026-10-27T03:30:18Z (`critic-evidence.md`)
- adversarial review, piece: flag at d328d73d by w47-T7, 2026-10-27T15:45:38Z (`critic-adversarial-2.md`)
- evidence review, piece: pass at d328d73d by w47-T7, 2026-10-27T15:45:43Z (`critic-evidence-2.md`)

### Known limits

Rendered from the plan's deferred findings, each its stated sentence, in the order they were registered.

- A release row landed by hand never reads release: its reader verdicts are written inside the row, not at the merge the judge asks, so such a head reads red on the full pass and pays a whole run or the merge-unproved word.
- A commit that touches CHANGELOG.md alone reads prose with no suite asked, though release-check.test.sh reads the real CHANGELOG.md; the version pair and the release card cover the likely breaks, and an edit to a released entry pinned text escapes until the next whole run.

### The landing numbers

`landing-report --rows` at 7bb36e7831e2a3ffd86a94d81dd7521114997461 on 2026-10-27T16:03:49Z:

```
landings: queue=8 hand=1 git=0 · ready-to-landed median=2.7m p75=5.8m max=32.2m · runs: green=30 red=1 none=0 discarded=0 red-then-green=0 run=79 reused=0 absent=0 · waited median=11s · killed=0
T4 queue ready=2026-10-26T23:42:18Z landed=2026-10-26T23:42:38Z minutes=0.3 runs=1 waited=11s wait=0.2 prove=0.1 rework=0.0 width=4
  roots.test.sh green promised=9s actual=8s ratio=0.89
T1 queue ready=2026-10-27T00:52:29Z landed=2026-10-27T01:24:42Z minutes=32.2 runs=4 waited=928s wait=15.5 prove=16.8 rework=0.0 width=4
  proof-at-head.test.sh green promised=20s actual=39s ratio=1.95
  release-approval.test.sh green promised=308s actual=502s ratio=1.63
  proof-at-head.test.sh green promised=39s actual=38s ratio=0.97
  release-approval.test.sh green promised=524s actual=502s ratio=0.96
T3 queue ready=2026-10-27T01:34:03Z landed=2026-10-27T01:35:57Z minutes=1.9 runs=2 waited=50s wait=0.8 prove=1.1 rework=0.0 width=3
  canonical-sdlc-evidence-gate-2.test.sh green promised=61s actual=63s ratio=1.03
  shell-lint.test.sh red promised=28s actual=39s ratio=1.39
T2 queue ready=2026-10-27T01:44:44Z landed=2026-10-27T01:48:13Z minutes=3.5 runs=4 waited=9s wait=0.1 prove=3.0 rework=0.3 width=4
  proof-at-head.test.sh green promised=30s actual=48s ratio=1.60
  session-poker-4.test.sh green promised=97s actual=177s ratio=1.82
  canonical-sdlc-evidence-gate-2.test.sh green promised=40s actual=72s ratio=1.80
  shell-lint.test.sh green promised=19s actual=42s ratio=2.21
T5 queue ready=2026-10-27T01:55:25Z landed=2026-10-27T01:56:12Z minutes=0.8 runs=3 waited=9s wait=0.1 prove=0.6 rework=0.0 width=4
  words.test.sh green promised=10s actual=11s ratio=1.10
  render.test.sh green promised=12s actual=16s ratio=1.33
  shell-lint.test.sh green promised=42s actual=37s ratio=0.88
T11 queue ready=2026-10-27T02:39:02Z landed=2026-10-27T02:42:36Z minutes=3.6 runs=1 waited=10s wait=0.2 prove=3.4 rework=0.0 width=4
  sitrep.test.sh green promised=204s actual=204s ratio=1.00
T12 queue ready=2026-10-27T14:53:58Z landed=2026-10-27T15:06:20Z minutes=12.4 runs=11 waited=12s wait=0.2 prove=11.5 rework=0.7 width=4
  proof-at-head.test.sh green promised=37s actual=47s ratio=1.27
  roots.test.sh green promised=9s actual=11s ratio=1.22
  shell-lint.test.sh green promised=27s actual=41s ratio=1.52
  door-cover.test.sh green promised=3s actual=4s ratio=1.33
  door-landing.test.sh green promised=264s actual=410s ratio=1.55
  close-replay.test.sh green promised=523s actual=677s ratio=1.29
  units.test.sh green promised=27s actual=32s ratio=1.19
  release-approval.test.sh green promised=502s actual=595s ratio=1.19
  canonical-sdlc-evidence-gate-2.test.sh green promised=72s actual=72s ratio=1.00
  door-card.test.sh green promised=392s actual=444s ratio=1.13
  sitrep-card.test.sh green promised=55s actual=48s ratio=0.87
T8 queue ready=2026-10-27T15:54:42Z landed=2026-10-27T15:55:56Z minutes=1.2 runs=5 waited=10s wait=0.2 prove=1.1 rework=0.0 width=4
  release-check.test.sh green promised=47s actual=63s ratio=1.34
  shell-lint.test.sh green promised=30s actual=38s ratio=1.27
  render.test.sh green promised=10s actual=17s ratio=1.70
  commands.test.sh green promised=1s actual=1s ratio=1.00
  words.test.sh green promised=8s actual=13s ratio=1.62
T9 hand ready=- landed=2026-10-27T16:02:35Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
```

## 1.29.0 — 2026-10-25

This is the asks-nothing release: the run reaches its release card without a hand on it. It was chartered from wave 45's
close, which read `whole run green at cf173c49` over a whole run that exited 1, and whose scorecard read 1 stop and 27
minutes where the ledger held 4 stops and about 514 (`ideas/bionic-1.29.0-charter.md`). The charter's three themes are
the run's: a refusal whose only exit is the person's word is a defect, every proof is read at the head by one reader,
and wave 45's carried test debt closes with a test each. One ruling outlives it as a decision. A head is green only
where the full pass ran green at it; a whole run behind the head plus the landings since is `covered`, which every
reader prints as red at this head, and the merge there is the person's word on the release card (D4, ADR-074). Around it
the fix cap holds at four and exempts the wave's own in-policy defects (D1, D8, D9), refusals ratchet toward naming
their exit and a refusal that needs the person is counted as `needs-you` (D2, D10, D11), raising a criterion's tier is
the orchestrator's verb (D12), the tick starts the whole run itself and two of the three refusals that guarded it go
(D5, D16), the health line and every proof surface render one judge (D6, D14), the asks register is the clock (D7, D15),
the walk is a proof kind its landing settles (D13), and the release-entry parts render in the tree they run from (D17).
The close's value is read by T21 after this entry and is not stated here. T31's landing, the last build landing, opened
the hand-holds window the close reads, and the run's one counted hand, the close row's task key written after an
earlier landing (A-orch.30), sits before it by the measure's rule; the write stays in the landing record (D19). This is
a minor release by the policy above: the merge rule, the ask on the card, the tick-started pass, the register as the
clock and the walk as a proof kind are new capability. `canonical_sdlc_version` stays 14.

**Migration.** Rows that changed what a script of yours may meet:
- T1: `task-add --born` ends its born line `· exempt under fix-policy: <policy>` or `· counted <n> of <cap>`, and the
  old `review-born rows: N of cap M` clause and its `(AC-10.2)` tag are gone. A row whose rating is inside `fix-policy:`
  asks no cap. A row promoted from outside the policy is written `born: review S<n> <reach> of=<ids> promoted` and
  counts. The cap refusal reads `review-born rows: <n> of cap <M> are counted` and names `set fix-cap=<n+1>`, and the
  landing line prints `review-born rows: <counted> of cap <M> (<exempt> exempt)`.
- T2: the per-file cap skips a path named in `REGISTRY_FILES` (`tests/CENSUS.md`), so a fourth test row touching the
  census is no longer refused as a fourth fix.
- T3: `refuse()` with a fix opening `needs: ` appends `line/v1|ev=refusal|needs=person|wall=<verb>|at=<ISO>` to the
  bound plan's landing record. With no plan bound nothing is logged, and the refusal's streams and exit are unchanged.
- T4: the Verify gate's missing, blank and placeholder evidence refusals of a pending or blocked row name three exits in
  their Fix: line, `session-poker.sh matrix-set <AC> status=discharged`, `session-poker.sh matrix-retier <AC> tier=` and
  `needs: the user — a waiver`. Both "the auditor has not confirmed <AC>" refusals name `needs: the user — a waiver at
  the release card: reply <n> waive`. Their facts are unchanged. `tests/lib/refusal-exits.ceiling` is new, and
  shell-lint §EXIT refuses a file whose unexcused count rises above its ceiling, naming the site, or falls below it,
  naming the number to write.
- T5: the hand-holds line ends `· needs-you=<n>`, after `fixed=`, and the count joins `total=`. A script that pins the
  line meets the extra field.
- T6: `matrix-retier <AC> tier=<T> eval=<text>` is a new verb. It refuses a tier at or below the cell's, rewrites the
  tier cell, the block's `eval:` line and the Eval design row in one write, resets the row to pending, appends
  `ev=matrix-retier|ac=|from=|to=` and writes `## Δ<k> — retier <AC> <old>→<T> (orchestrator <clock>): <text>` to the
  design ledger. The hand-holds line ignores the event.
- T7: `stack-health:` reads `green head=<F> pass=<n> total=<m> evidence=<logs>` only at a pass that owed nothing, and
  otherwise `red head=<F> pass=<n> total=<m> owed=<open>[ closed=<closed>] evidence=<logs>`. A red line always carries
  `owed=`, empty once landings close every owed suite. Every landing's settlement rewrites the line.
- T8: `regression-run` takes `--starter <tick|orchestrator|person>`, `orchestrator` by default, and `--reason`; `person`
  without a reason, a fourth starter and a reason holding `|` or a line break are refused before anything runs. The run
  line carries `starter=` and `reason=`. The refusals "is already proved" and "the whole run runs once, and <h> has it"
  are gone, with `proof_whole_run_behind`. `second-regressions` counts a run past the first only when its starter is
  `person`.
- T9: the release card prints `✅ whole suite: green at <h8>` or `✖️ whole suite: red at <h8>, <n> landings before this
  head` (`1 landing` for one), `red at <h8>, not in this head's history` when the landings cannot be counted, and `✖️
  whole suite: none` with no proof. The sitrep prints `whole run <text>` and `not run yet`, and the continuation writes
  `the regression: whole suite <state> (proved <at>, <evidence>)`. `sitrep_whole` and `co_regression_text` are deleted
  for `proof_whole_text`.
- T10: the release card puts `approve:merge-unproved` when the whole suite is not green at the working head, drawn `<n>.
  Merge without a whole run at this head — <state> · recommended: wait for the pass · default: none`. `reply <n> merge`
  writes `approved: merge-unproved by <who> <ISO> head=<h40> "<reply>"`. `facts_state` gains
  `regression<TAB>unproved<TAB><state><TAB>needs: the user — reply <n> on the release card (merge without a whole run at
  this head), or wait for the pass`, and `current 7`, `current 8` and close-out refuse on it until the pass runs at the
  head or the word is there.
- T11: `proof-add walk <record>` is a new kind. It reads the record with the critic's reader, writes `proved: kind=walk
  head=<h40> at=<ISO> evidence=<record>`, discharges each CONFIRMED row no landing settled, writes `walk-artifact:` and
  appends `line/v1|ev=walk|record=|discharged=<n>|at=`. `deliver` of a verify row whose artifact is the walk record runs
  the same act.
- T12: the asks register keeps every round: opening a closed key appends a line with `round=<n+1>`. `owed_rounds` lists
  the rounds. The scorecard's human stops are the rounds of `approve:step<n>`, `approve:release` and `decide:D<n>`
  opened after the plan's `approved-by:` instant, and its wait is their sum. `approve plan` closes `approve:step0` to
  `approve:step3` at the instant it writes.
- T13: the tick prints `poker: regression-run started regression@<h8> (log <path>)` when it starts the whole run, and
  `poker: regression-run waiting — the gate has no room for a whole run` when the gate cannot admit it. The roster gains
  a `regression@<h8>` row of status `run`. `booked.sh` takes `--no-wait` with `--detach` only, exit 2 otherwise, and
  every detached run line carries `starter=`.
- T16: `known-limits-part` and `reviews-part` render and commit CHANGELOG.md in the checkout they run from, and move the
  working branch only from its own checkout. The part line carries `branch=<branch>|tree=<checkout>`.
- T22: `matrix-retier` is refused to a dispatched writer as `matrix-set` is, and its three refusals that named no exit
  now name one.
- T23: `approve merge-unproved` is admitted where the plan's rows read `release`, and refused, as before, on a plan with
  no integrate row.
- T28: the refusal for an unloadable landing record names "the landing record library".
- T29: the Step-5 walk gate's AC-identifier refusal yields to a walk registered by `proof-add walk`, and its fix reads
  `…, or register the record with session-poker.sh proof-add walk <record> when it is the walk's verdict table`.
- T31: `matrix-render` writes a criterion's `task:` key as the one close row serving its requirement when the
  criterion's eval names `landing-report --hand-holds` and several rows serve it, and as the one step-9 row when no
  serving row is of kind close. Several close rows, or none, still read `pending`, and one serving row is unchanged.
  `serves_tasks` prints each row's step and kind beside its id and serves.

### Refusals and the cap (D1, D2, D8, D9, D10, D11, D12)

- T1 (`T1-report.md`): the cap counts only the rows a review adds beyond the wave's own in-policy defects, and
  `task-add` says which count it applied.
- T2 (`T2-report.md`): the registry files every test row must touch live in one constant the cap and the census test
  both read.
- T3 (`T3-report.md`): a refusal that needs a person is an event on the landing record.
- T4 (`T4-report.md`): a new refusal cannot ship without an exit, and the old ones burn down from a per-file ceiling;
  the three walls that stopped wave 45 name theirs.
- T5 (`T5-report.md`): a refusal the person had to answer is a hand-hold, counted in the total.
- T6 (`T6-report.md`): raising a criterion's tier is one verb that rewrites every place the tier lives.

### Proved at the head, one reader (D4, D5, D6, D7, D13, D14, D15, D16, ADR-074)

- T7 (`T7-report.md`): the health line is a rendering of the judge, rewritten by every writer through one function.
- T8 (`T8-report.md`): a full pass is refused only at a head that already has one, and the run line names who started
  it.
- T9 (`T9-report.md`): the card, the scorecard and the continuation print the full pass's state from one printer.
- T10 (`T10-report.md`): the merge without a pass at the head is an ask on the card, and the judge passes it at that
  head alone.
- T11 (`T11-report.md`): the walk's verdicts are registered like the critic's, and its landing settles the cells they
  confirm.
- T12 (`T12-report.md`): stops and waiting are read from the asks register, every round kept.
- T13 (`T13-report.md`): the tick starts the whole run when nothing is ready or running and the head has moved.

### The record and its debt (D3, D17, D18)

- T14 (`T14-report.md`): the evidence gate's Section 33 pins the owing-step rule, and 33b is red when the rule is
  reverted.
- T15 (`T15-report.md`): close-out-4's OC-1 is red by its own fixture when the dry run does not refuse.
- T16 (`T16-report.md`): the release-entry parts render in the tree they run from, so this entry's Known limits were
  rendered in its own row's tree.

### Fixtures that met the new rules

- T22 (`T22-report.md`), T23 (`T23-report.md`), T24 (`T24-report.md`): the pins T6 and T16 left, the approval name the
  merge ask reads, and the evidence gate's AH-1, each moved to the rules this run landed.
- T25 (`T25-report.md`), T26 (`T26-report.md`), T27 (`T27-report.md`), T28 (`T28-report.md`): the six suites the first
  whole run left red, each a pin or fixture of a rule this run changed, were re-pinned to it; no code under `hooks/` or
  `payload/` changed in T24 to T27.
- T29 (`T29-report.md`): the walk gate reads the walk, so the record D13 requires stands at Step 5. Born of
  `critic-evidence.md#4` and `critic-adversarial.md#8`.
- T31 (`T31-report.md`): the render gives the criterion the close proves its close row as `task:`, so the close's live
  row is no longer read as live at Step 6 for want of an owner; red first on one test row. Born of the ruling D19, not
  of a finding.

### The walk, the regression, the critic

- T17 (`walk.md`): the walk at 837ddc39. The release card, the sitrep, the scorecard and close-out's check were read
  over this run and over wave 45's record; the new readers print red at cf173c49 and 7 stops and 594 minutes there,
  where wave 45's continuation said green, 1 and 27. Its landing discharged three criteria with no status write after
  it.
- The regression: five whole runs. The orchestrator started the first at 402980ec, which left six suites red, 121 of
  127, for T25 to T28. The tick started the others at 837ddc39, 5a08f601, 31da41f7 and 6b7563af, and each ran 127 of 127
  green (`regression-run-402980ec….log`, `regression-run-837ddc39….log`, `regression-run-5a08f601….log`,
  `regression-run-31da41f7….log`, `regression-run-6b7563af….log`).
- T18 (`critic-evidence.md`, `critic-adversarial.md`, `critic-structure.md`): the critic's review of the whole at
  837ddc39, one record for each question. T30 (`critic-evidence-2.md`, `critic-adversarial-2.md`,
  `critic-structure-2.md`): a fresh critic's read of the fix piece at 5a08f601. T33 (`critic-evidence-3.md`,
  `critic-adversarial-3.md`, `critic-structure-3.md`): a fresh critic's read of the render-fix piece at 6b7563af.

### The release

- T19 (`T19.md`): this entry, `plugin.json` 1.29.0, the help and version pages rendered by `agents-src/render.sh`,
  `rendered.sha256` refreshed, and ADR-074. T34 (`T34.md`): this entry again, brought to the head that ships with the
  render fix and the passes since. T20 opens the pull request, and T21 closes the run and reads the hand-holds
  measure last.

### The reviews

Rendered from the plan's review and waiver lines, in the order they were registered.

- adversarial review, whole: flag at 837ddc39 by w46-T18, 2026-10-26T04:21:32Z (`critic-adversarial.md`)
- structure review, whole: flag at 837ddc39 by w46-T18, 2026-10-26T04:21:41Z (`critic-structure.md`)
- evidence review, whole: fail at 837ddc39 by w46-T18, 2026-10-26T04:24:15Z (`critic-evidence.md`)
- evidence review, piece: pass at 5a08f601 by w46-T30, 2026-10-26T05:08:05Z (`critic-evidence-2.md`)
- adversarial review, piece: flag at 5a08f601 by w46-T30, 2026-10-26T05:08:15Z (`critic-adversarial-2.md`)
- structure review, piece: flag at 5a08f601 by w46-T30, 2026-10-26T05:08:25Z (`critic-structure-2.md`)
- evidence review, piece: flag at 6b7563af by w46-T33, 2026-10-26T13:49:47Z (`critic-evidence-3.md`)
- adversarial review, piece: flag at 6b7563af by w46-T33, 2026-10-26T13:49:52Z (`critic-adversarial-3.md`)
- structure review, piece: flag at 6b7563af by w46-T33, 2026-10-26T13:49:56Z (`critic-structure-3.md`)

### Known limits

Rendered from the plan's deferred findings, each its stated sentence, in the order they were registered.

- The tick starts the whole run only while no row is ready, so the walk and critic rows, ready at the last build landing, can read a head no pass ran at; the orchestrator starts the run there.
- Advancing to Step 7 is held to the merge-unproved rule placed at Step 8, so a run whose pass is behind its head needs a second whole run or the person's word on a release card that does not yet exist at Step 7.
- The release card asks the merge without a pass on a plan with no integrate row, where approve refuses the reply that answers it.
- The skill text in operational-rules.md and steps/5.md still says regression-run refuses a proved head and that a second whole run never happens, which D4 and D16 made false.
- The situation report's waiting-on-you minutes read only the newest round of a re-put key, although the register now keeps every round.
- The stack-health line and the release card disagree about green at a head whose whole run's only reds are inherited debt.

### The landing numbers

`landing-report --rows` at b9399de36ca2e574e03d949d470ec4e4bb382f13 on 2026-10-26T13:57:50Z:

```
landings: queue=27 hand=0 git=0 · ready-to-landed median=3.4m p75=7.6m max=34.8m · runs: green=67 red=3 none=0 discarded=4 red-then-green=0 run=191 reused=0 absent=0 · waited median=16s · killed=5
T8 queue ready=2026-10-25T20:29:20Z landed=2026-10-25T20:32:52Z minutes=3.5 runs=3 waited=18s wait=0.3 prove=3.2 rework=0.0 width=2
  canonical-sdlc-evidence-gate-2.test.sh green promised=55s actual=60s ratio=1.09
  units.test.sh green promised=16s actual=22s ratio=1.38
  landing-line-2.test.sh green promised=190s actual=170s ratio=0.89
T7 queue ready=2026-10-25T20:37:01Z landed=2026-10-25T20:42:56Z minutes=5.9 runs=2 waited=15s wait=0.2 prove=5.7 rework=0.0 width=3
  session-poker-4.test.sh green promised=142s actual=151s ratio=1.06
  landing-line-1.test.sh green promised=336s actual=339s ratio=1.01
T9 queue ready=2026-10-25T20:48:10Z landed=2026-10-25T20:53:24Z minutes=5.2 runs=4 waited=14s wait=0.2 prove=5.0 rework=0.0 width=4
  card.test.sh green promised=19s actual=40s ratio=2.11
  sitrep.test.sh green promised=123s actual=228s ratio=1.85
  close-out-3.test.sh green promised=141s actual=298s ratio=2.11
  proof-at-head.test.sh green promised=25s actual=28s ratio=1.12
T1 queue ready=2026-10-25T20:59:41Z landed=2026-10-25T21:02:35Z minutes=2.9 runs=2 waited=29s wait=0.5 prove=2.4 rework=0.0 width=3
  session-poker-5.test.sh green promised=118s actual=116s ratio=0.98
  units.test.sh green promised=30s actual=27s ratio=0.90
T16 queue ready=2026-10-25T21:04:09Z landed=2026-10-25T21:06:31Z minutes=2.4 runs=1 waited=13s wait=0.2 prove=1.8 rework=0.4 width=4
  session-poker-5.test.sh green promised=63s actual=106s ratio=1.68
T4 queue ready=2026-10-25T21:18:41Z landed=2026-10-25T21:21:55Z minutes=3.2 runs=2 waited=51s wait=0.8 prove=1.2 rework=1.1 width=4
  shell-lint.test.sh red promised=33s actual=36s ratio=1.09
  shell-lint.test.sh green promised=37s actual=37s ratio=1.00
T6 queue ready=2026-10-25T21:35:55Z landed=2026-10-25T21:39:06Z minutes=3.2 runs=2 waited=16s wait=0.3 prove=2.9 rework=0.0 width=4
  session-poker-5.test.sh green promised=103s actual=125s ratio=1.21
  landing-line-2.test.sh green promised=158s actual=175s ratio=1.11
T13 queue ready=2026-10-25T22:00:00Z landed=2026-10-25T22:02:47Z minutes=2.8 runs=2 waited=16s wait=0.3 prove=2.5 rework=0.0 width=4
  session-poker-4.test.sh green promised=153s actual=151s ratio=0.99
  gate.test.sh green promised=36s actual=47s ratio=1.31
T11 queue ready=2026-10-25T22:34:13Z landed=2026-10-25T22:37:35Z minutes=3.4 runs=2 waited=17s wait=0.3 prove=2.8 rework=0.3 width=3
  session-poker-4.test.sh green promised=150s actual=168s ratio=1.12
  spawn-worktree.test.sh green promised=27s actual=54s ratio=2.00
T12 queue ready=2026-10-25T23:24:37Z landed=2026-10-25T23:48:23Z minutes=23.8 runs=6 waited=792s wait=13.2 prove=10.6 rework=0.0 width=3
  sitrep.test.sh green promised=184s actual=265s ratio=1.44
  asks.test.sh green promised=91s actual=126s ratio=1.38
  close-out-3.test.sh green promised=179s actual=330s ratio=1.84
  sitrep.test.sh green promised=265s actual=247s ratio=0.93
  asks.test.sh green promised=126s actual=122s ratio=0.97
  close-out-3.test.sh green promised=336s actual=303s ratio=0.90
T22 queue ready=2026-10-25T23:42:34Z landed=2026-10-26T00:01:46Z minutes=19.2 runs=11 waited=452s wait=7.5 prove=11.7 rework=0.0 width=4
  landing-line-1.test.sh discarded promised=339s actual=- ratio=-
  close-out-4.test.sh discarded promised=324s actual=- ratio=-
  bash-walls.test.sh green promised=22s actual=27s ratio=1.23
  landing-line-1.test.sh green promised=339s actual=337s ratio=0.99
  close-out-4.test.sh green promised=302s actual=329s ratio=1.09
  bash-walls.test.sh green promised=20s actual=30s ratio=1.50
  shell-lint.test.sh green promised=35s actual=43s ratio=1.23
  landing-line-1.test.sh green promised=337s actual=333s ratio=0.99
  close-out-4.test.sh green promised=329s actual=324s ratio=0.98
  bash-walls.test.sh green promised=30s actual=28s ratio=0.93
  shell-lint.test.sh green promised=43s actual=40s ratio=0.93
T3 queue ready=2026-10-26T00:08:04Z landed=2026-10-26T00:10:33Z minutes=2.5 runs=1 waited=144s wait=2.4 prove=0.1 rework=0.0 width=4
  refuse.test.sh green promised=4s actual=4s ratio=1.00
T10 queue ready=2026-10-25T23:46:56Z landed=2026-10-26T00:21:42Z minutes=34.8 runs=9 waited=938s wait=15.6 prove=19.1 rework=0.0 width=3
  card.test.sh green promised=35s actual=44s ratio=1.26
  release-approval.test.sh discarded promised=419s actual=- ratio=-
  rehearsal-release-waiting.test.sh discarded promised=303s actual=- ratio=-
  card.test.sh green promised=44s actual=44s ratio=1.00
  release-approval.test.sh green promised=444s actual=491s ratio=1.11
  rehearsal-release-waiting.test.sh green promised=321s actual=390s ratio=1.21
  card.test.sh green promised=41s actual=49s ratio=1.20
  release-approval.test.sh green promised=383s actual=560s ratio=1.46
  rehearsal-release-waiting.test.sh green promised=337s actual=411s ratio=1.22
T2 queue ready=2026-10-26T00:31:24Z landed=2026-10-26T00:33:54Z minutes=2.5 runs=2 waited=17s wait=0.3 prove=2.1 rework=0.1 width=3
  shell-lint.test.sh green promised=33s actual=39s ratio=1.18
  session-poker-5.test.sh green promised=121s actual=126s ratio=1.04
T14 queue ready=2026-10-26T00:43:21Z landed=2026-10-26T00:45:32Z minutes=2.2 runs=1 waited=73s wait=1.2 prove=1.0 rework=0.0 width=3
  canonical-sdlc-evidence-gate-2.test.sh red promised=58s actual=57s ratio=0.98
T5 queue ready=2026-10-26T00:53:06Z landed=2026-10-26T01:03:14Z minutes=10.1 runs=4 waited=15s wait=0.2 prove=9.9 rework=0.0 width=4
  landing-line-2.test.sh green promised=126s actual=210s ratio=1.67
  landing-line-1.test.sh green promised=216s actual=383s ratio=1.77
  close-out-3.test.sh green promised=191s actual=350s ratio=1.83
  close-out-4.test.sh green promised=329s actual=342s ratio=1.04
T24 queue ready=2026-10-26T01:09:07Z landed=2026-10-26T01:10:21Z minutes=1.2 runs=1 waited=15s wait=0.2 prove=1.0 rework=0.0 width=3
  canonical-sdlc-evidence-gate-2.test.sh green promised=58s actual=58s ratio=1.00
T23 queue ready=2026-10-26T01:24:51Z landed=2026-10-26T01:33:25Z minutes=8.6 runs=2 waited=15s wait=0.2 prove=8.3 rework=0.0 width=3
  release-approval.test.sh green promised=515s actual=498s ratio=0.97
  card.test.sh green promised=46s actual=43s ratio=0.93
T15 queue ready=2026-10-26T01:43:28Z landed=2026-10-26T01:53:49Z minutes=10.3 runs=1 waited=314s wait=5.2 prove=5.0 rework=0.1 width=4
  close-out-4.test.sh red promised=169s actual=297s ratio=1.76
T26 queue ready=2026-10-26T02:44:47Z landed=2026-10-26T02:47:55Z minutes=3.1 runs=2 waited=14s wait=0.2 prove=2.9 rework=0.0 width=2
  session-poker-4.test.sh green promised=164s actual=173s ratio=1.05
  asks.test.sh green promised=87s actual=110s ratio=1.26
T28 queue ready=2026-10-26T02:51:01Z landed=2026-10-26T02:51:31Z minutes=0.5 runs=2 waited=14s wait=0.2 prove=0.3 rework=0.0 width=3
  words.test.sh green promised=12s actual=12s ratio=1.00
  regression-rename.test.sh green promised=14s actual=16s ratio=1.14
T27 queue ready=2026-10-26T02:54:30Z landed=2026-10-26T03:01:06Z minutes=6.6 runs=1 waited=12s wait=0.2 prove=6.4 rework=0.0 width=3
  door-card.test.sh green promised=330s actual=383s ratio=1.16
T25 queue ready=2026-10-26T03:32:48Z landed=2026-10-26T03:51:26Z minutes=18.6 runs=3 waited=144s wait=2.4 prove=16.2 rework=0.0 width=4
  rehearsal-failed-review.test.sh green promised=321s actual=393s ratio=1.22
  close-replay.test.sh green promised=450s actual=580s ratio=1.29
  rehearsal-release-waiting.test.sh green promised=374s actual=378s ratio=1.01
T29 queue ready=2026-10-26T04:52:09Z landed=2026-10-26T04:56:34Z minutes=4.4 runs=3 waited=11s wait=0.2 prove=4.2 rework=0.0 width=4
  canonical-sdlc-evidence-gate.test.sh green promised=25s actual=28s ratio=1.12
  canonical-sdlc-evidence-gate-2.test.sh green promised=38s actual=58s ratio=1.53
  close-out-3.test.sh green promised=217s actual=252s ratio=1.16
T19 queue ready=2026-10-26T05:44:13Z landed=2026-10-26T05:45:24Z minutes=1.2 runs=1 waited=11s wait=0.2 prove=1.0 rework=0.0 width=4
  release-check.test.sh green promised=54s actual=59s ratio=1.09
T31 queue ready=2026-10-26T13:00:18Z landed=2026-10-26T13:05:56Z minutes=5.6 runs=3 waited=14s wait=0.2 prove=5.4 rework=0.0 width=4
  session-poker-4.test.sh green promised=173s actual=180s ratio=1.04
  landing-line-1.test.sh green promised=228s actual=323s ratio=1.42
  landing-line-2.test.sh green promised=121s actual=180s ratio=1.49
T34 queue ready=2026-10-26T13:53:11Z landed=2026-10-26T13:54:23Z minutes=1.2 runs=1 waited=11s wait=0.2 prove=1.0 rework=0.0 width=4
  release-check.test.sh green promised=65s actual=60s ratio=0.92
```

## 1.28.0 — 2026-10-25

This is the whole run release. The run closes by reading its own measure: it was chartered as the hand-holds measure
because the 1.26.0 close read `total=2` over a window that ended at the release approval card and took eight hand acts the
measure never saw or counted (`ideas/bionic-1.28.0-charter.md`). The charter's five objectives are the run's themes:
every act has a door, one fact has one reading, a landing settles what it proves, the run belongs to the branch and not
the conversation, and the yardstick sees the whole run. Two rulings outlive it as decisions. A landing computes
everything it proves and writes it in one act before it publishes, so nothing is settled by hand afterwards, and the
separate verbs stay as a person's corrections that refuse what the landing settled (D2, ADR-072). Engagement guards a run
that is still moving, and a delivered run takes its merge record and its continuation marks from any session that names
it by `--plan` (D5, ADR-073). Around them the tree carries its own record of the run it belongs to (D3), the hand-holds
window ends at the delivered time and close-out reads it last (D8), every hermetic pin runs over fixtures the verb
produced and one live row is the close's own reading (D4, D9), and the cards print each requirement's, decision's and
task's own sentence (D1, D27, D28). The close's value is read by T23 after this entry and is not stated here. This is a
minor release by the policy above: the settlement, the tree's record, the ruling verb, the cards' own sentences and the
close's measure are new capability. `canonical_sdlc_version` stays 14.

**Migration.** Rows that changed what a script of yours may meet:
- T1: the decision skill's reply line ends `· to see <the thing>: <dig-in command>`, the command being `git show <sha>`,
  `show task <n>` or `show finding <record>#<n>`, and nothing follows it. A brief about no specific thing keeps `Reply 1 or
  2`.
- T2: `card.sh step1` prints each requirement's opening paragraph under its row, from the title column, folded at
  `BIONIC_LINE_WIDTH`. A requirement with no such sentence, or one carrying a backtick, is refused with the title
  refusals: `REFUSED — requirement <id>: no sentence <where it belongs>` or `… the sentence carries a backtick: <sentence>`,
  exit 1, empty stdout. The views are refused with the card.
- T3: `card.sh step2` does the same for a decision's first sentence after its title. The Eval design section refuses, with
  exit 64 and empty stdout, an Approach cell over 60 columns, one carrying a backtick, and a second approach on one
  requirement, each naming `Eval design row <REQ> <AC>`. `explain` of a decision prints no detail line when its whole
  text is its sentence.
- T24: `card.sh step3` prints each Tasks cell's second sentence under its row and refuses a row with none or with a
  backtick, naming the row. `card.sh task-cell <id> <cell>…` runs the same check, and `task-add` and `task-set` call it
  and leave the plan byte for byte unchanged when it refuses.
- T5: the hand-holds ends line reads `until <minute> (delivered:)`, or `until now: the plan names no delivered: time`. A
  minute-form end reaches through its :59. `hand_holds_ends` is deleted for `hand_holds_window`, a waiver block heading
  `AC-<id>: <text>` counts, and a `moved: … to=fixed` line is placed against the first published landing of its row.
  close-out reads the line after Step 9 and replaces the continuation line it wrote earlier.
- T6: a landing writes, before it publishes, a `moved: <rec>#<n> to=fixed row=<row> by=landing at=<at> landing=<commit>`
  line for every finding it settles and the status `discharged` for each criterion whose evidence the same write filled,
  and appends `ev=settled|row|commit|findings|cells` to the landing record. `finding-move` and `matrix-set status=`
  refuse a finding or cell a landing settled, naming it. A carry to a landed row is written as that row's fix and closes
  at once, and a carry to a dropped row closes its ask at once. `land --by-hand` writes its verdicts before the publish.
- T7: at single rigor `proof-add review <record> --question evidence --reader <critic>` reads the record's first table
  with columns `AC` and `verdict` and one flush-left `verdict: <VERDICT> — <coverage finding>` line. It writes each
  auditor cell and the head's `auditor-wave:` line in the same write, and refuses with the plan unchanged a record with
  no table, an empty verdict, a criterion twice, no `verdict:` line or two, a criterion the matrix lacks, or a `|` in a
  verdict. `proof-add regression` writes `stack-health: <green|red> head=<40-hex> pass=<n> total=<m>[ owed=<suites>]
  evidence=<logs>`. `discharge` refuses at single rigor and names the review verb.
- T8: `decisions rule D<n> '<reply>'` writes `## Δ<k> — D<n> ruled "<reply>" (<who> <date> <clock>): <title>` to the design
  ledger and closes `decide:D<n>` in one call. `approve D<n>` and the release card's reply reach the same function, the
  parser reads `D<n> settled by <what> (<who> <date> <clock>): "<reply>"`, and `decisions` is on the main-thread verb list,
  read-only forms included.
- T9: `current 7` writes `adrs:` into the plan's frontmatter, `adrs: none` when Step 7 says n/a. `approve plan '<reply>'`
  writes `approved-by: <name> <ISO-UTC> "<reply>"` under `## SDLC State`, and a second call is refused as recorded once. A
  delivered plan named by `--plan` takes `step-field 8` and `continuation-fill` from any session, `--plan` anywhere after
  the step number. A live plan so named, and every other step, still print NOT-ENGAGED from an unengaged session.
- T10: `known-limits-part <row>` is a new verb, and it refuses an unstated deferral naming `finding-stated`. `matrix-render`
  adds a row for each criterion the table lacks, in Eval design order, and maps an Eval type in words to a tier: static,
  unit, hermetic, live and human as T0 to T4. An unmapped type exits 5 naming `<id> (eval type: <words>)`, and exit 4 now
  means a matrix with no `| AC |` header.
- T11: a fixed review reads `✅ <q> — <role> at <h8>, covered at this head by T4 at <c8>` on the release card, and the
  sitrep's `reviews:` count reads the same function. `deliver` lands a live review row whose questions are covered at the
  head and otherwise refuses naming each `<question> <state>`.
- T12: a closed ask's register line keeps `answer=`, `answered=` and `event=`, so a waiver answered no reads `event review
  <q> re-run` and never waits on you. `close.waits-on-you` and the held words count only asks whose `waits` is `user`, and
  the sitrep skill's `close:` row names only those.
- T13: `reviews-part` joins the main-thread verb list. It is admitted to the writer whose roster `row=` is the operand when
  that row is `integrate`, alone in one call, and refused to any other writer with the row named. Step 8 and close-out
  record the order reviews part, push, `gh pr create`, and a merge-scale run whose part close-out rendered holds with rc 2
  until the published tip is merged.
- T14: `spawn-worktree.sh create` writes `tree/v1|path=|plan=|row=|worker=|spawned-by=|at=` to `<tree git-dir>/bionic-tree`,
  and `ready` and `land --by-hand` read it before the binding. They refuse `plan-mismatch tree-plan= session-plan=`,
  `plan-closed plan=` and `no-bound-session`. `stopped` finds a tree by its row, and its not-found sentence reads `its tree
  is not found: <path> …`.
- T15: `arm` at a scale with no Patrol writes no stamp and prints `poker: no Patrol to arm — a task-scale run has none; no
  stamp was written`, and session start prints no arm line there. The tick prints `poker: IDLE <k> of <cap> writer slots —
  FILL names <ids>, every row that is ready` after a FILL that leaves capped slots empty. `fill_cap` reads a person's
  `writers=` first, then the scale's.
- T16: a second `approve <name>` at a new head writes a second line beside the first, and one at the same head or with no
  working head is refused `recorded once at a head`. The release card asks the merge approval again when its head is stale:
  `Merge into <branch> again at this head: approved at <h8>, …`. `step-field <N> <key>=<value>…` takes many pairs, each key
  once, checks all before writing any, and an unknown key's refusal names its writer's call or says no verb writes it.
- T17: the dispatch wall refuses a `Suites:` entry ending `.test.sh` that is not in `tests/`, naming it, unless the same
  brief's `Files:` names it. `amend --suites=<a,b>` narrows a row's suites. `row-landed --by-hand` takes `--branch` and
  `--tree`, and the ready event carries both, `-` when absent. A commit whose paths all sit under the tracked docs home is
  prose to the judge.
- T18: `task-add` and `task-set` refuse a title over 30 columns where it is typed, in the card's words. `task-add` ends on
  `task-add — owed: create the task-list entry <step>/<id>: <title>, and recreate the entries after it to keep the order.`
  A title ends at a period followed by a space and a capital letter, or at the cell's end, so an abbreviation never cuts it.
  `explain` of a decision reads detail written after its `(D<n>; REQ-…)` group.
- T25: a card render no longer opens `approve:step<n>` when the plan carries `approved-by:`, when the plan's current step is
  above the step rendered, or when the tree is a linked tree whose git directory holds `bionic-agent`.
- T28: the sitrep sheet and both cards cut a task's title through one function, `plan_cut`, by T18's rule, so a title
  reads the same on every surface.
- T31: `matrix-set` appends `line/v1|ev=matrix-set|ac=<id>|cells=<status,evidence>|by=<session id or none>|at=<ISO-UTC>` to
  the landing record. The hand-holds report gains `status-writes=<n>` between `waivers` and `second-regressions` and
  counts it into `total`, so a script that pins the line meets the extra field.
- T32: the heading `decisions rule` writes names the ruler: git `user.name` when the reply is the user's typed words, the
  literal `orchestrator` when the transcript has no such reply or a too short one, and a refusal naming the lack when the
  transcript cannot be read.
- T33: the Verify gate demands no per-tier key or auditor verdict of a pending row before the step whose task proves it, at
  any tier, and the T0-only deferral refusal is deleted. The release approval card marks such a row `owed:<step>` and its
  acceptance line says `<n> owed by the close`. After it writes `delivered:`, close-out settles each row owed at Step 9
  whose evaluation names `landing-report --hand-holds`: `discharged` at total 0, else `blocked` with the line quoted, the
  continuation as evidence. The matrix writers moved from `hooks/session-poker.sh` to `lib/units.sh`.

### A landing settles what it proves (D2, D12, D26, ADR-072)

- T6 (`T6.md`): the landing writes every finding it settles, at its own site and at the same site in other records at the
  review's head, and every criterion its evidence filled, before it publishes. The corrections stay and refuse what it
  settled.
- T7 (`T7.md`): the critic's verdict table reaches the matrix by the review verb, and the regression's health reaches
  `stack-health:` by the regression verb, so no verdict is copied by hand.
- T4 (`T4.md`): the replay of the 1.26.0 close is the bed every fix proves itself on. It counts its log by verb and holds a
  single-rigor fixture.

### The tree describes itself (D3, D21, D25)

- T14 (`T14.md`): a worker's tree carries its own record, so a cleared conversation costs no landing and a tree whose plan
  differs from the binding is refused with both named.
- T15 (`T15.md`): whether a scale has a Patrol and how many writers fit are each read from one function.

### Doors for the record (D11, D13, D14, D16, D20)

- T8 (`T8.md`): ruling a decision is one verb.
- T10 (`T10.md`): the Known limits of this entry are rendered from the deferrals, and the matrix renders every criterion
  by a tier map kept in one place.
- T13 (`T13.md`): the integrate row's writer publishes the reviews part first, and the order is pinned.
- T16 (`T16.md`): a stale approval is asked again, and the Step 8 fields are one call that names the verb for a key it does
  not hold.
- T32 (`T32.md`): a ruling names the person only when the reply is theirs. Born of `critic-adversarial.md#3`.

### The close reads its own measure (D4, D5, D8, ADR-073)

- T5 (`T5.md`): the hand-holds window ends at the delivered time, and close-out reads the line last.
- T9 (`T9.md`): the pointers the walls read are written by the steps that learn them, and a delivered run accepts its last
  two facts by name from any session.
- T31 (`T31.md`): a status written by hand after the last build landing is counted. Born of `critic-adversarial.md#1`.
- T33 (`T33.md`): a criterion is owed at the step whose task proves it, and close-out writes the live hand-holds row from
  its own last reading. Ruled by Chris on D29 as a gap in the machinery.

### One fact, one reading (D15, D17, D18, D19, D6, D22, D23)

- T11 (`T11.md`): whether a review is covered is read by one function on every surface.
- T12 (`T12.md`): a closed ask keeps its answer and never waits on you, and the goal measure and the task title are each
  one function.
- T17 (`T17.md`): a suite that does not exist is refused at dispatch, the ready event carries its branch and tree, and a
  docs commit is prose.
- T25 (`T25.md`): a card render raises no approval the plan already records.
- T28 (`T28.md`): the title rule has one reader.

### The cards read as concepts (D1, D7, D10, D23, D27, D28)

- T1 (`T1.md`): a decision brief names its thing and carries the dig-in on its reply line.
- T2 (`T2.md`), T3 (`T3.md`), T24 (`T24.md`): the requirements card, the design card and the plan card each print an item's
  own sentence under its row and refuse an item that has none.
- T18 (`T18.md`): a long title is refused where it is typed, `explain` prints the detail, and an abbreviation never cuts a
  title.

### Fixtures that met the new rules

- T26 (`T26.md`), T27 (`T27.md`), T29 (`T29.md`), T30 (`T30.md`): fixtures and a lint that predated a rule this run landed
  were re-pinned to it, each born of the whole run's red; no code under `hooks/` or `payload/` changed in T26, T27 or
  T30.

### The walk, the regression, the critic

- T19 (`walk.md`): the walk. The cards drawn on this run's own files and the replay's close were read as a user would.
- T20 (`critic-evidence.md`, `critic-adversarial.md`, `critic-structure.md`): the critic's review of the whole, one record
  for each question.

### The release

- T21 (`T21.md`): this entry, `plugin.json` 1.28.0, the help and version pages rendered by `agents-src/render.sh`,
  `rendered.sha256` refreshed, and ADR-072 and ADR-073. T22 opens the pull request on the release card's word, and T23 closes
  the run and reads the hand-holds measure last.

### The reviews

Rendered from the plan's review and waiver lines, in the order they were registered.

- evidence review, whole: fail at cf173c49 by w45-T20, 2026-10-25T03:54:43Z (`critic-evidence.md`)
- adversarial review, whole: fail at cf173c49 by w45-T20, 2026-10-25T03:54:47Z (`critic-adversarial.md`)
- structure review, whole: flag at cf173c49 by w45-T20, 2026-10-25T03:54:50Z (`critic-structure.md`)
- adversarial review, whole: flag at cf173c49 by w45-T20, 2026-10-25T04:02:15Z (`critic-adversarial-2.md`)
- evidence review, piece: flag at dedf0327 by w45-T34, 2026-10-25T06:36:19Z (`critic-evidence-2.md`)
- adversarial review, piece: fail at dedf0327 by w45-T34, 2026-10-25T06:36:22Z (`critic-adversarial-3.md`)
- structure review, piece: flag at dedf0327 by w45-T34, 2026-10-25T06:36:25Z (`critic-structure-2.md`)

### Known limits

Rendered from the plan's deferred findings, each its stated sentence, in the order they were registered.

- No test pins that the sitrep's reviews count agrees with the release card on a plan the judge can deal; the two surfaces share one reader and no agreement row.
- A row proved only at its landing can be red at the settled head where a later row changed its code; the whole regression finds it and a fix row closes it.
- The hand-holds window starts at the newest build landing, so a fix row landing after the review moves the start past every act before it; the line names the start row but not what fell out.
- The title rule ends a title only at a period before a capital, so a plan written under the old rule can read a whole cell as its title, and the Step-3 card refuses such a title by length, naming it.
- A merge approval recorded at an older head is never refused: the Step-8 gate and close-out read the release approval's head alone.
- The sitrep's reviews count counts each question once as the judge reads it at the head, not each reading, on any plan the judge can deal.
- close-out's reviews text in the continuation takes each question's last recorded result, not the one coverage reader, so a question a fix row covered can read failed there.
- Four requirements (REQ-2, REQ-7, REQ-9 and REQ-14) were built, tested and confirmed with no design decision naming them; the gap is in the record of why, not in what was built, and the next spec names a decision per requirement or declares in so many words that none is needed (D30).
- In this release's own run the close may write its hand-holds criterion blocked rather than discharged: the orchestrator's finding moves and roster amends after the last build landing are counted, as the measure intends, and the close reads what it finds.
- A finding moved to fixed by a landing is read as fixed at that landing's head, and the move itself is a hand act inside the window the landing opened, so a run that moves a finding after its last build landing counts the move.
- A pending criterion owed at Step 9 whose evaluation is not the hand-holds line passes every gate pending, is not written by close-out and is not demanded once delivered: is written, while the release card still reports it owed by the close; only the hand-holds criterion is settled by the close.

### The landing numbers

`landing-report --rows` at 7d1606694523e93a1032b01febaf9e915b1a3846 on 2026-10-25T15:32:40Z:

```
landings: queue=30 hand=0 git=0 · ready-to-landed median=6.3m p75=9.8m max=32.2m · runs: green=77 red=4 none=0 discarded=10 red-then-green=0 run=274 reused=0 absent=0 · waited median=15s · killed=12
T2 queue ready=2026-10-24T21:55:02Z landed=2026-10-24T22:03:16Z minutes=8.2 runs=8 waited=73s wait=1.2 prove=7.0 rework=0.0 width=4
  card.test.sh green promised=14s actual=18s ratio=1.29
  close-out-3.test.sh green promised=179s actual=185s ratio=1.03
  sitrep.test.sh green promised=194s actual=213s ratio=1.10
  notify.test.sh green promised=60s actual=70s ratio=1.17
  card.test.sh green promised=14s actual=19s ratio=1.36
  close-out-3.test.sh green promised=169s actual=178s ratio=1.05
  sitrep.test.sh green promised=162s actual=206s ratio=1.27
  notify.test.sh green promised=46s actual=69s ratio=1.50
T4 queue ready=2026-10-24T21:55:14Z landed=2026-10-24T22:11:58Z minutes=16.7 runs=2 waited=455s wait=7.6 prove=9.2 rework=0.0 width=4
  close-replay.test.sh discarded promised=530s actual=- ratio=-
  close-replay.test.sh green promised=530s actual=505s ratio=0.95
T14 queue ready=2026-10-24T21:57:16Z landed=2026-10-24T22:13:06Z minutes=15.8 runs=6 waited=851s wait=14.2 prove=1.0 rework=0.7 width=4
  worktree.test.sh discarded promised=50s actual=- ratio=-
  stop-orders.test.sh discarded promised=13s actual=- ratio=-
  spawn-worktree.test.sh discarded promised=30s actual=- ratio=-
  worktree.test.sh green promised=42s actual=56s ratio=1.33
  stop-orders.test.sh green promised=11s actual=17s ratio=1.55
  spawn-worktree.test.sh green promised=25s actual=34s ratio=1.36
T3 queue ready=2026-10-24T22:13:59Z landed=2026-10-24T22:14:25Z minutes=0.4 runs=1 waited=10s wait=0.2 prove=0.3 rework=0.0 width=4
  card.test.sh green promised=12s actual=15s ratio=1.25
T24 queue ready=2026-10-24T23:04:36Z landed=2026-10-24T23:06:32Z minutes=1.9 runs=2 waited=13s wait=0.2 prove=1.7 rework=0.0 width=2
  card.test.sh green promised=19s actual=24s ratio=1.26
  session-poker-5.test.sh green promised=96s actual=103s ratio=1.07
T25 queue ready=2026-10-24T23:22:02Z landed=2026-10-24T23:23:23Z minutes=1.4 runs=2 waited=12s wait=0.2 prove=1.1 rework=0.0 width=2
  card.test.sh green promised=25s actual=27s ratio=1.08
  asks.test.sh green promised=61s actual=68s ratio=1.11
T6 queue ready=2026-10-24T23:13:28Z landed=2026-10-24T23:37:56Z minutes=24.5 runs=3 waited=14s wait=0.2 prove=9.5 rework=14.7 width=3
  landing-line-2.test.sh green promised=140s actual=190s ratio=1.36
  worktree.test.sh green promised=54s actual=81s ratio=1.50
  close-replay.test.sh green promised=447s actual=568s ratio=1.27
T7 queue ready=2026-10-25T00:10:16Z landed=2026-10-25T00:12:39Z minutes=2.4 runs=1 waited=14s wait=0.2 prove=2.1 rework=0.0 width=2
  session-poker-4.test.sh green promised=109s actual=129s ratio=1.18
T1 queue ready=2026-10-25T00:17:32Z landed=2026-10-25T00:17:46Z minutes=0.2 runs=1 waited=12s wait=0.2 prove=0.0 rework=0.0 width=3
  decision-skill.test.sh green promised=1s actual=1s ratio=1.00
T11 queue ready=2026-10-25T00:14:27Z landed=2026-10-25T00:36:10Z minutes=21.7 runs=3 waited=13s wait=0.2 prove=7.7 rework=13.8 width=3
  release-approval.test.sh green promised=429s actual=460s ratio=1.07
  session-poker-4.test.sh green promised=129s actual=144s ratio=1.12
  sitrep.test.sh green promised=211s actual=228s ratio=1.08
T5 queue ready=2026-10-25T00:17:19Z landed=2026-10-25T00:49:33Z minutes=32.2 runs=3 waited=15s wait=0.2 prove=9.4 rework=22.6 width=3
  landing-line-1.test.sh green promised=204s actual=347s ratio=1.70
  close-replay.test.sh green promised=315s actual=563s ratio=1.79
  close-out-4.test.sh green promised=135s actual=304s ratio=2.25
T13 queue ready=2026-10-25T00:52:33Z landed=2026-10-25T00:56:15Z minutes=3.7 runs=3 waited=12s wait=0.2 prove=3.5 rework=0.0 width=4
  bash-walls.test.sh green promised=12s actual=22s ratio=1.83
  close-out-3.test.sh green promised=110s actual=209s ratio=1.90
  render.test.sh green promised=8s actual=16s ratio=2.00
T12 queue ready=2026-10-25T01:10:33Z landed=2026-10-25T01:14:52Z minutes=4.3 runs=3 waited=16s wait=0.3 prove=3.7 rework=0.4 width=3
  asks.test.sh red promised=71s actual=80s ratio=1.13
  sitrep-card.test.sh green promised=33s actual=45s ratio=1.36
  sitrep.test.sh green promised=164s actual=220s ratio=1.34
T10 queue ready=2026-10-25T01:26:41Z landed=2026-10-25T01:32:56Z minutes=6.2 runs=2 waited=13s wait=0.2 prove=6.0 rework=0.0 width=4
  landing-line-1.test.sh green promised=234s actual=324s ratio=1.38
  door-card.test.sh green promised=197s actual=362s ratio=1.84
T8 queue ready=2026-10-25T01:37:34Z landed=2026-10-25T01:40:21Z minutes=2.8 runs=1 waited=84s wait=1.4 prove=1.4 rework=0.0 width=3
  asks.test.sh red promised=86s actual=82s ratio=0.95
T26 queue ready=2026-10-25T01:46:49Z landed=2026-10-25T01:48:27Z minutes=1.6 runs=1 waited=13s wait=0.2 prove=1.4 rework=0.0 width=3
  asks.test.sh green promised=84s actual=83s ratio=0.99
T15 queue ready=2026-10-25T01:48:18Z landed=2026-10-25T01:49:38Z minutes=1.3 runs=2 waited=23s wait=0.4 prove=0.9 rework=0.0 width=4
  session-start.test.sh green promised=19s actual=19s ratio=1.00
  slots.test.sh green promised=46s actual=56s ratio=1.22
T9 queue ready=2026-10-25T01:48:20Z landed=2026-10-25T01:57:29Z minutes=9.2 runs=3 waited=219s wait=3.6 prove=5.2 rework=0.2 width=4
  close-out-3.test.sh green promised=203s actual=281s ratio=1.38
  close-out-4.test.sh green promised=230s actual=314s ratio=1.37
  session-poker-5.test.sh green promised=78s actual=112s ratio=1.44
T18 queue ready=2026-10-25T02:19:25Z landed=2026-10-25T02:21:33Z minutes=2.1 runs=4 waited=16s wait=0.3 prove=1.9 rework=0.0 width=2
  session-poker-5.test.sh green promised=95s actual=112s ratio=1.18
  card.test.sh green promised=23s actual=28s ratio=1.22
  words.test.sh green promised=11s actual=12s ratio=1.09
  sitrep-card.test.sh green promised=45s actual=44s ratio=0.98
T17 queue ready=2026-10-25T02:23:33Z landed=2026-10-25T02:31:00Z minutes=7.5 runs=5 waited=15s wait=0.2 prove=7.2 rework=0.0 width=3
  dispatch-preflight-2.test.sh green promised=39s actual=45s ratio=1.15
  close-out-3.test.sh green promised=281s actual=298s ratio=1.06
  session-poker-4.test.sh red promised=140s actual=153s ratio=1.09
  bash-walls-egd.test.sh green promised=39s actual=40s ratio=1.03
  render.test.sh green promised=17s actual=18s ratio=1.06
T27 queue ready=2026-10-25T02:31:01Z landed=2026-10-25T02:32:41Z minutes=1.7 runs=2 waited=15s wait=0.2 prove=1.4 rework=0.0 width=3
  session-poker-3.test.sh green promised=84s actual=84s ratio=1.00
  dispatch-preflight-4a.test.sh green promised=76s actual=79s ratio=1.04
T16 queue ready=2026-10-25T02:47:59Z landed=2026-10-25T02:58:01Z minutes=10.0 runs=3 waited=141s wait=2.4 prove=7.7 rework=0.0 width=4
  release-approval.test.sh green promised=347s actual=460s ratio=1.33
  door-landing.test.sh green promised=300s actual=355s ratio=1.18
  session-poker-4.test.sh red promised=97s actual=157s ratio=1.62
T28 queue ready=2026-10-25T02:53:42Z landed=2026-10-25T03:00:43Z minutes=7.0 runs=5 waited=274s wait=4.6 prove=2.5 rework=0.0 width=4
  session-poker-2.test.sh green promised=75s actual=102s ratio=1.36
  session-poker-4.test.sh green promised=157s actual=145s ratio=0.92
  sitrep-card.test.sh green promised=36s actual=55s ratio=1.53
  card.test.sh green promised=23s actual=33s ratio=1.43
  rehearsal.test.sh green promised=11s actual=16s ratio=1.45
T29 queue ready=2026-10-25T03:59:30Z landed=2026-10-25T04:05:48Z minutes=6.3 runs=3 waited=15s wait=0.2 prove=6.0 rework=0.0 width=3
  shell-lint.test.sh green promised=34s actual=38s ratio=1.12
  door-landing.test.sh green promised=315s actual=362s ratio=1.15
  landing-line-1.test.sh green promised=272s actual=338s ratio=1.24
T30 queue ready=2026-10-25T04:04:05Z landed=2026-10-25T04:12:15Z minutes=8.2 runs=3 waited=121s wait=2.0 prove=6.2 rework=0.0 width=3
  notify.test.sh green promised=66s actual=85s ratio=1.29
  rehearsal-failed-review.test.sh green promised=360s actual=367s ratio=1.02
  sitrep.test.sh green promised=234s actual=231s ratio=0.99
T32 queue ready=2026-10-25T04:22:47Z landed=2026-10-25T04:24:48Z minutes=2.0 runs=1 waited=15s wait=0.2 prove=1.4 rework=0.3 width=3
  asks.test.sh green promised=86s actual=86s ratio=1.00
T31 queue ready=2026-10-25T04:36:24Z landed=2026-10-25T04:46:20Z minutes=9.9 runs=2 waited=13s wait=0.2 prove=9.4 rework=0.3 width=4
  landing-line-1.test.sh green promised=201s actual=329s ratio=1.64
  close-replay.test.sh green promised=412s actual=566s ratio=1.37
T33 queue ready=2026-10-25T05:37:12Z landed=2026-10-25T05:46:46Z minutes=9.6 runs=3 waited=17s wait=0.3 prove=8.8 rework=0.5 width=4
  canonical-sdlc-evidence-gate.test.sh green promised=15s actual=24s ratio=1.60
  close-out-4.test.sh green promised=172s actual=312s ratio=1.81
  close-replay.test.sh green promised=443s actual=530s ratio=1.20
T21 queue ready=2026-10-25T06:03:57Z landed=2026-10-25T06:05:27Z minutes=1.5 runs=1 waited=15s wait=0.2 prove=1.1 rework=0.2 width=4
  release-check.test.sh green promised=67s actual=62s ratio=0.93
T35 queue ready=2026-10-25T15:01:50Z landed=2026-10-25T15:22:54Z minutes=21.1 runs=4 waited=310s wait=5.2 prove=15.9 rework=0.0 width=4
  asks.test.sh green promised=94s actual=100s ratio=1.06
  release-approval.test.sh green promised=432s actual=442s ratio=1.02
  asks.test.sh green promised=100s actual=92s ratio=0.92
  release-approval.test.sh green promised=442s actual=418s ratio=0.95
```

## 1.27.0 — 2026-10-24

This is the sitrep changes what you do next release. The run was chartered as the hand-holds measure and cut to the
sitrep at the design frame, on Chris's words at a card that cost him time (Δ8). The 63-row card of an earlier run
restated a ruling as its call to action, drew fourteen register items under its Assessment and named a merge blocked
that waited on a re-review. The sitrep measured at a median of about 95 seconds, nine tenths of it the model typing and
retyping rows that are facts (`research-sitrep-latency.md`). The card had been built for completeness against the
register and checked for it, and its promise was materiality. Code now draws the facts and the model judges (D6,
ADR-071): the verb prints the head, the task list, the metrics, Blocked on you and the predicted close as finished
rows, and the model writes the purpose, the call, the grade with at most three points, a recommendation for each ask
that waits on you, and the close's condition, in six tags the check reads. The card is the handful of facts that change
what you do next (D7): the register tells an ask that waits on you from an item that waits on an event, only the first
can block you or drive the call, and the items that wait on events are one counted line. To tell them apart the
register stores the answer given to an ask without closing it, and one function, `ask_waits_on`, says what an ask waits
on (D8); the blocked flag, the call, the handoff head and the Patrol line all call it. The Assessment opens on what the
wave is for and whether it is on course (D1), from a new `run.goal:` line on the sheet and a per-theme standing. The
check follows one rule (Δ11): code decides the structure, the model decides the words, and the check refuses only what
would make the card false and repairs the rest. Three cards show titles (Δ13, Δ14): every task, requirement, Not Doing
item and decision opens on a title of at most 30 characters, and `explain` prints the rest. The charter's Themes 1 to 4
and its Known-limit leftovers are carried whole to `ideas/bionic-1.28.0-charter.md`. This is a minor release by the
policy above: the drawn card, the seven-line judgment and its check, the stored answer, the sheet's purpose and the
titled cards are new capability. `canonical_sdlc_version` stays 14.

**Migration.** Rows that changed what a script of yours may meet:
- T1: `card.sh sitrep` takes six tags in the judgment: `purpose:`, `call:`, `grade:`, `point:`, `ask <key>:` and
  `close:`. A `task:`, `metric:` or `ask +:` line is refused by name, and so is a judgment with no purpose, call, grade
  or close. The verb draws the Task list, the Metrics table, the counted line, Blocked on you and the close rows from the
  sheet. A fourth `point:` is drawn with a note on stderr. The
  check refuses a falsehood and names every reason in one refusal: a number no sheet value holds, a number placed
  against the other line's word ("1 green and 11 red" over "11 green, 1 red"), an open task called landed, a done one
  called running, and a call saying nothing is owed over an ask that blocks. It repairs the rest and exits 0: an ask
  line on an event-waiting key is set aside with a note, an ask that leaves out a label it holds is drawn with
  `· holds <labels>`, and a missing "— recommend" or numbered options are drawn as written. `_card_bind` replaces
  `_card_sitrep_metrics_judge`. The A record on the sheet gains `waits` after `blocks`, and the fallback that read
  blocking off `holds=` is deleted: an ask line with no `blocks=` reads no, and one with no `waits=` reads as waiting on
  you.
- T2: `lib/owed.sh` gains `owed_answer <key> <word> [<event>]`, `owed_answer_of`, `owed_answers` and `ask_waits_on
  <key> [<plan> <root>]`, which prints exactly `user` or `event <what>`. An open item's line gains the last fields
  `|answer=|answered=|event=`. `reply` with a no on a `waive:<q>` row answers it `no` and leaves it open, and
  `disposition <id> defer` and `finding-move <id> defer` answer the finding `carry` and leave it open instead of closing
  it. `line_publish` closes a finding answered carry when its row lands, through `_line_carried_close`, and the release
  reply closes one whose event is the release card.
- T3: the sheet's `ask:` line ends `waits=user` or `waits=event <what>` as its last field, and carries `blocks=yes`
  only when the ask holds something and waits on you. The status line reads `<k> of <m> tasks · owed: <a> on you · <b> on
  events · close <time>`, and the tick's line carries the same words. `Blocked on you:` in the handoff head follows the
  sheet's rule through `sitrep_blocked_on_you`. `sitrep card` no longer re-gathers: it refreshes the saved sheet's ask
  lines from the register and draws.
- T4: the sheet prints `run.goal:` after `run.last-landing:` (none when the plan has no Goal), and a `goal:` line ends
  `for=<opener>` when its theme has one. A theme with a criterion discharged and the goal still open reads `on course`,
  a new status word beside `met`, `not met`, `missed`, `not measured` and `unreadable`; the release card draws it with the open-box
  mark. At task scale `plan_themes` yields one theme, `the run`. `plan_goal_paragraph` moved out of `card.sh` into
  `lib/plan.sh`. A suite goal whose red a standing `debt:` line declares opens no `decide:goal:` ask.
- T5: `skills/sitrep/SKILL.md` is the seven-line shape and names the six tags. The sitrep row of the help page reads the
  new shape, and the `sitrep card` and `sitrep --line` usage text names the tags and the `owed: <n> on you · <m> on
  events` form. A script that pipes `task:` or `metric:` lines to `sitrep card` meets the refusal.
- T13: a task title, a requirement title, a Not Doing item and a decision title of more than 30 columns are refused by
  `card.sh step1`, `step2` and `step3` before any card prints, one line per offender: `REFUSED — <kind> <id>: title is <n>
  characters, the cap is 30: <title>`, exit 1. The Step 3 task row is `id  title  serves  kind  depends  agent`, a run of
  three or more consecutive ids folds to `T1–T4`, and `card.sh step3 <plan> task <n>` prints the whole cell. `step1
  <requirements> explain <REQ-id|n|not-doing>` and `step2 <spec> explain <D-id|n>` print what the row leaves out. The
  Step 2 section is `### Risks`, drawn whole with no cap, and the old `### Worth your eye` heading is still accepted.
- T14: `session-poker.sh finding-move <record>#<n> carried T<n>` writes `moved: <id> to=carried row=T<n>`, closes the
  carry key, and answers the finding `carry` with the event `T<n> lands`, leaving it open until that row lands.

### Code draws the facts, the model judges (D6, D7, Δ11, ADR-071)

- T1 (`T1.md`): the card draws every fact row and checks the model's judgment for truth. It landed with the mock-up
  fixture, a sheet shaped like that run, and a card pinned line for line to the approved shape.
- T5 (`T5.md`): the skill is seven lines of judgment and names the tags, and every judgment fixture in the suites is the
  same seven lines. The four rehearsal suites now pin that a dropped ask is repaired, not refused.

### The register knows what you owe (D7, D8)

- T2 (`T2.md`): the register stores the answer, and `ask_waits_on` is the one function that says what an ask waits on.
- T3 (`T3.md`): the sheet, the handoff head, the Patrol line and the card verb read that function, and the card verb
  re-gathers nothing.
- T14 (`T14.md`): a carry names its row, so a finding carried to a task waits for that task and not for the release card.

### The card says what the wave is for (D1)

- T4 (`T4.md`): the sheet carries the wave's goal and each theme's standing, and a red the plan declares is no new ask.

### The cards show titles (Δ13, Δ14)

- T13 (`T13.md`): one title rule, 30 columns, on the plan, requirements and design cards, with `explain` for the rest and
  Risks in place of Worth your eye.

### The walk, the regression, the timing and the critic

- T6 (`walk.md`): the walk. The card drawn on the prior run's plan and on the mock-up fixture is read as a user would,
  and the verification matrix is filled from the landings' logs.
- T7 (`T7.md`): the whole regression, once after the build.
- T8 (`sitrep-timing.md`): two sitreps timed, typed command to shown card: 64 s and 40 s against the thirty seconds the goal names; the row waived on the user's words and the limit stated.
- T9 (`critic-evidence.md`, `critic-adversarial.md`, `critic-structure.md`): the critic's review of the whole, one record
  for each question.

### The release

- T10 (`T10.md`): this entry, `plugin.json` 1.27.0, the help and version pages rendered by `agents-src/render.sh`,
  `rendered.sha256` refreshed, and ADR-071. T11 (`T11-pr.md`) opens the pull request on the release card's word, and T12
  (`continuation.md`) closes the run.

### The reviews

Rendered from the plan's review and waiver lines, in the order they were registered.

- adversarial review, whole: fail at afb40d25 by w44-T9, 2026-10-24T09:58:24Z (`critic-adversarial.md`)
- structure review, whole: flag at afb40d25 by w44-T9, 2026-10-24T09:58:26Z (`critic-structure.md`)
- evidence review, whole: fail at afb40d25 by w44-T9, 2026-10-24T10:00:14Z (`critic-evidence.md`)
- evidence review, piece: fail at 268aaf74 by w44-T17, 2026-10-24T10:23:29Z (`critic-evidence-2.md`)
- adversarial review, piece: fail at 268aaf74 by w44-T17, 2026-10-24T10:23:31Z (`critic-adversarial-2.md`)
- structure review, piece: flag at 268aaf74 by w44-T17, 2026-10-24T10:23:34Z (`critic-structure-2.md`)
- evidence review, piece: flag at 32f7ba24 by w44-T19, 2026-10-24T10:40:49Z (`critic-evidence-3.md`)
- adversarial review, piece: flag at 32f7ba24 by w44-T19, 2026-10-24T10:40:51Z (`critic-adversarial-3.md`)
- structure review, piece: flag at 32f7ba24 by w44-T19, 2026-10-24T10:40:54Z (`critic-structure-3.md`)
- evidence review: waived at 47787455 by Chris Lehman, 2026-10-24T15:45:51Z: "D12: 1 — the later green at 477874555 stands as the proof; T18 landed red through T19 title since fixed"
- adversarial review: waived at 47787455 by Chris Lehman, 2026-10-24T15:45:52Z: "D12: 1 — the later green at 477874555 stands as the proof; T18 landed red through T19 title since fixed"
- evidence review: waived at aee9451a by Chris Lehman, 2026-10-24T16:28:17Z: "D15: 1 — the T20 landing, four lines of sitrep skill text on D13, waived over on my word; sitrep-card.test.sh green at 3225216af"
- adversarial review: waived at aee9451a by Chris Lehman, 2026-10-24T16:28:17Z: "D15: 1 — the T20 landing, four lines of sitrep skill text on D13, waived over on my word; sitrep-card.test.sh green at 3225216af"
- structure review: waived at aee9451a by Chris Lehman, 2026-10-24T16:28:17Z: "D15: 1 — the T20 landing, four lines of sitrep skill text on D13, waived over on my word; sitrep-card.test.sh green at 3225216af"

### Known limits

- The first row, T1, landed by hand with one pin red: the skill-text check in the sitrep-card suite needs the skill to
  name `purpose:`, and the skill was row T5's. T5 turned it green. The hand landing stands in the record. (A-orch.2,
  `T1.md` Left)
- The release-check name scan refused T1's range for the mock-up fixture's project name, so the branch was squashed to one
  commit and the fixture renamed. T1's earlier commits are unreachable from the working branch, and the run's untracked
  spec and plan still describe the fixture by its first shape. (A-orch.3)
- T13's rule text grew the loaded doctrine by about a kilobyte, and the net-zero wall wanted a matching removal, so four
  passages in the Step 1, 2 and 3 templates were shortened where they restate the skill or a neighbouring paragraph. Each
  cut is one `git revert` away. (A-orch.5, `T13.md` Doctrine growth paid for)
- The waiting-on-you measures, `close.waits-on-you` and `waste.waiting-on-you`, and the held words still count every ask
  that holds a task, event-waiting ones included, so they count an event as waiting on you. (A-orch.6,
  `T3.md` Left)
- `proof_move_of` does not read `to=carried`, so a finding carried to a task keeps its earlier disposition state until
  that task lands and closes its register item. The register half is proved. (A-T14.1, A-orch.7)
- The carry verb and the landing that closes its finding are proved apart, in two fixtures, not as one run. (`T14.md`
  Proof)
- The usage list and the header comment of `hooks/session-poker.sh` do not yet name `carried`, though the case's own
  usage string does. (A-T14.2)
- The card's no-rule pin counts `nothing.*blocks` over code lines only. The literal grep over `card.sh` reads 1, because a
  comment there says a call may not claim nothing is owed while an ask blocks. (A-T3.1)
- A waiver answered no stays a decision on the next release card, since the card's waiver arm is unchanged. (A-T2.7)
- At task scale the `the run` theme takes its criteria from the `### REQ-` headings of the plan's requirements file that
  have a matrix row, so a plan without that file falls back to the REQs its matrix names. (A-T4.6)
- A suite goal's red is declared only by a `debt:` line of the form `<suite>.test.sh red at <sha>`, and any other record
  of a red is a new decision. (A-T4.7)
- The release card's mark for `on course` takes its default inline in `hooks/poker/plan.sh`, because the file that sets
  its three siblings was outside the row. (A-T4.5)
- A saved sheet written before `waits=` and `blocks=` reads each ask as waiting on you and blocking nothing, so an old
  sheet's held ask is drawn as open and event-waiting asks are not counted on the event line. (A-T1.1, A-T1.2)
- The check's state scan reads four words after a task label, so a wrong claim about a task set further from its label
  passes. (A-T1.15)
- The sitrep suite's speed pins read the plan and record under the checkout's `.bionic/docs`, else under the main
  checkout, so in a landing checkout with no docs tree they read nothing. (A-T3.6)
- A session at task scale is still told to arm the Patrol by the compaction's start text, and `arm` still writes a stamp
  without reading the scale cell, so the stop wall can refuse a turn for a marker with no tick. The debt is open as
  `arm-at-task-scale`. (A-orch.1, `debt.md`)
- Three debts raised by the previous run's critic stay open: `tick-idle-width`, `landing-record-parser` and
  `publish-order`. (`debt.md`)
- No verb writes a design-ledger ruling, the plan's `approved-by:` line, an Eval design row or a requirement edit, so this
  run wrote them by hand, 14 hand-edit lines at the time of this entry, each named with its time. (`assumptions.md` Hand edits)
- The Known limits of 1.26.0 that this run did not touch stand as they are written in that entry.
- The critic's review of the whole (`critic-evidence.md`, `critic-adversarial.md`, `critic-structure.md`) deferred twelve S3 findings, each a limit of this release, listed here in the sentence the record states:
- The card check admits a goal state the sheet denies in words: a purpose saying a goal is met draws over a goal the sheet reads not measured. (`critic-adversarial.md#2`)
- The card check refuses a true label whose digits match no sheet value, such as a wave or requirement number, or the thirty seconds and forty rows of the goal itself. (`critic-adversarial.md#3`)
- A number some sheet value holds passes beside a word no sheet line sets, so a judgment line can state a figure the sheet never measured. (`critic-adversarial.md#4`)
- The state and call checks are fixed word lists, and a synonym walks past them: a task called complete, or a call saying all clear. (`critic-adversarial.md#5`)
- On a real spec, explain of a decision prints only its title, serves and ADR: the parser drops the detail written after the decision group. (`critic-adversarial.md#6`)
- A title is cut at an abbreviation: a first sentence holding an abbreviation such as vs. is cut there instead of refused. (`critic-adversarial.md#7`)
- Asks that wait on events still drive the close waits-on-you fact and the Waste row of the Metrics, and the skill folds that fact into the close line. (`critic-adversarial.md#8`)
- A finding carried to a row is not read as fixed when the row lands, and a carry to a row already landed or dropped never closes on the register. (`critic-adversarial.md#9`)
- The task-list rule that a row added by task-add gets its entry the same turn is stated nowhere after the step text was tightened. (`critic-structure.md#2`)
- The explain verb on a decision prints no detail on a real spec; the pin places the detail where no real spec writes it. (`critic-evidence.md#3`)
- The approved mock-up is in no record: the golden of the mock-up card is the code own output, and under forty rows is the pin count of a card that prints 54 lines. (`critic-evidence.md#4`)
- A sitrep takes about forty seconds from the typed command to the shown card, over the thirty-second target; the verbs take under three seconds and the rest is the model writing its judgment. (`critic-evidence.md#5`)
- At the critic's reviews no design decision named REQ-6 and REQ-8 among those it serves; the design was amended after review to name D6 as serving both, and no reviewer has read the amendment. (`critic-evidence.md#2`, `critic-evidence-2.md#2`, `critic-evidence-3.md#1`)
- The critic's piece read of T16 (`critic-evidence-2.md`, `critic-adversarial-2.md`, `critic-structure-2.md`) deferred four more S3 findings on the goal binding, stated here as the record states them:
- A lone count beside the word criteria binds to either half of a k of n pair, so all 25 criteria discharged draws over a theme at 24 of 25. (`critic-adversarial-2.md#2`)
- A theme name binds to its count only when it stands before the count in the same clause, so a count written after the name with a colon or for is not held to that theme. (`critic-adversarial-2.md#3`)
- The Goals row draws the open requirement ids and the check refuses a purpose that repeats one, because a requirement number reads as a count. (`critic-adversarial-2.md#4`)
- A theme named by a word the binding already knows, such as work, keeps that word old binding, so the row own shape repeated in the purpose is refused. (`critic-adversarial-2.md#5`)
- The critic's piece read of T18 (`critic-evidence-3.md`, `critic-adversarial-3.md`, `critic-structure-3.md`) confirmed the fix and deferred three S3 findings, one since ruled fixed on D11, stated as the record states them:
- A status word written right before a count in the purpose binds the count to the goals counted by status, so repeating the Goals row own shape, such as the run on course, 24 of 25, is refused. (`critic-adversarial-3.md#1`)
- The card suite reads the live plan, so a plan row title over the thirty-character cap turns that suite red at every landing until the plan row is retitled. (`critic-adversarial-3.md#2`)

### The landing numbers

`landing-report --rows` at 01f38b51335bf6f5cf349c363a18b7adae885f83 on 2026-10-24T17:13:33Z:

```
landings: queue=10 hand=2 git=0 · ready-to-landed median=3.1m p75=7.0m max=17.1m · runs: green=35 red=3 none=0 discarded=0 red-then-green=0 run=80 reused=0 absent=0 · waited median=20s · killed=0
T2 queue ready=2026-10-24T07:02:27Z landed=2026-10-24T07:09:54Z minutes=7.5 runs=2 waited=20s wait=0.3 prove=7.1 rework=0.0 width=1
  asks.test.sh green promised=59s actual=70s ratio=1.19
  release-approval.test.sh green promised=351s actual=357s ratio=1.02
T4 queue ready=2026-10-24T07:08:30Z landed=2026-10-24T07:17:15Z minutes=8.8 runs=2 waited=162s wait=2.7 prove=5.6 rework=0.5 width=4
  sitrep.test.sh green promised=122s actual=166s ratio=1.36
  release-approval.test.sh green promised=270s actual=334s ratio=1.24
T1 hand ready=- landed=2026-10-24T07:21:49Z minutes=- runs=2 waited=- wait=- prove=- rework=- width=-
  sitrep-card.test.sh red promised=29s actual=31s ratio=1.07
  card.test.sh green promised=11s actual=13s ratio=1.18
T14 queue ready=2026-10-24T07:41:11Z landed=2026-10-24T07:44:11Z minutes=3.0 runs=1 waited=120s wait=2.0 prove=1.0 rework=0.0 width=4
  asks.test.sh green promised=51s actual=59s ratio=1.16
T13 queue ready=2026-10-24T07:46:22Z landed=2026-10-24T07:46:45Z minutes=0.4 runs=1 waited=10s wait=0.2 prove=0.2 rework=0.0 width=3
  card.test.sh green promised=14s actual=13s ratio=0.93
T3 queue ready=2026-10-24T07:37:03Z landed=2026-10-24T07:54:07Z minutes=17.1 runs=4 waited=19s wait=0.3 prove=9.0 rework=7.7 width=4
  sitrep.test.sh red promised=131s actual=191s ratio=1.46
  handoff-file.test.sh green promised=37s actual=58s ratio=1.57
  sitrep.test.sh green promised=144s actual=183s ratio=1.27
  handoff-file.test.sh green promised=50s actual=54s ratio=1.08
T5 queue ready=2026-10-24T08:31:42Z landed=2026-10-24T08:37:11Z minutes=5.5 runs=8 waited=8s wait=0.1 prove=5.3 rework=0.0 width=4
  words.test.sh green promised=5s actual=10s ratio=2.00
  rehearsal.test.sh green promised=6s actual=11s ratio=1.83
  rehearsal-failed-review.test.sh green promised=314s actual=320s ratio=1.02
  rehearsal-release-waiting.test.sh green promised=306s actual=315s ratio=1.03
  rehearsal-stop-rule.test.sh green promised=14s actual=15s ratio=1.07
  sitrep-card.test.sh green promised=21s actual=28s ratio=1.33
  sitrep.test.sh green promised=194s actual=199s ratio=1.03
  card.test.sh green promised=12s actual=16s ratio=1.33
T10 queue ready=2026-10-24T08:48:52Z landed=2026-10-24T08:50:07Z minutes=1.2 runs=5 waited=7s wait=0.1 prove=1.1 rework=0.0 width=4
  release-check.test.sh green promised=72s actual=67s ratio=0.93
  commands.test.sh green promised=1s actual=1s ratio=1.00
  doctor-version.test.sh green promised=75s actual=63s ratio=0.84
  render.test.sh green promised=18s actual=19s ratio=1.06
  words.test.sh green promised=10s actual=11s ratio=1.10
T15 queue ready=2026-10-24T08:56:31Z landed=2026-10-24T08:59:44Z minutes=3.2 runs=3 waited=10s wait=0.2 prove=3.0 rework=0.0 width=4
  shell-lint.test.sh green promised=29s actual=34s ratio=1.17
  sitrep.test.sh green promised=192s actual=182s ratio=0.95
  handoff-file.test.sh green promised=58s actual=55s ratio=0.95
T16 queue ready=2026-10-24T10:10:17Z landed=2026-10-24T10:13:00Z minutes=2.7 runs=4 waited=112s wait=1.9 prove=0.8 rework=0.0 width=4
  sitrep-card.test.sh green promised=22s actual=24s ratio=1.09
  card.test.sh green promised=8s actual=13s ratio=1.62
  sitrep-card.test.sh green promised=18s actual=25s ratio=1.39
  card.test.sh green promised=8s actual=14s ratio=1.75
T18 queue ready=2026-10-24T10:30:45Z landed=2026-10-24T10:31:37Z minutes=0.9 runs=2 waited=25s wait=0.4 prove=0.5 rework=0.0 width=4
  sitrep-card.test.sh green promised=17s actual=26s ratio=1.53
  card.test.sh red promised=10s actual=14s ratio=1.40
wt/44-T20 hand ready=- landed=2026-10-24T15:57:06Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
```

## 1.26.0 — 2026-10-22

This is the run closes with no hand-hold release. Two runs in a row closed by hand: wave 41 spent its last six hours on
the door's check closure, and wave 42 built in seven hours and spent nine more on hand edits to the plan, verb refusals
in a loop, and a Patrol the stop wall demanded and resume denied. This release is measured on the close itself. A
scripted replay takes a run from the failed-review state to `delivered:` through the verbs alone, with the project's
real release check declared, and this run's own close counts its hand-holds at zero (D2). The replay was built first
and red first. The judge of a landing is now the last release's check, a fixed commit no landing can rewrite, run
against the project's own plan and record (D3, ADR-070). The check's files are a declared list the card prints as
information, and the code that guessed them is deleted (D5). A fix born of a failing review is the one landing admitted
past judgment, and its green landing answers the review and closes its ask (D4). The preflight reads the run's own
record, the tick never offers a held merge, a hand landing records its suites, and the four verbs that refused each
other on a plan with no ledger now write their cells or name the verb that does (D6, D7). The four places that decide
whether a Patrol is owed read one rule, the scale cell, and a suite declares the files it pins so the brief names them
(D8). The close says less, and close-out renders the release entry's review list from the record, so a person types
only the prose (D12). Two 1.24.0 limits close: "after the release" is publish order, and the cap on tests compares
with the base (D9). The release approval card renews a stale approval, which the replay found as a deadlock. Theme 7,
the sitrep's four leftovers, comes last: one parser for the design ledger, numbers bound to the words that name them,
waiting spans taken from the record, and a predicted close that counts running rows at what they have left (D10,
D13). The design was approved on one condition, which held for every row: "I only approve if we delete the tests
associated with the code we're deleting." Each row that deletes code deleted the tests that pinned only that code, in
the same landing (Δ8). This is a minor release by the policy above: the replay, the fixed judge, the declared list,
the born fix, the renewed approval and the scale cell's four checks are new capability, and the verbs and functions
removed were defects of their own. `canonical_sdlc_version` stays 14.

**Migration.** Rows that changed what a script of yours may meet:
- T2: the release check runs from one function, `worktree_check_run` in `lib/worktree.sh`, for the `release-check`
  verb, the door and the hand scan. It checks out the release base in a landing tree and runs the declared command
  there with `BIONIC_CHECK_PROJECT=<project root>`. A check of yours reads its plan, its record and `release-note`
  from that variable, and falls back to the working directory's top when it is unset. `judged-by=` now names the judge
  commit (`judged-by=<judge12>`, with `changed-here=<paths>` after it when a declared file changed). The
  `judged-by=target` refusal is gone: a landing that changes the check's files is judged like any other.
- T3: `release-check-files:` in `.bionic/config.yaml` is a space-separated list of paths or globs, one `*` staying
  within one directory. A project that declares none has no files to name. `_wt_check_judge` takes three arguments
  (repository, base, head), and `_wt_check_closure`, `_wt_check_loads`, `_wt_repo_paths` and `_wt_check_beside` no longer
  exist.
- T4: at `current: 8` or `9` the door admits one landing, a row whose `--born <record>#<n>` marker names a finding of
  the newest failing review. That landing re-derives the review, and when it no longer fails, `waive:<question>` is
  closed on the run's register with `by=landing <row>`. A row born of a regression's red is still refused.
- T5: a plan verb's copy and close-out's preflight copy carry `dry_of=<plan>` on their session marker, and
  `proof_debt_origin` reads the named plan's landing record for either. A review that derives `flag` opens no
  `waive:` ask.
- T6: `row-landed <row> <merge> <at> --by-hand <who> <why>` takes `--suites <a,b>`, `--green-at <commit>` and `--log
  <path>`, all three or none (a partial set is a usage error, exit 2). It writes the `ready` event and one green verdict
  per suite, as `spawn-worktree.sh land --by-hand` does.
- T7: while `hold:merge` is open on the run's register, the tick's FILL does not name the integrate row and the stop
  wall counts it not ready.
- T8: `task-add` for a review row renders `Files` from the questions the plan's rigor and scale deal, one
  `record/<wave>/critic-<question>.md` each, and the first goes to the `artifact` cell. `deliver` reads the `## Tasks`
  artifact cell when the plan has no `## Dispatch ledger`. `task-set <row> Files=` writes any row no open contract
  holds, and `amend` on a closed contract names it. `step-field 8` takes `cleanup`, `tmp-wiped` and `tasks-completed`,
  one pair per call, at Step 8 only. Refusals name the verb that writes the cell.
- T9: the tick writes no Patrol stamp, and the stop wall judges none, when the plan's scale cell says `no` (task
  scale). Resume and the dispatch wall already read the cell. For a held integrate row the tick prints `WAIT T<n> —
  hold:merge open: <title>`.
- T10: a suite declares the files it pins in a `# pins: <path> [<path>…]` line of its opening comment block.
  `brief <row>` adds one `<path>  # (pinned by <suite>)` line under `Files:` for each pinned path the row's cell lacks,
  and the dispatch wall's Files check accepts them. `poker_brief_index_suites` is deleted.
- T11: `close-out.sh` prints no `scorecard:` line. `continuation.md` keeps `## Landings` and `## Scorecard`. `run`
  renders the release entry's `### The reviews` from the plan, commits it on the working branch under the author
  `bionic close-out`, and appends `line/v1|ev=close-out|part=reviews|commit=<sha>|branch=<name>|at=<ISO-UTC>` to the
  landing record. `check` prints what `run` would do and writes nothing.
- T12: "after the release" is read from the landing record's publish order (`_units_publish_order` in `lib/units.sh`),
  as the line already read it. A plan with no readable record keeps plan order.
- T13: `ratio_check` reads `BIONIC_CHECK_BASE`. A head over the cap is admitted when its test lines are at or under the
  base's and refused when they rose, and the line prints `test-ratio: <tests>/<code> (base <tests>/<code>)`. With no
  readable base the head is judged alone.
- T14: `CARD_SITREP_MLINES` entries are `Label=key:word,word`, the one place a sheet line's words are declared. The
  card check binds each number in a Metrics row to the first declared word that follows it, and refuses a number placed
  before the other line's word. `clock.forecast` is a Pace line.
- T22: the sheet's `close.*` lines read a new basis: the predicted close is now plus the longer of `close.chain` and the
  longest remaining time of a running task. A running task counts its size less its elapsed time, floored at its
  cadence. Build tasks scale by the landed build tasks' own time over their size once three have landed, and every other
  kind counts at face value. A task held on an ask is unscaled and named. `close.unscaled` is the same basis at 1×.
- T23: after a fix lands past the approved head, the release approval card puts the release approval again, naming the
  earlier head and what landed since. `reply` then writes a second `approved: release` line at the new head, and
  `current 8 --check` and close-out read the newest one. The stale refusal has one spelling, `cur8_stale_line` in
  `hooks/poker/judge.sh`.
- T26: `units_validate <plan> [<origin>]` and `units_post_readers <plan> [<origin>]` take an optional origin plan whose
  landing record is read in place of the copy's. An absent operand reads the plan itself. The commit gate hands
  `BIONIC_DEBTS_ORIGIN` to its one table judgment, only when `BIONIC_DEBTS_PLAN` is the plan it judges.
- T33: the integrate row runs `session-poker.sh reviews-part <row>` before its push and `gh pr create`. It commits the
  entry's `### The reviews` on the working branch under `bionic line`, appends `ev=integrate|row=<row>|part=reviews` to
  the landing record, and never pushes. `deliver` refuses an integrate row while the part would still render. The
  judge (`proof_part_base` in `lib/proof.sh`) holds that commit covered by the release check and the approval at its
  parent while it is byte for byte a fresh render. Close-out writes the part only when no earlier verb did. The renderer
  is `line_reviews_state` in `lib/line.sh`, and the part's first line no longer names close-out.

### The judge is the last release (D3, D5, ADR-070)

- T2 (`T2.md`): the one runner and the one judge. The release base, the nearest release tag below the head, is checked
  out in a landing tree for every run of the check. The line renders the entry's landing numbers through the judge's copy
  of `release-note`, so a format change takes effect one release late.
- T3 (`T3.md`): the declared list. The closure that guessed the check's files is deleted with the door-landing and
  worktree sections that pinned only it. Bionic's own line names `tests/lib/*.sh`, `payload/scripts/lib/*.sh`,
  `hooks/session-poker.sh` and `hooks/poker/*.sh`.
- T6 (`T6.md`): a hand landing records its suites, so the one route past the door is no longer a landing with no
  evidence behind it. The hand scan's call into the declared list is tidied.
- T13 (`T13.md`): the cap on tests compares with the base, so a head over the cap is admitted only when it cut its tests.

### The close is one state machine (D2, D4, D6, D7, D12)

- T1 (`T1.md`): the replay, `tests/close-replay.test.sh`, over the rehearsal's sandbox from the failed-review state to
  `delivered:`. It landed red, and its seven holes named the rows below.
- T4 (`T4.md`): the born fix lands at step 8 and closes its review's ask. The step never moves back.
- T5 (`T5.md`): the preflight reads the run's own record, so a fix that answered a review is no longer read as failing
  at the close, and a flag opens no ask.
- T7 (`T7.md`): the tick never offers a held merge.
- T8 (`T8.md`): the verbs write their cells. No `deliver`, `amend`, `task-set` or `step-field` call is refused for a
  cell the verbs cannot write.
- T11 (`T11.md`): the close says less, and close-out renders the entry's reviews. Step 9 shows the ten parts and no
  scorecard block, and Step 2 says a card put for approval is the real verb's or marked a mock-up.
- T23 (`T23.md`): the release approval card renews a stale approval. This was the deadlock the replay found: the only
  place to renew the approval refused to draw.
- T24 (`T24.md`): the replay reads the entry. After close-out the entry's reviews part names the failed-then-fixed
  review as registered.

### The Patrol and the brief (D8)

- T9 (`T9.md`): the tick and the stop wall read the scale cell, and the tick names a held merge.
- T10 (`T10.md`): a suite declares its pins and the brief names them. The dead suite index is deleted.
- T25 (`T25.md`): the dispatch text and the brief scaffold say so.

### After the release, and the one record (D6, D9)

- T12 (`T12.md`): "after the release" is publish order.
- T26 (`T26.md`): the commit gate and the plan verbs hand the origin's record to the reader rule, so a born fix row's
  reader is no longer refused on a dry copy.

### Theme 7: the sitrep's leftovers (D10, D13)

- T14 (`T14.md`): the card check binds each number to the word beside it, and Pace may cite the forecast.
- T15 (`T15.md`): one parser for the design ledger and one for the landing record, and waiting spans from the record or
  marked partial. The second landing-record parser is deleted, which turned a red section green.
- T22 (`T22.md`): the predicted close counts what is running and scales by kind, and a verify row is upstream of the
  integrate row.

### The walk, the regression and the critic

- T16 (`walk.md`): the walk. The replay and the sandbox's close-out are read as a user would, and the
  verification matrix is filled from the landings' logs.
- T17 (`T17.md`): the whole regression, once after the build.
- T18 (`critic-evidence.md`, `critic-adversarial.md`, `critic-structure.md`): the critic's review of the whole, one record
  for each question.

### The release

- T19 (`T19.md`): this entry, `plugin.json` 1.26.0, the help and version pages rendered by `agents-src/render.sh`,
  `rendered.sha256` refreshed, and ADR-070. T20 (`T20-pr.md`) opens the pull request on the release card's word, and
  T21 (`continuation.md`) closes the run.

### The reviews

Rendered from the plan's review and waiver lines, in the order they were registered.

- evidence review, whole: fail at 29cfb97b by w43-T18, 2026-10-22T22:34:22Z (`critic-evidence.md`)
- adversarial review, whole: fail at 29cfb97b by w43-T18, 2026-10-22T22:34:25Z (`critic-adversarial.md`)
- structure review, whole: flag at 29cfb97b by w43-T18, 2026-10-22T22:34:27Z (`critic-structure.md`)
- evidence review, piece: fail at 8d99ee4a by w43-T35, 2026-10-23T00:00:29Z (`critic-evidence-2.md`)
- adversarial review, piece: fail at 8d99ee4a by w43-T35, 2026-10-23T00:00:31Z (`critic-adversarial-2.md`)
- structure review, piece: flag at 8d99ee4a by w43-T35, 2026-10-23T00:00:33Z (`critic-structure-2.md`)

### Known limits

- A second `reply` after a second release card is untested as a pair. The replay's `reply` at the fix's head ran, but
  `approve merge` still refuses a second approval ("An approval is recorded once"), and no test drives a `reply` that
  replays both after two cards. (`T1.md` hole 7, `T23.md`)
- The replay's own log part is not yet held by its tests. At the build's last row the whole regression showed the
  replay reaching `delivered:` through the verbs (CL-1), the person's merge leaving main on the head the check held
  (PR-4), and the entry's reviews part as registered (EN-1 to EN-6c). Three rows failed: CL-8, VB-1 and VB-2, which read
  the commands, exits and hand-write marks the replay logs for itself. (`record/wave-43-no-hand-hold/regression-run-29cfb97b21fffa6c6db602e7ecccceb2954a21e6.log`)
- The first landing of the pinned judge, T2, went in by hand: the old door refused it for changing a file its closure
  named, and `row-landed` recorded no suites until T6. It is the one hand landing the pin removes for every later wave.
  (A-orch.11)
- A project whose release base predates its `release-check:` script is refused by the check's own missing file until its
  next release. (`T2.md` Holes)
- The judge at 1.26.0 is the 1.25.0 check, which ignores `BIONIC_CHECK_PROJECT`, so this run's landings passed the Known
  limits and the landing numbers with "no plan names release". From the first landing after this release the judge is 1.26.0's check, which reads the plan.
  (`T2.md` Holes)
- No suite pins the door's check-dirtied arm. (`T2.md` Holes)
- A head over the cap on tests whose base was under it is admitted when its test lines are unchanged or cut, so a
  code-only deletion that tips a clean base over the cap lands. The rule is also judged by the release base's copy, so
  it bites from the next release. (`T13.md`, A-T13.1, A-orch.15)
- A hand landing with `--suites` writes its verdicts after the line publishes, so a born row landed by hand at step 8
  leaves the review's ask open until a regression covers it. (A-T4.4)
- `row-landed`'s `ready` event carries `branch=-` and `tree=-`, since the verb is given neither, and `--green-at` finds
  a commit only in the project root, not one only a linked worktree holds. (`T6.md` Holes)
- `step-field` takes one pair per call, so the Step 8 triple is three calls, and its usage line still lists the old
  fields. An unknown key's refusal names no verb. (`T8.md` Holes, A-T8.8)
- On a plan with neither an artifact column nor a ledger, `deliver`, `task-set` and `amend` point at each other, and
  `amend` can widen a contract but not narrow it to one record. (`T8.md` Holes, A-T8.5)
- session-poker-5 was not run on T8's final commit. The landing re-ran the other suites there, and the whole regression
  covers it. (`T8.md` Holes)
- `stop-orders.sh stopped` removes a row's tree through the session's own workspace record. After a `/clear` it cannot
  resolve a tree a predecessor session spawned, says nothing, and leaves the tree standing. (A-orch.23)
- The dispatch wall admits a `Suites:` or `Lands-on:` entry that is not a suite under `tests/`, and no verb narrows a
  contract's suites, since `amend` only widens. A header comment in `render.test.sh` still names the deleted
  `docs-pins.test.sh`. (A-orch.29)
- The card check binds a number to the word beside it, not to its place inside the line. A line that holds several
  numbers passes any of them against its word, so "1 green and 11 red" over "11 green, 1 red" passes. (A-T14.4)
- The words, rehearsal and sitrep-card suites feed metric rows through `card.sh` and were outside T14's suites, so
  the binding rule was traced against them by hand and not run. (A-orch.32, A-T14.2)
- A ledger heading of the form `D6 settled by …` with no reply or parenthesis after the verb is no entry to the one
  ledger parser. Wave 42's ruling on its Δ19 plan has no clock, so its waiting span is lost. (`T15.md` Holes,
  A-orch.16)
- `approve <name>` at a second head is unchanged for every name but `release`. The stale card re-puts only the release.
  (A-T23.4)
- `hooks/poker/line.sh`, `hooks/poker/roster.sh` and the governing-skill hook's temporary copy each judge a plan copy
  with no origin, so a born fix row's reader keeps the plan-order answer there. (A-T26.4, `T12.md` Holes)
- `hooks/stop.sh`'s library list does not name `scale.sh`. The stop wall sources it from its own library directory, and
  a directory without it keeps a Patrol assumed. (`T9.md` Holes, A-T9.3)
- A pin read from a suite changed after the branch tip is not seen by `brief` until the suite lands. (`T10.md` Holes)
- The tick's FILL, the dispatch wall and the stop wall disagree on the writer cap's arithmetic, so a FILL may name a row
  the wall refuses, and none says when writer slots sit idle behind one pending row. (A-orch.33, A-orch.4)
- A goal missed by a red the plan declares opens a `decide:goal:<name>` ask that needs no ruling. (A-orch.19)
- A plan's `deps` cell that names a task id is refused beside a `reads` column, though the Step 3 card draws it. (A-orch.1)
- A writer reads a reply only when it is idle, and a writer that goes from suite to suite to `ready` has no idle turn,
  so a question to the orchestrator waits for the writer's next idle turn. (A-orch.10)
- The door-landing §COPY-4 arm c4-1 stays: its subject is the new runner reading an absolute word under the root in the
  judge tree, which no other suite pins.
- The handoff head says Blocked on you: yes over any open ask, while the sitrep card lists only the asks that hold a
  task, the release or the merge; the handoff follows the card next release.

### The landing numbers

`landing-report --rows` at 9349e5ddd5a457e3a73433d082a05d347ea5b8de on 2026-10-23T00:23:30Z:

```
landings: queue=27 hand=1 git=0 · ready-to-landed median=5.4m p75=7.5m max=11.3m · runs: green=82 red=11 none=4 discarded=3 red-then-green=0 run=271 reused=0 absent=0 · waited median=15s · killed=6
T1 queue ready=2026-10-22T17:18:08Z landed=2026-10-22T17:23:07Z minutes=5.0 runs=1 waited=14s wait=0.2 prove=4.8 rework=0.0 width=3
  close-replay.test.sh red promised=277s actual=285s ratio=1.03
T11 queue ready=2026-10-22T17:42:45Z landed=2026-10-22T17:47:20Z minutes=4.6 runs=4 waited=14s wait=0.2 prove=4.1 rework=0.3 width=3
  close-out-4.test.sh green promised=227s actual=244s ratio=1.07
  close-out-1.test.sh green promised=255s actual=178s ratio=0.70
  render.test.sh green promised=17s actual=16s ratio=0.94
  words.test.sh green promised=9s actual=11s ratio=1.22
T7 queue ready=2026-10-22T17:46:51Z landed=2026-10-22T17:49:13Z minutes=2.4 runs=3 waited=51s wait=0.8 prove=1.5 rework=0.0 width=3
  asks.test.sh green promised=30s actual=35s ratio=1.17
  session-poker-2.test.sh green promised=102s actual=90s ratio=0.88
  stop.test.sh green promised=39s actual=39s ratio=1.00
T10 queue ready=2026-10-22T18:17:45Z landed=2026-10-22T18:29:04Z minutes=11.3 runs=4 waited=583s wait=9.7 prove=1.6 rework=0.0 width=3
  session-poker-4.test.sh green promised=91s actual=95s ratio=1.04
  words.test.sh green promised=9s actual=12s ratio=1.33
  sitrep-card.test.sh green promised=28s actual=33s ratio=1.18
  shell-lint.test.sh red promised=35s actual=35s ratio=1.00
T2 hand ready=- landed=2026-10-22T18:40:37Z minutes=- runs=5 waited=- wait=- prove=- rework=- width=-
  door-landing.test.sh green promised=255s actual=360s ratio=1.41
  release-check.test.sh green promised=50s actual=73s ratio=1.46
  landing-line-1.test.sh red promised=276s actual=339s ratio=1.23
  landing-line-2.test.sh green promised=152s actual=174s ratio=1.14
  worktree.test.sh green promised=37s actual=38s ratio=1.03
T5 queue ready=2026-10-22T18:46:37Z landed=2026-10-22T18:52:01Z minutes=5.4 runs=4 waited=49s wait=0.8 prove=4.6 rework=0.0 width=1
  close-out-4.test.sh green promised=244s actual=274s ratio=1.12
  asks.test.sh green promised=36s actual=44s ratio=1.22
  close-out-1.test.sh green promised=197s actual=193s ratio=0.98
  shell-lint.test.sh red promised=35s actual=36s ratio=1.03
T12 queue ready=2026-10-22T18:55:46Z landed=2026-10-22T19:05:21Z minutes=9.6 runs=3 waited=12s wait=0.2 prove=9.4 rework=0.0 width=3
  units.test.sh green promised=10s actual=19s ratio=1.90
  landing-line-1.test.sh red promised=209s actual=283s ratio=1.35
  canonical-sdlc-evidence-gate-2.test.sh green promised=26s actual=53s ratio=2.04
T13 queue ready=2026-10-22T18:57:10Z landed=2026-10-22T19:07:13Z minutes=10.1 runs=2 waited=536s wait=8.9 prove=1.1 rework=0.0 width=4
  release-check.test.sh green promised=48s actual=65s ratio=1.35
  shell-lint.test.sh red promised=17s actual=32s ratio=1.88
T15 queue ready=2026-10-22T19:39:39Z landed=2026-10-22T19:45:09Z minutes=5.5 runs=4 waited=13s wait=0.2 prove=5.3 rework=0.0 width=3
  sitrep.test.sh green promised=108s actual=141s ratio=1.31
  landing-line-1.test.sh green promised=243s actual=315s ratio=1.30
  sitrep-card.test.sh green promised=33s actual=34s ratio=1.03
  shell-lint.test.sh red promised=33s actual=35s ratio=1.06
T3 queue ready=2026-10-22T19:47:14Z landed=2026-10-22T19:53:15Z minutes=6.0 runs=4 waited=13s wait=0.2 prove=5.5 rework=0.3 width=3
  door-landing.test.sh green promised=210s actual=307s ratio=1.46
  worktree.test.sh green promised=22s actual=45s ratio=2.05
  release-approval.test.sh green promised=211s actual=331s ratio=1.57
  shell-lint.test.sh red promised=31s actual=35s ratio=1.13
T4 queue ready=2026-10-22T19:54:02Z landed=2026-10-22T19:59:36Z minutes=5.6 runs=5 waited=12s wait=0.2 prove=5.0 rework=0.3 width=4
  landing-line-1.test.sh green promised=191s actual=300s ratio=1.57
  landing-line-2.test.sh green promised=85s actual=162s ratio=1.91
  asks.test.sh green promised=31s actual=60s ratio=1.94
  worktree.test.sh green promised=24s actual=45s ratio=1.88
  shell-lint.test.sh red promised=35s actual=36s ratio=1.03
T24 queue ready=2026-10-22T20:21:44Z landed=2026-10-22T20:22:31Z minutes=0.8 runs=1 waited=13s wait=0.2 prove=0.6 rework=0.0 width=2
  shell-lint.test.sh green promised=36s actual=33s ratio=0.92
T8 queue ready=2026-10-22T20:39:10Z landed=2026-10-22T20:45:59Z minutes=6.8 runs=4 waited=15s wait=0.2 prove=6.3 rework=0.3 width=4
  session-poker-4.test.sh green promised=109s actual=115s ratio=1.06
  session-poker-3.test.sh green promised=71s actual=79s ratio=1.11
  landing-line-1.test.sh green promised=305s actual=294s ratio=0.96
  shell-lint.test.sh green promised=35s actual=34s ratio=0.97
T6 queue ready=2026-10-22T20:41:04Z landed=2026-10-22T20:52:12Z minutes=11.1 runs=4 waited=309s wait=5.2 prove=5.6 rework=0.4 width=3
  session-poker-4.test.sh green promised=94s actual=132s ratio=1.40
  landing-line-1.test.sh green promised=246s actual=335s ratio=1.36
  door-landing.test.sh green promised=222s actual=323s ratio=1.45
  shell-lint.test.sh green promised=34s actual=36s ratio=1.06
T25 queue ready=2026-10-22T21:01:02Z landed=2026-10-22T21:03:45Z minutes=2.7 runs=6 waited=135s wait=2.2 prove=0.5 rework=0.0 width=2
  render.test.sh green promised=12s actual=16s ratio=1.33
  docs-pins.test.sh none promised=116s actual=1s ratio=0.01
  bash-walls.test.sh green promised=17s actual=22s ratio=1.29
  docs-pins.test.sh none promised=1s actual=1s ratio=1.00
  docs-pins.test.sh none promised=1s actual=1s ratio=1.00
  docs-pins.test.sh none promised=1s actual=2s ratio=2.00
T23 queue ready=2026-10-22T21:01:12Z landed=2026-10-22T21:09:35Z minutes=8.4 runs=9 waited=59s wait=1.0 prove=7.4 rework=0.0 width=4
  release-approval.test.sh discarded promised=379s actual=- ratio=-
  card.test.sh green promised=9s actual=16s ratio=1.78
  shell-lint.test.sh discarded promised=27s actual=- ratio=-
  release-approval.test.sh discarded promised=379s actual=- ratio=-
  card.test.sh green promised=11s actual=15s ratio=1.36
  shell-lint.test.sh green promised=36s actual=33s ratio=0.92
  release-approval.test.sh green promised=379s actual=336s ratio=0.89
  card.test.sh green promised=16s actual=14s ratio=0.88
  shell-lint.test.sh green promised=34s actual=34s ratio=1.00
T14 queue ready=2026-10-22T21:08:26Z landed=2026-10-22T21:10:20Z minutes=1.9 runs=1 waited=83s wait=1.4 prove=0.5 rework=0.0 width=3
  sitrep-card.test.sh green promised=25s actual=29s ratio=1.16
T26 queue ready=2026-10-22T21:14:42Z landed=2026-10-22T21:16:44Z minutes=2.0 runs=3 waited=13s wait=0.2 prove=0.9 rework=0.9 width=3
  canonical-sdlc-evidence-gate-2.test.sh green promised=32s actual=56s ratio=1.75
  units.test.sh green promised=16s actual=22s ratio=1.38
  bash-walls.test.sh green promised=20s actual=25s ratio=1.25
T9 queue ready=2026-10-22T21:22:48Z landed=2026-10-22T21:23:52Z minutes=1.1 runs=2 waited=14s wait=0.2 prove=0.8 rework=0.0 width=3
  patrol-revive.test.sh green promised=31s actual=28s ratio=0.90
  asks.test.sh green promised=57s actual=50s ratio=0.88
T22 queue ready=2026-10-22T21:40:17Z landed=2026-10-22T21:43:10Z minutes=2.9 runs=2 waited=14s wait=0.2 prove=2.4 rework=0.3 width=4
  sitrep.test.sh green promised=140s actual=141s ratio=1.01
  sitrep-card.test.sh green promised=16s actual=31s ratio=1.94
T19 queue ready=2026-10-22T22:24:53Z landed=2026-10-22T22:31:34Z minutes=6.7 runs=15 waited=23s wait=0.4 prove=4.3 rework=2.0 width=3
  release-check.test.sh green promised=62s actual=82s ratio=1.32
  commands.test.sh green promised=1s actual=1s ratio=1.00
  doctor-version.test.sh green promised=38s actual=76s ratio=2.00
  render.test.sh green promised=12s actual=21s ratio=1.75
  words.test.sh red promised=6s actual=13s ratio=2.17
  release-check.test.sh green promised=82s actual=81s ratio=0.99
  commands.test.sh green promised=1s actual=1s ratio=1.00
  doctor-version.test.sh green promised=76s actual=75s ratio=0.99
  render.test.sh green promised=21s actual=16s ratio=0.76
  words.test.sh red promised=13s actual=9s ratio=0.69
  release-check.test.sh green promised=82s actual=75s ratio=0.91
  commands.test.sh green promised=1s actual=1s ratio=1.00
  doctor-version.test.sh green promised=49s actual=70s ratio=1.43
  render.test.sh green promised=16s actual=18s ratio=1.12
  words.test.sh green promised=10s actual=11s ratio=1.10
T28 queue ready=2026-10-22T22:43:43Z landed=2026-10-22T22:45:58Z minutes=2.2 runs=2 waited=15s wait=0.2 prove=2.0 rework=0.0 width=2
  dispatch-preflight-4a.test.sh green promised=68s actual=79s ratio=1.16
  session-poker-4.test.sh green promised=83s actual=119s ratio=1.43
T29 queue ready=2026-10-22T22:45:00Z landed=2026-10-22T22:51:20Z minutes=6.3 runs=1 waited=73s wait=1.2 prove=5.1 rework=0.0 width=3
  door-card.test.sh green promised=307s actual=306s ratio=1.00
T27 queue ready=2026-10-22T22:52:29Z landed=2026-10-22T23:00:35Z minutes=8.1 runs=1 waited=15s wait=0.2 prove=7.8 rework=0.0 width=4
  close-replay.test.sh green promised=334s actual=470s ratio=1.41
T34 queue ready=2026-10-22T23:20:57Z landed=2026-10-22T23:23:46Z minutes=2.8 runs=2 waited=15s wait=0.2 prove=2.6 rework=0.0 width=4
  sitrep.test.sh green promised=151s actual=154s ratio=1.02
  sitrep-card.test.sh green promised=30s actual=34s ratio=1.13
T31 queue ready=2026-10-22T23:31:11Z landed=2026-10-22T23:35:24Z minutes=4.2 runs=2 waited=15s wait=0.2 prove=4.0 rework=0.0 width=3
  regression-rename.test.sh green promised=11s actual=14s ratio=1.27
  close-out-4.test.sh green promised=200s actual=237s ratio=1.19
T32 queue ready=2026-10-22T23:35:10Z landed=2026-10-22T23:36:43Z minutes=1.6 runs=1 waited=31s wait=0.5 prove=0.2 rework=0.8 width=3
  rehearsal.test.sh green promised=13s actual=12s ratio=0.92
T33 queue ready=2026-10-23T00:08:18Z landed=2026-10-23T00:19:08Z minutes=10.8 runs=3 waited=142s wait=2.4 prove=8.5 rework=0.0 width=3
  close-out-4.test.sh green promised=253s actual=306s ratio=1.21
  close-replay.test.sh green promised=470s actual=506s ratio=1.08
  landing-line-1.test.sh green promised=335s actual=348s ratio=1.04
```

## 1.25.0 — 2026-10-21

This is the sitrep owes release. The sitrep tells the user what they owe. It is a card drawn by the one card
renderer, the same one the Step 0 to 3 cards use (D1), and the release approval card moved onto that renderer too
(Δ2). The verb gives facts and no page: `sitrep` prints a fact sheet of measurements, each naming what it measures, its
unit and its source (D7), and the model writes every row of the card from it (D1, reopened as Δ17). The Metrics are
numbers and the Assessment is judgment: a grade by pace, weighed against six questions (D2). Code checks what must
never be wrong against the sheet the judgment was written from: every ask, step and open task is on the card, no number
is one the sheet lacks, no line is wider than 100 columns, and the sheet is under ten minutes old (Δ19). Every ask
belongs to the run, in one register that every session of the run writes and reads, so a card drawn by any session shows
every ask; the 8:14 AM page that said "Nothing" over a held merge cannot recur (D3, ADR-069). The four run states a
person can owe something in (a failed review, a release card waiting on its reply, an open stop-rule question, and
nothing owed) are rehearsed with the real tool in a sandbox, and their cards are kept (D5). The words are one
vocabulary on every surface the user reads: "review", never "reading" or "reader", and a goal nobody measures is "not
measured". This is a minor release by the policy above: the register, the rehearsal and the card check are new
capability, and no verb is removed. `canonical_sdlc_version` stays 14.

**Migration.** Rows that changed what a script may meet:
- T1: an ask of a run lives in `record/<run>/asks.state`, one register per run, in the line format of the session
  store (`owed/v1`). A session bound to a run writes and reads it, close-out's stand-in sessions included; read it
  through `owed_file`, never through `owed-<sid>.state` by path. With no run open an ask stays in the session's own
  store. Asks raised before 1.25.0 are not moved into a register.
- T22: the handoff's State writes `written:` as a local 12-hour clock time (`3:00 PM`) and an `instant: <ISO>` line
  beside it. The STALE reader takes `instant:` first and falls back to an ISO `written:`, so a handoff written at
  1.24.x still reads.
- T24: `sitrep card` takes the judgment as rows: `call:`, `task: <label>: <text>`, `metric: <Label>: <text>`,
  `grade:`, `point:`, `ask <key>[, <key>]: <text>`, and one to three `close:` rows. It draws only from the sheet that
  `sitrep` last saved under `.bionic/tmp`, and refuses when that sheet is ten minutes old or more; the asks it checks
  are read fresh. A card that fails a check prints its reasons and none of itself.
- T25: the sheet's `metric.*` lines are gone. The measured lines of the sheet's definitions page replace them (see
  `sheet-definitions.md`): clock, work, pace and close, correctness, waste, goals and asks.

### Asks belong to the run (D3, ADR-069)

- T1 (`T1-register.md`): the register, and the release approval card offering a waiver for every ask recorded for the
  run, not only the caller's session.
- T2 (`T2-asks-raised.md`): every ask is recorded when it is raised. A refused close-out holds the merge as an ask with
  its reason; a failed review is an ask from the moment its result is recorded; a stop-rule call and a carried gap have
  verbs; a decision's wait line names every row, merge or release held on it.
- T13 (`T13-stragglers.md`): the readers and suites that went to the session file by path now go through the register.

### The sitrep is a card of measurements and judgment (D1, D2, D7, Δ17, Δ19)

- T3 (`T3-fact-sheet.md`): the verb prints a fact sheet, local 12-hour times throughout; the Score indicators, the
  reading rows and the grade verb are deleted with their writers and tests.
- T5 (`T5-sitrep-card.md`): the seven-section card and its check at the shared 100 columns: Call to action, Task list,
  Metrics, `Assessment: <grade>`, Blocked on you, Predicted close.
- T4 (`T4-release-card.md`): the release approval card is drawn by `card.sh release` on the same renderer, and says
  when the release changed the release check. The verb's own page renderer is deleted.
- T24 (`T24-model-rows.md`): the model writes every row; code draws the bullets and icons, capitalizes each row, and
  refuses a card that drops an ask, step or open task, or prints a number the sheet does not hold. The card is checked
  against the sheet the judgment was written from.
- T25 (`T25-measurements.md`): the sheet as measurements to the definitions page.
- T14, T18, T19, T20, T23 (`T14-sheet-fixes.md`, `T18-card-defects.md`, `T19-holds-labels.md`,
  `T20-runs-read-true.md`, `T23-sheet-facts.md`): defects found by using the card. Pace counts the run's landed tasks;
  a task row is one line; a held task is named by its label and by everything it waits on; no pace from under three
  landings scales the close; a goal the sitrep cannot measure says so.
- T22 (`T22-handoff-head.md`): the handoff head counts the sheet's open tasks and writes its clock in local time.

### The four run states, rehearsed (D5)

- T7 (`T7-rehearsal.md`): `tests/rehearsal.test.sh` plays a small run forward in a sandbox through the real commands
  to a failed review, a release card waiting on its reply, an open stop-rule question, and nothing owed, and draws each
  state's sheet and card.

### One vocabulary (REQ-9)

- T15 (`T15-vocabulary.md`), T16 (`T16-skill.md`), T17 (`T17-reworded-readers.md`) and T21 (`T21-walk-findings.md`):
  "review" and "not measured" on the skill texts, the release card, the handoff's head and the Patrol's status line,
  with a lint over those surfaces and their sources under agents-src/; the sitrep skill tells the model to record an
  ask before it puts it to the user in chat; the card's word check refuses "reading", "reader" and "unmeasured".

### The release

- T10 (`T10-release.md`): this entry, plugin.json 1.25.0, the help and version pages rendered by
  `agents-src/render.sh`, `rendered.sha256` refreshed, and ADR-069.

### The reviews

- The walk (`walk.md`, T8): the card and the verbs used as a user would, whose findings T21 fixed.
- The critic's review of the whole (`critic.md`, T9): evidence flag, adversarial fail, structure flag; its one S2 finding, a false card passing the check, fixed by T26 with 24 new tests, red first; the adversarial verdict waived by Chris Lehman on 2026-10-22 on that fix.
- Chris Lehman's verdict on the four cards (`cards.md`, T8, 2026-10-22): "all four yes": from each card alone, what he owes, what it holds and what each answer does.

### Known limits

- An ask other than a decision that was closed before 1.25.0 adds no minutes to the sitrep's waiting-on-you count,
  because the register kept no opened time before this release; asks closed from 1.25.0 on are counted.
  (`record/wave-42-sitrep-owes/critic-adversarial.md#2`)

### The landing numbers

`landing-report --rows` at 32b08f7f7d6ef842750481eb927a62593a8a4e67 on 2026-10-22T06:00:29Z:

```
landings: queue=20 hand=0 git=0 · ready-to-landed median=5.6m p75=9.2m max=22.4m · runs: green=90 red=4 none=0 discarded=0 red-then-green=0 run=258 reused=0 absent=0 · waited median=20s · killed=0
T1 queue ready=2026-10-21T19:21:16Z landed=2026-10-21T19:26:23Z minutes=5.1 runs=4 waited=18s wait=0.3 prove=4.8 rework=0.0 width=3
  asks.test.sh green promised=4s actual=7s ratio=1.75
  release-approval.test.sh green promised=283s actual=287s ratio=1.01
  notify.test.sh green promised=57s actual=68s ratio=1.19
  stop.test.sh green promised=37s actual=39s ratio=1.05
T4 queue ready=2026-10-21T19:23:51Z landed=2026-10-21T19:31:31Z minutes=7.7 runs=2 waited=170s wait=2.8 prove=4.8 rework=0.0 width=4
  card.test.sh green promised=11s actual=11s ratio=1.00
  release-approval.test.sh green promised=295s actual=289s ratio=0.98
T13 queue ready=2026-10-21T19:56:19Z landed=2026-10-21T20:00:44Z minutes=4.4 runs=7 waited=53s wait=0.9 prove=3.5 rework=0.0 width=2
  sitrep.test.sh green promised=129s actual=148s ratio=1.15
  session-poker-4.test.sh green promised=98s actual=109s ratio=1.11
  session-poker-5.test.sh green promised=88s actual=104s ratio=1.18
  handoff-file.test.sh green promised=44s actual=49s ratio=1.11
  bash-walls.test.sh green promised=23s actual=24s ratio=1.04
  patrol-stale.test.sh green promised=2s actual=3s ratio=1.50
  shell-lint.test.sh red promised=30s actual=34s ratio=1.13
T2 queue ready=2026-10-21T20:37:30Z landed=2026-10-21T20:43:00Z minutes=5.5 runs=6 waited=20s wait=0.3 prove=4.8 rework=0.4 width=3
  asks.test.sh green promised=14s actual=23s ratio=1.64
  sitrep.test.sh green promised=99s actual=149s ratio=1.51
  close-out-4.test.sh green promised=210s actual=285s ratio=1.36
  session-poker-3.test.sh green promised=71s actual=87s ratio=1.23
  session-poker-4.test.sh green promised=94s actual=106s ratio=1.13
  session-poker-5.test.sh green promised=100s actual=102s ratio=1.02
T3 queue ready=2026-10-21T20:42:32Z landed=2026-10-21T21:04:58Z minutes=22.4 runs=6 waited=45s wait=0.8 prove=6.3 rework=15.4 width=4
  sitrep.test.sh green promised=88s actual=112s ratio=1.27
  session-poker-2.test.sh green promised=51s actual=102s ratio=2.00
  session-poker-5.test.sh green promised=81s actual=103s ratio=1.27
  handoff-file.test.sh green promised=38s actual=63s ratio=1.66
  release-approval.test.sh green promised=298s actual=310s ratio=1.04
  close-out-4.test.sh green promised=285s actual=259s ratio=0.91
T15 queue ready=2026-10-21T21:45:01Z landed=2026-10-21T21:46:29Z minutes=1.5 runs=3 waited=20s wait=0.3 prove=1.1 rework=0.0 width=2
  words.test.sh green promised=4s actual=5s ratio=1.25
  shell-lint.test.sh red promised=32s actual=33s ratio=1.03
  render.test.sh green promised=17s actual=16s ratio=0.94
T5 queue ready=2026-10-21T21:56:46Z landed=2026-10-21T22:10:12Z minutes=13.4 runs=11 waited=20s wait=0.3 prove=13.1 rework=0.0 width=3
  sitrep-card.test.sh green promised=8s actual=10s ratio=1.25
  card.test.sh green promised=11s actual=14s ratio=1.27
  handoff-file.test.sh green promised=59s actual=65s ratio=1.10
  width.test.sh green promised=1s actual=1s ratio=1.00
  release-approval.test.sh red promised=274s actual=368s ratio=1.34
  close-out-4.test.sh green promised=256s actual=327s ratio=1.28
  door-card.test.sh green promised=187s actual=298s ratio=1.59
  landing-line-1.test.sh green promised=287s actual=313s ratio=1.09
  session-poker-4.test.sh green promised=106s actual=101s ratio=0.95
  sitrep.test.sh green promised=97s actual=85s ratio=0.88
  shell-lint.test.sh red promised=32s actual=31s ratio=0.97
T14 queue ready=2026-10-21T22:20:37Z landed=2026-10-21T22:25:57Z minutes=5.3 runs=4 waited=21s wait=0.3 prove=5.0 rework=0.0 width=4
  sitrep.test.sh green promised=62s actual=111s ratio=1.79
  handoff-file.test.sh green promised=65s actual=70s ratio=1.08
  shell-lint.test.sh green promised=25s actual=40s ratio=1.60
  close-out-4.test.sh green promised=281s actual=298s ratio=1.06
T17 queue ready=2026-10-21T22:32:13Z landed=2026-10-21T22:37:57Z minutes=5.7 runs=5 waited=19s wait=0.3 prove=5.4 rework=0.0 width=4
  release-approval.test.sh green promised=159s actual=324s ratio=2.04
  bash-walls-egd.test.sh green promised=22s actual=47s ratio=2.14
  notify.test.sh green promised=54s actual=80s ratio=1.48
  session-poker-4.test.sh green promised=71s actual=109s ratio=1.54
  asks.test.sh green promised=23s actual=21s ratio=0.91
T18 queue ready=2026-10-21T22:58:40Z landed=2026-10-21T23:00:45Z minutes=2.1 runs=4 waited=21s wait=0.3 prove=1.7 rework=0.0 width=3
  sitrep-card.test.sh green promised=9s actual=10s ratio=1.11
  sitrep.test.sh green promised=97s actual=103s ratio=1.06
  card.test.sh green promised=12s actual=15s ratio=1.25
  shell-lint.test.sh green promised=32s actual=34s ratio=1.06
T16 queue ready=2026-10-21T23:00:27Z landed=2026-10-21T23:02:52Z minutes=2.4 runs=6 waited=39s wait=0.7 prove=1.8 rework=0.0 width=3
  words.test.sh green promised=8s actual=9s ratio=1.12
  sitrep.test.sh green promised=103s actual=105s ratio=1.02
  sitrep-card.test.sh green promised=10s actual=11s ratio=1.10
  render.test.sh green promised=16s actual=18s ratio=1.12
  shell-lint.test.sh green promised=34s actual=36s ratio=1.06
  card.test.sh green promised=15s actual=15s ratio=1.00
T7 queue ready=2026-10-21T23:05:35Z landed=2026-10-21T23:14:41Z minutes=9.1 runs=2 waited=20s wait=0.3 prove=8.8 rework=0.0 width=3
  rehearsal.test.sh green promised=537s actual=526s ratio=0.98
  shell-lint.test.sh green promised=22s actual=34s ratio=1.55
T19 queue ready=2026-10-21T23:11:53Z landed=2026-10-21T23:16:35Z minutes=4.7 runs=3 waited=188s wait=3.1 prove=1.6 rework=0.0 width=4
  sitrep.test.sh green promised=79s actual=93s ratio=1.18
  sitrep-card.test.sh green promised=9s actual=10s ratio=1.11
  shell-lint.test.sh green promised=26s actual=32s ratio=1.23
T21 queue ready=2026-10-22T00:02:47Z landed=2026-10-22T00:08:41Z minutes=5.9 runs=5 waited=20s wait=0.3 prove=5.6 rework=0.0 width=4
  sitrep-card.test.sh green promised=9s actual=15s ratio=1.67
  asks.test.sh green promised=16s actual=27s ratio=1.69
  release-approval.test.sh green promised=262s actual=332s ratio=1.27
  close-out-4.test.sh green promised=243s actual=308s ratio=1.27
  shell-lint.test.sh green promised=32s actual=38s ratio=1.19
T20 queue ready=2026-10-22T00:06:46Z landed=2026-10-22T00:17:43Z minutes=10.9 runs=4 waited=137s wait=2.3 prove=8.7 rework=0.0 width=4
  rehearsal.test.sh green promised=538s actual=520s ratio=0.97
  sitrep.test.sh green promised=92s actual=102s ratio=1.11
  sitrep-card.test.sh green promised=12s actual=13s ratio=1.08
  shell-lint.test.sh green promised=36s actual=35s ratio=0.97
T22 queue ready=2026-10-22T00:44:24Z landed=2026-10-22T00:46:23Z minutes=2.0 runs=3 waited=21s wait=0.3 prove=1.6 rework=0.0 width=4
  handoff-file.test.sh green promised=40s actual=54s ratio=1.35
  sitrep.test.sh green promised=59s actual=97s ratio=1.64
  shell-lint.test.sh green promised=21s actual=33s ratio=1.57
T23 queue ready=2026-10-22T01:55:47Z landed=2026-10-22T02:04:59Z minutes=9.2 runs=3 waited=20s wait=0.3 prove=8.9 rework=0.0 width=4
  sitrep.test.sh green promised=69s actual=110s ratio=1.59
  rehearsal.test.sh green promised=332s actual=530s ratio=1.60
  handoff-file.test.sh green promised=34s actual=56s ratio=1.65
T24 queue ready=2026-10-22T03:24:14Z landed=2026-10-22T03:33:26Z minutes=9.2 runs=4 waited=20s wait=0.3 prove=8.9 rework=0.0 width=4
  sitrep-card.test.sh green promised=21s actual=27s ratio=1.29
  card.test.sh green promised=11s actual=15s ratio=1.36
  rehearsal.test.sh green promised=505s actual=530s ratio=1.05
  words.test.sh green promised=8s actual=12s ratio=1.50
T10 queue ready=2026-10-22T04:18:33Z landed=2026-10-22T04:19:59Z minutes=1.4 runs=2 waited=16s wait=0.3 prove=1.2 rework=0.0 width=3
  render.test.sh green promised=13s actual=17s ratio=1.31
  doctor-version.test.sh green promised=73s actual=68s ratio=0.93
T25 queue ready=2026-10-22T04:39:43Z landed=2026-10-22T04:49:17Z minutes=9.6 runs=4 waited=16s wait=0.3 prove=9.3 rework=0.0 width=4
  sitrep.test.sh green promised=118s actual=120s ratio=1.02
  sitrep-card.test.sh green promised=23s actual=30s ratio=1.30
  rehearsal.test.sh green promised=532s actual=555s ratio=1.04
  asks.test.sh green promised=20s actual=25s ratio=1.25
```

## 1.24.0 — 2026-10-21

This is the run closes itself release. After the last build row lands, a run reaches its release approval card
without a person: no ready row is held on the user, every gate before the card holds machine facts only, and the card
is the one place the user rules on evidence and approves the release and the merge (D1, D8, ADR-066). A fix landed
after the release is read like any other code, and the line renders the release numbers again at that landing (D2,
D11). The door refuses a change to the check that judges it, and a test tree larger than the code (D4, D6, ADR-067).
The 1,034 sections of the test tree were read against a written rubric and 194 culled, the two suites that were
deleted in error came back, and a test now earns its place only by a stated criterion (D3, D5, D12, ADR-068). The
decline verb is deleted (D9). The sitrep says when the run closes as a forecast or a floor, prints one line per task,
always has a best guess, and grades the requirements' own themes as its goals (D13 to D18). A quitting-reader lint
guards the check, a dead Patrol clock is one line, and the handoff ends on one line. This is a minor release by the
policy above: the door fixture suites, the cap on tests and the census are new capability, and the decline verb is
removed. `canonical_sdlc_version` stays 14.

**Migration.** Rows that changed what a script of yours may meet:
- T1: `session-poker.sh decline` is gone, with its lapse and its standing line. A row is ready only once the run is at
  step 4, and a wait is a fact of the plan: a dependency, a read of an unruled decision (`task-set <id>
  reads+=approval:D<n>`), or an open `order`. The wall's gap refusal names those three forms. Old ledgers still read
  as history.
- T4: the `review-results` verb is `release-approval`. The old word still runs, prints the new name once, and reads
  pages written under either name.
- T13: `regression-run` refuses a second whole run past the first, and the `proof-add` refusal no longer offers one. A
  head past the whole run is proved by its landings' own green verdicts.
- T19, T43: from 1.24.0 on, a deferral the policy defers must carry a stated sentence. The release check refuses
  one with none, or with a dash, in one line naming the finding. A release before 1.24.0 is passed over as before.
- T20: the stop hook's dead-clock refusal is one line, `bionic: stop refused — Patrol dead (CronList; CronCreate if
  absent; arm)`. The explanation is `session-poker.sh patrol --explain`.
- T26: the release check prints `test-ratio: <tests>/<code>`, shell lines under tests/ against shell lines elsewhere
  at the head, and refuses a head where tests exceed code. A head with no shell outside tests/ is a refusal, never a
  pass. The release approval card and the sitrep print the same line.
- T10: a landing past the release renders its numbers again. The line adds a commit, `line: release numbers <row>`,
  that replaces the entry's `### The landing numbers` part, and the `published` event gains `numbers=<sha>`.
- T15, T48: the door's refusal of a landing whose range changes the release check names its judge:
  `judged-by=target script=<path>@<base12> changed-here=<path>`. For a release check named relative to the project,
  as bionic's own is, a change to the check's own files is refused whatever the check answers. It lands by hand, through `row-landed <row> <merge> <at> --by-hand`, and that line
  records `judged-by=candidate`.
- T36: a wave or epic requirements document groups its REQs under theme sections, three to six of them. The
  governing-skill hook refuses a REQ under no theme, and the sitrep and the card grade one goal row per theme.
- T39: `handoff` prints the resume line alone. The `handoff — written to <path>` line is gone.
- T5: `tests/shell-lint.test.sh` holds two agreement checks. An ADR's `status:` line must open with the word its
  `## Status` section opens with, and a suite's header list of sections must equal the sections of its body.
- T18: a writer piped into `grep -q`, `grep -m` or an early-exit `awk` in a file under `set -o pipefail` is refused by
  the lint over hooks/, payload/scripts/ and the two files of the release check. Each allowed site is a line of
  `tests/lib/quitting-readers.allow` with its reason.

### The run closes itself (D1, D2, D8, D9, D11, ADR-066, ADR-067)

- T1 (`T1-decline.md`): the decline verb, its ledger reader and lapse, the tick's standing line and the stop wall's
  `fill-declined:` scan are deleted. A ready row is dispatched or made not ready.
- T6 (`T6-ruled.md`) and T7 (`T7-card-ruled.md`): one predicate, `matrix_row_ruled`, read by the commit wall, the
  judge and the card. Every row has a verdict by Step 6, and a ruling is demanded only at the merge advance. The card
  lists no row the user already confirmed, and `confirm-row <AC> '<reply>'` writes the attributed confirmation.
- T37 (`T37-notify.md`) and T38 (`T38-pending-confirm.md`): the gate-move fixtures follow the ruling demand to step 8,
  and a `user-confirmed: pending` stub holds nothing before the merge advance.
- T8 (`T8-pages.md`): the sitrep and the resume recap read open decisions and landed readings through one reader, a
  decision is owed once, and the title reads `step 4 of 9 · work at step 5 (…)` when the work is ahead of the
  counter.
- T9 (`T9-post-release.md`) and T10 (`T10-rerender.md`): a review row that reads only rows after the release is
  admitted, the card waits for it, and the line renders the release numbers again at a landing past the release.
- T11 (`T11-window.md`): the hand-holds count is measured from the last build landing to the card.
- T42 (`T42-holder.md`): the gate's live-holder rule holds under the runner's `IFS`.

### Rules tested where they run (D4, D7, D10, ADR-067)

- T14 (`T14-door.md`): `tests/lib/door.sh` builds one fixture of the door's whole closure, and
  `tests/door-landing.test.sh` lands rows through it by hand and by the line.
- T15 (`T15-judged.md`) and T48 (`T48-judge-always.md`): the refusal names the copy that judged. T48 closes the
  critic's one S1: a rewrite of the check that the target's copy passes was admitted, and is now refused with the hand
  route.
- T16 (`T16-door-card.md`): `tests/door-card.test.sh` carries a run to its end state with the verbs alone and renders
  the card.
- T17 (`T17-cover.md`): `tests/door-cover.test.sh` reads the judge's cover over the real 1.21.0, 1.22.0 and 1.23.0
  merges, which keep their rewritten hashes (D7).
- T18 (`T18-lint.md`) and T3 (`T3-bind.md`): the quitting-reader lint and its allow file, `observe.sh` reading its
  process listing to the end, and the bind path's session reader reading to the end, tested on a plan with 3,000
  session lines.

### The small test debts (D3)

- T2 (`T2-suites.md`): the privacy scan's suite and the doctor's come back from the carry tag, each header naming only
  the sections its body has.
- T12 (`T12-order.md`): the three order refusals are asserted by row id.
- T13 (`T13-whole-run.md`): the one-whole-run rule is a fact the suites hold.
- T19 (`T19-deferral.md`) and T43 (`T43-rule-floor.md`): a deferral without a sentence refuses the release, from
  1.24.0 on.
- T5 (`T5-agreement.md`): the two agreement checks, and ADR-062's two status words made one.

### Tests earn their place (D5, D6, D12, ADR-068)

- T21 (`T21-rubric.md`): `tests/RUBRIC.md` names five verdicts, each with its test and calibration examples.
- T22 (`T22-census.md`): `tests/CENSUS.md` gives every section of every suite one verdict, read by calibrated
  readers.
- T23 (`T23-cull-a.md`), T24 (`T24-cull-b.md`), T25 (`T25-cull-c.md`): 192 of the 194 culled sections deleted at
  whole-section boundaries. The other two are kept as lints.
- T26 (`T26-ratio.md`): the cap. At the build head the tests hold 89,269 shell lines against 96,187 elsewhere.

### The pages (D13 to D18)

- T33 (`T33-close.md`): the Bottom line prints the close once, as a floor or a likely clock with whose pace it is,
  never now. The pace is dispatched-to-landed time, and `sitrep --basis` prints the arithmetic.
- T34 (`T34-tasklist.md`): every Task list line is one line, the name clipped at a word with `…`.
- T35 (`T35-guess.md`): the schedule always has a best guess, graded against the forecast end.
- T36 (`T36-goals.md`) and T40 (`T40-one-reader.md`): the goals are the requirements' themes, read by one reader.
- T4 (`T4-rename.md`): the card is the release approval card in code and in words.
- T20 (`T20-patrol.md`): the dead Patrol clock is one line and one sentence to the user.
- T39 (`T39-handoff-line.md`) and T46 (`T46-close-out-pointer.md`): the handoff ends on its resume line, and
  close-out reads the handoff pointer.
- T41 (`T41-revive.md`) and T47 (`T47-floor-sweep.md`): the revive suite follows the one-line reason, and the close
  sentence says "earliest instant" so the floor sweep finds nothing.

### The release (D8)

- T30 (`T30-release.md`): this entry, plugin.json 1.24.0, the help and version pages rendered by
  `agents-src/render.sh`, `rendered.sha256` refreshed, ADR-066, ADR-067 and ADR-068 accepted and promoted to
  docs/adrs/, and release-check.test.sh §REL-1.24.0 pinning the entry's rows and its Known limits.

### How this run landed (ADR-067)

Thirty-eight rows landed through the line and five by hand. T26 and T43 changed the release check itself, so the line
refused them by design (D4) and the orchestrator landed them by hand on the candidate's own green suites. T27, T44 and
T45 wrote only their records.

### The reviews

- The walk (`walk.md`, T44): the pages and the verbs used as a user would, at the build head.
- The regression (`T27-regression.md`, T27): one whole run at 00943de4, 117 suites green and 1 red. The red,
  regression-rename, was turned green by T47.
- The matrix (`T45-matrix-fill.md`, T45): filled from the landed records.
- The critic (`critic-adversarial.md`, `critic-structure.md`, T29): one S1, fixed by T48, and three S3 findings
  deferred, below. The structure reading flagged two duplicated readers and the census counts.
- The auditor (`auditor-evidence.md`, T28): 68 rows confirmed, two refuted and three unverifiable. Each of those five
  reaches the release approval card as a decision.

### The landing numbers

`landing-report --rows` at 4822ef014852afadaa2501ff43e0d88ba77cd487 on 2026-10-21T16:42:58Z:

```
landings: queue=40 hand=6 git=0 · ready-to-landed median=4.0m p75=6.8m max=24.2m · runs: green=184 red=8 none=1 discarded=6 red-then-green=0 run=427 reused=0 absent=0 · waited median=18s · killed=11
T6 queue ready=2026-10-21T01:09:41Z landed=2026-10-21T01:11:12Z minutes=1.5 runs=3 waited=19s wait=0.3 prove=0.9 rework=0.2 width=2
  bash-walls.test.sh green promised=21s actual=22s ratio=1.05
  canonical-sdlc-evidence-gate-2.test.sh green promised=51s actual=55s ratio=1.08
  units.test.sh green promised=9s actual=13s ratio=1.44
T21 queue ready=2026-10-21T01:21:13Z landed=2026-10-21T01:21:26Z minutes=0.2 runs=0 waited=13s wait=0.2 prove=0.0 rework=0.0 width=-
T14 queue ready=2026-10-21T01:28:07Z landed=2026-10-21T01:30:30Z minutes=2.4 runs=1 waited=13s wait=0.2 prove=2.2 rework=0.0 width=4
  door-landing.test.sh green promised=115s actual=130s ratio=1.13
T4 queue ready=2026-10-21T01:28:14Z landed=2026-10-21T01:41:27Z minutes=13.2 runs=6 waited=235s wait=3.9 prove=9.3 rework=0.0 width=4
  release-approval.test.sh green promised=189s actual=288s ratio=1.52
  close-out-1.test.sh green promised=179s actual=320s ratio=1.79
  close-out-2.test.sh green promised=144s actual=321s ratio=2.23
  close-out-3.test.sh green promised=134s actual=316s ratio=2.36
  close-out-4.test.sh green promised=224s actual=235s ratio=1.05
  sitrep.test.sh green promised=85s actual=75s ratio=0.88
T8 queue ready=2026-10-21T01:55:39Z landed=2026-10-21T02:00:06Z minutes=4.5 runs=2 waited=155s wait=2.6 prove=1.9 rework=0.0 width=1
  sitrep.test.sh green promised=92s actual=111s ratio=1.21
  session-poker-4.test.sh red promised=74s actual=105s ratio=1.42
T7 queue ready=2026-10-21T02:21:37Z landed=2026-10-21T02:26:47Z minutes=5.2 runs=2 waited=16s wait=0.3 prove=4.0 rework=0.9 width=4
  release-approval.test.sh green promised=211s actual=237s ratio=1.12
  bash-walls.test.sh green promised=17s actual=20s ratio=1.18
T9 queue ready=2026-10-21T02:34:56Z landed=2026-10-21T02:38:58Z minutes=4.0 runs=2 waited=13s wait=0.2 prove=3.8 rework=0.0 width=4
  units.test.sh green promised=5s actual=10s ratio=2.00
  release-approval.test.sh green promised=102s actual=228s ratio=2.24
T22 queue ready=2026-10-21T02:46:54Z landed=2026-10-21T02:47:18Z minutes=0.4 runs=1 waited=11s wait=0.2 prove=0.2 rework=0.0 width=4
  shell-lint.test.sh green promised=12s actual=12s ratio=1.00
T17 queue ready=2026-10-21T03:03:03Z landed=2026-10-21T03:03:29Z minutes=0.4 runs=2 waited=13s wait=0.2 prove=0.2 rework=0.0 width=3
  door-cover.test.sh green promised=2s actual=3s ratio=1.50
  units.test.sh green promised=11s actual=11s ratio=1.00
T15 queue ready=2026-10-21T03:12:24Z landed=2026-10-21T03:15:46Z minutes=3.4 runs=2 waited=15s wait=0.2 prove=3.1 rework=0.0 width=3
  door-landing.test.sh green promised=102s actual=186s ratio=1.82
  worktree.test.sh green promised=30s actual=43s ratio=1.43
T23 queue ready=2026-10-21T03:36:02Z landed=2026-10-21T03:50:30Z minutes=14.5 runs=28 waited=17s wait=0.3 prove=14.2 rework=0.0 width=3
  shell-lint.test.sh red promised=12s actual=16s ratio=1.33
  agent-context-guard.test.sh green promised=16s actual=8s ratio=0.50
  archive.test.sh green promised=3s actual=1s ratio=0.33
  background-suite-guard.test.sh green promised=49s actual=27s ratio=0.55
  bash-walls.test.sh green promised=12s actual=18s ratio=1.50
  binding.test.sh green promised=5s actual=4s ratio=0.80
  booked.test.sh green promised=16s actual=25s ratio=1.56
  canonical-sdlc-evidence-gate.test.sh green promised=18s actual=14s ratio=0.78
  close-out-1.test.sh green promised=297s actual=261s ratio=0.88
  close-out-4.test.sh green promised=236s actual=278s ratio=1.18
  cmd-class.test.sh green promised=14s actual=9s ratio=0.64
  commands.test.sh green promised=3s actual=1s ratio=0.33
  context-spend.test.sh green promised=8s actual=7s ratio=0.88
  context.test.sh green promised=4s actual=5s ratio=1.25
  cross-gate-agreement-1.test.sh green promised=307s actual=38s ratio=0.12
  cross-gate-agreement-2.test.sh green promised=15s actual=8s ratio=0.53
  decision-skill.test.sh green promised=1s actual=1s ratio=1.00
  detect-probes.test.sh green promised=18s actual=16s ratio=0.89
  detect.test.sh green promised=4s actual=2s ratio=0.50
  dispatch-preflight-2.test.sh green promised=178s actual=36s ratio=0.20
  dispatch-preflight-4b.test.sh green promised=267s actual=199s ratio=0.75
  dispatch-preflight.test.sh green promised=59s actual=42s ratio=0.71
  doctor-patrol.test.sh green promised=116s actual=49s ratio=0.42
  doctor-restart.test.sh green promised=233s actual=209s ratio=0.90
  doctor-version.test.sh green promised=118s actual=76s ratio=0.64
  doctor-walls.test.sh green promised=63s actual=41s ratio=0.65
  doctor.test.sh green promised=20s actual=6s ratio=0.30
  door-landing.test.sh green promised=175s actual=176s ratio=1.01
T11 queue ready=2026-10-21T03:42:21Z landed=2026-10-21T04:00:12Z minutes=17.9 runs=2 waited=500s wait=8.3 prove=9.0 rework=0.5 width=4
  landing-line-1.test.sh green promised=329s actual=292s ratio=0.89
  release-approval.test.sh green promised=260s actual=248s ratio=0.95
T24 queue ready=2026-10-21T04:03:07Z landed=2026-10-21T04:17:57Z minutes=14.8 runs=28 waited=35s wait=0.6 prove=8.2 rework=6.0 width=1
  engage.test.sh green promised=21s actual=22s ratio=1.05
  execution-recorder.test.sh green promised=127s actual=7s ratio=0.06
  fail-direction-table.test.sh green promised=25s actual=18s ratio=0.72
  farm-out-reminder.test.sh green promised=35s actual=27s ratio=0.77
  fold.test.sh green promised=2s actual=3s ratio=1.50
  framework.test.sh green promised=47s actual=8s ratio=0.17
  git-argv.test.sh green promised=22s actual=17s ratio=0.77
  grant.test.sh green promised=23s actual=15s ratio=0.65
  handoff-file.test.sh green promised=39s actual=47s ratio=1.21
  hook-adoption.test.sh green promised=10s actual=7s ratio=0.70
  hook-latency.test.sh green promised=19s actual=15s ratio=0.79
  hook-timeout.test.sh green promised=244s actual=265s ratio=1.09
  interpreter-pin.test.sh green promised=70s actual=6s ratio=0.09
  jit.test.sh green promised=2s actual=2s ratio=1.00
  landing-gate.test.sh green promised=36s actual=12s ratio=0.33
  landing-line-1.test.sh green promised=314s actual=323s ratio=1.03
  landing-line-2.test.sh green promised=175s actual=178s ratio=1.02
  live-agents.test.sh green promised=10s actual=5s ratio=0.50
  notify.test.sh red promised=73s actual=69s ratio=0.95
  patrol-duties-gate.test.sh green promised=428s actual=44s ratio=0.10
  patrol-revive.test.sh green promised=40s actual=18s ratio=0.45
  patrol-stale.test.sh green promised=3s actual=3s ratio=1.00
  permission-answer.test.sh green promised=60s actual=50s ratio=0.83
  permission-effects.test.sh green promised=11s actual=7s ratio=0.64
  placement.test.sh green promised=1s actual=3s ratio=3.00
  preflight-probe.test.sh green promised=19s actual=15s ratio=0.79
  principles-item.test.sh green promised=97s actual=76s ratio=0.78
  protect-main.test.sh green promised=38s actual=7s ratio=0.18
T25 queue ready=2026-10-21T04:40:21Z landed=2026-10-21T04:50:13Z minutes=9.9 runs=26 waited=28s wait=0.5 prove=9.4 rework=0.0 width=4
  shell-lint.test.sh green promised=16s actual=18s ratio=1.12
  rc-item-1.test.sh green promised=132s actual=138s ratio=1.05
  rc-item-2.test.sh green promised=272s actual=307s ratio=1.13
  regression-rename.test.sh green promised=14s actual=18s ratio=1.29
  release-check.test.sh green promised=37s actual=44s ratio=1.19
  render.test.sh green promised=21s actual=16s ratio=0.76
  root.test.sh green promised=6s actual=4s ratio=0.67
  roots.test.sh green promised=9s actual=11s ratio=1.22
  roster.test.sh green promised=3s actual=3s ratio=1.00
  run-predicate.test.sh green promised=8s actual=5s ratio=0.62
  runner-roster.test.sh green promised=52s actual=24s ratio=0.46
  runner-width.test.sh green promised=9s actual=12s ratio=1.33
  scale-profile.test.sh green promised=17s actual=15s ratio=0.88
  seam-resolution.test.sh green promised=2s actual=6s ratio=3.00
  session-poker-5.test.sh green promised=72s actual=81s ratio=1.12
  session-start.test.sh green promised=105s actual=21s ratio=0.20
  session-sweep.test.sh green promised=40s actual=24s ratio=0.60
  session.test.sh green promised=4s actual=1s ratio=0.25
  sitrep.test.sh green promised=109s actual=101s ratio=0.93
  spawn-worktree.test.sh green promised=114s actual=73s ratio=0.64
  stop-guard.test.sh green promised=81s actual=11s ratio=0.14
  stop.test.sh green promised=89s actual=31s ratio=0.35
  units.test.sh green promised=12s actual=14s ratio=1.17
  version-compare.test.sh green promised=2s actual=1s ratio=0.50
  width.test.sh green promised=2s actual=1s ratio=0.50
  worktree.test.sh green promised=44s actual=37s ratio=0.84
T36 queue ready=2026-10-21T04:44:14Z landed=2026-10-21T04:52:07Z minutes=7.9 runs=3 waited=375s wait=6.2 prove=1.6 rework=0.0 width=4
  canonical-sdlc-governing-skill.test.sh green promised=25s actual=32s ratio=1.28
  sitrep.test.sh green promised=83s actual=97s ratio=1.17
  shell-lint.test.sh green promised=12s actual=16s ratio=1.33
T33 queue ready=2026-10-21T04:46:33Z landed=2026-10-21T04:56:40Z minutes=10.1 runs=2 waited=349s wait=5.8 prove=1.7 rework=2.6 width=4
  sitrep.test.sh green promised=61s actual=102s ratio=1.67
  shell-lint.test.sh green promised=11s actual=16s ratio=1.45
T34 queue ready=2026-10-21T05:12:44Z landed=2026-10-21T05:21:02Z minutes=8.3 runs=5 waited=19s wait=0.3 prove=5.3 rework=2.7 width=4
  sitrep.test.sh red promised=63s actual=109s ratio=1.73
  shell-lint.test.sh green promised=12s actual=16s ratio=1.33
  sitrep.test.sh none promised=109s actual=103s ratio=0.94
  shell-lint.test.sh green promised=13s actual=15s ratio=1.15
  sitrep.test.sh green promised=105s actual=103s ratio=0.98
T2 queue ready=2026-10-21T05:18:25Z landed=2026-10-21T05:23:04Z minutes=4.7 runs=3 waited=174s wait=2.9 prove=1.8 rework=0.0 width=3
  name-scan.test.sh green promised=116s actual=104s ratio=0.90
  doctor-reads.test.sh green promised=64s actual=71s ratio=1.11
  shell-lint.test.sh green promised=13s actual=17s ratio=1.31
T1 queue ready=2026-10-21T05:37:38Z landed=2026-10-21T05:41:28Z minutes=3.8 runs=5 waited=20s wait=0.3 prove=2.7 rework=0.8 width=3
  stop.test.sh red promised=18s actual=33s ratio=1.83
  session-poker-5.test.sh red promised=69s actual=91s ratio=1.32
  patrol-duties-gate.test.sh green promised=26s actual=43s ratio=1.65
  render.test.sh green promised=16s actual=18s ratio=1.12
  shell-lint.test.sh green promised=17s actual=18s ratio=1.06
T10 queue ready=2026-10-21T05:54:58Z landed=2026-10-21T05:58:50Z minutes=3.9 runs=2 waited=17s wait=0.3 prove=3.6 rework=0.0 width=2
  door-landing.test.sh green promised=220s actual=214s ratio=0.97
  shell-lint.test.sh green promised=14s actual=17s ratio=1.21
T18 queue ready=2026-10-21T05:57:07Z landed=2026-10-21T05:59:33Z minutes=2.4 runs=1 waited=120s wait=2.0 prove=0.4 rework=0.0 width=3
  shell-lint.test.sh green promised=23s actual=26s ratio=1.13
T20 queue ready=2026-10-21T06:16:30Z landed=2026-10-21T06:19:38Z minutes=3.1 runs=4 waited=128s wait=2.1 prove=1.0 rework=0.0 width=3
  stop.test.sh red promised=32s actual=31s ratio=0.97
  patrol-stale.test.sh green promised=2s actual=2s ratio=1.00
  render.test.sh green promised=17s actual=17s ratio=1.00
  shell-lint.test.sh green promised=27s actual=27s ratio=1.00
T16 queue ready=2026-10-21T06:18:06Z landed=2026-10-21T06:24:31Z minutes=6.4 runs=3 waited=111s wait=1.9 prove=4.6 rework=0.0 width=3
  door-card.test.sh green promised=235s actual=245s ratio=1.04
  release-approval.test.sh green promised=260s actual=272s ratio=1.05
  shell-lint.test.sh green promised=27s actual=31s ratio=1.15
T35 queue ready=2026-10-21T06:27:43Z landed=2026-10-21T06:29:59Z minutes=2.3 runs=2 waited=17s wait=0.3 prove=2.0 rework=0.0 width=4
  sitrep.test.sh green promised=74s actual=118s ratio=1.59
  shell-lint.test.sh green promised=17s actual=28s ratio=1.65
T5 queue ready=2026-10-21T06:39:17Z landed=2026-10-21T06:40:17Z minutes=1.0 runs=2 waited=18s wait=0.3 prove=0.7 rework=0.0 width=2
  shell-lint.test.sh green promised=31s actual=33s ratio=1.06
  release-check.test.sh green promised=45s actual=42s ratio=0.93
T13 queue ready=2026-10-21T06:41:46Z landed=2026-10-21T06:46:29Z minutes=4.7 runs=6 waited=20s wait=0.3 prove=1.9 rework=2.5 width=2
  canonical-sdlc-evidence-gate-2.test.sh green promised=48s actual=54s ratio=1.12
  units.test.sh green promised=14s actual=16s ratio=1.14
  shell-lint.test.sh red promised=33s actual=35s ratio=1.06
  canonical-sdlc-evidence-gate-2.test.sh green promised=54s actual=58s ratio=1.07
  units.test.sh green promised=16s actual=15s ratio=0.94
  shell-lint.test.sh green promised=35s actual=34s ratio=0.97
T42 queue ready=2026-10-21T07:06:38Z landed=2026-10-21T07:08:25Z minutes=1.8 runs=3 waited=18s wait=0.3 prove=1.5 rework=0.0 width=3
  stop.test.sh green promised=30s actual=37s ratio=1.23
  session-poker-5.test.sh green promised=80s actual=88s ratio=1.10
  shell-lint.test.sh green promised=33s actual=34s ratio=1.03
T12 queue ready=2026-10-21T07:15:52Z landed=2026-10-21T07:17:09Z minutes=1.3 runs=3 waited=18s wait=0.3 prove=1.0 rework=0.0 width=2
  units.test.sh green promised=15s actual=15s ratio=1.00
  canonical-sdlc-evidence-gate-2.test.sh green promised=50s actual=58s ratio=1.16
  shell-lint.test.sh green promised=34s actual=35s ratio=1.03
T19 queue ready=2026-10-21T07:20:34Z landed=2026-10-21T07:21:36Z minutes=1.0 runs=2 waited=17s wait=0.3 prove=0.8 rework=0.0 width=3
  release-check.test.sh green promised=47s actual=44s ratio=0.94
  shell-lint.test.sh green promised=35s actual=32s ratio=0.91
T43 hand ready=- landed=2026-10-21T07:58:27Z minutes=- runs=2 waited=- wait=- prove=- rework=- width=-
  release-check.test.sh green promised=40s actual=50s ratio=1.25
  shell-lint.test.sh green promised=23s actual=30s ratio=1.30
T37 queue ready=2026-10-21T07:36:55Z landed=2026-10-21T08:01:05Z minutes=24.2 runs=6 waited=1247s wait=20.8 prove=3.4 rework=0.0 width=4
  notify.test.sh green promised=64s actual=68s ratio=1.06
  session-poker-4.test.sh green promised=86s actual=101s ratio=1.17
  shell-lint.test.sh green promised=36s actual=34s ratio=0.94
  notify.test.sh green promised=37s actual=70s ratio=1.89
  session-poker-4.test.sh green promised=54s actual=98s ratio=1.81
  shell-lint.test.sh green promised=18s actual=38s ratio=2.11
T38 queue ready=2026-10-21T07:40:37Z landed=2026-10-21T08:01:59Z minutes=21.4 runs=12 waited=1192s wait=19.9 prove=1.2 rework=0.3 width=3
  bash-walls.test.sh discarded promised=19s actual=- ratio=-
  canonical-sdlc-evidence-gate.test.sh discarded promised=13s actual=- ratio=-
  shell-lint.test.sh discarded promised=27s actual=- ratio=-
  bash-walls.test.sh green promised=18s actual=23s ratio=1.28
  canonical-sdlc-evidence-gate.test.sh green promised=13s actual=14s ratio=1.08
  shell-lint.test.sh green promised=25s actual=32s ratio=1.28
  bash-walls.test.sh discarded promised=13s actual=- ratio=-
  canonical-sdlc-evidence-gate.test.sh discarded promised=8s actual=- ratio=-
  shell-lint.test.sh discarded promised=18s actual=- ratio=-
  bash-walls.test.sh green promised=20s actual=23s ratio=1.15
  canonical-sdlc-evidence-gate.test.sh green promised=14s actual=14s ratio=1.00
  shell-lint.test.sh green promised=38s actual=33s ratio=0.87
T3 queue ready=2026-10-21T08:08:37Z landed=2026-10-21T08:09:27Z minutes=0.8 runs=2 waited=18s wait=0.3 prove=0.5 rework=0.0 width=2
  binding.test.sh green promised=3s actual=4s ratio=1.33
  shell-lint.test.sh green promised=31s actual=32s ratio=1.03
T26 hand ready=- landed=2026-10-21T08:12:57Z minutes=- runs=10 waited=- wait=- prove=- rework=- width=-
  release-check.test.sh green promised=47s actual=58s ratio=1.23
  door-landing.test.sh green promised=213s actual=277s ratio=1.30
  release-approval.test.sh green promised=278s actual=315s ratio=1.13
  sitrep.test.sh green promised=129s actual=157s ratio=1.22
  shell-lint.test.sh green promised=35s actual=36s ratio=1.03
  release-check.test.sh green promised=57s actual=68s ratio=1.19
  door-landing.test.sh green promised=277s actual=266s ratio=0.96
  release-approval.test.sh green promised=273s actual=312s ratio=1.14
  sitrep.test.sh green promised=145s actual=160s ratio=1.10
  shell-lint.test.sh green promised=34s actual=34s ratio=1.00
T41 queue ready=2026-10-21T08:13:17Z landed=2026-10-21T08:14:06Z minutes=0.8 runs=2 waited=16s wait=0.3 prove=0.6 rework=0.0 width=4
  patrol-revive.test.sh green promised=13s actual=17s ratio=1.31
  shell-lint.test.sh green promised=28s actual=31s ratio=1.11
T39 queue ready=2026-10-21T08:17:49Z landed=2026-10-21T08:18:51Z minutes=1.0 runs=2 waited=18s wait=0.3 prove=0.7 rework=0.0 width=3
  handoff-file.test.sh green promised=42s actual=44s ratio=1.05
  shell-lint.test.sh green promised=31s actual=33s ratio=1.06
T40 queue ready=2026-10-21T08:28:03Z landed=2026-10-21T08:33:18Z minutes=5.2 runs=2 waited=17s wait=0.3 prove=5.0 rework=0.0 width=3
  landing-line-1.test.sh green promised=254s actual=297s ratio=1.17
  sitrep.test.sh green promised=110s actual=139s ratio=1.26
T46 queue ready=2026-10-21T08:33:35Z landed=2026-10-21T08:37:56Z minutes=4.3 runs=2 waited=17s wait=0.3 prove=4.1 rework=0.0 width=4
  close-out-4.test.sh green promised=269s actual=244s ratio=0.91
  shell-lint.test.sh green promised=33s actual=31s ratio=0.94
T44 hand ready=- landed=2026-10-21T08:55:00Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T27 hand ready=- landed=2026-10-21T09:25:37Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T47 queue ready=2026-10-21T09:31:56Z landed=2026-10-21T09:34:17Z minutes=2.4 runs=3 waited=20s wait=0.3 prove=2.0 rework=0.0 width=4
  regression-rename.test.sh green promised=13s actual=15s ratio=1.15
  sitrep.test.sh green promised=117s actual=119s ratio=1.02
  shell-lint.test.sh green promised=19s actual=33s ratio=1.74
T45 hand ready=- landed=2026-10-21T09:50:14Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T48 queue ready=2026-10-21T10:15:28Z landed=2026-10-21T10:20:09Z minutes=4.7 runs=2 waited=18s wait=0.3 prove=4.4 rework=0.0 width=4
  door-landing.test.sh green promised=168s actual=263s ratio=1.57
  shell-lint.test.sh green promised=24s actual=31s ratio=1.29
T30 queue ready=2026-10-21T10:59:30Z landed=2026-10-21T11:00:59Z minutes=1.5 runs=1 waited=16s wait=0.3 prove=1.0 rework=0.2 width=4
  release-check.test.sh green promised=58s actual=58s ratio=1.00
T51 queue ready=2026-10-21T13:29:52Z landed=2026-10-21T13:35:01Z minutes=5.2 runs=2 waited=16s wait=0.3 prove=4.9 rework=0.0 width=4
  door-landing.test.sh green promised=165s actual=292s ratio=1.77
  shell-lint.test.sh green promised=23s actual=33s ratio=1.43
T53 hand ready=- landed=2026-10-21T16:16:58Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
```

### Known limits

- A fix row landed after the release is read only when it sits at step 7 or later in the plan, though the line
  re-renders the release numbers for a fix row at any step; a fix row born at step 4 has its numbers refreshed and its
  reader row refused. (`critic-adversarial.md#2`)
- The release approval card prints a pending or overdue requirements theme as ❔ where the situation report prints ➖ or
  ✖️ for the same goal. (`critic-adversarial.md#3`)
- The release approval card does not say when the release range changed the door's own check: neither the release
  check's check-changed line nor a landing's judged-by=candidate mark has a reader on the card.
  (`critic-adversarial.md#4`)
- A landing that changes a library the release check sources (payload/scripts/lib, hooks/poker) is refused only when
  the accepted head's copy of the check fails over it. A change that keeps that copy passing lands through the door
  and is recorded by the release check's check-changed line (`T48-judge-always.md`).
- A release check named by full path is only partly guarded. Named through a symlink or in another letter case, it
  has no closure, so a landing that rewrites it is judged only by whether the old copy passes. Run from a landing tree,
  it runs the main checkout's working copy, while the refusal says the accepted head's copy ran. Name the release
  check relative to the project, as bionic's own is, and neither applies. (`critic-adversarial-4.md#1`, `#2`)

## 1.23.0 — 2026-10-20

This is the small files, plain words release. The 15,715-line core script is now a dispatcher and seven parts, one
concern each (D11, ADR-063). A row proves its own change with its own suites, the whole regression runs once after the
build, and a head past it is proved by its landings' own green verdicts, never by a second whole run (D15, D16, D19).
The reads index that keyed proofs by what a suite read is deleted outright (D18), and the test suites were cut from
171,255 lines to 81,361, none over 1,000, with 1,341 sentence, count and document checks removed (D17). The sitrep and
the final card now answer in plain language what is done, what is next, what the user owes and when the run closes
(D6, D7, D8). A handoff is one self-contained document any session can write and any session can resume, with a run
bound or none (D9, D10). An order is the user's words, recorded by a verb and enforced where suites start (D3). A
comment never names a wave, task, criterion, decision or record path, and a lint refuses one on both landing doors
(D4, D14). This is a minor release by the policy above: the pages, the handoff document, the order verb, the lint,
the promote and release-note verbs are new capability; the index, the `standing-orders:` key and `card.sh final` are
removed. `canonical_sdlc_version` stays 14.

**Migration.** Rows that changed what a script of yours may meet:
- T29, T55: `standing-orders:` in `.bionic/config.yaml` is no longer read, and the bash walls no longer enforce it.
  The user says the order in the conversation and the orchestrator records it with `order '<words>'` and lifts it
  with `order lift`. While it stands, tests/run.sh and the landing line refuse with the user's words and run nothing.
- T23, T24: `card.sh final` is deleted. The final card is the review results page, `session-poker.sh review-results`
  (`--preview` renders it and records nothing). `reply` takes `all default`, `all recommended`, or a sequence of
  numbered choices, and a bad item refuses the whole reply. The page offers no regression waiver.
- T45: the reads index is deleted. A suite's `reads` lines are no longer read, a verdict is keyed by the commit it ran
  at, and `ready` reuses and skips nothing. The suites reads-hash, suite-reads, name-scan and doctor-reads are deleted.
- T16, T18: the order is build, regression, review, release, approval, merge. In a plan with a reads column,
  `task-add` refuses a regression row placed after a review or release row. An `approved:` line carries
  `head=<40-hex>`, and `current 8` is admitted only at the head the user approved for release.
- T14, T57: `spawn-worktree.sh land --by-hand` takes `--suites`, `--green-at` and `--log`, all three or none, and
  records the suites as green verdicts at that commit. It runs nothing, and it refuses a candidate the comment lint
  refuses, with a `LINT` line.
- T25, T47, T54: a handoff is written to `.bionic/docs/record/handoffs/<date>-<slug>.md`, with or without a bound
  run. close-out writes the new document and keeps every line of an old-shape handoff file.
- T28: `docs-tracked:` names where durable records go, `docs/` when absent, and `session-poker.sh promote
  <adr|design|requirement> <source>` copies one there. A plan, a log or a handoff is refused.
- T19: `session-poker.sh release-note` prints an entry's landing numbers, and the release check holds an entry that
  names its head to the landing report at that head.
- T14: a landing has no width of its own. The line asks the gate before each suite.
- T17: a Lands-on command is held to the 600-second suite bar, as a suite is.
- T22: `decisions put D<n> '<what is decided>'` writes the put to the design ledger with its wait line.
- T31: `step-field 5 auditor=<name>` is accepted at Step 5 alone, and `Deliverable-waiver: none` is read as no waiver.

### The core script is eight files (D11, ADR-063)

- T1 (`T1-split.md`): hooks/session-poker.sh keeps the loader, the parse case, the shared helpers and the plan
  transaction, and loads seven parts under hooks/poker/: judge, line, proof, roster, tick, sitrep and plan. No two
  parts call each other both ways, and the two real dependencies are declared loads.
- T2 (`T2-folds.md`): 25 readers of the landing record now go through `line_kv`, and four readers of the integration
  branch through `plan_integration_branch`.
- T3 (`T3-edges.md`): the two scan edges were cut with byte-identical output. They dropped no pair, and the index
  they served was deleted afterwards (D18).

### One whole run, and a landing proves its own change (D13, D15, D16, D17, D18, D19, ADR-065)

ADR-065 records the rule and is Proposed. It supersedes ADR-061 and amends ADR-063: the parts are kept, the
declarations and the reach by file are not. D5's suite count and D12's reach by file went with the index (D18).
- T45 (`T45-index-deleted.md`): the index, the owed-set walk, the reads-keyed reuse and skip, and every `reads`
  declaration are deleted, 4,709 lines. The judge holds a head covered when it is the head of the last green whole
  run.
- T16 (`T16-order.md`): the step order and its validator. The judge holds a head past the last green whole run
  covered when each later commit is excused or is a landing whose row's suites are green at it, and each red that
  run left has a later green. D19 made that the criterion.
- T51 (`T51-fix-proof-add.md`) and T52 (`T52-fix-hand-suites.md`): `proof-add regression` and the hand door agree
  with the judge on that rule.
- T18 (`T18-release-order.md`): the approved head, read by one reader, `proof_approved_head`.
- T14 (`T14-no-width.md`): no width constant, and a hand landing records the writer's verdicts and runs nothing.
- T17 (`T17-command-bar.md`): a Lands-on command is keyed by its gate key and held to the bar.
- T43 (`T43-cull-1.md`): every suite capped at 1,000 lines at whole-section boundaries, 89,894 lines deleted.
- T44 (`T44-cull-3.md`): 1,341 checks that quoted a sentence, counted lines or read a document deleted across 95
  suites.
- T32 (`T32-measure-1.md`): the promised total leaves out a suite the row removed.
- T33 (`T33-measure-2.md`): a finding's disposition says when the regression fixed it.

### The sitrep page and the review results page (D6, D7, D8)

- T21 (`T21-sitrep.md`): the sitrep is the accepted page. The Bottom line comes first, with what you owe, what is
  next, what is done and when it closes. Then the task list, the Score with one line per indicator, and Blocked on
  you. Every line is folded at 92 columns.
- T20 (`T20-goals.md`): the plan's `goals:` are read by one reader and printed on both pages, and the first miss is
  put as a decision.
- T22 (`T22-rounds.md`): decisions are counted in rounds, and a put prints what waiting on it costs.
- T23 (`T23-review-results.md`) and T24 (`T24-reply.md`): the review results page and the one reply that orders
  several acts in sequence. A finding reaches the user as a decision only as a missed criterion or when the
  orchestrator recommends against the policy (D7).
- T56 (`T56-fix-page-judge.md`): the review results page asks the judge for the regression verdict.
- T59 (`T59-fix-sitrep-page.md`): nine defects the user found reading the live page, among them the wait clause in
  words, the percent on the title line in place of the Completion section, and killed runs counted as waste.
- T62 (`T62-fix-owed-decision.md`): an open decision is owed by the user on the Bottom line, under Blocked on you and
  in the one-line form.

### The handoff document (D2, D9, D10)

- T25 (`T25-handoff.md`): `/bionic:handoff` writes one document, with or without a run, to an ignored folder. It has a
  four-line Summary, the Goal in the person's words, State as computed facts, Findings with their sources, Decisions,
  Ruled out, Open, Suggested skills, Next with the first command and Resume as its last line. Resume engages the
  session quietly.
- T47 (`T47-fix-close-out.md`) and T54 (`T54-fix-closeout-oldshape.md`): close-out writes the new document and carries
  every line of an old-shape file into it.

### Orders are the user's words (D3, ADR-064)

- T29 (`T29-orders.md`): the `order` verb, the one reader `gate_order`, and the runner's refusal. The config key, its
  wall and its suite are deleted.
- T55 (`T55-fix-line-order.md`): the landing line reads the order before it starts a suite.

### The comment rule and its lint (D4, D14, ADR-064)

- T26 (`T26-rule.md`): one block, rendered into every place a comment is written. A comment states the reason and the
  invariant, and cites a tracked path under `docs/` when it needs a document.
- T27 (`T27-lint.md`): the landing line refuses a candidate whose added comment lines name a run's history. It judges
  the lines a landing adds, never the tree it inherits.
- T57 (`T57-fix-hand-lint.md`): the hand door runs the same lint, and the six comment lines the wave landed by hand
  are rewritten.
- T53 (`T53-fix-cap-lint.md`): the lint and the hand landing's candidate each get one behaviour check.

### Durable records have a tracked home (D1)

- T28 (`T28-promote.md`): `docs-tracked:` and the promote verb. ADR-056 is amended as ADR-062 requires.
- T38 (`T38-release.md`): ADR-056, ADR-062, ADR-063 and ADR-064 are promoted to docs/adrs/. ADR-063 and ADR-064
  are accepted at this release, ADR-063 amended by ADR-065. ADR-061 is superseded by ADR-065, which stays Proposed.

### Wave 39's leftovers (D3)

- T30 (`T30-leftovers.md`): the five wrong sentences of the 1.22.0 entry are corrected, the prelude binds its marker,
  and the closed form owes no pull request for a branch that was merged and deleted.
- T31 (`T31-verb-gaps.md`): the five verb gaps met at wave 39's close.

### The release (D16)

- T38 (`T38-release.md`): this entry, plugin.json 1.23.0, the help and version pages rendered by
  `agents-src/render.sh`, `rendered.sha256` refreshed, and release-check.test.sh §REL-1.23.0 pinning the version, the
  head this entry's numbers name and the promoted records.

### How this run landed (D15)

On the user's word, "we do not need to do excessive proving of every suite. That is the entire point of this wave.
Land these by hand", a writer ran only the suites that pin its own change, RED then GREEN, and the orchestrator landed
the tree by hand on the report. The landing report below counts forty-one rows landed by hand and three through
the line. The whole regression after the build is the proof for everything else (D16).

### The reviews

- The walk (`walk.md`, T34): the pages and a landing used as a user would, from the main checkout and a spawned tree.
- The regression (`T39-regression.md`, T39): one whole run at f7205ad6, 2:20 to 2:39 AM PDT, 101 of 113 suites green
  and 12 red. Each red was turned green by a fix row with its own suites, T46 to T52.
- The matrix (`T35-matrix-fill.md`, T35): filled from the landed records at 48e47cc5.
- The auditor's first reading (`auditor-evidence.md`, T36): five rows refuted, fixed by T58
  (`T58-fix-evidence-misses.md`).
- The critic's first reading (`critic-adversarial.md`, `critic-structure.md`, T37): two S1 and two S2 findings, fixed
  by T54 to T57; four S3 findings deferred, below.
- The second readings, on the fix rows (`critic-adversarial-2.md`, `critic-structure-2.md`, T61, and
  `critic-adversarial-3.md`, `critic-structure-3.md`, T63): five S3 findings deferred, below, and S4 notes.
- The auditor's second reading on the whole (`auditor-evidence-2.md`, T60): 66 rows confirmed, 3 refuted and 3
  unverifiable. The user confirmed both reader tests (D21), waived AC-5.1 and AC-7.1 with their fixes carried (D20),
  and waived AC-16.3 and AC-17.3 on the amended criterion and this row's promotion (D22). Its open findings are under
  Known limits.

### The landing numbers

`landing-report --rows` at c8a022d5ba618bb5f82ee02f30b4500b4b18c9fd on 2026-10-20T18:39:49Z:

```
landings: queue=3 hand=41 git=0 · ready-to-landed median=5.0m p75=11.7m max=18.4m · runs: green=59 red=0 none=0 discarded=0 red-then-green=0 run=257 reused=0 absent=0 · waited median=15s · killed=2
T1 hand ready=- landed=2026-10-20T03:54:44Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T27 hand ready=- landed=2026-10-20T03:57:02Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T26 hand ready=- landed=2026-10-20T03:57:49Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T30 hand ready=- landed=2026-10-20T03:58:32Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T3 hand ready=- landed=2026-10-20T04:34:49Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T21 hand ready=- landed=2026-10-20T04:49:05Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T18 hand ready=- landed=2026-10-20T05:03:48Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T43 hand ready=- landed=2026-10-20T05:15:15Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T45 hand ready=- landed=2026-10-20T06:11:34Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T23 hand ready=- landed=2026-10-20T06:32:06Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T25 hand ready=- landed=2026-10-20T06:40:04Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T16 hand ready=- landed=2026-10-20T06:53:33Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T14 hand ready=- landed=2026-10-20T06:56:26Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T29 hand ready=- landed=2026-10-20T07:14:32Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T20 hand ready=- landed=2026-10-20T07:23:55Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T31 hand ready=- landed=2026-10-20T07:26:20Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T19 hand ready=- landed=2026-10-20T07:53:25Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T28 hand ready=- landed=2026-10-20T07:54:46Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T2 hand ready=- landed=2026-10-20T08:01:29Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T22 hand ready=- landed=2026-10-20T08:08:18Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T32 queue ready=2026-10-20T08:14:56Z landed=2026-10-20T08:19:59Z minutes=5.0 runs=1 waited=15s wait=0.2 prove=4.6 rework=0.2 width=3
  landing-line-1.test.sh green promised=282s actual=273s ratio=0.97
T33 queue ready=2026-10-20T08:30:03Z landed=2026-10-20T08:31:41Z minutes=1.6 runs=1 waited=11s wait=0.2 prove=1.4 rework=0.0 width=3
  session-poker-4.test.sh green promised=74s actual=87s ratio=1.18
T24 hand ready=- landed=2026-10-20T08:31:51Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T17 hand ready=- landed=2026-10-20T08:34:07Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T44 hand ready=- landed=2026-10-20T09:17:48Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T34 queue ready=2026-10-20T09:21:17Z landed=2026-10-20T09:39:42Z minutes=18.4 runs=1 waited=1101s wait=18.4 prove=0.1 rework=0.0 width=1
  time.test.sh green promised=3s actual=3s ratio=1.00
T49 hand ready=- landed=2026-10-20T10:05:50Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T50 hand ready=- landed=2026-10-20T10:14:04Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T47 hand ready=- landed=2026-10-20T10:27:19Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T46 hand ready=- landed=2026-10-20T10:27:40Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T51 hand ready=- landed=2026-10-20T10:32:28Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T52 hand ready=- landed=2026-10-20T10:41:36Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T48 hand ready=- landed=2026-10-20T10:49:43Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T53 hand ready=- landed=2026-10-20T11:55:09Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T54 hand ready=- landed=2026-10-20T12:28:10Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T56 hand ready=- landed=2026-10-20T12:41:27Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T55 hand ready=- landed=2026-10-20T12:43:45Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T57 hand ready=- landed=2026-10-20T12:52:25Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T59 hand ready=- landed=2026-10-20T13:36:39Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T58 hand ready=- landed=2026-10-20T13:41:02Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T62 hand ready=- landed=2026-10-20T16:43:23Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T38 hand ready=- landed=2026-10-20T18:04:06Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T65 hand ready=- landed=2026-10-20T18:19:27Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T66 hand ready=- landed=2026-10-20T18:39:15Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
```

The three line landings are T32 and T33, the two one-file rows, at 5.0 and 1.6 minutes, and T34 at 18.4 minutes, of
which 18.4 were spent waiting for the gate. Every other row landed by hand and carries no ready time.

### Standing reds

The whole run at f7205ad6 left 12 red suites, each turned green by a fix row's own suites. No second whole run was
made past it: under D19 a head past it is proved by its landings' own green verdicts.

### Known limits

- the hand door accepts any ancestor of the row head as the commit the suites were green at, but the judge reads a
  verdict only at the merge or the row head, so a landing it accepts can later be refused as unproved
  (`critic-adversarial.md#5`).
- the review results page counts dropped rows as tasks not landed (36 of 53 now), where the sitrep leaves them out, so
  the two pages disagree on how much is left (`critic-adversarial.md#6`).
- the tests goal reads reached on wall time alone, so both pages show it met by a red whole run at a head nobody
  approved (`critic-adversarial.md#7`).
- the count of tasks has two owners, the review results page counting dropped rows and the sitrep
  (hooks/poker/sitrep.sh:803) leaving them out, and the pages disagree (`critic-structure.md#2`).
- a reached goal closes its decision only on the ticking session's own ledger, so the comments decision opened by an
  earlier session stays open after the goal reads reached, and the resume recap still lists it while the sitrep says
  you owe nothing (`critic-adversarial-2.md#1`).
- the waste line adds the gate's killed requests to the landing verdicts, so a run the carrier stopped counts twice
  (once as its discarded verdict, once as its killed request) and the base mixes every suite run under the root with
  landing verdicts (`critic-adversarial-2.md#2`).
- the line reads the user's order once per pass, before the drain, so a pass already past that check still starts its
  remaining suites and the red judge's run at the head while the order stands (`critic-adversarial-2.md#3`).
- the open decision joins the owed set on the page alone, so the resume recap of the same run still prints 'open: none
  — no decision is open' and 'owed now: nothing waits on you' while a decision is put and unruled
  (`critic-adversarial-3.md#1`).
- a decision a row waits on is owed twice, as the tick's approve:D<n> and the page's decide:D<n>, so You owe counts
  two for one reply (`critic-adversarial-3.md#2`).
- The plan validator has no check showing it refuses out-of-order rows; the rule holds, the check is written back next
  wave. AC-7.1 is waived at D20 (`auditor-evidence-2.md#2`).
- proof-add's refusal past the whole run still offers to run the whole at the head, the second whole run D16 and D19
  rule out (`auditor-evidence-2.md`, finding 1). AC-5.1 is waived and the fix carried to the next wave (D20).
- ADR-064 still says the comment lint runs at the landing line. The lint now runs at both landing doors, one function
  with one test, and the criterion was amended to say so after T57 (A-orch-D19.1).
- The tests goal's 45 minutes was read as the whole run's wall time, 1,159 seconds, where the summed suite time is
  7,422 seconds (`auditor-evidence-2.md`, finding 10).
- The debt ledger still names hooks/session-poker.sh lines past its new end (`critic-adversarial.md`, finding 8), and
  the structure readings added fourteen debt lines, among them two owners of the task count, of the run's owed set and
  of the approved-head rule.
- `_line_promise_total` still leaves a Lands-on command out of the printed promised total (A-T17.4).
- The cull left five doctored copies in release-check.test.sh that are built and never read
  (`critic-adversarial.md`, finding 12).

## 1.22.0 — 2026-10-19

This is the landing proof release: a verdict is a fact about what its suite read, keyed by the hash of those files, so
a landing reuses a green it already holds, skips a suite whose reads the diff does not meet, and the regression's judge
owes only the suites whose key moved (D5, ADR-061). A suite narrows what it reads by one declared line beside its
anchors (D6), no suite promises more than ten minutes on the gate (D1), the promise is scaled by load (D11), and the
15-minute landing bar is on the sitrep and the scorecard (D12, D25). A fix row born of a review finding is covered for
every review question once it lands (D7, ADR-062). This release reverses 1.21.0's fold (T17) of the Step-0 card into the
requirements card, on the user's word at D3: "I didn't want to eliminate step 0 configuration card. That's different
than requirements. It doesn't make sense to combine them." A clean run again has five human stops: the configuration
card, the requirements card, the design card, the plan card and the final card (D3, D4, D23). The typed and config
spellings of `floor` that 1.21.0 kept as aliases are removed, as 1.21.0 promised, and the spellings a delivered plan
already holds still read (D2). Thirty-eight build rows landed: eight through the line and thirty by hand, one before the
run's operating rules and twenty-nine under them (D26, D27). The one-file median that was this release's headline
number was measured after this entry was first written: the two one-file fix rows, T47 and T48, landed through the
line and took 58.4 minutes median against the 15-minute bar, a miss carried to the next charter; the numbers are
below. This is a minor
release by the policy above: the proof fact, the narrowing, the skip, the suite bar, the promise with load, the
`Re-executes:` landing and the restored Step-0 card are new capability, and the aliases go as 1.21.0 said they would.
`canonical_sdlc_version` stays 14.

**Migration.** Rename one key: `rigor-floor:` in `.bionic/config.yaml` or an epic plan's frontmatter is now refused,
naming `rigor-minimum:`, as this repository's own config was renamed (T18). Rows that changed what a script of yours
may meet:
- T18: the aliases 1.21.0 kept are removed. `floor-run`, `proof-add floor`, `--born floor:`, `proof:floor` typed in a
  reads argument, the `floor:` config key, a `floor-run-<sha>.log` whole-run log and `rigor-floor:` are each refused,
  nothing written, naming `regression-run`, `proof-add regression`, `--born regression:`, `proof:regression`,
  `regression-command:`, `regression-run-<sha>.log` and `rigor-minimum:`. `kind=floor`, `born: floor`, `of=floor` and
  `proof:floor` in a plan's reads cell still read, silently.
- T26: Step 0 puts its own card again. `card.sh step0 <plan>` renders the 1.20.0 shape and ends on the configuration
  question, and `card.sh step1` prints no Configuration section.
- T39: `ready` refuses a Lands-on suite whose gate promise is over 600 seconds with `too-long <suite> <s>s — split it`,
  exit 1, nothing run.
- T6, T35 to T38: close-out.test.sh is close-out-1 to close-out-4; landing-line, cross-gate-agreement and rc-item are
  `-1` and `-2`, and dispatch-preflight-4 is `-4a` and `-4b`, each part over a `<suite>.prelude.sh`. The old names are
  gone.
- T3, T43: a suite may declare `reads <file> fn <name>`, `reads <file> section <label>` or `reads <file> verb <name>`;
  a name the finder cannot locate at the tree is refused at index time, naming the line.
- T8: every verdict carries `promised=` and `actual=`, and `ready` prints `promised <t>s of <w>s`. T2: the landings line
  carries `reused=<n> absent=<n>` after `run=`, a zero included.
- T9: the schedule mark reads the plan's `forecast: <n>h` key; with none it prints ❔ beside the 15-minute bar.
- T10, T13: `row-landed --by-hand` writes `ev=published kind=hand`, which `landing-report` counts, and runs the release
  check over the accepted range; a hit is refused unless a passing `kind=check` proof stands at or past the commit.
- T20, T21: Lands-on admits a backticked command named under `Re-executes:`, judged by its exit code, and the budget
  wall admits a wrapper whose inner run is declared there.
- T25: the judge's refusal, the tick's wait reason and `regression-run`'s refusal each end on
  `waive regression '<reply>'`, and the final card offers the waiver only when the owed set is not empty.

### A proof is keyed by what it read (D5, D8, D9, D10, ADR-061)

ADR-061 records the rule: a proof is keyed by its inputs, never by a commit. It is Proposed until close-out.

- T1 (`T1-proof-fact.md`): `reads_hash <suite> <commit>` hashes the sorted path-and-blob lines of the suite's read set,
  closed over the scripts it runs and the libraries they load, with the suite file and its prelude; a suite the index
  cannot derive keys as `tree:<hash>`.
- T40 (`T40-one-key.md`): the narrowing moved from line.sh into `reads_hashes`, the one derivation the landing, the owed
  set and the regression facts read, and `reads_index_closed` was built for the judge.
- T2 (`T2-reuse.md`): the drain reuses a matching verdict and starts no runner; a carrier sent back to wait rebuilds
  and runs each suite once.
- T4 (`T4-skip.md`): `ready` skips a suite whose key equals the accepted head's with a green there, printing
  `skip <suite> reads=<h> (head)` and `suites <n> of <m>`.
- T24 (`T24-owed.md`): `proof_owed_suites <head>` is the suites whose key changed since the last whole run with no
  green at the new key, and the judge owes that set in place of a changed code file.
- T25 (`T25-owed-words.md`): the owed set is on every surface: the judge's refusal, the tick's wait reason and
  `regression-run`'s refusal end on `waive regression '<reply>'`, the final card shows the waiver only with a non-empty
  owed set, and a `waived: question=regression` line closes it through `current 8`.
- T45 (`T45-pc-owed.md`): dispatch-preflight's §PC pins the owed-set rule after an outside merge (a standing red that
  T24's hand landing left).
- T46 (`T46-owed-closed.md`): the judge joins a changed path to suites through the closed index, so every suite whose
  key moved is owed (critic-adversarial #1, S2, fixed in the wave).
- T19 (`T19-fixed-by-regression.md`): a finding counts fixed by a row with no verdict events when a green regression
  stands at a descendant of its landing; a suite the row removed is `result=absent` and not owed.

### A suite narrows its reads by one declared line (D6)

- T3 (`T3-narrowing.md`): `reads <file> fn <name>` and `reads <file> section <label>`, read by the anchor awk.
- T43 (`T43-verb-kind.md`): `reads <file> verb <name>`, every case arm whose label is the verb.
- T41 (`T41-declarations-a.md`), T42 (`T42-declarations-b.md`) and T44 (`T44-declarations-by-verb.md`): the suites
  that read hooks/session-poker.sh declare the verbs and functions they drive. T5 was split into T41 and T42. The
  hook's whole-file readers went from 55 at the base to 34.

### No suite is longer than a landing window (D1, D13)

- T6 (`T6-bar-and-split.md`): `LINE_SUITE_BAR=600`, and close-out.test.sh split in four over a prelude.
- T7 (`T7-splits.md`) was split into T35 (`T35-landing-line-split.md`), T36 (`T36-cross-gate-split.md`), T37
  (`T37-dp4-split.md`) and T38 (`T38-rc-item-split.md`), each suite in two over a prelude.
- T39 (`T39-too-long.md`): the refusal went live once every suite was under the bar; timing.tsv names the eight parts.
  The largest promise at 4edbbc04 is 521 seconds, over 117 suites (`logs/T28-promises.log`).

### The promise and the bars on the page (D11, D12, D25)

- T8 (`T8-promise.md`): the gate's promise is the median scaled by load now over load then, clamped and bounded by the
  largest kept, and `ready` waits a suite that cannot fit.
- T9 (`T9-bars.md`): `LINE_LANDING_BAR=15`, and the schedule mark grades rows landed per hour since the Step-3 approval
  against the pace the plan needs to close on its forecast. D25 amends wave 38's D10 and D12: three indicators stay,
  and the schedule one changes its basis to something the run cannot set for itself.

### A review's fixes are inside the review (D7, ADR-062)

- T15 (`T15-cover.md`): a fix row born of a registered review finding is covered for every review question once it
  lands; a marker naming no registered reading still owes on every chain. This reverses wave 36's D16; ADR-062 is
  Proposed until close-out.

### The Step-0 card is its own stop again (D3, D4, D23)

- T26 (`T26-step0-card.md`): `card.sh step0` returns in the 1.20.0 shape, `card.sh step1` drops its Configuration
  section, and SKILL.md, steps/0.md and steps/1.md say five human stops. ADR-059 is amended in place. D4 shipped it in
  this release rather than in a 1.21.1. This run's own Step-0 card was put by hand in the 1.20.0 shape (A-orch-1).

### The floor aliases go (D2)

- T18 (`T18-aliases.md`): `lib/alias.sh` holds two tables, the plan-read rows read silently and the typed and config
  rows refused at their one seam each; this repository's `rigor-floor:` became `rigor-minimum:`.

### The hand landing is recorded, timed and scanned (D14)

- T10 (`T10-sitrep-shapes.md`): the Situation times every landed shape, lists the run in execution order with steps 0
  to 3, and `row-landed --by-hand` writes `ev=published kind=hand`.
- T13 (`T13-hand-scan.md`): `row-landed --by-hand` runs the release check over the accepted range, and a hit names its
  commit, path and the rewrite line.

### A landing may re-execute a command (D19, D20)

- T20 (`T20-reexec-landing.md`): a backticked `Re-executes:` command lands with verdict events, green on exit 0.
- T21 (`T21-wrapper.md`): the budget wall admits a wrapper whose inner run is declared, and refuses an undeclared one
  naming its target.

### The run's surfaces tell the truth (D15, D16, D21, D22)

- T11 (`T11-register.md`): the decisions register reads amended, ratified, final, a qualifier and the `ruled:` heading.
- T12 (`T12-model.md`): a dispatch that names no model journals the role file's `model-effort`.
- T22 (`T22-quiet.md`): the quiet check reads the landing carrier and the gate's open request before the mtimes, so a
  writer blocked in `ready` is active.
- T23 (`T23-brief.md`): the brief unions the reads index into `Suites:` and `Lands-on:` whatever the plan row's cell.

### Five readers folded (D18)

- T16 (`T16-folds-a.md`): one reader of the integration branch for close-out and the handoff verb, and one of the
  handoff pointer.
- T17 (`T17-folds-b.md`): one `iso_epoch`, one landing-key alphabet and one named-field reader of the landing record.
  Five debt lines are burned (`debt list`, AC-12.2).

### The launchers reset signals (D17)

- T14 (`T14-signals.md`): `regression-run`, tests/run.sh and `booked.sh --detach` reset HUP, INT and QUIT through perl
  before starting.

### The release (D24)

- T32 (`T32-release.md`): this entry, plugin.json 1.22.0, the help and version pages rendered by
  `agents-src/render.sh`, `rendered.sha256` refreshed, and release-check.test.sh §REL-1.22.0 pinning the alias removal,
  the reversal and this entry's parts.

### How this run landed (D26, D27)

D26 and D27 are not product decisions. They are this run's operating rules, and they changed how rows landed, not what
bionic does. D26 landed a row that changes how landings work by hand on its in-tree greens, the row after it through
the line being the proof. D27 extended that to any row whose line landing would exceed 30 minutes, the whole regression
at Step 6 covering the merged head once. Twenty-nine rows landed under them (T6 landed by hand before them, A-orch-7).
Four of those hand landings each left a red that a later landing found and fixed: T24 left dispatch-preflight §PC
(fixed by T45), T40 left framework §21 (fixed by T41), T22 left the shell-lint clock ledger (fixed by T25), and T20
left a reads-hash anchor (fixed by T17) (A-orch-28, A-orch-71). T26's writer was stopped and its record written by the
orchestrator (A-orch-36).

### The reviews

- The walk (`walk.md`, T27): eight scenes, no criterion named; its observations are below.
- The matrix (`T28-matrix-fill.md`, T28): 45 of 49 rows discharged; AC-13.2, AC-19.1 and AC-20.3 wait for this row
  and AC-11.3 for ADR-062 at close-out.
- The auditor (`auditor-evidence.md`, T29): REFUTED, with 37 confirmed, 5 refuted and 7 unverifiable, on three gaps of
  substance: the owed set proven only for direct readers (REQ-18, fixed by T46), the regression fix only for the
  `landed:` header (REQ-14) and the one-file median unmeasured then (REQ-5); T47 and T48 measured it afterwards, at
  58.4 minutes against the 15-minute bar, a miss carried to the next charter. Three refuted cells were given their
  replacement evidence (A-orch-77).
- The critic (`critic-adversarial.md`, `critic-structure.md`, T30): four adversarial findings, one S2 fixed by T46, two
  S3 deferred and one S4 note; one structure finding, the same defect, fixed by T46, and one debt line.
- The regression (T31): one whole run at 44666977, running as this entry was written; its result is under Standing
  reds.

### The landing numbers

`landing-report --rows` at 44666977 (`logs/T28-landing-report-rows.log` holds the same numbers at 4edbbc04, before
T46's hand landing):

```
landings: queue=6 hand=30 git=0 · ready-to-landed median=119.6m p75=176.4m max=278.1m · runs: green=557 red=3 none=1 discarded=10 red-then-green=0 run=346 reused=8 absent=0 · waited median=949s · killed=19
T3 queue ready=2026-10-18T16:57:44Z landed=2026-10-18T19:04:34Z minutes=126.8 runs=109 waited=391s wait=6.5 prove=120.3 rework=0.0 width=4
T1 queue ready=2026-10-18T17:51:46Z landed=2026-10-18T22:29:53Z minutes=278.1 runs=205 waited=4711s wait=78.5 prove=173.2 rework=26.4 width=4
T4 queue ready=2026-10-18T23:24:11Z landed=2026-10-19T01:16:37Z minutes=112.4 runs=40 waited=1492s wait=24.9 prove=87.6 rework=0.0 width=3
T8 queue ready=2026-10-19T00:30:43Z landed=2026-10-19T03:43:42Z minutes=193.0 runs=71 waited=5451s wait=90.8 prove=102.1 rework=0.0 width=4
T9 queue ready=2026-10-19T04:45:25Z landed=2026-10-19T06:21:32Z minutes=96.1 runs=70 waited=290s wait=4.8 prove=91.3 rework=0.0 width=3
T2 queue ready=2026-10-19T06:23:24Z landed=2026-10-19T07:58:31Z minutes=95.1 runs=62 waited=405s wait=6.8 prove=88.4 rework=0.0 width=2
```

| | wave 38 | wave 39 |
|---|---|---|
| ready-to-landed median | 303.9 m | 119.6 m |
| p75 | 449.9 m | 176.4 m |
| max | 1763.2 m (T8) | 278.1 m (T1) |
| min | 43.0 m (T36) | 95.1 m (T2) |

Wave 39's numbers are over the six multi-file build rows it landed through the line before the one-file fixes; its
thirty hand landings carry no ready time. `reused=8` is
T2's landing: eight suites skipped on T9's greens, `suites 62 of 70`, the first narrowed landing (A-orch-34,
A-orch-38). T9 before it ran 70 of 70 with nothing reused, because the night's hand landings had moved every key
(A-orch-33). The one-file median was measured afterwards: the two one-file fix rows, T47 and T48, landed through the line
at 58.2 and 58.5 minutes, a median of 58.4 against the 15-minute bar, so AC-5.3 is a miss by measurement, about four
times the bar, carried to the next charter (`T28-matrix-fill.md`).

The scorecard at the same head, `landing-report --scorecard`:

```
human stops (autonomous half): 0 · target 1
agent minutes after the final reply: unverified · target 0
widest landing ready→landed: T1 278.1 min · target < 15
human-wait minutes: unverified · no target (the user's)
✖️ schedule — 40 of 44 landed in 21h, pace needs 38 · median ready→landed 119.6m over the 15m bar
✖️ correctness — 3 red, all returned, 2 open S1/S2
✅ waste 2% discarded · 0% idle-width
```

### Standing reds

The whole regression (T31) ran at 44666977 on 2026-10-19 from 5:59 to 6:45 AM PDT: 115 of 117 suites green, two red,
both left by hand landings. `regression-rename.test.sh` (§AS-1, §AL-2: the retired token `floor` at
hooks/session-poker.sh:5199, written by T25 after T18 removed the alias) is fixed by T47, landed through the line at
39288958. `refuse.test.sh` (§INV: the file-scope refusal T20 added at hooks/dispatch-preflight.sh:3027 had no bullet in
tests/fixtures/refusal-inventory.md) is fixed by T48, landed through the line at 3d9b9b77. Each fix row ran its red
suite red, then green, and the line ran the suites that read the changed file (62 of 63 for T47, 5 of 5 for T48). No
red stands at the release head. A second whole run at 4dfc59df, approved by the user, was 117 of 117 green (11:46 AM to
12:30 PM PDT).

### Known limits

- a fix row marked by row-landed --by-hand alone is never fixed by a green regression: T10 writes ev=published kind=hand, and T19's arm reads only landed: headers (`critic-adversarial.md#2`). Land a review-born fix row with
  `spawn-worktree.sh land <tree> --by-hand`, which writes the header.
- AC-14.1's fixture plants only a landed: header, so a row marked by row-landed --by-hand, the shape 28 of 35 rows took,
  is never shown fixed by a green regression (`auditor-evidence.md`, finding 2; REQ-14).
- a Lands-on command (T20) is never held to the suite bar (T39): the merge-holds test reads the command as a file the
  candidate lacks and skips it (`critic-adversarial.md#3`). Behind the holds test, `_line_too_long` also keys a
  command's promise by the suite-name reader and reads 0; `_line_gate_key` is the right call (A-orch-69).
- ready's promised total (T8) still adds the promise of a suite the row removed, which the carrier records absent and
  never runs (T6) (`critic-adversarial.md#4`, A-orch-67). No suite starts short, because waits are per suite.
- AC-5.3's number, the one-file fix rows' median, was measured on T47 and T48, the two one-file fix rows that landed
  through the line: 58.4 minutes against the 15-minute bar, a miss carried to the next charter (`auditor-evidence-2.md`,
  finding 3; REQ-5). The six multi-file build rows before them took 95.1 to 278.1 minutes.
- AC-2.4 was observed live on T47: ready printed `suites 62 of 63` for a one-line session-poker.sh change, against the
  criterion's 55, a miss carried to the next charter (`auditor-evidence-2.md`, finding 4).
- AC-8.1 is confirmed, and the evidence is in the wave's record:
  `regression-run-44666977dd5b15448379f0b367d9388fdeb54e08.log`, T31's whole run, reads `head=44666977… dirty=0` on its
  first line and `dispatch-preflight-2.test.sh ✓ PASS` on line 34, and T12's commits are ancestors of that head
  (`auditor-evidence-2.md`, the AC-8.1 row).
- A hand landing behind a line entry rebuilds its candidate on every 0.2-second poll while the entry ahead has not
  published: behind T9 it minted 1,298 candidates in 16 minutes, each a git merge (A-orch-25). `_line_hand` should
  rebuild only when the base moved, as `_line_carry` does.
- A hand landing runs none of its row's Lands-on suites, so four of this run's left a red that a later landing found
  (A-orch-71). The whole regression is the only reading of the merged head.
- A one-line change to lib/proof.sh now owes 117 suites, and the judge's walk takes 52 seconds cold (A-orch-79).
  Fixtures that assert a short owed set may read red under the wider set.
- Six sites read a landing-record field outside line.sh's reader: `fv` in `landing_evidence` beside `line_kv`, and
  positional readers in proof.sh, session-poker.sh's `row-landed` and line.sh (`critic-structure.md`, debt
  `landing-record-reader`), with `_line_count_git` and the tick's landing ETA (A-orch-72).
- T25's concerns (A-orch-68): close-out-1 1ag and close-out-3 INSERT.8 assert on an unbound marker and prove nothing;
  dispatch-preflight's second-regression refusal and close-out's WOULD REFUSE print no waiver; the tick does not name
  the owed set.
- card.sh and walls.sh keep three more readers of the integration branch, and session-start keeps its own handoff
  pointer reader (A-orch-57). The sweeper keeps its own `iso_epoch` by design, and suites that copy the hook resolve the
  main checkout's libraries mid-wave (A-orch-72).
- A row the regression fixed still reads `landed green at <commit>` in its disposition (A-orch-66).
- payload/context/severity.md keeps the sentence D7 replaced, and ADR-056's decision text is unamended until ADR-062 is
  Accepted (A-orch-59).
- The floor allow-list shrank by one line only, to 27, because every pattern still admits lines the tree needs
  (A-orch-44). The heredoc readers at anchors.sh and assert.sh are carried (A-orch-22b).
- tests/dispatch-preflight.prelude.sh still says four shards, and about 100 comment lines name
  cross-gate-agreement.test.sh by its old name (A-orch-46, A-orch-47).
- The walk's observations (`walk.md`, A-orch-74): the sitrep printed no Landings block and a stale Bottom line with
  `approve:step1` still under Blockers; the Step-1 card prints empty Requirements and Not Doing headings;
  `landing-report --rows` shows reuse only as `reused=8` in its header, and T2's row omits its eight reused suites;
  the owed set at a docs-only commit prints `*` while no regression fact exists; the commit wall gave two contradictory
  `git -C` refusals on one command; the brief verb rewrites everything above `## Judgment`.

Of 1.21.0's twenty-one Known limits, seven are closed and fourteen are carried:
- ~~The gathered landing by hand skipped the release-name scan~~: closed by T13 (`T13-hand-scan.md`).
- ~~A whole run launched with HUP, INT and QUIT ignored paints the signal suites red~~: closed by T14
  (`T14-signals.md`).
- ~~A single suite near a writer's 30-minute Bash ceiling cannot land through `ready`~~: closed by T6 and T35 to T39;
  no suite promises over 600 seconds (`T39-too-long.md`).
- ~~Situation shows the landing time only for a bare `landed <sha> <ISO>` line~~: closed by T10
  (`T10-sitrep-shapes.md`).
- ~~A test-runner dispatch that names no model journals an empty `model=`~~: closed by T12 (`T12-model.md`). The
  auditor could not verify the cell's log (finding 6 above).
- ~~The decisions register reads `ruled`, `re-ruled` and `withdrawn` only~~: closed by T11 (`T11-register.md`).
- ~~`landing-report` reads `hand=0` though fourteen rows landed by hand~~: closed by T10; this run's report reads
  `hand=30`.
- Carried, narrowed: every landing missed the target again, now 15 minutes; the promise is scaled by load (T8), and the
  gap a `WAITING` exit leaves for a younger landing (A-orch-62 of 1.21.0) is not addressed.
- Carried, narrowed: of T37's three concerns, the handoff verb's own integration-branch reader is folded by T16; the
  `archive-on-close: false` plan and the third close-out run carry.
- Carried, narrowed: a regression proof behind the head offers the waiver only when the owed set is not empty (T25),
  where a review reading behind the head stays `CARD-EARLY`.
- Carried, narrowed: of the seven debt lines 1.21.0 added, T16 and T17 burned five (`iso-to-epoch`,
  `handoff-pointer-reader`, `landing-key-alphabet`, `landing-record-grammar`, `integration-branch-reader`), and
  `approval-names` and `closed-form-instant` stand (`logs/T28-debt-list.log`).
- Carried as they stood, not re-triaged: resume arms the Patrol whatever the scale; a standing order `refuse: suite` lets `ready` and
  `regression-run` through; the forecast divides by the admitted-run count; the closed form reads `co_pr_owed` after
  the close; a red-check `CARD-EARLY` names the check's first line; the walk's six observations of 1.21.0; the stop
  count reads `approved:` lines only; the release row lands after the readers; Blockers is not pinned for `finding:`
  and `gate:` items; the tolerance marks' colours are the emoji font's.

## 1.21.0 — 2026-10-18

This is the one-stop release: on a clean run the user is asked four things, the requirements card, the design card,
the plan card and one final card before the merge, and everything else reaches them as a default they can override
(D17, ADR-059). The final card is rendered by the tool from the record and refuses itself while a reader is open
(D19, D20), and a release commit is covered by its own check (D18). The situation report is one renderer behind
three surfaces, `/bionic:sitrep`, the handoff head and the tick (D8 to D14, D29 to D31). The handoff file is the store
and `/bionic:canonical-sdlc <handoff.md>` is the one door back in (D4, D23, D24). The gate is the one owner of
capacity, and every landing asks it for its width (D21, D22, ADR-060). Scale is a profile row (D25), close-out parks,
scores and asks nothing (D26), standing orders live in the config (REQ-7), and the test runner runs on Haiku at high
effort (REQ-8). This release reverses 1.14.0's promise that the regression's verbs and keys keep their spelling until bionic2: T8 renamed them to
`regression-run`, `proof-add regression`, `regression-command:` and `proof:regression`, and each old spelling,
`floor-run`, `proof-add floor`, `floor:` and `proof:floor`, is kept as an alias that works until 1.22.0 and prints one
`deprecated:` line when a person types it (D6, `T8-rename.md`). Twenty-nine build rows landed, eight of them fix rows:
three born of the red regression, two born of the review and three born of the run's own landings and rulings. The
regression ran once, at d3c4ed2e, and was red on 12 of 108 suites (`regression-run-d3c4ed2e4cd06db412f1acaa18a800111af36844.log`);
each of the twelve went green in a later landing, so the settled head is covered by rule (`T27-regression.md`,
`A-orch-74`). Every landing missed the 30-minute target, and the numbers are below. This is a minor release by the
policy above: the final card, the sitrep, the handoff file, the scale profile, standing orders and the gate's width are
new capability, and the renamed tokens keep their old spellings as aliases. `canonical_sdlc_version` stays 14.

**Migration.** No artifact needs migrating. Old plans, config keys and reads cells still read. Rows that changed what a
script of yours may meet:
- T8: `floor-run`, `proof-add floor`, `floor:` and `rigor-floor:` in `.bionic/config.yaml`, `proof:floor` in a reads
  cell, `kind=floor` and `born: floor` each still work and print `deprecated: <old> is <new>; the old spelling works
  until 1.22.0` once per process when typed or read from config. Rename `floor:` to `regression-command:` and
  `rigor-floor:` to `rigor-minimum:` in `.bionic/config.yaml` before 1.22.0.
- T13: there is no `/bionic:resume`; resume with `/bionic:canonical-sdlc <path to handoff.md>`, the last line the
  handoff file prints.
- T12: the plan's `## Handoff` section is one pointer line, `handoff: <path> written <local time>`; the handoff itself
  is `record/<wave>/handoff.md`.
- T17: no Step-0 card is put. Configuration is the first section of the requirements card.
- T16: a `scale: task` run arms no Patrol, takes single rigor unless flagged, three writers, no regression, any branch,
  and integrates by a pull request.
- T18: an item of `standing-orders:` in `.bionic/config.yaml` that ends `| refuse: <class>` refuses commands of that
  class on every thread.
- T20: a `- session:` line under `## SDLC State` counts as a witness only when a binding act wrote it; a hand-added
  line naming another session is refused, naming the missing binding act.
- T21: a `Kind: prototype` dispatch is admitted before plan approval when every Files path is under `record/` or the
  declared throwaway tree, and refused on any tracked path.
- T1: `current <N> --check` is new for N from 5 to 8; any other step or a misplaced `--check` is a usage error, exit 2.

### The final card is the one stop (D17, D19, D20, ADR-059)

ADR-059 records the four human stops.

- T1 (`T1-check.md`): `session-poker.sh current <N> --check` runs the advance's dry commit and judge, writes nothing
  and exits as the advance would.
- T3 (`T3-final-card.md`): `card.sh final <plan>` renders the decision shape from the owed ledger, the matrix and the
  findings disposition, every default shown and option 1 accepting them all, and refuses `CARD-EARLY — <reason>` on an
  open reader, an unregistered reading or a red check; `session-poker.sh reply '<text>'` replays one reply into
  approve, waive, waive-row, waive regression and finding-move with the user's words.
- T36 (`T36-waiver.md`): the card asks the regression in waive mode where it offers the waiver, so a red check on the
  regression renders the waiver option instead of `CARD-EARLY` (critic-adversarial #1, S2 on).
- T17 (`T17-config.md`): the requirements card opens on Configuration with the scale recommendation in two sentences,
  and its Inherited block is one line of counts (D5).

### A release commit is covered by its own check (D18)

- T2 (`T2-cover.md`): a commit whose every path is in the release set (CHANGELOG.md, plugin.json,
  `payload/commands/*.md`, `rendered.sha256`) is covered by a passing `kind=check` proof at that head; a merge whose
  tree equals its first parent's is proved by that parent; `waive regression '<reply>'` and `waive all '<reply>'` write
  the user's word once.
- T22 (`T22-release.md`): this entry, plugin.json 1.21.0, the help and version pages rendered by
  `agents-src/render.sh`, `rendered.sha256` refreshed, and release-check.test.sh §REVERSE pinning the reversal
  sentence above (AC-9.5).

### The situation report (D8, D9, D10, D11, D12, D13, D14, D29, D30, D31)

- T10 (`T10-sitrep.md`): `session-poker.sh sitrep [--line]` prints Situation (every row, contiguous, with its state
  mark and local landing time), Assessment (schedule, correctness and waste, each with its number), Blockers and
  Forecast (percent landed and a closing time from measured pace, the user's waits stated apart); `sitrep bottom-line`
  records the judgment items to `record/<wave>/sitrep.log`.
- T11 (`T11-sitrep-skill.md`): `/bionic:sitrep` runs the verb, fills Bottom line and Diagnosis, alters no rendered
  line and records the items; the tick prints the one-line form.
- T35 (`T35-marks.md`): each Assessment line opens on a tolerance mark, ✅ within the bar · ➖ near it · ✖️ over it ·
  ❔ not measurable, and the thresholds print once, under the block (D29, D31).

### The handoff file and the one door (D3, D4, D23, D24)

- T12 (`T12-handoff.md`): `handoff [path]` writes `record/<wave>/handoff.md`, kind line first, the sitrep head, the
  machine lines, the five human lines carried when absent, and the literal next command; a delivered plan gets the
  closed form instead of a refusal.
- T13 (`T13-door.md`): `/bionic:canonical-sdlc <handoff.md>` binds, arms, adopts and prints the recap from the file;
  the `/bionic:handoff` skill; `decisions [--all]` lists the design ledgers' rulings by run.
- T14 (`T14-adopted.md`): `stopped` finds an adopted row's landed mark on every roster of the project (L12, D2).
- T37 (`T37-handoff-closed.md`): the closed handoff form has one writer, close-out, and the verb reads it, so a parked
  or pull-request run reads PARKED or "to be pulled", never "merged" (critic-adversarial #2, critic-structure #1).

### Close-out parks, tolerates and scores (D3, D26)

- T15 (`T15-closeout.md`): a plan with a Wake Note or a `parked:` line closes without the merge act; prose debt lines
  are skipped with a note and a missing epic table is added (D3); the continuation carries the four-line scorecard
  and the three indicators beneath it; close-out asks nothing.

### Scale is a profile row (D25)

- T16 (`T16-scale.md`): `lib/scale.sh` holds one row per scale (patrol, rigor default, writer cap, regression default,
  branch pattern, integrate act, reader dealing), the five readers take their cell from it, and SKILL.md's scale table
  is pinned to it.

### The gate owns capacity (D21, D22, D27, ADR-060)

ADR-060 records the one width rule.

- T5 (`T5-gate.md`): `gate_width_ask <landing>` answers how many runners a landing may start now, the oldest active
  landing first; the per-run promise is the measured suite cost; a killed waiter keeps its number.
- T6 (`T6-drain.md`): the drain asks the gate before each pass and as each run ends and launches exactly that many.
- T7 (`T7-orders.md`): the tick offers ready rows longest chain first and prints `SPLIT <id> — <reason>` when width
  idles; `landing-report` splits wait, prove and rework.
- T30 (`T30-oldest.md`): the oldest landing keeps its place across the gaps between its runs.
- T31 (`T31-waits.md`): a suite's promise is robust to one contended run, a dead landing request is ended, and
  `ready` prints why it waits on every `WAITING` exit.
- D27 (`A-orch-14`): a finished writer holding for its landing turn stays on the panel.

### Standing orders (REQ-7)

- T18 (`T18-orders.md`): `standing-orders:` in `.bionic/config.yaml` is printed at session start and in the resume
  recap, and an item ending `| refuse: <class>` is enforced by the bash walls.

### The test runner on Haiku (REQ-8)

- T4 (`T4-runner.md`): the test-runner role reads `model: haiku`, `effort: high`, and its roster row journals the
  model the call names.

### "Floor" leaves what bionic says (D6)

- T8 (`T8-rename.md`): one alias map, `lib/alias.sh`, renames the regression's machine tokens at one seam each and
  keeps every old spelling for one release.
- T9 (`T9-words.md`): every message, usage line, card line and doctrine sentence says regression or rigor minimum; a
  static pin greps the user-facing trees against `tests/fixtures/floor-allowlist.txt`.
- T33 (`T33-words.md`): the rename's residue after the gathered merge, the name scan's signal case and two
  cross-gate pins (born of the regression).

### Inherited leftovers (D1, D2, D5)

- T19 (`T19-rules.md`): a decline `--on <row>` holds until that row lands (L5); `suites` and `lands-on` are optional
  columns of the units contract (L7); the slug reader's dry-copy arm is removed (L11).
- T20 (`T20-witness.md`): a witness is a binding act (L6), and `tests/lib/release-check.sh` holds the shipped
  release's Known limits to every stated deferral of its plan (L8).

### A prototype dispatch the wall admits (D16)

- T21 (`T21-prototype.md`): the dispatch wall admits a confined `Kind: prototype` dispatch before approval, and one
  agreement test pins the step files' promised dispatches to the wall's admitted set (REQ-13).

### The gathered landing and its fix rows (D28)

D28 option 3 gathered fourteen built rows (T3, T7, T9, T11 to T21) into one candidate, fast-forwarded onto the wave
branch at d3c4ed2e and proved by one whole regression run there (`A-orch-64`, `A-orch-67`). That run was red on 12
suites, and three fix rows took them:

- T32 (`T32-reconcile.md`): the merge's stray conflict markers and the session-poker pins two rows moved at once.
- T33 (`T33-words.md`): the rename residue, above.
- T34 (`T34-fixes.md`): refusal sites without inventory bullets, the 1.18.0 and 1.19.0 entry rules, and the units,
  worktree and slots pins; it also removed a private project name from tests/dispatch-preflight-5.test.sh (A-T34-6).

### The frame (D7, D15)

D7, the sitrep taken verbatim from the notes, was withdrawn on the user's word, and the report was designed from first
principles (D8 onward). D15 set the walk order of the strategic cards. The design ledger, `design-ledger.md`, holds
every ruling with the user's words.

### The reviews

- The walk (`walk.md`, T23): bionic used as a user would on this branch, with six observations, below.
- The matrix (`T24-matrix-fill.md`, T24): 48 of 52 rows discharged from landed records; AC-1.5 and AC-6.6 wait for
  close-out, and AC-9.5 and AC-12.1 for this row.
- The auditor (`auditor-evidence.md`, T25): REFUTED, with 39 confirmed, 10 refuted and 3 unverifiable.
- The critic (`critic-adversarial.md`, `critic-structure.md`, T26): six adversarial findings, two S2 fixed by T36 and
  T37, three S3 deferred, one S4 note; one structure finding, fixed by T37. The piece reading of T36 and T37
  (`critic-adversarial-2.md`, `critic-structure-2.md`) flagged two S3 findings, deferred, and three S4 notes.
- The regression (`T27-regression.md`, T27): covered by rule at the settled head; the verb refused a second whole run.

### The landing numbers

`landing-report --rows` at the wave's head 74a11248 (`logs/T22-landing-report-rows.log`). T1, T2, T4, T5, T6, T8 and T10
landed on the drain at width 7, before T30 made the gate's answer the width; T30 onward ran at the width the gate gave.
T7, T19, T20 and T21 read `git` because they landed in the gathered candidate:

```
landings: queue=15 hand=0 git=4 · ready-to-landed median=303.9m p75=449.9m max=1763.2m · runs: green=1607 red=35 none=1 discarded=87 red-then-green=0 run=355 · waited median=5888s · killed=46
T1 queue ready=2026-10-16T05:35:07Z landed=2026-10-16T09:08:37Z minutes=213.5 runs=49 waited=- wait=- prove=- rework=0.0 width=7
T10 queue ready=2026-10-16T06:04:50Z landed=2026-10-16T13:06:02Z minutes=421.2 runs=90 waited=- wait=- prove=- rework=17.9 width=7
T2 queue ready=2026-10-16T11:07:31Z landed=2026-10-16T19:06:02Z minutes=478.5 runs=152 waited=- wait=- prove=- rework=2.3 width=7
T4 queue ready=2026-10-16T04:54:43Z landed=2026-10-17T03:50:19Z minutes=1375.6 runs=270 waited=- wait=- prove=- rework=476.5 width=7
T5 queue ready=2026-10-16T10:27:40Z landed=2026-10-17T07:36:24Z minutes=1268.7 runs=254 waited=- wait=- prove=- rework=27.6 width=7
T8 queue ready=2026-10-16T07:28:01Z landed=2026-10-17T12:51:14Z minutes=1763.2 runs=257 waited=- wait=- prove=- rework=1119.2 width=7
T6 queue ready=2026-10-17T12:52:21Z landed=2026-10-17T14:20:49Z minutes=88.5 runs=47 waited=- wait=- prove=- rework=6.2 width=7
T30 queue ready=2026-10-17T14:30:17Z landed=2026-10-17T19:34:12Z minutes=303.9 runs=47 waited=12921s wait=215.3 prove=88.6 rework=0.0 width=4
T31 queue ready=2026-10-17T15:49:55Z landed=2026-10-17T21:21:06Z minutes=331.2 runs=121 waited=8123s wait=135.4 prove=191.8 rework=4.0 width=4
T20 git ready=- landed=2026-10-17T22:57:22Z minutes=- runs=13 waited=- wait=- prove=- rework=- width=-
T21 git ready=- landed=2026-10-17T22:57:22Z minutes=- runs=7 waited=- wait=- prove=- rework=- width=-
T19 git ready=- landed=2026-10-17T22:57:22Z minutes=- runs=11 waited=- wait=- prove=- rework=- width=-
T7 git ready=- landed=2026-10-17T22:57:22Z minutes=- runs=0 waited=- wait=- prove=- rework=- width=-
T34 queue ready=2026-10-17T22:57:56Z landed=2026-10-18T02:04:55Z minutes=187.0 runs=56 waited=5824s wait=97.1 prove=89.9 rework=0.0 width=4
T33 queue ready=2026-10-17T23:35:59Z landed=2026-10-18T03:13:15Z minutes=217.3 runs=49 waited=8905s wait=148.4 prove=68.8 rework=0.0 width=4
T32 queue ready=2026-10-17T22:57:22Z landed=2026-10-18T05:09:19Z minutes=371.9 runs=124 waited=326s wait=5.4 prove=156.2 rework=210.3 width=1
T35 queue ready=2026-10-18T02:52:28Z landed=2026-10-18T06:19:30Z minutes=207.0 runs=100 waited=5952s wait=99.2 prove=107.2 rework=0.6 width=4
T36 queue ready=2026-10-18T06:50:09Z landed=2026-10-18T07:33:06Z minutes=43.0 runs=23 waited=59s wait=1.0 prove=42.0 rework=0.0 width=4
T37 queue ready=2026-10-18T08:18:24Z landed=2026-10-18T09:23:36Z minutes=65.2 runs=60 waited=68s wait=1.1 prove=64.1 rework=0.0 width=4
```

| | wave 37 | wave 38 |
|---|---|---|
| ready-to-landed median | 206.3 m | 303.9 m |
| p75 | 262.8 m | 449.9 m |
| max | 490.6 m | 1763.2 m (T8) |
| min | 86.9 m (T19) | 43.0 m (T36) |

The scorecard (D26) at the same head, `landing-report --scorecard` (`logs/T22-scorecard.log`):

```
human stops (autonomous half): 0 · target 1
agent minutes after the final reply: unverified · target 0
widest landing ready→landed: T8 1763.2 min · target < 30
human-wait minutes: unverified · no target (the user's)
✖️ schedule 5.07× — median ready→landed 303.9m over median declared 60m
➖ correctness — 35 red, all returned, no open S1/S2
➖ waste 5% discarded · 0% idle-width
```

The two unverified lines are read at close-out, after the final reply. The stop count reads `approved:` lines only, so
it does not see the rulings D28 to D31 the user gave mid-run (Known limits below). T8's 1763.2 minutes are 1119.2 of
rework; the two landings after the readings, T36 and T37, took 43.0 and 65.2 minutes at width 4.

### Standing reds

The release check from 433f7134 to the head is red on two historical blobs of tests/dispatch-preflight-5.test.sh
that carry a private project name; the current file is clean. Row T38 runs the check again after the user rules on
the history, and this release is not published until it passes.

### Known limits

- resume arms the Patrol and tells the model to create its cron job whatever the scale, though T13's row says 'arm per
  the scale profile' (`critic-adversarial.md#3`). Delete the cron job by hand on a task-scale run.
- a standing order 'refuse: suite' lets spawn-worktree.sh ready and session-poker.sh regression-run through, the two
  ways the run actually starts suites (`critic-adversarial.md#4`). Tell the orchestrator in words.
- the forecast divides the remaining critical path by the machine's admitted-run count, so it moves earlier by the
  number of runs admitted (`critic-adversarial.md#5`). The basis line prints the width it divided by.
- a regression proof that is merely behind the head now settles into a 'waive regression' default on the final card,
  where a review reading behind the head stays CARD-EARLY (`critic-adversarial-2.md#1`). Withhold the waiver to have
  the regression run.
- the verb's closed form reads co_pr_owed after the close, so a squash-merged or locally deleted task branch is written
  'to be pulled into' the integration branch for good (`critic-adversarial-2.md#2`).
- A red-check `CARD-EARLY` names the check's first line, `current 7 --check: would refuse`, not the wall that refused;
  run the check again to read it (`critic-adversarial.md#6`).
- Every landing of this wave missed the 30-minute target: the widest, T8, took 1763.2 minutes and the narrowest, T36,
  43.0 (AC-6.6). A `ready --within` that exits `WAITING` leaves a gap in which a younger landing is admitted and rebuilt
  for nothing (`A-orch-62`), and the suite promise is under-calibrated against measured load, so builders starve a
  landing (`A-orch-63`).
- The gathered landing by hand (D28) skipped the release-name scan that `ready` runs, so a private name reached the
  branch at d3c4ed2e (`A-orch-71`); `land --by-hand` should run the same check. The name left the current file in T34,
  but two historical blobs keep it, and this entry's own check is red on them until the user rules on the history
  (`A-orch-78`, row T38).
- A whole run launched with HUP, INT and QUIT ignored paints the signal suites red; the runner should reset the three
  signals before starting its workers (`A-orch-69`).
- A single suite near a writer's 30-minute Bash ceiling cannot land through `ready`: close-out.test.sh's promise
  reached 1706 seconds under load (`A-orch-73`). It should be split, or run detached and followed across calls.
- The walk's six observations (`A-orch-75`, `walk.md`): version.sh prints the commit the session loaded, not the head;
  `CARD-EARLY` names only the first open reader, and `card.sh early` exits 1 like `final`; Bottom line `(line n)`
  citations drift when the Bottom line changes length; the tick listed T23 among the writers of `proof:regression` and
  printed `SPLIT` beside `room=yes`; the header comment of session-poker.sh still says floor-run; a read-only row cannot
  land through `ready` from the main checkout, and the route, `session-poker.sh deliver <id>`, was named in no brief.
- T37's three concerns (`A-orch-77`): the handoff verb's open form keeps its own integration-branch reader beside
  close-out's; a plan closed with `archive-on-close: false` and archived later cannot be bound by the verb, and its
  closed file names the old path; close-out.test.sh ran three times in T37 where the brief allowed two.
- The stop count on the scorecard reads `approved:` lines only, so it misses the rulings D28 to D31 the user gave after
  the plan card, and no defect row counts them (auditor I1).
- The release row lands after the readers, so AC-9.5 and AC-12.1 were not read in the auditor's one pass (auditor I4).
- Situation shows the landing time only for a bare `landed <sha> <ISO>` line, so rows whose line carries a `reason:`
  or `landed-by-hand:` show none: 16 of this run's 27 landed rows at the reading (auditor I6).
- A test-runner dispatch that names no model journals an empty `model=`, because the role file's default is not read
  into the roster, and Step 0's `test-runner=haiku-high` is unpinned (auditor I8).
- Blockers is not pinned for `finding:` and `gate:` items; a renderer that dropped them would stay green (auditor I9).
- The decisions register reads `ruled`, `re-ruled` and `withdrawn` only, so this run's D30 amendments and every D31
  line are missing from `decisions` and from the resume recap (auditor I10).
- `landing-report` reads `hand=0` though fourteen rows landed by hand, and T7, T19, T20 and T21 read as `git` landings
  (auditor I14).
- The tolerance marks' colours are the emoji font's and cannot be tinted on the page (D31).
- Seven new debt lines are on the ledger (`debt.md`), and the advisories' named sites in session-poker.sh, card.sh and
  the changelog readers were not burned (`A-orch-72`, `A-orch-76`, `A-orch-79`).

## 1.20.0 — 2026-10-15

This is the landing pace release: the serial landing loop is replaced by a drain that proves a row's suites side by
side, at most J at a time, J the floor's own width rule on spare capacity (D3). The six places where a
reader told the machine something false are fixed once, each at the layer it lives in: what a suite reads (D4), what
a floor proof cites (D7), whose words count (D9), what a row owes (D10), which fields a roster carries (D11) and which
directory a plan owns (D12). The refusal that hid its basis now prints it (D8). Two idle-slot defects the wave found
in its own run, a decline that held a free slot and a landing wait that held a writer's turn, were ruled into the wave
at Step 4 (D13). Verdict sharing across landings was measured and withdrawn (D5), and no suite was split (D6). Eleven
build rows landed. The floor, the wave's whole regression run, ran at b775aaa4 (100 of 100 suites green,
`floor-run-b775aaa46a6c8e15f342e84f7757aad73046d650.log` in the wave's record) and owes nothing. The landing target
was missed by every landing, and the numbers are below. This is a minor release by the policy above: the drain, the
`cover` verb, the `ev=run` line and the new `landing-report --rows` fields are new capability.
`canonical_sdlc_version` stays 14.

**Migration.** No artifact needs migrating and no setup step changes. Four rows added or widened a refusal that a
script of yours may have met. T3: a brief's `Lands-on:` that was complete at 1.19.0 can now be refused by the
dispatch wall, which prints the missing suites and the whole line to paste, because the reads index names more suites
per file (a library row averages 46.2 suites, up from 25.9). T4: `proof-add floor` refuses a floor log that no
`ev=run` line in the plan's landing record names, and a log whose hash, head or exit moved since its run; run
`floor-run` (or the detached runner) again and cite the log it writes, and a log written by hand has no path to a
proof. T5: `finding-move`, `waive-row` and `rule --words` read the words of a recorded session only when this project
witnesses it, a transcript under this project's encoded directory and a `loaded-<sid>.state` under this root, and the
refusal names the session and the missing witness. T6: `task-set files=` refuses a Files value that leaves a record
row with no artifact, naming `artifact=<path>` as the remedy.

### The drain (D3)

- T1 (`T1-landing-drain.md`): a landing runs at most J suites at once, each runner filing its own `landing` ask, with
  one landing tree per candidate and the red judge's head run in the next tree, and every verdict line carries
  `width=<J>` after `log=`.
- T9 (`T9-report-split.md`): `landing-report --rows` prints `wait=`, `prove=`, `line=` and `width=` for each row, read
  from the landing record alone.

### The map is complete and keeps its reach (D4)

- T3 (`T3-map-rules.md`): a prelude or test library a suite sources is scanned as the suite's own text, and a line
  that walks a directory reads every tracked file under it; `brief` and the dispatch wall read one `reads_suites`.

### Verdict sharing is not built (D5)

- REQ-2 is withdrawn on the measurement (29 of 633 wave-36 verdicts shareable, each a stale-green risk); the direction
  is kept in `design-ledger.md` and nothing ships.

### No suite is split (D6)

- AC-1.4: the floor ran with per-suite timing, `record/wave-37-landing-pace/timing.tsv` holds the 100 durations, and
  no suite was split because the longest, close-out at 963 s, is under the 30-minute target on its own; the five
  longest are close-out (963 s), rc-item (909 s), cross-gate-agreement (854 s), dispatch-preflight-4 (838 s) and
  worktree (836 s).

### The landing record holds the run (D7, ADR-057)

ADR-057 is Accepted.

- T4 (`T4-run-line.md`): `floor-run` and the detached runner write `line/v1|ev=run|log=|head=|dirty=|rc=|sha256=|at=`
  to the landing record, `proof-add floor` cites a log only with a run line that matches it on head, exit and hash,
  and the proof line ends with the run it read.

### The refusal prints the basis (D8)

- T8 (`T8-basis-line.md`): each `uncovered` line `current 7` refuses with ends in `ask: session-poker.sh cover <q>
  <a>..<b>` and prints that range's `cover <sha> <basis>` lines, and the new read-only `cover` verb prints the same.

### The project witnesses a session (D9, ADR-058)

ADR-058 is Accepted.

- T5 (`T5-words-witness.md`): a session's typed words count only when its transcript lies under this project's encoded
  directory and its load record exists under this root; `project_slug` is the one encoder, and the start hook records
  the start directory as `cwd=` in the load record.

### The row's own record is its artifact (D10)

- T6 (`T6-brief-artifact.md`): `brief` and `task-set files=` read one rule, the `artifact` cell, else the Files entry
  named `<row>.md` or `<row>-*`, else the first record entry, and the plan template header gains the optional
  `suites`, `lands-on` and `artifact` columns.

### List fields are a set, named once (D11)

- T7 (`T7-list-fields.md`): `ROSTER_LIST_FIELDS` names the six list fields once, both `clean()` copies test
  membership in it, `adopt` carries `questions=` and `claims=` byte for byte, and a census arm is red on a
  `roster_row` key that is in neither the list set nor the scalar set.

### One plan slug (D12)

- T2 (`T2-dry-copy-slug.md`): `proof_plan_slug` is the one slug reader and maps a plan verb's dry copy to its origin
  under `proof_debt_origin`'s three-part guard, so `current 6` sees a finding moved to fixed on the copy.

### The two idle-slot defects (D13)

- T18 (`T18-decline-reopens.md`): a standing fill decline answers its rows only while the gate reads `room=no` or no
  writer slot is free, and with room and a slot the tick records it `lapsed` and offers the rows again.
- T19 (`T19-bounded-ready.md`): the dispatch doctrine and the brief scaffold say a writer lands by `ready --within
  <seconds>` in the foreground, and `WAITING` keeps its place; the rule lives once, and the doctrine set is 29 bytes under the base.

### The landing numbers

`landing-report --rows` at the wave's head (every landing the wave made, ready to landed, as the landing record has it).
Rows T1 and T3 to T8 are the serial rows, landed under the old loop; T19, T2, T9 and T18 are the drain rows. A row's
`waited=` is the gate's total over every ask of its runs, so it can exceed the row's own minutes:

```
landings: queue=11 hand=0 git=0 · ready-to-landed median=206.3m p75=262.8m max=490.6m · runs: green=672 red=2 none=0 discarded=25 red-then-green=0 run=35 · waited median=12s · killed=26
T6 queue ready=2026-10-15T05:28:15Z landed=2026-10-15T08:54:34Z minutes=206.3 runs=46 waited=3329s wait=0.0 prove=206.0 line=0.3 width=-
T3 queue ready=2026-10-15T05:32:46Z landed=2026-10-15T09:02:27Z minutes=209.7 runs=50 waited=3543s wait=0.0 prove=209.4 line=0.2 width=-
T7 queue ready=2026-10-15T06:01:34Z landed=2026-10-15T09:25:16Z minutes=203.7 runs=57 waited=3231s wait=0.0 prove=203.4 line=0.3 width=-
T4 queue ready=2026-10-15T07:58:00Z landed=2026-10-15T12:39:00Z minutes=281.0 runs=78 waited=44s wait=73.3 prove=207.5 line=0.2 width=-
T5 queue ready=2026-10-15T06:50:58Z landed=2026-10-15T12:39:13Z minutes=348.2 runs=86 waited=1784s wait=0.0 prove=345.7 line=2.5 width=-
T8 queue ready=2026-10-15T12:26:55Z landed=2026-10-15T14:46:13Z minutes=139.3 runs=51 waited=197s wait=12.3 prove=126.7 line=0.3 width=-
T1 queue ready=2026-10-15T06:56:00Z landed=2026-10-15T15:06:33Z minutes=490.6 runs=75 waited=306s wait=135.3 prove=355.0 line=0.3 width=-
T19 queue ready=2026-10-15T14:04:17Z landed=2026-10-15T15:31:13Z minutes=86.9 runs=23 waited=439s wait=0.0 prove=86.6 line=0.3 width=7
T2 queue ready=2026-10-15T15:55:49Z landed=2026-10-15T18:27:43Z minutes=151.9 runs=71 waited=44947s wait=0.0 prove=151.4 line=0.5 width=7
T9 queue ready=2026-10-15T16:04:56Z landed=2026-10-15T19:04:45Z minutes=179.8 runs=99 waited=49429s wait=0.0 prove=179.6 line=0.2 width=7
T18 queue ready=2026-10-15T16:09:05Z landed=2026-10-15T20:13:35Z minutes=244.5 runs=63 waited=9266s wait=10.6 prove=233.7 line=0.2 width=7
```

| | wave 36 | wave 37 |
|---|---|---|
| ready-to-landed median | 29.4 m | 206.3 m |
| p75 | 107.4 m | 262.8 m |
| max | 170.8 m | 490.6 m (T1, serial) |
| the floor's wall time | 2206 s at width 7 | 2183 s at width 7 |

The wave's landings were slower than wave 36's, not faster: the serial rows have a median of 209.7 minutes and the
drain rows 165.9 minutes, and every landing missed AC-1.2's 30-minute target. The widest landing, T2 (71 suites), took
151.9 minutes at width 7 (wait 0.0, prove 151.4, line 0.5); the longest drain landing, T18, took 244.5 (wait 10.6,
prove 233.7, line 0.2), and the longest landing of the wave was T1's, the last serial one, at 490.6 (wait 135.3, prove
355.0, line 0.3). The target is a tune number, not a gate; the miss and its causes are the first Known limits below
(`A-orch-28` in `assumptions.md`). The floor's whole run took 2183 seconds for 14816 seconds of suite work, against
2206 seconds for 14959 at wave 36's floor, so the same suites finish in the same wall time at the same width.

### Standing reds

None. The floor is 100 of 100 and no row is born of it.

### Known limits

- Every landing of this wave missed AC-1.2's 30-minute target. T2, the widest, took 151.9 minutes at width 7 under
  three-way contention among the drains of T2, T9 and T18, and T18 alone proved 59 suites in 48 minutes once the
  others had drained (`A-orch-28`, `A-orch-21`).
- The drain's J is the share's width, not the machine's spare capacity, so three drains at once saturate the gate by
  design (`critic-adversarial.md#5`).
- `landing-report`'s wait and prove split books the gate's queue time inside `prove=`, so a starved row reads as slow
  proving (auditor AC-1.3, `critic-adversarial.md#4`).
- A review row's `suites` cell renders only on a plan whose Tasks header carries the `suites` column, so a plan
  written before 1.20.0 has no cell to render it from (auditor AC-7.3, `A-orch-29`).
- The slug reader's dry-copy arm has no caller in production code, only in the fixtures that plant one (auditor AC-9.2,
  `critic-adversarial.md#10`).
- A library sourced only by another library is still unmapped: `line.sh` sources `worktree.sh`, `slots.sh` and
  `suite.sh`, and the reads index does not follow that second hop (`A-orch-10`). The floor stays the catch-all.
- `run.sh` reaches all 100 suites, because `tests/lib/assert.sh` and `tests/lib/resolve-roots.sh` spell a bare `run.sh`
  in case patterns and the first rule reads a bare name as every file of that basename (`A-orch-10`).
- A regression run outside `floor-run` and the detached runner, and so outside the landing record, has no path to a
  floor proof (D7, ADR-057).
- Verdict sharing across landings is withdrawn and not built (D5; `design-ledger.md`).
- The doctrine pick leaves three options unbuilt: no width ceiling, no finer map (the fan-out stays: every hook
  sources every wanted library at load), and no out-of-order publish, so the first landing in line publishes first.
- The stop wall reads a lapsed decline one tick late: it reads the lapse line the tick wrote, so between room
  appearing and the next tick it still treats the decline as standing (`A-orch-19`, `T18-decline-reopens.md`).
- A bounded `ready` that returns `WAITING` asks the gate again on re-entry and is the youngest in its turn order, so
  it can starve behind an older drain, and a killed waiter re-enters the line youngest; the ask of a dead carrier
  stays in the gate's store (`A-orch-23`, `A-orch-21`).


## 1.19.0 — 2026-10-14

This is the zero machine errors release: the 1.18.0 run's census of 32 open machine errors
(`record/wave-35-no-workarounds/machine-census.md`) is worked down to eight root causes, D7 to D14, and each is fixed
once, at the layer it lives in. Every fix has one shape: a fact that had several readers with several answers, or
none, now has one owner that every consumer asks. Where a command runs, what a suite reads, which sessions a run has
had, what a branch's head is, what governs a session, whether a review still covers, and how a gate request ends are
each one reader now. The ledger verbs read the branch and lose nothing, the 1.18.0 release text is corrected below,
and the run ran on its own branch from Step 4 on. Thirty-six build rows landed. The census rows no row touched are
debt-class and are carried in the wave's continuation, not here. The walk and the reviews of the settled whole found
four more fixes (T42, T43, T44 and T47), and they landed. This is a minor release by the policy above: the placement
reader, the reads index, the judge's cover rule and the new verbs are new capability. `canonical_sdlc_version` stays
14. This run's whole run, the floor, ran at d81d2c91 (99 of 100 suites green,
`floor-run-d81d2c91673c649c4190c53e364778e38f26e1f0.log` in the wave's record) and owed one suite; the row born of it
is named under the standing reds below.

**Migration.** A person who runs bionic's own checkout runs `/bionic:setup` once, to take the new shell function (T1);
everyone else needs nothing. Eleven rows added or changed a refusal that a script of yours may have met, and the
behaviours around them changed too.

- T1: the `claude()` line setup writes adds `--plugin-dir <checkout>/payload` when the working directory is inside a
  git checkout whose `plugin.json` names bionic, and nothing elsewhere. `doctor` reads the 1.18.0 two-line body as
  stale and says so. `version` and `doctor` print `(in place) · <commit> · <root>` for a session that runs a checkout
  (`T1-run-on-branch.md`).
- T4 and T25: a commit whose directory the shell cannot place is refused, naming the segment as typed, and is never
  judged against the run's plan. That is a `cd` through an unpinned variable, in a subshell or under an `if`. A commit
  placed outside the project root and outside every tree the roster knows is exempt, so a read-only agent commits in
  its scratch repository. The "two directories" refusal is gone (`T4-jurisdiction.md`, `T25-callers.md`).
- T7 and T31: the judge reads cover from what a commit changed. A whole reading no longer covers whatever its head
  names, a commit that touches `tests/run.sh` or `tests/lib/` is code, and a review-born fix row covers only the
  question whose reading bore it. A question can read `uncovered` where 1.18.0 read it covered (`T7-cover-judge.md`,
  `T31-fix-seen-by-asker.md`).
- T8: `task-add --born` refuses a finding whose newest move is `defer`, quoting the move; a later move to fix lifts
  it. `finding-move <record>#<n> fixed <row>` refuses a row the plan's Tasks table does not carry
  (`T8-fixed-move.md`).
- T13: `debt add` reads any record with grammar-true `debt:` lines and no longer needs a `reviewed:` line. It refuses
  a line that does not parse and writes nothing. Any `debt` verb that names no plan, in a session bound to none,
  refuses and names `bind`. close-out `run` refuses a `debt.md` line that fails the grammar before its first act,
  naming the line. `debt adopt` and the Step-1 card now refuse a carried `debt:` line with a prose site or an unlisted
  kind, which 1.18.0 accepted, and `debt adopt` then adopts none of the continuation; the refusal names the line, and
  the remedy is the T13 grammar, one concept, one kind and one `<path>:<line>` site per line (`T13-debt-grammar.md`).
- T14: close-out lands the plan's open integrate and close rows itself, and refuses before its first act when it has
  such rows to land and no session is bound to the plan. `task-set --reason '<why>'` is accepted on a delivered plan
  and refuses a reason that carries `|`, a tab or a line break (`T14-close-out-state.md`).
- T27: the dispatch wall refuses a `Lands-on:` that omits a suite the reads index names for the brief's Files, and
  `none <reason>` for such a row. It prints the missing suites and the whole line to paste (`T27-consumers.md`).
- T32: the stop wall refuses with one line that names every ready row while a writer slot is free; one decline answers
  all of them. Before this it named only as many rows as there were free slots (`T32-one-width-fact.md`).
- T35: `floor-attestation:` is removed, and `proof-add floor` and `floor-run` refuse a config that carries it; delete
  the line and cite the regression's log. A floor log is read in one grammar: its first line is `head=<40-hex>
  dirty=0` and its last line is `rc=<n>`. A log with no closing `rc=` line is refused. `floor-run`'s own log moved to
  that shape, so one written by 1.18.0 does not pass: run `floor-run` again. `proof-add floor` takes several logs of
  one head (`T35-floor-is-a-fact.md`).
- T42: `task-add --born floor:<suite>` is refused unless the newest floor proof owes that suite or the landing record
  holds an `ev=standing` event for it at a commit on the working branch; the refusal names both facts
  (`T42-born-floor-backed.md`).
- T9 and T11: `rule` and `finding-move` read the user's words across every session the plan records, and name the
  sessions they read when they refuse. `stop-run` takes a gate request id or a holder's name as well as a detached run
  (`T9-run-sessions.md`, `T11-gate-lifecycle.md`).

### A session in a checkout runs the checkout (D7, ADR-055)

The tool that governs a bionic run and the tool the run is building are one thing. ADR-055 is Accepted.

- T1 (`T1-run-on-branch.md`): the session-start hook writes `.bionic/tmp/loaded-<sid>.state` (the loaded root, its
  commit, the start time and one sha256 per hook, skill, agent and command file), and the verdict `version` and
  `doctor` print reads a live session's record before the registry.
- T30 (`T30-start-hook-bash5.md`): the hook indexed an unset array under `set -u`, which bash 4 and 5 refuse, so no
  load record was written. Found by T2 mid-build; the array is initialised.
- T2 (`T2-restart-truth.md`): "restart needed" is a content fact. `doctor` re-hashes the recorded set in the recorded
  root and names each class whose hash moved, and prints nothing for an mtime-only change. close-out writes one
  `governed-by: <root> <commit> from <ISO>` line per root to the card and the continuation.

### The gate ends what it cannot resume (D8)

- T11 (`T11-gate-lifecycle.md`): a never-admitted request whose holder is dead is ended (`rc=gone`) and the ask gets a
  fresh one. `stop-run` ends a request, terminates the holder's process group and writes `ev=stop-run` to the landing
  record, and the hand-hold count shows it under its own kind. This ends the 1.18.0 Known limit that the gate resumed
  such a request under its old kind.
- T34 (`T34-taking-lock-stale.md`): a claim in progress is stale in five seconds. The gate's steal made its token
  inside the lock, which reset the lock's age, so it never stole a lock with no pid at any age.

### The judge holds one cover rule (D9, ADR-056)

ADR-056 is Accepted, and it amends ADR-054's cover term.

- T7 (`T7-cover-judge.md`): every reading is covered to its head, and a later commit extends it when every path it
  touched is prose or it is the landing of a row born of a reading or of the floor. Each commit the judge reads prints
  `cover <sha> prose|born-review|born-floor|owes`.
- T31 (`T31-fix-seen-by-asker.md`): a review-born landing holds only on the chain of the question whose reading bore
  the row.
- T28 (`T28-verbs-ask-the-judge.md`): `proof-add review` loses the build-rows hold and registers at the reading's
  head. A review row is ready again only when the judge reads a question `uncovered`. `task-add --born floor:<suite>`
  writes the marker.
- T40 (`T40-tick-asks-once.md`): one tick walked the commits three times; it asks the judge once.
- T42 (`T42-born-floor-backed.md`): the marker names its red. Six rows of this run (T33, T36, T37, T38, T39 and T40)
  carry `born: floor`, and no floor proof stood in the plan when they were added. They stand as landed, and the verb
  refuses an unbacked marker from now on.

### The run records its sessions, and verbs read the run (D10)

- T9 (`T9-run-sessions.md`): binding appends `- session: <sid> bound <ISO> by <act>` to the plan, and the user's words
  are read across every recorded session.
- T29 (`T29-launch-arm-and-adopt.md`): the commit gate's launch arm reads every roster whose `plan=` is this plan and
  the Dispatch ledger, and `adopt` carries active reader rows as it carries writer rows.
- T10 (`T10-closure-and-markers.md`): a task line keeps every ` <key>: ` marker when its text is rewritten, and one
  closure rule serves the dispatch hold and `adopt`; a dead session's row whose files are sweepable is closed and the
  hold's remedy names `sweep`.
- T47 (`T47-adopt-lands-on-whole.md`): `adopt` cut every adopted row's `lands_on=` at 400 characters, so a long
  landing set was lost. It keeps the whole set.

### One placement reader (D11)

- T3 (`T3-placement.md`): `cmd_place` reads where a command runs from the parsed segments, in one pass, so its cost is
  the segment count and never the text's length.
- T4 (`T4-jurisdiction.md`): the evidence gate asks it before the role arm, and `engage.sh --root <dir>` engages that
  root.
- T25 (`T25-callers.md`): the shim's stamp, the gate's tree and the evidence gate's commit reader are its callers; the
  raw-text clauses are deleted.
- T43 (`T43-two-cd-chain.md`): the walk found `cd A && cd B && git commit` placed at B by one caller and as moving by
  the other. Both place it alike.

### One file-to-suite fact (D12)

- T5 (`T5-reads-index.md`): `anchors.sh reads_index` prints the suites that read each file, from the suites' own text.
- T27 (`T27-consumers.md`): `brief`, the dispatch wall's Lands-on arm and the cover rule read it.
- T6 (`T6-pinned-text.md`): `refuse` §INV keys a refusal site by `file:function`, so a reworded line stays green and a
  moved call goes red.

### Ledger verbs tell the truth and read the branch (D13)

- T12 (`T12-branch-reads.md`): a failed launch sync leaves a log and the tick prints it once. `proof-add`, `waive` and
  `deliver` read the branch's ref, which ends the 1.18.0 Known limit that they read a checkout's head. One plan-line
  reader serves the judge and the wall.
- T13 (`T13-debt-grammar.md`) and T14 (`T14-close-out-state.md`): one debt-line grammar; close-out lands the rows its
  merge lands, merges a line into a fenced section, and clears the engaged marker last.
- T24 (`T24-block-heading.md`): one AC-block heading matcher, so a block `matrix-render` wrote is found by the verbs.
- T32 (`T32-one-width-fact.md`), T41 (`T41-task-set-files.md`) and T44 (`T44-walk-pointer.md`): the stop wall's
  refusal names every ready row once; a pending row's Files cell is corrected by `task-set`; the walk pointer has one
  writer.
- T35 (`T35-floor-is-a-fact.md`): the floor is the log of a run, in one grammar, and no person's word.

### Standing reds the landings found

Each landing ran its own suites, so the reds it caused in suites outside them were found by the next landing. Each is
repaired at its site: T33 (`T33-said-no-pipe.md`), T36 (`T36-stop-wall-pins.md`), T37 (`T37-shell-lint-reds.md`), T38
(`T38-one-roster-reader.md`) and T39 (`T39-sp2-pins.md`). The reads index (D12) is what now routes a later row to the
suites that read its files.

The run's whole run owed one suite, `session-start.test.sh`. Its §16.4 failed under load in the whole run and passed
alone at the same head: the suite's own `has` and `hasnt` helpers pipe a 61 KB report into `grep -q` under `set -o
pipefail`, the shape T33 repaired in `said.sh`. T48 (`T48-stamps-under-load.md`) is the row born of it, marked `born:
floor`, and a later green of that suite by a landing closes the floor.

### The doctrine and this release (D14)

T15 (`T15-doctrine.md`): the three loaded sentences that still stated the old floor rule state ADR-054's. ADR-055 and
ADR-056 are Accepted, and ADR-054 is amended by ADR-056.

### Corrections to 1.18.0

The 1.18.0 block above is untouched; release-check §ENTRY-1.18.0 holds its checksum. Four things in it were wrong or
silent, and this section states them.

- **Two refusals 1.18.0 introduced and its Migration list omitted.** From Step 7 the commit wall refuses a plan that
  claims a regression and carries no floor proof line (T31 of that run, `T31-verify-gate.md`), and `floor-run` refuses
  a dirty checkout before it runs, naming the first five paths (T32 of that run, `T32-floor-run-dirty.md`). The part
  headed "Fixes the review ordered" describes them, but a script's author reads Migration, and its Migration said
  "None is required". The same row also dropped Step 5's demand for the floor keys, which Migration did not list
  either.
- **The text-only floor arm.** The Step 7 refusal above reads text only (A-orch-50): it sees that a floor line is
  absent, never whether that floor is covered, owed or uncovered. That is by design, since ADR-054 puts the verdict
  with the judge and the commit wall reads no git (`T12-branch-reads.md`, section C27). It is stated under Known
  limits.
- **D22's two deferred sentences.** The 1.18.0 run deferred six findings and its Known limits carried four of them.
  The other two are stated below, and both are closed in this release, by T8 and by T10.
- **The count of fixes.** "The four fixes the review ordered" and the part headed "Fixes the review ordered" count
  T34. The review ordered three fixes, T31, T32 and T33. T34 was raised by the orchestrator (A-orch-48), not by the
  review (wave-35 `critic-adversarial-3.md` finding 6). The three omitted limits bring 1.18.0's twelve to fifteen.

### Known limits

Carried to the next release, with the limits 1.18.0 left out. The count of Known limits in this block is 9. The first
seven are carried and the last two are closed in this release.

- Known limit: The judge prints each commit cover basis only through facts_cover, which no verb, wall, tick or card
  calls yet; the basis is read in tests and by hand. (`critic-adversarial.md#2`)
- Known limit: The reads index misses a suite that reads a library by glob or through the test prelude, so a pin in
  such a suite can still go red at a later landing rather than at the row that caused it. (`critic-adversarial.md#3`)
- Known limit: A row touching a widely read library lands on 44 to 71 of the suites, and a landing can take two hours
  on an 8-core machine; no width ceiling exists yet. (`critic-adversarial.md#4`)
- Known limit: The words that authorize a finding move are read from the transcripts of every session the plan
  records, in any project directory, not only this one. (`critic-adversarial.md#5`)
- Known limit: The floor proof accepts any log whose first head= line and last rc=0 line fit the grammar, including
  one no runner wrote; the grammar is the one the synth-vision filing asked for. (`critic-adversarial.md#6`)
- Known limit: The brief verb takes the first record path on a row Files line as its Expected artifact, so a row
  naming another record first needs that line corrected by hand. (`critic-adversarial.md#7`)
- Known limit: from Step 7 the commit wall refuses a plan that claims a regression and carries no `proved: kind=floor`
  line, and it reads text only, so a floor line that owes suites passes it and the judge holds them at `current 7` and
  `current 8`. (A-orch-50, `T12-branch-reads.md`)
- Known limit, closed by T8: `task-add --born` still admits a finding the person moved to defer when its reader's
  rating is inside the fix policy; the guard reads a move to fix, not a move to defer. (omitted from 1.18.0; wave-35
  `critic-adversarial-3.md#1`)
- Known limit, closed by T10: a dead session's open row whose files are already sweepable still holds its plan row,
  and the refusal's remedy (`adopt`) lists nothing for that session; `session-poker.sh sweep` clears it. (omitted from
  1.18.0; wave-35 `critic-adversarial-3.md#2`)

The twelve Known limits of 1.18.0 are carried as they stood and were not re-triaged here, except three this release
ends: `proof-add`, `waive` and `deliver` read a checkout's head (T12), the gate resumed a dead holder's request under
its old kind (T11), and the cover rule read every path under `tests/` as non-code, which now holds for every path but
`tests/run.sh` and `tests/lib/` (T7).

## 1.18.0 — 2026-10-12

A wave now owes one whole run of the tests, after its review, and the machine counts what changed since that
run instead of asking for a second one. The background pass built in 1.17.0 is removed, because it sat on the
critical path at a fixed width of 2 and took 22% of the wall on its own, and 28% with the red fix it caused.
The solo, quiet and VOID machinery is gone and the timed cases that had no deterministic form are deleted;
27 cases the clock census names still gate on the clock and are deferred, each with the change that retires it.
Twenty-four rows landed: the twelve walls and plan-machinery faults of the 1.17.0 run's catalogue, the anchors
every mutation test stands on, the hand-hold count, the step doctrine, the decision brief, the two-writers
fault the run found in its own tick (a fill that offered a row another session held, and a launch sync that
aborted on an empty ledger), and the four fixes the review ordered. This is a minor release by the policy
above: the floor judge, the anchor index and the new verbs are new capability.
`canonical_sdlc_version` stays 14. This run's own floor is Step 6's last act and is recorded in the wave's
record, not here, because the release text is written before it.

**Migration.** None is required. Nine behaviours changed that a script of yours may have leaned on.

- The pass is gone. `ready` prints no `pass:` line and starts nothing. `spawn-worktree.sh pass`, the gate's
  `pass` request kind (`gate_ask pass` exits 2), `booked.sh --no-follow` and the tick's `ev=pass` read are
  deleted. A `background-pass:` line left in `.bionic/config.yaml` is read by nothing (`T1-pass-removed.md`).
- Nothing waits for a quiet machine. The `# runner: solo` marker is not read, `tests/run.sh` prints no `Void:`
  line and never re-runs a red suite, and `booked.sh --quiet` exits 2 as usage. `BIONIC_QUIET` is read by
  nothing, so a script that sets it is ignored and gets no exit 2 (`T2-no-solo-void.md`).
- A red whole run is a floor candidate. The judge accepts it, lists each red suite as owed, and closes a suite
  on one later green run of it by a landing. `session-poker.sh proof-add inherited <suite>` records a red that
  is red at the base commit too (`T9-floor-judge.md`).
- `current 7` runs the judge `current 8` runs, at the head the working branch's ref names, and refuses in its
  words. `floor-run` in a project with no `floor:` runs `tests/run.sh` whole (`T10-step-verb.md`).
- `approval:release` is read by the integrate row of a plan that carries a release row, and the Step-7 doc row
  is ready at `approval:plan, head`. `approve release` records it there (`T5-row-reads.md`).
- The commit wall's jurisdiction ends at the engaged repository. An outside commit preceded by `ln`, `mkdir`,
  `cp`, `mv`, `rm`, `touch`, `printf` or `echo` is exempt. An outside commit the wall cannot place is refused
  with the split named, and is never judged against the run's plan (`T4-wall-jurisdiction.md`).
- A run the wall cannot place leaves no stamp. After a `cd`, `pushd` or `popd` it could not follow, the shim
  prints `not counted` and proves nothing. A suite's key in every record is its file name (`T6-placed-stamp.md`).
- Three verbs and a section are new: `session-poker.sh anchors check` and `anchors index`, `decline lift`, and
  `landing-report --hand-holds`. A mutation test declares its anchor with the `anchor file`, `anchor fn` or
  `anchor insert` shape, and `ready` refuses a landing whose anchor has moved (`T3-anchors.md`, `T8-plan-machinery.md`,
  `T12-hand-holds.md`).
- No row that another session's roster holds open is offered or launched. The tick's fill leaves out a row open
  on any roster under `.bionic/tmp`, this session's included, and prints `poker: WAIT <row> — <writer> open on
  roster <session>`. A dispatch of a writer onto such a row is refused, naming the writer and its session; before
  this it was admitted, including under the same name (`T28-fill-reads-rosters.md`).

### The catalogue of twelve

Each row is a fault of the 1.17.0 run, the fix, and the record that proves it. The "also" rows are the three
loose ends the charter listed beside the twelve.

| item | what refused or misled | the fix | record |
|---|---|---|---|
| 1 | `approval:release` sat on the doc row, so the release text gated the reviews | the integrate row reads it, the doc row is ready at `approval:plan, head`, and the validator's refusal and `task-add`'s retry are deleted; units §RELEASE-READ was 7 red and is green | `T5-row-reads.md` |
| 2 | the facts judge read the checkout's branch, so after the merge it read the floor as uncovered at an empty range | every head is read from the branch's ref by one function; a deleted branch is refused as naming no commit; close-out takes the same reader | `T7-one-branch-reader.md`, `T10-step-verb.md` |
| 3 | a whole run by a test-runner needed `Suites: tests/run.sh`, and `floor-run` refused a project with no `floor:` | `floor-run` runs `tests/run.sh` whole and accepts its log red or green; the wall's full-tree refusal prints that line and the wall admits it as printed (dispatch-preflight-4 RM.3 to RM.5) | `T10-step-verb.md` |
| 4 | the commit wall judged a scratch repository's commit against the session's bound plan | the jurisdiction ends at the engaged repository; bash-walls-egd §JURIS holds 92 assertions | `T4-wall-jurisdiction.md` |
| 5 | `ready` labelled code drift `cause=environment`: a red writer-tree run was stamped clean at the main head, and a path-qualified suite did not meet the file-name key | a run the wall could not place leaves no stamp; one suite grammar and one key, the file name, in the cause and the floor judge; bash-walls §W10 and landing-line §CAUSE-TREE and §KEY | `T6-placed-stamp.md` |
| 6 | one scratch mutant script was admitted and the next refused | a script's every suite line is claimed, to depth 2, and the refusal names the command that ran the suite; bash-walls §SCRIPT-CLAIM 15 rows, cmd-class §SCRIPT 17 | `T4-wall-jurisdiction.md` |
| 7 | the tick's "unchanged" short-circuit skipped the backstop's re-check until `arm` | an unchanged tick prints every `NOT-LANDED` line above `unchanged since`; session-poker-4 §HOLD-RIDES | `T5-row-reads.md` |
| 8 | a reinstall did not refresh a running session's loaded skills, and nothing said so | `doctor` compares each live session's start with the newest hook, skill and agent file and names it, and every tick prints its own session's line; doctor-restart was 12 of 21 (its test 4 and §FILES) and is green | `T5-row-reads.md` |
| 9 | a read of a record path no row's Files names was silently met, and a hand-hold needed `decline --on` | the validator refuses such a read, naming the token and the writer row (units §RECORD-READ); `decline lift` ends a decline; hand-holds are counted from the verbs' lines | `T8-plan-machinery.md`, `T12-hand-holds.md` |
| 10 | `brief` derived `Suites: none` for a row whose Files name no test, and left a reader's artifact to be invented | `brief` reads the anchor index at the working head, else leaves the orchestrator's slot; a verify, test or review row gets `<record>/<row>.md` (session-poker-3 §BRIEF-SUITES) | `T8-plan-machinery.md` |
| 11 | `matrix-render` wrote the Approach as provenance, `current N` read like a malformed plan, the Step-2 card rendered an empty table in silence, a decline outlived its lifting | provenance and criterion text come from the requirements file; the refusal ends on one `poker: missing:` line; the card exits 64 on an untagged bullet or an ADR line with no `(D<n>)` group; `decline lift` | `T8-plan-machinery.md` |
| 12 | mutation anchors on source and comment text drifted silently, and three rows broke anchors in suites they never ran | one anchor helper, a checker (`MOVED`, `NONLITERAL`) that `ready` runs, and an index the floor judge and `brief` read; the index named 2 files and now names 42 after the legacy calls were converted | `T3-anchors.md`, `T23-legacy-anchors.md` |
| also-1 | two readers of the working branch | one reader, `plan_working_branch`, behind every surface; the `bound-row-read` and `row-writer-lookup` debt lines burned there | `T7-one-branch-reader.md` |
| also-2 | the re-mark's liveness check and plan-cell read | a dispatch that would re-mark a tree whose row still has a live writer is refused, naming the row, the writer and the tree (dispatch-preflight-4 RMK.9 to RMK.11) | `T7-one-branch-reader.md` |
| also-3 | two writers on one row report, unreproduced | reproduced with a real launch carrying an agent id: the fill read plan status alone, so a row open on another session's roster was offered. Fixed by T28 (the fill and the dispatch wall read every roster `adopt` reads) and T29 (launch-sync on an empty ledger, an abort under bash 5.x) | `two-writers.md`, `T28-fill-reads-rosters.md`, `T29-launch-sync-empty-ledger.md` |

The four fixes of the 1.16.0 field report's items 7 to 10 are rows 11 and 9 above: `matrix-render` (item 7),
the `current N` refusal (item 8), the Step-2 card (item 9) and `decline lift` (item 10), all in
`T8-plan-machinery.md`.

### The floor

The floor is one whole run plus the greens of what changed since it (ADR-054, `adr-054-the-floor-is-one-whole-run-plus-the-greens-of-what-changed.md`).

- One whole run at a commit F, green or red, is the candidate. Each suite red in it is owed.
- A later green run of an owed suite by a landing closes it. No second whole run is asked for a red a fix row
  covers.
- A fix row covers its change when every code file it touched is declared by a suite it ran, read from the anchor
  index. A file no ran suite declares owes a second whole run, or the user's `approve regression-2`. Each
  second whole run and each `regression-2` is counted in the hand-hold section.
- A commit that touches only non-code paths inherits the standing of its parent.
- A suite red at the head and at the base commit is inherited debt, recorded by `proof-add inherited`. A suite
  green at the base is a regression, and the verb refuses it as such.
- The floor is Step 6's last act. `current 7` demands it and refuses with the owed suite or the unproved commit
  named, and the release text no longer waits on it. Records: `T9-floor-judge.md`, `T10-step-verb.md`,
  `T13-doctrine.md`.

### The background pass is removed, and why

ADR-053, background work takes only spare capacity, is Superseded by ADR-054; ADR-054 is Accepted. The pass
was built to find reds earlier, and on its first run it found the floor no sooner. `T16-pass-measure.md` of
the 1.17.0 run measured it: both passes ran at width 2, fixed at their ask and never widened, each for about
62 minutes, against 33 to 34 minutes for a whole run at width 7. They began after the last code row, on the
critical path, and with the red fix they were 28% of a wall of about 573 minutes. Deleted: the `pass` request
kind, the per-branch lock, the detached start in `ready`, `spawn-worktree.sh pass`, the tick's read, the
`background-pass` switch and their tests (gate §PASS, landing-line §PASS, session-poker-4 §PASS, evidence-gate
§FLOOR). The ancestor pin the pass kept alive moved to evidence-gate-2 §ANCESTOR (`T1-pass-removed.md`). The
pass is recoverable from the v1.17.0 tag if a project with a long suite ever asks.

The 1.17.0 block is untouched. This entry corrects the 1.17.0 block's `background-pass` default line, "on unless
the config says off", which no longer holds: nothing reads the key. Six of its Known limits end with the
mechanism they described (the fixed width, the wait during a pass, memory under a pass, the pass told nothing,
VOID under a quota and the runner's behaviour under a pass). The rest are carried as they stood and were not
re-triaged here.

### Fewer cases pass or fail by the clock

The solo marker, the settle wait, VOID, the retry of a red suite and `--quiet` are deleted from the runner, the
booked shim, the gate's wrap and the resource reader (`T2-no-solo-void.md`; runner-width §NO-VOID and §NO-RETRY
were 17 red of 55). The suites that used them assert counts where they asserted seconds: hook-timeout,
bash-walls-egd and session-start (`T11-no-clock.md`). A census of 46 files lists 100 clock lines and 194 sleep
lines and names 27 deferred cases, each with its trigger and deterministic form (`clock-census.md`); shell-lint
§CLOCK holds every case file at or under its ledger.

Deleted because they had no deterministic form: hook-timeout a1, a2, b, c and g, the self-checks that timed one
`${v/…}`, `${v//…}` or awk operation against 2 s, and session-start 16.8 and 16.2, the advisory rows that
printed seconds. A count cannot see a single slow operation, and a clock is not evidence.

The converted rows found three walks in the shipped hooks that grew with their input in shell steps. All three
are fixed:

- `git-argv.sh` rebuilt an argument rest one word at a time. A 200 KB quote-dense command took 247 s, against
  the hook's 10 s registration, so the wall failed open. It now takes 20 s.
- The commit gate's later-`cd` scan walked every heredoc line. It now walks only the segments that can open a
  `cd` or end the scan, and its count is flat in the input.
- `session-start` forked once per predecessor roster, from a `$(printf '\t')` in a `while` condition.

One cost remains and is carried below.

### The decision brief and the doctrine

The decision skill's Altitude section opens on the act: reframe at a conceptual level in plain language, name the
one thing the options differ on as a contrast, cut detail before sentences, and only then write the four labels.
decision-skill §CLIMB pins it against five doctored copies. Three fresh headless sessions on the door-pool
scenario wrote briefs with no identifiers in the Goal or Options, and each Goal named live against stored; the
first rewrite failed that half of the live check and the second commit is the fix it found (`T24-brief-climbs.md`,
`T24-altitude-live.md`). The step doctrine now says Step 5 owes each row's evidence and Step 6 ends on the floor,
and the order of operations is pinned by render §DOCTRINE and §ORDER (`T13-doctrine.md`). The two standing reds
the first landings found, a refusal inventory missing two bullets and a close-out fixture line, are green
(`T25-standing-reds.md`).

### Fixes the review ordered

Findings of the whole-run reading were ruled fixed in this wave (D20, `critic-adversarial.md`). Each is a row, and
each row's record is named beside it.

- T31 (`T31-verify-gate.md`): the Verify gate no longer demands the floor keys at Step 5, because the judge at
  `current 7` does; from Step 7 the commit wall refuses a plan that claims a regression and carries no floor proof
  line; the doctrine row and the preflight refusal say the floor is demanded at Step 7; and the commit wall's
  jurisdiction `.git` check compares case-insensitively.
- T32 (`T32-floor-run-dirty.md`): `floor-run` refuses a dirty tree before it runs, naming the first five paths, so
  the first whole run is spent only on a clean tree; `help` lists `decline lift`, and the verb listing names
  `decline lift` and `proof-add inherited`.
- T33 (`T33-continuation-merge.md`): an existing `continuation.md` gains the inherited-debt lines and the hand-hold
  count, merged under their headings, never twice and never over the person's text.
- T34 (`T34-born-honors-move.md`): `task-add --born` admits a finding the person moved to fix, whatever its
  reader's rating, and refuses an unmoved finding outside the fix policy with the remedy, so the instruction the
  disposition verb prints for a moved finding is true.

### Known limits

Carried to the next release. The count of Known limits in this block is 12.

- Known limit: a suite whose worker dies by a signal makes `xargs` abandon the rest of the batch's launches.
  It was true of every non-solo suite before this release; the solo drain had hidden it for the one fixture that
  kills its worker, which now waits for its siblings (`T2-no-solo-void.md`).
- Known limit: the doctor's restart read costs 0.42 s on every tick, and its fix line is cut at 80 columns
  (`T5-row-reads.md`).
- Known limit: a quote-dense command of 200 KB still costs the bash wall 20 s under bash 3.2, past the hook's
  10 s registration, so it fails open. The cause is four reads of the whole command by one awk program, about
  3.3 s each, flat in input size, so no count row can see it. The fix reads the segments once per hook and is a
  design change for 1.19.0 (`T11-no-clock.md`). hook-timeout takes about 4.5 minutes.
- Known limit: close-out.test.sh line 2181 holds the same literal three-backtick print that line 2183 did, and
  is hidden from the refusal-inventory scan only because its pattern carries an unquoted `#`
  (`T25-standing-reds.md`).
- Known limit: the anchor index names only suites that declare a shaped anchor. Ten legacy calls remain: two in
  cross-gate-agreement whose text is the live version pin, and eight in framework that test the old helper.
  A fix row whose code file is in no index line owes a second whole run (`T23-legacy-anchors.md`).
- Known limit: `proof-add`, `waive` and `deliver` still read the head of a checkout, not the branch's ref. After
  the merge, with no checkout holding the branch, they refuse where the judge would answer. Ruled at D20 for
  the next wave (`T10-step-verb.md`, `critic-adversarial.md` finding 6).
- Known limit: `floor-run` starts the run in the working checkout, so an agent running it asks the gate as main
  unless that checkout carries a writer marker (`T10-step-verb.md`).
- Known limit: three orchestrator hand-holds of this run, the observed park of a solo suite, the parked shim processes the orchestrator ended and the ruling that deleted the solo marker (A-orch-9, A-orch-10 and A-orch-11 of this wave), are not in the hand-hold count, because the
  count is of lines the verbs wrote and no verb wrote them. They came from the installed 1.17.0 gate, which still
  read the solo marker this release deletes (`T12-hand-holds.md`).
- Known limit: a declared test runner for Jest and other suites in `Suites:` and `Lands-on:` (field report item 6)
  is not built. 1.19.0, unless the other project is waiting; any suite derivation built here keys on a declared
  suite, not a `.test.sh` suffix, so it widens without a rewrite.
- Known limit: `approve regression-2` waives the cover rule for the whole plan, with no bound on which commits or
  how many second whole runs it excuses. Ruled at D20 to carry (`critic-adversarial.md` finding 1).
- Known limit: the cover rule reads every path under `tests/` as non-code, so a change to the runner or the test
  framework is proved by its own row's suites alone and owes no second whole run. Ruled at D20 to carry
  (`critic-adversarial.md` finding 7).
- Known limit: the gate resumes a never-admitted request whose holder is dead under its old kind. Older than this
  release; ruled at D20 for the next wave (`critic-structure.md` finding 1).

## 1.17.0 — 2026-10-12

A landing now starts the full test pass itself, in the room the machine has spare, and the gate learns whose
suite a command is from the tree it starts in. Thirteen rows landed: the identity rule, one reader of busy,
the backstop that holds a ruling, every ask of the person owed and sent at least once, the three
field-report fixes for agents and for another project's layout, the background pass and the tick that reads
it, hot helpers that fork nothing, a shorter RC5 drive, and the decision skill at design altitude. The floor
was found by the pass itself: the first pass was red at 743a37c6, the second was green at c15a7e40 and
became the floor proof. Of the ten 1.16.0 Known limits the release was held to, seven are struck with a
record and three are carried with the sentence that says why. This is a minor release by the policy above:
the pass, the marker and the new verbs are new capability. `canonical_sdlc_version` stays 14.

**Migration.** None is required. Five behaviours changed that a script of yours may have leaned on, and one
field is named dead.

- A writer's tree carries its name. `spawn-worktree.sh create … --for <name>` writes
  `<git-dir>/bionic-agent`, and the gate reads it when no `BIONIC_GATE_AGENT` is set. A tree made by 1.16.0
  has none: a suite started in it asks as the main thread. `spawn-worktree.sh mark <tree> --for <name>`
  writes the marker of an existing linked tree and refuses the main checkout (`T2-identity-from-place.md`).
- No command is rewritten to carry a name. The 1.16.0 rewrite of a budgeted agent's script start, and of
  every command in bypass mode, to `export BIONIC_GATE_AGENT=<row>; <command>` is deleted; a command the
  claims do not read passes untouched in every mode (`T2-identity-from-place.md`).
- Each landing may start a background pass. It is on unless `.bionic/config.yaml` says `background-pass:
  off` or the plan says `regression: no`, and a project with neither a `floor:` command nor a `tests/run.sh`
  at the landed head gets none. With it off, a whole run holds the machine alone as at 1.16.0
  (`T9-pass.md`).
- `ruling-ack` is refused unless the caller is the ruling's own writer, alone in its call. The main thread
  and another writer are refused and the ruling stays unread (`T5-owed-asks.md`).
- `adopt` prints two new words, UNCONFIRMED and IDLE, and reads RUNNING only from evidence: a fresh answer
  that lists the agent as not idle, or transcript growth across two reads a cadence apart. LANDED needs the
  deliverable and the agent's report. The handoff prints `safe to exit:` and `safe to /clear:` lines
  (`T6-agents-true.md`).
- `impact-command:` in `.bionic/config.yaml` is dead. It has not been read since 1.14.1, which deleted the
  impact map; a project whose writers ran jest, or any runner that is not a `*.test.sh` file, still declares
  `Suites: none` with `Re-executes:` and `Lands-on: none`, and `ready` proves nothing for it. Accepting
  other suite files was asked for in the field report (item 6) and is not built here; this line only says
  the field is dead (`inbound/bionic-1.16.0-w1-feedback-20261011.md`).

What you will notice:

- **A suite started in a writer's tree asks as that writer, from any launcher, in every mode.** The gate
  reads the marker of the tree the ask is made in, and one `git rev-parse` per ask answers who asks, which
  project's roster applies and the request's tree. Both carries are deleted, with `_bsg_carry`,
  `_bsg_stage_carry` and `_bsg_bypass`. gate M.1 to M.9 were red on the unchanged code
  (`T2-red-gate-spawn.log`) and are green (`T2-green1.log`); bash-walls §CARRY-EVERY runs each row once per
  permission mode (`T2-red-walls.log`). The walk ran an off-budget suite from a marked tree through a
  foreign launcher and it was refused, exit 75, nothing run; the same suite from the main checkout ran
  (`T18-walk.md` section 1). Record: `T2-identity-from-place.md`.
- **One reader of busy.** Under a CPU quota the settle, the void check and the pressure ring now read the
  cgroup's own use, as the gate does; they read the host's load against the quota's cores. A cold ring waits
  one sample. Record: `T3-busy-one-reader.md`.
- **The backstop holds a ruling and pages once.** The tick's backstop reads a writer's rulings without
  marking them shown, lands nothing while one is unread, says `NOT-LANDED <row>` with the ids on every tick,
  and opens one owed item per ruling, closed where the ruling is read. At 1.16.0 `deliver`'s guard stamped
  the ruling shown when it refused, so the next tick landed over it. Record: `T4-backstop-pages.md`.
- **Every ask of the person is owed, and a notice is sent at least once.** The commit wall's question and
  matrix-row waiver refusals open `waive:` and `waive-row:` items; `waive-row` and `waive` close them and
  the question's `finding:` items; the texts of `owed.sh`, `notify.sh`, `card.sh`, `stop.sh` and
  `close-out.sh` say "at least once", because a send that times out late is sent again on the next Stop and
  the recipient may see it twice. `doctor.sh` names a topic in `cron.env` with no channel file: `nothing is
  sent`. Record: `T5-owed-asks.md`.
- **What bionic says about agents is true.** `adopt` judges liveness from evidence, the handoff says whether
  it is safe to exit or clear and reads live agents from the newest answer, and an ack or a human-ordered
  stop crosses sessions. Record: `T6-agents-true.md`.
- **The walls take another project's layout.** `ready` finds a `Lands-on:` suite under any directory of the
  landing tree, where it ran `tests/<name>` and stalled with exit 70, and the gate admits a suite run by
  path against the budget that recorded its file name. Record: `T7-another-layout.md`.
- **The gate admits a background pass into spare room.** A new request kind, `pass`, is asked once, ranked
  after all work, and skipped with no wait when the room under the share, less a reserve of 2 cores for a
  landing, is under 2 cores. A whole request that waits stops a pass that is running. Work and landings are
  admitted beside it. gate §PASS was red on the unchanged code, 25 rows (`T8-red-gate.log`), then green
  (`T8-green-gate.log`), with a hand whole run holding the machine alone as before (slots Q1, Q2;
  `T8-green-slots.log`). Record: `T8-pass-admission.md`.
- **A landing starts the pass, and the tick reads it.** After a landing `ready` prints `pass: started at
  <head> pid=<pid> log=<log>` and runs the project's regression at the landed head in a tree of its own, one
  pass per branch. A red pass is one tick note naming its suites and head and opens nothing for the person;
  a green pass writes the floor proof for that head, and a pass is the floor like a hand whole run. The
  second-run rule (`approve regression-2`) still governs a hand run. Record: `T9-pass.md`; measured in the
  passes below.
- **The hot helpers fork nothing.** `_wt_field`, `line_field` (three copies, now one body), `clean`,
  `parse_seconds`, `verdict_row`'s trim, `frontmatter_get`, `units_field`, `_eg_row_for_worktree`,
  `is_placeholder_value` and `_eg_body` do their text work in bash 3.2 builtins. A fuzz of old against new
  on both bashes and both locales found 0 differences in 46,024 cases; every helper has a mutant that an
  existing pin catches, and two pins were added where none did. `_git_argv_expand_at` was left. The profile
  that named them is `fork-profile.md` (T10). Records: `T11-fork-free.md`, `fork-profile.md`.
- **RC5's drive is shorter in the suite's own copy.** dispatch-preflight-4 §RECORDER shortens the deadline
  in the copy of the hook it already runs. The shipped constant is byte-identical. Record:
  `T12-rc5-copy.md`.
- **The decision skill frames at design altitude.** The heading is `**D<n> · Step <s>**`, numbered in one
  sequence; the Goal is one sentence; small decisions may share a turn and a momentous one goes alone; the
  skill names concepts, not mechanisms, and carries three worked pairs. The skill grew 4,221 to 9,352 bytes
  under a 10,000-byte cap, and the loaded doctrine ended 2 bytes smaller (`T1-decision-altitude.md`). Run
  live on the fixture of this wave's own D5, both sessions under the shipped skill wrote a Goal and Options
  with 0 backticks, paths, row and criterion names; the control under the old skill wrote 28 backticks, 3
  paths, 4 row names. The shipped skill's first worked pair is that same decision, so the held-out decision
  (one sample per arm) is the fairer reading: 0 against 18 backticks and 2 criterion names
  (`altitude-live.md`).
- **The evidence gaps are closed.** This run's own D1 to D3 are the live Step-1 interview under the decision
  skill (`interview-live.md`). Wave-33's AC-9.3 now names its static re-check, and no eval of either wave
  names a release-check section that does not exist. Wave-33's AC-2.3 is amended: the Patrol's non-GATE
  NOTIFY lines are the orchestrator's to act on and open no owed item (`T15-evidence-gaps.md`).
- **Two stale mutation anchors were re-anchored, and nothing else moved.** landing-line (r6em-pre) and
  (r6em) after T4 moved the launch-row read into `line_row_writer` (`T25-r6em-anchor.md`); runner-roster
  11.15, 11.18 and 11.19 and spawn-worktree (up3-pre) and (up3) after T9 and T4 re-spelled the lines they
  mutate (`T26-pass-reds.md`). The first pass found them one landing after they landed, which is what it
  is for.

- **The review's fixes.** A `Lands-on:` suite declared at a path is run at exactly that path, never a
  same-named `tests/<name>` (`T27-declared-path.md`; the critic's S2). A writer dispatched into a tree a row
  already recorded re-marks it for the new name, so it asks the gate as itself (`T28-remark.md`). A dispatch after a
  handoff was written marks the handoff itself stale: its safe-to-exit lines name the later dispatch
  (`T29-handoff-stale.md`).

### The floor, the passes and the walk

The floor is the background pass at c15a7e40: 92 gating suites passed and 0 failed in 3,728 s of wall at
width 2, with 7,333 s of work (`pass-c15a7e40de6c.log:112`), and the three suites a pass marks VOID
(bash-walls-egd, hook-timeout and session-start, which a pass runs unsettled) passed in one `--only` run, 3
of 3 (`T13-floor.md`, `T13-void-solo.log`). The first pass, at 743a37c6, failed 2 of 92: runner-roster and
spawn-worktree, both stale mutation anchors (`pass-743a37c6f56f.log:926`, `T26-pass-reds.md`).

**The passes, measured on this run** (`T16-pass-measure.md`). Both passes ran at width 2, fixed at their ask
and never widened, and each took about 62 minutes (3,726 s and 3,730 s). They sat on the critical path: each
began after the last code row, when nothing was left to run beside it, and with the red fix they were 28% of
a wall of about 573 minutes (the person's Steps 0 to 3, 33%; the build, 35%; the floor's read, 3%). Four
asks were made while a pass ran, all from the walk's scratch project, and the longest wait was 5 s. Live
load decided it, load of which the pass's own cores were part; the pass's promise did not. So "never makes a
writer or a landing wait" holds for the promise and misses by 5 s through live load; no writer of this run
asked during a pass. Memory at width 2 stayed at 43 to 46% of 8 GiB at the sampled moments, and widths 3 to
5 never ran. Landings took 149.5 minutes over 13 rows against wave-33's 226.4 over 27, and the gate wait was
13.0% of landing time against 20.7% (`T16-pass-measure.md`, addendum).

The walk drove the installed build on scratch projects: a marked tree and a foreign launcher, a ruling held
at the backstop, the owed ledger through a stubbed channel, and a landing that started a pass. Four of its
five steps passed (the third on the branch with no notification channel, where nothing could be delivered).
Step 4 was partial: both landings printed the pass line and started the pass detached, and the gate skipped
both for lack of room beside this repository's own pass, so no scratch pass ran and no tick read its result;
the tick's reading of a pass is shown on this run itself, which read the red pass and the green one
(`T18-walk.md`, `walk.md`).

### The tune numbers

Each tune row's measurement before and after, on this machine (8 cores), at load 1.4 to 1.8, the before side
being T10's code re-run beside the after code. T10's profile set each row's recoverable share as its target
(the tick 54%, the commit-path hook 37%, ready under 15%); the tick and the hook fell by less, and the
numbers are the record. A tune target never blocks a wave.

| measure | before | after | logs |
|---|---|---|---|
| wall hook on `git commit` (T11) | 0.79 s, 515 forks | 0.62 s (−22%), 289 forks | `T17-tune-after.md`, `fork-profile/after-c15a7e40/measure.log` |
| wall hook on `ls` (T11) | 0.08 s, 30 forks | 0.08 s, 30 forks | the same |
| Patrol tick (T11) | 3.11 s, 3,181 forks | 1.83 s (−41%), 1,104 forks | the same |
| `ready` on a fixture landing (T11) | 4.12 s, 437 forks | 4.07 s (−1%), 402 forks | `fork-profile/after-c15a7e40/measure-ready.log` |
| RC5's drive (T12) | 24 s | 11 s | `T12-red.log:962`, `T12-mutant.log:969` |
| dispatch-preflight-4, section-stamp span (T12) | 810 s at width 7 | 392 s at width 2 (−52%) | `wave-33-workhorse/regression-1aacdc03-progress.tsv`, `pass-c15a7e40/main-cmd-2.log.progress.tsv` |
| the whole run | 2,037 s wall, 13,019 s work, width 7 (1aacdc03) | 3,728 s wall, 7,333 s work, width 2 (c15a7e40) | `wave-33-workhorse/regression-1aacdc03.log:106`, `pass-c15a7e40de6c.log:112` |

The tick's own numbers, 5.03 s to 2.98 s, were T11's, taken at higher load (`T11-fork-free.md`); the table
carries the interleaved re-measure. The dispatch-preflight-4 drop is mostly width, not code: the 40 suites
that took 60 s or more before all fell to 0.46 to 0.89 of their span, with a median of 0.58, and
dispatch-preflight-4's 0.48 is at the low end of that band. Work fell 44% but the wall rose 83%, because the
only after-run is the pass at width 2; a width-7 after-wall does not exist, since the dispatch wall refuses
a hand run on a head the pass already proved. The 900 s target for a whole run is missed (limit 10 below).

### The assertion account

Expected values changed by ordered behaviour changes, each listed old to new in its record. No assertion was
deleted, loosened or skipped, and no timing bound was raised.

| record | what changed |
|---|---|
| `T1-decision-altitude.md` | decision-skill 6 ("one decision per interview turn") now pins the batching rule; 19's size cap 5,000 to 10,000 bytes; 26 follows the core's new sentence |
| `T2-identity-from-place.md` | the carry rows (bash-walls SB.2c, SB.2d, SB.3b, SB.5c, SB.10, CE.1c, CE.2, CE.4c, CE.7 to CE.7d; cmd-class AC-16 and AC-24; background-suite-guard B1g2, B1g3, W4a; hook-latency 11a) now pin no rewrite; CE.7c inverts: the residual is a suite started outside the writer's tree |
| `T5-owed-asks.md` | bash-walls W15.9 (a writer's `ruling-ack` admitted) is now W15.9f with the precondition W15.9 and the refusals W15.9a to W15.9e; doctor's notify row names the notify item |
| `T6-agents-true.md` | session-poker §8: a fresh progress file or transcript with no confirmation reads UNCONFIRMED, not RUNNING (four pins); LANDED needs the report |
| `T11-fork-free.md` | cross-gate-agreement §O's mutation needle follows the rewritten `line_field` body |
| `T25-r6em-anchor.md`, `T26-pass-reds.md` | the mutation anchors of landing-line r6em, runner-roster 11.15 to 11.19 and spawn-worktree up3 follow the lines T4 and T9 moved; every expected value unchanged |
| `T3-busy-one-reader.md`, `T4-backstop-pages.md`, `T7-another-layout.md`, `T8-pass-admission.md`, `T9-pass.md`, `T12-rc5-copy.md` | new rows only |

**Records of the decisions.** ADR-053, background work takes only spare capacity, is Accepted. ADR-052 is
read against this run: of its five consequences, one held, three were amended and one was refuted (the marks
are in the ADR).

### The strike list of ten

Chris Lehman fixed the release criterion at D1: the ten 1.16.0 Known limits below, each struck with its
proof or carried with the sentence that says why. Each is numbered as the requirements number it. Seven are
struck (2 to 8); three are carried (1, 9, 10). The count of the others is reported, never a target.

Known limits, carried to the next release. The count is the `- Known limit` bullets that are not struck:
23 here, against 20 in the 1.16.0 block (13 carried from it: the ten that were not on the list, as
they stood, and three of the ten, restated; 10 new). No 1.16.0 bullet vanished: each is struck below or
carried here:

- Known limit: the 1.13.0 limits stand as written there, as triaged in `limits-1.13.0-triage.md`: 66 still
  true, 5 closed (32, 33, 46, 49, 60), none fixed. Sixty-three are carried by the next wave's charter;
  36 and 37 sit in `ideas/wave-run-scorecard-charter.md` and 70 in `ideas/wave-roster-lifecycle.md`.
- Known limit: the auditor is not pushed the severity scale, so its `result` follows its verdicts, not the
  scale; readers holding a code question, and the exam's readers, grade by the scale (Known limit 71 of
  1.13.0, restated).
- Known limit: an evidence verdict's `result` moves with rigor (Known limit 74 of 1.13.0, restated). At
  `single` the critic holds `evidence` with the severity scale, and a REFUTED rated S3 or S4 registers
  `flag`. At `double` the auditor holds it without the scale, so the same REFUTED registers `fail`.
- Known limit: the tick does not name a starved queue and does not require an answer per held row. A held
  row is answered by `task-set`, `task-split` or `decline --on`.
- Known limit: a dead session's roster is pruned, so a whole run it launched stops counting toward the
  second-run rule. The durable twin is the `proved:` line of kind `floor` for a green run.
- (9) Known limit, carried: a writer's suite asks the gate per suite, and a hand-started whole run is
  promised the width and holds the machine alone, so a writer's ask waits behind it on a machine with no
  room beside it. Carried because it was not measured behind a hand whole run. The background run the 1.16.0
  limit asked for is built as a pass that takes only spare room, and measured behind a pass the longest wait
  of any ask was 5 s (`T16-pass-measure.md` section 2).
- (10) Known limit, carried: the 15-minute target for a whole run is missed. The only after-wall is the
  green pass's, 3,728 s at width 2 with 7,333 s of work against the 1aacdc03 run's 2,037 s and 13,019 s at
  width 7 (`pass-c15a7e40de6c.log:112`, `T17-tune-after.md`). Carried because no width-7 after-wall exists,
  the dispatch wall refusing a hand run on a proved head, and the work alone puts a width-7 wall at 1,048 s
  or more with perfect packing, at least 148 s over the 900 s target.
- Known limit: Linux was not used. The cgroup quota read, the `cksum` project key (assumed CRC from its
  documentation), `set -m` in the suite primitive, and `cmd_case_blind`, `real_path` and the case folding of
  command paths were run on macOS only. Their case-exact and quota arms are proved by planted probes, not by
  a Linux host (`T1-typical-cost.md`, `T2-suite-primitive.md`, `T3-budget-at-ask.md`).
- (1) Known limit, carried: a suite started outside the writer's own tree asks as main. The gate learns who
  asks from the tree the ask is made in, so a suite a writer starts in its own tree asks as that writer from
  any launcher in any mode, and no command is rewritten (gate M.1 to M.9, bash-walls CE.1 to CE.7c;
  `T2-red-gate-spawn.log`, `T2-green1.log`, `T2-red-walls.log`; `T18-walk.md` section 1). Carried because
  identity comes from the place a command starts in: a writer that starts a suite in the main checkout is,
  to the gate, the main thread (`T2-identity-from-place.md`).
- Known limit: `bash TESTS/RUN.SH`, and a link to the runner not named `run.sh`, exit 2 for everyone with
  nothing run: the interpreter seam re-runs any script whose basename is not `run.sh`, and the runner
  rejects the paths it is handed. That is the safe direction, pinned by gate.test.sh CA.8
  (`T3-budget-at-ask.md`).
- Known limit: the dispatch wall does not refuse a nested dispatch. A dispatched writer dispatched four
  read-only researchers of its own and nothing refused it (`assumptions.md` A-orch-46). Next wave.
- Known limit: a whole run's width after a short wait may lag. The ring medians over 300 s, so a wait shorter
  than about 150 s can still read busy samples. The fixture rewrites the ring; a live short wait was not
  measured (`T5-width-after-grant.md`, `assumptions.md` A-T5-4).
- Known limit: two suites backgrounded from one script share one gate admission, because the holder is the
  script's `$$`. Two `gate_ask`s from sibling subshells both returned request 1; as separate processes they
  returned 1 and 2 (`walk.md` sections 6 and 8).
- Known limit, new: a background pass is fixed at the width the machine had room for at its ask and never
  widens as the machine goes idle. Both passes of this run ran at width 2 for about 62 minutes, began after
  the last code row and, with the red fix, were 28% of the wall (`T16-pass-measure.md` section 4). Until a
  pass can widen, expect the pass rather than the build to bound the wall.
- Known limit, new: "never makes a writer or a landing wait" holds for the pass's promise and misses through
  live load. The longest wait during a pass was 5 s, a scratch writer's work ask decided by live load of
  which the pass's own cores were part; no writer of this run asked during a pass (`T16-pass-measure.md`
  section 2).
- Known limit, new: memory under a pass was sampled at six moments at width 2 (43 to 46% of 8 GiB); widths 3
  to 5 never ran and the peak between samples is not recorded (`unverified`; `T16-pass-measure.md` section
  3).
- Known limit, new: no notification channel exists on the machine this run ran on (`doctor` reports it; the
  channel file is absent), so no owed send of this run reached the person. Every send in the records went to
  a stubbed `curl`; a delivery to a real service was not seen (`unverified`; `T18-walk.md`,
  `T5-owed-asks.md`).
- Known limit, new: `tests/timing.tsv` is an order key, not a forecast. It is rewritten from the green pass,
  which writes no runner timing, so each suite's seconds are its first-to-last section-stamp span: a lower
  bound, taken at width 2 beside other work (`timing-c15a7e40.tsv`, `T17-tune-after.md`).
- Known limit, new: under a cgroup quota a highly parallel solo suite may read as disturbed and come back
  VOID. The void check models the run's own share as the one-minute load's decay and reads the cgroup's rate
  over a longer interval; no test covers it (`unverified`; `T3-busy-one-reader.md`).
- Known limit, new: the runner's behaviour under a pass admission, its width from the promise and its solo
  suites marked VOID, has no pinned test row. It is shown by a scratch run and by both passes
  (`T9-runsh-pass.log`, `pass-c15a7e40de6c.log`, three VOID).

- Known limit, new: a background pass that the gate skips, or that a whole-machine ask stops, is told
  nothing after `ready` printed `pass: started`; the tick reads a skipped or stopped pass and says nothing,
  so after the last landing no pass may come and nothing says so (`critic-adversarial.md` finding 2,
  deferred by Chris Lehman at D26).
- Known limit, new: an ask with no agent name that ends on the lineage or resume path makes one more `git`
  call than in 1.16.0; a typical ask costs the same (`T2-identity-from-place.md` A-T2-4; waived at D25).
- Known limit, new: a re-dispatch re-marks the tree its plan row's `worktree` cell names, so a row given a
  fresh tree while its cell still names the old one re-marks the old tree too (`T28-remark.md`).

Known limits, struck:

- (2) Known limit, struck: under a cgroup CPU quota the settle wait, the void check and the pressure rung
  that sets a whole run's width read the host's load against the quota's cores. They now read the cgroup's
  own CPU use through one reader beside the gate's, so an idle container on a busy host settles and keeps
  its width, and a busy container still reads busy. resources BUSY.17 to BUSY.27 were red on the unchanged
  code, 373 of 379 passed (`T3-red-resources.log`), then green (`T3-green-resources.log`), and each reader
  has a mutant that goes red (`T3-mutant-settle-host.log`, `T3-mutant-ring-host.log`,
  `T3-mutant-cold-calm.log`). Proved with a planted cgroup root, not on a Linux host: the Linux bullet above
  stands (`T3-busy-one-reader.md`).
- (3) Known limit, struck: the tick's backstop `deliver` against an unread ruling was untested, and driven
  it landed the row over the ruling. The backstop now refuses without marking, names the ids, holds on every
  tick and opens one owed item. session-poker-4 DR-5 to DR-6h and inbox g6 to g8 and §ROOT, red then green
  (`T4-red-session-poker-4.log`, `T4-green-session-poker-4.log`, `T4-red-inbox.log`, `T4-green-inbox.log`),
  two mutants (`T4-mutant-marking.log`, `T4-mutant-closers.log`), and the walk: tick 1 printed NOT-LANDED
  and the row stayed active (`T18-walk.md` section 2; `T4-backstop-pages.md`).
- (4) Known limit, struck: two asks of the person opened no owed item, and waiving a question left its
  `finding:` items open. The commit wall's question and matrix-row waiver refusals now open `waive:` and
  `waive-row:` items from the hook that calls the wall, `waive-row` and `waive` close them, and `waive`
  closes the question's `finding:` items. notify §ASKS and bash-walls, red then green (`T5-red-notify.log`,
  `T5-green-notify.log`, `T5-red-bash-walls.log`, `T5-green-bash-walls.log`), a mutant per opener and closer
  (`T5-owed-asks.md`).
- (5) Known limit, struck: `ruling-ack` run with no agent identity acknowledged a writer's ruling. The wall
  refuses it unless the caller is the ruling's writer, alone in its call; the ruling stays unread.
  bash-walls W15.9 to W15.9f (`T5-red-bash-walls.log`, `T5-green-bash-walls.log`; `T5-owed-asks.md`).
- (6) Known limit, struck: the RC5 deadline had no knob, so each drive slept 24 s. dispatch-preflight-4
  §RECORDER now shortens it in the copy of the hook the suite already runs, 22 to 8 s, and the shipped
  constant is byte-identical, so no production surface gained a knob. RC5's drive took 24 s and now takes 11
  s; the planted overrun still fails (`T12-red.log`, `T12-green.log`, `T12-mutant.log`; `T12-rc5-copy.md`).
- (7) Known limit, struck: slots K6.1, K6.3 and K6.5 stood red under the installed 1.15.0 `line.sh`. This
  run landed under the installed 1.16.0, and slots was green at T8's landing through `ready`
  (`landing-proofs.log:60`) and in both passes (`pass-743a37c6f56f.log:578`, `pass-c15a7e40de6c.log:95`).
- (8) Known limit, struck: `tests/timing.tsv` held the seconds of one whole run, at 88b0f1ec. It is
  rewritten from the green pass at c15a7e40: 95 rows, the same suites, a header naming the head
  (`timing-c15a7e40.tsv`, `T17-tune-after.md`). What the new seconds are is the new limit above.

## 1.16.0 — 2026-10-11

The gate stops forecasting, the plan lands itself, and the person is told. Eleven decisions are built, and
the debt the last three waves left is burned. The gate now assumes one core a command and remembers only
how long a command took. A suite at a landing keeps its traps, its store and its admission. The suite
budget is enforced where a suite starts. A row delivers its own record, a ruling reaches a writer in the
call after it is given, and what the person owes is kept in one ledger and sent once. A finding is an
identity, and a fix closes it. Every decision put to the user takes one shape, through one skill. This is a
minor release by the policy above: the new verbs, the ledger, the sender and the skill are new capability.
`canonical_sdlc_version` stays 14.

**Migration.** None is required. Five behaviours changed that a script of yours may have leaned on.

- The gate's cost files. A 1.15.0 store holds `cost/<key>` files of four-field lines, some ending `:whole`.
  The gate now writes `cost/<project>%<key>` files of `<seconds>:<epoch>` lines and keeps three. It reads
  an old unkeyed file for its seconds only, when the key has no keyed file, and never writes one. Nothing
  needs doing, and an old file may be deleted (`T1-typical-cost.md`).
- `setup.sh --only=` and `remove.sh --only=` with an empty value are refused with exit 2, as a bare
  `--only` is. At 1.15.0 `remove.sh --only=` ran the whole pass (`T4-empty-flag.md`).
- `session-poker.sh decline --on <path>` is refused and records nothing; a decline names a row. The refusal
  prints the call that succeeds (`T7-verbs.md`).
- A wave that shipped no ADR must say `adrs: none` in its plan or spec, or `close-out.sh` refuses and names
  the gap (`T8-close-out.md`).
- A budgeted agent's call that starts a script is rewritten to `export BIONIC_GATE_AGENT=<its row>; <the
  command>`, so a runner inside the script asks the gate as that agent (`T3-budget-at-ask.md`). When the
  session runs in bypass mode, every command of a budgeted agent is rewritten the same way
  (`T36-carry.md`).

What you will notice:

- **The gate promises one core a command.** A command that declares no width is promised 1 core, a whole run
  is promised the width, and no cores or memory are read from any recorded run. The cost the gate remembers
  is how long a command took, kept per project: a worktree shares its repository's durations. The landing's
  time limit reads those durations from the landing tree. The cores a process may use are bounded by the
  host's cgroup CPU quota where one is set. Two new commands on a machine with room now run side by side,
  where at 1.15.0 the second waited on a promise taken from an unrelated run. Record:
  `T1-typical-cost.md`.
- **A whole run reads its width after its admission is granted.** The run that waited behind a busy machine
  now spreads over the quiet machine it was admitted to, and the `Wall:` line carries that width. Record:
  `T5-width-after-grant.md`.
- **A suite at a landing keeps its traps, its store and its admission.** `ready` starts the runner and the
  suite as jobs of their own through one plugin library, so INT and QUIT start at their defaults, the gate
  store is not the suite's, and the suite's `BIONIC_GATE_ADMIT` is the landing's own admission. A standing
  red now records `cause=environment` or `cause=code` and the run that disagrees with it, and the floor
  judge does not count an environment red. Record: `T2-suite-primitive.md`.
- **The suite budget is enforced where a suite starts.** An agent's off-budget suite, or a whole run without
  `run.sh` on its row, is refused at the gate's ask: exit 75, one line, nothing filed, and `tests/run.sh`
  reports it as `REFUSED`. A script that runs a suite is read and admitted, and the `unverified script`
  refusal is retired. Links to the runner or a suite are resolved before they are compared, and the
  comparison folds case where the filesystem folds it. Record: `T3-budget-at-ask.md`.
- **An empty `--only=` is refused.** In `setup.sh` and `remove.sh`, with the bare flag's own message. Record:
  `T4-empty-flag.md`.
- **Every row lands itself.** A record row's last act is `session-poker.sh deliver <row>`: it checks the
  row's artifact (and a review row's registered reading) and lands the row at the working head with the
  artifact in its ledger line. The tick lands a finished row whose agent ended without delivering, and
  reports one whose artifact is absent. A landing replaces the `pending dispatch` lead, where it appended.
  Record: `T6-deliver.md`.
- **The orchestrator's hand edits have verbs.** `matrix-set`, `waive-row` (held to the user's typed words),
  `step-field 5 walk-artifact`, `tasks-prose`, many-row `task-set`, `epic-row` and `continuation-fill`. Every
  plan-verb refusal prints `poker: next call:` with the call that succeeds. Record: `T7-verbs.md`.
- **`brief <row>` renders a dispatch brief from its plan row** and the shipped scaffold into
  `record/<wave>/briefs/<row>.md`; the dispatch preflight accepts it. Record: `T9-brief.md`.
- **Close-out writes the lines it checks.** It inserts the Step-8 line and the walk pointer when they are
  absent, writes the epic row and the continuation whole, and prints the five marks only a person can fill.
  Record: `T8-close-out.md`.
- **A ruling reaches a writer in its next call and is held at the commit.** `rule <writer> '<text>'`
  records it; a hook on every tool result pushes it to that writer once; `ruling-ack <id>` acknowledges it.
  A writer's `git commit` and `ready` are refused, carrying the ruling, until it is shown. The hook's fast
  path forks nothing. Whether the pushed text reaches a teammate running in the same process was not
  measured, and no live session was driven (`unverified`); the guard does not depend on it. Records:
  `T10-rulings.md`, `walk.md` section 2.
- **What the person owes is one ledger, and one sender sends it.** Approvals, gate acts and a delivery are
  items in `.bionic/tmp/owed-<session>.state`; each is sent once through the channel `notify.sh` reads, and
  closed by the act that answers it. With no channel declared, nothing is written outside the ledger.
  `setup.sh` offers the channel (`<claude home>/bionic/notify`, with one test notification), `doctor.sh`
  reports it read-only, `close-out.sh` sends the delivery once, and `remove.sh` takes the file out. Every send in the records went to a stubbed `curl`; a delivery to a real service was not seen (`unverified`). Records: `T11-owed-notify.md`,
  `T12-setup-doctor.md`, `T15-code-debt.md`, `walk.md` sections 5 and 7.
- **A finding is an identity, and a fix closes it.** `task-add --born <record>#<n>` names the findings a row
  answers; a question's reading drops a finding once its fix row has landed green, and an open S1 or S2
  keeps it failing. `session-poker.sh disposition` lists every finding with its rating, state and the
  ruling it needs, and records the person's `fix` or `defer`. "Fixed" means landed green, not that the fix's
  own RED was read. Record: `T13-findings.md`.
- **One skill shapes every decision put to the user.** `/bionic:decision` takes Goal, Options,
  Recommendation, Significance and a last reply line, with the forms and the altitude the skill states. The
  core gains one paragraph and the loaded doctrine ends 448 bytes smaller than it began. The first live
  check failed: two sessions answered in free prose (`T19-decision-live.md`). `session-start.sh` now
  prints one standing line to every session and the skill's description names the which-option case; two
  of two live sessions then answered in the shape. The two changes landed together, so the live runs do not
  say which one did the work (`T27-decision-reach.md`). Records: `T14-decision.md`, `T16-doctrine-debt.md`.
- **The doctrine debt is burned and the axis is a question.** The four doctrine debt pairs are one site or a
  pinned agreement, and the readers' `user-facing` axis is asked as "will a user experience it, including
  its consequence? yes or no". Record: `T16-doctrine-debt.md`.
- **The code debt is burned, and the walls are fixed where the wave found them.** `bionic_trunc` walks a
  character once, the bounded wait is one library (`tests/lib/wait.sh`), the regression setting has one
  reader (`plan_regression`), and `units_unlined` is deleted. A subagent may not call `rule`, `matrix-set`,
  `waive-row`, `tasks-prose`, `epic-row`, `continuation-fill` or `disposition`, and `deliver` is only for
  the row its caller's roster names. The doctrine-growth wall measures a merge in a row's tree against
  `MERGE_HEAD`, so a row is not charged for growth another row already landed. All nine ledgered debt lines
  are burned (`debt.md`). Record: `T15-code-debt.md`.
- **The record is made true.** The epic plan's shipped and planned tables match the waves' own records, and
  each of the 71 Known limits of 1.13.0 is read against the code: 66 still true, 5 closed, none fixed.
  Record: `T17-record.md`, `limits-1.13.0-triage.md`.
- **slots' wait rows keep testing a wait under one core a command.** B2 and K5 make the second command wait
  with a live busy reading of 7.0 cores; every expected value is unchanged. Record: `T28-slots.md`.
- **A container with a CPU limit on a busy host has room.** Where a cgroup CPU quota bounds the cores, the
  gate counted the container's cores but read the host's load average, so a 2-CPU container on a 64-core
  host at load 10 reported no room with nothing admitted, waiting or owed. It now reads the container's own
  CPU use from its cgroup (`cpu.stat`, or `cpuacct` on cgroup v1), and an unreadable file reads 0, never
  full. A host with no quota behaves as before. The container path was proved with a planted cgroup root, not
  on a Linux host (`unverified`; see the Linux limit below). Record: `T33-container.md`.
- **`deliver` refuses while the writer has a ruling unread.** A row's delivery now takes the same look the
  commit and `ready` take: an unread ruling for the row's writer is shown, stamped, and the call exits 2
  with the ruling ids in the refusal. The next `deliver` lands the row. Record: `T34-guards.md`.
- **A failed notification is retried.** When the channel fails, the owed item stays unsent and the next Stop
  sends it, where an earlier build of this release marked it sent and lost it. A caller killed mid-send
  leaves the mark, so an item is still never sent twice. Record: `T34-guards.md`.
- **A named approval or a waiver the person must give opens an owed item.** A row waiting on `approval:<name>`,
  at the tick and at the dispatch wall, opens `approve:<name>`, and a failing review question opens
  `waive:<question>`; the `approve` and `waive` verbs close them, and the person is sent each once. Record:
  `T35-owed-sources.md`.
- **In bypass mode a budgeted agent's run from any launcher is held to its budget.** The agent's name now
  rides on every command it runs, so a suite started through awk, python, node or `source` asks the gate as
  that agent and is refused at the ask when it is off budget. Outside bypass mode only a script start
  carries the name, because Claude Code checks permission rules against the rewritten command (see the
  restated limit below). Record: `T36-carry.md`.

### The floor and the walk

The whole run at 8832e4e6, the head with every build row on it, passed 87 suites and failed 8 of 95, in 1,979
s of wall at width 7 (`regression.md`, `regression-8832e4e6.log`). The log has no `waits for its turn`
line. The eight were pins that later rows had moved, one size cap and one expected stdout: mutation anchors
that no longer matched `proof.sh` or `run.sh` (bash-walls-egd, session-poker-3 63e0c and 63e10, runner-roster
OA.14), two private copies in `gate.test.sh` and `cmd-class.test.sh` (seam-resolution, cross-gate-agreement
S17), session-poker-3 69e4 (a verb list that lacked the three verbs T7 added; the log filed it under
session-poker-4), execution-recorder PC-b0 (the structure checks file was 5,110 bytes against its 5,000 cap, a
real defect), hook-adoption (the standing decision line now reaches a session with a malformed or empty
id, so those two rows expect that line alone), and session-poker-4 MP-m2. Fix row T29 changed test files only:
it moved each anchor to the shipped line with its mutant still biting, took the private copies to the shared
helpers, and put the three verbs in the list (`T29-pins.md`). Fix row T30 cut three repeated clauses from
the structure checks, 5,110 to 4,959 bytes with every check kept, changed the two session-start rows, and
found MP-m2's premise wrong: the refusal already built its number from the constant, and the grep had
matched a comment, which it reworded (`T30-floor.md`). Each suite was green through the door at its row's
landing. Four review fix rows, T33 to T36, landed after that run; each had its own suites green through
the door at its landing (`T33-container.md`, `T34-guards.md`, `T35-owed-sources.md`, `T36-carry.md`). No
whole run cited here was taken after them.

The walk drove the wave head's own verbs, hooks and libraries on a scratch world: the brief, a ruling pushed
and held at the commit, `deliver`, `matrix-set` and `waive-row`, the owed ledger through a stubbed channel,
two unfamiliar commands at the gate, and `setup.sh --only`, `--list` and the notify item (`walk.md`). It drove each verb to the result its record states. Its section 8 lists what it noticed; three notes became Known limits below, and the
smaller ones (a brief whose two artifact lines use different roots, raw epoch seconds in `rulings`, four
`matrix-set` refusals that name the problem and print no call, a one-item setup run that truncates the path
it declared) change no decision and are not listed again.

**The assertion account.** Expected values changed by ordered behaviour changes, each in its record's table,
and one set of rows was deleted with the mechanism it tested.

| record | what changed |
|---|---|
| `T1-typical-cost.md` | the expected values in its table moved to the one-core and durations-only rules; nine rows (D.17, D.18, CO.4 to CO.8, I.8, I.9) were deleted with the peak sampling, the cores-over-machine test and the idle-gate clause they tested; seven suites were given room the gate no longer rations, with expected values unchanged |
| `T3-budget-at-ask.md` | the `unverified script` refusals became admitted `script` claims (SB.2, SB.3, SB.5, §SCRIPT-TEXT); B15f now pins the case-blind refusal and keeps the case-exact answer beside it |
| `T7-verbs.md` | session-poker-2 16d6 to 16d8 pin the refusal of `decline --on` a file |
| `T8-close-out.md` | 86.2a/b and REG-1 pin a refusal and a derived sentence where they pinned a `<fill:` mark; 4k to 4n changed their fixture and kept their expected values |
| `T13-findings.md`, `T28-slots.md`, `T4-empty-flag.md` | new rows only, or fixtures only; expected values unchanged |
| `T34-guards.md` | notify A5e asserted that a failed send was not retried (3 calls); it now asserts the retry (4), with A5f to A5j and K1 to K3 beside it |
| `T33-container.md`, `T36-carry.md` | gate H.10's mutation anchor follows the line it mutates; cmd-class AC-24 (twice) and AC-16 now assert the carried command exactly, with stderr empty and stdout only the rewrite |

Known limits, carried to the next release. The count is the `- Known limit` bullets that are not struck: 20 here, against 18 carried in the 1.15.0 block (its 19th bullet was struck). The block stood at 17 before the four review fix rows; those rows and the critic's re-read of them left three more limits that a user of any project can meet, and they are counted. The count does not fall below 1.15.0's:

- Known limit: the 1.13.0 limits stand as written there, as triaged in `limits-1.13.0-triage.md`: 66 still
  true, 5 closed (32, 33, 46, 49, 60), none fixed. Sixty-three are carried by the next wave's charter;
  36 and 37 sit in `ideas/wave-run-scorecard-charter.md` and 70 in `ideas/wave-roster-lifecycle.md`.
- Known limit: the auditor is not pushed the severity scale, so its `result` follows its verdicts, not the
  scale; readers holding a code question, and the exam's readers, grade by the scale (Known limit 71 of
  1.13.0, restated).
- Known limit: an evidence verdict's `result` moves with rigor (Known limit 74 of 1.13.0, restated). At
  `single` the critic holds `evidence` with the severity scale, and a REFUTED rated S3 or S4 registers
  `flag`. At `double` the auditor holds it without the scale, so the same REFUTED registers `fail`.
- Known limit: the tick does not name a starved queue and does not require an answer per held row. A held
  row is answered by `task-set`, `task-split` or `decline --on`.
- Known limit: a dead session's roster is pruned, so a whole run it launched stops counting toward the
  second-run rule. The durable twin is the `proved:` line of kind `floor` for a green run.
- Known limit: the RC5 deadline in dispatch-preflight-4 §RECORDER is the constant `DP_DEADLINE_S=22`
  (`hooks/dispatch-preflight.sh:306`) with no environment knob, so each drive sleeps 24 s. A knob would
  change RC5's literal bound, which is the user's word.
- Known limit, narrowed: a writer's suite asks the gate per suite. Under one core a command, writers' suites
  run side by side, but a whole run is promised the width, so a writer's ask still waits behind a whole run
  on a machine with no room beside it. No wait was measured in this wave (`unverified`). The background
  whole run at every landing is the next wave's build.
- Known limit: the 15-minute target for a whole run is missed. The whole run at 8832e4e6 took 32m59s for 95
  suites, against 31m36s for 92 at 1.15.0 (`regression.md`); no row of this wave was a speed row, and why the
  run is two minutes longer was not analysed. Carried.
- Known limit: `tests/timing.tsv` holds the seconds of one whole run, at 88b0f1ec, taken under the machine's
  load then; this release adds three rows from the first green runs of decision-skill, inbox and notify. It
  is an order key, not a forecast. The run at 8832e4e6 left `regression-8832e4e6-timing.tsv`; the table was
  not rewritten from it.
- Known limit: `ready` runs the installed plugin's `line.sh`, so every landing of this wave ran the 1.15.0
  landing, and slots K6.1, K6.3 and K6.5 (the INT and QUIT trap controls) stand red in that environment
  until a build that carries `lib/suite.sh` is installed. They are green at a fixture landing
  (`landing-line.test.sh` sig6) and through the door (`T28-green-slots.log`). The floor judge reads them as
  a cause-less standing red until a newer green slots run exists (`T2-suite-primitive.md`).
- Known limit: Linux was not used. The cgroup quota read, the `cksum` project key (assumed CRC from its
  documentation), `set -m` in the suite primitive, and `cmd_case_blind`, `real_path` and the case folding of
  command paths were run on macOS only. Their case-exact and quota arms are proved by planted probes, not by
  a Linux host (`T1-typical-cost.md`, `T2-suite-primitive.md`, `T3-budget-at-ask.md`).
- Known limit, narrowed: outside bypass mode, a runner in another language asks as main. A budgeted agent's
  suite started through python, node, awk, `source` or an out-of-tree script asks the gate as the main
  thread, unbudgeted, unless the agent runs with `permission_mode: bypassPermissions`. Carrying the agent's
  name on every command there would make Claude Code check permission rules against the rewritten command
  and prompt where the original was allowed. A script start is still carried in every mode. An agent that
  types `BIONIC_GATE_AGENT=` itself names its own who. Pinned by bash-walls CE.7c, with CE.1 the bypass-mode
  arm (`T36-green2.log`, `T36-carry.md`, `T3-budget-at-ask.md`). The next wave's first gate item is a
  per-tree marker, `<git-dir>/bionic-agent` holding the row name, which the gate would read when no name is
  set: no command is rewritten, so it closes the launchers in every mode, and it would still leave a suite
  started outside the agent's own tree (`T36-carry.md`, `assumptions.md` A-orch-148).
- Known limit: `bash TESTS/RUN.SH`, and a link to the runner not named `run.sh`, exit 2 for everyone with
  nothing run: the interpreter seam re-runs any script whose basename is not `run.sh`, and the runner
  rejects the paths it is handed. That is the safe direction, pinned by gate.test.sh CA.8
  (`T3-budget-at-ask.md`).
- Known limit: the dispatch wall does not refuse a nested dispatch. A dispatched writer dispatched four
  read-only researchers of its own and nothing refused it (`assumptions.md` A-orch-46). Next wave.
- Known limit: a whole run's width after a short wait may lag. The ring medians over 300 s, so a wait shorter
  than about 150 s can still read busy samples. The fixture rewrites the ring; a live short wait was not
  measured (`T5-width-after-grant.md`, `assumptions.md` A-T5-4).
- Known limit: two suites backgrounded from one script share one gate admission, because the holder is the
  script's `$$`. Two `gate_ask`s from sibling subshells both returned request 1; as separate processes they
  returned 1 and 2 (`walk.md` sections 6 and 8).
- Known limit: `ruling-ack` run with no agent identity acknowledges a writer's ruling (`walk.md` section 8).
- Known limit: the tick's backstop `deliver` against an unread ruling is untested. The tick runs `deliver`
  for a finished row whose agent ended without it, and the refusal line it prints carries the ruling ids,
  but no test drives that path (`unverified`; `T34-guards.md`).
- Known limit: two asks of the person still open no owed item. The commit wall's question and matrix-row
  waiver asks, and `waive-row`, print from `walls.sh` and the ledger does not hear them (`unverified` as a
  source); and waiving a question closes `waive:<question>` but not the `finding:<id>` items
  `disposition` opened for its findings, which stay open, sent once and never re-sent, until a ruling
  closes them (`T35-owed-sources.md`).
- Known limit: under a cgroup CPU quota the gate's room is right (T33), but the settle wait
  (`resources_settled`, `resources_undisturbed`) and the pressure rung that sets a whole run's width still
  read the host's load average against the quota's cores (`resources.sh` §settle). On an idle container on a
  busy host a solo suite waits its 1200 s and comes back VOID, and a whole run is cut to half width. Found by
  the critic's re-read (`critic-adversarial-2.md`, new 1, S3) after the review-born rows were spent; the
  next wave's first gate item, beside the per-tree marker. Not run on Linux.

Known limits, struck:

- Known limit, struck: a capitalised spelling of a suite file or of `tests/run.sh` passed the budget wall on
  a case-insensitive filesystem. The comparison now folds where the filesystem folds, and `bash
  tests/GAMMA.TEST.SH` is refused as gamma.test.sh. Proved by cmd-class §CASE-FOLD and gate §CASE, red then
  green (`T3-red-cmd-class.log`, `T3-green-cmd-class.log`, `T3-red-gate.log`, `T3-green-gate.log`), and by
  background-suite-guard B15f (`T3-red-background-suite-guard.log`, `T3-green-background-suite-guard.log`).
  The literal `TESTS/RUN.SH` and Linux are carried above.
- Known limit, struck: `ready` held a `landing` admission but did not export it as `BIONIC_GATE_ADMIT`. The
  suite now starts through `bionic_suite_start --admit <id>` (`line.sh` `_line_runner`), and
  landing-line (sig7) reads the suite's `BIONIC_GATE_ADMIT` as the landing's own request of kind landing
  (`T2-green-landing-line.log`). No suite that drives the real runner has yet run under the new `ready`;
  that is the K6 line above.
- Known limit, struck: the gate's cost accounting was narrowed, not closed. It promised each owed writer the
  largest cost on record. The gate now promises 1 core to every command that declares no width and keeps
  only durations, per project (`gate.sh` `_gate_cores_for`). gate §ONE-CORE, §SIDE-BY-SIDE and §DURATIONS
  red then green (`T1-red-2.log`, `T1-green-5.log`).
- Known limit, struck: `units_unlined` had no caller and one test pin. Both are deleted (T15, 4d3d0dce); a
  search of `hooks`, `payload`, `tests`, `agents-src` and `skills` finds no hit (`T15-code-debt.md`).
- Known limit, struck: `setup --only=` with an empty value ran the whole pass. loader §E, 87 of 96 passed
  and 9 failed on the unchanged scripts (`T4-red.log`), green after (`T4-green.log`).
- Known limit, struck: a whole run fixed its width from the pressure ring before it waited for its
  admission. It now reads after the grant: runner-roster WG.9 read 1 where 7 was expected, then 7
  (`T5-red-runner-roster.log`, `T5-green-runner-roster.log`). The lag after a short wait is carried above.
- Known limit, struck: the four debt lines from the structure critic. `width.sh` walks a UTF-8 character
  once (units DBC-1 to DBC-1c, `T15-red-units.log`); a bounded wait-until is one library, with all four
  suites on it (name-scan, slots and worktree by T15, green in the whole run `regression-8832e4e6.log`; gate.test.sh by T29, `T29-pins.md`); the share × cores ÷ 100 room has one site, `_gate_share_cores` (T1,
  gate §SHARE-ROOM SR.1 to SR.4); and the run-end re-read has an agreement check over `run_read` and
  `booked_follow` (session-poker-2 56k to 56k8, `T15-green-poker2-worktree-3.log`).
- Known limit, struck: rc-item reached the network. Each yes-answered `setup --all` door cloned humanizer
  from GitHub because `/usr/bin/git` was on the suite's PATH. The suite now puts a git stub first on its
  PATH that rewrites a github.com clone to a local fixture repository. A process sampler saw 118 `git
  clone` of the GitHub URL and 1,044 `git-remote-https` samples before, and 0 `git-remote-https` samples
  after, every clone local (`T31-red-rc-item-net.log`, `T31-green-rc-item-net.log`; `T31-limits.md`).
- Known limit, struck: a ruling acknowledged before its push was still pushed once, and the pending flag
  kept that writer's calls on the hook's slow path until then (`walk.md` section 2). The push hook now
  skips a ruling that carries a `shown=` stamp, and one function settles the pending flag on each push
  and each stamp. inbox §ACK was 62 of 67 on the unchanged code (the acknowledged ruling pushed with
  "acknowledge with:", the flag still up), then green (`T31-red-inbox.log`, `T31-green-inbox.log`;
  `T31-limits.md`).

## 1.15.0 — 2026-10-11

A whole regression run now holds the machine once and runs at the width the share allows, and the hot
sections that filled it are cut where they cost. The whole run at 88b0f1ec took 31m36s for 92 suites,
against 42m43s for wave-31's green run: 11m07s less. The target was 15 minutes. It is missed by 16m36s
and carried to the next release, not moved. This is a minor release by the policy above: the one
admission and the `Wall:` line are new capability, and nothing a user must migrate changed.
`canonical_sdlc_version` stays 14.

**Migration.** None is required. One note for a gate store written before this release. A cost line that
a `whole` request writes now ends `:whole`, and the two readers that turn a cost line into a stranger's
charge skip marked lines (the entry below says why). A line written before this release has no marker, so
it is still read as it was at 1.14.1: the solo suites of 1.14.1 asked `whole <suite>` and left unmarked
lines under their own keys, and a store that a pre-release build of this wave touched may hold a
`tests%run.sh` line of about 7 cores over about 1,900 s. Each key keeps three lines, so an unmarked line
leaves after three newer runs of its key (`assumptions.md` A-T26-3), and nothing needs doing. To clear one
at once, delete the key's file under the gate store's `cost/` directory (a `/` in the key is written `%`
in the file name) and the key re-measures on its next run. This machine's two `tests%run.sh` lines were
pruned by hand on 2026-10-11 (`gate-cost-tests-run.sh-pruned.txt`). Whether any solo suite's unmarked line
on a 1.14.1 store is high enough to matter was not measured (`unverified`).

What you will notice:

- **A whole run holds the machine alone.** `tests/run.sh` with no `--only` asks the gate for one `whole`
  admission, keyed `tests/run.sh`, and every worker inherits it. A landing started in another session
  while a whole run is going waits for it, where before the two interleaved. `--only` and `--serial`
  still ask per suite. Record: `T2-one-admission.md`.
- **The width is the share's room, in one formula.** `gate_width` is floor(share × cores ÷ 100), read by
  the runner and by `--dry-run`'s `JOBS=` line. It is 7 at share 92 on 8 cores. The runner keeps one
  fallback of 8, for a tree without the gate library (`tests/run.sh:512`, the old default); with the
  library present the width is the gate's. Record: `T2-one-admission.md`.
- **The tail prints the run's wall.** A whole run ends with
  `Wall: <s>s · work <s>s · width <n> · last <suite>` after the `Gating:` line, which is byte-identical.
  A `--only` run prints none. Record: `T2-one-admission.md`, `walk.md`.
- **The gate believes by ancestry and learns no impossible cost.** An ask whose holder is the asking
  process or one of its ancestors is believed without an id in the environment. A run that ended in the
  second it was admitted, or that claims more cores than the machine has, writes no cost line, so a
  fixture under a planted clock cannot poison a promise. A run at exactly the core count still writes.
  Records: `T1-leak.md`, `T19-cost-guard.md`.
- **A whole run's cost is nobody's promise but its own.** The run's own admission ends with a cost line
  for key `tests/run.sh`: about 7 cores over about 1,896 s. The gate promised that line to every key with
  no cost of its own and charged it to each writer an owed slot was held for, so one whole run made every
  new suite file wait for an empty machine. A whole request's cost line now ends `:whole`. The never-seen
  key's fallback promise and `gate_room`'s largest-on-record skip marked lines, and a key's own promise
  still reads its own lines, marked or not. Work and landing lines are byte-identical to before. A store
  whose only lines are marked answers a never-seen key as a store with no cost, which is the old rule.
  Record: `T26-whole-cost.md`.
- **A nested runner's request stays out of the real store.** runner-roster's §9(d) nested fixture is
  handed a scratch store. At 1.14.1 it filed a request in the real one that the store could never
  admit. The walk added one request per door run and none from the nested runs. Records:
  `T1-leak.md`, `walk.md`.
- **Two older races are closed in their suites.** session-poker's `run_read` re-reads a run's end file
  once before it says LOST, so a run whose shim wrote its end between the two reads is FINISHED with its
  code, as `booked_follow` already did. cross-gate-agreement §RG and slots B4b.1 stopped meeting a
  saturated machine at a wrong assumption. Records: `T22-run-read.md`, `T21-fixtures.md`.

### Wall time

Three whole runs and the baseline, each quoted from the run's own log.

| run | head | result | wall | record |
|---|---|---|---|---|
| wave-31's green run, per-suite admission | 95fcc048 | 92 suites green | 42m43s (2563 s) | `record/wave-31-task-scale-fixit/regression-final-2.txt` |
| width 8, one admission, no cuts | b7b5bdbe | `Gating: 91 passed, 1 failed`, rc=1 | batch done at +33m04s, then a 20-minute wedge in runner-roster §9(d); 2923 s | `record/wave-32-floor-wall-time/baseline-b7b5bdbe.log`, `-wall.txt` |
| first run after every lever | baae082d | `Gating: 89 passed, 3 failed`, rc=1 | 1940 s | `run-after-D1-baae082d.log`, `run-after-D1.md` |
| the floor run | 88b0f1ec | `Gating: 92 passed, 0 failed`, rc=0 | 1896 s (31m36s) | `regression-final-88b0f1ec.log`, `regression-final.md` |

The two Wall lines, verbatim:

```
Wall: 1940s · work 12219s · width 7 · last bash-walls-egd.test.sh
Wall: 1896s · work 12037s · width 7 · last bash-walls-egd.test.sh
```

The release's before is 2563 s and its after is 1896 s. The run at baae082d went red on three suites:
cross-gate-agreement §RG (the runner's width cap met a fixture that planted share 80), session-poker-2
§56e and §56f (the `run_read` race), and slots B4b.1 (a reap race). T21 and T22 fixed them, and the run
at 88b0f1ec is green. Mean CPU idle in that run was 12% over 193 samples
(`regression-final-88b0f1ec-cpu.txt`). The 15-minute target was not reached. The work divided by the width is 1720 s (28m40s), so the
remaining gap is work, not packing. The suites still over 750 s in the run are rc-item, worktree,
cross-gate-agreement and dispatch-preflight-4.

Per lever. The two figures in an arrow come from different kinds of run. "Run" is the suite's wall in
the width-8 profile run at b7b5bdbe, which ran under load and wedged for twenty minutes in
runner-roster §9(d) after its batch. "Now" is the suite's own solo run through the one door, taken when
its row landed. The paired figure, base and head solo on one machine state, is in brackets where the
row measured one, and it is the honest gain. The source is `T9-shards.md`. No whole run was taken per
lever: the plan took the width-8 run as D1's figure and then one run after every lever, and that run,
at baae082d, already holds T1 to T9, T19 and T20. So no lever has a whole-run figure of its own, and an
arrow overstates its lever by the load its "run" figure was under. The like-for-like check is the five
hot suites (rc-item, refuse, worktree, cross-gate-agreement, dispatch-preflight), summed: in whole runs
4,420 s at b7b5bdbe and 2,883 s at 88b0f1ec, and solo 2,897 s and 1,888 s (`auditor-evidence.md`
AC-3.1).

| lever | change | run → now | record |
|---|---|---|---|
| one admission and the width (T2) | one `whole` request, `gate_width` | batch of 92 suites, 83 `waits for its turn` lines and about 5 running at once in wave-31, now width 7 and no `waits for its turn` line in the log | `T2-one-admission.md`, `regression-final.md` |
| the gate (T1, T19) | belief by ancestry; no zero-second or impossible-cost line; §9(d) off the real store | runner-roster 1,392 s → 176 s (T2 206 → 176) | `T1-leak.md`, `T19-cost-guard.md` |
| `bionic_trunc` in one pass (T3) | the cut counts columns by piece, same bytes over 3,038 differential cases | refuse 862 s → 8 s [479 → 8]; width 222 s → 2 s | `T3-trunc.md` |
| `budget_roster_counts` in one pass (T4) | one awk over the roster | dispatch-preflight 739 s → 227 s [506 → 227]; §budget-markers-pipe 213 s → 2 s | `T4-roster-counts.md` |
| fresh-home §Group 16 (T5) | a bash 3.2 substitution of 260 s becomes one awk pass | fresh-home 600 s → 68 s [325 → 68]; Group 16 281 s → 24 s | `T5-group16.md` |
| setup flag lexing (T6) | `setup.sh` reads its flags before it loads a library | `setup.sh --help` 0.26 s → 0.00 s; rc-item did not move from this cut (603 s → 632 s, noise) | `T6-doors.md` |
| sleeps become waits (T7) | fixed sleeps wait on their condition | worktree 861 s → 577 s [803 → 577]; name-scan 487 s → 257 s [322 → 257]; cross-gate-agreement and dispatch-preflight-4 unchanged within noise | `T7-waits.md` |
| `detect_bounded`'s first tenth (T20) | four short sleeps before the 0.1 s tenths | 0.116 s → 0.026 s per bounded call; rc-item 1,092 s → 544 s, the paired share of that is unverified | `T20-detect.md` |

Suite count before and after: 92 and 92. No suite was split. The shard table in the plan lists the 20
suites over 300 s, and the longest, canonical-sdlc-evidence-gate at 598 s, is under the 680 s bound that
would demand a split; the choice was the user's (option 1). `tests/timing.tsv` now carries one row for
each of the 92 suites, where it had 91 and no row for release-check. T9 wrote it from the rows' solo
records. T24 (77d1a332) rewrote it from the whole run at 88b0f1ec, `regression-final-88b0f1ec-timing.tsv`,
byte for byte, with awk and not with `--write-timing`, which rewrites only from its own run and takes
no file (`assumptions.md` A-T24-1). The longest-first order moved at 68 of the 92 positions. rc-item is
first at 942 s, where it had been third. Records: `T9-shards.md`, `T24-timing.md`.

**The assertion account.** No assertion was deleted, none was skipped, no timing bound was raised, and
no change was made for speed. Sixteen `expect_` expected values changed, and one of them is wider than
before. The diff from b7b5bdbe removes fifteen `expect_` lines, and a sixteenth changes on a
continuation line (`auditor-evidence.md` AC-3.3). Counts of lines starting with `expect_`, at b7b5bdbe
and at 468777de:

| suites | base → head |
|---|---|
| name-scan, worktree, cross-gate-agreement, dispatch-preflight-4, framework, slots, rc-item | 280, 944, 1277, 732, 281, 268, 483: equal |
| session-poker-2 | 708 → 710 (T22's two pins, 56j4 and 56j5) |
| new pins from a RED test | detect-probes +5, dispatch-preflight +12, fresh-home +4, gate +41, runner-roster +30, runner-width +8, width +7 |

The sixteen, by what each does to its claim:

- **Inverted by design, four.** runner-roster ASK.2, ASK.3, ASK.11 and SCRUB.4 pinned one request per
  suite and none keyed by the runner. They now pin one request for the run, keyed by the runner, and
  none keyed by a suite. That is what D1 reverses (`assumptions.md` A-orch-8).
- **Same claim, key moved, ten.** runner-roster ASK.5, ASK.6 and §11 rows 11.2, 11.7, 11.12, 11.13,
  11.22, 11.38, 11.39 and 11.41 pinned that a suite ran under the admission it inherited. They still do,
  with the run's request where the suite's was. 11.39 changes on a continuation line, not on a line
  that starts with `expect_`, which is why a count of removed lines reads fifteen.
- **Retired, one.** ASK.4 counted three distinct holder pids for three suites. With no per-suite ask
  there are no distinct holders, so it now pins that all three ran under the one request. No
  runner-roster row says the suites run in separate workers at once.
- **Widened, one.** slots B4b.1 read the raw request file and passed only while the killed shim's
  request was unended. It now reads the gate's own view, `killed`, which `gate_list` prints both for a
  dead holder not yet reaped and for a request the sampler reaped (ended, rc 137). So it passes in
  both orders of the reap race, and a state the old pin rejected now passes. The race is real
  (`research-red3.md`), and the change was made for it and not for speed. T24 renamed the label to say
  so (`T21-fixtures.md`, `T24-timing.md`). B4b.2 to B4b.4 still pin the reclaim, and gate.test.sh
  §REAPED pins the reap.

The ceiling watcher in runner-roster (11.49 to 11.54b) now stamps when the run's request is admitted and
its first batch suite starts; its bounds are unchanged. cross-gate-agreement §RG plants share 100 for
the runner it drives and keeps its three expected values.
The loader suite gained 66 lines of `eq`, `ok` and `no` checks, which `expect_` counts do not see.

### After the floor

The floor is the whole run at 88b0f1ec plus the suites each later row ran. Four fix rows came after it,
and no whole run was taken again. The landing commits are on the wave branch, and the proofs are in
`landing-proofs.log` and `line/`.

| row | change | landed | proved by |
|---|---|---|---|
| T23 | rc-item's bare `sleep 1` before an observable condition becomes a bounded wait | 55802ff7 | rc-item, green (`line/T23-rc-item-55802ff76b97.log`) |
| T24 | the timing table from the whole run; B4b.1 named for what it asserts | 77d1a332 | runner-roster, green (`line/T24-runner-roster-77d1a332c4a1.log`); slots, the standing K6.1, K6.3 and K6.5 red of the landing environment (`line/T24-slots-77d1a332c4a1.log`), green through the door (`T24-green-slots.log`) |
| T26 | a whole run's cost line is marked `:whole` (above) | 468777de | gate and runner-roster, green (`line/T26-gate-468777dea7f4.log`, `line/T26-runner-roster-468777dea7f4.log`) |
| T25 | the version pages rendered, this entry corrected | this commit | render and release-check, green through the door (`T25-green.log`) |

The version pages, `help.md` and `version.md`, still read 1.14.1 at 9305c4f5, where the release bump had
changed `plugin.json` alone. `render.sh --check` was stale there and is clean after T25
(`T25-render-check-red.log`, `T25-render-check.log`).

Known limits, carried to the next release:

- Known limit: the 1.13.0 limits that this entry does not restate stand as written there.
- Known limit: a capitalised spelling of a suite file or of `tests/run.sh` passes the budget wall on a
  case-insensitive filesystem. `bash TESTS/GAMMA.TEST.SH` opens the real file, its text runs no suite,
  and an off-budget run is admitted. `is_runner` in `cmd-class.sh` compares case-exactly. Nothing this
  wave touched it (`record/wave-31-task-scale-fixit/assumptions.md` A-orch-70).
- Known limit, struck: `runner-roster` hung when run alone through the shim (A-orch-82 of wave-31). T1
  removed the mechanism: the nested fixture's request no longer reaches the real store, and the gate
  believes a nested run by ancestry. The suite ran alone through the shim green at b1ebbb04 (`Gating: 1
  passed, 0 failed`, rc=0, `T9-runner-roster.log`) and again in the walk (152 s, rc=0,
  `walk-only-runner-roster.log`).
- Known limit: the auditor is not pushed the severity scale, so its `result` follows its verdicts, not
  the scale; readers holding a code question, and the exam's readers, grade by the scale (Known limit 71
  of 1.13.0, restated).
- Known limit: `ready` holds a `landing` admission while it proves a row but does not export it as
  `BIONIC_GATE_ADMIT` (Known limit 72 of 1.13.0). The ancestry belief of this release should cover a
  suite that drives the real runner under `ready`, since the `ready` process is its ancestor. No run in
  this wave drove such a suite under `ready` to prove it, so the limit stands.
- Known limit: an evidence verdict's `result` moves with rigor (Known limit 74 of 1.13.0, restated). At
  `single` the critic holds `evidence` with the severity scale, and a REFUTED rated S3 or S4 registers
  `flag`. At `double` the auditor holds it without the scale, so the same REFUTED registers `fail`.
- Known limit: the tick does not name a starved queue and does not require an answer per held row. A
  held row is answered by `task-set`, `task-split` or `decline --on`.
- Known limit: a dead session's roster is pruned, so a whole run it launched stops counting toward the
  second-run rule. The durable twin is the `proved:` line of kind `floor` for a green run.
- Known limit: the gate's cost accounting is narrowed, not closed. This release stops it learning a
  zero-second cost (T1) or a cost over the machine's core count (T19), and a whole request's line no
  longer reaches a stranger (T26). It still promises each owed writer the largest cost on record, a
  whole line excepted, and there is no per-key promise for a brief's own suites. A hand-pruned record
  re-measures on its next run.
- Known limit: `units_unlined` has no caller in code and keeps one test pin (`tests/units.test.sh`
  17d.15); it is dead code to delete in the next release.
- Known limit: the RC5 deadline in dispatch-preflight-4 §RECORDER is the constant `DP_DEADLINE_S=22` with
  no environment knob, so each drive sleeps 24 s. A knob would save about 20 s a drive and change RC5's
  literal bound, which is the user's word (`assumptions.md` A-orch-19).
- Known limit: rc-item reaches the network. Each yes-answered `setup --all` door clones humanizer from
  GitHub, 0.73 s measured, because `/usr/bin/git` is on the suite's PATH. A git stub on the sandbox PATH
  belongs to rc-item's fixtures (`T6-doors.md`, "rc-item reaches the network").
- Known limit: `setup --only=` with an empty value runs the whole pass, where a bare `--only` is refused
  (`assumptions.md` A-T6-4).
- Known limit: a writer's suite still asks the gate per suite, so a writer's run queues behind the whole
  run and behind other writers. Every T4 run waited 2 to 25 minutes (`assumptions.md` A-orch-22). The
  background whole run at every landing is the next wave's build.
- Known limit: the 15-minute target for a whole run is missed by 16m36s, carried.
- Known limit: `tests/timing.tsv` holds the seconds of one whole run, at 88b0f1ec, taken under the
  machine's load then (rc-item 942 s). A solo suite is faster than its row (rc-item solo is 513 to
  544 s). The table is an order key, not a forecast. It was written by awk from the run's timing file
  and not by `--write-timing` (`assumptions.md` A-T24-1).
- Known limit: the landing's own proof environment cannot pass slots K6.1, K6.3 and K6.5 (the
  "unwrapped" INT and QUIT trap controls). They were recorded as a standing red at c79553c4 and baae082d
  (`landing-proofs.log` lines 70 to 72, `line/T21-slots-*.log`), while the suite is green through the
  door and in the whole run (`assumptions.md` A-orch-32).
- Known limit: a whole run fixes its width from the pressure ring before it waits for its admission
  (`tests/run.sh:517`, the ask at `:911`). A run that waited on a busy machine keeps the busy width after
  the machine goes quiet. Run it again. Deferred (critic, adversarial S3).
- Known limit, debt to burn when the code is touched, four lines from the structure critic:
  `width.sh` walks one UTF-8 character three times (`:151`, `:236`, `:252`); a bounded wait-until is
  written three ways in name-scan, slots and worktree beside gate.test.sh's `wait_for`; the share ×
  cores ÷ 100 room is computed at three sites in `gate.sh` (`:180`, `:471`, `:711`) with no test that
  moves them together; and the rule that a dead run is LOST only after one more read of its end file
  lives in `run_read` and in `booked_follow`, and no test drives both over the same race.

## 1.14.1 — 2026-10-10

The floor is now a record of runs, and the regression is a setting. A release's floor is one whole green
run at a commit on the branch plus every later commit proved by the suites its row ran, read from the
records the runs left; nothing predicts a suite set any more. The file-to-suite map that 1.14.0 shipped
is deleted, because it was measured unsound. A plan has one ledger shape: the task-scale shape is
refused. Step 0 asks whether the plan owes a regression at all. Five process checks, the pin suite, the
repository's own CLAUDE.md and 73,883 bytes of the loaded doctrine are gone. This is a patch release by the
policy above: each removal deletes a check or verb that was itself the defect. It also adds the
`regression` verb and key, the landing's evidence writer, the detached run's ceiling and the net-zero
rule. `canonical_sdlc_version` stays 14. The detached run's ceiling, the landing's evidence cells and the
walk as use have met no project but this repository's own release.

**Migration (one ledger shape).** A plan in the retired task-scale shape (`current: T<n>`, the
`id | intent | rigor | description | status | worktree` ledger) is refused on its next `launch-sync`, not
skipped: rewrite it in the one ledger shape the wave and epic plans use, with a numeric `current:` step.
A `later-changes:` block in a plan is no longer read; delete it. A plan with no `regression:` key reads
`regression: yes`. An `impact-command:` line in `.bionic/config.yaml` is no longer read; delete it. A
matrix block that still carries the five retired keys beside `evidence:` is admitted, not refused.

What you will notice:

- **One ledger shape, and a refusal for the old one.** `current:` is a step number at every scale. A plan
  in the task-scale shape now meets this line on stderr, with exit 1, where 1.14.0 skipped it in silence:

  ```
  NOT-RECORDED — current: <value> is not numeric; a plan in the retired task-scale shape is refused, not skipped
  ```

  An empty `current:` stays silent. The task-scale arms are deleted from the ledger writer, the
  ready set, the card and the evidence gate (the task-scale validator and its three rigor lanes among
  them). A plan open at `current: T<n>` stays open, so the launch-sync, the stop wall and the tick name
  it and refuse it. The reason is in
  `.bionic/docs/adrs/epic-23-bionic-tech-debt/adr-050-the-floor-is-a-record-of-runs-and-the-regression-is-a-setting.md`.
  Records: `T5-one-shape.md`, `T24-one-shape-gate.md`.
- **The floor is a record of runs.** A build row runs the suites its brief names. After the last build
  row lands, one whole run, when the plan's `regression:` is `yes`. A fix row runs the red suites plus its
  own. The floor is one whole green run at a commit on the branch plus every later commit proved by the
  suites its row named, and a second whole run needs the user's word:
  `session-poker.sh approve regression-2`. A run at an ancestor of the working head proves the floor when
  every later commit on the branch is proved by a record of the suites it owed, and `proof-add floor`
  otherwise names the first commit it cannot prove and the suites it lacks there. The `later-changes:`
  attestation block and the full-run-owed rules are removed with the bounded arm they served. The dispatch
  wall refuses a whole run in four cases: the plan declares `regression: no`, a row the regression waits on
  still writes tracked files, the head is already proved, and a whole run was already launched on the plan
  without the second-run approval. Records: `T3-floor.md`, `T26-floor-wall.md`.
- **The regression is a Step-0 setting.** Step 0 prints a `regression` line beside rigor and scale, with
  the scale's default (`yes` at wave, `no` at task and epic). The verb
  `session-poker.sh regression <yes|no> '<reply>'` writes `regression:` and, when the value differs from
  the default, `regression-override:`. At `regression: no` the Step-5 block carries one line in place of
  `cmd`, `pass`, `total`, `output` and `head`, and no run is owed:
  `regression: no (Step 0, <user>) — <where it runs>`. An absent key, or any value but `no`, reads `yes`.
  Records: `T4-regression-setting.md`, `T28-regression-card.md`.
- **The impact map is deleted.** `tests/lib/impact.sh`, `tests/impact.test.sh`, the `impact-command:`
  read, the derivation and its time bound, the landing's background warm and the amend verb's derived arm
  are gone. A writer's budget is the suites its brief names, and a brief that names only `Files:` is
  refused with `add Suites: or Re-executes:`. The 1.14.0 entry said the planted-edit proof reddened 2
  suites the map never named for a change to a tests/lib helper; the measured number is 29
  (`record/wave-30-efficiency/T39-planted-edits.log:59`, `red_outside=29`). Records: `T2-map-deleted.md`,
  `T23-map-landing-side.md`.
- **The regression counter reads the command.** `session-poker.sh regression-runs` counts a finished run
  as whole when the command it ran is a whole run of the runner, by one classifier shared with the budget,
  and no longer by the basename of a log. Record: `T21-counter.md`.
- **A landing writes its criteria's evidence.** When `row-landed` records a row, each acceptance
  criterion the row serves gets an `evidence:` pointer to the green log of the suite its `eval:` names, under
  `record/<plan>/line/`, in the same swap, and the poker says `evidence: <n> cell(s) written by landing`.
  A hand landing has no verdict and writes nothing. Record: `T22-landing-evidence.md`.
- **The budget reads what runs.** `amend --reexec+` takes a command quoted in backticks without keeping
  the backticks. A script a shell runs is read for the commands in it, so `bash red.sh` that runs `jest` is
  refused naming `jest`, and a script whose text cannot say what runs is refused as unverified. A writer
  may widen its own row with `amend --files+`. Record: `T11-budget.md`.
- **A detached run has a ceiling.** A detached run the gate has not admitted within
  `BIONIC_SETTLE_MAX_WAIT` (1200 s unless set) ends with exit 75 and the line `booked: the gate did not
  admit this command within <n>s`, and `session-poker.sh wait` prints that line. Record:
  `T12-detach-ceiling.md`.
- **Setup asks only what changes something.** The default share is 92, and setup no longer asks about it.
  Setup brings bionic's working-principles span up to date without asking, names the update in its
  summary, and leaves your own text outside the markers. Record: `T10-setup.md`.
- **One pointer per matrix row.** A matrix row owes `evidence:` and nothing else, and a T4 row adds
  `user-confirmed:`. The five older keys are no longer demanded. Record: `T6-matrix-keys.md`.
- **Five process checks are gone, and the stop guard records instead of denying.** The `unsure:` finding
  line (a fix finding needs `shown:`), the SDLC-State `check:` line with the `finding-check` verb (now the
  usage error `unknown verb`), the Step-8 `cur8_checks`, and the Patrol's `tasklist` and `entry` duties
  are removed. A reader's rating is final. The stop guard no longer denies a stop of a live writer: it
  records `reason=unmet: …` on the writer's roster row and allows it. Revert-and-watch is removed from the
  evidence checks, the test-runner role and Step 5. The reader exam is `tests/exam/reader-exam.sh`, run by
  name, and is no longer a suite of `tests/run.sh`. Records: `T7-process-checks.md`,
  `T31-exam-move.md`, `T33-exam-harness.md`, `T35-exam-table.md`.
- **The walk is use.** Before any row discharges, an agent that has not read the criteria spends about
  fifteen minutes using the shipped plugin as a user would. A process fact, that a step was walked or a
  reader dispatched, is never a T4 row. Record: `T8-walk.md`.
- **No pins.** `tests/docs-pins.test.sh` (7,077 lines) is deleted, and so is the repository's `CLAUDE.md`,
  whose rulings are now in `skills/canonical-sdlc/operational-rules.md`. The release check is the name scan
  plus one contract that no other suite held: the newest heading of this file equals the plugin's
  `.version`. Record: `T1-no-pins.md`.
- **The doctrine is net zero, and the loaded set shrank.** The loaded set is `SKILL.md`, `steps/*.md`,
  `dispatch.md`, `operational-rules.md`, `agents/*.md` and `payload/context/*.md`. A commit that grows it
  is refused, naming the delta and the files, unless the committing row reads `approval:doctrine-growth`
  and the plan carries `approved: doctrine-growth`; a shrink passes silently. The loaded set is 186,087 B
  in 25 files, from 259,970 B at 1.14.0 (by `wc -c` and by the wall's own reader, which agree).
  `operational-rules.md` is 23,759 B, from 95,285 B. The version history it carried is this
  file's. Records: `T9-net-zero.md`, `T30-net-zero-wall.md`,
  `T14-prune.md`.
- **Leftovers.** `perl` is a listed dependency (README and the dependency list), the finding line reads
  `<path>:<line>`, and the floor wait text speaks the floor rule's words. The doctor suites stub `perl`.
  Records: `T13-leftovers.md`, `T34-doctor-perl.md`.
- **Wall time.** Before this release the pin suite's row was 196 s of the run
  (`eeca80e1:tests/timing.tsv:24`; the row left the tree with the suite), and the one full regression took
  46 minutes at width 8 (1.14.0's entry). After it, the one full regression took 42m43s wall clock for 92
  suites at 95fcc048.

Five limits listed under 1.14.0 are retired and do not carry: the impact map's unsoundness, the
task-scale plans, the opt-in planted-edit section, the detached run's missing ceiling and the landing's
background warm.

Known limits, carried to the next release:

- Known limit: the 1.13.0 limits that this entry does not restate stand as written there.
- Known limit: the auditor is not pushed the severity scale, so its `result` follows its verdicts, not
  the scale; readers holding a code question, and the exam's readers, grade by the scale (Known limit 71
  of 1.13.0, restated).
- Known limit: `ready` holds a `landing` admission while it proves a row but does not export it as
  `BIONIC_GATE_ADMIT`, so a suite that drives the real runner under `ready` asks the gate again, and that
  nested ask has no bound (Known limit 72 of 1.13.0). Pointing the gate store at a throwaway directory
  does not work around it: in an empty store the nested ask waits on the unfinished landing admission,
  which waits on it, and exits 75. Land such a row by hand with `land <tree> --by-hand --reason '<why>'`,
  or prove it with `BIONIC_GATE_ADMIT` exported from the landing admission or one seeded cost record in
  the store.
- Known limit: an evidence verdict's `result` moves with rigor (Known limit 74 of 1.13.0). At `single` the
  critic holds `evidence` with the severity scale: a REFUTED rated S3 or S4 registers `flag`, and so does
  an S2-off REFUTED. At `double` the auditor holds `evidence` without the scale, so the same REFUTED
  registers `fail`; the auditor limit above is the reason.
- Known limit: the tick does not name a starved queue (pending rows, room at the gate and nothing ready
  for two ticks) and does not require an answer per held row. A held row is answered by `task-set`,
  `task-split` or `decline --on`.
- Known limit: a dead session's roster is pruned, so a whole run it launched stops counting toward the
  second-run rule. The durable twin is the `proved:` line of kind `floor` for a green run; a red whole run
  by a dead session is the case lost (a 1.15.0 note).
- Known limit: the gate's cost accounting reads the shell's cumulative `times` at run end and promises
  each owed writer the largest cost on record, so one-to-five-second suites claimed 10 to 27 cores and
  held the fill at two or three writers on an 8-core machine. Records were pruned by hand and re-measure
  on their next run (a 1.15.0 fix, beside a per-key promise for a brief's own suites).
- Known limit: `units_unlined` has no caller in code and keeps one test pin (`tests/units.test.sh`
  17d.15); it is dead code to delete in 1.15.0.

## 1.14.0 — 2026-10-09

Review is now one decision. Rigor is the count of independent readers, `single` or `double`, and it
sets who reads, when, which findings become fix rows without asking, and how many rows review may
make on its own. Step 6 ends in one review findings disposition, where you rule the set of findings
the readers rated. The full regression runs once per release head, in a process a `/clear` cannot
kill, and a later head is accepted when the impact map bounds the change. Landings by `ready` took a
median of 9 minutes from the first `ready` to the landing, and the one full regression took 46 minutes
at width 8, against a target of 25 that this release does not meet. This is a minor release: the repository's own rule would read a renamed axis
that a plan must migrate as a major one, and the release is cut as 1.14.0 on the maintainer's ruling.
The migration is one edit per plan, below. `canonical_sdlc_version` stays 14. A plan open at upgrade is
refused on its next write until its `rigor:` line is edited. The detached run and the shorter landing
proof have met no project but this repository's own release.

**Migration (rigor and the structure reader).** `rigor:` takes `single` or `double`: `low` and `tested` become `single`; `medium`, `high`, `peer-reviewed` and `audited` become `double`. `bionic:reviewer` is retired: a brief that names it is refused, and structure is read by `bionic:critic`, which holds `structure` at both levels. Open plans migrate by editing the `rigor:` line and the rigor cells of the ledger.

What you will notice:

- **Rigor is `single` or `double`, and it sets four things.** `single` is one independent reader: the
  critic holds `evidence`, `adversarial` and `structure`. `double` is two: the auditor takes `evidence`
  and the critic the other two. Step 0 writes three header fields beside `rigor:` and prints them under
  Run: `review-cadence:` (`once`), `fix-policy:` (`S1,S2-on`) and `fix-cap:` (2 at `single`, 10% of the
  plan's rows at `double`). Each is the user's to set, and a plan that carries none of them takes the
  level's default. The card prints `review rigor: single (one independent mind)` or
  `review rigor: double (two independent minds)`, and `rigor-floor:` in `.bionic/config.yaml` takes the
  same two words. The six older words are removed, with no alias, from the enum, the doctrine, the role
  files and the tests. The reason is in
  `.bionic/docs/adrs/epic-23-bionic-tech-debt/adr-049-review-is-a-decision.md`.
- **The structure reader is retired as a role.** The role file and its template are gone, and the
  roster in `/bionic:help` and the README no longer lists it. The critic holds `structure`. In
  `checks-structure.md`, `reuse` and `one-site` stay checks that must be answered; `single-job`,
  `open-closed`, `substitution`, `narrow-interface` and `dependency-direction` become findings the reader
  may raise, beside a new one for an abstraction, parameter or indirection with one case or one caller.
- **A finding is classed by when it is paid for.** Harm is paid by the user now and is rated S1 to S4 as
  before. Evidence is paid by the claim now. Debt is paid by the next change that touches it, and is
  rated by kind (`duplicate`, `unpinned-pair` or `one-case-abstraction`) and the concept it names, never
  by severity: `debt: <kind> <concept> <path>:<line>[, <path>:<line>…]`. A debt finding is never fixed now
  and never merely noted; its disposition is burn-when-touched.
- **Review is one reading and one disposition.** The readers are dispatched once, when the last build
  row has landed and the regression and the walk are on disk, and each reads the settled whole. The
  orchestrator brings every finding to you with its rating and a recommendation (fix now, Known limit or
  next wave), and you rule the set. A row exists only from that ruling, recorded on the row with your
  attribution. The one row the orchestrator may make alone is an in-diff finding inside `fix-policy:` and
  under `fix-cap:`, marked `born: review S<n> <reach>`, and it says so in the disposition. Three stop
  rules hold whatever the policy says: a finding in code the run did not change is a next-wave item unless
  it is S1; three fixes on one component stop the run; a fix row is never re-read by a fresh pass. Only
  the reader that found a finding rates it: no agent, the orchestrator included, moves a rating in either
  direction, and your re-rating is recorded with your name. The landing report prints
  `review-born rows: <n> of cap <m>`. This closes the open question in ADR-047 decision 5, and ADR-047
  carries the amendment.
- **The checks files gained four clauses, and the reader exam four samples.** `checks-adversarial.md`
  asks what untrusted input reaches the change, what it can expose, whether it fails closed and what a
  missing dependency or an inconsistent install leaves behind, and points at the project's Known limits.
  `checks-evidence.md` asks, per row, whether a changed condition has a test that fails when it is wrong.
  The exam gained one sample for each of those clauses and one for over-engineering; the dealing is the
  critic on all three questions and the auditor on `evidence`. The exam's own sittings keep that name.
- **A docs-only landing owes no reading.** A commit whose diff touches only `CHANGELOG.md`, `README.md`,
  `CLAUDE.md`, `.bionic/` or `.claude/rules/` is not asked for piece coverage. A commit that mixes one of
  those with any other file still is, and `skills/` and `agents/` prose is never docs-only because agents
  execute it.
- **A run is an object, and it survives a `/clear`.** The Bash wall starts a suite-class command through
  `booked.sh --detach`, which forks the whole run into a session of its own. It prints
  `booked: started pid=<pid> log=<abs path>.log run=<id>`, writes `<log>.pid`, and ends the log with
  `rc=<n>` on every exit. A second attempt writes `…-2.log` and never truncates the first.
  `session-poker.sh wait <name|run id> [--for <s>]` waits on a run and exits with its code; it is
  re-entrant, so a second wait after the first was killed finds the same run and never starts it again.
  `stop-run <name|run id> [--report-only]` sends TERM to the run's process group and KILL to any group
  below it still alive after five seconds. A run whose pid is gone and which wrote no end is `LOST`
  (exit 70), never a timeout, and the test-runner role reads exit 137 as a kill unless the elapsed time
  reached the declared limit. `adopt` prints each adopted row's run as `RUNNING pid=… elapsed=…`,
  `FINISHED rc=…` or `LOST`. A run shows its progress while it runs: `tests/lib/assert.sh` appends one
  line per section to `<log>.progress.tsv`, `wait` prints the last one at each poll, and the tick's
  `RUNNING` line carries it. Close-out reports a detached run still alive as `orphan:`, and stops it
  when it writes.
- **The regression runs once.** `regression-runs: <n>` in the plan header is counted from the run
  records whose command is the full runner, never typed; `session-poker.sh regression-runs [--write]`
  prints the count and writes it, and the tick and the release card print it. A verify or test row may
  not drop `head` from its `reads` cell, so the regression waits for every open row that writes code. The
  timing checks that must run alone moved to a suite marked `# runner: solo`, and `tests/run.sh` hands
  each suite an environment without `BIONIC_GATE_DIR`, so a suite no longer inherits the store of the
  runner that started it.
- **A proof is a fact about code.** `proof-add floor` accepts a run whose head is an ancestor of the
  working head when the map bounds the change since, and when every suite the map names has a green stamp
  at the working head with `rc=0` and `dirty=0`. A change the map cannot bound, or answers with the whole
  roster, owes a full run on the new head; a moved head alone does not.
- **Locating is not reading.** The two lines in `tests/lib/resolve-roots.sh` that locate the hooks and
  skills directories carry `# impact: locates`, and the impact map no longer expands them to every file
  beneath. `hooks/session-poker.sh` now answers the suites that source, copy, pin or name it (54 of the
  85 suites then in the roster) where it answered all of them. A file nothing names answers none, and none is read as a full run. A planted-edit sweep in
  `tests/impact.test.sh` plants one edit in every file under `hooks/` and `skills/` and requires a suite
  the map names to go red.
- **A landing proves in minutes.** `dispatch-preflight`, `session-poker` and
  `canonical-sdlc-evidence-gate` are each split by section into suites with a sibling prelude, with no
  check lost. `tests/run.sh` orders the roster longest first from `tests/timing.tsv`; a full run rewrites
  that table only with `--write-timing`, so a default full run leaves the tree clean and its stamp reads
  `dirty=0`. After a landing moves a checkout, `ready` warms the project's impact cache in the
  background, so the first dispatch after a landing does not pay for a cold derivation.
- **Step 3 renders the matrix, and Step 5 fills values.** `session-poker.sh matrix-render` writes the
  plan's acceptance blocks from `## Eval design`, each key its tier owes set to `pending`, and adds the
  keys a block lacks without rewriting a value. `stack-health:` and the matrix-level `walk-artifact:` lose
  their exemption: a placeholder is refused at Step 5 once no row is open. `session-poker.sh discharge
  <AC-id>` writes the auditor cell as the bare token `CONFIRMED`.
- **The handoff is written by a verb.** `session-poker.sh handoff` rewrites `## Handoff` in place from the
  plan and the machine (the heads, the open rows, the live agents with their run state, the last proof and
  `date -u`), carrying the lines a person wrote by hand. It is never appended and never written by hand.
- **A dependency is doubted where it is written, and a row can be split.** `task-add` and `task-set`
  print `suspect: <id> reads <dep>, shares no file — loosen it: … task-set <id> reads=…` for a
  declaration whose rows share no file, and accept the row; the tick's `WAIT` line carries the same
  clause. The `CHAIN` line names the best row to split as `SPLIT? <id> — <n> min, <k> files, <m> rows wait
  on it`. `session-poker.sh task-split <id> -- <id>:<task>:<size>:<Files>…` drops a pending row with
  `split-into:`, adds its children with a partition of its Files, re-points every row that waited on it,
  and writes the ledger line, as one validated transaction. `decline <ids> '<reason>' --on <row|file>`
  records what a hand hold waits on and prints the `task-set` line that makes it a table fact.
- **Debt is a ledger, burned when touched.** `session-poker.sh debt add <reading record>` writes each
  debt line of a reading into `record/<run>/debt.md`, one line per item:
  `concept | kind | sites | raised-by <record> | touches N | burned <row> | —`. `debt touched`, `debt burn`
  and `debt list` keep it, and `debt adopt <continuation>` writes a previous run's carried items into this
  run's ledger with their touches kept. When a writer's `Files:` covers a site of an unburned item, the
  dispatch wall prints `debt: <concept> <kind> touches <N> — burn it in this row or say why not` and
  counts the touch. `ready` prints `debt: burned <n>, touched <m>` between `LANDED` and the owed line,
  and the release card prints `debt: touched <n> · burned <m>`, never the length of the ledger. Close-out
  carries each unburned item into the continuation as
  `debt: <concept> <kind> "<sites>" touches=<n> raised-by=<record> from=<wave>`, and the next run's Step 1
  card lists it under Inherited deferrals.
- **"Floor" is now "regression" in what bionic says.** The doctrine (SKILL.md, steps/5.md, dispatch.md, operational-rules.md, the role files, browser-verify), the tick's and the walls' messages, the Step-3 card and the continuation template call the full test run the regression. The verbs and keys keep their spelling until bionic2: `proof-add floor`, `floor-run`, `floor:` and `floor-attestation:` in `.bionic/config.yaml`, and `proof:floor` in a reads cell. Nothing a user types or a file carries changes.

  Newly worded (no new refusal): `poker: WAIT <id> — proof:floor: the head moved past the regression proof at <head> …`; the evidence gate's `bionic: commit refused — the release head does not contain head: (run the regression on that head)`; the dispatch wall's `head <sha> is already proved (keep the regression proof; run nothing)`.

  Known limit: a few code comments outside the shipped doctrine still say floor for the full run (lib/worktree.sh, lib/fill.sh, lib/brief.sh, scripts/spawn-worktree.sh); no message does.
- **For contributors.** The execution recorder's two stale pins follow the wall's `--detach` arm and the
  cap the context files now carry. The shard suites keep their check counts, and the roster has 94 suites.

Newly refused:

- A plan or spec whose `rigor:` is any of the six older words, or any other word:
  `bionic: write refused — that rigor is not single or double (pick an allowed rigor)`.
- A header field outside its vocabulary:
  `bionic: write refused — a fix-policy word is no rating (S1,S1-on,S1-off,S2,S2-on,S2-off,S3,S4)`,
  `bionic: write refused — this fix-policy names no rating (S1,S1-on,S1-off,S2,S2-on,S2-off,S3,S4)`,
  `bionic: write refused — that review-cadence is not once (use once)`,
  `bionic: write refused — that fix-cap is no count (a whole number, or a percent)`.
- A brief that names the retired role:
  `bionic: dispatch refused — bionic:reviewer is retired (1.14.0) (dispatch bionic:critic)`.
- A fourth fix on one component, and a review-born row outside the fix policy or over the cap, which
  `task-add --born 'review S<n> <on|off>'` refuses with the plan unchanged:
  `poker: task-add refused — a fourth fix on <path>: <rows> already fix it; stop the run (AC-10.2)`.
- A verify or test row whose `reads` cell drops `head`, refused by the evidence gate's ledger check:
  `<id>: reads <cell> drops head; a <verify|test> row must read head (its default approval:plan, head waits on every open row that writes code)`.
- `proof-add floor` for a run whose head is an ancestor of the working head when the change since is
  bounded but a suite the map names has no green run at the working head:
  `the run in <ev> read head <sha12>, and <n commits> landed since, to the working head <sha12>; the map bounds the change to <suites>, and no green run at <sha12> is recorded for: <suites>. Run each of those suites on <sha12>, then proof-add floor again`.
- `task-split` on a row that is not pending:
  `poker: REFUSED — <id> is <status>; task-split rewrites a pending row only. The plan is unchanged.`
- A reading's debt line that carries a severity or reach, a kind off the table, no site, or a site that is
  not `<path>:<line>`: `the reading <record> rates its debt line (<line>) with '<token>', and debt is rated by kind and concept, never by severity or reach; write debt: <kind> <concept> <path>:<line>[, <path>:<line>]`.
- Step 1 over a newest continuation whose `debt:` line does not parse:
  `card.sh: step1 refused — the newest continuation carries a debt: line that does not parse`.
- `tests/run.sh --write-timing` with `--only` or `--dry-run`:
  `tests/run.sh: --write-timing needs a full run; it is refused with --only and with --dry-run`.

Upgrade, for a plan already in flight:

- Edit the plan's `rigor:` line to `single` or `double` by the migration above, and its ledger rigor
  cells with it. A plan without `review-cadence:`, `fix-policy:` or `fix-cap:` is admitted and takes the
  level's defaults. `regression-runs --write` refuses a plan with no `regression-runs:` line in its header, so add
  `regression-runs: 0` first.
- A brief written for `bionic:reviewer` names `bionic:critic` instead, and its `Questions:` line is the
  set the plan's rigor deals the critic.
- Nothing is renamed in a file you carry: `floor:` and `floor-attestation:` in `.bionic/config.yaml`,
  `proof-add floor` and `floor-run` keep their spelling.
- The Patrol prompt stays at version 6; there is nothing to re-arm.

Fixes:

- The first dispatch after a landing is no longer refused for a cold derivation. The dispatch wall's
  bound on the project's impact command is 20 seconds, its registration 25 and its own deadline 22 (they
  were 10, 15 and 12), because a cold derivation took 8.5 to 10.3 seconds on an idle machine and more
  under load; `ready` also warms the cache after a landing moves a checkout.
- `proof-add floor`'s refusal is no longer cut at 400 characters, which had dropped the list of suites it
  asks you to run.
- A suite run by `tests/run.sh` no longer inherits `BIONIC_GATE_DIR`, so a runner started under a leaked
  store no longer reports a stale timing bound as a failure.
- A full run leaves `tests/timing.tsv` as it found it unless `--write-timing` is given, so its stamp
  reads `dirty=0` and `proof-add floor` accepts it.
- The finding and debt line grammars in `payload/context/severity.md` and `steps/6.md` state the
  `<path>:<line>|-` alternation as a choice with an example. A reader that copied it whole wrote a line
  the parser refused, and the exam scored that as a miss.

Known limits, carried to the next release:

- Known limit: the impact map is measured unsound. The planted-edit proof (tests/impact.test.sh §F,
  made real in this release) reddened suites the map never named on every class it reached before
  the release: 2 for a hook, 15 for a payload library, 2 for a tests/lib helper
  (record/wave-30-efficiency/T39-planted-edits.log). Until the map's edges are fixed (1.14.1), a
  bounded proof on the map is not to be relied on: the release floor is the full run, and a writer's
  landing proves only the suites it ran. The map still widens a writer's budget.
- Known limit: task-scale plans (`current: T<n>`, the `id | intent | rigor | description | status |
  worktree` ledger) are not recorded by `launch-sync`, refused by `task-set` and `ledger-add`, and
  misread by the tick's ready set; the hand workaround and the fix are in
  ideas/task-scale-launch-sync-and-ledger.md (1.14.1).
- Known limit: the 1.13.0 limits that this entry does not restate stand as written there.
- Known limit: the auditor is not pushed the severity scale, so its `result` follows its verdicts, not
  the scale; readers holding a code question, and the exam's readers, grade by the scale (Known limit 71
  of 1.13.0, restated).
- Known limit: `ready` holds a `landing` admission while it proves a row but does not export it as
  `BIONIC_GATE_ADMIT`, so a suite that drives the real runner under `ready` asks the gate again, and that
  nested ask has no bound (Known limit 72 of 1.13.0, its workaround corrected). Pointing the gate store at
  a throwaway directory does not work around it: in an empty store the nested ask waits on the unfinished
  landing admission, which waits on it, and exits 75. Land such a row by hand with
  `land <tree> --by-hand --reason '<why>'`, or prove it with `BIONIC_GATE_ADMIT` exported from the landing
  admission or one seeded cost record in the store.
- Known limit: an evidence verdict's `result` moves with rigor (Known limit 74 of 1.13.0, with its missing
  clause). At `single` the critic holds `evidence` with the severity scale: a REFUTED rated S3 or S4
  registers `flag`, and so does an S2-off REFUTED. At `double` the auditor holds `evidence` without the
  scale, so the same REFUTED registers `fail`; the auditor limit above is the reason.
- Known limit: `tests/impact.test.sh` §F, which is opt-in and outside the gating roster, proves nothing
  at this release. Its roster read matches no line of `tests/run.sh` because the runner derives its roster
  from the tests directory, so it reports `roster: 0 suites` and its complement never runs for any file
  class. Its plant of `tests/run.sh` also fails, because the witness it names stays green. The gating
  sweep in the same suite is the proof of the map; §F is not.
- Known limit: a detached run whose command waits on a gate that never admits has no ceiling of its own.
  The caller's timeout, `wait --for` and `stop-run` are the bounds.
- Known limit: the background warm that `ready` starts after a landing has no ceiling, so a hung impact
  command leaves a background process behind; and it is live only once the installed plugin carries it, so
  the landing that ships it does not warm.
- Known limit: the tick does not name a starved queue (pending rows, room at the gate and nothing ready
  for two ticks) and does not require an answer per held row. One earlier run's record showed no such turn
  in 573 turn ends, so it was not built; a held row is answered by `task-set`, `task-split` or
  `decline --on`.

## 1.13.0 — 2026-10-07

A row of work now lands by one line, `spawn-worktree.sh ready`, and a person lands one by hand with
`land <tree> --by-hand --reason '<why>'`. Width follows the machine's own load, read at one gate and
bounded by a share you can set. Every review finding is rated by a written scale, and the rating
decides whether it is fixed, deferred or noted. A project can declare its own floor. This is a minor
release: it adds verbs, configuration keys and plan facts, and refuses actions that were not refused
before. Nothing a project already relies on is removed, and `canonical_sdlc_version` stays 14. A run
open at upgrade continues on its 1.12.0 plan with no edit. The landing line has not met a real burst
before this release.

What you will notice:

- **One line lands a row.** `spawn-worktree.sh ready`, said from a row's own tree, builds the row on
  the working branch and on the rows ahead of it, runs the suites the row lands on through the
  gate, and publishes when they are green and the row is first in line. It prints
  `LANDED <row> <commit>`, then the acts still owed, in the order to do them:
  `landed <row> <commit> — owed: complete task <row>, then stop <name>` (exit 0). A red suite returns
  the row, `RED <row> <suite> <log>`, and moves nothing; the log is kept under the record
  directory's `line/`. A row that conflicts with a row ahead is returned with `CONFLICT <row> <files>`,
  a row whose range commits `.bionic` with `GUARD <row> <path> <commit>`, and a row that waits
  for the gate with `WAITING <row> — run again: <the same command>` (exit 75), its place kept.
  `ready --within <seconds>` never starts a suite whose usual time is more than the time left. A
  row proved on the candidate of a row ahead is stopped, rebuilt and proved again when that row is
  returned, so a refused row never holds up or leaks into the rows behind it. No writer runs a
  proof for the landing; `ready` makes its own.
- **A red means what the line can prove.** A suite killed by a signal, unable to start, or ending
  with no verdict line is run again, and a second such run stops `ready` with
  `STALLED <row> <logs>` (exit 70). A red whose failing lines all fail at the accepted head too,
  line for line and counted, is the branch's, not the row's: the row lands, and the tick says
  `standing … at <head>` once. A row that declared `Lands-red: <suite>` lands red on that suite
  alone, printing `DEBT …`; its debt is written before the fast-forward and voided if the
  fast-forward fails. The tick prints each standing red and each stalled entry once, with its logs.
  `ready --within 08` means eight seconds, and a `BIONIC_LINE_POLL` that is no number falls back to
  one second.
- **A hand landing is a person's act, and it is recorded.** `spawn-worktree.sh land <tree>` on its own
  refuses and names both ways to land. `land <tree> --by-hand --reason '<why>'` publishes through
  the line's one lock and records the git user, the time and the reason on the landing record and on
  the row's `- T<n>:` line. A subagent's hand landing is refused by the Bash wall. A plain `git merge`
  of a row's branch into the working branch is counted: the next read of the line marks the row landed
  by git, and a row tree with no commit of its own is not counted as landed by a merge. A publish waits
  (`HELD`) while a suite runs in the checkout that holds the working branch, and stops (`MOVED`) when a
  real checkout moved during the run.
- **The landing writes its own plan row.** A landing sets the row `landed`, adds its step-line text and
  its ledger line, and marks the agent's roster row, in one write of the plan. If the plan changed
  under that write, `ready` prints `PLAN-UNWRITTEN <row> — published <commit>; the plan row is not
  written: run row-landed <row> <commit> <at> from the main thread`. `stop-orders.sh standdown` now
  reports each open row's tree as it stands and lands nothing; `stop-orders.sh stopped <name>`
  closes a landed row and removes its tree when its head is in the landed commit.
- **The share.** `session-poker.sh share` prints the machine's share of its own resources and
  `share <n>` sets it, 1 to 100; 80 is the default. Setup offers to write it, `/bionic:remove` takes
  the file out on a yes, and `/bionic:doctor` reports the share, whether it came from the file or the
  default, and the gate's own row.
- **A plan no longer needs a `parallel-budget:` line, and the probe's number caps nothing.** Step 0's
  probe is an estimate. A `parallel-budget:` line caps writers only when marked `source=user` or
  `source=override`; `session-poker.sh budget writers=<n> '<reply>'` on a plan with no line writes
  `parallel-budget: writers=<n> source=user`. The dispatch wall no longer counts worktrees and no
  longer warns about a plan with no budget line, and the Step 3 card reads writers only from a
  person's cap and says "writers not declared" otherwise. `spawn-worktree.sh create` refuses when free
  disk is under the largest tree.
- **Width comes from the gate.** The Patrol's tick prints one gate line,
  `poker: gate share=<n> used=<n>% load=<1m>/<5m> of <cores> promised=<n> admitted=<n> waiting=<n> room=<yes|no>`,
  and, while memory is over the share, `poker: over share — used=<n>% admitted: <keys>`. The fill asks
  the gate once per ready writer row and stops at its first no; the only cap is a person's. The rung,
  the two holds, the emergency block and the kill floor are gone.
- **Every heavy command asks the gate.** The Bash wall wraps a suite, a build or a drill in
  `booked.sh`, which asks the gate before it runs; a command the gate does not admit in its time
  exits 75 with the line to run again, nothing run, never a kill. A timing check
  (`BIONIC_QUIET=1` or a `# runner: solo` marker) takes the whole machine, and a disturbed passing run
  reports `void`. Doctor shows the gate's row.
- **The Stop wall's owed count reads the gate store once.** It no longer forks a grep per request file
  per writer, so it stays under the Stop hook's timeout however many requests have piled up. Ended
  gate requests older than `BIONIC_GATE_KEEP` seconds (default one day) are removed. A request whose
  holder is gone is no longer counted as running, and the check reads a store of any size.
- **The run prints its own numbers.** `session-poker.sh landing-report [--rows] [<plan>]` prints the
  run's landings by kind, the minutes from each row's first `ready` to its landing (median, p75, max),
  its suite runs by outcome, how long runs waited for the gate and how many were killed. A row's
  runs are counted by the commits that row built, so a row that waited behind another does not show
  the accepted head's run as its own. The tick prints the line above its decision line, on every tick
  that is not `unchanged`; a passing `release-check` prints it with one line per landed row; the
  continuation close-out writes carries a `## Landings` section. A run whose record predates the
  line reads `unmeasured`, not zero. Nothing decides on any of it.
- **Every review finding is rated, and the rating is a rule.** A reader dealt the scale
  (`payload/context/severity.md`, pushed beside the code questions' checks) rates each finding
  S1 to S4 and `on` or `off` by whether a user who follows what the run ships meets it. The table
  decides: an S1, and an S2 a user meets, are fixed; an S2 a user does not meet, and an S3 a user
  meets, are deferred; an S3 a user does not meet, and an S4, are noted. A
  review pushed the scale is registered only when it states `findings: <n>` and one
  `finding: <n> <S1-S4> <on|off> <path>:<line>|- <title>` per finding; its `result:` is the one its
  findings derive, and a written `priority:` that differs from the table is refused. Registering a rated
  review writes a `deferred:` line for each finding the table defers and a `check:` line for each
  finding the reader could not settle; the tick prints `poker: FINDING <record>#<n> <S> <reach>
  <priority> "<title>"` for each. A review from a reader that was not pushed the scale registers as
  in 1.12.0.
- **A deferral is held to its debts.** `session-poker.sh finding-stated '<record>#<n>' '<sentence>'`
  writes a deferred finding's one changelog sentence onto its plan line, and `release-check` prints each
  deferral as `stated` or `unstated` against `CHANGELOG.md`, refusing nothing for it. Close-out carries
  the run's own and inherited deferrals into the continuation under `## Deferrals`, including a
  continuation that already has that section, and the next Step 1 card lists every deferral of the
  newest continuation until the requirements file's `## Inherited deferrals` section disposes of each:
  `adopted: <id> as REQ-<n>`, `again: <id>` or `closed: <id> <reason>`.
- **A finding the reader cannot settle owes a check, and a move is the user's word.**
  `session-poker.sh finding-check <record>#<n> settled <S> <reach> | refuted | unsettled <check record>`
  settles the check an `unsure:` finding owes. A check record sits under the record directory, names
  its writer with `written-by:`, and is refused when that writer is the finding's reviewer or the
  code's writer. `current 8` waits on every open check. A settled check re-rates its finding at every
  read, and the commit wall reads a review's result the way `current 8` does.
  `session-poker.sh finding-move <record>#<n> <defer|fix> '<the user's words>' '<why>'` moves a
  finding across the line, on the main thread only, and only on words the user typed in this session,
  as whole words in a prompt: a pasted block, a tool's result, a teammate's or another session's
  message, a hook's context and the orchestrator's own text are not the user's. A quote is at least
  three words, or the user's whole prompt (a slash command's arguments, for a slash command). An S1
  is never moved to defer.
- **A record path registers one pass.** `proof-add review` refuses a record path a second time for
  another pass, once a check, a deferral or a move is written on it; a second pass is written to a
  new record path. The commit wall derives a reading's result only from Step 6 on and in one pass, so
  a commit at Step 4 no longer pays for every reading (17 seconds with 88 checks before; 0.7 seconds
  now).
- **The reader exam passes a sample only on a declared finding the table sends to fix.** A reader's
  answer to a defect sample must carry a `finding:` line for the key's file at a rating the key
  admits; a description alone is `missed`. A stale sitting is marked `stale:` and a re-sit is owed.
- **Review rigor is `low`, `medium` and `high`.** `low` is `tested`, `medium` is `peer-reviewed`
  and `high` is `audited`: the tool reads either word as the same level, and a file carrying an old word
  is read as it is and never rewritten. A run is announced as `<intent> · <level> rigor · <scale>`
  (for example `build · high rigor · wave`), followed by the line `card.sh rigor` prints, such as
  `review rigor: high (three independent readers)`.
- **A dispatched agent runs a suite through one door.** In a project whose `tests/run.sh` takes
  `--only`, `tests/run.sh --only <suite>[ <suite>…]` runs just the named suites with the full run's
  interpreter pin, environment, walls and one gate ask each, and a dispatched agent's bare
  `bash tests/<suite>.test.sh`, in any form, is refused with one line naming it. The classifier now reads
  a suite run through a `for` or `while` loop, a variable or a binding. A suite run by hand whose
  interpreter pin cannot be built stops with exit 2, naming the pin's path and the reason, where it used
  to run unpinned. The door is the shape from 1.13.0 on: a 1.12.0 wall reads `tests/run.sh --only` as the
  full tree, so until the new plugin is installed a project runs a suite by its file path.
- **The interpreter pin is judged along its whole path.** The pin is refused under a directory another
  user can write, replace or add entries to (including by a macOS or Linux ACL), under a parent
  that group or others can write and that has no sticky bit, through a directory owned by another user,
  or at a pin root another user planted, even one swapped for a link while it was built. A temp
  directory or any directory on the path that does not exist, a relative root or a relative
  `TMPDIR` is refused; the refusal says to set `TMPDIR`. The pin builds again inside an unprivileged
  user namespace (bubblewrap, a Nix sandbox, `unshare -U`), where a host `/tmp` bound into the sandbox is
  still refused because the sandbox's tmpfs root reads as the user. A root that vanished between two
  checks is refused, and the pin's entry on `PATH` is physical.
- **A brief names its row and its suites.** The brief scaffold carries `Row: <id>` and
  `Lands-on: <suite>[, <suite>]` (or `Lands-on: none <reason>`), and `Expected artifact:` takes a bare
  file name. A dispatch is bound to one row: the row its `Row:` names, else the row its agent name
  matches; a `Row:` that names a different row than the name matches is refused, and so is a name that
  matches more than one row with no `Row:` to say which. `ready` proves a row on the suites the walls
  read for it, so a row widened by `amend` lands on the widened set and a run adopted after `/clear`
  lands by `ready`; `run.sh` in a suite list is refused naming its key.
- **A dispatching turn keeps the task list honest.** A turn that dispatches plan rows must set each
  dispatched row's task entry in progress before it ends; the turn-end wall counts those updates
  against the rows the turn launched and refuses the turn once when there are fewer.
- **A dispatch the roster cannot record is refused, and an agent the roster never saw can be stopped.**
  An unwritable roster, a roster path that is a link, a launch row that does not build, and a
  dispatch wall that has not finished 3 seconds before the harness would cancel it each refuse the
  dispatch instead of admitting it; the stop guard refuses a stop it has not finished judging 3
  seconds before its own timeout. `stop-orders.sh unrostered <name> '<why>'` is the orchestrator's one
  word for a listed agent the roster never saw: honoured once, written to the roster as a closed row,
  and only for a name no roster of the project (this session's, a predecessor's, a dead session's)
  holds. A read-only role launched from inside an agent prints
  `bionic: dispatch admitted without a roster row — …`: it never had a row, and now says so.
- **A project declares its own floor.** A project declares its floor with `floor: <command>` in
  `.bionic/config.yaml`; `floor-run` runs it and `proof-add floor` accepts its log; `floor-attestation: user`
  accepts the user's attestation record; a project with neither keeps the `tests/run.sh` rule. The log
  `floor-run` writes opens with `head=<40-hex> dirty=<n> rc=<n>`, and `proof-add floor` judges it by that
  line alone: the head is the working head, the tree was clean, the floor passed. An attestation record is
  any file under `record/` holding a flush-left `head=<40-hex> dirty=0` line naming the working head and a
  `floor-attested-by: <who> <when> <what ran>` line. The tool checks the contract, not the runner's output.
  `floor-run` writes no plan and no proof, so a dispatched writer may run it.
- **Step evidence is written by a verb.** `session-poker.sh step-field <N> <key>=<value>` writes or
  replaces one field of a step's evidence block (`head`, `cmd`, `pass`, `total`, `output`, `merge`,
  `worktree-removed`, `adr`, `share`) through the plan transaction, and `current 4` on a wave plan
  records `share: <n>`. `finding-check` finds the code's writer by the `Files:` matcher and counts
  every agent the row carried.
- **Setup and remove keep a record of what they install.** Setup, and a route's mid-session offer,
  write each tool they install to `~/.claude/bionic/installed` (name, kind, time, bionic version).
  `/bionic:remove` offers to remove a tool that record names and removes it on a yes; a tool with no
  line is still named with its by-hand command and left alone. A recorded Playwright browser or pnpm
  store entry is named as bionic's but left in place, because other projects share the cache.
  `/bionic:doctor` has an INSTALL RECORD section listing what bionic installed; a name bionic no
  longer knows reads `unknown`. This retires the limit 1.12.0 listed on the missing record: a tool
  installed before this release has no line, so remove keeps naming it for removal by hand.
- **Guards.** The `.bionic` landing guard's fix now ends "say ready again" and says nothing of
  stamps; for a submodule link under `.bionic` it names the commit that added the link, and its fix
  takes the link out of the index. A shell script's `case` arm with no opening paren inside `$( … )`
  and bash 3.2's two heredoc hazards are found by a new suite, `tests/shell-lint.test.sh`, which also
  loads every library under `/bin/bash`. The doctrine is rewritten for one landing line, one gate and
  one door.
- **The test runner runs on the latest Sonnet.** The `test-runner` role runs on the latest Sonnet
  (it was Haiku), effort unchanged. Its reports are relied on for the floor, and Haiku's were not
  reliable enough.
- **The evidence checks ask for finding lines.** The evidence checks file asks for finding lines and
  grades `result` by the severity scale when the scale is pushed with the checks, as the other two
  checks files do.
- **For contributors.** The three slowest suites were timed alone and one cut landed, about 2% of the
  slowest; the target of a third off each missed, and the measured costs lie in the hook and door
  drives the rows run, recorded with their numbers for the next release.

Newly refused:

The refusals of the poker's, the stop script's and the worktree script's verbs name a path, a head or a
record, and run past 100 columns; the walls, the Stop wall, the dispatch wall and the stop guard keep
the first line of a refusal to 100.

- `spawn-worktree.sh land <tree>` on its own:
  `land: the line lands a row with "ready"; a person lands one with "land <tree> --by-hand --reason '<why>'"`.
- A hand landing with no reason, or a reason holding a `|` or a line break:
  `spawn-worktree: REFUSED reason=no-reason path=<tree> — a hand landing says why: land <tree> --by-hand --reason '<why>'`,
  `spawn-worktree: REFUSED reason=reason-unwritable path=<tree> — the reason holds a | or a line break; say it on one line without |`.
- `ready` from a place that is not a row's tree, on a detached head, or for a row with no launch line or no
  suites to run:
  `spawn-worktree: REFUSED reason=not-a-tree path=<cwd> — run ready from the row's own tree`,
  `spawn-worktree: REFUSED reason=no-launch-row row=<row> roster=<path> — ready reads the row's suites off the roster row the walls read`,
  `spawn-worktree: REFUSED reason=no-lands-on row=<row> name=<name> <key>=<value> — no suite to run; land <tree> --by-hand --reason '<why>'`.
- A landing that cannot be recorded, or whose fast-forward fails:
  `spawn-worktree: REFUSED reason=record-unwritable why=proofs-unwritable path=<rec> branch=<b> — the landing record cannot be written, so nothing is published; make it writable, say ready again`,
  `spawn-worktree: REFUSED reason=publish-failed row=<r> branch=<b> candidate=<c> checkout=<co|<none>> — the fast-forward did not go through and nothing is published; say ready again`,
  and, for a declared red's debt that cannot be written,
  `spawn-worktree: REFUSED reason=debt-unwritten why=proofs-unwritable suite=<s> path=<rec> row=<row> — the declared red's debt cannot be written to the landing record (<saw>), so nothing is published; make it writable, say ready again`.
- A row that does not merge onto what is ahead of it, or that left the line:
  `spawn-worktree: REFUSED reason=conflict branch=<b> onto=<o> files=<f,…> — the row does not merge onto what is ahead of it; merge <onto> into the tree, land again`,
  `spawn-worktree: REFUSED reason=not-in-line branch=<b> — the row left the line before its publish (git log <onto>)`.
- A landing whose range adds `.bionic`:
  `spawn-worktree: REFUSED reason=bionic-committed path=<p> commit=<12-hex> branch=<b> onto=<o> fix='git -C <tree> <remedy>, say ready again' — a committed .bionic, merged, replaces the project's .bionic directory; nothing is merged, the tree is kept`.
- `spawn-worktree.sh create` when free disk is under the largest tree:
  `spawn-worktree: FAIL reason=disk-low free_kb=<n> largest_tree_kb=<n>`.
- A writer dispatch that binds a plan row and names no suites to land on, a `Lands-on:` with no reason,
  a suite outside `Suites:`, or a `Row:` naming no plan row:
  `bionic: dispatch refused — the brief has no Lands-on: line (add Lands-on: <suites> or none <why>)`,
  `bionic: dispatch refused — Lands-on: none gives no reason (write the reason after none)`,
  `bionic: dispatch refused — Lands-on: <suite> is outside Suites: (name a suite the row runs)`,
  `bionic: dispatch refused — Row: <id> names no plan row (name a ## Tasks row id)`.
- A `Row:` that names another row than the agent's name matches, and a name that matches more than one row
  with no `Row:`:
  `bionic: dispatch refused — Row: <id> is not the name's row <id> (rename or drop Row:)`,
  `bionic: dispatch refused — the name matches rows <id>, <id> (add Row: <id>)`.
- A dispatch the roster cannot carry:
  `bionic: dispatch refused — the roster cannot be written (make it writable)`,
  `bionic: dispatch refused — the roster path is a symbolic link (remove the link)`,
  `bionic: dispatch refused — the launch row did not build (run /bionic:doctor)`,
  `bionic: dispatch refused — the wall ran out of time (dispatch again)`.
- A stop the guard cannot finish or record:
  `bionic: stop refused — the stop guard did not finish in 7 s (stop again)`,
  `bionic: stop refused — the stop could not be recorded (make the roster writable)`;
  `stop-orders.sh unrostered` for a name some roster of the project holds, or a reason carrying a `|` or
  a line break:
  `stop-orders: REFUSED — <name> is on roster <id>'s row <status>.`,
  `stop-orders: REFUSED — the reason holds a | or a line break; say it in one plain line.`
- A dispatched agent's bare suite run, in a project whose `tests/run.sh` takes `--only`:
  `bionic: suite-run refused — use tests/run.sh --only <suite file> (one door)`; and the interpreter pin,
  by hand: `resolve-roots.sh: no interpreter pin at <root> — <why>; remove <root> or set TMPDIR, then run again`.
- The end of a turn that dispatched plan rows while fewer of their task entries were set in progress:
  `bionic: stop refused — a dispatched row's entry is not in progress (TaskUpdate each to in_progress)`.
- A review pushed the severity scale, registered with `proof-add review`: the reading is refused, and the
  plan unchanged, when it carries no `findings:` line, gives a count that is not the number of
  `finding:` lines, rates a finding outside S1 to S4 or a reach other than `on` or `off`, names no
  `<path>:<line>` or `-`, sends a finding to fix without a `shown:` command or an `unsure:` line, writes
  a `priority:` the table does not give, or says a `result:` its findings do not derive; each line
  begins `poker: REFUSED — the reading <record> …` and says what to write. For `structure`, a `check:` that answers
  FAIL beside no finding to fix, and a finding to fix beside no FAIL check, are refused the same way.
  A record path registered again for another pass:
  `poker: REFUSED — <record> is already registered at <12 hex>, not <12 hex>: write the pass to a new record path. The plan is unchanged.`
- `session-poker.sh finding-check`: refused, with the plan unchanged, for a check the plan does not owe, a
  check already settled, a check record that is missing, a link, outside the record directory, with no
  `written-by:` or written by the finding's reviewer or the code's writer; and `current 8`:
  `poker: REFUSED — current: 8 waits on each check a finding owes; these check: lines are open (no settled=, no refuted):`.
- `session-poker.sh finding-move`: refused, with the plan unchanged, for a finding the plan does not register,
  a finding its check refuted, an S1 moved to defer, a repository with no `git user.name`, a session whose
  transcript cannot be read, and words that stand in no prompt the user typed in this session:
  `poker: REFUSED — the words "<words>" stand in no prompt the user typed in this session; a move is the user's own word, quoted from a prompt they typed. The plan is unchanged.`
  and a quote too short to be a decision:
  `poker: REFUSED — the words "<words>" are too short to be the user's decision; quote at least 3 of their words, or their whole prompt. The plan is unchanged.`
- `session-poker.sh floor-run` for a project that declares no `floor:`, for a plan whose working branch no
  checkout holds, and for a floor that moved the working checkout while it ran; `proof-add floor` for a log
  whose head is not the working head, whose tree was dirty, whose floor did not pass, or whose first line
  is not the line `floor-run` writes, for an attestation that names no head or no `floor-attested-by:`
  line, and for a `floor-attestation:` value other than `user`:
  `poker: REFUSED — this project declares no floor: in .bionic/config.yaml; its floor is tests/run.sh, whose log proof-add floor reads. Nothing was run.`,
  `poker: REFUSED — the floor (<cmd>) moved the working checkout <co> while it ran (<what moved>); no log was written. Put back what it changed and run floor-run again.`,
  `poker: REFUSED — the run in <ev> read head <sha12>, but the working branch is at <head12>; run it again on <head12> and cite that log. The plan is unchanged.`,
  `poker: REFUSED — the floor in <ev> did not pass (rc=<n>); fix it, run floor-run again and cite that log. The plan is unchanged.`
- `session-poker.sh step-field` for a value with a line break, a key outside the nine, a step with no line, a
  Step 9 block, or a step line that itself carries the key:
  `poker: REFUSED — a step field is one line, and the value has a line break; the plan is unchanged.`,
  `poker: REFUSED — '<key>' is not a step field; the plan is unchanged.`,
  `poker: REFUSED — the plan has no Step <N> line; step-line writes it first. The plan is unchanged.`,
  `poker: REFUSED — the Step 9 block is close-out's to write (scripts/close-out.sh).`
- `session-poker.sh share` with a value that is not a whole number from 1 to 100:
  `poker: REFUSED — share <value> is not a whole number from 1 to 100; the share is unchanged.`
- `session-poker.sh finding-stated` with a sentence that is blank or a `<record>#<n>` that is not one is a
  usage error; `close-out` over a continuation whose inherited deferrals cannot be read:
  `could not read the deferrals this run inherited (card.sh inherited) — no continuation written`.
- `card.sh step1` when a disposal names a deferral the newest continuation does not carry:
  `card.sh: step1 refused — a disposal names a deferral the newest continuation does not carry`.

Upgrade, for a plan already in flight:

- Upgrade the plugin and keep working. A run open at upgrade keeps its plan as written: nothing is
  edited, a tree holding a stamp is landed by `ready`, which ignores stamps, and the plan's bytes
  outside a row's own lines are unchanged by `ready`, a tick or a hand landing.
- A row dispatched under 1.12.0 carries no `lands_on=` on its launch line. `ready` for it refuses
  `no-lands-on`, naming the hand landing, and the dispatch wall refuses the next unlabelled writer brief
  that binds a row, naming the line to add: its next writer dispatch that binds a row needs a
  `Lands-on:` line.
- A plan written under 1.12.0 with a `source=probe` budget line keeps working; the line caps nothing,
  and a `source=user` or `source=override` line still does.
- The Patrol prompt stays at version 6; there is nothing to re-arm.
- You may set a share (`session-poker.sh share <n>`) and declare a floor in `.bionic/config.yaml`.

Fixes:

- A request the gate lists as `killed` includes one that ended on a signal exit over 128 (such as the
  143 of a rollover kill), matching what the landing report counts.
- A red whose failing lines all fail at the accepted head is compared line for line and counted, not
  as a set.
- A suite run from the main checkout as `cd <tree> || exit 1; …` records the tree it runs in, so it no
  longer makes the main checkout look busy to `land`.
- The interpreter pin no longer refuses a shared sticky `/tmp` on a Linux host with `getfacl`, where
  every hand-run suite and `tests/run.sh` exited 2.
- The stop guard reads a long roster in one pass; on a roster of hundreds of rows it used to run past its
  own deadline and refuse every stop with `stop again`.

Known limits, carried to the next release:

- Known limit: `lib/gate.sh` and `close-out.sh` each define a function named `gate_ask` with different
  arguments; no shipped path loads both in one shell, and the next wave renames one.
- Known limit: a whole-machine run asked of the gate is passed by every later ask while anything is
  admitted, so on a busy machine it may wait a long time; the previous quiet marker drained the machine
  first.
- Known limit: a hand landing that waits behind another row rebuilds its candidate every fifth of a
  second and records each rebuild; a long wait writes many lines.
- Known limit: when no landing tree is free, a publish runs the project's release check in the main
  checkout rather than in a tree pointed at the accepted head.
- Known limit: after a timed-out ask, an agent that asks again for the same command may resume the newer
  of two waiting places and leave the older one behind.
- Known limit: when two sessions dispatch a reader of the same name, the registration may read the other
  session's roster row to decide whether finding lines are required.
- Known limit: a structure record with a doubt (FLAG) and no finding meets two refusals that disagree on
  the result to write; write `pass` and no FLAG, or a finding for the doubt.
- Known limit: when a reader's start could not be matched to one roster row and the plugin lacked one of
  its context files, the roster row may record that file as pushed although it was not.
- Known limit: a structure reader whose finding to fix sits under no check's failing case is refused at
  registration; answer FAIL on the nearest check.
- Known limit: a structure check the text itself answers FLAG, with no finding written, is refused at
  registration; write the doubt as a finding.
- Known limit: a row proved on top of an unaccepted row ahead is returned red when the row ahead's own
  change caused the failure.
- Known limit: the `WAITING` line's run-again command must be run from the row's own tree.
- Known limit: a suite killed by `--kill-after` or a signal is recorded as that suite's cost — the
  truncated run's seconds, not a full run's — until the next complete run replaces it.
- Known limit: `release-check` prints its deferral stated/unstated lines only when the project declares a
  `release-check:` command; a project without one sees no line.
- Known limit: the Step 1 card tells the run's own continuation from its predecessor's by the
  requirements file's name (`<wave slug>.requirements.md`); a requirements file named otherwise can make
  the card read the run's own continuation as the predecessor and list no inherited deferral.
- Known limit: the Step 1 card takes the newest continuation under `record/` as the predecessor even when
  it carries no `## Deferrals` section — a continuation written before its run's close-out, or left by an
  abandoned run — and then lists no inherited deferral.
- Known limit: the tick's told memory for standing reds and stalled entries
  (`.bionic/tmp/line-told-<session>.state`) is not among the session-state classes the Patrol's sweep and
  dead-session walk know, so it is never swept.
- Known limit: when close-out cannot read the deferrals a run inherited, `run` refuses after its worktrees
  are removed and its tmp wiped, and `check` exits 2 instead of reporting the refusal it would make.
- Known limit: `/bionic:doctor`'s gate row samples the gate, which takes the gate's lock and may write
  the store (an idle marker, or the end of a dead holder's request) — the same writes the next gate call
  would make.
- Known limit: the writers a session has launched but not yet asked the gate for are counted by that
  session alone; two sessions on one machine can each offer into the same room.
- Known limit: `standdown` reports a landed row's tree as standing only when the tree is at the
  conventional path (`.worktrees/<lower-cased name>`); a tree at another path is still found and removed
  by `stopped`.
- Known limit: the `PLAN-UNWRITTEN` line after a hand landing names the `row-landed` call without its
  `--by-hand <who> <why>` part; add it by hand so the plan keeps the hand landing's text.
- Known limit: when the plan changes under `row-landed`'s write, the write is refused once and not
  retried; `ready` prints `PLAN-UNWRITTEN` and the `row-landed` call to run from the main thread.
- Known limit: the reader exam's scorer reads a record's `result:` line as written on a clean sample,
  where the registering verb derives it from the findings.
- Known limit: a sitting marked `stale:` is pinned as it stands, including any `missed` line it
  carried.
- Known limit: the admit-not-require sample's key admits a finding on the defect's two files or on the
  matrix row the verdict refutes; a finding placed on the evidence file, the test or `-` scores missed.
- Known limit: the exam's briefs ask a reader to read the scale and checks files from the plugin copy by
  path, outside its project; a session that cannot read outside its project needs them inlined — at
  wave-28's sitting every headless reader could.
- Known limit: a suite run by `source tests/<suite>.test.sh` or `. tests/<suite>.test.sh` from a
  dispatched agent passes the Bash wall with no refusal, wrap or stamp; only the spellings the classifier
  reads meet the door.
- Known limit: the suite shim decides the gate request's tree and the stamp's tree separately — a command
  that opens with `cd <row tree>` and passes no `--stamp-dir` records the request against the row tree
  and the stamp against the tree it was started from; the doctrine's form always passes `--stamp-dir`, so
  a writer following the doctrine's suite-call form never meets it.
- Known limit: the brief's bare-file-name rule can read a word of prose with a dot — `i.e.`, `e.g.`,
  `Node.js`, or a file the brief only mentions — as a second deliverable and refuse the dispatch as naming
  several paths; write the deliverable as the one path and keep such words off the `Expected artifact:`
  line.
- Known limit: the interpreter pin's ACL reader on Linux (`getfacl -p`) is proved through a stub only; on
  a real Linux host it is unverified.
- Known limit: a successor instance with no `row=` label and no ledger or Tasks cell naming it is not
  counted as the code's writer.
- Known limit: the task list's dispatch-turn duty counts only a main-thread `TaskUpdate` set to
  in_progress; a session without the task tools is refused once on every turn that dispatches a plan row,
  and the plan-ledger write the refresh duty accepts as its fallback does not satisfy the dispatch duty —
  stop again to proceed.
- Known limit: the suites that drive the real runner (`runner-width` §2b, `interpreter-pin`, `framework`)
  ask the machine's real gate store, leaving test requests and test-only cost keys in
  `~/.claude/bionic/gate/`; after a run, a command the gate has never seen may read a near-zero cost from
  those keys instead of running alone — delete the store's `cost/` test keys, or run the suites with
  `BIONIC_GATE_DIR` pointed at a throwaway store.
- Known limit: a `moved:` line written by hand on the plan, with words nobody typed, is honoured by every
  read exactly as a line the verb wrote; the proof of the user's word is made when `finding-move` writes
  the line, not when the line is read.
- Known limit: the landings figures count only landings the line recorded as events; a run whose record
  predates the line, or straddles it, prints its later landings as the run's.
- Known limit: the landings line's `red-then-green` figure counts a flake the line does not yet record — a
  red re-run green on the same candidate — and reads 0 until the line records one (a red is judged, not
  re-run); the figure's definition or removal is the next wave's.
- Known limit: when a hand `git merge` of a row is counted while the row's own suite is still running, the
  landings line counts the accepted head's run too (red=2 where the truth is 1).
- Known limit: the landings line's gate figures count requests still in the store; a run longer than
  `BIONIC_GATE_KEEP` (default one day) prints the last day's.
- Known limit: a reused agent name whose earlier instance is still listed can be read by `ready` as the
  current row; give each instance its own name (`<name>-b`), as the dispatch doctrine says.
- Known limit: the move's proof counts words as space-separated runs of letters, digits, `_`, `-` and
  apostrophes; in a script written without spaces, quote the whole prompt — a script-aware count is the
  next wave's.
- Known limit: a request file edited by hand to a non-decimal `admitted=` aborts `gate_end` with the lock
  held; the gate never writes one — the next wave reads it through `_gate_num`.
- Known limit: the dispatch wall and the launch record match an agent name by two rules that agree on
  every name the Agent tool accepts; a name with a comma or a leading `-`, which the tool refuses, would be
  read differently by the two.
- Known limit: a hook that outruns its timeout under load is cancelled by the harness and the action is
  admitted unjudged; the dispatch wall and the stop guard now refuse at a deadline instead, the other
  hooks do not yet.
- Known limit: the deadline of the dispatch wall and of the stop guard is a trap that bash runs only after a
  running `$( … )` returns, so a slow substitution can outlast the registration and be cancelled and
  admitted as before.
- Known limit: when the dispatch wall's deadline fires while it waits on a project's impact command, the
  command keeps running with no bound and leaves its temp file in `TMPDIR`.
- Known limit: a request number is reused after the gate prunes a gone request, so an orphaned waiter may
  admit a newcomer's request, which then waits for ever; interrupt the waiter.
- Known limit: a declared debt (`Lands-red:`) survives `adopt` but not a later `hold` or `amend` of the
  adopted row; re-declare it by `amend` after such a copy.
- Known limit: when a project's impact command hangs, the dispatch wall may report its own deadline
  instead of the impact command's; declare `Suites:` to bypass the command.
- Known limit: an agent whose only roster row sits in a symlinked or unreadable roster file can be
  stopped as unrostered.
- Known limit: a name that a swept-not-yet roster holds as closed cannot be stopped as unrostered; use
  `stop-orders.sh order` or wait for the sweep.
- Known limit: a pin root carrying a C1 control byte (0x80–0x9f) is printed raw in the seam's reason line;
  it is refused all the same.
- Known limit: a pasted block that never closes leaves its text counted as the user's words.
- Known limit: `deferral_fold` returns nothing without jq.
- Known limit: a pasted block containing a `</pasted_content …>` close inside its text is cut at that
  inner close; the remainder counts as typed.
- Known limit: quote the user's words without the typographic quotes that surround them; a `’` inside a
  word (`don’t`) is fine.
- Known limit: a suite call that carries a `$( )`, a pipe, a `&`, a backquote or a subshell between its
  `cd` and the suite may be stamped against the main checkout, and so may the `> "$LOG"` redirect form, a
  `cd "$VAR"`, a `cd` behind `||`, and a variable assigned in the call and used in the suite segment; keep
  the call in the doctrine's suite-call form
  (`cd <tree> || exit 1; LOG=…; bash tests/run.sh --only <suite> 2>&1 | tee "$LOG"`) and read the stamp.
- Known limit: under `claude -p` in auto mode the CLI's own classifier can deny the Patrol's recurring
  `CronCreate` as unauthorized persistence, so no clock is armed until you approve the job; the session
  reports that the Patrol is not running and asks you to.
- Known limit: the `.bionic` landing guard folds ASCII case only; a spelling of the name that a disk
  resolves to the same directory by another Unicode fold is not recognised. On the APFS volume probed,
  the ASCII case variants were the only spellings that resolved to the same directory, so the limit
  matters on a filesystem that folds more.
- Known limit: a row whose Files cell marks a path unmergeable (`path!`) is not found as that path's
  writer by `finding-check`; a check it writes on its own code is admitted — the orchestrator refuses such a
  check by hand.
- Known limit: `floor-run`'s refusal for a session bound to no run borrows the plan verbs' wording and says
  it "writes the plan"; `floor-run` writes no plan.
- Known limit: a floor command that exits 2 shares the poker's usage-error code; the log's `rc=` is the
  fact.
- Known limit: a floor declared with `floor:` or attested with `floor-attestation: user` proves the floor as
  a whole; a `Lands-red:` debt a row declared for one suite is cleared by it although that suite never ran.
- Known limit: the attestation record is the user's own word: the tool checks its two lines and the head,
  never who wrote `floor-attested-by:`.
- Known limit: `config_value` reads a `floor:` key wherever it stands in `.bionic/config.yaml`, an indented
  one under another mapping included, and keeps a trailing `# comment` in the value — write the key
  flush-left with no comment.
- Known limit: a plain `git merge` of a row is counted as a `published kind=git` landing only when the
  next `ready` runs, and its landed time is that act's time, not the merge's; a hand landing by
  `row-landed --by-hand` is counted at once.
- Known limit: a `fail` reading holds the step advance from `current 6` on, not at `current 5`; and a
  later `pass` reading registered over an empty range (the same commit at both ends) releases the hold
  although it covers no fix — the orchestrator, who registers readings, must register the pass over the
  range that holds the fix.
- Known limit: under `claude -p` the prompt's transcript entry carries no `origin`, so `user_said` finds
  no words the user typed and `finding-move` is refused; make a move in an interactive session.
- Known limit: a writer dispatched in the foreground cannot land through `ready` while it runs — its
  plan row's worktree cell is filled only when the dispatch call returns, so `ready` falls back to the
  branch name; dispatch writers in the background, as the doctrine says.
- Known limit: after a foreground writer's landing, the owed `TaskStop` finds the agent already
  completed, so the stop guard never fires and the tick keeps its row open (`stand-down deferred`) until
  the roster is swept; a background writer is stopped as the owed line says.
- Known limit: the auditor is not pushed the severity scale, so its `result` follows its verdicts, not the
  scale; readers holding a code question, and the exam's readers, grade by the scale.
- Known limit: `ready` holds a `landing` admission while it proves a row but does not export it as
  `BIONIC_GATE_ADMIT`, so a suite that drives the real runner under `ready` asks the gate again, and
  that nested ask has no bound; a row whose suites drive the runner is proved with the gate store
  pointed at a throwaway directory.
- Known limit: `ready` proves a row with `exec bash tests/<suite>` — the bash on PATH, not the
  interpreter pin the floor runs under — so a row can land green under `ready` and go red on the
  floor; the floor is the judge.
- Known limit: an evidence verdict's `result` moves with rigor: at `low` the critic holds `evidence`
  with the severity scale and a REFUTED rated S3 or S4 registers `flag`; at `medium` and `high` the
  auditor holds `evidence` without the scale and the same REFUTED registers `fail`.

One rule for landing: a row lands by `ready`, which proves it on the line itself; a person lands one
by hand and says why.

## 1.12.0 — 2026-10-06

**Upgrade before you run `/bionic:setup` or `/bionic:remove` again.** In 1.11.0, setup and
remove can delete lines of your shell rc that are not bionic's, in six ways. 1.12.0 fixes all
six, and 1.11.x gets no patch. From 1.12.0 no door removes a line of your rc that stands outside
a pair of bionic's markers; a marked block is removed as one unit only when its body is byte for
byte one bionic wrote. Bionic's `claude()` block now opens with
`unalias claude 2>/dev/null || true`. An alias named `claude` above the block, bionic's own
retired line or yours, made every shell start print a syntax error at the function's line: under
zsh nothing of the rc after that line ran, and bash defined no function and ran the lines that
follow. An existing install whose block holds exactly an earlier body of bionic's is offered the
`claude()` item again at its next setup, and taking it rewrites the block where it stands. A block
you changed is never rewritten.

Every run that ships code is now read by an independent reader, at every rigor. The rigor sets
how many readers there are, not which questions are asked: each run answers the same three
reading questions, `evidence` (is the proof real), `adversarial` (try to break it) and `structure`
(reuse, one site per concept, the five SOLID principles), and each answer is a recorded fact that
the gates read. A release also owes any check its project declares, and setup offers a short set
of working principles. This is a minor release: it adds a role, verbs, a configuration key and a
plan field, refuses actions that were not refused before, and asks the upgrade step above. Nothing
a project already relies on is removed, and `canonical_sdlc_version` stays 14.

What you will notice:

- **Rigor is the number of readers.** At `tested` one critic answers all three questions; at
  `peer-reviewed` an auditor answers `evidence` and a critic answers `adversarial` and
  `structure`; at `audited` an auditor, a critic and a reviewer take one question each. At
  `scale: wave` the two code questions are also read once over the whole run, after its last build
  piece lands. A reader's brief carries a `Questions:` line naming the set its rigor deals it, and
  the checks for each question (`payload/context/checks-<question>.md`) are pushed to the reader
  at start; a brief carries no checks of its own.
- **A new role, `bionic:reviewer`,** answers `structure`. It answers each check PASS, FLAG, FAIL or
  `n/a` with a reason. Writers search for an existing site before they add one and say so on a
  `reuse:` line, and the Step-2 ownership table may carry a `reuses` column, which the Step-2 card
  prints.
- **A reading is a fact.** A reader's record holds one pass, with flush-left `reviewed: <a>..<b>`,
  `question:`, `result: <pass|flag|fail>` and `scope: <piece|whole>` lines, and a `check:` line per
  check for `structure`. `session-poker.sh proof-add review <record> --question <q> --reader <name>`
  registers it, spelled `record/…` from the docs root or as an absolute path, and writes
  `question=`, `reader=`, `result=` and `scope=` on the proof line. The reader must be the one
  dealt that question, and the record must be named on its roster row. `session-poker.sh waive
  <question> '<reply>'` records your waiver of a question, your reply quoted. A proof line without
  the new fields reads as it did.
- **Each question has its own chain.** A review row may read `live:head:<q>[+<q>]`, so it is
  offered as soon as work lands past the last reading of its own questions, and the tick's
  `RANGE` line names that range. A plain `live:head` row reads as in 1.11.0.
- **From Step 6 the gates read the readings.** The commit gate wants, for each question the
  rigor deals, a reading whose newest is not `result=fail`, or a newer waiver, and no declared red
  still owed. `current 8`, `close-out` and the integrate row ask one judge, which also wants each
  owed reading to cover the working head, the floor run and, when the project declares one, a
  passing release check at that head. A task row no longer closes on the word `critic` alone.
- **A release owes the checks your project declares.** `release-check: <command>` in
  `.bionic/config.yaml` declares one. `session-poker.sh release-check` runs it in the working
  checkout over the range since the nearest release tag (else the plan's `base-sha:`), with
  `BIONIC_CHECK_BASE` and `BIONIC_CHECK_HEAD` set, keeps its log under `record/`, and writes a
  `kind=check` fact, with `result=fail` when the command fails. `land` runs the same check over
  each landing's range and hands it `BIONIC_CHECK_TREE`, the piece's checkout. A project that
  declares nothing runs nothing and is asked nothing.
- **Close-out writes its own Step 9 line,** and the plan's optional `release:` field
  (`release: <version>` in its frontmatter) is the version written on the delivered line, the epic
  row and the continuation header. With no field no version is written; the tool's own version
  stays on `attested-by:`.
- **Work that is red by design can land, and the release waits for it.** A writer's brief may
  declare `Lands-red: <name>.test.sh until <ext:slug|approval:name>` with `Red-evidence: <path
  under record/>`. `land` then admits that one suite red, and writes the debt to the run's landing
  record before the merge; a merge that fails or is undone voids it. The debt is covered only by a
  green floor or task proof dated after the red landing (and after the approval, for
  `approval:`). While it is owed, the commit gate refuses from Step 6, and `current` refuses to
  close Step 5 or later, as a real commit at that step would be refused.
- **Each landing keeps the proof it read.** With a bound plan, `land` appends a
  `landed: row=… branch=… head=… merge=… at=…` header and the stamp lines it judged to
  `record/<plan>/landing-proofs.log`, in one write, before it removes the tree. No path of `land`
  removes or truncates that record.
- **A tree's record link stays out of your commits.** `spawn-worktree.sh create` adds `/.bionic`
  to the repository's `.git/info/exclude`, never to your `.gitignore`, so `git add -A` in a tree
  no longer stages the `.bionic` link it plants.
- **Setup offers working principles.** `/bionic:setup` offers a short, general set of working
  principles as one item, shows you the file and the whole text, and on your yes writes it between
  `bionic:principles` markers into your global `CLAUDE.md`. Doctor reports the block as present,
  absent, edited or malformed and changes nothing. Setup never replaces a block you edited without
  showing the difference and asking. Remove takes the block out by its markers, and deletes the file
  only when it holds nothing else.
- **Your shell rc: the markers are the whole rule.** Bionic's retired bare alias line is no longer
  removed by any door: setup, remove and doctor name it by line number, as bionic's old line
  outside its markers, for you to delete. A retired block is removed wherever it stands, unless the
  rc would not parse without it, as checked by the rc's own shell on a private copy; nothing in the
  rc is run. A block whose body you changed is left whole and named "changed since bionic wrote
  it", the `claude()` block included, by every door. A file that holds a NUL byte, cannot be
  read, or is a dangling link is named and never written. A CR LF rc keeps its CRs, and an rc with
  no final newline gets none.
- **The `claude()` block** in your rc now opens with `unalias claude 2>/dev/null || true`, as the
  upgrade note says. An alias of your own named `claude`, defined above bionic's block, stops having
  effect while the block is there. An alias defined below the block still wins. A block holding
  an earlier body of bionic's is rewritten where it stands, so your lines below it stay below. A
  `claude()` block you changed is never rewritten: it is left and named by its lines, and a block
  holding bionic's lines beside your own reads as already in. For a changed block setup asks
  nothing and writes nothing; it prints `bionic's block, left: lines A to B of <rc>`, then
  `it changed since bionic wrote it, so bionic leaves it as it is; bionic's lines are:` with the
  two lines for you to copy, and its summary says
  `edit lines A to B of <rc> by hand — bionic's block, changed since bionic wrote it`. Doctor shows
  a neutral row with no route to setup:
  `– claude() shell proxy  changed  lines A to B of <rc> — edit it by hand`. Remove, on both
  doors, under `--only` and under `--all`, leaves a changed block too: it asks nothing, keeps the
  block off `--all`'s page and names it, after the page's items under `--all`,
  `lines A to B of <rc> are bionic's claude() block, changed since bionic wrote it:` with
  `it is left as it is — edit it by hand` on the next line. It takes the block out only when its
  body is byte for byte one bionic wrote, or empty, and says before it asks that the block holds
  only bionic's lines.
- **Each dispatched agent has a scratch directory of its own,**
  `.bionic/tmp/scratch/<session>/<name>/`, named at start. Its start push is one string per file,
  each held under 9,500 characters so the harness never cuts it to a preview.
- **A `Files:` entry is a path or a refusal, never dropped.** A file at the repository root is
  spelled `./NAME`. Quotes, brackets or a trailing `;` around a path are read as the path, and a
  note goes after a trailing `#`. An entry that is not a path is refused with the spelling that is
  accepted.
- **An agent start that cannot be placed is not stuck.** A start is joined to its launch by its
  type when its id and name miss. An agent whose start could not be placed is refused a suite with
  a `session-poker.sh amend <agent id> --suites+ <suite> --reason '<why>'` line that runs as
  printed, and `amend` now takes an agent id. A start that comes late, after a permission prompt
  answered more than five minutes after the dispatch, is still placed on its launch, and is no
  longer placed on another late launch. The Patrol names a reader that started without its checks.
- **A wall is answered by a verb, not a line in your reply.**
  `session-poker.sh decline <id>[,<id>] '<reason>'` records why ready rows wait, in the run's fill
  ledger, which the turn-end wall and the tick read, and the fill refusal prints that command.
  `session-poker.sh budget writers=<n> '<reply>'` records your writer cap once in the plan, with
  your name; it only lowers the cap in force. The Patrol prompt moves to version 6. A turn that
  still writes the old `fill-declined:` line is not refused for it.
- **The task list is rebuilt at plan approval.** The doctrine says how, and the tick asks for it
  with `poker: RECONCILE — the plan moved from approval into Step 4 since the last tick: …` or
  `poker: RECONCILE — the ## Tasks table grew since the last tick: …`.
- **A suite's wait for a place fits its call.** `booked.sh --max-wait <s>` caps the wait, and the
  wall sets it from the call's stated timeout, less ten seconds. `BIONIC_SLOT_HELD=1` with no place
  named no longer lets a whole-machine run start beside another holder. A whole-machine suite that cannot
  settle runs once unbooked and reports `void`, whoever runs it, as the full runner does.
- **Refusals keep their words.** A refusal's first line over 100 columns has its fact cut to fit,
  ending in `…`. Every refusal prints, even when the temp directory is missing or cannot be
  written, and the evidence gate no longer writes files to stage its refusal.
- **The doctrine is rewritten inside its byte caps.** It states the three questions and the rigor
  table once, and says what each reader's walls accept.
- **Remove no longer uninstalls any tool.** `/bionic:remove` names each declared tool it finds,
  with the command to remove it by hand, and leaves it in place, from the plugin, per item and under
  `--all`: bionic keeps no record yet of what it installed, and it removes nothing it cannot prove
  is its own. The summary lists those tools under `left for you to remove by hand:`. A plugin
  bionic's own catalog installed is still offered, and removed on your yes.

Newly refused:

- A reader dispatch (`bionic:auditor`, `bionic:critic`, `bionic:reviewer`) with no `Questions:`
  line: `bionic: dispatch refused — bionic:<role> names no Questions: line (add the Questions: line)`.
- A `Questions:` set the plan's rigor does not deal that reader:
  `bionic: dispatch refused — <rigor> deals bionic:<role>: <set> (use that set)`; a reader the rigor
  deals nothing: `bionic: dispatch refused — <rigor> deals bionic:<role>: nothing (dispatch its holder)`;
  an unknown word: `bionic: dispatch refused — unknown question: <word> (use evidence/adversarial/structure)`;
  the line given twice: `bionic: dispatch refused — bionic:<role> has <n> Questions: lines (keep one Questions: line)`.
- A reader dealt more questions than its `Files:` line names records under `record/`:
  `bionic: dispatch refused — dealt <n> questions, names <m> records (one Files: record per question)`.
- A reader dealt `evidence` that declares more than three runs, its `Suites:` and its counted
  `Re-executes:` runs together:
  `bionic: dispatch refused — the total of <n> runs exceeds the 3-run cap (declare three at most)`;
  or one that declares nothing to run:
  `bionic: dispatch refused — the <role> declares nothing to re-execute (name one suite or run)`.
  Any `&`, `<(`, `>(` or line break in a declared command makes it a run, and file housekeeping
  alone is not one.
- A reader that named only a run and no suite, running a suite:
  `bionic: suite-run refused — allowed: none (run only the budgeted suites)`.
- A dispatched agent's suite when no suite set is recorded for it:
  `bionic: suite-run refused — no suite set is recorded for this agent (send main the suites you need)`.
- A `Files:` entry that is not a path: `bionic: dispatch refused — Files: names <e>, not a path (spell it ./<e>)`
  for a bare root file, and `bionic: dispatch refused — Files: <e> is not a path (drop it)` otherwise.
- A commit from Step 6 on while a question the rigor deals has no reading, or its newest failed
  with no newer waiver: `bionic: commit refused — a reading question is unanswered (record or waive each reading)`;
  and while a declared red is owed: `bionic: commit refused — a declared red is still owed (record a green run once cleared)`.
  When the gate's own check was killed or could not hand its refusal back, the commit is still
  refused: `bionic: commit refused — the evidence gate could not stage its refusal on its pipe (commit again)`.
- `current 8` while a fact the run owes does not hold at the working head:
  `poker: REFUSED — current: 8 is admitted only when every fact the run owes holds at the working head <head>, and these do not (facts_state):`,
  then each owed line. Close-out the same:
  `bionic: close-out refused — the facts the run owes do not all hold at the working head <head> (facts_state); record each with proof-add, or have the user waive a question — nothing was done`.
- `proof-add review` with `--question` for a record that is not one pass by the reader dealt that
  question, is named by another reader's row, says `scope: whole` while build rows are open or
  without reading from the plan's base, or for a plan with no `base-sha:` that is a commit. Each
  line names what to add or fix, and the plan is unchanged.
- A brief's `Lands-red:` line naming no blocker
  (`bionic: dispatch refused — Lands-red: names no blocker token (use ext:<slug> or approval:<name>)`),
  with no evidence (`bionic: dispatch refused — Lands-red: with no Red-evidence: line (add the Red-evidence: line)`),
  on a suite the row does not run
  (`bionic: dispatch refused — Lands-red: <suite> is outside Suites: (name a suite the row runs)`),
  given twice (`bionic: dispatch refused — the brief has <n> Lands-red: lines (keep one Lands-red: line)`),
  naming the full-suite runner
  (`bionic: dispatch refused — Lands-red: names the full-suite runner (name one <name>.test.sh)`),
  waiting on an approval the integrate row reads or no row reads
  (`bionic: dispatch refused — approval:<name> is read at integration (pick an earlier token)`,
  `bionic: dispatch refused — approval:<name> is read by no row (name one a row reads)`), or with
  evidence outside the record root
  (`bionic: dispatch refused — Red-evidence: is not under record/ (put the file under record/)`).
- `spawn-worktree.sh land` when the declared check fails over the landing's range
  (`reason=check-failed why=release-check`), when the check moved the target's head or left a
  tracked file changed (`reason=check-dirtied`), when the landing record cannot be written
  (`reason=record-unwritable why=proofs-unwritable`, before the merge), and when a declared red's
  debt cannot be written (`reason=debt-unwritten`). The full-suite runner is never honoured as a
  declared red.
- `spawn-worktree.sh land`, and the stand-down's landing, for a range that adds `.bionic` or any
  path under it, or changes what kind of thing `.bionic` is, `.bionic` in any spelling of case; a
  change to, or deletion of, a path the target already tracks there lands; nothing merges:
  `spawn-worktree: REFUSED reason=bionic-committed path=<path> commit=<commit> branch=<branch> onto=<onto> fix='git -C <tree> rm -r --cached .bionic, commit, say ready again' — a committed .bionic, merged, replaces the project's .bionic directory; nothing is merged, the tree is kept`.
  For a path added under a `.bionic` directory the target tracks, the fix takes that path alone out
  of the index and keeps the file: `fix='git -C <tree> rm --cached <path>, move <path> out of the
  tree, commit, say ready again'`.
- `session-poker.sh release-check` on a checkout with uncommitted changes, with no start for the
  release range or an empty one, and from a dispatched agent; `session-poker.sh proof-add check`
  (only `release-check` writes a check fact). A failing check prints its output and its log path.
- `session-poker.sh budget` above the cap in force
  (`poker: REFUSED — writers=<n> is above the cap in force (<cap>): budget only lowers it.`), and
  `decline` for a row that is not ready, with a blank reason, or with the placeholder the refusal
  prints in place of a reason.
- `session-poker.sh amend` that would change nothing.
- A shell rc or `CLAUDE.md` that holds a NUL byte, under setup, remove and doctor:
  `<path> is not text: it holds a NUL byte`.

Upgrade, for a plan already in flight:

- Upgrade the plugin before you run setup or remove again (the note at the top), and take the
  `claude()` item if setup offers it.
- An open plan needs no edit until its Step 6. There it meets the readings: dispatch each reader
  with its `Questions:` line, register each reading with `proof-add review … --question <q>
  --reader <name>`, or record your waiver with `waive`. Give the plan a `base-sha:` that is a commit
  if it has none, or its first reading of each question is refused.
- Re-arm the Patrol when the tick asks.
- You may add `release: <version>` to the plan's frontmatter, and `release-check:` to
  `.bionic/config.yaml`. You no longer write a Step 9 line by hand.

Fixes:

- `BIONIC_SLOT_HELD=1` with no place, the shim's wait, and a whole-machine suite run by a writer
  now behave as the booking bullet above says; these were three of 1.11.0's known limits.
- A commit refused by the evidence gate always prints its own reason, even when a hook killed
  earlier left a `bionic-gate-<pid>` entry in the temp directory. Such an entry left by 1.11.0 is
  inert now and can be deleted.

Known limits, carried to the next release:

- No door removes a line of your rc that stands outside a pair of bionic's markers, the retired
  bare alias included: it stays until you delete it, and doctor goes on naming it by line number.
- An intact block you moved to stand right after your own line ending in `&&`, `||`, `|` or a
  backslash, after a zsh short loop head (`for i (…)`, `repeat N`) with no body, or inside your own
  here-document or string, is removed if the result still parses, and your surrounding code then
  reads differently.
- The `claude()` block's first line does not help where the block has been moved inside your own
  `if` or function, where `unalias` is itself aliased, or under bash where `claude` is a readonly
  function: the start-up error stays, as it did with the old body.
- A `claude()` block you changed is removed by no door: it is yours to edit by hand. While an
  alias named `claude` stands above it, every shell start keeps printing the error until you do,
  unless the block still holds bionic's `unalias` line above its `claude()` line.
- Nothing judges a `git merge` you type by hand into the integration branch. The documented
  merge comes after `current 8` has asked the judge, and close-out asks it again after any merge.
- An rc whose every line ends in CRLF is read as holding no block, and setup appends a second one;
  convert the file to LF line ends first. This is older than this release.
- Retired in 1.13.0: bionic now keeps a record of what it installed, and remove acts on it (see that
  entry). A tool installed before that release has no line and is named for removal by hand.
- The standalone remove (the script run alone, with no `lib/` beside it) cannot read the tool
  table: its `--all`, when nothing else of bionic's is left, calls a machine with tools on it
  "already clean", and an `--all` you decline names no tool. Run `/bionic:remove` from the plugin
  and answer per item to see the by-hand list.
- A read-only rc that holds bionic's retired environment block, with a declared tool present and
  nothing else of bionic's left, makes `--all` count "1 skipped by you" for a question nobody could
  answer; nothing is lost, and the block is yours to delete by hand.
- A lone `excalidraw-venv.lock.sha256` with no venv beside it, which is what deleting the venv by
  hand leaves, reads "(not installed) — already clean" while the file stays; delete it with
  `rm ~/.local/share/bionic/excalidraw-venv.lock.sha256` (under `$XDG_DATA_HOME` if you set it).
- When SHELL is neither zsh nor bash, the plugin's remove asks about bionic's claude() block and
  then cannot rewrite the rc, while the standalone remove removes it; no line is lost either way.
- The verbs only the main session may run are guarded by a reader of the command's text, so a
  path to the hook held in a shell variable steps round that guard.
- The landing record is not for a network filesystem: its one-write append assumes a local disk.
- The landing record is believed as it is read: a record made unreadable, a landing killed between
  git's publish and its exit, or a disk filling at one instant can hide a declared debt. The commit
  gate's debt check is coarser than the judge's, as `operational-rules.md` says, and integration
  waits on the judge: `close-out check` can print "gate: ok" beside the judge's "WOULD REFUSE"
  while a declared debt is open. The judge's line is the one that holds, and `close-out run`
  refuses.
- Two landings started into one checkout at the same moment can leave that checkout dirty or both
  be refused; nothing is lost. Land one tree at a time. The repair is `git -C <checkout> reset
  --hard` (or removing the one untracked file), then land again. This is older than this release.
- A tree branched before its target stopped tracking `.bionic` is refused until it merges the
  target, as the refusal's fix says.
- Session start's sweep of dead sessions slows when many of them each left start files behind
  (the sweep matches those files per session); a later release indexes them once. The sweep stops at
  10 seconds, which is also the SessionStart hook's timeout, so a sweep that reaches its bound takes
  the whole hook past the CLI's limit: the session loses its start page rather than starting late.
- The dispatch wall can count as a reader's record a path the fact verb then refuses: a path at
  the system's length limit, one that holds a space, or one that opens with two slashes. The verb's
  refusal names it.
- A reader whose start could not be placed is held to three suites and runs only when that start
  recorded its role; with no candidate launch, or candidates all dealt the same questions, it is
  counted as a writer until it is placed.
- A late start that arrives while a fresh launch of its type is waiting is joined to that fresh
  launch.
- This repository's own release check, a scan for names of other projects, has open items for its
  next revision, and an entry of four or more words costs steeply (about 18 s for four words over a
  megabyte).
- Names of other projects in comments and test identifiers are gone from the tree at this release.
  Older versions of those files, in the history and in the tags of 1.11.0 and earlier, still carry
  them.
- Carried to the next release: a suite call's stated `--max-wait` is not clamped to the longest
  wait the harness grants, so a wait above that limit can be cut short by the harness rather than
  by bionic; and a `BIONIC_SLOT_PLACE` named by another live process is trusted. Neither loses a
  result: a cut-short run is reported as such.
- Carried to the next release: a suite run through a `for` loop over test files, or by
  `bash "$f"` with the script in a variable, is not recognised as a suite run, so the reader's
  suite cap and the budget arm do not see it. The cap is enforced on commands written plainly, as
  the doctrine asks.
- The limits listed for 1.11.0 still hold, but for the three on booking, which 1.12.0 closes as
  far as the limit above on `--max-wait` says, and those listed for 1.10.0 and 1.9.0 stand as
  1.11.0 left them.

One rule for review (ADR-044): rigor is the number of independent minds. Every run that ships code
is read for the same three questions; the rigor decides how many readers share them; each answer is
a fact a gate reads; and a release waits for the checks its project declares.

## 1.11.0 — 2026-10-04

A run that does each necessary thing once, and as many things at once as the machine carries.
Work now starts when what it reads exists, not when a step number allows it; the full suite runs
once, on the head being released; the design is approved once; and a suite run books a place on
the machine as it starts instead of being counted when an agent is handed out. This is a minor
release: it adds verbs, an optional plan column and behaviour you will notice, refuses some actions
that were not refused before, and asks one upgrade step of a plan already past Step 4. Nothing a
project already relies on is removed, and `canonical_sdlc_version` stays 14.

What you will notice:

- **Work starts when what it reads exists.** A plan's `## Tasks` table may carry an optional
  `reads` column, found by its header name anywhere in the header. A row lists what it must have
  before it is ready, comma-separated: a path in the `Files` grammar, `head`, `record`,
  `proof:<kind>`, `approval:<name>` or `ext:<slug>`, and `live:<artifact>` for a read that is
  satisfied by what exists now. An empty cell takes the kind's default: build `approval:plan`;
  verify and doc `approval:plan, head`; review `approval:plan, live:head`; integrate
  `proof:floor, proof:review, head`, so integrate also waits for any open build. A document row at
  Step 7 or later is the release and must name the approval it waits for (`approval:release`, or
  `approval:plan` for a document that needs no release): the validator refuses it otherwise, and it
  is never offered before that approval exists. The edges between rows are computed from these cells and never
  written: in a table with `reads`, the `deps` cell holds only `ext:` tokens. The rule that every
  verify, review and doc row waits for every build row is gone, so a review that reads only the diff
  no longer waits for verification. Two rows that write one file run side by side and reconcile on
  landing; a `Files` entry ending in `!` marks a file that cannot be merged, and a second writer of
  it waits for the first to land. `task-add` takes the cell as an optional last operand, and
  `task-set <id> reads=<…>` sets it on a row later; a `reads` operand for a table with no `reads`
  column is refused, with a line that says so. A table without the column reads each `deps` id as
  "wait for that task to land", as before, and a build added mid-run still holds the full run, as in
  1.10.0.
- **Your approvals are the only step barriers.** No row is ready until the plan's `approved-by:`
  line exists. Any other approval a row reads, such as `approval:release`, is recorded with
  `session-poker.sh approve <name> '<reply>'`, your reply quoted verbatim, as an
  `approved: <name> by <who> <ISO-UTC> "<reply>"` line under `## SDLC State`. Only the
  orchestrator can run it, and it refuses a name no open row reads, a second recording of one name,
  and `plan`, which is the `approved-by:` line.
- **The Patrol says why each row waits.** For every pending row it did not offer, the tick prints
  `poker: WAIT <id> — <reason>`: the unmet read and the row that writes it, the `ext:` token, or the
  approval. `poker: CHAIN <id>→<id>… (<n> min)` names the longest remaining chain, and
  `poker: RANGE <id> <range>` names the commits an offered review reads. With every agent busy and
  nothing ready it prints `poker: WAITING — <n> running, nothing ready`, and a turn that sees only
  that line, or `unchanged`, owes nothing more. A task-list refresh is owed only when a row's status
  or the ready set changed, and the tick says so on a `poker: RECONCILE` line. A read-only row (a
  review, a research pass) no longer takes a writer place. A fill or stand-down decline stands until
  the set it answered changes. The first tick of a run, before anything is dispatched, names the
  ready work and prints the same lines, and when it names work it ends in `FILL`, as every later
  tick does. The Patrol prompt moves to version 5, and a Patrol started with an older prompt is told
  once to re-arm.
- **A launch moves its own plan row.** When bionic records the launch of a named agent, it sets that
  agent's plan row `active` and adds the row's dispatch-ledger line itself, one write for a batch of
  launches. The doctrine no longer asks for `task-set` and `ledger-add` by hand at dispatch.
- **Reviews follow the build.** A review row with the default `live:head` read is offered as soon as
  landed work exists past the last review proof and no review is open, and it reads only that
  difference. Recording the review with `session-poker.sh proof-add review <record>` returns the row
  to pending, so the next landing offers a review of the new difference alone. A final review that
  reads the settled `head` covers problems across tasks. `proof-add review` refuses a record whose
  `reviewed: <a>..<b>` range starts at no commit, starts at a commit that is not on the history of
  its end, or starts past the last review proof (or, for the first review, past the plan's base), so
  that what landed in between is unread; each line names the range to read instead. When a review
  is idle, with nothing landed past its proof, it no longer holds integrate back.
- **A proof names the head it read, and the full suite runs once.**
  `session-poker.sh proof-add <floor|review|task> <evidence under record/>` writes
  `proved: kind=<kind> head=<40-hex> at=<ISO-UTC> evidence=<path>` under `## SDLC State`. The head
  is the one the evidence names, a run log's `head=` header or the end of a review's
  `reviewed: <a>..<b>` line, and is never typed. Step 5 runs the full suite once, on the head being
  released, and records it with `proof-add floor <log>`. After that a later change is proved by the
  suites your file-to-suite map (`impact-command:` in `.bionic/config.yaml`) names for it, and a
  full-run dispatch goes ahead only when the change cannot be bounded: a commit from outside the
  run, a changed file the map answers with every suite or with none, a change to the full-suite
  runner or the shared test library, or no floor proof yet. Integration waits for that run: while
  the change past the last floor proof cannot be bounded, the integrate row is not ready, and the
  tick's `WAIT` line gives the reason and asks for a full run on the head, recorded with
  `proof-add floor`. A project with no `impact-command:` gets every full run it asks for, as before,
  and its integration waits for a full run on the head whenever anything changed past the last one.
  The `regression-cause:` line is no longer asked for or read.
- **A task lands on its own green run.** `spawn-worktree.sh land` no longer needs a full run. It
  reads the stamps the booking shim (next bullet) leaves in the tree's own git directory, and refuses
  a tree whose stamped suite run was at another head, on a dirty tree, or red, and a tree that
  lacks a landed commit touching a file it also changed; a tree that lacks only commits to other
  files lands. After the merge it checks that neither branch moved and that the merge is its own.
  If one did move, it undoes only the merge it made and keeps the tree. If it cannot prove the merge
  is its own, it undoes nothing. Either way the refusal says where the checkout stood.
- **A red suite stays red at the land.** A stamp names the suites its command ran. The land takes
  the newest stamp of every suite at the tree's head, and each must be green on a clean tree, so a
  red suite followed by another suite's green run is refused, and the refusal names the suite
  (`suite=<name>`). A suite that never got to run (no place, stopped at its limit, signalled while
  it waited) stamps the end it reached, so the land refuses the tree until that suite is run green.
- **A suite run books a place on the machine.** The Bash wall runs every suite-class command, on any
  thread, through `scripts/booked.sh`. The shim takes one of N machine-wide places (the store is
  `~/.claude/bionic/slots`, or `BIONIC_SLOTS_DIR`; N is the suite count bionic's machine probe gives,
  or `BIONIC_SLOTS_N`). When none is free it waits and names the holders, and it gives up after
  `BIONIC_SLOTS_MAX_WAIT` with exit 69. It stamps the head, the dirty count and the exit code, and
  releases the place on every exit. The stamp goes into the git directory of the tree the suite ran
  in when the command leads with a literal `cd <tree>`, which is how a task tree is run from the
  main checkout (the wall passes the shim `--stamp-dir <tree>`); any other command is stamped where
  the call started. A run inside a booked run books nothing. A timing check
  (`BIONIC_QUIET=1`, or `# runner: solo` in a suite's first 30 lines) takes the whole machine,
  starts on a settled load, and is retried up to twice and reported `void` when the load rose; a
  void over a failing run is still a failure. Dispatch no longer counts suite runs when it hands an
  agent out, and a read-only agent asks for no worktree. A wrapped suite runs in a child shell, so
  its `cd`, aliases and functions do not carry to the next call; prefix `BIONIC_SLOT_HELD=1` to run
  one exactly as typed, unbooked and unstamped.
- **A short command stays on your thread.** The farm-out wall lets a suite- or build-class command
  run on the orchestrator's thread when the Bash call's own `timeout` is at most the short limit:
  120000 ms by default, `farm-out-short-ms:` in `.bionic/config.yaml`, where `0` turns the pass off.
  A short suite needs at least 6000 ms and is stopped at the limit, the wait for a place included,
  with a line that says it belongs in a subagent (exit 124); a short build runs as typed. A longer
  or untimed command is refused as before, and the refusal's first fix is now the timeout. The
  advisory printed for every `npx` and `uvx` one-liner is retired.
- **The design is approved once.** The interview closes on the Step-2 card, whose approval is the
  one approval of the design. It opens with the Goal, Approach and "Worth your eye" (each call with
  its risk), prints each decision's label once, names the spec, every ADR, the design ledger and the
  requirements by path, and shows the ownership table only on `show ownership`
  (`card.sh step2 <spec> ownership`, and `card.sh step2 <spec> evals <REQ-id>` for one
  requirement). The Step-3 card approves the plan and the matrix only: it cites the design by path,
  lists each task with the requirements it serves, and shows the longest chain with its minutes and
  the peak width where the eval counts and the purpose used to be.
- **Each thing is ordered once.** The auditor runs one pass. One reviewer takes all six review axes,
  and a security or performance flag adds one reviewer each. The critic no longer carries the
  reviewer's duplication axis or the auditor's evidence check. The doctrine no longer orders a skill
  re-invocation on resume, a hand dry-run before a step advance, or a reconcile at every turn end.
  Step 3 tells the planner to split the longest chain where it can, and names the five events that
  cause a re-plan: a finding, a red test, an approved scope change, a task overrunning its size, and
  a report that names follow-up work. A re-plan is done with `task-add` and `task-set`.
- **Shorter evidence and briefs.** A report may cite the path of a saved log in place of pasted
  output. A brief's progress-file and cadence lines are marked as needed only for tasks of 15
  minutes or more. The doctrine shows the one-line landed-task evidence line the commit gate
  accepts, and the Step-0 template no longer repeats `parallel-budget` or `integration-branch`. The
  suite capture shape is now
  `set -o pipefail; <command> 2>&1 | tee "$LOG"; rc=$?; echo "rc=$rc" >> "$LOG"; exit $rc`, so the
  command exits with the suite's own code, which is what `land` reads from the stamp.
- **The run reports its idle time.** `session-poker.sh fill-report` adds `idle minutes:` (minutes a
  ready row waited while there was room for it) and `peak width:`, both from times the fill ledger
  and the roster wrote, never from plan text.

Newly refused:

- A commit judged against Step-5 evidence that carries no `head:` line, or a `head:` that is not a
  commit, or one the release head does not contain. The fix is `head: <sha>`, the commit the tests
  floor ran on.
- A full-run dispatch on a head that already has a floor proof (`head <sha> is already proved`:
  run nothing); after a bounded change (`bounded: <suites>`: the refusal prints the `Suites:` line
  to dispatch instead); and while a row the floor waits on is not landed and writes tracked files
  (`rows write tracked files: <ids>`: land them, then dispatch it).
- A writer dispatch for a row that reads an approval nobody gave (`row <id> waits for
  approval:<name>`). Once you have replied, `session-poker.sh approve <name> '<reply>'` records it.
- `spawn-worktree.sh land`, with these reason words and fixes: `not-current` (merge the branch it
  lands onto into the tree, re-run its suites, land again); `stale-proof why=head|dirty|red|unreadable`
  (re-run the tree's suites at its head, land again); `onto-moved`, `branch-moved` and `onto-switched`
  (the merge is undone and the tree kept; land again); `merge-unproven` and `onto-detached` (nothing
  is undone; the line says what to check out). An undo that could not finish says `undo=failed` and
  prints the step to take by hand.
- A writer dispatch when the plan's approval cannot be read, because the library that reads it
  cannot be loaded (`the approval reader lib/fill.sh cannot be loaded`). Reinstall the plugin.
- A turn end, once, when the launch record could not write a launch into the plan ("a launch is not
  recorded in the plan": run the commands `session-poker.sh launch-sync` prints), and when a ready
  read-only row has room to run.
- In a table with a `reads` column: a task id in `deps`, a cycle of reads, an open document row at
  Step 7 or later that reads no approval (the line names the fix: `approval:release`, or
  `approval:plan` for a document that needs no release), and a `reads` operand to `task-add` on a
  table that has no such column.
- `session-poker.sh proof-add review` for a record whose `reviewed: <a>..<b>` range starts at no
  commit, at a commit that is not on the history of `<b>`, or past the last review proof so that
  what landed in between is unread. The line names the range to review.
- A land of a tree whose newest stamp of any suite at its head is red, is dirty, or is the end of a
  suite that never ran; the refusal names the suite.
- `session-poker.sh approve` and `proof-add` from a subagent: like the other plan verbs, they are the
  orchestrator's. `proof-add` also refuses evidence that is a symbolic link, is outside `record/`, or
  does not exist.

Upgrade, for a plan already in flight:

- Before the plan's next commit that is judged against Step-5 evidence, add `head: <sha>` to that
  evidence: the commit its tests floor ran on. After the full run, record it with
  `session-poker.sh proof-add floor <log>`, or every later full run is still admitted.
- Re-arm the Patrol when the tick asks.
- You may leave alone: a `## Tasks` table without `reads` (its `deps` keep their meaning), any
  `regression-cause:` lines (no longer read), and the `suites=` field of `parallel-budget:`.

Fixes:

- A refused `spawn-worktree.sh land` no longer removes the tree's `.bionic` link before it refuses
  (the limit 1.9.0 carried); the link is dropped just before the tree is removed.
- Close-out accepts a task-scale plan on a branch of any shape, such as `fixit/x`; every other scale
  keeps the `wave/<digits>-<slug>` rule.
- `land`'s busy-suite check matches a running test runner, even behind combined shell options, and
  no longer a command whose text merely mentions it.
- A suite on a new line after a command chain no longer passes the farm-out wall unseen.
- Creating a task tree no longer leaves the main checkout reading as dirty. When nothing ignores the
  tree's parent directory, `spawn-worktree.sh create` writes it into the repository's local,
  untracked exclude file (`.git/info/exclude`), once; it never edits `.gitignore` or a tracked
  file. A full run could not be recorded as the floor while the checkout read as dirty. `remove`
  leaves that one line, which hides a directory that is empty or gone.
- A bounded probe looks ten times in its first second instead of once, so a probe that answers at
  once no longer costs a second of every doctor run and session start.

Known limits, carried to the next release:

- A suite command that swallows its own exit code (one ending in `; echo done`, or `|| true`) exits
  0, so its stamp records a pass and `land` lets the tree through. Use the capture shape above.
  Two suites in one command have one exit code between them: non-zero marks both red, and in
  `a; b` the code of `a` is lost.
- A green full run does not clear an earlier red stamp of a single suite; that suite must be run
  green by itself. A runner command is named by its own text, so `pytest` and `pytest -q` are two
  suites, and only a re-run spelled the same way clears its red. A command the wall cannot name (its
  text holds a `$`, or runs past 100 characters) or whose suites are joined by anything but `&&`
  (`a || b`, `a; b`, a pipe) stamps no suite, and such a stamp, red or dirty at the head, is cleared
  only by a new commit and a re-run.
- A `cd` the wall cannot read as a literal (a variable, `pushd`, a subshell or a pipe ahead of the
  suite) stamps the checkout the call started in, and a run under `BIONIC_SLOT_HELD=1` stamps
  nothing, so both leave the task tree without a stamp. `land` reads a tree with no stamp as a tree
  where no suite ran, and lands it.
- A suite that was red at an older head and never run again at the tree's head is not seen by the
  land, which reads the stamps at the head.
- A row that reads something it did not declare can start too early. Its work may be wasted, but it
  cannot land wrongly, because the land checks the combined state.
- `proof-add floor` accepts only a log in the shape bionic's own test runner writes (a
  `head=<sha> dirty=<n>` header, a `Gating: <n> passed, <m> failed` verdict) from a whole run of
  `tests/*.test.sh`, and it refuses a run when a suite file there is gitignored. Without a floor
  proof, every full run is admitted.
- "The full suite runs once" takes effect only where the project's runner writes the log header the
  proof verb reads and the project names an `impact-command:` in `.bionic/config.yaml`; elsewhere
  every full run is admitted, and integration waits for a full run on the head whenever anything
  changed past the last one, which costs time and never a missed run.
- A change that merges a branch which was deleted afterwards reads as part of the run, so it is
  bounded where it should not be. Any tag inside the proved range draws a full run.
- The ready set reads a bulleted `- approved-by:` line as the plan's approval, and the commit gate
  does not. Write the line unbulleted.
- A tick digest written by hand under the project's state can make the turn-end wall skip a review
  it owes.
- An agent name freed and dispatched again within the same minute as its earlier ledger line can be
  read as already recorded, so its row is not set `active`.
- `land`'s busy-suite check does not see a test runner whose path holds a space.
- When the newest stamp of a suite is a passing run reported `void`, or the end of a suite that
  never got to run, `land` refuses it as `why=red` and says "make the suites green": the refusal is
  right, and its words are not.
- `BIONIC_SLOT_HELD=1` with no place lets a whole-machine timing run start while another agent
  holds a place. (Fixed in 1.12.0 for a run that names no place.)
- The shim may wait for a place longer than the Bash call's own timeout, which moves the call to
  the background on a busy machine. (Fixed in 1.12.0: the wait is capped from the call's stated
  timeout.)
- A suite marked `# runner: solo`, run by a writer on a machine that never settles, exits 69 where
  the full runner would run it once and report it `void`. (Fixed in 1.12.0: the writer runs it once
  and reports it `void` too.)
- A review row that is idle at a run's end stays pending, on the WAIT and CHAIN lines, until you set
  it landed or dropped.
- The full-suite runner must be dispatched in the background, as every dispatch must. Dispatched in
  the foreground, its own full run is refused with "no set was recorded for this agent", because a
  launch is recorded only when the dispatch call returns; 1.10.0 behaves the same.
- Each Bash call forks one more process than in 1.10.0, each tick and each turn end spends about
  0.4 s recording launches, and the plan-row verbs take 0.75 to 0.87 s on a loaded machine
  against a one-second budget; `proof-add review` takes 48 to 99 ms more for its range check.
- The limits listed for 1.10.0 still hold, and of those listed for 1.9.0 only the one about a
  refused land is closed.

One rule for what may start (ADR-043): work is scheduled by what it reads, and a proof names the
code state it read. A unit is ready when what it reads exists; your approval is an input only your
reply writes; what is unproved is the difference since the head a proof names; capacity is booked
when it is used; and tasks that share a file run side by side and reconcile on landing.

## 1.10.0 — 2026-10-04

A run that is never left waiting on a dialog. In a session engaged with a bionic run, in bypass and
auto mode, bionic now answers Claude Code's permission question itself: yes when everything the
call writes or deletes is inside the asking agent's own workspace, no with a line that fixes it
otherwise, and no for anything kept for you, which reaches you once through the Patrol. This is a
minor release: it adds a capability and refuses some actions that were not refused before, and
nothing a project already relies on is removed.

What you will notice:

- **bionic answers the permission question in an engaged run, in bypass and auto mode.** Where
  Claude Code would put a "may I run this?" dialog in front of you, bionic answers it, so a lead
  or an agent working while you are away is not stopped until you come back. A yes covers that
  one call. A no is a message the agent reads: it says what bionic could not place, names the
  workspace, and gives one next step, and the agent carries on. Once a session is engaged, in
  either mode, a failure inside bionic answers no and says what failed; it never answers yes.
- **What is allowed: work inside the asker's own workspace.** The lead may write and delete in
  the run's checkout, the worktrees this session created, the session scratch directory, and the
  run's record directory and plan files. An agent given a worktree may write and delete in its
  own tree and the scratch, and write, but not delete, in the run's record directory. A read-only
  agent may write and delete in the scratch, and write its declared report when that report lies
  in the record directory or the scratch. A plain read is allowed unless it reaches a credential
  store. Paths are compared after links and `..` are resolved, so a link that leads out of the
  workspace does not count as inside it. No one deletes a workspace's root itself (the asker's
  tree, the checkout, the scratch). When a run works in the project's main checkout, that checkout
  does not grant the project's shared `.bionic`, `.worktrees` and `.git` directories, and bionic's
  own state files are in no workspace.
- **What is denied, with a fix.** Anything bionic cannot show to be inside the workspace: a
  target outside it, a target it cannot read (a variable, a glob, code handed to an interpreter
  such as `python3 -c`), a command over 64 KB, or one with more than 200 targets. The fix is one
  step the asker can follow: put the commands in a script file in the scratch directory and run
  it with `bash`, write the file under the workspace instead, or leave the file and ask the lead
  (you, when the asker is the lead) to remove it.
- **What is kept for you.** Everything that leaves the machine (`git push`; `gh pr`, `issue`,
  `release`, `repo` and `api`; `npm`, `pnpm` or `yarn publish`; `cargo publish`; `gem push`;
  `twine upload`), credentials (`gh auth`, `npm login`, `security`, and the common credential
  stores), production infrastructure (`terraform`, `kubectl`, `vercel`, `aws`, `gcloud`, `az`) and
  those tools' billing commands are never allowed by bionic. The denial names the category and
  offers no workaround. bionic records the request, and the lead's Patrol tick prints it once as
  a `poker: GATE <asker> — <category>: <command>` line, so the lead raises it with you once,
  through your own notify channel. bionic sends no notification itself. The Patrol prompt moves
  to version 3, and a Patrol started with the older prompt is told once to re-arm.
- **It works inside Claude Code's permissions, never around them.** bionic answers only what
  Claude Code asks, and only in bypass and auto mode, the two modes in which you have told Claude
  Code not to ask. In default, accept-edits and plan mode bionic answers nothing and the dialog
  reaches you exactly as in 1.9.0, because the mode is your answer to how much you want to be
  asked. Your permission mode, your own allow, ask and deny rules, and every call Claude Code
  settles itself are untouched; an answer persists nothing and writes no setting. A session that
  has not engaged a run gets the stock dialog as before, and a tool whose job is to ask you
  something (a question, a plan approval) is never answered by bionic.
- **Every answer is logged.** One line per answer goes to `permission-answers.log` in the
  project's log directory under your home (`~/.claude/logs/<project>-<checksum>/`, beside the
  audit log): the time, the session, who asked, the tool, the decision, the reason, and the first
  120 characters of the command or path. An allow that cannot be written to the log becomes a
  denial. `/bionic:doctor` gains a `permission answers` row that says on or off and names the
  log's path, and its walls count includes the new hook.
- **One switch, declared on the Step-0 card.** The card gains a `permissions` line, `answered
  from the run's workspace | off`, and approving the card is the consent.
  `permission-answers: false` in `.bionic/config.yaml` turns answering off. Only that literal value
  does; any other value, or no key, leaves it on.
- **A worktree is recorded for the agent it was made for.**
  `spawn-worktree.sh create <base-sha> <branch-name> [worktree-parent-dir] [--for <name>]` records
  the new tree as that agent's workspace, and the dispatch rules tell the dispatcher to pass the
  name it gives the agent. A named create with no session to record into is refused before any
  tree is made. An agent with no recorded tree, or one dispatched without a name, is answered as a
  read-only agent.
- **Command words are read the way the machine resolves them.** On macOS's case-blind filesystem
  `RM`, `SUDO` and `GH` run rm, sudo and gh, so the walls and the permission answers now read every
  command name they recognise in any letter case, as 1.9.0 did for `git` alone. A word that is
  only a shell builtin or keyword (`exec`, `eval`, `cd`, `source`) keeps its case, because the
  shell runs nothing for `EXEC`: `EXEC git push` pushes nothing, and is not read as a push.

Newly refused, when Claude Code asks about them in bypass or auto mode:

- A command that makes a link (`ln`) is denied with a fix, and so is every write, delete and read
  after a `cp` or `mv` in the same command, `mv a b && echo x > log` included. What was copied or
  moved may be a link, and bionic resolves paths before the command runs, so it cannot tell where
  a later path leads. Two calls, or a script file, do the same work.
- A credential store is refused through any path that reaches it: `~/.ssh`, `~/.aws`,
  `~/.config/gh`, `~/.gnupg`, `~/.config/gcloud`, `~/.azure`, `~/.kube/config`,
  `~/.docker/config.json`, `~/.cargo/credentials.toml`, and `.netrc`, `.npmrc`, `.pypirc`,
  `.git-credentials` and `.env` files, whether named directly, through a link or a `..`, in any
  letter case, as the source of a copy, or inside a recursive read of your home directory, of a
  directory in it that holds a store, or of `/`. This holds for the Read tool as well as for Bash.
- A recorded worktree counts as an agent's workspace only when git lists it as a linked worktree
  of the repository. A line in the workspace record that names any other directory, the main
  checkout or a directory above it among them, is skipped.

Fixes:

- Reading every command name in any letter case closes two ways past the walls: a subagent's
  `BASH session-poker.sh amend …` reached the amend, and `ENV -C <repo> git commit` skipped the
  commit gate.
- The two new per-session files, the workspace record and the gate requests, are swept with the
  rest of a session's state.

Known limits, carried to the next release:

- bionic reads only the call it is asked about. A command it denied, written into a script file
  as the fix says and run with `bash`, runs without bionic reading what the script does.
- In bypass and auto modes Claude Code can draw its stock dialog for a fraction of a second while
  the answer is worked out; the answer replaces it.
- In auto mode Claude Code refuses a background teammate's command itself, before any question,
  so bionic is never asked.
- In bypass mode Claude Code asks nothing for an ordinary command with literal paths, so bionic is
  consulted only for the shapes Claude Code still asks about, such as a script whose target is a
  variable.
- Every asker shares the session's one scratch directory, so an agent may write and delete another
  agent's scripts there.
- A reserved denial tells the asker to report it to the lead, even when the asker is the lead.
- The memory-store wall compares the path's letter case, so a capitalised spelling of the store's
  path passes it on a case-blind filesystem.
- A recursive read of a project tree that holds a `.env` file is allowed; only a recursive read of
  your home directory's stores, or of `/`, is refused.
- Answers are measured for subagents and in-process teammates; teammates in split panes are not
  measured. When Claude Code's question carries no scratch path, as in one headless shape, the
  scratch is not part of any workspace.
- The limits listed for 1.9.0 still hold; none was worked on in this release.

One rule for every answer (ADR-042): a run's authority is a chain of grants. You grant the run by
approving it, the run grants each agent a workspace, and no grant is wider than its parent. A guard
fails closed by direction: a yes needs the path exactly as recorded, a no matches every spelling
that could reach the protected place, and the only error left is refusing something harmless.

## 1.9.0 — 2026-10-03

A quieter terminal that is right the first time. The Patrol asks a question once and then keeps
quiet until something changes, the hooks answer large commands well inside their time limit, and
when bionic does refuse an action it prints the line that fixes it. This is a minor release: it
adds verbs and one newly refused action (writing Claude Code's memory store), and nothing a
project already relies on is removed.

What you will notice:

- **A quieter Patrol, and `hold`.** When you decide an idle agent should keep running, say so
  once: `session-poker.sh hold <name> <reason>` records the decision on the agent's roster row.
  While nothing about that agent changes, the tick writes no stop order and prints one
  `held <name> since <at> — <reason>` line instead. A new message from the agent, a rewritten
  deliverable or a relaunch cancels the hold on its own. A `fill-declined:` answer now stands
  until a new task becomes ready or the plan's step moves, and the tick prints the standing
  answer. Both kinds of decline need a reason. A tick with nothing new prints a single
  `unchanged since <at>` line and owes no task-list refresh, a stand-down shows in the band as
  `STANDDOWN` rather than QUIET, and a Patrol started with an older prompt is told once to
  re-arm. Only the orchestrator can hold: a subagent's `hold` is refused.
- **Done means the agent said so.** An agent is counted finished only when its deliverable exists
  AND it has signalled completion since launch: a message that names the deliverable, a completed
  task notification, or the `Done marker:` file its brief names. A mid-task question no longer
  gets an agent stopped because its output file already exists. Briefs gain an optional
  `Done marker:` line for agents that report by file.
- **Hooks no longer time out on large commands.** The Bash and governing-skill hooks now read a
  command once, in one pass, instead of re-scanning it per check. Commands of 64 KB (long
  heredocs, quoted `python3 -c` bodies, a command behind a `cd`) are judged in under two seconds
  under both macOS `/bin/bash` 3.2 and current bash, where some used to run past the hook's limit
  and pass unchecked. A timed suite (`tests/hook-timeout.test.sh`) holds that line
  under both shells. The impact check the dispatch wall runs now skips nested worktrees and
  `.bionic`, so it answers in seconds at a project root holding several worktrees.
- **Every refusal prints a fix you can paste.** Each refusal site in the Bash walls, the stop
  wall, the dispatch wall and the stop guard (99 of them, listed in
  `tests/fixtures/refusal-inventory.md`) ends with the command or line that resolves it, or says
  why there is none. A landing
  refused for touching a file outside the brief prints the `amend … --files+` line, quoted so it
  survives a path with spaces, and a refused dispatch names its real cause once, with the roster
  rows it counted and the command that closes each.
- **The memory-store wall.** In a session engaged with a bionic run, writing into Claude Code's
  per-project memory store (`<claude home>/projects/*/memory/`) is refused, whether by Write, Edit
  or a shell redirect, `tee`, `sed -i`, `cp`/`mv`, `touch`, `mkdir` or `ln`, under every spelling
  of the home directory. The refusal says where that content belongs instead: the run's
  assumptions file or a rule proposal. Reading, listing and deleting still pass, and a session
  not engaged with a run is never refused.
- **Plan rows by command.** Five new `session-poker.sh` verbs edit the plan in place through the
  same safe write the task-add verb uses: `task-set <id> <column>=<value>…` changes those cells
  only, `step-line <N> <text> [--append]` writes a step's evidence line, `current <N>` moves the
  plan's step (and refuses 9, naming close-out), and `ledger-add` and `ledger-set` add and amend
  dispatch-ledger rows. A bad column, id or value, or an edit that raced another, is refused with
  the plan untouched. The canonical-sdlc step files now name these verbs where they used to
  describe a hand edit.
- **The brief advisory.** A dispatch brief whose body tells the agent to run a suite its
  `Suites:` and `Re-executes:` lines do not declare, or to edit a path outside its `Files:` line,
  draws an advisory naming the line to add. It never blocks the dispatch. Text inside
  `Read first:`, a code block or a "never" line is not read as an instruction.
- **A truthful version line.** On a plugin installed from GitHub, where the plugin directory has
  no `.git`, `/bionic:version` and doctor's header now print the commit recorded by Claude Code's
  plugin registry and say `github feed`, where they used to print `unknown` or call it another
  checkout. With no commit recorded the answer is `unknown`, never a guess.

Fixes:

- Fewer false refusals. Read-only agents (researcher, test-runner, auditor, critic) no longer
  count against the writer budget, and every test-runner counts against the suite budget. Not
  read as backgrounded: `a & b & wait`. Not read as a suite run: `tests/run.sh --dry-run`, `-h`,
  `--help` or `--list`, a glued input redirect from a suite file, or a script named `run.sh`
  outside the project's `tests/`. A `&&` inside a quoted commit message or notification command
  no longer draws the chain note, and stopping a background shell by its id passes the stop guard.
- The suite budget reads a `for` loop over a literal word list, and a variable holding a whole
  suite name, as the suites they run, so the right loop passes and the wrong one is refused by
  name.
- Bionic's dispatch rules reach a named teammate at start, as they already reached a subagent,
  and every role file carries the suite-spelling rule inline.
- The stop wall counts open writers the same way the tick and the dispatch wall do.
- Close-out writes an epic's wave row only into the shipped-waves table, even when the planned
  table above it lists the same wave (the limit 1.8.10 carried), and fills the row's ADR cell from
  the wave spec.
- `ledger-add` checks its id as well as its values, so an id carrying a newline can no longer
  write a forged plan line, and the plan-row verbs accept plain ASCII ids only, under any locale;
  a hold with a blank reason is refused; the fix lines this release touched print the plugin path
  quoted.
- The doctor-reads suite no longer depends on the `claude` and `npm` found on the runner's PATH.
- The Bash walls read `git` in any letter case. On macOS's case-blind filesystem `GIT push origin
  main` runs git, and it used to pass the protected-branch wall, the commit gate and the read-only
  role check unseen; `GIT`, `Git` and `/usr/bin/GIT` are now read exactly as `git`.

Known limits, carried to the next release:

- The memory-store wall does not see every way to write a file: `rsync`, `dd of=`, `tar x -C`, a
  symlinked path, process substitution, `cd -` into the store, and a write from inside an
  interpreter such as `python3 -c` all pass. When `BIONIC_CLAUDE_HOME` and `CLAUDE_CONFIG_DIR`
  name different homes, only the one that takes precedence is guarded.
- A very large command (about 200 KB), quoted or not, can still take over ten seconds through the
  Bash hook under `/bin/bash` 3.2, past the hook's limit, so the walls do not judge it. Commands up
  to 64 KB are inside the limit on the shapes the timed suite holds.
- Five older fix lines (in the stop wall, the stop guard and the dispatch wall) still print the
  plugin path unquoted, so they break when pasted from a plugin path containing a space.
- `bash run.sh` after a `cd` still reads as the full suite run.
- A `Done marker:` file must be strictly newer than the agent's launch, while a completion message
  sent in the same second counts.
- A refused `spawn-worktree.sh land` can remove the worktree's `.bionic` link before it refuses.
- Verification Matrix rows and Step-5 floor fields have no verbs yet and are still edited by hand.

One rule for a Patrol answer (ADR-041): an answer stands until the facts it answered change, the
tick prints every answer it honours, and an agent is done only when it says so. It amends
ADR-036's one-turn decline and reverses ADR-037's rejection of a decline kept on disk, because the
tick now reports what it holds.

## 1.8.10 — 2026-10-03

A session bound to no plan is now told so and left alone by every gate that acts on a plan,
engagement never hands a session a run another live session holds, and bionic owns the switch
that keeps Claude Code's auto-memory off: nothing bionic ships or commits cites a memory note
as the reason for a rule.

- REQ-1: An unbound session's `fallback <plan>` is announced and never acted on. Eight
  consumers print the one advisory `run_unbound_advisory` builds in `payload/scripts/lib/run.sh`,
  once per process, and take their `none` path: context-spend, the landing guard, the
  patrol-duties gate, the fill gate and patrol-revive in `payload/scripts/lib/stop.sh`, the
  dispatch wall in `hooks/dispatch-preflight.sh`, the commit gate in `walls.sh`, and the Patrol
  tick, which now names no FILL row from another session's plan. A writer dispatched from an
  unbound session is refused with `this session is bound to no run`; read-only roles pass, and
  a root with no open run is judged as in 1.8.9. The poker's other verbs and the
  governing-skill hook are unchanged. Tests: `tests/stop.test.sh` §UB (two plans, two sessions:
  the unbound one exits clean, the bound one is still refused `not launched: T5`),
  `tests/cross-gate-agreement.test.sh` §UB (seven gate arms, advisories byte-equal, and UB.8
  for the tick against its bound control), `tests/docs-pins.test.sh` §UB; the suites whose
  fixtures leaned on `fallback` now bind through `tests/lib/bound-marker.sh`.
- REQ-1, engagement: A session auto-binds only at its first engagement, and never to a run
  another live session is bound to. Such a session is written unbound and told why on the
  model's channel (`hookSpecificOutput.additionalContext`), naming the holder; a re-engagement
  keeps whatever binding the marker has, so a session left unbound binds by hand
  (`session-poker.sh bind`) or by writing its own plan. One behaviour changes for every session:
  one whose first engagement found zero or several live runs stays unbound when the root later
  drops to one. On resume and compaction, session-start's one-run line for an engaged unbound
  session gives the bind command and, when a live session holds the run, names it first
  (`hooks/engage.sh`, `bind_holders` in `payload/scripts/lib/binding.sh`,
  `hooks/session-start.sh`; `tests/engage.test.sh` E12–E13, `tests/session-start.test.sh`
  §15.6–15.12).
- REQ-1, close-out: `close-out.sh` binds its synthetic session to the plan being closed, so its
  gate dry-run judges that plan instead of passing an unbound commit, and `run` dry-runs after
  the Step-8 block is written and before `current: 9` and `delivered:`, so the gate reads an
  open plan's evidence. `run` now asks that gate, the census and the merge check BEFORE its first
  destructive act, and refuses before touching anything when the plan has no `Step 9:` line in
  `## SDLC State` or the epic plan has no `| wave |` table; `check` prints each as a `presence:`
  line beside the gate's own. A refusal exits 2 with branch, tmp, continuation and `current:`
  unchanged (`tests/close-out.test.sh` 4e, 4k–4q, 4u–4x and 4e q1.1–q1.14). Known, carried to
  the next wave's first row: the "epic already lists this wave" exemption matches a `| NN |` row
  in any table of `epic.plan.md`, so a wave listed only in the planned table closes without its
  shipped row being written (quiet omission, nothing destroyed; present since before 1.8.9).
- REQ-2: `CLAUDE_CODE_DISABLE_AUTO_MEMORY` joins `ENV_KEYS` in `payload/scripts/lib/env.sh`
  with default `1`, so setup writes it into the user `settings.json` `env` object and remove
  deletes it. A lower settings scope can still set it back; doctor says so. `remove.sh`'s
  `RM_ENV_KEYS` is pinned byte-equal to `ENV_KEYS` (`tests/env.test.sh` Group 1), and `env`,
  `fresh-home`, `doctor-reads` §18 and `command-relay` now encode four keys.
- REQ-3: Doctor's rows about this project now print under a `PROJECT` header, and among them is
  the new `auto-memory` row (`detect_auto_memory` in `detect.sh`, the row in `checks.sh`). It
  reads ✗ when the project's `.claude/settings.local.json` or `.claude/settings.json` sets the
  key to a value the CLI reads as memory on (anything but `1`, `true`, `yes` or `on`, case and
  surrounding spaces ignored), or when `~/.claude/projects/<slug>/memory/` holds files. Its hint
  names the file and key or the directory to clear by hand, never `→ /bionic:setup`. Its ✓ says
  what it checked: no override in project settings, no memory files under the slug. Managed
  settings, `--settings` and the launch environment are outside what it reads. The key unwritten
  shows on the ordinary `env:CLAUDE_CODE_DISABLE_AUTO_MEMORY` row (`tests/detect-probes.test.sh`
  Group 6e and its value cases, `tests/doctor-reads.test.sh` §20, and §DS DS.2a and DS.10b in
  the agreement suite).
- REQ-4: A reason cited from one site is written at that site (`units.sh`, `stop.sh`,
  `session-poker.sh`); a reason cited from many lives in one file, the new "Fixture fidelity"
  and "Anti-vacuity" rules in `.claude/rules/test-harness.md`, and the task-tools census in
  `env.sh`. `operational-rules.md` and `agent-discipline.md` read as decided, the four rules
  files' provenance lines cite ADR-002 rather than `.bionic/memory/`, and `remove.sh` no longer
  says `.bionic/` holds memory. `tests/docs-pins.test.sh` §RH pins each landing three ways (live,
  carried phrase removed, retired phrase planted), and a grep for a memory citation over
  everything bionic ships or commits prints nothing. The landed rules themselves are pinned:
  `tests/docs-pins.test.sh` §D2 reads each 1.8.10 landing in the repo `CLAUDE.md`, the
  `.claude/rules/` files, the orchestrator-dispatch block and the test-runner template, and goes
  red when one is removed.
- REQ-5: The store's 215 notes were triaged, and the 49 owned by a repo file met a wall-first
  bar: 34 landed as text plus the card's decision-format rule (repo `CLAUDE.md`, three
  `.claude/rules/` files, the new `.claude/rules/plan-authoring.md`, the orchestrator-dispatch
  block, the test-runner template), 5 were already said, 2 were declined (one because the role
  files' byte cap left no room), and the 8 a hook can enforce are carried over as six walls to
  build. Always-loaded bytes read 61,089 against 59,984 at 1.8.9, with the six role files at
  26,205 of 26,400 (61,087 at the final head). The 33 notes owned by the user's global CLAUDE.md
  are proposed text, applied only by the user.

One rule for what a session knows (ADR-040): four channels, each reviewed before it loads, and
no fifth; a lesson becomes a hook when one can enforce it, committed text when only a person
can, or nothing. The design named six acting gates; the build found the commit gate as the
seventh (Δ1), review found the Patrol tick as the eighth (Δ2), and the critic found close-out's
dry-run (Δ3) and engagement's sole-run bind (Δ4, Δ5); doctrine now says a first engagement
binds a sole live run no live session holds (Δ6).

## 1.8.9 — 2026-10-01

A contract widened with `amend` or `extend` is now the contract every wall reads, on a
teammate's roster as on an async one, and every `Re-executes:` line of a brief counts.

- REQ-1: The row `amend` or `extend` writes now carries the agent's latest identified self:
  its `status=`, `agent_id=` and `teammate_id=` come from the name's latest row that carries
  an id within the same dispatch cycle, so a teammate whose latest row is the recorder's
  id-less `confirmed` row is no longer widened invisibly. The suite-budget wall's pick for an
  id is one function, `roster_row_for_id` in `payload/scripts/lib/roster.sh`, called by the
  budget and commit-role arms in `walls.sh`, and `poker: amended` checks itself against it:
  the success line prints only when the wall's pick is the new row, otherwise one line names
  the row the wall reads and the verb exits 1; before the agent is identified it says the
  walls read the row once the agent is. The six comments that stated the old premise cite
  the one rule. Agreement tests: `tests/cross-gate-agreement.test.sh` §AM1–AM4 and AM6
  (amend, then the budget arm, a restart, the stop wall, `observe` and the tick fed one roster),
  `tests/roster.test.sh` R11–R12 and `tests/session-poker.test.sh` §29–§30.
- REQ-1, restarts: A restart after the orchestrator has acked a landing now re-identifies
  from the id's latest started row, so the amended run survives it, and keeps the teammate's
  `teammate_id` when that row has none (`hooks/execution-recorder.sh`; §AM5 and AM5b and the
  recorder suite's restart-after-ack cases). A plain restart's `duplicate-start` row copies
  the amended row as before. This closes the carry-over for async agents too.
- REQ-2: Dispatch lifts the union of every `Re-executes:` line's runs onto the roster row,
  de-duplicated in order, and the three-run cap counts across lines. A line inside a ``` or
  ~~~ fence (only its own character closes it) or an indented code block is an example and is
  not lifted. In a brief whose fences do not balance, or whose every `Re-executes:` line sits
  in a code block, every such line is read as a declaration, so a fenced example may lift
  beside the real runs. That trade is accepted: an over-admitted run shows on the roster row
  and can refuse the brief, while a dropped real run shows nowhere. A single multi-run line
  reads as in 1.8.8 (`payload/scripts/lib/brief.sh` `allhits`; the brief-lib cases in
  `tests/dispatch-preflight.test.sh`).
- REQ-3: A brief with runs, no `Suites:` and no impact command configured is refused with
  the fix `Suites: none beside Re-executes:`, 98 columns so the refusal fits its own cap, on the one-line refusal and first among the
  Fix blocks; a brief with no runs is refused as in 1.8.8 (`brief.sh`; the one-fault and
  two-fault gate cases in `tests/dispatch-preflight.test.sh`).
- REQ-4: When a declared run is too long for the budget refusal's line, the count reads
  `N declared run(s) (printed below)`, not `N run(s)`; the full command still prints after
  `On the budget:`, and a refusal whose run fits is unchanged (`walls.sh` `_budget_wire_list`;
  `tests/bash-walls.test.sh` §15).

One rule for a successor row (ADR-039): the identity is cycle-scoped, so a re-dispatched
name never inherits the previous agent's id (Δ1), and the recorder changes one line where
the design had left it untouched (D4 Δ2), because the `identified` successor was skipped by
the restart-after-ack name join.

## 1.8.8 — 2026-10-01

- REQ-1: The cron-ritual stop gate now blocks once and is discharged by the next
  `CronList`, whichever side of a `CronCreate` it falls on: a `CronCreate` with no
  `CronList` since the latest clear or resume marker still blocks, and the refusal's third
  step says `CronCreate` is needed only if the list left the session with no Patrol job of
  its own. The ritual text is one sentence true on the first Stop and on every later one.
  The skill's fresh-run arming instruction names `CronList` before `CronCreate`, in
  `dispatch.md` and its source block, and so does dispatch preflight's never-armed fix text.
- REQ-2: `session-start` now prints one `re-arm:` line on every engaged start, with or
  without predecessor state, whose tick and arm commands carry the hook's own resolved
  directory, so the root a session bakes into its Patrol is the root its hooks run from.
  `dispatch.md` directs the model to that line for `<plugin-root>` and no longer directs a
  registry read, and `/bionic:doctor` reports, naming both paths, when the registry root's
  `session-poker.sh` differs from the running hook root's.
- REQ-3: A `deps` cell may carry an external prerequisite token `ext:<slug>` beside task
  ids, and the plan validator admits it, refusing any token with a blank inside it. A
  pending row with an unsatisfied token is not in the ready set, so the fill wall passes a
  turn with a free slot and such a row without a decline line, and the tick names every
  held row on a `poker: HELD <id> ext:<slug>` line of its own. Removing the token returns
  the row to the ready set on the next read, and a decline line lasts one turn. The tick
  reads the plan table once per tick instead of four times.
- REQ-4: One library reader now produces every ledger finding — a status outside the
  scale's enum, a terminal row with no evidence line, an active row whose agent matches no
  roster row — and the tick prints each as a `poker: LEDGER <id> <finding>` line, before a
  subagent's commit finds it. The tick prints the HELD and LEDGER report in every state
  that decides a tick, once, including the disarm tick and the no-fill arms. The commit
  gate reads the roster, so an active row whose agent cell names a roster row commits with
  no `- T<n>:` line, and with no roster an agent-named row still needs one. The skill says
  task-scale ledgers have no write-time check.
- REQ-5: `adopt` now prints, per adopted row, one `budget:` line giving its suites and
  runs, or `none`. A suite-run refusal names the verb that widens the budget, `session-poker.sh
  amend <name> --reexec+ '<cmd>' --reason <why>`, using `--suites+ <suite>` when the
  refused command is a suite file, with the row name quoted as the roster carries it, so
  the line can be pasted as it stands. A row widened by `amend --reexec+` admits the named
  run on its next attempt.
- REQ-6: A `Re-executes:` run carrying an unfilled placeholder glued into a path is now
  refused as an unfilled placeholder, never as a redirection, and a brief whose only
  instrument was refused at the lift is refused for that instrument, never for having no
  `Files:` and no `Suites:`. The scaffold's `Files:` comment says a read-only brief omits
  it and keeps its other fields.
- REQ-7: A CI or PR wait is now a backgrounded command with a declared `Subprocess claim:
  <process pattern>`, named in the skill's Liveness paragraph and carried as an optional
  scaffold line. An undelivered row with a backdated transcript and a live claimed process
  ticks QUIET rather than NOTIFY, while a dead claim still notifies.
- REQ-8: The farm-out chain exemption now reads read-only chains as cheap and write chains
  as not. A chain of `git fetch`, `git rev-parse`, `date`, `gh pr view` and the like draws
  no nudge, while a chain that ends in `rm`, `mv`, `cp`, `mkdir` or `touch`, a `gh` verb
  other than `view` or `list`, or a non-GET `gh api` does. Each chain is split at every
  unquoted `|`, `;` and `&` and each command judged on its own, a redirect or pipe that
  writes a file counts as a write, and `sort` or `uniq` with an output flag or extra
  operands is not an observation.
- REQ-9: A commit refusal whose refused command also edits the bound plan now leads with a
  line saying so, because the gate read the plan at call start and the edit is not yet
  there; a commit whose command does not name the plan carries no such line. The line leads
  in every arm of the gate, not only the matrix arm.

Two views of one scaffold (ADR-038): the six role files now carry a reader view of the
brief scaffold, one clause per label, while `dispatch.md` and `SKILL.md` carry the author
template, and the two label sets are pinned equal. The role files shrink from 27060 to
26040 B under the unchanged 26400 B cap.

Migration for plans in flight: from 1.8.8 a task row's agent cell is the roster name the
dispatch gave the agent, not the role, and a row still carrying a role is refused by the
gate as naming no launched agent.

## 1.8.7 — 2026-09-24

- REQ-1: A task branch now lands onto the branch the bound plan names as its working
  branch, in whichever checkout has that branch checked out, whatever branch the main
  checkout happens to be on; a land with no bound plan, no readable working branch, or a
  working branch checked out nowhere is refused by name and merges nothing, and
  `stop-orders.sh standdown` lands through the same path, naming what it merged into.
  The busy check that holds a land back now reads where a suite is actually running —
  the process, not which session started it — so a land is no longer refused by an
  unrelated session's activity, and is no longer waved through by a suite the landing
  session itself is running.
- REQ-2: The commit gate now refuses a commit in a session bound to a plan that exists
  but cannot be read, naming the path; a bound plan that no longer exists still reads as
  closed, as before. The stop wall, dispatch preflight, the tick and the governing-skill
  hook all give an unreadable bound plan this same answer, instead of the "no open run"
  or "bound plan closed" some of them used to report for it.
- REQ-3: The evidence gate now reads `env`-prefixed git invocations, including `env -C
  <dir>` and `env --chdir=<dir>`, as the commit they perform, judged exactly as the
  un-prefixed form is. The read-only role arm refuses every git subcommand that creates
  a commit or moves a branch onto one, in every spelling the gate reads, while a writer
  role's ordinary merges are unaffected.
- REQ-4: A main-thread verb can now amend a live row's files, suites and re-execute
  budget, recording who changed it, when and why beside the row, and both the stop wall
  and the budget wall read the amended contract from then on; the verb refuses a call
  made from inside a subagent, an unknown name, or a closed row, and never touches the
  row's launch time, status or agent id. A message sent to a writer whose row already
  reports done puts that row back in flight, so the tick no longer stands it down before
  it reports again. A follow-up's reply closes the row on either reply shape the agent
  may send, and never reopens a row that was already acknowledged or stopped. `extend`'s
  reason is stored as plain data and no longer changes what any process-liveness check
  matches, and a stand-down deferred on a stale panel now names every row it deferred.
- REQ-5: Once a plan is past its Step-3 approval, a task is ready the moment it is
  pending and every prerequisite has landed, whatever step it belongs to; the tick's
  fill duty and the stop wall's fill duty both read this one ready set. The plan
  validator now requires every row at Step 5 or later to depend, directly or
  transitively, on every Step-4 row, reporting one line per offending row. A
  documentation row at Step 7 or later now waits for its own step to open — the release
  row can no longer be filled early, during Verify — and a main-thread verb adds a new
  row to the task table together with its evidence line and its prerequisites in a
  single act. Every turn of an engaged run appends one line to a fill ledger recording
  the free slots, the ready task ids, the agents actually launched, and any withheld or
  declined task with its reason; a report can read that ledger back as
  missed-opportunity minutes, and a fill refusal now states its counts and names the
  specific rows it could not launch.
- REQ-6: `session-poker.sh prompt` now prints the canonical Patrol prompt carrying both
  the marker and the tick command, and the session-start guidance points to it. A
  Patrol-marker turn that never ran the tick is refused once, naming the tick command,
  and Patrol's health is now judged by its last tick rather than its last marker turn,
  so a clock that fires without ticking reads as dead to both the death notice and the
  dispatch arming wall.
- REQ-7: A budgeted suite command is now admitted the same way whether or not it is
  followed by an output redirection or a `tee`, for every runner and for budgets
  declared only under a re-executes line. The cap of three re-executions now applies to
  the auditor role alone, with every other role bounded only by the field's own length
  limit, and every suite-wall refusal now suggests only spellings the wall itself
  admits, so running a refusal's own suggested remedy is no longer refused in turn.
- REQ-8: `stop-check.sh` and the stop guard now read the newest of an adopted agent's
  candidate transcripts — the launcher's and every adopter's — the same file the tick
  reads, so an adopted agent whose adopter holds the fresher copy is no longer reported
  idle against a frozen launcher transcript. After an adoption and a resume by name, the
  tick's liveness for that row now follows the file the agent is actually writing.
- REQ-9: Before Step-3 approval, only the read-only roles may dispatch; every other type
  — including a fork, a general-purpose agent, a bare `claude` invocation, or any
  unrecognized type — takes the writer path and is refused. A dispatch made from inside
  a subagent writes no row to the orchestrator's own roster, and delegation is one level
  deep: a nested dispatch may only launch a read-only role, a read-only role can never
  call the Agent tool itself, and a nested read-only helper remains bound by the commit
  wall even when it holds no roster row of its own. A dispatch refused for a missing
  scaffold now says plainly that the wall reads only the prompt text, and that the
  brief's scaffold must be copied into it.
- REQ-10: Dispatch preflight, the sweeper and the stop wall now close a name through one
  shared predicate — an acknowledgment later than the row's launch — instead of
  disagreeing on a MET marker without an ack. The governing-skill hook, the stop wall,
  the tick and dispatch preflight all read the writer budget through that same one
  strict reader, which refuses a `parallel-budget:` line whose `writers=` value is not a
  plain positive integer where the plan is read, rather than guessing at it downstream,
  and preflight prints the named backstop when a live plan carries no budget line at
  all. A restarted agent now re-occupies its existing slot without resetting the
  contract's original launch time, so occupancy and liveness checks see one continuous
  history across the restart instead of a fresh one.

## 1.8.6 — 2026-09-23

- REQ-1: A stop closes its own roster row — the tick acks a MET row once a fresh panel
  shows its agent gone, `stop-orders.sh stopped <name>` closes a row through the same
  sweeper path, and `standdown` drops a row only when it is acked and gone from a fresh
  panel; an abandoned tree still stands.
- REQ-2: `adopt` and the tick read an adopted agent's transcript against this session's
  own subagents dir first, falling back to the launching session's; the adopt report
  says the same.
- REQ-3: The writer budget is a measurement every plan carries — a `*.plan.md` Write
  without a readable `parallel-budget: writers=N` is refused where the plan is written,
  per Chris's Option 3 ruling.
- REQ-4: The stop wall's fill arm honours a tick's `fill withheld — HOLD` or
  `… EMERGENCY` line, anchored at line start; every other tick turn is judged against
  the wall's own ready set.
- REQ-5: The tick and the stop wall count occupancy from one source — every roster row
  of this session not yet acked; a gone UNMET row is named `poker: GONE <name>`.
- REQ-6: `current:` is read by one delegating body, and a Stop parses the ledger and the
  task table once each instead of twice.
- REQ-7: Every dispatch-preflight refusal takes the same exit status regardless of how
  many faults a brief carries.
- REQ-8: A read-only role's `git commit` — test-runner, researcher, auditor, or critic —
  is refused by name; other roles are untouched.
- REQ-9: The evidence gate's jurisdiction ends at the engaged repository — a scratch or
  nested-repo commit is admitted, judged only against an exact allow-list of placeable
  `-C`/`cd` shapes, with quote- and backslash-split spellings still caught.
- REQ-10: The impact command maps a template edit to its rendered file's suites, so a
  shared-block change reaches every consumer.
- REQ-11/REQ-12: The Step-3 plan template renders one `- T<n>:` evidence stub per task
  row, and its scaffold text is trimmed to what the card actually emits.
- REQ-13: §S13.4 distinguishes a row-assembling file from a presence test, and anchors
  every docs-pins doctoring site added since.

## 1.8.5 — 2026-09-22

- REQ-1: `done` is the one terminal word at every scale; the rigor-lane verdict arms are
  step-gated (numeric `current:` ≥ 6), so a finished task-scale row is not refused for
  verdicts that cannot exist yet.
- REQ-2: The PostToolUse bind arm names every exit, resolves the plan against the session's
  own root, and `bind_plan` names which refusal fired.
- REQ-3: Readiness is computed once, in `lib/fill.sh`, and read by the tick, the stop
  library's fill duty and the card; a turn past Step 3 that ends with a fillable gap is
  refused once, tick or no tick.
- REQ-4: The card reads `scale:`; a task-scale ledger renders under its own headings, the
  floor line comes from `impact-command:`, `step2` accepts a task-scale plan, and batch
  widths are printed per dependency depth.
- REQ-5: Step 0's budget recipe is the two-call form the library implements.
- REQ-6: The brief scaffold's `Suites:` line says which shapes count.
- REQ-7: A quoted pipe in a declared run is an argument, not plumbing; the roster stores
  `re_executes` percent-encoded and every reader decodes once.
- REQ-8: An over-cap `Re-executes:` brief is refused naming the dropped run.
- REQ-9: A matrix `evidence:` cell tolerates a trailing ` — <note>`.
- REQ-10: `session-poker.sh extend <name> <reason>` re-opens a MET roster row.
- REQ-11: A substituted step is not a pointer step: a commit from a task row's tree is judged
  by that row's arms whatever `use_worktree` says; the task-scale subject fork.

### Fixes found in verification

- T8/§S13.4: `extend`'s presence tests no longer spell the row-writer's literal.
- Floor: `steps/5.md` names `jit_check` and `jit_offer` again after the byte trim.
- Walk §14: `extend` decodes the copied `re_executes` before the row writer encodes it.
- R1/C2: the stop wall's fill width is the rung the tick reads, not the declared ceiling.
- R9: an unengaged session's plan-shaped Write journals nothing under `$HOME`.
- R15: four meanings the byte trim lost are back, paid inside the same surfaces.
- C1: `_EG_SUBSTITUTED` is set on both substitution forks, so the `use_worktree: false` twin
  refuses at `current: 5` what the `true` fixture refuses.

## 1.8.4 — 2026-09-20

- REQ-1: An active task's commit is never refused by the run's floor.
- REQ-2: The landing gate charges a writer tree only with its own edits.
- REQ-3: A compound that changes directory before its commit is judged where the commit
  lands, or refused for it.
- REQ-4: A tree of another repository is exempt from this run's step arms, with the reason
  printed.
- REQ-5: Plan-authoring refusals name the cell and the shape.
- REQ-6: Close-out accepts the plan's own working-branch shape.
- REQ-7: The brief scaffold teaches the span rule the parser applies.
- REQ-8: A dropped `Suites:` token is never silent.
- REQ-9: The floor streams each suite's verdict as it lands.
- REQ-10: Advisory readings are reported apart from the gating tally.
- REQ-11: A BOM-prefixed plan gets the same loud fault list as its LF twin.

### Fixes found in verification

- R1: A trailing `#` comment on a `Suites:` line no longer triggers a dispatch refusal for
  a dropped token.
- C1: The commit-subject fork no longer raises the judged step for an `active` row below
  step 4.
- C3: A command that names one directory twice before its commit is now refused for that
  shape instead of being judged at the wrong one.
- C4: Close-out's worktree census now falls back to the tracked-branch glob when a plan's
  `## Tasks` table carries no `worktree` column, so a plan written before this wave keeps
  its unmerged-work refusal.
- R6: `units_validate`'s docblock was reconciled with its own body.
- R7: The row-invalid refusal now names all twelve columns instead of ten.
- R8: The two test sections that shared the number 13 were renumbered.

### Known carry-overs

See `.bionic/docs/ideas/next-wave-after-184.md`.
