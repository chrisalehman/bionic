---
governing-skill: agent-skills:idea-refine
sdlc-step: 1
epic: epic-23-bionic-tech-debt
wave: wave-55-cheap-proof-your-calls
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
integration-branch: main
seed: ideas/bionic-2.5.0-charter.md
source: ideas/bionic-2.5.0-charter.md · record/wave-54-fast-unstalled/continuation.md · record/wave-55-cheap-proof-your-calls/research-who-decides.md · record/wave-55-cheap-proof-your-calls/research-gates.md · record/wave-55-cheap-proof-your-calls/research-proof-cost.md · record/wave-55-cheap-proof-your-calls/research-deferrals.md
release: 2.5.0
created: 2026-11-29
---

# wave-55-cheap-proof-your-calls — bionic 2.5.0: proof gets cheap, and the calls are yours

## Goal

Ship bionic 2.5.0, in which proving a change costs minutes and not an hour, and every call that is a judgment is made by a person or on their recorded word, never by the scheduler, in six themes. The calls are yours: the scheduler starts no whole run, a plan schedules its proof, and what proves a head is a record the gates read. Gates fail closed: a wall that cannot judge refuses, and a run changed outside the tool is repaired and reported, not held. Proof is cheap: a whole run takes 15 minutes, and every test earns its place under a ceiling of its own. Plans hold their size: a red is traced to its landing, a plan forecasts its fixes, and no deferral is copied forward unread. Small defects are fixed where a row touches them, and command speed is measured with its targets left for the release after. The tool holds its size: each kind of text has one job, the comments are cut to a third of the code, and the release ends no larger than it began.

## Context

The person ruled the cut on 2026-11-29 ("D43: 1" of the 2.4.0 run): themes 1 to 4 in full, theme 5 as touched, theme 6 measured only. Nine rulings of this run then set the scope, each on 2026-11-29.

D1 ("D1: provisionally 1") and the person's reply to it: a whole run starts on the person's word, and an approved plan is that word. The reply set the shape of the rest. The whole runs a release owes are known at the plan's approval, placed to avoid waste and to raise the throughput of validated software. What nobody foresaw has a default: a fix is proved by its own red test and the suites that read what it touched. The orchestrator has the judgment to depart from the plan on new data, ruling alone where a rule can be named and raising the rest to the person.

D2 ("d2: 1"): the plan card approves a budget of unplanned whole runs, one by default. Inside it the orchestrator starts one on a named trigger and records why; beyond it, it asks.

D3 ("D3: 1"): every wall that can refuse sets its own deadline inside the platform's and refuses when it runs out, and the platform's limit is raised to what a slow machine needs. What the platform does at a timeout has been seen once in the field, for one wall (issue 64); the design measures it with a deliberately slow wall before it relies on it.

D4 ("D4: 1"), on the person's question of why a run can be changed outside the tool at all: there is no hold. The seal stopped the last three runs six times and the person accepted all six. The tool judges a plan edit by its shape whatever route wrote it, never reads a log line it did not write as a fact, restores a damaged log from its own copy, records a declared bypass with its reason, and shows the person the plan as approved against how it stands at the release card. The hold, its ask and its two verbs go. This replaces the charter's two rows on the seal's merges and its refusal words.

D5 ("D5: 1"): a whole run in 15 minutes on a quiet machine, and a median of 15 minutes from ready to landed. Both are round numbers to steer by: a miss lands with its numbers and is carried.

D6 ("D6: 1"): the tests have a ceiling of their own that only moves down, in place of the ratio of 1.25 to the code. The round target for this release is the tests at the size of the code.

D7 ("D7: 1"): the 40 carried deferrals are disposed as listed under Inherited deferrals, 16 fixed here and 24 closed for good.

D8 ("D8: 1"): a refusal in a session bound to no run keeps its extra lines. The decision owed since 1.6.0 closes.

D9 ("D9: 1"), on the person's bet that the comments "could be cut by 75% and still capture the required info": the size rule has three parts, and the comment cut is this release's first rows. Each kind of text has one job: a comment states a contract or a reason that is true now, and history lives in git and the decision records. Comments are at most a third of the code. A release ends no larger than it began unless the person names the room first. The tool is 1,901,653 characters of executable code, 2,570,045 of comments and 5,589,266 of tests; wave 54 measured 1,021,894 characters of comment paragraphs that narrate an earlier version. The cut is proved by a file's text with its comments stripped being the same before and after. The three largest files are cut first and the share that survives is reported before the rest are done. The plan sizes every row against the code's room, and a shortfall is put to the person at the plan card.

What the research changed. One code path starts a whole run unasked, and the skill pages never said so: the sentence lives in the printed exit of Step 7. An open order stops every suite, landings included, so it cannot hold the scheduler without stopping the build. An order and a ruling are recorded without a check that the person typed their words. No record can say that a head is proved by runs at several heads. No map exists from a changed file to the suites that read it: a landing runs what its brief names, and that missed ten times in 2.4.0. The last whole run kept no per-suite time. On the times that were kept, 16 of 145 suites make half the work, and only about a tenth of the time from ready to landed is the row's own suites. Fixing waves 50 and 51 does not bring archiving back, because the epic's plan is open on purpose and the archive skips its folder.

Added at Step 1, beyond the charter's rows, each shown on the card: REQ-3 (unplanned proof follows rules), REQ-5 (your word is checked), REQ-12 (a pending criterion is judged, the deferral of wave 45), REQ-14 (the tests' own ceiling, on D6), the split of the landing's time in REQ-16, REQ-26 (a handoff path reads one way, the deferral of wave 51), and the whole of theme 6 (REQ-29 to REQ-31, on D9). Added at Step 2: AC-11.9 and REQ-32.

Amended at Step 2 on 2026-11-29, on five rulings of the design interview and one measurement, and shown on the design card.

D11 ("D11: 1"): a throwaway measured what the platform does when a hook passes its registered limit. It signals the hook, waits about a second and a half, and runs the tool call unjudged; a refusal made after the signal is ignored, a slow turn-end check does not hold the turn, and the model is shown nothing. REQ-9 keeps its full size, and its tests drive a wall past its own deadline.

D12 ("D12: 1"): ending a run early keeps a verb of its own, on words the person typed. It had been the second job of `abandon`, which goes with the hold. AC-11.9 is added.

D13 ("D13: 1"): the comments in the tests are cut under the same rule and the same proof as the code's. Judging suites alone removes between 65,000 and 205,000 of the 1,117,568 characters the tests' target needs, and the tests hold 1,547,473 characters of comments. AC-13.1 names the number D6 meant, 4,471,698, because "the size of the code" moves once the code's comments are cut.

D14 ("D14: 1"), on the person's question of whether the first design offered was the cleanest: the tool keeps no map from files to suites. Wave 40 measured that the reach of any change is the whole suite, and the person had such an index deleted then (D18). A landing runs the test written for its change and the suites its brief names. The plan places a whole run after each family of rows, and a red is bisected over the landings since the last green run. REQ-19 is rewritten to that, REQ-3 loses its two named triggers and AC-3.5, and AC-2.1 shows the rows each planned run covers.

D15 ("D15: 1 for now"): the release card shows the last whole run and each landing since, and the approval of the release is the person's word for the merge. A whole run at the head itself becomes the rule once a whole run is cheap.

D16 ("D16: 1, except you leave out the strong language prohibition from CLAUDE.md"), on the person's question of how to get this right once: the tool stores no standing instructions. The person's own instruction file was found in the transcripts of three of three agents dispatched in this session. The tool records an instruction given mid-run, hands it to every agent dispatched after it, and makes the close refuse while one has no home: a mechanism, a requirement on the tool, or the person's own file on their approval. REQ-6 is rewritten to that.

The orchestrator's call on the comment trial: the trial on the three largest files kept 38.6% of the comment text where a third needs 24.7%. The third stays the target of AC-29.1 and a miss lands with its numbers; no contract is dropped to reach it. AC-30.1 holds the comments at a ceiling this release states, at most what the cut reached.

REQ-32 is added on a side finding of the throwaway: in a session that never invoked the tool, its turn-end hook takes 1.36 seconds by hand.

This run is driven by the installed 2.4.0. Its own landings are the first measurement of 2.4.0's line, read from the landing report at the close beside wave 54's median of 26.7 minutes; that reading is a close-out item. The criteria here show 2.5.0's mechanism on a driven scratch run. Until 2.5.0 is installed, the scheduler that drives this run still starts whole runs by itself; what holds it for this run is settled with the person before the plan card.

Each of the ten structure debts is burned by the row that touches its site. Rows of theme 2 touch five, rows of theme 3 two; the rest stand unless touched.

## Theme 1 — the calls are yours

Every call that is a judgment is made by the person, or by the orchestrator on a rule and a budget the person approved, and is recorded where the tool reads it.

### REQ-1 — The tick starts no whole run

The tick and the watcher start no whole regression run and no whole-run point. At a head where one is due they say so and leave the start to the orchestrator.

provenance: issue 75; D1

- AC-1.1 A tick at a head that owes a whole run starts none. Fails when: a tick or a watcher pass at such a head starts a whole run or a point's run.
- AC-1.2 At a head where a planned run is due the tick names it and wakes the orchestrator, once for that head. Fails when: the pass says nothing of the due run, or says it again on a pass over unchanged facts.
- AC-1.3 A whole run hands a project's regression command none of the starting hook's environment. Fails when: the command sees the starter's project root or plugin root.
- AC-1.4 The printed exit of Step 7 names who starts the run it waits for. Fails when: it says the tick starts it.

### REQ-2 — The plan schedules its proof

A plan names every whole run the release owes: where each sits, why it sits there and what it costs. It names a budget of unplanned whole runs, one by default. Approving the plan authorises both.

provenance: D1; the person's reply to D1

- AC-2.1 The plan card shows each planned whole run with its place, its reason and the rows it covers, their count, and the budget. Fails when: a plan with a planned run draws a card without it, or the card omits the budget.
- AC-2.2 A plan whose header reads `regression: yes` and which names no whole run draws no plan card. Fails when: its card draws.
- AC-2.3 A review row is not ready while a planned whole run placed before it is owed. Fails when: the tick offers the review at a head the planned run has not read.
- AC-2.4 The orchestrator starts a planned run with one verb at its point, and the record names the point it answers. Fails when: a planned run is started and the record names no point.
- AC-2.5 A whole-run point of the plan is started the same way and by nobody else. Fails when: a point's run starts without the orchestrator's verb.

### REQ-3 — Unplanned proof follows rules

A change the plan did not foresee is proved by its own red test and the suites its brief names. An unplanned whole run is the orchestrator's call inside the budget, on a reason it states and records. Past the budget, or where the proof would fall below what the plan was approved with, the person rules.

provenance: D2; D14; the person's reply to D1

- AC-3.1 An unplanned whole run inside the budget starts on the orchestrator's stated reason, and the record holds the reason and the budget's count. Fails when: it starts with no reason given, or the count does not move.
- AC-3.2 Past the budget the start is refused and names the decision to put. Fails when: a second unplanned run starts on a budget of one without the person's recorded word.
- AC-3.3 A planned whole run is dropped only on the person's recorded word. Fails when: the step advance or the release card passes with a planned run neither run nor waived by the person.
- AC-3.4 The orchestrator moves a planned run, or merges two into one, with one verb that records why. Fails when: a planned run answers a point other than its own and the record holds no reason.

### REQ-4 — A head's proof is recorded

What proves a head is one record the gates read: the whole runs and their heads, each later landing with its suites, and each departure from the plan. A settlement by the person is written to the same record.

provenance: wave 54's settlement, which lived in a handoff

- AC-4.1 The reader answers what proves a head: the last whole run and its head, and every landing since with the suites it ran. Fails when: the answer omits a landing made after that run.
- AC-4.2 The advance to Step 7 admits a head proved by a whole run and later landings each green on its own suites. Fails when: it refuses such a head and asks for a second whole run.
- AC-4.3 A settlement the person typed, recorded with the runs it rests on, is admitted by the same gate. Fails when: the gate refuses after a recorded settlement, or admits one whose words the person did not type.
- AC-4.4 The release card's ask for the merge is one its approval accepts, on a plan with an integrate row and on one without. Fails when: the reply the card asks for is refused.
- AC-4.5 The release card shows the head's proof from that record: what was planned, what ran, each landing since with what it ran, and each departure with its reason. Fails when: a run in the record is absent from the card.

### REQ-5 — Your word is checked

An act recorded as the person's holds words the person typed.

provenance: research-who-decides, section 3

- AC-5.1 An order is given or lifted only on words found in what the person typed. Fails when: an order an agent composed is recorded.
- AC-5.2 A ruling whose words are not found in what the person typed is refused, naming what was searched. Fails when: it is recorded, under the person's name or the orchestrator's.

### REQ-6 — Instructions are routed

The tool stores no standing instructions. It records one when the person gives it, hands it to every agent dispatched in that run from then on, and at the close makes sure it has a home that already exists.

provenance: D16; wave 54's continuation, six instructions with no home

- AC-6.1 One verb records a standing instruction in the person's typed words, as an event of the run. Fails when: words the person did not type are recorded as an instruction.
- AC-6.2 Every agent dispatched in the run after it is given receives it at its start, and a resumed session prints it. Fails when: an agent dispatched after it lacks it.
- AC-6.3 The close refuses to deliver while a standing instruction has no disposal recorded: a mechanism, a requirement on the tool, or the person's own file on their approval. Fails when: a run with an instruction not disposed is delivered.
- AC-6.4 The person lifts an instruction with the same verb. Fails when: a lifted instruction is still handed to an agent.

### REQ-7 — A note starts no work

Once the proof of a head is settled, nothing is added to it without the person's word. A reviewer's note that something was not run again is put to the person with what did run.

provenance: wave 54, 28 suites started on a note

- AC-7.1 With a head's proof settled, a suite run that no landing, planned run or trigger owes is refused, naming the settlement and the decision to put. Fails when: such a run starts.
- AC-7.2 A reviewer's note of something not run again reaches the release card with the runs that did read that code beside it. Fails when: the note is shown with no run beside it, or is not shown.

### REQ-8 — A decision shows what ran

A decision put to the person states what the record shows was run, read at the time it is put.

provenance: wave 54's D40, which said suites had never run that had run green

- AC-8.1 Putting a decision prints what the record holds for the working head: the last whole run, the landings since, and any suite red. Fails when: a suite run recorded at that head is absent from what is printed.
- AC-8.2 The wait line counts the writers waiting on the decision. Fails when: it says no task waits while a writer's row waits on it.

## Theme 2 — gates fail closed

A gate that cannot judge says so and refuses; it never lets the act through unjudged, and it never stops the run for something the tool can settle itself.

### REQ-9 — A cut-off wall refuses

A wall that can refuse and has not judged by its deadline refuses, in words that say it ran out of time. Its registered limit covers what it costs on a slow machine.

provenance: D3; issue 64

- AC-9.1 The commit wall, the write wall and the turn-end check, each slowed past its own deadline, refuse before the platform's limit and say to run again. Fails when: any of them lets the call through.
- AC-9.2 Each wall's registered limit covers its counted program starts at 60 ms a start with the quiet margin. Fails when: a wall's count times 60 ms plus the margin is over its limit, as the commit wall's 169 are today.
- AC-9.3 A turn end refused for time alone is not refused for it without end. Fails when: three turn ends in a row are refused for time and nothing else.
- AC-9.4 The limit, the margin and the budget are read from one place by the doctor and by the check. Fails when: changing the one value leaves either on the old one.

### REQ-10 — Nothing to read is refused

In an engaged session a wall given nothing it can read refuses and says what was missing.

provenance: the epic plan's carry-over from wave 08

- AC-10.1 In an engaged session a wall that can refuse, given empty or unparseable input, refuses and says it had nothing to read. Fails when: it exits 0 and prints nothing.
- AC-10.2 In an engaged session with `jq` missing, the walls refuse and name the missing program, the protection of the main branch among them. Fails when: a push to main passes with `jq` absent.
- AC-10.3 A session that is not engaged is not refused for any of these. Fails when: a wall refuses a session that never invoked the skill.

### REQ-11 — No hold on a changed run

A run changed outside the tool is not held for the person. The tool judges, ignores or repairs each kind of change and reports it; the person sees it at the release card.

provenance: D4; D12

- AC-11.1 A plan edited from the shell and in shape stops nothing and raises no ask. Fails when: such an edit refuses a commit, a landing or a step advance, or opens an ask.
- AC-11.2 A plan out of shape refuses the tool's acts, naming the part, until it is put right. Fails when: an out-of-shape plan is acted on, or the person is asked to rule.
- AC-11.3 A log line the tool did not write is never read as a fact, and is listed. Fails when: an approval line written by hand passes a gate, or the line is not reported.
- AC-11.4 A log whose vouched part is altered or cut short is restored from the tool's copy, with one line that says so. Fails when: a gate reads the altered log, or the run stops for the person.
- AC-11.5 The release card shows the plan as approved against how it stands, and every hand act of the run. Fails when: a row added, changed or dropped after the approval is absent from the card.
- AC-11.6 A bypass of the tool is declared with one verb that records what was done and why. Fails when: a declared bypass leaves no line, or is absent from the release card.
- AC-11.7 The hold is gone: no ask is opened for a changed run, `accept` and `abandon` are no verbs, and a commit or a merge by hand is not refused in the seal's words. Fails when: any of the three still happens.
- AC-11.8 A landing waits on no ruling about a changed run. Fails when: a landing runs the release check again and again while such a ruling is open.
- AC-11.9 An open run is ended early by one verb, on words the person typed. Fails when: no verb ends it, or it ends on words the person did not type.

### REQ-12 — A pending criterion is judged

A criterion still pending when the close delivers is settled by the close or refuses the delivery.

provenance: the deferral of wave 45's third adversarial read

- AC-12.1 A criterion owed at Step 9 and still pending is written by the close or refuses the delivery by name. Fails when: a run is delivered with a criterion pending and nothing said.

## Theme 3 — proof is cheap

A whole run costs minutes, and every test is there because of a defect it can catch.

### REQ-13 — Each suite earns its place

Every suite is judged by the defects it can catch against what it costs, and is kept, merged or deleted. The axes are the ones the person ratified: a test of behaviour is good, a pin of output text is bad, a test that re-proves the world instead of its own change is bad.

provenance: the testing methodology review, open since 2026-08-22; ADR-068; D13

- AC-13.1 The tests at the release head are at most 4,471,698 characters, the size of the code at 2.4.0. Fails when: they are larger. Today they are 5,589,266.
- AC-13.2 A defect that a deleted or merged suite caught is still caught: each one, planted, turns a kept suite red. Fails when: a planted defect of a deleted suite leaves every kept suite green.
- AC-13.3 No fixture world is built from nothing by two suites. Fails when: two kept suites each build the same world where one build could serve both.

### REQ-14 — The tests have a ceiling

The size of the tests is held by a ceiling of their own, which a release may lower and never raises.

provenance: D6

- AC-14.1 A head whose tests are over the ceiling is refused by the release check, naming both numbers. Fails when: tests one character over the ceiling pass.
- AC-14.2 The ratio to the code is no check. Fails when: a head under the tests' ceiling is refused for being over 1.25 times the code.
- AC-14.3 The ceiling at this release is the tests' size at its head. Fails when: the release check at the release head reads the size of 2.4.0 as the ceiling.

### REQ-15 — A whole run takes 15 minutes

A whole run meets the time the person set, measured on a quiet machine against a baseline taken first.

provenance: D5

- AC-15.1 A whole run on a quiet machine takes at most 15 minutes. Fails when: it takes over 900 seconds. The baseline is the plan's first whole run, timed on the same machine; the last one took 50 minutes under load.
- AC-15.2 A whole run keeps each suite's seconds in its record. Fails when: a finished whole run's record holds no time for a suite.
- AC-15.3 No suite is over the landing's bar of 600 seconds, read as the bar reads it. Fails when: one is. Two are today.

### REQ-16 — Ready to landed in 15 minutes

The time from ready to landed meets its target, and the report says where the time went.

provenance: D5; the standing target

- AC-16.1 The landing report splits the time from ready to landed into waiting for the line, building, the suites, rework after a return, green to publish, and time with no carrier. Fails when: the report cannot tell building from waiting, as today.
- AC-16.2 A lone row green on its suites, with nothing ahead of it in the line, is published within a minute of its last suite. Fails when: it is published later.
- AC-16.3 The median from ready to landed on a driven scratch run of ten rows is at most 15 minutes. Fails when: the median is over 15 minutes.

### REQ-17 — A whole run shares the machine

A whole run and a writer's landing run together under the share, or the tool says which waits and why.

provenance: 2.4.0's Known limits; 24 stop-runs by hand in waves 52 to 54

- AC-17.1 A landing queued while a whole run holds the machine lands without a stop by hand, or the tick names it as waiting and names what it waits on. Fails when: neither happens, and a person has to stop one of the two.

### REQ-18 — Width is counted once

A landing's width is counted from one source.

provenance: the idea of 2026-11-26 on the double count

- AC-18.1 A runner that has ended at the gate and has not yet written its result is counted once in the landing's width. Fails when: the sum counts it twice.

## Theme 4 — plans hold their size

A plan says how large it expects to become, a red is traced to the landing that caused it, and nothing is carried forward unread.

### REQ-19 — A red is traced to its landing

A red that a whole run finds is traced to the landing that caused it, and the fix is charged to that row.

provenance: D14; 2.4.0's ten fix rows for reds that landings left behind

- AC-19.1 A whole run's red is bisected over the landings since the last green whole run, running the red suite alone, and names its row. Fails when: the red names no row, or names a row whose own commit does not turn the suite red.
- AC-19.2 The fix row born of it records that landing as its cause. Fails when: the fix row's cause does not name the landing.
- AC-19.3 A red that also fails at the last green run's head is reported as standing and names no row. Fails when: such a red is charged to a row.

### REQ-20 — A plan forecasts its fixes

A plan states the fix rows it expects, and growth past that is reported with its cause. It is a forecast and a report, never a limit.

provenance: growth of 40% to 79% in waves 51, 53 and 54; wave 54's D1

- AC-20.1 The plan card shows the fix rows the plan expects. Fails when: the card draws without the forecast.
- AC-20.2 Each landing report shows the rows planned, the rows added so far against the forecast, and each added row's cause. Fails when: an added row has no cause in the report.
- AC-20.3 No row is refused for the forecast. Fails when: a row past the forecast is refused for its number.

### REQ-21 — No deferral is copied unread

Every carried deferral is fixed or closed for good. The close writes forward only what this run deferred or the person ruled to carry.

provenance: the charter's theme 4; D7

- AC-21.1 A deferral carried a second time draws no requirements card without the person's recorded word. Fails when: a line carried twice draws the card.
- AC-21.2 The close writes no deferral this run closed or fixed into its continuation. Fails when: a line the requirements closed is in the continuation's Deferrals.
- AC-21.3 The continuation's Reviews line reads what is covered. Fails when: a question a fix row covered reads as failed.

### REQ-22 — A judged fix row can be born

A fix row the orchestrator judges worth making can be added, and a row added late is waited on.

provenance: issue 73

- AC-22.1 A row born of an S3 or S4 finding on the orchestrator's own call is added, inside the cap. Fails when: it is refused.
- AC-22.2 Every refusal of the add names a verb that exists and what to do next. Fails when: a refusal names `disposition`, or names no remedy.
- AC-22.3 A build row added after the review rows is a wait of theirs. Fails when: the tick offers a review while that row is out.

### REQ-23 — Stops are counted as you go

Human stops on the autonomous half are counted against their target while the run goes, not only at its close.

provenance: 12 and 7 stops against a target of 1

- AC-23.1 The situation report and each landing report show the human stops since the plan's approval against the target. Fails when: a stop made after the approval is absent from the next report's count.
- AC-23.2 A decision put to the person and an ask they answered are each counted as a stop. Fails when: the count reads 0 after either.
- AC-23.3 A fix row that lands late moves nothing out of the count. Fails when: an act counted before that landing is gone from the count after it.

## Theme 5 — small defects, and speed measured

The small defects the person named are fixed where a row of this run touches their code, and the commands' times are measured so the next release states an exact before and after.

### REQ-24 — Closed runs read closed

A run that is closed reads as closed wherever its plan is read, and the close names the commit that shipped.

provenance: the charter's theme 5; the deferral of wave 50

- AC-24.1 A plan at version 15 with no run log does not read as an open run. Fails when: the reader answers `state=open` for it, as it does for waves 50 and 51.
- AC-24.2 An archived plan, read where the archive moved it, does not read as an open run. Fails when: it reads open at step 0.
- AC-24.3 The close prints the shipped row's commit from the merge it read at the remote. Fails when: the local main is behind and the commit printed is the older one.

### REQ-25 — Lines are true with sends off

What the tool says about reaching the person is true when sends are switched off or no channel is declared.

provenance: 2.4.0's Known limits

- AC-25.1 With sends switched off, the configuration card says sends are silenced. Fails when: it says no channel is declared.
- AC-25.2 The watcher's turn-end line promises to send again only when a channel is declared and sends are on. Fails when: it promises it otherwise.

### REQ-26 — A handoff path reads one way

A relative handoff path is read the same way by the engage hook and by resume.

provenance: the deferral of wave 51

- AC-26.1 A handoff path spelled from the docs root gets its resume command from the engage hook. Fails when: that spelling gets none.

### REQ-27 — The record is put right

Two things the published record says are corrected.

provenance: the seed's items 6 and 7

- AC-27.1 The two quotes in tracked files are trimmed to their substance. Fails when: either still carries the words the person asked the record not to repeat.
- AC-27.2 The changelog states 2.4.0's speed-up with its caveat: the same size of run, not the same record. Fails when: the 2.5.0 entry carries no such note.

### REQ-28 — 2.4.0's commands are timed

The eight commands are timed at 2.4.0 on the generated run, and the one that got slower is explained. No target is chased here.

provenance: the charter's theme 6

- AC-28.1 The timing tool leaves a void `ready` run out of its median. Fails when: a void run's time moves the median.
- AC-28.2 The 2.5.0 entry states each command's median at `v2.4.0` and at its own head, on the generated run. Fails when: a command is missing either number.
- AC-28.3 The cause of the close's check slowing from 8.42 to 10.29 seconds is named with a measurement. Fails when: the record names a cause no measurement shows.

### REQ-32 — Unengaged hooks exit at once

A session that never invoked the tool pays almost nothing for having it installed.

provenance: the throwaway of D11, a side finding

- AC-32.1 In a session that never invoked the skill, each registered hook exits after at most 10 program starts. Fails when: one starts more. Today the turn-end hook takes 1.36 seconds by hand, and its count is the row's first act.

## Theme 6 — the tool holds its size

Each kind of text has one job and a share of the whole, and a release ends no larger than it began.

### REQ-29 — A comment has one job

A comment states a contract or a reason that is true now. What changed, when and why lives in git and the decision records. The comments of the code and of the tests are cut to that rule, first, before any other row branches.

provenance: D9; D13

- AC-29.1 The code's comments are at most a third of its executable code, counted over the whole tool. Fails when: the comment characters at the release head are over a third of the executable characters. Today they are 1.35 times it.
- AC-29.2 The cut changes no behaviour: each cut file's text with its comments stripped is the same before and after. Fails when: a cut file's stripped text differs by one character.
- AC-29.3 No code comment at the release head tells what an earlier version did or cites a wave, a row, a review or a criterion. Fails when: one does.
- AC-29.4 Every comment line a program reads is still read after the cut. Fails when: a suite or a verb that reads such a line fails on a cut file.

### REQ-30 — A file's comments do not grow

Once cut, the comments are held: by a ceiling on the whole, and file by file at each landing.

provenance: D9

- AC-30.1 The release check holds the code's comments at the ceiling this release states, which is at most what the cut reached. Fails when: a head whose comments are over the stated ceiling passes.
- AC-30.2 A landing is refused when a file its row touched ends over a third of comments and with a larger share than it began with. Fails when: such a landing is admitted.
- AC-30.3 A file that ends at or under a third is refused for nothing. Fails when: a row is refused for a comment it added to such a file.

### REQ-31 — A release ends no larger

The executable code ends this release no larger than it began, and the plan shows that it fits before any row lands.

provenance: D9

- AC-31.1 The executable code at the release head is at most 1,901,653 characters, its size at 2.4.0. Fails when: it is larger and the person has named no room.
- AC-31.2 The plan card shows what the plan's rows expect to add and to remove, against the room. Fails when: the card draws without that sum.

## Not Doing

- The remaining speed targets: carried to the release after this one, on the person's D43.
- The watcher's two issues: 58 and 59; the first stall with a quiet or dead watcher reopens each.
- Issues 60 and 62: Code Mode and the task list at epic scale.
- Linux and other hosts: the first Linux or WSL host reopens it.
- Skills against best practice: a wave of its own.
- The draft pull request early: not chartered.
- The ten structure debts: each is burned only by a row that touches its site.
- A Defender guard: one machine's; the doctor says when program starts are slow.
- A row cap: wave 54's D1; REQ-20 forecasts and reports, and limits nothing.
- A true lock on the record: a separate process the agent's shell cannot reach is another architecture; written up as an idea.
- A hold on hand moves: D4; the hold itself goes.
- The sitrep word check: its nine limits are closed on D7; a redesign needs a count of wrong refusals first.
- The nested .bionic project: closed on D7 as the design's accepted cost.
- The field cleaner: no row here holds its file; taken if one does.
- Wave 53's other walk findings: taken only where a row here touches the same code.
- A map from files to suites: D14; wave 40's D18 stands, and the reach of any change is the whole suite.
- A store for instructions: D16; each one is routed to a home that already exists.
- A lane beside the whole run: the tick names the wait; a second lane changes the run's width.
- Ending runs on a stand-down: outside REQ-17's criterion; it would end an admitted run.
- Archiving under an open epic: the person's ruling at the epic's approval; the archive still skips its folder.
- A time gate on rows: the targets steer, and a miss lands with its numbers.
- A second release: one wave, set at Step 0.

## Inherited deferrals

adopted: record/wave-54-fast-unstalled/critic-adversarial.md#2 as REQ-11
adopted: record/wave-54-fast-unstalled/critic-adversarial.md#3 as REQ-25
adopted: record/wave-54-fast-unstalled/critic-adversarial.md#4 as REQ-25
adopted: record/wave-54-fast-unstalled/critic-adversarial-r2.md#1 as REQ-11
adopted: record/wave-54-fast-unstalled/critic-adversarial-r2.md#2 as REQ-11
closed: record/wave-53-one-home/critic-adversarial.md#3 the design's accepted cost, on D7; the refusal says where to write
adopted: record/wave-52-driven-with-less/critic-adversarial.md#4 as REQ-1
closed: record/wave-51-gaps-closed/critic-adversarial.md#2 its only consequence was a seal stop, which D4 removes
closed: record/wave-51-gaps-closed/critic-adversarial-2.md#3 a deliberate bound; a switch prints the refusal whole
adopted: record/wave-51-gaps-closed/critic-adversarial-2.md#4 as REQ-26
closed: record/wave-51-gaps-closed/critic-adversarial-2.md#5 its only consequence was a seal stop, which D4 removes
closed: record/wave-51-gaps-closed/critic-adversarial-2.md#6 a duplicate of record/wave-51-gaps-closed/critic-adversarial.md#2
adopted: record/wave-51-gaps-closed/critic-adversarial-3.md#1 as REQ-1
closed: record/wave-50-one-log/critic-adversarial-p1.md#9 a stated limit with its remedy written: name the file or the row in deps
adopted: record/wave-50-one-log/critic-adversarial-p2.md#2 as REQ-24
adopted: record/wave-50-one-log/critic-adversarial-p3.md#2 as REQ-22
closed: record/wave-50-one-log/critic-adversarial.md#1 it happens only when the log cannot be read, and the remedy is written
closed: record/wave-47-one-pass/critic-adversarial-2.md#1 no row landed by hand in 2.4.0; rows land through the line
closed: record/wave-47-one-pass/critic-adversarial-2.md#2 a stated limit; the whole run reads the changelog's suite
adopted: record/wave-46-asks-nothing/critic-adversarial.md#1 as REQ-2
adopted: record/wave-46-asks-nothing/critic-adversarial.md#2 as REQ-4
adopted: record/wave-46-asks-nothing/critic-adversarial.md#3 as REQ-4
closed: record/wave-46-asks-nothing/critic-structure.md#1 gone: one of the two readers is no longer in the product
adopted: record/wave-45-whole-run/critic-adversarial.md#2 as REQ-23
closed: record/wave-45-whole-run/critic-adversarial.md#4 refused by name and never drawn wrong; only old plans meet it
adopted: record/wave-45-whole-run/critic-adversarial-2.md#1 as REQ-21
adopted: record/wave-45-whole-run/critic-adversarial-3.md#3 as REQ-12
closed: record/wave-44-every-hand/critic-adversarial.md#2 a limit of the card's fixed word check, closed as one group on D7
closed: record/wave-44-every-hand/critic-adversarial.md#3 a limit of the card's fixed word check, closed as one group on D7
closed: record/wave-44-every-hand/critic-adversarial.md#4 a limit of the card's fixed word check, closed as one group on D7
closed: record/wave-44-every-hand/critic-adversarial.md#5 a limit of the card's fixed word check, closed as one group on D7
closed: record/wave-44-every-hand/critic-adversarial.md#6 gone: explain reads the detail on both sides of the decision group
closed: record/wave-44-every-hand/critic-adversarial.md#7 the title reader's stated rule; the person sees the drawn title, and it was met once
closed: record/wave-44-every-hand/critic-adversarial.md#9 gone: a carry to a row that will not land again closes at once
closed: record/wave-44-every-hand/critic-evidence.md#3 a duplicate of record/wave-44-every-hand/critic-adversarial.md#6, and gone
closed: record/wave-44-every-hand/critic-adversarial-2.md#2 a limit of the card's fixed word check, closed as one group on D7
closed: record/wave-44-every-hand/critic-adversarial-2.md#3 a limit of the card's fixed word check, closed as one group on D7
closed: record/wave-44-every-hand/critic-adversarial-2.md#4 a limit of the card's fixed word check, closed as one group on D7
closed: record/wave-44-every-hand/critic-adversarial-2.md#5 a limit of the card's fixed word check, closed as one group on D7
closed: record/wave-44-every-hand/critic-adversarial-3.md#1 a limit of the card's fixed word check, closed as one group on D7
