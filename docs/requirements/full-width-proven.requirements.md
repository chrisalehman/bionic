---
governing-skill: agent-skills:idea-refine
sdlc-step: 1
epic: epic-23-bionic-tech-debt
wave: wave-58-full-width-proven
intent: build
rigor: double
review-cadence: once
fix-policy: S1,S2-on
fix-cap: 10%
regression: yes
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
working-branch: wave/58-full-width-proven
integration-branch: main
seed: ideas/bionic-2.8.0-charter.md
source: ideas/bionic-2.8.0-charter.md · record/wave-57-own-rules-flat-cost/continuation.md · ideas/2026-12-06-carried-from-wave-57.md · record/epic-23-bionic-tech-debt/charter-2.8.0-issues.md · record/wave-58-full-width-proven/research-read-path.md · record/wave-58-full-width-proven/research-issues-270.md · record/wave-58-full-width-proven/research-landing-wait.md · record/wave-58-full-width-proven/research-measure-270.md · record/wave-58-full-width-proven/issues/
release: 2.8.0
created: 2026-12-06
---

# wave-58-full-width-proven — bionic 2.8.0: the run fills its width, at a cost that stays flat, and proves the last release as it goes

## Goal

Ship bionic 2.8.0 in five themes. The run proves 2.7.0: its records are tracked and each of its claims is set beside what this run showed. The run fills its width: no slot is held by an agent with nothing to do, a run only its orchestrator can move says so, and a row lands on its own check, with its wait read in parts. Cost stays flat for real: what a command loads does not grow with the run, and a hook holds its deadline under the shell it runs under. The person sees and decides less, and better: the release card fits a screen or two and agrees with the proof, a ruling the orchestrator makes takes one shape, and a rule given mid-run has a home. Small fixes ride along: typed words cannot corrupt what is kept, and the carried findings are closed by name.

## Context

The person ruled the scope on 2026-12-06: "I would like to tackle all 5 themes", in one wave, with proof of 2.7.0 baked in. Fourteen open issues are in (64, 81, 98, 99, 101, 102, 103, 104, 106 to 111) and two are out (60, 62). Each issue's text as read that day is under `record/wave-58-full-width-proven/issues/`.

What was read at the 2.7.0 head (`8ad16ef6e`) before this file was written, each in its record:

- None of the fourteen issues is fixed. Issue 111 is partly built: a table the verb cannot parse is already refused; verdicts in words it does not know still register nothing in silence.
- A landing's wait in wave 57 was 61% queue, 21% the row's own suites, 10% returns and 5% the line stuck on two rows. Most of the queue fell behind one suite's runs. The record cannot say what share was a slowed machine.
- The kept state is two parts for 99% of its bytes, and on the real wave 57 log 91% of one part's bytes are also in the other. Most of what is kept as written is read only for a count or a latest result.
- The speed tool times every command under the newer shell, and every hook runs under the system shell. The times 2.7.0 stated for its hooks were not taken under the shell they run under.
- Measured at this head: every timed command starts the same number of programs at 1,914 and 11,701 lines, and none is at half its 2.6.0 count (the tick 483 against 602, the card 621 against 833, resume 660 against 782, the report 421 against 469). Seconds still grow, by 0.08 to 0.13 s per 1,000 lines. The kept state is 567,635 bytes at the shorter length and 2,452,944 at the longer. The close and `ready` still read the whole log.
- The commit wall, under the system shell at 20,001 lines, judged every run in 8.11 to 8.51 s of its 11. It grows by about 0.28 s per 1,000 lines there and would reach its limit near 30,000. So issue 107's row is not ordered ahead of the others; its criteria stand.
- The turn-end hook, under the system shell at 20,001 lines, took 7.60 to 8.03 s on every run, past the 7 s at which it ends itself unjudged. It took 4.77 s at 11,701 lines and grows by about 0.37 s per 1,000. Under the newer shell it took 0.46 s. On a long run every turn end is therefore late, which 2.7.0 made quiet and did not make rare. The dispatch wall has no time: the speed tool does not time it.
- The stop hook and the commit wall are still over their ceilings by the speed tool's count: 36 against 32, and 144 against 141.

Owed by the plan and not a criterion here, because it is an act of the run and not what the product does: one whole run of every suite at the 2.7.0 head before the first build row lands, a red there being a fix row.

Measured goals, carried on the plan's `goals:` line and read on the scorecard, none of them a gate: five stops or fewer after the plan's approval (2.7.0: 17); a median of 15 minutes or less from ready to landed (2.7.0: 43); the tick and the release card in 3 seconds and resume in 5, at about 5,850 lines.

Every defect is shown on 2.7.0 by its row's failing test before it is fixed. One that cannot be shown is closed by name.

Ruled by the person on 2026-12-06, each in the run's log:

- D1 ("D1: 1"): a ruling the orchestrator makes is kept honest by the shape it must take and the review the run already has, with no reader before the build. REQ-17 is that ruling.
- D2 ("D2: 1"): a landing waits only on its own check, where the charter had asked only to measure the wait. REQ-24 is that ruling, and REQ-7 stays as its measure.
- D3 ("D3: 1"): the patrol infers no stalled agent from silence; liveness is the platform's fact and time is the contract's. REQ-19 is that ruling.
- D4 ("D4: 3"): the two findings about a false notification from the watcher's witness, carried twice and never observed, are closed: not built, not carried and not listed as a limit. The person's words: "hypothetical conjecture that should just be purged".
- D5 ("D5: 1"): halving the programs each command starts is no longer a target. The counts are still measured and reported, and the ceilings at today's counts still hold (REQ-11).

REQ-10 and REQ-23 were withdrawn on D5 and D4, and their numbers are not reused.

## Theme 1 — the run proves 2.7.0 as it goes

This run is the first driven by 2.7.0, and it leaves a record of whether 2.7.0 did what it claimed.

### REQ-1 — 2.7.0's records are tracked

The decision records, the design and the requirements of 2.7.0 are in the repository, where the installed commit wall refused them seven times at the last close.

provenance: the seed, item 7; the continuation, "Ruled at close"

- AC-1.1 ADR-103 to 108 and the design and the requirements of 2.7.0 are files under `docs/` at the release head, each the same as its source. Fails when: one is absent from the release head, or differs from its source.

### REQ-2 — 2.7.0's claims are tallied

Each thing the 2.7.0 entry claimed is set beside what this run showed, in one record the release notes can cite.

provenance: the 2.7.0 entry of the CHANGELOG; wave 57's T51.md as the form

- AC-2.1 One record lists each of seven claims with a verdict (held, failed or not exercised) and the events of this run's log that show it: an overrun lands with its number; a standing approval answers the asks it covers; the session is woken once per change of facts and never for an agent at work; a late turn end is quiet; the commit wall answers in time; the release card is shorter; the release card reads the whole run and the release check truly. Fails when: a claim has no verdict, or a verdict of held or failed cites no event.
- AC-2.2 The same record lists each of the nine issues closed on 2026-12-06 (89, 90, 91, 92, 94, 95, 96, 97, 100) with whether its defect recurred, and a recurrence names its fix row. Fails when: an issue has no line, or a recurrence names no row.

## Theme 2 — the run fills its width and lands without waiting

A run keeps every slot it has at work, says so when only its orchestrator can move it, and can say where a landing's wait went.

### REQ-3 — An idle writer frees its slot

A slot is never held by an agent with nothing to do.

provenance: issue 99; wave 57's record shows 371 minutes in six stretches

- AC-3.1 A writer whose row is queued on the line and whose agent is idle is ordered stood down by the next pass. Fails when: a pass leaves such a writer on the panel with no order.
- AC-3.2 A writer blocked on a dependency, a ruling or the person is left up. Fails when: a pass orders one stood down.
- AC-3.3 A row that comes back after its writer was stood down is offered to a fresh writer in the row's own tree, with the return's reason and its log. Fails when: the return names the stopped writer, or the row waits with no writer and no wake.

### REQ-4 — A stuck run says so once

A run that only its orchestrator can move wakes the session and names what is owed.

provenance: issue 81, its second ask

- AC-4.1 On an open run with no agent running, no row ready and no ask the person's, the pass wakes the session and names what is owed: the regression at the head, and each review the head leaves uncovered. Fails when: that pass decides quiet, or the wake names nothing owed.
- AC-4.2 Over the same facts it wakes no second time inside the gap. Fails when: the next pass over unchanged facts wakes again.

### REQ-5 — A watcher shows it is alive

A silent watcher can be told from a stopped one.

provenance: issue 81, its third ask

- AC-5.1 The watch record carries the time of the watcher's last pass, written on every pass. Fails when: a pass ends and the record's time has not moved.
- AC-5.2 The doctor draws a watcher whose last pass is older than three intervals as stopped, and one inside them as watching. Fails when: a watcher with an old pass time is drawn watching.

### REQ-6 — No width ask on your wait

Rows that wait only on the person raise no width question, since no split or reorder can move them.

provenance: issue 104, its second ask; 1,140 of wave 57's 2,561 narrow minutes had only an ask open to the person

- AC-6.1 While every waiting writer row waits only on the person, the pass asks no WIDTH. Fails when: it asks one.
- AC-6.2 When one waiting row waits on something a split or a reorder could move, WIDTH is asked as before. Fails when: that pass asks none.

### REQ-7 — A landing's wait is split

The landing report says where each landing's wait went, so a target can be set against a part and not the sum.

provenance: the scorecard; research-landing-wait.md rebuilt the parts by hand from the log

- AC-7.1 The landing report prints each landing's wait in four parts (queued before the line took it, at the gate, its suites running, returned until ready again) and each part's median and 75th percentile over the run. Fails when: a landing's parts do not sum to its whole within a minute, or a part is absent.
- AC-7.2 For a row that queued behind another batch, the report names the suites that batch ran and their minutes. Fails when: a row queued behind a running batch prints no suite.
- AC-7.3 Each suite run's record holds a reading that moves when the machine's program starts slow down. Fails when: a run on a machine whose starts are ten times slower reads the same as one on a clear machine.

### REQ-24 — A row lands on its own check

A landing waits only on its own check: rows are checked side by side while the machine has room, and one slow or failing check holds no row but its own.

provenance: the person's D2; research-landing-wait.md: 61% of wave 57's landing wait was queue, 898 minutes of it with room on the machine

- AC-24.1 A row that says ready while the line checks other rows starts its own check as soon as the machine has room. Fails when: it stays queued, with room at the gate, until the check ahead of it ends.
- AC-24.2 A row whose own check passes lands without waiting for another row's check to end. Fails when: a row whose check is green waits on a slow or red check ahead of it.
- AC-24.3 A check that fails or runs long returns its own row only. Fails when: another row is returned or held for it.
- AC-24.4 Two rows that change the same file never both land on checks that each ran without the other. Fails when: the working branch holds two such rows and no check ran on the pair.

### REQ-8 — A stopped line wakes you

A landing line that stops on a row it cannot record is named to the session, not restarted in silence.

provenance: the digest, issue 100's one edge; confirmed by reading in research-landing-wait.md

- AC-8.1 When the line stops on a row whose return it could not record, the next pass wakes the session naming the row, and starts no new line for it. Fails when: a pass restarts the line for that row, or wakes nothing.

### REQ-26 — The load has one limit

A busy machine makes a test run wait and stops no writer: the gate, the run's admission controller, is the one limit on the load, and it counts a run at the load the run adds.

provenance: the person's ruling of D40 on 2026-12-06 (its sixth round, "1"); measured in record/wave-58-full-width-proven/research-load-limit.md

- AC-26.1 With the five-minute load over the limit and no room, a tick orders no writer stopped and returns no row to pending; it offers no writer, and its gate line states the load and that there is no room. Fails when: a stop is ordered, a row is returned, or a writer is offered.
- AC-26.2 The stand-down for the load is gone: its function, its hold test, its duty, the wake that ranks it and every sentence that tells the orchestrator to stop a writer for the load. Fails when: one of them stands.
- AC-26.3 A suite's promise is in the unit of the limit: its kept processor cores times the load one kept core of a run adds on this machine, a factor the tool learns at each run's end (the middle of the last 60 readings, at least 1, at most 3, and 1 while none is kept); admission and the room question read that one figure. While anything is admitted a run is promised it whole, never less because the room free is smaller; with nothing admitted its promise counts as no more than the room free, so a run alone never waits on its own promise. Fails when: a run of 1.5 kept cores whose end left a factor of 2 is promised less than 3 beside an admitted run, the promise is the kept cores alone while a factor is kept, or a run waits with nothing admitted and a core free.
- AC-26.4 The room held for an open writer with no run admitted or waiting is the middle of the kept costs times the same factor, read where admission reads it, and the fixed figure only while no cost is kept. Fails when: costs are kept and the room held is the fixed figure.
- AC-26.5 The measure is stated before the change: the row's record gives, for twenty or more runs of this run's own log, each run's kept cost by the old rule and by the new beside the load read while it ran. Fails when: the table is absent, or the code is changed against a table in which the new rule stands further from the load than the old.

## Theme 3 — cost that stays flat, for real

What a command loads is the same on a long run as on a short one, measured under the shell it runs under.

### REQ-9 — What a command loads is flat

What a timed command loads does not grow with the run. 2.7.0 met this for the log and missed it for the kept state, which was 97% of the log's size.

provenance: issue 101 and its comment; the second audit's finding 6

- AC-9.1 At 100 rows, each timed command loads no more bytes on a log of about 11,700 lines than on one of about 1,900, beyond the lines added since its last reading. Fails when: a command's load on the longer log exceeds its load on the shorter by more than those lines.
- AC-9.2 The speed tool prints, for each timed command at both lengths, the bytes it loads and its seconds, each hook timed under the shell its first line names. Fails when: a hook's time is taken under another shell, or a command's bytes cannot be read from one run of the tool.

### REQ-11 — A ceiling is the tool's count

A ceiling is held by the count the speed tool prints, in one table.

provenance: issue 109; the seed, items 3 and 16

- AC-11.1 The suite that holds the ceilings takes each count from the speed tool's own print on the tool's own copy. Fails when: a command the tool counts over its ceiling passes the suite.
- AC-11.2 One table states the ceilings. Fails when: two files state a ceiling for one command and differ.
- AC-11.3 The stop hook and the commit wall start no more programs than their ceilings, by the tool's count. Fails when: either is over.

### REQ-12 — The wall judges in time

A hook with a deadline holds it under the system shell at a long run's length.

provenance: issue 107; seen on 2.6.0 at about 23,000 lines, 11 to 12 seconds against a limit of 11

- AC-12.1 Under the system shell, on a run whose log holds 20,000 lines, the commit wall judges a commit inside its limit, and a suite case times it there. Fails when: the wall refuses that commit for time, or no case runs it under the system shell at that length.
- AC-12.2 The turn-end hook and the dispatch wall each finish inside their limits under the same shell at the same length. Fails when: either does not.
- AC-12.3 A command refused for time three times running is told what to do next. Fails when: the third refusal prints only what the first did.

### REQ-13 — The watch backs off

A watcher whose pass outlasts its interval does not run passes back to back.

provenance: issue 64's remainder, as the digest states it

- AC-13.1 After a pass that took longer than the watch interval, the next pass starts no sooner than that pass's own length later. Fails when: on a machine where each pass outlasts the interval, passes run with no rest between them.

### REQ-14 — An open epic is not archived

The close moves nothing of an epic that still has a wave to come.

provenance: issue 64, comment c; seen at the 2.2.0 close, unverified since

- AC-14.1 The close archives nothing of an epic whose plan names a wave not yet delivered, whether or not that wave has a plan file. Fails when: a close moves the epic's records while its plan names a later wave.

### REQ-27 — A fold costs by its length

Folding a text to one line takes time in step with the text's length.

provenance: measured in this run on 2026-12-06 and ruled by the person as D42

- AC-27.1 The fold of a text gives the bytes it gave at 2.7.0. Fails when: a text holding a tab, a carriage return, a control byte, blank lines or no last line break folds to other bytes than it did.
- AC-27.2 A text of one million bytes in lines folds inside 60 seconds. Fails when: the fold's time grows with the square of the text, as at 2.7.0, where the changelog took over six minutes.

## Theme 4 — what the person sees and decides

The person is reached less often, and what reaches them can be acted on as read.

### REQ-15 — The card fits a screen or two

The release card puts its decisions where they are read: counts in place of lists, findings in plain words.

provenance: issue 106; the 2.7.0 run's card is 583 lines, 460 of them hand acts

- AC-15.1 Drawn over a run of 70 landings, 200 hand acts and 50 criteria, the release card is at most 100 lines. Fails when: it is longer.
- AC-15.2 Hand acts print as one count per kind with the path of the record that lists them, and a landing prints no suite list. Fails when: the card prints a line per hand act, or a suite list.
- AC-15.3 A finding that needs a decision prints its stated sentence, with no file or line reference. Fails when: the card prints a reviewer's shorthand for it.
- AC-15.4 A planned run that a whole run answered reads answered. Fails when: it reads not run under a line saying a run answered it.
- AC-15.5 A criterion that was checked and refuted reads refuted. Fails when: it reads not run.
- AC-15.6 Rows added to the plan by hand are counted with the rows made on the orchestrator's own call. Fails when: a row added by hand is in neither count.

### REQ-16 — The card reads the proof

What the card says about a criterion agrees with the record that proved it, and a record that proves nothing is refused where it is written.

provenance: issues 98 and 111; the seed's stops count

- AC-16.1 A criterion the auditor's registered record confirms reads confirmed, whatever the record's overall result. Fails when: an overall result of flag draws a confirmed row as refuted.
- AC-16.2 The auditor's page says whether a waived row counts toward its overall result. Fails when: the page is silent on it.
- AC-16.3 A walk or criteria record whose verdicts are in words the verb does not know is refused, and the refusal names the words it takes. Fails when: such a record registers and discharges nothing in silence.
- AC-16.4 A row that records criteria cannot land while every criterion of the plan still reads pending, and the refusal says so in one line. Fails when: it lands.
- AC-16.5 The brief of a row that writes a criteria or walk record states the record's shape. Fails when: that brief names no shape.
- AC-16.6 The count of stops since the plan's approval counts only asks the person answered. Fails when: an ask still open is counted as answered.

### REQ-17 — A ruling takes one shape

A design ruling the orchestrator makes mid-run is recorded in one shape, a fence is named as one, and the review that already reads the whole reads the rulings with it.

provenance: issue 102; the person's rule of three lines before a design ruling; D1

- AC-17.1 A ruling is recorded only with its cause, whether the thing should exist and where, and whether it removes the cause or fences it; a fence is recorded as a fallback with what it leaves in place. Fails when: one is recorded with a part missing, or a fallback with nothing named as left.
- AC-17.2 The release card counts the run's own rulings and names each fallback with what it leaves. Fails when: a fallback in the log is absent from the card.
- AC-17.3 The brief of the review that reads structure carries the run's rulings. Fails when: a run with a ruling renders that brief without it.

### REQ-18 — A rule has a home when given

What the person delegates mid-run has a home when it is said, and the two rules they had to give twice are settings or defaults.

provenance: issue 103, its three parts

- AC-18.1 A standing instruction can be carried out of the run by reference: it ends for this run's agents, the log records where it went, and the continuation lists it. Fails when: the close refuses on an instruction so carried, or the continuation omits it.
- AC-18.2 The release card names each standing instruction that has no home. Fails when: the first word of one comes at the close.
- AC-18.3 When an instruction's fate was put as a numbered decision, the ruling supplies the words. Fails when: the disposal is refused for want of typed words after such a ruling.
- AC-18.4 Who may raise the cap on fix rows is a setting on the configuration card, the orchestrator unless set to the person; every raise is logged and listed on the release card. Fails when: with the setting unset a raise opens an ask, or a raise is absent from the card.
- AC-18.5 The page the orchestrator loads for steps 4 to 9 says: on reaching something only the person can settle, stage around it, carry on with what else is open, interrupt only when nothing can move, and end with one report. Fails when: the page does not say it.
- AC-18.6 When an approval was put as what an option of a numbered decision grants, the person's ruling of that option records the approval. Fails when: after such a ruling the approval is refused for want of typed words, or a ruling of another option records it.

### REQ-25 — One test for every call

The orchestrator decides fix now, defer or ask from the pages alone, by one test stated once.

provenance: issue 112; the person's "Add 112" of 2026-12-06

- AC-25.1 The test for every judgment call of a run is one sentence: is this the most elegant design from first principles, and is the change made at the layer where the problem lives. It is stated once, on the skill's page; the decision page, the review's disposition and the senior implementor's page cite it and do not restate it. Fails when: the sentence stands on a second page, or one of the three does not cite it.
- AC-25.2 Beside the test, the page says what follows from it: defer what belongs to a later wave and name it on the release card with its reason; mend now what later waves depend on or what this wave already has open; bring to the person only a hard architectural call with effects beyond the wave, their own steps and what their rules reserve; decide the rest and list it on the release card. Fails when: one of the four is absent.
- AC-25.3 A run does not stop on the person at the cap: with the raiser unset, a fix row past the cap raises it by one logged line, a row born on the orchestrator's own call included. Fails when: such a row past the cap is refused or opens an ask.

### REQ-19 — A working agent wakes nothing

An idle session is silent. The patrol wakes on what the platform and the contract say about an agent, and infers no stall from silence.

provenance: issue 110; AC-17.1 of 2.7.0, waived at its release; the person's D3

- AC-19.1 An agent in its turn that writes nothing for longer than its note interval, inside its declared time, wakes nothing. Fails when: the session is woken for it.
- AC-19.2 An agent that stops without delivering is named to the session once, by the pass its stop starts. Fails when: it is never named, or is named only after an interval of silence.
- AC-19.3 An agent still in its turn past its declared time is named. Fails when: it is not.
- AC-19.4 A pass over a run that waits only on agents at work, on a whole run already started, or on the person wakes nothing and writes nothing to the terminal. Fails when: that run's session is woken.

## Theme 5 — small fixes, as riders

Defects with a known cause and a small fix land with the rows that touch their files.

### REQ-20 — Typed words cannot corrupt

Nothing the person types can change how the kept state is read.

provenance: issue 108; 2.7.0's Known limits

- AC-20.1 A standing approval whose words hold the byte the kept state is split on is recorded, and every later load reads the standing approvals and the landing lines as before. Fails when: a load after it reads either wrongly.
- AC-20.2 The same holds for a waiver's words and every other typed value that is kept. Fails when: one typed value holding that byte changes a later load.

### REQ-21 — Checkpoint rows read right

A checkpoint row is read from the run that answers it.

provenance: 2.7.0's Known limits; the seed, item 11

- AC-21.1 A whole run started for two checkpoint rows is known as running by both. Fails when: the second reads due while the run that answers it runs.
- AC-21.2 Two checkpoint results recorded at one commit are both read. Fails when: only the newer is seen.
- AC-21.3 A checkpoint row that a green whole run answers is closed by that run. Fails when: its result has to be recorded again by hand.

### REQ-22 — Carried findings are closed

The review findings carried by their records are built or closed by name.

provenance: the seed, items 8, 9 and 12 to 15

- AC-22.1 The one-reader check refuses a read of the run's log by a program it does not name, and a read of a path taken from a nested call. Fails when: either passes.
- AC-22.2 With the kept state unreadable, the standing approvals are read from the log and answer the same. Fails when: the two answers differ.
- AC-22.3 A wall whose deadline passes while it answers leaves one answer on its output. Fails when: it leaves two.
- AC-22.4 The suites' finish check sees a branch moved or made in the real repository, not only its checked-out commit. Fails when: a suite that writes a ref elsewhere passes it.
- AC-22.5 Two uses of one standing approval recorded at the same moment are both kept, each once. Fails when: one is lost or counted twice.
- AC-22.6 With no release named, the start check and the size checks give one answer. Fails when: one holds its lines and the other holds none.

## Not Doing

- Issues 60 and 62: Code Mode and the task list at epic scale.
- A reader before a ruling: weighed after this run counts its rulings and what the review overturns.
- A limit across sessions: no run has had two sessions' watchers on one machine collide.
- The landing line's polls: the wait is split first, and polling was not a part of it.
- A command entry's estimate: no row has been refused for it since 2.7.0 keyed cost by content.
- A time target as a gate: seconds depend on the machine; bytes and counts are the gates.
- Half the 2.6.0 starts: the person's D5; a round number that stood in for time and deadlines.
- The unfiled tool defects: six of the seed's still hold and none is filed; filed on the person's word.
- WD7.c's row shape: a fixture's typo, fixed by the row that next edits that suite.
- A required identity check: the person's open decision from the 2.7.0 close; branch rules are theirs.
- The structure debts: burned only where a row touches one; theme 3 rebuilds where many sit.
- The comments' share: a wave of its own.
- Further cuts to the tests: the room is set at the plan card.
- Linux and other hosts: the first Linux or WSL host reopens it.
- A second release: one wave, on the person's ruling.

## Inherited deferrals

adopted: record/wave-57-own-rules-flat-cost/critic-adversarial.md#1 as REQ-21
adopted: record/wave-57-own-rules-flat-cost/critic-adversarial.md#3 as REQ-21
adopted: record/wave-57-own-rules-flat-cost/critic-adversarial.md#4 as REQ-21
adopted: record/wave-57-own-rules-flat-cost/critic-adversarial-r3.md#1 as REQ-20
closed: record/wave-56-a-release-converges/critic-adversarial.md#3 never observed in any run; the person's D4 of 2026-12-06 closes it, not carried and not listed as a limit
closed: record/wave-56-a-release-converges/critic-adversarial.md#4 never observed in any run; the person's D4 of 2026-12-06 closes it, not carried and not listed as a limit
