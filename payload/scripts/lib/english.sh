#!/bin/bash
# payload/scripts/lib/english.sh — a list of words as prose and a count that agrees with its noun, for every page.
# _ENGLISH_AWK's english_join(a, n, cap) returns a[1..n] as english_list prints them, for words made in awk.
_ENGLISH_AWK='
function english_join(a, n, cap,   i, m, s) {
  m = (n > cap) ? cap : n
  for (i = 1; i <= m; i++) s = s ((i == 1) ? "" : ((i == m && n == m) ? " and " : ", ")) a[i]
  if (n > m) s = s " and " (n - m) " more"
  return s
}
'

english_list() {  # <cap> <word>... -> `A`, `A and B`, `A, B, C and 6 more`; nothing for no word
  local cap="$1"; shift
  awk -v cap="$cap" "$_ENGLISH_AWK"'BEGIN {
    n = ARGC - 1; if (n < 1) exit
    for (i = 1; i <= n; i++) w[i] = ARGV[i]
    print english_join(w, n, cap) }' "$@"
}

english_plural() {  # <n> <singular> <plural> -> `<n> <word>`
  if [ "$1" -eq 1 ]; then printf '1 %s' "$2"; else printf '%s %s' "$1" "$3"; fi
}

english_noun() {  # <n> <singular> <plural> -> the word alone; <singular> only for the string `1`
  if [ "${1:-}" = 1 ]; then printf '%s' "$2"; else printf '%s' "$3"; fi
}
