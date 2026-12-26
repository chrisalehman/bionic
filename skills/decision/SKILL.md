---
name: decision
description: "Use whenever you put a decision to the user: numbered options, a choice between approaches, a fork only they can rule on. When the user asks which of several options to use, that is a decision too: put it in the frame, never in prose. Applies at any step and with no run open, and when the user types /bionic:decision, whose --open and --all list the run's decisions. Puts the decision in one fixed frame, ending on one reply line."
layer: technique
needs: []
loading: deferred
---

# Decision

One page holds the rule for asking: whose call it is, the frame it is put in, and how many at a time. A decision reads the same whoever raises it and at whatever step.

Typed as `/bionic:decision` with no argument, it puts what was last under discussion to the user. With an argument, it puts that. Two arguments show a list instead:

- `/bionic:decision --open`: run `bash <plugin-root>/hooks/session-poker.sh decisions open`, every open decision in its frame, those that hold work first.
- `/bionic:decision --all`: run `bash <plugin-root>/hooks/session-poker.sh decisions`, every decision of the run, each ruled one with its reply.

Show either print whole and put no decision: `--open` as formatted text, `--all` in one fenced block.

## Whose call it is

The acts listed below under "Always the person's" are a floor: no judgment lifts one. Above it stands one test: a call is the person's when a reasonable user, looking back, would have wanted to reverse the orchestrator's call. How hard the call is to undo, judged from the person's seat, is the weight inside that test: the harder, the less doubt it takes to ask. Every other call is the orchestrator's: it makes the call, records its reason and the minutes it adds, and the release's facts list it for the person to object to. No other page states a test of its own.

- **A fix to a review finding on the working branch is the orchestrator's.**
- **A question from the person is never a ruling.** The orchestrator answers it and changes nothing.
- **An unattended run grants nothing new.** The orchestrator never waits on a call that is its own. When it meets one that is the person's, the run does not stop: it starts everything that is ready first, then runs the command that asks, carries on with whatever the question does not hold, and brings the person each waiting call once.
- **A review the decision holds waits for it.** The put names the review's row, and no repeat review is started while the decision is open: that is not work around it.
- **Allowances.** No count of fixes holds a fix: the run states its added tasks by their cause. Room for size and for a budget's overrun is raised only by the person. The limit on program starts is never raised mid-run.
- **Always the person's:** a command whose harm they cannot undo from their seat asks by Claude Code's prompt. `permission-screen: off` in `.bionic/config.yaml` opens none; the lead runs it only on their word in chat. One not read whole, or a bionic verb with no row in `lib/acts.sh`, is refused unasked. Its rows that ask:
  - `gh pr merge`: Merge this pull request?
  - `pushes to the integration branch`: Push straight to the integration branch?
  - `rewrites or deletes`: Rewrite or delete this on the host, where nothing here brings it back?
  - `leaves the machine`: Run this, a change on the host the table has no row for?
  - `session-poker.sh approve raise live-spend`: Raise what this run may spend, in dollars?
  - `pushes a tag`: Put this tag on the host, where everyone sees it?
  - `publishes`: Publish this release or package?
  - `changes protection`: Change who can see or reach this on the host, or its secrets or settings?
  - `changes the screen`: Change this screen?
  - `session-poker.sh standing permit`: Give this permission?
  A standing permission covers its one act on one thing, nothing else: one opening on `BIONIC_RULING=standing.<n>` runs unasked until `standing lift <n>` ends it. Git identity, their home configuration, secrets, billing and production are theirs too. Any other act runs at once, printing its undo. A No holds until they say so.

Which of the orchestrator's own calls is right is decided by **The clean design first** on the `canonical-sdlc` skill's page. The cases this page settles, and the verb that records each:

- A review's fixes: `task-add --findings <record>` prints the row and section owed for each finding `fix-policy:` makes a task or the person moved to fix, and says each finding it leaves and why; once you have added them to the plan, the same command births each of its finding.
- A fix the orchestrator makes is a row born on its own call, inside the files the plan's rows name: `task-add <id> --born own`, once its section's first sentence says what is decided and it holds the line `cause: <the cause> · belongs: <where the thing belongs>`; or `--born <record>#<n> --judged '<why>'` for a finding outside `fix-policy:`. An own task is registered and reported, never put through an amended plan: `task-add` prints one line for the person, the task, its cause and the minutes it adds, and you tell them it. Its landing draws on the room the approved plan states, each budget's net and its overrun rule; past that room the landing asks the person's raise. A row for files outside the plan's is refused by `task-add`, which names `plan-amend`: that asks the person. A fix it recommends but does not make goes in the release's facts as `release-approval --against row:<id>`, which recommends withholding the approvals until it is made.
- A second return of one fault is the orchestrator's as a recorded call: a fix whose section says `follows: <row>`, a fix that itself follows one, is refused until its section holds `cause:` and `remedy:`. `task-add <id> --born … --call '<what changed in the approach>' --cause '<why>' --belongs '<where>'`, once the second opinion is asked, registers it and closes the question the refusal opened.
- The person raises `size-room:`, by `approve size-room --to <n>`; `passes:`, every question's further review passes, none until a raise grants them; each budget's overrun, `overrun-code:`, `overrun-comment:`, `overrun-tests:` and `overrun-tools:`; and `live-spend:`, in dollars, by the prompt above. The command, `approve raise <allowance> --to <n> --adds <minutes>`, runs on their word in chat; dollars take no minutes. No verb moves a stated `starts-raise:` within the run; an amendment adds one the plan never stated.
- A diagnosis is the orchestrator's recorded call (`diagnose <question> …`, once the second opinion is asked). Past three diagnoses of one question its next pass or its waiver is the person's.
- A waiver the tool opens is the orchestrator's to close by work. It becomes the person's only when it is put to them, and then it is `waive <question|criterion> --why '<reason>'`.
- The situation report prints each open question's closing command beside it; `asks close <key> --why '<reason>'` closes any kind nothing else ends.
- A correction that touches only the release's documents and makes their text accurate is the orchestrator's, born on its own call.

## The frame

Every decision is put in this one frame. It and a list of frames are shown as formatted text, never in a fenced block:

```markdown
### D7 · Know a worker by its folder, or by a name on every command?

Costly to undo: a day of edits, and nothing you see changes.

Who is asking is a fact about where the work happens.

| | 1. Its folder | 2. A name too (a patch) |
|---|---|---|
| Commands rewritten | none | every one |
| Main risk | a test elsewhere has no limit | name and folder disagree |

The answer changes if a worker has to test from outside its folder.

**Recommended: option 1.** A second source is a second answer.

Reply **1** or **2**
```

The only mark is bold, on the path through the decision: what can be chosen, what is recommended, what the person types. A part is known by its place, and each thing is said once.

- **The decision** is one sentence naming the one thing the options differ on, as a contrast, about the cause and never a symptom. A commit or task is named in plain words.
- **Undo** says how hard the choice is to take back, and why: easy, costly or never.
- **The principle** is your answer to the test of **The clean design first**, not printed for an easy choice. Derive the design from its purpose before you write an option: that design is option 1 and the default recommendation.
- **The facts** are only those that would change the answer, three at most, or none.
- **The options** are ideas, each answering the same two to four measures: what it costs the person, what could go wrong. A patch of the existing design is marked and never leads. The tool draws them, and writes what a yes grants.
- **Recommended** gives one reason. Nothing follows the reply line.

Write it for a reader new to the work: ideas, not mechanisms, so no file, function, row or version. Cut facts before you cut words. A decision that does not fit the frame is two decisions: split it. A diagram or a page is made only when asked for, and leaves the machine only for an asked link.

One act waiting on a go-ahead is put as yes or no: `--yes '<what a yes does>' --no '<what a no leaves>' --recommends yes|no` in place of measures and options, ruled `--yes` or `--no`. When there is a second real way, the decision is put as options. Under the same head:

```markdown
Yes merges it today. No keeps the branch.

**Recommended: yes.** Every check is green.

Reply **yes** or **no**
```

`D<n>` counts a run's decisions and approvals in one sequence and never restarts; with no run open it counts the conversation's, and you write the frame yourself.

## When it applies

- Any decision that is the person's by the rule above, at any step and with no run open. The requirements interview and the design interview are its heaviest users.
- An act only the person can take, a restart among them, is not a decision: ask for it in one line that says what to do.
- One question per message. A decision waits for the person's answer before the next is put, and the list of every open decision is shown only when the person asks for it.
- End every other message with one line naming each decision still open: `Still open: D7, D9`.
- The release is one command, run on the person's word in chat: `release <version>` approves the release at the working head, pushes the working branch and opens its pull request. `release-approval` prints the release's facts first, and its first line says how to show them.
- A settled decision, one the run's log holds as ruled, is put again only as `reopening D<n>: <one sentence of new evidence>`; with no new evidence, the ruling stands. A ruling never comes back as an option of another decision.

## The put

During a run, a decision is put with one command, and you show what it prints from the heading to the reply line: `bash <plugin-root>/hooks/session-poker.sh decisions put <D<n>|next> '<what is decided>' <row>… --easy|--costly|--never '<why>' --principle '<line>' --fact '<line>'… --measure '<name>'… --option '<idea>' --answer '<answer>'… --recommends <k> --why '<line>'`. Each part is required:

- the rows it holds, or `--holds none`; `next` is the next free number; up to three `--fact`, or `--facts none`;
- two to four `--measure`; two or more `--option`, `--patch` for one that patches, each with an `--answer` per measure, in order;
- `--principle`, unless `--easy`; from the second round, `--changed '<what changed>'`, 60 characters at most.

A part holds no Markdown mark, and 160 characters or the project's `decision-line:`. An option that grants an approval a row reads is put with `--grants <option>=<approval>:<words>`, one that raises an allowance with `--grants <option>=raise:<allowance>:<n>`, one that changes the approved plan with `--grants <option>=plan`, the change written and shown by `plan-amend --why '<why>'` first, so one reply adopts both; ruling it performs it, a raise by printing its command, which asks, and your own ruling grants nothing. The put goes to the run's log (`bash <plugin-root>/scripts/reader.sh <plan> log`, cited `record/<wave>/run.log:<n>`). It prints `ran:` lines, what has run at the working head, and a `wait:` line, what an hour's wait changes. With no run open, nothing is written.

No program reads the person's message: you name their choice: `decisions rule D<n> --option <k>` rules option `k` and approves it, as `approve D<n> --option <k>` does, `--reframe <words>` rejects the question, put again in new words, `approve <name>` records an approval and `approve <name> --undo` takes it back, and `waive` and `approve raise` carry their reasons and amounts. A `yes` to a proposal is the option it proposed, which you name; `D3: 2` is option 2 of D3. A reply to the whole list is one command, which `decisions open` prints.

A call that is yours is ruled `decisions rule D<n> --own '<rule>' --cause '<why>' --belongs '<where it belongs>' --adds <minutes>` (`--kept '<why>'` keeps it over an objection). Either ruling closes the round and prints its way back; one written by hand is not read.
