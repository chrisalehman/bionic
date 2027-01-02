---
name: canonical-sdlc-operational-rules
description: Canonical-sdlc operational rules — artifact shape, the Tasks table, design authoring, close-out and the rulings. Copied beside SKILL.md, read on demand — nothing loads it.
updated: 2026-10-10
---

# canonical-sdlc operational rules

The detail SKILL.md and `steps/*.md` compress.

## Artifact paths and frontmatter

- **Canonical-sdlc artifacts live in `.bionic/docs/{specs,plans,adrs,incidents}/epic-NN-<slug>/`**: `epic.plan.md`, `wave-NN-<slug>.plan.md` and `continuation.md` at the epic-dir root, with parallel specs/ and adrs/ trees; zero-padded epic numbers, kebab-case slugs. Both dirs are gitignored.

- **Their frontmatter** is SKILL.md's; the guardrail on a file write refuses a write that lacks it.

### The `## Tasks` table

A plan's `## Tasks` table, at every scale, is the register the Step-4 agent start works from: nine cells a row, all a person's; the write guardrail refuses any other cell. `mcp__plugin_bionic_core__task_start {"task": "<id>"}` records a written task's start, renders its brief, makes its worktree and prints the agent start call whole.

```
| id | step | kind | task | deps | size | serves | Files | artifact |
```

- **`id`** — `T<n>`, matching `^T[0-9]+$`, the task's own key.
- **`step`** — the step this task runs at (4 for build and test tasks, 5 to 9 for the rest).
- **`kind`** — one of `build | test | verify | walk | review | doc | integrate | close | correction | prototype`.
- **`task`** — the row's task in one line; `complexity: standard | complex` rides in this cell for Step-4 tasks.
- **`deps`** — task ids (`T1, T4`) or an external prerequisite `ext:<slug>`, split on `,`, never prose. An id reads "wait for that task to land"; write one only where the task reads what that task writes. An `ext:` token holds the task out of the ready set, named on the pass's `HELD` line, until it is removed. A task also waits on its kind's default: build `approval:plan` · verify, walk and doc `approval:plan, head` · review `approval:plan, live:head`, and each walk for an evidence review · integrate `proof:regression, proof:review, head`, and `approval:release` when the plan carries a release task · close the integrate task's merge.
- **`size`** — the task's expected duration in minutes.
- **`serves`** — the requirement id(s) this task discharges, and the criteria it proves (`AC-1.2`).
- **`Files`** — every path the task may create or edit (the agent start budget's source). Two tasks that write one file run side by side and reconcile on landing; an entry ending in `!` is unmergeable, and a second task that writes it waits for the first to land.
- **`artifact`** — the task's record: this cell, else the `Files` entry named `<row>.md` or `<row>-*`, else the first record entry.

**Marks in the `task` cell** open on ` · ` and run to the next ` · `; ` · questions:` and ` · born:` are `steps/3.md`'s. The others:

- ` · waits-row: <what it needs>`: a task whose `deps` name one it shares a file with says why; without it the plan's put refuses.
- ` · before-card: <name>[,<name>]`: a check owed before the release approval, which lists it as ran or not.
- ` · adds: <n>` and ` · removes: <n>` (code), `tests-` and `tools-` before each (tests, and the developer tools `tools/`): the characters the task may add and remove.

**The task's section.** `## T<n> — <title>` holds what a person has to say about the task — research to read, rulings. Its agent, worktree, base, state and landing are log entries: `mcp__plugin_bionic_core__task_show {"task": "<id>"}`.

**Approvals and evidence a task waits on** are lines of `mcp__plugin_bionic_core__run_log` (cited `record/<wave>/record.jsonl:<n>`), each appended by its tool, never by a hand edit:

| piece | shape |
|---|---|
| approval | `mcp__plugin_bionic_core__approval_record {"name": "<name>"}`: one approval log entry, at the working head for a named one. The names `step0`, `step1`, `step2` and `plan` are Steps 0 to 3's, each once. An early yes, `mcp__plugin_bionic_core__standing_approve-early {"names": ["<name>"]}`, names each approval and the tasks waiting on it, answers only those, and lapses for a task whose cells change; a pattern or a budget is refused |
| evidence | `mcp__plugin_bionic_core__evidence_add {"kind": "<full-test-run\|task\|walk>", "evidence": ["<evidence>"]}`: one log entry with what it shows, the commit and the file under `record/`; the commit is the one the file names. A full test run's evidence is Claude Code's own report of the call (`steps/5.md`). `mcp__plugin_bionic_core__criterion_prove {"criterion": "<AC>", "record": "<record>"}` compares the figures |
| review | `mcp__plugin_bionic_core__review_add {"record": "<record>", "kind": "<evidence\|adversarial\|structure>", "reviewer": "<name>"}` records the question, the commit, the reviewer and the result, as the record states them; the reviewer's role is read from its agent entry and must be dealt the question. The record's lines are `steps/6.md`'s |
| declared check | `release-check: <command>` in `.bionic/config.yaml`, run with `BIONIC_CHECK_BASE`, `BIONIC_CHECK_HEAD` and `BIONIC_CHECK_TREE`; exit 0 passes; its words split on white space, so a check needing quoting is a script. The orchestrator types it exactly as `mcp__plugin_bionic_core__release_show {"part": "release-check"}` gives it, in the foreground on a clean tree, from the last release to the working head, and `mcp__plugin_bionic_core__release_check` reads that run and records it. The landing check, typed exactly as `mcp__plugin_bionic_core__task_show` gives it, holds `release-check:` in a landing worktree: it runs the code of the last release (or the commit `mcp__plugin_bionic_core__landing_set-check` named); the landing refuses when the check fails, or when it moved that worktree's HEAD or dirtied either worktree; nothing is merged. `landing-command:` runs the landing's own code in a worktree at the candidate, with `BIONIC_LANDING_BASE` and `BIONIC_LANDING_HEAD`; a non-zero exit or its first output line matching `landing-fail:` (else `^FAIL: `), ending it, returns the task. `generated <file>: <command>`, one line per file, is what the orchestrator types to make the file again when a landing's merge clashes only in files so named. `mcp__plugin_bionic_core__landing_set-check {"commit": "<commit>"}`, which asks by the prompt, records that the commit, the working head unless named, judges every landing and release check after it |
| declared tests | `test-command: <words>`, which run one test file named last, and `test-files: <pattern>` in `.bionic/config.yaml`: a command opening on the words is a test run. A `lockf` or `flock` in front comes off with its options and lock file. `heavy-commands: <words>, <words>` are a project's other heavy commands; a test run there stays a test run |
| landing | `mcp__plugin_bionic_core__landing_submit` and the hand landing (`mcp__plugin_bionic_core__landing_manual {"path": "<path>", "why": "<why>"}`) append one log entry per action to the run's record, never rewritten; a task's landing is the commit its last landing's log entry names. An unwritable record refuses the landing |
| queue | `mcp__plugin_bionic_core__landing_withdraw {"task": "<id>"}` takes a landing off the landing queue |
| declared debt | a brief's one `Lands-red: <name>.test.sh until <ext:slug\|approval:name>` with `Red-evidence: <path under record/>`, recorded by the agent start guardrail alone (`mcp__plugin_bionic_core__agent_add-files` cannot add them). `mcp__plugin_bionic_core__landing_submit` accepts that one suite red, every other suite green, when the evidence holds `head: <40-hex>` naming the head landed, and is recorded with its task, suite and token. It stays open until a regression or task evidence shows the suite green after the red landing (and after the named approval, for `approval:`); `mcp__plugin_bionic_core__run_advance {"steps": [8]}`, close-out, the integrate task and, from Step 6, the guardrail refuse while it is open |

**`working-branch:`** in the plan's frontmatter names the wave's branch: the rules at the end of a turn merge-base a task worktree against it, and the landing queue (`mcp__plugin_bionic_core__landing_submit`) merges a landed worktree into it. A plan naming none lands nothing: `mcp__plugin_bionic_core__landing_submit` refuses its worktrees and merges nothing into any branch.

## Design section authoring (the Step-2 back-half)

### The view menu

A design is several *views* of one change, and goes wrong less by a wrong answer than by a view nobody looked at. The first five are the parts of `### Architecture`, all owed under `architecture: required`:

- **Parts** — the modules, and what each owns;
- **Changes** — what is new, changed or deleted;
- **Connections** — boundaries, control flow, who calls whom;
- **Surfaces** — what a person or another tool meets: screens, APIs, hooks, CLIs, file formats, events;
- **Data** — the entities, their fields, types and identity; schema, transactions, migration;
- **runtime** — where it runs, in what process, under what lifecycle.

**The design names which views the change touches, and includes those.** A view excluded costs one clause — "no persistence: nothing is stored". **Silent omission is the failure the menu exists to prevent**: a view in neither list is itself the finding.

### The form menu

`steps/2.md` names the five rungs; this is how the suggested default is derived. Cheapest first:

- **design paragraph** in the session plan — the default at `scale: task`: what it touches, what owns the concept, what breaks if the assumption is wrong.
- **`## Design` section** in the design — the default at `scale: wave`, and the rung to beat: the design sits beside the requirements it answers.
- **standalone design doc** — when the design outlives its wave or several waves implement it; it is what a `design:` pointer resolves to.
- **structured models** — when topology is the hard part: the moment "who calls whom, in what order, across which process boundary" takes a paragraph, it wants a picture.
- **full Technical Design Document** — at momentous or cross-system scope, with readers who will never open the design.

**Derivation produces a suggested default, never a selection.** Scale gives the starting rung —
task to paragraph, wave to `## Design` section — and three signals move it up: a design several
waves will implement (standalone doc), topology prose would flatten (add structured models), a
cross-system surface with its own readership (full Technical Design Document). One signal moves
it down: a wave whose design is one decision wide gets a short section, not a doc. Print the
result in the frame with the one-line reason it was derived; the principal moves it up, moves it down,
or lets it stand.

**Nothing enforces the rung, deliberately:** the three-way guardrail accepts every rung, in place or by pointer.

### The ownership table

The load-bearing row of the section, and the only part later steps consume mechanically: the `structure` checks `reuse` and `one-site` anchor on the owner column, and the `structure` reviewer reads the agreement-test column back. Shape:

```
| concept | owning module (SSoT) | reuses | rendering surfaces | agreement test |
|---|---|---|---|---|
| the first-principles question | `FIRST_PRINCIPLES` in `payload/ts/messages/phrases.ts` | none fits: no other file states it | the pages rendered from it · the program's messages | `tests/developer-tools/render.test.ts` |
```

- **The `reuses` cell names the existing site the design reuses, or `none fits: <why>`.** Empty is a finding: the design never looked. A writing agent's `reuse:` report line answers the same question for each site the build added.
- **One row per concept rendered at more than one surface.** A concept in one place has nothing to disagree with.
- **The owner is a place, not a layer or a role.** "the governing-skill guardrail" is an owner; "the backend" is not. With no file, function or named constant to name, the concept has no owner yet — write that down as the finding.
- **Rendering surfaces include prose.** A constant read by two scripts and quoted in a doc has three surfaces, and the doc is the one that drifts, because nothing runs it.
- **The agreement test is a real hermetic test that fails when the surfaces disagree** — named, not a suite and not "covered by the unit tests". Name what a test leaves out rather than rounding up to "pinned"; a surface becomes pinnable by changing its format or by naming it in the same test as the origin. `none — <why>` is a legitimate cell (prose against prose has no seam to test), but the reviewer stops on it: give the reason.

### The Test design table

`## Test design` sits beside `## Design` in a wave-or-epic design; SKILL.md carries its contract. How to fill one in:

- **Approach is one line, and it is a design decision.** "Grep the rendered file for the six column headers" is an approach; "test it" is not. It names the seam the test reaches through, which is why the table is authored at Step 2, once the architecture has decided what is observable.
- **Test type is the ladder in words** — static · unit · hermetic · live · human, T0–T4 — because the Step-2 facts count types per requirement and `T0 T0 T2` tells a reader nothing. **measure** marks a number to come under (`steps/2.md`).
- **Test is `<file> § <title> → expected observation`,** both halves (`steps/2.md` says what the first names): a section alone is a thing you ran, an observation alone is a hope. The observation is what the terminal shows — `rc=2, stderr names AC-K2.3`, never `the guardrail works`.
- **Fails when names a PLANTED DEFECT, singular and specific.** "the code is broken" fails the column; "the `fails-when:` line is deleted from one AC block" passes it, because a writing agent can make that mutation and watch the test go red before the code.
- **A criterion that admits no "Fails when" goes back to Step 1.** A test rewritten around an unfalsifiable criterion buys a green that means nothing.
- **The gate reads Fails when.** From step 4 on, an empty one refuses the commit, naming the row. A waiver dissolves the obligation to RUN a test, never the obligation to have designed one.

## Close-out report (Step 9)

`steps/9.md` carries the terminal-disposition rule, rendered from `agents-src/blocks/terminal-disposition.md`; this is the authoring detail per part, and the report's bound.

**The report is the close-out message itself**, one turn, never a file.

**Ten parts, plain English, at the altitude of decisions:**

- **Goal** — what this run set out to do, in one sentence.
- **Accomplished** — what shipped, named plainly.
- **Deferred, with dispositions** — every finding that did not ship, each with its terminal disposition: DO-NOW (folded in, so none should be here), ACCEPT-CLOSED (won't-fix, with the one-line reason) or PROMOTE (its trigger event or chartered home, named). A finding with no disposition is the defect this template catches.
- **Special attention** — what the reader should look at closely before trusting the rest.
- **Material risks** — what could still go wrong, named, not hedged.
- **Challenges** — what made this run harder than the plan assumed.
- **Decisions** — the calls a later reader would want to know were made on purpose.
- **Success/failure answer** — one plain sentence: did this run meet its goal.
- **Learnings** — what the next run should carry forward.
- **Next** — the immediate next action, named.

**The anti-ceremony bound.** The whole report reads in the time it takes to read this paragraph twice. A per-AC breakdown, a restated matrix, a section per step's evidence or a sub-heading per finding is the same failure: confirmation dressed up as an audit. A part with nothing to say gets one clause ("no material risks"), not a heading. Plain English means no jargon a plain reader would look up.

**Archiving.** `archive-root:` (default `$HOME/bionic-archive`) and `archive-on-close:` (default `true`) in `.bionic/config.yaml` say where and whether Step 9 moves a closed run (`steps/9.md`).

`decision-line:` there (default 160) caps a decision's line.

**The released version.** An optional plan frontmatter field, `release: <version>`, names what the run released: `mcp__plugin_bionic_core__run_close-out` writes it into step 9's `delivered`, the epic row's version cell and the continuation header; with none, no version is written and the epic cell reads `—`.

## The start join

bionic's agents are started in the background, and Claude Code reports the new agent's id with the call that started it, so the two are joined by that call. An agent whose start is joined to no entry is an agent with no task.

## SDLC rulings

- **Deletion is not a task.** Deleting dead code the principal has ruled on is a few-line commit by the
  orchestrator, not a started task.
- **Approval steps are gate actions.** Ready tasks start up to capacity without asking. An approval
  is never put to the principal without the test results; which actions are the principal's, "Whose call it is"
  in `skills/decision/SKILL.md` says.
- **Late fixes get a fresh run.** A fix found after a run has closed becomes a fixit in a fresh
  canonical-sdlc run. It is never bolted onto the closed run, and a known defect blocks the
  push.
- **The doctrine is net zero.** The loaded set — `skills/canonical-sdlc/SKILL.md`, `skills/canonical-sdlc/steps/*.md`, `skills/canonical-sdlc/dispatch.md`, `skills/canonical-sdlc/operational-rules.md`, `agents/*.md` and `payload/context/*.md` — never grows: the commit guardrail sums its bytes before and after the staged change and refuses growth naming the delta and the files, unless the committing task reads an approval of `doctrine-growth` the run holds. A shrink passes silently. A sentence added here is paid for by a sentence removed.
- **A test proves a program.** A test proves what a program does, never what a document says: a check that pins the wording of doctrine or a file's size is refused at review as a defect, not accepted as evidence.
