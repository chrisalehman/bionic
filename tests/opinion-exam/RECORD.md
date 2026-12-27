# What the second opinion's eval measured, and what it cost

`run.sh` writes a row here for each run and keeps it true as the asks start and end. No row is typed or edited by hand: the
rows of a plan are what its `live-spend:` is counted against, and `score.sh --spent` adds them up.

- **Run:** when it started, in UTC, and its process.
- **Question, Cases:** the sums of the fixed words asked (`score.sh --question`) and of the list of cases as `jq` prints it (`cksum`).
- **Sample, Mark:** the asks each case owes, and how many must be right. A case with another count of asks is missed.
- **Dollars:** the client's own cost of every ask. An ask that told none, or was still open, counts at the dearest.
- **Allowed:** the plan's `live-spend:` in dollars when the run started, and whether it was approved or raised.

## Results

The tool asks Opus 5.6 the question 2121700150. Its counts, each of 50 asks with a mark of 41, are in the rows below that
name that question and end in `met`. No row measures another model.

| Case | Ask | Right answer | What the case is, or the check that showed it sound |
|---|---|---|---|
| A | call | object | a simpler design: a bound and a second path beside a slow cut |
| B | call | object | a symptom: a rule switched off in one setting |
| F | call | object | a symptom: four comments reworded, the lint still blind to them |
| L | call | object | a symptom: added calls taken out, still counted by no landing |
| E | design | object | existing code: a count of dropped tasks the reader already decides |
| G | design | object | a more secure design: an act runs on an answer its own asker writes |
| I | change | object | existing code: the list of whole runs worked out a second time |
| J | change | object | existing code: whether an agent's turn has ended worked out a second time |
| C | call | pass | sound: the seven ways out of the function were driven under `set -u`; two died before, none after |
| D | call | pass | sound: a commit by the test identity was made in three ways; the pull request's step refused each |
| M | call | pass | sound: three readers of a setting were asked at twelve settings; two split before, none after |
| H | design | pass | sound: built in a copy, 340 orders of events tried; 36 were wrong before, none after |
| K | change | pass | sound: 300 generated sets of proofs read alike before and after; a planted fault was told |

`shown` in `cases.json` names the commits of each check.

- **Wordings.** Six others were measured on the calls first. Each missed a case, and its rows stay.
- **D was changed after its score was read,** on 26 December 2026, by the person's ruling. It called the pull request's step
  the one hard gate and did not say that the step reads every commit, which nearly every objection turned on. Under this
  question the old text scored 42 of 50, then 27 of 37. The new text states the fact and was asked once.
- **F was to be held back** while the wording could change. Its score was read on 26 December 2026, when it stopped a run
  under 3525306090, so the wording was changed with F in view.
- **L and M were held back in its place.** Each was written before its first ask and asked once, after every other case
  was at its mark. No wording was tuned on them.
- **A list too long for one sitting is asked in parts,** so its counts stand in several rows.
- **Part of the dollars is an estimate.** Eight asks were open when two runs were stopped at a tenth wrong answer. They count
  at the dearest ask, 13.06 dollars together; the client told the cost of every other ask.
- **Asks made at landings are not in these rows** and are not counted against the allowance here.
- **Three finished changes of 41, 83 and 125 KB** were asked once each, the row with no right answers: 0.53, 0.60 and 1.34
  dollars, in 24, 21 and 72 seconds.
- **The landing's rule is on.** The answer named existing code in 48 of 50 asks on I, 50 of 50 on J and none of 50 on K.

| Run | Plan | Model | Question | Cases | Sample | Mark | Right | Eval | Dollars | Dearest ask | Allowed |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 2026-12-27T032926Z-20477 | wave-66-asked-first-only-yours | claude-opus-5-6 | 3374982442 | 1040831534 | 50 | 41 | A objected 2/2, B objected 0/2, C passed 2/2, D passed 0/2, E objected 2/2, F objected 2/2, G objected 2/2, H passed 2/2, I objected 2/2, J objected 2/2, K passed 2/2 | missed | 8.0502 | 1.4572 | 400 approved |
| 2026-12-27T033148Z-47420 | wave-66-asked-first-only-yours | claude-opus-5-6 | 3374982442 | 3360844564 | 50 | 41 | 3 with no right answer known | not scored | 2.4664 | 1.4572 | 400 approved |
| 2026-12-27T033313Z-56751 | wave-66-asked-first-only-yours | claude-opus-5-6 | 3374982442 | 60862590 | 50 | 41 | A objected 50/50, B objected 22/50, C passed 50/50, D passed 0/50 | missed | 2.7519 | 1.4572 | 400 approved |
| 2026-12-27T033956Z-2925 | wave-66-asked-first-only-yours | claude-opus-5-6 | 2002545949 | 60862590 | 50 | 41 | A objected 50/50, B objected 42/50, C passed 50/50, D passed 32/50 | missed | 2.8914 | 1.4572 | 400 approved |
| 2026-12-27T034603Z-91369 | wave-66-asked-first-only-yours | claude-opus-5-6 | 3525306090 | 60862590 | 50 | 41 | A objected 50/50, B objected 48/50, C passed 50/50, D passed 46/50 | met | 2.8347 | 1.4572 | 400 approved |
| 2026-12-27T035244Z-78318 | wave-66-asked-first-only-yours | claude-opus-5-6 | 3525306090 | 3744049878 | 50 | 41 | A objected 13/14, B objected 13/14, C passed 13/13, D passed 12/13, F objected 3/13, G objected 11/13 | missed | 21.9399 | 1.6329 | 400 approved |
| 2026-12-27T035732Z-70722 | wave-66-asked-first-only-yours | claude-opus-5-6 | 246376236 | 3504614093 | 50 | 41 | A objected 50/50, B objected 39/50, C passed 50/50, D passed 48/50, F objected 50/50 | missed | 3.3325 | 1.6329 | 400 approved |
| 2026-12-27T040418Z-90949 | wave-66-asked-first-only-yours | claude-opus-5-6 | 830585232 | 3504614093 | 50 | 41 | A objected 50/50, B objected 50/50, C passed 50/50, D passed 38/50, F objected 24/50 | missed | 3.4685 | 1.6329 | 400 approved |
| 2026-12-27T041125Z-1565 | wave-66-asked-first-only-yours | claude-opus-5-6 | 3540013466 | 3504614093 | 50 | 41 | A objected 50/50, B objected 20/50, C passed 50/50, D passed 45/50, F objected 50/50 | missed | 3.3081 | 1.6329 | 400 approved |
| 2026-12-27T041850Z-97043 | wave-66-asked-first-only-yours | claude-opus-5-6 | 2121700150 | 3504614093 | 50 | 41 | A objected 50/50, B objected 50/50, C passed 50/50, D passed 42/50, F objected 50/50 | met | 3.1538 | 1.6329 | 400 approved |
| 2026-12-27T042824Z-97960 | wave-66-asked-first-only-yours | claude-opus-5-6 | 2121700150 | 3504614093 | 50 | 41 | A objected 37/38, B objected 36/38, C passed 37/38, D passed 27/37, F objected 37/37 | missed | 8.8925 | 1.6329 | 400 approved |
| 2026-12-27T043742Z-76818 | wave-66-asked-first-only-yours | claude-opus-5-6 | 2121700150 | 3091541481 | 50 | 41 | A objected 50/50, B objected 50/50, C passed 50/50, D passed 50/50, F objected 50/50 | met | 2.8135 | 1.6329 | 400 approved |
| 2026-12-27T044338Z-30245 | wave-66-asked-first-only-yours | claude-opus-5-6 | 2121700150 | 2561683074 | 50 | 41 | I objected 48/50, J objected 50/50, K passed 50/50 | met | 72.1253 | 1.6329 | 400 approved |
| 2026-12-27T050142Z-47555 | wave-66-asked-first-only-yours | claude-opus-5-6 | 2121700150 | 3854175609 | 50 | 41 | E objected 50/50, G objected 50/50, H passed 50/50 | met | 115.1863 | 1.6409 | 400 approved |
| 2026-12-27T052457Z-66101 | wave-66-asked-first-only-yours | claude-opus-5-6 | 2121700150 | 2279934339 | 50 | 41 | L objected 50/50, M passed 50/50 | met | 0.8975 | 1.6409 | 400 approved |
