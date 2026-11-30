#!/bin/bash
# width.sh — the one column budget for everything bionic prints: nothing may exceed 100 columns, since a line the
# terminal wraps turns one table row into two. A string too wide is cut (`bionic_trunc`) or folded (`bionic_wrap`),
# always by whole characters while the column count fits, never by `printf '%.*s'`, whose precision counts bytes and
# halves a multi-byte glyph. The loops set variables rather than fork a subshell per character.
# Sourced, never executed:  . "${CLAUDE_PLUGIN_ROOT}/scripts/lib/width.sh"

BIONIC_LINE_WIDTH=100

# printf pads bytes; a terminal lays out columns. Each glyph bionic prints outside ASCII is replaced by as many ASCII
# characters as it takes columns before `${#s}` counts, so the measure needs no locale. The set is closed: a glyph
# outside it measures its bytes, so its column pads short and a fold comes a word early, never a line too long.
_bionic_cols_into() {  # <string> — sets BIONIC_COLS; no subshell, for the loop below
  local s="${1:-}"
  s="${s//✓/.}"; s="${s//✗/.}"; s="${s//–/.}"; s="${s//—/.}"
  s="${s//≥/.}"; s="${s//…/.}"; s="${s//·/.}"
  s="${s//§/.}"; s="${s//“/.}"; s="${s//”/.}"
  s="${s//×/.}"
  s="${s//→/.}"; s="${s//•/.}"
  # The variation selector U+FE0F that turns ✖ into ✖️ takes no column, so it goes first.
  s="${s//️/}"
  s="${s//✅/..}"; s="${s//⬜/..}"; s="${s//✖/..}"; s="${s//❔/..}"; s="${s//➖/..}"
  BIONIC_COLS="${#s}"
}

bionic_cols() {  # <string> -> its width in terminal columns
  _bionic_cols_into "${1:-}"
  printf '%s' "$BIONIC_COLS"
}

# One whole UTF-8 character off the front of a string, a lead byte and its continuation bytes, into BIONIC_CH, the rest
# into BIONIC_REST. The caller pins `LC_ALL=C` first, since under UTF-8 `${s:0:1}` is already whole. Empty in, empty out.
_bionic_char_into() {  # <string> — sets BIONIC_CH / BIONIC_REST
  BIONIC_CH="${1:0:1}"; BIONIC_REST="${1:1}"
  while [ -n "$BIONIC_REST" ]; do
    case "$BIONIC_REST" in
      [$'\200'-$'\277']*) BIONIC_CH="${BIONIC_CH}${BIONIC_REST:0:1}"; BIONIC_REST="${BIONIC_REST:1}" ;;
      *) break ;;
    esac
  done
}

# One string held inside a column budget, elided with `…` when it does not fit. A budget of 0 or less is unbounded,
# so a caller whose prefix ate the line still gets its content.
bionic_trunc() {  # <string> <column-budget> -> string
  # `LC_ALL=C` is this function's own, so every operation is bytes whatever the caller's locale. One walk from the
  # front, a running sum of each character's width, stopping one character past the budget.
  local s="${1:-}" max="${2:-0}" want rest ch r sum=0 off=0 keep=0
  local LC_ALL=C
  [ "$max" -gt 0 ] || { printf '%s' "$s"; return 0; }
  # One column of the budget goes to the ellipsis.
  want=$(( max - 1 )); [ "$want" -gt 0 ] || want=0
  rest="$s"
  while [ -n "$rest" ]; do
    _bionic_char_into "$rest"; ch="$BIONIC_CH"; r="$BIONIC_REST"
    if [ "${#ch}" -eq 1 ]; then
      sum=$(( sum + 1 ))
    else
      _bionic_cols_into "$ch"; sum=$(( sum + BIONIC_COLS ))
    fi
    # Past the budget: the cut is the longest prefix that left the ellipsis its column.
    [ "$sum" -le "$max" ] || { printf '%s…' "${s:0:keep}"; return 0; }
    off=$(( off + ${#ch} ))
    [ "$sum" -le "$want" ] && keep="$off"
    rest="$r"
  done
  # The walk reached the end inside the budget: the string fits, whole.
  printf '%s' "$s"
}

# A whole row from a fixed prefix and a free-form tail, its budget computed from the real prefix. A bionic row ends with
# the command to type, so the third argument is printed whole and the tail absorbs the shortfall.
bionic_line() {  # <prefix> <tail> [<instruction that must survive>]
  local prefix="${1:-}" tail="${2:-}" keep="${3:-}" room budget
  _bionic_cols_into "$prefix"; room=$(( BIONIC_LINE_WIDTH - BIONIC_COLS ))
  _bionic_cols_into "$keep";   budget=$(( room - BIONIC_COLS ))
  if [ -z "$keep" ] || [ "$budget" -lt 1 ]; then
    # Nothing to protect, or no room for it: one bound over the whole tail, since a cut instruction beats a wrapped line.
    printf '%s%s' "$prefix" "$(bionic_trunc "${tail}${keep}" "$room")"
    return 0
  fi
  printf '%s%s%s' "$prefix" "$(bionic_trunc "$tail" "$budget")" "$keep"
}

# ── The third answer to too wide: fold it ──
# A card's free-text cell is the display, so it folds: every word kept, the overflow on continuation lines. card.sh owns
# the layout; the measure is the cut's, so a fold and a cut agree on one string.

# The first whole characters of a string that fit a column budget, into BIONIC_HEAD, and the rest into BIONIC_TAIL.
_bionic_head_cols() {  # <string> <column-budget> — sets BIONIC_HEAD / BIONIC_TAIL
  local s="${1:-}" max="${2:-1}"
  local LC_ALL=C
  local ch r
  BIONIC_HEAD=""; BIONIC_TAIL="$s"
  while [ -n "$BIONIC_TAIL" ]; do
    # One whole character: under `LC_ALL=C` a single-byte step would land inside a glyph.
    _bionic_char_into "$BIONIC_TAIL"; ch="$BIONIC_CH"; r="$BIONIC_REST"
    _bionic_cols_into "${BIONIC_HEAD}${ch}"
    [ "$BIONIC_COLS" -le "$max" ] || break
    BIONIC_HEAD="${BIONIC_HEAD}${ch}"
    BIONIC_TAIL="$r"
  done
  # One character always goes: a glyph wider than the whole budget would otherwise take nothing and never end the loop.
  if [ -z "$BIONIC_HEAD" ] && [ -n "$BIONIC_TAIL" ]; then
    _bionic_char_into "$BIONIC_TAIL"
    BIONIC_HEAD="$BIONIC_CH"; BIONIC_TAIL="$BIONIC_REST"
  fi
}

# One string folded to lines no wider than a column budget, on word boundaries; whitespace runs collapse to one space,
# a word wider than the budget is split rather than dropped, an empty string is one empty line. 0 or less is unbounded.
bionic_wrap() {  # <string> <column-budget> -> the folded lines, one per line
  local s="${1:-}" max="${2:-0}"
  local LC_ALL=C
  local out="" line="" word rest cand
  case "$max" in ''|*[!0-9-]*) max=0 ;; esac
  [ "$max" -gt 0 ] || { printf '%s\n' "$s"; return 0; }
  rest="$s"
  while [ -n "$rest" ]; do
    case "$rest" in
      ' '*|'	'*) rest="${rest#?}"; continue ;;
    esac
    word="${rest%%[ 	]*}"
    rest="${rest#"$word"}"
    if [ -z "$line" ]; then cand="$word"; else cand="${line} ${word}"; fi
    _bionic_cols_into "$cand"
    if [ "$BIONIC_COLS" -le "$max" ]; then line="$cand"; continue; fi
    # The word does not fit beside what the line already holds: close the line.
    if [ -n "$line" ]; then out="${out}${line}
"; line=""; fi
    # …and if it does not fit alone either, split it at the budget, whole characters at a time.
    _bionic_cols_into "$word"
    while [ "$BIONIC_COLS" -gt "$max" ]; do
      _bionic_head_cols "$word" "$max"
      out="${out}${BIONIC_HEAD}
"
      word="$BIONIC_TAIL"
      _bionic_cols_into "$word"
    done
    line="$word"
  done
  printf '%s%s\n' "$out" "$line"
}
