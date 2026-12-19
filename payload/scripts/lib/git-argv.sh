# git-argv.sh — read a Bash command line as the shell splits it, for every wall that asks whether
# a command runs `git <something>`. Heredoc bodies come off first; the rest splits into segments at
# the operators outside quotes, one argv each; prefixes before argv[0] come off (_git_argv_skip);
# runner strings are re-read (git_argv_expand). Quotes are honoured, never deleted, and a command
# is classed by argv position, never by substring. A wall that cannot load this file refuses.
# Bash 3.2: token lists travel as US-separated (\037) strings.

if [ -n "${GIT_ARGV_LIB_LOADED:-}" ]; then
  return 0 2>/dev/null || true
fi
GIT_ARGV_LIB_LOADED=1

GIT_ARGV_US=$'\037'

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

# The scanner: one awk process per command, in a quoted heredoc so apostrophes are safe.
GIT_ARGV_AWK=""
IFS= read -r -d '' GIT_ARGV_AWK <<'GITARGVAWK' || true
BEGIN {
  US = sprintf("%c", 31)
  cmd = ENVIRON["GIT_ARGV_CMD"]
  gsub(US, " ", cmd)
  gsub(/\r/, "", cmd)

  # ---- 1. remove heredoc bodies -------------------------------------------
  # A body is everything after a `<<TAG` line up to the line that is exactly
  # TAG (leading whitespace tolerated, which also covers `<<-`). Several
  # heredocs may open on one line; they close in the order they opened, so the
  # tags are a queue.
  n = split(cmd, L, "\n")
  body = ""
  qn = 0
  qi = 0
  for (i = 1; i <= n; i++) {
    line = L[i]
    if (qi < qn) {
      t = line
      sub(/^[ \t]+/, "", t)
      sub(/[ \t]+$/, "", t)
      if (t == TAG[qi + 1]) {
        qi++
        if (qi >= qn) { qn = 0; qi = 0 }
      }
      continue
    }
    s = strip_heredoc_openers(line)
    body = body s "\n"
  }

  # ---- 2. segments and argv words -----------------------------------------
  tok = ""
  have = 0
  seg = ""
  segn = 0
  gdepth = 0
  Ln = length(body)
  i = 1
  while (i <= Ln) {
    c = substr(body, i, 1)

    if (c == "\\") {
      nx = substr(body, i + 1, 1)
      if (nx == "" || nx == "\n") { i += 2; continue }
      tok = tok nx
      have = 1
      i += 2
      continue
    }

    if (c == "'") {
      j = index(substr(body, i + 1), "'")
      if (j == 0) { tok = tok substr(body, i + 1); have = 1; break }
      tok = tok substr(body, i + 1, j - 1)
      have = 1
      i = i + j + 1
      continue
    }

    if (c == "\"") {
      i++
      while (i <= Ln) {
        c2 = substr(body, i, 1)
        if (c2 == "\\") {
          n2 = substr(body, i + 1, 1)
          if (n2 == "\n") { i += 2; continue }
          tok = tok n2
          i += 2
          continue
        }
        if (c2 == "\"") { i++; break }
        tok = tok c2
        i++
      }
      have = 1
      continue
    }

    # A redirection is no word of the segment: its operator, a file descriptor
    # before it and its target come off (`git push origin main 2>&1 >log` yields
    # `main`). A process substitution, `<(` or `>(`, stays a word as it was.
    nx = substr(body, i + 1, 1)
    if ((c == "<" || c == ">" || (c == "&" && nx == ">")) && nx != "(") {
      if (have && tok ~ /^[0-9]+$/) { tok = ""; have = 0 }
      else if (have) { seg = flush_tok(seg, tok, segn); segn++; tok = ""; have = 0 }
      i = redir_end(i)
      continue
    }

    # Word separators.
    if (c == " " || c == "\t" || c == "<" || c == ">") {
      if (have) { seg = flush_tok(seg, tok, segn); segn++; tok = ""; have = 0 }
      i++
      continue
    }

    # Segment boundaries.
    if (c == "\n" || c == ";" || c == "&" || c == "|") {
      if (have) { seg = flush_tok(seg, tok, segn); segn++; tok = ""; have = 0 }
      if (segn) { print seg }
      seg = ""
      segn = 0
      i++
      continue
    }

    # GROUPING PARENTHESES are boundaries too (R-12). `(git push origin main)`
    # is a subshell whose first word is `git`, and bash needs no space after
    # the paren — so unless the paren ends a segment here, the token reads
    # `(git` and no wall recognises it. A `(` preceded by `$`, `<` or `>` is
    # NOT grouping: it opens a command substitution or a process substitution,
    # which stay out of scope, so their closing `)` (depth 0) stays a
    # character and `$(git push origin main)` keeps reading as one word.
    if (c == "(" && !have) {
      pv = (i > 1 ? substr(body, i - 1, 1) : "")
      if (pv != "$" && pv != "<" && pv != ">") {
        if (segn) { print seg }
        seg = ""; segn = 0; gdepth++
        i++
        continue
      }
    }
    if (c == ")" && gdepth > 0) {
      if (have) { seg = flush_tok(seg, tok, segn); segn++; tok = ""; have = 0 }
      if (segn) { print seg }
      seg = ""; segn = 0; gdepth--
      i++
      continue
    }

    tok = tok c
    have = 1
    i++
  }
  if (have) { seg = flush_tok(seg, tok, segn); segn++ }
  if (segn) { print seg }
  exit 0
}

# Finds every heredoc opener on ONE line, appends its tag to the TAG queue, and
# returns the line with the openers removed — so the tag never survives as a
# phantom argv word (`cat <<NOTE` is `cat`).
#
# Quote state matters: `echo "see <<EOF for the format"` holds text, not an opener, and a phantom body would swallow
# every line after it. This reads as cmd-class.sh:heredoc_tag does, kept apart so no wall gains a load path; it
# collects EVERY opener on the line, since heredocs close in the order they opened.
#
# A here-STRING (<<<) has no body. It becomes whitespace so its third angle
# bracket cannot look like a tag introducer; the operand stays a word.
function strip_heredoc_openers(s,   i, L, c, q, j, t, ch, out) {
  L = length(s)
  q = ""
  out = ""
  i = 1
  while (i <= L) {
    c = substr(s, i, 1)
    if (q != "") {
      out = out c
      if (c == q) { q = "" }
      else if (c == "\\" && q == "\"") { i++; out = out substr(s, i, 1) }
      i++
      continue
    }
    if (c == "'" || c == "\"") { q = c; out = out c; i++; continue }
    if (c == "\\") { out = out c; i++; out = out substr(s, i, 1); i++; continue }
    if (c == "<" && substr(s, i + 1, 1) == "<") {
      if (substr(s, i + 2, 1) == "<") { out = out "   "; i += 3; continue }
      j = i + 2
      if (substr(s, j, 1) == "-") j++
      while (substr(s, j, 1) == " " || substr(s, j, 1) == "\t") j++
      ch = substr(s, j, 1)
      if (ch == "'" || ch == "\"") j++
      t = ""
      while (j <= L) {
        c = substr(s, j, 1)
        if (c ~ /[A-Za-z0-9_]/) { t = t c; j++ } else break
      }
      if (t != "") {
        if ((ch == "'" || ch == "\"") && substr(s, j, 1) == ch) j++
        qn++
        TAG[qn] = t
        out = out " "
        i = j
        continue
      }
      out = out "<"
      i++
      continue
    }
    out = out c
    i++
  }
  return out
}

# redir_end(i): the index after the redirection that starts at i, past its target word
# (quotes, backslashes and a substitution's parentheses kept whole), or past `&n` and `&-`
# of a descriptor copy, which has none.
function redir_end(i,   c, j, d) {
  if (substr(body, i, 1) == "&") i++
  while ((c = substr(body, i, 1)) == "<" || c == ">" || c == "|") i++
  if (substr(body, i, 1) == "&") {
    i++
    if (substr(body, i, 1) ~ /[0-9-]/) {
      while (substr(body, i, 1) ~ /[0-9-]/) i++
      return i
    }
  }
  while ((c = substr(body, i, 1)) == " " || c == "\t") i++
  d = 0
  while (i <= Ln) {
    c = substr(body, i, 1)
    if (c == "\\") { i += 2; continue }
    if (c == "'") { j = index(substr(body, i + 1), "'"); i = (j ? i + j + 1 : Ln + 1); continue }
    if (c == "\"") {
      for (i++; i <= Ln && substr(body, i, 1) != "\""; i += (substr(body, i, 1) == "\\" ? 2 : 1)) ;
      i++
      continue
    }
    if (c == "(") d++
    else if (c == ")") { if (d == 0) break; d-- }
    else if (d == 0 && (c == " " || c == "\t" || c == "\n" || c == ";" || c == "&" || c == "|" || c == "<" || c == ">")) break
    i++
  }
  return i
}

# Appends one token to the accumulating segment. A token can carry a newline
# (it came out of a quoted span); the output format is one segment per line, so
# fold it to a space.
function flush_tok(acc, t, count,   US2) {
  US2 = sprintf("%c", 31)
  gsub(/\n/, " ", t)
  if (count == 0) { return t }
  return acc US2 t
}
GITARGVAWK

# git_argv_segments <command> -> one line per non-empty segment, its argv words US-separated.
git_argv_segments() {
  GIT_ARGV_CMD="$1" awk "$GIT_ARGV_AWK"
}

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

# git_argv_inner <segment-line> -> prints the string a `sh -c`, `eval` or `env -S` segment runs, 0;
# else 1.
git_argv_inner() {
  local _b _out="" _n=0 _w

  _git_argv_skip "$1"
  # A `;` in an env -S string is read as a separator: it can only find more commands.
  if [ -n "$GIT_ARGV_ENV_SPLIT" ]; then
    _out="$GIT_ARGV_ENV_SPLIT"
    [ -z "$GIT_ARGV_REST" ] || _out="$_out ${GIT_ARGV_REST//"$GIT_ARGV_US"/ }"
    printf '%s' "$_out"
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
            printf '%s' "$1"
            return 0
            ;;
          -*) shift ;;
          *) return 1 ;;
        esac
      done
      return 1
      ;;
    eval)
      shift
      [ $# -gt 0 ] || return 1
      for _w in "$@"; do
        if [ "$_n" -eq 0 ]; then _out="$_w"; else _out="$_out $_w"; fi
        _n=$((_n + 1))
      done
      printf '%s' "$_out"
      return 0
      ;;
  esac
  return 1
}

# git_argv_expand <command> -> its segments plus those of runner strings inside, to depth 2.
git_argv_expand() {
  _git_argv_expand_at "$1" 0
}

_git_argv_expand_at() {
  local _cmd="$1" _depth="$2" _line _inner
  while IFS= read -r _line; do
    [ -n "$_line" ] || continue
    printf '%s\n' "$_line"
    if [ "$_depth" -lt 2 ]; then
      _inner="$(git_argv_inner "$_line")" || continue
      [ -n "$_inner" ] || continue
      _git_argv_expand_at "$_inner" $((_depth + 1))
    fi
  done <<< "$(git_argv_segments "$_cmd")"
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
