reviewed: 693bffe8ccf46e325f527fe9547282d1ab60ede0..37a5cc9b1e17fcafaeaedbd435d3b4ec03863c3a
question: evidence
result: flag
scope: piece
head: 37a5cc9b1e17fcafaeaedbd435d3b4ec03863c3a

# Evidence audit of wave 60, second pass: AC-34.1 and AC-36.3 (T19-r2)

Read 2026-12-12, 9:55 to 10:15 AM PST, at 37a5cc9b1 on wave/60-read-the-log, clean checkout (`git rev-parse HEAD`,
`git status --porcelain` empty). This pass judges two criteria only; the first pass, `auditor-evidence.md` at
693bffe8c, stands for the other 84. Scratch: `.bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T19-r2/`.

**Answer.** AC-34.1 is CONFIRMED at the head. AC-36.3 is UNVERIFIABLE at the head: the comparison at 693bffe8c is
sound, but the release landing changed a file one compared command prints from. At 37a5cc9b1 the close's check
should print `governed-by: installed 2.9.0` where the start prints `installed 2.8.0`, on both logs. same-answers.md
does not list that difference. I worked this out from the code and did not see it printed. Clearing it takes one row
added to same-answers.md's list, with its cause (the version bump, 9d23eb59a), or the close's check run at the head.

findings: 1
finding: 1 S3 off .bionic/docs/record/wave-60-read-the-log/same-answers.md:51 the release landing changes the version the close's check prints, and the list of differences does not hold it
unrun: 1 payload/scripts/close-out.sh <plan> check, from copies built at 37a5cc9b1, over the frozen and generated logs
unrun: - time-target.test.sh

## What landed after the measurements

`git diff --stat 693bffe8c 37a5cc9b1`: one landing (9d23eb59a, merged as 37a5cc9b1). It changes 11 files: CHANGELOG.md
(+493 lines), six docs/adrs notes, payload/.claude-plugin/plugin.json (`2.8.0` → `2.9.0`), payload/commands/help.md
and version.md (the version line), and payload/integrity/rendered.sha256 (those two files' hashes).
`git diff --stat 693bffe8c 37a5cc9b1 -- hooks payload/scripts tools tests skills agents agents-src` printed nothing,
so no code that a timed or compared command runs changed. The question that remains is which of these data files a
measured command reads:
- **plugin.json.** `co_version` (payload/scripts/close-out.sh:213-223) reads `$(plugin_root)/.claude-plugin/plugin.json`.
  `plugin_root` (payload/scripts/lib/roots.sh:169-173) is the running copy's own payload unless `BIONIC_PLUGIN_ROOT`
  or `CLAUDE_PLUGIN_ROOT` is set. speed-over-log.sh's `sp_env` (:55) unsets `CLAUDE_PLUGIN_ROOT`, and neither is set in
  an agent's shell here (`env | grep`). With no loaded-state record in the copy, `co_governed` (close-out.sh:712-716)
  prints `governed-by: installed $VERSION`. T15's outputs show that line taken at both commits:
  `T15/out/{f,g}-close-{s1,h1}.out:12` read `governed-by: installed 2.8.0`. The start's plugin.json says 2.8.0
  (`git show 3fa77a91d:…`), and so does 693bffe8c's. 37a5cc9b1's says 2.9.0, by the same sed `co_plugin_version` runs.
  `detect.sh:54` and `deps.sh:553` read the same file. No other compared output prints a version:
  `grep -c 'installed 2\.8\.0\|bionic 2\.8\.0\|version[ :=]*2\.8\.0'` over every `T15/out/*-h1.{out,err}` finds it in
  f-close and g-close only.
- **CHANGELOG.md** (991,818 B → 1,036,659 B). The readers are `release_deferrals` (hooks/poker/proof.sh:132, called from
  `release-check` at :1571, which is not one of the 19 keys or the six commands), `_line_numbers` and
  `line_reviews_state` (payload/scripts/lib/line.sh:682, :781, on the render and landing paths), and
  `proof_part_base` (payload/scripts/lib/proof.sh:2884, only for a commit whose diff is CHANGELOG.md alone). The
  copies hold the side's tree as one commit, so that last case does not arise for the head's CHANGELOG. Whether a
  timed key reaches `_line_numbers` was read from the code and not traced: `unverified`. Each of these reads is one
  `git show` or `cat`, with no new program per line.
- **rendered.sha256.** Read by `detect.sh:129`, the integrity check. It has the same number of entries.

## AC-34.1, re-derived from the raw timings

`bash T19-r2/check-times.sh`, log `T19-r2/check-times.log`. It reads every `label=` line in T14's
`logs-693bffe8ccf46e325f527fe9547282d1ab60ede0/time-?-h-*.log`:
- **The runs.** 350 runs in all. All read `head=693bffe8c dirty=0`. None is `void=yes`. None started at a one-minute
  load of 4 or more (`load-before=[…]`, first value). The only runs with a non-zero exit are wall and watch-cold on the
  generated log (rc=2, 10 runs). numbers-at-head.md:157 records the same, and so did the earlier passes.
- **The targets.** The generated log's targets are tests/lib/time.target. The frozen log's are numbers.md's
  "target frozen s by 2.8.0" column (numbers.md:34-54), the column T14.md:233 names. Each figure in
  numbers-at-head.md:36-80 matches.
- **Least of five.** The least of the five runs in each `time-a` file equals the record's "head s" column for all 38
  key-and-log pairs, and each is at or under its target. The closest are watch-kept on the generated log (0.66 of 0.7,
  94 %), tick on the frozen log (4.80 of 5.4) and card on the frozen log (3.98 of 4.5). That matches
  numbers-at-head.md:19-22. In the re-takes b to e, no file's least is over its target.
- **Program starts.** All 19 keys are within their ceilings, with counts equal to e636497d3's (numbers-at-head.md:84-90).
  I did not recount them.
- **Power.** The fails-when ("one command over its target on either log") could have fired: the measurement ran at
  the commit it names, on copies whose tree is that commit's (`T14/build-head.log`), after the two changes the first
  pass found unmeasured. At e636497d3, watch-kept had 3 % room. Here it has 6 %.
- **At 37a5cc9b1.** The landing changes no code. On the timed path it changes one version string of the same length
  and files read once each. I judge the 693bffe8c figures to stand for the head. That judgment comes from reading the
  code. My time-target run is on an `unrun:` line, since the runner refuses a run at this head ("a run nothing owes").

## AC-36.3, the comparison at 693bffe8c and what the head adds

The section headed 693bffe8c (same-answers.md:23-88) holds up against T15's own files:
- **The trees.** `T15/logs/build-heads.log`: the latest gh and fh copies are trees `a590ed0bb…`, which is
  `git rev-parse 693bffe8c^{tree}`, dirty 0. Their HEADs, d076e0fcb and 1328055360, are the heads in every
  `out/*-h1.meta`. The start's copies are tree 3fc60631c, parent 3fa77a91d.
- **The runs.** 48 runs, all `rc=0` (`cut -d' ' -f1 out/*-[sh][12].meta | sort | uniq -c`).
- **The count of differences.** `T15/logs/compare.log` marks start-vs-head DIFF only on outputs:
  - g-sitrep 2 lines and f-sitrep 2 lines: #1 and #2;
  - g-tick 4 lines: #3 and #8;
  - f-tick 7 lines: #4, the three lines of #5, and #9;
  - f-card 5 lines: the three lines of #6, and #11;
  - f-note 52 lines: #7's 26 held-by lines.

  That makes 10 differences, as the record says, and each line is accounted for by a cause. Stderr, exit codes and
  appended lines are the same on both sides. The causes I checked in the first pass still hold.
- **At 37a5cc9b1.** The close's check prints the copy's own plugin.json version (above). At the head it would print
  `governed-by: installed 2.9.0` against the start's `installed 2.8.0`, on both logs. That is a meant difference of
  the release, of the same kind as #11 (it comes from the tree), but the record does not list it. The criterion fails
  when "a difference the record does not list is printed". The comparison was not run at the head, so I did not see
  it printed, and the verdict is UNVERIFIABLE rather than REFUTED. The rating is S3 rather than S4 because I could not
  run it. The defect is in the record, not in the code.

| AC | verdict | evidence | observed | would have shown, had the change been absent |
|---|---|---|---|---|
| AC-34.1 | CONFIRMED | numbers-at-head.md:10-90 (at 693bffe8c); T19-r2/check-times.log; `git diff --stat 693bffe8c 37a5cc9b1 -- hooks payload/scripts tools tests skills agents agents-src` (empty) | 350 runs at 693bffe8c, dirty 0, load under 4, none void; 38 of 38 least-of-five figures within target, the closest 94 %; no code changed after the measurement | a key over its target on either log |
| AC-36.3 | UNVERIFIABLE | same-answers.md:23-88 (at 693bffe8c); T15/logs/compare.log, build-heads.log, out/*-h1.meta; close-out.sh:213-223, :712-716; roots.sh:169-173; `git show 37a5cc9b1:payload/.claude-plugin/plugin.json` | at 693bffe8c, 10 differences, each listed with a cause. At 37a5cc9b1 the close's check should differ in a `governed-by:` version line that the list does not hold (derived from the code, not printed) | a difference not on the list, printed |

verdict: UNVERIFIABLE — AC-34.1 confirmed at 37a5cc9b1; AC-36.3 was shown at 693bffe8c, but at the head the close's check prints the new version, and the list does not hold that difference
auditor-wave: UNVERIFIABLE — of 86 criteria, 81 are confirmed by audit (80 in the first pass, and AC-34.1 here). AC-12.1 and AC-33.3 are approved by the person (run.log:2127, :2128). AC-3.2 and AC-23.2 are waived by the person (run.log:2137, :2126). AC-36.3 is not shown at 37a5cc9b1: one meant difference, the close's `governed-by: installed 2.9.0`, is missing from same-answers.md's list. Coverage is whole, as in the first pass.

## What would clear AC-36.3

Either of these:
- add the close's `governed-by:` version line, on both logs, to same-answers.md's list, with its cause (9d23eb59a sets
  plugin.json to 2.9.0, and `co_version` reads the running copy's manifest);
- run the close's check from copies built at 37a5cc9b1 and diff it with T15's start output.
