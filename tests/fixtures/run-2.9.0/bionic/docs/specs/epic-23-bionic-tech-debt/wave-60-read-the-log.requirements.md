---
governing-skill: agent-skills:idea-refine
sdlc-step: 1
epic: epic-23-bionic-tech-debt
wave: wave-60-read-the-log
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
working-branch: wave/60-read-the-log
integration-branch: main
seed: ideas/bionic-2.9.0-read-the-log-charter.md
source: ideas/bionic-2.9.0-read-the-log-charter.md · specs/epic-23-bionic-tech-debt/wave-59-trusted-flat-free.requirements.md · record/wave-58-full-width-proven/continuation.md · record/wave-59-trusted-flat-free/timed-readers.md · record/wave-59-trusted-flat-free/T63-inventory.md · record/wave-59-trusted-flat-free/orchestrator-notes.md
release: 2.9.0
created: 2026-12-10
---

# wave-60-read-the-log — bionic 2.9.0, completed: read the log, delete the summary, and guardrails the tool enforces

## Goal

Ship bionic 2.9.0 in six themes. Whole-head proof, whose call, a card that reads true and width that frees itself are wave 59's finished themes, carried word for word and released here once verified and reviewed. Read the log replaces wave 59's unfinished theme: the stored summary of a run is deleted, every command answers from the run's log, the checks that run on every tool call answer from one small key/value file, and no command is slower for it. Guardrails and riders: a slow test suite is shown and never blocks a landing, the tool refuses `git stash` from a worker, and wave 59's small fixes ride along.

## Context

The person ended wave 59 on 2026-12-10 and set this wave's purpose: "We immediately start a new wave to rip out this fucking garbage and complete 2.9.0." They approved the charter the same day: "Yes, I approve it."

What the charter measured on 2026-12-10 (`record/wave-59-trusted-flat-free/orchestrator-notes.md`, `timed-readers.md`):

- The whole of the longest log (5,925 lines, 1.4 MB) reads in 36 ms. One question asked through the summary takes 63 ms, and the summary file is larger than the log.
- What is slow is working out every answer at once: 1.7 to 1.8 s on a log of 11,701 lines.
- The nineteen timed commands reach 137 functions that read the summary.

What carries from wave 59, read from its log on 2026-12-10: 86 rows landed, and every build row of the four carried themes and the riders is among them. REQ-1 to REQ-18 and REQ-23 to REQ-32 keep wave 59's numbers and words, so each criterion's test, already landed, is found by the same name. Three wordings changed: REQ-1 reads wave 59's log beside this run's, AC-16.2 no longer names the stored state, and "the seed" in a provenance line became "wave 59's charter". REQ-22 carries into the read-the-log theme. REQ-19, REQ-20 and REQ-21 are not carried: they asked for a flat cost and one door to the stored answers, and this wave's REQ-33 to REQ-37 take their place. Nothing of wave 59 was verified as a whole or reviewed, and this wave does both.

The rules of the wave are the charter's: measure first; goals are outcomes; count before replacing; one retry, then ask whether it should exist; growth is the orchestrator's to judge; a landing runs the tests of its own change and the full test run happens once, at the end.

## Theme 1 — whole-head proof

A released head is proved as a whole, and the release leaves a record of whether 2.8.0 did what it claimed.

### REQ-1 — 2.8.0's claims are tallied

Each thing 2.8.0 claimed is set beside what wave 59's run and this one showed, in one record the release notes can cite.

provenance: the continuation, "What the next run should read first"; wave 58's claims-2.7.0.md as the form

- AC-1.1 One record lists each of the thirteen claims the continuation names, the landing line first, with a verdict (held, failed or not exercised), the events of wave 59's log or this run's that show it, and what would have proved it false. A claim that failed names its fix row. Fails when: a claim has no verdict, a verdict of held or failed cites no event, or a failed claim names no row.
- AC-1.2 The same record lists each of the eight issues closed on 2026-12-07 (81, 98, 103, 104, 107, 108, 110, 111) with whether its defect recurred, and a recurrence names its fix row. Fails when: an issue has no line, or a recurrence names no row.

### REQ-2 — A standing red is the same red

A failing check lands as a failure the branch already carries only when the same failure is shown on both sides, and the person is told.

provenance: wave 59's charter, item 3; the 2.8.0 entry's Known limits

- AC-2.1 A red check whose log and the head's log both hold no line beginning `FAIL: ` is not judged standing, and its row comes back. Fails when: such a row lands.
- AC-2.2 A suite's end is read only from an end line that names the suite that ran. Fails when: a suite that prints another suite's tally line and then dies is read as ended.
- AC-2.3 After a row lands on a standing red, the release card, the situation report and the tick each name the suite. Fails when: one of the three prints nothing of it.

### REQ-3 — A landing runs its own tests

A row's landing runs the tests its change touches, read from the change itself, with no list kept by hand.

provenance: wave 59's charter, item 8; the person's D7 of wave 59

- AC-3.1 A row's landing list is the suites its commits change or add, read from the change at the landing. Fails when: a row changes a suite and its landing does not run it, or the landing runs a list written before the change existed.
- AC-3.2 A row whose change touches no suite says so in its landing's line and lands on the quick checks alone. Fails when: such a row lands with nothing saying that no suite ran.

### REQ-4 — A red whole run names its row

When a whole run is red, the tool says which landing broke it, and the run's own task can still be closed.

provenance: wave 59's charter, item 10; critic-adversarial.md#2 and #3

- AC-4.1 A red whole run names the landing that broke each red suite, at a checkpoint run and at a wave's first regression run too. Fails when: a suite one landing broke is red at either run and no landing is named.
- AC-4.2 Once fix rows have moved the head, the whole run's own row lands on the proof of the head its fixes reached, with no landing by hand. Fails when: that row is refused because the head has moved, or lands only by hand.

### REQ-5 — The released head is run whole

The release card says what proves the head it asks approval for.

provenance: 2.8.0 shipped with no whole run at its head; wave 59's charter, item 12, first misreading

- AC-5.1 The card's Tests block says in one line either that a whole run stands at the card's head, with its count, or what stands in its place: the last whole run's head and count, and whether every suite red there has run green since. Fails when: the card's head has no whole run and the block names nothing in its place.
- AC-5.2 When every suite red in the last whole run has run green in a later landing, the block does not read the whole suite as red. Fails when: it prints the whole suite red with those greens listed under it.

## Theme 2 — whose call

A decision reaches the person only when it is theirs, and the record says truly who made each act.

### REQ-6 — One page says whose call

One test, on one page, says which decisions are the person's.

provenance: issue 112; wave 59's charter, item 14; the person's words on D47

- AC-6.1 One page states the test, and every other page that speaks of whose call a decision is points to it and states none of its own. Fails when: a second page states a test.
- AC-6.2 That page states the person's rule: a correction that touches only a release's documents and makes its text accurate is the orchestrator's own call, past the fix cap too. Fails when: the page omits the rule, or holds it under the cap.

### REQ-7 — Document fixes skip the cap

A fix that touches only the release's documents does not spend the fix cap.

provenance: wave 59's charter, item 14

- AC-7.1 A fix row whose files are all in the release's document set is not counted against `fix-cap:`. Fails when: such a row is refused for the cap, or lowers the room left under it.
- AC-7.2 A fix row with one file outside the document set is counted. Fails when: it is not.

### REQ-8 — A design call is challenged

A design call the orchestrator makes mid-run is challenged twice by a mind with no stake in it: by a second opinion before it is built, and by the review after.

provenance: issue 102; the person's D1 of wave 59

- AC-8.1 A design call is recorded only after a second opinion has been asked the one question about it: a fresh model, shown the call's stated facts and none of the orchestrator's reasoning. Fails when: a call is recorded, or reaches its writer, with no answer asked for.
- AC-8.2 The call states its facts and not its own verdict: the cause, what is decided and where it belongs. Whether it removes the cause is the second opinion's answer and the review's. Fails when: a call's record takes the orchestrator's own word that it removes the cause.
- AC-8.3 A second opinion that objects names the cleaner design, and the call is then changed, or kept as a named fallback with the objection beside it. Fails when: an objected call is recorded with no fallback named, or nothing can be recorded after an objection.
- AC-8.4 Asked ten times each, the second opinion objects to the two calls of the 2.7.0 run that worked around their cause and passes the two designs that replaced them, at least nine times in ten. Fails when: it passes a workaround, or objects to a replacement, more than once in ten.
- AC-8.5 The structure review holds a third required check, the one question, beside its two. Its reader is handed every design call made after the plan's approval with the code it produced, is shown no second opinion's answer, answers each call by name, and may raise the check on anything else in the change that works around a cause. Fails when: a structure record with no answer to the check is registered, a call on the list has no answer, or the reader is shown a second opinion.
- AC-8.6 The one question is written in one place: whether this is the most architecturally elegant solution from first principles, a simple design that is easy to maintain counting for more than a clever one that is not. The second opinion, the structure review's check and the orchestrator's own test read it from there. Fails when: the question is changed in that place and one of the three still asks the old words.
- AC-8.7 The release card lists each design call once, with the second opinion's answer, whether the call was kept over an objection, and the structure review's answer. Fails when: a call kept over an objection is absent from the card.

### REQ-9 — An act names who made it

Every recorded act names who made it, and only words the person typed carry their name.

provenance: wave 59's charter, item 7; 23 sentences and 6 marks signed for the person in 2.8.0

- AC-9.1 An event a verb appends with no words of the person's names the session that ran it. Fails when: a finding's stated sentence, its move to fixed or a landing by hand, run by the orchestrator, is written with the person's name.
- AC-9.2 An event carries the person's name only with words a prompt of theirs holds. Fails when: an event names the person and its words stand in no prompt they typed.

### REQ-10 — An allowance is raised by verb

A ruling that raises an allowance after the plan's approval is recorded by a verb, never by an edit.

provenance: wave 59's charter, items 11 and 23; the person's D44

- AC-10.1 One verb records a raise of an allowance the approved plan states, an overrun among them as the fix cap and the code room already are, on the person's typed words, and every reader of that allowance reads the raised value. Fails when: a raised overrun takes effect only after an edit of the approved plan's kept copy or a declared bypass.
- AC-10.2 A raise whose line the log refuses leaves no row born of it, and the refusal is printed. Fails when: the row is born and nothing the person reads names the refused raise.

### REQ-11 — A ruling's shape has one check

A ruling's shape is checked once, by the writer every verb goes through.

provenance: wave 59's charter, item 23

- AC-11.1 Every verb that records a ruling records it through one writer, which refuses a ruling with no cause, no decision or no place. Fails when: one verb records a ruling the writer would refuse.

## Theme 3 — a card that reads true

The card the person rules on, and the text the release ships, say what happened.

### REQ-12 — The card reads the run truly

The first card 2.8.0 draws over a real run is read against 2.7.0's five misreadings, and each that remains is fixed.

provenance: issue 106; wave 59's charter, item 12

- AC-12.1 One record sets 2.8.0's card, drawn over wave 58's log, beside each of the five misreadings and says for each whether it is gone or remains. Fails when: a misreading has no line, or one marked gone is on the card.
- AC-12.2 A goal's line on the card gives its target and its result when the plan and the goal's record hold them. Fails when: a goal whose measure says "five or fewer" prints that it names no target count, or a goal whose record holds its misses prints that it holds no verdict.
- AC-12.3 A budget ask is closed when its row lands or is dropped. Fails when: the card lists as the person's a budget ask whose row has landed.
- AC-12.4 A step advance that is refused opens no ask. Fails when: a refused advance leaves asks on the card.

### REQ-13 — A reread replaces its reading

A review read again replaces its earlier reading everywhere the person reads it.

provenance: wave 59's charter, item 6; 54 findings for 25 defects in 2.8.0

- AC-13.1 A later pass of one question's review supersedes the earlier pass: each defect is one line on the release card, in Known limits and in the pull request's facts. Fails when: a finding two passes registered prints twice on one of the three.
- AC-13.2 A second pass registers as a pass of the same review, with no amend and no new record path made by hand. Fails when: registering it needs either.

### REQ-14 — A landed fix marks its finding

A fix's landing marks the finding it was born of as fixed.

provenance: wave 59's charter, item 18

- AC-14.1 When a row born of a finding lands, the finding reads fixed with no move made by hand, and Known limits no longer prints its sentence. Fails when: the finding reads deferred after its fix row has landed.

### REQ-15 — The document set is whole

Promoting a release's documents does not make its reviews owed again, and a carried evidence finding is written as carried.

provenance: wave 59's charter, item 13

- AC-15.1 The release's document set holds the promoted designs and requirements. Fails when: a commit that adds only a promoted design or requirements file after the reviews leaves a review question owed.
- AC-15.2 An evidence finding the severity table defers is written as a deferral with its sentence, and Known limits prints it. Fails when: an evidence review's deferred finding is absent from the run's deferrals.

### REQ-16 — The release check reads true

The release check gives one verdict whoever runs it, and reads a stated deferral as stated.

provenance: wave 59's charter, item 15; the continuation, claim 11

- AC-16.1 The check's verdict is the same under a C locale and the caller's own. Fails when: the same tree passes under one and is refused under the other.
- AC-16.2 A deferral whose stated sentence the run's log holds is read as stated, and a reading the check could not make is reported as unread. Fails when: a reading the check could not make is reported as a deferral with no stated sentence.
- AC-16.3 The check accepts a landing block the same release's own verb printed. Fails when: it refuses an entry whose block that verb rendered.

### REQ-17 — Twice-stated text agrees

Text the release states twice has one source, or a check that fails when the two differ.

provenance: wave 59's charter, item 17

- AC-17.1 A limit the entry's opening states and Known limits omits is refused by the release check. Fails when: such an entry passes.
- AC-17.2 A place that restates one of the release's size counts with another figure is refused by the release check. Fails when: one of the places is changed and the check passes.

### REQ-18 — The card's count is the log's

The card's count of acts by hand agrees with the log's.

provenance: the continuation, "What could not be verified"; 364 on the card against 369 in the log

- AC-18.1 The card's count of acts by hand, in total and by kind, equals the log's hand events over the same window. Fails when: two amends of one row with one reason are counted once.

## Theme 4 — read the log

A run's log is the only record of the run: every command answers from it, the constant checks answer from one small file, and no command is slower for it.

### REQ-33 — Numbers come before the build

The direct read is tried and timed first, and the person approves a target for each command before anything is built.

provenance: the charter, Order of work 1 and "Measure first"

- AC-33.1 One record gives the time of the scheduler's pass, the release card, the close and the check that runs on every tool call, each at this branch's start, at 2.6.0 and with the direct read tried, on the log of 5,925 lines and the log of 11,701 lines, and from those a target for each of the nineteen timed commands. Fails when: a timed command has no target, or a target cites no measurement.
- AC-33.2 The same record says how much of 2.7.0's measured gain over 2.6.0 the summary accounts for, and gives an estimate of the build drawn from the counted list of what has to change. Fails when: either is absent, or the estimate cites no count.
- AC-33.3 The person approves the targets in typed words the run records, before any row that builds the store, builds the log reader or switches a reader starts. Fails when: such a row starts with no approval of the targets in the run's log.

### REQ-34 — No command slower than 2.8.0

Each timed command meets its approved target on the longest runs we have, and a test holds it there.

provenance: the charter, goal 1 and "How done is judged"

- AC-34.1 Each of the nineteen timed commands meets its approved target on the log of 5,925 lines and on the log of 11,701 lines. Fails when: one command is over its target on either log.
- AC-34.2 One test judges each of the nineteen against its target and runs in under ten minutes. Fails when: a slowdown past the target is planted in one command and the suite passes, or a timed command has no target and the suite passes.

### REQ-35 — Constant checks read no log

The checks that run on every tool call answer from one small key/value file and read no log.

provenance: the charter, goal 2 and "A key/value store for the constant checks"; the person's "Isn't it a key value store?" and "Agree, option 1."

- AC-35.1 A check that runs on every tool call reads no run log and starts no program to read its facts. Fails when: a read of the log is planted in one such check and the suite passes.
- AC-35.2 A store that disagrees with the log is rebuilt from the log by the next command that reads the log. Fails when: a value planted in the store, or left behind by a log that has moved on, is still answered from after such a command has run. (Corrected at Step 2, 2026-12-10, by the orchestrator: a check that reads no log cannot itself see the disagreement, so the criterion names who does.)
- AC-35.3 Deleting the store loses nothing: the next command rebuilds it and answers as before. Fails when: a command fails, or answers differently, after the file is deleted.
- AC-35.4 The store holds only keys a check that runs on every tool call reads. Fails when: a key no such check reads is added and the suite passes.

### REQ-36 — Every command asks the log

Every piece of code that asks a stored summary today asks the log, through one reader.

provenance: the charter, "One way to ask the log" and "Every piece of code that asks the summary"; the count of 137 in timed-readers.md

- AC-36.1 The measurement script reports zero reads of any stored summary for each of the nineteen timed commands. Fails when: a read of a stored summary remains in one command and the script reports zero for it.
- AC-36.2 Code outside the one reader opens no run log. Fails when: a direct read of a run's log is planted outside the reader and the suite passes.
- AC-36.3 Over wave 59's log and the log of 11,701 lines, the situation report, the release card, the scheduler's pass and the close's check print what they printed at this branch's start, save the differences one record lists with the cause of each. Fails when: a difference the record does not list is printed.

### REQ-37 — Nothing stored but the log

Nothing about a run is stored except its log and the key/value file; both summaries, their code and their tests are gone.

provenance: the charter, goals 3 and 4 and "Both summaries deleted"; T63-inventory.md

- AC-37.1 After every timed command has run, the run's record holds no file of answers worked out from the log other than the key/value store, and no empty marker file. Fails when: a command writes such a file and the suite passes.
- AC-37.2 No function reads or writes the older stored answers or the compact state and lists. Fails when: a search of the code finds one.
- AC-37.3 A run begun under 2.8.0 is read from its log alone, whatever its leftover summary files say. Fails when: a wrong value planted in a leftover summary file changes an answer.
- AC-37.4 The released head has less code than this branch's start at 3fa77a91d, by the count the release notes give. Fails when: the count at the released head is not below the count at 3fa77a91d.

### REQ-22 — The speed tool measures true

The speed tool counts and times a command the way the command really runs.

provenance: the continuation's trigger item (critic-adversarial-2.md#10); research-slower-than-270.md

- AC-22.1 A hook's program starts are counted under the shell its first line names, the shell its time is taken under, and both lines print that shell. Fails when: the count is taken under another shell than the time.
- AC-22.2 A command's seconds are taken with counting off. Fails when: the timed run writes a count.

## Theme 5 — width that frees itself

A slot that is free is used, and nothing wakes the person for a row that is where it should be.

### REQ-23 — A stood-down slot is free

A stood-down writer's slot is free where the next start is judged.

provenance: issue 99; wave 59's charter, item 1

- AC-23.1 One count of the writers holding a slot is read by the scheduler, the dispatch wall and the turn-end wall, and a written stand-down order takes its writer out of it. Fails when: the scheduler offers a row and the dispatch wall refuses that start for a writer already ordered stood down.
- AC-23.2 A start refused for width names what is owed: the rows that hold the slots. Fails when: the refusal names a row whose writer is stood down.
- AC-23.3 A stand-down batch says a row has landed only after it has. Fails when: the batch prints landed for a row still on the line.

### REQ-24 — Every stand-down order is kept

The turn-end hook keeps every stand-down order, however many agents are held.

provenance: wave 59's charter, item 2; the 2.8.0 entry's Known limits

- AC-24.1 With two or more agents held, the turn-end hook holds the turn to every stand-down order still unanswered, and prints no awk error. Fails when: two agents are held and an unanswered order is dropped.

### REQ-25 — Built and held is a state

A row that is built and held for a named fact is owed nothing until that fact arrives.

provenance: wave 59's charter, item 9; four holds by hand in 2.8.0

- AC-25.1 A row whose record stands and whose tree is clean and ahead of the head, held for a named fact, wakes nothing. Fails when: the watch wakes for it while the fact is absent.
- AC-25.2 When the fact arrives, the row reads as owed its landing again. Fails when: it stays quiet after the fact.

### REQ-26 — An unrecorded stop is named

No agent can sit stopped with nothing naming it.

provenance: wave 59's charter, item 22; critic-adversarial.md#1

- AC-26.1 A brief that states no time the tool can read is refused at launch, and the refusal names the line it wants. Fails when: such a brief launches.
- AC-26.2 An agent that stops unrecorded is named once when its stated time has passed. Fails when: it is past its time and no pass names it.

### REQ-27 — A cycle reads as unknown

The situation report reads a dependency cycle among open rows as a forecast it could not make.

provenance: issue 113

- AC-27.1 With a cycle among open rows, the sheet says the chain is unknown and names the rows in the cycle; the card and the tick's close field print no close time, and a decision's wait line does not say the close holds. Fails when: one of the four reads the cycle as an empty chain.
- AC-27.2 While tasks are left, no surface prints that no task is open. Fails when: one does.
- AC-27.3 The card verb refuses a sheet whose close facts contradict its count of tasks left. Fails when: such a sheet draws a card.

## Theme 6 — guardrails and riders

The tool enforces two practices a warning did not, and small fixes ride along, each closing a carried finding by name.

### REQ-38 — A time limit blocks no landing

A slow test suite is shown to the person and the orchestrator, and never holds finished work.

provenance: the charter, Guardrails 1; the person's "Yes, to this" and "I agree with 1"

- AC-38.1 A landing runs each of its suites once, and that run is its timing: no landing is refused for a suite's time, or for want of more timed runs. Fails when: a landing whose changed suite was timed once, or ran over ten minutes, is refused for it.
- AC-38.2 A suite that ran over ten minutes at a landing is named with its time on the scheduler's output and on the release card, until it next runs under. Fails when: such a suite is on neither.

### REQ-39 — A worker cannot git stash

The tool refuses a worker's git stash command before it runs.

provenance: the charter, Guardrails 2; the person's "Yes"; 22 uses in wave 59, five with the warning in the prompt

- AC-39.1 A `git stash` command from a worker, in any form, is refused before it runs, with one line saying why and what to do in its place. Fails when: a worker's `git stash` runs.
- AC-39.2 A command that only names the words, in a commit message or a search, is not refused. Fails when: such a command is refused.

### REQ-28 — A verb takes the form tried

Each verb takes the form a reader would try, or its refusal names the form.

provenance: wave 59's charter, item 16

- AC-28.1 `amend <name> --files+` on a row not yet dispatched is refused with the form that works before dispatch named: the row's Files cell in the plan. Fails when: the refusal names no form, or offers only adoption.
- AC-28.2 `start <row>-r2` is refused with the working form named: the row's id, then the name. Fails when: the refusal says only that no such row is written.
- AC-28.3 `stop-orders stopped` on a reviewer that finished records it as finished. Fails when: it records the reviewer as abandoned.
- AC-28.4 `proof-add`'s usage says its path is read from the docs root. Fails when: only its refusal says so.
- AC-28.5 A row title over 30 characters is refused when the plan's edit writes it. Fails when: the write is taken and a later verb refuses the title.
- AC-28.6 A Tasks cell's title ends at its first sentence, whatever case the next begins in. Fails when: a second sentence in lower case is read into the title.
- AC-28.7 A line that disposes of an inherited deferral is taken whatever the shape of the deferral's id, or the card refuses it by name. Fails when: an adoption naming a deferral whose id ends in a heading's anchor is dropped and the deferral reads open.

### REQ-29 — The walk has its own place

A walk's scratch home and projects live outside any project's own bionic folder.

provenance: wave 59's charter, item 19

- AC-29.1 The walk's scratch home and projects are made outside every project's `.bionic/`, and the walk's record says where. Fails when: a scratch project's path lies under a `.bionic/`.

### REQ-30 — Amended records say so

Each decision record a later one amended carries its note.

provenance: wave 59's charter, item 20; documents only, the orchestrator's own call

- AC-30.1 Each of the twelve older decision records a later one amended carries its Amended-by note in its source, and in its promoted copy where it has one, the two the same. Fails when: one of the twelve lacks the note, or a promoted copy differs from its source.

### REQ-31 — A test moves no real branch

No test can move a branch of the real checkout unremarked.

provenance: wave 59's charter, item 23; the person's rule that no test writes a ref in the real repository

- AC-31.1 A suite during which a branch of the real checkout was moved by anything but the landing line fails at its finish check, naming the branch. Fails when: a test moves a branch forward and its suite passes.

### REQ-32 — The dispatch page is current

The dispatch page describes the landing line as it is.

provenance: wave 59's charter, item 23; critic-adversarial-2.md#6

- AC-32.1 The dispatch page describes no stack of landings, and says a row that comes back is sent to pending. Fails when: the page names the deleted stack, or omits the row sent back.

## Not Doing

- Log compaction: each run has its own log, and the longest reads in 36 ms.
- An index into the log: not built unless REQ-33's numbers show a need.
- A checkpoint at step approvals: the answer if runs grow tenfold; no measurement asks for it.
- A claim that cost is flat: the claim is fast enough on the longest run, with a test that says so.
- New features: nothing beyond the two guardrails.
- Rework of finished themes: wave 59's four themes and riders are verified and reviewed, not rebuilt.
- A check for a missing number: the tool can check a number is present, not that it is right.
- A forced check on growth: the person ruled that the orchestrator judges growth.
- Tasks the tool adds itself: showing the slow suite does the same job.
- A release blocked by a timing: the person sees it on the card and decides.
- The watch's false readings: carried to issue 116 and the release card.
- Wave 59's branch: left as it stands at 3fa77a91d.
- Issues 60 and 62: Code Mode and the task list at epic scale.
- A dispatched reader per call: the second opinion is the tool's own asking, with no agent on the roster.
- The builder as challenger: a writer still acts on a call and acknowledges it.
- Issue 64's other asks: ruled out by name in 2.8.0 and not in either charter.
- One suite at a settled head: wave 59's charter took the held state only.
- The fixture's failed build: kept on its trigger, the builder's next failure.
- Untouched structure debts: carried; one is burned only where a row touches it.
- The comments' share: a wave of its own.
- Linux and other hosts: the first Linux or WSL host reopens it.

## Inherited deferrals

adopted: record/wave-58-full-width-proven/auditor-evidence-2.md#6 as REQ-2
adopted: record/wave-58-full-width-proven/research-walk-observations.md#question-1-the-awk-error-in-the-stop-hook as REQ-24
adopted: record/wave-58-full-width-proven/critic-adversarial.md#1 as REQ-26
adopted: record/wave-58-full-width-proven/critic-adversarial.md#2 as REQ-4
adopted: record/wave-58-full-width-proven/critic-adversarial.md#3 as REQ-4
adopted: record/wave-58-full-width-proven/critic-adversarial.md#4 as REQ-23
adopted: record/wave-58-full-width-proven/critic-adversarial.md#5 as REQ-6
adopted: record/wave-58-full-width-proven/critic-adversarial.md#12 as REQ-37
adopted: record/wave-58-full-width-proven/critic-structure.md#1 as REQ-23
adopted: record/wave-58-full-width-proven/critic-structure.md#2 as REQ-6
adopted: record/wave-58-full-width-proven/critic-structure.md#3 as REQ-37
adopted: record/wave-58-full-width-proven/critic-adversarial-2.md#1 as REQ-26
adopted: record/wave-58-full-width-proven/critic-adversarial-2.md#2 as REQ-4
adopted: record/wave-58-full-width-proven/critic-adversarial-2.md#3 as REQ-4
adopted: record/wave-58-full-width-proven/critic-adversarial-2.md#4 as REQ-23
adopted: record/wave-58-full-width-proven/critic-adversarial-2.md#5 as REQ-6
adopted: record/wave-58-full-width-proven/critic-adversarial-2.md#8 as REQ-2
adopted: record/wave-58-full-width-proven/critic-adversarial-2.md#12 as REQ-37
adopted: record/wave-58-full-width-proven/critic-structure-2.md#1 as REQ-23
adopted: record/wave-58-full-width-proven/critic-structure-2.md#2 as REQ-6
adopted: record/wave-58-full-width-proven/critic-structure-2.md#3 as REQ-37
