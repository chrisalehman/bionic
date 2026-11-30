#!/bin/bash
# tests/width.test.sh — payload/scripts/lib/width.sh, the one column budget.
# width.sh's glyph set is closed: a glyph added to a report and not to the list measures three columns too wide. The
# assertion is differential: Section 2 reads the glyphs the two printing scripts actually put into a bounded row and
# requires each to measure one column, so the next glyph someone reaches for is caught here.
# Usage: bash tests/width.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO="${BIONIC_SCRIPTS_DIR}"
WIDTH_SH="${REPO}/payload/scripts/lib/width.sh"

expect_true "payload/scripts/lib/width.sh exists" test -f "$WIDTH_SH"

# shellcheck source=/dev/null
. "$WIDTH_SH"

# Measured under `LC_ALL=C`: under UTF-8 bash's `${#s}` counts characters, so every glyph measures one whether or not it
# is in the list and the assertion is vacuous; under C it counts bytes, and the substitution alone keeps a three-byte glyph from padding short.
cols_c() {  # <string> -> its measured width under the C locale
  LC_ALL=C bash -c '. "$1"; bionic_cols "$2"' _ "$WIDTH_SH" "${1:-}"
}

section "Section 1: every glyph in the closed set measures one column"

# § and the curly quotes “ ” join the set here: read at their bytes they pad a card row short.
# × is the multiplication sign, two bytes and one column: a provenance cell writes a count of runs with it, so a card
# carries one, and outside the set it would pad the row one column short.
for g in '✓' '✗' '–' '—' '≥' '…' '·' '→' '•' '§' '“' '”' '×'; do
  expect_eq "1.${g}: '${g}' measures 1 under a UTF-8 locale" "1" "$(bionic_cols "$g")"
  expect_eq "1c.${g}: '${g}' measures 1 under LC_ALL=C" "1" "$(cols_c "$g")"
done

# ✅ ⬜ ✖️ ❔ ➖ lay out as emoji, two columns each; the variation selector U+FE0F after ✖ takes none.
section "Section 1b: the marks and icons measure two columns, the variation selector none"
for g in '✅' '⬜' '✖️' '✖' '❔' '➖'; do
  expect_eq "1b.${g}: '${g}' measures 2 under a UTF-8 locale" "2" "$(bionic_cols "$g")"
  expect_eq "1bc.${g}: '${g}' measures 2 under LC_ALL=C" "2" "$(cols_c "$g")"
done
expect_eq "1bd: a task row measures its icon at two and each other character at one" "13" "$(cols_c "✅ 4/1: a row")"
expect_eq "1be: a bullet row measures its bullet at one" "8" "$(cols_c "    • ab")"

expect_eq "2: ASCII is measured verbatim" "5" "$(bionic_cols "abcde")"
expect_eq "3: a mixed string counts glyphs as one each" "7" "$(cols_c "ab → cd")"

section "Section 2: no glyph reaches a bounded row unmeasured"

# Glyphs are taken from the shell string literals the report surfaces build rows out of: one that appears only in a
# comment or banner is prose, not output. The banner rule (`─`) and the box glyphs are excluded by name.
row_glyphs() {
  python3 - "$@" <<'PY'
import re, sys, unicodedata
# Comment lines are stripped: a glyph in a header paragraph is never printed.
skip = set('─│┌┐└┘├┤┬┴┼§⊃')
out = set()
for path in sys.argv[1:]:
    for line in open(path, encoding='utf-8'):
        stripped = line.lstrip()
        if stripped.startswith('#'):
            continue
        for ch in line:
            if ord(ch) > 127 and ch not in skip:
                out.add(ch)
print(''.join(sorted(out)))
PY
}

if ! command -v python3 >/dev/null 2>&1; then
  no "4: python3 is needed to enumerate the printed glyphs"
else
  PRINTED="$(row_glyphs "${REPO}/payload/scripts/doctor.sh" "${REPO}/payload/scripts/setup.sh")"
  expect_true "4: the sweep found glyphs to check" test -n "$PRINTED"
  _bad=""
  while [ -n "$PRINTED" ]; do
    _g="${PRINTED%"${PRINTED#?}"}"     # the first CHARACTER, not the first byte
    PRINTED="${PRINTED#?}"
    _w="$(cols_c "$_g")"
    [ "$_w" = "1" ] || _bad="${_bad}${_bad:+ }${_g}(${_w})"
  done
  if [ -z "$_bad" ]; then ok "5: every glyph a row can carry measures one column"
  else no "5: a glyph a row can carry is not in width.sh's closed set" "$_bad"; fi
  CARD_PRINTED="$(row_glyphs "${REPO}/payload/scripts/card.sh")"
  expect_contains "5a: the sweep reads card.sh, and finds the chain line's arrow" "→" "$CARD_PRINTED"
  _bad=""
  while [ -n "$CARD_PRINTED" ]; do
    _g="${CARD_PRINTED%"${CARD_PRINTED#?}"}"
    CARD_PRINTED="${CARD_PRINTED#?}"
    _w="$(cols_c "$_g")"
    # The task list's icons are the two-column glyphs Section 1b pins; every other glyph is one column.
    case "$_g" in ✅|⬜) _want=2 ;; *) _want=1 ;; esac
    [ "$_w" = "$_want" ] || _bad="${_bad}${_bad:+ }${_g}(${_w})"
  done
  if [ -z "$_bad" ]; then ok "5b: every glyph a card row can carry measures its columns: one, two for an icon"
  else no "5b: a glyph a card row can carry is not in width.sh's closed set" "$_bad"; fi
fi

section "Section 3b: the truncator walks the string once (wave-32 T3, REQ-3 AC-3.1/AC-3.3)"

# Dropping one character from the end and re-measuring the whole remainder is quadratic in the string. The output is
# pinned to what the base function returns, in this shell and under `LC_ALL=C`; the work is bounded by a count, not a
# clock alone: a shadow of `_bionic_cols_into` adds up the bytes it is handed, and the ceiling is twice the fact's bytes.
# fails-when: a cut returns any byte other than the base cut's for a pinned
# input; a 2,000-character `—` or `é` fact hands the width measure more than
# twice its own bytes, or takes 2 seconds or more.
trunc_c() {  # <string> <budget> -> the cut, made under the C locale
  LC_ALL=C bash -c '. "$1"; bionic_trunc "$2" "$3"' _ "$WIDTH_SH" "${1:-}" "${2:-0}"
}

t3_pin() {  # <label> <expected> <string> <budget> — the cut here and under LC_ALL=C
  expect_eq "$1" "$2" "$(bionic_trunc "$3" "$4")"
  expect_eq "$1 [C]" "$2" "$(trunc_c "$3" "$4")"
}
t3_pin "7p1: arrows, budget 5"                 "→→→→…"        "→→→→→→→→→→" 5
t3_pin "7p2: a glyph outside the set, budget 4" "ab…"          "ab★cd" 4
t3_pin "7p3: …budget 6 keeps it whole"          "ab★…"         "ab★cd" 6
t3_pin "7p4: a string that fits exactly"        "abcdef"       "abcdef" 6
t3_pin "7p5: one column over"                   "abcde…"       "abcdefg" 6
t3_pin "7p6: budget 0 is unbounded"             "abc"          "abc" 0
t3_pin "7p7: a negative budget is unbounded"    "abc"          "abc" -3
t3_pin "7p8: budget 1 leaves only the ellipsis" "…"            "abcdef" 1
t3_pin "7p9: em dashes that fit exactly"        "—————"        "—————" 5
t3_pin "7p10: é is two columns"                 "éé…"          "ééééé" 6
t3_pin "7p11: unknown three-byte characters"    "日本…"        "日本語テキスト" 8
t3_pin "7p12: every closed-set glyph kind"      "✓ ok → §“…"   "✓ ok → §“x”× done" 10
t3_pin "7p13: a leading run of continuation bytes is one piece" \
  $'\200\200ab…' $'\200\200abcdefghij' 5
t3_pin "7p14: a stray continuation byte after a glyph rides with it" \
  $'a—\200…' $'a—\200bcdef' 4
t3_pin "7p15: 400 continuation bytes and no lead byte cut to the ellipsis alone" \
  "…" "$(printf '\200%.0s' $(seq 1 400))" 54

t3_work() {  # <string> <budget> <ceiling> -> "<cut>|<bytes measured>", or "OVER|<bytes>"
  (
    eval "$(declare -f _bionic_cols_into | sed '1s/^_bionic_cols_into/_t3_cols_real/')"
    T3_BYTES=0; T3_CEIL="$3"
    _bionic_cols_into() {
      local LC_ALL=C
      T3_BYTES=$(( T3_BYTES + ${#1} ))
      [ "$T3_BYTES" -le "$T3_CEIL" ] || { printf 'OVER|%s' "$T3_BYTES"; exit 3; }
      _t3_cols_real "$@"
    }
    bionic_trunc "$1" "$2"
    printf '|%s' "$T3_BYTES"
  )
}

for _g in '—' 'é'; do
  case "$_g" in '—') _keep=53 ;; *) _keep=26 ;; esac
  T3_FACT="$(printf "${_g}%.0s" $(seq 1 2000))"
  T3_WANT="$(printf "${_g}%.0s" $(seq 1 "$_keep"))…"
  T3_IN="$(printf '%s' "$T3_FACT" | LC_ALL=C wc -c | tr -d ' ')"
  T3_CEIL=$(( T3_IN * 2 ))
  _t0=$SECONDS; T3_CUT="$(trunc_c "$T3_FACT" 54)"; _dt=$(( SECONDS - _t0 ))
  expect_eq "7q [$_g]: a 2,000-character fact cut to refuse's room (54) is the base cut, byte for byte" \
    "$T3_WANT" "$T3_CUT"
  expect_true "7r [$_g]: …in under 2 seconds (took ${_dt}s)" test "$_dt" -lt 2
  T3_W="$(t3_work "$T3_FACT" 54 "$T3_CEIL")"
  expect_regex "7w0 [$_g]: the shadow counted: the width measure was handed bytes" '\|[1-9][0-9]*$' "$T3_W"
  expect_eq "7w1 [$_g]: …and the cut it watched is the base cut" "$T3_WANT" "${T3_W%|*}"
  expect_true "7w2 [$_g]: …and handed it at most twice the fact's ${T3_IN} bytes (handed ${T3_W##*|})" \
    test "${T3_W##*|}" -le "$T3_CEIL"
done

section "Section 4: bionic_line protects the instruction it is handed"

LINE="$(bionic_line "  ✓ $(printf '%-40s' 'a label')" \
        "$(printf 'x%.0s' $(seq 1 200))" " → run /bionic:setup")"
expect_eq "8: the whole row fits the budget" "$BIONIC_LINE_WIDTH" "$(bionic_cols "$LINE")"
case "$LINE" in
  *" → run /bionic:setup") ok "9: the instruction survives the cut whole" ;;
  *) no "9: the instruction was eaten by the cut" "$(printf '%.120s' "$LINE")" ;;
esac

section "Section 5: bionic_wrap folds a string inside a column budget"

if ! type bionic_wrap >/dev/null 2>&1; then
  no "10: width.sh defines bionic_wrap" "no such function in $WIDTH_SH"
  no "10a: every row in this section needs it" "skipped: bionic_wrap is not defined"
else
  ok "10: width.sh defines bionic_wrap"

  WRAP_S='A decision whose text runs well past the forty-four column limit'
  WRAPPED="$(bionic_wrap "$WRAP_S" 44)"

  WRAP_BAD=""
  while IFS= read -r _l; do
    [ "$(bionic_cols "$_l")" -le 44 ] || WRAP_BAD="${WRAP_BAD}${WRAP_BAD:+ | }$(bionic_cols "$_l"):${_l}"
  done < <(printf '%s\n' "$WRAPPED")
  expect_empty "12: no folded line exceeds the budget" "$WRAP_BAD"

# A word wider than the whole column is split at the budget, never dropped or left to overflow.
  LONGWORD='payload/scripts/lib/a-single-unbreakable-path-longer-than-its-column.sh'
  LW="$(bionic_wrap "$LONGWORD" 20)"
  expect_eq "13: an over-long word is split at the budget, never dropped" "$LONGWORD" \
    "$(printf '%s\n' "$LW" | tr -d '\n')"
  LW_BAD=""
  while IFS= read -r _l; do
    [ "$(bionic_cols "$_l")" -le 20 ] || LW_BAD="${LW_BAD}${LW_BAD:+ | }$(bionic_cols "$_l"):${_l}"
  done < <(printf '%s\n' "$LW")
  expect_empty "13a: …and no piece of it exceeds the budget" "$LW_BAD"

  expect_eq "14: a string inside its budget is unchanged" "short enough" "$(bionic_wrap "short enough" 44)"

  expect_eq "15a: …and that line is empty" "" "$(bionic_wrap "" 44)"

  wrap_c() {  # <string> <budget> -> the fold, made under the C locale
    LC_ALL=C bash -c '. "$1"; bionic_wrap "$2" "$3"' _ "$WIDTH_SH" "${1:-}" "${2:-0}"
  }
  STAR_S='ab★cd ef★gh ij★kl mn★op'
  expect_eq "18: the C and the UTF-8 fold are the same string" "$(bionic_wrap "$STAR_S" 12)" "$(wrap_c "$STAR_S" 12)"
  if printf '%s' "$(bionic_wrap "$STAR_S" 12)" | iconv -f UTF-8 -t UTF-8 >/dev/null 2>&1; then
    ok "18a: the fold leaves valid UTF-8"
  else
    no "18a: the fold split a multi-byte character" \
       "$(printf '%s' "$(bionic_wrap "$STAR_S" 12)" | od -An -tx1 | tr -s ' ')"
  fi

  expect_eq "19: a run of whitespace inside the cell collapses to one space" "a b c" \
    "$(bionic_wrap "  a   b		c  " 44)"
fi

finish
