reviewed: efd51c18..c8428690510319fbc576fe121a772c4e9d23cd39
question: structure
result: flag
scope: whole
check: reuse FLAG two pieces each built a reader of a record the kept fold already makes: roster.sh `_ruling_ones` (T8) rebuilds the `one|of=ruling|id=` record of reader.sh:374-376, and the fill (T6/T25, reader.sh:196-215) restates the answers fold's fact selection (reader.sh:367-386); compared against reader.sh `reader_kept`, `reader_filter`, `_READER_ANSWERS_AWK` and the T8/T6/T25 reuse lines
check: one-site FLAG the rules of standing are written in more than one program (reader.sh rf, the kept state fold, and raw filters through line.sh `_line_log` with their own newest-wins rules), the closed state list is written three times in keys.sh, and the slow-suite sentence twice; no copy disagrees today where a user meets it, so FLAG, not FAIL; compared against the spec's ownership table (spec:132-141) and its domain invariant (spec:60)
findings: 0

## The debt

debt: duplicate ruling-first-value payload/scripts/lib/roster.sh:701, payload/scripts/lib/reader.sh:374, payload/scripts/lib/reader.sh:201
debt: duplicate run-collapse payload/scripts/lib/reader.sh:205, payload/scripts/lib/reader.sh:381
debt: one-case-abstraction kept-answers-part payload/scripts/lib/reader.sh:299, payload/scripts/lib/reader.sh:593
debt: one-case-abstraction kept-fold-resume payload/scripts/lib/reader.sh:566, payload/scripts/lib/reader.sh:574, payload/scripts/lib/reader.sh:575, payload/scripts/lib/reader.sh:327
debt: one-case-abstraction fold-questions payload/scripts/lib/reader.sh:659
debt: duplicate keys-states payload/scripts/lib/keys.sh:28, payload/scripts/lib/keys.sh:43, payload/scripts/lib/keys.sh:63
debt: duplicate slow-suite-words hooks/poker/tick.sh:465, payload/scripts/card.sh:2292
debt: duplicate line-kind-filter payload/scripts/lib/line.sh:317, payload/scripts/lib/reader.sh:758

## What each debt line is, and how I know

1. ruling-first-value. Three programs build "one record per ruling id, each field its first non-empty value":
   the kept answers fold (reader.sh:374-376), the hold's fill (reader.sh:201-204, the `OS`/`OV` arrays) and
   T8's `_ruling_ones` (roster.sh:696-703). T8.md:146 says "none fits: no reader gave the ruling records off
   the log". That was true of a short filter: `reader_filter` takes only state, lists or both
   (reader.sh:257), and the `one|of=` records are in the answers part. The cause is that the record has no
   one home a short filter can ask. Design that removes it: one awk function for the first-value record
   in reader.sh, used by the fill and by a `reader_filter` that admits `one`, and `_ruling_ones` deleted.
   Smallest change: `_ruling_ones` asks the reader for that record instead of writing its own.
   Shown by: `sed -n 696,703p payload/scripts/lib/roster.sh; sed -n 374,376p payload/scripts/lib/reader.sh`.
   No test makes the two disagree (unpinned): `/usr/bin/grep -rn '_ruling_ones' tests` names no comparison
   with the kept fold (unverified beyond that grep).

2. run-collapse. Collapsing a `run` line into one fact per log name (the name cut from `log=`, the
   earlier cancelled) is written in the fill (reader.sh:205-206, 212) and in the answers fold
   (reader.sh:381-385). Read side by side, the two agree at this head: same name cut, same six fields in
   the same order. The answers copy is dead (debt 3), so the burn is deleting it.

3. kept-answers-part. No caller asks the kept fold's `answers` part. Tally of every literal part handed
   to `reader_kept`/`reader_kept_read`/`reader_filter` in payload, hooks and tools: state 35, both 7,
   lists 6, and `"$part"` twice. The two variable ones are reader.sh:247 (it passes its own caller's
   part on) and hooks/poker/line.sh:385, where part is `both` or `state`. Command:
   `/usr/bin/grep -rnoE 'reader_kept(_read)? "[^"]*" [a-z"$]+' payload hooks tools | awk '{print $NF}' | sort | uniq -c`.
   T10 deleted the callers (`line_answers`, `line_answers_v3`; T10.md:17) and moved the program into the
   reader anyway: `_READER_ANSWERS_AWK`, 90 lines (reader.sh:299-388), and its arm in `_reader_kept_fold`
   (reader.sh:593). It is reached only by typing `reader.sh <plan> kept answers`.

4. kept-fold-resume. The kept state fold still carries the stored summary's resume protocol:
   - the stored state and lists read back (`si`, `li`, `sls`, `sll`; reader.sh:566-574);
   - the `\035` / `\036` / `\037` sections and `kin` (reader.sh:575-577);
   - the byte position and offset (`at`, `pof`, `sof`) and the `edge` record (reader.sh:578, 581).
   Its one caller sets `M=1 at=0 pof=0 sof=0 sln=0` and never sets `si`, `li` or `kin` (reader.sh:595).
   `_reader_kept_pick` skips the `edge` line this prints (reader.sh:239).
   The answers fold has the same dead arms: `!M` at reader.sh:327-330 and `w != ""` at 383-386, never
   true under `-v M=1 -v w=` (reader.sh:593).
   Command: `/usr/bin/grep -rn -e '-v si=' -e '-v li=' -e '-v kin=' -e '-v pof=' payload hooks tools`
   finds nothing. That answers D1's "no position is kept" in behaviour, but not in code.

5. fold-questions. Thirteen questions registered in the reader are asked by no code, test, skill or
   agent source: run, rows, asked, debt, instructs, landings, settled, review-proofs, greens, standings,
   rules, sums, rounds (reader.sh:659-684). Each is a one-line alias of `reader_kept <plan> <part> <kinds>`.
   Every in-code caller goes to `reader_kept`/`reader_filter` directly. Command:
   `bash .bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T20/q.sh`. It prints the count of
   `reader.sh|reader_main … <question>` asks. Six read 0 outright. The 14 for run and the 3, 3 and 1 for
   rows, asked and sums were each read by hand and are false matches: CENSUS prose and a skill sentence.
   D3 asked for the fifteen as reader questions. Either the callers ask them by name, or they go.

6. keys-states. The closed list `open|delivered|abandoned` is written at keys.sh:28 (read), :43 (write)
   and :63 (mend), in one file. Burn: one variable beside `KEYS_LIST`.

7. slow-suite-words. The sentence is written in two places:
   `slow <suite> <n>s at its last landing: over ten minutes, split it`, at hooks/poker/tick.sh:465 and
   payload/scripts/card.sh:2292.
   It also states the limit as words ("ten minutes"), while its value is `LINE_SUITE_BAR`
   (line.sh:42-43), which `BIONIC_LINE_SUITE_BAR` can change. Under that override the words are wrong:
   tests/slow-suite.test.sh:45 pins "2s … over ten minutes" with the limit at 1 s.
   The pair is pinned: slow-suite s2 asserts both surfaces against one literal, and T4.md's red run shows
   s2 failing ("expected 'yes|yes', got '|'"). That red was by absence, not by disagreement.
   Design that removes it: `line_slow_open`, or one function beside it, prints the sentence, and both
   surfaces print what it prints.

8. line-kind-filter. Reading the log's lines of named kinds lives in two places: `_line_log`
   (line.sh:317-323, new in this range; 12 call sites, including proof.sh:1027 from T30 and
   roster.sh:701 from T8) and `reader_q_log --ev` (reader.sh:758-776).
   Since T30, `_line_log` reads the hold's copy in a held command (line.sh:320-321). `reader_q_log` reads
   `reader_lines`, the live file. Inside one command, the two can answer from different snapshots of the
   log.
   The spec says reader.sh "owns the read of the log, the standing facts and every question. Everything
   else asks the reader" (spec:91). `_line_log` is a second door, and proof.sh reaches it as a private
   function of line.sh. Design that removes it: one by-kind line door in reader.sh that is hold-aware,
   with `_line_log` its caller.

## The ownership table, read against the code

- the run's step and state: keys.sh and the reader, as the table says. Agreement test run-keys §MEND
  (k2). The key-event list is written in two places: log.sh:56 (`*"|ev=step|"*|*"|ev=abandon|"*`) and the
  reader's hot walk (reader.sh:749-751). run-keys §EVENT pins the pair: a put that is not locked leaves
  the file unmoved, and the case fails (read, not run).
- a slow suite and the ten-minute limit: one reader (`line_slow_open`) and one constant, as the table
  says. The wording is the second copy (debt 7).
- time targets and the timed commands: tests/lib/time.target and `SC_CEILING` carry the same nineteen
  keys. Agreement test time-target t3 ("a key with no target fails").
- not in the table: the rules of standing. The spec's domain model (spec:60) says every question is
  asked of standing facts, "so the rules of standing have one home". D3's correction (spec:73) moved the
  fifteen folds onto the raw lines. Note 37's short filters and T30's verdict reader then read raw lines
  with their own newest-wins rule:
  - line.sh:336-340: the newest timed verdict per suite;
  - proof.sh:997-999: the newest verdict per commit, suite, result and row;
  - roster.sh:701-702: the first value per ruling.
  Each matches the reader's rule today, for the events it reads. No cancel names a verdict, a
  publication or a ruling: the only `cancel` writer is units.sh:201, `of=dispatch`. Command:
  `/usr/bin/grep -rn ' cancel ' payload hooks | grep -v reader.sh | grep -i 'event\|append\|_put'`.
  This is the spec's own rejected alternative 3 ("each filter would carry its own copy of the rules of
  standing"), taken in part. It belongs in the table with an owner, and in ADR-116 as a stated exception.
- `tests/lib/time.target` line 2 says every target is 2.8.0 over this suite's generated run, times 1.25.
  D5 changed five of them that way. The other fourteen keep D2's approved numbers, which came from
  numbers.md, and those numbers include the frozen log. Not checked further (unverified).

## Older than the reviewed range

None of the eight debt lines is older than efd51c18:
- `_line_log` is absent at efd51c18: `git show efd51c18:payload/scripts/lib/line.sh | grep -n '^_line_log'`
  prints nothing.
- The answers and state programs were present.sh's at efd51c18. They were moved into reader.sh by T10
  (commit f6d627aa6), in the range.
