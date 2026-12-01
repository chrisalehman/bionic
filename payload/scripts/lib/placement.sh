# payload/scripts/lib/placement.sh — the one reader of where a command runs: cmd-class.sh's awk in `mode=place`, over
# its segment parse, so quoted text and heredoc bodies are invisible to it. No filesystem is touched.
#
#   cmd_place <command> <cwd> [<target>]: <target> is `suite` (the first suite-class segment), a command word after
#   cmd-class's leading strip (folded: `GIT` is git), or none (where the shell stands after the last segment).
#     0  one line, the absolute directory the target runs in, `.` and `..` folded, no trailing slash
#     1  one line, `moving <segment>`: the unsure move ahead of the target (or the target's own) no later absolute cd
#        anchors, blanks collapsed
#     2  <cwd> is not absolute, one line on stderr      3  no segment carries <target>
#
#   A READABLE MOVE is `cd` (a `{` opener in front at most), no option, `--` allowed, redirections ignored, at most one
#   literal operand (a word with nothing to expand, `~`, `~/…`, or none) or a PINNED VARIABLE: one standalone
#   `V=<literal>` segment closed by `;`, `&&` or a newline, not opened by `||` or a pipe, V's only assignment, in a
#   command with no function, eval or source; a `for` list is never read. ITS REACH IS SURE when the cd is in the
#   target's group and branch or an enclosing one, not behind `||` or a pipe, not piped on or backgrounded, behind
#   `&&` only when `&&` runs unbroken to the target, the target not on its `||` branch; for the end, every link before
#   it a literal cd. EVERY OTHER MOVE LOSES THE PLACE (pushd, popd, `X=1 cd`, `if cd`, `! cd`, `command cd`, `eval cd`,
#   `sh -c 'cd …'`) until an absolute literal cd anchors it again.
#
# A cmd-class.sh that cannot load leaves cmd_place undefined and the source returns 1, so a caller fails closed.
#
# BASH 3.2. [WALL: tests/placement.test.sh]

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need cmd-class.sh _cmd_class_awk || return 1

cmd_place() {
  case "${2-}" in
    /*) : ;;
    *) printf 'cmd_place: the cwd must be an absolute path, got: %s\n' "${2-}" >&2; return 2 ;;
  esac
  printf '%s' "${1-}" | _CMD_PLACE_CWD="$2" _CMD_PLACE_TARGET="${3-}" _CMD_SCRIPT_CWD="$2" _cmd_class_awk place
}
