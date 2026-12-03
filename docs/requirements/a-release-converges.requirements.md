---
governing-skill: agent-skills:idea-refine
sdlc-step: 1
epic: epic-23-bionic-tech-debt
wave: wave-56-a-release-converges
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
working-branch: wave/56-a-release-converges
integration-branch: main
seed: ideas/bionic-2.6.0-charter.md
source: ideas/bionic-2.6.0-charter.md · record/wave-55-cheap-proof-your-calls/continuation.md · record/wave-56-a-release-converges/research-field-defects.md · record/wave-56-a-release-converges/research-proof-once.md · record/wave-56-a-release-converges/research-gate-debt.md
release: 2.6.0
created: 2026-12-01
---

# wave-56-a-release-converges — bionic 2.6.0: a release converges

## Goal

Ship bionic 2.6.0, in which a release converges, in three themes. The run keeps moving: one durable loop works out what is owed, wakes the session until a turn takes it, and asks when the machine's room goes unused, and the run reaches the person only when something waits on them. Each thing is proved once: a result that already stands is not earned again, and a check that can refuse cheaply refuses first. No debt that can hurt: the size loan of 2.5.0 is repaid first, and every gate left with no test has one.

## Context

The person ruled the theme and the cut on 2026-12-01, in the epic's run log, and the numbers in this run's.

D1 of the epic ("D1: 1, but I would include unnecessary regression runs or any inefficiency for that matter that prevents a release from converging. Also, any hold over high priority debt that should be fixed urgently."): the theme is a run that keeps moving without the person, widened to wasted proof and to urgent debt.

D2 of the epic ("D2: 1"): all three themes, with the speed targets, the structure debts, further cuts to the tests, standing approvals, Linux and Code Mode out.

D3 ("D3: 1"): the release answers to four numbers, each a round number to steer by. A miss lands with its number stated and is carried. One stop on the unattended half (the last run had 14). A median under 15 minutes from ready to landed. Whole runs: the ones the plan names and at most one unplanned. No row ready with room on the machine and nothing started.

Three rulings at Step 2 amended these requirements, each on 2026-12-01.

D5 ("D5: 1"), after the person rejected a mended watcher and asked for "the most architecturally elegant solution based on first principles" on which an overnight run can be relied: this release builds one durable loop that owns the run's invariants, liveness and width first. It reads state and not events, it does not die with the turn it checks, a wake is owed until a turn follows it, and a quiet run costs no model turn. REQ-1 and REQ-2 are rewritten to that and REQ-18 is added.

D6 ("D6: 1"): the landing stays independent of the writer. A writer's own green run is never the landing's proof, and wave 28's rule stands. REQ-8 is narrowed to the identical tree.

D7 ("D7: 1"): work never waits for a check. A build row waits on a whole run only when its plan says why.

One ruling at Step 3 amended them again, on 2026-12-01.

D41 ("D41: 1"), after the person asked for the design from first principles: each size budget counts only its own kind of text, and moves up only by growth the plan states and the person approves on the plan card. Three kinds are counted: the product, its proof, and the workshop text that only this repository runs. It amends wave 55's D6, under which the tests' ceiling only moved down. REQ-19 is added.

What the Step-2 research found. A turn that dies on a failed request fires no turn end, so the released watcher is not started again after it; the same turn fires another hook that can start one, and a watcher started there woke an idle session once requests succeeded (measured, record/wave-56-a-release-converges/proto-wake.md). A wake whose turn fails is lost by the platform and nothing sends it again. The platform holds a ninth quick wake in a row; a wake from a watcher that ran two seconds or more is not counted. In wave 55's build, 699 of 2,088 minutes had fewer than five writers running while rows waited and none was ready, and the 26 waits on a whole run account for most of it: without them the approved plan's length falls from 2,535 minutes to 915 (record/wave-56-a-release-converges/design-width.md).

What the research changed.

Of fourteen reported defects, thirteen still have their cause at 2.5.0 and one (issue 73) is fixed. Four were reproduced; the rest are read from the code. They have four causes, and theme 1 is written against the causes: the watcher wakes only on a change; a refused row is still scheduled; the phone ignores what an ask holds; a rule judges a stand-in for its subject (record/wave-56-a-release-converges/research-field-defects.md).

The last run repeated proof in four places, by machine minutes: writers ran their landing suites and the landing ran them again at the same commit (about 492, estimated); whole runs ran again at heads the gate would have admitted (about 390, estimated); whole runs gave no result (about 297, estimated); green landing runs were thrown away because the release check runs after the suites (192, measured). Of the 165 minutes the scorecard called ready and unstarted, 153 were rows waiting on their own whole run, which is a fault in the count (record/wave-56-a-release-converges/research-proof-once.md).

The commit gate is already read by eight suites. Five gates have no test, and the tests they need come to about 4,500 characters. The removal that repays the size loan is 21,787 characters for the functions that are certainly unused, and about 34,000 with their callers. One pair in the brief is not pre-plugin code and stays: every tree made today carries the link it removes (record/wave-56-a-release-converges/research-gate-debt.md).

The orchestrator's calls, each open to the person at the card.

The tests are counted as D41 rules. Test text that tests nothing the tool still does is cut, and what the release adds beyond that is stated on the plan card.

A result is reused only on identical content. The person ruled twice that the tool keeps no map from files to suites (wave 40's D18, wave 55's D14), so nothing here asks which files a suite reads.

A machine still on a pre-plugin install is told so by the doctor in one line. It is not refused, and it is not left in silence.

The interpreter pin, the world lock and the census get no test here. No row touches them.

This is the first run driven by 2.5.0. Its close tallies what 2.5.0 claimed: the tick starts no whole run, a plan edited by the shell holds nothing, a commit to the notes needs no whole run, and a standing instruction reaches every agent.

## Theme 1 — the run keeps moving

A run that can move does move, and it reaches the person only when something waits on them.

### REQ-1 — A loop owns what is owed

One durable loop per run works out, at each interval and with no model, what is owed and by whom, from the record as it stands and not from what changed. It starts a model turn only to hand over an act it names.

provenance: D5 ("D5: 1"); issues 58 and 81; root cause A of the field research

- AC-1.1 A pass names every act that is owed and not taken, whether or not anything changed since the pass before. Fails when: an act still owed is left out because an earlier pass named it.
- AC-1.2 After a row lands the session is woken, whether or not the landing readies another row. Fails when: a landing that readies nothing leaves the session asleep.
- AC-1.3 A pass that finds nothing owed to the orchestrator starts no model turn. Fails when: it wakes the session on a run that waits only on its agents or on the person.

### REQ-2 — A wake is owed until taken

A wake counts as delivered only when a turn follows it. A turn that dies, a wake that is lost and a loop that is killed each end in a turn or on the person's phone, never in silence.

provenance: D5 ("D5: 1"); issue 59; the wake research and its prototype

- AC-2.1 After a turn that dies on a failed request, a loop is running for the run with nothing typed. Fails when: no loop is alive after a dead turn.
- AC-2.2 A wake whose turn died is sent again while the act is still owed, at a lengthening gap. Fails when: the wake that died is the last one sent.
- AC-2.3 No wake of the loop counts toward the platform's limit on quick wakes in a row. Fails when: a loop that finds an act at once wakes sooner than the platform's quick-wake threshold.
- AC-2.4 A wake that no turn follows within a limit reaches the person's phone once, naming the run and the act. Fails when: an untaken wake ends in silence.
- AC-2.5 A pass that fails is recorded and the loop goes on, and a pass that hangs is ended at a limit. Fails when: a failing pass ends the loop with nothing recorded, or a hung pass holds it past the limit.
- AC-2.6 The record never reads watched while no loop is alive, and the next turn end, dead turn, session start or agent's end starts one. Fails when: the record of a killed loop still reads watching after one of those.

### REQ-3 — A push is judged where it runs

The push rule judges the branch of the tree the push runs in. A protected branch is still never pushed.

provenance: issue 87; the gate research, item 1

- AC-3.1 A push from a tree on a feature branch is admitted when the session was launched in a folder on a protected branch. Fails when: that push is refused.
- AC-3.2 A push of a protected branch is refused from any tree: the branch named, a bare push while on it, and a forced push. Fails when: any of the three is admitted.
- AC-3.3 What the refusal tells the reader to do is admitted when done. Fails when: the refusal names a move that is refused in the same words.

### REQ-4 — A rule judges its real subject

A rule reads the thing it rules on, and not a prefix, a parent folder or a guessed path standing in for it.

provenance: issues 79, 80, 82 and 84; root cause D of the field research

- AC-4.1 A landing command split in two clears the time bar when each half's own time is under it. Fails when: a half is refused on the time of the whole command.
- AC-4.2 A short command of the tool is not refused as a suite when its path was built from another variable in the same call. Fails when: that call is refused as a suite.
- AC-4.3 The fix that wall's refusal names admits the command. Fails when: it names a timeout that cannot pass the call.
- AC-4.4 A task-scale run whose plan is a flat file closes with exit 0, its plan archived or skipped by name. Fails when: the close exits non-zero at the archive step.
- AC-4.5 The resume command that session start prints, and the one the skill's handoff line gives, run as printed. Fails when: the first command of a resume fails for want of a directory.

### REQ-5 — A needed fix can be born

A fix the run needs can always be recorded as a row: for a red in any project's tests, and past the stop at a fourth fix once the person has ruled.

provenance: issues 77 and 83; root cause B of the field research

- AC-5.1 A fix row for a regression red is born as regression-born whatever the project names its tests. Fails when: the birth is refused because the test's name is not a shell suite's.
- AC-5.2 After the stop at a fourth fix on one file, a row the person ruled on is born, and the record holds the words they typed. Fails when: the row is refused after the ruling, or is born on words the person did not type.
- AC-5.3 A fourth fix nobody ruled on is still stopped. Fails when: it is born with no ruling in the record.

### REQ-6 — A refused row is not offered

A row whose birth was refused takes no part in the schedule until it is born or removed.

provenance: issue 86; root cause B of the field research

- AC-6.1 A row whose birth was refused is not named for dispatch. Fails when: the tick offers it.
- AC-6.2 It holds no later row behind it and holds no whole run's start. Fails when: a later row or a whole run waits on it.

### REQ-7 — The phone carries what waits

A message goes to the person's phone only for an ask that waits on them, and is repeated only when the ask holds work.

provenance: issues 78 and 85; root cause C of the field research

- AC-7.1 A decision that holds nothing is sent once and is not sent again or raised in priority. Fails when: it is sent a second time.
- AC-7.2 An ask the orchestrator acts on next is not sent to the person. Fails when: a failed review's "fix it, or waive" is sent while a fix row born of that review is open.
- AC-7.3 An ask that holds work and waits on the person is still sent again at the gaps the project names. Fails when: it is sent once and never again.

### REQ-18 — Width is filled or explained

The machine's room is used or the reason is on record. The plan shows its width before it is approved, work does not wait for a check, and the loop asks when room goes unused.

provenance: D5 ("D5: 1"), the person's words "the orchestrator is really bad at maximizing parallel execution"; D7 ("D7: 1"); the width research: 699 of 2,088 build minutes narrow

- AC-18.1 The plan card shows the plan's width: its longest chain, the mean and the peak number of rows ready at once against the machine's room, and each row that waits on a whole run with its reason. Fails when: the card draws without them.
- AC-18.2 A build row that waits on a whole run and gives no reason is refused at the plan card. Fails when: the card draws for such a plan.
- AC-18.3 The tick reads the machine's room when no row is ready. Fails when: it reports no room on an idle machine.
- AC-18.4 When the machine has had room for a whole interval while rows wait, the loop wakes the orchestrator with the longest chain, the rows that wait only on a whole run and the rows large enough to split. Fails when: such an interval passes and nothing is said.
- AC-18.5 The orchestrator's answer is recorded as a reorder, a split or a reason, and the question is not put again until a row lands or the room changes. Fails when: it is put again over unchanged facts, or is not put again after they change.

## Theme 2 — each thing is proved once

A result that already stands is not earned again, and a check that can refuse cheaply refuses before a costly one runs.

### REQ-8 — Green content is not rerun

The landing does not run a suite again on a tree it already ran that suite green on. The same content means the identical tree, and nothing wider. A writer's own run is never the landing's proof.

provenance: the proof research, repeat 5; D1; D6 ("D6: 1")

- AC-8.1 A landing whose candidate is the identical tree to one the landing already ran a suite green on does not run that suite again. Fails when: the landing runs it again.
- AC-8.2 A result that is reused is recorded as reused, naming the run it rests on, and the head's proof shows it. Fails when: a landing passes on a reused result and the record names no run.
- AC-8.3 A result is never reused on content that differs by one byte, and never from a run the landing did not start. Fails when: a red planted in a changed file lands green on an earlier result, or a landing passes on a writer's run.

### REQ-9 — Due agrees with the gate

The tick names a whole run due only at a head the gate would not admit on its recorded proof.

provenance: the proof research, repeat 2 and section 6; D1

- AC-9.1 At a head the step advance admits as proved, the tick names no whole run due. Fails when: the tick prints a run due at a head whose proof the gate admits.
- AC-9.2 A planned whole run that has not been run is still named due at its point. Fails when: the tick is silent at a point whose run is owed.

### REQ-10 — Cheap checks run first

A landing runs the checks that cost seconds before the suites that cost minutes.

provenance: the proof research, repeat 4: 35 green runs and 192 minutes thrown away

- AC-10.1 A candidate the release check refuses is returned before any of its suites starts. Fails when: a suite runs on a candidate the release check then refuses.
- AC-10.2 A row is published only on a commit the release check judged green. Fails when: a row is published on a commit the check never read.

### REQ-11 — A doomed run is named

A whole run whose result a row already written will make void is said to be so, before its minutes are spent.

provenance: the proof research, repeat 3; the continuation of wave 55, "What the orchestrator got wrong"

- AC-11.1 When a row is born or made ready that will change what a running whole run reads, the tool says the run will be void and names the verb that stops it. Fails when: the run goes on with such a row open and nothing says so.
- AC-11.2 A whole run does not start while such a row is open unless the orchestrator states why. Fails when: it starts with such a row open and the record holds no reason.

### REQ-12 — The close keeps written work

The tools of the close add to what a row wrote and never replace it, and the release card states every check owed before it.

provenance: the seed, items 3 and 4

- AC-12.1 Rendering the release notes' known limits leaves every line a row wrote in place. Fails when: a written section is shorter after the render.
- AC-12.2 The release card states each check owed before it and whether it ran. Fails when: the card draws with a whole-range check owed and says nothing of it.

### REQ-13 — Convergence is counted

The situation report and the close's scorecard state what the run spent on proof, against D3's numbers, as the run goes.

provenance: D1; D3

- AC-13.1 Whole runs are counted as planned, unplanned and without a used result, against the plan's count and one. Fails when: a stopped or void whole run is missing from the count.
- AC-13.2 Minutes a row was ready with room and nothing started are counted, and a row waiting on its own running whole run adds none. Fails when: a point row whose run is in flight adds to the minutes.
- AC-13.3 Suite results reused and suite runs discarded are counted. Fails when: a reused result is absent from the count.
- AC-13.4 Minutes with room on the machine, rows waiting and fewer rows running than the room allows are counted. Fails when: an hour with one writer running, rows waiting and room for more adds nothing to the count.

## Theme 3 — no debt that can hurt

The loan the last release took is repaid before anything is built, and no gate that guards a release goes untested.

### REQ-14 — The size loan is repaid

The code that migrates and cleans up an install made before bionic was a plugin is removed, first, and a machine still carrying such an install is told.

provenance: the person's D56 of wave 55; the 2.5.0 changelog; ideas/retire-pre-plugin-install.md

- AC-14.1 After the removal lands, the tool has at most 1,901,653 characters of executable code. Fails when: the count after that landing is higher.
- AC-14.2 The release head has no more executable code than 2.5.0's 1,921,298. Fails when: the release check reads a higher count.
- AC-14.3 On a machine that still carries a pre-plugin install, the doctor says so in one line and names what to run. Fails when: the doctor is silent on a home with the retired alias block.
- AC-14.4 A tree made by the tool is still removed clean. Fails when: removing a tree leaves its link behind or fails.

### REQ-15 — Unguarded gates get a test

Each gate that guards a release and has no test gets one behaviour test, and no more.

provenance: the seed, items 2 and 9; the gate research, items 2 to 5; D2

- AC-15.1 The database wall refuses a table drop written in lower case and an unbounded delete as a second statement, and admits prose that holds the word dropped. Fails when: either statement is admitted, or the prose is refused.
- AC-15.2 The release check refuses a head whose changelog heading disagrees with the plugin's version, and a head over the executable ceiling. Fails when: either head passes.
- AC-15.3 The dispatch wall denies a writer dispatched against a plan the person has not approved. Fails when: the writer is admitted.
- AC-15.4 Setup and then removal on a clean home leave the shell's startup file byte for byte as it was. Fails when: one byte differs.

### REQ-16 — Pages match their sources

A generated page that differs from what its sources render does not ship.

provenance: the seed, item 6

- AC-16.1 The release check refuses a head where a generated page differs from its render. Fails when: a generated page edited by hand passes.

### REQ-17 — Cleanup signals only its own

A suite's cleanup signals a process only after it has shown the process is the one it started.

provenance: the seed, item 8; wave 55's T149

- AC-17.1 A cleanup that holds a saved process number signals it only when its start time matches. Fails when: a process with that number and another start time is signalled.

### REQ-19 — A budget counts its own kind

Each size budget counts one kind of text, and moves up only by growth the plan states and the person approves on the plan card.

provenance: D41 ("D41: 1"); wave 55's D6, amended

- AC-19.1 The release check counts three kinds of text, the product, its proof and the workshop, and a file is counted in exactly one. Fails when: a measuring tool that no test runs is counted as tests or as the product's code.
- AC-19.2 The plan card shows, for each kind, what the plan adds, what it removes and the net. Fails when: the card draws with no line for the tests.
- AC-19.3 A head whose count for a kind is above the last release's plus the growth the approved plan states is refused, and one at or under it is admitted. Fails when: a head over the approved growth passes, or a head inside it is refused.
- AC-19.4 A function defined in the tests that no line calls is refused by the release check. Fails when: a head with such a function passes.

## Not Doing

- The speed targets: the sixth deferral, on D2; issue 64 needs a design of its own.
- The 21 structure debts: each is burned only by a row that touches its site.
- A map from files to suites: wave 55's D14 stands; this run is the first under its design and counts the reds found late.
- Reuse by what a suite reads: it needs that map; a result is reused on the identical tree only.
- A writer's run as proof: D6; the landing is the check the writer does not control.
- A scheduler that is a program: the end state the loop points to; this release builds its first two invariants.
- A job outside the session: the platform's own hooks start the loop again after a dead turn.
- A restart after a crash: a session whose process died is reported to the phone, not resumed.
- A ceiling moved by hand: a count moves only by growth the plan states and the person approves on its card (D41).
- Further cuts to the tests: the ceiling holds; a pass over the largest suites is a wave of its own.
- Standing approvals: a design of its own, in ideas/standing-approval.md.
- The interpreter pin's test: no row touches the pin; taken when one does.
- The world lock's test: unchanged since its planted proof in wave 55.
- The census: taken only where a row here edits it.
- Linux and other hosts: the first Linux or WSL host reopens it.
- Issues 60 and 62: Code Mode and the task list at epic scale.
- A refusal for old installs: the doctor's line is enough; setup on 2.5.0 migrates them.
- A second release: one wave, set at Step 0.

## Inherited deferrals

closed: record/wave-55-cheap-proof-your-calls/critic-adversarial.md#2 accepted at wave 55's close; the 2.5.0 entry states the target met and why
