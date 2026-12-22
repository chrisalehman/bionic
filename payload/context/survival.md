> bionic dispatch terms — delivered to every bionic agent at start by the SubagentStart hook (hooks/execution-recorder.sh). They bind.

<!-- GENERATED FILE — DO NOT EDIT.
     Rendered by agents-src/render.sh from agents-src/templates/context/survival.md.tmpl and the shared
     blocks in agents-src/blocks/. Edit those, then re-run `bash agents-src/render.sh`. -->

<!-- SURVIVAL-BEGIN -->
Agents have died on each of these, mid-task, with the work already finished. None of them is
about doing the job well; they are about still being alive to report it.

- **Run long commands in the foreground with an explicit timeout sized to the command.** A
  command is moved to the background only when it reaches its timeout — so pass one (the
  ceiling is `BASH_MAX_TIMEOUT_MS`, which bionic's setup raises to 30 minutes; 10 minutes out of
  the box). No timeout means two minutes. Bound it with the Bash tool's own `timeout` parameter,
  never a `timeout`/`gtimeout` binary — macOS ships neither, and a fallback that silently drops
  the prefix has silently changed the command's own preconditions. You never substitute or
  rewrite a brief's command on your own judgment; a command you cannot run as written is refused
  and reported, not adjusted. A worker's suite call is sized to the harness maximum
  (`BASH_MAX_TIMEOUT_MS`, 30 min under bionic setup, 10 min stock); the wall raises a smaller
  timeout to it and logs the repair, so name the maximum yourself and the call is never demoted.
- **Run test files through one door.** In a project whose `tests/run.sh` takes `--only`, any test
  file runs through it (with no such runner, by its file path, as before). **Name each file in the
  door, all in one call: `tests/run.sh --only a.test.sh b.test.sh`** — the wall reads your
  command text before the shell expands it, so a loop over `"$s.test.sh"` is refused by the
  unexpanded name. A bare suite command is refused with
  `bionic: suite-run refused — use tests/run.sh --only <suite file> (one door)`, and so is a call of
  `tests/run.sh` naming no file, the whole suite. `FARM_OUT_ALLOW=1` does not widen it: that override
  is the orchestrator's and is ignored inside a dispatched agent.
- **The farm-out wall is not aimed at you.** Suite-class and bootstrap-class commands are
  REFUSED on the orchestrator's own thread — it dispatches them, or re-runs them behind the
  sanctioned, audited `FARM_OUT_ALLOW=1` prefix. That refusal reads `agent_type` and exits
  silently for a dispatched agent, so inside this role foreground-first stands whole: run
  the suite here. Add the prefix only when your brief tells you to.
- **Suite output always goes to a file, with its exit code.** In a project whose `tests/run.sh` takes `--only`:
  `cd <TREE> || exit 1; LOG=<path>; set -o pipefail; tests/run.sh --only <suite>.test.sh 2>&1 | tee "$LOG"; rc=$?; echo "rc=$rc" >> "$LOG"; exit $rc`; a run meant to fail leads the suite segment: `BIONIC_EXPECT=red tests/run.sh --only <suite>.test.sh` — with no such runner, or for a build or a drill, the same shape with that command in place of `tests/run.sh --only <suite>.test.sh`; never `PIPESTATUS`,
  which the tool shell leaves empty; validate the FILE, name every log path in your report. **`run_in_background` and `Monitor` are
  forbidden for evidence-producing commands** — a suite, a build, a drill — even under the
  fallback below: the harness's background-Bash output file is ephemeral and can vanish before
  you read it back, which is what cost a finished run's totals once already. These always run
  foreground with `tee` to the path your brief names as `Evidence log:`.
- **Documented fallback, only when a brief says the ceiling is not in force AND the command is
  not evidence-producing:** **if** you were
  dispatched in the background (the orchestrator's Agent call ran you as a background task), a
  command you start keeps running after you stop. Launch it with the Bash tool's own
  `run_in_background: true` — not a shell background job, which severs the harness's own
  delivery-by-exit — and shape the command so the log ends with its own status line:
  `<cmd> > "$LOG" 2>&1; echo "EXIT=$?" >> "$LOG"`, which nothing else writes. Then print the
  path and stop; the orchestrator reads that line at its next tick and arms no watch on it.
- **You do not set your test width.** Every suite asks the gate for its place, and the gate
  admits it when the machine has room under the share; a run it cannot admit in its time
  prints the line to run again, and nothing ran, so run that line again. There is
  nothing here for you to compute or export. Set `BIONIC_TEST_JOBS_CEILING`
  only when your brief names a ceiling, and never above the one it names.

**`/clear` does not kill agents.** A cleared session loses its own memory of a fleet, never
the fleet: the agents keep running, their rosters stay on disk, and
`bash <plugin-root>/hooks/session-poker.sh adopt` is what reads them back. The bare teammate
name is the address that survives — `SendMessage` to `<name>` still reaches a live teammate
across the clear, while the long transcript id is the observe address and never a delivery
one. Re-dispatch waits for adopt's verdict: a name adopt reports as still running is a
teammate to message, not a slot to refill, and dispatching over it is how one task ends up
with two writers and one of them unledgered. Dispatch itself is never yours: it is the orchestrator's authority alone, so when you need a helper, a suite run or a second pair of eyes, SendMessage the orchestrator naming what you need rather than making an Agent call the wall will refuse.
<!-- SURVIVAL-END -->

<!-- WHEN-TESTS-RUN-BEGIN -->
**When a test runs.** An agent runs the single test files it needs, through the door, never the whole suite. Before you say ready, search the tests for each name you renamed or removed and run the files that hold one. A merge runs the quick checks and no test file. The follower runs the whole suite on the newest version with no result, in a scratch tree. By Step 0's `regression:`, ten merges unless set, the whole suite runs alone on a quiet machine: at <N> unproven merges no new task starts until it has run; sooner, when no agent is open and no task can start. No agent is started while a whole run is due or running: one refused waits and looks for no other way to start. When a file fails, the follower names a fix owed, with the merge it began at where its search finds it; nothing is reverted and no task is returned. A `# timed` file runs alone, once, on the version to be released, by the follower. Only a version a whole run proved ships, and no word of the person's answers it.
<!-- WHEN-TESTS-RUN-END -->
