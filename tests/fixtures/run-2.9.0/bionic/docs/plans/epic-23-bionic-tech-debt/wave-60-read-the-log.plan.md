---
governing-skill: superpowers:writing-plans
sdlc-step: 3
epic: epic-23-bionic-tech-debt
wave: wave-60-read-the-log
intent: build
rigor: double
review-cadence: once
fix-policy: S1,S2-on
fix-cap: 8
fix-forecast: 6
scale: wave
scale-recommendation: "The charter the person approved on 2026-12-10 sets one release, 2.9.0, with nine ordered tasks that share one read path, so it ships with one review of the settled whole and one pull request. It is not an epic because nothing in it is carved into later waves, and not a task because it changes every reader of the stored summary across the hooks, the scheduler, the cards and the close."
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
working-branch: wave/60-read-the-log
integration-branch: main
base-sha: efd51c18
seed: ideas/bionic-2.9.0-read-the-log-charter.md
requirements: specs/epic-23-bionic-tech-debt/wave-60-read-the-log.requirements.md
spec: specs/epic-23-bionic-tech-debt/wave-60-read-the-log.spec.md
adrs: adrs/epic-23-bionic-tech-debt/adr-114-a-landing-runs-its-own-tests.md, adrs/epic-23-bionic-tech-debt/adr-115-a-design-call-is-challenged.md, adrs/epic-23-bionic-tech-debt/adr-116-the-log-is-the-only-record.md, adrs/epic-23-bionic-tech-debt/adr-117-a-slot-has-one-owner.md, adrs/epic-23-bionic-tech-debt/adr-118-standing-findings-have-one-owner.md, adrs/epic-23-bionic-tech-debt/adr-119-a-time-limit-shows-and-never-refuses.md
release: 2.9.0
regression: yes
unplanned-runs: 2
overrun-code: 80,000
overrun-tests: 260,000
overrun-tools: 4,000
overrun-runs: 1
goals: speed · 19 of 19 timed commands at or under their targets on both long logs (record/wave-60-read-the-log/numbers-at-head.md) ; stored · 0 reads of a stored summary by the timed commands (record/wave-60-read-the-log/kept-reads.md) ; size · under the code count at 3fa77a91d (record/wave-60-read-the-log/T14.md)
created: 2026-12-10
---

# Wave 60 — read the log, delete the summary, and guardrails the tool enforces (2.9.0)

## Goal

Complete bionic 2.9.0 as the spec of 2026-12-10 designs it. The measurement comes first, and the person approves a time target for each command before anything is built. Then a small timing suite replaces the slow cost suite, the two keys the constant checks need go in one file beside the log, the entry functions and the reader's folds are pointed at the log, three groups of readers are switched side by side, and both stored summaries are deleted. Two guardrails are built beside that: a slow suite is shown and refuses no landing, and the wall refuses a worker's `git stash`. One whole run, a comparison of answers, the walk, two reviews, the documents and the release end the wave, wave 59's four finished themes and small fixes included.

## Tasks

| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
| T1 | 4 | prototype | Numbers before the build. The scheduler's pass, the release card, the close and the per-call check are timed at this branch's start, at 2.6.0 and with the direct read tried as a throwaway, over a frozen copy of wave 59's log and over the long generated log; every timed command gets a target, with its program starts beside its seconds, the summary's share of 2.7.0's gain and an estimate of the build. It lands nothing. complexity: complex · adds: 0 | — | 180 | REQ-33 | .bionic/docs/record/wave-60-read-the-log/numbers.md, .bionic/docs/record/wave-60-read-the-log/T1.md, .bionic/docs/record/wave-60-read-the-log/prototype-read/wave-59-5925.log, .bionic/docs/record/wave-60-read-the-log/prototype-read/speed-over-log.sh, .bionic/docs/record/wave-60-read-the-log/prototype-read/speed-260.sh, .bionic/docs/record/wave-60-read-the-log/prototype-read/direct-read.sh, .bionic/docs/record/wave-60-read-the-log/prototype-read/runs.tsv | record/wave-60-read-the-log/T1.md |
| T2 | 4 | build | The timing suite replaces flat. One small suite times each of the nineteen commands over the long generated log against its approved target and holds the program-start ceilings 2.8.0 shipped; the slow cost suite is deleted. complexity: complex · adds: 0 · removes: 0 · tests-adds: 14,000 · tests-removes: 66,800 · tools-adds: 800 | T1, approval:targets | 150 | REQ-34, AC-34.2 | tests/time-target.test.sh, tests/lib/time.target, tests/flat.test.sh, tools/speed.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T2.md | record/wave-60-read-the-log/T2.md |
| T3 | 4 | build | Two keys beside the log. The run's step and state are kept in one small file beside the log, written with their log line under a lock, read by the per-call checks with no program, and rebuilt from the log when missing or wrong. complexity: complex · adds: 3,500 · removes: 600 · tests-adds: 6,000 | approval:targets | 150 | REQ-35, AC-35.1, AC-35.2, AC-35.3, AC-35.4 | payload/scripts/lib/keys.sh, payload/scripts/lib/log.sh, payload/scripts/lib/run.sh, payload/scripts/lib/slots.sh, payload/scripts/lib/proof.sh, tests/run-keys.test.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T3.md | record/wave-60-read-the-log/T3.md |
| T4 | 4 | build | Time refuses no landing. The landing's time rule and its budget are deleted, and one reader lists each suite whose last landing run took over ten minutes for the scheduler's output and the release card. complexity: complex · adds: 1,500 · removes: 3,000 · tests-adds: 4,500 · tests-removes: 5,000 | approval:targets | 140 | REQ-38, AC-38.1, AC-38.2 | payload/scripts/lib/line.sh, payload/scripts/lib/plan-read.sh, payload/scripts/card.sh, hooks/poker/tick.sh, hooks/poker/plan.sh, tests/slow-suite.test.sh, tests/landing-line-1.test.sh, tests/plan-page.test.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T4.md | record/wave-60-read-the-log/T4.md |
| T5 | 4 | build | The wall refuses the stash. The wall that sees every shell command refuses a real git stash, in any form, from any dispatched agent, and the one other command that empties the stash; a command that only names the words passes. complexity: complex · adds: 1,200 · removes: 100 · tests-adds: 4,000 | approval:targets | 100 | REQ-39, AC-39.1, AC-39.2 | hooks/bash-walls.sh, payload/scripts/lib/walls.sh, hooks/poker/proof.sh, tests/stash-wall.test.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T5.md | record/wave-60-read-the-log/T5.md |
| T6 | 4 | build | Entry functions read the log. The command's hold is filled by one read and one fold of the log, the entry functions return what they return today, and each answer the stored state held becomes a reader question worked out from standing facts. complexity: complex · adds: 9,000 · removes: 4,000 · tests-adds: 5,000 · tests-removes: 3,000 | T3, approval:targets | 240 | REQ-36, AC-36.2 | payload/scripts/lib/reader.sh, payload/scripts/lib/proof.sh, tests/reader.test.sh, tests/proof-at-head.test.sh, .bionic/docs/record/wave-60-read-the-log/T6.md | record/wave-60-read-the-log/T6.md |
| T7 | 4 | build | Reader core asks the log. Every reader of a stored summary in the proof library, the run predicate, the session's start and the session poker's own file asks a reader question. complexity: complex · adds: 4,000 · removes: 9,000 · tests-adds: 2,000 · tests-removes: 4,000 | T6 | 240 | REQ-36 | payload/scripts/lib/proof.sh, payload/scripts/lib/run.sh, payload/scripts/lib/worktree.sh, hooks/session-start.sh, hooks/session-poker.sh, tests/proof-at-head.test.sh, tests/run-mend.test.sh, tests/run-predicate.test.sh, tests/session-poker-5.test.sh, tests/release-check.test.sh, tests/lib/release-check.sh, .bionic/docs/record/wave-60-read-the-log/T7.md | record/wave-60-read-the-log/T7.md |
| T8 | 4 | build | Landing line asks the log. Every reader of a stored summary in the landing line, the units, the walls, the gate, the roster and the asks asks a reader question. complexity: complex · adds: 5,000 · removes: 7,000 · tests-adds: 2,000 · tests-removes: 2,000 | T6 | 240 | REQ-36 | payload/scripts/lib/units.sh, payload/scripts/lib/line.sh, payload/scripts/lib/walls.sh, hooks/bash-walls.sh, payload/scripts/lib/gate.sh, payload/scripts/lib/roster.sh, payload/scripts/lib/owed.sh, payload/scripts/lib/stop.sh, payload/scripts/lib/plan.sh, payload/scripts/lib/fill.sh, payload/scripts/lib/binding.sh, payload/scripts/lib/handoff.sh, tests/units.test.sh, tests/landing-line-2.test.sh, tests/door-landing.test.sh, tests/session-poker-3.test.sh, .bionic/docs/record/wave-60-read-the-log/T8.md | record/wave-60-read-the-log/T8.md |
| T9 | 4 | build | Scheduler verbs ask the log. Every reader of a stored summary in the situation report, the scheduler's pass, the release card, the poker's line and proof verbs and the close asks a reader question. complexity: complex · adds: 6,000 · removes: 8,000 · tests-adds: 2,000 · tests-removes: 2,000 | T6 | 240 | REQ-36 | hooks/poker/sitrep.sh, hooks/poker/tick.sh, hooks/poker/plan.sh, hooks/poker/line.sh, hooks/poker/proof.sh, hooks/poker/judge.sh, payload/scripts/card.sh, payload/scripts/close-out.sh, tests/release-approval-2.test.sh, tests/session-poker-4.test.sh, tests/stop.test.sh, .bionic/docs/record/wave-60-read-the-log/T9.md | record/wave-60-read-the-log/T9.md |
| T25 | 4 | build | The hold folds what is asked. A question that needs few kinds of line reads them with a short filter and holds nothing, the dry step's overlay refolds only the facts a pending line names, and the full fold is left to the reports, so the step-advance check and the line's check answer as before in less time. complexity: complex · adds: 3,000 · removes: 800 · tests-adds: 3,500 · born: own | T7, T8, T9 | 150 | REQ-34, REQ-36 | payload/scripts/lib/reader.sh, payload/scripts/lib/proof.sh, payload/scripts/lib/line.sh, tests/reader.test.sh, tests/proof-at-head.test.sh, tests/stop.test.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T25.md | record/wave-60-read-the-log/T25.md |
| T26 | 4 | build | The pass says its close. The scheduler's pass prints the predicted close it worked out whenever the longest chain was read, and says the chain could not be read only when it could not. complexity: standard · adds: 300 · removes: 100 · tests-adds: 1,500 · born: own | T9 | 45 | REQ-34 | hooks/poker/sitrep.sh, tests/session-poker-5.test.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T26.md | record/wave-60-read-the-log/T26.md |
| T10 | 4 | build | Both summaries deleted. The older stored answers, the compact state and lists, the fold that wrote them, their doors and the tests that planted them go; the close removes whatever an older version left beside a log, and the retired names are refused from then on. complexity: complex · adds: 800 · removes: 56,000 · tests-adds: 2,500 · tests-removes: 9,000 · tools-removes: 500 | T2, T3, T7, T8, T9, T25 | 150 | REQ-37, AC-37.1, AC-37.2, AC-37.3 | payload/scripts/lib/present.sh, payload/scripts/lib/log.sh, payload/scripts/lib/reader.sh, payload/scripts/lib/proof.sh, payload/scripts/one-reader-check.sh, tools/speed.sh, tests/time-target.test.sh, tests/lib/time.target, tests/run-keys.test.sh, tests/speed.test.sh, tests/reader.test.sh, tests/proof-at-head.test.sh, tests/run-mend.test.sh, tests/run-predicate.test.sh, tests/release-approval-2.test.sh, tests/session-poker-5.test.sh, tests/hook-timeout.test.sh, payload/scripts/close-out.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T10.md | record/wave-60-read-the-log/T10.md |
| T27 | 4 | build | The close sweeps its own. The close removes worker scratch folders only for a session bound to the run it closes; a close run under a session bound elsewhere, a test fixture's among them, removes nothing of that session's. complexity: standard · adds: 400 · removes: 100 · tests-adds: 2,000 | T10 | 60 | REQ-29 | payload/scripts/close-out.sh, tests/close-out-1.test.sh, tests/close-out.prelude.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T27.md | record/wave-60-read-the-log/T27.md |
| T28 | 4 | build | Delivered is read, not left. A run's delivered state is read from the answer the run's opening gives on every path, so a delivered run reads delivered whether its key file answered or the log did. complexity: complex · adds: 300 · removes: 200 · tests-adds: 1,500 · born: regression | T10 | 60 | REQ-5 | hooks/session-poker.sh, payload/scripts/lib/run.sh, tests/handoff-file.test.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T28.md | record/wave-60-read-the-log/T28.md |
| T29 | 4 | build | One name for a log. A reader takes a log by its address and answers it or refuses it by name; none reads a log it cannot join to a plan as empty, and a mutant that changes nothing fails its test. complexity: complex · adds: 400 · removes: 200 · tests-adds: 2,000 · born: regression | T10 | 75 | REQ-5 | payload/scripts/lib/reader.sh, payload/scripts/lib/line.sh, tests/landing-line-1.test.sh, tests/landing-line.prelude.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T29.md | record/wave-60-read-the-log/T29.md |
| T30 | 4 | build | Which commit a landing proves. The gate's suite plants events in the shape writers emit, and the five cases that still fail are traced to their cause and mended where it lives, so a head past a whole run reads covered by its rows' green suites. complexity: complex · adds: 600 · removes: 300 · tests-adds: 2,500 · tests-removes: 1,500 · born: regression | T10 | 120 | REQ-5 | payload/scripts/lib/proof.sh, tests/canonical-sdlc-evidence-gate-2.test.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T30.md | record/wave-60-read-the-log/T30.md |
| T31 | 5 | build | Audit log follows config home. The audit log and the permission answers log are written under the config home the tool reads everywhere else, and a test run writes neither under the person's own. complexity: complex · adds: 300 · removes: 100 · tests-adds: 2,000 | T30 | 75 | REQ-29 | payload/scripts/lib/root.sh, tests/run.sh, tests/permission-answer.test.sh, tests/canonical-sdlc-governing-skill.test.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T31.md | record/wave-60-read-the-log/T31.md |
| T32 | 5 | build | The wall refuses by the ref. A worker's git command that writes the stash or its reflog is refused whichever subcommand it uses, and the limits that remain are stated. complexity: standard · adds: 300 · removes: 100 · tests-adds: 1,200 · born: review | T30 | 45 | REQ-39 | payload/scripts/lib/walls.sh, tests/stash-wall.test.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T32.md | record/wave-60-read-the-log/T32.md |
| T34 | 5 | build | Held-by counts every run. The landing report names each row a landing waited behind from every run the log holds, whatever the suite is called and whenever its verdict was written. complexity: complex · adds: 500 · removes: 300 · tests-adds: 2,000 · born: own | T30 | 90 | REQ-36 | payload/scripts/lib/reader.sh, hooks/poker/line.sh, tests/landing-line-1.test.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T34.md | record/wave-60-read-the-log/T34.md |
| T33 | 5 | build | Nothing of the store is left. Code that only the deleted summary reached is removed, and the close drops the files an older version left for the run under whatever name that version gave them. complexity: complex · adds: 300 · removes: 11,000 · tests-adds: 1,500 · tests-removes: 500 · born: review | T30 | 120 | REQ-37, AC-37.2, AC-37.4 | payload/scripts/lib/reader.sh, payload/scripts/lib/log.sh, payload/scripts/lib/proof.sh, payload/scripts/lib/dispatch.sh, payload/scripts/lib/detect.sh, payload/scripts/lib/env.sh, payload/scripts/lib/ceilings.sh, payload/scripts/lib/line.sh, hooks/poker/plan.sh, tests/run-keys.test.sh, tests/reader.test.sh, tests/lib/seal-fixture.sh, tests/CENSUS.md, tests/lib/release-check.sh, tests/release-check.test.sh, payload/scripts/lib/walls.sh, .bionic/docs/record/wave-60-read-the-log/T33.md | record/wave-60-read-the-log/T33.md |
| T35 | 5 | build | A discard moves no time. The slow-suite line takes a suite's time from its newest verdict that stands, so a run that was killed neither names a suite nor drops one. complexity: standard · adds: 200 · removes: 50 · tests-adds: 800 · born: own | T30 | 40 | REQ-38 | payload/scripts/lib/line.sh, tests/slow-suite.test.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T35.md | record/wave-60-read-the-log/T35.md |
| T36 | 5 | build | Only reads pass the wall. A worker's git reflog command that names the stash or every ref passes only when its subcommand reads; every other subcommand is refused, the ones git adds later included. complexity: standard · adds: 200 · removes: 100 · tests-adds: 1,000 · born: review | T33 | 40 | REQ-39 | payload/scripts/lib/walls.sh, tests/stash-wall.test.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T36.md | record/wave-60-read-the-log/T36.md |
| T37 | 5 | build | Leftover words made true. Four places that still describe what this release changed say what the code does, and a missing home folder is answered quietly as before. complexity: standard · adds: 200 · removes: 200 · tests-adds: 600 · born: review | T33 | 40 | REQ-37 | hooks/canonical-sdlc-governing-skill.sh, skills/canonical-sdlc/diagrams/hook-chain.svg, payload/scripts/lib/roots.sh, hooks/poker/proof.sh, hooks/poker/judge.sh, tests/stop.test.sh, tests/canonical-sdlc-governing-skill.test.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T37.md | record/wave-60-read-the-log/T37.md |
| T38 | 5 | build | A git landing is the row's own. A row is counted as landed by a plain git merge only when the working branch took the row's own commits; a row tree that merely moved up to the working head is not a landing, and its later work lands through the line. complexity: complex · adds: 500 · removes: 200 · tests-adds: 2,500 | T37 | 90 | REQ-3, AC-3.1 | payload/scripts/lib/line.sh, tests/landing-line-3.test.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T38.md | record/wave-60-read-the-log/T38.md |
| T39 | 5 | build | Reflog writes are refused. A worker's git reflog command passes only when its subcommand reads; a subcommand that writes is refused whatever ref or option it names, so no spelling of the stash or of every ref gets by. complexity: standard · adds: 200 · removes: 300 · tests-adds: 1,000 · tests-removes: 600 · born: review | T38 | 40 | REQ-39 | payload/scripts/lib/walls.sh, tests/stash-wall.test.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T39.md | record/wave-60-read-the-log/T39.md |
| T40 | 5 | build | No commit, no landing. A row's own commits are the ones its tree made; a reflog entry that only moved the tree onto a commit made elsewhere, a fast-forward by any command, is never one of them. complexity: complex · adds: 300 · removes: 100 · tests-adds: 1,500 · born: review | T38 | 60 | REQ-3, AC-3.1 | payload/scripts/lib/line.sh, tests/landing-line-3.test.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T40.md | record/wave-60-read-the-log/T40.md |
| T24 | 4 | build | The chain's count is linear. The longest-chain forecast counts its rows without the pattern pass that costs nine seconds a call on a plan of a hundred rows, and prints the chain it printed before. complexity: standard · adds: 200 · removes: 150 · tests-adds: 1,500 · born: own | approval:targets | 30 | REQ-34 | hooks/poker/sitrep.sh, tests/session-poker-5.test.sh, tests/CENSUS.md, .bionic/docs/record/wave-60-read-the-log/T24.md | record/wave-60-read-the-log/T24.md |
| T11 | 4 | test | The whole run after the build. Every suite is run once on the working branch as the build left it, the first proof of this branch as a whole, so a break outside a row's own suites is found here and traced to its landing. | T2, T3, T4, T5, T6, T7, T8, T9, T10, T24, T25, T26 | 60 | REQ-4, REQ-5 | .bionic/docs/record/wave-60-read-the-log/T11.md | record/wave-60-read-the-log/T11.md |
| T12 | 5 | verify | The tally of 2.8.0. The orchestrator writes one record of the thirteen claims 2.8.0 made and the eight issues closed on 2026-12-07, each with its verdict and the events of wave 59's log or this run's that show it. · adds: 0 | T27, T28, T29, T30 | 60 | REQ-1, AC-1.1, AC-1.2 | .bionic/docs/record/wave-60-read-the-log/claims-2.8.0.md, .bionic/docs/record/wave-60-read-the-log/T12.md | record/wave-60-read-the-log/T12.md |
| T13 | 5 | verify | 2.8.0's card over wave 58. The release card is drawn by the installed 2.8.0 over a scratch copy of wave 58's run and set beside the five misreadings, one gone or remains line each. complexity: standard · adds: 0 · removes: 0 | — | 60 | REQ-12, AC-12.1 | .bionic/docs/record/wave-60-read-the-log/card-at-280.md, .bionic/docs/record/wave-60-read-the-log/T13.md | record/wave-60-read-the-log/T13.md |
| T14 | 5 | verify | Numbers at the settled head. Each timed command's seconds against its target on both long logs, the count of reads beside the log with its planted read, and the release's size count against the count at 3fa77a91d. | T27, T28, T29, T30, T32, T33, T34, T35, T36, T37 | 120 | REQ-34, AC-34.1, REQ-36, AC-36.1, REQ-37, AC-37.4 | .bionic/docs/record/wave-60-read-the-log/numbers-at-head.md, .bionic/docs/record/wave-60-read-the-log/kept-reads.md, .bionic/docs/record/wave-60-read-the-log/kept-reads-measure.sh, .bionic/docs/record/wave-60-read-the-log/T14.md | record/wave-60-read-the-log/T14.md |
| T15 | 5 | verify | Same answers, shown. The situation report, the release card, the scheduler's pass and the close's check are printed by this branch's start and by the head over the frozen copy of wave 59's log and the long generated log, and every difference is listed beside its cause. | T27, T28, T29, T30, T14, T32, T33, T34, T35, T36, T37 | 150 | REQ-36, AC-36.3 | .bionic/docs/record/wave-60-read-the-log/same-answers.md, .bionic/docs/record/wave-60-read-the-log/T15.md | record/wave-60-read-the-log/T15.md |
| T16 | 5 | verify | The walk. Through a nested session on a scratch project and a scratch home running this tree: a row lands on the suites its own change touches; a design call is put to the second opinion; a free message to a writer is refused; a worker's git stash is refused; a slow suite is shown and its row lands; the run's commands answer with no stored summary beside the log; and a row held for a fact owes nothing until the fact arrives. | approval:walk-sign-in, T27, T28, T29, T30, T31, T32, T33, T34, T35, T36, T37 | 180 | REQ-3, REQ-8, REQ-23, REQ-25, REQ-36, REQ-38, REQ-39 | .bionic/docs/record/wave-60-read-the-log/walk-2.md, .bionic/docs/record/wave-60-read-the-log/T16-2.md | record/wave-60-read-the-log/T16-2.md |
| T17 | 5 | verify | Criteria short of the walk. One record names every criterion the walk does not carry with a verdict and the log or record that shows it, wave 59's carried criteria by the test its spec names. | T12, T13, T14, T15 | 90 | REQ-1, REQ-2, REQ-3, REQ-4, REQ-5, REQ-6, REQ-7, REQ-8, REQ-9, REQ-10, REQ-11, REQ-12, REQ-13, REQ-14, REQ-15, REQ-16, REQ-17, REQ-18, REQ-22, REQ-23, REQ-24, REQ-25, REQ-26, REQ-27, REQ-28, REQ-29, REQ-30, REQ-31, REQ-32, REQ-33, REQ-34, REQ-35, REQ-36, REQ-37, REQ-38, REQ-39 | .bionic/docs/record/wave-60-read-the-log/criteria.md, .bionic/docs/record/wave-60-read-the-log/T17.md | record/wave-60-read-the-log/T17.md |
| T18 | 5 | verify | The criteria's record. The walk's criteria are added to the record and the walk's record gains its verdict table. | T16, T17, T38 | 30 | REQ-3, REQ-8, REQ-23, REQ-25, REQ-36, REQ-38, REQ-39 | .bionic/docs/record/wave-60-read-the-log/criteria.md, .bionic/docs/record/wave-60-read-the-log/walk.md, .bionic/docs/record/wave-60-read-the-log/T18.md | record/wave-60-read-the-log/T18.md |
| T19 | 6 | review | The auditor reads the whole. The auditor holds evidence over the settled whole, wave 59's landed rows included: is each criterion's proof honest at its tier, and was each planted failure red before its change. · questions: evidence | T14, T17, T18, T39, T40 | 120 | REQ-3, REQ-8, REQ-13, REQ-36, REQ-37 | .bionic/docs/record/wave-60-read-the-log/auditor-evidence-3.md | .bionic/docs/record/wave-60-read-the-log/auditor-evidence-3.md |
| T20 | 6 | review | The critic reads the whole. One critic holds adversarial and structure over the settled whole, from the 2.8.0 head to this one, and answers the first-principles check for each design call of this run by name. · questions: adversarial,structure | T27, T28, T29, T30 | 120 | REQ-3, REQ-8, REQ-13, REQ-36, REQ-37 | .bionic/docs/record/wave-60-read-the-log/critic-adversarial-3.md, .bionic/docs/record/wave-60-read-the-log/critic-structure-3.md | .bionic/docs/record/wave-60-read-the-log/critic-adversarial-3.md |
| T21 | 7 | doc | Six records and the entry. The six decision records the spec names are written at the settled head, the three they supersede or amend carry their note, and the 2.9.0 entry is written with its numbers, with the version in each file that states it. | approval:notes-2.8.0, T27, T28, T29, T30, T32, T33, T34, T35, T36, T37, T38, T39, T40 | 150 | REQ-15, REQ-17, REQ-30, REQ-37 | CHANGELOG.md, .bionic/docs/adrs/epic-23-bionic-tech-debt/adr-114-a-landing-runs-its-own-tests.md, .bionic/docs/adrs/epic-23-bionic-tech-debt/adr-115-a-design-call-is-challenged.md, .bionic/docs/adrs/epic-23-bionic-tech-debt/adr-116-the-log-is-the-only-record.md, .bionic/docs/adrs/epic-23-bionic-tech-debt/adr-117-a-slot-has-one-owner.md, .bionic/docs/adrs/epic-23-bionic-tech-debt/adr-118-standing-findings-have-one-owner.md, .bionic/docs/adrs/epic-23-bionic-tech-debt/adr-119-a-time-limit-shows-and-never-refuses.md, .bionic/docs/adrs/epic-23-bionic-tech-debt/adr-103-a-ruling-is-given-once.md, .bionic/docs/adrs/epic-23-bionic-tech-debt/adr-107-the-present-is-kept.md, .bionic/docs/adrs/epic-23-bionic-tech-debt/adr-110-the-kept-state-holds-answers.md, docs/adrs/adr-103-a-ruling-is-given-once.md, docs/adrs/adr-107-the-present-is-kept.md, docs/adrs/adr-110-the-kept-state-holds-answers.md, payload/.claude-plugin/plugin.json, payload/commands/help.md, payload/commands/version.md, payload/integrity/rendered.sha256, .bionic/docs/record/wave-60-read-the-log/T21.md | record/wave-60-read-the-log/T21.md |
| T22 | 8 | integrate | The pull request. The release card is drawn and the person approves on it; the orchestrator writes the summary and publishes as the repository's own account; the person merges on the host. | T18, T21 | 45 | REQ-5, REQ-12, REQ-16 | .bionic/docs/record/wave-60-read-the-log/pr-summary.md, .bionic/docs/record/wave-60-read-the-log/T22.md | record/wave-60-read-the-log/T22.md |
| T23 | 9 | close | The close. The continuation, with each finding disposed, each hand act counted, the numbers of the release, the tally of what 2.8.0 claimed, what is carried to issue 116, and how many design calls the second opinion objected to and the review failed. | T22 | 45 | REQ-1, REQ-8 | .bionic/docs/record/wave-60-read-the-log/continuation.md | record/wave-60-read-the-log/continuation.md |

## Assumptions

Kept in `record/wave-60-read-the-log/assumptions.md`, seeded from the requirements' Not Doing and the spec's Assumptions. Step 4 appends there before each commit.

The sizes in the task cells are drawn from the research's counts of functions and file sizes, not from a run. T1's estimate restates them, and a row whose size moves is changed by an edit before it starts.

This run is driven by the installed 2.8.0. Its landings still meet the time rule this wave deletes, so each new suite is a file of its own that runs under ten minutes, and `tests/flat.test.sh` is deleted by the first build row.

Every brief carries the person's standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form; a landing runs the tests of its own change and nothing wider.

Ruled by the person on 2026-12-11 at 6:27 AM PST, decision D3, in the words "D3: 1": this wave carries the allowances wave 59 was built under. The branch starts at wave 59's head, which stands 213,636 characters of tests and 46,214 of code above 2.8.0 and holds the dispatch check's ceiling at 142; `overrun-tests` and `overrun-code` above state how far past 2.8.0 the tests and the code may stand while the build runs, and the line below restates the ceiling wave 59's plan stated.

starts-raise: wall 142

## T1 — Numbers before the build

Research to read: `record/wave-60-read-the-log/research-measure.md`, whole; `research-summary-map.md` Q4 and Q5; `research-constant-checks.md` §2 and §3. Rulings: D1, D2, D17.

- Freeze wave 59's log first: the first 5,925 lines of `.git/bionic-seal/wave-59-trusted-flat-free.3590650724.log`, copied under the record's folder. The live file still grows.
- The long generated log is `fixture_run` with 100 rows and 11,700 lines, as the speed tool builds it.
- This branch's start is timed with `tools/speed.sh`. A copy of the tool under the record's folder is changed to time over a given log; the tracked tool is not edited by this row.
- 2.6.0 is timed with 2.6.0's own speed tool in a copy made by `git archive v2.6.0`, never a checkout or a worktree, and set beside wave 57's record of the same (`record/wave-57-own-rules-flat-cost/research-cost.md:58-72`). The three ways its tool differs are stated beside the figures.
- The direct read is a throwaway: the hold filled by one `reader_facts` over the log, and the scheduler's pass, the release card, the close's check and `run_open` asked of it. It ships nothing.
- Each figure is the least of at least five runs, with the machine's load and the cost of twenty program starts recorded beside it. `defender-guard status` is read before the first run and after the last.
- `numbers.md` holds: one row per key of `SC_CEILING` with seconds at 2.6.0, at this branch's start, with the direct read where tried, the target, the source of the target, and the program starts then and tried; the line `summary's share of 2.7.0's gain: …`; whether a raw second or a multiple of a reference timed in the same run was the steadier over the runs; and `## Estimate`, drawn from the 134 and about 45 functions the research lists.
- It runs no suite. It writes no ref in the real repository.

suites: none
lands-on: none the row writes records only

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider.

## T2 — The timing suite replaces flat

Research to read: `research-measure.md` §1, §2, §4 and §8; `numbers.md`. Rulings: D11.

- `tests/lib/time.target`: the unit on its first line, then `<command>\t<target>` for each key of `SC_CEILING`, the figures the person approved.
- `tests/time-target.test.sh`: (t1) each key within its target, the least of several runs over `fixture_run 100 11700`; (t2) a whole fold of the log planted in the tick turns it red; (t3) a key with no target turns it red. It takes over §BUDGET and §CEILING of `tests/flat.test.sh` unchanged in what they assert.
- The form of the comparison, raw seconds or a multiple of a reference, is the one `numbers.md` found steadier.
- `tests/flat.test.sh` is deleted, with its line in `tests/CENSUS.md`.
- `tools/speed.sh` gains only what the suite needs to take the least of several runs.
- Found by T1 (`T1.md`, concern 2): `sp_ready_setup` in `tools/speed.sh` links `.worktrees/01-T$n` even when that folder is missing, since a link may dangle, so its fallback never runs. The link is made only to a folder that exists. `prototype-read/speed-over-log.sh` shows the mend.
- Found by T1 (`numbers.md`, Addendum): against targets computed from 2.8.0, this branch misses about ten keys over the generated log until the chain's count is mended (T24) and the stored state is deleted (T10). So a line of `tests/lib/time.target` may carry a third field, an interim ceiling: the seconds this row measures for that key at its own landing, times 1.25. The suite holds a key at its interim ceiling while one is written and at its target otherwise, so a slowdown from today is red from this landing on. T10 deletes every interim ceiling, and from then on a line with a third field is red.
- guard's target is taken again by this row from a copy outside any `.bionic` path: T1's copies sat under one and timed the wall's refusal of the probe, not its usual path.
- The suite must finish under ten minutes at its own landing.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider.

## T3 — Two keys beside the log

Research to read: `research-constant-checks.md`, whole. Rulings: D4, D5, D6, D7.

- New `payload/scripts/lib/keys.sh`: the list of keys (`step`, `state`), `keys_read` with the shell's own `read`, `keys_write` through a temporary file and a rename, `keys_mend <step> <state>`. The file is `<copy>.keys`.
- `_log_put` (log.sh:52-57) takes the directory lock only when a line it is handed is a key event, appends, then writes the keys. It reads every line it is given: `poker_hold_put` hands it several.
- The lock is `_slots_lock`'s (slots.sh:122), moved where both can call it.
- `run_open` (run.sh:197-202) reads the keys file. A missing or unreadable file is rebuilt from the log first. A missing log reads `unlogged`; a run with no step reads step 0.
- The place that fills the command's hold calls `keys_mend`. T6 rewrites that place and keeps the call.
- `tests/run-keys.test.sh`: k1 to k4 of the spec's Test design. Each has its planted failure red first.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider.

## T4 — Time refuses no landing

Research to read: `research-guardrails.md` §1 to §5. Rulings: D12, D13.

- Delete `_line_too_long` (line.sh:1595-1623) and its call in `line_ready` (line.sh:1404-1408), the `bar` budget (plan-read.sh:421, :478-487) and the plan card's suite-bar line (card.sh:1728-1729). `LINE_SUITE_BAR` stays as the limit a slow suite is shown at. The gate's cost record is not touched.
- New `line_slow_open` beside `line_standing_open` (line.sh:340-343): each suite whose newest landing verdict records more than `LINE_SUITE_BAR` seconds in `actual=`, read through the reader.
- The scheduler's pass prints `slow <suite> <n>s at its last landing: over ten minutes, split it`; the card's fact is `slow-suite\t<suite>\t<n>`, drawn under Tests in the same words.
- `tests/slow-suite.test.sh`: s1 to s3. `tests/landing-line-1.test.sh` loses §TOO-LONG and §BAR-LOAD, and `tests/plan-page.test.sh` its RULE rows for the bar.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider.

## T5 — The wall refuses the stash

Research to read: `research-guardrails.md` §6 to §10. Rulings: D14.

- One arm of its own in `hooks/bash-walls.sh`, placed where a call that is no commit still reaches it, for an engaged session's call that carries an agent's id. It does not sit inside the arm that needs a roster.
- Screen with `case *stash*` first, so an ordinary call starts no program; then `git_argv_has_sub "$COMMAND" stash`, and a `git update-ref` whose arguments name `refs/stash`.
- Refuse through `fold_block` in the wall's voice: `bionic: stash refused — the stash is one shelf shared by every worker (commit on your own branch)`. The verb is `stash` and the line is 97 columns, because the refusal library takes a verb of lower-case letters and hyphens and a line of at most 100 columns; the detail under the line says the shelf is in the person's repository.
- `hooks/poker/proof.sh:1784` stops telling anyone to stash.
- `tests/stash-wall.test.sh`: w1 to w3, with `mk_repo` and `mk_payload` as `tests/background-suite-guard.test.sh` uses them.
- Returned from the line at 4e563fa09 for one thing that is this row's: the release check refuses seven fixture lines of `tests/stash-wall.test.sh:29` that also stand at `tests/background-suite-guard.test.sh:28` (`copy:d389dee87202`). The fixture is built from the shared home the suites already have (`tests/lib/bash-walls-world.sh`, or `tests/lib/world.sh`), never by a second copy and never by rewording the lines to slip the check; if no shared helper fits, the suite's fixture is written for what this wall needs, which is less than the guard's. The code and the assertions do not change. The same check's size and start-count lines are not this row's: they are the wave's allowances, which the person is ruling, and the writer does not answer them. The writer commits, runs `ready` once, and reports what it printed; a refusal that names only sizes or `starts-raise` is reported, not worked.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider.

## T6 — Entry functions read the log

Research to read: `research-summary-map.md` Q2, Q4 and Q5. Rulings: D2, D3.

- `_proof_facts_hold` (proof.sh:1327-1333) fills the hold from one `reader_lines` and one `reader_facts` over the log, never from a stored file. `_log_moved` still drops it on an append. No cache outlives the command.
- `reader_facts`, `_proof_facts`, `proof_facts_at` and `reader_fold_load` keep their names and what they return. `reader_main` stops asking `present_answer`.
- Each of the fifteen folds of the research's Q5 becomes a reader question over standing facts, one pass each, remembered in the hold through `_proof_derive`. Each returns what the stored record kind it replaces returned, so T7, T8 and T9 change a caller's source and not its parsing.
- `present.sh` stays whole and working until T10: readers not yet switched still load it.
- Found by T1 (`numbers.md`, Addendum 2): the hold's size decides the scheduler's pass, the release card and `current 6 --check`. Filled with every standing fact, its readers pay for twice the facts (the card's hold reads went from 23.5 MB to 33.9 MB) and all three miss 2.8.0's targets over the generated log before any question is asked. So the hold holds the facts its readers ask for, about what the stored facts part keeps today, and a question that needs a kind the hold leaves out reads it from the one pass that filled the hold, never from a second read of the log. `current 6 --check` has the least room (1.6 s over the generated log): its seconds over both logs go in this row's record before it queues, and a miss is reported to the orchestrator, not landed around.
- The list of questions and what each returns is written into this row's record before T7, T8 and T9 start; they read it.
- Found by T1 (`numbers.md`, "The direct read, as tried"; `T1.md`, concern 3): on wave 59's frozen log `reader_facts` keeps 5,024 standing facts where the stored facts part holds 2,539, because the store keeps hand, room, run, stop and ruling lines among its answers. A reader that counts kinds over `_proof_facts` must return what it returned before; this row's suite shows it for each such reader.
- Found by T1: the throwaway's fill cost 0.3 to 1.5 s a command and put `current 6 --check` over its target on both logs (2.40 s against 2.2 s, 2.04 s against 2.0 s). The fill this row builds is timed on that command over both logs before it queues, and the seconds go in its record.
- Only this row and T10 edit `tests/reader.test.sh`.
- First act, before any change: run `tests/run.sh --only run-mend.test.sh` once at the tree's base, which holds the two keys' landing. That suite tests `proof.sh` and the run's mend, which this row changes, and its run by the keys' writer was cut short when its tree was removed at the landing (165 rows had passed; the sections JUDGED and HELD were not reached). A red at the base is reported to the orchestrator at once with the failing rows, before the row's own work, and is not fixed in this row unless the orchestrator says so. The same suite is run again at the commit the row lands.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider.

## T7 — Reader core asks the log

Research to read: `research-summary-map.md` table 2b and 2c, the rows of proof.sh, run.sh, worktree.sh, session-start.sh and session-poker.sh; `T6.md`'s list of questions. Rulings: D3, D8.

- Every function of those files that reads `.present`, `.state`, `.lists` or the answer part asks the reader's question in its place.
- The row's record lists each function changed, and each of the research's rows it found needed no change.
- Found at the timing suite's landing: deleting `tests/flat.test.sh` took the only two tests of `release_base` in `payload/scripts/lib/worktree.sh` with it (RB-1, the nearest tag merged into the branch in one git start; RB-2, the same base found by walking each tag). They go back in, asserting what they asserted, in `tests/release-check.test.sh`; their text is in `git show f60318be8:tests/flat.test.sh`, lines 370 to 384. This row changes `worktree.sh`, so they are its tests.
- Every suite this row owes is run before `ready`: the landing removes the tree.
- The landing's lint returns a row whose change leaves a file's comment characters over a third of the file and above its base's share; five of this wave's six landed rows came back for it once. A new comment is one line saying the rule and its reason, and `tests/lib/lint.sh` is run on the commit merged into the working head before `ready`. The same landing refuses a message printed from two places and fixture lines copied from another suite: `bash tests/lib/copies.sh <the working head> HEAD` is run before `ready` too, and a copy is given one home, never reworded. The whole tree has about 2,600 characters of comment room left against its ceiling.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider.

## T8 — Landing line asks the log

Research to read: `research-summary-map.md` table 2b and 2c, the rows of units.sh, lib/line.sh, walls.sh, bash-walls.sh, gate.sh, roster.sh, owed.sh, stop.sh, lib/plan.sh, fill.sh, binding.sh and handoff.sh; `T6.md`'s list of questions. Rulings: D3, D8.

- Every function of those files that reads `.present`, `.state`, `.lists` or the answer part asks the reader's question in its place.
- The row's record lists each function changed, and each of the research's rows it found needed no change.
- Found at the timing suite's landing (`T2.md`, the table of interim ceilings): `ready` over the generated log takes 2.30 to 2.41 s on most runs at the wave head and 1.83 to 1.91 s on a few, against its target of 1.9 s. This row is where `ready` stops reading the stored summary, so its record gives `ready`'s least of five and its median over the generated log before it queues, taken with `tools/speed.sh`. A median over 1.9 s is reported to the orchestrator with where the time goes, not landed around.
- Every suite this row owes is run before `ready`: the landing removes the tree.
- The landing's lint returns a row whose change leaves a file's comment characters over a third of the file and above its base's share; five of this wave's six landed rows came back for it once. A new comment is one line saying the rule and its reason, and `tests/lib/lint.sh` is run on the commit merged into the working head before `ready`. The same landing refuses a message printed from two places and fixture lines copied from another suite: `bash tests/lib/copies.sh <the working head> HEAD` is run before `ready` too, and a copy is given one home, never reworded. The whole tree has about 2,600 characters of comment room left against its ceiling.
- Ruled at Step 4 on the writer's question: outside a hold the reader's kept question folds the whole log on every call, and `ready` and the line's check ask it many times in one process with no hold. The design has one memory for a command, the hold (`proof_hold_begin`, `proof_hold_end`, kept through `_proof_derive` and dropped when the log moves). `ready` and the line's check take it at their entry in `payload/scripts/lib/line.sh`, as the session poker's verbs do, and end it at their exit. No second keep is built: none in `reader.sh` keyed on the log's size, and none in a door of line.sh's own. `ready`'s two reads answered by short filters over one event kind stand as the writer planned, shown equal to the stored answers over both long logs. If the hold cannot serve a process that appends between its questions, the writer says why with the measurement before building anything else.
- Ruled again at Step 4 on the writer's measurement, in place of the hold for the line's check above: a plain hold in the check answers from a log other processes have appended to since (a row missing after another process's `ready`), because the check lives for minutes. The check holds no memory at all: it asks its kept questions bare, and each ask is right. What a bare ask costs is the kept fold's cost, and that is cut where the fold is, by the row after this one, which makes a kept question fold only its kinds of line. This row's record lists each kept question the check asks and how many times a row, for that row to read. `ready` is a short command and takes the plain hold at its entry and ends it at its exit, as the session poker's verbs do, so its three fills become one; the check it starts does not inherit the hold (`BIONIC_HELD` is not passed to the detached check). No `_PROOF_FRESH` is set by either.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider.

## T9 — Scheduler verbs ask the log

Research to read: `research-summary-map.md` table 2b and 2c, the rows of hooks/poker/sitrep.sh, tick.sh, plan.sh, line.sh, proof.sh, judge.sh, card.sh and close-out.sh; `T6.md`'s list of questions. Rulings: D3, D8.

- Every function of those files that reads `.present`, `.state`, `.lists` or the answer part asks the reader's question in its place.
- The row's record lists each function changed, and each of the research's rows it found needed no change.
- Every suite this row owes is run before `ready`: the landing removes the tree.
- The landing's lint returns a row whose change leaves a file's comment characters over a third of the file and above its base's share; five of this wave's six landed rows came back for it once. A new comment is one line saying the rule and its reason, and `tests/lib/lint.sh` is run on the commit merged into the working head before `ready`. The same landing refuses a message printed from two places and fixture lines copied from another suite: `bash tests/lib/copies.sh <the working head> HEAD` is run before `ready` too, and a copy is given one home, never reworded. The whole tree has about 2,600 characters of comment room left against its ceiling.
- Ruled at Step 4 on the writer's question: two readers in `hooks/poker/line.sh` fold a cut copy of the log (the landing report at an instant, and the hand-holds report up to an instant), and the reader's kept question takes only a plan or a run's log. The kept question takes the lines on stdin when its source is `-`, as `reader_ask_rounds -` already does: one arm in `_reader_kept_text` of `payload/scripts/lib/reader.sh`, with one case for it in `tests/reader.test.sh` beside the kept questions' cases. The two callers pass the cut lines; no caller redefines a reader function. This row may edit those two files for that arm and that case only, and it lands on `reader.test.sh` too.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider.

## T25 — The hold folds what is asked

cause: the hold is filled by folding every line of the log, and a kept question runs the whole state program over every line, whatever the command asks · belongs: the fill and the kept fold in reader.sh and proof.sh, which take the kinds of line from the questions asked · removes

Research to read: `check-floor.md`, whole (the answer, the numbers, section 3 "What the check needs", section 4 "The cuts", "Not tried"); the throwaway patches and `keptcmp.sh` in `check-floor/`; `T6.md`, the questions list; `numbers.md`, Addendum 2.

- Found by measurement after T6 landed: `current 6 --check` ran 2.43 to 2.60 s over the generated log against a 1.6 s target (2.8.0: 1.40 to 1.45 s the same hour), and with its two stored reads moved to the kept fold as T7 to T9 move them it ran 2.93 s, because the kept fold runs the whole state program over every line (0.75 s) to give the check 101 records that four kinds of line rebuild in 0.05 s.
- Advised to the person on 2026-12-11 and the row's design since: there are three ways to read a run and no fourth. A key, for a check that runs on every tool call. A short filter, for a question that needs one or a few kinds of line: it reads those lines from the log, holds nothing, and is right at every ask, as `ready`'s two reads are since T8. The one full fold in the command's hold, for a report that describes the whole run. The charter's section "One way to ask the log" says the same. The kept door (`reader_kept_read <plan> state|lists|answers`) stays for the reports and is not made general.
- The narrow askers become short filters over their kinds, each shown equal to the kept fold's records over both long logs, whole against filtered, red first for a filter that names too few kinds: the step-advance check's two reads (review proofs and landings: the proof, published, finding and cancel lines), and the line's check's asks listed in `T8.md`. The row's record lists every caller of the kept door that is left, and for each says which report it serves.
- The dry step's overlay refolds only the held facts whose kind a pending line names, and copies the rest in place.
- Not built, though this section first asked for it: a kept fold that reads by kind for any question, a kind set remembered per question, and a fill that follows the questions asked. That is a general query layer, and nothing on a timed path needs it once the narrow askers are filters.
- The four reports and the watch's first pass are being measured on the near-settled code (`broad-floor.md`, when it is written). What this row does for them is added here from that result; until it is, this row leaves them as they are and times them.
- Three throwaways showed the first three together at 1.88 to 1.90 s over the generated log and 1.66 to 1.69 s over the frozen log, the same bytes printed, on a machine running 12 to 15 % slow. What stands between that and 1.6 s is the fill's own per-line fold of the kinds the check does read (about 0.15 s), and the evidence gate's questions, which each cost more over the held facts than in 2.8.0 (0.15 s, cause not split out). Both are this row's to look at.
- The measure: `current 6 --check`, least of five over each long log, with `tools/speed.sh`, 2.8.0 timed in the same hour beside it, `uptime` beside each set. The row's record gives it at the row's base and at its head, and the same for the scheduler's pass, the release card, the situation report and resume, which ask kept questions too. A command still over its target is reported to the orchestrator with where its time goes before the row queues; it is not landed around.
- The answers do not change: each command's print over both long logs is the same bytes at the row's base and at its head, shown in the record.
- Every suite this row owes is run before `ready`: the landing removes the tree. `tests/lib/lint.sh` and `bash tests/lib/copies.sh <the working head> HEAD` are run on the commit merged into the working head first; a new comment is one line saying the rule and its reason.
- Found at T7's landing (`T7.md`, concern 1): `reader_kept` and `reader_kept_read`, given a run's log at its home copy's path, answer nothing with exit 0 where they should exit 2, unread, because only a `record/*/run.log` path is joined to a plan. No caller passes that path today. This row holds reader.sh: a log path the reader cannot join to a plan is unread (exit 2), never an empty answer, with one red-first case in `tests/reader.test.sh`.
- Found at T9's landing (`T9.md`, concern 1): `close-out.sh run` holds nothing and asks three kept reads, each a fold of the whole log. This row times the close over both long logs with the others and, where it is over its target or pays the fold three times, gives its questions their kinds; whether the close takes the hold as a short command is judged from the measurement and said in the record.
- A suite that plants a fault names the line it plants beside (`anchor insert <file> '<line>' …`), and the landing returns a row whose change moved that line (`anchor-moved`). Before `ready`: `grep -n "anchor " tests/*.test.sh` for each file this row changes, and a moved anchor is re-anchored in its suite, which is then run.
- Found at T8's landing (`T8.md`, "For T25"): the line's check holds no memory by ruling and asks nine bare state folds a row before any suite runs (about 0.48 s each over the generated log), and more per suite and at publish; it runs about 2.8 s longer a row than before. Each of those questions names its kinds here, and the check's seconds over the generated log, before and after, go in this row's record. `T9.md`'s table of seconds per key at its head is this row's starting figure for the broad commands.
- Standing red at the working head since T7 and T9 met on the line: `tests/stop.test.sh` READS2b asserts that the turn end reads the stored present at least once (`test 0 -ge 1`), and since T7 it reads none. Each row was green alone; neither ran the other's suite on the merge. The assertion is restated to what holds now, red first: the turn end reads no stored present, and its reads of the log are counted and bounded. This row's first act is that restatement, so the suite is green at its base before anything else changes.
- Standing red at the working head since T9 landed, found by this row's writer: `tests/proof-at-head.test.sh` FOLD-4 plants a failed fold in `reader_facts` and expects the hand-holds report to count it as unread (`2|0|1~0|1|0`); since T9 that report folds its cut of the log through the kept door, the plant is never reached, and the verb says "could not be read" once and exits 0. Ruled: the plant moves to the fold the report runs now, and a failed fold is unread for the report, with the count and the exit the test expected; if the verb exits 0 on a failed fold, that is fixed in `hooks/poker/line.sh`, red first by FOLD-4. Not landed red: this row lands the suite green.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider.

## T26 — The pass says its close

cause: `sitrep_gather` sets the close to "unknown: the chain could not be read" by default, and only the sheet's branch replaces it when the chain was read, so the scheduler's pass prints the default over a chain that read cleanly · belongs: `sitrep_gather` in hooks/poker/sitrep.sh, where the close is set for both modes from what `sitrep_chain` returned · removes

Research to read: `broad-floor.md`, the section "The tick's close line", with its logs `broad-floor/logs/closeline.log` and `closeline-trace.txt`.

- Found by measurement on 2026-12-11: over the generated run and over wave 59's frozen log, the scheduler's pass prints `close unknown: the chain could not be read` while `sitrep_chain` returns a chain with exit 0. 2.8.0 prints a close time on both. The line arrived with commit 14cf1298f, before this wave, and every commit of this wave's branch prints it.
- The pass prints the close it worked out whenever the chain was read, in the words the sheet uses; "could not be read" is printed only when `sitrep_chain` says unread, and a cycle keeps its own words.
- Red first, in `tests/session-poker-5.test.sh` beside the chain's tests: a plan whose chain reads, driven through the pass, prints a close time; a plan whose chain cannot be read prints the unknown line. Today the first is red.
- The pass's close over wave 59's frozen log and over the generated run goes in the row's record, before and after.
- Before `ready`: `tests/lib/lint.sh` and `bash tests/lib/copies.sh <the working head> HEAD` on the commit merged into the working head, and `grep -n "anchor " tests/*.test.sh` for sitrep.sh; a new comment is one line saying the rule and its reason; the suite is run before `ready`, because the landing removes the tree.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider; end no process by a pattern another worker's processes match.

## T10 — Both summaries deleted

Research to read: `research-summary-map.md` Q1 and Q6; `research-measure.md` §4 and §5. Rulings: D3, D10, D16.

- Delete `payload/scripts/lib/present.sh`, `log_answers_drop` and every caller, and what is left of the doors.
- The drop at a run's close or end removes every file whose name begins with the copy's name.
- `payload/scripts/one-reader-check.sh` gains every function and file name of both summaries on its retired list.
- `tests/time-target.test.sh` gains (o1): beside the log stand only the keys file and the copy's record, and no empty file. `tests/lib/time.target` loses every interim ceiling, and the suite gains (t4): a line with a third field is red. This row's landing is therefore the first at which every key is held at its approved target. `tests/run-keys.test.sh` gains (k5): a leftover summary changes no answer.
- The tests that plant or judge a summary go, as the research's Q6 lists them. `tests/speed.test.sh` B-SHELL-1 and `tools/speed.sh:84-85` and `:412` stop naming the stored file.
- `tests/hook-timeout.test.sh:6` names `flat.test.sh` in a comment; the comment says what holds now.
- Every suite this row owes is run before `ready`: the landing removes the tree.
- Found at T6's landing (`T6.md`, the line under its questions list): the reader's kept folds run three awk programs that still live in `present.sh`, and `READER_HOLD_IDS` repeats `PRESENT_IDS`. The three programs are the reader's now: they move into `reader.sh` whole, the repeated list goes, and only then does `present.sh` go. `tests/release-approval-2.test.sh:839` plants its mutant in one of them and follows it to its new home.
- The timing suite decides this row. With the interim ceilings deleted, a key over its target is red and is reported to the orchestrator with its least of five over both logs before the row queues: the orchestrator carries a miss to the person, and the row does not loosen a target, keep an interim ceiling or land around it.
- The landing's lint returns a row whose change leaves a file's comment characters over a third of the file and above its base's share; five of this wave's six landed rows came back for it once. A new comment is one line saying the rule and its reason, and `tests/lib/lint.sh` is run on the commit merged into the working head before `ready`. The same landing refuses a message printed from two places and fixture lines copied from another suite: `bash tests/lib/copies.sh <the working head> HEAD` is run before `ready` too, and a copy is given one home, never reworded. The whole tree has about 2,600 characters of comment room left against its ceiling.
- Found at T9's landing (`T9.md`, concern 2): `tests/release-approval-2.test.sh` rows CN-5, RUNS-4 and sd3 build the stored state through `present_at`. They assert what the card, the scorecard and the scheduler's pass read, so they are rewritten to plant their record in the run's log and keep their assertions; they are not deleted with the store.
- A suite that plants a fault names the line it plants beside (`anchor insert <file> '<line>' …`), and the landing returns a row whose change moved that line (`anchor-moved`). Before `ready`: `grep -n "anchor " tests/*.test.sh` for each file this row changes, and a moved anchor is re-anchored in its suite, which is then run.
- Found at T8's landing (`T8.md`, the timing of `ready`): `tools/speed.sh` restores its snapshot and starts the next run of `ready` while the last run's detached check is still running, so two runs in seven were void (`REFUSED reason=no-launch-row`). The tool waits for the check it started to end before it restores, and a void run is never counted as a time.
- Standing red at the working head, found at T26's landing: `tests/session-poker-5.test.sh` SA-UNTOLD (`expected '1 rc=0|0 rc=2', got '1 rc=0|1 rc=0'`), one of three cases there that load `lib/present.sh` (`T7.md`, line 49). The three are rewritten to plant what they plant in the run's log and keep what they assert, and the suite is green at this row's head. A case is deleted only if what it asserts is a fact about the store that no longer exists, and the record says which.
- Ruled by the person on 2026-12-11, decision D5, in the words "D5: 1": a target over the generated log compares both versions over the same log. Wave 59 changed the generator (663 carry asks where 2.8.0's run held 5, in the same 11,701 lines), and the targets approved at D2 for that log came from 2.8.0 over its own run. Five targets in `tests/lib/time.target` change, each 2.8.0's code timed over today's generated run (`broad-floor.md`, the table under "The answer") times 1.25, rounded up to 0.1 s. This table is copied, not worked out again:

  | key | 2.8.0 over today's generated run, s | target, s |
  |---|---|---|
  | tick | 6.62 | 8.3 |
  | sitrep | 4.56 | 5.7 |
  | card | 8.63 | 10.8 |
  | resume | 8.78 | 11.0 |
  | watch-cold | 8.28 | 10.4 |

  The other fourteen keys keep the numbers approved at D2. No new measurement is run for them. If one of the fourteen is over its target with the interim ceilings gone, 2.8.0's code is timed over the same generated run for that key alone, least of five, with `broad-floor/xbuild.sh`, and its target is that figure times 1.25, rounded up to 0.1 s; the row's record gives both figures and the log, and the orchestrator is told which keys were taken again before the row queues. `check` is expected to be one (1.76 s at T25's head against 1.6 s). A key still over a target taken that way is reported to the orchestrator and is not landed around. The target file's header says the rule in one line: a target is 2.8.0 over the run this suite generates, times 1.25, and a change to the generator means the baseline is taken again.
- Found at T25's landing (`T25.md`, concern 2): `close-out.sh run` asks three whole kept folds outside a hold. A command reads the whole log once: the close is a short command and takes the plain hold at its entry and ends it at its exit, as `ready` does since T8, so the three become one. Its seconds over both long logs, before and after, go in the record.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider.

## T24 — The chain's count is linear

cause: `sitrep_chain` counts its rows' lines by deleting every other character with a pattern substitution, which bash does in time that grows with the square of the bytes · belongs: the first line of `sitrep_chain` in hooks/poker/sitrep.sh, where the count is taken · removes

Research to read: `numbers.md`, "The chain, pinned" and "The throwaway fix, timed"; `prototype-read/chain-fix.sh`.

- Found by T1. The count arrived with commit 14cf1298f, after 2.8.0. On wave 59's plan (65,394 bytes of rows) it costs about 9 s a call and the scheduler's pass calls it twice: the pass, the situation report, resume and the watch's first pass take 22 to 25 s there against 3.5 to 6.3 s at 2.8.0.
- The count is the same number as today (the rows' lines, 1 for no rows), taken with no program started and in time that grows with the bytes, not their square. The throwaway used a `read` loop; the writer may choose another form that holds the same three things.
- Red first, in `tests/session-poker-5.test.sh` beside the chain's own tests: over rows of 64,000 bytes or more, `sitrep_chain` answers in under two seconds and prints the chain the old count printed. Today it takes about nine.
- `sitrep_chain` prints the same line as before on wave 59's plan, the generated plan and this wave's plan; the three lines are in `numbers.md` and go in the row's record again from the landed code.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider.

## T27 — The close sweeps its own

cause: the close sweeps the scratch folder of whichever session runs it, and judges that folder by the roster of the project being closed, so a session bound to another run loses every worker's folder there · belongs: `act_tmp` in payload/scripts/close-out.sh, where the sweep begins: a session's scratch is the close's to sweep only when that session is bound to the run being closed · removes

- Found on 2026-12-11 while the whole run was going: a worker's folder under `$TMPDIR/bionic-scratch-$UID/<this session's id>/` was gone within a minute. `run_close` in tests/close-out.prelude.sh pins neither the session id nor TMPDIR, so every fixture close that reaches `act_tmp` runs under the live session's id; `act_tmp` calls `scratch_home "$CO_SID"` and `_co_tmp_scratch` removes every folder no open row of the fixture's roster names. The scratch home moved to the temp folder in commit 8cf1ba027; before it, scratch lay inside the project and a fixture could not reach it.
- The rule: the close sweeps a session's scratch folder only when that session is bound to the plan being closed, read the way the rest of the close reads the binding. A session that is unbound, or bound to another plan, has nothing swept, and the close says nothing about it.
- Red first, in tests/close-out-1.test.sh beside the scratch cases (1h): a close run under a session id that is not bound to the fixture's run leaves that session's folders, closed-looking or not; a close run by the bound session still removes its closed agent's folder, keeps its open agent's and leaves another session's. Today the first is red. The case sets TMPDIR to the sandbox, so the test itself reaches no real folder.
- `run_close` pins TMPDIR to the sandbox as `run_close_as`'s scratch case does, so no fixture close reads the user's temp folder at all; this is a second guard, not the fix.
- Proof at the real layer, in the row's record: a marker folder made by hand under a scratch copy of the home for an unbound session id survives the suite; with the guard taken out (a mutant) it is removed.
- Before `ready`: `tests/lib/lint.sh` and `bash tests/lib/copies.sh <the working head> HEAD` on the commit merged into the working head, and `grep -n "anchor " tests/*.test.sh` for close-out.sh; a new comment is one line saying the rule and its reason; the suite is run before `ready`, because the landing removes the tree. The comment share of a changed file is judged on the merged tree: count it the way the lint does against the working head before `ready`.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider; end no process by a pattern another worker's processes match; write no file under /tmp.

## T28 — Delivered is read, not left

cause: `run_open` used to leave the run's place in `_PROOF_PLACE` as a side effect of folding the log, and `plan_delivered` reads that side effect; since the key file answers first, `run_open` returns without folding and the variable stays empty, so a delivered run reads as not delivered · belongs: the answer `run_open` gives is its contract, stated once where it is defined, and every caller reads that answer; no caller reads a variable a fold happened to set · removes

Research to read: `T11.md`, the handoff-file part, with `repro/pd-probe.sh` and `fix-hf.log` in T11's scratch folder (`.bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T11/`).

- Traced on 2026-12-11: tests/handoff-file.test.sh D1c, D2c, OW3d, OW4 and RC2b went red at f60318be8. `plan_delivered` (hooks/session-poker.sh) gives `rc=0 state=delivered` on the first call and `rc=1` on the second, once the key file exists; the handoff then writes the document of a session with no run.
- The whole class, not the one line: list every reader of `_PROOF_PLACE` and of any other variable `run_open` or its fold sets, in hooks/ and payload/scripts/, and say for each whether it reads after a call that the key file can now answer. Each one that does is mended the same way. The list goes in the row's record, the ones left alone with the reason.
- `run_open` states in its comment what it leaves for a caller on both paths, in one line, and leaves the same thing on both.
- The red tests are the five cases above; add one case that asks twice, so the second answer comes from the key file, beside a case where the key file is absent and the log answers. Both read delivered.
- Before `ready`: `tests/lib/lint.sh` and `bash tests/lib/copies.sh <the working head> HEAD` on the commit merged into the working head, and `grep -n "anchor " tests/*.test.sh` for each file changed; the comment share of a changed code file is judged on the merged tree, so count it the way the lint does against the working head; a new comment is one line saying the rule and its reason; the suite is run before `ready`, because the landing removes the tree.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider; end no process by a pattern another worker's processes match; write no file under /tmp.

## T29 — One name for a log

cause: a run's log has two names, its address under the record and the path of the copy the tool keeps, and since the readers ask through `_reader_plan_of` only the address joins to a plan, while `line_held` admits either; a reader handed the copy's path answers as if the log were empty · belongs: the reader's door: a log is named by its address, and a name the reader cannot join to a plan is refused with exit 2 and its words, never read as empty · removes

Research to read: `T11.md`, the landing-line-1 parts, with `fix-ll1.log` and `fix2-ll1.log` in T11's scratch folder.

- Traced on 2026-12-11: tests/landing-line-1.test.sh ORDER-1, ORDER-2 and (lg3) went red at e2b87894f; `units_record_landings` answers `[]` for the copy's path and `[1:T3:c3]` for the address. (u2m) went red at 91cdcfa42: its mutant edits `line_ready`, and the guard it removes now lives in `_line_ready`, so the mutant changes nothing.
- The rule: one name. No decoding of the copy's file name back to an address is added, and the copy record beside it is not read for this. First list every caller, in hooks/ and payload/scripts/, that hands a reader a log, and say which name each passes. If any production caller passes the copy's path, stop and report it before changing anything: the ruling assumes none does.
- A reader handed a path that joins to no plan exits 2 and says which path and why. A red case first: the copy's path gets exit 2 and the words, not an empty answer. ORDER-1, ORDER-2 and (lg3) hand the address and assert what they asserted.
- (u2m): the mutant aims at the function that holds the guard. In tests/landing-line.prelude.sh, a mutant whose edit changes no byte of its target fails the case by name; shown once in the record by aiming it back at `line_ready`.
- Before `ready`: `tests/lib/lint.sh` and `bash tests/lib/copies.sh <the working head> HEAD` on the commit merged into the working head, and `grep -n "anchor " tests/*.test.sh` for each file changed; the comment share of a changed code file is judged on the merged tree, so count it the way the lint does against the working head; a new comment is one line saying the rule and its reason; the suite is run before `ready`, because the landing removes the tree.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider; end no process by a pattern another worker's processes match; write no file under /tmp.

## T30 — Which commit a landing proves

cause: the suite's fixture writes sixteen events in a line shape no writer has emitted since before 2.6.0, and the state fold the proof readers moved onto reads only the current shape, so eighteen cases fail on the fixture; five more (HL-5d, HL-6, X7-1, PA-1, PA-2) fail for a second cause from the same move, not yet proven, where the fold's landing records and the older landed record name different commits for one landing · belongs: the fixture belongs in the shape writers emit; the second cause belongs wherever the trace shows the two records disagree, and is named before it is mended · removes

Research to read: `T11.md`, the evidence-gate-2 part, with `fix-eg2.log` and the logs at ade12e7c9 and c2367d256 in T11's scratch folder.

- Traced on 2026-12-11: tests/canonical-sdlc-evidence-gate-2.test.sh has 23 failing cases at this head, standing since the commit ade12e7c9 that reached this branch from the work it began on; it is green at c2367d256, the commit before.
- First the fixture: the sixteen `line/v1|ev=` lines are written as `run/v1|ev=` events, in the shape the writers emit today (use the fixture's own writer functions where they exist, not hand-typed lines). The fold is not taught the old shape. Expected: eighteen cases green, five red.
- Then the trace, before any code changes: run HL-6 at ade12e7c9 and at c2367d256 in scratch copies and find the first reader whose answer differs. State the cause in the record as one sentence with the two answers side by side, and message the orchestrator with it and the file it lives in before mending: the row's Files are widened to that file then, and the mend is ruled then.
- What must hold when the row lands: a head past a whole run reads covered when each commit since is proved by its row's green suites or excused, and unproved when one is not; the five cases assert that and are green; no case is deleted or loosened to get there.
- This is the reading the next release's own runs depend on at their Step 7 and Step 8, so a case that cannot be made green is reported with its cause, never landed around.
- Before `ready`: `tests/lib/lint.sh` and `bash tests/lib/copies.sh <the working head> HEAD` on the commit merged into the working head, and `grep -n "anchor " tests/*.test.sh` for each file changed; the comment share of a changed code file is judged on the merged tree, so count it the way the lint does against the working head; a new comment is one line saying the rule and its reason; the suite is run before `ready`, because the landing removes the tree.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider; end no process by a pattern another worker's processes match; write no file under /tmp.

## T31 — Audit log follows config home

cause: `audit_path` builds its folder from `$HOME/.claude` while every other file the tool writes under the config home asks `claude_home`, so a session or a test that names another config home still writes the audit log and the permission answers log under the person's own · belongs: `audit_path` in payload/scripts/lib/root.sh asks the one function that names the config home; `answers_path` follows it · removes

suites: permission-answer.test.sh, canonical-sdlc-governing-skill.test.sh, canonical-sdlc-evidence-gate.test.sh, grant.test.sh, farm-out-reminder.test.sh
lands-on: permission-answer.test.sh, canonical-sdlc-governing-skill.test.sh

Ruled by the person on 2026-12-11, decision D7, option 1: both logs follow the config folder setting like everything else; someone who sets a config folder of their own gets these two logs there.

- Found on 2026-12-11 while the walk was staged: hooks in a nested session whose config home is a scratch folder would still write `~/.claude/logs/<project>-<sum>/sdlc-audit.md` and `permission-answers.log`. The same cause has left 2,434 folders under the person's `~/.claude/logs`, most named for test fixtures.
- The rule: the audit folder is `<the config home>/logs/<slug>/`, the config home being what `claude_home` answers. With no config home named it is `$HOME/.claude`, as today, and the function still answers rc 1 when there is neither. No second way to name the folder is added.
- Red first: with a config home named and HOME elsewhere, a finding and a permission answer are written under the config home and nothing appears under HOME; today both land under HOME. A case with no config home named writes where it does today.
- The test runner: every suite is started with a config home of the run's own, under the run's folder, unless the suite names one itself, so a suite that pins nothing writes no folder under the person's home config. Say in the record which variable the runner sets and why that one. Before changing the runner, list the suites that read the config home without pinning it (grep for the functions that ask `claude_home` and for what each suite exports) and say what each will now read; if one needs the person's real config home to pass, stop and report it.
- Proof at the real layer, in the record: the count of folders under the person's `~/.claude/logs` before and after running the five suites above at the base, and before and after at the row's commit. Read the folder's listing only; open no file in it and remove nothing.
- Before `ready`: `tests/lib/lint.sh` and `bash tests/lib/copies.sh <the working head> HEAD` on the commit merged into the working head, and `grep -n "anchor " tests/*.test.sh` for each file changed; the comment share of a changed code file is judged on the merged tree, so count it the way the lint does against the working head; a new comment is one line saying the rule and its reason; the suites are run before `ready`, because the landing removes the tree.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider; end no process by a pattern another worker's processes match; write no file under /tmp.

## T32 — The wall refuses by the ref

cause: the stash wall recognises a stash by the name of the subcommand, `stash` and `update-ref` naming `refs/stash`, while `git reflog delete` and `git reflog expire` write the same ref's reflog and pass · belongs: `_wall_stash_run` in payload/scripts/lib/walls.sh: what is refused is a git command that writes `refs/stash` or its reflog, named by the ref, whichever subcommand carries it · removes

Research to read: `critic-adversarial.md`, finding 1, with its probe `stash-probe.sh` and log in the critic's scratch folder (`.bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T20/`).

- Found by the review on 2026-12-11: `git reflog delete refs/stash@{0}` and `git reflog expire --expire-unreachable=now refs/stash` remove stash entries and the recogniser answers rc=1 for both.
- Red first, in tests/stash-wall.test.sh beside the recogniser's cases: each of the two forms, with `stash` and with `refs/stash` as the ref's spelling, is refused for a worker with the wall's own refusal line; a `git reflog` command that names another ref, and `git reflog show refs/stash`, which reads, are not refused.
- The recogniser's arms stay one `case`; no second recogniser is written beside it.
- The limits that remain are the two the design already names: a stash inside a command substitution and one behind a git alias. The row's record says so in one sentence the release notes can quote.
- Before `ready`: `tests/lib/lint.sh` and `bash tests/lib/copies.sh <the working head> HEAD` on the commit merged into the working head, and `grep -n "anchor " tests/*.test.sh` for walls.sh; the comment share of walls.sh is judged on the merged tree, so count it the way the lint does against the working head; a new comment is one line saying the rule and its reason; the suite is run before `ready`, because the landing removes the tree.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included, and so is every command this row teaches the wall to refuse: test them only against the recogniser and in a scratch repository; a landing runs the tests of its own change and nothing wider; end no process by a pattern another worker's processes match; write no file under /tmp.

## T34 — Held-by counts every run

cause: the landing report's held-by is settled when a row's landing is folded, from run intervals the fold prunes as it goes: a suite whose name holds a hyphen is split on the hyphen, so its run reads as ended at zero and is pruned, and a holder whose verdict is written after the held row landed is never seen · belongs: held-by is a question for the time the report is drawn, over every run the log holds; the fold keeps no interval for it · removes

Research to read: the trace in T15's scratch folder (`.bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T15/`): `rn/walk.log` (each commit's render), `rn/out/v280-fresh.txt` (the version before, folding afresh with no stored state: the answer to match), `rn/out/head-fix.txt` (a trial that mends only the hyphen), and `rn-setup.sh`, `rn-run.sh` for how a render is made over a scratch copy of this run's log without touching the real one.

- Traced on 2026-12-11: over this run's log, the report names no holder for T3, T24 and T25, where the log's own lines show each waited at the admission controller behind another row's suite (T4's plan-page and landing-line-1, T2's time-target, T26's session-poker-5). The change came in with commit df1c10ac2, before this branch; `payload/scripts/lib/reader.sh` near line 508 is the split.
- What must hold: over this run's log and over the frozen copy of the earlier run's log, the held-by column equals what the version before prints afresh, row for row. A suite named with a hyphen and a holder whose verdict comes after the held row's landing are each a red case first, in tests/landing-line-1.test.sh beside the report's cases.
- Three ways to read and no fourth: the report is a command, so held-by is worked out in the command's hold from the lines it already read, or by one short filter over the run and wait lines; no interval is stored for it and no second pass over the whole log is added. If the fold's pruned intervals then serve nothing else, they go.
- Program starts: the report's command and `card` are counted before and after with tools/speed.sh; none rises above payload/scripts/lib/ceilings.sh. A rise is reported with what it buys, not landed.
- Another row is deleting dead code from reader.sh at the same time (the kept fold's answers program near lines 299 to 388, the resume arms near 566 to 581, the questions near 659 to 684). Keep this row's edit to the landing record and the split; expect a merge.
- Before `ready`: `tests/lib/lint.sh` and `bash tests/lib/copies.sh <the working head> HEAD` on the commit merged into the working head, and `grep -n "anchor " tests/*.test.sh` for each file changed; the comment share of a changed code file is judged on the merged tree, so count it the way the lint does against the working head; a new comment is one line saying the rule and its reason; the suite is run before `ready`, because the landing removes the tree.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider; end no process by a pattern another worker's processes match; write no file under /tmp.

## T33 — Nothing of the store is left

cause: when the stored summary was deleted, the programs that folded it were moved into the reader whole, with the parts that parsed the stored file and an answers part no caller asks any more, and the close drops an older version's files only under the name this version gives them · belongs: the reader holds only what a caller reaches, and `log_copy_drop` in payload/scripts/lib/log.sh drops every record that names the plan being closed, with that record's files · removes

suites: reader.test.sh, release-check.test.sh, run-keys.test.sh, run-mend.test.sh, close-out-1.test.sh, session-poker-6.test.sh, time.test.sh, log.test.sh, stash-wall.test.sh
lands-on: reader.test.sh, release-check.test.sh

Research to read: `critic-adversarial.md` findings 2 and 3, `critic-structure.md` debt lines 3 to 5 with their commands, and `dead-code.md` (an inventory of every function, variable and branch nothing reaches at c84286905, each with the grep that shows it).

- Remove what is dead, and only that: every row of `dead-code.md` whose certainty is "dead", and the three items the review names in payload/scripts/lib/reader.sh: the kept fold's answers program and its arm, the registered fold questions nothing asks, and the stored summary's resume arms inside the state fold. For each, run the grep again at your base before deleting; a name with a caller you find stays, and the record says which. `rc_get` goes only after the probe that names it is pointed at a live function. Rows marked "tests only" or "unsure" stay.
- What a test asks by name stays reachable: if a suite asks a question this row removes, either the question had a product caller after all (keep it) or the case tested the store (delete the case and say so in the record, as the deletion row did).
- The close: `log_copy_drop` removes every record whose `plan=` names the plan being closed, and that record's files, not only the first record found. Red first: tests/run-keys.test.sh k5 plants one file under the name the version before actually wrote (a sum of the log's path; `git show efd51c18:payload/scripts/lib/log.sh` near lines 94 to 96 shows it) beside the one under this version's name, and both are gone after the close. `seal_leftover` in tests/lib/seal-fixture.sh gains the older name; it does not lose the newer.
- Comments that describe the stored file or a kept file that no longer exists are corrected or removed with the code they described.
- The count: the row's record gives `bash tests/lib/release-check.sh --count` at its base and at its commit, and the same at 3fa77a91d. The goal is the truth of the count, not a number: nothing live is trimmed and nothing is reworded to save characters.
- Program starts and time: removing dead branches changes no start count; show tick, card, resume, watch-kept and wall with tools/speed.sh before and after.
- Other rows are editing nearby at the same time: the landing record and the run-interval split near reader.sh line 508 (leave that function alone), and `line_slow_open` in payload/scripts/lib/line.sh (touch only the one comment the inventory names in that file).
- Before `ready`: `tests/lib/lint.sh` and `bash tests/lib/copies.sh <the working head> HEAD` on the commit merged into the working head, and `grep -n "anchor " tests/*.test.sh` for each file changed; the comment share of a changed code file is judged on the merged tree, so count it the way the lint does against the working head; a new comment is one line saying the rule and its reason; the suites are run before `ready`, because the landing removes the tree.

- Second part, after the first landed at 3e72a9406 (2026-12-11). The first part kept the kept fold's answers program because the release check reads every publication of a row from it and the state part keeps only the newest. The release check's question needs one kind of line, so it is a short filter and not a second fold: `tests/lib/release-check.sh` reads the `published` lines through the reader's by-kind door (`reader_q_log <plan> --ev published`) and takes each line's row and commit with the reader's field function, landings of kind queue, hand and git as the answers part counted them. Then the answers program, its arm, the `answers` words in the pick, and the cases of tests/reader.test.sh that test the part itself are deleted. No record per publication is added to the state.
- Red first for the second part: a case in tests/release-check.test.sh with a row that landed twice, the numbers pasted between its two landings, which the check must name; it passes today through the answers part and must pass after through the filter. Shown equal before and after in the record: the landing-numbers check's lines over a scratch copy of this run's log and over the frozen copy of the earlier run's log, where one row published twice.
- Also in the second part: the comment near payload/scripts/lib/walls.sh line 1160 that names the deleted summary is corrected or removed (nothing else in that file); and the suites that call `log_copy_drop` and were not run before the first landing are run once at the second part's commit: run-mend, close-out-1, session-poker-6 and time (log passed before the first landing).
- The count after the second part, by `release-check.sh --count`, beside 3fa77a91d's: the record says plainly whether the code count is below it.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider; end no process by a pattern another worker's processes match; write no file under /tmp.

## T35 — A discard moves no time

cause: `line_slow_open` keeps each suite's newest time from its verdict lines and does not skip a discarded verdict, though a discarded verdict is written with its seconds and the reader's rule is that it replaces nothing · belongs: `line_slow_open` in payload/scripts/lib/line.sh applies the reader's rule for the lines it reads: a discarded verdict is skipped · removes

- Found on 2026-12-11 by reading, while the decision record on how the log is read was written: a run that was killed writes a discarded verdict carrying `actual=`, and the slow-suite line on the scheduler's pass and on the release card would take that as the suite's time.
- Red first, in tests/slow-suite.test.sh: a suite with a standing verdict over the bar and a later discarded verdict under it is still named; a suite with a standing verdict under the bar and a later discarded verdict over it is not named. Today both are wrong.
- The filter stays one short filter over the verdict lines; nothing else of the function changes.
- Before `ready`: `tests/lib/lint.sh` and `bash tests/lib/copies.sh <the working head> HEAD` on the commit merged into the working head, and `grep -n "anchor " tests/*.test.sh` for each file changed; the comment share of a changed code file is judged on the merged tree, so count it the way the lint does against the working head; a new comment is one line saying the rule and its reason; the suites are run before `ready`, because the landing removes the tree.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider; end no process by a pattern another worker's processes match; write no file under /tmp.

## T36 — Only reads pass the wall

cause: the stash wall lists the reflog subcommands that write, `delete` and `expire`, so a writing subcommand it does not list passes: `git reflog drop` deletes a ref's whole reflog, which for the stash is the stash list, and `git reflog write` writes one · belongs: the `reflog` arm of `_wall_stash_run` in payload/scripts/lib/walls.sh names the subcommands that read and refuses every other when the command names the stash or every ref · removes

suites: stash-wall.test.sh
lands-on: stash-wall.test.sh

Research to read: `critic-adversarial-2.md`, finding 1, with `probe-stash.log` in the reviewer's scratch folder (`.bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T20-r2/`), and `T32.md`, the row this one finishes.

- Found by the second review on 2026-12-11: the recogniser answers rc=1 (allowed) for `git reflog drop refs/stash`, `drop stash`, `drop --all` and `write refs/stash …`. Git 2.55 on this machine has both subcommands (`git reflog -h`).
- The rule: for a worker, a `git reflog` command that names `stash`, `refs/stash` (either with `@{n}`) or `--all` passes only when its subcommand reads: `show`, `list`, `exists`, or none, which is `show`. Any other subcommand is refused with the wall's own refusal line, whatever its name, so a subcommand a later git adds is refused until it is listed as a reader.
- Red first, in tests/stash-wall.test.sh beside the reflog cases: `drop` and `write` in each spelling of the ref and with `--all`; an invented subcommand name naming the stash is refused; `show`, `list`, `exists` and the bare form still pass; a reflog command naming another ref still passes whatever its subcommand.
- Stated limits, in one sentence in the record for the release notes: a stash inside a command substitution, one behind a git alias, and `git gc` run with an expiry setting that prunes every reflog are not seen. The last is not built: it would mean reading git configuration given on the command line, for a command no worker has reached for.
- Before `ready`: every suite the row names is run and finished, because the landing removes the tree; `tests/lib/lint.sh` and `bash tests/lib/copies.sh <the working head> HEAD` on the commit merged into the working head, `bash payload/scripts/one-reader-check.sh`, and `grep -n "anchor " tests/*.test.sh` for each file changed; a new comment is one line saying the rule and its reason; the tree is clean when `ready` is said and stays so.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included, and so is every command the stash wall refuses: test them only against the recogniser and in a scratch repository; a landing runs the tests of its own change and nothing wider; end no process by a pattern another worker's processes match; write no file under /tmp.

## T37 — Leftover words made true

cause: four texts kept describing what this release changed: two say the audit log is under the person's home config, two comments say a fact is read from the stored copy that was deleted, and a test counts the lines of a deleted function; and the function that names the config home reads the home folder unguarded, so with none set it prints a shell error where it used to answer quietly · belongs: each text where it stands, and `claude_home` in payload/scripts/lib/roots.sh, which answers the home folder as empty when none is set · removes

suites: canonical-sdlc-governing-skill.test.sh, permission-answer.test.sh, stop.test.sh
lands-on: canonical-sdlc-governing-skill.test.sh, stop.test.sh

Research to read: `critic-adversarial-2.md`, findings 2 to 5, with `probe-audit.log` in the reviewer's scratch folder.

- hooks/canonical-sdlc-governing-skill.sh near line 559 and the diagram skills/canonical-sdlc/diagrams/hook-chain.svg near line 216 say the audit log is under `$HOME/.claude/logs`: both say the config home. If the diagram is rendered from a source, change the source and render, and say so in the record; if the file is hand-drawn, change the one text element.
- payload/scripts/lib/roots.sh near line 159: with no home folder set, `audit_path` answers rc 1 and prints nothing, as it did before, in a shell that refuses unset variables. Red first: a case in tests/canonical-sdlc-governing-skill.test.sh beside the config-home cases, with the home folder unset.
- hooks/poker/proof.sh near line 332 and hooks/poker/judge.sh near line 108: the comments say where the fact is read now, in one line each, or go if they say nothing the code does not.
- tests/stop.test.sh near line 935 counts `bytes log_since` lines of a function that no longer exists: the count is removed from the case, and the case still asserts everything else it asserted.
- Nothing else is reworded. A comment changed here states the present rule and its reason.
- Before `ready`: every suite the row names is run and finished, because the landing removes the tree; `tests/lib/lint.sh` and `bash tests/lib/copies.sh <the working head> HEAD` on the commit merged into the working head, `bash payload/scripts/one-reader-check.sh`, and `grep -n "anchor " tests/*.test.sh` for each file changed; a new comment is one line saying the rule and its reason; the tree is clean when `ready` is said and stays so.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included, and so is every command the stash wall refuses: test them only against the recogniser and in a scratch repository; a landing runs the tests of its own change and nothing wider; end no process by a pattern another worker's processes match; write no file under /tmp.

## T38 — A git landing is the row's own

cause: `_line_count_git` counts a plan row as landed by git when its tree's tip is in the working head, is not its cut, and was not in the head before; a tree that fast-forwards to a commit made directly on the working branch meets all three with none of the row's work in it, so the row is recorded published at that commit · belongs: `_line_count_git` in payload/scripts/lib/line.sh: what it counts is the working branch taking the row's commits, never the row's tree taking the working branch's · removes

suites: landing-line-3.test.sh, landing-line-1.test.sh, landing-line-2.test.sh
lands-on: landing-line-3.test.sh
Ruled by the person on 2026-12-12, decision D8, option 1: fix it in this release, then a second, shorter walk.


Research to read: `walk.md`, the section "Two rows that could never land" (steps 25 to 29), and `T16.md`'s verdict line; the walk's captures are under `.bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T16/`.

- Found by the walk on 2026-12-11: after a commit was made directly on the working branch, two writers fast-forwarded their trees to it before committing their own work. The next pass logged `published … kind=git` for both rows at that commit. From then on each row's `ready` printed QUEUED and started no check, `land --by-hand` refused `not-in-line`, and the situation report, the release card and the landing report counted both as landed. The version before has the same lines in this function, so this is not new on this branch; it is mended here because the walk of this release met it and a row recorded as landed with none of its work is the worst thing the line can say.
- What must hold: a row whose tree only moved up to the working head, by a fast-forward, a merge of the working branch or a rebase onto it, with no commit of its own in the head, is not counted; when it then commits and says `ready`, its check starts and it lands like any row. A plain `git merge` of the row's branch into the working branch, fast-forward or not, is still counted, as tests/landing-line-3.test.sh asserts today.
- When the two cases cannot be told apart from what git holds, the row is not counted: a true git landing that goes uncounted is repaired by `ready` or by a hand landing, and a false one strands the row's work.
- Red first, in tests/landing-line-3.test.sh beside the git-landing cases: a direct commit on the working branch, a row tree fast-forwarded to it, a pass: no published line for the row. Then the row commits and readies: its check starts. A second red case with the tree brought up by a merge of the working branch in place of a fast-forward. The cases that count a plain git merge stay green unchanged.
- The same function's first loop, over open entries of the line, is read for the same flaw and the record says what was found.
- Program starts: the pass's start count for tick does not rise above its ceiling; show it with tools/speed.sh before and after.
- Before `ready`: every suite the row names is run and finished, because the landing removes the tree; `tests/lib/lint.sh` and `bash tests/lib/copies.sh <the working head> HEAD` on the commit merged into the working head, `bash payload/scripts/one-reader-check.sh`, and `grep -n "anchor " tests/*.test.sh` for line.sh; the comment share of line.sh is counted the lint's way on the merged tree; the tree is clean when `ready` is said and stays so.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider; end no process by a pattern another worker's processes match; write no file under /tmp.

## T39 — Reflog writes are refused

cause: the stash wall decides whether a writing reflog command reaches the stash by the refs and options it can spell, and git accepts spellings it cannot list: a long option shortened to any unique prefix means the same, so `--a` and `--al` reach every ref and pass · belongs: the `reflog` arm of `_wall_stash_run` in payload/scripts/lib/walls.sh: for a worker a reflog subcommand that writes is refused whatever it names, and only the subcommands that read pass · removes

suites: stash-wall.test.sh
lands-on: stash-wall.test.sh

Research to read: `critic-adversarial-3.md`, finding 1, with `probe-abbr.log` in the reviewer's scratch folder (`.bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T20-r3/`), and the two rows before this one on the same arm, `T32.md` and `T36.md`.

- Found by the third review on 2026-12-12: the recogniser allows `git reflog drop --al`, `git reflog expire --expire=now --al` and the same with `--a`, where `--all` is refused. This is the third mend of one arm, each of the first two a longer list; this one ends the list.
- The rule: for a worker, `git reflog show`, `list`, `exists` and the bare form pass, whatever they name. Every other subcommand is refused with the wall's own refusal line, whatever ref, option or abbreviation follows, and whether or not it names the stash. A worker has no need to delete, expire, drop or write a reflog, and a writing command can reach the shared stash by a spelling the wall cannot foresee.
- Red first, in tests/stash-wall.test.sh beside the reflog cases: `drop`, `expire`, `delete` and `write` each with `--a`, `--al`, with another ref, and with no ref at all are refused. The earlier cases that passed a writing subcommand because it named another ref are rewritten as refusals, and the record lists each one changed. The reading cases stay green unchanged, `show --all` among them.
- The stash-ref spellings, now needed by no arm, are removed from this arm and not kept in a second place.
- The limits sentence for the release notes, in the record: a stash inside a command substitution, one behind a git alias, and `git gc` run with an expiry setting that prunes every reflog are not seen.
- Before `ready`: every suite the row names is run and finished, because the landing removes the tree; `tests/lib/lint.sh` and `bash tests/lib/copies.sh <the working head> HEAD` on the commit merged into the working head, `bash payload/scripts/one-reader-check.sh`, and `grep -n "anchor " tests/*.test.sh` for each file changed; the comment share of a changed code file is counted the lint's way on the merged tree; the tree is clean when `ready` is said and stays so.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included, and so is every command the stash wall refuses: test them only against the recogniser and in a throwaway repository; a landing runs the tests of its own change and nothing wider; end no process by a pattern another worker's processes match; write no file under /tmp.

## T40 — No commit, no landing

cause: `_line_own` reads a row's own commits from its tree's reflog by the action each entry names, and one of those actions can make no commit: `git cherry-pick --ff` of a commit made on the working branch writes an entry that says cherry-pick and only moves the tree onto that commit, so the row is again counted as landed with none of its work · belongs: `_line_own` in payload/scripts/lib/line.sh: an entry counts only when it made a commit; an entry that only moved the tree, a fast-forward under any action, never does · removes

suites: landing-line-3.test.sh, landing-line-1.test.sh, landing-line-2.test.sh
lands-on: landing-line-3.test.sh

Research to read: `critic-adversarial-3.md`, finding 2, with `probe-own.log` and `probe-brought.log` in the reviewer's scratch folder, and `T38.md`, the row this one finishes.

- Found by the third review on 2026-12-12: `_line_own` returns the commit of a `cherry-pick: fast-forward` entry, and the head brought it. The reviewer read from there to the published line and did not drive it; the red case drives it.
- First a table, made in a throwaway repository under the row's scratch folder and kept in the record: for each action `_line_own` counts (commit, amend, cherry-pick, revert, am, each rebase pick) and each way that action can move a tree without making a commit (cherry-pick with `--ff`, a rebase whose picks fast-forward, a pull that fast-forwards, a merge that fast-forwards), the reflog subject git writes. The rule is written from the table, not from memory of git.
- The rule: an entry is the row's own only when its subject names an action that makes a commit and the entry did not merely move the tree onto a commit that already existed; where the table shows a subject cannot tell the two apart, the entry is not counted. The doubtful case stays not counted.
- Red first, in tests/landing-line-3.test.sh beside the cases added for the row before: a commit made directly on the working branch, a row tree that takes it with `git cherry-pick --ff`, a pass: no published line for the row; then the row commits and readies, and its check starts. One red case for each further subject the table shows moving a tree without a commit. The plain-merge cases and the earlier cases of this section stay green unchanged.
- Program starts: the pass does not start more programs for a tree than it does today; say the count per tree before and after from reading, and show tick's count with tools/speed.sh.
- Before `ready`: every suite the row names is run and finished, because the landing removes the tree; `tests/lib/lint.sh` and `bash tests/lib/copies.sh <the working head> HEAD` on the commit merged into the working head, `bash payload/scripts/one-reader-check.sh`, and `grep -n "anchor " tests/*.test.sh` for each file changed; the comment share of a changed code file is counted the lint's way on the merged tree; the tree is clean when `ready` is said and stays so.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included, and so is every command the stash wall refuses: test them only against the recogniser and in a throwaway repository; a landing runs the tests of its own change and nothing wider; end no process by a pattern another worker's processes match; write no file under /tmp.

## T11 — The whole run after the build

Run by `session-poker.sh regression-run --for T11`. It is started in the background when the last build row lands, and the person is not asked first: their rule asks before a long operation that blocks the main thread, this one blocks none, and they ordered the whole run once, at the end (told to them on 2026-12-11). A red suite is traced to its landing; three failures are known on this branch from wave 59 and are named in `record/wave-59-trusted-flat-free/orchestrator-notes.md`.

## T12 — The tally of 2.8.0

In the form of `record/wave-58-full-width-proven/claims-2.7.0.md`. The thirteen claims are the continuation's, `record/wave-58-full-width-proven/continuation.md`, "What the next run should read first". Wave 59's log and this run's are both read.

## T13 — 2.8.0's card over wave 58

As wave 59's T29: a scratch clone holding wave 58's plan and the first 4,271 lines of its log, the card drawn by the installed 2.8.0, one `- gone:` or `- remains:` line for each of the five misreadings.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider.

## T14 — Numbers at the settled head

Research to read: `research-measure.md` §5; `numbers.md`. Rulings: D10, D11.

- Seconds as T1 took them, at the settled head, over the frozen copy and the generated log: nineteen rows a log in `numbers-at-head.md`, each beside its target, ending on a `verdict:` line. They are taken with `prototype-read/speed-over-log.sh`, which times a given log; the tracked tool times only its generator's run.
- `kept-reads-measure.sh` is wave 59's `timed-readers-measure.sh` and its helpers, changed to count by file name: a read of any file beside the log other than the log, the keys file and the copy's record. Its run plants one read and must report it. `kept-reads.md` ends on a `verdict:` line.
- The release's size count at the head and at 3fa77a91d, in `T14.md`, ending on a `verdict:` line.
- `numbers.md` is read as AC-33.1 and AC-33.2 ask, and the reading goes in `criteria.md` by T17.
- Ruled by the person, D5: the generated-log comparison is taken with 2.8.0's code over the same generated run as the head (`broad-floor/xbuild.sh`), on a quiet machine, and the record gives each key's ratio to 2.8.0 on both logs beside its seconds. The figures the targets were re-based from were taken on a busy machine and run 12 to 15 % high; this row's are the release's record.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider.

## T15 — Same answers, shown

Rulings: D9. Two trees: `git archive 3fa77a91d` into a scratch folder, and the head. Each prints the situation report, the release card (`--preview`), the scheduler's pass and the close's check over a scratch project holding the frozen copy, then one holding the generated log. Lines that carry a time or a process id are masked the same way on both sides. Every remaining difference is listed with its cause; one with no cause is a defect and becomes a fix row. T1 found that the log's standing facts (5,024 on the frozen copy) outnumber the stored facts part (2,539), so every count of facts by kind that these four commands print is compared by name.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider.

## T16 — The walk

As wave 59's T86: nested sessions under a scratch home and a scratch project with this tree as the plugin, the updater off. They write nothing under the person's own home config, reach no real host and write no ref in the real repository. It waits on the person's sign-in for the scratch home.

Standing rules: no agent, test or probe reaches a real host or writes a ref in the real repository; no agent handles a credential; `git stash` is banned in every form, `git stash list` included; a landing runs the tests of its own change and nothing wider.

## T17 — Criteria short of the walk

Each carried criterion is shown by the test its row of the spec's Test design names, read from the whole run's log: the test's `PASS:` line, by name. A carried criterion whose test is not in that log is a finding. AC-33.1 and AC-33.2 are read from `numbers.md` here.

## T18 — The criteria's record

The walk's verdict table is `| AC | verdict | why |`, as `proof-add walk` reads it.

## T19 — The auditor reads the whole

suites: time-target.test.sh, landing-line-3.test.sh, stash-wall.test.sh
lands-on: none the row writes records only

The reviewed range is `efd51c18..<head>`: wave 59's landed rows were never reviewed.

## T20 — The critic reads the whole

The reviewed range is `efd51c18..<head>`. The design calls are this run's.

## T21 — Six records and the entry

suites: release-check.test.sh, version-compare.test.sh
lands-on: release-check.test.sh

- ADR-116 supersedes ADR-107 and ADR-110; ADR-119 amends ADR-103. Each of the three carries its note in its source and in its promoted copy.
- The 2.9.0 entry states what was removed and what was measured, with the targets' table.
- Ruled by the person on 2026-12-11, decision D4, in the words "D4: 1": the released 2.8.0 entry is left as released, and this row changes no line of it. The 2.9.0 entry names its four superseded statements and says what replaced the plan.
- Found by research (`research-notes-280.md`): the measurement contradicts no statement of the 2.7.0 or 2.8.0 entry. Four statements of the 2.8.0 entry read as misleading now (lines 16-17, 73-75, 92-93 and 248): they describe the kept state as plain lines awk reads and its split as designed work still to come, and this release deletes it. The 2.9.0 entry names those four and says what replaced the plan.
- The 2.9.0 entry claims only what was measured. `numbers.md` does not show that reading the log is faster than 2.8.0's kept state: the entry gives each command's seconds at the settled head beside 2.8.0's and its target, from `numbers-at-head.md`, and says "no slower" only where the table shows it.
- `tests/lib/size.ceiling` takes the head's counts.
- The 2.9.0 entry and the record of the log as the only truth say the rule D5 set: a speed target is 2.8.0's time over the same log the new code is timed on, and the generated run's baseline was taken again because the generator changed.

## T22 — The pull request

Published as `chrisalehman`, the repository's own account, without switching the active one. The body follows `~/.claude/pr-template.md`.

## T23 — The close

The continuation carries to issue 116 what the charter lists under "Carried from wave 59": the watch's false readings, the stash entries that wait on the person, and this run's own tally of the same.
