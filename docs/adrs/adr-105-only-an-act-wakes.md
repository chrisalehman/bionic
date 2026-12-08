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
# ADR-105 — Only an act wakes

## Status

**Proposed** (Step 7, 2026-12-05). Written at Step 7 of wave 57, as its spec named it, from decisions D10 to D13, under the frame the person ruled "D1: 1". Checked against `6b1cf255`, the head where the last build row landed and the one whole run passed, and brought to `938cf650`, the head after the last fix row landed, where the fix rows touch it; T80 and T81 change nothing it decides. Reviewed whole at `6b1cf255` (`critic-adversarial.md`, `critic-structure.md`, both flag) and in piece over `6b1cf255..22d96132` (`critic-adversarial-r2.md`, `critic-structure-r2.md`, both flag); the reviews of the range after `22d96132` are listed in the 2.7.0 entry's reviews section. It amends ADR-098's decision 2, "A wake repeats at a gap", which now holds only for a wake whose turn died, and its decision 7, "A witness phones, no more", since a taken act left owed past the limit now phones once from the loop. It amends ADR-095's rule that "A turn end refused for time alone is refused once", which goes, and closes for the commit wall the hole ADR-095 named, "The deadline is checked only between commands". It also narrows ADR-095's "A session that is not engaged is never refused for any of this": a wall still running at its deadline answers late before it knows whether the session is engaged. All four parts were built. The late turn end was installed by hand into the copy that drove this run, on the person's ruling D24; the stop hook did not get the wall's new structure; and the same rule, that nothing repeats without a new fact, reached the landing line through a defect that looped it for seven hours. Each is stated under Consequences.

**Amended by** ADR-111 (Proposed 2026-12-07), which deletes decision 2's quiet arm: an agent silent past its notes' cadence no longer wakes the session, and the one message for a taken act still owed past the limit remains. The Decision below is as it was ruled; ADR-111 states what no longer holds.

## Context

2.6.0 woke the session for every act still owed, again and again at a doubling gap, whether or not a turn had already seen the wake. A turn that took a wake and chose to wait was woken again for the same fact. A hold, such as a row waiting only on a whole run in flight, composed a wake line though nothing could be done about it.

The turn end refused when it ran out of time, once, and then admitted the next with a line, so a slowed machine cost a model turn every other end. The commit wall armed its deadline as a trap the shell runs only after the current program ends, so one slow child carried the refusal past the host's limit: 20.66 seconds against 14.

## Decision

A wake names an act, and it is not sent again until a fact the act rests on moves.

1. **A wake's key is the act and its facts** (D10). The kinds that lacked a fact gain one, and the key is the kind, its subjects and that fact. The watcher started at a turn's end stamps that end, and a key woken before the stamp is taken. A dead turn stamps nothing, so its wake is sent again at 2.6.0's gap. A hold composes no line.
2. **A quiet agent is an act** (D11). An agent silent past its cadence wakes the session. A taken act left owed past the limit is sent to the phone once; with no channel declared, setup says so once.
3. **A late turn end is a fact** (D12). A turn end past its deadline exits clean and silent every time and writes one `hand what=turn-end-unjudged` line. The refusal, its counter and the every-other pass go. What it did not judge is owed by the loop's next pass.
4. **The wall answers in time** (D13). The commit wall's body runs as a background group the parent waits on, with the deadline armed before the first read. A commit the host ran past a cut wall is recorded as unjudged by its tool-use id, and `ready` and the next wall refuse while one stands.

## Consequences

- **Facts on the keys** (T11). The key is `KIND:subjects@facts`, its facts cut at 40 characters. A return is keyed on its event's whole line and a gate request on its hash and length.
- **The stamp** (T12). The watcher writes it on the turn's end, and `watch_owed` reads it. A turn end that closes a turn which never saw the wake still counts the wake as taken; the phone is the net, as the spec's risk said.
- **Holds** (T13). A merged run with rows out is a hold, and so is a whole run due while its run is in flight, which the spec did not name. `RECONCILE` left the dispatch page's wake kinds.
- **Phone once** (T14). The limit is `WATCH_GAP_MAX`, an hour, not the witness's ten minutes. With no channel declared the entry is marked phoned and nothing is sent; setup says so once.
- **A width answer stays** (T15). The pass writes the width key it asked on its room event, and `width --why` records it, so the same facts ask no second time.
- **An answer is kept by the facts it is about** (T78, the person's ruling D35, 2026-12-05). As built, the key also hashed the free room beside the rows, because criterion AC-6.2 named the room as a fact whose change asks again. But WIDTH is asked only when the free room is one and no writer row is ready, so that term was the same number at every asking and no answer was ever about it; the case written for the criterion went red on unchanged code. The criterion was corrected (the requirements page keeps its old words under "Amended at Step 5"), and the key now holds the waiting rows with their waits and the landed count: the room is the condition for asking, not a fact of the answer. A change of room alone asks nothing, and a case pins it. A run that holds an answer under the old key is asked once more after the upgrade.
- **The late turn end** (T16, T17). `stop_late` writes its line and exits 0 in silence; the release card counts late ends. It was installed by hand into the 2.6.0 copy that drove this run, on the person's ruling D24, with the old files kept in the record; the first late end under it, at 00:15 UTC on 2026-12-05, ended clean with its one line. The run's log now holds 228 `turn-end-unjudged` lines, from both the old refuse-once and the new form.
- **The late wall** (T30). A late wall exits 0 with the host's own `deny` answer and writes `hand what=wall-late`; a refusal keeps exit 2. With the deadline armed before the first read, a slow read left an engaged commit unjudged, so the orchestrator re-ruled: a wall still running at its deadline answers late, before it knows whether the session is engaged, and a body that has printed a pass stands. A session outside bionic meets it only when its own read takes the whole limit. The host's `onFailure: block` is not used.
- **The unjudged commit** (T31, T68). The wall keeps `admit-<session>.state`, and the recorder writes `hand what=commit-unjudged` for a commit no admit holds. One ends when it leaves the range or a `bypass` names its commit; no new verb. A commit made on the working branch itself has an empty range, a failed commit names the head it left, and that the host's two hooks carry the same tool-use id is read from its documents, not proved here. The close's dry-run ask of the wall left an admit file behind until T68 removed it.
- **Two suite cases went stale behind the rules** and were fixed in this wave: the notify suite's watcher case built a world whose row in flight is now an orphan the tick rightly will not leave to the person (T62), and its no-channel close counted the wall's admit file as a ledger (T63).
- **The stop hook keeps its old deadline.** Its trap still waits for a foreground child; the wall's group structure was not given to it. Carried.
- **The same rule reached the landing line** (T70). A lint line that quoted a pipeline went into a return's detail with its `|`, the log refused the value, the refusal was thrown away, and the drainer took the same commit again with nothing recorded between: 15,010 passes over seven hours on one row of this run (Issue 100). The one writer of a return now cleans every value and reads the log's answer, writing the return once more with a fixed detail if it is still refused, and the drainer stops with one line rather than carry a row's same commit twice with nothing recorded. The installed copy was patched by hand on the person's order until 2.7.0 is installed.
- **What was not driven here.** The run was driven by 2.6.0 with only the late turn end installed by hand. The idle run that prints nothing, the stamp and the phone are proved by their suites and the walk.
- ADR-098's two witness false alarms stand and are still deferred.

## Alternatives rejected

- **A positive record of what each judgment covers,** as the backstop for an unjudged commit. It would refuse the line's own merge commits.
- **A turn end that keeps refusing when late.** A turn end is no gate on an act that cannot be undone, and at 2.6.0 it cost a model turn every other end on a slowed machine.
- **The same wake sent again at a doubling gap.** What 2.6.0 built and what the person asked to be rid of. It stays only for a wake whose turn died.
- **A quiet agent read as a hold.** It would silence the stall issue 81 reported.
