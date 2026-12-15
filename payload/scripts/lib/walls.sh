#!/bin/bash
# payload/scripts/lib/walls.sh — the PreToolUse Bash walls, folded by lib/fold.sh in the order hooks/bash-walls.sh
# gives. A wall never renders or exits: it stages with fold_block and returns 2, with fold_advise or fold_context
# and returns 1, or returns 0. The walls share one shell: values are local, options restored.
# Membership tests read a here-string, never a pipe into grep -q: under pipefail an early-quitting grep can SIGPIPE
# its producer, and 141 reads a match as failure. Bash 3.2; sourced, silent.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
# [WALL: tests/farm-out-reminder.test.sh]
# [WALL: tests/background-suite-guard.test.sh]

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
# time.sh is a soft source: a copy of this file read away from its directory still loads without it.
bionic_need time.sh _time_epoch || :

# The libraries each wall wants; the carrier wants the union of the two fail-closed walls only, and an advisory
# wall sources its own (wall_libs). lib/checks.sh reads these names for doctor (- written _).
BIONIC_WALL_LIBS_protect_main="context.sh git-argv.sh refuse.sh root.sh run.sh session.sh"
BIONIC_WALL_LIBS_protect_database="context.sh refuse.sh root.sh run.sh session.sh"
BIONIC_WALL_LIBS_canonical_sdlc_evidence_gate="context.sh git-argv.sh refuse.sh root.sh run.sh session.sh units.sh"
BIONIC_WALL_LIBS_farm_out_reminder="cmd-class.sh context.sh refuse.sh root.sh run.sh session.sh"
BIONIC_WALL_LIBS_background_suite_guard="cmd-class.sh context.sh refuse.sh root.sh run.sh session.sh"

BIONIC_WALL_CARRIER="bash-walls"

# An advisory wall sources its own libraries. Each file is sourced once per process; a missing one is named
# once per wall that wanted it, under that wall name.
_bionic_wall_sourced=" "
wall_libs() {  # <wall name> <basename>… -> 0 all sourced · 1 one named, caller returns 0
  local who="$1"; shift
  local f
  for f in "$@"; do
    [ -r "$BIONIC_LIB/$f" ] && continue
    echo "$who: library $f not found at ${BIONIC_LIB_CANDS:-(no candidate)} — hook stepping aside; run /bionic:doctor" >&2
    return 1
  done
  for f in "$@"; do
    case "$_bionic_wall_sourced" in *" $f "*) continue ;; esac
    # shellcheck source=/dev/null
    . "$BIONIC_LIB/$f" || return 1
    _bionic_wall_sourced="${_bionic_wall_sourced}${f} "
  done
  return 0
}

# _WALL_FLAT is the text with every run of [[:space:]] one space, ends trimmed, globbing off while it splits. A
# leading CR, VT or FF splits an empty first word, whose space sed removes.
_WALL_FLAT=""
_wall_flatten() {  # <text> -> sets _WALL_FLAT
  local _glob=0 IFS=$' \t\n\r\v\f'
  local -a _ws
  case $- in *f*) _glob=1 ;; esac
  set -f
  _ws=($1)
  [ "$_glob" = 1 ] || set +f
  IFS=' '
  _WALL_FLAT="${_ws[*]-}"
  case "$_WALL_FLAT" in ' '*) _WALL_FLAT=$(printf '%s' "$_WALL_FLAT" | LC_ALL=C sed 's/^ *//') ;; esac
}

# _WALL_STRIPPED is the text with backslash-newline pairs, backslashes and quotes removed, in one awk pass
# (${v//x/} is quadratic on bash 3.2), which also sets _WALL_SCREEN_T2. Cached on the text.
_WALL_SCREEN_SET=0; _WALL_SCREEN_KEY=""; _WALL_STRIPPED=""; _WALL_SCREEN_T2=""
_wall_screen() {  # <command text> -> sets _WALL_STRIPPED and _WALL_SCREEN_T2
  if [ "$_WALL_SCREEN_SET" = 1 ] && [ "$1" = "$_WALL_SCREEN_KEY" ]; then return 0; fi
  local _o LC_ALL=C
  case "$1" in
    *[\\\'\"]*)
      _o=$(printf '%s' "$1" | LC_ALL=C awk '
        { e = (substr($0, length($0)) == "\\")
          gsub(/[\\\047"]/, "")
          if (!t) { l = p tolower($0); t = (index(l, "git") || index(l, "docker") || index(l, "npx") || index(l, "uvx")); p = (e ? l : "") }
          L[NR] = $0 (e ? "" : "\n") }
        END { printf "%d", t; for (i = 1; i <= NR; i++) printf "%s", L[i] }')
      case "$_o" in 1*) _WALL_SCREEN_T2=1 ;; *) _WALL_SCREEN_T2=0 ;; esac
      _WALL_STRIPPED="${_o#?}" ;;
    *) _WALL_STRIPPED="$1"; _WALL_SCREEN_T2="" ;;
  esac
  _WALL_SCREEN_KEY="$1"; _WALL_SCREEN_SET=1
}

# _wall_mentions_git: 1 when lib/git-argv.sh cannot find git as argv[0]. A screen: git surviving the removal of
# quotes, backslashes and backslash-newlines, in any case, is a maybe.
_wall_mentions_git() {  # <command text> -> 0 maybe · 1 provably not
  case "$1" in *git*) return 0 ;; esac
  local LC_ALL=C
  _wall_screen "$1"
  case "$_WALL_STRIPPED" in *[Gg][Ii][Tt]*) return 0 ;; esac
  return 1
}

# _wall_class_read: the cmd_class reading of the whole text, kept for the last text read; never a segment.
_WALL_CLASS_READ=0; _WALL_CLASS_TEXT=""; _WALL_CLASS_LINES=""; _WALL_CLASS=""
_wall_class_read() {  # <whole command text> -> sets _WALL_CLASS_LINES and _WALL_CLASS
  [ "$_WALL_CLASS_READ" = 1 ] && [ "$_WALL_CLASS_TEXT" = "$1" ] && return 0
  _WALL_CLASS_LINES="$(cmd_class_lines "$1")"
  _WALL_CLASS_TEXT="$1"; _WALL_CLASS_READ=1
  cmd_class_pick "$_WALL_CLASS_LINES"; _WALL_CLASS="$CMD_CLASS_PICKED"
}

# _wall_cmd_fill sets _WALL_SAFE_FLAT (heredoc-free, squeezed), _WALL_HEAD (the tier-2 head, empty when it cannot
# start with git, docker, npx or uvx), _WALL_CHAIN_COUNT and _WALL_CHAIN_CLASS (when the text holds &&).
_wall_tier2_any_case() {
  case "$_WALL_SCREEN_T2" in 1) return 0 ;; 0) return 1 ;; esac
  local LC_ALL=C
  case "$_WALL_STRIPPED" in
    *[Gg][Ii][Tt]*|*[Dd][Oo][Cc][Kk][Ee][Rr]*|*[Nn][Pp][Xx]*|*[Uu][Vv][Xx]*) return 0 ;;
  esac
  return 1
}

_WALL_SAFE_FLAT=""; _WALL_HEAD=""; _WALL_CHAIN_COUNT=0; _WALL_CHAIN_CLASS=""
_wall_cmd_fill() {  # <raw command text> -> sets the four values above
  local _cls _seg

  case "$1" in
    *'<<'*) _wall_flatten "$(cmd_strip_heredocs "$1")" ;;
    *)      _wall_flatten "$1" ;;
  esac
  _WALL_SAFE_FLAT="$_WALL_FLAT"

  #   The screen reads the strip of the raw command, a superset of the flat form: a word only in a heredoc costs
  #   one head reduction, and the head cannot start with it.
  _wall_screen "$1"
  case "$_WALL_STRIPPED" in
    *git*|*docker*|*npx*|*uvx*) _WALL_HEAD=$(cmd_unwrap_head "$_WALL_SAFE_FLAT") ;;
    *) _WALL_HEAD=""
       if _wall_tier2_any_case; then _WALL_HEAD=$(cmd_unwrap_head "$_WALL_SAFE_FLAT"); fi ;;
  esac

  _WALL_CHAIN_COUNT=0; _WALL_CHAIN_CLASS=""
  case "$_WALL_SAFE_FLAT" in
    *"&&"*)
      _wall_class_read "$_WALL_SAFE_FLAT"
      while IFS=$'\t' read -r _cls _seg; do
        [ -n "$_seg" ] || continue
        _WALL_CHAIN_COUNT=$(( _WALL_CHAIN_COUNT + 1 ))
        [ -n "$_WALL_CHAIN_CLASS" ] || [ "$_cls" = none ] || _WALL_CHAIN_CLASS="$_cls"
      done <<EOF
$_WALL_CLASS_LINES
EOF
      ;;
  esac
}

wall_seal_home() {  # <event> -> 0 nothing · 2 block
  [ -n "$BIONIC_SEAL_HIT" ] || return 0
  write_gate_say seal-home "" "" command "$BIONIC_SEAL_HIT" "$BIONIC_SEAL_HOME"
  fold_block exit2 write "$WG_FACT" "$WG_FIX" "$WG_DETAIL"
  return 2
}

# wall_protect_main: a push to main or master, or any push from them, is the user to make. Read by
# lib/git-argv.sh. Fail-closed on a missing library, by the compound.
wall_protect_main() {  # <event> -> 0 nothing · 2 block

# Engagement: an unengaged session gets nothing, asked once in hooks/bash-walls.sh. A missing library still
# refuses a push in any session.

# A segment is a push only when git is argv[0] and push is the subcommand; git_argv_expand adds the segments
# of sh -c and eval strings.
local IS_PUSH=0 segment rest dest CURRENT_BRANCH _why _tree _EG_CWD _EG_CWD_SRC _EG_MOVING

_wall_mentions_git "$COMMAND" || return 0

while IFS= read -r segment; do
  [ -n "$segment" ] || continue
  git_argv_parse "$segment" || continue
  [ "$GIT_SUB" = "push" ] || continue
  IS_PUSH=1
  git_push_targets

  #   Each destination is asked of git_branch_protected, the one place main and master are named.
  rest="$GIT_DESTS"
  while [ -n "$rest" ]; do
    dest="${rest%%"$GIT_ARGV_US"*}"
    if [ "$dest" = "$rest" ]; then rest=""; else rest="${rest#*"$GIT_ARGV_US"}"; fi
    [ -n "$dest" ] || continue
    if git_branch_protected "$dest"; then
      fold_block exit2 push "main is a protected branch here" "push from your own terminal" \
        "A push to main is the user's own act, never Claude's. The destination this segment resolved to is \"$dest\"."
      return 2
    fi
  done

  # Block 2: force pushes (always dangerous)
  if [ "$GIT_FORCE" -eq 1 ]; then
    fold_block exit2 push "this is a force push" "push from your own terminal" \
      "A force push rewrites published history and has no undo from here. Run it from your own terminal if you mean it."
    return 2
  fi
done <<< "$(git_argv_expand "$COMMAND")"

if [ "$IS_PUSH" -eq 0 ]; then
  return 0
fi

# Block 3: a push from a tree on main or master, the tree as _eg_git_cwd places it; an unsure place is refused.
_eg_git_cwd push
_tree="${_EG_CWD:-${BIONIC_CWD:-$PWD}}"; _why=""
if [ "$_EG_CWD_SRC" = moving ] || [ ! -d "$_tree" ]; then _why="where this push runs is unsure"
else CURRENT_BRANCH=$(git -C "$_tree" symbolic-ref --short HEAD 2>/dev/null) && git_branch_protected "$CURRENT_BRANCH" \
  && _why="this push runs on a protected branch"; fi
[ -z "$_why" ] || { fold_block exit2 push "$_why" "git -C <tree> push origin <branch>" \
  "The push runs in \"${_EG_MOVING:-$_tree}\"${CURRENT_BRANCH:+, on $CURRENT_BRANCH}. Push from a tree on its own branch: git -C <tree> push origin <branch>, or by hand from your own terminal."
  return 2; }

return 0
}

# wall_protect_database: DROP, TRUNCATE, DELETE without WHERE, ALTER TABLE ... DROP and
# destructive MongoDB calls through a database client. Fails open on a missing library.
wall_protect_database() {  # <event> -> 0 nothing · 2 block
  [ -n "$COMMAND" ] || return 0

# Engagement: as wall_protect_main.

# CMD_UPPER is made only once a raw-text test says a client or SQL verb is there.
local CMD_UPPER="" stmt stmt_upper _db_maybe

# Is a database client named? The case is a builtin superset of the grep below, which keeps the word rule.
case "$COMMAND" in
  *[Pp][Ss][Qq][Ll]*|*[Mm][Yy][Ss][Qq][Ll]*|*[Ss][Qq][Ll][Ii][Tt][Ee]3*|\
  *[Mm][Oo][Nn][Gg][Oo]*|*[Cc][Ll][Ii][Cc][Kk][Hh][Oo][Uu][Ss][Ee]-[Cc][Ll][Ii][Ee][Nn][Tt]*|\
  *[Cc][Qq][Ll][Ss][Hh]*|*[Cc][Oo][Cc][Kk][Rr][Oo][Aa][Cc][Hh]\ [Ss][Qq][Ll]*|\
  *[Pp][Gg]_*|*[Mm][Aa][Rr][Ii][Aa][Dd][Bb]*) _db_maybe=1 ;;
  *) _db_maybe=0 ;;
esac
if [ "$_db_maybe" = 1 ] && grep -qEi '(psql|mysql|sqlite3|mongosh|mongo |clickhouse-client|cqlsh|cockroach sql|pg_|mariadb)\b' <<< "$COMMAND"; then
  CMD_UPPER=$(echo "$COMMAND" | tr '[:lower:]' '[:upper:]')

  # DROP TABLE / DATABASE / SCHEMA / INDEX / COLLECTION / VIEW / FUNCTION / TRIGGER / PROCEDURE / SEQUENCE / TYPE
  if grep -qE 'DROP\s+(TABLE|DATABASE|SCHEMA|INDEX|COLLECTION|VIEW|FUNCTION|TRIGGER|PROCEDURE|SEQUENCE|TYPE)' <<< "$CMD_UPPER"; then
    fold_block exit2 sql "this command DROPs a database object" "run the migration yourself" \
      "The matched pattern is a DROP of a table, database, schema, index, collection, view, function, trigger, procedure, sequence or type. A migration run from your own terminal is the route."
    return 2
  fi

  # TRUNCATE
  if grep -qE 'TRUNCATE\s' <<< "$CMD_UPPER"; then
    fold_block exit2 sql "this command TRUNCATEs a table" "run the migration yourself" \
      "The matched pattern is TRUNCATE. A migration run from your own terminal is the route."
    return 2
  fi

  # DELETE without WHERE (mass delete) — check per-statement to avoid multi-statement bypass
  while IFS= read -r stmt; do
    stmt_upper=$(echo "$stmt" | tr '[:lower:]' '[:upper:]')
    if grep -qE 'DELETE\s+FROM\s' <<< "$stmt_upper" && ! grep -qE 'DELETE\s+FROM\s+\S+\s+WHERE\s' <<< "$stmt_upper"; then
      fold_block exit2 sql "this DELETE has no WHERE clause" "add a WHERE clause" \
        "The matched pattern is a DELETE FROM with no WHERE in the same statement. An unbounded DELETE empties the table."
      return 2
    fi
  done <<< "$(echo "$CMD_UPPER" | tr ';' '\n')"

  # ALTER TABLE ... DROP COLUMN
  if grep -qE 'ALTER\s+TABLE\s+.*DROP\s' <<< "$CMD_UPPER"; then
    fold_block exit2 sql "this ALTER TABLE drops a column or key" "run the migration yourself" \
      "The matched pattern is an ALTER TABLE that DROPs. A migration run from your own terminal is the route."
    return 2
  fi

  # MongoDB destructive operations (JavaScript method calls)
  if grep -qEi '(\.drop\(\)|\.dropDatabase\(\)|\.deleteMany\(\s*\{\s*\}\s*\))' <<< "$COMMAND"; then
    fold_block exit2 sql "this drops or wipes a MongoDB collection" "run it from your own terminal" \
      "The matched pattern is a collection drop, a database drop, or an unfiltered many-document delete. Run it from your own terminal if you mean it."
    return 2
  fi
fi

# Raw SQL piped or passed inline (echo DROP TABLE ... | psql). The case screens for DROP or TRUNCATE first.
case "$COMMAND" in
  *[Dd][Rr][Oo][Pp]*|*[Tt][Rr][Uu][Nn][Cc][Aa][Tt][Ee]*) _db_maybe=1 ;;
  *) _db_maybe=0 ;;
esac
if [ "$_db_maybe" = 1 ]; then
  [ -n "$CMD_UPPER" ] || CMD_UPPER=$(echo "$COMMAND" | tr '[:lower:]' '[:upper:]')
fi
if [ "$_db_maybe" = 1 ] && grep -qE '(DROP\s+(TABLE|DATABASE|SCHEMA|VIEW|FUNCTION|TRIGGER|PROCEDURE)|TRUNCATE\s)' <<< "$CMD_UPPER" && grep -qEi '(\|\s*(psql|mysql|sqlite3|mongosh)|<< )' <<< "$COMMAND"; then
  fold_block exit2 sql "destructive SQL is piped to a db client" "run the migration yourself" \
    "The matched pattern is a DROP or TRUNCATE piped or heredoc-fed into psql, mysql, sqlite3 or mongosh. Piping hides the statement from the argv check."
  return 2
fi

return 0
}

# wall_evidence_gate: a git commit in a canonical-sdlc run whose log lacks the evidence of the step is refused.
# The body was written knowing refuse never returns, so it runs in a $( ) subshell where refuse writes one
# record and exits 2: the byte 036, then five fields joined by 037, a separator in a field shown as ?. The
# parent stages it with fold_block. The jurisdiction helpers are at file scope for hooks/bash-walls.sh.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]

# _eg_path_fold <path> -> _EG_FOLD with empty and . components folded; .. is never folded, so it stays refused.
_EG_FOLD=""
_eg_path_fold() {
  local _in="${1:-}" _seg _out="" _oldifs="$IFS" _hadf=0
  case "$-" in *f*) _hadf=1 ;; esac
  set -f
  IFS='/'
  # shellcheck disable=SC2086  # deliberate split on '/' with globbing disabled
  set -- $_in
  IFS="$_oldifs"
  [ "$_hadf" -eq 1 ] || set +f
  for _seg in "$@"; do
    case "$_seg" in ''|'.') continue ;; esac
    _out="$_out/$_seg"
  done
  _EG_FOLD="${_out:-/}"
}

# _eg_git_cwd <subcommand> -> _EG_CWD, _EG_CWD_SRC, _EG_MOVING: that subcommand's absolute git -C or env -C, else
# cmd_place (place). moving names a segment the gate refuses; unread (no reader, no git) is never exempted.
_EG_MOVING=""
_eg_git_cwd() {
  local _sub="$1" _line _p _c _gc
  _EG_CWD=""; _EG_CWD_SRC=""; _EG_MOVING=""
  #   (1) is screened on the raw string; env in any case, as the argv reader folds it.
  case " $COMMAND " in
    *" -C "*|*" -C"[\"\']*|*env*|*[Ee][Nn][Vv]*)
      while IFS= read -r _line; do
        [ -n "$_line" ] || continue
        git_argv_parse "$_line" || continue
        [ "$GIT_SUB" = "$_sub" ] || continue
        _git_argv_skip "$_line"
        [ -n "$GIT_ARGV_REST" ] || break
        git_argv_split_on
        # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
        set -- $GIT_ARGV_REST
        git_argv_split_off
        shift   # argv[0], the git binary
        _gc=""
        while [ $# -gt 0 ]; do
          case "$1" in
            -C) shift
                if [ $# -gt 0 ]; then _gc="$1"; fi
                break ;;
            -c|--namespace|--git-dir|--work-tree|--exec-path|--config-env|--super-prefix)
              shift; [ $# -gt 0 ] && shift ;;
            -*) shift ;;
            *) break ;;
          esac
        done
        case "$_gc" in /*) _EG_CWD="$_gc"; _EG_CWD_SRC="-C"; return 0 ;; esac
        #         An absolute env directory, joined with a relative git -C. env-C is never exempted as outside.
        case "$GIT_ARGV_ENV_CHDIR" in
          /*) if [ -n "$_gc" ]; then _EG_CWD="${GIT_ARGV_ENV_CHDIR%/}/$_gc"; else _EG_CWD="$GIT_ARGV_ENV_CHDIR"; fi
              _EG_CWD_SRC="env-C"; return 0 ;;
        esac
        break
      done <<< "$(git_argv_expand "$COMMAND")"
      ;;
  esac
  # (2) — the one placement reader.
  _c="$(bionic_jq .cwd)"
  _EG_CWD="$_c"; _EG_CWD_SRC="unread"
  wall_libs evidence-gate placement.sh || return 0
  declare -F cmd_place >/dev/null 2>&1 || return 0
  _p="$(cmd_place "$COMMAND" "$_c" git 2>/dev/null)"
  case "$?" in
    0) [ -z "$_p" ] || { _EG_CWD="$_p"; _EG_CWD_SRC="place"; } ;;
    1) _EG_CWD_SRC="moving"; _EG_MOVING="${_p#moving }" ;;
  esac
  return 0
}

# _eg_outside_root <dir> -> 0 and _EG_JUR_TOP when git places dir in a repository other than the root · 1 inside
# and on every failure. Held per directory and root.
_EG_JUR_TOP=""; _EG_JUR_HELD=""
_eg_outside_root() {
  local _d="${1:-}" _common _main _k
  _EG_JUR_TOP=""
  case "$_d" in /*) : ;; *) return 1 ;; esac
  _k="$_d"$'\035'"$BIONIC_ROOT"$'\035'
  case "$_EG_JUR_HELD" in "$_k"*) _EG_JUR_TOP="${_EG_JUR_HELD#"$_k"}"; [ -n "$_EG_JUR_TOP" ]; return ;; esac
  git_common_dir_and "$_d" --show-toplevel || return 1
  _common="$BIONIC_GIT_COMMON"; _EG_JUR_TOP="$BIONIC_GIT_ALSO"
  if [ -d "$BIONIC_ROOT/.git" ]; then
    _main="$BIONIC_ROOT/.git"
  else
    _main="$(git_common_dir "$BIONIC_ROOT")" || { _EG_JUR_TOP=""; return 1; }
  fi
  if [ -z "$_main" ] || [ "$_common" = "$_main" ] || [ "$_common" -ef "$_main" ]; then
    _EG_JUR_TOP=""
  fi
  _EG_JUR_HELD="$_k$_EG_JUR_TOP"
  [ -n "$_EG_JUR_TOP" ]
}

# _eg_commit_count -> _EG_COMMITS, the commit segments (sh -c and eval included), and _EG_COMMIT_NC, the global -C
# options of the last, plus one for env -C.
_EG_COMMITS=0
_EG_COMMIT_NC=0
_eg_commit_count() {
  local _line
  _EG_COMMITS=0; _EG_COMMIT_NC=0
  while IFS= read -r _line; do
    [ -n "$_line" ] || continue
    git_argv_parse "$_line" || continue
    [ "$GIT_SUB" = commit ] || continue
    _EG_COMMITS=$((_EG_COMMITS + 1))
    _EG_COMMIT_NC=0
    _git_argv_skip "$_line"
    [ -n "$GIT_ARGV_REST" ] || continue
    [ -z "$GIT_ARGV_ENV_CHDIR" ] || _EG_COMMIT_NC=$((_EG_COMMIT_NC + 1))
    git_argv_split_on
    # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
    set -- $GIT_ARGV_REST
    git_argv_split_off
    shift   # argv[0], the git binary
    while [ $# -gt 0 ]; do
      case "$1" in
        -C) _EG_COMMIT_NC=$((_EG_COMMIT_NC + 1)); shift; [ $# -gt 0 ] && shift ;;
        -c|--namespace|--git-dir|--work-tree|--exec-path|--config-env|--super-prefix)
          shift; [ $# -gt 0 ] && shift ;;
        -*) shift ;;
        *) break ;;
      esac
    done
  done <<< "$(git_argv_expand "$COMMAND")"
  return 0
}

# _eg_git_only <text> [cd] -> 0 when every segment starts with a listed word under its guards · 1 else, with
# _EG_GO_WHY. An allow-list, in one awk pass over segments cut on ; & | and newline: any ( ) { } backquote or
# sh -c costs the exemption. The file words can write a .git, so their segments carry no $ or glob, and printf
# no -v. cd is read past before the first git only when asked.
_EG_GO_WHY=""
_eg_git_only() {  # <text> [cd] -> 0 when every segment's first word is on the list
  local _t="${1:-}" _rc
  _EG_GO_WHY=""
  case "$_t" in
    *'sh -c'*|*'sh	-c'*) _EG_GO_WHY="it carries an sh -c string"; return 1 ;;
    *[\(\)\{\}\`]*) _EG_GO_WHY="it opens a subshell, a group, a function body or a backtick"; return 1 ;;
  esac
  _EG_GO_WHY="$(_EG_GO_TEXT="$_t" _EG_GO_CD="${2:-}" LC_ALL=C awk '
    BEGIN {
      t = ENVIRON["_EG_GO_TEXT"]; cd = (ENVIRON["_EG_GO_CD"] == "cd"); seen = 0
      gsub(/>&/, ">", t); gsub(/<&/, "<", t); gsub(/&>/, ">", t)
      n = split(t, seg, /[;&|\n]/)
      for (i = 1; i <= n; i++) {
        w = seg[i]
        sub(/^[ \t]+/, "", w)
        sub(/[ \t].*$/, "", w)
        if (w == "git") seen = 1
        if (cd && !seen && w == "cd") continue
        if (w == "" || w == "git" || w == "true" || w == ":" || w == "exit") continue
        if (w == "ln" || w == "mkdir" || w == "cp" || w == "mv" || w == "rm" || w == "touch" || w == "printf" || w == "echo") {
          if (seg[i] ~ /[$*?[]/) { printf "a %s segment carries a $ or a glob, which can name .git unwritten", w; exit 1 }
          if (w == "printf" && seg[i] ~ /[ \t]-v/) { printf "printf -v assigns in the shell that commits"; exit 1 }
          continue
        }
        printf "%s starts a segment, and only git, true, :, exit, ln, mkdir, cp, mv, rm, touch, printf and echo are read past", w
        exit 1
      }
      exit 0
    }' </dev/null)"
  _rc=$?
  [ "$_rc" -eq 0 ] && _EG_GO_WHY=""
  return "$_rc"
}

# _eg_placed -> 0 when the one commit is placed in a shape git obeys as the reader does · 1 else, with
# _EG_PLACED_WHY. With _eg_git_only over the whole text: git -C <absolute dir> with exactly one -C, or the
# placement reader answer with no -C. Neither may carry --git-dir, --work-tree, GIT_DIR, GIT_WORK_TREE,
# GIT_COMMON_DIR or a .git path in any case, in the raw text or with quotes and backslashes removed.
_EG_PLACED_WHY=""
_eg_dotgit_re='(^|[^A-Za-z0-9_.-])\.[Gg][Ii][Tt]([^A-Za-z0-9_-]|$)'
_eg_placed() {
  local _dq
  _EG_PLACED_WHY=""
  _wall_screen "$COMMAND"; _dq="$_WALL_STRIPPED"
  case "$COMMAND" in
    *--git-dir*|*--work-tree*|*GIT_DIR*|*GIT_WORK_TREE*|*GIT_COMMON_DIR*)
      _EG_PLACED_WHY="it names the repository outright (--git-dir, --work-tree or a GIT_DIR-family variable)"; return 1 ;;
  esac
  case "$_dq" in
    *--git-dir*|*--work-tree*|*GIT_DIR*|*GIT_WORK_TREE*|*GIT_COMMON_DIR*)
      _EG_PLACED_WHY="it names the repository outright (--git-dir, --work-tree or a GIT_DIR-family variable)"; return 1 ;;
  esac
  case "$COMMAND$_dq" in
    *.[Gg][Ii][Tt]*)
      if [[ "$COMMAND" =~ $_eg_dotgit_re ]] || [[ "$_dq" =~ $_eg_dotgit_re ]]; then
        _EG_PLACED_WHY="it names a .git path, which can point the directory at another repository"; return 1
      fi ;;
  esac
  case "$_EG_CWD_SRC" in
    -C)
      [ "$_EG_COMMIT_NC" -eq 1 ] || { _EG_PLACED_WHY="the commit carries more than one directory override (-C)"; return 1; }
      _eg_git_only "$COMMAND" || { _EG_PLACED_WHY="$_EG_GO_WHY"; return 1; } ;;
    place)
      [ "$_EG_COMMIT_NC" -eq 0 ] || { _EG_PLACED_WHY="the commit carries a -C that is not absolute"; return 1; }
      _eg_git_only "$COMMAND" cd || { _EG_PLACED_WHY="$_EG_GO_WHY"; return 1; } ;;
    env-C) _EG_PLACED_WHY="env -C moves the commit, and the wall places only git -C or the placement check's answer"; return 1 ;;
    *) _EG_PLACED_WHY="the wall could not read where the commit runs"; return 1 ;;
  esac
}

# eg_commit_outside_root -> 0 with _EG_JUR_TOP when the one commit, placed exactly, lands in another
# repository · 1 else; _EG_JUR_UNPLACED names why when the reader places it outside but not exactly.
_EG_JUR_UNPLACED=""
eg_commit_outside_root() {
  _EG_JUR_UNPLACED=""
  _eg_git_cwd commit
  [ "$_EG_CWD_SRC" != moving ] || return 1
  _eg_commit_count
  [ "$_EG_COMMITS" -ge 1 ] || return 1
  _eg_outside_root "$_EG_CWD" || return 1
  if [ "$_EG_COMMITS" -ne 1 ]; then
    _EG_JUR_UNPLACED="it carries $_EG_COMMITS commits, and the wall places one"
    return 1
  fi
  _eg_placed && return 0
  _EG_JUR_UNPLACED="${_EG_PLACED_WHY:-the wall could not read where the commit runs}"
  return 1
}

# eg_step_reads_readings <current> -> 0 when current is step 6 or later (a sub-step letter binds as its step).
eg_step_reads_readings() {
  local _c="${1%[ab]}"
  case "$_c" in ''|*[!0-9]*) return 1 ;; esac
  [ "$_c" -ge 6 ]
}

# eg_plan_reads_readings <plan> -> 0 when its run stands at step 6 or later (proof_step_held) · 1 not, or
# unreadable. At file scope for the collector.
eg_plan_reads_readings() {
  local _PROOF_FRESH=1
  [ -f "${1:-}" ] && declare -F proof_step_held >/dev/null 2>&1 || return 1
  proof_step_held "$1" >/dev/null || return 1
  _proof_facts "$1" >/dev/null 2>&1 || :
  case "$_PROOF_PLACE" in n=*) local n="${_PROOF_PLACE%%$'\n'*}"; eg_step_reads_readings "${n#n=}" ;; *) return 1 ;; esac
}

# plan_write_note: an edit then a commit in one call is judged on the plan as found, so name a plan the refused
# command names. At file scope: the refuse shim calls it before a nested definition runs.
plan_write_note() {
  local rel="${PLAN:-}"
  [ -n "$rel" ] || return 0
  case "$PLAN" in "$BIONIC_ROOT"/*) rel="${PLAN#"$BIONIC_ROOT"/}" ;; esac
  case "$COMMAND" in
    *"$PLAN"*|*"$rel"*)
      echo "Note: this command also writes the plan — run the edit first ($PLAN_EDIT_HOW), then commit in a separate call." ;;
  esac
}
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]

# _eg_owe <key> <title> <reply> stages an ask of the person beside the refusal: a wall writes no fact, so
# hooks/bash-walls.sh opens one owed item per ask line, key TAB title TAB reply.
# [WALL: tests/notify.test.sh]
_EG_OWED=""
_eg_owe() {
  local k="${1//[$'\t\n\r']/ }" t="${2//[$'\t\n\r']/ }" r="${3//[$'\t\n\r']/ }"
  _EG_OWED="${_EG_OWED}${_EG_OWED:+$'\n'}${k}"$'\t'"${t}"$'\t'"${r}"
}
BIONIC_WALL_OWED=""

wall_evidence_gate() {  # <event> -> 0 nothing · 2 block
  [ -z "${BIONIC_COUNT:-}" ] || _wg_own _EG_PRELUDE_HELD || printf 'pass wall_evidence_gate\n' 2>/dev/null >>"$BIONIC_COUNT" || :
  BIONIC_WALL_OWED=""
  [ -n "$COMMAND" ] || return 0

  local _eg_rec _eg_rc _eg_out _eg_mode _eg_verb _eg_fact _eg_fix _eg_owed=""
  _eg_rec=$(
    #     The shim: refuse without rendering. Exit 2 with the record · 3 no record could be written · a wrong count
    #     goes to _refuse_selfrefuse. The edit-then-commit note is the first line of detail.
    refuse() {
      [ "$#" -eq 5 ] || _refuse_selfrefuse "refuse takes 5 arguments and got $#" "pass mode verb fact fix detail"
      if [ "$2" = "commit" ]; then
        local _eg_note
        _eg_note="$(plan_write_note 2>/dev/null)"
        if [ -n "$_eg_note" ]; then
          if [ -n "$5" ]; then set -- "$1" "$2" "$3" "$4" "$_eg_note
$5"; else set -- "$1" "$2" "$3" "$4" "$_eg_note"; fi
        fi
      fi
      set -- "${1//[$'\036\037']/?}" "${2//[$'\036\037']/?}" "${3//[$'\036\037']/?}" \
             "${4//[$'\036\037']/?}" "${5//[$'\036\037']/?}" "${_EG_OWED//[$'\036\037']/?}"
      printf '\036%s\037%s\037%s\037%s\037%s\037%s' "$@" && exit 2; exit 3
    }
    _eg_body
  )
  _eg_rc=$?

  #   The record is the last thing written, from the last 036 byte; what precedes it is the body stdout.
  _eg_out="$_eg_rec"; _eg_rec=""
  if [ "$_eg_rc" -eq 2 ]; then
    case "$_eg_out" in *$'\036'*) _eg_rec="${_eg_out##*$'\036'}"; _eg_out="${_eg_out%$'\036'*}" ;; esac
  fi
  while [ "${_eg_out%$'\n'}" != "$_eg_out" ]; do _eg_out="${_eg_out%$'\n'}"; done
  [ -n "$_eg_out" ] && printf '%s\n' "$_eg_out"

  if [ "$_eg_rc" -eq 2 ] && [ -n "$_eg_rec" ]; then
    _eg_mode="${_eg_rec%%$'\037'*}"; _eg_rec="${_eg_rec#*$'\037'}"
    _eg_verb="${_eg_rec%%$'\037'*}"; _eg_rec="${_eg_rec#*$'\037'}"
    _eg_fact="${_eg_rec%%$'\037'*}"; _eg_rec="${_eg_rec#*$'\037'}"
    _eg_fix="${_eg_rec%%$'\037'*}";  _eg_rec="${_eg_rec#*$'\037'}"
    case "$_eg_rec" in *$'\037'*) _eg_owed="${_eg_rec#*$'\037'}"; _eg_rec="${_eg_rec%%$'\037'*}" ;; esac
    while [ "${_eg_rec%$'\n'}" != "$_eg_rec" ]; do _eg_rec="${_eg_rec%$'\n'}"; done
    BIONIC_WALL_OWED="$_eg_owed"
    while [ "${_eg_mode%$'\n'}" != "$_eg_mode" ]; do _eg_mode="${_eg_mode%$'\n'}"; done
    while [ "${_eg_verb%$'\n'}" != "$_eg_verb" ]; do _eg_verb="${_eg_verb%$'\n'}"; done
    while [ "${_eg_fact%$'\n'}" != "$_eg_fact" ]; do _eg_fact="${_eg_fact%$'\n'}"; done
    while [ "${_eg_fix%$'\n'}" != "$_eg_fix" ]; do _eg_fix="${_eg_fix%$'\n'}"; done
    fold_block "$_eg_mode" "$_eg_verb" "$_eg_fact" "$_eg_fix" "$_eg_rec"
    return 2
  fi

  #   2 with no record: the library refused the refusal, and its complaint is already on stderr.
  if [ "$_eg_rc" -eq 2 ]; then
    fold_block exit2 commit "the evidence gate's own refusal is malformed" "run /bionic:doctor" \
      "The gate refused this commit and the refusal it built was rejected by the one
renderer; the library's complaint is on the stream above this line. The commit is
still refused — a wall whose words are broken is not a wall that waves things past."
    return 2
  fi

  #   Any other non-zero exit: the record never arrived.
  if [ "$_eg_rc" -ne 0 ]; then
    fold_block exit2 commit "the evidence gate could not stage its refusal on its pipe" "commit again" \
      "The gate judges a commit in a subshell that hands its refusal back on its own stdout,
a pipe to this hook; no temp file is involved. That subshell ended with exit $_eg_rc and
no refusal on the pipe: it was killed, could not fork, or could not write. If the shell
printed a reason above this line, that is the cause. The commit is still refused."
    return 2
  fi
  return 0
}

# wall_gate_judge <repo> <session> <step> <command> -> what hooks/bash-walls.sh gives that call with step
# pending, on stderr and in its exit: 0 admitted · 2 refused. Called in a subshell that loaded the libraries.
wall_gate_judge() {
  local _wg_k _wg_f _wg_rc
  if _wg_own _WG_HELD; then
    _wg_k=$'\036'"$1"$'\035'"$2"$'\035'"$4"$'\035'"$3"$'\037'
    case "$_WG_HELD" in
      *"$_wg_k"*)
        _wg_f="${_WG_HELD#*"$_wg_k"}"; _wg_f="${_wg_f%%$'\036'*}"
        _wg_rc="${_wg_f%%$'\037'*}"; _wg_f="${_wg_f#*$'\037'}"
        [ -z "$_wg_f" ] || printf '%s\n' "$_wg_f" >&2
        return "$_wg_rc" ;;
    esac
  fi
  ( set -o pipefail
    _wg_env "$1" "$2" "$3" "$4"
    case $? in 0) ;; 1) exit 0 ;; *) exit 2 ;; esac
    ! declare -F _proof_facts_libsum >/dev/null || _proof_facts_libsum || :
    if [ -n "$BIONIC_DEBTS_PLAN" ]; then units_memoised "$BIONIC_DEBTS_PLAN" _wg_judge; else _wg_judge; fi
  )
}
_wg_judge() {
  _wg_readings
  _wg_debts
  BIONIC_RULINGS_UNREAD=""; BIONIC_RULINGS_WRITER=""
  bionic_fold "$EVENT" wall_evidence_gate >/dev/null
}

# _wg_own <name> -> 0 when the variable is set here and not exported: an inherited one never moves a gate.
_wg_own() {
  local d
  d="$(declare -p "$1" 2>/dev/null)" || return 1
  case "$d" in 'declare -x'*|'declare -'?'x'*|'declare -'??'x'*) return 1 ;; esac
  return 0
}

_eg_outside() { if _wg_own _WG_OUTSIDE; then return "$_WG_OUTSIDE"; fi; eg_commit_outside_root; }

# _wg_env <repo> <session> <step> <command> -> sets the collector facts · 0 set · 1 nothing to judge · 2 the call
# cannot be made.
_wg_env() {
  unset _WG_CTX _WG_OUTSIDE
  cd "$1" 2>/dev/null || return 2
  export BIONIC_DRY_STEP="$3" CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$2" BIONIC_WALL_VERBOSE=1
  COMMAND="$4"
  printf -v BIONIC_INPUT '{"session_id": "%s", "cwd": "%s", "hook_event_name": "PreToolUse", "tool_name": "Bash", "tool_input": {"command": "%s"}, "tool_use_id": "toolu_planverb"}' \
    "$(_refuse_json_escape "$2")" "$(_refuse_json_escape "$1")" "$(_refuse_json_escape "$4")"
  unset _BIONIC_JQ_STATE
  bionic_context 2>/dev/null || return 1
  [ "$BIONIC_ENGAGED" = 1 ] || return 1
  _WG_CTX=1
  EVENT=$(bionic_jq .hook_event_name)
  [ -n "$EVENT" ] || EVENT="PreToolUse"
  BIONIC_MEM_PROJECTS=""; BIONIC_WRITE_TARGETS=""
  BIONIC_DEBTS_PLAN=""; BIONIC_DEBTS_ORIGIN=""; BIONIC_DEBTS_OPEN=""; BIONIC_READINGS=""; _WG_COLLECT=""
  case "$COMMAND" in
    *commit*)
      eg_commit_outside_root; _WG_OUTSIDE=$?
      if [ "$_WG_OUTSIDE" != 0 ] && [ -z "$_EG_JUR_UNPLACED" ] && [ "$_EG_CWD_SRC" != moving ]; then
        _WG_COLLECT=1
        BIONIC_DEBTS_PLAN="$(session_plan "$BIONIC_ROOT" "$BIONIC_SID" 2>/dev/null)" || BIONIC_DEBTS_PLAN=""
        BIONIC_DEBTS_ORIGIN="$BIONIC_DEBTS_PLAN"
      fi ;;
  esac
  return 0
}

# _wg_readings -> BIONIC_READINGS at the step in BIONIC_DRY_STEP, derived once a step.
_wg_readings() {
  BIONIC_READINGS=""
  [ -n "$_WG_COLLECT" ] || return 0
  if [ -n "$BIONIC_DEBTS_PLAN" ] && declare -F proof_readings_derived >/dev/null 2>&1 && eg_plan_reads_readings "$BIONIC_DEBTS_PLAN"; then
    BIONIC_READINGS="$(proof_readings_derived "$BIONIC_DEBTS_PLAN" "$BIONIC_ROOT" 2>/dev/null)" || BIONIC_READINGS=""
  fi
}

# _wg_debts -> BIONIC_DEBTS_OPEN, the open debts of the debts plan record.
_wg_debts() {
  local _wg_rec
  [ -n "$_WG_COLLECT" ] || return 0
  if [ -n "$BIONIC_DEBTS_PLAN" ] && declare -F proof_debt_record >/dev/null 2>&1 \
     && _wg_rec="$(proof_debt_record "$BIONIC_DEBTS_PLAN" "$BIONIC_ROOT")"; then
    BIONIC_DEBTS_OPEN="$(proof_debts_read "$_wg_rec" "$BIONIC_DEBTS_PLAN")"
  fi
}

# wall_gate_judge_steps <repo> <session> <command> <step>... -> per step a frame on stdout,
# 036 repo 035 session 035 command 035 step 037 rc 037 stderr. Shared reads once, each step in a subshell; no
# frame when the prelude ends it or a stderr holds a frame byte. A non-numeric step is rc 1.
wall_gate_judge_steps() {
  local repo="$1" sid="$2" cmd="$3" s
  shift 3
  [ "$#" -ge 1 ] || return 1
  for s in "$@"; do case "$s" in [0-9]|[0-9][ab]) ;; *) return 1 ;; esac; done
  ( set -o pipefail
    [ -z "${BIONIC_COUNT:-}" ] || printf 'pass wall_gate_judge_steps\n' 2>/dev/null >>"$BIONIC_COUNT" || :
    _wg_env "$repo" "$sid" "$1" "$cmd" || exit 0
    _wg_tmp="$(mktemp -d "${TMPDIR:-/tmp}/bionic-gate.XXXXXX" 2>/dev/null)" || exit 0
    trap 'rm -rf "$_wg_tmp"' EXIT
    { _wg_debts; } 2>"$_wg_tmp/debts"
    _wg_rf="$(declare -f refuse)"
    refuse() { exit 3; }
    { _eg_prelude; } >/dev/null 2>"$_wg_tmp/pre"
    eval "$_wg_rf"
    _EG_PRELUDE_HELD=1
    for _wg_s in "$@"; do
      _wg_err="$( { export BIONIC_DRY_STEP="$_wg_s"; _PROOF_DRY_SID="-"
                    _wg_readings
                    cat "$_wg_tmp/debts" "$_wg_tmp/pre" >&2
                    BIONIC_RULINGS_UNREAD=""; BIONIC_RULINGS_WRITER=""
                    bionic_fold "$EVENT" wall_evidence_gate >/dev/null; } 2>&1 >/dev/null )"
      _wg_rc=$?
      case "$_wg_err" in *$'\036'*|*$'\037'*) continue ;; esac
      printf '\036%s\035%s\035%s\035%s\037%s\037%s' "$repo" "$sid" "$cmd" "$_wg_s" "$_wg_rc" "$_wg_err"
    done
  )
}

# keys_for_tier <tier>: every tier owes evidence:, the proof path under record/; a tier-4 row owes
# user-confirmed: too, the one thing only a user can write.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
keys_for_tier() {
  case "$1" in
    T0|T1|T2|T3) echo "evidence" ;;
    T4)          echo "user-confirmed evidence" ;;
  esac
}

# placeholder_cell: an em dash, a bare hyphen and n/a in any case mean none; anything with content does not.
placeholder_cell() {  # $1 = a cell's text -> the text, or empty when it means "none"
  case "$1" in
    '—'|'-'|'n/a'|'N/A'|'n/A'|'N/a') printf '' ;;
    *) printf '%s' "$1" ;;
  esac
}

# matrix_auditor_required -> 0 at double rigor, 1 at single, where the auditor column is not read. Fail-closed
# on an unknown or missing RIGOR.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
matrix_auditor_required() {
  case "$(rigor_level "$RIGOR")" in
    single) return 1 ;;
    *)      return 0 ;;  # double, and anything unrecognized
  esac
}

# matrix_load <plan> [head] -> MATRIX_CELLS (reader_cells) and MATRIX_TASKS (plan_read_criterion_task) · 2 when
# the facts cannot be read. With a head, the evidence review is read covered to the working head (facts_cover).
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
matrix_load() {  # <plan> [head]
  [ -z "${BIONIC_COUNT:-}" ] || printf 'matrix matrix_load\n' 2>/dev/null >>"$BIONIC_COUNT" || :
  local rc=0 rp h="${2:-}" rv lh fh=""
  rp="$(proof_run_plan "$1")"
  if [ -n "$h" ]; then
    rv="$(_proof_ask "$rp" reader_q_reviews "$rp")" || return 2
    lh="$(printf '%s\n' "$rv" | awk -F'|' '{ q = ""; x = ""; r = ""
        for (i = 2; i <= NF; i++) { if ($i ~ /^question=/) q = substr($i, 10); if ($i ~ /^head=/) x = substr($i, 6); if ($i ~ /^result=/) r = substr($i, 8) }
        if (q == "evidence") { last = (r == "pass") ? x : ""; fl = (r == "flag") ? x : "" } } END { print last "," fl }')"
    fh="${lh#*,}"; lh="${lh%,*}"
    if [ -n "$lh" ] && { [ "$lh" = "$h" ] || facts_cover "$rp" "$lh" "$h" evidence >/dev/null 2>&1; }; then h="$lh"
    elif [ -z "$fh" ] || ! { [ "$fh" = "$h" ] || facts_cover "$rp" "$fh" "$h" evidence >/dev/null 2>&1; }; then fh=""; fi
  fi
  MATRIX_CELLS="$(_proof_ask "$rp" reader_cells "$1" "$h" "$fh")" || rc=$?
  case "$rc" in 0) ;; 1) MATRIX_CELLS="" ;; *) return 2 ;; esac
  MATRIX_TASKS="$(plan_read_criterion_task "$1" 2>/dev/null)" || MATRIX_TASKS=""
  MATRIX_TASKS_OF="$1"
  #   The rows of units_rows are held too, so the owing step is not folded once a criterion.
  MATRIX_UROWS_OF="$1"; MATRIX_UROWS_RC=0
  MATRIX_UROWS="$(units_rows "$1" 2>/dev/null)" || MATRIX_UROWS_RC=1
  MATRIX_OWING=""; MATRIX_OWING_OF=""
  return 0
}

# _matrix_urows <plan> -> 0 with _MATRIX_UROWS, held when matrix_load loaded this plan · 1 none.
_matrix_urows() {
  if [ "${MATRIX_TASKS_OF:-}" = "$1" ] && [ "${MATRIX_UROWS_OF:-}" = "$1" ]; then
    _MATRIX_UROWS="${MATRIX_UROWS:-}"; return "${MATRIX_UROWS_RC:-1}"
  fi
  _MATRIX_UROWS="$(units_rows "$1" 2>/dev/null)"
}

# matrix_fails_when_missing <plan> -> the first criterion whose Test design row has an empty Fails when cell.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
matrix_fails_when_missing() {
  declare -F reader_criteria >/dev/null 2>&1 || _proof_reader_load >/dev/null 2>&1 || return 0
  { reader_criteria "$1" 2>/dev/null; printf '\034\n'; plan_read_rows "$1" "$PLAN_READ_CRITERIA" criterion 2>/dev/null; } | awk -F'\t' '
    $0 == "\034" { part++; next }
    !part { if ($0 != "") ord[++n] = $0; next }
    { c = ""; f = ""; for (i = 1; i <= NF; i++) { if (index($i, "criterion=") == 1) c = substr($i, 11); if (index($i, "fails-when=") == 1) f = substr($i, 12) }
      gsub(/^[ \t]+|[ \t]+$/, "", f); if (f == "—" || f == "-") f = ""; if (c != "") { ed[c] = 1; fw[c] = f } }
    END { for (i = 1; i <= n; i++) { c = ord[i]; if ((c in ed) && fw[c] == "") { print c; exit } } }'
}

# user_confirmed_attributed: the form <user> <YYYY-MM-DD> <what>; it records who and when, and cannot prove the
# person said it.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
user_confirmed_attributed() {  # <value> -> 0 when attributed
  grep -qE '^[A-Za-z][A-Za-z0-9._-]*[[:space:]]+[0-9]{4}-[0-9]{2}-[0-9]{2}[[:space:]]+[^[:space:]]' <<< "$1"
}

# matrix_criterion_task: the plan rows whose work proves the criterion, or 9 for the close.
matrix_criterion_task() {  # <plan> <AC> -> the value
  if [ "${MATRIX_TASKS_OF:-}" = "$1" ]; then
    awk -F'\t' -v ac="$2" '$1 == ac { print substr($0, length(ac) + 2); exit }' <<< "${MATRIX_TASKS:-}"
  else
    plan_read_criterion_task "$1" "$2" 2>/dev/null | cut -f2-
  fi
}

# matrix_owing_step: a row id resolves to its step cell, a comma list to its latest step, 9 stays 9; anything
# else owes at no particular step.
matrix_owing_step() {  # <plan> <AC> -> the step number, or nothing
  [ -z "${BIONIC_COUNT:-}" ] || printf 'owing matrix_owing_step\n' 2>/dev/null >>"$BIONIC_COUNT" || :
  local val id rec s best="" rows
  val="$(matrix_criterion_task "$1" "$2")"
  [ -n "$val" ] || return 0
  if [ "$val" = 9 ]; then printf '9\n'; return 0; fi
  _matrix_urows "$1" || return 0
  rows="$_MATRIX_UROWS"
  for id in $(printf '%s' "$val" | tr ',' ' '); do
    rec="$(awk -F'\t' -v i="$id" '$1 == i { print; exit }' <<< "$rows")"
    [ -n "$rec" ] || continue
    units_field_v s "$rec" step
    s="${s%[ab]}"
    case "$s" in ''|*[!0-9]*) continue ;; esac
    [ -n "$best" ] && [ "$s" -le "$best" ] || best="$s"
  done
  [ -z "$best" ] || printf '%s\n' "$best"
}

# matrix_owing_open <plan> <AC> -> yes when a row the task names is neither landed nor dropped.
matrix_owing_open() {
  [ -z "${BIONIC_COUNT:-}" ] || printf 'owing matrix_owing_open\n' 2>/dev/null >>"$BIONIC_COUNT" || :
  local id rec s rows
  _matrix_urows "$1" || return 0
  rows="$_MATRIX_UROWS"
  for id in $(matrix_criterion_task "$1" "$2" | tr ',' ' '); do
    rec="$(awk -F'\t' -v i="$id" '$1 == i { print; exit }' <<< "$rows")"
    [ -n "$rec" ] || continue
    units_field_v s "$rec" status
    case "$s" in landed|dropped) ;; *) printf 'yes\n'; return 0 ;; esac
  done
}

# matrix_owing_load <plan> -> MATRIX_OWING: AC TAB owing step TAB yes-or-nothing per criterion, from what
# matrix_load holds for plan; nothing when it holds another plan.
matrix_owing_load() {
  [ -z "${BIONIC_COUNT:-}" ] || printf 'owing matrix_owing_load\n' 2>/dev/null >>"$BIONIC_COUNT" || :
  MATRIX_OWING=""; MATRIX_OWING_OF=""
  [ "${MATRIX_TASKS_OF:-}" = "$1" ] && [ "${MATRIX_UROWS_OF:-}" = "$1" ] || return 1
  MATRIX_OWING="$( { printf '%s\n' "${MATRIX_TASKS:-}"; printf '\034\n'; [ "${MATRIX_UROWS_RC:-1}" -ne 0 ] || printf '%s\n' "${MATRIX_UROWS:-}"; } \
    | awk -F'\t' '
      $0 == "\034" { part = 1; next }
      !part { if ($1 == "" || ($1 in val)) next; val[$1] = substr($0, length($1) + 2); ord[++n] = $1; next }
      $1 != "" && !($1 in step) { step[$1] = $2; status[$1] = $10; rows = 1 }
      END {
        for (i = 1; i <= n; i++) {
          c = ord[i]; v = val[c]; best = ""; open = ""
          gsub(/,/, " ", v); m = split(v, id, /[ \t\n]+/)
          for (j = 1; j <= m; j++) {
            if (id[j] == "" || !(id[j] in step)) continue
            s = step[id[j]]; sub(/[ab]$/, "", s)
            if (s ~ /^[0-9]+$/ && (best == "" || s + 0 > best + 0)) best = s
            if (status[id[j]] != "landed" && status[id[j]] != "dropped") open = "yes"
          }
          if (val[c] == "9") best = "9"
          else if (!rows) best = ""
          printf "%s\t%s\t%s\n", c, best, open
        }
      }')"
  MATRIX_OWING_OF="$1"
}

# _matrix_owing <plan> <AC> -> _MO_STEP and _MO_OPEN, from MATRIX_OWING when it holds plan, else asked alone.
_matrix_owing() {
  local r
  if [ "${MATRIX_OWING_OF:-}" != "$1" ] || [ "${MATRIX_TASKS_OF:-}" != "$1" ]; then
    matrix_owing_load "$1" >/dev/null 2>&1 || { _MO_STEP="$(matrix_owing_step "$1" "$2")"; _MO_OPEN="$(matrix_owing_open "$1" "$2")"; return 0; }
  fi
  _MO_STEP=""; _MO_OPEN=""
  case $'\n'"$MATRIX_OWING" in
    *$'\n'"$2"$'\t'*)
      r=$'\n'"$MATRIX_OWING"; r="${r#*$'\n'"$2"$'\t'}"; r="${r%%$'\n'*}"
      _MO_STEP="${r%%$'\t'*}"; _MO_OPEN="${r#*$'\t'}" ;;
  esac
}

# matrix_row_deferred <plan> <owing step> <current> <status> [<open>] -> 0 when the row owes nothing yet; a Step 9
# row only after delivered:. Anything unreadable defers nothing.
matrix_row_deferred() {
  local n="${3%[ab]}"
  case "$4" in pending|blocked) ;; *) return 1 ;; esac
  case "$2" in ''|*[!0-9]*) return 1 ;; esac
  case "$n" in ''|*[!0-9]*) return 1 ;; esac
  [ "$2" -gt "$n" ] && return 0
  [ "$2" = "$n" ] && [ "$2" != 9 ] && [ "${5:-}" = yes ] && return 0
  [ "$2" = 9 ] && [ "$n" = 9 ] && run_open "$1"
}

# The repair of a live row: register the walk record, have the person change the Test design row, or have the
# user waive it. The refusal says whose move it is.
matrix_live_row_exit() {  # <AC> -> the repair prose of a live row's evidence refusal
  printf '%s' "the row is live past the step that owes it: if the walk proved it, register its record: session-poker.sh proof-add walk <its record>; if its test cannot fire, needs: the user — its ## Test design row changed; otherwise needs: the user — a waiver, in their words: session-poker.sh waive $1 '<their words>' '<why>'."
}

# matrix_table_rows -> AC 037 tier 037 status 037 evidence 037 auditor 037 confirmed 037 waiver per criterion.
# The status is discharged, waived or pending; a waiver is the event naming the criterion.
matrix_table_rows() {
  local ac st by tier ev aud conf sv w
  while IFS=$'\037' read -r ac st by tier ev aud conf sv; do
    [ -n "$ac" ] || continue
    w=0
    [ "$by" != waiver ] || { st=waived; w=1; }
    printf '%s\037%s\037%s\037%s\037%s\037%s\037%s\n' "$ac" "$tier" "$st" "$ev" "$aud" "$conf" "$w"
  done <<< "$MATRIX_CELLS"
}

# matrix_close_test <test> -> 0 when it names landing-report --hand-holds, the measure close-out reads last.
matrix_close_test() { grep -qE 'landing-report[[:space:]]+--hand-holds' <<< "$1"; }

# matrix_close_rows <plan> [all] -> the pending Step 9 criteria on the close measure; `all`: each as `<AC> TAB
# close|other` · 2 when unreadable.
matrix_close_rows() {
  local PLAN="$1" MATRIX_CELLS MATRIX_TASKS MATRIX_TASKS_OF MATRIX_UROWS MATRIX_UROWS_OF MATRIX_UROWS_RC MATRIX_OWING MATRIX_OWING_OF _MO_STEP _MO_OPEN ac tier status ev aud conf w
  matrix_load "$PLAN" || return 2
  while IFS=$'\037' read -r ac tier status ev aud conf w; do
    [ -n "$ac" ] && [ "$status" = pending ] || continue
    _matrix_owing "$PLAN" "$ac"
    [ "$_MO_STEP" = 9 ] || continue
    if matrix_close_test "$(plan_read_row "$PLAN" "$PLAN_READ_CRITERIA" Criterion "$ac" 2>/dev/null | grep '^test=')"; then
      [ "${2:-}" = all ] && printf '%s\tclose\n' "$ac" || printf '%s\n' "$ac"
    elif [ "${2:-}" = all ]; then printf '%s\tother\n' "$ac"
    fi
  done <<MATRIX_ROWS
$(matrix_table_rows)
MATRIX_ROWS
  return 0
}

# is_placeholder_value: the trimmed, lowered first line equals a placeholder token whole. At file scope for
# close-out.
is_placeholder_value() {
  local v="$1" rest="" rc=1 restore=0
  case "$v" in *$'\n'*) rest="${v#*$'\n'}"; v="${v%%$'\n'*}" ;; esac
  case "$rest" in *[![:space:]]*) return 1 ;; esac
  v="${v#"${v%%[![:space:]]*}"}"; v="${v%"${v##*[![:space:]]}"}"
  shopt -q nocasematch || { shopt -s nocasematch; restore=1; }
  case "$v" in
    todo|pending|"in progress"|inprogress|xxx|tbd|placeholder) rc=0 ;;
  esac
  [ "$restore" = 0 ] || shopt -u nocasematch
  return "$rc"
}

# deploy_target_named -> 0 when DEPLOY_TARGET names a live surface. Absent, none and n/a (with a reason or not)
# name none, in any case; never inferred. At file scope for close-out.
deploy_target_named() {
  case "$(printf '%s' "$DEPLOY_TARGET" | tr '[:upper:]' '[:lower:]')" in
    ""|none|n/a|n/a:*) return 1 ;;
    *)                 return 0 ;;
  esac
}

# matrix_row_has_verdict <tier> <status> <auditor> <confirmed> <waiver> -> 0 when waived with its waiver
# recorded, the auditor cell is a verdict, or a tier-4 row carries any user-confirmed:.
matrix_row_has_verdict() {
  [ "$2" = waived ] && [ "$5" = 1 ] && return 0
  case "$(placeholder_cell "$3")" in
    CONFIRMED|REFUTED|UNVERIFIABLE) return 0 ;;
  esac
  [ "$1" = T4 ] && [ -n "$4" ]
}

# matrix_row_ruled <tier> <status> <auditor> <confirmed> <waiver> -> 0 when waived with its waiver, CONFIRMED, or
# a tier-4 row with an attributed confirmation and an empty auditor cell.
matrix_row_ruled() {
  local aud
  aud="$(placeholder_cell "$3")"
  [ "$2" = waived ] && [ "$5" = 1 ] && return 0
  [ "$1" = T4 ] && [ -z "$4" ] && return 1
  [ "$aud" = CONFIRMED ] && return 0
  [ "$1" = T4 ] && [ -z "$aud" ] && user_confirmed_attributed "$4"
}

# matrix_row_owes <step> <tier> <status> <auditor> <confirmed> <waiver> <deferred> -> verdict or ruling and 0
# when owed at step · 1 neither. Ask matrix_auditor_required first.
matrix_row_owes() {
  local n="${1%[ab]}"
  [ "$n" -gt 5 ] 2>/dev/null || return 1
  [ "$7" = 1 ] && return 1
  if [ "$n" -ge 8 ]; then
    matrix_row_ruled "$2" "$3" "$4" "$5" "$6" && return 1
    printf 'ruling'
  else
    matrix_row_has_verdict "$2" "$3" "$4" "$5" "$6" && return 1
    printf 'verdict'
  fi
  return 0
}

# matrix_unruled <plan> <step> [head] [awaiting] -> each criterion owing a ruling or verdict at step, by the walk
# of the arm (matrix_row_owes); a fourth word keeps those awaiting their person at any rigor · 2 facts unread.
matrix_unruled() {
  local PLAN="$1" MATRIX_CELLS MATRIX_TASKS MATRIX_TASKS_OF MATRIX_UROWS MATRIX_UROWS_OF MATRIX_UROWS_RC MATRIX_OWING MATRIX_OWING_OF RIGOR
  RIGOR="$(plan_frontmatter_get "$1" rigor)"
  matrix_auditor_required || [ -n "${4:-}" ] || return 0
  matrix_load "$PLAN" "${3:-}" || return 2
  matrix_unruled_held "$PLAN" "$2" "${4:-}"
}

# matrix_unruled_held <plan> <step> [awaiting] -> the same over what matrix_load holds · 2 when it holds another
# plan or nothing.
matrix_unruled_held() {
  local PLAN="$1" _MO_STEP _MO_OPEN ac tier status ev aud conf waiver defer
  matrix_auditor_required || [ -n "${3:-}" ] || return 0
  [ "${MATRIX_TASKS_OF:-}" = "$1" ] || return 2
  while IFS=$'\037' read -r ac tier status ev aud conf waiver; do
    [ -n "$ac" ] || continue
    _matrix_owing "$PLAN" "$ac"
    defer=0; matrix_row_deferred "$PLAN" "$_MO_STEP" "$2" "$status" "$_MO_OPEN" && defer=1
    matrix_row_owes "$2" "$tier" "$status" "$aud" "$conf" "$waiver" "$defer" >/dev/null || continue
    [ -z "${3:-}" ] || matrix_row_awaits "$tier" "$status" "$aud" "$conf" "$waiver" || continue
    printf '%s\n' "$ac"
  done <<MATRIX_ROWS
$(matrix_table_rows)
MATRIX_ROWS
  return 0
}

# matrix_row_awaits <tier> <status> <auditor> <confirmed> <waiver> -> 0 when an attributed confirmation would rule
# an unruled tier-4 row · 1 else.
matrix_row_awaits() {
  [ "$1" = T4 ] || return 1
  ! matrix_row_ruled "$1" "$2" "$3" "$4" "$5" || return 1
  matrix_row_ruled "$1" "$2" "$3" "you 1970-01-01 confirmed" "$5"
}

# loaded_set: the doctrine a session or dispatch loads, one root path a line (* one segment); the one list
# validate_net_zero and the release read.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
loaded_set() {
  printf '%s\n' \
    'skills/canonical-sdlc/SKILL.md' \
    'skills/canonical-sdlc/steps/*.md' \
    'skills/canonical-sdlc/dispatch.md' \
    'skills/canonical-sdlc/operational-rules.md' \
    'agents/*.md' \
    'payload/context/*.md'
}

# loaded_set_sizes <repo dir> <revision>|index -> bytes TAB path per file, from git blobs; nothing when git
# cannot answer.
loaded_set_sizes() {
  local dir="$1" side="$2" re _ls_d
  local -a dirs=()
  re="$(loaded_set | awk '{ g = $0; gsub(/[.]/, "[.]", g); gsub(/[*]/, "[^/]*", g); r = r (r == "" ? "" : "|") g }
    END { print "^(" r ")$" }')"
  while IFS= read -r _ls_d; do dirs+=("$_ls_d"); done < <(loaded_set | sed 's|/[^/]*$||' | sort -u)
  if [ "$side" != index ]; then
    git -C "$dir" ls-tree -r -l "$side" -- "${dirs[@]}" 2>/dev/null \
      | awk -F'\t' -v re="$re" '{ split($1, m, " ") } m[2] == "blob" && $2 ~ re { print m[4] "\t" $2 }'
  else
    git -C "$dir" ls-files -s -- "${dirs[@]}" 2>/dev/null \
      | awk -F'\t' -v re="$re" '{ split($1, m, " ") } m[3] == "0" && $2 ~ re { print m[2] " " $2 }' \
      | git -C "$dir" cat-file --batch-check=$'%(objectsize)\t%(rest)' 2>/dev/null
  fi
}

# The one spelling of the unanswered-review fact and failing-review line, read by payload/scripts/card.sh too.
eg_review_unanswered_fact() { printf '%s' "a review question is unanswered"; }
eg_review_failing_line() { printf '%s' "- %s: the newest review is result=fail (evidence=%s), and no waiver is newer"; }

# The gate body. Its exits are deliberate.
_eg_prelude() {

# Any git commit segment, read by argv position: git -C <dir> commit and git -c x=y commit are commits, a message
# or a heredoc naming one is not.
IS_COMMIT=0
if _wall_mentions_git "$COMMAND" && git_argv_has_sub "$COMMAND" commit; then
  IS_COMMIT=1
fi

if [ "$IS_COMMIT" -eq 0 ]; then
  exit 0
fi

# The plan is the newest .md under plans/ and incidents/ of the docs root; none is no canonical-sdlc session.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
_wg_own _WG_CTX || bionic_context 2>/dev/null || exit 0

# The engagement guard: as wall_protect_main, and before plan hygiene. bionic_judged also asks of the plan the
# session binding hands this gate.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
bionic_judged || exit 0

# Jurisdiction, before any plan read: a commit git places in another repository (by common dir) is not judged
# here; only exactly one commit, placed exactly (_eg_placed). The exit leaves this gate alone.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]

# The predicate also sets _EG_CWD, _EG_CWD_SRC, _EG_MOVING, _EG_COMMITS and _EG_COMMIT_NC for every reader below.
if _eg_outside; then
  printf 'evidence-gate: %s is outside the engaged repository (%s); the evidence gate has no plan here\n' \
    "$_EG_JUR_TOP" "$BIONIC_ROOT" >&2
  exit 0
fi

# An outside commit the wall cannot place exactly is refused for the split, before any plan is read; the refusal
# names the one exempt shape.
if [ -n "$_EG_JUR_UNPLACED" ]; then
  refuse exit2 commit "cannot place this outside commit" "split it: setup, then commit alone" \
"evidence-gate: $_EG_JUR_TOP is outside the engaged repository ($BIONIC_ROOT), but the wall cannot place this commit exactly as git will: $_EG_JUR_UNPLACED.
An outside commit the wall cannot place is not exempt, and this run's plan is not read for it: it is refused here.
Split it: run the setup as its own command, then commit alone with: git -C $_EG_JUR_TOP commit"
fi

# A move ahead of the first git that the placement reader cannot follow is refused with place_moving_line,
# before any plan is read, from any cwd.
if [ "$_EG_CWD_SRC" = moving ]; then
  refuse exit2 commit "the wall cannot follow this commit's move" "cd first, or commit alone" \
"evidence-gate: $(place_moving_line "$_EG_MOVING").
The commit is not judged on this run's plan: the wall cannot say which tree or repository it lands in.
Fix: open the command with a literal cd <absolute dir> (or a variable set in the same command), or commit as its own call."
fi

# The docs root is docs_root of lib/roots.sh, read unconditionally under set -u.
DOCS_ROOT=$(docs_root "$BIONIC_ROOT")

# The plan comes from session_run, read once:
#   bound-open <p>       enforce p          bound-closed <p>  p, not enforced
#   bound-unreadable <p> refused            fallback <p>      announced, judged as none
#   none                 active_plan        anything else     no plan
# Every fact is judged on a fill no older than the log (_PROOF_FRESH).
_PROOF_FRESH=1
_eg_bound="$(session_plan "$BIONIC_ROOT" "$BIONIC_SID" 2>/dev/null)" && _run_place "$_eg_bound" >/dev/null 2>&1 \
  && _proof_facts "$_eg_bound" >/dev/null 2>&1 || :
EG_RUN=$(session_run "$BIONIC_ROOT" "$BIONIC_SID")
EG_VERDICT="${EG_RUN%% *}"
EG_VPATH=""
case "$EG_RUN" in *' '*) EG_VPATH="${EG_RUN#* }" ;; esac

case "$EG_VERDICT" in
  bound-open|bound-closed|bound-unreadable)
    PLAN="$EG_VPATH"
    ;;
  fallback)
    PLAN=""
    ;;
  none)
    PLAN=$(active_plan "$BIONIC_ROOT") || PLAN=""
    ;;
  *)
    PLAN=""
    ;;
esac

# An unreadable bound plan is refused above the gone-plan arm, which would admit it; the detail names the plan or
# the folder that cannot be opened.
_eg_refuse_unreadable() {
  local _blk _ls
  _blk=$(plan_unreadable "$PLAN") || _blk="$PLAN"
  _ls=$(ls -ld "$_blk" 2>&1) || :
  _eg_detail="The plan this session is bound to exists, and this gate cannot read it.
Bound plan:    $PLAN
Cannot open:   $_ls
Nothing in it can be checked, so no commit is admitted against it. It is not closed and it
is not gone, so no other plan is read in its place.
Fix: restore read access (for example: chmod u+r on the plan, u+rx on its folder), then commit."
  refuse exit2 commit "the bound plan cannot be read" "restore read access to the plan" "$_eg_detail"
}

# _eg_refuse_shape -> the refusal for _eg_f, plan_shape_faults' lines: a gone plan names its approved copy; any other
# fault names each rule and part.
_eg_refuse_shape() {
  case "$_eg_f" in gone$'\t'*)
    refuse exit2 commit "the run's plan is gone" "restore it from its approved copy" \
"The run this session is bound to stands, and its plan is not on disk, so this commit cannot be judged.
Plan:           $PLAN
Approved copy:  ${_eg_f#gone$'\t'}" ;;
  esac
  refuse exit2 commit "the plan is out of shape: $(printf '%s\n' "$_eg_f" | awk -F'\t' '!s[$1]++ { printf "%s%s", c, $1; c = ", " }')" \
    "repair each part named" "The plan as it stands on disk breaks the rules its write is held to:
${_eg_f//$'\t'/: }
Plan: $PLAN
Fix: repair each part named, then commit again."
}
[ "$EG_VERDICT" != bound-closed ] || [ -e "$PLAN" ] || ! _eg_f="$(plan_shape_faults "$PLAN")" || _eg_refuse_shape

# The announcement, once per call; a report, never a refusal or an exit.
case "$EG_VERDICT" in
  fallback)
    #     The root has an open run that is not this session: no hygiene, no step, no misplacement sweep is judged.
    run_unbound_advisory "$EG_VPATH" >&2
    exit 0
    ;;
  bound-closed)
    echo "evidence-gate: bound plan closed — $PLAN; this session has no open run" >&2
    ;;
  bound-unreadable)
    echo "evidence-gate: bound plan unreadable — $PLAN" >&2
    _eg_refuse_unreadable
    ;;
esac

# No plan found: absence never blocks; a misplaced *.plan.md declaring canonical_sdlc_version does (bounded walk).
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
if [ -z "$PLAN" ]; then
  MISPLACED_PLAN=""
  if [ -d "$BIONIC_ROOT" ]; then
    while IFS= read -r -d '' f; do
      case "$f" in "$DOCS_ROOT"/*) continue ;; esac
      if head -c 8192 "$f" \
         | awk '{ sub(/\r$/, ""); gsub(/\r/, "\n"); print }' \
         | awk 'NR == 1 && $0 == "---" { inside = 1; next }
                inside && $0 == "---" { exit }
                inside { print }' \
         | grep -qE '^[[:space:]]*canonical_sdlc_version[[:space:]]*:'; then
        MISPLACED_PLAN="$f"
        break
      fi
    done < <(find "$BIONIC_ROOT" -maxdepth 5 \
               \( -name .git -o -name node_modules \) -prune -o \
               -type f -name '*.plan.md' -print0 2>/dev/null)
  fi

  if [ -n "$MISPLACED_PLAN" ]; then
    _eg_detail="a canonical-sdlc plan is misplaced — this commit would pass ungated.
Misplaced plan: $MISPLACED_PLAN
Docs root:      $DOCS_ROOT
The evidence gate searches only the plan directories for this project, so a plan
outside them silently disables it — no step evidence is checked at all.
Fix: move it under $DOCS_ROOT/plans/ (or $DOCS_ROOT/incidents/ for an incident run)."
    refuse exit2 commit "a plan sits outside the docs root" "move the plan under docs root" "$_eg_detail"
  fi

  exit 0
fi

# The plan is named but not on disk: allow, and say why; poker bind names a live run.
if [ ! -f "$PLAN" ]; then
  echo "evidence-gate: the plan this session is bound to is not on disk — $PLAN" >&2
  echo "  Nothing is validated for this commit. Name a live run for this session with:" >&2
  echo "    bash $(dirname "$0")/session-poker.sh bind <plan>" >&2
  exit 0
fi

# The plan header is parsed once (plan_read_header) and held for the judgment (plan_read_hold).
plan_read_hold "$PLAN" 2>/dev/null || :
_EG_HEADER="$(plan_read_header "$PLAN")" || _EG_HEADER=""
frontmatter_get() { plan_header_value "$_EG_HEADER" "$1" || :; }

DEPLOY_TARGET=$(frontmatter_get deploy_target)
SDLC_VERSION=$(frontmatter_get canonical_sdlc_version)
USE_WORKTREE=$(frontmatter_get use_worktree)
SCALE=$(frontmatter_get scale)
INTENT=$(frontmatter_get intent)
RIGOR=$(frontmatter_get rigor)
MULTI_AGENT=$(frontmatter_get multi_agent)

_EG_V15=0
case "${PLAN##*/}:$SDLC_VERSION" in *.plan.md:15) _EG_V15=1 ;; esac
_EG_MARKED=0; plan_header_value "$_EG_HEADER" canonical_sdlc_version >/dev/null && _EG_MARKED=1

_eg_plan_named() {  # -> the path the plan takes when named for its directory: an incident's for it, any other for its stem
  local d="${PLAN%/*}"
  case "$d" in */incidents/*) printf '%s/%s.plan.md' "$d" "${d##*/}" ;; *) printf '%s.plan.md' "${PLAN%.md}" ;; esac
}
# A page at 15 is a plan only when named *.plan.md: a bound page otherwise named is refused.
# [WALL: tests/plan-page.test.sh]
_eg_refuse_misnamed15() {
  refuse exit2 commit "this plan at 15 is not named as a plan" "name it for its directory" \
"canonical-sdlc plan declares canonical_sdlc_version: 15, and a run at 15 is found and joined to its record by a name ending .plan.md, so nothing of this one is judged under its name.
Plan: $PLAN
Fix: name the plan for its directory, then commit again:
  mv $(refuse_shell_word "$PLAN") $(refuse_shell_word "$(_eg_plan_named)")"
}
# A page whose log holds a step is a run plan whatever its version line says: a lowered or removed marker is
# refused. With no log, no canonical_sdlc_version or 14 is no run.
# [WALL: tests/plan-page.test.sh]
_eg_v15_unreadable() {
  refuse exit2 commit "the run's facts could not be read" "run the commit again" \
"canonical-sdlc plan at version ${SDLC_VERSION}: the run's facts could not be read, so nothing this commit owes can be judged.
Plan: $PLAN
Fix: run the commit again; the fold's own line above names why it failed."
}
_eg_refuse_lowered() {
  local s found="declares canonical_sdlc_version: $SDLC_VERSION"
  s="$(_run_place "$PLAN")" || _eg_v15_unreadable
  case $'\n'"$s" in *$'\n'n=*) ;; *) return 0 ;; esac
  [ "$_EG_MARKED" = 1 ] || found="declares no canonical_sdlc_version in its header"
  plan_read_headed "$PLAN" || found="has no header on its first line"
  refuse exit2 commit "this run's plan is lowered below 15" "put its version back to 15" \
"canonical-sdlc plan: this plan $found, and the run's log beside it holds a step, so it is a run's plan at 15 with its version line lowered or lost, and nothing of it is judged without it.
Plan: $PLAN
Fix: put the line back to 'canonical_sdlc_version: 15', then commit again."
}
[ "$SDLC_VERSION" = 15 ] || _eg_refuse_lowered
[ "$_EG_MARKED" = 1 ] || exit 0
case "${PLAN##*/}:$SDLC_VERSION" in
  *.plan.md:15) ;;
  *:15) case "$EG_VERDICT" in bound-open|bound-closed) _eg_refuse_misnamed15 ;; *) exit 0 ;; esac ;;
  *:14) exit 0 ;;
esac

# Below this line every page is a plan at 15 named *.plan.md; each arm takes its facts from the run log and names
# each one the log lacks (_eg_v15_ask).
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
if [ "$_EG_V15" -eq 0 ]; then
  _eg_detail="canonical-sdlc evidence-gate: plan declares canonical_sdlc_version: '$SDLC_VERSION'.
Plan: $PLAN
Fix: set 'canonical_sdlc_version: 15' — a plan is written at 15."
  refuse exit2 commit "this plan declares an unsupported sdlc version" "set the supported version" "$_eg_detail"
fi

# A fact a step owes is asked where it is held, and named once as owed when missing.
# [WALL: tests/plan-page.test.sh]
_EG_OWED=""
_eg_v15_ask() { _EG_OWED="${_EG_OWED}
- owed at ${SDLC_VERSION}: $1"; }
_eg_v15_refuse() {
  [ -n "$_EG_OWED" ] || return 0
  refuse exit2 commit "a fact this step owes is missing" "record each fact named" \
"canonical-sdlc plan at version ${SDLC_VERSION}, current: ${CURRENT}: what this step is judged on is missing:${_EG_OWED}
Plan: $PLAN
Fix: record each fact named, in the run's log or the plan's header as it says, then commit again."
}
#   A dry commit judges after the release on the record of the plan its copy was made from.
_eg_origin=""
[ "${BIONIC_DEBTS_PLAN:-}" != "$PLAN" ] || _eg_origin="${BIONIC_DEBTS_ORIGIN:-}"
! _eg_f="$(plan_shape_faults "$PLAN" "$_eg_origin")" || _eg_refuse_shape

# A rigor: that names no level is refused as the plan-write hook refuses it; an absent key is not this gate.
# [WALL: tests/canonical-sdlc-evidence-gate-2.test.sh]
if [ -n "$RIGOR" ] && ! rigor_level "$RIGOR" >/dev/null 2>&1; then
  _eg_detail="canonical-sdlc evidence-gate: plan declares rigor: '$RIGOR', which is no review rigor (want single or double).
Plan: $PLAN
Fix: set 'rigor:' to single or double."
  refuse exit2 commit "this plan's rigor is not single or double" "use single or double" "$_eg_detail"
fi

# audit_root: findings live with the project that owns the plan; every worktree of one repo shares one audit file.
# [INSTRUMENT]
audit_root() {
  local r
  case "$PLAN" in */*) r="${PLAN%/*}"; r="${r:-/}" ;; *) r=. ;; esac
  r=$(project_root "$r")
  #   With no .bionic there the answer names a directory, not a project, so the invoking project owns the finding.
  if [ -d "$r/.bionic" ]; then printf '%s\n' "$r"; else printf '%s\n' "$BIONIC_ROOT"; fi
}

# audit_path and log_finding are in lib/root.sh; this gate names its channel, subject and root.
# [INSTRUMENT]
BIONIC_FINDING_CHANNEL="evidence-gate"
BIONIC_FINDING_SUBJECT="$PLAN"
bionic_finding_root() { audit_root; }

# _eg_reading_gaps <rigor> -> absent TAB q or failing TAB q TAB evidence per owed question unanswered, debt TAB
# suite TAB token per open debt handed for this plan, or unreadable; nothing when all are answered. A question
# facts_owed deals needs a newest reading that does not fail, or a later waiver. An unknown rigor owes all.
_eg_reading_gaps() {
  local qs="" l q
  if ! declare -F facts_owed >/dev/null 2>&1 || ! declare -F _proof_ask >/dev/null 2>&1; then
    printf 'unreadable\n'
    return 0
  fi
  while IFS= read -r l; do
    case "$l" in review$'\t'*) q="${l#review$'\t'}"; qs="$qs${q%%$'\t'*} " ;; review) qs="$qs " ;; esac
  done <<< "$(facts_owed "$1" task 2>/dev/null)"
  [ -n "$qs" ] || qs="$PROOF_QUESTIONS"
  #   A reading a check: line re-rated is judged on the derived result the collector hands in BIONIC_READINGS.
  local der="" handed=0
  [ "${BIONIC_DEBTS_PLAN:-}" != "$PLAN" ] || handed=1
  [ "$handed" = 0 ] || der="${BIONIC_READINGS:-}"
  #   A fold that failed is no reading: the gaps are then unreadable, never every question absent.
  local f
  #   A dry commit judges a copy, which names no record: its reviews and waivers are those of its plan run.
  local rp; rp="$(proof_run_plan "$PLAN")"
  f="$(_proof_ask "$rp" reader_q_reviews "$rp")" || { printf 'unreadable\n'; return 0; }
  printf '%s\n' "$f" | BIONIC_DERIVED="$der" awk -F'|' -v qs="$qs" "$(proof_fact_awk)"'
    BEGIN { n = split(ENVIRON["BIONIC_DERIVED"], L, "\n")
            for (i = 1; i <= n; i++) { m = split(L[i], F, "\t"); if (m >= 3) D[F[1] SUBSEP F[2]] = F[3] } }
    proof_fact() && PROOF_KIND == "review" && PROOF_QUESTION != "" {
      pe = PROOF_EVIDENCE
      t[PROOF_QUESTION] = "fact"; r[PROOF_QUESTION] = ((pe SUBSEP PROOF_RESULT) in D) ? D[pe SUBSEP PROOF_RESULT] : PROOF_RESULT; e[PROOF_QUESTION] = pe
      next
    }
    ev() == "waiver" {
      q = line_kv("question"); h = line_kv("head")
      if (q == "" || h !~ /^[0-9a-f]+$/ || length(h) < 7 || length(h) > 40) next
      t[q] = "waiver"
    }
    END {
      n = split(qs, Q, " ")
      for (i = 1; i <= n; i++) {
        q = Q[i]
        if (!(q in t)) print "absent\t" q
        else if (t[q] == "fact" && r[q] == "fail") print "failing\t" q "\t" e[q]
      }
    }'
  if [ -n "${BIONIC_DEBTS_OPEN:-}" ] && [ "$handed" = 1 ] && declare -F proof_debts_open >/dev/null 2>&1; then
    f="$(proof_approval_lines "${BIONIC_DEBTS_ORIGIN:-$PLAN}" && proof_lines "${BIONIC_DEBTS_ORIGIN:-$PLAN}")" || { printf 'unreadable\n'; return 0; }
    printf '%s\n' "$f" | proof_debts_open "$BIONIC_DEBTS_OPEN"
  fi
}

# _eg_refuse_readings <subject> <rigor> -> returns when every owed question is answered; else refuses, naming
# each question and what it lacks.
_eg_refuse_readings() {
  local gaps lines _eg_debts
  gaps="$(_eg_reading_gaps "$2")"
  [ -n "$gaps" ] || return 0
  lines="$(printf '%s\n' "$gaps" | awk -F'\t' -v failing="$(eg_review_failing_line)" '
    $1 == "unreadable" { print "- the review record cannot be read here: lib/proof.sh is not loaded beside units.sh" }
    $1 == "absent"     { print "- " $2 ": no review, and no waiver" }
    $1 == "failing"    { printf failing "\n", $2, $3 }')"
  #   A declared debt alone is not a reading: its own fact and fix.
  if [ -z "$(printf '%s\n' "$gaps" | awk -F'\t' '$1 != "debt"')" ]; then
    lines="$(printf '%s\n' "$gaps" | awk -F'\t' '{ print "- " $2 ": landed red until " $3 ", and no regression or task proof is recorded after that cleared" }')"
    _eg_detail="canonical-sdlc ${1} is at current: ${_EG_DECLARED_CURRENT}, and a suite a row landed red by declaration is still owed a green run taken after its blocker cleared:
${lines}
Plan: $PLAN
Fix: once the blocker clears (an approval: token by 'session-poker.sh approve <name> <reply>'), run the suite and register the run with 'session-poker.sh proof-add task <log>', or the full run with 'session-poker.sh proof-add regression <log>'."
    refuse exit2 commit "a declared red is still owed" "record a green run once cleared" "$_eg_detail"
  fi
  _eg_debts="$(printf '%s\n' "$gaps" | awk -F'\t' '$1 == "debt" { print "- " $2 ": landed red until " $3 ", and no regression or task proof is recorded after that cleared" }')"
  [ -z "$_eg_debts" ] || lines="${lines}
${_eg_debts}"
  #   A failing question is the person to waive: each opens waive:<question>. A question with no reading asks the
  #   run for one, and stages nothing.
  local _eg_q _eg_ev
  while IFS=$'\t' read -r _ _eg_q _eg_ev; do
    [ -n "$_eg_q" ] || continue
    _eg_owe "waive:${_eg_q}" "waiver: ${_eg_q}" "commit refused — ${_eg_q}: the newest review is result=fail (evidence=${_eg_ev}), and no waiver is newer; waive it with: session-poker.sh waive ${_eg_q} '<your reply>'"
  done <<< "$(printf '%s\n' "$gaps" | awk -F'\t' '$1 == "failing"')"
  _eg_detail="canonical-sdlc ${1} is at current: ${_EG_DECLARED_CURRENT}, and from Step 6 each question the dealing owes at review rigor $(rigor_level "$2" || printf '%s' "$2") needs a review whose newest is not result=fail, or a newer waiver:
${lines}
Plan: $PLAN
Fix: register each review with 'session-poker.sh proof-add review <record> --question <q> --reader <name>', or record the waiver the user gives with 'session-poker.sh waive <q> <reply>'."
  refuse exit2 commit "$(eg_review_unanswered_fact)" "record or waive each review" "$_eg_detail"
}

# _eg_refuse_floor_absent: from Step 7 (6 when the regression is Step 5), a plan owing a regression with no
# proved: kind=floor line is refused, as proof_floor_absent reads it.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
_eg_refuse_floor_absent() {
  local why from=7
  [ "$(plan_regression "$PLAN")" = no ] && return 0
  ! declare -F units_order >/dev/null 2>&1 || ! units_order "$PLAN" >/dev/null 2>&1 || from=6
  [ "${CURRENT%[ab]}" -ge "$from" ] 2>/dev/null || return 0
  if declare -F proof_floor_absent >/dev/null 2>&1; then
    why="$(proof_floor_absent "$(proof_run_plan "$PLAN")")" || return 0
    why="the run holds no regression proof: ${why} (the judge's regression absent)"
  else
    why="the regression's proof line cannot be read here: lib/proof.sh is not loaded beside units.sh"
  fi
  _eg_detail="canonical-sdlc ${1} is at current: ${_EG_DECLARED_CURRENT}, and from Step ${from} the regression is owed: ${why}.
Plan: $PLAN
Fix: run the whole run with 'session-poker.sh regression-run --for <row>' and record its log with 'session-poker.sh proof-add regression <log>'. Whether that regression is covered, owed or uncovered at the working head is the judge's, asked by 'current 7' and 'current 8'."
  refuse exit2 commit "no regression proof on this plan yet" "record it with proof-add regression" "$_eg_detail"
}

# _eg_roster_path: the run rosters (units_run_rosters), this session first.
_eg_roster_path() {
  local own=""
  [ -z "${BIONIC_SID:-}" ] || own="$BIONIC_ROOT/.bionic/tmp/roster-${BIONIC_SID}.state"
  units_run_rosters "$BIONIC_ROOT/.bionic/tmp" "${PLAN:-}" "$own"
}

# An active row whose agent no roster row and no Dispatch ledger names claims a writer the machine never saw:
# every such row is refused in one pass, each with its cell.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
refuse_unlaunched_rows() {  # $1 = `<id>: <agent cell>` lines (the reader's launch findings)
  local rows count subject verdict
  case "$1" in *[!$' \t\n']*) ;; *) return 0 ;; esac
  rows="$(printf '%s\n' "$1" | awk 'NF')"
  [ -n "$rows" ] || return 0
  count=$(printf '%s\n' "$rows" | wc -l | tr -d ' ')
  if [ "$count" -eq 1 ]; then
    verdict="1 active task names no launched agent"
    subject="1 active '## Tasks' row has"
  else
    verdict="${count} active tasks name no launched agent"
    subject="${count} active '## Tasks' rows have"
  fi
  _eg_detail="canonical-sdlc: ${subject} an agent cell that names no row on this session's roster, on another roster of this plan, or in its '## Dispatch ledger'.
Plan: $PLAN
Rosters: $(_eg_roster_path | awk 'NF { s = s (s == "" ? "" : " ") $0 } END { print s }')
Fix: write the name the dispatch recorded (the roster row's name=) in each agent cell below, or empty the cell for a row this session works itself.
$(printf '%s\n' "$rows" | sed -E 's/^/- /')"
  refuse exit2 commit "$verdict" "write the roster name as agent" "$_eg_detail"
}

# k2_step_num: the step as a number, its leftmost digits (8b reads 8); unreadable digits leave both arms
# unmeasured.
k2_step_num() {
  local n="${CURRENT%%[!0-9]*}"
  case "$n" in ''|*[!0-9]*) printf '' ;; *) printf '%s' "$n" ;; esac
}

# validate_approved_by: from Step 4 the run holds the step3 approval the approve verb writes; presence is all.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
validate_approved_by() {
  local step
  local rc=0
  step=$(k2_step_num)
  [ -n "$step" ] || return 0
  [ "$step" -ge 4 ] || return 0
  _proof_ask "$PLAN" reader_q_approved "$PLAN" step3 >/dev/null || rc=$?
  [ "$rc" -eq 0 ] && return 0
  [ "$rc" -eq 1 ] || _eg_v15_unreadable
  refuse exit2 commit "the log holds no Step-3 approval" "record the literal approval" "canonical-sdlc step ${CURRENT} — the run's log holds no approval of step3; the Step-3 approval is what admits Step 4.
Plan: $PLAN
Fix: on the user's literal 'approved', record that approval of step3 — never on silence, a question, or a partial reply."
}

# validate_fails_when: from Step 4 each Test design row names the defect its test goes red on.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
validate_fails_when() {
  local step ac
  step=$(k2_step_num)
  [ -n "$step" ] || return 0
  [ "$step" -ge 4 ] || return 0
  ac="$(matrix_fails_when_missing "$PLAN")"
  [ -n "$ac" ] || return 0
  _eg_detail="canonical-sdlc step ${CURRENT} — criterion '${ac}' names no 'fails-when:'; a test with no nameable failure is not a test.
Plan: $PLAN
Fix: write the planted defect this test must go red on in the criterion's '## Test design' Fails when cell."
  refuse exit2 commit "that matrix row names no 'fails-when:'" "add a 'fails-when:' line" "$_eg_detail"
  return 0
}

# validate_prototype_no_matrix_row: a prototype never discharges a criterion, so a kind prototype task named as
# the task of a criterion is refused. Inert below Step 4.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
validate_prototype_no_matrix_row() {
  local step task_rows proto_ids line id ac ac_task n fix
  step=$(k2_step_num)
  [ -n "$step" ] || return 0
  [ "$step" -ge 4 ] || return 0

  task_rows="$(units_rows "$PLAN")" || return 0
  [ -n "$task_rows" ] || return 0

  proto_ids=""
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    units_field_v id "$line" kind
    [ "$id" = "prototype" ] || continue
    units_field_v id "$line" id
    [ -n "$id" ] || continue
    proto_ids="$proto_ids $id"
  done <<< "$task_rows"
  [ -n "$proto_ids" ] || return 0

  while IFS=$'\t' read -r ac ac_task; do
    [ -n "$ac" ] && [ -n "$ac_task" ] || continue
    for n in $proto_ids; do
      [ "$ac_task" = "$n" ] || continue
      fix="repoint the Task cell of '${ac}' in '## Test design'"
      _eg_detail="canonical-sdlc step ${CURRENT} — matrix row '${ac}' names 'task: ${ac_task}', a 'kind: prototype' row in '## Tasks'; a prototype ships nothing and never discharges a matrix row.
Plan: $PLAN
Fix: ${fix} to the build task that cites the prototype's ruling — the prototype's own output is a design decision written to the spec, never a matrix discharge."
      refuse exit2 commit "that row's task ships nothing" "point it at a shipping task" "$_eg_detail"
    done
  done <<PROTO_TASKS
$(plan_read_criterion_task "$PLAN" 2>/dev/null)
PROTO_TASKS
  return 0
}

# _eg_commit_repo -> sets _EG_REPO: the repository git places the commit in, else the engaged root.
_eg_commit_repo() {
  _EG_REPO="${_EG_CWD:-}"
  is_repo "$_EG_REPO" || _EG_REPO="$BIONIC_ROOT"
}

# validate_net_zero: the loaded set at HEAD against the index (after what the call itself stages, on a copy).
# Growth is refused, naming bytes and files, unless the row of the tree is open, waits on
# approval:doctrine-growth, and the run holds that approval. The index read is the one reach a wall makes.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
validate_net_zero() {
  local dir rc sums delta before after grown="" files="" short="" n=0 fact line path b a written="" row_waits=0 lacks="" fix_id fix_cell base=HEAD
  local acts idx="" src
  local -a dirs=() words=()
  _eg_commit_repo; dir="$_EG_REPO"
  #   A merge in a row tree is measured against MERGE_HEAD, the parent that is not the row: the growth on the
  #   working branch was approved there.
  if [ -n "${_EG_RID:-}" ] && git -C "$dir" rev-parse -q --verify MERGE_HEAD >/dev/null 2>&1; then base=MERGE_HEAD; fi
  while IFS= read -r line; do
    line="${line%/*}"; case " ${dirs[*]-} " in *" $line "*) ;; *) dirs+=("$line") ;; esac
  done < <(loaded_set)
  acts="$(git_commit_stage "$COMMAND")"
  if [ -n "$acts" ] && idx="$(mktemp "${TMPDIR:-/tmp}/bionic-index.XXXXXX")"; then
    src="$(git -C "$dir" rev-parse --path-format=absolute --git-path index 2>/dev/null)"
    { [ -f "$src" ] && cp "$src" "$idx"; } || rm -f "$idx"
    local GIT_INDEX_FILE="$idx"; export GIT_INDEX_FILE
    #     An editor refuses and input is empty, so an interactive add stages nothing.
    while IFS="$GIT_ARGV_US" read -r -a words; do
      [ "${#words[@]}" -eq 0 ] || GIT_EDITOR=false git -C "$dir" "${words[@]}" </dev/null >/dev/null 2>&1
    done <<< "$acts"
  fi
  #   rc 0 nothing staged · 1 something is · else nothing to compare, and the arm is silent.
  git -C "$dir" diff --cached --quiet "$base" -- "${dirs[@]}" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 1 ] || { [ -z "$idx" ] || rm -f "$idx"; return 0; }
  #   Only the bionic source tree is held to net zero, named by the manifest HEAD holds.
  [ "$(git -C "$dir" show HEAD:payload/.claude-plugin/plugin.json 2>/dev/null \
        | grep -o '"name"[[:space:]]*:[[:space:]]*"[^"]*"' | head -1 | sed 's/.*:[[:space:]]*"\(.*\)"/\1/')" = bionic ] || { rm -f "$idx"; return 0; }

  sums="$( { loaded_set_sizes "$dir" "$base" | awk '{ print "b\t" $0 }'
             loaded_set_sizes "$dir" index | awk '{ print "a\t" $0 }'; } \
    | awk -F'\t' '$2 !~ /^[0-9]+$/ { next }
        { p[$3] = 1 }
        $1 == "b" { b[$3] = $2; tb += $2; next }
        { a[$3] = $2; ta += $2 }
        END {
          printf "0\t%d\t%d\t%d\n", ta - tb, tb, ta
          for (f in p) if (a[f] + 0 > b[f] + 0) printf "1\t%s\t%d\t%d\n", f, b[f], a[f]
        }' | sort)"
  [ -z "$idx" ] || { rm -f "$idx"; unset GIT_INDEX_FILE; }
  line="${sums%%$'\n'*}"
  IFS=$'\t' read -r _ delta before after <<< "$line"
  [ "${delta:-0}" -gt 0 ] 2>/dev/null || return 0
  while IFS=$'\t' read -r _ path b a; do
    [ -n "$path" ] || continue
    files="${files:+$files, }$path"; n=$((n + 1))
    line="${path%/*}"; short="${short:+$short, }${line##*/}/${path##*/}"
    grown="${grown}
  ${path}: ${b} B → ${a} B (+$((a - b)) B)"
  done < <(printf '%s\n' "$sums" | awk -F'\t' '$1 == "1"')

  if [ -n "${_EG_RID:-}" ]; then
    while IFS= read -r line; do
      [ "${line%%$'\t'*}" = "$_EG_RID" ] || continue
      written="$(units_field "$line" deps)"; break
    done < <(units_rows "$PLAN" 2>/dev/null)
    case $'\n'"$(plan_read_waits "$PLAN" "$_EG_RID" 2>/dev/null)"$'\n' in
      *$'\n'"${_EG_RID}"$'\t'wait$'\t'approval:doctrine-growth$'\n'*) row_waits=1 ;;
    esac
    case "${_EG_RSTATUS:-}" in
      pending|active) [ "$row_waits" = 1 ] || lacks="row ${_EG_RID} does not wait on approval:doctrine-growth" ;;
      *) lacks="row ${_EG_RID} is ${_EG_RSTATUS:-without a status}, not open" ;;
    esac
  else
    lacks="no '## Tasks' row owns the tree this commit is made in, so no row can wait on the approval"
  fi
  _proof_ask "$PLAN" reader_q_approved "$PLAN" doctrine-growth >/dev/null
  case $? in
    0) ;;
    1) lacks="${lacks:+$lacks; }the run holds no approval of doctrine-growth" ;;
    *) lacks="${lacks:+$lacks; }the run's facts could not be read, so no approval of doctrine-growth is known" ;;
  esac
  [ -n "$lacks" ] || return 0

  fix_id="${_EG_RID:-<id>}"; fix_cell="<cell>, "
  [ -n "${_EG_RID:-}" ] && fix_cell=""
  [ -n "${_EG_RID:-}" ] && [ -n "$written" ] && [ "$written" != "—" ] && fix_cell="$written, "
  #   The one line holds 100 columns (lib/refuse.sh); the detail names every path in full.
  fact="loaded set grows +${delta} B: ${short}"
  [ "${#fact}" -le 39 ] || fact="loaded set grows +${delta} B, ${n} files"
  _eg_detail="canonical-sdlc — the staged change grows the loaded set by +${delta} B (${before} B at HEAD, ${after} B staged) in ${files}; the doctrine is net zero.
Not admitted: ${lacks}.
Fix: pay for it with a removal in the set, or, on the user's word, commit it from a row's tree whose row waits on the approval:
  edit the deps cell of ${fix_id} in the plan to: ${fix_cell}approval:doctrine-growth (${PLAN_EDIT_HOW})
  session-poker.sh approve doctrine-growth '<reply>'
Plan: $PLAN
Grew:${grown}"
  refuse exit2 commit "$fact" "approve doctrine-growth or shrink" "$_eg_detail"
}

# Nothing above reads the step, so wall_gate_judge_steps runs it once and the arms once a step.
}

# _eg_arms -> the judgment at the step of the run, over what _eg_prelude set. Exits as the body does.
_eg_arms() {

# The step is the newest step event of the run: an integer, or 8b.
_EG_MATRIX_RC=""
_eg_step="$(_run_place "$PLAN")" || _eg_v15_unreadable
CURRENT=""; case "$_eg_step" in n=*) CURRENT="${_eg_step%%$'\n'*}"; CURRENT="${CURRENT#n=}" ;; esac
[ -n "$CURRENT" ] || refuse exit2 commit "the run's log holds no step" "record the run's step" \
"canonical-sdlc plan at version 15: the run's log holds no step event, so the step this commit is judged at is not known.
Plan: $PLAN
Fix: record the run's step in its log before committing."

# The declared step, kept before an arm substitutes the step of a row for one commit.
_EG_DECLARED_CURRENT="$CURRENT"

_eg_n="${CURRENT%[ab]}"
if case "$_eg_n" in ''|*[!0-9]*) true ;; *) false ;; esac; then
  #   A step event that is no number was written by hand: named and refused.
  _eg_detail="canonical-sdlc plan at version 15: the run's newest step event reads '${CURRENT}', which is not a step number.
Plan: $PLAN
Fix: record the run's step with session-poker.sh current <N> (a number, or 8b) before committing."
  refuse exit2 commit "the run's newest step is not a number" "session-poker.sh current <N>" "$_eg_detail"
fi

# The run predicate: above it the plan is judged in every state; below it a step, only while the run is open.
case "$EG_VERDICT" in
  bound-open)       : ;;
  bound-closed)     exit 0 ;;
  bound-unreadable) _eg_refuse_unreadable ;;
  fallback)         exit 0 ;;   # unreachable: the announcement above exits; named so no reorder can resolve it
  none)             active_run "$BIONIC_ROOT" >/dev/null || exit 0 ;;
  *)                exit 0 ;;
esac

# The row step is the judgment. From a linked worktree a row owns: behind current, judged at the row step;
# ahead, refused; a tree no row owns, judged at current with a line naming it; the main checkout, none of this.
# The tree is read from the payload cwd; git names it (_eg_git_wt_name).
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]

# _eg_wt_name <dir> -> the name a .git file pointing under /worktrees/ gives, else empty: a candidate, no fork.
_eg_wt_name() {
  local _d="${1:-}" _g
  case "$_d" in /*) : ;; *) return 0 ;; esac
  while [ -n "$_d" ] && [ "$_d" != "/" ]; do
    if [ -d "$_d/.git" ]; then
      return 0
    elif [ -f "$_d/.git" ]; then
      IFS= read -r _g < "$_d/.git" 2>/dev/null || return 0
      case "$_g" in gitdir:*) _g="${_g#gitdir:}" ;; *) return 0 ;; esac
      while [ "${_g# }" != "$_g" ]; do _g="${_g# }"; done
      _g="${_g%$'\r'}"
      while [ "${_g% }" != "$_g" ]; do _g="${_g% }"; done
      _g="${_g%/}"
      case "$_g" in */worktrees/*) printf '%s' "${_g##*/}" ;; esac
      return 0
    fi
    _d="${_d%/*}"
  done
  return 0
}

# _eg_git_wt_name <dir> -> _EG_GITWT, the linked worktree name git gives dir in this repository, else empty;
# every failure declines. A tree of another repository returns 4 with _EG_GITWT_FOREIGN, its common dir.
_EG_GITWT=""
_EG_GITWT_FOREIGN=""
_eg_git_wt_name() {
  local _d="${1:-}" _common _gitdir _main
  _EG_GITWT=""; _EG_GITWT_FOREIGN=""
  case "$_d" in /*) : ;; *) return 0 ;; esac
  git_common_dir_and "$_d" --git-dir || return 0
  _common="$BIONIC_GIT_COMMON"; _gitdir="$BIONIC_GIT_ALSO"
  [ "$_common" != "$_gitdir" ] || return 0
  case "$_gitdir" in */worktrees/*) : ;; *) return 0 ;; esac
  if [ -d "$BIONIC_ROOT/.git" ]; then
    _main="$BIONIC_ROOT/.git"
  else
    _main="$(git_common_dir "$BIONIC_ROOT")" || return 0
  fi
  [ -n "$_main" ] || return 0
  if [ "$_common" != "$_main" ] && ! [ "$_common" -ef "$_main" ]; then
    _EG_GITWT_FOREIGN="$_common"
    return 4
  fi
  _EG_GITWT="${_gitdir##*/}"
  return 0
}

# _eg_row_for_worktree <name> -> _EG_ROW (id TAB step TAB status TAB kind) and _EG_ROW_DUP · rc 3 ambiguous. An
# ambiguous register declines to current, naming both rows.
_eg_row_for_worktree() {
  local _want="${1:-}"
  _EG_ROW=""; _EG_ROW_DUP=""
  [ -n "$_want" ] || return 0
  _eg_v15_row_for_tree "$_want"
}

# A row in flight is any state between its dispatch and its landing (reader_trees).
_eg_v15_tree_rows() {  # <plan> <tree name> -> the rows whose latest tree it is, comma-joined; asked through _proof_ask
  local t
  t="$(reader_trees "$1")" || return 2
  printf '%s\n' "$t" | awk -F'|' -v w="$2" "$_READER_AWK"'
    { p = line_kv("path"); sub(/\/$/, "", p); n = split(p, q, "/") }
    p != "" && tolower(q[n]) == tolower(w) { printf "%s%s", (c++ ? ", " : ""), line_kv("row") }'
}
_eg_v15_row_for_tree() {  # <tree name> -> _EG_ROW / _EG_ROW_DUP as _eg_row_for_worktree sets them
  local ids id st cells  # a tree whose row the plan lacks names no row, as in the table
  ids="$(_proof_ask "$PLAN" _eg_v15_tree_rows "$PLAN" "$1")" || _eg_v15_unreadable
  [ -n "$ids" ] || return 0
  case "$ids" in *,*) _EG_ROW_DUP="$ids"; return 3 ;; esac
  id="$ids"
  st="$(_proof_ask "$PLAN" reader_q_status "$PLAN" "$id")" || { [ $? -eq 1 ] && return 0; _eg_v15_unreadable; }
  st="$(sed -n 's/^state=//p' <<< "$st")"
  case "$st" in dispatched|candidate|ready|returned|stalled) st=active ;; esac
  cells="$(plan_read_row "$PLAN" Tasks id "$id")" || return 0
  _EG_ROW="$id	$(sed -n 's/^step=//p' <<< "$cells")	$st	$(sed -n 's/^kind=//p' <<< "$cells")"
}
_EG_WT=""
_EG_SUBSTITUTED=0  # set by both substitution forks below (step-below, active-status); read at the pointer-step exit

# The directory is the placement reader answer read at the jurisdiction arm: cd chains are followed, and a
# move it cannot follow was refused there.

if [ -n "$BIONIC_WORKTREE" ] && [ "$_EG_CWD" = "$BIONIC_CWD" ]; then
  _EG_WT="$BIONIC_WORKTREE"          # the ladder already asked GIT about this very directory
elif [ -n "$_EG_CWD" ] && [ -n "$(_eg_wt_name "$_EG_CWD")" ]; then
  #   The file read screens without a fork; git decides what remains.
  _eg_git_wt_name "$_EG_CWD"; _EG_GITWT_RC=$?
  _EG_WT="$_EG_GITWT"
  if [ "$_EG_GITWT_RC" -eq 4 ]; then
    #     A tree of another repository: this gate has no jurisdiction and exits, never matching it to a row. The
    #     jurisdiction arm above exits first for such a tree; this is its backstop.
    printf "evidence-gate: %s is a linked worktree of another repository (%s) — this run's step arms do not apply\n" \
      "$_EG_CWD" "$_EG_GITWT_FOREIGN" >&2
    exit 0
  fi
  if [ -z "$_EG_WT" ]; then
    #     A .git file naming a worktree git does not know is an anomaly: say the register was not consulted.
    printf 'evidence-gate: %s is not a linked worktree of this repository — judging at current: %s\n' \
      "$_EG_CWD" "$CURRENT" >&2
  fi
fi

if [ -n "$_EG_WT" ]; then
  #   A plan with no Tasks table has no register: rc 1, and this arm is silent.
  _eg_row_for_worktree "$_EG_WT"; _EG_REG=$?
  if [ "$_EG_REG" -eq 3 ]; then
    printf 'evidence-gate: worktree %s is named by more than one ## Tasks row (%s) — judging at current: %s\n' \
      "$_EG_WT" "$_EG_ROW_DUP" "$CURRENT" >&2
  elif [ -n "$_EG_ROW" ]; then
    _EG_RID="${_EG_ROW%%	*}"
    _EG_RSTEP="${_EG_ROW#*	}"
    _EG_RSTATUS="${_EG_RSTEP#*	}"   # third field — empty on a table whose rows are short
    _EG_RSTEP="${_EG_RSTEP%%	*}"
    _EG_RKIND="${_EG_RSTATUS#*	}"   # fourth field
    _EG_RSTATUS="${_EG_RSTATUS%%	*}"
    _EG_CURNUM="${CURRENT%[ab]}"
    case "$_EG_RSTEP" in
      ''|*[!0-9]*)
        : ;;
      *)
        if [ "$_EG_RSTEP" -lt "$_EG_CURNUM" ] 2>/dev/null; then
          #           A substituted step is printed, naming the declared step; an equal step substitutes nothing and
          #           prints nothing.
          printf "evidence-gate: judged at row %s's step %s (run at current: %s)\n" \
            "$_EG_RID" "$_EG_RSTEP" "$CURRENT" >&2
          CURRENT="$_EG_RSTEP"
          #           A substituted step is not a pointer step: the flag is read at the pointer-step exit.
          [ "$_EG_RSTEP" = 4 ] && _EG_SUBSTITUTED=1
        elif [ "$_EG_RSTEP" -gt "$_EG_CURNUM" ] 2>/dev/null \
             && [ "$_EG_RSTATUS" = "active" ] && [ "$_EG_CURNUM" -ge 4 ] 2>/dev/null \
             && [ "$_EG_RKIND" != "integrate" ] && [ "$_EG_RKIND" != "close" ]; then
          #           An active work row ahead of the run is judged by the task arms; a row not active, an integrate or
          #           close row, or a run below Step 4 is refused.
          printf "evidence-gate: judged by row %s's task arms (run at current: %s)\n" \
            "$_EG_RID" "$CURRENT" >&2
          CURRENT=4
          _EG_SUBSTITUTED=1
        elif [ "$_EG_RSTEP" -gt "$_EG_CURNUM" ] 2>/dev/null; then
          _eg_detail="canonical-sdlc worktree '${_EG_WT}' belongs to '## Tasks' row ${_EG_RID}, whose step is ${_EG_RSTEP}; the run is at current: ${CURRENT}.
Plan: $PLAN
Fix: this tree's task is scheduled for step ${_EG_RSTEP} and the run has not reached it — advance the run to step ${_EG_RSTEP}, or correct row ${_EG_RID}'s step cell, before committing from ${_EG_WT}."
          refuse exit2 commit "that worktree's task is ahead of the run" "advance the run first" "$_eg_detail"
        elif [ "$_EG_RSTATUS" = "active" ] && [ "$_EG_RSTEP" -ge 4 ]; then
          #           An active row at the run step is a writer at work: judged by the task arms (CURRENT=4), with a note,
          #           from Step 4 up only.
          printf "evidence-gate: judged by row %s's task arms (run at current: %s)\n" \
            "$_EG_RID" "$CURRENT" >&2
          CURRENT=4
          #           A substituted step is not a pointer step: Step 4 is on POINTER_STEPS, and the arms the note announces
          #           must run.
          _EG_SUBSTITUTED=1
        fi
        ;;
    esac
  fi
fi

# At 15 the evidence of a step is asked where it is held: the approval of the step before, the branch and base,
# the regression proof, the adrs: line, the landing and trees gone, the delivery and a deploy.

_eg_v15_approved() {  # <key> -> 0 an approval of <key> stands, 1 none; a fold that fails is refused
  _proof_ask "$PLAN" reader_q_approved "$PLAN" "$1" >/dev/null
  case $? in 0) return 0 ;; 1) return 1 ;; *) _eg_v15_unreadable ;; esac
}
_eg_v15_step_asks() {
  local n="${CURRENT%[ab]}" st v p r miss=""
  case "$n" in
    1|2|3) _eg_v15_approved "step$((n - 1))" || _eg_v15_ask "Step $((n - 1))'s approval (the log holds none)" ;;
    4) [ -n "$(frontmatter_get working-branch)" ] && [ -n "$(frontmatter_get base-sha)" ] \
         || _eg_v15_ask "Step 4's branch and base: the header's working-branch: and base-sha:" ;;
    5) [ "$(plan_regression "$PLAN")" = no ] || [ -n "$(_proof_last_read "$(proof_run_plan "$PLAN")" regression head)" ] \
         || _eg_v15_ask "Step 5's regression: a proof of the whole run (proof-add regression)" ;;
    7) v="$(frontmatter_get adrs)"
       case "$v" in
         none|'none '|'') miss=1 ;;
         none*) : ;;
         *) for p in $(printf '%s' "$v" | tr ',' ' '); do [ -f "$DOCS_ROOT/$p" ] || [ -f "$BIONIC_ROOT/$p" ] || miss=1; done ;;
       esac
       [ -z "$miss" ] || _eg_v15_ask "Step 7's document: the header's adrs: naming records that stand, or none with its reason" ;;
    8) st="$(_run_place "$PLAN")" || _eg_v15_unreadable
       for r in $(plan_read_rows "$PLAN" Tasks 2>/dev/null | awk -F'\t' '{ id = ""; k = ""; for (i = 1; i <= NF; i++) { if ($i ~ /^id=/) id = substr($i, 4); if ($i ~ /^kind=/) k = substr($i, 6) } if (k == "integrate") print id }'); do
         miss="${miss:-1}"; v="$(_proof_ask "$PLAN" reader_q_status "$PLAN" "$r")"; [ "${v#*state=landed}" = "$v" ] || miss=0
       done
       if plan_parked_why "$PLAN" >/dev/null 2>&1; then miss=0
       elif [ "$miss" = 0 ]; then
         #          A landing stands for a merge only while the merge reads over the integration branch as last fetched.
         v="$( { . "$BIONIC_LIB/plan.sh" && . "$BIONIC_LIB/line.sh"; } >/dev/null 2>&1 \
                 || { printf 'unread\t-\t-\tlib/line.sh cannot be loaded'; exit 2; }
               [ -n "$(plan_integration_branch "$PLAN")" ] || exit 0
               line_merge_seen "$PLAN" "$BIONIC_ROOT")" \
           || _eg_v15_ask "Step 8's merge: the integrate row's landing, with no merge read: $(printf '%s' "$v" | cut -f4)"
       fi
       [ "${miss:-0}" = 0 ] || _eg_v15_ask "Step 8's merge: the integrate row's landing"
       v="$(_proof_ask "$PLAN" _eg_v15_trees "$PLAN")" || _eg_v15_unreadable
       for p in $v; do [ ! -e "$BIONIC_ROOT/$p" ] || _eg_v15_ask "Step 8's trees: $p still stands"; done
       case "$st" in *$'\ncleanup=n/a'*) : ;;
         *$'\ncleanup='*$'\ntmp-wiped='*$'\ntasks-completed='*) : ;;
         *) _eg_v15_ask "Step 8's cleanup, tmp-wiped and tasks-completed, given to its step by close-out" ;; esac ;;
    9) st="$(_run_place "$PLAN")" || _eg_v15_unreadable
       case "$st" in *state=delivered*) : ;; *) _eg_v15_ask "Step 9's delivery, given to its step by close-out" ;; esac
       if deploy_target_named; then
         for v in deployed verified monitored; do case "$st" in *$'\n'"$v="*) : ;; *) miss="${miss:+$miss, }$v" ;; esac; done
         [ -z "$miss" ] || _eg_v15_ask "Step 9's $miss, given to its step by close-out (deploy_target is named)"
       fi ;;
  esac
}
_eg_v15_trees() {  # <plan> -> each path the run's latest tree events name, one per line; asked through _proof_ask
  local t; t="$(reader_trees "$1")" || return 2
  printf '%s\n' "$t" | awk -F'|' "$_READER_AWK"'{ p = line_kv("path") } p != "" { print p }'
}

_eg_v15_step_asks

# validate_requirements_pointer: from current 2 the requirements file the header names is on disk (rigor double,
# multi_agent true, wave or epic).
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
validate_requirements_pointer() {
  local current_num raw
  case "$SCALE" in wave|epic) : ;; *) return 0 ;; esac
  [ "$(rigor_level "$RIGOR")" = double ] || return 0
  [ "$MULTI_AGENT" = "true" ] || return 0
  current_num="${CURRENT%[ab]}"
  [ "$current_num" -ge 2 ] 2>/dev/null || return 0
  if [ "$SCALE" = epic ]; then
    raw="specs/$(frontmatter_get epic)/epic.spec.md"
    case "$raw" in specs//*) raw="the header's epic:, which names its spec" ;; esac
  else
    raw="specs/$(frontmatter_get epic)/$(frontmatter_get wave).requirements.md"
    case "$raw" in specs//*|*/.requirements.md) raw="the header's epic: and wave:, which name them" ;; esac
  fi
  [ -f "$DOCS_ROOT/$raw" ] || _eg_v15_ask "Step 1's requirements: $raw"
  return 0
}

validate_requirements_pointer

# A pointer step records a link or a path and needs no shape check; Step 4 with use_worktree=true falls through.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
POINTER_STEPS="1 2 3 4"  # Step 6 must reach dispatch for the matrix prefix check

# The matrix: validate_matrix at current 5 and as a prefix check at 6 to 9. At 5 a pending or blocked row skips
# its keys; a row owed later keeps that until its step (matrix_row_deferred).
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]

# The Step 4 arms, called before the pointer-step exit; validate_net_zero runs after them, at every step.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
validate_approved_by
validate_fails_when
validate_prototype_no_matrix_row
validate_net_zero

# The pointer-step exit. A substituted step never takes it: the shape check below is the arm set the task owes.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
for _ps in $POINTER_STEPS; do
  [ "$CURRENT" = "$_ps" ] || continue
  if [ "$_ps" = "4" ] && { [ "$USE_WORKTREE" = "true" ] || [ "${_EG_SUBSTITUTED:-0}" = "1" ]; }; then
    break  # fall through to the Step-4 worktree shape check below
  fi
  _eg_v15_refuse
  exit 0
done

# block_matrix <fact> <fix> <observation> <repair> refuses with fact and fix as the user line; the step, the
# observation, the plan path and the repair go to detail. The shim stages the edit-then-commit note.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
block_matrix() {  # <fact> <fix> <observation> <repair prose>
  refuse exit2 commit "$1" "$2" "canonical-sdlc step ${CURRENT} — $3
Plan: $PLAN
Fix: $4"
}

matrix_is_placeholder() {
  is_placeholder_value "$1"
}

# _eg_matrix_once -> the one matrix_load of this judgment, the evidence review read at the working branch head,
# held for the walk arm and the matrix arm, with its exit.
_eg_matrix_once() {
  local head
  [ -z "${_EG_MATRIX_RC:-}" ] || return "$_EG_MATRIX_RC"
  head="$(proof_branch_head "$PLAN" "$BIONIC_ROOT" 2>/dev/null)" || head=""
  matrix_load "$PLAN" "$head"; _EG_MATRIX_RC=$?
  return "$_EG_MATRIX_RC"
}

validate_matrix() {
  local rows ac tier status ev aud key val deferred row_is_waived ev_abs ucv owed live_exit

  if ! _eg_matrix_once; then
    block_matrix "the run's facts could not be read" "run the commit again" \
      "the run's facts could not be read, so no criterion's state can be judged." \
      "run the commit again; if it is refused the same way, the run's log or its record cannot be read: bash payload/scripts/reader.sh <plan> step names why."
  fi
  if [ -z "$MATRIX_CELLS" ]; then
    block_matrix "this plan has no verification matrix yet" "add one row per criterion" \
      "the Verify gate requires the run's criteria: a '## Test design' row per criterion, read in the spec the plan's spec: line names, or in the plan's own table." \
      "add the '## Test design' table to the spec, one row per criterion. See canonical-sdlc/SKILL.md Step 5."
  fi

  rows="$(matrix_table_rows)"
  while IFS=$'\037' read -r ac tier status ev aud ucv row_is_waived; do
    [ -n "$ac" ] || continue
    aud="$(placeholder_cell "$aud")"
    #     The tier comes from the test type of the Test design, through the scale profile.
    case "$tier" in T[0-4]) ;; *)
      block_matrix "${ac}'s tier is unknown" "use T0 through T4" \
        "criterion '${ac}' has an invalid tier '${tier}' (want T0..T4: a test type of static, unit, hermetic, live or human)." \
        "set the criterion's test type to one of static, unit, hermetic, live, human." ;;
    esac
    #     The evidence of a criterion is its discharging proof, its confirmation the approval naming it. A row not
    #     yet owed (deferred) owes neither the per-tier keys nor the auditor arm.
    # [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
    deferred=0
    _matrix_owing "$PLAN" "$ac"
    matrix_row_deferred "$PLAN" "$_MO_STEP" "$CURRENT" "$status" "$_MO_OPEN" && deferred=1
    if [ "$row_is_waived" = "1" ]; then
      :
    elif [ "$CURRENT" = "5" ] && { [ "$status" = "pending" ] || [ "$status" = "blocked" ]; }; then
      #       A row still being discharged owes its keys on the advance to 6, not at 5.
      :
    elif [ "$deferred" = "1" ]; then
      :
    else
      live_exit=""
      case "$status" in pending|blocked) live_exit="$(matrix_live_row_exit "$ac")" ;; esac
      for key in $(keys_for_tier "$tier"); do
        #         A user confirmation with no approval naming it is owed from the merge advance: the card collects it.
        if [ "$_EG_V15" = 1 ] && [ "$key" = user-confirmed ] && [ -z "$ucv" ] && [ "${CURRENT%[ab]}" -lt 8 ] 2>/dev/null; then
          continue
        fi
        if [ "$key" = user-confirmed ] && [ -z "$ucv" ] \
           && matrix_row_awaits "$tier" "$status" "$aud" "$ucv" "$row_is_waived"; then
          block_matrix "${ac} awaits its person's confirmation" "its person confirms it at release" \
            "criterion '${ac}' (${tier}) is proved and no approval names it, at step ${CURRENT}: from the merge it waits on its person's confirmation, which no agent gives." \
            "needs: the user — their confirmation at the release card: reply <n> confirm, <n> being the decision the card gives ${ac}."
        fi
        case "$key" in evidence) val="$ev" ;; user-confirmed) val="$ucv" ;; *) val="" ;; esac
        if [ -z "$val" ]; then
          block_matrix "row ${ac} has no ${key} evidence" "record it, or waive the row" \
            "matrix row '${ac}' (${tier}) is missing evidence key '${key}' in its AC block." \
            "${live_exit:-add '${key}: <evidence>' to the '${ac}:' block, or waive the row via the Waiver Protocol.}"
        fi
        val="${val#"${val%%[![:space:]]*}"}"; val="${val%"${val##*[![:space:]]}"}"
        if [ -z "$val" ]; then
          block_matrix "${ac}'s ${key} evidence is blank" "record it, or waive the row" \
            "matrix row '${ac}' (${tier}) evidence key '${key}' is empty." \
            "${live_exit:-record the evidence for '${key}' in the '${ac}:' block, or waive the row.}"
        fi
        if matrix_is_placeholder "$val"; then
          block_matrix "${ac} has placeholder ${key} evidence" "record what actually ran" \
            "matrix row '${ac}' (${tier}) evidence key '${key}' is a placeholder (\"${val}\")." \
            "${live_exit:-replace '${key}' with the real evidence before committing.}"
        fi
        #         A tier 3 or 4 field cannot be self-written n/a, in any case: that downgrade is the user to make.
        # [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
        case "$tier" in
          T3|T4)
            case "$val" in
              [nN]/[aA]|[nN]/[aA]:*)
                _eg_owe "waive:${ac}" "waiver: row ${ac}" "commit refused — ${ac} calls its ${key} evidence n/a, a live tier; waive the row with: session-poker.sh waive ${ac} '<your words>' '<why>'"
                block_matrix "${ac} calls its ${key} evidence n/a" "record it, or waive the row" \
                  "matrix row '${ac}' (${tier}) key '${key}' is a self-written 'n/a' on a live tier." \
                  "a live-tier field cannot be n/a — downgrade the row via the Waiver Protocol (record 'waiver: <user> <date> <reason>'), a user decision." ;;
            esac ;;
        esac
        #         evidence: must resolve to a real file under record/ by the rule of resolve_walk_path, with .. refused.
        #         It is the last key, so a missing user-confirmed is refused first.
        # [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
        if [ "$key" = "evidence" ]; then
          #           A trailing note after the first space-em-dash-space is dropped before any test.
          # [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
          case "$val" in
            *" — "*) val="${val%% — *}" ;;
          esac
          #           One path per criterion: a ; is refused with the rule, ahead of the file tests.
          # [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
          case "$val" in
            *\;*)
              block_matrix "evidence: names more than one path" "one path under record/ per AC" \
                "matrix row '${ac}' evidence '${val}' names more than one path (the value carries a ';')." \
                "the '${ac}:' block's evidence key takes exactly ONE path under record/. Cite the one file that proves this criterion; a second artifact belongs inside that file, or in its own AC row." ;;
          esac
          case "/$val/" in */../*)
            block_matrix "${ac}'s evidence path climbs out of record/" "name it under record/" \
              "matrix row '${ac}' evidence '${val}' climbs out of the record directory and so does not resolve under ${DOCS_ROOT}/record/." \
              "point '${ac}:' evidence at a path under record/, e.g. 'evidence: record/<wave>/evidence/${ac}.md'." ;;
          esac
          ev_abs=$(resolve_walk_path "$val")
          case "$ev_abs" in
            "$DOCS_ROOT"/record/*) : ;;
            *)
              block_matrix "${ac}'s evidence sits outside record/" "move it into record/" \
                "matrix row '${ac}' evidence '${val}' does not resolve under ${DOCS_ROOT}/record/ (resolved to ${ev_abs})." \
                "move the proof file into <docs-root>/record/ and point '${ac}:' evidence there." ;;
          esac
          if [ ! -f "$ev_abs" ]; then
            block_matrix "${ac}'s evidence names no real file" "write the proof file there" \
              "matrix row '${ac}' evidence '${val}' is named but no file exists at ${ev_abs}." \
              "write the proof for '${ac}' to that path before discharging the row."
          fi
        fi
      done
    fi
    #     From Step 6 a verdict, from Step 8 a ruling, at double rigor (matrix_row_owes, as the judge asks it). A
    #     standing REFUTED or UNVERIFIABLE on a confirmed tier-4 row is refused naming the finding, not the attribution.
    # [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
    if matrix_auditor_required \
       && owed=$(matrix_row_owes "$CURRENT" "$tier" "$status" "$aud" "$ucv" "$row_is_waived" "$deferred"); then
      if [ "$tier" = "T4" ]; then
        if user_confirmed_attributed "$ucv"; then
          _eg_owe "waive:${ac}" "waiver: row ${ac}" "commit refused — the auditor's finding on ${ac} stands ('${aud}'); settle it with the auditor, or waive the row with: session-poker.sh waive ${ac} '<your words>' '<why>'"
          block_matrix "the auditor's finding on ${ac} stands" "settle it with the auditor" \
            "matrix row '${ac}' (T4) carries a well-formed 'user-confirmed:', but the independent auditor's standing verdict on it is '${aud}', at step ${CURRENT}." \
            "a user's confirmation does not overturn an auditor's finding — it replaces the WAIVER a T4 row used to need, not the audit. Resolve the '${aud}' verdict (re-run the audit and record CONFIRMED, or clear the cell if the finding was withdrawn), or waive the row."
        fi
        block_matrix "${ac} says confirmed but names nobody" "name who confirmed it, and when" \
          "matrix row '${ac}' (T4) auditor verdict is '${aud:-empty}', not CONFIRMED, and its 'user-confirmed:' names no attributed user, at step ${CURRENT}." \
          "record the user's own confirmation as 'user-confirmed: <user> <date> <what they confirmed>' in the '${ac}:' block — a T4 row is ruled on that, no waiver needed. An unattributed or agent-written claim is not one."
      fi
      if [ "$owed" = verdict ]; then
        block_matrix "the auditor has not confirmed ${ac}" "get the auditor's verdict on it" \
          "matrix row '${ac}' has no auditor verdict: the cell is '${aud:-empty}', not CONFIRMED, REFUTED or UNVERIFIABLE, at step ${CURRENT}." \
          "from Step 6 the independent auditor gives every non-waived row a verdict; a REFUTED or UNVERIFIABLE row is ruled at the merge advance, on the release approval card. Record the auditor's verdict, or else needs: the user — a waiver at the release card: reply <n> waive, <n> being the decision the card gives ${ac}."
      fi
      block_matrix "the auditor has not confirmed ${ac}" "get the auditor to confirm it" \
        "matrix row '${ac}' auditor verdict is '${aud:-empty}', not CONFIRMED, at step ${CURRENT}." \
        "from Step 8 every row is ruled: the independent auditor CONFIRMS it, the row is waived (the release approval card puts it), or a T4 row carries its user's attributed confirmation. Short of a CONFIRMED verdict, needs: the user — a waiver at the release card: reply <n> waive, <n> being the decision the card gives ${ac}."
    fi
  done <<< "$rows"

}

# walk_mode: walk: exempt makes the walk arm inert; required, absent or any other value arms it.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
walk_mode() {
  case "$(frontmatter_get walk)" in
    exempt) echo exempt ;;
    *)      echo required ;;
  esac
}

# resolve_walk_path: absolute as written, record/... against the docs root, else against the project root.
# The caller checks containment.
resolve_walk_path() {  # $1 = raw walk-artifact value
  case "$1" in
    /*)       printf '%s\n' "$1" ;;
    record/*) printf '%s/%s\n' "$DOCS_ROOT" "$1" ;;
    *)        printf '%s/%s\n' "$BIONIC_ROOT" "$1" ;;
  esac
}

# validate_walk_artifact: at current 5 to 9, once any criterion is discharged, the newest walk proof must name a
# record. Waived rows do not trigger it.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
validate_walk_artifact() {
  local discharged raw abs c2 c3
  case "${CURRENT%[ab]}" in 5|6|7|8|9) : ;; *) return 0 ;; esac
  [ "$(walk_mode)" = required ] || return 0
  #   A load that fails arms the walk gate rather than reading as nothing discharged.
  [ -n "${MATRIX_CELLS:-}" ] || _eg_matrix_once || matrix_load "$PLAN" || discharged=1
  if [ -z "${discharged:-}" ]; then
    discharged=0
    while IFS=$'\037' read -r _ c2 c3 _; do [ "$c2" != discharged ] || [ "$c3" = waiver ] || discharged=$((discharged + 1)); done <<< "${MATRIX_CELLS:-}"
  fi
  [ "$discharged" -gt 0 ] || return 0

  #   The walk is the newest walk proof of the run; the verb registers it only after parsing its verdict table.
  raw="$(_proof_last_read "$(proof_run_plan "$PLAN")" walk evidence)" || raw=""
  if [ -z "$raw" ]; then
    block_matrix "rows are discharged with no walk recorded" "walk it, then register it" \
      "the walk gate: matrix rows are discharged but the run holds no walk proof, and the Step 5 evidence has no 'walk-artifact:' line." \
      "run the walk first and register its record: session-poker.sh proof-add walk record/<file>.md. Frontmatter 'walk: exempt' is the only way past this arm, and it is a Step-0 decision."
  fi

  #   A .. component is refused, not normalized.
  case "/${raw//$'\n'//}/" in */../*)
    block_matrix "the walk file's path climbs out of record/" "name it under record/" \
      "the walk gate: walk-artifact '${raw}' climbs out of the record directory and so does not resolve under ${DOCS_ROOT}/record/." \
      "name the walk narration relative to the docs root, e.g. 'walk-artifact: record/<file>.md'." ;;
  esac
  abs=$(resolve_walk_path "$raw")
  case "$abs" in
    "$DOCS_ROOT"/record/*) : ;;
    *)
      block_matrix "the walk file sits outside record/" "move it into record/" \
        "the walk gate: walk-artifact '${raw}' does not resolve under ${DOCS_ROOT}/record/ (resolved to ${abs})." \
        "move the walk narration into <docs-root>/record/ and name it there, e.g. 'walk-artifact: record/<file>.md'." ;;
  esac
  if [ ! -f "$abs" ]; then
    block_matrix "no file exists where the walk should be" "write the walk narration there" \
      "the walk gate: walk-artifact '${raw}' is named in the Step 5 evidence but no file exists at ${abs}." \
      "write the walk narration to that path before discharging any matrix row (and do not delete it afterwards — the arm re-checks at every later step)."
  elif [ ! -s "$abs" ]; then
    block_matrix "the walk file is empty" "narrate what you drove" \
      "the walk gate: walk-artifact '${raw}' is named in the Step 5 evidence but the file is empty at ${abs}." \
      "write real narration into the walk artifact before discharging any matrix row — an empty file is not a walk."
  fi
  return 0
}

# The environments arm: a declared environments: line needs the newest walk proof to cover each non-fog entry,
# and each fog entry to name a cure. At current 5 to 9.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
env_split_entries() {  # $1 = raw `environments:` value -> "name<TAB>descriptor" lines
  printf '%s\n' "$1" | awk '
    {
      n = split($0, parts, /[ \t]*·[ \t]*/)
      for (i = 1; i <= n; i++) {
        entry = parts[i]
        gsub(/^[ \t]+|[ \t]+$/, "", entry)
        if (entry == "") continue
        name = entry
        sub(/[ \t]*\(.*/, "", name)
        desc = entry
        sub(/^[^(]*\(/, "", desc)
        sub(/\)[ \t]*$/, "", desc)
        if (name != "") print name "\t" desc
      }
    }'
}

# log_finding_quiet: the audit line of log_finding without the stderr echo, for the opt-in key absent.
# [INSTRUMENT]
log_finding_quiet() {  # $1=check-id  $2=detail
  local f
  if f=$(audit_path "$(audit_root)"); then
    local line="- $(iso_now) evidence-gate $1: $2 ($PLAN)"
    { [ -d "${f%/*}" ] || mkdir -p "${f%/*}" 2>/dev/null; } && printf '%s\n' "$line" >> "$f" 2>/dev/null
  fi
  return 0
}

_eg_v15_walk_envs() {  # <plan> -> the newest walk proof's environments= field, read by `proof_take`; asked through _proof_ask
  reader_kept_read "$1" state "$_PROOF_TAKE_AWK"'$1 == "proof" && proof_take(F, split($0, F, "|")) && PROOF_KIND == "walk" { e = line_kv("environments") } END { print e }'
}
validate_environments() {
  local raw entries name desc cure covered_names fog_names fog_missing_cure
  local covered_line covered_norm missing claimed_fog claimed_undeclared
  case "${CURRENT%[ab]}" in 5|6|7|8|9) : ;; *) return 0 ;; esac
  raw=$(frontmatter_get environments)
  if [ -z "$raw" ]; then
    log_finding_quiet environments "no 'environments:' declared in frontmatter — the covered/fog check is a no-op"
    return 0
  fi

  entries=$(env_split_entries "$raw")
  covered_names=""
  fog_names=""
  fog_missing_cure=""
  while IFS=$'\t' read -r name desc; do
    [ -n "$name" ] || continue
    case "$desc" in
      fog*)
        fog_names="${fog_names:+$fog_names }$name"
        cure=""
        case "$desc" in
          *cure:*) cure=$(printf '%s' "$desc" | sed -E 's/^.*cure:[[:space:]]*//' | sed -E 's/[[:space:]]+$//') ;;
        esac
        [ -n "$cure" ] || fog_missing_cure="${fog_missing_cure:+$fog_missing_cure }$name"
        ;;
      *)
        covered_names="${covered_names:+$covered_names }$name"
        ;;
    esac
  done <<< "$entries"

  if [ -n "$fog_missing_cure" ]; then
    block_matrix "a fog environment names no way to cover it" "say how it gets covered" \
      "environments: fog entry with no cure named: ${fog_missing_cure} (declared: '${raw}')." \
      "name each fog environment's cure in the frontmatter, e.g. '<name> (fog — cure: <how it gets covered>)'."
  fi

  if [ -n "$covered_names" ]; then
    covered_line="$(_proof_ask "$(proof_run_plan "$PLAN")" _eg_v15_walk_envs "$PLAN")" || _eg_v15_unreadable
    [ -n "$covered_line" ] || { _eg_v15_ask "Step 5's environments covered: the walk's proof names none (proof-add walk <record> --environments <names>)"; return 0; }
    covered_norm=$(printf '%s' "$covered_line" | tr ',' ' ' | tr -s '[:space:]' ' ')
    missing=""
    for name in $covered_names; do
      case " $covered_norm " in
        *" $name "*) : ;;
        *) missing="${missing:+$missing }$name" ;;
      esac
    done
    if [ -n "$missing" ]; then
      block_matrix "a declared environment went uncovered" "cover it, or mark it fog" \
        "environments-covered '${covered_line}' omits declared environment(s): ${missing} (declared covered set: ${covered_names}; fog: ${fog_names:-none})." \
        "run the Step-5 regression on every declared non-fog environment and list it in 'environments-covered:', or move it to a fog entry naming its cure."
    fi

    #     The other direction: a covered name must be declared and not fog.
    claimed_fog=""
    claimed_undeclared=""
    for name in $covered_norm; do
      case " $covered_names " in *" $name "*) continue ;; esac
      case " $fog_names " in
        *" $name "*) claimed_fog="${claimed_fog:+$claimed_fog }$name"; continue ;;
      esac
      claimed_undeclared="${claimed_undeclared:+$claimed_undeclared }$name"
    done
    if [ -n "$claimed_fog" ]; then
      block_matrix "a fog environment is claimed as covered" "drop it, or test it there" \
        "environments-covered '${covered_line}' claims coverage of environment(s) this plan declares as FOG: ${claimed_fog} (fog: ${fog_names:-none})." \
        "a fog entry means NOT covered — either drop the name from 'environments-covered:', or run the Step-5 regression there and move it out of fog in the frontmatter."
    fi
    if [ -n "$claimed_undeclared" ]; then
      block_matrix "the covered list names an undeclared environment" "declare it, or drop it" \
        "environments-covered '${covered_line}' names environment(s) the frontmatter never declared: ${claimed_undeclared} (declared: '${raw}')." \
        "declare the environment in the frontmatter's 'environments:' list, or drop it from 'environments-covered:' — the covered set is a subset of the declared one."
    fi
  fi
  return 0
}

# validate_dispatch_ledger, for scale wave or task, rigor double, multi_agent true: no Tasks section is refused,
# no rows satisfies, each row meets units_validate and units_findings.
# [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
validate_dispatch_ledger() {
  case "$SCALE" in wave|task) : ;; *) return 0 ;; esac
  [ "$(rigor_level "$RIGOR")" = double ] || return 0
  [ "$MULTI_AGENT" = "true" ] || return 0

  local rows id findings l w v un=""
  #   Presence is asked of the section (plan_read_heading), not of the table, so a prose line under it satisfies.
  if ! plan_read_heading "$PLAN" Tasks >/dev/null; then
    _eg_detail="canonical-sdlc double multi_agent ${SCALE} plan has no '## Tasks' dispatched-task ledger section.
Plan: $PLAN
Fix: add a '## Tasks' section (a header plus a 'none dispatched' line is fine); the orchestrator appends one row per dispatched task-shaped unit (D7)."
    refuse exit2 commit "this wave plan has no '## Tasks' ledger" "add a '## Tasks' section" "$_eg_detail"
  fi
  rows="$(units_rows "$PLAN")" || return 0
  [ -n "$rows" ] || return 0
  # [WALL: tests/canonical-sdlc-evidence-gate.test.sh]
  findings="$(units_findings "$PLAN" "$(_eg_roster_path)")"
  while IFS= read -r l; do
    read -r w id v <<< "$l"
    case "$w" in
      evidence) _eg_v15_ask "${id}'s landing or launch, which the run's log does not hold as its row reads" ;;
      launch) case "$l" in "launch "[!\ ]*\ *) v="${l#launch }"; v="${v#*\ }" ;; *) v="$l" ;; esac; un="$un$id: $v"$'\n' ;;
    esac
  done <<< "$findings"
  refuse_unlaunched_rows "$un"
  return 0
}

# validate_merge_target: log-only. At the integrate step, a mismatch between this plan integration branch and the
# one its epic plan declares logs a finding; fail-open.
# [INSTRUMENT]
validate_merge_target() {
  local epic epic_plan epic_branch this_branch
  epic=$(frontmatter_get epic)
  [ -n "$epic" ] || return 0
  epic_plan="$DOCS_ROOT/plans/$epic/epic.plan.md"
  [ -r "$epic_plan" ] || return 0
  #   [INSTRUMENT]
  wall_libs evidence-gate plan.sh || return 0
  epic_branch=$(plan_integration_branch "$epic_plan")
  [ -n "$epic_branch" ] || return 0
  this_branch=$(plan_integration_branch "$PLAN")
  if [ -n "$this_branch" ] && [ "$this_branch" != "$epic_branch" ]; then
    log_finding merge-target "plan integration-branch '$this_branch' != epic '$epic' integration-branch '$epic_branch'"
  fi
  return 0
}

INTEGRATE_STEP=8

dispatch() {
  [ -z "${BIONIC_COUNT:-}" ] || printf 'gate dispatch\n' 2>/dev/null >>"$BIONIC_COUNT" || :
  validate_dispatch_ledger
  #   The walk and environments, then the reviews and the floor, then what the log lacks; the criteria last.
  case "${CURRENT%[ab]}" in 5|6|7|8|9)
    [ "$(walk_mode)" = exempt ] || validate_walk_artifact
    validate_environments ;;
  esac
  [ "$CURRENT" = "$INTEGRATE_STEP" ] && validate_merge_target
  case "${CURRENT%[ab]}" in 6|7|8|9) _eg_refuse_readings "the run" "$RIGOR"; _eg_refuse_floor_absent "the run" ;; esac
  _eg_v15_refuse
  case "${CURRENT%[ab]}" in 5|6|7|8|9) validate_matrix ;; esac
  return 0
}

dispatch
exit 0
}

# _eg_body -> the whole judgment of one commit. A pass holding the shared reads (_EG_PRELUDE_HELD, never
# inherited) runs the arms alone.
_eg_body() {
  _wg_own _EG_PRELUDE_HELD || _eg_prelude
  _eg_arms
}

# wall_farm_out_reminder: long main-thread commands are denied with a redirect to a role; production-shaped ones
# get one nudge per class per session; tier-1 and tier-2 events log one audit line. Stdout JSON only. A
# non-empty agent_type is a subagent: silent.
# [WALL: tests/farm-out-reminder.test.sh]
wall_farm_out_reminder() {  # <event> -> 0 nothing · 1 nudge · 2 deny
  local AGENT_TYPE TOOL_NAME CMD
  AGENT_TYPE=$(bionic_jq .agent_type);   [ -n "$AGENT_TYPE" ] && return 0
  TOOL_NAME=$(bionic_jq .tool_name);     [ "$TOOL_NAME" = "Bash" ] || return 0
  CMD="$COMMAND";                        [ -n "$CMD" ] || return 0

  #   The classifier is sourced here: a missing cmd-class.sh steps this wall aside, never the fail-closed ones.
  wall_libs farm-out-reminder cmd-class.sh || return 0

# The root and session come from lib/context.sh, asked once in hooks/bash-walls.sh; an empty session id ends
# this wall before any state path is formed.

# Engagement first, above the run predicate and above the FARM_OUT_ALLOW override: an override of a wall that
# was never going to fire is noise in the audit stream.

# No run predicate: the nudge needs no plan, and Steps 0 to 3 need it most.

local MODE FLAT SAFE_FLAT TARGET CLASS ROLE CHAIN_COUNT CHAIN_ROLE
local _cfg _seg
MODE="block"
if [ -f "$BIONIC_ROOT/.bionic/config.yaml" ]; then
  _cfg=""
  while IFS= read -r _seg || [ -n "$_seg" ]; do
    case "$_seg" in farm-out-mode:*) _cfg="${_seg#farm-out-mode:}"; break ;; esac
  done 2>/dev/null < "$BIONIC_ROOT/.bionic/config.yaml"
  _cfg="${_cfg//$'\r'/}"; _cfg="${_cfg#"${_cfg%%[![:space:]]*}"}"; _cfg="${_cfg%"${_cfg##*[![:space:]]}"}"
  case "$_cfg" in block|advisory|off) MODE="$_cfg" ;; esac
fi
[ "$MODE" = "off" ] && return 0

_wall_flatten "$CMD"; FLAT="$_WALL_FLAT"

log_event() {  # $1=event $2=class
  #   No command-derived text in the audit line: a length bound is not a sanitizer.
  local f
  if f=$(audit_path "$BIONIC_ROOT"); then
    local line="- $(iso_now) farm-out $1: class=$2 mode=$MODE"
    mkdir -p "${f%/*}" 2>/dev/null && printf '%s\n' "$line" >> "$f" 2>/dev/null
  fi
  echo "farm-out [$1] class=$2" >&2
  return 0
}

# [WALL: tests/farm-out-reminder.test.sh]
emit_deny() {  # $1=class $2=role
  #   Deny mode exits 0 with the JSON verdict. The first fix is the short limit, only when the call given it passes.
  local _fix="dispatch it with the Agent tool"
  _fo_short_can
  if [ "$_FO_SHORT_CAN" = 1 ]; then
    _fix="timeout ≤${_FO_SHORT_MS} ms, or dispatch it"
    #   A call refused for a timeout under the floor is told the floor.
    [ "$_FO_SHORT_WHY" != tooshort ] || _fix="timeout ≥${_FO_SHORT_FLOOR_MS} ms, or dispatch it"
  fi
  fold_block deny run "this command belongs in a subagent" "$_fix" \
    "$(deny_reason "$1" "$2")"
  return 2
}

emit_nudge() {  # $1=class $2=role
  #   The model channel goes through fold_context, so several walls make one JSON document on stdout.
  fold_context "farm-out checkpoint: $1-class command on the main thread — production-shaped work belongs in a subagent. Fix: dispatch via Agent(subagent_type: $2) when you can. This protects your own context budget; a stuck orchestrator cannot process completions. Advisory only."
  return 1
}

# scrub_secrets: a hex run of 32 or more, and a KEY=, TOKEN= or SECRET= assignment, are scrubbed.
scrub_secrets() {  # stdin → stdout
  sed -E -e 's/[A-Fa-f0-9]{32,}/[REDACTED]/g' \
         -e 's/([A-Za-z0-9_]*(KEY|TOKEN|SECRET)=)[^[:space:]]+/\1[REDACTED]/g'
}

deny_reason() {  # $1=class $2=role
  #   Scrub before truncating, so a cut cannot leave a hex prefix under the threshold.
  local safe lead=""; safe=$(printf '%s' "$FLAT" | scrub_secrets | cut -c1-120)
  case "$_FO_SHORT_WHY" in
    background) lead="run it in the foreground, without the trailing &: a command the shell backgrounds escapes the shim that stops a short call at its limit" ;;
    tooshort)   [ "$_FO_SHORT_CAN" != 1 ] || lead="give this Bash call a timeout of $_FO_SHORT_FLOOR_MS to $_FO_SHORT_MS ms; under $_FO_SHORT_FLOOR_MS ms the command could not be stopped, and say why, before the harness's own timeout" ;;
    *) [ "$_FO_SHORT_CAN" != 1 ] ||
         lead="give this Bash call a timeout of at most $_FO_SHORT_MS ms; it then runs here and is stopped at that limit" ;;
  esac
  [ -z "$lead" ] || lead="$lead — a run that needs longer belongs in a subagent: "
  printf '%s' "farm-out checkpoint: this $1-class command doesn't belong on the orchestrator thread unless it is short (a stuck orchestrator is unavailable and cannot process subagent completions — this protects your own context budget). Fix: ${lead}dispatch it — Agent(subagent_type: $2, prompt carrying the command from this tool call): $safe — scrubbed and truncated for the log; the agent returns the result summary. If this genuinely cannot be dispatched (needs this session's state), re-run prefixed FARM_OUT_ALLOW=1 — the override is sanctioned and audited."
}

_fo_short_limit() {  # -> sets _FO_SHORT_MS from `farm-out-short-ms:`, default 120000
  #   The first farm-out-short-ms line decides; anything but a whole number of up to nine digits is the default.
  #   0, or any value under the floor, makes no call short.
  local _l _v _f="$BIONIC_ROOT/.bionic/config.yaml"
  _FO_SHORT_MS=120000
  [ -f "$_f" ] || return 0
  while IFS= read -r _l || [ -n "$_l" ]; do
    case "$_l" in
      farm-out-short-ms:*)
        _v="${_l#farm-out-short-ms:}"; _v="${_v//$'\r'/}"
        _v="${_v#"${_v%%[![:space:]]*}"}"; _v="${_v%"${_v##*[![:space:]]}"}"
        case "$_v" in
          ''|*[!0-9]*) : ;;
          *) [ "${#_v}" -gt 9 ] || _FO_SHORT_MS=$((10#$_v)) ;;
        esac
        [ "$_FO_SHORT_MS" -ge "$_FO_SHORT_FLOOR_MS" ] || _FO_SHORT_MS=0
        return 0 ;;
    esac
  done < "$_f"
  return 0
}

_FO_SHORT_FLOOR_MS=6000
_fo_short_pass() {  # [<timeout ms>] -> 0 when this call is short
  local _t="${1-}"
  WALL_SHORT_KILL_AFTER=""
  [ $# -gt 0 ] || _t="$(bionic_jq .tool_input.timeout)"
  case "$_t" in ''|*[!0-9]*) return 1 ;; esac
  [ "${#_t}" -le 9 ] || return 1
  _t=$((10#$_t))
  [ "$_t" -gt 0 ] && [ "$_t" -le "$_FO_SHORT_MS" ] || return 1
  #   A suite passes only if the wrap can carry the kill; under the floor it is refused with the floor as its fix.
  if [ "$_t" -ge "$_FO_SHORT_FLOOR_MS" ]; then
    WALL_SHORT_KILL_AFTER=$((_t / 1000 - 5))
    _bsg_wrap_text no && return 0
    WALL_SHORT_KILL_AFTER=""
    _FO_SHORT_WHY="$_BSG_WRAP_WHY"
    [ "$_FO_SHORT_WHY" = class ] || return 1
  else
    _FO_SHORT_WHY=tooshort
    [ -r "$BIONIC_LIB/cmd-class.sh" ] || return 1
    wall_libs background-suite-guard cmd-class.sh || return 1
    _wall_class_read "$COMMAND"
    [ "$_WALL_CLASS" != suite ] || return 1
  fi
  #   Not a suite: a build, an install or a bootstrap passes as typed, bounded by the harness timeout; never a
  #   command the shell backgrounds.
  _FO_SHORT_WHY=""
  [ "$_WALL_CLASS_READ" = 1 ] && [ "$_WALL_CLASS_TEXT" = "$COMMAND" ] || return 1
  case "$_WALL_CLASS" in build|install|bootstrap) : ;; *) return 1 ;; esac
  if cmd_backgrounded "$COMMAND"; then _FO_SHORT_WHY=background; return 1; fi
  return 0
}

_FO_SHORT_CAN=0
_fo_short_can() {  # -> _FO_SHORT_CAN 1: the call passes at the limit
  local _why="$_FO_SHORT_WHY"
  _FO_SHORT_CAN=0
  [ "$_FO_SHORT_MS" -eq 0 ] || ! _fo_short_pass "$_FO_SHORT_MS" || _FO_SHORT_CAN=1
  _FO_SHORT_WHY="$_why"; WALL_SHORT_KILL_AFTER=""
}

# Tier 2 reads cmd_unwrap_head, the reduction cmd_class makes.

role_for_class() {  # $1=class → the role a redirect names
  case "$1" in suite) printf 'test-runner' ;; *) printf 'implementor' ;; esac
}

classify_tier1() {  # [<class>] → sets CLASS ROLE, rc 0 on match
  #   One reader, by argv position: prose, quoted strings and heredoc bodies never classify; three or more
  #   segments is the chain arm.
  local c="${1-}"
  [ $# -gt 0 ] || { _wall_class_read "$CMD"; c="$_WALL_CLASS"; }
  #   Only a command read as none passes; a heavy run leaves the thread as a suite does.
  case "$c" in none|'') return 1 ;; esac
  CLASS="$c"; ROLE=$(role_for_class "$c")
  return 0
}

emit_tier1() {  # $1=class $2=role — deny, or downgrade to a nudge under advisory
  if [ "$MODE" = "advisory" ]; then
    log_event "deny-downgraded" "$1"; emit_nudge "$1" "$2"; return 1
  fi
  log_event "deny" "$1"; emit_deny "$1" "$2"
}

classify_tier2() {  # $1=flat cmd → sets CLASS ROLE, rc 0 on match
  #   The regexes are anchored, so the case lets them decide only on a leading word, matched by =~ with no
  #   program started. The head word arrives folded to lower case.
  local c="$1"
  case "$c" in
    git*|docker*) : ;;
    *) return 1 ;;
  esac
  local re='^git +clone([;&| ]|$)'
  if [[ $c =~ $re ]]; then CLASS="clone"; ROLE="implementor"; return 0; fi
  re='^docker +(run|pull)([;&| ]|$)'
  if [[ $c =~ $re ]]; then CLASS="docker-run"; ROLE="implementor"; return 0; fi
  return 1
}

nudge_once() {  # $1=class $2=role — ONE nudge per (session, class); repeat = suppressed
  local state="$BIONIC_ROOT/.bionic/tmp/farm-out.state"
  mkdir -p "$BIONIC_ROOT/.bionic/tmp" 2>/dev/null
  if [ -f "$state" ] && grep -qF "$BIONIC_SID	$1" "$state" 2>/dev/null; then
    log_event "suppressed" "$1"; return 0
  fi
  printf '%s\t%s\n' "$BIONIC_SID" "$1" >> "$state" 2>/dev/null || true
  log_event "nudge" "$1"; emit_nudge "$1" "$2"; return 1
}

# The override token FARM_OUT_ALLOW=1 counts anywhere in the chain, as an env prefix too; the case screens for
# the literal before the grep.
case "$FLAT" in
  *FARM_OUT_ALLOW=1*)
    if grep -qE '(^|[;&| ])FARM_OUT_ALLOW=1([;&| ]|$)' <<< "$FLAT"; then
      log_event "override" "user-sanctioned"; return 0
    fi
    ;;
esac

# The short pass: a call whose own timeout is from the floor (6000 ms) to the short limit stays on the thread. A
# suite is wrapped with --kill-after (timeout seconds less five); anything else passes as typed. A bound nothing
# enforces (the opt-out prefix, a backgrounded command) is refused with the reason.
_FO_SHORT_WHY=""
_fo_short_limit
if _fo_short_pass; then return 0; fi

# One fill: the chain segments and the tier-2 head read the heredoc-free form, so a heredoc body reshapes nothing.
_wall_cmd_fill "$CMD"
SAFE_FLAT="$_WALL_SAFE_FLAT"
TARGET="$_WALL_HEAD"
CHAIN_COUNT="$_WALL_CHAIN_COUNT"
CLASS=""; ROLE=""

# Tier 1, single command: deny (a nudge under advisory). A chain of three or more defers to the chain arm.
if [ "${CHAIN_COUNT:-0}" -lt 3 ] && classify_tier1; then
  emit_tier1 "$CLASS" "$ROLE"; return $?
fi

# Chain tier 1: a segment, read with the assignments before it, denies as class chain.
if [ "${CHAIN_COUNT:-0}" -ge 3 ]; then
  CHAIN_ROLE=""
  ! classify_tier1 "$_WALL_CHAIN_CLASS" || CHAIN_ROLE="$ROLE"
  #   When no flat segment classified, the raw command is read, where a newline still separates commands.
  [ -n "$CHAIN_ROLE" ] || { classify_tier1 && CHAIN_ROLE="$ROLE"; }
  if [ -n "$CHAIN_ROLE" ]; then emit_tier1 "chain" "$CHAIN_ROLE"; return $?; fi
fi

# Tier-2 single command → nudge once per (session, class).
if classify_tier2 "$TARGET"; then
  nudge_once "$CLASS" "$ROLE"; return $?
fi

return 0
}

# _wall_poker_contract_verb <command> [<verb>] -> 0 with _WALL_POKER_VERB when a segment runs a session-poker.sh
# verb that changes the contract (the case below; ruling-ack and rulings are reads, not on it), or
# spawn-worktree.sh land --by-hand (verb land) · 1 else. Read as argv (git_argv_expand, _git_argv_skip): the
# script, or an interpreter running it, then the verb; a quoted mention is never argv[0]. _WALL_POKER_SHOWN,
# _WALL_POKER_CALL and _WALL_POKER_ARGS (joined by GIT_ARGV_US) carry the call. A second argument matches that verb.
_WALL_POKER_VERB=""; _WALL_POKER_SHOWN=""; _WALL_POKER_CALL=""; _WALL_POKER_ARGS=""
_wall_poker_contract_verb() {  # <command> [<verb>] -> 0 a contract verb, or <verb> (sets _WALL_POKER_VERB) · 1 not
  local _line _oldifs _w _i _script _next _want="${2:-}"
  _WALL_POKER_VERB=""; _WALL_POKER_SHOWN=""; _WALL_POKER_CALL=""; _WALL_POKER_ARGS=""
  while IFS= read -r _line; do
    [ -n "$_line" ] || continue
    _git_argv_skip "$_line"
    [ -n "$GIT_ARGV_REST" ] || continue
    git_argv_split_on
    # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
    set -- $GIT_ARGV_REST
    git_argv_split_off
    [ $# -gt 0 ] || continue
    _script=""
    #     The runner word is folded, as on a case-blind filesystem; the script path keeps its case.
    cmd_word_fold "${1##*/}"
    case "$CMD_WORD_FOLDED" in
      bash|sh|zsh|dash|ksh|.|source)
        shift
        while [ $# -gt 0 ]; do
          case "$1" in -*) shift ;; *) break ;; esac
        done
        [ $# -gt 0 ] && _script="$1" ;;
      *) _script="$1" ;;
    esac
    case "${_script##*/}" in
      session-poker.sh)
        shift
        _next="${1:-}"
        if [ -n "$_want" ]; then
          [ "$_next" = "$_want" ] || continue
          _WALL_POKER_VERB="$_next"; _WALL_POKER_SHOWN="session-poker.sh $_next"
          _WALL_POKER_CALL="$GIT_ARGV_REST"
          _oldifs="$IFS"; IFS="$GIT_ARGV_US"; _WALL_POKER_ARGS="${*:2}"; IFS="$_oldifs"
          return 0
        fi
        case "$_next" in
          amend|extend|task-add|hold|current|proof-add|approve|plan-amend|check-from|waive|release-check|finding-move|share|handoff|rule|reply|order|reviews-part|publish|decisions|bypass|end|instruct|standing)
            _WALL_POKER_VERB="$_next"; _WALL_POKER_SHOWN="session-poker.sh $_next"
            _WALL_POKER_CALL="$GIT_ARGV_REST"
            _oldifs="$IFS"; IFS="$GIT_ARGV_US"; _WALL_POKER_ARGS="${*:2}"; IFS="$_oldifs"
            return 0 ;;
        esac ;;
      spawn-worktree.sh)
        [ -z "$_want" ] || continue
        shift
        [ "${1:-}" = land ] || continue
        for _next in "$@"; do
          [ "$_next" = --by-hand ] || continue
          _WALL_POKER_VERB=land; _WALL_POKER_SHOWN="spawn-worktree.sh land --by-hand"; return 0
        done ;;
    esac
  done <<< "$(git_argv_expand "$1")"
  return 1
}

# The booking wrap: a suite-class call every wall allows is rewritten (fold_update_input) into
#     bash <plugin-root>/scripts/booked.sh [<options>] -- <the command, one single-quoted word>
# which books a place, stamps the run and runs it; a block by any wall drops it. --shell is the harness shell,
# --agent the roster row name, --stamp-dir where a cd moved the suite, --unplaced a move nobody can follow (no
# stamp), --suites the suites run, --detach a run that outlives the call (a short call has --kill-after).
# Left alone: the shim itself, a command the shell backgrounds, a plugin with no shim.
_WALL_WORD=""
_wall_sh_word() {  # <text> -> sets _WALL_WORD: the text as one shell word, bare when plain
  case "$1" in
    ''|*[!A-Za-z0-9_./:=@%+,-]*)
      local _r="'\\''" _s
      #       Unquoted on purpose: bash 3.2 reads an escaped quote inside a double-quoted ${//} differently.
      _s=${1//\'/$_r}
      _WALL_WORD="'$_s'" ;;
    *) _WALL_WORD="$1" ;;
  esac
}

_WALL_HSHELL=""
_wall_harness_shell() {  # -> sets _WALL_HSHELL to the harness's bash or zsh; rc 1 when none is named
  local _s
  for _s in "${CLAUDE_CODE_SHELL:-}" "${SHELL:-}"; do
    case "$_s" in
      /*/bash|/*/zsh) if [ -x "$_s" ]; then _WALL_HSHELL="$_s"; return 0; fi ;;
    esac
  done
  _WALL_HSHELL=""
  return 1
}

# _bsg_cd_walk -> _BSG_CWD, _BSG_STAMP_DIR (where a sure move took the suite) and _BSG_UNPLACED (1 when cmd_place
# cannot say, or cannot load).
_BSG_STAMP_DIR=""; _BSG_UNPLACED=0
_bsg_cd_walk() {
  local _at _rc
  _BSG_CWD="$(bionic_jq .cwd)"; [ -n "$_BSG_CWD" ] || _BSG_CWD="${BIONIC_CWD:-}"
  _BSG_STAMP_DIR=""; _BSG_UNPLACED=1
  wall_libs background-suite-guard placement.sh || return 0
  declare -F cmd_place >/dev/null 2>&1 || return 0
  _at="$(cmd_place "$COMMAND" "$_BSG_CWD" suite 2>/dev/null)"; _rc=$?
  [ "$_rc" -eq 0 ] && [ -n "$_at" ] || return 0
  _BSG_UNPLACED=0
  _eg_path_fold "$_BSG_CWD"
  [ "$_at" = "$_EG_FOLD" ] || _BSG_STAMP_DIR="$_at"
  return 0
}

# _door_in_tree -> _DOOR_HERE yes when the tree the shim asks from has a tests/run.sh taking --only. After
# _bsg_cd_walk; an empty tree is not asked.
_DOOR_HERE=no
_door_in_tree() {
  local _top _dir="${_BSG_STAMP_DIR:-$_BSG_CWD}"
  _DOOR_HERE=no
  [ -n "$_dir" ] && [ -d "$_dir" ] || return 0
  _top="$(git -C "$_dir" rev-parse --show-toplevel 2>/dev/null)" || _top="$_dir"
  [ -f "$_top/tests/run.sh" ] || return 0
  ! grep -qF -- '--only' "$_top/tests/run.sh" 2>/dev/null || _DOOR_HERE=yes
}

# _BSG_TARGETS: the targets reading of cmd-class.sh, kind TAB basename TAB run TAB path per claim, read once a wrap.
_BSG_TARGETS=""

# _bsg_suites -> _BSG_SUITES, one name per suite in order, comma-joined: a tests/<basename> of this tree by its
# basename, any other claim by its run text with characters outside [A-Za-z0-9._+-] made _, and ? for a run
# that cannot be kept apart. _BSG_RUNNER is 1 when every claim is the runner.
_BSG_SUITES=""
_BSG_RUNNER=0
_BSG_NAME_MAX=100
_bsg_suites() {
  local _k _b _r _p _root="${_BSG_STAMP_DIR:-$_BSG_CWD}" _only=0 _other=0 _asked=0
  _BSG_SUITES=""; _BSG_RUNNER=0
  while IFS=$'\t' read -r _k _b _r _p; do
    [ -n "$_k" ] || continue
    if [ "$_k" = split ]; then _BSG_SUITES='?'; return 0; fi
    #     With no door in this project, tests/run.sh --only is the full tree and no runner claim.
    if [ "$_k" = only ]; then
      [ "$_asked" = 1 ] || { _door_in_tree; _asked=1; }
      if [ "$_DOOR_HERE" != yes ]; then _k=file; _b=run.sh; _p="${_p%/*}/run.sh"; fi
    fi
    case "$_k:$_b" in only:*) _only=1 ;; file:run.sh) : ;; *) _other=1 ;; esac
    if { [ "$_k" != file ] && [ "$_k" != only ]; } || ! cmd_claim_scope "$_root" "$_b" "$_p"; then
      _b='?'
      case "$_r" in
        ''|*'$'*|*'`'*) : ;;
        *) [ "${#_r}" -gt "$_BSG_NAME_MAX" ] || _b="${_r//[!A-Za-z0-9._+-]/_}" ;;
      esac
    fi
    case "$_b" in '?') : ;; ''|*[!A-Za-z0-9._+-]*) _b='?' ;; esac
    case ",$_BSG_SUITES," in *",$_b,"*) continue ;; esac
    _BSG_SUITES="${_BSG_SUITES:+$_BSG_SUITES,}$_b"
  done <<< "$_BSG_TARGETS"
  [ -n "$_BSG_SUITES" ] || _BSG_SUITES='?'
  [ "$_only" = 0 ] || [ "$_other" = 1 ] || _BSG_RUNNER=1
}

# wall_booked_argv <command> [<option>...] -> WALL_BOOKED_ARGV · 1 no shim. The root is that of BIONIC_LIB.
WALL_BOOKED_ARGV=()
wall_booked_argv() {
  local _cmd="$1" _root
  shift
  _root="$(cd "$BIONIC_LIB/.." 2>/dev/null && pwd -P)" || return 1
  [ -f "$_root/booked.sh" ] || return 1
  WALL_BOOKED_ARGV=(bash "$_root/booked.sh")
  if _wall_harness_shell; then WALL_BOOKED_ARGV+=(--shell "$_WALL_HSHELL"); fi
  [ "$#" -eq 0 ] || WALL_BOOKED_ARGV+=("$@")
  WALL_BOOKED_ARGV+=(-- "$_cmd")
  return 0
}

# _bsg_wrap_text <suite established: yes|no> -> _BSG_WRAP_TEXT · 1 left alone, with _BSG_WRAP_WHY.
_BSG_WRAP_TEXT=""; _BSG_WRAP_WHY=""
WALL_SHORT_KILL_AFTER=""
_BSG_CLASS_ARGS=()
# _bsg_booked_class <class> -> 0 for a class the shim wraps: suite, browser, compile.
_bsg_booked_class() {
  [ "$1" != suite ] || return 0
  cmd_class_heavy "$1"
}
# _bsg_agent -> _BSG_AGENT: _BUDGET_ROW_NAME, else the payload agent_id; empty on the main thread.
_BSG_AGENT=""
_bsg_agent() {
  local _id
  _BSG_AGENT=""
  _id="$(bionic_jq .agent_id)"
  [ -n "$_id" ] || return 0
  _BSG_AGENT="${_BUDGET_ROW_NAME:-$_id}"
}
_bsg_wrap_text() {
  local _c _w _kre _k="${WALL_SHORT_KILL_AFTER:-}"
  _BSG_WRAP_TEXT=""; _BSG_WRAP_WHY=""
  _c="${COMMAND#"${COMMAND%%[![:space:]]*}"}"
  case "$_c" in
    bash[[:space:]]*)
      _w="${_c#bash}"; _w="${_w#"${_w%%[![:space:]]*}"}"; _w="${_w%%[[:space:]]*}"
      case "$_w" in */booked.sh|*/booked.sh\'|*/booked.sh\") _BSG_WRAP_WHY=shim; return 1 ;; esac ;;
  esac
  if [ "$1" != yes ]; then
    #     Silent when the classifier is missing: the walls that need it say so.
    _BSG_WRAP_WHY=class
    [ -r "$BIONIC_LIB/cmd-class.sh" ] || return 1
    wall_libs background-suite-guard cmd-class.sh || return 1
    _wall_class_read "$COMMAND"; _cls="$_WALL_CLASS"
    _bsg_booked_class "$_cls" || return 1
    _BSG_WRAP_WHY=background
    ! cmd_backgrounded "$COMMAND" || return 1
    _BSG_WRAP_WHY=""
  fi
  _bsg_cd_walk
  _BSG_TARGETS="$(printf '%s' "$COMMAND" | _cmd_class_awk targets)"
  _bsg_suites
  #   A browser or compile run is keyed by its first 60 characters in the suite-name alphabet, after one leading
  #   change of directory is cut, so the key never holds a tree path.
  _BSG_CLASS_ARGS=()
  if cmd_class_heavy "$_WALL_CLASS"; then
    [ "$_WALL_CLASS_TEXT" = "$COMMAND" ] || return 1
    _w="$_c"
    _kre='^cd[[:space:]]+("[^"]*"|'"'"'[^'"'"']*'"'"'|[^[:space:];&|"'"'"']+)[[:space:]]*(\|\|[^;&|]*;|&&|;)[[:space:]]*(.+)$'
    if [[ "$_w" =~ $_kre ]]; then _w="${BASH_REMATCH[3]}"; fi
    _w="${_w//[$'\n\r\t|']/ }"; _w="${_w:0:60}"
    case "$_w" in *'$'*|*'`'*) _BSG_SUITES='?' ;; *) _BSG_SUITES="${_w//[!A-Za-z0-9._+-]/_}" ;; esac
    _BSG_CLASS_ARGS=(--class "$_WALL_CLASS")
  fi
  set --
  _bsg_agent
  [ -z "$_BSG_AGENT" ] || set -- --agent "$_BSG_AGENT"
  if [ -n "$_k" ]; then set -- "$@" --kill-after "$_k"; else set -- "$@" --detach; fi
  [ -z "$_BSG_STAMP_DIR" ] || set -- "$@" --stamp-dir "$_BSG_STAMP_DIR"
  [ "$_BSG_UNPLACED" != 1 ] || set -- "$@" --unplaced
  set -- "$@" ${_BSG_CLASS_ARGS[@]+"${_BSG_CLASS_ARGS[@]}"} --suites "$_BSG_SUITES"
  [ "$_BSG_RUNNER" != 1 ] || set -- "$@" --runner
  #   A writer allowed several suites hands booked the set, which booked holds against its own stamps.
  if [ "$_BSG_RUNNER" = 1 ] && [ "${BUDGET_STATED:-no}" = yes ]; then
    case "$SUITES_ALLOWED" in *[![:space:]][[:space:]]*[![:space:]]*) set -- "$@" --allowed "${SUITES_ALLOWED// /,}" ;; esac
  fi
  #   A run meant to fail: every suite segment opening on BIONIC_EXPECT=red gives --expect red, which inverts only
  #   the console code; never across a split reading.
  case "$COMMAND" in
    *BIONIC_EXPECT=red*)
      case $'\n'"$_BSG_TARGETS"$'\n' in
        *$'\n'split$'\n'*) : ;;
        *) [ "$(cmd_expect "$COMMAND")" != red ] || set -- "$@" --expect red ;;
      esac ;;
  esac
  wall_booked_argv "$COMMAND" ${1+"$@"} || { _BSG_WRAP_WHY=noshim; return 1; }
  for _w in "${WALL_BOOKED_ARGV[@]}"; do
    _wall_sh_word "$_w"
    _BSG_WRAP_TEXT="${_BSG_WRAP_TEXT:+$_BSG_WRAP_TEXT }$_WALL_WORD"
  done
  return 0
}

# _bsg_stage_input <yes|no> [<timeout>] -> one rewritten tool_input: the input, the timeout, the mark, the wrap · 1 none.
_BSG_MARK=""
_bsg_stage_input() {
  local _t="${2:-}" _upd
  _bsg_wrap_text "$1" || _BSG_WRAP_TEXT=""
  [ -z "$_BSG_MARK" ] || [ -z "$_BSG_WRAP_TEXT" ] || _BSG_WRAP_TEXT="BIONIC_GATE_MARK=$_BSG_MARK $_BSG_WRAP_TEXT"
  [ -n "$_t" ] || [ -n "$_BSG_WRAP_TEXT" ] || return 1
  _upd=$(printf '%s' "${BIONIC_INPUT:-}" | jq -c --arg t "$_t" --arg c "$_BSG_WRAP_TEXT" \
    '.tool_input + (if $t == "" then {} else {timeout: ($t | tonumber)} end)
                 + (if $c == "" then {} else {command: $c} end)' 2>/dev/null)
  [ -n "$_upd" ] || return 1
  fold_update_input "$_upd"
  return 0
}

# _bsg_review_mark -> _BSG_MARK, a nonce (lib/gate.sh `gate_mark_put`) for a read-only role's row whose every claim
# passed the budget, none a script: `gate_settled` lets a marked command through.
_bsg_review_mark() {
  local _role="" _seg _segs
  _BSG_MARK=""
  [ "${_BSG_RUNS:-0}" = 1 ] && [ "${_BSG_SCRIPT:-0}" = 0 ] && [ -n "${_BUDGET_ROW:-}" ] || return 0
  [ "${BUDGET_STATED:-no}" = yes ] || [ -n "${RE_EXECUTES:-}" ] || return 0
  IFS='|' read -r -a _segs <<< "$_BUDGET_ROW"
  for _seg in "${_segs[@]}"; do
    case "$_seg" in subagent_type=*) _role="${_seg#subagent_type=}"; break ;; esac
  done
  role_is_readonly "$_role" || return 0
  wall_libs background-suite-guard gate.sh || return 0
  _bsg_agent
  [ -n "$_BSG_AGENT" ] || return 0
  _BSG_MARK="$(gate_mark_put "$_BSG_AGENT" 2>/dev/null)" || _BSG_MARK=""
}

# _bsg_wrap_only -> 1 with the wrap staged, 0 with nothing: the fold discards what a return 0 staged.
_bsg_wrap_only() {
  _bsg_stage_input no && return 1
  return 0
}

# _bsg_own_row -> 0 only when the call is exactly <verb> <own row>: the operand is the roster row= of the writer,
# alone in one call. Sets _BSG_DL_OWN and _BSG_DL_TARGET for the detail.
_BSG_DL_OWN=""; _BSG_DL_TARGET=""
_bsg_own_row() {
  local _pick _seg _segs _l _n=0
  _BSG_DL_OWN=""; _BSG_DL_TARGET=""
  wall_libs background-suite-guard roster.sh || return 1
  if _pick="$(roster_row_for_id "$_bsg_roster" "$ACTOR")"; then
    IFS='|' read -r -a _segs <<< "$_pick"
    for _seg in "${_segs[@]}"; do
      case "$_seg" in row=*) _BSG_DL_OWN="${_seg#row=}"; break ;; esac
    done
  fi
  git_argv_split_on
  # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
  set -- $_WALL_POKER_ARGS
  git_argv_split_off
  _BSG_DL_TARGET="${1:-}"
  [ $# -eq 1 ] && [ -n "$_BSG_DL_OWN" ] && [ "$_BSG_DL_TARGET" = "$_BSG_DL_OWN" ] || return 1
  while IFS= read -r _l; do [ -z "$_l" ] || _n=$((_n + 1)); done <<< "$(git_argv_expand "$COMMAND")"
  [ "$_n" -eq 1 ]
}

# _bsg_own_reviews_part -> 0 when reviews-part names the own row of the writer and that row is the integrate row
# of the bound plan (units_rows). Sets _BSG_RP_KIND for the detail.
_BSG_RP_KIND=""
_bsg_own_reviews_part() {
  local _alone=1
  _BSG_RP_KIND=""
  _bsg_own_row && _alone=0
  [ -n "$_BSG_DL_OWN" ] && [ "$_BSG_DL_OWN" = "$_BSG_DL_TARGET" ] && _bsg_rp_kind
  [ "$_alone" -eq 0 ] && [ "$_BSG_RP_KIND" = integrate ]
}
_bsg_rp_kind() {  # -> _BSG_RP_KIND, the kind of the row `_BSG_DL_OWN` in the session's bound plan
  local _run _plan
  _run="$(session_run "$BIONIC_ROOT" "$BIONIC_SID" 2>/dev/null)" || :
  case "$_run" in bound-open\ *|bound-closed\ *) _plan="${_run#* }" ;; *) return 0 ;; esac
  _BSG_RP_KIND="$(units_rows "$_plan" 2>/dev/null | awk -F'\t' -v id="$_BSG_DL_OWN" '$1 == id { print $3; exit }')"
}

# Jurisdiction before role: a commit cmd_place puts outside the root and its working trees is exempt from ARM C;
# a commit naming its own repository never is.

_BSG_COMMIT_VERBS="commit merge revert cherry-pick am rebase commit-tree update-ref"

# place_moving_line <segment> -> the one line a moving placement is refused with, its advice fitted to the move.
place_moving_line() {
  local _s="${1:-}" _fix="cd to an absolute path first, or run it as its own call" _op
  case "$_s" in
    'cd /'*|'{ cd /'*)
      _op="${_s#\{ }"; _op="${_op#cd }"
      case "$_op" in
        *[[:space:]\$\`\\\*\?\[\'\"]*) : ;;
        *) _fix="the path is absolute, but the cd sits where it may not run; open the command with it, or run it as its own call" ;;
      esac ;;
  esac
  printf 'moving-form: `%s` moves the shell where the wall cannot follow, so it cannot place this command; %s' "$_s" "$_fix"
}

# _bsg_under <path> <dir> -> 0 when <path> is <dir> or below it (both already physical).
_bsg_under() {
  [ -n "$2" ] || return 1
  [ "$1" = "$2" ] && return 0
  case "$1" in "$2"/*) return 0 ;; esac
  return 1
}

# _bsg_git_relocates -> 0 with _BSG_JUR_WHY when a commit-creating git segment names its own repository or
# directory · 1 else.
_bsg_git_relocates() {
  local _line
  case "$COMMAND" in
    *GIT_DIR*|*GIT_WORK_TREE*|*GIT_COMMON_DIR*)
      _BSG_JUR_WHY="the command names GIT_DIR, GIT_WORK_TREE or GIT_COMMON_DIR, which send a commit to a repository the placement check does not read"
      return 0 ;;
  esac
  while IFS= read -r _line; do
    [ -n "$_line" ] || continue
    git_argv_parse "$_line" || continue
    case " $_BSG_COMMIT_VERBS " in *" $GIT_SUB "*) : ;; *) continue ;; esac
    _git_argv_skip "$_line"
    if [ -n "$GIT_ARGV_ENV_CHDIR" ]; then
      _BSG_JUR_WHY="env -C moves the commit to a directory the placement check does not read; cd there and commit"
      return 0
    fi
    [ -n "$GIT_ARGV_REST" ] || continue
    git_argv_split_on
    # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
    set -- $GIT_ARGV_REST
    git_argv_split_off
    shift   # argv[0], the git binary
    while [ $# -gt 0 ]; do
      case "$1" in
        -C|--git-dir|--git-dir=*|--work-tree|--work-tree=*)
          _BSG_JUR_WHY="the commit names its repository itself (git -C, --git-dir or --work-tree), which the placement check does not read; cd into that repository and commit there"
          return 0 ;;
        -c|--namespace|--exec-path|--config-env|--super-prefix) shift; [ $# -gt 0 ] && shift ;;
        -*) shift ;;
        *) break ;;
      esac
    done
  done <<< "$(git_argv_expand "$COMMAND")"
  return 1
}

# _bsg_commit_outside -> 0 outside jurisdiction · 1 inside or unplaceable, with _BSG_JUR_WHY when known. Reads
# COMMAND, the payload cwd and BIONIC_ROOT.
_BSG_JUR_WHY=""
_bsg_commit_outside() {
  local _cwd _at _end _rc _d _root _wts _wt
  _BSG_JUR_WHY=""
  _cwd="$(bionic_jq .cwd)"
  wall_libs background-suite-guard placement.sh || return 1
  declare -F cmd_place >/dev/null 2>&1 || return 1
  _at="$(cmd_place "$COMMAND" "$_cwd" git 2>/dev/null)"; _rc=$?
  case "$_rc" in
    0) : ;;
    1) _BSG_JUR_WHY="$(place_moving_line "${_at#moving }")"; return 1 ;;
    *) return 1 ;;
  esac
  _end="$(cmd_place "$COMMAND" "$_cwd" 2>/dev/null)"; _rc=$?
  case "$_rc" in
    0) : ;;
    1) _BSG_JUR_WHY="$(place_moving_line "${_end#moving }")"; return 1 ;;
    *) return 1 ;;
  esac
  if [ "$_at" != "$_end" ]; then
    _BSG_JUR_WHY="the first git runs in $_at but the shell ends in $_end, so the wall cannot place the commit in one tree; commit in its own call"
    return 1
  fi
  _bsg_git_relocates && return 1
  _d="$(_bionic_root_abs "$_at")"
  _root="$(_bionic_root_abs "$BIONIC_ROOT")"
  if _bsg_under "$_d" "$_root"; then
    _BSG_JUR_WHY="the commit is placed inside the project root ($BIONIC_ROOT)"
    return 1
  fi
  if ! _wts="$(git -C "$BIONIC_ROOT" worktree list --porcelain 2>/dev/null)"; then
    #     No repository at the root: no trees to be inside. One git cannot list keeps the arm closed.
    [ -e "$BIONIC_ROOT/.git" ] || return 0
    _BSG_JUR_WHY="git could not list the project's trees, so the wall cannot say the commit is outside them"
    return 1
  fi
  while IFS= read -r _wt; do
    case "$_wt" in "worktree "*) : ;; *) continue ;; esac
    _wt="$(_bionic_root_abs "${_wt#worktree }")"
    if _bsg_under "$_d" "$_wt"; then
      _BSG_JUR_WHY="the commit is placed in $_wt, a tree of the project's own repository"
      return 1
    fi
  done <<< "$_wts"
  return 0
}

# _bsg_own_amend -> 0 with _BSG_AM_UPD (the call rebuilt, with --by writer) for a Files amend of the own row of
# the caller, alone in one call: only --files+ and one --reason · 1 else. _BSG_AM_OWN and _BSG_AM_TARGET name rows.
_BSG_AM_OWN=""; _BSG_AM_TARGET=""; _BSG_AM_UPD=""
_bsg_own_amend() {
  local _pick _seg _segs _l _n=0 _files=0 _reason=0 _cmd="" _w
  _BSG_AM_UPD=""
  wall_libs background-suite-guard roster.sh || return 1
  if _pick="$(roster_row_for_id "$_bsg_roster" "$ACTOR")"; then
    IFS='|' read -r -a _segs <<< "$_pick"
    for _seg in "${_segs[@]}"; do
      case "$_seg" in name=*) _BSG_AM_OWN="${_seg#name=}"; break ;; esac
    done
  fi
  git_argv_split_on
  # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
  set -- $_WALL_POKER_ARGS
  git_argv_split_off
  _BSG_AM_TARGET="${1:-}"
  [ -n "$_BSG_AM_OWN" ] && [ "$_BSG_AM_TARGET" = "$_BSG_AM_OWN" ] || return 1
  shift
  while [ $# -gt 0 ]; do
    [ $# -ge 2 ] && [ -n "$2" ] || return 1
    case "$2" in --*) return 1 ;; esac
    case "$1" in
      --files+) _files=$((_files + 1)) ;;
      --reason) _reason=$((_reason + 1)) ;;
      *) return 1 ;;
    esac
    shift 2
  done
  [ "$_files" -ge 1 ] && [ "$_reason" -eq 1 ] || return 1
  while IFS= read -r _l; do [ -z "$_l" ] || _n=$((_n + 1)); done <<< "$(git_argv_expand "$COMMAND")"
  [ "$_n" -eq 1 ] || return 1
  git_argv_split_on
  # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
  set -- $_WALL_POKER_CALL
  git_argv_split_off
  for _w in "$@"; do
    _wall_sh_word "$_w"
    _cmd="${_cmd:+$_cmd }$_WALL_WORD"
  done
  _BSG_AM_UPD=$(printf '%s' "${BIONIC_INPUT:-}" | jq -c --arg c "$_cmd --by writer" '.tool_input + {command: $c}' 2>/dev/null)
  [ -n "$_BSG_AM_UPD" ]
}

# _bsg_budget_read -> BUDGET_STATED, SUITES_ALLOWED, RE_EXECUTES (decoded), _BUDGET_ROW and _BUDGET_ROW_NAME from
# the roster row · 1 when roster.sh will not load, which the caller answers by allowing.
_bsg_budget_read() {
local ROSTER_FILE _bseen _bseg _bkey
local -a _bsegs
_BUDGET_ROW=""; _BUDGET_ROW_NAME=""
ROSTER_FILE="$BIONIC_ROOT/.bionic/tmp/roster-${BIONIC_SID}.state"
BUDGET_STATED=no
SUITES_ALLOWED=""
RE_EXECUTES=""
if [ -n "$BIONIC_SID" ] && [ ! -L "$ROSTER_FILE" ] && [ -f "$ROSTER_FILE" ]; then
  #   The last row carrying this id wins (roster_row_for_id). suites_allowed= present, even empty, states the
  #   budget; re_executes= comes from the same row.
  wall_libs background-suite-guard roster.sh || return 1
  _BUDGET_ROW="$(roster_row_for_id "$ROSTER_FILE" "$ACTOR")" || _BUDGET_ROW=""
  if [ -n "$_BUDGET_ROW" ]; then
    _bseen=" "
    IFS='|' read -r -a _bsegs <<< "$_BUDGET_ROW"
    for _bseg in "${_bsegs[@]}"; do
      _bkey="${_bseg%%=*}"
      [ "$_bkey" != "$_bseg" ] || continue
      case "$_bseen" in *" $_bkey "*) continue ;; esac
      _bseen="$_bseen$_bkey "
      case "$_bkey" in
        suites_allowed) BUDGET_STATED=yes; SUITES_ALLOWED="${_bseg#suites_allowed=}" ;;
        re_executes)    RE_EXECUTES="${_bseg#re_executes=}" ;;
        name)           _BUDGET_ROW_NAME="${_bseg#name=}" ;;
      esac
    done
  fi
  #   Decoded once, here: the field is percent-encoded because the roster line is pipe-delimited (lib/roster.sh).
  #   The refusal prints this decoded form, so a pasted command runs.
  RE_EXECUTES="${RE_EXECUTES//\%7C/|}"
  RE_EXECUTES="${RE_EXECUTES//\%25/%}"
  #   Not normalized further: the refusal prints it as written, and _declared_runs builds the compare set.
fi
[ -n "$SUITES_ALLOWED" ] || BUDGET_STATED=no
}

# wall_background_suite_guard: a dispatched agent may not run a suite nobody reads. run_in_background is omitted
# when unset, so the test is == true. The partition is asked here, never around the compound.
# [WALL: tests/background-suite-guard.test.sh]
wall_background_suite_guard() {  # <event> -> 0 nothing · 2 block
  local IS_BACKGROUND ACTOR _bsg_roster _BSG_SCRIPT=0
  _BSG_MARK=""
  [ "$(bionic_jq .tool_name)" = "Bash" ] || return 0
  [ -n "$COMMAND" ] || return 0

  #   ARM M: the mark is this wall's to write; a typed one is refused, whoever types it.
  case "$COMMAND" in
    *BIONIC_GATE_MARK=*)
      fold_block exit2 suite-run "BIONIC_GATE_MARK is the suite wall's to write" "drop the assignment" \
        "The settled-head check lets a reviewer's declared run through on a mark this wall files
and writes onto the command itself. A mark typed into a command is no mark, so the command is
refused before it runs. Run the command without BIONIC_GATE_MARK=: a reviewer's declared suites
are marked here, and any other run at a settled head is the person's to ask for."
      return 2 ;;
  esac

  #   ARM 1 a backgrounded suite, ARM 2 a suite off the budget, ARM C a commit from a read-only role; ARM R repairs.
  IS_BACKGROUND=no
  [ "$(bionic_jq '.tool_input.run_in_background|tostring')" = "true" ] && IS_BACKGROUND=yes
  #   An agent-context payload carries a top-level agent_id; a main-thread one does not.
  ACTOR=$(bionic_jq .agent_id)
  #   Every allowed suite call is wrapped, so a call no refusing arm judges leaves through _bsg_wrap_only.

  #   The partition: an agent context, a root with no symlink on the arming path, an armed session. Anything else
  #   never refuses; only the booking wrap leaves through it.
  [ -n "$ACTOR" ] || { _bsg_wrap_only; return $?; }
  [ -d "$BIONIC_ROOT" ] || { _bsg_wrap_only; return $?; }
  [ ! -L "$BIONIC_ROOT/.bionic" ] && [ ! -L "$BIONIC_ROOT/.bionic/tmp" ] || { _bsg_wrap_only; return $?; }
  _bsg_roster="$BIONIC_ROOT/.bionic/tmp/roster-${BIONIC_SID}.state"
  [ ! -L "$_bsg_roster" ] && [ -f "$_bsg_roster" ] || { _bsg_wrap_only; return $?; }

  #   ARM C: a read-only role never commits, by any verb in _BSG_COMMIT_VERBS. The role is the subagent_type= of
  #   the row roster_row_for_id picks; with no row, the payload agent_type. role_is_readonly decides. Jurisdiction
  #   first (_bsg_commit_outside).
  if _wall_mentions_git "$COMMAND" \
     && git_argv_has_any_sub "$COMMAND" "$_BSG_COMMIT_VERBS" \
     && ! _bsg_commit_outside; then
    local _bsg_role _bsg_whence _bsg_pick _bsg_seg _bsg_segs _bsg_row=0
    wall_libs background-suite-guard roster.sh || return 0
    if _bsg_pick="$(roster_row_for_id "$_bsg_roster" "$ACTOR")"; then
      _bsg_row=1; _bsg_role=""
      IFS='|' read -r -a _bsg_segs <<< "$_bsg_pick"
      for _bsg_seg in "${_bsg_segs[@]}"; do
        case "$_bsg_seg" in subagent_type=*) _bsg_role="${_bsg_seg#subagent_type=}"; break ;; esac
      done
    fi
    #     A row with status unplaced names no role: the payload agent_type answers. Any other empty role admits.
    case "$_bsg_pick" in *"|status=unplaced|"*) [ -n "$_bsg_role" ] || _bsg_row=0 ;; esac
    if [ "$_bsg_row" -eq 1 ]; then
      _bsg_whence="Your roster row names you $_bsg_role"
    else
      _bsg_role=$(bionic_jq .agent_type)
      _bsg_whence="Your agent type is $_bsg_role and no roster row names you"
    fi
    if role_is_readonly "$_bsg_role"; then
      fold_block exit2 commit "$_bsg_role: a read-only role never commits" "send your report" \
        "$_bsg_whence, and a read-only role's deliverable is its report, never a commit. Leave
the tree as it is and send the report; the orchestrator lands the work.${_BSG_JUR_WHY:+
A commit placed outside the project root and outside every tree of its repository is exempt; this one is not: $_BSG_JUR_WHY.}"
      return 2
    fi
  fi

  #   ARM A: a subagent runs no contract verb (_wall_poker_contract_verb); the argv reader decides.
  _wall_screen "$COMMAND"
  case "$_WALL_STRIPPED" in
    *session-poker*|*spawn-worktree*)
      if _wall_poker_contract_verb "$COMMAND"; then
        #         The one amend admitted: a writer adding Files to its own row, staged with --by writer.
        _BSG_AM_OWN=""; _BSG_AM_TARGET=""
        if [ "$_WALL_POKER_VERB" = amend ] && _bsg_own_amend; then
          fold_update_input "$_BSG_AM_UPD"
          return 1
        fi
        #         The integrate row writer renders its own reviews part; anything else the verb takes is refused below.
        if [ "$_WALL_POKER_VERB" = reviews-part ] && _bsg_own_reviews_part; then
          return 0
        fi
        local _bsg_am_more=""
        if [ "$_WALL_POKER_VERB" = reviews-part ]; then
          if [ -z "$_BSG_DL_OWN" ]; then
            _bsg_am_more="
\`reviews-part ${_BSG_DL_TARGET:-<none>}\`: no roster row of yours names a plan row, so there is no row of yours to render the part for."
          elif [ "$_BSG_DL_TARGET" != "$_BSG_DL_OWN" ]; then
            _bsg_am_more="
\`reviews-part ${_BSG_DL_TARGET:-<none>}\`: ${_BSG_DL_TARGET:-no row} is not your row (yours is $_BSG_DL_OWN)."
          elif [ "$_BSG_RP_KIND" != integrate ]; then
            _bsg_am_more="
\`reviews-part $_BSG_DL_TARGET\`: $_BSG_DL_TARGET is not the integrate row${_BSG_RP_KIND:+ (it is a $_BSG_RP_KIND row)}."
          fi
          _bsg_am_more="${_bsg_am_more}
The integrate row's writer renders its own part, alone in one call, before its push and pull request:
    bash <plugin>/hooks/session-poker.sh reviews-part <your row>"
        fi
        if [ "$_WALL_POKER_VERB" = amend ] && [ -n "$_BSG_AM_OWN" ]; then
          if [ -n "$_BSG_AM_TARGET" ] && [ "$_BSG_AM_TARGET" != "$_BSG_AM_OWN" ]; then
            _bsg_am_more="
\`amend $_BSG_AM_TARGET\`: $_BSG_AM_TARGET is not your row (yours is $_BSG_AM_OWN)."
          fi
          _bsg_am_more="${_bsg_am_more}
The one amend a writer runs itself adds Files to its own row, alone in one call:
    bash <plugin>/hooks/session-poker.sh amend $_BSG_AM_OWN --files+ <path> --reason '<why>'"
        fi
        fold_block exit2 "$_WALL_POKER_VERB" \
          "a subagent may not change a contract or the run's record" "ask main" \
          "\`$_WALL_POKER_SHOWN\` changes a roster contract or the run's record (its plan or its log), and
only the orchestrator does that: a dispatched agent that could would widen its own budget,
schedule its own work, or register the evidence it is judged by. Send the orchestrator what you need — the files, suites or runs to
add and why, or the row to add — and it runs the verb.${_bsg_am_more}"
        return 2
      fi
      ;;
  esac

# Engagement: as wall_protect_main.

# The classifier is sourced below the partition, so an unarmed call pays nothing for it.
wall_libs background-suite-guard cmd-class.sh || return 0

_wall_class_read "$COMMAND"
# A script a shell runs is read past the partition, from the payload cwd.
_BSG_CLAIM_CWD="$(bionic_jq .cwd)"; [ -n "$_BSG_CLAIM_CWD" ] || _BSG_CLAIM_CWD="${BIONIC_CWD:-}"
# A command the claims do not read is left as typed; the suite it starts asks the gate (lib/gate.sh).
if ! _bsg_booked_class "$_WALL_CLASS"; then
  [ -n "$ACTOR" ] || return 0
  case "$COMMAND" in *sh[[:space:]]*|*/*) : ;; *) return 0 ;; esac
  [ -n "$(cmd_suite_claims "$COMMAND" "$BIONIC_ROOT" "$_BSG_CLAIM_CWD")" ] || return 0
fi

# A shell-backgrounded suite (a trailing &, nohup, setsid) is caught like a tool-backgrounded one, by
# cmd_backgrounded, asked only of a suite.
if [ "$IS_BACKGROUND" != yes ] && cmd_backgrounded "$COMMAND"; then
  IS_BACKGROUND=yes
fi

# ARM 1: a backgrounded suite is refused, on the budget or not; the remedy is each claim run, foreground.
if [ "$IS_BACKGROUND" = yes ]; then
  _bg_fix=""
  while IFS=$'\t' read -r _bg_k _bg_t _bg_run; do
    [ -n "$_bg_run" ] || continue
    _bg_fix="${_bg_fix}    $_bg_run 2>&1 | tee <evidence log>"$'\n'
  done <<< "$(cmd_suite_claims "$COMMAND")"
  [ -n "$_bg_fix" ] || _bg_fix="    <your suite command> 2>&1 | tee <evidence log>"$'\n'
  fold_block exit2 suite-run "a backgrounded suite's result is never read" "run it in the foreground" \
    "A backgrounded suite returns a shell id, not an outcome. Your turn can end before it
finishes, and then the evidence this task exists to produce lives nowhere: no file, no
exit status anyone saw. Reports are turn-scoped; files are not.

Run it in the FOREGROUND instead: no trailing &, no nohup, and the Bash tool's
run_in_background: false (or the parameter left out). Bound it by the tool's own timeout
parameter (never a timeout/gtimeout binary), with the output tee'd to the evidence log
your brief names:

${_bg_fix}
Then read the log and quote the pass/total line. If the suite is genuinely longer than any
timeout you can set, say so in your report and stop — do not background it."
  return 2
fi

# ARM 2, the budget, before ARM R, inside a dispatched agent only:
#   no row, or no suites_allowed key   refused, naming which (budget_unrecorded)
#   suites_allowed= empty               as absent
#   suites_allowed=none                 every suite refused
#   a set of basenames                  each suite named must be in it
# FARM_OUT_ALLOW is not read: a writer must not widen its own budget.
[ -n "$ACTOR" ] || return 0

local BUDGET_STATED SUITES_ALLOWED RE_EXECUTES _BUDGET_ROW
local _CLAIMS _kind _target _run _shown _BUDGET_ROW_NAME="" _BUDGET_UNSET_WHY _door_name _door_fact _BSG_SET_CMP _BSG_RUNS
_bsg_budget_read || return 0
_BUDGET_UNSET_WHY="your roster row records no suite set"
[ -n "${_BUDGET_ROW:-}" ] || _BUDGET_UNSET_WHY="no roster row carries your agent id $ACTOR"
# An agent whose type is not a bionic role has no row until its launch returns: amend <agent id> records a set.
if [ -z "${_BUDGET_ROW:-}" ]; then
  case "$(bionic_jq .agent_type)" in
    bionic:*|'') : ;;
    *) _BUDGET_UNSET_WHY="$_BUDGET_UNSET_WHY: your type $(bionic_jq .agent_type) is not a bionic: role, and its start is never placed on a row" ;;
  esac
fi

case "$SUITES_ALLOWED" in none) SUITES_ALLOWED="" ;; *) : ;; esac

# _budget_wire_list <allowed> <columns> -> whole items and a +N more count, else a bare count; none only when
# empty.
_budget_wire_list() {  # <allowed text: suites and/or marked runs, may be empty> <column budget> -> text
  local set="${1:-}" cols="${2:-0}"
  if [ -z "$set" ]; then printf 'none'; return; fi
  local items="" total=0 nruns=0 tok rest="$set" bt='`' pre w
  local -a words
  while :; do
    case "$rest" in *"$bt"*"$bt"*) : ;; *) break ;; esac
    pre="${rest%%"$bt"*}"; rest="${rest#*"$bt"}"
    tok="${rest%%"$bt"*}"; rest="${rest#*"$bt"}"
    read -r -a words <<< "$pre"
    for w in ${words[@]+"${words[@]}"}; do items="$items$w"$'\n'; done
    items="$items$bt$tok$bt"$'\n'
  done
  read -r -a words <<< "$rest"
  for w in ${words[@]+"${words[@]}"}; do items="$items$w"$'\n'; done
  while IFS= read -r tok; do
    [ -n "$tok" ] || continue
    total=$((total + 1))
    case "$tok" in '`'*) nruns=$((nruns + 1)) ;; esac
  done <<< "$items"
  [ "$total" -gt 0 ] || { printf 'none'; return; }
  local word=suites
  if [ "$nruns" -eq "$total" ]; then word=runs
  elif [ "$nruns" -gt 0 ]; then word=entries; fi
  [ "$total" -eq 1 ] && word="${word%s}"
  [ "$word" = entrie ] && word=entry
  local bare="$total $word"
  [ "$nruns" -eq "$total" ] && bare="$total declared $word (printed below)"
  if [ "$cols" -le 0 ]; then
    #     No room: the set is not empty, so name the count; the self-refusal of refuse catches a line too long.
    printf '%s' "$bare"
    return
  fi
  local joined="" first=""
  while IFS= read -r tok; do
    [ -n "$tok" ] || continue
    [ -n "$first" ] || first="$tok"
    joined="${joined:+$joined }$tok"
  done <<< "$items"
  if [ "$(bionic_cols "$joined")" -le "$cols" ]; then
    printf '%s' "$joined"
    return
  fi
  local out="" shown=0 cand remain tail
  while IFS= read -r tok; do
    [ -n "$tok" ] || continue
    if [ -z "$out" ]; then cand="$tok"; else cand="$out $tok"; fi
    remain=$((total - shown - 1))
    tail=""
    [ "$remain" -gt 0 ] && tail=" +$remain more"
    if [ "$(bionic_cols "$cand$tail")" -le "$cols" ]; then
      out="$cand"; shown=$((shown + 1))
    else
      break
    fi
  done <<< "$items"
  remain=$((total - shown))
  if [ -z "$out" ]; then
    if [ "$(bionic_cols "$first")" -le "$cols" ]; then
      printf '%s' "$first"
      return
    fi
    #     Not one token fits: the bare count, never a cut name.
    printf '%s' "$bare"
  elif [ "$remain" -gt 0 ]; then
    printf '%s +%d more' "$out" "$remain"
  else
    printf '%s' "$out"
  fi
}

# _budget_wire_fact <label> <verb> <fix> <allowed> -> label plus as much of allowed as fits the one line. Each
# call site spells fix twice; keep them in step.
_budget_wire_fact() {
  local label="$1" verb="$2" fix="$3" allowed="$4"
  local prefix="bionic: $verb refused — " suffix=" ($fix)"
  local overhead=$(( $(bionic_cols "$prefix") + $(bionic_cols "$label") + $(bionic_cols "$suffix") ))
  local room=$((BIONIC_LINE_WIDTH - overhead))
  [ "$room" -gt 0 ] || room=0
  printf '%s%s' "$label" "$(_budget_wire_list "$allowed" "$room")"
}

# _declared_runs: each marked token becomes the runs the claims reader finds in it, marks kept.
_declared_runs() {  # <re_executes field, decoded> -> the compare set
  local _rest="${1-}" _bt='`' _tok _out="" _cl _k _t _r _any
  case "$_rest" in
    *'>'*|*'|'*|*'&'*|*';'*|*'='*|*'cd '*|*'  '*|*$'\t'*|*$'\n'*|*$'\r'*) : ;;
    *) printf '%s' "$_rest"; return 0 ;;
  esac
  while :; do
    case "$_rest" in *"$_bt"*) : ;; *) break ;; esac
    _rest="${_rest#*"$_bt"}"
    case "$_rest" in *"$_bt"*) : ;; *) break ;; esac
    _tok="${_rest%%"$_bt"*}"
    _rest="${_rest#*"$_bt"}"
    _any=""
    _cl=$(cmd_suite_claims "$_tok" "$BIONIC_ROOT" "$_BSG_CLAIM_CWD")
    while IFS=$'\t' read -r _k _t _r; do
      [ -n "$_r" ] || continue
      _any=1; _out="${_out:+$_out }$_bt$_r$_bt"
    done <<< "$_cl"
    [ -n "$_any" ] || _out="${_out:+$_out }$_bt$(cmd_run_norm "$_tok")$_bt"
  done
  printf '%s' "$_out"
}

# _run_is_declared <run> <re_executes, decoded> -> 0 when declared exactly, never as a prefix. The field is split
# on the marks of its author, never on whitespace.
_run_is_declared() {  # <run> <re_executes field>
  local _want="$1" _rest="$2" _tok _bt
  [ -n "$_want" ] && [ -n "$_rest" ] || return 1
  _bt='`'
  while :; do
    case "$_rest" in *"$_bt"*) : ;; *) return 1 ;; esac
    _rest="${_rest#*"$_bt"}"
    case "$_rest" in *"$_bt"*) : ;; *) return 1 ;; esac
    _tok="${_rest%%"$_bt"*}"
    _rest="${_rest#*"$_bt"}"
    [ "$_tok" = "$_want" ] && return 0
  done
}

# _budget_one_call <lines> -> the lines as one call: door lines of one runner fold into one line naming every suite,
# since each call waits for its own place at the gate; any other lines stay as they are, to be sent together.
_budget_one_call() {
  local _l _pre="" _names="" _fold=yes
  while IFS= read -r _l; do
    case "$_l" in *' --only '*) : ;; *) _fold=no; break ;; esac
    [ -n "$_pre" ] || _pre="${_l%% --only *}"
    [ "${_l%% --only *}" = "$_pre" ] || { _fold=no; break; }
    _names="$_names ${_l#* --only }"
  done <<< "$1"
  if [ "$_fold" = yes ] && [ -n "$_pre" ]; then printf '%s --only%s\n' "$_pre" "$_names"; else printf '%s\n' "$1"; fi
}

budget_refuse() {  # <suite basename>
  #   A name the shell has not expanded yet ($s.test.sh) is its own refusal, naming the lines a literal loop header
  #   gives (cmd_suite_loop_lines) as one call; with no words to give, the detail asks for the lines meant.
  case "$1" in
    *'$'*|*'`'*)
      local _loop_lines _spell
      _loop_lines="$(cmd_suite_loop_lines "$COMMAND" 2>/dev/null)"
      if [ -n "$_loop_lines" ]; then
        _spell="Spell each suite literally, all in one call — the words of the loop header:
$(_budget_one_call "$_loop_lines" | sed 's/^/    /')"
      else
        _spell="From this text no literal list can be derived: a command substitution, a glob or
a prefix assignment names no words, and a loop whose body reassigns its variable runs something
other than the words of its header, so no line is printed for it.
Write the literal names you mean, through the one door, several in one call:
    tests/run.sh --only a.test.sh b.test.sh"
      fi
      fold_block exit2 suite-run \
        "$(_budget_wire_fact "unexpanded name; allowed: " suite-run "spell each suite literally" "$2")" \
        "spell each suite literally" \
        "The name as read: $1

This wall reads your command text BEFORE the shell expands it, so a suite named by a
variable never resolves to a name it can check against your budget.

On the budget: ${2:-(nothing — this brief declared Suites: none)}

${_spell}"
      return 2 ;;
  esac
  #   A suite claimed through a script is refused by its own name, with the command that ran it beside it.
  local _via=""
  case "${_run:-}" in
    ''|*"$1"*) : ;;
    *) _via=" (run by: ${_run})" ;;
  esac
  fold_block exit2 suite-run \
    "$(_budget_wire_fact "allowed: " suite-run "run only the budgeted suites" "$2")" \
    "run only the budgeted suites" \
    "This is a BUDGET arm, not a safety wall: an extra suite run breaks nothing, it spends
forty minutes of a machine nobody else can use. The set was recorded on this agent's
roster row at dispatch, from the files its brief declared.

On the budget: ${2:-(nothing — this brief declared Suites: none)}
You asked for: $1${_via}

Run only what is on it. If the change genuinely reaches further than the brief said,
say so in your report and let the orchestrator widen the brief — a wider instrument is
its decision to make, and it is the one holding the suite budget for the run.
$(_budget_remedy_line "$1")"
  return 2
}

# budget_unrecorded <refused> -> no set is recorded: refused, naming the row, or the agent id.
budget_unrecorded() {  # <the refused suite or run>
  local _how
  _how="$(_budget_remedy_line "$1")"
  fold_block exit2 suite-run "no suite set is recorded for this agent" "send main the suites you need" \
    "${_BUDGET_UNSET_WHY}, so this BUDGET arm cannot tell a budgeted run
from an extra one, and it refuses rather than run the suite unbudgeted and unstamped.

You asked for: $1

Send the orchestrator the suites you need and why; it records them.
$_how"
  return 2
}

# The remedy line: --suites+ <suite> for a suite file, --reexec+ for a run, placeholders quoted; a whole-tree
# run is sent to session-poker.sh regression-run, built by _budget_whole_run_cmd.
_budget_whole_run_cmd() {
  printf 'bash %s regression-run --for <row>' "$(refuse_shell_word "$(refuse_plugin_root)/hooks/session-poker.sh")"
}
_budget_is_whole_run() {  # <the refused suite or run> -> 0 when it is the whole tree's runner, run whole
  case " ${1:-} " in
    *" --only "*|*" --one "*) return 1 ;;
  esac
  case "${1:-}" in
    run.sh|tests/run.sh|./tests/run.sh|*/tests/run.sh|"bash tests/run.sh"|"bash ./tests/run.sh"|"bash "*/tests/run.sh) return 0 ;;
    "tests/run.sh "*|"./tests/run.sh "*|"bash tests/run.sh "*|"bash ./tests/run.sh "*) return 0 ;;
  esac
  return 1
}

_budget_remedy_line() {  # <the refused suite or run>
  local _widen="--reexec+ '<cmd>'"
  if _budget_is_whole_run "${1:-}"; then
    printf 'run the whole suite by its one path, held to the full-run rules: %s' "$(_budget_whole_run_cmd)"
    return 0
  fi
  case "${1:-}" in
    *[[:space:]]*) : ;;
    *.test.sh) _widen="--suites+ $(refuse_shell_word "$1")" ;;
  esac
  #   The script path is one word. The target is the row name, else the agent id.
  printf "widen it: bash %s amend %s %s --reason '<why>' (main runs it)" \
    "$(refuse_shell_word "$(refuse_plugin_root)/hooks/session-poker.sh")" \
    "$(refuse_shell_word "${_BUDGET_ROW_NAME:-$ACTOR}" '<name>')" "$_widen"
}

# One claim per suite-class segment: file with the basename, or run with the collapsed command. read splits on the
# tab only and never globs, so no shell option is touched.
_CLAIMS=$(cmd_suite_claims "$COMMAND" "$BIONIC_ROOT" "$_BSG_CLAIM_CWD")
# The set is folded where the volume folds case, as the claims are; a set with no capital costs no fork.
_BSG_SET_CMP="$SUITES_ALLOWED"
case "$_BSG_SET_CMP" in
  *[ABCDEFGHIJKLMNOPQRSTUVWXYZ]*) ! cmd_case_blind "$BIONIC_ROOT" || _BSG_SET_CMP="$(printf '%s' "$_BSG_SET_CMP" | tr 'A-Z' 'a-z')" ;;
esac
local _RUNS_CMP; _RUNS_CMP=$(_declared_runs "$RE_EXECUTES")
_BSG_RUNS=0
while IFS=$'\t' read -r _kind _target _run; do
  [ -n "$_kind" ] || continue
  #   A script start: nothing the text definitely runs.
  [ "$_kind" != "script" ] || { _BSG_SCRIPT=1; continue; }
  _BSG_RUNS=1

  #   Only where the project has the door (_door_in_tree) is tests/run.sh --only a door claim; else it is the file
  #   claim for run.sh, judged by the full-tree arm.
  _DOOR_HERE=no
  if [ "$_kind" = "file" ] || [ "$_kind" = "only" ]; then
    _bsg_cd_walk; _door_in_tree
    if [ "$_kind" = "only" ] && [ "$_DOOR_HERE" != yes ]; then _kind="file"; _target="run.sh"; fi
  fi

  #   The full tree first, fail-closed: admitted only on a row naming run.sh in suites_allowed=, as the dispatch
  #   wall judges it.
  if [ "$_kind" = "file" ] && [ "$_target" = "run.sh" ]; then
    case " $_BSG_SET_CMP " in
      *" run.sh "*) continue ;;
    esac
    #     The remedy names the first budgeted suite in the one spelling admitted.
    _ft_first="${SUITES_ALLOWED%% *}"
    fold_block exit2 suite-run \
      "$(_budget_wire_fact "full tree refused; allowed: " suite-run "run your brief's suites" "$SUITES_ALLOWED")" \
      "run your brief's suites" \
      "This is a BUDGET arm, not a safety wall.
The full suite runs once, on the head being released, by one runner, held to the
full-run rules; a writer proves its change by the suites its brief names.
On the budget: ${SUITES_ALLOWED:-(nothing — no set was recorded for this agent)}

Run the suites your brief named, through the one door (wave-28 T36):
    tests/run.sh --only ${_ft_first:-<suite>.test.sh}
The whole run's one path, run as printed (\`tests/run.sh --one\` is the runner's
internal worker mode, the full tree to this budget):
    $(_budget_whole_run_cmd)
If the change reaches past your suites, say so in your report: the orchestrator
widens the brief or dispatches the runner."
    return 2
  fi
  #   The one door: a dispatched agent runs a suite through tests/run.sh --only; a bare form is refused, where
  #   the project has the door.
  if [ "$_kind" = "file" ] && [ "$_DOOR_HERE" = yes ]; then
    _door_name="$_target"
    case "$_door_name" in *'$'*|*'`'*|'') _door_name='<suite>' ;; esac
    _door_fact="use tests/run.sh --only $_door_name"
    [ $(( $(bionic_cols "bionic: suite-run refused — $_door_fact (one door)") )) -le "${BIONIC_LINE_WIDTH:-100}" ] \
      || _door_fact="use tests/run.sh --only <suite>"
    fold_block exit2 suite-run "$_door_fact" "one door" \
      "A dispatched agent runs a suite through the runner, never by the suite file alone. The
runner gives the suite its world: the interpreter pin (bash -> /bin/bash first on PATH), its
environment, the adoption wall, and one gate ask per suite. A bare run gets none of them.

You ran: $_run

Run it through the one door instead, one call, naming each suite by its file name:
    tests/run.sh --only ${_door_name}
Several suites go in one call: tests/run.sh --only a.test.sh b.test.sh"
    return 2
  fi

  #   A run matching a declaration under re_executes= exactly is admitted, in runner and shell spellings alike;
  #   never the full tree.
  if _run_is_declared "$_run" "$_RUNS_CMP"; then continue; fi

  #   A run declared under Re-executes and read inside a script is admitted as if typed bare.
  if [ "$_kind" = "run" ] && _run_is_declared "$_target" "$_RUNS_CMP"; then continue; fi

  [ "$_kind" != "run" ] || [ "$_target" = "$_run" ] || _run="$_run — the script runs: $_target"

  #   A runner form is held to the declared runs: suites_allowed= holds basenames, and a run is never on it. A row
  #   with neither statement refuses, naming why (budget_unrecorded).
  if [ "$_kind" != "file" ] && [ "$_kind" != "only" ]; then
    [ "$BUDGET_STATED" = yes ] || [ -n "$RE_EXECUTES" ] || { budget_unrecorded "$_run"; return 2; }
    _shown="$RE_EXECUTES"
    [ -z "$SUITES_ALLOWED" ] || _shown="${_shown:+$_shown }$SUITES_ALLOWED"
    budget_refuse "$_run" "$_shown"
    return 2
  fi

  [ "$BUDGET_STATED" = yes ] || [ -n "$RE_EXECUTES" ] || { budget_unrecorded "$_target"; return 2; }
  [ "$BUDGET_STATED" = yes ] || continue
  case " $_BSG_SET_CMP " in
    *" $_target "*) : ;;
    *) budget_refuse "$_target" "$SUITES_ALLOWED"; return 2 ;;
  esac
done <<< "$_CLAIMS"

# A command that runs no suite and claims no run is admitted as typed, neither repaired nor booked.
if ! _bsg_booked_class "$_WALL_CLASS" && [ "$_BSG_RUNS" = 0 ]; then
  return 0
fi

_bsg_review_mark

# ARM R: a suite timeout absent or under the harness maximum is raised to it through updatedInput. Last, so a
# refused call is never repaired: its stderr and audit lines cannot be recalled.
local _BSG_MAX _BSG_TIMEOUT
_BSG_MAX="${BASH_MAX_TIMEOUT_MS:-600000}"
_BSG_TIMEOUT=$(bionic_jq '.tool_input.timeout')
case "$_BSG_TIMEOUT" in
  ''|*[!0-9]*) _BSG_TIMEOUT="" ;;
esac
if [ -z "$_BSG_TIMEOUT" ] || [ "$_BSG_TIMEOUT" -lt "$_BSG_MAX" ]; then
  #   Built from the whole original tool_input: the input, this timeout, then the wrap, in one object.
  if _bsg_stage_input yes "$_BSG_MAX"; then
    #     Staged, and return 1, since the fold discards what a return 0 staged. The finding channel is declared
    #     here: only the gate body sets it otherwise.
    BIONIC_FINDING_CHANNEL="background-suite-guard"
    BIONIC_FINDING_SUBJECT="$COMMAND"
    bionic_finding_root() { printf '%s' "$BIONIC_ROOT"; }
    log_finding suite-timeout "repaired from=${_BSG_TIMEOUT:-absent} to=$_BSG_MAX agent=$ACTOR"
    return 1
  fi
  #   jq built nothing, which the preamble of hooks/bash-walls.sh makes unexpected: the call passes unrepaired.
fi

# Nothing to repair: the call is allowed, and booked.
_bsg_stage_input yes && return 1
return 0
}

# _wall_stash_run: the first segment that touches the stash; of reflog only show, list, exists read.
_wall_stash_run() {  # <command> -> it, 0 · 1 none
  local _line _a
  local -a _v
  while IFS= read -r _line; do
    [ -n "$_line" ] || continue
    git_argv_parse "$_line" || continue
    case "$GIT_SUB" in
      stash)
        _a="${GIT_ARGS%%"$GIT_ARGV_US"*}"
        case "$_a" in ""|-*) printf 'git stash' ;; *) printf 'git stash %s' "$_a" ;; esac
        return 0 ;;
      update-ref)
        case "$GIT_ARGV_US$GIT_ARGS$GIT_ARGV_US" in
          *"${GIT_ARGV_US}refs/stash${GIT_ARGV_US}"*) printf 'git update-ref refs/stash'; return 0 ;;
        esac ;;
      reflog)
        IFS="$GIT_ARGV_US" read -r -a _v <<< "$GIT_ARGS"
        case "${_v[0]:-}" in ""|-*|show|list|exists) ;; *) printf 'git reflog %s' "${_v[0]}"; return 0 ;; esac ;;
    esac
  done <<< "$(git_argv_expand "$1")"
  return 1
}

# wall_stash: an agent never touches the stash, one shelf every worker shares. Handed BIONIC_STASH_RUN.
# [WALL: tests/stash-wall.test.sh]
wall_stash() {  # <event> -> 0 nothing · 2 block
  [ -n "${BIONIC_STASH_RUN:-}" ] || return 0
  fold_block exit2 stash "the stash is one shelf shared by every worker" "commit on your own branch" \
    "This call runs \`$BIONIC_STASH_RUN\`. The stash is one shelf in the person's repository, shared by every worker:
reading it, adding to it or emptying it reaches every other worker's tree. Keep your work as a commit on your own
branch, and tell the orchestrator if you need a change set aside."
  return 2
}

# wall_memory_store: an engaged session never writes under <projects>/*/memory. It reads BIONIC_MEM_PROJECTS and
# BIONIC_WRITE_TARGETS (cmd_write_targets), handed by the collector; either empty judges nothing. The Write and
# Edit half is in hooks/canonical-sdlc-governing-skill.sh.
wall_memory_store() {  # <event> -> 0 nothing · 2 block
  local _mp="${BIONIC_MEM_PROJECTS:-}" _t _hit=""
  [ -n "$_mp" ] && [ -n "${BIONIC_WRITE_TARGETS:-}" ] || return 0
  while IFS= read -r _t; do
    case "$_t" in
      "$_mp"/*/memory|"$_mp"/*/memory/*) _hit="$_t"; break ;;
    esac
  done <<< "$BIONIC_WRITE_TARGETS"
  [ -n "$_hit" ] || return 0
  fold_block exit2 write "this writes the memory store" "use record/<wave>/assumptions.md" \
    "This command writes $_hit, inside the auto-memory store ($_mp/*/memory). An engaged run
keeps what it learns where the run can see it: a judgment call goes in
record/<wave>/assumptions.md, and a correction that should outlive the run goes to the user
as a rule proposal (record/<wave>/user-rules-proposed.md), for the rules file that owns it.
Nothing that gates or reviews this run reads the store. Reading it stays open."
  return 2
}

wall_commit_unjudged() {  # <event> -> 0 nothing · 2 block
  local c="${BIONIC_UNJUDGED:-}"
  c="${c%%$'\n'*}"
  [ -n "$c" ] || return 0
  fold_block exit2 commit "a commit in the range is unjudged" "commit it again, or bypass it" \
    "unjudged commit $c: no wall admitted it. $(line_unjudged_fix "$c")"
  return 2
}
