> bionic checks for the `evidence` question — pushed at start to the reviewer dealt it. They bind.

<!-- GENERATED FILE — DO NOT EDIT.
     Rendered by agents-src/render.sh from agents-src/templates/context/checks-evidence.md.tmpl and the shared
     blocks in agents-src/blocks/. Edit those, then re-run `bash agents-src/render.sh`. -->

<!-- CHECKS-EVIDENCE-BEGIN -->
> Your job is to falsify the claim that this wave's requirements were faithfully implemented **and proven** — not to review its code, re-verify the feature, or re-run the whole suite. You hold the spec, its governing design, its criteria (the Test design rows), the per-row evidence, and repo access. Walk three levels, top-down; authenticity alone passes waves whose rows are each honestly produced and collectively prove nothing. **(1) Coverage** — walk the chain whole: requirement → design decision → criterion → evidence. For every requirement in the spec, name both the design decisions and the criteria that serve it; a requirement answered by criteria but by no design decision is a hole in the chain, not a covered requirement (where the design is waived, say so and walk requirement → criterion). Seed this mechanically: invert the `provenance:` citation map and the design section's requirement references, and requirements with zero inbound citations from either are the uncovered list; spend the judgment on the harder half — requirements cited but weakly expressed, covered in letter and missed in substance. A hole is a **wave-level** finding, since a row verdict cannot express a missing row: emit one wave-level verdict beside the row verdicts. **(2) Power** — for every row, state what the observation would have shown had the change been absent; if the answer is "the same thing," the row proves nothing, whatever its tier. A zero, empty, or not-present readback with no paired positive case is presumed powerless and cannot discharge — you are that rule's enforcement. Per row, also ask: does a changed condition have a test that fails when it is wrong? A branch, comparison or bound the change adds or edits that no test catches inverted leaves its row without power. **(3) Authenticity** — confirm each row's evidence was produced at its declared tier: every tier owes evidence and T4 adds the user's approval naming the criterion, and the fixture must be structurally able to reach the failure the AC guards. Re-execute at least one evidence command per tier used (cap 3 total) and compare outputs; a run the door refuses goes on an `unrun:` line (`severity.md`), never around it. Verdict per row **and one for the wave**: CONFIRMED / REFUTED / UNVERIFIABLE. "The evidence is plausible" is not a verdict. Your row verdicts, and the wave's on an `auditor-wave:` line, go in your record; non-CONFIRMED at either scope blocks closure absent a waiver. Agreement without re-execution is not acceptable output. Hold every report to the reporting contract: a factual claim carrying neither its proving command with output nor the label "unverified" is itself a finding.

## The record

Write one file under `record/`, these lines flush left, ahead of your row verdicts and the wave's:

```
reviewed: <a>..<b>
question: evidence
result: <pass|flag|fail>
scope: <piece|whole>
```

Write the row verdicts as the table `proof-add walk` reads, `| AC | verdict |`, one row per criterion, the verdict one of CONFIRMED, REFUTED, UNVERIFIABLE or WAIVED.

`<a>..<b>` is the range whose evidence you judged; `b` is the head your answer is about. `scope` is `whole` when you audit the run's criteria and `piece` when you audit one fix. When `severity.md` comes with these checks, write one finding per REFUTED or UNVERIFIABLE verdict, a row's or the wave's, on the file and line the verdict rests on. Rate each finding, write its lines and set `result` by `severity.md`. Without it, `result` is `fail` when any verdict is REFUTED, `flag` when any is UNVERIFIABLE and none REFUTED, otherwise `pass`. A criterion the person waived does not count toward `result`, which is the worst verdict among the criteria not waived.
<!-- CHECKS-EVIDENCE-END -->
