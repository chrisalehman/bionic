---
name: decision
description: "Use whenever you put a decision to the user: numbered options, a choice between approaches, a fork only they can rule on. When the user asks which of several options to use, that is a decision too: put it in the shape, never in prose. Applies at any step and with no run open, and when the user types /bionic:decision. Puts the decision in one fixed shape, Goal, Options, Recommendation, Significance, ending on one reply line."
layer: technique
needs: []
loading: deferred
---

# Decision

One page holds the rule for asking: whose call it is, the form it takes, and how many at a time. A decision reads the same whoever raises it and at whatever step.

Typed as `/bionic:decision` with no argument, it puts what was last under discussion to the user. With an argument, it puts that.

## Whose call it is

A call is the person's when it is hard to undo, changes what the release contains, leaves this machine, or spends money. Every other call is the orchestrator's: it makes the call, records its reason and the minutes it adds, and the release's facts list it for the person to object to.

- **Hard to undo is judged from the person's seat.** An act that only the tool finds hard to undo is not the person's on that ground.
- **A fix to a review finding on the working branch is the orchestrator's.**
- **A question from the person is never a ruling.** The orchestrator answers it and changes nothing.
- **An unattended run grants nothing new.** The orchestrator never waits on a call that is its own. When it meets one that is the person's, the run does not stop: it starts everything that is ready first, then runs the command that asks, finishes everything around that call, carries on with whatever else is open, and brings the person each waiting call once.
- **Allowances.** No count of fixes holds a fix: the run states its added tasks by their cause. Room for size and for a budget's overrun is raised only by the person. The limit on program starts is never raised mid-run.
- **Always the person's:** a command asks when it leaves this machine or loosens a protection the person set. A verb of a bionic command file with no row in the table of acts (`payload/scripts/lib/acts.sh`) is refused, never asked. These commands are the person's: with `permission-screen: on` in `.bionic/config.yaml` Claude Code's own prompt asks, and without it the lead runs one only on the person's word in chat. These are the table's commands that ask:
  - `git push`: push to the host
  - `git tag`: make or delete a tag
  - `gh pr create`: open a pull request on the host
  - `gh pr merge`: merge a pull request on the host
  - `leaves the machine`: run a command that changes something on the host
  - `not read whole`: run a command bionic could not read whole, which names
  - `session-poker.sh release`: approve the release, push the working branch to the host and open its pull request, and once the host has merged it, make the version's tag at the merge and push it, of version
  - `session-poker.sh correction`: correct the release entry, so release carries the changed lines with no new approval
  - `session-poker.sh waive`: waive a failed review or criterion, so it counts as passed
  - `session-poker.sh approve raise`: raise a limit you set
  - `session-poker.sh check-from`: choose the commit the release checks start from
  A change to the git identity or the person's home configuration, and anything touching secrets, billing or production, is the person's too. Every other command runs at once and prints its undo. A No leaves a command that asks unrun, waiting on the person, and it is run again when they say so.

Which of the orchestrator's own calls is right is decided by **The clean design first** on the `canonical-sdlc` skill's page. The cases this page settles, and the verb that records each:

- A review's fixes: `task-add --findings <record>` prints the row and section owed for each finding `fix-policy:` makes a task or the person moved to fix, and says each finding it leaves and why; once you have added them to the plan, the same command births each of its finding.
- A fix the orchestrator makes is a row born on its own call, inside the files the plan's rows name: `task-add <id> --born own`, once its section's first sentence says what is decided and it holds the line `cause: <the cause> · belongs: <where the thing belongs>`; or `--born <record>#<n> --judged '<why>'` for a finding outside `fix-policy:`. An own task is registered and reported, never put through an amended plan: `task-add` prints one line for the person, the task, its cause and the minutes it adds, and you tell them it. Its landing draws on the room the approved plan states, each budget's net and its overrun rule; past that room the landing asks the person's raise. A row for files outside the plan's changes what the release contains, so `task-add` refuses it and names `plan-amend`, which asks the person. A fix it recommends but does not make goes in the release's facts as `release-approval --against row:<id>`, which recommends withholding the approvals until it is made.
- A second return of one fault is the orchestrator's as a recorded call: a fix whose section says `follows: <row>`, a fix that itself follows one, is refused until its section holds `cause:` and `remedy:`. `task-add <id> --born … --call '<what changed in the approach>' --cause '<why>' --belongs '<where>'`, once the second opinion is asked, registers it and closes the question the refusal opened.
- The person raises `size-room:`, `passes:`, the further passes of the review loop every question takes, none until `approve raise passes --to <n>` grants n, and each budget's overrun, `overrun-code:`, `overrun-comment:`, `overrun-tests:` and `overrun-tools:`, with the number on the command: `approve raise <allowance> --to <n> --adds <minutes>`, which asks by the prompt, and `approve size-room --to <n>`. No verb moves a stated `starts-raise:` within the run; a plan amendment adds an allowance the plan never stated.
- A diagnosis is the orchestrator's recorded call (`diagnose <question> …`, once the second opinion is asked). Past three diagnoses of one question its next pass or its waiver is the person's.
- A waiver the tool opens is the orchestrator's to close by work. It becomes the person's only when it is put to them, and then it is `waive <question|criterion> --why '<reason>'`.
- The situation report prints each open question's closing command beside it; `asks close <key> --why '<reason>'` closes any kind nothing else ends.
- A correction that touches only the release's documents and makes their text accurate is the orchestrator's, born on its own call.
- This is the one test. No other page states its own.

## The short form

The short form is the default: the heading line, then a few plain sentences, the question, each option in a line, the pick and why, and the reply line. It carries no labels. The long form below is kept for a call that is hard to undo.

An act only the person can take, a restart among them, is not a decision: ask for it as an act, in one line that says what to do, with no decision number and no options.

## The long form

```text
**D<n> · <what is decided, in a few words>**

**Goal:** <what is being decided, and why it matters now: as short as it can be and still be clear>

<the context: the thing this is about, in one clause, and why the rule bites now. With no specific thing, only when the options make no sense until the problem is stated: the problem, short and plain>

**Options:**

1. <the idea, named>: <what it means for the user, what it costs>
2. <the idea, named>: <what it means for the user, what it costs>
3. <the idea, named>: <what it means for the user, what it costs>

**Recommendation:** Option 2, because <the principle that decides it>. Not 1: <why not>. Not 3: <why not>.

**Significance:** <the rule it sets for later work, what follows downstream, what compounds, how hard it is to reverse> <during a run, the put's wait line, as printed>

Reply 1, 2 or 3 · or matrix, diagram, page · to see <the thing>: `<dig-in command>`
```

- The heading numbers and names the decision. `D<n>` counts the decisions of a run in one sequence, in the order asked, and never restarts; with no run open it counts the conversation's. The name is a few plain words saying what is decided, so a reader scanning a transcript knows which decision this is before reading on. The user can answer by the number.
- The four labels are bold, end in a colon, and come in this order. Nothing else is a label.
- The reasoning lives inside Recommendation. There is no separate rationale part.
- Options are a numbered list of two or more, never lettered or bulleted.
- Recommendation opens on the option number and says why it wins. Then it says why not each other option.
- The reply line is the last line, and nothing follows it. The dig-in command rides on it.

## The context

The paragraph between Goal and Options is the context. It is owed whenever the decision is about a specific thing: a commit, a task, a finding, a measurement.

- It identifies the thing in one clause: what it is, which commit or record, whose ruling it came from.
- It says in one sentence why the rule bites now.
- It never pastes the artifact. The reader who wants the artifact types the dig-in command on the reply line and sees it whole.

A decision about no specific thing owes no context, and keeps the paragraph for a problem the options cannot be read without. A brief that makes the reader ask "what change?" has failed before its options are read.

> The commit that removed the plan argument from the sitrep skill, landed on your ruling this morning, came after the critic's last review. Evidence provenance now requires every commit past a review to carry a review or your waiver, and this one has neither.
>
> Reply 1 or 2 · to see the change: `git show 3225216af`

## Altitude

Before any label, reframe the Goal and Options at a conceptual level, in plain language, for a reader new to the research. The context paragraph is where the thing is named, and the Altitude rule does not govern it.

1. Name the one thing the options differ on before any structure, as a contrast: whether this, or that. Pitch the brief at the level of abstraction that makes the options differ most.
2. Cut detail before cutting sentences: concise means fewer facts, not denser ones.
3. Plain words over the record's house style, which stays in the record.
4. Then write the four labels:

- Frame the decision as concepts, not mechanisms: its Goal and Options carry no file, function, row, task or version identifiers.
- The goal says what and why: what is being decided, and why it matters now, stated as that contrast. The Goal runs as long as clarity needs and no longer: one sentence when one carries it; when the options make no sense until the problem is stated, a short plain paragraph after the Goal explains the problem before any option.
- Each option is named as an idea and says what it means for the user.
- Before any option, apply the test of **The clean design first** on the `canonical-sdlc` skill's page, and derive the design from its purpose. That design is option 1 and the default recommendation, naming the principle that decides it.
- An option that patches the existing design is labelled a fallback and says what it leaves in place.
- A decision whose options are all patches says so in its first sentence.
- Significance names the rule the choice sets for later work.

The failure to avoid is a Goal or Options written straight from research: files, functions, tables and versions that bury the one difference. The opposite failure is a context that names nothing: "a change you ordered", "the diff you asked for", with no way to tell which.

## Worked pairs

Each pair is one decision written twice: first at the level of mechanisms, the failure, then at design altitude. Write the second.

### How a rule is enforced

Mechanism level:

> **Goal:** Decide whether `walls.sh` keeps T3's script-start carry once `gate.sh` reads `<git-dir>/bionic-agent`.
>
> 1. Retire both carries: fold the marker read into the existing `git rev-parse` call; AC-1.5's residual stands.
> 2. Keep T3's carry for out-of-tree starts: two sources of `who`, reconciled in the gate.

Design altitude:

> **Goal:** Decide whether the system tells which worker is asking from where the work happens, or from a name carried on every command, so each is held to its own budget.
>
> Today a worker's name rides on every command it runs, and a command that loses the name counts as the main thread, which no budget limits.
>
> 1. Identity from place: the folder a worker works in says who it is, and no command is rewritten. A test started outside that folder counts as the main thread.
> 2. Identity carried, place as a fallback: the name still rides on commands, and the folder fills in when it is lost. Two sources that can disagree.
>
> **Recommendation:** Option 1, because who is asking is a fact about where the work happens, and a fact read from one place cannot drift. Not 2: a second source is a second answer.
>
> **Significance:** Sets the rule that identity is read where work happens, never written into commands.

### What a wave builds

Mechanism level:

> **Goal:** Decide whether REQ-14 adopts items 1–5 of `inbound/bionic-1.16.0-w1-feedback.md` or carries them with items 6–9.
>
> 1. Adopt items 1–5 as REQ-14 with AC-14.1 to AC-14.5; carry 6–9 and Jest support.
> 2. Carry all nine to the next charter.

Design altitude:

> **Goal:** Decide whether this wave fixes the defects another project just reported, or holds to its planned scope.
>
> A project on the last release met five places where the tool told it something false or refused correct work, and four where it was merely awkward.
>
> 1. Fix the five false ones now, carry the four awkward ones: the wave grows, and the release stops misleading its users.
> 2. Carry all nine: the plan holds, and users keep meeting false reports until the next wave.
>
> **Recommendation:** Option 1, because a tool that reports falsely costs more trust than a late feature does. Not 2: it ships a known lie.
>
> **Significance:** Sets the rule that a defect in what the tool tells its user outranks planned scope; friction waits its turn.

### How a shared resource is shared

Mechanism level:

> **Goal:** Decide how `gate.sh` admits a whole test run: room under the share alone or a reserved width.
>
> 1. Room under the share alone: the run waits its turn like any heavy command.
> 2. Reserve a fixed width of 4 for the run in `tests/run.sh`.

Design altitude:

> **Goal:** Decide whether a full test run takes only spare capacity, or holds a fixed share of the machine beside the workers.
>
> The full run catches what each worker's own tests miss, but it wants every core, and the workers and their landings need them too.
>
> 1. Spare capacity only: the run takes what is free, keeps some back for the next landing, and steps aside when anyone needs more. It may start late.
> 2. A fixed share: the run always holds part of the machine. It starts on time, and every worker runs slower.
>
> **Recommendation:** Option 1, because a check must never slow the work it checks, and one that starts late still finishes. Not 2: it taxes every worker for a result nobody needs yet.
>
> **Significance:** Sets the rule that a check takes only what is spare; anything added later asks the same way.

## Forms

Every long-form decision arrives first as the four parts, in the terminal. A richer form adds to them and never replaces them, and the recommendation always appears in the terminal.

- **Matrix**, in the terminal under Options, when there are three or more options or the options differ on three or more criteria. Rows are options; columns are criteria.
- **Diagram**, offered at medium significance or above when the options differ in structure the user has not seen: what connects, what moves, what comes first.
- **Page**, a figure and a matrix with the reasons, offered only when the decision is hard to reverse or crosses waves.
- Video and raster images are never forms of a decision.

A diagram is an SVG file and a page an HTML file. Write it locally and print its path. It leaves the machine only when the user asks for a link.

Significance sets the cap:

- Trivial: reversible in minutes, nothing downstream. The cap is the matrix.
- Medium: shapes later work, reversible at a cost. The cap is the diagram.
- Momentous: hard to reverse, crosses waves, or reaches users or their data. The cap is the page.

## The reply line

The last line names the option numbers, then the forms still available, then, when the decision is about a specific thing, one dig-in command the reader can type to see that thing whole, as in the shape above. It lists only the forms not yet shown and allowed by the significance. The dig-in is one of:

- `git show <sha>` for a commit.
- `show task <n>` for a task.
- `show finding <record>#<n>` for a finding.

With no form left it carries the options and the dig-in: ``Reply 1 or 2 · to see the change: `git show 3225216af` ``. A decision about no specific thing carries the options alone: `Reply 1 or 2`. Nothing follows the line, the dig-in included.

The person's choice rides the command; no program reads their message. You read it and name it as an argument: `decisions rule D<n> --option <k>` rules option `k` and approves it, as `approve D<n> --option <k>` does, `approve <name>` records an approval and `approve <name> --undo` takes it back, and `waive` and `approve raise` carry their reasons and amounts. A `yes` to a proposal is the option it proposed, which you name; `D3: 2` is option 2 of D3. A question from the person is not an answer.

A reply that names a form gets that form directly, with no form in between. The decision then ends on a fresh reply line.

## When it applies

- Any decision that is the person's by the rule above, at any step and with no run open. The requirements interview and the design interview are its heaviest users.
- One question per message. A decision waits for the person's answer before the next is put.
- The release is one command and one prompt: `release <version>` approves the release at the working head, pushes the working branch and opens its pull request, and its prompt names each and the version. `release-approval` prints the release's facts first: show the whole print to the person in one fenced block, every line as printed, before the decision's heading, and restate no number from it in the decision. A call that is the orchestrator's is never put: it is made as "Whose call it is" says.
- A settled decision, one the run's log holds as ruled, is put again only as `reopening D<n>: <one sentence of new evidence>`; with no new evidence, the ruling stands. A ruling comes back only as a reopening with new evidence, never as an option of another decision.

During a run, a decision is put with one command before it is shown: `bash <plugin-root>/hooks/session-poker.sh decisions put D<n> '<what is decided>' <row>… --options <n> [--recommends <k>]`, naming the rows the decision holds; while a writer is open, a put that names none is refused, and `--holds none` says it holds none. An option that grants an approval is put with `--grants <option>=<approval>:<words>`, the approval one a row reads, one that raises an allowance with `--grants <option>=raise:<allowance>:<n>`, and one that grants a listed act with `--grants <option>=act:<the act's key>`, so ruling that option performs it, `via=` the decision; a raise prints its command, which asks, a listed act asks as it does, and your own ruling grants nothing. It appends the put to the run's log (`bash <plugin-root>/scripts/reader.sh <plan> log`, cited `record/<wave>/run.log:<n>`), prints `ran:` lines (what has run at the working head) and a `wait:` line: what changes if the decision is answered in an hour rather than now, from the tasks that wait on it and the longest chain. That line ends Significance as printed, never typed. A re-put or a reopening is put the same way. It is ruled with `decisions rule D<n> --option <k>`, the person's option, or, when the call is yours, `decisions rule D<n> --own '<rule>' --cause '<why>' --belongs '<where it belongs>' --adds <minutes>`, recorded as the orchestrator's call once the second opinion is asked (`--kept '<why>'` keeps it over an objection); either appends the ruling and who gave it to the same log, closes the round and prints its way back; a ruling written by hand is not read as one. With no run open, nothing is written.
