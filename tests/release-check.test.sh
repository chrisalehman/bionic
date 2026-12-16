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
#   §LANDING the check renders the entry's landing numbers with the head's own release-note verb, not the judge's: an entry
#            the head rendered is held (ln1); a head holding no verb is refused, rc 2 (ln2); a run leaves no scratch tree under its TMPDIR (ln3).
#   §COUNTS  the block's line of the run's counts is the head's render from the record and names no size (cn0, cn0b); the
#            check holds it (cn1) and refuses an entry stating a count the record does not, by its field (cn2).
#   §TWICE   a row that landed after the numbers and again at the commit pasting them is named once, at the landing
#            the numbers miss (tw1): the check reads every landing of a row, not its newest.
#   §FIGURES a figure the entry states twice is held to its other statement: an id the opening names as a limit not met
#            or carried that Known limits omit (fg1), a size count tests/lib/size.ceiling (fg2) or the entry (fg2b) states
#            at a head that differs from `--count` there, and a command's stated ceiling that differs from SC_CEILING's
#            (fg3) are each refused, rc 1; an entry where all three agree passes with one `figures:` line (fg4); a
#            head that is no commit here is not held, with one line (fg5).
#   §COPIES  a refused copy opens its approval's ask on the bound run, once (cp1).
#   §BASE    release_base: the nearest tag merged into the branch, read in one git start (RB-1) or tag by tag (RB-2).
#   §WORDS   a usage, a flag or a parse with a place for the person's words is refused, each form planted on a copy
#            of the tree under test, which passes (wd1-wd5); the full check runs the search (wd0).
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
# rc_verb <tree> <body> -> <tree>'s hooks/session-poker.sh, whose release-note prints the entry's block around <body>.
rc_verb() {
  mkdir -p "$1/hooks" && printf '%s\n' "$2" > "$1/hooks/landing.body" && printf '%s\n' '#!/bin/bash' \
    'printf "### The landing numbers\n\n\`landing-report --rows\` at %s on %s:\n\n\`\`\`\n%s\n\`\`\`\n" "$3" "$5" "$(cat "${0%/*}/landing.body")"' \
    > "$1/hooks/session-poker.sh"
}
rc_build() {
  local h0 note
  mkdir -p "$J/tests/lib" "$J/payload/scripts" "$P/payload/.claude-plugin" "$P/bin" "$P/tests" || return 1
  cp "$SRC/tests/lib/release-check.sh" "$SRC/tests/lib/lint.sh" "$SRC/tests/lib/name-scan.sh" "$SRC/tests/lib/copies.sh" \
    "$J/tests/lib/" && cp -R "$SRC/payload/scripts/lib" "$J/payload/scripts/lib" && cp -R "$SRC/hooks" "$J/hooks" \
    && echo copies=0 > "$J/payload/scripts/one-reader-check.sh" || return 1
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
  # Under LC_ALL=C, as the check renders it: under UTF-8 the reader cannot load the Latin-1 byte.
  note="$(cd "$P" && LC_ALL=C bash "$J/hooks/session-poker.sh" release-note --at "$h0" --on "$RC_ON" "$RC_PLAN" 2>&1)" \
    && [ -n "${note##*could not tell*}" ] || { printf '%s\n' "$note" | sed 's/^/    | /' >&2; return 1; }
  rc_verb "$P" "$(printf '%s\n' "$note" | LC_ALL=C awk '/^```/ { if (f) exit; f = 1; next } f')" || return 1
  printf '# Changelog\n\n## %s — 2026-12-07\n\n### The work\n\n- one change\n\n### Known limits\n\n- %s\n- %s\n\n%s\n' \
    "$RC_V" "$RC_S1" "$RC_S2" "$note" > "$P/CHANGELOG.md"
  git -C "$P" add -A && git -C "$P" commit -qm "the entry"
}
require_helpers rc_lib rc_run rc_rec rc_verb rc_build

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

section "§LANDING: check 4 renders the entry's block with the head's own verb, not the judge's"
# fails-when: nums_check renders with the judge's verb, so an entry the head's verb rendered is refused against it.
LN_P="$P" LN_PLAN="$RC_PLAN" LN_J="$J"
cp -R "$P" "$RC_ROOT/project-4" && P="$RC_ROOT/project-4" && RC_PLAN="$P/${LN_PLAN#"$LN_P"/}"
cp -R "$J" "$RC_ROOT/judge-2" && J="$RC_ROOT/judge-2"
LN_AT="$(git -C "$P" rev-parse HEAD~1)"
rc_verb "$P" width=3 && rc_verb "$J" width=2
mkdir -p "$P/agents-src" "$J/agents-src" "$P/payload/scripts" "$RC_ROOT/scratch" && echo : > "$P/payload/scripts/keep" \
  && echo 'exit 0' | tee "$P/agents-src/render.sh" > "$J/agents-src/render.sh"
{ LC_ALL=C awk '/^### The landing numbers/ { exit } 1' "$P/CHANGELOG.md"; bash "$P/hooks/session-poker.sh" release-note --at "$LN_AT" --on "$RC_ON" x; } \
  > "$P/CHANGELOG.new" && mv "$P/CHANGELOG.new" "$P/CHANGELOG.md" && git -C "$P" add -A && git -C "$P" commit -qm "the head's own verb"
rc_run C
expect_eq "(ln1) landing-numbers holds" "landing-numbers: $RC_V agrees with the landing report at ${LN_AT:0:12}" \
  "$(printf '%s\n' "$RC_OUT" | /usr/bin/grep '^landing-numbers: ')"
# fails-when: a check holds its head tree in a variable its exit trap cannot read, so the tree stays under TMPDIR.
rc_run C TMPDIR="$RC_ROOT/scratch"
expect_eq "(ln3) the copy, render and numbers checks ran over the head's tree and left nothing under TMPDIR" "3|" \
  "$(printf '%s\n' "$RC_OUT" | /usr/bin/grep -c '^one-reader: \|^render: every generated\|^landing-numbers: ')|$(ls -A "$RC_ROOT/scratch")"
git -C "$P" rm -q hooks/session-poker.sh && git -C "$P" commit -qm "no verb"
rc_run C
expect_eq "(ln2) a head holding no release-note verb is refused, rc 2" \
  "2|release-check: refused — the head ${LN_AT:0:12} holds no release-note verb (hooks/session-poker.sh)" \
  "$RC_RC|$(printf '%s\n' "$RC_OUT" | /usr/bin/grep -F 'holds no release-note verb')"
P="$LN_P" RC_PLAN="$LN_PLAN" J="$LN_J"

section "§COUNTS: the entry's line of the run's counts is drawn from the record, and a count that differs is refused"
# fails-when: release-note prints no line of the run's counts, or one with a size of code no setting asked for; check 4
# skips the line, so an entry stating 14 tasks added where the record holds none passes.
CN_P="$P" CN_PLAN="$RC_PLAN"
cp -R "$P" "$RC_ROOT/project-5" && P="$RC_ROOT/project-5" && RC_PLAN="$P/${CN_PLAN#"$CN_P"/}"
rm -rf "$P/hooks" && cp -R "$J/hooks" "$P/hooks" && mkdir -p "$P/payload/scripts" && cp -R "$J/payload/scripts/lib" "$P/payload/scripts/lib" \
  && git -C "$P" add -A && git -C "$P" commit -qm "the head's own verb, whole"
CN_AT="$(git -C "$P" rev-parse HEAD)" CN_ROWS="$(/usr/bin/grep -c '^| T[0-9]' "$RC_PLAN" | tr -d ' ')"
cn_entry() {  # <sed edit of the counts line> -> the entry's block as the head's verb renders it, the edit made, committed
  { LC_ALL=C awk '/^### The landing numbers/ { exit } 1' "$P/CHANGELOG.md"
    ( cd "$P" && LC_ALL=C bash hooks/session-poker.sh release-note --at "$CN_AT" --on "$RC_ON" "$RC_PLAN" ) | sed "/^run: /$1"; } \
    > "$P/CHANGELOG.new" && mv "$P/CHANGELOG.new" "$P/CHANGELOG.md" && git -C "$P" commit -qam "the entry's numbers"
}
cn_entry 's/x/x/'
CN_LINE="$(git -C "$P" show HEAD:CHANGELOG.md | /usr/bin/grep '^run: ')"
expect_regex "(cn0) AC-25.1 the block holds one line of the run's counts, its tasks the plan's rows and none added" \
  "^run: tasks=$CN_ROWS landed=0 planned=$CN_ROWS added=0 · full-runs=0 · criteria=[0-9]+ met=[0-9]+ waived=0 · calls=0\$" "$CN_LINE"
expect_absent "(cn0b) AC-25.3 …and states no size of code" "size" "$CN_LINE"
rc_run C
expect_eq "(cn1) the check holds the line to the head's render" \
  "landing-numbers: $RC_V agrees with the landing report at ${CN_AT:0:12}" "$(printf '%s\n' "$RC_OUT" | /usr/bin/grep '^landing-numbers: ')"
git -C "$P" reset -q --hard HEAD~1 && cn_entry 's/ added=0 / added=14 /'
rc_run C
expect_eq "(cn2) AC-25.2 an entry stating 14 tasks added where the record holds none is refused by its field, rc 1" \
  "1|release-check: the landing numbers of $RC_V say added=14 where the landing report at ${CN_AT:0:12} says added=0" \
  "$RC_RC|$(printf '%s\n' "$RC_OUT" | /usr/bin/grep '^release-check: the landing numbers ')"
P="$CN_P" RC_PLAN="$CN_PLAN"

section "§TWICE: a row that landed twice, the numbers pasted between its landings, is named at the landing they miss"
# fails-when: the check reads a row's newest landing alone, so the landing the numbers miss is never read.
TW_P="$P" TW_PLAN="$RC_PLAN"
cp -R "$P" "$RC_ROOT/project-5" && P="$RC_ROOT/project-5" && RC_PLAN="$P/${TW_PLAN#"$TW_P"/}"
TW_AT="$(git -C "$P" rev-parse HEAD)"
rc_verb "$P" width=3 && echo 'tw() { :; }' > "$P/bin/tw.sh" && git -C "$P" add -A && git -C "$P" commit -qm "T5 lands first"
TW_C1="$(git -C "$P" rev-parse HEAD)"
{ LC_ALL=C awk '/^### The landing numbers/ { exit } 1' "$P/CHANGELOG.md"; bash "$P/hooks/session-poker.sh" release-note --at "$TW_AT" --on "$RC_ON" x; } \
  > "$P/CHANGELOG.new" && mv "$P/CHANGELOG.new" "$P/CHANGELOG.md" && git -C "$P" add -A && git -C "$P" commit -qm "T5 lands again, pasting the numbers"
TW_C2="$(git -C "$P" rev-parse HEAD)"
RUN_LOG="$(run_log "$RC_PLAN")" bash -c '. "$1/log.sh" && log_append published row=T5 "commit=$2" kind=queue && log_append published row=T5 "commit=$3" kind=queue' \
  _ "$J/payload/scripts/lib" "$TW_C1" "$TW_C2" && seal_fixture "$RC_PLAN"
expect_eq "(tw0) precondition: the log holds both of T5's landings, the second at the commit that pasted the numbers" \
  "2|1 0" "$(/usr/bin/grep -c '^run/v1|ev=published|row=T5|' "$(run_log "$RC_PLAN")")|$(git -C "$P" show "$TW_C2:CHANGELOG.md" | /usr/bin/grep -c "at $TW_AT on ") $(git -C "$P" show "$TW_C1:CHANGELOG.md" | /usr/bin/grep -c "at $TW_AT on ")"
rc_run C
expect_eq "(tw1) the check names T5 once, at its first landing, which the numbers miss, and refuses" \
  "1|release-check: the landing numbers of $RC_V are at ${TW_AT:0:12}, and T5 landed after them at ${TW_C1:0:12}; render them again with release-note" \
  "$RC_RC|$(printf '%s\n' "$RC_OUT" | /usr/bin/grep -F 'landed after them')"
P="$TW_P" RC_PLAN="$TW_PLAN"

section "§FIGURES: a limit, a size count or a command ceiling stated twice is held to its other statement"
# fails-when: the opening (fg1), size.ceiling (fg2), the entry's counts (fg2b) or SC_CEILING (fg3) is left unread; a
# matching entry fails (fg4).
FG_P="$P" FG_PLAN="$RC_PLAN"
cp -R "$P" "$RC_ROOT/project-3" && P="$RC_ROOT/project-3" && RC_PLAN="$P/${FG_PLAN#"$FG_P"/}"
mkdir -p "$P/payload/scripts/lib" "$P/tests/lib"
printf 'SC_CEILING="tick=483 close=1011"\n' > "$P/payload/scripts/lib/ceilings.sh"
git -C "$P" add -A && git -C "$P" commit -qm "the ceilings"
FG_AT="$(git -C "$P" rev-parse --short=12 HEAD)" FG_CL="$(cat "$P/CHANGELOG.md")"
FG_N="$(cd "$P" && bash "$J/tests/lib/release-check.sh" --count "$FG_AT")"
expect_true "(fg0) precondition: --count gives five numbers at the stated head: $FG_N" \
  test -n "$(printf '%s\n' "$FG_N" | /usr/bin/grep -xE '[0-9]+ [0-9]+ [0-9]+ [0-9]+ [0-9]+')"
FG_T="${FG_N%% *}"
# fg_run <opening> <Known limits line> <size.ceiling text> -> the check over them committed: FG_OUT its figures lines, RC_RC.
fg_run() {
  printf '%s\n' "$FG_CL" | FG_O="$1" FG_K="$2" LC_ALL=C awk '
    { print } /^## / { print ""; print ENVIRON["FG_O"] } /^### Known limits/ { print ""; print ENVIRON["FG_K"] }' \
    > "$P/CHANGELOG.md"
  printf '%s\n' "$3" > "$P/tests/lib/size.ceiling"
  git -C "$P" add -A && git -C "$P" commit -qm "the entry, restated" || return 1
  rc_run C
  FG_OUT="$(printf '%s\n' "$RC_OUT" | /usr/bin/grep -E '^figures: |^release-check: .*(Known limits omit|--count says|SC_CEILING says)' \
    | paste -sd'|' -)"
}
# fg_open <group> <ceiling> -> an opening stating a limit, the group at FG_AT and close's ceiling.
fg_open() {
  printf '%s\n' "AC-9.9 is not met, the work to meet it carried (D9). The design follows D7. The close command starts 1,000" \
    "programs against its ceiling of $2. The sizes are \`$1\` at \`$FG_AT\`."
}
FG_OK_O="$(fg_open "$FG_N" 1,011)"
FG_OK_K='- AC-9.9 is not met, on the ruling D9.'
FG_OK_S="tests v9.9.9 $FG_T # at $FG_AT
comment v9.9.9 1 # counted by hand"
fg_run "This release ships one change. AC-9.9 is not met, the work carried." "- Nothing more." "$FG_OK_S"
expect_eq "(fg1) release-check: the opening states AC-9.9; Known limits omit it, rc 1" \
  "1|release-check: the opening states AC-9.9; Known limits omit it" "$RC_RC|$FG_OUT"
fg_run "$FG_OK_O" "$FG_OK_K" "tests v9.9.9 $((FG_T + 1)) # at $FG_AT"
expect_eq "(fg2) release-check: tests/lib/size.ceiling states tests $((FG_T + 1)); --count says $FG_T, rc 1" \
  "1|release-check: tests/lib/size.ceiling states tests $((FG_T + 1)); --count says $FG_T" "$RC_RC|$FG_OUT"
fg_run "$(fg_open "$((FG_T + 1)) ${FG_N#* }" 1,011)" "$FG_OK_K" "$FG_OK_S"
expect_eq "(fg2b) the entry's group one over is refused, rc 1" \
  "1|release-check: the entry states count $((FG_T + 1)) ${FG_N#* }; --count says $FG_N" "$RC_RC|$FG_OUT"
fg_run "$(fg_open "$FG_N" 1,012)" "$FG_OK_K" "$FG_OK_S"
expect_eq "(fg3) close's ceiling stated one over is refused, rc 1" \
  "1|release-check: the entry states close 1012; SC_CEILING says 1011" "$RC_RC|$FG_OUT"
fg_run "$FG_OK_O" "$FG_OK_K" "$FG_OK_S"
expect_eq "(fg4) all agree, a line naming no head and a sentence stating no limit unread, rc 0" \
  "0|figures: 2 limits, 2 counts, 1 ceilings agree" "$RC_RC|$FG_OUT"
# fails-when: a head the repository lacks is refused, as in a fixture copying a real entry, or passes unsaid.
fg_run "$FG_OK_O" "$FG_OK_K" "$FG_OK_S
tools v9.9.9 1 # at 0123456789ab"
expect_eq "(fg5) a head that is no commit here is not held, rc 0" \
  "0|figures: 0123456789ab is no commit here, so the counts tests/lib/size.ceiling states at it are not held|figures: 2 limits, 2 counts, 1 ceilings agree" \
  "$RC_RC|$FG_OUT"
P="$FG_P" RC_PLAN="$FG_PLAN"

section "§COPIES: a copy the check refuses names the one home and the command that puts it to the person, and opens no ask"
# fails-when: the check opens an ask for a copy's approval, or its line names no command that puts the copy to the person.
CP_B="$(git -C "$P" rev-parse HEAD)"; for f in 1 2; do seq -f 'echo copy%g' 6 > "$P/bin/c$f.sh"; done; git -C "$P" add bin && git -C "$P" commit -qm c
cp_asks() { /usr/bin/grep -cF "|key=approve:copy:" "$(plan_fixture_log "$RC_PLAN")"; }
cp_run() { CP_O="$(cd "$P" && env -u CLAUDE_CODE_SESSION_ID BIONIC_CHECK_PROJECT="$P" "$@" bash "$J/tests/lib/copies.sh" "$CP_B" HEAD)"
  CP_N="$CP_N|$?|$(cp_asks)|$(/usr/bin/grep -cE 'call the one home.*session-poker\.sh approve copy:[0-9a-f]+ asks them' <<< "$CP_O")"; }
CP_N=; cp_run; mkdir -p "$P/.bionic/tmp" && echo "plan=$RC_PLAN" > "$P/.bionic/tmp/engaged-s.state"; cp_run CLAUDE_CODE_SESSION_ID=s
expect_eq "(cp1) unbound or bound, the refusal (rc 1) names the command and opens no ask" "|1|0|1|1|0|1" "$CP_N"
CP_ID="$(sed -n 's/.*(\(copy:[0-9a-f]*\)).*/\1/p' <<< "$CP_O" | head -1)"
CP_A="$(cd "$P" && CLAUDE_CODE_SESSION_ID=s bash "$SRC/hooks/session-poker.sh" approve "$CP_ID" 2>&1)"; CP_RC=$?
expect_eq "(cp2) the command it names, with no ask open, asks it (exit 0) and opens approve:$CP_ID, the extractor cp1 read" "0|1|1" \
  "$CP_RC|$(/usr/bin/grep -c "asked: nothing is recorded, and the ask approve:$CP_ID is open" <<< "$CP_A")|$(cp_asks)"
[ "$CP_RC" = 0 ] || printf '      approve said: %s\n' "$CP_A"

section "§BASE: the release base is the nearest tag merged into the branch"
# fails-when: the release base walks the tags one git start each, or a git without the ahead-behind atom finds another base.
RBR="$RC_ROOT/rb"; mkdir -p "$RBR/bin" "$RBR/r/docs/plans/x"; git -C "$RBR/r" init -q -b main
rbc() { git -C "$RBR/r" commit -q --allow-empty -m "$1"; }
rbc a; git -C "$RBR/r" tag v1; rbc b; git -C "$RBR/r" tag -a v2 -m v2; rbc c
git -C "$RBR/r" tag v3; git -C "$RBR/r" checkout -q -b side; rbc d; git -C "$RBR/r" tag v9; git -C "$RBR/r" checkout -q main
printf -- '---\nintegration-branch: main\n---\n# w\n' > "$RBR/r/docs/plans/x/w.plan.md"
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >> "%s/calls"\ncase "$*" in *ahead-behind*) [ -z "${RB_OLD:-}" ] || exit 128 ;; esac\nexec "%s" "$@"\n' \
  "$RBR" "$(command -v git)" > "$RBR/bin/git"; chmod +x "$RBR/bin/git"
rb() {  # [old] -> the release base at the main tip and from where, then how many git starts walked the tags
  : > "$RBR/calls"; ( PATH="$RBR/bin:$PATH"; export RB_OLD="${1:-}"; . "$SRC/payload/scripts/lib/worktree.sh" \
    && release_base "$RBR/r/docs/plans/x/w.plan.md" "$RBR/r" "$(git -C "$RBR/r" rev-parse main)" && printf '%s|%s' "$RB_BASE" "$RB_FROM" ) 2>/dev/null
  printf '|%s' "$(/usr/bin/grep -cE '^-C .* (for-each-ref|tag --merged|rev-parse --verify|merge-base|rev-list --count)' "$RBR/calls")"; }
RBV="$(git -C "$RBR/r" rev-parse 'v2^{commit}')"
expect_eq "RB-1 the nearest tag merged into the branch, the head's own and a side branch's left out, read in one git start" "$RBV|tag v2 on main|1" "$(rb)"
expect_eq "RB-2 a git without the ahead-behind atom walks each tag and finds the same base" "$RBV|tag v2 on main|yes" \
  "$(rb old | awk -F'|' '{ print $1 "|" $2 "|" ($3 > 3 ? "yes" : $3) }')"

section "§WORDS: a usage, a flag or a parse with a place for the person's words is refused; the tree under test holds none"
# fails-when: the search misses a quoted placeholder for their words, a flag taking them or a parse of one, = form
# included; or it refuses the tree under test, whose verbs take no words; or the full check runs no search.
rc_run C
expect_eq "(wd0) the full check runs the search: one words: line" "1" "$(/usr/bin/grep -c '^words: ' <<< "$RC_OUT")"
WD="$RC_ROOT/words"; mkdir -p "$WD/payload" && git -C "$WD" init -q -b main && cp -R "$SRC/hooks" "$WD/hooks" \
  && cp -R "$SRC/payload/scripts" "$WD/payload/scripts" && git -C "$WD" add -A && git -C "$WD" commit -qm tree
wd_run() { WD_OUT="$(cd "$WD" && bash "$J/tests/lib/release-check.sh" --words HEAD 2>&1)"; WD_RC=$?; }
wd_says() { /usr/bin/grep -c "^release-check: $1 has a place for the person's words" <<< "$WD_OUT"; }
wd_run
expect_eq "(wd1) the tree under test passes (rc 0): one words: line, no line refused" "0|1|0" \
  "$WD_RC|$(/usr/bin/grep -c '^words: ' <<< "$WD_OUT")|$(/usr/bin/grep -c "place for the person's words" <<< "$WD_OUT")"
# wd_plant <case> <file> <line> -> the line appended to <file> in a commit of its own, the search run, the commit undone.
wd_plant() {
  printf '%s\n' "$3" >> "$WD/$2" && git -C "$WD" commit -qam plant
  local n; n="$(wc -l < "$WD/$2" | tr -d ' ')"; wd_run
  expect_eq "($1) refused (rc 1), naming $2:<line>" "1|1" "$WD_RC|$(wd_says "$2:$n")"
  git -C "$WD" reset -q --hard HEAD~1
}
wd_plant wd2 hooks/session-poker.sh "  die \"  bash \${HOOK_DIR}/session-poker.sh end '<their words>'   end the run on their word\""
wd_plant wd3 payload/scripts/spawn-worktree.sh 'echo "usage: land <tree> --said <text>"'
wd_plant wd4 hooks/poker/proof.sh '      --reply) AP_REPLY="$2"; shift 2 ;;'
wd_plant wd5 payload/scripts/lib/line.sh '    --words=*) LINE_SAID="${1#*=}" ;;'

finish
