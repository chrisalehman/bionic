# payload/scripts/lib/cmd-class.sh — what kind of command a Bash tool call is (suite, bootstrap, install, build,
# a heavy class, or none), read by argv position as a shell reads it. Prose, quoted strings and heredoc bodies are
# never argv[0], so they never classify. Heredoc bodies come out, the rest splits on control operators outside
# quotes, each segment is unwrapped of its prefixes and one `sh -c`/`eval` layer, and argv[0] decides. It stays a
# superset of `(^|[;&| ])bash +tests/run\.sh`: any new arm is a wall, so measure both directions. bash 3.2, POSIX awk.
#
# Exports, each taking the command as $1:
#   cmd_class                         -> the class by priority: suite > bootstrap > install > build > heavy > none
#   cmd_class_lines                   -> "<class><TAB><segment>" per non-empty segment
#   cmd_suite_claims <cmd> [<root>] [<cwd>] -> "<kind>\t<target>\t<run>" per suite segment
#   cmd_claim_scope <root> <basename> <path> -> rc 0 <root>/tests/<basename>, 1 elsewhere, 2 unplaceable
#   cmd_suite_loop_lines              -> one `bash <path>` per suite a literal `for` header names
#   cmd_run_norm, CMD_RUN_NORM_AWK    -> the run a command makes, as a function and as awk text
#   cmd_backgrounded                  -> rc 0 when the text backgrounds the command
#   cmd_strip_heredocs                -> the command without its heredoc bodies
#   cmd_write_targets <cmd> [<cwd>]   -> each path it writes
#   cmd_effects <cmd> [<cwd>] [reads] -> its W, D and ? lines, and R and RR with `reads`
#   cmd_expect                        -> red, mixed or nothing for BIONIC_EXPECT=red
#
# [WALL: tests/cmd-class.test.sh]

# The run a command makes: trailing redirections, `| tee`/`|& tee` with its words and `|| true` come off the end,
# since they change where output goes, never what runs. lib/walls.sh compares it to the runs a brief declared, and
# hooks/dispatch-preflight.sh pastes this text into its `collapse()`. No apostrophe may appear in it: each program
# it is pasted into is one single-quoted shell word.
CMD_RUN_NORM_AWK='
    function cmdnorm_ws(s) { gsub(/[ \t\r\n]+/, " ", s); sub(/^ +/, "", s); sub(/ +$/, "", s); return s }
    # The index of the quote closing the one q opened at i, or length + 1. With esc, a backslash in double quotes
    # hides the next character. index(), never match(): macOS awk aborts a match() starting inside a character.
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

# Command names fold to lower case, as the case-blind macOS filesystem resolves them (`BASH tests/run.sh` runs the
# suite), so the tables hold lower-case names. Builtin-only words, operands and flags never fold; paths fold by
# `fc`. git-argv.sh `cmd_word_fold` is the shell twin. `cmd_head_fold` folds only the first word: macOS awk walks
# even an anchored regex over the whole string. No apostrophe may appear in this text.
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

# cmd_case_blind <dir> — rc 0 when the filesystem holding <dir> folds case: its nearest lettered component, case
# swapped, is the same file (`-ef`). Cached per directory; BIONIC_PROBE_CASE_BLIND (0 or 1) plants the answer.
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

# The heavy classes: a browser or compile run is its own class, for the gate, the farm-out wall and the booking
# shim. A class is spelled only in these rows: `<class> <tool> <word>`, `*` for any word.
# HEAVY-CLASS-TABLE-BEGIN
CMD_HEAVY_TABLE="browser playwright test
browser cypress run
browser lighthouse *
compile next dev
compile next build
compile next start"
# HEAVY-CLASS-TABLE-END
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
  # Only mode=effects and mode=place parse their readers: awk compiles the whole program on every call.
  local _fx="$_CMD_EFFECTS_STUBS" _pl="$_CMD_PLACE_STUB" _cb=0
  [ "$1" = effects ] && _fx="$_CMD_EFFECTS_AWK"
  [ "$1" = place ] && _pl="$_CMD_PLACE_AWK"
  ! cmd_case_blind "${_CMD_SCRIPT_ROOT:-${_CMD_SCRIPT_CWD:-$PWD}}" || _cb=1
  _CMD_CASE_BLIND="$_cb" _CMD_HEAVY="$CMD_HEAVY_TABLE" awk -v mode="$1" "$CMD_RUN_NORM_AWK$CMD_WORD_FOLD_AWK$_CMD_WRITES_AWK$_fx$_pl"'
    BEGIN {
      FOLD = (ENVIRON["_CMD_CASE_BLIND"] == "1")
      nh = split(ENVIRON["_CMD_HEAVY"], hv_rows, "\n")
      for (hi = 1; hi <= nh; hi++) if (split(hv_rows[hi], hv_f, " ") == 3) HEAVY[hv_f[2], hv_f[3]] = hv_f[1]
    }
    function trim(s) { sub(/^[ \t\r]+/, "", s); sub(/[ \t\r]+$/, "", s); return s }
    function base(p) { sub(/.*\//, "", p); return p }
    # Flags that execute nothing (`-n`, `--noexec`, `--help`, `--version`); a short cluster is read per letter.
    function sh_noexec(w) {
      if (w == "--noexec" || w == "--help" || w == "--version") return 1
      if (w ~ /^-[A-Za-z]+$/ && index(w, "n") > 0) return 1
      return 0
    }
    function runsh_noop(a, from, n,   j) {
      for (j = from; j <= n; j++)
        if (a[j] == "--dry-run" || a[j] == "-h" || a[j] == "--help" || a[j] == "--list") return 1
      return 0
    }
    # The runner of this project: `tests/run.sh` or a path ending `/tests/run.sh`, never a bare basename.
    function is_runner(p) {
      p = fc(p)
      return (p == "tests/run.sh" || p ~ /\/tests\/run\.sh$/)
    }
    function is_suite_name(c) {
      c = fc(c)
      return (c == "test.sh" || c ~ /\.test\.sh$/)
    }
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
    # A claim path folded to meet the case-exact `cmd_claim_scope`: under the root it takes the root spelling;
    # the `tests` directory and the file name fold, other components stay as typed.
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
    # `--only a.test.sh b.test.sh`: sets LAST_ONLY to the names; 1 when `--only` is there.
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
    # A grouping parenthesis ends a segment; a ( after $ < or > opens a substitution and does not. Each segment
    # carries, in globals indexed like arr, SEPKIND (the operator that closed it, "" for the last), SEGGRP (its
    # subshell group, GPAR the parent of each) and ARMSTART (1 on the first segment of a case arm); a recursive
    # call overwrites them. A `case` pattern list is consumed, so a suite named in a pattern is no run.
    function seg_put(arr, text, sep) {
      arr[++SEG_K] = text
      SEPKIND[SEG_K] = sep
      SEGGRP[SEG_K] = GSTK[SEG_GD]
      ARMSTART[SEG_K] = SEG_ARM; SEG_ARM = 0
    }
    # Is cur still at command position (empty, or only openers)? Only there is `case`/`esac` a keyword.
    function cmdpos(x) {
      sub(/^[ \t\r]+/, "", x)
      while (match(x, /^(do|then|else|elif|if|while|until|!|[{])[ \t\r]+/)) x = substr(x, RLENGTH + 1)
      return x == ""
    }
    # One case pattern from j: the index past its closing paren, or of the esac ending the case (SEG_ESAC set).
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
    # The rest of s after the one shell word starting at j, ended by the first blank outside quotes and
    # substitutions, so `X="$(dirname "$0")"` is one word.
    function consume_value(s, j) {
      return substr(s, sw_word(s, j))
    }
    # The word scanners: each takes the index past its opener and returns the index past its close, or the end.
    function sw_word(s, j,   L, c) {
      L = length(s)
      while (j <= L) {
        c = substr(s, j, 1)
        if (c == " " || c == "\t") break
        j = sw_part(s, j)
      }
      return j
    }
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
    # To the close of a `$(` or `${`; a bare `(` inside `$( )` opens a group whose `)` is its own.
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
    # Removes the leading options of a prefix; an option named in val takes the next word with it. -- ends them.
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
    function drop_word(s) {
      s = trim(s)
      if (s == "") return s
      match(s, /^[^ \t]+/)
      return trim(substr(s, RLENGTH + 1))
    }
    # The command after find -exec; a find with no -exec runs nothing, so `find . -name run.sh` is none.
    function after_exec(s) {
      if (match(s, /(^|[ \t])-(exec|execdir|ok|okdir)([ \t]+|$)/))
        return trim(substr(s, RSTART + RLENGTH))
      return ""
    }
    # Strips everything before the real argv[0], in one loop so the parts compose: `sudo bash tests/run.sh`.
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
        # From here a name, matched on h, the folded head; the fold keeps lengths, so RLENGTH cuts s as typed.
        } else if ((h = cmd_head_fold(s)) != s && match(h, /^(env|command|exec)([ \t]+|$)/)) {
          s = trim(substr(s, RLENGTH + 1))
        } else if (match(h, /^(nohup|setsid)([ \t]+|$)/)) {
          # A wrapper is stripped and flagged for cmd_backgrounded.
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
          # A leading redirection and its target word come off, so argv[0] never begins with `<` or `>`.
          s = trim(substr(s, RLENGTH + 1))
          if (s != "") s = trim(consume_value(s, 1))
        }
        if (s == t) break
      }
      return s
    }
    # A cd licenses the bare `bash run.sh` form in the segments after it.
    function is_cd(s) {
      s = strip_leading(s)
      return (s ~ /^cd([ \t]|$)/)
    }
    # mode=expect: 1 when a leading assignment word is exactly `BIONIC_EXPECT=red`; each is one shell word.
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
    function unwrap_runner(s,   inner, j, h) {
      h = cmd_head_fold(s)
      if (match(h, /^(ba|z|k|da)?sh[ \t]+-[a-z]*c[ \t]+/))
        return dequote_whole(substr(s, RLENGTH + 1))
      if (match(h, /^eval[ \t]+/))
        return dequote_whole(substr(s, RLENGTH + 1))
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

    # In the budget reading (mode targets with `_CMD_SCRIPT_ROOT`) a script operand in the tree is opened and read
    # as a command, to depth 2. One claiming no suite run, or past depth 2, over 2,000 lines, missing or at a
    # variable path, is kind `script`, a start the gate budgets. Paths are resolved through links (`real_path`).
    function script_claim(k, t) {
      LAST_SKIND = k; LAST_TARGET = t; LAST_PATH = ""; LAST_ONLY = ""; LAST_DRY = 0
      return "suite"
    }
    # <p> with every link resolved, by bash 3.2 and POSIX tools; one shell per call, so only for a path about to run.
    function real_path(p,   q, cmd, r) {
      q = "\047"
      if (index(p, q) || index(p, "\n")) return p
      cmd = "p=" q p q "; n=0; while [ -L \"$p\" ] && [ $n -lt 40 ]; do t=$(readlink \"$p\") || break; " \
            "case $t in /*) p=$t ;; *) p=${p%/*}/$t ;; esac; n=$((n+1)); done; d=${p%/*}; [ -n \"$d\" ] || d=/; " \
            "if d=$(cd -P \"$d\" 2>/dev/null && pwd -P); then p=${d%/}/${p##*/}; fi; printf %s \"$p\""
      r = ""; cmd | getline r; close(cmd)
      return (r == "" ? p : wt_norm(r))
    }
    function root_real() {
      if (ROOT_REAL == "") ROOT_REAL = real_path(wt_norm(ENVIRON["_CMD_SCRIPT_ROOT"]))
      return ROOT_REAL
    }
    # What a resolved path the shell runs is: `runner`, `suite`, `tree` (another file in the tree) or "" (outside).
    # Sets LAST_TARGET, and LAST_PATH spelled from the root as the caller gave it.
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
    # The directory a relative script resolves in: the last literal cd (CD_DIR, "\001" unknown), else the cwd.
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
    # A script text as a command: heredoc bodies and comments out; the quote state runs across lines.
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
    # What a script claiming no suite run answers: kind `script` at the top level, nothing nested.
    function script_start(p) { return (SCRIPT_LVL == 0 ? script_claim("script", p) : "none") }
    # Each suite line of a script gets the claim it would get typed inline, into SR_RECS
    # (`<kind>\t<target>\t<path>`); the full tree returns at once. The read answers kind `multi`.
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
      # Past 2,000 lines a script is not read: the hook pays for each line.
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
        # A `$` line, or a door name built from one, claims nothing: the gate judges what it starts.
        isvar = (index(LAST_TARGET, "$") || index(LAST_TARGET, "`") || index(LAST_PATH, "$") || index(LAST_PATH, "`") \
                 || (ik == "only" && (index(LAST_ONLY, "$") || index(LAST_ONLY, "`"))))
        if (ik == "script" || ik == "multi" || isvar) continue
        if (ik == "file" && LAST_TARGET == "run.sh") return script_claim("file", "run.sh")
        if (ik == "only") {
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
      # `--dry-run` runs nothing, wherever it stands; the class is still the runner.
      for (i = 1; i <= n; i++) if (a[i] == "--dry-run") LAST_DRY = 1
      b0 = base(a[1]); n0 = cmd_word_fold(b0)
      # A package runner is a prefix, taken off here and not in `strip_leading`, whose head the farm-out nudge reads.
      npxshift = 0
      if (n0 == "npx" || n0 == "bunx" || n0 == "pnpx") npxshift = 1
      else if ((n0 == "npm" || n0 == "pnpm" || n0 == "yarn" || n0 == "bun") && n >= 2 && (a[2] == "dlx" || a[2] == "exec")) npxshift = 2
      if (npxshift > 0 && n > npxshift) {
        for (i = 1; i + npxshift <= n; i++) a[i] = a[i + npxshift]
        n = n - npxshift
        b0 = base(a[1]); n0 = cmd_word_fold(b0)
      }
      if (n0 == "bash" || n0 == "sh" || n0 == "zsh" || n0 == "dash" || n0 == "ksh") {
        # A non-executing shell flag names a file it will not run: none. A value-taking option (`--rcfile`, each
        # `o`/`O` in a cluster) takes the next word, so it is never the script.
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
        # A bare `run.sh` is the runner only after a cd.
        if (fc(b1) == "run.sh" && (is_runner(a1) || (fc(a1) == "run.sh" && CD_SEEN))) {
          if (runsh_noop(a, i + 1, n)) return "none"
          if (runsh_only(a, i + 1, n) && LAST_ONLY == "") return "none"
          LAST_TARGET = "run.sh"; LAST_PATH = fold_path(a1); return "suite"
        }
        # A bare variable as the script (`bash "$s"`) is a suite claim under its own name, unless every text that
        # binds it plainly names no suite (`var_plain`).
        if (!shc && b1 ~ /^[$]([A-Za-z_][A-Za-z0-9_]*|[{][A-Za-z_][A-Za-z0-9_]*[}])$/) {
          if (!var_plain(b1)) { LAST_TARGET = b1; LAST_PATH = a1; return "suite" }
          if (SCRIPT_LVL == 0) return "none"
        }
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
      # A script at argv[0] runs; the path component separates running it from naming it (`ls tests/run.sh`).
      if (index(a[1], "/") > 0 && ((fc(b0) == "run.sh" && is_runner(a[1])) || is_suite_name(b0))) {
        if (fc(b0) == "run.sh" && runsh_noop(a, 2, n)) return "none"
        if (fc(b0) == "run.sh" && runsh_only(a, 2, n) && LAST_ONLY == "") return "none"
        LAST_TARGET = fc(b0)
        LAST_PATH = fold_path(a[1])
        return "suite"
      }
      # Any other path at argv[0], in the budget reading only: a link to a run is that run, another tree file a start.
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
      wt = webtool(n0, a1)
      if (wt == "" && (n0 == "pnpm" || n0 == "yarn")) wt = webtool(a1, a2)
      if (wt != "") return wt
      if (n0 == "pytest") return "suite"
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

    function webtool(t, w) {
      if ((t, w) in HEAVY) return HEAVY[t, w]
      if ((t, "*") in HEAVY) return HEAVY[t, "*"]
      if (t == "vitest") return "suite"
      return ""
    }

    # A suite segment naming no file claims its run, normalised; LAST_KIND says which the budget compares: a `file`
    # to `suites_allowed=`, a `run` to `re_executes=`.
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
    # Gives each top-level segment its compound-command branch, CI[i]; A is an ancestor of B when every run of B
    # ran A first. HEAD[i] drops branch keywords; a `for` header opens a frame (FVAR, FWORDS, FOK, FSTART, FEND).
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
    # A literal word, dequoted, or "": no glob, expansion or separator can ride a value.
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
    # A variable whose every value the text shows is resolved, each segment naming it read once per value: a `for V
    # in` loop of literal words, in its body, when the body never assigns V; or the one standalone `V=<literal>`
    # assignment of V, for later segments it reaches. Never in a command that defines a function, runs
    # eval/source/`.`, assigns IFS or declares a nameref. The resolved set is a superset of what runs.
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
    # s with each `$V` / `${V}` outside single quotes and escapes replaced by w.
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
    # 1 when variable w plainly names no suite: every binding is a `for` header or a plain assignment whose words
    # could not name a suite, and one comes before the segment read (VP_I).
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
    # Could this word, expanded, name a suite? Its last path component decides; a glob or expansion could, unless
    # its literal tail rules out `.test.sh` and `run.sh`. `run.sh` counts only in a directory that is, or could
    # be, `tests`.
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
    # The value of `V=<value>`, or 1 (could) when it is more than one word. A `$(mktemp …)` is a fresh file; a
    # leading substitution is read past to the component after it.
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
    # What a literal `for` loop would have run: one `bash <path>` per suite reading, none for a body that assigns
    # V. Called before expand_all, so FOK still means every word is literal.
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
          # mode=effects: a delimiter more than one word, or an opener in a comment or quote, misplaces the body.
          if (mode == "effects") {
            hdx = !match(line[i], "<<-?[ \t]*[\047\"\\\\]" tag)
            if (FX_HDODD == "" && (!match(line[i], "<<-?[ \t]*(" tag "|\047" tag "\047|\"" tag "\"|\\\\" tag ")([ \t;&|<>)]|$)") \
                || index(substr(line[i], 1, index(line[i], "<<")), "#") \
                || fx_open_quote(substr(out, 1, length(out) - length(line[i]) - 1)))) FX_HDODD = line[i]
          }
        }
      }
      if (mode == "heredoc") { printf "%s", out; exit }
      # mode=head: the command reduced to what classify_argv reads, for the farm-out tier-2 matcher.
      if (mode == "head") {
        hd0 = trim(out)
        gsub(/\n/, " ", hd0)
        hd1 = strip_leading(hd0)
        # The command word folds; a leading option does not.
        hd0 = strip_leading(unwrap_runner(hd1))
        printf "%s", (substr(hd0, 1, 1) == "-" ? hd0 : cmd_head_fold(hd0))
        exit
      }
      # mode=bg: "1" when the text backgrounds the command, at top level. A bare `&` job is pending until a bare
      # `wait` in its group and branch (or an ancestor), reached unconditionally and not itself piped or `&`-closed.
      # `a & b & wait` is foreground; `(a &); wait`, `a & false && wait` and `wait $p` are not.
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
      # mode=writes: cmd_write_targets.
      if (mode == "writes") {
        WT_BASE = ENVIRON["_CMD_WT_CWD"]; split("", WT_SEEN)
        wt_run(out, "", 0)
        exit
      }
      # mode=effects: cmd_effects.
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
      # mode=looplines: cmd_suite_loop_lines, before expand_all.
      if (mode == "looplines") { loop_lines(k, seg); exit }
      expand_all(k, seg, out)
      # mode=place: cmd_place.
      if (mode == "place") pl_walk(k, seg)
      CD_SEEN = 0; CD_DIR = ""
      for (i = 1; i <= k; i++) {
        t0 = trim(seg[i])
        if (t0 == "") continue
        for (x = 1; x <= NX[i]; x++) {
          t = trim(XT[i, x])
          LAST_TARGET = ""; LAST_KIND = ""; LAST_RUN = ""
          VP_I = i
          cls = class_seg(t, 0)
          if (mode == "targets") {
            # Two suite runs share one exit code only across `&&`; any other operator between them, or the same
            # segment again, prints `split`.
            if (cls == "suite" && !LAST_DRY && LAST_KIND != "script") {
              if (SUITE_AT) {
                if (SUITE_AT == i) SPLIT = 1
                for (tj = SUITE_AT; tj < i; tj++) if (TSK[tj] != "&&" && TSK[tj] != "(" && TSK[tj] != ")") SPLIT = 1
              }
              SUITE_AT = i
            }
            # One line per distinct claim, in position order; a script claim is one per script run.
            tk = ((LAST_KIND == "run" || LAST_KIND == "script") && LAST_SKIND != "" ? LAST_KIND SUBSEP LAST_RUN SUBSEP LAST_TARGET : LAST_TARGET)
            # A script read claims each record, and closes with `split`: its exit code need not speak for them.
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
              # Kind, target, run and path, tab-separated. The path is last because it alone can be empty, and
              # bash `read` folds a run of tabs into one delimiter.
              if (LAST_KIND == "only") {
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
        # A cd licenses the basename form only in the segments after it.
        if (is_cd(t0)) {
          CD_SEEN = 1
          # Where the cd went: a literal directory, or "\001".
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
  # No `<<`, no heredoc: the awk pass is skipped. Crude on purpose; awk reads the rest.
  case "${1-}" in
    *'<<'*) printf '%s' "${1-}" | _cmd_class_awk heredoc ;;
    *)      printf '%s' "${1-}" ;;
  esac
}

cmd_unwrap_head() {  # <command> -> the command reduced to what argv[0] reads
  printf '%s' "${1-}" | _cmd_class_awk head
}

cmd_run_norm() {  # <command> -> the run it makes: trailing redirections, tee and || true off
  printf '%s' "${1-}" | awk "$CMD_RUN_NORM_AWK"'
    { a[++n] = $0 }
    END { s = ""; for (i = 1; i <= n; i++) s = s (i > 1 ? "\n" : "") a[i]; printf "%s", cmdnorm_run(s) }'
}

# ---------- WHAT A COMMAND WRITES ----------
# For the memory wall: the paths a command writes, resolved (redirect targets, tee, sed -i, touch, mkdir, ln, the
# cp/mv destination). Home variables expand from the environment; a relative target joins the last cd of its
# group. Not seen: globs, unpinned variables, interpreters, symlinks, dd, install, perl -i. No apostrophe here.
_CMD_WRITES_AWK='
    # A double-quoted run without its escapes, joined in halves. A regex separator: macOS awk splits on newline
    # for a one-character string separator too.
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
    # Words of one segment, dequoted, with a kind: W a word, R a write redirect, I an input redirect, D a
    # duplication. A quoted run is copied whole, never walked.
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
    # One segment: its redirect targets, then its argv, or the `sh -c`/`eval` layer it runs.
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
    # Every segment of s, the segmentation globals copied first. A segment ending in `>` closed by `|` is `>|`,
    # read joined to the next.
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
# For the permission answer, which allows only what was read in full. One line per effect, deduplicated, rc 0:
#   W<TAB><absolute path>          a write: everything mode=writes finds
#   D<TAB><absolute path>          a delete: rm, rmdir (-p parents), unlink, the mv sources, `find -delete` roots
#   ?<TAB><reason><TAB><segment>   anything else that may act, the segment flattened and cut at 300 characters
# and, with the word `reads`, R<TAB><path> for a read and RR<TAB><path> for one that descends.
# When in doubt it prints `?`: a false `?` costs a denial, a missed effect is a hole. Argv[0] after the transparent
# prefixes must be in the writer, delete or pure-reader table; a path still holding an expansion, glob or `~`, a
# substitution, an interpreter, a nested shell past two, an unnamed cd, and text the segmenter may misplace are
# all `?`. A path keeps its `..`: the kernel resolves it after a link, which only the hook sees. The hook resolves
# paths before the command runs, so `ln` and everything after a cp or mv are `?`. A cd counts only where the text
# proves it ran. No apostrophe may appear in this text.
_CMD_EFFECTS_AWK='
    # The pure readers. Short on purpose: a missing one costs a denial, a writer in it is a hole.
    function fx_init(   R, n, x) {
      n = split("cat ls head tail grep wc echo printf test [ true pwd date find git:status git:log git:diff git:show git:rev-parse", R, " ")
      for (x = 1; x <= n; x++) FX_READ[R[x]] = 1
      FX_LOST = "\001"
    }
    # wt_expand, until the text assigns a variable it reads from the environment; after that a
    # `~` or `$` word stays as typed, and fx_emit reads it as unknown.
    function fx_expand(w) { return (FX_NOEXP ? w : wt_expand(w)) }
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
    # Text the segmenter may misplace; when it answers, nothing at that depth is read.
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
    # 1 when read operand w, expanded, still holds a variable, substitution, glob, brace or leading ~.
    function fx_rop(w,   p) { p = fx_expand(w); return (p ~ /[[$`*?{]/ || substr(p, 1, 1) == "~") }
    # 1 for an unresolved file operand from argv[from]; options and the grep pattern are not operands.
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
    # Lines are held until the walk ends: a cp or mv can turn earlier ones into unknowns (fx_cut).
    function fx_unk(r, s) { FXO[++FXON] = "?\t" fx_flat(r) "\t" fx_flat(s) }
    # An effect path keeps its `..` (see the header); only `.` and empty components come out. p is absolute.
    function fx_abs(p,   n, P, i, out) {
      n = split(p, P, "/"); out = ""
      for (i = 1; i <= n; i++) if (P[i] != "" && P[i] != ".") out = out "/" P[i]
      return (out == "" ? "/" : out)
    }
    # A W, D, R or RR line, held with the segment it came from (FXSI, set by fx_seg).
    function fx_put(tag, p) { FXO[++FXON] = tag "\t" p; FXE[FXON] = p; FXEI[FXON] = FXSI }
    # After a cp or mv every later W, D, R and RR line is unknown: what it placed may be a link (tree/l -> tree/b,
    # then tree/l/evil/sub after `cp -R evil b`). Where the shell order cannot be told (a loop, a later pipeline
    # stage, a list backgrounded ahead of it), every line of that depth is later.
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
    # A W or D line for w against its directory, or a ?. After a cd through `..` the path prints against both the
    # folded and the unfolded directory, since bash falls back to the unfolded one; the hook requires both inside.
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
    # The directory a cd, pushd or popd moves to, or FX_LOST when the text cannot name it.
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
    function fx_read(tag, w, cwd) {
      if (fx_rop(w)) { FX_ROPA = 1; return }
      fx_emit(tag, w, cwd)
    }
    # The operands of a pure reader. An option value is consumed only where it always is: a value read as an
    # operand adds a harmless line, an operand read as a value hides a read.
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
    # sed reads every file operand; the script is the first unless -e gave one.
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
    # find: its roots are read, and deleted with -delete. -L, -H and -follow leave the roots (every worktree holds
    # a .bionic link into shared state): unknown.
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
    # Segment i of group g at depth; returns the cwd the next segment inherits. A cd moves the shell only where
    # the text proves it ran: along its `&&` chain, and after `cd X || exit`; otherwise FX_LOST.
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
    # One segment: its write redirects, then its argv; returns the cwd later segments inherit. A command or
    # process substitution stops the reading: its words are not what the shell will see.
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
        # The prefixes fold; the reserved words and assignments above do not.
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
      # Every table below holds names, compared folded; the lines above read as typed.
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
# The reading behind lib/placement.sh `cmd_place`, which states the contract; pasted into mode=place alone. No
# apostrophe may appear in this text.
_CMD_PLACE_AWK='
    # The target is the first suite segment (word suite), the first with that folded command word, or the end.
    # Each segment ahead of it moves nothing or is a move; a move this reads sets the place, one it cannot read or
    # be sure of loses it until a cd to an absolute literal. The segmentation globals are copied first (PL_*).
    function pl_ganc(a, b) { for (;;) { if (b == a) return 1; if (b == 0) return 0; b = PL_GP[b] } }
    function pl_word(t,   u, A, n) {
      u = strip_leading(t); n = argv_tok(u, A)
      return (n > 0 ? cmd_word_fold(base(A[1])) : "")
    }
    # 1 for a direct cd (behind a brace at most), 2 for pushd or popd, else 0.
    function pl_direct(t,   h) {
      h = t
      while (match(h, /^[{][ \t]+/)) h = substr(h, RLENGTH + 1)
      if (h ~ /^cd([ \t]|$)/) return 1
      if (h ~ /^(pushd|popd)([ \t]|$)/) return 2
      return 0
    }
    # 1 when a cd hides behind a prefix, an opener or an sh -c string: a lost place.
    function pl_wrapped(t,   u0, u, m, S, x) {
      u0 = strip_leading(t)
      if (u0 ~ /^(builtin[ \t]+)?(cd|pushd|popd)([ \t]|$)/) return 1
      u = unwrap_runner(u0)
      if (u == u0) return 0
      m = segments(u, S)
      for (x = 1; x <= m; x++) if (strip_leading(S[x]) ~ /^(builtin[ \t]+)?(cd|pushd|popd)([ \t]|$)/) return 1
      return 0
    }
    # Is the reach of the direct cd at j sure for the target at ti (group tg, instance tc)? In an enclosing group
    # and branch, not behind || or a pipe, not piped on or backgrounded, behind && only when && runs on to the
    # target, and the target not on its failure branch. For the end of the command a cd behind && counts only
    # when pl_ran vouches for its && run.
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
    # 1 when every segment ahead of the && cd at j on its && run is a literal direct cd in its group and instance,
    # and the run opens the command or follows a ; or newline.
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
  # A bare `&` no `wait` collects, or a nohup/setsid wrapper (mode=bg). The tool flag is the caller's to OR in.
  [ "$(printf '%s' "${1-}" | _cmd_class_awk bg)" = "1" ]
}

cmd_class_lines() {  # <command> -> "<class>\t<segment>" per non-empty segment
  printf '%s' "${1-}" | _cmd_class_awk lines
}

# cmd_expect <command> -> `red` when every suite segment opens on `BIONIC_EXPECT=red`, `mixed` when some do, else
# nothing: one exit code speaks for the command. No awk pass without the word.
cmd_expect() {
  case "${1-}" in *BIONIC_EXPECT=red*) : ;; *) return 0 ;; esac
  printf '%s' "$1" | _cmd_class_awk expect
}

cmd_suite_claims() {  # <command> [<repo root>] [<cwd>] -> "<kind>\t<target>\t<run>" per suite-class segment
  # `file` carries the suite basename, `run` the collapsed command of a suite naming no file (`pytest`), `only` a
  # suite named through the door; each with its run, for `suites_allowed=` and `re_executes=` in lib/walls.sh.
  # With a root, file and only claims are scoped to <root>/tests/<basename> by shape, never stat'd, and a script
  # operand under the root is opened and read; `<cwd>` places a relative one. A `$` token and the cd-licensed
  # basename stay named, since the guard refuses both. The closing `split` line is the stamp's, not a claim.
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
  # rc 2 is a `$`, a backtick or a bare basename: the budget keeps the claim, and the stamp clears no red for it.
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
  # What the unexpanded-name refusal prints: the literal header words put into the path the body runs.
  printf '%s' "${1-}" | _cmd_class_awk looplines
}

cmd_class() {  # <command> -> the class name, by priority (none when it has none)
  # `case` matches the class column without a fork, a newline before and a tab or newline after, so `not-suite`
  # never answers `suite`. `cmd_class_pick` holds the order.
  cmd_class_pick "$(cmd_class_lines "${1-}")"
  printf '%s' "$CMD_CLASS_PICKED"
}

# The class of the command from its `cmd_class_lines`, by priority, assigned to CMD_CLASS_PICKED: no fork.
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
