#!/bin/bash
# payload/scripts/lib/plan-read.sh — the one parser of a plan's header and tables.
# Each reader exits 0 with an answer, 1 with none, 2 when the plan is not a file.
# The header is the leading `---` block; a key's first line answers, one outer quote each side dropped.
# A table is the first under its `## <name>` (either case first letter, then a blank or the end), from the line
# naming the key column to the first non-row. A cell is named by its header, lowercased, blanks as `-`; `\|` is `|`.
# A fenced block is prose. A CR ends a line anywhere.
# The criteria table is `## Test design`, or `## Eval design` whose `Eval type` and `Eval` read as `test-type` and
# `test`; a plan with neither reads the spec its `spec:` names, under the docs root above its `plans/`.
# PLAN_EDIT_HOW ends every line telling a reader to edit the plan. bash 3.2.
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac

PLAN_READ_CRITERIA='Test design|Eval design'
PLAN_EDIT_HOW='by any tool, the shell too; a plan out of shape is refused by name'

# release_row(kind, step, state, counts): a doc row at step 7+ in a state <counts> admits (landed, standing, or any).
_PLAN_READ_RELEASE_AWK='
    function release_row(k, s, st, counts) {
      if (k != "doc" || s !~ /^[0-9]+$/ || s + 0 < 7) return 0
      if (counts == "landed") return st == "landed"
      if (counts == "standing") return st != "dropped"
      return 1
    }'

# walk_row(kind): the one test of which rows are walks. A walk is known by its kind alone, never by its record's name.
# reads_run(questions): whether a review reads the walk and tests: its questions hold evidence, or name none
# and so read every question. Adversarial and structure read the code alone, so they start once the build lands.
_PLAN_READ_WALK_AWK='
    function walk_row(k) { return k == "walk" }
    function reads_run(q) { return q == "" || index("," q ",", ",evidence,") > 0 }'

# plan_reads_run <questions, comma-joined> -> `reads_run` of them.
plan_reads_run() { awk -v q="${1:-}" "$_PLAN_READ_WALK_AWK"'BEGIN { exit !reads_run(q) }'; }

# <plan> -> the id of each walk row (`walk_row`), table order. 0 with one or more, 1 with none, 2 when no file.
plan_walk_rows() {
  [ -f "${1:-}" ] || return 2
  plan_read_rows "$1" Tasks 2>/dev/null | awk -F'\t' "$_PLAN_READ_WALK_AWK"'
    { split("", c); for (k = 1; k <= NF; k++) { e = index($k, "="); c[substr($k, 1, e - 1)] = substr($k, e + 1) } }
    walk_row(c["kind"]) { print c["id"]; f = 1 }
    END { exit !f }'
}

# eol(record, out): the lines one record holds, a CR ending each, and their count.
_PLAN_READ_EOL='
    function eol(rec, out,   n) { sub(/\r$/, "", rec); n = split(rec, out, "\r"); if (!n) { n = 1; out[1] = "" } return n }'

plan_read_header() {  # <plan> [key [all: every line of it]] -> `key=value` lines in the header's order
  [ -f "${1:-}" ] || return 2
  if [ "$1" = "$_PLAN_READ_HELD" ] && [ "${3:-}" != all ]; then
    local v=$'\n'"$_PLAN_READ_HELD_HEAD"
    [ -n "${2:-}" ] || { [ -n "$_PLAN_READ_HELD_HEAD" ] && printf '%s\n' "$_PLAN_READ_HELD_HEAD"; return; }
    case "$v" in *$'\n'"$2="*) v="${v#*$'\n'"$2="}"; printf '%s=%s\n' "$2" "${v%%$'\n'*}" ;; *) return 1 ;; esac
    return 0
  fi
  [ -z "${BIONIC_COUNT:-}" ] || printf 'header plan_read_header\n' 2>/dev/null >>"$BIONIC_COUNT" || :
  awk -v want="${2:-}" -v every="${3:-}" "$_PLAN_READ_EOL"'
    function line(s,   e, k, v) {
      if (++ln == 1) return s != "---"
      if (s == "---") return 1
      e = index(s, ":"); if (e < 2) return 0
      k = substr(s, 1, e - 1); v = substr(s, e + 1)
      gsub(/^[ \t]+|[ \t]+$/, "", k); gsub(/^[ \t]+|[ \t]+$/, "", v)
      if (k ~ /[ \t]/ || ((k in seen) && every != "all") || (want != "" && k != want)) return 0
      sub(/^["\047]/, "", v); sub(/["\047]$/, "", v)
      seen[k] = 1; c++; print k "=" v
      return want != "" && every != "all"
    }
    { m = eol($0, L); for (i = 1; i <= m; i++) if (line(L[i])) exit }
    END { exit !c }' "$1"
}

plan_read_headed() {  # <plan> -> 0 when its first line is `---`, which a header with no key needs to be told apart
  [ -f "${1:-}" ] || return 2
  [ "$1" != "$_PLAN_READ_HELD" ] || { [ "${_PLAN_READ_HELD_LINES%%$'\n'*}" = --- ]; return; }
  awk "$_PLAN_READ_EOL"'
    { eol($0, L); h = (L[1] == "---"); exit }
    END { exit !h }' "$1"
}

# <file> -> its lines, held or read, a CR ending one.
_plan_read_lines() {
  [ -z "$1" ] || [ "$1" != "$_PLAN_READ_HELD" ] || { printf '%s' "$_PLAN_READ_HELD_LINES"; return; }
  [ -z "${BIONIC_COUNT:-}" ] || printf 'parse _plan_read_lines\n' 2>/dev/null >>"$BIONIC_COUNT" || :
  awk '{ sub(/\r$/, ""); gsub(/\r/, "\n"); print }' "$1"
}

# <plan>: later reads of it, but a key's every line, are served from this shell, subshells too. Only a
# reader that writes no plan holds one, inside its judgment's subshell. 1 with no file.
_PLAN_READ_HELD=""; _PLAN_READ_HELD_HEAD=""; _PLAN_READ_HELD_LINES=""
plan_read_hold() {
  _PLAN_READ_HELD=""
  [ -f "${1:-}" ] || return 1
  _PLAN_READ_HELD_HEAD="$(plan_read_header "$1")"
  _PLAN_READ_HELD_LINES="$(_plan_read_lines "$1"; printf x)"; _PLAN_READ_HELD_LINES="${_PLAN_READ_HELD_LINES%x}"
  _PLAN_READ_HELD="$1"
}

# The table walk: `cells` splits a row, head[1..nh] holds the names, `name(i)` column i's, `line()` the
# row as tab-joined `name=value`; the key column is kc. A reader defines `start()` at the header and `row()` per row
# (r[1..rn]), and sets `stop`, never exits: its input is a pipe. Single-quoted: no apostrophe.
# `sec` is a name or several joined by `|`. `fenced(s)` is 1 on and inside a ``` block; call it on every line.
_PLAN_READ_FENCE='
    function fenced(s) { if (s !~ /^[ \t]*```/) return fence; fence = !fence; return 1 }'
_PLAN_READ_NAMED="$_PLAN_READ_FENCE"'
    function cap(s) { return tolower(substr(s, 1, 1)) substr(s, 2) }
    function named1(h, n,   l) { l = length(n); return (cap(substr(h, 1, l)) == cap(n) && (length(h) == l || substr(h, l + 1, 1) ~ /[ \t]/)) }
    function named(h,   m, i, a) { m = split(sec, a, "|"); for (i = 1; i <= m; i++) if (named1(h, a[i])) return 1; return 0 }'
_PLAN_READ_TABLE="$_PLAN_READ_NAMED"'
    function cells(line, out,   n, i) {
      gsub(/\\[|]/, "\001", line); sub(/^[ \t]*[|]/, "", line); sub(/[|][ \t]*$/, "", line)
      n = split(line, out, "|")
      for (i = 1; i <= n; i++) { gsub(/^[ \t]+|[ \t]+$/, "", out[i]); gsub(/\001/, "|", out[i]) }
      return n
    }
    function name(i,   k) { k = tolower(head[i]); gsub(/[ \t]+/, "-", k); return (k == "eval-type") ? "test-type" : (k == "eval") ? "test" : k }
    function line(   i, o, v) { o = ""; for (i = 1; i <= nh; i++) { v = r[i]; gsub(/\t/, " ", v); o = o (i > 1 ? "\t" : "") name(i) "=" v }; return o }
    { sub(/\r$/, "") }
    stop { next }
    fenced($0) { next }
    /^[ \t]*#/ { if (on) { stop = 1; next }; if ($0 ~ /^##[ \t]/) { h = $0; sub(/^##[ \t]+/, "", h); sub(/[ \t]+$/, "", h); on = named(h); seen += on }; next }
    !on { next }
    !/^[ \t]*[|]/ { if (nh) stop = 1; next }
    !nh { nh = cells($0, head); kc = 0; for (k = 1; k <= nh && !kc; k++) if (tolower(head[k]) == tolower(key)) kc = k
      if (!kc) { nh = 0; next }
      start(); next }
    { rn = cells($0, r); if (r[kc] == "" || r[kc] ~ /^[-: ]+$/) next; row() }
    END { exit found ? 0 : seen ? 1 : 3 }'

# <plan> -> the path its `spec:` names, a relative one under the docs root above its `plans/`; 1 none.
plan_read_spec() {
  local spec d
  spec="$(plan_read_header "${1:-}" spec)" || return 1
  spec="${spec#spec=}"
  case "$spec" in /*) ;; *) case "/$1" in */plans/*) d="/$1"; d="${d%/plans/*}"; d="${d#/}"; spec="${d:-.}/$spec" ;; *) return 1 ;; esac ;; esac
  printf '%s\n' "$spec"
}

# <plan> <heading> <key> <want> <reader> -> the walk over the plan, or over its spec when the criteria
# heading is absent (the walk's exit 3).
_plan_read_walk() {
  local rc spec
  _plan_read_lines "$1" | awk -v sec="$2" -v key="$3" -v want="$4" "$5$_PLAN_READ_TABLE"; rc=$?
  [ "$rc" = 3 ] || return "$rc"
  [ "$2" = "$PLAN_READ_CRITERIA" ] && spec="$(plan_read_spec "$1")" || return 1
  [ -f "$spec" ] || return 1
  _plan_read_lines "$spec" | awk -v sec="$2" -v key="$3" -v want="$4" "$5$_PLAN_READ_TABLE"; rc=$?
  [ "$rc" != 3 ] || rc=1
  return "$rc"
}

plan_read_row() {  # <plan> <heading> <column> <value> -> `name=value` per cell, the header's order
  [ -f "${1:-}" ] || return 2
  _plan_read_walk "$1" "${2:-}" "${3:-}" "${4:-}" '
    function start() { }
    function row(   i) {
      if (r[kc] != want) return
      for (i = 1; i <= nh; i++) print name(i) "=" r[i]
      found = stop = 1
    }'
}

plan_read_rows() {  # <plan> <heading> [key] -> per row, its cells as tab-joined `name=value`
  [ -f "${1:-}" ] || return 2
  _plan_read_walk "$1" "${2:-}" "${3:-id}" "" '
    function start() { }
    function row() { print line(); found = 1 }'
}

# _PLAN_MINUTES_AWK: `size_minutes(<size cell>)`, the minutes the cell states, its leading whole number; "" when it
# states none. The one rule a size cell is read by, wherever its row was read.
_PLAN_MINUTES_AWK='
  function size_minutes(s) { return match(s, /^[0-9]+/) ? substr(s, 1, RLENGTH) + 0 : "" }'

# <plan> [<id>] -> `<id><TAB><minutes>` per row whose size cell opens with a whole number, or <id>'s alone; 1 none.
plan_row_minutes() {
  [ -f "${1:-}" ] || return 2
  plan_read_rows "$1" Tasks 2>/dev/null | awk -F'\t' -v want="${2:-}" "$_PLAN_MINUTES_AWK"'
    { split("", c); for (k = 1; k <= NF; k++) { e = index($k, "="); c[substr($k, 1, e - 1)] = substr($k, e + 1) }
      id = c["id"]; m = size_minutes(c["size"]) }
    id == "" || m == "" || (want != "" && id != want) { next }
    { print (want == "" ? id "\t" m : m); f = 1 }
    END { exit !f }'
}

# <plan> <heading> [key] -> `#<TAB>head` and the names, then each row as plan_read_rows prints it, a
# row wider than the header followed by `#<TAB>over<TAB><key cell><TAB><cells>`. 0 with no rows.
plan_read_table() {
  [ -f "${1:-}" ] || return 2
  _plan_read_walk "$1" "${2:-}" "${3:-id}" "" '
    function start(   i, o) { o = "#\thead"; for (i = 1; i <= nh; i++) o = o "\t" name(i); print o; found = 1 }
    function row() { print line(); if (rn > nh) printf "#\tover\t%s\t%d\n", r[kc], rn }'
}

# criteria_of(cell, ids): the criteria a Criterion cell names, split on its commas into ids[1..n]; n, or 0 when the
# cell is empty or any part is not one id (letters, digits, `.`, `_`, `-`). The one rule a Criterion cell is read by:
# the design card refuses a cell it answers 0 for, and the readers below take such a cell whole, as one name.
_PLAN_READ_CRITERIA_AWK='
  function criteria_of(s, ids,   n, i) {
    n = split(s, ids, /[ \t]*,[ \t]*/)
    for (i = 1; i <= n; i++) if (ids[i] !~ /^[A-Za-z0-9._-]+$/) return 0
    return n
  }'

# test_named(cell): 1 with TN_FILE, TN_TITLE, TN_NEW set when a Test cell names `<file> [new] § <title>`; the file the
# last word before the mark holding `.` or `/`, a bare one under tests/; the title cut at ` → ` or a comma.
# section_key(title): its census key (tests/RUBRIC.md). test_human(type): the type or tier of a person's check.
_PLAN_READ_TEST_AWK='
  function test_named(s,   i, n, w, k, t) {
    TN_FILE = TN_TITLE = TN_NEW = ""
    gsub(/`/, " ", s); s = " " s
    i = index(s, " §"); if (!i) return 0
    t = substr(s, i + length(" §")); n = split(substr(s, 1, i - 1), w, /[ \t]+/)
    if (n > 0 && w[n] == "new") { TN_NEW = 1; n-- }
    for (k = n; k >= 1; k--) if (w[k] ~ /[.\/]/ && w[k] !~ /^-/) break
    if (k < 1) { TN_NEW = ""; return 0 }
    TN_FILE = (index(w[k], "/") ? w[k] : "tests/" w[k])
    if ((i = index(t, " → ")) > 0) t = substr(t, 1, i - 1)
    if ((i = index(t, ",")) > 0) t = substr(t, 1, i - 1)
    gsub(/^[ \t]+|[ \t]+$/, "", t)
    if (index(t, "§") == 1) t = substr(t, length("§") + 1)
    if (t == "") { TN_FILE = TN_NEW = ""; return 0 }
    TN_TITLE = t; TN_NEW = TN_NEW + 0
    return 1
  }
  function test_human(t) { t = tolower(t); gsub(/^[ \t]+|[ \t]+$/, "", t); return t == "human" || t == "t4" }
  function section_key(t,   i, j) {
    i = index(t, " — "); j = index(t, ": "); if (j && (!i || j < i)) i = j
    return i ? substr(t, 1, i - 1) : t
  }'

_PLAN_CELL_AWK='
  function cell(k,   i, e) { for (i = 1; i <= NF; i++) { e = index($i, "="); if (substr($i, 1, e - 1) == k) return substr($i, e + 1) } return "" }'

# <plan> -> the criteria table's rows as plan_read_rows prints them, one per criterion: a cell naming several gives
# each its own copy of the row, its `criterion=` that one id; a cell criteria_of cannot read is passed whole.
plan_read_criteria() {
  [ -f "${1:-}" ] || return 2
  _plan_read_walk "$1" "$PLAN_READ_CRITERIA" criterion "" "$_PLAN_READ_CRITERIA_AWK"'
    function start() { }
    function row(   n, j, ids, c) {
      found = 1; c = r[kc]; n = criteria_of(c, ids)
      if (n < 2) { print line(); return }
      for (j = 1; j <= n; j++) { r[kc] = ids[j]; print line() }
      r[kc] = c
    }'
}

# <plan> <criterion> -> its criteria row as `name=value` per cell, the header's order, read through plan_read_criteria;
# 1 none.
plan_read_criterion() {
  [ -f "${1:-}" ] || return 2
  plan_read_criteria "$1" 2>/dev/null | awk -F'\t' -v want="criterion=${2:-}" '
    { for (k = 1; k <= NF && $k != want; k++) ; if (k > NF) next
      for (k = 1; k <= NF; k++) print $k
      f = 1; exit }
    END { exit !f }'
}

# <plan> [test] -> `<criterion><TAB><sum>[<TAB><test cell>]`: a 32-bit hash of its first row
# in the old key words (`eval-type=`, `eval=`) so a sum kept at dispatch matches either spelling.
plan_read_criterion_sums() {
  [ -f "${1:-}" ] || return 2
  plan_read_criteria "$1" 2>/dev/null | LC_ALL=C awk -F'\t' -v ev="${2:-}" "$_PLAN_READ_CRITERIA_AWK"'
    BEGIN { for (i = 1; i < 256; i++) ord[sprintf("%c", i)] = i }
    { c = ""; e = ""
      for (i = 1; i <= NF; i++) { k = index($i, "="); f = substr($i, 1, k - 1)
        if (f == "criterion") c = substr($i, k + 1); else if (f == "test") e = substr($i, k + 1) }
      if (criteria_of(c, x) != 1 || (c in seen)) next; seen[c] = 1
      s = "\t" $0; gsub(/\ttest-type=/, "\teval-type=", s); gsub(/\ttest=/, "\teval=", s); s = substr(s, 2)
      h = 5381; for (i = 1; i <= length(s); i++) h = (h * 33 + ord[substr(s, i, 1)]) % 4294967296
      printf "%s\t%.0f%s\n", c, h, (ev != "" ? "\t" e : ""); n++ }
    END { exit !n }'
}

# <plan> [<criterion>] -> `<criterion><TAB><task ids, or 9>`, at version 15: its Task cell,
# else the Tasks rows whose serves names it.
plan_read_criterion_task() {
  [ -f "${1:-}" ] || return 2
  local v crit tasks=""
  v="$(plan_read_header "$1" canonical_sdlc_version 2>/dev/null)" || v=""
  [ "${v#*=}" = 15 ] || return 1
  crit="$(plan_read_criteria "$1" 2>/dev/null)" || return 1
  case "$crit" in *$'\t'task=*) ;; *) tasks="$(plan_read_rows "$1" Tasks 2>/dev/null)" || return 1 ;; esac
  printf '%s\n\034\n%s\n' "$crit" "$tasks" | awk -F'\t' -v want="${2:-}" "$_PLAN_CELL_AWK"'
    $0 == "\034" { part = 1; next }
    !part { c = cell("criterion"); if (c == "" || (c in seen)) next; seen[c] = 1; ord[++n] = c; t[c] = cell("task"); next }
    { id = cell("id"); s = cell("serves"); gsub(/`/, "", s); m = split(s, a, /[ \t,]+/)
      for (j = 1; j <= m; j++) if (a[j] != "" && index("," sv[a[j]] ",", "," id ",") == 0) sv[a[j]] = sv[a[j]] (sv[a[j]] == "" ? "" : ",") id }
    END { for (i = 1; i <= n; i++) { c = ord[i]; v = (t[c] != "") ? t[c] : sv[c]
            if ((want != "" && c != want) || v !~ /[A-Za-z0-9]/) continue
            print c "\t" v; k++ }
          exit !k }'
}

# <plan> -> at version 15, a line per Task-cell token naming no Tasks row; `9` only as the
# whole value. 0 with faults, 1 with none.
plan_read_criterion_faults() {
  [ -f "${1:-}" ] || return 2
  local v
  v="$(plan_read_header "$1" canonical_sdlc_version)" || return 1
  [ "${v#*=}" = 15 ] || return 1
  { plan_read_rows "$1" Tasks 2>/dev/null; printf '\034\n'; plan_read_criterion_task "$1" 2>/dev/null; } | awk -F'\t' '
    $0 == "\034" { part = 1; next }
    !part { for (i = 1; i <= NF; i++) if (index($i, "id=") == 1) id[substr($i, 4)] = 1; next }
    $2 == "9" { next }
    { m = split($2, a, ",")
      for (j = 1; j <= m; j++) { t = a[j]; gsub(/^[ \t]+|[ \t]+$/, "", t)
        if (!(t in id)) { printf "%s: task %s names no row in the Tasks table; write a task id the table holds, several joined by commas, or 9 alone for the close\n", $1, t; n++ } } }
    END { exit !n }'
}

# <plan> [id] -> per row `<id><TAB>kind<TAB><kind><TAB><waits><TAB><implied>` (<implied>: those no cell
# wrote), then `<id><TAB>wait<TAB><token>` per wait naming no row and `<id><TAB>row<TAB><row><TAB><reads>` per row
# waited on. A read names: a row id, that row; a path, each other row writing it; `head` or `record`, each other row
# writing it that does not read it or stands earlier; `merge`, each integrate row; `proof:<kind>`, each row writing
# that proof; a path, `head` or `record` names a correction row only to a correction or a row at a later step. `live:`
# reads as what it prefixes. An integrate or close row waits on `step:<n>`. A review row that reads the run
# (`reads_run`) waits on each walk and, codeless, each earlier test.
plan_read_waits() {
  [ -f "${1:-}" ] || return 2
  local rows
  rows="$(plan_read_rows "$1" Tasks)" || return 1
  bionic_need units.sh _units_cell_awk || return 2
  printf '%s\n' "$rows" | awk -F'\t' -v want="${2:-}" -v regno="$(_units_regno "$1")" "$_PLAN_READ_RELEASE_AWK$_PLAN_READ_WALK_AWK$(_units_files_awk)$(_units_cell_awk)"'
    function put(i, t,   j) { if (!((i, t) in said)) { said[i, t] = 1; printf "%s\t%s\n", id[i], t } }
    # row(j, o): row i waits on row j by read o; two reads of one row join on one line.
    function row(j, o) {
      if (!(j in rs)) { rr[++nr] = j; rs[j] = o }
      else if (index("," rs[j] ",", "," o ",") == 0) rs[j] = rs[j] "," o
    }
    # past(i, j): a correction j stands after the merge, so no other row at its step or earlier waits on it unasked.
    function past(i, j) { return knd[j] == "correction" && knd[i] != "correction" && stp[i] + 0 <= stp[j] + 0 }
    # writers(t): the rows whose Files write path t, found once per path.
    function writers(t,   j, k, s) {
      if (t in pw) return pw[t]
      s = ""
      for (j = 1; j <= n; j++) for (k = 1; k <= nfe[j]; k++) if (overlap(fe[j, k], t)) { s = s " " j; break }
      pw[t] = s
      return s
    }
    {
      split("", c)
      for (k = 1; k <= NF; k++) { e = index($k, "="); if (!(substr($k, 1, e - 1) in c)) c[substr($k, 1, e - 1)] = substr($k, e + 1) }
      n++; id[n] = c["id"]; stp[n] = c["step"]; knd[n] = c["kind"]; fil[n] = c["files"]; dep[n] = c["deps"]; tsk[n] = c["task"]
      at[id[n]] = n
    }
    END {
      if (want != "" && !(want in at)) exit 1
      for (i = 1; i <= n; i++) if (release_row(knd[i], stp[i])) hasrel = 1
      for (i = 1; i <= n; i++) {
        code[i] = writes_head(fil[i]); m = split(fil[i], a, ",")
        for (k = 1; k <= m; k++) {
          e = a[k]; gsub(/`/, "", e); gsub(/^[ \t]+|[ \t]+$/, "", e); sub(/^\.\//, "", e)
          if (e == "" || e !~ /[\/.*?]/ || e ~ /[ \t]/) continue
          sub(/!$/, "", e); nfe[i]++; fe[i, nfe[i]] = e; if (in_docs(e)) docs[i] = 1
        }
        r = kdef(knd[i], stp[i], tsk[i]); q = ""
        # A review row reads the questions its task cell declares, as `live:head:<q>[+<q>]`.
        if (knd[i] == "review" && (e = index(tsk[i], " · questions: "))) {
          q = substr(tsk[i], e + length(" · questions: ")); e = index(q, " · "); if (e) q = substr(q, 1, e - 1)
          sub(/[^a-z,].*$/, "", q); sub(/,$/, "", q)
          if (q != "") { t = q; gsub(/,/, "+", t); sub(/live:head/, "live:head:" t, r) }
        }
        if (knd[i] == "review" && reads_run(q)) {
          if (!code[i]) for (j = 1; j <= n; j++) if (knd[j] == "test" && stp[j] ~ /^[0-9]+$/ && stp[j] + 0 < stp[i] + 0) r = r ", " id[j]
          for (j = 1; j <= n; j++) if (walk_row(knd[j])) r = r ", " id[j]
        }
        # An approval:release the deps cell already names is not added again.
        if (hasrel && knd[i] == "integrate" && (" " r "," dep[i] ",") !~ /[ \t,]approval:release[ \t]*,/) r = r ", approval:release"
        mr = split(r, a, ","); m = split(r "," dep[i], a, ","); split("", wr1); split("", im1)
        for (k = 1; k <= m; k++) {
          t = a[k]; gsub(/^[ \t]+|[ \t]+$/, "", t)
          '"$_UNITS_READS_NORM"'
          o = t; sub(/^live:/, "", t); sub(/^head:.*/, "head", t)
          if (t !~ /[A-Za-z0-9]/) continue
          nt[i]++; tk[i, nt[i]] = t; rk[i, nt[i]] = o; if (o == "head") rhead[i] = 1; if (o == "record") rrec[i] = 1
          sp[i] = sp[i] (sp[i] == "" ? "" : ",") o
          if (k <= mr) im1[o] = 1; else wr1[o] = 1
        }
        for (o in im1) if (!(o in wr1)) ip[i] = ip[i] (ip[i] == "" ? "" : ",") o
      }
      for (i = 1; i <= n; i++) {
        if (want != "" && id[i] != want) continue
        printf "%s\tkind\t%s\t%s\t%s\n", id[i], knd[i], sp[i], ip[i]
        if ((knd[i] == "integrate" || knd[i] == "close") && stp[i] ~ /^[0-9]+$/) put(i, "wait\tstep:" stp[i])
        nr = 0; split("", rs)
        for (k = 1; k <= nt[i]; k++) {
          t = tk[i, k]; o = rk[i, k]; p = substr(t, 7)
          if (t in at) { row(at[t], o); continue }
          if (t == "head" || t == "record") {
            for (j = 1; j <= n; j++) if (j != i && !past(i, j) && (t == "head" ? code[j] : docs[j]) && (!(t == "head" ? rhead[j] : rrec[j]) || stp[j] + 0 < stp[i] + 0)) row(j, o)
          } else if (t == "merge") {
            for (j = 1; j <= n; j++) if (j != i && knd[j] == "integrate") row(j, o)
          } else if (t ~ /^proof:/) {
            for (j = 1; j <= n; j++) if (j != i && (p == "regression" && (knd[j] == "verify" || knd[j] == "test") || p == "review" && knd[j] == "review")) row(j, o)
          } else if (t !~ /[ \t:!]/ && t ~ /[\/.*?]/) {
            m = split(writers(t), w, " "); for (x = 1; x <= m; x++) if (w[x] != i && !past(i, w[x])) row(w[x], o)
          }
          if (t !~ /^(head|record|merge)$/ && (t ~ /[ \t:!]/ || t !~ /[\/.*?]/)) put(i, "wait\t" t)
        }
        for (x = 1; x <= nr; x++) printf "%s\trow\t%s\t%s\n", id[i], id[rr[x]], rs[rr[x]]
      }
    }'
}

# <plan> -> each name a standing row's task cell declares with ` · before-card: <name>[,<name>]`, once.
plan_before_card() {
  bionic_need units.sh units_rows || return 2
  units_rows "${1:-}" 2>/dev/null | awk -F'\t' 'tolower($10) != "dropped" && index($4, " · before-card: ") {
    s = $4; sub(/.* · before-card: /, "", s); e = index(s, " · "); if (e) s = substr(s, 1, e - 1)
    n = split(s, a, ","); for (k = 1; k <= n; k++) { t = a[k]; gsub(/^[ \t]+|[ \t]+$/, "", t); if (t ~ /^[A-Za-z0-9._-]+$/ && !seen[t]++) print t } }'
}

# <cell> <mark> -> the mark's value
plan_read_mark() {
  local v=" ${1:-} "
  case "$v" in *" · ${2:-}: "*) ;; *) return 1 ;; esac
  v="${v#*" · $2: "}"; v="${v%%" · "*}"; v="${v%"${v##*[! ]}"}"
  [ -n "$v" ] && printf '%s' "$v"
}

# plan_read_section <plan> <id> [key] -> the lines under the first heading whose first word is <id> to the next,
# outer blanks cut, or the first `<key>:` value there. Every task-section reader and writer uses `heading()` here.
_PLAN_READ_SECTION='function heading(s) { sub(/^#+[ \t]+/, "", s); sub(/[ \t].*$/, "", s); sub(/[:.,]+$/, "", s); return s }'
plan_read_section() {
  [ -f "${1:-}" ] || return 2
  [ -n "${2:-}" ] || return 1
  awk -v id="$2" -v key="${3:-}" "$_PLAN_READ_FENCE$_PLAN_READ_SECTION"'
    { sub(/\r$/, ""); f = fenced($0) }
    !f && /^#+[ \t]/ { if (on) exit; if (heading($0) == id) on = found = 1; next }
    !on { next }
    key != "" { if (index($0, key ":") == 1) { v = substr($0, length(key) + 2); gsub(/^[ \t]+|[ \t]+$/, "", v); print v; got = 1; exit }; next }
    /^[ \t]*$/ { if (n) blank++; next }
    { for (; blank > 0; blank--) print ""; print; n++ }
    END { exit !(key == "" ? found : got) }' "$1"
}

# <plan> <name>[|<name>...] -> `<line><TAB><name><TAB><rest>` per `## ` heading a name names.
plan_read_heading() {
  [ -f "${1:-}" ] || return 2
  [ -n "${2:-}" ] || return 1
  _plan_read_lines "$1" | awk -v names="$2" "$_PLAN_READ_NAMED"'
    BEGIN { n = split(names, want, "|") }
    fenced($0) { next }
    /^##[ \t]/ { h = $0; sub(/^##[ \t]+/, "", h); sub(/[ \t]+$/, "", h)
      for (i = 1; i <= n; i++) { sec = want[i]; if (named(h)) { r = substr(h, length(sec) + 1); sub(/^[ \t]+/, "", r); print NR "\t" sec "\t" r; found = 1; break } } }
    END { exit !found }'
}

# A version-15 plan holds what a person wrote; these are the machine's parts the log holds now.
PLAN_READ_GONE_KEYS="abandoned cleaned current approved-by"
PLAN_READ_GONE_SECTIONS="Verification Matrix|SDLC State|Handoff"
PLAN_READ_NINE="id step kind task deps size serves files artifact"

# <plan> -> a line per Tasks cell a version-15 row does not hold.
_plan_read_tasks_shape() {
  _plan_read_lines "$1" | LC_ALL=C awk -v sec=Tasks -v key=id -v nine=" $PLAN_READ_NINE " '
    function start(   i) {
      for (i = 1; i <= nh; i++) if (index(nine, " " name(i) " ") == 0)
        print "line " NR ": the Tasks table holds the cell " name(i) " — a version-15 row is its nine authored cells"
    }
    function row() { }'"$_PLAN_READ_TABLE"
}

# <plan> -> at 15, a line per part it has no place for. 0 with faults, 1 with none.
plan_read_faults() {
  [ -f "${1:-}" ] || return 2
  local v secs cells keys
  v="$(plan_read_header "$1" canonical_sdlc_version)" || return 1
  [ "${v#*=}" = 15 ] || return 1
  secs="$(plan_read_heading "$1" "$PLAN_READ_GONE_SECTIONS" | awk -F'\t' '{
    print "line " $1 ": ## " $2 " — a version-15 plan holds no verification matrix, state or handoff section" }')" || :
  cells="$(_plan_read_tasks_shape "$1")" || :
  keys="$(plan_read_header "$1" | awk -F= -v gone=" $PLAN_READ_GONE_KEYS " 'index(gone, " " $1 " ") {
    print "header key " $1 ": — the log holds this fact now, and the reader answers from no such key" }')" || :
  [ -n "$secs$cells$keys" ] || return 1
  local l; for l in "$secs" "$cells" "$keys"; do [ -z "$l" ] || printf '%s\n' "$l"; done
}

# <plan> [<origin>] -> `<rule> TAB <part>` per write-hook rule broken: at 15, version-15, criterion-task and
# tasks-invalid (<origin> its landing record; a task-scale plan only double and multi-agent); `gone TAB <its approved
# copy, or none is kept>` for a plan gone while its log holds a step neither delivered nor abandoned. 0 faults, 1 none.
plan_shape_faults() {
  local h u=1
  [ -e "${1:-}" ] || { _plan_shape_gone "${1:-}"; return; }
  h=$'\n'"$(plan_read_header "$1")"$'\n'
  case "$h" in *$'\n'canonical_sdlc_version=15$'\n'*) ;; *) return 1 ;; esac
  case "$h" in *$'\n'scale=task$'\n'*) u=0
    case "$h" in *$'\n'rigor=double$'\n'*) case "$h" in *$'\n'multi_agent=true$'\n'*) u=1 ;; esac ;; esac ;; esac
  h="$(_plan_shape_put version-15 "$(plan_read_faults "$1")"; _plan_shape_put criterion-task "$(plan_read_criterion_faults "$1")"
    [ "$u" = 0 ] || ! bionic_need units.sh units_validate || ! units_rows "$1" >/dev/null 2>&1 \
      || _plan_shape_put tasks-invalid "$(units_validate "$1" "${2:-}" 2>/dev/null)"
    _plan_shape_put override "$(plan_override_faults "$1" "${2:-}")")"
  [ -n "$h" ] && printf '%s\n' "$h"
}
# plan_override_faults <plan> [<origin>] -> a line per setting whose lines are not its newest override event's: any
# hand writes a line, only the lead's verb an event.
plan_override_faults() {
  local o="${2:-$1}" h d w s ev have want
  h="$(plan_read_header "$1")" || return 1
  w="$(printf '%s\n' "$h" | awk '$0 ~ /^(regression|rigor)-override=/ { sub(/-override=.*/, ""); print }
    index($0, "design-interview=") == 1 && $0 != "design-interview=true" { print "design-interview" }')"
  bionic_need run.sh _run_lines && bionic_need plan.sh plan_step_document && d="$(plan_step_document "$o" 2)" && [ -n "$d" ] && [ "$d" != "$o" ] \
    && plan_read_header "$d" design-waived >/dev/null && w="${w:+$w }design"
  [ -n "$w" ] || return 1
  ! bionic_need reader.sh reader_facts || ev="$(reader_facts "$o" 2>/dev/null | awk -F'|' "$_READER_AWK"'
    ev() == "override" { printf "%s\t%s\t%s\t%s\n", line_kv("setting"), line_kv("value"), line_kv("by"), line_kv("at") }')"
  for s in $w; do
    case "$s" in design) have="$(plan_read_header "$d" | awk 'index($0, "design-waived=") == 1')" ;;
      *) have="$(printf '%s\n' "$h" | awk -v s="$s" 'index($0, s "=") == 1 || (s != "design-interview" && index($0, s "-override=") == 1)')" ;; esac
    have="$(printf '%s\n' "$have" | sed 's/=/: /')"
    want="$(printf '%s\n' "$ev" | awk -F'\t' -v s="$s" '$1 == s' | { IFS=$'\t' read -r _ v b a && plan_override_lines "$s" "$v" "$b" "$a"; })"
    [ "$have" = "$want" ] && continue
    if [ -z "$want" ]; then printf "%s: no override event of the run's log stands behind this line; only session-poker.sh override %s <value> records one, and prints the line\n" "$s" "$s"
    else printf '%s: the line is not the one the newest override event prints, which is: %s\n' "$s" "$(printf '%s\n' "$want" | paste -sd'|' - | sed 's/|/ · /g')"; fi
  done | awk '{ print } END { exit !NR }'
}
plan_override_lines() {
  local t="by $3 on ${4%%T*}"
  case "$1" in
    design) [ "$2" != waived ] || printf 'design-waived: %s\n' "$t" ;;
    design-interview) printf 'design-interview: %s %s\n' "$2" "$t" ;;
    *) printf '%s: %s\n%s-override: %s\n' "$1" "$2" "$1" "$t" ;;
  esac
}
_plan_shape_put() { [ -z "$2" ] || printf '%s\n' "$2" | awk -v k="$1" 'NF { print k "\t" $0 }'; }
_plan_shape_gone() {
  local log c
  bionic_need reader.sh reader_log || return 1
  log="$(reader_log "$1" 2>/dev/null)" || { bionic_need log.sh log_copy_of && log_copy_of "$1" || return 1; log="$LOG_COPY_LOG"; }
  reader_lines "$log" _plan_shape_gone | awk -F'|' '$1 != "run/v1" { next } $2 == "ev=abandon" { x = 1 } $2 == "ev=step" { s = $0 }
    END { exit !(s != "" && !x && (s !~ /\|n=9(\||$)/ || s ~ /\|delivered=no(\||$)/)) }' 2>/dev/null || return 1
  bionic_need root.sh git_common_dir && c="$(git_common_dir "$1" 2>/dev/null)" \
    && c="$(ls -t "$c/${SEAL_HOME_NAME:-bionic-seal}/${1##*/}".*.approved 2>/dev/null | head -1)"
  printf 'gone\t%s\n' "${c:-none is kept}"
}

PLAN_BUDGETS="code comment tests tools"

plan_size_sum() {  # <kind->, cells on stdin -> `<adds> <removes> <rows stating> <rows>`
  LC_ALL=C awk -v p="$1" '
    function tag(s, w) { if (!match(" " s, "[[:space:]]" p w ":[[:space:]]*[0-9][0-9,]*")) return -1
      s = substr(" " s, RSTART, RLENGTH); sub(/^.*:[[:space:]]*/, "", s); gsub(/,/, "", s); return s + 0 }
    { x = tag($0, "adds"); y = tag($0, "removes"); a += (x > 0) * x; r += (y > 0) * y; k += (x >= 0 || y >= 0); m++ }
    END { print a + 0, r + 0, k + 0, m + 0 }'
}

plan_size_room() {  # <plan> -> `<n> <by>`
  allowance_value "$1" size-room >/dev/null; [ $? -ne 2 ] || return 2
  printf '%s %s\n' "$ALLOWANCE_N" "$ALLOWANCE_BY"
}

# raise_of(): the allowance a raise moves; a row and no allowance is an older run's fix cap, so its log still folds.
_PLAN_RAISE_AWK='
    function raise_of(   a) { a = line_kv("allowance"); return a != "" ? a : (line_kv("row") != "" ? "fix-cap" : "") }'

# allowance_raised [<name>] -> 0 when `approve raise` moves <name>; none: each a line.
allowance_raised() {
  local n
  for n in size-room passes overrun-${PLAN_BUDGETS// / overrun-} live-spend; do
    if [ $# -eq 0 ]; then printf '%s\n' "$n"; elif [ "$n" = "$1" ]; then return 0; fi
  done
  [ $# -eq 0 ]
}

# allowance_value <plan> <name> -> `<n> <raised|approved|plan|rule>`, ALLOWANCE_N, ALLOWANCE_BY; 1 none, 2 unread
allowance_value() {
  local v
  ALLOWANCE_N=0; ALLOWANCE_BY=""
  allowance_raised "${2:-}" || return 1
  [ -f "${1:-}" ] && bionic_need proof.sh proof_facts_at && proof_facts_at "$1" || return 2
  v="$(_proof_facts_awk -F'|' -v a="$2" "$(proof_fact_awk)$_PLAN_RAISE_AWK"'
    ev() == "raise" && raise_of() == a { r = line_kv("to"); rb = line_kv("by") }
    a == "size-room" && ev() == "approval" && line_kv("key") == a { w = line_kv("n"); sb = line_kv("by"); s = 1 }
    END { if (r != "") print r + 0, "raised", rb
      else if (s) print w + 0, "approved", sb }')" || return 2
  if [ -n "$v" ]; then read -r ALLOWANCE_N v ALLOWANCE_BY <<< "$v"; set -- "$ALLOWANCE_N" "$v"
  elif [ "$2" = size-room ]; then printf '0 plan\n'; return 1
  else
    budget_text "$1" || [ $? -ne 2 ] || return 2
    v="$(plan_read_header "$BUDGET_TEXT" "$2")" || { [ "$2" = passes ] || return 1; v=0; BUDGET_SOURCE=rule; }; v="${v#*=}"; v="${v//,/}"
    case "$v" in ''|*[!0-9]*) return 1 ;; esac
    set -- "$((10#$v))" "$BUDGET_SOURCE"
  fi
  ALLOWANCE_N="$1"; printf '%s %s\n' "$1" "$2"
}

# allowance_amended <plan> <kept> -> `moved\t<name>\t<from>\t<to>` per allowance stated otherwise, else `added\t<name>`.
allowance_amended() {
  local k was now
  for k in $(allowance_raised); do
    was="$(plan_read_header "$2" "$k")"; now="$(plan_read_header "$1" "$k")"
    [ "$was" != "$now" ] || continue
    was="${was#*=}"; now="${now#*=}"
    if allowance_value "$1" "$k" >/dev/null; then printf 'moved\t%s\t%s\t%s\n' "$k" "${was:-none}" "${now:-none}"
    else printf 'added\t%s\n' "$k"; fi
  done
  { plan_read_header "$2" starts-raise all; printf '\034\n'; plan_read_header "$1" starts-raise all; } | awk '
    { c = substr($0, 14); v = c; sub(/[ \t].*/, "", c); sub(/^[^ \t]*[ \t]*/, "", v) }
    $0 == "\034" { now = 1; next }
    !now { if (!(c in K)) o[++n] = c; K[c] = v; next }
    { P[c] = v; if (!(c in K)) print "added\tstarts-raise " c; else if (K[c] != v) print "moved\tstarts-raise " c "\t" K[c] "\t" v }
    END { for (i = 1; i <= n; i++) if (!(o[i] in P)) print "moved\tstarts-raise " o[i] "\t" K[o[i]] "\tnone" }'
}

# allowance_over <plan> <name> <to> -> 0 with ALLOWANCE_N, the value <to> is above; 1 none approved, 2 unread, 3 not above.
allowance_over() {
  local was
  was="$(allowance_value "$1" "$2")" || return
  case "${was#* }" in raised|approved|rule) ;; *) return 1 ;; esac
  ALLOWANCE_N="${was%% *}"
  [ "$3" -gt "$ALLOWANCE_N" ] || return 3
}

# allowance_raise <plan> <allowance> <from> <to> <adds> <by> <said> [<row> [<why> [<use> [<via>]]]] -> one raise event;
# 2 refused. <adds> is the minutes the raise adds, a whole number every raise carries; <said> is the person's words, none
# for the orchestrator's own raise; <why> is the reason an orchestrator's raise carries; <use> is the asking call's id;
# <via>, how it was allowed: prompt, screen-off or standing.<n>.
allowance_raise() {
  local log
  case "${3:-}${4:-x}" in *[!0-9]*) return 2 ;; esac
  case "${5:-x}" in *[!0-9]*) return 2 ;; esac
  [ "${6:-}" = orchestrator ] || [ -n "${7:-}" ] || return 2
  bionic_need reader.sh reader_log && bionic_need log.sh log_append && log="$(reader_log "$1")" || return 2
  RUN_LOG="$log" log_append raise "allowance=$2" "from=$3" "to=$4" "by=$6" ${7:+"said=$7"} ${8:+"row=$8"} ${9:+"why=$9"} ${10:+"use=${10}"} ${11:+"via=${11}"} "adds=$5" || return 2
}

_plan_task_cells() {  # <plan or its text> -> each row's task cell
  plan_read_rows "$1" Tasks 2>/dev/null | awk -F'\t' '{ for (i = 1; i <= NF; i++) if (index($i, "task=") == 1) print substr($i, 6) }'
}

plan_budgets() {  # <plan> [<text>] -> `<budget> <amount> <rule|-|?> <stated>` each
  local t="${2:-${1:-}}" room cells k
  [ -f "${1:-}" ] && [ -f "$t" ] || return 2
  room="$(plan_size_room "$1")" || room=0
  cells="$(_plan_task_cells "$t")"
  { plan_read_header "$t" 2>/dev/null
    for k in "" tests- tools-; do printf 'sum %s %s\n' "${k:-code-}" "$(printf '%s\n' "$cells" | plan_size_sum "$k")"; done
  } | awk -v room="${room%% *}" -v order="$PLAN_BUDGETS" '
    /^sum / { k = substr($2, 1, length($2) - 1); amt[k] = $3 - $4; st[k] = $5 > 0 ? "yes" : "no"; next }
    /^overrun-[a-z]+=/ { k = substr($0, 9); v = substr(k, index(k, "=") + 1); k = substr(k, 1, index(k, "=") - 1)
      gsub(/,/, "", v); rule[k] = v ~ /^[0-9]+$/ ? v + 0 : "?" }
    END { amt["code"] = room + 0; amt["comment"] = 0
      n = split(order, b, " ")
      for (i = 1; i <= n; i++) print b[i], amt[b[i]], ((b[i] in rule) ? rule[b[i]] : "-"), ((st[b[i]] == "yes") ? "yes" : "no") }'
}

budget_text() {  # <plan> -> BUDGET_TEXT: the text step3's approval kept (Steps 0-2 keep no rows), else the plan
  BUDGET_TEXT="$1"; BUDGET_SOURCE=plan
  bionic_need reader.sh reader_q_approved && reader_q_approved "$1" step3 2>/dev/null || return 1
  bionic_need owed.sh owed_approved || return 0
  BUDGET_TEXT="$(owed_approved "$1")" && BUDGET_SOURCE=approved && return 0
  [ $? -ne 2 ] || { BUDGET_SOURCE=""; return 2; }
  BUDGET_TEXT="$1"
}

BUDGET_WAY_BACK="session-poker.sh plan-amend shows the plan as it stands, then approve plan keeps it."
budget_unkept() { printf "the run of %s holds the plan's approval and no kept text of it, so %s; %s.\n" "$1" "$2" "$3"; }

budget_rule() {  # <plan> <budget> -> `<amount> <allowance, 0 with no rule> <raised|approved|plan>`
  local l a
  [ -f "${1:-}" ] || return 2
  case " $PLAN_BUDGETS " in *" ${2:-} "*) ;; *)
    printf 'budget_rule: no budget named %s; one of %s\n' "${2:-}" "$PLAN_BUDGETS" >&2; return 2 ;; esac
  budget_text "$1" || [ $? -ne 2 ] || return 2
  l="$(plan_budgets "$1" "$BUDGET_TEXT" | awk -v b="$2" '$1 == b')" || return 2
  a="$(allowance_value "$1" "overrun-$2")" || a=""
  set -- $l
  [ -n "$a" ] || { printf '%s 0 %s\n' "$2" "$BUDGET_SOURCE"; return 1; }
  printf '%s %s\n' "$2" "$a"
}

plan_size_net() {  # <plan> -> `<tests net> <tools net>` of the text step3's approval kept; 2 when it is not kept
  budget_text "$1" || case $? in 2) printf 'plan_size_net: refused — %s Fix: %s\n' "$(budget_unkept "$1" "no size is read" "nothing was printed")" "$BUDGET_WAY_BACK" >&2; return 2 ;; *)
    echo "0 0"; return 0 ;; esac
  plan_budgets "$1" "$BUDGET_TEXT" | awk '$1 == "tests" { t = $2 } $1 == "tools" { w = $2 } END { print t + 0, w + 0 }'
}

# plan_read_root <path> -> the project root its folder resolves under, never the caller's; nothing for none.
plan_read_root() {
  local d
  d="$(cd "$(dirname "${1:-.}")" 2>/dev/null && pwd -P)" || return 0
  bionic_need root.sh project_root && project_root "$d" 2>/dev/null
}

# ── A step's document whole: `plan_read_doc step1 <requirements.md>`, `step2 <spec.md>` or `step3 <plan.md>` reads
# the file's requirements, decisions and test rows, never from stdin. A defective document (no `## Goal`, a `### REQ-`
# with no `provenance:`) is refused by name before any of it is read. Backticks come off every cell.

# A decision row: its title, the label and closing period off, what it serves, and the first sentence after the title.
# Shared by the parse and the cut of a title written with no bold span.
_PLAN_READ_DEC_AWK='
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function clean(s) { gsub(/`/, "", s); gsub(/\t/, " ", s); return trim(s) }
function plain(s) { gsub(/\*\*/, "", s); return clean(s) }
function dec_out(id, serves, title, rest) {
  title = clean(title); rest = plain(rest)
  sub(/^((\.|:|—|--)[ \t]*)+/, "", rest)
  if (match(rest, /\. /)) rest = substr(rest, 1, RSTART)
  sub(/^D[0-9]+[ \t]*(—|--|-|:)[ \t]*/, "", title)
  sub(/\.$/, "", title)
  print "DROW" OFS id OFS title OFS clean(serves) OFS rest
}
'
# A Criterion cell is read by criteria_of, and a Test cell by test_named: the rules every reader of the table shares.
_PLAN_READ_DOC_AWK="${_PLAN_READ_DEC_AWK}${_PLAN_READ_CRITERIA_AWK}${_PLAN_READ_TEST_AWK}"'
function cells(line, arr,   n, i) {
  gsub(/\\\|/, "\001", line)
  sub(/^[ \t]*\|/, "", line); sub(/\|[ \t]*$/, "", line)
  n = split(line, arr, "|")
  for (i = 1; i <= n; i++) { gsub(/\001/, "|", arr[i]); craw[i] = trim(arr[i]); arr[i] = clean(arr[i]) }
  return n
}
function err(m) { if (ERRMSG == "") ERRMSG = m }
function flush_nd() { if (ndbuf != "") { print "ND" OFS clean(ndbuf); ndbuf = "" } }
function flush_req() {
  if (rid == "") return
  if (rprov == "") { err("REQ-" rid " has no provenance: line"); rid = ""; return }
  print "RROW" OFS "REQ-" rid OFS rtext OFS racs OFS plain(rsay)
  if (riss != "") { ireq[++inum] = "REQ-" rid; iss[inum] = riss; iacs[inum] = racids; isay[inum] = rtext }
  rid = ""; rtext = ""; rprov = ""; racs = 0; riss = ""; racids = ""; rlast = ""; rsay = ""
}
# The (D<n>; REQ-...) group is lifted out and the text on both sides read as one; a leading bold span is the title, else
# the cut takes the first sentence.
function decl_splice(line,   before, after) {
  match(line, /\(D[0-9]+;[^)]*\)/)
  before = trim(substr(line, 1, RSTART - 1)); after = trim(substr(line, RSTART + RLENGTH))
  if (after == "") return before
  if (after ~ /^[.,;:]/) return before after
  return before " " after
}
function flush_dec(   line, id, serves) {
  if (dbuf == "") return
  line = dbuf; dbuf = ""
  if (match(line, /\(D[0-9]+;[^)]*\)/)) {
    id = substr(line, RSTART + 1, RLENGTH - 2)
    serves = id; sub(/^D[0-9]+;[ \t]*/, "", serves)
    sub(/;.*$/, "", id)
    line = decl_splice(line)
    if (match(line, /^\*\*[^*]+\*\*/)) dec_out(id, serves, substr(line, 3, RLENGTH - 4), substr(line, RLENGTH + 1))
    else {
      gsub(/\*\*/, "", line); gsub(/\t/, " ", line)
      print "DCUT" OFS id OFS serves OFS line
    }
    return
  }
  # An untagged bullet is refused, naming it.
  gsub(/\*\*/, "", line)
  err("decision bullet carries no (D<n>; REQ-…) tag: " words(clean(line), 10))
}
function words(s, n,   a, m, k, o) {
  m = split(s, a, /[ \t]+/); o = ""
  for (k = 1; k <= m && k <= n; k++) o = o (o == "" ? "" : " ") a[k]
  return o
}
function flush_adr(   line, path, group) {
  if (abuf == "") return
  line = abuf; abuf = ""
  if (!match(line, /`[^`]*adr-[^`]*`/)) return
  path = substr(line, RSTART + 1, RLENGTH - 2)
  if (line !~ /\(D[0-9]+[^)]*\)/) err("ADR line names " path " with no (D<n>) group")
  while (match(line, /\(D[0-9]+[^)]*\)/)) {
    group = substr(line, RSTART, RLENGTH); line = substr(line, RSTART + RLENGTH)
    while (match(group, /D[0-9]+/)) { print "ADR" OFS substr(group, RSTART, RLENGTH) OFS path; group = substr(group, RSTART + RLENGTH) }
  }
}
function flush_say() { if (say != "") print "SAY" OFS sub2 OFS plain(say); say = ""; gap = 0 }
# The kinds of test counted for <r>, in the order the table first names them.
function kinds(r,   i, o) {
  for (i = 1; i <= kn; i++) if ((r, kord[i]) in ecnt) o = o (o == "" ? "" : " · ") kord[i] " " ecnt[r, kord[i]]
  return o
}
function flush_all() { flush_nd(); flush_req(); flush_dec(); flush_adr(); flush_say() }
BEGIN { OFS = "\t"; ERRMSG = ""; enum = 0 }
/^## / {
  flush_all()
  h = substr($0, 4); sub2 = ""
  if (h == "Goal") { sec = "goal"; sawgoal = 1 }
  else if (h == "Design") { sec = "design"; sawdesign = 1 }
  else if (h == "Not Doing") sec = "nd"
  else if (h == "Tasks") { sec = "tasks"; sawtasks = 1 }
  else if (h == "Test design" || h == "Eval design") { sec = "test"; sawtest = 1; erow = 0 }
  else if (h ~ /^Requirements/) sec = "reqs"
  else sec = ""
  next
}
/^### / {
  flush_all()
  h = substr($0, 5)
  if (h ~ /^REQ-/) {
    sec = "reqs"; sub2 = ""; sub(/^REQ-/, "", h)
    rid = h; sub(/[ \t].*$/, "", rid)
    rtext = h; sub(/^[^ \t]+[ \t]*/, "", rtext); sub(/^— */, "", rtext)
    rtext = clean(rtext); rprov = ""; racs = 0; riss = ""; racids = ""; rlast = ""
  }
  else if (h ~ /Component boundaries/) sub2 = "dec"
  else if (h ~ /ADR pointers/) sub2 = "adr"
  else if (h ~ /^Approach[ \t]*$/) sub2 = "approach"
  else if (h ~ /^(Risks|Worth your eye)[ \t]*$/) sub2 = "risk"
  else if (h ~ /^Architecture[ \t]*$/) sub2 = "architecture"
  else sub2 = ""
  next
}
sec == "goal" { next }
# These three are kept whole, an entry a paragraph or a list item with the indented lines under it.
sub2 == "approach" || sub2 == "risk" || sub2 == "architecture" {
  if (trim($0) == "") { gap = 1; next }
  if (/^([-*+]|[0-9]+[.)])[ \t]/ || (gap && !/^[ \t]/)) flush_say()
  gap = 0; sub(/^[-*+][ \t]+/, ""); say = say (say == "" ? "" : " ") trim($0)
  next
}
# A task-scale design paragraph: the first paragraph under `## Design`, before any heading of its own.
sec == "design" && sub2 == "" && designdone != 1 {
  if (trim($0) == "") { if (DESIGN != "") designdone = 1 }
  else DESIGN = DESIGN (DESIGN == "" ? "" : " ") clean($0)
  next
}
sec == "nd" {
  if (/^- /) { flush_nd(); ndbuf = substr($0, 3) }
  else if (/^[ \t]+[^ \t]/ && ndbuf != "") ndbuf = ndbuf " " trim($0)
  else if (trim($0) == "") flush_nd()
  next
}
# The issues a requirement delivers are `issues: <n>[ in part][, <n>…]` on the line directly after `provenance:`: lower, the line
# would read as the text of the last criterion, so any other place, or a value that is not issue numbers, is refused.
# An issue named in the provenance text is none.
sec == "reqs" && rid != "" {
  was = rlast; rlast = ""
  if (/^issues:/) {
    v = trim(substr($0, 8))
    if (was != "provenance") err("REQ-" rid ": its issues: line is not directly after its provenance: line")
    else if (v !~ /^[0-9]+( in part)?([ \t]*,[ \t]*[0-9]+( in part)?)*$/) err("REQ-" rid ": issues: takes issue numbers joined by commas, each alone or as `<n> in part`, not " v)
    else {
      gsub(/[ \t]*,[ \t]*/, " ", v); riss = v; gsub(/ in part/, "", riss)
      while (match(v, /[0-9]+ in part/)) { inpart[substr(v, RSTART, RLENGTH - 8)] = 1; v = substr(v, RSTART + RLENGTH) }
    }
  }
  else if (/^provenance:/) { rprov = clean(substr($0, 12)); rlast = "provenance" }
  else if (/^- AC-/) { racs++; split(clean(substr($0, 3)), w, /[ \t]+/); racids = racids (racids == "" ? "" : " ") w[1] }
  else if (rprov == "" && !racs && trim($0) != "") rsay = rsay (rsay == "" ? "" : " ") trim($0)
  next
}
# The Test cell names a section that stands, a new one, or, on a human row, a person; a section said to stand is checked
# after the parse (TSEC), and each requirement counts the criteria such a section covers.
sec == "test" && /^[ \t]*\|/ {
  erow++
  if (erow <= 2) next
  n = cells($0, c)
  if (n < 4) next
  r = c[1]
  nc = criteria_of(craw[3], cids); if (nc < 1) nc = 1
  named = test_named(craw[5])
  if (verb == "step2") {
    erowid = "Test design row " r " " c[3]
    if (criteria_of(craw[3], cids) == 0) err("Test design row " r ": the Criterion cell \047" craw[3] "\047 holds words that are no criterion; write its criterion ids, several joined by commas")
    else if (!named && !test_human(c[4])) err(erowid ": its Test cell names no section: write <file> § <title> for a test that exists, or <file> new § <title> for one to write; a human row may name the person who checks it")
    if (named && !TN_NEW) print "TSEC" OFS erowid OFS TN_FILE OFS TN_TITLE
  }
  if (!(r in call)) eord[++enum] = r
  if (c[2] != "" && !((r, c[2]) in asaid)) { asaid[r, c[2]] = 1; eapp[r] = eapp[r] (eapp[r] == "" ? "" : " · ") c[2] }
  k = (c[4] == "") ? "unnamed" : c[4]
  if (!(("total", k) in ecnt)) kord[++kn] = k
  ecnt[r, k] += nc; ecnt["total", k] += nc
  call[r] += nc; tcall += nc
  if (named && !TN_NEW) { cov[r] += nc; tcov += nc }
  next
}
sub2 == "dec" {
  if (/^- /) { flush_dec(); dbuf = substr($0, 3) }
  else if (/^[ \t]+[^ \t]/ && dbuf != "") dbuf = dbuf " " trim($0)
  else if (trim($0) == "") flush_dec()
  next
}
sub2 == "adr" {
  if (/^- /) { flush_adr(); abuf = substr($0, 3) }
  else if (/^[ \t]+[^ \t]/ && abuf != "") abuf = abuf " " trim($0)
  else if (trim($0) == "") flush_adr()
  next
}
END {
  flush_all()
  if (!sawgoal) err("the artifact has no ## Goal section")
  if (verb == "step3" && !sawtasks) err("the plan has no ## Tasks ledger")
  if (verb == "step2" && !sawtest && scale != "task") err("the spec has no ## Test design table")
  if (ERRMSG != "") { print "ERR" OFS ERRMSG; exit 0 }
  # An issue marked in part by one requirement is in part for every one that names it.
  for (i = 1; i <= inum; i++) {
    n = split(iss[i], w, " "); v = ""; k = ""
    for (j = 1; j <= n; j++) if (w[j] in inpart) k = k (k == "" ? "" : " ") w[j]; else v = v (v == "" ? "" : " ") w[j]
    print "RISS" OFS ireq[i] OFS v OFS iacs[i] (k == "" ? "" : OFS k OFS isay[i])
  }
  print "META" OFS "design" OFS DESIGN
  for (i = 1; i <= enum; i++) {
    r = eord[i]
    print "EROW" OFS r OFS eapp[r] OFS (cov[r] + 0) "/" call[r] OFS kinds(r)
  }
  if (enum > 0) print "EROW" OFS "total" OFS "" OFS (tcov + 0) "/" tcall OFS kinds("total")
}
'

plan_read_doc() {  # <verb> <artifact> — sets the PLAN_DOC_* globals, or PLAN_DOC_ERR and 1
  PLAN_DOC_ERR=""; PLAN_DOC_DESIGN=""; PLAN_DOC_SCALE=""; PLAN_DOC_RIGOR=""; PLAN_DOC_WALK=""; PLAN_DOC_WRITERS=""; PLAN_DOC_MROWS="0"
  PLAN_DOC_ND=(); PLAN_DOC_RROW=(); PLAN_DOC_DROW=(); PLAN_DOC_EROW=(); PLAN_DOC_RISS=(); PLAN_DOC_SAY=(); PLAN_DOC_ADR=()
  local out line key rest k v rc tsec="" T=$'\t'
  bionic_need run.sh budget_cap && bionic_need plan.sh plan_cut && bionic_need proof.sh _proof_ask \
    || { PLAN_DOC_ERR="$(bionic_unloaded "lib/run.sh, lib/plan.sh and lib/proof.sh"), so the document is not read"; return 1; }
  while IFS= read -r line; do
    k="${line%%=*}"; v="${line#*=}"
    case "$k" in scale) PLAN_DOC_SCALE="$v" ;; rigor) PLAN_DOC_RIGOR="$v" ;; walk) PLAN_DOC_WALK="$v" ;; esac
  done < <(plan_read_header "$2" 2>/dev/null)
  out="$(awk -v verb="$1" -v scale="$PLAN_DOC_SCALE" "$_PLAN_READ_DOC_AWK" "$2" 2>/dev/null)" || {
    PLAN_DOC_ERR="the artifact could not be parsed"; return 1; }
  case "$out" in *"DCUT$T"*)
    out="$(while IFS= read -r line; do
        case "$line" in
          (DCUT"$T"*)
            rest="${line#DCUT"$T"}"; k="${rest%%"$T"*}"; rest="${rest#*"$T"}"
            v="${rest%%"$T"*}"; rest="${rest#*"$T"}"
            plan_cut "$rest" || :
            printf 'DCUT\t%s\t%s\t%s\t%s\n' "$k" "$v" "$PLAN_CUT_HEAD" "$PLAN_CUT_REST" ;;
          (*) printf '%s\n' "$line" ;;
        esac
      done <<< "$out" | awk -F'\t' "$_PLAN_READ_DEC_AWK"'BEGIN { OFS = "\t" } $1 == "DCUT" { dec_out($2, $3, $4, $5); next } { print }')" ;;
  esac
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    key="${line%%"$T"*}"; rest="${line#*"$T"}"
    case "$key" in
      ERR)  PLAN_DOC_ERR="$rest"; return 1 ;;
      META) [ "${rest%%"$T"*}" != design ] || [ "$rest" = design ] || PLAN_DOC_DESIGN="${rest#*"$T"}" ;;
      ND)   PLAN_DOC_ND[${#PLAN_DOC_ND[@]}]="$rest" ;;
      RROW) PLAN_DOC_RROW[${#PLAN_DOC_RROW[@]}]="$rest" ;;
      RISS) PLAN_DOC_RISS[${#PLAN_DOC_RISS[@]}]="$rest" ;;
      DROW) PLAN_DOC_DROW[${#PLAN_DOC_DROW[@]}]="$rest" ;;
      EROW) PLAN_DOC_EROW[${#PLAN_DOC_EROW[@]}]="$rest" ;;
      SAY)  PLAN_DOC_SAY[${#PLAN_DOC_SAY[@]}]="$rest" ;;
      ADR)  PLAN_DOC_ADR[${#PLAN_DOC_ADR[@]}]="$rest" ;;
      TSEC) tsec="${tsec}${rest}"$'\n' ;;
    esac
  done < <(printf '%s\n' "$out")
  # With none of its own, a design has the architecture of the file it points to.
  if [ "$1" = step2 ]; then case $'\n'"$out" in *$'\nSAY\tarchitecture\t'*) ;; *)
    rest="$(plan_design_pointed "$2")"
    [ ! -f "$rest" ] || while IFS= read -r line; do PLAN_DOC_SAY[${#PLAN_DOC_SAY[@]}]="${line#SAY"$T"}"
    done < <(awk "$_PLAN_READ_DOC_AWK" "$rest" | /usr/bin/grep "^SAY${T}architecture$T") ;;
  esac; fi
  [ -z "$tsec" ] || _plan_read_sections_held "$2" "$tsec" || return 1
  if [ "$1" = step3 ]; then
    PLAN_DOC_MROWS="$(_proof_ask "$2" reader_cells "$2")"; rc=$?
    case "$rc" in 0) PLAN_DOC_MROWS="$(printf '%s\n' "$PLAN_DOC_MROWS" | grep -c .)" ;; 1) PLAN_DOC_MROWS=0 ;;
      *) PLAN_DOC_ERR="$(bionic_unread "the run's facts"), so its criteria are not counted"; return 1 ;; esac
  fi
  # The person's writer cap, a whole `writers=` field, or not declared.
  PLAN_DOC_WRITERS="$(budget_cap "$2")"; PLAN_DOC_WRITERS="${PLAN_DOC_WRITERS#writers=}"
  return 0
}

# A Test cell's section said to stand is held to the project's committed suites; the first it does not hold is refused.
_plan_read_sections_held() {  # <spec> <`<row>\t<file>\t<title>` lines> -> 0, or 1 with PLAN_DOC_ERR
  local root out row file title
  root="$(plan_read_root "$1")"
  bionic_need proof.sh proof_sections_absent \
    || { PLAN_DOC_ERR="$(bionic_unloaded "lib/proof.sh"), so no named test section is looked for"; return 1; }
  out="$(printf '%s' "$2" | proof_sections_absent "${root:-.}" HEAD)" \
    || { PLAN_DOC_ERR="$(bionic_unread "the test sections of ${root:-the project} at HEAD"): ${out}"; return 1; }
  [ -n "$out" ] || return 0
  IFS=$'\t' read -r row file title <<< "${out%%$'\n'*}"
  PLAN_DOC_ERR="${row}: its Test cell names ${file} § ${title}, which ${file} does not hold at HEAD; name a section it holds, or write new § ${title} for one to write"
  return 1
}

# ── Inherited deferrals. Close-out writes each open deferral under `## Deferrals` of
# `record/<wave slug>/continuation.md`:
#
#     deferred: <record>#<n> <S> <reach> "<title>" stated="<sentence|->" from=<wave name>
#
# The requirements file's `## Inherited deferrals` disposes of one, `<id>` being `<record>#<anchor>`, by:
#
#     adopted: <id> as REQ-<n>   ·   again: <id>   ·   closed: <id> <reason>
#
# A disposal naming an id not carried, or of no shape, is refused. The predecessor is the newest other continuation by
# mtime. The step-1 check, close-out's list and the requirements' facts read through one function.
_plan_read_predecessor() {  # <docs root> <own wave slug> -> the newest other continuation, or nothing
  local f best=""
  for f in "$1"/record/*/continuation.md; do
    [ -f "$f" ] || continue
    [ "$f" != "$1/record/$2/continuation.md" ] || continue
    if [ -z "$best" ] || [ "$f" -nt "$best" ]; then best="$f"; fi
  done
  printf '%s' "$best"
}

_plan_read_disposals() {  # <requirements file> -> `<adopted|again|closed>\t<id>\t<line>` per disposal
  [ -f "$1" ] && [ -r "$1" ] || return 0
  awk '
    { sub(/\r$/, ""); sub(/[ \t]+$/, "") }
    /^## / { s = ($0 == "## Inherited deferrals"); next }
    !s { next }
    /^adopted:[ \t]+[^ \t]+#[^ \t]+[ \t]+as[ \t]+REQ-[0-9]+$/ { split($0, f, /[ \t]+/); print "adopted\t" f[2] "\t" $0; next }
    /^again:[ \t]+[^ \t]+#[^ \t]+$/ { split($0, f, /[ \t]+/); print "again\t" f[2] "\t" $0; next }
    /^closed:[ \t]+[^ \t]+#[^ \t]+[ \t]+[^ \t]/ { split($0, f, /[ \t]+/); print "closed\t" f[2] "\t" $0; next }
    /^(adopted|again|closed):/ { print "shapeless\t-\t" $0 }' "$1"
}

# plan_read_inherited <requirements file> -> `<open|adopted|again|closed>\t<deferred line>` per predecessor line, then
# `unknown\t<disposal line>` per disposal naming none or of no shape, and `dropped\t<line>` per `debt:` line: the
# deleted debt list's, counted and never carried.
plan_read_inherit_from() {  # <requirements file> -> the continuation its run inherits from, or nothing
  local root slug
  root="$(plan_read_root "$1")"
  [ -n "$root" ] && bionic_need roots.sh docs_root || return 0
  slug="${1##*/}"; slug="${slug%.requirements.md}"
  _plan_read_predecessor "$(docs_root "$root")" "$slug"
}

plan_read_inherited() {
  local cont
  [ -n "$(plan_read_root "$1")" ] || return 0
  cont="$(plan_read_inherit_from "$1")"
  [ -n "$cont" ] || cont=/dev/null
  PLAN_READ_DISPOSALS="$(_plan_read_disposals "$1")" awk '
    BEGIN {
      n = split(ENVIRON["PLAN_READ_DISPOSALS"], d, "\n")
      for (i = 1; i <= n; i++) {
        if (split(d[i], p, "\t") < 3 || (p[2] in kind)) continue
        kind[p[2]] = p[1]; said[p[2]] = p[3]; ord[++m] = p[2]
      }
    }
    { sub(/\r$/, "") }
    /^[ \t]*```/ { fence = !fence; next }
    fence { next }
    /^## / { s = ($0 ~ /^## Deferrals[ \t]*$/); next }
    s && /^deferred:[ \t]/ {
      split($0, f, /[ \t]+/); seen[f[2]] = 1
      print ((f[2] in kind) ? kind[f[2]] : "open") "\t" $0
    }
    s && /^debt:[ \t]/ { print "dropped\t" $0 }
    END { for (i = 1; i <= m; i++) if (!(ord[i] in seen)) print "unknown\t" said[ord[i]] }' "$cont"
}

# What close-out reads of a requirements file: `<REQ-n> TAB <issues to close> TAB <criteria>[ TAB <issues in part> TAB <title>]`
# per requirement naming an issue, and the inherited lines it carries. Each refusal is 2, its words on stderr.
plan_read_issues() {  # <requirements file>
  plan_read_doc step1 "$1" || { printf 'issues refused — %s\n' "$PLAN_DOC_ERR" >&2; return 2; }
  [ "${#PLAN_DOC_RISS[@]}" -eq 0 ] || printf '%s\n' "${PLAN_DOC_RISS[@]}"
}
plan_read_carried() {  # <requirements file> -> plan_read_inherited's lines but unknown and dropped
  local inh l
  inh="$(plan_read_inherited "$1")"
  l="$(printf '%s\n' "$inh" | awk -F'\t' '$1 == "unknown" { print substr($0, 9); exit }')"
  [ -z "$l" ] || { printf '%s\n  %s\n' "$PLAN_READ_NO_SUCH" "$l" >&2; return 2; }
  printf '%s\n' "$inh" | awk -F'\t' 'NF && $1 != "dropped"'
}

# ── A step's checks: put runs them before its ask, approve again before it records; each prints a fault a line.
PLAN_READ_NO_SUCH="a disposal names a deferral the newest continuation does not carry"

_plan_faults() {
  local f o=""
  for f in "$@"; do [ -z "$f" ] || o="$o${f%$'\n'}"$'\n'; done
  [ -n "$o" ] && printf '%s' "$o"
}
_plan_doc_fault() {  # <step0-3> <document> [<plan>] -> the parse's refusal, else the parts the design owes
  ( plan_read_doc "$1" "$2" >/dev/null 2>&1 && { [ "$1" = step2 ] && plan_architecture_faults "${3:-}"; exit; }; printf '%s\n' "${PLAN_DOC_ERR:-$2 could not be parsed}" )
}

# A deferral whose `from=` is not the predecessor's run was carried once already: it is carried again only by an
# `again: <id>` line of the requirements, which step 1's approval sums.
plan_inherit_faults() {  # <requirements> [<its reading>] -> each bad disposal, each twice-carried deferral unruled
  local inh cont prev k l f id o=""
  if [ $# -gt 1 ]; then inh="$2"; else inh="$(plan_read_inherited "$1")"; fi
  while IFS=$'\t' read -r k l; do
    [ "$k" != unknown ] || o="$o$PLAN_READ_NO_SUCH: $l"$'\n'
  done <<< "$inh"
  case "$inh" in *'deferred: '*) cont="$(plan_read_inherit_from "$1")" ;; *) cont="" ;; esac
  if [ -n "$cont" ]; then
    prev="${cont%/continuation.md}"; prev="${prev##*/}"
    while IFS=$'\t' read -r k l; do
      [ "$k" = open ] || continue
      case "$l" in deferred:*) ;; *) continue ;; esac
      f="${l##* from=}"
      [ "$f" != "$l" ] && f="${f%% *}" && [ "$f" != "$prev" ] || continue
      id="${l#deferred: }"; id="${id%% *}"
      o="${o}carried twice already (from=$f), and unruled: fix it as REQ-<n> (adopted: $id as REQ-<n>), close it (closed: $id <reason>), or carry it again (again: $id): $l"$'\n'
    done <<< "$inh"
  fi
  [ -n "$o" ] && printf '%s' "$o"
}

plan_budget_faults() {  # <plan> -> each budget stated with no overrun rule; 2 unread
  local bud b n a st o=""
  bud="$(plan_budgets "$1")"
  [ "$(printf '%s\n' "$bud" | awk 'NF == 4' | wc -l | tr -d ' ')" = "$(set -- $PLAN_BUDGETS; echo $#)" ] \
    || { printf '%s\n' "$(bionic_unread "the budgets of $1")"; return 2; }
  while read -r b n a st; do
    case "$a" in
      '?') n="$(plan_read_header "$1" "overrun-$b")"
        o="${o}overrun-$b: reads ${n#*=}; it takes a whole number, how far over the $b budget may land and be listed (0: none)"$'\n' ;;
      -) [ "$st" = yes ] || continue
        o="${o}the plan states the $b budget and no rule for going over it: add the header line overrun-$b: <n>, how far over it may land and be listed (0: none)"$'\n' ;;
    esac
  done <<< "$bud"
  [ -n "$o" ] && printf '%s' "$o"
}

# The tests may grow faster than the program only for a reason the plan's header states (`tests-growth-reason:`).
plan_growth() {  # <plan> -> PLAN_GROWTH_TESTS, _CODE, _FASTER, _WHY
  local cells
  cells="$(_plan_task_cells "$1")"
  set -- "$1" $(printf '%s\n' "$cells" | plan_size_sum ""); PLAN_GROWTH_CODE=$(($2 - $3))
  set -- "$1" $(printf '%s\n' "$cells" | plan_size_sum tests-); PLAN_GROWTH_TESTS=$(($2 - $3))
  PLAN_GROWTH_FASTER=""; PLAN_GROWTH_WHY=""
  [ "$PLAN_GROWTH_TESTS" -gt 0 ] && [ "$PLAN_GROWTH_TESTS" -gt "$PLAN_GROWTH_CODE" ] && PLAN_GROWTH_FASTER=1
  [ -z "$PLAN_GROWTH_FASTER" ] || { PLAN_GROWTH_WHY="$(plan_read_header "$1" tests-growth-reason)"; PLAN_GROWTH_WHY="${PLAN_GROWTH_WHY#*=}"; }
}
plan_growth_faults() {
  plan_growth "$1"
  [ -n "$PLAN_GROWTH_FASTER" ] && [ -z "$PLAN_GROWTH_WHY" ] || return 1
  printf 'the tests grow faster than the program (net %s against %s): add the header line tests-growth-reason: <why>, the reason they must\n' \
    "$(_plan_signed "$PLAN_GROWTH_TESTS")" "$(_plan_signed "$PLAN_GROWTH_CODE")"
}
_plan_signed() { case "$1" in 0|-*) printf '%s' "$1" ;; *) printf '+%s' "$1" ;; esac; }

plan_forecast_faults() {
  bionic_need units.sh units_fix_forecast && ! units_fix_forecast "$1" >/dev/null || return 1
  printf 'the plan states no fix-forecast: a whole number, the fix rows it expects, in its header (fix-forecast: 3)\n'
}

# resolve_design_path <a path as a spec's header writes it> <docs root> <project root>: an absolute one stands; a docs-root
# leader is under the docs root; any other is under the project.
resolve_design_path() {
  case "$1" in
    /*) printf '%s\n' "$1" ;;
    specs/*|plans/*|adrs/*|incidents/*|record/*) printf '%s/%s\n' "$2" "$1" ;;
    *)  printf '%s/%s\n' "$3" "$1" ;;
  esac
}
plan_design_pointed() {  # <spec> -> the file its `design:` names, or nothing; 2 unread
  local at root
  at="$(plan_frontmatter_get "$1" design)"
  [ -n "$at" ] || return 0
  bionic_need roots.sh docs_root || return 2
  root="$(plan_read_root "$1")"
  resolve_design_path "$at" "$(docs_root "$root")" "$root"
}
# ── The architecture: the header says whether one is owed, and why; each part opens on its name.
PLAN_ARCHITECTURE_PARTS="Parts Changes Connections Surfaces Data"
plan_owed_word() { case "${1:-}" in required|exempt) ;; *) return 1 ;; esac; }
# A run past its configuration was judged at its approval.
plan_call_faults() {  # <plan> -> the call or the reason its header lacks
  local o=""
  plan_owed_word "$(plan_frontmatter_get "$1" architecture)" || o="add the header line architecture: required, for work complex enough to state its architecture in the design, or architecture: exempt"$'\n'
  [ -n "$(plan_frontmatter_get "$1" architecture-reason)" ] || o="${o}add the header line architecture-reason: <why>, the reason for that call"$'\n'
  [ -n "$o" ] && ! plan_step_past 0 "$1" && printf '%s' "$o"
}
plan_architecture_faults() {  # <plan>, its design read -> each part owed and not stated
  [ "$(plan_frontmatter_get "$1" architecture)" = required ] || return 1
  printf '%s\n' ${PLAN_DOC_SAY[@]+"${PLAN_DOC_SAY[@]}"} | awk -F'\t' -v parts="$PLAN_ARCHITECTURE_PARTS" '
    BEGIN { n = split(parts, p, " "); gsub(/ /, "|", parts) }
    $1 != "architecture" { next }
    { any = 1; s = $2 }
    match(s, "^(" parts ")[ \t]*(—|--?|:|[.])") { at = s; sub(/[^A-Za-z].*/, "", at); s = substr(s, RSTART + RLENGTH) }
    { said[at] = said[at] s }
    END {
      if (!any) print "the plan reads architecture: required, and the design has no ### Architecture under its ## Design: state there " parts
      else for (i = 1; i <= n; i++) { s = said[p[i]]; gsub(/[ \t.]/, "", s)
        if (s == "" || tolower(s) == "none") print "the ### Architecture does not state " p[i] ": write - **" p[i] "** — <what it is>, or none: <why>" } }'
}
# ── The design's check: a fresh model's answer, held in the run's log at the sum of all it was handed, so nothing watches the files.
# plan_design_check <plan> <spec> -> DESIGN_ASK (the question's arguments: the spec whole with the design it points to, and the
# requirements), DESIGN_SUM and HELD_*, the answer held (lib/roster.sh `opinion_read`). It asks nothing. 1 none held, 2 unread.
plan_design_check() {
  local text at needs='They stand in the design below.'
  DESIGN_ASK=() DESIGN_SUM="" HELD_ID="" HELD_ANSWER="" HELD_KEPT=""
  bionic_need opinion.sh opinion_sum && bionic_need roster.sh opinion_read || return 2
  text="$(cat "$2" 2>/dev/null)" || return 2
  at="$(plan_design_pointed "$2")" || return 2
  if [ -n "$at" ]; then
    at="$(cat "$at" 2>/dev/null)" || return 2
    text="$text"$'\n\n'"$at"
  fi
  at="$(plan_requirements_file "$1")"
  if [ -n "$at" ]; then needs="$(cat "$at" 2>/dev/null)" || return 2; fi
  DESIGN_ASK=(--design "$text" "$needs"); DESIGN_SUM="$(opinion_sum "${DESIGN_ASK[@]}")"
  opinion_read "$1" "$DESIGN_SUM" || return 2
  [ -n "$HELD_ID" ]
}
# plan_design_since <plan>, after plan_design_check -> 0 with DESIGN_ASK turned to what changed since the newest read that gave
# an answer, the objections it left open and each one kept over. 1 left whole: no such read, its text not kept, or nothing changed.
plan_design_since() {
  local reads id answer reason why last="" at diff open="" kept=()
  reads="$(opinion_design_reads "$1")" || return 1
  while IFS="$RULING_US" read -r _ id answer reason why; do
    last="$id" open=""
    if [ -n "$why" ]; then kept+=("$reason" "$why"); elif [ "$answer" = object ]; then open="$reason"; fi
  done <<< "$reads"
  [ -n "$last" ] && at="$(plan_design_handed "$1" "$last")" && [ -f "$at" ] || return 1
  diff="$(opinion_handed "${DESIGN_ASK[@]:1}" | diff -u --label 'as last read' --label 'as it stands' "$at" -)"
  [ $? -eq 1 ] || return 1
  DESIGN_ASK=(--design-change "${DESIGN_ASK[@]:1}" "$diff" "$open" ${kept[@]+"${kept[@]}"})
}
plan_design_handed() {  # <plan> <read's id> -> the file under the run's record that keeps what that read was handed
  local rec
  bionic_need reader.sh reader_record && rec="$(reader_record "$1")" && printf '%s/design-reads/%s\n' "$rec" "$2"
}
plan_design_keep() {  # <plan> <read's id> -> 0 with DESIGN_ASK's design and requirements kept, whole or not at all
  local at
  at="$(plan_design_handed "$1" "$2")" || return 1
  [ ! -f "$at" ] || return 0
  { mkdir -p "${at%/*}" && opinion_handed "${DESIGN_ASK[@]:1:2}" > "$at.new" && mv -f "$at.new" "$at"; } 2>/dev/null
}
# A design approved as it stands, or behind the run, was judged at its approval and is not judged again.
# `unasked` leaves out a check nobody has asked yet, which the put asks itself; a held objection is still a fault.
plan_design_faults() {  # <plan> <spec> [unasked] -> what holds the design's approval: an objection not kept, or no check of it as it stands
  local rc=0
  ! plan_step_past 2 "$1" || return 1
  plan_design_check "$1" "$2" || rc=$?
  case "$rc:$HELD_ANSWER:$HELD_KEPT" in
    0:object:) printf "the design's check objects (%s). Change the design, or keep it: session-poker.sh put step2 --kept '<why the design it names does not fit>'\n" "$HELD_REASON" ;;
    0:*) return 1 ;;
    1:*) [ "${3:-}" != unasked ] || return 1; printf 'the design as it stands has not been checked by a fresh model: session-poker.sh put step2 asks one\n' ;;
    *) printf '%s\n' "$(bionic_unread "the design, what it points to or the answer held on it")" ;;
  esac
}

plan_step0_faults() { _plan_faults "$(_plan_doc_fault step0 "$1")" "$(plan_override_faults "$1")" "$(plan_call_faults "$1")"; }
plan_step1_faults() { _plan_faults "$(_plan_doc_fault step1 "$1")" "$(plan_inherit_faults "$1")"; }
plan_step2_faults() {  # <spec> <plan> [unasked]
  local f
  f="$(_plan_doc_fault step2 "$1" "$2")"
  _plan_faults "${f:-$(plan_design_faults "$2" "$1" "${3:-}")}"
}
plan_step3_faults() {
  bionic_need units.sh units_runnable || { printf '%s\n' "$(bionic_unloaded lib/units.sh), so whether the plan can run is not known"; return 0; }
  _plan_faults "$(_plan_doc_fault step3 "$1")" "$(units_runnable "$1")" "$(plan_budget_faults "$1")" "$(plan_growth_faults "$1")" \
    "$(plan_forecast_faults "$1")"
}
plan_step_faults() {  # <step 0-3> <plan> [unasked] -> the faults of the document its approval sums
  bionic_need plan.sh plan_step_document || { printf '%s\n' "$(bionic_unloaded lib/plan.sh), so the step's document is not found"; return 0; }
  case "$1" in 0|1|2|3) "plan_step$1_faults" "$(plan_step_document "$2" "$1")" "$2" "${3:-}" ;; *) return 1 ;; esac
}

# ── A step's ask opens at its document's sum (lib/plan.sh `plan_step_document`): the words approve those bytes.
PLAN_ASK_ANSWERS=approved
plan_step_question() {  # <step 0-3>[.amend, its document's change alone] -> question TAB title
  case "$1" in
    1.amend) printf 'Do you approve this change to the requirements?\tapproval: an amendment of the requirements' ;;
    2.amend) printf 'Do you approve this change to the design?\tapproval: an amendment of the design' ;;
    0) printf 'Do you approve this configuration?\tapproval: Step 0 configuration' ;;
    1) printf 'Do you approve these requirements?\tapproval: Step 1 requirements' ;;
    2) printf 'Do you approve this design?\tapproval: Step 2 design' ;;
    *) printf 'Do you approve this plan?\tapproval: Step 3 plan' ;;
  esac
}

# A dispatched writer's linked tree (its `bionic-agent` marker) owes nothing; the environment's agent name is not
# asked, since a suite run inherits it.
_plan_writer() {
  local gitdir
  bionic_need root.sh git_linked_dir && gitdir="$(git_linked_dir "$PWD")" && [ -s "$gitdir/bionic-agent" ]
}
plan_step_past() {  # <step> <plan> -> 0 when approved over its document as is, or behind the run
  bionic_need proof.sh proof_facts_at && bionic_need plan.sh plan_step_changed && _proof_reader_load || return 1
  [ "$1" = 3 ] || ! plan_step_changed "$2" "$1" || return 1
  proof_facts_at "$2" || return 2
  ( reader_facts() { proof_facts_read "$_PROOF_FACTS_FILE" "$_PROOF_FACTS_TEXT"; }
    m="$1"
    while [ "$m" -le 3 ] 2>/dev/null; do reader_q_approved "$2" "step$m" && exit 0; m=$((m + 1)); done
    s="$(reader_q_step "$2" | sed -n 's/^n=//p')"; s="${s%[ab]}"
    case "$s" in ''|*[!0-9]*) exit 1 ;; esac
    [ "$1" -lt "$s" ] )
}

_plan_ask_close() { OWED_ROOT="$4" OWED_SID="$5" owed_close "approve:step$1" "put step$2" >/dev/null 2>&1; }  # <key's end> <step> <plan> <root> <session>
# plan_step_ask <step> <plan> <root> <session> -> 0 with PLAN_ASK_PROMPT; 1 settled; 2 unopened
# A changed document's ask has a key of its own, which no later step's put or approval closes: only its answer does, or
# the document put back as approved.
PLAN_ASK_PROMPT=""
plan_step_ask() {
  local n="$1" k="$1" m=0 q
  PLAN_ASK_PROMPT=""
  ! _plan_writer || return 1
  bionic_need owed.sh owed_open && bionic_need plan.sh plan_step_document || return 2
  if plan_step_past "$n" "$2"; then _plan_ask_close "$n.amend" "$@"; return 1; fi
  if owed_document_changed "$2" "$n"; then k="$n.amend"
  else
    while [ "$m" -lt "$n" ]; do _plan_ask_close "$m" "$@"; m=$((m + 1)); done
    _plan_ask_close "$n.amend" "$@"
  fi
  # With no approved text kept the document is shown whole, and asked about whole.
  q="$(plan_step_question "$n${OWED_DOC_KEPT:+.amend}")"
  OWED_ROOT="$3" OWED_SID="$4" owed_open --answers "$PLAN_ASK_ANSWERS" --proposes "approve:step$k" "${q#*$'\t'}" "${q%%$'\t'*}" "$(cksum < "$(plan_step_document "$2" "$n")")" >/dev/null 2>&1 \
    || return 2
  PLAN_ASK_PROMPT="$OWED_PROMPT"
}
