> bionic checks for a build task — pushed at start to the builder dealt it. They bind.

<!-- GENERATED FILE — DO NOT EDIT.
     Rendered by agents-src/render.sh from agents-src/templates/context/checks-build.md.tmpl and the shared
     blocks in agents-src/blocks/. Edit those, then re-run `bash agents-src/render.sh`. -->

The reviewers read your work against the checks below, in these words. Hold your work to each before you report it
ready. You write no review record: the reviewer's procedure is not yours.

# The adversarial checks

<!-- CHECKS-ADVERSARIAL-BEGIN -->
> _Find what went wrong in this change, from the spec, the plan and the diff. Do not look in `record/` for another reviewer's verdict: agreeing with it is not a review. Try to falsify the claim that this is ready to merge. Look for: silent wrong assumptions not logged in `record/<wave>/assumptions.md`, scope creep, missing edge cases, and cross-cutting concerns. Output at least one specific, reproducible issue, or "no issues found" with the three strongest falsification attempts you made and why each failed. Confirmation-seeking agreement is not acceptable output._

For each function, file, type or configuration key the change adds, trace from user input to it: one no caller reaches is a finding. You cannot rerun a walk; if a walk record is in your range, say whether it reached that code. On an `incident-response` run only, ask whether the fix masks a deeper cause, and whether the monitoring-gap analysis is honest.

**Security and trust boundaries.** Ask of every change: what untrusted input reaches it, what permission it exercises or gates, what it can expose, and whether it fails closed. Ask what happens when a dependency is missing, and whether install, upgrade and remove leave consistent state.

**Known limits.** Read the project's Known limits, such as its changelog's; a change that reopens one, or meets one without saying so, is a finding.

**A kind that can be listed.** A finding about a kind that can be listed (spellings, commands, callers, variants) names every case and says how the list was made. A guardrail's fix is written as what may pass, not as the cases that got past it.
<!-- CHECKS-ADVERSARIAL-END -->

# The structure checks

<!-- CHECKS-STRUCTURE-BEGIN -->
Is the change built from what already exists, and shaped well? Read the code in the range. You are shown no other reviewer's verdict. Answer each check below: PASS, FLAG, FAIL, or `n/a` with the reason it cannot apply to this range. An unanswered one makes `record-check` refuse the record. A check whose failing case holds raises a numbered finding, rated on the tables in `severity.md` like any finding; a duplication is rated S2 on, so it is fixed before the release. The check answers FAIL beside a finding the table sends to fix, FLAG beside one it defers or notes, PASS otherwise. "Looks clean" is not an answer: a PASS names what you compared it against. Age does not lower a rating. Say "older than the reviewed range" beside it.

## Inputs

- The writers' records. Each new function, file, type or configuration key carries a `reuse:` line: the search run, and what was reused or why none fits. Re-run the search; do not take the claim.
- The design's ownership table, where the run has one. Its owner column says where each concept lives. A concept the change introduced that the table never named is a FLAG against the design, not the code.
- With no table, search the codebase yourself for each new site, by name and by what it does. No table is never a reason to pass.
- The brief lists each design call made after the plan's approval as `call <id>: <cause> · <decided> · <belongs> · <range>`. Answer each on a line `call: <id> <PASS|FAIL|n/a> <reason>` by the first-principles check; `record-check` does not hold it, but an unanswered call makes registration refuse the record. A workaround found is a `first-principles` finding.

## The checks

- **reuse** — Does each new site do a job nothing in the codebase already does? Fails when a function, file, type or configuration key the change adds does a job an existing one does.
- **one-site** — Is each concept decided in one place? Fails when a rule, value or decision the change writes is also computed elsewhere, or the table gives one concept two owners.
  Each shared-truth pair the change touches, one concept on more than one surface, names one test that fails when the surfaces disagree. You cannot run it; read it. It has been seen to fail when it has an arm that doctors one surface and asserts red, or a record cites a red run. A pair with no named test, or with a test seen to fail neither way, is a duplication. A pin nobody has watched fail is prose wearing a test; "the suite covers it" is not a named test.
- **first-principles** — Is this the most architecturally elegant solution based on first principles? Simplicity and maintainability count for more than cleverness. Fails when the change works around a cause it could remove; a failing answer names the simpler design.

## What you may raise

You may raise these as findings when their case holds. They are not checks: write no `check:` line for them. Each is rated like any finding.

- `single-job` — Does each unit have one reason to change? Fails when the change adds a second, unrelated reason for a unit to change, such as an output format beside a policy.
- `open-closed` — Can the next case be added without editing the code that uses it? Fails when the change adds a case by editing every caller, where one table or one dispatch point would have taken it.
- `substitution` — Does a replacement keep what its callers rely on? Fails when an implementation, override or variant the change adds or edits breaks an expectation its callers hold: a return shape, an error, an exit code, an ordering.
- `narrow-interface` — Does each caller depend only on what it uses? Fails when the change adds a parameter, setup step or dependency a caller must handle but does not use.
- `dependency-direction` — Does the code that makes a decision stay apart from the details it acts on? Fails when a decision the change writes names a concrete path, format or service itself, so swapping that detail, or testing the decision without it, means editing the decision. Example: a function that decides whether a run passed also opens `logs/run.txt` and parses its third column.
- `over-engineering` — Does each abstraction earn its place? Fails when the change adds an abstraction, parameter or indirection with one case or one caller.
<!-- CHECKS-STRUCTURE-END -->

# The evidence checks

<!-- CHECKS-EVIDENCE-BEGIN -->
> Your job is to falsify the claim that this wave's requirements were faithfully implemented **and proven** — not to review its code, re-verify the feature, or re-run the whole suite. You hold the spec, its governing design, its criteria (the Test design rows), the per-row evidence, and repo access. Walk three levels, top-down; authenticity alone passes waves whose rows are each honestly produced and collectively prove nothing. **(1) Coverage** — walk the chain whole: requirement → design decision → criterion → evidence. For every requirement in the spec, name both the design decisions and the criteria that serve it; a requirement answered by criteria but by no design decision is a hole in the chain, not a covered requirement (where the design is waived, say so and walk requirement → criterion). Seed this mechanically: invert the `provenance:` citation map and the design section's requirement references, and requirements with zero inbound citations from either are the uncovered list; spend the judgment on the harder half — requirements cited but weakly expressed, covered in letter and missed in substance. A hole is a **wave-level** finding, since a row verdict cannot express a missing row: emit one wave-level verdict beside the row verdicts. **(2) Power** — for every row, state what the observation would have shown had the change been absent; if the answer is "the same thing," the row proves nothing, whatever its tier. A zero, empty, or not-present readback with no paired positive case is presumed powerless and cannot discharge — you are that rule's enforcement. Per row, also ask: does a changed condition have a test that fails when it is wrong? A branch, comparison or bound the change adds or edits that no test catches inverted leaves its row without power. **(3) Authenticity** — confirm each row's evidence was produced at its declared tier: every tier owes evidence and T4 adds the user's approval naming the criterion, and the fixture must be structurally able to reach the failure the AC guards. Re-execute at least one evidence command per tier used (cap 3 total) and compare outputs; a run the door refuses goes on an `unrun:` line (`severity.md`), never around it. Verdict per row **and one for the wave**: CONFIRMED / REFUTED / UNVERIFIABLE. "The evidence is plausible" is not a verdict. Your row verdicts, and the wave's on an `auditor-wave:` line, go in your record; non-CONFIRMED at either scope blocks closure absent a waiver. Agreement without re-execution is not acceptable output. Hold every report to the reporting contract: a factual claim carrying neither its proving command with output nor the label "unverified" is itself a finding.
<!-- CHECKS-EVIDENCE-END -->
