#!/bin/bash
# payload/scripts/lib/time.sh — an instant, read once: `YYYY-MM-DDTHH:MM:SSZ`, twenty characters, UTC; anything else is
# none. `_TIME_ISO_AWK` is the same reading for an awk program, `iso2epoch(s)`, -1 for none. The range is `date`'s
# (second 60 and a day past its month carry forward; no leap seconds), by days-from-civil in POSIX awk. Bash 3.2.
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

# Through the environment: `-v` would read a backslash as an escape.
_time_epoch() {  # <ISO-8601 Z> -> epoch seconds; nothing, rc 1, when it is not an instant
  _TIME_ISO="${1:-}" awk "$_TIME_ISO_AWK"'BEGIN { e = iso2epoch(ENVIRON["_TIME_ISO"]); if (e < 0) exit 1; printf "%d\n", e }'
}
iso_epoch() { _time_epoch "${1:-}"; }

# iso_now -> the instant now from the machine's clock alone: a suite's pinned clock dates verdicts, never lines.
iso_now() { _time_fmt -1; }

# time_local <epoch, or -1 for now> <strftime format> -> that second in the caller's zone.
if [ "${BASH_VERSINFO[0]}${BASH_VERSINFO[1]}" -ge 42 ] 2>/dev/null; then
  time_local() { local t; printf -v t "%($2)T" "$1" 2>/dev/null && printf '%s\n' "$t"; }
else
  time_local() {
    [ "$1" != -1 ] || { date "+$2"; return; }
    date -r "$1" "+$2" 2>/dev/null || date -d "@$1" "+$2" 2>/dev/null
  }
fi
_time_fmt() { TZ=UTC0 time_local "$1" '%Y-%m-%dT%H:%M:%SZ'; }

# epoch_iso <epoch> -> that second as an instant; rc 1 unless digits, since BSD `date -r` reads any other word as a file.
epoch_iso() {
  case "${1:-}" in ''|*[!0-9]*) return 1 ;; esac
  _time_fmt "$1"
}

# clock_epoch -> epoch seconds from the machine's clock, never a pin: an order, a sweep and a lease are dated by it.
clock_epoch() { time_local -1 %s; }

# time_now -> epoch seconds: BIONIC_NOW_EPOCH when digits, else the clock, so a mistyped pin is never handed on as now.
time_now() {
  case "${BIONIC_NOW_EPOCH:-}" in ''|*[!0-9]*) clock_epoch ;; *) printf '%s\n' "$BIONIC_NOW_EPOCH" ;; esac
}

# file_mtime <path> -> epoch seconds, rc 1 when it cannot be stat'ed. GNU first: its `stat -f` exits 0 with other text.
file_mtime() {
  [ -n "${1:-}" ] || return 1
  stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null
}
