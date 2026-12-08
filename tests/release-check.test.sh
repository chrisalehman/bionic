#!/bin/bash
# tests/release-check.test.sh — tests/lib/release-check.sh, the release check, run as a release runs it: in a project
# repository `$P` by a judge tree `$J`, a copy of this checkout's check and of the libraries it loads.
#
#   §LOCALE  the check gives one verdict whatever the caller's locale: run under LC_ALL=C and under
#            LC_ALL=en_US.UTF-8 over an entry and a test file holding non-ASCII text, among it a byte no UTF-8
#            reader can decode, it prints the same lines and exits the same (lc1).
#   §UNREAD  a stated sentence the check could not read is reported unread and the check exits 2; it never reads as a
#            deferral with no stated sentence (un1). `release_deferrals` says the same id is unread, and reads a
#            sentence the entry holds as stated, both sides folded alike (un1e). A second pass of the question that
#            restates a deferral is the one the check and `release_deferrals` read: one deferral, not three (un2).
#
# THE FIXTURE, written once for every section. `$J` holds tests/lib/release-check.sh, lint.sh, name-scan.sh and
# copies.sh, payload/scripts/lib/ and hooks/, copied from this checkout, so the check loads `$J`'s libraries. `$P` holds
# CHANGELOG.md with a 9.9.9 entry, payload/.claude-plugin/plugin.json at 9.9.9, a product script and two test files,
# and a plan naming `release: 9.9.9` whose run's log holds a review proof of the record it names, a rated pass holding
# two S3 on findings, and the deferral of each, with its stated sentence. The entry's Known limits carry both sentences and its landing numbers are
# what the judge's release-note renders. `rc_run <locale> [<env>…]` runs the check in `$P` and keeps its lines in RC_OUT
# and its exit in RC_RC.
# FIXTURE FIDELITY: SYNTHESIZED. What lc1 depends on is pinned in: a byte no UTF-8 reader decodes, in the entry and in a
# test file's comment. macOS awk and sed refuse it under en_US.UTF-8 and read it under C; a well-formed UTF-8 glyph alone
# reads the same under both, so a fixture of glyphs only could never fail lc1. The unread load is a proof_finding_stated
# that returns 2, the exit the real one gives when its fold fails (payload/scripts/lib/proof.sh).
# pins: tests/lib/release-check.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/identity.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"
git_reads_no_machine
unset BIONIC_CHECK_BASE BIONIC_CHECK_RELEASE BIONIC_CHECK_HEAD BIONIC_CHECK_PROJECT

SRC="$BIONIC_SCRIPTS_DIR"
RC_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/release-check-test.XXXXXX")" && RC_ROOT="$(cd "$RC_ROOT" && pwd -P)" \
  || { echo "release-check.test.sh: no scratch directory" >&2; exit 1; }
trap 'chmod -R u+rwX "$RC_ROOT" 2>/dev/null; rm -rf "$RC_ROOT"' EXIT
if git -C "$RC_ROOT" rev-parse --show-toplevel >/dev/null 2>&1; then
  echo "release-check.test.sh: $RC_ROOT lies inside a git checkout — set TMPDIR outside every checkout" >&2; exit 1
fi
J="$RC_ROOT/judge" P="$RC_ROOT/project" RC_LIST="$RC_ROOT/names.list"
RC_PLAN="$P/.bionic/docs/plans/epic-99/wave-99-fixture.plan.md"
RC_REF=record/wave-99-fixture/r.md
RC_V=9.9.9
RC_ON=2026-12-07T00:00:00Z
# A byte no UTF-8 reader can decode: a Latin-1 e-acute, as a file written in another encoding holds it.
RC_L1="$(printf '\351')"
RC_S1="The first limit reads “café” in UTF-8 and caf${RC_L1} in Latin-1 — both stand."
RC_S2='The second limit is plain ASCII.'

# rc_lib <function> <args…> -> the judge's run.sh and proof.sh loaded in `$P`, then the call, under LC_ALL=C as the
# check runs: the reader's fold refuses the Latin-1 byte under a UTF-8 locale.
rc_lib() { ( cd "$P" && LC_ALL=C bash -c '. "$1/run.sh" && . "$1/proof.sh" || exit 9; shift; "$@"' _ "$J/payload/scripts/lib" "$@" ); }
# rc_run <locale> [<env>…] -> the judge's check over `$P` at its HEAD: RC_OUT its lines, stderr among them; RC_RC its exit.
rc_run() {
  local loc="$1"; shift
  RC_OUT="$(cd "$P" && env LC_ALL="$loc" BIONIC_CHECK_PROJECT="$P" BIONIC_CHECK_HEAD=HEAD "$@" \
    bash "$J/tests/lib/release-check.sh" "$RC_LIST" 2>&1)"; RC_RC=$?
}
# rc_rec <record> <finding line>… -> a rated adversarial pass in the readers' grammar, holding those findings
rc_rec() {
  local f="$P/.bionic/docs/$1"; shift
  { printf 'reviewed: %s..%s\nquestion: adversarial\nresult: flag\nscope: whole\nfindings: %s\n' "$(printf 'a%.0s' {1..40})" \
      "$(printf 'b%.0s' {1..40})" "$#"
    printf '%s\n' "$@"; printf '\nwhat the reader found\n'; } > "$f"
}
rc_build() {
  local h0 note
  mkdir -p "$J/tests/lib" "$J/payload/scripts" "$P/payload/.claude-plugin" "$P/bin" "$P/tests" || return 1
  cp "$SRC/tests/lib/release-check.sh" "$SRC/tests/lib/lint.sh" "$SRC/tests/lib/name-scan.sh" "$SRC/tests/lib/copies.sh" \
    "$J/tests/lib/" && cp -R "$SRC/payload/scripts/lib" "$J/payload/scripts/lib" && cp -R "$SRC/hooks" "$J/hooks" || return 1
  : > "$RC_LIST"
  git -C "$P" init -q -b main || return 1
  printf '{ "name": "fixture", "version": "%s" }\n' "$RC_V" > "$P/payload/.claude-plugin/plugin.json"
  printf '#!/bin/bash\n# the product: one line\necho ok\n' > "$P/bin/tool.sh"
  printf '#!/bin/bash\n# a test whose comment says “déjà vu” — non-ASCII\necho ok\n' > "$P/tests/a.sh"
  printf '#!/bin/bash\n# a test written in Latin-1: caf%s\necho ok\n' "$RC_L1" > "$P/tests/b.sh"
  plan_fixture "$RC_PLAN" wave >/dev/null || return 1
  awk -v v="$RC_V" '{ print } /^working-branch: / && !d { print "release: " v; d = 1 }' "$RC_PLAN" > "$RC_PLAN.n" \
    && mv "$RC_PLAN.n" "$RC_PLAN" || return 1
  rc_rec "$RC_REF" 'finding: 1 S3 on bin/tool.sh:2 the first limit' 'finding: 2 S3 on bin/tool.sh:2 the second limit' || return 1
  git -C "$P" add -A && git -C "$P" commit -qm "the fixture" || return 1
  h0="$(git -C "$P" rev-parse HEAD)" || return 1
  rc_lib proof_event "$RC_PLAN" kind=review "head=$h0" "evidence=$RC_REF" question=adversarial reader=fixture result=flag \
    scope=whole \
    && rc_lib proof_finding_event "$RC_PLAN" "ref=$RC_REF#1" severity=S3 reach=on to=deferred "title=the first limit" \
      "stated=$RC_S1" \
    && rc_lib proof_finding_event "$RC_PLAN" "ref=$RC_REF#2" severity=S3 reach=on to=deferred "title=the second limit" \
      "stated=$RC_S2" || return 1
  seal_fixture "$RC_PLAN"
  note="$(cd "$P" && bash "$J/hooks/session-poker.sh" release-note --at "$h0" --on "$RC_ON" "$RC_PLAN" 2>&1)" || {
    printf '%s\n' "$note" | sed 's/^/    | /' >&2; return 1; }
  printf '# Changelog\n\n## %s — 2026-12-07\n\n### The work\n\n- one change\n\n### Known limits\n\n- %s\n- %s\n\n%s\n' \
    "$RC_V" "$RC_S1" "$RC_S2" "$note" > "$P/CHANGELOG.md"
  git -C "$P" add -A && git -C "$P" commit -qm "the entry"
}
require_helpers rc_lib rc_run rc_rec rc_build

setup_section "§FIXTURE: the judge tree and the project the check runs in"
rc_build || { no "the fixture is built" "rc_build failed"; finish; }

section "§LOCALE: the check prints the same lines and exits the same under LC_ALL=C and LC_ALL=en_US.UTF-8"
# fails-when: one count or read the check makes runs in the caller's locale, so a byte the UTF-8 locale cannot decode
# makes that run's lines or exit differ from the C run's.
expect_eq "(lc0) precondition: the caller's other locale exists on this machine" "en_US.UTF-8" \
  "$(locale -a 2>/dev/null | /usr/bin/grep -x 'en_US.UTF-8')"
expect_eq "(lc0b) precondition: the entry's Known limits and a tests/*.sh comment at HEAD hold the Latin-1 byte" "1|1" \
  "$(git -C "$P" show HEAD:CHANGELOG.md | LC_ALL=C /usr/bin/grep -c "^- .*caf$RC_L1")|$(git -C "$P" show HEAD:tests/b.sh \
    | LC_ALL=C /usr/bin/grep -c "^# .*caf$RC_L1")"
rc_run C; LC_C_OUT="$RC_OUT" LC_C_RC="$RC_RC"
expect_eq "(lc0c) the C run passes, rc 0, carrying both stated sentences" "0|1" \
  "$LC_C_RC|$(printf '%s\n' "$LC_C_OUT" | /usr/bin/grep -c "^known-limits: $RC_V carries the 2 deferred sentences of ")"
[ "$LC_C_RC" = 0 ] || printf '%s\n' "$LC_C_OUT" | sed 's/^/    | /'
rc_run en_US.UTF-8; LC_U_OUT="$RC_OUT" LC_U_RC="$RC_RC"
expect_eq "(lc1) same lines, same exit" "$LC_C_OUT
rc=$LC_C_RC" "$LC_U_OUT
rc=$LC_U_RC"

section "§UNREAD: a stated sentence the check could not read is unread, rc 2, never unstated"
# fails-when: lim_check drops proof_finding_stated's exit, so an unread load reads as a deferral with no stated
# sentence; or release_deferrals skips the unread id in silence.
# The judge's proof.sh gains, appended, a proof_finding_stated that cannot read #2 and reads #1's sentence.
cp "$J/payload/scripts/lib/proof.sh" "$RC_ROOT/proof.sh.real"
cat >> "$J/payload/scripts/lib/proof.sh" <<UNREAD_STUB
proof_finding_stated() { case "\$2" in *'#2') return 2 ;; esac; printf '%s\n' '$RC_S1'; }
UNREAD_STUB
expect_eq "(un0) precondition: the standing findings read both deferrals" "$RC_REF#1 defer|$RC_REF#2 defer" \
  "$(rc_lib proof_findings_standing "$RC_PLAN" | awk '{ printf "%s%s %s", s, $1, $4; s = "|" }')"
rc_run C
expect_eq "(un1) could not read the stated sentence of r#2, rc 2" \
  "2|release-check: $RC_V could not read the stated sentence of $RC_REF#2 (the run's kept state is unread)" \
  "$RC_RC|$(printf '%s\n' "$RC_OUT" | /usr/bin/grep -F 'could not read the stated sentence')"
expect_absent "(un1b) …and no line says it has no stated sentence" "with no stated sentence" "$RC_OUT"
expect_absent "(un1c) …nor that the plan carries its deferred sentences" "deferred sentences of" "$RC_OUT"
# rc_deferrals -> release_deferrals of the judge's hooks over `$RC_PLAN` and `$P`'s CHANGELOG.md, its lines and stderr,
# under LC_ALL=C as rc_lib.
rc_deferrals() {
  ( cd "$P" && LC_ALL=C bash -c '
    set +u; . "$1/loader.sh" && . "$1/run.sh" && . "$1/proof.sh" && . "$1/said.sh" || exit 9
    say() { printf "%s\n" "$1"; }; clean() { printf "%s" "$1"; }
    . "$2/poker/proof.sh" || exit 9
    release_deferrals "$3" "$4"' _ "$J/payload/scripts/lib" "$J/hooks" "$RC_PLAN" "$P/CHANGELOG.md" 2>&1 )
}
UN_DEF="$(rc_deferrals)"
expect_eq "(un1d) release_deferrals answers both deferrals, and #2 is unread" \
  "2|release-check — deferral $RC_REF#2: unread" \
  "$(printf '%s\n' "$UN_DEF" | /usr/bin/grep -c '^release-check — deferral ')|$(printf '%s\n' "$UN_DEF" \
    | /usr/bin/grep -F "deferral $RC_REF#2:")"
mv "$RC_ROOT/proof.sh.real" "$J/payload/scripts/lib/proof.sh"
# fails-when: release_deferrals folds the changelog and not the sentence, so the Latin-1 sentence the entry holds reads
# unstated.
expect_eq "(un1e) with the real reader, both deferrals read stated, the one holding the Latin-1 byte among them" \
  "release-check — deferral $RC_REF#1: stated|release-check — deferral $RC_REF#2: stated" "$(rc_deferrals | paste -sd'|' -)"
# A second pass of adversarial restates the first deferral and drops the second. It is built on a copy of the project,
# so the sections after this one read the fixture as built.
# fails-when: the check or release_deferrals reads every deferral the run ever made rather than the newest pass's.
UN_P="$P" UN_PLAN="$RC_PLAN"
cp -R "$P" "$RC_ROOT/project-2" && P="$RC_ROOT/project-2" && RC_PLAN="$P/${UN_PLAN#"$UN_P"/}"
rc_rec "${RC_REF%.md}-2.md" 'finding: 1 S3 on bin/tool.sh:2 the first limit, restated'
rc_lib proof_event "$RC_PLAN" kind=review "head=$(git -C "$P" rev-parse HEAD)" "evidence=${RC_REF%.md}-2.md" question=adversarial \
  reader=fixture result=flag scope=whole \
  && rc_lib proof_finding_event "$RC_PLAN" "ref=${RC_REF%.md}-2.md#1" severity=S3 reach=on to=deferred \
    "title=the first limit, restated" "stated=$RC_S1" && seal_fixture "$RC_PLAN"
expect_eq "(un2-pre) precondition: the standing findings read the second pass's one deferral" "${RC_REF%.md}-2.md#1 defer" \
  "$(rc_lib proof_findings_standing "$RC_PLAN" | awk '{ printf "%s%s %s", s, $1, $4; s = "|" }')"
rc_run C
expect_eq "(un2) the check names one deferral, not three, and passes" "0|known-limits: $RC_V carries the 1 deferred sentences of $RC_PLAN" \
  "$RC_RC|$(printf '%s\n' "$RC_OUT" | /usr/bin/grep '^known-limits: ')"
expect_eq "(un2b) …and release_deferrals answers that one deferral, stated" "release-check — deferral ${RC_REF%.md}-2.md#1: stated" \
  "$(rc_deferrals | paste -sd'|' -)"
P="$UN_P" RC_PLAN="$UN_PLAN"

finish
