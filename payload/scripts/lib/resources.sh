# payload/scripts/lib/resources.sh — one reader for how much machine there is and how much is left:
#   resources_probe                          what this machine is      (facts)
#   resources_budget <cores> <mem> <disk>    how wide a wave may run   (a ceiling, pure)
#   pressure_level <ceiling>                 how it is doing now       (a live reading)
# Memory is hard and compute soft: over-subscribed memory is a kernel SIGKILL, over-subscribed cores only time. The
# ceiling is derived once from facts and read, never re-derived; pressure only holds or sizes down within it. Every
# constant carries its datum. No floats in bash: constants become hundredths (`_res_hundredths`). bash 3.2.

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

HOLD_LOAD_FACTOR=1.5   # datum: sustained, not a burst

# Pressure bands, constants and never a knob:
BAND_FREE_EMERGENCY_PCT=5   # swapping to stay alive
BAND_FREE_CRITICAL_PCT=12   # swap climbed while free MB read ok
BAND_FREE_WARNING_PCT=25    # above the 44 % idle
BAND_SWAP_CRITICAL_PCT=92   # preceded the kill
BAND_SWAP_WARNING_PCT=80    # 84 % was the real signal
PRESSURE_WINDOW_S=300       # a spike sets no width

# Ring lines before a prune, far above a window's worth.
PRESSURE_RING_MAX_LINES=512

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

# The percentage readings are -1 when unreadable, never 0, so a missing sensor drops out of the bands.

_res_free_pct() {  # free memory %, or -1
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

_res_swap_pct() {  # swap used %, or -1
  if [ -n "${BIONIC_PROBE_SWAP_PCT:-}" ]; then
    printf '%s' "${BIONIC_PROBE_SWAP_PCT}"
    return 0
  fi
  local v=''
  case "$(uname -s 2>/dev/null)" in
    Darwin)
      # by keyword, unit parsed: macOS prints G past a gigabyte
      v="$(sysctl vm.swapusage 2>/dev/null | awk '
        function mb(s,   n, u) {
          n = s; sub(/[A-Za-z]+$/, "", n)
          u = s; sub(/^[0-9.]+/, "", u)
          if (u ~ /^[Gg]/) return (n + 0) * 1024
          if (u ~ /^[Kk]/) return (n + 0) / 1024
          return n + 0
        }
        {
          for (i = 1; i <= NF; i++) {
            if ($i == "total" && $(i + 1) == "=") total = mb($(i + 2))
            if ($i == "used"  && $(i + 1) == "=") used  = mb($(i + 2))
          }
        }
        END {
          if (total == "") exit 1
          if (total + 0 == 0) { printf "0"; exit 0 }
          if (used == "") exit 1
          printf "%d", (used * 100) / total
        }')" || v=''
      ;;
    Linux)
      v="$(awk '
        /^SwapTotal:/ { total = $2 }
        /^SwapFree:/  { free = $2 }
        END {
          if (total == "" || free == "") exit 1
          if (total + 0 == 0) { printf "0"; exit 0 }
          printf "%d", ((total - free) * 100) / total
        }' "${BIONIC_PROBE_PROC:-/proc}/meminfo" 2>/dev/null)" || v=''
      ;;
  esac
  _res_is_uint "$v" || v=-1
  printf '%s' "$v"
}

_res_is_pct() {  # a percentage or -1
  case "${1:-}" in
    -1)          return 0 ;;
    ''|*[!0-9]*) return 1 ;;
    *)           return 0 ;;
  esac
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

# _res_busy_now <span> [nofeed]: busy cores over 60 or 300 seconds, in the domain of `_res_cores`: the load average,
# or under a quota the cgroup own use, since a host load is every tenant's.
_res_busy_now() {
  local q
  if q="$(_res_quota_bound)"; then
    _res_cgroup_busy "$1" "$q" "${2:-}"
    return
  fi
  [ "$1" = 300 ] || { _res_load_1m; return 0; }
  case "$(uname -s 2>/dev/null)" in
    Darwin) sysctl -n vm.loadavg 2>/dev/null | awk '{ print $3 }' ;;
    Linux)  awk '{ print $2 }' "${BIONIC_PROBE_PROC:-/proc}/loadavg" 2>/dev/null ;;
    *)      printf '0' ;;
  esac
}

# _res_load_cores: what the queue decides by. Both figures must leave room, so a burst just ended still counts.
_res_load_cores() {
  if [ -n "${BIONIC_PROBE_BUSY_CORES:-}" ]; then
    printf '%s' "${BIONIC_PROBE_BUSY_CORES}"
    return 0
  fi
  _res_busy_now 60
}

# _res_busy -> `<cores in use> <from> <to>`, the seconds it was measured over; rc 1 and nothing when unknown. Kept in
# `busy` beside the ring, so all who ask within two seconds of <to> read one figure. One asker measures under the claim
# `busy.lock` and the others wait, at most ten seconds. A measuring takes two, so a claim over a minute old is a frozen
# maker's, and a maker that lost its claim writes nothing.
_res_busy() {
  local d l me at='' end=$((SECONDS + 10)) c from to
  if [ -n "${BIONIC_PROBE_BUSY_CORES:-}" ]; then
    to="$(_res_now)"; echo "$BIONIC_PROBE_BUSY_CORES $((to - 2)) $to"
    return
  fi
  bionic_need slots.sh _slots_take_one && bionic_need root.sh bionic_id && bionic_id || return 1
  me="${BIONIC_ID%%.*}" d="$(dirname "$(_pressure_ring_path)")"; l="$d/busy.lock"
  mkdir -p "$d" 2>/dev/null || return 1
  while ! _res_busy_kept "$d"; do
    [ "$SECONDS" -lt "$end" ] || return 1
    [ "$SECONDS" != "$at" ] || { sleep 0.1; continue; }
    at="$SECONDS"
    ! _slots_old "$l" || _slots_drop "$d" "$l"
    _slots_take_one "$d" "$l" "$me" || continue
    # Read again under the claim: the last maker may have kept its figure since.
    _res_busy_kept "$d" || { from="$(_res_now)"; c="$(_res_busy_measure)"; : "${c:=-}"; to="$(_res_now)"; }
    [ "$(_slots_pid_of "$l")" = "$me" ] || continue
    echo "$c $from $to" > "$l/new" && mv "$l/new" "$d/busy"
    rm -rf "$l"
  done
  [ "$c" != - ] && echo "$c $from $to"
}

# _res_busy_kept <dir> -> rc 0 when `busy` there holds a figure still good: its caller's c (`-` unknown), from and to.
_res_busy_kept() {
  { read -r c from to < "$1/busy"; } 2>/dev/null && _res_is_uint "$to" || return 1
  case $(($(_res_now) - to)) in 0|1|2) ;; *) return 1 ;; esac
}

# _res_busy_measure -> the cores in use over the next two seconds, nothing when unread. iostat's first line is the
# average since the machine started. Its columns are three wide and touch at 100, so they are cut by place.
_res_busy_measure() {
  if [ "$(uname -s)" = Darwin ]; then
    iostat -n0 -w 2 -c 2 2>/dev/null | awk -v n="$(_res_host_cores)" '
      !/[a-z]/ { k++; u = substr($0, 1, 3) + substr($0, 4, 3) }
      END { if (k == 2) printf "%.2f", u * n / 100 }'
    return
  fi
  { _res_cpu_used; sleep 2; _res_cpu_used; } | awk 'NR == 2 && $2 > t && $1 >= u { printf "%.2f", ($1 - u) / ($2 - t) } { u = $1; t = $2 }'
}

# _res_cpu_used -> `<processor time used> <time passed>` so far, in one unit: the group's own under a quota, else the
# host's, where time passed is all its ticks over its cores and waiting on a disk is idle.
_res_cpu_used() {
  local p="${BIONIC_PROBE_PROC:-/proc}" u
  if _res_quota_bound >/dev/null; then
    u="$(_res_cgroup_usage "$(_res_cgroup_root)")" && awk -v u="$u" '{ printf "%s %.0f\n", u, $1 * 1e6 }' "$p/uptime"
  else
    awk -v n="$(_res_host_cores)" '$1 == "cpu" { for (i = 2; i <= 9; i++) t += $i; printf "%.0f %.3f\n", t - $5 - $6, t / n; exit }' "$p/stat"
  fi
} 2>/dev/null

# _res_busy_cores -> the cores in use of `_res_busy`; rc 1 and nothing when unknown.
_res_busy_cores() {
  local r; r="$(_res_busy)" && printf '%s' "${r%% *}"
}

# _res_running -> the three programs using the most, each with its cores: names alone, since most programs end between
# two looks of ps and their sum misses them.
_res_running() {
  ps -Ao pcpu=,comm= 2>/dev/null | LC_ALL=C awk '
    { c = $1; $1 = ""; sub(/.*\//, ""); sub(/^ +/, ""); gsub(/[^A-Za-z0-9 ._+-]/, "_"); use[$0] += c }
    END {
      for (i = 1; i <= 3; i++) { m = ""; for (n in use) if (use[n] >= 5 && (m == "" || use[n] > use[m])) m = n
        if (m == "") break; s = s (s == "" ? "" : ", ") sprintf("%s %.1f", m, use[m] / 100); delete use[m] }
      print (s == "" ? "no program stands out" : s) }'
}

_res_busy_cores_5m() {
  if [ -n "${BIONIC_PROBE_BUSY_CORES_5M:-}" ]; then
    printf '%s' "${BIONIC_PROBE_BUSY_CORES_5M}"
    return 0
  fi
  _res_busy_now 300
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

# _res_cgroup_busy <span> <cores> [nofeed] -> cores in use, from usage growth since the ring sample of this host aged
# nearest <span>; a read with no young sample takes one unless `nofeed`. Unknown prints 0.00, rc 1.
_RES_CPU_MIN_S=5   # the rate's error is under a fifth at 5 s
_res_cgroup_busy() {
  local span="$1" cores="$2" root u now ring t g tag a d best='' bu=0 ba=0 newest=-1
  if ! root="$(_res_cgroup_root)" || ! u="$(_res_cgroup_usage "$root")"; then
    printf '0.00'
    return 1
  fi
  now="$(_res_now)"
  _res_is_uint "$now" || { printf '0.00'; return 1; }
  ring="$(_pressure_ring_path)"
  if [ -r "$ring" ]; then
    while IFS='|' read -r t _ _ _ _ g; do
      tag="${g%%@*}"
      [ "$g" = "$tag@$HOSTNAME" ] && _res_is_uint "$tag" && _res_is_uint "$t" || continue
      [ "$t" -le "$now" ] && [ $(( now - t )) -le "$PRESSURE_WINDOW_S" ] || continue
      a=$(( now - t ))
      if [ "$newest" -lt 0 ] || [ "$a" -lt "$newest" ]; then newest="$a"; fi
      [ "$a" -ge "$_RES_CPU_MIN_S" ] && [ "$tag" -le "$u" ] || continue
      d=$(( a > span ? a - span : span - a ))
      if [ -z "$best" ] || [ "$d" -lt "$best" ]; then best="$d" bu="$tag" ba="$a"; fi
    done < "$ring"
  fi
  if [ "${3:-}" != nofeed ] && { [ "$newest" -lt 0 ] || [ "$newest" -ge "$_RES_CPU_MIN_S" ]; }; then
    pressure_sample "$cores" >/dev/null 2>&1 || :
  fi
  if [ -z "$best" ]; then
    printf '0.00'
    return 1
  fi
  d=$(( (u - bu) / (ba * 10000) ))   # hundredths of a core
  printf '%d.%02d' $(( d / 100 )) $(( d % 100 ))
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

# The ring: machine-scoped readings every session appends; `pressure_level` takes their median and stores nothing.
# The rung: clear the whole ceiling, warning half, critical a quarter, emergency 1, rounded up.

_pressure_ring_path() {  # BIONIC_PRESSURE_RING overrides
  if [ -n "${BIONIC_PRESSURE_RING:-}" ]; then
    printf '%s' "${BIONIC_PRESSURE_RING}"
    return 0
  fi
  printf '%s/bionic/pressure.ring' "${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
}

# _pressure_window_lines <ring> <now>: the in-window samples, one rule for the prune and the read.
_pressure_window_lines() {
  local ring="$1" now="$2"
  [ -r "$ring" ] || return 0
  awk -F'|' -v now="$now" -v w="$PRESSURE_WINDOW_S" '
    (NF == 5 || NF == 6) && $1 ~ /^[0-9]+$/ && ($1 + 0) >= (now - w) && ($1 + 0) <= (now + w) { print }
  ' "$ring" 2>/dev/null
}

_pressure_ring_lines() {
  local n
  n="$(wc -l < "$1" 2>/dev/null)" || n=0
  case "${n:-}" in ''|*[!0-9\ \	]*) n=0 ;; esac
  printf '%s' "$(( n + 0 ))"
}

# pressure_sample [<cores>]: the one writer, one O_APPEND line a sample; a prune past PRESSURE_RING_MAX_LINES is
# renamed only if no line came meanwhile, so the ring is never shorter than the window.
pressure_sample() {
  local cores="${1:-}"
  [ -n "$cores" ] || cores="$(_res_cores)"
  if ! _res_is_uint "$cores" || [ "$cores" -lt 1 ]; then
    printf 'pressure_sample: need <cores> as a positive integer, got: %s\n' "${1:-}" >&2
    return 2
  fi

  local ring now free_pct swap_pct busy dir tmp
  ring="$(_pressure_ring_path)"
  now="$(_res_now)"
  if ! _res_is_uint "$now"; then
    printf 'pressure_sample: unreadable clock, got: %s\n' "${now:-}" >&2
    return 2
  fi

  free_pct="$(_res_free_pct)"
  swap_pct="$(_res_swap_pct)"
  busy="$(_res_busy_now 60 nofeed)"
  _res_is_pct "$free_pct" || free_pct=-1
  _res_is_pct "$swap_pct" || swap_pct=-1
  case "${busy:-}" in ''|*[!0-9.]*) busy=0 ;; esac

  dir="$(dirname "$ring")"
  if ! mkdir -p "$dir" 2>/dev/null; then
    printf 'pressure_sample: cannot create the ring directory %s\n' "$dir" >&2
    return 2
  fi
  local cg='' u
  if _res_quota_bound >/dev/null && u="$(_res_cgroup_usage "$(_res_cgroup_root)")"; then
    cg="|$u@$HOSTNAME"
  fi
  printf '%s|%s|%s|%s|%s%s\n' "$now" "$free_pct" "$swap_pct" "$busy" "$cores" "$cg" >> "$ring" || {
    printf 'pressure_sample: cannot append to %s\n' "$ring" >&2
    return 2
  }

  local n1 n2
  n1="$(_pressure_ring_lines "$ring")"
  [ "$n1" -gt "$PRESSURE_RING_MAX_LINES" ] || return 0

  tmp="$(mktemp "${dir}/pressure.ring.prune.XXXXXX" 2>/dev/null)" || return 0
  [ -n "$tmp" ] || return 0
  if _pressure_window_lines "$ring" "$now" > "$tmp" 2>/dev/null; then
    n2="$(_pressure_ring_lines "$ring")"
    if [ "$n2" -eq "$n1" ]; then
      mv -f "$tmp" "$ring" 2>/dev/null || rm -f "$tmp"
    else
      rm -f "$tmp"
    fi
  else
    rm -f "$tmp"
  fi
  return 0
}

# pressure_level <ceiling> -> the rung on stdout, its reasons on stderr; samples once on an empty ring. An even count
# takes the higher middle band.
pressure_level() {
  local ceiling="${1:-}"
  if ! _res_is_uint "$ceiling" || [ "$ceiling" -lt 1 ]; then
    printf 'pressure_level: need <ceiling> as a positive integer, got: %s\n' "${1:-}" >&2
    return 2
  fi

  local ring now lines
  ring="$(_pressure_ring_path)"
  now="$(_res_now)"
  _res_is_uint "$now" || now=0
  lines="$(_pressure_window_lines "$ring" "$now")"
  if [ -z "$lines" ]; then
    pressure_sample >/dev/null 2>&1
    now="$(_res_now)"
    _res_is_uint "$now" || now=0
    lines="$(_pressure_window_lines "$ring" "$now")"
  fi

  local n=0 ranks=''
  if [ -n "$lines" ]; then
    ranks="$(printf '%s\n' "$lines" | LC_ALL=C awk -F'|' \
      -v fe="$BAND_FREE_EMERGENCY_PCT" -v fc="$BAND_FREE_CRITICAL_PCT" \
      -v fw="$BAND_FREE_WARNING_PCT"   -v sc="$BAND_SWAP_CRITICAL_PCT" \
      -v sw="$BAND_SWAP_WARNING_PCT"   -v lf="$HOLD_LOAD_FACTOR" '
      # -1 is unreadable: guarded, so a missing sensor drops out
      function ispct(v) { return (v == "-1") || (v ~ /^[0-9]+$/) }
      $0 == "" { next }
      !ispct($2) || !ispct($3) { next }
      $4 == "" || $4 !~ /^[0-9.]+$/ { next }
      $5 !~ /^[0-9]+$/ || ($5 + 0) < 1 { next }
      {
        f = $2 + 0; s = $3 + 0; l = $4 + 0; c = $5 + 0
        if (f >= 0 && f < fe)                                  { print 3; next }
        if ((f >= 0 && f < fc) || (s >= 0 && s >= sc))         { print 2; next }
        if ((f >= 0 && f < fw) || (s >= 0 && s >= sw) || (l > c * lf)) { print 1; next }
        print 0
      }
    ')" || ranks=""
    n="$(printf '%s' "$ranks" | grep -c . 2>/dev/null)" || n=0
    case "${n:-}" in ''|*[!0-9]*) n=0 ;; esac
  fi

  # No evidence degrades to clear.
  local rank=0
  if [ "$n" -gt 0 ]; then
    rank="$(printf '%s' "$ranks" | sort -n | awk -v k="$n" 'NR == int(k / 2) + 1 { print; exit }')"
  fi
  case "${rank:-0}" in 0|1|2|3) : ;; *) rank=0 ;; esac

  local band rung
  case "$rank" in
    3) band=emergency; rung=1 ;;
    2) band=critical;  rung=$(( (ceiling + 3) / 4 )) ;;
    1) band=warning;   rung=$(( (ceiling + 1) / 2 )) ;;
    *) band=clear;     rung="$ceiling" ;;
  esac
  if [ "$rung" -lt 1 ]; then rung=1; fi
  if [ "$rung" -gt "$ceiling" ]; then rung="$ceiling"; fi

  printf 'rung=%s/%s band=%s samples=%s\n' "$rung" "$ceiling" "$band" "$n" >&2
  printf '%s\n' "$rung"
}

