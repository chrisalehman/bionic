#!/bin/bash
# payload/scripts/lib/acts.sh — the table of the commands that act, and its one lookup. What leaves this machine or
# loosens a protection the person set asks before it runs, by Claude Code's own prompt; the rest runs and says its
# undo. The lookup starts no program.
# Sourced, silent. Bash 3.2.
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac

# `<name> TAB <ask|lead|free> TAB <the prompt's words> TAB <the undo, - for a read> TAB <what an early yes never
# answers>`, the last as `<what>=<register keys>` joined by `;`, or `-`. A lead row runs unasked, by the lead alone.
ACTS_TABLE='git push	ask	push to the host	none from here: a push leaves this machine	a push=gate:* approve:push;a rewrite of history=gate:* approve:rewrite
git tag	ask	make or delete a tag	git tag -d <name>, while it is not pushed	a tag=gate:* approve:tag
gh pr create	ask	open a pull request on the host	gh pr close <number>, seen by everyone watching	-
gh pr merge	ask	merge a pull request on the host	none from here: the merge is on the host	a merge=hold:merge approve:merge
leaves the machine	ask	run a command that changes something on the host	none from here: the change is on the host	-
not read whole	ask	run a command bionic could not read whole, which names	none from here: what it runs was not read	-
session-poker.sh release	ask	approve the release, push the working branch to the host and open its pull request, and once the host has merged it, make the version'"'"'s tag at the merge and push it, of version	none from here: the push, the request and the tag are on the host	the release=approve:release
session-poker.sh correction	ask	correct the release entry, so release carries the changed lines with no new approval	none once published	-
session-poker.sh waive	ask	waive a failed review or criterion, so it counts as passed	none: no verb lifts a waiver	-
session-poker.sh approve raise	ask	raise a limit you set	none: no verb lowers it	-
session-poker.sh diagnose another-pass	ask	take another pass of the review loop past its cap	none: the pass stands	-
session-poker.sh check-from	ask	choose the commit the release checks start from	session-poker.sh check-from <another commit>	the judge'"'"'s move=approve:judge approve:check-from
session-poker.sh approve	lead	record an approval	session-poker.sh approve <name> --undo	a step card=approve:step* approve:plan
session-poker.sh put	lead	put a step for the person'"'"'s approval	leave the ask unanswered	-
session-poker.sh override	lead	record the person'"'"'s choice of a setting	session-poker.sh override <setting> --undo	-
session-poker.sh plan-amend	lead	open a change to the approved plan	leave the ask unanswered	a change to the plan=approve:amend
session-poker.sh amend	lead	add files to a live row'"'"'s contract	none: no verb takes a file off a row	-
session-poker.sh extend	lead	add time to a live row	session-poker.sh extend <name> '"'"'<why>'"'"' --to <the old time>	-
session-poker.sh task-add	lead	add, change or drop a row of the plan	session-poker.sh task-add <id> --drop --why '"'"'<why>'"'"'	-
session-poker.sh diagnose	lead	record a diagnosis call	none: a call stands as recorded	-
session-poker.sh answer	lead	answer an alert with a reason	none needed: the next change of its facts raises it again	-
session-poker.sh current	lead	record the step the run is at	session-poker.sh current <the step before>	-
session-poker.sh proof-add	lead	record a proof	a later proof of the same row	-
session-poker.sh release-check	lead	check the release and record what it found	none needed: it writes only its record	-
session-poker.sh finding-move	lead	move a finding	session-poker.sh finding-move <id> <its old place>	-
session-poker.sh share	lead	set this machine'"'"'s share of cores	session-poker.sh share <the old share>	-
session-poker.sh handoff	lead	write the handoff document	delete the file it names	-
session-poker.sh rule	lead	record a ruling for a writer	session-poker.sh rule <writer> with the new ruling	-
session-poker.sh rulings	free	list the rulings	-	-
session-poker.sh order	lead	put an order that stops new suites	session-poker.sh order lift	-
session-poker.sh reviews-part	lead	commit the reviews part of the release entry	git revert <the commit>	-
session-poker.sh decisions	lead	put, rule or list a decision	session-poker.sh decisions put <D> again	-
session-poker.sh asks	lead	close an open question with a reason	none needed: the question opens again at its next act	-
session-poker.sh bypass	lead	record an act done by hand	none: the record stands	-
session-poker.sh end	lead	end the run	session-poker.sh reopen	-
session-poker.sh reopen	lead	open the ended run again	session-poker.sh end	-
session-poker.sh instruct	lead	record an instruction	session-poker.sh instruct lift <I>	-
session-poker.sh standing	lead	open or lift an early yes	session-poker.sh standing lift <n>	-
session-poker.sh withdraw	lead	take a row out of the landing line	spawn-worktree.sh ready, from its writer	-
session-poker.sh adopt	free	adopt a running agent onto the roster	session-poker.sh adopt again	-
session-poker.sh sweep	free	delete dead sessions'"'"' state	none: the state is gone	-
session-poker.sh bind	free	bind this session to a run	session-poker.sh bind <the old plan>	-
session-poker.sh pr-facts	free	write the pull request'"'"'s facts	delete the file it names	-
session-poker.sh known-limits-part	free	commit the known-limits part of the release entry	git revert <the commit>	-
session-poker.sh brief	free	render a dispatch brief	delete the file it names	-
session-poker.sh start	free	record a row as started	none needed: a start is a record	-
session-poker.sh judge	free	read the judge	-	-
session-poker.sh release-approval	free	draw the release approval card	none needed: a new card replaces it	-
session-poker.sh record-check	free	check a record	-	-
session-poker.sh regression-run	free	read the follower'"'"'s state	-	-
session-poker.sh landing-report	free	print the landing report	-	-
session-poker.sh release-note	free	render the release note	delete the file it names	-
session-poker.sh promote	free	copy a durable record into the tracked home	delete the copy	-
session-poker.sh resume	free	engage, bind and adopt from a handoff	none needed: it binds as bind does	-
session-poker.sh sitrep	free	print the situation report	-	-
session-poker.sh stop-run	free	stop a detached run	start the run again	-
session-poker.sh tick	free	run the tick	none needed: it reads and asks only	-
session-poker.sh duty	free	print the duty last named	-	-
session-poker.sh interval	free	print the interval	-	-
close-out.sh run	free	close the run: tag the release the person approved, delete merged task branches, wipe .bionic/tmp and archive the run	a deleted task branch is merged, so one command each puts it back; git branch <name> <its commit>; a pushed tag is taken down only by the person; .bionic/tmp held nothing kept; the archive stands	-
close-out.sh check	free	check whether the run can close	-	-
close-out.sh closed-form	free	print the closed form	-	-
spawn-worktree.sh create	free	make a task tree and branch	spawn-worktree.sh remove <tree>	-
spawn-worktree.sh remove	free	remove a task tree, keeping its branch	git worktree add <tree> <branch>	-
spawn-worktree.sh mark	free	mark a tree	mark the tree again for the writer it had	-
spawn-worktree.sh land	free	land a row on the working branch	a row that reverts it	-
spawn-worktree.sh ready	free	queue a row'"'"'s landing	session-poker.sh withdraw <row>	-
spawn-worktree.sh check	free	check a row	-	-
spawn-worktree.sh help	free	print the usage	-	-'

ACTS_TAB=$'\t'
ACTS_FILES="session-poker.sh close-out.sh spawn-worktree.sh"

# acts_row <name> -> 0 with ACTS_KIND, ACTS_WORDS, ACTS_UNDO, ACTS_KEEPS; 1 no row.
acts_row() {
  local n k w u c
  ACTS_KIND=""; ACTS_WORDS=""; ACTS_UNDO=""; ACTS_KEEPS=""
  while IFS="$ACTS_TAB" read -r n k w u c; do
    [ "$n" = "${1:-}" ] || continue
    ACTS_KIND="$k"; ACTS_WORDS="$w"; ACTS_UNDO="$u"; ACTS_KEEPS="$c"
    return 0
  done <<< "$ACTS_TABLE"
  return 1
}

# acts_undo <row> [<placeholder>=<words>...] -> the row's undo on stdout, each placeholder filled by the words the caller read;
# 1 when the row has none. A clause (`; `-split) that begins with git or a command file is a command: one line, each value
# quoted for the shell (unless ACTS_QUOTED is set, the caller having quoted them) and a command file written as
# `bash <plugin root>/<its directory>/<file>`. It is written again, a line each, when a placeholder comes round again, so
# the close names every branch it deleted. Any other clause is words, said first, in one line.
acts_undo() {
  local c rest t seen k v a f isc words="" cmds="" got l
  acts_row "${1:-}" && [ "$ACTS_UNDO" != - ] && bionic_need roots.sh plugin_root || return 1
  shift
  rest="$ACTS_UNDO"
  while [ -n "$rest" ]; do
    c="${rest%%; *}"
    if [ "$c" = "$rest" ]; then rest=""; else rest="${rest#*; }"; fi
    case "$c" in git\ *|session-poker.sh*|close-out.sh*|spawn-worktree.sh*) isc=1 ;; *) isc="" ;; esac
    t="$c"; seen="|"; got=""
    for a in "$@"; do
      k="${a%%=*}"; v="${a#*=}"
      case "$c" in *"$k"*) ;; *) continue ;; esac
      case "$seen" in *"|$k|"*) got="$got$t"$'\n'; t="$c"; seen="|" ;; esac
      [ -z "$isc" ] || [ -n "${ACTS_QUOTED:-}" ] || v="$(printf '%q' "$v")"
      t=${t//"$k"/"$v"}
      seen="$seen$k|"
    done
    got="$got$t"$'\n'
    while IFS= read -r l; do
      [ -n "$l" ] || continue
      if [ -z "$isc" ]; then words="${words:+$words; }$l"; continue; fi
      f="${l%% *}"
      case "$f" in
        session-poker.sh) l="bash $(printf '%q' "$(plugin_root)/hooks/$f")${l#"$f"}" ;;
        close-out.sh|spawn-worktree.sh) l="bash $(printf '%q' "$(plugin_root)/scripts/$f")${l#"$f"}" ;;
      esac
      cmds="$cmds$l"$'\n'
    done <<< "$got"
  done
  [ -z "$words" ] || printf '%s\n' "$words"
  printf '%s' "$cmds"
}

# acts_names [ask|lead|free] -> each row's name, of that kind when named.
acts_names() {
  local n k w u c
  while IFS="$ACTS_TAB" read -r n k w u c; do
    [ -z "${1:-}" ] || [ "$k" = "$1" ] || continue
    printf '%s\n' "$n"
  done <<< "$ACTS_TABLE"
}

# acts_key <name> -> ACTS_KEY, the act's one question: act:git-push.
acts_key() {
  local k="${1// /-}"
  k="${k//.sh/}"
  ACTS_KEY="act:${k//[!A-Za-z0-9._-]/-}"
}

# acts_never_covered -> `<what>|<key globs>` a line: what an early yes never answers.
acts_never_covered() {
  local n k w u c e
  while IFS="$ACTS_TAB" read -r n k w u c; do
    [ "$c" != - ] && [ -n "$c" ] || continue
    while [ -n "$c" ]; do
      e="${c%%;*}"
      [ "$e" = "$c" ] && c="" || c="${c#*;}"
      printf '%s|%s\n' "${e%%=*}" "${e#*=}"
    done
  done <<< "$ACTS_TABLE"
}

ACTS_HOST_RE='(^|[^[:alnum:]_.-])(gh|npm|pnpm|yarn|cargo|gem|twine|security|terraform|kubectl|vercel|aws|gcloud|az)([^[:alnum:]_.-]|$)'
ACTS_GIT_RE='(^|[^[:alnum:]_.-])git([^[:alnum:]_.-]|$)'

# How each interpreter's language launches a command: a program holding none runs no act.
ACTS_LAUNCH='python	subprocess|os\.(system|popen|exec|spawn)|pty\.spawn|commands\.
js	child_process|execSync|spawnSync|Deno\.(run|Command)|Bun\.spawn|Bun\.\$
perl	(^|[^[:alnum:]_])(system|exec|qx)([^[:alnum:]_]|$)|open[^;]*\|
ruby	(^|[^[:alnum:]_])(system|exec|spawn)([^[:alnum:]_]|$)|`|%x|Open3|IO\.popen
php	(^|[^[:alnum:]_])(system|exec|passthru|shell_exec|popen|proc_open)([^[:alnum:]_]|$)|`
osascript	do shell script
lua	os\.execute|io\.popen
rscript	system|shell
tclsh	exec|open[^;]*\|
awk	system[[:space:]]*\(|\|&?[[:space:]]*(getline|[;}]|$)
sed	(^|[[:space:];{}0-9$/])e([[:space:];}]|$)|(^|[[:space:];{}0-9$])s/[^/]*/[^/]*/[gpIiMmw0-9]*e
vim	!|system[[:space:]]*\('

# acts_screen <text> -> 0 maybe an asking act, 1 none: its words in any case, read again with quotes, backslashes and
# line breaks split out, or a word that runs what a pipe or substitution feeds it; a substitution would be quadratic on
# a 200 KB command.
acts_screen() { _acts_screened "${1:-}"; }

# acts_seen <text> -> 0 with ACTS_SEEN, a listed word the text names; push and tag only beside git.
ACTS_SEEN=""
acts_seen() { ACTS_SEEN=""; _acts_screened "${1:-}" seen && ACTS_SEEN="$_ACTS_WORD"; }

_ACTS_WORD=""
_acts_screened() {  # <text> [seen]
  local nc=0 nf=0 rc=1 t="$1" o="$IFS" f="${2:-}"
  shopt -q nocasematch && nc=1
  shopt -s nocasematch
  _acts_listed "$t" "${2:-}" && rc=0
  [ "$rc$f" != 1 ] || case "$t" in *[\|\`\(\;\&\}]*) bionic_need git-argv.sh git_argv_expand && [[ $t =~ $GIT_ARGV_FEEDS_RE ]] && rc=0 ;; esac
  if [ "$rc" = 1 ]; then
    case "$t" in
      *[\\\'\"]*)
        case "$-" in *f*) nf=1 ;; esac
        set -f; IFS=$'\\\'"\n'
        # shellcheck disable=SC2086  # deliberate split on the quoting characters with globbing disabled
        set -- $t
        IFS=""; t="$*"; IFS="$o"
        [ "$nf" = 1 ] || set +f
        _acts_listed "$t" "$f" && rc=0 ;;
    esac
  fi
  [ "$nc" = 1 ] || shopt -u nocasematch
  return "$rc"
}
_acts_listed() {  # <text> [seen] -> 0 with _ACTS_WORD; with seen, push and tag count only beside git
  _ACTS_WORD=""
  case "$1" in
    *session-poker*) _ACTS_WORD=session-poker.sh ;;
    *close-out*) _ACTS_WORD=close-out.sh ;;
    *spawn-worktree*) _ACTS_WORD=spawn-worktree.sh ;;
    *)
      if [[ "$1" =~ $ACTS_HOST_RE ]]; then _ACTS_WORD="${BASH_REMATCH[2]}"
      elif [ -n "$2" ] && ! [[ "$1" =~ $ACTS_GIT_RE ]]; then return 1
      else case "$1" in *push*) _ACTS_WORD=push ;; *tag*) _ACTS_WORD=tag ;; *) return 1 ;; esac
      fi ;;
  esac
}

# acts_call <segment-line> -> 0 with ACTS_SCRIPT, ACTS_VERB, ACTS_ARGS (US-joined) for a bionic command file, its
# runner and options off, its name case-folded; close-out.sh's plan comes before its verb.
acts_call() {
  local _o _s
  ACTS_SCRIPT=""; ACTS_VERB=""; ACTS_ARGS=""
  bionic_need git-argv.sh git_argv_expand || return 1
  _git_argv_skip "${1:-}"
  git_argv_words || return 1
  set -- "${GIT_ARGV_WORDS[@]}"
  cmd_word_fold "${1##*/}"
  case "$GIT_ARGV_SHELLS. source " in
    *" ${CMD_WORD_FOLDED%%[0-9]*} "*)
      shift
      while [ $# -gt 0 ]; do
        case "$1" in -*) shift ;; *) break ;; esac
      done
      [ $# -gt 0 ] || return 1 ;;
  esac
  cmd_word_fold "${1##*/}"; _s="$CMD_WORD_FOLDED"
  case " $ACTS_FILES " in *" $_s "*) ;; *) return 1 ;; esac
  shift
  [ "$_s" != close-out.sh ] || [ $# -eq 0 ] || shift
  ACTS_SCRIPT="$_s"; ACTS_VERB="${1:-}"
  [ $# -eq 0 ] || shift
  _o="$IFS"; IFS="$GIT_ARGV_US"; ACTS_ARGS="$*"; IFS="$_o"
  return 0
}

# _acts_bionic: the row of an acts_call, `<verb> <sub>` before `<verb>`; no row sets ACTS_UNKNOWN, `<file> <verb>`.
_acts_bionic() {
  local sub="${ACTS_ARGS%%"$GIT_ARGV_US"*}"
  _ACTS_NAME=""; _ACTS_OBJECT=""
  [ -n "$ACTS_VERB" ] || return 1
  case "$ACTS_VERB" in -h|--help) ACTS_VERB=help ;; esac
  if [ -n "$sub" ] && acts_row "$ACTS_SCRIPT $ACTS_VERB $sub"; then
    _ACTS_NAME="$ACTS_SCRIPT $ACTS_VERB $sub"
    sub="${ACTS_ARGS#"$sub"}"; sub="${sub#"$GIT_ARGV_US"}"
  elif acts_row "$ACTS_SCRIPT $ACTS_VERB"; then
    _ACTS_NAME="$ACTS_SCRIPT $ACTS_VERB"; sub="$ACTS_ARGS"
  else
    ACTS_UNKNOWN="${ACTS_UNKNOWN:-$ACTS_SCRIPT $ACTS_VERB}"
    return 1
  fi
  [ "$ACTS_KIND" = ask ] || return 1
  sub="${sub:0:300}"; _ACTS_OBJECT="${sub//"$GIT_ARGV_US"/ }"
  case "$_ACTS_NAME" in
    *check-from) [ -n "$_ACTS_OBJECT" ] || _ACTS_OBJECT="the working head" ;;
    *" release") [ -z "$_ACTS_OBJECT" ] || _ACTS_OBJECT="$_ACTS_OBJECT, its tag v${_ACTS_OBJECT#v}" ;;
  esac
  return 0
}

# _acts_take <short> <long> <args…> -> _ACTS_V, the option's value in any spelling, or empty.
_acts_take() {
  local s="$1" l="$2"; shift 2
  _ACTS_V=""
  while [ $# -gt 0 ]; do
    case "$1" in
      "$s"|"$l") _ACTS_V="${2:-}"; [ $# -lt 2 ] || shift ;;
      "$l"=*) _ACTS_V="${1#*=}" ;;
      "$s"?*) [ -z "$s" ] || _ACTS_V="${1#"$s"}" ;;
    esac
    shift
  done
}

# acts_lead -> 0 when the last acts_call's row is an ask or a lead row.
acts_lead() {
  _acts_bionic
  case "$ACTS_KIND" in ask|lead) return 0 ;; esac
  return 1
}

# _acts_git <segment-line>: a push or a tag change, 0; a dry run or a listing, 2; 1 else.
_acts_git() {
  local a remote="" refs="" w here="${ACTS_BRANCH:-}"
  _ACTS_NAME=""; _ACTS_OBJECT=""
  git_argv_parse "$1" || return 1
  case "$GIT_SUB" in
    push)
      case "$GIT_ARGV_US$GIT_ARGS$GIT_ARGV_US" in
        *"$GIT_ARGV_US-n$GIT_ARGV_US"*|*"$GIT_ARGV_US--dry-run$GIT_ARGV_US"*) return 2 ;;
      esac
      git_push_targets
      remote="${GIT_DESTS%%"$GIT_ARGV_US"*}"
      case "$GIT_DESTS" in *"$GIT_ARGV_US"*) refs="${GIT_DESTS#*"$GIT_ARGV_US"}"; refs="${refs:0:300}"; refs="${refs//"$GIT_ARGV_US"/, }" ;; esac
      [ -n "$here" ] && w="the current branch, $here," || w="the current branch"
      _ACTS_NAME="git push"
      _ACTS_OBJECT="${refs:-$w} to ${remote:-its upstream}" ;;
    tag)
      git_argv_split_on
      # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
      set -- $GIT_ARGS
      git_argv_split_off
      [ $# -gt 0 ] || return 2
      for a in "$@"; do
        case "$a" in
          -l|--list|-n*|--contains*|--no-contains*|--merged*|--no-merged*|--points-at*|-v|--verify|--sort*|--format*|--column*|-i|--ignore-case) return 2 ;;
          -d|--delete) w="delete" ;;
          -*) ;;
          *) refs="${refs:+$refs }$a" ;;
        esac
      done
      _ACTS_NAME="git tag"
      _ACTS_OBJECT="${w:+delete }${refs:-a tag}" ;;
    *) return 1 ;;
  esac
  return 0
}

# _acts_gh <segment-line>: gh pr create and merge, by lib/grant.sh's reader of a gh call.
_acts_gh() {
  local a n="" b h t m=""
  _ACTS_NAME=""; _ACTS_OBJECT=""
  bionic_need grant.sh grant_gh_call && grant_gh_call "$1" || return 1
  [ "$GRANT_GH_SUB" = pr ] || return 1
  git_argv_split_on
  # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
  set -- $GRANT_GH_ARGS
  git_argv_split_off
  case "$GRANT_GH_VERB" in
    create)
      _acts_take -B --base "$@"; b="$_ACTS_V"
      _acts_take -H --head "$@"; h="$_ACTS_V"
      _acts_take -t --title "$@"; t="$_ACTS_V"
      _ACTS_NAME="gh pr create"
      _ACTS_OBJECT="from ${h:-${ACTS_BRANCH:-the current branch}} into ${b:-the default branch}${t:+, titled \"$t\"}" ;;
    merge)
      for a in "$@"; do
        case "$a" in
          -s|--squash) m=", squashed" ;; -r|--rebase) m=", rebased" ;;
          -d|--delete-branch) m="$m, its branch deleted" ;;
          --auto) m="$m, once its checks pass" ;;
          -*) ;;
          *) [ -n "$n" ] || n="$a" ;;
        esac
      done
      _ACTS_NAME="gh pr merge"
      [ -n "$n" ] && n="pull request $n" || n="the pull request of ${ACTS_BRANCH:-the current branch}"
      _ACTS_OBJECT="$n$m" ;;
    *) return 1 ;;
  esac
  return 0
}

# _acts_host <segment-line>: another host change, by lib/grant.sh.
_acts_host() {
  _ACTS_NAME=""; _ACTS_OBJECT=""
  bionic_need grant.sh grant_host_change && grant_host_change "$1" || return 1
  _git_argv_skip "$1"
  _ACTS_NAME="leaves the machine"; _ACTS_OBJECT="${GIT_ARGV_REST:0:300}"; _ACTS_OBJECT="${_ACTS_OBJECT//"$GIT_ARGV_US"/ }"
}

# _acts_unread <segment-line>: 0 for text the reader marked unread, a program word or git subcommand an expansion
# makes, or a git alias defined here, when acts_seen sees a word in it (else in the command); always, for a program fed
# output it cannot know.
_acts_unread() {
  local w t f u="$GIT_ARGV_US"
  _ACTS_NAME=""; _ACTS_OBJECT=""
  case "$1" in
    "$GIT_ARGV_RS"*)
      w="${1%%"$u"*}"; w="${w#?}"; t="${1#*"$u"}"; f="${t#*"$u"}"; [ "$f" != "$t" ] || f=""; t="${t%%"$u"*}"
      case "$t" in
        "$GIT_ARGV_RS"*) f="$t" ;;
        *) _acts_launch "$w" "$t" || return 1; ! acts_seen "$t" || f="$u" ;;
      esac
      # A launching text asks on its own words, or on what it is fed when that is unknown output or names a word.
      case "$f" in "$u") ;; "$GIT_ARGV_RS"*) u="${f#?}"; ACTS_SEEN="$w fed by ${u:-its input}" ;; *) acts_seen "$f" || return 1 ;; esac ;;
    *)
      _git_argv_skip "$1"
      w="${GIT_ARGV_REST%%"$u"*}"; ACTS_SEEN=""
      case "${w##*/}" in
        *[\$\`]*)
          # A lone "$@" runs its caller's words.
          case "$GIT_ARGV_REST" in '$@'|'$*'|'$'[1-9]|'${'[@*1-9]'}') return 1 ;; esac
          _acts_screened "$_ACTS_CMD" || return 1; ACTS_SEEN="$_ACTS_WORD" ;;
        git)
          if git_argv_parse "$1"; then
            case "$GIT_SUB" in
              *[\$\`]*) ;;
              config) case "$u$GIT_ARGS" in *"${u}alias."*) ;; *) return 1 ;; esac ;;
              *) case "$u$GIT_ARGV_REST$u" in *"$u-c${u}alias."*|*"$u-calias."*|*"$u--config-env${u}alias."*) ;; *) return 1 ;; esac ;;
            esac
          else return 1
          fi ;;
        *) return 1 ;;
      esac
      [ -n "$ACTS_SEEN" ] || acts_seen "$_ACTS_CMD" || return 1 ;;
  esac
  _ACTS_NAME="not read whole"; _ACTS_OBJECT="$ACTS_SEEN"
}

# _acts_val <word> -> _ACTS_V, the value of a word `$NAME` the command assigns once a plain value, known to run: in
# the run of plain assignments and changes of folder (which set no variable), each ended by `;` or a new line, that
# opens the command, its words with no expansion; the name never bare, as unset and read give it. 1 none.
_acts_val() {
  local n v q="'" w re
  case "$1" in '$'[A-Za-z_]*|'${'[A-Za-z_]*'}') ;; *) return 1 ;; esac
  n="${1#\$}"; n="${n#\{}"; n="${n%\}}"
  case "$n" in *[!A-Za-z0-9_]*) return 1 ;; esac
  case "$_ACTS_CMD" in *"$n="*"$n="*) return 1 ;; esac
  re="(^|[[:space:];&|(])$n([[:space:];&|)]|\$)"; [[ $_ACTS_CMD =~ $re ]] && return 1
  w="($q[^$q]*$q|[^][:space:];&|()<>$q\"\`\$\\\\~*?])"
  re="^([[:space:]]*([A-Za-z_][A-Za-z0-9_]*=$w*|cd([[:blank:]]+$w+)*)[[:blank:]]*(;|"$'\n'"))+"
  [[ $_ACTS_CMD =~ $re ]] || return 1
  re="(^|[[:space:];])$n="; [[ ${BASH_REMATCH[0]} =~ $re ]] || return 1
  re="(^|[^A-Za-z0-9_])$n=([^[:space:];&|)]*)"
  [[ "$_ACTS_CMD" =~ $re ]] || return 1
  v="${BASH_REMATCH[2]}"
  case "$v" in ''|*[\$\`]*) return 1 ;; [\'\"]*) [ "${#v}" -gt 1 ] && [ "${v%"${v:0:1}"}" != "$v" ] || return 1 ;; esac
  v="${v//[\'\"]/}"
  # The shell may split a value on any character: one naming a listed word is not read as it.
  ! acts_screen "$v" || return 1
  _ACTS_V="$v"
}

# _acts_var <segment-line> -> _ACTS_VARS, the line with each word's value in its place; _ACTS_LATER, 1 when a word
# after its program word took one. Only a line of the command's own: a text it hands a shell knows none of its values.
_ACTS_VARS=""; _ACTS_LATER=""
_acts_var() {
  local w c b="" i=0 l="" t=$'\n'
  _ACTS_VARS="$1"
  _git_argv_skip "$1"; git_argv_words; c=${#GIT_ARGV_WORDS[@]}
  GIT_ARGV_REST="$1"; git_argv_words; c=$((${#GIT_ARGV_WORDS[@]} - c))
  for w in "${GIT_ARGV_WORDS[@]}"; do
    _acts_val "$w" || _ACTS_V="$w"; [ "$_ACTS_V" = "$w" ] || [ "$i" = "$c" ] || l=1
    b="$b$GIT_ARGV_US$_ACTS_V"; i=$((i + 1))
  done
  [ "${b#?}" != "$1" ] || return 0
  case "$t$segs$t" in *"$t$1$t"*"$1$t"*) return 0 ;; esac
  case "$t$(git_argv_segments "$_ACTS_CMD")$t" in *"$t$1$t"*) _ACTS_VARS="${b#?}"; _ACTS_LATER="$l" ;; esac
}

# _acts_fed -> _ACTS_FED, what the command feeds acts_ask's line, RS-led, from its expansion with feeds kept.
_ACTS_FED=""
_acts_fed() {
  [ -n "${_ACTS_FEDS[0]-}" ] || IFS=$'\n' read -r -d '' -a _ACTS_FEDS <<< "$(_git_argv_expand_at "$_ACTS_CMD" 0 k)"
  _ACTS_FED="${_ACTS_FEDS[_ACTS_LN-1]-}"; _ACTS_FED="${_ACTS_FED#"${_ACTS_FED%%"$GIT_ARGV_RS"*}"}"
}

# _acts_seg <segment line, fed part kept> -> 0 when a line of its expansion asks, each read as acts_ask reads its own.
_acts_seg() {
  local l r=1 _ACTS_LN=0 _ACTS_FEDS=()
  IFS=$'\n' read -r -d '' -a _ACTS_FEDS <<< "$(_git_argv_expand_at "" 0 k "$1")"
  while IFS= read -r l; do
    _ACTS_LN=$((_ACTS_LN + 1))
    ! _acts_arms "$l" || { _acts_add; r=0; }
  done <<< "$(_git_argv_expand_at "" 0 "" "$1")"
  return "$r"
}

# _acts_launch <program> <text> -> 1 when an interpreter's program holds no launch of its language.
_acts_launch() {
  local l="$1" re k t="$2"
  ! git_argv_lang "$1" || l="$GIT_ARGV_LANG"
  # An awk string is no pipe.
  [ "$l" != awk ] || while [[ "$t" =~ \"[^\"]*\" ]]; do t="${t/"${BASH_REMATCH[0]}"/}"; done
  while IFS="$ACTS_TAB" read -r k re; do [ "$k" != "$l" ] || { [[ "$t" =~ $re ]]; return; }; done <<< "$ACTS_LAUNCH"
}

# _acts_arms <line> [t|1] -> 0 with _ACTS_NAME when its act asks; t reads no unread text, 1 no tail.
_acts_arms() {
  local g
  if acts_call "$1"; then [ -z "${2:-}" ] || local ACTS_UNKNOWN; _acts_bionic; return; fi
  _acts_git "$1"; g=$?
  [ "$g" != 2 ] || return 1
  [ "$g" = 0 ] || _acts_gh "$1" || _acts_host "$1" || { [ -z "${2:-}" ] && _acts_unread "$1"; } ||
    { [ "${2:-}" != 1 ] && _acts_again "$1"; }
}

# _acts_again <line> -> 0 when a word given a program not of ACTS_DATA starts an act: a tail that can act, or text.
ACTS_DATA=" grep egrep fgrep rg for printf echo gh "
ACTS_GIT_DATA=" commit log show diff grep blame add status "
_acts_again() {
  local w t x="" o="$IFS" n=-1 p f
  case "$1" in "$GIT_ARGV_RS"*) return 1 ;; esac
  ! git_argv_inner "$1" || x="$GIT_ARGV_INNER"
  _git_argv_skip "$1"
  git_argv_words && ! git_argv_lang "${GIT_ARGV_WORDS[0]}" || return 1
  p=${#GIT_ARGV_WORDS[@]}
  case "$ACTS_DATA" in *" $CMD_WORD_FOLDED "*) return 1 ;; esac
  if [ "$CMD_WORD_FOLDED" = git ] && git_argv_parse "$1" && case "$ACTS_GIT_DATA" in *" $GIT_SUB "*) ;; *) false ;; esac &&
    case "$GIT_SUB $GIT_ARGS" in "grep "*-O*|"grep "*--open-files-in-pager*) false ;; esac; then
    GIT_ARGV_REST="$GIT_ARGS"; git_argv_words; n=${#GIT_ARGV_WORDS[@]}
  fi
  GIT_ARGV_REST="$1"; git_argv_words
  set -- "${GIT_ARGV_WORDS[@]}"
  p=$(($# - p))
  [ "$n" -lt 0 ] || set -- "${@:1:$(($# - n - 1))}"
  acts_screen "$*" || [[ $* =~ $GIT_ARGV_RUNS_RE ]] || return 1
  while [ $# -gt 0 ]; do
    cmd_word_fold "${1##*/}"; w="$CMD_WORD_FOLDED"
    if [ $((p -= 1)) -lt -1 ] && { [ "$w" = git ] || [[ "$w" =~ $ACTS_HOST_RE ]] || git_argv_lang "$w" ||
      case " $ACTS_FILES$GIT_ARGV_SHELLS"$'\n'"$GIT_ARGV_FEEDERS" in *" ${w%%[0-9]*} "*|*$'\n'"$w"$'\t'*) ;; *) false ;; esac; }; then
      IFS="$GIT_ARGV_US"; t="$*"; IFS="$o"
      # Read as the expander reads a segment, with acts_ask's line's feed; a shell fed nothing (`which bash`) is not run.
      _acts_fed; f="$_ACTS_FED"
      git_argv_inner "$t$f"
      case $?$f${GIT_ARGV_INNER#*"$GIT_ARGV_US"} in
        0*) ! _acts_text "$GIT_ARGV_INNER" "" || return 0 ;;
        "2$GIT_ARGV_RS") ;;
        2*) ! _acts_unread "$GIT_ARGV_RS$GIT_ARGV_INNER" || return 0 ;;
      esac
      _acts_arms "$t" t; return
    fi
    case "$1" in "$x") ;; *[[:space:]\;\&\|]*) for t in "$1" "${1#*=}" "${1#-?}"; do ! _acts_text "$t" || return 0; done ;; esac
    shift
  done
  return 1
}

# _acts_text <text> [<arms>, else 1]: its lines read as acts_ask reads its own.
_acts_text() {
  local l _ACTS_CMD="${1//$'\035'/$'\n'}" _ACTS_LN=0 _ACTS_FEDS=()
  acts_seen "$1" || return 1
  while IFS= read -r l; do
    [ -n "$l" ] && _ACTS_LN=$((_ACTS_LN + 1)) && _acts_arms "$l" "${2-1}" && return 0
  done <<< "$(git_argv_expand "$_ACTS_CMD")"
  return 1
}

# acts_ask <command> [<segments>] -> 0 with ACTS_ASKS (`<name> TAB <object>` lines) and ACTS_SAY, the prompt; 1 none.
# ACTS_UNKNOWN is the first `<file> <verb>` of a call whose verb has no row, whatever else asks.
_ACTS_CMD=""
acts_ask() {
  local line segs="${2-}" say="" have=" "
  ACTS_ASKS=""; ACTS_SAY=""; ACTS_UNKNOWN=""; _ACTS_CMD="${1:-}"; _ACTS_LN=0; _ACTS_FEDS=()
  acts_screen "${1:-}" && bionic_need git-argv.sh git_argv_expand || return 1
  [ $# -ge 2 ] || segs="$(git_argv_expand "${1:-}")"
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    _ACTS_LN=$((_ACTS_LN + 1))
    _ACTS_VARS="$line"; case "$line" in "$GIT_ARGV_RS"*) ;; '$'*|*"$GIT_ARGV_US"'$'*) _acts_var "$line" ;; esac
    # A line given values is read as typed with them, fed what the line is fed; a later word's value only adds an ask.
    [ "$_ACTS_VARS" = "$line" ] || { _acts_fed; ! _acts_seg "$_ACTS_VARS$_ACTS_FED" || continue; [ -n "$_ACTS_LATER" ] || continue; }
    ! _acts_arms "$line" || _acts_add
  done <<< "$segs"
  [ -n "$ACTS_ASKS" ] || return 1
  ACTS_SAY="bionic asks before this command runs: $say. Yes runs it once; No leaves it not run."
  return 0
}

# _acts_add: acts_ask's record of the act _acts_arms found, in its ACTS_ASKS, say and have, once per act and object.
_acts_add() {
  acts_row "$_ACTS_NAME"
  _ACTS_OBJECT="${_ACTS_OBJECT:0:300}"; _ACTS_OBJECT="${_ACTS_OBJECT//$'\035'/ }"
  case "$have" in *" $_ACTS_NAME|$_ACTS_OBJECT "*) return 0 ;; esac
  have="$have$_ACTS_NAME|$_ACTS_OBJECT "
  ACTS_ASKS="${ACTS_ASKS:+$ACTS_ASKS
}$_ACTS_NAME$ACTS_TAB$_ACTS_OBJECT"
  say="${say:+$say; then }$ACTS_WORDS${_ACTS_OBJECT:+: $_ACTS_OBJECT}"
}

# An ask's question is open only while its asker is at the prompt: the hook after a call that ran closes it, and,
# since no hook hears a No or a failed run, so does the asker's next call. asked-<sid>.state holds
# `<asker> TAB <tool_use_id> TAB <key>` for each open one.
_acts_asked_file() { _ACTS_AF="$OWED_ROOT/.bionic/tmp/asked-$OWED_SID.state"; [ -d "${_ACTS_AF%/*}" ] && [ ! -L "$_ACTS_AF" ]; }
# acts_asked_open -> 0 when the session holds an open ask; reads one file's size, nothing more.
acts_asked_open() { _acts_asked_file && [ -s "$_ACTS_AF" ]; }

# acts_record_asked <tool_use_id> <asker> <command>: for OWED_ROOT and OWED_SID; rc 1 when nothing was written.
acts_record_asked() {
  local use="${1:-}" by="${2:-lead}" cmd="${3:-}" name obj sum rc=0
  [ -n "$ACTS_ASKS" ] && bionic_need owed.sh owed_open && bionic_need log.sh log_append && _owed_at || return 1
  cmd="$(_owed_clean "${cmd:0:300}")"; by="$(_owed_clean "$by")"
  sum="$(printf '%s' "$cmd" | cksum 2>/dev/null)"; sum="${sum%% *}"
  while IFS="$ACTS_TAB" read -r name obj; do
    [ -n "$name" ] || continue
    acts_key "$name"; acts_row "$name" || :
    RUN_LOG="$_OWED_F" log_append asked "key=$ACTS_KEY" "act=$name" "object=$(_owed_clean "$obj")" "use=${use:--}" \
      "by=$by" "command=$cmd" >/dev/null 2>&1 || rc=1
    owed_open --answers - "$ACTS_KEY" "$ACTS_WORDS${obj:+: $obj}" \
      "asked by Claude Code's prompt and not yet run: $cmd" "$sum" >/dev/null 2>&1 || rc=1
    _acts_asked_file && printf '%s\t%s\t%s\n' "$by" "${use:--}" "$ACTS_KEY" >> "$_ACTS_AF" 2>/dev/null || rc=1
  done <<< "$ACTS_ASKS"
  return "$rc"
}

# acts_record_past <asker> <tool_use_id kept open, or empty> <reply>: closes each other question the asker opened.
acts_record_past() {
  local a u k keep="" close=""
  acts_asked_open || return 0
  while IFS="$ACTS_TAB" read -r a u k; do
    [ -n "$k" ] || continue
    if [ "$a" = "${1:-lead}" ] && [ "$u" != "${2:-}" ]; then close="$close $k"; else keep="$keep$a$ACTS_TAB$u$ACTS_TAB$k"$'\n'; fi
  done < "$_ACTS_AF"
  [ -n "$close" ] || return 0
  bionic_need owed.sh owed_close || return 1
  for k in $close; do owed_close "$k" "${3:-answered}" >/dev/null 2>&1; done
  printf '%s' "$keep" > "$_ACTS_AF"
}
