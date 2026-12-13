reviewed: 399364b6f7e72503422ef50dacded553ef75f199..0950c6e4d5623807350017b0000bb51459d5a3b4
question: structure
result: flag
scope: piece
check: reuse PASS the two new functions, `_line_own` and `_line_own_in` (line.sh:444, 456), were compared with every HEAD-reflog reader in payload/scripts, hooks and tools (`/usr/bin/grep -rn "log -g\|reflog"`). The only other one, `_line_moved` (line.sh:582), reads reflog times to see whether a checkout moved, not which commits a tree made. No helper asks whether a commit holds any commit of a set. `_line_cut_at` was deleted with its last caller. T36 and T37 add no site.
check: one-site FLAG the stash-ref spellings are written twice in one arm (walls.sh:3725 and 3727). T36 added the first copy, and finding 1 of the adversarial record has to edit both. `claude_home`'s override chain has a second copy in remove.sh:33, and the two now disagree with HOME unset: rc 127 `HOME: unbound variable` against `/.claude` rc 0 (`.bionic/tmp/scratch/8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8/T20-r3/probe-home.log`). Nobody runs remove.sh with no HOME, so this is debt, not FAIL. Within T38, "the head brought an own commit" is asked two ways, ancestry in the first loop and membership of `rev-list head ^last` in the second. I compared the two and found no case where they disagree for an open entry.

findings: 0

debt: duplicate stash-ref-spelling payload/scripts/lib/walls.sh:3725, payload/scripts/lib/walls.sh:3727
debt: duplicate claude-home payload/scripts/lib/roots.sh:159, payload/scripts/remove.sh:33
debt: one-case-abstraction line-own-in payload/scripts/lib/line.sh:456

Notes. `_line_own_in` has one caller, line.sh:415, and could be inlined there. The duplicate in remove.sh is older than the
reviewed range. T37 changed the concept it copies and left the copy as it was, as T37's plan ("nothing else is reworded")
asked. No shared-truth pair in the range has a named agreement test: the reflog subject list in `_line_own` is matched against
git's own words, which no test lists. §OWN covers the fast-forward and merge subjects, not `cherry-pick: fast-forward`.
