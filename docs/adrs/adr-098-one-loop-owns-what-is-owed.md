---
governing-skill: agent-skills:documentation-and-adrs
sdlc-step: 2
epic: epic-23-bionic-tech-debt
wave: wave-56-a-release-converges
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
status: Proposed (Step 7, 2026-12-02)
created: 2026-12-01
---
# ADR-098 — One loop owns what is owed

## Status

**Proposed** (Step 7, 2026-12-02). Drafted with the spec of wave 56 on 2026-12-01, from its decisions D5, D8 to D14 and D23, before the build. Checked here against the head of the run after the rebuild of what is owed landed, `0416498b`, and its reviews. It amends ADR-080's decision 3, "An unchanged print wakes nothing". All eight parts were built. The reviews found that a watcher's pass could use up the telling of an act, and that acts were keyed from a cut line. Three fix rows mended one place each, and the person then ruled a rebuild: what is owed is read from the run's state by one list, and nothing records what was said. The rule does not yet reach seven narrower cases the critic deferred, the witness sends two kinds of false alarm, and the loop was never driven through a turn that succeeds. Each is stated under Consequences.

## Context

The released watcher wakes the session when the tick's print changes. Three field reports (issues 58, 59 and 81) are one fault seen three ways. An act that is named once and not taken is never named again, so a run sat idle for an hour after a landing. A turn that dies on a failed request ends with no clean turn end, so no watcher is started after it and a wake whose turn died is the last one sent. A watcher that is killed leaves a record that still reads watching.

The person rejected a mended watcher at D5 and asked for the design an overnight run can be relied on, with no model turn spent while the run is quiet.

A throwaway measured the platform on Claude Code 2.1.333 (record/wave-56-a-release-converges/proto-wake.md). A dead turn fires a hook of its own, and a waking hook registered on it is started and wakes the session. A wake whose turn fails is not sent again by the platform. The platform holds the ninth quick wake in a row and does not count a wake from a hook that ran two seconds or more. A child left by a hook outlives the hook and the session's process.

## Decision

One loop per run owns what is owed, and a wake is owed until a pass no longer names its act.

1. **The pass reads the level.** Run by the watcher, the tick prints every owed line whether or not its digest moved, and the wake line is composed from those lines. A landing is a kind of its own. This reverses ADR-080's decision 3 for the pass only; the orchestrator's own tick still prints one line over an unchanged digest.
2. **A wake repeats at a gap.** The watch record holds the owed key, the time of its last wake and the count. The same key wakes again at the interval doubled per wake, to 60 minutes at most. A new key wakes at once. The filter that told each cause once goes, except for the person's restart.
3. **Four events start the loop.** The watcher is registered with the platform's wake on the turn end, the dead turn, the session start and an agent's end. The record is the lock.
4. **No wake under two seconds,** so none counts toward the platform's limit.
5. **A pass is a bounded child.** A failed pass is counted and the watcher goes on, a hung pass is ended at a limit, and the third failure in a row wakes once.
6. **A dead record is rewritten** by every hook that reads it.
7. **A witness phones, no more.** The watcher leaves one child that outlives it by ten minutes. It sends one message to the person's phone when no watcher claims the record after a wake, or when its watcher is gone with no record of resting. It never wakes the session and never starts anything.
8. **The phone carries only what waits on the person.** The first send and the repeat both ask who the ask waits on.

## Consequences

- **The loop was built as decided.** The pass prints every owed line over an unchanged digest, and a landing is a kind of its own (T8). The record holds the owed acts and the gap doubles to 60 minutes (T10). The watcher is registered on the turn end, the dead turn, the session start and an agent's end (T12). Every wake comes at least two seconds after the claim (T10). A pass is a bounded child with a limit of three intervals or 15 minutes, whichever is longer; the third failure in a row wakes once as `FAILED`, and a signal writes `killed` (T11). Every hook that reads a dead record rewrites it as `lost` (T9). The witness phones and starts nothing (T13). The send and the repeat keep only an ask that waits on the person (T26).
- **The gap was keyed wrongly twice, and fixed twice.** As first built, the gap keyed only the lead act, so a new act behind an owed lead waited up to 60 minutes (the first adversarial review, finding 1). T61 gave each act its own entry in the record, with its own time and count. The second adversarial review found the acts were read back from the wake line after it is cut to 120 characters, so an act past the cut was never keyed (finding 1). T68 has the composer hand the watcher every act's key whole, beside the line it shows. The rebuild below put the four lines the tick composes whole (the plan unreadable, the interval refused, a merge and a delivery) on the same list, so no wake is keyed from its words.
- **What is owed is read from the run's state.** The pass was meant to read the level, but upstream of it the tick told some kinds once per session, and a pass's tick used up that telling, so a wake of theirs whose turn died was the last one sent. T63 stopped a pass writing to the tick's told file. Four kinds were left: `GATE` and `RECONCILE` through the digest a pass wrote, `GOAL` through the round whichever tick opened (the second adversarial review, finding 3), and `PLAN unreadable` composed only on a changed print. The auditor refuted AC-1.1 and AC-2.2 for them. Asked for the design from first principles, the person ruled a rebuild (D50), and T69 built it on four rules:
  1. A line the tick prints states the run's state now: printed while its fact holds, gone when it does not. Nothing records that a line was said.
  2. One list holds what is owed, each act put on it once by one helper, `watch_owe`, with its kind, subjects and words. The tick's print and the watcher's wake are two views of that list; the wake parses no printed text.
  3. The watcher remembers only its own wakes, each act's last wake and count, and the person's restart.
  4. Only the session's own tick writes the digest and the told file. A pass reads them and writes neither, so a pass never marks the session as shown anything. A pass still acts on the run (it lands a row, writes a stop order, opens an ask), and those acts are state the next tick reads.

  Each kind now has a fact that makes it owed and a fact that ends it. `GATE` is owed while its request stands and its ask is unsent; a request stands while its asker is the lead or still live. The digest holds no gate field, so ADR-042's consequence that "a lost or symlinked tick digest re-raises every pending gate request" no longer holds. `GOAL` is owed while the goal reads missed and it has no round, or its last round closed as reached; a round the person's reply closed is their ruling on that miss and stands while the goal still reads missed. `RETURNED` is owed while the return has no later ready or landing and the writer's tree stands as it was queued: its head the newest ready's commit, its status clean. A writer that has begun the fix has changed its tree; one still writing its report has not, so a return that comes back seconds after the ready is said. A tree or ready that cannot be read leaves the return owed. `NOT-LANDED` is owed while the landing is refused. `PLAN unreadable` is owed while the facts say so. The merge's lines are owed while rows are out or the close refuses. `DELIVERED` is owed while the close's account, the one file the close leaves (`close-<sid8>.out`, its path built once by `close_account`), reads delivered and the session's told file does not hold that delivery, whichever pass or person closed the run (T75, on the person's ruling D51). It is read on the engaged path too, so a session that has begun a new run still hears an untold delivery: engaging is no end. Its wake names `session-poker.sh tick` as the act's end, and the session's own tick tells it once printed. A session that no run engages starts a watcher only while that account stands. A stand-down for load is owed while the order names an agent still on a fresh panel, and the order is written once. A landing stays owed until the session's own tick has told it, read from the told file. `RECONCILE` is no longer a wake kind: the act it names is in the task list, which is the harness's and which the tool cannot read; the session's own tick still says it. The restart is told once by design. Each changed kind went red first on a second pass over an unchanged run, and green at the rebuild's head, except `GOAL`: no suite fixture builds a plan with a `## Goals` section, so the goal's owed and ended facts, and the person's ruling standing, are pinned by drives only. The load reading is pinned with a planted stop order, not a real one, and the restart's suite first ran in the whole run after the rebuild, which went red on two pins of the old rule, one of them the restart's; both were rewritten to the rule with no code changed (T74). The critic's third pass, at `5edeb2d4`, drove the rebuild and found the fast return and the ruled goal fixed.
- **What the rule does not yet reach.** Some facts the rebuild reads are wider or narrower than the act they stand for. The session's own unchanged print leaves out a return, a refused landing and a gate request that its wake still names. A gate request from a reader with no name never stands, so it is never raised. A finished agent's stop order can be read as a stand-down for load. A goal the person ruled on, then reached, then missed again is not asked again. A returned row that is dropped stays owed for the rest of the run. A delivery's account is never removed, so for the rest of the session every hook event starts a watcher, a pass and a witness that rest at once. `stopped <agent id>` over a roster it cannot write refuses with a reason that is not the one that stopped it. Each is a deferred finding of the critic's third or fourth pass. Two more the third pass deferred, the unchecked start read from a stale panel and the delivery ended by the pass's own close, were then ruled fixed (D51) and are written above. The end line of an unchecked start is spelled by its two writers, hooks/stop.sh and stop-orders.sh, a debt the structure review carries.
- **A start without its checks is its own subject.** Behind an owed `NOTIFY` it took that act's key and waited out that act's gap (the second adversarial review, finding 2). The rebuild owes it with the agent as its subject. As first rebuilt it read the agent live from the panel, and a stale panel read live, so a pass woke the session for an agent long gone (the critic's third pass, finding 3). T75 makes the end a fact the tool records: when an agent stops, hooks/stop.sh appends a `start-unchecked/v1|event=end` line of its id if the roster holds that agent's start, and the start is owed while no end of its id follows it and no acked row carries the id. An agent ended by TaskStop or with its session never reaches that hook, so `stop-orders.sh stopped <agent id>` writes the same end, and the wake names that verb. The panel is not read for this kind. A resumed agent whose id no roster row carries goes through the start's join again and, if still unplaced, writes a new start and is owed again.
- **The witness sends two false alarms.** It reads a watcher's own `killed` rest as a loop that is gone, so any watcher ended by a signal phones the person; the walk saw it live after a `TERM`. It also reads "no watcher claimed within ten minutes" as "no turn followed the wake", so a woken turn that runs longer than ten minutes with no agent ending phones while the session works (the first adversarial review, findings 3 and 4, deferred; T13's record names both). The orchestrator's view is that both should be fixed before the witness is relied on overnight.
- **The tick's told file has one writer, and the guard is in it.** A landing the tick made appended through a symlinked told file, because the symlink and folder checks stayed at the other callers (the second adversarial review, finding 4). The rebuild builds the file's path once and puts the checks in its one writer: the session's own tick only, never through a link, only in a safe folder.
- **The live walk reached only the platform's side.** On Claude Code 2.1.334, turns that died on `authentication_failed` started a watcher from the dead-turn hook, and it woke the session again five times with nothing typed, at gaps of 13 to 48 seconds and never at the platform's wake limit. A killed watcher's record was set right by the next dead turn's watcher, though for 25 seconds a plain read named a dead watcher. No turn could succeed in a scratch home, so the wake that lands once requests succeed was not driven, no turn died on a refused connection, and no pass failed or hung (`record/wave-56-a-release-converges/walk.md`). The spec's risk that the walk would measure a refused connection on the installed version again was not met.
- **This run was driven by the installed 2.5.0,** whose watcher wakes only on a change. The loop is proved by its suites and the walk, not by the run that built it. The repeat's cost, estimated at about 36 more wakes than wave 55's 120, was not measured.
- An unattended run that owes one of the kinds above is woken until the act is taken or the person is told. A quiet run costs no model turn, as before.
- The standing rule "never an OS cron or a resident process" (ADR-004, ADR-012, ADR-080) is narrowed by one case. The witness is a process that outlives its hook. It is not installed, is started by no schedule, and ends ten minutes after its watcher. Nothing depends on it staying alive: stall detection is the loop's, and the witness only reports that the loop is gone.
- The loop rests on platform behaviour measured on one version for one kind of failure. If a later version stops starting a waking hook on a dead turn, the loop falls back to the turn end and the session start, and the witness's message is what is left.
- A session whose process died is reported and not resumed.
- Between a failed review and the birth of the first fix row from it, a turn end still sends the waiver to the phone once (T26).

## Alternatives rejected

- **Mend the watcher only.** It keeps a watcher that reads changes. Ruled out at D5.
- **A job run by the machine's scheduler.** It cannot wake the session and is an install surface that rots in silence.
- **The session's inbox as the carrier.** Its wire is undocumented, a line from outside the session's processes is held in one permission mode, and the two-second floor removes the case it alone solves.
- **A detached process that sends the wake again.** Nothing outside the platform's hooks can wake.
- **Two watchers that keep each other.** Both die with the platform's process.
- **A scheduler that is a program.** The end state. A release of its own.
