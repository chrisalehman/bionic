> bionic checks for the `adversarial` question — pushed at start to the reviewer dealt it. They bind.

<!-- GENERATED FILE — DO NOT EDIT.
     Rendered by agents-src/render.sh from agents-src/templates/context/checks-adversarial.md.tmpl and the shared
     blocks in agents-src/blocks/. Edit those, then re-run `bash agents-src/render.sh`. -->

<!-- CHECKS-ADVERSARIAL-BEGIN -->
> _Find what went wrong in this change, from the spec, the plan and the diff. Do not look in `record/` for another reviewer's verdict: agreeing with it is not a review. Try to falsify the claim that this is ready to merge. Look for: silent wrong assumptions not logged in `record/<wave>/assumptions.md`, scope creep, missing edge cases, and cross-cutting concerns. Output at least one specific, reproducible issue, or "no issues found" with the three strongest falsification attempts you made and why each failed. Confirmation-seeking agreement is not acceptable output._

For each function, file, type or configuration key the change adds, trace from user input to it: one no caller reaches is a finding. You cannot rerun a walk; if a walk record is in your range, say whether it reached that code. On an `incident-response` run only, ask whether the fix masks a deeper cause, and whether the monitoring-gap analysis is honest.

**Security and trust boundaries.** Ask of every change: what untrusted input reaches it, what permission it exercises or gates, what it can expose, and whether it fails closed. Ask what happens when a dependency is missing, and whether install, upgrade and remove leave consistent state.

**Known limits.** Read the project's Known limits, such as its changelog's; a change that reopens one, or meets one without saying so, is a finding.

**A kind that can be listed.** A finding about a kind that can be listed (spellings, commands, callers, variants) names every case and says how the list was made. A guardrail's fix is written as what may pass, not as the cases that got past it.

## A whole read

When the range is the whole run (`scope: whole`), read only how the pieces interact, not each piece again: each was read as it landed. Look for what no single piece shows: a contract one piece changed and another still assumes, an ordering right in each piece and wrong across them. What the pieces duplicate is the structure reviewer's.

## The record

Write one file under `record/`, these lines flush left, ahead of your issues or attempts:

```
reviewed: <a>..<b>
question: adversarial
result: <pass|flag|fail>
scope: <piece|whole>
```

`<a>..<b>` is the range you read; `b` is the head your answer is about. Rate each finding, write its lines and set `result` by `severity.md`, pushed to you with these checks.
<!-- CHECKS-ADVERSARIAL-END -->
