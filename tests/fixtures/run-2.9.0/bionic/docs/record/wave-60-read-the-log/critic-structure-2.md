reviewed: c8428690510319fbc576fe121a772c4e9d23cd39..399364b6f7e72503422ef50dacded553ef75f199
question: structure
result: flag
scope: piece
check: reuse FLAG T34's held-by program in hooks/poker/line.sh:326-330 makes runs from verdict lines by the same rule the state fold's `srb` uses (payload/scripts/lib/reader.sh:321-330); T31, T32, T33 and T35 reuse what exists (compared below)
check: one-site FLAG the rule that a discarded verdict replaces nothing is written a second time at payload/scripts/lib/line.sh:337 beside payload/scripts/lib/reader.sh:146; the landing record's new `gate-spans=` field is written in reader.sh and parsed in line.sh, and no test has been seen to fail when the two disagree

findings: 0

debt: duplicate run-interval hooks/poker/line.sh:329, payload/scripts/lib/reader.sh:323
debt: duplicate discard-replaces-none payload/scripts/lib/line.sh:337, payload/scripts/lib/reader.sh:146
debt: unpinned-pair gate-spans payload/scripts/lib/reader.sh:364, hooks/poker/line.sh:322
debt: one-case-abstraction kept-fold-part payload/scripts/lib/reader.sh:475, payload/scripts/lib/proof.sh:1402

# Critic, second pass: structure

No ownership table names these concepts, so I searched each new site myself, by name and by what it does, and did not
take the `reuse:` lines on trust.

## reuse

- **T34, the held-by runs (FLAG).** hooks/poker/line.sh:326-330 reads verdict lines and keeps a run when the row was made
  ready since it last landed, the verdict is not a regression, the result is one of
  `green|red|none|discarded|absent`, it names a suite, has no `reused=`, has a numeric `admitted=` and a readable `at=`,
  and gives a batch verdict to its batch's other rows. The state fold's `srb` (payload/scripts/lib/reader.sh:321-330)
  decides the same thing for the `ran` and `vr` records the parts are drawn from. The line.sh comment says so: "Each run,
  as the fold counts one". The result set now appears three times
  (`/usr/bin/grep -rn -F 'green|red|none|discarded|absent' hooks payload/scripts`: line.sh:329, reader.sh:300,
  reader.sh:323). T34's reuse line explains why the fold's records could not be reused: they clear a row's runs at its
  landing, and `reader_filter` returns those records. That is true (reader.sh `sf`, the `published` arm, clears `ran` and
  `vr`). But it explains why there is a second copy; it does not remove the copy. If the fold's rule for a run changes,
  for example to skip a probe, the parts and held-by will disagree with no test to show it.
  The design that removes it: the run rule is one awk function in the reader, which the fold's `srb` and the report's
  program both call, the way `_LINE_FIELDS_AWK` and `_TIME_ISO_AWK` are shared.
- **T31.** `audit_path` now asks `claude_home` (payload/scripts/lib/roots.sh:158) and no longer builds its own folder,
  which removes a copy. Compared against every writer and reader of the audit and answers logs
  (`/usr/bin/grep -rn -e audit_path -e answers_path hooks payload/scripts tools`): each one goes through these two
  functions. PASS for this piece.
- **T32.** The reflog arm is inside the existing `case` of `_wall_stash_run` and reads argv through
  `git_argv_expand`/`git_argv_parse`, as the stash and update-ref arms do; no second recogniser. PASS for this piece.
- **T33.** Only deletions, plus the loop in `log_copy_drop`, which reuses `log_copy_of`'s lookup by `plan=` line. The
  release check reads through the existing door, `reader_q_log --ev` (payload/scripts/lib/reader.sh:608), and
  `_LINE_FIELDS_AWK`. The test helper's 2.8.0 hash (tests/lib/seal-fixture.sh `_seal_copy`) copies 2.8.0's naming, which
  the product no longer has, so there is nothing to reuse. PASS for this piece.
- **T35.** One term added to the existing filter in `line_slow_open`. PASS for reuse; its rule is under one-site.

## one-site

- **The discard rule (FLAG).** The reader decides that "a discarded run was killed, not judged: the verdict that stood
  stays" (payload/scripts/lib/reader.sh:145-146; the header at reader.sh:6 says "a discarded verdict replaces none").
  T35's own reason is that `line_slow_open` "applies the reader's rule for the lines it reads", and it does so by writing
  the rule again (`line_kv("result") != "discarded"`, line.sh:337) over raw verdict lines from `_line_log`. The two sites
  already differ slightly: the reader keeps a discarded verdict when no verdict stood before it, while the slow line
  always skips it. For a time, the slow line's choice is the right one, and no user meets the difference today, so this
  is not FAIL. tests/slow-suite.test.sh s4 pins line.sh alone; no test makes both sites answer one log.
  The design that removes it: `line_slow_open` reads the verdicts the reader has already settled, or both call one
  named predicate.
- **`gate-spans=`, a new shared field (FLAG).** The landing list record now carries `gate-spans=<from>-<to>,…` in
  place of `held-by=`. It is written by `sland` (payload/scripts/lib/reader.sh:364) and parsed by `_lr_made`
  (hooks/poker/line.sh:322, split at :334). The tests that read it, (pg), (pgh) and (pgl) in
  tests/landing-line-1.test.sh, check held-by end to end, and they would fail if the format drifted. T34.md shows
  (pgh) and (pgl) red only against the old code, which had no such field. No arm changes one side of the format and
  watches a test go red. Under the rule, a pin nobody has watched fail does not count, so this pair has no agreement
  test.
- **T31, T32, T33.** Each decides its rule in one place: the config home in `claude_home`, the stash refusal in
  `_wall_stash_run`, and the dropping of copies in `log_copy_drop`. Compared against the searches above. PASS.

## Raised beside the checks

- `over-engineering` (debt, above): `_reader_kept_fold <part>` (payload/scripts/lib/reader.sh:475) no longer reads its
  part argument, now that there is one fold. `_reader_fold_lines` and `_proof_kept_made` still pass it through, and
  `_proof_kept` still turns `lists|both` into `state` (proof.sh:1402) so that a derive key exists for a choice nobody
  makes. The orchestrator's note 63 names the argument as debt; the line here records where it is.

Commands are named inline; all are read-only greps or `git diff` over the range, and no suite was run.
