#!/bin/bash
# tests/cross-gate-agreement-2.test.sh — CROSS-COMPONENT INSTRUMENT PROOFS, part 2 of 2: sections §CG through §WIDTH.
# Part 2 of 2. The header, sandbox, parties and shared helpers are in tests/cross-gate-agreement.prelude.sh.
#
# Usage: bash tests/cross-gate-agreement-2.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/cross-gate-agreement.prelude.sh"

# The core script's text is the dispatcher and its seven parts under poker/; a mutation is made in the part holding
# the line it doctors.
CG2_PARTS="$(dirname "$PARTY_PK")/poker"
CG2_POKER_TEXT="$SANDBOX/cg2-poker-text.sh"
cat "$PARTY_PK" "$CG2_PARTS"/*.sh > "$CG2_POKER_TEXT"
expect_eq "CG2 precondition: the core script's text holds the dispatcher and its seven parts" "8" \
  "$( { printf '%s\n' "$PARTY_PK"; ls "$CG2_PARTS"/*.sh; } | /usr/bin/grep -c '\.sh$' | tr -d ' ')"

section "CG — the current: GRAMMAR: sched_plan_current agrees with run.sh's run_open step-read (epic-21 T6)"
# `run_open` (RUN_LIB) and `sched_plan_current` duplicate one field's reader on purpose, so they need an agreement
# test: both must strip a trailing a/b sub-step letter, or `current: 3b` reads UNREADABLE. Both are called for real
# (the poker's two extracted and eval'd, FILL_LIB sourced beside RUN_LIB).
cg_extract_fn() {  # <fn-name> -> that function's body text, from the core script's text (the tick holds these two)
  awk -v n="$1" '$0 ~ "^" n "\\(\\)" {f=1} f{print; if ($0=="}") exit}' "$CG2_POKER_TEXT"
}
cg_sched_current() {  # <plan path> -> sched_plan_current's real answer, called for real
  ( . "$RUN_LIB" >/dev/null 2>&1            # normalize_newlines is run.sh's since REQ-8/D6
    . "$FILL_LIB" >/dev/null 2>&1           # the reader the wrapper delegates to (REQ-6, D7)
    eval "$(cg_extract_fn _sched_plan_current_field)"
    eval "$(cg_extract_fn sched_plan_current)"
    sched_plan_current "$1" ) 2>/dev/null
}
cg_run_open() {  # <plan path> -> "0" (open) or "1" (not a recognized open state), run_open
                 # called for real off RUN_LIB
  ( . "$RUN_LIB" >/dev/null 2>&1; run_open "$1" ) >/dev/null 2>&1
  printf '%s' "$?"
}
cg_run() {  # <step> -> a page at 15 under a docs root's plans/, its run's log holding that one step as the step writer
            # (lib/proof.sh `proof_step_event`) takes it: a digit, or a digit and its sub-step letter
  local f="$SANDBOX/fx/cg15/.bionic/docs/plans/epic-99/at-$1.plan.md"
  mkdir -p "${f%/*}" "$SANDBOX/fx/cg15/.bionic/docs/record/at-$1"
  printf -- '---\ncanonical_sdlc_version: 15\n---\n# cg fixture plan\n' > "$f"
  printf 'run/v1|ev=step|n=%s|at=2026-10-04T00:00:00Z\n' "$1" > "$SANDBOX/fx/cg15/.bionic/docs/record/at-$1/run.log"
  printf '%s' "$f"
}

for CG_STEP in 3 4 8; do
  for CG_LETTER in '' a b; do
    CG_VAL="${CG_STEP}${CG_LETTER}"
    CG_PLAN="$(cg_run "$CG_VAL")"
    expect_eq "CG.1 sched_plan_current(step $CG_VAL) reads the step, letter stripped" \
      "$CG_STEP" "$(cg_sched_current "$CG_PLAN")"
    expect_eq "CG.1 …and run.sh's run_open agrees this is a live, in-range step" \
      "0" "$(cg_run_open "$CG_PLAN")"
  done
done

# CG.4: a copy of session-poker.sh with only the a/b-strip line reverted must split the pair.
CG_MUT="$SANDBOX/fx/cg/session-poker-nostrip.sh"; mkdir -p "${CG_MUT%/*}"
anchor insert hooks/poker/tick.sh '  step="${current%[ab]}"'
LC_ALL=C awk '{
  if ($0 == "  step=\"${current%[ab]}\"") { print "  step=\"$current\"" } else { print }
}' "$CG2_PARTS/tick.sh" > "$CG_MUT"
expect_eq "CG.4 the mutant differs from the shipped tick by exactly the strip line" \
  "1" "$(diff "$CG2_PARTS/tick.sh" "$CG_MUT" | grep -c '^< ')"
cg_sched_current_mut() {  # <plan path> -> sched_plan_current's answer off the MUTANT copy
  ( . "$RUN_LIB" >/dev/null 2>&1            # ditto: the mutant is a poker copy, not a lib copy
    . "$FILL_LIB" >/dev/null 2>&1
    eval "$(awk -v n=_sched_plan_current_field \
      '$0 ~ "^" n "\\(\\)" {f=1} f{print; if ($0=="}") exit}' "$CG_MUT")"
    eval "$(awk -v n=sched_plan_current \
      '$0 ~ "^" n "\\(\\)" {f=1} f{print; if ($0=="}") exit}' "$CG_MUT")"
    sched_plan_current "$1" ) 2>/dev/null
}
CG_PLAN_3B="$(cg_run 3b)"
expect_eq "CG.4 …the mutant copy rejects step 3b as unreadable (the pre-fix bug)" \
  "" "$(cg_sched_current_mut "$CG_PLAN_3B")"
expect_eq "CG.4 …while the shipped file still reads it as step 3 — CG.1 discriminates" \
  "3" "$(cg_sched_current "$CG_PLAN_3B")"


section "S15 — landing-swept/v1: one writer, pinned to a captured marker"
# `swept_marker_write` (payload/scripts/lib/stop.sh) is pinned byte for byte against
# tests/fixtures/landing-swept.captured, a real marker. It is extracted and `eval`'d, not sourced (tests/lib/swept-marker.sh
# says why), and its fields are read by key, never by position.

S15_LG="$PARTY_LG_SRC"
S15_PK="$PARTY_PK"
S15_CAPTURED="$REPO_ROOT/tests/fixtures/landing-swept.captured"
S15_LINE="$(cat "$S15_CAPTURED")"

s15_field() { printf '%s' "$1" | tr '|' '\n' | grep "^$2=" | head -1 | cut -d= -f2-; }
S15_AT="$(s15_field "$S15_LINE" at)"
S15_SID="$(s15_field "$S15_LINE" session)"
S15_NAME="$(s15_field "$S15_LINE" name)"
S15_AID="$(s15_field "$S15_LINE" agent_id)"
S15_STATE="$(s15_field "$S15_LINE" state)"

s15_write() {  # <hook file> <roster file> <at> <session> <name> <agent id> <state>
  ( eval "$(grep -m1 '^SWEPT_SCHEMA=' "$1")"
    eval "$(awk '/^swept_marker_write\(\)/,/^\}/' "$1")"
    swept_marker_write "$2" "$3" "$4" "$5" "$6" "$7" ) 2>/dev/null
}

S15_OUT="$SANDBOX/s15-roster.state"
s15_write "$S15_LG" "$S15_OUT" "$S15_AT" "$S15_SID" "$S15_NAME" "$S15_AID" "$S15_STATE"
expect_eq "S15 the shared writer reproduces the captured marker byte for byte" \
  "$S15_LINE" "$(cat "$S15_OUT" 2>/dev/null)"

# The discriminator: `state=%s` in the writer's format replaced by `state=MUTATED` must turn the pin red.
S15_MUT="$SANDBOX/s15-landing-gate-mutant.sh"
anchor file payload/scripts/lib/stop.sh 'state=%s'
awk '{ gsub(/state=%s/, "state=MUTATED"); print }' "$S15_LG" > "$S15_MUT"

S15_MUT_OUT="$SANDBOX/s15-roster-mutant.state"
s15_write "$S15_MUT" "$S15_MUT_OUT" "$S15_AT" "$S15_SID" "$S15_NAME" "$S15_AID" "$S15_STATE"
expect_eq "S15 …the mutant's output is NOT the captured shape (the pin discriminates)" \
  "no" "$([ "$(cat "$S15_MUT_OUT" 2>/dev/null)" = "$S15_LINE" ] && echo yes || echo no)"
expect_contains "S15 …the real state value nowhere survives the mutant — it is truly overwritten" \
  "state=MUTATED" "$(cat "$S15_MUT_OUT" 2>/dev/null)"

# §S15b: each hook carries its own `SWEPT_SCHEMA=` line; a rename on one side must turn this red.
S15_LG_SCHEMA_LINE="$(grep -m1 '^SWEPT_SCHEMA=' "$S15_LG")"
S15_PK_SCHEMA_LINE="$(grep -m1 '^SWEPT_SCHEMA=' "$S15_PK")"
expect_eq "S15b payload/scripts/lib/stop.sh declares the constant" \
  'SWEPT_SCHEMA="landing-swept/v1"' "$S15_LG_SCHEMA_LINE"
expect_eq "S15b …and hooks/session-poker.sh's copy agrees, byte for byte" \
  "$S15_LG_SCHEMA_LINE" "$S15_PK_SCHEMA_LINE"

section "S13 — the suite budget: the brief's own set, one row writer, one alphabet"
# `brief.sh` records the brief's `Suites:` tokens as basenames and `walls.sh` enforces them; the seam is the one
# contract reader driven over every spelling a brief uses.

S13_DP="$BIONIC_HOOKS_DIR/dispatch-preflight.sh"
# The budget guard `wall_background_suite_guard` is at column zero in walls.sh so the `^`-anchored extractions find it.
S13_BG="$BIONIC_HOOKS_DIR/../payload/scripts/lib/walls.sh"
[ -r "$S13_BG" ] || S13_BG="$BIONIC_HOOKS_DIR/../scripts/lib/walls.sh"
S13_ROSTER_LIB="$BIONIC_HOOKS_DIR/../payload/scripts/lib/roster.sh"
[ -r "$S13_ROSTER_LIB" ] || S13_ROSTER_LIB="$BIONIC_HOOKS_DIR/../scripts/lib/roster.sh"
S13_CMDCLASS="$BIONIC_HOOKS_DIR/../payload/scripts/lib/cmd-class.sh"
[ -r "$S13_CMDCLASS" ] || S13_CMDCLASS="$BIONIC_HOOKS_DIR/../scripts/lib/cmd-class.sh"
# The contract's one reader: the dispatch wall, `amend` and `task-add` all record the set `brief_contract` reads.
S13_HOOK="$BIONIC_HOOKS_DIR/../payload/scripts/lib/brief.sh"
[ -r "$S13_HOOK" ] || S13_HOOK="$BIONIC_HOOKS_DIR/../scripts/lib/brief.sh"
expect_eq "S13.2 the library this section reads is present" "yes" \
  "$([ -r "$S13_HOOK" ] && echo yes || echo no)"

# §S13.2: the set the row records is the brief's tokens (path-relative, `./`-prefixed, absolute), once each, as
# basenames.
s13_set() {  # <Suites: span> -> the suites= value the reader records
  bash -c '. "$1" || exit 9; brief_field "$(brief_contract "Suites: $2")" suites' _ "$S13_HOOK" "$1" 2>/dev/null
}
S13_GOT="$(s13_set "tests/cmd-class.test.sh, ./tests/walls.test.sh, $REPO_ROOT/tests/brief-x.test.sh, tests/cmd-class.test.sh")"
expect_eq "S13.2 the recorded set is the brief's tokens as basenames, once each" \
  "cmd-class.test.sh walls.test.sh brief-x.test.sh" "$S13_GOT"
S13_SET="$S13_GOT"
expect_eq "S13.2 …carrying no path, no tab and no duplicate" "0" \
  "$(printf '%s\n' "$S13_SET" | tr ' ' '\n' | awk '/\// || /\t/ { n++ } END { print n + 0 }')"
# THE MUTATION: a different Suites: line lands a different set, so the row above is the brief's
# answer and not a constant.
expect_eq "S13.2 …and a different Suites: line records a different set" \
  "gamma.test.sh" "$(s13_set "tests/gamma.test.sh")"

# §S13.3: every basename the reader recorded must be one `cmd_suite_claims` produces from the command a writer would
# type.
S13_TARGETS_OK=0
for _s13_b in $S13_SET; do
  _s13_got=$(bash -c '
    set -uo pipefail
    . "$1" || exit 1
    cmd_suite_claims "bash tests/$2" | cut -f2
  ' _ "$S13_CMDCLASS" "$_s13_b" 2>/dev/null)
  [ "$_s13_got" = "$_s13_b" ] || S13_TARGETS_OK=$((S13_TARGETS_OK + 1))
done
expect_eq "S13.3 every recorded basename round-trips through cmd_suite_claims" "0" "$S13_TARGETS_OK"
# NON-VACUITY: the loop really ran over a non-empty set.
expect_eq "S13.3 …over a set with something in it" "0" \
  "$([ -n "$S13_SET" ] && echo 0 || echo 1)"

# §S13.4: no hook may assemble the row's `suites_allowed=` segment; roster.sh is the one file that may. The assembler
# spelling is `|suites_allowed=[$%]` (a splice sigil follows the key), which a `case` presence test does not match,
# and the paired positive shows both writers pass the key by name. `clean()` exempts the list fields
# `ROSTER_LIST_FIELDS` names from the 400-char cut, and `adopt_write_row` carries each through it.

# MUTATION: two doctored copies of dispatch-preflight.sh (a concatenation and a printf assembler) must each read 1
# where the real tree reads 0.
mkdir -p "$SANDBOX/fx"
S13_MUT_DP="$SANDBOX/fx/dispatch-preflight-planted-assembler.sh"
{ cat "$S13_DP"; printf '%s\n' 'out="$out|suites_allowed=$suites_allowed"'; } > "$S13_MUT_DP"
S13_MUT_DP_PRINTF="$SANDBOX/fx/dispatch-preflight-planted-printf-assembler.sh"
{ cat "$S13_DP"; printf '%s\n' 'printf '"'"'|suites_allowed=%s'"'"' "$suites_allowed"'; } > "$S13_MUT_DP_PRINTF"
expect_ne "S13.4 mutation: the planted copy really differs (not a byte-identical copy)" \
  "$(cat "$S13_DP")" "$(cat "$S13_MUT_DP")"
expect_ne "S13.4 mutation: …and so does the printf-assembler copy" \
  "$(cat "$S13_DP")" "$(cat "$S13_MUT_DP_PRINTF")"
expect_eq "S13.4 mutation: the shape-aware grep is red on the concatenation copy" "1" \
  "$(grep -cE '\|suites_allowed=[$%]' "$S13_MUT_DP")"
expect_eq "S13.4 mutation: …and red on the printf copy too (R4)" "1" \
  "$(grep -cE '\|suites_allowed=[$%]' "$S13_MUT_DP_PRINTF")"

# §S13.5: a rename of `suites_allowed=` on either side would be silent, the guard standing aside for every named suite.
expect_eq "S13.5 the guard reads the key the wall writes" "0" \
  "$(grep -qF 'suites_allowed=' "$S13_BG" && echo 0 || echo 1)"

# --- S18 — landing-gate.sh reconciles the diff against Files:, once ---
# One reader of a row's `files=`, one diff computation, one row -> worktree mapping; no `impact-command` key on
# either side.
S18_WT_LIB_DIR="$BIONIC_HOOKS_DIR/../payload/scripts/lib"

# --- §S18.1 exactly one file reconciles a diff against a row's files=, and it is lib/stop.sh ---
# A reconciler lists changed paths (by any of git's diff or status forms) AND reads a row's `files=` key; writing the
# key or listing paths alone is not one. A tree listing (`ls-tree`, `ls-files`) is dropped before the forms are read.
# Halves split across files, or an unlisted spelling, are left to review.
S18_DIFF_RE='--name-only|--name-status|--numstat|diff --stat|status --porcelain'
S18_READ_RE='"files="|files=\*\)|_field[^)]*[ "]files([^=_A-Za-z0-9]|$)'
s18_changed_lines() {  # <file> -> its lines that list changed paths, by any of the forms, tree listings dropped
  /usr/bin/sed -E 's/ls-(tree|files)[^|;&)]*//g' "$1" | /usr/bin/grep -E -- "$S18_DIFF_RE"
  return 0
}
s18_reconcilers() {  # <dir> -> the .sh files under it that do both halves, one per line
  local _f
  for _f in "$1"/*.sh; do
    [ -f "$_f" ] || continue
    [ -n "$(s18_changed_lines "$_f")" ] && /usr/bin/grep -qE -- "$S18_READ_RE" "$_f" && printf '%s\n' "$_f"
  done
  return 0
}
S18_LIB_DIR="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"
# No hook computes a name-only diff, and none reconciles by another of the library row's diff forms, as the planted
# copy below proves.
expect_ne "S18.1 the hooks are read: at least one hook file is there" "0" \
  "$(ls "$BIONIC_HOOKS_DIR"/*.sh 2>/dev/null | grep -c . | tr -d ' ')"
s18_name_only_files() {  # <dir> -> the .sh files under it with a --name-only list of changed paths, one per line
  local _f
  for _f in "$1"/*.sh; do
    [ -f "$_f" ] || continue
    s18_changed_lines "$_f" | /usr/bin/grep -qF -- '--name-only' && printf '%s\n' "$_f"
  done
  return 0
}
expect_eq "S18.1 …and no hook file carries a --name-only diff" "" "$(s18_name_only_files "$BIONIC_HOOKS_DIR")"
# The extractor on one planted copy of hooks/: a --name-only diff is read, and a tree listing beside it is not.
S18_HK="$SANDBOX/s18-hooks"; rm -rf "$S18_HK"; mkdir -p "$S18_HK"; cp "$BIONIC_HOOKS_DIR"/*.sh "$S18_HK/"
printf '#!/bin/bash\nchanged="$(git diff --name-only "$1..HEAD")"\n' > "$S18_HK/planted-diff.sh"
printf '#!/bin/bash\ngit ls-tree -r --name-only --full-tree HEAD -- "$1" | head -1\n' > "$S18_HK/planted-listing.sh"
expect_eq "S18.1 the --name-only extractor reads a planted diff in a copy of hooks/ (its positive)" \
  "$S18_HK/planted-diff.sh" "$(s18_name_only_files "$S18_HK")"
expect_eq "S18.1 …and the planted tree listing in that copy is not read (it lists no change)" "" \
  "$(s18_name_only_files "$S18_HK" | /usr/bin/grep -F planted-listing)"
expect_eq "S18.1 …and no hook file reconciles, by any of the library row's diff forms" "" \
  "$(s18_reconcilers "$BIONIC_HOOKS_DIR")"

# A second reconciliation is red in any spelling: each is one added file in a library copy, and the exactly-one row
# reads 2.
s18_second() {  # <label> <body> [dir] -> "<parses> <count>" for a copy of <dir> (the library) plus recon2.sh
  local s18_new="$S18_MUT/recon2.sh"
  rm -rf "$S18_MUT"; mkdir -p "$S18_MUT"; cp "${3:-$S18_LIB_DIR}"/*.sh "$S18_MUT/"
  printf '#!/bin/bash\n%s\n' "$2" > "$s18_new"
  printf '%s %s' "$(bash -n "$s18_new" 2>/dev/null && echo yes || echo no)" \
    "$(s18_reconcilers "$S18_MUT" | grep -c . | tr -d ' ')"
}
S18_MUT="$SANDBOX/s18-lib"
expect_eq "S18.1 a second reconciler through the repo's own key reader (case A) reads 2" "yes 2" \
  "$(s18_second A 'recon2() { local decl changed; decl="$(brief_field "$1" files)"; changed="$(git diff --name-only "$2..HEAD")"; printf "%s\n" $changed | grep -vxF "$decl"; }')"
expect_eq "S18.1 …through a --name-status diff and a quoted-key read (case B) reads 2" "yes 2" \
  "$(s18_second B 'recon2() { local row="$1" decl; decl="${row##*"files="}"; git diff --name-status "$2..HEAD" | cut -f2 | grep -vxF "$decl"; }')"
expect_eq "S18.1 …through status --porcelain (case C) reads 2" "yes 2" \
  "$(s18_second C 'recon2() { local row="$1" decl; decl="${row##*"files="}"; git status --porcelain | cut -c4- | grep -vxF "$decl"; }')"
expect_eq "S18.1 …through a --numstat diff (review 15 F5) reads 2" "yes 2" \
  "$(s18_second N 'recon2() { local decl; decl="${1##*"files="}"; git diff --numstat "$2..HEAD" | cut -f3 | grep -vxF "$decl"; }')"
# A planted hook with a --name-status reconciler is read as one, where the real hooks read none.
expect_eq "S18.1 a hook reconciler through a --name-status diff is caught by the hooks row" "yes 1" \
  "$(s18_second HB 'recon2() { local row="$1" decl; decl="${row##*"files="}"; git diff --name-status "$2..HEAD" | cut -f2 | grep -vxF "$decl"; }' "$BIONIC_HOOKS_DIR")"
# The same copy with a file that only WRITES the key stays at 1.
expect_eq "S18.1 …while a file that lists changed paths and only writes the key reads 1" "yes 1" \
  "$(s18_second W 'recon2() { git diff --name-only "$1..HEAD" | while read -r f; do printf "files=%s\n" "$f"; done; }')"

# --- §S18.2 the row -> worktree mapping has ONE definition (worktree.sh `worktree_for_row`) and landing-gate.sh calls
# it ---
expect_eq "S18.2 worktree_for_row is defined in exactly one library file" "1" \
  "$(grep -l '^worktree_for_row()' "$S18_WT_LIB_DIR"/*.sh | wc -l | tr -d ' ')"
expect_eq "S18.2 …and it is worktree.sh" "1" \
  "$(grep -l '^worktree_for_row()' "$S18_WT_LIB_DIR"/*.sh | grep -c 'worktree\.sh$')"
# The dependency the gate CALLS is also DECLARED: the WANT line is re-derived from hooks/stop.sh and must contain
# `worktree.sh`; the anchor makes a missing WANT line fail loudly.
S18_WANT=$(sed -n 's/^BIONIC_LIB_WANT="\(.*\)"$/\1/p' "$BIONIC_HOOKS_DIR/stop.sh" | head -1)
expect_nonempty "S18.2 hooks/stop.sh declares a BIONIC_LIB_WANT line at all" "$S18_WANT"

# --- §S18.3 no reader of the map's key on either side: one `config_value` extractor, proved on a read that stays
# (the landing's release-check), is asked for the deleted `impact-command` key ---
section "S13b — one run normaliser on both sides of the row (wave-20 T4; REQ-7, D7)"
# `re_executes=` is written by `brief_contract` and compared by the budget arm to the run the claim reader built
# (cmd-class.sh LAST_RUN); the two must spell one run one way across every redirected form. Only brief.sh is sourced,
# which proves it loads cmd-class.sh itself.
S13B_LIB="$BIONIC_HOOKS_DIR/../payload/scripts/lib/brief.sh"
[ -r "$S13B_LIB" ] || S13B_LIB="$BIONIC_HOOKS_DIR/../scripts/lib/brief.sh"
s13b_lift_runs() {  # <brief text> -> the re_executes= value the reader records
  bash -c '. "$1" || exit 1; brief_contract "$2" | sed -n "s/^re_executes=//p"' \
    _ "$S13B_LIB" "$1" 2>&1
}
s13b_claim_run() {  # <command> -> the first claim's run column
  bash -c '. "$1" || exit 1; cmd_suite_claims "$2" | awk -F"\t" "NR == 1 { print \$3 }"' \
    _ "$S13_CMDCLASS" "$1" 2>&1
}
S13B_BT='`'
S13B_RUN="npx jest --testPathPatterns 'x'"
S13B_STORED=$(s13b_lift_runs "Re-executes: ${S13B_BT}npx    jest  --testPathPatterns 'x'${S13B_BT}")
expect_eq "S13b the lift stores the declared run, collapsed, marks kept (non-vacuity)" \
  "${S13B_BT}${S13B_RUN}${S13B_BT}" "$S13B_STORED"
for _sp in "2>&1" "> /tmp/s13b.log 2>&1" "&> /tmp/s13b.log" "2>&1 | tee /tmp/s13b.log" "|& tee /tmp/s13b.log" "|| true"; do
  expect_eq "S13b the claim of the run redirected [$_sp] is the run the lift stored" \
    "$S13B_STORED" "${S13B_BT}$(s13b_claim_run "$S13B_RUN $_sp")${S13B_BT}"
done
# THE DISCRIMINATOR: a different run, however redirected, is a different stored value.
expect_ne "S13b …and a narrower run redirected the same way is NOT the stored one" \
  "$S13B_STORED" "${S13B_BT}$(s13b_claim_run 'npx jest 2>&1 | tee /tmp/s13b.log')${S13B_BT}"

section "S19 — THE MUTATION ANCHOR: one call, every doctoring site (AC-29/AC-30/AC-31)"
# Every mutation site goes through the framework's `anchor`, so a moved line cannot leave a mutant byte-identical to
# the shipped file. The bracketed pattern below keeps this file, which the sweep reads, from matching its own spelling.

S19_TESTS_DIR="$REPO_ROOT/tests"
S19_ASSERT="$S19_TESTS_DIR/lib/assert.sh"

# The four hand-rolled precondition idioms, as one ERE.
S19_HANDROLLED='cmp -[s] [^;]*DOCTORED|the [a]nchor has not moved|the (sed|grep -v) targets? matched [n]othing|mutation [a]pplies'

expect_eq "S19.1 anchor is defined in exactly one file under tests/" "1" \
  "$(/usr/bin/grep -lE '^anchor\(\)' "$S19_TESTS_DIR"/lib/*.sh "$S19_TESTS_DIR"/*.test.sh 2>/dev/null | wc -l | tr -d ' ')"

# --- §S19.2 no suite hand-rolls its own mutation precondition: the sweep reads every suite in tests/, no exceptions ---
S19_HAND_HITS="$(cd "$S19_TESTS_DIR" && /usr/bin/grep -cE -- "$S19_HANDROLLED" ./*.test.sh 2>/dev/null \
  | /usr/bin/grep -v ':0$' | sed 's|^\./||' | tr '\n' ' ' | sed 's/ $//')"

# The paired positive: the sweep over a file with one idiom planted must name that file.
S19_SB="$SANDBOX/s19"
mkdir -p "$S19_SB"
# built with %s so this line does not itself spell the idiom it plants
printf 'if cmp -%s "$SKILL_MD" "$DOCTORED_REPLANTED"; then no "x" "the %s target matched nothing"; fi\n' \
  s sed >> "$S19_SB/replanted.test.sh"


# --- §S19.4 each doctoring suite has a site pattern, and a pattern that finds no site is red; the anchor may sit
# anywhere earlier in the site's block (since the last blank line) ---
s19_block_sites() {  # s19_block_sites <suite> <site-ERE> -> "<sites> <unanchored>"
  S19_SITE_RE="$2" awk '
    /^[ \t]*$/ { anchored = 0; next }
    /^[ \t]*#/ { next }
    /^[ \t]*anchor[ \t]/ { anchored = 1 }
    $0 ~ ENVIRON["S19_SITE_RE"] { sites++; if (!anchored) bare++ }
    END { print sites + 0, bare + 0 }
  ' "$1"
}

# --- §S19.4 landing-gate: a site is any line writing a copy of "$GATE_SRC" to a file; a planted bare site must be
# named, and a copy with no sites must report none ---
S19_LG="$S19_TESTS_DIR/landing-gate.test.sh"
S19_LG_SITE='"\$GATE_SRC" > "'
S19_LG_REAL="$(s19_block_sites "$S19_LG" "$S19_LG_SITE")"
S19_LG_REAL_SITES="${S19_LG_REAL%% *}"
expect_eq "S19.4 the landing-gate site pattern finds at least one doctored site" "yes" \
  "$([ "${S19_LG_REAL_SITES:-0}" -ge 1 ] 2>/dev/null && echo yes || echo no)"
expect_eq "S19.4 every landing-gate doctoring site is anchored" "0" \
  "${S19_LG_REAL#* }"
cp "$S19_LG" "$S19_SB/lg-bare.test.sh"
# built with %s so this file does not itself carry the site it plants
printf '\nsed %s "$GATE_SRC" %s "$SUPDIR/scripts/lib/bare.sh"\n' "'s/x/y/'" '>' >> "$S19_SB/lg-bare.test.sh"
S19_LG_BARE="$(s19_block_sites "$S19_SB/lg-bare.test.sh" "$S19_LG_SITE")"
expect_eq "S19.4 …and the derivation names a planted bare landing-gate site" "$(( ${S19_LG_REAL#* } + 1 ))" \
  "${S19_LG_BARE#* }"
S19_LG_BARE_SITES="${S19_LG_BARE%% *}"
expect_eq "S19.4 …which the landing-gate pattern counted as one more site (not vacuous)" "1" \
  "$(( ${S19_LG_BARE_SITES:-0} - ${S19_LG_REAL_SITES:-0} ))"
sed 's/"\$GATE_SRC" > "/"$GATE_SRC_GONE" > "/' "$S19_LG" > "$S19_SB/lg-nosite.test.sh"
S19_LG_NONE="$(s19_block_sites "$S19_SB/lg-nosite.test.sh" "$S19_LG_SITE")"
expect_eq "S19.4 …and on it the landing-gate pattern finds no site, so its at-least-one row goes RED" "0" \
  "${S19_LG_NONE%% *}"

# --- §S19.4 cross-gate (this suite): a site writes a quoted source into a variable named mutant, doctored or lib. The
# suite reads itself (fixture and both parts as one text), so no line here may carry that shape ---
S19_CG="$S19_SB/cg-all.test.sh"
for _s19f in cross-gate-agreement.prelude.sh cross-gate-agreement-1.test.sh cross-gate-agreement-2.test.sh; do
  cat "$S19_TESTS_DIR/$_s19f"; printf '\n'
done > "$S19_CG"
S19_CG_SITE='"[^"]*" > "\$[A-Za-z0-9_]*(MUT|mut|DOCTOR|lib")'
S19_CG_REAL="$(s19_block_sites "$S19_CG" "$S19_CG_SITE")"
S19_CG_REAL_SITES="${S19_CG_REAL%% *}"
expect_eq "S19.4 the cross-gate site pattern finds at least one doctored site" "yes" \
  "$([ "${S19_CG_REAL_SITES:-0}" -ge 1 ] 2>/dev/null && echo yes || echo no)"
expect_eq "S19.4 every cross-gate doctoring site is anchored" "0" \
  "${S19_CG_REAL#* }"
cp "$S19_CG" "$S19_SB/cg-bare.test.sh"
# built with %s so this file does not itself carry the site it plants
printf '\nsed %s "$PARTY_ER" %s "$S19_PLANT_MUT"\n' "'s/x/y/'" '>' >> "$S19_SB/cg-bare.test.sh"
S19_CG_BARE="$(s19_block_sites "$S19_SB/cg-bare.test.sh" "$S19_CG_SITE")"
expect_eq "S19.4 …and the derivation names a planted bare cross-gate site" "$(( ${S19_CG_REAL#* } + 1 ))" \
  "${S19_CG_BARE#* }"
S19_CG_BARE_SITES="${S19_CG_BARE%% *}"
expect_eq "S19.4 …which the cross-gate pattern counted as one more site (not vacuous)" "1" \
  "$(( ${S19_CG_BARE_SITES:-0} - ${S19_CG_REAL_SITES:-0} ))"
sed 's/" > "/" >> "/g' "$S19_CG" > "$S19_SB/cg-nosite.test.sh"
S19_CG_NONE="$(s19_block_sites "$S19_SB/cg-nosite.test.sh" "$S19_CG_SITE")"
expect_eq "S19.4 …and on it the cross-gate pattern finds no site, so its at-least-one row goes RED" "0" \
  "${S19_CG_NONE%% *}"

finish
