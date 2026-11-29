#!/bin/bash
# payload/scripts/lib/plan-read.sh — THE ONE PARSER OF A PLAN'S AUTHORED PARTS.
#
#   plan_read_header <plan> [key]                    -> `key=value` per header key, or the one named
#   plan_read_row <plan> <heading> <column> <value>  -> `name=value` per cell of the row whose <column> is <value>
#
#   plan_read_table <plan> <heading> [key]           -> the header's names, then each row, then each row too wide
#   plan_read_heading <plan> <name>[|<name>...]      -> the line of each `## <name>` heading outside a fence
#   plan_read_faults <plan>                          -> each part a version-15 plan has no place for, its line named
#   plan_read_criterion_task <plan> [criterion]      -> the task that proves each criterion, as the person wrote it
#   plan_read_criterion_faults <plan>                -> each criterion's task token no Tasks row carries, at 15
#
# A plan is the words a person wrote: its header and its tables. Everything that is the run's state is
# the log's, read by lib/reader.sh, so nothing here reads a state cell for an answer. One header key is
# followed to another file: the criteria are read in place (below).
#
# THE HEADER is the leading `---` block alone: a `---` or a `key: value` line in the body is prose.
# A key's first line answers; one leading and one trailing quote are dropped from its value, as every
# frontmatter reader in the tree drops them.
#
# A TABLE is the first one under its `## <heading>`, ending at the first line that is not a row. Cells
# are named by the table's own header line and never counted by place, so a plan whose Tasks table
# carries the machine's columns and one that carries only the authored cells read the same: the
# shapes differ in which columns there are and where, never in what a named cell holds. A cell's
# name is printed lowercased with each run of spaces as one `-` (`Fails when` is `fails-when`), so
# every answer is a `key=value` line. An escaped `\|` inside a cell is a `|` in its value.
#
# THE CRITERIA TABLE HAS TWO SPELLINGS and one set of keys. A page heads it `## Test design` with the columns `Test type`
# and `Test`, or, written before that, `## Eval design` with `Eval type` and `Eval`; every page on disk must read as it
# did. The heading is asked for by PLAN_READ_CRITERIA, both names, and the old columns become the new keys where a
# header becomes a key, in name(): `Eval type` is `test-type` and `Eval` is `test`, so no reader of a cell knows the
# old words.
#
# THE CRITERIA ARE READ IN PLACE. A plan that holds a criteria heading is read from it; a plan that holds none is read
# from the spec its `spec:` header names, a value under the docs root above the plan's `plans/` (an absolute one as
# written; a plan under no `plans/` reads none), so the approved table has no copy. Every reader of the table asks through `_plan_read_walk`, which alone
# decides the file. A criterion's task is its Task cell when the table has that column, else each Tasks row whose serves
# cell names the criterion itself: a requirement there names none of its criteria.
#
# THE PLAN IS CHANGED BY ONE TOOL, said in one phrase: PLAN_EDIT_HOW ends every printed line that tells its reader to
# edit the plan, and the pages of Steps 3 and 4 take its words from agents-src/blocks/plan-edit.md at render time.
#
# WHERE A TABLE IS, five rules, because a table read in the wrong place is a schedule nobody wrote:
#   - a fenced block is prose: a table or a heading inside ``` is an example about the plan, not of it, and every
#     reader here, of a table, a heading or a section, asks `fenced()` and keeps no rule of its own;
#   - the heading is `## ` and the name, its first letter in either case, and may go on after a blank
#     (`## Tasks (amended)`); the first such heading is the section, and any heading ends it;
#   - the header line is the first table line in the section that names the key column (`id` for a
#     Tasks table, the looked-up column for a row), so a note table above it is not the header;
#   - a row whose key cell is empty or only dashes and colons is no row (the separator is one);
#   - a carriage return ends a line wherever it stands, so a file saved with CR alone still has lines.
#
# Both exit 0 with an answer, 1 when there is none, 2 when the plan is not a file.
#
# bash 3.2 (ADR-001).
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac

PLAN_READ_CRITERIA='Test design|Eval design'
PLAN_EDIT_HOW='with the Write or Edit tool; a shell write of the plan trips the seal'

# release_row(kind, step, state, counts): a doc row at step 7+ in a state <counts> admits (landed, standing, or any).
_PLAN_READ_RELEASE_AWK='
    function release_row(k, s, st, counts) {
      if (k != "doc" || s !~ /^[0-9]+$/ || s + 0 < 7) return 0
      if (counts == "landed") return st == "landed"
      if (counts == "standing") return st != "dropped"
      return 1
    }'

# A plan's line ends translated, never deleted: `eol(record, out)` splits one input record into the lines it
# holds, a trailing CR dropped (CRLF) and each lone CR ending a line, and returns how many. Deleted, a
# CR-only plan would be one line and every key in it would read as absent. An awk helper, embedded by each
# reader of the plan, so a reader stays one process that may stop at the line it wants.
_PLAN_READ_EOL='
    function eol(rec, out,   n) { sub(/\r$/, "", rec); n = split(rec, out, "\r"); if (!n) { n = 1; out[1] = "" } return n }'

# With `all` after the key, every line of that key in the header answers, in its order: a key a person may write more
# than once (`goals:`) is read whole, while every other reader keeps the first line's answer.
plan_read_header() {  # <plan> [key [all]] -> `key=value` lines in the header's order; 1 none, 2 no plan
  [ -f "${1:-}" ] || return 2
  if [ "$1" = "$_PLAN_READ_HELD" ]; then
    local l k seen=" " c=""
    while IFS= read -r l; do
      k="${l%%=*}"
      [ -n "$l" ] && { [ -z "${2:-}" ] || [ "$k" = "$2" ]; } || continue
      if [ "${3:-}" != all ]; then case "$seen" in *" $k "*) continue ;; esac; seen="$seen$k "; fi
      printf '%s\n' "$l"; c=1
      [ -z "${2:-}" ] || [ "${3:-}" = all ] || break
    done <<< "$_PLAN_READ_HELD_HEAD"
    [ -n "$c" ]; return
  fi
  [ -z "${BIONIC_COUNT:-}" ] || printf 'parse plan_read_header\n' 2>/dev/null >>"$BIONIC_COUNT" || :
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

# A header that holds no key answers plan_read_header with nothing, as a page with no header does; a caller that
# names the two apart asks whether the page opens with the fence, its first line ended as the header reader ends it.
plan_read_headed() {  # <plan> -> 0 when its first line is `---`; 1 when it is not or the page is empty, 2 no plan
  [ -f "${1:-}" ] || return 2
  [ "$1" != "$_PLAN_READ_HELD" ] || { [ "${_PLAN_READ_HELD_LINES%%$'\n'*}" = --- ]; return; }
  awk "$_PLAN_READ_EOL"'
    { eol($0, L); h = (L[1] == "---"); exit }
    END { exit !h }' "$1"
}

# _plan_read_lines <file> -> its lines, a carriage return ending a line wherever it stands. A file saved
# with CR alone is one awk record, which no later pass can split again, so this pass comes first.
_plan_read_lines() {
  [ -z "$1" ] || [ "$1" != "$_PLAN_READ_HELD" ] || { printf '%s' "$_PLAN_READ_HELD_LINES"; return; }
  [ -z "${BIONIC_COUNT:-}" ] || printf 'parse _plan_read_lines\n' 2>/dev/null >>"$BIONIC_COUNT" || :
  awk '{ sub(/\r$/, ""); gsub(/\r/, "\n"); print }' "$1"
}

# THE HOLD. A judgment that reads one plan many times parses it once: `plan_read_hold <plan>` reads its whole header
# and its lines into this shell, and every read of that path after it, here and in each subshell started after, is
# served from them with no process. Only a reader that writes no plan holds one, inside the subshell its judgment
# runs in, so the hold ends with the judgment and no writer is served a plan as it was. 1, nothing held, with no file.
_PLAN_READ_HELD=""; _PLAN_READ_HELD_HEAD=""; _PLAN_READ_HELD_LINES=""
plan_read_hold() {
  _PLAN_READ_HELD=""
  [ -f "${1:-}" ] || return 1
  _PLAN_READ_HELD_HEAD="$(plan_read_header "$1" "" all)"
  _PLAN_READ_HELD_LINES="$(_plan_read_lines "$1"; printf x)"; _PLAN_READ_HELD_LINES="${_PLAN_READ_HELD_LINES%x}"
  _PLAN_READ_HELD="$1"
}

# The walk the table readers share, over `_plan_read_lines`: `cells` splits a row and returns how many
# cells it holds, the header line's names fill head[1..nh], `name(i)` prints column i's and `line()` a
# row's cells as `name=value` joined by tabs (a tab inside a cell read as a space). The key column is
# `key`, matched in either case, at kc. The reader's own `start()` runs at the header line and `row()`
# on each row after it, its cells in r[1..rn]. It reads to the end of its input and sets `stop` where it is
# done, never exiting early: its input is a pipe, and a writer cut short fails the pipeline under pipefail.
# NO APOSTROPHE inside it: it is single-quoted.
# A section is named by its heading the one way: `## ` and the name, its first letter in either case, going on
# only after a blank, so `## Design — v2` is the Design section and `## Designer notes` is not. `sec` is the name, or
# several joined by `|`, any of which names it, so a section a page may head in two spellings is asked for once.
# What a fence is, said once for every reader and writer of a heading, so none ends a section at an example's line:
# `fenced(s)` is 1 on a ``` line, which opens or closes the block, and on each line inside one. It keeps the block in
# `fence`, so a reader calls it on every line, in order, from the file's first.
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

# _plan_read_walk <plan> <heading> <key> <want> <reader> -> the table walk with <reader>'s start() and row() over the plan;
# over the spec the plan's header names when the heading is the criteria's and the plan holds no such section. The walk
# exits 3 for a file with no such section, which no caller sees: here it is the turn to the spec, then 1.
_plan_read_walk() {
  local rc spec d
  _plan_read_lines "$1" | awk -v sec="$2" -v key="$3" -v want="$4" "$5$_PLAN_READ_TABLE"; rc=$?
  [ "$rc" = 3 ] || return "$rc"
  [ "$2" = "$PLAN_READ_CRITERIA" ] && spec="$(plan_read_header "$1" spec)" || return 1
  spec="${spec#spec=}"
  case "$spec" in /*) ;; *) case "/$1" in */plans/*) d="/$1"; d="${d%/plans/*}"; d="${d#/}"; spec="${d:-.}/$spec" ;; *) return 1 ;; esac ;; esac
  [ -f "$spec" ] || return 1
  _plan_read_lines "$spec" | awk -v sec="$2" -v key="$3" -v want="$4" "$5$_PLAN_READ_TABLE"; rc=$?
  [ "$rc" != 3 ] || rc=1
  return "$rc"
}

plan_read_row() {  # <plan> <heading> <column> <value> -> `name=value` per cell, the header's order; 1 none, 2 no plan
  [ -f "${1:-}" ] || return 2
  _plan_read_walk "$1" "${2:-}" "${3:-}" "${4:-}" '
    function start() { }
    function row(   i) {
      if (r[kc] != want) return
      for (i = 1; i <= nh; i++) print name(i) "=" r[i]
      found = stop = 1
    }'
}

plan_read_rows() {  # <plan> <heading> [key] -> one line per row in table order, its cells `name=value` joined by tabs; 1 none, 2 no plan
  [ -f "${1:-}" ] || return 2
  _plan_read_walk "$1" "${2:-}" "${3:-id}" "" '
    function start() { }
    function row() { print line(); found = 1 }'
}

# plan_read_table <plan> <heading> [key] -> what a reader that judges the table itself needs: `#<TAB>head`
# and the header's names, tab-joined, first; then each row as plan_read_rows prints it; a row holding more
# cells than the header is followed by `#<TAB>over<TAB><key cell><TAB><its cell count>`, the mark of a raw
# `|` inside a cell, which shifts every cell after it. A table with a header and no rows answers 0.
plan_read_table() {
  [ -f "${1:-}" ] || return 2
  _plan_read_walk "$1" "${2:-}" "${3:-id}" "" '
    function start(   i, o) { o = "#\thead"; for (i = 1; i <= nh; i++) o = o "\t" name(i); print o; found = 1 }
    function row() { print line(); if (rn > nh) printf "#\tover\t%s\t%d\n", r[kc], rn }'
}

# plan_read_criterion_sums <plan> [test] -> `<criterion><TAB><sum>` per criterion, file order, and its `test` cell as a
# third field when a second argument is given. The sum is of the first criteria table row naming it, its cells as the
# table reader reads them, so a row reads as restated exactly when a cell's words change and never for its spacing: a
# 32-bit string hash over bytes, the same on every awk. The hashed row spells its keys in the table's old words
# (`eval-type=`, `eval=`): a sum is recorded at a dispatch and compared at the landing, maybe by a later reader, so a
# page reads the same sum under either reader and in either spelling. Only a criterion id of letters, digits, `.`, `_` and `-` is
# summed, so a sum always fits a log field. 1 none, 2 no plan.
plan_read_criterion_sums() {
  [ -f "${1:-}" ] || return 2
  plan_read_rows "$1" "$PLAN_READ_CRITERIA" criterion 2>/dev/null | LC_ALL=C awk -F'\t' -v ev="${2:-}" '
    BEGIN { for (i = 1; i < 256; i++) ord[sprintf("%c", i)] = i }
    { c = ""; e = ""
      for (i = 1; i <= NF; i++) { k = index($i, "="); f = substr($i, 1, k - 1)
        if (f == "criterion") c = substr($i, k + 1); else if (f == "test") e = substr($i, k + 1) }
      if (c !~ /^[A-Za-z0-9._-]+$/ || (c in seen)) next; seen[c] = 1
      s = "\t" $0; gsub(/\ttest-type=/, "\teval-type=", s); gsub(/\ttest=/, "\teval=", s); s = substr(s, 2)
      h = 5381; for (i = 1; i <= length(s); i++) h = (h * 33 + ord[substr(s, i, 1)]) % 4294967296
      printf "%s\t%.0f%s\n", c, h, (ev != "" ? "\t" e : ""); n++ }
    END { exit !n }'
}

# plan_read_criterion_task <plan> [<criterion>] -> `<criterion><TAB><value>` per criterion that names the task proving it,
# file order: one task id, several joined by commas, or `9` alone, the close's step. The value is the criterion's cell
# in the `Task` column of its criteria table row (the first row naming it), when the table has that column; else the
# ids of the Tasks rows whose serves cell names the criterion, in table order. A value holding no letter or digit names
# none, on a page at 15; a page at any other version names none. The person writes it; nothing derives it. 1 none, 2
# no plan.
plan_read_criterion_task() {
  [ -f "${1:-}" ] || return 2
  local v crit tasks=""
  v="$(plan_read_header "$1" canonical_sdlc_version 2>/dev/null)" || v=""
  [ "${v#*=}" = 15 ] || return 1
  crit="$(plan_read_rows "$1" "$PLAN_READ_CRITERIA" criterion 2>/dev/null)" || return 1
  case "$crit" in *$'\t'task=*) ;; *) tasks="$(plan_read_rows "$1" Tasks 2>/dev/null)" || return 1 ;; esac
  printf '%s\n\034\n%s\n' "$crit" "$tasks" | awk -F'\t' -v want="${2:-}" '
    function cell(k,   i, e) { for (i = 1; i <= NF; i++) { e = index($i, "="); if (substr($i, 1, e - 1) == k) return substr($i, e + 1) } return "" }
    $0 == "\034" { part = 1; next }
    !part { c = cell("criterion"); if (c == "" || (c in seen)) next; seen[c] = 1; ord[++n] = c; t[c] = cell("task"); next }
    { id = cell("id"); s = cell("serves"); gsub(/`/, "", s); m = split(s, a, /[ \t,]+/)
      for (j = 1; j <= m; j++) if (a[j] != "" && index("," sv[a[j]] ",", "," id ",") == 0) sv[a[j]] = sv[a[j]] (sv[a[j]] == "" ? "" : ",") id }
    END { for (i = 1; i <= n; i++) { c = ord[i]; v = (t[c] != "") ? t[c] : sv[c]
            if ((want != "" && c != want) || v !~ /[A-Za-z0-9]/) continue
            print c "\t" v; k++ }
          exit !k }'
}

# plan_read_criterion_faults <plan> -> at version 15, one line per token of a criterion's Task cell that names no row of
# the Tasks table, saying what to write. `9` is the close's step only as the whole value: beside an id it names nothing,
# so a mix of the two names nothing and is refused where it is written. 0 with faults, 1 with none, 2
# when the plan is not a file.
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

# plan_read_waits <plan> [id] -> per row, in table order: `<id><TAB>kind<TAB><kind><TAB><waits><TAB><implied>` first,
# <waits> every wait the row has as it is spelled (its kind's default, the release, its deps), comma-joined,
# so the scheduler judges these and reads no cell, and <implied> those of them no cell wrote (its kind's default, the
# release an integrate row is given), so a rule that holds for an implied wait alone is applied by its asker; then one line per
# wait, `<id><TAB>wait<TAB><token>` for one that names no row (an approval, a proof, a step, an external
# token), whose standing is the log's, and `<id><TAB>row<TAB><row id><TAB><reads>` for each row it waits on,
# <reads> the reads that name that row, comma-joined, as the row wrote them. Of <id> alone when given: 1
# when the table lacks it or there is no table, 2 when the plan is not a file.
#
# THE TOKENS ARE THE FILL'S (lib/units.sh, its scheduler): the kind's default, then the deps cell. A row of
# the nine cells waits on its deps (the rows it names, an outside event's token, an approval of the person's it
# names) and on what its kind and step imply and on nothing else. A named approval is one `wait` line, so every
# reader of a wait reads it here. The kind default and the Files matcher are units.sh's own awk, sourced, never
# restated here.
# WHICH ROWS A READ NAMES IS DECIDED HERE ALONE, and the scheduler takes its writers from these lines: a
# row id is that row, itself included, so a row that waits on itself waits for ever; a path is each other
# row whose Files write it, so a row's artifact is that row; `head` is each other row writing the tracked
# tree that does not read head itself or stands at an earlier step, `record` the same over the record;
# `merge` each integrate row; `proof:<kind>` each row of the kind that writes one, and the proof itself. A whole-run point
# writes a proof of its own kind, never the regression's, so it is no writer of `proof:regression`.
# `live:` is read as what it prefixes, and a row reading `live:head` does not read the settled head, so it
# still writes it for the rows that do. An integrate or close row also waits for the run to reach its step
# (`step:<n>`). A path's writers are found once per path, from each row's Files entries split once.
plan_read_waits() {
  [ -f "${1:-}" ] || return 2
  local rows
  rows="$(plan_read_rows "$1" Tasks)" || return 1
  bionic_need units.sh _units_cell_awk || return 2
  printf '%s\n' "$rows" | awk -F'\t' -v want="${2:-}" -v regno="$(_units_regno "$1")" "$_PLAN_READ_RELEASE_AWK$(_units_files_awk)$(_units_cell_awk)"'
    function put(i, t,   j) { if (!((i, t) in said)) { said[i, t] = 1; printf "%s\t%s\n", id[i], t } }
    # row(j, o): row i waits on row j by its read o; a row named by two reads is one line naming both.
    function row(j, o) {
      if (!(j in rs)) { rr[++nr] = j; rs[j] = o }
      else if (index("," rs[j] ",", "," o ",") == 0) rs[j] = rs[j] "," o
    }
    # writers(t): the rows whose Files write the path t, space-joined, found once per path.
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
        r = kdef(knd[i], stp[i], tsk[i])
        # A REVIEW ROW READS THE QUESTIONS ITS TASK CELL DECLARES: its live read is `live:head:<q>[+<q>]`, the token the
        # scheduler judges per question, in place of the bare default; a row with no tag keeps it.
        if (knd[i] == "review" && (q = index(tsk[i], " · questions: "))) {
          q = substr(tsk[i], q + length(" · questions: ")); e = index(q, " · "); if (e) q = substr(q, 1, e - 1)
          sub(/[^a-z,].*$/, "", q); sub(/,$/, "", q); gsub(/,/, "+", q)
          if (q != "") sub(/live:head/, "live:head:" q, r)
        }
        # THE RELEASE APPROVAL THE DEPS CELL ALREADY NAMES is not given again, so it is spelled once.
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
            for (j = 1; j <= n; j++) if (j != i && (t == "head" ? code[j] : docs[j]) && (!(t == "head" ? rhead[j] : rrec[j]) || stp[j] + 0 < stp[i] + 0)) row(j, o)
          } else if (t == "merge") {
            for (j = 1; j <= n; j++) if (j != i && knd[j] == "integrate") row(j, o)
          } else if (t ~ /^proof:/) {
            for (j = 1; j <= n; j++) if (j != i && (p == "regression" && (knd[j] == "verify" || knd[j] == "test" && !marked(tsk[j])) || p == "review" && knd[j] == "review")) row(j, o)
          } else if (t !~ /[ \t:!]/ && t ~ /[\/.*?]/) {
            m = split(writers(t), w, " "); for (x = 1; x <= m; x++) if (w[x] != i) row(w[x], o)
          }
          if (t !~ /^(head|record|merge)$/ && (t ~ /[ \t:!]/ || t !~ /[\/.*?]/)) put(i, "wait\t" t)
        }
        for (x = 1; x <= nr; x++) printf "%s\trow\t%s\t%s\n", id[i], id[rr[x]], rs[rr[x]]
      }
    }'
}

# plan_read_section <plan> <id> [key] -> the task's own section: the lines under the first heading whose first word
# is <id>, a trailing `:`, `.` or `,` dropped, to the next heading, with its leading and trailing blank lines left
# out; a `#` line inside a fenced block is the section's text, never a heading, so a fence neither starts one nor
# ends one. With <key>: the value of the section's first `<key>: <value>` line. 1 when there is no such section or key,
# 2 when the plan is not a file. THE RULE IS ONE STRING, so every reader and every writer of a task's section finds
# the same heading: the act that writes a row's suites into its section takes `heading()` and `fenced()` from here.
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

# plan_read_heading <plan> <name>[|<name>...] -> `<line><TAB><name><TAB><rest>` for each `## ` heading one of the names
# names, by the rule above, in file order, <rest> being the heading's words after the name; a heading inside a fenced
# block is an example and is not one. 1 when there is none, 2 when the plan is not a file. Lines are counted after a
# lone CR has ended one, so a CR-only plan names the line its reader sees.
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

# WHAT A VERSION-15 PLAN HOLDS is what a person wrote: its header, Goal, Problem, Design, Test design, Tasks and a
# section per task. The machine's sections are gone to the log (the verification matrix, the state and the handoff), a
# Tasks row is its nine authored cells, and a header key stays only if the reader answers from it. The keys below were
# the run's own state written into its header (an abandon, a clean-up, the current step and its approvals), which the
# log carries now; the list is this one place, so a key the version-15 header loses is added here.
PLAN_READ_GONE_KEYS="abandoned cleaned current approved-by"
PLAN_READ_GONE_SECTIONS="Verification Matrix|SDLC State|Handoff"
PLAN_READ_NINE="id step kind task deps size serves files artifact"

# plan_read_faults <plan> -> at version 15, one line per part of the plan that version has no place for, each naming
# where it is: `line <n>: ## <name>` per machine section, `line <n>: the Tasks table holds the cell <name>` per cell
# outside the nine (the header's line), `header key <key>:` per key the reader does not answer from. A plan at any other
# version has none here. 0 with faults, 1 with none, 2 when the plan is not a file.
plan_read_faults() {
  [ -f "${1:-}" ] || return 2
  local v secs cells keys
  v="$(plan_read_header "$1" canonical_sdlc_version)" || return 1
  [ "${v#*=}" = 15 ] || return 1
  secs="$(plan_read_heading "$1" "$PLAN_READ_GONE_SECTIONS" | awk -F'\t' '{
    print "line " $1 ": ## " $2 " — a version-15 plan holds no verification matrix, state or handoff section" }')" || :
  cells="$(_plan_read_lines "$1" | awk -v sec=Tasks -v key=id -v nine=" $PLAN_READ_NINE " '
    function start(   i) {
      for (i = 1; i <= nh; i++) if (index(nine, " " name(i) " ") == 0)
        print "line " NR ": the Tasks table holds the cell " name(i) " — a version-15 row is its nine authored cells"
      stop = 1
    }
    function row() { }'"$_PLAN_READ_TABLE")" || :
  keys="$(plan_read_header "$1" | awk -F= -v gone=" $PLAN_READ_GONE_KEYS " 'index(gone, " " $1 " ") {
    print "header key " $1 ": — the log holds this fact now, and the reader answers from no such key" }')" || :
  [ -n "$secs$cells$keys" ] || return 1
  local l; for l in "$secs" "$cells" "$keys"; do [ -z "$l" ] || printf '%s\n' "$l"; done
}
