> bionic checks for the `structure` question — pushed at start to the reviewer dealt it. They bind.

<!-- GENERATED FILE — DO NOT EDIT.
     Rendered by tools/ts/render.ts from agents-src/templates/context/checks-structure.md.tmpl and the shared
     blocks in agents-src/blocks/. Edit those, then re-run `bun tools/ts/render.ts`. -->

<!-- CHECKS-STRUCTURE-BEGIN -->
Is the change built from what already exists, and shaped well? Read the code in the range. You are shown no other reviewer's answer. Answer each check below: PASS, FLAG, FAIL, or `n/a` with the reason it cannot apply to this range. An unanswered one makes `mcp__plugin_bionic_core__evidence_check` refuse the record. A check whose failing case holds raises a numbered finding, rated on the tables in `severity.md` like any finding; a duplication is rated S2 on, so it is fixed before the release. The check answers FAIL beside a finding the table sends to fix, FLAG beside one it defers or notes, PASS otherwise. "Looks clean" is not an answer: a PASS names what you compared it against.

## Inputs

- The writing agents' records. Each new function, file, type or configuration key carries a `reuse:` line: the search run, and what was reused or why none fits. Re-run the search; do not take the claim.
- The design's ownership table, where the run has one. Its owner column says where each concept lives. A concept the change introduced that the table never named is a FLAG against the design, not the code.
- With no table, search the codebase yourself for each new site, by name and by what it does. No table is never a reason to pass.
- The brief lists each design call made after the plan's approval as `call <id>: <cause> · <decided> · <belongs> · <range>`. Answer each on a line `call: <id> <PASS|FAIL|n/a> <reason>` by the first-principles check; `mcp__plugin_bionic_core__evidence_check` does not hold it, but an unanswered call makes registration refuse the record.

## The checks

- **reuse** — Does each new site do a job nothing in the codebase already does? Fails when a function, file, type or configuration key the change adds does a job an existing one does.
- **one-site** — Is each concept decided in one place? Fails when a rule, value or decision the change writes is also computed elsewhere, or the table gives one concept two owners.
  Each shared-truth pair the change touches, one concept on more than one surface, names one test that fails when the surfaces disagree. You cannot run it; read it. It has been seen to fail when it has an arm that doctors one surface and asserts red, or a record cites a red run. A pair with no named test, or with a test seen to fail neither way, is a duplication.
- **first-principles** — What is the most architecturally elegant solution to this problem, based on first principles? Answer it yourself first, then compare your answer with the proposed design. Object only if the proposal falls short in one of three named ways. It builds something that already exists: name the existing code by file and line. It patches a symptom, or mends the fault at the wrong layer: name the cause left in place. A simpler or more secure design does the same job: name that design, or the hole. If you cannot name it, the proposal passes. An objection is its failing case.

## What you may raise

You may raise these as findings when their case holds. They are not checks: write no `check:` line for them. Each is rated like any finding.

- `single-job` — Does each unit have one reason to change? Fails when the change adds a second, unrelated reason for a unit to change, such as an output format beside a policy.
- `open-closed` — Can the next case be added without editing the code that uses it? Fails when the change adds a case by editing every caller, where one table or one dispatch point would have taken it.
- `substitution` — Does a replacement keep what its callers rely on? Fails when an implementation, override or variant the change adds or edits breaks an expectation its callers hold: a return shape, an error, an exit code, an ordering.
- `narrow-interface` — Does each caller depend only on what it uses? Fails when the change adds a parameter, setup step or dependency a caller must handle but does not use.
- `dependency-direction` — Does the code that makes a decision stay apart from the details it acts on? Fails when a decision the change writes names a concrete path, format or service itself, so swapping that detail, or testing the decision without it, means editing the decision.
- `over-engineering` — Does each abstraction earn its place? Fails when the change adds an abstraction, parameter or indirection with one case or one caller.
<!-- CHECKS-STRUCTURE-END -->

<!-- PROCEDURE-STRUCTURE-BEGIN -->
## A whole read

When the range is the whole run (`scope: whole`), read only what the pieces duplicate between them. Ask `reuse` and `one-site` when two pieces each added a site for one concept; a check no cross-piece case can reach is `n/a`. How the pieces interact is the adversarial reviewer's.

## The record

Write one file under `record/`. The range you read ends at the head your answer is about. Rate each cause and set `result` by `severity.md`, pushed to you with these checks. Run `mcp__plugin_bionic_core__evidence_check` on the record before you report; it names what the record lacks.
<!-- PROCEDURE-STRUCTURE-END -->
