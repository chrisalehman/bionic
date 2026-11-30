#!/bin/bash
# payload/scripts/lib/time.sh — an instant, read once. An instant is `YYYY-MM-DDTHH:MM:SSZ`, twenty characters, UTC,
# the shape every bionic record writes; anything else is no instant. Each function states its contract where it is
# defined. `_TIME_ISO_AWK` is the same reading as awk, prefixed to a program that reads many instants in one pass:
# `iso2epoch(s)` is the epoch, -1 for no instant.
#
# The range is the one `date` kept: month 1-12, day 1-31, hour 0-23, minute 0-59, second 0-60; a day past its month's
# end and second 60 carry forward, as `date -j -f` does. Leap seconds are not counted. The arithmetic is Howard
# Hinnant's days-from-civil in POSIX awk, with no interval expressions, which macOS awk lacks.
#
# Sourced, never executed; bash 3.2.

# A field like "08" is read by awk as decimal eight, never as octal, so no leading zero needs stripping.
_TIME_ISO_AWK='
function alldig(s,   i, c) {
  if (length(s) == 0) return 0
  for (i = 1; i <= length(s); i++) { c = substr(s, i, 1); if (c < "0" || c > "9") return 0 }
  return 1
}
function days_from_civil(y, m, d,   era, yoe, doy, doe) {
  if (m <= 2) y = y - 1
  era = int((y >= 0 ? y : y - 399) / 400)
  yoe = y - era * 400
  doy = int((153 * (m + (m > 2 ? -3 : 9)) + 2) / 5) + d - 1
  doe = yoe * 365 + int(yoe / 4) - int(yoe / 100) + doy
  return era * 146097 + doe - 719468
}
function iso2epoch(s,   y, mo, d, h, mi, se) {
  if (length(s) != 20 || substr(s, 20, 1) != "Z") return -1
  if (substr(s, 5, 1) != "-" || substr(s, 8, 1) != "-") return -1
  if (substr(s, 11, 1) != "T" || substr(s, 14, 1) != ":" || substr(s, 17, 1) != ":") return -1
  if (!alldig(substr(s, 1, 4)) || !alldig(substr(s, 6, 2)) || !alldig(substr(s, 9, 2))) return -1
  if (!alldig(substr(s, 12, 2)) || !alldig(substr(s, 15, 2)) || !alldig(substr(s, 18, 2))) return -1
  y = substr(s, 1, 4) + 0; mo = substr(s, 6, 2) + 0; d = substr(s, 9, 2) + 0
  h = substr(s, 12, 2) + 0; mi = substr(s, 15, 2) + 0; se = substr(s, 18, 2) + 0
  if (mo < 1 || mo > 12 || d < 1 || d > 31 || h > 23 || mi > 59 || se > 60) return -1
  return days_from_civil(y, mo, d) * 86400 + h * 3600 + mi * 60 + se
}
'

# The instant reaches awk through the environment, never `-v`, which would read a backslash in it as an escape.
_time_epoch() {  # <ISO-8601 Z> -> epoch seconds; nothing, rc 1, when it is not an instant
  _TIME_ISO="${1:-}" awk "$_TIME_ISO_AWK"'BEGIN { e = iso2epoch(ENVIRON["_TIME_ISO"]); if (e < 0) exit 1; printf "%d\n", e }'
}
iso_epoch() { _time_epoch "${1:-}"; }   # <ISO-8601 Z> -> epoch seconds, empty if unreadable

# The stamp a record writes reads the machine's clock alone: a suite's pinned clock dates what a verdict reasons
# about, never the moment a line was written.
iso_now() { _time_fmt -1; }   # -> the instant now, UTC

# time_local <epoch, or -1 for now> <strftime format> -> that second in the caller's zone. Bash 4.2 or later formats it
# itself; an older one asks date, BSD then GNU.
if [ "${BASH_VERSINFO[0]}${BASH_VERSINFO[1]}" -ge 42 ] 2>/dev/null; then
  time_local() { local t; printf -v t "%($2)T" "$1" 2>/dev/null && printf '%s\n' "$t"; }
else
  time_local() {
    [ "$1" != -1 ] || { date "+$2"; return; }
    date -r "$1" "+$2" 2>/dev/null || date -d "@$1" "+$2" 2>/dev/null
  }
fi
_time_fmt() { TZ=UTC0 time_local "$1" '%Y-%m-%dT%H:%M:%SZ'; }

# Only digits reach BSD `date -r`, which takes any other word as a file's name. BSD first, GNU second: GNU's
# `date -r <digits>` names a file too, but fails when there is none, so never prints a wrong time.
epoch_iso() {  # <epoch seconds> -> that second as an instant, UTC; nothing, rc 1, when the argument is not digits
  case "${1:-}" in ''|*[!0-9]*) return 1 ;; esac
  _time_fmt "$1"
}

# A pin that is not digits is set aside and the machine's clock answers, so a mistyped pin is never handed on as now.
time_now() {  # -> now, epoch seconds: BIONIC_NOW_EPOCH when it is digits, else the machine's clock
  case "${BIONIC_NOW_EPOCH:-}" in ''|*[!0-9]*) time_local -1 %s ;; *) printf '%s\n' "$BIONIC_NOW_EPOCH" ;; esac
}

# GNU stat first: GNU's `stat -f` prints the filesystem's status with exit 0, which BSD's form first would read as a
# time. BSD stat refuses `-c`, so on macOS the second form answers.
file_mtime() {  # <path> -> its modified time, epoch seconds; nothing, rc 1, when it cannot be stat'ed
  [ -n "${1:-}" ] || return 1
  stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null
}
