#!/bin/bash
set +x +v
# tests/lib/copies.sh <base> <tip> — the one home of "a copy of text" in this repository: what a range adds that
# already stands, in the code or in the tests, and whether the person approved it.
#
# THE RULE COUNTS SITES, never a diff's added lines. Every tracked `.sh` file of both trees is read, links aside. A
# line is read with its indent and trailing blanks stripped; blank lines and lines that open with `#` are set aside.
#   a run      every window of six such lines in a file, unless five of them are a closer or under six characters
#   a message  the first quoted operand of a printer (echo, printf, die, say, refuse, _wt_refuse, warn), 60 or more
#              characters once blanks are gone
# A window or a message whose sites rose from <base> to <tip> and stand at two or more at <tip> is a copy the range
# added: a copy that stood at the base rose by nothing, and a block moved from one file to another raises nothing.
# Risen windows next to each other at a site are one run, and a run is a copy only at two sites or more, so one text
# repeated in a single block is no copy. A message whose every site lies inside a run found as a copy is that run's. A copy is named `copy:<12-hex>`, the first twelve of `git hash-object` over its text (a run's lines, newline
# after each; a message and a newline), so its name survives a line shift, a rebase and a move, and a change to its
# text is a new copy. Sites are `<path>:<line>` at <tip>, sorted.
#
# A COPY IS ADMITTED ONLY BY THE PERSON: an approval `copy:<id>` in the log of an open run of the project
# (BIONIC_CHECK_PROJECT, else this checkout's top), written by `session-poker.sh approve copy:<id> '<their words>'`,
# which holds the words to what they typed. The libraries are loaded only when a copy is found.
#
# PRINTS one line per copy not approved, `copy: <n> lines at <site> also stand at <site>[, <site>…] (copy:<id>); …` or
# `copy: the message at <site> is also printed at <site>[, …] (copy:<id>); …`, each saying how it is admitted, and
# exits 1. With none it prints `copies: none added since <base8>`, or `copies: <n> added since <base8>, each approved:
# copy:<id> at <site> = <site>[; …]`, and exits 0. A revision that is no commit, a tree that cannot be read, or an
# approval that cannot be read is one `copies: refused — …` line and exit 2.
#
# Both trees ride one `git cat-file --batch`, each object once, its sites counted by how many paths hold it.
# bash 3.2 (ADR-001). Not part of the shipped plugin.
unset BASH_ENV ENV
set -o pipefail

HERE="$(cd "$(dirname "$0")" && pwd)" || exit 2
cp_refuse() { echo "copies: refused — $1"; exit 2; }
[ $# -eq 2 ] && [ -n "$1" ] && [ -n "$2" ] || cp_refuse "usage: copies.sh <base> <tip>"
revs="$(git rev-parse --verify -q --end-of-options "$1^{commit}" 2>/dev/null)" \
  && revs="$revs $(git rev-parse --verify -q --end-of-options "$2^{commit}" 2>/dev/null)" \
  || cp_refuse "$1 or $2 is no commit here"
base="${revs% *}" tip="${revs#* }"
T="$(mktemp -d "${TMPDIR:-/tmp}/copies.XXXXXX")" || cp_refuse "no scratch directory"
trap 'rm -rf "$T"' EXIT

# cp_list <commit> <B|C> -> `<object> <side> <path>` for each tracked shell file that is a blob of text
cp_list() {
  git ls-tree -r -z "$1" | tr '\0' '\n' | LC_ALL=C awk -F'\t' -v s="$2" '
    { split($1, m, " "); p = substr($0, length($1) + 2)
      if (m[2] == "blob" && m[1] != "120000" && p ~ /\.sh$/) print m[3] " " s " " p }'
}
{ cp_list "$base" B && cp_list "$tip" C; } > "$T/list" || cp_refuse "the trees at ${base:0:8} and ${tip:0:8} cannot be listed"

# The finding lines, `<run|msg> <lines> <text file> <site> <site>…`, the sites sorted, one per copy.
LC_ALL=C awk '!seen[$1]++ { print $1 }' "$T/list" | git cat-file --batch='%(objectname) %(objectsize)' 2>/dev/null \
  | LC_ALL=C awk -v LST="$T/list" -v OUT="$T" '
  BEGIN {
    W = 6; PRN = "(^|[;&|({ \t])(echo|printf|die|say|refuse|_wt_refuse|warn)[ \t]+"
    while ((getline l < LST) > 0) {
      o = substr(l, 1, index(l, " ") - 1); s = substr(l, length(o) + 2, 1); p = substr(l, length(o) + 4)
      if (s == "B") MB[o]++; else { MC[o]++; PS[o] = PS[o] "\034" p }
    }
  }
  function chars(g,   i, n, c) { n = 0; for (i = 1; i <= length(g); i++) { c = substr(g, i, 1); if (c < "\200" || c >= "\300") n++ }; return n }
  function quoted(r,   c, i, q, ch) {  # the quoted operand that opens r, else ""
    while (match(r, /^(-[A-Za-z]+|--)[ \t]+/)) r = substr(r, RLENGTH + 1)
    c = substr(r, 1, 1)
    if (c == "\047") { i = index(substr(r, 2), "\047"); return i ? substr(r, 2, i - 1) : "" }
    if (c != "\"") return ""
    for (i = 2; i <= length(r); i++) {
      ch = substr(r, i, 1)
      if (ch == "\\") { q = q substr(r, i, 2); i++; continue }
      if (ch == "\"") return q
      q = q ch
    }
    return ""
  }
  left <= 0 { o = $1; left = $2 + 1; n = 0; ln = 0; tip = (o in MC); next }
  {
    left -= length($0) + 1; ln++
    t = $0; sub(/^[ \t]+/, "", t); sub(/[ \t\r]+$/, "", t)
    if (t != "" && substr(t, 1, 1) != "#") {
      if (match(t, PRN) && (q = quoted(substr(t, RSTART + RLENGTH))) != "") {
        g = q; gsub(/[ \t]/, "", g)
        if (length(g) >= 60 && chars(g) >= 60) {
          if (o in MB) QB[q] += MB[o]
          if (tip) { QC[q] += MC[o]; QS[q] = QS[q] "\034" o "\035" ln }
        }
      }
      id = LID[t]; if (id == "") { id = LID[t] = ++NL; TX[id] = t; TV[id] = (length(t) < 6 || t ~ /^(fi|done|esac|;;|else|then|do|[{}()]|EOF|[A-Z_]+)$/) }
      n++; cur[n] = id
      if (tip) { K[o, n] = id; LN[o, n] = ln }
      if (n >= W) {
        k = cur[n - W + 1]; v = TV[k]
        for (i = n - W + 2; i <= n; i++) { k = k "," cur[i]; v += TV[cur[i]] }
        if (v < W - 1) { if (o in MB) WB[k] += MB[o]; if (tip) WC[k] += MC[o] }
      }
    }
    if (left <= 0 && tip) NK[o] = n
  }
  function wkey(o, k,   i, s) { s = K[o, k]; for (i = 1; i < W; i++) s = s "," K[o, k + i]; return s }
  function root(k) { while (k in UP) k = UP[k]; return k }
  function before(a, b,   pa, pb) {  # site a sorts before site b: by path, then by line
    pa = a; sub(/:[0-9]+$/, "", pa); pb = b; sub(/:[0-9]+$/, "", pb)
    if (pa != pb) return pa < pb
    return substr(a, length(pa) + 2) + 0 < substr(b, length(pb) + 2) + 0
  }
  function sites(o, ln,   n, a, i, s) { n = split(substr(PS[o], 2), a, "\034"); s = ""; for (i = 1; i <= n; i++) s = s "\034" a[i] ":" ln; return s }
  function emit(kind, lines, text, list,   n, a, i, j, x, f) {
    n = split(substr(list, 2), a, "\034")
    for (i = 2; i <= n; i++) { x = a[i]; for (j = i - 1; j >= 1 && before(x, a[j]); j--) a[j + 1] = a[j]; a[j + 1] = x }
    f = OUT "/t" (++NF_); printf "%s\n", text > f; close(f)
    printf "%s %d %s", kind, lines, f; for (i = 1; i <= n; i++) printf " %s", a[i]; printf "\n"
  }
  END {
    for (o in NK) for (k = 1; k + W - 1 <= NK[o]; k++) {
      x = wkey(o, k)
      if ((x in WC) && WC[x] >= 2 && WC[x] > WB[x] + 0) { R[o, k] = x; if ((o, k - 1) in R) { ra = root(R[o, k - 1]); rb = root(x); if (ra != rb) UP[rb] = ra } }
    }
    for (o in NK) for (k = 1; k + W - 1 <= NK[o]; k++) {
      if (!((o, k) in R) || ((o, k - 1) in R)) continue
      for (e = k; ((o, e + 1) in R); e++) ;
      c = root(R[o, k]); text = TX[K[o, k]]; m = e + W - 1
      for (i = k + 1; i <= m; i++) text = text "\n" TX[K[o, i]]
      L = m - k + 1
      if (!(c in CT) || L > CL[c] || (L == CL[c] && text < CT[c])) { CT[c] = text; CL[c] = L }
      CS[c] = CS[c] sites(o, LN[o, k]); SG[c] = SG[c] "\034" o "\035" LN[o, k] "\035" LN[o, m]
    }
    for (c in CT) {
      if (split(substr(CS[c], 2), a, "\034") < 2) continue
      n = split(substr(SG[c], 2), a, "\034")
      for (j = 1; j <= n; j++) { split(a[j], b, "\035"); for (i = b[2]; i <= b[3]; i++) COV[b[1], i] = 1 }
      emit("run", CL[c], CT[c], CS[c])
    }
    for (q in QC) {
      if (QC[q] < 2 || QC[q] <= QB[q] + 0) continue
      n = split(substr(QS[q], 2), a, "\034"); s = ""; inrun = 1
      for (i = 1; i <= n; i++) { split(a[i], b, "\035"); if (!((b[1], b[2]) in COV)) inrun = 0; s = s sites(b[1], b[2]) }
      if (!inrun) emit("msg", 1, q, s)
    }
  }' > "$T/found" || cp_refuse "the shell files at ${base:0:8} and ${tip:0:8} cannot be read"

if [ ! -s "$T/found" ]; then echo "copies: none added since ${base:0:8}"; exit 0; fi
cut -d' ' -f3 "$T/found" | git hash-object --stdin-paths > "$T/ids" 2>/dev/null || cp_refuse "the copies found cannot be named"

# The open runs whose log may hold the person's approval of a copy, read through the libraries beside this checkout.
lib="$HERE/../../payload/scripts/lib"
for f in run.sh proof.sh; do
  # shellcheck source=/dev/null
  [ -f "$lib/$f" ] && . "$lib/$f" >/dev/null 2>&1 || cp_refuse "the approvals cannot be read: $lib/$f does not load"
done
top="${BIONIC_CHECK_PROJECT:-$(git rev-parse --show-toplevel 2>/dev/null)}"
runs="$(open_runs "$top" 2>/dev/null)" || runs=""

n=0 bad=0 said=""
while read -r kind lines _ first rest <&3 && read -r id <&4; do
  id="${id:0:12}"; n=$((n + 1))
  ok=1
  while IFS= read -r p; do [ -n "$p" ] && proof_approved "$p" "copy:$id" && { ok=0; break; }; done <<< "$runs"
  if [ "$ok" -eq 0 ]; then said="${said:+$said; }copy:$id at $first = ${rest// / = }"; continue; fi
  bad=1
  case "$kind" in
    run) printf 'copy: %s lines at %s also stand at %s' "$lines" "$first" "${rest// /, }" ;;
    *) printf 'copy: the message at %s is also printed at %s' "$first" "${rest// /, }" ;;
  esac
  printf " (copy:%s); call the one home, or ask the person: approve copy:%s '<their words>'\n" "$id" "$id"
done 3< "$T/found" 4< "$T/ids"
[ "$bad" -eq 0 ] || exit 1
echo "copies: $n added since ${base:0:8}, each approved: $said"
