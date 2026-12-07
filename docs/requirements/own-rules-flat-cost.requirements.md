---
governing-skill: agent-skills:idea-refine
sdlc-step: 1
epic: epic-23-bionic-tech-debt
wave: wave-57-own-rules-flat-cost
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
working-branch: wave/57-own-rules-flat-cost
integration-branch: main
seed: ideas/bionic-2.7.0-charter.md
source: ideas/bionic-2.7.0-charter.md · record/wave-56-a-release-converges/continuation.md · ideas/2026-12-03-carried-from-wave-56.md · record/epic-23-bionic-tech-debt/charter-2.7.0-record.md · record/epic-23-bionic-tech-debt/charter-2.7.0-issues.md · record/wave-57-own-rules-flat-cost/research-landing-identity.md · record/wave-57-own-rules-flat-cost/research-cards-close.md · record/wave-57-own-rules-flat-cost/research-cost.md · record/wave-57-own-rules-flat-cost/research-clock-waits.md
release: 2.7.0
created: 2026-12-03
---

# wave-57-own-rules-flat-cost — bionic 2.7.0: the tool settles its own rules, at a cost that does not grow

## Goal

Ship bionic 2.7.0 in three themes. The tool settles its own rules: a budget, an approval and a landing's contract are ruled once, nothing the tool could answer itself is put to the person mid-run, and an idle session prints nothing. The tool says what it decided: a card, an agent's record and the close's own tools agree with the gate and work in the order a release needs them. Cost does not grow: what a command costs is the same on a long run as on a short one, a hook holds its deadline on a slowed machine, and no suite waits on a clock.

## Context

The person ruled the release on 2026-12-03, in the epic's run log.

D3 of the epic ("I agree with sequencing 1 before 2, but I want them combined into a single wave."): option 1 was the tool settling its own rules and option 2 was cost that does not grow. Both are this wave. Themes 1 and 2 below are option 1, and their rows land before any row of theme 3 that touches the same file.

D4 of the epic ("D4: 1"): the 14 issues already built were closed on the host as `chrisalehman` before this run opened.

What the cut rests on. Six of wave 56's twelve stops after its plan was approved were the tool's own budgets binding mid-run: the tests' size room three times, the landing's 600-second bar twice, a log type the pinned judge did not know once. Every timed command is slower at 2.6.0 than at 2.4.0, and six time targets have been missed and carried six times (record/epic-23-bionic-tech-debt/charter-2.7.0-record.md, charter-2.7.0-speed-baseline.out).

What was tried before, and what this release does differently.

- ADR-091 (2.4.0) gave each command a budget of program starts. It reached two of eight time targets, and 2.5.0 started 28 fewer programs and took longer, in the shell's own work. Theme 3 is therefore written from a measurement of both parts (record/wave-57-own-rules-flat-cost/research-cost.md), and its design at Step 2 starts from that record.
- 2.4.0 paired these two themes in one wave and missed six of eight time targets while its rows grew from 47 to 84. The person ruled one wave with that on the page (D3).
- The plan card's budget for unplanned whole runs (wave 55's D2) is the one approval given in advance that exists today. ideas/standing-approval.md states the rule a general one is designed from. REQ-1 and REQ-2 are written so that one mechanism can carry both: a budget's rule for an overrun is an approval given in advance, scoped to that budget.
- ADR-095 (2.5.0) says a gate that cannot judge refuses. At 2.6.0 a late turn end refuses, then passes unjudged, then refuses again, so on a slowed machine every other turn end costs a model turn. The commit wall refuses every late commit by its own code, which corrects the seed's item 2; but its refusal can come after the host's limit for the hook, and the host then runs the commit unjudged (read from the code's own comment, the host not driven). REQ-7 and REQ-14 separate the two cases: the turn end is not a gate on an act that cannot be undone, so a late one ends and what it owed is read from the run's state; the commit wall is a gate, so it answers inside the host's limit and a commit it never judged is caught by the next gate.
- ideas/brief-typescript-shift.md (2026-09-15) proposed a typed store and one program in place of the bash walls. It was provisionally adopted and never chartered. No requirement here names a language. Whether the rebuilt read path leaves the shell is put to the person at Step 2, beside the measurement.

The person added one requirement on 2026-12-03, after the Step 0 card ("I want zero status updates in the terminal from an idle session. It should silently check in the background and only update the console if something material is happening, like launching a new subagent"). It is REQ-17. It amends what 2.6.0 built on wave 56's D5 and D50: there the same owed act wakes the session again at a gap that doubles from the watch interval to 60 minutes, whether or not anything changed (`watch_owed`, payload/scripts/lib/patrol.sh:633). What stays from 2.6.0: a wake whose turn died is sent again, because no turn took it. What goes: a wake a turn took, sent again on unchanged facts. An act left owed that way reaches the phone once, so a run does not stall in silence as it did in issue 81. In the sessions run on 2.6.0 so far the watcher woke nothing while idle; the lines seen in an idle terminal there were the platform's own recap of the session, which the tool does not print and `/config` turns off.

Every defect below was looked for on 2.6.0 before it got a requirement, and none was found absent (record/wave-57-own-rules-flat-cost/research-landing-identity.md, research-cards-close.md). Ten were shown by running them in a scratch copy. The rest were read from the code, and each of those is shown by its row's own test, born red; one that cannot be made red is waived, not built. Issue 81's second case is one of the read ones. The late turn end is not met on a healthy machine (1.63 s against 7); it is shown by making the hook late on purpose.

Three things the research corrected. The landing's time bar does not read tests/timing.tsv: it reads the gate's own store of each suite's last three runs, and the 1,257 seconds that refused watch.test.sh came from runs on a machine that was slow and not loaded, so a rule about a quiet machine would not have helped. REQ-3 is written against that. A started row's suite entry can already be removed; a command entry cannot be removed or split, and an added one never reaches the landing. And 2.7.0 starts with no room in any of the four size counts, so every growth this wave makes is a number on the plan card.

The orchestrator's calls, each open to the person at the card.

- Seconds steer and counts gate. A time in seconds depends on the machine, so each time target is a measured goal of the plan: a miss lands with its number and is carried, as the project's rule for a tune target says. A count of program starts and a difference between two fixture lengths do not depend on the machine, so they are criteria and a test holds them. This is what stops a seventh silent carry: a release can no longer make a command grow with the run or start more programs without a red test.
- The time targets, each the middle of three runs by tools/speed.sh at 100 rows and about 5,850 lines on a quiet machine: `tick` 3 s, the release card 3 s, `resume` 5 s, `sitrep` 3 s, and the checked advance no slower than 2.30 s.
- Stops after the plan is approved: 5 or fewer on this run. This run is driven by 2.6.0, so theme 1's own fixes do not govern it; the budgets are set at the plan card from measured history instead.
- A hook holds its deadline at 15 ms a program start. Wave 56 read 11 to 13 ms on the slowed machine.
- Width has no target on this run. It is the first under 2.6.0's room event and width question, and the close reports the mean of agents open during the build beside 6.50, 5.90 and 5.78.
- Pull request 74: its two fixes are built here with the author credited on the commits, and the draft is closed with a note pointing at 2.7.0 when the release is out. It conflicts with main and is written against 2.3.0.
- Each budget's rule for an overrun and the test room for this wave are set at the plan card, where the rows' sizes are known.

Owed at the close, not as criteria. This is the first run driven by 2.6.0. Its close tallies what 2.6.0 claimed: an owed act wakes again, a dead turn restarts the loop, the four false wakes are gone, the room is measured, a suite's result is not earned twice, and how often the witness phoned falsely.

The person's instructions from wave 56 are followed by the orchestrator and written into every brief: an act the orchestrator can take is never put to them; best speed, and reviews read a row in its writer's tree; the design from its purpose is option 1; a recommended option says what it buys in one line. The tool refused to record them as this run's standing instructions, because the words were typed in another run's sessions.

Every GitHub write is made as `chrisalehman`, and the pull request follows the person's template.

Amended at Step 2, after the Step 1 approval. AC-3.3 on the person's ruling of the run's D2 ("D2: 1"): the landing's time bar is a budget with a rule for an overrun, so a row that takes a suite it edits over the bar lands with its number inside the rule. AC-2.4 by the orchestrator, shown at the design card: the approval of a step's card joins the acts no standing approval answers. "Leaving the shell" under Not Doing was ruled by the run's D4 ("D4: 1"): the rebuilt read path stays in the shell.

Amended at Step 5. AC-6.2 on the person's ruling of the run's D35 ("D35:1"): it read "After a row lands, or the waiting rows or the room change, the question is asked again. Fails when: the answer silences a WIDTH whose facts moved." A case showed that a change of room alone never asks again, and the design is right: the question is asked only with room for one more row and none ready, its answer is a reason about rows, and the room is the condition for asking, not a fact of the answer. The criterion now names the rows, and says a moved room alone asks nothing again.

## Theme 1 — the tool settles its own rules

A run reaches the person for scope, design and the release, and for nothing the tool could answer itself.

### REQ-1 — A budget is ruled once

Each budget of a run is stated on the plan card with its rule for an overrun. A miss inside the rule lands with its number and is listed on the release card, and nothing inside the rule is put to the person mid-run.

provenance: wave 56's D45 twice and D49; ADR-102

- AC-1.1 The plan card shows every budget the run is held to, each with its rule for an overrun. Fails when: the card draws for a plan that states a budget and no rule for going over it.
- AC-1.2 A row whose landing takes a count past its budget and inside the rule lands, and the run's log records the budget, the number and the row. Fails when: that row is refused, or an ask is opened for it.
- AC-1.3 A landing that would take a count past the rule is refused, and one ask names the budget, the number and the rule. Fails when: a head past the rule lands, or the refusal opens more than one ask for one budget.
- AC-1.4 The release card lists each overrun the log records, with its budget, number and row. Fails when: an overrun in the log is absent from the card.

### REQ-2 — An approval can stand

The person can give an approval in advance for a kind of question. It is declared in their typed words, scoped to a kind the tool can match, reported at every use and lifted by them. It never covers an act that is hard to undo.

provenance: ideas/standing-approval.md; the person's D55 in wave 55

- AC-2.1 A standing approval is recorded only on words the person typed that declare it. Fails when: one is recorded on words no prompt of theirs holds, or an earlier message becomes one by matching a later question.
- AC-2.2 An ask of the kind it names is answered by it and never reaches the person, and an ask of any other kind is put to them as before. Fails when: a covered ask is sent to the person, or an ask outside its scope is answered by it.
- AC-2.3 Every use is one event in the run's log naming the approval and its date, and the situation report and the release card list each standing approval with its uses. Fails when: an ask is answered by one and no line says so.
- AC-2.4 A release approval, the approval of a step's card, a merge, a push, a tag, a rewrite of history and a move of the release judge are put to the person whatever stands. Fails when: a standing approval answers any of the seven.
- AC-2.5 It ends when the person lifts it in typed words, and with the run. Fails when: a lifted one answers an ask, or one given in a closed run answers an ask in the next.

### REQ-3 — The bar judges the change

The landing's time bar refuses a row only for time the row itself adds, whatever the machine's speed that day.

provenance: wave 56's D46 twice; the bar refused suites the row had not changed in waves 54, 55 and 56

- AC-3.1 A row lands when a suite it runs and does not change has a recorded timing over the bar. Fails when: a row is refused as too long for a suite file it did not edit.
- AC-3.2 A suite that no commit changed is not turned from admitted to refused by runs on a slower machine, loaded or not. Fails when: a suite's stored cost, grown with no change to the suite, refuses a row.
- AC-3.3 A row that takes a suite it edits from under the bar to over it lands with its number while the plan's rule for the bar allows it, and past the rule is refused, the refusal naming the verb of REQ-4 that splits it. Fails when: that row lands with no number recorded, or the refusal names no act.

### REQ-4 — Landing suites can change

The landing suites of a row that has started can be changed in place: added, removed, split.

provenance: issues 90 and 92

- AC-4.1 One verb adds an entry to a started row's landing suites, removes one, or replaces one with several, for a suite and for another runner's command alike. Fails when: any of the three is refused for a live row, or a command that is not a suite file is refused.
- AC-4.2 The row's next `ready` runs the changed set, with its writer and its tree kept. Fails when: `ready` runs the set captured at dispatch, or the change needs a new dispatch.
- AC-4.3 Each change is one event naming the row, the entries and the reason. Fails when: the landing set changes and the log holds no line for it.

### REQ-5 — A new log type lands at once

A commit that first writes a new type of log line carries what the pinned judge needs to rule it.

provenance: wave 56's D47; wave 55's D54

- AC-5.1 A commit that writes a new type and declares it passes the release check under the judge the person pinned, with no new word from them. Fails when: that commit is refused as unruled.
- AC-5.2 A commit that writes a type declared nowhere is refused, naming the type. Fails when: an undeclared type passes the check.

### REQ-6 — A width answer stays

A width question that was answered is not asked again until its facts change.

provenance: issue 96

- AC-6.1 After `width --why`, a pass over the same waiting rows, landings and room names no WIDTH. Fails when: the next pass wakes the session with the question it just answered.
- AC-6.2 After a row lands or the waiting rows change, the question is asked again; a change of the room alone does not ask it again. Fails when: the answer silences a WIDTH whose rows moved, or a moved room alone brings it back.

### REQ-7 — A late turn end ends

A turn end that runs out of its time ends, every time, and what it did not judge stays owed.

provenance: issue 97, items 1 to 3; the person, 2026-12-03

- AC-7.1 A turn end past its deadline lets the turn end, every time, and prints nothing to the person's terminal. Fails when: any late end refuses, starts a second model turn, or writes to the terminal; at 2.6.0 every other one does.
- AC-7.2 The run's log records one line for it, of a type that is not a refusal. Fails when: a late end leaves no line, or a line a reader takes for a refusal.
- AC-7.3 A duty that was owed at a late turn end is named by the loop's next pass or the next turn end. Fails when: a stand-down or a fill owed at a late end is never named again.
- AC-7.4 The release card counts the late turn ends on one line. Fails when: a run with late ends shows none, or shows one line for each.

### REQ-17 — An idle session is silent

While a run has nothing the orchestrator can act on, the tool checks in the background and puts nothing in the terminal. It speaks when something material happens, such as an agent to start.

provenance: the person, 2026-12-03 ("I want zero status updates in the terminal from an idle session"); the seed, item 7

- AC-17.1 A pass over a run that waits only on agents at work, on a whole run already started, or on the person wakes nothing and writes nothing to the terminal, at any interval. Fails when: that run's session is woken, or a quiet pass prints a line.
- AC-17.2 Every wake names an act that moves the run: an agent to start, stop or answer, a row landed or returned, the person's answer taken, the loop's own failure. Fails when: a wake starts a turn that can only report where the run stands.
- AC-17.3 A wake that a turn took is not sent again while its facts are unchanged. Fails when: the same act on the same facts wakes the session a second time after a turn followed the first.
- AC-17.4 An act a turn took and left owed past a limit reaches the person's phone once. Fails when: it ends in silence, or it is told to the terminal at each gap.

## Theme 2 — the tool says what it decided

A card, an agent's record and the close's tools each agree with the gate, and work in the order a release needs them.

### REQ-8 — The card reads the gate

A card states what the gate decides, from the gate's own answer.

provenance: issues 94 and 95; the scorecard read a green whole run as red in waves 54 and 56

- AC-8.1 A criterion the person waived is shown as waived. Fails when: the release card lists it as not run.
- AC-8.2 A release check that passed is shown as passed after `check-from` moved the judge. Fails when: the card reads it as not run.
- AC-8.3 A whole run that passed is never called red: when landings came after it, the scorecard says green at its commit and how many landings follow. Fails when: red is printed over a proof whose run passed.
- AC-8.4 On one run, the release card lists nothing as owed exactly when the checked advance to Step 8 would advance. Fails when: the card lists as owed what the gate admits, or shows clear what the gate refuses.

### REQ-9 — An agent outlives its session

What the run knows of an agent is read from the run's log, so it survives the session that started it.

provenance: issues 89 and 91; issue 81's second case

- AC-9.1 A review written by a reviewer that an earlier session dispatched is registered after a restart. Fails when: `proof-add review` refuses it for want of a roster row.
- AC-9.2 A dispatch refused at its brief leaves nothing that a later wall, turn end or pass reads as an agent. Fails when: a turn end after the refusal names it GONE? or ambiguous.
- AC-9.3 A row that an earlier session left active, whose agent is gone, is named by the pass. Fails when: the tick reads that run as quiet.

### REQ-10 — The close runs in order

The close's own tools work in the order a release needs them, as the repository's own account.

provenance: the seed, items 5, 6 and 8

- AC-10.1 The Known limits part is rendered before the release entry is on the working branch, and the entry lands with it. Fails when: the render refuses for want of the entry.
- AC-10.2 At a head where the release check passes, every release commit since the last review holds the reviews' cover, wherever the check's proof was recorded. Fails when: a commit made between the documentation landing and the check leaves the reviews uncovered while the check is green at the head.
- AC-10.3 Every write `publish` makes on the host goes out as the account the project names, and is refused before any write when that account cannot be used. Fails when: a push or a pull request goes out as gh's active account while the project names another.
- AC-10.4 The word `approved` typed in reply to the release card is read as its approval. Fails when: `reply` refuses it for its grammar.
- AC-10.5 The testing line `pr-facts` prints names the whole run at the release head, or says there is none. Fails when: it prints an older commit's run as the release's.

### REQ-11 — Two outside fixes land

The two defects pull request 74 fixes are fixed.

provenance: pull request 74, a draft from outside the project

- AC-11.1 A walk criterion whose id holds a space is registered as one criterion. Fails when: `proof-add walk` splits it into words.
- AC-11.2 `publish` on a branch that already has an open pull request keeps that one. Fails when: it opens a second.

## Theme 3 — cost that does not grow

What a command costs is the same on a long run as on a short one, and no check waits on a clock.

### REQ-12 — A command's cost is flat

A command's cost does not grow with the length of the run, stated as the difference between two fixture lengths.

provenance: issue 64; the six time targets carried since 2.4.0

- AC-12.1 Each timed command starts the same number of programs on a log of about 11,700 lines as on one of about 1,500, at 100 rows. Fails when: a command starts more programs on the longer log.
- AC-12.2 Each timed command reads no more of the run's log on the longer fixture than on the shorter, beyond the lines added since its last reading. Fails when: a command reads the whole log again on a run whose log only grew.
- AC-12.3 The speed tool prints, for each timed command, the programs it starts, the time those starts cost and the time the shell's own work takes, at both lengths. Fails when: a command's two parts cannot be read from one run of the tool.

### REQ-13 — Commands start fewer programs

Each timed command starts at most half the programs it starts at 2.6.0.

provenance: issue 64's comment; one whole run on 2026-12-03 took a program start from 3.37 ms to 6.11 ms

- AC-13.1 A suite holds a ceiling for each timed command at half its count at 2.6.0, read by the speed tool on the 100-row fixture. Fails when: a command over its ceiling passes, or a ceiling is raised by a commit that does not state the growth on the plan card.

### REQ-14 — A hook holds its deadline

A hook with a deadline holds it at any log length and at a slowed machine's cost of a program start. A late hook is a state of its own, and a gate never passes what it did not judge.

provenance: the seed, item 2; issue 97, item 4; the commit wall failed open in waves 54, 55 and 56

- AC-14.1 On the longest fixture, at 15 ms a program start, the turn end and the commit wall each finish in at most half their deadline. Fails when: either hook's programs times 15 ms, plus its own work, passes half its deadline.
- AC-14.2 A commit wall that runs out of time has refused before the host's own limit cuts it. Fails when: its refusal for lateness comes after the limit the host gives the hook; at 2.6.0 a slowed wall answered at 20.66 s against 14.
- AC-14.3 A commit made past a wall that never judged it is named unjudged by the next gate the run meets. Fails when: a commit that no judgment in the log covers lands.
- AC-14.4 A late hook's line in the log and its exit are told apart from a refusal by the run and by the suites. Fails when: a suite cannot tell a late hook from a failed gate, and reads red.

### REQ-15 — One answer is one write

A reply to a card is recorded once and sealed once, however many decisions it answers.

provenance: issue 64's comment: about 45 minutes to record one reply of 80 decisions

- AC-15.1 A reply that answers twenty decisions makes one write to the log and one seal, as a reply that answers two does. Fails when: the writes or the seals of one reply grow with its decisions.

### REQ-16 — No suite waits on a clock

A suite waits on the event it tests, never on time passing.

provenance: the seed, item 3; worktree `hd3b`, the one red of wave 56's last whole run

- AC-16.1 The lint refuses a `sleep` in a suite that is not inside a loop whose condition tests something, a holder that something kills aside. Fails when: a suite that pauses a fixed time and then asserts passes the lint.
- AC-16.2 The lint refuses an assertion whose green answer is a poll that timed out. Fails when: a case that proves nothing happened by waiting out a bound passes the lint.
- AC-16.3 No suite at the release head has either shape: the 26 fixed pauses and the 12 timed-out polls read at 2.6.0 are gone. Fails when: the lint finds one.

## Not Doing

- Leaving the shell: no requirement names a language; ruled at Step 2 beside the measurement.
- A time target as a gate: seconds depend on the machine; counts and flatness are the gates.
- A map from files to suites: wave 55's D14 stands; the bar reads the suite files a row edits.
- A width target: this run reads the number under 2.6.0 first.
- The 31 structure debts: burned only where a row touches one; theme 3 touches the tick's eight.
- The comments' share: missed by 44,076 characters in 2.6.0; a wave of its own.
- Further cuts to the tests: the room is set at the plan card; no pass over the suites.
- The critic's carried findings: the seed's item 9, unless theme 3 reads the same lines.
- The witness's false alarms: counted on this run first.
- A draft option for publish: pull request 74's third change; nothing has asked for it.
- A ruling as a review's cover: issue 83's separate ask; no run has needed it since.
- Issues 60 and 62: Code Mode and the task list at epic scale.
- Linux and other hosts: the first Linux or WSL host reopens it.
- A second release: one wave, on D3.

## Inherited deferrals

again: record/wave-56-a-release-converges/critic-adversarial.md#3
again: record/wave-56-a-release-converges/critic-adversarial.md#4
