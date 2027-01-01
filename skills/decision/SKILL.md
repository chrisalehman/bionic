---
name: decision
description: "Use whenever you put a decision to the principal: numbered options, a choice between approaches, a fork only they can rule on. When the principal asks which of several options to use, that is a decision too: put it in the frame, never in prose. Applies at any step and with no run open, and when the principal types /bionic:decision, whose --open and --all list the run's decisions. Puts the decision in one fixed frame, ending on one reply line."
layer: technique
needs: []
loading: deferred
---

# Decision

Typed as `/bionic:decision` with no argument, it puts what was last under discussion to the principal. With an argument, it puts that. Two arguments show a list instead:

- `/bionic:decision --open`: run `mcp__plugin_bionic_core__decision_list {"open": true}`, every open decision in its frame, those that hold work first.
- `/bionic:decision --all`: run `mcp__plugin_bionic_core__decision_list`, every decision of the run, each ruled one with its reply.

Show either print whole and put no decision: `--open` as formatted text, `--all` in one fenced block.

## Whose call it is

The actions below under "Always the principal's" are a floor: no judgment overrides one. Above it is one test: a call is the principal's when a reasonable principal, looking back, would have reversed the orchestrator's call. How hard the call is to undo from the principal's seat is the weight inside that test: the harder, the less doubt it takes to ask. Every other call is the orchestrator's: it decides, records its reason and the minutes it adds, and the release's facts list it for the principal to object to.

- **A fix to a review finding on the working branch is the orchestrator's.**
- **A question from the principal is never a ruling.** The orchestrator answers it and changes nothing.
- **An unattended run grants nothing new.** The orchestrator never waits on a call that is its own. At one that is the principal's, the run does not stop: it starts everything ready first, then runs the tool that asks, carries on with whatever the question does not hold, and brings the principal each waiting call once.
- **A review the decision holds waits for it.** The put names the review's task, and no repeat review is started while the decision is open.
- **Allowances.** No count of fixes holds a fix: the run states its added tasks by their cause. Room for size and for a budget's overrun is raised only by the principal. The limit on program starts is never raised mid-run.
- **Always the principal's:** a command whose harm they cannot undo from their seat asks by Claude Code's prompt. `permission-screen: off` in `.bionic/config.yaml` opens none but a release over bad results, their resolution on a cause and an override; the orchestrator runs it only on their word in chat. One not read whole is refused unasked. Its rows that ask:
  - `gh pr merge`: Merge this pull request?
  - `pushes to the integration branch`: Push straight to the integration branch?
  - `rewrites or deletes`: Rewrite or delete this on the code host, with no way back?
  - `leaves the machine`: Run this? It changes something on the code host.
  - `mcp__plugin_bionic_core__approval_raise {"allowance": "live-spend", "to": <n>}`: Raise what this run may spend, in dollars?
  - `mcp__plugin_bionic_core__decision_rule`, where it grants a release over a bad result: Release over these bad results?
  - `mcp__plugin_bionic_core__decision_rule`, where it resolves a finding: Record this as your call?
  - `mcp__plugin_bionic_core__finding_resolve` with `"byPrincipal": true`: Record this as your call?
  - `pushes a tag`: Put this tag on the code host, where everyone sees it?
  - `publishes`: Publish this release or package?
  - `changes protection`: Change who can see or reach this on the code host, or its secrets or settings?
  - `changes the screen`: Change when this screen asks?
  - `mcp__plugin_bionic_core__standing_permit {"text": "<words>", "action": "<act>", "on": "<thing>"}`: Give this permission?
  - `mcp__plugin_bionic_core__override_request {"key": "<key>"}`: Let this through once?
  A standing permission covers one action on one thing: a command it covers runs unasked until `mcp__plugin_bionic_core__standing_withdraw {"number": <n>}` ends it. Git identity, their home configuration, secrets, billing and production are theirs too. Any other action runs at once, printing its undo. A No holds until they say so.

Which of the orchestrator's own calls is right is decided by **The clean design first** on the `canonical-sdlc` skill's page. The cases this page settles, and the tool that records each:

- A review's fixes: a rating makes none, a resolution does (`mcp__plugin_bionic_core__finding_resolve {"finding": "<record>#<n>", "resolution": "fix", "why": "<why>"}`). `mcp__plugin_bionic_core__task_add {"fromReview": "<record>"}` prints one task and section for each cause called to be fixed, and says each it leaves and why; once they are in the plan, the same tool births each.
- A fix the orchestrator makes is a task born on its own call, inside the plan's files: `mcp__plugin_bionic_core__task_add {"task": "<id>", "own": true}`, once its section's first sentence says what is decided and it holds the line `cause: <the cause> · belongs: <where the thing belongs>`. An own task is registered and reported, never put through an amended plan: the status report gives the task, its cause and its minutes (`own:`). Its landing draws on the room the approved plan states, each budget's net and its overrun rule; past it the landing asks the principal's raise. A task for files outside the plan's is refused by `mcp__plugin_bionic_core__task_add`, which names `mcp__plugin_bionic_core__approval_request {"name": "plan", "amend": true, "why": "<why>"}`: that asks the principal. A fix it recommends but does not make goes in the release's facts as `mcp__plugin_bionic_core__release_propose {"against": ["row:<id>"]}`, which recommends withholding the approvals until then.
- A second return of one fault is the orchestrator's as a recorded call: a fix whose section says `follows: <task>`, a fix that itself follows one, is refused until its section holds `cause:` and `remedy:`. `mcp__plugin_bionic_core__task_add {"task": "<id>", "own": true, "newApproach": "<what changed in the approach>", "cause": "<why>", "belongs": "<where>"}`, once the second opinion is asked, registers it and closes the question the refusal opened.
- The principal raises `size-room:`, by `mcp__plugin_bionic_core__approval_raise {"allowance": "landing-size", "to": <n>}`; `passes:`, further review passes, none until raised; each budget's overrun, `overrun-code:`, `overrun-comment:`, `overrun-tests:` and `overrun-tools:`; and `live-spend:`, in dollars, by the prompt above. The tool, `mcp__plugin_bionic_core__approval_raise {"allowance": "<code|comment|tests|tools|review-passes>", "to": <n>, "adds": <minutes>}`, runs on their word in chat; dollars take no minutes. No tool moves a stated `starts-raise:` within the run; an amendment adds one the plan never stated.
- A diagnosis is the orchestrator's recorded call (`mcp__plugin_bionic_core__review_diagnose`, once the second opinion is asked). Past three diagnoses of one question its next pass or a release over it is the principal's.
- A waiver the tool opens is the orchestrator's to close by work. Put to the principal, a criterion's is `mcp__plugin_bionic_core__criterion_waive {"criterion": "<criterion>", "why": "<reason>"}`, or a ruling on the cause refuting it; a failed review's, one granting `release-over`.
- The status report prints each open question's closing tool beside it; `mcp__plugin_bionic_core__question_close {"question": "<key>", "why": "<reason>"}` closes any kind nothing else ends.
- A correction that touches only the release's documents and makes their text accurate is the orchestrator's, born on its own call.

## The frame

Every decision is put in this one frame. It and a list of frames are shown as formatted text, never in a fenced block:

```markdown
### D7 · Know a worker by its folder, or by a name on every command?

**1. Its folder**
- Commands rewritten: none
- Main risk: a test elsewhere has no limit

**2. A name too** (a patch)
- Commands rewritten: every one
- Main risk: name and folder disagree

**Recommended: option 1.** A second source is a second answer.

Costly to undo: a day of edits, and nothing you see changes.
Who is asking is a fact about where the work happens.
The answer changes if a worker has to test from outside its folder.

Reply **1** or **2**
```

The only mark is bold, on the path through the decision: what can be chosen, what is recommended, what the principal types; each thing is said once.

- **The decision** is one sentence naming the one thing the options differ on, as a contrast, about the cause and never a symptom. A commit or task is named in plain words.
- **Undo** says how hard it is to take back, and why: easy, costly or never.
- **The principle** is your answer to the test of **The clean design first**, not printed for an easy choice. Derive the design from its purpose before you write an option: that design is option 1 and the default recommendation.
- **The facts** are only those that would change the answer, three at most, or none. Each ends the tool's sentence, so opens on a small letter.
- **The options** are ideas, each answering the same two to four measures: what it costs the principal, what could go wrong. A patch of the existing design is marked and never leads. The tool writes what a yes grants.
- **Recommended** gives one reason. Nothing follows the reply line.

Write it for a reader new to the work: ideas, not mechanisms, so no file, function, task or version. Cut facts before you cut words. A decision that does not fit the frame is two decisions: split it. A diagram or a page is made only when asked for, and leaves the machine only for an asked link.

One action waiting on a go-ahead is put as yes or no: `mcp__plugin_bionic_core__decision_put` with `"yes": "<what a yes does>"`, `"no": "<what a no leaves>"` and `"recommends": "<yes|no>"` in place of measures and options, ruled by `mcp__plugin_bionic_core__decision_rule` with `"yes": true` or `"no": true`. A second real way makes it options. It prints so:

```markdown
### D8 · Merge the change?

- **Yes:** merges it today.
- **No:** keeps the branch.

**Recommended: yes.** Every check is green.

Easy to undo: one commit reverses it.

Reply **yes** or **no**
```

`D<n>` counts a run's decisions and approvals in one sequence and never restarts; with no run open it counts the conversation's, and you write the frame yourself.

## When it applies

- Any decision that is the principal's by the rule above, at any step and with no run open. The requirements interview and the design interview are its heaviest users.
- An action only the principal can take, a restart among them, is not a decision: ask for it in one line that says what to do.
- One question per message. A decision waits for the principal's answer before the next is put, and the list of every open decision is shown only when the principal asks for it.
- End every other message with one line naming each decision still open: `Still open: D7, D9`.
- The release is one tool, run on the principal's direction in chat: `mcp__plugin_bionic_core__release_publish {"version": "<version>"}` needs the release's approval at the working head, which `mcp__plugin_bionic_core__approval_record {"name": "release"}` records; it pushes the working branch and opens its pull request. `mcp__plugin_bionic_core__release_propose` prints the release's facts first, and its first line says how to show them.
- A settled decision, one the run's record holds as ruled, is put again only as `reopening D<n>: <one sentence of new evidence>`; with no new evidence, the ruling stands. A ruling never comes back as an option of another decision.

## The put

During a run, a decision is put with one tool, and you show what it prints from the heading to the reply line: `mcp__plugin_bionic_core__decision_put {"decision": "next", "title": "<what is decided>", "holds": ["<id>"], "undoing": "<easy|costly|never>", "undoingWhy": "<why>", "principle": "<line>", "facts": ["<line>"], "measures": ["<name>"], "options": [{"text": "<idea>", "patch": false, "values": ["<answer>"]}], "recommends": <k>, "why": "<line>"}`. Each part is required:

- the tasks it holds, or `"holds": ["none"]`; `next` is the next free number; up to three facts, or `"facts": ["none"]`;
- two to four measures; two or more options, with `patch` true for one that patches, each with one of its `values` per measure, in order;
- the principle, unless `"undoing": "easy"`; from the second round, `"changed": "<what changed>"`, 60 characters at most.

A part holds no Markdown mark, and 160 characters or the project's `decision-line:`. What an option grants is one entry of the grants of `mcp__plugin_bionic_core__decision_put`, with the option as its answer: `"grants": [{"what": "approval", "answer": <k>, "approval": "<approval>", "words": "<words>"}]`, an approval a task reads; `"grants": [{"what": "allowance", "answer": <k>, "allowance": "<code|comment|tests|tools|review-passes|live-spend>", "to": <n>}]`; `"grants": [{"what": "release-over-finding", "answer": <k>}]`, each bad result shown with the version; `"grants": [{"what": "finding", "answer": <k>, "finding": "<record>#<n>", "resolution": "<fix|defer>"}]`, a cause, asked in one open decision; `"grants": [{"what": "plan", "answer": <k>}]`, a change shown by `mcp__plugin_bionic_core__approval_request {"name": "plan", "amend": true, "why": "<why>"}` first. Ruling it performs it, a release or a cause's resolution at a yes to the prompt, a raise by printing its tool, which asks; your own ruling grants nothing. The put goes to the run's record. It prints `ran:` lines, what has run at the working head, and a `wait:` line, what an hour's wait changes. With no run open, nothing is written.

No program reads the principal's message; you name their choice: `mcp__plugin_bionic_core__decision_rule {"decision": "D<n>", "option": <k>}` rules option `k` and approves it, `mcp__plugin_bionic_core__decision_rule {"decision": "D<n>", "reframe": "<words>"}` rejects the question, put again in new words, `mcp__plugin_bionic_core__approval_record {"name": "<name>"}` records an approval and `mcp__plugin_bionic_core__approval_record {"name": "<name>", "undo": true}` takes it back, and `mcp__plugin_bionic_core__criterion_waive` and `mcp__plugin_bionic_core__approval_raise` carry their reasons and amounts. A `yes` to a proposal is the option proposed; `D3: 2` is option 2 of D3. A reply to the whole list is one tool, which `mcp__plugin_bionic_core__decision_list {"open": true}` prints.

A call that is yours is ruled `mcp__plugin_bionic_core__decision_rule {"decision": "D<n>", "own": "<rule>", "cause": "<why>", "belongs": "<where it belongs>", "adds": <minutes>}` (`"keepDesign": "<why>"` keeps it over an objection). Either ruling closes the round and prints its way back; one written by hand is not read.
