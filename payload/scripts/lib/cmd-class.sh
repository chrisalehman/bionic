# payload/scripts/lib/cmd-class.sh — one reader for what kind of command a Bash tool call is: suite, bootstrap,
# install, build or none, read by argv position the way a shell does, never by substring. Prose, quoted strings and
# heredoc bodies are never argv[0], so they cannot classify: that is the invariant this file holds.
# Read by lib/walls.sh (the farm-out and background-suite walls), hooks/permission-answer.sh and lib/gate.sh.
# bash 3.2; the parsing is one POSIX awk program.
#
# The reading, in order:
#   1. Heredoc bodies are deleted, terminator included. `<<<` opens nothing.
#   2. The rest splits on `;`, `&&`, `||`, `|`, a bare `&`, newline and a grouping parenthesis, outside quotes. A
#      redirect's `&` and the `(` of `$(…)` or `<(…)` do not split. A `case` pattern list is consumed, so only arm
#      bodies are segments; a variable a literal `for` list or one literal assignment pins is resolved, per value.
#   3. Each segment is unwrapped: leading assignments and redirections, shell openers, command-taking prefixes with
#      their options (sudo, time, nice, env, nohup, command, exec, xargs, ssh <host>, find -exec, timeout <n>), then
#      one level of `sh -c`/`bash -c`/`eval`/`bash <(cat FILE)`. A chain an unwrap yields is re-read, to depth 2.
#   4. The result is tokenised with quotes honoured; argv[0] (and argv[1], argv[2] for `npm run build`) decides. A
#      token with whitespace inside quotes is prose and matches nothing. A script at argv[0] decides too. A shell
#      whose script is a bare variable is a suite claim naming it, unless every text that binds it names no suite.
#
# The reading stays a superset of the match `(^|[;&| ])bash +tests/run\.sh`: `sudo bash tests/run.sh` and
# `( bash tests/run.sh )` are suites. Any new arm here is a wall: measure both directions.
# `cd <dir> &&` licenses the basename form `bash run.sh`, a suite only once a cd has put the shell there.
#
# Exports (each takes the command as $1 and writes nothing outside its locals):
#   cmd_strip_heredocs <cmd>        -> the command with every heredoc body removed
#   cmd_class_lines <cmd>           -> one "<class><TAB><segment>" line per non-empty segment
#   cmd_suite_claims <cmd> [<root>] -> one `<kind>\t<target>\t<run>` line per suite segment: kind `file` with the
#                                      suite basename, or `run` with the collapsed command for a suite naming no
#                                      file. The budget compares `suites_allowed=` to the first, `re_executes=` to
#                                      the second.
#   cmd_claim_scope <root> <basename> <path>
#                                   -> rc 0 for <root>'s own tests/<basename>, 1 elsewhere, 2 unplaceable
#   cmd_suite_loop_lines <cmd>      -> one `bash <path>` line per suite a literal `for` header names; none when the
#                                      body reassigns the variable
#   cmd_class <cmd>                 -> the class by priority: suite > bootstrap > install > build > none
#   cmd_run_norm <cmd>              -> the run a command makes: trailing redirections, `| tee <path>`,
#                                      `|& tee <path>` and `|| true` removed, whitespace collapsed, quotes whole
#   CMD_RUN_NORM_AWK                -> that rule as awk text, pasted into each program that needs it
#   cmd_backgrounded <cmd>          -> rc 0 when the text backgrounds: a bare `&` outside quotes whose job no bare
#                                      `wait` in its group and branch collects, or a `nohup`/`setsid` wrapper.
#                                      The `run_in_background` tool flag is the caller's to read.
#   cmd_write_targets <cmd> [<cwd>] -> every path the command writes, resolved, one per line
#   cmd_effects <cmd> [<cwd>] [reads]
#                                   -> `W<TAB>path` writes, `D<TAB>path` deletes, `?<TAB>reason<TAB>segment` for
#                                      what it cannot read in full; with `reads`, `R` and `RR` (descending) reads
#   Placement (`mode=place`) has its door in lib/placement.sh `cmd_place`.
#
# [WALL: tests/cmd-class.test.sh]

# The run a command makes, one spelling on both sides of the budget: lib/walls.sh compares the run a command claims
# to the runs its brief declared, so `x 2>&1 | tee log` claims `x`. Redirections, `| tee` and `|| true` change where
# output goes or whether a failure stops the shell, never what runs, so they are stripped repeatedly from the end:
# `[n]> p`, `[n]>> p`, `[n]>| p`, `&> p`, `&>> p`, `[n]>&m`, `[n]>&-`, a pipe or `|&` into `tee` with its words, and
# `|| true`. Anything else stops it: a pipe into another command, or an input redirection, changes what runs.
# Quotes are scanned as `segments()` does, not through `argv_tok`, whose opaque marker would make `jest -t 'a b'`
# and `jest -t 'c d'` one run. `_cmd_class_awk` and hooks/dispatch-preflight.sh's `collapse()` paste this one text.
# No apostrophe may appear in it: each program it is pasted into is one single-quoted shell word.
CMD_RUN_NORM_AWK='
    function cmdnorm_ws(s) { gsub(/[ \t\r\n]+/, " ", s); sub(/^ +/, "", s); sub(/ +$/, "", s); return s }
    # cmdnorm_qend: the index of the quote closing the one q opened at i, or length + 1 when it never closes. With
    # esc, a backslash inside double quotes hides the next character. A quoted run is found by index(), never walked
    # a character at a time (awk copies the word on every append) and never by regex: substr counts bytes, and
    # macOS awk aborts a match() that starts inside a character.
    function cmdnorm_qend(s, i, q, esc,   t, j, k, b) {
      j = i + 1
      for (;;) {
        t = substr(s, j)
        k = index(t, q)
        if (esc && q == "\"") { b = index(t, "\\"); if (b > 0 && (k == 0 || b < k)) { j += b + 1; continue } }
        return (k == 0 ? length(s) + 1 : j + k - 1)
      }
    }
    function cmdnorm_run(s,   L, i, c, e, n, T, K, P, cur, cs, st, op, nx, j, w, k, cut, hit) {
      L = length(s); n = 0; cur = ""; cs = 0
      for (i = 1; i <= L; i++) {
        c = substr(s, i, 1)
        if (c == "\047" || c == "\"") {
          if (cur == "") cs = i
          e = cmdnorm_qend(s, i, c, 1); cur = cur substr(s, i, e - i + 1); i = e; continue
        }
        if (c == "\\") { if (cur == "") cs = i; cur = cur c; i++; cur = cur substr(s, i, 1); continue }
        if (c == " " || c == "\t" || c == "\r" || c == "\n") {
          if (cur != "") { n++; T[n] = cur; K[n] = "W"; P[n] = cs; cur = "" }
          continue
        }
        if (c == ">" || (c == "&" && substr(s, i + 1, 1) == ">")) {
          # A NUMBERED STREAM: digits touching the operator are its stream, not a word.
          if (c == ">" && cur ~ /^[0-9]+$/) { st = cs; cur = "" }
          else { if (cur != "") { n++; T[n] = cur; K[n] = "W"; P[n] = cs; cur = "" }; st = i }
          op = ">"
          if (c == "&") { i++; op = "&>" }
          nx = substr(s, i + 1, 1)
          if (nx == ">") { op = op ">"; i++ }
          else if (nx == "|" && op == ">") { op = ">|"; i++ }
          else if (nx == "&" && op == ">") {
            j = i + 2; w = ""
            while (j <= L && substr(s, j, 1) ~ /[0-9]/) { w = w substr(s, j, 1); j++ }
            if (w == "" && substr(s, j, 1) == "-") { w = "-"; j++ }
            if (w != "" && (j > L || substr(s, j, 1) ~ /[ \t\r\n;&|<>()]/)) {
              n++; T[n] = substr(s, st, j - st); K[n] = "D"; P[n] = st; i = j - 1; continue
            }
            i++; op = ">&"
          }
          n++; T[n] = op; K[n] = "R"; P[n] = st; continue
        }
        if (c == "|" || c == "&" || c == ";" || c == "<" || c == "(" || c == ")") {
          if (cur != "") { n++; T[n] = cur; K[n] = "W"; P[n] = cs; cur = "" }
          nx = substr(s, i + 1, 1)
          n++; P[n] = i; K[n] = "O"; T[n] = c
          if (c == "|" && nx == "|") { K[n] = "OR"; T[n] = "||"; i++ }
          else if (c == "|" && nx == "&") { K[n] = "PA"; T[n] = "|&"; i++ }
          else if (c == "|") K[n] = "P"
          else if (c == "&" && nx == "&") { T[n] = "&&"; i++ }
          continue
        }
        if (cur == "") cs = i
        cur = cur c
      }
      if (cur != "") { n++; T[n] = cur; K[n] = "W"; P[n] = cs }
      cut = L + 1
      for (;;) {
        hit = 0
        if (n >= 2 && K[n] == "W" && K[n - 1] == "R") { cut = P[n - 1]; n -= 2; hit = 1 }
        else if (n >= 1 && K[n] == "D") { cut = P[n]; n--; hit = 1 }
        else if (n >= 2 && K[n] == "W" && T[n] == "true" && K[n - 1] == "OR") { cut = P[n - 1]; n -= 2; hit = 1 }
        else {
          for (k = n; k >= 1 && K[k] == "W"; k--) ;
          if (k >= 1 && k < n && (K[k] == "P" || K[k] == "PA") && T[k + 1] == "tee") { cut = P[k]; n = k - 1; hit = 1 }
        }
        if (!hit) break
      }
      return cmdnorm_ws(substr(s, 1, cut - 1))
    }
'

# A command name is read the way the machine resolves it. The default macOS filesystem is case-blind, so
# `BASH tests/run.sh` runs the suite and `RM <path>` deletes: every name a table below recognises is compared to
# `cmd_word_fold` of the word, and the tables hold lower-case names only. Its shell twin, git-argv.sh
# `cmd_word_fold`, holds the measured table of which names fall on each side.
# Not folded: operands, paths, flags, subcommands (`npm TEST` is not `npm test`), and the builtin-only words (cd
# wait exec eval source pushd popd exit return and the reserved words), which the shell matches case-exactly. A
# runner or suite path folds by the filesystem's rule instead (`cmd_case_blind`, `fc`).
# ASCII only: macOS awk lower-cases a multibyte capital too, so a word outside printable ASCII folds by the table.
# `cmd_head_fold` folds only a text's first word, cut out by `index`: macOS awk walks even an anchored regex over
# the whole string, so a regex over the text cost a pass per strip step.
# No apostrophe may appear in this text.
CMD_WORD_FOLD_AWK='
    function cmd_word_fold(w,   n, C, i, j, o) {
      if (w !~ /[ABCDEFGHIJKLMNOPQRSTUVWXYZ]/) return w
      if (w ~ /^[!-~]*$/) o = tolower(w)
      else {
        n = split(w, C, ""); o = ""
        for (i = 1; i <= n; i++) {
          j = index("ABCDEFGHIJKLMNOPQRSTUVWXYZ", C[i])
          o = o (j ? substr("abcdefghijklmnopqrstuvwxyz", j, 1) : C[i])
        }
      }
      if (o ~ /^(cd|pushd|popd|wait|exit|return|exec|eval|source|if|then|else|elif|fi|case|esac|for|select|while|until|do|done|in|function)$/) return w
      return o
    }
    function cmd_head_fold(s,   k, w) {
      k = index(s, " "); w = (k ? substr(s, 1, k - 1) : s)
      k = index(w, "\t"); if (k) w = substr(w, 1, k - 1)
      if (w !~ /[ABCDEFGHIJKLMNOPQRSTUVWXYZ]/) return s
      return cmd_word_fold(w) substr(s, length(w) + 1)
    }
'

# cmd_case_blind <dir> — rc 0 when the filesystem holding <dir> folds case. Asked of the filesystem, never of the
# OS name: the nearest path component holding a letter is spelled case-swapped, and the volume folds when that is
# the same file (`-ef`, no fork). No letter, or no such path, reads case-exact. The answer is kept per directory for
# the life of the shell; BIONIC_PROBE_CASE_BLIND (0 or 1) plants it.
_CMD_CB_DIR=""; _CMD_CB_RC=1
cmd_case_blind() {  # <dir> -> rc 0 case-blind, 1 case-exact
  local d="${1:-}" b="" t="" c u i=0 lo=abcdefghijklmnopqrstuvwxyz up=ABCDEFGHIJKLMNOPQRSTUVWXYZ
  case "${BIONIC_PROBE_CASE_BLIND:-}" in 1) return 0 ;; 0) return 1 ;; esac
  [ -n "$d" ] && [ "$d" = "$_CMD_CB_DIR" ] && return "$_CMD_CB_RC"
  _CMD_CB_DIR="$d"; _CMD_CB_RC=1
  case "$d" in /*) : ;; *) return 1 ;; esac
  d="${d%/}"
  while [ -n "$d" ]; do
    b="${d##*/}"
    case "$b" in *[A-Za-z]*) break ;; esac
    d="${d%/*}"
  done
  [ -n "$d" ] && [ -e "$d" ] || return 1
  while [ "$i" -lt "${#b}" ]; do
    c="${b:$i:1}"
    case "$lo" in
      *"$c"*) u="${lo%%"$c"*}"; c="${up:${#u}:1}" ;;
      *) case "$up" in *"$c"*) u="${up%%"$c"*}"; c="${lo:${#u}:1}" ;; esac ;;
    esac
    t="$t$c"; i=$((i + 1))
  done
  [ "$d" -ef "${d%/*}/$t" ] && _CMD_CB_RC=0
  return "$_CMD_CB_RC"
}

# The heavy classes, one table: a browser or compile run is its own class, which the gate costs, the farm-out wall
# refuses on the orchestrator's thread and the booking shim carries. A class is spelled in these rows and nowhere
# else under hooks/ or payload/. A row is `<class> <tool> <word>`, the word after the tool that makes it a run (`*`
# for any).
# HEAVY-CLASS-TABLE-BEGIN
CMD_HEAVY_TABLE="browser playwright test
browser cypress run
browser lighthouse *
compile next dev
compile next build
compile next start"
# HEAVY-CLASS-TABLE-END
# The distinct class names of the rows, in row order, space-separated.
CMD_HEAVY_CLASSES=""
while read -r _cmd_hv_c _; do
  case " $CMD_HEAVY_CLASSES " in *" $_cmd_hv_c "*) ;; *) CMD_HEAVY_CLASSES="${CMD_HEAVY_CLASSES:+$CMD_HEAVY_CLASSES }$_cmd_hv_c" ;; esac
done <<CMD_HEAVY_EOF
$CMD_HEAVY_TABLE
CMD_HEAVY_EOF
unset _cmd_hv_c

cmd_class_heavy() {  # <class> -> rc 0 when it names a heavy class of the table above
  case $'\n'"$CMD_HEAVY_TABLE" in *$'\n'"${1:-?} "*) return 0 ;; esac
  return 1
}

# The awk program. `mode=heredoc` stops after step 1; `mode=lines` runs the whole reading.
_cmd_class_awk() {  # <mode> ; command on stdin
  # Only mode=effects parses _CMD_EFFECTS_AWK: awk compiles the whole program on every call, and the effects reader
  # would cost each classifier call 1.7 ms. The other modes get one-line stubs of the names the shared code calls.
  local _fx="$_CMD_EFFECTS_STUBS" _pl="$_CMD_PLACE_STUB" _cb=0
  [ "$1" = effects ] && _fx="$_CMD_EFFECTS_AWK"
  [ "$1" = place ] && _pl="$_CMD_PLACE_AWK"
  # The fold is asked of the tree the reading is about: the root, else the cwd handed in, else this process's.
  ! cmd_case_blind "${_CMD_SCRIPT_ROOT:-${_CMD_SCRIPT_CWD:-$PWD}}" || _cb=1
  _CMD_CASE_BLIND="$_cb" _CMD_HEAVY="$CMD_HEAVY_TABLE" awk -v mode="$1" "$CMD_RUN_NORM_AWK$CMD_WORD_FOLD_AWK$_CMD_WRITES_AWK$_fx$_pl"'
    BEGIN {
      FOLD = (ENVIRON["_CMD_CASE_BLIND"] == "1")
      nh = split(ENVIRON["_CMD_HEAVY"], hv_rows, "\n")
      for (hi = 1; hi <= nh; hi++) if (split(hv_rows[hi], hv_f, " ") == 3) HEAVY[hv_f[2], hv_f[3]] = hv_f[1]
    }
    function trim(s) { sub(/^[ \t\r]+/, "", s); sub(/[ \t\r]+$/, "", s); return s }
    function base(p) { sub(/.*\//, "", p); return p }
    # Runner flags that execute nothing: `-n`/`--noexec` parse and stop, `--help`/`--version` print. `-x` and `-v`
    # do execute. A short cluster is read letter by letter (`-nx`); a long option is matched whole.
    function sh_noexec(w) {
      if (w == "--noexec" || w == "--help" || w == "--version") return 1
      if (w ~ /^-[A-Za-z]+$/ && index(w, "n") > 0) return 1
      return 0
    }
    # The runner prints and exits on `--dry-run`, `-h`, `--help` or `--list`, anywhere after the script: class none.
    # `--serial` alone is the full tree.
    function runsh_noop(a, from, n,   j) {
      for (j = from; j <= n; j++)
        if (a[j] == "--dry-run" || a[j] == "-h" || a[j] == "--help" || a[j] == "--list") return 1
      return 0
    }
    # The runner of this project is `tests/run.sh`, `./tests/run.sh` or a path ending `/tests/run.sh`, never a bare
    # `run.sh` basename. Every runner and suite comparison reads its word through `fc`, which lower-cases it exactly
    # when the caller says the filesystem folds (`_CMD_CASE_BLIND`).
    function is_runner(p) {
      p = fc(p)
      return (p == "tests/run.sh" || p ~ /\/tests\/run\.sh$/)
    }
    # A suite name is a file name ending `.test.sh`, or `test.sh` itself; every arm asks this one function.
    function is_suite_name(c) {
      c = fc(c)
      return (c == "test.sh" || c ~ /\.test\.sh$/)
    }
    # A name or path as this filesystem compares it: lower case where it folds, as typed where not; ASCII only.
    function fc(w,   n, C, i, j, o) {
      if (!FOLD || w !~ /[ABCDEFGHIJKLMNOPQRSTUVWXYZ]/) return w
      if (w ~ /^[!-~]*$/) return tolower(w)
      n = split(w, C, ""); o = ""
      for (i = 1; i <= n; i++) {
        j = index("ABCDEFGHIJKLMNOPQRSTUVWXYZ", C[i])
        o = o (j ? substr("abcdefghijklmnopqrstuvwxyz", j, 1) : C[i])
      }
      return o
    }
    # A claim path, folded so the case-exact shell compare (`cmd_claim_scope`) meets the root as the caller spelled
    # it: an absolute path under the root, in any case, takes the root spelling; then the `tests` directory and the
    # file name fold, and every other component is kept as typed.
    function fold_path(p,   r, b, d, x) {
      if (!FOLD) return p
      r = ENVIRON["_CMD_SCRIPT_ROOT"]
      if (r != "" && substr(p, 1, 1) == "/" && fc(substr(p, 1, length(r) + 1)) == fc(r "/")) p = r "/" substr(p, length(r) + 2)
      b = p; sub(/.*\//, "", b)
      if (b == p) return fc(b)
      d = substr(p, 1, length(p) - length(b) - 1)
      x = d; sub(/.*\//, "", x)
      if (fc(x) == "tests") d = substr(d, 1, length(d) - length(x)) "tests"
      return d "/" fc(b)
    }
    # The door operands: `tests/run.sh --only a.test.sh b.test.sh` claims each named suite, not the full tree. Sets
    # LAST_ONLY to the names, space joined, up to the next option or redirection; returns 1 when `--only` is there.
    function runsh_only(a, from, n,   j, on) {
      LAST_ONLY = ""; on = 0
      for (j = from; j <= n; j++) {
        if (a[j] == "--only") { on = 1; continue }
        if (substr(a[j], 1, 1) == "-" || a[j] ~ /^[0-9&]*[<>]/) { if (on) on = 2; continue }
        if (on == 1) LAST_ONLY = LAST_ONLY (LAST_ONLY == "" ? "" : " ") a[j]
      }
      return (on > 0)
    }

    # ---------- 1. heredocs ----------
    # The tag opened by this line, or "" — quote-aware, so a `<<` inside a string is text.
    function heredoc_tag(s,   i, c, q, L, j, t, ch) {
      q = ""; L = length(s)
      for (i = 1; i <= L; i++) {
        c = substr(s, i, 1)
        if (q != "") {
          if (c == q) q = ""
          else if (c == "\\" && q == "\"") i++
          continue
        }
        if (c == "'"'"'" || c == "\"") { q = c; continue }
        if (c == "\\") { i++; continue }
        if (c == "<" && substr(s, i + 1, 1) == "<") {
          if (substr(s, i + 2, 1) == "<") { i += 2; continue }   # here-STRING: no body
          j = i + 2
          if (substr(s, j, 1) == "-") j++
          while (substr(s, j, 1) == " " || substr(s, j, 1) == "\t") j++
          ch = substr(s, j, 1)
          if (ch == "'"'"'" || ch == "\"") j++
          t = ""
          while (j <= L) {
            c = substr(s, j, 1)
            if (c ~ /[A-Za-z0-9_]/) { t = t c; j++ } else break
          }
          if (t != "") return t
          i = j - 1
        }
      }
      return ""
    }

    # ---------- 2. segmentation ----------
    # A grouping parenthesis ends a segment, or `(cd tests; bash run.sh)` leaves `run.sh)`, which no arm knows. A (
    # after $ < or > opens a substitution and is no boundary, so bash <(cat FILE) reaches unwrap_runner whole.
    #
    # Each segment carries three facts in globals indexed like arr: SEPKIND, the operator that closed it (`;` `\n`
    # `&&` `||` `|` `|&` `&` `(` `)` `;;` `case`, or "" for the last); SEGGRP, its subshell group (0 outside any,
    # GPAR the parent of each); ARMSTART, 1 on the first segment of a case arm. Only the END block reads them, right
    # after its own top-level call, before class_seg recurses into segments() and overwrites them.
    #
    # A case pattern list is no command: `case WORD in` at command position consumes `(pat|pat)` to its closing
    # paren, the arm body segments as commands until `;;` (or `;&`, `;;&`), and `esac` ends it. So a suite named in
    # a pattern is no run, and one run in a body is.
    function seg_put(arr, text, sep) {
      arr[++SEG_K] = text
      SEPKIND[SEG_K] = sep
      SEGGRP[SEG_K] = GSTK[SEG_GD]
      ARMSTART[SEG_K] = SEG_ARM; SEG_ARM = 0
    }
    # Is cur (the text so far of the segment being built) still at COMMAND POSITION — empty,
    # or only the openers that precede a command? Only there is `case`/`esac` a keyword.
    function cmdpos(x) {
      sub(/^[ \t\r]+/, "", x)
      while (match(x, /^(do|then|else|elif|if|while|until|!|[{])[ \t\r]+/)) x = substr(x, RLENGTH + 1)
      return x == ""
    }
    # Reads one case pattern starting at j: returns the index just past its closing paren, or
    # sets SEG_ESAC and returns the index of the `esac` that ends the case instead.
    function case_pattern(s, j,   L, c, q, d) {
      L = length(s)
      while (j <= L && substr(s, j, 1) ~ /[ \t\r\n]/) j++
      if (substr(s, j, 4) == "esac" && (j + 4 > L || substr(s, j + 4, 1) ~ /[ \t\r\n;&|)<>]/)) {
        SEG_CASE--; SEG_ESAC = 1; return j
      }
      if (substr(s, j, 1) == "(") j++
      q = ""; d = 0
      for (; j <= L; j++) {
        c = substr(s, j, 1)
        if (q != "") { if (c == q) q = ""; else if (c == "\\" && q == "\"") j++; continue }
        if (c == "\047" || c == "\"") { q = c; continue }
        if (c == "\\") { j++; continue }
        if (c == "(") { d++; continue }
        if (c == ")") { if (d == 0) { SEG_ARM = 1; return j + 1 }; d--; continue }
      }
      return L + 1
    }
    function segments(s, arr,   i, j, c, L, e, cur, nx, pv, hdr) {
      L = length(s); cur = ""
      SEG_K = 0; SEG_GD = 0; GSTK[0] = 0; GID_N = 0; SEG_ARM = 0; SEG_CASE = 0; SEG_ESAC = 0
      for (i = 1; i <= L; i++) {
        c = substr(s, i, 1)
        if (c == "'"'"'" || c == "\"") { e = cmdnorm_qend(s, i, c, 1); cur = cur substr(s, i, e - i + 1); i = e; continue }
        if (c == "\\") { cur = cur c; i++; cur = cur substr(s, i, 1); continue }
        if (c == "c" && cmdpos(cur) && match(substr(s, i), /^case[ \t]+[^ \t\r\n;&|()<>]+[ \t\r\n]+in([ \t\r\n]|$)/)) {
          hdr = cur substr(s, i, RLENGTH); sub(/[ \t\r\n]+$/, "", hdr)
          j = i + RLENGTH
          seg_put(arr, hdr, "case"); cur = ""
          SEG_CASE++
          j = case_pattern(s, j)
          if (SEG_ESAC) { SEG_ESAC = 0; cur = "esac"; i = j + 3; continue }
          i = j - 1; continue
        }
        if (c == "e" && SEG_CASE > 0 && cmdpos(cur) && match(substr(s, i), /^esac([ \t\r\n;&|)<>]|$)/)) {
          SEG_CASE--; cur = cur "esac"; i += 3; continue
        }
        if (c == ";" && SEG_CASE > 0 && (substr(s, i + 1, 1) == ";" || substr(s, i + 1, 1) == "&")) {
          seg_put(arr, cur, ";;"); cur = ""
          i++; if (substr(s, i + 1, 1) == "&") i++
          j = case_pattern(s, i + 1)
          if (SEG_ESAC) { SEG_ESAC = 0; cur = "esac"; i = j + 3; continue }
          i = j - 1; continue
        }
        if (c == "(") {
          pv = (i > 1 ? substr(s, i - 1, 1) : "")
          if (pv != "$" && pv != "<" && pv != ">") {
            seg_put(arr, cur, "("); cur = ""
            SEG_GD++; GID_N++; GPAR[GID_N] = GSTK[SEG_GD - 1]; GSTK[SEG_GD] = GID_N
            continue
          }
          cur = cur c; continue
        }
        if (c == ")" && SEG_GD > 0) { seg_put(arr, cur, ")"); cur = ""; SEG_GD--; continue }
        if (c == "\n" || c == ";") { seg_put(arr, cur, c); cur = ""; continue }
        if (c == "&") {
          nx = substr(s, i + 1, 1); pv = (i > 1 ? substr(s, i - 1, 1) : "")
          if (nx == "&") { seg_put(arr, cur, "&&"); cur = ""; i++; continue }
          # a redirection, not a separator: 2>&1, >&2, &>log
          if (nx == ">" || pv == ">" || pv == "<") { cur = cur c; continue }
          # Only a bare & backgrounds; `&&` closes a segment synchronously.
          seg_put(arr, cur, "&"); cur = ""; continue
        }
        if (c == "|") {
          nx = substr(s, i + 1, 1)
          if (nx == "|" || nx == "&") { seg_put(arr, cur, "|" nx); cur = ""; i++; continue }
          seg_put(arr, cur, "|"); cur = ""; continue
        }
        cur = cur c
      }
      seg_put(arr, cur, "")
      return SEG_K
    }

    # ---------- 3. unwrapping ----------
    # The remainder of s after the value that starts at j: one shell word, read as the shell reads it. It ends at
    # the first blank outside quotes and outside every `$( … )`, `${ … }` and backquote, however nested; adjoining
    # quoted parts are one word, and a backslash takes the next character. So `X="$(dirname "$0")"` is one word.
    function consume_value(s, j) {
      return substr(s, sw_word(s, j))
    }
    # THE WORD SCANNERS, each given the index just past its opener and returning the index just past
    # its close (or past the end of s when the text never closes it). Recursive, so a quote inside a
    # substitution inside a quote is read as the shell reads it.
    function sw_word(s, j,   L, c) {
      L = length(s)
      while (j <= L) {
        c = substr(s, j, 1)
        if (c == " " || c == "\t") break
        j = sw_part(s, j)
      }
      return j
    }
    # One part of a word at j: a quoted string, a substitution, an escape or a plain character.
    function sw_part(s, j,   c, k) {
      c = substr(s, j, 1)
      if (c == "\\") return j + 2
      if (c == "\047") { k = index(substr(s, j + 1), "\047"); return (k ? j + k + 1 : length(s) + 1) }
      if (c == "\"") return sw_dq(s, j + 1)
      if (c == "`") return sw_bq(s, j + 1)
      if (c == "$" && substr(s, j + 1, 1) == "(") return sw_close(s, j + 2, ")")
      if (c == "$" && substr(s, j + 1, 1) == "{") return sw_close(s, j + 2, "}")
      return j + 1
    }
    function sw_dq(s, j,   L, c) {
      L = length(s)
      while (j <= L) {
        c = substr(s, j, 1)
        if (c == "\"") return j + 1
        if (c == "\\") { j += 2; continue }
        if (c == "`" || (c == "$" && (substr(s, j + 1, 1) == "(" || substr(s, j + 1, 1) == "{"))) { j = sw_part(s, j); continue }
        j++
      }
      return j
    }
    function sw_bq(s, j,   L, c) {
      L = length(s)
      while (j <= L) {
        c = substr(s, j, 1)
        if (c == "\\") { j += 2; continue }
        if (c == "`") return j + 1
        j++
      }
      return j
    }
    # To the close of a `$(` (`)`) or a `${` (`}`); a bare `(` inside a `$( )` opens a group whose `)`
    # is its own, and a quote, an escape or a substitution inside is one part.
    function sw_close(s, j, cl,   L, c, d) {
      L = length(s); d = 0
      while (j <= L) {
        c = substr(s, j, 1)
        if (c == cl && d == 0) return j + 1
        if (cl == ")" && c == "(") { d++; j++; continue }
        if (cl == ")" && c == ")") { d--; j++; continue }
        if (c == "\\" || c == "\047" || c == "\"" || c == "`" || c == "$") { j = sw_part(s, j); continue }
        j++
      }
      return j
    }
    # Removes the leading options of a command-taking prefix. An option NAMED in
    # val takes a separate value word, which comes off with it (quoted values
    # included) or the value becomes a phantom argv[0]. A bare -- ends them.
    function skip_opts(s, val,   w) {
      s = trim(s)
      while (s != "") {
        if (substr(s, 1, 1) != "-") break
        if (match(s, /^--([ \t]|$)/)) { s = trim(substr(s, RLENGTH + 1)); break }
        match(s, /^[^ \t]+/)
        w = substr(s, 1, RLENGTH)
        s = trim(substr(s, RLENGTH + 1))
        if (index(val, " " w " ") > 0 && s != "") s = trim(consume_value(s, 1))
      }
      return s
    }
    # Drops one non-option word — the ssh host.
    function drop_word(s) {
      s = trim(s)
      if (s == "") return s
      match(s, /^[^ \t]+/)
      return trim(substr(s, RLENGTH + 1))
    }
    # The command a find runs is after -exec / -execdir, never at argv[1]. A
    # find with no -exec runs nothing, so it yields nothing: that is what keeps
    # find . -name run.sh out of the suite class.
    function after_exec(s) {
      if (match(s, /(^|[ \t])-(exec|execdir|ok|okdir)([ \t]+|$)/))
        return trim(substr(s, RSTART + RLENGTH))
      return ""
    }
    # Everything before the real argv[0] comes off here, in one loop so the parts compose: leading assignments,
    # shell openers, and command-taking prefixes whose argument is the next command. So sudo bash tests/run.sh and
    # ( time git push ) both read through.
    function strip_leading(s,   t, h) {
      s = trim(s)
      for (;;) {
        t = s
        if (match(s, /^[A-Za-z_][A-Za-z0-9_]*=/)) {
          s = trim(consume_value(s, RLENGTH + 1))
        } else if (match(s, /^[({})!][ \t]*/)) {
          s = trim(substr(s, RLENGTH + 1))
        } else if (match(s, /^(then|else|elif|do|done|fi|if|while|until|env|command|exec)([ \t]+|$)/)) {
          s = trim(substr(s, RLENGTH + 1))
        # From here on a name, matched on h, the folded head. The fold keeps every length, so RLENGTH cuts s where
        # it cut h and what comes off is the text as typed. Only a head the fold changed is asked about env, command
        # and exec again, so a lower-case command pays no extra regex pass.
        } else if ((h = cmd_head_fold(s)) != s && match(h, /^(env|command|exec)([ \t]+|$)/)) {
          s = trim(substr(s, RLENGTH + 1))
        } else if (match(h, /^(nohup|setsid)([ \t]+|$)/)) {
          # A wrapper: stripped like env, so `setsid bash tests/run.sh` reaches the bash arm, and flagged, because
          # cmd_backgrounded needs to know a wrapper was here after classify_argv no longer sees the word.
          SAW_WRAPPER = 1
          s = trim(substr(s, RLENGTH + 1))
        } else if (match(h, /^time([ \t]+-p)?([ \t]+|$)/)) {
          s = trim(substr(s, RLENGTH + 1))
        } else if (match(h, /^nice([ \t]+(-n[ \t]*[0-9]+|-[0-9]+|--adjustment[= \t][ \t]*[0-9]+))?([ \t]+|$)/)) {
          s = trim(substr(s, RLENGTH + 1))
        } else if (match(h, /^(sudo|doas)([ \t]+|$)/)) {
          s = skip_opts(trim(substr(s, RLENGTH + 1)), " -u -g -p -U -C -r -t -h -D -R ")
        } else if (match(h, /^xargs([ \t]+|$)/)) {
          s = skip_opts(trim(substr(s, RLENGTH + 1)), " -I -i -n -L -P -s -E -a -d --replace --max-args --max-procs --max-lines --arg-file --delimiter --eof ")
        } else if (match(h, /^ssh([ \t]+|$)/)) {
          s = drop_word(skip_opts(trim(substr(s, RLENGTH + 1)), " -o -p -i -l -F -L -R -D -b -c -e -m -O -Q -S -W -w -J -E -B -I "))
        } else if (match(h, /^(find|[^ \t]*\/find)([ \t]+|$)/)) {
          s = after_exec(s)
        } else if (match(h, /^g?timeout[ \t]+(-[^ \t]+[ \t]+)*[0-9]+[smhd]?[ \t]+/)) {
          s = trim(substr(s, RLENGTH + 1))
        } else if (match(s, /^[0-9]*(&>>|&>|>>|>[|]|>&|<&|<>|<|>)/)) {
          # A leading redirection is plumbing, glued (`<tests/a.test.sh wc -l`) or detached (`2> log bash x`): the
          # operator and its one target word come off, so argv[0] never begins with `<` or `>`.
          s = trim(substr(s, RLENGTH + 1))
          if (s != "") s = trim(consume_value(s, 1))
        }
        if (s == t) break
      }
      return s
    }
    # Does this segment change directory? A cd is what makes the bare basename
    # form bash run.sh a real suite invocation two segments later.
    function is_cd(s) {
      s = strip_leading(s)
      return (s ~ /^cd([ \t]|$)/)
    }
    # mode=expect: does this segment carry the word `BIONIC_EXPECT=red` among its leading assignments and openers?
    # Each assignment is one shell word (sw_word), so a word inside a quoted value is never this one. Exact spelling
    # only: a declaration the reader is unsure of is none, and the run keeps its own exit.
    function expect_red(s,   L, e) {
      s = trim(s)
      for (;;) {
        if (match(s, /^[A-Za-z_][A-Za-z0-9_]*=/)) {
          L = RLENGTH
          e = sw_word(s, L + 1)
          if (substr(s, 1, e - 1) == "BIONIC_EXPECT=red") return 1
          s = trim(substr(s, e))
        } else if (match(s, /^[({!][ \t]*/) || match(s, /^(then|else|elif|do|if|while|until)[ \t]+/)) {
          s = trim(substr(s, RLENGTH + 1))
        } else return 0
      }
    }
    function dequote_whole(s,   c) {
      s = trim(s); c = substr(s, 1, 1)
      if ((c == "'"'"'" || c == "\"") && length(s) > 1 && substr(s, length(s), 1) == c)
        return substr(s, 2, length(s) - 2)
      return s
    }
    # The runner and the reader are names, matched on the folded head (CMD_WORD_FOLD_AWK); the
    # string, the flags and the file come off s as typed.
    function unwrap_runner(s,   inner, j, h) {
      h = cmd_head_fold(s)
      if (match(h, /^(ba|z|k|da)?sh[ \t]+-[a-z]*c[ \t]+/))
        return dequote_whole(substr(s, RLENGTH + 1))
      if (match(h, /^eval[ \t]+/))
        return dequote_whole(substr(s, RLENGTH + 1))
      # `bash <(cat FILE)` is `bash FILE` with a reader in the way; collapse to the script
      # that actually runs, or the workaround walks straight past the suite arm.
      if (match(h, /^(ba)?sh[ \t]+<\(/)) {
        inner = substr(s, RLENGTH + 1)
        j = index(inner, ")")
        if (j > 0) inner = substr(inner, 1, j - 1)
        if (match(cmd_head_fold(inner), /^(cat|tac)[ \t]+/)) inner = substr(inner, RLENGTH + 1)
        return "bash " trim(inner)
      }
      return s
    }

    # ---------- 4. argv ----------
    # A token quoted around whitespace is prose: it becomes \001, which matches nothing.
    function argv_tok(s, a,   i, L, c, e, t, cur, k, spaced, started) {
      L = length(s); cur = ""; k = 0; spaced = 0; started = 0
      for (i = 1; i <= L; i++) {
        c = substr(s, i, 1)
        # No escape inside quotes here: this reader never honoured one, and still does not.
        if (c == "'"'"'" || c == "\"") {
          e = cmdnorm_qend(s, i, c, 0); t = substr(s, i + 1, e - i - 1)
          if (t ~ /[ \t]/) spaced = 1
          cur = cur t; started = 1; i = e; continue
        }
        if (c == " " || c == "\t") {
          if (cur != "" || started) { a[++k] = (spaced ? "\001" : cur); cur = ""; spaced = 0; started = 0 }
          continue
        }
        if (c == "\\") { i++; cur = cur substr(s, i, 1); continue }
        cur = cur c
      }
      if (cur != "" || started) a[++k] = (spaced ? "\001" : cur)
      return k
    }

    # LAST_TARGET is the second answer, set beside the class by the code that decided it is a suite: a second
    # matcher would have to re-read strip_leading, unwrap_runner and the tokeniser to see the same argv. It is set
    # only for the script forms that name a file; pytest, `npm test`, `go test` and `make test` leave it empty.
    #
    # The script a shell runs is read. In the budget reading only (mode targets with `_CMD_SCRIPT_ROOT`, which
    # `cmd_suite_claims <cmd> <root>` sets), a script operand in the tree is opened and its text read as a command
    # through segments and class_seg, nested to depth 2 (SCRIPT_LVL), so a wrapper script carries no suite past the
    # budget. A path outside `<root>/` is not opened. A script runs by default: one whose text claims no suite run
    # is kind `script`, target the script as typed, which the wall admits and the gate budgets where a suite starts
    # (lib/gate.sh `gate_budget`). Nested past depth 2, over 2,000 lines, not there, or at a path built from a
    # variable, a script is a start and nothing more.
    #
    # Before a path the shell runs is compared or opened, every link and directory in it is resolved
    # (`real_path`), so a link to the runner is the runner and a link to a suite is that suite.
    function script_claim(k, t) {
      LAST_SKIND = k; LAST_TARGET = t; LAST_PATH = ""; LAST_ONLY = ""; LAST_DRY = 0
      return "suite"
    }
    # <p> with every link in it resolved, as `realpath` would (bash 3.2 and POSIX tools: readlink
    # without -f, `cd -P`, `pwd -P`). One shell per call, so it is asked only of a path in the
    # tree the shell is about to run. A path a shell word cannot carry comes back as given.
    function real_path(p,   q, cmd, r) {
      q = "\047"
      if (index(p, q) || index(p, "\n")) return p
      cmd = "p=" q p q "; n=0; while [ -L \"$p\" ] && [ $n -lt 40 ]; do t=$(readlink \"$p\") || break; " \
            "case $t in /*) p=$t ;; *) p=${p%/*}/$t ;; esac; n=$((n+1)); done; d=${p%/*}; [ -n \"$d\" ] || d=/; " \
            "if d=$(cd -P \"$d\" 2>/dev/null && pwd -P); then p=${d%/}/${p##*/}; fi; printf %s \"$p\""
      r = ""; cmd | getline r; close(cmd)
      return (r == "" ? p : wt_norm(r))
    }
    # The root, resolved once per reading (real_path above), for comparing a resolved path to it.
    function root_real() {
      if (ROOT_REAL == "") ROOT_REAL = real_path(wt_norm(ENVIRON["_CMD_SCRIPT_ROOT"]))
      return ROOT_REAL
    }
    # What a path the shell runs is, resolved: sets LAST_TARGET and LAST_PATH and answers `runner` (tests/run.sh of
    # the tree), `suite` (a suite file in the tree), `tree` (another file in it), or "" (outside, or unplaceable).
    # LAST_PATH is the resolved path spelled from the root as the caller gave it, for the scoping compare.
    function path_is(p,   f, r, rr, rel) {
      LAST_TARGET = ""; LAST_PATH = ""
      if (index(p, "$") || index(p, "`")) return ""
      f = script_path(p)
      if (f == "") return ""
      r = wt_norm(ENVIRON["_CMD_SCRIPT_ROOT"])
      rr = root_real()
      f = real_path(f)
      if (fc(substr(f, 1, length(rr) + 1)) != fc(rr "/")) return ""
      rel = substr(f, length(rr) + 2)
      LAST_PATH = fold_path(r "/" rel)
      if (fc(rel) == "tests/run.sh") { LAST_TARGET = "run.sh"; return "runner" }
      if (is_suite_name(base(rel))) { LAST_TARGET = fc(base(rel)); return "suite" }
      return "tree"
    }
    # The directory a relative script resolves in: a literal cd earlier in the command
    # (CD_DIR, "\001" when the cd went somewhere the text does not say), else the payload cwd.
    function script_path(p,   b) {
      p = wt_expand(p)
      if (substr(p, 1, 1) != "/") {
        b = (CD_DIR != "" ? CD_DIR : ENVIRON["_CMD_SCRIPT_CWD"])
        if (b == "") b = ENVIRON["_CMD_SCRIPT_ROOT"]
        if (b == "\001" || substr(b, 1, 1) != "/") return ""
        p = b "/" p
      }
      return wt_norm(p)
    }
    # A script text as a command: heredoc bodies out, and comments out (a `;` in a comment is no separator). A `#`
    # starts a comment at the start of a word outside quotes; the quote state runs across lines.
    function script_hd_strip(txt,   n, L, i, o, intag, tag, q, j, c, pc, ln) {
      n = split(txt, L, "\n"); o = ""; intag = 0; q = ""
      for (i = 1; i <= n; i++) {
        if (intag) { if (trim(L[i]) == tag) intag = 0; continue }
        ln = L[i]
        for (j = 1; j <= length(ln); j++) {
          c = substr(ln, j, 1)
          if (q == "") {
            if (c == "\\") { j++; continue }
            if (c == "\047" || c == "\"") { q = c; continue }
            pc = (j > 1 ? substr(ln, j - 1, 1) : " ")
            if (c == "#" && pc ~ /[ \t;&|()]/) { ln = substr(ln, 1, j - 1); break }
          } else if (c == q) q = ""
          else if (q == "\"" && c == "\\") j++
        }
        o = o ln "\n"
        tag = (q == "" ? heredoc_tag(ln) : "")
        if (tag != "") intag = 1
      }
      return o
    }
    # A start, or nothing: what a script whose text claims no suite run answers at the top level
    # (kind `script`, the wall carries the agent) and inside a script being read (no claim).
    function script_start(p) { return (SCRIPT_LVL == 0 ? script_claim("script", p) : "none") }
    # A line read inside a script gets the claim the same line typed inline gets: a door line an `only` claim per
    # suite it names, a bare suite a `file` claim, a runner form a `run` claim, and the full tree the `file run.sh`
    # claim, returned at once since that arm refuses first. Every suite line is claimed into SR_RECS
    # (`<kind>\t<target>\t<path>` lines); a nested script adds its own there and its caller reads it as `multi`.
    # The top-level read answers `multi`, and targets mode prints one claim per record.
    function sr_add(k, t, pth,   key) {
      key = k SUBSEP t
      if (key in SR_SEEN) return
      SR_SEEN[key] = 1; SR_N++
      SR_RECS = SR_RECS k "\t" t "\t" pth "\n"
    }
    function script_read(p,   root, f, ln, rc, txt, nl, k, ss, j, c, run0, ik, it, isvar, top, od, no, oj, ON2) {
      if (index(p, "$") || index(p, "`")) return script_start(p)
      root = wt_norm(ENVIRON["_CMD_SCRIPT_ROOT"])
      f = script_path(p)
      if (f == "") return script_start(p)
      if (substr(f, 1, length(root) + 1) != root "/") return "none"
      if (SCRIPT_LVL >= 2) return "none"
      # A script past 2,000 lines is not read: the hook pays for every line, on the hottest path an agent has.
      txt = ""; nl = 0
      while ((rc = (getline ln < f)) > 0) { if (++nl > 2000) break; txt = txt ln "\n" }
      close(f)
      if (rc < 0 || nl > 2000) return script_start(p)
      run0 = LAST_RUN
      top = (SCRIPT_LVL == 0)
      if (top) { SR_RECS = ""; SR_N = 0; split("", SR_SEEN) }
      k = segments(script_hd_strip(txt), ss)
      for (j = 1; j <= k; j++) {
        if (trim(ss[j]) == "") continue
        SCRIPT_LVL++
        c = class_seg(trim(ss[j]), 0)
        SCRIPT_LVL--
        if (c != "suite" || LAST_DRY) continue
        ik = LAST_KIND; it = (LAST_KIND == "run" ? LAST_TARGET : LAST_RUN)
        LAST_RUN = run0
        # A `$` line claims nothing, nor does a door name built from one (`--only "$s"`): the gate judges what it starts.
        isvar = (index(LAST_TARGET, "$") || index(LAST_TARGET, "`") || index(LAST_PATH, "$") || index(LAST_PATH, "`") \
                 || (ik == "only" && (index(LAST_ONLY, "$") || index(LAST_ONLY, "`"))))
        if (ik == "script" || ik == "multi" || isvar) continue
        if (ik == "file" && LAST_TARGET == "run.sh") return script_claim("file", "run.sh")
        if (ik == "only") {
          # One claim per suite the door names, scoped to the directory of the runner, as inline.
          od = LAST_PATH; sub(/[^\/]*$/, "", od)
          no = split(LAST_ONLY, ON2, " ")
          for (oj = 1; oj <= no; oj++) sr_add("only", fc(base(ON2[oj])), od fc(base(ON2[oj])))
        } else if (ik == "file") sr_add("file", LAST_TARGET, LAST_PATH)
        else sr_add("run", it, "")
      }
      LAST_RUN = run0
      LAST_TARGET = ""; LAST_PATH = ""; LAST_ONLY = ""; LAST_DRY = 0; LAST_SKIND = ""
      if (SR_N > 0) {
        LAST_SKIND = "multi"; LAST_TARGET = p
        return "suite"
      }
      return script_start(p)
    }

    function classify_argv_read(s,   a, n, i, a1, a2, b0, b1, npxshift, n0, shc, nv, v) {
      LAST_TARGET = ""; LAST_PATH = ""; LAST_DRY = 0; LAST_ONLY = ""; LAST_SKIND = ""
      n = argv_tok(s, a)
      if (n == 0) return "none"
      # `--dry-run` runs nothing, read anywhere in the segment since the runner takes it after the script. The class
      # is untouched: the command still runs the runner.
      for (i = 1; i <= n; i++) if (a[i] == "--dry-run") LAST_DRY = 1
      # b0 is the word as typed, for arms that read a script file by name; n0 its fold, for arms that read a name.
      b0 = base(a[1]); n0 = cmd_word_fold(b0)
      # A package runner is a prefix: `npx jest …` spends what jest spends. It comes off here, not in
      # `strip_leading`, which feeds `cmd_unwrap_head` the `npx …` head the farm-out nudge matches on.
      npxshift = 0
      if (n0 == "npx" || n0 == "bunx" || n0 == "pnpx") npxshift = 1
      else if ((n0 == "npm" || n0 == "pnpm" || n0 == "yarn" || n0 == "bun") && n >= 2 && (a[2] == "dlx" || a[2] == "exec")) npxshift = 2
      if (npxshift > 0 && n > npxshift) {
        for (i = 1; i + npxshift <= n; i++) a[i] = a[i + npxshift]
        n = n - npxshift
        b0 = base(a[1]); n0 = cmd_word_fold(b0)
      }
      # A command word built from `$` or a backtick reads as the word it is, naming nothing below.
      if (n0 == "bash" || n0 == "sh" || n0 == "zsh" || n0 == "dash" || n0 == "ksh") {
        # The shell options are read before they are skipped: a non-executing flag (`bash -n tests/x.test.sh`)
        # names a file it will not run, so the command is not suite-class. An option that takes a value takes the
        # next word, as bash reads it, so that word is never the script: `--rcfile`/`--init-file <file>` and each
        # `o` or `O` in a cluster (`-O extglob`, `-euo pipefail`, `+O nullglob`). A `+` option is skipped like `-`.
        i = 2; shc = 0
        while (i <= n && (substr(a[i], 1, 1) == "-" || (substr(a[i], 1, 1) == "+" && a[i] ~ /^[+][A-Za-z]+$/))) {
          if (a[i] == "--") { i++; break }
          if (sh_noexec(a[i])) return "none"
          if (a[i] == "--rcfile" || a[i] == "--init-file") { i += 2; continue }
          if (a[i] ~ /^-[A-Za-z]*c[A-Za-z]*$/) shc = 1
          if (a[i] ~ /^[-+][A-Za-z]+$/) {
            nv = gsub(/[oO]/, "&", a[i])
            for (v = 1; v <= nv; v++) {
              i++
              if (i <= n && substr(a[i - v], 1, 1) == "-" && a[i] == "noexec") return "none"
            }
          }
          i++
        }
        a1 = (i <= n ? a[i] : ""); b1 = base(a1)
        if (b1 ~ /^claude-(bootstrap|reset)\.sh$/) return "bootstrap"
        if (is_suite_name(b1)) { LAST_TARGET = fc(b1); LAST_PATH = fold_path(a1); return "suite" }
        # A bare `run.sh` is a suite only when a cd put the shell in its directory (`cd <tree>/tests && bash run.sh`).
        if (fc(b1) == "run.sh" && (is_runner(a1) || (fc(a1) == "run.sh" && CD_SEEN))) {
          if (runsh_noop(a, i + 1, n)) return "none"
          if (runsh_only(a, i + 1, n) && LAST_ONLY == "") return "none"
          LAST_TARGET = "run.sh"; LAST_PATH = fold_path(a1); return "suite"
        }
        # A script named by a bare variable is a suite claim under its own name (`for s in tests/*.test.sh; do
        # bash "$s"; done`, `bash "$SUITE"`, `bash "tests/$n"`): the budget refuses the unexpanded name and the wrap
        # names it `?`. Not after `-c`, nor when every text that binds the variable plainly names no suite
        # (`var_plain`).
        if (!shc && b1 ~ /^[$]([A-Za-z_][A-Za-z0-9_]*|[{][A-Za-z_][A-Za-z0-9_]*[}])$/) {
          if (!var_plain(b1)) { LAST_TARGET = b1; LAST_PATH = a1; return "suite" }
          # Its values are stated, so it is no unreadable path.
          if (SCRIPT_LVL == 0) return "none"
        }
        # Any other script operand, in the budget reading only: resolved first, so a link to the runner or a suite
        # is that run, then opened.
        if (!shc && a1 != "" && a1 != "-" && mode == "targets" && ENVIRON["_CMD_SCRIPT_ROOT"] != "") {
          v = path_is(a1)
          if (v == "runner") {
            if (runsh_noop(a, i + 1, n)) return "none"
            if (runsh_only(a, i + 1, n) && LAST_ONLY == "") return "none"
            return "suite"
          }
          if (v == "suite") return "suite"
          LAST_TARGET = ""; LAST_PATH = ""
          return script_read(a1)
        }
        return "none"
      }
      a1 = (n >= 2 ? a[2] : ""); a2 = (n >= 3 ? a[3] : "")
      if (b0 ~ /^claude-(bootstrap|reset)\.sh$/) return "bootstrap"
      # A script at argv[0] is the command: ./tests/run.sh runs the suite as `bash tests/run.sh` does. The path
      # component separates running it from naming it: `ls tests/run.sh` is argv[0] ls, and a bare `run.sh` word
      # is nothing the shell would run.
      if (index(a[1], "/") > 0 && ((fc(b0) == "run.sh" && is_runner(a[1])) || is_suite_name(b0))) {
        if (fc(b0) == "run.sh" && runsh_noop(a, 2, n)) return "none"
        if (fc(b0) == "run.sh" && runsh_only(a, 2, n) && LAST_ONLY == "") return "none"
        LAST_TARGET = fc(b0)
        LAST_PATH = fold_path(a[1])
        return "suite"
      }
      # Any other path at argv[0], in the budget reading only, resolved: a link to the runner or a suite is that
      # run; another file in the tree is a script start, carried to the gate unopened.
      if (index(a[1], "/") > 0 && mode == "targets" && ENVIRON["_CMD_SCRIPT_ROOT"] != "") {
        v = path_is(a[1])
        if (v == "runner") {
          if (runsh_noop(a, 2, n)) return "none"
          if (runsh_only(a, 2, n) && LAST_ONLY == "") return "none"
          return "suite"
        }
        if (v == "suite") return "suite"
        if (v == "tree") return script_start(a[1])
        LAST_TARGET = ""; LAST_PATH = ""
      }
      # A WEB TOOL names its class from its own word and the word after it, bare, behind the
      # prefix dropped above, or as a package manager bin (`pnpm playwright test`). The `build`
      # class below is not among them: `npm run build` and `make` stay what they were.
      wt = webtool(n0, a1)
      if (wt == "" && (n0 == "pnpm" || n0 == "yarn")) wt = webtool(a1, a2)
      if (wt != "") return wt
      if (n0 == "pytest") return "suite"
      # `jest`, bare or behind the `npx` prefix, is one run of the tests of a project.
      if (n0 == "jest") return "suite"
      if (n0 == "npm" || n0 == "pnpm" || n0 == "yarn") {
        if (a1 == "test") return "suite"
        if (a1 == "install" || a1 == "add" || a1 == "ci") return "install"
        if (a1 == "run" && a2 == "build") return "build"
        return "none"
      }
      if (n0 == "go" || n0 == "cargo") {
        if (a1 == "test") return "suite"
        if (a1 == "build") return "build"
        return "none"
      }
      # `make clean` is trivial and stays silent; `make test`/`make check` are the suite;
      # bare `make` and every other target is a build.
      if (n0 == "make") {
        if (a1 == "test" || a1 == "check") return "suite"
        if (a1 == "clean") return "none"
        return "build"
      }
      if (n0 == "pip" || n0 == "pip3") return (a1 == "install" ? "install" : "none")
      if (n0 == "uv")   return ((a1 == "sync" || a1 == "pip") ? "install" : "none")
      if (n0 == "brew") return (a1 == "install" ? "install" : "none")
      if (n0 == "docker") return (a1 == "build" ? "build" : "none")
      return "none"
    }

    # A web tool takes its class from the heavy table; `vitest` is a suite like `jest`. Anything else answers
    # empty, and the caller falls through.
    function webtool(t, w) {
      if ((t, w) in HEAVY) return HEAVY[t, w]
      if ((t, "*") in HEAVY) return HEAVY[t, "*"]
      if (t == "vitest") return "suite"
      return ""
    }

    # Every suite-class segment names something: a file, or, when it names none (`pytest`, `npm test`, `go test`,
    # `npx jest`), its run, normalised by `cmdnorm_run`, the shape `Re-executes:` puts on the roster row. The kind
    # is part of the answer: a `file` claim is compared to `suites_allowed=`, a `run` claim to `re_executes=`. The
    # class reading still sees the whole segment: redirections never change what a command is.
    function classify_argv(s,   c) {
      LAST_RUN = cmdnorm_run(s)
      c = classify_argv_read(s)
      if (c != "suite") { LAST_KIND = ""; return c }
      if (LAST_SKIND != "") { LAST_KIND = LAST_SKIND; return c }
      if (LAST_ONLY != "") { LAST_KIND = "only"; return c }
      if (LAST_TARGET != "") { LAST_KIND = "file"; return c }
      LAST_TARGET = LAST_RUN
      LAST_KIND = "run"
      return c
    }

    function class_seg(seg, depth,   u0, u, m, sub_, i, c) {
      u0 = strip_leading(seg)
      u = unwrap_runner(u0)
      if (u != u0 && depth < 2) {
        m = segments(u, sub_)
        for (i = 1; i <= m; i++) {
          c = class_seg(sub_[i], depth + 1)
          if (c != "none") return c
        }
        return "none"
      }
      return classify_argv(strip_leading(u))
    }

    # ---------- 5. compound structure ----------
    # Gives each top-level segment an instance, the branch of the compound commands it sits in: `if`/`while`/
    # `until`/`for`/`select`/`case` open a child, `then`/`else`/`elif`/`do` and each case arm a sibling, and
    # `fi`/`done`/`esac` close it. A is an ancestor of B exactly when every run of B ran A first. CI[i] is the
    # instance, HEAD[i] the segment without its branch keywords; a `for V in w…` header opens a frame (FVAR,
    # FWORDS, FOK, FSTART, FEND).
    function kw_branch() {
      INST_N++; IPAR[INST_N] = IPAR[ISTK[ISP]]; ISTK[ISP] = INST_N
    }
    function inst_anc(a, b) {
      while (b != 0) { if (b == a) return 1; b = IPAR[b] }
      return 0
    }
    function grp_anc(a, b) {
      for (;;) { if (b == a) return 1; if (b == 0) return 0; b = GPAR[b] }
    }
    # A literal word, or "" — dequoted when wholly quoted. Only these characters, so a
    # value can never carry a glob, an expansion or a separator into the text it replaces.
    function litword(w) {
      w = dequote_whole(w)
      return (w ~ /^[A-Za-z0-9._\/-]+$/ ? w : "")
    }
    function compound_pass(k, sg,   i, t, h, hv, rest, nw, W, x, lw) {
      INST_N = 1; IPAR[1] = 0; ISP = 0; ISTK[0] = 1; NF = 0
      for (i = 1; i <= k; i++) {
        t = trim(sg[i])
        if (ARMSTART[i] && ISP > 0) kw_branch()
        if (match(t, /^(done|fi|esac)([ \t;&|<>)]|$)/) && ISP > 0) {
          if (ICK[ISP] > 0) FEND[ICK[ISP]] = i
          ISP--
        }
        h = t
        for (;;) {
          if (match(h, /^(then|else|elif|do)([ \t]+|$)/)) {
            if (ISP > 0) kw_branch()
            h = trim(substr(h, RLENGTH + 1))
          } else if (match(h, /^[{][ \t]*/)) {
            h = trim(substr(h, RLENGTH + 1))
          } else break
        }
        if (match(h, /^(if|while|until|for|select|case)([ \t]+|$)/)) {
          INST_N++; IPAR[INST_N] = ISTK[ISP]; ISP++; ISTK[ISP] = INST_N; ICK[ISP] = 0
          if (h ~ /^for[ \t]/) {
            NF++; ICK[ISP] = NF; FSTART[NF] = i; FEND[NF] = k + 1; FOK[NF] = 0; FWORDS[NF] = ""
            if (match(h, /^for[ \t]+[A-Za-z_][A-Za-z0-9_]*[ \t]+in([ \t]|$)/)) {
              rest = substr(h, RLENGTH + 1)
              hv = h; sub(/^for[ \t]+/, "", hv); match(hv, /^[A-Za-z_][A-Za-z0-9_]*/)
              FVAR[NF] = substr(hv, 1, RLENGTH)
              nw = split(trim(rest), W, /[ \t]+/)
              FOK[NF] = (nw >= 1)
              for (x = 1; x <= nw; x++) {
                lw = litword(W[x])
                if (lw == "") FOK[NF] = 0
                FWORDS[NF] = FWORDS[NF] (x > 1 ? " " : "") lw
              }
            }
          }
        }
        CI[i] = ISTK[ISP]; HEAD[i] = h
      }
    }

    # ---------- 6. literal expansion ----------
    # A variable whose every value is visible in the text is resolved, each segment naming it read once per value,
    # so `for s in a b; do bash tests/$s.test.sh; done` and `X=a.test.sh; bash tests/$X` are budgeted; anything
    # less certain stays `$` text for the unexpanded-name refusal. Resolved exactly for:
    #   * a `for V in w…` loop whose every word is literal, in its body, when no body segment assigns V;
    #   * one standalone `V=<literal>` segment closed by `;`, `&&` or a newline and not opened by `||` or a pipe,
    #     the only assignment of V in the command, for the later segments it reaches (same subshell group or a
    #     child, same branch or a child). A prefix `V=x cmd $V` is never one: `$V` expands before the prefix.
    # Never in a command that defines a function, runs eval/source/`.`, assigns IFS or declares a nameref: each can
    # assign a variable no text here names. The resolved set is a superset of what runs (break and continue only
    # shrink it), so the budget holds.
    function assigns(t, V,   h, u, A, n, x, a0) {
      if (match(t, "(^|[ \t;&|(){}!])" V "[=+[]")) return 1
      if (index(t, "${" V "=") || index(t, "${" V ":=")) return 1
      h = trim(t)
      while (match(h, /^(then|else|elif|do|[{])([ \t]+|$)/)) h = trim(substr(h, RLENGTH + 1))
      if (match(h, "^(for|select)[ \t]+" V "([ \t;]|$)")) return 1
      u = strip_leading(h)
      n = argv_tok(u, A); a0 = A[1]
      if (a0 ~ /^(read|mapfile|readarray|unset|declare|typeset|local|export|readonly|printf|getopts)$/)
        for (x = 2; x <= n; x++) if (A[x] == V || A[x] == "-v" V) return 1
      return 0
    }
    function expand_unsafe(k, sg, all,   j, u, A, n, x) {
      if (all ~ /(^|[^A-Za-z0-9_])IFS=/) return 1
      if (all ~ /[A-Za-z_][A-Za-z0-9_]*[ \t]*\([ \t]*\)/ || all ~ /(^|[ \t;&|])function[ \t]/) return 1
      for (j = 1; j <= k; j++) {
        u = strip_leading(HEAD[j])
        n = argv_tok(u, A)
        if (A[1] == "eval" || A[1] == "source" || A[1] == ".") return 1
        if (A[1] ~ /^(declare|typeset|local)$/)
          for (x = 2; x <= n; x++) if (A[x] ~ /^-[A-Za-z]*n/) return 1
      }
      return 0
    }
    # s with every unquoted-or-double-quoted `$V` / `${V}` replaced by w. Single quotes
    # and a backslash keep the shell from expanding, so they keep this from it too.
    function subst(s, V, w,   L, lv, i, c, q, out) {
      L = length(s); lv = length(V); q = ""; out = ""
      for (i = 1; i <= L; i++) {
        c = substr(s, i, 1)
        if (q == "\047") { out = out c; if (c == q) q = ""; continue }
        if (c == "\\") { out = out c substr(s, i + 1, 1); i++; continue }
        if (c == "\"") { q = (q == "" ? c : ""); out = out c; continue }
        if (c == "\047" && q == "") { q = c; out = out c; continue }
        if (c == "$") {
          if (substr(s, i + 1, lv + 2) == "{" V "}") { out = out w; i += lv + 2; continue }
          if (substr(s, i + 1, lv) == V && substr(s, i + 1 + lv, 1) !~ /[A-Za-z0-9_]/) { out = out w; i += lv; continue }
        }
        out = out c
      }
      return out
    }
    # 1 when variable w plainly names no suite: every segment that assigns it is a `for V in <words>` header or a
    # plain `V=<value>` head, no word or value could name a suite (`could_suite`), and one comes before the segment
    # read (VP_I). Anything else stays a claim. Inside an unwrapped `bash -c` the same top-level bindings are read:
    # an unexported one is empty to the inner shell, and an exported one is an assignment this does not trust.
    function var_plain(w,   V, j, h, nw, W, x, known) {
      if (VP_I < 1) return 0
      V = w; gsub(/[${}]/, "", V)
      if (VP_UNSAFE < 0) VP_UNSAFE = expand_unsafe(VP_K, seg, out)
      if (VP_UNSAFE) return 0
      known = 0
      for (j = 1; j <= VP_K; j++) {
        if (!assigns(seg[j], V)) continue
        h = HEAD[j]
        if (match(h, "^for[ \t]+" V "[ \t]+in([ \t]|$)")) {
          nw = split(trim(substr(h, RLENGTH + 1)), W, /[ \t]+/)
          if (nw < 1) return 0
          for (x = 1; x <= nw; x++) if (could_suite(W[x])) return 0
        } else if (index(h, V "=") == 1) {
          if (could_suite_value(substr(h, length(V) + 2))) return 0
        } else return 0
        if (j < VP_I) known = 1
      }
      return known
    }
    # Could this word, once expanded, name a suite? Its last path component decides: a literal one is a suite name
    # or not; a glob can match one unless the literal text after its last `*`, `?` or `]` rules out every name
    # ending `.test.sh` or `run.sh`; an expansion, brace or quote left in it could. A `run.sh` component is the
    # runner only in a directory named `tests` or one an expansion or glob could make `tests`. `docs/*.md`,
    # `$T/probe.sh` and `scripts/*run.sh` cannot; `tests/*`, `*.sh`, `$f`, `x/*/run.sh` and a bare `run.sh` can.
    function could_suite(w,   c, t, d) {
      w = dequote_whole(w)
      if (w == "") return 0
      c = w; sub(/.*\//, "", c)
      if (c ~ /[$`(){}\\"\047]/) return 1
      d = (index(w, "/") ? substr(w, 1, length(w) - length(c) - 1) : "")
      t = c; sub(/^.*[*?\]]/, "", t)
      c = fc(c); t = fc(t)
      if (t == c) return (is_suite_name(c) || (c == "run.sh" && could_tests_dir(d, index(w, "/"))))
      return (t == "" || sfx_of(".test.sh", t) || sfx_of(t, ".test.sh") || (sfx_of("run.sh", t) && could_tests_dir(d, index(w, "/"))))
    }
    function could_tests_dir(d, slashed,   e, t) {
      if (!slashed) return 1
      e = d; sub(/.*\//, "", e)
      if (e ~ /[$`(){}\\"\047]/) return 1
      e = fc(e); t = e; sub(/^.*[*?\]]/, "", t)
      if (t == e) return (e == "tests")
      return (t == "" || sfx_of("tests", t))
    }
    function sfx_of(s, t) { return (length(t) <= length(s) && substr(s, length(s) - length(t) + 1) == t) }
    # The value of `V=<value>` as one word, or 1 (could) when it is more than one. `$(mktemp …)` is a fresh file,
    # unless its own text names a suite or a path follows it. A leading command substitution is read past, since
    # the component after it is what the suite arm reads (`$(git rev-parse --show-toplevel)/tool.sh`); one with
    # nothing after it is unknown.
    function could_suite_value(v,   r, m) {
      v = dequote_whole(v)
      if (match(v, /^[$][(]mktemp[^()`;&|]*[)]/) || match(v, /^`mktemp[^()`;&|]*`/)) {
        if (index(substr(v, 1, RLENGTH), "test.sh") || index(substr(v, 1, RLENGTH), "run.sh")) return 1
        r = substr(v, RLENGTH + 1)
        return (r == "" ? 0 : (substr(r, 1, 1) == "/" ? could_suite(r) : 1))
      }
      if (match(v, /^[$][(][^()`]*[)]/) || match(v, /^`[^`]*`/)) {
        r = substr(v, RLENGTH + 1)
        if (r != "" && substr(r, 1, 1) == "/" && r !~ /[ \t]/) return could_suite(r)
        return 1
      }
      if (v ~ /[ \t]/) return 1
      return could_suite(v)
    }
    # NX[i] texts XT[i, 1..NX[i]] per segment: the segment itself, or one per value.
    function expand_all(k, sg, all,   i, j, f, h, V, val, pv, nc, AV, AJ, AL, na, x, y, nx, nn, X, Y, W, nw, BV, BL, nb, over, b) {
      for (i = 1; i <= k; i++) { NX[i] = 1; XT[i, 1] = sg[i] }
      if (index(all, "$") == 0) return
      na = 0
      for (j = 1; j <= k; j++) {
        h = HEAD[j]
        if (!match(h, /^[A-Za-z_][A-Za-z0-9_]*=/)) continue
        V = substr(h, 1, RLENGTH - 1); val = litword(substr(h, RLENGTH + 1))
        if (val == "") continue
        if (SEPKIND[j] != ";" && SEPKIND[j] != "\n" && SEPKIND[j] != "&&") continue
        pv = (j > 1 ? SEPKIND[j - 1] : "")
        if (pv == "||" || pv == "|" || pv == "|&" || pv == ")") continue
        # mode=effects: after `cmd &&` the variable may keep a value from the environment.
        if (FX && pv == "&&") continue
        na++; AV[na] = V; AJ[na] = j; AL[na] = val
      }
      if (NF == 0 && na == 0) return
      if (expand_unsafe(k, sg, all)) return
      for (f = 1; f <= NF; f++)
        if (FOK[f]) for (j = FSTART[f] + 1; j < FEND[f] && j <= k; j++) if (assigns(sg[j], FVAR[f])) { FOK[f] = 0; break }
      for (x = 1; x <= na; x++) {
        nc = 0
        for (j = 1; j <= k; j++) if (assigns(sg[j], AV[x])) nc++
        if (nc != 1) AJ[x] = 0
      }
      for (i = 1; i <= k; i++) {
        split("", BV); nb = 0
        for (f = 1; f <= NF; f++)
          if (FOK[f] && FSTART[f] < i && i < FEND[f]) {
            if (!(FVAR[f] in BV)) BL[++nb] = FVAR[f]
            BV[FVAR[f]] = FWORDS[f]
          }
        for (x = 1; x <= na; x++) {
          j = AJ[x]; V = AV[x]
          if (j == 0 || j >= i || (V in BV)) continue
          if (!grp_anc(SEGGRP[j], SEGGRP[i]) || !inst_anc(CI[j], CI[i])) continue
          BL[++nb] = V; BV[V] = AL[x]
        }
        if (nb == 0) continue
        nx = 1; X[1] = sg[i]; over = 0
        for (b = 1; b <= nb; b++) {
          V = BL[b]
          if (!index(sg[i], "$" V) && !index(sg[i], "${" V "}")) continue
          nw = split(BV[V], W, " ")
          if (nx * nw > 64) { over = 1; break }
          nn = 0
          for (x = 1; x <= nx; x++) for (y = 1; y <= nw; y++) Y[++nn] = subst(X[x], V, W[y])
          nx = nn
          for (x = 1; x <= nx; x++) X[x] = Y[x]
        }
        if (over) continue
        NX[i] = nx
        for (x = 1; x <= nx; x++) XT[i, x] = X[x]
      }
    }

    # ---------- 7. the loop header as the lines to run ----------
    # The unexpanded-name refusal prints what a loop would have run, from this one reading: each segment in a
    # literal `for V in w...` frame is read once per word, and each reading naming a suite file gives one
    # `bash <path>` line, spelled as the body spelled it. A body that assigns V runs something else, so it gives
    # no line. Called before expand_all, so FOK still means every word is literal.
    function loop_lines(k, sg,   i, j, f, V, W, nw, X, Y, nx, nn, x, y, hit, over, t, seen, RE) {
      for (f = 1; f <= NF; f++)
        for (j = FSTART[f] + 1; j < FEND[f] && j <= k; j++) if (assigns(sg[j], FVAR[f])) { RE[f] = 1; break }
      for (i = 1; i <= k; i++) {
        if (index(sg[i], "$") == 0) continue
        nx = 1; X[1] = sg[i]; hit = 0; over = 0
        for (f = 1; f <= NF; f++) {
          if (!FOK[f] || FSTART[f] >= i || i >= FEND[f]) continue
          V = FVAR[f]
          if (!index(X[1], "$" V) && !index(X[1], "${" V "}")) continue
          if (f in RE) { over = 1; break }
          nw = split(FWORDS[f], W, " ")
          if (nx * nw > 64) { over = 1; break }
          nn = 0
          for (x = 1; x <= nx; x++) for (y = 1; y <= nw; y++) Y[++nn] = subst(X[x], V, W[y])
          nx = nn
          for (x = 1; x <= nx; x++) X[x] = Y[x]
          hit = 1
        }
        if (over || !hit) continue
        for (x = 1; x <= nx; x++) {
          LAST_TARGET = ""; LAST_KIND = ""; LAST_PATH = ""; VP_I = i
          # A door loop body `tests/run.sh --only "$s.test.sh"` gives one door line per value.
          if (class_seg(trim(X[x]), 0) == "suite" && LAST_KIND == "only") {
            no = split(LAST_ONLY, ON, " ")
            for (oj = 1; oj <= no; oj++) {
              if (index(ON[oj], "$") || index(ON[oj], "`")) continue
              t = LAST_PATH " --only " ON[oj]
              if (!(t in seen)) { seen[t] = 1; print t }
            }
            continue
          }
          if (LAST_KIND != "file") continue
          if (LAST_PATH == "" || index(LAST_PATH, "$") || index(LAST_PATH, "`")) continue
          t = "bash " LAST_PATH
          if (!(t in seen)) { seen[t] = 1; print t }
        }
      }
    }

    { line[++nl] = $0 }
    END {
      out = ""; intag = 0; tag = ""
      for (i = 1; i <= nl; i++) {
        if (intag) {
          if (trim(line[i]) == tag) intag = 0
          # mode=effects: a body under an UNQUOTED tag runs its command substitutions.
          else if (hdx && FX_HDSEG == "" && (index(line[i], "$(") || index(line[i], "`"))) FX_HDSEG = hdl
          continue
        }
        out = out line[i] "\n"
        tag = heredoc_tag(line[i])
        if (tag != "") {
          intag = 1; hdx = 0; hdl = line[i]
          # mode=effects: a delimiter that is more than the word read here (`<<"E F"`, `<<E-X`)
          # ends its body somewhere else, so the lines stripped below may be commands.
          # So does an opener a comment or an open quote holds, which the shell never opens.
          if (mode == "effects") {
            hdx = !match(line[i], "<<-?[ \t]*[\047\"\\\\]" tag)
            if (FX_HDODD == "" && (!match(line[i], "<<-?[ \t]*(" tag "|\047" tag "\047|\"" tag "\"|\\\\" tag ")([ \t;&|<>)]|$)") \
                || index(substr(line[i], 1, index(line[i], "<<")), "#") \
                || fx_open_quote(substr(out, 1, length(out) - length(line[i]) - 1)))) FX_HDODD = line[i]
          }
        }
      }
      if (mode == "heredoc") { printf "%s", out; exit }
      # mode=head: the whole command reduced to the text classify_argv would read: assignments, openers,
      # command-taking prefixes and one runner wrapper removed. The farm-out tier-2 matcher reads it.
      if (mode == "head") {
        hd0 = trim(out)
        gsub(/\n/, " ", hd0)
        hd1 = strip_leading(hd0)
        # Its command word folded, so the matcher compares a name to a name; an option left in front never folds.
        hd0 = strip_leading(unwrap_runner(hd1))
        printf "%s", (substr(hd0, 1, 1) == "-" ? hd0 : cmd_head_fold(hd0))
        exit
      }
      # mode=bg: cmd_backgrounded, "1" when the text backgrounds the command, else "0". Top level only: every form
      # types the wrapper or the trailing `&` where segments() sees it, and cmd_class owns whether it is a suite.
      #
      # A job waited for is not backgrounded. A bare `&` starts a job pending in its subshell group and branch; it
      # stops pending at a bare `wait` in the same group, in the branch of the job or an ancestor of it, reached
      # unconditionally (not after `&&`/`||`/a pipe) and not itself a pipeline stage or `&`-closed. So `a & b &
      # wait` and `(a & b & wait)` are foreground, while `(a &); wait`, `a & false && wait`, `a & wait | cat`,
      # `a & p=$!; wait $p` and a wait in an `if` the job is not in are backgrounded: the text cannot prove `$p`
      # names every job.
      if (mode == "bg") {
        k = segments(out, bgseg)
        compound_pass(k, bgseg)
        bg = 0; np = 0
        for (i = 1; i <= k; i++) {
          t = trim(bgseg[i])
          if (t != "") {
            SAW_WRAPPER = 0
            strip_leading(t)
            if (SAW_WRAPPER) bg = 1
          }
          if (SEPKIND[i] == "&") { np++; PG[np] = SEGGRP[i]; PI[np] = CI[i]; PL[np] = 1; continue }
          if (HEAD[i] != "wait" || SEPKIND[i] == "|" || SEPKIND[i] == "|&") continue
          pv = (i > 1 ? SEPKIND[i - 1] : "")
          if (pv == "&&" || pv == "||" || pv == "|" || pv == "|&") continue
          for (p = 1; p <= np; p++)
            if (PL[p] && PG[p] == SEGGRP[i] && inst_anc(CI[i], PI[p])) PL[p] = 0
        }
        for (p = 1; p <= np; p++) if (PL[p]) bg = 1
        printf "%s", (bg ? "1" : "0")
        exit
      }
      # mode=writes: cmd_write_targets, the paths the command writes, one per line (_CMD_WRITES_AWK).
      if (mode == "writes") {
        WT_BASE = ENVIRON["_CMD_WT_CWD"]; split("", WT_SEEN)
        wt_run(out, "", 0)
        exit
      }
      # mode=effects: cmd_effects, the W, D and ? lines of _CMD_EFFECTS_AWK, read by the writes walk with FX set.
      if (mode == "effects") {
        FX = 1; fx_init(); FXR = (ENVIRON["_CMD_FX_READS"] == "reads")
        WT_BASE = ENVIRON["_CMD_WT_CWD"]; split("", WT_SEEN)
        if (FX_HDSEG != "") fx_unk("a heredoc body runs a command substitution", FX_HDSEG)
        if (FX_HDODD != "") fx_unk("a heredoc the reader does not place", FX_HDODD)
        wt_run(out, "", 0)
        fx_flush()
        exit
      }
      k = segments(out, seg)
      # The top-level operators, kept for the `split` line below before class_seg recurses
      # into segments() and overwrites SEPKIND.
      if (mode == "targets") for (tj = 1; tj <= k; tj++) TSK[tj] = SEPKIND[tj]
      compound_pass(k, seg)
      # What var_plain (section 6) reads: the top-level segments, and the one it is reading.
      VP_K = k; VP_UNSAFE = -1; VP_I = 0
      # mode=looplines: cmd_suite_loop_lines, section 7, ahead of expand_all.
      if (mode == "looplines") { loop_lines(k, seg); exit }
      expand_all(k, seg, out)
      # mode=place: cmd_place, _CMD_PLACE_AWK, on the expanded segments.
      if (mode == "place") pl_walk(k, seg)
      CD_SEEN = 0; CD_DIR = ""
      for (i = 1; i <= k; i++) {
        t0 = trim(seg[i])
        if (t0 == "") continue
        # ONE READING PER RESOLVED VALUE (section 6): the segment itself when it names no
        # variable this command pins, else once for each value it can take.
        for (x = 1; x <= NX[i]; x++) {
          t = trim(XT[i, x])
          LAST_TARGET = ""; LAST_KIND = ""; LAST_RUN = ""
          VP_I = i
          cls = class_seg(t, 0)
          if (mode == "targets") {
            # Two suite runs share one exit code only across `&&`: each suite run after the first is checked
            # against the one before it, and the same segment again (a second loop value) or any other operator
            # between them (`;`, a newline, `||`, a pipe; not the parentheses of a subshell) closes the reading with
            # one `split` line, which lib/walls.sh names `?`. A script start is no suite run.
            if (cls == "suite" && !LAST_DRY && LAST_KIND != "script") {
              if (SUITE_AT) {
                if (SUITE_AT == i) SPLIT = 1
                for (tj = SUITE_AT; tj < i; tj++) if (TSK[tj] != "&&" && TSK[tj] != "(" && TSK[tj] != ")") SPLIT = 1
              }
              SUITE_AT = i
            }
            # One line per distinct claim, in position order: the caller compares a set. A script claim is one per
            # script run, each by its own command.
            tk = ((LAST_KIND == "run" || LAST_KIND == "script") && LAST_SKIND != "" ? LAST_KIND SUBSEP LAST_RUN SUBSEP LAST_TARGET : LAST_TARGET)
            # The lines of a script are claimed as inline: one claim per record `script_read` kept, each with the
            # command as typed. A suite claimed through a script closes the reading with `split`: the exit code of
            # the script need not speak for the suites in it.
            if (cls == "suite" && LAST_KIND == "multi" && !LAST_DRY) {
              nr = split(SR_RECS, RR, "\n")
              for (rj = 1; rj <= nr; rj++) {
                if (RR[rj] == "") continue
                split(RR[rj], RF, "\t")
                rk = (RF[1] == "run" ? "run" SUBSEP LAST_RUN SUBSEP RF[2] : (RF[1] == "only" ? "only:" RF[2] : RF[2]))
                if (rk in tgt_seen) continue
                tgt_seen[rk] = 1
                if (RF[1] != "run") SPLIT = 1
                printf "%s\t%s\t%s\t%s\n", RF[1], RF[2], LAST_RUN, RF[3]
              }
            } else
            if (cls == "suite" && LAST_TARGET != "" && !LAST_DRY && (LAST_KIND == "only" || !(tk in tgt_seen))) {
              if (LAST_KIND != "only") tgt_seen[tk] = 1
              # Kind, target, run and path, tab-separated; `cmd_suite_claims` scopes the path to a repository and
              # drops it. The path is last because it alone can be empty, and bash `read` folds a run of tabs (IFS
              # whitespace) into one delimiter, so an empty column before the end shifts the rest.
              if (LAST_KIND == "only") {
                # One claim per named suite, scoped to the directory of the runner.
                od = LAST_PATH; sub(/[^\/]*$/, "", od)
                no = split(LAST_ONLY, ON, " ")
                for (oj = 1; oj <= no; oj++) {
                  ob = fc(base(ON[oj]))
                  if (("only:" ob) in tgt_seen) continue
                  tgt_seen["only:" ob] = 1
                  printf "%s\t%s\t%s\t%s\n", "only", ob, LAST_RUN, od ob
                }
              } else
              printf "%s\t%s\t%s\t%s\n", LAST_KIND, LAST_TARGET, LAST_RUN, LAST_PATH
            }
          } else if (mode == "expect") {
            if (cls == "suite") { EXN++; if (expect_red(t)) EXR++ }
          } else {
            printf "%s\t%s\n", cls, t
          }
        }
        # Left-to-right, so a cd only licenses the basename form in the
        # segments that FOLLOW it.
        if (is_cd(t0)) {
          CD_SEEN = 1
          # Where the cd went, for a script operand after it: a literal directory, or "\001" when the text does not say.
          if (mode == "targets" && ENVIRON["_CMD_SCRIPT_ROOT"] != "") {
            cdm = argv_tok(strip_leading(t0), CDA)
            cdd = wt_cd(CDA, cdm, (CD_DIR != "" ? CD_DIR : ENVIRON["_CMD_SCRIPT_CWD"]))
            cdd = wt_expand(cdd)
            CD_DIR = (cdd == "" || substr(cdd, 1, 1) != "/" || index(cdd, "$") || index(cdd, "`") || index(cdd, "\001") ? "\001" : wt_norm(cdd))
          }
        }
      }
      if (mode == "targets" && SPLIT) print "split"
      if (mode == "expect") printf "%s", (EXN && EXR == EXN ? "red" : (EXR ? "mixed" : ""))
    }
  '
}

cmd_strip_heredocs() {  # <command> -> the command with every heredoc body removed
  # A command with no `<<` opens no heredoc, so the awk pass (3.3 ms) is skipped. The test is crude on purpose: a
  # quoted `<<` or a `<<<` opens no body either, but reading that is the awk's job, and a misread fast path blinds
  # a wall. The fast path lacks only the trailing newline awk adds, which every caller's `$( )` strips anyway.
  case "${1-}" in
    *'<<'*) printf '%s' "${1-}" | _cmd_class_awk heredoc ;;
    *)      printf '%s' "${1-}" ;;
  esac
}

cmd_unwrap_head() {  # <command> -> the command reduced to what argv[0] reads
  printf '%s' "${1-}" | _cmd_class_awk head
}

cmd_run_norm() {  # <command> -> the run it makes: trailing redirections, tee and || true off
  # The one rule as a shell function, for a caller holding a whole command (the tests' spelling table, the remedy
  # text walls.sh builds). CMD_RUN_NORM_AWK says what comes off.
  printf '%s' "${1-}" | awk "$CMD_RUN_NORM_AWK"'
    { a[++n] = $0 }
    END { s = ""; for (i = 1; i <= n; i++) s = s (i > 1 ? "\n" : "") a[i]; printf "%s", cmdnorm_run(s) }'
}

# ---------- WHAT A COMMAND WRITES ----------
#
# The memory wall (lib/walls.sh `wall_memory_store`) refuses a write into the auto-memory store and admits every
# read of it, so it needs the paths a command writes, resolved, not a match: `{ find <store> -newer m; } > x.txt`
# names the store and writes elsewhere, and a write may name the store only in a `cd` before it.
#
# A write is the target of every redirect that opens a file for writing (`>`, `>>`, `>|`, `&>`, `&>>`, `<>`,
# `>&word`, a numbered stream), and the files of `tee`, `sed -i`/`--in-place`, `touch`, `mkdir`, `ln` (the link),
# and the destination of `cp` and `mv` (the last operand, or `-t`/`--target-directory`). `rm` stores nothing, and
# a duplication (`2>&1`, `>&-`) names no file.
#
# `~`, `$HOME`, `$BIONIC_CLAUDE_HOME` and `$CLAUDE_CONFIG_DIR` (bare or braced) at the front of a word expand from
# the environment; an unset one stays literal. A relative target joins the directory the last `cd`/`pushd` in its
# subshell group named (`cd` alone is `~`; `cd -` and `popd` are unnamed), else the cwd the caller passes. `.` and
# `..` fold lexically.
#
# Not seen: a target through a glob, an unpinned variable, `$'…'`, an interpreter or a symlink; `dd of=`,
# `install`, `perl -i`. Over-inclusion is the safe side: a BSD `sed -i <suffix>` reads its suffix as the script.
#
# No apostrophe may appear in this text.
_CMD_WRITES_AWK='
    # A double-quoted run without its escapes: a backslash hides the next character and is dropped; one with
    # nothing after it stays. One split, the pieces joined in halves, since appending in turn copies the word per
    # backslash. The separator is a regex: macOS awk also splits on newline for a one-character string separator.
    function wt_unesc(r,   P, np, x, Q, m) {
      np = split(r, P, /\\/); m = 1; Q[1] = P[1]
      for (x = 2; x <= np; x++) {
        if (P[x] == "" && x < np) { Q[++m] = "\\"; x++; Q[++m] = P[x] }
        else if (P[x] == "") Q[++m] = "\\"
        else Q[++m] = P[x]
      }
      return wt_join(Q, 1, m)
    }
    function wt_join(Q, lo, hi,   h) {
      if (lo == hi) return Q[lo]
      h = int((lo + hi) / 2)
      return wt_join(Q, lo, h) wt_join(Q, h + 1, hi)
    }
    # Words of one segment, dequoted, beside a kind: W a word, R a write redirect (the next word is its file), I an
    # input redirect (the next word is consumed), D a duplication. A quoted run is found by cmdnorm_qend and copied
    # by one substr, never walked: walked, a 207 KB quoted command took 12.5 s, past the 10 s hook timeout.
    function wt_tok(s, W, K,   L, i, c, cur, n, st, nx, j, w, e, r) {
      L = length(s); cur = ""; n = 0; st = 0
      for (i = 1; i <= L; i++) {
        c = substr(s, i, 1)
        if (c == "\047" || c == "\"") {
          e = cmdnorm_qend(s, i, c, 1); r = substr(s, i + 1, e - i - 1)
          if (c == "\"" && index(r, "\\") > 0) r = wt_unesc(r)
          cur = cur r; st = 1; i = e; continue
        }
        if (c == "\\") { i++; cur = cur substr(s, i, 1); continue }
        if (c == " " || c == "\t" || c == "\r" || c == "\n") {
          if (cur != "" || st) { W[++n] = cur; K[n] = "W" }
          cur = ""; st = 0; continue
        }
        if (c == ">" || (c == "&" && substr(s, i + 1, 1) == ">") || c == "<") {
          if (c != "&" && cur ~ /^[0-9]+$/ && !st) cur = ""
          if (cur != "" || st) { W[++n] = cur; K[n] = "W" }
          cur = ""; st = 0
          nx = substr(s, i + 1, 1)
          if (c == "<") {
            if (nx == ">") { W[++n] = "<>"; K[n] = "R"; i++; continue }
            if (nx == "&") { i++; while (substr(s, i + 1, 1) ~ /[0-9-]/) i++; W[++n] = "<&"; K[n] = "D"; continue }
            if (nx == "<") { i++; if (substr(s, i + 1, 1) == "<" || substr(s, i + 1, 1) == "-") i++; W[++n] = "<<"; K[n] = "I"; continue }
            W[++n] = "<"; K[n] = "I"; continue
          }
          if (c == "&") i++
          nx = substr(s, i + 1, 1)
          if (nx == ">" || nx == "|") { i++; nx = substr(s, i + 1, 1) }
          if (nx == "(") { W[++n] = ">("; K[n] = "I"; continue }
          if (nx == "&" && c != "&") {
            j = i + 2; w = ""
            while (j <= L && substr(s, j, 1) ~ /[0-9]/) { w = w substr(s, j, 1); j++ }
            if (w == "" && substr(s, j, 1) == "-") { w = "-"; j++ }
            if (w != "") { i = j - 1; W[++n] = ">&"; K[n] = "D"; continue }
            i++
          }
          W[++n] = ">"; K[n] = "R"; continue
        }
        cur = cur c
      }
      if (cur != "" || st) { W[++n] = cur; K[n] = "W" }
      return n
    }
    # The front of a word expanded the way the shell would expand it, from the environment.
    function wt_expand(w,   h, x, V, v, lv) {
      h = ENVIRON["HOME"]
      if (h != "" && (w == "~" || substr(w, 1, 2) == "~/")) return h substr(w, 2)
      split("HOME BIONIC_CLAUDE_HOME CLAUDE_CONFIG_DIR", WT_VARS, " ")
      for (x = 1; x <= 3; x++) {
        V = WT_VARS[x]; v = ENVIRON[V]; lv = length(V)
        if (v == "") continue
        if (w == "$" V || substr(w, 1, lv + 2) == "$" V "/") return v substr(w, lv + 2)
        if (w == "${" V "}" || substr(w, 1, lv + 4) == "${" V "}/") return v substr(w, lv + 4)
      }
      return w
    }
    function wt_norm(p,   abs, n, P, i, m, O, out) {
      abs = (substr(p, 1, 1) == "/"); n = split(p, P, "/"); m = 0
      for (i = 1; i <= n; i++) {
        if (P[i] == "" || P[i] == ".") continue
        if (P[i] == ".." && m > 0 && O[m] != "..") { m--; continue }
        if (P[i] == ".." && abs) continue
        O[++m] = P[i]
      }
      out = ""
      for (i = 1; i <= m; i++) out = out (i > 1 ? "/" : "") O[i]
      return (abs ? "/" out : (out == "" ? "." : out))
    }
    # A word is rooted when the shell would not join it to the cwd, or when its front is a
    # variable nothing here could expand.
    function wt_rooted(p,   c) { c = substr(p, 1, 1); return (c == "/" || c == "~" || c == "$") }
    function wt_emit(w, cwd,   p, c) {
      if (w == "") return
      # mode=effects reads the same writer table and prints through its own resolver.
      if (FX) { fx_emit("W", w, cwd); return }
      p = wt_expand(w)
      if (!wt_rooted(p)) {
        c = wt_expand(cwd)
        if (c != "") p = c "/" p
        if (!wt_rooted(p) && WT_BASE != "") p = WT_BASE "/" p
      }
      if (substr(p, 1, 1) == "/") p = wt_norm(p)
      else if (substr(p, 1, 1) != "$" && substr(p, 1, 1) != "~") p = wt_norm(p)
      if (!(p in WT_SEEN)) { WT_SEEN[p] = 1; print p }
    }
    # The directory a cd segment moves to, or cwd unchanged for any other segment.
    function wt_cd(A, m, cwd,   j, d) {
      if (m == 0 || (A[1] != "cd" && A[1] != "pushd" && A[1] != "popd")) return cwd
      if (A[1] == "popd") return ""
      for (j = 2; j <= m && A[j] ~ /^-[LPe@]+$/; j++) ;
      if (j <= m && A[j] == "--") j++
      d = (j <= m ? A[j] : "~")
      if (d == "-") return ""
      if (wt_rooted(d) || cwd == "") return d
      return cwd "/" d
    }
    function wt_argv(A, m, cwd,   b, j, w, opt, inp, hasE, np, P, tdir) {
      b = cmd_word_fold(base(A[1])); opt = 1; np = 0
      if (b == "tee" || b == "touch" || b == "mkdir") {
        for (j = 2; j <= m; j++) {
          w = A[j]
          if (opt && w == "--") { opt = 0; continue }
          if (opt && w ~ /^-./) {
            if ((b == "touch" && (w == "-d" || w == "-t" || w == "-r" || w == "-A" || w == "--date" || w == "--reference")) \
                || (b == "mkdir" && (w == "-m" || w == "--mode")))
              j++
            continue
          }
          wt_emit(w, cwd)
        }
        return
      }
      if (b == "sed") {
        inp = 0; hasE = 0
        for (j = 2; j <= m; j++) {
          w = A[j]
          if (opt && w == "--") { opt = 0; continue }
          if (opt && (w == "-e" || w == "-f" || w == "--expression" || w == "--file")) { j++; hasE = 1; continue }
          if (opt && w ~ /^--in-place/) { inp = 1; continue }
          if (opt && w ~ /^--(expression|file)=/) { hasE = 1; continue }
          if (opt && w == "-i") { inp = 1; if (j < m && A[j + 1] == "") j++; continue }
          if (opt && w ~ /^-[nrsuzE]*i/) { inp = 1; continue }
          if (opt && w ~ /^-[ef]/) { hasE = 1; continue }
          if (opt && w ~ /^-./) continue
          P[++np] = w
        }
        if (!inp) return
        for (j = (hasE ? 1 : 2); j <= np; j++) wt_emit(P[j], cwd)
        return
      }
      if (b == "cp" || b == "mv" || b == "ln") {
        tdir = ""
        for (j = 2; j <= m; j++) {
          w = A[j]
          if (opt && w == "--") { opt = 0; continue }
          if (opt && (w == "-t" || w == "--target-directory")) { j++; if (j <= m) tdir = A[j]; continue }
          if (opt && w ~ /^--target-directory=/) { tdir = substr(w, 20); continue }
          if (opt && w ~ /^-t./) { tdir = substr(w, 3); continue }
          if (opt && (w == "-S" || w == "--suffix")) { j++; continue }
          if (opt && w ~ /^-./) continue
          P[++np] = w
        }
        if (tdir != "") wt_emit(tdir, cwd)
        else if (np >= 2) wt_emit(P[np], cwd)
        else if (np == 1 && b == "ln") wt_emit(base(P[1]), cwd)
      }
    }
    # One segment: its redirect targets read off the whole text, then its argv after the
    # leading strip, or the command an `sh -c`/`eval` layer runs.
    function wt_seg(t, cwd, depth,   W, K, n, j, u0, u, A, m) {
      n = wt_tok(t, W, K)
      for (j = 1; j < n; j++) if (K[j] == "R" && K[j + 1] == "W") wt_emit(W[j + 1], cwd)
      u0 = strip_leading(t)
      u = unwrap_runner(u0)
      if (u != u0 && depth < 2) { wt_run(u, cwd, depth + 1); return cwd }
      split("", W); split("", K)
      n = wt_tok(u, W, K); m = 0
      for (j = 1; j <= n; j++) {
        if (K[j] == "R" || K[j] == "I") { j++; continue }
        if (K[j] == "W") A[++m] = W[j]
      }
      if (m > 0) wt_argv(A, m, cwd)
      return wt_cd(A, m, cwd)
    }
    # The cwd of subshell group g at depth d: its own once a cd set it, else its parent s.
    function wt_gcwd(d, g) {
      if ((d, g) in WGS) return WGC[d, g]
      WGS[d, g] = 1; WGC[d, g] = wt_gcwd(d, WGP[d, g])
      return WGC[d, g]
    }
    # Every segment of s. The segmentation globals are copied first: an `sh -c` layer re-enters segments(). `>|`
    # is one operator that segments() reads as `>` closed by a pipe, so a segment ending in `>` that a `|` closed
    # is read joined to the next, whose first word is the file.
    function wt_run(s, cwd, depth,   k, sg, i, j, x, g, ng, c) {
      k = segments(s, sg); ng = GID_N
      if (depth == 0) { compound_pass(k, sg); expand_all(k, sg, s) }
      j = 0
      for (i = 1; i <= k; i++) {
        j++; WG[depth, j] = SEGGRP[i]; WSK[depth, j] = SEPKIND[i]; WRAW[depth, j] = sg[i]
        if (i < k && SEPKIND[i] == "|" && substr(sg[i], length(sg[i]), 1) == ">") {
          WNX[depth, j] = 1; WX[depth, j, 1] = sg[i] sg[i + 1]; WSK[depth, j] = SEPKIND[i + 1]; WRAW[depth, j] = sg[i] sg[i + 1]; i++; continue
        }
        WNX[depth, j] = (depth == 0 ? NX[i] : 1)
        for (x = 1; x <= WNX[depth, j]; x++) WX[depth, j, x] = (depth == 0 ? XT[i, x] : sg[i])
      }
      k = j
      for (g = 0; g <= ng; g++) { delete WGS[depth, g]; WGP[depth, g] = GPAR[g]; FXN[depth, g] = 1; FXX[depth, g] = "" }
      WGS[depth, 0] = 1; WGC[depth, 0] = cwd
      if (FX) { if (fx_text(s, depth, k)) return; FXLP[depth] = (s ~ /(^|[^A-Za-z0-9_])(for|while|until|select)[ \t]/) }
      for (i = 1; i <= k; i++) {
        g = WG[depth, i]; cwd = wt_gcwd(depth, g)
        if (FX) { WGC[depth, g] = fx_step(depth, i, k, g, cwd); continue }
        for (x = 1; x <= WNX[depth, i]; x++) c = wt_seg(trim(WX[depth, i, x]), cwd, depth)
        WGC[depth, g] = c
      }
    }
'

cmd_write_targets() {  # <command> [<cwd>] -> one resolved write target per line
  # The cwd rides the environment rather than `-v`, so `_cmd_class_awk` keeps its one
  # parameter: `-v` would also turn every backslash in a path into an escape.
  printf '%s' "${1-}" | _CMD_WT_CWD="${2-}" _cmd_class_awk writes
}

# ---------- WHAT A COMMAND WRITES AND DELETES, OR THAT IT CANNOT TELL ----------
#
# A second mode, because the memory wall may leave a target unread and a permission answer may not: it allows
# only what was read in full. This mode reads with the same segmentation, heredoc removal, expansion, tokeniser,
# writer table and resolution, and adds deletes and `?` for everything it did not read. A false `?` costs a
# denial; a missed effect is a hole.
#
# Output, one line per effect, deduplicated, rc 0:
#   W<TAB><absolute path>          a write: everything mode=writes finds
#   D<TAB><absolute path>          a delete: operands of rm, rmdir (and its parents under -p) and unlink, the
#                                  sources of mv, the roots of `find ... -delete`
#   ?<TAB><reason><TAB><segment>   anything else that may act; the segment flattened and cut at 300 characters
# and, only when the third argument is the word `reads`:
#   R<TAB><absolute path>          a read: each operand of cat, head, tail, wc, ls and grep (ls with none reads
#                                  its directory), each `<` input, each cp source, each sed file, each operand of
#                                  `git diff --no-index`
#   RR<TAB><absolute path>         a read that descends: grep -r/-R/--recursive/-d recurse (or a GREP_OPTIONS the
#                                  text assigns), ls -R, every find root, a cp -R/-a source, the repository a git
#                                  reader reads (-C or cwd)
# Without the word no R or RR line is printed.
#
# A path keeps its `..`: the kernel resolves `..` after following a link, and only the hook (grant_resolve) sees
# the link. A cd target is the one place the shell folds `..` as text; after a cd through `..` a path is printed
# against both directories (fx_emit), and a second such cd is `?`.
#
# The hook resolves every path before the command runs, so a link made in the command hides where a path leads:
# `ln` is `?`, and so is every write, delete and read after a cp or mv (fx_cut). `mkdir` makes no link.
#
# Read, not guessed. Argv[0] after the transparent prefixes (assignments, openers, `env`, `command`, `exec`,
# `nohup`, `setsid`, `time`, `nice`, `timeout`) must be in the writer, delete or pure-reader table (fx_init); a
# pure reader with a write redirect still gives its W line. Anything else is `?`, and so is: a `$`, backtick,
# glob, brace or leading `~` left in a path after expansion; a relative path with no cwd; a command or process
# substitution in a segment; a heredoc body that runs one; an interpreter; a shell reading a script or stdin; a
# third nested `sh -c`; `cd -`, `popd` and a `cd` to a variable, and relative paths after them; `xargs`, `eval`,
# `source`/`.`; a git subcommand that is no known reader, `git -c`, `--output`; `find` with `-exec`, a
# file-printing primary, `-L`, `-H` or `-follow`; a sed script that writes or runs (`w`, `e`, `-f`). A read whose
# file the text does not name is `?` too (`d=.ssh; cat ~/$d/id`); options and the grep pattern are not operands.
#
# A cd counts only where the text proves it ran (fx_step): a relative path after a cd whose list ended on `;`, a
# newline or `||` is `?`, since a failed cd leaves the shell where it was; so after a cd in a loop, `! cd`, or
# readings of a loop variable that end in different directories.
#
# Text the segmenter may misplace is `?`, read before any segment (fx_text and the heredoc pass): a heredoc whose
# delimiter, comment or open quote the reader does not place, `$'...'`, a quote inside `${...}`, a carriage
# return, a `#` comment in a segment spanning lines, a heredoc inside `sh -c`, a function definition (it may
# shadow any command, cd included), and an assignment to PATH, CDPATH, IFS, ENV, BASH_ENV, SHELLOPTS, BASHOPTS,
# LD_*, DYLD_*, GIT_* or a variable the resolver expands. The function definition, `$'...'`, the quote inside
# `${...}`, the carriage return and the heredoc inside `sh -c` also stop the walk at that depth.
#
# No apostrophe may appear in this text.
_CMD_EFFECTS_AWK='
    # The pure-reader table: commands whose argv writes and deletes nothing. Short on purpose: a missing reader
    # costs a denial, a writer in it is a hole. A git subcommand is listed as git:<sub>.
    function fx_init(   R, n, x) {
      n = split("cat ls head tail grep wc echo printf test [ true pwd date find git:status git:log git:diff git:show git:rev-parse", R, " ")
      for (x = 1; x <= n; x++) FX_READ[R[x]] = 1
      FX_LOST = "\001"
    }
    # wt_expand, until the text assigns a variable it reads from the environment; after that a
    # `~` or `$` word stays as typed, and fx_emit reads it as unknown.
    function fx_expand(w) { return (FX_NOEXP ? w : wt_expand(w)) }
    # 1 when s ends inside a quote. Jumps from one quote or backslash to the next by index(),
    # and across each quoted run by cmdnorm_qend, the way segments() reads it.
    function fx_open_quote(s,   L, i, t, a, b, d, j, c) {
      L = length(s); i = 1
      while (i <= L) {
        t = substr(s, i); a = index(t, "\047"); b = index(t, "\""); d = index(t, "\\")
        j = 0
        if (a && (!j || a < j)) j = a
        if (b && (!j || b < j)) j = b
        if (d && (!j || d < j)) j = d
        if (!j) return 0
        i += j - 1; c = substr(s, i, 1)
        if (c == "\\") { i += 2; continue }
        i = cmdnorm_qend(s, i, c, 1)
        if (i > L) return 1
        i++
      }
      return 0
    }
    # Text the segmenter may split where the shell does not, or that makes a listed command something else. Read
    # once per walk at every depth; when it answers, nothing at that depth is read.
    function fx_text(s, depth, k,   r, j) {
      r = ""
      # `name()` or `function name`: segments() leaves the bare name closed by `(`, then an
      # empty segment closed by `)`.
      for (j = 1; j <= k && r == ""; j++)
        if (trim(WX[depth, j, 1]) ~ /^function[ \t]/ \
            || (j < k && WSK[depth, j] == "(" && trim(WX[depth, j, 1]) ~ /^[A-Za-z_][A-Za-z0-9_]*$/ && trim(WX[depth, j + 1, 1]) == "" && WSK[depth, j + 1] == ")"))
          r = "defines a function, which may shadow a command"
      if (r == "" && index(s, "$\047")) r = "ANSI-C quoting the segmenter does not read"
      if (r == "" && s ~ /\$\{[^}]*[\047"]/) r = "a quote inside a parameter expansion the segmenter does not read"
      if (r == "" && index(s, "\r")) r = "a carriage return, which the shell keeps inside a word"
      if (r == "" && depth > 0 && index(s, "<<")) r = "a heredoc inside sh -c, whose body the reader does not strip"
      if (r != "") fx_unk(r, s)
      return (r != "")
    }
    # 1 when read operand w, expanded, still holds a variable, substitution, glob, brace or leading ~: a read
    # prints no line, so `cat ~/.ss?/id_ed25519` would otherwise read as no effect.
    function fx_rop(w,   p) { p = fx_expand(w); return (p ~ /[[$`*?{]/ || substr(p, 1, 1) == "~") }
    # Any unresolved operand of a file reader from argv[from]. Options are not operands, and
    # neither is grep s pattern (its first operand unless -e or -f gave one); the file an option
    # names (-f, --file=, --exclude-from=, --files0-from=) is.
    function fx_rargs(B, m, from,   j, w, pat, opt) {
      pat = (B[1] == "grep"); opt = 1
      for (j = from; j <= m; j++) {
        w = B[j]
        if (opt && w == "--") { opt = 0; continue }
        if (opt && B[1] == "grep" && (w == "-e" || w == "--regexp")) { j++; pat = 0; continue }
        if (opt && B[1] == "grep" && (w == "-f" || w == "--file")) { pat = 0; j++; if (j <= m && fx_rop(B[j])) return 1; continue }
        if (opt && w ~ /^--(file|exclude-from|files0-from)=/) { if (B[1] == "grep" && w ~ /^--file=/) pat = 0; if (fx_rop(substr(w, index(w, "=") + 1))) return 1; continue }
        if (opt && B[1] == "grep" && w ~ /^(-e.|--regexp=)/) { pat = 0; continue }
        if (opt && w ~ /^-./) continue
        if (pat) { pat = 0; continue }
        if (fx_rop(w)) return 1
      }
      return 0
    }
    function fx_flat(s) {
      if (length(s) > 300) s = substr(s, 1, 300) "..."
      gsub(/[\t\r\n]+/, " ", s)
      return trim(s)
    }
    # Every line is held until the walk ends, in order, and fx_flush prints each distinct line once: a cp or mv can
    # turn lines read before it into unknowns (fx_cut).
    function fx_unk(r, s) { FXO[++FXON] = "?\t" fx_flat(r) "\t" fx_flat(s) }
    # An effect path keeps its `..` (see the header); only `.` and empty components come out. p is absolute.
    function fx_abs(p,   n, P, i, out) {
      n = split(p, P, "/"); out = ""
      for (i = 1; i <= n; i++) if (P[i] != "" && P[i] != ".") out = out "/" P[i]
      return (out == "" ? "/" : out)
    }
    # A W, D, R or RR line, held with the segment it came from (FXSI, set by fx_seg).
    function fx_put(tag, p) { FXO[++FXON] = tag "\t" p; FXE[FXON] = p; FXEI[FXON] = FXSI }
    # After a cp or mv, every W, D, R and RR line read later is unknown: what it put in place may be a link, and a
    # link already on disk reaches the destination by a spelling that does not show it (tree/l -> tree/b, then
    # tree/l/evil/sub after `cp -R evil b`). The lines of the segment itself stay. Later is the order the shell
    # runs, which the walk reads across `&&`, `||`, `;`, a subshell and a nested `sh -c`; where it cannot be told
    # (a loop, a later pipeline stage, a list backgrounded with `&` ahead of it, at this depth or one around it),
    # every line from the start of the walk at that depth is later. fx_step calls it once the segment is read.
    function fx_cut(depth,   r, d, x, u) {
      FX_CPP = 0; r = FXON + 1
      for (d = 0; d <= depth; d++) {
        x = FXIC[d] - 1
        u = (FXLP[d] || WSK[d, x] == "|" || WSK[d, x] == "|&")
        for (x = 1; x < FXIC[d] && !u; x++) if (WSK[d, x] == "&") u = 1
        if (u && FXB0[d] + 1 < r) r = FXB0[d] + 1
      }
      if (!FX_CUT || r < FX_CUT) FX_CUT = r
    }
    function fx_flush(   n, l, P) {
      for (n = 1; n <= FXON; n++) {
        l = FXO[n]
        if (FX_CUT && n >= FX_CUT && (n in FXE))
          l = "?\t" fx_flat("a copy or move earlier in this command may have placed a link: " FXE[n]) "\t" fx_flat(FXSG[FXEI[n]])
        if (!(l in P)) { P[l] = 1; print l }
      }
    }
    # A W or D line for w, joined to the directory it is read against, or a ? when the shell still has something
    # to decide about the path. A cd target is the one place `..` folds as text, since the shell folds it there
    # too; bash falls back to the unfolded path when the folded one is missing, so a directory from a cd through
    # `..` prints the path against both, and the hook requires both inside: printing both can only refuse.
    function fx_emit(tag, w, cwd,   p, o, c, b) {
      if (w == "") return
      p = fx_expand(w); o = p; b = ""
      if (substr(p, 1, 1) != "/" && !wt_rooted(p)) {
        if (cwd == FX_LOST) { fx_unk("a relative target after a directory the text cannot name: " w, FX_SEG); return }
        c = fx_expand(cwd)
        b = c
        if (!wt_rooted(b) && WT_BASE != "") b = (b == "" ? WT_BASE : WT_BASE "/" b)
        if (b != "") p = b "/" p
      }
      if (p ~ /[[$`*?{]/ || substr(p, 1, 1) == "~") { fx_unk("a variable, substitution or pattern in the target: " w, FX_SEG); return }
      if (p ~ /[\001-\037]/) { fx_unk("a control character in the target", FX_SEG); return }
      if (substr(p, 1, 1) != "/") { fx_unk("a relative target and no cwd: " w, FX_SEG); return }
      fx_put(tag, fx_abs(p))
      if (b == "" || !index("/" b "/", "/../")) return
      fx_put(tag, fx_abs(wt_norm(b) "/" o))
    }
    # The directory a cd, pushd or popd moves to. One the text cannot name is FX_LOST, and
    # every relative path after it is unknown rather than read against the wrong directory.
    function fx_cd(B, m, cwd, t,   j, d) {
      if (B[1] == "popd") { fx_unk("popd: a directory the text cannot name", t); return FX_LOST }
      for (j = 2; j <= m && B[j] ~ /^-[LPe@]+$/; j++) ;
      if (j <= m && B[j] == "--") j++
      if (j > m && B[1] == "pushd") { fx_unk("pushd: a directory the text cannot name", t); return FX_LOST }
      d = (j <= m ? B[j] : "~")
      if (d == "-" || d ~ /^[+-][0-9]+$/) { fx_unk(B[1] " " d ": a directory the text cannot name", t); return FX_LOST }
      d = fx_expand(d)
      if (d ~ /[[$`*?{]/ || substr(d, 1, 1) == "~") { fx_unk("a cd to a variable or pattern: " d, t); return FX_LOST }
      if (substr(d, 1, 1) == "/") return d
      if (cwd == FX_LOST) return FX_LOST
      # Each cd through `..` may be folded or not (fx_emit), so two of them name four places.
      if (index("/" d "/", "/../") && index("/" cwd "/", "/../")) { fx_unk("a second cd through ..: the shell may fold each one either way", t); return FX_LOST }
      return (cwd == "" ? d : cwd "/" d)
    }
    function fx_shell(B, m, cwd, depth, t,   j, c) {
      c = 0
      for (j = 2; j <= m && B[j] ~ /^[-+]./ && B[j] != "--"; j++) {
        if (B[j] ~ /^-[A-Za-z]*c[A-Za-z]*$/) c = 1
        else if (B[j] ~ /^[-+][oO]$/ || B[j] == "--rcfile" || B[j] == "--init-file") j++
      }
      if (j <= m && B[j] == "--") j++
      if (!c) { fx_unk("a shell reading a script, stdin or a heredoc: " B[1], t); return }
      if (j > m) return
      if (depth >= 2) { fx_unk("a third nested shell: the reader stops at two", t); return }
      wt_run(B[j], cwd, depth + 1)
    }
    # What a command reads, printed only for the word `reads`: `R<TAB>path`, or `RR<TAB>path` for a read that
    # descends. The path rule is that of fx_emit; an operand the text does not name is the `?` of fx_rop.
    function fx_read(tag, w, cwd) {
      if (fx_rop(w)) { FX_ROPA = 1; return }
      fx_emit(tag, w, cwd)
    }
    # The operands of a pure reader; options and the grep pattern are not operands. An option value is consumed
    # only where the reader always takes one: a value read as an operand adds a harmless line, an operand read as
    # a value hides a read. ls with no operand, and a recursive grep, read the directory they run in.
    function fx_reads(B, m, cwd,   j, w, b, opt, pat, rec, n, O) {
      b = B[1]; opt = 1; pat = (b == "grep"); rec = (b == "grep" && FX_GREPR); n = 0
      for (j = 2; j <= m; j++) {
        w = B[j]
        if (opt && w == "--") { opt = 0; continue }
        if (opt && w ~ /^-./) {
          if (w ~ /^--(file|exclude-from|files0-from)=/) fx_read("R", substr(w, index(w, "=") + 1), cwd)
          if (b == "grep") {
            if (w == "-e" || w == "--regexp") { pat = 0; j++ }
            else if (w ~ /^(-e.|--regexp=)/ || w ~ /^--file=/) pat = 0
            else if (w == "-f" || w == "--file") { pat = 0; j++; if (j <= m) fx_read("R", B[j], cwd) }
            else if (w == "-d" || w == "--directories") { j++; if (B[j] == "recurse") rec = 1 }
            else if (w == "-drecurse" || w == "--directories=recurse" || w == "--recursive" || w == "--dereference-recursive") rec = 1
            else if (w ~ /^(-m|-A|-B|-D|--max-count|--after-context|--before-context|--devices|--include|--exclude|--exclude-dir|--include-dir|--label|--binary-files)$/) j++
            else if (w ~ /^-[^-]/ && w ~ /[rR]/) rec = 1
          }
          else if (b == "ls") { if (w == "--recursive" || (w ~ /^-[^-]/ && index(w, "R"))) rec = 1 }
          else if (b == "head" || b == "tail") { if (w == "-n" || w == "-c" || w == "-b" || w == "--lines" || w == "--bytes") j++ }
          continue
        }
        if (pat) { pat = 0; continue }
        O[++n] = w
      }
      if (n == 0 && (b == "ls" || rec)) O[++n] = "."
      for (j = 1; j <= n; j++) fx_read((rec ? "RR" : "R"), O[j], cwd)
    }
    # git reads the repository its directory holds (-C, or the cwd), and --git-dir and
    # --work-tree name; with --no-index, diff reads each operand, wherever it is.
    function fx_gitreads(B, m, cwd,   j, d, s, ni, w) {
      d = ""
      for (j = 2; j <= m && B[j] ~ /^-/; j++) {
        if (B[j] == "-C") { j++; d = (d == "" || substr(fx_expand(B[j]), 1, 1) == "/" ? B[j] : d "/" B[j]); continue }
        if (B[j] == "--git-dir" || B[j] == "--work-tree") { j++; fx_read("RR", B[j], cwd); continue }
        if (B[j] ~ /^--(git-dir|work-tree)=/) { fx_read("RR", substr(B[j], index(B[j], "=") + 1), cwd); continue }
        if (B[j] == "--namespace") j++
      }
      fx_read("RR", (d == "" ? "." : d), cwd)
      ni = 0
      for (s = j + 1; s <= m; s++) if (B[s] == "--no-index") ni = 1
      if (!ni) return
      for (s = j + 1; s <= m; s++) {
        w = B[s]
        if (w ~ /^-./) continue
        fx_read("R", (d == "" || substr(fx_expand(w), 1, 1) == "/" || fx_rop(w) ? w : d "/" w), cwd)
      }
    }
    # sed reads every file operand, with -i or without: the script is the first operand unless
    # -e or --expression gave one. (-f is unknown before this is reached.)
    function fx_sedreads(B, m, cwd,   j, w, opt, hasE, np, P) {
      opt = 1; hasE = 0; np = 0
      for (j = 2; j <= m; j++) {
        w = B[j]
        if (opt && w == "--") { opt = 0; continue }
        if (opt && (w == "--expression" || w ~ /^-[nrsuzE]*e$/)) { j++; hasE = 1; continue }
        if (opt && (w ~ /^--expression=/ || w ~ /^-[nrsuzE]*e./)) { hasE = 1; continue }
        if (opt && w == "-i") { if (j < m && B[j + 1] == "") j++; continue }
        if (opt && w ~ /^-./) continue
        P[++np] = w
      }
      for (j = (hasE ? 1 : 2); j <= np; j++) fx_read("R", P[j], cwd)
    }
    # cp reads its sources, descending with -R, -r, -a, --recursive or --archive.
    function fx_cpreads(B, m, cwd,   j, w, opt, np, P, tdir, rec) {
      opt = 1; np = 0; tdir = 0; rec = 0
      for (j = 2; j <= m; j++) {
        w = B[j]
        if (opt && w == "--") { opt = 0; continue }
        if (opt && (w == "-t" || w == "--target-directory")) { j++; tdir = 1; continue }
        if (opt && w ~ /^(--target-directory=|-t.)/) { tdir = 1; continue }
        if (opt && (w == "-S" || w == "--suffix")) { j++; continue }
        if (opt && (w == "--recursive" || w == "--archive")) { rec = 1; continue }
        if (opt && w ~ /^-[^-]/) { if (w ~ /[rRa]/) rec = 1; continue }
        if (opt && w ~ /^-./) continue
        P[++np] = w
      }
      if (!tdir) np--
      for (j = 1; j <= np; j++) fx_read((rec ? "RR" : "R"), P[j], cwd)
    }
    function fx_git(B, m, t, cwd,   j, s) {
      for (j = 2; j <= m && B[j] ~ /^-/; j++) {
        if (B[j] == "-c" || B[j] ~ /^--config-env/) { fx_unk("git -c sets config that can run a command", t); return }
        if (B[j] ~ /^--exec-path=/) { fx_unk("git --exec-path runs git programs from elsewhere", t); return }
        if (B[j] == "-C" || B[j] == "--git-dir" || B[j] == "--work-tree" || B[j] == "--namespace") j++
      }
      s = (j <= m ? B[j] : "")
      if (!(("git:" s) in FX_READ)) { fx_unk("git " s " is not a known reader", t); return }
      if (FX_EXP || fx_rargs(B, m, 2)) FX_ROPA = 1
      for (j++; j <= m; j++) if (B[j] ~ /^--output(=|$)/) { fx_unk("git " s " --output writes a file", t); return }
      if (FXR) fx_gitreads(B, m, cwd)
    }
    # find: its roots are read operands, and -delete deletes each. -L, -H and -follow walk through symlinks to
    # places the roots do not name (every worktree holds a .bionic link into shared state), so they are unknown.
    function fx_find(B, m, cwd, t,   j, nr, RT, del, fl) {
      fl = 0
      for (j = 2; j <= m && B[j] ~ /^-[HLPEXdsx]+$/; j++) if (B[j] ~ /[HL]/) fl = 1
      nr = 0
      for (; j <= m; j++) {
        if (B[j] == "-f" && j < m) { RT[++nr] = B[++j]; continue }
        if (B[j] ~ /^-/ || B[j] == "(" || B[j] == "!" || B[j] == ")") break
        RT[++nr] = B[j]
      }
      del = 0
      for (; j <= m; j++) {
        if (B[j] ~ /^-(exec|execdir|ok|okdir)$/) { fx_unk("find runs a command", t); return }
        if (B[j] ~ /^-(fprint|fprint0|fprintf|fls)$/) { fx_unk("find writes a file", t); return }
        if (B[j] == "-delete") del = 1
        if (B[j] == "-follow") fl = 1
      }
      if (fl) { fx_unk("find follows symlinks", t); return }
      for (j = 1; j <= nr; j++) if (fx_rop(RT[j])) FX_ROPA = 1
      if (FX_EXP) FX_ROPA = 1
      # A find descends every root it names, or the directory it runs in when it names none.
      if (FXR) { if (nr == 0) fx_read("RR", ".", cwd); for (j = 1; j <= nr; j++) fx_read("RR", RT[j], cwd) }
      if (!del) return
      if (nr == 0) RT[++nr] = "."
      for (j = 1; j <= nr; j++) fx_emit("D", RT[j], cwd)
    }
    # rm, rmdir, unlink and the mv sources; rmdir -p removes each parent the operand names.
    function fx_del(B, m, cwd,   j, w, opt, par, np, P, tdir) {
      opt = 1; par = 0; np = 0; tdir = ""
      for (j = 2; j <= m; j++) {
        w = B[j]
        if (opt && w == "--") { opt = 0; continue }
        if (opt && B[1] == "mv" && (w == "-t" || w == "--target-directory" || w == "-S" || w == "--suffix")) { j++; if (w == "-t" || w == "--target-directory") tdir = B[j]; continue }
        if (opt && B[1] == "mv" && w ~ /^(--target-directory=|-t.)/) { tdir = w; continue }
        if (opt && w ~ /^-./) { if (B[1] == "rmdir" && (w ~ /^-[a-z]*p/ || w == "--parents")) par = 1; continue }
        P[++np] = w
      }
      if (B[1] == "mv" && tdir == "") np--
      for (j = 1; j <= np; j++) {
        w = P[j]; fx_emit("D", w, cwd)
        if (par) while (sub(/\/+[^\/]*\/*$/, "", w) && w != "") fx_emit("D", w, cwd)
      }
    }
    # Segment i of group g at depth, and the cwd the next segment of g inherits. A cd moves the shell only where
    # the text proves it ran: for the rest of its `&&` chain, and after the list `cd X || exit`. A list it ends any
    # other way leaves the shell in one of two directories: FX_LOST. A cd in a pipeline stage moves only that
    # stage, a list backgrounded with `&` moves nothing, a cd in a loop is unknown, and readings of one segment
    # that end in different directories are lost.
    function fx_step(depth, i, k, g, before,   x, c, c1, s, pv, nx) {
      if (FXN[depth, g]) { FXS[depth, g] = before; FXC[depth, g] = 0; FXI[depth, g] = i; FXN[depth, g] = 0 }
      if (i == 1) FXB0[depth] = FXON
      FXIC[depth] = i
      for (x = 1; x <= WNX[depth, i]; x++) {
        FX_EXP = (WX[depth, i, x] != WRAW[depth, i])
        c1 = fx_seg(trim(WX[depth, i, x]), before, depth)
        if (x == 1) c = c1
        else if (c1 != c) c = FX_LOST
      }
      if (FX_CPP) fx_cut(depth)
      s = WSK[depth, i]; pv = (i > 1 ? WSK[depth, i - 1] : "")
      if (c != before) {
        if (s == "|" || s == "|&" || pv == "|" || pv == "|&") c = before
        else {
          FXC[depth, g] = 1
          if (FXLP[depth]) { fx_unk("a cd inside a loop moves the segments before it on the next pass", WX[depth, i, 1]); c = FX_LOST }
        }
      }
      if (FXX[depth, g] != "") { c = FXX[depth, g]; FXX[depth, g] = ""; FXC[depth, g] = 0; FXN[depth, g] = 1; return c }
      if (s == "&&" || s == "(" || s == "|" || s == "|&") return c
      if (s == "||") {
        if (!FXC[depth, g]) return c
        nx = (i < k && WG[depth, i + 1] == g ? WSK[depth, i + 1] : "-")
        if (c != before && FXI[depth, g] == i && trim(WX[depth, i + 1, 1]) ~ /^exit([ \t]|$)/ && (nx == ";" || nx == "\n" || nx == "")) {
          FXX[depth, g] = c; return before
        }
        return FX_LOST
      }
      FXN[depth, g] = 1
      if (s == "&") return FXS[depth, g]
      return (FXC[depth, g] ? FX_LOST : c)
    }
    # One segment: its write redirects, then its argv after the transparent prefixes; returns the cwd later
    # segments inherit. A segment holding a command or process substitution is not read further: its words, paths
    # and cd targets are not what the shell will see.
    function fx_seg(t, cwd, depth,   W, K, n, j, A, m, i, w, B, sv, svi, neg) {
      if (index(t, "$(") || index(t, "`") || index(t, "<(") || index(t, ">(")) {
        fx_unk("a command substitution runs a command the reader does not read", t)
        return FX_LOST
      }
      # A comment line runs nothing. One holding a quote or an escape is not read as one: the
      # segmenter may have carried the next line into it.
      if (substr(t, 1, 1) == "#" && t !~ /[\047"\\\n]/) return cwd
      if (index(t, "\n") && t ~ /(^|[ \t\n])#/) { fx_unk("a comment inside a segment that spans lines", t); return FX_LOST }
      sv = FX_SEG; svi = FXSI; FX_SEG = t; FXSG[++FXSN] = t; FXSI = FXSN; neg = 0; FX_ROPA = 0
      n = wt_tok(t, W, K); m = 0
      for (j = 1; j <= n; j++) {
        if (K[j] == "I" && W[j] == "<" && j < n && K[j + 1] == "W" && fx_rop(W[j + 1])) FX_ROPA = 1
        if (FXR && K[j] == "I" && W[j] == "<" && j < n && K[j + 1] == "W") fx_read("R", W[j + 1], cwd)
        if (K[j] == "R" || K[j] == "I") { if (K[j] == "R" && j < n && K[j + 1] == "W") fx_emit("W", W[j + 1], cwd); j++; continue }
        if (K[j] == "W") A[++m] = W[j]
      }
      for (i = 1; i <= m; i++) {
        w = A[i]
        if (w ~ /^(HOME|BIONIC_CLAUDE_HOME|CLAUDE_CONFIG_DIR)[+]?=/) FX_NOEXP = 1
        if (w ~ /^GREP_OPTIONS[+]?=/) FX_GREPR = 1
        if (w ~ /^(HOME|BIONIC_CLAUDE_HOME|CLAUDE_CONFIG_DIR|PATH|CDPATH|IFS|ENV|BASH_ENV|SHELLOPTS|BASHOPTS|LD_[A-Z0-9_]*|DYLD_[A-Z0-9_]*|GIT_[A-Z0-9_]*)[+]?=/)
          fx_unk("assigns a variable that moves what runs or where: " w, t)
        if (w == "!") neg = 1
        if (w ~ /^[A-Za-z_][A-Za-z0-9_]*[+]?=/ || w ~ /^([{}()!]|then|else|elif|do|done|fi|if|while|until|esac)$/) continue
        # The prefixes are names, read through the fold (CMD_WORD_FOLD_AWK); the reserved words
        # and the assignments above are not.
        w = cmd_word_fold(w)
        if (w ~ /^(env|command|exec|nohup|setsid)$/) {
          if (i < m && A[i + 1] ~ /^-/) { fx_unk("an option of " w " the reader does not parse", t); FX_SEG = sv; FXSI = svi; return cwd }
          continue
        }
        if (w == "time") { if (A[i + 1] == "-p") i++; continue }
        if (w == "nice") {
          if (A[i + 1] == "-n" || A[i + 1] == "--adjustment") i += 2
          else if (A[i + 1] ~ /^(-n?-?[0-9]+|--adjustment=.*)$/) i++
          continue
        }
        if (w == "timeout" || w == "gtimeout") {
          for (i++; i <= m && A[i] ~ /^-/; i++) if (A[i] ~ /^(-s|-k|--signal|--kill-after)$/) i++
          if (A[i] ~ /^[0-9.]+[smhd]?$/) continue
          fx_unk("a timeout the reader does not parse", t); FX_SEG = sv; FXSI = svi; return cwd
        }
        break
      }
      m = m - i + 1
      for (j = 1; j <= m; j++) B[j] = A[i + j - 1]
      if (neg && m > 0 && base(B[1]) ~ /^(cd|pushd|popd)$/) { fx_unk("a negated cd: what follows runs where it failed", t); FX_SEG = sv; FXSI = svi; return FX_LOST }
      if (m > 0) cwd = fx_argv(B, m, cwd, depth, t)
      if (FX_ROPA) fx_unk("unresolved read operand", t)
      FX_ROPA = 0
      FX_SEG = sv; FXSI = svi
      return cwd
    }
    function fx_argv(B, m, cwd, depth, t,   b, d, j, bt) {
      b = B[1]
      if (index(b, "/")) {
        d = b; sub(/\/[^\/]*$/, "", d)
        if (d !~ /^(\/usr(\/local)?|\/opt\/homebrew)?\/s?bin$/) { fx_unk("runs a script: " b, t); return cwd }
        b = base(b); B[1] = b
      }
      if (b == "cd" || b == "pushd" || b == "popd") return fx_cd(B, m, cwd, t)
      # A loop or case header names words, and exit or return ends the shell: none acts on a file.
      if (b == "for" || b == "select" || b == "case" || b == "exit" || b == "return") return cwd
      # Every table below holds names, compared to the folded word; B[1] carries the fold to fx_rargs and fx_del.
      # The two lines above read as typed: the cd family, exit, return and reserved words are not folded.
      bt = b; b = cmd_word_fold(b); B[1] = b
      if (b ~ /^(ba|z|k|da)?sh$/) { fx_shell(B, m, cwd, depth, t); return cwd }
      if (b == "git") { fx_git(B, m, t, cwd); return cwd }
      if (b == "find") { fx_find(B, m, cwd, t); return cwd }
      if (b in FX_READ) {
        if (b ~ /^(cat|ls|head|tail|grep|wc)$/ && (FX_EXP || fx_rargs(B, m, 2))) FX_ROPA = 1
        if (FXR && b ~ /^(cat|ls|head|tail|grep|wc)$/) fx_reads(B, m, cwd)
        if (b == "date") for (j = 2; j <= m; j++) if (B[j] ~ /^(-s|--set)/ || B[j] !~ /^[-+]/) fx_unk("date may set the clock", t)
        return cwd
      }
      if (b == "rm" || b == "rmdir" || b == "unlink") { fx_del(B, m, cwd); return cwd }
      # A copy or move may put a link in place: what is read after it is unknown (fx_cut).
      if (b == "mv") { fx_del(B, m, cwd); wt_argv(B, m, cwd); FX_CPP = 1; return cwd }
      if (b == "cp") { if (FXR) fx_cpreads(B, m, cwd); wt_argv(B, m, cwd); FX_CPP = 1; return cwd }
      # A link redirects every later path through it, and the hook resolves each path before the link exists.
      if (b == "ln") { fx_unk("a link redirects every later path, and it does not exist yet when they are resolved", t); return cwd }
      if (b == "sed") {
        for (j = 2; j <= m; j++) {
          if (B[j] == "-f" || B[j] ~ /^--file/ || B[j] ~ /^-[nrsuzE]*f/) { fx_unk("sed reads its script from a file", t); return cwd }
          if (B[j] ~ /(^|[^A-Za-z])[wW][ \t]+[^ \t]/ || B[j] ~ /(^|[^A-Za-z])e([ \t;}]|$)/) { fx_unk("a sed script that writes or runs", t); return cwd }
        }
        wt_argv(B, m, cwd)
        if (FXR) fx_sedreads(B, m, cwd)
        return cwd
      }
      if (b == "tee" || b == "touch" || b == "mkdir") { wt_argv(B, m, cwd); return cwd }
      if (b == "eval") { fx_unk("eval runs text the reader does not read", t); return cwd }
      if (b == "source" || b == ".") { fx_unk("source runs a file the reader does not read", t); return cwd }
      if (b == "xargs") { fx_unk("xargs takes its targets from stdin", t); return cwd }
      if (b ~ /^(python[0-9.]*|perl[0-9.]*|ruby|node|nodejs|deno|bun|php|lua|rscript|osascript|tclsh|pwsh|awk|gawk|mawk|nawk)$/) {
        fx_unk("an interpreter body or a heredoc fed to one: " bt, t); return cwd
      }
      fx_unk("not a known reader or writer: " bt, t)
      return cwd
    }
'

# The names the shared walk calls when FX is set, for every mode that never sets it.
_CMD_EFFECTS_STUBS='
    function fx_init() { }
    function fx_open_quote(s) { return 0 }
    function fx_unk(r, s) { }
    function fx_emit(tag, w, cwd) { }
    function fx_text(s, depth, k) { return 0 }
    function fx_step(depth, i, k, g, before) { return before }
    function fx_flush() { }
'

# ---------- 8. placement: where a command runs ----------
#
# The reading behind lib/placement.sh `cmd_place`, which states the contract. Pasted into mode=place alone, as
# _CMD_EFFECTS_AWK is into mode=effects; every other mode gets the stub. No apostrophe may appear in this text.
_CMD_PLACE_AWK='
    # One pass. The target is the segment asked about (_CMD_PLACE_TARGET): for the word suite the first segment
    # class_seg calls suite, for another word the first segment whose folded command word is that word, for no
    # word the end of the command. Each top-level segment ahead of it moves nothing or is a move: one this reads
    # sets the place; one it cannot read, or whose reach is unsure, loses the place and is named, until a cd to an
    # absolute literal anchors it again. Quoted text and heredoc bodies never reach this walk as segments, so a
    # parenthesis or pipe in a note, a `$(...)` in a segment that moves nothing and a redirect to a variable are
    # invisible here. The segmentation globals are copied first (PL_SK, PL_SG, PL_GP): class_seg and pl_wrapped
    # re-enter segments().
    function pl_ganc(a, b) { for (;;) { if (b == a) return 1; if (b == 0) return 0; b = PL_GP[b] } }
    function pl_word(t,   u, A, n) {
      u = strip_leading(t); n = argv_tok(u, A)
      return (n > 0 ? cmd_word_fold(base(A[1])) : "")
    }
    # 1 for a cd typed as the command word (behind a brace opener at most), 2 for pushd or
    # popd, which move to a directory stack the text cannot name, 0 for anything else.
    function pl_direct(t,   h) {
      h = t
      while (match(h, /^[{][ \t]+/)) h = substr(h, RLENGTH + 1)
      if (h ~ /^cd([ \t]|$)/) return 1
      if (h ~ /^(pushd|popd)([ \t]|$)/) return 2
      return 0
    }
    # 1 when the segment moves through something in front of the command word or inside a
    # string it runs: an assignment prefix, an opener (if, then, do, !), command, builtin,
    # exec, eval or an sh -c string. Never read; always a lost place.
    function pl_wrapped(t,   u0, u, m, S, x) {
      u0 = strip_leading(t)
      if (u0 ~ /^(builtin[ \t]+)?(cd|pushd|popd)([ \t]|$)/) return 1
      u = unwrap_runner(u0)
      if (u == u0) return 0
      m = segments(u, S)
      for (x = 1; x <= m; x++) if (strip_leading(S[x]) ~ /^(builtin[ \t]+)?(cd|pushd|popd)([ \t]|$)/) return 1
      return 0
    }
    # Is the reach of the direct cd at j sure, for the target at ti (group tg, instance tc)? It must sit in the
    # target group or an enclosing one, in the target branch or an enclosing one; not behind || or in a pipeline;
    # not piped on or backgrounded; behind && only when && carries on to the target; and the target not on its
    # own failure branch. The end of the command (ti past the last segment) is reached whether or not a step
    # fails, so a cd behind && moves the end only when pl_ran says every link ahead of it on its && run is a
    # readable cd: `cd A && cd B` ends in B; `true && cd B` stays unsure.
    function pl_sure(j, ti, tg, tc, k,   pv, nx, x, br) {
      if (!pl_ganc(PL_SG[j], tg) || !inst_anc(CI[j], tc)) return 0
      pv = (j > 1 ? PL_SK[j - 1] : ""); nx = PL_SK[j]
      if (pv == "||" || pv == "|" || pv == "|&") return 0
      if (nx == "|" || nx == "|&" || nx == "&") return 0
      if (pv == "&&" && ti > k) return pl_ran(j)
      if (pv == "&&") for (x = j; x < ti; x++) if (PL_SK[x] != "&&" && PL_SK[x] != "(") return 0
      if (nx == "||" && ti <= k) {
        br = 0
        for (x = j + 1; x < ti; x++) if (PL_SK[x] == ";" || PL_SK[x] == "\n" || PL_SK[x] == "&") br = 1
        if (!br) return 0
      }
      return 1
    }
    # 1 when the cd at j, opened by &&, has run whenever the shell reaches the end: walking back
    # along its && run, every segment ahead of it is a direct cd with a literal operand in the
    # same group and branch instance, and the run opens the command or follows a ; or a
    # newline. Anything else ahead (a command that may fail, an unreadable cd, a ||, a pipe, a
    # group boundary) leaves the end unsure.
    function pl_ran(j,   x) {
      for (x = j - 1; x >= 1; x--) {
        if (PL_SG[x] != PL_SG[j] || CI[x] != CI[j] || NX[x] != 1) return 0
        if (pl_direct(trim(XT[x, 1])) != 1 || pl_cd_dir(trim(XT[x, 1]), "/") == "") return 0
        if (x == 1 || PL_SK[x - 1] == ";" || PL_SK[x - 1] == "\n") return 1
        if (PL_SK[x - 1] != "&&") return 0
      }
      return 0
    }
    # The directory a direct cd names, folded, or "" when it is not a literal: bare, quoted
    # with nothing to expand, ~ or ~/ from HOME, bare cd for HOME, -- allowed; never an
    # option, a second operand, an expansion, a backslash or a glob. PL_REL says it was relative.
    function pl_cd_dir(t, cwd,   W, K, n, j, m, A, d, h) {
      PL_REL = 0
      if (index(t, "$") || index(t, "`") || index(t, "\\")) return ""
      n = wt_tok(t, W, K); m = 0
      for (j = 1; j <= n; j++) {
        if (K[j] == "R" || K[j] == "I") { j++; continue }
        if (K[j] == "W") A[++m] = W[j]
      }
      j = 1
      while (j <= m && A[j] == "{") j++
      if (A[j] != "cd") return ""
      j++
      if (j <= m && A[j] == "--") j++
      if (j < m) return ""
      d = (j <= m ? A[j] : "~")
      if (d == "" || substr(d, 1, 1) == "-" || index(d, "*") || index(d, "?") || index(d, "[")) return ""
      if (substr(d, 1, 1) == "~") {
        if (index(t, "\"~") || index(t, "\047~")) return ""
        if (d != "~" && substr(d, 1, 2) != "~/") return ""
        h = ENVIRON["HOME"]
        if (substr(h, 1, 1) != "/") return ""
        d = h substr(d, 2)
      }
      if (substr(d, 1, 1) != "/") { PL_REL = 1; d = cwd "/" d }
      return wt_norm(d)
    }
    function pl_flat(s) { gsub(/[\t\r\n]+/, " ", s); return s }
    function pl_walk(k, sg,   tgt, cur, i, j, x, ti, tg, tc, lost, d, mv, s, t) {
      tgt = ENVIRON["_CMD_PLACE_TARGET"]; cur = wt_norm(ENVIRON["_CMD_PLACE_CWD"])
      for (i = 1; i <= k; i++) { PL_SK[i] = SEPKIND[i]; PL_SG[i] = SEGGRP[i] }
      for (i = 1; i <= GID_N; i++) PL_GP[i] = GPAR[i]
      ti = k + 1
      if (tgt != "") {
        ti = 0
        for (i = 1; i <= k && !ti; i++) {
          if (trim(sg[i]) == "") continue
          for (x = 1; x <= NX[i]; x++) {
            t = trim(XT[i, x])
            if (tgt == "suite" ? (class_seg(t, 0) == "suite") : (pl_word(t) == tgt)) { ti = i; break }
          }
        }
        if (!ti) exit 3
      }
      tg = (ti <= k ? PL_SG[ti] : 0); tc = (ti <= k ? CI[ti] : 1); lost = ""
      for (j = 1; j < ti; j++) {
        s = trim(sg[j])
        if (s == "") continue
        mv = pl_direct(s)
        if (mv == 0) { if (lost == "" && pl_wrapped(s)) lost = s; continue }
        d = ""
        if (mv == 1 && NX[j] == 1 && pl_sure(j, ti, tg, tc, k)) d = pl_cd_dir(trim(XT[j, 1]), cur)
        if (d == "") { if (lost == "") lost = s; continue }
        if (lost != "" && PL_REL) continue
        cur = d; lost = ""
      }
      if (lost == "" && ti <= k && pl_wrapped(trim(XT[ti, 1]))) lost = trim(sg[ti])
      if (lost != "") { printf "moving %s\n", pl_flat(lost); exit 1 }
      printf "%s\n", cur
      exit 0
    }
'
_CMD_PLACE_STUB='
    function pl_walk(k, sg) { }
'

cmd_effects() {  # <command> [<cwd>] [reads] -> W/D<TAB><absolute path> or ?<TAB><reason><TAB><segment> per line; with `reads`, R/RR<TAB><absolute path> too
  printf '%s' "${1-}" | _CMD_WT_CWD="${2-}" _CMD_FX_READS="${3-}" _cmd_class_awk effects
  return 0
}

cmd_backgrounded() {  # <command> -> 0 when the TEXT backgrounds it, 1 otherwise
  # A bare `&` outside quotes, not folded into `&&` or a redirect, that no bare `wait` collects (mode=bg), or a
  # `nohup`/`setsid` wrapper, read by the same segmentation as everything else. The CLI sets
  # `.tool_input.run_in_background` only for its own parameter; lib/walls.sh ARM 1 ORs the two.
  [ "$(printf '%s' "${1-}" | _cmd_class_awk bg)" = "1" ]
}

cmd_class_lines() {  # <command> -> "<class>\t<segment>" per non-empty segment
  printf '%s' "${1-}" | _cmd_class_awk lines
}

# cmd_expect <command> -> `red` when every suite-class segment opens on the assignment
# `BIONIC_EXPECT=red` (a run meant to fail), `mixed` when only some do, else nothing. One exit
# code speaks for the whole command, so it can be inverted only when every suite in it declared
# the same. A command whose text never spells the word costs no awk pass: every declaration
# contains it literally.
cmd_expect() {
  case "${1-}" in *BIONIC_EXPECT=red*) : ;; *) return 0 ;; esac
  printf '%s' "$1" | _cmd_class_awk expect
}

cmd_suite_claims() {  # <command> [<repo root>] [<cwd>] -> "<kind>\t<target>\t<run>" per suite-class segment
  # A `file` claim carries the suite basename the segment runs; a `run` claim the collapsed command, for a suite
  # run naming no file this repository budgets by (`pytest`, `npm test`, `npx jest`); an `only` claim is a file
  # claim made through the door, one per suite `tests/run.sh --only` names, kept apart so the wall can tell the
  # two. Each carries the run beside it: lib/walls.sh holds an agent to `suites_allowed=` and `re_executes=`.
  #
  # With a repo root, file and only claims are scoped: a segment names a target only when its path resolves to
  # that repository's `tests/<basename>`, so a probe under /tmp or another repository's suite is not this
  # budget's. Compared by shape, never stat'd: a suite about to be created stays in the budget, and the answer
  # depends on the command, not the filesystem. A run claim names no path, so it is not scoped. Without a root
  # the answer is the bare basename.
  #
  # The one file opened: with a root, a `bash|sh|zsh <script>` operand under `<root>/` that is no suite name and
  # not the runner is read for what it runs, since the command alone cannot say what `bash red.sh` runs. `<cwd>`
  # places a relative script; a literal `cd` before it moves it. Without a root nothing is opened.
  #
  # Two spellings stay named: the cd-licensed basename (`cd tests && bash run.sh`) records no directory, and the
  # full tree is the act this budget fails closed on; a token carrying `$` or a backtick cannot be resolved at
  # hook time, and the guard has a refusal for it. The closing `split` line is the stamp's business, not a claim.
  local _root="${2-}" _k _b _r _p _s
  printf '%s' "${1-}" | _CMD_SCRIPT_ROOT="$_root" _CMD_SCRIPT_CWD="${3-}" _cmd_class_awk targets \
    | while IFS=$'\t' read -r _k _b _r _p; do
    [ -n "$_k" ] && [ "$_k" != split ] || continue
    if [ "$_k" != "file" ] && [ "$_k" != "only" ]; then printf '%s\t%s\t%s\n' "$_k" "$_b" "$_r"; continue; fi
    [ -n "$_b" ] || continue
    _s=0
    [ -z "$_root" ] || cmd_claim_scope "$_root" "$_b" "$_p" || _s=$?
    [ "$_s" = 1 ] || printf '%s\t%s\t%s\n' "$_k" "$_b" "$_r"
  done
  return 0
}

cmd_claim_scope() {  # <repo root> <basename> <path> -> rc 0 its tests/<basename>; 1 a path elsewhere; 2 no path to place
  # The scoping rule, spelled once. rc 2 is a `$`, a backtick or the bare basename a `cd` licensed: the budget
  # (`cmd_suite_claims`) keeps such a claim named, and the stamp (`_bsg_suites` in lib/walls.sh) names only an
  # rc-0 claim, so a run it cannot place never clears a red. Pure parameter expansion: the wall calls it on the
  # hottest path in the tree.
  case "${3-}" in
    *'$'*|*'`'*) return 2 ;;
    */*) : ;;
    *) return 2 ;;
  esac
  case "$3" in
    /*) [ "$3" = "$1/tests/$2" ] ;;
    *)  [ "$1/${3#./}" = "$1/tests/$2" ] ;;
  esac
}

cmd_suite_loop_lines() {  # <command> -> one `bash <path>` line per suite a literal loop header names
  # The fix the unexpanded-name refusal prints: a loop the claims cannot resolve (an `eval` or a function in the
  # command) still has literal header words, put into the path the body runs, one `bash <path>` per distinct
  # suite in header order. Nothing for a `$` no literal loop pins, nor for a body that reassigns the variable.
  printf '%s' "${1-}" | _cmd_class_awk looplines
}

cmd_class() {  # <command> -> the class name, by priority (none when it has none)
  # The class column is matched by `case`, not one awk plus a grep per class: those forks cost 6.4 ms on the
  # hottest path. Each pattern is anchored by a newline before the word and a tab or newline after it, the exact
  # field `grep -qx` matched and the first field of awk, so `not-suite` never answers `suite`. Two anchored tests
  # per class word read the lines in fixed passes, not one per line: a 52 KB quoted body is 1,350 lines here.
  # `cmd_class_pick` holds the priority order, and walls.sh `_wall_class_read` calls it too.
  cmd_class_pick "$(cmd_class_lines "${1-}")"
  printf '%s' "$CMD_CLASS_PICKED"
}

# The class of the whole command from its `cmd_class_lines` output, by priority, into CMD_CLASS_PICKED. It
# assigns rather than prints, so a caller holding the lines pays no fork (walls.sh `_wall_class_read`).
CMD_CLASS_PICKED=""
cmd_class_pick() {  # <class lines> -> sets CMD_CLASS_PICKED to the highest-priority class, else none
  local lines=$'\n'"${1-}"$'\n' c
  for c in suite bootstrap install build $CMD_HEAVY_CLASSES; do
    case "$lines" in
      *$'\n'"$c"$'\t'*|*$'\n'"$c"$'\n'*) CMD_CLASS_PICKED="$c"; return 0 ;;
    esac
  done
  CMD_CLASS_PICKED=none
}
