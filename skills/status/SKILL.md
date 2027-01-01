---
name: status
description: 'Use when the principal asks where the run stands: /bionic:status, "status report", "status", "where are we", "how is it going", "what is left". Runs the status report''s tool on the bound plan, weighs the facts its sheet prints, and tells the principal where the run stands in plain words.'
layer: technique
needs: []
loading: deferred
---

# Status report

The status report is your answer to "where does the run stand": the handful of facts that change what the principal does next, said in your own words. The tool gathers the facts into a sheet; you weigh them and write the answer. The sheet is the only source of a fact: every number and state you give comes from it.

Typed as `/bionic:status`, it reports on this session's bound run and nothing else: a status report is about the run you are in.

The tool is `mcp__plugin_bionic_core__report_status`.

## The steps

1. Run the tool and read the fact sheet:

   ```
   mcp__plugin_bionic_core__report_status
   ```

   The sheet is input for you; never show it or paste it to the principal. A refusal (no plan bound, or a sheet the tool would not print because it would be false) is the answer: say it in one line and stop.

2. Weigh these questions against the sheet. Each fact states what it measures, its unit and its source after its value: read that before you use a number, and compare only measurements that share a unit. A task's sized minutes are never wall clock, so never set them against a clock time or an elapsed time.
   - **Pace.** Is the work running on pace? Compare `pace.work-landed` with `pace.time-used`: the share of the work landed against the share of the forecast time the run used, which is the time since the approval less the minutes it waited on the principal (`waste.waiting-on-you`). `clock.elapsed-share` is the same time by the wall clock alone; never grade the pace by it, and never count the wait against the run. Then compare `close.predicted` with the end in `clock.forecast`, and say why it moved: slower work, time spent waiting on the principal, or work added.
   - **The wait on the principal.** How long has the work waited on the principal (`waste.waiting-on-you`), and on which open questions? Say it as its own figure, never folded into slow work.
   - **Added tasks.** How many tasks were added since the approval, and why? Give the tasks planned, the tasks now and the added ones under each cause, as `work.by-cause` states them: a review finding, a red full test run, a break a merge let through, a design change the principal ruled, or the orchestrator's own call (each `own:` line: say it, its cause, minutes).
   - **Correctness.** Of the red tests, failed reviews and open findings, which matter and which are cosmetic?
   - **Waste.** What effort was lost to dropped tasks, discarded runs, or ready tasks left unstarted? `waste.narrow` is the minutes the machine had capacity while tasks waited, read from the loop's passes, or not measured when the record holds no pass's capacity reading; weigh it against the plan's width.
   - **Full test runs.** `tests.whole-run` and `tests.versions` say what the full test runs have proved: the newest version, the newest one a full test run proved, and whether one is due. A version with no result is unproven, never green. While a full test run is due or running no agent is started: say so, and name the agents a due run waits for, which `tests.versions` lists.
   - **Purpose.** What is the wave for, and is it on course? Weigh `run.goal:` against each `goal:` line's `for=` and status.
   - **Leverage.** What single thing would most change the outcome now?
   - **Change.** What is new since the last status report? What does the principal need to know that the numbers don't show?

3. Tell the principal where the run stands, in plain prose and a few short lines, in this order:
   - **First, what the principal should do now**, if anything: each open question that waits on them (`ask:` lines with `blocks=yes` first), what it holds, and your recommended answer. When nothing waits on them, say so and say what the run waits on instead. Never say nothing is pending while an `ask:` line waits on the principal.
   - **Then how it stands**: on pace or behind, and why, with the wait on the principal and the added tasks by cause as step 2 weighed them.
   - **Then the predicted close-out**: the time from `close.predicted` and what it depends on, the open questions `close.waits-on-you` names among it. When the sheet predicts none, say that and why.
   - **Then what is left**: the open tasks that matter, by their labels as the sheet's `task:` lines give them.

   A grade, A to F, may open the answer when it helps the principal read it at a glance. It is for the run, not the code, and pace sets it: on pace when `pace.work-landed` is at least `pace.time-used` (the time less the wait on the principal). **A**: on pace, correct, and nothing held on the principal. **B**: one thing held or slipping, with a clear way through. **C**: behind pace, or a real defect open. **D**: at risk of missing the close-out or shipping something wrong. **F**: stopped.

## The words

Every number you give is a value the sheet holds, beside the word the sheet sets it beside; when you are unsure which line a number belongs to, use words instead. Never print a register key (`waive:structure`) or a raw sheet field (`holds=`, `state=held`); name an open question by what it asks. Say "review", never "reading" or "reader". A goal nobody measures is "not measured".

## Open questions

Before you put any open question to the principal in chat, record it through its tool so the sheet reads it. Record a decision or a stop-rule call with `mcp__plugin_bionic_core__decision_put`, by its parts, as the `decision` skill gives them. Approvals and waivers are opened by the tools that raise them. An open question the sheet does not hold is one the principal cannot see is pending.

## The rules

- Every fact you state comes from the sheet; your judgment is in how you weigh and order them, never in a figure of your own.
- The tool first closes any open question whose decision the run's record already holds as ruled. Apart from that and the open questions you record, nothing here changes a plan, a record or a run.
