reviewed: 399364b6f7e72503422ef50dacded553ef75f199..0950c6e4d5623807350017b0000bb51459d5a3b4
question: adversarial
result: fail
scope: piece

findings: 2
finding: 1 S1 on payload/scripts/lib/walls.sh:3727 an abbreviated --all (--a, --al) passes the stash wall on a writing reflog subcommand
shown: 1 bash .bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T20-r3/probe-abbr.sh .bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T20-r3/abbr.txt
sentence: 1 A worker can still empty the shared stash list with git reflog drop --al or git reflog expire --expire=now --al, because the wall only knows the full spelling --all.
finding: 2 S2 on payload/scripts/lib/line.sh:449 a row tree's cherry-pick --ff of a working-branch commit is read as the row's own commit, so the row is published landed by git with none of its work
shown: 2 bash .bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T20-r3/probe-own.sh
sentence: 2 A row whose tree picked up a commit from the working branch with cherry-pick --ff is recorded as landed although none of its work is in, and its own later work can then never land, the same stranding the walk found.

## Finding 1 — an abbreviated `--all` passes the stash wall

What is wrong. `_wall_stash_run`'s reflog arm (payload/scripts/lib/walls.sh:3725-3728) refuses a non-reading subcommand only
when a later argument is one of the literal tokens `--all|stash|refs/stash|stash@{*}|refs/stash@{*}` (line 3727). Git's
parse-options accepts any unique prefix of a long option, so `--a` and `--al` are `--all` for `git reflog drop` and
`git reflog expire`. `git reflog drop --al` drops the reflog of every ref, refs/stash included, which is the stash list;
`git reflog expire --expire=now --al` empties it the same way. Both pass the wall.

How I know.
- The recogniser, called as a function (`bash …/T20-r3/probe-abbr.sh …/T20-r3/abbr.txt`, log
  `.bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T20-r3/probe-abbr.log`):
  `rc=1 git reflog expire --expire=now --al`, `rc=1 git reflog drop --al`, `rc=1 git reflog expire --expire=now --a`
  (rc 1 is "none found", the call is allowed). The full spelling is refused in the same probe family
  (`probe-stash.log`: `rc=0 git reflog drop --all`, `rc=0 git reflog expire --all`).
- That reflog's subcommands parse with parse-options: `git -C <empty scratch repo> reflog expire --xyz` prints
  parse-options' `error: unknown option 'xyz'` and its usage (`probe-abbr.log`); `git reflog drop -h` lists
  `--[no-]all` and `--[no-]single-worktree`, so `--a`/`--al` are unique (`probe-drop-usage.log`).
- That parse-options takes a unique prefix: `git -C <empty scratch repo> branch --lis` exits 0 (`probe-abbr.log`).
- `unverified`: I did not run `git reflog drop --al` or `expire --al` itself, in any repository. The standing rules forbid a
  command that writes a stash reflog, so git's acceptance of the prefix on these two subcommands is inferred from the shared
  parse-options rule shown above, not observed.

Age. The argument list on line 3727 is older than the reviewed range (T32). T36 rewrote the case around it, states the rule
as "names the stash or every ref", and its record's Limits (`T36.md`, "Limits") list a command substitution, an alias and
`git gc`, not an abbreviated option. A limit the change meets without saying so.

What would make it harmless. Only if no worker ever types a shortened long option. Nothing enforces that.

The design that removes the cause. T36 applied "list what is safe, refuse the rest" to the subcommand. Apply it to the
arguments too: for a non-reading subcommand, refuse when any argument starting with `--` is a prefix of `--all` of length
three or more (`--a`, `--al`, `--all`; `--no-all` is harmless), or, stricter and simpler, refuse a non-reading reflog
subcommand unless every non-option argument names a ref other than the stash and no option is a prefix of `--all`. Write the
stash-ref spellings once (see the structure record's debt line) so the two case lists cannot drift. Smallest change:
`--a|--al|--all` in both case lists on lines 3725 and 3727, with a w1 case for each.

## Finding 2 — `cherry-pick: fast-forward` is read as a commit the tree made

What is wrong. `_line_own` (payload/scripts/lib/line.sh:444-455) takes every HEAD-reflog entry whose subject starts
`cherry-pick:` as a commit the row's tree made (line 449). `git cherry-pick --ff <c>` run where HEAD is `<c>`'s parent makes
no commit. It moves HEAD to `<c>` and writes the subject `cherry-pick: fast-forward`. If `<c>` is a commit made on the working
branch, `_line_count_git`'s second loop finds it in `rev-list <head> ^<last>` (line 432) and logs
`published row=<row> kind=git`. This is the walk's stranding in another spelling. It is the one shape the T38 rule
("a tree that only moved up to the working head is not counted") was written to stop.

How I know. `bash .bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T20-r3/probe-own.sh` (a throwaway repository under my
scratch folder; it evals `_line_own` from line.sh at the reviewed head), log `…/T20-r3/probe-own.log`:
```
D=bb24a3c85fe619461b1f46f6d9374294ea6becfd
--- case 1: cherry-pick --ff of the working branch's direct commit
bb24a3c85fe619461b1f46f6d9374294ea6becfd cherry-pick: fast-forward
own:
bb24a3c85fe619461b1f46f6d9374294ea6becfd
```
and `…/T20-r3/probe-brought.log` shows the head brought it: `rev-list wave ^wave^1` = `bb24a3c8…`, with T1's HEAD at the same
commit. The step from there to the `published` line is by reading lines 425-438 (`unverified` end to end: I did not drive
`line_state` over this world). Cases 2 and 3 of the same probe show that a fast-forwarding `rebase -i` and `pull --rebase`
write no subject `_line_own` counts, so the gap is cherry-pick's alone among the moves I tried. T38's record measured
subjects for a conflicted cherry-pick and a resolved rebase, not for `--ff`.

What would make it harmless. Only if no worker ever runs `git cherry-pick --ff` in its tree. Bionic itself never does
(`/usr/bin/grep -rn cherry-pick payload/scripts hooks skills agents-src` finds only the subject list and a verb list in
walls.sh). Workers are not stopped from doing it.

Rating. If it happens, the consequence is the one the plan calls the worst thing the line can say: a row recorded as landed
with none of its work. The walk (`walk.md`, "Two rows that could never land") showed that its `ready` then starts no check and
`land --by-hand` refuses it. T38's record says a false line already in the log is not repaired. The trigger is rare, but the
table rates by consequence, so this is S2.

The design that removes the cause. An entry is the tree's own only when it made a commit. Git writes `fast-forward`
(`cherry-pick: fast-forward`, `merge …: Fast-forward`, `pull …: Fast-forward`) exactly when it made none. Exclude any subject
whose text after the action is `fast-forward` or `Fast-forward`, before the allowlist matches. A commit literally titled
"fast-forward" then goes uncounted, which is the brief's safe direction. Smallest change: put `'cherry-pick: fast-forward'*)`
beside `'commit (merge):'*)` on line 448, with an `(own-cp)` case in §OWN.

## The design calls, answered by name

- T36, "the stash wall lists the reflog subcommands that write … so a writing subcommand it does not list passes". It holds
  for subcommands. Readers are listed, and an unknown subcommand is refused, which fails closed. Leading options correctly
  read as `show`: `git reflog --date=iso exists HEAD` exits 128, `ambiguous argument 'exists'`, so git treated it as show
  (`probe-reflog-parse.log`). The same listing reasoning was not carried to the arguments. Finding 1 is that half.
- T37, "four texts kept describing what this release changed … `claude_home` … reads the home folder unguarded". It holds.
  Each text now says what the code does: `_PROOF_FRESH` is read only as a fill guard (proof.sh:1267, 1362), and the two new
  comments use walls.sh:1160's words. `claude_home` with no HOME prints `/.claude` with rc 0 (`probe-home.log`), and
  `audit_path` refuses that path at root.sh:297. The copy in remove.sh:33 was left unguarded (the structure record's debt line).
- T38, "what it counts is the working branch taking the row's commits, never the row's tree taking the working branch's". The
  principle is right. The rule chosen, the tree's HEAD reflog, is the only place git records which checkout made a commit.
  The rejected alternative fails where the record says: a fast-forward landing and the walk's shape leave the same graph.
  Rejecting the branch reflog is also right: a rebase writes only `rebase (finish)` there. The fault is in the subject list,
  which classifies by verb instead of by "made a commit" (finding 2).
- D8, the person's ruling to mend this in the release and walk again. It holds. The defect strands work, and only a walk shows
  `_line_own` reached through a live session. No walk record in this range has run T38's code: `walk.md` is the walk that found
  the defect, and the second walk (T16, `walk-2.md`) is not in the range. Whether the code is reached in a real session is
  therefore unshown here. The suites reach it through `line_state` (landing-line-3 §OWN).

## Falsification attempts that failed

- T38's first loop: an open entry readied at another row's commit, then that row merged (`(own-entry)`), and an entry readied
  at a merge holding its own commit plus another row's. By reading lines 413-419 and 456-462, each is counted only for the
  row whose own commit the head holds.
- T37's `claude_home` change reaching other callers (alive.sh, deps.sh, env.sh, session-start.sh) with HOME unset. They now
  get `/.claude` instead of an unbound-variable abort. That is the value the same code gave without `set -u`. Writing there
  fails for a non-root user, and HOME unset is not a shape the CLI runs in. Not raised.

No suite was run. This row's Suites are none.
