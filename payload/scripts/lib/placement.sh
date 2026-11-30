# payload/scripts/lib/placement.sh — the one reader of where a command runs. It adds no grammar of its
# own: the reading is cmd-class.sh's awk program in `mode=place`, over that program's segment parse, so
# quoted text and heredoc bodies are invisible to it by construction.
#
#   cmd_place <command> <cwd> [<target>]
#
#   <command>  the Bash tool call's text.  <cwd>  the absolute directory the call stands in.
#   <target>   `suite` for the first suite-class segment; any other word for the first segment whose
#              command word (after cmd-class's leading strip, folded: `GIT` is git) is that word;
#              omitted for the end of the command, where the shell stands after its last segment.
#
#     0  one line: the absolute directory the target runs in, `.` and `..` folded, no trailing slash.
#     1  one line: `moving <segment>`, the unsure move ahead of the target with no absolute literal cd
#        after it, blanks collapsed; a target whose own text moves names itself.
#     2  nothing on stdout: <cwd> is missing or not absolute (one line on stderr).
#     3  nothing on stdout: no segment carries the named <target>.
#
#   A READABLE MOVE is `cd` (a `{` opener in front at most) with no option and at most one operand,
#   `--` allowed, redirections ignored, the operand a literal: a bare or quoted word with nothing to
#   expand, `~` or `~/…`, or none (HOME). A PINNED VARIABLE is cmd-class's: one standalone `V=<literal>`
#   segment closed by `;`, `&&` or a newline, not opened by `||` or a pipe, V's only assignment, reaching
#   the cd, in a command with no function, eval or source; a `for` list is never read.
#   ITS REACH IS SURE when the cd sits in the target's subshell group and compound branch or an
#   enclosing one, is not behind `||` or a pipe, not piped on or backgrounded, behind `&&` only when
#   `&&` runs unbroken to the target, and the target is not on its `||` branch. For the end of the
#   command a cd behind `&&` is sure only when every link ahead of it on that run is a literal cd.
#   EVERY OTHER MOVE LOSES THE PLACE (pushd, popd, `X=1 cd`, `if cd`, `! cd`, `command cd`, `eval cd`,
#   `sh -c 'cd …'`); an absolute literal cd after it anchors it again, a relative one does not. No
#   filesystem is touched. One awk reading, whatever the command's length.
#
# Loads cmd-class.sh; a library that cannot load leaves cmd_place undefined and the source returns 1,
# so a caller can fail closed.
#
# BASH 3.2. [WALL: tests/placement.test.sh]

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need cmd-class.sh _cmd_class_awk || return 1

cmd_place() {  # <command> <cwd> [<target>] -> the tree (rc 0), `moving <segment>` (rc 1); rc 2 bad cwd, rc 3 no such target
  case "${2-}" in
    /*) : ;;
    *) printf 'cmd_place: the cwd must be an absolute path, got: %s\n' "${2-}" >&2; return 2 ;;
  esac
  printf '%s' "${1-}" | _CMD_PLACE_CWD="$2" _CMD_PLACE_TARGET="${3-}" _CMD_SCRIPT_CWD="$2" _cmd_class_awk place
}
