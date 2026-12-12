---
governing-skill: agent-skills:documentation-and-adrs
sdlc-step: 7
epic: epic-23-bionic-tech-debt
wave: wave-57-own-rules-flat-cost
intent: build
rigor: double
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
status: Proposed (Step 7, 2026-12-05)
created: 2026-12-05
---
# ADR-103 — A ruling is given once

## Status

**Proposed** (Step 7, 2026-12-05). Written at Step 7 of wave 57, as its spec named it, from decisions D2 and D5 to D9, on the person's rulings "D1: 1" (the frame) and "D2: 1" (the time bar is a budget). Checked against `6b1cf255`, the head where the last build row landed and the one whole run passed, 81 suites of 81, and brought to `938cf650`, the head after the last fix row landed, where the fix rows touch it; T80 and T81 change nothing it decides. Reviewed whole at `6b1cf255` (`critic-adversarial.md`, `critic-structure.md`, both flag) and in piece over `6b1cf255..22d96132` (`critic-adversarial-r2.md`, `critic-structure-r2.md`, both flag); the reviews of the range after `22d96132` are listed in the 2.7.0 entry's reviews section. It extends ADR-102's part 3, "A count ends a release no larger than it began, unless the plan states the growth and the person approves it on the plan card": the approved plan now also states how far each budget may be overrun, and every budget is read from the text the approval kept. All six parts were built. The run that built them was driven by 2.6.0, so it wrote no overrun line, no standing approval and no amended landing of its own; the person's budget rulings were kept by hand five times, because no verb keeps the approved text again; and past the bar's rule no ask opens. Each is stated under Consequences.

**Amended by** ADR-119 (Proposed 2026-12-11), "A time limit shows and never refuses": the bar is deleted, so part 5
no longer holds, the bar is no longer one of the budgets in parts 1 and 3, and no suite's time refuses a landing. Part
6 no longer holds either: ADR-114 (Proposed 2026-12-11) takes a landing's suites from its own change, so the
`Lands-on:` list and `amend --lands` are deleted. The Decision below is as it was ruled; ADR-119 and ADR-114 state
what replaced it.

## Context

None of wave 56's six stops after the plan's approval was an ask the tool opened. Each was a refusal (the release check, the landing's time bar, the one-reader check) that the orchestrator then turned into a question for the person. A register of rulings read only where an ask opens would have met none of them.

Three of the refusals had the same shape. The size ceiling read the live plan, so a row could raise its own allowance by editing the plan. The time bar keyed a suite's cost by its command, so a suite the row never touched was refused on 1,257 seconds measured on a slow machine. And a row's landing suites could be changed only by hand.

## Decision

A ruling the person gives in advance is written once, in the run's log or the plan they approved, and read wherever it applies.

1. **One register, two readers** (D5). One `budget_rule` reader answers at every budget's refusal, and `owed_open`, where every ask opens, answers an ask a standing approval covers.
2. **A rule is read as approved** (D6). A budget's amount and its rule for an overrun are read from the plan text that the plan's approval kept, never from the live plan.
3. **Inside the rule a landing lands, numbered** (D2). A plan states `overrun-<budget>: <n>` beside a budget. Inside it the landing lands and leaves one `overrun` line naming the budget, the number and the row, and the release card lists each. Past it the landing is refused.
4. **A standing approval answers a put ask** (D7). It is recorded only as the person's reply to an ask that states the scope it will cover, lifted the same way, and listed with each use on the situation report and the release card. It never covers the seven acts that only the person may take.
5. **The bar keys cost by content** (D8). Each cost sample carries the suite file's content key. A suite the row does not edit never refuses it. An edited suite taken over the bar is an overrun under the bar's rule.
6. **A landing's entries change by one verb** (D9): `amend --lands+`, `--lands-` and `--lands <old>=<new>`.

## Consequences

- **The register is built as decided** (T2 to T7). `budget_rule` in `payload/scripts/lib/plan-read.sh` prints `<amount> <allowance> <source>` for six budgets: code, comment, tests, tools, unplanned runs and the bar. The plan card draws each with its rule and exits 64 on a budget stated with none. The size and unplanned-run refusals ask it (T3), and the release card lists every overrun line (T4).
- **The overrun line is written when the landing publishes** (T3, T9). As first built it was written at the check before the suites, so a landing that then failed left a line, and landing again left a second. A mutant pins the place.
- **Past the bar's rule no ask opens** (T9). The refusal names the split and `amend --lands` instead. The spec said one ask stands per budget; for the bar the act is the writer's, not the person's.
- **The bar's amount stays 600 seconds in the repository.** The installed copy that drove this run was raised by hand to 3,600 and then 14,400 seconds on the person's word.
- **A standing approval rides the `approval` kind** as `standing.<n>` (T5, T6). The scope travels in the ask's title, and only a reply typed after the ask counts. Coverage matches a whole name, never a prefix, and never covers `approve:standing.*` or the seven acts, which are checked again where the ask opens. `standing` is a verb only the orchestrator may run. The uses are folded in `lib/owed.sh` (T37), where D7 put them.
- **A covered ask is answered once and closed** (T77, the person's ruling D34, 2026-12-05). The walk found two faults in the cover as first built: it wrote a use on every call, so two rows waiting on one approval wrote two identical lines, and it returned before reading the ask's own round, so an ask opened before the approval was given stayed open and the tick said it was on the person. The cover now writes a use only when that approval's uses do not already hold the ask, and closes an open round with `reply=standing.<n>`, the shape `owed_close` writes and every reader of the register already takes; nothing in the tick or the situation report changed. One use is one ask: nothing but `owed_open` opens an ask round, and it asks the cover first, so under one standing approval a key has at most the one round that was open when it was given. A later approval is a new `standing.<n>` and writes its own use.
- **A covered dispatch was refused once before it passed.** The dispatch wall raised its finding before it asked `owed_open`, so the call that wrote the covering approval was itself refused. The person ruled it fixed in this wave (D25), and T64 has the wall open the ask first and read the approval again. Its case shows the approval line and no open ask; a whole admission in a live session is the walk's to show.
- **Cost is keyed by content** (T8). Neither the landing's bar nor the brief's refuses or drops a suite the row does not edit. The brief's bar judges only command entries, and its text does not yet state the new rule.
- **`amend --lands` writes `hand what=amend … lands=<old>><new>`** and refuses when no run is open (T10).
- **This run did not drive what it built.** The installed 2.6.0 drove it, and its judge held the release check of T1's commit, so T3's rules did not govern this run's own landings. The run's log holds no `overrun` line, no standing approval and no `amend … lands=` line. Each is proved by its suites at `6b1cf255` and by the walk. One part did run for real: the head's own release check read D31's allowance (below) from the approved text and printed `overrun: tests 141416/135000 · within 6500`.
- **No verb keeps the approved text again.** D6 binds every budget to the text the plan's approval kept, and that approval is recorded once. So each time the person ruled on a budget mid-run, the approved text was kept again by hand, declared with `bypass`, with the old text saved in the record: the rooms grown to fit the wave (D22); the code room written in by hand, because a room is approved only by the person typing its number (D23); the tests budget raised to 135,000, after `approve plan` refused "An approval is recorded once" (D27); seven `starts-raise:` lines added and nothing else (D28); and `overrun-tests: 6500` added to the header (D31). D31 is this record's mechanism used as designed: the allowance sits in the budget's own rule, so the card lists the excess as an overrun and no row's stated size was bent. A verb that keeps the approved text again on the person's typed words is carried to a later wave.
- **The run stopped for the person eighteen times after the plan's approval, against five**, by the tool's count of rounds answered. Five of them were the room for tests or code binding (D22, D23, D26, D27, D31) and one the start ceilings (D28): each a budget a rule for going over, given on the plan card, could have answered, had the run been driven by a release that reads one. The others were two fixes found mid-run (D24, D25), the identity leak (D29, D30), how the walk signs in (D32), and three gaps found by the walk and the criteria's map after the fix cap was spent, closed past it on the person's word (D33 to D35), one whole run more at the head after the fixes, asked by the person (D36), and the start ceilings' rule, replaced after review failed the first way a raise was kept (D37), and the fix of AC-12.2 and two missing cases after the first audit failed the wave (D38), none of which a ruling given in advance would have met.
- A row born after the approval states its `tests-adds:` in the live plan, which the line's judge read, while the head's own check read the approved text. The two disagreed by 6,416 characters for the last three fix rows until D31 was ruled.

## Alternatives rejected

- **A register read only where an ask opens.** It never sees a refusal, and all six of wave 56's stops were refusals.
- **A bar that reads only whether the row edits the suite.** It still refuses a row that edits one comment in a slow suite, for time the row did not add. Kept as the test in front of the content key.
- **A rule about a quiet machine for the bar.** The 1,257 seconds came from a machine that was slow, not loaded.
- **The landing contract read from the log.** The cleaner end state, at about two and a half times the cost of the verb, and two stores of one contract until the brief is read from the log too. Left for the wave that moves the brief.
- **Raising a row's `tests-adds:` in the approved text** to fit a ruled allowance (D31). It hides the overrun in a row's estimate, where the card cannot list it.
