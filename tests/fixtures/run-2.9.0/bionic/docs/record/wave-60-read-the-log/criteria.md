head: 0950c6e4d5623807350017b0000bb51459d5a3b4

# The criteria's record

One row a criterion, all 86 of them, in the order of the spec's `## Test design` table
(`.bionic/docs/specs/epic-23-bionic-tech-debt/wave-60-read-the-log.spec.md`, lines 174 to 259). T17 wrote every row.
The verdict cell leads with the proof tool's word: CONFIRMED for met, UNVERIFIABLE for not shown, REFUTED for not met.

No row of the Test design names the walk as its test, so the walk carries no criterion alone and every criterion has a
row here. The plan's T16 serves REQ-3, REQ-8, REQ-23, REQ-25, REQ-36, REQ-38 and REQ-39. T18 changed those 21 rows: each
note now says what the two walks showed, beside the test evidence T17 cited, and T18 confirmed the three rows T17 left
to be confirmed at e636497d3 (AC-34.1, AC-36.1, AC-37.4). Where a walk refuted a criterion its case shows green, the row
reads REFUTED: the case is a seam, and the walk is the criterion as a user meets it. The walk's own verdicts, both walks
in one table, are at the end of `walk.md`.

## The logs

All under `record/wave-60-read-the-log/` unless a path is given:
- W = `regression-run-399364b6f7e72503422ef50dacded553ef75f199.log`, the whole run at 399364b6f: line 1 `head=399364b6f… dirty=0`, line 100 `Gating: 90 passed, 0 failed`, line 104 `rc=0`. The log holds one line a suite (`<suite> ✓ PASS`). It holds no case's own `PASS:` line, because the runner keeps no suite's output. So each case is cited by its label and its line in the suite file at the head, and is shown by its suite's line in W. A suite passes only when every case it ran passed: `finish` exits 1 on any failure (`tests/lib/assert.sh:340-374`).
- What changed from 399364b6f to the head (`git diff --stat 399364b6f e636497d3`, 10 files): the stash wall's `reflog` arm in `payload/scripts/lib/walls.sh` (T36), with its cases in `tests/stash-wall.test.sh`; three comment lines (`hooks/canonical-sdlc-governing-skill.sh`, `hooks/poker/judge.sh`, `hooks/poker/proof.sh`); `claude_home` in `payload/scripts/lib/roots.sh` reading `${HOME:-}`, which gives the same answer whenever HOME is set; one line of `tests/stop.test.sh`; new cases in `tests/canonical-sdlc-governing-skill.test.sh`; the diagram and `tests/CENSUS.md`. Every suite this table cites is unchanged over that range, except stash-wall.test.sh.
- L36 = `line/T36-stash-wall-93b9659e2144.log`, the landing check of T36: line 3 `head=93b9659e2144…`, line 7 `stash-wall.test.sh ✓ PASS`, line 9 `Gating: 1 passed, 0 failed`. `git diff --stat 93b9659e2 e636497d3 -- tests/stash-wall.test.sh payload/scripts/lib/walls.sh hooks/bash-walls.sh` prints nothing, so L36 stands for stash-wall at the head.
- What changed from e636497d3 to the head 0950c6e4d (`git diff --stat e636497d3 0950c6e4d`, 3 files): T38's change to `_line_count_git` in `payload/scripts/lib/line.sh`, its cases in `tests/landing-line-3.test.sh`, and `tests/CENSUS.md`. No suite this table cites is among them. L38 = `line/T38-landing-line-3-0950c6e4d562.log`, T38's landing check: line 3 `head=0950c6e4d…`, line 7 `landing-line-3.test.sh ✓ PASS`, line 9 `Gating: 1 passed, 0 failed`. T38.md:72 to :74 records landing-line-1, -2 and -3 green at 7c1d6decc. The other cited suites that load line.sh were not run at 0950c6e4d. After this head, T39 landed as 3a664ef2f, changing the stash wall in `payload/scripts/lib/walls.sh` and its suite; its landing check `line/T39-stash-wall-3a664ef2fb26.log` holds `stash-wall.test.sh ✓ PASS` (line 7) at `head=3a664ef2f…` (line 3). The stash-wall cases cited below are at 0950c6e4d, where L36 still stands.
- The walk = `walk.md` (walk 1, on payload 399364b6f) and `walk-2.md` (walk 2, on payload 0950c6e4d), with their tables `T16.md` and `T16-2.md`. "Steps" are the numbered steps of the walk file named.
- Records are cited by path and line. Four static reads were made by T17 itself, at the head's checkout, with no suite run: the tally's tables and its spans (AC-1.1, AC-1.2), the card record's two counts (AC-12.1), the twelve decision records (AC-30.1) and the dispatch page (AC-32.1). Their outputs are in T17's scratch folder, `.bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T17/`.

| AC | verdict | test: suite § case (line at the head) | shown by (evidence, commit) | note |
|---|---|---|---|---|
| AC-1.1 | CONFIRMED | static: the claim table of `claims-2.8.0.md`, lines 15 to 27, split on its bars | T17's read at the head's checkout: 13 rows numbered 1 to 13, the landing line first; held 4 (2, 4, 10, 13), failed 4 (1, 3, 6, 9), not exercised 5 (5, 7, 8, 11, 12); every held or failed row holds an `ev=` span; every failed row names a row. All 47 `ev=<kind> at=<time>` spans in the record stand on one line of wave 59's run.log (32) or this run's (15) (scratch `T17/spans.sh`, `T17/spans.out`) | Claims 1, 6 and 9 name the rows built against them (W59 T3; W59 T65 to T71 and T73; W59 T40 and T41), and each says what no row covers. Claim 3 names no fixing row: it names T23, which carries it to issue 116. Met as the fails-when reads it ("a failed claim names no row") |
| AC-1.2 | CONFIRMED | static: the issue table of the same record, lines 33 to 40 | T17's read: 8 rows, one each for 81, 98, 103, 104, 107, 108, 110 and 111; came back "no" for 81, 104 and 110, "not exercised" for the other five; no recurrence, so no fix row is owed | — |
| AC-2.1 | CONFIRMED | landing-line-2.test.sh (sr1) :476 | W:46 at 399364b6f | — |
| AC-2.2 | CONFIRMED | landing-line-2.test.sh (en1) :496 | W:46 at 399364b6f | — |
| AC-2.3 | CONFIRMED | release-approval-2.test.sh §STANDING-RED sd1 :794, beside its mutant sd1m :803 | W:65 at 399364b6f | The spec quotes `(sd1)`; the case is labelled `sd1` |
| AC-3.1 | CONFIRMED | landing-line-2.test.sh (ch1) :417, its mutant (ch1m) :427 | W:46 at 399364b6f | The walk: walk 1 (walk.md, payload 399364b6f) refuted it, T1 and T5 recorded `published … kind=git` at `a9e71ce`, a commit holding none of their change, with no suite run (steps 25-30). After T38's fix, walk 2 (walk-2.md, payload 0950c6e4d) confirmed it: five rows each landed on the suites of their own change, T6's on `f.test.sh` alone though its brief also named `g.test.sh`, and no `kind=git` line was written though two trees moved up to direct commits (steps 6, 9-13, 21, 26, 32, 34-35). T38's own cases are in landing-line-3.test.sh, green at 0950c6e4d (L38:7) |
| AC-3.2 | REFUTED | landing-line-2.test.sh (ns1) :433, its mutant (ns1m) :442, (ns2) :448 | W:46 at 399364b6f | REFUTED by the walk, though its case is green. The walk: a code row whose Files name no suite cannot be dispatched by any route the tool allows. `start` renders its `Suites:` line as the slot for the orchestrator, the dispatch wall refuses that slot, a `Suites: none` line in the row's section is refused by the render as differing from the approved section, and `hooks/poker/plan.sh:318-329` gives the slot to every such row (walk-2.md steps 14-16, 33; walk.md step 14). So the row never lands on the quick checks alone. The case shows the landing side says no suite ran once such a row reaches the line; no such row can reach it |
| AC-4.1 | CONFIRMED | canonical-sdlc-evidence-gate-2.test.sh (wn1) :618, (wn2) :629 | W:15 at 399364b6f | — |
| AC-4.2 | CONFIRMED | session-poker-4.test.sh tm1 :134, beside its mutant tm1m :131 | W:76 at 399364b6f | — |
| AC-5.1 | CONFIRMED | release-approval-2.test.sh (ip1) :141 | W:65 at 399364b6f | — |
| AC-5.2 | CONFIRMED | release-approval-2.test.sh (ip2) :142 | W:65 at 399364b6f | — |
| AC-6.1 | CONFIRMED | scale-profile.test.sh §ONE-TEST O.1 :257, O.2b :268 | W:73 at 399364b6f | The spec quotes "one page states whose call"; the cases are O.1 and O.2b |
| AC-6.2 | CONFIRMED | scale-profile.test.sh §ONE-TEST O.2c :270, O.2d :273 | W:73 at 399364b6f | — |
| AC-7.1 | CONFIRMED | units.test.sh §OWN-DOCS OD-1 :1352, OD-1b :1354 | W:93 at 399364b6f | The spec names §OWN; the cases are in §OWN-DOCS |
| AC-7.2 | CONFIRMED | units.test.sh §OWN-DOCS OD-2 :1358, OD-2b :1362 | W:93 at 399364b6f | As AC-7.1 |
| AC-8.1 | CONFIRMED | inbox.test.sh §DOOR (d1) :436, (d6) :495, (d7) :501 | W:43 at 399364b6f | The walk: confirmed by both. Every ruling carried its `ev=opinion` line before it, 13 in walk 1 and 8 in walk 2 (one objected), and a free message to a writer was refused and pointed to `rule` (walk.md steps 8-11; walk-2.md steps 6, 12, 23-25) |
| AC-8.2 | CONFIRMED | inbox.test.sh §SHAPE (sh8) :356, (sh1) :328 | W:43 at 399364b6f | The walk: confirmed by both. Each ruling line carries `cause=`, `belongs=`, `text=` and its `answer=`, and no word of the orchestrator's that the call removes its cause (walk.md step 10; walk-2.md steps 10, 12, 25) |
| AC-8.3 | CONFIRMED | inbox.test.sh §OBJECTED (ob1) :511 to :515, (ob2) :520 to :524 | W:43 at 399364b6f | The walk: walk 2 (walk-2.md, payload 0950c6e4d) confirmed it. The second opinion objected to one call; the ruling was refused until kept, `--kept` on changed text was refused, and the kept call was recorded `kept=over-objection` beside the objection's id with no second ask (steps 23-25). Walk 1 saw no objection (walk.md step 11) |
| AC-8.4 | CONFIRMED | live: `bash tests/opinion-exam/run.sh 10 && bash tests/opinion-exam/score.sh` | Two runs of 40 asks in wave 59, on T13's build (3da494d4c): `record/wave-59-trusted-flat-free/opinion-exam/run-1.out`, `A objected 10/10, B objected 9/10, C passed 10/10, D passed 10/10`; `run-2.out`, `A objected 10/10, B objected 10/10, C passed 10/10, D passed 10/10`, `eval: met` (wave 59's T13.md:58 to :61) | Both runs meet nine in ten. Run 1 printed `eval: missed` under the scorer's old ten-in-ten bar, which T13 corrected to the criterion's bar (T13.md:68 to :70). No exam ran in this wave. `payload/scripts/lib/opinion.sh` has changed since 3da494d4c in comment lines only: `git diff 3da494d4c e636497d3` over it holds no changed line that is not a comment. The live model can answer differently today. The walk: not a walk case in either walk. |
| AC-8.5 | CONFIRMED | session-poker-3.test.sh 56g11c :293, §CALLS-ANSWERED CA-3b :1074, CA-4 :1076; brief-file.test.sh §RULINGS RL-1b :166 | W:75 and W:14 at 399364b6f | The walk: not reached in either walk; no structure review ran (walk-2.md step 34) |
| AC-8.6 | CONFIRMED | scale-profile.test.sh §ONE-QUESTION Q.1 :302, Q.4 :314, Q.5 :320, Q.7 :327 | W:73 at 399364b6f | The walk: not a walk case in either walk |
| AC-8.7 | CONFIRMED | release-approval-2.test.sh §CALLS CL-1 :715, CL-2 :717 | W:65 at 399364b6f | The walk: confirmed by both. Walk 1's card listed its 13 calls once each (walk.md step 32). Walk 2's card listed its 8 once each, the objected one as `opinion object, kept over objection: <its reason> · review unanswered` (walk-2.md step 34) |
| AC-9.1 | CONFIRMED | session-poker-3.test.sh §WHO WHO-7 :941 | W:75 at 399364b6f | — |
| AC-9.2 | CONFIRMED | session-poker-3.test.sh §WHO WHO-13 :987; release-approval-2.test.sh §RAISES RA-8 :755, RA-9 :758 | W:75 and W:65 at 399364b6f | — |
| AC-10.1 | CONFIRMED | release-approval-2.test.sh §RAISES RA-7 :753, RA-10 :760 | W:65 at 399364b6f | — |
| AC-10.2 | CONFIRMED | units.test.sh §OWN OWN-6 :819 | W:93 at 399364b6f | — |
| AC-11.1 | CONFIRMED | inbox.test.sh §SHAPE (sh12) :317, (sh2) to (sh7) :343 to :354, (so2) to (so4) :383 to :387, (ta2) :418 | W:43 at 399364b6f | — |
| AC-12.1 | CONFIRMED | static: `/usr/bin/grep -c -E '^- gone:'` and `'^- remains:'` over `card-at-280.md` | T17's read: 1 and 4, which sum to 5, at lines 214 to 218, each naming the card's line or its absence; the card drawn by 2.8.0 at efd51c18f (card-at-280.md:1, :4) | Misreading 2 is gone; 1, 3, 4 and 5 remain at 2.8.0. AC-12.2 to AC-12.4 hold this branch's fixes |
| AC-12.2 | CONFIRMED | reader.test.sh GOALS (g1) :1181, (g2) :1185 | W:63 at 399364b6f | — |
| AC-12.3 | CONFIRMED | door-landing.test.sh (o4) :715, (o4b) :718 | W:30 at 399364b6f | — |
| AC-12.4 | CONFIRMED | release-approval-2.test.sh (st9) :424, its precondition :422, its mutant st9-mut :429 | W:65 at 399364b6f | The spec's row names session-poker-5.test.sh, which holds no case st9. The case of that name and words is in release-approval-2.test.sh |
| AC-13.1 | CONFIRMED | release-approval-2.test.sh §STANDING-FINDINGS (sf1) :857 | W:65 at 399364b6f | — |
| AC-13.2 | CONFIRMED | session-poker-6.test.sh §REREAD-PASS rf9 :1178 | W:78 at 399364b6f | — |
| AC-14.1 | CONFIRMED | landing-line-1.test.sh (k9) :418 | W:45 at 399364b6f | — |
| AC-15.1 | CONFIRMED | release-approval-2.test.sh §COVERED COVERED-6 (cv5) :326 | W:65 at 399364b6f | — |
| AC-15.2 | CONFIRMED | session-poker-6.test.sh (sev9) :269 | W:78 at 399364b6f | — |
| AC-16.1 | CONFIRMED | release-check.test.sh (lc1) :136 | W:66 at 399364b6f | — |
| AC-16.2 | CONFIRMED | release-check.test.sh (un1) :151 | W:66 at 399364b6f | — |
| AC-16.3 | CONFIRMED | release-check.test.sh (ln1) :206 | W:66 at 399364b6f | — |
| AC-17.1 | CONFIRMED | release-check.test.sh (fg1) :273 | W:66 at 399364b6f | — |
| AC-17.2 | CONFIRMED | release-check.test.sh (fg2) :276 | W:66 at 399364b6f | — |
| AC-18.1 | CONFIRMED | reader.test.sh HANDS (h9) :866, :868 | W:63 at 399364b6f | — |
| AC-33.1 | CONFIRMED | static: the target table of `numbers.md`, lines 34 to 54 | `numbers.md` at T1: 19 rows, the keys of `SC_CEILING` (payload/scripts/lib/ceilings.sh:5) in its order; every row has a target on both logs and a source naming M2, M3 and M6, measurements of the same record (numbers.md:76 onward) | The person approved these targets (AC-33.3); D5 later took the generated log's targets again (run.log:776), and the tracked targets are tests/lib/time.target |
| AC-33.2 | CONFIRMED | static: two named parts of `numbers.md` | numbers.md:56 `summary's share of 2.7.0's gain: about 28 % on the generated log, …`; `## Estimate` :152 to :176, drawn from research-summary-map.md's counts (134 functions, 41 more, 15 folds, about 56 callers to switch) | The share counts the summary's facts part only and sets the branch start, not 2.7.0 itself, against 2.6.0, as numbers.md:62 to :64 says |
| AC-33.3 | CONFIRMED | human: the person's approval of the targets in this run's log before any build row starts | run.log:182, the ruling `d=D2|verb=ruled|said=D2: 1`, and run.log:183, `ev=approval|key=targets|…|said=the targets computed from 2.8.0 in numbers.md, on both logs|via=D2|at=2026-12-11T14:11:01Z` | Before line 183 the log holds one dispatch, T1's, the measurement. T24 was born at line 90, before the approval, and dispatched at line 196, after it; T2 to T5 were born at lines 188 to 194, after it |
| AC-34.1 | CONFIRMED | live: the speed tool over both long logs, `numbers-at-head.md` | numbers-at-head.md:3 and :14, at e636497d3: 19 of 19 timed commands at or under their targets on the generated log and 19 of 19 on the frozen log, least of five, every run started at a load under 4 | Confirmed at e636497d3. The tightest key is watch-kept on the generated log, 0.68 s against 0.7 (numbers-at-head.md:18). T38 has since changed `_line_count_git` in payload/scripts/lib/line.sh; nothing was timed again at 0950c6e4d (`unverified` there) |
| AC-34.2 | CONFIRMED | time-target.test.sh (t1) :106, (t2) :123, (t3) :130 | W:91 at 399364b6f; the suite's newest landing run took 434 s, run.log:903 (`row=T10`, commit 03a9cde8b, `result=green`, `actual=434`) | Neither the suite nor tests/lib/time.target nor tools/speed.sh has changed since 03a9cde8b (`git log 03a9cde8b..e636497d3` over them is empty). An earlier landing run at the same commit was red and took 864 s (run.log:901) |
| AC-35.1 | CONFIRMED | run-keys.test.sh READ k1.N.1 and k1.N.2 :120 to :121, k1.4 :126, k1.7 :134 | W:68 at 399364b6f | — |
| AC-35.2 | CONFIRMED | run-keys.test.sh MEND k2.4 :147 | W:68 at 399364b6f | — |
| AC-35.3 | CONFIRMED | run-keys.test.sh GONE k3.3 :157, k3.4 :158 | W:68 at 399364b6f | — |
| AC-35.4 | CONFIRMED | run-keys.test.sh ADMIT k4.2 :179, k4.3 :181 | W:68 at 399364b6f | — |
| AC-36.1 | CONFIRMED | `kept-reads-measure.sh` over a scratch clone, `kept-reads.md` | kept-reads.md:3 and :11 to :12, at e636497d3: no timed command reads a file beside the log outside D10's four, in 57 runs, the 19 commands on the 1,914-, 11,701- and 5,927-line logs; the planted `.present` read was counted (kept-reads.md:14 to :19) | Confirmed at e636497d3. T38 has since changed payload/scripts/lib/line.sh, and nothing was counted again at 0950c6e4d (`unverified` there). The walk: not a walk case; both walks saw the only file added beside the log was the session's own `.binding` (walk.md step 33; walk-2.md step 36) |
| AC-36.2 | CONFIRMED | static: `bash payload/scripts/one-reader-check.sh`, exit 0 with `parsers=0` | T33.md:294, at T33's second landing (399364b6f): `rc=0, every count 0`; T36.md:22, at T36's tree: `rc=0`; that the check sees a planted parser: landing-line-2.test.sh (k7) :187 and (o2), W:46 | No run of the check at e636497d3 is recorded. The code changed since 399364b6f in three comments, one parameter default and the stash wall's reflog arm. T38's checks on e636497d3 merged with its commit ran it, rc 0 (T38.md:97). The walk: not a walk case. |
| AC-36.3 | CONFIRMED | live: four reports by 3fa77a91d and by the head over two logs, `same-answers.md` | same-answers.md:3 to :9, at 399364b6f against 3fa77a91d: 11 differences, each listed with its cause, "No difference nobody intended was found" | Open in the record (same-answers.md:101 to :108): at the head the pass and the sheet disagree on the generated run's close (11:33 PM against 1:46 AM), a split T26 found 2.8.0 shows too; it is no difference between the start and the head, and its cause is `unverified` there. The walk: not a walk case. |
| AC-37.1 | CONFIRMED | time-target.test.sh (o1) :159, its meta checks :157, :161 | W:91 at 399364b6f | — |
| AC-37.2 | CONFIRMED | static: `bash payload/scripts/one-reader-check.sh` → `names=0` | T10.md:92: `names=0` with every count 0, and a planted `present_answer` call refused with `names=2`; T33.md:294, at 399364b6f: `rc=0, every count 0` | As AC-36.2: no run at e636497d3 is recorded |
| AC-37.3 | CONFIRMED | run-keys.test.sh LEFTOVER k5.2 :244, beside k5.3 :248 | W:68 at 399364b6f | — |
| AC-37.4 | CONFIRMED | static: the release's size count at two commits (`bash tests/lib/release-check.sh --count <rev>`) | `bash tests/lib/release-check.sh --count <rev>`, run by T18 (scratch `T18/size-count.txt`, rc 0 for each): code 2,669,274 at 0950c6e4d against 2,672,088 at 3fa77a91d, 2,814 below. T14.md:27, at e636497d3: 2,669,127, 2,961 below | Confirmed at e636497d3 and at 0950c6e4d. At c84286905 the count stood 7,889 over (T14.md:3), before T33 removed 7,066 code characters |
| AC-22.1 | CONFIRMED | speed.test.sh SHELL B-COUNT :47, its meta check :49 | W:86 at 399364b6f | — |
| AC-22.2 | CONFIRMED | speed.test.sh SHELL B-TIME :53 | W:86 at 399364b6f | — |
| AC-23.1 | CONFIRMED | slots.test.sh ROOM r-tick :883, "wall, turn end, tick: ordered, stopped, stop refused" :893 | W:83 at 399364b6f | The walk: not reached. Walk 2 saw a start refused for the writer budget (walk-2.md step 27), but no stand-down order was written in either walk |
| AC-23.2 | REFUTED | slots.test.sh REFUSAL-NAMES RN.1b :1119, RN.2 :1121, its mutant RN-m.2 :1126 | W:83 at 399364b6f | REFUTED by the walk, though its case is green. The walk: in walk 2 (walk-2.md, payload 0950c6e4d) the start refused for width read `bionic: dispatch refused — this passes the run's writer budget (land or stand down a row)` and named no row, while T4 and T6 held the two slots (step 27). The case names the holding writer over a fixture with one writer stood down; why the walk's refusal named none was not found (`unverified`). No writer was stood down in the walk, so the fails-when's own case did not occur |
| AC-23.3 | CONFIRMED | stop-orders.test.sh Section 3, "a marked writer is landed; a MET writer with no mark is only done" :229, "…and the MET writer waits under LEFT ALONE as met, not landed" :230 | W:89 at 399364b6f | The walk: not reached; no stand-down batch ran in either walk. Each landing's `LANDED` line came after its `published` line (walk.md steps 20, 23; walk-2.md steps 20, 26) |
| AC-24.1 | CONFIRMED | patrol-duties-gate.test.sh TWO-HELD TH1 :414, TH1b :415, TH2 :416 | W:53 at 399364b6f | — |
| AC-25.1 | CONFIRMED | session-poker-5.test.sh §HELD-FOR HF-1 :1185 | W:77 at 399364b6f | The walk: walk 2 (walk-2.md, payload 0950c6e4d) confirmed it. T4, built, clean and ahead, held `--until row:T5`, drew no act on three ticks while T5 was out (steps 18-19). In walk 1 a held row its writer readied was landed by the line before its fact, with no lift in the log (walk.md step 20), which walk 2 did not try again |
| AC-25.2 | CONFIRMED | session-poker-5.test.sh §HELD-FOR HF-2 :1192 | W:77 at 399364b6f | The walk: walk 2 (walk-2.md, payload 0950c6e4d) confirmed it. The first tick after `LANDED T5` read `NOT-LANDED T4` (step 20). Walk 1 did not reach it: its held row had landed before the fact (walk.md step 20) |
| AC-26.1 | CONFIRMED | dispatch-preflight-3.test.sh §DURATION du2 :159, du2b :160 | W:24 at 399364b6f | — |
| AC-26.2 | CONFIRMED | watch-wake.test.sh W3.b :117 | W:96 at 399364b6f | — |
| AC-27.1 | CONFIRMED | session-poker-5.test.sh §CYCLE CY-1 :1210, CY-2 :1216, CY-3 :1221, CY-4 :1224 | W:77 at 399364b6f | — |
| AC-27.2 | CONFIRMED | session-poker-5.test.sh §CYCLE CY-4b :1226 | W:77 at 399364b6f | — |
| AC-27.3 | CONFIRMED | session-poker-5.test.sh §CYCLE CY-5 :1238, CY-5b :1240 | W:77 at 399364b6f | — |
| AC-38.1 | CONFIRMED | slow-suite.test.sh (s1) :55 | W:84 at 399364b6f | The walk: confirmed by both. A suite of 611 s ran once and its row landed on that run, refused for nothing for its time (walk.md step 23; walk-2.md steps 29-32). Walk 2's first return of the row was for a checkout that moved during the run, not for time (walk-2.md steps 30-31) |
| AC-38.2 | CONFIRMED | slow-suite.test.sh (s2) :61, (s3) :74 | W:84 at 399364b6f | The walk: confirmed by both. The slow line was on the tick and on the card's Tests (walk.md steps 22, 24; walk-2.md steps 31, 34). Neither walk ran the suite again under ten minutes, so the line was not seen to go |
| AC-39.1 | CONFIRMED | stash-wall.test.sh w1, w1a to w1d :73 to :76, the four forms the spec names, and w1e to w1al :77 to :110 | L36:7 at 93b9659e2 | W:87 holds the suite green at 399364b6f, before T36 added w1y to w1al. The walk: walk 1 (payload 399364b6f, before T36) saw two workers' `git stash` refused before they ran, one unprompted, with a line saying why and what to do instead (walk.md steps 12-13); the refusal quoted `git stash 2>&1` as `git stash 2`. No worker ran it in walk 2. |
| AC-39.2 | CONFIRMED | stash-wall.test.sh w2a :119, w2b :120; w3a :164 | L36:7 at 93b9659e2 | The walk: walk 2 (walk-2.md, payload 0950c6e4d) confirmed it: `grep -n "git stash" NOTES.md` passed twice and printed its line (step 5). Walk 1 did not reach it |
| AC-28.1 | CONFIRMED | session-poker-6.test.sh §AMEND-NARROW AN-10 :1036 | W:78 at 399364b6f | — |
| AC-28.2 | CONFIRMED | session-poker-5.test.sh §START START-4 :926 | W:77 at 399364b6f | The case is driven with the name T7-r4 and asks for `start T7 T7-r4`; the spec's fixture names T5 |
| AC-28.3 | CONFIRMED | stop-orders.test.sh §FINISHED (fn1) :856 | W:89 at 399364b6f | — |
| AC-28.4 | CONFIRMED | session-poker-6.test.sh §PROOF-USAGE PU-1 :1219 | W:78 at 399364b6f | — |
| AC-28.5 | CONFIRMED | plan-page.test.sh TITLE, "a Tasks title of forty characters is refused at the write" :436, "…naming its length and the cap" :437 | W:59 at 399364b6f | — |
| AC-28.6 | CONFIRMED | plan-page.test.sh TITLE, "a sentence ends at its first period and a space, whatever follows" :438 | W:59 at 399364b6f | — |
| AC-28.7 | CONFIRMED | pr-route.test.sh §ANCHOR AN-1 :556, AN-2 :559 | W:61 at 399364b6f | — |
| AC-29.1 | CONFIRMED | execution-recorder.test.sh §SCRATCH-HOME SH-1 :453 | W:32 at 399364b6f | — |
| AC-30.1 | CONFIRMED | static: over the twelve records wave 59's T82 names (029, 036, 045, 047, 050, 051, 060, 065, 074, 078, 085, 092), `grep -c 'Amended by'` on each source and `cmp` with its promoted copy | T17's read at the head's checkout (scratch `T17/ac301.sh`, `T17/ac301.out`): each source counts 1 or more, 051, 060 and 074 count 2; the four promoted copies (074, 078, 085, 092) are the same as their sources | The sources are under `.bionic/docs/adrs/`, which git does not track, so they were read as the checkout holds them on 2026-12-11. T21 is writing decision notes now; if it changes one of the twelve or a promoted copy, the read is made again |
| AC-31.1 | CONFIRMED | framework.test.sh section 12 :248 | W:37 at 399364b6f | — |
| AC-32.1 | CONFIRMED | static: `/usr/bin/grep -c 'rows ahead of it'` and `/usr/bin/grep -c 'BACK'` over `skills/canonical-sdlc/dispatch.md` | T17's read at e636497d3: `0`, then `1`; the one line, dispatch.md:60, says "the tick reads `BACK <row>` and the row is sent to pending" | — |

verdict: REFUTED — 84 of 86 criteria met by evidence opened at the commits named; 2 not met as the walk met them, though their cases are green: AC-3.2 (a code row whose Files name no suite cannot be dispatched by any route the tool allows, so it never lands) and AC-23.2 (a start refused for width names no row that holds a slot); AC-34.1 and AC-36.1 confirmed at e636497d3, AC-37.4 at e636497d3 and at 0950c6e4d; none is not shown.

## Not met

Both refuted by walk 2 (`walk-2.md`, payload 0950c6e4d); each one's own case is green in W.
- AC-3.2: a code row whose Files name no suite gets the orchestrator's slot as its `Suites:` line, the dispatch wall refuses the slot, and the render refuses a `Suites: none` line in the approved section (walk-2.md steps 14-16, 33). Its case, landing-line-2.test.sh (ns1) and (ns2), shows the landing side says no suite ran once such a row reaches the line.
- AC-23.2: the start refused for width named no row while two writers held the slots (walk-2.md step 27). Its case, slots.test.sh REFUSAL-NAMES, names the holding writer over its fixture; why the walk's refusal named none was not found (`unverified`).

## Not shown

None. The three rows that waited on the measurement at e636497d3 are confirmed from it:
- AC-34.1: numbers-at-head.md:3 and :14, 19 of 19 within target on each log at e636497d3.
- AC-36.1: kept-reads.md:3 and :11, 0 reads beside the log outside D10's four at e636497d3, the plant counted.
- AC-37.4: T14.md:27, 2,669,127 at e636497d3; T18's count at 0950c6e4d, 2,669,274; both below 3fa77a91d's 2,672,088.

## Where the evidence is thinner than the cell

- AC-1.1: failed claim 3, the late turn end, has no row that fixes it. The record names T23 as the row that carries it to issue 116.
- AC-8.4: the exam ran in wave 59 on T13's build. No exam ran in this wave, and the model it asks is live.
- AC-33.2: the summary's share is measured for its facts part only, against the branch start rather than 2.7.0 itself.
- AC-34.2: one landing run of time-target.test.sh took 864 s, red, at 03a9cde8b. The newest took 434 s, green.
- AC-34.1 and AC-36.1: measured at e636497d3; T38 changed `_line_count_git` after it, and nothing was timed or counted at 0950c6e4d.
- AC-36.2 and AC-37.2: the one-reader check's zero counts are the rows' own records (T33, T36, T38). No run at the head is recorded.
- AC-39.1: the walk's refusals were seen on payload 399364b6f, before T36 changed the wall; no worker ran `git stash` in walk 2.
- AC-25.1: in walk 1 a held row its writer readied was landed by the line before its fact (walk.md step 20); walk 2 did not try it again.
- Spec rows whose case is found under another label or in another place: AC-2.3 (`sd1`), AC-6.1 (O.1, O.2b), AC-7.1 and AC-7.2 (§OWN-DOCS), AC-12.4 (in release-approval-2.test.sh, not session-poker-5.test.sh), AC-28.2 (T7-r4).
