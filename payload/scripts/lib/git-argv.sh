# git-argv.sh — read a Bash command line as the shell splits it, for every wall that asks whether
# a command runs `git <something>`. It splits into segments at the operators outside quotes, one
# argv each, every body the shell runs a segment of its own; heredoc bodies are no segment; prefixes
# before argv[0] come off (_git_argv_skip); text a shell is handed is re-read (git_argv_expand).
# Quotes are honoured, never deleted, and a command is classed by argv position, never by substring.
# A wall that cannot load this file refuses.
# Bash 3.2: token lists travel as US-separated (\037) strings.

if [ -n "${GIT_ARGV_LIB_LOADED:-}" ]; then
  return 0 2>/dev/null || true
fi
GIT_ARGV_LIB_LOADED=1

GIT_ARGV_US=$'\037'
GIT_ARGV_RS=$'\036'

# git_argv_split_on / _off: IFS=US with globbing off around one `set --`, then both restored.
_GIT_ARGV_SAVED_IFS=""; _GIT_ARGV_SAVED_F=0
git_argv_split_on() {
  _GIT_ARGV_SAVED_IFS="$IFS"; _GIT_ARGV_SAVED_F=0
  case "$-" in *f*) _GIT_ARGV_SAVED_F=1 ;; esac
  set -f
  IFS="$GIT_ARGV_US"
}
git_argv_split_off() {
  IFS="$_GIT_ARGV_SAVED_IFS"
  [ "$_GIT_ARGV_SAVED_F" -eq 1 ] || set +f
}

# git_argv_words -> GIT_ARGV_WORDS, the words of GIT_ARGV_REST; 1 when it has none.
git_argv_words() {
  GIT_ARGV_WORDS=()
  [ -n "$GIT_ARGV_REST" ] || return 1
  git_argv_split_on
  # shellcheck disable=SC2206  # deliberate split on US with globbing disabled
  GIT_ARGV_WORDS=($GIT_ARGV_REST)
  git_argv_split_off
  [ ${#GIT_ARGV_WORDS[@]} -gt 0 ]
}

# The scanner: one awk process per command, in a quoted heredoc so apostrophes are safe. It reads what the shell runs,
# at any depth. The body of `$(…)`, of backticks and of `<(…)` or `>(…)` is read where it stands, at a level of its
# own, and its segments print before the one that holds it, as bash runs them; the word holding it keeps the text as
# typed. A function definition's name comes off and its body is read; a case's patterns come off and each arm is read.
# A heredoc's body is no segment: it is read at the newline after its opener, its substitutions too when its tag is
# unquoted. With GIT_ARGV_FED set, a line also carries, after RS (\036), what its segment reads on its input: `<` and
# a here-string's or heredoc's text, or `|` and the line of the segment piping into it. A newline inside a word or a
# carried text is GS (\035), read back as a newline when the text is read again.
GIT_ARGV_AWK=""
IFS= read -r -d '' GIT_ARGV_AWK <<'GITARGVAWK' || true
BEGIN {
  US = sprintf("%c", 31); RSC = sprintf("%c", 30); GSC = sprintf("%c", 29); FSC = sprintf("%c", 28)
  FEDOUT = (ENVIRON["GIT_ARGV_FED"] != "")
  body = ENVIRON["GIT_ARGV_CMD"]
  gsub(US, " ", body); gsub(RSC, " ", body); gsub(FSC, " ", body); gsub(GSC, "\n", body)
  gsub(/\r/, "", body)
  Ln = length(body)
  LV = 0; HN = 0; HR = 0; OBN = 0
  level(0, "")
  scan(1)
  word(); endseg()
  while (HR < HN) HB[++HR] = ""
  flush_out()
  exit 0
}

# level(lv, ends): a fresh reading state for level lv, which `)`, a backtick or an escaped backtick closes.
function level(lv, ends) {
  T[lv] = ""; H[lv] = 0; SG[lv] = ""; SN[lv] = 0; GD[lv] = 0; CS[lv] = ""; DR[lv] = 0; HS[lv] = 0
  FE[lv] = ""; FK[lv] = 0; AD[lv] = 0; PD[lv] = 0; PP[lv] = ""; LS[lv] = ""; OP[lv] = 1; CL[lv] = ends
}

# nested(i, ends) -> the index past what ends it: the commands from i, read at a level of their own.
function nested(i, ends,   j) {
  level(++LV, ends)
  j = scan(i)
  word(); endseg()
  LV--
  return j
}

# scan(i) -> the index past the close of this level, or past the text. Quotes are honoured: single quotes hold text,
# double quotes hold text and substitutions. CS holds the open cases, h (header), p (patterns) or c (an arm) each.
function scan(i,   c, nx, j, k, top, cl) {
  cl = CL[LV]
  while (i <= Ln) {
    c = substr(body, i, 1); nx = substr(body, i + 1, 1)
    top = substr(CS[LV], length(CS[LV]))
    if (c == "\\") {
      if (nx == "`" && cl == "\\`") return i + 2
      if (nx == "`" && cl == "`") { j = nested(i + 2, "\\`"); addraw(i, j); i = j; continue }
      if (nx != "" && nx != "\n") { T[LV] = T[LV] nx; H[LV] = 1 }
      i += 2; continue
    }
    if (c == "'") {
      for (j = i + 1; j <= Ln && substr(body, j, 1) != "'"; j++) ;
      T[LV] = T[LV] substr(body, i + 1, j - i - 1); H[LV] = 1; i = j + 1; continue
    }
    if (c == "\"") { i = dq(i + 1); H[LV] = 1; continue }
    if (c == "`") {
      if (cl == "`") return i + 1
      j = nested(i + 1, "`"); addraw(i, j); i = j; continue
    }
    if (c == "$" && nx == "(") { i = subst(i, 1); continue }
    if (c == "#" && !H[LV]) { while (i <= Ln && substr(body, i, 1) != "\n") i++; continue }
    if ((c == "<" || c == ">") && nx == "(") { j = nested(i + 2, ")"); addraw(i, j); i = j; continue }
    if (c == "<" || c == ">" || (c == "&" && nx == ">")) { i = redir(i); continue }
    if (c == " " || c == "\t") { word(); i++; continue }
    if (c == "\n") {
      word()
      if (top != "h" && top != "p") endseg()
      i = bodies(i + 1); continue
    }
    if (c == ";") {
      word()
      if (top == "h" || top == "p") { i++; continue }
      if (top == "c" && (nx == ";" || nx == "&")) {
        endseg(); casetop("p"); i += 2
        if (nx == ";" && substr(body, i, 1) == "&") i++
        continue
      }
      endseg(); i++; continue
    }
    if (c == "|") {
      word()
      if (top == "p") { i++; continue }
      if (nx == "|") { endseg(); i += 2; continue }
      endseg(); PP[LV] = LS[LV]; i++
      if (substr(body, i, 1) == "&") i++
      continue
    }
    if (c == "&") { word(); endseg(); i += (nx == "&" ? 2 : 1); continue }
    if (c == "(") {
      if (top == "p") { if (H[LV]) { T[LV] = T[LV] c; PD[LV]++ } i++; continue }
      for (j = i + 1; substr(body, j, 1) == " " || substr(body, j, 1) == "\t"; j++) ;
      if (substr(body, j, 1) == ")" && fname()) { i = j + 1; continue }
      if (H[LV]) { if (T[LV] ~ /=$/) AD[LV]++; T[LV] = T[LV] c; i++; continue }
      if (nx == "(" && (k = arith_end(i))) { subs_in(i + 2, k - 2); i = k; continue }
      endseg(); GD[LV]++; i++; continue
    }
    if (c == ")") {
      if (top == "p") {
        if (PD[LV]) { T[LV] = T[LV] c; PD[LV]--; i++; continue }
        T[LV] = ""; H[LV] = 0; SG[LV] = ""; SN[LV] = 0; OP[LV] = 1; casetop("c"); i++; continue
      }
      if (AD[LV]) { T[LV] = T[LV] c; AD[LV]--; i++; continue }
      if (GD[LV] || cl == ")") {
        word(); endseg()
        if (!GD[LV]) return i + 1
        GD[LV]--; i++; continue
      }
    }
    T[LV] = T[LV] c; H[LV] = 1; i++
  }
  return i
}

# dq(i) -> the index past the double quote closing the string from i; a substitution in it is read.
function dq(i,   c, j) {
  while (i <= Ln) {
    c = substr(body, i, 1)
    if (c == "\\") { if (substr(body, i + 1, 1) != "\n") T[LV] = T[LV] substr(body, i + 1, 1); i += 2; continue }
    if (c == "\"") return i + 1
    if (c == "$" && substr(body, i + 1, 1) == "(") { i = subst(i, 1); continue }
    if (c == "`") { j = nested(i + 1, "`"); addraw(i, j); i = j; continue }
    T[LV] = T[LV] c; i++
  }
  return i
}

# subst(i, keep) -> the index past the `$((…))` or `$(…)` at i, its commands read; keep adds its text to the word.
function subst(i, keep,   j) {
  if (substr(body, i + 2, 1) == "(" && (j = arith_end(i + 1))) subs_in(i + 3, j - 2)
  else j = nested(i + 2, ")")
  if (keep) addraw(i, j)
  return j
}
function addraw(a, b) { T[LV] = T[LV] substr(body, a, b - a); H[LV] = 1 }

# arith_end(p) -> the index past the `))` closing the `((` at p when it is arithmetic, else 0.
function arith_end(p,   d, k, q, c) {
  d = 0; q = 0
  for (k = p; k <= Ln; k++) {
    c = substr(body, k, 1)
    if (c == "(") d++
    else if (c == ")") { if (--d == 1) q = k; if (!d) break }
  }
  return (!d && q == k - 1) ? k + 1 : 0
}

# subs_in(a, b): the substitutions between a and b, in text that runs no command of its own.
function subs_in(a, b,   c) {
  while (a < b && a <= Ln) {
    c = substr(body, a, 1)
    if (c == "\\") a += 2
    else if (c == "`") a = nested(a + 1, "`")
    else if (c == "$" && substr(body, a + 1, 1) == "(") a = subst(a, 0)
    else a++
  }
}

# fname() -> 1 when the `()` at hand ends a function definition's name, which comes off; its body is read as it runs.
function fname(   nm) {
  nm = "^[A-Za-z_][A-Za-z0-9_.:-]*$"
  if (H[LV]) { if (T[LV] !~ nm) return 0; T[LV] = ""; H[LV] = 0; FK[LV] = 0; return 1 }
  if (SN[LV] == 1 && SG[LV] ~ nm) { SG[LV] = ""; SN[LV] = 0; OP[LV] = 1; return 1 }
  return SN[LV] == 0
}

function casetop(m) { CS[LV] = substr(CS[LV], 1, length(CS[LV]) - 1) m }

# word(): the word at hand ends. A redirection's target comes off, a here-string's text is what its segment reads, a
# case's patterns come off, and `case`, `esac` and `function` in a command's place open or close what they name.
function word(   w, top) {
  if (!H[LV]) return
  w = T[LV]; T[LV] = ""; H[LV] = 0
  if (DR[LV]) { DR[LV] = 0; return }
  if (HS[LV]) { HS[LV] = 0; FE[LV] = "<" w; return }
  top = substr(CS[LV], length(CS[LV]))
  if (top == "p") { if (w == "esac") casetop(""); return }
  if (top == "h") { addw(w); if (w == "in" && SN[LV] >= 3) { endseg(); casetop("p") } return }
  if (FK[LV]) { FK[LV] = 0; return }
  if (OP[LV]) {
    if (w == "case") { endseg(); addw(w); CS[LV] = CS[LV] "h"; return }
    if (w == "esac" && top == "c") { endseg(); casetop(""); return }
    if (w == "function") { endseg(); FK[LV] = 1; return }
    if (w !~ /^(\{|!|then|else|elif|do|if|while|until|time)$/) OP[LV] = 0
  }
  addw(w)
}
function addw(w) { gsub(/\n/, GSC, w); SG[LV] = (SN[LV]++ ? SG[LV] US w : w) }

# endseg(): the segment at hand ends; its line prints, or waits for the heredoc bodies it carries.
function endseg(   line, f) {
  if (SN[LV]) {
    line = SG[LV]
    if (FEDOUT) {
      f = (FE[LV] != "" ? FE[LV] : (PP[LV] != "" ? "|" PP[LV] : ""))
      if (f != "") { gsub(/\n/, GSC, f); line = line RSC f }
    }
    LS[LV] = line
    if (HR < HN || OBN) OB[++OBN] = line
    else print line
  }
  SG[LV] = ""; SN[LV] = 0; FE[LV] = ""; PP[LV] = ""; DR[LV] = 0; HS[LV] = 0; OP[LV] = 1; FK[LV] = 0
}

# redir(i) -> the index past a redirection's operator. A descriptor before it comes off, a copy (`>&2`, `<&-`) has
# no target, and the next word is its target, which comes off too; a heredoc's tag is taken here.
function redir(i,   c, j, t, q) {
  if (H[LV] && (T[LV] ~ /^[0-9]+$/ || T[LV] ~ /^\{[A-Za-z_][A-Za-z0-9_]*\}$/)) { T[LV] = ""; H[LV] = 0 }
  else word()
  if (substr(body, i, 3) == "<<<") { HS[LV] = 1; return i + 3 }
  if (substr(body, i, 2) == "<<") {
    i += 2; q = 0; t = ""
    HD[HN + 1] = (substr(body, i, 1) == "-"); if (HD[HN + 1]) i++
    while ((c = substr(body, i, 1)) == " " || c == "\t") i++
    while (i <= Ln) {
      c = substr(body, i, 1)
      if (c == "'" || c == "\"") {
        for (j = i + 1; j <= Ln && substr(body, j, 1) != c; j++) ;
        t = t substr(body, i + 1, j - i - 1); q = 1; i = j + 1; continue
      }
      if (c == "\\") { t = t substr(body, i + 1, 1); q = 1; i += 2; continue }
      if (index(" \t\n;&|<>()", c)) break
      t = t c; i++
    }
    if (t == "" && !q) return i
    HT[++HN] = t; HQ[HN] = q; HB[HN] = ""; FE[LV] = "<" FSC HN FSC
    return i
  }
  if (substr(body, i, 1) == "&") i++
  while ((c = substr(body, i, 1)) == "<" || c == ">" || c == "|") i++
  if (substr(body, i, 1) == "&") {
    i++
    if (substr(body, i, 1) ~ /[0-9-]/) { while (substr(body, i, 1) ~ /[0-9-]/) i++; return i }
  }
  DR[LV] = 1
  return i
}

# bodies(i) -> the index past the heredoc bodies starting at i, each to the line that is exactly its tag (tabs off it
# for `<<-`). The lines waiting on them then print, each carrying the body it reads.
function bodies(i,   k, s, e, t, hit, ls) {
  if (HR >= HN) return i
  while (HR < HN) {
    k = ++HR; s = i; hit = 0
    while (i <= Ln) {
      ls = i
      for (e = i; e <= Ln && substr(body, e, 1) != "\n"; e++) ;
      t = substr(body, i, e - i)
      if (HD[k]) sub(/^\t+/, "", t)
      i = e + 1
      if (t == HT[k]) { hit = 1; break }
    }
    HB[k] = hit ? substr(body, s, ls - s) : substr(body, s)
    if (!HQ[k]) subs_text(HB[k])
    gsub(/\n/, GSC, HB[k])
  }
  flush_out()
  return i
}

# subs_text(s): the substitutions in s, the body of a heredoc whose tag is unquoted.
function subs_text(s,   ob, oln) { ob = body; oln = Ln; body = s; Ln = length(s); subs_in(1, Ln + 1); body = ob; Ln = oln }

# flush_out(): prints the lines that waited on heredoc bodies, each body in its place.
function flush_out(   n, line, out, a, b) {
  for (n = 1; n <= OBN; n++) {
    line = OB[n]; out = ""
    while ((a = index(line, FSC))) {
      b = index(substr(line, a + 1), FSC)
      out = out substr(line, 1, a - 1) HB[substr(line, a + 1, b - 1) + 0]
      line = substr(line, a + b + 1)
    }
    print out line
  }
  OBN = 0
}
GITARGVAWK

# git_argv_segments <command> -> one line per non-empty segment, its argv words US-separated.
git_argv_segments() {
  GIT_ARGV_CMD="$1" awk "$GIT_ARGV_AWK"
}
_git_argv_fed_segments() { GIT_ARGV_FED=1 GIT_ARGV_CMD="$1" awk "$GIT_ARGV_AWK"; }

# _git_argv_skip <segment-line> -> GIT_ARGV_REST, the segment from its real argv[0]; returns 0.
# Openers and command-taking prefixes come off with their options (a value option with its value,
# ssh with its host; find skips to -exec). Also sets GIT_ARGV_ENV_CHDIR (env's last -C directory)
# and GIT_ARGV_ENV_SPLIT (env's -S string), reset each call.
GIT_ARGV_ENV_CHDIR=""
GIT_ARGV_ENV_SPLIT=""
_git_argv_skip() {
  local _line="$1" _oldifs="$IFS" _o _c _v
  GIT_ARGV_ENV_CHDIR=""
  GIT_ARGV_ENV_SPLIT=""

  git_argv_split_on
  # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
  set -- $_line
  git_argv_split_off

  while [ $# -gt 0 ]; do
    # Openers match as typed, like bash; the other arms compare the folded word.
    case "$1" in
      '('|')'|'{'|'}'|'!'|then|else|elif|do|done|fi|if|while|until)
        shift
        continue
        ;;
    esac
    case "$1" in *=*) CMD_WORD_FOLDED="$1" ;; *) cmd_word_fold "$1" ;; esac
    case "$CMD_WORD_FOLDED" in
      command|nohup|exec)
        shift
        ;;
      env|*/env)
        shift
        while [ $# -gt 0 ]; do
          case "$1" in
            --) shift; break ;;
            -) shift ;;
            --chdir=*) GIT_ARGV_ENV_CHDIR="${1#--chdir=}"; shift ;;
            --split-string=*) GIT_ARGV_ENV_SPLIT="${1#--split-string=}"; shift ;;
            --chdir|--split-string|--unset|--argv0)
              _o="$1"; shift
              _v=""
              if [ $# -gt 0 ]; then _v="$1"; shift; fi
              case "$_o" in
                --chdir) GIT_ARGV_ENV_CHDIR="$_v" ;;
                --split-string) GIT_ARGV_ENV_SPLIT="$_v" ;;
              esac
              ;;
            --*) shift ;;
            -*)
              # A short cluster: the first value flag takes the rest of the word, or the next word.
              _o="${1#-}"; shift
              while [ -n "$_o" ]; do
                _c="${_o%"${_o#?}"}"; _o="${_o#?}"
                case "$_c" in
                  u|P|C|S|L|U|a)
                    if [ -n "$_o" ]; then _v="$_o"; _o=""
                    elif [ $# -gt 0 ]; then _v="$1"; shift
                    else _v=""; fi
                    case "$_c" in
                      C) GIT_ARGV_ENV_CHDIR="$_v" ;;
                      S) GIT_ARGV_ENV_SPLIT="$_v" ;;
                    esac
                    ;;
                esac
              done
              ;;
            *) break ;;
          esac
        done
        ;;
      time)
        shift
        if [ "${1:-}" = "-p" ]; then shift; fi
        ;;
      timeout|gtimeout|*/timeout|*/gtimeout)
        # `timeout [-s SIG] [-k DUR] <duration> <command>`: the duration would read as argv[0].
        shift
        while [ $# -gt 0 ]; do
          case "$1" in
            --) shift; break ;;
            -s|-k|--signal|--kill-after) shift; if [ $# -gt 0 ]; then shift; fi ;;
            -*) shift ;;
            *) break ;;
          esac
        done
        case "${1:-}" in
          [0-9]*) shift ;;
        esac
        ;;
      nice)
        shift
        case "${1:-}" in
          -n|--adjustment) shift; if [ $# -gt 0 ]; then shift; fi ;;
          --adjustment=*|-[0-9]*|--[0-9]*) shift ;;
        esac
        ;;
      sudo|doas)
        shift
        while [ $# -gt 0 ]; do
          case "$1" in
            --) shift; break ;;
            -u|-g|-p|-U|-C|-r|-t|-h|-D|-R) shift; if [ $# -gt 0 ]; then shift; fi ;;
            -*) shift ;;
            *) break ;;
          esac
        done
        ;;
      xargs)
        shift
        while [ $# -gt 0 ]; do
          case "$1" in
            --) shift; break ;;
            -I|-i|-n|-L|-P|-s|-E|-a|-d|--replace|--max-args|--max-procs|--max-lines|--arg-file|--delimiter|--eof)
              shift; if [ $# -gt 0 ]; then shift; fi ;;
            -*) shift ;;
            *) break ;;
          esac
        done
        ;;
      ssh)
        shift
        while [ $# -gt 0 ]; do
          case "$1" in
            --) shift; break ;;
            -o|-p|-i|-l|-F|-L|-R|-D|-b|-c|-e|-m|-O|-Q|-S|-W|-w|-J|-E|-B|-I) shift; if [ $# -gt 0 ]; then shift; fi ;;
            -*) shift ;;
            *) break ;;
          esac
        done
        if [ $# -gt 0 ]; then shift; fi   # the host
        ;;
      find|*/find)
        shift
        while [ $# -gt 0 ]; do
          case "$1" in
            -exec|-execdir|-ok|-okdir) shift; break ;;
            *) shift ;;
          esac
        done
        ;;
      *=*)
        case "${1%%=*}" in
          ""|*[!A-Za-z0-9_]*) break ;;
          *) shift ;;
        esac
        ;;
      *) break ;;
    esac
  done

  IFS="$GIT_ARGV_US"
  GIT_ARGV_REST="$*"
  IFS="$_oldifs"
  return 0
}

# cmd_word_fold <word> -> CMD_WORD_FOLDED: a command name lower-cased as macOS's case-blind
# filesystem resolves it (`SUDO` runs sudo). Never folded, since a capitalised one has no effect:
# cd, wait, exec, eval, source, pushd, popd, exit, return and reserved words. Names only.
CMD_WORD_FOLDED=""
cmd_word_fold() {
  CMD_WORD_FOLDED="$1"
  case "$1" in *[ABCDEFGHIJKLMNOPQRSTUVWXYZ]*) ;; *) return 0 ;; esac
  local _w="$1"
  _w="${_w//A/a}"; _w="${_w//B/b}"; _w="${_w//C/c}"; _w="${_w//D/d}"; _w="${_w//E/e}"
  _w="${_w//F/f}"; _w="${_w//G/g}"; _w="${_w//H/h}"; _w="${_w//I/i}"; _w="${_w//J/j}"
  _w="${_w//K/k}"; _w="${_w//L/l}"; _w="${_w//M/m}"; _w="${_w//N/n}"; _w="${_w//O/o}"
  _w="${_w//P/p}"; _w="${_w//Q/q}"; _w="${_w//R/r}"; _w="${_w//S/s}"; _w="${_w//T/t}"
  _w="${_w//U/u}"; _w="${_w//V/v}"; _w="${_w//W/w}"; _w="${_w//X/x}"; _w="${_w//Y/y}"
  _w="${_w//Z/z}"
  case "$_w" in
    cd|pushd|popd|wait|exit|return|exec|eval|source) return 0 ;;
    if|then|else|elif|fi|case|esac|for|select|while|until|do|done|in|function) return 0 ;;
  esac
  CMD_WORD_FOLDED="$_w"
}

# git_argv_is_git <word> -> 0 for git or */git in any case, else 1; the subcommand stays case-exact.
git_argv_is_git() {
  cmd_word_fold "$1"
  case "$CMD_WORD_FOLDED" in
    git|*/git) return 0 ;;
  esac
  return 1
}

# git_argv_parse <segment-line> -> 0 with GIT_SUB and GIT_ARGS (US-separated) when the segment
# runs git, else 1. git's global options come off, a value-taking one with its value.
git_argv_parse() {
  GIT_SUB=""
  GIT_ARGS=""
  local _n=0 _a

  _git_argv_skip "$1"
  git_argv_words || return 1
  set -- "${GIT_ARGV_WORDS[@]}"
  git_argv_is_git "$1" || return 1
  shift

  while [ $# -gt 0 ]; do
    case "$1" in
      -C|-c|--namespace|--git-dir|--work-tree|--exec-path|--config-env|--super-prefix)
        shift
        if [ $# -gt 0 ]; then shift; fi
        ;;
      -*) shift ;;
      *) break ;;
    esac
  done

  [ $# -gt 0 ] || return 1
  GIT_SUB="$1"
  shift
  for _a in "$@"; do
    if [ "$_n" -eq 0 ]; then GIT_ARGS="$_a"; else GIT_ARGS="$GIT_ARGS$GIT_ARGV_US$_a"; fi
    _n=$((_n + 1))
  done
  return 0
}

# git_argv_inner <segment-line> -> GIT_ARGV_INNER, the text the segment runs as commands, 0: what `sh -c`, `eval`
# and `env -S` run, and what a shell with no script reads on its input. 2 sets `<program> US <text>`, a program the
# segment runs that this reader does not read: an interpreter's, or a shell's input it cannot see. 1 else. A line's
# fed part is cut only when it has one: bash 3.2 cuts a long line's pattern in quadratic time.
GIT_ARGV_INNER=""
git_argv_inner() {
  local _b _out="" _n=0 _w _fed="" _seg="$1"
  GIT_ARGV_INNER=""
  case "$1" in *"$GIT_ARGV_RS"*) _seg="${1%%"$GIT_ARGV_RS"*}"; _fed="${1#*"$GIT_ARGV_RS"}" ;; esac
  _git_argv_skip "$_seg"
  # A `;` in an env -S string is read as a separator: it can only find more commands.
  if [ -n "$GIT_ARGV_ENV_SPLIT" ]; then
    _out="$GIT_ARGV_ENV_SPLIT"
    [ -z "$GIT_ARGV_REST" ] || _out="$_out ${GIT_ARGV_REST//"$GIT_ARGV_US"/ }"
    GIT_ARGV_INNER="$_out"
    return 0
  fi
  git_argv_words || return 1
  set -- "${GIT_ARGV_WORDS[@]}"
  cmd_word_fold "${1##*/}"
  _b="$CMD_WORD_FOLDED"
  case "$_b" in
    sh|bash|zsh|dash|ksh|ash)
      shift
      while [ $# -gt 0 ]; do
        case "$1" in
          -c|-[!-]*c)
            shift
            [ $# -gt 0 ] || return 1
            GIT_ARGV_INNER="$1"
            return 0
            ;;
          -*) shift ;;
          *) return 1 ;;
        esac
      done
      _git_argv_fed "$_fed"
      case $? in
        0) GIT_ARGV_INNER="$GIT_ARGV_FED_TEXT"; return 0 ;;
        1) GIT_ARGV_INNER="$_b$GIT_ARGV_US$GIT_ARGV_FED_TEXT"; return 2 ;;
      esac
      return 1
      ;;
    eval)
      shift
      [ $# -gt 0 ] || return 1
      for _w in "$@"; do
        if [ "$_n" -eq 0 ]; then _out="$_w"; else _out="$_out $_w"; fi
        _n=$((_n + 1))
      done
      GIT_ARGV_INNER="$_out"
      return 0
      ;;
    python|python[0-9]*|node|nodejs|perl|ruby|php|osascript|deno|bun|lua|rscript|tclsh|pwsh)
      shift
      while [ $# -gt 0 ]; do
        case "$1" in
          -c|-e|-E|-r|-p|--eval|--print|-[!-]*[ce]) GIT_ARGV_INNER="$_b$GIT_ARGV_US${2:-}"; return 2 ;;
          -m) return 1 ;;
          -) break ;;
          -*) shift ;;
          *) return 1 ;;
        esac
      done
      _git_argv_fed "$_fed"
      [ $? = 2 ] && return 1
      GIT_ARGV_INNER="$_b$GIT_ARGV_US$GIT_ARGV_FED_TEXT"
      return 2
      ;;
  esac
  return 1
}

# _git_argv_fed <a line's fed part> -> GIT_ARGV_FED_TEXT, what a segment reads on its input: 0 known (a here-string
# or heredoc, the words echo or printf print, what cat passes on); 1 unknown, the text the words of the program
# piping into it; 2 nothing fed. A newline in the text is GS.
GIT_ARGV_FED_TEXT=""
_git_argv_fed() {
  local _up="${1#?}" _upfed="" _o="$IFS"
  GIT_ARGV_FED_TEXT=""
  case "${1:-}" in
    "<"*) GIT_ARGV_FED_TEXT="$_up"; return 0 ;;
    "|"*) ;;
    *) return 2 ;;
  esac
  case "$_up" in *"$GIT_ARGV_RS"*) _upfed="${_up#*"$GIT_ARGV_RS"}"; _up="${_up%%"$GIT_ARGV_RS"*}" ;; esac
  _git_argv_skip "$_up"
  git_argv_words || return 2
  set -- "${GIT_ARGV_WORDS[@]}"
  cmd_word_fold "${1##*/}"
  case "$CMD_WORD_FOLDED" in
    echo)
      shift
      while [ $# -gt 0 ]; do case "$1" in -n|-e|-E|-ne|-en) shift ;; *) break ;; esac; done
      IFS=' '; GIT_ARGV_FED_TEXT="$*"; IFS="$_o"
      return 0 ;;
    printf)
      shift
      [ "${1:-}" != -v ] || shift 2
      IFS=$'\035'; GIT_ARGV_FED_TEXT="$*"; IFS="$_o"
      return 0 ;;
    cat)
      if [ $# -eq 1 ] || { [ $# -eq 2 ] && [ "$2" = - ]; }; then _git_argv_fed "$_upfed"; return; fi ;;
  esac
  GIT_ARGV_FED_TEXT="${_up//"$GIT_ARGV_US"/ }"
  return 1
}

# git_argv_expand <command> -> its segments plus those of text a shell is handed, to depth 2. A line opening with RS
# (\036) is a program's text this reader did not read, `RS<program> US <text>`: an interpreter's program, a shell's
# input it cannot see, or text past the depth.
git_argv_expand() {
  _git_argv_expand_at "$1" 0
}

_git_argv_expand_at() {
  local _cmd="$1" _depth="$2" _line _inner _rc
  while IFS= read -r _line; do
    [ -n "$_line" ] || continue
    case "$_line" in *"$GIT_ARGV_RS"*) printf '%s\n' "${_line%%"$GIT_ARGV_RS"*}" ;; *) printf '%s\n' "$_line" ;; esac
    git_argv_inner "$_line"
    _rc=$?; _inner="$GIT_ARGV_INNER"
    case "$_rc" in
      0)
        [ -n "$_inner" ] || continue
        if [ "$_depth" -lt 2 ]; then _git_argv_expand_at "$_inner" $((_depth + 1))
        else printf '%s%s%s%s\n' "$GIT_ARGV_RS" "${_line%%"$GIT_ARGV_US"*}" "$GIT_ARGV_US" "$_inner"; fi ;;
      2) printf '%s%s\n' "$GIT_ARGV_RS" "$_inner" ;;
    esac
  done <<< "$(_git_argv_fed_segments "$_cmd")"
  return 0
}

# git_argv_has_sub <command> <sub> -> 0 if a segment runs `git <sub>`, GIT_SUB/GIT_ARGS from it.
git_argv_has_sub() {
  local _cmd="$1" _want="$2" _line
  while IFS= read -r _line; do
    [ -n "$_line" ] || continue
    git_argv_parse "$_line" || continue
    if [ "$GIT_SUB" = "$_want" ]; then return 0; fi
  done <<< "$(git_argv_expand "$_cmd")"
  return 1
}

# git_argv_has_any_sub <command> <subs, space-separated> -> as git_argv_has_sub, for any whole verb.
git_argv_has_any_sub() {
  local _cmd="$1" _want=" $2 " _line
  while IFS= read -r _line; do
    [ -n "$_line" ] || continue
    git_argv_parse "$_line" || continue
    case "$_want" in
      *" $GIT_SUB "*) return 0 ;;
    esac
  done <<< "$(git_argv_expand "$_cmd")"
  return 1
}

# git_push_targets: reads GIT_ARGS of a `push` segment and sets
#   GIT_DESTS   the branch names this push writes to, US-separated
#   GIT_FORCE   1 if the push is a force in any spelling, else 0
# Every non-option word is a candidate, the remote included. A refspec drops a leading `+` (a
# force), takes the part after its last colon (else the source), then the ref-namespace prefixes.
git_push_targets() {
  GIT_DESTS=""
  GIT_FORCE=0
  local _n=0 _w _d _src

  git_argv_split_on
  # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
  set -- $GIT_ARGS
  git_argv_split_off

  while [ $# -gt 0 ]; do
    _w="$1"
    shift
    case "$_w" in
      "") continue ;;
      -f|--force|--force-with-lease|--force-with-lease=*|--force-if-includes)
        GIT_FORCE=1
        continue
        ;;
      --repo|-o|--push-option|--receive-pack|--exec)
        if [ $# -gt 0 ]; then shift; fi
        continue
        ;;
      -*) continue ;;
    esac
    case "$_w" in
      +*) GIT_FORCE=1; _w="${_w#+}" ;;
    esac
    case "$_w" in
      *:*)
        _src="${_w%%:*}"
        _d="${_w##*:}"
        [ -n "$_d" ] || _d="$_src"
        ;;
      *) _d="$_w" ;;
    esac
    _d="${_d#refs/heads/}"
    _d="${_d#refs/remotes/}"
    _d="${_d#heads/}"
    if [ "$_n" -eq 0 ]; then GIT_DESTS="$_d"; else GIT_DESTS="$GIT_DESTS$GIT_ARGV_US$_d"; fi
    _n=$((_n + 1))
  done
}

# git_commit_stage <command> -> one line per act that stages for the call's commits, in git's
# order: the words after `git`, US-joined, led by the segment's `-C <dir>` pairs. A commit's `-a`
# is `add -u`, its paths an `add` of them; an interactive commit stages nothing here.
git_commit_stage() {
  local _line _out="" _pend="" _c _w _all _x _pf _paths _u="$GIT_ARGV_US"
  while IFS= read -r _line; do
    [ -n "$_line" ] || continue
    git_argv_parse "$_line" || continue
    case "$GIT_SUB" in add|stage|commit) ;; *) continue ;; esac
    _git_argv_skip "$_line"
    git_argv_split_on
    # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
    set -- $GIT_ARGV_REST
    git_argv_split_off
    shift; _c=""
    while [ $# -gt 0 ]; do
      case "$1" in
        -C) _c="$_c-C$_u${2-}$_u"; shift; [ $# -eq 0 ] || shift ;;
        -c|--namespace|--git-dir|--work-tree|--exec-path|--config-env|--super-prefix) shift; [ $# -eq 0 ] || shift ;;
        -*) shift ;;
        *) break ;;
      esac
    done
    if [ "$GIT_SUB" != commit ]; then _pend="$_pend${_c}add${GIT_ARGS:+$_u$GIT_ARGS}"$'\n'; continue; fi
    git_argv_split_on
    # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
    set -- $GIT_ARGS
    git_argv_split_off
    _all=0; _x=0; _pf=""; _paths=""
    while [ $# -gt 0 ]; do
      _w="$1"; shift
      case "$_w" in
        --) for _w in "$@"; do _paths="$_paths$_u$_w"; done; break ;;
        --all) _all=1 ;;
        --patch|--interactive) _x=1 ;;
        --pathspec-from-file) _pf="$_pf$_u$_w$_u${1-}"; [ $# -eq 0 ] || shift ;;
        --pathspec-from-file=*|--pathspec-file-nul) _pf="$_pf$_u$_w" ;;
        --message|--file|--reuse-message|--reedit-message|--fixup|--squash|--author|--date|--template|--cleanup|--trailer)
          [ $# -eq 0 ] || shift ;;
        --*) ;;
        -?*)
          _w="${_w#-}"
          while [ -n "$_w" ]; do
            case "$_w" in
              a*) _all=1 ;;
              p*) _x=1 ;;
              [mFCct]*) [ -n "${_w#?}" ] || { [ $# -eq 0 ] || shift; }; break ;;
              [uS]*) break ;;
            esac
            _w="${_w#?}"
          done ;;
        *) _paths="$_paths$_u$_w" ;;
      esac
    done
    if [ "$_x" -eq 0 ] && [ "$_all" -eq 1 ] && [ -z "$_pf$_paths" ]; then
      _pend="$_pend${_c}add${_u}-u"$'\n'
    elif [ "$_x" -eq 0 ] && [ "$_all" -eq 0 ] && [ -n "$_pf$_paths" ]; then
      _pend="$_pend${_c}add$_pf${_paths:+$_u--$_paths}"$'\n'
    fi
    _out="$_out$_pend"; _pend=""
  done <<< "$(git_argv_expand "$1")"
  printf '%s' "$_out"
}

# git_branch_protected <branch name> -> 0 for `main` or `master`, whole name; 1 otherwise.
git_branch_protected() {
  case "${1:-}" in
    main|master) return 0 ;;
  esac
  return 1
}
