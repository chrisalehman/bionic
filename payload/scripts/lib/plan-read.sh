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
# reads_run(questions): whether a review reads the walk and the full run: its questions hold evidence, or name none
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
# (`reads_run`) waits on each walk row, whatever their steps.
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
      for (i = 1; i <= n; i++) if (knd[i] == "test" && stp[i] ~ /^[0-9]+$/ && (marked(tsk[i]) || !regi && stp[i] + 0 <= 5 && (regi = i))) whole[i] = 1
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
          if (!code[i]) for (j = 1; j <= n; j++) if (whole[j] && stp[j] + 0 < stp[i] + 0) r = r ", " id[j]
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
            for (j = 1; j <= n; j++) if (j != i && (p == "regression" && (knd[j] == "verify" || knd[j] == "test" && !marked(tsk[j])) || p == "review" && knd[j] == "review")) row(j, o)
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

# <plan> -> plan_read_faults' Tasks lines, \034, then `<id><TAB><task>` per title that may pass the cap.
_plan_read_tasks_shape() {
  bionic_need plan.sh plan_task_title || :
  _plan_read_lines "$1" | LC_ALL=C awk -v sec=Tasks -v key=id -v nine=" $PLAN_READ_NINE " -v most="${PLAN_TITLE_CAP:-0}" '
    function start(   i) {
      for (i = 1; i <= nh; i++) { if (name(i) == "task") tc = i; if (index(nine, " " name(i) " ") == 0)
        print "line " NR ": the Tasks table holds the cell " name(i) " — a version-15 row is its nine authored cells" }
      print "\034"
    }
    function row(   t, u, v, p) {
      if (!tc) return
      t = r[tc]; gsub(/\t/, " ", t); u = t; p = index(u, ". "); if (!p) p = index(u, " \302\267 "); if (p) u = substr(u, 1, p - 1)
      # u holds the title unless v is bare; a column is at least a byte.
      v = u; sub(/[.]$/, "", v)
      if (length(u) > most + 0 || v !~ /[!-~]/) { p = r[kc]; gsub(/\t/, " ", p); print p "\t" t }
    }'"$_PLAN_READ_TABLE"
}

# <plan> [<tasks walk>] -> at 15, a line per part it has no place for. 0 with faults, 1 with none.
plan_read_faults() {
  [ -f "${1:-}" ] || return 2
  local v secs cells keys
  v="$(plan_read_header "$1" canonical_sdlc_version)" || return 1
  [ "${v#*=}" = 15 ] || return 1
  secs="$(plan_read_heading "$1" "$PLAN_READ_GONE_SECTIONS" | awk -F'\t' '{
    print "line " $1 ": ## " $2 " — a version-15 plan holds no verification matrix, state or handoff section" }')" || :
  if [ $# -gt 1 ]; then cells="$2"; else cells="$(_plan_read_tasks_shape "$1")" || :; fi
  cells="${cells%%$'\034'*}"; cells="${cells%$'\n'}"
  keys="$(plan_read_header "$1" | awk -F= -v gone=" $PLAN_READ_GONE_KEYS " 'index(gone, " " $1 " ") {
    print "header key " $1 ": — the log holds this fact now, and the reader answers from no such key" }')" || :
  [ -n "$secs$cells$keys" ] || return 1
  local l; for l in "$secs" "$cells" "$keys"; do [ -z "$l" ] || printf '%s\n' "$l"; done
}

# <plan> [<origin>] -> `<rule> TAB <part>` per write-hook rule broken: at 15, version-15, criterion-task, title and
# tasks-invalid (<origin> its landing record; a task-scale plan only double and multi-agent); `gone TAB <its approved
# copy, or none is kept>` for a plan gone while its log holds a step neither delivered nor abandoned. 0 faults, 1 none.
plan_shape_faults() {
  local h u=1
  [ -e "${1:-}" ] || { _plan_shape_gone "${1:-}"; return; }
  h=$'\n'"$(plan_read_header "$1")"$'\n'
  case "$h" in *$'\n'canonical_sdlc_version=15$'\n'*) ;; *) return 1 ;; esac
  case "$h" in *$'\n'scale=task$'\n'*) u=0
    case "$h" in *$'\n'rigor=double$'\n'*) case "$h" in *$'\n'multi_agent=true$'\n'*) u=1 ;; esac ;; esac ;; esac
  h="$(t="$(_plan_read_tasks_shape "$1")" || :
    _plan_shape_put version-15 "$(plan_read_faults "$1" "$t")"; _plan_shape_put criterion-task "$(plan_read_criterion_faults "$1")"
    _plan_shape_put title "$(plan_read_title_faults "$1" "$t")"
    [ "$u" = 0 ] || ! bionic_need units.sh units_validate || ! units_rows "$1" >/dev/null 2>&1 \
      || _plan_shape_put tasks-invalid "$(units_validate "$1" "${2:-}" 2>/dev/null)")"
  [ -n "$h" ] && printf '%s\n' "$h"
}
# <plan> [<tasks walk>] -> a line per Tasks title over PLAN_TITLE_CAP columns. 0 with faults, 1 with none.
plan_read_title_faults() {
  local rows id t out=""
  if [ $# -gt 1 ]; then rows="$2"; else rows="$(_plan_read_tasks_shape "$1")" || :; fi
  case "$rows" in *$'\034'*) rows="${rows#*$'\034'}"; rows="${rows#$'\n'}" ;; *) rows="" ;; esac
  [ -n "$rows" ] || return 1
  bionic_need plan.sh plan_task_title && bionic_need width.sh _bionic_cols_into || return 1
  while IFS=$'\t' read -r id t; do
    t="$(plan_task_title "$t")"; _bionic_cols_into "$t"
    [ "$BIONIC_COLS" -le "$PLAN_TITLE_CAP" ] || out="${out}${id}: its title is ${BIONIC_COLS} characters, the cap is ${PLAN_TITLE_CAP}: ${t}"$'\n'
  done <<< "$rows"
  [ -n "$out" ] && printf '%s' "$out"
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

PLAN_BUDGETS="code comment tests tools runs"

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

# raise_of(): the allowance a raise moves; a row and no allowance is the fix cap's.
_PLAN_RAISE_AWK='
    function raise_of(   a) { a = line_kv("allowance"); return a != "" ? a : (line_kv("row") != "" ? "fix-cap" : "") }'

# allowance_raised [<name>] -> 0 when `approve raise` moves <name>; none: each a line.
allowance_raised() {
  local n
  for n in fix-cap size-room overrun-${PLAN_BUDGETS// / overrun-}; do
    if [ $# -eq 0 ]; then printf '%s\n' "$n"; elif [ "$n" = "$1" ]; then return 0; fi
  done
  [ $# -eq 0 ]
}

# allowance_value <plan> <name> -> `<n> <raised|approved|plan>`, ALLOWANCE_N, ALLOWANCE_BY; 1 none, 2 unread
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
    case "$2" in
      fix-cap) bionic_need units.sh units_fix_cap_of && v="$(units_fix_cap_of "$1" "$BUDGET_TEXT")" || return 1 ;;
      *) v="$(plan_read_header "$BUDGET_TEXT" "$2")" || return 1; v="${v#*=}"; v="${v//,/}"
        case "$v" in ''|*[!0-9]*) return 1 ;; esac ;;
    esac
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

# allowance_raise <plan> <allowance> <from> <to> <adds> <by> <said> [<row> [<why>]] -> one raise event; 2 refused. <adds>
# is the minutes the raise adds, a whole number every raise carries; <said> is the person's words, none for the
# orchestrator's own raise; <why> is the reason an orchestrator's raise carries.
allowance_raise() {
  local log
  case "${3:-}${4:-x}" in *[!0-9]*) return 2 ;; esac
  case "${5:-x}" in *[!0-9]*) return 2 ;; esac
  [ "${6:-}" = orchestrator ] || [ -n "${7:-}" ] || return 2
  bionic_need reader.sh reader_log && bionic_need log.sh log_append && log="$(reader_log "$1")" || return 2
  RUN_LOG="$log" log_append raise "allowance=$2" "from=$3" "to=$4" "by=$6" ${7:+"said=$7"} ${8:+"row=$8"} ${9:+"why=$9"} "adds=$5" || return 2
}

plan_budgets() {  # <plan> [<text>] -> `<budget> <amount> <rule|-|?> <stated>` each
  local t="${2:-${1:-}}" room cells k
  [ -f "${1:-}" ] && [ -f "$t" ] || return 2
  room="$(plan_size_room "$1")" || room=0
  cells="$(plan_read_rows "$t" Tasks 2>/dev/null | awk -F'\t' '{ for (i = 1; i <= NF; i++) if (index($i, "task=") == 1) print substr($i, 6) }')"
  { plan_read_header "$t" 2>/dev/null
    for k in "" tests- tools-; do printf 'sum %s %s\n' "${k:-code-}" "$(printf '%s\n' "$cells" | plan_size_sum "$k")"; done
  } | awk -v room="${room%% *}" -v order="$PLAN_BUDGETS" '
    /^sum / { k = substr($2, 1, length($2) - 1); amt[k] = $3 - $4; st[k] = $5 > 0 ? "yes" : "no"; next }
    /^unplanned-runs=/ { v = substr($0, 16); runs = v; st["runs"] = "yes"; next }
    /^overrun-[a-z]+=/ { k = substr($0, 9); v = substr(k, index(k, "=") + 1); k = substr(k, 1, index(k, "=") - 1)
      gsub(/,/, "", v); rule[k] = v ~ /^[0-9]+$/ ? v + 0 : "?" }
    END { amt["code"] = room + 0; amt["comment"] = 0; amt["runs"] = runs == "" ? 1 : runs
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
