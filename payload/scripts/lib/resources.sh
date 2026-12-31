# payload/scripts/lib/resources.sh — one reader for how much machine there is and how much is left:
#   resources_probe                          what this machine is      (facts)
#   resources_budget <cores> <mem> <disk>    how wide a wave may run   (a ceiling, pure)
#   _res_used_pct, _res_busy                 how it is doing now       (live readings, judged in lib/gate.sh alone)
# Memory is hard and compute soft: over-subscribed memory is a kernel SIGKILL, over-subscribed cores only time. The
# ceiling is derived once from facts and read, never re-derived. Every constant carries its datum.
# No floats in bash: constants become hundredths (`_res_hundredths`). bash 3.2.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
# time.sh is soft: a copy read away from its directory still loads.
bionic_need time.sh _time_epoch || :

MEM_RESERVE_GB=2       # datum: tests/run.sh:83-89, 8 GB killed at ~188 MB free

MEM_PER_SUITE_GB=1.2   # datum: 6 GB over 7 suites at the kill, with headroom

CORES_PER_SUITE=1.61   # measured 2026-09-03 at BIONIC_TEST_JOBS=18, user+sys/wall over
                       # tests/run.sh at 97afec9: 784.84 s / 487.38 s

# _res_suite_cores: the cores the gate promises a run.
_res_suite_cores() { printf '%s\n' "$CORES_PER_SUITE"; }

DISK_PER_TREE_GB=0.5   # datum: a checkout is under 100 MB

WRITERS_EXTRA=4        # datum: writers 22 to suites 18, by hand

TEST_JOBS_MIN=4        # datum: the 8 GB width with headroom
TEST_JOBS_MAX=24       # datum: three times the default 8

WORKTREES_MIN=2        # datum: the tree landing and the next
WORKTREES_MAX=32       # datum: a sprawl guard

WRITERS_MIN=2          # datum: one writer is no fan-out
WRITERS_MAX=32         # datum: the returns one reader can read

_res_hundredths() {  # <decimal> -> hundredths ("1.2" -> 120)
  local v="$1" int frac
  case "$v" in
    *.*) int="${v%%.*}"; frac="${v#*.}" ;;
    *)   int="$v";       frac="" ;;
  esac
  [ -n "$int" ] || int=0
  frac="${frac}00"
  frac="${frac:0:2}"
  # 10# forces base ten: "08" is no octal literal.
  printf '%s' "$(( int * 100 + 10#$frac ))"
}

_res_clamp() {  # <n> <min> <max>
  local n="$1"
  [ "$n" -lt "$2" ] && n="$2"
  [ "$n" -gt "$3" ] && n="$3"
  printf '%s' "$n"
}

_res_is_uint() {  # <string> -> 0 for a non-negative integer
  case "${1:-}" in
    ''|*[!0-9]*) return 1 ;;
    *)           return 0 ;;
  esac
}


_res_load_1m() {
  if [ -n "${BIONIC_PROBE_LOAD_1M:-}" ]; then
    printf '%s' "${BIONIC_PROBE_LOAD_1M}"
    return 0
  fi
  case "$(uname -s 2>/dev/null)" in
    Darwin) sysctl -n vm.loadavg 2>/dev/null | awk '{ print $2 }' ;;
    Linux)  awk '{ print $1 }' "${BIONIC_PROBE_PROC:-/proc}/loadavg" 2>/dev/null ;;
    *)      printf '0' ;;
  esac
}

_res_free_pct() {  # free memory %, or -1 when unreadable, never 0
  if [ -n "${BIONIC_PROBE_FREE_PCT:-}" ]; then
    printf '%s' "${BIONIC_PROBE_FREE_PCT}"
    return 0
  fi
  local v=''
  case "$(uname -s 2>/dev/null)" in
    Darwin)
      v="$(memory_pressure 2>/dev/null | awk '
        /System-wide memory free percentage:/ { line = $0 }
        END {
          if (line == "") exit 1
          sub(/.*percentage:[ \t]*/, "", line)
          sub(/%.*/, "", line)
          if (line !~ /^[0-9]+$/) exit 1
          printf "%d", line + 0
        }')" || v=''
      ;;
    Linux)
      v="$(awk '
        /^MemTotal:/     { total = $2 }
        /^MemAvailable:/ { avail = $2 }
        END {
          if (total == "" || total + 0 == 0 || avail == "") exit 1
          printf "%d", (avail * 100) / total
        }' "${BIONIC_PROBE_PROC:-/proc}/meminfo" 2>/dev/null)" || v=''
      ;;
  esac
  _res_is_uint "$v" || v=-1
  printf '%s' "$v"
}

# _res_cores: the host count, at least 1, bounded by a cgroup CPU quota; a planted count only by a planted root.
_res_cores() {
  local q
  if q="$(_res_quota_bound)"; then printf '%s' "$q"; else _res_host_cores; fi
}

_res_host_cores() {
  local c=''
  if [ -n "${BIONIC_PROBE_CORES:-}" ]; then
    printf '%s' "${BIONIC_PROBE_CORES}"
    return 0
  fi
  case "$(uname -s 2>/dev/null)" in
    Darwin) c="$(sysctl -n hw.ncpu 2>/dev/null)" ;;
    Linux)  c="$(nproc 2>/dev/null)" ;;
  esac
  if ! _res_is_uint "$c" || [ "$c" -lt 1 ]; then c=1; fi
  printf '%s' "$c"
}

_res_cgroup_root() {
  if [ -n "${BIONIC_PROBE_CGROUP:-}" ]; then
    printf '%s' "${BIONIC_PROBE_CGROUP}"
    return 0
  fi
  [ -z "${BIONIC_PROBE_CORES:-}" ] && [ -d /sys/fs/cgroup ] || return 1
  [ "$(uname -s 2>/dev/null)" = Linux ] || return 1
  printf '/sys/fs/cgroup'
}

# _res_quota_bound: the quota CPUs when under the host count, else rc 1.
_res_quota_bound() {
  local root q c
  root="$(_res_cgroup_root)" && q="$(_res_cpu_quota "$root")" || return 1
  c="$(_res_host_cores)"
  _res_is_uint "$c" && [ "$q" -lt "$c" ] || return 1
  printf '%s' "$q"
}

# _res_cpu_quota <cgroup root> -> ceil(quota / period), at least 1, from v2 or v1 files; rc 1 with no quota.
_res_cpu_quota() {
  local q='' p=''
  if [ -r "$1/cpu.max" ]; then
    { read -r q p < "$1/cpu.max"; } 2>/dev/null
  elif [ -r "$1/cpu/cpu.cfs_quota_us" ]; then
    { read -r q < "$1/cpu/cpu.cfs_quota_us"; read -r p < "$1/cpu/cpu.cfs_period_us"; } 2>/dev/null
  else
    return 1
  fi
  _res_is_uint "$q" && _res_is_uint "$p" && [ "$p" -gt 0 ] || return 1
  q=$(( (q + p - 1) / p ))
  [ "$q" -ge 1 ] || q=1
  printf '%s' "$q"
}

# _res_now: BIONIC_NOW_FILE, read each call, outranks `time_now`.
_res_now() {
  local t=''
  if [ -n "${BIONIC_NOW_FILE:-}" ]; then
    t="$(awk 'NR == 1 { print $1; exit }' "${BIONIC_NOW_FILE}" 2>/dev/null)"
    if _res_is_uint "$t"; then
      printf '%s' "$t"
      return 0
    fi
  fi
  time_now
}

# The gate decides in shares of the machine; every reading honours a pin, BIONIC_PROBE_PROC every `/proc` read.
_res_used_pct() {
  if [ -n "${BIONIC_PROBE_USED_PCT:-}" ]; then
    printf '%s' "${BIONIC_PROBE_USED_PCT}"
    return 0
  fi
  local f
  f="$(_res_free_pct)"
  if _res_is_uint "$f" && [ "$f" -le 100 ]; then
    printf '%s' "$(( 100 - f ))"
  else
    printf '%s' "-1"
  fi
}

ROOM_FIGURE_AGE=30     # seconds a yes on room may look back: the gate charges its own runs and places in full on top of
                       # any reading, so an older figure can miss only another program starting or stopping

# _res_busy [kept] [<seconds>|fresh] -> `<cores in use> <from> <to> <by>`; rc 1 unknown, or with `kept` when a figure would
# have to be measured. The asker says how old a figure it takes, 2 s when it says nothing; `fresh`, only one `_res_busy_waited`.
# One asker measures, under the claim `busy.lock`, and keeps its figure in `_res_busy_dir`/busy, <by> on a second line: the
# command that waited for the reading, none where nobody says, `-` for one begun in the background.
_res_busy() {
  local d l me at='' end=$((SECONDS + 10)) c from to by kept='' age
  [ "${1:-}" != kept ] || { kept=1; shift; }
  age="${1:-2}"
  [ "${_RES_BUSY_ONCE:-}" != - ] || return 1
  if [ -n "${BIONIC_PROBE_BUSY_CORES:-}" ]; then
    to="$(_res_now)"; echo "${_RES_BUSY_ONCE:-$BIONIC_PROBE_BUSY_CORES $((to - 2)) $to}"
    return
  fi
  d="$(_res_busy_dir)"; l="$d/busy.lock"
  if ! _res_busy_kept; then
    [ -z "$kept" ] && bionic_need gate.sh _gate_steal && bionic_need root.sh bionic_id && bionic_id || return 1
    me="${BIONIC_ID%%.*}"
    mkdir -p "$d" 2>/dev/null || return 1
  fi
  while ! _res_busy_kept; do
    [ "$SECONDS" -lt "$end" ] || return 1
    [ "$SECONDS" != "$at" ] || { sleep 0.1; continue; }
    at="$SECONDS"
    _slots_claim "$l" "$me" || { _gate_stale "$l" && _gate_steal "$l"; continue; }
    # The last maker may have kept its figure since the look.
    _res_busy_kept || { from="$(_res_now)"; c="$(_res_busy_measure)"; : "${c:=-}"; to="$(_res_now)"; by="${_RES_BUSY_BY:-$$}"; }
    [ "$(_slots_pid_of "$l")" = "$me" ] || continue
    printf '%s\n%s\n' "$c $from $to" "$by" > "$l/new" && mv "$l/new" "$d/busy"
    rm -rf "$l"
  done
  [ "$c" != - ] && echo "$c $from $to $by"
}

_res_busy_dir() { printf '%s' "${BIONIC_BUSY_DIR:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}/bionic}"; }

# _res_asked: marks when this command first asked for room. In the main shell, or each `$( )` would mark its own.
_res_asked() { [ -n "${_RES_ASKED:-}${BIONIC_PROBE_BUSY_CORES:-}" ] || _RES_ASKED="$(_res_now)"; }

# _res_busy_waited <by> <from> -> 0 for a reading this command waited for, or another began after this one asked. One begun
# in the background holds its starter's own work, so it is neither.
_res_busy_waited() {
  [ -n "${BIONIC_PROBE_BUSY_CORES:-}" ] || [ "$1" = $$ ] || { [ "$1" != - ] && [ "$2" -gt "${_RES_ASKED:-$2}" ]; }
}

# _res_busy_once: the figure every later ask of this shell for room is given. A caller that asks several times over takes it
# first, or it would wait for a measuring each time the kept figure lapsed.
_res_busy_once() { _res_asked; [ -n "${_RES_BUSY_ONCE:-}" ] || _RES_BUSY_ONCE="$(_res_busy "$ROOM_FIGURE_AGE" || echo -)"; }

# _res_busy_begin: a reading begun in the background, for a command that will ask for room further on: that ask waits only for
# what is left of it. It holds none of its starter's output, so no host waits for it.
_res_busy_begin() {
  local d c from to by age="$ROOM_FIGURE_AGE"
  [ -z "${BIONIC_PROBE_BUSY_CORES:-}" ] && bionic_need gate.sh _gate_stale || return 0
  d="$(_res_busy_dir)"
  ! _res_busy_kept && { [ ! -e "$d/busy.lock" ] || _gate_stale "$d/busy.lock"; } || return 0
  ( trap - EXIT; _RES_BUSY_BY=-; _res_busy "$age" ) </dev/null >/dev/null 2>&1 76>&- 77>&- 78>&- &
  disown "$!" 2>/dev/null || :
}

# _res_busy_kept -> rc 0 with a figure good at the caller's age in its c (`-` unknown), from, to and by: this shell's own, unless
# the command has waited for one since, else the one in the caller's d.
_res_busy_kept() {
  local f='' b='' now
  { read -r f; read -r b; } 2>/dev/null < "$d/busy"
  now="$(_res_now)"
  { [ "$b" != $$ ] && _res_busy_good "${_RES_BUSY_ONCE:-}"; } || _res_busy_good "$f $b"
} 2>/dev/null
_res_busy_good() {  # <figure>
  local lim="$age"
  read -r c from to by <<< "$1"
  _res_is_uint "$to" || return 1
  if [ "$age" = fresh ]; then _res_busy_waited "$by" "$from" || return 1; lim="$ROOM_FIGURE_AGE"; fi
  [ "$by" != - ] || [ "$lim" -gt 2 ] || return 1
  [ "$c" != - ] || lim=2
  [ "$to" -le "$now" ] && [ $((now - to)) -le "$lim" ]
}

# iostat's first line is the average since the start; its columns touch at 100, so they are cut by place.
_res_busy_measure() {
  if [ "$(uname -s)" = Darwin ]; then
    iostat -n0 -w 2 -c 2 2>/dev/null | awk -v n="$(_res_host_cores)" '
      !/[a-z]/ { k++; u = substr($0, 1, 3) + substr($0, 4, 3) } END { if (k == 2) printf "%.2f", u * n / 100 }'
    return
  fi
  { _res_cpu_used; sleep 2; _res_cpu_used; } | awk 'NR == 2 && $2 > t && $1 >= u { printf "%.2f", ($1 - u) / ($2 - t) } { u = $1; t = $2 }'
}

# _res_cpu_used -> `<processor time used> <time passed>` in one unit; waiting on a disk is idle.
_res_cpu_used() {
  local p="${BIONIC_PROBE_PROC:-/proc}" u
  if _res_quota_bound >/dev/null; then
    u="$(_res_cgroup_usage "$(_res_cgroup_root)")" && awk -v u="$u" '{ printf "%s %.0f\n", u, $1 * 1e6 }' "$p/uptime"
  else
    awk -v n="$(_res_host_cores)" '$1 == "cpu" { for (i = 2; i <= 9; i++) t += $i; printf "%.0f %.3f\n", t - $5 - $6, t / n }' "$p/stat"
  fi
} 2>/dev/null

_res_busy_cores() {
  local r; r="$(_res_busy)" && echo "${r%% *}"
}

# _res_running -> the three largest programs. Most end between two looks of ps, so its sum is not the cores in use.
_res_running() {
  ps -Ao pcpu=,comm= 2>/dev/null | LC_ALL=C awk '
    { c = $1; $1 = ""; sub(/.*\//, ""); sub(/^ +/, ""); gsub(/[^A-Za-z0-9 ._+-]/, "_"); use[$0] += c }
    END {
      for (i = 1; i <= 3; i++) { m = ""; for (n in use) if (use[n] >= 5 && (m == "" || use[n] > use[m])) m = n
        if (m == "") break; s = s (s == "" ? "" : ", ") sprintf("%s %.1f", m, use[m] / 100); delete use[m] }
      print (s == "" ? "no program stands out" : s) }'
}

# _res_cgroup_usage <cgroup root> -> CPU microseconds so far; rc 1 unreadable.
_res_cgroup_usage() {
  local k v=''
  if [ -r "$1/cpu.stat" ]; then
    while read -r k v; do
      [ "$k" = usage_usec ] || continue
      _res_is_uint "$v" || return 1
      printf '%s' "$v"
      return 0
    done < "$1/cpu.stat"
    return 1
  fi
  [ -r "$1/cpuacct/cpuacct.usage" ] || return 1
  { read -r v < "$1/cpuacct/cpuacct.usage"; } 2>/dev/null
  _res_is_uint "$v" || return 1
  printf '%s' "$(( v / 1000 ))"
}

# resources_probe -> `cores=<n> mem_gb=<n> disk_free_gb=<n> load_1m=<f> os=<darwin|linux>`, read by key.
resources_probe() {
  local os cores mem_gb disk_free_gb load_1m

  case "$(uname -s 2>/dev/null)" in
    Darwin) os=darwin ;;
    Linux)  os=linux  ;;
    *)      os=unknown ;;
  esac

  case "$os" in
    darwin)
      cores="$(sysctl -n hw.ncpu 2>/dev/null)"
      mem_gb="$(sysctl -n hw.memsize 2>/dev/null)"
      _res_is_uint "$mem_gb" && mem_gb=$(( mem_gb / 1073741824 )) || mem_gb=0
      # -P: one line per filesystem
      disk_free_gb="$(df -Pg . 2>/dev/null | tail -1 | awk '{ print $4 }')"
      ;;
    linux)
      cores="$(nproc 2>/dev/null)"
      mem_gb="$(awk '/^MemTotal:/ { printf "%d", ($2 + 524288) / 1048576 }' "${BIONIC_PROBE_PROC:-/proc}/meminfo" 2>/dev/null)"
      disk_free_gb="$(df -BG -P . 2>/dev/null | tail -1 | awk '{ v = $4; sub(/G$/, "", v); print v }')"
      ;;
    *)
      cores=1; mem_gb=1; disk_free_gb=0
      ;;
  esac

  load_1m="$(_res_load_1m)"

  # An unread fact answers a safe one, never empty.
  _res_is_uint "$cores"        || cores=1
  [ "$cores" -ge 1 ]           || cores=1
  _res_is_uint "$mem_gb"       || mem_gb=1
  [ "$mem_gb" -ge 1 ]          || mem_gb=1
  _res_is_uint "$disk_free_gb" || disk_free_gb=0
  case "${load_1m:-}" in
    ''|*[!0-9.]*) load_1m=0 ;;
  esac

  printf 'cores=%s mem_gb=%s disk_free_gb=%s load_1m=%s os=%s\n' \
    "$cores" "$mem_gb" "$disk_free_gb" "$load_1m" "$os"
}


# resources_budget <cores> <mem_gb> <disk_free_gb> -> `writers=<n> suites=<n> worktrees=<n> test_jobs=<n>`. Pure.
#   suites    = max(1, min(floor((mem_gb − MEM_RESERVE_GB) / MEM_PER_SUITE_GB), floor(cores / CORES_PER_SUITE)))
#   test_jobs = clamp(cores, TEST_JOBS_MIN, TEST_JOBS_MAX)
#   worktrees = clamp(floor(disk_free_gb / DISK_PER_TREE_GB), WORKTREES_MIN, WORKTREES_MAX)
#   writers   = clamp(suites + WRITERS_EXTRA, WRITERS_MIN, WRITERS_MAX)
resources_budget() {
  if [ "$#" -ne 3 ]; then
    printf 'resources_budget: need <cores> <mem_gb> <disk_free_gb>, got %s argument(s)\n' "$#" >&2
    return 2
  fi
  local cores="$1" mem_gb="$2" disk_gb="$3"
  local a
  for a in "$cores" "$mem_gb" "$disk_gb"; do
    if ! _res_is_uint "$a"; then
      printf 'resources_budget: not a non-negative integer: %s\n' "$a" >&2
      return 2
    fi
  done

  local mem_avail=$(( mem_gb - MEM_RESERVE_GB ))
  [ "$mem_avail" -lt 0 ] && mem_avail=0

  local per_suite per_core per_tree
  per_suite="$(_res_hundredths "$MEM_PER_SUITE_GB")"
  per_core="$(_res_hundredths "$CORES_PER_SUITE")"
  per_tree="$(_res_hundredths "$DISK_PER_TREE_GB")"
  if [ "$per_suite" -le 0 ] || [ "$per_core" -le 0 ] || [ "$per_tree" -le 0 ]; then
    printf 'resources_budget: a per-unit constant is zero or negative; refusing to divide\n' >&2
    return 2
  fi

  local mem_term=$(( mem_avail * 100 / per_suite ))
  local cpu_term=$(( cores * 100 / per_core ))
  local suites="$mem_term"
  [ "$cpu_term" -lt "$suites" ] && suites="$cpu_term"
  [ "$suites" -lt 1 ] && suites=1

  local worktrees test_jobs writers
  worktrees="$(_res_clamp "$(( disk_gb * 100 / per_tree ))" "$WORKTREES_MIN" "$WORKTREES_MAX")"
  test_jobs="$(_res_clamp "$cores" "$TEST_JOBS_MIN" "$TEST_JOBS_MAX")"
  writers="$(_res_clamp "$(( suites + WRITERS_EXTRA ))" "$WRITERS_MIN" "$WRITERS_MAX")"

  printf 'writers=%s suites=%s worktrees=%s test_jobs=%s\n' \
    "$writers" "$suites" "$worktrees" "$test_jobs"
}
