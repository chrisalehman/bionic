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
