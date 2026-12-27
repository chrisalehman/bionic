# What the second opinion's eval measured, and what it cost

`run.sh` writes a row here for each run and keeps it true as the asks start and end. No row is typed or edited by hand: the
rows of a plan are what its `live-spend:` is counted against, and `score.sh --spent` adds them up.

- **Run:** when it started, in UTC, and its process.
- **Question, Cases:** the sums of the fixed words asked (`score.sh --question`) and of the list of cases (`cksum`).
- **Sample, Mark:** the asks each case owes, and how many must be right. A case with another count of asks is missed.
- **Dollars:** the client's own cost of every ask. An ask that told none, or was still open, counts at the dearest.
- **Allowed:** the plan's `live-spend:` in dollars when the run started, and whether it was approved or raised.

## Results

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
