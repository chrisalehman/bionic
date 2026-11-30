# tests/lib/wait.sh — the bounded poll a suite waits on a condition with.
#     . "$(dirname "$0")/lib/wait.sh"
# wait_ticks <ticks> <tick-seconds> <command>… — rc 0 once the command succeeds, rc 1 after <ticks> ticks without it.
#   Tried at once, then after every tick, in THIS shell; the ceiling is <ticks> × <tick-seconds>.
# wait_for <seconds> <command>… — wait_ticks at a 0.05 s tick, the ceiling in whole seconds.
wait_ticks() {
  local n="$1" t="$2" i=0
  shift 2
  until "$@"; do
    [ "$i" -lt "$n" ] || return 1
    i=$((i + 1)); sleep "$t"
  done
  return 0
}

wait_for() {
  local i=0 lim=$(( $1 * 20 ))
  shift
  until "$@"; do
    i=$((i + 1)); [ "$i" -lt "$lim" ] || return 1
    sleep 0.05
  done
  return 0
}
