#!/bin/bash
# tests/lib/lint.sh — the project's static checks, over a whole tree or over the files a row changed.
#   bash tests/lib/lint.sh <root> [<path>...]   each path relative to <root>; with none, read from stdin, one a line
# Prints one `<CHECK> <file>[:<line>] <what>` line per hit and exits 1; 0 when there is none; 2, with the reason on
# stderr, when a check cannot be run. Each check but ONCE is a property of the files it reads, so a run over the files a
# row changed judges that row; ONCE counts sites over the whole tree, so it judges <root> whatever the row changed.
#   EXIT     a hook or payload script whose refusals with no exit are over its line in tests/lib/refusal-exits.ceiling, or under it
#             with the line not lowered; a ceiling line it cannot read, when the row changed that file
#   BP        a writer piped into a reader that quits early where the status is read, not in tests/lib/quitting-readers.allow
#   HEADER    a suite header that lists a section its body lacks, or omits one its body has
#   SETUP     a shared setup (tests/*.prelude.sh) that loads a helper on a line whose status nothing reads
#   STOP      a shared setup or a tests/lib file that calls maker_stop and does not load tests/lib/maker-stop.sh
#   REFUSALS  a refusal call, as payload/scripts/one-reader-check.sh finds one, in a registered hook's own file
#   ONEHOME   a copy of an idiom whose home is elsewhere, as the same check finds one in a changed file, named with its home
#   IDENTITY  a test giving git an identity outside a case marked as its subject, or a file spelling tests/lib/identity.sh's
#   CLOCK     a sleep under 30 s outside a while or until loop; a poll whose timeout is its answer; `# clock-wait: <why>` passes
#   COMMENT   a code file (a shell file outside tests/) whose comment characters are over a third of its executable ones,
#             a larger share than at the first parent of the merge the tree stands at, and more than there: code removed
#             alone adds no comment; no merge, no base, no hit
#   ONCE      a thing the ONCE table holds to one home, spelled again: each site outside its home, or each of the home's
#             when it spells it more often than its rule says; the home alone when it spells it less, and the file is there

set -uo pipefail

# blob_count -> `<tests> <code> <executable> <comment>` over what `git cat-file --batch='%(objectsize) %(rest)'` prints for
# lines `<object> T|C`, T a test file and C a code file; status 1 when a blob is cut short or missing. The one count of a
# blob, which tests/lib/release-check.sh takes by `. lint.sh --count-only`, returning here: a code line opening with a
# hash is comment whole, a first-line interpreter line excepted; else the lexer's trailing comment is. The lexer starts
# each blob afresh.
blob_count() {
  LC_ALL=C awk '
    left <= 0 { if ($2 != "T" && $2 != "C") { bad = 1; next } left = $1 + 1; side = $2; nl = 0
      d = 1; K[1] = "c"; PD[1] = 0; inh = 0; nh = 0; hq = 1; next }
    { left -= length($0) + 1; s = $0; gsub(/[[:space:]]/, "", s); cnt[side] += length(s) }
    side == "T" { next }
    { whole = (++nl == 1 && /^#!/) ? 2 : /^[[:space:]]*#/; if (whole == 1) cm += length(s) }
  '"$_LINE_LEX_AWK"'
    !whole && com != "" { gsub(/[[:space:]]/, "", com); cm += length(com) }
    END { if (bad || left > 0) exit 1; printf "%d %d %d %d\n", cnt["T"], cnt["C"], cnt["C"] - cm, cm }'
}
[ "${1:-}" != --count-only ] || return 0

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  LINT_TMP="$(mktemp -d "${TMPDIR:-/tmp}/lint.XXXXXX")" || { echo "lint.sh: no temporary directory" >&2; exit 2; }
  trap 'rm -rf "$LINT_TMP"' EXIT
fi
if [ -z "${LINT_TMP:-}" ] || [ ! -d "${LINT_TMP:-}" ]; then
  echo "lint.sh: LINT_TMP names no directory" >&2
  return 2 2>/dev/null || exit 2
fi

# exit_roster <root> -> the files EXIT reads: every *.sh under hooks/ and payload/scripts/, sorted
exit_roster() { ( cd "$1" 2>/dev/null && find hooks payload/scripts -name '*.sh' -type f 2>/dev/null | LC_ALL=C sort ); }
# quit_roster <root> -> the files BP reads: the same, and the files of the declared check's closure and this one
quit_roster() {
  ( cd "$1" 2>/dev/null && { find hooks payload/scripts -name '*.sh' -type f
    printf '%s\n' tests/lib/release-check.sh tests/lib/name-scan.sh tests/lib/lint.sh; } 2>/dev/null | LC_ALL=C sort )
}

BLANK_AWK="$LINT_TMP/blank.awk"
cat > "$BLANK_AWK" <<'BLANK_AWK_EOF'
function blank(s,   n, i, c, q, o) {  # quoted text becomes underscores, so a quoted ; | && is not read
  n = length(s); q = ""; o = ""
  for (i = 1; i <= n; i++) {
    c = substr(s, i, 1)
    if (q == "") {
      if (c == "\\") { o = o c substr(s, i + 1, 1); i++; continue }
      if (c == "'" || c == "\"") { q = c; o = o c; continue }
      o = o c
    } else if (c == q) { q = ""; o = o c }
    else if (q == "\"" && c == "\\") { o = o "__"; i++ }
    else o = o "_"
  }
  return o
}
function strip_comment(s,   b, n, i, c, prev) {
  b = blank(s); n = length(b); prev = " "
  for (i = 1; i <= n; i++) {
    c = substr(b, i, 1)
    if (c == "#" && (prev == " " || prev == "\t" || prev == ";" || prev == "") && i > 1) return substr(s, 1, i - 1)
    prev = c
  }
  return s
}
BLANK_AWK_EOF

QUIT_AWK="$LINT_TMP/quit.awk"
cat > "$QUIT_AWK" <<'QUIT_AWK_EOF'
# QUITTING READERS. A writer piped into a reader that quits early (grep -q, -l or -m, head, an awk that
# exits) is sent SIGPIPE once its output outruns the 64 KB pipe buffer; under pipefail the pipeline then
# reports the writer's 141, and a test of its status reads a present line as absent.
#
# Run once per file with -v ALLOW=<allow file> -v ROSTER=<file listing every path swept>, the file's path
# relative to the root as its one argument. -v REPORT=1 on a run over /dev/null prints the allow file's
# own faults. Prints
#   Q<TAB><path>:<line><TAB><the logical line>      a site neither allowed nor excused
#   A<TAB><allow line number><TAB><what is wrong>   an allow line that is refused
function open_sq(s,   n, i, c, q) {  # does s end inside a single-quoted string
  n = length(s); q = ""
  for (i = 1; i <= n; i++) {
    c = substr(s, i, 1)
    if (q == "'") { if (c == "'") q = ""; continue }
    if (q == "\"") { if (c == "\\") i++; else if (c == "\"") q = ""; continue }
    if (c == "\\") { i++; continue }
    if (c == "'" || c == "\"") q = c
  }
  return q == "'"
}
# s starts right after a pipe: 0 not a quitting reader, 1 a predicate (grep -q, -l), 2 a limiter
function reader(s,   rest, n, i, t, prog) {
  sub(/^[ \t]+/, "", s)
  while (match(s, /^(env|LC_ALL=[A-Za-z0-9_.]+|LANG=[A-Za-z0-9_.]+)[ \t]+/)) s = substr(s, RLENGTH + 1)
  sub(/^(\/usr\/bin\/|\/bin\/)/, "", s)
  if (match(s, /^(grep|egrep|fgrep)[ \t]/)) {
    n = split(substr(s, RLENGTH + 1), T, /[ \t]+/)
    for (i = 1; i <= n; i++) {
      t = T[i]
      if (t == "") continue
      if (t == "--") break
      if (t == "--quiet" || t == "--silent" || t == "--files-with-matches") return 1
      if (t ~ /^--max-count/) return 2
      if (t ~ /^--/) continue
      if (t ~ /^-[A-Za-z0-9]/) {
        if (t ~ /^-[A-Za-z]*[ql]/) return 1
        if (t ~ /^-[A-Za-z]*m/) return 2
        if (t == "-e" || t == "-f") i++
        continue
      }
      break
    }
    return 0
  }
  if (s ~ /^head([ \t]|$)/) return 2
  if (match(s, /^(awk|gawk|mawk)[ \t]/)) {
    prog = s
    gsub(/END[ \t]*\{[^}]*\}/, "", prog)
    return (prog ~ /(^|[^A-Za-z0-9_])exit([^A-Za-z0-9_]|$)/) ? 2 : 0
  }
  return 0
}
# Is the status of the pipeline whose reader starts at `rest` (the text from the reader on) consumed?
# before is the text ahead of the pipe. Inside a command substitution the status is the assignment's,
# so it counts only when the substitution is the value of an assignment and && or || follows it.
function consumed(before, rest, nxt,   b, n, i, c, d, tail, cut, inside, pre) {
  b = blank(rest); n = length(b); d = 0; inside = 0; cut = n + 1
  for (i = 1; i <= n; i++) {
    c = substr(b, i, 1)
    if (c == "(") d++
    else if (c == ")") { if (d == 0) { inside = 1; cut = i; break } d-- }
  }
  if (inside) {
    pre = before
    if (!(pre ~ /[A-Za-z_][A-Za-z0-9_]*\+?=\"?[$][(][^$]*$/ || pre ~ /[A-Za-z_][A-Za-z0-9_]*\+?=\"?`[^`]*$/)) return 0
    tail = substr(b, cut + 1)
  } else tail = b
  sub(/;[ \t]*(then|do)([ \t;]|$).*/, " THEN ", tail)
  sub(/;.*/, "", tail)
  if (tail ~ /THEN/) return 1
  if (tail ~ /&&/) return 1
  if (tail ~ /[|][|]/ && tail !~ /[|][|][ \t]*(true|:)([ \t)]|$)/) return 1
  if (tail ~ /[$][?]/) return 1
  if (tail ~ /^[ \t]*$/ && nxt ~ /^[ \t]*(then|do)([ \t;]|$)/) return 1
  if (nxt ~ /^[ \t]*[A-Za-z_][A-Za-z0-9_]*=[$][?]/ || nxt ~ /^[ \t]*(if|\[\[?)[^#]*[$][?]/) return 1
  return 0
}
BEGIN {
  nallow = 0
  while ((getline al < ALLOW) > 0) {
    alno++
    if (al ~ /^[ \t]*(#|$)/) continue
    reason = ""; entry = al
    k = index(al, " # ")
    if (k > 0) { entry = substr(al, 1, k - 1); reason = substr(al, k + 3) }
    gsub(/^[ \t]+|[ \t]+$/, "", reason)
    c = index(entry, ":")
    if (c == 0) { if (REPORT) printf "A\t%d\tno <path>:<pattern>\n", alno; continue }
    if (reason == "") { if (REPORT) printf "A\t%d\tno reason after a space, a hash and a space\n", alno; continue }
    nallow++; ALNO[nallow] = alno; APATH[nallow] = substr(entry, 1, c - 1); APAT[nallow] = substr(entry, c + 1)
    gsub(/[ \t]+$/, "", APAT[nallow])
  }
  while ((getline r < ROSTER) > 0) IN[r] = 1
  for (a = 1; a <= nallow; a++)
    if (!(APATH[a] in IN)) { if (REPORT) printf "A\t%d\tthe path %s is not in the roster\n", ALNO[a], APATH[a]; APATH[a] = "" }
}
{ P[++nl] = $0 }
END {
  pf = (FILENAME ~ /\/lib\// || FILENAME ~ /^hooks\/poker\//) ? 1 : 0
  for (ln = 1; ln <= nl; ln++)
    if (P[ln] ~ /^[ \t]*set[ \t]/ && P[ln] ~ /pipefail/) pf = 1
  if (!pf) exit
  hd = ""
  for (ln = 1; ln <= nl; ln++) {
    s = P[ln]
    if (hd != "") { t = s; sub(/^\t+/, "", t); if (t == hd) hd = ""; continue }
    if (s ~ /^[ \t]*#/) continue
    start = ln; end = ln
    while (end < nl && end - start < 40 && (s ~ /\\$/ || strip_comment(s) ~ /[|][ \t]*$/ || (s ~ /(awk|gawk|mawk)[ \t]/ && open_sq(s)))) {
      if (s ~ /\\$/) s = substr(s, 1, length(s) - 1)
      end++; s = s " " P[end]
    }
    if (open_sq(s) && end - start >= 40) end = start   # a quote that never closes: read the one line
    if (end == start) s = P[start]
    ln = end
    if (match(s, /<<-?[ \t]*['"]?[A-Za-z_][A-Za-z0-9_]*/) && substr(s, RSTART - 1, 1) != "<" && substr(s, RSTART + 2, 1) != "<") {
      d = substr(s, RSTART, RLENGTH); sub(/^<<-?[ \t]*['"]?/, "", d); hd = d
    }
    s = strip_comment(s)
    if (s !~ /[|]/) continue
    nxt = ""
    for (k = ln + 1; k <= nl; k++) if (P[k] !~ /^[ \t]*$/) { nxt = P[k]; break }
    b = blank(s); n = length(b); site = 0
    for (i = 1; i <= n; i++) {
      if (substr(b, i, 1) != "|") continue
      if (substr(b, i + 1, 1) == "|") { i++; continue }
      if (substr(b, i + 1, 1) == "&") continue
      if (i > 1 && substr(b, i - 1, 1) == "|") continue
      cls = reader(substr(s, i + 1))
      if (cls == 1 && substr(s, i + 1) !~ /[|][|][ \t]*(true|:)([ \t)]|$)/) site = 1
      else if (cls == 2 && consumed(substr(s, 1, i - 1), substr(s, i + 1), nxt)) site = 1
      if (site) break
    }
    if (!site) continue
    ok = 0
    for (a = 1; a <= nallow; a++) if (APATH[a] != "" && APATH[a] == FILENAME && index(s, APAT[a]) > 0) { ok = 1; break }
    if (ok) continue
    printf "Q\t%s:%d\t%s\n", FILENAME, start, s
  }
}
QUIT_AWK_EOF

CLOCK_AWK="$LINT_TMP/clock.awk"
cat > "$CLOCK_AWK" <<'CLOCK_AWK_EOF'
# CLOCK per file, read twice (the first pass learns the polls), -v F=<path>; `# clock-wait: <reason>` passes a line.
function pop() { q = substr(q, 1, length(q) - 1) }
function qend(s,   i, c, t) {  # q, the quotes and $( left open across lines, the innermost last
  for (i = 1; i <= length(s); i++) {
    c = substr(s, i, 1); t = substr(q, length(q))
    if (t == "'") { if (c == "'") pop() }
    else if (c == "\\") i++
    else if (c == "$" && substr(s, i + 1, 1) == "(") { q = q "("; i++ }
    else if (t == "\"") { if (c == "\"") pop() }
    else if (c == "'" || c == "\"") q = q c
    else if (t == "(" && c == ")") pop()
  }
}
function hit(m) { if (pass == 2 && !ex) print "CLOCK " F ":" FNR " " m }
BEGIN { poll["wait_for"] = poll["wait_ticks"] = 1; PA = "a fixed pause waits on the clock"; TO = "a poll's timeout is its answer" }
FNR == 1 { pass = NR == FNR ? 1 : 2; d = 0; hd = q = fn = "" }
hd != "" { t = $0; gsub(/^[ \t]+|[ \t]+$/, "", t); if (t == hd) hd = ""; next }
{
  if (q == "" && $0 ~ /^[ \t]*#/) next
  p = substr(q, length(q)) == "'" ? "'" : ""; s = strip_comment(p $0); b = blank(s); qend(substr(s, length(p) + 1))
  ex = substr(p $0, length(s) + 1) ~ /^#[ \t]*clock-wait:[ \t]*[^ \t]/
  if (match(b, /<<-?[ \t]*["']?[A-Za-z_][A-Za-z_0-9]*/) && substr(b, RSTART - 1, 1) != "<") {
    hd = substr(s, RSTART, RLENGTH); gsub(/^<<-?[ \t]*["']?/, "", hd)
  }
  if (fn == "" && match(b, /^[ \t]*[A-Za-z_][A-Za-z_0-9]*[ \t]*\(\)[ \t]*\{/)) {
    fn = substr(b, 1, RLENGTH); gsub(/^[ \t]+|[ \t]*\(\).*/, "", fn); fd = post = arm = 0
  }
  gsub(/[;&|(){}!]/, " & ", b); n = split(b, W, /[ \t]+/); cp = 1; lk = " "; fl = fn
  for (k = 1; k <= n; k++) {
    w = W[k]
    if (w == "") continue
    if (post && w !~ /^[0-9]*>/) lk = lk w " "
    if ((w == "!" && poll[W[k + 1]]) || (w == "expect_false" && (poll[W[k + 1]] || poll[W[k + 2]]))) hit(TO)
    if (cp && (w == "while" || w == "until" || w == "for")) {
      kind = w == "for" ? "f" : "w"; ck = ""
      for (m = k + 1; m <= n && W[m] !~ /^[;&|(){}]$/; m++) if (W[m] != "" && W[m] != "!" && W[m] !~ /^[0-9]*>/) ck = ck " " W[m]
    }
    else if (cp && w == "do") { K[++d] = kind; C[d] = ck }
    else if (cp && w == "done" && d > 0) { if (K[d] == "w" && poll[fn]) post = 1; d-- }
    else if (cp && w == "sleep") {
      for (j = d; j > 0 && K[j] != "w"; j--) ;
      if (j > 0) { if (fn != "") { poll[fn] = 1; if (C[j] !~ /^ (:|true)$/) FC[fn] = C[j] } }
      else if (W[k + 1] ~ /^["$]/ || (W[k + 1] ~ /^[0-9.]+s?$/ && W[k + 1] + 0 < 30)) hit(PA)
    }
    if (fn != "") { if (w == "{") fd++; else if (w == "}" && --fd <= 0) fn = "" }
    cp = w ~ /^([;&|(){}!]|do|then|else|if|while|until|exec|command)$/ || (cp && w ~ /^[A-Za-z_][A-Za-z_0-9]*=/)
  }
  if (post && FC[fl] != "") {
    f = index(lk, FC[fl] " "); arm = arm || (f && lk ~ / if /)
    if ((arm || f) && (lk ~ / (echo|printf) / || lk ~ / [A-Za-z_][A-Za-z_0-9]*=/)) { hit(TO); arm = 0 }
    if (lk ~ / fi /) arm = 0
  }
}
CLOCK_AWK_EOF

EXIT_VERBS="finding-move known-limits-part landing-report proof-add regression-run release-approval
  release-check release-note reviews-part stop-run task-add"
EXIT_WORDS="adopt amend approve bind extend reply ready resume waive"
EXIT_AWK="$LINT_TMP/exit.awk"
cat > "$EXIT_AWK" <<'EXIT_AWK_EOF'
# REFUSALS AND THEIR EXITS. Run once per file with -v VERBS=<hyphenated verbs> -v WORDS=<one-word verbs>, the
# file's path relative to the root as its one argument. Prints
#   X<TAB><path>:<line><TAB><the site's first 80 columns>   a site that names no exit
#   E<TAB><path>:<line>                                      a site that names one
function dq_open(s,   n, i, c, q) {  # does s end inside a double-quoted string
  n = length(s); q = ""
  for (i = 1; i <= n; i++) {
    c = substr(s, i, 1)
    if (q == "'") { if (c == "'") q = ""; continue }
    if (q == "\"") { if (c == "\\") i++; else if (c == "\"") q = ""; continue }
    if (c == "\\") { i++; continue }
    if (c == "#" && (i == 1 || substr(s, i - 1, 1) ~ /[ \t;]/)) break
    if (c == "'" || c == "\"") q = c
  }
  return q == "\""
}
function names_exit(s,   t, n, i) {
  t = s
  gsub(/[A-Za-z0-9_.-]+ refused (—|--)/, "", t)
  gsub(/REFUSED (—|--) [a-z][a-z-]*( --[a-z-]+)*:/, "REFUSED —", t)
  if (t ~ /session-poker\.sh [a-z]/ || t ~ /card\.sh [a-z]/ || index(t, "spawn-worktree.sh") || index(t, "close-out.sh")) return 1
  if (index(t, "Fix:") || index(t, "next call:") || index(t, "run again:") || index(t, "needs: ")) return 1
  if (index(t, "set fix-cap") || index(t, "decisions rule")) return 1
  n = split(VERBS, V, /[ \t\n]+/)
  for (i = 1; i <= n; i++) if (V[i] != "" && match(t, "(^|[^A-Za-z0-9_-])" V[i] "([^A-Za-z0-9_-]|$)")) return 1
  n = split(WORDS, W, /[ \t\n]+/)
  for (i = 1; i <= n; i++) if (W[i] != "" && match(t, "(^|[^A-Za-z0-9_-])" W[i] " [-<'$`0-9]")) return 1
  return 0
}
{ P[++nl] = $0 }
END {
  hd = ""
  for (ln = 1; ln <= nl; ln++) {
    s = P[ln]
    if (hd != "") { t = s; sub(/^\t+/, "", t); if (t == hd) hd = ""; continue }
    if (s ~ /^[ \t]*#/) continue
    start = ln; end = ln
    while (end < nl && end - start < 40 && (s ~ /\\$/ || dq_open(s))) {
      if (s ~ /\\$/) s = substr(s, 1, length(s) - 1)
      end++; s = s " " P[end]
    }
    if (dq_open(s) && end - start >= 40) { end = start; s = P[start] }   # a quote that never closes: the one line
    ln = end
    if (match(s, /<<-?[ \t]*['"]?[A-Za-z_][A-Za-z0-9_]*/) && substr(s, RSTART - 1, 1) != "<" && substr(s, RSTART + 2, 1) != "<") {
      d = substr(s, RSTART, RLENGTH); sub(/^<<-?[ \t]*['"]?/, "", d); hd = d
    }
    if (s !~ /REFUSED/ && s !~ /refused (—|--)/) continue
    if (match(s, /(^|[;&|({ \t])refuse[ \t]+[a-z"$]/)) { print "E\t" FILENAME ":" start; continue }
    if (!match(s, /(^|[;&|({ \t])(die|block)[ \t]+"/)) continue
    site = substr(s, RSTART); sub(/^[;&|({ \t]/, "", site)
    if (site ~ /^die[ \t]+"( +bash|Usage)/) continue
    nxt = ""
    for (k = end + 1; k <= nl; k++) if (P[k] !~ /^[ \t]*$/) { nxt = P[k]; break }
    if (names_exit(site) || nxt ~ /^[ \t]*pv_next[ \t]/) { print "E\t" FILENAME ":" start; continue }
    site = substr(site, 1, 80); sub(/[\200-\377]+$/, "", site)   # never end on half a character
    printf "X\t%s:%d\t%s\n", FILENAME, start, site
  }
}
EXIT_AWK_EOF
# THE JUDGE. The sweep's rows on stdin, -v CEIL=<ceiling file> -v NAME=<the name the lower line says>. Prints
#   F<TAB><ceiling line number><TAB><what is wrong>     a ceiling line refused
#   O<TAB><path><TAB><count> over ceiling <n>          a file above its ceiling, then each of its sites:
#   S<TAB><path>:<line><TAB><text>
#   L<TAB>lower <NAME>: <path> <count>                 a file below its ceiling, with the number to write
EXIT_JUDGE_AWK="$LINT_TMP/exit-judge.awk"
cat > "$EXIT_JUDGE_AWK" <<'EXIT_JUDGE_EOF'
BEGIN {
  FS = "\t"
  while ((getline l < CEIL) > 0) {
    no++
    if (l ~ /^[ \t]*(#|$)/) continue
    k = index(l, " # "); reason = ""; entry = l
    if (k > 0) { entry = substr(l, 1, k - 1); reason = substr(l, k + 3) }
    gsub(/^[ \t]+|[ \t]+$/, "", reason)
    n = split(entry, f, /[ \t]+/)
    if (n != 2 || f[2] !~ /^[0-9]+$/) { printf "F\t%d\tnot <path> <count>\n", no; continue }
    if (reason == "") { printf "F\t%d\tno reason after a space, a hash and a space\n", no; continue }
    if (f[1] in C) { printf "F\t%d\t%s is named twice\n", no, f[1]; continue }
    C[f[1]] = f[2] + 0
  }
}
$1 == "X" { p = $2; sub(/:[0-9]+$/, "", p); N[p]++; SITES[p] = SITES[p] "S\t" $2 "\t" $3 "\n" }
END {
  for (p in N) {
    c = (p in C) ? C[p] : 0
    if (N[p] > c) { printf "O\t%s\t%d over ceiling %d: give the new site its exit (a verb, needs: <person> — <why>, or a pv_next line)\n", p, N[p], c; printf "%s", SITES[p] }
  }
  for (p in C) if ((p in N ? N[p] : 0) < C[p]) printf "L\tlower %s: %s %d\n", NAME, p, (p in N ? N[p] : 0)
}
EXIT_JUDGE_EOF

exit_sweep() {
  local root="$1" f
  shift
  ( cd "$root" || exit 1
    for f in "$@"; do LC_ALL=C awk -v VERBS="$(tr '\n' ' ' <<< "$EXIT_VERBS")" -v WORDS="$EXIT_WORDS" -f "$EXIT_AWK" "$f"; done )
}
exit_judge() {
  printf '%s\n' "$1" | LC_ALL=C awk -v CEIL="$2" -v NAME="tests/lib/refusal-exits.ceiling" -f "$EXIT_JUDGE_AWK" | LC_ALL=C sort
}

CENSUS_PROG="$LINT_TMP/census-prog.awk"
cat > "$LINT_TMP/census-extract.awk" <<'CENSUS_EXTRACT_EOF'
index($0, "awk '/^[[:space:]]*(setup_)?section") == 1 { on = 1; sub(/^awk '/, "") }
on && (i = index($0, "' tests/<suite>.test.sh")) { print substr($0, 1, i - 1); exit }
on { print }
CENSUS_EXTRACT_EOF
cat > "$LINT_TMP/census-blank.awk" <<'CENSUS_BLANK_EOF'
function opener(line,   i, n, c, top, rest, d, st) {
  n = length(line); st = "c"
  for (i = 1; i <= n; i++) {
    c = substr(line, i, 1); top = substr(st, length(st), 1)
    if (top == "s") { if (c == "'") st = substr(st, 1, length(st) - 1); continue }
    if (c == "\\") { i++; continue }
    if (top == "d") {
      if (c == "\"") st = substr(st, 1, length(st) - 1)
      else if (c == "$" && substr(line, i + 1, 1) == "(") { st = st "c"; i++ }
      continue
    }
    if (c == "#" && (i == 1 || substr(line, i - 1, 1) ~ /[ \t]/)) return ""
    if (c == "'") { st = st "s"; continue }
    if (c == "\"") { st = st "d"; continue }
    if (c == "$" && substr(line, i + 1, 1) == "(") { st = st "c"; i++; continue }
    if (c == ")" && length(st) > 1) { st = substr(st, 1, length(st) - 1); continue }
    if (c == "<" && substr(line, i, 2) == "<<") {
      if (substr(line, i, 3) == "<<<") { i += 2; continue }
      rest = substr(line, i + 2); hdash = 0
      if (substr(rest, 1, 1) == "-") { hdash = 1; rest = substr(rest, 2) }
      sub(/^[ \t]+/, "", rest)
      if (match(rest, /^(\\?'[A-Za-z_0-9]+'|"[A-Za-z_0-9]+"|\\?[A-Za-z_0-9]+)/)) {
        d = substr(rest, 1, RLENGTH); gsub(/['"\\]/, "", d); return d
      }
      i += 1
    }
  }
  return ""
}
{
  if (hd != "") {
    ln = $0
    if (hdash) sub(/^\t+/, "", ln)
    if (ln == hd) hd = ""
    print ""
    next
  }
  hd = opener($0)
  print
}
CENSUS_BLANK_EOF
# A shared setup's line, read with its heredoc bodies blanked by census-blank.awk. A load is `.` or `source` in a command's place; it
# reads its status when the next operator of its statement is `&&`, or a `||` with an exit or a return after it, or when an `if`,
# `elif`, `while` or `until` tests it. Prints `<F>:<line> TAB <text>` for each line holding a load that reads none; with LOADS=1, one
# line per load found.
cat > "$LINT_TMP/setup.awk" <<'SETUP_AWK_EOF'
function flat(s) {
  while (match(s, /\$\([^()]*\)/)) s = substr(s, 1, RSTART - 1) "X" substr(s, RSTART + RLENGTH)
  gsub(/\$\{[^}]*\}/, "V", s); gsub(/"[^"]*"/, "S", s); gsub(/'[^']*'/, "Q", s); gsub(/[0-9]*[<>]&[0-9-]*/, "R", s)
  sub(/(^|[ \t])#.*$/, "", s)
  return s
}
function reads_status(rest,   i, n, c, d) {
  n = length(rest); d = 0
  for (i = 1; i <= n; i++) {
    c = substr(rest, i, 2)
    if (c == "&&") return 1
    if (c == "||") return (substr(rest, i + 2) ~ /(^|[^A-Za-z0-9_])(exit|return)([^A-Za-z0-9_]|$)/)
    c = substr(rest, i, 1)
    if (c == "{" || c == "(") d++
    else if (c == "}" || c == ")") d--
    else if ((c == ";" || c == "&" || c == "|") && d <= 0) {
      if (c == ";" && substr(rest, i + 1) ~ /^[ \t]*[})]/) continue
      return 0
    }
  }
  return 0
}
{
  # a line ending in `\` goes on in the next one: the statement is read whole, at its first line's number
  if (buf == "") { at = FNR; line = $0 } else line = buf " " $0
  if (line ~ /\\$/) { buf = substr(line, 1, length(line) - 1); next }
  buf = ""; s = flat(line)
  while (match(s, /(^[ \t]*|[;&|({!][ \t]*|(^|[^A-Za-z0-9_])(then|do|else|if|elif|while|until)[ \t]+)(\.|source)[ \t]+[^ \t;&|)]+/)) {
    st = RSTART; ln = RLENGTH; m = substr(s, st, ln)
    k = match(m, /(\.|source)[ \t]+[^ \t;&|)]+$/)
    pre = substr(s, 1, st + k - 2); rest = substr(s, st + ln)
    if (LOADS) print F ":" at "\t" line
    else if (pre !~ /(^|[;{(]|(^|[^A-Za-z0-9_])(then|do|else))[ \t]*(if|elif|while|until)[ \t][^;]*$/ && !reads_status(rest)) {
      print F ":" at "\t" line; next
    }
    s = rest
  }
}
SETUP_AWK_EOF
setup_loads() { local f; for f in "$@"; do awk -f "$LINT_TMP/census-blank.awk" "$f" | LC_ALL=C awk -v F="$f" -v LOADS=1 -f "$LINT_TMP/setup.awk"; done; }
setup_refusals() { local f; for f in "$@"; do awk -f "$LINT_TMP/census-blank.awk" "$f" | LC_ALL=C awk -v F="$f" -f "$LINT_TMP/setup.awk"; done; }
stop_refusals() {
  local f at
  for f in "$@"; do
    case "$f" in (maker-stop.sh|*/maker-stop.sh) continue ;; esac
    at="$(awk -f "$LINT_TMP/census-blank.awk" "$f" | LC_ALL=C awk '
      { s = $0; sub(/(^|[ \t])#.*$/, "", s) }
      !done && s ~ /(^|[^A-Za-z0-9_])maker_stop([ \t]|$)/ { print FNR "\t" $0; done = 1 }')"
    [ -n "$at" ] || continue
    case "$(setup_loads "$f" | cut -f2)" in (*maker-stop.sh*) continue ;; esac
    printf '%s:%s\n' "$f" "$at"
  done
}

census_calls() {
  local d f
  d="$(mktemp -d "$LINT_TMP/census-blank.XXXXXX")"
  for f in "$1"/*.test.sh; do
    [ -f "$f" ] || continue
    awk -f "$LINT_TMP/census-blank.awk" "$f" > "$d/${f##*/}"
  done
  ( cd "$d" && LC_ALL=C awk -f "$CENSUS_PROG" ./*.test.sh 2>/dev/null ) \
    | awk '{ loc = $1; kind = $2; key = $0; sub(/^[^ ]+ [^ ]+ §/, "", key); sub(/^\.\//, "", loc); sub(/:[0-9]+$/, "", loc)
             printf "%s\t%s\t%s\n", loc, kind, key }'
}

# header_entries <suite file> -> the keys the suite header lists, one per line: a line of the leading comment block
# that opens `#`, two or more spaces and `§KEY`. A `§` inside a sentence refers to something else and is not a claim.
header_entries() {
  awk 'NR == 1 && /^#!/ { next } /^#/ { print; next } { exit }' "$1" \
    | LC_ALL=C sed -n 's/^#[ ][ ][ ]*§\([A-Za-z0-9][A-Za-z0-9._-]*\).*$/\1/p' \
    | sed 's/[._-]*$//' | LC_ALL=C sort -u
}
# body_keys <census_calls output> <suite file name> -> the keys of the suite's `section` calls, one per line: the
# census key cut again at its first space. A title with no ` — ` or `: ` and more than one word is a sentence, not a
body_keys() {
  printf '%s\n' "$1" | LC_ALL=C awk -F'\t' -v S="$2" '$1 == S && $2 == "section" {
    k = $3; i = index(k, " — "); j = index(k, ": ")
    if (i && (!j || i < j)) k = substr(k, 1, i - 1); else if (j) k = substr(k, 1, j - 1); else if (k ~ /[ \t]/) next
    sub(/[ \t].*$/, "", k); sub(/[.,;:-]*$/, "", k); print k }' | LC_ALL=C sort -u
}
# header_refusals <tests dir> -> one line per suite whose header lists a section its body lacks, or whose body has a
# section its header does not list, naming the suite and both differences. A header that lists none makes no claim.
header_refusals() {
  local f s calls only_h only_b out
  calls="$(census_calls "$1")"
  for f in "$1"/*.test.sh; do
    [ -f "$f" ] || continue
    s="${f##*/}"
    header_entries "$f" > "$LINT_TMP/hdr.keys"
    [ -s "$LINT_TMP/hdr.keys" ] || continue
    body_keys "$calls" "$s" > "$LINT_TMP/bdy.keys"
    only_h="$(LC_ALL=C comm -23 "$LINT_TMP/hdr.keys" "$LINT_TMP/bdy.keys" | sed 's/^/§/' | paste -sd' ' -)"
    only_b="$(LC_ALL=C comm -13 "$LINT_TMP/hdr.keys" "$LINT_TMP/bdy.keys" | sed 's/^/§/' | paste -sd' ' -)"
    out=""
    [ -z "$only_h" ] || out="header lists ${only_h} with no section"
    [ -z "$only_b" ] || out="${out:+$out; }body has ${only_b} with no header entry"
    [ -z "$out" ] || printf '%s: %s\n' "$s" "$out"
  done
}

census_prog() { awk -f "$LINT_TMP/census-extract.awk" "$1" > "$CENSUS_PROG" 2>/dev/null; [ -s "$CENSUS_PROG" ]; }

lint_changed() { /usr/bin/grep -qxF "$1" "$2"; }   # <path> <paths file> -> 0 when the row changed that path

# called by a built name: lint_main runs "lint_$c"
lint_exit() {
  local root="$1" ceil="$1/tests/lib/refusal-exits.ceiling" widen="" rows
  [ -f "$ceil" ] || ceil=/dev/null
  ! lint_changed tests/lib/refusal-exits.ceiling "$2" || widen=1
  { cat "$2"; [ -z "$widen" ] || awk '!/^[ \t]*(#|$)/ { print $1 }' "$ceil"; } | LC_ALL=C sort -u > "$LINT_TMP/exit.want"
  exit_roster "$root" | LC_ALL=C comm -12 - "$LINT_TMP/exit.want" > "$LINT_TMP/exit.swept"
  [ -s "$LINT_TMP/exit.swept" ] || [ -n "$widen" ] || return 0
  # shellcheck disable=SC2046  # one rostered path per line, none with blanks
  rows="$(exit_sweep "$root" $(cat "$LINT_TMP/exit.swept"))"
  exit_judge "$rows" "$ceil" | LC_ALL=C awk -F'\t' -v W="$widen" -v SW="$LINT_TMP/exit.swept" -v CF="$ceil" '
    BEGIN { while ((getline l < SW) > 0) S[l] = 1
            while ((getline l < CF) > 0) { no++; if (l !~ /^[ \t]*(#|$)/) { split(l, c, /[ \t]+/); if (!(c[1] in CL)) CL[c[1]] = no } } }
    $1 == "O" { over[$2] = $3; if (W && ($2 in CL)) print "EXIT tests/lib/refusal-exits.ceiling:" CL[$2] " " $2 " " $3; next }
    $1 == "S" { p = $2; sub(/:[0-9]+$/, "", p); print "EXIT " $2 " " $3 " — " over[p] }
    $1 == "L" { p = $2; sub(/ [0-9]+$/, "", p); sub(/.* /, "", p); if (p in S) print "EXIT " p " " $2 }
    $1 == "F" && W { print "EXIT tests/lib/refusal-exits.ceiling:" $2 " " $3 }'
}

# called by a built name: lint_main runs "lint_$c"
lint_quit() {
  local root="$1" allow="$1/tests/lib/quitting-readers.allow" f
  [ -f "$allow" ] || allow=/dev/null
  quit_roster "$root" > "$LINT_TMP/quit.roster"
  LC_ALL=C comm -12 "$LINT_TMP/quit.roster" "$2" > "$LINT_TMP/quit.swept"
  ( cd "$root" || exit 2
    ! lint_changed tests/lib/quitting-readers.allow "$2" \
      || LC_ALL=C awk -v REPORT=1 -v ALLOW="$allow" -v ROSTER="$LINT_TMP/quit.roster" -f "$BLANK_AWK" -f "$QUIT_AWK" /dev/null
    while IFS= read -r f; do
      [ ! -f "$f" ] || LC_ALL=C awk -v ALLOW="$allow" -v ROSTER="$LINT_TMP/quit.roster" -f "$BLANK_AWK" -f "$QUIT_AWK" "$f"
    done < "$LINT_TMP/quit.swept" ) | LC_ALL=C awk -F'\t' '
    $1 == "Q" { print "BP " $2 " " $3 }
    $1 == "A" { print "BP tests/lib/quitting-readers.allow:" $2 " " $3 }'
}

# called by a built name: lint_main runs "lint_$c"
lint_header() {
  local d="$LINT_TMP/hd/tests" p n=0
  rm -rf "$d"; mkdir -p "$d" || return 2
  while IFS= read -r p; do
    case "$p" in (tests/*/*) continue ;; (tests/*.test.sh) ;; (*) continue ;; esac
    [ ! -f "$1/$p" ] || { cp "$1/$p" "$d/" && n=$((n + 1)); }
  done < "$2"
  [ "$n" -gt 0 ] || return 0
  census_prog "$1/tests/RUBRIC.md" || { echo "lint.sh: HEADER reads sections by tests/RUBRIC.md's command, which $1 does not hold" >&2; return 2; }
  header_refusals "$d" | sed 's|^|HEADER tests/|'
}

# called by a built name: lint_main runs "lint_$c"
lint_setup() {
  local p
  while IFS= read -r p; do
    case "$p" in (tests/*/*) continue ;; (tests/*.prelude.sh) ;; (*) continue ;; esac
    [ ! -f "$1/$p" ] || ( cd "$1" && setup_refusals "$p" )
  done < "$2" | LC_ALL=C awk -F'\t' '{ print "SETUP " $1 " a shared setup loads a helper with no stop: " $2 }'
}

# called by a built name: lint_main runs "lint_$c"
lint_stop() {
  local p
  while IFS= read -r p; do
    case "$p" in (tests/lib/*/*) continue ;; (tests/*.prelude.sh|tests/lib/*.sh) ;; (*) continue ;; esac
    [ ! -f "$1/$p" ] || ( cd "$1" && stop_refusals "$p" )
  done < "$2" | LC_ALL=C awk -F'\t' '{ print "STOP " $1 " a maker stops through maker_stop, which this file does not load: " $2 }'
}

# A registered hook's own file holds no refusal: its words live in the library the hook calls. The registered hooks are read from
# hooks/hooks.json; a changed hooks.json may register any hook, so then every one is read.
# called by a built name: lint_main runs "lint_$c"
lint_refusals() {
  local o="$LINT_TMP/orc" f n=0 out rc all=""
  [ -f "$1/hooks/hooks.json" ] || return 0
  rm -rf "$o"; mkdir -p "$o/hooks" "$o/payload/scripts/lib" || return 2
  # The check rules the kinds the judged tree declares, so a fragment carries the tree's own table; with none it exits 2.
  cp "$1/payload/scripts/lib/log.sh" "$o/payload/scripts/lib/log.sh" 2>/dev/null
  ! lint_changed hooks/hooks.json "$2" || all=1
  for f in "$1"/hooks/*.sh; do
    [ -f "$f" ] || continue
    [ -n "$all" ] || lint_changed "hooks/${f##*/}" "$2" || continue
    cp "$f" "$o/hooks/" && n=$((n + 1))
  done
  [ "$n" -gt 0 ] || return 0
  cp "$1/hooks/hooks.json" "$o/hooks/hooks.json" || { echo "lint.sh: REFUSALS cannot copy $1/hooks/hooks.json" >&2; return 2; }
  out="$(bash "$1/payload/scripts/one-reader-check.sh" "$o" 2>/dev/null)"; rc=$?
  [ "$rc" -le 1 ] || { echo "lint.sh: REFUSALS: $1/payload/scripts/one-reader-check.sh exited $rc" >&2; return 2; }
  printf '%s\n' "$out" | LC_ALL=C awk -F'\t' '$1 == "refusal" { print "REFUSALS " $2 " " $3 " — a registered hook file holds no refusal: say it in the library the hook calls" }'
}

# A copy is a property of its line, so the changed scripts and hooks are copied into a root of their own and judged as the tree would;
# the check prints a refusal only for a count its REFUSING list holds.
# called by a built name: lint_main runs "lint_$c"
lint_onehome() {
  local o="$LINT_TMP/onehome" p n=0 out rc
  [ -f "$1/payload/scripts/one-reader-check.sh" ] || return 0
  rm -rf "$o"; mkdir -p "$o/hooks" "$o/payload/scripts/lib" || return 2
  cp "$1/payload/scripts/lib/log.sh" "$o/payload/scripts/lib/log.sh" 2>/dev/null  # the tree's table, as above
  while IFS= read -r p; do
    case "$p" in (hooks/*.sh|payload/scripts/*.sh) ;; (*) continue ;; esac
    [ -f "$1/$p" ] || continue
    mkdir -p "$o/${p%/*}" && cp "$1/$p" "$o/$p" && n=$((n + 1)) || return 2
  done < "$2"
  [ "$n" -gt 0 ] || return 0
  out="$(bash "$1/payload/scripts/one-reader-check.sh" "$o" 2>"$LINT_TMP/onehome.err")"; rc=$?
  [ "$rc" -le 1 ] || { echo "lint.sh: ONEHOME: $1/payload/scripts/one-reader-check.sh exited $rc" >&2; return 2; }
  printf '%s\n' "$out" | LC_ALL=C awk -F'\t' -v p="one-reader-check: refused — " '
    FILENAME != "-" { if (index($0, p) == 1) r[substr($0, length(p) + 1)] = 1; next }
    $1 ~ /^(load-guard|git-home|field-reader|home)$/ && (($1 " " $2) in r) { print "ONEHOME " $2 " — " $3 }' \
    "$LINT_TMP/onehome.err" -
}

# THE ONCE TABLE: a thing spelled in one place, a rule a line, tab-separated: its name, the number of sites its home
# holds, the home (`-`, no file may spell it), the paths searched (@poker, @libs and @facts are the sets below), the ERE
# of a site, and the rule in words. A site is a line that is no comment. `<refusal>` stands for a refusal's opening: a
# WARN line refuses nothing. A refusal says its sentence through lib/loader.sh, so the call is a site too.
ONCE_POKER="hooks/session-poker.sh hooks/poker"
ONCE_LIBS="payload/scripts/lib/loader.sh payload/scripts/lib/line.sh payload/scripts/lib/proof.sh payload/scripts/lib/said.sh
  payload/scripts/lib/worktree.sh payload/scripts/lib/reader.sh payload/scripts/lib/time.sh payload/scripts/lib/walls.sh
  payload/scripts/lib/units.sh payload/scripts/card.sh payload/scripts/close-out.sh payload/scripts/spawn-worktree.sh
  hooks/poker/judge.sh hooks/preflight-probe.sh"
ONCE_REFUSAL='die "(REFUSED|[a-z-]+ refused) — [^"]*'
cat > "$LINT_TMP/once.tsv" <<'ONCE_TABLE_EOF'
refuse-unread	1	hooks/session-poker.sh	@poker	<refusal>(could not|cannot) be (read|opened)|die "REFUSED — [$][(]bionic_unread[ ]	a record that could not be read is refused in one line
refuse-unwritten	1	hooks/session-poker.sh	@poker	<refusal>((could not|cannot) (be written|be appended|be made|take|write)|took no|no (temporary|scratch))|die "REFUSED — [$][(]bionic_unwritten[ ]	a record that could not be written is refused in one line
refuse-unloaded	1	hooks/session-poker.sh	@poker	<refusal>(cannot be loaded|could not be loaded|did not load)|die "REFUSED — [$][(]bionic_unloaded[ ]	a library that could not be loaded is refused in one line
refuse-no-run	1	hooks/session-poker.sh	@poker	<refusal>(no open run|bound to no open run)	a session with no open run is refused in one line
run-open	1	hooks/session-poker.sh	@poker	POKER_RUN_OPEN:-}" (=|!=) yes	the open run is tested in one function
say-unread	1	payload/scripts/lib/loader.sh	@libs	(could not|cannot) be read	a failed read is worded once
say-unwritten	1	payload/scripts/lib/loader.sh	@libs	(could not|cannot) be (written|appended)	a failed write is worded once
say-unloaded	1	payload/scripts/lib/loader.sh	@libs	(could not|cannot) be loaded|(did|do) not load	an unloaded library is worded once
poker-unread	1	hooks/session-poker.sh	hooks/session-poker.sh	[$][(]bionic_unread[ ]	the poker says a failed read through loader.sh in one helper
poker-unwritten	1	hooks/session-poker.sh	hooks/session-poker.sh	[$][(]bionic_unwritten[ ]	the poker says a failed write through loader.sh in one helper
poker-unloaded	1	hooks/session-poker.sh	hooks/session-poker.sh	[$][(]bionic_unloaded[ ]	the poker says an unloaded library through loader.sh in one helper
user-name	1	payload/scripts/lib/said.sh	@facts	git .*config user[.]name 2>	git's user name is read once, by person_name
clock	1	payload/scripts/lib/time.sh	@facts	date (-u )?[+]%s|time_local -1 %s	the machine's clock is read once, by clock_epoch
events-cat	0	-	@facts	reader_events\(\) \{ cat[ ]	a named log's events are read through reader_lines, never by cat
unplanned-whole	1	payload/scripts/lib/units.sh	@facts	a whole number of unplanned	unplanned-runs is tested as a whole number once, by units_runs_budget
agents-now	1	payload/scripts/lib/agents.sh	@facts payload/scripts/lib/agents.sh	[$]1 == "stopped"	the agents now running are worked out once, by live_agents_now
finding-said	0	-	@facts	"finding" [{] printf .*line_kv\("said"\)	a finding's sentence is read through proof_finding_sentence, never from its item
questions	1	payload/scripts/lib/proof.sh	hooks payload/scripts	(^|[^<A-Za-z])(checks-)?evidence[ |](checks-)?adversarial[ |](checks-)?structure	the review questions are listed once, in PROOF_QUESTIONS
ONCE_TABLE_EOF

# once_rule <rule> -> its line of the table, `<refusal>` written out; 2, and why on stderr, when no rule has the name
once_rule() {
  ONCE_R="$ONCE_REFUSAL" LC_ALL=C awk -F'\t' -v id="$1" '$1 == id { e = $5; i = index(e, "<refusal>")
      if (i) e = substr(e, 1, i - 1) ENVIRON["ONCE_R"] substr(e, i + length("<refusal>"))
      print $1 "\t" $2 "\t" $3 "\t" $4 "\t" e "\t" $6; f = 1 } END { exit !f }' "$LINT_TMP/once.tsv" \
    || { echo "lint.sh: ONCE has no rule ${1:-<none>}" >&2; return 2; }
}
# once_paths <root> <scope word>... -> the scope's paths that <root> holds, one a line
once_paths() {
  local root="$1" w p all=""
  shift
  for w in "$@"; do
    case "$w" in
      (@poker) all="$all $ONCE_POKER" ;;
      (@libs) all="$all $ONCE_LIBS" ;;
      (@facts) all="$all $ONCE_POKER $ONCE_LIBS hooks/stop-orders.sh hooks/session-sweeper.sh" ;;
      (*) all="$all $w" ;;
    esac
  done
  for p in $all; do [ ! -e "$root/$p" ] || printf '%s\n' "$p"; done | LC_ALL=C sort -u
}
# once_sites <root> <rule> -> `<file>:<line>` of each site of the rule under <root>, once though two paths reach it
once_sites() {
  local row scope ere paths
  row="$(once_rule "$2")" || return 2
  IFS=$'\t' read -r _ _ _ scope ere _ <<< "$row"
  # shellcheck disable=SC2086  # the scope's words are paths, none with a blank
  paths="$(once_paths "$1" $scope)"
  [ -n "$paths" ] || return 0
  # shellcheck disable=SC2086  # as above
  ( cd "$1" && LC_ALL=C /usr/bin/grep -rnE -- "$ere" $paths ) | LC_ALL=C /usr/bin/grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' \
    | cut -d: -f1,2 | LC_ALL=C sort -u -t: -k1,1 -k2,2n
  return 0
}
# once_judge <root> [<rule>...] -> one `ONCE <site> <rule> home=<home> — <words>: <why>` a hit, over every rule when none
# is named; 2 for a rule the table lacks
once_judge() {
  local root="$1" r row n home what s
  shift
  # shellcheck disable=SC2046  # the rules' names hold no blank
  [ "$#" -gt 0 ] || set -- $(cut -f1 "$LINT_TMP/once.tsv")
  for r in "$@"; do
    row="$(once_rule "$r")" || return 2
    IFS=$'\t' read -r _ n home _ _ what <<< "$row"
    s="$(once_sites "$root" "$r")" || return 2
    printf '%s\n' "$s" | LC_ALL=C awk -v id="$r" -v n="$n" -v h="$home" -v w="$what" -v hx="$([ ! -f "$root/$home" ] || echo 1)" '
      function hit(at, why) { printf "ONCE %s %s home=%s — %s: %s\n", at, id, (h == "-" ? "none" : h), w, why }
      NF { f = $0; sub(/:[0-9]+$/, "", f); if (f == h) H[++nh] = $0; else O[++no] = $0 }
      END { for (i = 1; i <= no; i++) hit(O[i], h == "-" ? "no file may spell it" : "a copy outside its home")
        c = "the home spells it " nh + 0 " times, the rule " n
        if (h != "-" && nh > n + 0) for (i = 1; i <= nh; i++) hit(H[i], c)
        if (h != "-" && nh < n + 0 && hx) hit(h, c) }'
  done
}

# A count over the whole tree needs the whole tree, so the check reads <root> and not the paths the row changed.
# called by a built name: lint_main runs "lint_$c"
lint_once() { once_judge "$1"; }

# lint_share <root> <path> [<rev>] -> `<executable> <comment>` of the file under <root>, or of its blob at <rev>, by
# blob_count, the one count of a blob; `0 0` when there is none.
lint_share() {
  local n
  n="$(if [ -n "${3:-}" ]; then printf '%s:%s C\n' "$3" "$2" | git -C "$1" cat-file --batch='%(objectsize) %(rest)' 2>/dev/null
    else printf '%s C\n' "$(wc -c < "$1/$2")"; cat "$1/$2"; echo; fi | blob_count)" || n="0 0 0 0"
  set -- $n; echo "$3 $4"
}

# A tree that holds no lexer (payload/scripts/lib/line.sh) or stands at no merge judges nothing; the base is the merge's first parent.
# called by a built name: lint_main runs "lint_$c"
lint_comment() {
  local root="$1" p n=0 cur old x m x0 m0
  [ -f "$root/payload/scripts/lib/line.sh" ] || return 0
  git -C "$root" rev-parse --verify -q 'HEAD^2' >/dev/null 2>&1 || return 0
  while IFS= read -r p; do
    case "$p" in (tests/*) continue ;; (*.sh) ;; (*) continue ;; esac
    [ -f "$root/$p" ] && n=$((n + 1))
  done < "$2"
  [ "$n" -gt 0 ] || return 0
  (
    set +u
    # shellcheck source=/dev/null
    . "$root/payload/scripts/lib/line.sh" >/dev/null 2>&1
    [ -n "${_LINE_LEX_AWK:-}" ] || { echo "lint.sh: COMMENT counts comments by payload/scripts/lib/line.sh's lexer, which $root does not define" >&2; exit 2; }
    while IFS= read -r p; do
      case "$p" in (tests/*) continue ;; (*.sh) ;; (*) continue ;; esac
      [ -f "$root/$p" ] || continue
      cur="$(lint_share "$root" "$p")"; old="$(lint_share "$root" "$p" HEAD^1)"
      x="${cur% *}"; m="${cur#* }"; x0="${old% *}"; m0="${old#* }"
      [ "$m" -gt $((x / 3)) ] || continue
      if [ "$m0" -gt 0 ]; then [ "$m" -gt "$m0" ] && [ $((m * x0)) -gt $((m0 * x)) ] || continue; fi
      echo "COMMENT $p $m/$x over a third and above its base's $m0/$x0"
    done < "$2"
  )
}

# A config write can land in the running tree's shared config. A marked case writes through ${VAR:?}.
# called by a built name: lint_main runs "lint_$c"
lint_identity() {
  local p h="${BASH_SOURCE[0]%/*}/identity.sh"
  [ -f "$h" ] || { echo "lint.sh: no identity at $h" >&2; return 2; }
  while IFS= read -r p; do
    case "$p" in (*.md|tests/lib/identity.sh|tests/reader-exam/samples/*) continue ;; esac
    [ -f "$1/$p" ] || continue
    LC_ALL=C awk -v F="$p" -v H="$h" '
      BEGIN { while ((getline l < H) > 0) if (sub(/^BIONIC_TEST_(NAME|EMAIL)=/, "", l)) I[l] }
      { for (k in I) if (index($0, k)) { print "IDENTITY " F ":" NR " spells the test identity"; next } }
      F !~ /^tests\/.*\.sh$/ || /^[ \t]*#/ { next }
      /config( +--[a-z]+)* +user\.(name|email)[ \t]+[^ \t)|;&<>#2]|-c +user\.(name|email)=|GIT_(AUTHOR|COMMITTER)_(NAME|EMAIL)=([^"$]|"[^$])/ \
        && (!index($0, "# fails-when:") || /config( +--[a-z]+)* +user\./ && !index($0, ":?}")) { print "IDENTITY " F ":" NR " gives git an identity" }' "$1/$p"
  done < "$2"
}

# called by a built name: lint_main runs "lint_$c"
lint_clock() {
  local p
  while IFS= read -r p; do
    case "$p" in (tests/*/*/*) continue ;; (tests/lib/*.sh) ;; (tests/*/*) continue ;; (tests/*.sh) ;; (*) continue ;; esac
    [ ! -f "$1/$p" ] || ( cd "$1" && LC_ALL=C awk -v F="$p" -f "$BLANK_AWK" -f "$CLOCK_AWK" "$p" "$p" )
  done < "$2"
}

lint_main() {  # <root> [<path>...] -> the hits; 0 none · 1 hits · 2 a check could not run
  local root c out hits="" rc=0
  root="$(cd "${1:-}" 2>/dev/null && pwd -P)" || { echo "lint.sh: no root ${1:-<none>}" >&2; return 2; }
  shift
  if [ "$#" -gt 0 ]; then printf '%s\n' "$@"; else cat; fi | awk 'NF' | LC_ALL=C sort -u > "$LINT_TMP/paths"
  for c in exit quit header setup stop refusals onehome identity comment clock once; do
    out="$("lint_$c" "$root" "$LINT_TMP/paths")" || rc=2
    [ -z "$out" ] || hits="${hits}${out}
"
  done
  [ -z "$hits" ] || printf '%s' "$hits"
  [ "$rc" = 2 ] && return 2
  [ -z "$hits" ]
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  lint_main "$@"
  exit $?
fi
