#!/bin/bash
# one-reader-check.sh [<root>] — what the one-reader rule names in a checkout, listed and counted. <root>
# defaults to the checkout this script sits in. Executed, never sourced; bash 3.2.
#
# It reads every `*.sh` file under <root>/hooks and <root>/payload/scripts (symlinks not followed) and, for names
# alone, every file under those two, every `*.sh` file under <root>/tests outside tests/fixtures/ and the files of
# the loaded skill set. It prints one finding per line, `<kind>TAB<where>TAB<detail>`, then the twelve counts as
# the last twelve lines, one `key=value` each, in this order:
#
#   parsers=<n>        files that parse a plan or a log, outside the reader's own files
#   plan_writers=<n>   files that write a plan
#   shared_types=<n>   event types appended by two or more functions
#   hook_refusals=<n>  refusal call sites inside a registered hook's own file
#   loader_copies=<n>  files holding a pasted copy of the loader block
#   unheard_folds=<n>  lines that take the run's fold or a reader answer and lose its exit
#   names=<n>          lines that name a retired verb, a removed file or function, or a deleted plan section,
#                      and entries of KEPT_COPIES that admit no line
#   load_guards=<n>    hand-written load-once guards and self-dirs, beside lib/loader.sh `bionic_need`
#   git_homes=<n>      lines that look up the common git directory, beside lib/root.sh `git_common_dir`
#   field_readers=<n>  lines that read a record's field by a key they are handed, beside lib/fields.sh
#   unruled=<n>        log writers of a type the log does not rule, beside lib/log.sh LOG_TYPES
#   homes=<n>          lines that spell a merged concept's shape (HOME_SHAPES) outside its home
#
# Exit 1 when a count REFUSING names is above nought, with one stderr line per finding,
# `one-reader-check: refused — <kind> <file>:<line>` (a shared type with its writers, a kept entry by the entry);
# tests/lib/lint.sh reads the same refusals. Exit 2 when <root> holds no hooks/ and payload/scripts/, or no kind
# table it can read; else 0. A comment line, or the comment a function line ends on, is never a parse, a write or a
# refusal; the loader's BEGIN marker is the one comment read, and a name is read in a comment as in code.
#
# THE DEFINITIONS, each a property of one line. A line's COMMAND, for an operand or a pattern, is the text from the
# last `|`, `;` or `&` before it, or from the `$(` or `<(` it sits in, quotes kept whole.
#   - A PARSE names a plan's or a log's grammar, or hands a plan or a log to a text reader. The grammar is a section
#     heading (`SDLC State`, `Verification Matrix`, `Tasks`) matched against input: its `##` gap spelt as a pattern,
#     inside `/…/` or after `^`, after awk, sed, grep or case on its line, compared by `==`, `!=`, `~`, ` =`, index
#     or match, a case arm, or alone in a string a command or an assignment takes; a heading in a message or a print
#     is none. It is also a record shape `line/v1`, `owed/v1`, `run/v1`, but not the `<shape>|ev=` a writer starts
#     its line with and not in the words a printf, echo or print starts with. A text reader takes a plan or log
#     operand when awk, sed, grep, cut, head, tail or cat is in the operand's command; when that command does not
#     begin on the line, a reader anywhere before it counts, or a program's closing quote right before it
#     (`' "$plan"`) on a line that is no printf or echo. So does the input of a `while read` loop. Outside
#     lib/log.sh, so do `<` of a log operand and any command but a tree function or a builtin.
#   - A PLAN OPERAND is a variable whose name holds `plan` or `PLAN` and does not end in dir, root or an `s`;
#     `PV_NEW`, the poker's working copy of the plan; or a quoted path ending `.plan.md`. A LOG OPERAND is
#     `RUN_LOG`, `LOG_READ`, a path ending `run.log`, or a variable the file set from `reader_log`, `reader_log_in`
#     or `line_record` on that line or above, or such a call.
#   - A PLAN WRITE puts a plan operand where a write lands in its own command: after `>` or `>>`, as the
#     destination of mv or cp, after tee, or after `sed -i`.
#   - AN EVENT WRITER is the function holding a `log_append <type>` or `line_event <plan> <type>` call, or a printed
#     or put line starting `<shape>|ev=<type>` not after a `^`; in a reader's file a printed one counts only when the
#     line appends it with `>>`. A type named by a variable is `?` and never paired; two writers of one type are a
#     `shared` finding. A function whose `log_append` type is a variable is a PASS-THROUGH: a call of it whose first
#     argument that is no expansion is a ruled type (lib/log.sh LOG_TYPES) makes the caller a writer of that type.
#   - A REFUSAL is a refusal primitive called with its words (`refuse exit2|deny|block`, `fold_block`,
#     `dp_finding`, `patrol_deny`, `dp_not_checked`, `deny`, `block`) in a file hooks/hooks.json runs.
#   - A LOADER COPY is a file other than lib/loader.sh with the loader block's BEGIN marker.
#   - A LOAD GUARD is a source of a `*.sh` file under a marker of its own (`declare -F <name>`, or `[ -n` or `[ -z`
#     of a `${VAR:-}`): the marker before the source on its line, or on a line above that ends in `then`, `{`, `||`
#     or `&&` and whose block, by indent, holds the source. A SELF-DIR is a function named `…dir` that reads
#     BASH_SOURCE on its line or the next. BOOT_LINE, the bootstrap line a library opens with, is admitted whole.
#   - A LOOKUP is a line naming the flag `git-common-di[r]`, outside lib/root.sh.
#   - A FIELD READER is, outside lib/fields.sh, an awk `index(<f>, <key>) == 1` at a field the line walks to (`$i`,
#     `f[i]`) with a key that is a variable, `<var> "="`, or a literal `"<key>="` whose value the line takes by
#     `substr(<f>,`; or a shell case arm `"$<var>="*)` at a field. A key at a fixed place or in a plain variable, a
#     walk from the first cell, a literal key the line only tests, or a word between blanks, is none.
#   - A HOME'S SHAPE is a line matching a pattern of HOME_SHAPES outside that pattern's home file; a pid joined to
#     a name is none here.
#   Those four are read in hooks/ and payload/scripts/ alone.
#   - AN UNRULED WRITER is a call of `log_append`, `line_event` or a pass-through in a command's place whose type is
#     a literal LOG_TYPES does not hold, or is neither a word nor an expansion.
#   - AN UNHEARD FOLD is a line outside lib/proof.sh and the reader's files that calls _proof_facts, _proof_ask,
#     reader_main, reader_facts, reader_events or the reader program and pipes it, feeds a process substitution,
#     assigns it to a local, or takes it in a $( ) whose exit no `||`, `&&`, `=$?` or `if` reads on that line.
#   - A NAME is a line names_standing finds: a verb the poker no longer has, in the shape of a use where the word is
#     also English (the poker run with it, a function named for it, a poker case arm), else as its own word; the
#     plan reader's list of refused keys is none. It is also, as its own word, a removed file's name: the landing
#     record's and the asks register's (`landing[-]proofs.log`, `asks.stat[e]`), admitted in a reader's file, and
#     the deleted scripts' (`stop[-]guard.sh`, `agent[-]context[-]guard.sh`, `bring[-]forward.sh`), admitted
#     nowhere; and a removed function's name, or a verb's that is no English word. In the loaded set (walls.sh
#     `loaded_set`, asked) it is also a deleted plan section, by its `##` heading or the deletion list's words
#     (`the verificatio[n] matrix`), admitted nowhere, as under tests/. A pattern brackets a hyphen or a letter
#     (`[-]`, `[t]`) so that no name stands whole in this file.
#     The stored summaries' file names are admitted under tests/ alone, to plant a leftover.
#
# READER_FILES are the reader's files: a parse inside one is admitted. KEPT_COPIES are `<file>:<function>` entries
# in which a load guard, a self-dir, a lookup, a field reader or a home's shape is admitted; an entry whose file is
# read and in which it admits nothing is a finding counted with the names, and a root that holds no file of an entry
# does not judge it. Nothing else is admitted.

set -uo pipefail

READER_FILES="payload/scripts/lib/reader.sh payload/scripts/lib/plan-read.sh payload/scripts/lib/fields.sh"
LOG_OWNER="payload/scripts/lib/log.sh"
# Why each is kept: the first five are install roots, which find their own folder before any library, and the
# remover must not depend on the plugin it removes; roots.sh's self-dir feeds the payload's path; checks.sh reads
# walls.sh's path and probes the loader by its own folder. The tick's gate requests tell an empty head= from none, and the ledger counts an
# empty name=, which line_kv cannot. The walls and the dispatch library spell a roster before loading the roster
# library, or in a refusal's words. The rest load no home of theirs: the sweep stats many files in one process, the
# settings writer and the remover read a mode without the markers library, the whole run asks the gate from its
# tree, the release page joins its own words, and the subagents path is built where the stop library is not loaded.
KEPT_COPIES="payload/scripts/doctor.sh:_doctor_self_dir payload/scripts/setup.sh:_setup_self_dir payload/scripts/version.sh:_version_self_dir payload/scripts/close-out.sh:_co_self_dir payload/scripts/remove.sh:_rm_self_dir payload/scripts/remove.sh:_rm_claude_home payload/scripts/lib/roots.sh:_roots_self_dir payload/scripts/lib/checks.sh:_bionic_checks_self_dir payload/scripts/lib/checks.sh:bionic_check_wall_probe hooks/poker/tick.sh:gate_requests payload/scripts/lib/units.sh:_units_ledger payload/scripts/lib/walls.sh:_eg_roster_path payload/scripts/lib/walls.sh:_bsg_budget_read payload/scripts/lib/walls.sh:wall_background_suite_guard payload/scripts/lib/dispatch.sh:dispatch_say hooks/poker/roster.sh:poker_verb_sweep payload/scripts/lib/deps.sh:_dep_settings_write_jq payload/scripts/remove.sh:_rm_write payload/scripts/remove.sh:_rm_mode_of hooks/poker/proof.sh:poker_verb_regression_run hooks/poker/plan.sh:poker_verb_release_approval hooks/poker/plan.sh:amend_unplaced hooks/poker/roster.sh:poker_verb_adopt hooks/preflight-probe.sh:report_roster_coverage hooks/session-poker.sh:session_subagent_dir payload/scripts/lib/observe.sh:agent_log_newest payload/scripts/lib/observe.sh:observe_agent"
REFUSING="parsers plan_writers shared_types hook_refusals loader_copies unheard_folds names load_guards git_homes field_readers unruled homes"
# Each `<home>|<what to use>|<pattern>`: a bracketed letter keeps this file from matching one.
HOME_SHAPES='payload/scripts/lib/roster.sh|roster path: use roster_path|tmp/roster-[$]
payload/scripts/lib/time.sh|pinned clock: use time_now|BIONIC_NOW_EPOC[H]
payload/scripts/lib/root.sh|preamble: use project_root_or_refuse|cannot resolve the working director[y]
payload/scripts/lib/root.sh|random name: use bionic_new or bionic_id|[$][{]?RANDO[M]
payload/scripts/lib/time.sh|instant: use iso_now|date -u [+]%Y-%m-%dT%H:%M:%S[Z]
payload/scripts/lib/time.sh|epoch to instant: use epoch_iso or time_local|dat[e] (-u )?-r "?[$]|dat[e] (-u )?-d "?@
payload/scripts/lib/time.sh|file mtime: use file_mtime|stat -c %[Y]|stat -f %[m]
payload/scripts/lib/time.sh|instant to epoch: use iso_epoch|dat[e] (-u )?-j (-u )?-f|days_from_civi[l]
payload/scripts/lib/markers.sh|file mode: use _markers_file_mode|stat (-L )?-f .?%L[p]
payload/scripts/lib/root.sh|is repo: use is_repo|rev-parse --git-di[r] >/dev/nul[l]
payload/scripts/lib/resources.sh|cores: use _res_host_cores|hw[.]ncp[u]|[$][(]npro[c]
payload/scripts/lib/line.sh|merge ask key: use line_merge_ask_key|pr-close[d]
payload/scripts/lib/run.sh|no working branch: use run_no_branch_why|no-working-branc[h]
payload/scripts/lib/english.sh|english list: use english_list or _ENGLISH_AWK|" and " [(][a-z]+ - [a-z0-9]+[)] " mor[e]
payload/scripts/lib/suite.sh|suite scrub: use BIONIC_SUITE_SCRUB|unset [^#]*BIONIC_GATE_DI[R]
payload/scripts/lib/stop.sh|subagents dir: use _sg_subagents_dir|/subagent[s]
payload/scripts/lib/gate.sh|ask through a file: use gate_ask_here|gate_ask_int[o] "[$]
payload/scripts/lib/roots.sh|claude home: use claude_home|BIONIC_CLAUDE_HOM[E]:-'
# Built by printf, each `|` and `.` an argument, so no line here is the bootstrap line or reads as a guard.
BOOT_LINE="$(printf 'declare -F bionic_need >/dev/null 2>&1 %s%s case "${BASH_SOURCE[0]}" in */*) %s "${BASH_SOURCE[0]%%/*}/loader.sh" ;; *) %s ./loader.sh ;; esac' '|' '|' . .)"

case "${BASH_SOURCE[0]}" in */*) _orc_dir="${BASH_SOURCE[0]%/*}" ;; *) _orc_dir="." ;; esac
root="${1:-$(cd "$_orc_dir/../.." && pwd -P)}"
if [ ! -d "$root/hooks" ] || [ ! -d "$root/payload/scripts" ]; then
  printf 'one-reader-check: %s holds no hooks/ and payload/scripts/\n' "$root" >&2
  exit 2
fi
# The loaded set is the net-zero wall's, asked of the walls library here and read in <root>.
loaded_members="$( . "$_orc_dir/lib/walls.sh" >/dev/null 2>&1 && loaded_set)"
if [ -z "$loaded_members" ]; then
  printf 'one-reader-check: %s/lib/walls.sh names no loaded set\n' "$_orc_dir" >&2
  exit 2
fi
# The ruled kinds: <root>'s own lib/log.sh table, read as text, never run.
log_table="$root/payload/scripts/lib/log.sh"
[ -f "$log_table" ] || { printf 'one-reader-check: %s is no file, so no event type is declared\n' "$log_table" >&2; exit 2; }
ruled_types="$(LC_ALL=C awk -v f="$log_table" '
  /^[ \t]*#/ { next }
  /^LOG_TYPES="([$][{]LOG_TYPES[}])?[ a-z-]*"$/ {
    v = $0; sub(/^LOG_TYPES="/, "", v); sub(/"$/, "", v)
    if (!sub(/^[$][{]LOG_TYPES[}]/, "", v)) set = ""
    set = set " " v; n++; next
  }
  { s = $0; gsub(/[$][{]LOG_TYPES(:?-[^}]*)?[}]|[$]LOG_TYPES([^A-Za-z0-9_]|$)/, " ", s) }
  s ~ /(^|[^A-Za-z0-9_])LOG_TYPES([^A-Za-z0-9_]|$)/ {
    printf "one-reader-check: %s:%d names LOG_TYPES outside its two shapes, so no event type is declared\n", f, FNR > "/dev/stderr"
    bad = 1; exit 2
  }
  END {
    if (bad) exit 2
    gsub(/^ +| +$/, "", set); gsub(/ +/, " ", set)
    if (!n || set == "") { printf "one-reader-check: %s names no event type\n", f > "/dev/stderr"; exit 2 }
    print set
  }' "$log_table")" || exit 2
cd "$root" || exit 2

hook_files="$(/usr/bin/grep -o -E 'hooks/[A-Za-z0-9_.-]+\.sh' hooks/hooks.json 2>/dev/null | LC_ALL=C sort -u | tr '\n' ' ')"
files=()
while IFS= read -r f; do files+=("$f"); done < <(find hooks payload/scripts -type f -name '*.sh' | LC_ALL=C sort)
[ "${#files[@]}" -gt 0 ] || files=(/dev/null)
tree_fns="$(/usr/bin/grep -h -o -E '^[[:space:]]*[A-Za-z_][A-Za-z0-9_:-]*[[:space:]]*\(\)' "${files[@]}" | tr -d ' \t()' | tr '\n' ' ')"
suite_files=(); loaded_files=()
while IFS= read -r f; do suite_files+=("$f"); done < <(find tests -type f -name '*.sh' ! -path 'tests/fixtures/*' 2>/dev/null | LC_ALL=C sort)
# Unquoted: each member's `*` expands in <root>.
for f in $loaded_members; do [ -f "$f" ] && loaded_files+=("$f"); done

names_found() {  # <file or directory>... -> `<file>:<line>:<text>` for each line naming a retired verb, one line per search
  local g='anchor[s]|patro[l]|wai[t]|cove[r]|epic[-]row|continuation[-]fill|interval[-]default|windo[w]|fill[-]report|dispositio[n]'
  /usr/bin/grep -rnE 'launch[-]sync|ledger[-](add|set)|task[-](set|split)|tasks[-]prose|row[-_]landed|session-poker\.sh"? delive[r]|`delive[r]`|delive[r] <(row|id)>|^ *delive[r]\)' "$@"
  /usr/bin/grep -rnE 'matrix[-](set|retier|render)|waive[-]row|poker_verb_discharg[e]|discharg[e]\)|(session-poker\.sh|plan_verb_open|plan_verb_swa[p]|pv_next) discharg[e]' "$@"
  /usr/bin/grep -rnE "(session-poker\\.sh|\\\$\\{?[A-Za-z_]*(poker|POKER)[A-Za-z_]*\\}?)[\"']? ($g)([^a-z_-]|\$)|poker_verb_(${g//[-]/_})([^a-z_]|\$)" "$@"
  /usr/bin/grep -rnE --include='*poker*.sh' "^ *([a-z-]+\\|)*($g)(\\|[a-z-]+)*\\)" "$@"
  /usr/bin/grep -rnE 'step[-](line|field)|regressio[n][-]runs|regression_runs_coun[t]|units_set_curren[t]|units_step_(line|fields)|poker_verb_regressio[n]\b|\|budge[t]\||\|regressio[n]\|shar[e]\||confirm[-_]row|matrix_block_ke[y]|poker_verb_budge[t]|budge[t][-]override|session-poker\.sh"? budge[t]|^  budge[t]\)$' "$@" \
    | /usr/bin/grep -v -e 'PLAN_READ_GONE_KEYS='
  /usr/bin/grep -rnE '(^|[^A-Za-z0-9_])(landing[-]proofs\.log|asks\.stat[e])([^A-Za-z0-9_]|$)' "$@" \
    | awk -F: -v r=" $READER_FILES " '!index(r, " " $1 " ")'
  /usr/bin/grep -rnE '(^|[^A-Za-z0-9_])(stop[-]guard|agent[-]context[-]guard|bring[-]forward|translat[e]|deb[t])\.sh([^A-Za-z0-9_]|$)' "$@"
  /usr/bin/grep -rnE '[.]presen[t]([^A-Za-z0-9_]|$)|[.]312461534[7][.]|bionic-presen[t]' "$@" | awk -F: '$1 !~ /^tests\//'
  /usr/bin/grep -rnE '(^|[^A-Za-z0-9_-])translat[e] +("[^"]*"|[$][^ ]*) +(events|gaps)([^A-Za-z0-9_]|$)|declare -F translat[e]([^A-Za-z0-9_]|$)' "$@"
  /usr/bin/grep -rnE '(^|[^A-Za-z0-9_])(plan_verb_swa[p]|plan_bring_forwar[d]|ensure_walk_pointe[r]|walk_pointer_wante[d]|lift_contract_field[s]|brief_validate_field[s]|brief_body_advisorie[s]|dp_scaffold_marke[d]|scale_branch_numbe[r]|units_step_fiel[d]|bf_mai[n]|matrix_bloc[k]|matrix_hea[d]|matrix_row_waive[r]|matrix_v1[5]|units_suspec[t]|suspect_line[s]|_units_dep_aw[k]|units_thread_row[s]|alias_gone_cel[l]|reader_brough[t]|reader_brought_a[t]|log_men[d]|log_mend_al[l]|_log_sam[e]|_log_edg[e]|_log_edge_o[f]|_log_fro[m]|LOG_MEND_WH[Y]|LOG_WHOL[E]|LOG_EDGE_TEX[T]|LOG_EDGE_A[T]|reader_landing_recor[d]|reader_sessio[n]|presen[t]_(at|log|read|state|lists|lists_read|both|hold|facts|ask|answer|rounds)|_presen[t]_[a-z_]+|_?PRESEN[T]_[A-Z_]+|log_answers_dro[p]|line_answer[s](_v3)?|line_hol[d]|_proof_presen[t]|presen[t]\.sh|plan_read_droppe[d]|plan_read_block[s]|proof_debt_ledger_pat[h]|co_debt_gap[s]|co_debt_gaps_loa[d]|co_debt_note[s]|poker_verb_deb[t]|proof_debt_even[t]|proof_debt_item[s]|proof_debt_hit[s]|proof_debt_row_count[s]|proof_record_debt[s]|_line_deb[t]|co_deb[t]s|co_debt_line[s]|co_debt_refusa[l]|co_debt_car[d]|co_carried_debt[s]|_card_debt_refus[e]|debt_line_o[k]|DEBT_LINE_ER[E]|DEBT_TABLE_KIND[S]|DEBT_KIND[S]|PROOF_DEBT_KIND[S]|_run_translatio[n]|translate_has_stat[e]|translate_state_ke[y]|translate_ledge[r]|TRANSLATE_HOME[S]|finding[-]stated|continuation[-]fill|interval[-]default|fill[-]report)([^A-Za-z0-9_]|$)' "$@"
}

names_standing() {  # -> `<file>:<line>:<text>` for each line naming a retired verb or, in the loaded set, a deleted plan section
  {
    names_found hooks payload/scripts ${suite_files[@]+"${suite_files[@]}"} ${loaded_files[@]+"${loaded_files[@]}"}
    [ "${#loaded_files[@]}" -eq 0 ] || /usr/bin/grep -HniE \
      '[#][#] +(verification matri[x]|sdlc stat[e]|handof[f]|dispatch ledge[r])|the (verificatio[n] matrix|stat[e] section|handof[f] section|dispatc[h] ledger)' \
      "${loaded_files[@]}"
  } | LC_ALL=C sort -t: -k1,1 -k2,2n -u
}

# `\/` and `[#]` stand where the grammar has a bare character, so this file matches none of its own patterns.
# Lines are read as bytes: a walk a character at a time stops on a line that is no valid UTF-8.
TREE_FNS="$tree_fns" NAMED="$(names_standing)" BOOT_LINE="$BOOT_LINE" HOME_SHAPES="$HOME_SHAPES" LC_ALL=C awk -v q="'" -v admitted=" $READER_FILES " -v hooks=" $hook_files " -v ruled=" $ruled_types " \
  -v kept=" $KEPT_COPIES " -v refusing=" $REFUSING " -v owner="$LOG_OWNER" '
  function litkv(s,   x) {  # 1 when s reads a literal key at a walked field and takes the value on the same line
    if (!match(s, awklit)) return 0
    x = substr(s, RSTART + 6, RLENGTH - 6); sub(/[ \t]*,.*/, "", x)
    return index(s, "substr(" x ",") > 0
  }
  function opname(s) {  # one operand token -> 1 when it names a plan, 2 a log
    if (s ~ / $/) return 2
    if (s ~ /\.plan\.md"?$/) return 1
    if (s ~ /run\.log"?$/) return 2
    gsub(/["${}]/, "", s)
    if (s == "PV_NEW") return 1
    if (s == "RUN_LOG" || s == "LOG_READ" || (s in logv)) return 2
    if (s !~ /[Pp]lan|PLAN/) return 0
    return s !~ /([Dd]ir|DIR|[Rr]oot|ROOT|[sS])$/
  }
  function cmdseg(s,   i, c, top, st, beg) {  # the command the end of s sits in; QS is 1 when that is a single quote
    top = 0; st[0] = 0; beg[0] = 1
    for (i = 1; i <= length(s); i++) {
      c = substr(s, i, 1)
      if (st[top] == 1) { if (c == q) st[top] = 0; continue }
      if (c == "\\") { i++; continue }
      if ((c == "$" || (st[top] == 0 && c == "<")) && substr(s, i + 1, 1) == "(") { st[++top] = 0; beg[top] = i + 2; i++; continue }
      if (st[top] == 2) { if (c == "\"") st[top] = 0; continue }
      if (c == q) st[top] = 1; else if (c == "\"") st[top] = 2
      else if (c == ")" && top > 0) top--; else if (c ~ /[|;&]/) beg[top] = i + 1
    }
    QS = st[top]; return SEG = substr(s, beg[top])
  }
  function alien(seg) {  # 1 when the command seg starts is neither a function of the tree nor a builtin given a path
    while (sub(/^[ \t]*((if|then|do|else|elif|while|until|time)[ \t]|[^ \t()]+([(][)]|[)])[ \t]|[A-Za-z_][A-Za-z0-9_]*=("[^"]*"|[^ \t"]*)[ \t])/, "", seg)) ;
    if (seg ~ /^[ \t]*[A-Za-z_][A-Za-z0-9_]*=/ || !match(seg, known)) return 0
    seg = substr(seg, 1, RLENGTH); sub(/ $/, "", seg); sub(/.*[ \t{(!]/, "", seg)
    return !index(" " ENVIRON["TREE_FNS"] " test printf echo read local case for ", " " seg " ")
  }
  function scan(s, pre, rest, tok, o) {  # sets nread and nwrite: operands this line reads and writes
    nread = 0; nwrite = 0
    rest = s
    while (match(rest, /"?\$\{?[A-Za-z_][A-Za-z0-9_]*\}?"?|"[^"$]*\$[^"]*(\.plan\.md|run\.log)"|[$][(](reader_log|reader_log_in|line_record) /)) {
      tok = substr(rest, RSTART, RLENGTH); pre = pre substr(rest, 1, RSTART - 1)
      rest = substr(rest, RSTART + RLENGTH)
      if (rest != "" && rest !~ /^[ \t;)|&]/ && tok !~ / $/) { pre = pre tok; continue }
      if (pre !~ /=$/ && (o = opname(tok))) {  # a write is of a plan, judged in the command the operand sits in
        if (o == 1 && (cmdseg(pre) ~ /(^|[^0-9<&])>>? *$/ || SEG ~ /(^|[^A-Za-z0-9_-])(mv|cp)( +-[A-Za-z]+)* +[^ ;|&-][^ ;|&]* +$/ \
            || SEG ~ /(^|[^A-Za-z0-9_-])tee( +-a)? +$/ || SEG ~ /(^|[^A-Za-z0-9_-])sed +-i/)) nwrite++
        else if (cmdseg(pre) ~ rd || ((SEG !~ known || QS == 1) && (pre ~ rd || (pre ~ (q " *$") && s !~ /(^|[^A-Za-z0-9_])(printf|echo) /))) || \
                 (pre ~ /(^|[^<])< *$/ && s ~ /(^|[^A-Za-z0-9_])(done|read) /)) nread++
        else if (o == 2 && FILENAME != owner && (pre ~ /(^|[^<0-9])< *$/ || alien(cmdseg(pre)))) nread++
      }
      pre = pre tok
    }
  }
  function grammar(s,   t, pre, b) {  # a shape counts unless it is in the words a print starts with
    gsub(/(line|owed|run)\/v1[|]ev=/, "", s); t = s
    while (match(t, /(^|[^A-Za-z0-9_-])(line|owed|run)\/v1/)) {
      pre = pre substr(t, 1, RSTART); t = substr(t, RSTART + RLENGTH); b = pre; sub(qt nq "*$", "", b)
      if (pre !~ (qt nq "*$") || b !~ /(printf|echo|print)( +-[-a-z]*)* *$/) return 1
    }
    return heading(s)
  }
  function heading(s,   pre, hd, b) {  # 1 when a section heading on the line is matched against input, not words
    while (match(s, /[#][#](\[\[:space:\]\][+*]?|\\s[+*]?|[ \t+*])+(SDLC State|Verification Matrix|Tasks)/)) {
      hd = substr(s, RSTART, RLENGTH); pre = pre substr(s, 1, RSTART - 1); s = substr(s, RSTART + RLENGTH)
      b = pre; sub(qt nq "*$", "", b)
      if (hd !~ /^[#][#] [A-Z]/ || pre ~ /[\/^][^ ]*$/ || pre ~ /(^|[^A-Za-z0-9_.-])(awk|sed|grep|case) / \
          || b ~ /(==|!=|~|[ \t]=|(index|match)\([^)]*) *$/ || s ~ ("^" qt "?[*]?[)]") \
          || (pre ~ (qt "$") && s ~ ("^[$]?" qt) && b ~ /(^[ \t]*[A-Za-z_][A-Za-z0-9_]* +|[=(]) *$/ && b !~ /(print|printf|echo) *$/)) return 1
      pre = pre hd
    }
    return 0
  }
  function unheard(s,   seen, pre, post, cut) {  # 1 when the line takes the fold or a reader answer with its exit lost
    while (match(s, /(^|[^A-Za-z0-9_-])([_]proof_facts|[_]proof_ask|reader[_]main|reader[_]facts|reader[_]events)([^A-Za-z0-9_(-]|$)|(bas[h]|s[h])( +-[a-z]+)* +"?[^ |;&]*(reader[.]sh|READE[R]\}?)"?([^A-Za-z0-9_]|$)/)) {
      pre = seen substr(s, 1, RSTART); post = substr(s, RSTART + RLENGTH - 1)
      seen = seen substr(s, 1, RSTART + RLENGTH - 1); s = substr(s, RSTART + RLENGTH - 1)
      if (pre ~ /(declare|typeset) +-[fF] *.?$|command +-v *.?$/) continue
      cut = post; sub(/(;|\|\||&&).*/, "", cut)
      if (cut ~ /(^|[^|])[|]([^|]|$)/ || pre ~ /<\(/) return 1
      if (pre !~ /\$\(/) continue
      if (pre ~ /(^|[^A-Za-z0-9_])(local|export|readonly|declare|typeset)( +-[A-Za-z]+)* +[A-Za-z_][A-Za-z0-9_]*=/) return 1
      if (pre ~ /^[ \t]*(if|elif|while|until|!)[ \t]/ || post ~ /(\|\||&&)|=\$\?/) continue
      return 1
    }
    return 0
  }
  function writer(type, file, fnr, f) {
    if (type !~ /^[a-z][a-z-]*$/) type = "?"
    wl[++nw] = "writer\t" type "\t" file ":" fnr " " f
    if (type == "?") return
    id = file ":" f
    if (!((type, id) in seen)) {
      seen[type, id] = 1; nwr[type]++; ids[type] = ids[type] (ids[type] == "" ? "" : " ") id
      at[type] = at[type] (at[type] == "" ? "" : ", ") file ":" fnr " " f
      if (!(type in tseen)) { tseen[type] = 1; tord[++nt] = type }
    }
  }
  function rf(c) { return index(refusing, " " c " ") > 0 }  # 1 when count <c> refuses
  function cmdpos(pre) {  # 1 when what follows pre stands where a command starts, past any assignments
    while (sub(/[ \t]*[A-Za-z_][A-Za-z0-9_]*=("[^"]*"|[^ \t"]*)[ \t]*$/, "", pre)) ;
    return pre ~ /(^|[;&|({!]|[$][(]|(^|[^A-Za-z0-9_])(then|do|else|if|elif|while|until))[ \t]*$/
  }
  function unruled(t, where) { ul2[++nur] = "unruled\t" where "\t" t }
  function copy(kind, cnt, where, detail, f,   k) {  # one copy of an idiom with a home, unless its function is kept
    k = FILENAME ":" f
    if (index(kept, " " k " ")) { kadm[k] = 1; return }
    ncp++; cpk[ncp] = kind; cpc[ncp] = cnt; cpw[ncp] = where; cpd[ncp] = detail; ncnt[cnt]++
  }
  function passed(s,   n, w, i, j, t) {  # the first literal type a call of a pass-through on line s hands it, or nothing
    n = split(s, w, /[ \t]+/)
    for (i = 1; i < n; i++) {
      t = w[i]; sub(/^[!({]*([$][(])?/, "", t)
      if (!(t in pass) || (i > 1 && !cmdpos(w[i - 1]) && w[i] !~ /^[!({$]/)) continue
      for (j = i + 1; j <= n; j++) {
        if (w[j] ~ /^([;|&)\\]|[0-9]?[<>])/) break
        t = w[j]; gsub(qt, "", t); sub(/[;|&)].*$/, "", t)
        if (t ~ /^[$]/) continue
        return t
      }
    }
    return ""
  }
  BEGIN { qt = "[\"" q "]"; nq = "[^\"" q "]"; rd = "(^|[^A-Za-z0-9_.-])(awk|sed|grep|cut|head|tail|cat) "
    rt = ruled; gsub(/^ +| +$/, "", rt); gsub(/ +/, "|", rt); rre = "[ \t]\"?(" rt ")\"?([ \t;)]|$)"
    known = "^[ \t{(!]*([A-Za-z_][A-Za-z0-9_]*=[^ ]* +)*[A-Za-z_/][A-Za-z0-9_/.-]*( |$)"
    boot = ENVIRON["BOOT_LINE"]; loader = "payload/scripts/lib/loader.sh"; rootlib = "payload/scripts/lib/root.sh"
    fieldslib = "payload/scripts/lib/fields.sh"
    nhs = split(ENVIRON["HOME_SHAPES"], hl, "\n")
    for (i = 1; i <= nhs; i++) { split(hl[i], x, "|"); hsh[i] = x[1]; hsw[i] = x[2]; hsp[i] = substr(hl[i], length(x[1] x[2]) + 3) }
    srcre = "(^|[;&|(){!]|[ \t](then|do|else))[ \t]*([.]|source)[ \t]+[\"$/A-Za-z_.~].*[.]sh([\"" q " \t;)|&]|$)"
    markre = "declare -F [A-Za-z_]|[[][[]? +-[nz] +\"?[$][{][A-Za-z_][A-Za-z0-9_]*:-[}]\"? +[]]"
    awkkv = "index[(]([$][A-Za-z_][A-Za-z0-9_]*|[A-Za-z_][A-Za-z0-9_]*[[][A-Za-z_][A-Za-z0-9_]*[]])[ \t]*,[ \t]*[A-Za-z_][A-Za-z0-9_]*[ \t]*\"=\"[)][ \t]*==[ \t]*1"
    walk1 = "for[ \t]*[(][ \t]*[A-Za-z_][A-Za-z0-9_]*[ \t]*=[ \t]*1[ \t]*;"
    awklit = "index[(]([$][A-Za-z_][A-Za-z0-9_]*|[A-Za-z_][A-Za-z0-9_]*[[][A-Za-z_][A-Za-z0-9_]*[]])[ \t]*,[ \t]*\"[A-Za-z_][A-Za-z0-9_-]*=\"[)][ \t]*==[ \t]*1"
    shkv = "(^|[ \t(])\"[$][{]?[A-Za-z_0-9]+[}]?=\"[*][)]"
    lg = "use bionic_need (" loader ")" }
  FNR == 1 { depth = 0; fn[0] = "-"; ind[0] = -1; gopen = 0; pend = ""; readf[FILENAME] = 1; split("", logv) }
  /^[#] --- bionic-loader\/v2 BEGIN/ && FILENAME != "payload/scripts/lib/loader.sh" { ll[++nl] = "loader\t" FILENAME "\t:" FNR }
  /^[ \t]*#/ { next }
  {
    line = $0; isdef = 0
    if (match(line, /^[ \t]*[A-Za-z_][A-Za-z0-9_:-]*[ \t]*\(\)[ \t]*(\{|\(|$)/)) {
      d = line; match(d, /^[ \t]*/); w = RLENGTH; sub(/^[ \t]*/, "", d); sub(/[ \t]*\(.*/, "", d)
      fn[++depth] = d; ind[depth] = w; isdef = 1
      if (match(line, /^[^{]*\{[ \t]+[#]/)) line = substr(line, 1, RLENGTH - 1)  # the comment a function line ends on
    } else if (depth > 0 && match(line, /^[ \t]*\}[ \t]*([;|&)#<>0-9]|$)/) && line !~ /^[ \t]*\}[ \t]*[0-9]+[^<>0-9]/ \
               && match(line, /^[ \t]*/) && RLENGTH == ind[depth]) depth--
    # A function whose body ends on its own line holds no line after it.
    closes = isdef && line ~ /[;{][ \t]*\}[ \t]*([;|&#].*)?$/

    if (match(line, /(^|[^A-Za-z0-9_])[A-Za-z_][A-Za-z0-9_]*="?[$][(](reader_log|reader_log_in|line_record) /)) {
      t = substr(line, RSTART, RLENGTH); sub(/^[^A-Za-z_]/, "", t); sub(/=.*/, "", t); logv[t] = 1 }
    scan(line)
    if (!(index(admitted, " " FILENAME " ")) && (nread || grammar(line))) {
      if (!(FILENAME in pfirst)) { pfirst[FILENAME] = FNR; pord[++np] = FILENAME }
      pn[FILENAME]++
    }
    if (!(index(admitted, " " FILENAME " ")) && FILENAME != "payload/scripts/lib/proof.sh" && unheard(line)) ul[++nu] = "unheard\t" FILENAME ":" FNR
    if (nwrite) {
      if (!(FILENAME in wfirst)) { wfirst[FILENAME] = FNR; word[++npw] = FILENAME }
      wn[FILENAME]++
    }

    # A call of the loader that names the appender as the marker it waits for writes no event: it is cut before the
    # writer rule reads the line, so a call of the appender after it is still read.
    wln = line; gsub(/bionic_need +[^ ;|&]+ +[A-Za-z_][A-Za-z0-9_]*/, "", wln)
    if (wln !~ /declare -F/ && match(wln, /(^|[^A-Za-z0-9_])(log_append|line_event) +[^ ]/) && cmdpos(substr(wln, 1, RSTART - (substr(wln, RSTART, 1) ~ /[a-z]/)))) {
      r = substr(wln, RSTART + RLENGTH - 1); split(r, a, /[ \t]+/)
      t = (wln ~ /log_append/) ? a[1] : a[2]; gsub(qt, "", t); sub(/[;|&)].*$/, "", t)
      if (t !~ /^[$]/ && (t !~ /^[a-z][a-z-]*$/ || !index(ruled, " " t " "))) unruled(t, FILENAME ":" FNR)
      writer(t, FILENAME, FNR, fn[depth])
      if (t ~ /^[$]/ && fn[depth] != "-") pass[fn[depth]] = 1
    } else if (wln !~ /declare -F/) { cl[++nc] = wln; cf[nc] = FILENAME; cn[nc] = FNR; cfn[nc] = fn[depth] }
    if (match(line, /(^|[^A-Za-z0-9_^-])(line|run|owed)\/v1[|]ev=[a-z][a-z-]*/) && line ~ (index(admitted, " " FILENAME " ") ? ">>" : "_wt_proofs_put|printf|echo|>>")) {  # after ^ it is a pattern; in a reader file a printed one is an answer
      t = substr(line, RSTART, RLENGTH); sub(/.*ev=/, "", t); writer(t, FILENAME, FNR, fn[depth])
    }

    if (index(hooks, " " FILENAME " ") && line !~ /\(\)[ \t]*\{/ && \
        match(line, /(^|[^_[:alnum:]])(refuse (exit2|deny|block|"\$[_[:alnum:]]+") |fold_block |(dp_finding|patrol_deny|dp_not_checked|deny|block) ["$])/)) {
      p = substr(line, RSTART, RLENGTH); sub(/^[^_[:alnum:]]/, "", p); sub(/ .*/, "", p)
      rl[++nr] = "refusal\t" FILENAME ":" FNR "\t" p
    }

    # The idioms with a home elsewhere. A guard block is the lines under its marker line indented past it; a blank
    # line neither opens nor closes one.
    if (line !~ /[^ \t]/) next
    match(line, /^[ \t]*/); w = RLENGTH; wh = FILENAME ":" FNR
    inblk = gopen && w > gind; if (!inblk) gopen = 0
    if (pend != "") { if (line ~ /BASH_SOURCE/) copy("load-guard", "load_guards", FILENAME ":" pendn, "self-dir " pend ": " lg, pend); pend = "" }
    if (FILENAME != loader && line != boot) {
      if (match(line, srcre) && (inblk || ((sp = RSTART) && match(line, markre) && RSTART < sp))) copy("load-guard", "load_guards", wh, "guard: " lg, fn[depth])
      if (!gopen && line ~ markre && line ~ /(then|[{]|[|][|]|&&)[ \t]*$/) { gopen = 1; gind = w }
      if (isdef && d ~ /dir$/) {
        if (line ~ /BASH_SOURCE/) copy("load-guard", "load_guards", wh, "self-dir " d ": " lg, d)
        else if (line ~ /[{][ \t]*$/) { pend = d; pendn = FNR }
      }
    }
    if (FILENAME != rootlib && line ~ /git-common-di[r]/) copy("git-home", "git_homes", wh, "lookup: use git_common_dir (" rootlib ")", fn[depth])
    for (i = 1; i <= nhs; i++) if (FILENAME != hsh[i] && line ~ hsp[i]) copy("home", "homes", wh, hsw[i] " (" hsh[i] ")", fn[depth])
    if (FILENAME != fieldslib) {
      if ((line ~ awkkv || litkv(line)) && line !~ walk1) copy("field-reader", "field_readers", wh, "awk reader: use line_kv (" fieldslib ")", fn[depth])
      else if (line ~ shkv) copy("field-reader", "field_readers", wh, "shell reader: use line_field (" fieldslib ")", fn[depth])
    }
    if (closes) depth--
  }
  END {
    r = "one-reader-check: refused — "; e = "/dev/stderr"
    nn = split(ENVIRON["NAMED"], nm, "\n")
    for (p in pass) pre = pre (pre == "" ? "" : "|") p
    for (i = 1; i <= nc; i++) if (cl[i] ~ ("(^|[^A-Za-z0-9_])(" pre ")[ \t]") && (t = passed(cl[i])) != "") {
      if (!index(ruled, " " t " ")) unruled(t, cf[i] ":" cn[i]); else writer(t, cf[i], cn[i], cfn[i]) }
    for (i = 1; i <= np; i++) { printf "parser\t%s\tsites=%d first=%d\n", pord[i], pn[pord[i]], pfirst[pord[i]]; if (rf("parsers")) print r "parser " pord[i] ":" pfirst[pord[i]] > e }
    for (i = 1; i <= npw; i++) { printf "plan-writer\t%s\tsites=%d first=%d\n", word[i], wn[word[i]], wfirst[word[i]]; if (rf("plan_writers")) print r "plan-writer " word[i] ":" wfirst[word[i]] > e }
    for (i = 1; i <= nw; i++) print wl[i]
    for (i = 1; i <= nt; i++) if (nwr[tord[i]] > 1) { print "shared\t" tord[i] "\t" ids[tord[i]]; if (rf("shared_types")) print r "shared " tord[i] " " at[tord[i]] > e; ns++ }
    for (i = 1; i <= nr; i++) { print rl[i]; split(rl[i], x, "\t"); if (rf("hook_refusals")) print r "refusal " x[2] > e }
    for (i = 1; i <= nl; i++) { print ll[i]; split(ll[i], x, "\t"); if (rf("loader_copies")) print r "loader " x[2] x[3] > e }
    for (i = 1; i <= nu; i++) { print ul[i]; split(ul[i], x, "\t"); if (rf("unheard_folds")) print r "unheard " x[2] > e }
    for (i = 1; i <= nur; i++) { print ul2[i]; split(ul2[i], x, "\t"); if (rf("unruled")) print r "unruled " x[2] > e }
    for (i = 1; i <= nn; i++) { split(nm[i], f, ":"); t = nm[i]; sub(/^[^:]*:[^:]*:[ \t]*/, "", t)
      print "name\t" f[1] ":" f[2] "\t" t; if (rf("names")) print r "name " f[1] ":" f[2] > e }
    nk = split(kept, ke, " ")
    for (i = 1; i <= nk; i++) { t = ke[i]; sub(/:[^:]*$/, "", t)
      if ((t in readf) && !(ke[i] in kadm)) { print "kept\t" ke[i] "\tadmits no line"; nn++; if (rf("names")) print r "kept " ke[i] > e } }
    for (i = 1; i <= ncp; i++) { print cpk[i] "\t" cpw[i] "\t" cpd[i]; if (rf(cpc[i])) print r cpk[i] " " cpw[i] > e }
    printf "parsers=%d\nplan_writers=%d\nshared_types=%d\nhook_refusals=%d\nloader_copies=%d\nunheard_folds=%d\nnames=%d\n", np, npw, ns, nr, nl, nu, nn
    printf "load_guards=%d\ngit_homes=%d\nfield_readers=%d\nunruled=%d\nhomes=%d\n", ncnt["load_guards"], ncnt["git_homes"], ncnt["field_readers"], nur, ncnt["homes"]
    c["parsers"] = np; c["plan_writers"] = npw; c["shared_types"] = ns; c["hook_refusals"] = nr; c["loader_copies"] = nl
    c["unheard_folds"] = nu; c["names"] = nn; c["load_guards"] = ncnt["load_guards"]; c["git_homes"] = ncnt["git_homes"]
    c["field_readers"] = ncnt["field_readers"]; c["unruled"] = nur; c["homes"] = ncnt["homes"]; n = split(refusing, x, " "); bad = 0
    for (i = 1; i <= n; i++) bad += c[x[i]]
    exit (bad > 0)
  }' "${files[@]}"
