#!/bin/bash
# payload/scripts/lib/size.sh — the one count of a project's size: characters that are not white space, as code,
# comments, tests and tools, over files or over a change. What a comment is, lib/line.sh's lexer says. Sourced; bash 3.2.

# shellcheck source=/dev/null
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need line.sh line_event

# size_sides <size-files> <test-files>, `<lead> TAB <path>` a line -> `<lead><side>` for each file counted: T a test, W
# the workshop, C shell code, P python code, N code whose comment mark the lexer does not know. The patterns are the
# settings' values, blank-split; no size-files names the files whose mark it knows.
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

# size_count -> `<tests> <code> <executable> <comment> <tools>` over what `git cat-file --batch='%(objectsize) %(rest)'`
# prints for lines `<object> [-]<side>`, a blob under a `-` taken away; status 1 when a blob is cut short or missing. A
# shell line opening with a hash is comment whole, a first-line interpreter line excepted; else the lexer's comment is.
# The lexer starts each blob afresh.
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

# size_grew <root> <base> <commit> -> `code:<±n>,comment:<±n>,tests:<±n>,tools:<±n>`, what the change added less what it
# removed; 1 when git cannot read it, or when <commit> holds no file the settings count.
size_grew() (
  set -o pipefail
  bionic_need roots.sh size_files && sf="$(size_files "$1")" && tf="$(test_files "$1")" || exit 1
  l="$(git -C "$1" diff-tree -r -z --no-renames "$2" "$3" -- 2>/dev/null | tr '\0' '\n' | awk '
    /^:[0-7]+ / { o = $1 ~ /^:100/ ? $3 " -" : ""; n = $2 ~ /^100/ ? $4 " " : ""; next }
    { if (o != "") print o "\t" $0; if (n != "") print n "\t" $0; o = n = "" }' | size_sides "$sf" "$tf")" || exit 1
  [ -n "$l" ] || [ -n "$(git -C "$1" ls-tree -r --name-only "$3" | sed $'s/^/x\t/' | size_sides "$sf" "$tf")" ] || exit 1
  n="$(printf '%s' "$l${l:+$'\n'}" | git -C "$1" cat-file --batch='%(objectsize) %(rest)' 2>/dev/null | size_count)" || exit 1
  set -- $n
  printf 'code:%+d,comment:%+d,tests:%+d,tools:%+d\n' "$3" "$4" "$1" "$5"
)
