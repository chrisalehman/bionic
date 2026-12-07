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
# ADR-106 — One answer is read twice

## Status

**Proposed** (Step 7, 2026-12-05). Written at Step 7 of wave 57, as its spec named it, from decisions D14 to D19, under the frame the person ruled "D1: 1". Checked against `6b1cf255`, the head where the last build row landed and the one whole run passed; no fix row after it, to `938cf650`, the head after the last fix row landed, changes what it decides. Reviewed whole at `6b1cf255` (`critic-adversarial.md`, `critic-structure.md`, both flag) and in piece over `6b1cf255..22d96132` (`critic-adversarial-r2.md`, `critic-structure-r2.md`, both flag); the reviews of the range after `22d96132` are listed in the 2.7.0 entry's reviews section. It amends no record. All six parts were built. The commit wall's launch check still reads the rosters, which D14 did not reach; the release card reads the gate's owed set from the gate's refusal words; the push as a named account was not driven against the host; and the credit for pull request 74's fixes is in the commit body, not a trailer. Each is stated under Consequences.

## Context

The release card worked out the rows, the release check and the whole run a second time beside the gate's answer, which it already held, and all three of its defects sat in that second working-out. Three of the close's five defects had one cause: no rule said which whole run stands for a head, so the scorecard, the reviews' cover and the pull request's testing line each answered it their own way. Who an agent was lived on the roster, which is one session's, so a restart lost the reviewers and a refused dispatch read as an agent at work. Every call to the host was made bare, as whichever account gh had active. A reply to a card was written decision by decision, so a reply that failed halfway left half its lines.

## Decision

Where two surfaces show one answer, one place computes it and both read it.

1. **Identity lives in the log** (D14). The `dispatch` line carries what the reviewer lookup, the sweeper and the tick need. The roster keeps liveness only. A refused dispatch is cancelled in the log and counted by nobody.
2. **The card prints the gate** (D15). The release card's owed set is the set the gate already hands it, and the card's own question is not a member, so the card is clear exactly when the checked advance would advance.
3. **One rule names the proof** (D16). One rule in the proof library says which whole run stands for a head, and the scorecard, the reviews' cover and the pull request's testing line read it.
4. **Publish owns the account** (D17). `publish_gh` makes every host call publishing makes, as the account the project's `host-account:` names. When that account's token cannot be had, nothing is written.
5. **Outside fixes land credited** (D18). Pull request 74's two fixes are written against today's code with their author credited; its draft option is not built.
6. **One reply is one write** (D19). A reply is checked whole first, its lines composed in one process and appended in one write with one seal, or nothing is written.

## Consequences

- **Identity** (T22, T23, T24). The dispatch line gains `questions=`, `deliverable=` and `files=`, and `proof-add review` finds a reviewer in the log when no roster names it. The sweeper skips a refused row. A row the log holds active, on no roster, its agent gone, is owed by the pass as `GONE`, so a run is not read as quiet. Still read from rosters: the pushed-severity lookup; and the commit wall's check that every row's agent was launched, which refused every writer once a roster was pruned. A cancel retracts by row and name, so it can retract an earlier launch of the same name, and a review dispatched with no row writes no event.
- **The card prints the gate** (T18, T60). The card computes no owed set of its own. The gate changed with it: at single rigor the checked advance now owes a row that awaits its person. The card reads the set from the gate's refusal words, so a refusal reworded outside its format function changes the card's set without a failing case beyond the three the agreement section pins. The plan card read every row as unborn until the plan's approval, because the kept text was an earlier step's; a row now reads as added after the approval only once the plan's own approval stands, so the card draws dependencies and the chain before it (T60).
- **One rule names the proof** (T19, T20, T21). `proof_stands` answers for a head with the newest whole run on its first-parent chain, in four states: red, covered, not covered and none. A red run is a standing answer; a run past which a non-landing commit sits is not. The gate's floor still reads the older `proof_last`.
- **Publish** (T26). `publish_gh`, `publish_push` and `publish_account` sit in `hooks/poker/line.sh`, not the library the spec named. The push takes the token through a credential helper the environment carries, so no token is in a command line. It refuses when origin is not an https GitHub address. The spec's fallback, refusing when the accounts differ, is not built, and a real push as the named account was not made. While it was built, two real `gh pr create` calls reached the host from a test; the host refused both.
- **Credit** (T27, T28). The release's name scan refused the `Co-Authored-By` trailer, so the author's credit is a line in each commit's body. Closing pull request 74 with a note is the integrate row's.
- **One reply** (T29). `approved`, `approve` and `yes` each read as the card's approval. Inside one reply a later decision does not see an earlier one's held lines. The row wrote about four times its planned code.
- **The Known limits render first** (T25). `known-limits-part` renders into the doc row's own branch, so the entry lands holding the part; a branch with no entry anywhere still refuses.
- **A handoff before the plan** (T59). The handoff verb writes its file for a run whose plan has no Tasks section yet, where it refused before, so a session can be handed off at Steps 0 to 2.
- **A suite case went stale behind the orphan rule** (T62): the notify suite's watcher case borrowed a world whose row in flight is an orphan, and was given a world only the person can move.

## Alternatives rejected

- **The roster as a view of the log.** The roster carries liveness, which belongs to one session and not in the log.
- **Five separate fixes for the close.** Three of the five have one cause, and two share the host call.
- **The host account read from the remote's owner.** An owner can be an organisation, which no one can write as.
- **Pull request 74's draft option.** Not asked for by the requirements; its two fixes are taken alone.
