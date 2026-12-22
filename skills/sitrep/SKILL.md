---
name: sitrep
description: 'Use when the user asks where the run stands: /bionic:sitrep, "sitrep", "status", "where are we", "how is it going", "what is left". Runs the situation report''s verb on the bound plan, weighs the facts its sheet prints, and tells the user where the run stands in plain words.'
layer: technique
needs: []
loading: deferred
---

# Sitrep

The situation report is your answer to "where does the run stand": the handful of facts that change what the user does next, said in your own words. The verb gathers the facts into a sheet; you weigh them and write the answer. The sheet is the only source of a fact: every number and state you give comes from it.

Typed as `/bionic:sitrep`, it reports on this session's bound run and nothing else: a sitrep is about the run you are in.

`<plugin-root>` below is the plugin's root, two directories above this skill's own.

## The steps

1. Run the verb and read the fact sheet:

   ```bash
   bash <plugin-root>/hooks/session-poker.sh sitrep
   ```

   The sheet is input for you; never show it or paste it to the user. A refusal (no plan bound, or a sheet the verb would not print because it would be false) is the answer: say it in one line and stop.

2. Weigh these questions against the sheet. Each fact states what it measures, its unit and its source after its value: read that before you use a number, and compare only measurements that share a unit. A task's sized minutes are never wall clock, so never set them against a clock time or an elapsed time.
   - **Pace.** Is the work running on pace? Compare `pace.work-landed` with `pace.time-used`: the share of the work landed against the share of the forecast time the run used, which is the time since the approval less the minutes it waited on the user (`waste.waiting-on-you`). `clock.elapsed-share` is the same time by the wall clock alone; never grade the pace by it, and never count the wait against the run. Then compare `close.predicted` with the end in `clock.forecast`, and say why it moved: slower work, time spent waiting on the user, or work added.
   - **The wait on the user.** How long has the work waited on the user (`waste.waiting-on-you`), and on which asks? Say it as its own figure, never folded into slow work.
   - **Added tasks.** How many tasks were added since the approval, and why? Give the tasks planned, the tasks now and the added ones under each cause, as `work.by-cause` states them: a review finding, a red whole run, a break a merge let through, a design change the user ruled, or the orchestrator's own call (`run.so-far` names the rows made on that call).
   - **Correctness.** Of the red tests, failed reviews and open findings, which matter and which are cosmetic?
   - **Waste.** What effort was lost to dropped tasks, discarded runs, or ready tasks left unstarted? `waste.narrow` is the minutes the machine had room while rows waited, read from the loop's passes, or not measured when the log holds no pass's room reading; weigh it against the plan's width.
   - **Whole runs.** `tests.whole-run` and `tests.versions` say what the follower's own runs have proved: the newest version, the newest one a whole run proved, and the follower's state. A version with no result is unproven, never green. While a whole run is due or running no agent is started: say so, and name the agents a due run waits for, which `tests.versions` lists.
   - **Purpose.** What is the wave for, and is it on course? Weigh `run.goal:` against each `goal:` line's `for=` and status.
   - **Leverage.** What single thing would most change the outcome now?
   - **Change.** What is new since the last sitrep? What does the user need to know that the numbers don't show?

3. Tell the user where the run stands, in plain prose and a few short lines, in this order:
   - **First, what the user should do now**, if anything: each ask that waits on them (`ask:` lines with `blocks=yes` first), what it holds, and your recommended answer. When nothing waits on them, say so and say what the run waits on instead. Never say nothing is owed while an `ask:` line waits on the user.
   - **Then how it stands**: on pace or behind, and why, with the wait on the user and the added tasks by cause as step 2 weighed them.
   - **Then the predicted close**: the time from `close.predicted` and what it depends on, the asks `close.waits-on-you` names among it. When the sheet predicts none, say that and why.
   - **Then what is left**: the open tasks that matter, by their labels as the sheet's `task:` lines give them.

   A grade, A to F, may open the answer when it helps the user read it at a glance. It is for the run, not the code, and pace sets it: on pace when `pace.work-landed` is at least `pace.time-used` (the time less the wait on the user). **A**: on pace, correct, and nothing held on the user. **B**: one thing held or slipping, with a clear way through. **C**: behind pace, or a real defect open. **D**: at risk of missing the close or shipping something wrong. **F**: stopped.

## The words

Every number you give is a value the sheet holds, beside the word the sheet sets it beside; when you are unsure which line a number belongs to, use words instead. Never print a register key (`waive:structure`) or a raw sheet field (`holds=`, `state=held`); name an ask by what it asks. Say "review", never "reading" or "reader". A goal nobody measures is "not measured".

## Asks

Before you put any ask to the user in chat, record it through its verb so the sheet reads it. Record a decision or a stop-rule call with `decisions put D<n> '<what is decided>' <row>… --options <n>` (`--holds none` when it holds none). Approvals and waivers are opened by the verbs that raise them. An ask the sheet does not hold is one the user cannot see is owed.

## The rules

- Every fact you state comes from the sheet; your judgment is in how you weigh and order them, never in a figure of your own.
- The verb first closes any ask whose decision the run's log already holds as ruled. Apart from that and the asks you record, nothing here changes a plan, a record or a run.
