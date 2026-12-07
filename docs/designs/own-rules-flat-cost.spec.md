---
governing-skill: agent-skills:spec-driven-development
sdlc-step: 2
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
requirements: specs/epic-23-bionic-tech-debt/wave-57-own-rules-flat-cost.requirements.md
adrs: adrs/epic-23-bionic-tech-debt/adr-103-a-ruling-is-given-once.md · adrs/epic-23-bionic-tech-debt/adr-104-the-judge-holds-no-list.md · adrs/epic-23-bionic-tech-debt/adr-105-only-an-act-wakes.md · adrs/epic-23-bionic-tech-debt/adr-106-one-answer-is-read-twice.md · adrs/epic-23-bionic-tech-debt/adr-107-the-present-is-kept.md
release: 2.7.0
created: 2026-12-03
---

# wave-57-own-rules-flat-cost — bionic 2.7.0: the tool settles its own rules, at a cost that does not grow

## Goal

Ship bionic 2.7.0 in three themes. The tool settles its own rules: a budget, an approval and a landing's contract are ruled once, nothing the tool could answer itself is put to the person mid-run, and an idle session prints nothing. The tool says what it decided: a card, an agent's record and the close's own tools agree with the gate and work in the order a release needs them. Cost does not grow: what a command costs is the same on a long run as on a short one, a hook holds its deadline on a slowed machine, and no suite waits on a clock.

## Context and Problem

The 17 requirements and their criteria are in the requirements page this spec's `requirements:` line names, approved at Step 1 and amended twice at Step 2 (AC-3.3 on the person's D2, AC-2.4 by the orchestrator; both stated in its Context). This page is the design that answers them.

What the design rests on, each read from the code at 513ea7a2 or measured on it:

- None of wave 56's six mid-run stops was an ask the tool opened. Each was a refusal (the release check, the time bar, the one-reader check) that the orchestrator then turned into a decision. A register of rulings that is consulted only where an ask opens would have caught none of them (record/wave-57-own-rules-flat-cost/design-rulings.md §A).
- A status tick reads the run's whole log about 53 times. Program starts are flat across a log six times longer and are 21 to 25 % of the time. The copy 2.4.0 keeps is three fifths of the log and is printed into a fresh program 18 to 62 times a command (record/wave-57-own-rules-flat-cost/research-cost.md §1 to §3).
- The commit wall's deadline is a trap the shell runs only after its current program ends, so one slow child carries the refusal past the host's limit: 20.66 s against 14 (record/wave-57-own-rules-flat-cost/design-loop.md §C).
- The release card works out rows, the release check and the whole run a second time beside the gate's answer it already holds, and all three card defects sit in that second working-out (record/wave-57-own-rules-flat-cost/design-cards-close.md §A).

## Design

The form is this section, the wave default. The frame was approved as the run's D1. The views touched are the run's log and its readers, the watcher, the two hooks, the cards and the close's tools; the dispatch wall, the worktree line's merge and the brief's shape are read and not changed.

### 1. Domain model

- **A ruling given in advance.** The person's answer to a question the run has not met yet. Two kinds: a budget's rule for an overrun, given on the plan card, and a standing approval, given in reply to an ask that states its scope. Invariants: it exists only on words the person typed in reply to something put to them; it is read from the run's log and the approved plan text, never from the live plan; every use is a line in the log; it never answers one of the seven acts of AC-2.4; it ends with the run.
- **A budget.** A count the run is held to (the four size counts, unplanned whole runs, the landing's time bar), with an amount and a rule for going over. Invariants: a budget with no rule does not draw on the plan card; inside the rule a landing lands and the log records the number; past the rule it is refused and one ask is open for that budget at a time.
- **A landing contract.** The entries a row's landing runs. Invariants: it is changed only by one verb, each change is one line in the log, and `ready` runs the latest.
- **A kind of log line.** A name the tree declares in plain words. Invariants: a writer of an undeclared kind is refused at run time and at the release check; the judge reads the judged commit's declaration as data and runs none of its code.
- **A wake.** One line that starts a turn. Invariants: it names an act that moves the run; its key is the act and the facts it rests on; a wake a turn took is not sent again on the same key; a wake whose turn died is sent again; an act taken and left owed past the limit reaches the phone once.
- **A late hook.** A hook that ran out of its time. Invariants: it is a state of its own, with its own line and exit, never read as a refusal; a turn end that is late ends the turn; a commit wall that is late refuses inside the host's limit; a commit no judgment covers is recorded as unjudged and the next gate names it.
- **An agent.** Who was dispatched, to answer what, writing which files. Invariants: identity is the `dispatch` line in the run's log and survives the session; liveness is the roster's and belongs to one session; a dispatch refused at its brief is no agent to any reader.
- **What is owed at the release.** The gate's own answer. Invariants: the card prints that set and computes none of its own; the card's own question is not a member of it.
- **The proof that stands for a head.** Invariants: one rule answers it for the scorecard, the reviews' cover and the pull request's testing line; a whole run that passed is never called red.
- **The host account.** The account every host write goes out as. Invariants: one function makes every host call; when the project names an account and it cannot be used, nothing is written.
- **The present.** What is true now in a run: one entry per row, agent, open ask and standing ruling. Invariants: its size follows the plan, not the log; it records the offset it was read to; one reader builds it and no other code opens the log; deleted, it is rebuilt from the log and every answer is the same.
- **A reply.** The person's answer to a card. Invariants: checked whole, then written once and sealed once, or not at all.
- **A wait in a suite.** Invariants: it ends on the event under test; a fixed pause before an assertion and an assertion that is a timed-out poll are refused by the lint.

### 2. Component boundaries and interfaces

`lib/log.sh` owns the log's kinds and its one write. A new module beside it owns the present: it reads the log from the kept offset, folds the new lines in, and answers every reader question from the kept state. `reader.sh`, the tick, the cards, the situation report and the two hooks ask it and stop opening the log. `lib/owed.sh` stays the one place an ask opens and gains the standing register's reader. One `budget_rule` reader serves every budget's refusal site. `lib/patrol.sh` owns the wake's key and the taken stamp; `hooks/watch.sh` only carries it. `lib/proof.sh` owns the rule for which proof stands for a head. `lib/line.sh` owns `publish_gh`. `tests/lib/lint.sh` owns the clock lint.

Decisions. D1 to D4 are the person's rulings in the run's log; the rest are the orchestrator's, each open to the person at this card.

- **D1 — The frame holds** Five mechanisms answer the 17 requirements: one register of rulings given in advance, identity in the log, only an act wakes, one answer read by the gate and the card, and a kept reading of the log; ruled "D1: 1". (D1; REQ-1, REQ-8, REQ-9, REQ-12, REQ-17)
- **D2 — The time bar is a budget** The landing's time bar is a budget like the others: its amount and its rule for an overrun are set on the plan card, and a miss inside the rule lands with its number; ruled "D2: 1". (D2; REQ-1, REQ-3)
- **D3 — The judge holds no list** The pinned judge carries no list of log kinds. It reads the judged commit's declaration as plain words under a strict grammar, runs none of that commit's code, and refuses when it cannot read it; the rule itself stays pinned; ruled "D3: 1" after the person asked for the design from first principles. (D3; REQ-5)
- **D4 — The present is kept** A command learns the present from a kept state and the log's new lines, never by reading the history again, and the one reader that builds it stays in the shell; ruled "D4: 1" after the person asked for the design from first principles. A faster language later replaces that one reader and nothing else. (D4; REQ-12, REQ-13, REQ-14)
- **D5 — One register, two readers** Rulings given in advance are one register in the run's log, read at two places: each budget's refusal site and the one place every ask opens. The first is one `budget_rule` reader and the second is `owed_open`. A register read only where an ask opens would have met none of wave 56's stops. (D5; REQ-1, REQ-2)
- **D6 — A rule is read as approved** A budget's amount and rule are read from the plan text the person approved, which the approval's line binds, and never from the live plan. The size ceiling's read of the live plan is the defect this removes. (D6; REQ-1)
- **D7 — Standing answers a put ask** A standing approval is recorded only as the person's reply to an ask whose text states the kind it will cover, so words alone never become one. It is lifted by a verb on typed words, and reported on the situation report and the release card with its uses. It rides the `approval` kind; the name `standing` already means a suite left red. (D7; REQ-2)
- **D8 — The bar keys cost by content** Each cost sample is kept with the suite file's content key. A suite the row does not edit never refuses it. An edited suite is over the bar only when its samples at the row's content are over and the accepted content's are not, and that is an overrun under D2's rule. (D8; REQ-3)
- **D9 — Landing suites change by verb** One verb adds, removes or replaces a started row's landing entries, for a suite and for a command alike. It is `amend --lands+`, `--lands-` and `--lands old=new,new`, written as a successor roster row that `ready` already reads and one `hand` line naming row, entries and reason. (D9; REQ-4)
- **D10 — Only an act wakes** A wake's key is the act and its facts. The watcher that starts at a turn's end stamps that end, and a key woken before the stamp is taken: it is not sent again until a fact moves. A dead turn stamps nothing, so its wake is sent again, as 2.6.0 built. Six kinds gain the fact they lack. A hold composes no line. (D10; REQ-17, REQ-6)
- **D11 — A quiet agent is an act** An agent silent past its cadence wakes the session: the act is to answer or stop it. Read as a hold it would silence the stall issue 81 reported. A taken act left owed past the limit phones once; with no channel declared, setup says so once. (D11; REQ-17, REQ-9)
- **D12 — A late turn end is a fact** A turn end past its deadline exits clean and silent every time and writes one line that is not a refusal. The line is `hand what=turn-end-unjudged`. The refusal, its counter and the every-other pass go. What it did not judge is already owed by the loop's next pass. (D12; REQ-7)
- **D13 — The wall answers in time** The commit wall's body runs as a background group the parent waits on, with the deadline armed before the first read, so the parent refuses at the deadline whatever a child is doing: 1.05 s against 5.09 s in the probe. A commit the host ran past a cut wall is recorded as unjudged by its tool-use id, and `ready` and the next wall refuse while one stands. (D13; REQ-14)
- **D14 — Identity lives in the log** The log's dispatch line gains what the reviewer lookup, the sweeper and the tick need, and those three readers ask the log. The roster keeps liveness only. A refused dispatch is cancelled in the log and counted by nobody. (D14; REQ-9)
- **D15 — The card prints the gate** The release card's owed set is the set the gate already hands it. Rows are only drawn from the matrix. A waived row's state is fixed where the matrix reads it. The card's own question is not counted as owed, so the card is clear exactly when the checked advance would advance. (D15; REQ-8)
- **D16 — One rule names the proof** One rule in the proof library says which proof stands for a head: the latest whose commit the head descends from with only landings between. The scorecard, the reviews' cover and the pull request's testing line read it. (D16; REQ-8, REQ-10)
- **D17 — Publish owns the account** One function makes every call to the host that publishing makes. It is `publish_gh`. When the project's config names a host account, it asks gh for that account's token and passes it to each call and to the push; when that fails, nothing is written. With none named, it behaves as today. (D17; REQ-10, REQ-11)
- **D18 — Outside fixes land credited** Pull request 74's two fixes are written against today's code with its author credited on the commits. Its draft option is not built. The draft is closed with a note when 2.7.0 is out. (D18; REQ-11)
- **D19 — One reply is one write** A reply is checked whole first, its lines are composed in one process and appended in one write with one seal, or nothing is written. It reads the plain word `approved` as the card's approval. (D19; REQ-15, REQ-10)
- **D20 — A suite waits on an event** A lint refuses a fixed pause before an assertion and a negated poll, and one case runs it over every suite. Each of the 38 sites moves onto the event the code under test already makes; two need one mark added to the product. (D20; REQ-16)
- **D21 — The kept state is disposable** The kept state is fresh when its offset and the log's size agree and the lines at its edge match; otherwise it is rebuilt from the log. Correctness never rests on it. The log's whole comparison against its sealed copy moves from every read to the rebuild and the session's start. (D21; REQ-12, REQ-14)

### Approach

The log kinds come first (D3), alone. Once that row has landed, the judge is moved to it once, and that move is put to the person on the plan card as a planned act, so it is not a mid-run stop. Until it has moved, every mechanism rides a kind the judge already knows (`approval`, `hand`, keys on `dispatch`); the overrun line is the first new kind and is the live proof of REQ-5.

Themes 1 and 2 follow, and on any file theme 3 also touches they land first, on the epic's D3: the facts the wake key gains at the tick's sites, the width key, the tick's naming of a row no roster holds, and the wall's new structure all sit on paths theme 3 then rebuilds, so theme 3 rebuilds them once, in their final shape.

Theme 3 builds the kept state as one module behind the reader's present interface, then moves one command at a time onto it, each with its count ceiling and its flat-cost case, so a miss is one command's and is seen at its own landing. The hooks move last, after the wall's restructure.

The suites' clock rewrites touch tests only and run beside everything else. PR 74's fixes wait for `publish_gh`.

### Risks

- Credentials. D17 has the tool ask gh for a named account's token at publish time and hand it to the push and the host calls of that one process; it stores nothing. Whether git's push takes it over the keychain's credential is not verified: if not, the push is refused when the accounts differ and you switch by hand as today. This changes how the tool touches credentials, so it is yours to refuse.
- What each command no longer checks. Today every read compares the whole log with its sealed copy. Under D21 a command checks the new lines and the edge of what it read before, so a same-size rewrite inside the already-read part is caught at the session's start and at a rebuild, not by the next command. Keeping the whole check on every command keeps one cost that grows with the run, about a millisecond a megabyte.
- Size. 2.7.0 starts with no room in any of the four size counts. The design reads as about 20,000 to 25,000 characters of code and 40,000 to 45,000 of tests added, net of what it deletes, all estimates. The plan card states the numbers per row; if that is more code than you want in one release, theme 2's close fixes can be cut without touching the other themes.
- The time targets. With the present kept in the shell, the estimate is that resume and the situation report meet their targets and the tick (about 4.0 s) and the release card (about 5.4 s) stay over 3 s. These steer and are reported; the gates are the counts and the flat cost.
- A wake taken by a busy turn. If the host delivers a wake into a turn already running, that turn's end marks it taken although nothing acted on it, and it stays quiet until the phone limit. Not verified on the host; the row tests it first and falls back to reading the transcript for the wake's line.
- A quiet agent wakes the session (D11). That is the one wake that can repeat while nothing has landed: once for each agent that goes quiet, not at each gap.
- Theme 1 does not govern this run. It is driven by 2.6.0, so its budgets bind as they did in wave 56. The plan card sets them from measured history to hold the stops to five.
- The five decision records the card lists are written at Step 7, not now.

### ADR pointers

- `adrs/epic-23-bionic-tech-debt/adr-103-a-ruling-is-given-once.md` (D2; D5; D6; D7; D8; D9; REQ-1, REQ-2, REQ-3, REQ-4): written at Step 7. It extends ADR-102.
- `adrs/epic-23-bionic-tech-debt/adr-104-the-judge-holds-no-list.md` (D3; REQ-5): written at Step 7.
- `adrs/epic-23-bionic-tech-debt/adr-105-only-an-act-wakes.md` (D10; D11; D12; D13; REQ-6, REQ-7, REQ-14, REQ-17): written at Step 7. It amends ADR-098 and ADR-095.
- `adrs/epic-23-bionic-tech-debt/adr-106-one-answer-is-read-twice.md` (D14; D15; D16; D17; D18; D19; REQ-8, REQ-9, REQ-10, REQ-11, REQ-15): written at Step 7.
- `adrs/epic-23-bionic-tech-debt/adr-107-the-present-is-kept.md` (D4; D20; D21; REQ-12, REQ-13, REQ-14, REQ-16): written at Step 7. It supersedes ADR-091's kept fold.

### 3. Ownership table

One row per concept rendered at more than one surface.

| concept | owning module (SSoT) | reuses | rendering surfaces | agreement test |
|---|---|---|---|---|
| a budget's amount and rule | one `budget_rule` reader over the approved plan text | the approval line that binds the plan's bytes; `approval key=size-room` | the plan card, each budget's refusal, the overrun line, the release card | plan-page.test.sh new § RULE with door-landing.test.sh new § OVERRUN: the card's rule and the landing's verdict on one plan agree |
| a standing approval and its uses | the register's reader in `lib/owed.sh` | `owed_open`, `said_check`, the `approval` kind | the ask's answer, the situation report, the release card | reader.test.sh new § USES: the uses the log holds equal the uses both surfaces list |
| a suite's cost | the gate's cost store, keyed by content | the store as it stands (`~/.claude/bionic/gate/cost`) | the landing's bar, the brief's bar | landing-line-1.test.sh tl5: the brief and the landing read one verdict for one row |
| a row's landing entries | the latest roster row's `lands_on=` | `amend`'s `--suites=` block | `ready`, the brief, the situation report | landing-line-1.test.sh new § LANDS: what `ready` runs equals what the verb printed |
| the kinds of log line | the declaration in `lib/log.sh` | `log_append`'s run-time refusal | the writer's refusal, the judge's check | landing-line-2.test.sh OR-N1: a kind the tree declares passes both |
| a wake's key | `lib/patrol.sh` `watch_wake_line` and `watch_owed` | the tick's lines and `tick_owe` | the wake, the watch record's `owed=`, the phone, the width answer | watch.test.sh §OWED OW14: the key woken and the key recorded are one string |
| a late hook | one late exit and one `hand` line in `lib/stop.sh` and `bash-walls.sh` | `ev=hand what=` | the log, the release card's count, the suites' late helper | hook-timeout.test.sh DL-6: the run and the suite read one late hook the same way |
| an agent's identity | the `dispatch` line in the run's log | `cancel of=dispatch` | `proof-add review`, the sweeper, the tick | session-poker-3.test.sh R-RESTART with session-sweeper.test.sh: one dispatch read by all three after a restart |
| what is owed at the release | the gate (`judge 6 7 8`) | the card's own `settles:` parse | the release card, the checked advance | release-approval-2.test.sh new § AGREE: the card's items equal the gate's on three fixtures |
| the proof that stands for a head | one range rule in `lib/proof.sh` | `_proof_past_f`'s walk | the scorecard, the reviews' cover, `pr-facts` | proof-at-head.test.sh new § GREEN-AT: all three name one proof for one head |
| the host account | `publish_gh` in `lib/line.sh` | none fits: every `gh` call is made bare today | the push, the pull request's create, list and edit | pr-route.test.sh new § ACCOUNT: every call the stand-in host logs carries one account |
| the present | the new kept-state module | the reader's question interface; ADR-091's count harness | the tick, the cards, resume, the situation report, both hooks | reader.test.sh new § FLAT F3: answers from the kept state equal answers from a rebuild |

### 4. Rejected alternatives

- **A register read only where an ask opens.** The frame's first shape. It never sees a refusal, and all six of wave 56's stops were refusals.
- **The time bar reading only whether the row edits the suite.** It meets two of REQ-3's criteria and still refuses a row that edits one comment in a slow suite, which is time the row did not add. Kept as the test in front of D8's content key.
- **A rule about a quiet machine for the bar.** The 1,257 seconds that refused a suite came from a machine that was slow and not loaded.
- **The landing contract read from the log.** The cleaner end state, and REQ-9's direction. It costs about two and a half times the verb, and until the brief is also read from the log it is two stores of one contract. Left for the wave that moves the brief.
- **The judge sourcing the judged commit's library.** It runs the judged commit's code inside the judge. D3 reads words.
- **A new kind of log line for each mechanism.** Each would wait on the judge's move; existing kinds carry them.
- **The roster as a view of the log.** The roster carries liveness that belongs to one session and should not be in the log.
- **A positive record of what each judgment covers,** as the backstop for an unjudged commit. It would refuse the line's own merge commits. The record of unjudged commits is smaller and exact.
- **A turn end that keeps refusing when late.** It is not a gate on an act that cannot be undone, and at 2.6.0 it costs a model turn every other end on a slowed machine.
- **The same wake sent again at a doubling gap.** What 2.6.0 built, and what the person asked to be rid of. It stays only for a wake whose turn died.
- **Five separate fixes for the close.** Three of the five have one cause, no rule for which proof stands for a head, and two share the host call.
- **Leaving the shell now.** Ruled out by D4: a faster language that still re-read the history would still grow, and D4 leaves one reader a language could later replace.
- **Cutting the worst repeats only.** The cost would still grow with the run, which AC-12.2 refuses.
- **Controlled clocks for all 38 waits.** That fits about four. The others wait on a process the test cannot see, and the right wait is the event that process already makes.
- **The host account read from the remote's owner.** An owner can be an organisation, which is not an account anything can write as.

### 5. Assumptions

- A turn's end always starts the watcher, so the stamp exists whenever a turn followed a wake. If the host can end a turn without it, a taken wake is sent again, which is 2.6.0's behaviour and safe.
- The host cuts a hook by its exit, not by waiting for every child's output to close. If it waits on output, a child outside the killed group could hold the wall's answer past the limit; the probe showed none for a child inside the group.
- The log is only ever appended to by the tool's one write. A rewrite in place is damage, found at the session's start and at a rebuild (see Risks).
- The plan card's approval binds the plan's bytes, so "the plan as approved" can be read back. Read from the code; the row confirms it first.
- gh can hand out a named account's token without changing its active account. Read from gh's help, not run here.
- The person's project config is not tracked by git, so a host account named there is per machine, which is where an account's credential lives.
- The counts at 2.6.0 that REQ-13 halves are the ones research-cost.md §1 holds, measured at 513ea7a2.
- The interview was held: the frame and three forks were put to the person and ruled (D1 to D4). Nothing was waived.

## Test design

Every suite runs through the door, one suite a call: `tests/run.sh --only <suite>.test.sh`. A section written `§NAME` exists today; one written `new § NAME` is to be written in the named suite, and the plan's row confirms that suite's fixture is the one that fits. `(rewritten)` marks a section whose present pin the design reverses.

| Requirement | Approach | Criterion | Test type | Test | Fails when |
|---|---|---|---|---|---|
| REQ-1 | a fixture plan with a budget and rule: card, landing | AC-1.1 | hermetic | `tests/run.sh --only plan-page.test.sh` new § RULE → the card draws one line per budget with its rule; for a plan stating a budget and no rule it exits non-zero naming the budget | the rule check is dropped from the card's budget reader, so a budget with no rule draws |
| REQ-1 | a fixture plan with a budget and rule: card, landing | AC-1.2 | hermetic | `tests/run.sh --only door-landing.test.sh` new § OVERRUN OV1 → a landing past the budget and inside the rule exits 0, the log gains one overrun line holding budget, number and row, and no ask opens | `budget_rule` answers "past" for any count over the amount, so the row is refused |
| REQ-1 | a fixture plan with a budget and rule: card, landing | AC-1.3 | hermetic | `tests/run.sh --only door-landing.test.sh` new § OVERRUN OV2 → past the rule the landing is refused, the head is unchanged, one ask names budget, number and rule; a second refused landing opens none | the refusal opens its ask without looking for the open one |
| REQ-1 | a fixture plan with a budget and rule: card, landing | AC-1.4 | hermetic | `tests/run.sh --only release-approval-2.test.sh` new § OVERRUNS → the card lists each overrun line of the log with budget, number and row | the card reads overruns from the plan's text, so one in the log is absent |
| REQ-2 | a standing approval given, used, refused and lifted | AC-2.1 | hermetic | `tests/run.sh --only session-poker-5.test.sh` new § STANDING-APPROVAL SA1 → given in reply to a put ask on words a prompt holds, it records; on words no prompt holds it is refused; an earlier message that matches a later ask records nothing | the verb's `said_check` call is removed |
| REQ-2 | a standing approval given, used, refused and lifted | AC-2.2 | hermetic | `tests/run.sh --only session-poker-3.test.sh` new § COVERED → an ask of the covered kind is answered at `owed_open` and no notice is sent; an ask of another kind is put | the coverage test matches by prefix, so a kind that only starts the same is answered |
| REQ-2 | a standing approval given, used, refused and lifted | AC-2.3 | hermetic | `tests/run.sh --only reader.test.sh` new § USES → each use is one line naming the approval and its date, and the situation report and the release card list the approval with those uses | the use line is not appended when an ask is answered |
| REQ-2 | a standing approval given, used, refused and lifted | AC-2.4 | unit | `tests/run.sh --only session-poker-5.test.sh` new § STANDING-APPROVAL SA4 → for each of the seven acts, a standing approval naming it is refused at the giving and the ask is put; SA6 → a standing approval of `approval:*` answers a deploy ask and never `approve:release`, whose ask is put unsent | `approve:release` is taken off the never-covered list |
| REQ-2 | a standing approval given, used, refused and lifted | AC-2.5 | hermetic | `tests/run.sh --only session-poker-5.test.sh` new § STANDING-APPROVAL SA5 → after the lift an ask of its kind is put; one given in a closed run answers nothing in the next | the register's reader reads every run's log |
| REQ-3 | the bar judged over costs seeded per content key | AC-3.1 | hermetic | `tests/run.sh --only landing-line-1.test.sh` tl1 (rewritten) → a row lands whose unedited suite is recorded at 700 s | the edit test is removed from `_line_too_long` |
| REQ-3 | the bar judged over costs seeded per content key | AC-3.2 | hermetic | `tests/run.sh --only landing-line-1.test.sh` new tl5 → three slow runs take an unchanged suite's stored cost to 1,257 s and the row still lands | the bar reads the store's samples without the content key |
| REQ-3 | the bar judged over costs seeded per content key | AC-3.3 | hermetic | `tests/run.sh --only landing-line-1.test.sh` new tl6, tl7 → an edit taking a suite from 400 s to 700 s lands with an overrun line inside the rule; past the rule it is refused and the refusal names `amend --lands` | the over-bar edited suite lands with no line, or the refusal names no verb |
| REQ-4 | the verb on a started row, then its next ready | AC-4.1 | hermetic | `tests/run.sh --only session-poker-6.test.sh` §AMEND-NARROW new AL1 to AL6 → add, remove and replace each succeed for a suite entry and for a command entry | a command entry is refused as not a suite file |
| REQ-4 | the verb on a started row, then its next ready | AC-4.2 | hermetic | `tests/run.sh --only landing-line-1.test.sh` new § LANDS → `ready` runs the changed set with the same writer and tree | `ready` reads `lands_on=` from the first roster row |
| REQ-4 | the verb on a started row, then its next ready | AC-4.3 | hermetic | `tests/run.sh --only session-poker-6.test.sh` new AL7 → each change is one `hand` line naming row, entries and reason | the verb writes the roster row and no line |
| REQ-5 | the check under a judge whose own copy lacks the kind | AC-5.1 | hermetic | `tests/run.sh --only landing-line-2.test.sh` new § KINDS k1 → a head that declares a new kind and writes it passes | the check sources the judge's own `lib/log.sh` again |
| REQ-5 | the check under a judge whose own copy lacks the kind | AC-5.2 | hermetic | `tests/run.sh --only landing-line-2.test.sh` new § KINDS k2, k3 → a head writing an undeclared kind is refused by name; a declaration the grammar cannot read is refused | the parse accepts any line shape, so an unreadable declaration passes |
| REQ-6 | a pass after the width answer, on a live row | AC-6.1 | hermetic | `tests/run.sh --only watch.test.sh` §WIDTH new WD6 → after `width --why` the next pass over the same facts names no WIDTH | the verb computes its key apart from the pass's |
| REQ-6 | a pass after the width answer, on a live row | AC-6.2 | hermetic | `tests/run.sh --only watch.test.sh` §WIDTH new WD7 → after a landing or a change in the waiting rows, WIDTH is named again; WD9 → after a waiting row's wait moves, with no row added and none landed, WIDTH is named again; WD8 → after a change of the room alone (the free memory, then the load) the answer stands and WIDTH is not named | the key drops the landings; the key drops the waits (WD9); the key takes the free memory |
| REQ-7 | the turn end made late on purpose, several times | AC-7.1 | hermetic | `tests/run.sh --only hook-timeout.test.sh` §TURN-END TE-1 to TE-3 (rewritten) → three late ends in a row each exit 0 with nothing on either stream | the every-other counter is put back |
| REQ-7 | the turn end made late on purpose, several times | AC-7.2 | hermetic | `tests/run.sh --only hook-timeout.test.sh` §TURN-END TE-4 (rewritten) → each late end leaves one `hand what=turn-end-unjudged` line and no line of a refusal's kind | the late end writes a refusal's line, or none |
| REQ-7 | the turn end made late on purpose, several times | AC-7.3 | hermetic | `tests/run.sh --only watch.test.sh` new § LATE → a fill owed at a late end is named by the next pass's wake | the pass skips its duties after an unjudged end |
| REQ-7 | the turn end made late on purpose, several times | AC-7.4 | hermetic | `tests/run.sh --only release-approval-2.test.sh` new § LATE-ENDS → a run with three late ends shows one line with the count 3; a run with none shows no line | the card prints a line for each |
| REQ-17 | each tick kind as act or hold, then the taken stamp | AC-17.1 | human | the walk: a bound run waiting only on an agent at work, the session left idle 45 minutes with the platform's recap off → no new line in the terminal, and the watch record shows the passes ran | a hold composes a wake line, as `MERGED - rows out` does at 2.6.0 |
| REQ-17 | each tick kind as act or hold, then the taken stamp | AC-17.2 | unit | `tests/run.sh --only watch.test.sh` §WAKE new P-KINDS → each act kind composes one line naming its act; each hold kind composes none | a hold kind is added to the acts |
| REQ-17 | each tick kind as act or hold, then the taken stamp | AC-17.3 | hermetic | `tests/run.sh --only watch.test.sh` §OWED OW3, OW5 (rewritten), new OW14 → after a turn's end follows the wake, the same key wakes nothing at any gap; a second return of the row wakes; a dead turn's wake is sent again | `watch_owed` ignores the stamp and the doubling gap is back |
| REQ-17 | each tick kind as act or hold, then the taken stamp | AC-17.4 | hermetic | `tests/run.sh --only watch.test.sh` §WITNESS new W-ONCE → an act taken and owed past the limit sends the stand-in channel one message and prints nothing | the phone is told at each gap, or never |
| REQ-8 | the card and the gate on one fixture, sets compared | AC-8.1 | hermetic | `tests/run.sh --only release-approval-2.test.sh` new § AGREE A1 → a waived criterion is drawn waived | `matrix_row_awaits` reads a waived row as awaiting |
| REQ-8 | the card and the gate on one fixture, sets compared | AC-8.2 | hermetic | `tests/run.sh --only session-poker-6.test.sh` new § CHECK-MOVED → after `check-from` a passed check is drawn passed | the card matches the check's proof by the judge's exact commit |
| REQ-8 | the card and the gate on one fixture, sets compared | AC-8.3 | hermetic | `tests/run.sh --only proof-at-head.test.sh` new § GREEN-AT → a green whole run and one landing after it print green at its commit and "1 landing since"; the word red is absent | a proof not at the head is drawn red |
| REQ-8 | the card and the gate on one fixture, sets compared | AC-8.4 | hermetic | `tests/run.sh --only release-approval-2.test.sh` new § AGREE A2 to A4 → on a clear run, a run owing one item and a run the gate refuses, the card's items equal the gate's and `current 8 --check` advances exactly when the set is empty | the card works the rows out again beside the gate's answer |
| REQ-9 | an empty roster over a log that holds the dispatch | AC-9.1 | hermetic | `tests/run.sh --only session-poker-3.test.sh` §56 new R-RESTART → `proof-add review` registers a review whose reviewer only the log names | the reviewer lookup reads the roster alone |
| REQ-9 | an empty roster over a log that holds the dispatch | AC-9.2 | hermetic | `tests/run.sh --only session-sweeper.test.sh` Section 5 new case → after a dispatch refused at its brief, a turn end and a pass name nothing for it; `tests/run.sh --only landing-gate.test.sh` Section 8 8d → the Stop hook itself, over a launching row and a refused row, ends the turn with nothing printed and no landing-swept marker | the sweeper's latest rows count a refused row |
| REQ-9 | an empty roster over a log that holds the dispatch | AC-9.3 | hermetic | `tests/run.sh --only session-poker-5.test.sh` new § ACTIVE → a row active in the log, on no roster, its agent gone, is named by the pass | the tick reads this session's roster only and reads the run as quiet |
| REQ-10 | each close tool in the order a release meets it | AC-10.1 | hermetic | `tests/run.sh --only session-poker-5.test.sh` new § LIMITS-FIRST → the Known limits part renders with no release entry on the branch, and the entry then lands holding it | the render requires the entry |
| REQ-10 | each close tool in the order a release meets it | AC-10.2 | hermetic | `tests/run.sh --only door-landing.test.sh` new § COVER-RANGE → with a commit made between the documentation landing and a green check, every release commit since the last review holds the reviews' cover | the cover matches the proof's exact commit |
| REQ-10 | each close tool in the order a release meets it | AC-10.3 | hermetic | `tests/run.sh --only pr-route.test.sh` new § ACCOUNT → every write the stand-in host logs carries the named account's token; when the token cannot be had, `publish` refuses before the push | one host call is made outside `publish_gh` |
| REQ-10 | each close tool in the order a release meets it | AC-10.4 | hermetic | `tests/run.sh --only session-poker-6.test.sh` new § REPLY RP1 → the word `approved` in reply to the release card is recorded as its approval | `reply` accepts only numbered answers |
| REQ-10 | each close tool in the order a release meets it | AC-10.5 | hermetic | `tests/run.sh --only pr-route.test.sh` §BODY new BD-HEAD → the testing line names the whole run at the head, or says none is recorded; an older commit's run is not printed as the release's | `pr-facts` keeps the last block it saw |
| REQ-11 | pull request 74 own cases, on the code as it is now | AC-11.1 | hermetic | `tests/run.sh --only session-poker-4.test.sh` §WALK new case → `proof-add walk` with an id holding a space registers one criterion | the id is split into words |
| REQ-11 | pull request 74 own cases, on the code as it is now | AC-11.2 | hermetic | `tests/run.sh --only pr-route.test.sh` §OPEN new OP-ADOPT → with a pull request open for the branch, `publish` creates none and prints the open one | the look for an open one is removed |
| REQ-12 | each timed command counted at two fixture lengths | AC-12.1 | hermetic | `tests/run.sh --only flat.test.sh` new § FLAT F1 → each command starts the same number of programs on about 11,700 lines as on about 1,500 | a program is started once for each line of the log |
| REQ-12 | each timed command counted at two fixture lengths | AC-12.2 | hermetic | `tests/run.sh --only flat.test.sh` new § FLAT F2, F3 → with the state kept, each command reads no more of the log than the lines added plus a fixed bound; a rebuild gives the same answers | a reader opens the log itself, or freshness is a checksum of the whole file |
| REQ-12 | each timed command counted at two fixture lengths | AC-12.3 | live | `tools/speed.sh count <cmd>` and `tools/speed.sh time <cmd> 3` on this machine at both lengths → one line a command holding its starts, the time they cost and the shell's own time | the tool prints only the whole time |
| REQ-13 | a ceiling per timed command at half its 2.6.0 count | AC-13.1 | hermetic | `tests/run.sh --only flat.test.sh` new § CEILING → each command's count on the 100-row fixture is at most its ceiling, and the ceilings equal half the 2.6.0 counts the record holds | the suite takes its ceiling from the live count |
| REQ-14 | both hooks against slow seams and the longest fixture | AC-14.1 | hermetic | `tests/run.sh --only flat.test.sh` new § BUDGET → on the longest fixture each hook's starts times 15 ms plus its own work is at most half its deadline | a hook folds the log four times, as the turn end does at 2.6.0 |
| REQ-14 | both hooks against slow seams and the longest fixture | AC-14.2 | hermetic | `tests/run.sh --only hook-timeout.test.sh` §DEADLINE new DL-5 → with one child held 5 s past the deadline the wall has refused for lateness inside the host's limit | the body runs in the foreground, so the deadline waits for the child |
| REQ-14 | both hooks against slow seams and the longest fixture | AC-14.3 | hermetic | `tests/run.sh --only canonical-sdlc-evidence-gate.test.sh` new § UNJUDGED → a commit made past a cut wall is recorded unjudged and `ready` refuses naming it; a judged commit is not named | the recorder writes no record, or `ready` does not read it |
| REQ-14 | both hooks against slow seams and the longest fixture | AC-14.4 | hermetic | `tests/run.sh --only hook-timeout.test.sh` §DEADLINE new DL-6 → a late hook's line and exit differ from a refusal's, and the suites' helper reads it as late | the late exit shares the refusal's code and line |
| REQ-15 | one reply counted at two sizes | AC-15.1 | hermetic | `tests/run.sh --only session-poker-6.test.sh` new § REPLY RP2, RP2b → replies answering 2 and 20 decisions each make one append and one seal, and the run's log and its sealed copy gain all of them | `reply` starts one verb for each decision; one seal put for each line, so the seals grow with the decisions |
| REQ-16 | the lint on small fixtures, then over every suite | AC-16.1 | unit | `tests/run.sh --only spawn-worktree.test.sh` new § CLOCK C1 to C3 → a fixed pause before an assertion is refused; a pause inside a loop that tests something, and a holder something kills, pass | the rule sees a pause only at the start of a line |
| REQ-16 | the lint on small fixtures, then over every suite | AC-16.2 | unit | `tests/run.sh --only spawn-worktree.test.sh` new § CLOCK C4 → an assertion that is a negated poll is refused | the second clause is dropped |
| REQ-16 | the lint on small fixtures, then over every suite | AC-16.3 | static | `tests/run.sh --only spawn-worktree.test.sh` new § CLOCK C5 → the lint over every suite at the head finds none of either shape | a suite keeps a fixed pause under an exemption nothing names |

## Not Doing

The requirements page's Not Doing stands as written, with one line ruled since: "Leaving the shell" is settled by D4, and the rebuilt read path stays in the shell. This design adds three.

- The landing contract read from the log: with the wave that moves the brief there.
- A whole check of the log on every command: D21, and the Risks say what that gives up.
- Pull request 74's draft option: nothing has asked for it.
