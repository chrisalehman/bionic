#!/bin/bash
# payload/scripts/lib/size.sh — the one count of a project's size, white space left out. Sourced; bash 3.2.

# shellcheck source=/dev/null
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need line.sh line_event

# <size-files> <test-files>, `<lead> TAB <path>` a line -> `<lead><side>` per file counted: T test, W workshop, C shell,
# P python, N mark unknown
size_sides() (
  set -f
  while IFS=$'\t' read -r l f; do
    s=""
    for p in ${1:-*.sh *.bash *.py}; do case "$f" in $p) s=N; break ;; esac; done
    [ -n "$s" ] || continue
    case "$f" in tests/*) s=T ;; tools/*) s=W ;; *.sh|*.bash) s=C ;; *.py) s=P ;; esac
    for p in ${2:-}; do case "$f" in $p) s=T; break ;; esac; done
    printf '%s%s\n' "$l" "$s"
  done
)

# `git cat-file --batch='%(objectsize) %(rest)'` of `<object> [-]<side>` lines, `-` taking away -> `<tests> <code>
# <executable> <comment> <tools>`; 1 a blob missing
size_count() {
  LC_ALL=C awk '
    left <= 0 { if ($2 !~ /^-?[TWCPN]$/) { bad = 1; next } left = $1 + 1; g = sub(/^-/, "", $2) ? -1 : 1; side = $2; nl = 0
      d = 1; K[1] = "c"; PD[1] = 0; inh = 0; nh = 0; hq = 1; py = side == "P"; tq = ""; next }
    { left -= length($0) + 1; s = $0; gsub(/[[:space:]]/, "", s); cnt[side] += g * length(s) }
    side ~ /[TWN]/ { next }
    { whole = (++nl == 1 && /^#!/) ? 2 : !py && /^[[:space:]]*#/; if (whole == 1) cm += g * length(s) }
  '"$_LINE_LEX_AWK"'
    !whole && com != "" { gsub(/[[:space:]]/, "", com); cm += g * length(com) }
    END { if (bad || left > 0) exit 1; c = cnt["C"] + cnt["P"] + cnt["N"]
      printf "%d %d %d %d %d\n", cnt["T"], c, c - cm, cm, cnt["W"] }'
}

# <root> [<base> <commit>]... -> `code:<±n>,comment:<±n>,tests:<±n>,tools:<±n>`, added less removed over every pair; 1
# unread, or the last commit holds no file counted
size_grew() (
  set -o pipefail
  bionic_need roots.sh size_files && sf="$(size_files "$1")" && tf="$(test_files "$1")" || exit 1
  r="$1" t='^{tree}'; shift
  l="$(git -C "$r" rev-parse "${@/%/$t}" 2>/dev/null)" || exit 1
  l="$(printf '%s %s\n' $l | git -C "$r" diff-tree --stdin -r -z --no-renames 2>/dev/null | tr '\0' '\n' | awk '
    /^:[0-7]+ / { o = $1 ~ /^:100/ ? $3 " -" : ""; n = $2 ~ /^100/ ? $4 " " : ""; next }
    { if (o != "") print o "\t" $0; if (n != "") print n "\t" $0; o = n = "" }' | size_sides "$sf" "$tf")" || exit 1
  [ -n "$l" ] || [ -n "$(git -C "$r" ls-tree -r --name-only "${!#}" | sed $'s/^/x\t/' | size_sides "$sf" "$tf")" ] || exit 1
  n="$(printf '%s' "$l${l:+$'\n'}" | git -C "$r" cat-file --batch='%(objectsize) %(rest)' 2>/dev/null | size_count)" || exit 1
  set -- $n
  printf 'code:%+d,comment:%+d,tests:%+d,tools:%+d\n' "$3" "$4" "$1" "$5"
)
