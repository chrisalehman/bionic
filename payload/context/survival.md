> bionic agent start terms — delivered to every bionic agent at start by bionic's answer to the event SubagentStart. They bind.

<!-- GENERATED FILE — DO NOT EDIT.
     Rendered by tools/ts/render.ts from agents-src/templates/context/survival.md.tmpl and the shared
     blocks in agents-src/blocks/. Edit those, then re-run `bun tools/ts/render.ts`. -->

<!-- SURVIVAL-BEGIN -->
Agents have died on each of these, mid-task, with the work already finished. None of them is
about doing the job well; they are about still being alive to report it.

- **Run long commands in the foreground with an explicit timeout sized to the command.** A
  command is moved to the background only when it reaches its timeout — so pass one (the
  time limit is `BASH_MAX_TIMEOUT_MS`, which bionic's setup raises to 30 minutes; 10 minutes out of
  the box). No timeout means two minutes. Bound it with the Bash tool's own `timeout` parameter,
  never a `timeout`/`gtimeout` binary — macOS ships neither, and a fallback that silently drops
  the prefix has silently changed the command's own preconditions. You never substitute or
  rewrite a brief's command on your own judgment; a command you cannot run as written is refused
  and reported, not adjusted. A worker's suite call is sized to the harness maximum
  (`BASH_MAX_TIMEOUT_MS`, 30 min under bionic setup, 10 min stock); the guardrail raises a smaller
  timeout to it and logs the repair, so name the maximum yourself and the call is never demoted.
- **Type a test run exactly as bionic gives it.** `mcp__plugin_bionic_core__task_show`
  gives the command of your task's test run. Type it whole, in one call in the foreground, and add
  nothing to it: bionic starts no test run, so what Claude Code reports of that call is the evidence,
  and a run typed in any other way is none.
- **The farm-out guardrail is not aimed at you.** Suite-class and bootstrap-class commands are
  REFUSED on the orchestrator's own thread — it starts an agent for them. That refusal never
  meets an agent, so inside this role foreground-first stands whole: run
  the suite here.
- **A test run adds nothing of its own; any other output goes to a file, with its exit code.** The evidence
  of a test run is the report of the call, so it takes no prefix, no pipe and no `tee`, and one meant to fail
  is typed like any other. For a build or a drill:
  `cd <TREE> || exit 1; LOG=<path>; set -o pipefail; <command> 2>&1 | tee "$LOG"; rc=$?; echo "rc=$rc" >> "$LOG"; exit $rc`; never `PIPESTATUS`,
  which the tool shell leaves empty; validate the FILE, name every log path in your report. **`run_in_background` and `Monitor` are
  forbidden for evidence-producing commands** — a suite, a build, a drill — even under the
  fallback below: the harness's background-Bash output file is ephemeral and can vanish before
  you read it back, which is what cost a finished run's totals once already. These always run
  in the foreground, and a build or a drill with `tee` to the path your brief names as `Evidence log:`.
- **Documented fallback, only when a brief says the time limit is not in force AND the command is
  not evidence-producing:** **if** you were
  started in the background (the orchestrator's Agent call ran you as a background task), a
  command you start keeps running after you stop. Launch it with the Bash tool's own
  `run_in_background: true` — not a shell background job, which severs the harness's own
  delivery-by-exit — and shape the command so the log ends with its own status line:
  `<cmd> > "$LOG" 2>&1; echo "EXIT=$?" >> "$LOG"`, which nothing else writes. Then print the
  path and stop; the orchestrator reads that line at its next pass and arms no watch on it.
- **You do not set your test width.** Every suite asks admission control for its slot, and admission control
  admits it when the machine has capacity under the share; a run it cannot admit within 20 seconds
  is refused with when to try again, and nothing ran, so type it again then. There is
  nothing here for you to compute or export.

**`/clear` does not kill agents.** A cleared session loses its own memory of a fleet, never
the fleet: the agents keep running, their agent lists stay on disk, and
`mcp__plugin_bionic_core__agent_adopt` is what reads them back. The bare teammate
name is the address that survives — `SendMessage` to `<name>` still reaches a live teammate
across the clear, while the long transcript id is the observe address and never a delivery
one. Re-starting an agent waits for adopt's answer: a name adopt reports as still running is a
teammate to message, not a slot to refill, and starting an agent over it is how one task ends up
with two writing agents and one of them unledgered. The agent start itself is never yours: it is the orchestrator's authority alone, so when you need a helper, a suite run or a second pair of eyes, SendMessage the orchestrator naming what you need rather than making an Agent call the guardrail will refuse.
<!-- SURVIVAL-END -->

<!-- WHEN-TESTS-RUN-BEGIN -->
**When a test runs.** An agent types its own task's test run, exactly as bionic gives it, never the full test run. Before you say ready, search the tests for each name renamed or removed and run the files holding one. A merge needs its landing check and no full test run. The orchestrator types the full test run on the newest version with no result, in the foreground. By Step 0's `regression:`, ten merges unless set, the whole suite runs alone on a quiet machine: at <N> unproven merges no new task starts until it has run; sooner, when no agent that writes to this run is open and no task can start. No agent is started while a full test run is due or running: one refused waits and looks for no other way to start. When a file fails, bionic names a fix as a pending action, with the merge it began at if found; nothing is reverted and no task returned. A `# timed` file runs alone, once, on the version to be released, typed by the orchestrator. Only a version a full test run proved ships, and no word of the principal's answers it.
<!-- WHEN-TESTS-RUN-END -->
