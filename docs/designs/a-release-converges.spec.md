---
governing-skill: agent-skills:spec-driven-development
sdlc-step: 2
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
requirements: specs/epic-23-bionic-tech-debt/wave-56-a-release-converges.requirements.md
adrs: adrs/epic-23-bionic-tech-debt/adr-098-one-loop-owns-what-is-owed.md · adrs/epic-23-bionic-tech-debt/adr-099-work-never-waits-for-a-check.md · adrs/epic-23-bionic-tech-debt/adr-100-a-rule-judges-its-subject.md · adrs/epic-23-bionic-tech-debt/adr-101-proof-is-earned-once.md · adrs/epic-23-bionic-tech-debt/adr-102-a-budget-counts-its-own-kind.md
release: 2.6.0
created: 2026-12-01
---

# wave-56-a-release-converges — bionic 2.6.0: a release converges

## Goal

Design bionic 2.6.0 so that a release converges. One durable loop reads the run's record, works out what is owed, and keeps a wake owed until a turn takes it, so an unattended run does not stall on a dead turn and does not leave the machine's room unused without a reason. A result that stands is not earned twice, and a cheap refusal comes before a costly run. The size loan of 2.5.0 is repaid first, and each gate with no test gets one.

## Context and Problem

The requirements were approved on 2026-12-01 and amended the same day on the rulings D5, D6 and D7. They were amended once more at Step 3 on the ruling D41, and now hold 19 requirements and 59 criteria in three themes. This page answers them.

The released watcher has three faults of one kind. It reads what changed and not what is owed, so an act named once and not taken is never named again. It is started only by a turn that ends cleanly, so a turn that dies on a failed request leaves a wake with nothing to send it again. And when it dies it leaves a record that still reads watching. The person's question at D5 was how an overnight run can be relied on, and the answer has to hold when a turn dies, when a wake is lost and when the watcher is killed.

A throwaway measured what the platform does (record/wave-56-a-release-converges/proto-wake.md, Claude Code 2.1.333). A dead turn fires a hook of its own, and a watcher registered on it is started and can wake the session. A wake whose turn fails is lost. The platform holds the ninth quick wake in a row, and a wake from a watcher that ran two seconds or more is not counted. A child left by a hook outlives the hook, and outlives the session.

The width was lost in the plan's shape. In wave 55, 26 waits on a whole run made the approved plan 2,535 minutes long where 915 were needed, and the tick could not see the machine's room when no row was ready (record/wave-56-a-release-converges/design-width.md).

The other findings are in the requirements' Context and are not repeated here.

## Design

The design touches the domain model, the shape of the data (four fields on the watch record, four log events, two marks in a plan row's task cell), the components and the surfaces crossed (the hook registrations, two verbs, the plan card, the release card, the tick's lines, the doctor). It changes where one thing runs: the loop's witness is a child that outlives its hook. Nothing is installed on the machine.

### 1. Domain model

- **The loop.** One watcher per session bound to a run, a hook process of the platform. Each interval it runs a pass. It is started by four events and the record is its lock, so there is never more than one.
- **A pass.** One run of the tick with no model, as a bounded child of the watcher. It prints every act that is owed at that moment. It reads the record as it stands and keeps no memory of the pass before.
- **An owed act.** A kind and its subjects, such as `FILL T3` or `LANDED T2`. It is owed from the pass that first names it until a pass no longer names it. Its key is the kind with its subjects.
- **A wake.** The watcher's exit with the owed line. It is owed until a pass no longer names its act. A turn that follows the wake and leaves the act untaken does not settle it, and neither does a turn that dies.
- **The gap.** The time before the same key wakes again: the interval doubled at each wake, to at most 60 minutes. It is held in the record, so it survives the watcher that set it. A new key wakes at once.
- **The floor.** No watcher wakes sooner than two seconds after it started.
- **The watch record.** One file per session. It gains `owed=`, `owed_at=`, `owed_n=` and `fails=`. It never reads watching over a process that is gone.
- **The witness.** A child the watcher leaves, which lives no longer than its watcher plus a limit. It sends one message to the person's phone when a wake is followed by no watcher inside the limit, or when its watcher is gone and left no record of resting. It never wakes the session and never starts anything.
- **Where a git command runs.** The tree a command's git reads, taken from the command itself: an absolute `-C`, a `cd`, or the call's own folder. Unsure reads as unsure and refuses.
- **A command's key.** A readable prefix and the checksum of the whole one-line text. Two commands share history only when they are the same command.
- **A row's birth.** A row added after the plan's approval is born when its born event is in the log. Until then it is unborn and is not part of the schedule's input. A refused birth is an event with its reason.
- **Who an ask waits on.** The person, or the orchestrator, read from facts at each asking. A waiver waits on the orchestrator while a fix row born of its review is open.
- **The plan's width.** Derived from the rows and never stored: the longest chain, the mean and the peak number of rows that can run at once, the stretches where fewer run than the room allows, and each edge's class.
- **A wait on a whole run.** An edge from a build row to a whole-run point. It is legal only with a reason written in the row.
- **The machine's room.** What the gate would admit now. It is read whether or not a row is ready.
- **A width answer.** The orchestrator's reply to the loop's width question: a reorder, a split, or a reason. A reason is an event keyed to the facts it answers.
- **Proof of a suite on a tree.** A green verdict the landing wrote for that suite at a commit whose tree is the candidate's. A verdict that rests on an earlier one names it.
- **A void run.** A whole run in flight when a row is born or made ready that writes what the run reads.
- **A check owed before the card.** The release check over the whole range, each planned whole run, and any name a row declares. Each has run or has not.
- **A kind of text.** The product is what runs on a user's machine. The proof is what the runner runs and what a suite loads. The workshop is what only this repository runs to measure, build and judge itself. A file is one kind, read from the folder it lives in, and each kind has one count.
- **Approved growth.** The net a kind grows by in a release, as the approved plan's rows state it. Zero when the net is not above zero.
- **A pre-plugin install.** A shell startup file that holds the retired alias block's opening line.
- **A process's identity.** Its number with its start time. A number alone identifies nothing.

### 2. Component boundaries and interfaces

New verb: `session-poker.sh width --why '<reason>'`. New option: `task-add --ruled '<their words>'`. New events: `unborn` (a refused birth with its reason), `width` (an answer and the key it answers), `room` (free room, rows waiting and rows running, written by a pass when they change), and on a run's line `for=` or `unplanned=`, and on a verdict `reused=`. New tick lines: `UNBORN <row>`, `WIDTH <rows>` and `VOID <run row>`. New wake kinds: `LANDED`, `WIDTH` and `FAILED`. New marks in a row's task cell: `· waits-run: <reason>` and `· before-card: <name>`. New hook registrations: `watch.sh` on StopFailure and SubagentStop, beside Stop and SessionStart. New doctor line for a pre-plugin install. New folder: `tools/`, with the count's third kind and a fifth field on the count's line. New tags in a row's task cell: `· tests-adds:`, `· tests-removes:`, `· tools-adds:` and `· tools-removes:`. Gone: the told-once filter for orchestrator kinds, the code that migrates and removes a pre-plugin install, and `payload/scripts/lib/hooks.sh`.

The person's rulings.

- **D3 — Four numbers to steer by** The release answers to one stop on the unattended half, a median under 15 minutes from ready to landed, the planned whole runs and at most one unplanned, and no row ready with room and nothing started; a miss lands with its number and is carried; ruled "D3: 1". (D3; REQ-13)
- **D4 — The frame holds** The design's direction and the split of the choices ahead were approved; ruled "D4: 1". (D4; REQ-1, REQ-8, REQ-14)
- **D5 — One loop owns the run** This release builds one durable loop that owns the run's invariants, liveness and width first, with its carrier chosen by a throwaway; ruled "D5: 1" after the person rejected a mended watcher and asked for the design that can be relied on overnight. (D5; REQ-1, REQ-2, REQ-18)
- **D6 — The landing stays independent** A writer's own green run is never the landing's proof, and wave 28's rule stands; a result is reused on the identical tree only; ruled "D6: 1". (D6; REQ-8)
- **D7 — Work never waits for a check** A build row waits on a whole run only when the plan says why; ruled "D7: 1". (D7; REQ-18)
- **D41 — A budget counts its own kind** Each size budget counts one kind of text, and moves up only by growth the plan states and the person approves on the plan card; ruled "D41: 1" at Step 3, after the person asked for the design from first principles. It amends wave 55's D6. (D41; REQ-19)

The orchestrator's calls, each open to the person at the card.

- **D8 — The pass prints what is owed** Run by the pass, the tick prints its whole buffer over an unchanged digest, and the wake line is composed from the owed lines alone. `LANDED` becomes a kind, so a landing that readies nothing still wakes. The orchestrator's own tick prints as it does today. (D8; REQ-1)
- **D9 — A wake repeats at a gap** The record holds the owed key, the time of its last wake and the count. The same key wakes again at the interval doubled per wake, to 60 minutes at most, and a new key wakes at once. The told-once filter goes for every kind the orchestrator acts on and stays for the person's restart. (D9; REQ-1, REQ-2)
- **D10 — Four events start the loop** The watcher is registered with the platform's wake on the turn end, the dead turn, the session start and an agent's end. It is `watch.sh`. A start that finds a live watcher holding the record exits at once. (D10; REQ-2)
- **D11 — No wake under two seconds** A watcher that finds an act on its first pass waits out two seconds from its start before it wakes, so no wake of the loop is one the platform counts toward its limit. (D11; REQ-2)
- **D12 — A pass is a bounded child** The watcher runs each pass as a child with a limit of three intervals or 15 minutes, whichever is longer. A failed pass is counted in the record and the watcher goes on; the third failure in a row wakes once as `FAILED` with the first line of the error. (D12; REQ-2)
- **D13 — A witness phones, no more** The watcher leaves one child that outlives it by a limit of ten minutes. It sends one message when no watcher claims the record inside the limit after a wake, or when its watcher is gone with no record of resting, which is also what a session whose process died looks like. It cannot wake and restarts nothing. (D13; REQ-2)
- **D14 — A dead record is rewritten** Every hook that reads the watch record rewrites watching over a dead process to resting with the reason lost, and the watcher's own exit on a signal writes killed. (D14; REQ-2)
- **D15 — The push wall reads its tree** The reader the commit gate uses for where a git command runs is given the subcommand, and the push wall's branch check reads the branch of that tree. The two checks of the destination and of force are untouched. The refusal names a command that is admitted by construction. (D15; REQ-3)
- **D16 — The bar keys the whole command** One key function serves the landing's time bar and the booked history: 40 readable characters and the checksum of the whole text. (D16; REQ-4)
- **D17 — An unknown path is no suite** The farm-out wall classifies each segment with the assignments made before it, and a path it cannot resolve is not a suite. The refusal offers a timeout only for a command a timeout admits. (D17; REQ-4)
- **D18 — A flat plan is archived** The close passes the plan to the archive, and a flat task-scale plan is moved by its own name with its record folder. (D18; REQ-4)
- **D19 — The resume line is absolute** Session start prints the resume command with the tool's own path, and the skill page says to run the line that was printed. (D19; REQ-4)
- **D20 — A test name is kept whole** A regression birth keeps the test's name as written and refuses only an empty one or one with control characters. (D20; REQ-5)
- **D21 — A ruled fourth fix is born** A fourth fix is admitted when the ruling's words are found typed by the person after the refusal of that birth, and the born event holds them. The option is `task-add --ruled`. With no refusal on record the ruling is refused. (D21; REQ-5)
- **D22 — Unborn rows leave the input** A row the approved plan lacks, with no born event, is dropped where the scheduler reads its rows, so it is not ready, holds no later row and holds no whole run. Every `task-add` refusal writes the unborn event, and the tick names the row. (D22; REQ-5, REQ-6)
- **D23 — An ask knows who it waits on** Both the first send and the repeat keep an ask only when it waits on the person, and the repeat only when it holds work. No new state is added to the ask. (D23; REQ-7)
- **D24 — Width has one function** One function sits beside the chain's in the units library and prints the chain, the peak, the mean, each narrow stretch with the rows that hold it, and each edge's class. It is `units_width` in `payload/scripts/lib/units.sh`. The plan card, the tick and the loop read it. (D24; REQ-18, REQ-13)
- **D25 — A wait on a run says why** A build row with an edge to a whole-run point carries its reason in its task cell, or the plan card refuses to draw and names the row. The mark is `· waits-run: <reason>`. An edge with no shared file is reported as a read to be named, never as removable. (D25; REQ-18)
- **D26 — Room is read with none ready** The fill asks the gate for room once when no writer row is ready, so the tick's line and the turn end's ledger carry the machine's real room. (D26; REQ-18)
- **D27 — WIDTH is a wake kind** When two passes in a row read room, unstarted writer rows and none ready, the tick prints a width line with the longest chain, the rows that wait only on a whole run and the rows large enough to split, and the loop wakes on it. The line and the kind are `WIDTH`. (D27; REQ-18)
- **D28 — An answer quiets the ask** The width question's key is the waiting rows, their waits, the count of landings and the room. A reason given with `width --why` is an event at that key, and the question is quiet until the key moves. A reorder or a split moves the key by itself. (D28; REQ-18)
- **D29 — Proof is keyed by the tree** The landing's skip asks whether a green verdict of the suite stands at the candidate's tree, where today it asks for the candidate's commit. It reads verdicts only, which the landing alone writes. A reuse writes a green verdict at the candidate that names the commit it rests on. (D29; REQ-8)
- **D30 — Due asks the gate's reader** The tick's due line and the verb's own refusal read the reader the step advance reads, so proved has one meaning. A head that owes a fix names no whole run. (D30; REQ-9)
- **D31 — The check runs before suites** The landing renders the release numbers and runs the release check for the batch's top candidate before the first suite, and the publish step reuses that judgment when the head and candidate are the same. (D31; REQ-10)
- **D32 — A void run is named at birth** A birth or a ready that writes what a running whole run reads prints a line that says the run is void, with the verb that stops it. The line is `VOID`. The refusal to start a whole run over an open row stands with no override, and gets its first test. (D32; REQ-11)
- **D33 — Known limits are appended** The render keeps the written section whole and adds only the deferral sentences it does not already hold, under the same heading. (D33; REQ-12)
- **D34 — The card lists checks owed** The release card states the whole-range release check, each planned whole run and each name a row declares, each as run with its result and head, or not run. A row declares a name with `· before-card:`. (D34; REQ-12)
- **D35 — Counts come from the log** A whole run's line says which row it answers or that it is unplanned. The turn end's ledger skips a whole-run row whose run is in flight. Reused verdicts and the pass's room events are counted by the situation report and the scorecard. (D35; REQ-13)
- **D36 — The removal is four commits** The six sample rows are re-pointed first, then the remover, then setup with the item table and the doctor, then the libraries, with the three sites outside the old code changed in the commits that orphan them. The worktree link pair stays. (D36; REQ-14)
- **D37 — One line for an old install** One probe reads the retired block's opening line in the shell's startup file. The doctor prints one fix line from it, and the half-uninstalled reading uses the same probe. (D37; REQ-14)
- **D38 — Tests are paid for by cuts** The 39 test helpers no line calls and the comments that point at deleted suites are cut before any test is added. (D38; REQ-15)
- **D39 — The render is a ninth check** The release check renders the head's sources in a scratch copy with the judge's own renderer and refuses when a generated page differs. (D39; REQ-16)
- **D42 — The workshop has a folder** Text that only this repository runs lives in a folder of its own, and the count reads the kind from the folder. It is `tools/`. The three measuring tools move there now; the renderer and the release check stay where suites and pages reach them, and move when a row touches them. (D42; REQ-19)
- **D43 — The plan states its growth** A row states the test and workshop characters it adds and removes in its task cell, the plan card sums each kind, and the release check holds a kind at the last release's count plus the net the approved plan states. The typed room for the code stays as it is. (D43; REQ-19)
- **D44 — Dead test text is refused** The release check refuses a function defined in the tests that no line calls, and names it. A function called by a built name is listed where it is defined. (D44; REQ-19)
- **D40 — One helper ends a process** The tests' shared helper for a process's identity takes the signal to send, and every cleanup and exit trap that holds a saved number ends it through that helper. It is `tests/lib/own-pid.sh`. The watcher suite's private copy goes. (D40; REQ-17)

### Approach

The removal comes first, in its four commits, with the doctor's line and its test. Nothing else branches until it has landed and the executable count is read, because every later row spends the room it makes. The cut of dead test text lands beside it, for the same reason on the tests' side.

Then four families side by side, and no build row in one waits on a whole run in another. The loop: the pass, the gap, the registrations, the bounded pass, the record, the witness, then width's wake and answer on top of them. The rules: the push wall, the time bar, the farm-out wall, the archive, the resume line, the births and the phone. The proof: the tree key, the due line, the check's order, the void line, the close's two tools and the counts. The gates' tests: the database wall, the release check's pair and ceiling, the dispatch approval, the round trip, the render check and the cleanups.

The width report lands early in the loop family, because the plan card and the tick both read it and the rest of REQ-18 is built on it.

The pages come after the code they describe: the dispatch page, the skill page and Step 3's page for the width rule and the wait's reason, the role files, ADR-080's amendment, and the changelog.

The plan names its whole runs at Step 3. The last sits after the last build row; the reviews read that head, and a fix born of them lands on its own test. The walk at Step 5 drives a scratch session through a dead turn.

### Risks

- The loop rests on platform behaviour measured on one version and one kind of failure. A refused connection fires the dead-turn hook on 2.1.333; a connection dropped mid-response and an overloaded reply were not measured, and the machine now runs 2.1.334. If a later version stops starting a waking hook on a dead turn, the loop is back to today's reach and only the witness's message is left. The walk measures it again on the version installed at Step 5.
- The witness is the one process that outlives its hook. It is not installed, it cannot wake, and it ends ten minutes after its watcher, but it is a step past the standing rule against a resident process, and ADR-098 says so. Without it a session whose process died, or a watcher killed while the session sits idle, ends in silence. If the person rules it out, AC-2.4 holds only while the session's process lives.
- This run is driven by 2.5.0. Its watcher wakes only on a change and is not started after a dead turn, so this run can stall overnight in the way this release fixes. The new loop is proved by its tests and the walk, not by this run.
- The proof grows. The plan's rows state about 22,000 characters of tests added against 7,745 of dead text cut, so the proof ends about 14,400 larger for 59 criteria. The stated number still falls, because 23,540 characters of measuring tools were never tests and move to the workshop. The plan card carries the sum for the person's approval. This run's landings are judged by 2.5.0's check, which counts the moved tools as code; they fit after the removal with about 5,000 characters to spare, and if the estimates run over, the person's word that this release's check judges from then on is asked for.
- The repeat costs turns. Counted on wave 55's ticks, a doubling gap adds about 36 wakes to 120; a flat interval would add 107. The estimate reads sparse ticks and may be high.
- D7 makes plans wide, and a red is then found later and by a whole run that covers more rows. The bisect of 2.5.0 is what finds its landing. A plan may still place a row behind a run, with its reason.
- The width report cannot tell a forced dependency from an unforced one. On wave 55's plan all 64 edges with no shared file were real reads. It reports them as reads to be named and reports waits on a whole run as what they are; it never calls an edge removable.
- Identical-tree reuse is small. It skips a suite on a rebuilt candidate of the same content and nothing else. The repeat of a writer's run stays, by D6.
- The removal's count is by wave 55's method, not the release check's own reader. AC-14.1 is read by the release check's count at the landing.
- A machine that added its alias in the two weeks before the block had markers is not seen by the doctor's probe. Nothing removes that line today either.
- A turn that ends between a failed review and the first fix row born of it still sends the waiver to the phone once.
- The wave is 19 requirements, 59 criteria and 42 decisions, on one release.

### ADR pointers

- `adrs/epic-23-bionic-tech-debt/adr-098-one-loop-owns-what-is-owed.md` (D5; D8; D9; D10; D11; D12; D13; D14; D23; REQ-1, REQ-2, REQ-7): drafted at Step 2. It amends ADR-080's decision 3.
- `adrs/epic-23-bionic-tech-debt/adr-099-work-never-waits-for-a-check.md` (D7; D24; D25; D26; D27; D28; REQ-18, REQ-13): drafted at Step 2.
- `adrs/epic-23-bionic-tech-debt/adr-100-a-rule-judges-its-subject.md` (D15; D16; D17; D18; D19; D20; D21; D22; REQ-3, REQ-4, REQ-5, REQ-6): drafted at Step 2.
- `adrs/epic-23-bionic-tech-debt/adr-101-proof-is-earned-once.md` (D6; D29; D30; D31; D32; REQ-8, REQ-9, REQ-10, REQ-11): drafted at Step 2.
- `adrs/epic-23-bionic-tech-debt/adr-102-a-budget-counts-its-own-kind.md` (D41; D42; D43; D44; REQ-19): drafted at Step 3. It amends wave 55's D6.

### 3. Ownership table

One row per concept rendered at more than one surface.

| concept | owning module (SSoT) | reuses | rendering surfaces | agreement test |
|---|---|---|---|---|
| what is owed (the owed line and its key) | `lib/patrol.sh` `watch_wake_line` over the tick's lines | the tick's own lines (`FILL`, `NOTIFY`, `STANDDOWN`, `GONE`, `DUE`, `NOT-LANDED`, `RETURNED`) | the loop's wake, the watch record's `owed=`, the turn end's refusal, the situation report | watch.test.sh §WAKE with § OWED: on one print, the wake line's lead and the record's `owed=` are one key |
| the watch record (state, owed, fails) | `lib/patrol.sh` record helpers (`watch_claim`, `watch_state`, `watch_rest`) | the record file and its claim, as they stand | `watch.sh`, the turn end's line, the dispatch wall's `watch_verdict`, the doctor, session start, the witness | doctor-patrol.test.sh new § LOST: after one hook the file, `watch_state` and the doctor's line read resting together |
| where a git command runs | `lib/walls.sh` `_eg_commit_cwd`, given the subcommand | `cmd_place` (`lib/placement.sh`) | the commit gate, the push wall | canonical-sdlc-evidence-gate.test.sh new § PUSH: one command read for `commit` and for `push` names one tree |
| a command's key | one function in `payload/scripts/booked.sh` | `booked_one_line` | the landing's time bar (`_line_gate_key`), the booked history | landing-line-1.test.sh new § KEY: the bar's key and the history's key of one command are equal |
| a row's birth (born, unborn) | `lib/units.sh` `_units_born_firsts` with `owed_plan_rows` | both, as they stand; `units_born_event` | the scheduler's input, the tick's `UNBORN` line, the plan's growth on the release card, `task-add --ruled`'s anchor | units.test.sh new § UNBORN: the row the scheduler drops is the row the tick names |
| who an ask waits on | `lib/owed.sh` `ask_waits_on` | `_units_born_facts` (the `finding=` of a born row) | the first send, the repeat, the situation report's asks, the turn end | notify.test.sh §ASKS: the ask the report says waits on the orchestrator is the ask no send carries |
| the plan's width | `lib/units.sh` `units_width` | `units_chain`, `units_split_candidate`, `plan_read_waits` | the Step-3 card's Width block, the tick's `WIDTH` line, the loop's wake, the narrow minutes | units.test.sh new § WIDTH with plan-page.test.sh new § WIDTH: on one plan the card's chain and the tick's chain are one |
| the machine's room | `lib/fill.sh` `fill_gate_width` | `gate_room` | the tick's fill line, the turn end's `room=`, the pass's `room` event | session-poker-5.test.sh §ORDER: with nothing ready the tick's gap and the ledger's `room=` agree |
| proof of a suite on a tree | `lib/line.sh` `_line_proved` | the verdict's `tree=` (`_line_verdict_put`) | the landing's skip, the verdict's `reused=`, the landing report's count, the head's proof | landing-line-1.test.sh new § REUSE: a skipped suite has a verdict that names a commit, and the report counts it |
| whether a whole run is due | `lib/proof.sh` `_proof_head_judged` | as it stands | the tick's `DUE`, `regression-run`'s refusal, the step advance | session-poker-4.test.sh §DUE: at one head the tick, the verb and the advance agree |
| the whole-run counts | one reader over the run's lines in `hooks/poker/sitrep.sh` | `units_whole_runs`, the proof events | the situation report, the close's scorecard, the release card | release-approval-2.test.sh new § RUNS: the report's three counts and the card's are equal on one log |
| a check owed before the card | `hooks/poker/plan.sh` `rr_facts` | `units_whole_runs`, the run's lines | the release card, the close's pre-flight | release-approval-2.test.sh new § OWED-CHECKS: a name the card shows as not run is one the pre-flight names |
| a file's kind and each kind's count | `tests/lib/release-check.sh` `ratio_count` | the count's own reader of the tree | the release check's two size checks, the count's line, the plan card's Size block, the ceilings file | door-landing.test.sh new § KINDS: on one head the count's line and the size checks' lines give one number a kind |
| the growth a plan states | `payload/scripts/card.sh`, its reader of a row's size tags | the reader of the code's two tags, as it stands | the plan card's Size block, the release check's room for a kind | plan-page.test.sh new § SIZE-KINDS with door-landing.test.sh new § KINDS: the card's net for the tests is the room the check grants |
| the pre-plugin probe | `lib/detect.sh` `detect_pre_plugin` | `BIONIC_ALIAS_START`, `_detect_shell_rc` | the doctor's fix line, `detect_half_uninstalled` | doctor.test.sh new § PRE: one startup file turns both on |
| a process's identity | `tests/lib/own-pid.sh` | `_slots_since` (`lib/slots.sh`) | every suite's cleanup and exit trap that holds a saved number | session-sweeper.test.sh new § OWN-END |

### 4. Rejected alternatives

- **Mend the watcher only.** Restart it when it dies and leave the rest. It keeps the three faults' common cause, a watcher that reads changes, and the person ruled it out at D5.
- **A job run by the machine's scheduler.** It cannot wake the session, because no exit code of its reaches the platform, and it is an install surface that rots in silence. The standing rule against it stands.
- **The session's inbox as the carrier.** A line written to it starts a turn in every mode but one. In that mode it is held unless the sender is a live child, its wire is undocumented, and the two-second floor removes the one case it alone solves.
- **A detached process that sends the wake again.** A process outside the platform's hooks has no way to wake. It can only send to the phone, which is what the witness does.
- **Two watchers that keep each other.** Both are children of one platform process and die with it. It doubles the processes for one more kind of death covered.
- **A scheduler that is a program.** The end state this loop points at: the program orders and starts the rows and the model is asked only for judgment. It is a release of its own, and this one builds its first two invariants.
- **The orchestrator's own tick prints every owed line each time.** It would spend the orchestrator's context on every tick. The fault is in the pass, so the pass is what changes.
- **A flat repeat every interval.** About three times the extra turns of the doubling gap on wave 55's ticks.
- **A writer's run as the landing's proof.** Ruled out at D6. It would also have reached 32 of 134 repeats.
- **Reuse by what a suite reads.** It needs a map from files to suites, which the person has ruled out twice.
- **Hashing a tree with uncommitted files.** It writes objects on every run and buys no measured reuse.
- **A reason that overrides the refusal to start a doomed run.** The refusal exists and is right. An override would weaken it to meet a criterion it already exceeds.
- **A heading of its own for rendered known limits.** The release check reads one section, and a second would change the check too.
- **A put state on an ask.** A new state and a verb, where the facts already say whether a fix row is open.
- **Calling an edge with no shared file removable.** Wrong 64 times in 64 on the last plan.
- **A refusal, or silence, for a machine on an old install.** One doctor line is enough, and 2.5.0's setup still migrates it.
- **Guarding every signal in the tests.** The 37 sites that signal a number saved lines earlier in the same test are left; the cleanups and exit traps are the ones that fire after a number can have been reused.
- **Taking the timing tool out of the tree, moving the tools and keeping two counts, or raising the tests' ceiling.** Each lets the proof grow by the same amount and differs only in where the growth is hidden. Put to the person at D41 and set aside for a count that reads its subject.
- **Deriving a file's kind from what loads it.** It needs a map of which files a suite reads, which the person has ruled out twice. The folder says the kind.
- **Skipping a flat plan at the archive.** Smaller, and the plan would stay in the plans folder for good.

### 5. Assumptions

- The platform fires its dead-turn hook for every turn that ends on a failed request, and starts a waking hook registered on it. Measured for a refused connection on 2.1.333. If false for other failures, a wake lost to them is not sent again and the witness's message is the only signal.
- A waking hook that ran two seconds or more is not counted toward the platform's limit, and a start that exits 0 at once is not counted as a wake. The first is measured and read from the program; the second is inferred.
- An agent's end carries the main session's id to the hook. If false, the registration on that event starts no watcher and the other three still do.
- A child left by a hook outlives the hook and the session's process. Measured.
- The person's phone is reached by the send that exists today. A send that cannot go is recorded, as today.
- The 39 test helpers are called by no line. Checked by a scan and by hand; a whole run after the cut is what proves it.
- The count after the removal by wave 55's method matches the release check's reader, as it did for the last release.
- A reused verdict's log is the log of the run it rests on. The landing wrote both.
- A helper the tests call by a built name is rare enough to list where it is defined. One is known, in the lint library.
- The person engaged with the design in the interview: the frame at D4 and the three forks at D5, D6 and D7. No waiver of the interview was asked or given.

## Test design

Every suite runs through the door, one suite a call: `tests/run.sh --only <suite>.test.sh`. A section written `§NAME` exists today; one written `new § NAME` is to be written in the named suite, and the plan's row confirms that suite's fixture is the one that fits. `(rewritten)` marks a section whose present pin the design reverses.

| Requirement | Approach | Criterion | Test type | Test | Fails when |
|---|---|---|---|---|---|
| REQ-1 | the wake line composed from a tick's print | AC-1.1 | unit | `tests/run.sh --only watch.test.sh` §WAKE P2 (rewritten) → a print holding `poker: FILL T3` and `poker: unchanged since … decision=FILL` composes a line opening `bionic watch: FILL T3`; a print holding only the unchanged line composes nothing | `if (unchanged) exit` is put back in `watch_wake_line` (`payload/scripts/lib/patrol.sh:517`), so an act an earlier pass named composes no line |
| REQ-1 | the wake line composed from the list of what is owed | AC-1.2 | unit | `tests/run.sh --only watch.test.sh` §PROMPT P2.b → the owed list holding a landing of T2 and nothing else composes a line opening `bionic watch: LANDED T2`; §WAKE W1.e → a pass names a landing the session's own tick has not yet told, and names it no more once that tick has told it | `LANDED` is left off the list of what is owed, so a landing that readies nothing composes no line |
| REQ-1 | the wake line composed from a tick's print | AC-1.3 | hermetic | `tests/run.sh --only watch.test.sh` §HOOK-QUIET → over a run with an agent out and nothing ready, ten passes give no exit 2 and an empty stderr | the pass wakes on any `decision=` line |
| REQ-2 | the watcher as a hook over a fixture run; a live dead turn | AC-2.1 | hermetic | `tests/run.sh --only watch.test.sh` §HOOK (rewritten) → `hooks/hooks.json` registers `watch.sh` with `asyncRewake` on Stop, StopFailure, SessionStart and SubagentStop, and `watch.sh` given a StopFailure payload over a resting record leaves it `state=watching` with its own live pid | the StopFailure entry is dropped from `hooks/hooks.json` |
| REQ-2 | the watcher as a hook over a fixture run; a live dead turn | AC-2.1 | live | the Step-5 walk, a scratch session bound to a fixture run, its requests sent through a local proxy: stop the proxy, let the loop's wake start a turn that dies, then start the proxy → after the dead turn `ps` shows a `watch.sh` for the session, and the act starts a turn with nothing typed | `watch.sh` is registered on the turn end only, so no watcher is alive after the wake's turn dies and nothing is sent again |
| REQ-2 | the watcher as a hook over a fixture run; a live dead turn | AC-2.2 | hermetic | `tests/run.sh --only watch.test.sh` new § OWED → three watchers in turn over one unchanged run that owes `FILL T3`, the clock stubbed: the first wakes and the record reads `owed=FILL:T3` `owed_n=1`; the second, started inside the gap, makes passes and does not wake; started past one interval it wakes and reads `owed_n=2`; the third wakes only past two intervals | the gap is counted from the watcher's own start, so the second wakes at once; or the key is told once, so it never wakes again |
| REQ-2 | the watcher as a hook over a fixture run; a live dead turn | AC-2.3 | hermetic | `tests/run.sh --only watch.test.sh` new § OWED → a watcher whose first pass finds an act exits 2 no sooner than two seconds after it started | the floor is removed, so the watcher exits 2 inside two seconds |
| REQ-2 | the watcher as a hook over a fixture run; a live dead turn | AC-2.4 | hermetic | `tests/run.sh --only watch.test.sh` new § WITNESS, the send stubbed and the limit set to one second → after a watcher wakes and no watcher claims the record, the stub's log holds one send naming the run and `FILL T3`; a second later it still holds one; in the twin world where a watcher claims the record inside the limit it holds none | the witness is not started, so the log is empty; or it sends at each of its checks, so the log holds two |
| REQ-2 | the watcher as a hook over a fixture run; a live dead turn | AC-2.5 | hermetic | `tests/run.sh --only watch.test.sh` §HOOK-REFUSED (rewritten) → after a pass the tick refuses, the watcher is alive and the record reads `fails=1` | `*) w_rest refused ;;` is put back (`hooks/watch.sh:125`), so the watcher ends with nothing recorded |
| REQ-2 | the watcher as a hook over a fixture run; a live dead turn | AC-2.5 | hermetic | `tests/run.sh --only watch.test.sh` new § HUNG, the tick stubbed to sleep 3 s and the pass limit set to 1 s → a second pass starts inside the limit plus one interval and the record reads `fails=1` | the watchdog's kill is dropped, so the first pass holds the watcher past the limit |
| REQ-2 | the watcher as a hook over a fixture run; a live dead turn | AC-2.6 | hermetic | `tests/run.sh --only doctor-patrol.test.sh` new § LOST → over a record `state=watching pid=<dead>`, one run of `hooks/stop.sh` leaves `state=resting` `why=lost`; `watch.sh` given a SubagentStop payload then leaves `state=watching` with a live pid | the rewrite is removed, so the record of a killed loop still reads watching after a turn end |
| REQ-3 | the wall over a protected repo with a feature-branch tree | AC-3.1 | hermetic | `tests/run.sh --only canonical-sdlc-evidence-gate.test.sh` new § PUSH, the payload's folder the main checkout → `cd <tree> && git push origin feat/x` and `git -C <tree> push` are each admitted | `BIONIC_CWD` is read again in the wall's branch check (`payload/scripts/lib/walls.sh:197-207`), so both are refused |
| REQ-3 | the wall over a protected repo with a feature-branch tree | AC-3.2 | hermetic | `tests/run.sh --only canonical-sdlc-evidence-gate.test.sh` new § PUSH → `git push origin main` from the tree, a bare `git push` in the main checkout, and `git -C <tree> push --force` are each refused | the force check is dropped, or the branch is read from the tree when the command runs in the main checkout |
| REQ-3 | the wall over a protected repo with a feature-branch tree | AC-3.3 | hermetic | `tests/run.sh --only canonical-sdlc-evidence-gate.test.sh` new § PUSH → the command the branch refusal names, run through the wall, is admitted | the refusal names `switch to a feature branch`, a move the same wall refuses |
| REQ-4 | each rule given the command or plan from its field report | AC-4.1 | unit | `tests/run.sh --only landing-line-1.test.sh` new § KEY → the keys of the reported whole command and of one of its halves differ, and a key with no history has no bar | `${c:0:60}` is put back in `_line_gate_key` (`payload/scripts/lib/line.sh:1238-1243`), so the half takes the whole's history |
| REQ-4 | each rule given the command or plan from its field report | AC-4.2 | hermetic | `tests/run.sh --only farm-out-reminder.test.sh` new row → the hook on `D=/tmp && P=$D/x.sh && R=r && bash $P hello` gives no deny | the chain arm classifies raw segments again (`payload/scripts/lib/walls.sh:2638-2659`) |
| REQ-4 | each rule given the command or plan from its field report | AC-4.3 | hermetic | `tests/run.sh --only farm-out-reminder.test.sh` new row → a deny for a command no timeout admits holds no `timeout of at most`; a deny that names a timeout, run again with that timeout, is admitted | the timeout leads the refusal whenever the short-pass reason is empty |
| REQ-4 | each rule given the command or plan from its field report | AC-4.4 | hermetic | `tests/run.sh --only archive.test.sh` new row, a task-scale run whose plan is `plans/<slug>.md` → the close exits 0 and the plan is under the archive by its own name | the archive admits only a plan in a folder (`payload/scripts/lib/archive.sh:91-97`), so the close exits non-zero |
| REQ-4 | each rule given the command or plan from its field report | AC-4.5 | hermetic | `tests/run.sh --only handoff-file.test.sh` new row → the resume line session start prints, run as printed from `/`, exits 0, and the skill page's handoff line names no command of its own | the door prints the path with no directory (`hooks/session-start.sh:206`) |
| REQ-5 | a row's birth over a recorded red and a fourth fix | AC-5.1 | hermetic | `tests/run.sh --only session-poker-4.test.sh` new row → `task-add Tn --born regression:test/a.test.ts` over a recorded red is born with `reason=regression test/a.test.ts` | the `*.test.sh` filter is put back (`hooks/session-poker.sh:322-330`), so the birth is a usage error |
| REQ-5 | a row's birth over a recorded red and a fourth fix | AC-5.2 | hermetic | `tests/run.sh --only session-poker-5.test.sh` RG-2b new row → after the refusal, with a transcript that holds the words, `--ruled '<words>'` is born and the event holds `ruled=`; with the words absent from the transcript it is refused | the typed-words check is skipped, so the row is born on words nobody typed |
| REQ-5 | a row's birth over a recorded red and a fourth fix | AC-5.3 | hermetic | `tests/run.sh --only session-poker-5.test.sh` RG-2b → a fourth fix with no `--ruled` is refused | the fourth-fix loop admits whenever it counts three |
| REQ-6 | the scheduler over an approved plan with one unborn row | AC-6.1 | unit | `tests/run.sh --only units.test.sh` new § UNBORN → `units_ready` omits the added row with no born event, and lists it after one | the filter is removed from the scheduler's input (`payload/scripts/lib/units.sh:741`) |
| REQ-6 | the scheduler over an approved plan with one unborn row | AC-6.2 | unit | `tests/run.sh --only units.test.sh` new § UNBORN → a later row whose deps name the unborn row is ready, and the point after both is not held by it | the filter is applied to the ready list only, so the later row and the point still wait |
| REQ-7 | the send and the repeat over a fixture of asks | AC-7.1 | unit | `tests/run.sh --only notify.test.sh` §RESEND new row → an ask that holds nothing is sent at minute 0 and never again, with no priority raised | the holds clause is dropped from the repeat |
| REQ-7 | the send and the repeat over a fixture of asks | AC-7.2 | hermetic | `tests/run.sh --only notify.test.sh` §ASKS new row → with a born row whose `finding=` names the failed review still open, the turn end sends nothing for `waive:structure`; after the row closes it sends | `ask_waits_on` ignores born rows (`payload/scripts/lib/owed.sh:319-336`) |
| REQ-7 | the send and the repeat over a fixture of asks | AC-7.3 | unit | `tests/run.sh --only notify.test.sh` §RESEND RS1 and RS2 → an ask that holds the release is sent at 0, 30, 45, 55 and 65 minutes and then every 10 | every holds value is read as nothing, so it is sent once |
| REQ-18 | one width function read by the card, the tick and the loop | AC-18.1 | hermetic | `tests/run.sh --only plan-page.test.sh` new § WIDTH → the Step-3 card of a four-row plan prints the longest chain, mean `1.5`, the peak against the room, and the one row that waits on a whole run with its reason | the block prints the peak where the mean belongs, or is not drawn |
| REQ-18 | one width function read by the card, the tick and the loop | AC-18.2 | hermetic | `tests/run.sh --only plan-page.test.sh` new § WIDTH → a plan whose build row waits on a `· point` row with no `· waits-run:` exits 64 and names the row; with the mark it draws | the check is skipped, so the card draws for a wait with no reason |
| REQ-18 | one width function read by the card, the tick and the loop | AC-18.3 | hermetic | `tests/run.sh --only session-poker-5.test.sh` §ORDER new row → with unstarted writer rows, none ready and a gate with room, the tick's line reads a gap above 0 | the fill asks the gate once per ready row only (`payload/scripts/lib/fill.sh:215-229`), so the line reads `gap=0` on an idle machine |
| REQ-18 | one width function read by the card, the tick and the loop | AC-18.4 | hermetic | `tests/run.sh --only watch.test.sh` new § WIDTH → over a run with room, rows waiting and none ready, the first pass composes no `WIDTH` and the second composes `bionic watch: WIDTH` naming the chain, the row that waits only on a whole run and the split candidate | `WIDTH` is left out of the wake kinds (`payload/scripts/lib/patrol.sh:546`), so two intervals pass and nothing is said |
| REQ-18 | one width function read by the card, the tick and the loop | AC-18.5 | hermetic | `tests/run.sh --only watch.test.sh` new § WIDTH → after `width --why '<reason>'` a pass over the unchanged run composes no `WIDTH`; after a landing is recorded the next two passes compose it again | the key is the row ids alone, so the question is not put again after a landing; or the answer is not read, so it is put again over unchanged facts |
| REQ-8 | a landing over a suite that marks each of its runs | AC-8.1 | hermetic | `tests/run.sh --only landing-line-1.test.sh` new § REUSE → a row lands green, its candidate is rebuilt as a new commit of the identical tree, and the suite's marker file holds one line | `_line_proved` asks for the commit again (`payload/scripts/lib/line.sh:2151-2157`), so the marker holds two |
| REQ-8 | a landing over a suite that marks each of its runs | AC-8.2 | hermetic | `tests/run.sh --only landing-line-1.test.sh` new § REUSE → the run's log holds a green verdict at the rebuilt candidate with `reused=<the first commit>`, and `reader.sh <plan> head-proof` lists it | the `reused=` field is not written, so the landing passes on a result the record does not name |
| REQ-8 | a landing over a suite that marks each of its runs | AC-8.3 | hermetic | `tests/run.sh --only landing-line-1.test.sh` new § REUSE → a one-byte change that reddens the suite after its green verdict gives `RED` and publishes nothing; and a writer's green run of the suite on the identical tree, with no verdict of the landing's, leaves the landing to run it | the skip is keyed by the row, so the red lands green; or it reads a run's line, so the landing passes on a writer's run |
| REQ-9 | the tick at a head the gate admits and one it does not | AC-9.1 | hermetic | `tests/run.sh --only session-poker-4.test.sh` §DUE new row → a whole run's proof with a red owed, then a landing whose verdict greens that suite: the tick prints `DUE` before the landing and none after | `proof_whole_text` is read again (`hooks/poker/tick.sh:1563`), so `DUE` prints at a head the gate admits |
| REQ-9 | the tick at a head the gate admits and one it does not | AC-9.2 | hermetic | `tests/run.sh --only session-poker-4.test.sh` §PLANNED → a plan with the whole-run row ready and no proof prints `DUE <row>` | the arm skips an unproved head, so the tick is silent where a run is owed |
| REQ-10 | a landing over a base whose release check refuses | AC-10.1 | hermetic | `tests/run.sh --only door-landing.test.sh` §JUDGE new row → on a base whose check refuses, `ready` is refused `check-failed` and the log holds no verdict for the candidate; the passing twin holds one | the check is called from the publish step only, so the suites run first and verdicts are present |
| REQ-10 | a landing over a base whose release check refuses | AC-10.2 | hermetic | `tests/run.sh --only door-landing.test.sh` §JUDGE new row → the check writes the commit it judged to a file, and after the publish the branch head is that commit | the candidate is published while the check judged the tip |
| REQ-11 | a birth and a start beside a whole run in flight | AC-11.1 | hermetic | `tests/run.sh --only session-poker-4.test.sh` new § VOID → with a whole request open on the checkout, `task-add T9 --born own` for a build row prints `VOID` and `stop-run`; with no request open it prints neither | the call is removed from `task-add`, so the run goes on with the row open and nothing says so |
| REQ-11 | a birth and a start beside a whole run in flight | AC-11.2 | hermetic | `tests/run.sh --only session-poker-4.test.sh` §PLANNED new row → with a build row open, `regression-run --for <row>` prints `REFUSED — rows the regression waits on` and makes no gate request | the open-row rule is deleted (`hooks/poker/proof.sh:1586-1590`), so the run starts |
| REQ-12 | the close's two tools over an entry with written lines | AC-12.1 | hermetic | `tests/run.sh --only landing-line-1.test.sh` §KNOWN (rewritten) → an entry whose known limits hold a written line, with one open deferral: after `known-limits-part <row>` the written line stands, the deferral is added, and a second render changes nothing | `line_entry_part` replaces the section (`payload/scripts/lib/line.sh:654-667`), so the written line is gone |
| REQ-12 | the close's two tools over an entry with written lines | AC-12.2 | hermetic | `tests/run.sh --only release-approval-2.test.sh` new § OWED-CHECKS → with no run recorded the card shows the whole-range check and the declared name `copies` as `not run`; after a recorded run it shows `copies` as run with its result | the fact is dropped from `rr_facts`, so the card draws and says nothing of a check that is owed |
| REQ-13 | the report and the scorecard over a fixture log | AC-13.1 | hermetic | `tests/run.sh --only release-approval-2.test.sh` new § RUNS → a log with two planned whole runs, one `unplanned=` and one stopped, and three proofs, reads `whole runs: 2 planned, 1 unplanned, 1 without a result` | the count reads proofs only, so the stopped run is missing |
| REQ-13 | the report and the scorecard over a fixture log | AC-13.2 | hermetic | `tests/run.sh --only stop.test.sh` new row → with a point row and a build row ready, a free slot and a whole request open on the checkout, the ledger writes `idle=<the build row>`; with no request it writes both | the skip is removed, so a point whose run is in flight adds to the minutes |
| REQ-13 | the report and the scorecard over a fixture log | AC-13.3 | hermetic | `tests/run.sh --only landing-line-1.test.sh` new § REUSE → the landing report of that world shows `reused=1` | the report counts green verdicts with no `reused=`, so it shows 0 |
| REQ-13 | the report and the scorecard over a fixture log | AC-13.4 | hermetic | `tests/run.sh --only release-approval-2.test.sh` new § RUNS → a log whose `room` events show room for four, three rows waiting and one running for 60 minutes reads `narrow 60 min` | narrow minutes are counted only while a row is ready, so the hour adds nothing |
| REQ-14 | the release check's count; the doctor on an old home | AC-14.1 | static | `bash tests/lib/release-check.sh --count <the head of the removal's last landing>` → the third field is at most 1901653 | the callers and table rows are left in, or a row that adds code lands before the removal, so the count is higher |
| REQ-14 | the release check's count; the doctor on an old home | AC-14.2 | static | `bash tests/lib/release-check.sh --count HEAD` at the release head → the third field is at most 1921298 | the release's additions outrun the removal |
| REQ-14 | the release check's count; the doctor on an old home | AC-14.3 | hermetic | `tests/run.sh --only doctor.test.sh` new § PRE row PRE1 → on a home whose startup file holds the retired block, the doctor prints one fix line naming the file and what to run | `detect_pre_plugin` answers no, or the fix line is deleted |
| REQ-14 | the release check's count; the doctor on an old home | AC-14.4 | hermetic | `tests/run.sh --only spawn-worktree.test.sh` Group 9 and mutation 2 → a tree is created and removed, its folder and its entry are gone, and the mutation that drops the link's removal is reported as caught | the link's removal is taken out with the old install's code (`payload/scripts/spawn-worktree.sh:359`) |
| REQ-15 | one behaviour test per gate, in a kept suite's fixture | AC-15.1 | hermetic | `tests/run.sh --only canonical-sdlc-evidence-gate.test.sh` new rows DB1 to DB3 → a table drop in lower case is refused, `delete from t where id=1; delete from t` is refused, and prose holding the word dropped is admitted | the wall reads the command before it is upper-cased; or the split on `;` is dropped; or a bare keyword refuses |
| REQ-15 | one behaviour test per gate, in a kept suite's fixture | AC-15.2 | hermetic | `tests/run.sh --only door-landing.test.sh` new § PAIR-SIZE → a head whose plugin version alone changed exits 1 with `version mismatch`, and a head with 2,000 lines added to a library exits 1 with a size line that reads over | the mismatch arm is deleted (`tests/lib/release-check.sh:102-104`); or the over arm returns 0 |
| REQ-15 | one behaviour test per gate, in a kept suite's fixture | AC-15.3 | hermetic | `tests/run.sh --only dispatch-preflight-3.test.sh` new § APPROVAL → with the plan's approval line removed from the fixture's log, an implementor's dispatch is denied and the line carries `unapproved` | the unapproved finding is deleted (`hooks/dispatch-preflight.sh:526`) |
| REQ-15 | one behaviour test per gate, in a kept suite's fixture | AC-15.4 | hermetic | `tests/run.sh --only doctor.test.sh` new § PRE rows PRE2 and PRE3 → setup of one item writes its block, and removal of it leaves the startup file equal to the saved copy by `cmp -s` | removal leaves the block's separator line, or setup writes a byte outside its markers |
| REQ-16 | the release check over a head with a page edited by hand | AC-16.1 | hermetic | `tests/run.sh --only door-landing.test.sh` new § RENDER → a head where one line is appended to `agents/researcher.md` prints `a generated page differs from its render` | the render check's call, or its fold into the exit code, is removed from `tests/lib/release-check.sh` |
| REQ-17 | the shared helper over a number that is another's | AC-17.1 | unit | `tests/run.sh --only session-sweeper.test.sh` new § OWN-END → `own_end -TERM` on a live process's number with another start time leaves it alive; on its true record it ends it | `own_end` signals on the number alone |
| REQ-19 | the count and the check over heads built for each kind | AC-19.1 | unit | `tests/run.sh --only door-landing.test.sh` new § KINDS → on a head with one shell file each under `tests/`, `tools/` and `payload/`, `release-check.sh --count` prints each file's characters in its own field | the third class is dropped from the count's reader, so the file under `tools/` is counted as code |
| REQ-19 | the count and the check over heads built for each kind | AC-19.2 | hermetic | `tests/run.sh --only plan-page.test.sh` new § SIZE-KINDS → the Step-3 card of a plan whose rows state `tests-adds: 300` and `tests-removes: 100` prints a tests line with `+300 -100` and `net 200` | the Size block sums the code's two tags only, so the card draws with no line for the tests |
| REQ-19 | the count and the check over heads built for each kind | AC-19.3 | hermetic | `tests/run.sh --only door-landing.test.sh` new § KINDS → a head 500 characters of tests above the release's count is refused when the approved plan states no growth, and admitted when it states a net of 500 | the room is not read, so the head inside its approved growth is refused; or the ceiling is not held, so the head over it passes |
| REQ-19 | the count and the check over heads built for each kind | AC-19.4 | hermetic | `tests/run.sh --only door-landing.test.sh` new § KINDS → a head with a function defined under `tests/` that no line calls is refused and the line names it; with one call added it passes | the check's call is removed from the release check |

## Not Doing

The requirements' Not Doing stands as approved. The design adds nothing to it and takes nothing from it: the inbox as a carrier, a second watcher, a scheduler that is a program and the guard on mid-suite signals are rejected above with their reasons.
