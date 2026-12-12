---
governing-skill: agent-skills:documentation-and-adrs
sdlc-step: 7
epic: epic-23-bionic-tech-debt
wave: wave-58-full-width-proven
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
status: Proposed (Step 7, 2026-12-07)
created: 2026-12-07
---
# ADR-112 — A ruling is one checked line

## Status

**Proposed** (Step 7, 2026-12-07). Written at Step 7 of wave 58 from the person's ruling D1 ("D1: 1") and the design's
D24 to D30, D36 and D38, checked against `e435bc5df`. Reviewed whole at that head (`critic-adversarial-2.md`,
`critic-structure-2.md`, both flag, no S1 or S2). It supersedes no earlier record.

**Amended by** ADR-115 (Proposed 2026-12-11), "A design call is challenged": a ruling no longer states whether it
removes its cause or fences it. A call states its cause, what is decided and where it belongs, passes one door,
`ruling_call`, which asks a fresh model before it is recorded, and the structure review answers it by name;
`--removes`, `--fences`, `kind=` and `leaves=` are deleted, and the card names no fences. Decision 1 below is as it was
ruled; ADR-115 states what replaced it.

## Context

What the person reads and decides was drawn from guesses where a record held the answer. The release card drew one line
for every hand act and for each landing's suites; 2.7.0's own card ran to 583 lines, 460 of them hand acts
(`claims-2.7.0.md`, claim 6, from issue 106). It drew a reviewer's title, with its shorthand and file references, when
a finding stated no sentence, and it mapped a record's overall result onto every criterion, so one unverifiable row
drew every confirmed row as refuted. A walk record in words the tool did not know registered and discharged nothing, in
silence. A ruling the orchestrator made took whatever fields it was given, through three verbs. A standing instruction
could end only on freshly typed words, an approval only on words the person typed in a prompt, and only the person
could raise the cap on fix rows.

## Decision

A ruling, a rule and a proof are each one line in a fixed shape, checked where it is written, and the card prints what
those lines say.

1. **A ruling takes one shape** (D1, D28). Each ruling states its cause, where the thing belongs, and whether it removes
   the cause or fences it; a fence names what it leaves in place. The `rule` verb, `decisions rule --own` and
   `task-add --born own` all check that shape. The card counts the run's rulings and names each fence with what it
   leaves, and the brief of a structure review carries every ruling. Nothing reads a ruling before it is made (D1).
2. **The card prints counts** (D24). One line per kind of hand act with its count, from the one reader, and the path of
   `record/<wave>/hand-acts.md`, which the card writes at each draw. Landings print as one line.
3. **A finding states its sentence** (D25). A finding the table sends to fix or defer is refused where it is registered
   unless it carries a plain sentence its reviewer wrote. The card prints that sentence and has no fallback.
4. **A cell reads its own verdict** (D26). Registration writes one proof line per criterion, and the card's cells and
   the gate's matrix read those. The overall result is the worst verdict among the criteria not waived.
5. **A record is read or refused** (D27). A walk or criteria record takes CONFIRMED, REFUTED, UNVERIFIABLE and WAIVED,
   in any case, and refuses other words, printing the one shape. A row that registers such a proof cannot land while
   every criterion of the plan reads pending.
6. **An instruction ends by name** (D29). A standing instruction ends by the person's words, by a ruled decision that
   names it (`--by D<n>`), or by being carried into the continuation (`carried <path>`). The card names each one with
   no end.
7. **The cap's raiser is a setting** (D30). `fix-cap-raiser:` in the plan's header is the orchestrator unless it reads
   `person`. Unless it does, a fix row past the cap raises it by one logged line, and the card lists each raise.
8. **One test, stated once** (D36). The test for every judgment call of a run is one paragraph on the skill's page, and
   the decision page, the review's disposition and the senior implementor's page cite it.
9. **A ruling grants its approval** (D38). `decisions put … --grants <option>=<approval>:<words>` declares what an
   option grants; the person's typed ruling of that option records the approval through the approval's one writer. A
   ruling by the orchestrator grants nothing.

## Consequences

- **What was built.** T48 and T49 (hand acts and landings as counts), T51 and T52 (refuted rows, stops and own rows
  read true), T53 (the sentence), T54 (a verdict per criterion), T55 and T56 (the record's shape, and no landing over
  an all-pending matrix), T58 and T59 (the ruling's shape), T60 (an instruction's end), T61 (the cap's raiser), T62 (the
  card names rulings), T67 (one test), T68 (a ruling grants its approval). The review read each against the code and
  found every one built (`critic-adversarial-2.md`, "The rulings, read against what was built").
- **The shape is checked at the verbs, not at the writer** (`critic-structure-2.md`, finding 4). D28 placed the check in
  `_ruling_put`; as built, `ruling_shape` is called by each verb that records a ruling, and `_ruling_put` checks
  nothing. Every writer today checks, so no ruling lacks its shape, but a fourth verb would have to remember to.
- **Two pages give different tests for whose call a decision is** (`critic-adversarial-2.md`, finding 5;
  `critic-structure-2.md`, finding 2). The skill's paragraph that T67 rewrote brings to the person "only a hard
  architectural call with effects beyond this wave", where the decision page keeps "a call is the person's when it …
  changes what the release contains". A deferral changes what the release contains, so the two disagree on it. D36
  asked for one statement; the second is carried.
- **A raise the log refuses is not on the card** (`critic-adversarial-2.md`, finding 11). The row is born before its
  `raise` line is appended; if the append fails, the card never shows that raise.
- **The instruction pages grew** (D43). The person ruled that the pages may grow where a requirement calls for page
  text: the loaded set went from 177,959 to 179,523 B, +1,564 (T57 +608, T67 +956, T68 0; orchestrator-notes 218).
- **The card, at the walk's scale.** Drawn over the walk's p-land after five landings and five hand acts, the release
  card was 34 lines, the widest 108 columns; the hand acts printed as one count with the record's path, and no landing
  printed a suite list (walk.md). Over p-idle it printed `1 ruling of the run's own, 1 fence` and the fence's words. The
  walk's `rule` without its three fields was refused, exit 2, and with them recorded and shown to the writer with its
  next tool result. That is the walk's scale, not the requirement's 70 landings and 200 hand acts, which rests on
  release-approval-2.test.sh § SCREEN. The card also printed a raw counter line, `hand-holds: total=5 · …`, under the
  count (T74.md).

## Alternatives rejected

- **A reader before each ruling.** D1 ruled it out: the shape and the review the run already has keep a ruling honest.
- **A fallback to the reviewer's title.** It is the text the person could not read.
