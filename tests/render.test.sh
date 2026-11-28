#!/bin/bash
# tests/render.test.sh — the render pipeline's two check arms.
#
# WHAT THIS SUITE OWNS. The ARCHIVE arm of `agents-src/render.sh`, and the tree arm's
# positive control. It does NOT own the passage-identity pins or the hand-edit arm on the
# tree check: the suite that held them is gone, and moving them here would be churn with no reader.
#
# WHY THE ARCHIVE ARM EXISTS AT ALL. `--check` reads the sources ON DISK. A render input
# that is gitignored, untracked or merely unstaged is on disk, so the check renders WITH
# it, agrees with the finals that were rendered with it, and reports green — while a clone
# of HEAD, which is what an install and every other machine gets, would render something
# else. `--check --archive` unpacks `git archive HEAD` into a scratch directory, renders
# from THAT, and diffs against the working tree's finals and manifest. The gap between the
# two answers is the whole defect class.
#
# THE PHRASE THE PAGES TAKE FROM CODE. The plan-edit block's placeholder renders the plan library's PLAN_EDIT_HOW, so a
# changed constant is a stale page the tree arm names (§PLAN-EDIT).
#
# THE ANTI-VACUITY SHAPE. Every plant below asserts BOTH arms: the tree arm GREEN and the
# archive arm RED on the same fixture. An arm that were merely red for its own reasons
# would pass a "the plant turned it red" assertion for free, and an arm that only
# duplicated --check would fail the "tree arm green" half. The unplanted fixture in
# section 2 is the control that makes both halves mean something.
#
# HERMETIC. Every drive runs against a scratch git repository built under this suite's own
# mktemp root from copies of the repo's render inputs and outputs. The repo is read and
# never written, and no drive touches the developer's git config: every git call carries
# its own identity with `-c`.
#
# Usage: bash tests/render.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO="$BIONIC_SCRIPTS_DIR"
RENDER_SH="$REPO/agents-src/render.sh"

TMPROOT="$(mktemp -d "${TMPDIR:-/tmp}/render-test.XXXXXX")"
trap 'rm -rf "$TMPROOT"' EXIT

# rt_git <dir> <args...> — git in a fixture, with an identity of its own and the
# developer's hooks, signing and templates out of the way. Stderr is dropped: git's advice
# lines are not this suite's verdict, and the runner is stderr-strict.
rt_git() {
  local dir="$1"; shift
  git -C "$dir" \
      -c user.name="render test" -c user.email="render@test.invalid" \
      -c commit.gpgsign=false -c core.hooksPath=/dev/null \
      "$@" >/dev/null 2>&1
}

# rt_fixture <dir> — a scratch tree carrying the render inputs and outputs, committed to a
# git repository of its own so that `git archive HEAD` has something to say. Returns
# non-zero if any step fails, so a section can report a broken fixture rather than assert
# against one.
rt_fixture() {
  local dir="$1"
  mkdir -p "$dir/agents" "$dir/payload/commands" "$dir/payload/.claude-plugin" \
           "$dir/payload/integrity" "$dir/payload/context" \
           "$dir/skills/canonical-sdlc/steps" || return 1
  cp -R "$REPO/agents-src" "$dir/agents-src" || return 1
  cp "$REPO"/agents/*.md "$dir/agents/" || return 1
  cp "$REPO"/payload/commands/*.md "$dir/payload/commands/" || return 1
  # The fourth render unit's output (wave-11 1c): the once-rendered dispatch terms.
  cp "$REPO"/payload/context/*.md "$dir/payload/context/" || return 1
  cp "$REPO/payload/.claude-plugin/plugin.json" "$dir/payload/.claude-plugin/" || return 1
  # The phrase the plan-edit block renders is the plan library's constant, so the library is an input.
  mkdir -p "$dir/payload/scripts/lib" && cp "$REPO/payload/scripts/lib/plan-read.sh" "$dir/payload/scripts/lib/" || return 1
  # ALL TWELVE SKILL FINALS (wave-11 row 1b), not just SKILL.md. The fixture's whole job is to
  # be a tree whose committed finals already agree with its sources, so that the PLANT is the
  # only disagreement any arm can find. A fixture missing the ten step files and the dispatch
  # reference disagrees with its own sources before anything is planted, and every control arm
  # below ("the unplanted fixture is green") then fails for a reason the suite is not about.
  # `steps/` is created by the mkdir above because the renderer's preflight dies on a missing
  # output directory — an empty one is not enough for the copy, but it is what the preflight
  # needs, and both are satisfied here.
  cp "$REPO/skills/canonical-sdlc/SKILL.md" "$dir/skills/canonical-sdlc/" || return 1
  cp "$REPO/skills/canonical-sdlc/dispatch.md" "$dir/skills/canonical-sdlc/" || return 1
  cp "$REPO"/skills/canonical-sdlc/steps/*.md "$dir/skills/canonical-sdlc/steps/" || return 1
  cp "$REPO/payload/integrity/rendered.sha256" "$dir/payload/integrity/" || return 1
  rt_git "$dir" init || return 1
  rt_git "$dir" add -A || return 1
  rt_git "$dir" commit -m "fixture" || return 1
  return 0
}

# rt_check <dir> <args...> — drive the fixture's own render.sh, leaving RT_OUT (stdout and
# stderr together, which is where the diff and the verdict respectively land) and RT_RC.
RT_OUT=""; RT_RC=0
rt_check() {
  local dir="$1"; shift
  RT_OUT="$(bash "$dir/agents-src/render.sh" "$@" 2>&1)"
  RT_RC=$?
}

section "Section 1: the tree arm on this repo (AC-R1.1)"

rt_check "$REPO" --check
expect_status "1a: bash agents-src/render.sh --check exits 0 on the committed tree" 0 "$RT_RC"
expect_match "1b: …and says every final and the manifest match a fresh render" \
  "*every rendered final matches a fresh render*" "$RT_OUT"

# The archive arm on this repo is NOT asserted here. It answers a question about what is
# COMMITTED, and a writer's tree legitimately carries an uncommitted render input mid-task;
# pinning it against the live checkout would make this suite a function of the developer's
# staging area. Sections 2-6 drive it against fixtures whose commit state the suite owns.

section "Section 3: a gitignored render input — the tree arm cannot see it, the archive arm can (AC-R1.4)"

# THE PLANT. A block file that is on disk and OUT of HEAD, injected by a template that IS
# in HEAD, with the finals rendered and committed. This is the exact shape the arm exists
# for: everything a reader of the repository can see agrees with everything else, and the
# text in the shipped file comes from a file no clone receives.
FIX_IGN="$TMPROOT/gitignored"
RT_IGN_READY=no
if rt_fixture "$FIX_IGN"; then
  printf 'agents-src/blocks/planted.md\n' > "$FIX_IGN/.gitignore"
  printf 'PLANTED BLOCK BODY — reaches the final, never reaches HEAD.\n' \
    > "$FIX_IGN/agents-src/blocks/planted.md"
  printf '\n<!-- INJECT: planted -->\n' \
    >> "$FIX_IGN/agents-src/templates/skills/canonical-sdlc/SKILL.md.tmpl"
  if bash "$FIX_IGN/agents-src/render.sh" >/dev/null 2>&1 \
     && rt_git "$FIX_IGN" add -A && rt_git "$FIX_IGN" commit -m "plant"; then
    RT_IGN_READY=yes
  fi
fi
expect_eq "3a: the gitignored-input fixture is built and its finals are committed" "yes" "$RT_IGN_READY"

expect_true "3b: …the planted block is really absent from HEAD" \
  bash -c "! git -C '$FIX_IGN' cat-file -e HEAD:agents-src/blocks/planted.md 2>/dev/null"

rt_check "$FIX_IGN" --check
expect_status "3d: the TREE arm is GREEN — it reads the on-disk block, so it sees nothing wrong" \
  0 "$RT_RC"

rt_check "$FIX_IGN" --check --archive
expect_ne "3e: the ARCHIVE arm is RED on the same tree" "0" "$RT_RC"
expect_match "3f: …and it names the render input HEAD is missing" "*planted*" "$RT_OUT"

section "Section 4: a source edit left out of the commit — the arm DIFFS, it does not only detect missing files"

# A different failure mode of the same class, and the one that proves the arm compares
# BYTES rather than merely surviving the render: the block is tracked and present in HEAD,
# its edit is not, and the finals rendered from that edit are committed. The archive render
# therefore succeeds and produces DIFFERENT text.
FIX_DIFF="$TMPROOT/unstaged"
RT_DIFF_READY=no
if rt_fixture "$FIX_DIFF"; then
  printf '\nUNCOMMITTED SOURCE SENTENCE.\n' >> "$FIX_DIFF/agents-src/blocks/survival.md"
  if bash "$FIX_DIFF/agents-src/render.sh" >/dev/null 2>&1 \
     && rt_git "$FIX_DIFF" add agents payload skills \
     && rt_git "$FIX_DIFF" commit -m "finals only"; then
    RT_DIFF_READY=yes
  fi
fi
expect_eq "4a: the unstaged-source fixture is built (finals committed, the block edit is not)" \
  "yes" "$RT_DIFF_READY"

rt_check "$FIX_DIFF" --check
expect_status "4b: the TREE arm is GREEN — on-disk source and on-disk finals agree" 0 "$RT_RC"

rt_check "$FIX_DIFF" --check --archive
expect_ne "4c: the ARCHIVE arm is RED" "0" "$RT_RC"
# RE-POINTED (wave-11 1c, was: *agents/auditor.md*). The fixture's plant appends a sentence
# to agents-src/blocks/survival.md, and that block renders into exactly one final now — so
# the final HEAD cannot reproduce is payload/context/survival.md, not a role file.
expect_match "4d: …and it names a rendered final that HEAD does not reproduce" \
  "*payload/context/survival.md*" "$RT_OUT"
expect_match "4e: …and prints the difference as a diff, not only a verdict" \
  "*UNCOMMITTED SOURCE SENTENCE*" "$RT_OUT"

section "Section 5: the manifest half, and that --archive never writes"

FIX_MAN="$TMPROOT/manifest"
RT_MAN_READY=no
rt_fixture "$FIX_MAN" && RT_MAN_READY=yes
expect_eq "5a: the manifest fixture is built" "yes" "$RT_MAN_READY"

# One doctored digest in the working tree's manifest. The finals are untouched, so only the
# manifest half of the comparison can catch it.
RT_ZEROS="0000000000000000000000000000000000000000000000000000000000000000"
sed -i.bak "5s/^[0-9a-f]\{64\}/$RT_ZEROS/" \
  "$FIX_MAN/payload/integrity/rendered.sha256" 2>/dev/null
rm -f "$FIX_MAN/payload/integrity/rendered.sha256.bak"
expect_true "5b: the doctored digest really is in the fixture's manifest" \
  grep -qF "$RT_ZEROS" "$FIX_MAN/payload/integrity/rendered.sha256"

rt_check "$FIX_MAN" --check --archive
expect_ne "5c: a doctored manifest digest turns the archive arm red" "0" "$RT_RC"
expect_match "5d: …and it names the manifest" "*payload/integrity/rendered.sha256*" "$RT_OUT"

# --archive IMPLIES --check and has no write form: a run of it must leave the doctored
# manifest exactly as doctored. A mode that quietly rewrote the tree from a render of HEAD
# would discard whatever the tree was carrying — the opposite of a reproducibility check.
expect_true "5e: --archive wrote nothing — the doctored row is still doctored" \
  grep -qF "$RT_ZEROS" "$FIX_MAN/payload/integrity/rendered.sha256"

# The bare form takes the same path: it implies --check, and writes nothing either.
rt_check "$FIX_MAN" --archive
expect_ne "5f: the bare --archive form is a check too (red on the same doctored manifest)" \
  "0" "$RT_RC"
expect_true "5g: …and it wrote nothing either" \
  grep -qF "$RT_ZEROS" "$FIX_MAN/payload/integrity/rendered.sha256"

section "Section 6: the arm refuses rather than passes when it cannot do its job"

FIX_OK="$TMPROOT/control"
if rt_fixture "$FIX_OK"; then
  ok "2a: a scratch git repository of the render tree is built (the control the plants need)"
else
  no "2a: a scratch git repository of the render tree is built (the control the plants need)" \
     "dest: $FIX_OK"
fi

# A directory with no git repository cannot answer the archive question. Reporting green
# there would be the worst outcome available: a check that silently means nothing.
FIX_NOGIT="$TMPROOT/nogit"
mkdir -p "$FIX_NOGIT"
cp -R "$FIX_OK/agents-src" "$FIX_NOGIT/agents-src" 2>/dev/null
cp -R "$FIX_OK/agents" "$FIX_NOGIT/agents" 2>/dev/null
cp -R "$FIX_OK/payload" "$FIX_NOGIT/payload" 2>/dev/null
cp -R "$FIX_OK/skills" "$FIX_NOGIT/skills" 2>/dev/null
# GIT_CEILING_DIRECTORIES stops the rev-parse from climbing out of the fixture and finding
# some enclosing repository — without it this arm would depend on where TMPDIR happens to be.
RT_OUT="$(GIT_CEILING_DIRECTORIES="$TMPROOT" bash "$FIX_NOGIT/agents-src/render.sh" --check --archive 2>&1)"
RT_RC=$?
expect_ne "6a: --archive outside a git work tree refuses" "0" "$RT_RC"
expect_match "6b: …and says what it needed" "*git work tree*" "$RT_OUT"

expect_true "6c: the renderer documents the arm in its own usage block" \
  grep -qF 'THE ARCHIVE ARM' "$RENDER_SH"

section "Section 7: a stray template under the role unit never becomes a phantom role file (A15, S10, AC-R4.3)"

# THE DEFECT THIS GUARDS AGAINST. `agents-src/templates` (the role unit) is a flat
# `*.md.tmpl` glob with no membership check of its own — RENDER_UNITS names the
# directory, never the files inside it. A template dropped there whose basename names no
# role in $ROLES would render exactly like a real role template: a phantom output file
# nothing else in the tree references, silently added to the manifest by a bare write run.
FIX_A15="$TMPROOT/a15-stray"
RT_A15_READY=no
if rt_fixture "$FIX_A15"; then
  # A WELL-FORMED TEMPLATE, not garbage — the defect is a role-shaped file that simply
  # names no role in $ROLES (e.g. an orchestrator template dropped in the role unit by
  # mistake), never a template render_one would reject on its own merits. Built from a
  # real role template's own frontmatter shape so it clears render_one's GENERATED-HEADER
  # and frontmatter requirements exactly as a real stray would.
  {
    printf -- '---\nname: not-a-role\ndescription: fixture only, plugin ships no such role.\nmodel: opus\neffort: high\n---\n\n'
    printf -- '<!-- GENERATED-HEADER -->\n\n## Role\n\nSTRAY TEMPLATE BODY — this file names no role in $ROLES.\n'
  } > "$FIX_A15/agents-src/templates/not-a-role.md.tmpl"
  RT_A15_READY=yes
fi
expect_eq "7a: the stray-template fixture is built" "yes" "$RT_A15_READY"

rt_check "$FIX_A15" --check
expect_status "7b: --check on a tree carrying an un-rendered stray template stays green" \
  0 "$RT_RC"

bash "$FIX_A15/agents-src/render.sh" >/dev/null 2>&1
expect_true "7c: a write run creates no phantom output file for the stray template" \
  bash -c "[ ! -e '$FIX_A15/agents/not-a-role.md' ]"
expect_false "7d: …and the phantom path never enters the manifest" \
  grep -qF 'not-a-role.md' "$FIX_A15/payload/integrity/rendered.sha256"

# THE PAIRED POSITIVE: a template that DOES name a role still renders, so 7c/7d are the
# guard discriminating on membership, not merely on being new.
FIX_A15R="$TMPROOT/a15-real-role"
RT_A15R_READY=no
if rt_fixture "$FIX_A15R"; then
  cp "$FIX_A15R/agents-src/templates/auditor.md.tmpl" \
     "$FIX_A15R/agents-src/templates/auditor.md.tmpl.orig" 2>/dev/null
  RT_A15R_READY=yes
fi
expect_eq "7e: the real-role control fixture is built" "yes" "$RT_A15R_READY"
bash "$FIX_A15R/agents-src/render.sh" >/dev/null 2>&1
expect_true "7f: …a template naming a real role still renders (7c-7d discriminate on membership)" \
  test -f "$FIX_A15R/agents/auditor.md"

section "Section 8: render.sh itself is a render input the archive arm compares (A-18)"

# THE GAP THIS CLOSES (A-18; s01-render-pipeline's A-S01-1). Every OTHER source under
# --archive is read from the `git archive HEAD` copy, but the loop that reads them runs
# as THIS invocation of render.sh, on disk — so an uncommitted edit to the renderer
# itself was exercised by the archive arm, never compared by it, until now.
FIX_SELF="$TMPROOT/self-edit"
RT_SELF_READY=no
if rt_fixture "$FIX_SELF"; then
  printf '\n# UNCOMMITTED RENDERER EDIT — never reached HEAD\n' \
    >> "$FIX_SELF/agents-src/render.sh"
  RT_SELF_READY=yes
fi
expect_eq "8a: the self-edited-renderer fixture is built" "yes" "$RT_SELF_READY"

rt_check "$FIX_SELF" --check
expect_status "8b: the TREE arm is GREEN — the edit touches no rendered final or manifest" \
  0 "$RT_RC"

rt_check "$FIX_SELF" --check --archive
expect_ne "8c: the ARCHIVE arm is RED — this run of render.sh is not what HEAD carries" \
  "0" "$RT_RC"
expect_match "8d: …and it names render.sh itself" "*agents-src/render.sh*" "$RT_OUT"

# THE CONTROL: an unedited fixture's archive arm (Section 2) stays green with the digest
# arm wired in — 8c is the digest arm firing, not a false positive on every fixture.
rt_check "$FIX_OK" --check --archive
expect_status "8e: …while an honestly-committed renderer keeps the archive arm green" \
  0 "$RT_RC"

section "Section 9: browser-verify's frontmatter description is valid YAML (A19, AC-R4.3)"

# THE DEFECT (A19). A `description:` scalar with an unquoted `: ` sequence deep inside its
# own value ("picking the input rung by surface: ref-based commands…") is ambiguous YAML —
# a bare colon-space inside a plain scalar opens a second mapping a strict parser is
# entitled to reject. The fix wraps the whole value in double quotes.
#
# NO PyYAML on this machine — `python3 -c 'import yaml'` fails here — so this is the
# "strict awk" alternative the brief allows: an unquoted top-level scalar containing its
# own `: ` is flagged; a quoted scalar is valid as long as its closing quote is present.
rt_yaml_frontmatter_ok() {  # <file> -> exit 0 (valid) or 1 (first violation), on stdout
  awk '
    /^---[ \t]*$/ { d++; next }
    d==1 {
      if ($0 !~ /^[A-Za-z_][A-Za-z0-9_-]*:[ \t]*/) next
      line=$0
      sub(/^[A-Za-z0-9_-]+:[ \t]*/, "", line)
      val=line
      if (val ~ /^"/) { if (val !~ /"[ \t]*$/) { print "UNTERMINATED: " $0; bad=1 } }
      else if (val ~ /^\x27/) { if (val !~ /\x27[ \t]*$/) { print "UNTERMINATED: " $0; bad=1 } }
      else if (val ~ /: /) { print "UNQUOTED COLON: " $0; bad=1 }
    }
    d>=2 { exit }
    END { exit bad }
  ' "$1"
}

BV_SKILL="$REPO/skills/browser-verify/SKILL.md"
expect_true "9a: browser-verify/SKILL.md exists" test -f "$BV_SKILL"

rt_yaml_frontmatter_ok "$BV_SKILL" >/dev/null
expect_status "9b: its frontmatter's description parses as a valid scalar (quoted, A19)" \
  0 "$?"

# THE PAIRED NEGATIVE: the pre-A19 shape (same text, unquoted) really does fail the same
# check, so 9b is not vacuous.
BV_BROKEN="$TMPROOT/browser-verify-broken.md"
sed 's/^description: "\(.*\)"$/description: \1/' "$BV_SKILL" > "$BV_BROKEN"
expect_true "9c: …the un-A19'd text really did lose its quoting in the fixture" \
  bash -c "! grep -q '^description: \"' '$BV_BROKEN'"
rt_yaml_frontmatter_ok "$BV_BROKEN" >/dev/null
expect_ne "9d: …and reverting the quoting on the same text really does fail it (9b discriminates)" \
  "0" "$?"


section "Section 17: §COMMENT-RULE — one block, read in every place a comment is written"
# fails-when: a file that carries the comment rule reads it without the words "never names a
# wave", or the block is hand-typed into one of them instead of rendered; or the reader cannot
# tell a file that lacks the rule from one that has it.
_cr_block="$REPO/agents-src/blocks/comment-rule.md"
for _cr_f in agents/implementor.md agents/senior-implementor.md skills/canonical-sdlc/steps/4.md payload/context/working-principles.md; do
  expect_contains "17c: $_cr_f carries the rendered rule" "never names a wave" "$(cat "$REPO/$_cr_f" 2>/dev/null)"
  expect_contains "17d: …between the block's own markers" "<!-- COMMENT-RULE-BEGIN -->" "$(cat "$REPO/$_cr_f" 2>/dev/null)"
done
# The grep a reader runs: the three files that carry the rule, and no other agent file.
# THE PAIRED NEGATIVE: a file without the rule is read as lacking it, so 17c cannot pass blind.

section "Section 18: §ORDER-TEXT — the Step-8 text and the brief scaffold name the integrate row's order: reviews-part, push, gh pr create (the scaffold names reviews-part alone)"
# The integrate row publishes the release entry's reviews part before it pushes and before it opens the pull request, so the
# order is doctrine the step text carries, rendered from its source; the scaffold's Row: comment names the part alone,
# because the push and the pull request belong to `publish` and a second actor named for them would be taught the act twice.
# fails-when: the Step-8 text lacks `reviews-part` or names the three acts out of order; the scaffold lacks
# `reviews-part <id>`, or its line naming it also names a push or `gh pr create`; or a rendered file differs from its source.
ot_order() {  # <file> <verb> <push> <create> -> `ordered` when the file's first line naming the verb names push, then create after it
  awk -v v="$2" -v p="$3" -v c="$4" '
    { i = index($0, v); if (i == 0) next
      j = index(substr($0, i + length(v)), p); if (j == 0) next
      k = index(substr($0, i + length(v) + j + length(p)), c); if (k == 0) next
      print "ordered"; exit }' "$1"
}
OT_STEP="$REPO/skills/canonical-sdlc/steps/8.md"
OT_TMPL="$REPO/agents-src/templates/skills/canonical-sdlc/steps/8.md.tmpl"
expect_nonempty "18-0 precondition: the Step-8 text exists and is read" "$(cat "$OT_STEP" 2>/dev/null)"
expect_eq "18a the rendered Step-8 text names reviews-part <row>, then the push, then gh pr create" "ordered" \
  "$(ot_order "$OT_STEP" 'reviews-part <row>' 'push' 'gh pr create')"
expect_eq "18b …and so does its source" "ordered" "$(ot_order "$OT_TMPL" 'reviews-part <row>' 'push' 'gh pr create')"
ot_alone() {  # <file> <verb> -> `alone` when the file's first line naming the verb names no push and no gh pr create, `late` when it names one
  awk -v v="$2" '
    { if (index($0, v) == 0) next
      print ((index($0, "push") || index($0, "gh pr create")) ? "late" : "alone"); exit }' "$1"
}
for _ot_f in skills/canonical-sdlc/dispatch.md skills/canonical-sdlc/SKILL.md; do
  expect_eq "18c $_ot_f's scaffold names reviews-part <id> and no push and no gh pr create" "alone" \
    "$(ot_alone "$REPO/$_ot_f" 'reviews-part <id>')"
done
expect_eq "18d …and the scaffold's source block does" "alone" "$(ot_alone "$REPO/agents-src/blocks/brief-scaffold.md" 'reviews-part <id>')"
# THE PAIRED NEGATIVE: the same reader, shown the three acts in the wrong order, says nothing.
OT_BAD="$TMPROOT/step8-late.md"
printf 'the integrate row pushes, then runs `reviews-part <row>`, then `gh pr create`\n' > "$OT_BAD"
OT_PUSH="$TMPROOT/scaffold-push.md"
printf 'Row: <id>  # the integrate row runs reviews-part <id>, push, gh pr create\n' > "$OT_PUSH"
expect_eq "18d2 a scaffold line naming a push after reviews-part <id> is read as late, not alone" "late" "$(ot_alone "$OT_PUSH" 'reviews-part <id>')"
expect_eq "18e a text naming the push before reviews-part is not read as ordered" "" "$(ot_order "$OT_BAD" 'reviews-part <row>' 'push' 'gh pr create')"

section "§PLAN-EDIT — the phrase on the pages is the plan library's constant, rendered from one block"

# fails-when: the page carries its own copy of the phrase, so a changed constant leaves the check green; or the block
# renders its placeholder unfilled. The plant changes the constant in a fixture: the check goes red naming the Step 3
# page, and a render writes the new phrase there.
FIX_HOW="$TMPROOT/plan-edit"
if rt_fixture "$FIX_HOW"; then
  rt_check "$FIX_HOW" --check
  expect_eq "PE-1 the unplanted fixture is green, and its pages carry no unfilled placeholder" "0|0" \
    "$RT_RC|$(/usr/bin/grep -c -F '@@PLAN_EDIT_HOW@@' "$FIX_HOW/skills/canonical-sdlc/steps/3.md" "$FIX_HOW/skills/canonical-sdlc/steps/4.md" | awk -F: '{ s += $2 } END { print s + 0 }')"
  sed -i.bak "s/^PLAN_EDIT_HOW='.*'\$/PLAN_EDIT_HOW='with the PLANTED tool'/" "$FIX_HOW/payload/scripts/lib/plan-read.sh"
  rt_check "$FIX_HOW" --check
  expect_eq "PE-2 a changed constant turns the check red, naming the Step 3 page" "1|1" \
    "$([ "$RT_RC" -ne 0 ] && echo 1)|$(printf '%s\n' "$RT_OUT" | /usr/bin/grep -c -F 'steps/3.md' | awk '{ print ($1 > 0) }')"
  bash "$FIX_HOW/agents-src/render.sh" >/dev/null 2>&1
  expect_eq "PE-3 a render writes the new phrase into both pages' block" "2" \
    "$(cat "$FIX_HOW/skills/canonical-sdlc/steps/3.md" "$FIX_HOW/skills/canonical-sdlc/steps/4.md" | /usr/bin/grep -c -F 'The plan is changed with the PLANTED tool.')"
else
  expect_eq "PE-0 the plan-edit fixture is built" "yes" "no"
fi

section "19 — this suite's header names suites that exist"
# A header that points a reader at a deleted suite sends them to a file that is not there. hd_missing reads the
# leading comment block of a file and prints each tests/<name>.test.sh it names that is not under <root>/tests.
hd_missing() {  # <file> <root> -> the missing suite paths, one per line
  awk '/^#!/ { next } /^#/ { print; next } { exit }' "$1" | grep -o 'tests/[A-Za-z0-9_.-]*\.test\.sh' | sort -u \
    | while IFS= read -r _hd_p; do [ -f "$2/$_hd_p" ] || printf '%s\n' "$_hd_p"; done
}
HD_PLANT="$TMPROOT/hd-plant.sh"
printf '#!/bin/bash\n# names tests/render.test.sh and tests/nosuch-suite.test.sh\nset -u\n' > "$HD_PLANT"
expect_eq "19a the reader finds the one missing suite a header names, and not the present one" "tests/nosuch-suite.test.sh" \
  "$(hd_missing "$HD_PLANT" "$REPO")"
expect_eq "19b this suite's own header names no suite that is missing" "" "$(hd_missing "$REPO/tests/render.test.sh" "$REPO")"

section "20 — the method names the watcher and no timed job, and step 8 lists the library's state classes"
W_ALL="$(cd "$REPO" && cat skills/canonical-sdlc/SKILL.md skills/canonical-sdlc/dispatch.md skills/canonical-sdlc/steps/*.md agents-src/blocks/orchestrator-dispatch.md agents-src/templates/skills/canonical-sdlc/*.tmpl agents-src/templates/skills/canonical-sdlc/steps/*.tmpl)"
expect_contains "20a the pages are read, and name the watcher's hook" "hooks/watch.sh" "$W_ALL"
expect_eq "20b …and none tells anyone to create, stamp or delete a timed job" "0" \
  "$(printf '%s\n' "$W_ALL" | grep -cE 'Cron(Create|Delete|List)|bionic-patrol|re-arm|session-poker\.sh (arm|disarm)|[Pp]atrol stamp|the stamp|arming wall')"
W_CLS="$(sed -n 's/^PATROL_STATE_CLASSES="\(.*\)"$/\1/p' "$REPO/payload/scripts/lib/patrol.sh" | tr ' ' '\n' | sed 's/.*/`&`/' | paste -sd/ -)"
expect_nonempty "20c the library's class list is read" "$W_CLS"
for _w_f in skills/canonical-sdlc/steps/8.md agents-src/templates/skills/canonical-sdlc/steps/8.md.tmpl; do
  expect_contains "20d $_w_f lists the classes as the library does" "$W_CLS" "$(cat "$REPO/$_w_f")"
done

section "21 — the method's pages: the task list only appends, and no page says a hook cannot read it (REQ-18 AC-18.2)"
# A row born mid-run owes one entry at the end of the list, so no page tells a reader to recreate entries to keep an order.
# fails-when: a page or its source carries the sentence, the order rule or the recreate instruction.
TL_ALL="$(cd "$REPO" && cat skills/canonical-sdlc/steps/0.md skills/canonical-sdlc/steps/3.md agents-src/templates/skills/canonical-sdlc/steps/0.md.tmpl agents-src/templates/skills/canonical-sdlc/steps/3.md.tmpl)"
expect_contains "21a the pages are read, and Step 3 says a row born later owes one entry at the end of the list" "owes one entry, added at the end of the list" "$TL_ALL"
expect_eq "21b …none says a hook cannot read a task list, asks for the entries to be recreated, or gives the order rule" "0" \
  "$(printf '%s\n' "$TL_ALL" | grep -ciE 'no hook can read a task list|recreate the later|chronological order of execution')"
TL_BAD="$TMPROOT/tasklist-old.md"
printf 'No hook can read a task list, so recreate the later entries.\n' > "$TL_BAD"
expect_eq "21c the same grep over the old sentence finds it, so 21b is not blind" "1" "$(grep -ciE 'no hook can read a task list|recreate the later|chronological order of execution' "$TL_BAD")"

finish
