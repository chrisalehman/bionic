# tests/lib/maker-stop.sh — a maker that cannot make what it was asked for stops the suite that asked.
# A maker that failed prints no path, and the take runs in a command substitution, so its own `exit` ends only that child.
# maker_stop <maker> <why> prints `<maker>: <why>; the suite stops` on stderr, sends USR2 to the shell that loaded this file
# (trapped as `exit 1`, so the sandbox is removed and the runner reads a failed suite), sends PIPE to every other process under
# that shell (found by walking parents, never a group), and exits 1. Loaded once: only the first shell holds the trap.
if [ -z "${MAKER_STOP_SHELL:-}" ] || ! declare -F maker_stop >/dev/null 2>&1; then
  # The loading shell's own id: bash 3.2 has no BASHPID, and $$ names the top shell even in a subshell.
  MAKER_STOP_SHELL="$(exec /bin/sh -c 'echo "$PPID"')"
  trap 'exit 1' USR2
  maker_stop() {
    printf '%s: %s; the suite stops\n' "$1" "$2" >&2
    local me pids
    me="$(exec /bin/sh -c 'echo "$PPID"')"
    pids="$(ps -A -o pid= -o ppid= 2>/dev/null | awk -v top="$MAKER_STOP_SHELL" -v me="$me" '
      { up[$1] = $2 }
      END {
        for (p in up) {
          if (p == top || p == me || p + 0 <= 1) continue
          q = p
          while (q in up && q != top && q != me && q + 0 > 1) q = up[q]
          if (q == top) print p
        }
      }')"
    kill -USR2 "$MAKER_STOP_SHELL" 2>/dev/null
    # shellcheck disable=SC2086
    [ -z "$pids" ] || kill -PIPE $pids 2>/dev/null
    exit 1
  }
fi
