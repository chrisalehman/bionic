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
# ADR-110 — The kept state holds answers

## Status

**Proposed** (Step 7, 2026-12-07). Written at Step 7 of wave 58 from the design's D18 to D22 and the person's ruling D5
("D5: 1"), checked against `e435bc5df`. Its flat-load criterion, AC-9.1, ships as not met on the person's ruling D45
("D45: 1"), with the work to meet it carried. Its start-ceiling criterion, AC-11.1, ships as not met on the person's
ruling D46 ("D46:1"), with the work to meet it carried: close starts 1,021 programs against its ceiling of 1,011, and
the suite judges seven of the nineteen ceilings. Reviewed whole at that head (`critic-adversarial-2.md`,
`critic-structure-2.md`, both flag, no S1 or S2).

It **amends ADR-107**. What ADR-107 decided stands: a command learns the present from a kept state and the log's new
lines, the kept state is disposable, and a suite waits on an event. These parts of the tracked copy,
`docs/adrs/adr-107-the-present-is-kept.md`, no longer hold:

- Line 45, "falling back to the reader only when the present cannot load": the standing approvals have no fallback of
  their own. When the kept state cannot be used, `present_read` runs the one fold over the whole log (D33, T17).
- Line 47, "The landing history is kept": the landing lines are no longer kept, and `line_lines` is deleted (T18). The
  landing readers ask the answers: a record per row and per attempt.
- Line 48, "The code key is the text of the code that writes the present, compared by the shell … Each read compares
  about 8 KB of key": the key is now present.sh's own source text read from its file, `READER_IDENTITY`, and the three
  programs other files lend the fold, so both shells hold the same key (T87). The kept file's head part is 23,797 B on
  the 1,500-line copy, not about 8 KB (T87.md).
- Lines 49, 50 and 52, which name `tests/lib/starts.ceiling` as the release's gate and say two ceiling tables stand:
  `starts.ceiling` is deleted, and `SC_CEILING` in `payload/scripts/lib/ceilings.sh` is the one table, which the release
  check reads (D21, T5).

**Superseded by** ADR-116 (Proposed 2026-12-11), "The log is the only record". The kept state, its plain-lines file,
its key and the fold that wrote it are deleted, and a command works its answers out afresh from one read of the log.
Decisions 1 and 2 below no longer hold. Decision 3, a hook timed under the shell its first line names, and decision 5,
the third late refusal guides, stand as built. Decision 4 stands for the table: `SC_CEILING` is still the one table of
start ceilings, and every key of it is now judged by `tests/time-target.test.sh`, which replaced `tests/flat.test.sh`
(ADR-119).

## Context

2.7.0's timed commands stopped reading the log whole, but the kept present each one loaded held most of the run's
lines: 2,531,919 B at 11,701 lines against the log's 2,618,647 (CHANGELOG 2.7.0, Known limits). It kept 21 kinds of
line as written, where every reader wanted a record per row, a latest value per key, a set, a count, a running sum or
the last line (`design-kept-answers.md`). Under the system shell, the turn-end hook took 7.84 s at 20,001 lines, past
its 7 s cut, and the commit wall 8.23 s (`research-measure-270.md` §3). Nothing measured what a command loaded, the
speed tool timed every hook under the newer bash and gave the dispatch wall no time, and two tables of start ceilings
disagreed on all seven commands they shared.

## Decision

The kept state holds answers, not history, and every number about it is read from the tool that measures it.

1. **The kept state holds answers** (D18). One fold turns each new line into a landing record per row and per attempt,
   the latest verdict per commit or tree and suite, the ordered landings, sets, counts and running sums, the last room
   and stop, and one entry per ruling, dispatch, decision, birth and person's act. The same fold runs over the whole
   log when the kept file cannot be used, so the two paths cannot differ.
2. **The kept file is plain lines** (D19). One record a line, led by its kind. The shell reads the head lines for
   freshness and awk reads the rest. `log_append` folds each control byte in a value to a space.
3. **A hook is timed as it runs** (D20). The speed tool starts each hook under the shell its first line names, times
   the dispatch wall from a restored copy, and prints the bytes each command loads from the same run as its seconds.
4. **One table, the tool's count** (D21, D5). `SC_CEILING` states every ceiling, and the speed tool prints each count
   on its own copy. The suite judges seven of the nineteen against the table (`tests/flat.test.sh` §CEILING, cases C1
   to C7: tick, card, check, resume, sitrep, stop, wall); the other twelve are counted and not judged, so a count over
   its ceiling among them passes the suite. Holding every one is AC-11.1, not met and carried (D46). Halving the starts
   is not a target (D5).
5. **The third late refusal guides** (D22). The wall counts refusals for time in a row, and the third prints the doctor's
   command and the verb that declares a hand act.

## Consequences

- **Flat load is not met** (AC-9.1, D45). Every command that loads the kept state loads more on a longer log. From
  1,914 to 20,001 lines, per 1,000 lines (T73.md §2): tick 248,447 B, release card 228,131, resume 314,751, situation
  report 225,529, checked advance 29,323, turn end 26,771, commit wall 33,126, close 1,159,326, cold watch pass 323,657,
  ready 286,038, session start 449,176. close, ready and the session start still read the whole log. dispatch, guard,
  engage and permission load the same bytes from 5,850 lines on.
- **What still grows in the kept state.** The answers keep one epoch per suite run in `count|of=run` (about 11 B a run),
  each verdict's entry in its attempt's `ran=` list (about 44 B), and one record per run name; the facts keep one line
  per kept candidate and run (`research-flat-bytes.md` §1; `critic-adversarial-2.md` finding 7). So the kept state grows
  by a small entry each suite run, against the design's rule that its size follows the plan, the landings and the
  person's acts. Meeting AC-9.1 as written takes bounded per-run and per-candidate records, the landing report's
  figures folded at landing, the kept file split by kind, one read a command, and the facts' readers moved onto
  answers (`research-flat-bytes.md` §4). That work is carried.
- **What did improve.** Between about 1,900 and 11,700 lines at 100 rows, the wave head before T18 loaded 2.41 to
  38.07 MB more per command; at T18's head 0.40 to 4.30 MB more (`research-flat-bytes.md` §5). On the same span this
  head loads tick +2,829,250 B, card +2,905,643, resume +3,806,556, situation report +2,636,646, checked advance
  +419,413, turn end +373,255 and commit wall +377,233 (T73.md §2). The kept file itself grew 193,129 B between the two
  copies, where the wave head before T18 grew 2,072,206 B against the log's 2,203,524 (T18.md, F-BYTES). 2.7.0 counted
  no loads; the only figure for it is a lower bound of 1,885,309 B more per command (`research-flat-bytes.md` §5).
- **The three hooks hold their deadlines under the system shell.** At 20,001 lines, under `/bin/bash` 3.2.57, medians of
  three (T73.md §3): the commit wall 2.97 s against 11, the turn end 0.91 s against 7, the dispatch wall 1.90 s against
  22. Before, 2.7.0 took 8.23 s and 7.84 s for the wall and the turn end, on a copy whose kept state the verbs had
  written under bash 5 (`research-measure-270.md` §3); its dispatch wall was not timed. On a copy built under
  `/bin/bash` its hooks took 4.89, 4.29 and 8.84 s (T19.md).
- **The key serves either shell** (T87). 2.7.0's key was the shell's own print of the fold's functions, which bash 3.2
  and bash 5 print differently, so a state one shell wrote was rebuilt whole by the other. Before T87, at 20,000 lines,
  the turn end took 9.12 to 9.46 s and the wall 11.02 s for it (T19.md). The cost of the new key: any edit to
  present.sh, a comment included, rebuilds every kept state once, and the head part grew from 16,763 to 23,797 B, so a
  command loads a constant 7.8 to 76 KB more (T87.md). The whole-log path's filter, `reader_events`, is not in the key
  (`critic-adversarial-2.md`, lead 1).
- **The steers at about 5,850 lines are missed.** Middle of three (T73.md §4): the tick 4.31 s against 3, the release
  card 5.87 s against 3, resume 5.86 s against 5. Those times include the speed tool's byte counting, which 2.7.0's
  tool did not do, about 0.2 s on the card and resume. Measured at `60ed666cc`, and present.sh and proof.sh are the
  same at `e435bc5df`. Against 2.7.0 with counting off on both sides, alternating in
  one window (`research-slower-than-270.md`): the card is level; the tick is slower by about 0.1 s, about 2 %; resume
  is slower by 0.24 to 0.33 s, about 5 %. The resume gap is the scan this record's plain-lines file brought:
  `_present_scan` (present.sh:203-211) reads the kept file one line at a time in a shell loop, on every call, where
  2.7.0 spent nothing there. Holding each kind's lines once a command, or one awk slice, is carried with the flat-load
  work, and timing with the counting off with the speed tool's next change.
- **Counts against the one table.** Every key is within its ceiling at every length but one (T73.md §5, T90.md §3 and
  §4). close starts 1,021 against its ceiling of 1,011 in the checkout, where T73's clone read 1,013; the cause of the
  8 is not traced, and 2.7.0 read 1,049 (T90.md §4). The kept watch pass starts 54 against 56; T73's 452 was the speed
  tool counting a whole pass, because its pr copy's first fetch moved `origin/main` and unsettled the look, which T90
  mended in the tool. The turn end starts 30 against 32 and the commit wall 141 against 141. 2.7.0's tool read 36 and
  144 for those two because it folded its own handoff line on every run (T4.md); they are within on the tool's copy.
  The tick, the release card and resume start 460, 612 and 635, under ceilings of 483, 622 and 661 that were not
  lowered. The suite judges seven of the nineteen keys (`tests/flat.test.sh` §CEILING, C1 to C7); close and the kept
  watch pass are among the twelve it does not judge, so close's count over its ceiling passes the suite. AC-11.1 is not
  met, and the person ruled that the release ships with it stated as not met, the work to meet it carried (D46).
- **Counts and times come from different shells** (`critic-adversarial-2.md`, finding 10). A hook's starts are counted
  under the tool's bash, because only bash 4.1 and later can write a trace to a separate descriptor, and its time is
  taken under `/bin/bash`, which starts more programs.
- **Reads.** The tick reads the answers 15 times on the long copy, two of them new for inherited proof lines, about
  776 KB that 2.7.0 served from memory (T18.md; `critic-adversarial-2.md`, lead 5). Two doors read the answers,
  `line_answers` and `_proof_read`, and they fail differently when the kept state cannot be loaded: one reads the whole
  log, the other answers nothing (`critic-structure-2.md`, finding 3).
- **Typed control bytes become spaces** (T6). Thirty bytes, 0x01 to 0x1F less line feed and carriage return, and 0x7F,
  are folded to a space in every logged value; line feed and carriage return are still refused.
- **The speed tool.** Hooks run under their own shell (T2), the dispatch wall is timed (T3), counts come from the
  tool's own copy with its own `HOME` (T4), the pr copy fetches from its own origin (T90), and a copy that is not built
  prints why (T89).

## Alternatives rejected

- **A long-lived process that owns the log, or leaving the shell for the reader.** Each would still load whatever the
  kept state holds, so neither removes the growth. The first adds a lifecycle and a second reader for when it is
  absent; the second adds a dependency the plugin does not ship.
- **Escaping the separator in the kept file's writer.** It needs an unescape on every load, byte by byte in the shell.
  With one record a line there is nothing to escape.
- **Refusing a typed value that holds a control byte.** The person's act would be lost.
- **Running a hook under a newer shell when one is installed.** It fixes the time on one machine and leaves every stock
  one as it is.
- **The tests' table as the one table of ceilings.** The doctor needs the table in an install, and the tests do not
  ship.
- **A key of the fold's programs alone** (T87). A change to the shell that feeds the fold can change the kept file's
  content with the programs unchanged; run-predicate's KP2 shows it.
