#!/bin/bash
# payload/scripts/lib/alias.sh — the regression's old "floor" spellings: what is still read, and
# what is refused. A record already written stays valid, so readers keep an old spelling a plan
# carries; one a person types or a config file holds is refused with a sentence naming the new one.
#
#   ALIAS_MAP   plan-read rows, read silently (alias_read, alias_alt, alias_awk_norm)
#   ALIAS_GONE  typed and config rows, refused: `<old as written> is gone; write <new as written>`
# `reads` is in both. No production line outside this file spells an old token.
#
# Sourced, never executed. bash 3.2.

# <kind>|<old>|<new>|<old as written>|<new as written>
ALIAS_MAP='kind|floor|regression|kind=floor|kind=regression
reads|proof:floor|proof:regression|proof:floor|proof:regression
born|floor|regression|born: floor|born: regression
born-of|floor|regression|of=floor|of=regression'

ALIAS_GONE='verb|floor-run|regression-run|floor-run|regression-run
proof-kind|floor|regression|proof-add floor|proof-add regression
born-operand|floor:|regression:|--born floor:|--born regression:
reads|proof:floor|proof:regression|proof:floor|proof:regression
config|floor|regression-command|floor:|regression-command:
rigor-key|rigor-floor|rigor-minimum|rigor-floor:|rigor-minimum:'


# alias_read <kind> <value> -> ALIAS_TOKEN, the value's canonical spelling. Silent.
alias_read() {
  local k="${1:-}" v="${2:-}" mk mo mn mos mns
  ALIAS_TOKEN="$v"
  while IFS='|' read -r mk mo mn mos mns; do
    [ "$mk" = "$k" ] && [ "$mo" = "$v" ] || continue
    ALIAS_TOKEN="$mn"
    return 0
  done <<ALIAS_MAP_EOF
$ALIAS_MAP
ALIAS_MAP_EOF
  return 0
}

# alias_spellings <kind> -> the new spelling, then each old one, one per line.
alias_spellings() {
  local k="${1:-}" mk mo mn mos mns first=""
  while IFS='|' read -r mk mo mn mos mns; do
    [ "$mk" = "$k" ] || continue
    [ -n "$first" ] || { first=1; printf '%s\n' "$mn"; }
    printf '%s\n' "$mo"
  done <<ALIAS_MAP_EOF
$ALIAS_MAP
ALIAS_MAP_EOF
}

# alias_alt <kind> -> the spellings as one ERE alternation, `new|old…`, for a reader's pattern.
alias_alt() {
  alias_spellings "${1:-}" | paste -sd'|' -
}

# alias_awk_norm <kind> <awk variable> -> awk statements that set the variable to its canonical
# spelling, pasteable anywhere; for `reads`, the `live:` form too.
alias_awk_norm() {
  local k="${1:-}" var="${2:-}" mk mo mn mos mns
  while IFS='|' read -r mk mo mn mos mns; do
    [ "$mk" = "$k" ] || continue
    printf ' if (%s == "%s") %s = "%s";' "$var" "$mo" "$var" "$mn"
    [ "$k" != reads ] || printf ' if (%s == "live:%s") %s = "live:%s";' "$var" "$mo" "$var" "$mn"
  done <<ALIAS_MAP_EOF
$ALIAS_MAP
ALIAS_MAP_EOF
  printf ' '
}


ALIAS_GONE_SAID=""

# _alias_gone_row <kind> <old> -> exit 0 and ALIAS_GONE_SAID set when <old> is gone; else exit 1.
_alias_gone_row() {
  local k="${1:-}" v="${2:-}" mk mo mn mos mns
  ALIAS_GONE_SAID=""
  [ -n "$v" ] || return 1
  while IFS='|' read -r mk mo mn mos mns; do
    [ "$mk" = "$k" ] && [ "$mo" = "$v" ] || continue
    ALIAS_GONE_SAID="$mos is gone; write $mns"
    return 0
  done <<ALIAS_GONE_EOF
$ALIAS_GONE
ALIAS_GONE_EOF
  return 1
}

# alias_gone <kind> <value> -> exit 0 and ALIAS_GONE_SAID when <value> is an old spelling; else 1.
alias_gone() {
  _alias_gone_row "${1:-}" "${2:-}"
}

# alias_gone_text <kind> <text> -> exit 0 and the sentence when a line of <text> opens with the
# old key whole, `<key>:`; else exit 1. The value is never read.
alias_gone_text() {
  local k="${1:-}" text="${2:-}" mk mo mn mos mns
  ALIAS_GONE_SAID=""
  while IFS='|' read -r mk mo mn mos mns; do
    [ "$mk" = "$k" ] || continue
    if printf '%s\n' "$text" | awk -v k="$mo" '
        { sub(/\r$/, ""); t = $0; sub(/^[ \t]+/, "", t) }
        index(t, k) == 1 { r = substr(t, length(k) + 1); sub(/^[ \t]+/, "", r); if (substr(r, 1, 1) == ":") { found = 1; exit } }
        END { exit found ? 0 : 1 }'; then
      ALIAS_GONE_SAID="$mos is gone; write $mns"
      return 0
    fi
  done <<ALIAS_GONE_EOF
$ALIAS_GONE
ALIAS_GONE_EOF
  return 1
}
