# tests/lib/assert.sh — THE TEST FRAMEWORK. Sections, assertions, counters, the
# helper-presence derivation, and the tally.
#     . "$(dirname "$0")/lib/resolve-roots.sh"
#     . "$(dirname "$0")/lib/assert.sh"      # from tests/*.test.sh
# It owns section, setup_section, ok, no, advise, the thirteen generic expect_* assertions, expect_late, expect_seconds, anchor, log_untag, require_helpers and
# finish; each one's usage is the comment above its definition. This file is the one definition of PASS/FAIL/TOTAL. It does not
# DEFER: a suite that shadows them, or does not adopt this file, is refused (the adoption wall, below).
#
# The argument order is `<label> <expected> <actual>` throughout: expected first for eq/ne/status, needle before haystack for
# contains/absent, pattern before subject for match/no_match. expect_contains / expect_absent take a literal substring by a quoted
# `case` glob (`grep -F` reads a newline in the needle as alternation); expect_match takes a glob and must match the whole value;
# expect_regex takes an unanchored ERE, matched through a herestring because a `grep -q` pipeline exits 141 under pipefail on a large
# producer. expect_absent_ug pins /usr/bin/grep because the shell `grep` here skips hidden directories.
#
# THE ANCHOR is the precondition of a mutation: when the line a mutant strips or rewrites is reworded or moved, the mutant is
# byte-identical to the shipped file and its row goes green. The anchor reports and does not abort; `<count>` is exact; the default is
# fixed-string, `-E` takes the mutation's own ERE. The shaped forms are read by payload/scripts/lib/anchors.sh without running
# anything, so the landing's ready confirms each on its candidate (`MOVED <suite>:<line>`); <file> is relative to the root, and file
# and text are literals in the source:
#   anchor file   <file> <text> [<new> <dest>]       <text> on exactly one line; writes <dest>, that text made <new>
#   anchor insert <file> <text> [<line> <dest>]      exactly one line begins with <text>; writes <dest>, <line> inserted before it
#   anchor fn     <file> <text> <function> [<new>]   <text> on one line of the function's body, in the source and in `declare -f`;
#                                                    sets ANCHOR_SED to the sed that makes it <new>
# A shaped call runs in this shell, once per declaration (not in a command substitution, a loop, or under an `if` on the machine).
#
# `advise` prints `ADVISORY: within|exceeded <label> …`; it moves no counter and is no assertion, so an advisory-only section still
# trips `finish`'s empty-section rule. At load the framework scans the suite's own source ($0) for call tokens matching
# `ok|no|advise|expect_[a-z_]+|anchor` in command position and exits 1 naming any name that neither this file nor the suite defines,
# since an undefined helper under `set -uo pipefail` is a silent `command not found`; `require_helpers a b c` names the rest.

PASS=0
FAIL=0
TOTAL=0

# The advisory tally is kept apart from the three above: an advisory row is not a result, so it is never addable to one.
_TF_ADVISORIES=0
_TF_ADVISORIES_EXCEEDED=0

# This file's own path, absolute: `_tf_owned_names` reads the ownership list out of it at call time, from callers in their own cwd.
_TF_LIB="${BASH_SOURCE[0]:-$0}"
case "$_TF_LIB" in
  /*) ;;
  *)  _TF_LIB="$(cd "$(dirname "$_TF_LIB")" 2>/dev/null && pwd)/$(basename "$_TF_LIB")" ;;
esac

# finish fails a suite that changes its checkout's identity config or commits there as the test identity.
[ ! -f "${_TF_LIB%/*}/identity.sh" ] || . "${_TF_LIB%/*}/identity.sh"
_tf_id() { git -C "${_TF_LIB%/*}" "$@" 2>/dev/null || true; }
_TF_ID_WAS="$(_tf_id config --local --get-regexp '^user\.')"; _TF_HEAD_WAS="$(_tf_id rev-parse -q --verify HEAD)"
_TF_REFS_WAS="$(_tf_id for-each-ref --format='%(refname) %(objectname)' refs/heads)"
_tf_at() { case "$1" in *$'\n'"$2 "*) _TF_AT="${1#*$'\n'"$2 "}"; _TF_AT="${_TF_AT%%$'\n'*}" ;; *) _TF_AT=none ;; esac; }
# The reflog words of the landing line's moves; a branch only they moved during a suite passes.
_tf_line_move() { case "$1" in 'line: publish '*|'reviews-part: '*|'known-limits-part: '*|'close-out: reviews'*) ;; *) return 1 ;; esac; }
# Why the move of <ref> from <was> to <is> is not the line's alone, read from the reflog entries above <was>; nothing when it is.
_tf_by() {
  local c s at="" by=""
  while IFS=$'\t' read -r c s; do
    if [ "$c" = "$2" ]; then [ -n "$by$at" ] || by=", and its reflog holds no entry at ${3:0:8}"; printf '%s' "$by"; return; fi
    [ "$c" != "$3" ] || at=1
    _tf_line_move "$s" || by=", moved by \"$s\", not the landing line"
  done <<< "$(_tf_id log -g --format='%H%x09%gs' "$1")"
  printf ', and its reflog holds no entry at %s' "${2:0:8}"
}
# A FAIL per branch made, deleted or moved by anything but the landing line; rows make and drop wt/ ones as they land.
_tf_refs() {
  local now ref h w p="" was=$'\n'"$_TF_REFS_WAS"$'\n'
  now=$'\n'"$(_tf_id for-each-ref --format='%(refname) %(objectname)' refs/heads)"$'\n'
  while read -r ref h; do
    [ "$ref" != - ] || { p=1; continue; }
    case "$ref" in ''|refs/heads/wt/*) continue ;; esac
    _tf_at "$was" "$ref"; [ -z "$p" ] || [ "$_TF_AT" = none ] || continue
    h="$_TF_AT"; _tf_at "$now" "$ref"
    [ "$h" != "$_TF_AT" ] || continue
    w=""; [ "$h" = none ] || [ "$_TF_AT" = none ] || { w="$(_tf_by "$ref" "$h" "$_TF_AT")"; [ -n "$w" ] || continue; }
    no "the checkout's branch $ref was ${h:0:8}, is ${_TF_AT:0:8}$w"
  done <<< "$_TF_REFS_WAS"$'\n-'"$now"
}

_TF_SECTION=""
_TF_SECTION_KIND=""
_TF_SECTION_ROWS=0
_TF_SECTIONS=0
_TF_SETUPS=0
_TF_EMPTY=""

_tf_close_section() {
  [ -n "$_TF_SECTION" ] || return 0
  if [ "$_TF_SECTION_KIND" = "assert" ] && [ "$_TF_SECTION_ROWS" -eq 0 ]; then
    _TF_EMPTY="${_TF_EMPTY}${_TF_SECTION}
"
  fi
  _TF_SECTION=""
  _TF_SECTION_KIND=""
  _TF_SECTION_ROWS=0
}

# _tf_progress <name> — when tests/run.sh hands its workers a progress file, each section opens with one line appended to it.
_tf_progress() {
  [ -n "${_BIONIC_TEST_PROGRESS_FILE:-}" ] || return 0
  local n="$1"
  n="${n//$'\t'/ }"; n="${n//$'\n'/ }"
  printf '%s\t%s\t§%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "${0##*/}" "$n" >> "$_BIONIC_TEST_PROGRESS_FILE" 2>/dev/null
  return 0
}

# section <name> — opens a section that must record at least one assertion.
section() {
  _tf_progress "$1"
  _tf_close_section
  _TF_SECTION="$1"
  _TF_SECTION_KIND="assert"
  _TF_SECTION_ROWS=0
  _TF_SECTIONS=$((_TF_SECTIONS + 1))
  echo ""
  echo "── $1"
}

# setup_section <name> — a section that builds fixtures and is exempt from the no-section-without-an-assertion rule because it is named.
setup_section() {
  _tf_progress "$1"
  _tf_close_section
  _TF_SECTION="$1"
  _TF_SECTION_KIND="setup"
  _TF_SECTION_ROWS=0
  _TF_SETUPS=$((_TF_SETUPS + 1))
  echo ""
  echo "── $1 (setup)"
}

# THE ROW GUARD: a suite names a guard function in TF_ROW_GUARD, called with the row's label; while it prints a reason, every row
# this file would record as a pass is recorded as a fail carrying the reason.
ok() {
  if [ -n "${TF_ROW_GUARD:-}" ] && declare -F "$TF_ROW_GUARD" >/dev/null 2>&1; then
    local _tf_why
    _tf_why="$("$TF_ROW_GUARD" "$1")"
    if [ -n "$_tf_why" ]; then
      no "$1" "$_tf_why"
      return 0
    fi
  fi
  TOTAL=$((TOTAL + 1)); PASS=$((PASS + 1))
  _TF_SECTION_ROWS=$((_TF_SECTION_ROWS + 1))
  echo "PASS: $1"
}

no() {
  TOTAL=$((TOTAL + 1)); FAIL=$((FAIL + 1))
  _TF_SECTION_ROWS=$((_TF_SECTION_ROWS + 1))
  echo "FAIL: $1"
  [ -n "${2:-}" ] && echo "      $2"
  return 0
}

# advise <label> <reading> <cmd>... — an advisory row: the command's output is silenced, and its exit status decides only which of the two words the row prints.
advise() {
  local _l="$1" _r="$2"
  shift 2
  _TF_ADVISORIES=$((_TF_ADVISORIES + 1))
  if "$@" >/dev/null 2>&1; then
    echo "ADVISORY: within   $_l — $_r"
  else
    _TF_ADVISORIES_EXCEEDED=$((_TF_ADVISORIES_EXCEEDED + 1))
    echo "ADVISORY: exceeded $_l — $_r"
  fi
  return 0
}

expect_eq() { if [ "$2" = "$3" ]; then ok "$1"; else no "$1" "expected '$2', got '$3'"; fi; }

expect_ne() { if [ "$2" != "$3" ]; then ok "$1"; else no "$1" "expected anything but '$2', got it"; fi; }

expect_true() {
  local _l="$1"; shift
  if "$@" >/dev/null 2>&1; then ok "$_l"; else no "$_l" "command failed: $*"; fi
}

expect_false() {
  local _l="$1"; shift
  if "$@" >/dev/null 2>&1; then no "$_l" "command unexpectedly succeeded: $*"; else ok "$_l"; fi
}

# expect_contains <label> <needle> <haystack> — literal substring.
expect_contains() {
  case "$3" in
    *"$2"*) ok "$1" ;;
    *)      no "$1" "missing '$2' in: $(printf '%.400s' "$3")" ;;
  esac
}

# expect_absent <label> <needle> <haystack> — the exact complement of expect_contains, a negative assertion.
expect_absent() {
  case "$3" in
    *"$2"*) no "$1" "unexpectedly present: '$2' in: $(printf '%.400s' "$3")" ;;
    *)      ok "$1" ;;
  esac
}

# expect_match <label> <glob> <actual> — a glob, not a regex, matched against the whole value.
expect_match() {
  # shellcheck disable=SC2053  # RHS is a glob on purpose
  if [[ "$3" == $2 ]]; then ok "$1"; else no "$1" "no match for '$2' in: $(printf '%.400s' "$3")"; fi
}

# expect_no_match <label> <glob> <actual> — a NEGATIVE assertion; pair it.
expect_no_match() {
  # shellcheck disable=SC2053  # RHS is a glob on purpose
  if [[ "$3" == $2 ]]; then no "$1" "unexpected match for '$2' in: $(printf '%.400s' "$3")"; else ok "$1"; fi
}

# expect_regex <label> <ERE> <actual> — an unanchored ERE, matched through a herestring.
expect_regex() {
  if grep -qE -- "$2" <<<"$3"; then ok "$1"; else no "$1" "no match for /$2/ in: $(printf '%.400s' "$3")"; fi
}

# expect_no_regex <label> <ERE> <actual> — the exact complement of expect_regex.
expect_no_regex() {
  if grep -qE -- "$2" <<<"$3"; then no "$1" "unexpected match for /$2/ in: $(printf '%.400s' "$3")"; else ok "$1"; fi
}

expect_status() { if [ "$2" = "$3" ]; then ok "$1"; else no "$1" "expected exit $2, got $3"; fi; }

# expect_empty <label> <value> — a negative assertion.
expect_empty() { if [ -z "${2:-}" ]; then ok "$1"; else no "$1" "expected no output, got: $2"; fi; }

expect_nonempty() { if [ -n "${2:-}" ]; then ok "$1"; else no "$1" "expected a non-empty value, got nothing"; fi; }

# expect_late <label> <exit> <stderr> <log lines> — a late hook, told from a refusal: exit 0, no `refused —` line, and a
# hand line of a late kind in its run's log; _tf_late_why says what is missing.
_tf_late_why() {
  local w=""
  [ "$1" = 0 ] || w="exit $1, not 0; "
  case "$2" in *" refused — "*) w="${w}a refusal's line; " ;; esac
  case "$3" in *"|ev=hand|what=wall-late|"*|*"|ev=hand|what=turn-end-unjudged|"*) ;; *) w="${w}no late hand line" ;; esac
  printf '%s' "$w"
}
expect_late() { local w; w="$(_tf_late_why "$2" "$3" "$4")"; if [ -z "$w" ]; then ok "$1"; else no "$1" "not late: $w"; fi; }

# expect_seconds <label> <measured> <at most|under|over> <limit> — the one comparison of a measured time with a limit. A busy machine
# can pass the limit, so the file that calls it is marked `# timed`, and tests/lib/clock.list gives the label, as the call spells it,
# its line: file, label, reason. What a test can read as a count, an event or an order it never reads as seconds.
expect_seconds() {
  if awk -v m="$2" -v r="$3" -v l="$4" 'BEGIN { n = "^[0-9]+([.][0-9]+)?$"; if (m !~ n || l !~ n) exit 1
    exit !(r == "at most" ? m + 0 <= l + 0 : r == "under" ? m + 0 < l + 0 : r == "over" && m + 0 > l + 0) }'
  then ok "$1: $2 s, $3 $4 s"; else no "$1: ${2:-none} s, not $3 ${4:-none} s"; fi
}

# log_untag — its input with each line's seal tag (lib/seal.sh) dropped.
log_untag() { sed -E 's/\|seal=[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+\|/|/g'; }

# anchor [-E] <file> <pattern> <expected-count> — the precondition of a mutation: call it immediately before the `grep -v` / `sed` that builds the mutant.
anchor() {
  local _mode="-F" _file _pat _want _name _got
  case "${1:-}" in file|fn|insert) _tf_anchor_shaped "$@"; return 0 ;; esac
  if [ "${1:-}" = "-E" ]; then _mode="-E"; shift; fi
  _file="${1:-}"; _pat="${2:-}"; _want="${3:-}"
  _name="anchor: ${_pat} matches ${_want} line(s) of ${_file##*/}"
  if [ ! -f "$_file" ] || [ ! -r "$_file" ]; then
    no "$_name" "cannot read the anchored file: $_file"
    return 0
  fi
  _got="$(grep -c "$_mode" -- "$_pat" "$_file" 2>/dev/null)"
  _got="$(printf '%s' "${_got:-0}" | tr -cd '0-9')"
  [ -n "$_got" ] || _got=0
  # Fewer than declared is the moved anchor (the mutation is a no-op); more is a duplicated one.
  if [ "$_got" = "$_want" ]; then
    ok "$_name"
  elif [ "${_got:-0}" -lt "${_want:-0}" ] 2>/dev/null; then
    no "$_name" "found $_got line(s) — the anchor MOVED, so the mutation below is a no-op and every row under it is reading the shipped file"
  else
    no "$_name" "found $_got line(s) — the anchor matches MORE than it declared, so the mutation below strips or rewrites lines it was never meant to touch"
  fi
}

# The shaped anchor: the count is payload/scripts/lib/anchors.sh `anchors_found`, the rule `anchors check` applies at a landing, so the
# run and the landing cannot read one anchor two ways; each call run from the suite's own file is recorded for the agreement row `finish` prints.
_TF_ROOT=""
_TF_ANCHOR_RUN=""
_TF_SUITE_ABS="$(cd "$(dirname "$0")" 2>/dev/null && pwd -P)/$(basename "$0")"
_tf_anchors_load() {
  [ -n "$_TF_ROOT" ] || _TF_ROOT="$(cd "$(dirname "$_TF_LIB")/../.." 2>/dev/null && pwd -P)"
  declare -F anchors_found >/dev/null 2>&1 && return 0
  [ -r "$_TF_ROOT/payload/scripts/lib/anchors.sh" ] || return 1
  # shellcheck source=/dev/null
  . "$_TF_ROOT/payload/scripts/lib/anchors.sh"
}
_tf_anchor_shaped() {
  local shape="$1" f="${2:-}" t="${3:-}" fn=- name n d tab
  tab="$(printf '\t')"
  [ "$shape" != fn ] || { fn="${4:-}"; ANCHOR_SED=""; }
  name="anchor ${shape} ${f}: '${t}'"; [ "$shape" != fn ] || name="${name} in ${fn}"
  [ "${BASH_SOURCE[2]:-}" != "$0" ] || _TF_ANCHOR_RUN="${_TF_ANCHOR_RUN}${shape}${tab}${f}${tab}${t}${tab}${fn}
"
  if [ -z "$f" ] || [ -z "$t" ] || [ -z "$fn" ]; then
    no "$name" "usage: anchor file|insert <file> <text> [<new> <dest>], anchor fn <file> <text> <function> [<new>]"; return 0
  fi
  _tf_anchors_load || { no "$name" "cannot load ${_TF_ROOT}/payload/scripts/lib/anchors.sh"; return 0; }
  n="$(anchors_found "$_TF_ROOT" - "$shape" "$f" "$t" "$fn")"
  case "$n" in
    1) : ;;
    nofile) no "$name" "found=0 — no file $f"; return 0 ;;
    nofn) no "$name" "found=0 — no function $fn in $f"; return 0 ;;
    0) no "$name" "found=0 — the anchor MOVED, so the mutation below is a no-op and every row under it is reading the shipped file"; return 0 ;;
    *) no "$name" "found=$n — the anchor matches more than one line, so the mutation below rewrites lines it was never meant to touch"; return 0 ;;
  esac
  # fn: the mutation is a sed over `declare -f`, which drops comments and re-spells the body, so the
  if [ "$shape" = fn ]; then
    d="$(bash -c '. "$1" >/dev/null 2>&1 </dev/null; declare -f "$2"' _ "$_TF_ROOT/$f" "$fn" 2>/dev/null \
      | ANC_TEXT="$t" awk 'index($0, ENVIRON["ANC_TEXT"]) { n++ } END { print n + 0 }')"
    [ "$d" = 1 ] || { no "$name" "found=1 in the source, $d in declare -f $fn — the sed over declare -f is a no-op"; return 0; }
  fi
  ok "$name"
  case "$shape" in
    file)   [ $# -lt 5 ] || ANC_TEXT="$t" ANC_NEW="$4" awk '{ i = index($0, ENVIRON["ANC_TEXT"])
              if (i) $0 = substr($0, 1, i - 1) ENVIRON["ANC_NEW"] substr($0, i + length(ENVIRON["ANC_TEXT"])); print }' \
              "$_TF_ROOT/$f" > "$5" ;;
    insert) [ $# -lt 5 ] || ANC_TEXT="$t" ANC_NEW="$4" awk 'index($0, ENVIRON["ANC_TEXT"]) == 1 { print ENVIRON["ANC_NEW"] } { print }' \
              "$_TF_ROOT/$f" > "$5" ;;
    fn)     [ $# -lt 5 ] || ANCHOR_SED="s/$(printf '%s' "$t" | sed 's/[]\/$*.^[]/\\&/g')/$(printf '%s' "$5" | sed 's/[\/&]/\\&/g')/" ;;
  esac
}

# THE AGREEMENT: what anchors.sh extracts from this suite's file is what the suite ran from it.
# One row, only when either side is non-zero, so a suite with no shaped anchor prints its old tally.
_tf_anchor_agree() {
  local rel ext lit run nl nx nr miss over
  if [ -z "$_TF_ANCHOR_RUN" ] && ! grep -qE '^[[:space:]]*anchor[[:space:]]+(file|fn|insert)[[:space:]]' -- "$_TF_SUITE_ABS" 2>/dev/null; then
    return 0
  fi
  _tf_anchors_load || { no "anchors: agreement" "cannot load ${_TF_ROOT}/payload/scripts/lib/anchors.sh"; return 0; }
  rel="${_TF_SUITE_ABS#"$_TF_ROOT"/}"
  ext="$(cd "$_TF_ROOT" && anchors_extract "$_TF_ROOT" - "$rel")"
  nx="$(printf '%s' "$ext" | awk 'END { print NR }')"
  nr="$(printf '%s' "$_TF_ANCHOR_RUN" | awk 'END { print NR }')"
  lit="$(printf '%s\n' "$ext" | awk -F'\t' '$7 == "literal" { print $3 "\t" $4 "\t" $5 "\t" $6 }' | LC_ALL=C sort)"
  run="$(printf '%s' "$_TF_ANCHOR_RUN" | LC_ALL=C sort)"
  nl="$(printf '%s\n' "$ext" | awk -F'\t' '$7 == "nonliteral" { printf "%sNONLITERAL %s:%s", s, $1, $2; s = "; " }')"
  if [ -z "$nl" ] && [ "$lit" = "$run" ]; then ok "anchors: ${nx} extracted = ${nr} run (${rel})"; return 0; fi
  miss="$(LC_ALL=C comm -23 <(printf '%s\n' "$lit" | sed '/^$/d') <(printf '%s\n' "$run" | sed '/^$/d') | _tf_anchor_say)"
  over="$(LC_ALL=C comm -13 <(printf '%s\n' "$lit" | sed '/^$/d') <(printf '%s\n' "$run" | sed '/^$/d') | _tf_anchor_say)"
  no "anchors: ${nx} extracted, ${nr} run (${rel})" \
    "${nl:+${nl} — a call anchors check cannot read. }${miss:+extracted, never run: ${miss}. }${over:+run, declared by no literal call: ${over}.}"
}
_tf_anchor_say() { awk -F'\t' '{ printf "%s%s %s \047%s\047%s", s, $1, $2, $3, ($4 == "-" ? "" : " in " $4); s = "; " }'; }

# finish — closes the open section, turns every section that asserted nothing into a named FAIL, fails a suite that asserted nothing
# at all, prints the tally with `sections=N setup=M`, and exits by FAIL; the last line of a suite.
# The whole-suite floor is on TOTAL, not sections: a suite that opens no section still has to assert something.
# The advisory field is conditional: a suite that took no advisory reading prints the tally without it, byte for byte.
finish() {
  local name suite adv=""
  _tf_close_section
  _tf_anchor_agree
  if [ -n "$_TF_EMPTY" ]; then
    while IFS= read -r name; do
      [ -n "$name" ] || continue
      TOTAL=$((TOTAL + 1)); FAIL=$((FAIL + 1))
      echo "FAIL: section asserted nothing: $name — a section that legitimately makes no assertion is declared with \`setup_section\`"
    done <<TF_EMPTY_SECTIONS
$_TF_EMPTY
TF_EMPTY_SECTIONS
  fi
  suite="$(basename "${0:-suite}")"
  name="$(_tf_id config --local --get-regexp '^user\.')"
  if [ "$name" != "$_TF_ID_WAS" ]; then
    TOTAL=$((TOTAL + 1)); FAIL=$((FAIL + 1)); echo "FAIL: the checkout's own config identity is '${name//$'\n'/ }', was '${_TF_ID_WAS//$'\n'/ }'"
  fi
  name="$(_tf_id rev-parse -q --verify HEAD)"
  if [ -n "$_TF_HEAD_WAS" ] && [ "$name" != "$_TF_HEAD_WAS" ] && declare -F identity_refused >/dev/null \
    && ! name="$(cd "${_TF_LIB%/*}" && identity_refused "$_TF_HEAD_WAS..HEAD")"; then
    TOTAL=$((TOTAL + 1)); FAIL=$((FAIL + 1)); echo "FAIL: $name"
  fi
  _tf_refs
  if [ "$TOTAL" -eq 0 ]; then
    TOTAL=$((TOTAL + 1)); FAIL=$((FAIL + 1))
    echo "FAIL: suite asserted nothing: ${suite}"
  fi
  echo ""
  echo "──────────────────────────────────────────────"
  [ "$_TF_ADVISORIES" -eq 0 ] || \
    adv="  advisory=${_TF_ADVISORIES} exceeded=${_TF_ADVISORIES_EXCEEDED}"
  echo "${suite}: ${PASS}/${TOTAL} passed, ${FAIL} failed  sections=${_TF_SECTIONS} setup=${_TF_SETUPS}${adv}"
  [ "$FAIL" -eq 0 ] || exit 1
  exit 0
}

# require_helpers <name>... -> exit 1, naming every undefined one, if any name passed is not a defined shell function; call it after
# every helper the suite defines for itself.
require_helpers() {
  local missing="" name
  for name in "$@"; do
    type -t "$name" >/dev/null 2>&1 || missing="$missing $name"
  done
  if [ -n "$missing" ]; then
    echo "require_helpers: undefined:$missing" >&2
    exit 1
  fi
}

# _tf_scan <file> — prints `CALL <name>` for every call token in command position matching ok|no|advise|expect_[a-z_]+|anchor, and
# `DEF <name>` for every function this file defines itself; heredoc bodies and full-line comments are skipped. From the same pass it
# prints the records the adoption wall reads, so one scanner decides: `TOPDEF <name>` (a definition at column 0, which shadows the
# framework's own), `TOPSET <name>` (a counter reset `PASS=0`, `FAIL=0`, `TOTAL=0` on a line that begins with one), `SOURCES
# assert.sh` and `USES finish` (outside a heredoc).
_tf_scan() {
  awk '
    # hdtag(s) — the heredoc tag opened by this line, or "": quote- and arithmetic-aware, since `echo "see <<EOF"` is text and
    # `$(( 1 << 3 ))` is a shift, and one phantom opener blinds the wall and the derivation for the rest of the file.
    # NOTE FOR EDITORS: this awk program is inside a shell single-quoted string,
    # so it must not contain an apostrophe anywhere, comments included. A single
    # quote is spelled \047.
    function hdtag(s,   i, c, L, j, t, ch, q, dep, qs, ar, pc) {
      L = length(s); q = ""; dep = 0; ar = 0; pc = ""
      for (i = 1; i <= L; i++) {
        c = substr(s, i, 1)
        if (ar > 0) {                                  # inside $(( )) / (( ))
          if (c == "(") ar++
          else if (c == ")") ar--
          continue
        }
        if (q == "\047") {                             # inside \047 quotes: nothing is special
          if (c == "\047") q = ""
          continue
        }
        if (q == "\"") {                               # double quotes: \ escapes, $( nests
          if (c == "\\") { i++; continue }
          if (c == "\"") { q = ""; continue }
          if (c == "$" && substr(s, i + 1, 1) == "(") {
            if (substr(s, i + 2, 1) == "(") { ar = 2; i += 2; continue }
            dep++; qs[dep] = q; q = ""; i++; pc = ""; continue
          }
          continue
        }
        if (c == "\047" || c == "\"") { q = c; pc = c; continue }
        if (c == "\\") { i++; pc = ""; continue }
        if (c == "$" && substr(s, i + 1, 1) == "(") {
          if (substr(s, i + 2, 1) == "(") { ar = 2; i += 2; continue }
          dep++; qs[dep] = q; q = ""; i++; pc = ""; continue
        }
        if (c == ")" && dep > 0) { q = qs[dep]; dep--; pc = ")"; continue }
        if (c == "(" && substr(s, i + 1, 1) == "(" \
            && (pc == "" || pc == ";" || pc == "&" || pc == "|" || pc == "(" || pc == "{")) {
          ar = 2; i++; continue
        }
        if (c == "<" && substr(s, i + 1, 1) == "<") {
          if (substr(s, i + 2, 1) == "<") { i += 2; pc = "<"; continue }   # here-STRING
          j = i + 2
          if (substr(s, j, 1) == "-") j++
          while (substr(s, j, 1) == " " || substr(s, j, 1) == "\t") j++
          ch = substr(s, j, 1)
          if (ch == "\047" || ch == "\"") j++
          t = ""
          while (j <= L) {
            c = substr(s, j, 1)
            if (c ~ /[A-Za-z0-9_]/) { t = t c; j++ } else break
          }
          if (t != "") return t
          i = j - 1; pc = "<"; continue
        }
        if (c != " " && c != "\t") pc = c
      }
      return ""
    }
    hd != "" {
      if ($0 ~ ("^[ \t]*" hd "[ \t]*$")) hd = ""
      next
    }
    {
      line = $0
      if (line ~ /^[ \t]*#/) next

      # heredoc opener on this line? (herestrings <<< are not openers)
      pending = hdtag(line)

      if (line ~ /^[ \t]*(\.|source)[ \t]+.*lib\/assert\.sh/) print "SOURCES assert.sh"

      # a counter reset at column 0, and every one after a `;` on that line
      if (match(line, /^(PASS|FAIL|TOTAL)=0/) && substr(line, RLENGTH + 1, 1) !~ /[0-9A-Za-z_.]/) {
        nseg = split(line, seg, /;/)
        for (si = 1; si <= nseg; si++) {
          s = seg[si]
          sub(/^[ \t]+/, "", s)
          if (match(s, /^(PASS|FAIL|TOTAL)=0/) && substr(s, RLENGTH + 1, 1) !~ /[0-9A-Za-z_.]/)
            print "TOPSET " substr(s, 1, index(s, "=") - 1)
        }
      }

      # A definition written on one line carries its whole body there, so the name() head is cut off and what follows falls through
      # to the tokeniser; both `function name {` and `name()` define a function.
      isdef = 0
      if (match(line, /^[ \t]*function[ \t]+[A-Za-z_][A-Za-z0-9_]*([ \t]*\(\))?/)) {
        rs = RSTART; rl = RLENGTH
        d = substr(line, rs, rl)
        sub(/^[ \t]*function[ \t]+/, "", d)
        gsub(/[^A-Za-z0-9_]/, "", d)
        isdef = 1
        istop = (line ~ /^function[ \t]/)
      } else if (match(line, /^[ \t]*[A-Za-z_][A-Za-z0-9_]*[ \t]*\(\)/)) {
        rs = RSTART; rl = RLENGTH
        d = substr(line, rs, rl)
        gsub(/[^A-Za-z0-9_]/, "", d)
        isdef = 1
        istop = (line ~ /^[A-Za-z_]/)
      }
      if (isdef) {
        print "DEF " d
        if (istop) print "TOPDEF " d
        line = substr(line, rs + rl)
      }

      gsub(/[;()&|{}]/, " \001 ", line)
      n = split(line, w, /[ \t]+/)
      prev = "\001"
      for (i = 1; i <= n; i++) {
        t = w[i]
        if (t == "") continue
        if (prev == "\001" || prev == "then" || prev == "else" || prev == "elif" \
            || prev == "do" || prev == "if" || prev == "while" || prev == "until" || prev == "!") {
          if (t ~ /^(ok|no|advise|expect_[a-z_]+|anchor)$/) print "CALL " t
          else if (t == "finish") print "USES finish"
        }
        prev = t
      }
      hd = pending
    }
  ' "$1"
}

# THE ADOPTION WALL'S RULE. A suite is refused when its source carries, at column 0 and outside any heredoc body, a definition of a
# name this file owns or a counter reset (`PASS=0` / `FAIL=0` / `TOTAL=0`), since a top-level definition replaces the framework's
# function for the whole suite. Exempt: an indented or subshell-scoped redefinition, and a definition inside a heredoc body. A suite
# must also adopt: it must source this file and call `finish`.

# _tf_owned_names — the names this framework owns, read from this file at call time: every `expect_*` at column 0 plus the six structural names.
_tf_owned_names() {
  awk '/^expect_[a-z_]+\(\)/ { n = $0; sub(/\(\).*/, "", n); print n }' "$_TF_LIB"
  printf '%s\n' ok no advise section setup_section finish anchor
}

# _tf_adoption_refusal <suite> — prints one line naming the suite, the shadowed names and this file when <suite> breaks the rule
# above; nothing, and 0, when it does not or cannot be read.
_tf_adoption_refusal() {
  local suite="${1:-}" scan owned shadowed bad="" name unadopted=""
  [ -n "$suite" ] && [ -f "$suite" ] && [ -r "$suite" ] || return 0
  scan="$(_tf_scan "$suite")"
  owned=" $(_tf_owned_names | sort -u | tr '\n' ' ')"
  shadowed="$(printf '%s\n' "$scan" | sed -n 's/^TOPDEF //p' | sort -u)"
  for name in $shadowed; do
    case "$owned" in *" $name "*) bad="$bad ${name}()" ;; esac
  done
  for name in $(printf '%s\n' "$scan" | sed -n 's/^TOPSET //p' | sort -u); do
    bad="$bad ${name}=0"
  done
  if [ -n "$bad" ]; then
    printf '%s defines%s at column 0 — the framework owns those names: %s\n' \
      "$suite" "$bad" "$_TF_LIB"
    return 0
  fi
  # The adoption half is asked second: shadowing is the more specific finding, and one line is enough to refuse a suite.
  case "$scan" in
    *"SOURCES assert.sh"*) : ;;
    *) unadopted="does not source the framework" ;;
  esac
  if [ -z "$unadopted" ]; then
    case "$scan" in
      *"USES finish"*) : ;;
      *) unadopted="never calls finish" ;;
    esac
  fi
  [ -n "$unadopted" ] || return 0
  printf '%s %s — every gating suite is a client of it, and a suite that is not reports its own verdict on its own terms: %s\n' \
    "$suite" "$unadopted" "$_TF_LIB"
}

# _tf_adoption_wall <suite> — prints `adoption wall: <refusal>` and returns 1 when the rule above refuses <suite>; its callers are
# tests/run.sh (once per roster line) and this file at load, so a suite run alone is refused in the words the runner would use.
_tf_adoption_wall() {
  local refusal
  refusal="$(_tf_adoption_refusal "${1:-}")"
  [ -n "$refusal" ] || return 0
  printf 'adoption wall: %s\n' "$refusal"
  return 1
}

# The load-time derivation runs once, for whatever suite sourced this file; an unreadable $0 is an error, not a silent skip. It
# derives the framework's own name family and nothing else, so a vanished helper under any other name is invisible here.
_tf_require_derived_helpers() {
  local src="$1" scan calls defs name missing=""
  if [ ! -f "$src" ] || [ ! -r "$src" ]; then
    echo "assert.sh: cannot read the suite source '$src' to derive its helper calls" >&2
    exit 1
  fi
  scan="$(_tf_scan "$src")"
  calls="$(echo "$scan" | sed -n 's/^CALL //p' | sort -u)"
  defs="$(echo "$scan" | sed -n 's/^DEF //p' | sort -u)"
  for name in $calls; do
    type -t "$name" >/dev/null 2>&1 && continue
    grep -qx -- "$name" <<<"$defs" && continue
    missing="$missing $name"
  done
  if [ -n "$missing" ]; then
    echo "assert.sh: helper called but never defined:$missing" >&2
    echo "assert.sh: derived from the calls in $src — define it in the suite, or fix the call." >&2
    exit 1
  fi
}

# tests/run.sh sources this file too, for the scanner the adoption wall reads, and is recognised by its own name as the one
# exception to the derivation.
case "${0##*/}" in
  run[.]sh) : ;;
  *)      _tf_require_derived_helpers "${0:-}" ;;
esac

# The wall at load: the suite that sourced this file is asked before its first row. A driver script another suite writes to source
# this file is not a roster suite and is not asked.
case "${0##*/}" in
  run[.]sh) : ;;
  *.test.sh)
    _tf_wall_line="$(_tf_adoption_wall "$0")" || {
      printf '%s\n' "$_tf_wall_line" >&2
      exit 1
    }
    unset _tf_wall_line ;;
esac
