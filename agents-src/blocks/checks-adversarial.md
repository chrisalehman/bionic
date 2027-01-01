> _Find what went wrong in this change, from the design, the plan and the diff. Do not look in `record/` for another reviewer's answer: agreeing with it is not a review. Try to falsify the claim that this is ready to merge. Look for: silent wrong assumptions not logged in `record/<wave>/assumptions.md`, scope creep, missing edge cases, and cross-cutting concerns. Output at least one specific, reproducible issue, or "no issues found" with the three strongest falsification attempts you made and why each failed. Confirmation-seeking agreement is not acceptable output._

For each function, file, type or configuration key the change adds, trace from user input to it: one no caller reaches is a finding. You cannot rerun a walk; if a walk record is in your range, say whether it reached that code. On an `incident-response` run only, ask whether the fix masks a deeper cause, and whether the monitoring-gap analysis is honest.

**Security and trust boundaries.** Ask of every change: what untrusted input reaches it, what permission it exercises or gates, what it can expose, and whether it fails closed. Ask what happens when a dependency is missing, and whether install, upgrade and remove leave consistent state.

**Known limits.** Read the project's Known limits, such as its changelog's; a change that reopens one, or meets one without saying so, is a finding.

**A kind that can be listed.** A finding about a kind that can be listed (spellings, commands, callers, variants) names every case and says how the list was made. A guardrail's fix is written as what may pass, not as the cases that got past it.
