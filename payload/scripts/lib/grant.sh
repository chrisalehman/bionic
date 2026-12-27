#!/bin/bash
# payload/scripts/lib/grant.sh — the grant: who may write and delete what, and the verdict, the
# last link of a chain of grants (human to run, run to each agent), none wider than its parent.
#
#   grant_roots <class> [<key>=<value>]...
#       Sets GRANT_WRITE_ROOTS and GRANT_DELETE_ROOTS (newline-separated) and GRANT_MAIN_ROOT;
#       prints nothing; rc 0. rc 2, all three empty, on an unknown class, an unknown or repeated
#       key, a value holding a newline or tab, or an unusable `main=`. Keys, each optional:
#         scratch=<dir>    the session scratch          every class: write and delete
#         session=<dir>    its scratch home folder      as scratch=
#         checkout=<dir>   the wave checkout            lead: write and delete
#         tree=<dir>       a tree this session recorded lead: write and delete (repeatable)
#         own=<dir>        the asker's recorded tree    writer: write and delete
#         record=<dir>     the run's record directory   lead: write and delete; writer: write
#         plan=<file>      a plan file of the run       lead: write and delete (repeatable)
#         report=<file>    the asker's declared report  reader: write, only when it lies
#                                                       strictly inside record= or scratch=
#         main=<dir>       the project's main checkout  every class: no root; the carve-outs
#       A fact a class does not take is ignored. A missing fact, or one not absolute, holding a
#       `..` component, or `/`, adds no root: a grant only narrows. Scratch comes first, so the
#       first delete root is a place to put a script.
#
#   grant_decide <class> <write-roots> <delete-roots> <effects> [<category>] [<main-root>]
#       Prints one line, rc 0: `allow`, `deny-fix<TAB><reason><TAB><fix>` or
#       `deny-reserved<TAB><category><TAB><reason>`. rc 2, nothing on stdout, on an unknown class
#       or category, an unusable main root, or an effect line that is not `W<TAB><path>`,
#       `D<TAB><path>`, `R<TAB><path>`, `RR<TAB><path>` or `?<TAB><reason><TAB><segment>`. A read
#       (R, RR) confines nothing. <category> is grant_reserved's answer, <main-root> GRANT_MAIN_ROOT.
#
#   grant_reserved <tool> <command or path>
#       Prints the category (leaves-the-machine, credentials, production-infrastructure, billing)
#       or nothing. The program a word runs is git-argv.sh's cmd_word_fold answer; a path,
#       subcommand or option matched to refuse is matched without regard to case.
#
#   grant_host_change <segment-line>: rc 0 when it changes something on the host; a gh read does not.
#
#   grant_reserved_effects <home> <effect lines>
#       Prints `credentials` or nothing; rc 0. Given every spelling, typed and resolved, of every
#       path an action touches: a path shaped as a credential store is credentials, and so is an
#       RR (a descending read) of `/` or of a path holding a store under <home>, or with no home.
#
#   grant_resolve <path>
#   grant_resolve_lines <effect lines>
#       The only functions here that touch the filesystem. grant_resolve prints an absolute path's
#       real location, symlinks and `..` resolved, its last parts existing or not; rc 0. An
#       unresolvable path prints `?<TAB><path>`, rc 1, read as outside every root.
#       grant_resolve_lines resolves every W, D, R and RR line in one process; rc 0.
#
# The rule: allow iff every effect is a resolved path inside the grant, none is a bionic state
# file, and no reserved category matched; an empty effect list allows. The first failure in this
# order is the one the denial names:
#   1. a reserved category              deny-reserved (it wins over every allow)
#   2. a state file, for every class    deny-fix, before any root is consulted
#      (then a W to a device sink is skipped: it is no effect, for every class)
#   3. an effect the reader marked `?`  deny-fix
#   4. a path that is not resolved      deny-fix (relative, a `..` component, the `?` mark)
#   5. a path the main root keeps from every run's checkout          deny-fix
#   6. a W outside the write roots, or a D not strictly beneath a delete root   deny-fix
# Containment is by path component (`/x/25-T1` never holds `/x/25-T10/f`); no root is deleted by
# anyone. A state file is a basename `<class>-*` of GRANT_STATE_CLASSES under a `.bionic/tmp`,
# case-blind; deleting `.bionic` or `.bionic/tmp` is one too. The device sinks are /dev/null,
# /dev/stdout, /dev/stderr, /dev/tty and /dev/fd/<digits>.
# Rule 5: under <main>/.bionic or <main>/.worktrees only a root itself inside grants; <main>/.git
# grants nothing; no one deletes <main> or above. A table miss is still denied, as rule 3.
#
# The four decision functions are pure: every fact is an argument, none reads a file, the
# environment or git, so a credential path is known by shape. Sourced. Bash 3.2.
# [WALL: tests/grant.test.sh]

if [ -n "${GRANT_LIB_LOADED:-}" ]; then
  return 0 2>/dev/null || true
fi

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need git-argv.sh git_argv_expand || return 1
GRANT_LIB_LOADED=1

GRANT_TAB=$'\t'
GRANT_NL=$'\n'
GRANT_WRITE_ROOTS=""
GRANT_DELETE_ROOTS=""
GRANT_MAIN_ROOT=""

# _grant_clean_root <path> — prints the root less trailing slashes; rc 1 if it cannot be a root.
_grant_clean_root() {
  local p="${1-}"
  while [ "${#p}" -gt 1 ] && [ "${p%/}" != "$p" ]; do p="${p%/}"; done
  case "$p" in
    /) return 1 ;;
    /*) ;;
    *) return 1 ;;
  esac
  case "$p" in
    */../*|*/..) return 1 ;;
  esac
  printf '%s' "$p"
}

# _grant_add <w|wd> <path> — appends a usable root to the write list, and for `wd` the delete list.
_grant_add() {
  local r
  r="$(_grant_clean_root "${2-}")" || return 0
  GRANT_WRITE_ROOTS="${GRANT_WRITE_ROOTS:+$GRANT_WRITE_ROOTS$GRANT_NL}$r"
  if [ "$1" = wd ]; then
    GRANT_DELETE_ROOTS="${GRANT_DELETE_ROOTS:+$GRANT_DELETE_ROOTS$GRANT_NL}$r"
  fi
}

grant_roots() {
  local cls="${1-}" kv key val p r bound=""
  local scratch="" session="" checkout="" own="" record="" report="" trees="" plans="" main="" seen=" "
  GRANT_WRITE_ROOTS=""
  GRANT_DELETE_ROOTS=""
  GRANT_MAIN_ROOT=""
  case "$cls" in
    lead|writer|reader|unbound) ;;
    *) printf 'grant_roots: unknown class: %s\n' "$cls" >&2; return 2 ;;
  esac
  shift
  for kv in "$@"; do
    case "$kv" in
      *=*) ;;
      *) printf 'grant_roots: not key=value: %s\n' "$kv" >&2; return 2 ;;
    esac
    key="${kv%%=*}"
    val="${kv#*=}"
    case "$val" in
      *"$GRANT_NL"*|*"$GRANT_TAB"*)
        printf 'grant_roots: %s carries a newline or a tab\n' "$key" >&2; return 2 ;;
    esac
    case "$key" in
      scratch|session|checkout|own|record|report|main)
        case "$seen" in
          *" $key "*) printf 'grant_roots: %s given twice\n' "$key" >&2; return 2 ;;
        esac
        seen="$seen$key "
        ;;
    esac
    case "$key" in
      scratch) scratch="$val" ;;
      session) session="$val" ;;
      checkout) checkout="$val" ;;
      own) own="$val" ;;
      record) record="$val" ;;
      report) report="$val" ;;
      main) main="$val" ;;
      tree) trees="$trees$GRANT_NL$val" ;;
      plan) plans="$plans$GRANT_NL$val" ;;
      *) printf 'grant_roots: unknown fact: %s\n' "$key" >&2; return 2 ;;
    esac
  done
  if [ -n "$main" ]; then
    main="$(_grant_clean_root "$main")" || {
      printf 'grant_roots: main is not an absolute directory other than /\n' >&2; return 2; }
  fi
  GRANT_MAIN_ROOT="$main"
  _grant_add wd "$scratch"
  _grant_add wd "$session"
  case "$cls" in
    lead)
      _grant_add wd "$checkout"
      while IFS= read -r p; do _grant_add wd "$p"; done <<< "$trees"
      _grant_add wd "$record"
      while IFS= read -r p; do _grant_add wd "$p"; done <<< "$plans"
      ;;
    writer)
      _grant_add wd "$own"
      _grant_add w "$record"
      ;;
    reader)
      r="$(_grant_clean_root "$record")" && bound="$r"
      r="$(_grant_clean_root "$scratch")" && bound="${bound:+$bound$GRANT_NL}$r"
      if r="$(_grant_clean_root "$report")" && _grant_beneath "$r" "$bound"; then
        _grant_add w "$r"
      fi
      ;;
  esac
  return 0
}

# _grant_inside <path> <roots> — rc 0 when a root contains the path, by path component.
_grant_inside() {
  local p="$1" r
  while IFS= read -r r; do
    [ -n "$r" ] || continue
    case "$p" in
      "$r"|"$r"/*) return 0 ;;
    esac
  done <<< "$2"
  return 1
}

# _grant_trim <path> -> _GRANT_P, the path less trailing `/` and `/.`; a global, no subshell.
_GRANT_P=""
_grant_trim() {
  _GRANT_P="${1-}"
  while :; do
    case "$_GRANT_P" in
      ?*/) _GRANT_P="${_GRANT_P%/}" ;;
      ?*/.) _GRANT_P="${_GRANT_P%/.}" ;;
      *) return 0 ;;
    esac
  done
}

# _grant_beneath <path> <roots> — rc 0 when a root contains the trimmed path strictly.
_grant_beneath() {
  local r
  _grant_trim "$1"
  while IFS= read -r r; do
    [ -n "$r" ] || continue
    case "$_GRANT_P" in
      "$r"/?*) return 0 ;;
    esac
  done <<< "$2"
  return 1
}

# _grant_unresolved <path> — rc 0 when the path is relative (the `?` mark too) or holds `..`.
_grant_unresolved() {
  case "$1" in
    /*) ;;
    *) return 0 ;;
  esac
  case "$1" in
    */../*|*/..) return 0 ;;
  esac
  return 1
}

# Equal to patrol.sh's PATROL_STATE_CLASSES, which this pure lib may not source (tests/grant.test.sh §G19).
GRANT_STATE_CLASSES="roster preflight engaged sweeper patrol stop-orders tick-digest workspaces gate start-clock owed"

# _grant_is_state <W|D> <path> — rc 0 for a bionic state file, case-blind; nocasematch restored.
_grant_is_state() {
  local p="$2" c nc=0 hit=1
  while [ "${#p}" -gt 1 ] && [ "${p%/}" != "$p" ]; do p="${p%/}"; done
  case "$p" in
    */.[Bb][Ii][Oo][Nn][Ii][Cc]|*/.[Bb][Ii][Oo][Nn][Ii][Cc]/[Tt][Mm][Pp])
      [ "$1" = D ] && return 0
      return 1
      ;;
    */.[Bb][Ii][Oo][Nn][Ii][Cc]/[Tt][Mm][Pp]/*) ;;
    *) return 1 ;;
  esac
  p="${p##*/}"
  shopt -q nocasematch && nc=1
  shopt -s nocasematch
  for c in $GRANT_STATE_CLASSES; do
    case "$p" in
      "$c"-*) hit=0; break ;;
    esac
  done
  [ "$nc" -eq 1 ] || shopt -u nocasematch
  return "$hit"
}

# _grant_is_sink <path> — rc 0 when the path is exactly one of the device sinks.
_grant_is_sink() {
  case "$1" in
    /dev/null|/dev/stdout|/dev/stderr|/dev/tty) return 0 ;;
    /dev/fd/*)
      case "${1#/dev/fd/}" in
        ""|*[!0-9]*) return 1 ;;
      esac
      return 0
      ;;
  esac
  return 1
}

# _grant_shared <path> <main> <bionic|worktrees|git> — rc 0 when the path is in <main>/.<name>.
_grant_shared() {
  local p="$1" seg
  while [ "${#p}" -gt 1 ] && [ "${p%/}" != "$p" ]; do p="${p%/}"; done
  case "$p" in
    "$2"/*) ;;
    *) return 1 ;;
  esac
  seg="${p#"$2"/}"
  seg="${seg%%/*}"
  case "$3:$seg" in
    bionic:.[Bb][Ii][Oo][Nn][Ii][Cc]) return 0 ;;
    worktrees:.[Ww][Oo][Rr][Kk][Tt][Rr][Ee][Ee][Ss]) return 0 ;;
    git:.[Gg][Ii][Tt]) return 0 ;;
  esac
  return 1
}

# _grant_holds_main <path> <main> — rc 0 when the path is the main root or a directory above it.
_grant_holds_main() {
  local p="$1"
  while [ "${#p}" -gt 1 ] && [ "${p%/}" != "$p" ]; do p="${p%/}"; done
  [ "$p" = / ] && return 0
  case "$2" in
    "$p"|"$p"/*) return 0 ;;
  esac
  return 1
}

# _grant_list <roots> — the roots as prose: `a`, `a and b`, `a, b and c`.
_grant_list() {
  local r out="" last="" n=0
  while IFS= read -r r; do
    [ -n "$r" ] || continue
    if [ -n "$last" ]; then out="${out:+$out, }$last"; fi
    last="$r"
    n=$((n + 1))
  done <<< "$1"
  if [ "$n" -le 1 ]; then printf '%s' "$last"; else printf '%s and %s' "$out" "$last"; fi
}

# _grant_who <class> — the asker as a sentence names it.
_grant_who() {
  case "$1" in
    lead) printf 'the lead' ;;
    unbound) printf 'this session' ;;
    reader) printf 'this read-only agent' ;;
    *) printf 'this %s' "$1" ;;
  esac
}

# _grant_roots_text <class> <write-roots> <delete-roots> — one sentence naming the grant.
_grant_roots_text() {
  local who
  who="$(_grant_who "$1")"
  case "$who" in
    the*) who="The${who#the}" ;;
    this*) who="This${who#this}" ;;
  esac
  if [ -z "$2" ]; then
    printf '%s has no workspace recorded.' "$who"
  elif [ "$2" = "$3" ]; then
    printf '%s may write and delete under %s.' "$who" "$(_grant_list "$2")"
  elif [ -z "$3" ]; then
    printf '%s may write only to %s.' "$who" "$(_grant_list "$2")"
  else
    printf '%s may write under %s, and delete under %s.' "$who" "$(_grant_list "$2")" "$(_grant_list "$3")"
  fi
}

# _grant_category_words <category> — the category as the reason reads it.
_grant_category_words() {
  case "$1" in
    leaves-the-machine) printf 'leaves the machine' ;;
    credentials) printf 'touches credentials' ;;
    production-infrastructure) printf 'acts on production infrastructure' ;;
    billing) printf 'touches billing' ;;
  esac
}

grant_decide() {
  local cls="${1-}" wr_in="${2-}" dr_in="${3-}" effects="${4-}" cat="${5-}" main="${6-}"
  local line rest reason r wr="" dr="" kind path seg how ewr edr
  local wr_b="" dr_b="" wr_t="" dr_t=""
  local worst=9 rank n_fail=0 f_kind="" f_path="" f_seg="" f_how=""
  case "$cls" in
    lead|writer|reader|unbound) ;;
    *) printf 'grant_decide: unknown class: %s\n' "$cls" >&2; return 2 ;;
  esac
  case "$cat" in
    ""|leaves-the-machine|credentials|production-infrastructure|billing) ;;
    *) printf 'grant_decide: unknown category: %s\n' "$cat" >&2; return 2 ;;
  esac
  if [ -n "$main" ]; then
    main="$(_grant_clean_root "$main")" || {
      printf 'grant_decide: main root is not an absolute directory other than /\n' >&2; return 2; }
  fi

  while IFS= read -r line; do
    [ -n "$line" ] || continue
    case "$line" in
      "W$GRANT_TAB"?*|"D$GRANT_TAB"?*|"R$GRANT_TAB"?*|"RR$GRANT_TAB"?*) continue ;;
      "?$GRANT_TAB"*)
        rest="${line#\?"$GRANT_TAB"}"
        reason="${rest%%"$GRANT_TAB"*}"
        if [ -n "$reason" ] && [ "$reason" != "$rest" ]; then continue; fi
        ;;
    esac
    printf 'grant_decide: malformed effect line: %s\n' "$line" >&2
    return 2
  done <<< "$effects"

  # 1. Reserved wins over everything.
  if [ -n "$cat" ]; then
    printf 'deny-reserved\t%s\tThis action %s, a category reserved for the human: it is the human'"'"'s to act on, not this agent'"'"'s. Do not retry it or work around it; report it to the lead, who will raise it with the human.\n' \
      "$cat" "$(_grant_category_words "$cat")"
    return 0
  fi

  while IFS= read -r line; do
    r="$(_grant_clean_root "$line")" && wr="${wr:+$wr$GRANT_NL}$r"
  done <<< "$wr_in"
  while IFS= read -r line; do
    r="$(_grant_clean_root "$line")" && dr="${dr:+$dr$GRANT_NL}$r"
  done <<< "$dr_in"

  # 5a, 5b. Inside a shared directory, only roots themselves inside it count.
  if [ -n "$main" ]; then
    while IFS= read -r r; do
      [ -n "$r" ] || continue
      if _grant_shared "$r" "$main" bionic; then wr_b="${wr_b:+$wr_b$GRANT_NL}$r"
      elif _grant_shared "$r" "$main" worktrees; then wr_t="${wr_t:+$wr_t$GRANT_NL}$r"
      fi
    done <<< "$wr"
    while IFS= read -r r; do
      [ -n "$r" ] || continue
      if _grant_shared "$r" "$main" bionic; then dr_b="${dr_b:+$dr_b$GRANT_NL}$r"
      elif _grant_shared "$r" "$main" worktrees; then dr_t="${dr_t:+$dr_t$GRANT_NL}$r"
      fi
    done <<< "$dr"
  fi

  # 2–6. The denial names the first effect of the lowest rank.
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    kind="${line%%"$GRANT_TAB"*}"
    case "$kind" in R|RR) continue ;; esac
    rest="${line#*"$GRANT_TAB"}"
    rank=0
    how=""
    if [ "$kind" = "?" ]; then
      path="${rest%%"$GRANT_TAB"*}"
      seg="${rest#*"$GRANT_TAB"}"
      rank=3
    else
      path="$rest"
      seg=""
      ewr="$wr"
      edr="$dr"
      if [ -n "$main" ]; then
        if _grant_shared "$path" "$main" bionic; then ewr="$wr_b"; edr="$dr_b"; how=bionic
        elif _grant_shared "$path" "$main" worktrees; then ewr="$wr_t"; edr="$dr_t"; how=worktrees
        elif _grant_shared "$path" "$main" git; then how=git
        elif [ "$kind" = D ] && _grant_holds_main "$path" "$main"; then how=holds
        fi
      fi
      if _grant_is_state "$kind" "$path"; then
        rank=2
      elif [ "$kind" = W ] && _grant_is_sink "$path"; then
        rank=0
      elif _grant_unresolved "$path"; then
        rank=4
      elif [ "$how" = git ] || [ "$how" = holds ]; then
        rank=5
      elif [ "$kind" = W ]; then
        if ! _grant_inside "$path" "$ewr"; then
          rank=6
          _grant_inside "$path" "$wr" && rank=5
        fi
      elif ! _grant_beneath "$path" "$edr"; then
        # The root itself, a write-only place, a carved-out one, or outside, in that order.
        rank=6
        if _grant_inside "$_GRANT_P" "$edr"; then how=root
        elif _grant_inside "$_GRANT_P" "$ewr"; then how=add-only
        elif _grant_beneath "$path" "$dr"; then rank=5
        fi
      fi
    fi
    [ "$rank" -gt 0 ] || continue
    n_fail=$((n_fail + 1))
    if [ "$rank" -lt "$worst" ]; then
      worst=$rank; f_kind="$kind"; f_path="$path"; f_seg="$seg"; f_how="$how"
    fi
  done <<< "$effects"

  if [ "$n_fail" -eq 0 ]; then
    printf 'allow\n'
    return 0
  fi

  case "$worst" in
    2) reason="$f_path is one of bionic's own state files, which are in no workspace." ;;
    3)
      [ "${#f_seg}" -le 200 ] || f_seg="${f_seg:0:200}..."
      reason="Could not tell what this command writes or deletes ($f_path) in: $f_seg."
      ;;
    4) reason="Could not resolve $f_path to a real location, so it cannot be shown to be inside the workspace." ;;
    5)
      case "$f_how" in
        holds)
          if _grant_holds_main "$main" "$f_path"; then
            reason="$f_path is the project's main checkout, and the project's shared directories are not part of a run's checkout, so no one may delete it."
          else
            reason="$f_path holds the whole project at $main, and the project's shared directories are not part of a run's checkout, so no one may delete it."
          fi
          ;;
        git) reason="$f_path is in $main/.git, and the project's shared directories are not part of a run's checkout: nothing in .git is in any workspace." ;;
        *) reason="$f_path is in $main/.$f_how, and the project's shared directories are not part of a run's checkout: only what this run recorded inside them is in a workspace." ;;
      esac
      ;;
    6)
      if [ "$f_kind" = W ]; then
        reason="$f_path is outside the workspace of $(_grant_who "$cls")."
      elif [ "$f_how" = root ]; then
        reason="$f_path is a root of the workspace of $(_grant_who "$cls"): what is inside it may be deleted, the root itself may not."
      elif [ "$f_how" = add-only ]; then
        reason="$f_path is in a place $(_grant_who "$cls") may add to but not delete from."
      else
        reason="$f_path is outside where $(_grant_who "$cls") may delete."
      fi
      ;;
  esac
  if [ "$n_fail" -gt 1 ]; then
    reason="$reason $((n_fail - 1)) more of its effects could not be shown inside either."
  fi
  reason="$reason $(_grant_roots_text "$cls" "$wr" "$dr")"

  # The fix: one step. A writer or reader is sent to the lead; the lead and an unbound session to
  # the human.
  local dir="${dr%%"$GRANT_NL"*}" fix up="the lead"
  case "$cls" in lead|unbound) up="the human" ;; esac
  if [ -z "$dir" ]; then
    fix="Report to $up that this asker has no workspace to work in, and wait for one."
  else
    case "$worst" in
      2) fix="Leave the file untouched, and ask $up if the task needs that state changed." ;;
      3) fix="Put the commands in a script file under $dir and run it from there with bash." ;;
      4) fix="Name the target by its full real path under $dir." ;;
      5)
        if [ "$f_kind" = W ]; then
          fix="Write it under $dir instead."
        elif [ "$up" = "the human" ]; then
          fix="Leave it in place, and report it to the human if it must go."
        else
          fix="Leave it in place and ask the lead to remove it if it must go."
        fi
        ;;
      6)
        if [ "$f_kind" = W ]; then
          fix="Write it under $dir instead."
        elif [ "$f_how" = add-only ]; then
          fix="Leave it in place and write a new file beside it instead."
        elif [ "$up" = "the human" ]; then
          fix="Leave it in place, and report it to the human if it must go."
        else
          fix="Leave it in place and ask the lead to remove it if it must go."
        fi
        ;;
    esac
  fi
  printf 'deny-fix\t%s\t%s\n' "$reason" "$fix"
  return 0
}

# The credential stores under a home: a trailing `/` is a directory and all beneath it, else a
# file. Listed when a common tool keeps a secret there by default.
GRANT_CREDENTIAL_STORES=".ssh/ .aws/ .config/gh/ .gnupg/ .config/gcloud/ .azure/ .kube/config .docker/config.json .cargo/credentials.toml .netrc .npmrc .pypirc .git-credentials .env .env.*"

# _grant_build_stores — at load: _GRANT_CRED_RE and _GRANT_CRED_SCREEN, the screen's words.
_GRANT_CRED_RE=""
_GRANT_CRED_SCREEN=""
_grant_build_stores() {
  local s e hadf=0
  _GRANT_CRED_RE=""
  _GRANT_CRED_SCREEN=""
  case "$-" in *f*) hadf=1 ;; esac
  set -f
  for s in $GRANT_CREDENTIAL_STORES; do
    e="${s%/}"
    e="${e//./\\.}"
    e="${e//\*/[^/]*}"
    case "$s" in
      */) e="(^|/)$e(/|\$)" ;;
      *) e="(^|/)$e\$" ;;
    esac
    _GRANT_CRED_RE="${_GRANT_CRED_RE:+$_GRANT_CRED_RE|}$e"
    e="${s%%/*}"
    e="${e%%\**}"
    e="${e//./\\.}"
    case "|$_GRANT_CRED_SCREEN|" in
      *"|$e|"*) ;;
      *) _GRANT_CRED_SCREEN="${_GRANT_CRED_SCREEN:+$_GRANT_CRED_SCREEN|}$e" ;;
    esac
  done
  [ "$hadf" -eq 1 ] || set +f
}
_grant_build_stores

# _grant_is_credential <word> — rc 0 when the word, past an option's `=`, has a store's shape.
_grant_is_credential() {
  local w="${1-}"
  case "$w" in
    -*=*) w="${w#*=}" ;;
  esac
  while [ "${#w}" -gt 1 ] && [ "${w%/}" != "$w" ]; do w="${w%/}"; done
  case "$w" in
    .*|*/.*) ;;
    *) return 1 ;;
  esac
  [[ "$w" =~ $_GRANT_CRED_RE ]]
}

# _grant_reaches_store <path> <home> — rc 0 when a recursive read of the path may reach a store.
_grant_reaches_store() {
  local p="$1" h="$2" s hadf=0 hit=1
  while [ "${#p}" -gt 1 ] && [ "${p%/}" != "$p" ]; do p="${p%/}"; done
  while [ "${#h}" -gt 1 ] && [ "${h%/}" != "$h" ]; do h="${h%/}"; done
  [ "$p" = / ] && return 0
  [ -n "$h" ] || return 0
  case "$p" in /*) ;; *) return 0 ;; esac
  case "$-" in *f*) hadf=1 ;; esac
  set -f
  for s in $GRANT_CREDENTIAL_STORES; do
    s="$h/${s%/}"
    case "$s" in
      "$p"|"$p"/*) hit=0; break ;;
    esac
  done
  [ "$hadf" -eq 1 ] || set +f
  return "$hit"
}

# The registry's tools, by how their words are known. npm, gem and twine have a closed set of commands: only those in
# their PASS list run, each writing nothing to the registry (local work among them), and every other asks, an
# abbreviation or a new command included. pnpm, yarn and cargo run a word they do not know as the project's script or
# plugin: their WRITES list asks and any other word passes, so a script named like one of those asks.
GRANT_PASS_NPM="approve-scripts audit bugs cache ci completion config dedupe deny-scripts diff docs doctor edit exec explain explore find-dupes fund get help help-search init install install-ci-test install-scripts install-test link ll ls outdated pack ping pkg prefix prune query rebuild repo restart root run sbom search set shrinkwrap stars start stop test uninstall update version view whoami home issues info show find add unlink remove rm r un rb list ln create i in it cit u up upgrade c s se tst t ddp v run-script clean-install clean-install-test x why la ic"
GRANT_PASS_GEM="build cert check cleanup contents dependency env environment exec fetch generate_index help i info install list lock mirror open outdated pristine query rdoc rebuild search server signout sources specification stale uninstall unpack up update which"
# What the npm registry's clients (npm, pnpm, yarn) and cargo write there.
GRANT_WRITES_NPM="publish stage unpublish deprecate undeprecate dist-tag dist-tags tag owner author access team org ogr hook star unstar profile token trust login logout adduser add-user"
GRANT_WRITES_CARGO="publish yank owner"
# `<command>:<subcommand>` of an npm registry command that only reads.
GRANT_READ_SUBS="access:list access:get access:ls-packages access:ls-collaborators owner:ls owner:list dist-tag: dist-tag:ls dist-tag:list tag:ls tag:list team:ls org:ls profile:get stage:list stage:view stage:download trust:list hook:ls token:list"
# A word before the command: a workspace or recursive form, and yarn's npm.
GRANT_BEFORE="yarn:npm yarn:workspaces yarn:foreach pnpm:recursive pnpm:multi pnpm:m"
# The commands that handle a sign-in, and the screen's row for a write; any other write is one no row places.
GRANT_SIGNS="login logout adduser token signin"
GRANT_ROWS='publishes|publish stage push upload register
changes protection|access owner author team org ogr hook profile token trust
rewrites or deletes|unpublish yank'

_grant_in() { case " $2 " in *" $1 "*) return 0 ;; esac; return 1; }  # <word> <list>

# _grant_package <tool> <word>... -> GRANT_PLACE, the row of a command that writes to the registry, else empty, and
# _GRANT_CAT where the command holds none yet.
_grant_package() {
  local t="$1" v="" s="" bare="" pass="" writes="$GRANT_WRITES_NPM" w r; shift
  case "$t" in npm) pass="$GRANT_PASS_NPM" ;; gem) pass="$GRANT_PASS_GEM" ;; twine) pass=check ;; esac
  [ "$t" != cargo ] || writes="$GRANT_WRITES_CARGO"
  while [ $# -gt 0 ] && [ -z "$s" ]; do
    w="$1"; shift
    case "$w" in
      --prefix|-c|--cwd|--dir|--workspace|-w|--filter|-f|--manifest-path|-z|--config|--color|--registry)
        [ $# -eq 0 ] || shift ;;
      -*=*|+*) ;;
      -*) [ -n "$v" ] || bare=1 ;;
      *)
        if [ -n "$v" ]; then s="$w"
        elif [ "$t:$w" = yarn:workspace ]; then [ $# -eq 0 ] || shift
        elif ! _grant_in "$t:$w" "$GRANT_BEFORE"; then v="$w"
        fi ;;
    esac
  done
  [ -n "$v" ] || return 0
  # A bare option may have taken the first word as its value.
  if [ -n "$bare" ] && ! _grant_in "$v" "$writes" && _grant_in "$s" "$writes"; then v="$s"; s=""; fi
  ! _grant_in "$v" "$GRANT_SIGNS" || _GRANT_CAT="${_GRANT_CAT:-credentials}"
  if [ -n "$pass" ]; then ! _grant_in "$v" "$pass" || return 0
  else _grant_in "$v" "$writes" || return 0
  fi
  case "$t" in npm|pnpm|yarn) ! _grant_in "$v:$s" "$GRANT_READ_SUBS" || return 0 ;; esac
  GRANT_PLACE="leaves the machine"
  while IFS='|' read -r r w; do ! _grant_in "$v" "$w" || GRANT_PLACE="$r"; done <<< "$GRANT_ROWS"
  _GRANT_CAT="${_GRANT_CAT:-leaves-the-machine}"
}

# _grant_module <interpreter> <word>... -> _GRANT_WORDS, the words from the program -m (ruby: -S) names; else empty.
_grant_module() {
  local t="$1"; shift
  _GRANT_WORDS=""
  while [ $# -gt 0 ]; do
    case "$t:$1" in
      ruby:-S) shift; break ;;
      p*:-W|p*:-X) shift ;;
      p*:-c*) return 0 ;;
      p*:-m|p*:-[!-]*m) shift; break ;;
      p*:-[!-]*m?*) set -- "${1#*m}" "${@:2}"; break ;;
      *:-*) ;;
      *) return 0 ;;
    esac
    [ $# -eq 0 ] || shift
  done
  local IFS="$GIT_ARGV_US"
  _GRANT_WORDS="$*"
}

# _grant_gh_words <the words after gh> -> GRANT_GH_SUB, GRANT_GH_VERB, GRANT_GH_ARGS; -R may precede either word.
_grant_gh_words() {
  local _o
  GRANT_GH_SUB=""; GRANT_GH_VERB=""; GRANT_GH_ARGS=""
  while [ $# -gt 0 ]; do
    case "$1" in
      -r|-R|--repo) shift; [ $# -gt 0 ] && shift ;;
      -*) shift ;;
      *) break ;;
    esac
  done
  GRANT_GH_SUB="${1-}"; [ $# -eq 0 ] || shift
  while [ $# -gt 0 ]; do
    case "$1" in
      -R|--repo) shift; [ $# -gt 0 ] && shift ;;
      -*) shift ;;
      *) break ;;
    esac
  done
  GRANT_GH_VERB="${1-}"; [ $# -eq 0 ] || shift
  _o="$IFS"; IFS="$GIT_ARGV_US"; GRANT_GH_ARGS="$*"; IFS="$_o"
}

# grant_gh_call <segment-line> -> 0 with the GRANT_GH_ words when it runs gh; 1 else.
grant_gh_call() {
  local w
  GRANT_GH_SUB=""; GRANT_GH_VERB=""; GRANT_GH_ARGS=""
  _git_argv_skip "${1-}"
  [ -n "$GIT_ARGV_REST" ] || return 1
  w="${GIT_ARGV_REST%%"$GIT_ARGV_US"*}"
  cmd_word_fold "${w##*/}"
  [ "$CMD_WORD_FOLDED" = gh ] || return 1
  git_argv_split_on
  # shellcheck disable=SC2086
  set -- $GIT_ARGV_REST
  git_argv_split_off
  shift
  _grant_gh_words "$@"
}

# _grant_gh_reads <words after gh> -> 0 when the call only reads: the one list (gh 2.97.0) that passes unasked.
# Else it asks; reads of pr, issue, release, repo, api stay reserved.
_grant_gh_reads() {
  local m=""
  if [ "$GRANT_GH_SUB" = api ]; then
    while [ $# -gt 0 ]; do
      case "$1" in
        -X|--method) m="${2-}"; [ $# -lt 2 ] || shift ;;
        --method=*) m="${1#*=}" ;;
        -X?*) m="${1#-X}" ;;
        -f*|-F*|--field|--field=*|--raw-field|--raw-field=*|--input|--input=*) return 1 ;;
      esac
      shift
    done
    case "$m" in ''|get|head) return 0 ;; esac
    return 1
  fi
  case "$GRANT_GH_SUB:$GRANT_GH_VERB" in
    repo:autolink|repo:deploy-key|repo:gitignore|repo:license)
      case "${GRANT_GH_ARGS%%"$GIT_ARGV_US"*}" in list|view) return 0 ;; esac
      return 1 ;;
    :*|attestation:*|browse:*|co:*|completion:*|help:*|licenses:*|search:*|status:*) return 0 ;;
    agent-task:list|agent-task:view|alias:list|cache:list|codespace:list|codespace:logs|codespace:view) return 0 ;;
    config:get|config:list|discussion:list|discussion:view|extension:browse|extension:list|extension:search) return 0 ;;
    gist:clone|gist:list|gist:view|gpg-key:list|issue:list|issue:status|issue:view|label:list|org:list) return 0 ;;
    pr:checkout|pr:checks|pr:diff|pr:list|pr:status|pr:view|project:field-list|project:item-list|project:list|project:view) return 0 ;;
    release:download|release:list|release:verify|release:verify-asset|release:view) return 0 ;;
    repo:clone|repo:list|repo:read-dir|repo:read-file|repo:set-default|repo:view) return 0 ;;
    ruleset:check|ruleset:list|ruleset:view|run:download|run:list|run:view|run:watch|secret:list) return 0 ;;
    skill:list|skill:preview|skill:search|ssh-key:list|variable:get|variable:list|workflow:list|workflow:view) return 0 ;;
  esac
  return 1
}

# _grant_reserved_segment <segment-line> -> _GRANT_CAT, the category or empty; _GRANT_READS 1 for a host read;
# GRANT_PLACE for a tool's write, whatever the category. Entered and left with nocasematch off.
_GRANT_CAT=""; _GRANT_READS=""; GRANT_PLACE=""
_grant_reserved_segment() {
  local line="$1" w tool="" sub="" rest=""
  _GRANT_CAT=""; _GRANT_READS=""; GRANT_PLACE=""
  git_argv_parse "$line" && sub="$GIT_SUB"
  _git_argv_skip "$line"
  if [ -n "$GIT_ARGV_REST" ]; then
    w="${GIT_ARGV_REST%%"$GIT_ARGV_US"*}"; rest="${GIT_ARGV_REST#"$w"}"; rest="${rest#"$GIT_ARGV_US"}"
    cmd_word_fold "${w##*/}"; w="${CMD_WORD_FOLDED%%@*}"
    case "$w" in
      python*|pypy*|ruby)
        git_argv_split_on
        # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
        set -- $rest
        git_argv_split_off
        _grant_module "$w" "$@"
        w="${_GRANT_WORDS%%"$GIT_ARGV_US"*}"; rest="${_GRANT_WORDS#"$w"}"; rest="${rest#"$GIT_ARGV_US"}" ;;
    esac
    case "$w" in
      gh|npm|pnpm|yarn|cargo|gem|twine|security) tool="$w" ;;
      terraform|kubectl|vercel|aws|gcloud|az) tool=infra ;;
    esac
  fi
  git_argv_split_on
  # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
  set -- $line
  git_argv_split_off

  shopt -s nocasematch
  case "$sub" in
    push) _GRANT_CAT=leaves-the-machine ;;
    subtree) case "$GIT_ARGV_US$GIT_ARGS$GIT_ARGV_US" in *"${GIT_ARGV_US}push$GIT_ARGV_US"*) _GRANT_CAT=leaves-the-machine ;; esac ;;
  esac
  if [ -z "$_GRANT_CAT" ]; then
    for w in "$@"; do
      case "$w" in
        *.*) if _grant_is_credential "$w"; then _GRANT_CAT=credentials; break; fi ;;
      esac
    done
  fi
  # A tool is read beside a credential path too: the path names the category and hides no change.
  if [ -n "$tool" ]; then
    git_argv_split_on
    # shellcheck disable=SC2086
    set -- $rest
    git_argv_split_off
    case "$tool" in
      gh)
        _grant_gh_words "$@"
        case "$GRANT_GH_SUB" in
          auth) _GRANT_CAT="${_GRANT_CAT:-credentials}" ;;
          *) if _grant_gh_reads "$@"; then
               _GRANT_READS=1
               case "$GRANT_GH_SUB" in pr|issue|release|repo|api) _GRANT_CAT="${_GRANT_CAT:-leaves-the-machine}" ;; esac
             else
               GRANT_PLACE="leaves the machine"; _GRANT_CAT="${_GRANT_CAT:-leaves-the-machine}"
             fi ;;
        esac
        ;;
      security) _GRANT_CAT="${_GRANT_CAT:-credentials}" ;;
      infra)
        if [ -z "$_GRANT_CAT" ]; then
          _GRANT_CAT=production-infrastructure
          for w in "$@"; do
            case "$w" in
              billing|ce|budgets|consumption) _GRANT_CAT=billing; break ;;
            esac
          done
        fi
        ;;
      *) _grant_package "$tool" "$@" ;;
    esac
  fi
  shopt -u nocasematch
  return 0
}

# The screen: a text holding none of the table's words, unquoted, is answered unread.
_GRANT_SCREEN_RE='push|'"$_GRANT_CRED_SCREEN"'|-[A-Za-z]*mtwine|(^|[^[:alnum:]_.-])(gh|npm|pnpm|yarn|cargo|gem|twine|security|terraform|kubectl|vercel|aws|gcloud|az)([^[:alnum:]_.-]|$)'

# grant_reserved restores the caller's nocasematch on every return.
grant_reserved() {
  local nc=0
  shopt -q nocasematch && nc=1
  shopt -u nocasematch
  _grant_reserved "$@"
  shopt -u nocasematch
  [ "$nc" -eq 0 ] || shopt -s nocasematch
  return 0
}

grant_host_change() {
  local nc=0 rc=1
  shopt -q nocasematch && nc=1
  shopt -u nocasematch
  _grant_reserved_segment "${1-}"
  [ "$_GRANT_CAT" != leaves-the-machine ] || [ -n "$_GRANT_READS" ] || rc=0
  [ -z "$GRANT_PLACE" ] || rc=0
  [ "$nc" -eq 0 ] || shopt -s nocasematch
  return "$rc"
}

_grant_reserved() {
  local tool="${1-}" what="${2-}" text segs line
  [ -n "$what" ] || return 0
  if [ "$tool" != Bash ]; then
    shopt -s nocasematch
    _grant_is_credential "$what" && printf 'credentials\n'
    shopt -u nocasematch
    return 0
  fi
  text="$what"
  case "$text" in
    *\\"$GRANT_NL"*) text="${text//\\$GRANT_NL/}" ;;
  esac
  text="$(printf '%s' "$text" | tr -d "'\"\\\\\r")"
  shopt -s nocasematch
  if ! [[ "$text" =~ $_GRANT_SCREEN_RE ]]; then
    shopt -u nocasematch
    return 0
  fi
  shopt -u nocasematch
  # Every screened text is expanded: the shells whose text is read are git-argv.sh's one list.
  segs="$(git_argv_expand "$what" | grep -iE "$_GRANT_SCREEN_RE" || true)"
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    _grant_reserved_segment "$line"
    if [ -n "$_GRANT_CAT" ]; then
      printf '%s\n' "$_GRANT_CAT"
      return 0
    fi
  done <<< "$segs"
  return 0
}

grant_reserved_effects() {
  local home="${1-}" line kind p nc=0 hit=0
  shopt -q nocasematch && nc=1
  shopt -s nocasematch
  while IFS= read -r line; do
    kind="${line%%"$GRANT_TAB"*}"
    case "$kind" in
      W|D|R|RR) ;;
      *) continue ;;
    esac
    p="${line#*"$GRANT_TAB"}"
    case "$p" in
      "?$GRANT_TAB"*) p="${p#\?"$GRANT_TAB"}" ;;
    esac
    if _grant_is_credential "$p"; then hit=1; break; fi
    if [ "$kind" = RR ] && _grant_reaches_store "$p" "$home"; then hit=1; break; fi
  done <<< "${2-}"
  [ "$nc" -eq 1 ] || shopt -u nocasematch
  [ "$hit" -eq 0 ] || printf 'credentials\n'
  return 0
}

# _grant_resolve_set <path> -> _GRANT_RESOLVED, the real location, rc 0, or `?<TAB><path>`, rc 1.
# It moves by `cd -P`, so it runs only inside a subshell; the last directory read is cached.
_GRANT_RESOLVED=""
_GRANT_RC_DIR=""
_GRANT_RC_REAL=""
_grant_resolve_set() {
  local in="${1-}" cur tail="" hops=0 link real part out oldifs="$IFS" hadf=0
  _GRANT_RESOLVED="?$GRANT_TAB$in"
  case "$in" in
    *"$GRANT_NL"*|*"$GRANT_TAB"*) return 1 ;;
    /*) ;;
    *) return 1 ;;
  esac
  cur="$in"
  while :; do
    while [ "${#cur}" -gt 1 ] && [ "${cur%/}" != "$cur" ]; do cur="${cur%/}"; done
    if [ -d "$cur" ]; then
      if [ -n "$_GRANT_RC_DIR" ] && [ "$cur" = "$_GRANT_RC_DIR" ]; then
        real="$_GRANT_RC_REAL"
      else
        cd -P "$cur" 2>/dev/null || return 1
        real="$PWD"
        _GRANT_RC_DIR="$cur"
        _GRANT_RC_REAL="$real"
      fi
      break
    elif [ -L "$cur" ]; then
      hops=$((hops + 1))
      link="$(readlink "$cur" 2>/dev/null)" || link=""
      if [ "$hops" -gt 40 ] || [ -z "$link" ]; then return 1; fi
      case "$link" in
        /*) cur="$link" ;;
        *) cur="${cur%/*}/$link" ;;
      esac
    else
      tail="${cur##*/}${tail:+/$tail}"
      cur="${cur%/*}"
      [ -n "$cur" ] || cur=/
    fi
  done
  out="$real"
  [ "$out" = / ] && out=""
  case "$-" in *f*) hadf=1 ;; esac
  set -f
  IFS=/
  # shellcheck disable=SC2086  # deliberate split on / with globbing disabled
  set -- $tail
  IFS="$oldifs"
  [ "$hadf" -eq 1 ] || set +f
  for part in "$@"; do
    case "$part" in
      ""|.) ;;
      ..) return 1 ;;
      *) out="$out/$part" ;;
    esac
  done
  _GRANT_RESOLVED="${out:-/}"
  return 0
}

grant_resolve() (
  _grant_resolve_set "${1-}"
  rc=$?
  printf '%s\n' "$_GRANT_RESOLVED"
  exit "$rc"
)

grant_resolve_lines() (
  _GRANT_RC_DIR=""
  _GRANT_RC_REAL=""
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    kind="${line%%"$GRANT_TAB"*}"
    case "$kind" in
      W|D|R|RR)
        path="${line#*"$GRANT_TAB"}"
        if _grant_is_sink "$path"; then
          printf '%s\n' "$line"
        else
          _grant_resolve_set "$path"
          printf '%s\t%s\n' "$kind" "$_GRANT_RESOLVED"
        fi
        ;;
      *) printf '%s\n' "$line" ;;
    esac
  done <<< "${1-}"
  exit 0
)

# The words of hooks/permission-answer.sh's denials, and its one JSON:
#   grant_fail_words <key> [<arg>...]   sets GRANT_FAIL_REASON and GRANT_FAIL_MESSAGE
#   grant_unlogged_words <answers path> the same two, for an allow the log could not hold
#   grant_deny_words <deny-fix|deny-reserved> <fields>   sets GRANT_DENY_*; rc 2 otherwise
#   grant_answer_json <allow|deny> [<message>]   the decision object, else a fixed denial
grant_fail_words() {
  local what
  case "$1" in
    not-object)     what="could not read the question: the payload is not a JSON object" ;;
    no-tool)        what="could not read the question: it names no tool" ;;
    roster-symlink) what="the roster for this session is a symlink, which bionic refuses to follow" ;;
    roster-absent)  what="there is no roster for this session, so the asking agent $2 cannot be found" ;;
    roster-unread)  what="the roster for this session cannot be read, so the asking agent $2 cannot be found" ;;
    roster-no-row)  what="the roster has no row for the asking agent $2" ;;
    run-unreadable) what="the run this session is bound to cannot be read ($2)" ;;
    workspace-unread) what="the workspace record for this session could not be read (a symlink, a file that cannot be opened, or git could not be asked which trees are its linked worktrees)" ;;
    main-root)      what="the main root of the project, $2, does not resolve to a real location" ;;
    roots)          what="the grant could not be composed from the recorded roots (grant_roots rc $2)" ;;
    reader)         what="the command reader failed (cmd_effects rc $2)" ;;
    reserved)       what="the reserved table failed (grant_reserved rc $2)" ;;
    reserved-effects) what="the reserved table failed (grant_reserved_effects rc $2)" ;;
    decide)         what="the decision could not be made (grant_decide rc $2)" ;;
    no-verdict)     what="the decision printed no verdict" ;;
    stopped)        what="the hook stopped (exit $2) while $3" ;;
    *)              what="$*" ;;
  esac
  GRANT_FAIL_REASON="failure: $what"
  GRANT_FAIL_MESSAGE="bionic could not answer this permission question, so it is denied: $what. Tell the lead (the human, if you are the lead) what failed; /bionic:doctor checks the install."
}

grant_unlogged_words() {
  GRANT_FAIL_REASON="the answer could not be written to the answer log"
  GRANT_FAIL_MESSAGE="bionic: denied, because $GRANT_FAIL_REASON ($1). Report it to the lead; /bionic:doctor checks the install."
}

grant_deny_words() {
  local rest="$2"
  case "$1" in
    deny-fix)
      # The fix holds no TAB, so it is the last field.
      GRANT_DENY_REASON="${rest%"$GRANT_TAB"*}"
      GRANT_DENY_REASON="${GRANT_DENY_REASON//$GRANT_TAB/ }"
      GRANT_DENY_MESSAGE="bionic: $GRANT_DENY_REASON ${rest##*"$GRANT_TAB"}"
      ;;
    deny-reserved)
      GRANT_DENY_CATEGORY="${rest%%"$GRANT_TAB"*}"
      GRANT_DENY_REASON="${rest#*"$GRANT_TAB"}"
      GRANT_DENY_MESSAGE="bionic: $GRANT_DENY_REASON"
      ;;
    *) return 2 ;;
  esac
}

grant_answer_json() {
  local out fixed='{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"deny","message":"bionic: denied (the answer could not be built)"}}}'
  if [ "$1" = allow ]; then
    out="$(jq -cn '{hookSpecificOutput:{hookEventName:"PermissionRequest",decision:{behavior:"allow"}}}' 2>/dev/null)"
  else
    out="$(jq -cn --arg m "${2:-bionic: denied}" \
      '{hookSpecificOutput:{hookEventName:"PermissionRequest",decision:{behavior:"deny",message:$m}}}' 2>/dev/null)"
    [ -n "$out" ] || out="$fixed"
  fi
  [ -n "$out" ] || out="$fixed"
  printf '%s' "$out"
}
