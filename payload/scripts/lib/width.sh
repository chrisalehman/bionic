#!/bin/bash
# width.sh — the one column budget for everything bionic prints: a line the terminal wraps turns one table row into
# two. Too wide is cut (`bionic_trunc`) or folded (`bionic_wrap`) by whole characters, never by `printf '%.*s'`,
# whose precision counts bytes and halves a glyph. The loops set variables, forking nothing per character. Sourced.

BIONIC_LINE_WIDTH=100

# A terminal lays out columns, printf pads bytes: each non-ASCII glyph bionic prints becomes as many ASCII characters
# as it takes columns, so the measure needs no locale. One outside the set measures its bytes: it pads short, never long.
_bionic_cols_into() {  # <string> -> BIONIC_COLS
  local s="${1:-}"
  s="${s//✓/.}"; s="${s//✗/.}"; s="${s//–/.}"; s="${s//—/.}"
  s="${s//≥/.}"; s="${s//…/.}"; s="${s//·/.}"
  s="${s//§/.}"; s="${s//“/.}"; s="${s//”/.}"
  s="${s//×/.}"
  s="${s//→/.}"; s="${s//•/.}"
  # U+FE0F takes no column, so it goes first.
  s="${s//️/}"
  s="${s//✅/..}"; s="${s//⬜/..}"; s="${s//✖/..}"; s="${s//❔/..}"; s="${s//➖/..}"
  BIONIC_COLS="${#s}"
}

bionic_cols() {  # <string> -> its width in terminal columns
  _bionic_cols_into "${1:-}"
  printf '%s' "$BIONIC_COLS"
}

# bionic_chars <string> -> its characters, one byte in each that does not continue a UTF-8 one, in any locale.
bionic_chars() {
  local LC_ALL=C s
  s="${1//[$'\200'-$'\277']/}"
  printf '%s' "${#s}"
}

# _bionic_char_into <string> -> one whole UTF-8 character off its front in BIONIC_CH, the rest in BIONIC_REST; the
# caller pins `LC_ALL=C`.
_bionic_char_into() {
  BIONIC_CH="${1:0:1}"; BIONIC_REST="${1:1}"
  while [ -n "$BIONIC_REST" ]; do
    case "$BIONIC_REST" in
      [$'\200'-$'\277']*) BIONIC_CH="${BIONIC_CH}${BIONIC_REST:0:1}"; BIONIC_REST="${BIONIC_REST:1}" ;;
      *) break ;;
    esac
  done
}

# bionic_trunc <string> <column-budget> -> the string, elided with `…` when it does not fit; 0 or less is unbounded.
bionic_trunc() {
  local s="${1:-}" max="${2:-0}" want rest ch r sum=0 off=0 keep=0
  local LC_ALL=C
  [ "$max" -gt 0 ] || { printf '%s' "$s"; return 0; }
  want=$(( max - 1 )); [ "$want" -gt 0 ] || want=0
  rest="$s"
  while [ -n "$rest" ]; do
    _bionic_char_into "$rest"; ch="$BIONIC_CH"; r="$BIONIC_REST"
    if [ "${#ch}" -eq 1 ]; then
      sum=$(( sum + 1 ))
    else
      _bionic_cols_into "$ch"; sum=$(( sum + BIONIC_COLS ))
    fi
    [ "$sum" -le "$max" ] || { printf '%s…' "${s:0:keep}"; return 0; }
    off=$(( off + ${#ch} ))
    [ "$sum" -le "$want" ] && keep="$off"
    rest="$r"
  done
  printf '%s' "$s"
}

# bionic_line <prefix> <tail> [<instruction>] -> one row: the instruction, the command to type, printed whole and the
# tail cut to fit; with no room, one cut over both, since a cut instruction beats a wrapped line.
bionic_line() {
  local prefix="${1:-}" tail="${2:-}" keep="${3:-}" room budget
  _bionic_cols_into "$prefix"; room=$(( BIONIC_LINE_WIDTH - BIONIC_COLS ))
  _bionic_cols_into "$keep";   budget=$(( room - BIONIC_COLS ))
  if [ -z "$keep" ] || [ "$budget" -lt 1 ]; then
    printf '%s%s' "$prefix" "$(bionic_trunc "${tail}${keep}" "$room")"
    return 0
  fi
  printf '%s%s%s' "$prefix" "$(bionic_trunc "$tail" "$budget")" "$keep"
}

# A card's free-text cell folds: every word kept, by the cut's measure, so a fold and a cut agree on one string.

_bionic_head_cols() {  # <string> <column-budget> -> BIONIC_HEAD, the first characters that fit, BIONIC_TAIL the rest
  local s="${1:-}" max="${2:-1}"
  local LC_ALL=C
  local ch r
  BIONIC_HEAD=""; BIONIC_TAIL="$s"
  while [ -n "$BIONIC_TAIL" ]; do
    _bionic_char_into "$BIONIC_TAIL"; ch="$BIONIC_CH"; r="$BIONIC_REST"
    _bionic_cols_into "${BIONIC_HEAD}${ch}"
    [ "$BIONIC_COLS" -le "$max" ] || break
    BIONIC_HEAD="${BIONIC_HEAD}${ch}"
    BIONIC_TAIL="$r"
  done
  # One character always goes, or a glyph wider than the budget would never end the loop.
  if [ -z "$BIONIC_HEAD" ] && [ -n "$BIONIC_TAIL" ]; then
    _bionic_char_into "$BIONIC_TAIL"
    BIONIC_HEAD="$BIONIC_CH"; BIONIC_TAIL="$BIONIC_REST"
  fi
}

# bionic_wrap <string> <column-budget> -> lines no wider than the budget, on word boundaries, white space one space; a
# word too wide is split, an empty string one empty line; 0 or less is unbounded.
bionic_wrap() {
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
    if [ -n "$line" ]; then out="${out}${line}
"; line=""; fi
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
