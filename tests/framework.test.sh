#!/bin/bash
# tests/framework.test.sh — the framework's own suite: each row plants a scratch suite under the real framework. It keeps
# only what would let every suite read green over a real failure:
#   §1  a section that closes with zero assertions FAILS naming that section
#   §3  a called-but-undefined helper is red AT LOAD, naming it
#   §5  finish exits by FAIL, and the tally counts the failure
#   §6  a row under a speaking TF_ROW_GUARD is recorded as a fail
#   §9  each generic expect_* helper's failing arm fails
#   §10 the framework's code holds no producer piped into grep -q, whose SIGPIPE reads as no match
#   §11 a config identity or a test-identity commit left in the checkout fails
#   §12 a branch of the checkout made, deleted or rewound fails
#   §SHARED-WORLD a world is built once and made read-only; each section works in its own clone
#
# Hermetic: each planted suite runs as a child in a mktemp'd sandbox holding a COPY of tests/lib/assert.sh.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO="${BIONIC_SCRIPTS_DIR}"
FRAMEWORK="${REPO}/tests/lib/assert.sh"

SB="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/framework-test.XXXXXX")" && pwd)"
trap 'rm -rf "$SB"' EXIT
mkdir -p "$SB/tests/lib"
cp "$FRAMEWORK" "$SB/tests/lib/assert.sh"


contains() {  # contains <haystack> <needle> -> yes|no
  case "$1" in
    *"$2"*) echo yes ;;
    *)      echo "no" ;;
  esac
}

P_OUT=""
P_RC=""
plant_run() {  # plant_run <suite-basename> -> sets P_OUT / P_RC
  P_OUT="$(cd "$SB" && bash "tests/$1" 2>&1)"
  P_RC=$?
}

# planted suites, written through heredocs; a setup section.

setup_section "plant the scratch suites"

cat > "$SB/tests/p-empty.test.sh" <<'PLANT_EMPTY'
#!/bin/bash
set -uo pipefail
. "$(dirname "$0")/lib/assert.sh"

section "the probe fires"
:

section "the probe records"
ok "a real row"

finish
PLANT_EMPTY

cat > "$SB/tests/p-undefined.test.sh" <<'PLANT_UNDEFINED'
#!/bin/bash
# The r24e shape, verbatim: a suite in the pre-framework idiom (its own counters,
# its own ok/no, no -e) calling an assertion helper that is defined nowhere.
set -uo pipefail
. "$(dirname "$0")/lib/assert.sh"

PASS=0
FAIL=0
TOTAL=0
ok() { TOTAL=$((TOTAL + 1)); PASS=$((PASS + 1)); echo "PASS: $1"; }
no() { TOTAL=$((TOTAL + 1)); FAIL=$((FAIL + 1)); echo "FAIL: $1"; return 0; }

ok "a real row"
expect_nope "the row that asserts nothing" ""
ok "another real row"

echo "TOTAL=$TOTAL PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ] || exit 1
PLANT_UNDEFINED

cat > "$SB/tests/p-fail.test.sh" <<'PLANT_FAIL'
#!/bin/bash
set -uo pipefail
. "$(dirname "$0")/lib/assert.sh"

section "a section with a real failure"
ok "one that passes"
no "one that fails"

finish
PLANT_FAIL

cat > "$SB/tests/p-negatives.test.sh" <<'PLANT_NEGATIVES'
#!/bin/bash
set -uo pipefail
. "$(dirname "$0")/lib/assert.sh"

section "the negative arms of the two framework assertions"
expect_eq "expect_eq fails on unequal values" wanted got
expect_empty "expect_empty fails on a non-empty value" "something"

finish
PLANT_NEGATIVES

# The row guard: while TF_ROW_GUARD's function prints a reason, ok() records the row as a named fail.
cat > "$SB/tests/p-guard.test.sh" <<'PLANT_GUARD'
#!/bin/bash
set -uo pipefail
. "$(dirname "$0")/lib/assert.sh"
lost_guard() { [ -z "${LOST:-}" ] || printf 'fixture lost: %s' "$LOST"; }

section "a row guard"
TF_ROW_GUARD=lost_guard
ok "a row while nothing is lost"
LOST=repo1
ok "a row while repo1 is lost"
expect_eq "an expect_eq row while repo1 is lost" same same
TF_ROW_GUARD=no_such_function
ok "a row under a guard that names no function"
unset TF_ROW_GUARD
ok "a row with repo1 lost and no guard"

finish
PLANT_GUARD

cat > "$SB/tests/p-family-fail.test.sh" <<'PLANT_FAMILY_FAIL'
#!/bin/bash
set -uo pipefail
. "$(dirname "$0")/lib/assert.sh"

section "the eleven generic helpers, failing arms"
expect_eq        "eq"        wanted got
expect_ne        "ne"        same same
expect_true      "true"      test 1 -eq 2
expect_false     "false"     test 1 -eq 1
expect_contains  "contains"  "straw" "a needle here"
expect_absent    "absent"    "need"  "a needle here"
expect_match     "match"     '*straw*' "a needle here"
expect_no_match  "no_match"  '*need*'  "a needle here"
expect_status    "status"    0 1
expect_empty     "empty"     "loud"
expect_nonempty  "nonempty"  ""
expect_regex     "regex"     'straw[0-9]+' "a needle here"
expect_no_regex  "no_regex"  'need[a-z]+' "a needle here"

finish
PLANT_FAMILY_FAIL

section "1: a section that asserts nothing fails by name (AC-13)"

plant_run p-empty.test.sh
expect_eq "1: the planted suite exits 1" "1" "$P_RC"
expect_eq "1: …and the section that DID assert ran" \
  "yes" "$(contains "$P_OUT" "PASS: a real row")"
expect_eq "1: the tally counts both sections and the planted failure" \
  "p-empty.test.sh: 1/2 passed, 1 failed  sections=2 setup=0" \
  "$(printf '%s\n' "$P_OUT" | sed -n 's/^\(p-empty\.test\.sh: .*\)$/\1/p')"

section "3: a called-but-undefined helper is red at load (AC-14)"
# The refusal must come at LOAD, before any row is recorded, or the suite prints a tally nobody should trust.

plant_run p-undefined.test.sh
expect_eq "3: the planted suite exits 1" "1" "$P_RC"
expect_eq "3: …naming the helper it calls and nobody defines" \
  "yes" "$(contains "$P_OUT" "helper called but never defined: expect_nope")"
expect_eq "3: …and naming where the derivation read it from" \
  "yes" "$(contains "$P_OUT" "derived from the calls in tests/p-undefined.test.sh")"
expect_eq "3: …before a single row is recorded" \
  "no" "$(contains "$P_OUT" "PASS: a real row")"
expect_eq "3: …and before the suite prints its own tally" \
  "no" "$(contains "$P_OUT" "TOTAL=")"

cat > "$SB/tests/p-inside-family.test.sh" <<'PLANT_INSIDE'
#!/bin/bash
set -uo pipefail
. "$(dirname "$0")/lib/assert.sh"
section "a vanished helper inside the derived name family"
expect_vanished_helper "gone"
finish
PLANT_INSIDE
plant_run p-inside-family.test.sh
expect_eq "3: the same call under a DERIVED name is red at load" "1" "$P_RC"
expect_eq "3: …naming the helper" "yes"   "$(contains "$P_OUT" "helper called but never defined: expect_vanished_helper")"

section "5: finish exits by FAIL and prints the tally"

plant_run p-fail.test.sh
expect_eq "5: a suite with one failing row exits 1" "1" "$P_RC"
expect_eq "5: …and the tally reports it" \
  "p-fail.test.sh: 1/2 passed, 1 failed  sections=1 setup=0" \
  "$(printf '%s\n' "$P_OUT" | sed -n 's/^\(p-fail\.test\.sh: .*\)$/\1/p')"

plant_run p-negatives.test.sh
expect_eq "5: the negative arm of expect_eq and expect_empty fails (exit 1)" "1" "$P_RC"
expect_eq "5: …and both rows are counted as failures" \
  "p-negatives.test.sh: 0/2 passed, 2 failed  sections=1 setup=0" \
  "$(printf '%s\n' "$P_OUT" | sed -n 's/^\(p-negatives\.test\.sh: .*\)$/\1/p')"

section "6: a row under a speaking guard is a named fail"

plant_run p-guard.test.sh
expect_eq "6g: the tally counts the two guarded rows as failures, the three others as passes" \
  "p-guard.test.sh: 3/5 passed, 2 failed  sections=1 setup=0" \
  "$(printf '%s\n' "$P_OUT" | sed -n 's/^\(p-guard\.test\.sh: .*\)$/\1/p')"

section "9: each generic expect helper's failing arm fails (AC-12, S1b)"

plant_run p-family-fail.test.sh
expect_eq "9: thirteen failing arms are thirteen FAIL rows" \
  "p-family-fail.test.sh: 0/13 passed, 13 failed  sections=1 setup=0" \
  "$(printf '%s\n' "$P_OUT" | sed -n 's/^\(p-family-fail\.test\.sh: .*\)$/\1/p')"
expect_eq "9: …and the failing suite exits 1" "1" "$P_RC"
for _fn in eq ne true false contains absent match no_match status empty nonempty regex no_regex; do
  expect_eq "9: expect_${_fn}'s failing arm printed its FAIL row by label" "yes" \
    "$(contains "$P_OUT" "FAIL: ${_fn}")"
done

section "10: the framework's code holds no producer piped into grep -q"
# Under pipefail `producer | grep -q` exits 141 once the producer outstrips the 64 KiB pipe buffer, so a negative
# helper spelled that way passes over a present pattern. A census of the ban, built at runtime so this row does not
# match itself. Comment lines are excluded; `grep -c` reads to EOF and takes no SIGPIPE.
F10_BANNED="$(printf '| %s -q' grep)"
F10_CODE="$(grep -v '^[[:space:]]*#' "$FRAMEWORK")"
expect_eq "10: no producer-into-grep -q in the framework's code" "0" \
  "$(printf '%s\n' "$F10_CODE" | grep -c -- "$F10_BANNED" | tr -d ' ')"
expect_eq "10: …and the census can see one in code when there is one (not vacuous)" "1" \
  "$(printf 'echo "$x" %s -- "$y"\n' "$F10_BANNED" | grep -v '^[[:space:]]*#' | grep -c -- "$F10_BANNED" | tr -d ' ')"

section "11: a suite leaving an identity in its checkout's config, or a commit there as the test identity, fails"
# fails-when: finish reads git's whole config, or no commit.
F11="$SB/id-checkout"; mkdir -p "$F11/tests/lib" && cp "$FRAMEWORK" "$REPO/tests/lib/identity.sh" "$F11/tests/lib/" && git init -q "$F11" \
  && git -C "$F11" commit -q --allow-empty -m base && git -C "$F11" checkout -qb wt/f11
f11() { printf '#!/bin/bash\n. "$(dirname "$0")/lib/assert.sh"\nsection s\nok r\nR="$(cd "$(dirname "$0")/.." && pwd)"\n%s\nfinish\n' "$2" > "$F11/tests/p-$1.test.sh"
  (cd "$F11" && bash "tests/p-$1.test.sh" 2>&1; echo "rc=$?") | grep -E '^(FAIL|rc=)' | tr '\n' '|'; }
F11_OWN='n=own; GIT_AUTHOR_NAME=$n GIT_AUTHOR_EMAIL=$e GIT_COMMITTER_NAME=$n GIT_COMMITTER_EMAIL=$e git -C "$R" commit -q --allow-empty -m own'  # fails-when: the commit's identity is the subject
F11_OUT="$(f11 clean :)$(f11 own "e=own@localhost; $F11_OWN")$(f11 commit 'git -C "$R" commit -q --allow-empty -m leaked')"
F11_C="$(git -C "$F11" rev-parse --short=12 HEAD)"; F11_OUT="$F11_OUT$(f11 res "e=r@example.com; $F11_OWN")"; F11_R="$(git -C "$F11" rev-parse --short=12 HEAD)"
F11_OUT="$F11_OUT$(f11 leak 'git -C "${R:?}" config user.name planted')"  # fails-when: the checkout's own config is the subject
I="$GIT_AUTHOR_NAME <$GIT_AUTHOR_EMAIL>"; F="FAIL: identity: refused — commit"
expect_eq "11: none and an ordinary commit pass; the test identity's, a reserved address and a config write are red, named" \
  "rc=0|rc=0|$F $F11_C is by $I, committed by $I|rc=1|$F $F11_R is by own <r@example.com>, committed by own <r@example.com>|rc=1|FAIL: the checkout's own config identity is 'user.name planted', was ''|rc=1|" "$F11_OUT"

section "12: a branch of the checkout made, deleted, rewound or moved by anything but the landing line fails, named; wt/ and the line's moves pass"
# fails-when: finish compares the checked-out commit alone, or passes a forward move by its ancestry.
H="$(git -C "$F11" rev-parse --short=8 HEAD)"; P="$(git -C "$F11" rev-parse --short=8 HEAD~1)"; B="FAIL: the checkout's branch refs/heads/x was"
L='", not the landing line|rc=1|'; U='git -C "$R" update-ref -m'
expect_eq "12: none, wt/ and the line's moves pass; made, rewound, reset forward, deleted each FAIL" \
  "rc=0|$B none, is $H|rc=1|rc=0|$B $H, is $P, moved by \"branch: Reset to HEAD~1${L}rc=0|rc=0|$B $P, is $H, moved by \"branch: Reset to HEAD$L$B $H, is none|rc=1|" \
  "$(f11 no :)$(f11 mk 'git -C "$R" branch x')$(f11 wt 'git -C "$R" branch wt/58-T999')$(f11 back 'git -C "$R" branch -f x HEAD~1')$(f11 line "$U 'line: publish T999' refs/heads/x HEAD")$(f11 reviews "$U 'reviews-part: T999' refs/heads/x HEAD~1")$(f11 fwd 'git -C "$R" branch -f x HEAD')$(f11 rm 'git -C "$R" branch -D x')"

section "SHARED-WORLD: a world is built once and made read-only; each section works in its own clone"
# fails-when: world_clone builds a world per clone, hands out the shared world itself, or leaves it writable.
# The root user passes every write permission check, so the refusal rows cannot hold there.
. "$REPO/tests/lib/worlds.sh"
SW_COUNT="$WORLD_ROOT/sw-builds"
sw_build() {  # <dir> <count file>: one build per line in the count file
  printf 'built\n' >> "$2" && mkdir hooks && printf 'one\n' > hooks/a.txt && ln -s "$1/hooks/a.txt" link \
    && git init -q . && git add . && git -c user.name=sw -c user.email=sw@example.invalid commit -q -m sw
}
SW1="$(world_clone sw sw_build "$SW_COUNT")"; SW2="$(world_clone sw sw_build "$SW_COUNT")"; SW3="$(world_clone sw sw_build "$SW_COUNT")"
SW_MASTER="$(world_shared sw sw_build "$SW_COUNT")"
expect_eq "SHARED-WORLD: three sections' clones and the shared world are four directories" "4" \
  "$(printf '%s\n' "$SW1" "$SW2" "$SW3" "$SW_MASTER" | sort -u | grep -c .)"
expect_eq "SHARED-WORLD: the builder ran once for the three clones and the shared world" "1" "$(grep -c built "$SW_COUNT" | tr -d ' ')"
expect_eq "SHARED-WORLD: a clone holds the built files and its repository's commit" "one|1" \
  "$(cat "$SW1/hooks/a.txt")|$(git -C "$SW1" rev-list --count HEAD)"
expect_eq "SHARED-WORLD: a clone's symlink points inside the clone" "$SW1/hooks/a.txt" "$(readlink "$SW1/link")"
printf 'two\n' > "$SW1/hooks/a.txt"; printf 'only here\n' > "$SW1/new.txt"
expect_eq "SHARED-WORLD: a section may write into its clone" "two|only here" "$(cat "$SW1/hooks/a.txt")|$(cat "$SW1/new.txt")"
expect_eq "SHARED-WORLD: …and the next section's clone does not see the write" "one|no" \
  "$(cat "$SW2/hooks/a.txt")|$([ -e "$SW2/new.txt" ] && echo yes || echo no)"
if [ "$(id -u)" = 0 ]; then
  ok "SHARED-WORLD: the write refusals are not proved as the root user, whom permissions do not stop"
else
  ( printf 'x\n' > "$SW_MASTER/hooks/a.txt" ) 2>/dev/null; SW_R1=$?
  ( : > "$SW_MASTER/new.txt" ) 2>/dev/null; SW_R2=$?
  expect_eq "SHARED-WORLD: a section that writes into the shared world fails: an edit and a new file are both refused" \
    "1|1" "$([ "$SW_R1" -ne 0 ] && echo 1 || echo 0)|$([ "$SW_R2" -ne 0 ] && echo 1 || echo 0)"
  expect_eq "SHARED-WORLD: …and the shared world still holds what the builder wrote" "one|no" \
    "$(cat "$SW_MASTER/hooks/a.txt")|$([ -e "$SW_MASTER/new.txt" ] && echo yes || echo no)"
fi
world_clone sw no_such_builder >/dev/null 2>&1; SW_R3=$?
expect_eq "SHARED-WORLD: a name with no builder function is refused with 2" "2" "$SW_R3"

finish
