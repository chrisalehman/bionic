#!/bin/bash
# payload/scripts/lib/acts.sh — the table of the commands that act, and its one lookup. An act the person
# could not undo asks before it runs, by Claude Code's own prompt; the rest runs and says its undo. Only a push starts a
# program: git tells a branch from a tag.
# Sourced, silent. Bash 3.2.
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac

# `<name> TAB <face> TAB <the undo, or -> TAB <what an early yes never answers> [TAB <question>]`, the fourth as
# `<what>=<register keys>` joined by `;`, or `-`. A row with a question asks. A lead row is the lead's alone.
ACTS_TABLE='gh pr merge	permanent	-	a merge=hold:merge approve:merge	Merge this pull request?
pushes to the integration branch	permanent	-	a push=gate:* approve:push	Push straight to the integration branch?
rewrites or deletes	permanent	-	a rewrite of history=gate:* approve:rewrite	Rewrite or delete this on the code host, with no way back?
leaves the machine	permanent	-	-	Run this? It changes something on the code host.
session-poker.sh approve raise live-spend	paid	-	-	Raise what this run may spend, in dollars?
session-poker.sh decisions rule release-over	public	none: no verb lifts a waiver	-	Release over these bad results?
session-poker.sh decisions rule finding	protection	session-poker.sh decisions put <D> again	-	Record this as your call?
session-poker.sh finding-move --starter person	protection	session-poker.sh finding-move <id> <its old place>	-	Record this as your call?
pushes a tag	public	-	a tag=gate:* approve:tag	Put this tag on the code host, where everyone sees it?
publishes	public	-	-	Publish this release or package?
changes protection	protection	-	-	Change who can see or reach this on the code host, or its secrets or settings?
changes the screen	protection	-	-	Change when this screen asks?
session-poker.sh standing permit	protection	session-poker.sh standing lift <n>	-	Give this permission?
git push	lead	-	-
git tag	lead	-	-
gh pr	lead	-	-
gh issue	lead	-	-
session-poker.sh release	lead	none from here: the push, the request and the tag are on the host	the release=approve:release
session-poker.sh correction	lead	none once published	-
session-poker.sh waive	lead	none: no verb lifts a waiver	-
session-poker.sh approve raise	lead	none: no verb lowers it	-
session-poker.sh check-from	lead	session-poker.sh check-from <another commit>	the judge'"'"'s move=approve:judge approve:check-from
session-poker.sh approve	lead	session-poker.sh approve <name> --undo	a step card=approve:step* approve:plan
session-poker.sh put	lead	leave the ask unanswered	-
session-poker.sh override	lead	session-poker.sh override <setting> --undo	-
session-poker.sh plan-amend	lead	leave the ask unanswered	a change to the plan=approve:amend
session-poker.sh amend	lead	none: no verb takes a file off a row	-
session-poker.sh extend	lead	session-poker.sh extend <name> '"'"'<why>'"'"' --to <the old time>	-
session-poker.sh task-add	lead	session-poker.sh task-add <id> --drop --why '"'"'<why>'"'"'	-
session-poker.sh diagnose	lead	none: a call stands as recorded	-
session-poker.sh answer	lead	none needed: the next change of its facts raises it again	-
session-poker.sh current	lead	session-poker.sh current <the step before>	-
session-poker.sh proof-add	lead	a later proof of the same row	-
session-poker.sh test-place	lead	session-poker.sh test-place <AC-id> with the test the design names	-
session-poker.sh measure-again	lead	none needed: its result stands beside the first red	-
session-poker.sh release-check	lead	none needed: it writes only its record	-
session-poker.sh finding-move	lead	session-poker.sh finding-move <id> <its old place>	-
session-poker.sh share	lead	session-poker.sh share <the old share>	-
session-poker.sh handoff	lead	delete the file it names	-
session-poker.sh rule	lead	session-poker.sh rule <writer> with the new ruling	-
session-poker.sh rulings	free	-	-
session-poker.sh order	lead	session-poker.sh order lift	-
session-poker.sh reviews-part	lead	git revert <the commit>	-
session-poker.sh decisions	lead	session-poker.sh decisions put <D> again	-
session-poker.sh asks	lead	none needed: the question opens again at its next act	-
session-poker.sh bypass	lead	none: the record stands	-
session-poker.sh lift	protection	none needed: it opens one act, at one head	-	Let this through once?
session-poker.sh end	lead	session-poker.sh reopen	-
session-poker.sh reopen	lead	session-poker.sh end	-
session-poker.sh instruct	lead	session-poker.sh instruct lift <I>	-
session-poker.sh standing	lead	session-poker.sh standing lift <n>	-
session-poker.sh withdraw	lead	spawn-worktree.sh ready, from its writer	-
session-poker.sh adopt	free	session-poker.sh adopt again	-
session-poker.sh sweep	free	none: the state is gone	-
session-poker.sh bind	free	session-poker.sh bind <the old plan>	-
session-poker.sh pr-facts	free	delete the file it names	-
session-poker.sh known-limits-part	free	git revert <the commit>	-
session-poker.sh brief	free	delete the file it names	-
session-poker.sh start	free	none needed: a start is a record	-
session-poker.sh judge	free	-	-
session-poker.sh release-approval	free	none needed: a new print replaces it	-
session-poker.sh record-check	free	-	-
session-poker.sh regression-run	free	-	-
session-poker.sh landing-report	free	-	-
session-poker.sh release-note	free	delete the file it names	-
session-poker.sh promote	free	delete the copy	-
session-poker.sh resume	free	none needed: it binds as bind does	-
session-poker.sh sitrep	free	-	-
session-poker.sh account	free	-	-
session-poker.sh stop-run	free	start the run again	-
session-poker.sh tick	free	none needed: it reads and asks only	-
session-poker.sh duty	free	-	-
session-poker.sh interval	free	-	-
close-out.sh run	free	a deleted task branch is merged, so one command each puts it back; git branch <name> <its commit>; a pushed tag is taken down only by the person; .bionic/tmp held nothing kept; the archive stands	-
close-out.sh check	free	-	-
close-out.sh closed-form	free	-	-
spawn-worktree.sh create	free	spawn-worktree.sh remove <tree>	-
spawn-worktree.sh remove	free	git worktree add <tree> <branch>	-
spawn-worktree.sh mark	free	mark the tree again for the writer it had	-
spawn-worktree.sh land	free	a row that reverts it	-
spawn-worktree.sh ready	free	session-poker.sh withdraw <row>	-
spawn-worktree.sh check	free	-	-
spawn-worktree.sh help	free	-	-'

# The commands that record the person's word: each signs git's user name or keeps their order. One a line, its first
# words, `*` any others; the first line that fits decides, `!` for one the hook writes after its call. Each records for
# the lead's own typed call alone: the gate writes the event (acts_typed) and the command spends it (acts_word). Two
# things get past this: a process of the same user that writes the log through the library or feeds the gate a made-up
# call, and a script that runs the very words the lead typed before the lead's own command has run them.
ACTS_WORDS='! approve raise live-spend
approve
decisions rule --all
decisions rule*--option
decisions rule*--yes
decisions rule*--no
decisions rule*--reframe
waive
override
lift
correction
release
check-from
order
standing rule
asks close
withdraw
finding-move*--starter person
task-add*--drop
instruct*--starter person
rule*--starter person
land*--starter person'

ACTS_TAB=$'\t'
# Said on the screen and in its record, and looked for by acts_yes.
ACTS_TAG_SAYS="pushes tag "; ACTS_ASKED_SAYS="asked by Claude Code's prompt and not yet run: "
ACTS_FILES="session-poker.sh close-out.sh spawn-worktree.sh"
ACTS_PERMIT=""; ACTS_REFUSED=""; ACTS_OFF=""; ACTS_ALWAYS=""; SCREEN_STATE=on

# acts_row <name> -> 0 with ACTS_KIND, ACTS_UNDO, ACTS_KEEPS, ACTS_QUESTION; 1 no row.
acts_row() {
  local n k u c q
  ACTS_KIND=""; ACTS_UNDO=""; ACTS_KEEPS=""; ACTS_QUESTION=""
  while IFS="$ACTS_TAB" read -r n k u c q; do
    [ "$n" = "${1:-}" ] || continue
    ACTS_KIND="$k"; ACTS_UNDO="$u"; ACTS_KEEPS="$c"; ACTS_QUESTION="$q"
    return 0
  done <<< "$ACTS_TABLE"
  return 1
}

# _acts_rows <list> -> _ACTS_OWN, a project's rows (`<command> | <face> | <question>`, `;` between), put before the
# table's. One that is not whole has the face `!` and its fault as the question; ACTS_BAD is the first fault.
_ACTS_OWN=""; _ACTS_OWN_OF=""; ACTS_BAD=""
_acts_rows() {
  local r n t="${1//"$ACTS_TAB"/ };" re='^ *([^|]*[^| ]) *\| *(permanent|paid|public|protection) *\| *(.*[^ ])'
  ACTS_TABLE="${ACTS_TABLE#"$_ACTS_OWN"}"; _ACTS_OWN=""; ACTS_BAD=""
  while [ -n "$t" ]; do
    r="${t%%;*}"; t="${t#*;}"
    [ -n "${r// /}" ] || continue
    if [[ $r =~ $re ]]; then r="${BASH_REMATCH[1]}|${BASH_REMATCH[2]}|-|-|${BASH_REMATCH[3]}"
    else
      read -r n <<< "${r%%|*}"; r="'$n' lacks a face or a question"
      ACTS_BAD="${ACTS_BAD:-$r}"; r="${n:--}|!|-|-|$r"
    fi
    _ACTS_OWN="$_ACTS_OWN${r//|/$ACTS_TAB}"$'\n'
  done
  ACTS_TABLE="$_ACTS_OWN$ACTS_TABLE"
}

# _acts_own <segment-line> -> 0 with _ACTS_NAME, the project's row whose program the line runs and whose words it holds.
_acts_own() {
  local n w h p
  [ -n "$_ACTS_OWN" ] && _git_argv_skip "$1" && git_argv_words || return 1
  cmd_word_fold "${GIT_ARGV_WORDS[0]##*/}"; p="$CMD_WORD_FOLDED"
  _ACTS_OBJECT="${GIT_ARGV_WORDS[*]}"; h=" ${_ACTS_OBJECT//=/ } "
  while IFS="$ACTS_TAB" read -r n _; do
    # Read as the line is, so a row spelled through a runner names its tool.
    [ -n "$n" ] && _git_argv_skip "${n// /$GIT_ARGV_US}" && read -r -a w <<< "${GIT_ARGV_REST//[=$GIT_ARGV_US]/ }" &&
      [ -n "${w-}" ] && [ "${w##*/}" = "$p" ] || continue
    for w in "${w[@]:1}"; do case "$h" in *" $w "*) ;; *) continue 2 ;; esac; done
    _ACTS_NAME="$n"; return 0
  done <<< "$_ACTS_OWN"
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

# acts_names [ask] -> each row's name; with ask, of the rows that ask.
acts_names() {
  local n k u c q
  while IFS="$ACTS_TAB" read -r n k u c q; do
    [ -z "${1:-}" ] || [ -n "$q" ] || continue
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
  local n k u c q e
  while IFS="$ACTS_TAB" read -r n k u c q; do
    [ "$c" != - ] && [ -n "$c" ] || continue
    while [ -n "$c" ]; do
      e="${c%%;*}"
      [ "$e" = "$c" ] && c="" || c="${c#*;}"
      printf '%s|%s\n' "${e%%=*}" "${e#*=}"
    done
  done <<< "$ACTS_TABLE"
}

ACTS_HOST_RE=""  # GIT_ARGV_HOSTS, once a text is read
ACTS_GIT_RE='(^|[^[:alnum:]_.-])git([^[:alnum:]_.-]|$)'
# A word the shell finishes may be a push: `git pu{sh,}`.
ACTS_PART_RE='git[[:space:]]([^;&|]*[[:space:]])?[a-z-]+[$`{*?]'
# The settings file that holds the switch and the list, as a case-blind folder reads its name; and its folder, however
# written, or a pattern in it.
ACTS_SET_FILE='con(fi|ﬁ)g\.yaml'
ACTS_SET_DIR='\.bionic((/|\.)*([^/[:alnum:]_.-]|$)|/[^[:space:]/]*[*?[{]|/[^[:space:]]*/\.\.)'
ACTS_SET_RE="$ACTS_SET_DIR|\.bionic.*$ACTS_SET_FILE"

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
acts_screen() {
  local d="${BIONIC_ROOT:-${CLAUDE_PROJECT_DIR:-$PWD}}" CONFIG_VALUE=""
  if [ "$d" != "$_ACTS_OWN_OF" ]; then
    _ACTS_OWN_OF="$d"; d="$d/.bionic/config.yaml"
    [ ! -f "$d" ] || ! bionic_need roots.sh config_read || config_read screen-commands "$d"
    _acts_rows "$CONFIG_VALUE"; ACTS_BAD=""
  fi
  _acts_screened "${1:-}"
}

# acts_seen <text> -> 0 with ACTS_SEEN, a listed word the text names; push and tag only beside git.
ACTS_SEEN=""
acts_seen() { ACTS_SEEN=""; _acts_screened "${1:-}" seen && ACTS_SEEN="$_ACTS_WORD"; }

_ACTS_WORD=""
_acts_screened() {  # <text> [seen]
  local nc=0 nf=0 rc=1 t="$1" o="$IFS" f="${2:-}"
  bionic_need git-argv.sh git_argv_expand && ACTS_HOST_RE="(^|[^[:alnum:]_.-]|-[A-Za-z]*m)(${GIT_ARGV_HOSTS// /|})([^[:alnum:]_.-]|\$)"
  shopt -q nocasematch && nc=1
  shopt -s nocasematch
  _acts_listed "$t" "${2:-}" && rc=0
  [ "$rc$f" != 1 ] || case "$t" in *[\|\`\(\;\&\}]*) [[ $t =~ $GIT_ARGV_FEEDS_RE ]] && rc=0 ;; esac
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
  local n w
  _ACTS_WORD=""
  [ -n "$2" ] || ! [[ "${_BIONIC_JQ_CWD:-$PWD} $1" =~ $ACTS_SET_RE ]] || { _ACTS_SET=1; _ACTS_WORD=config.yaml; return 0; }
  while IFS="$ACTS_TAB" read -r n _; do
    [ -n "$n" ] && read -r -a w <<< "$n" || continue
    for w in "${w[@]}"; do case "$1" in *"${w##*[/=]}"*) ;; *) continue 2 ;; esac; done
    _ACTS_WORD="$n"; return 0
  done <<< "$_ACTS_OWN"
  case "$1" in
    *session-poker*) _ACTS_WORD=session-poker.sh ;;
    *close-out*) _ACTS_WORD=close-out.sh ;;
    *spawn-worktree*) _ACTS_WORD=spawn-worktree.sh ;;
    *)
      if [[ "$1" =~ $ACTS_HOST_RE ]]; then _ACTS_WORD="${BASH_REMATCH[2]}"
      elif [[ "$1" =~ $ACTS_PART_RE ]]; then _ACTS_WORD=git
      elif [ -n "$2" ] && ! [[ "$1" =~ $ACTS_GIT_RE ]]; then return 1
      else case "$1" in *push*|*send-pack*) _ACTS_WORD=push ;; *tag*) _ACTS_WORD=tag ;; *) return 1 ;; esac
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

# _acts_bionic: the row of an acts_call, the longest name first; no row sets ACTS_UNKNOWN, `<file> <verb>`.
_acts_bionic() {
  local n u="$GIT_ARGV_US" w="${ACTS_ARGS:0:400}" one two
  _ACTS_NAME=""; _ACTS_OBJECT=""
  [ -n "$ACTS_VERB" ] || return 1
  case "$ACTS_VERB" in -h|--help) ACTS_VERB=help ;; esac
  one="${w%%"$u"*}"; two="${w#"$one"}"; two="${two#"$u"}"; two="${two%%"$u"*}"; w="${w//"$u"/ }"
  for n in "$one $two" "$one" ""; do
    acts_row "$ACTS_SCRIPT $ACTS_VERB${n:+ $n}" && break
  done || { ACTS_UNKNOWN="${ACTS_UNKNOWN:-$ACTS_SCRIPT $ACTS_VERB}"; return 1; }
  case "$ACTS_VERB $one $two" in "approve "*[\$\`]*) _ACTS_OBJECT="$ACTS_VERB $one $two"; return 0 ;; esac
  _ACTS_NAME="$ACTS_SCRIPT $ACTS_VERB${n:+ $n}"
  w="${w#"$n"}"; _ACTS_OBJECT="${w# }"
  case "$ACTS_KIND" in free) return 1 ;; esac
  if [ "$_ACTS_NAME" = "$ACTS_PERMIT_ROW" ]; then
    git_argv_split_on
    # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
    set -- $ACTS_ARGS
    git_argv_split_off
    # One the verb refuses is not asked.
    if acts_permit "${@:2}"; then _ACTS_OBJECT="$ACTS_P_SAYS"; else _ACTS_NAME="$ACTS_SCRIPT $ACTS_VERB"; fi
  fi
  _acts_over
  _acts_placed || return 1
}

ACTS_PERMIT_ROW="session-poker.sh standing permit"
ACTS_RAISE_ROW="session-poker.sh approve raise live-spend"
ACTS_OVER_ROW="session-poker.sh decisions rule release-over"
ACTS_RULE_ROW="session-poker.sh decisions rule finding"
ACTS_LIFT_ROW="session-poker.sh lift"
ACTS_CALL_ROW="session-poker.sh finding-move --starter person"
# No permission covers one of these, and each but the first is asked whatever the screen's switch says.
ACTS_EACH="$ACTS_PERMIT_ROW
$ACTS_OVER_ROW
$ACTS_RULE_ROW
$ACTS_CALL_ROW
$ACTS_LIFT_ROW"
# _acts_over: a ruling of an option that releases over bad results, by any of its three commands, is ACTS_OVER_ROW, its
# object the version and each result as the decision was put; one that calls a cause is ACTS_RULE_ROW, and the person's
# call typed ACTS_CALL_ROW, the object each cause, its rating and the call. The verb refuses one this did not see (acts_shown).
_acts_over() {
  local p l n c calls="" says=""
  case "$ACTS_VERB:$ACTS_ARGS$GIT_ARGV_US" in decisions:rule*|approve:D*) ;; finding-move:*"$GIT_ARGV_US--starter${GIT_ARGV_US}person$GIT_ARGV_US"*) ;; *) return ;; esac
  [ -n "${BIONIC_BOUND_PLAN:-}" ] && bionic_need owed.sh decision_over || return
  git_argv_split_on
  # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
  set -- ${ACTS_ARGS#rule"$GIT_ARGV_US"}
  git_argv_split_off
  if [ "$ACTS_VERB" = finding-move ]; then
    p="${1:-}"; l="${2:-}"; shift 2; c=""; n=""
    while [ $# -gt 0 ]; do case "$1" in --why) c="${2:-}"; shift ;; --starter) shift ;; *) n="$1" ;; esac; shift; done
    bionic_need proof.sh finding_says && finding_says "$BIONIC_BOUND_PLAN" "$BIONIC_ROOT" "$p" "$l" || return
    _acts_plain "$c"; c="$_ACTS_T"; _acts_plain "$n"
    _ACTS_NAME="$ACTS_CALL_ROW"; _ACTS_OBJECT="$FINDING_SAYS"; _ACTS_COMMIT="-:$p:$l$ACTS_TAB$c$ACTS_TAB$_ACTS_T"
    return
  fi
  case "${2:-}" in --option) set -- "$1.=${3:-}" ;; --yes) set -- "$1.=yes" ;; esac
  for p in "$@"; do
    l="$(decision_over "$BIONIC_BOUND_PLAN" "${p%%.*}" "${p#*=}")" || continue
    p="${p%%.*}"
    case "$l" in call"$ACTS_TAB"*)
      while IFS="$ACTS_TAB" read -r _ n c _; do
        bionic_need proof.sh finding_says && finding_says "$BIONIC_BOUND_PLAN" "$BIONIC_ROOT" "$n" "$c" || continue
        calls="$calls${calls:+;}$p:$n:$c"; says="$says${says:+; }$p, $FINDING_SAYS"
      done <<< "$l"
      [ -z "$calls" ] || { _ACTS_NAME="$ACTS_RULE_ROW"; _ACTS_OBJECT="$says"; _ACTS_COMMIT="$calls"; }
      continue ;; esac
    _ACTS_NAME="$ACTS_OVER_ROW"; _ACTS_OBJECT="$p, version ${l:0:12}"
    while read -r n; do _ACTS_OBJECT="$_ACTS_OBJECT; ${n#* }"; done <<< "${l#*$'\n'}"
    l="${l%%$'\n'*}"; l="${l%"$ACTS_TAB"*}"; _ACTS_COMMIT="${l%"$ACTS_TAB"*}$ACTS_TAB$p:${l#*"$ACTS_TAB"}"
    return
  done
}
# acts_shown <plan> <over|calls> <thing> -> 0 when the lead was asked at the prompt, by the very call that runs this, and
# that thing was shown: a release as `<D<n>>:<sum>`, a call as `<D<n>|->:<cause>:<fix|defer>`.
acts_shown() {
  [ -n "${LOG_USE:-}" ] && bionic_need reader.sh reader_kinds && [ -n "$(reader_kinds "$(reader_log "$1")" asked -v u="$LOG_USE" -v f="$2" -v o="$3" '
    line_kv("use") == u && index(";" line_kv(f) ";", ";" o ";") && line_kv("by") == "lead" && line_kv("permit") line_kv("screen") == ""' 2>/dev/null)" ]
}
_acts_each() { case $'\n'"$ACTS_EACH"$'\n' in *$'\n'"$1"$'\n'*) ;; *) return 1 ;; esac; }  # <row> -> 0 when each use of it is asked
acts_scope() { printf 'act %s on %s' "$1" "$2"; }  # <act> <thing> -> what a permission covers, as the log keeps it
# acts_permit <words> --act <act> --on <thing> -> 0 with ACTS_P_SAID, ACTS_P_ACT, ACTS_P_SCOPE and ACTS_P_SAYS, what the
# screen shows; 1 with ACTS_P_WHY. A thing the shell fills in is no one thing, and one the screen cuts is not shown.
acts_permit() {
  ACTS_P_WHY="standing permit takes <words> --act <act> --on <thing>, each one quoted word, on one line"
  [ "$#:${2:-}:${4:-}" = 5:--act:--on ] && [ -n "${1// /}" ] && [ -n "${5// /}" ] || return 1
  case "$1$3$5" in *[$'\t\r\n']*) return 1 ;; esac
  ACTS_P_SAID="$1"; ACTS_P_ACT="$3"; ACTS_P_SCOPE="$(acts_scope "$3" "$5")"; ACTS_P_SAYS="${3/#leaves the machine/a change on the code host}: $5, in your words: $1"
  if ! acts_row "$3" || [ -z "$ACTS_QUESTION" ] || [ "$ACTS_KIND" = '!' ] || _acts_each "$3"; then
    ACTS_P_WHY="'$3' is no act a permission covers; these are: $(acts_names ask | /usr/bin/grep -vxF "$ACTS_EACH" | paste -sd, -)"; return 1
  fi
  ACTS_P_WHY="'$5' holds a variable or a pattern, so it names no one thing"
  case "$5" in *[\$\`*?[]*) return 1 ;; esac
  ACTS_P_WHY="the screen would cut it: ${#ACTS_P_SAYS} characters, past 299"
  [ "${#ACTS_P_SAYS}" -lt 300 ]
}

# acts_lead -> 0 when the last acts_call's row is the lead's alone.
acts_lead() {
  _acts_bionic
  case "$ACTS_KIND" in ''|free) return 1 ;; esac
}

# _acts_placed -> 0 when the row of _ACTS_NAME asks; else 2, the act in ACTS_LEAD, a host act before a bionic verb.
_acts_placed() {
  acts_row "$_ACTS_NAME"
  [ -z "$ACTS_QUESTION" ] || return 0
  case "${ACTS_LEAD:-}" in ''|*.sh\ *) ACTS_LEAD="$_ACTS_NAME" ;; esac
  return 2
}

_acts_ref() {  # git <words>, under the push's own options
  git_argv_split_on
  # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
  set -- $GIT_OPTS "$@"
  git_argv_split_off
  git -C "${ACTS_CWD:-${BIONIC_CWD:-.}}" "$@" 2>/dev/null
}
_acts_branch() { [ -n "$ACTS_BRANCH" ] || ACTS_BRANCH="$(_acts_ref symbolic-ref --short -q HEAD)"; }

# _acts_push: of the push git_push_targets read, _ACTS_NAME, its gravest row, and _ACTS_OBJECT; a name git does not know
# may be a tag.
_acts_push() {
  local r s d refs="" into="" del="" main="" tag="" other=""
  bionic_need run.sh plan_read_header && bionic_need plan.sh plan_integration_branch && into="$(plan_integration_branch "${BIONIC_BOUND_PLAN:-${BIONIC_RUN_PLAN:-}}")"
  ACTS_BRANCH=""; _acts_branch
  [ "$GIT_FORCE$GIT_DELETE" = 00 ] || del=1
  [ "$GIT_TAGS" = 0 ] || tag=1
  git_argv_split_on
  # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
  set -- ${GIT_REFSPECS:-HEAD:HEAD}
  git_argv_split_off
  for r in "$@"; do
    s="${r%%:*}"; d="${r#*:}"; d="${d#refs/heads/}"
    refs="$refs, ${d/#refs\/tags\//tag, }"
    case "$d" in refs/tags/*) tag=1; continue ;; HEAD|@) d="$ACTS_BRANCH" ;; esac
    case "$s" in HEAD|@) s="$ACTS_BRANCH" ;; esac
    s="${s#refs/heads/}"
    # shellcheck disable=SC2053  # the destination may be a pattern of names
    if [[ -n $d && $into = $d ]] || git_branch_protected "$d"; then main=1
    elif [ -n "$s" ] && [ "$s" = "$ACTS_BRANCH" ] || _acts_ref show-ref -q --verify "refs/heads/${s:--}"; then :
    elif _acts_ref show-ref -q --verify "refs/tags/${s:--}"; then tag=1
    else other=1
    fi
  done
  [[ $_ACTS_MOVED != 11* ]] || ACTS_BRANCH=""
  refs="${refs#, }"; [ -n "$GIT_REFSPECS" ] || refs="the current branch${ACTS_BRANCH:+, $ACTS_BRANCH,}"
  [ -n "$del$main$tag$other" ] || ! _acts_sent || { other=1; refs="${refs%,}, $GIT_PUSH_UNNAMED"; }
  _ACTS_OBJECT="${refs:0:300} to ${GIT_REMOTE:-its upstream}"
  for _ACTS_NAME in "${del:+rewrites or deletes}" "${main:+pushes to the integration branch}" "${tag:+pushes a tag}" \
    "${other:+leaves the machine}" "git push"; do [ -z "$_ACTS_NAME" ] || break; done
  _acts_push_said "$other"
}

# _acts_push_said <1 when no branch here holds what it pushes> -> _ACTS_AT, the code host by its name, and _ACTS_SAID, the
# question, in the words of what the push does there. One git does not show whole keeps its row's.
_acts_push_said() {
  local n="$refs" k=""
  case "$GIT_REMOTE $(_acts_ref remote get-url "${GIT_REMOTE:-origin}")" in *github.com*) _ACTS_AT=GitHub ;; *gitlab.com*) _ACTS_AT=GitLab ;; *bitbucket.org*) _ACTS_AT=Bitbucket ;; esac
  case "$n" in *"$GIT_PUSH_UNNAMED"*) return ;; esac
  case "$GIT_REFSPECS:$n" in :*|*:HEAD|*:@) n="${ACTS_BRANCH:-the current branch}" ;; esac
  case "$n" in *'*'*) n="every branch" ;; *tag,\ *) n="${n//tag, /}"; k="the tag " ;; *refs/*|"the current branch") ;; *) k="the branch " ;; esac
  case "$_ACTS_NAME" in
    "rewrites or deletes") _ACTS_SAID="$([ "$GIT_FORCE$GIT_DELETE" = 01 ] && printf Delete || printf Overwrite) $k$n on the code host, with no way back?" ;;
    "pushes to the integration branch") _ACTS_SAID="Push straight to $n on the code host?" ;;
    "pushes a tag") n="the tag $n"; [ "$GIT_TAGS" = 0 ] || n="every tag you have"; _ACTS_SAID="Put $n on the code host, where everyone sees it?" ;;
    "leaves the machine")
      [ -z "$k" ] || [ -z "$1" ] || _acts_ref show-ref -q --verify "refs/remotes/${GIT_REMOTE:-origin}/$n" || k="the new branch "
      _ACTS_SAID="Push $k$n to the code host?" ;;
  esac
}

# _acts_sent -> 0 when an earlier part, a file it writes, a function or a setting may move the push, or git cannot say.
# The two values taken out keep a branch's name.
_acts_sent() {
  local s="${_ACTS_CMD%push*}" re='GIT_(CONFIG|DIR)|HOME=|(\(\)|function[[:space:]]+[^[:space:]]+)[[:space:]]*(\(|if)'
  ! [[ $_ACTS_MOVED$_ACTS_CMD =~ ^11|$re ]] || return 0
  if [[ $s = *\>* ]]; then
    bionic_need cmd-class.sh cmd_effects || return 0
    s="$(cmd_effects "$s" /)"; [[ ! ${s//W$ACTS_TAB\/dev\/null/} =~ W$ACTS_TAB|in\ the\ target ]] || return 0
  fi
  s="$(_acts_ref config --get-regexp '^(push\.(default|followtags|recursesubmodules)|submodule\.recurse|remote\..*\.(push|mirror))$')"
  [ $? -lt 2 ] || return 0
  s="${s//push.default simple/}"; s="${s//push.default current/}"
  [ -n "${s//[[:space:]]/}" ]
}

# _acts_git <segment-line>: a push that asks, 0; any other push or tag, 2; 1 else.
_acts_git() {
  local a
  _ACTS_NAME=""; _ACTS_OBJECT=""
  git_argv_parse "$1" || return 1
  if git_push_targets; then
    [ "$GIT_DRY" = 0 ] || return 2
    _acts_push
  elif [ "$GIT_SUB" = tag ]; then
    git_argv_split_on
    # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
    set -- $GIT_ARGS
    git_argv_split_off
    [ $# -gt 0 ] || return 2
    for a in "$@"; do
      case "$a" in
        -l|--list|-n*|--contains*|--no-contains*|--merged*|--no-merged*|--points-at*|-v|--verify|--sort*|--format*|--column*|-i|--ignore-case) return 2 ;;
      esac
    done
    _ACTS_NAME="git tag"
  else return 1
  fi
  _acts_placed
}

# _acts_merge -> of the merge in GIT_ARGV_REST: _ACTS_OBJECT; _ACTS_PR, its request; _ACTS_COMMIT, the whole commit it is
# held to, none when it waits (--auto), as the host then takes a later one; _ACTS_MERGE, the command without it.
_acts_merge() {
  local a q n="" m="" c="" i=0 val=""
  _ACTS_MERGE=""
  git_argv_split_on
  # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
  set -- $GIT_ARGV_REST
  git_argv_split_off
  while [ $# -gt 0 ]; do
    a="$1"; shift
    if [ -n "$val" ]; then val=""
    else
      case "$a" in
        --match-head-commit) c="$c ${1-}"; [ $# -eq 0 ] || shift; continue ;;
        --match-head-commit=*) c="$c ${a#*=}"; continue ;;
        --auto*) c="$c $a"; continue ;;
        --disable-auto) _ACTS_NAME="gh pr" ;;
        -s|--squash) m=", squashed$m" ;; -r|--rebase) m=", rebased$m" ;;
        -d|--delete-branch) m="$m, its branch deleted" ;;
        --body|--body-file|--subject|--author-email|--repo) val=1 ;;
        -*) [[ ! $a =~ ^-[dmrs]*[AbFtR]$ ]] || val=1 ;;
        *) i=$((i + 1)); [ "$i" != 4 ] || n="$a" ;;
      esac
    fi
    case "$a" in *[\$\`]*) q="\"$a\"" ;; *) printf -v q %q "$a" ;; esac
    _ACTS_MERGE="$_ACTS_MERGE$q "
  done
  _ACTS_COMMIT=""; [[ ! $c =~ ^\ [0-9a-f]{40}$ ]] || _ACTS_COMMIT="${c# }"
  [ -n "$n" ] || _acts_branch
  _ACTS_PR="${n:-$ACTS_BRANCH}"
  [ -n "$n" ] && n="pull request $n" || n="the pull request of ${ACTS_BRANCH:-the current branch}"
  _ACTS_OBJECT="$n${_ACTS_COMMIT:+ at ${_ACTS_COMMIT:0:12}}$m"
  # Stdin holds the lines acts_ask reads.
  [ -z "$_ACTS_COMMIT" ] || { ! acts_published "$_ACTS_PR" || _acts_rides; } </dev/null
}

# acts_published <request> -> ACTS_HEAD, the head the bound run published for it; 1 when it opened no such request.
acts_published() {
  local l
  ACTS_HEAD=""
  [ -n "${BIONIC_BOUND_PLAN:-}" ] && bionic_need proof.sh _proof_ask || return 1
  l="$(_proof_ask "$BIONIC_BOUND_PLAN" reader_q_pr "$BIONIC_BOUND_PLAN" 2>/dev/null)" || return 1
  ACTS_HEAD="$(awk -F= -v s="$1" '
    { v[$1] = substr($0, length($1) + 2) }
    END { n = v["url"]; sub(/.*\//, "", n); if (s == n || s == v["url"] || s == v["branch"]) print v["commit"] }' <<< "$l")"
  [ -n "$ACTS_HEAD" ]
}

# _acts_rides: _ACTS_OBJECT gains the tag and the issues the close acts on once this merge is in: one yes covers them.
_acts_rides() {
  local t i
  bionic_need run.sh plan_frontmatter_get && bionic_need plan.sh plan_requirements_file && bionic_need plan-read.sh plan_read_issues || return 0
  t="$(plan_frontmatter_get "$BIONIC_BOUND_PLAN" release)"; t="${t:+${ACTS_TAG_SAYS}v${t#v}}"
  i="$(plan_read_issues "$(plan_requirements_file "$BIONIC_BOUND_PLAN")" 2>/dev/null \
    | awk -F'\t' '{ for (k = 2; k < 5; k += 2) { n = split($k, a, " "); for (i = 1; i <= n; i++) if (!s[a[i]]++) l[k] = l[k] (l[k] == "" ? "" : ", ") a[i] } }
      END { if (l[2] != "") print "closes those it delivered of issues " l[2]; if (l[4] != "") print "comments on " l[4] ", left open" }')"
  i="${i//$'\n'/ and }"
  [ -z "$t$i" ] || _ACTS_OBJECT="$_ACTS_OBJECT; the close then $t${t:+${i:+ and }}$i"
}

# acts_yes <plan> <commit> <tag> -> 0 when the log holds the person's yes to merge <commit> and push <tag>: a question that
# named both and closed `ran`, or a standing permission the merge named that was not given with the screen off.
acts_yes() {
  local l
  [[ ${2:-} =~ ^[0-9a-f]{40}$ ]] && [ -n "${3:-}" ] && bionic_need reader.sh reader_events && l="$(reader_events "$1")" || return 1
  awk -F'|' -v c="$2" -v t="$ACTS_TAG_SAYS$3 " -v s=" · $ACTS_ASKED_SAYS" "$_READER_AWK"'
    ev() == "approval" && line_kv("screen") == "off" { off[line_kv("key")] = 1 }
    ev() == "ask" && line_kv("key") == "act:gh-pr-merge" {
      r = line_kv("round"); if ((p = line_kv("prompt")) != "") put[r] = p
      if (line_kv("reply") == "ran") ran[put[r]] = 1 }
    ev() == "asked" && line_kv("act") == "gh pr merge" && line_kv("commit") == c && index(line_kv("object") " ", t) {
      if (line_kv("permit") == "") asked[line_kv("d") s line_kv("command")] = 1; else if (!(line_kv("permit") in off)) yes = 1 }
    END { for (a in asked) if (a in ran) yes = 1; exit !yes }' <<< "$l"
}

# _acts_host <segment-line>: a host change by lib/grant.sh, 0 or 2; 1 else. One no arm places asks.
_acts_host() {
  local u="$GIT_ARGV_US"
  bionic_need grant.sh grant_host_change && grant_host_change "$1" || return 1
  grant_gh_call "$1"; _git_argv_skip "$1"
  case "$GIT_ARGV_REST" in gh"$u"*) _ACTS_AT=GitHub ;; esac
  _ACTS_NAME="${GRANT_PLACE:-leaves the machine}"; _ACTS_OBJECT="${GIT_ARGV_REST:0:300}"; _ACTS_OBJECT="${_ACTS_OBJECT//"$u"/ }"
  case "$GRANT_GH_SUB:$GRANT_GH_VERB:$u$GIT_ARGV_REST$u" in
    pr:merge:*) _ACTS_NAME="gh pr merge"; _acts_merge ;;
    api:*/pulls/*/merge*|api:*mergePullRequest*|api:*enablePullRequestAutoMerge*)
      _ACTS_NAME="gh pr merge"; _ACTS_COMMIT=""; _ACTS_PR=""
      [[ ! $GIT_ARGV_REST =~ /pulls/([0-9]+)/merge ]] || _ACTS_PR="${BASH_REMATCH[1]}"
      _ACTS_MERGE="gh pr merge ${_ACTS_PR:-<number>} --merge " ;;
    issue:delete:*|pr:close:*"$u-d"*|pr:close:*"$u--d"*) _ACTS_NAME="rewrites or deletes" ;;
    pr:*|issue:*) case " create new edit ready comment close reopen lock unlock pin unpin transfer develop " in *" $GRANT_GH_VERB "*) _ACTS_NAME="gh $GRANT_GH_SUB" ;; esac ;;
    *:delete*|*:*-delete:*|*"${u}delete$u"*|api:*DELETE*) _ACTS_NAME="rewrites or deletes" ;;
    release:create:*|release:new:*|release:edit:*|release:upload:*) _ACTS_NAME="publishes" ;;
    repo:edit:*|repo:rename:*|repo:archive:*|repo:unarchive:*|repo:deploy-key:*|repo:autolink:*|secret:*|variable:*|ssh-key:*|gpg-key:*) _ACTS_NAME="changes protection" ;;
  esac
  _acts_placed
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
        *[\$\`{*?]*)
          # A lone "$@" runs its caller's words.
          case "$GIT_ARGV_REST" in '$@'|'$*'|'$'[1-9]|'${'[@*1-9]'}') return 1 ;; esac
          _acts_screened "$_ACTS_CMD" || return 1; ACTS_SEEN="$_ACTS_WORD" ;;
        git)
          if git_argv_parse "$1"; then
            case "$GIT_SUB" in
              *[\$\`{*?]*) ;;
              config) case "$u$GIT_ARGS" in *"${u}alias."*) ;; *) return 1 ;; esac ;;
              *) case "$u$GIT_ARGV_REST$u" in *"$u-c${u}alias."*|*"$u-calias."*|*"$u--config-env${u}alias."*) ;; *) return 1 ;; esac ;;
            esac
          else return 1
          fi ;;
        *) return 1 ;;
      esac
      [ -n "$ACTS_SEEN" ] || acts_seen "$_ACTS_CMD" || return 1 ;;
  esac
  _ACTS_OBJECT="$ACTS_SEEN"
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

# The lines known to move no push after them; _ACTS_MOVED has a 1 for each other, the push's own too.
ACTS_STILL_RE=$'^(cd|cat|echo|git(\037-C\037[^\037]+)?\037(add|commit|status))(\037|$)'
# _acts_arms <line> [t|1] -> 0 with _ACTS_NAME when its act asks, empty when unread; t reads no unread text, 1 no tail.
_acts_arms() {
  local r
  [[ $1 =~ $ACTS_STILL_RE ]] || _ACTS_MOVED=1$_ACTS_MOVED
  # What follows a body or a loop may run before it.
  case "$1" in "{$GIT_ARGV_US"*|while*|until*) _ACTS_MOVED=11 ;; esac
  _acts_arm "$@"; r=$?
  [ "$r" = 0 ] || _acts_own "$1" || return "$r"
}
_acts_arm() {
  local g
  _ACTS_SAID=""; _ACTS_AT=""
  if acts_call "$1"; then [ -z "${2:-}" ] || local ACTS_UNKNOWN; _acts_bionic; return; fi
  _acts_git "$1"; g=$?
  [ "$g" != 1 ] || { _acts_host "$1"; g=$?; }
  [ "$g" = 1 ] || return $((g / 2))
  { [ -z "${2:-}" ] && _acts_unread "$1"; } || { [ "${2:-}" != 1 ] && _acts_again "$1"; }
}

# _acts_again <line> -> 0 when a word given a program not of ACTS_DATA starts an act: a tail that can act, or text.
ACTS_DATA=" grep egrep fgrep rg for printf echo gh cat ls head tail wc test [ diff stat chmod cp mv rm touch which whereis type "
ACTS_GIT_DATA=" commit log show diff grep blame add status "
_acts_again() {
  local w t x="" o="$IFS" n=-1 p f
  case "$1" in "$GIT_ARGV_RS"*) return 1 ;; esac
  ! git_argv_inner "$1" || x="$GIT_ARGV_INNER"
  _git_argv_skip "$1"
  git_argv_words && ! git_argv_lang "${GIT_ARGV_WORDS[0]}" || return 1
  p=${#GIT_ARGV_WORDS[@]}
  case "$ACTS_DATA" in *" $CMD_WORD_FOLDED "*) return 1 ;; esac
  # What a package manager installs is data.
  case "$CMD_WORD_FOLDED ${GIT_ARGV_WORDS[1]-}" in 'npm i'|'npm install'|'pnpm add'|'yarn add'|'gem install'|'pip install'|'pip3 install'|'apt install'|'apt-get install'|'brew install') return 1 ;; esac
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
      { IFS="$GIT_ARGV_US"; t="$*"; IFS="$o"; _acts_own "$t"; } ||
      case " $ACTS_FILES$GIT_ARGV_SHELLS"$'\n'"$GIT_ARGV_FEEDERS" in *" ${w%%[0-9]*} "*|*$'\n'"$w"$'\t'*) ;; *) false ;; esac; }; then
      # A version on a tool's name is no assignment, so it comes off before the tail is read.
      case "$1" in *[[:space:]]*) ;; *) _git_argv_bare "$1"; shift; set -- "$GIT_ARGV_WORD" "$@" ;; esac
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

# acts_ask <command> [<segments>] -> 0 with ACTS_ASKS (`<name> TAB <object>[ TAB <commit or terms>]` lines) and ACTS_SAY,
# the prompt after its number; 1 none, or a standing permission its text names covers it (ACTS_PERMIT; ACTS_REFUSED, why one
# does not). ACTS_UNNAMED is the first merge that names no commit: `<request> TAB <command>`.
# Whatever else asks, ACTS_UNKNOWN is the first `<file> <verb>` with no row, ACTS_LEAD a lead's act and ACTS_UNREAD
# what the first text not read whole names.
_ACTS_CMD=""
acts_ask() {
  local line segs="${2-}" say="" have=" " yes=""
  ACTS_ASKS=""; ACTS_ALWAYS=""; ACTS_SAY=""; ACTS_BAD=""; ACTS_UNKNOWN=""; ACTS_LEAD=""; ACTS_UNREAD=""; ACTS_UNNAMED=""; ACTS_PERMIT=""; ACTS_REFUSED=""; ACTS_BRANCH=""; _ACTS_MOVED=""; _ACTS_SET=""; _ACTS_CMD="${1:-}"; _ACTS_LN=0; _ACTS_FEDS=()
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
  _ACTS_SAID=""; ! _acts_settings || { _acts_add; yes=" If that turns this screen off, approving confirms it."; }
  [ -n "$ACTS_ASKS" ] || return 1
  ACTS_SAY="$say It runs once if you approve, and not at all if you decline.$yes"
  [ "${ACTS_ASKS%%"$ACTS_TAB"*}" != "$ACTS_LIFT_ROW" ] || ACTS_SAY="${ACTS_SAY/not at all/stays refused}"
  case "$_ACTS_CMD" in *BIONIC_RULING=*) ! _acts_cited || return 1 ;; esac
  return 0
}

# _acts_cited -> 0 with ACTS_PERMIT and ACTS_SAID, its words, when `BIONIC_RULING=standing.<n>` opens the command and
# that permission covers its act; 1 else. The act stands alone at the project's root, each option shown in its thing: a
# folder, an assignment, a wrapper or an option would change it with nothing said. The environment is never read.
_acts_cited() {
  local l lead="" at n=0 name obj v="" u="$GIT_ARGV_US" got w
  [ -z "$ACTS_UNKNOWN$ACTS_UNREAD$ACTS_UNNAMED$ACTS_BAD" ] || return 1
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    n=$((n + 1)); _git_argv_skip "$l"
    [ -n "$GIT_ARGV_REST" ] || continue
    l="$u${l%"$GIT_ARGV_REST"}"
    case "$l" in *"${u}BIONIC_RULING="*) lead="$l"; v="${l#*"${u}BIONIC_RULING="}"; v="${v%%"$u"*}" ;; esac
  done <<< "$segs"
  [ -n "$lead" ] || return 1
  ACTS_REFUSED="a permission covers one act alone, run from the project's root folder"
  [ "$n$lead" = "1${u}BIONIC_RULING=$v$u" ] && [ "${_BIONIC_JQ_CWD:-${BIONIC_CWD:-}}" -ef "${BIONIC_ROOT:-}" ] || return 1
  ACTS_REFUSED="$v is no permission that stands in this run"
  l="$(session_run "$BIONIC_ROOT" "${BIONIC_SID:-}")"
  case "$l" in 'bound-open '*) ;; *) return 1 ;; esac
  git_argv_words && bionic_need owed.sh owed_permit && got="$(owed_permit "$v" "${l#bound-open }")" || return 1
  while IFS="$ACTS_TAB" read -r name obj at; do
    ACTS_REFUSED="$v covers ${got%%"$ACTS_TAB"*}, and this is $(acts_scope "$name" "$obj")"
    case "$at" in *[!0-9a-f]*) return 1 ;; esac
    for w in "${GIT_ARGV_WORDS[@]}"; do
      case "$w" in -*) ;; *) continue ;; esac
      case "$name:$w" in "gh pr merge:"--match-head-commit*|"gh pr merge:"--squash|"gh pr merge:"--rebase|"gh pr merge:"--merge|"gh pr merge:"--delete-branch) continue ;; esac
      case " $obj " in *" $w "*) ;; *) ACTS_REFUSED="$w is no part of the thing $v covers"; return 1 ;; esac
    done
    case "$got" in "$(log_text "$(acts_scope "$name" "$obj")")$ACTS_TAB$(log_text "$name")$ACTS_TAB"*) ;; *) return 1 ;; esac
  done <<< "$ACTS_ASKS"
  ACTS_REFUSED=""; ACTS_PERMIT="$v"; ACTS_SAID="${got##*"$ACTS_TAB"}"
}

# _acts_settings -> 0 with _ACTS_NAME when the command writes or deletes the settings file, empty when a part not known
# to be read-only names it or a folder of its folder's name, or runs in that folder.
_acts_settings() {
  local k p s w="${_BIONIC_JQ_CWD:-${BIONIC_CWD:-$PWD}}" r=1
  [ -n "$_ACTS_SET" ] && [ -n "${BIONIC_ROOT:-}" ] && bionic_need cmd-class.sh cmd_effects && bionic_need write-gate.sh write_gate_settings || return 1
  _ACTS_NAME=""; _ACTS_OBJECT=.bionic/config.yaml
  while IFS="$ACTS_TAB" read -r k p s; do
    case "$k" in
      # The folder that holds it counts: another .bionic copied there goes into it.
      W|D) ! write_gate_settings "$BIONIC_ROOT" "$p" || { _ACTS_NAME="changes the screen"; return 0; } ;;
      '?')
        case "$p" in
          "unresolved "*) continue ;;
          "a variable"*) s="$_ACTS_CMD" ;;
          # The words of these are data, but for a file git writes and a substitution that is no heredoc.
          *) [[ $p$s =~ \ --output\ |^a\ com[^\<]*$ || ! $s =~ ^(git\ (x${ACTS_GIT_DATA// /|}x)|gh\ (pr|issue)|(bash\ )?[^\ ]*(${ACTS_FILES// /|}))\  ]] || continue ;;
        esac
        # The reader cuts a long part, and a part names no folder that a cd before it moved to.
        shopt -s nocasematch
        [[ $s != *... && ! $_ACTS_CMD =~ (cd|pushd)[^\;\&\|$'\n']*$ACTS_SET_DIR ]] || s="$_ACTS_CMD"
        s="${s//[\'\"\\]/} $w"
        while [[ $s =~ [^[:space:]=,\(]*($ACTS_SET_DIR|$ACTS_SET_FILE) ]]; do
          p="${BASH_REMATCH[0]}"; s="${s#*"$p"}"
          [[ $p =~ ^/[^\$\`]*$ACTS_SET_FILE$ && $p != *..* && ! ${p%/*} -ef "$BIONIC_ROOT/.bionic" ]] || r=0
        done
        shopt -u nocasematch ;;
    esac
  done <<< "$(cmd_effects "$_ACTS_CMD" "$w")"
  # The readers it names are ones cmd_effects knows.
  _ACTS_OBJECT="$_ACTS_OBJECT or its folder (read with cat, ls, grep, find)"
  return $r
}

# acts_ask_write <Write|Edit> <file> -> as acts_ask, for a call that changes the switch or the list; ACTS_BAD is a fault
# of the new list. The lead's change is set against the switch in force, so an off with no yes asks when written again;
# an agent's against the file's word, as it may change neither way.
acts_ask_write() {
  local CONTENT="" EDIT_APPLIED=1 CONFIG_VALUE old have=" " say="" f="$BIONIC_ROOT/.bionic/config.yaml"
  ACTS_ASKS=""; ACTS_BAD=""
  bionic_need write-gate.sh write_gate_settings && write_gate_settings "$BIONIC_ROOT" "$2" && bionic_need roots.sh config_read || return 1
  [ -f "$f" ] || f=/dev/null
  CONTENT="$(cat "$f")"
  old=off; [ -n "$(bionic_jq .agent_id)" ] || { bionic_need seal.sh screen_state && screen_state "$BIONIC_ROOT"; old="$SCREEN_STATE"; }
  _acts_setting "$old"; old="$_ACTS_OBJECT"
  case "$1" in Write) CONTENT="$(bionic_jq .tool_input.content)" ;; *) write_gate_edit "$f" ;; esac
  _acts_setting
  [ "$EDIT_APPLIED" = 1 ] && [ "$_ACTS_OBJECT" != "$old" ] || return 1
  _acts_rows "$CONFIG_VALUE"
  _ACTS_NAME="changes the screen"; _ACTS_SAID=""; _acts_add
  ACTS_SAY="$say It changes if you approve, and stays as it is if you decline."
}
_acts_setting() {  # [<state>] -> _ACTS_OBJECT, the switch and the list in CONTENT; the switch on, where <state> is not off
  config_read permission-screen /dev/stdin <<< "$CONTENT"
  [ "$CONFIG_VALUE${1:-off}" = offoff ] || CONFIG_VALUE=on
  _ACTS_OBJECT="permission-screen: $CONFIG_VALUE"
  # A list on lines of its own is not read: its bare key is a faulty row, so the write is refused.
  ! config_read screen-commands /dev/stdin <<< "$CONTENT" || CONFIG_VALUE="${CONFIG_VALUE:-|}"
  _ACTS_OBJECT="$_ACTS_OBJECT; screen-commands: ${CONFIG_VALUE:-none}"
}

# acts_fold_ask: every screen opens here, its number ACTS_NUM, the run's next, for the log alone. A number not read never
# lets the act run unasked.
ACTS_NUM=""
acts_fold_ask() {
  local kept=""
  [ "$SCREEN_STATE" != unconfirmed ] || kept=" The settings turn this screen off, but no yes to it is kept, so it still asks."
  ACTS_NUM=""
  if bionic_need owed.sh decision_next && OWED_ROOT="$BIONIC_ROOT" OWED_SID="$BIONIC_SID" OWED_PLAN="${BIONIC_BOUND_PLAN:-}" _owed_at; then
    [ -z "$_OWED_P" ] || ACTS_NUM="$(decision_next "$_OWED_P" "$_OWED_R")" || ACTS_NUM=""
  fi
  fold_ask "$ACTS_SAY$kept"
}

# acts_wall_write: a Write or Edit of TOOL on FILE_PATH, asked about as walls.sh's wall_ask asks about a command.
acts_wall_write() {
  acts_ask_write "$TOOL" "$FILE_PATH" || return 0
  [ -z "$(bionic_jq .agent_id)" ] || { fold_block exit2 ask "an agent's change never goes to the person" "send it to your lead" ""; return 2; }
  [ "$SCREEN_STATE" != off ] || return 0
  acts_fold_ask; return 3
}

# acts_whole: folded beside an ask, it blocks on a faulty row.
acts_whole() {
  [ -n "$ACTS_BAD" ] || return 0
  fold_block exit2 screen "a faulty row in screen-commands" "<command> | <face> | <question>" \
    "Nothing was done: the row $ACTS_BAD. Mend it in .bionic/config.yaml; a face is permanent, paid, public or protection."
  return 2
}

# _acts_add: acts_ask's record of the act _acts_arms found, in its ACTS_ASKS, say and have, once per act and object. The
# screen shows the command itself, so say names the thing where a row knows it and never repeats the command.
_acts_add() {
  local q o
  # A lift whose refusal cannot be shown asks nothing, and the verb then refuses it.
  [ "$_ACTS_NAME" != "$ACTS_LIFT_ROW" ] || lift_words "${BIONIC_BOUND_PLAN:-}" "$_ACTS_OBJECT" || return 0
  acts_row "$_ACTS_NAME" || { ACTS_UNREAD="${ACTS_UNREAD:-$_ACTS_OBJECT}"; return 0; }
  [ "$ACTS_KIND" != '!' ] || { ACTS_BAD="${ACTS_BAD:-$ACTS_QUESTION}"; return 0; }
  if [ "$_ACTS_NAME" = "$ACTS_PERMIT_ROW" ]; then _ACTS_COMMIT="$ACTS_P_SCOPE$ACTS_TAB$ACTS_P_ACT$ACTS_TAB$ACTS_P_SAID"
  elif _acts_each "$_ACTS_NAME"; then ACTS_ALWAYS=1
  elif [ "$_ACTS_NAME" != "gh pr merge" ]; then _ACTS_COMMIT=""
  elif [ -z "$_ACTS_COMMIT" ]; then ACTS_UNNAMED="${ACTS_UNNAMED:-$_ACTS_PR$ACTS_TAB$_ACTS_MERGE}"; fi
  [ -n "$ACTS_ALWAYS" ] || _ACTS_OBJECT="${_ACTS_OBJECT:0:300}"; _ACTS_OBJECT="${_ACTS_OBJECT//$'\035'/ }"
  case "$have" in *" $_ACTS_NAME|$_ACTS_OBJECT "*) return 0 ;; esac
  have="$have$_ACTS_NAME|$_ACTS_OBJECT "
  ACTS_ASKS="${ACTS_ASKS:+$ACTS_ASKS
}$_ACTS_NAME$ACTS_TAB$_ACTS_OBJECT${_ACTS_COMMIT:+$ACTS_TAB$_ACTS_COMMIT}"
  q="${_ACTS_SAID:-$ACTS_QUESTION}"; o="$_ACTS_OBJECT"
  while [[ $o =~ (^|\;\ )D[0-9]+,\  ]]; do o="${o/"${BASH_REMATCH[0]}"/${BASH_REMATCH[1]}}"; done
  case "$_ACTS_NAME:$o" in
    "gh pr merge:"*"pull request"*) q="Merge ${o%%; the close*}?"; [ "$o" = "${o#*; the close then }" ] || q="$q The run's close then ${o#*; the close then }." ;;
    "$ACTS_RAISE_ROW:--to "[0-9]*) o="${o#--to }"; q="Raise what this run may spend to ${o%% *} dollars?" ;;
    "$ACTS_LIFT_ROW:"?*) q="$LIFT_WORDS" ;;
    "session-poker.sh "*:?*|"changes the screen:"*) q="$q ($o)" ;;
  esac
  say="${say:+$say }${q//the code host/${_ACTS_AT:-the code host}}"
}

# An ask's question is open only while its asker is at the prompt: the hook after a call that ran closes it, and,
# since no hook hears a No or a failed run, so does the asker's next call. asked-<sid>.state holds
# `<asker> TAB <tool_use_id> TAB <key>` for each open one.
_acts_asked_file() { _ACTS_AF="$OWED_ROOT/.bionic/tmp/asked-$OWED_SID.state"; [ -d "${_ACTS_AF%/*}" ] && [ ! -L "$_ACTS_AF" ]; }
# acts_asked_open -> 0 when the session holds an open ask; reads one file's size, nothing more.
acts_asked_open() { _acts_asked_file && [ -s "$_ACTS_AF" ]; }

_acts_event() { RUN_LOG="$_OWED_F" log_append asked "$@" >/dev/null 2>&1; }  # <k=v>...: the one writer of the gate's event
# acts_record_asked <tool_use_id> <asker> <command>: for OWED_ROOT and OWED_SID, under ACTS_NUM, which its sum holds, so
# each screen is a round of its own; rc 1 when nothing was written.
acts_record_asked() {
  local use="${1:-}" by="${2:-lead}" cmd="${3:-}" name obj at act said sum rc=0 num="" own
  local raise='^--to ([0-9]+)( --adds ([0-9]+))?$'
  [ -n "$ACTS_ASKS" ] && bionic_need owed.sh owed_open && bionic_need log.sh log_append && _owed_at || return 1
  cmd="$(_owed_clean "${cmd:0:300}")"; by="$(_owed_clean "$by")"
  case "$ACTS_NUM" in D[1-9]*) num="$ACTS_NUM" ;; esac
  sum="$(printf '%s' "$num $cmd" | cksum 2>/dev/null)"; sum="${sum%% *}"
  while IFS="$ACTS_TAB" read -r name obj at act said; do
    [ -n "$name" ] || continue
    acts_key "$name"; acts_row "$name" || :
    own=(${at:+"commit=$at"}); [ -z "$act" ] || own=("scope=$(log_text "$at")" "covers=$(log_text "$act")" "said=$(log_text "$said")")
    case "$name" in "$ACTS_OVER_ROW") own=("commit=$at" "over=$act") ;;
      "$ACTS_RULE_ROW"|"$ACTS_CALL_ROW") own=("calls=$at" ${act:+"why=$act"} ${said:+"stated=$said"}) ;; esac
    # With the screen off the hook's two acts alone leave an event. A figure the shell fills in was shown to nobody.
    [ -z "$ACTS_OFF" ] || [ "$name" = "$ACTS_RAISE_ROW" ] || [ "$name" = "$ACTS_PERMIT_ROW" ] || continue
    [ "$name" != "$ACTS_RAISE_ROW" ] || [[ ! $obj =~ $raise ]] || own=("allowance=${name##* }" "to=${BASH_REMATCH[1]}" "adds=${BASH_REMATCH[3]:-0}")
    _acts_event "key=$ACTS_KEY" "act=$name" ${num:+"d=$num"} "question=$(_owed_clean "$ACTS_QUESTION")" "object=$(_owed_clean "$obj")" "use=${use:--}" \
      "by=$by" ${own[@]+"${own[@]}"} ${ACTS_PERMIT:+"permit=$ACTS_PERMIT" "said=$ACTS_SAID"} ${ACTS_OFF:+screen=off} "command=$cmd" || rc=1
    [ -z "$ACTS_PERMIT$ACTS_OFF" ] || continue
    owed_open --answers - "$ACTS_KEY" "$ACTS_QUESTION${obj:+ ($obj)}" \
      "${num:+$num · }$ACTS_ASKED_SAYS$cmd" "$sum" >/dev/null 2>&1 || rc=1
    _acts_asked_file && printf '%s\t%s\t%s\n' "$by" "${use:--}" "$ACTS_KEY" >> "$_ACTS_AF" 2>/dev/null || rc=1
  done <<< "$ACTS_ASKS"
  return "$rc"
}

# acts_record_past <asker> <this call's tool_use_id> <ran|answered>: the asker's other questions close `answered`, for one may
# have had a No; this call's own closes `ran` once it ran.
acts_record_past() {
  local a u k keep="" close=""
  acts_asked_open || return 0
  while IFS="$ACTS_TAB" read -r a u k; do
    [ -n "$k" ] || continue
    if [ "$a" != "${1:-lead}" ] || [ "$u|$3" = "${2:-}|answered" ]; then keep="$keep$a$ACTS_TAB$u$ACTS_TAB$k"$'\n'
    elif [ "$u" = "${2:-}" ]; then close="ran $k"$'\n'"$close"
    else close="${close}answered $k"$'\n'; fi
  done < "$_ACTS_AF"
  [ -n "$close" ] || return 0
  bionic_need owed.sh owed_close || return 1
  while read -r a k; do [ -z "$k" ] || owed_close "$k" "$a" </dev/null >/dev/null 2>&1; done <<< "$close"
  printf '%s' "$keep" > "$_ACTS_AF"
}

# acts_asker -> ACTS_USE and ACTS_BY, this call's id and its asker (lead, or `agent <id>`).
acts_asker() {
  local re='"tool_use_id"[[:space:]]*:[[:space:]]*"([A-Za-z0-9_-]+)"'
  ACTS_USE=""; [[ $BIONIC_INPUT =~ $re ]] && ACTS_USE="${BASH_REMATCH[1]}"
  ACTS_BY="$(bionic_jq .agent_id)"; ACTS_BY="${ACTS_BY:+agent $ACTS_BY}"; ACTS_BY="${ACTS_BY:-lead}"
}
# acts_ran: this call ran, so each permission, raise of spending, release over bad results and call on a cause it asked for is
# recorded, from the log: the asker's next call may have closed the question. The command alone is matched: its output may hold any word.
acts_ran() {
  local p n k way a b c w re='"command"[[:space:]]*:[[:space:]]*"([^"\\]|\\.)*(permit|live-spend|finding-move|(rule|approve)([^"\\]|\\.)*D[1-9])'
  case $BIONIC_INPUT in *permit*|*live-spend*|*finding-move*|*D[1-9]*) [[ $BIONIC_INPUT =~ $re ]] || return 0 ;; *) return 0 ;; esac
  p="$(session_run "$BIONIC_ROOT" "$BIONIC_SID")"
  case "$p" in 'bound-open '*) p="${p#* }" ;; *) return ;; esac
  acts_asker
  bionic_need reader.sh reader_events && w="$(reader_events "$p")" || return 1
  awk -F'|' -v u="$ACTS_USE" -v b="$ACTS_BY" "$_READER_AWK"'
    ev() == "decision" { d = line_kv("d"); v = line_kv("said"); sub(/^D[0-9]+: /, "", v)
      r[d] = line_kv("verb") == "ruled" && line_kv("use") == u ? v "\t" line_kv("by") : "" }
    line_kv("use") != u { next }
    ev() == "waiver" { split("", over) }
    ev() == "finding" { calls = "" }
    ev() == "approval" && line_kv("covers") != "" { o = "" }
    ev() != "asked" || line_kv("by") != b { next }
    { way = line_kv("screen") == "off" ? "screen-off" : "prompt"; if (line_kv("permit") != "") way = line_kv("permit") }
    line_kv("covers") != "" { o = o "permit\t" way "\t" line_kv("scope") "\t" line_kv("covers") "\t" line_kv("said") "\n" }
    line_kv("allowance") != "" { o = o "raise\t" way "\t" line_kv("allowance") "\t" line_kv("to") "\t" line_kv("adds") "\n" }
    way != "prompt" { next }
    line_kv("over") != "" { over[line_kv("over")] }
    line_kv("calls") != "" { calls = line_kv("calls"); if (line_kv("why") != "") r["-"] = line_kv("why") "\t" line_kv("stated") }
    END { printf "%s", o; for (v in over) if (r[d = substr(v, 1, index(v, ":") - 1)] != "") print "over\t" v "\t" r[d]
      n = split(calls, c, ";"); for (i = 1; i <= n; i++) if (r[d = substr(c[i], 1, index(c[i], ":") - 1)] != "") print "call\t" c[i] "\t" r[d] }' <<< "$w" | while IFS="$ACTS_TAB" read -r k way a b c; do
      case "$k" in
        over) _acts_over_waive "$p" "$way" "$a" "$b" ;;
        call) _acts_call "$p" "$way" "$a" "$b" ;;
        raise) _acts_raise "$p" "$a" "$b" "$c" "$way" ;;
        permit) [ "$way" = screen-off ] || way=""
          bionic_need proof.sh proof_standing && n="$(proof_standing_next "$p")" \
          && proof_standing "$p" "$BIONIC_ROOT" "$n" "scope=$a" "covers=$b" "said=$c" "use=$ACTS_USE" ${way:+screen=off} ;;
      esac
    done
}
# acts_screen_ran: this call ran. An off it leaves is the person's when they were asked of this very call, by the log, as
# the lead's next call may have closed the question; a standing permission is no yes to it. An on ends the yes. The match
# is printed, since the reader answers 0 of a log that is not there.
acts_screen_ran() {
  bionic_need seal.sh screen_state || return 0
  ! screen_state "$BIONIC_ROOT" || return 0
  [ "$SCREEN_STATE" = unconfirmed ] || { seal_screen_drop "$BIONIC_ROOT"; return 0; }
  acts_asker
  [ "$ACTS_BY" = lead ] && [ -n "$ACTS_USE" ] && bionic_need owed.sh _owed_at && bionic_need reader.sh reader_kinds \
    && OWED_ROOT="$BIONIC_ROOT" OWED_SID="$BIONIC_SID" OWED_PLAN="${BIONIC_BOUND_PLAN:-}" _owed_at \
    && [ -n "$(reader_kinds "$_OWED_F" asked -v u="$ACTS_USE" '
      line_kv("use") == u && line_kv("by") == "lead" && line_kv("act") == "changes the screen" && line_kv("permit") == ""' 2>/dev/null)" ] \
    && seal_screen_put "$BIONIC_ROOT"
  return 0
}
# _acts_over_waive <plan> <D<n>>:<sum> <option> <person>: a waiver of each bad result the prompt showed, under the reason
# the decision gave; a review's names its question too, which every reader of the reviews takes as waived.
_acts_over_waive() {
  local l v s w n q d="${2%%:*}" OWED_ROOT="$BIONIC_ROOT" OWED_PLAN="$1"
  bionic_need proof.sh proof_waiver_event && bionic_need owed.sh decision_over && l="$(decision_over "$1" "$d" "$3")" || return 1
  { IFS="$ACTS_TAB" read -r v s w; [ "$s" = "${2#*:}" ] || return 1
    while read -r n _; do
      q=""; [ "${n#review:}" = "$n" ] || q="${n#review:}"
      proof_waiver_event "$1" "ground=$n" ${q:+"question=$q"} "head=$v" "by=$4" "why=$w" "via=$d" "sum=$s" "use=$ACTS_USE" || return 1
      [ -z "$q" ] || owed_close "waive:$q" "$d" </dev/null
    done; } <<< "$l"
  owed_settle "$1" "$BIONIC_ROOT"
}
# _acts_call <plan> <D<n>|->:<cause>:<fix|defer> <the option ruled, or the why typed> [<the person, or the sentence typed>]:
# the call the prompt showed, written under the reason that option was put with.
_acts_call() {
  local p="$1" d="${2%%:*}" id="${2#*:}" to why="$3" said="${4:-}" LOG_USE
  to="${id##*:}"; id="${id%:*}"; shift 4
  bionic_need log.sh log_append && bionic_need owed.sh decision_over && bionic_need roots.sh plugin_root && bionic_need proof.sh finding_ruled && person_name "$BIONIC_ROOT" || return 1
  LOG_USE="$ACTS_USE"   # set once the library that clears it is loaded, so each event below holds it
  if [ "$d" != - ]; then set -- "said=$why" "via=$d"; said=""; IFS="$ACTS_TAB" read -r _ _ _ why <<< "$(decision_over "$p" "$d" "$why")"; fi
  [ -n "$why" ] || return 1
  finding_ruled "$p" "$BIONIC_ROOT" "$id" "$to" "$PERSON_NAME" "$why" "$said" "$@"
  [ "$?" = 0 ] || return 1; CLAUDE_CODE_SESSION_ID="$BIONIC_SID" bash "$_ROOTS_PAYLOAD_DIR/hooks/session-poker.sh" known-limits-part --called </dev/null >/dev/null 2>&1 || :
}
# _acts_raise <plan> <allowance> <to> <adds> <via>: judged again, as a command may exit 0 past the verb's refusal.
_acts_raise() {
  bionic_need plan-read.sh allowance_over && allowance_over "$1" "$2" "$3" && person_name "$BIONIC_ROOT" || return 1
  allowance_raise "$1" "$2" "$ALLOWANCE_N" "$3" "$4" "$PERSON_NAME" "approve raise $2 --to $3" "" "" "$ACTS_USE" "$5"
}
# acts_put <what was asked about> — the fold's asks, told to the person's channel by question and recorded with the call's
# id; the send, sent apart, never holds the prompt. A plan verb's dry commit records none.
acts_put() {
  local n k=""
  if bionic_need notify.sh notify_send; then
    while IFS="$ACTS_TAB" read -r n _; do
      acts_row "$n" && case "$k" in *"$ACTS_QUESTION"*) ;; *) k="${k:+$k }$ACTS_QUESTION" ;; esac
    done <<< "$ACTS_ASKS"
    ( NOTIFY_KEY=asked notify_send "waiting on you" "bionic is waiting on you at Claude Code's prompt, which asks before it runs: $k" ) \
      </dev/null >/dev/null 2>&1 76>&- 77>&- &
  fi
  case "$BIONIC_SID" in planverb-*) return 0 ;; esac
  acts_asker
  OWED_ROOT="$BIONIC_ROOT" OWED_SID="$BIONIC_SID" OWED_PLAN="${BIONIC_BOUND_PLAN:-}" \
    acts_record_asked "$ACTS_USE" "$ACTS_BY" "$1" || :
}
# acts_permitted: folded last, so a blocked command, an agent's asking one among them, leaves no event. An act whose use
# cannot be kept does not run. With the screen off, the gate's reading of the typed command says the lead ran it.
acts_permitted() {
  [ "$BIONIC_FOLD_BLOCKS" = 0 ] || return 0
  acts_typed "$COMMAND"
  [ -n "$ACTS_PERMIT" ] || { [ -n "${ACTS_ASKS:-}" ] && [ -z "$ACTS_ALWAYS" ] && bionic_need seal.sh screen_state && screen_state "$BIONIC_ROOT" && ACTS_OFF=1; } \
    || return 0
  case "$BIONIC_SID" in planverb-*) return 0 ;; esac
  acts_asker
  OWED_ROOT="$BIONIC_ROOT" OWED_SID="$BIONIC_SID" OWED_PLAN="${BIONIC_BOUND_PLAN:-}" \
    acts_record_asked "$ACTS_USE" "$ACTS_BY" "$COMMAND" && return 0
  [ -n "$ACTS_PERMIT" ] || return 0
  fold_block exit2 ask "the use of $ACTS_PERMIT could not be recorded" "make the run's log writable" "It did not run."
  return 2
}
# acts_past <ran|answered> — acts_record_past for this call.
acts_past() {
  OWED_ROOT="$BIONIC_ROOT" OWED_SID="$BIONIC_SID" acts_asked_open || return 0
  acts_asker
  OWED_ROOT="$BIONIC_ROOT" OWED_SID="$BIONIC_SID" OWED_PLAN="${BIONIC_BOUND_PLAN:-}" \
    acts_record_past "$ACTS_BY" "$ACTS_USE" "$1" || :
}

# acts_worded <verb> [<operand>...] -> 0 when it records the person's word, by ACTS_WORDS.
acts_worded() {
  local r p t u=$'\037'
  printf -v t "%s$u" "$@"
  while read -r r; do
    p="${r#! }"
    # shellcheck disable=SC2254  # the line is a pattern
    case "$t" in ${p// /$u}$u*) [ "$p" = "$r" ]; return ;; esac
  done <<< "$ACTS_WORDS"
  return 1
}
# _acts_plain <word>... -> _ACTS_T, the words as gate and command both know them: the gate's reader keeps no backslash,
# the log no bar and no line break.
_acts_plain() { _ACTS_T="$*"; _ACTS_T="${_ACTS_T//[\\$'\r']/}"; _ACTS_T="${_ACTS_T//[[:cntrl:]]/ }"; _ACTS_T="${_ACTS_T//|/¦}"; }
_acts_typed_at() { _ACTS_TF="$1/.bionic/tmp/typed-$2"; }  # <root> <session> -> _ACTS_TF, before `.<call>-<n>.state`

# acts_typed <command>: for each command of ACTS_WORDS the lead typed, one `asked` event and a file that says it is
# unspent. One that cannot be written stops nothing here: the command itself then refuses.
acts_typed() {
  local l n=0 f; local -a a
  case "$1" in *session-poker*|*spawn-worktree*) ;; *) return 0 ;; esac
  acts_asker; [ "$ACTS_BY" = lead ] && [ -n "$ACTS_USE" ] || return 0
  _wall_expand "$1"
  while IFS= read -r l; do
    acts_call "$l" || continue
    git_argv_split_on
    # shellcheck disable=SC2206  # split on US with globbing disabled
    a=("$ACTS_VERB" $ACTS_ARGS); git_argv_split_off
    acts_worded "${a[@]}" && bionic_need owed.sh _owed_at && bionic_need log.sh log_append || continue
    _acts_plain "${a[@]}"; n=$((n + 1))
    [ -d "$BIONIC_ROOT/.bionic" ] || { mkdir "$BIONIC_ROOT/.bionic" && printf '*\n' > "$BIONIC_ROOT/.bionic/.gitignore"; }
    _acts_typed_at "$BIONIC_ROOT" "$BIONIC_SID"; f="$_ACTS_TF.$ACTS_USE-$n.state"
    OWED_ROOT="$BIONIC_ROOT" OWED_SID="$BIONIC_SID" OWED_PLAN="${BIONIC_BOUND_PLAN:-}" _owed_at && mkdir -p "${f%/*}" \
      && _acts_event "act=$ACTS_SCRIPT $ACTS_VERB" "object=$_ACTS_T" "use=$ACTS_USE" by=lead \
      && [ ! -L "$f" ] && printf '%s\n' "$_ACTS_T" > "$f"
  done <<< "$_WALL_EXPANDED" 2>/dev/null
  return 0
}
# acts_typed_past: the lead's next command ends each unspent event.
acts_typed_past() {
  local f
  _acts_typed_at "$BIONIC_ROOT" "$BIONIC_SID"
  for f in "$_ACTS_TF".*.state; do [ -e "$f" ] || [ -L "$f" ] || return 0; break; done
  [ -n "$(bionic_jq .agent_id)" ] || rm -f "$_ACTS_TF".*.state
}

# acts_word <verb> [<operand>...] -> 0 with LOG_USE, the call that typed it, for its records to hold; 1 with
# ACTS_WORD_SAID. Removing the file spends the event, so of two that try one can; the event itself is in the run's log.
acts_word() {
  local f l root sid="${CLAUDE_CODE_SESSION_ID:-}"
  acts_worded "$@" || return 0
  ACTS_WORD_SAID="only a command the lead typed records the person's word, never a script, a terminal or another session; nothing was written. The lead types it, each word written out."
  root="$(project_root "$PWD" 2>/dev/null)"
  bionic_need log.sh log_append && bionic_need owed.sh _owed_at && OWED_ROOT="$root" OWED_SID="$sid" OWED_PLAN="" _owed_at || return 1
  ! line_held "$_OWED_F" || [ -r "$_LOG_FILE" ] || { ACTS_WORD_SAID="$(bionic_unread "the run's log"); nothing was written."; return 1; }
  _acts_plain "$@"; _acts_typed_at "$root" "$sid"
  for f in "$_ACTS_TF".*.state; do
    [ -f "$f" ] && [ ! -L "$f" ] && IFS= read -r l < "$f" && [ "$l" = "$_ACTS_T" ] || continue
    l="${f#"$_ACTS_TF."}"; l="${l%-*}"
    ! _acts_typed_in "$l" || ! rm "$f" 2>/dev/null || { LOG_USE="$l"; return 0; }
  done
  ! _acts_typed_in "" || ACTS_WORD_SAID="it was typed before, but it ran already or another command came first: type it again; nothing was written."
  return 1
}
# _acts_typed_in <call> -> 0 when the log at _OWED_F holds the lead's event for the words in _ACTS_T, of that call, or of any for "".
_acts_typed_in() {
  bionic_need reader.sh reader_kinds && _ACTS_T="$_ACTS_T" reader_kinds "$_OWED_F" asked -v u="$1" '
    line_kv("object") == ENVIRON["_ACTS_T"] && line_kv("by") == "lead" && (u == "" || line_kv("use") == u) { f = 1 } END { exit !f }' 2>/dev/null
}

# A LIFT opens one refused act, once, on the person's yes at Claude Code's prompt: a hand event of the key, with the
# session and the working head it was given at, its use a `lifted` one. The key is `<what was refused>.<its first
# words>.<sum>`, the sum of the act as typed and of the whole refusal, so a yes to one refusal is none to another. The
# session's `.state` file holds the head of an unused lift, and its `.said.state` file the act and the refusal, read for
# the question alone: with none that sums to the key nothing can be shown, so no lift is offered or given. A read that
# fails is no lift. Of the tree command's reasons WT_LIFTS holds those a lift opens; any other names a thing the act lacks,
# is asked twice in a landing, or guards what no undo restores.
LIFT_KEY=""; LIFT_SAID=""; LIFT_PLAN=""; LIFT_ARM=""; LIFT_USED=""
# Said to the person of a commit, whose gate stops at the first rule it finds broken.
LIFT_FIRST=$'\nThe check stopped at this rule: a yes passes the rules after it too, unread.'
# <plan> <act> <refusal> <what> <why> -> 0 an unused one stands; 1 none, LIFT_SAID the line that asks for
# it, empty with no run. The act's words are joined by US; what it opens with between two RS is summed and never shown.
lift_stands() {
  local LC_ALL=C r f="$4.${5//\'/}" h="" t
  LIFT_PLAN="$1"; LIFT_SAID=""; t="$2"$'\035'"$3"
  [ -f "$LIFT_PLAN" ] && _lift_file || return 1
  f="${f%%[:;,($'\n']*}"; f="${f//[!A-Za-z0-9.]/-}"; while case "$f" in *--*) ;; *) false ;; esac; do f="${f//--/-}"; done
  f="${f:0:60}"; LIFT_KEY="${f%-}.$(_lift_sum "$t")"; _lift_file
  { [ ! -L "$_LIFT_ASKS" ] && printf '%s' "$t" > "$_LIFT_ASKS"; } 2>/dev/null || return 1
  printf -v r %q "$_ROOTS_PAYLOAD_DIR/hooks/session-poker.sh"
  LIFT_SAID="to lift this once, on the person's yes at Claude Code's prompt: bash $r lift $LIFT_KEY"
  { [ -f "$_LIFT_F" ] && IFS= read -r h < "$_LIFT_F"; } 2>/dev/null
  [ -n "$h" ] && bionic_need line.sh line_head && bionic_need reader.sh reader_kinds && _LIFT_HEAD="$(line_head "$LIFT_PLAN")" && [ "$_LIFT_HEAD" = "$h" ] \
    && [ "$(reader_kinds "$(line_record "$LIFT_PLAN")" hand,lifted -v k="$LIFT_KEY" -v h="$_LIFT_HEAD" -v s="$_LIFT_SID" '
      line_kv("act") == k && line_kv("head") == h && line_kv("by") == s { n += line_kv("ev") == "lifted" ? -1 : line_kv("what") == "lift" }
      END { if (n > 0) print "stands" }' 2>/dev/null)" = stands ]
}
# <act and refusal> -> their sum. What a refusal reads afresh at each try is shown and left out of the sum, or no yes
# would open the next one: free and used space, a run's age and the name of a log each try makes.
_lift_sum() {
  local m s="${1##*$'\035'}" re='_kb=[0-9]+| \(for [0-9]+[smhd]( [0-9]+[smhd])?\)|/inherited-[^ )]+\.log'
  while [[ $s =~ $re ]]; do m="${BASH_REMATCH[0]}"; s=${s/"$m"/}; done
  s="$(cksum <<< "${1%$'\035'*}"$'\035'"$s")"; printf %s "${s// /-}"
}
_lift_file() {  # LIFT_PLAN, LIFT_KEY -> _LIFT_F, _LIFT_ASKS and _LIFT_SID; 1 with no session, a dry run's, or a plan of no project
  _LIFT_SID="${BIONIC_SID:-${CLAUDE_CODE_SESSION_ID:-}}"; _LIFT_F="${LIFT_PLAN%%/.bionic/docs/*}"
  [ -n "$_LIFT_SID" ] && [ "$_LIFT_F" != "$LIFT_PLAN" ] && bionic_need roots.sh plugin_root || return 1
  case "$_LIFT_SID" in planverb-*|closeout-*) return 1 ;; esac
  _LIFT_F="$_LIFT_F/.bionic/tmp/lift-$_LIFT_SID.$LIFT_KEY"; _LIFT_ASKS="$_LIFT_F.said.state"; _LIFT_F="$_LIFT_F.state"
}
lift_words() {  # <plan> <key> -> LIFT_WORDS, the question the person answers; 1 when no kept refusal sums to the key
  local t=""
  LIFT_WORDS=""; LIFT_PLAN="$1"; LIFT_KEY="$2"
  _lift_file || return 1
  { IFS= read -r -d '' t < "$_LIFT_ASKS"; } 2>/dev/null
  [ "$(_lift_sum "$t")" = "${LIFT_KEY##*.}" ] || return 1
  _lift_shown "${t%%$'\035'*}"; LIFT_WORDS="Let this through once? bionic refused: $_LIFT_T"
  _lift_shown "${t#*$'\035'}"; LIFT_WORDS+=$'\n'"$_LIFT_T"$'\n'
}
_lift_shown() {  # <text> -> _LIFT_T, whole, or a screen or so of it, cut between two words, with how many lines are not shown
  local t="${1#$'\036'*$'\036'}" n
  t="${t%$'\037'}"; t="${t//$'\037'/ }"; _LIFT_T="${t:0:2000}"
  [ "$_LIFT_T" != "$t" ] || return 0
  _LIFT_T="${_LIFT_T%[[:space:]]*}"; t="${t:${#_LIFT_T}}"; n="$(wc -l <<< "${t#$'\n'}")"
  _LIFT_T+=$'\n'"(cut here; lines not shown: ${n// /})"
}
lift_typed() {  # <act> <refusal> <what> <why> -> lift_stands for the session's open run
  local r
  bionic_need run.sh session_run; r="$(session_run "$(project_root "$PWD")" "${CLAUDE_CODE_SESSION_ID:-}" 2>/dev/null)"
  case "$r" in 'bound-open '*) lift_stands "${r#* }" "$@" ;; *) LIFT_SAID=""; return 1 ;; esac
}
lift_spend() {
  rm "$_LIFT_F" 2>/dev/null && line_event "$LIFT_PLAN" lifted "act=$LIFT_KEY" "head=$_LIFT_HEAD" "by=$_LIFT_SID" && LIFT_SAID="" RUN_SAID="" \
    && LIFT_USED+="${LIFT_USED:+ }$LIFT_KEY" \
    && printf "lifted once, on the person's yes: %s\n" "$LIFT_KEY" >&2
}
# <codes> -> the refusing caller's next `exit` or `return` with one of them is skipped, so the act goes on past it. Any
# other way out ends the arming and the refusal stands, as it does when the use cannot be logged.
lift_arm() {
  LIFT_ARM="$1"; shopt -s extdebug; set +T
  trap 'if [ -n "$LIFT_ARM" ]; then lift_next "$BASH_COMMAND"; else trap - DEBUG; shopt -u extdebug; fi' DEBUG
}
lift_next() {
  case "$1" in
    "exit "[$LIFT_ARM]|"return "[$LIFT_ARM]) LIFT_ARM=""; ! lift_spend ;;
    exit*|return*|break*|continue*|rc=*) LIFT_ARM="" ;;
  esac
}
