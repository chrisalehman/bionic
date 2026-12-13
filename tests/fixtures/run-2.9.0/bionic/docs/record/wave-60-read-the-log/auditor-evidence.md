reviewed: efd51c18..693bffe8ccf46e325f527fe9547282d1ab60ede0
question: evidence
result: flag
scope: whole
head: 693bffe8ccf46e325f527fe9547282d1ab60ede0

# Evidence audit of wave 60, the whole of 2.9.0 (T19)

Read 2026-12-12, 8:20 to 8:45 AM PST, at 693bffe8c on wave/60-read-the-log, clean checkout. Criteria from the
requirements and the spec's Test design; evidence from `criteria.md`, the walk table at the end of `walk.md`, the rows'
records and logs. My scratch is `.bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T19/`.

**Answer.** 80 of 86 criteria are CONFIRMED at the head. 2 are REFUTED: AC-3.2 and AC-23.2, which the second walk refuted.
I found the cause of AC-23.2, which `criteria.md` left `unverified`. No waiver event for either is in the run's log yet.
4 are UNVERIFIABLE: AC-12.1 and AC-33.3 are human-tier rows that no `approve <AC>` names, and AC-34.1 and AC-36.3 are
live rows measured before T38 and T40 changed a function the measured commands call. The wave verdict is REFUTED. No
requirement lacks a design decision or a criterion. None of my three suite runs ran: the door refused the first.

findings: 7
finding: 1 S3 on hooks/poker/plan.sh:326 a code row that names no suite cannot be dispatched, so AC-3.2's landing is never reached
sentence: 1 A row that changes code but no test cannot be started by any route the tool allows; name a suite in its Files.
finding: 2 S3 on payload/scripts/lib/dispatch.sh:511 a start refused for width names no row when the dispatch has a second fault
sentence: 2 When a start is refused for the writer budget and for something else at once, the refusal does not say which rows hold the slots.
finding: 3 S4 off .bionic/docs/record/wave-60-read-the-log/criteria.md:55 AC-12.1 is a human-tier row with no approval of the person's naming it
finding: 4 S4 off .bionic/docs/record/wave-60-read-the-log/criteria.md:72 AC-33.3 is a human-tier row with no approval of the person's naming it
finding: 5 S3 on .bionic/docs/record/wave-60-read-the-log/criteria.md:73 AC-34.1's timings were taken at e636497d3, before T38 and T40 changed the pass every timed fold runs
sentence: 5 The times shown for the release were taken four landings before it, and the tightest command had 3 % room.
unrun: 5 time-target.test.sh
finding: 6 S3 on .bionic/docs/record/wave-60-read-the-log/criteria.md:81 AC-36.3's comparison was made at 399364b6f, before T38 and T40 changed which landings the pass counts
sentence: 6 The check that the reports print what they printed at the branch's start was made before the last two changes to how a landing by git is counted.
finding: 7 S3 on .bionic/docs/record/wave-60-read-the-log/run.log:1826 two criteria are refuted and the log holds no waiver of either
sentence: 7 Two criteria ship unmet; the card must carry their waivers before the release closes.

## Re-execution, and what the door refused

- **Refused, so `unrun`.** `cd <project root>; tests/run.sh --only time-target.test.sh` at 693bffe8c. The runner answered
  `refused — the proof of 693bffe8 is settled (proved, no build row open); a run nothing owes is the person's … Nothing
  was run.` My row has no tree, so none of the routes it names is mine. landing-line-3.test.sh and stash-wall.test.sh
  were not tried: same door, same head, same refusal. The refusal was sent to the team lead. Log:
  `T19/time-target-693bffe8c.log` holds the head and the porcelain line only.
- **Static, re-run at the head.** `bash payload/scripts/one-reader-check.sh <root>` over `git archive 693bffe8c`, extracted
  to `T19/tree`: all twelve counts 0, rc 0 (`T19/one-reader-693bffe8c.out`). Then the spec's two fails-when cases, each
  planted in a fresh copy (`T19/plant.sh`): a `grep` of a `RUN_LOG` in hooks/poker/tick.sh gives `parsers=1`, rc 1,
  `refused — parser hooks/poker/tick.sh:2194`; a `present_answer` call gives `names=1`, rc 1 (`T19/plant-*.out`).
- **Static, re-run at the head.** `bash tests/lib/release-check.sh --count <rev>` (git ls-tree and cat-file only):
  code 2,669,305 at 693bffe8c, 2,672,088 at 3fa77a91d, 2,783 below, rc 0 both (`T19/size-count.txt`).
- **Static, re-read now.** T17's `ac301.sh` over the twelve decision records: output byte-equal to T17's
  (`T19/ac301-now.out`, `diff` empty). `/usr/bin/grep -c` over dispatch.md gives `0` and `1`, over card-at-280.md `1` and `4`.
- **Human tier, re-read.** run.log:182 and :183, the ruling `D2: 1` and the approval of the targets, stand after the
  one dispatch before them (T1, the measurement, :71) and before T24, T3 and T2 (:196, :199, :203).
- **Live tier.** Not re-executed. The speed tool and the comparison are not suites, but neither is a small read-only
  probe, which is all the brief allows beyond the three suites.

## Coverage

Seeded mechanically. Requirements file: 36 REQs, 86 ACs. Spec Test design: 86 ACs. criteria.md: 86 ACs. The three
sets are equal (`T19/req-acs`, `T19/spec-acs`, `T19/crit-acs`, `diff` empty). Every REQ is cited by a decision's
`(D<n>; REQ-…)` group: `comm -23` of the REQ list against the cited set is empty. REQ-1 to REQ-18 and REQ-22 to REQ-32
are served by D15 alone, which carries wave 59's spec by reference. So for those, the chain runs requirement → wave 59's
decisions → criterion. I did not reopen wave 59's spec. No hole in the chain.

Covered in letter, thinner in substance:
- **REQ-34, "No command slower than 2.8.0."** The criteria hold each command to an approved target, which is 2.8.0's
  time over the same log times 1.25, rounded up to a tenth (tests/lib/time.target:2; numbers.md:12; D2 and D5, run.log:182,
  :776). At e636497d3, four commands on the generated log are slower than 2.8.0: watch-kept 0.68 s against 0.53 (1.28 times),
  engage 1.19, sitrep 1.13, watch-cold 1.04 (numbers-at-head.md:41-60). Each is within its target, so the criteria
  are met. The heading's words are not. The person approved the rule, so this is a note, not a verdict.
- **AC-1.1.** Failed claim 3, the late turn end, names T23, which carries it to issue 116 and fixes nothing
  (claims-2.8.0.md:17). The fails-when ("names no row") is not triggered. The sentence ("names its fix row") is met only
  in letter.
- **AC-35.2.** The case plants a value (run-keys k2.1 to k2.4). The criterion's second case, a value "left behind by a
  log that has moved on", has no case of its own. It is the same mend comparison, so k2.4 covers it in substance.
- **REQ-39 against D14.** T39 widened the wall past D14's words: every `git reflog` write is refused whatever it names
  (stash-wall w2k to w2n, w2y to w2aa, `git reflog expire --expire=now HEAD` among them). AC-39.2's reading cases still
  pass. Whether the wider refusal is the right design is the structure review's question, not this one.

## Power and authenticity, across rows

- **The whole run W.** regression-run-399364b6f….log, line 1 `head=399364b6f… dirty=0`, `Gating: 90 passed, 0 failed`,
  `rc=0`. The clone it ran in still stands at 399364b6f with a clean status (`git -C …/whole-run-3/repo rev-parse HEAD`).
  It is the one whole run, and it predates T36, T38, T39 and T40. T38 and T40 rewrote `_line_count_git`
  (payload/scripts/lib/line.sh:406-463). It is called from `line_state` (:471) and from the landing loop (:1823), so
  every command that folds the line runs it. Since then, the only runs over the head's line.sh are landing-line-3 at the
  head (line/T40-landing-line-3-693bffe8ccf4.log, `head=693bffe8c… dirty=0`, PASS) and landing-line-1, -2 and -3 on T40's
  tree. The other suites the table cites from W ran over the old function. `/usr/bin/grep -l 'kind=git' tests/*.test.sh`
  finds landing-line-3 alone, so no other suite asserts a git-counted landing. I judge the W rows to stand for the head
  on that ground. No suite proves it.
- **T40's green logs.** T40.md says green "at e698d9cfb". Its logs read `head=0950c6e4d… dirty=3`
  (T40/green-ll1.log, -ll2, -ll3): they ran on the uncommitted change, before the commit. The tree is gone, so whether
  its bytes equal e698d9cfb is `unverified`. T39's green2.log ends in an empty `rc=` line.
- **Red before green.** Sampled, and found where the row records say. T39/red.log: `128/184 passed, 56 failed` at
  0950c6e4d. T40/red-ll3.log: `107/109, 2 failed`. T38/red-ll3.log: `98/105, 7 failed`. Wave 59's T22: red log at
  efd51c18f with 6 `FAIL: WHO` lines (scratch 8943f7ff…/T22). Wave 59's T36 and T38 tables name red, green and mutant
  logs for lc1, un1, fg1 to fg5.
- **Mutants in the suites.** 19 of the cited cases have a planted mutant beside them (sr1m, en1m, ch1m, ns1m, sd1m, tm1m,
  st9-mut, RN-m.2, k5.3, t2, …). The rest assert a positive printed value, or pair an empty readback with a positive case
  on the same fixture (HF-1 with HF-0 and HF-2; s3 with s2; TH2 with TH1; k1.N.2 with k1.5 and k1.7; sh1's `kind=`
  absence with its three positive reads; o1 with its planted leftover). I found no empty readback that stands alone.

## Rows

| AC | verdict | evidence opened | what it shows | false if |
|---|---|---|---|---|
| AC-1.1 | CONFIRMED | claims-2.8.0.md:13-27; T17/spans.out | 13 claims in order, landing line first; each held or failed claim cites `ev=` spans; failed claims 1, 6 and 9 name rows; claim 3 names T23, a carry | a claim had no verdict or no span, or a failed claim named no row |
| AC-1.2 | CONFIRMED | claims-2.8.0.md:33-40 | one line for each of the 8 issues; none recurred, so no fix row is owed | an issue had no line, or a recurrence named no row |
| AC-2.1 | CONFIRMED | landing-line-2.test.sh:476 (sr1), :481 (sr1m); W:46; T38/final-ll2.log; T40/green-ll2.log | without the non-empty test, the mutant lands the row standing; the real code returns it | sr1m printed the same as sr1 |
| AC-2.2 | CONFIRMED | landing-line-2.test.sh:496 (en1) and its mutant en1m; W:46 | another suite's end line gives verdict none; the unanchored mutant differs | en1m read the run as ended and en1 still passed |
| AC-2.3 | CONFIRMED | release-approval-2.test.sh:794 (sd1), :803 (sd1m); W:65 | tick, sitrep and card each print the standing red; with the fact not emitted, the card names nothing | sd1m named the red too |
| AC-3.1 | CONFIRMED | landing-line-2.test.sh:417 (ch1), :427 (ch1m); W:46; walk-2.md steps 6-35; line/T40-landing-line-3-693bffe8ccf4.log | the candidate runs a.test.sh and c.test.sh, read from the change; the mutant that runs the launch list runs b alone; walk 2 landed five rows on their own suites after T38 | a row changed a suite and its landing did not run it |
| AC-3.2 | REFUTED | walk-2.md steps 14-16, 33; hooks/poker/plan.sh:318-329; landing-line-2.test.sh:433-448 | `poker_row_suites` gives every code row that names no suite the orchestrator's slot (:326), the dispatch wall refuses the slot, and the render refuses `Suites: none`. So such a row is never dispatched, and ns1 and ns1m test a landing no row can reach | a route existed that dispatches such a row |
| AC-4.1 | CONFIRMED | canonical-sdlc-evidence-gate-2.test.sh:618 (wn1), :629 (wn2), mutant lines beside them; W:15 | both runs name the breaking landing over the floor | a red suite was named with no landing |
| AC-4.2 | CONFIRMED | session-poker-4.test.sh:131 (tm1m), :134 (tm1); W:76 | the row lands on the fix's head, one published, no hand; the exact-head mutant leaves it pending | tm1m landed it too |
| AC-5.1 | CONFIRMED | release-approval-2.test.sh:141 (ip1); W:65 | the Tests line names the floor's head, count, landings since and the red run green since | the line printed the floor without its count |
| AC-5.2 | CONFIRMED | release-approval-2.test.sh:142 (ip2); W:65 | ✅ whole suite and no ✖️ when every floor red ran green | a ✖️ line printed |
| AC-6.1 | CONFIRMED | scale-profile.test.sh:257 (O.1), :268 (O.2b), :278 (O.4); W:73 | one page states the test; a search of the loaded pages finds that page alone; with the paragraph cut, no page states it | a second page held "bring to the person" |
| AC-6.2 | CONFIRMED | scale-profile.test.sh:270-273 (O.2c, O.2d); W:73 | the documents rule is its own bullet outside the cap bullet, "not counted against the cap" | the bullet sat under the cap bullet |
| AC-7.1 | CONFIRMED | units.test.sh:1352-1356 (OD-1, OD-1b); W:93 | at the cap, a documents-only row is born, exit 0, classed exempt, beside a counted row | it was refused or counted |
| AC-7.2 | CONFIRMED | units.test.sh:1358-1363 (OD-2, OD-2b); W:93 | one code or test file, first or last, makes it counted and refused, exit 1 | it was born exempt |
| AC-8.1 | CONFIRMED | inbox.test.sh:436 (d1), :495 (d6), :501 (d7); W:43; walk.md steps 8-11; walk-2.md steps 6, 12, 23-25 | each of the three verbs appends ev=opinion before ev=ruling; both walks saw it on every ruling | a ruling was written with no opinion before it |
| AC-8.2 | CONFIRMED | inbox.test.sh:320-328 (sh1), :356 (sh8); W:43 | the call line holds cause, belongs and text, and no kind=; --removes is refused as unknown | --removes parsed, or kind= written |
| AC-8.3 | CONFIRMED | inbox.test.sh:511 (ob1), :520 (ob2); W:43; walk-2.md steps 23-25 | an objected call exits 1; kept over it exits 0; walk 2 saw kept=over-objection with no second ask | the --kept run asked again, or nothing could be recorded |
| AC-8.4 | CONFIRMED | wave 59 opinion-exam/run-1.out, run-2.out; `git diff 3da494d4c 693bffe8c -- payload/scripts/lib/opinion.sh` | 10, 9, 10, 10 and 10, 10, 10, 10 of 10; opinion.sh has changed since only in comments; the prompt, rules and reader are byte-equal | a case fell under 9 in 10, or the prompt changed after the exam. The live model is not re-asked |
| AC-8.5 | CONFIRMED | session-poker-3.test.sh:293 (56g11c), :1074 (CA-3b), :1076 (CA-4); brief-file.test.sh:166 (RL-1b); W:75, W:14 | the record with the check unanswered, or with call r1 unanswered, is refused; with both answered it registers; the brief holds no answer= | a record registered with a call unanswered |
| AC-8.6 | CONFIRMED | scale-profile.test.sh:302-327 (Q.1, Q.4, Q.5, Q.7); W:73 | with the constant changed, the pin names both pages, the prompt reads the new words, and render --check is red | a page kept the old words and the suite passed |
| AC-8.7 | CONFIRMED | release-approval-2.test.sh:715 (CL-1), :717 (CL-2); W:65; walk-2.md step 34 | the card draws r2's answers and its fallback, and counts the calls; walk 2's card listed the kept call | the kept call was absent from the card |
| AC-9.1 | CONFIRMED | session-poker-3.test.sh:941 (WHO-7); W:75; wave 59 T22.md:22-26 | stated by orchestrator session=<id>; red before the change; mutant red | the git name was signed |
| AC-9.2 | CONFIRMED | session-poker-3.test.sh:987 (WHO-13); release-approval-2.test.sh:755 (RA-8), :758 (RA-9); W:75, W:65 | the person's acts carry their words, the orchestrator's name the session, and a raise with no words is refused | an event named the person with no said= |
| AC-10.1 | CONFIRMED | release-approval-2.test.sh:753 (RA-7), :760 (RA-10); W:65 | every reader reads 12000 approved+raise; the card lists the raise with before and after | a reader read the approved text |
| AC-10.2 | CONFIRMED | units.test.sh:810-822 (OWN-6); W:93 | log unwritable: exit 1, the refusal printed, no born event and no raise | a born event was written |
| AC-11.1 | CONFIRMED | inbox.test.sh:317 (sh12), :418 (ta2); W:43 | only the one writer hands a line to `_ruling_log`; a ruling with no belongs is refused, nothing written | a second caller wrote cause= |
| AC-12.1 | UNVERIFIABLE | card-at-280.md (1 gone, 4 remain); spec row AC-12.1, test type human; skills/canonical-sdlc/steps/5.md:19, :33, :35; `grep -n 'approve AC\|key=AC' run.log` (none) | the record is whole as text, but the row is human tier, and a human-tier row owes the person's approval naming it. Lower-tier evidence does not discharge it. None is in the log | the person's `approve AC-12.1` were in the log |
| AC-12.2 | CONFIRMED | reader.test.sh:1181 (g1), :1185 (g2); W:63 | five reaches the word target and six misses it; the record's missed is read | "five or fewer" printed no target |
| AC-12.3 | CONFIRMED | door-landing.test.sh:715 (o4), with mutant lines beside it; W:30 | one opening and one close by the landing | the ask stayed open after the landing |
| AC-12.4 | CONFIRMED | release-approval-2.test.sh:424 (st9), :429 (st9-mut); W:65 | the ledger is unchanged after a refused advance; the mutant that opens the asks is read red | st9-mut passed |
| AC-13.1 | CONFIRMED | release-approval-2.test.sh:857 (sf1) and its mutant below; W:65 | one line per defect on all three surfaces | a defect printed twice |
| AC-13.2 | CONFIRMED | session-poker-6.test.sh:1178 (rf9); W:78 | rc 0, one newest reading, no amend line | registration needed an amend |
| AC-14.1 | CONFIRMED | landing-line-1.test.sh:418 (k9); W:45; T38/final-ll1.log; T40/green-ll1.log | the born-landed finding reads fixed and leaves Known limits | the finding read deferred |
| AC-15.1 | CONFIRMED | release-approval-2.test.sh:326 (cv5); W:65 | every question is covered at a merge of plugin.json and a promoted design | a question read owed |
| AC-15.2 | CONFIRMED | session-poker-6.test.sh:269 (sev9); W:78 | to=deferred with its sentence, printed by known-limits-part | the deferral was absent |
| AC-16.1 | CONFIRMED | release-check.test.sh:136 (lc1); W:66; wave 59 T36.md:28-30 | same lines and exit under both locales; red before, and red with the export deleted | the locales differed |
| AC-16.2 | CONFIRMED | release-check.test.sh:151 (un1); W:66; wave 59 T36.md:28 | could not read r#2, rc 2; red before the change | it was reported as unstated |
| AC-16.3 | CONFIRMED | release-check.test.sh:206 (ln1); W:66 | landing-numbers agrees, judged across two trees | the entry was refused |
| AC-17.1 | CONFIRMED | release-check.test.sh:273 (fg1); W:66; wave 59 T38.md:40-42 | the omitted limit refused, rc 1; red before | such an entry passed |
| AC-17.2 | CONFIRMED | release-check.test.sh:276 (fg2); W:66 | size.ceiling's changed figure refused against --count, rc 1 | the check passed |
| AC-18.1 | CONFIRMED | reader.test.sh:866-868 (h9); W:63 | total=2 amend=2; each hand line names its change | two amends counted once |
| AC-33.1 | CONFIRMED | numbers.md:34-54 (read, 19 rows) | each SC_CEILING key has a target on both logs, sourced to M2, M3 and M6 | a key had no target |
| AC-33.2 | CONFIRMED | numbers.md:56-64, `## Estimate` | the share line with its figure and limits; an estimate drawn from counted functions | either was absent or uncounted |
| AC-33.3 | UNVERIFIABLE | run.log:71, :182, :183, :196, :199, :203; spec row AC-33.3, test type human; steps/5.md:19, :33 | the fact holds: the person's `D2: 1` and the targets approval stand before every build row's dispatch. But the row is human tier and no `approve AC-33.3` names it | the person's approval naming AC-33.3 were in the log |
| AC-34.1 | UNVERIFIABLE | numbers-at-head.md:3-60 (at e636497d3); `git diff e636497d3 693bffe8c -- payload/scripts/lib/line.sh`; T38.md:80-90; T40.md, Program starts | at e636497d3, 19 of 19 within target on both logs, the closest at 97 %. Since then, `_line_count_git` changed on every fold's path. T38 and T40 show it is off tick's path on the generated log only (the head is named by a published line, so the pass returns early); they state themselves that this does not measure the loops. Nothing was timed at the head, and my time-target run was refused | the head were timed and one command came out over its target |
| AC-34.2 | CONFIRMED | time-target.test.sh:106 (t1), :123 (t2), :130 (t3); W:91; run.log:903 (434 s, green) | the suite plants a twenty-fold tick and must see it past its bound, and plants a missing and a non-numeric target and must see the judge refuse each | t2 passed with the plant, or t3 passed a key with no target |
| AC-35.1 | CONFIRMED | run-keys.test.sh:120-134 (k1.N.1, k1.N.2, k1.4, k1.5, k1.7); W:68 | with the file present, the three hooks read the keys file and no log, and run_open starts no program; with it gone, the same extractor sees the log read, so the empty readback has power | k1.5 had read empty too |
| AC-35.2 | CONFIRMED | run-keys.test.sh:141-147 (k2.1 to k2.4); W:68 | the planted step 7 is believed before the tick and mended to 4 after it | 7 survived the tick |
| AC-35.3 | CONFIRMED | run-keys.test.sh:151-162 (k3.1 to k3.6); W:68 | deleted, or cut short, the file reads open and comes back whole | the run read closed |
| AC-35.4 | CONFIRMED | run-keys.test.sh:179-181 (k4.2, k4.3); W:68 | every listed key is read; a planted third key is named | the planted key passed |
| AC-36.1 | CONFIRMED | kept-reads.md:3-19 (at e636497d3); the line.sh diff to the head | 0 reads beside the log outside D10's four, with the planted read counted. The change since adds only `git log -g` and `rev-list` over row trees, which reads no file beside the log | a command added a read beside the log |
| AC-36.2 | CONFIRMED | my run of one-reader-check.sh over `git archive 693bffe8c` (`T19/one-reader-693bffe8c.out`), and the planted read (`T19/plant-parser-tick.out`) | parsers=0, rc 0 at the head; a `grep` of RUN_LOG planted in tick.sh gives parsers=1, rc 1 | the planted read had given 0 |
| AC-36.3 | UNVERIFIABLE | same-answers.md:1-12, :98-108 (at 399364b6f); line.sh:406-463, :471 | 11 differences listed, none unintended, at 399364b6f. After it, T38 and T40 made `line_state`'s pass publish a git landing only for a commit the row's tree made (`_line_own_in`), so the four reports can count landings differently at the head. Whether the frozen copy holds such an entry is not shown. Nothing was compared at the head, and the open split on the generated run's close is still `unverified` | the head were compared and a difference not on the list printed |
| AC-37.1 | CONFIRMED | time-target.test.sh:150-161 (o1 and its two meta checks); W:91 | only the log, keys and copy record stand in each of four homes; a planted leftover and an empty token are both seen | the reader had missed the plant |
| AC-37.2 | CONFIRMED | my one-reader run (names=0 at the head), and the planted `present_answer` (`T19/plant-name-present_answer.out`: names=1, rc 1) | no retired name at the head; a planted one is refused | the plant had given 0 |
| AC-37.3 | CONFIRMED | run-keys.test.sh:226-250 (k5.0 to k5.4); W:68 | four leftovers, two saying step 9, change no answer; a reader that opens one reads 9 (k5.3) | k5.3 had read 4 |
| AC-37.4 | CONFIRMED | my `release-check.sh --count` at 693bffe8c and 3fa77a91d (`T19/size-count.txt`) | code 2,669,305 against 2,672,088: 2,783 below at the head | the head's count were not below |
| AC-22.1 | CONFIRMED | speed.test.sh:44-49 (B-COUNT and its meta); W:86 | the planted hook ran under 3.2 once a line; both lines say /bin/bash | count and time ran under different shells |
| AC-22.2 | CONFIRMED | speed.test.sh:50-53 (B-TIME and its two metas); W:86 | a count writes its bytes file and a time writes none | the timed run wrote a count |
| AC-23.1 | CONFIRMED | slots.test.sh:883 (r-tick), :893; W:83 | one count across the wall, the turn end and the tick; an ordered writer holds no slot | the tick offered a start the wall refused |
| AC-23.2 | REFUTED | walk-2.md step 27; payload/scripts/lib/dispatch.sh:492-512; refuse.sh:252-262; tests/dispatch-preflight.prelude.sh:221-225; slots.test.sh:1102-1126 | The cause, which criteria.md left `unverified`: the rows that hold the slots are only in the writer-budget fault's detail. When a dispatch has two faults, `dispatch_refuse_findings` (:510-511) replaces the first fault's detail with the other faults' lines, so the rows are dropped. Walk 2's dispatch had two faults (the budget and the brief's slot), and its refusal named no row. RN.2 drives one fault, with the brief whole, and reads the detail under `BIONIC_WALL_VERBOSE=1`. Its fixture cannot reach the walk's case | the two-fault refusal kept the first fault's detail |
| AC-23.3 | CONFIRMED | stop-orders.test.sh:221-230; W:89 | 1 landed: the marked writer only; the MET writer is under LEFT ALONE as met, not landed | the MET writer counted landed |
| AC-24.1 | CONFIRMED | patrol-duties-gate.test.sh:405-416 (TH0 to TH2); W:53 | with two holds written, the third agent alone is named, and no awk line | an order was dropped beside two held |
| AC-25.1 | CONFIRMED | session-poker-5.test.sh:1169 (HF-0), :1180-1185 (HF-1a, HF-1); W:77; walk-2.md steps 18-19 | before the hold, the tick owes NOT-LANDED T2; held until T1, it owes nothing | the tick still owed it with the hold written |
| AC-25.2 | CONFIRMED | session-poker-5.test.sh:1189-1192 (HF-2); W:77; walk-2.md step 20 | once T1's landing is logged, NOT-LANDED T2 is owed again | it stayed quiet |
| AC-26.1 | CONFIRMED | dispatch-preflight-3.test.sh:151-160 (du1, du2, du2b); W:24 | the brief with a duration line is admitted; the one without is denied, its row never live, the line named | such a brief launched |
| AC-26.2 | CONFIRMED | watch-wake.test.sh:110-118 (W3.a, W3.b); W:96 | the first pass wakes NOTIFY w1, the second inside the gap does not | no pass named it |
| AC-27.1 | CONFIRMED | session-poker-5.test.sh:1210-1224 (CY-0 to CY-4); W:77 | sheet, card, tick and wait line each name the cycle and forecast no close | one read an empty chain |
| AC-27.2 | CONFIRMED | session-poker-5.test.sh:1226 (CY-4b), over the four outputs CY-1 to CY-4 read non-empty; W:77 | 0 "no task is open" | one printed it |
| AC-27.3 | CONFIRMED | session-poker-5.test.sh:1238-1240 (CY-5, CY-5b); W:77 | exit 64 naming both fields; the same sheet at work.left 0 is not refused | the card drew the sheet |
| AC-38.1 | CONFIRMED | slow-suite.test.sh:55 (s1); W:84; walk.md step 23; walk-2.md steps 29-32 | the row lands past the limit with no refusal for time; walk: 611 s, landed on that run | a landing was refused for time |
| AC-38.2 | CONFIRMED | slow-suite.test.sh:61 (s2), :74 (s3); W:84; walk steps 22, 24; walk-2 steps 31, 34 | tick and card name the suite and its seconds, and neither does after a run under | either printed nothing of the slow suite |
| AC-39.1 | CONFIRMED | stash-wall.test.sh:70-118 (w1a to w1ar); line/T39-stash-wall-3a664ef2fb26.log (head=3a664ef2f, PASS); `git diff --stat 3a664ef2f 693bffe8c -- payload/scripts/lib/walls.sh hooks/bash-walls.sh tests/stash-wall.test.sh tests/lib` (empty); T39 scratch red.log (56 failed before the change); walk.md steps 12-13 | every form refused at a commit whose wall and suite are the head's | a form ran |
| AC-39.2 | CONFIRMED | stash-wall.test.sh:120-158 (w2 control, w2a to w2j, w2o, w2q to w2u, w2x), w2b's recogniser trace; L39 as above; walk-2.md step 5 | commit message, grep, heredoc, log --grep, echo and reflog reads pass, beside a refused control in the same fixture | one was refused |
| AC-28.1 | CONFIRMED | session-poker-6.test.sh:1033-1036 (AN-10); W:78 | exit 1, naming "its Files cell in the plan" | the refusal offered adoption only |
| AC-28.2 | CONFIRMED | session-poker-5.test.sh:925-926 (START-4); W:77 | `start T7-r4` refused, naming `start T7 T7-r4` | it said only no such row |
| AC-28.3 | CONFIRMED | stop-orders.test.sh:856 (fn1); W:89 | reason=landed for the finished reviewer | it read abandoned |
| AC-28.4 | CONFIRMED | session-poker-6.test.sh:1219 (PU-1); W:78 | the usage names the docs root | only the refusal said so |
| AC-28.5 | CONFIRMED | plan-page.test.sh:436-437; W:59 | exit 2 at the write, naming 40 and the cap 30 | the write was taken |
| AC-28.6 | CONFIRMED | plan-page.test.sh:438; W:59 | the title is `a prints one` | the lower-case sentence was read in |
| AC-28.7 | CONFIRMED | pr-route.test.sh:556 (AN-1), :559 (AN-2), with a mutant beside them; W:61 | a word anchor reads adopted; a line of no shape is named, rc 2 | the adoption was dropped |
| AC-29.1 | CONFIRMED | execution-recorder.test.sh:448-453 (SH-1); W:32 | an existing directory under TMPDIR, no .bionic/ | the path lay under .bionic/ |
| AC-30.1 | CONFIRMED | my rerun of T17's ac301.sh, diffed with T17's output (empty) | 12 records, each count 1 or more; the four promoted copies equal | a record lacked the note, or a copy differed |
| AC-31.1 | CONFIRMED | framework.test.sh:246-250 (section 12); W:37 | made, rewound, reset forward and deleted each FAIL, named; the line's moves pass | a forward move passed |
| AC-32.1 | CONFIRMED | my `/usr/bin/grep -c` at the head (0, 1); dispatch.md unchanged since e636497d3 | no stack sentence; BACK sends the row to pending | the stack sentence remained |

verdict: REFUTED — 80 of 86 criteria confirmed at 693bffe8c; AC-3.2 and AC-23.2 refuted; AC-12.1, AC-33.3, AC-34.1 and AC-36.3 not shown at the head
auditor-wave: REFUTED — two criteria are not met at the head (AC-3.2, AC-23.2), and the log holds no waiver of either (D9, run.log:1826, rules they ship as stated limits with waivers on the card); four more are not shown at the head (AC-12.1 and AC-33.3 lack the person's approval naming them; AC-34.1 and AC-36.3 were measured before T38 and T40 changed the pass every fold runs). Coverage is whole: every requirement has a decision and a criterion.

## What would clear each non-CONFIRMED verdict

- AC-3.2, AC-23.2: the person's `waive <AC> '<their words>'`, as D9 rules. AC-23.2's cause is
  payload/scripts/lib/dispatch.sh:510-511, for whoever takes it up.
- AC-12.1, AC-33.3: the person's `approve <AC> '<their words>'`. The underlying facts are as the rows say (re-read above).
- AC-34.1: `tests/run.sh --only time-target.test.sh` at the head (the generated half), and the speed tool over the
  frozen copy at the head, in a run the door admits.
- AC-36.3: the four reports at the head over the same two logs, diffed with T15's head output, or a showing that neither
  copy holds an open entry whose commit the head holds.
